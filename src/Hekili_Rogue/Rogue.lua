-- Hekili_Rogue/Rogue.lua
-- The Forever Rogue (Assassination, Combat and Subtlety, one spec a talent tree: Hekili:NewClass): the Rogue kit with
-- Forever's spell data (ranks, costs, cooldowns and durations from the Forever DB2 at build 1.60.1.70338, wowdb; energy
-- costs are DB2 points), Forever's Shank, Death Mark and Mutilate, energy and combo points as the Druid's cat has them
-- (combo points plain in combat, measured), Adrenaline Rush as a regen multiplier, Stealth and Vanish from IsStealthed
-- (unprobed, so the belief also models them from our casts) and the poisons as abilities (no list recommends them
-- now). The defaults are the "<Spec> (wowsims.com)" packs, generated from wowsims/forever's Rogue APL
-- (tools/wowsims/specs/rogue_*.lua; no in-game check yet). Research: docs/research/2026-10-15-forever-rogue/research.md
-- and the class-completion research §2.
-- Talents: the DB2's Classic nodes and the Forever-only ones this file reads, as the 0.7 re-pin's rework left them
-- (wowsims/forever at 4b0030a44b: Venom, Cutthroat, Thousand Cuts, Murder gone as they were; Shank, Death Mark, Boot
-- Knife, Flash of Steel, Composure, Blood Splatter, Quick Getaway new; Improved Sinister Strike is Efficient Strikes,
-- Improved Eviscerate Coup de Grace). A modifier is the rank curve wowsims/forever's spell store states (the
-- generatedCurves of sim/core/spelldata/spells_auto_gen.go), else rank 1's value x the rank.
-- Credits: Hekili (registration API and pack format; the `stealthed` table and the stealth-breaking runHandler hook
-- follow Hekili's Classic profile, origin/classic:Classic/Rogue.lua). wowsims/forever (MIT,
-- ui/specs/rogue/dps/apls/default.apl.json and sim/rogue/) is the reference for the priorities and the Ghostly Strike
-- and Preparation rules; no code is copied.

local Facade = Hekili.Client
local UnitClassBase = Facade.UnitClassBase
local IsSpellUsable, GetItemCount = Facade.C_Spell.IsSpellUsable, Facade.C_Item.GetItemCount
local L = Hekili:GetLocale("Hekili_Rogue")

if UnitClassBase("player") ~= "ROGUE" then
    return
end

local state = Hekili.State
local max = math.max

-- The class kit and one spec a talent tree (ids the core's: Assassination 100041, Combat 100042, Subtlety 100043; the
-- client's one pseudo-spec, 1488, only keys the legacy profile the core migrates). Icons: the DB2 talent tabs'.
local spec = Hekili:NewClass("ROGUE", {
    specs = {
        {
            key = "assassination",
            name = L["Assassination"],
            tree = 1,
            icon = 132292,
            role = "attack",
            package = "Assassination (wowsims.com)",
            fillWindow = "energy", -- the forecast window reaches a full energy bar's regen (upstream Hekili's)
            settingsPage = true,
        },
        {
            key = "combat",
            name = L["Combat"],
            tree = 2,
            icon = 132090,
            role = "attack",
            package = "Combat (wowsims.com)",
            settingsPage = true,
        },
        {
            key = "subtlety",
            name = L["Subtlety"],
            tree = 3,
            icon = 132320,
            role = "attack",
            package = "Subtlety (wowsims.com)",
            settingsPage = true,
        },
    },
    gcd = "totem", -- the Rogue's own GCD (a wait, gcd.max of an off-GCD ability): the 1 s of its strikes
})
if not spec then
    return
end

-- Rank IDs, lowest first (the DB2's).
local SINISTER_STRIKE = { 1752, 1757, 1758, 1759, 1760, 8621, 11293, 11294 }
local BACKSTAB = { 53, 2589, 2590, 2591, 8721, 11279, 11280, 11281, 25300 }
local EVISCERATE = { 2098, 6760, 6761, 6762, 8623, 8624, 11299, 11300, 31016 }
local SLICE_AND_DICE = { 5171, 6774 }
local RUPTURE = { 1943, 8639, 8640, 11273, 11274, 11275 }
local EXPOSE_ARMOR = { 8647, 8649, 8650, 11197, 11198 }
local KICK = { 1766, 1767, 1768, 1769 }
local RIPOSTE = { 14251 }
local AMBUSH = { 8676, 8724, 8725, 11267, 11268, 11269 }
local GARROTE = { 703, 8631, 8632, 8633, 11289, 11290 }
local MUTILATE = { 399956, 1241582, 1241584 } -- 1310707 (the talent rank 1) left at the 0.7 re-pin
local SHANK = { 1329283, 1329549 } -- levels 24, 44
local DEATH_MARK = { 1316709, 1325756, 1325757, 1325758 } -- levels 40, 48, 56, 60
local VANISH = { 1856, 1857, 1285372 } -- 1285372: Forever's "Rank 3" (checkpoint Q12)
local STEALTH = { 1784, 1785, 1786, 1787 }
local HEMORRHAGE = { 16511 }
local GHOSTLY_STRIKE = { 14278 }
local ADRENALINE_RUSH = { 13750 }
local BLADE_FLURRY = { 13877 }
local COLD_BLOOD = { 14177 }
local PREMEDITATION = { 14183 }
local PREPARATION = { 14185 }
-- The poisons' items (ItemSparse), best first.
local INSTANT_POISON = { 8928, 8927, 8926, 6950, 6949, 6947 }
local DEADLY_POISON = { 20844, 8985, 8984, 2893, 2892 }

-- Relentless Strikes (14179, rank curve {4, 8, 12, 16, 20} % a combo point to restore 14181's 25 energy; wowsims
-- rogue.go:107-114 ApplyFinisher: chance x points, one proc, only on a landed finisher): the energy only when the chance
-- is 100% (rank 5 at 5 points). A lower chance is a random resource proc, never an expected gain (owner L1397,
-- 2026-11-25): the reads find a proc that came, and the belief's `mayGain` keeps its regen pins from learning one as
-- regen (L1832, cp-fact-4). The belief takes the gain back when the finisher is avoided (its `now`'s gain,
-- Families/Now.lua undo). `talent`, `gain` and `mayGain` are the caller's: the sim's state or the belief's (a
-- `handler` passes no `mayGain`: the sim books nothing).
local RELENTLESS_ENERGY = 25
local function relentless(talent, points, gain, mayGain)
    local chance = talent.relentless_strikes.rank * points -- 4% x rank x points, in integers of 4%
    if chance >= 25 then
        gain(RELENTLESS_ENERGY, "energy")
    elseif chance > 0 and mayGain then
        mayGain(RELENTLESS_ENERGY, "energy")
    end
end

-- Bonescythe Armor (set 524; wowsims a4bb3482df assets/database/db.json) 4-piece Head Rush (28812, sim/rogue/item_sets.go):
-- a Backstab, Sinister Strike or Hemorrhage crit restores 5 energy. A crit is a chance (owner L1397, CHANCE): the belief's
-- `now` only may gain it, the sim's `handler` books nothing.
local BONESCYTHE = { 22476, 22477, 22478, 22479, 22480, 22481, 22482, 22483, 23060 }
local function headRush(set_bonus, mayGain)
    if mayGain and set_bonus.bonescythe_4pc > 0 then
        mayGain(5, "energy")
    end
end

-- Improved Expose Armor (14168): the energy curve {-5, -10} by rank (the old rank x 10 priced rank 2 at 5, not 15).
local IMPROVED_EXPOSE_ARMOR = { [0] = 0, 5, 10 }
-- Efficient Strikes (13732, Sinister Strike and Hemorrhage): the rank curve {-3, -5}, by rank.
local EFFICIENT_STRIKES = { [0] = 0, 3, 5 }
-- Composure (1329265, the rank curve {-5, -10}): joins Poised's own discount, on the abilities the buff names (wowsims
-- poised.go). The -10 is the cost modifier below; this is the talent's part, a cost step the abilities' `spend` takes
-- while the aura is up (`buff` and `talent` are the caller's: the sim's state or the belief's). `mult`: a percent cost
-- talent's factor (Dirty Tricks). wowsims applies the flat modifiers before the percent ones (core/spell.go:1056-1058),
-- while the core's Poised -10 lands after `spend`, so with Poised up `spend` returns (cost - Composure - 10) x mult + 10.
local COMPOSURE = { [0] = 0, 5, 10 }
local function poised(buff, talent, cost, mult)
    mult = mult or 1
    if buff.poised.up then
        return max(0, (cost - COMPOSURE[talent.composure.rank] - 10) * mult + 10)
    end
    return max(0, cost * mult)
end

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

-- The finishers' durations by combo points (DB2 durations and per-point steps): Slice and Dice 6 + 3 a point,
-- Improved Slice and Dice +15% a rank (14165 aura 108 base 15); Rupture 6 + 2 a point. Blood Splatter (1329256: duration
-- +6000 ms on Rupture's class mask, +9000 ms on Garrote's) adds 6 s to Rupture and 9 s to Garrote. Read at the
-- cast, so `now` and `handler` pass them (the auras' registered durations are the 5-point ones).
local function sndDuration(cp, rank)
    return (6 + 3 * cp) * (1 + 0.15 * rank)
end

-- Combo points: a count the game binds to the target (only the current target's is usable), not a pool.
spec:RegisterResource(Enum.PowerType.ComboPoints, nil, nil, { onTarget = true, points = true })
-- Adrenaline Rush (13750 aura 110 misc 3 base 100): +100% energy regen while it is up, a rate multiplier (C3b).
-- regen: energy's base rate a second, the belief's from the build until a plain rate read (energy is secret even out
-- of combat): wowsims/forever's 1 energy every 0.1 s (sim/core/energy.go:48-49).
-- refundOnAvoid: the share of the energy an ability flagged `refundOnAvoid = true` gives back when dodged, parried or
-- missed (wowsims/forever's MissRefund, spelldata/attributes.go: 0.8 where the DB2 flags Discount Power On Miss and the
-- spell issues the refund). Not Slice and Dice, Vanish or the poisons; Gouge is flagged in the DB2 but wowsims issues
-- no refund for it, so its registration below leaves `refundOnAvoid` off.
spec:RegisterResource(Enum.PowerType.Energy, {
    adrenaline_rush = { aura = "adrenaline_rush", mult = 2 },
}, nil, { regen = 10, rest = "max", refundOnAvoid = 0.8 }) -- rest: energy rests full out of combat

-- Talents: { talent tree (1 Assassination, 2 Combat, 3 Subtlety: the dominant tree picks the spec), rank 1's spell,
-- max rank }: Forever's tree as wowsims/forever's ui/sim/talents/trees/rogue.json lists it (tools/wowsims/talents.lua
-- writes it; tests/Forever/talent_trees_spec.lua checks it and the spec detection over it). A key is Classic's where the
-- talent exists there (code reads `talent.<key>.rank`; Setup is setup_talent), else the snake_case of the node's name.
spec:RegisterGear("bonescythe", unpack(BONESCYTHE))

spec:RegisterTalents({
    -- Assassination (tree 1)
    improved_gouge = { 1, 13741, 3 },
    remorseless_attacks = { 1, 14144, 2 },
    malice = { 1, 14138, 5 },
    ruthlessness = { 1, 14156, 3 },
    improved_expose_armor = { 1, 14168, 2 },
    improved_slice_and_dice = { 1, 14165, 3 },
    vigor = { 1, 14983, 2 },
    blood_splatter = { 1, 1329256, 1 },
    lethality = { 1, 14128, 2 },
    vile_poisons = { 1, 16513, 5 },
    cold_blood = { 1, 14177, 1 },
    improved_poisons = { 1, 14113, 5 },
    relentless_strikes = { 1, 14179, 5 },
    venom = { 1, 1329328, 1 }, -- Shank's 6 s poison bonus
    improved_kidney_shot = { 1, 14174, 2 },
    seal_fate = { 1, 14186, 3 },
    mutilate = { 1, 399956, 1 },
    -- Combat (tree 2)
    coup_de_grace = { 2, 14162, 3 },
    efficient_strikes = { 2, 13732, 2 },
    lightning_reflexes = { 2, 13712, 5 },
    puncturing_wounds = { 2, 1224716, 3 },
    deflection = { 2, 13713, 3 },
    precision = { 2, 13705, 3 },
    improved_sprint = { 2, 13743, 2 },
    endurance = { 2, 13742, 2 },
    riposte = { 2, 14251, 1 },
    composure = { 2, 1329265, 2 },
    improved_kick = { 2, 13754, 2 },
    flawless_execution = { 2, 1310711, 1 },
    weapon_expertise = { 2, 30919, 2 },
    aggression = { 2, 18427, 3 },
    dual_wield_specialization = { 2, 13715, 2 },
    blade_flurry = { 2, 13877, 1 },
    hack_and_slash_3 = { 2, 13960, 5 },
    flash_of_steel = { 2, 1329284, 5 }, -- Shank: +3 energy and -0.4 s cooldown a rank
    adrenaline_rush = { 2, 13750, 1 },
    -- Subtlety (tree 3)
    setup_talent = { 3, 13983, 3 },
    master_of_deception = { 3, 13958, 3 },
    opportunity = { 3, 14057, 5 },
    dirty_deeds = { 3, 14082, 2 },
    camouflage = { 3, 13975, 3 },
    improved_ambush = { 3, 14079, 3 },
    dirty_tricks = { 3, 1224782, 2 },
    initiative = { 3, 13976, 3 },
    premeditation = { 3, 14183, 1 },
    serrated_blades = { 3, 14171, 3 },
    elusiveness = { 3, 13981, 2 },
    ghostly_strike = { 3, 14278, 1 },
    quick_getaway = { 3, 1310728, 2 },
    heightened_senses = { 3, 30894, 2 },
    preparation = { 3, 14185, 1 },
    hemorrhage = { 3, 16511, 1 },
    boot_knife = { 3, 1329286, 5 }, -- Shank's chance of 2 combo points (20% a rank): the certain 5/5 part only
    death_mark = { 3, 1316709, 1 },
})

spec:RegisterAuras({
    -- The poisons (id-less): up while either weapon carries one of the ranks' enchant IDs (DB2 70707, Effect 360's misc
    -- value, lowest rank first), read from the client; 30 minutes (the effect's 1800 s; in-game check L37).
    instant_poison = { enchants = { 323, 324, 325, 623, 624, 625 }, duration = 1800, max_stack = 1 },
    deadly_poison = { enchants = { 7, 8, 626, 627, 2630 }, duration = 1800, max_stack = 1 },
    crippling_poison = { enchants = { 22, 603 }, duration = 1800, max_stack = 1 },
    mind_numbing_poison = { enchants = { 35, 23, 643 }, duration = 1800, max_stack = 1 },
    wound_poison = { enchants = { 703, 704, 705, 706 }, duration = 1800, max_stack = 1 },
    adrenaline_rush = {
        id = 13750,
        duration = 15,
        max_stack = 1,
    },
    -- Remorseless (14143, the talent 14144's buff: 20 s, one charge, +40% crit on the strikes the pin's mask names): a
    -- kill opens it and no event here ties a death to our kill, so only a client or Cooldown Manager read shows it.
    remorseless = {
        reapplies = true, -- L451: it comes back on its own
        id = 14143,
        copy = { 14144 }, -- the Cooldown Manager's entry links the talent's id
        duration = 20,
        max_stack = 1,
    },
    -- Slice and Dice (5171) and Blade Flurry (13877) each give +20% melee haste (A_MOD_MELEE_HASTE_3, pin spell rows):
    -- unmodelled: the core's aura field `swingHaste` (C5) would rescale the swing clock, not set here yet (attack speed
    -- is secret in combat).
    blade_flurry = {
        id = 13877,
        duration = 15,
        max_stack = 1,
    },
    -- One charge: the next Sinister Strike, Backstab, Ambush, Eviscerate or Mutilate crits (its cast takes it).
    cold_blood = {
        id = 14177,
        duration = 3600,
        max_stack = 1,
    },
    -- Death Mark (rank 4 1325758, 6 s): the mark's payout lands when it ends.
    death_mark = {
        id = 1325758,
        copy = { 1316709, 1325756, 1325757 },
        duration = 6,
        max_stack = 1,
    },
    expose_armor = {
        id = 8647,
        copy = rest(EXPOSE_ARMOR),
        duration = 30,
        max_stack = 1,
    },
    garrote = {
        id = 703,
        copy = rest(GARROTE),
        duration = 18,
        tick_time = 3,
        max_stack = 1,
    },
    ghostly_strike = {
        id = 14278,
        duration = 7,
        max_stack = 1,
    },
    -- Boot Knife's buff (1329285, build 71309 hotfix): Shank's proc gives the next finisher -10 energy (the cost mod below).
    boot_knife = {
        id = 1329285,
        duration = 10,
        max_stack = 1,
    },
    -- The next Ambush or Garrote needs no Stealth (1329326, 7 s, one charge): Ghostly Strike's landing gives it, either
    -- cast takes it (wowsims talents_subtlety.go). From our cast's `now`, as the strike's own buff.
    ghostly_strike_next = {
        id = 1329326,
        duration = 7,
        max_stack = 1,
    },
    hemorrhage = {
        id = 16511,
        duration = 15,
        max_stack = 1,
    },
    rupture = {
        id = 1943,
        copy = rest(RUPTURE),
        duration = 16,
        tick_time = 2,
        max_stack = 1,
    },
    slice_and_dice = {
        id = 5171,
        copy = { 6774 },
        duration = 21,
        max_stack = 1,
    },
    -- Until cancelled (DB2 -1); the IsStealthed read puts it up or down (Sources/Forms.lua, C5).
    stealth = {
        id = 1784,
        copy = rest(STEALTH),
        duration = 3600,
        max_stack = 1,
        isStealthed = true,
    },
    vanish = {
        id = 11327,
        copy = { 11329, 1856, 1857 }, -- the Cooldown Manager's Vanish entries link the spell ids 1856 and 1857
        duration = 10,
        max_stack = 1,
        isStealthed = true,
    },
    -- Poised (passive 1328825, buff 1328826; wowsims poised.go): out of combat at full energy the next Ambush, Backstab,
    -- Blade Flurry, Eviscerate, Expose Armor, Garrote, Ghostly Strike, Hemorrhage, Kick, Mutilate, Riposte, Rupture,
    -- Sinister Strike or Slice and Dice costs 10 less (the cost modifier below; Composure adds to it in `spend`). One
    -- charge. Read from the client out of combat (the player aura walk), carried by the belief in combat. Not yet
    -- checked in game (the Druid's Poised is the same shape).
    poised = {
        id = 1328826,
        duration = 3600,
        max_stack = 1,
    },
    -- Sprint (2983, ranks 8696 and 11305; the buff is the spell) and Evasion (5277): 15 s, off the GCD.
    sprint = {
        id = 2983,
        copy = { 8696, 11305 },
        duration = 15,
        max_stack = 1,
    },
    evasion = {
        id = 5277,
        duration = 15,
        max_stack = 1,
    },
    -- Auras the Cooldown Manager's buff entries link (cdm fixture, the owner's export): the abilities' own ids and
    -- Forever's debuff ids, every rank. Effects on the target or no stated effect: durations are the DB2's, nothing reads them.
    distract = { id = 1725, duration = 10, max_stack = 1 },
    feint = { id = 1966, copy = { 6768, 8637, 11303, 25302 }, duration = 1, max_stack = 1 },
    cheap_shot = { id = 1833, duration = 4, max_stack = 1 },
    blind = { id = 1324477, copy = { 2094 }, duration = 10, max_stack = 1 },
    gouge = { id = 1324481, copy = { 1776, 1777, 8629, 11285, 11286 }, duration = 4, max_stack = 1 },
    kidney_shot = { id = 1324474, copy = { 1324475, 408, 8643 }, duration = 6, max_stack = 1 },
    sap = { id = 1324482, copy = { 1324483, 1324484 }, duration = 45, max_stack = 1 },
    silenced_kick = { id = 1324485, duration = 3, max_stack = 1 },
    -- Venom (talent 1329328): Shank gives +30% poison damage for 6 s.
    venom = {
        id = 1310703,
        duration = 6,
        max_stack = 1,
    },
})

-- Poised's discount: aura 107 misc 14 -10 flat Energy on the class mask {255727518, 2099456, 67108864} against
-- SpellClassSet 8, read off the pin's class flags (the kit's rank-1 IDs, the ranks through each ability's `copy`;
-- Shank, Death Mark, Vanish and Premeditation are not in it); one charge.
spec:RegisterCostMod({
    aura = "poised",
    flat = -10,
    charges = 1,
    -- ... and Feint, Gouge, Kidney Shot, Cheap Shot, Sap, Blind and Distract (mask bits 27, 3, 21, 10, 7, 24, 12)
    spells = {
        8676,
        53,
        13877,
        2098,
        8647,
        703,
        14278,
        16511,
        1766,
        399956,
        14251,
        1943,
        1752,
        5171,
        1966,
        1776,
        408,
        1833,
        6770,
        2094,
        1725,
    },
})

-- Boot Knife's discount (1329285 effect 3, build 71309 hotfix; wowsims 2ba0dc8425 shank.go, EV-0263): aura 107 misc 14
-- -10 flat Energy on the class mask {0: 0x3E0000, 2: 4} (Eviscerate, Slice and Dice, Expose Armor, Rupture, Kidney Shot,
-- Death Mark); one charge, spent by the finisher's cast, landed or not.
spec:RegisterCostMod({
    aura = "boot_knife",
    flat = -10,
    charges = 1,
    spells = { 2098, 5171, 8647, 1943, 408, 1316709 },
})

-- Stealth by kind (Hekili's Classic table, Forever's two auras): the APLs and Hekili's keybinding order read `.all`.
spec:RegisterStateTable(
    "stealthed",
    setmetatable({}, {
        __index = function(_, k)
            if k == "all" or k == "rogue" then
                return buff.stealth.up or buff.vanish.up
            elseif k == "remains" or k == "all_remains" or k == "rogue_remains" then
                return max(buff.stealth.remains, buff.vanish.remains)
            end
            return false
        end,
    })
)

-- An ability that starts combat breaks Stealth and Vanish in the sim (Hekili's Classic hook); Stealth's 10 s cooldown
-- starts then. Our casts' `now` write the same in the belief.
spec:RegisterHook("runHandler", function(key)
    local a = class.abilities[key]
    if (not a or a.startsCombat) and (buff.stealth.up or buff.vanish.up) then
        if buff.stealth.up then
            setCooldown("stealth", 10 - 2 * talent.camouflage.rank)
        end
        removeBuff("stealth")
        removeBuff("vanish")
    end
end)

-- Riposte's window (L138; the Forever client answers Riposte as usable only inside the 5 s a parry opens): the client's
-- usability flip is the evaluator, its false->true edge opens the window, the flip back (Riposte cast, or the 5 s)
-- closes it. The belief owns the span, so it forecasts and survives a rebuild; a yes held past the 5 s (a second parry
-- the client counts) opens it again, unless our cast spent it (`reopen`, L138). (Runs in the belief's `now` context.)
local function riposteUsable()
    local r = knownRank(RIPOSTE)
    if r == 0 then
        return false
    end
    local usable, noMana = IsSpellUsable(RIPOSTE[r])
    return usable == true or noMana == true
end
spec:RegisterWindow("riposte", {
    evaluator = riposteUsable,
    duration = 5,
    close_on_false = true,
    reopen = true,
})

-- A finisher needs a combo point (its `usable`; with `ladder = false` its short answers are no energy rungs, C9).
local function finisherUsable()
    return combo_points.current > 0, "requires combo points"
end

-- A poison reminder (C4): the best of `items` in the bags, offered while one is there; its use (a 3 s cast, DB2) puts
-- its own aura `key` and the pseudo-aura `slot` names up for 30 minutes in the sim. The belief has no `now` for it (an
-- id-less item use never reaches Build(def)): it reads the client (Sources/Enchants.lua), in combat too. Upstream
-- retail's `essential` and `nobuff`: a precombat line is prompted in combat while the poison is down. Under the Potions
-- toggle: a buff consumable (user ruling 2026-10-21, as the shared mana and energy ones); with Potions off the
-- reminder is skipped.
local function poison(name, items, slot, key)
    local function best()
        for i = 1, #items do
            if GetItemCount(items[i]) > 0 then
                return items[i], true
            end
        end
        return items[#items], false
    end
    return {
        name = name,
        cast = 3,
        cooldown = 0,
        gcd = "off",

        item = best,
        items = items,
        bagItem = true,

        startsCombat = false,
        toggle = "potions",
        essential = true,
        nobuff = key,

        usable = function()
            local _, have = best()
            return have, "none in the bags"
        end,

        handler = function()
            applyBuff(key, 1800)
            applyBuff(slot, 1800)
        end,
    }
end

-- Preparation's reset set (owner, ledger L854: Forever's Preparation finishes the cooldown of every other Rogue
-- ability, as the Classic tooltip says; wowsims's list is narrower): every Rogue ability this file registers with a
-- cooldown, from the two Rogue tables below (not the poisons, racials or items, registered elsewhere). Load time only.
local PREPARATION_RESETS = {}
local function rogue(abilities)
    for key, a in pairs(abilities) do
        if key ~= "preparation" and a.cooldown ~= 0 then
            PREPARATION_RESETS[#PREPARATION_RESETS + 1] = key
        end
    end
    table.sort(PREPARATION_RESETS)
    return abilities
end

spec:RegisterAbilities(rogue({
    adrenaline_rush = {
        id = 13750,
        cast = 0,
        cooldown = 300,
        gcd = "totem",

        startsCombat = false,
        known = knows(ADRENALINE_RUSH),
        toggle = "cooldowns",

        now = function()
            applyBuff("adrenaline_rush")
        end,

        handler = function()
            applyBuff("adrenaline_rush")
        end,
    },

    ambush = {
        id = 8676,
        copy = rest(AMBUSH),
        cast = 0,
        cooldown = 0,
        gcd = "totem",

        spend = function()
            return poised(buff, talent, 60)
        end,
        spendType = "energy",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims ambush.go; DB2 Discount Power On Miss
        known = knows(AMBUSH),

        -- In Stealth or Vanish, or after a Ghostly Strike; a dagger and being behind are the player's (settings).
        usable = function()
            return buff.stealth.up or buff.vanish.up or buff.ghostly_strike_next.up, "requires stealth"
        end,

        now = function()
            removeBuff("stealth")
            removeBuff("vanish")
            removeBuff("ghostly_strike_next")
            removeBuff("cold_blood")
            gain(1, "combo_points")
        end,

        handler = function()
            removeBuff("ghostly_strike_next")
            removeBuff("cold_blood")
            gain(1, "combo_points")
        end,
    },

    backstab = {
        id = 53,
        copy = rest(BACKSTAB),
        cast = 0,
        cooldown = 0,
        gcd = "totem",

        spend = function()
            return poised(buff, talent, 60)
        end,
        spendType = "energy",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims backstab.go; DB2 Discount Power On Miss
        known = knows(BACKSTAB),

        now = function()
            removeBuff("cold_blood")
            gain(1, "combo_points")
            headRush(set_bonus, mayGain)
        end,

        handler = function()
            removeBuff("cold_blood")
            gain(1, "combo_points")
        end,
    },

    blade_flurry = {
        id = 13877,
        cast = 0,
        cooldown = 120,
        gcd = "totem",

        spend = function()
            return poised(buff, talent, 25)
        end,
        spendType = "energy",

        startsCombat = false,
        known = knows(BLADE_FLURRY),
        toggle = "cooldowns",

        now = function()
            applyBuff("blade_flurry")
        end,

        handler = function()
            applyBuff("blade_flurry")
        end,
    },

    cold_blood = {
        id = 14177,
        cast = 0,
        cooldown = 180,
        cooldownAfter = "cold_blood", -- cooldown on event (attribute 0x02000000): it starts when the aura ends
        gcd = "off",

        startsCombat = false,
        known = knows(COLD_BLOOD),
        toggle = "cooldowns",

        now = function()
            applyBuff("cold_blood")
        end,

        handler = function()
            applyBuff("cold_blood")
        end,
    },

    eviscerate = {
        id = 2098,
        copy = rest(EVISCERATE),
        cast = 0,
        cooldown = 0,
        gcd = "totem",

        spend = function()
            return poised(buff, talent, max(0, 35 - 15 * talent.flawless_execution.rank)) -- 1310711's -15 (4b0030a44b; the log's 20)
        end,
        spendType = "energy",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims eviscerate.go; DB2 Discount Power On Miss
        known = knows(EVISCERATE),
        ladder = false, -- a finisher: an answer short of energy may be short of combo points (C9)
        usable = finisherUsable,

        now = function()
            removeBuff("cold_blood")
            relentless(talent, combo_points.current, gain, mayGain)
            spend(combo_points.current, "combo_points") -- the spend fact: the points go only with a landing
        end,

        handler = function()
            removeBuff("cold_blood")
            relentless(talent, combo_points.current, gain)
            spend(combo_points.current, "combo_points")
        end,
    },

    expose_armor = {
        id = 8647,
        expects = "debuff", -- no damage (DB2, wowsims): its ticket takes its own avoid only
        copy = rest(EXPOSE_ARMOR),
        cast = 0,
        cooldown = 0,
        gcd = "totem",

        spend = function()
            return poised(buff, talent, max(0, 25 - IMPROVED_EXPOSE_ARMOR[talent.improved_expose_armor.rank])) -- the curve {-5, -10}
        end,
        spendType = "energy",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims expose_armor.go; DB2 Discount Power On Miss
        known = knows(EXPOSE_ARMOR),
        ladder = false,
        usable = finisherUsable,

        now = function()
            applyDebuff("target", "expose_armor")
            relentless(talent, combo_points.current, gain, mayGain)
            spend(combo_points.current, "combo_points") -- the spend fact: the points go only with a landing
        end,

        handler = function()
            applyDebuff("target", "expose_armor")
            relentless(talent, combo_points.current, gain)
            spend(combo_points.current, "combo_points")
        end,
    },

    garrote = {
        id = 703,
        copy = rest(GARROTE),
        cast = 0,
        cooldown = 0,
        gcd = "totem",

        spend = function() -- Dirty Deeds (14082: aura 107 misc 14 -20, the talent's whole)
            return poised(buff, talent, max(0, 50 - 10 * talent.dirty_deeds.rank))
        end,
        spendType = "energy",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims garrote.go; DB2 Discount Power On Miss
        known = knows(GARROTE),
        missable = true,

        usable = function()
            return buff.stealth.up or buff.vanish.up or buff.ghostly_strike_next.up, "requires stealth"
        end,

        now = function()
            removeBuff("stealth")
            removeBuff("vanish")
            removeBuff("ghostly_strike_next")
            applyDebuff("target", "garrote", 18 + 9 * talent.blood_splatter.rank)
            gain(1, "combo_points")
        end,

        handler = function()
            removeBuff("ghostly_strike_next")
            applyDebuff("target", "garrote", 18 + 9 * talent.blood_splatter.rank)
            gain(1, "combo_points")
        end,
    },

    ghostly_strike = {
        id = 14278,
        cast = 0,
        cooldown = 20,
        gcd = "totem",

        spend = function()
            return poised(buff, talent, 40)
        end,
        spendType = "energy",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims talents_subtlety.go; DB2 Discount Power On Miss
        known = knows(GHOSTLY_STRIKE),

        now = function()
            applyBuff("ghostly_strike")
            applyBuff("ghostly_strike_next")
            gain(1, "combo_points")
        end,
        onAvoid = function() -- the next-Garrote buff is the landing's: a dodge, parry or miss gives none
            removeBuff("ghostly_strike_next")
        end,

        handler = function()
            applyBuff("ghostly_strike")
            applyBuff("ghostly_strike_next")
            gain(1, "combo_points")
        end,
    },

    hemorrhage = {
        id = 16511,
        cast = 0,
        cooldown = 0,
        gcd = "totem",

        spend = function()
            return poised(buff, talent, max(0, 35 - EFFICIENT_STRIKES[talent.efficient_strikes.rank])) -- the log's 30 at rank 2
        end,
        spendType = "energy",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims talents_subtlety.go; DB2 Discount Power On Miss
        known = knows(HEMORRHAGE),
        missable = true,

        now = function()
            applyDebuff("target", "hemorrhage")
            gain(1, "combo_points")
            headRush(set_bonus, mayGain)
        end,

        handler = function()
            applyDebuff("target", "hemorrhage")
            gain(1, "combo_points")
        end,
    },

    kick = {
        id = 1766,
        copy = rest(KICK),
        cast = 0,
        cooldown = 10,
        gcd = "totem",

        spend = function()
            return poised(buff, talent, 25)
        end,
        spendType = "energy",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims kick.go; DB2 Discount Power On Miss
        known = knows(KICK),
        toggle = "interrupts",
        debuff = "casting",
        readyTime = state.timeToInterrupt,

        handler = function()
            interrupt()
        end,
    },

    -- Combat talent (DB2 14251: 10 energy, 6 s cooldown, off the global cooldown, 5 yd, a strike that also disarms for
    -- 6 s). Usable only in the 5 s window after a parry (window.riposte, from the client's usability answer). On the
    -- Combat priority, in the window (owner R70).
    riposte = {
        id = 14251,
        cast = 0,
        cooldown = 6,
        gcd = "off",

        spend = function()
            return poised(buff, talent, 10)
        end,
        spendType = "energy",

        startsCombat = true,
        known = knows(RIPOSTE),
        usable = function()
            return window.riposte.up, "needs a parry in the last 5 s"
        end,

        now = function()
            closeWindow("riposte")
        end,

        handler = function()
            closeWindow("riposte")
        end,
    },

    -- Both hands; +2 combo points (one effect).
    mutilate = {
        id = 399956,
        copy = rest(MUTILATE),
        cast = 0,
        cooldown = 0,
        gcd = "totem",

        spend = function()
            return poised(buff, talent, 60)
        end,
        spendType = "energy",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims talents_assassination.go; DB2 Discount Power On Miss
        known = knows(MUTILATE),

        now = function()
            removeBuff("cold_blood")
            gain(2, "combo_points")
        end,

        handler = function()
            removeBuff("cold_blood")
            gain(2, "combo_points")
        end,
    },

    -- +2 combo points (14183 effect 30 base 2); its 20 s hold of them is unmodelled. Whether it needs Stealth on
    -- Forever is checkpoint Q14 (wowsims casts it in and out of stealth).
    premeditation = {
        id = 14183,
        cast = 0,
        cooldown = 120,
        gcd = "off",

        startsCombat = false,
        known = knows(PREMEDITATION),
        toggle = "cooldowns",

        -- the belief books the +2 at the cast (it opens no ticket: a builder's point fact must not read them as its own)
        now = function()
            gain(2, "combo_points")
        end,

        handler = function()
            gain(2, "combo_points")
        end,
    },

    -- Finishes the cooldowns of every other Rogue ability (PREPARATION_RESETS, above; owner, ledger L854). `resets`
    -- names the set for the harness world.
    preparation = {
        id = 14185,
        cast = 0,
        cooldown = 600,
        gcd = "totem",

        startsCombat = false,
        known = knows(PREPARATION),
        toggle = "cooldowns",
        resets = PREPARATION_RESETS,

        now = function()
            for i = 1, #PREPARATION_RESETS do
                setCooldown(PREPARATION_RESETS[i], 0)
            end
        end,

        handler = function()
            for i = 1, #PREPARATION_RESETS do
                setCooldown(PREPARATION_RESETS[i], 0)
            end
        end,
    },

    rupture = {
        id = 1943,
        copy = rest(RUPTURE),
        cast = 0,
        cooldown = 0,
        gcd = "totem",

        spend = function()
            return poised(buff, talent, 25)
        end,
        spendType = "energy",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims rupture.go; DB2 Discount Power On Miss
        known = knows(RUPTURE),
        missable = true,
        ladder = false,
        usable = finisherUsable,

        now = function()
            applyDebuff("target", "rupture", 6 + 2 * combo_points.current + 6 * talent.blood_splatter.rank)
            relentless(talent, combo_points.current, gain, mayGain)
            spend(combo_points.current, "combo_points") -- the spend fact: the points go only with a landing
        end,

        handler = function()
            applyDebuff("target", "rupture", 6 + 2 * combo_points.current + 6 * talent.blood_splatter.rank)
            relentless(talent, combo_points.current, gain)
            spend(combo_points.current, "combo_points")
        end,
    },

    sinister_strike = {
        id = 1752,
        copy = rest(SINISTER_STRIKE),
        cast = 0,
        cooldown = 0,
        gcd = "totem",

        spend = function()
            return poised(buff, talent, max(0, 45 - EFFICIENT_STRIKES[talent.efficient_strikes.rank]))
        end,
        spendType = "energy",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims sinister_strike.go; DB2 Discount Power On Miss
        known = knows(SINISTER_STRIKE),

        now = function()
            removeBuff("cold_blood")
            gain(1, "combo_points")
            headRush(set_bonus, mayGain)
        end,

        handler = function()
            removeBuff("cold_blood")
            gain(1, "combo_points")
        end,
    },

    slice_and_dice = {
        id = 5171,
        copy = { 6774 },
        cast = 0,
        cooldown = 0,
        gcd = "totem",

        spend = function()
            return poised(buff, talent, 25)
        end,
        spendType = "energy",

        startsCombat = false,
        known = knows(SLICE_AND_DICE),
        ladder = false,
        usable = finisherUsable,

        -- Replaces the running one (checkpoint Q8).
        now = function()
            applyBuff("slice_and_dice", sndDuration(combo_points.current, talent.improved_slice_and_dice.rank))
            relentless(talent, combo_points.current, gain, mayGain)
        end,

        handler = function()
            applyBuff("slice_and_dice", sndDuration(combo_points.current, talent.improved_slice_and_dice.rank))
            relentless(talent, combo_points.current, gain)
            spend(combo_points.current, "combo_points")
        end,
    },

    stealth = {
        id = 1784,
        copy = rest(STEALTH),
        cast = 0,
        cooldown = function()
            return 10 - 2 * talent.camouflage.rank -- Camouflage 13975's second effect: -2 / -4 / -6 s on Stealth's mask
        end,
        cooldownAfter = "stealth", -- cooldown on event (attribute 0x02000000): it starts when the aura ends
        gcd = "off",

        startsCombat = false,
        known = knows(STEALTH),
        nobuff = "stealth",

        usable = function()
            return combat == 0, "cannot be in combat"
        end,

        now = function()
            applyBuff("stealth")
        end,

        handler = function()
            applyBuff("stealth")
        end,
    },

    vanish = {
        id = 1856,
        copy = rest(VANISH),
        cast = 0,
        cooldown = function()
            return 300 - 45 * talent.elusiveness.rank -- Elusiveness 13981: -45 / -90 s, on Vanish and Blind
        end,
        gcd = "off",

        startsCombat = false,
        known = knows(VANISH),
        toggle = "cooldowns",

        now = function()
            applyBuff("vanish")
        end,

        handler = function()
            applyBuff("vanish")
        end,
    },

    -- Forever-only (levels 24 and 44, 5 energy, 10 s): an off-hand strike that gives 15 (rank 1) or 25 (rank 2) energy
    -- and 3 more a Flash of Steel rank, which also shortens its cooldown 0.4 s a rank; with Venom it gives the poison
    -- bonus. No combo point of its own (wowsims's Shank is no builder); Boot Knife at 5/5 gives 2 for certain (the log:
    -- 17 of 17 Shanks), ranks 1-4 are a chance that is not modelled.
    shank = {
        id = 1329283,
        copy = { 1329549 },
        cast = 0,
        cooldown = function()
            return 10 - 0.4 * talent.flash_of_steel.rank
        end,
        gcd = "totem",

        spend = 5,
        spendType = "energy",

        startsCombat = true,
        known = knows(SHANK),

        now = function()
            gain((knownRank(SHANK) >= 2 and 25 or 15) + 3 * talent.flash_of_steel.rank, "energy")
            if talent.venom.enabled then
                applyBuff("venom")
            end
            if talent.boot_knife.rank >= 5 then
                gain(2, "combo_points")
                applyBuff("boot_knife")
            end
        end,

        handler = function()
            gain((knownRank(SHANK) >= 2 and 25 or 15) + 3 * talent.flash_of_steel.rank, "energy")
            if talent.venom.enabled then
                applyBuff("venom")
            end
            if talent.boot_knife.rank >= 5 then
                gain(2, "combo_points")
                applyBuff("boot_knife")
            end
        end,
    },

    -- Subtlety's finisher (talent, levels 40/48/56/60: 25 energy, 1 combo point at least, 10 s): a 6 s mark that deals a
    -- share of what the rogue deals the target when it ends (the payout is not modelled).
    death_mark = {
        id = 1316709,
        copy = rest(DEATH_MARK),
        cast = 0,
        cooldown = 10,
        gcd = "totem",

        spend = 25,
        spendType = "energy",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims death_mark.go IssueRefund on a miss
        known = knows(DEATH_MARK),
        missable = true,
        ladder = false,
        usable = finisherUsable,

        now = function()
            applyDebuff("target", "death_mark")
            relentless(talent, combo_points.current, gain, mayGain)
            spend(combo_points.current, "combo_points") -- the spend fact: the points go only with a landing
        end,

        handler = function()
            applyDebuff("target", "death_mark")
            relentless(talent, combo_points.current, gain)
            spend(combo_points.current, "combo_points")
        end,
    },
}))

-- The manual-press abilities (registered so a press costs what it costs and starts its cooldown; no priority
-- recommends them; costs, cooldowns and GCDs from the pin's spells_auto_gen.go). The ones that strike break Stealth and
-- Vanish as the opener does.
local FEINT = { 1966, 6768, 8637, 11303, 25302 }
local GOUGE = { 1776, 1777, 8629, 11285, 11286 }
local KIDNEY_SHOT = { 408, 8643 }
local CHEAP_SHOT = { 1833 }
local SAP = { 6770, 2070, 11297 }
local BLIND = { 2094 }
local EVASION = { 5277 }
local SPRINT = { 2983, 8696, 11305 }
local DISTRACT = { 1725 }
local REDIRECT = { 438040 } -- unverified on Forever: `known` hides it where the spellbook has no such spell

spec:RegisterAbilities(rogue({
    -- 20 energy, 10 s; wowsims refunds a dodged or parried one (feint.go).
    feint = {
        id = 1966,
        copy = rest(FEINT),
        cast = 0,
        cooldown = 10,
        gcd = "totem",

        spend = function()
            return poised(buff, talent, 20)
        end,
        spendType = "energy",

        startsCombat = true,
        refundOnAvoid = true,
        known = knows(FEINT),

        now = function()
            removeBuff("stealth")
            removeBuff("vanish")
        end,
    },

    -- 45 energy, 10 s, +1 combo point (the pin's Energize effect).
    gouge = {
        id = 1776,
        copy = rest(GOUGE),
        cast = 0,
        cooldown = 10,
        gcd = "totem",

        spend = function()
            return poised(buff, talent, 45)
        end,
        spendType = "energy",

        startsCombat = true,
        known = knows(GOUGE),

        -- (L1832 review M7) its point is the handler's only: no `now` gain, so no point fact (the rows decide its
        -- avoid; it refunds nothing); wowsims has no cast for it, so no parity gap
        now = function()
            removeBuff("stealth")
            removeBuff("vanish")
        end,

        handler = function()
            gain(1, "combo_points")
        end,
    },

    -- A finisher: 25 energy and every combo point, 20 s; in Relentless Strikes's mask.
    kidney_shot = {
        id = 408,
        copy = rest(KIDNEY_SHOT),
        cast = 0,
        cooldown = 20,
        gcd = "totem",

        spend = function()
            return poised(buff, talent, 25)
        end,
        spendType = "energy",

        startsCombat = true,
        known = knows(KIDNEY_SHOT),
        ladder = false,
        usable = finisherUsable,

        now = function()
            removeBuff("stealth")
            removeBuff("vanish")
            relentless(talent, combo_points.current, gain, mayGain)
        end,

        handler = function()
            relentless(talent, combo_points.current, gain)
            spend(combo_points.current, "combo_points")
        end,
    },

    -- The Stealth opener: 60 energy (Dirty Deeds -10 a rank), +2 combo points.
    cheap_shot = {
        id = 1833,
        cast = 0,
        cooldown = 0,
        gcd = "totem",

        spend = function()
            return poised(buff, talent, max(0, 60 - 10 * talent.dirty_deeds.rank))
        end,
        spendType = "energy",

        startsCombat = true,
        known = knows(CHEAP_SHOT),

        usable = function()
            return buff.stealth.up or buff.vanish.up, "requires stealth"
        end,

        -- (L1832 review M7) as Gouge: its points are the handler's only, no point fact; wowsims has no cast for it
        now = function()
            removeBuff("stealth")
            removeBuff("vanish")
        end,

        handler = function()
            gain(2, "combo_points")
        end,
    },

    -- 65 energy (Dirty Tricks -25% a rank), from Stealth.
    sap = {
        id = 6770,
        copy = rest(SAP),
        cast = 0,
        cooldown = 0,
        gcd = "totem",

        spend = function()
            return poised(buff, talent, 65, 1 - 0.25 * talent.dirty_tricks.rank)
        end,
        spendType = "energy",

        startsCombat = true,
        known = knows(SAP),

        usable = function()
            return buff.stealth.up or buff.vanish.up, "requires stealth"
        end,

        now = function()
            removeBuff("stealth")
            removeBuff("vanish")
        end,
    },

    -- 30 energy (Dirty Tricks -25% a rank), 300 s (Elusiveness -45 s a rank); a Blinding Powder is the client's to check.
    blind = {
        id = 2094,
        cast = 0,
        cooldown = function()
            return 300 - 45 * talent.elusiveness.rank
        end,
        gcd = "totem",

        spend = function()
            return poised(buff, talent, 30, 1 - 0.25 * talent.dirty_tricks.rank)
        end,
        spendType = "energy",

        startsCombat = true,
        known = knows(BLIND),

        now = function()
            removeBuff("stealth")
            removeBuff("vanish")
        end,
    },

    -- 15 s, 300 s (Endurance -30% a rank), off the GCD; no energy.
    evasion = {
        id = 5277,
        cast = 0,
        cooldown = function()
            return 300 * (1 - 0.3 * talent.endurance.rank)
        end,
        gcd = "off",

        startsCombat = false,
        known = knows(EVASION),
        toggle = "defensives",

        now = function()
            applyBuff("evasion")
        end,

        handler = function()
            applyBuff("evasion")
        end,
    },

    sprint = {
        id = 2983,
        copy = rest(SPRINT),
        cast = 0,
        cooldown = function()
            return 300 * (1 - 0.3 * talent.endurance.rank)
        end,
        gcd = "off",

        startsCombat = false,
        known = knows(SPRINT),

        now = function()
            applyBuff("sprint")
        end,

        handler = function()
            applyBuff("sprint")
        end,
    },

    -- 30 energy, 30 s, a 1.5 s GCD; keeps Stealth.
    distract = {
        id = 1725,
        cast = 0,
        cooldown = 30,
        gcd = "spell",

        spend = function()
            return poised(buff, talent, 30)
        end,
        spendType = "energy",

        startsCombat = false,
        known = knows(DISTRACT),
    },

    -- 10 s, off the GCD, no energy; the points move to a new target, so the player's own count is unchanged.
    redirect = {
        id = 438040,
        cast = 0,
        cooldown = 10,
        gcd = "off",

        startsCombat = false,
        known = knows(REDIRECT),
    },
}))

-- The poison reminders (no wowsims.com list recommends them yet).
spec:RegisterAbilities({
    instant_poison = poison("Instant Poison", INSTANT_POISON, "main_hand_enchant", "instant_poison"),
    deadly_poison = poison("Deadly Poison", DEADLY_POISON, "off_hand_enchant", "deadly_poison"),
})

-- (L1808, owner "Setting per line") the health threshold of the packs' Evasion line (the recipes' `extra`, the
-- def-int-beyond-wowsims review's default, 50%): a 1-100 slider on every spec
spec:RegisterSetting("evasion_health", 50, spec:HealthOption("evasion"))
-- (X4) the defensive racials' thresholds: every pack's low-health line (translator rule 13, Protection Warrior's 50%),
-- every spec, shown to that race alone (L1839 (b), the race its `known` reads)
for _, r in ipairs({ { "stoneform", "dwarf" }, { "shatter_curse", "orc" } }) do
    local option = spec:HealthOption(r[1])
    option.hidden = function()
        return state.race[r[2]] ~= true
    end
    spec:RegisterSetting(r[1] .. "_health", 50, option)
end

-- BEGIN generated settings: `make wowsims-settings` writes these lines from tools/wowsims/settings/rogue.lua
-- (edit that file, not these lines; tests/Forever/settings_generated_spec.lua)
local SETTINGS_SECTIONS = {
    rotation = { name = L["Rotation"], desc = L["Which abilities the priority recommends."] },
}
spec:RegisterSetting("use_backstab", false, {
    type = "toggle",
    name = L["Use {spell:53}"],
    desc = L["Builds combo points with {spell:53}, keeps {spell:16511} on the target and spends 4 combo points on {spell:2098}, for a dagger in your main hand."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "backstab",
}, "combat", "assassination", "subtlety")
spec:RegisterSetting("use_expose_armor", false, {
    type = "toggle",
    name = L["Use {spell:8647}"],
    desc = L["Keeps {spell:8647} on the target and holds your other finishers while it needs refreshing, for when your raid assigns it to you."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "expose_armor",
}, "combat", "assassination", "subtlety")
spec:RegisterSetting("start_in_stealth", false, {
    type = "toggle",
    name = L["Start in {spell:1784}"],
    desc = L["Recommends {spell:1784} before the pull."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "stealth",
}, "combat", "assassination", "subtlety")
spec:RegisterSetting("use_ambush_opener", false, {
    type = "toggle",
    name = L["Use {spell:8676} Opener"],
    desc = L["Opens the fight with {spell:8676} when you start in {spell:1784}. While on, {spell:703} is suggested only if Use {spell:1856} for Damage is on too."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "ambush",
    advanced = true,
}, "combat", "assassination", "subtlety")
spec:RegisterSetting("use_vanish_for_damage", true, {
    type = "toggle",
    name = L["Use {spell:1856} for Damage"],
    desc = L["Recommends {spell:1856} during the fight, then {spell:703} from the {spell:1784} it gives, while {spell:703}'s effect is not on the target. Even when off, {spell:1856} follows a missed {spell:14278} if you have it."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "vanish",
    advanced = true,
}, "combat", "assassination", "subtlety")
spec:RegisterSetting("prio_slice_and_dice", false, {
    type = "toggle",
    name = L["Prioritise {spell:5171}"],
    desc = L["Refreshes {spell:5171} before your damage finishers."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "slice_and_dice",
    advanced = true,
}, "combat", "assassination", "subtlety")
spec:RegisterSetting("snd_minimum_energy", 0, {
    type = "range",
    name = L["{spell:5171} Minimum Energy"],
    desc = L["With {spell:1316709}, waits for this much energy before {spell:5171}. Helps on long fights, costs on short ones. The default matches the simulated rotation."],
    min = 0,
    max = 100,
    step = 5,
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "slice_and_dice",
    advanced = true,
    unit = "energy",
}, "combat", "assassination", "subtlety")
spec:RegisterSetting("snd_max_combo_points", 3, {
    type = "range",
    name = L["{spell:5171} Combo Point Cap"],
    desc = L["With {spell:1316709}, casts {spell:5171} at up to this many combo points. The default matches the simulated rotation."],
    min = 1,
    max = 5,
    step = 1,
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "slice_and_dice",
    advanced = true,
    unit = "combo_points",
}, "combat", "assassination", "subtlety")
spec:RegisterSetting("snd_only_with_bleeds_up", false, {
    type = "toggle",
    name = L["{spell:5171} Only With Bleeds"],
    desc = L["With {spell:1316709}, casts {spell:5171} only while {spell:703}, {spell:1316709} and {spell:1943} are all on the target. The default matches the simulated rotation."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "slice_and_dice",
    advanced = true,
}, "combat", "assassination", "subtlety")
spec:RegisterSetting("thistle_tea_during_death_mark", false, {
    type = "toggle",
    name = L["{item:7676} During {spell:1316709}"],
    desc = L["With {spell:1316709}, uses {item:7676} at 25 energy or less while {spell:1316709} is on the target and you have fewer than 3 combo points, in place of its usual timing. The default matches the simulated rotation."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    advanced = true,
}, "combat", "assassination", "subtlety")
spec:RegisterSetting("thistle_tea_only_during_eureka", false, {
    type = "toggle",
    name = L["{item:7676} Only During {spell:1259812}"],
    desc = L["With {spell:1259812}, uses {item:7676} only while {spell:1259812} is active. The default matches the simulated rotation."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    advanced = true,
}, "combat", "assassination", "subtlety")
spec:RegisterSetting("shank_energy_cap", 80, {
    type = "range",
    name = L["{spell:1329283} Energy Cap"],
    desc = L["Uses {spell:1329283} only at or below this much energy. 110 removes the cap. The default matches the simulated rotation."],
    min = 0,
    max = 110,
    step = 5,
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "shank",
    advanced = true,
    unit = "energy",
}, "combat", "assassination", "subtlety")
spec:RegisterSetting("cooldowns_without_snd_or_death_mark", false, {
    type = "toggle",
    name = L["No Wait for {spell:5171} or {spell:1316709}"],
    desc = L["Uses your trinkets, racial abilities and the other cooldowns the priority saves for {spell:5171} or {spell:1316709} as soon as they are ready. The default matches the simulated rotation."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    advanced = true,
}, "combat", "assassination", "subtlety")
spec:RegisterSetting("preparation_energy_cap", 75, {
    type = "range",
    name = L["{spell:14185} Energy Cap"],
    desc = L["Uses {spell:14185} only at or below this much energy. The default matches the simulated rotation."],
    min = 0,
    max = 100,
    step = 5,
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "preparation",
    advanced = true,
    unit = "energy",
}, "combat", "assassination", "subtlety")
spec:RegisterSetting("preparation_after_vanish", false, {
    type = "toggle",
    name = L["{spell:14185} After {spell:1856}"],
    desc = L["Also waits for {spell:1856} to be on cooldown before {spell:14185}. The default matches the simulated rotation."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "preparation",
    advanced = true,
}, "combat", "assassination", "subtlety")
-- END generated settings

-- The hand-built lists this file shipped before the wowsims.com packs: a saved choice of one falls back to the spec's
-- default.
spec:RetirePacks({ "Combat", "Assassination", "Subtlety" })

-- The three priorities, written by `make packs` (tools/make_pack.lua) from APLs/packs.lua and APLs/*.simc; edit those
-- and run it, never these blocks (tests/Forever/rogue_spec.lua checks they match). Pick one with
-- /hekili priority <name>.
spec:RegisterPack(
    "Combat (wowsims.com)",
    20261217004,
    [[Hekili:TZv6Unoos4Nf)hTwyA4C390nIdWEVZGD7DXMz)RvySOJ1AzjdDKUdGqE2xsrDqsZI6WYok9smyA4qkwSiRQ(4Hk9T4If)2I7Drj4fF9YZV8JxC5fF68ZVEX9jVSdV4(DOLBqpr(raAl5F)JHBFeL86dt)w43I92gpBz4wB6t9IFiYLkPht98t(LGfpQuOX7WlxC))(F(x)p)5VSmxwlUFTNRlM1aC8sG(4lV(qYA8Rpuu2zRcJWpJJE9bx8kuQp5X)9)R)(Rpqk(1hQeqQ3z0om(SOWNsXN5Ul(m0o)4ZkAZmYFm7)ghgy)bI0JqbX(en2L87qAV5f)6dix3WGFh5hBWVep71h(tOe0xuOft)h)YVreY6KKDXF5SZEYlzD6Juf)mPh1MitIQ95Zrl)4vxF5N)5ZrZiZFrHR88jZVOLjEHbXZ2fHztpZF0h5IDw5Ngf9YR)6E1)tZpJ87TyxVeeTQpKgJDcxTY5PLUZVqDdItWi)K1Ip6h8wnFYJPRwnRO6zP7SIXjjEbpftkdfL44f4uuzLGNJFgfVx)sf2AMu2ee(TaRI)y3YKBNxj0IM6SwuK5AyyaMmJTTDcQ6XvjQ1OKeCKZY0OyClfhFtuiswj5DAFg2Cnhq4KhZzx4(MZ2l)AjOOlOYKecGdI9Eg74LG3g3N(rHyu0zB8wUHkpId0t4KzlrX0wZ)elr((oS)0X3lo5duOM5BrEbjK)3b)9DHmlNqpZk2bfTLeYZjn02htJxtF8PtbDFTeefRjoH7Wb4iRepsVFUTfnCjKmjsudceej8dhKC7n289vKhrhsKDcwfUmnMnjsf4tVmZp8U5SwnROjeOH4eEr9ekkkKikUgpD6ey1mtOQNrbEKQiHaoUOTe8Ai13AIlopiVO)ib5cJiMG23BykrzkgbLTm3ZitH8SaE09NmkRNozyBPFebnGOMR7MFHD20eKpPOzpTMin)xiM6iVn4z4a0J(yxiLsV(lkQIwSmm03L8l5QJWi3xSTyGOI15eG)Ecv2ct2em5DOigSnBowt)A1q)Mnr74NmQkLUW6f7jCXALKTyL7l6LeH48OFyO7EYLRkjHYvZ(sKF5V9KPqLssvOUk5w5dYHJXzgCy17SeTR2lGSCqWM9m(SslS5tl7vxmkzTZwu0MY(mRCKeLUljnQ0Aw42vwi11WIlENxNqROlgXciQKg7p3BgPOyMAj6TLpd7Skn6ffH3taNUZ0yjYhccLl7IRTt11R6SXwvnRu4Sgj1Z1TJ1BaTYImx)8Sl4kNGLmb6HhEL2MdWPJYuy8IjBwjAdX7rXmDLFvP0ID(gzlQHPjoXbUouq2kh3SjLZuX(Eljl7qEaxYpk0NI64C0zdJSP9QzwABgZdtQgIpwLtPS8kJR4kN6sk7uk5AyMESGC4L33iWUfntH2sh6iytXA6LRhfgM4SjWBfzbBsL3n)MmOAUgSMRaR5sf1uTQNYTon)kLRgMR6CRdsbdhdJHwPRuO0sdhMSU6gujS9efLwJTwuA1Q5fpmYLmtrpmf2jkTC12kpdL1Y8NKRI3HsuV0kRk9tUAY2Wihnk(o5bGBkBpd22nOLR8EADItHyUTP(X2gq9flZ1lMzS43Q)NpxiYqQhYJr4mT3Co3(UufLdeUwHFH9tdWXKZrsgFfkje0MXzzS7S0UDpQEIxJAYSBaEfwG79JFRyv1uSt7kXPW)BkSVjNtfFDvcTpHcg36XUBTkmqq3XEE6etqHyqbTHd0KZiy0ycXh5H482Avx3Iw1od2zsJZc98rhOdEp9I7PtSXlES7fRBHkfOGflvXxd3IvkHnnXb22IrcANjoYJ3UP2MW3rE4Btlc1xNg28X8lU4AJpWO3hi)rvy9vjEL2NJS5zOTedTHW4HpY9WPjQvIp2jbRYnNS2y97MG7rDidmAsYuFn(wGVcx6rh5VKYlUXc(99cmU4A(L3qEgH)gURR9CetBbPSwOCAF(nC(AcVW5mPx4mxliAJOXB(LNlPV21VefHrvUilkH6rQohnYMcM5oCHrCLwgwmfSUQ8yrOkHGI9BJQMunMV4J0nILb)E83Bok3h(q9TSK8eQMpKFVtzkFVtQF1oxzlMnb86wyG)lLkiZYLPejRn2Bd64OhDutYHsXhHEZGgZ642SwJcKVkNkZ4DZV2I(MBZt7sAwY5Keso9g(25F0e3o6nWfRtlMpOvP2g9M2J35NNMYvlqvu7AmzDTO1ON4Z9pahKmnjUMYLwUB(v0KfzVSxd0tZAIUf)F3SVa7QD8TYh9nFCCmrDXltzISAA2eunQdQeVflHylv3YvLpW5qbqxKXLXMEHoIcG68lTRXFGcikrJ82Ulk8zSRJ8Sxr2(aTHwauj(07HiQTOV7W)yzAo5f3EPVtskEbEBt3wKQq6LXeHwMVDzAMS5qQg7g7KUttZRTeIhxdykOSCHtQzBbLR96sv9wECH2D4W9VvAdE2yepRoZ5vDZhQIUMFt13jXwYIx0V3TgwV)A6AFt7(RiO(GYCFzhkbjRDNE2lEjocP5lgH7ryF0i)WGMwPq7)oNyFrjcvyscG3bHN1oRWbK0COf84Bc(VpIwUjob9On0ZFv1mCvOnZicCgWQH5EF1o52vUsZ92(XjsdE57g3JpWCzTqJXrudoDMd5IJ72xbuPRo5qwnRkhzyzd8YyhEr8d9d8EGU9glLBk1QD7YSYH5AZoch)(e1x(J4xLd)civqRC3uu6oOV3zJjFKBYlnRSC6Gf7Q8Jpw92jG(UQNEuxDjRbHxpCNQ(XO7()NkQQCOWosWXEDXSj97YG4nHF6907e1giwxP)ltASsaJrNOgMaiGUFinIQQE8NMIwVDomSG5IsEhGrwEGiTBs6OcBmOaEvNVZa4za8maEgaVMohWe1B9dakumW1(9eYi3rAmyJgSX3aSrW3E3uvLAP(2wUl)(z1ZOtsrPgm5XoMCSxGxmLkN4UWUYPBXBSVIYc4GZkQ4h1ZWln5yqVnO3VfO3gu0rnk6mQ04yf058o7GhUF(n6FbLQJ1YAoE61FDX9pJJOKyRepht5X0ykDilPWKI(AoHlxSi(I)qjN)skIRJwC)YipcCOhAX9d5yQfdQfjK)7(ckswL(YLQj0kR1FgD(YR6ntISICamPN)6LatpvK8B36azUbM2fxb1f8e)Bh7gfCgmTRUULtECKcC3649ztyA3Eth6wVkUcU79SNmpdt78p2YoNwUebc3nnqHa4uJpbyLPmsmF)iYmX0w(ZsTS(zbd5QfVmDgZadCy8NUmCaPZ(mGAYO7xbGGJcHgt1HlohCeVFoyXtHXlUppjAZnRqM5INpVFKXs4hC6y74bKUJRvSIc5gduvug)bAyXucXHaWr)6cljRiP3guAsUN8KCpik5dKPKZngqi1C8JRKfqJg1ifkFu5q5JdjkFKyr5Jmnk3hEuUAdKddrkxjU2XKY5EJTDX8AQWsW5CcO1OwBAnllNRqTDzEafsRgPZ)aKmJZ1k51)R1IAbjQhaItf5N1k2pBWgp8NyURcnFUqEtiGwOk6BwyMPYpUSJ0rRUnWRUWeRBdmR7qtTUvo7TMBDZNkL3vwJUvMjp9C7C(SQ82p1Tz992IUzkU2)8s59qxoZLVcN0UuGjuznmQSgkvwdNkF8igA9md9jDG0kfUJxUxpVDV(E9EN673BWVGVUDdFsxXxEee0nJj1PcXsCw(gjp63q2J24mDQDMA754BAVXaggndcMHfWVXcC)Rc7MCO4sxo)UUt)Sde)ZA89p1((qxBIoGuqh2(EimtGZ(boc5hYbobnkgqgKGXnsqBVYkEFcXlTs7yktdh9QN0ABK1ABooOVo791x34SpYD2LVo0sN72SSxB5Z6dIqR))QOfH4f9Zhh9bDhvDtG(4oqVTzya8QA92VInD1dYV24LCQ9sA77EHjmb)dvDTs73r38n0wQMKCNnuMOGXDuG8RndkkGJKGLtQLdMLJT7gdAREqZ1EkfAFWCODpirBTSO9WrJ2zaFxw9ntZ7xQMNPPrnNgP2zA4sB1KP9PKnTpI0PTA(0wTpTKL3GMo2rtB7RlxijV4Xtheg32y3pX29RGE5(14hnMY(diHCBS)NA7VUexUkvjvsl39IxUFFsm3Vj7Z4iqn3MWRtz4v9hkaZRvmF8Vs(94Zf5P6(7Q8o0qA3Jdw7(nkAPT829qtC3dcZDFOu3ToU7gI8UbzV7osF3DJ)U7gbEpim4Tb27nb2tm(tc9totoGoVr9N)H4Etaib8JblGFyFm(C(KY0aUIpjQtbpG)wHpxPskErDdcvGBIZpLX50Oy5SWOmQT2nU5O28CQURufEN5kCqYcVAs4nJTWFZIh1SLHgp5b0eQvJmgELI3AkdVzT5ydIBaIg5arqziJ4h8AJxLvx5u8bKuXn(mNAFgOpNZ6l0s9Neg)krhtoh34rCQ9iGywJsRTyQ2WI8pfus(HT4vwteAw3y0SUYk5hMYBNPHmZAGnZKOZS3vVLzBiqbLo5mXXkbowgItZaI87jQKK62ayvtb2dlVM1OYBGuhyivOpU9YJN1QTKDCHygy8XUsI5hMYBWhn4Jg8X3V4JqSKgWHq6iHNlXLYVZqs7oPNFyQVbl1GLQblf(fGovvXAPa9M4aDPaxdm(4gg)AqoYrK(Vv(T68gXr6hgw5ad13tAs)Wgdg8EdEVzVZVxbDtYtgDA4lsjDExcblqJEj7Zd3Tlt3t2NDTHAyb1fZJ1ZUR4IkeUFyzcpoFGrgAO0K1u2x(VH345796dt)lHr4NXrSr(I)3d]]
)
spec:RegisterPack(
    "Assassination (wowsims.com)",
    20261217004,
    [[Hekili:TZ16UnoUv4Nf)hvlSdCIZLz2zW4aSf92UODBrZ2)Afgl6yvllzikLzdGqE2lPOefjnj1fl7OmLyXoWHu8Wd55C(49VLZx(BlV3hKcx(RxD5vFC(vZ)0LxEZY7tFzpC597bR2cEc)JiWo8)(tieaHcIaPbXrV(W0Vf)nuWo0SvX7CjF8lHXaFIaFmlim9NJw(OszJ2dxT8()9)8V(F(ZFbWlYL3VjW3hslheTYCn(LxFiDd81hkt7I1XjWNHjV(GpCnilm91h(P)1F)1hWjJ)LKCYcUGOfOlsIFkdEH)E0fG9HOlkl6m8Fm7)IIJC)aUssarOqCZWh)7ysLgGE9bGVFC0Fa)JTWxqZE9H)eif8ffkZ0)Xp)ByHSjnDp6lxCXtbPBYEKO)xi9PUyzI15pFjy1hV(MR(8pEjygUtnjEDqiUVhSIO6Oz7tG4c)iiDXJHaFO36WSKKxE9xoi)FyXf4FVd6hKw0Q)qgc6fVET3tR8xmxDbqPqqy6gXp9dbRxm5XS1RNvM9SS9oiyAAq0tiCAGKuVGiVYmzcEb8za6G6LiSnuPSnk(BroL)X(vPFDbtOLf1BJOil0W4iiUhBx7ee7ZvjQnG0uyI3QSeeSLIJVikejnLIkTpnBUIRr44pZBF8HMZ2l)AjOOkiYehcaJqbpd9csH7q9PEuigfv22GvBjYd7a9emD2kaIuA(Vyfim0J(NEHbO0pqGHwSdeeLI)Fp4VVpMA5eQzAYEGKD4iFoPb29ygAd5ZNovR7RJGOOfXlEpmcM4KgGR9lDDiHlX4orSAGrIWHFWO0VERlFD9eijjof(H1XRYq0UTPtNOx25cz9mikaNf2V1ZhSddaRRoDM4dlImlRpCKPGAqf0HMWPyLH(vSswyoZviphnFkrTF6LzHX3Tqk)vXOuxhZTiDnisF8DlM7MpnfeItA2tBWsl8fS9jjylCgmc8yi0xNszw)ffvzjwfhh6J)LC2jqG)lUouKpX88IG)Ekr2cD2yG09GekwlTp2q960q9MpXy7h3QQKUai)bcxmxjzlM5HIEfwiEpggh7FGC5YssOC5COe5hZ6azkKPKufYJjxMpih4dNzWJMV3kW(AVamgE02dm(0ulT5tRQvFiiDJ3oqY2Q6mVQLKKTpnlPYAw62vLiX1WHlENxNaRjJGqdiysJ(Nh0JuMmvTe92k6H9wNL8IIW7jA7UZnyjkAccPl7IBSsnvRMSXoSIvjCAHKQ56YrRnnLYb3x)8S5CPJXsMO7JhEL2LdWPJYuO9cXZWizl27rrpnZVQsAiVVHNxzCwQhkY3JaYYCCZNu1tHcdwHh2b)b(4FuQpL5X5OtBg5t7vXCmwmQhMuoyFmMtPS8QIR4sN4sk6us6F0mvfBpLR0mEJ2wo2ufUACCQ32OG14bEWzE3IBZ1LZnAZ5AT5CLICyO3kNcWIRvIQxO6C45KG6XqBOv6kbsOYWbXJpSfub)mrrQ1yeLPYgvQ8Jb(4EkYm5HEjzvJAW8muMl1FsolEhkr9YOSy6NC24PtGNxo6o5gGFgDSpx3g0Y1bpTj1RumFTP6X1vJ6lMMFaIAS4NY6NVuiYqQgkIr4mT3Ej38hufLRjC1HzFdZIGi8IyWTVQr51ncI1zzK7S0UzbPUJ3GAsTBA8kC0ohg(PuWYPCgJmXPW)BQEFtoNk(8ycTpHcw36XUBTkmWHEw22GcXGcsbhOoNrqRXgIpYdX5T1Q22aJQDUENjdolK1hDKo490lUNoXwV4XUxSPbQuGcwoufFoCdwPe20gh46kgjySN4e3E7MABdFh5HVnniuFDAO9hlMp)gRpWO3hO4tvy9vjEL2NtS5zOTedTHW6HpY9Wj3sO0qOxkuLBoESX6ZMG7t9WnmYn0OEB8D0EuKKLoYVjLZV1r)5wQPDXv8RUf)nc)T(QU2Zr843Lo99QU9f3Y5RjCWP5shCkxjWAJOXBXvxkPVU1hIIqRQqKLPq8ivFxdYNQ9AJWfgXLAvyXuT5XUpgczjeuCyzuvewBE(hjtelx)5rFqFuHp8X6B5i5jW6pKp3PCLN7K6J25AxXtfNx3IJcFPsbPwUCLizTXEBrhh9OJgUzIe8rDNmO1SoUnR1OafJYPYmE3IBCiNCBXD(JCBV8sJXREd(1fF0g3o6nWLJtlEVgzxrlYoTJ2hwChzzdqvM7giECTKnGN4VdBACqYnCbSuo0YDlWJTWg8T(wyP1tZzIPb)F3mVax2m(whc(wieHWQlCvgvKSUzBq1OoOsCxSeITuTlxmFGl1fanpN7Mhge7jkaIZV0Sg)okGOcnky3(K4NH(EY9EL32hDtOvdQe)17blQDGF3J)ZYnSYlU5sFNKucIc2LTR8QczwgtekzX0Lj3KnpC2qFKx2EdfV2siUCnnDbvPlSsnxhD3zCtx56wUCH2T4Wd3vAlE2yepR(gGRANpufDT4w299FhEWlYJTQHX7VHm230UFeb1luM7fkOeKS2D65a0kycWWlFG7tOp(HVBqtzk0HN5e9LriKH9sa8oi8S2zvFaj5o0QD5Bc(VpcwTfLcE0v33FnRhMfAtnIAwdiRzEWRpPWUYLAH323prA6h(UX54RPVSwOiycXGt65a(qu3EnlvU64fz1SQCIHLTWlJD4fXhSM29b6R36OCsPoTBwMmhMBSZiC87tuV5pIVkh(bqyqRC7uu2EDp2wRjFKBYRmR070bn2v5JOv90j09(GNEshDjVbHx3CNQ(ZiZ()hkZQQPqxsWPECX8j9BZG4nHF690zI6QjwxP)lvA0u0gJornmHMa6(H0iQQMXFAkA9Rl0dly3OK3byKvliY4KKoPWgdkGhB9DwaplGNfWZc4106aMOEQFAGcfdCDFpHmYTKgl2OfB8naBu7P3nvvQoQ3TL7k2FwZmtKuuQftESJjJcIcqekjIBd7Q6Uf3XEgLfWbNvMX3RRHxQZXIEBrVFlqVTOOJAu0zePXrjLl4D21U4(f3A(akvhRL3C80R)YY7FgMqyqvjM3LqIMicb9kPW4K(1cMaUCq8L)XkcNfNexfT8(vjby4WaWY7hY2ulAultX)39L8ZRk9L7QMqYSw)PCjlVQ3mdMksaT4A(xVst3dJHz7wfitmTKQ4ADvbpRZ2XQrbH1sQQBAzNhhJ02Tk(qQSLuT32HQnGruTDVMdKj5wsL)Xww5K0LyV2UPbkeaNA8jnwzcD4YxpI0IlPK)OujR)wTHC1IxMlDPGbEuI9wgoaxzFwJAsPTwbGGtcB6s0H5xQTfBMnDhq60TULxM4Y7lUGUexgIk2wyiQsi2e0SKSUWcVkUmAdkn82tE4TheX7rYeVfgdDG0C8VQKfWGg1if9Es5O3tdj9EIyP3tmn92hE6LnXUHHOEzIRDm1BH3O8456GgQPOkbNZjATg1AtRzX3cfQTJ6RrHmQrM8p0swUfAL8KcQ1IAbjQhAeNksjRvSs2G1E4xjBxfArFrBNJsn9al0ZW8JRQit0DBd8DREcVTbgVDOP8wMZER582IUs55zzA6EhmjpBpjxpP88oR65kWILgpvpL8AGtEnqkVgyL3th1cBMBHpRnKwPWDC7H65(d13ni6CVdrd(we1T9isAtIkIG0UykXkviwIZY3i9d)gY)WwNPZSZ0vYlkUVZItJHXqJGAy1434ODMwcZ7zOyJvo)UUtGPdedMA99p3((62KAtaPd(YfSbohg4iCddoYoOrrdYIemUrcK3QpTh)dNpH42RySnLBGLxnt7PnY7Pnhh0xN9(6RBD2h5o76ozW2mSxBze5JIsK))QOfH4fZ9hN8gDhvDBG(4oqVT7qV(r16TFfT7Qh0NS1l5C7L02Rrbvyc(hQQAL2VtU5BOTunj5oBOSrbJ7OG2EwzC0mR81V4O5jx3UXbZQB0CLNqcZhnlm3dAy2ipmpCeXCUMx2tFVRY97YkNBOqnFreDZnWgZQPJ5ZjFmFcjKz1mYSAFAjlVfnDSJM22Jlx46iXJNoiC2S1UFUT76oC)A8JgV03diLoBT)NB7V8rtZpbj2L6tjXo3lMD(9j1o)MmpJta5oBdVoNHxmS0sVwXBo(1gUC7Q2)oM3HbAFECW7ZVrrlTL5NhAQFEq4(5JL8NnX(Z6O)zT8)Chja6UXa0DJcOheoG2c79Ma7jg)jH(123nt9dvqCUjAOr6tbpsFCpNBoFszIKwXJ35CWK0Vv4ZmvsXb1niKjTno)CgNtII19GRQDJBoQT4ov3vYMUZSnTw6MM1j8MX30VzXJgMYqJR8qxhQtJContXBnPt3S2CQbXTarJCGiD3qgXNMzJBLvxzL6bKwQT(mNBFg5lBrLpt9gAP(jHXps0PK1QTEeNBpcTpf1sRT4vTHg5Foi16JBWR8MOeRUXjwDLxRpoL3n3aDy1aFyjriwVRoLzxDGckDYPIJMI(yzDSILMi)EIkjPUnaw1uG9WYmwnQ8wi1bgsv(w6ubPwT8SwnLStleZaJp2vAW(4uEl(OfF0Ip((fFuhDGPzriDKYSLyJ33ziPDN2Spo13ILAXsnGLQ)aqNQkzJKODtSOTuGRfgFKdJRLJCejqALVvN3iw2(4WkhyO(Es02hxBWI3BX7TZD(9kOBAXLrNe(cusi0vqWc8iy6Hm5C7UP7PhYpZ6kyj53YJ1t3R4Yme2FyzkZTOHHBAGS0ne(79Vb3geg86dt)lXjWNHj0w(Y)h]]
)
spec:RegisterPack(
    "Subtlety (wowsims.com)",
    20261217004,
    [[Hekili:TZ16UnoUv4Nf)hvlSdCIZLz2zqCaArVTlANw0S9VwH2I2wRLLm0Lmtae8ZEjfLOiPjPUyzhLPel2boKIhEipNZhV)nF68FB(tUGe48VEZ138XP3m9txF9DZFk519W5pThSClyn6hbGDO)9P0fj(WKxp884Vf(TyVDXtwgUZg)DV6hcCXYArQNFYVemFHuXgVhUC(t)N)1F7)(x(sCH0M)0gpxxiPiW4LkRNVC45KnWdpxK2vRcJGVaJo8SlCfi1p5WZ)X)9)4WZOKp8mJis9UcxTXxffUofEL7(4Ra79JVQOutq)XKFpomW(di5hbcI9r6Tl63H46Zl(WZax3WG)a6hBHVgp5WZ)zqc4ls0JX)ZF53qcztsY(4VC1vR9s2KUaR6xj8P2izIu3pFny5hV9UB(8pFnycQxmkCLNpQFgSmXlmiEY(iiQWlajZw4dCHoR8tJIE9WVEu()0SRq)Eh01lbGZ6dPXqNWvRCwV0D2u5fiobc8t2W)PFWB1SrlsxTAsr2ts3Bfdts8cwhJsdeL44f4uKjvWZGVaIpQEXcBdrkBdc)wGvXFSFzYdZOcTOOoB4fzUgggar9y7AMGOFUmrTbKKaJCwMgfdBO4ylIerssjVs7sZMP4keo6ZC2hES5S5YVscsQcSmrHaWGyVxGoEjWDXDPEKigjv2wVLBXYd5aTgMmzjigxA2VyjW33H8No(EXjFad5mBhWlib9)oWVVpKy54QzsYoGODOGEgPb2TinEd(ZhpwP7RfNOifXjCpmagzL4HQ9RTTWHlHOorKAGaHqHFWGKhU3MTUwdIIctGFyv4Y0ys324XJul7mUSEbe4HYc5364c2HaBvvNwJCH5rMf1hkYKtnic6yt4yKYq(kAjZnNzsKNLIpfR2RFDIF4JZeYFzyCITL(wKQgeUp(XztTZgNa8rjnz9gK08FfzFI82cNadal8HUQuk96pVOkkXYWqFx0VeZoccCF12IG8XNNta87jyzZ1zJas3dIiyTK(yn1Rvn1B2iTTFuRQu6CG8hjC(CfKnFMhl6LiH4SWpm09i5YKLGqzY5yjYoM1rYKltbPYLhvUuFqgWhgZGdjFNLG9vEbim8GThz8jPwyZhxwRUqqYgNDGOTL1zwzljkDFsAuP1SWTRmrSRHft8oRobwHhbHeqqLg5ppQhPizIAX7TL3d7Skn6vjH3Ju2DNPXsK3e4sx0fxBLQRw1zJTOfRu4KcjuZvLJuBkkLfQV(LjtzshHLms1h3)kTndGtlLjx7fIMHr0wK3JKEAQFvP0ID(gAELHPjoXbUoyqwQJB2OYEQyFVLOHDqFGl6hf6trEmo6KMr24ovmlTfJ4HjKdYhJ6ukkVY4kM0XUK8oL4(hftvX0tzlmJ3GTfJnvIRggM4SnWBfAGhuMpo7(mv5CNYCUvzo3ijhk6T0Pam7wPO65QodEooOEi0gAKUIHeknCq04dBbLWpJKKAfgrrQ0rLk(yGlQNcptEOtuA5OgupdP5s8NeZI1HIxV0klQ(jMnA6eO5Lh)OydWnLm2NTDnA5kV1BsCkeZd1vp22kuF(0C9Ijgl2PS(5R5ImeQH8yegt79xZm)bzr5kcxTO2x)0aymArmO2x5O8QgbX4SmWDwA2SGK3XRrnj2nfEfwkNdd7ukO5umJrQ4K4)nwTVjJtfBEuH2LqbJB9q3TwggyFplBtqbFqbUG9uNZaO1ycXh4H4S2AzBBGw1otTZKgNf86Jorh8o6f3rNyJx8q3lw3avsqblgQInhMbRKcBAIdST5Je02tCMBVTtTnHVd8W36geQRonK(JztNENXhyW7dK)PsS(YeVu7Zz2803wI(2qy8Wh4E44BjuIp0jbkZnhn2y1ztW8PoOgg(gAuTn(wkpks8shz3KYP3BP(Clv0Uyk(n3J(gU)wDvx55WF87cN(Ez3(S7z814o40mHdoLPeiTH34n7MRf0x7QdrHRvLlYIuWEKYVRbzJvETrycJysTmSySY8O3hdUS4ckoUmYkcTnp9J4jILP(8OpQpk3h(u9TSe8eO9hIN7uM0ZDs(r7CRn)PIZQBHb(VwQGelxMuKSMyVnOJdE0rn3mrm(OQtg0ywh2M1kuG8r5KzgFC2Dw4tUn)o)HVTxojHOvVbFy2hnXTdEdCX4083Rr6v0cVt7X79ZVJS0bOkYDdenUw0gWA27WMchKmnxalPdT84m0yl0bFRUfwk90SgPBW)3nZlWMoJVv(GV5dJJrQlCzkrK0Uztq1GoOIFxS4ITKTlxuFGRvfannJ5Mh6f6WlaSZVWSg)bkGOenYB3(OWxGUoI9Ef32hvtOvbQe717bjQDGV7W(zzAw5fZCPFuqkEbE7s3vCvH0lJrCLmF6Y4BYMdkBOBSt6EnfVYsWVCnfDbLPZTsnBlv3zCDx56gUCHMT4WJ3vAdE2qepR6gGlBNpKfDn7E699FhAWl8JTQMX7Vdp2342FebvluM5fkifKSYD6fV4LWiGMx(aZNqE8d)WGMsvOJpZjYlJGldZLa4Dq4zLZQ6as8DOv5Y348FxawUnobSWw13FlThMgAtmIkwdiTzE0Rpj3UYKAU32porAQh(U254ROVSsOXWiSbh3ZbCHXT71Su6QJwKv9QYzgw2aVm0Hx4FWAk3hOhU3s6KsTA2SmPom3zMr4W3NOAZF4FvoSdGqHwz2PO09QESTgt(a3KxAwj3PdsSR0hrR8PtO69bp(So6swncVQ5ow(NHN9)pvKvztHSKGZ94IzJ62MbXAc)07PZe1wrSUu)xI0iPOmgDKCycfb0DdPHxv1J)ux06dZudly2OK3byKLlis7KKoRWg9kGhD9DgapdGNbWZa4v36agjFQFkGc5dCTFpHmYSKgd2ObB8naBu5P3nwwQwY3TLhZ3Fw9mtKquQbtEOJjh7f4fJPKiMnSRS7MFh7PuwadCwrg)OUgEHohd6Tb9(Ta92GIoOrrNGLgdLuoJ1zx5I7NDV(dOuESww9Xth(15p9cmcZGQcuTlMenJXmYRGcJs6R5S(BXG4Z)tLeolkjMkA(tlJ8qWHEG5p1NTPg0OMNG(VNk4Nxz6lZvnbNzL(t4swwvVEgmLNaAr18xVrr3dLHzBxfismT4Q4wvvblRZ2YQrcH1IRQ7AyNhdJ02Uk(yQSfxT33IQ1JsuTTVM9ej5wCL)Xgw540fyV22PbseaJA8jfwzmD4Ywp80IlUK)SqjR(wLHCvIxKlDjGboes8weoavzFwHAsOTwoGGZcB6I1HPxRSfRNnD7r60TQLxK48NYVGUyxgSk2uyiIsW3euSKS2WcVsUmA9kn82rE4TdeX7jYeV5gdvG0m8VQGfqJgvlf9Ew5O3Zdj9EMyP3Zmn92fE6LoXU(HOEPIRzm1BU3O445QGgQOOkoNZrkTgvAtJzX3CfQPJ6RqH0Qr68puswU5AL4KcQ0IkbXRhkeNmsjRrSswV1EyxjBBfAEFrtNJsf9aZ1Zq9JlRiD0DBn8DRAcVTggVTVP8wQZEJ5828UsX5zPB6EhnjptpjtpP48ol75YXIfgpvnL8QHtE1qkVAyL3Zh1cRNBHVOnKgPWTC7H64(d11ni6sVdr9(we1U9isytIYJGuUyk(kLlwIXYxl9d)gY)WgNPlSZ0nIlkURZItHHrtJGyyv43yPCMwCZ7PVyJvg)U2tGP9edMA89V0((Q2KADaP9(Yfmbohh4WDddoXoObrdYGemSrce3QpLh)dJpb)2ROTnLPHLx1t7P1Y7P1hh0vN9U6RBC2h4o7QozWMmSxtze5tIsK))QOfU4f99hN9gDlvDtG(WoqVP7qV6r16SFfP7Qd0NSXl5s7L00RrbryC(hYQAP2VZU5RVTu1j5wBOmrbd7OGMEwzm0mR41V4K5jx72XbZYB0mLhtcZNmlm3bAywlpm3FeXCMIx2txVRYD7YkNPPq1FreTZ0WgZYPJ5ljFmFgjKz5mYSCFAblVbnDOJM20JlN76iXIN2lC2SXUFPT7QoC)k8JAV039iLoBS)xA7V4rtZobj6L6tkXo3jMD(9j1o)MmpJZa5oBcVUKHxuS0cVw(Bo(TAUC7Y2)oQ3HgAFEyW7ZVrrlnL5N7BQFUx4(5tL8N1X(ZQO)zL8)Clja62Xa0TJcO7foG2a79Ma7Xh)jG(103nt1dvGFUjkOr6ZbpsFApNBgFsrIKwYJ35sWK0Vv4ZuvsYb11lKjTjo)sgNJJIv9GRQCJRpQn)ov3wYMU1SnTs6MM2j8MX30VzXJAMYqTR8qvhQvTConvXBmPtxV2CUbXnardCGiv3qg(NMzTBLvBzL6EKwQn(mxAFgXlBrPpt1gAj)jHXos05K1QnEexApcLpf1cRn)vTHe5Fji16tBWRS6OeR2XjwTLxRpnL3otdDyvdFyjqiwVRoLzBvGcsDYjIJKI6yzvSILIi)oIkjOU1awvxGD)Ymw1Q8gi1Egsv8w6ucPwU8SgnLSZletpJp2wAW(0uEd(ObF0Gp((fFufDGPyriTKYSfyJ33ziPTN2Spn13GLAWs1GLQ(aqhllzTKODDSOTqGRbgFGdJRKJC4jqAPVvN3iw2(0Wk7zO(os02NwBWG3BW7nZD(9kOBs(Lrhh(cKsi0LqWC8iyYXm5CZUP7jhZpZQkyb53YI1t2R4Im42FyrkZnVHHAAG0Kny(79Vd3657D45X)1Wi4lWislF()7]]
)

-- (1.0.0 settings) each priority's stable id: the store keeps its setting values under it, so a renamed pack keeps
-- them. Hand-written, never changed.
spec:RegisterPackIDs({
    ["Combat (wowsims.com)"] = "rogue-combat-wowsims",
    ["Assassination (wowsims.com)"] = "rogue-assassination-wowsims",
    ["Subtlety (wowsims.com)"] = "rogue-subtlety-wowsims",
})
