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
    desc = L["Uses {item:7676} at 25 energy or less while {spell:1316709} is on the target and you have fewer than 3 combo points, in place of its usual timing. The default matches the simulated rotation."],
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
    desc = L["Uses {spell:1329283} only at or below this much energy. 100 removes the cap. The default matches the simulated rotation."],
    min = 0,
    max = 100,
    step = 5,
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "shank",
    advanced = true,
    unit = "energy",
}, "combat", "assassination", "subtlety")
spec:RegisterSetting("cooldowns_without_snd_or_death_mark", false, {
    type = "toggle",
    name = L["Cooldowns Without {spell:5171}"],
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
    20261217003,
    [[Hekili:TZvBVnoUr4Fl(lQw4w48(U3UyDa679o0UTO56xTcJfDSQLLmKKZUbqi)2lPOefjnhkjBzhLuId3chsXHd5mZdFrJEMDXSFB2D(Om8SVD55x(XlU8IpD(5xn7USN3GND3g08vOhj)icTM8V)X41pGYE5(XFp(7PbRtNmpETl9PEomg5tL0dBdcZ(LOzpOvOPBWZND3)(F(x)p)5VmVqwZUBzGVpM1aC6CG(4lVCF2s8l3xw2zlItWpHtE5EF8c02qYJ)7)x)9xUNu8l3ZfW2GZODy6zjXpUfFM)M0ZqBctpRSnti)XK)BACK7hispbfLgs0yFYVJP9wq6l3J89JJ(DKFSc)C6KxU)pHYqFrJwm(F8l)grilZY2K(LZo7XGSLBFGQ4NP8OUezsuTpFoA(hV66l)8pFoAcz(ljErqiz(fnpliokDYMemB6z6dHiFS3IWTjjp)YVUt9)00Zi)En2pidrR6dBtXEXlw494C)PxOVbPzyuy2s5h9dblMo6HTlwmPS6jB34KIZYcIEmLugkjZliYRSsUGNIFcLUt)sf2sMuwff)9iNY)yZ8SVoLl0YM6TuwKfAyCeMmJTUDcI)46e1suwgoXB(2KuClfNyt0iswjfD6(mSfAoGWjpM3M4DnNTx(1sqtxqLjjeahLg8e2lidVoDF6hnIrtNTky(kQ8ioqpIZMmhLsBT4tmhfg6X(tVWG0SpqHAMUgfeLr(Fp8p2eZSCs9mRypuYAsiVG0qRFyB6s6JpEmO7RJKOynXlEdocN4Kfq69ZDDOHlXKjrIAqGGiHF4OSVEJRyFLeq0HmvNGfXZ3MYMePc8XNNegF7uwRMu2ec0qAMOOEeLKeteLqJhpEeSAMlv1tOOasvKqapF0AcEnK67mYhxeKx2FKGCPretq76nmMOmLJGQww4zKRrEoap6Utgv1tNmCDmpIGgquZ1TtVWnFCgkKu0KhxsKw4ZetDsWk8eCe6HqSpKszw)LfvzlMhhh6t(LA1jyK)ZUomqu568IW)iJkBPjBcM8gucd2MnhBOFDAOFZhzC8tgvvsxA9IDeUCTkYwUYDf9CIq8Eimo2Fh5kuLIqfQzxjkU83oYuQsfPkvhxUCFqbCmbZGhREV5On1EbKLdIwTJXNvAPnFCvV6Jrzl9wJswv1N5vJKKTBY2MuznlD7QkK6A4ieVlQtOf0fJybeCPX(ZDMrklMPwYEBfZWEl2M8SMW7rGt35gSefdbPYvDXn2PM6vt2yhEZQeoRrk9CD7y9gqRCiZ1pn5cHYjyjJGE4(xPDfaC6OmLgVyYMvswr8E0mtZ9RQKwQ33jBrnEBMxAKVhfKL74MZNPsddMtw2H8a(KFuQpL1j4OZggogBgZvrPgIZc37svEvbicLt9Tu9UuSXVJgNoqUGQ7Kdy)BVNMlu2pF0QYLlRG6JJZ8wffSGSwiPYBNEtounxdwZvG1CPMA4lOODxjtVs7cnfQUWsmuCMHWyOv6kfLQYWHjlzTcvHiostP1WwLLYxOS8Hr(Kzk65uWEjBRwiJ7zOTwM)KAvIouY6LrzX1p1Qj7WHCQJ0Bvha(Bzlh762GwUi4XLzELI5Rn1pUUaQVCz(bPmJL4UO)85srgk9qrmIGP9MZf2sJUOCGWvoqeoCBeoLCenY4RAJhqlQzDwg4olTBJz6N4nOMm7gGxHd42Qe3LdVMYnXYfNg)VXW(McovI1Xf6(ekyDRh6U16Wa77n(BdkKdkOnSNMCgaJgBi(apex0wR7MmmQ25WotgCwi6(H6GVNEX7PtS1lEO7fBAHknOGLlvjwJWIvAHnTXbUUYrcgNjoYJ3UP22W3bE4BtlcTVonS5JPxCX1wFGbVpqXJQX6Rt8ATphzZtFBj6BdH1dFG7HtZbQSqSxgwNBozTX6xYGWJ6rgy08pP(A8DaF7O0JokEjLxCJd8RsfyCj08lVH8ms)nCxx75iNrakjeq10(0Be81KExU5kVlxHwq0gzJ30lpxrFDRFjksJQcrwwc1JuF6pKpgmPyecJekTkSymyD8uerQkPGIDBJUMWhZx8r6gXYHFf57mhv4dFO(wokEc85d137uU237K(xTZvUYVOErDlok85kfKz5Y1IK1g7TfDCWJoAiVlP4JqVzqRzDyBwRrbkwLtNz82Px7qFZTfz0inb08YIjNEd)1PF0g3o4nWLRtlNQL8SgJEt7PBclYay(cuL1Uetwxlzj6rX0QdWbj3qoHPDPLBNEfnRp2jXWa90CgzAX)3m7lWLVJVfHOVhIttjQlE(wMi5tZ2GQbDqL8TyjfBP7wU4(aNdfaDrUqYqge7jlaQZVYUgFhfquHgfSEts8tyFp1zVYS9bAdTaOsIP3druRr)Wt8XYnCYlH9sFRIucIcwVDDzQczwgJKAzX2LPPKMhPASFQ32ngAETLq(4AatbvLlDsnxhO0y3uwG3YJl0UdhU7TsBXZgI4z1jLUUB(qx010B4FccRjlEr)uYAy9(RPR9nU7VIG6dkl8rtOfKS2D6PG054eKHpgdHhH99y8UbnLRq7(oNyFSgsvytcG3aHN1oRWbK0COf84Bs(VpGMVknd9Gl0ZFfFgMhAZmIaNbKpm35dIPWUkuAH327Nin4LVBCp(aZL1cnfNqn40zoKpoTBFGnvU6Kdz1SQCKHLTWldD4f5VHoW7b6R34ODtPoTBxMChMRT7iC47tuF5pYFEnIlGWHwfUPOTBG(uITM8bUjVYSYYPdwSR2VRx9BNa6twE8rD1L8geE9WDS(hJU7)FQSQQHc7ibh71fZhTFxgKOj8tVLENOUaX6A9FzsJvcym6i9Weab07hsJSQAg)PPO1VofgwWErjVbWiRoqKXnjDuHn6vap(57SaEwaplGNfWRPZbms)w)aGcLdCDFlHmkCKgl2OfB8vaBe8T3nwxPo6VTLBlUFwZKLKsuQftEOJjNgefKszjjHlSRA6w(g75uwGaCwzfVxpdVYKJf92IE)AGEBrrh0OOtOstGWnNk6SdE4(P3y(fuQpwlV54Px(1z39eoHYpSkuimLIqtPmnSIctk6BfCzC5I4Z(dv0PlPiHoA2DZtciWHbOz31NJPwmOMLr(V7kzFyD6RqQMqRSw)zmLROQ3m)SktVUKE(Bxcm9W5p3U1bQ0UlTlUcQle5u3o2nAOJxAxDDlN8e4B3U1X7suV0U9Mo0TbCA4T79CGkf(s78p2YoNwUc382nnqJaeuJpbyLPK9Ry)it6V0w(ZkTS(zbd5QfVktbZad8yutUkCaPZ(mGAYysxjGGJcxbt1HlohCeVBoyjYoWZURijAlmRqM5YNVOFuXsehCMis4EKjHRvSYcfgduvuf)bAyXuc5HaWr)6cbeRjP36vgiEpPG49GdIpqsiUWyaHulq9SkwadAuJSt8rLEIpo8t8rIGIpYmu8(qrX8nq2pCumxCTJKIl8gB7I51uHLKZ5iqRrT20AcmUqHA7Y8akKrnYK)bipbxOvQR)xRf1cswpaeNoYpRvSFwVnEepXCxfAXCH6MqaTqCMrwAMH7hx1rM4h3gii3(MHC5(STMIClMru3CvJEhVVMdaPJ0Ijh1ndAARZ7SH53zZufhguDJPvtaflBOS0pmlfBGMInWtXgiQ4JhBlBMULpPdKwPWD8gZ2ZRmBFVZSt9LM173Aw3U2mL7nRicc66Mu6uPyjblFJmY8RiLmBDMo1otT9WXnTHtadJHbbZWc434aUPqPTO1xeuRGFx3501EIuxT((NAFFO7IWeqAVFYgBGZUbosjDXbobnigqwKGHnsqBVhirFc5BcY4yk3aX3AMjyBKkyBooyFD23xFDRZ(a3zx9ogRCUBZYETLKOpiwI()RIwKIxmpFC0h0Du1Tb6d7a92(A7HxvBV9Rytx7bJsB9so1EjT9fAWeMK)HUUwR97OB(6BlvtsUZgkBuWWokq9LybffiW8UQzkYbtDWUDJwQ1pOfApLxQpyIPEpyMAJutD)Xn15aFSt7B6BVF5VDUHg1CUz6MBGGQ1Zq1NskQ(iYr16jPA9(0kwElA6qhnTTV1BPmNsepTxOXARD)eB3Vc6L7xJF0yEW3JSCT1(FQT)MYgyE(hQLRR3lYU(TjBx)QSpJJaFxBdVoLHx1zFpZRvoj3Vs994le5P7(74Ehgyc7Hbvy)kfT0wYWUVzd7EHoSpu(W2eHydXi2GuIDh5e7Urk2DJvS7fAX2c79Qa7jh)PG(PMjhqN3O(BQqEVjamR9XGATpSVWDbFsvU1wZ3z0PGCTFTWN5QKMxuxVWV2248tzConkwnlmQIARDJBoQTiNQ7k)B3zc4gKbU5tcVAuW9Rw8OHTm04jpGMqDAKgU5kER5H7M1MJniUfiAGdebLHmYFfPnEvwDLOU7rM626ZCQ9zG(gjRVql9FzxIReDmjYBRhXP2JaIUkQS2YPAdlY)uWZ3h2Ix5nXsyDJMW6kvFFykpr7HziSgOimfoc7n1Bz2fcuqRtotCSsGJLHikmGi)9evsrDBaSQPa7(LSWAu5TqQ9mKk0NAE1XZA1wYoUqm9m(yxzg8dt5T4Jw8rl(4Bx8riQhd4qiDKfXviO43yiPDNjXpm13ILAXsnGLc)cqhRRyJ8kEtelUsGRfgFydJFnih5iZP2A)wDELiE8ddRSNH63tUh)Wgdw8ElEVDVZVvbDZksgDA4lslhzxbblrQDz7sU1Tlt3Z2LYQHAyjFalI1ZUR4YkKUFyvweUyGrgAOTzlPuA8FdVkim4L7h)xItWpHtyJ8z)Vd]]
)
spec:RegisterPack(
    "Assassination (wowsims.com)",
    20261217003,
    [[Hekili:TZ16UnoUv4Nf)hvlSdCIZLz2zW4aSf92UODBrZ2)Afgl6yvllzikLzdGqE2lPOefjnj1fl7OmLyXoWHu8Wd55C(49VLZx(BlV3hKcx(RxD5vFC(vZ)0LxE9Y7tFzpC597bR2cEc)JiWo8)(tieaHcIaPbXrV(W0Vf)nuWo0SvX7CjF8lHXaFIaFmlim9NJw(OszJ2dxT8()9)8V(F(ZFbWlYL3VjW3hslheTYCn(LxFiDd81hkt7I1XjWNHjV(GpCnilm91h(P)1F)1hWjJ)LKCYcUGOfOlsIFkdEH)E0fG9HOlkl6m8Fm7)IIJC)aUssarOqCZWh)7ysLgGE9bGVFC0Fa)JTWxqZE9H)eif8ffkZ0)Xp)ByHSjnDp6lxCXtbPBYEKO)xi9PUyzI15pFjy1hV(MR(8pEjygUtnjEDqiUVhSIO6Oz7tG4c)iiDXJHaFO36WSKKxE9xoi)FyXf4FVd6hKw0Q)qgc6fVET3tR8xmxDbqPqqy6gXp9dbRxm5XS1RNvM9SS9oiyAAq0tiCAGKuVGiVYmzcEb8za6G6LiSnuPSnk(BroL)X(vPFDbtOLf1BJOil0W4iiUhBx7ee7ZvjQnG0uyI3QSeeSLIJVikejnLIkTpnBUIRr44pZBF8HMZ2l)AjOOkiYehcaJqbpd9csH7q9PEuigfv22GvBjYd7a9emD2kaIuA(Vyfim0J(NEHbO0pqGHwSdeeLI)Fp4VVpMA5eQzAYEGKD4iFoPb29ygAd5ZNovR7RJGOOfXlEpmcM4KgGR9lDDiHlX4orSAGrIWHFWO0VERlFD9eijjof(H1XRYq0UTPtNOx25cz9mikaNf2V1ZhSddaRRoDM4dlImlRpCKPGAqf0HMWPyLH(vSswyoZviphnFkrTF6LzHX3Tqk)vXOuxhZTiDnisF8DlM7MpnfeItA2tBWsl8fS9jjylCgmc8yi0xNszw)ffvzjwfhh6J)LC2jqG)lUouKpX88IG)Ekr2cD2yG09GekwlTp2q960q9MpXy7h3QQKUai)bcxmxjzlM5HIEfwiEpggh7FGC5YssOC5COe5hZ6azkKPKufYJjxMpih4dNzWJMV3kW(AVamgE02dm(0ulT5tRQvFiiDJ3oqY2Q6mVQLKKTpnlPYAw62vLiX1WHlENxNaRjJGqdiysJ(Nh0JuMmvTe92k6H9wNL8IIW7jA7UZnyjkAccPl7IBSsnvRMSXoSIvjCAHKQ56YrRnnLYb3x)8S5CPJXsMO7JhEL2LdWPJYuO9cXZWizl27rrpnZVQsAiVVHNxzCwQhkY3JaYYCCZz9uOWGv4HDWFGp(hL6tzECo60MHJXIrDvKYb7SW8UKLxvacx6eFlrVlsdvZCo(ETjxa7uoArfsxCCQ32OG14HcWzE3IBZ1LZnAZ5AT5CLICy4PkhuEX1kXzluDoewsy2yOn0kDLeKwz4Gye7TGkaHjksToQTmv24eLFmWh3trMBn0ljRchN5zOmxQ)KCw8ouI6LrzX0p5SXdWJNPm6o5gGFgD0ix3g0Y1bpTj1RumFTP6X1vJ6lMMFaIAS4Ne5NVuiYqQgkIr4mT3Ej3i6QIY1eU6WSVHzrqeEzf42x14U6W0TolJCNL2nVe1D8gutQDtJxHJ2zvWpiplNY5WXeNc)VP69n5CQ4ZJj0(ekyDRh7U1QWah659AdkedkifCG6CgbTgBi(ipeN3wRAH8gv7C9otgCwW6(X6G3tV4E6eB9Ih7EXMgOsbky5qv85WnyLsytBCGRRyKGXEItC7TBQTn8DKh(20Gq91PH2FSy(8BS(aJEFGIpvH1xL4vAFoXMNH2sm0gcRh(i3dNCVDsdHEPqvU54XgRpKbUp1d3Wi3zI6TX3r7Hdsw6i)Muo)wh9NKOM2fxXV6w83i836R6AphXdex68WR62xClNVMWrzMlDuMCLaRnIgVfxDPK(6wFikcTQcrwMcXJu9P)Npv7f5GlmIl1QWIPAZJDdjeYsiO4WYOQiS288psMiwU(ti(G(OcF4J13YrYtG1FiFUt5kp3j1hTZ1UINtnVUfhf(sLcsTC5krYAJ92Ioo6rhnCxbj4J6ozqRzDCBwRrbkgLtLz8Uf34qo52IBHh5(x5LgJx9g8Rl(OnUD0BGlhNw8MgYU0uKDAhTpS4wRYgGQm3nq84AjBapXFRY04GKB4krPCOL7wGhBHn4B99IsRNMZetd()UzEbUSz8Toe8TqicHvx4QmQizDZ2GQrDqL4UyjeBPAxUy(axQlaAEo3Dbmi2tuaeNFPzn(DuarfAuWU9jXpd99K79kVTp6MqRguj(R3dwu7a)Uh)NLByLxCZL(ojPeefSlBx5vfYSmMiuYIPltUsAE4SH(iVS9gkETLqC5AA6cQsxyLAUo6Uf3MUe0TC5cTBXHhUR0w8SXiEw9DYw1oFOk6AXTSBG)o8GxKN)udJ3FdzSVPD)icQxOm3BgqjizT70ZbOvWeGH3Ia3NqFocF3GMYuOdpZj6Bvqid7La4Dq4zTZQ(asYDOv7Y3e8FFeSAlkf8ORUV)Awpml0MAe1SgqwZ8G3dsHDLl1cVTVFI00p8DJZXxtFzTqrWeIbN0Zb8HOU9(sQC1XlYQzv5edlBHxg7WlIpHmT7d0xV1r5KsDA3Smzom3yNr443NOEZFeFEn8dGWGw52POS96E(Rwt(i3KxzwP3PdASRYN1Q6PtO7f7o9Ko6sEdcVU5ov9NrM9)puMvvtHUKGt94I5t63MbXBc)07PZe1vtSUs)xQ0OPOngDIAycnb09dPruvnJ)0u06xxOhwWUrjVdWiRwqKXjjDsHnguap267SaEwaplGNfWRP1bmr9u)0afkg46(EczKBjnwSrl24Ba2O2tVBQQuDuVBl3vS)SM5kiPOulM8yhtgfefGiKee3g2v1DlUJ9mklGdoRmJVxxdVuNJf92IE)wGEBrrh1OOZisJJKixW7SRDX9lU18buQowlV54Px)LL3)mmHWPPsCHlHwlrekZvsHXj9RfCZB5G4l)JvualojUkA59RscWWHbGL3pKTPw0OwMI)V7lzmxv6l3vnHKzT(tz3vEvVzofvKsyX18VELMUhgNV2TkqMQyjvX16QcEEGTJvJckKLuv30YopooITBv8HKllPAVTdvBaJ6y7Enhit7SKk)JTSYjPlXNSDtduiao14tASYecQLVEejQwsj)rPsw)TAd5QfVm72sbd8OuTTmCaUY(Sg1KsKScabNe(TLOdZVuBl2m)2oGeCBDlVmXL3xCbDjUmevSTWquLqSjOzjzDHxCvCz0guIXTNmJBpOg3JKBClmg6aP5yevjlGbnQrsZ9KYAUNgAZ9eXBUNyIZTpmNlBIDdd15Yex74o3cVr5XZ1bnutrvcoNt0AnQ1MwZRUfkuBh1xJczuJm5FOL(Al0k5jfuRf1csup0iovKswRyLSbR9WVs2Uk0I(I2ohLAc7vONH5hxvrM4T2giU2HM5Az(STM6Al6rKNUKPzTDWC1(ESdrEwGvDafiJsJUPNGCnWqUgOixdCK7PJOFnZ0VN1gsRu4oUzn9C3A6721CU3VMbFdB62o2iTLnfrqAxAJyLkelXz5BKmGFdzdyRZ0z2z6k5LO235uPXWyOrqnSA8BC0oVhHzHmuCJkNFx3Pt0bIprT((NBFFDBzSjG0bFY72aNddCeoV)JSdAu0GSibJBKa5nEt7HXW5tiUzhgBt5g4CvZKqAJSqAZXb91zVV(6wN9rUZUUZPRnd71w(j(OiO4)VkAriEXC)XjVr3rv3gOpUd0B7(LRFuTE7xr7U6bzgB9so3EjT9snqfMG)HQQwP97KB(gAlvtsUZgkBuW4okOTNCfhPVkFzioAwR1TBmIS6gnx5juI8rZjY9GuKnYkYdhTiNR5D203BoC)U6W5gkuZxlq3CdCJSAYr(CYoYNq6rwn)iR2NwYYBrth7OPT9uVfUCq84PdcdkBT7NB7UUd3Vg)OXRG9asWYw7)52(lF008tqIDf7usZY9INLFFs0YVjZZ4eq1Y2WRZz4fdlT0Rv8ECFTHRAUQ9VJ5DyGeMhhSW8Bu0sB5H5HMiMheMy(yPIztCXSoYywlBm3r6yUB8XC3iK5bHrMTWEVjWEIXFsOFT9vSu)SbeNBIgsD(uWQZh3JRMZNuMwNv8uAoh868Bf(mtLuCqDdc1oBJZpNX5KOyDp)PA34MJAlUt1DL6N7m3pRL8NzDcVzS)8Bw8OHPm04kp01H60idqZu8wtb0nRnNAqClq0ihis3nKr8Hs24wz1voIEajjARpZ52Nr(Ywu5ZuVHwQFzx8JeDk5qARhX52Jq7ddT0AlEvBOr(NdkM(4g8kVjcQQBmuvxzz6Jt5XAVEYPQb2PsIEQExDkZU6afu6Ktfhnf9XY64Oknr(9evssDBaSQPa7HLNQAu5TqQdmKQ8T0PcsTA5zTAkzNwiMbgFSRKs9XP8w8rl(OfF89l(OoY5sZIq6ibwlXnUVZqs7ojwFCQVfl1ILAalv)bGovvYgP06M40APaxlm(ihgxlh5isNZkFRoVrCE9XHvoWq99K2RpU2GfV3I3BN787vq30IlJoj8fOKEMRGGfy1V0d5v52Dt3tpKTK1vWsQOLhRNUxXLziS)WYeyBrdd30azPBiSP7FdUnim41hM(xItGpdtOT8L)Vp]]
)
spec:RegisterPack(
    "Subtlety (wowsims.com)",
    20261217003,
    [[Hekili:TZ16UnoUv4Nf)hvlSdCIZLz2zqCaArVTlANw0S9VwH2I2wRLLm0Lmtae8ZEjfLOiPjPUyzhLPel2boKIhEipNZhV)nF68FB(tUGe48VEZ138XP3m9txF9TZFk519W5pThSClyn6hbGDO)9P0fj(WKxp884Vf(TyVDXtwgUZg)DV6hcCXYArQNFYVemFHuXgVhUC(t)N)1F7)(x(sCH0M)0gpxxiPiW4LkRNVC45KnWdpxK2vRcJGVaJo8SlCfi1p5WZ)X)9)4WZOKp8mJis9UcxTXxffUofEL7(4Ra79JVQOutq)XKFpomW(di5hbcI9r6Tl63H46Zl(WZax3WG)a6hBHVgp5WZ)zqc4ls0JX)ZF53qcztsY(4VC1vR9s2KUaR6xj8P2izIu3pFny5hV9UB(8pFnycQxmkCLNpQFgSmXlmiEY(iiQWlajZw4dCHoR8tJIE9WVEu()0SRq)Eh01lbGZ6dPXqNWvRCwV0D2u5fiobc8t2W)PFWB1SrlsxTAsr2ts3Bfdts8cwhJsdeL44f4uKjvWZGVaIpQEXcBdrkBdc)wGvXFSFzYdZOcTOOoB4fzUgggar9y7AMGOFUmrTbKKaJCwMgfdBO4ylIerssjVs7sZMP4keo6ZC2hES5S5YVscsQcSmrHaWGyVxGoEjWDXDPEKigjv2wVLBXYd5aTgMmzjigxA2VyjW33H8No(EXjFad5mBhWlib9)oWVVpKy54QzsYoGODOGEgPb2TinEd(ZhpwP7RfNOifXjCpmagzL4HQ9RTTWHlHOorKAGaHqHFWGKhU3MTUwdIIctGFyv4Y0ys324XJul7mUSEbe4HYc5364c2HaBvvNwJCH5rMf1hkYKtnic6yt4yKYq(kAjZnNzsKNLIpfR2RFDIF4JZeYFzyCITL(wKQgeUp(XztTZgNa8rjnz9gK08FfzFI82cNadal8HUQuk96pVOkkXYWqFx0VeZoccCF12IG8XNNta87jyzZ1zJas3dIiyTK(yn1Rvn1B2iTTFuRQu6CG8hjC(CfKnFMhl6LiH4SWpm09i5YKLGqzY5yjYoM1rYKltbPYLhvUuFqgWhgZGdjFNLG9vEbim8GThz8jPwyZhxwRUqqYgNDGOTL1zwzljkDFsAuP1SWTRmrSRHft8oRobwHhbHeqqLg5ppQhPizIAX7TL3d7Skn6vjH3Ju2DNPXsK3e4sx0fxBLQRw1zJTOfRu4KcjuZvLJuBkkLfQV(LjtzshHLms1h3)kTndGtlLjx7fIMHr0wK3JKEAQFvP0ID(gAELHPjoXbUoyqwQJBgTNk23BjAyh0h4I(rH(uKhJJoPzyPTyexfHCqoluVlr5vgGWKo23I37c3qvmNJFuBY5WofJwuI0fgM4SnWBfAOauMpo7(mv5CNYCUvzo3ijhkEQ0bLNDRuC2CvNbHfhMneAdnsxXbPLgoicXElOeqyKKuRIAlsLoorXhdCr9u45wdDIslXXPEgsZL4pjMfRdfVEPvwu9tmB0a8Ozkh)OydWnLmAKTDnA5kV1BsCkeZd1vp22kuF(0C9Ijgl2jr(5R5ImeQH8yegt79xZmIUSOCfHRwu7RFAamgTScu7RCCxvy6gNLbUZsZMxI8oEnQjXUPWRWs5SkyhKNMtXC4OItI)3y1(MmovS5rfAxcfmU1dD3AzyG998Enbf8bf4c2tDodGwJjeFGhIZARLTqETQDMANjnoliD)uDW7OxChDInEXdDVyDdujbfSyOk2CygSskSPjoW2MpsqBpXzU92o12e(oWdFRBqOU60q6pMnD6DgFGbVpq(NkX6lt8sTpNzZtFBj6BdHXdFG7HJV3oj(qNeOm3C0yJvhYaZN6GAy47mr124BP8WbXlDKDtkNEVL6tsur7IP43Cp6B4(B1vDLNd)bIlCE4LD7ZUNXxJ7OmZeoktMsG0gEJ3SBUwqFTRoefUwvUilsb7rk)0)ZgR8ICWegXKAzyXyL5rVHeCzXfuCCzKveABE6hXtelt9jeFuFuUp8P6Bzj4jq7pep3PmPN7K8J25wB(ZPMv3cd8FTubjwUmPiznXEBqhh8OJAURGy8rvNmOXSoSnRvOa5JYjZm(4S7SWNCB(TWdF)RCscrREd(WSpAIBh8g4IXP5VPH0lnfEN2J37NFRvPdqvK7giACTOnG1S3QmfoizAUsushA5XzOXwOd(wDVOu6Pzns3G)VBMxGnDgFR8bFZhghJux4YuIiPDZMGQbDqf)UyXfBjBxUO(axRkaAAgZDb0l0HxayNFHzn(duarjAK3U9rHVaDDe79kUTpQMqRcuj2R3dsu7aF3H9ZY0SYlM5s)OGu8c82LUR4QcPxgJ4kz(0LXxjnhu2q3yN09AkELLGF5Ak6cktNBLA2wQUf36Ue0nC5cnBXHhVR0g8SHiEw1DYw2oFil6A290BG)o0Gx4N)unJ3FhESVXT)icQwOmZBgqkizL70lEXlHranVfbMpH8Ce(HbnLQqhFMtK3QaxgMlbW7GWZkNv1bK47qRYLVX5)UaSCBCcyHTQV)wApmn0MyevSgqAZ8O3dsUDLj1CVTFCI0up8DTZXxrFzLqJHrydoUNd4cJB37lP0vhTiR6vLZmSSbEzOdVW)eYuUpqpCVL0jLA1SzzsDyUZmJWHVpr1M)W)8AyhaHcTYStrP7v98xnM8bUjV0SsUthKyxPpRv5tNq1l2D8zD0LSAeEvZDS8pdp7)FQiRYMczjbN7XfZg1TndI1e(P3tNjQTIyDP(VePrsrzm6i5WekcO7gsdVQQh)PUO1hMPgwWSrjVdWilxqK2jjDwHn6vap667maEgapdGNbWRU1bms(u)uafYh4A)EczKzjngSrd24Ba2OYtVBSSuTKVBlpMV)S65kiHOudM8qhto2lWlgtsqmByxz3n)o2tPSag4SIm(rDn8cDog0Bd69Bb6TbfDqJIoblngsICgRZUYf3p7E9hqP8yTS6JNo8RZF6fyeMttfi)wmTwgJ5ixbfgL0xZ5H3IbXN)NkPawusmv08Nwg5HGd9aZFQpBtnOrnpb9FpvWyUY0xMRAcoZk9NWURSQE9CkkpLWIQ5VEJIUhkNV2UkqKQyXvXTQQcwEGTLvJekKfxv31WopgoITDv8XKllUAVVfvRhL6yBFn7js7S4k)JnSYXPlWNSTtdKiag14tkSYycQLTE4jQwCj)zHsw9Tkd5QeVi72sadCi0QTiCaQY(Sc1KqKSCabNf(TfRdtVwzlwp)22JeCBvlViX5pLFbDXUmyvSPWqeLGVjOyjzTHxCLCz06vIXTJmJBhOg3tKBCZngQaPzyevblGgnQwsZ9SYAUNhAZ9mXBUNzIZTlmNlDID9d15sfxZ4o3CVrXXZvbnurrvCoNJuAnQ0MgZRU5kuth1xHcPvJ05FOK(AZ1kXjfuPfvcIxpuiozKswJyLSER9WUs22k08(IMohLkc7LRNH6hxwr64T2AiU2(M5AP(SnM6AZ7reNUKUzTD0C1(rSdrCwGLDa5iJcJUPMGC1WqUAOixnCK75JOF1Z0Vx0gsJu4wUznDC3A6621CP3VMEFdBA3o2iSLn5rqkxAdFLYflXy5RLmGFdzdyJZ0f2z6gXLO215uPWWOPrqmSk8BSuoVhUzH0xCJkJFx7Pt0EIprn((xAFFvBzSoG0EFY7MaNJdC4oV)tSdAq0GmibdBKaXnEt5HXW4tWVzhABtzA4Cv9KqATSqA9XbD1zVR(6gN9bUZUQZPRjd71u(j(KiO4)VkAHlErF)XzVr3sv3eOpSd0B6(LREuTo7xr6U6azgB8sU0Ejn9snqegN)HSQwQ97SB(6BlvDsU1gktuWWokOPNCfdPVkEziozwR1UDmIS8gnt5XuI8jZjYDGuK1YkY9hTiNP4D201BoC3U6WzAku9xlq7mnCJSCYr(sYoYNr6rwo)il3NwWYBqth6OPn9uV5UCqS4P9cdkBS7xA7UQd3Vc)O2RGDpsWYg7)L2(lE00StqIEf7KsZYDINLFFs0YVjZZ4mq1YMWRlz4fflTWRL)ECFRMRAUS9VJ6DOHeMhgSW8Bu0st5H5(MiM7fMy(uPIzDCXSkYywjBm3s6yUD8XC7iK5EHrMnWEVjWE8XFcOFn9vSu9Sb4NBIcsD(CWQZN2JRMXNuKwNL8uAUe868Bf(mvLKCqD9c1oBIZVKX54Oyvp)Pk346JAZVt1TL6NBn3pRK8NPDcVzS)8Bw8OMPmu7kpu1HAvldqtv8gtb01RnNBqCdq0ahis1nKH)Hsw7wz1woIUhjjAJpZL2Nr8Ywu6ZuTHwYFzxSJeDo5qAJhXL2Jq5ddTWAZFvBir(xckM(0g8kRocQQDmuvBzz6tt5rAVAYPQg2PsGEQExDkZ2QafK6Ktehjf1XYQ4Okfr(DevsqDRbSQUa7(LNQQv5nqQ9mKQ4T0PesTC5znAkzNxiMEgFSTKs9PP8g8rd(ObF89l(OkY5sXIqAjbwlWnUVZqsBpjwFAQVbl1GLQblv9bGowwYAP06640AHaxdm(ahgxjh5WtNZsFRoVrCE9PHv2Zq9DK2RpT2GbV3G3BM787vq3K8lJoo8fiLEMlHG5y1VKJ5v5MDt3toMTKvvWcQOLfRNSxXfzWT)WIeyBEdd10aPjBWSP7FhU1Z37WZJ)RHrWxGrKw(8)h]]
)

-- (1.0.0 settings) each priority's stable id: the store keeps its setting values under it, so a renamed pack keeps
-- them. Hand-written, never changed.
spec:RegisterPackIDs({
    ["Combat (wowsims.com)"] = "rogue-combat-wowsims",
    ["Assassination (wowsims.com)"] = "rogue-assassination-wowsims",
    ["Subtlety (wowsims.com)"] = "rogue-subtlety-wowsims",
})
