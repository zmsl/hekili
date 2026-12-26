-- tests/Forever/helpers/mage_world.lua (class-completion plan, "The per-pack gate"): the Mage content of the
-- class-neutral headless loop, in hunter_world.lua's shape, one content per wowsims.com pack (M.Arcane, M.Fire,
-- M.Frostfire): the character the instance logs in as (wowsims/forever's preset builds' talents), each ability's press
-- in the world's generic verbs, the client's usability answers. IDs, costs, cooldowns and aura durations come from the
-- class file (load_druid's recording load of Mage.lua for the character, the booted oracle's Hekili.Class for the
-- rest). The world's own, restated from the DB2 and wowsims/forever (so the class file's belief is measured against
-- them): Arcane Blast's 1.5 s cast, its charges (18 s from the first) and their cost (15% of base mana, +100% a
-- charge; hotfix 113554), Missile Barrage's proc (its talent's 20% / 40% on Arcane Blast, half that on Fireball, Frostbolt, Frostfire
-- Bolt and Arcane Wrath), Heating Up from the Fire casts' crits (Fire Blast one more on any hit) and Pyroblast's faster
-- cast and spend, Improved Scorch's Fire Vulnerability (33 / 67 / 100%), Fingers of Frost (a Chill's landed hit,
-- Frostbolt's or Frostfire Bolt's, grants its rank's charges at 15%; every other damage spell cast spends one, a landed
-- missile one; wowsims talents_frost.go; deviation: the grant lands at the cast's end, wowsims's at the bolt's hit
-- about 0.8 s later (its FFB log 11.64 cast, 12.47 hit); only the Frost worlds' Frostbolt flies, FLIES below), Frost
-- Channeling's -5% a rank and Improved Fireball's -0.1 s on Frostfire Bolt, Clearcasting (Arcane Concentration's 2% a
-- rank on a damage spell's hit) and Arcane Power's costs, Presence of Mind's instant cast, mana under the five-second
-- rule (the pools and the regen wowsims's logs'). Damage amounts are UNMEASURED.
-- The hard casts are cast bars (a press with a cast time: UNIT_SPELLCAST_START and UnitCastingInfo at the press, the
-- success at the end) and the two channels are the world's channels (W.press `channel`): Arcane Missiles a missile a
-- tick (its rank's 3-5 s, a tick a second; Missile Barrage's half the time, a tick each 0.5 s, free), Evocation 8 s,
-- a tick a second with no gain: its mana is the regen's (W.regenRate's aura entry, spirit x 16 and all of it while
-- casting: DB2 12051 auras 110 and 134; wowsims credits it at the 0.1 s regen tick, 466 a second in its logs). The
-- packs' interrupt_if cuts Evocation at 99% mana (wowsims's interruptIf); the loop's driver clips it (loop.lua).
-- Credit: wowsims/forever (MIT) as the reference for the charge, proc and gem rules; no code copied.
local ld = require("Forever.helpers.load_druid")
local world = require("Game.harness.world")

local M = {}

M.CLIENT_SPEC, M.CLASS_ID = 1485, 8 -- the client's Mage pseudo-spec (assumed: the alphabetical 1483-1491 row)
local MANA = 0 -- Enum.PowerType
local BASE = 1213 -- base mana at 60 (wowsims's ExtraClassBaseStats): a percent-of-base cost's base
local GCD = { spell = 1.5, off = 0 }
-- The spirit regen a second outside the five-second rule (wowsims's logs at 60: 2.913 a 0.1 s tick, every build; the
-- class file declares the same per spec, which the out-of-combat read corrects); each pack's share of it that continues
-- while casting is its own (below). UNMEASURED in game.
local SPIRIT = 29.13

-- Each rank's mana cost (DB2; Arcane Wrath wowsims's), lowest rank first, the world's truth the class file's are
-- measured against (a level's highest known rank pays its own).
local COST = {
    arcane_missiles = { 85, 140, 235, 320, 410, 500, 595, 655 },
    arcane_wrath = { 140, 220, 305, 395 },
    frostbolt = { 25, 35, 50, 65, 100, 130, 160, 195, 225, 260, 290 },
    fireball = { 30, 45, 65, 95, 140, 185, 220, 260, 305, 350, 395, 410 },
    scorch = { 50, 65, 80, 100, 115, 135, 150 },
    pyroblast = { 125, 150, 195, 240, 285, 335, 385, 440 },
    fire_blast = { 40, 75, 115, 165, 220, 280, 340 },
    frostfire_bolt = { 205, 285, 370 },
    cone_of_cold = { 210, 290, 380, 465, 555 },
    ice_lance = { 45, 55, 70, 105, 120, 160 },
    ice_barrier = { 305, 360, 420, 480 },
    blizzard = { 320, 520, 720, 935, 1160, 1400 },
    cold_snap = 0,
    counterspell = 100,
    evocation = 0,
    arcane_power = 0,
    presence_of_mind = 0,
    combustion = 0,
}

-- The cast times (DB2; Arcane Wrath wowsims's), top rank, unhasted.
local CAST = {
    arcane_blast = 1.5, -- wowsims's (ruling M9; the DB2's 2.5)
    arcane_wrath = 3.5,
    frostbolt = 3,
    fireball = 3.5,
    scorch = 1.5,
    pyroblast = 6,
    frostfire_bolt = 3,
}

-- Arcane Concentration's chance split over an Arcane Missiles channel: its start and each of its 5 missiles take a sixth
-- (wowsims 5ad9515c15, arcane_missiles.go's book rank: 5 s over a 1 s period + 1).
local MISSILES_SHARE = 1 / 6

-- UNMEASURED: the hits' amounts.
local AMOUNT = {
    arcane_missiles = 250, -- a missile
    arcane_blast = 700,
    arcane_wrath = 900,
    frostbolt = 700,
    fireball = 800,
    scorch = 400,
    pyroblast = 1100,
    fire_blast = 500,
    frostfire_bolt = 750,
    cone_of_cold = 600,
    ice_lance = 300,
    blizzard = 200, -- a tick
}

-- The schools' damage spells (Clearcasting's and Arcane Power's scope by the DB2 masks; Arcane Wrath's by wowsims's),
-- Missile Barrage's proc casts, Heating Up's.
local CLEARCAST = {
    arcane_blast = true,
    arcane_missiles = true,
    arcane_wrath = true,
    frostbolt = true,
    fireball = true,
    scorch = true,
    pyroblast = true,
    fire_blast = true,
    frostfire_bolt = true,
    cone_of_cold = true, -- Frost's (the DB2's 12536 mask; Ice Barrier not)
    ice_lance = true,
    blizzard = true,
}
local POWERED = CLEARCAST
local BARRAGE = { arcane_blast = 1, fireball = 0.5, frostbolt = 0.5, frostfire_bolt = 0.5, arcane_wrath = 0.5 }
local HEATING = { fireball = true, frostfire_bolt = true, fire_blast = true, scorch = true }
local FIRE = { fireball = true, frostfire_bolt = true, fire_blast = true, scorch = true, pyroblast = true }
-- The DoT a landed Fireball (10151) or Pyroblast (18809) leaves: { every, ticks, amount } (wowsims pin spelldata; the
-- amounts the Fire log's ticks show)
local DOT = { fireball = { 2, 4, 18 }, pyroblast = { 3, 4, 120 } }
-- The Frost spells Master of Elements covers (Ice Barrier is no hit; a Blizzard tick never refunds: wowsims costs it nothing)
local FROST = { frostbolt = true, frostfire_bolt = true, cone_of_cold = true, ice_lance = true }
-- Permafrost's mask's (wowsims's chillFlags) the kit casts
local CHILL = { frostbolt = true, frostfire_bolt = true, cone_of_cold = true }
-- The projectiles a world with `flight` (the Frost packs') lands W.distance / this (yd/s, DB2 Speed) after the cast. Ice
-- Lance stays at its cast: wowsims rolls its Winter's Chill at the cast's result (talents_frost.go iceLanceTrigger)
local FLIES = { frostbolt = 28 }
-- DB2 11160 effect 0's mask
local FROST_CHANNELING = {
    frostbolt = true,
    frostfire_bolt = true,
    cone_of_cold = true,
    ice_lance = true,
    ice_barrier = true,
    blizzard = true,
}

-- The talents the world reads, by their DB2 (or wowsims's) rank-1 spells.
local T = {
    master_of_elements = 29074,
    missile_barrage = 400588,
    arcane_concentration = 11213,
    heating_up = 400624,
    improved_scorch = 11095,
    improved_fireball = 11069,
    improved_frostbolt = 11070,
    wake_of_fire = 11078,
    fingers_of_frost = 400647,
    frost_channeling = 11160,
    winters_chill = 11180,
}

local W0
local function class()
    W0 = W0 or ld.load(nil, "src/Hekili_Mage/Mage.lua", "MAGE")
    return W0
end

-- The rank instance `H`'s character has in the talent whose spell is `spell` (0: untaken), from its traits.
local function talentRank(H, spell)
    local tr = H.ctl.traits
    for i, d in ipairs(tr and tr.defs or {}) do
        if d == spell then
            return tr.nodes[i].activeRank
        end
    end
    return 0
end

-- The packs' worlds: `pack` the wowsims.com pack it runs (the next task's), `spec` its spec id, `kit` the abilities the
-- character knows (every rank), `talents` wowsims/forever's preset build's ({ [rank-1 spell] = rank }; presets.ts
-- Arcane 0552205003100311531-03-0515, Fire 0502205-23550000130135031-005), `uptime` the debuffs reported.
-- `max` the mana pool and `casting` the share of SPIRIT that continues inside the five-second rule (wowsims's logs: the
-- Arcane build's 2.913 a tick inside it too, Arcane Meditation 3/3 on Mage Armor; the Fire build's 1.456, Mage Armor's).
local PACKS = {
    Arcane = {
        pack = "Arcane (wowsims.com)",
        spec = 100081,
        max = 6678,
        casting = 1,
        kit = {
            "arcane_missiles",
            "arcane_wrath",
            "arcane_blast",
            "frostbolt",
            "evocation",
            "arcane_power",
            "presence_of_mind",
            "counterspell",
            "fire_blast", -- the e2842f0a78 list's (Deep Arcane)
        },
        talents = {
            [11222] = 5, -- Arcane Focus
            [11237] = 5, -- Improved Channeling
            [400588] = 2, -- Missile Barrage
            [11210] = 2, -- Arcane Subtlety
            [11213] = 5, -- Arcane Concentration
            [11242] = 3, -- Arcane Impact
            [400574] = 1, -- Arcane Blast
            [18462] = 3, -- Arcane Meditation
            [1326079] = 1, -- Arcane Wrath
            [12043] = 1, -- Presence of Mind
            [11232] = 5, -- Arcane Mind
            [15058] = 3, -- Arcane Instability
            [12042] = 1, -- Arcane Power
            [18459] = 2, -- Incineration (wowsims 3; the DB2's 2)
            [11070] = 5, -- Improved Frostbolt
            [29438] = 1, -- Elemental Precision
            [11207] = 5, -- Ice Shards
        },
        uptime = {},
    },
    Fire = {
        pack = "Fire (wowsims.com)",
        spec = 100082,
        max = 6168,
        casting = 0.5,
        kit = {
            "scorch",
            "pyroblast",
            "fire_blast",
            "arcane_missiles",
            "fireball",
            "frostfire_bolt",
            "evocation",
            "combustion",
            "counterspell",
            "arcane_blast", -- the e2842f0a78 list's (the build's Arcane Blast talent)
        },
        talents = {
            [11222] = 5, -- Arcane Focus
            [400588] = 2, -- Missile Barrage
            [11210] = 2, -- Arcane Subtlety
            [11213] = 5, -- Arcane Concentration
            [11078] = 2, -- Wake of Fire (wowsims's Improved Fire Blast)
            [18459] = 2, -- Incineration (wowsims 3; the DB2's 2)
            [11069] = 5, -- Improved Fireball
            [11119] = 5, -- Ignite
            [11366] = 1, -- Pyroblast
            [11095] = 3, -- Improved Scorch
            [400624] = 1, -- Heating Up
            [29074] = 3, -- Master of Elements
            [11115] = 3, -- Critical Mass (wowsims 5; the DB2's 3)
            [11124] = 3, -- Fire Power
            [11129] = 1, -- Combustion
            [29438] = 3, -- Elemental Precision (wowsims 5; the DB2's 3)
        },
        uptime = { "fire_vulnerability" },
    },
    -- presets.ts ArcaneFireTalents 050205203100311531-525000012001-003 (32 Arcane, 16 Fire, 3 Frost: the Arcane spec), its
    -- raid gear's pool (6663, the log's); Arcane Meditation 3/3 on Mage Armor: all the spirit part while casting.
    ArcaneFire = {
        pack = "Arcane Fire (wowsims.com)",
        spec = 100081,
        max = 6663,
        casting = 1,
        kit = {
            "arcane_missiles",
            "arcane_wrath",
            "arcane_blast",
            "pyroblast",
            "fire_blast",
            "scorch",
            "fireball",
            "frostbolt",
            "evocation",
            "arcane_power",
            "presence_of_mind",
            "counterspell",
        },
        talents = {
            [11237] = 5, -- Improved Channeling
            [11210] = 2, -- Arcane Subtlety
            [11213] = 5, -- Arcane Concentration
            [400588] = 2, -- Missile Barrage
            [11242] = 3, -- Arcane Impact
            [400574] = 1, -- Arcane Blast
            [18462] = 3, -- Arcane Meditation
            [1326079] = 1, -- Arcane Wrath
            [12043] = 1, -- Presence of Mind
            [11232] = 5, -- Arcane Mind
            [15058] = 3, -- Arcane Instability
            [12042] = 1, -- Arcane Power
            [18459] = 5, -- Incineration
            [11069] = 2, -- Improved Fireball (wowsims's Accelerant)
            [11119] = 5, -- Ignite
            [11366] = 1, -- Pyroblast
            [11078] = 2, -- Wake of Fire (wowsims's Improved Fire Blast)
            [400624] = 1, -- Heating Up
            [29438] = 3, -- Elemental Precision (wowsims's Precision)
        },
        uptime = {},
    },
    -- presets.ts FFBTalents -2355000013011503-00550003310003002 (29 Fire, 22 Frost: the Fire spec); the log's pool and
    -- regen are the Fire build's (6168; half the spirit part while casting, Mage Armor's).
    Frostfire = {
        pack = "Frostfire (wowsims.com)",
        spec = 100082,
        max = 6168,
        casting = 0.5,
        kit = {
            "scorch",
            "pyroblast",
            "fire_blast",
            "fireball",
            "frostbolt",
            "frostfire_bolt",
            "evocation",
            "counterspell",
        },
        talents = {
            [11078] = 2, -- Wake of Fire (wowsims's Improved Fire Blast)
            [18459] = 2, -- Incineration (wowsims 3; the DB2's 2)
            [11069] = 5, -- Improved Fireball
            [11119] = 5, -- Ignite
            [11366] = 1, -- Pyroblast
            [11095] = 3, -- Improved Scorch
            [400624] = 1, -- Heating Up
            [29074] = 1, -- Master of Elements
            [11115] = 3, -- Critical Mass (wowsims 5; the DB2's 3)
            [11124] = 3, -- Fire Power
            [29438] = 3, -- Elemental Precision (wowsims 5; the DB2's 3)
            [11207] = 5, -- Ice Shards
            [11151] = 3, -- Piercing Ice
            [11160] = 3, -- Frost Channeling
            [1312002] = 1, -- Ice Lance
            [11170] = 3, -- Shatter
            [400647] = 2, -- Fingers of Frost
        },
        uptime = { "fire_vulnerability" },
    },
    -- presets.ts FrostIncinTalents 203205-3-053500031121331251 (12 Arcane, 3 Fire, 36 Frost), wowsims's own test build
    -- (sim/mage/mage_test.go FrostTalents); the log's pool (6348) and regen (Mage Armor's half while casting).
    Frost = {
        pack = "Frost (wowsims.com)",
        spec = 100083,
        max = 6348,
        casting = 0.5,
        flight = true, -- its Frostbolts fly (FLIES), from the log's 8 yd
        distance = 8,
        kit = {
            "frostbolt",
            "cone_of_cold",
            "ice_lance",
            "ice_barrier",
            "cold_snap",
            "blizzard",
            "fireball",
            "evocation",
            "counterspell",
            -- (1.1.0 MP-B) a level-60 Mage knows it: its usable answer at 340 is a mana fact (log 60.55 at 09ff)
            "fire_blast",
        },
        talents = {
            [6057] = 2, -- Wand Specialization
            [28574] = 3, -- Arcane Resilience
            [11210] = 2, -- Arcane Subtlety
            [11213] = 5, -- Arcane Concentration
            [18459] = 3, -- Incineration
            [11070] = 5, -- Improved Frostbolt
            [29438] = 3, -- Elemental Precision
            [11207] = 5, -- Ice Shards
            [11160] = 3, -- Frost Channeling
            [11185] = 1, -- Improved Blizzard
            [1312002] = 1, -- Ice Lance
            [16757] = 2, -- Arctic Reach
            [11958] = 1, -- Ice Block
            [11170] = 3, -- Shatter
            [11190] = 3, -- Improved Cone of Cold
            [12472] = 1, -- Cold Snap
            [400647] = 2, -- Fingers of Frost
            [11180] = 5, -- Winter's Chill
            [11426] = 1, -- Ice Barrier
        },
        uptime = {},
    },
}
-- presets.ts FrostMedTalents 2032250100003--053500001121331251 (18 Arcane, 33 Frost: the Frost spec) through the Frost
-- pack, Frost's kit; the log's pool (6108) and regen (Arcane Meditation 3/3 on Mage Armor: the log's casting tick equals
-- its idle one, all the spirit part while casting).
PACKS.FrostMed = {
    pack = "Frost (wowsims.com)",
    spec = 100083,
    max = 6108,
    casting = 1,
    flight = true, -- its Frostbolts fly (FLIES), from the log's 8 yd
    distance = 8,
    kit = PACKS.Frost.kit,
    talents = {
        [6057] = 2, -- Wand Specialization
        [28574] = 3, -- Arcane Resilience
        [11210] = 2, -- Arcane Subtlety
        [29441] = 2, -- Magic Absorption
        [11213] = 5, -- Arcane Concentration
        [11247] = 1, -- Arcane Geometry
        [18462] = 3, -- Arcane Meditation
        [11070] = 5, -- Improved Frostbolt
        [29438] = 3, -- Elemental Precision
        [11207] = 5, -- Ice Shards
        [11185] = 1, -- Improved Blizzard
        [1312002] = 1, -- Ice Lance
        [16757] = 2, -- Arctic Reach
        [11958] = 1, -- Ice Block
        [11170] = 3, -- Shatter
        [11190] = 3, -- Improved Cone of Cold
        [12472] = 1, -- Cold Snap
        [400647] = 2, -- Fingers of Frost
        [11180] = 5, -- Winter's Chill
        [11426] = 1, -- Ice Barrier
    },
    uptime = {},
}

-- The class data a press reads from a booted instance `H` (once per instance): each aura's ID, duration and stacks.
local cache = setmetatable({}, { __mode = "k" })
local function classData(H)
    if cache[H] then
        return cache[H]
    end
    local X = { aura = {} }
    cache[H] = X
    for key, a in pairs(H.Hekili.Class.auras) do
        if type(key) == "string" and type(a) == "table" and a.id then
            local d = a.duration
            X.aura[key] = { id = a.id, duration = type(d) == "function" and d() or d or 0, max_stack = a.max_stack }
        end
    end
    return X
end

-- What a press reads of our auras: on the true entity `e` (a usability answer) or in the oracle's true belief (a
-- resolve: hunter_world reads its haste so). Each returns up(key) and stacks(key).
-- Cached per (e, X) (lj-speed 7a): a closure pair per usability answer kept the answer path from compiling and fed the
-- GC; the closures read e live, so cached ones answer as fresh ones.
local onEntityCache = setmetatable({}, { __mode = "k" })
local function onEntity(e, X)
    local c = onEntityCache[e]
    if c and c.X == X then
        return c.up, c.stacks
    end
    local function up(key)
        return e.auras[X.aura[key].id] ~= nil
    end
    local function stacks(key)
        local a = e.auras[X.aura[key].id]
        return a and a.stacks or 0
    end
    onEntityCache[e] = { X = X, up = up, stacks = stacks }
    return up, stacks
end
local function inBelief(H, X)
    local VS, now = H.ns.VirtualState, H.ctl.now
    return function(key)
        return VS.Aura("player", X.aura[key].id, now) ~= nil
    end, function(key)
        local rec, n = VS.Aura("player", X.aura[key].id, now)
        return rec and n or 0
    end
end

local function aura(W, X, dst, key, n)
    local a = X.aura[key]
    W.applyAura(dst, a.id, a.duration, n or 1, a.max_stack)
end
local function drop(W, e, X, key) -- aura `key` off `e`, if up
    local id = X.aura[key].id
    if e.auras[id] then
        e.auras[id] = nil
        W.emit({ kind = "aura", dst = e, aura = id, stacks = 0, expires = 0, duration = 0 })
    end
end
local function unstack(W, e, X, key) -- one stack of `key` off `e`, its expiry kept
    local a = e.auras[X.aura[key].id]
    if a and a.stacks > 1 then
        a.stacks = a.stacks - 1
        W.emit({
            kind = "aura",
            dst = e,
            aura = X.aura[key].id,
            stacks = a.stacks,
            expires = a.expires,
            duration = a.duration,
        })
    elseif a then
        drop(W, e, X, key)
    end
end

-- The base cost of `key`'s highest rank instance `H`'s character knows (`ids`: its ranks, lowest first): before any aura
-- or Frost Channeling.
local function rankCost(key, ids, H)
    local c = COST[key] or 0
    if type(c) == "table" then
        local rank = #c
        for i = #ids, 1, -1 do
            if H.ctl.known[ids[i]] then
                rank = i
                break
            end
        end
        c = c[rank]
    end
    return c
end

-- The cost of `key`'s highest rank instance `H`'s character knows (`ids`: its ranks, lowest first), with our auras read
-- by `up` and `stacks`: Arcane Blast's from its charges, Clearcasting's free cast, Arcane Power's +30% (the truth the
-- cost modifiers are measured against).
local function costOf(key, ids, H, up, stacks)
    local c
    if key == "arcane_blast" then
        -- as the kit's spendBase: fraction x base to the nearest whole (wowsims e4ef929e54 rounds)
        c = math.floor(0.15 * (1 + stacks("arcane_blast")) * BASE + 0.5 + 1e-6)
    else
        c = rankCost(key, ids, H)
        if FROST_CHANNELING[key] then
            c = c * (1 - 0.05 * talentRank(H, T.frost_channeling))
        end
    end
    if (CLEARCAST[key] and up("clearcasting")) or (key == "arcane_missiles" and up("missile_barrage")) then
        return 0
    end
    if POWERED[key] and up("arcane_power") then
        c = c * 1.3
    end
    return c
end

-- The cast time of `key`: Presence of Mind instant, Heating Up's -25% a stack on Pyroblast, the talents' cuts.
local function castOf(key, H, up, stacks)
    local c = CAST[key]
    if not c or up("presence_of_mind") then
        return 0
    end
    if key == "pyroblast" then
        c = c * (1 - 0.25 * stacks("heating_up"))
    elseif key == "fireball" or key == "frostfire_bolt" or key == "arcane_wrath" then -- Accelerant (11069; wowsims)
        c = c - 0.1 * talentRank(H, T.improved_fireball)
    elseif key == "frostbolt" then
        c = c - 0.1 * talentRank(H, T.improved_frostbolt)
    end
    return c
end

-- A damage spell's hit and its procs (Missile Barrage, Heating Up, Clearcasting); Clearcasting spent first, Presence of
-- Mind by a spell with a cast time. `extra(W, e, X, H, landed, instant, dst)` after.
local function spell(key, extra)
    return {
        outcomes = "spell",
        effect = function(W, e, p, X, H)
            local up = onEntity(e, X)
            if CLEARCAST[key] and up("clearcasting") then
                drop(W, e, X, "clearcasting")
            end
            local instant = (p.cast or 0) == 0
            if CAST[key] then
                drop(W, e, X, "presence_of_mind")
            end
            unstack(W, e, X, "fingers_of_frost") -- spent at the cast, before this cast's own grant
            -- the class file's declared school; one declaring none: the fire set's 4, else arcane
            local school = H.Hekili.SCHOOL[H.Hekili.Class.abilities[key].school]
            local dst, castT = e.target, W.t
            local v = W.flight and FLIES[key]
            local function barrage() -- Missile Barrage rolls at the cast, a miss included (wowsims EV-0330, 427 logged Mages)
                local mb = BARRAGE[key] and 0.2 * talentRank(H, T.missile_barrage) * BARRAGE[key] or 0
                if mb > 0 and W.rng.chance(mb) then
                    aura(W, X, e, "missile_barrage")
                end
            end
            local function land()
                local hit = W.hit(
                    e,
                    dst,
                    AMOUNT[key],
                    school or (FIRE[key] and 4 or 64),
                    nil,
                    v and castT or nil,
                    v and true or nil
                )
                local landed, crit = hit.act == "WOUND", hit.flag == "CRITICAL"
                local fof = CHILL[key] and talentRank(H, T.fingers_of_frost) or 0
                if landed and fof > 0 and W.rng.chance(0.15) then -- the charges set to the rank's (1 / 2), refreshed
                    e.auras[X.aura.fingers_of_frost.id] = nil
                    aura(W, X, e, "fingers_of_frost", fof)
                end
                if not v then
                    barrage()
                end
                if landed then
                    local ac = talentRank(H, T.arcane_concentration)
                    if ac > 0 and W.t >= (e.clearcastingIcd or 0) and W.rng.chance(0.02 * ac) then
                        e.clearcastingIcd = W.t + 1 -- one 1 s ICD for every roll (upstream's row)
                        aura(W, X, e, "clearcasting")
                    end
                    local n = HEATING[key] and ((crit and 1 or 0) + (key == "fire_blast" and 1 or 0)) or 0
                    if n > 0 and talentRank(H, T.heating_up) > 0 then
                        aura(W, X, e, "heating_up", n)
                    end
                end
                if landed and DOT[key] then -- a recast's replaces it; W.dot's ticks never crit
                    W.dot(e, dst, DOT[key][1], DOT[key][2], DOT[key][3], 4, key)
                end
                -- Master of Elements (29074; wowsims talents_fire.go registerMasterOfElements): a Fire or Frost cast's
                -- crit returns 10% a rank of the spell's base cost (before Clearcasting, Frost Channeling and Arcane
                -- Power)
                local moe = talentRank(H, T.master_of_elements)
                if crit and moe > 0 and (FIRE[key] or FROST[key]) then
                    W.gain(e, 0.1 * moe * rankCost(key, p.ids, H))
                end
                if extra then
                    extra(W, e, X, H, landed, instant, dst)
                end
            end
            if v then -- the bolt flies: its hit or miss row and all a hit does come at the landing (LANDING-135)
                barrage()
                W.at(W.t + W.distance / v, function()
                    if not dst.dead then
                        land()
                    end
                end)
            else
                land()
            end
        end,
    }
end

local IMPROVED_SCORCH = { 0.33, 0.67, 1 }
local WAKE_OF_FIRE = { [0] = 0, 1, 2, 2 } -- Fire Blast's cooldown cut by rank (wowsims's; a third DB2 rank as the second)

local MISSILES_TIME = { 3, 4, 5, 5, 5, 5, 5, 5 } -- Arcane Missiles' channel by rank (DB2)

-- Each recommendable ability: `effect(W, e, p, X, H)` (a channel's at its start), `requires(W, e, X)`, `channel(H, ids,
-- up)` (a channel's { length, tick, effect }). A key missing here fails the loop.
M.MAP = {
    arcane_blast = spell("arcane_blast", function(W, e, X)
        local a, c = X.aura.arcane_blast, e.auras[X.aura.arcane_blast.id]
        -- a charge; the run ends 18 s after its first (wowsims arcane_charge.go)
        W.applyAura(e, a.id, c and c.expires - W.t or a.duration, 1, a.max_stack)
    end),
    arcane_wrath = spell("arcane_wrath"),
    -- Winter's Chill on the landed bolt (wowsims registerWinterChill; 5/5 is 100%: no roll, the kit's shortcut for fewer)
    frostbolt = spell("frostbolt", function(W, _, X, H, landed, _, dst)
        if landed and talentRank(H, T.winters_chill) > 0 then
            aura(W, X, dst, "winters_chill")
        end
    end),
    -- every Winter's Chill stack spent on the landed cone (wowsims consumeWintersChill)
    cone_of_cold = spell("cone_of_cold", function(W, e, X, _, landed)
        if landed then
            drop(W, e.target, X, "winters_chill")
        end
    end),
    -- on a Frozen target (a Fingers of Frost charge up as it is cast) a landed lance adds Winter's Chill
    ice_lance = (function()
        local frozen
        local m = spell("ice_lance", function(W, e, X, H, landed)
            if landed and frozen and talentRank(H, T.winters_chill) > 0 then
                aura(W, X, e.target, "winters_chill")
            end
        end)
        local effect = m.effect
        m.effect = function(W, e, p, X, H)
            frozen = onEntity(e, X)("fingers_of_frost")
            effect(W, e, p, X, H)
        end
        return m
    end)(),
    ice_barrier = {
        effect = function(W, e, _, X)
            aura(W, X, e, "ice_barrier")
            aura(W, X, e, "frigid_power")
        end,
    },
    -- every Frost-only cooldown of the kit's ends (wowsims cold_snap.go)
    cold_snap = {
        effect = function(W, e, _, _, H)
            for _, key in ipairs({ "cone_of_cold", "ice_barrier" }) do
                local a = H.Hekili.Class.abilities[key]
                local ids = { a.id }
                for _, id in ipairs(a.copy) do
                    ids[#ids + 1] = id
                end
                W.resetCooldown(e, key, ids)
            end
        end,
    },
    -- a channel of 8 s, a tick a second
    blizzard = {
        channel = function()
            return {
                length = 8,
                tick = 1,
                effect = function(W, e)
                    W.hit(e, e.target, AMOUNT.blizzard, 16, "spell")
                end,
            }
        end,
    },
    fireball = spell("fireball"),
    frostfire_bolt = spell("frostfire_bolt"),
    fire_blast = spell("fire_blast"),
    scorch = spell("scorch", function(W, e, X, H, landed)
        local r = talentRank(H, T.improved_scorch)
        if landed and r > 0 and W.rng.chance(IMPROVED_SCORCH[r] or 1) then
            aura(W, X, e.target, "fire_vulnerability")
        end
    end),
    pyroblast = spell("pyroblast", function(W, e, X, _, _, instant)
        if not instant then -- every stack spent, unless Presence of Mind made it instant (wowsims talents_fire.go)
            drop(W, e, X, "heating_up")
        end
    end),
    arcane_power = {
        effect = function(W, e, _, X)
            aura(W, X, e, "arcane_power")
        end,
    },
    presence_of_mind = {
        requires = function(_, e, X)
            return not onEntity(e, X)("presence_of_mind"), "already up"
        end,
        effect = function(W, e, _, X)
            aura(W, X, e, "presence_of_mind")
        end,
    },
    combustion = {
        requires = function(_, e, X)
            return not onEntity(e, X)("combustion"), "already up"
        end,
        effect = function(W, e, _, X)
            aura(W, X, e, "combustion")
        end,
    },
    counterspell = {
        requires = function()
            return false, "the mob casts nothing"
        end,
    },
    arcane_missiles = {
        effect = function(W, e, _, X, H)
            local up = onEntity(e, X)
            -- Clearcasting stays up when Missile Barrage pays for the cast (wowsims ef6fb99ee1); Barrage always drops
            if up("clearcasting") and not up("missile_barrage") then
                drop(W, e, X, "clearcasting")
            end
            drop(W, e, X, "missile_barrage")
            -- the channel start rolls Arcane Concentration too (53b0b6a80e), after the spend, at a sixth of the chance
            local ac = talentRank(H, T.arcane_concentration)
            if ac > 0 and W.t >= (e.clearcastingIcd or 0) and W.rng.chance(0.02 * ac * MISSILES_SHARE) then
                e.clearcastingIcd = W.t + 1
                aura(W, X, e, "clearcasting")
            end
        end,
        channel = function(H, ids, up)
            local rank = #MISSILES_TIME
            for i = #ids, 1, -1 do
                if H.ctl.known[ids[i]] then
                    rank = i
                    break
                end
            end
            local half, X = up("missile_barrage") and 0.5 or 1, classData(H)
            return {
                length = MISSILES_TIME[rank] * half,
                tick = half,
                effect = function(W, e)
                    -- each missile rolls its own hit; a landed one spends a Fingers of Frost charge
                    if W.hit(e, e.target, AMOUNT.arcane_missiles, 64, "spell").act == "WOUND" then
                        unstack(W, e, X, "fingers_of_frost")
                        -- each landed missile rolls a sixth of Arcane Concentration under the row's 1 s ICD (ef6fb99ee1, 5ad9515c15)
                        local ac = talentRank(H, T.arcane_concentration)
                        if ac > 0 and W.t >= (e.clearcastingIcd or 0) and W.rng.chance(0.02 * ac * MISSILES_SHARE) then
                            e.clearcastingIcd = W.t + 1
                            aura(W, X, e, "clearcasting")
                        end
                    end
                end,
            }
        end,
    },
    evocation = {
        effect = function(W, e, _, X) -- its buff for the channel (the replay's from the log)
            aura(W, X, e, "evocation")
        end,
        channel = function()
            -- its mana is the regen's while the aura is up (FSR's 12051 entry), not a tick's
            return { length = 8, tick = 1 }
        end,
    },
}
-- (L1808) the defensive key casts the same spell
M.MAP.ice_barrier_defensive = M.MAP.ice_barrier

-- The book ranks (Fireball 12, Frostbolt 11, Arcane Missiles 8, DB2 level 56-60) no trainer teaches: wowsims/forever's
-- Mage registers the last trainer rank (sim/mage/fireball.go:11-12, frostbolt.go:11-12, arcane_missiles.go:11-12; its
-- logs cast 10151, 10181 and 10212), so the worlds' character has not learned them.
local BOOK = { [25306] = true, [25304] = true, [25345] = true }

-- The ranges in yards (DB2 70707 SpellMisc.RangeIndex -> SpellRange, every rank alike): GetSpellInfo's, so a travelling
-- cast's flight window (Events/Tickets.lua: max range / velocity) is the client's, not the fake's 5 yd default.
-- Medium-Long 0-35, Medium 0-30, Short 0-20 (Fire Blast), Self Only 0 (no range check).
local RANGE = { fire_blast = { 0, 20 } }
for _, key in ipairs({ "fireball", "frostfire_bolt", "pyroblast" }) do
    RANGE[key] = { 0, 35 }
end
for _, key in ipairs({
    "arcane_blast",
    "arcane_missiles",
    "arcane_wrath",
    "blizzard",
    "counterspell",
    "frost_blast", -- 1326053: DB2 70707 RangeIndex 4, Medium 0-30 (as Frostbolt's); not in the pin
    "frostbolt",
    "ice_lance",
    "scorch",
}) do
    RANGE[key] = { 0, 30 }
end
for _, key in ipairs({
    "arcane_power",
    "cold_snap",
    "combustion",
    "cone_of_cold",
    "evocation",
    "ice_barrier",
    "presence_of_mind",
}) do
    RANGE[key] = { 0, 0 }
end

local function content(name)
    local P = PACKS[name]
    local C = { PACK = P.pack, SPEC = P.spec, IDS = {} }
    local MAX = P.max
    -- { spirit part, the part that continues }; Evocation (12051): spirit x 16, all of it while casting
    local FSR = {
        SPIRIT * (1 - P.casting),
        SPIRIT * P.casting,
        share = P.casting,
        auras = { [12051] = { spirit = 16, share = 1 } },
    }

    function C.character()
        local w = class()
        local known = {}
        for _, key in ipairs(P.kit) do
            local a = assert(w.abilities[key], key)
            local ids = { a.id }
            for _, id in ipairs(type(a.copy) == "table" and a.copy or { a.copy }) do
                ids[#ids + 1] = not BOOK[id] and id or nil
            end
            C.IDS[key] = ids
            for _, id in ipairs(ids) do
                known[#known + 1] = id
            end
        end
        local ranges = {}
        for key, r in pairs(RANGE) do -- every ability's ranks, known or not (the client's spell data)
            local a = w.abilities[key]
            if a then
                for _, id in ipairs({ a.id, unpack(type(a.copy) == "table" and a.copy or { a.copy }) }) do
                    ranges[id] = r
                end
            end
        end
        return {
            class = "MAGE",
            classID = M.CLASS_ID,
            specID = M.CLIENT_SPEC,
            level = 60,
            known = known,
            talents = P.talents,
            power = { type = MANA, token = "MANA", max = MAX },
            speed = { 3.0 },
            ranges = ranges,
        }
    end

    -- Level 60 against a level 60 mob in range, the pack's mana full and under the five-second rule. Neither side dies
    -- (hunter_world's reason: a kill ends the loop before the client sees it).
    local function hooks(W, us)
        us.health, us.healthMax = 1e9, 1e9
        W.flight = P.flight
    end
    C.WORLD = {
        level = 60,
        canParry = false, -- mages never parry (wowsims's CanParry)
        weapons = { { 40, 70, 3.0 } },
        max = MAX,
        fsr = { [MANA] = FSR },
        power = MAX,
        mobHealth = 1e9,
        distance = P.distance or 25, -- a caster's range: no melee swings of ours
        script = hooks,
        -- every wowsims export pre-buffs Mage Armor (defaultMageArmor, 30 min): up before the pull, as a player's is,
        -- so the share's read at the combat start sees it
        buffs = { { 22783, 1800 } },
    }

    -- No other power read (mana is secret in combat).
    C.OBSERVE = { powerTokens = { [MANA] = "MANA" } }

    -- No power is swing-paid.
    function C.gain()
        return 0
    end

    --- The resolved press of `key` from instance `H` (the oracle's: its state is true): the highest known rank's ID
    --- and every known rank's, the cost, the cooldown, GCD and cast time on the true state, the mapping's effects. Raises
    --- "unmapped key".
    function C.resolve(key, H, e)
        local m = M.MAP[key]
        if not m then
            error("unmapped key " .. tostring(key), 2)
        end
        local a = H.Hekili.Class.abilities[key]
        local X = classData(H)
        local S = H.Hekili.State
        local VS = H.ns.VirtualState
        local ids = C.IDS[key]
        if not ids then -- a key the world's kit lacks: every rank the class registers
            ids = { a.id }
            for _, id in ipairs(type(a.copy) == "table" and a.copy or { a.copy }) do
                ids[#ids + 1] = id
            end
        end
        local up, stacks = inBelief(H, X)
        if e then -- the press is priced on the world's own auras (HARNESS-2, T3): the oracle's belief may lag them
            up, stacks = onEntity(e, X)
        end
        local p = {
            spell = VS.KnownID(a.id),
            ids = ids,
            cost = costOf(key, ids, H, up, stacks),
            pt = MANA,
            cooldown = key == "fire_blast" and 8 - WAKE_OF_FIRE[talentRank(H, T.wake_of_fire)]
                or tonumber(a.cooldown)
                or S.action[key].cooldown
                or 0,
            gcd = GCD[a.gcd or "spell"],
            offGcd = a.gcd == "off",
            cast = castOf(key, H, up, stacks),
            refund = world.refundOf(H.Hekili.Class, key),
            outcomes = m.outcomes,
        }
        if m.channel then
            p.channel = m.channel(H, ids, up)
        end
        if p.cast > 0 then -- a cast bar pays at its landing with the world's auras then (owner, L1383); checked at `cost`
            p.price = function(W, e)
                return costOf(key, ids, H, onEntity(e, X))
            end
        end
        if m.requires then
            p.requires = function(W, e)
                return m.requires(W, e, X)
            end
        end
        p.effect = function(W, e)
            if m.effect then
                m.effect(W, e, p, X, H)
            end
        end
        return p
    end

    --- The client's usability answers for every known rank of every pressable kit ability: unusable (not for power)
    --- when the mapping's requirement fails in the true world, else usable when mana covers the cost, short when not.
    function C.usable(H)
        local out = {}
        local X = classData(H)
        for key, m in pairs(M.MAP) do
            if H.Hekili.Class.abilities[key] and C.IDS[key] then
                local ids = C.IDS[key]
                local function answer(W, e, power)
                    if m.requires and not m.requires(W, e, X) then
                        return false, false
                    end
                    local cost = costOf(key, ids, H, onEntity(e, X))
                    return power >= cost, power < cost
                end
                for _, id in ipairs(ids) do
                    out[#out + 1] = { id, answer }
                end
            end
        end
        table.sort(out, function(x, y)
            return x[1] < y[1]
        end)
        return out
    end

    --- The debuffs whose uptime the loop reports and self-checks: { { key, auraID } } from instance `H`.
    function C.uptime(H)
        local out = {}
        for _, key in ipairs(P.uptime) do
            out[#out + 1] = { key, H.Hekili.Class.auras[key].id }
        end
        return out
    end

    return C
end

M.Arcane = content("Arcane")
M.ArcaneFire = content("ArcaneFire")
M.Fire = content("Fire")
M.Frostfire = content("Frostfire")
M.Frost = content("Frost")
M.FrostMed = content("FrostMed")

return M
