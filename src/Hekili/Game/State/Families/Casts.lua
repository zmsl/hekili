-- Game/State/Families/Casts.lua
-- The casts family (spec §6.2): the tracked abilities, our casts and channels in progress, cooldown ready times
-- snapped to the game's plain ready flags (the constrain step), charges, the GCD from its flag edges with
-- bit-identical start and duration (spec §7.5), its length by GCD kind and the ability that opened it, the
-- on-next-swing queue, and the Cooldown/Charges/Gcd accessors.
-- Ported from Taco Dog Forever, src/TacoDogForever/Model/Belief/Casts.lua (step :34-78, Applier Cooldown :385,
-- Queued :391) and src/TacoDogForever/Model/Belief.lua (constrain :652-684).

local _, ns = ...
local VS, I = ns.VirtualState, ns.VirtualStateInternal
local Obs = VS.Obs
local floor, abs, max = math.floor, math.abs, math.max

-- By ability index a. `obj` is the spec's ability table (Hekili's `class.abilities[key]`): VirtualState reads its
-- `spend`, `spendType`, `cooldown`, `charges`, `recharge`, `gcd`, `gcdTime`, `cast`, `onNextSwing` and `rangedSwing`
-- (the ranged auto attack: its success is the ranged hand's shot, Families/Swing.lua) fields.
local A = {
    n = 0,
    key = {},
    id = {},
    ids = {},
    obj = {},
    slot = {},
    qid = {},
    readCost = {},
    multiCost = {},
    ready0 = {},
    cdLen = {},
    castT = {},
    unseen = {}, -- the ready time (a charged spell's: its next charge) a not-ready first read since the build set (L2196)
    flag = {},
    charges0 = {},
    next0 = {},
    queued = {},
    castStartT = {},
    cd = {},
    ch = {},
    chNext = {},
    gcdKind = {}, -- 0 off the GCD, 1 spell (1.5 s / haste), 2 totem (Hekili's fixed 1.0 s)
    gcdFn = {}, -- a declared `gcd` function (its kind by state, kindAt), else false
    -- the query ID's range in yards (C_Spell.GetSpellInfo's maxRange, Sources/Spellbook.lua; 5 for a hostile spell's
    -- 0); 0: no range check (self-cast, or on-next-swing: the client answers those in range at any distance)
    rMax = {},
    waitsFor = {}, -- the aura index its cooldown waits for (`cooldownAfter`, Families/Now.lua), 0 none
}
I.ab = A
I.cdAfter = {} -- by aura index: the ability whose cooldown waits for it (Families/Now.lua builds it)
A.bySpell = {}
A.idPos = {} -- by spell ID: its place among its ability's IDs (A.ids), the rank a cast of it was (Obs.CastSuccess `c`)
A.byItem = {} -- by item ID: the ability whose `item` (a number) or `items` names it (VS.ItemCooldown)
A.rankId = {} -- by spell ID: true for a rank variant's own ID (def.rankIds, L2234): its casts below the known top rank get no CDM verdict

-- Unknown, not ready, ready (the plain isActive flag as last reported).
local UNKNOWN, NOT, YES, HELD = -1, 0, 1, 2 -- HELD: the client's isEnabled false (cooldown on event)
-- Scoped state (refactor Pr-10): per ability, reset at a build (the charge records stay: built per ability).
for _, f in ipairs({
    { "readCost", 0 },
    { "multiCost", false },
    { "ready0", 0 },
    { "cdLen", 0 },
    { "castT", 0 },
    { "unseen", 0 },
    { "flag", UNKNOWN },
    { "next0", 0 },
    { "queued", false },
    { "castStartT", 0 },
    { "rMax", 0 },
}) do
    I.Scope(A[f[1]], f[2], "casts.build")
end
-- The plausible lengths a falling edge may teach, by kind: spell [1.0, 1.51), totem [0.9, 1.01). Haste only shortens a
-- GCD and the totem kind's is 1.0; a longer fall is one seen late (the flag is read only on the next
-- SPELL_UPDATE_COOLDOWN, any spell's: in game 1.85 was learned).
-- shortcut: a fall seen late by under 0.01 s still teaches, and a hasted spell GCD can learn up to 1.5; upgrade by
-- learning only below the haste default if a hasted class shows it.
local GCD_MIN, GCD_MAX = { 1.0, 0.9 }, { 1.51, 1.01 }
-- A spell-kind GCD's floor (wowsims GCDMin): the simulation's GCD_FLOOR (Engine/Sim/State.lua) holds the same value,
-- pinned by tests/Forever/gcd_rule_spec.lua.
local GCD_FLOOR = 1.0
-- An own cast within this of the GCD's rising edge, before or after it, opened it (UNMEASURED until checkpoint G3).
local GCD_EDGE = I.Lat.lag("gcd.edge")

-- The cast or channel in progress (0: none), and the GCD fixed at its rising edge: its opener (ability index, 0
-- none), the opener kind a GCD without one takes (the last opener's), whether GcdInfo has answered it, and the
-- learned length by kind ({ spell, totem }, 0 unlearned).
I.castAb, I.castEnd, I.channel = 0, 0, false
I.gcdStart, I.gcdDur, I.gcdLearned = 0, 0, { 0, 0 }
I.gcdOwner, I.gcdKindLast, I.gcdRead = 0, 1, false
local lastGcdA, lastGcdT = 0, 0 -- the last own on-GCD CastSuccess no GCD has taken yet
local gcdEdge = 0 -- the rising edge's own time (gcdStart is it quantised, up to 2^-11 s later)
I.queuedStrike = false
I.lastCastT = 0
local gcd

-- 2^-10 s: a start and a duration on this grid survive (start + duration) - duration exactly (spec §7.5).
local Q = 1024
local function quantise(x)
    return floor(x * Q + 0.5) / Q
end
I.Quantise = quantise

-- By pack function: true once it raised in the belief's context (the error counted once in I.nowErrors; it answers nil
-- from then on); weak keys, cleared at each build (a rebuilt spec's functions are new).
local failed = setmetatable({}, { __mode = "k" })
I.OnBuild(function()
    for f in pairs(failed) do
        failed[f] = nil
    end
end)

--- A pack function (a record's `cooldown`, `spend`, `gcdTime`, `usable`, an aura's `duration`, a resource's `max`,
--- ... Engine/Schema/Tracked.lua) evaluated in the belief's `now` context at `t`: its `buff`, `talent`, `totem`,
--- `settings`, ... are the belief's, so a cost that reads an aura's stacks is the cast's own, not the simulation's last
--- reset's. Returns its value and true; nil and false when it raised (counted once). `retry`: a rare read (the build's,
--- a combat edge's) runs it even after a raise, so a transient at login does not disable it until the next build; it
--- clears on an answer. Allocates nothing once it has raised.
function I.Eval(f, t, retry)
    local raised = failed[f]
    if raised and not retry then
        return nil, false
    end
    local env = getfenv(f)
    setfenv(f, I.nowCtx)
    local n, why = I.nowErrors, I.nowError
    local ok, v = I.Guard(f, t)
    setfenv(f, env)
    if not ok then
        if raised then -- a retry's raise is the fault counted at its first
            I.nowErrors, I.nowError = n, why
        end
        failed[f] = true
        return nil, false
    end
    if raised then
        failed[f] = nil
    end
    return v, true
end

-- Ability a's declared `gcdTime` at t: a number, or a function's answer in the belief's context (its static when it
-- raised); nil when none. Allocates nothing.
local function gcdTime(a, t)
    local g = A.obj[a].gcdTime
    if type(g) == "function" then
        local ok
        g, ok = I.Eval(g, t)
        if not ok then -- a raise only: a working function's nil is its answer
            local obj = A.obj[a]
            g = obj.static and obj.static.gcdTime
        end
    end
    return g
end

-- The GCD modifiers (aura audit C12; Engine/Schema/Races.lua RegisterGcdMod, def.gcdMods): by modifier k, its player
-- aura index, its multiplier (1 + pct) and its scope (false: every ability; else a set of ability indexes), built at
-- the build.
local GM = { n = 0, aura = {}, mult = {}, scope = {} }

-- The product of the multipliers of the GCD modifiers in ability a's scope whose aura is believed up at t (1: none).
-- Allocates nothing.
local function gcdMult(a, t)
    local f = 1
    for k = 1, GM.n do
        local j, sc = GM.aura[k], GM.scope[k]
        if (not sc or sc[a]) and I.AuraUpAt(1, j, t) then -- unit 1: "player"
            f = f * GM.mult[k]
        end
    end
    return f
end

-- Ability a's GCD kind at t: a declared `gcd` function's answer in the belief's context ("totem" 2, anything else or a
-- raise the spell kind 1; never off), else its fixed kind. Allocates nothing.
local function kindAt(a, t)
    local f = A.gcdFn[a]
    if not f then
        return A.gcdKind[a]
    end
    return I.Eval(f, t) == "totem" and 2 or 1
end

--- The length of a GCD that ability a (0: none known, the last opener's kind) opens at t: its declared `gcdTime`,
--- else its kind's learned length, else 1.0 for the totem kind and max(1.0, 1.5 / spell haste) for the spell kind; a
--- spell-kind one then x the GCD modifiers up in its scope (aura audit C12), floored at 1.0 (wowsims: the multiplier
--- before the haste and the floor; the learned length already holds the haste). The modifiers' auras are judged at
--- `t0` (default t), the GCD's opening: a gain after it, folded before its cast, does not cut it. Allocates nothing.
function I.GcdLen(a, t, t0)
    local kind = I.gcdKindLast
    if a > 0 then
        local g = gcdTime(a, t)
        if type(g) == "number" and g > 0 then
            return g
        end
        kind = kindAt(a, t)
    end
    if kind == 0 then
        return 0
    elseif kind == 2 then
        return I.gcdLearned[2] > 0 and I.gcdLearned[2] or 1.0
    end
    local len = I.gcdLearned[1]
    if len <= 0 then
        -- spell haste (the belief's UnitSpellHaste %, composed in a fight: Families/Player.lua), never melee haste: attack
        -- speed does not shorten a GCD on Forever
        local h = VS.SpellHaste and VS.SpellHaste(t).est or 0
        len = max(GCD_FLOOR, 1.5 / (1 + (h > 0 and h or 0) / 100)) -- 1 + h/100 >= 1: h > 0 checked
    end
    local f = a > 0 and GM.n > 0 and gcdMult(a, t0 or t) or 1
    return f ~= 1 and max(GCD_FLOOR, len * f) or len
end

-- Whether a GCD modifier cut the current GCD, fixed where its length is (review M2): its fall teaches no length then,
-- however the modifier's aura moved since.
local gcdCut = false
local function cutAt(a, t)
    return a > 0 and GM.n > 0 and kindAt(a, t) == 1 and gcdMult(a, t) ~= 1 -- a totem-kind GCD is never cut (GcdLen)
end

local function maxCharges(a)
    local c = A.obj[a].charges
    return type(c) == "number" and c or 1
end

local function rechargeOf(a)
    local r = A.obj[a].recharge
    return type(r) == "number" and r or 0
end

-- By resource slot: the base power a cost between 0 and 1 is a fraction of, as the client prices a percent-of-base cost
-- (to the nearest whole): the pack's `base` (its level's value; the meta field, Engine/Schema/Spec.lua) until a plain
-- cost read teaches it (I.LearnBases); 0 for a pool without one, whose fractions are of its maximum (Hekili's pricing).
I.basePow, I.baseDefault = {}, {}
local EPS = 1e-6 -- a float product a hair under a half (0.5 x 1213 = 606.5) rounds up, as the true half does

-- Fraction c of base b to the nearest whole, a half up: the client's percent-of-base price (wowsims e4ef929e54
-- mana.go `math.Round`, from the game's form costs: 35% of 914 costs 320). The simulation's ns.FractionCost (Engine/Sim
-- State.lua) is the same expression. Allocates nothing.
local function nearest(c, b)
    return floor(c * b + 0.5 + EPS)
end

I.OnBuild(function(def, now)
    for k in pairs(A.bySpell) do
        A.bySpell[k], A.idPos[k] = nil, nil
    end
    for k in pairs(A.byItem) do
        A.byItem[k] = nil
    end
    for k in pairs(A.rankId) do
        A.rankId[k] = nil
    end
    for _, id in ipairs(def.rankIds or {}) do -- a hand-built def may carry none
        A.rankId[id] = true
    end
    for r = 1, #def.resources do
        local b = def.resources[r].base
        I.baseDefault[r] = type(b) == "number" and b > 0 and b or 0
        I.basePow[r] = I.baseDefault[r]
    end
    local list = def.abilities
    A.n = #list
    for a = 1, A.n do
        local obj = list[a]
        A.key[a], A.obj[a] = obj.key, obj
        local ids = def.abilityIds[a]
        A.ids[a], A.id[a] = ids, ids[1]
        for k = 1, #ids do
            A.bySpell[ids[k]], A.idPos[ids[k]] = a, k
        end
        if type(obj.item) == "number" then
            A.byItem[obj.item] = a
        end
        if type(obj.items) == "table" then
            for _, item in ipairs(obj.items) do
                A.byItem[item] = A.byItem[item] or a
            end
        end
        A.slot[a] = def.abilitySlot[a]
        A.qid[a] = ids[1]
        I.Reset("casts.build", a) -- maxCharges reads only the record's `charges`
        A.charges0[a] = maxCharges(a)
        local g, extra = obj.gcd, type(obj.key) == "string" and obj.key:sub(1, 6) == "track_" -- a passive: no GCD
        A.gcdKind[a] = (g == "off" or extra) and 0 or (g == "totem" and 2 or 1) -- anything else: State.lua's "spell"
        A.gcdFn[a] = not extra and type(g) == "function" and g or false -- on the GCD; its kind at each cast
        A.cd[a] = I.NewBelief("cooldown " .. tostring(obj.key))
        I.Sample(A.cd[a], "default", 0, now, 0)
        if maxCharges(a) > 1 then
            A.ch[a] = I.NewBelief("charges " .. tostring(obj.key))
            A.chNext[a] = I.NewBelief("charge next " .. tostring(obj.key))
            I.Sample(A.ch[a], "default", maxCharges(a), now, 0)
        else
            A.ch[a], A.chNext[a] = false, false
        end
    end
    I.TRACKED.ability = A.id
    GM.n = 0
    local mods = def.gcdMods or {} -- a hand-built def may carry none
    for k = 1, #mods do
        local m, j = mods[k], 0
        for i = 1, #def.auras do
            if def.auras[i].key == m.aura then
                j = i
            end
        end
        if j > 0 and type(m.pct) == "number" then
            GM.n = GM.n + 1
            local sc = false
            if type(m.spells) == "table" then
                sc = {}
                for _, id in ipairs(m.spells) do
                    local ab = A.bySpell[id]
                    if ab then
                        sc[ab] = true
                    end
                end
            end
            GM.aura[GM.n], GM.mult[GM.n], GM.scope[GM.n] = j, 1 + m.pct, sc
        end
    end
    gcd = I.NewBelief("gcd")
    I.castAb, I.castEnd, I.channel, I.gcdStart, I.gcdDur, I.queuedStrike = 0, 0, false, 0, 0, false
    I.gcdOwner, I.gcdKindLast, I.gcdRead, lastGcdA, lastGcdT, gcdCut = 0, 1, false, 0, 0, false
end)

-- The GCD's current sample at its fixed end.
local function pinGcd(t)
    local e = I.gcdStart + I.gcdDur
    gcd.est, gcd.lo, gcd.hi = e, e, e
    I.Sample(gcd, "pinned", e, t, Obs.Cooldown)
end

-- An own cast of on-GCD ability a at time `at`: it claims an ownerless GCD that rose within GCD_EDGE before it (the
-- edge came first), re-fixing the duration only while GcdInfo has not answered this GCD (spec §7.5); else it opens a
-- GCD of its own length at `at`, and a rising edge within GCD_EDGE after it re-fixes it there. Forever fires no
-- SPELL_UPDATE_COOLDOWN at a GCD's end, so the flag stays up between chained GCDs and their rising edges never come.
local function opener(a, at, t)
    if A.gcdKind[a] == 0 then
        return -- off the GCD (an on-next-swing strike's success at its swing): never an opener
    end
    if I.gcdStart > 0 and I.gcdOwner == 0 and at >= gcdEdge and at - gcdEdge <= GCD_EDGE then
        I.gcdOwner, I.gcdKindLast, gcdCut = a, kindAt(a, t), cutAt(a, gcdEdge)
        if not I.gcdRead then
            I.gcdDur = quantise(I.GcdLen(a, t, gcdEdge))
            pinGcd(t)
        end
        lastGcdA = 0
    else
        lastGcdA, lastGcdT = a, at
        I.gcdOwner, I.gcdKindLast, I.gcdRead, gcdCut = a, kindAt(a, t), false, cutAt(a, at)
        -- no pinned sample: the gcd belief's modelled one is Families/Now.lua's, and only an edge pins it
        I.gcdStart, I.gcdDur, gcdEdge = quantise(at), quantise(I.GcdLen(a, t, at)), at
    end
end

I.On(Obs.CastStart, function(o, t)
    I.castAb, I.castEnd, I.channel = o.a, o.b, false
    A.castStartT[o.a] = o.t
    opener(o.a, o.t, t)
end)

I.On(Obs.CastDelay, function(o)
    if I.castAb == o.a then
        I.castEnd = o.b
    end
end)

I.On(Obs.CastSuccess, function(o, t)
    I.lastCastT = o.t
    if I.castAb == o.a and not I.channel then
        I.castAb = 0
    elseif A.castStartT[o.a] == 0 then -- a hard cast's GCD opened at its start
        opener(o.a, o.t, t)
    end
    if A.obj[o.a].onNextSwing then
        A.queued[o.a] = false
    end
end)

I.On(Obs.CastStop, function(o)
    if I.castAb == o.a then
        I.castAb = 0
    end
    A.castStartT[o.a] = 0 -- an interrupted cast's start is no GCD anchor for the next one (Families/Now.lua)
end)

I.On(Obs.ChannelStart, function(o, t)
    I.castAb, I.castEnd, I.channel = o.a, o.b, true
    A.castStartT[o.a] = o.t
    opener(o.a, o.t, t)
end)

I.On(Obs.ChannelUpdate, function(o)
    if I.castAb == o.a then
        I.castEnd = o.b
    end
end)

I.On(Obs.ChannelStop, function(o)
    if I.castAb == o.a then
        I.castAb, I.channel = 0, false
    end
end)

I.On(Obs.Queued, function(o)
    A.queued[o.a] = o.b == 1
    local any = false
    for a = 1, A.n do
        if A.queued[a] then
            any = true
        end
    end
    I.queuedStrike = any
end)

-- The plain flags (spec §6.2): an ability's ready edge, or (a = 0, c = 1) the GCD's edge.
I.On(Obs.Cooldown, function(o, t)
    if o.c == 1 then
        if o.b == 1 then
            -- the GCD began: its opener is the cast in progress or an own cast just before the edge; start and
            -- duration fixed until the falling edge (spec §7.5), but a later opener's claim before GcdInfo's first read
            local owner = 0
            if I.castAb > 0 and A.gcdKind[I.castAb] > 0 then
                owner = I.castAb
            elseif lastGcdA > 0 and abs(o.t - lastGcdT) <= GCD_EDGE then
                owner = lastGcdA
            end
            lastGcdA = 0
            I.gcdOwner, I.gcdRead, gcdCut = owner, false, cutAt(owner, o.t)
            if owner > 0 then
                I.gcdKindLast = kindAt(owner, t)
            end
            I.gcdStart, I.gcdDur, gcdEdge = quantise(o.t), quantise(I.GcdLen(owner, t, o.t)), o.t
            pinGcd(t)
        elseif I.gcdStart > 0 and abs(o.t - gcdEdge) <= GCD_EDGE then
            -- a fall at the current GCD's opening is the last one's, seen late (read only on the next press's
            -- SPELL_UPDATE_COOLDOWN): it neither ends this one nor teaches a length
        else
            local len, owner = o.t - I.gcdStart, I.gcdOwner
            local kind = owner > 0 and I.gcdKindLast or 0 -- the kind its owner opened it at (kindAt)
            local g = owner > 0 and gcdTime(owner, t)
            -- an ownerless GCD, one of a declared length, or one a GCD modifier cut (aura audit C12; latched at its
            -- opening, review M2) teaches nothing
            if I.gcdStart > 0 and kind > 0 and not (type(g) == "number" and g > 0) and not gcdCut then
                if len >= GCD_MIN[kind] and len < GCD_MAX[kind] then
                    I.gcdLearned[kind] = quantise(len)
                end
            end
            I.gcdStart, I.gcdDur, I.gcdOwner, I.gcdRead, gcdCut = 0, 0, 0, false, false
            gcd.est, gcd.lo, gcd.hi = o.t, o.t, o.t
            I.Sample(gcd, "pinned", o.t, t, Obs.Cooldown)
        end
        return
    end
    local a = o.a
    local was = A.flag[a]
    A.flag[a] = o.b == 1 and YES or o.b == 2 and HELD or NOT
    if
        o.b == 0
        and (
            was == HELD
            or was == YES and (A.waitsFor[a] > 0 or not A.ch[a] and A.ready0[a] <= o.t and I.CooldownOf(a, o.t) > 0)
        )
    then
        -- cooldown on event: the client starts it at the release, this edge (held -> running: a fact, any spell).
        -- Without the held flag (ready -> running) a declared one from our believed aura end (castT, Auras.lua) when
        -- that came first (a ready flag read before this edge pulled it to now); any other with no running cooldown
        -- believed (a flagless hold's release, a missed cast, a reset then a press) from this edge, not a probe pushed
        -- 0.5 s each poll for the whole cooldown (L2190)
        local from = A.castT[a]
        if was == HELD or A.waitsFor[a] == 0 or not (from <= o.t and o.t - from < I.CooldownOf(a, o.t)) then
            from = o.t
        end
        local w = A.waitsFor[a]
        if w > 0 and I.AuraUpAt(1, w, o.t) then
            -- the release proves its aura was spent: one we missed (an unmodelled spend, a cancel) goes down here, or
            -- the settle's mask and the engine's hold on it would keep the spell held all combat (review I1)
            I.AuraModel(1, w, 0, 0, 0, t, Obs.Cooldown, nil, true)
        end
        I.CooldownFrom(a, from, t, Obs.Cooldown)
    end
    if o.b == 1 and was == NOT and A.castT[a] > 0 and o.t > A.castT[a] then
        -- a ready edge after our cast teaches the real length (talents included), but only near the registered one:
        -- a flag that also tracks something else (a kill window's usability) would teach minutes
        local len, reg = o.t - A.castT[a], I.CooldownOf(a, o.t)
        if reg <= 0 or abs(len - reg) <= max(1, reg * 0.1) then
            A.cdLen[a] = len
        end
    end
    -- L8, after the length above (ChargesModel moves castT): a charged spell's flag is its last charge's. Running ->
    -- ready brings back exactly one, the next recharge from this edge (the old next kept credited that recharge twice);
    -- ready -> running with no recharge believed running (a missed press) is a full recharge from it, not a probe
    -- pushed each poll (L2190)
    if A.ch[a] and o.b == 1 and was == NOT then
        I.ChargesModel(a, 1, o.t + rechargeOf(a), t, Obs.Cooldown)
    elseif
        A.ch[a]
        and o.b == 0
        and was == YES
        and A.waitsFor[a] == 0
        and select(2, VS.Charges(A.id[a], o.t)).est <= o.t
    then
        local back = o.t + rechargeOf(a)
        I.ChargesModel(a, 0, back, t, Obs.Cooldown)
        A.unseen[a] = back -- the recharge began at an earlier missed spend: its high end, lo now
    end
end)

-- An item's plain cooldown read (Sources/Spellbook.lua): its ready time as the client says it, our own use or not (an
-- equip's lock, a use before a reload, a category window).
I.On(Obs.ItemCooldown, function(o, t)
    A.ready0[o.a] = o.b
    I.Sample(A.cd[o.a], "pinned", o.b, t, Obs.ItemCooldown)
end)

-- A spell's plain out-of-combat ready time (Sources/Spellbook.lua; L2196): it pins only a cooldown that ran unseen since
-- the build (nothing modelled, or the settle's high end still standing); a cast's model is ours to keep.
I.On(Obs.SpellCooldown, function(o, t)
    local a = o.a
    if A.cd[a].last.modelled.t == 0 or A.ready0[a] == A.unseen[a] then
        A.ready0[a] = o.b
        I.Sample(A.cd[a], "observed", o.b, t, Obs.SpellCooldown)
    end
end)

-- The standing flags at `now` (TDF constrain): ready pulls a later ready time back to now (and restores a charge);
-- not ready keeps a modelled end not already past now by more than EPS, and pushes one that is to now + CD_PROBE
-- (the model is provably short); a probe in force (ready0 is the pinned sample's value) is pushed again each poll,
-- frozen at CD_PROBE, so it never counts down to a ready shown while the flag says no (review I1). Not by basis
-- alone: a model sampled at a pin's own t ties to "pinned" (I.Basis), and that end must still count down. Gap CQ: pushing an end the flag agrees
-- with froze the wait at 0.5 for a cooldown's last polls, so a filler showed for a poll at each end, covered by the
-- GCD or not (A1: an end just past the GCD's; A2: an end on the poll tick whose real end is a float ulp later). A
-- press within the client's spell queue window of a kept end is held to it, not refused. L2196: not ready with nothing
-- written since the build (login, /reload, spec or talent change mid-cooldown; start unseen, truth in [now, now + len])
-- takes the high end, now + the registered length, once: it counts down (lo now, VS.Cooldown) and the plain ready edge
-- pulls it in. Only when that whole length has passed with the flag still no (the model proven short) does it probe.
-- A plain out-of-combat read's exact ready time (Obs.SpellCooldown) takes its place, and once passed it probes too.
I.OnSettle(function(now)
    for a = 1, A.n do
        local flag = A.flag[a]
        local w = A.waitsFor[a]
        if w > 0 and I.AuraUpAt(1, w, now) then
            flag = UNKNOWN -- held while its aura is up, whatever the flag reads (held, or ready: flagless, no duration)
        end
        if flag == HELD then
            -- held: it starts at the release, at the earliest now, so ready no sooner than a full length from now
            local len = I.CooldownOf(a, now)
            local at = now + (len > 0 and len or 3600) -- no length known: held until the release (the engine's 3600)
            if A.ready0[a] < at then
                A.ready0[a] = at
                I.Sample(A.cd[a], "modelled", at, now, Obs.Cooldown)
            end
        elseif flag == YES then
            if A.ready0[a] > now then
                A.ready0[a] = now
                I.Sample(A.cd[a], "pinned", now, now, Obs.Cooldown)
            end
            if A.ch[a] and A.charges0[a] < 1 then
                A.charges0[a] = 1
            end
        elseif flag == NOT then
            -- a charged spell's flag is its last charge's: none left, and the same rules on its next charge (L8)
            local v, rec = A.ready0, A.cd[a]
            if A.ch[a] then
                A.charges0[a] = 0
                v, rec = A.next0, A.chNext[a]
            end
            if v[a] < now - I.EPS or (rec.basis == "pinned" and v[a] == rec.last.pinned.v) then
                local last = rec.last
                local len = last.modelled.t == 0
                        and last.observed.t == 0
                        and (A.ch[a] and rechargeOf(a) or I.CooldownOf(a, now))
                    or 0
                if len > 0 then
                    v[a], A.unseen[a] = now + len, now + len
                    I.Sample(rec, "modelled", now + len, now, Obs.Cooldown)
                else
                    v[a] = now + I.CD_PROBE
                    I.Sample(rec, "pinned", v[a], now, Obs.Cooldown)
                end
            end
        end
    end
end)

--- Our own cast set ability a's cooldown (spec §5.3): ready time `expires`, length `duration`. Allocates nothing.
function I.CooldownModel(a, expires, duration, t, event)
    A.ready0[a], A.castT[a] = expires, t
    if A.cdLen[a] == 0 and duration > 0 then
        A.cdLen[a] = duration
    end
    I.Sample(A.cd[a], "modelled", expires, t, event)
end

--- Ability a's cooldown, waiting for an aura (`cooldownAfter`), starts at `from`: that aura's end, planned or seen
--- (Families/Auras.lua's write); the ready edge then teaches the length from it. Allocates nothing.
function I.CooldownFrom(a, from, t, event)
    local ready = from + I.CooldownOf(a, t)
    A.ready0[a], A.castT[a] = ready, from
    I.Sample(A.cd[a], "modelled", ready, t, event)
end

--- Our own cast spent a charge (spec §5.3). Allocates nothing.
function I.ChargesModel(a, charges, nextAt, t, event)
    if A.ch[a] then
        A.charges0[a], A.next0[a], A.castT[a] = charges, nextAt, t
        I.Sample(A.ch[a], "modelled", charges, t, event)
        I.Sample(A.chNext[a], "modelled", nextAt, t, event)
    end
end

--- Our own cast started the GCD (spec §5.3): its end as a `modelled` sample. Allocates nothing.
function I.GcdModel(expires, t, event)
    gcd.est, gcd.lo, gcd.hi = expires, expires, expires
    I.Sample(gcd, "modelled", expires, t, event)
end

-- a staged success's price below this: contested at staging, priced at its fold, its claiming call's serial the
-- difference (I.ClaimCostCharges; no cost is this low, a contested one's declared cost is above 0)
I.PRICE_AT_FOLD = -2 ^ 40

--- What our cast success `o` of ability a paid: the cost priced when it was heard (Sources/Casts.lua: `o.b`, with
--- `o.c` the cast ID's place, 1 or more), else I.CostOf(a) now. One contested when heard (below I.PRICE_AT_FOLD) is
--- priced now, at its fold, once: the record keeps it for every family reading it. Allocates nothing.
function I.CastCost(o, a)
    if o.c >= 1 then
        if o.b < I.PRICE_AT_FOLD then
            I.CostBefore(o.t, I.PRICE_AT_FOLD - o.b)
            o.b = I.CostAtCast(a, A.ids[a][o.c] or A.id[a])
            I.CostBefore(false)
        end
        return o.b
    end
    return I.CostOf(a)
end

--- The cost the ladder uses for ability a: the spec's `spend` (decision 2), a number or a function bound to `state`
--- (Hekili's ability table already evaluates a function `spend` on access; a raw one is called here). The plain
--- out-of-combat read (`readCost`, Sources/Spellbook.lua) only confirms it, in Snapshot(): its units are the client's.
function I.CostOf(a)
    local c = I.BaseCostOf(a)
    if I.CostMod then
        c = I.CostMod(a, A.slot[a], c, I.clock) -- the resource's cost modifiers in scope (Families/Modifiers.lua)
    end
    return c
end

-- Ability a's declared cost as written (a fraction stays one), or nil: a function in the belief's context, its static
-- value only if it raised (Engine/Schema/Tracked.lua). Allocates nothing.
local function declaredCost(a)
    local obj = A.obj[a]
    local c = obj.spend
    if type(c) == "function" then
        local ok
        c, ok = I.Eval(c, I.clock)
        if not ok then
            c = obj.static and obj.static.spend
        end
    end
    return type(c) == "number" and c or nil
end

-- Whether declared cost c of ability a is a fraction of base power: any c > 0 when the ability declares
-- `spendBase = true`, else 0 < c < 1 (the simulation's ns.SpendPoints, Engine/Sim/State.lua). Allocates nothing.
local function isFraction(a, c)
    return c > 0 and (c < 1 or A.obj[a].spendBase)
end

--- Ability a's declared cost, before any cost modifier (0 when it has none); a fraction (isFraction: below 1, or any
--- magnitude under `spendBase`) is of its pool's base power, to the nearest whole (I.basePow, nearest), else of its
--- believed maximum, as Hekili's simulation prices it (ns.SpendPoints). Allocates nothing.
function I.BaseCostOf(a)
    local c, r = declaredCost(a), A.slot[a]
    if not c then
        return 0
    end
    if r > 0 and isFraction(a, c) then
        local b = I.basePow[r] or 0
        c = b > 0 and nearest(c, b) or c * I.res.max[r]
    end
    return c
end

--- (spec §3.1) The base power a fraction cost of power type `pt` is priced from, or nil when its pool has none (the
--- simulation's ns.FractionCost then prices it from the maximum, as Hekili does). Allocates nothing.
function VS.BasePower(pt)
    local r = I.res.slotOf[pt]
    local b = r and I.basePow[r]
    return b and b > 0 and b or nil
end

-- The wholes lo..hi a cut read R stands for: each W with nearest(m, W) = R (R itself when m = 1). When no whole gives
-- R (only a factor above 1 can step over it; no shipped talent raises a cost) both are R / m, the read's own middle,
-- which pins nothing. m > 0; about 1 / m steps, out of combat only. Allocates nothing.
local function wholeWindow(R, m)
    local lo = floor((R - 0.5) / m) - 1
    while nearest(m, lo) < R do
        lo = lo + 1
    end
    if nearest(m, lo) ~= R then
        return R / m, R / m
    end
    local hi = lo
    while nearest(m, hi + 1) == R do
        hi = hi + 1
    end
    return lo, hi
end

--- Each pool's base from the plain out-of-combat cost reads (A.readCost, Sources/Spellbook.lua) of its fraction-priced
--- abilities whose price no cost modifier changes but a passive talent's percent (I.PassiveCostFactor: factor m, 1 with
--- none; an aura's modifier comes and goes, so its read is skipped). A read R of fraction f is the whole price
--- W = nearest(f, base) cut by m, then whole again: to the nearest, as assumed here (nearest(m, W) = R), or, unprobed,
--- truncated (0 <= W m - R < 1). The wholes W the read allows are lo..hi (wholeWindow; R itself when m = 1); the pack's
--- base stays while it prices the finest read either way (-0.5 <= W m - R < 1; with m = 1 exactly W = R) and the finest
--- uncut read exactly (never looser than with no cut read), else the base is the whole nearest (lo + hi) / 2 / f.
--- Under nearest rounding the true base lies within ((hi - lo) / 2 + 0.5) / f of that middle (0.5 / f when the read
--- pins W, always uncut), so the learned base within that + 0.5, never worse than (0.5 / m + 0.5) / f + 0.5; under
--- truncation within (1.5 / m + 0.5) / f + 0.5. The finest read is the one with the
--- smallest half-width under either rounding: 0.5 / f uncut, (1.5 / m + 0.5) / f cut, so an uncut read, which has no
--- rounding doubt, wins any near tie and the chosen read is never coarser than the finest uncut one. Runs after the
--- reads and again after a talent walk that changed a rank (Sources/Talents.lua), so a talent-scaled fraction and a
--- talent's factor are the walked rank's. Allocates nothing.
-- shortcut: the base is exact only to that half-width of the chosen read (a 55% read: within 1 mana); a coarser read
-- the result misprices is not reconciled; upgrade by intersecting every read's interval.
function I.LearnBases()
    for r = 1, #I.baseDefault do
        I.basePow[r] = I.baseDefault[r]
    end
    for r = 1, #I.baseDefault do
        if I.basePow[r] > 0 then
            local bestF, bestM, bestCost, bestW, uncutF, uncutCost = 0, 1, 0, 0, 0, 0
            for a = 1, A.n do
                local cost = A.readCost[a]
                if A.slot[a] == r and cost > 0 then
                    local f = declaredCost(a)
                    local m = f
                        and isFraction(a, f)
                        and (I.PassiveCostFactor and I.PassiveCostFactor(a, r, I.clock) or 1)
                    if m and m > 0 then
                        local w = (m == 1 and 0.5 or 1.5 / m + 0.5) / f -- f > 0 (isFraction)
                        if bestW == 0 or w < bestW then
                            bestF, bestM, bestCost, bestW = f, m, cost, w
                        end
                        if m == 1 and f > uncutF then
                            uncutF, uncutCost = f, cost
                        end
                    end
                end
            end
            local miss = bestF > 0 and nearest(bestF, I.basePow[r]) * bestM - bestCost
            if
                miss
                and (miss < -0.5 - EPS or miss >= 1 - EPS or uncutF > 0 and nearest(uncutF, I.basePow[r]) ~= uncutCost)
            then
                local lo, hi = wholeWindow(bestCost, bestM)
                I.basePow[r] = max(floor((lo + hi) / 2 / bestF + 0.5), 1) -- bestF > 0 checked; 0 would mean no base
            end
        end
    end
end

--- Ability a's declared cooldown at `t` (0 when it has none): a function evaluated in the belief's context, as
--- BaseCostOf prices a cost (its static value when it raised there, Engine/Schema/Tracked.lua), so a talent or an aura
--- that changes it is the belief's own. Allocates nothing.
function I.CooldownOf(a, t)
    local obj = A.obj[a]
    local c = obj.cooldown
    if type(c) == "function" then
        local ok
        c, ok = I.Eval(c, t)
        if not ok then
            c = obj.static and obj.static.cooldown
        end
    end
    return type(c) == "number" and c or 0
end

local function ageConf(rec, now)
    local last = rec.last
    local t = last.observed.t
    if last.pinned.t > t then
        t = last.pinned.t
    end
    if last.modelled.t > t then
        t = last.modelled.t
    end
    local age = now - t
    if age < 0 then
        age = 0
    end
    rec.conf = 1 / (1 + age / I.AURA_HALF_LIFE) -- nonzero: 1 + age >= 1
end
I.AgeConf = ageConf

--- (spec §3.2) The believed ready time of a tracked spell (absolute), or nil for an untracked one.
function VS.Cooldown(spellID, now)
    local a = A.bySpell[spellID]
    if not a then
        return nil
    end
    local rec, ready = A.cd[a], A.ready0[a]
    rec.est, rec.lo, rec.hi = ready, ready, ready
    if ready == A.unseen[a] and ready > now then
        rec.lo = now -- L2196: started unseen before the build, ready at the latest a registered length after it
    end
    ageConf(rec, now)
    return rec
end

--- The believed ready time (absolute) of the tracked ability that uses item `item` (its `item` or one of its `items`;
--- Engine/Schema/Tracked.lua tracks an item ability by its use spell, a `copy`), and its cooldown length in seconds; nil
--- for an item no tracked ability uses. The Facade's secret item cooldown answer.
function VS.ItemCooldown(item, now)
    local a = A.byItem[item]
    if not a then
        return nil
    end
    local rec, ready = A.cd[a], A.ready0[a]
    rec.est, rec.lo, rec.hi = ready, ready, ready
    ageConf(rec, now)
    return rec, A.cdLen[a] > 0 and A.cdLen[a] or I.CooldownOf(a, I.clock)
end

--- (spec §3.1) Seconds: the length learned from the last observed cooldown, else the spec's `cooldown`.
function VS.CooldownLength(spellID)
    local a = A.bySpell[spellID]
    if not a then
        return 0
    end
    if A.cdLen[a] > 0 then
        return A.cdLen[a]
    end
    return I.CooldownOf(a, I.clock)
end

--- (spec §3.2) Two Beliefs, current charges and the next charge's time; nil for a spell without charges.
function VS.Charges(spellID, now)
    local a = A.bySpell[spellID]
    if not a or not A.ch[a] then
        return nil
    end
    local ch, nx = A.ch[a], A.chNext[a]
    local c, nextAt = A.charges0[a], A.next0[a]
    local max = maxCharges(a)
    local recharge = rechargeOf(a)
    -- recharges the model expects by now
    while c < max and nextAt > 0 and nextAt <= now do
        c = c + 1
        nextAt = c < max and nextAt + recharge or 0
    end
    ch.est, ch.lo, ch.hi = c, c, c
    if c > 1 and ch.last.modelled.t == 0 then
        ch.lo = A.flag[a] == YES and 1 or 0 -- nothing seen since the build: a ready flag says one at least (L8)
    end
    nx.est, nx.lo, nx.hi = nextAt, nextAt, nextAt
    if nextAt == A.unseen[a] and nextAt > now then
        nx.lo = now -- L2196: its recharge started unseen before the build
    end
    ageConf(ch, now)
    ageConf(nx, now)
    return ch, nx
end

--- (spec §3.2) The believed end of the GCD.
function VS.Gcd(now)
    ageConf(gcd, now)
    return gcd
end

--- (spec §3.1, §7.5) start, duration of the current GCD as plain numbers fixed between its edges; 0, 0 when none.
function VS.GcdInfo(now)
    if I.gcdStart > 0 and I.gcdStart + I.gcdDur > now then
        I.gcdRead = true -- answered: a later opener's claim no longer changes the duration
        return I.gcdStart, I.gcdDur
    end
    return 0, 0
end

I.OnSnapshot(function(out, now)
    out[#out + 1] = string.format(
        "cast ab=%s end=%.2f channel=%s gcd=%.4f+%.4f learned=%.4f/%.4f owner=%s queued=%s",
        I.castAb > 0 and tostring(A.key[I.castAb]) or "none",
        I.castEnd,
        tostring(I.channel),
        I.gcdStart,
        I.gcdDur,
        I.gcdLearned[1],
        I.gcdLearned[2],
        I.gcdOwner > 0 and tostring(A.key[I.gcdOwner]) or "none",
        tostring(I.queuedStrike)
    )
    for a = 1, A.n do
        VS.Cooldown(A.id[a], now)
        VS.Charges(A.id[a], now)
        out[#out + 1] = string.format(
            "ability %s qid=%d cost=%s read=%s len=%.2f flag=%d multi=%s",
            tostring(A.key[a]),
            A.qid[a],
            tostring(I.CostOf(a)),
            tostring(A.readCost[a]),
            VS.CooldownLength(A.id[a]),
            A.flag[a],
            tostring(A.multiCost[a])
        )
    end
    VS.Gcd(now)
end)
