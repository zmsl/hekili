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
    desc = L["Opens the fight with {spell:8676} when you start in {spell:1784}. While on, {spell:703} comes only after {spell:1856} for damage."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "ambush",
    advanced = true,
}, "combat", "assassination", "subtlety")
spec:RegisterSetting("use_vanish_for_damage", true, {
    type = "toggle",
    name = L["Use {spell:1856} for Damage"],
    desc = L["Recommends {spell:1856} during the fight, then {spell:703} from the {spell:1784} it gives, while {spell:703}'s effect is not on the target."],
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
-- END generated settings

-- The hand-built lists this file shipped before the wowsims.com packs: a saved choice of one falls back to the spec's
-- default.
spec:RetirePacks({ "Combat", "Assassination", "Subtlety" })

-- The three priorities, written by `make packs` (tools/make_pack.lua) from APLs/packs.lua and APLs/*.simc; edit those
-- and run it, never these blocks (tests/Forever/rogue_spec.lua checks they match). Pick one with
-- /hekili priority <name>.
spec:RegisterPack(
    "Combat (wowsims.com)",
    20261209000,
    [[Hekili:TZ16UToUr4NL8hxlSh4yNeFUHOa07Dx0EArZ2)AfAl6yvllzijNZgad)SxsrDHKMd1fl7OCkXI9ahsXzgYzMpsrs9nBYSFD2JUOe8SVDZ4B(4KBg)LXJhp7XKx3IN94w0I1ONj)iaTH8V)XWnZrjhEA43d)ES3M4rlc3yrFQx9drUujnFNNFYphmBUsHgVfVy2J)7)5F9)8N)6Iuzn7XvEUUywdWXla0Xxp8uYk8HNYk76LHr4xWrhEYfVeTZN84)()1F)WtKIp8uHa25DnvHXxhf(8o81UBJVgT1p(6S2mI8hJ(VXHbwFGi9iuqSpXIDj)oKQnV4dpHCDdd(DKFSg)A8Odp9NqjOVQWkg(p(5FLiKvjjBJ)61x)SxYQDZPg(1spQfrMet7M5OXUl(8D3m9tthrg)Icx65tgFrls8cdIhTncZgESN7JCXol93ff96HF5O6)j7Rj)Ed21lbrR6d7IXoHlx688cx7jQBqCcg5NSs8r)G3s7RMVB5YrzvpA32bX4KeVGNJjLHIsC8cCYQSqW24xqXhPxQWwXKY6GWVhmi7p2Ui5E7cHM1uNvIIm1cddWKrSn1tqfpUkrTcLKGJCwSlkgxtXX3efIKvsQsBt3MR5acN8yoBdp2DwF5xkbfQyT3I1urr8PpJtgTaftBi)tSa577W(thFV4KpqZ(T3G8csi)Vd(32gYgmluk1ozf7GI2qYc5KgAZ8DXROp(WHGrudeefRjoHBXb4ObjEeTp2AancoK0ViMbbvGKrGdsUFQfVUI8i2qISFzz4IDXSXpQaF(1r(HpyZA1OSMqYwJt4f1ZOOOqIO4A8WHxbBM7fQ6fuGhPksuPJlAdbcfY8hCLlonVltFK8oHEetqhhimKymz9G8wMguSxH8ga8OhpyKxpDWWAG(EeuhI6UEWEI1(HjiFsrJEEfrA(VsC1rERXJWbO5(yxiJsV9lkQSwSim03L8l5QJWi3xTgWW1eRZja)BjuzlmytGj3IIyiPSXyn6Dqf6D)vA7)KEvU0fGWps4I1kjBXkpw0licXzUFyO7rYLRkjHYvZXsKFgPJKPqLssvOUc5wedEV9NMw6OjGWbRpY)YknZTomxWUyuYkNnOO15IDFUXgTBBYUOChwwKvEHuVVG7pTl7SCx0RkY3UcS)VxZqtQcfkxoMtRs1PvDd6dkAwUWznssZLTJPnGwnGeL9YOjCLtsUVc6H7EJ2IdbOHYuO)IjtOhTMGOPY9M35J99wqG2dCDCj)itfz1XfPXSS9d11mM3xQgI)ViGrwE5rOCLRiivYR1RT8bqHjslslyDgGBoyryyIZ6aVLe0usLpypDpun3bwZTG1CJIAkGKuoVM9T8qvFEmndOpySIgfnrj3fHjyCRr5jLxPO0YmNSslqwZEyKlPVtxoj2jISshj4oL1YICKRIp0r0U0kRc7tUAYSEKvIg)GChWDhB2BlRkSYLEpVkXjtm3xLESSamFXYC9IzEf(vw9LXcPVsAinQNZhoDm3CGQYNbsmlYZW(7cWXKLTt6F5tpdHRAcw65bl1BTbQh41yMm)gquXaWz25NOTOgM0kfNI4VHWXMCbv81vi02KkycR77H1QWa761EAsketkOnSJgC6b9gtkEppfN3xR7TTup0dhmPjyH(knNyaElJIBzqSjkUVhfRBIkfOGztvXxd3KvkHnn5bwwIzcAhjoZ93Mz2M03EE6Bvtc12Gg24H9Kj3zIb69XaPpQcVVkXR0)CMDpDTNORDeMi8EEeo9QQK4JDsWQcZhYV7ItMoa(qZamiUMFZuYZi83daLwPlx84DLoD38Xl7PCbjcNA3EPtTJRfeRrCu3(MXs2Rv5bxk0Rsfzwj0qj1NL9(HG3WbU4FUsZJNhcwxX59luLq08XTrvtk6Zt(iDfu7Hpm0JgJmj19(KAn3QlAAn0ruzCR9B3Az2jKx8b77mEXEUxmBQiXRgwXTCHUlWXB9tVeHfyWz1UctGUJwHEM)AabegSxZfCr5zu)G9T0dC)OB5Ya6bvNEx)OxnlNKqY7WIV3(JKNv38BVBM6ZQyrnl9rF3hhhtmx8IDmrwmmBsQ61jvI7WIqULQDGPigymuc0KYBK52iVqhrbqd(Lwy0pqjez5dEB2gf(c2vQVBskEVKuuEtmv9QDQI7TNwCVB3qqaPFsdvmPXDua0HnFpqlFHcUBkSYmTYWPx8IxGJqAUbYCpc7si)JskPUnvNDdLfQWCkNVdspldwHtiP3gqOL4jEd7NJwSoobn3c65VTyeUi1M5evV8UYU5r3c8u)kxPPrB)4KPbVxi1AHIzpumoI6APJrixCCZUC55b1K1KxhLEwbGnaj9DGeXprKuWeGVUMCfkSRQdG2v17m((EVVVCpbs97kNsOaSKBdeiVypWxeNXL3ZD55Uv2XqZsDv(5PPEbcqF5DdpRZISVcHx2DhQ(XORN)NYQkVRWwK)5E(V9x1U9iG3f(P3tNgKfqUUY4xM0yLaMJELAycGe62H0iAQ6XFQkB9EByyblZXA3)XiZFfhTlg6ScB0PaEfVXMbWZa4za8maEv9EaxPEPFaqHIjUwVNqg5ELgd2ObB8naBCaexQOEBvEW(JvrUhsPJgW3(o4BSxGxmL1N42bU8HBXnBV4ZPMd3kRIFuFzDPbhdmTbM(TaM2GI2RrrhrLghbXzZhSd(w82t1F2IQZ12xD(0HFz2JVGJOumOelusP0UykzvkzWKI(wkDyMnj(S)qoJmskItrZECrKhbo0dn7XUSpvJo1SeY)9ygbwQYE5ULi0klTFgzlYB6vtLGIm0irZF7gGHNckySzkqM5gPQ4wivWtlJnunky0rQQURMdECu2yZu8XC9ivTtBGA9kyYXMRzpzwGKQ8pcm8szfsEviYoK0w(jPww(SGX6LIxMsjzzHomALvopKOSpdyMmkxuid8SqQKuB4lGD4JV2s8Si5ShtV8IP(siFB2ZtvZKXG6rpHt2HmozPHLvixFGAI1fMHzeIDbG3TQjevPI7jwNYuLTKQkBbxvEIKvzQZaceMJ9kL8aASOkzXYZknwEE4XYZerwE6mzzBOYYI1MvnxwMgDip)juQAjD1ieSCf4OtPLuBEUm1GQ7SSagKwlsN)cKojtTk5jHlTIsbjAhaItfbfvlgkQZ6p8V5ytfA6yH8Aca9qfeOPyidWwiKP(SkpMbkBjfuwegwxoOmTpkV6Lk9399EfiT(L2DHw)ukSJ0SdWSyPgASudpwQHil7aA3upVBErTyrlRHBprl3FI2Ubfx6DOOZ3IIMThfsBsrAoH865ZZjKuQq2bNlUsQ58nKBonbtx4GPBKFPT2UQgahJMobZXce3maCLhcRdORyQqU4UMtUFDe7(zI9V0X(qBsQoG0oF5ZMeNJtCeok7tCaQx0Hmib9BKa5TIc84h4Iju)wwaUgnbCAcOsFlStnpOTb7Tnw3eS3Zd2HozQ6mTxDzl0tIUq))QSfH8f9JhN9oDdnDtIE)orVU7yn8SAToUInC1cQf1eLCPJsQ7X4ZeMq8HkvR0)D2DFDTNQkj3yhLjlOFNfu3ZoIJLsLo(bUTyTc(jvT1Y1EkbLEYmuAlOOuTCuA3rsP7b(2pA7LCTD3Y19AAu13GnR9AyQ0tNQsnaaxAaa5dwfcaq4gEWdb0jCzQXVFP97qNWCzADvo5gt1PgN8L2jdFfiRIWtBfJN((KYtFtMg9mq6PM0Rlz6v5vbMf1kEJBVvZLcw1(kveDOHou7h8H6Bu2YzHrunzmVjzmI(oPeN6Ev1lVBWItRbqQQNdwv90(cj5IjLPvvf3x(lbVQ(gLAR9Sh6eQv1KNFjZZPzXqFJdLHXvN1MEFqBk1R2yUxfK8vlgeEZyF13S8rn7WtTw0AfeWAHfwBgyToQ98IwBqC65ioqNUV4N9KaQZBdfTAcnU0HgYNhCEOr5EBiewOMgqoJm4QjI4shra(1JL5TfVnaSe)lbbVEAZrTVkwJPz0gtt541tZ4jwpmJXubLXiXzmVRopnliqbLb5mXXkboxgI4yaY8BjQKK5wbyvvj2Dl5XuPXBGu7yiviIPi)1TQ1kVoVqmDm(ytPe2tZ4n4Jg8rd(47x8rOpGDGxcPH0hReHv(odjT5ui7Pz(gSudwQgSuq(KvhHYwfJYkLHAWR7541GmWHizQQ87g4nIXzpnqXogtVLKo7P1hma7gGDZIKFVc6MKElJPPViLKJAoeSaNpLCmRMwVRWCYXCvkudZ4JsESE2McNvHWgblZILPDmsxdTlzfLsn)B41E(EhEA4Fjmc)coI1ZN9)(]]
)
spec:RegisterPack(
    "Assassination (wowsims.com)",
    20261209000,
    [[Hekili:TZv6oooUr4Nf)hhlSd8v3EUqRgydY1Uizsq6n)1QPTOTvSSKHeDpBdy4N9qkQdsAsQdl7w9eIf7a38Oyrwv9Xt9nFY8FB(tUaeC(3MoE6hNmD8xgpE88NqVUho)P9GLBbRX)iaSd)V)CCmio2laG8cdo98GVh(9yVDXdxgUZIu4x9dbUebU4GNp6xcMVqQSJ3dxo)P)9)8V(F(ZFfWkY5pTXZ1fsRhmEP(w8RNEgTbE6500gTkmc(cm60ZUWvGd(Otp)Z)R)(PNXjJ)LGCo4nIOfXJIcxFaoYDF8iWE)4rPvDi(pg(FJddS(aUrIabX(4UHl(3HKg1l(0Zax3WG)a(hBHVgp80Z)jac8vjkZG)XV8ByHSbH2h)1rJw7H2Cybr)hjuulSmX680fGXUl)89tN9PzdXdQrHR88XJ9GLevpE4(iiUYlai7f(axOZk)drrVE6xpl)FYEe(37GUEOKE9hoedDcxTYz9sx7jYRqmcc8rB4l6h8wz3BXHvRgMM9Wd77hdriVG1X40arihVaN0mZfSn8fq8zTlryBOszBq43d6N(h7xIEWoxOPv1zdVit0WWaiEeBx1euEXLjQnaecg5S8qumSIIJTksejnLKgTjDBMQRq44I5Sp8CZz1LFHeK0eB9wULikSnDnenCjiMur2sSe477q)thFVy0hiid27aEbi8)7a)99H0bZ8gLON0KDar7WbJmsdSBXH4nKIpyGspQ(CIIwfNW9WayuFKhU1hB1N4bhI7xy1adoGJiGbOhMzX2wRbrrHi4hwfU8qmDeBWGEQL9rUSEbe4HZc7k54c2HXev1M975ctcwsBpCWcNAqf05wVbyLHwQ8AMyjpkrE9vuuIAV(1H(HpAlK)YWyKvF99ivDiYy8J2tSooab8XjnC9gS08FfBFI82chcdal8HUQuk96pVOsRXYWqFx8VeZoccCF1QpfmIppNa4VJiYMBWgJTTherH)OJXAA3(L0Uh7PT)J7vzsNd39mHZNRGS5Z8CrVeleNf(HHUNjxMSeektoNlr2ProtMCzkivU8YLBUp4d2FAwHHgJCgS9m7ln1uZ6Gmb7cbOno7arBZe7XmLn6WE0HOmdwQNvwIeRpN5pPl7S6q0RsI36PS)FuZqtsdYLUOpN2gvxRQBqVFE1YeoTscTCr9OTMIA1h7L9YWjmPJdU7PQWTVsBXGautzY1FH4zHJ2Ir0KzEZ68X(ElXq7bUoU4FK2eP5X4Pr1SJd0vnQ1xihS9p3HruEzEOmPFMtAsmqk6uwKvyiYzBG3km0doZhTNDuvo3RmN7uMZuj5Kh)kDsa77yJR)8yI7sxqz5vkIxvMLaIbe2cY8G7jj1c3S0uZHHslmWf33jlyc6eHxwGa2G0CPoiIzX6HWRxALvU(jMnEkc8ATIFuSd4EGovNLvjA5kV1BqoPI5HYAhllfQpFAUEXuRc7Yq(YyoFDHwiXRNXgoBmZegYcBve)1p3(6FiagJxykU)LnxMkqiJZsh3zPAtKkFGxJAsTBk8k6RCAq2zLYZHkTcXjX)BGAFtgNk28YfAtcfmU1DD3AzyGT9c1mbf8bfKk2sdoDGEJjeVJhIZAR1T1e5d9QDM04Sq25Yf6G3qV4g6eB8I76EX6MOscky6uvS5WmzLuyttCGLfFKG2rIRC)TEQTj8TJh(w2Kqn1PHoEypzY9gFGoVpqsrLy9LjEP2NRS5PTTeTTHW4H3X9WjpgdKp0bbL5MpG90fNmRV6BysHcXu9PZWLH7V7RuAfMC(7cv4QqZgVSNX4KWDfxhfUIlMAG1g(rD7PJf0xRIB5JRxLiY0uiUsYV43JduEh(m()mPM5ppqzE5xooxwCEZNxhzvjVpp5JKvqDu9nhE2yKjOUZhuR5DlrcRvDfvgZA32SweDQYk(O99gRyh3kMove)7Ok)jHqof449(jptUCm40C3aXq3rBaRzFZmkCdoQ51Gi9oQF0(omYEVZEsi9jxuDYRzJ8oMCqH49WcFW(J4YQB(T3nt9zLVOMv(GV7dJJXQlC5bQiZhMnbvD6Gk(tyHl2s2jWK7dmwva0KINV4(iVqhEbqC(fwy0pqbePXdE72hf(c0vOVBckEVeuu8SfLT1oz(92ZYFKQ7WiGKhTFjtACpbaDq9pd0InuW8SALgPv4o9Ix8syeqZZ1LPi0xS7pkHK6ouD6Z5LldZTC(oi8SWzvDaj51aQAjE8ph9fGLBJrGfwQk)D5JW5H2uJO8L3v0np7jtNyxzsnXB7hNin1NfsLwOyAHIHretlzmc4cJR3lXoZPgVM8Q0OxvaydqsxhiH)7PibmrXNIswdYDQQ9vDQQ3BS9DEBFXzcKy3LoLqoyjZbiG3yVIV5lJjVJBYZmR0RHMg6k9B5s(ceu9zQn4QolYXseEr3DG8Irwp)pLMvwxHUi)R98Fh71SZiG1e(P3t3gKLIyDP(VuPrtrzmAp5WekcOBgsdVQQh)PSO1hSvdlyzUw7Upgz2wC0UyORkSrRc4LVJndGNbWZa4za8kBFa9KV0pfqH8bUwVNqgz2sJbB0Gn(gGn2xfXJi)yvE0(JLXegcHJgW3Uo4BSxGxmHxJyobUSHB(dBp)ZPMb3knJFu3SUWGJbM2at)watBqr70OOdjsJHc0SzD2vUlE7z6VBr5XAhlpE60Vo)PxGres0tG8fjK2wmHJgfuyCsFlHmitNeF(FmJZbXjX0qZFAzKhgo0dm)P2SpvHo1Ce()EkLIgLPVmVsesMf6pLobzv9YjlpEoie3YFBQIHNCsgSEnGi3esAI7u1eSepynBgjCwiPPUVIdEmKsy9A4ZzZqsZoRgnRxoxfw)w2tKNdjn(hvm8s49q2MGN)dj18tc1SOSk91leViPjsJcDOKQQyCiUX(Sc1KYpHCrGxfAtKOdFrzhwpRj2I0MyrhpnX5pL8Wij(jynCY4k6krvc(UGI98uh2wuY73QvPBXgY3InGWfVqgxmXyOAUdgkyuWcOrJkLkgVQCX41HmgVsSX4LthJnHpgZxZu5eYyI3H4uNQcvlOrgoNLEkhDk0KktwJjkK4eT1uH0Qr6Sxk5eXeTsCo5cTOqq86HcXjJ4GQeZb1A9h2D0vxHMmwu1fkuWcK8Umk2AFAZNM55eazdzaYC3WQsbKj9rvRhjjouaUunDlQHVf1q4IAyCXwGFi1tqK3unMxZQ5(OB4gPB6oPV1BLU13lD92mTWUPtIjexPDwmHqJYfDWyIlLdjFdjrsJZ0T2zsCNunDAEfggnDcQHvHFtFLtfZnXyBrPEm(D1Nf6AjAOZ47FR99f3bFvasB91tAcCopWH7oxVWbOorhYGe0PrcMw1dkJ1Nq(MPuyA04WPXHkzZwxACqtD2BQVUXzVJ7SR6GiRY0EvLwlViET8)RIw4Ix0pEC1701u1nb6D7a9QEMYQNvRX(v0HRgWbMgVKBTxsvpOFQW48pK10sTFxDZxBBPktY12qzIc62rbv9XEWqNMcx)aZrSwcrAkxBzQpHjnVyQ0SbCPPwY0S9ytZJk(ifA6RXSzphZJAQu5p1kRJAOuZlNtnnaa3AaGQEBQCp5bwiGwH0nn29BTDx1nmxewxMrU2CYPXiFRnYQFCILXmNnIAoFFYnNVjtJEfyNtt41Tm8khWm1RL)jOov8(LzI8KDUs5EhA4TZUbXD(gfTCvOUtteZBsedVTtiWr8YPvTE0Ihll)0Aky)ZRb9FEzFkFm(KI8)PKhq(TGaqFJcT1E3dTchGAIZVLX5KVwjXlwolQTWnU8O2K3dAD5i0AtsOkzj08bH3mAc9nlEuZj8uPfTwctHMRHvMQqRsZEDrRnioDCehv3Up)3b08Y(ivV(CjQX14w7AO6ZZT4Sn4ClKZxfxrQg14rCR9iu91uNzT5Fna0a)BbtKEzZrDSm6nPE8BsDjJ0lt5XAVAQnPeUnrGCtExDFAwQafK6Ktfhnf1XYQy4efr(nevsqDlbSQSa72LLtkv5nqQTmKQQVq1STBvPvEDDHyAz8X6YDPxMYBWhn4Jg8X3V4JIVZIm8rfBcPM8CQaZk(odjT(CD6LP(gSudwQgSuLeFQoMpTmQpvic1Gx3XXRvYah8S(P0VBG3iQr9YafBzm9gYoQxwFWaSBa2nls(9kOlk5vgtcFbszXZmiyosVcDo9BwTNWm6Cs1uvftjorwSE6HcNMb3bbls3IjDmCxdCaTHW9J)n4wpFVtpp4VegbFbgr75Z)F)]]
)
spec:RegisterPack(
    "Subtlety (wowsims.com)",
    20261209000,
    [[Hekili:TZv6oQoow4Nf(ddr9vuavXDtvkPz0S1TM5oJg65VKYqmqAcjOetD7scXZ(yhNfBJTZcbQu3XQvFfLxo(yFoNpVMV5JN)RZN5cqW5FBYOjFC8KrFz0OrZNHEDpC(S9GLBbRX)iaSd)VZoSa5drVE65bFp87XE7IhUmCNfPCV6hcCjYAXbpF0phmFHuXgVhUC(S)Z)6V9F)lFnovAZNTXZ1fsRcmEPY25RNEgTbE6500UBvye8fy0PNDHRah8rNE(p(V)hNEgN8PNzeXbV7inB8DrHRpaVZDF8DG9(X3LwRH4)y4Vfhgy9bS8JabX(y92f)7qs75fF6zGRByWFa)JTWxJhE65)mab(Qe9yW)8N)vSq2Gq7J)6D3T2dT5WcIQFNqrTWYeRUtwag5U8Zpmz6NMoepkgfUYZhpodwI8cdIhUpcIR8caYEHpWf6SY)qu0RN(LZY)NSVd)7DqxpeGK1hoedDcxTYz9sx7XYRqmcc8rB4l6h8wz3BXHvRgMM9Wd77hdriVG1X40arihVaN0mZfSn8fq8zTlryBOszBq43d6N(h7xIE0oxOPv1zdVit0WWaiEeBx1euEXLjQnaecg5S8qumSIIJTksejnLKgTjDBMQRq44I5Sp8CZz1LFHeK0eB9wULikSnDnenCjiMur2sSe477q)thFVy0hiOa27aEbi8)7a)99H0bZ8gLON0KDar7WXHmsdSBXH4nKIpyGspQ(CIIwfNW9WayuFKhU1hz1N4bhI7xy1aJlGJiGbOhNAX2wRbrrHi4hwfU8qmDeBWGEQL9rUSEbe4HZc7k54c2HX)u1M975ctcwsBpCWcNAqf05wVbyLHwQ8AMyjpkrE9vuuIAV(1H(HpzlK)YWyKvF99ivDiYy8t2JTooab8XjnC9gS08FfBFI82chcdal8HUQuk96pVOsRXYWqFx8VeZoccCF1QpfmIppNa4VJiYMBWgJTTherH)OJXAA3(L0Uh7PT)J7vzsNd39mHZNRGS5Z8CrVeleNf(HHUNjxMSeektoNlr2ProtMCzkivU8YLBUp4J2FAAHHgJCgS9m7ln1uZ6Gmb7cbOno7arBZe7XmLn6WE0HOmdwQNvwIeRpN5pPl7S6q0RsI36PS)FuZqtsdYLUOpN2gvxRQBqVFE1YeoTscTCr9OTMIA1h7L9YWXmPJdU7PQWTVsBXGautzY1FH4zHJ2Ir0KzEZ68X(ElXq7bUoU4FK2eP5X4Pr1SJd0vnQ1xihS9p3HruEzEOmPFMtAsmqk6uwKvyiYzBG3km0doZNSNEuvopOmN7vMZej5Kh)kDsa77zJR)8iI7sxqz5vkIxvMLaIbe2cY8G7jj1c3S0uZHHslmWf33jlyc6eHxwGa2G0CPoiIzX6HWRxALvU(jMnEkc8ATIFsSd4EGovNLvjA5kV1BqoPI5XYAhllfQpFAUEXuRc7Yq(YioFDHwiXRNXgoDeZegYcBve)1p3(6FiagJxykU)LnxMkqiJZsh3zPAtKkFGxJAsTBk8k6RCAq2zLYZHkTcXjX)BGAFtgNk28YfAtcfmU1DD3AzyGT9c1mbf8bfKk2sdoDGEJjeVJhIZAR1T1e5d9QDM04Sq25Yf6G3qV4g6eB8I76EX6MOscky6uvS5WmzLuyttCGLfFKG2rIRC)TEQTj8TJh(w2Kqn1PHoEypE8dgFGoVpqsrLy9LjEP2NRS5PTTeTTHW4H3X9WjpgdKp0bbL5MpG90fhpTV6BysHcXu9jtXLH7V7RuAfMC(7cv4QqZgVSNY4KWDfxhfUIlMAG1g(rD7jJe0xRIB5JRxLiY0uiUsYV43JduEh(m()mPM5ppqzE5xooxwCEZNxhzvjVpp(JKvqDu9nhE2yKjOUZhuR5DlrcRvDfvgZA32SweDQYk(K9dgRyh3kMove)7Ok)jHqof449(jptUCm40C3aXq3rBaRzFZmkCdoQ51Gi9oQFY(EmYEVZEsi9jxuDYRzJ8oMCqH49WcF0(J4YQB(T3nt9zLVOMv(GV7dJJXQlC5bQiZhMnbvD6Gk(tyHl2s2jWK7dmsva04INV4(iVqhEbqC(fwy0pqbePXdE72hf(c0vOVBckEVeuu8SfLT1oz(92tZFKQ7WiGKhTFjtA8abaDq9pd0InuW8SALgPv4o9Ix8syeqZZ1LPi0xS7pkHK6ouD6Z5LldZTC(oi8SWzvDaj51aQAjE8ph9fGLBJrGfwQk)95JW5H2uJO8L3v0np7jtNyxzsnXB7hNin1NfsLwOyAHIHretlzmc4cJR3lXoZPgVM8Q0OxvaydqsxhiH)7PibmrXNIswdYDQQ9vDQQpyS9DEBFXzcKy3LoLqoyjZbiG3yVIV5lJjVJBYZmR0RHMg6k9B5s(ceu9zQn4QolYXseEr3DG8Irwp)pLMvwxHUi)R98Fh71SZiG1e(P3t3gKLIyDP(VuPrtrzmAp5WekcOBgsdVQQh)PSO1hTvdlyzUw7Upgz2wC0UyORkSrRc4LVJndGNbWZa4za8kBFa9KV0pfqH8bUwVNqgz2sJbB0Gn(gGn2xfXJi)yvEY(JLXegcHJgW3Uo4BSxGxmHxJyobUSHB(dBp)ZPMb3knJFu3SUWGJbM2at)watBqr70OOdjsJHc0SzD2vUlE7P6VBr5XAhlpE60VmF2lWicj6jW2IesBlMqkJckmoPVLq8JPtIp)pLX5G4KyAO5Zwg5HHd9aZN1M9Pk0PMJW)3SukAuM(Y8krizwO)u6eKv1lNS845GqCl)TjkgEYjzW61aICtiPjUxvtWs8G1SzKWzHKM6Hko4XqkH1RHpNndjn70A0SE5Cvy9BzprEoK04FuXWlH3dzBcE(pKuZpjuZIYQ0xVq8IKMink0HsGQIXH4g7Zkutk)eYfbEvOnrIo8fLDy9SMylsBIfD80eNpl5Hrs8tWA44rv0vIQe8Dbf75PoSTOK3VvRs3InKVfBaHlEHmUyIXq1ChmuWOGfqJgvkvmEv5IXRdzmELyJXlNogBcFmMVMPYjKXeVdXPovfQwqJmCol9uo6uOjvMSgtuiXjARPcPvJ0zVuYjIjAL4CYfArHG41dfItgXbvjMdQ16pS7ORUcnzSOQluOGfi5DzuS1(0MpnZZjaYgYaK5UHvLcit6JQwpssCOaCPA6wudFlQHWf1W4ITa)qQNGiVPAmVMvZ9r3Wns30DsFR3kDRVx66TzAHDtNetiUs7SycHgLl6GXexkhs(gsIKgNPBTZK4oPA608kmmA6eudRc)M(kNkMBIX2Is9y87Qpl01s0qNX3)w77lUd(QaK26RN0e4CEGd3DUEHdqDIoKbjOtJemPQhugRpH8ntPW0OXHtJdvYMTU04GM6S3uFDJZEh3zx1brwLP9QkTwEr8A5)xfTWfVOF84Q3PRPQBc072b6v9mLvpRwJ9ROdxnGdmnEj3AVKQEq)uHX5FiRPLA)U6MV22svMKRTHYef0TJcQ6J9GHonfU(bMJyTeI0uU2YuFctAEXuPzd4stTKPz7XMMhv8rk00xJzZEoMh1uPYFQvwh1qPMxoNAAaaU1aav92u5EYdSqaTcPBAS73A7UQByUiSUmJCT5KtJr(wBKv)4elJzoBe1C((KBoFtMg9kWoNMWRBz4voGzQxl)tqDI49lZe5j7CLY9o0WBNDdI78nkA5QqDNMiM3KigEBNqGJ4LtRA9Ofpww(P1uW(Nxd6)8Y(u(y8jf5)tjpG8BbbG(gfAR9UhAfoa1eNFlJZjFTsIxSCwuBHBC5rTjVh06YrO1MKqvYsO5dcVz0e6Bw8OMt4PslATeMcnxdRmvHwLM96IwBqC64ioQUDF(VdO5L9rQE95suJRXT21q1NNBXzBW5wiNVkUIunQXJ4w7rO6RPoZAZ)AaOb(3cMi9YMJ6yz0Bs943K6sgPxMYJ1E1uBsjCBIa5M8U6(0Subki1jNkoAkQJLvXWjkI8BiQKG6wcyvzb2TllNuQYBGuBzivvFHQzB3QsR866cX0Y4J1L7sVmL3GpAWhn4JVFXhfFNfz4Jk2esn55ubMv8DgsA9560lt9nyPgSunyPkj(uDmFAzuFQqeQbVUJJxRKbo4z9tPF3aVruJ6Lbk2Yy6nKDuVS(Gby3aSBwK87vqxuYRmMe(cKYINzqWCKEf6C63SApHz05KQPQkMsCISy90dfondUdcwKUft6y4Ug4aAdH7h)7WTE(ENEEWFnmc(cmI2ZN))(d]]
)

-- (1.0.0 settings) each priority's stable id: the store keeps its setting values under it, so a renamed pack keeps
-- them. Hand-written, never changed.
spec:RegisterPackIDs({
    ["Combat (wowsims.com)"] = "rogue-combat-wowsims",
    ["Assassination (wowsims.com)"] = "rogue-assassination-wowsims",
    ["Subtlety (wowsims.com)"] = "rogue-subtlety-wowsims",
})
