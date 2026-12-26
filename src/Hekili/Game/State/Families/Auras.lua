-- Game/State/Families/Auras.lua
-- The auras family (spec §6.3): per unit and tracked aura, the believed expiry, stacks, applied time and an invented
-- stable instance ID; plain walk reads (observed), our casts' handler writes (modelled, Families/Now.lua), expiry by time;
-- per-target memory by slot (TARGET_CAP; Sources/Target.lua keys a slot by GUID, under Map by stable ID); the
-- pending-swap serial I.curSwapN; the index order for AuraAt; AuraGen; Count.WithAura; a player aura's
-- stacks spent by hits on the player (its `consumedBy`, tank design §3).
-- Ported from Taco Dog Forever, src/TacoDogForever/Model/Belief/Auras.lua and Belief/Targets.lua (Applier TargetSwap
-- :147); the aura conf of src/TacoDogForever/Model/Belief.lua:709.

local _, ns = ...
local VS, I = ns.VirtualState, ns.VirtualStateInternal
local Obs, ReadOf = VS.Obs, I.ReadOf
local HUGE = math.huge
local CDM_OPEN = -ReadOf.AuraOpen -- the sample event of a Cooldown Manager open (no Obs kind is negative)

--- An aura Read's `a` packs the unit index and the aura index; its `c` packs ReadOf.Aura and the stacks.
I.AURA_UNIT = 4096 -- a = (unit - 1) * AURA_UNIT + aura (Hekili registers hundreds of auras)
I.AURA_STACK = 16 -- c = ReadOf.Aura + stacks * AURA_STACK
I.AURA_REFRESH = 0.5 -- a plain read of an `icd` aura expiring this much past the believed one is a re-application

local U = {
    n = 0,
    nAura = 0,
    token = {},
    index = {},
    id = {},
    obj = {},
    bySpell = {},
    byKey = {}, -- aura key -> index (VS.PresenceScope)
    exp0 = {},
    applied = {},
    stacks = {},
    inst = {},
    -- by unit and aura: the application serial (refactor Pr-6, "is this still the application I judged?"): new from
    -- I.nextSer at an open and at any write that moves the applied time (our cast's refresh), kept by a read of the up
    -- aura, a dose or the stack band, 0 down. Unlike `inst` (the client's instance ID) it moves on a refresh.
    ser = {},
    harm = {},
    seq = {},
    rec = {},
    ord = {},
    ordN = {},
    gen = {},
    mem = {},
    icd = {}, -- by aura: its RegisterAura `icd` (seconds), 0 none
    haste = {}, -- by aura: its RegisterAura `swingHaste` (the swing speed's multiplier while up), 0 none
    hasteOn = {}, -- by aura: its `swingHaste` gain was applied and its fall not yet (pairs every gain with one fall)
    firstWalk = {}, -- by unit: the time of its first clean walk (Sources/Auras.lua), 0 none yet
    sid = {}, -- by player aura: the spell ID the last player walk found it under (its rank: a `stats` by ID), 0 none;
    -- cleared only at a build, so it outlives the aura's fall
    openFold = {}, -- by unit and aura: the I.folds of its last Cooldown Manager open (I.CastAura), 0 none
    -- by unit and aura: its last fall (I.AuraAsOf): when, and the fallen application's applied time, expiry and stacks
    fellAt = {},
    fellFrom = {},
    fellExp = {},
    fellStacks = {},
}
I.auras = U
-- The believed delta since the drain last delivered it (see `set` below); I.auraDelta for Game/API/Facade.lua.
local D = { add = {}, upd = {}, rem = {}, nAdd = {}, nUpd = {}, nRem = {}, full = {} }
I.auraDelta = D
I.nextInst = 0
I.nextSer = 0

-- Per-target memory (spec §6.3): TARGET_CAP slots, each a copy of the target's arrays; slot 0 is "no target".
local memExp, memApplied, memStacks, memInst, memSer = {}, {}, {}, {}, {}
-- And by slot and aura: the fold of the Cooldown Manager open the saved record rested on, with no model since (0 none;
-- openOf below): the pinned read's early-light guard (I.AuraMemOf, L1789 M1).
local memOpen = {}
I.curSlot = 0
-- The serial of the swap folded last (Sources/Target.lua's I.targetSwapN, copied, never incremented: a swap the log
-- dropped before its fold must not leave the target waiting for ever). Unequal: a swap waits to fold.
I.curSwapN = 0
I.curSwapT = -1 -- and that swap's time (Families/Now.lua: a cast whose staged write folds after it was on the old target)

-- (lane aura-stacks, L2023) The library's stack band on a player aura (Sources/Bands.lua): Obs.Band on channel
-- I.STACK_BAND - j (<= -2: the health and power families ignore it), whole bounds lo..hi. By player aura j: the live
-- band's bounds (stackHi[j] < 0: none), the t of our own last write, and the count before our own last spend and its t
-- (the hold, owner L1673).
I.STACK_BAND = -1
local stackLo, stackHi, modelT, paidSt, paidT = {}, {}, {}, {}, {}

-- The player auras with a `consumedBy` (a set of I.HitKind names): their indices, and each one's kinds by I.HitKind;
-- by aura index, each aura's `consumeIcd` (seconds, 0 none) and its last spend's time (I.ConsumeWindow).
local CONS, consKinds, consIcd, consLast = { n = 0 }, {}, {}, {}

I.OnBuild(function(def, now)
    for k in pairs(U.bySpell) do
        U.bySpell[k] = nil
    end
    for k in pairs(U.index) do
        U.index[k] = nil
    end
    for k in pairs(U.byKey) do
        U.byKey[k] = nil
    end
    local auras, units = def.auras, def.units
    U.nAura, U.n = #auras, #units
    for j = 1, U.nAura do
        local ids = def.auraIds[j]
        U.id[j], U.obj[j] = ids[1], auras[j]
        local icd = rawget(auras[j], "icd")
        U.icd[j] = type(icd) == "number" and icd > 0 and icd or 0
        local haste = rawget(auras[j], "swingHaste")
        U.haste[j] = type(haste) == "number" and haste > 0 and haste or 0
        U.hasteOn[j] = false
        U.sid[j] = 0
        if auras[j].key ~= nil then
            U.byKey[auras[j].key] = j
        end
        for k = 1, #ids do
            U.bySpell[ids[k]] = j
        end
    end
    for u = 1, U.n do
        U.token[u], U.index[units[u]] = units[u], u
        local e, ap, st, ins, hm, sq, rc = {}, {}, {}, {}, {}, {}, {}
        local ord, fa, ff, fe, fs, sr = {}, {}, {}, {}, {}, {}
        for j = 1, U.nAura do
            e[j], ap[j], st[j], ins[j], hm[j], sq[j], sr[j] = 0, 0, 0, 0, u ~= 1, 0, 0
            rc[j] = I.NewBelief("aura " .. units[u] .. " " .. tostring(auras[j].key or U.id[j]))
            ord[j], fa[j], ff[j], fe[j], fs[j] = 0, 0, 0, 0, 0
        end
        U.fellAt[u], U.fellFrom[u], U.fellExp[u], U.fellStacks[u] = fa, ff, fe, fs
        U.exp0[u], U.applied[u], U.stacks[u], U.inst[u], U.harm[u], U.seq[u], U.rec[u] = e, ap, st, ins, hm, sq, rc
        U.ser[u] = sr
        U.ord[u], U.ordN[u], U.gen[u] = ord, 0, 0
        U.firstWalk[u] = 0
        local of = {}
        for j = 1, U.nAura do
            of[j] = 0
        end
        U.openFold[u] = of
        local add, upd, rem = {}, {}, {}
        for j = 1, U.nAura do
            add[j], upd[j], rem[j] = 0, 0, 0
        end
        D.add[u], D.upd[u], D.rem[u] = add, upd, rem
        D.nAdd[u], D.nUpd[u], D.nRem[u], D.full[u] = 0, 0, 0, false
    end
    for s = 1, I.TARGET_CAP do
        local e, ap, st, ins, sr, op = {}, {}, {}, {}, {}, {}
        for j = 1, U.nAura do
            e[j], ap[j], st[j], ins[j], sr[j], op[j] = 0, 0, 0, 0, 0, 0
        end
        memExp[s], memApplied[s], memStacks[s], memInst[s], memSer[s], memOpen[s] = e, ap, st, ins, sr, op
    end
    for j = 1, U.nAura do
        stackLo[j], stackHi[j], modelT[j], paidSt[j], paidT[j] = 0, -1, -HUGE, HUGE, -HUGE
        local icd = rawget(auras[j], "consumeIcd")
        consIcd[j], consLast[j] = type(icd) == "number" and icd > 0 and icd or 0, -HUGE
    end
    I.curSlot = 0 -- the build cleared the log (Sources/Target.lua's hook resets I.curSwapN and logs its own swap)
    CONS.n = 0
    for j = 1, U.nAura do
        local by = rawget(auras[j], "consumedBy")
        if type(by) == "table" then
            CONS.n = CONS.n + 1
            CONS[CONS.n] = j
            local kinds = {}
            for name in pairs(by) do
                local kind = I.HitKind[name]
                if kind then
                    kinds[kind] = true
                end
            end
            consKinds[CONS.n] = kinds
        end
    end
    I.TRACKED.aura = U.id
    I.TRACKED.unit = U.token
end)

-- Re-sorts unit u's index order (applied ascending, then walk order) and bumps its AuraGen. Allocates nothing.
local function changed(u)
    local ord, e, ap, sq = U.ord[u], U.exp0[u], U.applied[u], U.seq[u]
    local n = 0
    for j = 1, U.nAura do
        if e[j] > 0 then
            n = n + 1
            local k = n
            while k > 1 do
                local p = ord[k - 1]
                if ap[p] < ap[j] or ap[p] == ap[j] and sq[p] <= sq[j] then
                    break
                end
                ord[k] = p
                k = k - 1
            end
            ord[k] = j
        end
    end
    U.ordN[u] = n
    U.gen[u] = U.gen[u] + 1
end

-- The believed delta of each unit's set since the drain last delivered it (event-facade spec §2.2, decision 2 phase
-- C; Game/API/Facade.lua delivers it as UNIT_AURA's addedAuras / updatedAuraInstanceIDs / removedAuraInstanceIDs):
-- per unit, the added auras' indices, the updated and removed instance IDs, each list nAura long, and `full` when a
-- whole-set change (a target swap) or an overflow makes a full update the right shape. Preallocated at OnBuild (D).
local function push(list, n, u, v)
    local k = n[u] + 1
    if k > U.nAura then
        D.full[u] = true
    else
        list[u][k], n[u] = v, k
    end
end

-- Player aura j's stacks n inside its live stack band at t (lane aura-stacks): [lo, hi], unless the walk is plain (exact
-- and newer), the band shows none (hi < 1: presence is the router's), the aura is switched off for the Cooldown Manager,
-- or the hold (owner L1673, as Resources' holdsBack) applies while the band's delay (I.bandShows) after our write runs:
-- the band was stamped at or before our own last write, or (a firing can trail its push) its low end still shows the
-- count before our own last spend. No floor of 1 is needed: every observed write of an up record carries at least 1
-- (the Read handler), and a modelled write is never clamped. Allocates nothing.
local function banded(j, n, t)
    local hi, ch, mt = stackHi[j], I.STACK_BAND - j, modelT[j]
    local shows = I.bandShows[ch]
    if
        hi < 1
        or I.playerWalkPlain
        or U.obj[j].cdm == false
        or I.bandT[ch] <= mt and t - mt < shows
        or stackLo[j] >= paidSt[j] and t - paidT[j] < shows
    then
        return n
    end
    local lo = stackLo[j]
    return n < lo and lo or n > hi and hi or n
end

-- Writes one aura state on unit u (expiry 0: down). A newly up aura gets a fresh instance ID and walk order, and an
-- application serial (U.ser), as does a write that moves its applied time. A player aura's observed stacks land inside
-- its stack band (banded); our own write starts its hold.
local function set(u, j, expires, applied, stacks, t, origin, event, harmful)
    if u == 1 and origin == "modelled" then
        modelT[j] = t
        if stacks < U.stacks[1][j] then -- our spend: the count before it, for the hold's second clause
            paidSt[j], paidT[j] = U.stacks[1][j], t
        end
    elseif u == 1 and expires > 0 then
        stacks = banded(j, stacks, t)
    end
    local e = U.exp0[u]
    local was, wasStacks = e[j], U.stacks[u][j]
    local inst0 = U.inst[u][j]
    if expires > 0 and was == 0 then
        I.nextInst = I.nextInst + 1
        U.inst[u][j] = I.nextInst
        U.seq[u][j] = I.nextInst
        push(D.add, D.nAdd, u, j)
    end
    if expires <= 0 then
        if was > 0 then
            push(D.rem, D.nRem, u, inst0)
            U.fellAt[u][j], U.fellFrom[u][j] = was < t and was or t, U.applied[u][j] -- a fall by time: when it ran out
            U.fellExp[u][j], U.fellStacks[u][j] = was, wasStacks
        end
        U.inst[u][j] = 0
        expires, applied, stacks = 0, 0, 0
        U.ser[u][j] = 0
    elseif was > 0 and (was ~= expires or wasStacks ~= stacks) then
        push(D.upd, D.nUpd, u, inst0)
    end
    if expires > 0 and (was == 0 or applied ~= U.applied[u][j]) then
        I.nextSer = I.nextSer + 1
        U.ser[u][j] = I.nextSer
    end
    e[j], U.applied[u][j], U.stacks[u][j] = expires, applied, stacks
    local f = u == 1 and U.haste[j] or 0
    if f > 0 and (expires > 0) ~= U.hasteOn[j] then -- a `swingHaste` aura's gain or fall (aura audit C5)
        U.hasteOn[j] = expires > 0 -- an expired record recast before the sweep stays one application
        local at = (expires <= 0 and was < t) and was or t -- a fall by time: when it ran out
        if I.inCombat and at >= I.combatT then -- out of combat the client's plain speed reads say it
            I.SwingHaste(expires > 0 and f or 1 / f, at) -- nonzero: f > 0
        end
    end
    if harmful ~= nil then
        U.harm[u][j] = harmful
    end
    local rec = U.rec[u][j]
    rec.est, rec.lo, rec.hi = expires, expires, expires
    I.Sample(rec, origin, expires, t, event)
    local a = u == 1 and expires ~= was and I.cdAfter[j]
    if a then -- cooldown on event: held to the aura's end, then from its fall (Casts.lua)
        I.CooldownFrom(a, expires > 0 and expires or (was < t and was or t), t, event)
    end
    if was ~= expires or wasStacks ~= stacks then
        changed(u)
    end
end

I.On(Obs.Read, function(o, t)
    local c = o.c
    local kind = c % I.AURA_STACK
    if kind ~= ReadOf.Aura and kind ~= ReadOf.AuraOpen and kind ~= ReadOf.AuraHeld and kind ~= ReadOf.AuraVerdict then
        return
    end
    local u = (o.a - o.a % I.AURA_UNIT) / I.AURA_UNIT + 1 -- nonzero: AURA_UNIT is a constant
    local j = o.a % I.AURA_UNIT
    if kind == ReadOf.AuraVerdict then
        -- the verdict's close names the application it judged (o.b: its applied time). Our recast's write, folded
        -- first in this drain (the polls stage after the cast's event was logged), is another application and stands
        -- (Fable 5.2 review M1; F3's pattern). Only a close that happened is counted (Sources/Auras.lua).
        if U.exp0[u][j] > 0 and U.applied[u][j] == o.b then
            local judged = U.ser[u][j] -- the closed application, for whose it was (Sources/Auras.lua)
            set(u, j, 0, 0, 0, t, "observed", Obs.Read)
            I.AuraVerdictClosed(o.a, o.t, o.b, judged)
        end
        return
    end
    local stacks = (c - kind) / I.AURA_STACK -- nonzero: AURA_STACK is a constant
    -- a Cooldown Manager write is sampled with no read event (I.AuraModel's "the read wins" is for a client expiry
    -- only); an open with its own mark, for I.CastAura
    local event = kind == ReadOf.Aura and Obs.Read or kind == ReadOf.AuraOpen and CDM_OPEN or 0
    if o.b == 0 then
        set(u, j, 0, 0, 0, t, "observed", event)
    elseif kind == ReadOf.AuraOpen and (U.exp0[u][j] > o.t or I.AuraLateMember(u, j, o.t)) then
        -- a CDM UP staged while the record was down; our cast's write, folded first in this drain, stands (F3), also
        -- a write of another member of its family inside its late window (Sources/Auras.lua)
        return
    else
        local expires = o.b < 0 and HUGE or o.t + o.b
        local was, icd = U.exp0[u][j], U.icd[j]
        local applied
        if was > 0 and not (icd > 0 and expires > was + I.AURA_REFRESH) then
            -- up: the same application. Only a proc aura with an ICD takes a later expiry as a re-application (its ICD
            -- restarts, State.lua icd_remains); any other keeps its applied time, which times its tick phase (Resources.lua's
            -- periodic gains and mult overlap, State.lua's ticks), and a refresh keeps the phase.
            applied = U.applied[u][j]
        elseif was == 0 and icd > 0 and not (U.firstWalk[u] > 0 and U.firstWalk[u] < o.t) then
            -- first seen up in the unit's first clean walk (a reload, a login): the gain is unknown, so its ICD reads
            -- ready (an unknown ICD never blocks): applied is put one ICD back, a sentinel only `icd` auras get
            applied = o.t - icd
        else
            applied = o.t
        end
        set(u, j, expires, applied, stacks > 0 and stacks or 1, t, "observed", event)
        if u <= 2 then
            I.AuraClaimFolded(o.a, o.t, applied, kind == ReadOf.AuraOpen and o.b or nil) -- whose application, now written
        end
        if kind == ReadOf.AuraOpen then
            U.openFold[u][j] = I.folds
        end
    end
end)

I.auraReadsWon = 0

-- (lane aura-stacks) A player aura's stack band (Sources/Bands.lua, every drain while live; b > c: unknown, the band
-- gone): its bounds kept; an up record's stacks moved into it with no expiry sample (a stacks-only update, delivered
-- as the client's updated aura). Never opens or closes a record. Allocates nothing.
I.On(Obs.Band, function(o, t)
    local j = I.STACK_BAND - o.a
    if j < 1 or j > U.nAura then
        return
    elseif o.b > o.c then
        stackHi[j] = -1
        return
    end
    stackLo[j], stackHi[j] = o.b, o.c
    local st = U.stacks[1]
    if U.exp0[1][j] > t then
        local n = banded(j, st[j], t)
        if n ~= st[j] then
            st[j] = n
            push(D.upd, D.nUpd, 1, U.inst[1][j])
            changed(1)
        end
    end
end)

--- Whether aura j on unit index u is believed up at t by its current record: applied at or before t and expiring after
--- it (VS.Aura tests the expiry alone, which equals this only at the clock; I.AuraAsOf also reads one fall deep).
--- Allocates nothing.
function I.AuraUpAt(u, j, t)
    return U.applied[u][j] <= t and U.exp0[u][j] > t
end

-- The early-light guard (refactor Pr-6, the guarded read): a record a Cooldown Manager light opened in this drain's fold
-- or the one just before, with no model since, is our cast's own application seen early (the light polled a drain
-- before the cast's event was logged), so our cast's handler reads it down: its `stack + 1` or addStack does not count
-- it twice. Drains, not seconds (review S3). openOf(u, j): the fold of the open record (u, j)'s state rests on, with
-- no model since (0 none); ownLight(f): that fold is within CDM_LEAD of this one. Allocate nothing.
local CDM_LEAD = I.Lat.lag("cdm.lead") -- drains
local function openOf(u, j)
    local last = U.rec[u][j].last
    local o = last.observed
    return o.event == CDM_OPEN and o.t >= last.modelled.t and U.openFold[u][j] or 0
end
local function ownLight(f)
    return f > 0 and f > I.folds - CDM_LEAD
end

--- VS.Aura for our cast's own handler at t (Families/Now.lua's reads), behind the early-light guard (above). A
--- projectile's landing (`now_impact`, its cast at I.landCastT) reads down the light of its own flight, however many
--- drains ago: the real landing came before the estimate. Allocates nothing.
--- shortcut: a spend between that light and the estimate closes the record, and the landing adds its stack again; upgrade
--- with the light landing the cast if a trace shows it.
function I.CastAura(unit, spellID, t)
    local u, j = U.index[unit], U.bySpell[spellID]
    local f = u and j and U.exp0[u][j] > t and openOf(u, j) or 0
    if ownLight(f) or f > 0 and U.rec[u][j].last.observed.t >= I.landCastT then
        return nil
    end
    return VS.Aura(unit, spellID, t)
end

--- I.CastAura as of a past t (a reaction folded after its outcome: Families/Now.lua): an application later than t
--- reads down, and the last one fallen after t reads up as it was. Expiry (nil: down), stacks, applied. Allocates
--- nothing.
--- shortcut: one fall deep, and a refresh after t (a later applied time) reads down; upgrade with a per-aura history
--- if a reaction shows either.
function I.AuraAsOf(unit, spellID, t)
    local rec, stacks, applied = I.CastAura(unit, spellID, t)
    if rec and applied <= t then
        return rec.est, stacks, applied
    end
    local u, j = U.index[unit], U.bySpell[spellID]
    if u and j and U.fellFrom[u][j] <= t and U.fellAt[u][j] > t then
        return U.fellExp[u][j], U.fellStacks[u][j], U.fellFrom[u][j]
    end
    return nil
end

--- Our own cast changed aura j on unit u (spec §5.3): a `modelled` expiry with its stacks and applied time. A plain
--- read that saw the aura up in the cast's frame or later already includes the cast (its stack, say): the read wins
--- and the modelled change is dropped (counted), so the cast is not applied twice. `closes` (a charge spend taking the
--- last stack, Families/Modifiers.lua): an up-read before the cast, even in its frame, cannot include a close, so only
--- a read at the cast's time or later wins (one at its time: a proc the cast itself raised) (L576).
function I.AuraModel(u, j, applied, expires, stacks, t, event, harmful, closes)
    local seen = U.rec[u][j].last.observed
    local from = closes and t or t - I.SAME_FRAME
    if seen.event == Obs.Read and seen.v > 0 and seen.t >= from then
        I.auraReadsWon = I.auraReadsWon + 1
        return
    end
    set(u, j, expires, applied, stacks > 0 and stacks or 1, t, "modelled", event, harmful)
end

--- (SHA-120 r6) Opens player aura j's spend window at t when its last one (`consumeIcd` from its last spend, by a
--- `consumedBy` hit or the `now` verb `consume`: one timer, as wowsims's one ICD for a shield's two triggers) has run out:
--- true, and t is its last spend; false inside it. (r7, re-review I2) The second answer: the window may be open, `slack`
--- s early (a spend stamped at a row that trails its hit); it stamps nothing. Allocates nothing.
function I.ConsumeWindow(j, t, slack)
    local since = t - consLast[j]
    if since < consIcd[j] then
        return false, since >= consIcd[j] - slack
    end
    consLast[j] = t
    return true, true
end

-- A hit of a listed kind spends one stack of each `consumedBy` player aura believed up (a modelled sample at the hit),
-- and takes it down at 0; an aura with `consumeIcd` spends at most one a window from its last spend (wowsims's ICD
-- timer: a recast keeps it running). The floor (decision 114): a generic input by aura, default 0; while floor[j] is 1 the last
-- stack is kept (its writer says the aura is seen up: the hit count is not what closes it). Through I.AuraModel's
-- read-wins guard (L2361): a plain walk in the hit's frame reaches the log before the staged hit and already shows the
-- spend, so the hit spends no second stack (the window still starts: the game spent). Allocates nothing.
local floor = I.auraFloor or {}
I.auraFloor = floor
I.On(Obs.PlayerHit, function(o, t)
    for k = 1, CONS.n do
        local j = CONS[k]
        if consKinds[k][o.a] and U.exp0[1][j] > t and t - consLast[j] >= consIcd[j] then -- unit 1: "player"
            consLast[j] = t
            local n = U.stacks[1][j] - 1
            if n > 0 then
                I.AuraModel(1, j, U.applied[1][j], U.exp0[1][j], n, t, Obs.PlayerHit, false)
            elseif floor[j] ~= 1 then
                I.AuraModel(1, j, 0, 0, 0, t, Obs.PlayerHit, false, true)
            end
        end
    end
end)

-- Per-target memory: the target's arrays into slot s, and back.
local function save(s)
    if s == 0 or U.n < 2 then
        return
    end
    local e, ap, st, ins, sr = U.exp0[2], U.applied[2], U.stacks[2], U.inst[2], U.ser[2]
    for j = 1, U.nAura do
        memExp[s][j], memApplied[s][j], memStacks[s][j], memInst[s][j] = e[j], ap[j], st[j], ins[j]
        memSer[s][j], memOpen[s][j] = sr[j], openOf(2, j)
    end
end

local function load(s)
    if U.n < 2 then
        return
    end
    local e, ap, st, ins, sr = U.exp0[2], U.applied[2], U.stacks[2], U.inst[2], U.ser[2]
    for j = 1, U.nAura do
        if s == 0 then
            e[j], ap[j], st[j], ins[j], sr[j] = 0, 0, 0, 0, 0
        else
            e[j], ap[j], st[j], ins[j] = memExp[s][j], memApplied[s][j], memStacks[s][j], memInst[s][j]
            sr[j] = memSer[s][j]
        end
        local rec = U.rec[2][j]
        rec.est, rec.lo, rec.hi = e[j], e[j], e[j]
        local seen = rec.last.observed -- the old target's read: it must not stop or outrank a cast on this one
        seen.t, seen.event = 0, 0
    end
    D.full[2] = true -- the whole set changed: a full update, not a delta
    changed(2)
end

--- Our cast's aura j in memory slot s, the mob it was SENT at, not the target now (L1734; Families/Now.lua): expiry
--- `expires` (0: down), applied, stacks. The target's set is unchanged: no delta. Allocates nothing.
function I.AuraMem(s, j, applied, expires, stacks)
    memOpen[s][j] = 0 -- a model since: the light is no longer the cast's own seen early
    if expires <= 0 then
        memExp[s][j], memApplied[s][j], memStacks[s][j], memInst[s][j], memSer[s][j] = 0, 0, 0, 0, 0
        return
    end
    if memExp[s][j] <= applied then -- down (or run out unswept): a new application
        I.nextInst = I.nextInst + 1
        memInst[s][j] = I.nextInst
    end
    if memExp[s][j] == 0 or memApplied[s][j] ~= applied then -- set()'s rule for the serial
        I.nextSer = I.nextSer + 1
        memSer[s][j] = I.nextSer
    end
    memExp[s][j], memApplied[s][j], memStacks[s][j] = expires, applied, stacks
end

--- Read-only: the aura with spellID in memory slot s at t, as VS.Aura's answers: expiry (nil: down or unknown), stacks,
--- applied. Our cast pinned to that mob reads it (Families/Now.lua), behind I.CastAura's early-light guard (L1789 M1:
--- a light saved with the mob in this drain or the last, no model since, reads down). Allocates nothing.
function I.AuraMemOf(s, spellID, t)
    local j = U.bySpell[spellID]
    if not j or not memExp[s] or memExp[s][j] <= t or ownLight(memOpen[s][j]) then
        return nil
    end
    return memExp[s][j], memStacks[s][j], memApplied[s][j]
end

-- TargetSwap: a is the new target's memory slot (0: none). TargetGone: forget slot a.
I.On(Obs.TargetSwap, function(o)
    save(I.curSlot)
    I.curSlot, I.curSwapN, I.curSwapT = o.a, I.targetSwapN, o.t
    load(o.a)
end)

I.On(Obs.TargetGone, function(o)
    local s = o.a
    if s > 0 then
        for j = 1, U.nAura do -- all of them (review m2): a reused slot's load must bring no old mob's stacks
            memExp[s][j], memApplied[s][j], memStacks[s][j], memInst[s][j], memSer[s][j] = 0, 0, 0, 0, 0
            memOpen[s][j] = 0
        end
        if s == I.curSlot then
            load(0)
        end
    end
end)

-- Expiry by time: an aura whose expiry passed is down (an AuraGen bump lets Hekili rescan).
I.OnSettle(function(now)
    for u = 1, U.n do
        local e = U.exp0[u]
        for j = 1, U.nAura do
            if e[j] > 0 and e[j] <= now then
                set(u, j, 0, 0, 0, now, "modelled", 0)
            end
        end
    end
end)

local function proj(u, j, now)
    local rec = U.rec[u][j]
    local e = U.exp0[u][j]
    rec.est, rec.lo, rec.hi = e, e, e
    I.AgeConf(rec, now)
    return rec
end

--- (spec §3.2) Belief expiry, then stacks, applied, instanceID; nil when not believed up.
function VS.Aura(unit, spellID, now)
    local u, j = U.index[unit], U.bySpell[spellID]
    if not u or not j or U.exp0[u][j] <= now then
        return nil
    end
    return proj(u, j, now), U.stacks[u][j], U.applied[u][j], U.inst[u][j]
end

-- The i-th remembered debuff of memory slot s (by aura index), as VS.AuraAt answers; one shared expiry record, its est,
-- lo and hi only. Allocates nothing.
local memRec = { est = 0, lo = 0, hi = 0 }
local function memAt(s, i, now)
    local e, hm = memExp[s], U.harm[2]
    local k = 0
    for j = 1, U.nAura do
        if e[j] > now and hm[j] then
            k = k + 1
            if k == i then
                memRec.est, memRec.lo, memRec.hi = e[j], e[j], e[j]
                return U.id[j], memRec, memStacks[s][j], memApplied[s][j], memInst[s][j]
            end
        end
    end
    return nil
end

--- (spec §3.2) The i-th believed aura on `unit` matching "HELPFUL"/"HARMFUL" (applied time ascending, then walk
--- order; only auras with est > now): spellID, Belief expiry, stacks, applied, instanceID; nil past the last.
--- (TIF-B) A nameplate token answers "HARMFUL" from its mob's memory slot; the target's own plate as the target (so
--- does the last target's until the swap folds: its record is still the target's); nil: none remembered.
function VS.AuraAt(unit, filter, i, now)
    local u = U.index[unit]
    if not u then
        local s = filter == "HARMFUL" and U.n >= 2 and I.PlateSlot(unit) or 0
        if s == 0 then
            return nil
        elseif s ~= I.curSlot and s ~= I.targetSlot then
            return memAt(s, i, now)
        end
        u = 2
    end
    local harmful = filter == "HARMFUL"
    local ord, e, hm = U.ord[u], U.exp0[u], U.harm[u]
    local k = 0
    for n = 1, U.ordN[u] do
        local j = ord[n]
        if e[j] > now and hm[j] == harmful then
            k = k + 1
            if k == i then
                return U.id[j], proj(u, j, now), U.stacks[u][j], U.applied[u][j], U.inst[u][j]
            end
        end
    end
    return nil
end

--- (spec §3.2) spellID, Belief expiry, stacks, applied for a believed aura by its instance ID; nil when gone.
function VS.AuraByInstance(unit, instanceID, now)
    local u = U.index[unit]
    if not u or not instanceID or instanceID <= 0 then
        return nil
    end
    local ins, e = U.inst[u], U.exp0[u]
    for j = 1, U.nAura do
        if ins[j] == instanceID and e[j] > now then
            return U.id[j], proj(u, j, now), U.stacks[u][j], U.applied[u][j]
        end
    end
    return nil
end

--- (spec §3.1) Bumped whenever the unit's believed aura set changes.
function VS.AuraGen(unit)
    local u = U.index[unit]
    return u and U.gen[u] or 0
end

--- (spec §3.3) Tracked units (the target and remembered target slots) on which the aura is believed up.
function VS.Count.WithAura(spellID, now)
    local j = U.bySpell[spellID]
    if not j or U.n < 2 then
        return 0
    end
    local n = U.exp0[2][j] > now and 1 or 0
    for s = 1, I.TARGET_CAP do
        if s ~= I.curSlot and memExp[s][j] > now then
            n = n + 1
        end
    end
    return n
end

I.OnSnapshot(function(out, now)
    out[#out + 1] = string.format("aura reads won=%d", I.auraReadsWon)
    for u = 1, U.n do
        out[#out + 1] = string.format("auras %s gen=%d up=%d", U.token[u], U.gen[u], U.ordN[u])
        for j = 1, U.nAura do
            proj(u, j, now)
        end
    end
end)
