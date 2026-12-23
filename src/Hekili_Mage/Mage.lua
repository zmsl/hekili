-- Hekili_Mage/Mage.lua
-- The Forever Mage (Arcane, Fire and Frost, one spec a talent tree: Hekili:NewClass): the Mage kit with
-- Forever's spell data (ranks, costs, cooldowns, cast times and durations from the Forever DB2 at build 1.60.1.70338,
-- wowdb), mana under the five-second rule (`fsr`), the casts and the two channels (Arcane Missiles and Evocation:
-- `channeled`, `tick_time`), Arcane Blast's charges (each +175% to its own cost, a fraction of base mana), Missile
-- Barrage (Arcane Missiles free, in half the time), Heating Up's cheaper Pyroblast casts, Fingers of Frost's charges
-- spent by each damage cast, Frost Channeling's cheaper Frost casts, Fire Vulnerability's stacks from Scorch,
-- Evocation's mana, Presence of Mind, Arcane Power's +30% cost, Clearcasting as a charged cost modifier, Counterspell,
-- and the school lockouts (each spell refuses while an interrupt has its school locked out: Hekili_Shared's
-- locked_out_<school>), and the Frost kit (Winter's Chill, Cone of Cold, Ice Lance, Ice Barrier, Cold Snap, Blizzard,
-- Frost Nova, Ice Block). The priorities are the wowsims.com packs (Arcane, Arcane Fire, Fire, Frostfire as Fire's
-- second by its talents' points, and Frost; the abilities and auras below are what wowsims/forever's arcane.apl.json,
-- arcaneFireFill.apl.json, deepFire.apl.json, ffb.apl.json and frost.apl.json cast or read, and the Frost spells a
-- Frost player presses).
-- Research: docs/research/2026-10-15-forever-mage/research.md.
-- From wowsims/forever's spell data, absent from the Forever DB2 at 70338 (ruling P6; in-game checks): Arcane Wrath
-- (1326079-1326082: ranks, levels, costs, 3.5 s cast, 6 s cooldown and its class mask), the talents' per-rank values
-- where the DB2 holds only the top rank's row (Improved Fireball, Improved Frostbolt, Wake of Fire, Improved Scorch).
-- The DB2 and wowsims's data disagree on Arcane Blast (DB2 2.5 s cast and 8 s charges; wowsims 1.5 s and 15 s from the
-- first charge, never refreshed). Ruling M9 (wowsims packs Task 12): wowsims's, which its exported log casts (1.5 s
-- unhasted; each charge run 15 s from the first) and whose data is the newer build (1.60.1.70450, hotfix 112887, against
-- the DB2's 70338); the in-game cast bar is the check.
-- Unmodelled: the procs' rolls (Missile Barrage, Heating Up, Clearcasting, Fingers of Frost: crits and procs are
-- unseen; the player aura walk reads them where plain), Combustion's crits, the DoTs and chills on the target (no
-- priority reads them), Master of Elements' refunds where no crit is seen (a seen crit refunds: `onCrit`), pushback.
-- Credits: Hekili (registration API and pack format). wowsims/forever (MIT, ui/specs/mage/dps/apls/*.apl.json and
-- sim/mage/) is the reference for the abilities and the charge, proc, Evocation and gem rules; no code is copied.

local Facade = Hekili.Client
local UnitClassBase = Facade.UnitClassBase
local L = Hekili:GetLocale("Hekili_Mage")

if UnitClassBase("player") ~= "MAGE" then
    return
end

local state = Hekili.State

-- The class kit and one spec a talent tree (ids the core's: Arcane 100081, Fire 100082, Frost 100083; the client's one
-- pseudo-spec, assumed 1485, only keys the legacy profile the core migrates). Icons: the DB2 talent tabs'. Each package is the spec's wowsims.com pack.
local spec = Hekili:NewClass("MAGE", {
    specs = {
        {
            key = "arcane",
            name = L["Arcane"],
            tree = 1,
            icon = 135932,
            role = "attack",
            ranged = true,
            package = "Arcane (wowsims.com)",
            settingsPage = true,
        },
        {
            key = "fire",
            name = L["Fire"],
            tree = 2,
            icon = 135810,
            role = "attack",
            ranged = true,
            package = "Fire (wowsims.com)",
            settingsPage = true,
        },
        {
            key = "frost",
            name = L["Frost"],
            tree = 3,
            icon = 135846,
            role = "attack",
            ranged = true,
            package = "Frost (wowsims.com)",
            settingsPage = true,
        },
    },
})
if not spec then
    return
end

-- Rank IDs, lowest first (the DB2's; Arcane Wrath wowsims's), each rank's mana cost, cast or channel time.
local ARCANE_BLAST = { 400574, 1239696, 1239697, 1239699, 1239700 } -- 15% of base mana a rank (PowerCostPct)
local ARCANE_MISSILES = { 5143, 5144, 5145, 8416, 8417, 10211, 10212, 25345 }
local ARCANE_MISSILES_COST = { 85, 140, 235, 320, 410, 500, 595, 655 }
local ARCANE_MISSILES_TIME = { 3, 4, 5, 5, 5, 5, 5, 5 }
local ARCANE_WRATH = { 1326079, 1326080, 1326081, 1326082 } -- Forever-only, wowsims's (levels 25, 36, 48, 60)
local ARCANE_WRATH_COST = { 140, 220, 305, 395 }
local FROSTBOLT = { 116, 205, 837, 7322, 8406, 8407, 8408, 10179, 10180, 10181, 25304 }
local FROSTBOLT_COST = { 25, 35, 50, 65, 100, 130, 160, 195, 225, 260, 290 }
local FROSTBOLT_CAST = { 1.5, 1.8, 2.2, 2.6, 3, 3, 3, 3, 3, 3, 3 }
local FIREBALL = { 133, 143, 145, 3140, 8400, 8401, 8402, 10148, 10149, 10150, 10151, 25306 }
local FIREBALL_COST = { 30, 45, 65, 95, 140, 185, 220, 260, 305, 350, 395, 410 }
local FIREBALL_CAST = { 1.5, 2, 2.5, 3, 3.5, 3.5, 3.5, 3.5, 3.5, 3.5, 3.5, 3.5 }
local SCORCH = { 2948, 8444, 8445, 8446, 10205, 10206, 10207 }
local SCORCH_COST = { 50, 65, 80, 100, 115, 135, 150 }
local PYROBLAST = { 11366, 12505, 12522, 12523, 12524, 12525, 12526, 18809 }
local PYROBLAST_COST = { 125, 150, 195, 240, 285, 335, 385, 440 }
-- The trainer's family (8 s, on the GCD); the DB2's level-0 rune family (400616, 400618-400623: 15 s, off it) is no
-- Forever spell a Mage learns (research §0) and is not registered.
local FIRE_BLAST = { 2136, 2137, 2138, 8412, 8413, 10197, 10199 }
local FIRE_BLAST_COST = { 40, 75, 115, 165, 220, 280, 340 }
local FROSTFIRE_BOLT = { 401502, 1237312, 1237313 }
local FROSTFIRE_BOLT_COST = { 205, 285, 370 }
-- Frost's (the DB2's ranks and costs; Ice Lance's and Ice Barrier's ladders as wowsims's spell data lists them).
local CONE_OF_COLD = { 120, 8492, 10159, 10160, 10161 }
local CONE_OF_COLD_COST = { 210, 290, 380, 465, 555 }
local ICE_LANCE = { 1312002, 400640, 1240044, 1240045, 1240046, 1240047 }
local ICE_LANCE_COST = { 45, 55, 70, 105, 120, 160 }
local ICE_BARRIER = { 11426, 13031, 13032, 13033 }
local ICE_BARRIER_COST = { 305, 360, 420, 480 }
local BLIZZARD = { 10, 6141, 8427, 10185, 10186, 10187 }
local BLIZZARD_COST = { 320, 520, 720, 935, 1160, 1400 }
local FROST_NOVA = { 122, 865, 6131, 10230 }
local FROST_NOVA_COST = { 55, 85, 115, 145 }
local ICE_BLOCK = { 11958 }
local ICE_BLOCK_COST = { 15 }

-- The talents' per-rank values (wowsims's data; the DB2 carries the top rank's on rank 1): Improved Fireball and
-- Improved Frostbolt -0.1 s cast a rank; Wake of Fire (11078, wowsims's Improved Fire Blast) -1 / -2 s Fire Blast
-- cooldown (the DB2's third rank, if Forever has one, as the second); Improved Scorch's Fire Vulnerability chance
-- 33 / 67 / 100%.
local WAKE_OF_FIRE = { 1, 2 }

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

-- The value of the highest known rank (the first rank's before any is known).
local function byRank(values, ids)
    return function()
        return values[knownRank(ids)] or values[1]
    end
end

-- The same, less Frost Channeling's -5% a rank (DB2 11160 effect 0, aura 108 misc 14 -15% at the top rank; its mask
-- names Frostbolt, Frostfire Bolt, Cone of Cold, Ice Lance, Ice Barrier, Blizzard, Frost Nova and Ice Block (bit 19);
-- wowsims's FFB log: 314.5 = 370 x 0.85 at 3/3, its Frost log: Cone of Cold 527.25, Ice Barrier 456).
local function frostChanneled(values, ids)
    return function()
        return (values[knownRank(ids)] or values[1]) * (1 - 0.05 * talent.frost_channeling.rank)
    end
end

-- Master of Elements (29074, 3 ranks; wowsims talents_fire.go registerMasterOfElements): a Fire or Frost cast's crit
-- refunds 10% a rank of its base cost (the rank's cost before Frost Channeling). Crits are seen only through the cast's
-- own (`onCrit`, Families/Now.lua), so the belief is a lower bound where none is seen: no expected value is added
-- (a read of the crit chance would be, if it proves plain in combat: needs in-game check). A closure per ability.
local function mastered(costs, ids)
    return function()
        local r = talent.master_of_elements.rank
        if r > 0 then
            gain(0.1 * r * (costs[knownRank(ids)] or costs[1]), "mana")
        end
    end
end

-- Each spell refuses while an interrupt has its school locked out (Hekili_Shared's locked_out_<school>, C10). A new
-- closure per ability: each field function runs in the environment the engine gives it (in the belief's `now` context
-- the names are absent: never locked).
local function unlocked(school)
    if school == "arcane" then
        return function()
            return not locked_out_arcane, "arcane locked out"
        end
    elseif school == "fire" then
        return function()
            return not locked_out_fire, "fire locked out"
        end
    elseif school == "frost" then
        return function()
            return not locked_out_frost, "frost locked out"
        end
    end
    return function() -- frostfire: either school's lockout
        return not (locked_out_fire or locked_out_frost), "fire or frost locked out"
    end
end

-- Magister's Regalia 5-piece and Sorcerer's Regalia reissue 4-piece (sets 181 / 1671, the bonus spell 450527; wowsims
-- 4348258107 sim/common/forever/items_sets.go suddenInsightMana): a cast's completion rolls 5% to restore 450554's 200
-- mana. In the sim 450527's proc flags (0x14000, the cast hint) make the mask SpellDamage|SpellHealing, so only damage
-- casts roll there, each Arcane Missiles missile its own cast (arcane_missiles below). The kit rolls in the `now` of
-- every cast with a mana cost (32), so also on the ones the sim's mask skips or the sim lacks (Counterspell, Ice
-- Barrier, Ice Block, the armors and wards, Mana Shield, Blink, Polymorph, Arcane Intellect, Dampen / Amplify Magic,
-- Frost Blast): wider than the sim on purpose, and fail-safe for the range (only the top lifts; 450527's helpful bit
-- 0x4000 says the game may roll there too), at the price of the regen pin windows that hold such a cast (Resources.lua
-- mayT). A cast with no mana cost (Evocation, the cooldowns, Cold Snap) never rolls. A chance (owner L1397, ledger
-- L2251): the belief's `now` only may gain it, on the top (`mayGain`, L1852 (a)); the sim's `handler` has no such verb
-- and books nothing.
local SUDDEN_INSIGHT_MANA = 200
local function insight(set_bonus, mayGain, rolls)
    if mayGain and (set_bonus.magisters_regalia_5pc > 0 or set_bonus.sorcerers_regalia_4pc > 0) then
        mayGain(SUDDEN_INSIGHT_MANA * (rolls or 1), "mana")
    end
end
-- A cast with no effect of its own to book (the belief's `now`): only the roll.
local function rolling()
    return function()
        insight(set_bonus, mayGain)
    end
end

-- A hard cast's `now` or `handler`: spends Presence of Mind (DB2 12043 aura 108 misc 10 -100% cast time on every cast
-- below, by the class mask; wowsims presence_of_mind.go: the first cast of its scope with a cast time takes it). Each
-- cast time reads it: 0 while it is up.
-- With `spends` (a `handler`'s): a Fingers of Frost charge spent too (below; Fire Blast's `now` spends it too, the other
-- casts leave the belief's charges to the aura walk).
local function casts(spends, rolls)
    return function()
        removeBuff("presence_of_mind")
        if spends and buff.fingers_of_frost.up then
            removeStack("fingers_of_frost")
        end
        if rolls then
            insight(set_bonus, mayGain)
        end
    end
end

-- Winter's Chill (11180, 5 ranks; wowsims talents_frost.go registerWinterChill): a landed Frostbolt adds a stack of the
-- target's Winter's Chill (12579: 5 at most, 15 s; Cone of Cold spends them). A Frostbolt's `now` or `handler`: the
-- same as `casts`, and the stack.
-- shortcut: the roll (20% a rank) is unseen, so ranks 1-4 add a stack on every Frostbolt as rank 5 (100%) does;
-- upgrade if a pack reads the stack below 5/5.
local function chilled(spends, rolls)
    return function()
        removeBuff("presence_of_mind")
        if spends and buff.fingers_of_frost.up then
            removeStack("fingers_of_frost")
        end
        if talent.winters_chill_talent.rank > 0 then
            applyDebuff("target", "winters_chill", nil, min(5, debuff.winters_chill.stack + 1))
        end
        if rolls then
            insight(set_bonus, mayGain)
        end
    end
end

-- Arcane Meditation (18462): 17/33/50% of the spirit regen while casting by rank (wowsims's curve, e5a9cd2a2d).
local ARCANE_MEDITATION = { 0.17, 0.33, 0.5 }
-- Mage Armor's spirit regen while casting: 50% on every rank (the pin's and the DB2's aura 134 on 6117, 22782, 22783;
-- the Arcane log's casting rate equals its outside one at Arcane Meditation 3/3). Ice and Frost Armor: none.
local MAGE_ARMOR_SHARE = 0.5

-- The five-second rule (C3): spirit and mp5 regen per second, the declared starting point the out-of-combat read and
-- the in-combat calibration replace, as wowsims's logs measure them at 60 (the P1 gear, 29.13 a second outside the
-- rule in every build): Arcane all of it while casting (Arcane Meditation 3/3's 50% + Mage Armor 50%: share 1), so
-- spirit 0 and mp5 29.13; Fire and Frostfire half (Mage Armor's 50%: share 0.5), 14.57 / 14.56 (the logs' Tag 2 /
-- Tag 1); the seeds the spec's build (gear and its talents; the out-of-combat read replaces them).
-- Forever's Spirit regen is `6.25 + Spirit/8` a second for every class (wowsims mana.go:75-76). UNMEASURED in game.
-- The static share (L961/L963): the armor believed up (Mage Armor's 50%) + Arcane Meditation's rank. The out-of-combat
-- regen pair is the game's own (casting M + cS, the rest (1 - c)S), so the share only unmixes S for Evocation's x 16
-- and moves the parts when our own armor cast changes it mid-fight (Resources.lua I.ShareRead); no regen entry, so the
-- calibration is undisturbed. It is the regen instance of the stored-parts rule (L971): the armor's part is c's 0.5 of
-- S, removed or added exactly at our swap. Read at the build, at each combat start and after each of our casts.
-- shortcut: an armor lost mid-fight without our cast (a dispel) keeps its share until our next cast or pull.
-- Evocation (12051, 8 s): spirit regen +1500% (aura 110) and all of it while casting (aura 134): the learned spirit
-- regen x 16 in and out of the rule (wowsims evocation.go:11-27; its logs 466 a second).
-- `spiritRegen` (L2382): at share 1 both regen reads hold the gear mp5 and the spirit regen together, so Evocation's x 16
-- needs S apart: 6.25 + Spirit/8 from the belief's out-of-combat Spirit (the Druid's Serenity Field reads it the same
-- way); nil before that read (then all of the learned rate counts as S, as before). Only a share of 1 reads it.
-- state.spec: the functions run in the state's environment (the file's `spec` is the class).
spec:RegisterResource(
    Enum.PowerType.Mana,
    {
        evocation = { aura = "evocation", spirit = 16, share = 1 },
    },
    nil,
    {
        fsr = {
            spirit = function()
                return state.spec.arcane and 0 or 14.57
            end,
            mp5 = function()
                return state.spec.arcane and 29.13 or 14.56
            end,
            share = function()
                return (buff.mage_armor.up and MAGE_ARMOR_SHARE or 0)
                    + (ARCANE_MEDITATION[talent.arcane_meditation.rank] or 0)
            end,
            spiritRegen = function()
                local _, s = stat("UnitStat", 5)
                return s > 0 and 6.25 + s / 8 or nil
            end,
        },
        base = 1213, -- a fraction cost is of base mana (wowsims's ExtraClassBaseStats, level 60; Spec.lua)
        rest = "max", -- mana rests full out of combat
    }
)

-- The cost modifiers, each on the class mask's registered rank-1 IDs (DB2 SpellEffect masks against SpellClassSet 3;
-- Arcane Wrath's mask is wowsims's): Clearcasting (12536: -100%, a charge), Missile Barrage (400589: Arcane Missiles
-- -100%, a charge), Arcane Power (12042: +30%; Arcane Wrath inside its mask: wowsims's data, word 1 0x9000 covering its
-- 0x8000, and its log's 513.5 = 395 x 1.3 while Arcane Power is up).
-- Arcane Missiles (5143) keeps Clearcasting when Missile Barrage pays for the cast (wowsims ef6fb99ee1): its own
-- registration with `unless`; every other spell in the mask still spends it while Barrage is up.
spec:RegisterCostMod({
    aura = "clearcasting",
    pct = -1,
    charges = 1,
    -- Cone of Cold, Ice Lance, Blizzard and Frost Nova too (the mask's bits 9, 17, 7, 6; Ice Barrier and Ice Block not):
    -- wowsims's Frost log casts Cone of Cold for 0 under it (72.00)
    spells = { 400574, 2136, 133, 116, 401502, 11366, 2948, 1326079, 120, 1312002, 10, 122, 1449, 2120, 11113, 1326053 },
})
spec:RegisterCostMod({ aura = "clearcasting", pct = -1, charges = 1, spells = { 5143 }, unless = "missile_barrage" })
spec:RegisterCostMod({ aura = "missile_barrage", pct = -1, charges = 1, spells = { 5143 } })
-- Arcane Charges (400573): +100% of Arcane Blast's cost a stack, on the whole price (wowsims arcane_charge.go parses it
-- per stack, then multiplies it with the others; L1793 item 1).
spec:RegisterCostMod({ aura = "arcane_blast", pct = 1.0, perStack = true, spells = { 400574 } })
spec:RegisterCostMod({
    aura = "arcane_power",
    pct = 0.3,
    spells = { 400574, 5143, 2136, 133, 116, 401502, 11366, 2948, 1326079, 1449, 2120, 11113, 1326053 },
})

spec:RegisterAuras({
    -- Arcane Blast's charges: +100% to its own cost a stack, 4 at most, 18 s from the first (hotfix 113554, wowsims
    -- 5508974417; the DB2 70707 base file: +175%, 15 s). Nothing else spends them (wowsims arcane_charge.go).
    arcane_blast = { id = 400573, duration = 18, max_stack = 4 },
    -- The procs (unseen; the player aura walk reads them where plain): the next Arcane Missiles free in half the time;
    -- Pyroblast's cast -25% a stack; the next 2 spells as if the target were Frozen; the next spell free.
    missile_barrage = { id = 400589, duration = 15, max_stack = 1, reapplies = true },
    heating_up = { id = 400625, duration = 20, max_stack = 3, reapplies = true },
    -- 400670: the id the client's Cooldown Manager links for the talent's item (audit A1; the pin registers 400669 only)
    fingers_of_frost = { id = 400669, copy = { 400670 }, duration = 15, max_stack = 2, reapplies = true },
    clearcasting = { id = 12536, duration = 15, max_stack = 1, reapplies = true },
    arcane_power = { id = 12042, duration = 15, max_stack = 1 },
    presence_of_mind = { id = 12043, duration = 3600, max_stack = 1 }, -- until the next cast (DB2 -1)
    -- until 3 crits (DB2 -1; unseen): the Cooldown Manager's item links 28682 (the crit counter, 10 stacks, applied and
    -- removed with 11129: wowsims combustion.go), so its loss ends the belief's aura where the 3 crits are unseen
    combustion = { id = 11129, copy = { 28682 }, duration = 3600, max_stack = 1 },
    evocation = { id = 12051, duration = 8, tick_time = 1, max_stack = 1 },
    -- The armors (audit B2; the pin's rank lists, one up at a time): only Mage Armor's 50% regen while casting matters
    -- to the mana model; a rank's aura carries its spell's id.
    mage_armor = { id = 6117, copy = { 22782, 22783 }, duration = 1800, max_stack = 1 },
    ice_armor = { id = 7302, copy = { 7320, 10219, 10220 }, duration = 1800, max_stack = 1 },
    frost_armor = { id = 168, copy = { 7300, 7301 }, duration = 1800, max_stack = 1 },
    -- The target's (unreadable in combat), modelled from our Scorches: Improved Scorch's 3% more Fire damage from us a
    -- stack, 5 at most, 30 s (wowsims: each Mage's own).
    fire_vulnerability = { id = 22959, duration = 30, max_stack = 5 },
    -- The DoTs our Fireball and Pyroblast leave on the target (wowsims pin spelldata: Fireball 2 s ticks over 4 s at
    -- rank 1, 6 s at ranks 2-3, 8 s after; Pyroblast 3 s over 12 s): the belief composes their tick schedules, so a
    -- tick's crit is never read as a cast's own (ledger L1415 as reworded L1418).
    fireball = {
        id = 133,
        copy = rest(FIREBALL),
        duration = function()
            local r = knownRank(FIREBALL)
            return r > 3 and 8 or r > 1 and 6 or 4
        end,
        tick_time = 2,
        dot = "debuff",
        max_stack = 1,
    },
    pyroblast = { id = 11366, copy = rest(PYROBLAST), duration = 12, tick_time = 3, dot = "debuff", max_stack = 1 },
})

-- Fingers of Frost (wowsims talents_frost.go registerFingersOfFrost): every damage spell cast, a channel aside, spends a
-- charge (the cast that granted them none: the grant, a Chill's 15% roll on its hit, is unseen, so the sim spends on
-- every cast). Each `handler` below with `spends` set.
-- shortcut: Arcane Missiles spends one a landed missile; its channel spends none here, and no build that casts it takes
-- Fingers of Frost; upgrade if a pack does.

-- An instant's `handler` (Fire Blast): only the charge.
local function fingered(rolls)
    return function()
        if buff.fingers_of_frost.up then
            removeStack("fingers_of_frost")
        end
        if rolls then
            insight(set_bonus, mayGain)
        end
    end
end

-- A Scorch's `now` or `handler`: Fire Vulnerability's stack (wowsims scorch.go: on a landed Scorch, at Improved
-- Scorch's chance), and Presence of Mind spent.
-- shortcut: the roll is unseen, so ranks 1-2 (33% / 67%) add a stack on every Scorch as rank 3 (100%) does; upgrade
-- if a pack reads the stack below 3/3.
local function scorched(spends, rolls)
    return function()
        removeBuff("presence_of_mind")
        if spends and buff.fingers_of_frost.up then
            removeStack("fingers_of_frost")
        end
        if talent.improved_scorch.rank > 0 then
            applyDebuff("target", "fire_vulnerability", nil, min(5, debuff.fire_vulnerability.stack + 1))
        end
        if rolls then
            insight(set_bonus, mayGain)
        end
    end
end

-- A Pyroblast's: every Heating Up stack spent unless Presence of Mind made it instant (wowsims talents_fire.go).
local function pyroblasted(spends, rolls)
    return function()
        if spends and buff.fingers_of_frost.up then
            removeStack("fingers_of_frost")
        end
        if not buff.presence_of_mind.up then
            removeBuff("heating_up")
        end
        removeBuff("presence_of_mind")
        if rolls then
            insight(set_bonus, mayGain)
        end
    end
end

-- An Arcane Blast's: a charge (the run keeps the first charge's end: wowsims arcane_charge.go), and Presence of Mind
-- spent.
local function charged(spends, rolls)
    return function()
        removeBuff("presence_of_mind")
        if spends and buff.fingers_of_frost.up then
            removeStack("fingers_of_frost")
        end
        addStack("arcane_blast", buff.arcane_blast.up and buff.arcane_blast.remains or nil)
        if rolls then
            insight(set_bonus, mayGain)
        end
    end
end

-- Presence of Mind and Combustion share category 1151's 180 s (DB2 SpellCategories): each sets the other's.
-- shortcut: both are "disabled while active" (their cooldown starts when the effect ends); here it starts at the cast,
-- the client's cooldown read corrects it.
local function shares(other, aura)
    return function()
        setCooldown(other, 180)
        applyBuff(aura)
    end
end

spec:RegisterAbilities({
    -- 15% of base mana, +100% a charge (0.15, 0.3, 0.45, 0.6, 0.75 of base at 0-4 charges; hotfix 113554):
    -- `spendBase` prices each a fraction of base (Spec.lua).
    arcane_blast = {
        id = 400574,
        copy = rest(ARCANE_BLAST),
        cast = function()
            return buff.presence_of_mind.up and 0 or 1.5 * haste -- ruling M9 (the DB2: 2.5)
        end,
        cooldown = 0,
        gcd = "spell",

        spend = function()
            return 0.15 -- each Arcane Charge's +100% is the cost modifier below, on the rounded whole
        end,
        spendType = "mana",
        spendBase = true,

        startsCombat = true,
        known = knows(ARCANE_BLAST),
        usable = unlocked("arcane"),

        now = charged(nil, true),
        handler = charged(true),
    },

    -- A channel: a missile a second (3, 4, then 5 s); under Missile Barrage 2.5 s with a missile every 0.5 s, free (its
    -- cost modifier takes the charge).
    arcane_missiles = {
        id = 5143,
        copy = rest(ARCANE_MISSILES),
        cast = function()
            local t = ARCANE_MISSILES_TIME[knownRank(ARCANE_MISSILES)] or 3
            return (buff.missile_barrage.up and t / 2 or t) * haste
        end,
        channeled = true,
        tick_time = function()
            return (buff.missile_barrage.up and 0.5 or 1) * haste
        end,
        cooldown = 0,
        gcd = "spell",

        spend = byRank(ARCANE_MISSILES_COST, ARCANE_MISSILES),
        spendType = "mana",

        startsCombat = true,
        known = knows(ARCANE_MISSILES),
        usable = unlocked("arcane"),
        -- Sudden Insight: the channel's own cast and each missile roll (wowsims arcane_missiles.go: a missile is its own
        -- damage-mask tickSpell.Cast), one missile a tick (ARCANE_MISSILES_TIME's seconds; Missile Barrage halves both
        -- the time and the tick), so the top takes every roll at the cast (the rank unread: the most, 5); the kit has
        -- no per-tick hook, so a fact inside the channel cuts that lift, and `now_finish` declares the last missile
        -- (fired at the channel's end) again. shortcut: a proc of an earlier missile after such a cut still leaves the
        -- top under for a while; upgrade with a per-tick `now` if a trace shows one.
        now = function()
            insight(set_bonus, mayGain, 1 + (ARCANE_MISSILES_TIME[knownRank(ARCANE_MISSILES)] or 5))
        end,
        now_finish = rolling(),
    },

    arcane_wrath = {
        id = 1326079,
        expects = "travel",
        velocity = 24, -- DB2 and wowsims Speed 24
        copy = rest(ARCANE_WRATH),
        cast = function()
            -- Accelerant (Improved Fireball's 11069 node; wowsims): 0.1 s off a rank
            return buff.presence_of_mind.up and 0 or (3.5 - 0.1 * talent.improved_fireball.rank) * haste
        end,
        cooldown = 6,
        gcd = "spell",

        spend = byRank(ARCANE_WRATH_COST, ARCANE_WRATH),
        spendType = "mana",

        startsCombat = true,
        known = knows(ARCANE_WRATH),
        usable = unlocked("arcane"),

        now = casts(nil, true),
        handler = casts(true),
    },

    frostbolt = {
        id = 116,
        expects = "travel",
        velocity = 28,
        school = "frost",
        copy = rest(FROSTBOLT),
        cast = function()
            local base = FROSTBOLT_CAST[knownRank(FROSTBOLT)] or FROSTBOLT_CAST[1]
            return buff.presence_of_mind.up and 0 or (base - 0.1 * talent.improved_frostbolt.rank) * haste
        end,
        cooldown = 0,
        gcd = "spell",

        spend = frostChanneled(FROSTBOLT_COST, FROSTBOLT),
        spendType = "mana",

        startsCombat = true,
        known = knows(FROSTBOLT),
        usable = unlocked("frost"),

        now = chilled(nil, true),
        handler = chilled(true),
        onCrit = mastered(FROSTBOLT_COST, FROSTBOLT),
    },

    fireball = {
        id = 133,
        expects = "travel",
        velocity = 24,
        school = "fire",
        copy = rest(FIREBALL),
        cast = function()
            local base = FIREBALL_CAST[knownRank(FIREBALL)] or FIREBALL_CAST[1]
            return buff.presence_of_mind.up and 0 or (base - 0.1 * talent.improved_fireball.rank) * haste
        end,
        cooldown = 0,
        gcd = "spell",

        spend = byRank(FIREBALL_COST, FIREBALL),
        spendType = "mana",

        startsCombat = true,
        known = knows(FIREBALL),
        usable = unlocked("fire"),

        now = casts(nil, true),
        handler = casts(true),
        onCrit = mastered(FIREBALL_COST, FIREBALL),
    },

    scorch = {
        id = 2948,
        copy = rest(SCORCH),
        cast = function()
            return buff.presence_of_mind.up and 0 or 1.5 * haste
        end,
        cooldown = 0,
        gcd = "spell",

        spend = byRank(SCORCH_COST, SCORCH),
        spendType = "mana",

        startsCombat = true,
        known = knows(SCORCH),
        usable = unlocked("fire"),

        now = scorched(nil, true),
        handler = scorched(true),
        onCrit = mastered(SCORCH_COST, SCORCH),
    },

    -- 6 s, -25% a Heating Up stack (DB2 400625 aura 108 misc 10): 1.5 s at three.
    pyroblast = {
        id = 11366,
        expects = "travel",
        velocity = 24,
        school = "fire",
        copy = rest(PYROBLAST),
        cast = function()
            return buff.presence_of_mind.up and 0 or 6 * (1 - 0.25 * buff.heating_up.stack) * haste
        end,
        cooldown = 0,
        gcd = "spell",

        spend = byRank(PYROBLAST_COST, PYROBLAST),
        spendType = "mana",

        startsCombat = true,
        known = knows(PYROBLAST),
        usable = unlocked("fire"),

        now = pyroblasted(nil, true),
        handler = pyroblasted(true),
        onCrit = mastered(PYROBLAST_COST, PYROBLAST),
    },

    fire_blast = {
        id = 2136,
        copy = rest(FIRE_BLAST),
        cast = 0,
        cooldown = function()
            local r = talent.wake_of_fire.rank
            return 8 - (r > 0 and (WAKE_OF_FIRE[r] or WAKE_OF_FIRE[#WAKE_OF_FIRE]) or 0)
        end,
        gcd = "spell",

        spend = byRank(FIRE_BLAST_COST, FIRE_BLAST),
        spendType = "mana",

        startsCombat = true,
        known = knows(FIRE_BLAST),
        usable = unlocked("fire"),

        now = fingered(true),
        handler = fingered(),
        onCrit = mastered(FIRE_BLAST_COST, FIRE_BLAST),
    },

    -- Frostfire: locked out by either school's lockout. Improved Fireball's -0.1 s a rank reaches it (DB2 11069's mask
    -- word 1 0x1000, Frostfire Bolt's; wowsims's FFB log: 2.5 s unhasted at 5/5).
    frostfire_bolt = {
        id = 401502,
        expects = "travel",
        velocity = 24, -- no school: DB2 mask 20 (fire and frost), U7 deferred
        copy = rest(FROSTFIRE_BOLT),
        cast = function()
            return buff.presence_of_mind.up and 0 or (3 - 0.1 * talent.improved_fireball.rank) * haste
        end,
        cooldown = 0,
        gcd = "spell",

        spend = frostChanneled(FROSTFIRE_BOLT_COST, FROSTFIRE_BOLT),
        spendType = "mana",

        startsCombat = true,
        known = knows(FROSTFIRE_BOLT),
        usable = unlocked("frostfire"),

        now = casts(nil, true),
        handler = casts(true),
        onCrit = mastered(FROSTFIRE_BOLT_COST, FROSTFIRE_BOLT),
    },

    -- A channel of 8 s; its mana is the mana resource's evocation regen entry (spirit x 16, all of it while casting)
    -- while its aura is up (a channel's `handler` never runs in Hekili's simulation: `start`).
    evocation = {
        id = 12051,
        cast = 8,
        channeled = true,
        tick_time = 1,
        cooldown = 480,
        gcd = "spell",

        startsCombat = false,
        known = knows({ 12051 }),
        usable = unlocked("arcane"),

        now = function()
            applyBuff("evocation")
        end,
        start = function()
            applyBuff("evocation")
        end,
    },

    -- Off the GCD (DB2 start recovery 0); 30 s category cooldown; locks the target's school out for 10 s.
    counterspell = {
        id = 2139,
        cast = 0,
        cooldown = function()
            return set_bonus.manaflare_regalia_3pc > 0 and 25 or 30
        end,
        gcd = "off",

        spend = 100,
        spendType = "mana",

        startsCombat = true,
        known = knows({ 2139 }),
        toggle = "interrupts",
        debuff = "casting",
        readyTime = state.timeToInterrupt,

        usable = unlocked("arcane"),

        handler = function()
            interrupt()
        end,
        now = rolling(),
    },

    arcane_power = {
        id = 12042,
        cast = 0,
        cooldown = function()
            return set_bonus.manaflare_regalia_5pc > 0 and 120 or 180
        end,
        gcd = "off",

        startsCombat = false,
        toggle = "cooldowns",
        known = knows({ 12042 }),

        now = function()
            applyBuff("arcane_power")
        end,
        handler = function()
            applyBuff("arcane_power")
        end,
    },

    presence_of_mind = {
        id = 12043,
        cast = 0,
        cooldown = 180,
        cooldownAfter = "presence_of_mind", -- cooldown on event (attribute 0x02000000): it starts when the aura ends
        gcd = "off",

        startsCombat = false,
        toggle = "cooldowns",
        known = knows({ 12043 }),

        usable = function()
            return not buff.presence_of_mind.up, "already up"
        end,

        now = shares("combustion", "presence_of_mind"),
        handler = shares("combustion", "presence_of_mind"),
    },

    combustion = {
        id = 11129,
        cast = 0,
        cooldown = 180,
        -- shortcut: no cast spends the aura here (its charges go on Fire crits, unmodelled), so the believed aura and
        -- the hold last until a read or the client's release takes it down; model the crit spend if a pack needs a recast
        cooldownAfter = "combustion", -- cooldown on event (attribute 0x02000000): it starts when the aura ends
        gcd = "off",

        startsCombat = false,
        toggle = "cooldowns",
        known = knows({ 11129 }),

        usable = function()
            return not buff.combustion.up, "already up"
        end,

        now = shares("presence_of_mind", "combustion"),
        handler = shares("presence_of_mind", "combustion"),
    },
})

-- Frost (wowsims/forever's frost.apl.json, the Frost (wowsims.com) pack): Cone of Cold on five Winter's Chill stacks,
-- Cold Snap to reset it, Ice Barrier kept for Frigid Power, Ice Lance on a Fingers of Frost charge, and the AoE list's
-- Blizzard. Values from the DB2 (costs, cooldowns, durations, the class masks: Frost Channeling's bit 19 names Cone of
-- Cold, Ice Lance, Ice Barrier and Blizzard) where wowsims's log agrees (Cone of Cold 527.25 = 555 x 0.95 and Ice
-- Barrier 456 = 480 x 0.95 under Frost Channeling 1/3). Blink (the list's pre-pull leap) is not in the pack: its line's
-- time reads Blink's aura duration, which the translator does not fold (the pack's `# Omitted:` line).
-- The worn pieces (db.json setId 181 / 1671): `insight` reads the piece counts, the equipment's fact; a set not read
-- counts 0, so no roll is declared.
spec:RegisterGear("magisters_regalia", 16682, 16683, 16684, 16685, 16686, 16687, 16688, 16689)
spec:RegisterGear("sorcerers_regalia", 226929, 226930, 226931, 226932, 226933, 226934, 226935, 226936)
-- Manaflare Regalia (tier 1, db.json setId 2098; wowsims sim/mage/items.go:139-177): the 3-piece 1301013 takes 5 s off
-- Counterspell's cooldown, the 5-piece 1301488 60 s off Arcane Power's (its Combustion charge and Fingers of Frost
-- chance are not modelled: Combustion's charges are not counted here, and a proc chance is never banked on).
spec:RegisterGear("manaflare_regalia", 273904, 273905, 273906, 273907, 280450, 280451, 280452, 280453, 280454, 280455)

spec:RegisterAuras({
    -- The target's (unreadable in combat), modelled from our Frostbolts: Winter's Chill, 5 at most, 15 s.
    winters_chill = { id = 12579, duration = 15, max_stack = 5 },
    -- Ice Barrier's shield (60 s or until it breaks: no damage taken is modelled) and its Frigid Power (1326891, the
    -- full 60 s however soon the shield breaks: wowsims ice_barrier.go), which the pack's Ice Barrier line reads.
    ice_barrier = { id = 11426, copy = { 13031, 13032, 13033 }, duration = 60, max_stack = 1 },
    frigid_power = { id = 1326891, duration = 60, max_stack = 1 },
    ice_block = { id = 11958, duration = 10, max_stack = 1 },
})

-- Ice Lance's or Cone of Cold's `now` or `handler`: a Fingers of Frost charge spent (a damage cast). Ice Lance on a
-- Frozen target (a charge up) adds a Winter's Chill stack first (wowsims rolls it at the cast's result, the charge still
-- up; the same shortcut as `chilled`), and sets Fire Blast's cooldown (category 19, 8 s: wowsims ice_lance.go).
-- shortcut: Fire Blast's cast does not set Ice Lance's (no pack casts both); upgrade if one does.
local function lanced(rolls)
    return function()
        if buff.fingers_of_frost.up then
            if talent.winters_chill_talent.rank > 0 then
                applyDebuff("target", "winters_chill", nil, min(5, debuff.winters_chill.stack + 1))
            end
            removeStack("fingers_of_frost")
        end
        setCooldown("fire_blast", 8)
        if rolls then
            insight(set_bonus, mayGain)
        end
    end
end
-- Cone of Cold spends every Winter's Chill stack on the target it lands on (wowsims consumeWintersChill).
local function coned(rolls)
    return function()
        if buff.fingers_of_frost.up then
            removeStack("fingers_of_frost")
        end
        removeDebuff("target", "winters_chill")
        if rolls then
            insight(set_bonus, mayGain)
        end
    end
end
-- Cold Snap: every Frost-only cooldown ends (wowsims cold_snap.go: Frost Nova, Cone of Cold, Ice Block and Ice Barrier).
-- `other` (the simulation's handler only): Ice Barrier's other key (L1808; the belief has one record, by ID).
local function snapped(other)
    return function()
        setCooldown("frost_nova", 0)
        setCooldown("cone_of_cold", 0)
        setCooldown("ice_block", 0)
        setCooldown("ice_barrier", 0)
        if other then
            setCooldown(other, 0)
        end
    end
end
-- `other` (the simulation's handler only): the key sharing the cooldown, Ice Barrier's other use (L1808).
local function barriered(other, rolls)
    return function()
        applyBuff("ice_barrier")
        applyBuff("frigid_power")
        if other then
            setCooldown(other, 30)
        end
        if rolls then
            insight(set_bonus, mayGain)
        end
    end
end
local function blocked(rolls)
    return function()
        applyBuff("ice_block")
        if rolls then
            insight(set_bonus, mayGain)
        end
    end
end

spec:RegisterAbilities({
    cone_of_cold = {
        id = 120,
        school = "frost",
        copy = rest(CONE_OF_COLD),
        cast = 0,
        cooldown = 10,
        gcd = "spell",

        spend = frostChanneled(CONE_OF_COLD_COST, CONE_OF_COLD),
        spendType = "mana",

        startsCombat = true,
        targetOnly = true, -- a cone: for no single enemy
        known = knows(CONE_OF_COLD),
        usable = unlocked("frost"),

        now = coned(true),
        handler = coned(),
        onCrit = mastered(CONE_OF_COLD_COST, CONE_OF_COLD),
    },

    -- 8 s on category 19, shared with Fire Blast (wowsims ice_lance.go; the DB2 holds the category on rank 1 only).
    ice_lance = {
        id = 1312002,
        expects = "travel",
        velocity = 38,
        school = "frost",
        copy = rest(ICE_LANCE),
        cast = 0,
        cooldown = 8,
        gcd = "spell",

        spend = frostChanneled(ICE_LANCE_COST, ICE_LANCE),
        spendType = "mana",

        startsCombat = true,
        known = knows(ICE_LANCE),
        usable = unlocked("frost"),

        now = lanced(true),
        handler = lanced(),
        onCrit = mastered(ICE_LANCE_COST, ICE_LANCE),
    },

    ice_barrier = {
        id = 11426,
        copy = rest(ICE_BARRIER),
        cast = 0,
        cooldown = 30,
        gcd = "spell",

        spend = frostChanneled(ICE_BARRIER_COST, ICE_BARRIER),
        spendType = "mana",

        startsCombat = false,
        known = knows(ICE_BARRIER),
        usable = unlocked("frost"),

        now = barriered(nil, true),
        handler = barriered("ice_barrier_defensive"),
    },

    -- Ice Barrier as a defensive (L1808): Frost's wowsims lines cast it for Frigid Power; this key, on the Defensives
    -- toggle, is its protective use (`variantOf`: the spell's IDs and the belief's record stay ice_barrier's). No
    -- shipped line casts it yet.
    ice_barrier_defensive = {
        id = 11426,
        variantOf = "ice_barrier",
        copy = rest(ICE_BARRIER), -- its ranks (a variant's copy maps no IDs: Spec/Abilities.lua)
        cast = 0,
        cooldown = 30,
        gcd = "spell",

        spend = frostChanneled(ICE_BARRIER_COST, ICE_BARRIER),
        spendType = "mana",

        startsCombat = false,
        known = knows(ICE_BARRIER),
        usable = unlocked("frost"),
        toggle = "defensives",

        now = barriered(nil, true),
        handler = barriered("ice_barrier"),
    },

    -- Off the GCD; 10 minutes (DB2 RecoveryTime; the pin's row: CooldownMs 600000, no GCD).
    cold_snap = {
        id = 12472,
        cast = 0,
        cooldown = 600,
        gcd = "off",

        startsCombat = false,
        toggle = "cooldowns",
        known = knows({ 12472 }),

        now = snapped(),
        handler = snapped("ice_barrier_defensive"),
    },

    -- A channel of 8 s, a tick a second (the AoE list's filler: three targets or more).
    blizzard = {
        id = 10,
        copy = rest(BLIZZARD),
        cast = 8,
        channeled = true,
        tick_time = 1,
        cooldown = 0,
        gcd = "spell",

        spend = frostChanneled(BLIZZARD_COST, BLIZZARD),
        spendType = "mana",

        startsCombat = true,
        targetOnly = true, -- a spot on the ground: for no single enemy
        known = knows(BLIZZARD),
        usable = unlocked("frost"),
        now = rolling(),
    },

    -- No pack line casts these two; a Frost player presses them (wowsims frost_nova.go, ice_block.go; the pin's rows:
    -- Frost Nova 25 s, less Improved Frost Nova's 2 s a rank; Ice Block 300 s, 15 mana, its 10 s self aura).
    frost_nova = {
        id = 122,
        school = "frost",
        copy = rest(FROST_NOVA),
        cast = 0,
        cooldown = function()
            return 25 - 2 * talent.improved_frost_nova.rank
        end,
        gcd = "spell",

        spend = frostChanneled(FROST_NOVA_COST, FROST_NOVA),
        spendType = "mana",

        startsCombat = true,
        targetOnly = true, -- around the player: for no single enemy
        known = knows(FROST_NOVA),
        usable = unlocked("frost"),
        onCrit = mastered(FROST_NOVA_COST, FROST_NOVA),
        now = rolling(),
    },

    ice_block = {
        id = 11958,
        cast = 0,
        cooldown = 300,
        gcd = "spell",

        spend = frostChanneled(ICE_BLOCK_COST, ICE_BLOCK),
        spendType = "mana",

        startsCombat = false,
        toggle = "defensives",
        known = knows(ICE_BLOCK),
        usable = unlocked("frost"),

        now = blocked(true),
        handler = blocked(),
    },
})

-- The rest of the kit (coverage lane: a manual press costs what it costs and starts its cooldown; no priority casts
-- these, wowsims's sim/mage/ casts none of the buffs): the AoE casts, Blink, the wards and Mana Shield, Frost Blast,
-- Polymorph and the buffs. Ranks, costs, cooldowns and durations from the pin's spell rows (spells_auto_gen.go).
-- Frost Channeling (bit 19) reaches Frost Ward and Frost Blast; Clearcasting and Arcane Power reach Arcane Explosion,
-- Flamestrike, Blast Wave and Frost Blast (the class masks, above). Improved Fire Ward / Frost Warding's reflect and the
-- absorbs' sizes are unmodelled (no damage is predicted).
-- The Cooldown Manager's items: every aura below carries the buff ID the client links (CooldownViewer.lua build).
spec:RegisterAuras({
    -- Blast Wave's slow on the target (6 s)
    blast_wave = { id = 11113, copy = { 13018, 13019, 13020, 13021 }, duration = 6, max_stack = 1 },
    -- the wards and Mana Shield on the player (30 s, 60 s; the pin's rows)
    fire_ward = { id = 543, copy = { 8457, 8458, 10223, 10225 }, duration = 30, max_stack = 1 },
    frost_ward = { id = 6143, copy = { 8461, 8462, 10177, 28609 }, duration = 30, max_stack = 1 },
    mana_shield = { id = 1463, copy = { 8494, 8495, 10191, 10192, 10193 }, duration = 60, max_stack = 1 },
    -- the buffs (1 h, 10 min); Arcane Brilliance's 23028 is the group's
    arcane_intellect = { id = 1459, copy = { 1460, 1461, 10156, 10157, 23028 }, duration = 3600, max_stack = 1 },
    dampen_magic = { id = 604, copy = { 8450, 8451, 10173, 10174 }, duration = 600, max_stack = 1 },
    amplify_magic = { id = 1008, copy = { 8455, 10169, 10170 }, duration = 600, max_stack = 1 },
    -- Frost Blast's slow (9 s; the Forever-only ranks 1326053-5, wowsims's older data)
    frost_blast = { id = 1326053, copy = { 1326054, 1326055 }, duration = 9, max_stack = 1 },
    -- Polymorph on the target (the client's ranks 1320379, 1324187-9; 50 s at the top rank, the pin's 20-50 s ladder)
    polymorph = { id = 1320379, copy = { 1324187, 1324188, 1324189 }, duration = 50, max_stack = 1 },
    -- The talents' target auras, shown by the Cooldown Manager, never applied here (their producers are unseen crits,
    -- chills and interrupts): Ignite's DoT (4 s), Frostbite's root (5 s), Impact's stun (2 s), Improved Blizzard's and
    -- Frost Armor's chill (1.5 s, 5 s), Improved Counterspell's silence (4 s: the 10 s school lockout is the shared one).
    ignite = { id = 412538, duration = 4, max_stack = 1, reapplies = true },
    frostbite = { id = 12494, duration = 5, max_stack = 1, reapplies = true },
    impact_stun = { id = 12355, duration = 2, max_stack = 1, reapplies = true }, -- `impact` is a core identifier
    improved_blizzard_chill = { id = 12484, duration = 1.5, max_stack = 1, reapplies = true },
    chilled = { id = 6136, duration = 5, max_stack = 1, reapplies = true },
    counterspell_silenced = { id = 1324401, copy = { 1329553 }, duration = 4, max_stack = 1 },
})

do
    local ARCANE_EXPLOSION = { 1449, 8437, 8438, 8439, 10201, 10202 }
    local ARCANE_EXPLOSION_COST = { 75, 120, 185, 250, 315, 390 }
    local FLAMESTRIKE = { 2120, 2121, 8422, 8423, 10215, 10216 }
    local FLAMESTRIKE_COST = { 195, 330, 490, 650, 815, 990 }
    local BLAST_WAVE = { 11113, 13018, 13019, 13020, 13021 }
    local BLAST_WAVE_COST = { 215, 270, 355, 450, 545 }
    local MANA_SHIELD = { 1463, 8494, 8495, 10191, 10192, 10193 }
    local MANA_SHIELD_COST = { 40, 60, 80, 100, 120, 140 }
    local FIRE_WARD = { 543, 8457, 8458, 10223, 10225 }
    local FROST_WARD = { 6143, 8461, 8462, 10177, 28609 }
    local WARD_COST = { 85, 135, 195, 255, 320 } -- both wards
    local FROST_BLAST = { 1326053, 1326054, 1326055 }
    local FROST_BLAST_COST = { 40, 65, 90 }
    local POLYMORPH = { 118, 12824, 12825, 12826 }
    local POLYMORPH_COST = { 60, 90, 120, 150 }
    local ARCANE_INTELLECT = { 1459, 1460, 1461, 10156, 10157 }
    local ARCANE_INTELLECT_COST = { 60, 185, 520, 945, 1510 }
    local DAMPEN_MAGIC = { 604, 8450, 8451, 10173, 10174 }
    local DAMPEN_MAGIC_COST = { 100, 200, 300, 400, 500 }
    local AMPLIFY_MAGIC = { 1008, 8455, 10169, 10170 }
    local AMPLIFY_MAGIC_COST = { 150, 250, 350, 450 }
    local MAGE_ARMOR = { 6117, 22782, 22783 }
    local MAGE_ARMOR_COST = { 270, 380, 490 }
    local ICE_ARMOR = { 7302, 7320, 10219, 10220 }
    local ICE_ARMOR_COST = { 240, 320, 410, 500 }
    local FROST_ARMOR = { 168, 7300, 7301 }
    local FROST_ARMOR_COST = { 60, 110, 170 }
    local ARMORS = { "mage_armor", "ice_armor", "frost_armor" }

    -- The wards share a 30 s category cooldown (category 56): each sets the other's.
    local function warded(aura, other, rolls)
        return function()
            applyBuff(aura)
            setCooldown(other, 30)
            if rolls then
                insight(set_bonus, mayGain)
            end
        end
    end
    -- An armor: one up at a time, so a cast ends the other two (the Warlock pack's armored()).
    local function armored(aura, rolls)
        return function()
            for i = 1, #ARMORS do
                if ARMORS[i] ~= aura then
                    removeBuff(ARMORS[i])
                end
            end
            applyBuff(aura)
            if rolls then
                insight(set_bonus, mayGain)
            end
        end
    end
    -- A buff cast on ourselves.
    local function buffed(aura, rolls)
        return function()
            applyBuff(aura)
            if rolls then
                insight(set_bonus, mayGain)
            end
        end
    end
    local function blasted(rolls)
        return function()
            if buff.fingers_of_frost.up then
                removeStack("fingers_of_frost")
            end
            applyDebuff("target", "blast_wave")
            if rolls then
                insight(set_bonus, mayGain)
            end
        end
    end

    spec:RegisterAbilities({
        arcane_explosion = {
            id = 1449,
            school = "arcane",
            copy = rest(ARCANE_EXPLOSION),
            cast = 0,
            cooldown = 0,
            gcd = "spell",

            spend = byRank(ARCANE_EXPLOSION_COST, ARCANE_EXPLOSION),
            spendType = "mana",

            startsCombat = true,
            targetOnly = true, -- around the player: for no single enemy
            known = knows(ARCANE_EXPLOSION),
            usable = unlocked("arcane"),

            now = fingered(true),
            handler = fingered(),
        },

        flamestrike = {
            id = 2120,
            school = "fire",
            copy = rest(FLAMESTRIKE),
            cast = function()
                return buff.presence_of_mind.up and 0 or 3 * haste
            end,
            cooldown = 0,
            gcd = "spell",

            spend = byRank(FLAMESTRIKE_COST, FLAMESTRIKE),
            spendType = "mana",

            startsCombat = true,
            targetOnly = true, -- a spot on the ground: for no single enemy
            known = knows(FLAMESTRIKE),
            usable = unlocked("fire"),

            now = casts(nil, true),
            handler = casts(true),
            onCrit = mastered(FLAMESTRIKE_COST, FLAMESTRIKE),
        },

        blast_wave = {
            id = 11113,
            school = "fire",
            copy = rest(BLAST_WAVE),
            cast = 0,
            cooldown = 45,
            gcd = "spell",

            spend = byRank(BLAST_WAVE_COST, BLAST_WAVE),
            spendType = "mana",

            startsCombat = true,
            targetOnly = true, -- around the player: for no single enemy
            known = knows(BLAST_WAVE),
            usable = unlocked("fire"),

            now = blasted(true),
            handler = blasted(),
            onCrit = mastered(BLAST_WAVE_COST, BLAST_WAVE),
        },

        -- 35% of base mana, 15 s, on the GCD (the pin's row; wowsims blink.go).
        blink = {
            id = 1953,
            -- a move step Hekili never recommends (owner, L844): the wowsims replay keeps it out of the decisions (read by
            -- the replay only)
            movesOnly = true,
            school = "arcane",
            cast = 0,
            cooldown = 15,
            gcd = "spell",

            spend = 0.35,
            spendType = "mana",

            startsCombat = false,
            known = knows({ 1953 }),
            usable = unlocked("arcane"),
            now = rolling(),
        },

        -- shortcut: the mana it drains a point absorbed (wowsims defensives.go registerManaShieldSpell, less with
        -- Arcane Shielding by rank) is unmodelled (no damage taken is); the live mana read corrects it. Upgrade if a
        -- priority casts it.
        mana_shield = {
            id = 1463,
            school = "arcane",
            copy = rest(MANA_SHIELD),
            cast = 0,
            cooldown = 0,
            gcd = "spell",

            spend = byRank(MANA_SHIELD_COST, MANA_SHIELD),
            spendType = "mana",

            startsCombat = false,
            known = knows(MANA_SHIELD),
            toggle = "defensives",
            usable = unlocked("arcane"),

            now = buffed("mana_shield", true),
            handler = buffed("mana_shield"),
        },

        fire_ward = {
            id = 543,
            school = "fire",
            copy = rest(FIRE_WARD),
            cast = 0,
            cooldown = 30,
            gcd = "spell",

            spend = byRank(WARD_COST, FIRE_WARD),
            spendType = "mana",

            startsCombat = false,
            known = knows(FIRE_WARD),
            toggle = "defensives",
            usable = unlocked("fire"),

            now = warded("fire_ward", "frost_ward", true),
            handler = warded("fire_ward", "frost_ward"),
        },

        frost_ward = {
            id = 6143,
            school = "frost",
            copy = rest(FROST_WARD),
            cast = 0,
            cooldown = 30,
            gcd = "spell",

            spend = frostChanneled(WARD_COST, FROST_WARD),
            spendType = "mana",

            startsCombat = false,
            known = knows(FROST_WARD),
            toggle = "defensives",
            usable = unlocked("frost"),

            now = warded("frost_ward", "fire_ward", true),
            handler = warded("frost_ward", "fire_ward"),
        },

        -- Forever's Frost Blast (a 1.5 s Frostbolt: wowsims's older data; the live Cooldown Manager lists 1326053).
        -- It is not in the pin, so its class mask is unchecked: the Clearcasting, Arcane Power and Frost Channeling
        -- reaches assume Frostbolt's (needs in-game check: learnable, cost). `known` keeps it dormant where the spellbook
        -- lacks it.
        frost_blast = {
            id = 1326053,
            expects = "travel",
            velocity = 28,
            school = "frost",
            copy = rest(FROST_BLAST),
            cast = function()
                return buff.presence_of_mind.up and 0 or 1.5 * haste
            end,
            cooldown = 0,
            gcd = "spell",

            spend = frostChanneled(FROST_BLAST_COST, FROST_BLAST),
            spendType = "mana",

            startsCombat = true,
            known = knows(FROST_BLAST),
            usable = unlocked("frost"),

            now = chilled(nil, true),
            handler = chilled(true),
            onCrit = mastered(FROST_BLAST_COST, FROST_BLAST),
        },

        polymorph = {
            id = 118,
            school = "arcane",
            copy = rest(POLYMORPH),
            cast = function()
                return buff.presence_of_mind.up and 0 or 1.5 * haste
            end,
            cooldown = 0,
            gcd = "spell",

            spend = byRank(POLYMORPH_COST, POLYMORPH),
            spendType = "mana",

            startsCombat = true,
            targetOnly = true, -- works on some creature types only
            known = knows(POLYMORPH),
            usable = unlocked("arcane"),

            now = casts(nil, true),
            handler = casts(),
        },

        arcane_intellect = {
            id = 1459,
            school = "arcane",
            copy = rest(ARCANE_INTELLECT),
            cast = 0,
            cooldown = 0,
            gcd = "spell",

            spend = byRank(ARCANE_INTELLECT_COST, ARCANE_INTELLECT),
            spendType = "mana",

            startsCombat = false,
            known = knows(ARCANE_INTELLECT),
            usable = unlocked("arcane"),

            now = buffed("arcane_intellect", true),
            handler = buffed("arcane_intellect"),
        },

        dampen_magic = {
            id = 604,
            school = "arcane",
            copy = rest(DAMPEN_MAGIC),
            cast = 0,
            cooldown = 0,
            gcd = "spell",

            spend = byRank(DAMPEN_MAGIC_COST, DAMPEN_MAGIC),
            spendType = "mana",

            startsCombat = false,
            known = knows(DAMPEN_MAGIC),
            usable = unlocked("arcane"),

            now = buffed("dampen_magic", true),
            handler = buffed("dampen_magic"),
        },

        amplify_magic = {
            id = 1008,
            school = "arcane",
            copy = rest(AMPLIFY_MAGIC),
            cast = 0,
            cooldown = 0,
            gcd = "spell",

            spend = byRank(AMPLIFY_MAGIC_COST, AMPLIFY_MAGIC),
            spendType = "mana",

            startsCombat = false,
            known = knows(AMPLIFY_MAGIC),
            usable = unlocked("arcane"),

            now = buffed("amplify_magic", true),
            handler = buffed("amplify_magic"),
        },

        -- The armors (the pin's rows: 30 min, on the GCD, no cooldown); Ice and Frost Armor share Frost Channeling's
        -- mask bit 19 (their word 0 0x2080000), Mage Armor not.
        mage_armor = {
            id = 6117,
            school = "arcane",
            copy = rest(MAGE_ARMOR),
            cast = 0,
            cooldown = 0,
            gcd = "spell",

            spend = byRank(MAGE_ARMOR_COST, MAGE_ARMOR),
            spendType = "mana",

            startsCombat = false,
            known = knows(MAGE_ARMOR),
            usable = unlocked("arcane"),

            now = armored("mage_armor", true),
            handler = armored("mage_armor"),
        },

        ice_armor = {
            id = 7302,
            school = "frost",
            copy = rest(ICE_ARMOR),
            cast = 0,
            cooldown = 0,
            gcd = "spell",

            spend = frostChanneled(ICE_ARMOR_COST, ICE_ARMOR),
            spendType = "mana",

            startsCombat = false,
            known = knows(ICE_ARMOR),
            usable = unlocked("frost"),

            now = armored("ice_armor", true),
            handler = armored("ice_armor"),
        },

        frost_armor = {
            id = 168,
            school = "frost",
            copy = rest(FROST_ARMOR),
            cast = 0,
            cooldown = 0,
            gcd = "spell",

            spend = frostChanneled(FROST_ARMOR_COST, FROST_ARMOR),
            spendType = "mana",

            startsCombat = false,
            known = knows(FROST_ARMOR),
            usable = unlocked("frost"),

            now = armored("frost_armor", true),
            handler = armored("frost_armor"),
        },
    })

    -- The Cooldown Manager's "Mana Gems" item (1318827, a bag item's use spell; not in the pin): a passive registration
    -- only names its ID for the Cooldown Manager map. No ability is made and nothing is tracked (Tracked.lua tracks a
    -- spellbook rank; an item's use is never in the spellbook): the gem's cooldown is Hekili_Shared's mana_gem's.
    spec:RegisterAbility("mana_gems", { id = 1318827, passive = true })

    -- Not registered (one line each): Slow Fall (a reagent utility, no forecast use), Remove Lesser Curse (a dispel:
    -- no curse on us is read), Conjure Food / Water / Mana Gem and the Teleports and Portals (out of combat).
end

-- Talents: { talent tree (1 Arcane, 2 Fire, 3 Frost: the dominant tree picks the spec), rank 1's spell, max rank }:
-- Forever's tree as wowsims/forever's ui/sim/talents/trees/mage.json lists it (tools/wowsims/talents.lua writes it;
-- tests/Forever/talent_trees_spec.lua checks it and the spec detection over it). A key is Classic's where the talent
-- exists there (code reads `talent.<key>.rank`), else the snake_case of the node's name. The cast times read Improved
-- Fireball and Improved Frostbolt, Fire Blast's cooldown Wake of Fire, Scorch Improved Scorch.
spec:RegisterTalents({
    -- Arcane (tree 1)
    wand_specialization = { 1, 6057, 2 },
    improved_channeling = { 1, 11237, 5 },
    arcane_resilience = { 1, 28574, 3 },
    arcane_subtlety = { 1, 11210, 2 },
    magic_absorption = { 1, 29441, 2 },
    arcane_concentration = { 1, 11213, 5 },
    missile_barrage = { 1, 400588, 2 },
    arcane_geometry = { 1, 11247, 2 },
    arcane_impact = { 1, 11242, 3 },
    arcane_blast = { 1, 400574, 1 },
    arcane_shielding = { 1, 11252, 2 },
    improved_counterspell = { 1, 11255, 2 },
    arcane_meditation = { 1, 18462, 3 },
    arcane_wrath = { 1, 1326079, 1 },
    presence_of_mind = { 1, 12043, 1 },
    arcane_mind = { 1, 11232, 5 },
    arcane_instability = { 1, 15058, 3 },
    arcane_power = { 1, 12042, 1 },
    -- Fire (tree 2)
    incineration = { 2, 18459, 5 },
    improved_fireball = { 2, 11069, 5 },
    ignite = { 2, 11119, 5 },
    flame_throwing = { 2, 11100, 2 },
    impact_talent = { 2, 11103, 3 }, -- `impact` is a core identifier (tests/boundary_spec.lua)
    burning_soul = { 2, 11083, 3 },
    improved_flamestrike = { 2, 11108, 3 },
    pyroblast = { 2, 11366, 1 },
    wake_of_fire = { 2, 11078, 2 },
    improved_scorch = { 2, 11095, 3 },
    improved_fire_ward = { 2, 11094, 2 },
    heating_up = { 2, 400624, 1 },
    master_of_elements = { 2, 29074, 3 },
    critical_mass = { 2, 11115, 3 },
    blast_wave = { 2, 11113, 1 },
    fire_power = { 2, 11124, 3 },
    combustion = { 2, 11129, 1 },
    -- Frost (tree 3)
    frost_warding = { 3, 11189, 2 },
    improved_frostbolt = { 3, 11070, 5 },
    elemental_precision = { 3, 29438, 3 },
    ice_shards = { 3, 11207, 5 },
    frostbite = { 3, 11071, 3 },
    improved_frost_nova = { 3, 11165, 2 },
    permafrost = { 3, 11175, 3 },
    frost_channeling = { 3, 11160, 3 },
    improved_blizzard = { 3, 11185, 3 },
    ice_lance = { 3, 1312002, 1 },
    arctic_reach = { 3, 16757, 2 },
    ice_block = { 3, 11958, 1 },
    shatter = { 3, 11170, 3 },
    improved_cone_of_cold = { 3, 11190, 3 },
    cold_snap = { 3, 12472, 1 },
    fingers_of_frost = { 3, 400647, 2 },
    winters_chill_talent = { 3, 11180, 5 }, -- `winters_chill` is upstream's (Engine/Sim/Scripts.lua)
    ice_barrier = { 3, 11426, 1 },
})

-- Pack from the talents (Engine/Schema/Selectors.lua; after the Hekili classic branch's pack selectors). Fire and
-- Frostfire are both Fire's (the tree with the most points): wowsims's Frostfire build is 0/29/22, its Fire build
-- 16/32/3, whose only Frost talent is Elemental Precision; Ice Shards (5/5 in the Frostfire build) marks Frost as the
-- second tree. Any other Fire build runs Fire's default, Fire (wowsims.com).
spec:RegisterSelector("frostfire", { spec = "fire", pack = "Frostfire (wowsims.com)" }, function(tab1, tab2, tab3)
    return tab2 > tab1 and tab2 > tab3 and talent.ice_shards.rank > 0
end)
-- Arcane and Arcane Fire are both Arcane's: wowsims's Arcane Fire build is 32/16/3 with Heating Up, whose stacks its
-- list's Pyroblast reads; the Deep Arcane build (35/13/3) takes neither Pyroblast nor Heating Up.
spec:RegisterSelector("arcane_fire", { spec = "arcane", pack = "Arcane Fire (wowsims.com)" }, function(tab1, tab2, tab3)
    return tab1 > tab2 and tab1 > tab3 and talent.heating_up.rank > 0
end)

-- (L1808, owner "Setting per line") the health threshold of the packs' Ice Block (15%) lines (the recipes'
-- `extra`, the def-int-beyond-wowsims review's defaults): a 1-100 slider on every spec
spec:RegisterSetting("ice_block_health", 15, spec:HealthOption("ice_block"))
-- DEFX: Ice Barrier (its defensive key, 60%) and Mana Shield (35%, physical damage only, shown with 40% mana or more)
spec:RegisterSetting("ice_barrier_defensive_health", 60, spec:HealthOption("ice_barrier_defensive"))
local manaShield = spec:HealthOption("mana_shield")
local manaShieldDesc = manaShield.desc
manaShield.desc = function() -- the pack lines' mana floor and what the shield absorbs (L2170)
    return manaShieldDesc()
        .. " "
        .. L["Only while you have 40% mana or more. {spell:1463} absorbs physical damage only."]
end
spec:RegisterSetting("mana_shield_health", 35, manaShield)
-- (X4) Shatter Curse's threshold: every pack's low-health line (translator rule 13, Protection Warrior's 50%), every
-- spec, shown to an Orc alone (L1839 (b), the race its `known` reads)
local shatter = spec:HealthOption("shatter_curse")
shatter.hidden = function()
    return state.race.orc ~= true
end
spec:RegisterSetting("shatter_curse_health", 50, shatter)

-- The priorities, written by `make packs` (tools/make_pack.lua) from APLs/packs.lua and APLs/*.simc; edit those and
-- run it, never this block (tests/Forever/mage_spec.lua checks it matches). Each pack's .simc is generated from its
-- wowsims recipe (`make wowsims-packs`, tools/wowsims/specs/mage_*.lua).
spec:RegisterPack(
    "Arcane (wowsims.com)",
    20261219001,
    [[Hekili:9MvyVjoot4Fl9l9aDvbOB3DBRAwPE6U792t3U6KY(5emjoeFeIJSDkIti(T)o2jK444qj0R8fui2Z884XJhppG)m)F47fHey)VF70B)0SBN9W0PZ89eBZX(E5OWvOLWdzO1WNpZcrz49ZhTHUHtwZDcPRhlN12ukks6PffKuXxZ8xy1P8CCOV33E()9BpIuUY3lHefHlNpMh2depUFUibEz17Metz4xWS9ZJWXOIuX(5p)3)1(5WRHNo4GcYejE8jRHvWKOC(euEk8HACh4zN)HtZgFd4BgkJNc0ncEMkXIW3phffrZ(j4Hv4TCN9Z)vKa9Ofom6BF9hGtseIC(JtMSKiskwiP9eJPog8jq17(WD3F7hVF20phh7abpgnMKcrcuOGqZ4o5mmy8cKWnbJIwJ4cmJheMGylX3uWXb044GLHrUZ2)NDS5NDNWaRcsXBdsjqCW6ukJbbByirs9mCjH4GfP0Wv3qILyNksCwLr3KDD1xYdfp5YXcbjBj3PE6bLdx7iaa1yigJGzbWEeoJtEbpa3AAAfexp6Qsm0NvPZ2D1IciEQ)(I8X6CAnkdfWti40OtJjAgCa)sq0gaa5A5xLMgKs)I7Dt1XKNGeW2xqybJFIR)wMyj0w(gUGMzKnCAUxZ8EComTGCQ8nNR)B8GfiK(SzFLiWR5NdowCJfWcPfzYJp5400UOiKhPeoHWrmWNTSdLMgu(v4yexCJS(Nl(fAisfyaJ121FYDwRDDCbdVc1fVrLzpeohoWRstHktqg0Urvz16NlRw8HuAAe8q7XKNX3oUv6nCuKgfexW2EPbgIVy2kicEHbMrxiHlaUAiaMBISo)fMcs06jf(Df3QXZPBWSlm0QIFlXRVWWwnEL353etdl4L42dS6wdx(XXzHQ0L1KSOUKhEaGDnIKXFYDQZDnx10L17ogRTqA1WQi0HiHjFQIgWRFXzwNrhVRMm9y45s2XJpBt7BDQ)(yct2JauF1YS78(ygLlwqtfYq1vcukotCazyBrGwqsjITo4m0IuOxT6wBQRl72Q3hveV8gBCgMTK8Vy191vR3wZTCbp2IpL1ZBQ7lVnHvKlcAFdWxCF4HwBWwC(HD3wdPT1AZKbsFy7SRbV510ri4UJTEVQo9P9OL5p76qui677b9jZbhAiCqEhmxQVOM2Wx(Us7sv2G)VCOdAFVwW57fYGs0mcY3BGHtFbqddm0Jw(EgHRgk0WtD4hE2X7F6HCr(H)lxKhlD5TKVyjHb4UqkCujc8yze1Av0z6R3KPPehBjeTGWu3Yza3zi9XU2hBBShiRMcMHrXZutKKl31dxAj4zySXMwjjuF0akTB7L5i1qRjgAya3vfLe2pnayB0inCK7OVsc(NprWTiCAymOFLxsAC)jsdDLz643wtM0Jpy4XM5AibtZ5gY3kVajO8hXQPQf4CWQtJVLA6AvORV2Dp7(DveYSewFeQrV3fGuMf96Lu1AbVaKYS4wFKYMoXla9mR3DSdKDog(oXPtTWOU(YlaTo1cNh0EEbOKz50ga7bVobVdsv99uAvLlePJp1cKMk90PWGeREuvCkkzwH1yHOMV1(yhQm23Ko23Iq2xngCR59awJbYj2xlMnADvtRV2e1f)QMyFTOvRgwpY)6QIlBjU(h73wtXhPTeJ)UHJ1VBBrwhPxtJiOIFOcrcfQS8h4va73pF0Vx9xKOg2)))]]
)
spec:RegisterPack(
    "Arcane Fire (wowsims.com)",
    20261220000,
    [[Hekili:9MvxVTTnu0Fl9Lm72a5pIBBsq8aYWw26WAXaCFwY0s0wSwwuGKkzEWW)23LIYsKuuUwoR2pyiZpUNZ9YRUKhA)r(F1FwesG9)Y4HJ)WOXJhcF8Nj2MH9NLHcxJwbpKI2aF)ileLI3p)jcd(U3l0x4KnCVq6M(YXUnHIIK2Brojr8Pu)fonnpdh6p7Zp(7)29Ocd6plMefHvJhZdpkq3VFUigASSTblPm8Zy2(5r4LO8eX(5p(3)1(5qZWtMMjNmqInFWgWNgeLXhGYsGVkgLCmprss8G28(gNM2)AajgkLNaUqe8mvImHVFokkIM(tWdRXB5E7N)Rib6EhmQ3N)0xbJelez87hmyfreNVq6edSgAFWMaXNCZKBh)(Bhn8Jlx6bbugDjjbIoOqbHMY9YyyyYlqIPXyu0gexGz8GWyeBf(6CooGUCzWQWOPJ2)NnMZ7MoGbZkibVniHarfNdrflcEHHeXvJykjehSiHgU(AYsj2jIyV1P0xsVQ8hzHIhMYXcbjDf3RA4bQURmeaqrFigJGzbWkgoLtEg3bZAp1siUQ3BuyOpkLX29Mf5q8uV98S(6CAdkffWJj4KOtJjAt4a(kq06aa5k5pLtniH(ZtNmuhtEmsalFbH5m(j6)gtXrOv1cxqtTYgonZRn9wmomSGmQSLZ1(1wWbesBwVUse4n8ZbhhMXbyH08u5Rpz4KKMOiKVsj8cHxXaBQpVSTm6IeO9RxsdZ5QH3RyXharo6G8mpUakCo9MRoKuwnlp8)GdZLdZidCju8jqzwWCHuAse4FE1n7XWBqKu(dth6n2WpqjjbQFcVwdZxwPEk(zAiQyHcmNww4dthzKfIZz41OM(VYH2q4COauXRnqftiJExVshsVor5IrfRn6twZzBFdNfknqJcwMZ2EPbgwVXS1qW)cdSeTwYN)HIBz)z0xWSlm0BqFJYckQh2wjJFW4diVcV5cdBz)LwNRxKOfynkUWWCCAOKWGjsJAsE4b9sbtQ33RjR3Dmw7G0fDxeHoejS5tz0aA(zVrn6T)UkY0YepxY2V)zpvh(zvDwvMGERQc3pCZUM9CiQBsdvFY9j2zZqR69x1gytCMbzEcmhK34Sf96bBl8UE9wswflckP6Gr9F7qVHJUPF)3oA4qdu4HuwyS9wqlGntK2(GNOgLkkxFEXQnxMACGYIiQ6yq4umBf5FXfhcQ0wgJvzY(oSPCtP6nVKBrZYZeb2o8D3zKO6W4hYsn6slf11u6i9H0YMt4v7thHG7oM)(MQxdm7v9EWUgefI((ZaXhCWGwk0KhKGlfYvrB4hFPqQiofTibh5)lhKL4pZao)zHmyRogb5pRJHtFbqdlm0Jw(ZScx1uOMN6W39SJF8PhsN8M)pDYJLU8AYxCKWaCxivOxOZ(yzevca1z63)K726gDLqyaHTyWZaUZqpPBbLUwypqwnzHDJINPqtjxM0cxmur2n24saQeQ3BbL2PwK5ivqRPWSBa3uAQe2p0byRfE2DKBiAvc(hprWDOgTBmOD5SsAC7jsdD5U64Bk0vAX7SSOwPMZrLBnfQ61FwXPIL8dWB0WwsuRf)QtIVN24ctAxxQE6wAH1cqw6OvBcgOU3Z6kVsRBxsQTyUsCDZiOdPhNT2Jcczx2Pncvl8(cqk76pTsQkr5xasDQvQQeSFb40Pwgtxm)fGwNAbUgc9VaC7uR6D4saUauQ9YMTGxJf2d3zGz5XX2LhBZxTLCRtHoDRbhvoDbLA7yF6J35bX769j8QUqHxZnk89JbTDUuDz6nt7CExdNZLn8AUTHc(32rvnwdLdSTZr2MJ297LOag7kZhGrDfefdXUqP(bfK3CHolCDdgk5lv)BxUeWCKJqA9)TDmTjMcIpIUaRGDb)q5IykuG)pWRjjK9Z79u5)ryr3()h]]
)
spec:RegisterPack(
    "Fire (wowsims.com)",
    20261219000,
    [[Hekili:1IvBVTTnq4Fl5lEwybYVK42KG4c0HTU1H1IbO(zjtlrzXzzrbskN5bd)BFhjLLOEZ2YUfbiqsK3ZZdjV74D2DI73CDcqcS7xNoE67MmDYZJhp21rSlf76KI8xJwbpKG2a))teg(WIHVrFJt2WT9PBSKZzxmffiXzzgjw85e3LTcjpf7768Lp(7)2lHaqUorKGaSE2yUFRW)YHfIi4J5FBuiLH3IzhweGdrzXIdl(4F)xhwaF(WICZZiJKmXhTbu(OGu(iuAmFuagNkNHn8M9)WPjw3dyZqj8yqQbWZujxe(HfOGaAYpbpSgVJBFyXVIeOxArdd)YN)gasKqKYFz0Overu2sPShvBQwaMGuF8HhFA6SNMm(9HH2WghJgsIH9bKVGqt42Pmmy8sKyEegfSbXfyg3ZpcXwHVpJJ9OHHER8dMp5WF2WMFE(O0Dm6YyWSIHNt8XElJP(RVNekrnwezVoH(wYG8xs9fVoNJfcsYkUDX090dxaeGUAmeJrWmpy3hNWjBX9a26MMtXGH3P5WCwAW2F3YmyNY87zPwMAAdkb5XJi44GltjggCKFnjgdaKmq(Q0uVy6hM)4yto5ribCW45NX4x46VIjTS1Q)cxqtQDoFzWByEhGdtZlLk)Y1IFjcTqHeZYZvIaVHFn80cmTqMpnlrgyKIJJBYIqgSiS9HOaaZk2HIJ90V6ft4I7L50MJ3s9rQngW4cxXIiPChrL7qm91gd7t5IkEKfdDFi1pJRf1qLlgSuKAYll1MlGeRZFyqt(W)l2ptoTkOkZx6vn0w6j6tz(r5envr0WaSIlLbBZItWm0ssmrStZ5RZ239my4nisc)1zwdolopU)O21QWq4vuooJHxJAEoDg8NpZeeiLenWlmJT7wbc8BWS1GkVrGGJlP5EWLtEiy5lVR5gHuADhHo9ch51bz82J17fqQuIRWBUryGThusU3R2hvNX187qk39n)4r)XChTkJjdWTkIFQmu7Hq5tzdHZHlD5MHN6la0dOUPbombfvpaCjKaPswIYOY80e(uACa8G5i5lIpm3Wijs6vqZW5YR2lsnnNbLd4fJ3b5TsWAjO0mg25xr(pS6kRC8RmxTUSAbtzOzzQpzcvwwQWdWUYvFp)S(iRBWhavGS1Es1HS2xSj1Mj9u(wwdAAWnVMoHa3FQ17DfNYvhv(2oR9nekS776afbYbaRvrS8AiUSW5czdV8vvj54e0YyCG7VCS8qxNk0564ZGSfmcY1PNBNUcqg14WC3Y1P22vPek1Pj99374hV7HCr(W3Zf5PCxUf)LwCyaTlK9eP6W5uEefLRBQ0ZxNv9Q8BZHOcf1lD)kO7kQ(V9Y)B7G9OynkIVFs8kBlqQLh7qlvQ5VFQPT2fKunRgvg3ll9rkO2OFG(rCZgjK0(UEqBzBc9N5gTyij)9xi5T07q)uq3nFiLXtxOmmBoXK)QTLir85Ai2sQM6DHCM2qmurTwD0304P)rCktVbQyY4ULX100sPgkg11rvQLCBssyx5YklzsnT65JmVU5C9MmB)3TMCorxogH6QXkwNtvlG65O6YJr3GK5c8SvxRWVEENUWVS3P(ZXLMWPSTQ(ZXLMDPToU6pB9jDsJKixgfxEQIJ9P1FoQN8Oloo2cxVzyA98chr0StRQrLT3v3pI26ucSEEKsP0r7CnwdhBfSAcQPDvj0Xg3AnvDJwbVIEbvS3vPn55yuvgw8B(2wTHN425A)KYNQSVYS36)CqzIikZ15pWRbNLdlg(P8FAB1WU))p]]
)
spec:RegisterPack(
    "Frostfire (wowsims.com)",
    20261219000,
    [[Hekili:1Iv7UTTnu0NL8hplSa5psCBsq8a6Ww36WAXau)TKPKOS4mTOajvY8GHF27Ls2suuFylNweGajrEpNdjV8YdT7m3V66eIKy3VmF683nB(ShNoDQRJCxk21jffSbTgEibTf()h5mHmIWXhwn(v2RcYwHDaBRLQJ7OmuOcm)mcv(Pex)wXvKIdCD(8h(JF)jfqUoXKWqCrVXIGU54PdRKXWhp(Tjrmo(fm)WQqCekJkpS6d)ZFFyf85dR0XiJmrXPyYwyGmjmvmbLsHWJ8THhS)xblX6waBokrqb9gcpZuCrehwHcdzj)e8Wg8oH9Hv)gsIEQfnm(ZF6RaiXszQ4PjtwtKXz(kzpXORwaMGuV)U7Fy(IhMn99rr2WShNfrOWKbkqsyjc7uogc2hjxgJrHBrcjMl8cIr814BZeypwuK36GWLZo8xnI5NxojDhN5tHWkBEjja75tzbBULePqLkJT3KWEnz0XxsdKpVuGLssYAHDz39kAUeia982qCobZ9GzFCIG8cEaWAg6rkgn(Mco07vby7VXpdMP0)EwQLUM2IsqEIycMgEzkrlGt8xqIwdajJuVQc1JY(LL3pvNtrmsclmEbzCXfo(RfsltTfFrizjgRZxg8AH3b4q38szQVCT4xHqluOWSADLiXBfxdpTatlKfWYsuBmsXuAtwKQnls7ayxaGzT4quQxXREuIqERQ62s8lSau(edeCzQy5oPJjI5Pdu2ZnAoak5ulJueW4bX3gXcYelNNd64qCEkMQ0K3lz0emh5tOe5oBHek1(8I9D3doElIKiEEH1OZIZ97pP)cvyJ)pCqMAEWQMgXzC8guZ5UZG)Yf6GaLjyHErz8DVvGG1smFdOY3iqWAIkCp4adpem8vL(FJqQIUJ05bHtE1L14TVrykZ7oMFLJW4CaG9jQfAVS0JbE3OMjZv5d6OMZDdypkRK1QZGGz1i1PRht0Mxl8th765ZOstG9HDDk4ojM69Uy7v1PzL7gxYHta9O4DWw1eCXEZCfHHzO1K)hNxL(iM16BbKwTGPkZVC3E5guvTeEwQ0d4Owv)hFSy3B3Kmco89f7z1BYAFzvK2czGddlRrnd472yRhHUVVX9nbmgneEYOv1B7S23qWWQHRd4dsaaA4muvjwOmqwkF4LVK7pfNG8P4q3F9KdjxNA056eWHnNCcY1zGtRUsqgDWrLqCYNiv90rFQ01XyUSMqgE(Yp(eg1W9UFmd3(sHEl5qTKebJcP6(c5g)7llP0fRUspV9dtZV9LK0QJ2RGURWuC7UI7BjwZB7WK4v6wwPL77ql1Scpm10MlAfvlmOs7mwvosj1A2KhgXn9xRO9DdG2k3ZdN5goVvK)(lK8wSupmf0TNCLmE4cLHUNDD(R7wxH4Jgi2sPgtZ5NXDUMkmUbqXPpEf)khv1bbvmBA3Y4S2WxS)7MF(Em0RTLkVnTY3QbGzTXUwzkUlG(a8SosZX3SWyx4xDnHHZHz9So5O8gedNdZ6uDXrBxUy4SDPLQkV3XWP4sllD6kjdNbZApA7nUMRIujPYwlZLNLtOzvMkc79skvaxDdhdKnR2ugqTBPKBeWSIGo2Ql5OlR(UStHlMYF2U28X0Zjjg)QG9zrPA2S4phuMmMXDD(t8gyr9WQXF84VozEZUF7d]]
)
spec:RegisterPack(
    "Frost (wowsims.com)",
    20261219000,
    [[Hekili:1IvBVrQnq4Fl3xsZQgX(ssU8Icr6QAV27uVtvAVpdRXywCxdgzBsAovXV9ogybdRHLDB7xsyT988mEgpJFaVLEFZBDisr8(6QfRE)YvlFyXIfERvVLr8wNHW7qBHhsrjWF)OGlvfBU8v(RsAI0bZtMPx0BmokuduqoLP(uQxGvmLzeS36V8HF9xEmsJK36yAyiPA5ej2obpwSrftk2up28iUG8cruSjKeHYzWY)WF87fBGHl2S3(C6CnzY5jG3ppmtohLXat1t7ap68NsE6SRaKfOujdC1q4zUMjQSydkmKN(dWd7iVjDk28Zif6rlEWLF5tFdajwPYKpoF(wQkopq70Z7T0zaMGFDZ13C)QBVF5I7IICGaNGhrzqCfHvuEQ0jtqaJdqk3yckmbjveH0hhJeBjxLlj(8Oi)T4q3LfF(aB(r35umXpajeuI4kAK77cYbEmg0jpZUHLbMaoem3pTBPzmoENgjWDyQyNDP8xtVO(hzy1tUsIsrt3kDAwUF10na11T8HKgjvsFHCcW230AkU4Y3vXrNTyjy)TTT(mtFkbLI8LXuclCAEIHb75VIeJjasUq)tTP(m(ZU3SWKtzmsbzuFCUqoX9FhtSeARgrQ4P9oGmn4nmFaWHL5NX1JCU43IGfk0y2MxPksI8C4XcmwidZZt1vuzeg7qwu6QmLdgQ6am7yhIX8R(PpJkvxP7g6wM3vCotQT2iT)K7TMwtYfKDOd5R8WteqLUgNh5x1CYOcfSfQO4H(r5I3ot7H5iIDWIop7f8aTv(qdyFKahRBNEEiPnAG07umVmyVLKCEwBpbI4LfH6XHdnKuscLiF296UhzGYDzkk7qIB6(G1vpaZ61w3(bdhlcHh6oNGKGOPaf3nRlhTR5QiooxwrqiPCV9knT(AakJ5ivWvYDpGP7YXqPyIPXxApUuz(Y2wNnD(R98dgM8xeCUUIy2Sb6Pxt7Q2SHGULgcf9Vc9DR30p1nUE4fooT1tUc42pFg5nizLsSTcDz1lCmQSVuz8rKNP87wh(S7dp0AmKTDhkspsS6zZ7AbmgkEFAq8)ZXQBNzZvTKLgxyqLPbm63)osew8zV1Gcgjmvp5C6kjPw1hya8VVwkLKKIcyKqVFYBnwaf8cksllCSGZE9pGfgBlV1LoSgwfq8)ASBYADb(6EaBKp0RWW1QZyMCpwU64jln93m4(YwoQ7UPE8M9ZknG32dW9gSpDcRb0D3wjzlXT3MoLH2YcMvEvGAu61IttPAf5162hJ5g1KMrKJldOViuB(SLiyR0HZGUZqCQD1P2onU3zn0yEAU4zQA12rZ9(shjPNM3ytnRTdTdveAix90i(qDUAAF)jqBRk2tN5duaRj)UjsUfPTNMhmS2yTBC)eDdtTZM83v1SgXhgSLwxnYgy3tEw1vl(vFZbJwva4lxmr)Ts19XVOaAQQHTFJOHGTvq(KHUFdObHUrR(KHEQxEztg)KjPFFGXoOEWXZrrEQL97f)pzG7xy3AMgYoI9N4PqTehnYtTQ9)C5c3vE)WY(LRTGp2BlmffwlhUU9CFxIrFzIJQmBv)s9(jF7VLXe0iTAizhnoALqLMVqMnPkJCzrVVC3evHCuXFJOpORJdUokxfZbi)nYokJwS5Ypw)HilN27F(]]
)

-- (1.0.0 settings) each priority's stable id: the store keeps its setting values under it, so a renamed pack keeps
-- them. Hand-written, never changed.
spec:RegisterPackIDs({
    ["Arcane (wowsims.com)"] = "mage-arcane-wowsims",
    ["Arcane Fire (wowsims.com)"] = "mage-arcane-fire-wowsims",
    ["Fire (wowsims.com)"] = "mage-fire-wowsims",
    ["Frostfire (wowsims.com)"] = "mage-frostfire-wowsims",
    ["Frost (wowsims.com)"] = "mage-frost-wowsims",
})
