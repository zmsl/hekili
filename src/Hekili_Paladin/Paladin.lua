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
-- the in-combat calibration replace, as wowsims's logs at its pin (f93a490633) measure them at 60. The spirit part is the
-- not-casting rate less the casting one (outside the rule only the not-casting ticks run, each the whole gain):
-- Retribution 30.13 outside = 18.13 spirit + 12.00 casting (the buffs' mp5 in the casting part; no Reverence in its
-- build), Protection 0 while casting and 16.5 outside. Forever's Spirit regen is `6.25 + Spirit/8` a second
-- for every class (wowsims mana.go:75-76), not Classic's formula. Holy Shock known (the Holy Shock build, a Retribution
-- spec on its own gear): its own log, 3.013 a 0.1 s tick outside, 1.744 casting: 30.13 = 12.69 + 17.44
-- casting (Reverence 2/2's 30% of the same 18.13 spirit regen in the casting part). The Phase 1 gear has 2.4 less mp5
-- a second than the a4bb3482df set (32.52, L2173).
-- shortcut: the Holy Shock seed bakes in Reverence 2/2, so at Reverence 0/1 the casting seed reads high until the
-- out-of-combat poll replaces it, upgrade when a build without Reverence 2/2 is shipped (L2175).
-- state.spec: the functions run in the state's environment (the file's `spec` is the class). The core resolves them
-- at the build, before its talent walk, so the Holy Shock build is told by the spellbook (knownRank), not talent.*.
spec:RegisterResource(Enum.PowerType.Mana, nil, nil, {
    fsr = {
        spirit = function()
            if state.spec.retribution and knownRank(HOLY_SHOCK) > 0 then
                return 12.69
            end
            return state.spec.retribution and 18.13 or 16.5
        end,
        mp5 = function()
            if state.spec.retribution and knownRank(HOLY_SHOCK) > 0 then
                return 17.44
            end
            return state.spec.retribution and 12 or 0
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
-- CURRENT cost (after Benediction's cut) at 3/3, counted only at 3/3 (100%). wowsims 09ff1b358c follows the game's own
-- counts (702 in-game reports; before it a4bb paid base x (2 - cost multiplier): 210 x 1.28 x 0.6 = 161.28 on
-- Seal of Command); the 09ff log: Seal of Fury (cost 180 after Benediction) 108 = 180 x 0.6. Below 3/3 the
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
                    -- refund 20/40/60% (the talent's curve, wowsims's spell data) of the seal's CURRENT cost, Benediction's
                    -- cut taken (09ff1b358c: seal.spell.Cost.GetCurrentCost() x refund); Justice's cost is a fraction
                    local refund = (cost < 1 and cost * BASE_MANA or cost) * sealMult(talent) * SJ_REFUND[sj]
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
end, {
    label = L["Any Seal Is Up"],
    doc = L["Yes while one of your seals is up."],
    category = L["Seals"],
    type = "bool",
    say = { yes = L["One of your seals is up"], no = L["None of your seals is up"] },
})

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
end, {
    label = L["Time to Main Hand Swing"],
    doc = L["The time until your main hand swings again."],
    category = L["Weapon Swings"],
    type = "seconds",
})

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
-- wound or crit) adds the mana. Live that is idle until target rows are plain again (gaps.md), so the `now` books it
-- on the top only (`mayGain`: hi holds the landing's mana, and the regen pins learn no window holding it).
local function holyStruck(landed)
    return function()
        if talent.shieldsworn.enabled and equipped.shield then
            if talent.shield_specialization.rank >= 2 then
                if landed then
                    gain(0.04 * mana.max, "mana")
                else -- the belief's `now` (the sim's state has no `mayGain`)
                    mayGain(0.04 * mana.max, "mana")
                end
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

-- Shield Specialization (20150; wowsims talents_protection.go applyShieldSpecialization): a block on us, full or
-- partial (the reaction's `block` covers BLOCKED), restores 4% of the maximum mana, at rank 2 every time, once every 3 s
-- (the Protection log at 4348258107: its 19 untagged 1310925 returns are exactly the blocks 3 s or more after the last
-- one); rank 1's is a 50% roll, the top only (owner L1397), its cooldown then unseen. A block row on us is plain live,
-- but it trails the block by 0.389-0.565 s (Latency.lua wound.taken, measured on wound rows, extrapolated to blocks), so
-- an arrival gap is the true gap within SS_SPREAD either way and a gap near 3 s cannot say whether the cooldown ran out
-- (review I1). Two greedy chains bound the count of returns: lo's credits a block SS_ICD + SS_SPREAD after its own last
-- credit, so its k-th credit never comes before the truth's k-th return; hi's one SS_ICD - SS_SPREAD after its own, never
-- after it; so lo <= truth <= hi, with no cascade from a missed return and no starving under dense blocks (each chain
-- keeps its own anchor: not one timer for both). A block both credit is a `gain`; hi's only, a `mayGain`; lo's only (a
-- return hi already took) a `gain` too: shortcut: hi then holds that return twice, wide by one (it holds the truth) until
-- a fact; net it if a pack verb ever books lo and the estimate without the top. Each anchor is the open time of a
-- `combat` window (belief state: closed at every build and combat end): with none, hi's chain is ready, and lo's takes
-- the `_pull` window's open (the first Drain in combat after the pull or after a build: every earlier return's row came
-- before it); with that one closed too (a reload in combat: no pull seen) lo's anchors at the block without a credit.
-- A block row the client never delivers desyncs both chains from the truth's cooldown until a 3 s gap. The three
-- windows are this bookkeeping only: `unlisted` (no options entry, no priority line can name them).
local SS_ICD, SS_SPREAD = 3, 0.565 - 0.389
spec:RegisterWindow("shield_specialization_lo", { duration = "combat", unlisted = true })
spec:RegisterWindow("shield_specialization_hi", { duration = "combat", unlisted = true })
spec:RegisterWindow("shield_specialization_pull", {
    evaluator = function()
        return combat > 0
    end,
    duration = "combat",
    unlisted = true,
})
spec:RegisterReaction("shield_specialization", {
    who = "player",
    outcome = "block",
    now = function()
        local rank = talent.shield_specialization.rank
        if rank == 0 or not equipped.shield then
            return
        end
        if rank == 1 then
            mayGain(0.04 * mana.max, "mana")
            return
        end
        local lo, hi, pull =
            window.shield_specialization_lo, window.shield_specialization_hi, window.shield_specialization_pull
        local anchor = lo.up and lo or pull
        local sure = anchor.up and anchor.elapsed >= SS_ICD + SS_SPREAD
        local may = hi.down or hi.elapsed >= SS_ICD - SS_SPREAD
        if sure or anchor.down then
            closeWindow("shield_specialization_lo")
            openWindow("shield_specialization_lo")
        end
        if may then
            closeWindow("shield_specialization_hi")
            openWindow("shield_specialization_hi")
        end
        if sure then
            gain(0.04 * mana.max, "mana")
        elseif may then
            mayGain(0.04 * mana.max, "mana")
        end
    end,
})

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
        targetOnly = true, -- on the player: for no single enemy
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
        -- DB2 71619: InterruptFlags 0x8; wowsims EV-0334, 2,303 of 2,304 that ran, 171 of 18,558 that did not
        restartsSwing = "cast",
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
        gcdTime = 1.5, -- a melee strike (its defense type): spell haste does not shorten its global cooldown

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
        targetOnly = true, -- around the player: for no single enemy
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

        -- The 879 ranks (Holy) hit only an Undead or Demon target (the DB2 tooltip; wowsims casts none: its
        -- target has no creature type); the 415068 ranks any target, still a living attackable one (L1160).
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
        -- DB2 71619: InterruptFlags 0x8; wowsims EV-0334's rule
        restartsSwing = true,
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
        -- DB2 71619: InterruptFlags 0x8; wowsims EV-0334's rule
        restartsSwing = true,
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
        -- DB2 71619: InterruptFlags 0x8; wowsims EV-0334's rule
        restartsSwing = true,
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
        -- DB2 71619: InterruptFlags 0x8; wowsims EV-0334, 136 of 136
        restartsSwing = true,
        cast = 0,
        cooldown = 60,
        gcd = "spell",

        spend = function()
            return 60 * (1 - 0.02 * talent.benediction.rank)
        end,
        spendType = "mana",

        startsCombat = true,
        targetOnly = true, -- works on some creature types only
        known = knows({ 20066 }),

        now = stuns("repentance"),
        handler = stuns("repentance"),
    },

    -- Turn Evil (1328370): -0.5/-1 s cast, -5/-10 s cooldown (its three ranks override these; same costs).
    turn_undead = {
        id = 2878,
        copy = rest(TURN_UNDEAD),
        -- DB2 71619: InterruptFlags 0x8; wowsims EV-0334's rule
        restartsSwing = true,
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
        targetOnly = true, -- works on some creature types only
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
        -- DB2 71619: InterruptFlags 0x8; wowsims EV-0334's rule
        restartsSwing = true,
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
-- swing is PLAYER_SWING's (lastSwing, plain in combat). No aura shows this span.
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
-- DEFX: Divine Protection (full immunity for 6 or 8 s) is a pre-level-34 line, so its slider hides once Divine Shield is known
local protection = spec:HealthOption("divine_protection")
protection.hidden = function()
    return state.action.divine_shield.known == true
end
spec:RegisterSetting("divine_protection_health", 20, protection)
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
    20261225001,
    [[Hekili:TZvBVnUns4Fl5lo2xt9lYTBVnyva2dfhU9qVGIl9ZwMrI2wn6fFIujnab(3(nuYsIKIK6fBNuGQwGwVIKZZdNrCMHId3vlw9BREWdrXRU3AU1Nwyz9JZNVy1d0x3Jx9WEK7tOTWpIqHW)9)IPj(pMs9JJoSE8lXVq8djtDJdNW66RbXipM4Em1pG(TOvpQuYK9y3vp8RF9x(6p)T7VnPsKREyNVNhoFCyIRj8U9WA6o8H1hF2SnXj4NXjhw7H3GsdOhw)1F9xoSgE8H1Isj1FgJbKz7rbip)OzCmygAFaz2rrmf(dtbHhm5gaSeuejaMmEWVJzG7toSg55fhDn8JNWVsMEy9pJOOBvqQX)NV9BGq2rP7j3oB2wF6U0hzZJzsDDcitG7B(8s0p855FA5YFAXuq1MeVXpa0)ixgljt3NGHb)iIA7IccCYFStGpHEdZqzZEWZazDqeI)2iSNdknbD4FxB8FN9m1sa6XEhcgf4eVXb6BikYR3JpXF7okooLeHjKUifxeHwnh(9uVT4qCeTue2E(p7hHDi78XbE34VXEhajD30NIIFjA0X)WEx6xSjyk1pAlzQWqCY7sPabMCSDqNtXzpStITAyhf9ORYfTiU5sIh2a0RoSbb6zs7qKFeLG9y6MnsqLUNhhcnocdVTf2oqk7E7riVJzd8MucgEbyJZwxp7fTdrUHRW6WEc0nN9XzMMEk)kjOacMmbxa4iI)ZyhFkoK0hCuigfG5ged97f)iV4xYFNpm(zCge5pCA2FguXJUs4bGJh8ORgF8zpYSryNn(jWcgc8WTWiM0mqwsazjdK1zcOLsaTugOLDhiLUmyYYHg7eIdWygOJlwaUlo4vhc4R)jCUD7nvT4h5aU63IfGQ0Zt9xekfFHZUnPjVwi)S1kcnaZHrJPXB3gGZM2mHoA84MT1tEBCZ2jXoPrhpb6LEDIjvcmojI(wDEoA8vse9T68uStlL6ubp5nbHOFpoXbIChe8yaewWKtaQFi(ooxZyMRYCb46rg0)9r)7HdJJ8DDssv5wFqJF(14mLSMOpdQ7ZV6ox9b55Ig8R8oQ23HcdXjS4JVKGO7UztSBk5yO1col2LPSDfyp)TqKFel5xNem7NK7kFaeLa799ZNAneRTF2KkcjKItzAqh5VBCCaih(goAl(I9yfn6bBcLjOVF(KbltVSms7iNzDQ2Qg02v2xlSz7Rhrrbmvp9fidz2idynpfhHEma7v0QKylBwmb2Iwb9zTSEfqvz6VI9ilp4RYAdM1Jv)c2i9VGD3CZkgo3iM1aJhBwb(MqZ2xFeGRFZOyzton6U3gRtPQ85LlOKD3XwcDLrs8MwoKdf2DxCDldHICF6o7ftmm8ZI5xGdfcpd9VSSrc(LfzZ)lGJPbptNKNjbB1PSmSCH2vMDs14crPfWslVpvPB(TCPf7YnpYqRNYc)MMunWAdlnVZEjG(yPL)fDr4vuPfLWBNghM2Gnt6t4b7XYQTVZOllih)jz)ZGtL)e5urZPcanIDZvUz5NoOApxQw8FeN46tchuR9uTQopuRwKOUzx6A9o22yWwk)y1IoUngPCsBcwbUrNgI(J)Mv1P8X()1plsBUtDn7bm6LphLBH96rjZefY1C996MGm7Jy(CScefESj4k6yBWc8s5c2ZC3usawVntOk072a9g)eme2JaViHGHkbUQwnbVu)BfbsIH3H1ZavnBKcsdOnCGSdblu1tc1TBIf1gbhn0Cs12flxO7WoUjPeKhoHJdkAvndQK41fDSz05CjK5mPoW5(yAcXSE1j4aFyEXH1Xl)5ncyE34quv5iyl7RTgAC7yTHDFyKnrGx(Rhz299enCvOx2QDqxJ31YhF8PtFT7V6e3GelN5Q5olSy5PVct3)xkgwNWFW2HXEzzWbiMM)1fnq(RkyFdFNQl03Wrr6nJo(iLhp9TMoNyPSPQVlPY8xUvDsenVlAn2HS1LYwcREAjo1TE2qogksw8DvL3VpFrxu8l7MIVqVRib53dft1mRyRbc7rGDCzS6EXji(o7fZ5crWThnXnSXLoATrV6HNXjeOxsLmiBdkewLfwGn877ZQCXJgGv)JIIJJRpp4M4tXj(OvpiH0kk8VpOo1btIwo1uEioTKxb(CVLgufspToKDp7vgyl1aw9utRJ4PK(kd7Fqd2QYmTo6NA(Rmg8J6yGQmtvqHtobwgj(KgsOoZ06S4CKbB(kbbVwQwaK7PXjVkGZchYtNwf44edHRng(5oioO)P49KsTaN3t2t4N2YUrn4hTY6w2y5s(s7UOQHhkJZr41wMpvg7oAn9WzlKZcWWl)8yrQ81uZaB1zdCtzg0yQbN7Cd(4TKcZGlQ9u2DEn75Y2Ap7BchVNA72PuOSqNzLYVPy6cLYmpnBUeFvvk5gdKlxJ49cUovI5Mc1Zxa5DJjTV0ZnfUVS2Y7g4TSK0vfMx(DYcMWvZ5DJl1lwDvb2nbRFzDS2DK9LlJDg4)ulbxr9P3ngOVa3z04V3KdjoQWxY48C4LgpUHMQxCgt(CtmXQtmPNLipJjWgpA2lDhOsplI(mQi7oKZ9S(tDXCfZZXDPdxkFhCCZZQKnzCr2FPUxzRcbOIUfbD5ka)ZCf43UZ2QLhULPt3Y8XBP48TA3bC1Ut4s1rCLzMKJJOZmPVu9fsb6IumT)f3ejhQvNjIVA(hmkxyJsBZcPSG)hSixylsBtqR2DcyWYCHTmYzVYfNVGVQVnax0RdWFHnkvBwruVl8rkUFHC6(LJQAIOmPn5IS7KQYUbZBNnVmBN8gKkSDg(EKM)yTFKx6Ggl78QBDqFQR0556ml5DY1YpTxZx3GE)DU1FHdEhVXbN6vo4uVZbnA9fyHqLnFYx6GtY11GVRU77sVJk(qtw6)shDDPA1AXgpkJMwSA8OoodYVHRLWh09sO551L9MjO9Qj0)7MqFcICbUCcdoF(OD(iDwFcUGK)aN6plSbfFRv8g)iZ8LCuMjq(JxoycU0MGY6WIP(L)WKTERe98Ar0CYbwz8s(BZz4CfKcL0qXk0IiOLxwI26mXk)qT1xGXMoNBnIUAc)N4AqUP8gyXgZ1nAkn92Oy4lcF96L(vQ(MQkGcjNPp1dCxkvFtN6FH8YRXE941Ts1)O2N3RRcvEfwYfKzLlfEru)fF3S)cd0K50Opj2ZvuYNgSogfNQRLGjDF7fM4QudfrH5OGAwnu3nsb5BX6efFoOpURDXQJtgukDxmSS9FHFYpW)W6X)ZJ)fQzwZR()p]]
)
spec:RegisterPack(
    "Protection (wowsims.com)",
    20261225000,
    [[Hekili:LE13Vnkoq4)w6l9A01lKKUB3R9AEONwTA7QEvRe9zahSj4loyK)rZfPv83(n2qadbYs6(slz8mFFZyg)n4G5bVg4JrksWllMT425lw8XzZMf4R2Ntc8ZrXBqRHhYqBH)(DbxrIvuEwr0v747K0TYPX8TtmEUNXrydAR0uM6PSGv9cSmNedi94Zp(5NE5(8Aed8tPymPmmIm(eSDFrKkLuevzZlHliVrefryscsZufrp(9NlIaZfrTart9m0l9YrmeMM51qVhkNj9Qayk8JPa0Sjxdujqzsguiy4zUHAQSicHX8SFdEydzVCAr0Nrk099Ksx9pp9kasQsLlV3ZBnvLQxzQcVoUobWeY8K7Ub9H7MD7n38P5gyPVrZGsf2Cim81ngAQlW4ZO9frMk8ROmSem4R4zea4TWZFLGyQuPXcqrgU0cnBnacVCJzhIQQ2Vy8Dq2AdbO)1ucGSm1yKNXGN3LszedeBOmArumccxqqaQ75AXHqlIOGDOkxHu)Ljic8tdhG)zCfKvAjX(wCBr0ka2uiXMcDrcEcGFGpYwAYP5csjklf01Pkcxldt0I9xttwEXkDsY022NQZl(2rb)7l9eeLGUsBwiePfiha6SYGqiHslKNeczDySqlryIObM(w1fQLy7BUqz5BsiUQD5nz8Dzxw9J8y1dlLeLcE)iN2kKWQT2daczu16nDXNfSnHvb9LxucDBElrYLwgAFOjiBZ2Oy0nIAYSBBTPYz)YSHx3fpksQDF8mK2C24AOJeE)LeUogVC(4y0j8EE7KwEmlm3Ek79IFdc9qHbtqZIKjPVrcPkYw57HNEGPhYaZ5mKqgUsZ2HeBAZu30QNKX1L)vJxt2sYud7IChnrfoGJMc7Qd9R1(uwK)iMZzy4bNfeKTiAM8HLx1ZIy4yVbO)y2KjTYGQZ0wfNeESwUCHL4wN4T6ohW38xtBEyLHlV4yF15Tyjg(hjUmdA1)Wz7H2wE8MYIvHyMKT2DcoCTGRbHtsgAfJG)bMyjRhp6qzf0wLOQ664LbzXnexZK)JlIPYTfFlWhMyjbZDgUZOsL0(ffLdsHhFX(fgvzyWFFqAhCX9CzGFSa6yeue8Da)0(1(0fduqUCAQC)yJ3bDNLEPjDUzG0Xvn88YKXRJA4)ddWFTq55r(i1xnm)Xom7C010quNjocONxUCSYRH2BpdAB0vpFMpst2q(Ngj59i2EEzWWQ1M04phzA0vn3e7DJm2A9DtqZNnYOQ1BTr1vwyOO6mfWDRAq9)FPba2SRRsIdP)YA)o1MZkb(wHyJiMjbgs7WDyH1XHoK3m9O9w2pFkYPhJyjT757oKwQO3QE6E0SDe2rnw)6Ek6GFhM9ey6E8R)S8tnGP9ndC3fg4MdNAes3Bj0dChFpItneOV7lCmOdCRc7UaSpG0Quoe2HRJD1xQUmPD5G)p]]
)
spec:RegisterPack(
    "Holy Shock (wowsims.com)",
    20261225001,
    [[Hekili:LVv)VTTnt4)wYV4pWYK)i9J1GQb0xum0w0vma3FwY0s02Srs0tKY5nab(V9DuusMsIIwY2jDZjfi1rK8EU74jYJ3dTZeNV7mZhXXoFB64PVzY0PVE84joZ4pSb7mBdY7o0k4drOq43FIg8WU5Zwt9UB38b3tVNrczwE0WHIU(qaf5le3Iesa)Zrol0kz2gSNZS)6dF9dF8ZF72ympMSiHtOroZwt89XYXHzEMW72DZ5RX7MN9SrlPX4T44DZ9Xlrjb8DZ)WF91DZHhVBEzPKqgj0a2OnOaKpjAKIgmcTjGnAn0FxMO7wWFBbYpy41aEXOiwayp(WNPc8jSDZr((0O(WhUd)aZA38pI4OB1Oxd(Zp)DqiR58nSBhnAfHVozHWugvPRdbzcQ)Y3Dd6vVB8BU5M3oXc8UX0LKayka5juuM1Mymm4fiUThkiWv(y3acJFTyUYw8GTGY6IymYQiSVlkjgT7l1g)VypsVe8qmUldhG9atg(ak4AYsBgMZjrRywfY9hj(RWH4iUD)iAeUFVRe91nztNbRUipaIxLbzbs2BrXe0IaSuQBftJjb(UX4LXy2APvSjjgBp56TOGeS9GbdUIJcaHzLQ20LUGQgII8TWrcj5)yHci6aazw79l3GD)yYQ1CmnHfHzS(d7nyGuRkeCPoyDxe9(OExTiz5Yg6rYMHpcQ3HLYJgesmoerIyV3EYyqLAJWk6Kh4rXEXO0)q2MhLg4dFOCBzy872gL(kp)HDvfuExSIcO0Ytn8W6d3H1JVSPoOaWpWCQ5iUEvJ4khz17QNQqwnXS5swx0AEB6JtlnYh1oqZXMLfW5lQmxUneq0aSNuK4Pa5rh9vcuXpfltcld7t2sIWGAtWb(ILzxdJIVoBEo7p24XF)(1Flnexzx0isyRkoo9HDsS7hwMO7L7gkHRusQWgGEWvmiWuzTdr1ruawAaAzOu2cdWHXHTAGnPdBhifDV9ii7y6aVoHHH5WLUWKhSxvRquz4AMDepb6M7gA6uZrk)9sqdeczc5FHJyKTyxchhYogC0ignG5fqH(DpjcEFqUBFif6oN6gc5SGDNkat2SvLwa3EVRAOjiBomSaBwRleZGy3LKyrUqWdxjwSRKAOnDMssvT7HOFqJDHeqdcwea58yAgHtcX)UY7jyrCRuaE(SEd40vRcWPwGizOEdooRDOPfC00ajYfYeEv64AeXhnby5fIWH0iINBCIUO(xg(aPbblwJEHhmim7gw34LHdy)jFQ5aUqSq1u0UEj1lHzp9sY86WzPZpSQL2ZPEPesRi6lO55S84wI2sJ18UAhp1aY)HHxwZ3cd7cA6Enkmehlov19WsxRZw4soxNJE5UyjEN3E8JIZMjoPHB(X0kEaKfi2)xhBn9IzQh))PXEew4LYeVL4)RxfvBLsgN(aH9kpEx1wewx9cyMkK(k9T)HGmnr5Tuniw6XMGlVJTblytApyotUlDfaR3Mjul172anCwlm8Ucd27ebdTc46A1e8v6FRuGykSzDZAGUMnQcvgqB0b2AeeE2SsOVDtArTrOOgnu8D78cjXxJD9ItyiFCSIoOPv9AGcdb5D8WOl8czieiQszDGtF8brmTxDcU7jmFAyD8Kp)Gak7wvelL8NT2cexkB4NOk8AsRuCbzstUo()sRv9EtP0Q4GV9VtWqaU(Icfs9H0XPrGKtK5J2ggTmTDrVSg1wROBB7XDY3kRufSl2lB3xCMTfhZGhwHnvXzmycsxlPBWd(wkZUzozN)NZmPA6kzYTIL4mZlgo3nCCeNzpToeNzmoEdRqbLMnGVIDxsBQ6Nm7OCML6JbNKdh(3mX0DQWtNV3dxEqISx1FxqNdurPoumDZb1hiQwvd1SerjZd(vzfS6qZaTS78j(T5J2YhkNkY4VxN)p38Yp2C6NYIN1EcArhceZ6TGK3JwVpp082sEEpVe9AKtTosQ2rZ1Qbg26efBNnfq98fDJWTgO79zGV3Jo69ey89Gu(E6C(Eodq7efSNRGYtc0JpqSgZVoZex6fXsQg22Oe1KQBACyk70rnSaQBmd1EoFpk46eLXc15vnOoQec3nnP9ujlW)1nTHDoxXDd8wsXSa53ubzLkwkIkk0efoK7MUuN8zbSVTdWskOcT7itQslTa8FRLGRHV5UPbntyTqnExNYdpxPuP3wvBoUIODigTf65KXneDwLsd5Ho0zaPIPAABn52BMkCv79zJ2pJR(QPL91z0yHgnxPXuhw11JBYHPYu(lmxu19rmhtPqK(lm)u1n4mTKxTf6Eb4FQUbCt(NIcEyQue)x0bunpGlhRRHkjPwVKjvthzV1)Srf)pBNJP9Y1ugmHxRAEufjTTxnVKcKeMC1C2AClzLBbq5cews9o8XhpZxaGFAEUPnLe5ER9clwzQHYeNJR(BgWZ9vd4NJlAFeqzVqXsZYAs0urjYVsbxwrnCX3ORSVtuMk1TXLRfpVo7X6QWZExxB42jTkscMAALwOFtJQjS3kni)RZvxqUUuuO0rtJgC25vptLqBvn)Cq7DBOTjLX6MbUl0EBQgC5YtYxDZ41nAVLE)gcnn48REXzQRph7vRXyjpvV8m1HS73Tgto86xCM6iEkxUgtv4u39MPo6N6TRXuno1EVz0OcN81Rrx5olI51EVz0e7FgUFnozReHs4Rfzh(j8DKaYU5d(JSVOVPn78p]]
)
spec:RegisterPack(
    "Retribution Seal of Fury (wowsims.com)",
    20261225001,
    [[Hekili:TV12UTnUw0VL8IJnAQVO0ltdQdqhmO40d6euCCFwY0suwSrs0Jiv8jab(BF2u3mfffTKtslkCEOTj8YET5IBU5LLQ9m7VBVWdXX23yn16DZSSE70PZSxWVFd2EXgK7TO1WpeJIG)()H5jKvPCcnE3Yfyu4ULu)Dl)CAY97woClDlJeXg7sJgj669HuKNW8RsjH8VeBVslsSnyx7fF7tF9t)1xU5QK9qyViG45HZ7hM52h8VA3sEaE3YIYM4ttW3Ht2T0d7Jsd57w(PV91DlHI3T0SvtjteEiBYguiYJeprYdNG2eYMKU1HrtG)4pg(9XaEHJUaWpbfZcHXRh8ZuH)qy7wI88OXNd)WT47zJ3T8VqC0vA8ZH)9x(oyKaoFd7Qjtwt4bPRedTjknDeyty44)HlrV5dtF3Lx((zJb2pH6tcHPmKRWrzJ3KGHoVcXN7IcdDYl2jKW4xiMBNlk4oWzDqmgzDm2ZbLMG29FB0)xnFIElaTyJddOphQVtczDahttzXygRpwXfX479HFK6TghHJ5vMyUh5osm2HfqWHExq8NhaqYdgFBmDB8GIFzJl)JZzyoNeVMnUwxCYBsLbbpPOEGZ44Sc7Lz33Tctp4SCtxh3CljdBi6EhrNqXESUHOCpQaBvQVVcuPBKXHXPXyiAjQBGu18UJqEdZ64fPmmea47S21B(SUHOu31m7ikbAMZgA2uZrA)9wqdecBcjgWXmYDyhchhXogC0ygnG5gsH2TLe7r3MhZhrVdNbrEHJZ(DGIhCwTcGeh4bNnSOSvI5iSJpjbwWWGcxd9y0HbYsbilvGS6pqAxjlSLdN6eHdXybOdlxxeqdV3HbzrVfNtNpORgsSdKbDnUguvjeAo)uz(YCq(qc8s7NfcxRcymmyiNUEDioBylm6GHdp8uWOhgEy6Be0Q2hUMgTq)u8HhA6cdgEMIp8GgxqM4Iq)qSh1gCy4QqihRPvuCse(AP8CyrENCd46XoLynpCenM46KKQlZ2l8KCc0wsB(cjvFjyekg9YkVdswbOOiCIiB92eep4cFQBkRirFP7uVjJfhDC(0hIqKyXjKCsWIFKDDvbq2pS3RNo26KkZVew12MSAR0cxZLsdb7ixrbd(X5d1uPhC)aHHE90rNu8P8PiQfwQ9qgdYke7gqBCTi4K2W1RVE(LdEMMtupquD0Zr4iG(65dvxJ9kJibP3g1v)rKECCi96Qv514txkJBglrlgDAgqwJimezwNWGX4qTCD(fD0FY5hQfvNvArW8SrpprZNuZOT80iqLy3CkjBA9uNqW)FAIlHfDkrgJf)BZhQBU0RsMvGGtYx7QwJyuwDcZ6g5CP2E(HGm76r3r1GyTInbxzd7cwq0VlmVMh(RayZ6mHATw3fO9jjyyNoge4HGUQaUUAnbVs77KdKa7QzWd0vTrxqPdDXhybiiOSDNqF9M8Ig9qYnA5zGNxUrepa74MKYqE4ejFqtT69G9w88YgEy0L2RnuShAtGZk(GiM1QEb3wcZJg1eV8YpiG5n78AVdFlVv)C9NMObYnoeHrhigsIjbViZw1tdci(pPyy6x(XqJOEzB4bMmn)AlgS)zfaOld)GII0(kMxz65ev2q5HghQPkp)vgpbwld7Szx1bUv)g46g3w)8g37hzL7exBl5SJYVXL7ioo)SPsX7shKP(PAYPmlT92EXD4eg0kf9dfNhGjKzSg9cfCtM2M4y0QqSN9FAViNsCY1YmlgXEHBcHJtii7fplry2lyC8gwL3ir3IsKHxL3nq8LY6zVOQsBoqlcekRrBmP9ImgwaTOhlerBGtueUj358iZkRAIfT6klESHR)mjXUrkqRkJ01fOv2JQ2i5IkX15gRqvAt2QM(BYg8W6sPt)tDZSkqTxyZJcUEPlQWDUSf3rw1Z(5jDxVub(VPf8ReeTFG3rDufi)wfKvdWl9ejHs7NV0uHvbSVRhWUxVO(Jmrv7vb4VVJGRru1(5bTRkRWn(JdLDtYvKfuv2ho8fnpKAQcp5dhYtS6LNCK66k8eiRuDxrkbB73e2SiUs(UYD5Z3bxACUFpCHVOMpST4K9jX15UA0e(jwu4o(ucMElbZpMGMxtOBpNGU3tiJAvZ)3g12U2XYC9ZJ2v)gsRQ7J1gTklU8lePgIuDdztBr0yJHxyXcwSRhUOH80VWMAyt1ZmjTxtPNOxw6NvDP)nJi3FYY6CvTRNEZm1Jiw1R9UO2n7v1D6rj80jYuIGVvplSm1(0RT9JCwPlIj3U62)QK3(xT(2)Mfv241SeSKswc17n1Au7tHU3hNW3pQq9t2562F5YBSmCd1tlYY4TPLFB9mAt9Y0VqB6OTQNTn7TzR()SIPxN1O9eL3utvtVaRrZ1U4DMEfvZbk6vGmNaARsd0HoHyLJ2EkKR1e)vtp22bUpY1AIBRlhB741p5AlyF51WAO82vwy)uVSjkZJAvfD3wWuhMFvsr324(ielo37AzLJbpt9RDPPtDSFpmMI3Q9fV0eY()bXyCLCJV2LMi(y(IySnOfIUp2LMO)y)KyS1OjsLhO7JDrJl8O)MyS1Oqsv8V2p2fnlaEc(OySlsdJs5buil6)bFljKSB5Wpx8Fa0SQT)3]]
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
