-- Hekili_Paladin/Paladin.lua
-- The Forever Paladin (Protection, Retribution and an idle Holy, one spec a talent tree: Hekili:NewClass): the Paladin
-- kit with Forever's spell data (ranks, costs, cooldowns, cast times and durations from the Forever DB2 at build
-- 1.60.1.70338, wowdb; a cost percentage there is a fraction of the believed maximum, as the Druid's), the seals as
-- player auras (one at a time: a seal's `now` takes the others down), Twist of Light's Echoes, Swift
-- Judgement, Holy Shield's charges spent by blocks on us (`consumedBy`), Hammer of Wrath through the target health
-- gate, mana under the five-second rule (`fsr`), and the default priorities (the wowsims.com packs, translated from
-- wowsims/forever's APLs by tools/wowsims/; no in-game check yet). Research: the class-completion research §3.
-- Judgement does not consume the seal (wowsims/forever judgement.go and the DB2 tooltip); the in-game checkpoint asks.
-- Talents: the DB2's 44 Classic nodes and the Forever-only ones this file reads; a modifier is rank 1's value x the
-- rank, floored at 0, except where the DB2 holds the full-rank value on rank 1 (Benediction, Holy Conduit: each one's
-- comment).
-- The seven seals (Justice, Light and Wisdom too), Judgement's debuff on the target (modelled from the cast, not
-- refreshed by our hits), Templar's Bulwark and Forbearance, and the own procs the Cooldown Manager follows are
-- registered; the Justice sets' 5-piece bonuses read as set_bonus.
-- Unmodelled: Seal of Fury's absorb (the same spell id as the seal, tagged: no id of its own), the seals' attack
-- speed and per-hit effects, Reckoning's and Vengeance's gains (our own hits and crits are unseen), the Echoes'
-- gains (the belief holds them from the aura read).
-- Credits: Hekili (registration API and pack format; `mainhand_remains` follows Hekili's Classic Warrior profile,
-- origin/classic:Classic/Warrior.lua, as Hekili_Warrior/Warrior.lua has it). wowsims/forever (MIT,
-- ui/specs/paladin/*/apls/*.apl.json and sim/paladin/) is the reference for the priorities and the seal, Echo,
-- Judgement and Holy Shield rules; no code is copied.

local Facade = Hekili.Client
local UnitClassBase, IsSpellUsable = Facade.UnitClassBase, Facade.C_Spell.IsSpellUsable
local L = Hekili:GetLocale("Hekili_Paladin")

if UnitClassBase("player") ~= "PALADIN" then
    return
end

local state = Hekili.State
local max = math.max

-- The class kit and one spec a talent tree (ids the core's: Holy 100021, unsupported; Protection 100022, Retribution
-- 100023; the client's one pseudo-spec, 1486, only keys the legacy profile the core migrates). Icons: the DB2 tabs'.
local spec = Hekili:NewClass("PALADIN", {
    specs = {
        { key = "holy", name = L["Holy"], tree = 1, icon = 135920, role = "healer", unsupported = true },
        {
            key = "protection",
            name = L["Protection"],
            tree = 2,
            icon = 135893,
            role = "tank",
            package = "Protection (wowsims.com)",
            settingsPage = true,
        },
        {
            key = "retribution",
            name = L["Retribution"],
            tree = 3,
            icon = 135873,
            role = "attack",
            package = "Retribution (wowsims.com)",
            movement = true, -- the pack reads toggle.movement: the opener's move reaches the Judgement chain (R5/R12)
            settingsPage = true,
        },
    },
})
if not spec then
    return
end

-- Rank IDs, lowest first (the DB2's), and each rank's mana cost where it is flat.
local SEAL_OF_COMMAND = { 20375, 20915, 20918, 20919, 20920 }
local SEAL_OF_COMMAND_COST = { 65, 110, 140, 180, 210 }
local SEAL_OF_RIGHTEOUSNESS = { 20154, 21084, 20287, 20288, 20289, 20290, 20291, 20292, 20293 }
local SEAL_OF_RIGHTEOUSNESS_COST = { 20, 20, 40, 60, 90, 120, 140, 170, 200 }
local SEAL_OF_THE_CRUSADER = { 21082, 20162, 20305, 20306, 20307, 20308 }
local SEAL_OF_THE_CRUSADER_COST = { 25, 40, 65, 90, 125, 160 }
local SEAL_OF_FURY = { 1311649, 1311656, 20163, 20419, 20421, 20422, 20423 } -- Forever's; ranks 1-2 Forever-only
local SEAL_OF_FURY_COST = { 40, 60, 90, 120, 140, 170, 200 }
-- The other three seals (wowsims's data, the pin's spells_auto_gen: Justice 13% of the base mana, Light and Wisdom flat).
local SEAL_OF_JUSTICE = { 20164 }
local SEAL_OF_JUSTICE_COST = { 0.13 }
local SEAL_OF_LIGHT = { 20165, 20347, 20348, 20349 }
local SEAL_OF_LIGHT_COST = { 110, 140, 180, 210 }
local SEAL_OF_WISDOM = { 20166, 20356, 20357 }
local SEAL_OF_WISDOM_COST = { 135, 170, 200 }
local BASE_MANA = 1512 -- a fraction cost is of base mana (wowsims's ExtraClassBaseStats, level 60; Spec.lua)
local HAMMER_OF_WRATH = { 24275, 24274, 24239 }
local HAMMER_OF_WRATH_COST = { 295, 360, 425 }
local HOLY_STRIKE = { 679, 678, 1866, 680, 2495, 5569, 10332, 10333 }
local HOLY_STRIKE_COST = { 5, 9, 12, 14, 16, 17, 19, 20 }
local CONSECRATION = { 26573, 20116, 20922, 20923, 20924 }
local CONSECRATION_COST = { 135, 235, 320, 435, 565 }
-- The Undead/Demon ranks, then the ranks that hit any target (Retribution skill line); the highest known is cast.
local EXORCISM = { 879, 5614, 5615, 10312, 10313, 10314, 415068, 415069, 415070, 415071, 415072, 415073 }
local EXORCISM_ANY = 7 -- 415068's place in EXORCISM: the first rank that hits any target
local UNDEAD_DEMON = { "undead", "demon" }
local ANY_TYPE = { "any" } -- usable_on: a living attackable target of any type
local EXORCISM_COST = { 85, 135, 180, 235, 285, 345, 85, 135, 180, 235, 285, 345 }
local HOLY_SHOCK = { 1311606, 20473, 20929, 20930 } -- rank 1 Forever-only
local HOLY_SHOCK_COST = { 160, 225, 275, 325 }
-- Four ranks, from the owner's in-game tooltips (2026-11-06; in game beats wowsims and the DB2): 100 / 150 / 195 / 240
-- mana, learned at 30 / 40 / 50 / 60. Rank 4 (1239570, build 70755) is in wowsims after our pin (041cd46cec); DB2
-- 70707's three-rank 150 / 195 / 240 ladder at 40 / 50 / 60 lacks it.
local HOLY_SHIELD = { 20925, 20927, 20928, 1239570 }
local HOLY_SHIELD_COST = { 100, 150, 195, 240 }
local RETRIBUTION_AURA = { 7294, 10298, 10299, 10300, 10301 }
-- The other auras (SET-D2: the Assigned aura choice casts them; the ranks of the auras below, wowsims's AURA_SPELLS tops)
local DEVOTION_AURA = { 465, 10290, 643, 10291, 1032, 10292, 10293 }
local CONCENTRATION_AURA = { 19746 }
local FIRE_RESISTANCE_AURA = { 19891, 19899, 19900 }
local FROST_RESISTANCE_AURA = { 19888, 19897, 19898 }
local SHADOW_RESISTANCE_AURA = { 19876, 19895, 19896 }
-- Lane A (coverage; the pin's sim/paladin/spell_data_auto_gen.go ladders, costs and cooldowns from its spells_auto_gen.go).
local HOLY_LIGHT = { 635, 639, 647, 1026, 1042, 3472, 10328, 10329, 25292 }
local HOLY_LIGHT_COST = { 35, 60, 110, 190, 275, 365, 465, 580, 660 }
local FLASH_OF_LIGHT = { 19750, 19939, 19940, 19941, 19942, 19943 }
local FLASH_OF_LIGHT_COST = { 35, 50, 70, 90, 115, 140 }
local LAY_ON_HANDS = { 633, 2800, 10310 }
local HOLY_WRATH = { 2812, 10318 }
local HOLY_WRATH_COST = { 645, 805 }
local HAMMER_OF_JUSTICE = { 853, 5588, 5589, 10308 }
local HAMMER_OF_JUSTICE_COST = { 30, 50, 75, 100 }
local BLESSING_OF_PROTECTION = { 1022, 5599, 10278 }
local BLESSING_OF_PROTECTION_COST = { 25, 45, 0.07 } -- rank 3 is 7% of base mana
local BLESSING_OF_SACRIFICE = { 6940, 20729 }
local BLESSING_OF_SACRIFICE_COST = { 80, 100 }
local DIVINE_SHIELD = { 642, 1020 }
local DIVINE_SHIELD_COST = { 75, 110 }
local DIVINE_PROTECTION = { 498, 5573 }
local DIVINE_PROTECTION_COST = { 15, 35 }
-- Turn Evil (talent 1328370) overrides the three Turn Undead ranks with its own (1328374, 1328373, 1328372: same costs)
local TURN_UNDEAD = { 2878, 5627, 10326, 1328374, 1328373, 1328372 }
local TURN_UNDEAD_COST = { 35, 50, 75, 35, 50, 75 }
local LIGHTS_VIGIL = { 1310911, 1311590, 1311595 }
local LIGHTS_VIGIL_COST = { 730, 1000, 1340 }
local RIGHTEOUS_FURY = { 25780, 407627 } -- 407627: the rune's (D4: registered, inert unless learned)

local function rest(ids)
    local out = {}
    for i = 2, #ids do
        out[#out + 1] = ids[i]
    end
    return out
end

-- The highest known rank of a rank list, from the belief's spellbook: the same answer in the sim's `state`
-- environment and in a `now` handler's (event-facade spec §12a).
local knownRank = state.knownRank

local function knows(ids)
    return function()
        return knownRank(ids) > 0
    end
end

local function byRank(values, ids)
    return values[knownRank(ids)] or values[1]
end

-- Usable now, or only short of mana, by the plain read (Hammer of Wrath's health gate).
local function reactive(ids)
    local r = knownRank(ids)
    if r == 0 then
        return false
    end
    local usable, noMana = IsSpellUsable(ids[r])
    return usable == true or noMana == true
end

-- The seals. Unsealed Wrath's Echoes (hotfix 113554; the talent keeps Twist of Light's 1310735) come from our landed
-- hits, not the seal swap: the `unsealed_wrath` reaction (below) stores them.
local SEALS = {
    "seal_of_command",
    "seal_of_righteousness",
    "seal_of_the_crusader",
    "seal_of_fury",
    "seal_of_justice",
    "seal_of_light",
    "seal_of_wisdom",
}

-- A seal cast's effect (the `now` and the `handler`, two closures so each gets its own environment): the other seal up
-- goes down.
local function sealCast(key)
    return function()
        for i = 1, #SEALS do
            local other = SEALS[i]
            if other ~= key and buff[other].up then
                removeBuff(other)
            end
        end
        applyBuff(key)
    end
end

-- Benediction (20101 aura 108 misc 14, the cost, base -10 on the rank-1 spell only; its class mask covers every cost
-- here but Hammer of Wrath's): 2% less a rank (wowsims's log of the 5/5 build: Seal of Command 151.2 = 210 x 0.8 x 0.9,
-- Holy Strike 18). Written out in each cost: a cost function runs in the state's environment, a helper would not.
-- Holy Conduit (1237268 aura 108 misc 14, base -40 on Consecration's, Hammer of Wrath's and Exorcism's class mask
-- bits; 2 ranks in wowsims's tree): 20% less a rank (wowsims's log of the 2/2 build: Consecration 339 of 565).
local function conduitCost(costs, ids)
    return function()
        return byRank(costs, ids) * (1 - 0.2 * talent.holy_conduit.rank) * (1 - 0.02 * talent.benediction.rank)
    end
end

-- The seals' multiplier (Unsealed Wrath has no cost cut since hotfix 113554), given the caller's `talent` (the state's:
-- a cost function runs in the state's environment, this helper in the file's).
local function sealMult(t)
    return 1 - 0.02 * t.benediction.rank
end

local function sealCost(costs, ids)
    return function()
        local c = byRank(costs, ids)
        return c < 1 and c or c * sealMult(talent) -- a percent of base: its cut is the cost modifier below
    end
end

local function seal(key, ids, costs)
    return {
        id = ids[1],
        copy = rest(ids),
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = sealCost(costs, ids),
        spendType = "mana",

        startsCombat = false,
        known = knows(ids),

        now = sealCast(key),
        handler = sealCast(key),
    }
end

-- A self-buff with no other effect (the auras, Righteous Fury, Divine Favor).
local function selfBuff(key, ids, extra)
    local a = {
        id = ids[1],
        copy = #ids > 1 and rest(ids) or nil,
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        startsCombat = false,
        known = knows(ids),

        now = function()
            applyBuff(key)
        end,
        handler = function()
            applyBuff(key)
        end,
    }
    for k, v in pairs(extra or {}) do
        a[k] = v
    end
    return a
end

-- Reverence (1310899): 15/30% of the spirit regen while casting by rank (wowsims's curve, e5a9cd2a2d: 2 ranks).
local REVERENCE = { 0.15, 0.3 }

-- The five-second rule (C3): spirit and mp5 regen per second, the declared starting point the out-of-combat read and
-- the in-combat calibration replace, as wowsims's a4bb3482df logs measure them at 60: Retribution 32.52 spirit + 14.40
-- casting = 46.92 outside (the buffs' mp5 in the casting part; no Reverence in its build since a4bb, was 11.9 + 5.1),
-- Protection 0 while casting and 16.5 outside. Forever's Spirit regen is `6.25 + Spirit/8` a second for every class
-- (wowsims mana.go:75-76), not Classic's formula. Holy Shock known (the Holy Shock build, a Retribution spec on its own
-- gear): its own a4bb3482df log, 5.236 a 0.1 s tick outside, 1.984 casting: 32.52 spirit + 19.84 casting (was 17.59 /
-- 7.54).
-- state.spec: the functions run in the state's environment (the file's `spec` is the class). The core resolves them
-- at the build, before its talent walk, so the Holy Shock build is told by the spellbook (knownRank), not talent.*.
spec:RegisterResource(Enum.PowerType.Mana, nil, nil, {
    fsr = {
        spirit = function()
            if state.spec.retribution and knownRank(HOLY_SHOCK) > 0 then
                return 32.52
            end
            return state.spec.retribution and 32.52 or 16.5
        end,
        mp5 = function()
            if state.spec.retribution and knownRank(HOLY_SHOCK) > 0 then
                return 19.84
            end
            return state.spec.retribution and 14.4 or 0
        end,
        share = function() -- Reverence's rank (the belief reads it after its talent walk), never the spec
            return REVERENCE[talent.reverence.rank] or 0
        end,
    },
    base = BASE_MANA,
    rest = "max", -- mana rests full out of combat
})

-- Talents: { talent tree (1 Holy, 2 Protection, 3 Retribution: the dominant tree picks the spec), rank 1's spell, max
-- rank }: Forever's tree as wowsims/forever's ui/sim/talents/trees/paladin.json lists it (tools/wowsims/talents.lua
-- writes it; tests/Forever/talent_trees_spec.lua checks it and the spec detection over it). A key is Classic's where the
-- talent exists there (code reads `talent.<key>.rank`), else the snake_case of the node's name.
spec:RegisterTalents({
    -- Holy (tree 1)
    spiritual_focus = { 1, 20205, 5 },
    divine_strength = { 1, 20262, 5 },
    healing_light = { 1, 20237, 3 },
    reverence = { 1, 1310899, 2 },
    improved_seals = { 1, 20224, 5 },
    purifying_power = { 1, 429144, 2 },
    divine_favor = { 1, 20216, 1 },
    illumination = { 1, 20210, 5 },
    holy_conduit = { 1, 1237268, 2 },
    divine_precision = { 1, 1310904, 2 },
    infusion_of_light = { 1, 426065, 2 },
    oath_of_light = { 1, 1328548, 1 },
    consecrated_ground = { 1, 1310905, 2 },
    holy_shock = { 1, 1311606, 1 },
    boundless_light = { 1, 1328550, 2 },
    holy_power_talent = { 1, 5923, 5 },
    lights_vigil = { 1, 1310911, 1 },
    -- Protection (tree 2)
    divine_intellect = { 2, 20257, 5 },
    redoubt = { 2, 20127, 5 },
    precision = { 2, 20189, 3 },
    guardians_favor = { 2, 20174, 2 },
    sacred_duty = { 2, 1224697, 2 },
    templars_bulwark = { 2, 1311015, 1 },
    improved_hammer_of_justice = { 2, 20487, 3 },
    shield_specialization = { 2, 20150, 2 },
    toughness = { 2, 20143, 5 },
    swift_judgement = { 2, 1310994, 1 },
    improved_righteous_fury = { 2, 20468, 3 },
    anticipation = { 2, 20096, 5 },
    stoicism = { 2, 1328546, 2 },
    holy_shield = { 2, 20925, 1 },
    reckoning = { 2, 20177, 5 },
    iron_creed = { 2, 1311034, 3 },
    shieldsworn = { 2, 1328544, 1 }, -- hotfix 113554
    -- Retribution (tree 3)
    deflection = { 3, 20060, 5 },
    benediction = { 3, 20101, 5 },
    improved_judgement = { 3, 25956, 2 },
    conviction = { 3, 20117, 3 },
    sanctified_judgement = { 3, 1311074, 3 },
    vindication = { 3, 9452, 3 },
    unyielding_faith = { 3, 9453, 2 },
    seal_of_command = { 3, 20375, 1 },
    pursuit_of_justice = { 3, 26022, 2 },
    eye_for_an_eye = { 3, 9799, 2 },
    sacred_arbiter = { 3, 1311087, 1 },
    two_handed_weapon_specialization = { 3, 20111, 3 },
    turn_evil = { 3, 1328370, 2 },
    repentance = { 3, 20066, 1 },
    vengeance = { 3, 20049, 3 },
    champion_of_the_light = { 3, 1311084, 5 }, -- hotfix 113554 (replaces Instrument of Law)
    twist_of_light = { 3, 1310735, 1 },
})

-- The Justice sets (wowsims item_sets.go; the item ids the pin's db.json ships, four pieces each so far): only the
-- 5-piece bonuses move a recommendation's timing (a hidden aura each, read through set_bonus); the 2- and 4-piece
-- bonuses are stats, nothing the belief models.
-- Benediction's -2% a rank and Purifying Power's -10% a rank on the percent-of-base costs (Seal of Justice, Cleanse,
-- Purify, Judgement, Blessing of Freedom, Righteous Fury): each cost is rounded whole, then cut unrounded (wowsims mana.go
-- newManaCost, then spell.go ApplyCostModifiers; L1793 item 1). The flat costs take theirs in their own function.
spec:RegisterCostMod({
    talent = "benediction",
    pct = { -0.02, -0.04, -0.06, -0.08, -0.1 },
    spells = { 20164, 4987, 1152, 20271, 1044, 25780 },
})
spec:RegisterCostMod({
    talent = "purifying_power",
    pct = { -0.1, -0.2 },
    spells = { 4987, 1152 },
})
spec:RegisterGear("justice_battlegear", 273908, 273909, 273910, 273911)
spec:RegisterGear("justice_armor", 273912, 273913, 273914, 273915)
spec:RegisterGear("justice_battleplate", 273916, 273917, 273918, 273919)
spec:RegisterSetBonus("justice_battlegear_5pc", 1301702)
spec:RegisterSetBonus("justice_armor_5pc", 1301694)
spec:RegisterSetBonus("justice_battleplate_5pc", 1301697)

spec:RegisterAuras({
    justice_battlegear_5pc = { id = 1301702, duration = 3600, max_stack = 1 },
    justice_armor_5pc = { id = 1301694, duration = 3600, max_stack = 1 },
    justice_battleplate_5pc = { id = 1301697, duration = 3600, max_stack = 1 },
    -- The seals are one family (L727): the Cooldown Manager's Seals entry says a seal is up or none is, our last seal
    -- cast says which.
    seal_of_command = { id = 20375, copy = rest(SEAL_OF_COMMAND), duration = 30, max_stack = 1, family = "seals" },
    seal_of_righteousness = {
        id = 20154,
        copy = rest(SEAL_OF_RIGHTEOUSNESS),
        duration = 30,
        max_stack = 1,
        family = "seals",
    },
    seal_of_the_crusader = {
        id = 21082,
        copy = rest(SEAL_OF_THE_CRUSADER),
        duration = 30,
        max_stack = 1,
        family = "seals",
    },
    seal_of_fury = { id = 1311649, copy = rest(SEAL_OF_FURY), duration = 30, max_stack = 1, family = "seals" },
    -- Unsealed Wrath's Echoes (hotfix 113554 rows: 15 s, 3 stacks): each landed white swing stores a stack of the
    -- active seal's; a swing under another seal spends them (the `unsealed_wrath` reaction, below).
    echo_of_command = { id = 1311703, duration = 15, max_stack = 3, reapplies = true },
    echo_of_righteousness = { id = 1311704, duration = 15, max_stack = 3, reapplies = true },
    echo_of_fury = { id = 1311701, duration = 15, max_stack = 3, reapplies = true },
    echo_of_justice = { id = 1311705, duration = 15, max_stack = 3, reapplies = true },
    echo_of_light = { id = 1328198, duration = 15, max_stack = 3, reapplies = true },
    echo_of_wisdom = { id = 1328206, duration = 15, max_stack = 3, reapplies = true },
    seal_of_justice = { id = 20164, duration = 30, max_stack = 1, family = "seals" },
    seal_of_light = { id = 20165, copy = rest(SEAL_OF_LIGHT), duration = 30, max_stack = 1, family = "seals" },
    seal_of_wisdom = { id = 20166, copy = rest(SEAL_OF_WISDOM), duration = 30, max_stack = 1, family = "seals" },
    -- Holy Shield: +30% block for 10 s, 4 charges (DB2 ProcCharges), each block or partial block on us spending one.
    holy_shield = {
        id = 20925,
        copy = rest(HOLY_SHIELD),
        duration = 10,
        max_stack = 4,
        consumedBy = { BLOCK = true, BLOCKED = true },
    },
    righteous_fury = { id = 25780, copy = { 407627 }, duration = 1800, max_stack = 1 },
    retribution_aura = { id = 7294, copy = rest(RETRIBUTION_AURA), duration = 3600, max_stack = 1 },
    divine_favor = { id = 20216, duration = 3600, max_stack = 1 },
    -- Consecration's area aura on the target (1280353, DB2: 0.6 s on area enemies, refreshed by each 1 s tick; the one
    -- the client and wowsims's log show; 1310905 "Consecrated Ground" targets the caster): its 8 s and the 0.6 s tail
    -- (wowsims consecration.go), modelled from our cast (target auras are unreadable in combat).
    consecrated_ground = { id = 1280353, duration = 8.6, max_stack = 1 },

    -- Judgement's debuffs on the target (B4; wowsims judgement.go, buffs/paladin.go): 40 s (Justice's 10 s, Fury's taunt
    -- 3 s), refreshed by our landed white swings and Windfury Totem's strike, not by Holy Strike, Seal of Command or the
    -- judgements (wowsims 016f21f4cc, EV-0117; unmodelled: Judgement itself recasts every cooldown).
    judgement_of_the_crusader = {
        id = 20188,
        copy = { 20300, 20301, 20302, 20303, 21183 },
        duration = 40,
        max_stack = 1,
    },
    judgement_of_light = { id = 20185, copy = { 20344, 20345, 20346 }, duration = 40, max_stack = 1 },
    judgement_of_wisdom = { id = 20186, copy = { 20354, 20355 }, duration = 40, max_stack = 1 },
    judgement_of_justice = { id = 20184, duration = 10, max_stack = 1 },
    judgement_of_fury = { id = 20232, duration = 3, max_stack = 1 },
    -- Vindication's debuff on the target (B5, wowsims talents_retribution.go:82-121: -AP, 30 s, a proc: observed only).
    vindication = { id = 440667, duration = 30, max_stack = 1, reapplies = true },

    -- Templar's Bulwark's absorb (B2, 8 s) and the Forbearance it brings (60 s less Sacred Duty's 5 s a rank).
    templars_bulwark = { id = 1311015, duration = 8, max_stack = 1 },
    forbearance = { id = 25771, duration = 60, max_stack = 1 },

    -- Own procs (B3; no priority reads them, the Cooldown Manager follows their presence): Vengeance 5 stacks 30 s, a
    -- landed crit; Redoubt 5 charges 10 s, one a block; Reckoning's stored extra attacks (4, until the next swing).
    vengeance = { id = 20050, duration = 30, max_stack = 5, reapplies = true },
    -- (the Cooldown Manager's items link the talents' own IDs too: 20127, 20177)
    redoubt = {
        reapplies = true, -- L451: it comes back on its own
        id = 20128,
        copy = { 20127 },
        duration = 10,
        max_stack = 5,
        consumedBy = { BLOCK = true, BLOCKED = true },
    },
    reckoning = { id = 1326084, copy = { 20177 }, duration = 3600, max_stack = 4, reapplies = true },
    -- Iron Creed's 6 s (-2/4/6% damage taken, a Holy Strike under Righteous Fury) and Shieldsworn's spell block (6 s, every
    -- Holy Strike with a shield, landed or avoided: wowsims 61607b27d7): modelled from our Holy Strikes, neither has a Cooldown Manager item.
    iron_creed = { id = 1311033, copy = { 440668 }, duration = 6, max_stack = 1 }, -- 440668: the ID the Cooldown Manager links
    shieldsworn_block = { id = 1328551, duration = 6, max_stack = 1 },

    -- The Paladin auras (B6, one up at a time), Consecration's ranks (B7: wowsims registers each rank's dot; the Cooldown
    -- Manager's item links the five and 1280345-1280349 as a self aura: needs in-game check which unit shows it), the
    -- Holy-only auras (B8, Holy is unsupported) and the blessings (item 200215 etc.: our own casts, no priority reads them).
    devotion_aura = { id = 465, copy = { 10290, 643, 10291, 1032, 10292, 10293 }, duration = 3600, max_stack = 1 },
    concentration_aura = { id = 19746, duration = 3600, max_stack = 1 },
    fire_resistance_aura = { id = 19891, copy = { 19899, 19900 }, duration = 3600, max_stack = 1 },
    frost_resistance_aura = { id = 19888, copy = { 19897, 19898 }, duration = 3600, max_stack = 1 },
    shadow_resistance_aura = { id = 19876, copy = { 19895, 19896 }, duration = 3600, max_stack = 1 },
    consecration = {
        id = 26573,
        copy = { 20116, 20922, 20923, 20924, 1280345, 1280346, 1280347, 1280348, 1280349 },
        duration = 8,
        max_stack = 1,
    },
    -- L451: wowsims ab0f00e4fc talents_holy.go applyInfusionOfLight: a Holy Shock or Flash of Light crit
    infusion_of_light = { id = 437063, duration = 15, max_stack = 1, reapplies = true },
    lights_vigil = { id = 1310909, copy = { 1311593, 1311597 }, duration = 30, max_stack = 1 },
    lights_vigil_target = { id = 1310910, copy = { 1311594, 1311599 }, duration = 30, max_stack = 1 },
    oath_of_light = { id = 1328548, duration = 300, max_stack = 1 },
    blessing_of_might = {
        id = 19740,
        copy = { 19834, 19835, 19836, 19837, 19838, 25291, 25782, 25916 },
        duration = 300,
        max_stack = 1,
    },
    blessing_of_kings = { id = 20217, copy = { 25898 }, duration = 300, max_stack = 1 },
    blessing_of_wisdom = {
        id = 19742,
        copy = { 19850, 19852, 19853, 19854, 25290, 25894, 25918 },
        duration = 300,
        max_stack = 1,
    },
    blessing_of_salvation = { id = 1038, copy = { 25895 }, duration = 300, max_stack = 1 },
    blessing_of_light = { id = 19977, copy = { 19978, 19979, 25890 }, duration = 300, max_stack = 1 },
    -- The auras the abilities above apply, under the spell IDs the Cooldown Manager links (cdm/paladin.lua). One aura
    -- a Cooldown Manager item: Divine Shield's and Divine Protection's invulnerability is one (the item links both).
    hammer_of_justice = { id = 1324513, copy = { 1324515, 1324516, 1324517 }, duration = 6, max_stack = 1 },
    turn_undead = { id = 1324543, copy = { 1324545, 1324546 }, duration = 20, max_stack = 1 },
    repentance = { id = 1324538, duration = 6, max_stack = 1 },
    blessing_of_freedom = { id = 1044, duration = 10, max_stack = 1 },
    blessing_of_sacrifice = { id = 6940, copy = { 20729 }, duration = 30, max_stack = 1 },
    blessing_of_protection = { id = 1022, copy = { 5599, 10278 }, duration = 10, max_stack = 1 },
    divine_shield = { id = 642, copy = { 1020, 498, 5573 }, duration = 12, max_stack = 1 },
    voice_of_truth = { id = 1310897, duration = 6, max_stack = 1 },
    -- Librams (item_librams.go; item-level, external: the walk reads them where plain).
    -- L451: wowsims ab0f00e4fc item_librams.go Holy Alacrity: every Holy Shock (no handler here writes it)
    holy_alacrity = { id = 449982, duration = 10, max_stack = 1, reapplies = true },
    tenets_of_the_silver_hand = { id = 1302545, duration = 3600, max_stack = 1 },
})

-- Purifying Power's cooldown cut by rank (429144's second curve {-17, -33} %): Exorcism and Holy Wrath.
local PURIFYING_POWER_CD = { [0] = 0, 0.17, 0.33 }

-- Any seal up: Judgement's requirement.
-- Sanctified Judgement (1311074, Forever-only, 3 ranks: a 33/66/100% chance to return 20/40/60%): 60% of the seal's
-- base cost x (2 - its cost multiplier) at 3/3 (tests/Forever/wowsims/paladin_retribution.log:439, Seal of Command
-- up: "Gained 161.280 mana from {SpellID: 1311074}" = 210 x 1.28 x 0.6), counted only at 3/3 (100%). Below it the
-- refund is a random resource proc, never an expected gain (owner L1397, L1851): the reads find one that came, and the
-- belief's `mayGain` keeps its regen pins from learning it as regen, as the Rogue's Relentless Strikes.
-- The fourth field is the judgement debuff the seal puts on the target (none for Command and Righteousness: damage only).
local SEAL_BASE = {
    { "seal_of_command", SEAL_OF_COMMAND_COST, SEAL_OF_COMMAND },
    { "seal_of_righteousness", SEAL_OF_RIGHTEOUSNESS_COST, SEAL_OF_RIGHTEOUSNESS },
    { "seal_of_the_crusader", SEAL_OF_THE_CRUSADER_COST, SEAL_OF_THE_CRUSADER, "judgement_of_the_crusader" },
    { "seal_of_fury", SEAL_OF_FURY_COST, SEAL_OF_FURY, "judgement_of_fury" },
    { "seal_of_justice", SEAL_OF_JUSTICE_COST, SEAL_OF_JUSTICE, "judgement_of_justice" },
    { "seal_of_light", SEAL_OF_LIGHT_COST, SEAL_OF_LIGHT, "judgement_of_light" },
    { "seal_of_wisdom", SEAL_OF_WISDOM_COST, SEAL_OF_WISDOM, "judgement_of_wisdom" },
}
local SJ_CHANCE = { 0.33, 0.66, 1 }
local SJ_REFUND = { 0.2, 0.4, 0.6 }
-- A Judgement's cast effect, Judgement's and Swift Judgement's (the `now` and the `handler`, two closures so each gets
-- its own environment): the seal's judgement debuff, and the refund. `belief`: the `now`'s, the only one that may read
-- the belief's `mayGain` (the sim's state has no such key, as Rogue.lua's relentless).
local function judgementCast(belief)
    return function()
        for i = 1, #SEAL_BASE do
            local s = SEAL_BASE[i]
            if buff[s[1]].up then
                if s[4] then
                    applyDebuff("target", s[4])
                end
                local sj = talent.sanctified_judgement.rank
                if sj > 0 then
                    local cost = byRank(s[2], s[3])
                    -- refund 20/40/60% (the talent's curve, wowsims's spell data); Justice's cost is a fraction
                    local refund = (cost < 1 and cost * BASE_MANA or cost) * (2 - sealMult(talent)) * SJ_REFUND[sj]
                    if SJ_CHANCE[sj] >= 1 then
                        gain(refund, "mana")
                    elseif belief then -- the sim's `handler` books nothing
                        mayGain(refund, "mana")
                    end
                end
                return
            end
        end
    end
end

spec:RegisterStateExpr("seal_up", function()
    return buff.seal_of_command.up
        or buff.seal_of_righteousness.up
        or buff.seal_of_the_crusader.up
        or buff.seal_of_fury.up
        or buff.seal_of_justice.up
        or buff.seal_of_light.up
        or buff.seal_of_wisdom.up
end)

-- The time to the next main-hand swing (Hekili_Warrior/Warrior.lua's, after Hekili's Classic profile): the swing gap
-- Consecration and Exorcism wait for.
spec:RegisterStateExpr("mainhand_remains", function()
    -- out of combat no swing runs (nextMH is 0): anchor it at this evaluation, or its phase free-runs with the clock
    local mh = (nextMH == 0 and combat == 0) and now or nextMH
    if now == query_time then
        local real = mh - now
        return real > 0 and real or 0
    end
    if query_time <= mh then
        return mh - query_time
    end
    if mainhand_speed <= 0 then
        return 0
    end -- no swing speed read yet
    return mainhand_speed - (query_time - mh) % mainhand_speed
end)

-- Unsealed Wrath's Echoes (wowsims talents_retribution.go applyUnsealedWrath): a landed melee hit stores a stack of the
-- active seal's Echo and spends the other Echoes (Seal of the Crusader has none: a hit under it changes nothing). The
-- reaction below runs it at our landed main-hand swing.
local ECHO_OF = {
    seal_of_command = "echo_of_command",
    seal_of_righteousness = "echo_of_righteousness",
    seal_of_fury = "echo_of_fury",
    seal_of_justice = "echo_of_justice",
    seal_of_light = "echo_of_light",
    seal_of_wisdom = "echo_of_wisdom",
}
local ECHOES = {
    "echo_of_command",
    "echo_of_righteousness",
    "echo_of_fury",
    "echo_of_justice",
    "echo_of_light",
    "echo_of_wisdom",
}
-- The Echoes at a landed main-hand swing, and only there (the Retribution log stores no Echo at a Holy Strike's hit,
-- 3.50 and 13.50). The core runs it as of the swing's time (a seal swapped before its row is not yet up).
-- Unsealed Wrath's proc cooldown, 0.1 s (1310735's ICDMs on 70938, hotfix push 114060; wowsims 8f7ad04996): every
-- proc refreshes the own Echo to its full 15 s, so one with more than 14.9 s left was stored under 0.1 s ago, and an
-- extra attack in that swing's instant (Windfury Totem's, an item's) neither stores nor spends.
-- shortcut: a proc under another seal inside those 0.1 s is not seen; upgrade if reactions get their own cooldown.
local ECHO_TIME, UNSEALED_WRATH_ICD = 15, 0.1
local function landing()
    if not talent.twist_of_light.enabled then
        return
    end
    local own
    for i = 1, #SEALS do
        if ECHO_OF[SEALS[i]] and buff[SEALS[i]].up then
            own = ECHO_OF[SEALS[i]]
        end
    end
    if not own or buff[own].remains > ECHO_TIME - UNSEALED_WRATH_ICD then
        return
    end
    for i = 1, #ECHOES do
        if ECHOES[i] == own then
            addStack(own)
        elseif buff[ECHOES[i]].up then
            removeBuff(ECHOES[i])
        end
    end
end
spec:RegisterReaction("unsealed_wrath", { who = "target", outcome = "land", hand = "main", now = landing })

-- A Holy Strike's effects, the `now` and the `handler` (two closures). A Shieldsworn Holy Strike with a shield restores
-- 4% of the maximum mana only when it lands (the Shield Specialization trigger, wowsims talents_protection.go:137-174: its
-- chance is 100% at rank 2 only; 105 at 2627 in the Protection log, none on the log's misses and dodges) and grants the
-- spell block for 6 s on every strike, avoided too (wowsims 61607b27d7); under Righteous Fury it grants Iron Creed's 6 s. `landed` (the `handler`'s: the simulation's
-- forecast) adds the mana. The belief's `now` does not: an avoid undoes only a target aura (Families/Now.lua), so a
-- gain at the cast would stay on a miss and promote a cast we cannot afford; its `onLand` (audit C10, run at a paid
-- wound or crit) adds the mana. Live that is idle until target rows are plain again (gaps.md).
local function holyStruck(landed)
    return function()
        if talent.shieldsworn.enabled and equipped.shield then
            if landed and talent.shield_specialization.rank >= 2 then
                gain(0.04 * mana.max, "mana")
            end
            applyBuff("shieldsworn_block")
        end
        if talent.iron_creed.enabled and buff.righteous_fury.up then
            applyBuff("iron_creed")
        end
    end
end

-- Holy Strike's landed hit (`onLand`): Shieldsworn's mana only (the cast's `now` has the auras).
local function holyLanded()
    return function()
        if talent.shieldsworn.enabled and equipped.shield and talent.shield_specialization.rank >= 2 then
            gain(0.04 * mana.max, "mana")
        end
    end
end

-- Forbearance's length: 60 s, 5 s shorter a rank of Sacred Duty (wowsims forbearance.go) and 10 s shorter under the
-- Justice Battleplate 5-piece (1301697); given the caller's `talent` and `set_bonus` (a cost or effect function runs in
-- the state's environment, this helper in the file's).
local function forbearanceTime(t, sb)
    return 60 - 5 * t.sacred_duty.rank - (sb.justice_battleplate_5pc > 0 and 10 or 0)
end

-- Templar's Bulwark's effects (the `now` and the `handler`): the absorb, and Forbearance.
local function templarsBulwark()
    return function()
        applyBuff("templars_bulwark")
        applyBuff("forbearance", forbearanceTime(talent, set_bonus))
    end
end

-- The coverage abilities' shared pieces (each returns a function that runs in the state's environment).
local function plainCost(costs, ids)
    return function()
        return byRank(costs, ids)
    end
end
local function benedictionCost(costs, ids)
    return function()
        return byRank(costs, ids) * (1 - 0.02 * talent.benediction.rank)
    end
end
-- Purifying Power (429144): -10% a rank on Cleanse and Purify, 8% of base mana.
local function cleanseCost()
    return function()
        return 0.08
    end
end
local function spendsFavor()
    return function()
        removeBuff("divine_favor")
    end
end
local function drainsMana()
    return function()
        spend(mana.current, "mana")
    end
end
local function stuns(key)
    return function()
        applyDebuff("target", key)
    end
end
-- A shield: the invulnerability (one aura for both shields: the Cooldown Manager's item links both) and Forbearance.
-- Both shields share Category 37 (pin: 300 s, Sacred Duty -30 s a rank), so a press starts the other's cooldown.
local function shielded(ids, short, long, other)
    return function()
        applyBuff("divine_shield", knownRank(ids) >= 2 and long or short)
        applyBuff("forbearance", forbearanceTime(talent, set_bonus))
        setCooldown(other, 300 - 30 * talent.sacred_duty.rank)
    end
end

spec:RegisterAbilities({
    seal_of_command = seal("seal_of_command", SEAL_OF_COMMAND, SEAL_OF_COMMAND_COST),
    seal_of_righteousness = seal("seal_of_righteousness", SEAL_OF_RIGHTEOUSNESS, SEAL_OF_RIGHTEOUSNESS_COST),
    seal_of_the_crusader = seal("seal_of_the_crusader", SEAL_OF_THE_CRUSADER, SEAL_OF_THE_CRUSADER_COST),
    seal_of_fury = seal("seal_of_fury", SEAL_OF_FURY, SEAL_OF_FURY_COST),
    seal_of_justice = seal("seal_of_justice", SEAL_OF_JUSTICE, SEAL_OF_JUSTICE_COST),
    seal_of_light = seal("seal_of_light", SEAL_OF_LIGHT, SEAL_OF_LIGHT_COST),
    seal_of_wisdom = seal("seal_of_wisdom", SEAL_OF_WISDOM, SEAL_OF_WISDOM_COST),

    -- Unleashes the seal up (it stays up: wowsims judgement.go, the DB2 tooltip).
    judgement = {
        id = 20271,
        cast = 0,
        -- Improved Judgement (25956, Forever DB2: aura 107 misc 11, -1000 ms a rank): 1 s shorter a rank; the Justice
        -- Battlegear 5-piece (1301702): 0.5 s shorter
        cooldown = function()
            return 10 - talent.improved_judgement.rank - (set_bonus.justice_battlegear_5pc > 0 and 0.5 or 0)
        end,
        gcd = "off",

        spend = function()
            return 0.06
        end,
        spendType = "mana",

        startsCombat = true,
        known = knows({ 20271 }),
        ladder = false, -- also needs a seal: a short answer may be the seal (C9)

        usable = function()
            return seal_up, "requires a seal"
        end,

        now = judgementCast(true),
        handler = judgementCast(),
    },

    -- Forever-only (talent; hotfix 113554, wowsims swift_judgement.go): a second Judgement on its own 60 s cooldown,
    -- free, off the GCD, no reset of Judgement's.
    swift_judgement = {
        id = 1310994,
        cast = 0,
        cooldown = 60,
        gcd = "off",

        startsCombat = true,
        known = knows({ 1310994 }),

        usable = function()
            return seal_up, "requires a seal"
        end,

        now = judgementCast(true),
        handler = judgementCast(),
    },

    -- Only at or below 20% of the target's health: the belief's target health reads the usability answer. Champion of
    -- the Light (1311084, 5 ranks; hotfix 113554, wowsims applyChampionOfTheLight): its cast 0.2 s shorter a rank.
    hammer_of_wrath = {
        id = 24275,
        expects = "travel",
        velocity = 35,
        school = "holy",
        copy = rest(HAMMER_OF_WRATH),
        cast = function()
            return max(0, 1 - 0.2 * talent.champion_of_the_light.rank)
        end,
        cooldown = 6,
        gcd = "totem",

        spend = function() -- Holy Conduit only (Benediction's mask leaves it out)
            return byRank(HAMMER_OF_WRATH_COST, HAMMER_OF_WRATH) * (1 - 0.2 * talent.holy_conduit.rank)
        end,
        spendType = "mana",

        startsCombat = true,
        known = knows(HAMMER_OF_WRATH),
        healthGate = 0.2,

        usable = function()
            return reactive(HAMMER_OF_WRATH), "requires target health under 20 percent"
        end,
    },

    holy_strike = {
        id = 679,
        copy = rest(HOLY_STRIKE),
        cast = 0,
        cooldown = function() -- Shieldsworn (1328544; hotfix 113554, wowsims holy_strike.go): 4 s off
            return talent.shieldsworn.enabled and 6 or 10
        end,
        gcd = "spell",

        spend = function()
            return byRank(HOLY_STRIKE_COST, HOLY_STRIKE) * (1 - 0.02 * talent.benediction.rank)
        end,
        spendType = "mana",

        startsCombat = true,
        known = knows(HOLY_STRIKE),

        now = holyStruck(),
        handler = holyStruck(true),
        onLand = holyLanded(),
    },

    consecration = {
        id = 26573,
        copy = rest(CONSECRATION),
        cast = 0,
        cooldown = 8,
        gcd = "spell",

        spend = conduitCost(CONSECRATION_COST, CONSECRATION),
        spendType = "mana",

        startsCombat = true,
        known = knows(CONSECRATION),

        now = function()
            applyDebuff("target", "consecrated_ground")
        end,

        handler = function()
            applyDebuff("target", "consecrated_ground")
        end,
    },

    exorcism = {
        id = 879,
        copy = rest(EXORCISM),
        cast = 0,
        cooldown = function() -- Purifying Power (429144): -17/-33% (the pin's curve; mask 1:2097152, 2:1073750016)
            return 15 * (1 - PURIFYING_POWER_CD[talent.purifying_power.rank])
        end,
        gcd = "spell",

        spend = conduitCost(EXORCISM_COST, EXORCISM),
        spendType = "mana",

        startsCombat = true,
        known = knows(EXORCISM),

        -- The 879 ranks (Holy) hit only an Undead or Demon target (the DB2 tooltip; wowsims casts none at its
        -- Mechanical target); the 415068 ranks any target, still a living attackable one (L1160).
        usable_on = function()
            if knownRank(EXORCISM) < EXORCISM_ANY then
                return UNDEAD_DEMON
            end
            return ANY_TYPE
        end,
    },

    holy_shock = {
        id = 1311606,
        copy = rest(HOLY_SHOCK),
        cast = 0,
        cooldown = function() -- the Justice Armor 5-piece (1301694): 1 s shorter
            return set_bonus.justice_armor_5pc > 0 and 9 or 10
        end,
        gcd = "spell",

        spend = function()
            return byRank(HOLY_SHOCK_COST, HOLY_SHOCK) * (1 - 0.02 * talent.benediction.rank)
        end,
        spendType = "mana",

        startsCombat = true,
        known = knows(HOLY_SHOCK),

        now = function()
            removeBuff("divine_favor")
        end,

        handler = function()
            removeBuff("divine_favor")
        end,
    },

    divine_favor = selfBuff("divine_favor", { 20216 }, {
        cooldown = 120,
        cooldownAfter = "divine_favor", -- cooldown on event (attribute 0x02000000): it starts when the aura ends
        gcd = "off",
        spend = 0.04,
        spendType = "mana",
        toggle = "cooldowns",
    }),

    holy_shield = {
        id = 20925,
        copy = rest(HOLY_SHIELD),
        cast = 0,
        cooldown = 10,
        gcd = "spell",

        spend = function()
            return byRank(HOLY_SHIELD_COST, HOLY_SHIELD) * (1 - 0.02 * talent.benediction.rank)
        end,
        spendType = "mana",

        startsCombat = false,
        known = knows(HOLY_SHIELD),

        now = function()
            applyBuff("holy_shield", nil, 4)
        end,

        handler = function()
            applyBuff("holy_shield", nil, 4)
        end,
    },

    -- Templar's Bulwark (talent 1311015; wowsims templars_bulwark.go, a major cooldown the default casts at the pull): an
    -- absorb of the maximum health for 8 s and Forbearance, 110 mana, 300 s less 30 s a rank of Sacred Duty; refused
    -- under Forbearance.
    templars_bulwark = {
        id = 1311015,
        cast = 0,
        cooldown = function()
            return 300 - 30 * talent.sacred_duty.rank
        end,
        gcd = "off",

        spend = function() -- Benediction's mask names Bulwark (2:2097152)
            return 110 * (1 - 0.02 * talent.benediction.rank)
        end,
        spendType = "mana",

        startsCombat = false,
        toggle = "cooldowns",
        known = knows({ 1311015 }),

        usable = function()
            return not buff.forbearance.up, "forbearance"
        end,

        now = templarsBulwark(),
        handler = templarsBulwark(),
    },

    -- Lane A (coverage): the heals, the blessings and shields, and the utility spells a Paladin presses (a manual press
    -- costs what it costs and starts its cooldown). Values: the pin's rows; Benediction's mask (20101) takes the stuns,
    -- cleanses, blessings, shields, Repentance and Templar's Bulwark, not the heals, Holy Wrath, Turn Undead or Light's Vigil.
    -- A heal or Holy Shock spends Divine Favor (its mask 0:2149605376: Holy Light, Flash of Light, Holy Shock).
    holy_light = {
        id = 635,
        copy = rest(HOLY_LIGHT),
        cast = 2.5,
        cooldown = 0,
        gcd = "spell",

        spend = plainCost(HOLY_LIGHT_COST, HOLY_LIGHT),
        spendType = "mana",

        startsCombat = false,
        known = knows(HOLY_LIGHT),

        now = spendsFavor(),
        handler = spendsFavor(),
    },

    flash_of_light = {
        id = 19750,
        copy = rest(FLASH_OF_LIGHT),
        cast = 1.5,
        cooldown = 0,
        gcd = "spell",

        spend = plainCost(FLASH_OF_LIGHT_COST, FLASH_OF_LIGHT),
        spendType = "mana",

        startsCombat = false,
        known = knows(FLASH_OF_LIGHT),

        now = spendsFavor(),
        handler = spendsFavor(),
    },

    -- Heals for the maximum health and drains all the mana left (wowsims lay_on_hands.go); 20 min.
    lay_on_hands = {
        id = 633,
        copy = rest(LAY_ON_HANDS),
        cast = 0,
        cooldown = 1200,
        gcd = "spell",

        startsCombat = false,
        known = knows(LAY_ON_HANDS),
        toggle = "defensives",

        now = drainsMana(),
        handler = drainsMana(),
    },

    -- Holy Conduit's cost cut and Purifying Power's cooldown cut (neither Benediction: not in its mask); Undead and Demons.
    holy_wrath = {
        id = 2812,
        copy = rest(HOLY_WRATH),
        cast = 2,
        cooldown = function()
            return 60 * (1 - PURIFYING_POWER_CD[talent.purifying_power.rank])
        end,
        gcd = "spell",

        spend = function()
            return byRank(HOLY_WRATH_COST, HOLY_WRATH) * (1 - 0.2 * talent.holy_conduit.rank)
        end,
        spendType = "mana",

        startsCombat = true,
        known = knows(HOLY_WRATH),

        usable_on = function()
            return UNDEAD_DEMON
        end,
        range = 20, -- the radius around the caster (the pin: RadiusMax 20); checked by the range filter
        -- Self-centred: its own range answer is nil on every target (L187). A known 879 Exorcism rank (the same two
        -- types) confirms the target's type while it reads secret; a 415068 rank hits any target, so it confirms none.
        rangeSpell = function()
            local r = knownRank(EXORCISM)
            if r > 0 and r < EXORCISM_ANY then
                return EXORCISM[r]
            end
        end,
    },

    -- Improved Hammer of Justice (20487): -5 s a rank.
    hammer_of_justice = {
        id = 853,
        copy = rest(HAMMER_OF_JUSTICE),
        cast = 0,
        cooldown = function()
            return 60 - 5 * talent.improved_hammer_of_justice.rank
        end,
        gcd = "spell",

        spend = benedictionCost(HAMMER_OF_JUSTICE_COST, HAMMER_OF_JUSTICE),
        spendType = "mana",

        startsCombat = true,
        known = knows(HAMMER_OF_JUSTICE),

        now = stuns("hammer_of_justice"),
        handler = stuns("hammer_of_justice"),
    },

    -- Purifying Power (429144): -10/-20% cost.
    cleanse = {
        id = 4987,
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = cleanseCost(),
        spendType = "mana",

        startsCombat = false,
        known = knows({ 4987 }),
    },

    purify = {
        id = 1152,
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = cleanseCost(),
        spendType = "mana",

        startsCombat = false,
        known = knows({ 1152 }),
    },

    -- Guardian's Favor (20174): Freedom lasts 3 s longer a rank, Protection's cooldown is 60 s shorter a rank.
    blessing_of_freedom = {
        id = 1044,
        cast = 0,
        cooldown = 20,
        gcd = "spell",

        spend = function()
            return 0.1
        end,
        spendType = "mana",

        startsCombat = false,
        known = knows({ 1044 }),

        now = function()
            applyBuff("blessing_of_freedom", 10 + 3 * talent.guardians_favor.rank)
        end,
        handler = function()
            applyBuff("blessing_of_freedom", 10 + 3 * talent.guardians_favor.rank)
        end,
    },

    blessing_of_protection = {
        id = 1022,
        copy = rest(BLESSING_OF_PROTECTION),
        cast = 0,
        cooldown = function()
            return 300 - 60 * talent.guardians_favor.rank
        end,
        gcd = "spell",

        spend = benedictionCost(BLESSING_OF_PROTECTION_COST, BLESSING_OF_PROTECTION),
        spendType = "mana",

        startsCombat = false,
        known = knows(BLESSING_OF_PROTECTION),

        usable = function()
            return not buff.forbearance.up, "forbearance"
        end,

        now = function()
            applyBuff("blessing_of_protection")
            applyBuff("forbearance", forbearanceTime(talent, set_bonus))
        end,
        handler = function()
            applyBuff("blessing_of_protection")
            applyBuff("forbearance", forbearanceTime(talent, set_bonus))
        end,
    },

    blessing_of_sacrifice = {
        id = 6940,
        copy = rest(BLESSING_OF_SACRIFICE),
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = benedictionCost(BLESSING_OF_SACRIFICE_COST, BLESSING_OF_SACRIFICE),
        spendType = "mana",

        startsCombat = false,
        known = knows(BLESSING_OF_SACRIFICE),

        now = function()
            applyBuff("blessing_of_sacrifice")
        end,
        handler = function()
            applyBuff("blessing_of_sacrifice")
        end,
    },

    -- Sacred Duty (1224697): -30/-60 s on both shields' cooldown; both bring Forbearance and refuse under it.
    divine_shield = {
        id = 642,
        copy = rest(DIVINE_SHIELD),
        cast = 0,
        cooldown = function()
            return 300 - 30 * talent.sacred_duty.rank
        end,
        gcd = "spell",

        spend = benedictionCost(DIVINE_SHIELD_COST, DIVINE_SHIELD),
        spendType = "mana",

        startsCombat = false,
        known = knows(DIVINE_SHIELD),
        toggle = "defensives",

        usable = function()
            return not buff.forbearance.up, "forbearance"
        end,

        now = shielded(DIVINE_SHIELD, 10, 12, "divine_protection"),
        handler = shielded(DIVINE_SHIELD, 10, 12, "divine_protection"),
    },

    divine_protection = {
        id = 498,
        copy = rest(DIVINE_PROTECTION),
        cast = 0,
        cooldown = function()
            return 300 - 30 * talent.sacred_duty.rank
        end,
        gcd = "spell",

        spend = benedictionCost(DIVINE_PROTECTION_COST, DIVINE_PROTECTION),
        spendType = "mana",

        startsCombat = false,
        known = knows(DIVINE_PROTECTION),
        toggle = "defensives",

        usable = function()
            return not buff.forbearance.up, "forbearance"
        end,

        now = shielded(DIVINE_PROTECTION, 6, 8, "divine_shield"),
        handler = shielded(DIVINE_PROTECTION, 6, 8, "divine_shield"),
    },

    repentance = {
        id = 20066,
        cast = 0,
        cooldown = 60,
        gcd = "spell",

        spend = function()
            return 60 * (1 - 0.02 * talent.benediction.rank)
        end,
        spendType = "mana",

        startsCombat = true,
        known = knows({ 20066 }),

        now = stuns("repentance"),
        handler = stuns("repentance"),
    },

    -- Turn Evil (1328370): -0.5/-1 s cast, -5/-10 s cooldown (its three ranks override these; same costs).
    turn_undead = {
        id = 2878,
        copy = rest(TURN_UNDEAD),
        cast = function()
            return 1.5 - 0.5 * talent.turn_evil.rank
        end,
        cooldown = function()
            return 30 - 5 * talent.turn_evil.rank
        end,
        gcd = "spell",

        spend = plainCost(TURN_UNDEAD_COST, TURN_UNDEAD),
        spendType = "mana",

        startsCombat = true,
        known = knows(TURN_UNDEAD),

        now = stuns("turn_undead"),
        handler = stuns("turn_undead"),
    },

    divine_intervention = {
        id = 19752,
        cast = 0,
        cooldown = 3600,
        gcd = "spell",

        startsCombat = false,
        known = knows({ 19752 }),
    },

    -- The Holy talent (1310911): a 30 s buff on the target and the caster; its Holy Shock cooldown skip is unmodelled.
    lights_vigil = {
        id = 1310911,
        copy = rest(LIGHTS_VIGIL),
        cast = 1.5,
        cooldown = 6,
        gcd = "spell",

        spend = plainCost(LIGHTS_VIGIL_COST, LIGHTS_VIGIL),
        spendType = "mana",

        startsCombat = false,
        known = knows(LIGHTS_VIGIL),

        now = function()
            applyBuff("lights_vigil")
        end,
        handler = function()
            applyBuff("lights_vigil")
        end,
    },

    oath_of_light = {
        id = 1328548,
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = 0.08,
        spendType = "mana",

        startsCombat = false,
        known = knows({ 1328548 }),

        now = function()
            applyBuff("oath_of_light")
        end,
        handler = function()
            applyBuff("oath_of_light")
        end,
    },

    -- Forever-only (level 20, 180 s): pushback and mechanic immunity for 6 s; no cost row.
    voice_of_truth = {
        id = 1310897,
        cast = 0,
        cooldown = 180,
        gcd = "off",

        startsCombat = false,
        known = knows({ 1310897 }),

        now = function()
            applyBuff("voice_of_truth")
        end,
        handler = function()
            applyBuff("voice_of_truth")
        end,
    },

    righteous_fury = selfBuff("righteous_fury", RIGHTEOUS_FURY, {
        spend = function()
            return 0.3
        end,
        spendType = "mana",
    }),
    retribution_aura = selfBuff("retribution_aura", RETRIBUTION_AURA),
    devotion_aura = selfBuff("devotion_aura", DEVOTION_AURA),
    concentration_aura = selfBuff("concentration_aura", CONCENTRATION_AURA),
    fire_resistance_aura = selfBuff("fire_resistance_aura", FIRE_RESISTANCE_AURA),
    frost_resistance_aura = selfBuff("frost_resistance_aura", FROST_RESISTANCE_AURA),
    shadow_resistance_aura = selfBuff("shadow_resistance_aura", SHADOW_RESISTANCE_AURA),
})

-- Retribution's opener (re-pin rulings R15/R16; wowsims's "Move to melee" group): the sequences move1 (Judgement, then
-- Seal of Command) and move2 (Judgement, then Seal of Righteousness), each run once a fight at the pull, are the pack's
-- APL sequences (windows design v6 10.3, Phase 3; they were Lua windows here until L1374). The span they run in is this
-- window (L898): in combat, before the fight's first main-hand swing, which lands on arrival in melee, where wowsims's
-- sequence completes; the priority reads it as `window.before_first_swing.up` in each sequence's condition and in its
-- close line. A Lua window, as Hunter weave and Rogue riposte (ruling 32: it follows an observed game event): the
-- swing is PLAYER_SWING's (lastSwing, plain in combat), where the engine's own swing row (swings.mh_actual) waits for
-- the landed wound's pairing, idle on live (target rows secret). No aura shows this span.
spec:RegisterWindow("before_first_swing", {
    evaluator = function()
        return combat > 0 and lastSwing(1) < combat
    end,
    duration = "combat",
    close_on_false = true,
})

-- Pack from the talents (Engine/Schema/Selectors.lua; after the Hekili classic branch's pack selectors), as wowsims's
-- own Retribution page picks its APL (ui/specs/paladin/retribution/spec.ts: `holyShock` talented, the Holy Shock list):
-- Retribution ahead with Holy Shock taken (wowsims's Holy Shock build is 23/0/28) runs Holy Shock (wowsims.com); any other
-- Retribution build runs the default, Retribution (wowsims.com). A Holy-dominant build stays on Holy.
spec:RegisterSelector(
    "holy_shock",
    { spec = "retribution", pack = "Holy Shock (wowsims.com)" },
    function(tab1, tab2, tab3)
        return tab3 > tab1 and tab3 > tab2 and talent.holy_shock.rank > 0
    end
)

-- (L1808, owner "Setting per line") the health threshold of the packs' Divine Shield (20%) and Lay on Hands (15%)
-- lines (the recipes' `extra`, the def-int-beyond-wowsims review's defaults): a 1-100 slider on every spec
spec:RegisterSetting("divine_shield_health", 20, spec:HealthOption("divine_shield"))
spec:RegisterSetting("lay_on_hands_health", 15, spec:HealthOption("lay_on_hands"))
-- (owner 2026-11-24, X4) a Dwarf's Stoneform in every pack (translator rule 13's defensive racial) at or below
-- Protection Warrior's 50%: the class's own, not a shared setting (rule 25 would put the line in every class's packs),
-- shown to a Dwarf alone (L1839 (b), the race its `known` reads)
local stoneform = spec:HealthOption("stoneform")
stoneform.hidden = function()
    return state.race.dwarf ~= true
end
spec:RegisterSetting("stoneform_health", 50, stoneform)

-- BEGIN generated settings: `make wowsims-settings` writes these lines from tools/wowsims/settings/paladin.lua
-- (edit that file, not these lines; tests/Forever/settings_generated_spec.lua)
local SETTINGS_SECTIONS = {
    pull = { name = L["Before the pull"], desc = L["What the priority casts before the fight starts."] },
    rotation = { name = L["Rotation"], desc = L["When the priority recommends its cooldowns."] },
    seals = { name = L["Seals"], desc = L["Which seals the priority keeps up."] },
}
spec:RegisterSetting("delay_major_cds", 0, {
    type = "range",
    name = L["Delay Major Cooldowns"],
    desc = L["Holds your major cooldowns until this many seconds into the fight."],
    min = 0,
    max = 60,
    step = 1,
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    unit = "seconds",
}, "retribution")
spec:RegisterSetting("assigned_judgement", "none", {
    type = "select",
    name = L["Assigned {spell:20271}"],
    desc = L["The {spell:20271} your raid assigned you: its seal is cast before the pull and judged on your way in, then you switch to your own seals. None: you open with your own seal."],
    values = { none = L["None"], crusader = "{spell:21082}", light = "{spell:20165}", wisdom = "{spell:20166}" },
    sorting = { "none", "crusader", "light", "wisdom" },
    spells = { crusader = "seal_of_the_crusader", light = "seal_of_light", wisdom = "seal_of_wisdom" },
    width = "full",
    section = SETTINGS_SECTIONS.pull,
}, "retribution")
spec:RegisterSetting("assigned_aura", "retribution", {
    type = "select",
    name = L["Assigned Aura"],
    desc = L["The aura you turn on before the pull."],
    values = {
        retribution = "{spell:7294}",
        devotion = "{spell:465}",
        concentration = "{spell:19746}",
        fire_resistance = "{spell:19891}",
        frost_resistance = "{spell:19888}",
        shadow_resistance = "{spell:19876}",
    },
    sorting = {
        "retribution",
        "devotion",
        "concentration",
        "fire_resistance",
        "frost_resistance",
        "shadow_resistance",
    },
    spells = {
        retribution = "retribution_aura",
        devotion = "devotion_aura",
        concentration = "concentration_aura",
        fire_resistance = "fire_resistance_aura",
        frost_resistance = "frost_resistance_aura",
        shadow_resistance = "shadow_resistance_aura",
    },
    width = "full",
    section = SETTINGS_SECTIONS.pull,
}, "retribution")
spec:RegisterSetting("seal", "both", {
    type = "select",
    name = L["Seal"],
    desc = L["Which seal you keep up. Both: as your talents favour, twisted with {spell:1310735}, otherwise {spell:20375} ({spell:1311606} keeps {spell:20154}). With {spell:1310735}, Retribution twists both whichever you pick."],
    values = { command = "{spell:20375}", righteousness = "{spell:20154}", both = L["Both"] },
    sorting = { "command", "righteousness", "both" },
    spells = { command = "seal_of_command", righteousness = "seal_of_righteousness" },
    width = "full",
    section = SETTINGS_SECTIONS.seals,
    defaults = { ["paladin-holy-shock-wowsims"] = "command" },
}, "retribution")
-- END generated settings

-- The priorities, one a spec, written by `make packs` (tools/make_pack.lua) from APLs/packs.lua and APLs/*.simc; edit
-- those (a wowsims.com pack: its recipe, tools/wowsims/specs/) and run it, never these blocks
-- (tests/Forever/paladin_spec.lua checks they match).
spec:RegisterPack(
    "Retribution (wowsims.com)",
    20261203000,
    [[Hekili:TZ16UTUns4Nf)hB5TP2oYNTBBquaolkwSNfDdkw3FBzAjAB1OlEfPsAam8Z(sQRKuKu3StwG6wGwFiPM5JZqoZqYpCwF)6FB9kxagU(zZfM)W9MlwUyXI1RWVFeUE1rGZlG9KFecci)3)deh7Tnb7ffEEJXBrVH8cqZCIcMsh67(raxQ42M45J)w46TsLm6i0z9QF9R)Yx)5V98dXvIC9QdEUUWSVdIC0PVhoVbFaEEtEBZ3ffdFfgFEJlChiXhFEZx)1F58gsZN3WlLeV5ueGMFe4dC9cNZGG5GJ(O55Iyg5pmJiC)P3ruwmie5tMmUKFhrvUh68gGRBu4eYpEb(oA25n)madEqcOm(3F73ic5agFe9W8579Whs2sNhZfg6uImjyh8LTBx(LF00D3UFAgX0ghTZZNy)bouuIMDmgs(4TaSLdW33oRzBFpe(oQJYI2WReWAdqiV9HqxBqsm48)Q23)DwZLlbYioAJGaF7OD2KXgacD793h7T)aggLGcHiuxKIdaHRMd)EI7EyamexkclxVx9cH2OdEqF3782zDGOs8HzVeg9w448)Wrh8Jwiig7fUhnJ7tSZgsPajiXh8Unbehityu7Ki7xKlWXgJYKiV6YKYPrBt2TtONKJtzrbchfcjlkcAhekh(Ls)zIjvS3LGGeV4o79oUw33o8W85smX0widZ(yeTL(k)kjirfo(reP(MxOB0BzRLcIEfMk9SgNL(Njt7XJ4AGSHgoEKrEBBPgvO9oVyYcrePX9Igk5kYuqrMIkY8cPOLckAPOIw2DfjDRivw24i7aOpesvA5kSdr(VBJiXqFbwS(sspEH2KqO7HCQQChD91aLIViiYUK435w)Y1bzom2ahTFVpmDAtf6ydJM91tpz0SFIFqkSXtjJsTnrNjH8Dca9uDCo2yKaqpvhN8dAPWGkWjRlWfgef65yhNiBNo2la(etStinwxa43JITDCr3S49XItnYEyya6M5(JWCNz(i1VauMV5Mz)YB2paccGX04ZVfdWhUBxKtckp0EbM5hYmA1Ewlofa8cP1szhdP)e9uzdK62HUF)IzM3I13pFsfG4sXwMgoh)orr(e5W2rUV4rldjD6soCbvqF)IP38m9YZiCslQ3PQ2EsFJSMWDiQjJXaFQPh)gPcn6x6t7EgmeS1h6w0RGyl7MVaQIEj2ZAvDXPvPLFXpI06WgL2hzwBiFb2y1lWEAHEddtye9wadd9gWtCDBnjxbtoPvS0jNcB3jdvgvPTxUHsmChDl0iTG4KsmKPkOZHO6Egeg48Ytw3pvZNFrC)CyOq4PA)XLncWhVpD(FfcmDlY0GImX5RgY2WYnAJ0hKQXnIcBGf2EpuPRFvUWMDXUhRP3HSXVPjvdOwZwZNSws0UHW2)IHWTevytjz1P2ptzYMP9j9GLHOz770gYIuJ)00)5wqL)pkOIIB7L0j0jZ4MwF6nt7LY0c)JOyhpuWnZApnRYRd1SffQRpKUYOJTnhSP0llLpWT2mLtBtYksy0zbG)4Vyw96n0)F93yYI510sBGcVS5Oyp0LhLiJxityg7KMuz6Ly(AKenY1So1vmW2OlsukhI)mlmLGcR3NoTYn62O6DEXqsApezHeG8PckxwV6uVW4BfaIJiRHvJazDRfccFqBWa6aGSrvniK3Vouu7lyGHIxG0Qy7c(a02jobbCHXmyqsVYrqLeNumWM1otiH0Gj1vCwmMM0y6O6K6iXWCJcQRVS2BuHzdBc3tax7zMTeJ1wtBmNyTHtFOfnHKO8tgRp89ufyLBuwYdqxd31Qh3y4Wx55Rg4bKO1mxn3PPflF9pY09)Maj7tyFy1Gi30k4iAmj72f1a(rfOVH7P6kDhoskVzCEtsFE0h09oLcvtv)usL1V8G8IiA(u0k8dP7lf9eM90tm0JE2qngskw8d1K3VRVOlg(LDZWxy3LuG8hHHPAMvC0aUZiqFUmkLlS9JEY6(fmPiyoJg)b2ykhT2xVE1RWyezucubJEafeLXyf6M87NtzKwUdy9FVG0tmJzLtShgg7bwVsqtRXK)DL8sh0jAXstzvXWkELGNNnvOvUYtRRYUx9kvzlvOS6LMwxJdP8vQU)IcDlRY06AFO1VsrWFvfcKvzQeim4cyPG4huac5vMwhfxIkyZ2jWf1s2gGSin2zS7mnDilCAvIJbMcxzo8lDsCI9hdpIkTcmrpPTWoTfdJQjoAL3TSZYT8L(DEtdRQ0ohjlBPXuPOl3B6ct3iNMGHv(z5IKfRPMd2SZo4MQmOXsdU01g857j5Mbxv)Py48A(ZLT1F23co(iT2TZOGPPotPOTUC6C0BLfMnZUuzuewxICwca3nn1zQdRI7U6s9xso4UHTUXPyDatSUaXLqfaLH1WDdQ1PBSSIb0PwVsYe3Dn7jsezzfbiltBzTzmu7Lv9V141Y3eVEPi5V1esm7es6jvMPi5hBcjl7es6jxNPi5Neqctqm1VnHEEnZaDHNGj7ComtZQsYiqHCQL2TmTkqPm4wKAIHM0xyEs3UxaQLpbKU3as)Jaj5vGA3Za1U3bs2dbL6MeZZOYnXsOAUsdUkKm9p5ofXmYQCkLCU(Mh5k7relcrLhPgTSV5zUYEgXQWysIuGx5eY(QYi7)e7uQkaL3UZDoXNVx1DAXmrKwrGipNgerNU5E7S7L67uEvGQVsi93x2NjVVBK5Vve)Upu7BrUnt88kT82vAMX39(QgvZ57pqsFpuwFpuAF3O3NdfCKlDW8(EqHUUf7Q7XUuhOIl1K4b67)w1Q9InEBYnTzvpThgU8BGz4FsudV5511LC4kzhE)PhEFsICf4h(TGpF2bFeEUfUqqAUjVBg((A41EdMSS(i9vreVaZBUGRTlOKkmuZV4ft26Js0tMP3CXbMP4s8U50CP1cPsA49IBrg0s(Q32GjMzVROAoEQ7Pgvi6A86qvM3ptAG2uDd0CJz2gfSdUnggwEqR2U0p2sR7HzlKCQ9uTI7cBP1(qR5YlJMZQ1x3ylDU1NnQRetELUe5exvifwruFHVt6FxCPZDQnMeTDjSUtJ3rR4KXmCD2(2lm(DPAOTM(SGk2nupmsb4BX(ejxh0NhZ3xNpzaj4drKTT)t4lE(EN3y8pY)7QU0Ux))c]]
)
spec:RegisterPack(
    "Protection (wowsims.com)",
    20261203000,
    [[Hekili:TE13VTTnq4)wYlz2yzwoozzTz1pKHIHMISGcO8SKOepzXzArb(J6zGc93(osjBtjB5AVUxCOiV77(UJ8(it0TrVffsjAi61ztN9WTZME30PtJc1BQGOWks2sYcCqjzf(7xKcnKPzIY6KrRfRvSvQjzIvJTwUHliulAPggx)Czu6rbwvbzisp9YtF85xFSAhIrHfmkfACduzNiApwNOlG6K25cYfs4RGSoHc5edxxN80xEPobNUoPdigwGn8QGkcNqzLb7dFaPIRcAbyc(XeeA(4BWqjjLkoMiuCSWgAMQoHqPIYFchSe2OMuN8rIM84rO0O)653qqk06k1Jbbly6ctQnlc6z6yetK5K7ttV7(3nJMN)ElSSVYkXufloaNIa9cztDInz(ePKQWjc1IsaXyf6BjsXpbeUUqzNfPdHPBleCXAKgUfrCFRaqCuf2jfLCC86cghSUVKXz1jzemgsGGiUryKBDToHHZJ0pLO)DRta(PngO9LcnYhJcCBpiFsrylqsnbpEif5i(rHex1wnPscnOmxYwuObHrfNBKBUHLp)QutE(KUZpXuv)5dC(NNhibTKLASletmsIha9wzqiuyQflYJrwhNjnkcfK7H5yR6d1CQBpkw1SfH(1wLxwkwxED7hvz6pmxbAnRCHAshxIBlTBbezeNSjgzDHBp(Sq03JwaVE0vni2nCnO8TMKR7kMQX(SqT9O15rHDM))v8l2Fu(g8yfUjKhViJo)2ZJpEUFKsSDg0S4kHDM)R4VhHJecnSQItKQ4udFnrUSBq8T8Vn0fWkOupSjQ1SCD8agAj8UQ9oBAR0zcbNId8wqcRiSs1hMp6ilsXEflq)Y0XDpo02i4AtZfzg18zUa3PnX1SUfF7V2JKXTtC9vhABVn9m8pqwdd6SFj4BWZjISLnjRMWTKDN5anEHuyq1gOKKYb63OGlyhXI(NZAG21(2MxhUmQLSe8Ng(hHmJPwv)5Oqu)wzVdR7vDCMsRC3V2CTco8v39TTmm6p2QhIM43iefMjzAqYi4TIF3ZHhtmjsJCzGq5lvCzr6IfzgQl3sV7gGE7KrUmUDzQpNIy33JyEDA29VDe1tF5YO6Hct2W(Rxqy3l7C5r(ajlBWF4mdEFjnRV)2z67ofgRtV7mDQNSNF6oOG3pKINLCVVh58I5pSwNxQ5TsuOt4X20IX)2Pd0B4lo6mCi5K9QLDRyFFvZtlB6c6qclE6O9YNH619KwD21V1BRDB1AJSNDc392TtjO295J(vHbEE5PKm7)uYJa3Hp28KICWHpQ8qqh4PNUQawhigDHaDB7B2h9NT)ReULJ(3p]]
)
spec:RegisterPack(
    "Holy Shock (wowsims.com)",
    20261203000,
    [[Hekili:LVvBponoq4Fl7x6l62lTDHJdwrqItOtaIdHu5Zj1nXTXSjX9ID6ER0Q(B)gN3QDIJBsBx4UciTK12zEEMXtShpJXzMZxDM7J4yNpFZ0BEXSBM(SPtN6mN)WgSZ8niV7qRHhIrrWpFpn8HDlMhq9UB3Ir3tVNrIywE0OXIH(qif5le3Yusi)dXol1kz2gSNZ8V82p9239HpFBcMNqwMYj0yN5beFFC(7HzEMW72Dl4b4DlkABYkAcEloz3cF8kuAiF3I3(LpTBb08UfQsjLmrWa2KnOqKpjEIedMG2eYMeaJ3LjgUf87wG8dhFnGxckMfc6Jp8mvGpHTBbY3NgpeE4o8dmRDlEhIJUvdVg9xF4RGqc48nSBNmznHhKUuOktQn0XGmb6JE(YLp75V8g)vRELfyDtORiHWuaYtquM1Mem8YlrCBpuyOBEZUHeg)AXCLTOHTazDrmgzDm23fLMG29XgV)VyprVe8qmUldhI9avgEafEnzLndZ5K41mRk5(Tu)14iCm3EymngpCWvIX6MUP3G1uKhaXRkGScj7TOecAzioxQBftJPH(Uj4vjywqUwSjnbBp76TOWuS9OrJUIJcbHzLrB6kxGQrOyFlCSqs(pwraXaail6FOAh2dtiRd4yAklgZydhpy0OCwvjyLbyDxm9(4bxTmD1Qwgr6MXpc07Ws5rdcjbhHiXSxBpBkqPUiSQb5bwuSxck7xY7ZJsd9Hhu7RaJ3yBu6R98h3xki9Tynci1Ztn8W6d3H1JFEx9GaWFG5uZECdQ7XP6zn4QNkxwn(SLswN3AzF69tvEZh1(IM9nvfW5ZRSuUT4q0cSNKN4Pa5r79PaQ4pvltcld7t2sIXaTj4qFXYSbWBXdkMNl(LnE8xVF9xLxXnFiYIme9GlSOEaGjRBsu(nke4EJJcCf6FU)NApG3NmlyCyhbyV0OUrHQHFUWpxmzI96uggMiw5cZaWgoDIpsVUgtSOfyyUBOIwow5VxcAGWlKcs9Esm4NLVlAeDl2LtDJGybWU3iWjVBRA9aMIbx1sxqusyyHRIExkm5y3vKermgqJRRBg1hMGIuvCNXr0yINBsQoZoNeHFJKJmw44fH(gnX1ZNnyeNUEDioJZIWkgm640VXM(0vthKyxiMY1zVxRi(Ojavmz5ke8jpQv)JFome7dFSHb4crdL3N76vuVuM9nxsQxpoqsze)wAd2)sXLws0xqZZfBKUcTLMO5B1Eg6fY)HXxwZ3cf7cA6oaffHteHMEpS0vqXcx5Z1LORoelX382tFueGRikr3YyDRAGTbJ9)1Pw3CXm1J)hAIhHfDPmXBj(3MPIYwkVBzni0384RR3Jq7AMfOmHmuASdpeKzXjULQbrLMnbx5a7cwWM0EWCw(U01aSzFMqvz0DbAiWAm8Tcd27ebVAnW11Rj4Rn(orGekSzD7mqx3gPqTxOlCGfGa3Z2jH((nXIgVHenAjdM2LNgNhGD9ssziFCIeh00REgiLM1YbEy0fwHcecfP6PjWznFqeZgvVG7EcZNg1eV82piG5dRoIkb)zRnlBkrd)eLMmtSsYeuiT81X)pAc)2RkkRId22)ofdo46Zaqe1hchNgdsonpE0UuwatBxmOOtTjg42UECNYTYusdy1Ez7(OZ8T4eg0yTssjoJbtu5kfUbn85SYJvyKD(dN5500nVCy10eN5EjeogooIZ8NwdIZCghVHvrWC1gWxsVvytD7KzdLZ8mBmyKC4WFNlMUZeE289E4kDsYhvZVf0zaLi1H8PB3P(aE1YmuZsekQh8dvcw)vlav1C(e)18rR5JZNkkkcQo7FP6vES5SNk8N1EcAXacfZ6DOszhnVpp1kRJfl78wTmJfMONvM4OlyLHYu0R6uC2iG85l6xvlAPMzFhkA2r79EcLn7G1n70lC250bTx1X6C5uEsGE8oInkFMZCXnhqSKQHTnuQnK8MghU0m6QVMaQN1cuYvpRFi176U1wHVe075TTbAzL16h36xb5mrSFRgXKsWOysSIOsLCRFuTzT6eW(IEalPQsC9hzs9Q4ja)37v8QLurUMFYe54s20HkZNGNVSfNM6z(pp2CD8xiLx1rtTC1bL1VVBLdZ4QsA6zF(3mMaoZzGtyHMnTJMOgfp8Nm7u94KBZovDkotNV6)JgG6BOD5ODTC8y5dboR(ES71(VB1x8hTXX0kVAoBVWQ12w)s08sYrsOYDnOc5sBQM1df6D4yIpZv18hNLRECrQolcT9sZxPEWysAxjU6l35376D(JXeT3dq1kuT0C2bTM1wOIL1j9YYRHlUR)f3wEt5VZ4Y1I2BwsmDhBDVPRljSo7OXI0p3jwOFtJ23P1adkVO)9b5Msrkp1A60GXUmLaYvPtM5NJA51LCrNvgU2bUp1YZuIfkLxEr4AhV(vlVCRFlUMgm(1Vnan5ZXEFbmMhh5Beqti7)fgWKbV5TbOjINYngWuAA0DzaAI(PELb0LpMkgO7YaOHcN8Dgqx2zQ851Eza047FgU0aofReHs5bIOdFp(osiz3Ir)zX)fWY625F)d]]
)
spec:RegisterPack(
    "Retribution Seal of Fury (wowsims.com)",
    20261203000,
    [[Hekili:TVvBVTTnx0Fl5lo2OP2ooDDTb1bOpOOyDOpbfZ9ZsMwIYInsIEIuXlab63(UuVzkkkAjNKwK58HT5WxUNdp8QlF5YzDU13Tw4I4yRRNnD2BpF20lMoDQ1c(DBWwl2GCUbTg(reke(3)fMhtwLWj0O0LlWOG0LuV0LFoj(U0Ld3s3YiHSXo0WrIUExaf5km)Qesa)lrwR0IeBd2XAX3(4x)4N(Y1xgVdcRf(exxCE)WmN(G)LPl5(40LfLnXJgJVfhNU0f7Hsc4Pl)43(A6sO40LMTAczIGHSjBqbixs0ejgobTjGnjzRnJgd)J3y4Vhd4fm6ma)yuelagVUWVPc(qyPlrUU0OtHFCd(o240LFcXrxQHNd))F57Gr858nSlNmznH7NSsm0MO00rGnHHd6nRwDXBE3mxpV3pgu)yQhjaMYqocIYgVjgdDEfIp3bfeyNxSDaHXptm3oxuWTazTrmgzDe21gLeJs)Zg9)vZNO3cql2yZa5ZM6zhtw7ZX0eweMX6JvCqm(oo8Je314qCeVYeZDj3sIW2mFcoW9mI3CFasU)4BIOBJgu8hBC4FyodZ5KO1SX16IDEtQmiWKa0D2aj8rrUSUzr5EuyWbdpj3I1Hl3k3FYQeppLAs2msMfmoncdtQHDJcvn)Xc)CZKz2Zsyyyw0ZETJ78Z7gFK6Ugjwuc0m7nurjhQ93zbnq4eqbRULe5s3M7lfsVfNz98chN93WWEWj1ka(Gep4KHfLTsiQyBpsm4iYGcxRku6bAMcqZubAw)bs7xicBzZP2H4amwaA1eVpn4oBgeD6gC50UMAir2qKP14Aqv9HwZPMkZx(TTheySMBvTkGXWGHC661b4SHTWOdgoC)tbJUF4(LVrqRAF4AA0c9tHd33KcdgEIchUxdfKfoxCinI4yhNO7ZgojeFLuGiSiWri6hWYfoUSJjDsineooK9Ii1UiLpOdrrOwdu(IyvTKckmehlI7SngX9pZJ6KWkczvsN6nzSyZfZNEFiIejw62ogl(j7QQcGD6HDF90XZoQIHjHvTa(vlkuqnhknaSJCffk4hMputLUWoifg61thDuPNYRhwZTu7YLdYke74tBSXzytEWbWUA(fdEIMtuxAVo65iCaqF18HQFJ9kJibH3g1v(icpooGEv1x510thkJBglrlgDC6qwtim4zwxWGX4qTAD(U11VhW7R5vNvAHZ85JEA8MpQMrB5WZqLyNCjjBA9yxqW)dn2HWcpMeJXI)BZRYzU09wLvGqtY)2vTgXOSAhM1nYPsT909bz2XJULQbXAfBcUYg2fSaVFhyEn39xbWM1zc1ATUlqdhIhdR0Xahpe0vfW1vRj4vAFNiqmSQMbgORAJuqPdDHdmFe4u2oj0xVjw0Ohs0OLlkCE5crCFSTtCcd5IJL4GMA1ZGDw80YgUF0LwRnqSgAtGZkEViM1QEb3wcZLg2eV8Y3lG5n70A3uBl3M7C97MObYn2eHrcebbXKGxezR6sUae)7emm9lFTEHu3Sf8atMKFSfd2)Kca0fHFqrrAVpUlnDXyklOCFJn1ufN)sJ7aRLHD2SR6aFw)g46g3Z(5nU3nYkxjU2sYzBLFJd3wSD(ZNk5VlTrM67QjxYMPT3wlUfhZGwPKHjX(byIervtEHcUol7x4i0QaSR1)ZArUKyNNTRmFeRfoXeooMGSw8K4HzTGXXByvSrsUfLidVQUBq4lt8J1IQkT4GSiqOSgT(KwlYuyb0IESq4TbKOWDtUZ5EMvw1KkoRRQ4H6U(Zue7MOaTQ0txNJwzpQAJefv8RZnwrElnzRAz3r2G7p5k6YqMUz2sOKZ)v)qQ3zoRTuxjO3fTqVQCJ1pU1VuQzIyVrHyQ(JLevkPz9JQnZ2Ma2FRhWUlxA9h5g5Hta(B3xuajciNcnz43)bY2x(Zem533htM1lMCGzYtWK3PWeP4qTFGrZzTtI6kh5nFHoPH5UL6aQ8(o6BSluNo2QjhGpYjbSJh420jUnFKBnN5UBh6w3PUfkleIUBsRCUcLv3NMC68muivxzRnHSkzIVOIAur1fTBtfBKTXxutnQP6EmKckwYe9zz8jnnJpZeYD78OUwv70gxFU62MQ61okQDvj10i8GYJWrYuIqVv3VOS0(4NQYh4SsxYny7jR8xv2k)vNUYNzELnUCcHkPeLq9GgT61(yKgZdlpMpix9J2562ViQRpx9mDTFJo)hxSmEQp5Rknt2mCa0xKTkzR6w4YUQTQhPUPlBZO9eL3mfzMUqnJMR9CXy6sWm7OOpHs5cqBvAqo0LxnzVThJSVzs)QLET2bUpzFZ4fmILZUw741VSVvO(YFdRrYB)II3n1lBIY4OZQ8UBZzQdZVkHOBBCFa5(lNDT8LJbMP(4fAsQd95nyYFR2dyOjK9)9ny8l5gpEHMi(qEGd6UX6sS192fAI(d9foO7YRRyGU3UGgk8GFId6Ue7k)FTVDbnFa8i8ghSkcdJs4(uik6FGVHeqsxo8Zf)F8vw1w)7]]
)

-- (1.0.0 settings) each priority's stable id: the store keeps its setting values under it, so a renamed pack keeps
-- them. Hand-written, never changed.
spec:RegisterPackIDs({
    ["Retribution (wowsims.com)"] = "paladin-retribution-wowsims",
    ["Protection (wowsims.com)"] = "paladin-protection-wowsims",
    ["Holy Shock (wowsims.com)"] = "paladin-holy-shock-wowsims",
    ["Retribution Seal of Fury (wowsims.com)"] = "paladin-retribution-sof-wowsims",
})

-- The hand-built lists the wowsims.com priorities replaced: a saved choice of one falls back to its spec's default.
spec:RetirePacks({ "Protection", "Retribution" })
