-- Hekili_Priest/Priest.lua
-- The Forever Priest (Discipline and Shadow, and an idle Holy, one spec a talent tree: Hekili:NewClass): the Priest kit
-- with Forever's spell data (ranks, costs, cooldowns, cast times and durations from the Forever DB2 at build
-- 1.60.1.70338, wowdb), mana under the five-second rule (`fsr`), the casts and the four channels (Mind Flay, Penance,
-- Starshards and the wand's Shoot: `channeled`, `tick_time`), Shadowform as a form (core's form reads, Sources/Forms.lua)
-- and its -50% on the Shadow spells' costs, Inner Focus and Holy Purpose as charged cost modifiers, Mental Agility's and
-- Devouring Contagion's cheaper spells, Divine Fury's faster Smite and Holy Fire, Improved Mind Blast's cooldown,
-- Improved Shadow Word: Pain's duration, the DoTs on the target from our casts, Dark Sacrifice's mana, and the school
-- lockouts (Hekili_Shared's locked_out_<school>). The priority is the wowsims.com pack "Shadow (wowsims.com)" on Shadow
-- (wowsims/forever's ui/specs/priest/dps/defaults.siml, translated; the generated block at the end). Discipline has no
-- priority (upstream deleted its Smite build, owner 2026-11-28): unsupported, like Holy.
-- Research: docs/research/2026-10-15-forever-priest/research.md.
-- From wowsims/forever's spell data, absent from the Forever DB2 at 70338 (ruling P6; in-game checks): the talents'
-- per-rank values where the DB2 holds only the top rank's row (Mental Agility, Devouring Contagion, Divine Fury,
-- Improved Mind Blast, Improved Shadow Word: Pain), the Forever-only talent nodes' trees and ranks (wowsims's
-- ui/sim/talents/trees/priest.json), Dark Inspiration (talent 1326159, aura 1326168), Dark Sacrifice's Spirit share.
-- Where the DB2 and wowsims's newer data (build 70450) disagree and wowsims's log casts its own (the Mage lane's ruling
-- M9 precedent; wowsims packs Task 14; in-game checks): Devouring Plague's cooldown 24 s (DB2 60 s), Shadow Word:
-- Death's 18 s (DB2 15 s).
-- Unmodelled: the procs' rolls (Holy Purpose from Searing Light, Spirit Tap below 5/5, Shadow Weaving: unseen; the
-- player aura walk reads the player's where plain). Spirit Tap 5/5 opens at our kill (the "kill" reaction, below).
-- Dark Inspiration is applied by a Mind Blast (in the mana regen
-- and the world; a Mind Flay's full channel is not: a channel's handler never runs, and the full-channel roll is unseen:
-- accepted, the aura read corrects it). Also unmodelled: the DoTs' resists, Shadow Word: Death's backlash, Inner
-- Focus's crit, pushback, the healing spells Shadowform forbids (no
-- priority casts one).
-- Credits: Hekili (registration API and pack format). wowsims/forever (MIT, https://github.com/wowsims/forever:
-- ui/specs/priest/dps/builds/*.build.json and sim/priest/) is the reference for the abilities and the talent, proc,
-- wand and Dark Sacrifice rules; no code is copied.

local Facade = Hekili.Client
local UnitClassBase = Facade.UnitClassBase
local L = Hekili:GetLocale("Hekili_Priest")

if UnitClassBase("player") ~= "PRIEST" then
    return
end

local state = Hekili.State
local floor = math.floor

-- The class kit and one spec a talent tree (ids the core's: Discipline 100051, Holy 100052, unsupported: a healing
-- tree; Shadow 100053; the client's one pseudo-spec only keys the legacy profile the core migrates). Icons: the DB2
-- talent tabs'. Shadow's package is its wowsims.com pack; Discipline and Holy are unsupported (no priorities).
local spec = Hekili:NewClass("PRIEST", {
    specs = {
        { key = "discipline", name = L["Discipline"], tree = 1, icon = 135987, role = "healer", unsupported = true },
        { key = "holy", name = L["Holy"], tree = 2, icon = 237542, role = "healer", unsupported = true },
        {
            key = "shadow",
            name = L["Shadow"],
            tree = 3,
            icon = 136207,
            role = "attack",
            ranged = true,
            package = "Shadow (wowsims.com)",
            settingsPage = true,
        },
    },
})
if not spec then
    return
end

-- Rank IDs, lowest first (the DB2's), each rank's mana cost or cast time.
local SHADOW_WORD_PAIN = { 589, 594, 970, 992, 2767, 10892, 10893, 10894 }
local SHADOW_WORD_PAIN_COST = { 25, 50, 95, 155, 230, 305, 385, 470 }
local MIND_BLAST = { 8092, 8102, 8103, 8104, 8105, 8106, 10945, 10946, 10947 }
local MIND_BLAST_COST = { 50, 80, 110, 150, 185, 225, 265, 310, 350 }
local MIND_FLAY = { 15407, 17311, 17312, 17313, 17314, 18807 }
local MIND_FLAY_COST = { 45, 70, 100, 135, 165, 205 }
local DEVOURING_PLAGUE = { 2944, 19276, 19277, 19278, 19279, 19280 }
local DEVOURING_PLAGUE_COST = { 215, 350, 495, 645, 810, 985 }
-- Forever's (level 32-56); not the level-0 rune 401955 (research §0)
local SHADOW_WORD_DEATH = { 1309595, 1309633, 1309635, 1309636 }
local SHADOW_WORD_DEATH_COST = { 175, 205, 250, 340 }
local SHADOWGUARD = { 18137, 19308, 19309, 19310, 19311, 19312 } -- the Troll's (wowsims priest.go)
local SHADOWGUARD_COST = { 50, 85, 120, 160, 200, 250 }
local DARK_SACRIFICE = { 1277324, 1277325, 1277326, 1277327, 1277328 } -- the Undead's
local STARSHARDS = { 10797, 19296, 19299, 19302, 19303, 19304, 19305 } -- the Night Elf's
local STARSHARDS_COST = { 50, 85, 140, 190, 245, 300, 350 }
local SMITE = { 585, 591, 598, 984, 1004, 6060, 10933, 10934 }
local SMITE_COST = { 20, 30, 60, 95, 140, 185, 230, 280 }
local SMITE_CAST = { 1.5, 2, 2.5, 2.5, 2.5, 2.5, 2.5, 2.5 }
local HOLY_FIRE = { 14914, 15262, 15263, 15264, 15265, 15266, 15267, 15261 }
local HOLY_FIRE_COST = { 85, 95, 125, 145, 170, 200, 230, 255 }
local PENANCE = { 402174, 1240720, 1240721, 1316995 }
local PENANCE_COST = { 150, 220, 270, 385 }
local HOLY_NOVA = { 15237, 15430, 15431, 27799, 27800, 27801 }
local HOLY_NOVA_COST = { 185, 290, 400, 520, 635, 750 }
local POWER_WORD_SHIELD = { 17, 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901 }
local POWER_WORD_SHIELD_COST = { 45, 80, 130, 175, 210, 250, 300, 355, 425, 500 }
local FADE = { 586, 9578, 9579, 9592, 10941, 10942 }
local RENEW = { 139, 6074, 6075, 6076, 6077, 6078, 10927, 10928, 10929, 25315 }
local POWER_WORD_FORTITUDE = { 1243, 1244, 1245, 2791, 10937, 10938 }
local INNER_FIRE = { 588, 7128, 602, 1006, 10951, 10952 }
local FEEDBACK = { 13896, 19271, 19273, 19274, 19275 }
local TOUCH_OF_WEAKNESS = { 2652, 19261, 19262, 19264, 19265, 19266 }
local HEX_OF_WEAKNESS = { 9035, 19281, 19282, 19283, 19284, 19285 }
local PSYCHIC_SCREAM = { 8122, 8124, 10888, 10890 }
local FORTITUDE_BUFF = { 1244, 1245, 2791, 10937, 10938, 21562, 21564 } -- Power Word: Fortitude's and Prayer of Fortitude's
local INNER_FIRE_COST = { 30, 65, 105, 165, 235, 315 }

-- The talents' per-rank values (wowsims's data; the DB2 carries the top rank's on rank 1): Mental Agility -3 / -7 /
-- -10% on Smite, Holy Fire and the instants its mask names; Devouring Contagion -25 / -50% on Devouring Plague; Divine
-- Fury -0.1 s a rank on Smite and Holy Fire; Improved Mind Blast -0.5 s a rank; Improved Shadow Word: Pain +3 s a rank.
-- A rank past wowsims's (the DB2's Era maxima: Mental Agility 5) reads as its last.
local MENTAL_AGILITY = { 0.03, 0.07, 0.1 }
local DEVOURING_CONTAGION = { 0.25, 0.5 }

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

-- A talent's per-rank value from `values` (0 untaken; past the list, its last).
local function perRank(values, r)
    return r > 0 and (values[r] or values[#values]) or 0
end

-- The value of the highest known rank (the first rank's before any is known).
local function byRank(values, ids)
    return function()
        return values[knownRank(ids)] or values[1]
    end
end

-- The same, less Mental Agility's percent (DB2 14520 effect 0: aura 108 misc 14; its mask names Power Word: Shield,
-- Smite, Inner Fire, Shadow Word: Pain, Devouring Plague, Power Infusion, Holy Fire, Holy Nova, Vampiric Embrace,
-- Shadowform and Shadowguard; wowsims's Smite log, gone with the Smite pack: 252 = 280 x 0.9 at 3/3).
local function agile(values, ids)
    return function()
        local c = values[knownRank(ids)] or values[1]
        -- a percent of base is rounded whole first; its cut is the cost modifier below (L1793 item 1)
        return c < 1 and c or c * (1 - perRank(MENTAL_AGILITY, talent.mental_agility.rank))
    end
end

-- Improved Healing's -5 / -10 / -15% (DB2 14912 effect 0: aura 108 misc 14; its mask names Lesser Heal, Heal, Greater
-- Heal, Penance and Prayer of Mending, not Flash Heal or Prayer of Healing); Soul Warding's -15% on Power Word: Shield.
local IMPROVED_HEALING = { 0.05, 0.1, 0.15 }

-- A cost by known rank (a fraction is a share of base mana), less the talents the flags name. Cost mods multiply
-- (wowsims spell_mod.go). A new closure per ability, none per call.
local function price(values, ids, agility, healing, warding)
    return function()
        local c = values[knownRank(ids)] or values[1]
        if agility and c >= 1 then -- a fraction's cut is the cost modifier (see agile)
            c = c * (1 - perRank(MENTAL_AGILITY, talent.mental_agility.rank))
        end
        if healing then
            c = c * (1 - perRank(IMPROVED_HEALING, talent.improved_healing.rank))
        end
        if warding and talent.soul_warding.rank > 0 then
            c = c * 0.85
        end
        return c
    end
end

-- Each spell refuses while an interrupt has its school locked out (Hekili_Shared's locked_out_<school>, C10). A new
-- closure per ability: each field function runs in the environment the engine gives it (in the belief's `now` context
-- the names are absent: never locked).
local function unlocked(school)
    if school == "shadow" then
        return function()
            return not locked_out_shadow, "shadow locked out"
        end
    elseif school == "holy" then
        return function()
            return not locked_out_holy, "holy locked out"
        end
    end
    return function()
        return not locked_out_arcane, "arcane locked out"
    end
end

-- A DoT's `now` or `handler`: the debuff on the target at its registered duration. A new closure per field: the
-- engine binds each field function to its own environment.
local function dot(key)
    return function()
        applyDebuff("target", key)
    end
end

-- Shadow Word: Pain's 18 s, +3 s a rank of Improved Shadow Word: Pain (wowsims's 3000 / 6000 ms; DB2 15275 aura 107
-- misc 1 +6000 at the top rank): its aura's duration, and its `now` and `handler` pass it (the belief takes no
-- function duration).
local function painDuration()
    return 18 + 3 * talent.improved_shadow_word_pain.rank
end
local function pain()
    return function()
        applyDebuff("target", "shadow_word_pain", 18 + 3 * talent.improved_shadow_word_pain.rank)
    end
end

-- Meditation (14521): 17/33/50% of the spirit regen while casting by rank (wowsims's curve, e5a9cd2a2d).
local MEDITATION = { 0.17, 0.33, 0.5 }

-- The five-second rule (C3): the regen per second the declared starting point the out-of-combat read and the in-combat
-- calibration replace, per spec as wowsims's logs measure it at 60 (Forever's Spirit regen is `6.25 + Spirit/8` a
-- second for every class, wowsims mana.go:75-76). Shadow (defaults.siml at f93a490633, priest_shadow.log): pre-pull 24.56
-- while casting and 37.12 at rest, so mp5 24.56 and the spirit part's other half 12.56 (S = 6.25 + 151/8 = 25.13; the
-- log's 25.94 while casting from 0.01 s is under Dark Inspiration). Discipline's seed is the dropped Smite build's (35.73 casting, 20.12 the rest).
-- UNMEASURED in game.
-- state.spec: the functions run in the state's environment (the file's `spec` is the class).
-- Dark Inspiration (aura 1326168, wowsims spells_auto_gen.go: Spirit +15%, 10 s; on Mind Blast and a full Mind Flay,
-- talents_shadow.go:107-138): the spirit part x (6.25 + (Spirit + its 15%, whole)/8) / (6.25 + Spirit/8), Spirit the
-- belief's out-of-combat read (1 before it); stats are whole (151 gains 22: the log's line, wowsims FloorGameStats).
-- Dark Sacrifice (1277324-1277328, 15 s): mana every 3 s, 320 at the top rank (DB2 aura 24) and Spirit once over its
-- five ticks (wowsims dark_sacrifice.go, the tooltip's $o2+$SPI).
-- shortcut: the top rank's 320 assumed; upgrade when a lower rank's build matters.
spec:RegisterResource(
    Enum.PowerType.Mana,
    {
        dark_inspiration = {
            aura = "dark_inspiration",
            spirit = function()
                local _, s = stat("UnitStat", 5)
                return s > 0 and 1 + (floor(15 * s / 100) / 8) / (6.25 + s / 8) or 1
            end,
        },
        -- Spirit Tap (15271, 15 s): Spirit +100% (aura 137) and 50% of the regen while casting (aura 134): the spirit
        -- part x (6.25 + 2 x Spirit/8) / (6.25 + Spirit/8), Spirit the belief's out-of-combat read (1 before it)
        spirit_tap = {
            aura = "spirit_tap",
            spirit = function()
                local _, s = stat("UnitStat", 5)
                return s > 0 and 1 + (s / 8) / (6.25 + s / 8) or 1
            end,
            share = 0.5,
        },
        dark_sacrifice = {
            aura = "dark_sacrifice",

            last = function()
                local app = state.buff.dark_sacrifice.applied
                return app + 3 * floor((state.query_time - app) / 3)
            end,

            interval = 3,
            value = function()
                local _, s = stat("UnitStat", 5)
                return 320 + s / 5
            end,
        },
    },
    nil,
    {
        fsr = {
            spirit = function()
                return state.spec.shadow and 12.56 or 20.12
            end,
            mp5 = function()
                return state.spec.shadow and 24.56 or 35.73
            end,
            share = function() -- Meditation's rank (the belief reads it after its talent walk), never the spec
                return MEDITATION[talent.meditation.rank] or 0
            end,
        },
        base = 1376, -- a fraction cost is of base mana (wowsims's priest base mana at 60, base_stats_auto_gen.go)
        rest = "max", -- mana rests full out of combat
    }
)

-- Mental Agility's cut on the percent-of-base costs (Shadowform, Power Infusion, Dispel Magic, Cure and Abolish
-- Disease, Elune's Grace): the cost is rounded whole, then cut unrounded (wowsims mana.go newManaCost, then spell.go
-- ApplyCostModifiers: 20% of 1376 = 275, x 0.9 = 247.5; L1793 item 1). Flat costs take it in their own function.
spec:RegisterCostMod({
    talent = "mental_agility",
    pct = { -MENTAL_AGILITY[1], -MENTAL_AGILITY[2], -MENTAL_AGILITY[3] },
    spells = { 15473, 10060, 527, 528, 552, 2651 },
})

-- The cost modifiers, each on the class mask's (or school's) registered rank-1 IDs: Shadowform's -50% on Shadow spells
-- (DB2 15473 effect 3: aura 72 misc 32, the school; wowsims's Shadow log: Mind Blast 175 = 350 x 0.5), Inner Focus's
-- free next spell (14751 effect 0: aura 108 misc 14 -100, a charge; its mask), Holy Purpose's free Holy Nova (1284536
-- effect 0, a charge; Searing Light's proc).
spec:RegisterCostMod({
    aura = "shadowform",
    pct = -0.5,
    spells = { 589, 2944, 8092, 15286, 15407, 15473, 18137, 1309595 },
})
spec:RegisterCostMod({
    aura = "inner_focus",
    pct = -1,
    charges = 1,
    spells = {
        17,
        585,
        588,
        589,
        2944,
        8092,
        10060,
        10797,
        14914,
        15237,
        15286,
        15407,
        15473,
        18137,
        402174,
        1309595,
        139,
        453,
        527,
        528,
        552,
        586,
        596,
        724,
        976,
        1243,
        2006,
        2050,
        2054,
        2060,
        2061,
        2651,
        2652,
        6346,
        8122,
        8129,
        9035,
        9484,
        13896,
        14752,
        15487,
        21562,
        27681,
        401859,
        1277331,
    },
})
spec:RegisterCostMod({ aura = "holy_purpose", pct = -1, charges = 1, spells = { 15237 } })

-- The wand's speed: the ranged hand's (UnitRangedDamage's first return, the belief's out-of-combat stat read), else
-- the dropped Smite build's Brilliant Wand (ItemSparse 249385, ItemDelay 1200) before a plain read.
local WAND_SPEED = 1.2
local function wand(s)
    return s > 0 and s or WAND_SPEED
end
local function wandSpeed()
    return function()
        return wand((stat("UnitRangedDamage")))
    end
end
-- Shoot's target aura: its one shot, a wand speed after the press (the world's), as each channel's aura lasts its
-- channel.
local function shot()
    return function()
        applyDebuff("target", "shoot", wand((stat("UnitRangedDamage"))))
    end
end

spec:RegisterAuras({
    -- A form (DB2 15473 effect 0: aura 36 misc 28): core's form reads keep it (Sources/Forms.lua); supersedes
    -- Hekili_Shared's id-less stub.
    shadowform = { id = 15473, duration = 3600, max_stack = 1 },
    shadowguard = { id = 18137, copy = rest(SHADOWGUARD), duration = 600, max_stack = 3 }, -- 3 charges
    inner_fire = { id = 588, copy = rest(INNER_FIRE), duration = 600, max_stack = 20 }, -- 20 charges
    inner_focus = { id = 14751, duration = 3600, max_stack = 1 }, -- until the next spell (DB2 -1)
    power_word_shield = { id = 17, copy = rest(POWER_WORD_SHIELD), duration = 30, max_stack = 1 },
    weakened_soul = { id = 6788, duration = 15, max_stack = 1 },
    -- The procs (unseen, observed only: no producer, the player aura walk reads them where plain): Spirit Tap below
    -- 5/5 (5/5 opens at our kill: the "kill" reaction), Dark Inspiration from Mind Blast and a full Mind Flay (wowsims's:
    -- absent from the DB2), Holy Purpose from Holy Fire's ticks (Searing Light).
    -- Spirit Tap's Spirit +100% (wowsims spells_auto_gen.go 15271: aura 137, misc 4): its part of Spirit (the stat
    -- split, L971), so a fall in combat takes it out of the belief's Spirit.
    spirit_tap = {
        id = 15271,
        copy = { 15270 },
        duration = 15,
        max_stack = 1,
        statsPct = { [5] = 2 },
        reapplies = true,
    },
    dark_inspiration = { id = 1326168, duration = 10, max_stack = 1, reapplies = true },
    -- The utility spells' auras (no priority casts them; registered for the displays and custom priorities).
    fade_buff = { id = 586, copy = rest(FADE), duration = 10, max_stack = 1 },
    renew = { id = 139, copy = rest(RENEW), duration = 15, tick_time = 3, max_stack = 1 },
    elunes_grace = { id = 2651, duration = 15, max_stack = 1 },
    feedback = { id = 13896, copy = rest(FEEDBACK), duration = 15, max_stack = 1 },
    touch_of_weakness = { id = 2943, copy = { 19249, 19251, 19252, 19253, 19254 }, duration = 120, max_stack = 1 }, -- the buff's ID, not the cast's
    -- The Cooldown Manager's items (the owner's live export, tests/Forever/fixtures/cdm): the ally and target effects
    -- and the passive talents' buffs it links, each under every ID it names, ranks and the talent's own.
    prayer_of_mending = {
        id = 401877,
        copy = { 1240848, 1240849, 401859, 1240826, 1240827 },
        duration = 30,
        max_stack = 1,
    },
    shackle_undead = { id = 9484, copy = { 9485, 10955, 1324415, 1324420, 1324422 }, duration = 50, max_stack = 1 },
    psychic_scream = { id = 8122, copy = rest(PSYCHIC_SCREAM), duration = 8, max_stack = 1 },
    silence = { id = 15487, copy = { 1324427 }, duration = 5, max_stack = 1 },
    fear_ward = { id = 6346, duration = 180, max_stack = 1 },
    abolish_disease = { id = 552, duration = 20, max_stack = 1 },
    mind_soothe = { id = 453, copy = { 8192, 10953 }, duration = 15, max_stack = 1 },
    shadow_protection = { id = 976, copy = { 10957, 10958, 27683 }, duration = 600, max_stack = 1 },
    -- divine_spirit (Prayer of Spirit's too) is Hekili_Shared/Shared/Auras.lua's: every class carries it (L971).
    -- L451: proc per the spell text at the pin (wowsims ab0f00e4fc talents_holy.go applyBlessedRecovery: "after being
    -- struck by a melee or ranged critical hit")
    blessed_recovery = { id = 27811, copy = { 27813 }, duration = 6, max_stack = 1, reapplies = true },
    -- L451: wowsims ab0f00e4fc talents_holy.go applyInspiration: a crit heal
    inspiration = { id = 14892, copy = { 14893 }, duration = 15, max_stack = 1, reapplies = true },
    spirit_of_redemption = { id = 20711, copy = { 27827 }, duration = 15, max_stack = 1 },
    -- L451: proc per the spell text at the pin (talents_shadow.go applyBlackout: "a 10% chance to stun"); shape: L2079
    blackout = { id = 15326, copy = { 15269 }, duration = 3600, max_stack = 1, reapplies = true },
    -- Martyrdom's; L451: proc per the spell text at the pin (wowsims ab0f00e4fc talents_discipline.go applyMartyrdom:
    -- "a X% chance to gain Focused Casting ... after being the victim of a ... critical strike")
    focused_casting = { id = 27828, duration = 6, max_stack = 1, reapplies = true },
    hex_of_weakness = { id = 9035, copy = rest(HEX_OF_WEAKNESS), duration = 120, max_stack = 1 },
    power_word_fortitude = { id = 1243, copy = FORTITUDE_BUFF, duration = 3600, max_stack = 1 }, -- the Prayer's ranks too (the CDM links them)
    -- L451: wowsims ab0f00e4fc talents_discipline.go applyDivineAegis: a crit heal
    divine_aegis = { id = 431624, copy = { 431622 }, duration = 12, max_stack = 1, reapplies = true },
    holy_purpose = { id = 1284536, copy = { 14909 }, duration = 10, max_stack = 1, reapplies = true }, -- 14909: the Searing Light talent the Cooldown Manager links (no pack line reads the buff)
    dark_sacrifice = { id = 1277324, copy = rest(DARK_SACRIFICE), duration = 15, tick_time = 3, max_stack = 1 },
    -- The target's (unreadable in combat), modelled from our casts.
    shadow_word_pain = {
        id = 589,
        copy = rest(SHADOW_WORD_PAIN),
        duration = painDuration,
        tick_time = 3,
        max_stack = 1,
    },
    devouring_plague = { id = 2944, copy = rest(DEVOURING_PLAGUE), duration = 24, tick_time = 3, max_stack = 1 },
    holy_fire = { id = 14914, copy = rest(HOLY_FIRE), duration = 10, tick_time = 2, max_stack = 1 },
    vampiric_embrace = { id = 15286, duration = 30, max_stack = 1 },
    shadow_weaving = { id = 15258, copy = { 15257 }, duration = 15, max_stack = 5, reapplies = true },
    -- The channels' auras on the target (wowsims's logs key each by the cast's ID; the client's Penance channel aura is
    -- the DB2's 1316994-family child: unmeasured).
    mind_flay = { id = 15407, copy = rest(MIND_FLAY), duration = 3, tick_time = 1, max_stack = 1 },
    starshards = { id = 10797, copy = rest(STARSHARDS), duration = 6, tick_time = 1, max_stack = 1 },
    penance = { id = 402174, copy = rest(PENANCE), duration = 2, tick_time = 1, max_stack = 1 },
    shoot = { id = 5019, duration = WAND_SPEED, max_stack = 1 },
})

spec:RegisterAbilities({
    shadow_word_pain = {
        id = 589,
        copy = rest(SHADOW_WORD_PAIN),
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = agile(SHADOW_WORD_PAIN_COST, SHADOW_WORD_PAIN),
        spendType = "mana",

        startsCombat = true,
        known = knows(SHADOW_WORD_PAIN),
        usable = unlocked("shadow"),

        now = pain(),
        handler = pain(),
    },

    -- 1.5 s; 8 s, -0.5 s a rank of Improved Mind Blast (DB2 category recovery 8000; 15273 aura 107 misc 11).
    mind_blast = {
        id = 8092,
        copy = rest(MIND_BLAST),
        cast = function()
            return 1.5 * haste
        end,
        cooldown = function()
            return 8 - 0.5 * talent.improved_mind_blast.rank
        end,
        gcd = "spell",

        spend = byRank(MIND_BLAST_COST, MIND_BLAST),
        spendType = "mana",

        startsCombat = true,
        known = knows(MIND_BLAST),
        usable = unlocked("shadow"),

        -- Dark Inspiration on every Mind Blast (wowsims talents_shadow.go; a miss is rare, the aura read corrects it);
        -- two closures, each with its own environment (the belief's `now` and the sim's `handler`).
        now = function()
            if talent.dark_inspiration.rank > 0 then
                applyBuff("dark_inspiration")
            end
        end,
        handler = function()
            if talent.dark_inspiration.rank > 0 then
                applyBuff("dark_inspiration")
            end
        end,
    },

    -- A channel of 3 s, a tick a second (DB2 period 1000; a channel's `handler` never runs in Hekili's simulation:
    -- `start`).
    mind_flay = {
        id = 15407,
        copy = rest(MIND_FLAY),
        cast = function()
            return 3 * haste
        end,
        channeled = true,
        tick_time = function()
            return haste
        end,
        cooldown = 0,
        gcd = "spell",

        spend = byRank(MIND_FLAY_COST, MIND_FLAY),
        spendType = "mana",

        startsCombat = true,
        known = knows(MIND_FLAY),
        usable = unlocked("shadow"),

        now = dot("mind_flay"),
        start = dot("mind_flay"),
    },

    -- 24 s (wowsims's data, build 70450: CategoryCooldownMs 24000 on every rank; its log recasts it 24.5-26 s apart; the
    -- DB2 at 70338 says 60 s, category 691: the Mage lane's ruling M9 precedent, an in-game check); -25 / -50% a rank of
    -- Devouring Contagion (DB2 1309950 effect 0; wowsims's Shadow log: 246.25 = 985 x 0.5 x 0.5 in Shadowform) after
    -- Mental Agility.
    devouring_plague = {
        id = 2944,
        copy = rest(DEVOURING_PLAGUE),
        cast = 0,
        cooldown = 24,
        gcd = "spell",

        spend = function()
            return (DEVOURING_PLAGUE_COST[knownRank(DEVOURING_PLAGUE)] or DEVOURING_PLAGUE_COST[1])
                * (1 - perRank(MENTAL_AGILITY, talent.mental_agility.rank))
                * (1 - perRank(DEVOURING_CONTAGION, talent.devouring_contagion.rank))
        end,
        spendType = "mana",

        startsCombat = true,
        known = knows(DEVOURING_PLAGUE),
        usable = unlocked("shadow"),

        now = dot("devouring_plague"),
        handler = dot("devouring_plague"),
    },

    -- 18 s (wowsims's data, build 70450: CategoryCooldownMs 18000 on every rank; its log recasts it 18.3 s apart at the
    -- least; the DB2 at 70338 says 15 s, category 1169: ruling M9's precedent, an in-game check).
    shadow_word_death = {
        id = 1309595,
        copy = rest(SHADOW_WORD_DEATH),
        cast = 0,
        cooldown = 18,
        gcd = "spell",

        spend = byRank(SHADOW_WORD_DEATH_COST, SHADOW_WORD_DEATH),
        spendType = "mana",

        startsCombat = true,
        known = knows(SHADOW_WORD_DEATH),
        usable = unlocked("shadow"),
    },

    vampiric_embrace = {
        id = 15286,
        cast = 0,
        cooldown = 30, -- DB2 70707 and wowsims (spells_auto_gen.go 15286)
        gcd = "spell",

        spend = agile({ 40 }, { 15286 }),
        spendType = "mana",

        startsCombat = true,
        known = knows({ 15286 }),
        usable = unlocked("shadow"),

        now = dot("vampiric_embrace"),
        handler = dot("vampiric_embrace"),
    },

    -- 40% of base mana (DB2 PowerCostPct), Mental Agility's cut; its own 1.5 s recovery (category 39).
    shadowform = {
        id = 15473,
        cast = 0,
        cooldown = 1.5,
        cooldownAfter = "shadowform", -- cooldown on event (attribute 0x02000000): it starts when the aura ends
        gcd = "spell",

        spend = function()
            return 0.4
        end,
        spendType = "mana",

        startsCombat = false,
        known = knows({ 15473 }),
        nobuff = "shadowform",

        now = function()
            applyBuff("shadowform")
        end,
        handler = function()
            applyBuff("shadowform")
        end,
    },

    shadowguard = {
        id = 18137,
        copy = rest(SHADOWGUARD),
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = agile(SHADOWGUARD_COST, SHADOWGUARD),
        spendType = "mana",

        startsCombat = false,
        known = knows(SHADOWGUARD),

        now = function()
            applyBuff("shadowguard", nil, 3)
        end,
        handler = function()
            applyBuff("shadowguard", nil, 3)
        end,
    },

    -- No mana cost: health (DB2 aura 226). 600 s (category 1144). Its mana is the resource's dark_sacrifice entry while
    -- its aura is up.
    dark_sacrifice = {
        id = 1277324,
        copy = rest(DARK_SACRIFICE),
        cast = 0,
        cooldown = 600,
        gcd = "spell",

        startsCombat = false,
        toggle = "cooldowns",
        known = knows(DARK_SACRIFICE),
        usable = unlocked("shadow"),

        now = function()
            applyBuff("dark_sacrifice")
        end,
        handler = function()
            applyBuff("dark_sacrifice")
        end,
    },

    -- A channel of 6 s, a tick a second (DB2 SpellMisc channel flag; period 1000); 30 s (category 2522).
    starshards = {
        id = 10797,
        copy = rest(STARSHARDS),
        cast = function()
            return 6 * haste
        end,
        channeled = true,
        tick_time = function()
            return haste
        end,
        cooldown = 30,
        gcd = "spell",

        spend = byRank(STARSHARDS_COST, STARSHARDS),
        spendType = "mana",

        startsCombat = true,
        known = knows(STARSHARDS),
        usable = unlocked("arcane"),

        now = dot("starshards"),
        start = dot("starshards"),
    },

    -- -0.1 s a rank of Divine Fury (DB2 18530 aura 107 misc 10; its mask names Smite and Holy Fire).
    smite = {
        id = 585,
        copy = rest(SMITE),
        cast = function()
            return ((SMITE_CAST[knownRank(SMITE)] or SMITE_CAST[1]) - 0.1 * talent.divine_fury.rank) * haste
        end,
        cooldown = 0,
        gcd = "spell",

        spend = agile(SMITE_COST, SMITE),
        spendType = "mana",

        startsCombat = true,
        known = knows(SMITE),
        usable = unlocked("holy"),
    },

    -- 3.5 s, Divine Fury's cut; its DoT (10 s, a tick each 2 s) from the cast's success.
    holy_fire = {
        id = 14914,
        copy = rest(HOLY_FIRE),
        cast = function()
            return (3.5 - 0.1 * talent.divine_fury.rank) * haste
        end,
        cooldown = 0,
        gcd = "spell",

        spend = agile(HOLY_FIRE_COST, HOLY_FIRE),
        spendType = "mana",

        startsCombat = true,
        known = knows(HOLY_FIRE),
        usable = unlocked("holy"),

        now = dot("holy_fire"),
        handler = dot("holy_fire"),
    },

    -- A channel of 2 s, a bolt at its start and each second (DB2 1316994 period 1000: three); 12 s (category 2414).
    penance = {
        id = 402174,
        copy = rest(PENANCE),
        cast = function()
            return 2 * haste
        end,
        channeled = true,
        tick_time = function()
            return haste
        end,
        cooldown = 12,
        gcd = "spell",

        spend = price(PENANCE_COST, PENANCE, false, true),
        spendType = "mana",

        startsCombat = true,
        known = knows(PENANCE),
        usable = unlocked("holy"),

        now = dot("penance"),
        start = dot("penance"),
    },

    -- Every enemy within 10 yards; free under Holy Purpose (its cost modifier takes the charge).
    holy_nova = {
        id = 15237,
        copy = rest(HOLY_NOVA),
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = agile(HOLY_NOVA_COST, HOLY_NOVA),
        spendType = "mana",

        startsCombat = true,
        targetOnly = true, -- around the player: for no single enemy
        known = knows(HOLY_NOVA),
        usable = unlocked("holy"),
    },

    -- 4 s (category 56), 0 with Soul Warding, which also cuts its cost 15% (DB2 402000: aura 107 misc 11 -4000, aura 108
    -- misc 14 -15); Weakened Soul for 15 s.
    power_word_shield = {
        id = 17,
        copy = rest(POWER_WORD_SHIELD),
        cast = 0,
        cooldown = function()
            return talent.soul_warding.rank > 0 and 0 or 4
        end,
        gcd = "spell",

        spend = price(POWER_WORD_SHIELD_COST, POWER_WORD_SHIELD, true, false, true),
        spendType = "mana",

        startsCombat = false,
        toggle = "defensives",
        known = knows(POWER_WORD_SHIELD),
        nobuff = "weakened_soul",

        now = function()
            applyBuff("power_word_shield")
            applyBuff("weakened_soul")
        end,
        handler = function()
            applyBuff("power_word_shield")
            applyBuff("weakened_soul")
        end,
    },

    inner_fire = {
        id = 588,
        copy = rest(INNER_FIRE),
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = agile(INNER_FIRE_COST, INNER_FIRE),
        spendType = "mana",

        startsCombat = false,
        known = knows(INNER_FIRE),

        now = function()
            applyBuff("inner_fire", nil, 20)
        end,
        handler = function()
            applyBuff("inner_fire", nil, 20)
        end,
    },

    -- Off the GCD (DB2 start recovery 0); 180 s from the spend (wowsims's OnExpire).
    inner_focus = {
        id = 14751,
        cast = 0,
        cooldown = 180,
        cooldownAfter = "inner_focus", -- cooldown on event (attribute 0x02000000): it starts when the aura ends
        gcd = "off",

        startsCombat = false,
        toggle = "cooldowns",
        known = knows({ 14751 }),
        nobuff = "inner_focus",

        now = function()
            applyBuff("inner_focus")
        end,
        handler = function()
            applyBuff("inner_focus")
        end,
    },

    -- 20% of base mana, Mental Agility's cut; off the GCD; 180 s. On the player here (the wowsims builds cast it on
    -- themselves); the aura is Hekili_Shared's (`shared = "player"`: another Priest's too), not re-registered.
    power_infusion = {
        id = 10060,
        cast = 0,
        cooldown = 180,
        gcd = "off",

        spend = function()
            return 0.2
        end,
        spendType = "mana",

        startsCombat = false,
        toggle = "cooldowns",
        known = knows({ 10060 }),

        now = function()
            applyBuff("power_infusion")
        end,
        handler = function()
            applyBuff("power_infusion")
        end,
    },

    -- The wand (5019, off the GCD, free): wowsims's Shoot is a channel that blocks the rotation until its one shot, a
    -- wand speed later (its core/wand.go; the former Smite log's target aura 5019 from the cast to the shot).
    -- UNMEASURED: what the client shows for an auto-repeat Shoot (a channel, a success per shot).
    -- No `rangedSwing` (L2261, L2291): no shipped list presses Shoot, and the client's wand Shoot is an auto-repeat that
    -- was never captured (does each shot succeed as a cast of ours? the L2261 class). At the pin a cast fires one shot and a
    -- channel keeps shooting (wand.go). Open: probe it in game before declaring rangedSwing.
    shoot = {
        id = 5019,
        expects = "travel",
        velocity = 20,
        school = "physical", -- the wand's school: U7 deferred
        cast = wandSpeed(),
        channeled = true,
        tick_time = wandSpeed(),
        cooldown = 0,
        gcd = "off",

        startsCombat = true,
        known = knows({ 5019 }),

        now = shot(),
        start = shot(),
    },
})

-- The heals and utility a Shadow or Discipline build can press (wowsims/forever's sim/priest registers the same set;
-- ranks, costs, cast times and cooldowns from its spell data, the DB2's): registered for their mana and cooldowns, none
-- in a priority. Mental Agility's mask (DB2 14520: Renew, Fade, Scream, Chastise, Prayer of Mending, the buffs, and
-- every spell with the class's instant bit) and Improved Healing's are the flags. A heal lands on an ally, so only the
-- self buffs (Fade, Elune's Grace, Feedback, Touch and Hex of Weakness) get a handler.
-- Keys `heal_spell` and `fade_spell`: the core's boundary test bans the bare words (a hit kind, a visual). No school
-- lockout (`unlocked`): no priority casts them, and the belief reads no locked_out_*.
-- Unregistered: Mind Control and Mind Vision (channels of unmeasured shape), Levitate (a reagent), Binding Heal and
-- Pain Suppression (absent from wowsims's Priest kit), Prayer of Shadow Protection (ID unknown).
-- Improved Psychic Scream: -2 s a rank (the wowsims pin's rank curve for 15392 is {-2000, -4000} ms).
local function selfBuff(key)
    return function()
        applyBuff(key)
    end
end

local function utility(ids, costs, o)
    local a = {
        id = ids[1],
        cast = o.cast or 0,
        cooldown = o.cooldown or 0,
        gcd = "spell",
        startsCombat = o.combat or false,
        targetOnly = o.targetOnly, -- some creature types or an enemy with mana only, or around the player
        known = knows(ids),
    }
    if #ids > 1 then
        a.copy = rest(ids)
    end
    if costs then
        a.spend = price(costs, ids, o.agile, o.healing)
        a.spendType = "mana"
    end
    if o.buff then
        a.now = selfBuff(o.buff)
        a.handler = selfBuff(o.buff)
    end
    a.toggle = o.toggle
    if o.race then -- a race-locked spell: known only to that race (state.race: the client's race token, as race packs)
        a.known = function()
            return state.race[o.race] == true and knownRank(ids) > 0
        end
    end
    return a
end

-- Silence as Shadow's kick (D7: in with the real kicks; DB2 15487 silences 5 s, no interrupt effect of its own): on
-- the Interrupts toggle, only while the target casts (`debuff`) at the engine's interrupt timing (`readyTime`).
local function silence()
    local a = utility({ 15487 }, { 225 }, { cooldown = 45, agile = true, combat = true, toggle = "interrupts" })
    a.debuff, a.readyTime, a.usable = "casting", state.timeToInterrupt, unlocked("shadow")
    a.handler = function()
        applyDebuff("target", "silence")
        interrupt()
    end
    return a
end

-- A cast of `base` seconds, hasted, less `per` of a talent's rank (no talent: key nil).
local function castTime(base, key, per)
    return function()
        return (base - (key and per * talent[key].rank or 0)) * haste
    end
end

local LESSER_HEAL = { 2050, 2052, 2053 }
local LESSER_HEAL_CAST = { 1.5, 2, 2.5 }
local HEAL = { 2054, 2055, 6063, 6064 }
local GREATER_HEAL = { 2060, 10963, 10964, 10965, 25314 }
local FLASH_HEAL = { 2061, 9472, 9473, 9474, 10915, 10916, 10917 }
local PRAYER_OF_HEALING = { 596, 996, 10960, 10961, 25316 }
local PRAYER_OF_MENDING = { 401859, 1240826, 1240827 }
local MANA_BURN = { 8129, 8131, 10874, 10875, 10876 }
local DESPERATE_PRAYER = { 13908, 19236, 19238, 19240, 19241, 19242, 19243 }
local DISPEL_MAGIC = { 527, 988 }
local CHASTISE = { 1277331, 1277332, 1277333, 1277334, 1277335 }
local PRAYER_OF_FORTITUDE = { 21562, 21564 }
local DIVINE_SPIRIT = { 14752, 14818, 14819, 27841 }
local SHADOW_PROTECTION = { 976, 10957, 10958 }
local SHACKLE_UNDEAD = { 9484, 9485, 10955 }
local RESURRECTION = { 2006, 2010, 10880, 10881, 20770 }
local MIND_SOOTHE = { 453, 8192, 10953 }
local LIGHTWELL = { 724, 27870, 27871 }

spec:RegisterAbilities({
    -- Divine Fury's -0.1 s a rank on Heal and Greater Heal (DB2 18530's mask), Improved Healing's cost on the three
    -- ranked heals; Flash Heal and Prayer of Healing outside both.
    lesser_heal = utility(LESSER_HEAL, { 30, 45, 75 }, {
        cast = function()
            return (LESSER_HEAL_CAST[knownRank(LESSER_HEAL)] or LESSER_HEAL_CAST[1]) * haste
        end,
        healing = true,
    }),
    heal_spell = utility(HEAL, { 155, 205, 255, 305 }, { cast = castTime(3, "divine_fury", 0.1), healing = true }),
    greater_heal = utility(
        GREATER_HEAL,
        { 370, 455, 545, 655, 710 },
        { cast = castTime(3, "divine_fury", 0.1), healing = true }
    ),
    flash_heal = utility(FLASH_HEAL, { 125, 155, 185, 215, 265, 315, 380 }, { cast = castTime(1.5) }),
    renew = utility(RENEW, { 30, 65, 105, 140, 170, 205, 250, 305, 365, 410 }, { agile = true }),
    prayer_of_healing = utility(PRAYER_OF_HEALING, { 410, 560, 770, 1030, 1070 }, { cast = castTime(3) }),
    prayer_of_mending = utility(PRAYER_OF_MENDING, { 210, 305, 390 }, { cooldown = 10, agile = true, healing = true }),
    -- Improved Mana Burn: -0.5 s a rank (DB2 14750: aura 107 misc 10 -1000 at 2/2).
    mana_burn = utility(
        MANA_BURN,
        { 95, 140, 185, 225, 270 },
        { cast = castTime(3, "improved_mana_burn", 0.5), combat = true, targetOnly = true }
    ),
    -- Improved Psychic Scream: -2 s a rank on its 30 s (DB2 15392: aura 107 misc 11 -4000 at 2/2).
    psychic_scream = utility(PSYCHIC_SCREAM, { 100, 140, 180, 210 }, {
        cooldown = function()
            return 30 - 2 * talent.improved_psychic_scream.rank
        end,
        agile = true,
        combat = true,
        targetOnly = true,
    }),
    fade_spell = utility(FADE, { 40, 75, 125, 175, 225, 275 }, { cooldown = 30, agile = true, buff = "fade_buff" }),
    -- owner L1808: "Desperate Prayer is exclusive to dwarf priests" (Forever: wowsims's priest spell data, the DB2
    -- rows; the live Cooldown Manager catalog is filtered); a self-heal, under Defensives
    desperate_prayer = utility(DESPERATE_PRAYER, nil, { cooldown = 600, toggle = "defensives", race = "dwarf" }),
    dispel_magic = utility(DISPEL_MAGIC, { 0.18, 0.18 }, { agile = true }),
    cure_disease = utility({ 528 }, { 0.15 }, { agile = true }),
    abolish_disease = utility({ 552 }, { 0.15 }, { agile = true }),
    elunes_grace = utility({ 2651 }, { 0.03 }, { cooldown = 300, agile = true, buff = "elunes_grace" }),
    fear_ward = utility({ 6346 }, { 100 }, { cooldown = 180, agile = true }),
    feedback = utility(FEEDBACK, { 55, 100, 140, 190, 230 }, { cooldown = 180, agile = true, buff = "feedback" }),
    chastise = utility(
        CHASTISE,
        { 50, 100, 135, 180, 225 },
        { cooldown = 120, agile = true, combat = true, targetOnly = true }
    ),
    silence = silence(),
    touch_of_weakness = utility(
        TOUCH_OF_WEAKNESS,
        { 25, 45, 75, 105, 145, 195 },
        { agile = true, buff = "touch_of_weakness" }
    ),
    hex_of_weakness = utility(
        HEX_OF_WEAKNESS,
        { 35, 55, 90, 130, 180, 240 },
        { agile = true, buff = "hex_of_weakness" }
    ),
    power_word_fortitude = utility(POWER_WORD_FORTITUDE, { 60, 155, 400, 745, 1170, 1695 }, { agile = true }),
    prayer_of_fortitude = utility(PRAYER_OF_FORTITUDE, { 2600, 3400 }, { agile = true }),
    divine_spirit = utility(DIVINE_SPIRIT, { 285, 420, 785, 970 }, { agile = true }),
    prayer_of_spirit = utility({ 27681 }, { 1940 }, { agile = true }),
    shadow_protection = utility(SHADOW_PROTECTION, { 250, 450, 650 }, { agile = true }),
    shackle_undead = utility(
        SHACKLE_UNDEAD,
        { 90, 120, 150 },
        { cast = castTime(1.5), combat = true, targetOnly = true }
    ),
    resurrection = utility(RESURRECTION, { 0.75, 0.75, 0.75, 0.75, 0.75 }, { cast = castTime(10) }),
    mind_soothe = utility(MIND_SOOTHE, { 50, 70, 90 }, { agile = true, combat = true, targetOnly = true }),
    lightwell = utility(LIGHTWELL, { 225, 295, 365 }, { cast = castTime(1.5), cooldown = 600 }),
})

-- Talents: { talent tree (1 Discipline, 2 Holy, 3 Shadow: the dominant tree picks the spec), rank 1's spell, max rank
-- }: Forever's tree as wowsims/forever's ui/sim/talents/trees/priest.json lists it (tools/wowsims/talents.lua writes it;
-- tests/Forever/talent_trees_spec.lua checks it and the spec detection over it). A key is Classic's where the talent
-- exists there (code reads `talent.<key>.rank`), else the snake_case of the node's name. The costs read Mental Agility
-- and Devouring Contagion, the cast times Divine Fury, Mind Blast's cooldown Improved Mind Blast, Shadow Word: Pain's
-- duration Improved Shadow Word: Pain.
spec:RegisterTalents({
    -- Discipline (tree 1)
    power_in_light = { 1, 1309969, 5 },
    wand_specialization = { 1, 14524, 2 },
    twin_disciplines = { 1, 1225132, 5 },
    silent_resolve = { 1, 14523, 3 },
    holy_precision = { 1, 1309957, 3 },
    mental_strength = { 1, 18551, 5 },
    martyrdom = { 1, 14531, 2 },
    mental_agility = { 1, 14520, 3 },
    inner_focus = { 1, 14751, 1 },
    improved_power_word_shield = { 1, 14748, 3 },
    meditation = { 1, 14521, 3 },
    improved_inner_fire = { 1, 14747, 3 },
    improved_mana_burn = { 1, 14750, 2 },
    soul_warding = { 1, 402000, 1 },
    penance = { 1, 402174, 1 },
    renewed_hope = { 1, 425280, 5 },
    divine_aegis = { 1, 431622, 3 },
    power_infusion = { 1, 10060, 1 },
    -- Holy (tree 2)
    twilight_focus = { 2, 14913, 3 },
    improved_renew = { 2, 14908, 3 },
    holy_specialization = { 2, 14889, 5 },
    spell_warding = { 2, 27900, 5 },
    divine_fury = { 2, 18530, 5 },
    holy_nova = { 2, 15237, 1 },
    blessed_recovery = { 2, 27811, 3 },
    inspiration = { 2, 14892, 3 },
    holy_reach = { 2, 27789, 2 },
    improved_healing = { 2, 14912, 3 },
    searing_light = { 2, 14909, 2 },
    holy_binding = { 2, 1328569, 1 },
    litany_of_light = { 2, 1317006, 2 },
    spirit_of_redemption = { 2, 20711, 1 },
    spiritual_guidance = { 2, 14901, 5 },
    spiritual_healing = { 2, 14898, 3 },
    prayer_of_mending = { 2, 401859, 1 },
    -- Shadow (tree 3)
    shadow_focus = { 3, 15260, 5 },
    blackout = { 3, 15326, 5 }, -- wowsims's node names 15326, the DB2's rank 5
    spirit_tap = { 3, 15270, 5 },
    improved_mind_blast = { 3, 15273, 5 },
    improved_shadow_word_pain = { 3, 15275, 2 },
    shadow_reach = { 3, 17322, 2 },
    improved_psychic_scream = { 3, 15392, 2 },
    mind_flay = { 3, 15407, 1 },
    improved_mind_flay = { 3, 1225139, 2 },
    dark_inspiration = { 3, 1326159, 5 },
    vampiric_embrace = { 3, 15286, 1 },
    shadow_weaving = { 3, 15257, 3 },
    silence = { 3, 15487, 1 },
    devouring_contagion = { 3, 1309950, 2 },
    early_demise = { 3, 1310076, 2 },
    darkness = { 3, 15259, 5 },
    shadowform = { 3, 15473, 1 },
})

-- Shadow's Starshards (the Night Elf racial): wowsims casts it when its expected damage per cast beats Mind Flay's, which
-- this addon cannot compute (the translator has no spellExpectedDpet), so the player says it (owner 2026-11-07); the pack's
-- `extra` line reads it. Off by default: the pack is wowsims's without that line.
spec:RegisterSetting("prefer_starshards", false, {
    type = "toggle",
    name = L["Prefer {spell:10797}"],
    spell = "starshards",
    desc = L["Shadow only, and only when you know {spell:10797} (the Night Elf racial). When enabled, the priority shows {spell:10797} before {spell:15407} whenever {spell:8092} is 4 seconds or more from ready. Off: the priority never shows {spell:10797}."],
    width = "full",
}, "shadow")
local SETTINGS_SECTIONS = {
    rotation = { name = L["Rotation"], desc = L["Which abilities the priority recommends."] },
}
-- (owner 2026-12-12, MP) wowsims's rotation has both lines commented out (`# cast vampiric_embrace`, `# strict_sequence(cast
-- inner_focus, cast starshards)`), so the pack's `extra` and `seqSwap` lines read these; off by default
spec:RegisterSetting("use_vampiric_embrace", false, {
    type = "toggle",
    name = L["Use {spell:15286}"],
    spell = "vampiric_embrace",
    desc = L["Recommends {spell:15286} in the rotation."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
}, "shadow")
spec:RegisterSetting("inner_focus_starshards", false, {
    type = "toggle",
    name = L["{spell:14751} on {spell:10797}"],
    spell = "inner_focus",
    desc = L["Shadow only, and only when you know {spell:10797} (the Night Elf racial) and {spell:14751}. When enabled, the priority recommends {spell:14751} when {spell:10797} is ready and then {spell:10797}, instead of {spell:14751} with {spell:15407}. Off: {spell:14751} goes with {spell:15407}."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
}, "shadow")

-- (L1808, owner "Setting per line") the health threshold of the packs' Power Word: Shield (50%) lines (the recipes'
-- `extra`, the def-int-beyond-wowsims review's defaults): a 1-100 slider on every spec
spec:RegisterSetting("power_word_shield_health", 50, spec:HealthOption("power_word_shield"))
-- Desperate Prayer's line (Dwarf priests only; the review's 40%, its proposed value): every spec, shown to a Dwarf
-- alone (the race its `known` reads)
local prayer = spec:HealthOption("desperate_prayer")
prayer.hidden = function()
    return state.race.dwarf ~= true
end
spec:RegisterSetting("desperate_prayer_health", 40, prayer)
-- (X4) Stoneform's threshold: every pack's low-health line (translator rule 13, Protection Warrior's 50%), every spec,
-- shown to a Dwarf alone (L1839 (b))
local stoneform = spec:HealthOption("stoneform")
stoneform.hidden = prayer.hidden
spec:RegisterSetting("stoneform_health", 50, stoneform)

-- The priorities, written by `make packs` (tools/make_pack.lua) from APLs/packs.lua and APLs/*.simc; edit those and
-- run it, never this block (tests/Forever/priest_spec.lua checks it matches). Each pack's .simc is generated from its
-- wowsims recipe (`make wowsims-packs`, tools/wowsims/specs/priest_*.lua).
spec:RegisterPack(
    "Shadow (wowsims.com)",
    20261225003,
    [[Hekili:vNvBpkUnq4Fl7x4c92cby37LvxoPw1w17u7PtL9ZjysCaxYBY2zPiTIF7DSdK444ecSCNA)YUGTNNz84zgp(b3jUp6opaXXUFzQ903mz607TTN5oNVld7opd5VbTc(qckg(781OG0T7xyTnDlJeZg5NgpuSQDrPOabslZjr8pL4U0iOSmSV78V(xF6xN)4dmjyUZxtccWfsGz(TOKh2VGVgVFXHXghMsXpHP7xeGdr5r89l(PV(h7xadVFrja5KXcnYgNrjygFCqgB8H1ZgbWen8wawkkHfb2Aa85uHAiS9lqbbPjVc(Wg8o2O9l(feh9Gb1B9NF6raK1CEg7HXJxr4RZxkS4XAlDiGjyLHVFg6U3B)MzZE7KrGNJMgsIaplYNtstyJYOyq4LiUtH7bKo(wsOZnlZddhvn2O8S9FUHqV2z8AmkigX4ykZZFnIUcFBod7Lgg6TYpWzIzPkaEvoIgORn5GG6guixTr3KKUnXmIXKKaVLrGLuoVtw6wm1BBknWJTMGJK6cm4i(6cOgC4lz(8p4WWCojzfaRUyEflReyqDqOtgMcNIEzu0omTFiRlLbGz80e8XtHtJy5YnavXiYvu)mPFqRiElGdlZllvmYLIFfcguHati9bNWipH9iCCm7s0Jbym53H0IeFSasUikMpYhILaaQTOENJal2hff5v8vVicJFROMMJFAAeS(ewtClc5YqKKBdt9ZzotLAjaRONQ1OPTa8tP5uP)mcTkhBcc91ObrdRWFNFe2RWDWa3Dm6F8Qp29QQPndLIJH)X(GJTQ2mKWQzdbyu9ZONqXzekX3dhVKIkoSQDmRVGbh356tOTZjjjqYOCROfHvS9KrAWakBLr3nW6gRsTRGGhd8oW(GgWkRHvoYHa1dJRivXedF26MwK55JroQZqHQV7goOsiDFFHOThcPiBJOJAYAi2rr2QdtDJvzMdoVpQ4iBX0LN8n22nwq3a24mVapRB6mK552JygoCy9k1hpgerhx)qHbwwTn3a4MVNgnrDcLiNMq1HDxDRhfQrsvT4l7015UHnsZdJq7KfI()JxsXUtGMBO5zCpyhegLMsTM9JZ(bOzhaHiVd77XQ(kHCY7pET9i7jdDMvZ)hd3bj9gnerR)MY7kCW5u8guZB)oU3lM)W22QELQlU6q5j67oDvIYtbZZpOTQik645tarzqxxGmunjTYbcUDCuEcMb3eVAnVdhPYQ(w5oNy)DWFck5BSdnar34Xq(usiP4UyRyucAuu6hCMABBpq(nOxmpXiZSBbgXrHHE7A5qCNyjEWtZ8wIH8R(itm6VtPEcJP1MvTSQzRtVxwVb6weNGJHNY5m5GZSAOp6mT(g8E72Cufga05FuKSuzxTnFJ1XUpHR25qwTN4HXoVchHJXjCu0RArjlHhGHPBaS7JpjahNMaxUrZ1FBW(p7ohE(ider7X0IEyzI3Cxce8LViFppobTmch4(ZUZvatm5HhAclrwHceMch2uc8PRsTRtNT1JIxV8SnO61vlBZLdo((6vvkxz03(YlNDApCFQN9YDXIcAxvF8mnF8rFA96A18QDxFta6D98GRSQNqO77Pq6v)eY(MEkBJQG12y9O(xVkakSO3EwwKPYIQMwpkiku676PsRktkK699uk1YLUc3(8d06zQc4rHAqJK62600w0gluMkpuzN15x680ylSt1vUsj9tNNM0zT6CYCuOL68uAt(SoNCV6SvD(AMOZ015K8AGcRZZcANdmtzSLNUfCIPQQ6CJzkZRu4sEXQLo3KZmtjIhbrNdTIUq8k(1bQ6dbqyITgek6SD6p0n3QjDNlFAOixtGUEsEt0nqqIAIz9j1qVT85Mgvn63KXiniLtetxbVILEA(5KgtB56vV1xUm98vt2SKMg5Q1tZoUADAwuT3lMApPg1ZTQW97drEDWK3lHkVxexExizExr28U605Ds(86MqVYmLjTx9v5Wvgz1A5YYdZA9wD1dToxkV6KZl5oQ1A4g3rxeLHNIZqPD021aLmKvVZW)77zNQFRKkzIqS3LXMOjhJqzT1jQKXXAUUgWlT5IwBl)vv7Q52Z629((A21n(TK7S3tPAK)WWTzdN83s2uJNgVVt6zq581Pqt1)oEdjISFH1VD43AxoT7)(d]]
)

-- (1.0.0 settings) each priority's stable id: the store keeps its setting values under it, so a renamed pack keeps
-- them. Hand-written, never changed.
spec:RegisterPackIDs({
    ["Shadow (wowsims.com)"] = "priest-shadow-wowsims",
})

-- The Smite pack, dropped with Discipline's priority (upstream deleted its build): a saved choice of it falls back to
-- the spec's default (none: Discipline is unsupported).
spec:RetirePacks({ "Smite (wowsims.com)" })

-- Spirit Tap (15270, 5 ranks: 20-100% chance; wowsims talents_shadow.go applySpiritTap): its buff after a kill that
-- yields XP. The belief opens it at our kill (the "kill" reaction: the client's grey line, UnitIsTrivial)
-- at 5/5 only, where the chance is 100%; the lower ranks' rolls stay unassumed (dim). shortcut: wowsims and the tooltip
-- also grant it when an enemy afflicted by our Vampiric Embrace dies (any killer; the pin: always, at any rank), which
-- needs a death of a unit holding our debuff: not modelled, upgrade with a "death" reaction outcome if a VE build
-- matters. Under the Map restriction no kill is seen (the GUIDs are secret): nothing opens.
spec:RegisterReaction("spirit_tap", {
    who = "target",
    outcome = "kill",
    now = function()
        if talent.spirit_tap.rank >= 5 then
            applyBuff("spirit_tap")
        end
    end,
})
