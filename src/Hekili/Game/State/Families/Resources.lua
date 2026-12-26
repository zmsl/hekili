-- Game/State/Families/Resources.lua
-- The resources family (spec §6.1): the cost ladder (a usability report pins or bounds a resource at the ability's
-- cost), exact reads, regen calibration between pins (an EMA), swing steps for a swing-paid resource (rage), our own
-- casts' changes (Families/Now.lua, spec §5.3), periodic regen (Hekili's regen-model entries with `interval` and `value`:
-- with an `aura`, the aura's gain over time; without one, a gain while in combat), the gain from a hit on the
-- player (the paying entry's `taken`, tank design §1.2) and its learned rate, and the Power/Regen accessors.
-- Ported from Taco Dog Forever, src/TacoDogForever/Model/Belief/Resources.lua (calibrate :117-136, pin :218-263,
-- ladder :275-315, Applier Usable :327, Reader Resource :365-372) and the resource conf of
-- src/TacoDogForever/Model/Belief.lua:695-699. The power-tick phase (TDF's Applier PowerTick :378) is not modelled in
-- Phase 1.

local _, ns = ...
local VS, I = ns.VirtualState, ns.VirtualStateInternal
local Obs, ReadOf = VS.Obs, I.ReadOf
local abs, floor, ceil = math.abs, math.floor, math.ceil
local MANA = 0 -- Enum.PowerType.Mana: its band margin is its own row (L1967, as Sources/Bands.lua's)
local Stats = I.Stats

--- A flip pin measures regen only when the last short report was at most this long before it (TDF Belief.PIN_EXACT).
I.PIN_EXACT = I.Lat.lag("usable.flip")
--- How late a band crossing's stamp can be (a client step and a frame, L1800): a regen pair's floor side reads with it (crossing).
I.BAND_STAMP = I.Lat.lag("band.stamp")
--- The longest server sync interval of a regen: a jump at a window's end lands at most this long after it.
I.REGEN_SYNC = I.Lat.lag("regen.sync")
--- The client's mana step (L1800 p111): a mana floor counts only whole steps since its last fact (L2349, gridCut).
I.REGEN_STEP = I.Lat.lag("regen.step")
--- Seconds a cast's declared gain (its `now`'s `gain`) takes to reach the client's usability answers (the harness's
--- usableDelay, UNMEASURED until G7): a short answer read sooner that the gain lifts past the cost predates it (a
--- same-frame press after a gain), so it is no rung. A refund and a hit's `taken` rage are estimates the answer may
--- correct, so they do not count (both raised two rage packs' loop flicker: 3.35 -> 3.52, 1.77 -> 1.96).
--- One row with the core's def.oracleMin (Latency.lua's usable.shows, re-read at the build).
I.GAIN_SHOWS = I.Lat.lag("usable.shows")
--- A swing-paid slot's scale is measured over at least this many model steps of its paying hand (GAP AC), booked
--- landed steps (L1992: a step's value is what the scale measures, so the hit rate's noise and the swings held out with
--- an interval stay out of it).
I.SWING_STEPS = 5

-- Usability as observed: unknown, not usable, usable, not usable for lack of its resource.
local UNKNOWN, NOT, YES, SHORT = -1, 0, 1, 2

-- By resource slot r. `swing[r]` is the hand that pays it (1 main, 2 off; 0: continuous regen) and `swingOff[r]` the
-- off hand's own value when both hands pay it (0: none); `swingAura[r]` the player aura index its swings need (0: none;
-- -1: named but not tracked, so no swing pays); `swingCrit[r]` / `swingOffCrit[r]` the extra a critical white hit of
-- that hand adds (0: none); `swingWidth[r]` / `swingOffWidth[r]` the half-width of that hand's value, a random part the
-- belief cannot see (a proc's expected gain; 0: none); `swingCritMay[r]` / `swingOffCritMay[r]` what a crit of that hand
-- may add besides (a proc at a chance under 1: 0 none), in the top only (L1969). Continuous regen is per second (regE/regL/regH); a swing-paid
-- resource's step is the spec's model value of that hand x scale (spread around it), its floor step (value - width) x
-- (scale - spread) and its top step (value + width) x (scale + spread). `restMax[r]`: a regenerating
-- resource rests at its maximum (its pack's meta `rest = "max"`: energy, mana), the others at 0 (rage).
-- The five-second rule (C3): a slot with an `fsr` meta splits its continuous regen in two parts, each with its own
-- calibrated state: the `mp5` part (regE/regL/regH, decl, dev) always, the `spirit` part (spE/spL/spH, spDecl, spDev;
-- 0 for every other slot) only outside the window our own spend opens (`fsrUntil[r]`: its end, I.FSR after the
-- spend at `fsrFrom[r]`, or a paid channel's end when later, however it ends: `fsrHeld[r]`, wowsims mana.go:236-241);
-- `share[r]` (c, 0-1): the static casting share the learned split already holds (the `fsr` meta's `share`), so
-- the mp5 part is wowsims's casting rate M + cS and the spirit part (1 - c)S. `shaped[r]`: the slot has an `fsr` or a
-- regen entry (else its regen is the plain rate x dt). `pinA[r]` / `pinB[r]`: the integrals of each part's weight
-- (coefAt's fa and fb) since the last pin (the calibration's weights).
-- `liftE/L/H[r]` and `liftT[r]`: how far a rung lifted a swing-paid slot's est, lo and hi (our cast's success, a usable
-- answer, a flip's pin: the game held more than we believed) and the latest lifting rung's time; a landed swing at or
-- before it pays that much less (owe, I.On(Obs.Swing)). `liftRec[r]`: the credit record that paid from it (its crit
-- may pay the rest). `emptyT[r]`: when our cast's `now` last took the slot's top to 0 (it spent the whole pool: a
-- spend-all, I.Emptied); a swing at or before it was in that pool, so its credit pays nothing (L1793).
-- `capT[r]`: when a short answer last reached the floor since our last spend; until the next fold moves the clock a read
-- stands on a ceiling, not a measurement (VS.Power's `capped`), and a poll still short marks it again; a usable answer
-- above the top (the same poll's, a dearer ability) contradicts the short one and ends it. `capB[r]`: false
-- when it cut the floor; a floor just under the top, inside the ready wait, reads no higher than this instead.
-- `sinceShort[r]`: the lowest top a short answer set since our last spend from slot r (math.huge: none), and the
-- estimate just after it (`sinceShortEst[r]`: what the slot gained since moves that top with it); `sinceYes[r]` /
-- `sinceSnap[r]`: whether a usable answer raised its floor / its estimate since then. An avoided cast's refund
-- (I.Refund) is dated at that cast: the answers heard since already saw it. `raised[r]`: how many usable answers raised
-- the floor or the estimate (never reset but at a build; a late refund compares it with its cast's, past a spend).
-- `over[r]`: how far the modelled floor sits above the measured one (lo0): a regenerating slot that rests at its
-- maximum is built at rest (est, and this floor: lo0 + over), and the floor then moves with everything that moves lo0;
-- a measurement the floor contradicts (a short answer below it, a pin's top under it, an exact read) drops it to lo0
-- for good (`assume[r]` false: the rest assumption is over; a usable answer above it only raises lo0).
-- Without it a slot never read plainly (mana, secret even out of combat) holds the dearest usable cost as its floor.
-- A live band (Obs.Band, lane B4; applyBand): `bandOn[r]` one is live, so a usable answer is a bound and never a flip
-- pin (L1675), `banded[r]` it is at most a point wide, an exact read: it counts as readable only where the forecast
-- must not count twice (predict, VS.SwingPending), never at the rungs. `bandAt/Lo/Hi[r]`: the latest band heard (its
-- stamp, its ends); `bandDone[r]`: the stamp of the latest one applied (its rise is a lift once); `plainT[r]`: the
-- latest plain read's time, which wins its drain. `markT/V[r]`: the crossing the next one measures regen from (a time
-- below 0: none); `movedT[r]`: the latest change we know of, which voids it. The hold (owner L1673): `shiftT[r]` our
-- own latest change (a spend or gain, I.ResourceShift; a refund is paid at its cast, so it is none), `stepT[r]` the
-- latest other event we modelled (a swing's step, a periodic tick; never a hit on us: the row trails its rage, L1723),
-- each at its own time. A band stamped
-- before one (our own change's frame included) describes an earlier moment: skipped until it moves or until
-- I.bandShows[r] has passed, so what stepped forward from it stands. A spend holds a newer one too while that cannot
-- show it (`paidT/Lo[r]`: its time, the band's low end then; a band below that ends it: the display may trail the
-- cast), and a gain holds none where the band already rose by it (`roseT/By[r]`: the largest rise within
-- I.BAND_MARGIN, the display may lead the cast). Calibration from band pins (owner L1673, clean
-- windows only): a band change covers (the last stamp, this stamp]; `winN[r]` counts the events we know of since the
-- last stamp, `winT/K[r]` are the latest's time and the only one's source (seen). One swing of a hand and nothing
-- else: that hand's sample, taught to the scale once it settled landed (its crit's extra out) and I.TAKEN_ROW_LAG
-- passed with no row on us that is a wound or pays by its `taken`. Rage per hit on us is not learned (L1723: until a
-- capture shows a band change against the hit row).
local R = {
    n = 0,
    type = {},
    token = {},
    onTarget = {}, -- true: read on the current target (Sources/Power.lua, def `onTarget`)
    max = {},
    rest = {},
    restMax = {},
    swing = {},
    swingAura = {},
    swingValue = {},
    swingOff = {},
    swingCrit = {},
    swingOffCrit = {},
    swingWidth = {},
    swingOffWidth = {},
    swingCritMay = {},
    swingOffCritMay = {},
    est0 = {},
    lo0 = {},
    hi0 = {},
    regE = {},
    regL = {},
    regH = {},
    regQ = {}, -- a part's read-high: the EMA of how far its samples may read over the truth (ema); spQ the spirit part's
    decl = {},
    dev = {},
    fsr = {},
    fsrUntil = {},
    fsrFrom = {}, -- our last spend's time, and whether the channel in progress paid it (its end holds the window)
    fsrHeld = {},
    share = {},
    shareDef = {}, -- the fsr share as declared (a number or a function)
    spReg = {}, -- (L2382) the pack's whole spirit regen S a second (the fsr `spiritRegen`; 0: none), read as `share` is
    spRegDef = {},
    spE = {},
    spL = {},
    spH = {},
    spQ = {},
    spDecl = {},
    spDev = {},
    shaped = {},
    pinA = {},
    pinB = {},
    scale = {},
    spread = {},
    pinT = {},
    pinV = {},
    pinDelta = {},
    pinValid = {},
    pinOwn = {},
    pinOver = {}, -- how far the truth may sit over the last pin's value (an exact flip's late yes; else 0)
    -- (L2243) how far the truth may sit over the top a short answer (or an exact flip after one) set: the regen that answer
    -- may lag (usable.shows + band.stamp); only VS.Power's published top (`hi`) adds it (the records' readers and its `top`,
    -- the facade's slot 3, keep the answer's top); a later read, band or set of the top ends it
    topLag = {},
    mayT = {}, -- the latest cast's time whose `now` declared a gain that may not come (mayGain, I.ResourceMayGain)
    mayD = {}, -- (L2349) the least such gain declared since the latest pin's window began (0: none)
    rollT = {}, -- the latest ranged gain's time booked at its mean (I.ResourceGainSpread): its roll is unseen
    ownT = {}, -- our latest cast gain's time (ownGain), and what we gained within I.GAIN_SHOWS of it
    ownV = {},
    swFrom = {},
    skipFrom = {},
    skipTo = {},
    pinSkip = {},
    swAccG = {},
    swAccT = {},
    swAccV = {}, -- the window's booked landed steps (model value, unscaled; L1992), and the open interval's (since the pin)
    swOpenV = {},
    snapT = {},
    readT = {},
    readable = {},
    power = {},
    regen = {},
    decayDef = {},
    decay = {},
    decayIv = {},
    decayNext = {},
    topNext = {},
    maxDef = {},
    maxMods = {},
    maxRead = {},
    gain = {},
    castGain = {}, -- the part of `gain` that is our casts' declared gains (trusted, unlike a refund or a hit's estimate)
    crossT = {}, -- the instant of the latest crossed() and lo before its first flip there (estimated gain given up once)
    crossLo = {},
    -- (L1828) when a short answer or a pin last set the top (a fact under it), the instant a usable answer last
    -- jumped it (a gain the belief has not booked: no short answer before it bounds the slot), and the instant of the
    -- latest yes with the dearest cost it proved there (yesS: our spend since it, which only the floor reads, L2021)
    topT = {},
    jumpT = {},
    yesT = {},
    yesC = {},
    yesS = {},
    taken = {},
    takenBin = {},
    takenSec = {},
    spends = {},
    liftE = {},
    liftL = {},
    liftH = {},
    liftT = {},
    liftRec = {},
    emptyT = {},
    liftCE = {},
    liftCL = {},
    liftCH = {},
    sinceShort = {},
    capT = {},
    capB = {},
    sinceShortEst = {},
    sinceYes = {},
    sinceSnap = {},
    raised = {},
    -- (L2188) what usable answers, bands and set slots took off est, lo and hi so far (cut(), never reset but at a
    -- build): a refund taken back later gives back no more than each side still holds (Families/Now.lua)
    cutE = {},
    cutL = {},
    cutH = {},
    over = {},
    assume = {},
    bandOn = {},
    banded = {},
    bandAt = {},
    bandDone = {},
    exactT = {}, -- the stamp of the latest exact band applied: a swing at or before it shows there (VS.SwingPending)
    bandLo = {},
    bandHi = {},
    plainT = {},
    markT = {},
    markV = {},
    movedT = {},
    shiftT = {},
    stepT = {},
    -- (L2349) a mana floor's step grid: the latest time its floor was set from a fact (or rested at the maximum); it
    -- counts whole client steps (I.REGEN_STEP) from here, through rate changes (gridCut)
    gridT = {},
    paidT = {},
    paidLo = {},
    roseT = {},
    roseBy = {},
    winN = {},
    winT = {},
    winK = {},
    pinN = {}, -- the fight's flips at an unchanged cost (the providers audit, I.PinError)
    pinErr = {}, -- and the sum of |estimate before the flip - cost| over them
}
I.res = R
R.slotOf, R.slotOfToken = {}, {}

-- Periodic regen entries g of every slot (built from each resource's `auraRegen`): `value` every `interval` seconds
-- from the aura's application while the player's aura j is believed up, or (no aura: j = 0) from the combat start
-- while in combat; an entry with a `talent` only while that talent has a rank. Credited only as
-- the clock moves on: an aura first seen after its application loses the ticks before that, and a removal seen late
-- keeps the ticks already credited; both are bounded by the aura's duration and the next pin or rung corrects them.
-- Whether each hand's last landed swing paid (no on-next-swing strike took it): its crit pays only then.
-- The share of each hand's swings that land: an EMA over swings (a swing, c = 4, decays it; a landed one, c = 1, adds
-- HIT_ALPHA). It scales the model's swing rate, so the step scale calibrates the value of a landed swing.
local hitRate, HIT_ALPHA = { 1, 1 }, 0.1
local G = { n = 0, slot = {}, aura = {}, value = {}, interval = {}, talent = {}, pause = {}, def = {} }
-- `taken[r]`: the paying entry's `taken(kind, amount, level)` bound to the `now` context (Families/Now.lua), or false.
-- Its gains in one-second bins: `takenBin[r][i]` the gain of the second `takenSec[r][i]` (-1: empty), i = sec % 10 + 1.
I.TAKEN_WINDOW = 10
-- In combat (fold order, for the entries without an aura: aura index 0) and since when.
local fighting, fightT = false, 0
R.auraRegen = G
-- Regen entries (C3b, built from each resource's `mult` list), wowsims's mana PseudoStats while the player's aura j is
-- believed up: `mult` the whole rate x n (default 1), `spirit` the spirit regen x m (default 1), `share` + s of the
-- spirit regen while casting (default 0; capped with the slot's static share at all of it), `mp5` + x a second in and
-- out of the window (default 0); `spirit`, `share` and `mp5` may be functions (refresh). `mp5Mult` (a number, default 1)
-- the gear and buff MP5 x p: the learned mp5 part and every other entry's `mp5` but an `energize` one's (`energize`:
-- a periodic energize ticks its own amount; wowsims mana.go:176-183 multipliedManaRegen). `spirit`, `share`,
-- `mp5Mult` and `energize` act on an `fsr` slot only: a slot without the rule has no learned parts to split, its rate is
-- f x (the learned rate + every entry's mp5). See coefAt.
-- (L2350) An `energize` entry's `mp5` may be by rank ({ [spell ID] = amount }: the aura's rank as the last player walk
-- found it, U.sid; unknown: est the largest, the low end the smallest) and its amount up to x `mp5Top` (a number >= 1:
-- the caster's hidden talent; a ranged entry). mp5Lo/mp5Hi: the amount's ends; `held`: up at the slot's last stored
-- read, which then holds it (a ranged entry is not netted off the read: readAt). Each bound then takes the end that
-- keeps it on its side (coefAt).
local M = {
    n = 0,
    slot = {},
    aura = {},
    mult = {},
    spirit = {},
    share = {},
    mp5 = {},
    mp5Mult = {},
    energize = {},
    mp5Top = {},
    mp5Lo = {},
    mp5Hi = {},
    held = {},
    spiritDef = {},
    mp5Def = {},
    shareDef = {},
}
R.regenMult = M
-- I.FSR: the five-second rule's window after our own spend of an `fsr` slot, in seconds: the core's constant
-- (def.fsr), set at the build below; read only by the fold.

-- Slot r's out-of-combat loss per second from its `decay` (a number, or a pack function run in the belief's context;
-- absent: none),
-- evaluated at the build and at each combat end (talent ranks change out of combat only). With a `decayInterval`
-- (seconds, `decayIv[r]`; 0: continuous) it is lost in quanta of decay x interval, the first at once when the decay
-- starts and one at the start of each interval after it (`decayNext[r]`: the next one's time, 0 while inactive;
-- stepped-decay design §3.2; `topNext[r]`: the top's next one on the same grid while the estimate rests below it, 0
-- otherwise). Allocates nothing.
-- `v`, or a function's return, when it is a finite number; else nil (a NaN, infinity, nil or thrown value is inert).
-- Only at the build and the combat edges, so a function that raised is run again (I.Eval's `retry`).
local function finite(v)
    if type(v) == "function" then
        v = I.Eval(v, I.clock, true) -- in the belief's context (Families/Casts.lua); a raise answers nil, counted
    end
    return type(v) == "number" and v == v and v > -math.huge and v < math.huge and v or nil
end

-- Whether `v`, or a function's return, is true; a thrown value counts as false (inert).
local function holds(v)
    if type(v) == "function" then
        v = I.Eval(v, I.clock, true)
    end
    return v == true
end

local function decayOf(r)
    local d = finite(R.decayDef[r])
    return d and d > 0 and d or 0
end

-- Slot r's declared maximum from its `max` (a number, or a pack function run in the belief's context; default 100) x the product of
-- (1 + pct) over its `maxMods` whose `when` holds (Families/Modifiers.lua), used until a plain read arrives.
-- Allocates nothing.
local function maxOf(r)
    local m = finite(R.maxDef[r]) -- a throwing or non-finite `max` keeps the default
    m = m and m > 0 and m or 100
    local mods = R.maxMods[r]
    if mods then
        for k = 1, #mods do
            local mod = mods[k]
            if mod.when == nil or holds(mod.when) then
                m = m * (1 + (type(mod.pct) == "number" and mod.pct or 0))
            end
        end
    end
    return m
end

-- By ability index a: the last usability answer and its time (`ansT`), and the last short report (cost, time, the slot's
-- own gains so far, the cast-declared part of them, and its estimate then).
local usable, ansT, shortCost, shortT, shortGain, shortCast, shortEst = {}, {}, {}, {}, {}, {}, {}
-- Per hand (1 main, 2 off): the swing-paid slot's estimate and floor at its latest PLAYER_SWING, that swing's time,
-- the lowest top a short answer set from ORACLE_MIN after it (math.huge: none) and the slot's spend count then (I.Missed).
local swE, swL, swT, swTop, swSp = { 0, 0 }, { 0, 0 }, { -1, -1 }, { math.huge, math.huge }, { 0, 0 }
-- Per hand, the swing before the latest (swT) and the latest swing whose outcome the belief has (a credit, an assumption,
-- a settled row): a swing-scale window closes only when the hand's last swing inside it is in (settled), or a landed step
-- still on its way would be in the pins' gain only.
local swPrev, swDone = { -1, -1 }, { -1, -1 }
-- Per hand, the latest swing whose landed step reached the floor (a landed credit, a confirmation, or the earlier swing
-- whose rung lift a credit paid for it: swingStep's `owedL`).
local lowT = { -1, -1 }
-- Per hand, the latest swing settled as avoided (its avoid row heard: Obs.SwingSettled): a later row is not its.
local avT = { -1, -1 }
-- Per hand (L2168), what a yes's lift (liftTo) put into slot backR[h]'s floor and estimate (backL, backE) for the hand's
-- pending swing at backAt[h], above what the yes showed without that hand; 0: none, and a pin of the slot since (a
-- measurement placed it anew; pin() clears it in fold order, so a late yes and a pin folded with it keep their order).
-- That swing settling as avoided takes it back (the yes read it as landed). `shownM` / `shownF`: the Usable apply's
-- shown low steps, of the pending swings at `shownAtM` / `shownAtF` (read before the answer marks them heard).
local backR, backAt, backL, backE = { 0, 0 }, { -1, -1 }, { 0, 0 }, { 0, 0 }
local shownM, shownF, shownAtM, shownAtF = 0, 0, -1, -1

-- Whether every swing of either hand at or before t (a window's end) has its outcome. Allocates nothing.
local function settled(t)
    for h = 1, 2 do
        local s = swT[h] <= t and swT[h] or (swPrev[h] <= t and swPrev[h] or swT[h])
        if s > swDone[h] + 1e-6 then
            return false
        end
    end
    return true
end
-- Per hand, its latest SWN swings (a ring at (hand - 1) x SWN + 1..SWN, keyed by the swing's time: an off-hand row
-- settles after that hand's next swing): the slot's R.liftCE/L/H at that swing plus what its own steps covered since (a
-- reaction's gain covers only the rest: I.ResourceShift).
local SWN = 3 -- shortcut: a row settling past its hand's 3rd next swing adds its gain in full; widen if a trace shows one
local snT, snCE, snCL, snCH, snI = {}, {}, {}, {}, { 0, 0 }
-- (BELIEF-CAP-ORDER) per ring entry: the net of our spends and refunds of the swing-paid slot dated after that swing
-- (gains not counted). The game pays a swing's rage at the swing, at the slot's top at most, so the truth since is at
-- least max plus this: a late landed step of that swing lifts lo and est to that at most (capCut).
local snOwn = {}
-- (L2379) per ring entry: what that swing's PLAYER_SWING lifted the slot's top by (the most it may have paid, its row
-- still to come: I.ResourceMayGain), 0 once its row, its avoid or its strike took it back
local snMay = {}
for j = 1, 2 * SWN do
    snT[j], snCE[j], snCL[j], snCH[j], snOwn[j], snMay[j] = -1, 0, 0, 0, 0, 0
end
-- (L2379 r4) a top clipped `cut` over the max: that room was the clipped gain's, so the lifts in the top give back that
-- much less. Allocates nothing.
local function mayClip(cut)
    for j = 1, 2 * SWN do
        local d = snMay[j]
        if cut > 0 and d > 0 then
            d = d < cut and d or cut
            snMay[j], cut = snMay[j] - d, cut - d
        end
    end
end
-- (L2379) an on-next-swing strike's success with no main-hand swing in its window yet: that swing pays no white rage
local strikeT = -1
-- Per hand: the latest usability answer's time that set a rung above its slot's floor and could show that hand's gain
local heardT = { 0, 0 }
-- By ability index: its ladder precondition (C9): false for `ladder = false` (its short answers are no rungs), its
-- `usable` function (a short answer while it fails names another requirement, such as a finisher's combo points), or true.
local pre = {}

-- The usability oracle (harness design §2): per credit record k (Events/Rows.lua's record id, a landed swing's `b`),
-- the slot it paid (0: none), the hand, est, lo and hi before it and the deltas it added (its crit included), its
-- hit-rate step, the ability whose next answer judges it (0: not judged: it crossed no rung), whether the prediction
-- is firm (the post-credit floor reaches the cost) and the slot's spend count at the credit. Rows registers
-- I.CreditVerdict.
local RECORDS = 8
local recR, recHand, recEst, recLo, recHi, recHit, recA, recFirm, recSpends = {}, {}, {}, {}, {}, {}, {}, {}, {}
local recE0, recLo0, recHi0 = {}, {}, {}
-- Per record also: the estimate its crossing is judged from (`recX0`: the slot's at the swing, before any rung lifted it
-- for that swing's rage; else recE0), the swing's time (`recSw`) and whether it still awaits the look-back at the
-- answers heard since its swing (`recLook`, done at the fold's end, after its crit).
local recX0, recSw, recLook = {}, {}, {}
-- Per record: the share of a step its assumption added (attribution-recovery decision 52; Obs.Swing c = 5), so its
-- confirmation (c = 7) adds the rest.
local recAsm = {}
-- Per record (L2167): the slot's rung lift its landed step and crit netted (owe), and the lift's time then: a
-- retraction gives it back to the pool, so the swing's next credit nets it again instead of adding its step on top.
local recUE, recUL, recUH, recUT, recUS = {}, {}, {}, {}, {}
for k = 1, RECORDS do
    recX0[k], recSw[k], recLook[k], recAsm[k] = 0, 0, false, 1
    recUE[k], recUL[k], recUH[k], recUT[k], recUS[k] = 0, 0, 0, -1, 0
    recR[k], recHand[k], recEst[k], recLo[k], recHi[k], recHit[k], recA[k] = 0, 0, 0, 0, 0, 0, 0
    recFirm[k], recSpends[k], recE0[k], recLo0[k], recHi0[k] = false, 0, 0, 0, 0
end
-- Per slot: est still owed back by a retraction (attribution-recovery spec §2.4, the hold): applied at the slot's next
-- usability answer or spend (I.SettleDebt), dropped at combat end. Filled at build.
local estDebt = {}
-- Per record: its credit is measured (a verdict consumed it, or a spend of ours from its slot voided it): no
-- retraction can take it back, so its provisional swing is final (I.CreditFixed).
local recGone = {}
for k = 1, RECORDS do
    recGone[k] = false
end

--- Whether credit record k can no longer be taken back (attribution-recovery spec §2.3: a verdict or a spend of ours
--- from its slot measured the pool). Allocates nothing.
function I.CreditFixed(k)
    local s = recR[k]
    return recGone[k] or (s ~= nil and s > 0 and R.spends[s] ~= recSpends[k])
end

local function clamp(v, max)
    if v < 0 then
        return 0
    elseif v > max then
        return max
    end
    return v
end

-- The bounded writer (refactor plan Pr-8, lane 11, L1827): every write of slot r's est0, lo0 and hi0 is apply's, named
-- by its kind. The kind's op says what its three numbers are (nil: that side stays):
--   add   a change: each side x + d, clamped to [0, max] (D-R2's add-and-clamp writers)
--   put   values, clamped to [0, max] (a measurement; a sum its site keeps in its own order: a delta rounds otherwise)
--   set   values as given (a ruling's result its caller bounds: a rung, a band, a restore)
--   fall  toward rest: a side above rest loses d, never below rest (the out-of-combat decay)
-- and its order, where the site keeps lo <= est <= hi today (D-R3; elsewhere VS.Power's read keeps it): "floor" est up
-- to lo, "top" hi up to est, "down" lo down to est and then hi up to est. The bookkeeping (pinDelta, moved, norm, the
-- sample) stays at each site: it differs at every one today (D-R2); Pr-9 step 2 adds the time and the change ring.
local OP = {
    max = "add", -- setMax: a rise to est and hi
    cap = "put", -- setMax: a fall re-clamps every side
    build = "set",
    decay = "fall",
    ["decay.top"] = "set", -- topBeat: the top's quantum, at rest at least
    regen = "put", -- the fold's continuous regen, summed in the fold's order
    tick = "add", -- a periodic regen entry's tick
    pin = "put",
    rung = "set", -- the cost ladder (bound's USABLE)
    swing = "add", -- a landed swing's step (swingStep)
    verdict = "put", -- the oracle's retraction (back)
    retract = "put",
    debt = "set",
    lift = "set", -- a yes that showed a pending swing (liftTo)
    ["lift.back"] = "add", -- that swing settled as avoided: the lift its pending credit gave comes back out (L2168)
    ["may.back"] = "add", -- (L2379) a swing's lift in the top comes back out: its row, avoid or strike
    band = "set", -- a live band (bound's BAND)
    assumed = "add", -- Obs.Swing c = 5
    confirmed = "add", -- Obs.Swing c = 7
    taken = "put", -- a hit on the player, summed in its own order
    rest = "set", -- combat end: lo at rest at most
    window = "add", -- the five-second rule's window moved
    landing = "add", -- a projectile's landing changed the regen (I.LandingRegen)
    shift = "add", -- our own cast's change (I.ResourceShift)
    ["refund.give"] = "put", -- a `now`'s give-back, from before the refund
    -- the refund's nine named steps (I.Refund), one kind each
    ["refund.keep_lo"] = "set",
    ["refund.keep_est"] = "set",
    ["refund.floor_lo"] = "put",
    ["refund.floor_est"] = "put",
    ["refund.top_hi"] = "set",
    ["refund.top_est"] = "set",
    ["refund.top_lo"] = "set",
    ["refund.est_over_lo"] = "set",
    ["refund.hi_over_est"] = "set",
    unrefund = "add",
    set = "put", -- I.ResourceSet
    spread = "put", -- I.ResourceGainSpread
    ["spread.keep"] = "set",
}
local ORDER = {
    ["lift.back"] = "floor",
    ["may.back"] = "top", -- never under the estimate: a yes since may have shown that swing
    retract = "top",
    debt = "floor",
    ["refund.est_over_lo"] = "floor",
    ["refund.hi_over_est"] = "top",
    unrefund = "down",
}

-- (L2243) the kinds that set the top from a fact: the short answer's lag (R.topLag) ends there
local TOP_FACT = { pin = true, band = true, set = true, build = true }

local function apply(r, kind, e, l, h)
    local op, max = OP[kind], R.max[r]
    if h and R.swing[r] ~= 0 then -- (L2379 r4) a top clipped at the max: mayClip
        local v = op == "add" and R.hi0[r] + h or op == "put" and h or 0
        if v > max then
            mayClip(v - max)
        end
    end
    if TOP_FACT[kind] then
        R.topLag[r] = 0
    end
    if op == "add" then
        if e then
            R.est0[r] = clamp(R.est0[r] + e, max)
        end
        if l then
            R.lo0[r] = clamp(R.lo0[r] + l, max)
        end
        if h then
            R.hi0[r] = clamp(R.hi0[r] + h, max)
        end
    elseif op == "put" then
        if e then
            R.est0[r] = clamp(e, max)
        end
        if l then
            R.lo0[r] = clamp(l, max)
        end
        if h then
            R.hi0[r] = clamp(h, max)
        end
    elseif op == "set" then
        if e then
            R.est0[r] = e
        end
        if l then
            R.lo0[r] = l
        end
        if h then
            R.hi0[r] = h
        end
    elseif op == "fall" then
        local rest = R.rest[r]
        if e and R.est0[r] > rest then
            local v = R.est0[r] - e
            R.est0[r] = v > rest and v or rest
        end
        if l and R.lo0[r] > rest then
            local v = R.lo0[r] - l
            R.lo0[r] = v > rest and v or rest
        end
        if h and R.hi0[r] > rest then
            local v = R.hi0[r] - h
            R.hi0[r] = v > rest and v or rest
        end
    else
        error("apply: unknown kind " .. tostring(kind))
    end
    local o = ORDER[kind]
    if o == "floor" then
        if R.est0[r] < R.lo0[r] then
            R.est0[r] = R.lo0[r]
        end
    elseif o then
        if o == "down" and R.lo0[r] > R.est0[r] then
            R.lo0[r] = R.est0[r]
        end
        if R.hi0[r] < R.est0[r] then
            R.hi0[r] = R.est0[r]
        end
    end
end
I.ResourceApply = apply

--- The bound helper (Pr-8): the three band rulings, stated once (owner L1672, L1675; lhv-live-band-is-fact). From the
--- range (e, l, h) it returns the new e, l, h. Allocates nothing.
--- `ruling` names which: "band", "yes" or "short"; any other value raises (a nil never means "band").
---  BAND ("band"): a live band [bLo, bTop] sets the floor and the ceiling: where the range meets it, the band's ends
---    clamped into the range (what the range already holds narrows it), else the band's ends (it wins both); est inside.
---  USABLE ("yes" at c, or "short" at c): a one-sided bound about now that wins over the band. A yes takes
---    lo and est up to c, and a top under c opens to the band's top (c past it: c), or with no band to `max`; a short
---    one takes hi and est under c, and a floor past it to the bound (0 at least) or, with a band, to the band's low end
---    under that: only the side it contradicts yields (L1675), unless `edge`: the floor's own regen explains the answer (L1946).
---  REFINE: an exact read, a death or our own spend refines it, at its caller: a band at most a point wide is a pin
---    (applyBand), a plain read in the band's drain drops the band (Obs.Band: unband), our own change holds a band stamped
---    before it (holdsBack), and a death ends the target's (Families/TargetHealth.lua, TargetGone).
local function bound(e, l, h, ruling, c, band, bLo, bTop, edge, max)
    if ruling == "band" then
        local f, g = bLo, bTop
        if l <= bTop and h >= bLo then
            f, g = l > bLo and l or bLo, h < bTop and h or bTop
        end
        return e < f and f or (e > g and g or e), f, g
    elseif ruling == "yes" then
        if l < c then
            l = c
        end
        if e < c then
            e = c
        end
        if h < c then
            h = max
            if band then
                h = bTop > c and bTop or c
            end
        end
        return e, l, h
    elseif ruling ~= "short" then
        error("bound: unknown ruling " .. tostring(ruling))
    end
    local top = c - I.EPS
    if h > top then
        h = top
    end
    if e > top then
        e = top
    end
    if l > top then
        local v = top < 0 and 0 or top -- the newest bound wins
        if band and bLo < v and not edge then
            v = bLo
        end
        l = v
    end
    return e, l, h
end
I.Bound = bound

-- A change of slot r we know of at t (none of it continuous regen): no crossing pair spans it. Allocates nothing.
local function moved(r, t)
    R.markT[r] = -1
    if t > R.movedT[r] then
        R.movedT[r] = t
    end
end

-- A modelled step of slot r at t (a swing, a tick): a band stamped before it is held. Allocates nothing.
local function stepped(r, t)
    if t > R.stepT[r] then
        R.stepT[r] = t
    end
end

-- What a window's event was: a swing of hand 1 or 2, or OTHER.
local OTHER = 0
-- A melee wound row on us trails its rage by up to this (389-565 ms measured, docs/research/2026-10-23-damagemeter-api.md):
-- a swing's sample waits it out, and a wound row up to then unteaches it (the rage may be that hit's).
I.TAKEN_ROW_LAG = I.Lat.lag("wound.taken")
-- Per hand, the swing a band change covered alone (shortcut: one a hand, so a swing settling after that hand's next
-- covered one teaches nothing; widen if a trace shows off-hand samples lost): its slot (0: none), its window, the
-- swing's time, the rise, whether it crit and whether it settled landed (taught at a fold's end past the row's lag).
local smpR, smpFrom, smpTo, smpAt, smpV = { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 }
local smpCrit, smpLand = { false, false }, { false, false }

-- "A known change at t near the band stamp `stamp`" (refactor plan Pr-9 step 1, lane 5, L1827): within slot r's band
-- margin (the band.margin row, I.BAND_MARGIN; mana's own row, I.BAND_MARGIN_MANA: L1967) plus 1e-6 slack, or none when
-- `exact`. Each caller names today's side, so no row moves; making the sides agree is a later, behaviour-changing step.
-- "until": t at most m after the stamp; "after": t in [stamp, stamp + m]; "since": t later than stamp - m. Each side
-- keeps its site's arithmetic (t - stamp, or stamp - m), so its boolean is the old line's in doubles. Allocates nothing.
local function nearStamp(t, stamp, side, exact, r)
    local m = r and R.type[r] == MANA and I.BAND_MARGIN_MANA or I.BAND_MARGIN
    if not exact then
        m = m + 1e-6
    end
    if side == "since" then
        return t > stamp - m
    end
    local d = t - stamp
    if side == "until" then
        return d <= m
    elseif side == "after" then
        return d >= 0 and d <= m
    end
    error("NearStamp: unknown side " .. tostring(side))
end
I.NearStamp = nearStamp

-- An event of slot r at t that gives (or may give) it something besides continuous regen: the open window counts it; one
-- dated back into a closed window unteaches that window's sample, and one within I.BAND_MARGIN after the last stamp may
-- lie on either side of it: that window's sample and the open window both. Allocates nothing.
local function seen(r, t, what)
    if not R.bandOn[r] or R.swing[r] == 0 then
        return
    end
    local margin = I.BAND_MARGIN + 1e-6
    local near = nearStamp(t, R.bandAt[r], "until", false, r)
    if near then
        for h = 1, 2 do
            if smpR[h] == r and t > smpFrom[h] and t <= smpTo[h] + margin then
                smpR[h] = 0
            end
        end
        if t <= R.bandAt[r] then
            return
        end
    end
    local n = R.winN[r]
    R.winN[r] = n + (near and 2 or 1)
    if n == 0 or t > R.winT[r] then
        R.winT[r], R.winK[r] = t, what
    end
end

-- Slot r's modelled floor (lo0 + over) kept at or under the maximum. Allocates nothing.
local function norm(r)
    local room = R.max[r] - R.lo0[r]
    if R.over[r] > room then
        R.over[r] = room > 0 and room or 0
    end
end

-- (L2188) A ruling on slot r (a usable answer's rung, a band; `reset`: a value set outright) moved est, lo and hi from
-- e0, l0 and h0. Each side's counter (R.cutE / cutL / cutH) adds what it fell by: a refund given before it, if wrong,
-- holds that much less there (the ruling was the client's, on the pool without it). A rise, or a reset, adds the max:
-- the side now stands on the ruling, the refund is gone from it. On a swing-paid slot a rise of est or lo adds nothing
-- (L2216): owe() books it as the swing's lift, which that swing's wound nets out again, so the refund stays in them.
-- Allocates nothing.
local function cut(r, e0, l0, h0, reset)
    local e, l, h, m = R.est0[r], R.lo0[r], R.hi0[r], R.max[r]
    local up = R.swing[r] > 0 and 0 or m
    R.cutE[r] = R.cutE[r] + (reset and m or e > e0 and up or e < e0 and e0 - e or 0)
    R.cutL[r] = R.cutL[r] + (reset and m or l > l0 and up or l < l0 and l0 - l or 0)
    R.cutH[r] = R.cutH[r] + ((reset or h > h0) and m or h < h0 and h0 - h or 0)
end

-- A cast's declared gain into slot r at t (I.GAIN_SHOWS). Allocates nothing.
local function ownGain(r, delta, t)
    R.ownV[r] = t - R.ownT[r] < I.GAIN_SHOWS and R.ownV[r] + delta or delta
    R.ownT[r] = t
end

local keepFloor = false -- the Usable apply's: this short answer leaves the modelled floor (I.GAIN_SHOWS)
local edgeFloor = false -- the Usable apply's: the floor was at or under the answer's top I.GAIN_SHOWS ago (L1946)
local keepTop = false -- the Usable apply's: a short answer read before a swing's lift could show leaves the top (L2379)
-- After a measurement moved lo0, slot r's modelled floor (`was`, lo0 + over before it), if any, stays where it was
-- unless the measurement's top `top` falls under it (then it is lo0). Allocates nothing.
local function remeasure(r, was, top)
    if not R.assume[r] then
        return -- no modelled floor: a measurement moves lo0 alone, as before
    end
    if top < was - I.EPS and not keepFloor then
        R.assume[r], R.over[r] = false, 0
        return
    end
    local o = was - R.lo0[r]
    R.over[r] = o > 0 and o or 0
    norm(r)
end

-- Slot r's maximum becomes m. A slot resting at its maximum rests at the new one, and its estimate and upper bound rise
-- by an increase (seeded at 100, a plain read of 1200 believes 1200), kept out of the regen measurement; a decrease
-- caps every slot's interval at the new maximum. Allocates nothing.
local function setMax(r, m)
    local up = m - R.max[r]
    R.max[r] = m
    if up ~= 0 then
        moved(r, I.clock) -- the bands' cuts move with it
    end
    if up < 0 then
        local before = R.est0[r]
        apply(r, "cap", before, R.lo0[r], R.hi0[r])
        -- the capped-away amount stays out of the regen measurement
        R.pinDelta[r], R.pinOwn[r] = R.pinDelta[r] + R.est0[r] - before, true
        norm(r)
    end
    if R.restMax[r] then
        R.rest[r] = m
        if up > 0 then
            if R.assume[r] and R.lo0[r] + R.over[r] >= m - up - I.EPS then
                R.over[r] = m - R.lo0[r] -- the modelled floor was at rest: it rests at the new maximum
                norm(r)
            end
            apply(r, "max", up, nil, up)
            R.pinDelta[r], R.pinOwn[r] = R.pinDelta[r] + up, true
        end
    end
end

-- (L2350) By-rank entry i's amounts at the aura's walked rank (see M). Allocates nothing.
local function ranked(i)
    local d = M.mp5Def[i]
    local v = d[I.auras.sid[M.aura[i]]]
    local lo, hi = v, v
    if type(v) ~= "number" or v <= 0 then
        lo, hi = math.huge, 0
        for _, x in pairs(d) do
            if type(x) == "number" and x > 0 then
                lo, hi = x < lo and x or lo, x > hi and x or hi
            end
        end
        lo = hi > 0 and lo or 0
    end
    M.mp5[i], M.mp5Lo[i], M.mp5Hi[i] = hi, lo, hi * M.mp5Top[i]
end

-- Re-reads every function-valued regen field (a number is read as it stands) into the number arrays; a result that is
-- not a valid number makes the field inert. Called at the build and at each combat start only: the functions read
-- what does not move mid-fight (a pack's Spirit, max mana).
local function refresh()
    for r = 1, R.n do
        local c = finite(R.shareDef[r]) or 0
        R.share[r] = c < 0 and 0 or c > 1 and 1 or c
        local S = finite(R.spRegDef[r])
        R.spReg[r] = S and S > 0 and S or 0
    end
    for i = 1, M.n do
        local m, sh = finite(M.spiritDef[i]), finite(M.shareDef[i])
        M.spirit[i] = m and m > 0 and m or 1
        M.share[i] = sh and sh > 0 and sh <= 1 and sh or 0
        if type(M.mp5Def[i]) ~= "table" then
            local x = finite(M.mp5Def[i])
            M.mp5[i] = x and x > 0 and x or 0
            M.mp5Lo[i], M.mp5Hi[i] = M.mp5[i], M.mp5[i] * M.mp5Top[i]
        elseif not M.held[i] then -- a held one keeps the amount its read netted
            ranked(i)
        end
    end
    for g = 1, G.n do
        local v = finite(G.def[g])
        G.value[g] = v and v >= 0 and v or 0
    end
end

-- Scoped state (refactor Pr-10, VirtualState.lua's I.Scope): every per-slot array with a constant "none" value, by
-- the scopes that reset it. build: a build's slot loop; pull: Obs.CombatStart; combat: Obs.CombatEnd (the slot loop).
-- Def-derived fields (type, max, rest, the swing values, decl, the regen and spirit estimates, dev, spread, over,
-- assume) and the per-slot taken bins stay hand-written; est0/lo0/hi0 are apply()'s.
local NEG = -1e9
for _, f in ipairs({
    { "maxRead", false },
    { "fsrUntil", 0 },
    { "pinA", 0 },
    { "pinB", 0 },
    { "fsrFrom", NEG },
    { "fsrHeld", false },
    { "spDev", 0 },
    { "scale", 1 },
    { "regQ", 0 },
    { "spQ", 0 },
    { "pinT", 0 },
    { "pinV", 0 },
    { "pinDelta", 0 },
    { "gain", 0 },
    { "spends", 0 },
    { "pinOwn", false },
    { "pinOver", 0 },
    { "topLag", 0 },
    { "pinSkip", false },
    { "swFrom", 0 },
    { "skipFrom", 0 },
    { "skipTo", 0 },
    { "mayT", NEG },
    { "mayD", 0 },
    { "rollT", NEG },
    { "swAccG", 0 },
    { "swAccT", 0 },
    { "swAccV", 0 },
    { "swOpenV", 0 },
    { "ownT", NEG },
    { "ownV", 0 },
    { "castGain", 0 },
    { "crossT", NEG },
    { "crossLo", 0 },
    { "topT", NEG },
    { "jumpT", NEG },
    { "yesT", NEG },
    { "yesC", 0 },
    { "yesS", 0 },
    { "liftE", 0 },
    { "liftL", 0 },
    { "liftH", 0 },
    { "liftT", NEG },
    { "liftRec", 0 },
    { "emptyT", NEG },
    { "liftCE", 0 },
    { "liftCL", 0 },
    { "liftCH", 0 },
    { "sinceShort", math.huge },
    { "sinceShortEst", 0 },
    { "sinceYes", false },
    { "sinceSnap", false },
    { "raised", 0 },
    { "cutE", 0 },
    { "cutL", 0 },
    { "cutH", 0 },
    { "capT", NEG },
    { "capB", false },
    { "snapT", NEG },
    { "readT", NEG },
    { "readable", false },
    { "bandOn", false },
    { "banded", false },
    { "plainT", NEG },
    { "exactT", NEG },
    { "bandAt", NEG },
    { "bandDone", NEG },
    { "bandLo", 0 },
    { "bandHi", 0 },
    { "markT", -1 },
    { "markV", 0 },
    { "movedT", NEG },
    { "shiftT", NEG },
    { "stepT", NEG },
    { "gridT", NEG },
    { "paidT", NEG },
    { "paidLo", 0 },
    { "roseT", NEG },
    { "roseBy", 0 },
    { "winN", 0 },
    { "winT", 0 },
    { "winK", OTHER },
    { "decay", 0 },
    { "decayIv", 0 },
}) do
    I.Scope(R[f[1]], f[2], "resource.build")
end
for _, f in ipairs({ "decayNext", "topNext", "pinN", "pinErr" }) do
    I.Scope(R[f], 0, "resource.build", "resource.pull")
end
I.Scope(R.pinValid, false, "resource.build", "resource.combat")
I.Scope(estDebt, 0, "resource.build", "resource.combat")
I.Scope(smpR, 0, "resource.build.hand")
I.Scope(smpLand, false, "resource.build.hand")
I.Scope(hitRate, 1, "resource.build.hand")
I.Scope(backR, 0, "resource.build.hand") -- (L2168) a rebuilt slot list owes no take-back
I.Scope(usable, UNKNOWN, "resource.build.ability")
I.Scope(ansT, -1, "resource.build.ability")
for _, a in ipairs({ shortCost, shortT, shortGain, shortCast, shortEst }) do
    I.Scope(a, 0, "resource.build.ability")
end
I.Scope(recA, 0, "resource.build.record")
I.Scope(recR, 0, "resource.build.record")
I.Scope(recGone, false, "resource.build.record")
-- (L2167) a credit's netted lift names a slot (recUS) and that slot's lift time (recUT): a rebuilt slot list owes none
for _, a in ipairs({ recUE, recUL, recUH, recUS }) do
    I.Scope(a, 0, "resource.build.record")
end
I.Scope(recUT, -1, "resource.build.record")

I.OnBuild(function(def, now)
    I.FSR = def.fsr
    I.GAIN_SHOWS = I.Lat.lag("usable.shows") -- the core's def.oracleMin (Latency.lua)
    for k in pairs(R.slotOf) do
        R.slotOf[k] = nil
    end
    for k in pairs(R.slotOfToken) do
        R.slotOfToken[k] = nil
    end
    local list = def.resources
    R.n = #list
    for h = 1, 2 do
        I.Reset("resource.build.hand", h)
    end
    for r = 1, R.n do
        local d = list[r]
        R.type[r], R.token[r], R.onTarget[r] = d.type, d.token, d.onTarget == true
        R.slotOf[d.type], R.slotOfToken[d.token] = r, r
        R.maxDef[r], R.maxMods[r] = d.max, d.maxMods
        R.max[r] = maxOf(r)
        R.restMax[r] = d.rest == true
        R.rest[r] = R.restMax[r] and R.max[r] or 0
        R.swing[r] = d.swing or 0
        R.swingValue[r] = d.swingValue or 0
        R.swingOff[r] = d.swingOff or 0
        R.swingCrit[r], R.swingOffCrit[r] = d.swingCrit or 0, d.swingOffCrit or 0
        R.swingWidth[r], R.swingOffWidth[r] = d.swingWidth or 0, d.swingOffWidth or 0
        R.swingCritMay[r], R.swingOffCritMay[r] = d.swingCritMay or 0, d.swingOffCritMay or 0
        apply(r, "build", R.rest[r], 0, R.max[r])
        I.Reset("resource.build", r) -- nothing in this loop reads a scoped field (maxOf reads maxDef, maxMods)
        R.assume[r] = R.restMax[r] and R.swing[r] == 0
        R.over[r] = R.assume[r] and R.rest[r] or 0 -- the floor at rest too (over)
        R.gridT[r] = now -- (L2349) the built floor is a fact: whole steps count from here
        local fsr = type(d.fsr) == "table" and d.fsr or false
        local rate, spirit = d.regen or 0, 0
        if fsr then
            rate, spirit = finite(fsr.mp5) or 0, finite(fsr.spirit) or 0 -- numbers: the core's (Tracked.lua)
        end
        R.fsr[r], R.shaped[r] = fsr ~= false, fsr ~= false
        R.shareDef[r], R.spRegDef[r] = fsr and fsr.share, fsr and fsr.spiritRegen
        R.decl[r] = rate
        R.regE[r], R.regL[r], R.regH[r] = rate, rate * (1 - I.REGEN_SPREAD), rate * (1 + I.REGEN_SPREAD)
        R.spDecl[r] = spirit
        R.spE[r], R.spL[r], R.spH[r] = spirit, spirit * (1 - I.REGEN_SPREAD), spirit * (1 + I.REGEN_SPREAD)
        -- a swing-paid slot's scale deviation starts at its boot spread: one window's ratio must not collapse it (L2011)
        R.dev[r], R.spread[r] = R.swing[r] > 0 and I.REGEN_SPREAD or 0, I.REGEN_SPREAD
        R.decayDef[r] = d.decay
        R.taken[r] = type(d.taken) == "function" and setfenv(d.taken, I.nowCtx) or false
        R.takenBin[r], R.takenSec[r] = {}, {}
        for i = 1, I.TAKEN_WINDOW do
            R.takenBin[r][i], R.takenSec[r][i] = 0, -1
        end
        R.power[r] = I.NewBelief("power " .. tostring(d.key))
        R.power[r].top = 0 -- (L2243) the top without the answer's lag (VS.Power)
        R.regen[r] = I.NewBelief("regen " .. tostring(d.key))
        I.Sample(R.power[r], "default", R.rest[r], now, 0)
        I.Sample(R.regen[r], "default", rate + spirit, now, 0)
    end
    I.TRACKED.resource = R.type
    for r = 1, R.n do
        local name = list[r].swingAura
        local j = name == nil and 0 or -1
        for i = 1, #def.auras do
            if def.auras[i].key == name then
                j = i
            end
        end
        R.swingAura[r] = j
    end
    G.n, M.n = 0, 0
    for r = 1, R.n do
        local entries = list[r].mult
        for k = 1, entries and #entries or 0 do
            local e = entries[k]
            -- each field valid or its default (a spirit of 0 or less: the out-of-combat read divides by it; a mult of 0
            -- pauses the slot, and a read under it teaches nothing); a function spirit or mp5 is read here once
            local f, sh, m, x, p = e.mult, e.share, e.spirit, e.mp5, e.mp5Mult
            f = type(f) == "number" and f >= 0 and f or nil
            sh = (type(sh) == "function" or type(sh) == "number" and sh > 0 and sh <= 1) and sh or nil
            p = type(p) == "number" and p > 0 and p or nil
            local live = f
                or sh
                or p
                or type(m) == "function"
                or type(m) == "number" and m > 0
                or type(x) == "function"
                or type(x) == "table"
                or type(x) == "number" and x > 0 -- a function may become valid at a pull
            for i = 1, live and #def.auras or 0 do
                if def.auras[i].key == e.aura then
                    M.n = M.n + 1
                    M.slot[M.n], M.aura[M.n] = r, i
                    M.mult[M.n], M.spiritDef[M.n], M.mp5Def[M.n], M.shareDef[M.n] = f or 1, m, x, sh
                    M.mp5Mult[M.n], M.energize[M.n] = p or 1, e.energize == true
                    local top = e.mp5Top
                    M.mp5Top[M.n], M.held[M.n] = type(top) == "number" and top >= 1 and top or 1, false
                    R.shaped[r] = true
                end
            end
        end
    end
    -- shortcut: a build in combat (a /reload, a spec change) times the combat entries from the build, not the pull;
    -- the next pull's CombatStart sets the real start.
    fighting, fightT = I.inCombat == true, now
    for r = 1, R.n do
        local entries = list[r].auraRegen
        for k = 1, entries and #entries or 0 do
            local e = entries[k]
            local j, tid = e.aura == nil and 0 or -1, e.talent == nil and 0 or -1 -- -1: named but not tracked
            for i = 1, #def.auras do
                if def.auras[i].key == e.aura then
                    j = i
                end
            end
            for i = 1, #def.talents do
                if def.talents[i].key == e.talent then
                    tid = def.talents[i].spell
                end
            end
            local ok = (type(e.value) == "number" or type(e.value) == "function")
                and type(e.interval) == "number"
                and e.interval > 0
            if ok and j >= 0 and tid >= 0 then
                G.n = G.n + 1
                G.slot[G.n], G.aura[G.n], G.def[G.n], G.interval[G.n] = r, j, e.value, e.interval
                G.talent[G.n], G.pause[G.n] = tid, e.pausesDecay == true
            end
        end
    end
    for a = 1, #def.abilities do
        I.Reset("resource.build.ability", a)
        local obj = def.abilities[a]
        local f = obj.usable -- the plain record's field (Engine/Schema/Tracked.lua)
        pre[a] = obj.ladder ~= false and (type(f) ~= "function" or f)
    end
    for k = 1, RECORDS do
        I.Reset("resource.build.record", k)
    end
end)

-- The declared functions, once the `now` context's names and the talent ranks are this build's (Now.lua and
-- Sources/Talents.lua build after this family).
I.OnBuilt(function(def)
    for r = 1, R.n do
        if not R.maxRead[r] then
            setMax(r, maxOf(r))
        end
        R.decay[r] = decayOf(r)
        local iv = finite(def.resources[r].decayInterval) or 0
        R.decayIv[r] = iv > 0 and iv or 0
    end
    refresh()
end)

-- Slot r's `main` or (the off hand of a main-hand slot) `off` field for `hand`: a number, or the model's function run
-- in the belief's context (I.Eval); 0 while the slot's swing aura is not believed up at `at` (default the clock; a swing's own time: rage is
-- gained at the swing) (its application after it, or its expiry at or before it). Allocates nothing.
local function perSwing(r, hand, main, off, at)
    local j, t = R.swingAura[r], at or I.clock
    if j < 0 or j > 0 and not I.AuraUpAt(1, j, t) then
        return 0 -- unit 1 is always "player" (Tracked.lua's def.units)
    end
    local v = main[r]
    if hand == 2 and R.swing[r] == 1 then
        v = off[r]
    end
    if type(v) == "function" then
        v = I.Eval(v, t) -- in the belief's context (Families/Casts.lua): a raise answers nil, counted once
    end
    return type(v) == "number" and v or 0
end

--- The spec's per-swing value of a swing-paid slot for `hand` (2: the off hand's `swingOff`; else the paying hand's),
--- 0 while its swing aura is down. Allocates nothing.
function I.SwingValue(r, hand, at)
    return perSwing(r, hand, R.swingValue, R.swingOff, at)
end

--- The spec's white-crit extra of a swing-paid slot for `hand` (its swing entry's `crit`), as I.SwingValue.
function I.SwingCrit(r, hand, at)
    return perSwing(r, hand, R.swingCrit, R.swingOffCrit, at)
end

--- The half-width of the per-swing value of a swing-paid slot for `hand` (its swing entry's `width`: a proc the belief
--- cannot see), as I.SwingValue.
function I.SwingWidth(r, hand, at)
    return perSwing(r, hand, R.swingWidth, R.swingOffWidth, at)
end

--- What a white crit of a swing-paid slot's `hand` may add besides its `crit` (its swing entry's `critMay`: a proc at a
--- chance under 1; L1969: the top allows it, the floor and the estimate never count it), as I.SwingValue.
function I.SwingCritMay(r, hand, at)
    return perSwing(r, hand, R.swingCritMay, R.swingOffCritMay, at)
end

-- The most one landed swing of `hand` (at `at`, default the clock) may pay slot r, for the top: (value + width) x the
-- top factor, its crit and the crit's possible proc (L1969). Allocates nothing.
local function topSwing(r, hand, fh, at)
    return (I.SwingValue(r, hand, at) + I.SwingWidth(r, hand, at)) * fh
        + I.SwingCrit(r, hand, at)
        + I.SwingCritMay(r, hand, at)
end

-- Swing-paid slot r's step factors, floor and top: scale -/+ spread around the declared step (1), the floor's never
-- above it and the top's never under it (L1992 hull: the range holds the declared step while the learned scale wanders;
-- a usable pin's bracket error, source C, stays inside the range). Allocates nothing.
local function stepFactors(r)
    local s, sp = R.scale[r], R.spread[r]
    local l, h = s - sp, s + sp
    return l < 1 and l or 1, h > 1 and h or 1
end

-- The floor step of a landed swing of `hand` at `at` for slot r: its value without the width (never below 0) x the
-- floor factor (stepFactors). Allocates nothing.
local function lowStep(r, hand, at)
    local v = I.SwingValue(r, hand, at) - I.SwingWidth(r, hand, at)
    return (v > 0 and v or 0) * stepFactors(r)
end

-- What entry g brings in (from, to]: `value` at each `interval` after the player's aura was applied, up to its
-- believed expiry; and, when it brings some, its last tick's time. Allocates nothing.
local function auraGain(g, from, to)
    local j, tid = G.aura[g], G.talent[g]
    if tid > 0 and VS.Talent(tid) == 0 then
        return 0
    end
    local e, ap
    if j == 0 then
        if not fighting then
            return 0
        end
        e, ap = to, fightT
    else
        e, ap = I.auras.exp0[1][j], I.auras.applied[1][j] -- unit 1 is always "player" (Tracked.lua's def.units)
        if e <= from then -- swept since: its last fall (never after the clock, so only tickTop's past `from` meets it)
            e, ap = I.auras.fellAt[1][j], I.auras.fellFrom[1][j]
        end
    end
    if e <= from then
        return 0
    end
    local iv = G.interval[g]
    if to > e then
        to = e
    end
    if from < ap then
        from = ap
    end
    if to <= from then
        return 0
    end
    local n = floor((to - ap) / iv) -- nonzero: interval > 0 (checked at build)
    return (n - floor((from - ap) / iv)) * G.value[g], ap + n * iv -- nonzero: the same
end

-- (L2319) What of entry g's gain in (from, to] (auraGain's v) est and lo take: none of a tick at or before (1e-6, a
-- rounded instant) the cast whose `now` last emptied its slot (R.emptyT): the game paid it into the pool that cast
-- spent; hi keeps it (the order at one instant is the game's). Allocates nothing.
local function tickKept(g, from, to, v)
    local e = R.emptyT[G.slot[g]] + 1e-6
    if v == 0 or e <= from then
        return v
    end
    return v - auraGain(g, from, e < to and e or to)
end

-- Player aura j up at t by its current record or by its last fall (one fall deep, as edged() and Player.lua's asOfRead
-- read it): a regen entry that fell inside an interval the fold reaches after the fall still paid up to it (L2349, SHA
-- r4). Allocates nothing.
local function upAt(j, t)
    local U = I.auras
    return I.AuraUpAt(1, j, t) or U.fellFrom[1][j] <= t and U.fellAt[1][j] > t -- unit 1 is always "player"
end

-- Slot r's rate at t as multiples of its two learned parts plus a known rate (fa x regE + fb x spE + k): wowsims's
-- (MP5 x p + S x m x min(c + s, 1) + E) x f inside the window and (MP5 x p + S x m + E) x f outside
-- (sim/core/mana.go:176-206: its all-regen multiplier p scales the spirit regen too, which `spirit` entries carry), from
-- the entries up at t: f, m and p multiply, s and mp5 add; MP5 is the learned mp5 part M plus the entries' mp5 but an
-- `energize` one's, E those. regE holds M + cS and spE (1 - c)S, so M x p + S x m' is p x regE + (m' - p c) / (1 - c) x
-- spE. The spirit regen S is spE / (1 - c); when the static share c is all of it both reads hold M + S, so S is the
-- pack's `spiritRegen` (L2382: never above the learned rate; the floor's S less I.REGEN_SPREAD until a probe measures
-- the formula), and without one the mp5 part (exact while the slot has no mp5). fa stays p + e there; k, and lo's and
-- hi's offsets, take the difference, so the top keeps all of the learned rate as S (the true ceiling). Sixth: whether
-- that declared S acts (calibrate then measures nothing: a sample would carry its error into M + S, review I1). A plain
-- slot's fb is 0. Allocates nothing.
-- shortcut: an entry whose p exceeds its spirit multiple (an `mp5Mult` with no `spirit`) makes fb negative, so the
-- spirit term of the band's lo and hi swap sides; the estimate is exact. Upgrade by taking the band's ends apart when a
-- pack declares one (the shared all-regen entry has m = p).
-- (L2350) Fourth and fifth: lo's and hi's known rate less the estimate's (0 without a ranged `energize` entry). A held
-- ranged entry stays in the learned part (readAt nets none of it: outside an `mp5Mult` entry nothing moves), so the
-- estimate takes its amount E back out x p and adds E while up (an `mp5Mult` aura up: (p - 1) E less); the floor the top H the
-- same way; the top nothing, until a probe shows the client's read holds a periodic energize (l2350-ruling.md). An
-- unheld one up adds its low end to the floor, E to the estimate and H to the top.
local function coefAt(r, t, inside)
    local f, m, s, p, k, kE, nE, nL, nH, dL, dH = 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0
    for i = 1, M.n do
        if M.slot[i] == r then
            local j = M.aura[i]
            local held, ranged = M.held[i], M.energize[i] and M.mp5Top[i] > 1
            if upAt(j, t) then
                f, m, s, p = f * M.mult[i], m * M.spirit[i], s + M.share[i], p * M.mp5Mult[i]
                if M.energize[i] then
                    kE = kE + M.mp5[i]
                    if ranged then
                        dL = dL + (held and M.mp5Hi[i] or M.mp5Lo[i]) - M.mp5[i]
                        dH = dH + (held and 0 or M.mp5Hi[i]) - M.mp5[i]
                    end
                else
                    k = k + M.mp5[i]
                end
            end
            if held and ranged then
                nE, nL, nH = nE - M.mp5[i], nL + M.mp5[i] - M.mp5Hi[i], nH + M.mp5[i]
            end
        end
    end
    if not R.fsr[r] then
        return f, 0, f * (k + kE + nE), f * (nL + dL), f * (nH + dH)
    end
    k = k * p + kE + nE * p
    local c = R.share[r]
    -- outside 1 + e / (1 - c) = (m - p c) / (1 - c), written so p = 1 computes what it did before p existed
    local fa, fb, e = p, 1, m - 1 - (p - 1) * c
    if inside then
        fb, e = 0, m * (c + s < 1 and c + s or 1) - p * c
    end
    local acts = false
    if c < 1 then
        fb = fb + e / (1 - c) -- nonzero: c < 1
    else
        fa = fa + e
        local S = R.spReg[r]
        acts = S > 0 and e > 0
        if acts then -- (L2382) e < 0 (an mp5Mult over its spirit multiple): all of it as S keeps lo low
            local sE, sL, rE, rL = S, S * (1 - I.REGEN_SPREAD), R.regE[r], R.regL[r]
            sE, sL = sE < rE and sE or rE, sL < rL and sL or rL
            local d = e * (rE - sE) -- est: p x regE + e x S, not (p + e) x regE
            k, dL, dH = k - d, dL + d - e * (rL - sL), dH + d
        end
    end
    return f * fa, f * fb, f * k, f * (nL * p + dL), f * (nH * p + dH), acts
end

-- The entries of slot r up at t as the out-of-combat read sees them: their whole-rate multiple f, their summed mp5,
-- whether a `spirit` or an `mp5Mult` one is up (the game's pair then mixes the parts: no news), and the summed share s
-- of the share-only ones (a regen-while-casting aura: the pair mixes them by a known share, which the read unmixes; aura
-- audit C9). Allocates nothing.
local function readAt(r, t)
    local f, k, mixed, s = 1, 0, false, 0
    for i = 1, M.n do
        if M.slot[i] == r then
            local j = M.aura[i]
            if I.AuraUpAt(1, j, t) then
                -- (L2350) a ranged energize stays in the stored rate (coefAt takes it out per bound)
                f, k = f * M.mult[i], k + (M.energize[i] and M.mp5Top[i] > 1 and 0 or M.mp5[i])
                mixed = mixed or M.spirit[i] ~= 1 or M.mp5Mult[i] ~= 1
                s = s + (M.spirit[i] == 1 and M.share[i] or 0)
            end
        end
    end
    return f, k, mixed, s
end
local pendAct = {} -- by slot: an `fsr` slot's casting read under a share-only entry, unmixed at its spirit read (-1 none)

-- (L2350) Slot r's stored read at t netted its entries up at t: they are held (coefAt). Allocates nothing.
local function hold(r, t)
    for i = 1, M.n do
        if M.slot[i] == r then
            M.held[i] = I.AuraUpAt(1, M.aura[i], t)
        end
    end
end

-- Slot r's regen weights over (from, from + dt]: the integrals of coefAt's fa, fb and k, split at the window's end and
-- at every entry's aura edge inside it (each piece read at its start: no edge lies inside it, and a midpoint of a
-- sub-ulp piece rounds onto its end); dt, 0 and 0 for a plain slot. The window is the latest one: a bound over a past
-- interval that held an earlier window is approximate. Fourth and fifth: lo's and hi's known gain less the estimate's
-- (coefAt's). Allocates nothing.
local function spans(r, from, dt)
    if not R.shaped[r] then
        return dt, 0, 0, 0, 0
    end
    local to, a, b, k, t, dl, dh = from + dt, 0, 0, 0, from, 0, 0
    local u = R.fsr[r] and R.fsrUntil[r] or -1
    while t < to do
        local nxt = u > t and u < to and u or to
        for i = 1, M.n do
            if M.slot[i] == r then
                local j = M.aura[i]
                local U = I.auras
                local ap, e, fa, ff = U.applied[1][j], U.exp0[1][j], U.fellAt[1][j], U.fellFrom[1][j]
                nxt = ap > t and ap < nxt and ap or nxt
                nxt = e > t and e < nxt and e or nxt
                nxt = fa > t and fa < nxt and fa or nxt -- the last fall's edges (coefAt's upAt)
                nxt = ff > t and ff < nxt and ff or nxt
            end
        end
        local fa, fb, kk, ql, qh = coefAt(r, t, t < u)
        local w = nxt - t
        a, b, k, t, dl, dh = a + fa * w, b + fb * w, k + kk * w, nxt, dl + ql * w, dh + qh * w
    end
    return a, b, k, dl, dh
end

-- (L2349, L1800 p111) The client shows mana in I.REGEN_STEP steps at a phase the belief does not see: from a grid
-- anchor g to `now` only ceil((now - g) / step) - 1 steps surely showed (strictly: a step stamped at `now` may not show
-- yet). The floor's regen over the rest, (0, step], is what it has not surely paid. Allocates nothing.
local function cutFrom(r, g, now)
    if now <= g then
        return 0
    end
    local step = I.REGEN_STEP
    local k = ceil((now - g) / step - 1e-6) - 1 -- nonzero: the row's step > 0; 1e-6: a whole step's float noise
    local from = g + (k > 0 and k or 0) * step
    local a, b, kk, dl = spans(r, from, now - from)
    return R.regL[r] * a + R.spL[r] * b + kk + dl
end

-- (L2349) What of mana slot r's floor regen to `now` no whole client step has surely paid, counted from the grid's
-- anchor (R.gridT: the floor's last fact, or where it left the maximum). The client's steps keep their phase through
-- a rate change (the pool keeps what it paid: CORE-REGEN r2 trace), so only the trailing part step is cut, at
-- the rates spanning it. The estimate and the top stay continuous. 0 for a slot off mana or paid by swings.
-- Allocates nothing.
local function gridCut(r, now)
    if R.type[r] ~= MANA or R.swing[r] ~= 0 then
        return 0
    end
    -- (CORE-REGEN-LOOPS) less 1e-9: a fact's floor carries the regen since its anchor (a late yes's c + the lag's
    -- regen) and the cut takes it back off in a second sum, which rounds an ulp under the fact; a press gate's
    -- `lo >= cost` then waited a whole step (traced: fight 19, at 102.5 - 1.4e-14)
    local c = cutFrom(r, R.gridT[r], now)
    return c > 1e-9 and c - 1e-9 or 0
end

-- (L2349) After a fact set slot r's floor at t (`was`: the floor, lo0 + over, before it), the grid counts from t when
-- the floor moved (a fact that left it, a modelled floor kept, keeps its grid); t is when the client read the pool, so
-- a late fact's anchor may sit before the grid a newer one started (the floor is the late fact's now). Allocates nothing.
local function regrid(r, was, t)
    if R.type[r] == MANA and abs(R.lo0[r] + R.over[r] - was) > 1e-9 then
        R.gridT[r] = t
    end
end

-- No decay while a `pausesDecay` entry's player aura of slot r is up (a gain-over-time aura that stops decay, in game):
-- false while one is up through `to`, else when in (from, to] the decay runs from (the latest expiry in it, or `from`).
local function decayFrom(r, from, to)
    local start = from
    for g = 1, G.n do
        local j, tid = G.aura[g], G.talent[g]
        local learned = tid == 0 or VS.Talent(tid) ~= 0 -- auraGain's talent gate
        if learned and G.pause[g] and G.slot[g] == r and j > 0 and I.auras.applied[1][j] <= to then
            local e = I.auras.exp0[1][j]
            if e > to then
                return false
            elseif e > start then
                start = e
            end
        end
    end
    return start
end

-- One stepped decay quantum of slot r at t: the interval down by decay x interval, never below rest, as a `modelled`
-- sample at t, kept out of the regen measurement; the next one an interval later, none once the estimate rests (a top
-- above it then keeps the grid: topBeat).
local function beat(r, t)
    local rest, step, before = R.rest[r], R.decay[r] * R.decayIv[r], R.est0[r]
    stepped(r, t) -- (L2257) a band stamped before the quantum shows the value before it: held for its delay
    -- (L2257) a live band at most a point wide reads exact at its low end (the bar's whole point) while the truth may
    -- sit up to its top: the top's quantum comes off that top while the record's top still sits in the band
    local h, top = step, R.bandHi[r] - I.EPS
    if R.bandOn[r] and R.banded[r] and R.hi0[r] >= R.bandLo[r] and R.hi0[r] < top then
        h = step - (top - R.hi0[r])
    end
    apply(r, "decay", step, step, h)
    if R.est0[r] ~= before then
        R.pinDelta[r], R.pinOwn[r] = R.pinDelta[r] + R.est0[r] - before, true
        I.Sample(R.power[r], "modelled", R.est0[r], t, Obs.CombatEnd)
    end
    R.decayNext[r] = R.est0[r] > rest and t + R.decayIv[r] or 0
    R.topNext[r] = R.decayNext[r] == 0 and R.hi0[r] > rest and t + R.decayIv[r] or 0
end

-- The top's quantum of slot r at t while the estimate rests: whole quanta on the estimate's grid, so it never sits
-- under a stepped truth. Allocates nothing.
local function topBeat(r, t)
    local rest, h = R.rest[r], R.hi0[r] - R.decay[r] * R.decayIv[r]
    apply(r, "decay.top", nil, nil, h > rest and h or rest)
    R.topNext[r] = h > rest and t + R.decayIv[r] or 0
end

-- Continuous regen between pins (swing-paid slots move only at swings), then aura-gated regen, kept out of the
-- regen measurement like our own casts' changes (pinDelta), then the decay: ticks before quanta at the same instant.
I.OnAdvance(function(from, to)
    local dt = to - from
    for r = 1, R.n do
        local learned = R.regH[r] ~= 0 or R.spH[r] ~= 0
        if R.swing[r] == 0 and (learned or R.shaped[r]) then
            local a, b, k, dl, dh = spans(r, from, dt)
            if learned or k ~= 0 or dl ~= 0 or dh ~= 0 then -- no learned regen still gains an `mp5` entry's k (VS.Power)
                apply(
                    r,
                    "regen",
                    R.est0[r] + R.regE[r] * a + R.spE[r] * b + k,
                    R.lo0[r] + R.regL[r] * a + R.spL[r] * b + k + dl,
                    R.hi0[r] + R.regH[r] * a + R.spH[r] * b + k + dh
                )
                R.pinA[r], R.pinB[r] = R.pinA[r] + a, R.pinB[r] + b
                R.pinDelta[r] = R.pinDelta[r] + k -- an `mp5` entry's known gain, kept out of the measurement
                norm(r)
            end
            if R.type[r] == MANA then -- (L2349) the floor's step grid
                if R.lo0[r] + R.over[r] >= R.max[r] then
                    R.gridT[r] = to -- a floor at the maximum is a fact: the steps count from where it leaves it
                end
            end
        end
    end
    for g = 1, G.n do
        local v, tick = auraGain(g, from, to)
        if v ~= 0 then
            local r = G.slot[g]
            local k = tickKept(g, from, to, v)
            stepped(r, tick)
            seen(r, tick, OTHER)
            apply(r, "tick", k, k, v)
            R.pinDelta[r], R.pinOwn[r] = R.pinDelta[r] + k, true
            moved(r, to)
            norm(r)
        end
    end
    if fighting then
        return
    end
    -- Out of combat a decaying slot falls toward rest at its decay rate (never below it), kept out of the regen
    -- measurement like the aura-gated ticks; it resumes from a tick aura's expiry.
    for r = 1, R.n do
        local d = R.decay[r]
        local start = d > 0 and decayFrom(r, from, to)
        if R.decayIv[r] > 0 then
            -- quanta while the estimate is above rest; with it resting, a top above it keeps the grid in the same fold,
            -- so lo and hi reach rest too (decayAhead counts the same quanta)
            if not start then
                R.decayNext[r], R.topNext[r] = 0, 0
            elseif start > from or R.decayNext[r] == 0 and R.est0[r] > R.rest[r] then
                R.decayNext[r], R.topNext[r] = start, 0 -- it starts: at a tick aura's expiry, or at a rise above rest
            elseif R.decayNext[r] == 0 and R.topNext[r] == 0 and R.hi0[r] > R.rest[r] then
                R.topNext[r] = start + R.decayIv[r] -- a top risen over the resting estimate: the latest a truth's can be
            end
            while R.decayNext[r] > 0 and R.decayNext[r] <= to do
                beat(r, R.decayNext[r])
            end
            while R.topNext[r] > 0 and R.topNext[r] <= to do
                topBeat(r, R.topNext[r])
            end
        elseif start then
            local drop, before = d * (to - start), R.est0[r]
            apply(r, "decay", drop, drop, drop)
            if R.est0[r] ~= before then
                R.pinDelta[r], R.pinOwn[r] = R.pinDelta[r] + R.est0[r] - before, true
                I.Sample(R.power[r], "modelled", R.est0[r], to, Obs.CombatEnd)
            end
        end
    end
end)

--- A swing-paid slot's model value per second of swinging: each paying hand's value x its hit rate / its believed
--- speed (a hand with no speed adds nothing). Allocates nothing.
function I.SwingPerSecond(r)
    local h = R.swing[r]
    local per, speed = 0, I.SwingSpeedEst(h)
    if speed > 0 then
        per = I.SwingValue(r) * hitRate[h] / speed -- nonzero: speed > 0 checked
    end
    local off = h == 1 and R.swingOff[r] ~= 0 and I.SwingSpeedEst(2) or 0
    if off > 0 then
        per = per + I.SwingValue(r, 2) * hitRate[2] / off -- nonzero: off > 0 checked
    end
    return per
end

-- One measurement m of a continuous part of slot r (its declared rate ref, its EMA E/L/H and deviation D) into that
-- part's EMA (TDF calibrate). False when m is noise (a missed spend, a cap) or the part has no declared rate. A part
-- declared 0 with a `bound` (an `fsr` slot's mp5 part: the slot's declared total) learns any m in [0, bound x
-- REGEN_RATIO] instead of the ratio test. `high`: how far m may read over the truth (a band pair's stamps, crossing;
-- a flip pair's late first yes, pin; 0: none); Q, its EMA beside E's, makes E - Q the EMA of the samples' lower ends,
-- and L = E - max(spread, Q) is at most that. `capped` (a flip pair's): the sample's lower end is m - high only where
-- that is over E - Q; a sample under it is its own (L2234: most flips come on time, so the worst-case high on every
-- pair took up to 17% off the floor rate and the icon waited at costs), so E - Q still averages ends at or under the
-- truth. On a plain slot and an `fsr` mp5 part that is at or under the true rate (owner: the floor's rate never
-- above the true regen) while each stamp is at most band.stamp late and never early, the seed is at or under the truth
-- and the true rate holds over the EMA's memory; an `fsr` spirit part's sample prices the mp5 part at regE, so its low
-- also needs regE at or over the mp5 truth (L1975).
local function ema(r, m, ref, E, L, H, D, bound, Q, high, capped)
    local scale = ref
    if ref == 0 then
        scale = bound or 0
        if scale <= 0 or m < 0 or m > scale * I.REGEN_RATIO then
            return false
        end
    else
        local ratio = m / ref -- nonzero: ref ~= 0 checked
        if ratio < 1 / I.REGEN_RATIO or ratio > I.REGEN_RATIO then
            return false
        end
    end
    -- the spread floor is REGEN_SPREAD_MIN times the reference m is measured against (calibrate's ratio: x 1)
    if capped then
        local over = m - (E[r] - Q[r])
        high = over < 0 and 0 or (over < high and over or high)
    end
    local est, dev, spread = Stats.Ema(E[r], D[r], m, I.ALPHA, abs(scale) * I.REGEN_SPREAD_MIN)
    local q = Q[r] + I.ALPHA * (high - Q[r])
    D[r], Q[r] = dev, q
    E[r], L[r], H[r] = est, est - (spread > q and spread or q), est + spread
    return true
end

-- Whether x (a time, 0: none) lies in [from, to]: an edge at the interval's first instant still moves the game's
-- first tick after it.
local function within(x, from, to)
    return x > 0 and x >= from and x <= to
end

-- Whether a regen entry of slot r was applied or ended in [from, to]: the rate changed inside the interval. A record
-- already swept keeps its latest fall (fellAt, fellFrom). Allocates nothing.
local function edged(r, from, to)
    local U = I.auras
    for i = 1, M.n do
        if M.slot[i] == r then
            local j = M.aura[i]
            if
                within(U.applied[1][j], from, to)
                or within(U.exp0[1][j], from, to)
                or within(U.fellAt[1][j], from, to)
                or within(U.fellFrom[1][j], from, to)
            then
                return true
            end
        end
    end
    return false
end

-- One measured ratio of swing-paid slot r's landed step to its model's into the step scale. Allocates nothing.
local function rescale(r, ratio, t, event)
    if ratio < 1 / I.REGEN_RATIO or ratio > I.REGEN_RATIO then
        return -- noise: a missed spend, a cap
    end
    local scale, dev, spread = Stats.Ema(R.scale[r], R.dev[r], ratio, I.ALPHA, I.REGEN_SPREAD_MIN) -- floor x 1: a ratio
    R.scale[r], R.dev[r], R.spread[r] = scale, dev, spread
    I.Sample(R.regen[r], "modelled", scale * I.SwingPerSecond(r), t, event)
end

-- One regen measurement m (per second, between two pins ending at t) into the slot's regen (the EMA, TDF
-- calibrate); a swing-paid slot's step scale is measured per booked step instead (pin's window, rescale). A shaped
-- slot's m is the gain over the pins' interval, split by its weights (pinA, pinB; spans): with no time outside the
-- window it measures the mp5 part (or the whole unscaled rate) as gain / pinA; with at least I.PIN_GAP outside, the
-- spirit part as (gain - mp5 x pinA) / pinB; a shorter time outside is no measurement. On an `fsr` slot an interval
-- holding a regen entry's edge is none either: the game lands the new rate on its tick grid, so the gain is off by up
-- to one tick of it, and a multiplied spirit rate's first tick dwarfs the parts it would measure (a plain slot's
-- whole-rate `mult` keeps its tick error small next to the interval's gain, and still measures). `a`, `b`: the
-- interval's weights (pinA, pinB between two pins; spans between two band crossings), `from`: its start, `event`: what
-- measured it (Obs.Usable: a flip pair, its high capped in ema), `low`: the lowest m the interval allows (a band
-- pair's, crossing; a flip pair's, pin; nil: m).
local function calibrate(r, m, t, a, b, from, event, low)
    local high, flip = low and m - low or 0, event == Obs.Usable
    if R.shaped[r] then
        local ok
        local u = R.fsr[r] and R.fsrUntil[r] or 0
        -- (L1967, L1800 p111) the first server sync after the window's end pays the interval since the sync before at
        -- the new rate: the value jumps up by up to that interval x the rate change, up to I.REGEN_SYNC after the end.
        -- A pair that may hold it keeps the spirit part's estimate and at the call may only lower the floor or raise the
        -- top (skipped whole, a steady caster learned nothing: MM Turret). It still teaches the deviation and read-high
        -- (spDev, spQ), so a later clean pair may narrow the range: keeping them as they were hid nothing and left the
        -- rule-end regen step on an unlearned floor (Survival Turret shipped loOver 4 -> 16; keeping the larger, default
        -- 181 over its floor 168). The step is L2124's (REGEN), which revisits these spreads once it models the step.
        -- shortcut: only the latest window's end; a pin pair across a spend whose earlier window ended inside it may
        -- still hold that sync (no trace shows one: re-read if REGEN's synced world moves an `fsr` floor over truth)
        local sync = u > 0 and t > u and from < u + I.REGEN_SYNC
        if sync and b < I.PIN_GAP then
            return
        end
        -- spans reads the latest window: an entry edge after the interval (a band pair folded after its stamp) hides
        -- the window the interval held, and its share would land on the wrong part (band-edge round 1: 25 for 15.4)
        local to = I.clock > t and I.clock or t
        if R.fsr[r] and edged(r, from, to) or to > t and edged(r, t, to) then
            return -- the game's ticks put the new rate on a grid the belief does not see: off by up to a tick of it
        end
        local _, _, _, _, _, acts = coefAt(r, t, false) -- no edge in the interval: its entries as at t
        if acts then
            return -- (L2382 review I1) priced on the declared S: a sample would carry its error into M + S
        elseif b <= 0 and a > 0 then
            local bound = R.fsr[r] and R.decl[r] + R.spDecl[r] or nil
            ok = ema(r, m / a, R.decl[r], R.regE, R.regL, R.regH, R.dev, bound, R.regQ, high / a, flip) -- a > 0 checked
        elseif b >= I.PIN_GAP then
            local e, l, h = R.spE[r], R.spL[r], R.spH[r]
            ok = ema(r, (m - R.regE[r] * a) / b, R.spDecl[r], R.spE, R.spL, R.spH, R.spDev, nil, R.spQ, high / b, flip) -- b >= 1
            if ok and sync then
                R.spE[r], R.spH[r], R.spL[r] = e, R.spH[r] > h and R.spH[r] or h, R.spL[r] < l and R.spL[r] or l
            end
        end
        if ok then
            I.Sample(R.regen[r], "modelled", R.regE[r] + R.spE[r], t, event)
        end
        return
    end
    if ema(r, m, R.decl[r], R.regE, R.regL, R.regH, R.dev, nil, R.regQ, high, flip) then
        I.Sample(R.regen[r], "modelled", R.regE[r], t, event)
    end
end

-- (L2234) The most regen over an exact flip's lag (usable.shows + band.stamp) before t: how far the truth may sit over
-- a yes's value. Allocates nothing.
local function lateOver(r, t)
    local late = I.GAIN_SHOWS + I.BAND_STAMP
    local a, b, k, _, dh = spans(r, t - late, late)
    return R.regH[r] * a + R.spH[r] * b + k + dh
end

-- Pins slot r at t to [v, v + width]; when this pin and the previous one both measure (exact, or `mid`), the regen
-- between them is a measurement. `origin` is "pinned" (a usability flip) or "observed" (an exact read). A wide flip
-- is a bound: it clamps the estimate into the range, never moves one already inside it; a read takes the midpoint.
-- `top` (optional): the top when above v + width, the ceiling only (the estimate, the midpoint and the floor's model keep
-- v + width). `at` (optional): when the client read the value (a late read's stamp; default t), the step grid's anchor.
local function pin(r, v, width, t, origin, event, mid, top, at)
    local exact = width <= 0
    local measures = exact or mid == true
    local vm = mid and v + width / 2 or v
    local dt = t - R.pinT[r]
    if R.swing[r] > 0 then
        -- a swing-paid slot's gain comes in steps: between two pins a second or two apart it is 0, 1 or 2 of them, and
        -- that lumpiness alone (the low ratios refused as noise, the high ones kept) pulled the scale to 1.3 within 15 s,
        -- its floor step above the true one (GAP AC); chained measuring pins add up until SWING_STEPS steps are due
        -- (bounded in time too: a hand idle past its swing plus I.LIFT_WINDOW, or with no step, starts it over)
        local h, step = R.swing[r], I.SwingValue(r, R.swing[r])
        if measures and R.pinValid[r] and step > 0 and t - swT[h] <= I.SwingSpeedEst(h) + I.LIFT_WINDOW then
            -- pins at one instant (several cost thresholds flipping at once) re-estimate one value: the window's ends
            -- are each instant's latest (it closes at the next instant's first pin, before that pin adds its interval)
            if dt > 1e-6 then
                if R.swAccV[r] >= I.SWING_STEPS * step and settled(R.pinT[r]) then
                    rescale(r, R.swAccG[r] / R.swAccV[r], t, Obs.Usable) -- nonzero: SWING_STEPS x step > 0
                    R.swAccG[r], R.swAccT[r], R.swAccV[r] = 0, 0, 0
                end
                -- an interval holding a gain the belief knows besides the swings (our cast's, a refund, a periodic or
                -- decay step, a hit taken, a crit's extra), or a refund it has not booked yet (I.RefundPending, L1832),
                -- adds nothing: the scale measures swings only (the old per-interval filter refused such intervals);
                -- the instant keeps that verdict for its re-estimates
                -- A swing's own lift (I.ResourceMayGain at PLAYER_SWING, L2379) is no unseen gain: its row books the
                -- step. shortcut: a pack's possible gain (I.ResourceMayGain) is not held out of the swing scale's
                -- window: none declares one on a swing-paid slot; mark that call's own time if one does (R.mayT is
                -- every swing's now, so `R.mayT[r] >= R.pinT[r]` would void every window)
                local own = R.pinOwn[r] or I.RefundPending(r, t)
                R.pinSkip[r] = own
                if own then
                    R.skipFrom[r], R.skipTo[r] = R.pinT[r], t
                else
                    if R.swAccT[r] == 0 then
                        R.swFrom[r] = R.pinT[r]
                    end
                    R.swAccG[r], R.swAccT[r] = R.swAccG[r] + vm - R.pinV[r] - R.pinDelta[r], R.swAccT[r] + dt
                    R.swAccV[r] = R.swAccV[r] + R.swOpenV[r]
                end
            elseif R.pinOwn[r] or I.RefundPending(r, t) then
                R.pinSkip[r] = true -- a known gain between pins of one instant: its re-estimate is none of the window's
            elseif R.swAccT[r] > 0 and not R.pinSkip[r] then
                R.swAccG[r] = R.swAccG[r] + vm - R.pinV[r] - R.pinDelta[r]
            end
        else
            R.swAccG[r], R.swAccT[r], R.swAccV[r], R.pinSkip[r] = 0, 0, 0, false
        end
    elseif measures and R.pinValid[r] and dt >= I.PIN_GAP and not I.RefundPending(r, t) then
        -- (L1832) a refund unsettled on the slot: the pin holds what the server gave back, the belief not yet: the
        -- window measures nothing
        local gain = vm - R.pinV[r] - R.pinDelta[r]
        -- A gain a cast may have given at or after the window's start (I.ResourceMayGain; a pin at its own stamp
        -- included: one frame per event time) is in the pin or not, unseen: the window measures nothing, unless (L2349)
        -- no whole gain fits in it (the most the truth gained, the end's late yes included, under the least amount
        -- declared since the start) and it holds no ranged gain booked at its mean (CORE-REGEN-LOOPS r3: that roll's
        -- distance from the mean reads as regen, and with only the low windows kept it drove the rate under the truth:
        -- traced, 13.84 -> 11.85). It then measures either way: no whole gain came, so the reading is
        -- regen; kept only when lowering, pin jitter ratcheted the rate under the truth (traced, 158.6-183.4). Without it a
        -- gain declared on nearly every cast stopped the slot's learning at its last value.
        local may = R.mayT[r] >= R.pinT[r] - 1e-6
        if
            not may
            or R.mayD[r] > 0
                and R.rollT[r] < R.pinT[r] - 1e-6 -- (r4) one folded before the start pin in its frame included
                and gain + (origin == "pinned" and exact and lateOver(r, t) or 0) < R.mayD[r]
        then
            local m = R.shaped[r] and gain or gain / dt -- nonzero: dt >= PIN_GAP (1 s)
            -- (L2234) the first pin's truth may sit up to pinOver over its value (a late yes): the gain's floor side.
            -- (CORE-REGEN-LOOPS r4) A chance gain's window may hold a gain no pack books (an unseen refund reads as
            -- regen): its floor side is 0, so the capped high (ema) keeps a raise out of the floor's average (E - Q) for
            -- later samples too, and the floor's rate never rises on it (belief-range-is-a-range); est learns both ways
            local low = may and 0 or gain - R.pinOver[r]
            local l, sl = R.regL[r], R.spL[r]
            calibrate(r, m, t, R.pinA[r], R.pinB[r], R.pinT[r], Obs.Usable, R.shaped[r] and low or low / dt)
            if may then
                R.regL[r], R.spL[r] = R.regL[r] < l and R.regL[r] or l, R.spL[r] < sl and R.spL[r] or sl
            end
        end
    end
    local was = R.lo0[r] + R.over[r]
    local est = v + width / 2
    if origin == "pinned" then
        est = R.est0[r] < v and v or (R.est0[r] > v + width and v + width or R.est0[r])
    end
    apply(r, "pin", est, v, top and top > v + width and top or v + width)
    cut(r, 0, 0, 0, true) -- (L2188) a measurement: a refund given before it is gone from every side (crossed() aside)
    R.topT[r] = t -- (L1828) a fact under the top (from crossed(), the believed top: crossed voids the window)
    R.snapT[r] = -1e9 -- an anchor, not a snap
    R.pinT[r], R.pinV[r], R.pinDelta[r], R.pinValid[r], R.pinOwn[r] = t, vm, 0, measures, false
    if R.mayT[r] < t - 1e-6 then -- (L2349) a chance gain in this pin's own frame opens the next window too
        R.mayD[r] = 0
    end
    -- (L2234) an exact flip's yes lags the value's crossing by up to usable.shows, and the value moves in regen steps
    -- (band.stamp; usable.shows unmeasured in game, band.stamp measured on mana, L1800 p111): the truth may sit the
    -- most regen over that (by the window's spans, as the flip's width) above its cost
    R.pinOver[r] = origin == "pinned" and exact and lateOver(r, t) or 0
    for h = 1, 2 do -- (L2168) a yes's lift folded before this pin is placed anew: none to take back
        if backR[h] == r then
            backR[h] = 0
        end
    end
    R.swOpenV[r] = 0
    R.pinA[r], R.pinB[r] = 0, 0
    remeasure(r, was, origin == "pinned" and v + width or -1) -- an exact read leaves no model above it
    regrid(r, was, at or t)
    I.Sample(R.power[r], origin, R.est0[r], t, event)
end

-- Whether slot r's live band already showed a gain of d at t (the display ahead of our event): its low end rose by d,
-- less a cell, within the margin before it. One rise shows one gain. Allocates nothing.
local function shownGain(r, d, t)
    local by = R.roseBy[r]
    if not R.bandOn[r] or not nearStamp(t, R.roseT[r], "after", false, r) or by <= 0 or by < d - R.max[r] / 100 then
        return false
    end
    R.roseBy[r] = 0
    return true
end

-- The top of a band [lo, hi): a closed cell's is itself.
local function bandTop(lo, hi)
    return hi > lo and hi - I.EPS or hi
end

-- (L1828) Whether a yes at c on slot r at t jumps the top: the believed top, plus the most regen since a fact last
-- set it (R.topT: that regen counted twice, a slack for a learned rate under the truth), is still under c, so a gain
-- the belief has not booked came since. With no such fact, never; nor on a swing-paid slot (no regen slack: a yes over
-- its top is a swing's rage the row has not booked yet, the swing branch's ground). Allocates nothing.
local function jump(r, c, t)
    local from = R.topT[r]
    if from <= NEG or R.swing[r] > 0 then
        return false
    end
    local a, b, k, _, dh = spans(r, from, t > from and t - from or 0)
    return R.hi0[r] + R.regH[r] * a + R.spH[r] * b + k + dh < c - I.EPS - 1e-9
end

-- One rung of the cost ladder: the resource was at least `c` (affordable) or below it, `lag` before t. A late bound
-- is moved by the most regen could have changed it; a late short one is dropped if it then conflicts with the floor,
-- and an affordable one above the believed top opens the top to the maximum, as a timely one does; while a band is live
-- only the side it contradicts yields (L1675): a yes leaves the band's top (c past it: lo = hi = c), a short answer the
-- band's low end (the record's bounds may lie inside the band, or the band be held), or the top when the floor's own
-- regen over the usability lag explains the answer (edgeFloor, L1946: no proof against the floor). True when it moved
-- the estimate (a snap: the estimate now stands on this rung, so the caller writes a `pinned` sample).
local function ladder(r, c, affordable, t, lag)
    if lag > 0 and R.swing[r] == 0 then
        local a, b, k, dl, dh = spans(r, t - lag, lag)
        if affordable then
            c = c + R.regL[r] * a + R.spL[r] * b + k + dl
            c = c < R.max[r] and c or R.max[r] -- the pool caps the regen since the answer
        else
            c = c + R.regH[r] * a + R.spH[r] * b + k + dh
            if c - I.EPS < R.lo0[r] then
                return false
            end
        end
    end
    local was = R.lo0[r] + R.over[r]
    local e0, l0, h0, bLo = R.est0[r], R.lo0[r], R.hi0[r], R.bandLo[r]
    local jumped = affordable and jump(r, c, t)
    -- a yes above the believed top: a gain the belief did not see (a refill: a potion, a pause, a mana return) put the
    -- slot anywhere from c to its maximum; a bound, never the pin [c, c] (GAP V)
    local e, l, h = bound(
        e0,
        R.lo0[r],
        h0,
        affordable and "yes" or "short",
        c,
        R.bandOn[r],
        bLo,
        bandTop(bLo, R.bandHi[r]),
        edgeFloor,
        R.max[r]
    )
    if keepTop and not affordable then
        h = h0 -- (L2379) the swing's lift stays in the top: the answer may predate it; est and lo take the cut
    end
    -- (L2243) the published top (the record's plus R.topLag) never rises by a lag over the published top before: a top
    -- this rung opens ends as much of the lag (a live band's ceiling holds)
    local lagged = R.topLag[r]
    local top, pubTop = h + lagged, h0 + lagged
    if not affordable and R.swing[r] == 0 then
        -- the client read the pool up to usable.shows before the answer, and the value moves in regen steps
        -- (band.stamp): the truth may sit the most regen over that above the cost; the published top keeps it, the
        -- record's top stays the answer's (a rage slot's swing steps are out of this)
        local late = I.GAIN_SHOWS + I.BAND_STAMP
        local a, b, k, _, dh = spans(r, t - lag - late, late)
        top = c - I.EPS + R.regH[r] * a + R.spH[r] * b + k + dh
    end
    top = top < pubTop and top or pubTop
    lagged = top > h and top - h or 0
    apply(r, "rung", e, l, h)
    R.topLag[r] = lagged
    cut(r, e0, l0, h0)
    local snapped = affordable and e0 < c or not affordable and e0 > c - I.EPS
    if snapped then
        R.snapT[r] = t
    end
    if affordable then
        if h0 < c then
            R.capT[r] = -1e9 -- a usable answer above the top: the short one is contradicted, the read stands
        end
        if jumped then
            -- (L1828) a short answer before it saw the pool without that gain, so it caps no refund dated before it
            -- (I.Refund's top: the client may show an avoid's refund between our spend and the avoid row)
            R.jumpT[r], R.sinceShort[r] = t, math.huge
            R.pinValid[r] = false -- and the pin window holding it measures nothing (as an unbooked gain's, L1832)
        end
    else
        local top = c - I.EPS
        if h0 > top and not keepTop then
            R.topT[r] = t - lag -- the answer cut the top: a fact under it (L1828)
        end
        if was >= top then
            R.capT[r], R.capB[r] = t, false
        elseif R.swing[r] == 0 then
            -- one poll answers every ability: a dearer one's top well above the floor says nothing of it; a floor inside the
            -- ready wait of this top would show ready on the poll the client said short
            local band = VS.Regen(R.type[r], t).est * I.CAP_WAIT
            if was + band >= top and (R.capT[r] ~= t or (R.capB[r] and top - band < R.capB[r])) then
                R.capT[r], R.capB[r] = t, top - band
            end
        end
    end
    remeasure(r, was, affordable and R.max[r] or c - I.EPS)
    if affordable then
        regrid(r, was, t - lag) -- the answer's floor is the pool's when the client read it, plus the floor's regen since
    end
    -- (L2349, CORE-REGEN-LOOPS) a short answer is a ceiling, no read: the floor it lowers keeps its grid (a new one
    -- there published its top, c - EPS, over a truth up to a step under the continuous floor)
    return snapped
end

-- The lift a swing whose wound is still in flight can owe: its wound comes within the longest landing lag (the
-- swing.land row's off hand, Rows.lua's pair window), so an older lift is nobody's.
I.LIFT_WINDOW = I.Lat.lag("swing.land", 2)

-- Swing-paid slot r was at e, lo, hi before a rung at t moved it: what it lifted is owed by a swing at or before t
-- whose wound has not landed yet (I.On(Obs.Swing)). A lift older than the window is dropped first; a rung that lifts
-- nothing leaves liftT. Two lifts in one window pool, so a swing between them may pay the first's share too: est then
-- runs low and lo stays a floor (the safe side; keeping them apart per swing would let an off hand's late wound pay
-- the first lift twice). A short answer in the window (a cut) is not netted: the wound's step lands on the clamped
-- est and hi, which overshoot until the next answer, while lo (the simulation's reading) only takes its low edge.
-- Allocates nothing.
-- The rage is in at PLAYER_SWING, its wound about 0.47 s later: checkpoint R1, measured by the user 2026-10-20 ("Rage is
-- gained on swing, not on combat log entry").
local function owe(r, e, lo, hi, t)
    if R.swing[r] == 0 then
        return
    end
    local de, dl, dh = R.est0[r] - e, R.lo0[r] - lo, R.hi0[r] - hi
    if de <= 0 and dl <= 0 and dh <= 0 then
        return
    end
    if t - R.liftT[r] > I.LIFT_WINDOW then
        R.liftE[r], R.liftL[r], R.liftH[r] = 0, 0, 0
    end
    de, dl, dh = de > 0 and de or 0, dl > 0 and dl or 0, dh > 0 and dh or 0
    R.liftE[r], R.liftL[r], R.liftH[r] = R.liftE[r] + de, R.liftL[r] + dl, R.liftH[r] + dh
    R.liftCE[r], R.liftCL[r], R.liftCH[r] = R.liftCE[r] + de, R.liftCL[r] + dl, R.liftCH[r] + dh
    R.liftT[r] = t
end

--- Whether the swing of `hand` at `at` gave no rage, by the usability answers heard once it showed: a short answer
--- below the floor its landed step would have set (the floor at the swing plus the hand's low step), with no spend of
--- ours from the slot since the swing. Events/Rows.lua then credits no wound to it (it was avoided: a wound now is
--- another source's). Allocates nothing.
function I.Missed(hand, at)
    if swT[hand] ~= at or swTop[hand] == math.huge then
        return false
    end
    for r = 1, R.n do
        if
            (R.swing[r] == hand or (hand == 2 and R.swing[r] == 1 and R.swingOff[r] ~= 0))
            and R.spends[r] == swSp[hand]
        then
            return swTop[hand] < swL[hand] + lowStep(r, hand, at) -- its form or aura at the swing
        end
    end
    return false
end

-- Step d less what of `lift` it covers, and the lift left.
local function net(d, lift)
    local u = lift < d and lift or d
    return d - u, lift - u
end

-- Gain d less what of `pool` it covers, at most `since`; and that part.
local function cover(d, pool, since)
    local u = pool < since and pool or since
    u = u < d and u or d
    u = u > 0 and u or 0
    return d - u, u
end

-- Hand h's swing at `at`: its ring entry (snT), 0 when it is not among the hand's latest SWN.
local function snap(h, at)
    for j = (h - 1) * SWN + 1, h * SWN do
        if abs(snT[j] - at) < 1e-6 then
            return j
        end
    end
    return 0
end

-- Hand h's swing at `at` covered part of slot r's lift (pE, pL, pH: the lift before) with its own step: its reaction's
-- gain covers only what is left of what the rungs since that swing lifted (I.ResourceShift). Allocates nothing.
local function ownCover(r, h, at, pE, pL, pH)
    local j = snap(h, at)
    if j > 0 then
        snCE[j], snCL[j], snCH[j] = snCE[j] + pE - R.liftE[r], snCL[j] + pL - R.liftL[r], snCH[j] + pH - R.liftH[r]
    end
end

-- (BELIEF-CAP-ORDER) our change d of swing-paid slot r dated t, into each ring swing before it: a spend (d < 0) at or
-- after the swing, a refund only after it (under-counting a refund only lowers the bound). Allocates nothing.
local function ownSince(r, d, t)
    if R.swing[r] ~= 0 then
        for j = 1, 2 * SWN do
            if snT[j] >= 0 and (snT[j] < t or (d < 0 and snT[j] <= t + 1e-6)) then
                snOwn[j] = snOwn[j] + d
            end
        end
    end
end

-- (BELIEF-CAP-ORDER) a landed step (de, dl) of slot r's swing of `hand` at `at`, cut so est and lo reach at most the
-- slot's max plus the net of our spends and refunds since that swing (never a negative step); unchanged when the swing
-- left the ring. est takes lo's cut (accepted, ARMS-111 round 4: est stays within [lo, hi]), so at the cap est may sit
-- a gain since the swing under the truth. shortcut: the ring keeps one swing-paid slot per hand; widen if a class's
-- swing pays two.
local function cutAt(r, j, de, dl)
    local top = R.max[r] + snOwn[j]
    local u = top - R.lo0[r]
    dl = dl < u and dl or (u > 0 and u or 0)
    u = top - R.est0[r]
    de = de < u and de or (u > 0 and u or 0)
    return de, dl
end
local function capCut(r, hand, at, de, dl)
    local j = snap(hand, at)
    if j > 0 then
        de, dl = cutAt(r, j, de, dl)
    end
    return de, dl
end

local function factAfter(r, at)
    return R.topT[r] >= at - 1e-6 or R.bandDone[r] >= at - 1e-6 or R.emptyT[r] >= at - 1e-6
end
-- (L2379) the lift slot r's top put in for the swing of `hand` at `at` (0: none). `take`: out of the ring, and the top
-- gives it back now (never under the estimate), 0 returned; but when a fact set the top at or after the swing (a pin or
-- a short answer's cut, R.topT; a band stamped then, R.bandDone; our cast that emptied the pool, R.emptyT), that top
-- already holds the swing: the lift is returned for the row's top step to net against. Allocates nothing.
local function mayLift(r, hand, at, take)
    local j = snap(hand, at)
    local d = j > 0 and snMay[j] or 0
    if not take or d <= 0 then
        return d
    end
    snMay[j] = 0
    if factAfter(r, at) then
        return d
    end
    apply(r, "may.back", nil, nil, -d)
    return 0
end

-- (L2379 r4, rage-forecast-ruling-2 I1) slot r's top clamped to `top` by evidence from before the swings after `since`
-- (no fact after them): each such lift still due back stays on it (its row or avoid takes it back once), and one a
-- fact since held is held no more (its row adds its whole step); over the max the rest is clipped. Allocates nothing.
local function mayKeep(r, top, since)
    if R.swing[r] == 0 then
        return top
    end
    for j = 1, 2 * SWN do
        if snMay[j] > 0 and snT[j] > since + 1e-6 then
            if factAfter(r, snT[j]) then
                snMay[j] = 0
            else
                top = top + snMay[j]
            end
        end
    end
    if top > R.max[r] then
        mayClip(top - R.max[r])
        return R.max[r]
    end
    return top
end

-- (L2379, L1852 (a)) the swing of `hand` at t (ring entry j) is paid now, its row comes later: slot r's top holds the
-- most it may have paid (lo and est wait for the row), unless an on-next-swing strike took that swing. Allocates nothing.
local function mayPut(r, hand, j, t)
    snMay[j] = 0
    if hand == 1 and t - strikeT <= I.Melee.STRIKE_WINDOW + 1e-6 then
        strikeT = -1
        return
    end
    local _, fh = stepFactors(r)
    local h0, d = R.hi0[r], topSwing(r, hand, fh, t)
    if d > 0 then -- (a swing that takes rage away lifts nothing)
        I.ResourceMayGain(r, d, t)
        snMay[j] = R.hi0[r] - h0
    end
end

-- A landed step of model value v (unscaled) of slot r's swing at `at`, into the swing-scale window it belongs to: the
-- open interval's (after the last pin) or, a row heard after the pin, the window's when its interval is in it (as a
-- crit's extra comes out). Allocates nothing.
local function booked(r, v, at)
    if at > R.pinT[r] then
        R.swOpenV[r] = R.swOpenV[r] + v
    elseif R.swAccT[r] > 0 and at > R.swFrom[r] and not (at > R.skipFrom[r] and at <= R.skipTo[r]) then
        R.swAccV[r] = R.swAccV[r] + v
    end
end

-- One swing step of slot r for `hand` at t: c = 1 a landed swing (the hand's value x scale, its floor and top by
-- stepFactors), c = 3 its crit (the hand's `crit`, unscaled); none for a crit of a slot without one. `owed`: the step
-- first covers the slot's rung lift (R.liftE/L/H); `owedL` (not `owed`): its estimate and floor steps do, its top keeps its
-- whole step (the row may be an earlier swing's, Obs.Swing; L2166). Allocates nothing.
local function swingStep(r, hand, c, t, owed, at, owedL)
    local v, s, fl, fh, w = 0, 1, 1, 1, 0
    if c == 1 then
        v, s, w = I.SwingValue(r, hand, at), R.scale[r], I.SwingWidth(r, hand, at)
        fl, fh = stepFactors(r)
    else
        v = I.SwingCrit(r, hand, at)
    end
    -- (L2379) its step replaces the lift its swing put in the top (or nets against it, a fact since holding it)
    local held = c == 1 and mayLift(r, hand, at, true) or 0
    if c == 1 or v ~= 0 then -- a slot with no `crit` takes no sample for a crit
        local de, dl, dh = v * s, (v > w and v - w or 0) * fl, (v + w) * fh
        dh = dh > held and dh - held or 0
        if c ~= 1 then
            dh = dh + I.SwingCritMay(r, hand, at) -- the crit's possible proc: the top only (L1969)
        end
        if owed then
            de, R.liftE[r] = net(de, R.liftE[r])
            dl, R.liftL[r] = net(dl, R.liftL[r])
            dh, R.liftH[r] = net(dh, R.liftH[r])
        elseif owedL then
            de, R.liftE[r] = net(de, R.liftE[r])
            dl, R.liftL[r] = net(dl, R.liftL[r])
        end
        de, dl = capCut(r, hand, at, de, dl)
        if c == 1 then
            booked(r, v, at)
        else
            -- a crit's extra (exact and unscaled, a talent's rage with it) is no step the scale measures: its interval
            -- adds nothing to the window, or, already in it (after the window's start, outside an excluded interval),
            -- comes back out
            if at > R.pinT[r] then
                R.pinOwn[r] = true
            elseif R.swAccT[r] > 0 and at > R.swFrom[r] and not (at > R.skipFrom[r] and at <= R.skipTo[r]) then
                R.swAccG[r] = R.swAccG[r] - v
            end
        end
        apply(r, "swing", de, dl, dh)
        stepped(r, at)
        I.Sample(R.power[r], "modelled", R.est0[r], t, Obs.Swing)
    end
end

-- Credit record k paid slot r for `hand` (from e, lo and hi before it): its deltas, and which answer will judge it.
-- The cheapest tracked spender of the slot whose cost the swing's rage crosses (x < c <= the estimate now, x the
-- estimate at the swing: a usable answer between the swing and its wound may already have lifted e), firm when the
-- new floor reaches it; a credit crossing no rung is not judged. Its crit calls it again with the same pre-credit
-- values: the deltas and the crossing then cover both steps. Allocates nothing.
local function predict(k, r, hand, e, lo, hi, hit, x, above)
    recR[k], recHand[k], recHit[k], recSpends[k] = r, hand, hit, R.spends[r]
    recE0[k], recLo0[k], recHi0[k], recX0[k] = e, lo, hi, x
    recEst[k], recLo[k], recHi[k] = R.est0[r] - e, R.lo0[r] - lo, R.hi0[r] - hi
    local best, cost, low, lowCost = 0, 0, 0, 0
    if not (R.readable[r] or R.banded[r]) then
        for a = 1, I.ab.n do
            if I.ab.slot[a] == r and not I.ab.multiCost[a] then
                local c = I.CostOf(a)
                if c > x and c <= R.est0[r] then
                    if best == 0 or c < cost then
                        best, cost = a, c
                    end
                    if c > above and (low == 0 or c < lowCost) then
                        low, lowCost = a, c
                    end
                end
            end
        end
    end
    if low > 0 then -- a crit: the cheapest cost its extra alone crosses judges the crit as well as the hit
        best, cost = low, lowCost
    end
    recA[k], recFirm[k] = best, best > 0 and R.lo0[r] >= cost
end

-- The oracle's verdict on the records ability a judges, from its answer `now` at t (harness design §2.2), before the
-- ladder reads it (§2.6): Rows decides whether the answer falls in the record's window and labels it; a firm credit
-- answered short is retracted here (est, lo, hi and the hit rate lose what it added, but never below their pre-credit
-- values: a short answer before the verdict may already have clamped the step away). One of our spends from the slot
-- since the credit voids it, and so does a NOT answer in its window. Returns whether a credit of slot r explains a
-- crossing of cost c: confirmed by this answer, or still awaiting its verdict with its step across c.
-- Allocates nothing.
local function back(cur, d, pre)
    local v = cur - d
    if v < pre then
        v = cur < pre and cur or pre
    end
    return v -- apply's put clamps it
end

-- Record k's verdict from answer `now` (YES, SHORT, NOT) at t: nil before its window opens (it stays open), else
-- true or false; a firm credit answered short is retracted here.
local function verdict(k, now, t)
    if R.spends[recR[k]] ~= recSpends[k] then
        recA[k], recR[k], recGone[k] = 0, 0, true
        return false
    end
    local ok = nil -- a NOT answer is no rung: it leaves the record open (CreditVerdict)
    if now == YES or now == SHORT then
        ok = now == YES
    end
    local v = I.CreditVerdict(k, ok, t, recFirm[k])
    if v == nil then
        return nil
    end
    local s = recR[k]
    if v and now ~= YES and recFirm[k] then
        apply(
            s,
            "verdict",
            back(R.est0[s], recEst[k], recE0[k]),
            back(R.lo0[s], recLo[k], recLo0[k]),
            back(R.hi0[s], recHi[k], recHi0[k])
        )
        local h = hitRate[recHand[k]] - recHit[k]
        hitRate[recHand[k]] = h > 0 and h or 0
        I.Sample(R.power[s], "modelled", R.est0[s], t, Obs.Usable)
    elseif now == YES and recUS[k] == s then
        -- its step stays in the pool: taken back later (retract), the swing's next credit owes that step too, not only
        -- what this one netted (RAGE-FLOOR-135)
        recUE[k], recUL[k], recUH[k] = recUE[k] + recEst[k], recUL[k] + recLo[k], recUH[k] + recHi[k]
    end
    recA[k], recR[k], recGone[k] = 0, 0, true -- consumed: a reused id is not this slot's credit
    return v
end

-- Record k's credit taken back at t (a replacement, a refund): lo at once (it must never stand above the truth), hi
-- down to est at most, est into the slot's debt; the hit rate loses its step. Nothing once a spend of ours from the
-- slot measured the pool. The verdict's own retraction (verdict) is unchanged: an answer is a measurement. Allocates
-- nothing.
local function retract(k, t)
    local u = recUS[k]
    if u > 0 and R.liftT[u] == recUT[k] then -- (L2167) the same lift still pools: what this credit netted is owed again
        R.liftE[u], R.liftL[u], R.liftH[u] = R.liftE[u] + recUE[k], R.liftL[u] + recUL[k], R.liftH[u] + recUH[k]
        local j = snap(recHand[k], recSw[k]) -- (L2222) and its swing's own steps covered that much less
        if j > 0 then
            snCE[j], snCL[j], snCH[j] = snCE[j] - recUE[k], snCL[j] - recUL[k], snCH[j] - recUH[k]
        end
    end
    recUE[k], recUL[k], recUH[k], recUT[k], recUS[k] = 0, 0, 0, -1, 0
    local s = recR[k]
    if s == 0 or R.spends[s] ~= recSpends[k] then
        recA[k], recR[k] = 0, 0
        return
    end
    apply(s, "retract", nil, back(R.lo0[s], recLo[k], recLo0[k]), back(R.hi0[s], recHi[k], recHi0[k])) -- hi down to est at most
    estDebt[s] = estDebt[s] + recEst[k]
    -- its step may be in the window or the open interval: the window measures nothing, the open interval adds nothing
    R.swAccG[s], R.swAccT[s], R.swAccV[s], R.pinOwn[s] = 0, 0, 0, true
    local hr = hitRate[recHand[k]] - recHit[k]
    hitRate[recHand[k]] = hr > 0 and hr or 0
    recA[k], recR[k] = 0, 0
    I.Sample(R.power[s], "modelled", R.est0[s], t, Obs.Swing)
end

--- Slot r's held est debt applied (its next usability answer or spend): est loses it, never below lo. Allocates nothing.
function I.SettleDebt(r)
    local d = estDebt[r]
    if r > 0 and d and d > 0 then
        estDebt[r] = 0
        apply(r, "debt", R.est0[r] - d)
    end
end

-- `was` / `wasT`: a's answer before this one and its time: a new credit is judged by it first when it was heard since
-- the credit's swing (the look-back), then by this answer if that left it open.
local function judge(a, now, t, r, c, was, wasT)
    local explained = false
    for k = 1, RECORDS do
        if recA[k] == a then
            local s, x, d = recR[k], recX0[k], recEst[k] + recE0[k] - recX0[k]
            local v = nil
            if recLook[k] then
                recLook[k] = false
                if wasT >= recSw[k] then
                    v = verdict(k, was, wasT)
                end
            end
            if v == nil and recA[k] == a then
                v = verdict(k, now, t)
            end
            if s == r and (v and now == YES or v == nil) then
                explained = explained or (x < c and c <= x + d)
            end
        elseif recA[k] > 0 and recR[k] == r and R.spends[r] == recSpends[k] then
            -- awaiting another spender's verdict: its step across c explains this one's flip as well
            local x = recX0[k]
            explained = explained or (x < c and c <= recE0[k] + recEst[k])
        end
    end
    return explained
end

-- At the fold's end, each new credit is judged by its spender's latest answer heard since its swing, if any (rage is
-- gained at the swing: an answer between the swing and its wound already shows it). Allocates nothing.
I.OnSettle(function()
    for k = 1, RECORDS do
        if recLook[k] then
            recLook[k] = false
            local a = recA[k]
            if a > 0 and ansT[a] >= recSw[k] and I.CreditVerdict then
                verdict(k, usable[a], ansT[a])
            end
        end
    end
end)

-- The low step of `hand`'s swing still pending (VS.SwingPending) for slot r, at its swing, if an answer at t can show
-- it (ORACLE_MIN after it); else 0. `proc`: what that hand alone may have paid, an upper bound: its top step (topSwing:
-- the width's whole proc x the top factor, its crit and the crit's possible proc; L2019 (6)). Allocates nothing.
local function pendingStep(r, hand, t, proc)
    local p = VS.SwingPending(hand)
    if p == 0 or t <= p + I.Log.ORACLE_MIN - 1e-6 then
        return 0
    end
    if proc then
        local _, fh = stepFactors(r)
        return topSwing(r, hand, fh, p)
    end
    return lowStep(r, hand, p)
end

-- A yes that showed a pending swing landed: slot r's estimate raised to v (its low step in it), its floor to `sure`
-- (only the swings the yes proves: showsSwing), each within the believed top. Allocates nothing.
local function liftTo(r, v, sure)
    local hi = R.hi0[r]
    v, sure = v < hi and v or hi, sure < hi and sure or hi
    if v > R.est0[r] or sure > R.lo0[r] then
        apply(r, "lift", v > R.est0[r] and v or nil, sure > R.lo0[r] and sure or nil)
    end
end

-- Whether a yes at cost c proves the pending swing of `hand` at `at` paid slot r (RAGE-FLOOR-135): the top without that
-- swing's lift is under the cost. Not once a fact has set the top since the swing. Allocates nothing.
local function showsSwing(r, hand, at, c)
    return not factAfter(r, at) and R.hi0[r] - mayLift(r, hand, at) < c - I.EPS
end

-- What liftTo (slot r, from l1 and e1 after the rung) put in for each shown hand's pending swing: the part above
-- the yes's floor without that hand (backR). A second lift for the same swing adds to it. Allocates nothing.
local function lent(r, lift, l1, e1)
    for h = 1, 2 do
        local s = h == 1 and shownM or shownF
        if s > 0 then
            local base = lift - s
            local dl = R.lo0[r] - (l1 > base and l1 or base)
            local de = R.est0[r] - (e1 > base and e1 or base)
            dl, de = dl > 0 and dl or 0, de > 0 and de or 0
            local p = h == 1 and shownAtM or shownAtF
            if dl > 0 or de > 0 then
                if backR[h] ~= r or abs(backAt[h] - p) > 1e-6 then
                    backR[h], backAt[h], backL[h], backE[h] = r, p, 0, 0
                end
                backL[h], backE[h] = backL[h] + dl, backE[h] + de
            end
        end
    end
end

-- Whether ability a's `usable` holds at t, read in the `now` context (the belief's names; I.Eval, Families/Casts.lua).
-- One that raises (a name the context lacks; counted) holds from then on. Allocates nothing once it has raised.
local function usableHolds(a, t)
    local f = pre[a]
    if f == true then
        return true
    end
    local v, ok = I.Eval(f, t)
    if not ok then
        pre[a] = true
        return true
    end
    return v ~= false and v ~= nil
end

-- A flip to usable that a gain we modelled explains (our own): it proves only "at least c" now,
-- so slot r is bound to [c, the believed top] around the estimate, not pinned exactly at it (a mis-sized gain would
-- put lo above the truth: rage the game lacks); no regen measurement. `est` (gain - cast gain since the short answer)
-- is the estimated part of that gain (a refund, a hit's `taken`): lo gives up only that much, once an instant (from lo
-- before the instant's first flip), never below c; a cast's declared gain stays in it (gap BD round 2: each flip after
-- a mana gain dropped lo to its cost, ~200 under the truth). Allocates nothing.
local function crossed(r, c, t, est)
    local e, hi = R.est0[r], R.hi0[r]
    local top = e > hi and e or hi
    if top < c then
        top = c
    end
    if R.crossT[r] ~= t then
        R.crossT[r], R.crossLo[r] = t, R.lo0[r]
    end
    -- shortcut: a swing-paid floor holds estimated swing steps `est` does not count, so lo is the cost there (gaps.md
    -- row BR); count those steps as estimated gain to keep the floor.
    local v = R.swing[r] > 0 and c or R.crossLo[r] - (est > 0 and est or 0)
    -- (L2021) a dearer yes of this instant (a flip folded before this one) is a fact under the pool; not on a swing
    -- slot, whose floor nets the crossing swing's lift (owe) and keeps the cost (L2048's revert)
    if R.swing[r] == 0 and R.yesT[r] == t and R.yesC[r] - R.yesS[r] > v then
        v = R.yesC[r] - R.yesS[r] -- less our spend since it (L2021)
    end
    if v < c then
        v = c
    elseif v > top then
        v = top
    end
    R.pinValid[r] = false
    local cE, cL, lagged = R.cutE[r], R.cutL[r], R.topLag[r]
    pin(r, v, top - v, t, "pinned", Obs.Usable)
    R.cutE[r], R.cutL[r] = cE, cL -- (L2188) a bound, not a measurement: est and lo keep what a refund gave them
    R.topLag[r] = lagged -- (L2243) the believed top, as before it: its lag too
    R.pinValid[r] = false
end

I.On(Obs.Usable, function(o, t, lag)
    local a = o.a
    local now = o.b == 1 and YES or (o.c == 1 and SHORT or NOT)
    local r = I.ab.slot[a]
    I.SettleDebt(r)
    keepTop = false
    if now == SHORT and r ~= 0 and not R.readable[r] and pre[a] and not usableHolds(a, t) then
        now = NOT -- short for another requirement: no rung, and no flip from it later
    elseif now == SHORT and r ~= 0 and o.t >= R.ownT[r] and o.t - R.ownT[r] < I.GAIN_SHOWS then
        local c = I.CostOf(a)
        if R.est0[r] >= c and R.est0[r] - R.ownV[r] < c then
            now = NOT -- read before our gain showed (I.GAIN_SHOWS): no rung; a later answer still counts
        end
    end
    if now == SHORT and r ~= 0 and R.swing[r] > 0 and R.bandOn[r] and R.bandDone[r] == R.bandAt[r] then
        -- (ARMS-ARM-FLICKER) read within the usability lag after a swing (ORACLE_MIN) that an applied band stamped at or
        -- after it (and after our latest change) shows over the cost: the answer predates that swing's rage, no rung.
        -- Provisional exception to L1675 ("usable always wins") for swing-paid slots: usable.shows is unmeasured for
        -- rage; the OP2 Warrior probe verifies it. If live usable is instant, the harness's usableDelay is fixed and
        -- this exception removed (L1675, L2300)
        local c, bt = I.CostOf(a), R.bandAt[r]
        for h = 1, 2 do
            if
                c <= R.bandLo[r] + I.EPS
                and bt > R.shiftT[r]
                and swT[h] >= 0
                and bt >= swT[h] - 1e-6
                and o.t - swT[h] <= I.Log.ORACLE_MIN - 1e-6
            then
                now = NOT
            end
        end
    end
    -- (L2379) on a swing-paid slot the chance gain is a swing's lift: it shows from I.GAIN_SHOWS after the swing, with
    -- the engine's float room (State.lua's `shown`), so a short answer at that age cuts the top
    if
        now == SHORT
        and r ~= 0
        and o.t >= R.mayT[r]
        and o.t - R.mayT[r] < I.GAIN_SHOWS - (R.swing[r] > 0 and 1e-6 or 0)
    then
        local c = I.CostOf(a)
        if R.lo0[r] + R.over[r] < c and R.hi0[r] >= c then
            -- (MAY-HI) the same for a chance gain (I.ResourceMayGain): read before it could show, an answer over the
            -- floor may predate it; cutting the top, and the crossing pin a yes after would make, loses the gain if it
            -- came (lo <= truth <= hi in any order of cast, answer and showing within I.GAIN_SHOWS; an estimate over
            -- the cost stays until the next answer). On a swing-paid slot only the top cut waits (keepTop): the answer
            -- stays short for the rest (the ladder's est and lo, a flip after it, the heard swings), as outside the window
            if R.swing[r] > 0 then
                keepTop = true
            else
                now = NOT
            end
        end
    end
    -- a short answer read before the regen's crossing of the cost could show (I.GAIN_SHOWS) still caps, but leaves the
    -- modelled floor: a pin a tick of regen contradicts is no proof the rest assumption was wrong (remeasure)
    keepFloor, edgeFloor = false, false
    if now == SHORT and r ~= 0 and R.swing[r] == 0 and lag <= 0 then
        local c = I.CostOf(a)
        local ga, gb, gk, gl = spans(r, o.t - I.GAIN_SHOWS, I.GAIN_SHOWS)
        keepFloor = c - I.EPS >= R.est0[r] - R.regE[r] * ga - R.spE[r] * gb - gk and R.lo0[r] + R.over[r] >= c - I.EPS
        edgeFloor = c - I.EPS >= R.lo0[r] - R.regL[r] * ga - R.spL[r] * gb - gk - gl
    end
    local was, wasT = usable[a], ansT[a]
    usable[a], ansT[a] = now, o.t
    local c = r ~= 0 and I.CostOf(a) or 0
    -- a usable answer proves the cost whatever else it needs (`ladder = false` makes only a short answer ambiguous)
    local rung = r ~= 0 and now ~= NOT and not R.readable[r] and not I.ab.multiCost[a] and (pre[a] or now == YES)
    -- only a rung above the floor can show a pending swing's gain (an answer below it proves nothing); a short one only
    -- where the pending swings' low steps would have reached it (above, a paid swing answers short too); a yes shows a
    -- hand's gain only where the other hand's alone could not reach it (neither: the earlier swing's)
    local lift, sure = 0, 0 -- a yes's estimate: the shown hands' landed low steps over the floor before it; its floor:
    -- only a hand's it proves (showsSwing), as the swing may have been avoided and the rage another gain's
    shownM, shownF = 0, 0
    if rung and c > 0 and c > R.lo0[r] then
        local lo, m, f = R.lo0[r], pendingStep(r, 1, o.t), pendingStep(r, 2, o.t)
        if now == SHORT then
            if c <= lo + m + f + I.EPS then
                heardT[1], heardT[2] = o.t, o.t
            end
        else
            -- the other hand alone may have paid up to its step with the proc (L1456 i): only past that is a hand shown
            local e1, e2 = c > lo + pendingStep(r, 2, o.t, true) + I.EPS, c > lo + pendingStep(r, 1, o.t, true) + I.EPS
            -- each shown hand gave more than none (it landed), but only where the yes contradicts the estimate: one the
            -- estimate already reached may follow an avoided swing (lifting there put the floor above the truth).
            -- shortcut: est0 is no bound (truth may sit above it before a dodge); the sound test, c > hi0 + the other
            -- hand's high step, never fires (hi0 sits at the top: a rage pack's loop 0.91/min, 2026-11-03)
            if R.est0[r] < c then
                shownM, shownF = e1 and m or 0, e2 and f or 0
                shownAtM, shownAtF = VS.SwingPending(1), VS.SwingPending(2)
                lift = lo + shownM + shownF
                sure = lo
                    + (shownM > 0 and showsSwing(r, 1, shownAtM, c) and shownM or 0)
                    + (shownF > 0 and showsSwing(r, 2, shownAtF, c) and shownF or 0)
            end
            if not e1 and not e2 then
                e1 = VS.SwingPending(1) <= VS.SwingPending(2)
                e2 = not e1
            end
            if e1 then
                heardT[1] = o.t
            end
            if e2 then
                heardT[2] = o.t
            end
        end
    end
    local explained = I.CreditVerdict and judge(a, now, t, r, c, was, wasT)
    keepFloor = keepFloor and rung and c > 0 -- no rung, no kept floor: a later read must not inherit it
    edgeFloor = edgeFloor and rung and c > 0
    keepTop = keepTop and rung and c > 0
    if not rung then
        return -- a second power cost (points beside the pool) makes a short answer ambiguous: no rung
    end
    if c <= 0 then
        return
    end
    local lo1, e1 = R.lo0[r], R.est0[r]
    local flip = was == SHORT and now == YES and lag <= 0 and abs(c - shortCost[a]) <= I.EPS
    if flip then
        R.pinN[r], R.pinErr[r] = R.pinN[r] + 1, R.pinErr[r] + abs(e1 - c)
    end
    if flip and not R.bandOn[r] then -- with a band live the answer is a bound (L1675): the band places the value
        -- It just became affordable at an unchanged cost: it crossed the cost since the last short report.
        if R.gain[r] - shortGain[a] >= c - shortEst[a] then
            -- our own gain since then explains the crossing: a bound (crossed). (L2263 trace) The gain counts no spend
            -- since the short answer, so the bound may lift the floor over a swing still in flight: its wound must not
            -- pay that lift again (owe; none on a slot no swing pays)
            local e, lo, hi = R.est0[r], R.lo0[r], R.hi0[r]
            crossed(r, c, t, R.gain[r] - shortGain[a] - (R.castGain[r] - shortCast[a]))
            owe(r, e, lo, hi, o.t)
        elseif R.swing[r] > 0 then
            -- below the cost by every gain we modelled: a swing crossed it (rage is gained at the swing, so its wound,
            -- if ours, is still to come: the lift owe() records is its, netted when that wound is credited; a wound
            -- that never comes loses only its row, the rage stays right); a credit of ours across c (confirmed now, or
            -- awaiting its verdict) already explains it.
            if explained then
                -- a credited swing crossed it (its crit included): the flip proves only "at least c", a rung
                local e, lo, hi = R.est0[r], R.lo0[r], R.hi0[r]
                if ladder(r, c, true, t, lag) then
                    I.Sample(R.power[r], "pinned", R.est0[r], t, Obs.Usable)
                end
                owe(r, e, lo, hi, o.t)
            else
                -- a swing-paid resource crosses at a swing: [c, c + one step of the larger hand), measured at its
                -- midpoint. The value, not value + width: the crossing's expected overshoot is half the expected step,
                -- and a midpoint a width higher would bias the scale where this pin chains with an exact read (review M1).
                -- The top holds the most either hand's swing may have paid, unheard: its width, a crit and the crit's
                -- possible proc (L1969, L1992 round 4).
                local v, off = I.SwingValue(r), R.swingOff[r] ~= 0 and I.SwingValue(r, 2) or 0
                local _, fh = stepFactors(r)
                local step = (v > off and v or off) * fh
                local top, topOff = topSwing(r, 1, fh), R.swingOff[r] ~= 0 and topSwing(r, 2, fh) or 0
                -- (L2379 round 3) both hands swung where the short answer could not show them: both steps may be in
                -- shortcut: a hand's earlier swing in a longer interval is not counted; count swPrev if a trace shows one
                local since = shortT[a] - I.GAIN_SHOWS
                top = topOff > 0 and swT[1] > since and swT[2] > since and top + topOff
                    or top > topOff and top
                    or topOff
                local e, lo, hi, cE, cL = R.est0[r], R.lo0[r], R.hi0[r], R.cutE[r], R.cutL[r]
                pin(r, c, step, t, "pinned", Obs.Usable, true, c + top)
                R.cutE[r], R.cutL[r] = cE, cL -- (L2216) its lift is owed: est and lo keep what a refund gave them (cut())
                owe(r, e, lo, hi, o.t) -- that swing's wound, if still in flight, must not pay it again
            end
        else
            local wa, wb, wk, _, wh = spans(r, shortT[a], t - shortT[a])
            local width = R.regH[r] * wa + R.spH[r] * wb + wk + wh
            -- (L1828) no regen crossing, a rung (at least c: it never lowers a floor, and a jump opens the top): a yes
            -- opened the top since the short answer (a gain the belief has not booked came between them), the top plus
            -- the most regen since is still under the cost (this answer is that jump), a chance gain came between them
            -- (I.ResourceMayGain: its lift in the top hides the jump), or a dearer yes at this instant already proved more
            if
                shortT[a] < R.jumpT[r]
                or shortT[a] <= R.mayT[r] + 1e-6 -- a short answer in the cast's own frame included (I.ResourceMayGain)
                or jump(r, c, t)
                or (R.yesT[r] == t and R.yesC[r] > c)
            then
                if ladder(r, c, true, t, lag) then
                    I.Sample(R.power[r], "pinned", R.est0[r], t, Obs.Usable)
                end
            else
                -- an exact one measures at c, its top keeps the regen since the short answer (the truth may be there)
                pin(r, c, t - shortT[a] <= I.PIN_EXACT and 0 or width, t, "pinned", Obs.Usable, nil, c + width)
                -- (L2243) and the published top the regen that short answer may have lagged (its own top's). Not capped at
                -- the published top before, as a rung's is (ladder): that top may already sit under the truth, its own lag
                -- ended early by a band's re-assert or a pin (the L2243 remainder: 83% and 13% of Shadow shipped's hi-under
                -- polls), and a cap would carry that miss past the flip. Over a live band's ceiling it lasts until the
                -- band's next applied re-assert (a top fact, apply()).
                local late = I.GAIN_SHOWS + I.BAND_STAMP
                local ta, tb, tk, _, th = spans(r, shortT[a] - late, late)
                R.topLag[r] = R.regH[r] * ta + R.spH[r] * tb + tk + th
            end
        end
    else
        local e, lo, hi = R.est0[r], R.lo0[r], R.hi0[r]
        if ladder(r, c, now == YES, t, lag) then
            I.Sample(R.power[r], "pinned", R.est0[r], t, Obs.Usable)
        end
        local l1, e1 = R.lo0[r], R.est0[r]
        liftTo(r, lift, sure)
        lent(r, lift, l1, e1)
        owe(r, e, lo, hi, o.t)
    end
    if now == SHORT then
        shortCost[a], shortT[a], shortGain[a], shortCast[a], shortEst[a] =
            c, t - lag, R.gain[r], R.castGain[r], R.est0[r]
        local top = c - I.EPS
        if top < R.sinceShort[r] then
            R.sinceShort[r], R.sinceShortEst[r] = top, R.est0[r]
        end
        for h = 1, 2 do -- heard once a swing's rage shows: evidence on that swing (I.Missed)
            if R.swing[r] > 0 and o.t - swT[h] > I.Log.ORACLE_MIN - 1e-6 and top < swTop[h] then
                swTop[h] = top
            end
        end
    else
        if R.yesT[r] ~= t or c > R.yesC[r] then
            R.yesT[r], R.yesC[r], R.yesS[r] = t, c, 0
        end
        R.sinceYes[r] = R.sinceYes[r] or R.lo0[r] > lo1
        R.sinceSnap[r] = R.sinceSnap[r] or R.est0[r] > e1
        if R.lo0[r] > lo1 or R.est0[r] > e1 then
            R.raised[r] = R.raised[r] + 1
        end
    end
    keepFloor, edgeFloor, keepTop = false, false, false -- this apply's only (remeasure, ladder)
end)

I.On(Obs.Read, function(o, t, lag)
    local r, c = o.a, o.c
    if c == ReadOf.Resource then
        R.plainT[r] = o.t
        if I.inCombat then
            R.readable[r] = true -- plain in combat: its exact reads keep it, its spenders' answers are no rungs
        end
        if lag > 0 and R.swing[r] == 0 then
            local a, b, k, dl, dh = spans(r, t - lag, lag)
            local width = (R.regH[r] - R.regL[r]) * a + (R.spH[r] - R.spL[r]) * b + dh - dl
            pin(r, o.b + R.regL[r] * a + R.spL[r] * b + k + dl, width, t, "observed", Obs.Read, nil, nil, t - lag)
        else
            pin(r, o.b, 0, t, "observed", Obs.Read)
        end
    elseif c == ReadOf.Max then
        if o.b > 0 then
            setMax(r, o.b)
            R.maxRead[r] = true -- a plain read wins over the declared maximum from now on
        end
    elseif c == ReadOf.Regen or c == ReadOf.RegenSpirit then
        -- the game's rate includes the entries up now: store it unscaled and net of their mp5 (none of a mixed pair; a
        -- ranged entry stays in it), a by-rank entry's ranked at the rank walked now (L2350)
        local f, _, mixed = readAt(r, t) -- f, mixed and s read no rank
        local stores = f > 0 and not (R.fsr[r] and mixed)
        for i = 1, M.n do -- a read that stores nothing leaves a held entry the rank it netted (as refresh())
            if M.slot[i] == r and type(M.mp5Def[i]) == "table" and (stores or not M.held[i]) then
                ranked(i)
            end
        end
        local k, s
        f, k, mixed, s = readAt(r, t)
        if f <= 0 then
            return -- a pausing entry (mult 0) is up: the read says nothing of the stored rate
        end
        if c == ReadOf.Regen and R.fsr[r] and not mixed and s > 0 then
            pendAct[r] = o.b / f - k -- M + (c + s)S: unmixed with the spirit read that follows (Power.lua)
        elseif c == ReadOf.RegenSpirit and R.fsr[r] and not mixed and s > 0 then
            -- aura audit C9: casting M + (c + s)S and the rest (1 - c - s)S, so S = rest / (1 - c - s) and the stored
            -- parts are M + cS (casting less sS) and (1 - c)S; at c + s >= 1 the pair holds only the total M + S, which
            -- rescales the stored split
            local act, v, cs = pendAct[r] or -1, o.b / f, R.share[r] -- nonzero: f > 0 checked above
            pendAct[r] = -1
            if act >= 0 then
                local e, sp
                if cs + s < 1 then
                    local spirit = v / (1 - cs - s) -- nonzero: cs + s < 1
                    e, sp = act - s * spirit, (1 - cs) * spirit
                else
                    local old = R.regE[r] + R.spE[r]
                    e, sp = act + v, 0
                    if old > 0 then
                        e, sp = R.regE[r] * (act + v) / old, R.spE[r] * (act + v) / old -- nonzero: old > 0
                    end
                end
                e = e > 0 and e or 0
                R.decl[r], R.spDecl[r], R.readT[r] = e, sp, t
                R.regE[r], R.regL[r], R.regH[r], R.regQ[r] = e, e, e, 0
                hold(r, t)
                R.spE[r], R.spL[r], R.spH[r], R.spQ[r] = sp, sp, sp, 0
                I.Sample(R.regen[r], "observed", e + sp, t, Obs.Read)
            end
        elseif c == ReadOf.Regen and R.swing[r] == 0 and not (R.fsr[r] and mixed) then
            local v = o.b / f - k -- nonzero: f > 0 checked above
            v = v > 0 and v or 0 -- an `mp5` aura believed up that the game dropped: never a draining rate
            R.decl[r], R.readT[r] = v, t
            R.regE[r], R.regL[r], R.regH[r], R.regQ[r] = v, v, v, 0
            hold(r, t)
            I.Sample(R.regen[r], "observed", v + R.spE[r], t, Obs.Read)
        elseif c == ReadOf.RegenSpirit and R.fsr[r] and not mixed then -- after its slot's Regen read (Power.lua)
            local v = o.b / f -- nonzero: f > 0 checked above
            R.spDecl[r], R.readT[r] = v, t
            R.spE[r], R.spL[r], R.spH[r], R.spQ[r] = v, v, v, 0
            I.Sample(R.regen[r], "observed", R.regE[r] + v, t, Obs.Read)
        end
    end
end)

-- Slot r has no band now: the bounds folded stay and age as any, and the rungs' flips pin again. Allocates nothing.
local function unband(r)
    R.bandOn[r], R.banded[r], R.markT[r] = false, false, -1
end

-- Slot r's band moved to [lo, hi) at bt. A crossing: its low end rose to the top of the last one by continuous regen,
-- so the value then was the new low end within a frame. Two at least I.PIN_GAP apart with no change we know of between
-- measure the regen (calibrate, never pin). A rise stamped at or within I.BAND_MARGIN after a change we know of is that
-- change shown (a gain inside the cell: the value is not the low end; L1794), so it starts over too, as does anything
-- else that moves the low end (a jump, a fall, full);
-- a band whose top alone moved is neither. So a percent band (widened: the ends never meet) and regen past a cell
-- between two stamps (10 a second polled less often than every point) are never measured. Allocates nothing.
local function crossing(r, lo, hi, bt)
    local was = R.bandLo[r]
    if lo == was then
        return
    elseif
        lo < was
        or abs(lo - R.bandHi[r]) > I.EPS
        or lo >= R.max[r] - I.EPS
        or nearStamp(R.movedT[r], bt, "since", true, r)
    then
        R.markT[r] = -1
        return
    end
    local from = R.markT[r]
    if from >= 0 then
        local dt = bt - from
        if dt < I.PIN_GAP then
            return -- they add up until the gap
        end
        local a, b, k, dl = spans(r, from, dt)
        local gain = lo - R.markV[r] - k
        -- each end stamped up to a step late (L1794): the cell took up to dt + I.BAND_STAMP, its entries' k with it;
        -- the bar shows whole points (L1800 p111): a fractional start edge was crossed at its whole point, up to a
        -- point later (0.4 s inside the rule at 2 a second), so the floor side counts the pair from there (less lo's
        -- own known gain, L2350)
        local low = (lo - floor(R.markV[r] + 1 - I.EPS)) * dt / (dt + I.BAND_STAMP) - k - dl -- nonzero: dt >= PIN_GAP
        low = low < gain and low or gain -- lo's known gain may sit under the estimate's (dl < 0): never a read-high under 0
        local m = R.shaped[r] and gain or gain / dt -- nonzero: dt >= PIN_GAP (1 s)
        calibrate(r, m, bt, a, b, from, Obs.Band, R.shaped[r] and low or low / dt)
    end
    R.markT[r], R.markV[r] = bt, lo
end

-- Slot r's live band [lo, hi), stamped bt, onto its records (integration design 2.4, both columns: owner L1671): the
-- ceiling, the floor and the estimate inside it; one at most a point wide is an exact read of `lo` (a pin that measures
-- nothing); a disjoint one wins both ends (no disagreement: it moves a point at every swing); it ends the
-- rest assumption and never sets a cap mark. A swing-paid slot's rise at a new stamp is a lift (owe, L1504); what a
-- re-assert takes back down (a usable clip of the last drain) is owed no more. Allocates nothing.
local function applyBand(r, lo, hi, bt, t)
    local e, l, h = R.est0[r], R.lo0[r], R.hi0[r]
    local top = bandTop(lo, hi)
    estDebt[r] = 0 -- measured
    R.pinValid[r] = false
    if R.banded[r] then
        local cE, cL = R.cutE[r], R.cutL[r]
        pin(r, lo, 0, t, "observed", Obs.Band)
        R.pinValid[r], R.exactT[r] = false, bt
        if R.swing[r] > 0 and bt ~= R.bandDone[r] then -- (L2216) its rise is owed below: a rung's count (cut())
            R.cutE[r], R.cutL[r] = cE, cL
            cut(r, e, l, h)
        end
    else
        local est, floor0, ceil0 = bound(e, l, h, "band", nil, true, lo, top, false, R.max[r])
        local was = l + R.over[r]
        apply(r, "band", est, floor0, ceil0)
        cut(r, e, l, h)
        R.assume[r], R.over[r] = false, 0
        regrid(r, was, t)
        I.Sample(R.power[r], "observed", est, t, Obs.Band)
    end
    if R.swing[r] > 0 and R.hi0[r] ~= h then -- (L2379 r4) its top predates the swings after bt: mayKeep
        local k = mayKeep(r, R.hi0[r], bt)
        if k > R.hi0[r] then
            apply(r, "band", nil, nil, (R.hi0[r] < h and k > h) and h or k) -- a cut never over the top before
        end
    end
    if R.swing[r] > 0 then
        if bt ~= R.bandDone[r] then
            owe(r, e, l, h, bt > R.liftT[r] and bt or R.liftT[r])
        else
            local d = R.liftE[r] - (e > R.est0[r] and e - R.est0[r] or 0)
            R.liftE[r] = d > 0 and d or 0
            d = R.liftL[r] - (l > R.lo0[r] and l - R.lo0[r] or 0)
            R.liftL[r] = d > 0 and d or 0
            d = R.liftH[r] - (h > R.hi0[r] and h - R.hi0[r] or 0)
            R.liftH[r] = d > 0 and d or 0
        end
    end
    R.bandDone[r] = bt
    I.bandUsed[r], I.bandUsedLo[r], I.bandUsedHi[r] = I.bandUsed[r] + 1, lo, hi
end

-- Slot r's band moved to the low end lo at bt: what its window (the last stamp, bt] teaches, when one source alone lies
-- in it (owner L1673); an event past the margin after the stamp is the next window's. The value itself needs none of
-- this. Allocates nothing.
local function closeWindow(r, lo, bt)
    local n, what, e = R.winN[r], R.winK[r], R.winT[r]
    if n > 0 and e > bt + 1e-6 then
        -- some of several, or one within the margin, may lie on either side: neither window is clean
        R.winN[r] = (n > 1 or nearStamp(e, bt, "until", false, r)) and 2 or 1
        return
    end
    R.winN[r] = 0
    local rise = lo - R.bandLo[r]
    if n ~= 1 or what == OTHER or rise <= 0 or not fighting or lo >= R.max[r] - I.EPS then
        return -- none, mixed, a fall, or capped
    end
    local h = what
    smpR[h], smpFrom[h], smpTo[h], smpAt[h], smpV[h] = r, R.bandAt[r], bt, e, rise
    smpCrit[h], smpLand[h] = false, false
end

-- A covered swing's outcome, as it settled: only a seen landed one teaches (a close with no row is none).
I.On(Obs.SwingSettled, function(o)
    local h = o.a
    if (h == 1 or h == 2) and o.b > swDone[h] then
        swDone[h] = o.b
    end
    if (h == 1 or h == 2) and o.c ~= I.HitKind.WOUND and o.c ~= -1 and o.b > avT[h] then
        avT[h] = o.b
        local r = backR[h]
        -- (L2168) a yes lifted the floor for this swing as landed: it was not (a pin since cleared backR)
        if r > 0 and abs(backAt[h] - o.b) < 1e-6 then
            backR[h] = 0
            -- at most what is left in the lift pool: a row read as this swing's may have netted it already
            local uL = R.liftL[r] < backL[h] and R.liftL[r] or backL[h]
            local uE = R.liftE[r] < backE[h] and R.liftE[r] or backE[h]
            R.liftL[r], R.liftE[r] = R.liftL[r] - uL, R.liftE[r] - uE
            apply(r, "lift.back", -uE, -uL)
            I.Sample(R.power[r], "modelled", R.est0[r], o.t, Obs.SwingSettled)
        end
        for s = 1, R.n do -- (L2379) it paid nothing: its lift comes out of the top
            if R.swing[s] == h or (h == 2 and R.swing[s] == 1 and R.swingOff[s] ~= 0) then
                mayLift(s, h, o.b, true)
                break
            end
        end
    end
    if (h == 1 or h == 2) and smpR[h] > 0 and abs(smpAt[h] - o.b) < 1e-6 then
        if o.c == I.HitKind.WOUND then
            smpLand[h] = true
        else
            smpR[h] = 0
        end
    end
end)

-- At a fold's end past the row's lag, after its reactions (a gain of theirs dated into the window unteaches it) and its
-- crit.
I.OnSettle(function(now)
    for h = 1, 2 do
        if smpLand[h] and now > smpTo[h] + I.TAKEN_ROW_LAG then
            smpLand[h] = false
            local r = smpR[h]
            if r > 0 then
                smpR[h] = 0
                local at = smpAt[h]
                local v, crit = I.SwingValue(r, h, at), smpCrit[h] and I.SwingCrit(r, h, at) or 0
                if v > 0 then
                    rescale(r, (smpV[h] - crit) / v, now, Obs.Band) -- nonzero: v > 0 checked
                end
            end
        end
    end
end)

-- Whether the band stamped bt describes a moment before an event of ours that its delay may still hide at t (the hold,
-- owner L1673): our own change at or after the stamp, a modelled step after it; whatever its stamp, one that cannot
-- show our spend (its low end `lo` has not fallen since). Second: whether our own change is why. Allocates nothing.
local function holdsBack(r, lo, bt, t)
    local shows, st, et = I.bandShows[r], R.shiftT[r], R.stepT[r]
    local own = bt <= st and t - st < shows or lo >= R.paidLo[r] and t - R.paidT[r] < shows
    return own or bt < et and t - et < shows, own
end

-- (L2402) Slot r's exact band [lo, hi) stamped bt, held at t by a modelled step alone: with a tick it cannot show yet
-- the top is at least the band's top (the pin dropped the point's fraction, a hit on us that rose it booked nothing:
-- L1723) and that tick, but never over a fact since. Allocates nothing.
local function tickTop(r, lo, hi, bt, t)
    local from, v = t - I.bandShows[r], 0
    for g = 1, G.n do
        v = v + (G.slot[g] == r and auraGain(g, from > bt and from or bt, t) or 0)
    end
    local k = v > 0 and not factAfter(r, R.stepT[r]) and mayKeep(r, bandTop(lo, hi) + v, bt) or 0
    if k > R.hi0[r] then
        apply(r, "tick", nil, nil, k - R.hi0[r])
    end
end

-- A live band of a power, re-asserted every drain (Sources/Bands.lua): after this drain's events and plain reads, before
-- its usability answers, which win (L1675). A slot read plain (in this drain, or in combat) needs none. A held one
-- (holdsBack) is live but not applied: it ends no assumption and moves no bound but the top (tickTop).
I.On(Obs.Band, function(o, t)
    local r, lo, hi = o.a, o.b, o.c
    if r < 1 then
        return
    elseif lo > hi or R.readable[r] or R.plainT[r] == o.t then
        return unband(r)
    end
    local bt = I.bandT[r]
    if not R.bandOn[r] then
        R.winN[r] = 0 -- the first band: no change to learn from
    elseif bt ~= R.bandAt[r] then
        local rise = lo - R.bandLo[r]
        if rise > 0 and (rise >= R.roseBy[r] or not nearStamp(bt, R.roseT[r], "until", true, r)) then
            R.roseT[r], R.roseBy[r] = bt, rise
        end
        if R.swing[r] == 0 then
            crossing(r, lo, hi, bt)
        else
            closeWindow(r, lo, bt)
        end
    end
    R.bandOn[r], R.banded[r] = true, hi - lo <= 1 + I.EPS
    R.bandAt[r], R.bandLo[r], R.bandHi[r] = bt, lo, hi
    if lo < R.paidLo[r] then
        R.paidT[r] = -1e9 -- it fell: it shows the spend
    end
    local held, own = holdsBack(r, lo, bt, t)
    if not held then
        applyBand(r, lo, hi, bt, t)
    elseif not own and R.banded[r] then
        tickTop(r, lo, hi, bt, t)
    end
end)

-- A landed swing (c = 1: Events/Rows.lua credited the target's wound to our white swing, so never an avoid and never
-- a swing an on-next-swing strike took) pays each slot of its hand one step (the off hand its own value). It is
-- staged when the wound arrives, one swing's lag after PLAYER_SWING (about 0.45 s main, about 1 s off, research
-- 2026-10-16-swing-outcome-pairing): believed rage trails the game's by that step, and lo stays a floor. Its crit
-- (c = 3, the same credit with a CRITICAL wound, right after its c = 1) adds the hand's `crit` once more, unscaled (an
-- exact, documented amount; the scale absorbs the model's error). A swing (c = 4) pays nothing; it and c = 1
-- keep the hand's hit rate. A credit's `b` names its record (the oracle): the first slot it pays keeps its deltas, and
-- its crit (the same `b`) adds to them. A landed swing at or before a rung that lifted the slot (our cast's success, a
-- usable answer or a flip's pin while its wound was in flight) was in the game's pool then: its step covers that lift
-- first (as if credited before the rung: lo stays a floor; owe). A swing after the rung owes nothing and leaves the lift
-- to an earlier one still in flight (the other hand's).
I.On(Obs.Swing, function(o, t)
    local hand, c = o.a, o.c
    local hit = 0
    if hand ~= 1 and hand ~= 2 then
        return
    elseif c == 4 then
        hitRate[hand] = (Stats.Ema(hitRate[hand], 0, 0, HIT_ALPHA, 0)) -- a swing: the share decays toward 0
        for r = 1, R.n do -- the estimate a credit of this swing is judged from (predict)
            if R.swing[r] == hand or (hand == 2 and R.swing[r] == 1 and R.swingOff[r] ~= 0) then
                seen(r, o.t, hand)
                swPrev[hand] = swT[hand] ~= o.t and swT[hand] or swPrev[hand]
                swE[hand], swL[hand], swT[hand], swTop[hand], swSp[hand] =
                    R.est0[r], R.lo0[r], o.t, math.huge, R.spends[r]
                snI[hand] = snI[hand] % SWN + 1
                local j = (hand - 1) * SWN + snI[hand]
                snT[j], snCE[j], snCL[j], snCH[j], snOwn[j] = o.t, R.liftCE[r], R.liftCL[r], R.liftCH[r], 0
                mayPut(r, hand, j, o.t)
                break
            end
        end
        return
    elseif c == 1 then
        swDone[hand] = o.t > swDone[hand] and o.t or swDone[hand]
        local h = hitRate[hand] + HIT_ALPHA
        h = h < 1 and h or 1
        hit, hitRate[hand] = h - hitRate[hand], h
    elseif c == 6 then -- a credit taken back (attribution-recovery spec §2.3): its record's deltas, with the hold
        local k = o.b >= 1 and o.b <= RECORDS and o.b or 0
        if k > 0 then
            retract(k, t)
        end
        return
    elseif c == 5 or c == 7 then -- assumed (5) or its confirmation (7), attribution-recovery spec §3.2
        swDone[hand] = o.t > swDone[hand] and o.t or swDone[hand]
        local k = o.b >= 1 and o.b <= RECORDS and o.b or 0
        if k > 0 and c == 5 then
            recA[k], recR[k], recGone[k], recSw[k], recLook[k] = 0, 0, false, o.t, false -- a fresh record
            recUE[k], recUL[k], recUH[k], recUT[k], recUS[k] = 0, 0, 0, -1, 0 -- (L2167) a reused id nets no lift
        elseif c == 5 then
            -- a lost close (no record, so no c = 7 follows): the hit rate takes the expected share it credits, else
            -- every lost row counts as an avoid, the scale inflates to make up the rate and each landed step (lo
            -- with it) overpays
            local h = hitRate[hand] + HIT_ALPHA * hitRate[hand]
            hitRate[hand] = h < 1 and h or 1
        end
        for r = 1, R.n do
            if R.swing[r] == hand or (hand == 2 and R.swing[r] == 1 and R.swingOff[r] ~= 0) then
                local v, sc = I.SwingValue(r, hand, o.t), R.scale[r]
                local e, lo, hi = R.est0[r], R.lo0[r], R.hi0[r]
                local pE, pL, pH = R.liftE[r], R.liftL[r], R.liftH[r]
                -- a rung that lifted the slot while this swing was out already holds its rage (owe): net it first
                local owes = o.t <= R.liftT[r] and t - R.liftT[r] <= I.LIFT_WINDOW
                local keep = o.t > R.emptyT[r] and 1 or 0 -- 0: a cast since spent this swing's rage with the pool
                if c == 5 then -- est and hi only: affordability never rests on an assumption
                    -- EV (decision 52 as ruled): the expected share of a step, read after the update above (a lost
                    -- close's: h0 x (1 - alpha^2), the swing's decay and the share's credit)
                    local f = hitRate[hand]
                    local de = v * sc * f * keep
                    local dh = mayLift(r, hand, o.t) > 0 and 0 or de -- (L2379) the swing's lift holds it until the row
                    if owes then
                        de, R.liftE[r] = net(de, R.liftE[r])
                        dh, R.liftH[r] = net(dh, R.liftH[r])
                    end
                    apply(r, "assumed", de, nil, dh)
                    booked(r, v * f * keep, o.t)
                    if k > 0 then
                        recAsm[k] = f
                        predict(k, r, hand, e, lo, hi, 0, e, math.huge)
                        -- judged by no answer: its answer would come before its row, a verdict would consume the record
                        -- and the row's confirmation (c = 7: the floor, the rest of the step, the hit rate) would be
                        -- dropped, starving SwingPerSecond and inflating the scale. Only a provider's HIT has a record
                        -- here (T.onAssume); the expectation at a lost close stages record 0.
                        recA[k] = 0
                    end
                elseif k > 0 and recR[k] == r then -- confirmed: the rest of a landed step, and its floor
                    R.liftRec[r] = owes and o.b or 0 -- as a landed swing's (c = 1): its crit pays the rest it owed
                    local w = I.SwingWidth(r, hand, o.t)
                    local _, fh = stepFactors(r)
                    local de, dh = v * sc * (1 - recAsm[k]) * keep, ((v + w) * fh - v * sc * recAsm[k]) * keep
                    if mayLift(r, hand, o.t) > 0 then -- (L2379) its assumption left the top to the lift: the whole step
                        local held = mayLift(r, hand, o.t, true)
                        dh = (v + w) * fh * keep
                        dh = dh > held and dh - held or 0
                    end
                    local dl = lowStep(r, hand, o.t) * keep
                    if owes then
                        de, R.liftE[r] = net(de, R.liftE[r])
                        dh, R.liftH[r] = net(dh > 0 and dh or 0, R.liftH[r])
                        dl, R.liftL[r] = net(dl, R.liftL[r])
                    end
                    de, dl = capCut(r, hand, o.t, de, dl)
                    apply(r, "confirmed", de, dl, dh > 0 and dh or 0)
                    lowT[hand] = o.t > lowT[hand] and o.t or lowT[hand]
                    booked(r, v * (1 - recAsm[k]) * keep, o.t)
                    local h = hitRate[hand] + HIT_ALPHA
                    h = h < 1 and h or 1
                    predict(k, r, hand, recE0[k], recLo0[k], recHi0[k], h - hitRate[hand], recX0[k], math.huge)
                    hitRate[hand] = h
                end
                ownCover(r, hand, o.t, pE, pL, pH)
                stepped(r, o.t)
                norm(r)
                I.Sample(R.power[r], "modelled", R.est0[r], t, Obs.Swing)
                break
            end
        end
        return
    elseif c ~= 3 then
        return
    end
    local k = o.b >= 1 and o.b <= RECORDS and o.b or 0
    if k > 0 and c == 1 then
        recA[k], recR[k], recGone[k] = 0, 0, false -- a fresh record: no stale prediction when its hand pays no slot
        recUE[k], recUL[k], recUH[k], recUT[k], recUS[k] = 0, 0, 0, -1, 0
    end
    -- the swing's own time (rage is gained at the swing: its form or aura then decides): c = 1 is stamped at it, its
    -- crit (stamped at the wound) takes its record's
    local at = c == 3 and k > 0 and recSw[k] > 0 and recSw[k] or o.t
    if c == 3 and smpR[hand] > 0 and abs(at - smpAt[hand]) < 1e-6 then
        smpCrit[hand] = true
    end
    for r = 1, R.n do
        if R.swing[r] == hand or (hand == 2 and R.swing[r] == 1 and R.swingOff[r] ~= 0) then
            local e, lo, hi = R.est0[r], R.lo0[r], R.hi0[r]
            local owes, owesL = false, false
            if c == 1 then -- the swing's own time (o.t), not the fold's
                local lifted = t - R.liftT[r] <= I.LIFT_WINDOW
                owes = o.t <= R.liftT[r] and lifted
                -- the row may be the hand's swing before this one (its row up to a landing lag late, so a fast off
                -- hand's rows cross its swings: Rows.lua stages it at the next swing), when that one has no landed
                -- step yet, was not settled as avoided, and a rung after it lifted the slot: the floor and the
                -- estimate then hold its rage, so their steps cover the lift first; the top keeps its step (the row
                -- may be this swing's: L2166)
                local prev = -1
                for j = (hand - 1) * SWN + 1, hand * SWN do
                    if snT[j] < o.t - 1e-6 and snT[j] > prev then
                        prev = snT[j]
                    end
                end
                owesL = not owes
                    and lifted
                    and prev > lowT[hand] + 1e-6
                    and prev <= R.liftT[r]
                    and t - prev <= I.LIFT_WINDOW
                    and abs(prev - avT[hand]) > 1e-6
                R.liftRec[r] = owes and o.b or (owesL and -o.b or 0)
                lowT[hand] = owesL and prev or (o.t > lowT[hand] and o.t or lowT[hand])
            else
                owes = R.liftRec[r] == o.b -- its crit pays the rest of what its landed step owed
                owesL = not owes and R.liftRec[r] == -o.b
            end
            local pE, pL, pH = R.liftE[r], R.liftL[r], R.liftH[r]
            -- a swing stamped in the emptying cast's own frame is dropped whatever the real order was (the safe side)
            if at > R.emptyT[r] then -- else a cast since spent this swing's rage with the whole pool
                swingStep(r, hand, c, t, owes, at, owesL)
            end
            local rk = o.b >= 1 and o.b <= RECORDS and o.b or 0 -- (k is cleared once the record's first slot is paid)
            if rk > 0 and (owes or owesL) then
                recUE[rk], recUL[rk] = recUE[rk] + pE - R.liftE[r], recUL[rk] + pL - R.liftL[r]
                recUH[rk], recUT[rk], recUS[rk] = recUH[rk] + pH - R.liftH[r], R.liftT[r], r
            end
            ownCover(r, hand, at, pE, pL, pH)
            if k > 0 and c == 1 then
                local x = abs(o.t - swT[hand]) < 1e-6 and swE[hand] < e and swE[hand] or e
                predict(k, r, hand, e, lo, hi, hit, x, math.huge)
                recSw[k], recLook[k] = o.t, true
                k = 0
            elseif k > 0 and recR[k] == r and recHand[k] == hand then
                local white = recE0[k] + recEst[k] -- the estimate after the hit's own step
                predict(k, r, hand, recE0[k], recLo0[k], recHi0[k], recHit[k], recX0[k], white) -- its crit: both steps
                k = 0
            end
        end
    end
end)

-- Our own cast succeeded: the game had its cost (a rung); Families/Now.lua then pays it. An on-next-swing strike's
-- success arrives with its swing, where Now.lua pays it, so its press says nothing here.
I.On(Obs.CastSuccess, function(o, t, lag)
    local a = o.a
    local r = I.ab.slot[a]
    for s = 1, R.n do
        seen(s, o.t, OTHER) -- our cast: no window holding it is clean
    end
    I.SettleDebt(r)
    if I.ab.obj[a].onNextSwing then
        -- (L2379) the strike replaced its main-hand swing (Events/Rows.lua): no white rage, so that swing's lift comes
        -- out of the top; with its swing still to come, that swing lifts nothing (Obs.Swing c = 4)
        local w, found = I.Melee.STRIKE_WINDOW + 1e-6, false
        for s = 1, R.n do
            if R.swing[s] == 1 then
                for j = 1, SWN do
                    if snT[j] >= 0 and abs(snT[j] - o.t) <= w then
                        found = true
                        mayLift(s, 1, snT[j], true)
                    end
                end
                break
            end
        end
        strikeT = found and -1 or o.t
    end
    if r == 0 or I.ab.obj[a].onNextSwing then
        return
    end
    local c = I.CastCost(o, a)
    local e, lo, hi = R.est0[r], R.lo0[r], R.hi0[r]
    if c > 0 and ladder(r, c, true, t, lag) then
        I.Sample(R.power[r], "pinned", R.est0[r], t, Obs.CastSuccess)
    end
    owe(r, e, lo, hi, o.t)
end)

-- A row on us at t may be rage that showed inside a waiting swing's window: that swing teaches nothing.
local function unteach(t)
    for h = 1, 2 do
        if smpR[h] > 0 and t <= smpTo[h] + I.TAKEN_ROW_LAG then
            smpR[h] = 0
        end
    end
end

-- A hit on the player (kinds 1-6; a heal brings no rage): each slot with a `taken` gains what it returns, the interval
-- by its half-width (lo never below the estimate's gain minus it), clamped to [0, max]; kept out of the regen
-- measurement and counted as our own gain (a flip it explains pins exactly, as I.ResourceShift's); one `modelled`
-- sample at the hit, and the gain into its second's bin. A `taken` that raises is counted as a `now`'s error. While a
-- band of the slot is live the row moves nothing in the value and holds no band (owner L1723): that rage showed at the
-- damage, and a melee row trails it by 0.39-0.57 s (docs/research/2026-10-23-damagemeter-api.md). The bin still counts.
-- A wound row, or one of any kind whose `taken` pays, unteaches a waiting swing (the rage was maybe in its window).
I.On(Obs.PlayerHit, function(o, t)
    local kind = o.a
    if kind < I.HitKind.WOUND or kind > I.HitKind.MISS then
        return
    end
    for r = 1, R.n do
        seen(r, o.t, OTHER)
    end
    if kind <= I.HitKind.BLOCKED then -- the damage was up to the row's lag ago: in that swing's window, maybe
        unteach(o.t)
    end
    if kind <= I.HitKind.BLOCKED and o.b < 0 then
        return -- a wound's secret amount (b = -1, Sources/Player.lua): its rage is the estimate path (L128), not built
    end
    for r = 1, R.n do
        local f = R.taken[r]
        if f then
            local ok, gain, width = I.Guard(f, t, I.HitName[kind], o.b, o.c)
            if ok and type(gain) == "number" and gain > 0 then
                unteach(o.t) -- a paying block or avoid too (re-review N4)
                if not R.bandOn[r] then
                    width = type(width) == "number" and width > 0 and width or 0
                    local lo = R.lo0[r] + (gain > width and gain - width or 0)
                    apply(r, "taken", R.est0[r] + gain, lo, R.hi0[r] + gain + width)
                    norm(r)
                    -- the full gain even when capped, as I.ResourceShift does (review minor 3: skipped for both)
                    R.pinDelta[r], R.gain[r], R.pinOwn[r] = R.pinDelta[r] + gain, R.gain[r] + gain, true
                    I.Sample(R.power[r], "modelled", R.est0[r], t, Obs.PlayerHit)
                end
                moved(r, t)
                local sec = floor(t) -- out of combat too: the pull's own hits count once combat starts
                local i = sec % I.TAKEN_WINDOW + 1
                local bin, stamp = R.takenBin[r], R.takenSec[r]
                if stamp[i] ~= sec then
                    bin[i], stamp[i] = 0, sec
                end
                bin[i] = bin[i] + gain
            end
        end
    end
end)

--- The time of `hand`'s latest swing (1 main, 2 off) whose gain the believed floor does not hold yet, else 0 (GAP AK).
--- The game pays it at the swing (checkpoint R1); the floor takes it at the first usability answer that can show it
--- (about ORACLE_MIN later: a rung, so a cost above the floor) or at its wound row's credit (a landing lag later).
--- Hekili's swing forecast counts that swing as past meanwhile, so for a poll every rage-gated line ranked as
--- unaffordable (flicker 4.1/min); Engine/Sim/State.lua forecasts its gain instead, one poll after the answers can
--- show it (no press before). Not pending once an answer above the floor since that point ended it, per hand: a short
--- one only within the floor + the visible pending swings' low steps (above, a paid swing answers short too); a yes
--- only for the hand whose gain it could show (one the other hand's top step alone, a crit included, could not reach;
--- neither: the earlier swing); one under the floor proves nothing. Also not once its swing ticket closes (credited, or
--- no credit within its pending window: Events/Tickets.lua's T.SwingPending), after a spend from the slot (its cast's
--- rung holds what the game had), or for a slot read plain, or once an exact band stamped at or after the swing was
--- applied, or by an exact band past its delay behind the swing (I.bandShows: an older one may not show it yet, owner
--- L1673). Allocates nothing.
function VS.SwingPending(hand)
    local p = I.Tickets.SwingPending(hand, I.clock) -- the swing ticket owns it (open, uncredited, in its window)
    -- `not I.built`: no slot pays before a build (the harness's stub world ticks swings unbuilt; ORACLE_MIN arrives in it)
    if p == 0 or not I.built or heardT[hand] > p + I.Log.ORACLE_MIN - 1e-6 then
        return 0 -- shown, credited, or no credit one landing lag on: avoided
    end
    local paid = false
    for r = 1, R.n do
        if R.swing[r] == hand or (hand == 2 and R.swing[r] == 1 and R.swingOff[r] ~= 0) then
            local shows = R.banded[r] and I.clock - p >= I.bandShows[r]
            if R.readable[r] or shows or R.exactT[r] >= p - 1e-6 or R.spends[r] ~= swSp[hand] then
                return 0
            end
            paid = true
        end
    end
    return paid and p or 0 -- no swing-paid slot on that hand: nothing pends
end

--- (tank design §1.2.4) A power type's learned gain per second from hits on the player: its `taken` gains of
--- the last TAKEN_WINDOW whole seconds to `now` / TAKEN_WINDOW, in combat only (0 out of combat, or with no `taken`).
--- Allocates nothing.
function VS.TakenRate(powerType, now)
    local r = R.slotOf[powerType]
    if not r or not R.taken[r] or not fighting then
        return 0
    end
    local sec, sum, bin, stamp = floor(now), 0, R.takenBin[r], R.takenSec[r]
    for i = 1, I.TAKEN_WINDOW do
        if stamp[i] > sec - I.TAKEN_WINDOW and stamp[i] <= sec then
            sum = sum + bin[i]
        end
    end
    return sum / I.TAKEN_WINDOW -- nonzero: a constant
end

-- One band's parts (casting reg = M + cS, spirit sp = (1 - c)S) at static share n instead of c: S as coefAt takes it.
-- At c = 1 the casting part moves by sa and the spirit part takes sb (each nil: all of reg, exact without mp5): a
-- band's two parts may take two ends of S (L2382), so its total may move.
local function reshare(reg, sp, c, n, sa, sb)
    if c < 1 then
        local s = sp / (1 - c) -- nonzero: c < 1
        return reg + (n - c) * s, (1 - n) * s
    end
    return reg + (n - c) * (sa or reg), (1 - n) * (sb or reg)
end

--- (L961/L963) Re-reads each slot's function static share after our own cast's `now` (Families/Now.lua): the cast may
--- have changed what it reads (an armor's casting share). In combat a change from c to n moves (n - c) x S between the
--- parts, every band and the declared rates alike, and the interval across it measures nothing; out of combat only the
--- share moves (the poll's out-of-combat regen read keeps the parts the game's). A raise keeps c. The stored parts are
--- the game's pair as read, so the combat start's re-read (refresh) moves none. Allocates nothing.
function I.ShareRead()
    for r = 1, R.n do
        local f = R.shareDef[r]
        -- no retry (finite's): a share that raised waits for the next build or combat start, not every cast
        local n = type(f) == "function" and finite((I.Eval(f, I.clock)))
        if n then
            n = n < 0 and 0 or n > 1 and 1 or n
            local c = R.share[r]
            -- shortcut: out of combat only c moves, so a swap then a pull before the next out-of-combat regen poll
            -- fights with the old pair under the new c (casting part off by (n - c) x S until the EMA moves it); move
            -- the parts out of combat too (when the stored pair predates the swap) once a trace or report shows it.
            if n ~= c and fighting then
                -- (L2382) off a full share with a declared S (as coefAt: never above the learned rate): the estimate
                -- takes it, the floor's casting part all of it and its spirit part S less the spread, the top the
                -- reverse; without one all of each band (nil). Q, a read-high offset, splits as before (by its own size)
                local S, sE, sL, sH, sD = c >= 1 and R.spReg[r] or 0, nil, nil, nil, nil
                if S > 0 then
                    local lo = S * (1 - I.REGEN_SPREAD)
                    sE, sL = S < R.regE[r] and S or R.regE[r], lo < R.regL[r] and lo or R.regL[r]
                    sH, sD = lo < R.regH[r] and lo or R.regH[r], S < R.decl[r] and S or R.decl[r]
                end
                R.regE[r], R.spE[r] = reshare(R.regE[r], R.spE[r], c, n, sE, sE)
                R.regL[r], R.spL[r] = reshare(R.regL[r], R.spL[r], c, n, nil, sL)
                R.regH[r], R.spH[r] = reshare(R.regH[r], R.spH[r], c, n, sH, nil)
                R.regQ[r], R.spQ[r] = reshare(R.regQ[r], R.spQ[r], c, n) -- linear below c = 1: E - Q stays exact
                R.decl[r], R.spDecl[r] = reshare(R.decl[r], R.spDecl[r], c, n, sD, sD)
                R.pinValid[r] = false
                moved(r, I.clock)
            end
            R.share[r] = n
        end
    end
end

I.On(Obs.CombatStart, function(o, t)
    fighting, fightT = true, t
    refresh()
    for r = 1, R.n do
        seen(r, t, OTHER)
        I.Reset("resource.pull", r)
        moved(r, t)
    end
end)

--- (providers spec §4.3) The fight's usability flips at an unchanged cost and the summed |estimate - cost| at them,
--- over every slot: the rage error an Outcomes provider should move. Allocates nothing.
function I.PinError()
    local n, e = 0, 0
    for r = 1, R.n do
        n, e = n + R.pinN[r], e + R.pinErr[r]
    end
    return n, e
end

-- Out of combat a resource falls toward its rest value: the interval opens down to it (lo never over-promises), and
-- a decaying slot's rate is re-read; a stepped one loses its first quantum at once (front-loaded).
I.On(Obs.CombatEnd, function(o, t)
    fighting = false
    for r = 1, R.n do
        for i = 1, I.TAKEN_WINDOW do
            R.takenSec[r][i] = -1
        end
        R.decay[r] = decayOf(r)
        if not R.maxRead[r] then
            setMax(r, maxOf(r))
        end
        if R.rest[r] < R.lo0[r] then
            apply(r, "rest", nil, R.rest[r])
        end
        I.Reset("resource.combat", r) -- estDebt, pinValid: nothing above reads them
        moved(r, t)
        local stepped = R.decayIv[r] > 0 and R.decayNext[r] == 0 and R.decay[r] > 0
        if stepped and R.est0[r] > R.rest[r] and decayFrom(r, t, t) then
            beat(r, t)
        end
    end
end)

-- Slot r's window ends at `u` from t on: what the move changes of the spirit part credited since t (a success folded
-- late, GAP W) is taken back (the window grew) or credited (it shrank). Allocates nothing.
local function window(r, t, u)
    local late = I.clock - t
    late = late > 0 and late or 0
    local _, b0 = spans(r, t, late)
    R.fsrUntil[r] = u
    local _, b1 = spans(r, t, late)
    local d = b0 - b1
    if d ~= 0 then
        apply(r, "window", -(R.spE[r] * d), -(R.spL[r] * d), -(R.spH[r] * d)) -- x + -(p) is x - p in doubles
        R.pinB[r] = R.pinB[r] - d
        norm(r)
    end
end

-- (MANA-FLOOR) A projectile's `now_impact` (Families/Now.lua landOne) that opens a regen entry's aura runs at the
-- landing's estimate t, folded at I.clock: called before it (no `dev`), then after it with how far the landing may lie
-- from t and its cast's time. What it adds to the regen since the landing is credited, for lo from the latest landing
-- (t + dev), for hi from the earliest (never before the cast); a pin since (a mana read, a crossing) holds its part
-- already. Allocates nothing.
-- shortcut: the rates at t stand to the clock; split at the five-second rule's edge and the buff's end if a trace shows
-- a landing folded that late with no pin since
local landA, landB, landK, landL, landH = {}, {}, {}, {}, {} -- by slot: coefAt's rates before
function I.LandingRegen(t, dev, castT)
    local c = I.clock
    local first = dev and (t - dev > castT and t - dev or castT)
    for r = 1, R.n do
        if R.shaped[r] then
            local a, b, k, dl, dh = coefAt(r, t, t < R.fsrUntil[r])
            if dev then
                a, b, k, dl, dh = a - landA[r], b - landB[r], k - landK[r], dl - landL[r], dh - landH[r]
                if a ~= 0 or b ~= 0 or k ~= 0 then
                    local p, lo = R.pinT[r], R.lo0[r]
                    local late = c - (t > p and t or p)
                    local l = (R.regL[r] * a + R.spL[r] * b + k + dl) * (c - (t + dev > p and t + dev or p))
                    apply(
                        r,
                        "landing",
                        (R.regE[r] * a + R.spE[r] * b + k) * late,
                        l,
                        (R.regH[r] * a + R.spH[r] * b + k + dh) * (c - (first > p and first or p))
                    )
                    if l < 0 and R.over[r] > 0 then -- past the measured floor's 0: off the model's (I.ResourceShift)
                        local o = R.over[r] + l - (R.lo0[r] - lo)
                        R.over[r] = o > 0 and o or 0
                    end
                    R.pinA[r], R.pinB[r] = R.pinA[r] + a * late, R.pinB[r] + b * late
                    R.pinDelta[r] = R.pinDelta[r] + k * late
                    norm(r)
                end
            else
                landA[r], landB[r], landK[r], landL[r], landH[r] = a, b, k, dl, dh
            end
        end
    end
end

local chanT = -1e9 -- the channel in progress's start (Obs.ChannelStart's time)

-- A paid channel holds the casting rate to its end, however it ends (wowsims mana.go:236-241, 405-416): the spend
-- made within I.GAIN_SHOWS of its start is the channel's, in either event order. Known difference: wowsims records the
-- payment on the channel's dot at its start (mana.go:272-281) and keeps the hold through a later unrelated spend; we
-- cannot tell whose a spend is, so any spend further than I.GAIN_SHOWS from the start drops the hold and opens a plain
-- 5 s window: optimistic when that spend was the channel's own, heard late (the spirit part is credited early, until
-- the next pin). A stop or update of an older channel (Casts.lua's check) leaves the newer channel's hold alone.
I.On(Obs.ChannelStart, function(o)
    chanT = o.t
    for r = 1, R.n do
        if R.fsr[r] then
            local held = abs(o.t - R.fsrFrom[r]) <= I.GAIN_SHOWS
            R.fsrHeld[r] = held
            if held and o.b > R.fsrUntil[r] then
                window(r, o.t, o.b)
            end
        end
    end
end)

I.On(Obs.ChannelUpdate, function(o)
    if I.channel and I.castAb ~= o.a then
        return -- an older channel's
    end
    for r = 1, R.n do
        if R.fsrHeld[r] then
            local u = R.fsrFrom[r] + I.FSR
            window(r, o.t, o.b > u and o.b or u)
        end
    end
end)

I.On(Obs.ChannelStop, function(o)
    if I.channel and I.castAb ~= o.a then
        return -- an older channel's (Casts.lua already cleared I.channel for this channel's own stop)
    end
    for r = 1, R.n do
        if R.fsrHeld[r] then
            R.fsrHeld[r] = false
            local u = R.fsrFrom[r] + I.FSR
            window(r, o.t, o.t > u and o.t or u)
        end
    end
end)

--- Our own cast changed slot r by `delta` at t (spec §5.3): the interval moves by the same amount, written as a
--- `modelled` sample. `late` (a swing's reaction, folded at its row after t: the swing's hand, 1 or 2): a gain of
--- that hand's swing at t (one of its latest SWN: an off-hand row may settle after that hand's next swing) first covers
--- the slot's rung lift (owe) up to what the rungs since that swing lifted, less what its own steps covered (ownCover),
--- within I.LIFT_WINDOW: the rung already showed the pool with it (L1504). Never a lift an earlier swing owes (L1525
--- ruling (a)). `at` (optional): the change's date in the swing ring's net (ownSince) when not t (a refund's: its cast,
--- L2310). `unseen`: a gain of an outcome nobody saw, est and hi only (lo and what lo's lift owes stay). Allocates
--- nothing. A swing's gain (`late`) from before our cast that emptied the pool went with it (R.emptyT), as its step.
function I.ResourceShift(r, delta, t, event, late, at, unseen)
    if late and delta > 0 and t <= R.emptyT[r] then
        return false
    end
    local de, dl, dh = delta, delta, delta
    local j = (late == 1 or late == 2) and delta > 0 and snap(late, t) or 0
    if j > 0 and I.clock - R.liftT[r] <= I.LIFT_WINDOW then
        local u
        de, u = cover(delta, R.liftE[r], R.liftCE[r] - snCE[j])
        R.liftE[r], snCE[j] = R.liftE[r] - u, snCE[j] + u
        if not unseen then
            dl, u = cover(delta, R.liftL[r], R.liftCL[r] - snCL[j])
            R.liftL[r], snCL[j] = R.liftL[r] - u, snCL[j] + u
        end
        dh, u = cover(delta, R.liftH[r], R.liftCH[r] - snCH[j])
        R.liftH[r], snCH[j] = R.liftH[r] - u, snCH[j] + u
    end
    -- the band already holds this gain: it starts no hold, no short answer is put down to it, and lo takes none (the
    -- band's low end has it; est and hi the re-assert clips, which only narrows, so it could not take lo back)
    local shown = delta > 0 and event ~= Obs.Avoided and shownGain(r, delta, t)
    if shown or (unseen and delta > 0) then
        dl = 0
    end
    if delta < 0 or event == Obs.Avoided then
        ownSince(r, delta, at or t)
    end
    if j > 0 then -- (BELIEF-CAP-ORDER) the reaction's gain was paid at its swing: under that swing's top, as its step
        de, dl = capCut(r, late, t, de, dl)
    end
    -- (L2311) a refund dated before a ring swing was in the pool that swing capped: under each such swing's top too.
    -- shortcut: the top counts our spends and refunds only, so a gain since that swing (another swing, a tick) cuts the
    -- refund though the game paid it (lo and est low, the safe side); upgrade if a trace shows est under after a refund
    if at and delta > 0 and R.swing[r] ~= 0 then
        for k = 1, 2 * SWN do
            if snT[k] > at + 1e-6 then
                de, dl = cutAt(r, k, de, dl)
            end
        end
    end
    local lo = R.lo0[r]
    apply(r, "shift", de, dl, dh)
    if delta < 0 and R.over[r] > 0 then -- the part the measured floor could not lose (at 0) comes off the model's
        local o = R.over[r] + delta - (R.lo0[r] - lo)
        R.over[r] = o > 0 and o or 0
    end
    norm(r)
    R.pinDelta[r] = R.pinDelta[r] + delta
    if delta ~= 0 then
        moved(r, t)
        seen(r, t, OTHER)
        if event ~= Obs.Avoided then
            if not shown and t > R.shiftT[r] then
                R.shiftT[r] = t
            end
            if delta < 0 and R.bandOn[r] then
                R.paidT[r], R.paidLo[r] = t, R.bandLo[r]
            end
        end
    end
    if delta > 0 then
        R.gain[r] = R.gain[r] + delta -- explains a flip (the Usable apply)
        R.pinOwn[r] = true
        if event == Obs.CastSuccess then -- a cast's declared gain, not a refund (I.GAIN_SHOWS)
            if not shown then
                ownGain(r, delta, t)
            end
            R.castGain[r] = R.castGain[r] + delta
        end
    elseif delta < 0 then
        R.spends[r] = R.spends[r] + 1 -- a spend between a credit and its verdict voids the verdict (the oracle)
        R.sinceShort[r], R.sinceYes[r], R.sinceSnap[r], R.capT[r] = math.huge, false, false, -1e9
        -- (L2021) a yes of this instant proved the pool before the spend: the floor reads it less this, the jump test not
        R.yesS[r] = R.yesS[r] - delta
        if R.fsr[r] then
            -- our own spend: the spirit part pauses (the five-second rule, C3), to the channel's end when it paid one;
            -- any other spend during a channel drops the hold (the known difference above)
            local u = t + I.FSR
            local held = I.channel == true and abs(t - chanT) <= I.GAIN_SHOWS
            R.fsrFrom[r], R.fsrHeld[r] = t, held
            window(r, t, held and I.castEnd > u and I.castEnd or u)
        end
    end
    I.Sample(R.power[r], "modelled", R.est0[r], t, event)
    return shown
end

--- The least slot r regenerates over (from, from + dt]: the floor's rates over the spans (spans, above); 0 for a slot
--- its swings pay; on mana whole client steps only (L2349). A late refund's floor (Families/Now.lua, L1832). Allocates
--- nothing.
function I.RegenLo(r, from, dt)
    if R.swing[r] ~= 0 or dt <= 0 then
        return 0
    end
    local a, b, k, dl = spans(r, from, dt)
    -- (L2349) a mana slot counts the whole client steps from `from` only
    local cut = R.type[r] == MANA and cutFrom(r, from, from + dt) or 0
    return R.regL[r] * a + R.spL[r] * b + k + dl - cut
end

--- An avoided cast's refund `d` (> 0) to slot r, dated at that cast's success (the server refunds there, the user
--- 2026-10-20; the target's avoid only reports it later): est and hi take it, clamped by the lowest top a short answer
--- set since the cast plus what the slot gained since that answer (the answer already saw the refunded pool; regen or
--- a credit after it adds to the truth); lo takes it only when no usable answer raised lo since the cast, est only
--- when none raised est (else that answer's bound already holds the refund). `held`: an answer since the cast raised
--- either, before a later spend reset those marks (a late refund: the CDM verdict's), so lo and est stay. `dL`, `dH`
--- (optional, both or neither; neither: d): what lo and hi take instead (a `now`'s spend clamped each at 0 apart: Families/Now.lua).
--- `fE`, `fL` (optional): floors est and lo reach at least, before the tops clamp them (what the slot held before a
--- `now` whose spend the avoid gives back, plus the share: an answer since the cast only bounds it from below, so it
--- can raise that give-back, never cancel it). `castT` (optional): the cast's success, the refund's date in the swing
--- ring's net (L2310: a swing after the cast paid into the refunded pool; nil: t). Returns what est, lo and hi took
--- (I.Unrefund's). Allocates nothing.
function I.Refund(r, d, t, held, dL, dH, fE, fL, castT)
    local lo, e, top, hi = R.lo0[r], R.est0[r], R.sinceShort[r], R.hi0[r]
    if top < math.huge then
        local moved = e - R.sinceShortEst[r]
        top = top + (moved > 0 and moved or 0)
    end
    I.ResourceShift(r, d, t, Obs.Avoided, nil, castT)
    if dL then -- a `now`'s give-back: lo and hi take dL and dH from where they were
        apply(r, "refund.give", nil, lo + dL, hi + dH)
        norm(r)
    end
    -- The nine clamps (CLAMP-r1), each a ruling. Keeps: an answer heard since the cast already holds the refund.
    -- step 1 KEEP LO: a usable answer since the cast raised lo, or `held` (a late refund, L1096): lo stays
    if held or R.sinceYes[r] then
        apply(r, "refund.keep_lo", nil, lo)
    end
    -- step 2 KEEP EST: one raised est, or `held`: est stays
    if held or R.sinceSnap[r] then
        apply(r, "refund.keep_est", e)
    end
    -- Floors: the give-back's own (L1237, L1295 I1: before the tops, so an answer only bounds it from below).
    -- step 3 FLOOR LO: lo at least fL
    if fL and R.lo0[r] < fL then
        apply(r, "refund.floor_lo", nil, fL)
        norm(r)
    end
    -- step 4 FLOOR EST: est at least fE
    if fE and R.est0[r] < fE then
        apply(r, "refund.floor_est", fE)
    end
    -- Tops: the lowest top a short answer set since the cast, plus what the slot gained since (it saw the refunded pool).
    -- step 5 TOP HI: hi at most the top, with the lifts of the swings it predates (L2379: mayKeep)
    if R.hi0[r] > top then
        local k = mayKeep(r, top, NEG)
        if R.hi0[r] > k then
            apply(r, "refund.top_hi", nil, nil, k)
        end
    end
    -- step 6 TOP EST: est at most the top
    if R.est0[r] > top then
        apply(r, "refund.top_est", top)
    end
    -- step 7 TOP LO: lo at most the top
    if R.lo0[r] > top then
        apply(r, "refund.top_lo", nil, top)
    end
    -- The order (D-R3): a floor or a keep may have left lo over est, or est over hi.
    -- step 8 EST OVER LO: est up to lo
    apply(r, "refund.est_over_lo")
    -- step 9 HI OVER EST: hi up to est
    apply(r, "refund.hi_over_est")
    if dL then -- a `now`'s give-back explains a flip (R.gain) by what est took, not by the whole take
        local took = R.est0[r] - e
        R.gain[r] = R.gain[r] - d + (took > 0 and took or 0)
    end
    return R.est0[r] - e, R.lo0[r] - lo, R.hi0[r] - hi
end

--- An avoid's give-back of what a `now` spent (Families/Now.lua) explains the rung lifts of slot r since that cast
--- (sE, sL, sH: R.liftE/L/H at the cast) up to what it gave back (gE, gL, gH): the pool was never spent, so no swing's
--- wound owes that part (owe). A window reset since the cast reads as less lift since (kept owed: est low, the safe
--- side). Allocates nothing.
function I.LiftExplained(r, sE, sL, sH, gE, gL, gH)
    local u = R.liftE[r] - sE
    u = u < gE and u or gE
    R.liftE[r] = u > 0 and R.liftE[r] - u or R.liftE[r]
    u = R.liftL[r] - sL
    u = u < gL and u or gL
    R.liftL[r] = u > 0 and R.liftL[r] - u or R.liftL[r]
    u = R.liftH[r] - sH
    u = u < gH and u or gH
    R.liftH[r] = u > 0 and R.liftH[r] - u or R.liftH[r]
end

--- Our cast's `now` took slot r's top to 0 at t (Families/Now.lua; -1e9: its avoid gave the pool back): a swing at or
--- before t was in the pool it spent, so its credit pays nothing (L1793, R.emptyT). Allocates nothing.
function I.Emptied(r, t)
    R.emptyT[r] = t
end

--- (BELIEF-CAP-ORDER) Our cast at t left slot r at `c` at most (a clamp to a ceiling): a swing at or before t paid into
--- the pool the cast clamped, so each such ring swing's top (capCut: max plus our net since it) is c at most, our net
--- counted again from t. est, lo and hi stay the `now`'s. Allocates nothing.
function I.ResourceCeiling(r, c, t)
    if R.swing[r] ~= 0 then
        local u = c - R.max[r]
        for j = 1, 2 * SWN do
            if snT[j] >= 0 and snT[j] <= t + 1e-6 and snOwn[j] > u then
                snOwn[j] = u
            end
        end
    end
end

--- A refund `d` proven wrong (the CDM verdict's, struck: Families/Now.lua I.VerdictTakeBack) comes back out of slot r:
--- est, lo and hi lose what it gave them (dE, dL, dH, I.Refund's returns). No spend: the ladder's marks, the spend
--- serial and mana's five-second window stay. `pinT0`: the slot's pin time at the refund; a pin since reset pinDelta
--- with the refund in it, so the measurement keeps nothing of it. `gain`: d is a cast's `now` gain taken back
--- (Families/Now.lua), never in the swing ring's net (ownSince counts spends and refunds only). Allocates nothing.
function I.Unrefund(r, d, dE, dL, dH, t, pinT0, gain)
    apply(r, "unrefund", -dE, -dL, -dH) -- x + -d is x - d in doubles; then lo down to est, hi up to est
    norm(r)
    if not gain then
        ownSince(r, -d, math.huge) -- out of every ring swing's net: its date is not kept (only lowers the bound)
    end
    R.gain[r] = R.gain[r] - d
    moved(r, t)
    if R.pinT[r] == pinT0 then
        R.pinDelta[r] = R.pinDelta[r] - d
    end
    I.Sample(R.power[r], "modelled", R.est0[r], t, Obs.Avoided)
end

--- Our own cast set slot r to [v, v + width] (`width`: what a roll the belief does not see may add): the estimate
--- takes the floor, moved as a cast's change (I.ResourceShift), and the interval is exactly that; the top leaves an
--- older top's decay grid (I.OnAdvance starts its own). Allocates nothing.
function I.ResourceSet(r, v, width, t, event)
    I.ResourceShift(r, v - R.est0[r], t, event)
    local was = R.lo0[r] + R.over[r]
    apply(r, "set", nil, v, v + width)
    cut(r, 0, 0, 0, true)
    R.topT[r] = t -- (L2379) a fact under the top, as a pin's: a swing before it is in it (factAfter)
    R.over[r], R.topNext[r] = 0, 0
    regrid(r, was, t)
end

--- (L1832, cp-fact-4) Our own cast at t may have gained slot r `d` (> 0) the belief does not book (a proc chance
--- strictly between 0 and 1: owner L1397, no expected value): est and lo stay; the top takes d (L1852 (a): as a
--- crit's critMay, the top only, capped at the max; facts since set it again), and the regen pins learn of it (a window
--- holding t measures nothing, pin). Allocates nothing.
function I.ResourceMayGain(r, d, t)
    apply(r, "shift", nil, nil, d)
    if t > R.mayT[r] then
        R.mayT[r] = t
    end
    if R.mayD[r] == 0 or d < R.mayD[r] then -- (L2349) the least since the window's start (pin)
        R.mayD[r] = d
    end
end

--- Our own cast gained `d` (> 0) to slot r by a roll the belief does not see, `spread` either side (L481: a potion's
--- restore): the estimate takes the average as a cast's change (I.ResourceShift), the floor the roll's low end (never
--- a loss: a spread over the average, a roll under half a proc, L2019 (1)) and the top its high end, each from where it
--- was; a gain the band already shows adds nothing to lo. Allocates nothing.
function I.ResourceGainSpread(r, d, spread, t, event)
    local lo, hi = R.lo0[r], R.hi0[r]
    if t > R.rollT[r] then -- (CORE-REGEN-LOOPS r3) a chance gain's window holding it measures nothing (pin)
        R.rollT[r] = t
    end
    local shown = I.ResourceShift(r, d, t, event)
    if shown then
        apply(r, "spread.keep", nil, lo)
        apply(r, "spread", nil, nil, hi + d + spread)
    else
        apply(r, "spread", nil, lo + (d > spread and d - spread or 0), hi + d + spread) -- a gain never lowers lo
    end
    norm(r)
end

-- What slot r's out-of-combat decay takes from the clock to `now`, as a fold from the clock to `now` (I.OnAdvance)
-- takes it from each of the estimate, lo and the top above rest: the continuous fall, or the grid's quanta at or before
-- `now` (`up`: the projected estimate is above rest, as a gain before the decay starts it; with the estimate resting,
-- the top's grid). 0 in combat. Allocates nothing.
local function decayAhead(r, now, up)
    local d = R.decay[r]
    if fighting or d <= 0 or now <= I.clock then
        return 0
    end
    local start = decayFrom(r, I.clock, now)
    if not start then
        return 0
    end
    local iv = R.decayIv[r]
    if iv <= 0 then
        return d * (now - start)
    end
    local n = R.decayNext[r]
    if start > I.clock or n == 0 and up then
        n = start
    elseif n == 0 then
        n = R.topNext[r] > 0 and R.topNext[r] or start + iv -- the estimate rests: the top's grid (I.OnAdvance)
    end
    if n > now then
        return 0
    end
    return (floor((now - n) / iv) + 1) * d * iv -- nonzero: iv > 0 checked
end

--- (spec §3.2) The believed amount of a power type at `now`: the clock values plus continuous regen x dt and the
--- aura-gated ticks to `now`, each clamped to [0, max], less the out-of-combat decay to `now` (never below rest);
--- conf 1 - (hi - lo) / max, halved within SNAP_HOLD of a snap. Allocates nothing.
function VS.Power(powerType, now)
    local r = R.slotOf[powerType]
    if not r then
        return I.UNKNOWN
    end
    local rec, max, dt = R.power[r], R.max[r], I.Dt(now)
    if R.swing[r] > 0 then
        dt = 0 -- a swing-paid resource moves only at swings
    end
    local gain, kept = 0, 0 -- kept: est's and lo's (tickKept)
    if now > I.clock then
        for g = 1, G.n do
            if G.slot[g] == r then
                local v = auraGain(g, I.clock, now)
                gain, kept = gain + v, kept + tickKept(g, I.clock, now, v)
            end
        end
    end
    local a, b, k, dl, dh = spans(r, I.clock, dt)
    gain, kept = gain + k, kept + k
    local est = clamp(R.est0[r] + R.regE[r] * a + R.spE[r] * b + kept, max)
    local lo = clamp(
        R.lo0[r] + R.over[r] + R.regL[r] * a + R.spL[r] * b + kept + dl - gridCut(r, now > I.clock and now or I.clock),
        max
    )
    -- (L2243) `top` without the short answer's lag: what "can it be paid" reads (the facade's slot 3)
    local top = clamp(R.hi0[r] + R.regH[r] * a + R.spH[r] * b + gain + dh, max)
    local hi = clamp(R.hi0[r] + R.topLag[r] + R.regH[r] * a + R.spH[r] * b + gain + dh, max) -- (L2243) the answer's lag
    local rest = R.rest[r]
    local drop = decayAhead(r, now, est > rest)
    if drop > 0 then -- a swing-paid slot too: its decay runs by time (I.OnAdvance)
        est = est > rest and (est - drop > rest and est - drop or rest) or est
        lo = lo > rest and (lo - drop > rest and lo - drop or rest) or lo
        hi = hi > rest and (hi - drop > rest and hi - drop or rest) or hi
        top = top > rest and (top - drop > rest and top - drop or rest) or top
    end
    if lo > est then
        lo = est
    end
    if hi < est then
        hi = est
    end
    if top < est then
        top = est
    end
    rec.est, rec.lo, rec.hi, rec.top = est, lo, hi, top
    rec.capped, rec.capB = R.capT[r] == I.clock, R.capB[r]
    local conf = 1 - (hi - lo) / max -- nonzero: max > 0 (the default 100, or a plain read above 0)
    if now - R.snapT[r] < I.SNAP_HOLD then
        conf = conf * 0.5
    end
    rec.conf = conf
    return rec
end

--- (stepped-decay design §3.3) The time of a power type's last stepped decay quantum, the anchor of the sim's
--- `__decay` entry (Engine/Schema/Spec/Regen.lua): 0 while its decay is inactive or continuous, or the type untracked. Allocates nothing.
function VS.DecayAnchor(powerType)
    local r = R.slotOf[powerType]
    local n = r and R.decayNext[r] or 0
    return n > 0 and n - R.decayIv[r] or 0
end

-- VS.Regen's modes: the client's pair, GetPowerRegenForPowerType's (not casting, casting), each without the window.
VS.CASTING, VS.NOT_CASTING = true, "not casting"

--- (spec §3.2) The believed regen per second of a power type. A swing-paid resource's is its calibrated step per
--- second of swinging. A continuous one's is the rate its regen entries up at `now` give (coefAt); with an `fsr`, the
--- casting rate while `mode` is VS.CASTING (the in-cast rate), the not-casting rate while it is VS.NOT_CASTING (the
--- client's first return), and with it nil the rate at `now`: the casting rate inside the five-second window.
--- Allocates nothing.
function VS.Regen(powerType, now, mode)
    local r = R.slotOf[powerType]
    if not r then
        return I.UNKNOWN
    end
    local rec = R.regen[r]
    if R.swing[r] > 0 then
        local per = I.SwingPerSecond(r)
        local s, sp = R.scale[r], R.spread[r]
        local fl, fh = stepFactors(r)
        rec.est, rec.lo, rec.hi = per * s, per * fl, per * fh
        rec.conf = s > 0 and 1 - sp / s or 0 -- nonzero: s > 0 checked
    else
        local fa, fb, k, dl, dh =
            coefAt(r, now, R.fsr[r] and (mode == VS.CASTING or mode == nil and now < R.fsrUntil[r]))
        local est = R.regE[r] * fa + R.spE[r] * fb + k
        rec.est, rec.lo, rec.hi = est, R.regL[r] * fa + R.spL[r] * fb + k + dl, R.regH[r] * fa + R.spH[r] * fb + k + dh
        local conf = est ~= 0 and 1 - (rec.hi - est) / abs(est) or 0 -- nonzero: est ~= 0 checked
        rec.conf = conf < 0 and 0 or conf
    end
    return rec
end

--- The end of the five-second window our own last spend of a power type opened (its spirit part pauses until then;
--- 0 before any spend), or nil for a type without an `fsr`. The sim's forecast applies the window itself (Engine/Sim
--- State.lua): the casting rate before this, the not-casting rate after. Allocates nothing.
function VS.FsrUntil(powerType)
    local r = R.slotOf[powerType]
    if r and R.fsr[r] then
        return R.fsrUntil[r]
    end
end

I.OnSnapshot(function(out, now)
    for r = 1, R.n do
        VS.Power(R.type[r], now)
        VS.Regen(R.type[r], now)
        out[#out + 1] = string.format(
            "resource %s type=%d max=%d swing=%d scale=%.2f auraRegen=%d decay=%g",
            tostring(R.token[r]),
            R.type[r],
            R.max[r],
            R.swing[r],
            R.scale[r],
            G.n,
            R.decay[r]
        )
    end
end)
