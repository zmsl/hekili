-- Game/State/Sources/Spellbook.lua
-- Spellbook sources (spec §4.2, §4.5): each tracked ability's query ID (its highest known rank), its range (the range
-- poll's bounds) and plain cost (out of combat: shown by Snapshot(), and a percent-of-base cost teaches its pool's base),
-- and the cooldown flag edges: SPELL_UPDATE_COOLDOWN/SPELL_UPDATE_CHARGES read C_Spell.GetSpellCooldown
-- per tracked spell and log a `Cooldown` per changed plain `isActive` flag (b: 1 ready / 0 not), and the GCD's edge
-- from the GCD spell's flag (a = 0, c = 1). The times are secret in combat; out of combat a running spell's plain ready
-- time is staged as a `SpellCooldown` (L2196: it pins a cooldown that ran at the build).
-- Credits: the field-by-field secrecy test after Catnip's (Durts) research.
-- Ported from Taco Dog Forever, src/TacoDogForever/Sources/Spellbook.lua (ResolveRanks).

local _, ns = ...
local VS, I = ns.VirtualState, ns.VirtualStateInternal
local S = I.Sources
local Obs = VS.Obs
local Plain, Stage, Note = S.Plain, S.Stage, S.Note

-- I.GCD_SPELL: Forever's GCD spell (cleanup Q6), the one constant the core and the facade ask the GCD by
-- (shared-content spec §5); the core's (def.gcdSpell), set at the build below. Before it the facade's cooldown
-- policy knows no GCD spell (its times are plain out of combat anyway).

-- By ability index: the last ready flag reported (-1 none, 0 not ready, 1 ready); the GCD's (-1, 0 idle, 1 active).
local last, gcdLast = {}, -1
local lastItem = {} -- by ability index: the last plain item ready time staged (-1 none)
local lastAt = {} -- by ability index: the last plain spell ready time staged (-1 none)
I.Scope(last, -1, "spellbook.build") -- scoped state (refactor Pr-10)
I.Scope(lastItem, -1, "spellbook.build")
I.Scope(lastAt, -1, "spellbook.build")
local unworn = {} -- by ability index: an item (a trinket, a staff) not worn, so its cooldown is not read
I.Scope(unworn, false, "spellbook.build")

-- The highest known rank of each ability (rank order: its `id`, then its `copy` IDs) and, out of combat, its plain
-- cost and whether it costs a second power type. Out of the hot path: build, SPELLS_CHANGED.
local function resolve(api)
    local A = I.ab
    for a = 1, A.n do
        local ids, q, known = A.ids[a], A.ids[a][1], false
        for k = 1, #ids do
            if Plain(api, api.C_SpellBook.IsSpellKnown(ids[k])) == true then
                q, known = ids[k], true
            end
        end
        A.qid[a] = q
        if A.known then
            A.known[a] = known -- VS.KnownRank (Families/Now.lua)
        end
        -- the range poll's reach (Sources/Target.lua; the flight windows, Events/Tickets.lua): static spell data,
        -- plain; an on-next-swing strike is never asked (the client answers it in range at any distance, probe W PR7)
        local info = Plain(api, api.C_Spell.GetSpellInfo(q)) -- secret: Plain next, then each field
        local hi = type(info) == "table" and Plain(api, info.maxRange)
        -- the live client reads maxRange 0 for a melee strike and still answers its range check (ForeverProbe dump
        -- 2026-11-07, several melee strikes): a hostile one is a 5 yd check, as LibRangeCheck reads 0.
        -- A self-centred hostile spell (a point-blank area attack) reads 0 too: its nil answer reads as none (poll 14)
        local melee = hi == 0 and A.obj[a].startsCombat == true
        A.rMax[a] = (type(hi) == "number" and not A.obj[a].onNextSwing) and (melee and 5 or hi) or 0
        if not I.inCombat and A.slot[a] > 0 then
            local raw = api.C_Spell.GetSpellPowerCost(q) -- secret: Plain next, then each field
            local costs = Plain(api, raw)
            local first = type(costs) == "table" and Plain(api, costs[1])
            local cost = type(first) == "table" and Plain(api, first.cost)
            A.readCost[a] = type(cost) == "number" and cost or 0
            A.multiCost[a] = type(costs) == "table" and Plain(api, costs[2]) ~= nil -- a second power type (A5)
        end
    end
    if not I.inCombat then
        I.LearnBases() -- a percent-of-base cost read teaches its pool's base (Families/Casts.lua)
    end
end

-- Which item abilities are unworn (TRK-0, TRK-1): the cooldown poll skips them, a hundred items cost nothing unworn.
-- Worn is the core's own rule (Engine/Sim/Events.lua:763-768): one of inventory slots 1-19 holds the item. A bag item
-- (a potion) is read as before. A secret or missing slot read leaves the item unworn: the facade answers it plain.
-- Out of the hot path: build, start, SPELLS_CHANGED, PLAYER_EQUIPMENT_CHANGED. Allocates nothing (wornIds is reused).
local wornIds = {} -- [item ID] = true
local function refreshWorn(api)
    for k in pairs(wornIds) do
        wornIds[k] = nil
    end
    for slot = 1, 19 do
        local ok, id = pcall(api.GetInventoryItemID, "player", slot) -- secret: Plain next; a raise: that slot holds nothing
        id = ok and Plain(api, id)
        if id then
            wornIds[id] = true
        end
    end
    local A = I.ab
    for a = 1, A.n do
        local o = A.obj[a]
        unworn[a] = type(o.item) == "number" and not o.bagItem and not wornIds[o.item]
    end
end

I.OnBuild(function(def)
    I.GCD_SPELL = def.gcdSpell
    for a = 1, #def.abilities do
        I.Reset("spellbook.build", a)
    end
    gcdLast = -1
    if I.api then
        resolve(I.api)
        refreshWorn(I.api)
    end
end)

S.OnStart(function(api)
    if I.built then
        resolve(api)
        refreshWorn(api)
    end
end)

S.On("PLAYER_EQUIPMENT_CHANGED", nil, function(api)
    if I.built then
        refreshWorn(api)
    end
end)

S.On("SPELLS_CHANGED", nil, function(api)
    if I.built then
        resolve(api)
    end
end)

-- A level-up changes every percent-of-base cost (the pool's base power): read them again.
S.On("PLAYER_LEVEL_UP", nil, function(api)
    if I.built then
        resolve(api)
    end
end)

-- A build or spell change in combat (a /reload mid-fight) skipped the costs; read them at combat end. Player.lua's
-- handler runs first (TOC order) and clears I.inCombat.
S.On("PLAYER_REGEN_ENABLED", nil, function(api)
    if I.built then
        resolve(api)
    end
end)

-- The plain ready flag of one spell: true ready, false on cooldown, nil when unreadable; then isActive, and whether
-- the client holds it (isEnabled false with a duration not read as zero: cooldown on event, not ready, its times not a
-- running cooldown; probe 2026-11-27; the flag off with no duration is no hold, stage-5 review I1). A spell on the GCD
-- only reads ready. Fourth: a running cooldown's plain ready time (start + duration; out of combat only, the times are
-- secret in combat), when t is inside it: an end already past or a start after t (a bad start) gives nil. Allocates
-- nothing (the client allocates the info table).
local function ready(api, spellID, t)
    local raw = api.C_Spell.GetSpellCooldown(spellID) -- secret: Plain next, then each field
    local info = Plain(api, raw)
    if type(info) ~= "table" then
        Note("GetSpellCooldown flags", "nil")
        return nil
    end
    local active, onGcd = Plain(api, info.isActive), Plain(api, info.isOnGCD)
    if Plain(api, info.isEnabled) == false and Plain(api, info.duration) ~= 0 then
        Note("GetSpellCooldown flags", "readable")
        return false, active, true
    end
    if active == nil then
        Note("GetSpellCooldown flags", "secret")
        return nil
    end
    Note("GetSpellCooldown flags", "readable")
    if active == true and onGcd ~= true then
        local s, d = Plain(api, info.startTime), Plain(api, info.duration)
        if type(s) == "number" and type(d) == "number" and d > 0 and s <= t and t < s + d then
            return false, active, nil, s + d
        end
    end
    return not active or onGcd == true, active
end

-- An item's ready time from its plain cooldown read (0 ready), or nil: secret, raising, or held until its buff ends
-- (enable 0 / false with a length: the client starts it later; with no duration it is idle, stage-5 review I1).
-- Allocates nothing.
local function itemReady(api, item)
    local ok, s, d, e = pcall(api.C_Item.GetItemCooldown, item) -- secret: each value through Plain next; a raise is nil
    if not ok then
        return nil
    end
    s, d, e = Plain(api, s), Plain(api, d), Plain(api, e)
    if type(s) ~= "number" or type(d) ~= "number" or ((e == 0 or e == false) and d ~= 0) then
        return nil
    end
    return s > 0 and d > 0 and s + d or 0
end

local function onCooldown(api, t)
    if not I.built then
        return
    end
    local A, edge = I.ab, false
    for a = 1, A.n do
        -- an item's cooldown is the item's, not its use spell's (lane gear-1): no use spell's flag constrains it
        local r, held, at, item = nil, nil, nil, A.obj[a].item
        if item == nil then
            local _
            r, _, held, at = ready(api, A.qid[a], t)
        elseif type(item) == "number" and not unworn[a] then
            local at = itemReady(api, item)
            if at and at ~= lastItem[a] and Stage(Obs.ItemCooldown, t, a, at) then
                lastItem[a], edge = at, true -- committed only once staged: a full stage retries at the next poll
            end
        end
        if r ~= nil then
            local v = held and 2 or r and 1 or 0
            if v ~= last[a] and Stage(Obs.Cooldown, t, a, v, 0) then
                last[a], edge = v, true
            end
        end
        -- staged after the flag: the batch's last writer (L2196)
        if at and not I.inCombat and not A.ch[a] and at ~= lastAt[a] and Stage(Obs.SpellCooldown, t, a, at) then
            lastAt[a] = at -- committed only once staged
        end
    end
    local _, active = ready(api, I.GCD_SPELL, t)
    if active ~= nil then
        local v = active and 1 or 0
        if v ~= gcdLast and Stage(Obs.Cooldown, t, 0, v, 1) then
            gcdLast, edge = v, true
        end
    end
    if edge then
        S.Edge()
    end
end
S.On("SPELL_UPDATE_COOLDOWN", nil, onCooldown)
S.On("SPELL_UPDATE_CHARGES", nil, onCooldown)
