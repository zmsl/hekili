-- Hekili_Shaman/Shaman.lua
-- The Forever Shaman (Elemental and Enhancement, Restoration idle, one spec a talent tree: Hekili:NewClass): the
-- Shaman kit with Forever's spell data (ranks, costs, cooldowns, cast times and durations from the Forever DB2 at build
-- 1.60.1.70338, wowdb), the totems on the sim side (C6: `RegisterTotems` with each one's element and duration; the
-- summon's `now` writes the slot's modelled expiry, which Families/Totems.lua answers in combat), Lightning Shield's
-- charges spent by hits on us (`consumedBy`), Maelstrom Weapon's stacks on Lightning Bolt, Clearcasting as a charged
-- cost modifier, the shocks' shared cooldown, Reverberation, Improved Fire Nova and Shamanistic Focus, the weapon
-- imbues (C4's main_hand_enchant), Rage of the Farseer (a talent under the Cooldowns toggle: its 25 s buff), mana
-- under the five-second rule (`fsr`), and the default priority, Enhancement (wowsims.com), translated from
-- wowsims/forever's APL (tools/wowsims/specs/shaman_enhancement.lua). Research: the class-completion research §4.
-- Unmodelled: the totems' effects (their buffs are applied on the summon, as wowsims does), Flametongue and Windfury
-- Weapon's procs, Windfury Totem's proc (a main-hand weapon strike, 10610, since hotfix push 114060: no
-- Maelstrom Weapon stack, no swing reset; it grants its attack power on the attack, since the 2026-12-01 patch, which
-- nothing here models; it spends no Flurry charge: only white swings and Windfury Weapon hits do, wowsims a4bb3482df
-- talents_enhancement.go applyFlurry), Improved
-- Lightning Shield (+5% a rank on the shield's damage: not a charge), Rage of the Farseer's +30% attack speed (the swing
-- family observes the hasted durations; only the swing in flight when it is cast lags one swing).
-- Also here: Improved Stormstrike (rank 2 applied by Stormstrike; rank 1's 50% roll is observed only) and its reset of
-- Stormstrike on a dodge or parry taken (rank 2), Nature's Swiftness, Flurry and Elemental Devastation (registered for
-- reads: their crits are unobservable), Burning Totem (the relic: +3 s on Flame Shock), Totemic Recall (every totem
-- down; its refund is not modelled).
-- The Elemental kit (class-completion Task 17; its priority Elemental (wowsims.com)): what wowsims/forever's
-- Elemental list casts (ui/specs/shaman/elemental/builds/default.build.json): Chain Lightning (its 6 s cooldown lifted
-- by Elemental Mastery), Elemental Mastery, Magma, Windfury and Mana Tide Totems (Windfury Totem only for a
-- pack that casts it, as that list's pre-pull does), Water Shield (one shield at a time; its globes spent by our spell
-- crits and hits taken, their mana a top-only chance gain: `globe`), Convection's and Elemental Alacrity's cuts,
-- Clearcasting on Chain Lightning, Revelation's charge (Lava Burst is gone from the game).
-- Also unmodelled: Revelation's proc (the weapon enchant's; read out of combat only), Lightning
-- Overload, Mindfulness (mana regen while casting: Elemental's `fsr.share`, below, carries it; Improved Stormstrike's
-- casting share and Mana Tide's mana are entries below).
-- From wowsims/forever's spell data, absent from the Forever DB2 at 70338 (in-game checks): Call of Flame's +3 s a
-- rank on Flame Shock, Stormstrike's cost, Mana Tide Totem's rank 4 (1325256), Elemental
-- Mastery, Revelation, Elemental Alacrity's Forever ranks. Also from it: Fire Nova's costs (the DB2's are wrong: R57a),
-- Chain Lightning's and Mana Tide Totem's costs (owner rule 2026-11-06: wowsims over the DB2).
-- Credits: Hekili (registration API, pack format and `summonTotem`'s signature, State.lua). wowsims/forever (MIT,
-- ui/specs/shaman/enhancement/apls/default.apl.json and sim/shaman/) is the reference for the priorities and the totem,
-- Fire Nova, Maelstrom Weapon and Clearcasting rules; no code is copied.

local Facade = Hekili.Client
local UnitClassBase = Facade.UnitClassBase
local L = Hekili:GetLocale("Hekili_Shaman")

if UnitClassBase("player") ~= "SHAMAN" then
    return
end

local state = Hekili.State
local max, floor = math.max, math.floor

-- The class kit and one spec a talent tree (ids the core's: Elemental 100071, Enhancement 100072, Restoration 100073,
-- unsupported; the client's one pseudo-spec, 1489, only keys the legacy profile the core migrates). Icons: the DB2
-- talent tabs'.
local spec = Hekili:NewClass("SHAMAN", {
    specs = {
        {
            key = "elemental",
            name = L["Elemental"],
            tree = 1,
            icon = 136048,
            role = "attack",
            ranged = true,
            package = "Elemental (wowsims.com)",
            settingsPage = true,
        },
        {
            key = "enhancement",
            name = L["Enhancement"],
            tree = 2,
            icon = 136051,
            role = "attack",
            package = "Enhancement (wowsims.com)",
            settingsPage = true,
        },
        { key = "restoration", name = L["Restoration"], tree = 3, icon = 136052, role = "healer", unsupported = true },
    },
})
if not spec then
    return
end

-- Rank IDs, lowest first (the DB2's), and each rank's mana cost.
local LIGHTNING_BOLT = { 403, 529, 548, 915, 943, 6041, 10391, 10392, 15207, 15208 }
local LIGHTNING_BOLT_COST = { 15, 30, 45, 60, 85, 110, 135, 160, 190, 220 }
local LIGHTNING_BOLT_CAST = { 1.5, 2, 2.5, 2.5, 2.5, 2.5, 2.5, 2.5, 2.5, 2.5 }
local LIGHTNING_SHIELD = { 324, 325, 905, 945, 8134, 10431, 10432 }
local LIGHTNING_SHIELD_COST = { 45, 80, 125, 180, 240, 305, 370 }
local EARTH_SHOCK = { 8042, 8044, 8045, 8046, 10412, 10413, 10414 }
local EARTH_SHOCK_COST = { 30, 50, 85, 145, 240, 345, 450 }
local FLAME_SHOCK = { 8050, 8052, 8053, 10447, 10448, 29228 }
local FLAME_SHOCK_COST = { 55, 95, 160, 250, 345, 410 }
local FIRE_NOVA = { 408341, 408342, 408343, 408344, 408345 } -- Forever's spell (no totem): from the fire totem up
-- The owner's in-game tooltips (2026-11-06), every rank: 65 / 120 / 210 / 290 / 375 mana at levels 12 / 22 / 32 / 42 /
-- 52 (rank 5 first, R57a); wowsims/forever's spell data (e2842f0a78, 408341-408345 Powers) agrees. The DB2's 95, 170,
-- 280, 395, 520 are wrong.
local FIRE_NOVA_COST = { 65, 120, 210, 290, 375 }
local ROCKBITER_WEAPON = { 8017, 8018, 8019, 10399, 16314, 16315, 16316 }
local ROCKBITER_WEAPON_COST = { 15, 25, 50, 75, 100, 125, 150 }
local FLAMETONGUE_WEAPON = { 8024, 8027, 8030, 16339, 16341, 16342 }
local FLAMETONGUE_WEAPON_COST = { 30, 55, 80, 105, 130, 155 }
local WINDFURY_WEAPON = { 8232, 8235, 10486, 16362 }
local WINDFURY_WEAPON_COST = { 90, 115, 140, 165 }
local FROSTBRAND_WEAPON = { 8033, 8038, 10456, 16355, 16356 }
local FROSTBRAND_WEAPON_COST = { 60, 85, 110, 135, 160 }
local CHAIN_LIGHTNING = { 421, 930, 2860, 10605 }
-- The manual-press kit (wowsims pin spells_auto_gen.go: casts, costs, cooldowns). Registered so a press costs what it
-- costs and starts its cooldown; no priority recommends them.
local FROST_SHOCK = { 8056, 8058, 10472, 10473 }
local FROST_SHOCK_COST = { 115, 225, 325, 430 }
local HEALING_WAVE = { 331, 332, 547, 913, 939, 959, 8005, 10395, 10396, 25357 }
local HEALING_WAVE_COST = { 25, 45, 80, 155, 200, 265, 340, 440, 560, 620 }
local HEALING_WAVE_CAST = { 1.5, 2, 2.5, 3, 3, 3, 3, 3, 3, 3 }
local LESSER_HEALING_WAVE = { 8004, 8008, 8010, 10466, 10467, 10468 }
local LESSER_HEALING_WAVE_COST = { 105, 145, 185, 235, 305, 380 }
local CHAIN_HEAL = { 1064, 10622, 10623 }
local CHAIN_HEAL_COST = { 260, 315, 405 }
local RIPTIDE = { 408521, 1239242, 1239243 }
local RIPTIDE_COST = { 150, 180, 230 }
local GHOST_WOLF = { 2645, 415233, 1238640 }
local PURGE = { 370, 8012 }
local CURE_POISON = { 526 }
local CURE_DISEASE = { 2870 }
local TOTEMIC_CALL = { 437009 }
-- Chain Lightning's costs: wowsims 4b0030a44b's spell data (spells_auto_gen.go Powers), every rank (re-pin 0.7: up from
-- 145/200/250/315; the Elemental log's 445.5 is rank 4's 495 x 0.9 Convection). Lava Burst is gone from the game
-- (owner, 2026-11-07; the sim dropped it at 4fe09d45b7).
local CHAIN_LIGHTNING_COST = { 245, 360, 425, 495 }
-- Elemental Alacrity (16578, aura 107 misc 10 on Lightning Bolt and Chain Lightning) by rank: Forever's
-- trait curve, -170/-330/-500 ms (wowsims/forever's spell data; the DB2's Talent rows say -200 ms a rank of 5).
-- IN-GAME CHECK: Lightning Bolt's cast at 3/3: 2.0 s?
local ALACRITY = { 0.17, 0.33, 0.5 }

-- The totems this file summons: element (the slot Hekili's `totem.<element>` reads), ranks, costs, and each rank's
-- duration in seconds (DB2), and a cooldown where it has one.
local TOTEMS = {
    searing_totem = {
        element = "fire",
        ids = { 3599, 6363, 6364, 6365, 10437, 10438 },
        cost = { 25, 45, 75, 110, 145, 170 },
        duration = { 30, 35, 40, 45, 50, 55 },
    },
    flametongue_totem = {
        element = "fire",
        ids = { 8227, 8249, 10526, 16387 },
        cost = { 90, 140, 200, 275 },
        duration = { 300, 300, 300, 300 },
    },
    strength_of_earth_totem = {
        element = "earth",
        ids = { 8075, 8160, 8161, 10442, 25361 },
        cost = { 25, 65, 125, 225, 275 },
        duration = { 300, 300, 300, 300, 300 },
    },
    grace_of_air_totem = {
        element = "air",
        ids = { 8835, 10627, 25359 },
        cost = { 155, 250, 310 },
        duration = { 300, 300, 300 },
    },
    mana_spring_totem = {
        element = "water",
        ids = { 5675, 10495, 10496, 10497 },
        cost = { 40, 60, 80, 100 },
        duration = { 300, 300, 300, 300 },
    },
    magma_totem = {
        element = "fire",
        ids = { 8190, 10585, 10586, 10587 },
        cost = { 230, 360, 500, 650 },
        duration = { 20, 20, 20, 20 },
    },
    -- the party's melee: prompted only by a pack that casts it (wowsims's Elemental pre-pull)
    windfury_totem = {
        element = "air",
        ids = { 8512, 10613, 10614 },
        cost = { 115, 175, 250 },
        duration = { 300, 300, 300 },
    },
    -- 5 minutes (category 591); rank 4 (1325256) is Forever's. Costs: wowsims e2842f0a78's spell data, every rank
    -- (the DB2's 10/30/60 for ranks 1-3 are wrong).
    mana_tide_totem = {
        element = "water",
        ids = { 16190, 17354, 17359, 1325256 },
        cost = { 10, 20, 30, 60 },
        duration = { 13, 13, 13, 13 },
        cooldown = 300,
    },
    -- The totems below are prompted by no pack; they exist for the player's own priorities. Ids, costs, levels and
    -- durations are wowsims e2842f0a78's (levels agree with the DB2 SpellLevels). Elements come from the pin's
    -- SummonProperties slots (the summon effect's Misc2: fire 63, earth 81, water 82, air 83).
    stoneskin_totem = {
        element = "earth",
        ids = { 8071, 8154, 8155, 10406, 10407, 10408 },
        cost = { 30, 60, 90, 115, 160, 210 },
        duration = { 300, 300, 300, 300, 300, 300 },
    },
    healing_stream_totem = {
        element = "water",
        ids = { 5394, 6375, 6377, 10462, 10463 },
        cost = { 40, 50, 60, 70, 80 },
        duration = { 300, 300, 300, 300, 300 },
    },
    fire_resistance_totem = {
        element = "water",
        ids = { 8184, 10537, 10538 },
        cost = { 75, 120, 180 },
        duration = { 300, 300, 300 },
    },
    frost_resistance_totem = {
        element = "fire",
        ids = { 8181, 10478, 10479 },
        cost = { 75, 120, 180 },
        duration = { 300, 300, 300 },
    },
    nature_resistance_totem = {
        element = "air",
        ids = { 10595, 10600, 10601 },
        cost = { 75, 120, 180 },
        duration = { 300, 300, 300 },
    },
    windwall_totem = {
        element = "air",
        ids = { 15107, 15111, 15112 },
        cost = { 115, 170, 225 },
        duration = { 300, 300, 300 },
    },
    tremor_totem = { element = "earth", ids = { 8143 }, cost = { 60 }, duration = { 300 } },
    -- 10% of base mana (wowsims's CostPct): a fraction, priced from the mana meta's `base` (1520 at 60), which the
    -- client's plain cost reads re-learn at the player's level (Families/Casts.lua I.LearnBases; L41)
    poison_cleansing_totem = { element = "water", ids = { 8166 }, cost = { 0.1 }, duration = { 300 } },
    disease_cleansing_totem = { element = "water", ids = { 8170 }, cost = { 0.1 }, duration = { 300 } },
    sentry_totem = { element = "air", ids = { 6495 }, cost = { 65 }, duration = { 300 } },
    -- 6% of base mana (a fraction, as the cleansers'), 45 s, 15 s cooldown
    earthbind_totem = { element = "earth", ids = { 2484 }, cost = { 0.06 }, duration = { 45 }, cooldown = 15 },
    stoneclaw_totem = {
        element = "earth",
        ids = { 5730, 6390, 6391, 6392, 10427, 10428 },
        cost = { 15, 30, 55, 75, 105, 140 },
        duration = { 15, 15, 15, 15, 15, 15 },
        cooldown = 30,
    },
    -- 6% of base mana (a fraction, as the cleansers'), 45 s, 15 s cooldown
    grounding_totem = { element = "air", ids = { 8177 }, cost = { 0.06 }, duration = { 45 }, cooldown = 15 },
}

-- The buff each totem leaves on us (the aura keys below). A summon applies its own for the totem's life and takes down
-- those of the element's other totems (wowsims totems.go:30-52: a drop deactivates the slot's previous totem's aura).
-- Searing, Magma, Tremor, the cleansers, Sentry, Earthbind, Stoneclaw and Grounding leave none.
local TOTEM_BUFF = {
    flametongue_totem = "flametongue",
    frost_resistance_totem = "frost_resistance",
    stoneskin_totem = "stoneskin",
    strength_of_earth_totem = "strength_of_earth",
    grace_of_air_totem = "grace_of_air",
    nature_resistance_totem = "nature_resistance",
    windwall_totem = "windwall",
    windfury_totem = "windfury",
    mana_spring_totem = "mana_spring",
    mana_tide_totem = "mana_tide",
    healing_stream_totem = "healing_stream",
    fire_resistance_totem = "fire_resistance",
}
local ELEMENT_BUFFS = { fire = {}, earth = {}, air = {}, water = {} }
for key, buff in pairs(TOTEM_BUFF) do
    local list = ELEMENT_BUFFS[TOTEMS[key].element]
    list[#list + 1] = buff
end

-- Mana Spring's buff on us (DB2 aura 24), mana every 2 s by totem rank.
local MANA_SPRING = { 4, 6, 8, 10 }
-- Mana Tide's buff on us (16191 / 17355 / 17360 / 1325257 effect 1, PeriodMs 3000; wowsims 4348258107 spell data: the
-- 16 December tuning, hotfix push 115073 on build 71427, +25% on 88 / 133 / 197 / 290), mana every 3 s by totem rank.
local MANA_TIDE = { 110, 166, 246, 363 }

-- Totemic Recall's takedown: the four elements and every totem buff (sorted: a fixed order).
local ELEMENTS = { "fire", "earth", "water", "air" }
local ALL_TOTEM_BUFFS = {}
for _, buff in pairs(TOTEM_BUFF) do
    ALL_TOTEM_BUFFS[#ALL_TOTEM_BUFFS + 1] = buff
end
table.sort(ALL_TOTEM_BUFFS)

local function rest(ids)
    local out = {}
    for i = 2, #ids do
        out[#out + 1] = ids[i]
    end
    return out
end

-- The highest known rank of a rank list, from the belief's spellbook: the same answer in the sim's `state`
-- environment and in a `now` handler's (event-facade spec §12a).
-- A helper's environment is the file's, so it keeps this local; a pack function's bare `knownRank` is its environment's.
local rankOf = state.knownRank

local function knows(ids)
    return function()
        return rankOf(ids) > 0
    end
end

-- A per-rank value at the highest known rank, else the first rank's (nothing known yet); `id`, a cast's own spell ID
-- (the belief's `cast_id` while its success is priced, 0 elsewhere), picks that rank when it is one of the list's: a
-- lower rank cast on purpose pays its own cost (as the Hunter's and the Druid's byRank).
local function byRank(values, ids, id)
    if id and id > 0 then
        for k = 1, #ids do
            if ids[k] == id then
                return values[k]
            end
        end
    end
    return values[rankOf(ids)] or values[1]
end

-- A spend reading `cast_id` itself: only the function a layer is handed runs in its environment.
local function cost(costs, ids)
    return function()
        return byRank(costs, ids, cast_id)
    end
end

-- A totem: its summon (the `now` and the `handler`, two closures so each gets its own environment) fills its element's
-- slot for the known rank's duration, with Hekili's summonTotem(name, element, duration).
local function summon(key)
    local t = TOTEMS[key]
    return function()
        local d = byRank(t.duration, t.ids)
        if key == "magma_totem" then -- Trial by Fire (16086 effect 3, wowsims spell data): +10 s a rank
            d = d + 10 * talent.improved_fire_nova.rank
        end
        summonTotem(key, t.element, d)
        local own, others = TOTEM_BUFF[key], ELEMENT_BUFFS[t.element]
        for i = 1, #others do
            if others[i] ~= own then
                removeBuff(others[i])
            end
        end
        if own then
            applyBuff(own, d)
        end
    end
end

-- Totemic Recall's: each element's slot ends now (a zero-length summon, Hekili's summonTotem) and every totem buff
-- goes (two closures, as summon's).
-- shortcut: every totem buff goes, a party Shaman's identical one too (wowsims drops only its own totems' auras);
-- upgrade when the buff read tells our totem's buff from a party member's.
local function recall()
    return function()
        for i = 1, #ELEMENTS do
            summonTotem("totemic_recall", ELEMENTS[i], 0)
        end
        for i = 1, #ALL_TOTEM_BUFFS do
            removeBuff(ALL_TOTEM_BUFFS[i])
        end
    end
end

-- Totemic Focus (16173, aura 108 misc 14: -5% a rank on mask 0x20081018, every totem here; wowsims pin
-- spells_auto_gen.go:13198): a flat cost takes it here; a fraction's is the cost modifier below (the client's cut
-- cost read still teaches the base, I.PassiveCostFactor).
local function totemAbility(key)
    local t = TOTEMS[key]
    return {
        id = t.ids[1],
        copy = rest(t.ids),
        cast = 0,
        cooldown = function()
            -- Guardian Totems 16258 effect 1: Grounding Totem's cooldown -1 / -2 s
            return (t.cooldown or 0) - (key == "grounding_totem" and talent.guardian_totems.rank or 0)
        end,
        gcd = "totem",

        spend = function()
            local c = byRank(t.cost, t.ids, cast_id)
            return c < 1 and c or c * (1 - 0.05 * talent.totemic_focus.rank) -- a percent of base: the cost modifier cuts it
        end,
        spendType = "mana",

        startsCombat = false,
        known = knows(t.ids),

        now = summon(key),
        handler = summon(key),
    }
end

-- The weapon imbues: one per main hand (wowsims models the main hand only), so each replaces the others.
local IMBUES = { "rockbiter_weapon", "flametongue_weapon", "windfury_weapon", "frostbrand_weapon" }

-- A weapon imbue on the main hand: 60 minutes (DB2 tooltip; probe 2026-11-05: 3578906 ms left at the first read), its
-- own aura (`enchants`) and the shared main_hand_enchant (C4), read from the client in combat too. Upstream retail's
-- `essential` (a precombat line is prompted in combat while it is down) and `nobuff` (never while its own is up). The
-- `now` and the `handler` are two closures, so each gets its own environment (as the totems' summon).
local function imbue(ids, costs, key)
    local function apply()
        return function()
            for i = 1, #IMBUES do
                if IMBUES[i] ~= key then
                    removeBuff(IMBUES[i])
                end
            end
            applyBuff(key, 3600)
            applyBuff("main_hand_enchant", 3600)
        end
    end
    return {
        id = ids[1],
        copy = rest(ids),
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = cost(costs, ids),
        spendType = "mana",

        startsCombat = false,
        known = knows(ids),
        essential = true,
        nobuff = key,

        now = apply(),
        handler = apply(),
    }
end

-- The shocks' shared 6 s cooldown (DB2 category 19), Reverberation (16040, aura 107 misc 11: rank 1's -200 ms x the
-- rank) taking 1 s off at 5/5: each sets the other's; Flame Shock leaves its DoT, Earth Shock spends Revelation.
local function shockCooldown()
    return 6 - 0.2 * talent.reverberation.rank
end

-- `other3` (the simulation's handler only): Earth Shock's other key (L1808), sharing the shocks' cooldown.
-- Water Shield (408510; wowsims 4348258107 sim/shaman/shields.go): a crit of our damage or healing spell, or a hit
-- taken, spends a globe for 2% of the maximum mana (408511), 3.5 s apart. A crit is a chance (owner L1397): the
-- belief's `now` only may gain it, on the top (`mayGain`, L1852 (a)), while the shield is up; the sim's `handler`
-- books nothing. A hit taken: the water_shield_globe reaction (below), the same top-only gain.
local WATER_GLOBE = 0.02
local function globe(buff, mana, mayGain)
    if mayGain and buff.water_shield.up then
        mayGain(WATER_GLOBE * mana.max, "mana")
    end
end

-- (SHA-120 r6, owner 2026-12-19) the crit itself spends the globe: a damage spell's `onCrit` (the belief's, run at
-- the target's row that flags our cast's own crit, a plain fact; shields.go:73-77 "Water Shield Trigger - Spell Crit",
-- ProcMaskSpellDamage | ProcMaskSpellHealing, OutcomeCrit by the tooltip's hint) spends one off the shield's 3.5 s
-- window, the window its hits share (`consume`; shields.go:49-60 spendGlobe: one icd for both triggers), so the shield
-- closes at its last globe while our auras are secret. Its mana stays the cast's top-only `globe`. A heal's crit is
-- unseen (no target row: docs/dev/gaps.md), so the heals declare none. The belief binds it to its own context.
local function globeCrit()
    consume("water_shield")
end

-- A shock's `now` (`belief`) or `handler` effect.
local function shockEffect(other, other2, debuffKey, other3, belief)
    return function()
        if belief then
            globe(buff, mana, mayGain)
        end
        -- shockCooldown's formula, repeated: called from here it runs outside the handler's state environment (no
        -- `talent`)
        setCooldown(other, 6 - 0.2 * talent.reverberation.rank)
        setCooldown(other2, 6 - 0.2 * talent.reverberation.rank)
        if other3 then
            setCooldown(other3, 6 - 0.2 * talent.reverberation.rank)
        end
        if debuffKey == "frost_shock" then
            applyDebuff("target", debuffKey, 8)
        elseif debuffKey then
            -- the aura's duration, explicit for `now`
            applyDebuff(
                "target",
                debuffKey,
                12 + 3 * talent.call_of_flame.rank + (set_bonus.burning_totem > 0 and 3 or 0) -- the relic's +3 s
            )
        else
            removeBuff("revelation") -- Earth Shock: Revelation's mask has it, not Flame Shock
            removeDebuff("target", "stormstrike")
        end
    end
end

-- A rank's cost with Convection (16039, aura 108 misc 14: -2% a rank on mask 0x90100003: Lightning
-- Bolt, Chain Lightning, the shocks) when `convection`, and Shamanistic Focus (1223030, aura 108 misc 14:
-- -45% on mask 0x90100400: the shocks and Lightning Shield) when `focus`, multiplied (wowsims's PowerCost_Pct rows).
local function costed(costs, ids, convection, focus, thunder)
    return function()
        local c = byRank(costs, ids, cast_id)
        if convection then
            c = c * (1 - 0.02 * talent.convection.rank)
        end
        if focus then
            c = c * (1 - 0.45 * talent.shamanistic_focus.rank)
        end
        if thunder then -- Call of Thunder: -50% on Lightning Bolt and Chain Lightning (wowsims 09ff1b358c)
            c = c * (1 - 0.5 * talent.call_of_thunder.rank)
        end
        return c
    end
end

-- Revelation's charge goes to a Lightning Bolt or Chain Lightning only when it was up at the cast's start: one gained
-- mid-cast (the last bolt landing) survives the cast and the next Earth Shock takes it (wowsims: shaman_elemental.log
-- 29.19 -> 30.90, 137.44 -> 139.15, 165.87 -> 167.59; L486). The belief's `now` reads the cast's start (`cast_start`;
-- `instant`: none seen), the sim's `handler` its casting buff (up through a hard cast's CAST_FINISH, down for an
-- instant). Each test is written out in its function: a helper would run outside the handler's environment.
-- Chain Lightning's `now` (`belief`) or `handler`: spends Revelation (one charge: the next Lightning Bolt or Chain
-- Lightning) and Nature's Swiftness.
local function revealed(belief)
    if belief then
        return function()
            if instant or buff.revelation.applied <= cast_start then
                removeBuff("revelation")
            end
            removeBuff("natures_swiftness")
            removeDebuff("target", "stormstrike")
            globe(buff, mana, mayGain)
        end
    end
    return function()
        if not buff.casting.up or buff.revelation.applied <= buff.casting.applied then
            removeBuff("revelation")
        end
        removeBuff("natures_swiftness")
        removeDebuff("target", "stormstrike")
    end
end

-- A shield's `now` or `handler`: its 3 charges, the other shield gone (one shield at a time).
local function shield(key, other)
    return function()
        removeBuff(other)
        applyBuff(key, nil, 3)
    end
end

local function shock(other, other2, ids, costs, debuffKey)
    return {
        id = ids[1],
        copy = rest(ids),
        cast = 0,
        cooldown = shockCooldown,
        gcd = "spell",

        spend = costed(costs, ids, true, true),
        spendType = "mana",

        startsCombat = true,
        known = knows(ids),

        now = shockEffect(other, other2, debuffKey, nil, true),
        onCrit = globeCrit,
        handler = shockEffect(other, other2, debuffKey, "earth_shock_interrupt"),
    }
end

-- Earth Shock as Forever's kick (L1808; its DB2 row interrupts): the same spell under its own key on the Interrupts
-- toggle (`variantOf`: the spell's IDs and the belief's record stay earth_shock's). No shipped line casts it until the
-- interrupt probe.
local function kick()
    local t = shock("flame_shock", "frost_shock", EARTH_SHOCK, EARTH_SHOCK_COST)
    t.now, t.onCrit = nil, nil -- its `copy` stays: the ranks (a variant's copy maps no IDs: Spec/Abilities.lua)
    t.variantOf, t.toggle = "earth_shock", "interrupts"
    t.debuff, t.readyTime = "casting", state.timeToInterrupt
    -- the simulation's handler only (no `now`): Earth Shock's effect, the shocks' cooldown on its other keys, and the
    -- target's cast interrupted; its own closure, so no belief-run function names `interrupt`
    t.handler = function()
        setCooldown("flame_shock", 6 - 0.2 * talent.reverberation.rank)
        setCooldown("frost_shock", 6 - 0.2 * talent.reverberation.rank)
        setCooldown("earth_shock", 6 - 0.2 * talent.reverberation.rank)
        removeBuff("revelation")
        removeDebuff("target", "stormstrike")
        interrupt()
    end
    return t
end

-- Mindfulness (1223033): 17/33/50% of the spirit regen while casting by rank (wowsims's curve, e5a9cd2a2d; its row's
-- BasePoints 5 is a placeholder the curve replaces: the pack's old 15% at 3/3 misread it).
local MINDFULNESS = { 0.17, 0.33, 0.5 }

-- The five-second rule (C3): spirit and mp5 regen per second, the declared starting point the out-of-combat read and
-- the in-combat calibration replace, as wowsims's f93a490633 logs measure them at 60. The mp5 is the
-- casting rate without Mana Spring Totem's buff (the casting rate before the totem stands), the spirit part the rate
-- outside the rule less the casting one, both with the totem: shaman_elemental 23.875 a second from -4.0 to -3.0 s,
-- 28.875 with the totem (Mindfulness 3/3's 50% share inside), 40.75 outside, so spirit 11.875 and mp5 23.875 (5080
-- mana; was 14.62 / 28.23, 6145 at a4bb3482df, 13.25 / 26.85, 6295 at ab0f00e4fc, 14.31 / 26.31, 5950 at e4ef929e54,
-- 14.12 / 26.13 at e2842f0a78); shaman_enhancement 12 a second from -4.0 to -3.0 s, 17 with the totem, 37.38
-- outside, so spirit 20.38 and mp5 12 (5350 mana, Dwarf; was 21.62 / 14.4, 6130 at 4348258107, 20.38 / 14.0, 4690 at
-- a4bb3482df, 25.75 / 12.0, 6250 mana at ab0f00e4fc, 17.8 / 49.05 at e2842f0a78, 9.8 / 38.42 as an Orc). Forever's Spirit regen is `6.25 + Spirit/8` a second for every class (wowsims
-- mana.go:75-76), not Classic's formula. The totem's own entry (below) adds its mp5 while the buff is up, as wowsims
-- models it (totems.go:105-109).
-- Improved Stormstrike (1238931, DB2 aura 134 = 50): +50% of Spirit regen while casting for 15 s.
-- Mana Spring (DB2 aura 24, 4/6/8/10 every 2 s by rank, +5% a rank of Restorative Totems 16187): mp5 = value / 2.
-- state.spec: the functions run in the state's environment (the file's `spec` is the class).
spec:RegisterResource(
    Enum.PowerType.Mana,
    {
        improved_stormstrike = { aura = "improved_stormstrike", share = 0.5 },
        -- Mana Tide Totem's buff (13 s): its rank's mana every 3 s from the buff's application, four lumps, each
        -- booked at its tick (the game's A_PERIODIC_ENERGIZE; SHA-120 r3: never wowsims's smooth rate, which runs up to a
        -- lump ahead of the truth). A periodic entry, as the Priest's Dark Sacrifice: no mp5, so no multiplier scales it.
        mana_tide = {
            aura = "mana_tide",

            last = function()
                local app = state.buff.mana_tide.applied
                return app + 3 * floor((state.query_time - app) / 3)
            end,

            interval = 3,
            value = function()
                return MANA_TIDE[knownRank(TOTEMS.mana_tide_totem.ids)] or MANA_TIDE[1]
            end,
        },
        mana_spring = {
            aura = "mana_spring",
            energize = true,
            mp5 = function()
                local ranks = TOTEMS.mana_spring_totem.ids
                return (MANA_SPRING[knownRank(ranks)] or MANA_SPRING[1])
                    / 2
                    * (1 + 0.05 * talent.restorative_totems.rank)
            end,
        },
    },
    nil,
    {
        fsr = {
            spirit = function()
                return state.spec.elemental and 11.875 or 20.38
            end,
            mp5 = function()
                return state.spec.elemental and 23.875 or 12
            end,
            -- Mindfulness's rank (the belief reads it after its talent walk), never the spec; + 8% with the Polished
            -- Driftwood Icon relic (its equip aura 1248756: aura 134 +8, wowsims item_totems.go:13-20)
            share = function()
                return (MINDFULNESS[talent.mindfulness.rank] or 0)
                    + (set_bonus.polished_driftwood_icon > 0 and 0.08 or 0)
            end,
        },
        base = 1520, -- a fraction cost is of base mana (wowsims's ExtraClassBaseStats, level 60; Spec.lua)
        rest = "max", -- mana rests full out of combat
    }
)

-- The totems (C6): each one's element and duration with its ranks, for `totem.<key>`.
local registered = {}
for key, t in pairs(TOTEMS) do
    registered[key] = { id = t.ids[1], copy = rest(t.ids), element = t.element, duration = t.duration }
end
spec:RegisterTotems(registered)
-- The client's totem slot of each element (GetTotemInfo), which `totem.<element>` and summonTotem's element read.
spec:RegisterTotemSlots({ fire = { slot = 1 }, earth = { slot = 2 }, water = { slot = 3 }, air = { slot = 4 } })

-- A totem buff's `copy` with the totem's own spell ids too: the Cooldown Manager's totem entries link the summons and the
-- buffs together (one entry, one aura).
local function withTotem(key, copy)
    for _, id in ipairs(TOTEMS[key].ids) do
        copy[#copy + 1] = id
    end
    return copy
end

spec:RegisterAuras({
    -- 3 charges (DB2 ProcCharges), each hit that lands on us spending one.
    lightning_shield = {
        id = 324,
        copy = rest(LIGHTNING_SHIELD),
        duration = 600,
        max_stack = 3,
        consumedBy = { WOUND = true, BLOCKED = true },
    },
    -- Water Shield (408510, Forever's): 3 globes (wowsims's ProcCharges), each hit that lands on us and each crit of our
    -- damage spells spending one, at most one a 3.5 s window (wowsims 4348258107 shields.go: the rank's ICD, one timer for
    -- both); their mana: `globe`. No `consumedBy`: the water_shield_globe reaction spends a hit's globe (`consume`, the
    -- same window), a spell's `onCrit` (globeCrit) a crit's.
    water_shield = {
        id = 408510,
        duration = 600,
        max_stack = 3,
        consumeIcd = 3.5,
    },
    -- Elemental Mastery (16166; wowsims's data, absent from the DB2): 15 s, not spent by a cast (wowsims: the tooltip's
    -- "Lasts"; its TODO: in game).
    elemental_mastery = { id = 16166, duration = 15, max_stack = 1 },
    -- Revelation (1323418; wowsims's data): the weapon enchant's (8217) Shaman buff, one charge, 15 s.
    revelation = { id = 1323418, duration = 15, max_stack = 1, reapplies = true },
    -- Maelstrom Weapon (408498, a rune: D4, inert until learned): our melee hits stack it to 5, Lightning Bolt spends it.
    maelstrom_weapon = { id = 408505, duration = 30, max_stack = 5, reapplies = true },
    -- The weapon imbues (id-less): up while a weapon carries one of the rank's enchant IDs (DB2 70707, Effect 360's
    -- misc value, lowest rank first; Rockbiter rank 2's 6 read in game, 2026-11-05), read from the client.
    rockbiter_weapon = { enchants = { 29, 6, 1, 503, 1663, 683, 1664 }, duration = 3600, max_stack = 1 },
    flametongue_weapon = { enchants = { 5, 4, 3, 523, 1665, 1666 }, duration = 3600, max_stack = 1 },
    windfury_weapon = { enchants = { 283, 284, 525, 1669 }, duration = 3600, max_stack = 1 },
    frostbrand_weapon = { enchants = { 2, 12, 524, 1667, 1668 }, duration = 3600, max_stack = 1 },
    -- Flurry (16257, wowsims a4bb3482df applyFlurry: 15 s, 3 charges, set on any melee crit; every white swing spends one
    -- whatever its outcome, and so does a Windfury Weapon hit, 0.5 s apart; a Windfury Totem hit, Stormstrike and spells
    -- spend none) and Elemental Devastation (30165: 10 s, +3/6/9% melee crit after a spell crit): registered for reads; crits
    -- are unobservable live, so nothing here applies them.
    flurry = { id = 16257, copy = { 16256 }, duration = 15, max_stack = 3, reapplies = true }, -- 16256: the talent's CDM item
    elemental_devastation = { id = 30165, copy = { 30160 }, duration = 10, max_stack = 1, reapplies = true },
    -- Nature's Swiftness (16188): until used (wowsims DurationMs -1), one charge; the next Lightning Bolt or Chain
    -- Lightning (its mask) is instant and spends it.
    natures_swiftness = { id = 16188, duration = 3600, max_stack = 1 },
    -- Improved Stormstrike (DB2 1238931): Stormstrike's 15 s buff, +50% Spirit regen while casting (the mana entry).
    improved_stormstrike = { id = 1238931, copy = { 1223031 }, duration = 15, max_stack = 1, reapplies = true }, -- 1223031: the talent's CDM item
    -- The totems' buffs on us (wowsims e2842f0a78's ids, ranks 1..n; copy leads with the `<name>_totem` alias), read like
    -- any aura: observed out of combat, applied by the summon (TOTEM_BUFF; owner 2026-11-11, as wowsims does). Mana
    -- Spring's is up while its water totem stands (the mana entry). Tremor, the cleansers, Sentry, Earthbind, Stoneclaw, Grounding, Searing and Magma leave none.
    mana_spring = {
        id = 10494,
        copy = withTotem("mana_spring_totem", { "mana_spring_totem", 5677, 10491, 10493, 5678 }),
        duration = 300,
        max_stack = 1,
    },
    stoneskin = {
        id = 10405,
        copy = withTotem("stoneskin_totem", { "stoneskin_totem", 8072, 8156, 8157, 10403, 10404 }),
        duration = 300,
        max_stack = 1,
    },
    strength_of_earth = {
        id = 25362,
        copy = withTotem("strength_of_earth_totem", { "strength_of_earth_totem", 8076, 8162, 8163, 10441 }),
        duration = 300,
        max_stack = 1,
    },
    grace_of_air = {
        id = 25360,
        copy = withTotem("grace_of_air_totem", { "grace_of_air_totem", 8836, 10626 }),
        duration = 300,
        max_stack = 1,
    },
    -- Mana Tide's 13 s buff (rank 4, 1325257, is Forever's)
    mana_tide = {
        id = 1325257,
        copy = withTotem("mana_tide_totem", { "mana_tide_totem", 16191, 17355, 17360 }),
        duration = 13,
        max_stack = 1,
    },
    healing_stream = {
        id = 10461,
        copy = withTotem("healing_stream_totem", { "healing_stream_totem", 5672, 6371, 6372, 10460 }),
        duration = 300,
        max_stack = 1,
    },
    fire_resistance = {
        id = 10535,
        copy = withTotem("fire_resistance_totem", { "fire_resistance_totem", 8185, 10534 }),
        duration = 300,
        max_stack = 1,
    },
    frost_resistance = {
        id = 10477,
        copy = withTotem("frost_resistance_totem", { "frost_resistance_totem", 8182, 10476 }),
        duration = 300,
        max_stack = 1,
    },
    nature_resistance = {
        id = 10599,
        copy = withTotem("nature_resistance_totem", { "nature_resistance_totem", 10596, 10598 }),
        duration = 300,
        max_stack = 1,
    },
    windwall = {
        id = 15110,
        copy = withTotem("windwall_totem", { "windwall_totem", 15108, 15109 }),
        duration = 300,
        max_stack = 1,
    },
    -- the party's proc-trigger auras (Windfury's proc is a weapon strike, 10610: no buff of its own)
    flametongue = {
        id = 15036,
        copy = withTotem("flametongue_totem", { "flametongue_totem", 8230, 8250, 10521 }),
        duration = 300,
        max_stack = 1,
    },
    windfury = {
        id = 10612,
        copy = withTotem("windfury_totem", { "windfury_totem", 8515, 10609 }),
        duration = 300,
        max_stack = 1,
    },
    -- Elemental Focus's Clearcasting (16246): the next elemental damage spell costs nothing (1 charge, 15 s).
    -- L451: wowsims ab0f00e4fc talents_elemental.go applyElementalFocus: a roll on a damage spell
    clearcasting = { id = 16246, duration = 15, max_stack = 1, reapplies = true },
    -- The target's DoT, modelled from our cast (target auras are unreadable in combat).
    -- Call of Flame: wowsims spell data, absent from DB2 (wowdb effects 16038 has none): +3 s a rank (its effect 2,
    -- 3000/6000/9000). IN-GAME CHECK: Flame Shock duration with Call of Flame: 21 s?
    flame_shock = {
        id = 8050,
        copy = rest(FLAME_SHOCK),
        duration = function()
            return 12 + 3 * talent.call_of_flame.rank + (set_bonus.burning_totem > 0 and 3 or 0)
        end,
        tick_time = 3,
        max_stack = 1,
    },
    -- Stormstrike's debuff (17364; wowsims e5a9cd2a2d: 12 s, one charge): +20% nature damage from us to the target, spent
    -- by the next landed Lightning Bolt, Chain Lightning or Earth Shock of ours (effect 2's mask 1048579 = 1 | 2 | 1048576).
    -- Spent at the hit: Earth Shock's and Chain Lightning's (no travel modelled) at the cast, Lightning Bolt's when it lands (the flight);
    -- the target aura only, so Chain Lightning's other targets never touch it.
    stormstrike = { id = 17364, copy = { 410156 }, duration = 12, max_stack = 1 }, -- 410156: the CDM's Stormstrike link
    -- Auras the Cooldown Manager's entries link (cdm fixture, the owner's export), every rank; the pin's durations.
    frost_shock = { id = 8056, copy = { 8058, 10472, 10473 }, duration = 8, max_stack = 1 },
    riptide = { id = 408521, copy = { 1239242, 1239243 }, duration = 15, max_stack = 1 },
    ghost_wolf = { id = 2645, copy = { 415233, 1238640 }, duration = 3600, max_stack = 1 },
    earthbound = { id = 1238289, duration = 5, max_stack = 1 }, -- the pin: a 5 s root on enemies
    ancestral_fortitude = { id = 16177, duration = 15, max_stack = 1 }, -- Ancestral Healing's buff
    grounding = { id = 8178, copy = { 8179 }, duration = 45, max_stack = 1 }, -- the totem's passive: no summon applies it
    -- Rage of the Farseer (425336): +30% melee and ranged attack speed (DB2 aura 342) for 25 s; nothing reads it here.
    rage_of_the_farseer = { id = 425336, duration = 25, max_stack = 1 },
})

-- Clearcasting (16246): aura 108 misc 14 (cost) -100% on the spells its class mask names (-1743781885 / 4096 against
-- SpellClassSet 11); the registered ones: Lightning Bolt, Chain Lightning,
-- Earth Shock, Flame Shock, Fire Nova (rank 1 IDs, the others through each ability's `copy`). Covered but
-- unregistered: the rune shocks.
spec:RegisterCostMod({
    aura = "clearcasting",
    pct = -1,
    charges = 1,
    spells = { 403, 421, 8042, 8050, 408341, 8056 },
})
-- Totemic Focus's -5% a rank on the percent-of-base costs (Earthbind, Grounding, the two cleansing totems, Totemic
-- Call): each cost is rounded whole, then cut unrounded (wowsims mana.go newManaCost, then spell.go ApplyCostModifiers;
-- L1793 item 1). The flat totems take it in their own function.
spec:RegisterCostMod({
    talent = "totemic_focus",
    pct = { -0.05, -0.1, -0.15, -0.2, -0.25 },
    spells = { 2484, 8177, 8166, 8170, 437009 },
})

spec:RegisterAbilities({
    -- Maelstrom Weapon (408505 aura 108 base -20, two effects on Lightning Bolt's class mask): each stack takes 20% off
    -- its cast time and cost at every talent rank (wowsims e4ef929e54: the talent's effect 1 is -20 at each of its five
    -- points; was 4% a point); five make it instant and free. Elemental Alacrity and Elemental Mastery's flat cuts come
    -- off the cast first; Convection's -2% a rank off the cost.
    lightning_bolt = {
        id = 403,
        -- DB2 71619: InterruptFlags 0x8; wowsims EV-0334, 1,248 of 1,260 that ran, 496 of 23,629 that did not
        restartsSwing = "cast",
        expects = "travel",
        velocity = 20,
        school = "nature",
        copy = rest(LIGHTNING_BOLT),
        cast = function()
            if buff.natures_swiftness.up then
                return 0
            end
            local t = byRank(LIGHTNING_BOLT_CAST, LIGHTNING_BOLT) - (ALACRITY[talent.elemental_alacrity.rank] or 0)
            if buff.elemental_mastery.up then
                t = t - 0.5
            end
            return max(0, t) * max(0, 1 - 0.2 * buff.maelstrom_weapon.stack)
        end,
        cooldown = 0,
        gcd = "spell",

        spend = function()
            return byRank(LIGHTNING_BOLT_COST, LIGHTNING_BOLT, cast_id)
                * max(0, 1 - 0.2 * buff.maelstrom_weapon.stack)
                * (1 - 0.02 * talent.convection.rank)
                * (1 - 0.5 * talent.call_of_thunder.rank)
        end,
        spendType = "mana",

        startsCombat = true,
        known = knows(LIGHTNING_BOLT),

        -- Stormstrike's charge goes when the bolt LANDS (wowsims OnSpellHitTaken): both layers cut the debuff to the
        -- flight, so it stays up for a Chain Lightning right after and is gone at the landing (a miss undoes it in the
        -- belief: Obs.Avoided). The engine's `impact` hook is not used: it makes the bolt a tracked projectile, which
        -- moved the Elemental loop's numbers.
        -- shortcut: the flight is 40 yd / velocity 20 = 2 s, the simulation's own default; use the target's range when
        -- a pack reads it.
        now = function()
            removeBuff("maelstrom_weapon")
            if instant or buff.revelation.applied <= cast_start then -- a charge up at the start (`revealed`)
                removeBuff("revelation")
            end
            removeBuff("natures_swiftness")
            if debuff.stormstrike.up then
                applyDebuff("target", "stormstrike", min(2, debuff.stormstrike.remains))
            end
            globe(buff, mana, mayGain)
        end,
        onCrit = globeCrit,
        handler = function()
            removeBuff("maelstrom_weapon")
            if not buff.casting.up or buff.revelation.applied <= buff.casting.applied then
                removeBuff("revelation")
            end
            removeBuff("natures_swiftness")
            if debuff.stormstrike.up and not cycle then -- not for a cast on another enemy
                applyDebuff("target", "stormstrike", min(2, debuff.stormstrike.remains))
            end
        end,
    },

    -- 2 s, 6 s apart (category 85), Elemental Mastery taking the whole cooldown off (16166 effect 1, -100%).
    chain_lightning = {
        id = 421,
        copy = rest(CHAIN_LIGHTNING),
        -- DB2 71619: InterruptFlags 0x8; wowsims EV-0334's rule (Attributes[6] 0x2000000)
        restartsSwing = "cast",
        cast = function()
            if buff.natures_swiftness.up then
                return 0
            end
            return 2 - (ALACRITY[talent.elemental_alacrity.rank] or 0)
        end,
        cooldown = function()
            return buff.elemental_mastery.up and 0 or 6
        end,
        gcd = "spell",

        spend = costed(CHAIN_LIGHTNING_COST, CHAIN_LIGHTNING, true, false, true),
        spendType = "mana",

        startsCombat = true,
        known = knows(CHAIN_LIGHTNING),

        now = revealed(true),
        onCrit = globeCrit,
        handler = revealed(),
    },

    -- 3 minutes, off the GCD (wowsims: a DPS major cooldown, no GCD), under the Cooldowns toggle; no pack prompts it.
    natures_swiftness = {
        id = 16188,
        cast = 0,
        cooldown = 180,
        cooldownAfter = "natures_swiftness", -- cooldown on event (attribute 0x02000000): it starts when the aura ends
        gcd = "off",

        startsCombat = false,
        toggle = "cooldowns",
        known = knows({ 16188 }),

        now = function()
            applyBuff("natures_swiftness")
        end,
        handler = function()
            applyBuff("natures_swiftness")
        end,
    },

    -- 2 minutes since build 71309 (CooldownMs 120000; wowsims 09ff1b358c), off the GCD (wowsims's data: no GCD), under the
    -- Cooldowns toggle.
    elemental_mastery = {
        id = 16166,
        -- DB2 71619: InterruptFlags 0x8; wowsims EV-0334's rule
        restartsSwing = true,
        cast = 0,
        cooldown = function()
            return set_bonus.spiritcallers_storm_5pc > 0 and 90 or 120
        end,
        gcd = "off",

        startsCombat = false,
        toggle = "cooldowns",
        known = knows({ 16166 }),

        now = function()
            applyBuff("elemental_mastery")
        end,
        handler = function()
            applyBuff("elemental_mastery")
        end,
    },

    lightning_shield = {
        id = 324,
        copy = rest(LIGHTNING_SHIELD),
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = costed(LIGHTNING_SHIELD_COST, LIGHTNING_SHIELD, false, true),
        spendType = "mana",

        startsCombat = false,
        known = knows(LIGHTNING_SHIELD),

        now = shield("lightning_shield", "water_shield"),
        handler = shield("lightning_shield", "water_shield"),
    },

    -- No cost (DB2 408510: none).
    water_shield = {
        id = 408510,
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        startsCombat = false,
        known = knows({ 408510 }),

        now = shield("water_shield", "lightning_shield"),
        handler = shield("water_shield", "lightning_shield"),
    },

    stormstrike = {
        id = 17364,
        cast = 0,
        cooldown = function() -- 8: wowsims e4ef929e54 (hotfix push 113722, a63f2b37f0; 6 at 4b0030a44b)
            return set_bonus.spiritcallers_rage_5pc > 0 and 7.5 or 8
        end,
        gcd = "spell",
        gcdTime = 1.5, -- a melee strike (its defense type): spell haste does not shorten its global cooldown

        -- wowsims spell data, absent from DB2 (wowdb spell 17364 costs 125 flat): 8% of base mana, 121 at level 60
        -- (its log): a fraction of the mana meta's `base`, which the client's plain cost read re-learns below 60.
        spend = 0.08,
        spendType = "mana",

        startsCombat = true,
        known = knows({ 17364 }),

        -- Improved Stormstrike: rank 2 applied as modelled; rank 1's 50% roll is observed only (owner, 2026-11-11)
        now = function()
            applyDebuff("target", "stormstrike", 12)
            if talent.improved_stormstrike.rank >= 2 then
                applyBuff("improved_stormstrike")
            end
        end,
        handler = function()
            applyDebuff("target", "stormstrike", 12)
            if talent.improved_stormstrike.rank >= 2 then
                applyBuff("improved_stormstrike")
            end
        end,
    },

    earth_shock = shock("flame_shock", "frost_shock", EARTH_SHOCK, EARTH_SHOCK_COST),
    earth_shock_interrupt = kick(),
    flame_shock = shock("earth_shock", "frost_shock", FLAME_SHOCK, FLAME_SHOCK_COST, "flame_shock"),
    frost_shock = shock("earth_shock", "flame_shock", FROST_SHOCK, FROST_SHOCK_COST, "frost_shock"),

    -- Hits around the fire totem up (wowsims fire_totems.go): unusable without one; its 10 s cooldown is DB2 category 35,
    -- Improved Fire Nova (16086, aura 107 misc 11: rank 1's -2000 ms x the rank) taking 4 s off at 2/2.
    fire_nova = {
        id = 408341,
        copy = rest(FIRE_NOVA),
        cast = 0,
        cooldown = function()
            return 10 - 2 * talent.improved_fire_nova.rank
        end,
        gcd = "spell",

        spend = cost(FIRE_NOVA_COST, FIRE_NOVA),
        spendType = "mana",

        startsCombat = true,
        targetOnly = true, -- around the player: for no single enemy
        known = knows(FIRE_NOVA),
        now = function()
            globe(buff, mana, mayGain)
        end,
        onCrit = globeCrit,
        -- its usability answer is a mana rung (the ladder) although it also needs a fire totem: the costliest spell, so
        -- without it the believed lower bound never reaches 375 (checkpoint: no totem answers not usable, not short)

        usable = function()
            return totem.fire.up, "requires a fire totem"
        end,
    },

    -- Healing Wave: Improved Healing Wave 16182 -0.1 s a rank on the cast, Tidal Focus 16179 -1% a rank on the cost
    -- (Healing Wave, Lesser Healing Wave, Chain Heal, Riptide); Nature's Swiftness makes it, Lesser Healing Wave, Chain Heal and Ghost Wolf instant.
    healing_wave = {
        id = 331,
        copy = rest(HEALING_WAVE),
        -- DB2 71619: InterruptFlags 0x8; wowsims EV-0334's rule (Attributes[6] 0x2000000)
        restartsSwing = "cast",
        cast = function()
            if buff.natures_swiftness.up then
                return 0
            end
            return byRank(HEALING_WAVE_CAST, HEALING_WAVE) - 0.1 * talent.improved_healing_wave.rank
        end,
        cooldown = 0,
        gcd = "spell",

        spend = function()
            return byRank(HEALING_WAVE_COST, HEALING_WAVE, cast_id) * (1 - 0.01 * talent.tidal_focus.rank)
        end,
        spendType = "mana",

        startsCombat = false,
        known = knows(HEALING_WAVE),

        now = function()
            removeBuff("natures_swiftness")
            globe(buff, mana, mayGain) -- a heal's crit
        end,
        handler = function()
            removeBuff("natures_swiftness")
        end,
    },

    lesser_healing_wave = {
        id = 8004,
        copy = rest(LESSER_HEALING_WAVE),
        -- DB2 71619: InterruptFlags 0x8; wowsims EV-0334's rule (Attributes[6] 0x2000000)
        restartsSwing = "cast",
        cast = function()
            return buff.natures_swiftness.up and 0 or 1.5
        end,
        cooldown = 0,
        gcd = "spell",

        spend = function()
            return byRank(LESSER_HEALING_WAVE_COST, LESSER_HEALING_WAVE, cast_id) * (1 - 0.01 * talent.tidal_focus.rank)
        end,
        spendType = "mana",

        startsCombat = false,
        known = knows(LESSER_HEALING_WAVE),

        now = function()
            removeBuff("natures_swiftness")
            globe(buff, mana, mayGain) -- a heal's crit
        end,
        handler = function()
            removeBuff("natures_swiftness")
        end,
    },

    chain_heal = {
        id = 1064,
        copy = rest(CHAIN_HEAL),
        -- DB2 71619: InterruptFlags 0x8; wowsims EV-0334's rule (Attributes[6] 0x2000000)
        restartsSwing = "cast",
        cast = function()
            return buff.natures_swiftness.up and 0 or 2.5
        end,
        cooldown = 0,
        gcd = "spell",

        spend = function()
            return byRank(CHAIN_HEAL_COST, CHAIN_HEAL, cast_id) * (1 - 0.01 * talent.tidal_focus.rank)
        end,
        spendType = "mana",

        startsCombat = false,
        known = knows(CHAIN_HEAL),

        now = function()
            removeBuff("natures_swiftness")
            globe(buff, mana, mayGain) -- a heal's crit
        end,
        handler = function()
            removeBuff("natures_swiftness")
        end,
    },

    -- Riptide (a Restoration talent's heal): 12 s apart (category), its HoT on the ally.
    riptide = {
        id = 408521,
        copy = rest(RIPTIDE),
        -- DB2 71619: InterruptFlags 0x8; wowsims EV-0334, 268 of 268
        restartsSwing = true,
        cast = 0,
        cooldown = 12,
        gcd = "spell",

        spend = function()
            return byRank(RIPTIDE_COST, RIPTIDE, cast_id) * (1 - 0.01 * talent.tidal_focus.rank)
        end,
        spendType = "mana",

        startsCombat = false,
        known = knows(RIPTIDE),
    },

    -- Ghost Wolf: 3 s cast, Improved Ghost Wolf 16262 -1 / -3 s; the form ends when cancelled (not modelled).
    ghost_wolf = {
        id = 2645,
        copy = rest(GHOST_WOLF),
        -- DB2 71619: InterruptFlags 0x8; wowsims EV-0334's rule
        restartsSwing = true,
        cast = function()
            if buff.natures_swiftness.up then
                return 0
            end
            return 3 - (talent.improved_ghost_wolf.rank >= 2 and 3 or talent.improved_ghost_wolf.rank)
        end,
        cooldown = 0,
        gcd = "spell",

        spend = 100,
        spendType = "mana",

        startsCombat = false,
        known = knows(GHOST_WOLF),

        now = function()
            removeBuff("natures_swiftness")
        end,
        handler = function()
            removeBuff("natures_swiftness")
        end,
    },

    purge = {
        id = 370,
        copy = rest(PURGE),
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = 0.1,
        spendType = "mana",

        startsCombat = true,
        targetOnly = true, -- works on an enemy with a magic effect only
        known = knows(PURGE),
    },

    cure_poison = {
        id = 526,
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = 0.09,
        spendType = "mana",

        startsCombat = false,
        known = knows(CURE_POISON),
    },

    cure_disease = {
        id = 2870,
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = 0.09,
        spendType = "mana",

        startsCombat = false,
        known = knows(CURE_DISEASE),
    },

    -- Forever's Totemic Call (437009; wowsims's row: a summon, 25% of base mana, 30 s).
    totemic_call = {
        id = 437009,
        -- DB2 71619: InterruptFlags 0x8; wowsims EV-0334, 1,959 of 1,966
        restartsSwing = true,
        cast = 0,
        cooldown = 30,
        gcd = "spell",

        spend = function()
            return 0.25 -- Totemic Focus 16173's mask holds Totemic Call: its cut is the cost modifier
        end,
        spendType = "mana",

        startsCombat = false,
        known = knows(TOTEMIC_CALL),
    },

    -- Totemic Recall (36936; wowsims e4ef929e54 totems.go registerTotemicRecallSpell: level 20, a 1.5 s GCD, no cost):
    -- every totem standing goes down, each element's slot ended at the cast, and with them every totem buff on us.
    -- shortcut: its refund (25% of the standing totems' base costs as mana) is not modelled: neither layer's totem read
    -- names the standing totem (blocker repin-shaman-09-1); add `gain` once `totem.<element>.spell` exists.
    totemic_recall = {
        id = 36936,
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        startsCombat = false,
        known = knows({ 36936 }),

        now = recall(),
        handler = recall(),
    },

    searing_totem = totemAbility("searing_totem"),
    flametongue_totem = totemAbility("flametongue_totem"),
    strength_of_earth_totem = totemAbility("strength_of_earth_totem"),
    grace_of_air_totem = totemAbility("grace_of_air_totem"),
    mana_spring_totem = totemAbility("mana_spring_totem"),
    magma_totem = totemAbility("magma_totem"),
    windfury_totem = totemAbility("windfury_totem"),
    mana_tide_totem = totemAbility("mana_tide_totem"),
    stoneskin_totem = totemAbility("stoneskin_totem"),
    healing_stream_totem = totemAbility("healing_stream_totem"),
    fire_resistance_totem = totemAbility("fire_resistance_totem"),
    frost_resistance_totem = totemAbility("frost_resistance_totem"),
    nature_resistance_totem = totemAbility("nature_resistance_totem"),
    windwall_totem = totemAbility("windwall_totem"),
    tremor_totem = totemAbility("tremor_totem"),
    poison_cleansing_totem = totemAbility("poison_cleansing_totem"),
    disease_cleansing_totem = totemAbility("disease_cleansing_totem"),
    sentry_totem = totemAbility("sentry_totem"),
    earthbind_totem = totemAbility("earthbind_totem"),
    stoneclaw_totem = totemAbility("stoneclaw_totem"),
    grounding_totem = totemAbility("grounding_totem"),

    -- A Forever talent (DB2: no cost, off the GCD, 180 s); wowsims/forever casts it as a DPS major cooldown.
    rage_of_the_farseer = {
        id = 425336,
        cast = 0,
        cooldown = 180,
        gcd = "off",

        startsCombat = false,
        toggle = "cooldowns",
        known = knows({ 425336 }),

        now = function()
            applyBuff("rage_of_the_farseer")
        end,
        handler = function()
            applyBuff("rage_of_the_farseer")
        end,
    },

    rockbiter_weapon = imbue(ROCKBITER_WEAPON, ROCKBITER_WEAPON_COST, "rockbiter_weapon"),
    flametongue_weapon = imbue(FLAMETONGUE_WEAPON, FLAMETONGUE_WEAPON_COST, "flametongue_weapon"),
    windfury_weapon = imbue(WINDFURY_WEAPON, WINDFURY_WEAPON_COST, "windfury_weapon"),
    frostbrand_weapon = imbue(FROSTBRAND_WEAPON, FROSTBRAND_WEAPON_COST, "frostbrand_weapon"),
})

-- Talents: { talent tree (1 Elemental, 2 Enhancement, 3 Restoration: the dominant tree picks the spec), rank 1's
-- spell, max rank }: Forever's tree as wowsims/forever's ui/sim/talents/trees/shaman.json lists it
-- (tools/wowsims/talents.lua writes it; tests/Forever/talent_trees_spec.lua checks it and the spec detection over it). A
-- key is Classic's where the talent exists there (code reads `talent.<key>.rank`), else the snake_case of the node's
-- name. Reverberation and Improved Fire Nova shorten cooldowns; Shamanistic Focus cuts the shocks' and Lightning
-- Shield's cost.
spec:RegisterTalents({
    -- Elemental (tree 1)
    convection = { 1, 16039, 5 },
    concussion = { 1, 16035, 5 },
    elemental_devastation = { 1, 30160, 3 },
    reverberation = { 1, 16040, 5 },
    elemental_alacrity = { 1, 16578, 3 },
    call_of_flame = { 1, 16038, 3 },
    elemental_focus = { 1, 16164, 1 },
    elemental_warding = { 1, 28996, 3 },
    improved_fire_nova = { 1, 16086, 2 },
    eye_of_the_storm = { 1, 29062, 3 },
    earthbound = { 1, 1222988, 1 },
    elemental_reach = { 1, 28999, 2 },
    call_of_thunder = { 1, 16120, 1 },
    lightning_overload = { 1, 408438, 3 },
    elemental_fury = { 1, 16089, 5 },
    talent_16166 = { 1, 16166, 1 },
    -- Enhancement (tree 2)
    earths_grasp = { 2, 16043, 2 },
    thundering_strikes = { 2, 16255, 5 },
    ancestral_knowledge = { 2, 17485, 5 },
    guardian_totems = { 2, 16258, 2 },
    mental_dexterity = { 2, 415140, 3 },
    improved_lightning_shield = { 2, 16261, 3 },
    elemental_weapons = { 2, 16266, 3 },
    shamanistic_focus = { 2, 1223030, 1 },
    anticipation = { 2, 16254, 3 },
    toughness = { 2, 16252, 5 },
    flurry = { 2, 16256, 5 },
    stormstrike = { 2, 17364, 1 },
    improved_ghost_wolf = { 2, 16262, 2 },
    spirit_weapons = { 2, 16268, 1 },
    mental_quickness = { 2, 30812, 2 },
    improved_stormstrike = { 2, 1223031, 2 }, -- wowsims's tree (spell_data_auto_gen.go:238); the DB2 names the spell only
    maelstrom_weapon = { 2, 408498, 5 },
    rage_of_the_farseer = { 2, 425336, 1 },
    -- Restoration (tree 3)
    improved_healing_wave = { 3, 16182, 5 },
    tidal_focus = { 3, 16179, 5 },
    mindfulness = { 3, 1223033, 3 },
    natural_grace = { 3, 29187, 3 },
    totemic_focus = { 3, 16173, 5 },
    improved_reincarnation = { 3, 16184, 2 },
    ancestral_healing = { 3, 16176, 3 },
    healing_focus = { 3, 16181, 3 },
    water_shield = { 3, 408510, 1 },
    tidal_mastery = { 3, 16194, 5 },
    restorative_totems = { 3, 16187, 5 },
    mana_tide_totem = { 3, 16190, 1 },
    healing_way = { 3, 29206, 3 },
    natures_swiftness = { 3, 16188, 1 },
    purification = { 3, 16178, 5 },
    riptide = { 3, 408521, 1 },
})

-- Burning Totem (272433, the relic; wowsims item_totems.go:70-77): +3 s on Flame Shock, read as `set_bonus.burning_totem`.
spec:RegisterGear("burning_totem", 272433)
-- Polished Driftwood Icon (249398, the relic): 8% of the spirit regen while casting (the mana `fsr` share).
spec:RegisterGear("polished_driftwood_icon", 249398)
-- Tier 1 (wowsims sim/shaman/item_sets.go, db.json setId 2110 / 2111): five pieces of The Spiritcaller's Rage take 0.5 s
-- off Stormstrike's cooldown (1301709), of The Spiritcaller's Storm 30 s off Lightning Mastery's (1301711).
spec:RegisterGear("spiritcallers_rage", 273932, 273933, 273934, 273935, 280952, 280953, 280954, 280955, 280956, 280957)
spec:RegisterGear("spiritcallers_storm", 276538, 276539, 276540, 276541, 280958, 280959, 280960, 280961, 280962, 280963)

-- Improved Stormstrike's rank effect 2 (wowsims talents_enhancement.go:218-231): a dodge or parry of an attack on us
-- resets Stormstrike's cooldown. The rows are the victim side's (plain live); the reset stands from the dodge until the
-- next Stormstrike cast. Rank 2 only: rank 1's 50% roll is skipped (owner, 2026-11-11).
local CombatLogGetCurrentEventInfo, GetTime = Facade.CombatLogGetCurrentEventInfo, Facade.GetTime
local stormstrike_cast, stormstrike_reset = 0, 0

spec:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED", function()
    local _, subtype, _, sourceGUID, _, _, _, destGUID, _, _, _, actionType, _, _, spellMissType =
        CombatLogGetCurrentEventInfo()
    if sourceGUID == state.GUID and subtype == "SPELL_CAST_SUCCESS" and actionType == 17364 then
        stormstrike_cast = GetTime()
    elseif destGUID == state.GUID then
        local kind
        if subtype == "SWING_MISSED" then
            kind = actionType
        elseif subtype == "SPELL_MISSED" then
            kind = spellMissType
        end
        if kind == "DODGE" or kind == "PARRY" then
            stormstrike_reset = GetTime()
        end
    end
end)

spec:RegisterHook("reset_precast", function()
    if stormstrike_reset > stormstrike_cast and talent.improved_stormstrike.rank >= 2 then
        setCooldown("stormstrike", 0)
    end
end)

-- (SHA-120 r3) Water Shield's globe from a hit that lands on us (shields.go:64-71: OnSpellHitTaken, OutcomeLanded =
-- hit, crit, crush, glance or block, flags.go:126; the core's "land" on us: WOUND, BLOCKED or BLOCK): a plain fact
-- (victim-side UNIT_COMBAT). (r6, review M2/M4) The reaction spends the globe itself (`consume`: the shield up as of the
-- hit, its 3.5 s window open, shared with the crits'), the aura has no `consumedBy`, and the mana is a top-only gain
-- (as a crit's, `globe`) when it spent, or (r7, re-review I2) when the window may be open as the lagged rows on us read
-- it (consume's second answer): the stack keeps the exact window, the top a globe the game may pay.
spec:RegisterReaction("water_shield_globe", {
    who = "player",
    outcome = "land",
    now = function()
        local spent, open = consume("water_shield")
        if spent or open then
            mayGain(WATER_GLOBE * mana.max, "mana")
        end
    end,
})

-- The belief's `cast_id` (Families/Now.lua: the cast's own spell ID while its success is priced) in the sim: 0, the
-- forecast casts the top known rank (the spends' byRank).
spec:RegisterStateExpr("cast_id", function()
    return 0
end)

-- The time to each hand's next swing (Hekili_Warrior/Warrior.lua's, after Hekili's Classic profile): Enhancement's AoE
-- Chain Lightning reads wowsims's AnyAuto, the earlier hand (translator-5); a Shaman has no ranged auto. With no
-- off-hand weapon that hand never swings: 3600 s, so min() takes the main hand.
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

spec:RegisterStateExpr("offhand_remains", function()
    if offhand_speed <= 0 then
        return 3600 -- no off-hand weapon: that hand never swings (wowsims's NeverExpires)
    end
    local oh = (nextOH == 0 and combat == 0) and now or nextOH
    if now == query_time then
        local real = oh - now
        return real > 0 and real or 0
    end
    if query_time <= oh then
        return oh - query_time
    end
    return offhand_speed - (query_time - oh) % offhand_speed
end, {
    label = L["Time to Off Hand Swing"],
    doc = L["The time until your off hand swings again; 3600 with no weapon there."],
    category = L["Weapon Swings"],
    type = "seconds",
})

-- (X4) the defensive racials' thresholds: every pack's low-health line (translator rule 13, Protection Warrior's 50%),
-- every spec, shown to that race alone (L1839 (b), the race its `known` reads)
for _, r in ipairs({ { "stoneform", "dwarf" }, { "shatter_curse", "orc" } }) do
    local option = spec:HealthOption(r[1])
    option.hidden = function()
        return state.race[r[2]] ~= true
    end
    spec:RegisterSetting(r[1] .. "_health", 50, option)
end

-- BEGIN generated settings: `make wowsims-settings` writes these lines from tools/wowsims/settings/shaman.lua
-- (edit that file, not these lines; tests/Forever/settings_generated_spec.lua)
local SETTINGS_SECTIONS = {
    rotation = { name = L["Rotation"], desc = L["Which abilities the priority recommends."] },
}
spec:RegisterSetting("shield", "water", {
    type = "select",
    name = L["Shield"],
    desc = L["The shield you put up before the pull. {spell:324} is also kept up in combat; {spell:408510} only with {spell:408510} Refresh. {spell:408510} falls back to {spell:324} while it is not known. None: the priority never recommends a shield."],
    values = { water = "{spell:408510}", lightning = "{spell:324}", none = L["None"] },
    sorting = { "water", "lightning", "none" },
    spells = { water = "water_shield", lightning = "lightning_shield" },
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
}, "elemental")
spec:RegisterSetting("shield_refresh", false, {
    type = "toggle",
    name = L["{spell:408510} Refresh"],
    desc = L["Recasts {spell:408510} in combat once it is gone, while your mana is under {spell:408510} Refresh Threshold. Off: only before the pull."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "water_shield",
}, "elemental")
spec:RegisterSetting("shield_refresh_threshold", 20, {
    type = "range",
    name = L["{spell:408510} Refresh Threshold"],
    desc = L["With {spell:408510} Refresh on, {spell:408510} is recast in combat while your mana is under this share of your maximum."],
    min = 1,
    max = 100,
    step = 1,
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "water_shield",
    unit = "percent",
}, "elemental")
-- END generated settings

-- The priority, written by `make packs` (tools/make_pack.lua) from APLs/packs.lua and APLs/*.simc; edit those and run
-- it, never this block (tests/Forever/shaman_spec.lua checks it matches).
spec:RegisterPack(
    "Elemental (wowsims.com)",
    20261225000,
    [[Hekili:nNvupnooq4Fl8c0QRQTuwGDr0h40DN290TOtQ7Zj1nXPXxDIJSDGRsO8B)g7esDsSttrhR4fi445B(SNXJ)MG3LE)WBvisI9ECX8f3C5IfxpF(CVvY9zyVvzOGDOTWdPOe4N)ofNGtLiAX6rpZEwqsetdyjJvtCpLHcvGTjNqLFl1BJvCfz4aVvR(6dF)HhVd)kEERIjHH4sJWIa3U6UI1YyCX6QXMfX44NW8I1H4iuovwS(H)(VkwddxS2eJCYmLRfZeXOeu6SAxpRYqXuap64ja(CuQGcupeEMP8hruSgfgYsVaEyhEVyAX6Fdjr3zHhJ((3(basSuMjUB2STezC(gf1N1AQJbmb6g9LRqF6lZV5QRU9YPWgjNfrOWEnkqsyPIPzCmy8gKCzmgfMGesmx4heJ4BXtYfyFwuK)2GWLxw8NDS5xwo7zyHW9fXemnCcjAPalLK0TWYvp0Yl0t4IZlTDQ50NUlL9C65NTjpkQ5lYZS7mkzBSmfG3WHJ64X6zDXlUyZzoPZ4k(02vo5KqYXPBLXWgLpgXHhKmjorrTZ0pnvpQt7FMKggLZ33XmeH70iifd5lY4k(12o9AYnDb2yZQichdgPJtpH9XP4ecw4kQNG2MGCIXzJAJY4AywkKSumKJQneY5OWEtzIq1FKfiV3in61P7x(6AGuRLyKuf)cY5c8aHZ0elqwoI2PnZ(hg8gM7aC1EFgtnYBf)diyXfkmHko4uHA)NarfXBXpwGXIZkt3fXSGD(KuyBLNNjvoqQQEiNgavta4mnjb9pmUVo911UG6Lk64tz3)55MghI478552cnMgDBtJWjSusWjBNMJssi(qAU5KVUXKFNQcEElC854ioweFUjtCmhFzS6xmAOjr)GubfysaIs9l)tFkriNO0aSeQXajnLB5I2j2wsN7MBbxdtPBOLPEwtYAKc)690(Lx9TVBkYilLZEzu1YpIcSU8iqvGmeRx9MVipB8ytNUHYyH(QI()u8gCHoMVd2n(z4nq5arfqRI9h1jDcanop09TT9N6oh)u2ti99q9CXJAUh49KG9bu4OTUqfmVjjO)1V5yxnjIfKlwUqHSLvohNalvX9lNB)a2ggv2UQXIEM7HBABCiyzpcmm1xurhd20ehB393z76CJlYRbCSBeBPdWwK(0H0I0gtLndyH2vt1bjvgM7Tc0jlaeA1eHQCKq1RrdCHbEu3odofTHId9(1xvrdTDypg5TkGdfT4ee0XJTyLNeCTlmnJwMinWOMc7RCGTrCRbYdo(Pa)tobVveS72qRiPcTRDGwZyzxOAetbGKQw80TC1FaRswPjGhxxuB1O9g)mLAEIUXIkvBHtJ65QLATRnKHEAoUR(vBb6(C7HlDpDp3rzRT8cxo3IK1tJbU18QOXnoIYw1a3ilTHwyfu3oWvuhTYMW2uLSc2ppqyRvr7cUB1W9LHcNH(6(r8Y59vW4GuBxOCDjkUosBQe1eIpuAX1RaxvmARyUrP5(eP))RkDnhDDZrBz7L3w6x(b8AEFPcMHw6OwEV2QHEM3TIFnmTpZ6cMoQmp2DIVC6AK1eAON8p0GW7ftgAXIdnp8EXK21zQt0A2iXWD)BPJc994Ukpv3IHjhSqbniUQozS2bymB0qVF3P9d1L9R0nGOuyy44E7ertHJxEr1UHRQSlkbX15)wGO1Bv)LbTP4QhXcT(CZ9jM6DU4EFAL)avv2LI7b0(rRVf9BtXDJVmDFQI6TfGwFNABsIQxyU6b6iF1AB6HoWnR9(C8VHTxv6okxgZ4ER(kEhHskwp6pQ(pUOFT3)9d]]
)
spec:RegisterPack(
    "Enhancement (wowsims.com)",
    20261225000,
    [[Hekili:LNvxVnUTs0Fl7lPXObYFTjPjioa5I2IDVOBqb0(SKPLOSyTePbjvCnqH)T3HuowuuKYkPi9L(YUwuZCMHC(GZrjAA03JctrsC0ZZMm7MPZMD9KjtIcL73IJc3Is2Gwd)GIkH)9xO5iAcUetLhwE5o2obPueKWkhPeDFbdLQGBvfPq(vA0kNil2ItIcd)YtF7PNVh3GyuyojnfxRgwK0N5U)Wszo(WYJRnoJXXVG5hwMIZqvfG4p97)2HLWYhw2gLkYyLdiglYrLi6ydhy8rLfbaMfJUcSbhrffWwif(ntztI4WsuAkJ(dWp2G3lcoS8Nrs09o8Ll)2x)oasUuUvC)4XRjY8Qvk3FSLOJambFl7U5OpF3KBMp)2PbWbkNLrkGtDuIKWOIGTCmO8kKCrwbeoKm66kC8omAlJEfjBXNwvLLfuIi0yypLgJPjW)ldQ2E4)3bJFCXyolzZkIeZhegx8PAmc6A8Gnu2oQBJSdPmGiNGlsBmG5QE9VDeAAwfFFSKjXLAL1)kar4EvcIPOyXwoHUUJEAR6vtHKJPRL5XSSymId)WwF9Q9y51LOo6Kr4ytvE)XUpWiME3ZOyiFu775yubSt1cDXXh2MiFyHalLWjluH8Q4X1VUfu5iPYhtQ4c8aHZufhqwVI2OxvbsWYYIxNKUy6WG3qDpGRsx2YuR8EXVbbhMqHj0DbtfKxWXqeSu8ESJdyCyS6KxroKSetOWXkVARuzajIVgldsqcfCMQuI(dgpwx747uq9sL7exWE42RnvofX3eZRCfAAP0KwkHlzusYBwVw9tYyjvIfZoFFfNDtAAMWXQ6hXdlM1UKWBdbZ(bUv2zFiZ2q(uRvteJEiULFvbJLgR2xTpeBjdgkQ4BapXVmC4wE1(eUvnodbYJ5(fw9ch5WMIKGkkIRFmUGiKxPgGyHa8HcCCDEymNjr6CnyJQefsPXuCjblgcwigUheESfcfK15sQkuSIvOlfET1i0tGxcbAYgS9TyUD26(31vxM5FPyDcOXBBIytohO19FF1rgG0wBOA)qx5CPevaZYaxiGla4yLV2XhtrRkWPxC86cR3kKWKElUE0aSTr7LbiTk3nMYEb1iRzKBbCzfrfwpUFm3c4c9yzii4xGs4e5(ayESnpUy(fx6n(9xhdeMVOA7Olkj0lvHd9DKhJmxbPUMpp6XJOA5u6oMJCVbo)wujHrotY(KthuQywj6pJBV283rELLbDMnzjJZ4OLmFG5zrHWKVcWmw0duv4cflctxbE(zntLJOh9)EDS4OqRGfSaxnIebff(plt6JlvkscBApBNtztkHM7tOM0by)AM9OoNc7KtPqkuh9ug24eQ30lLh8zpEGXHIsSR9iMrsMsSBSeRBO6DMp1yX2PSN21tbZdp5UpLR0RHEg5oMC6SUNiT1rODS(F3ZgVbARiOVaTzARuDMPPs3xDBxwjM7z)0A67i1MG0Wq8SeL6Ru8etitBD(r5Tjq1BTMj7O3OzCqSYvy0yqoDhKxnTbZP3MH7s5Yv9FFMTHq1B3YDiJPm(Td04oyz928a)00uUXpD(cTgABMgUn9nfu3nWDuh6DMW2MyNc2PtgiUNy(5fp9DitTBb4fpdsHNbs7oa215wmbBSH5lA3NEQVs82uhBfsCqHudL)RnDYPSlM2Cl1O6R5BhYMDXZM0Pgp7YXg8oXcTlswSr1an0sRg6QA1Slf8Q2jgSA1gAAVdsT6lpgA69jEUAT8pGGsEtYRgZMArDTE8246VMUNzru2YF2DBB94qTvRHPvwWxUU9icg1vhVKSZGY134F6tH(FG78B3d5CTE65MD)DwA9PU7BWRER9T(W3UUc(n0zY6ZG76o1Z0bP9hfxN4aPoOkzoJhf(f8gsb5WYl)1J)Dr0Vo6Vp]]
)

-- (1.0.0 settings) each priority's stable id: the store keeps its setting values under it, so a renamed pack keeps
-- them. Hand-written, never changed.
spec:RegisterPackIDs({
    ["Elemental (wowsims.com)"] = "shaman-elemental-wowsims",
    ["Enhancement (wowsims.com)"] = "shaman-enhancement-wowsims",
})

-- The hand-built Enhancement list, replaced by Enhancement (wowsims.com): a saved choice of it falls back to the default.
spec:RetirePacks({ "Enhancement" })
