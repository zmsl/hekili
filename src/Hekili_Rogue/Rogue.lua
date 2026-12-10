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
-- END generated settings

-- The hand-built lists this file shipped before the wowsims.com packs: a saved choice of one falls back to the spec's
-- default.
spec:RetirePacks({ "Combat", "Assassination", "Subtlety" })

-- The three priorities, written by `make packs` (tools/make_pack.lua) from APLs/packs.lua and APLs/*.simc; edit those
-- and run it, never these blocks (tests/Forever/rogue_spec.lua checks they match). Pick one with
-- /hekili priority <name>.
spec:RegisterPack(
    "Combat (wowsims.com)",
    20261209002,
    [[Hekili:TZ16UToUr4NL8hxlSh4y7eFUHOa07Dx0EArZ2)AfAl6yvllzijNZgaJ8SxsrDHKMd1fl7OCkXI9ahsXzgYzMpsrs9nFY8FD(dUOe88VnD80poz64VmE805pK8Yo88h2HwUb9e5hbOTK)9pgUDbk51hh(9WVh7TnE0YWTw0N6f)qKlvsl275N8ZbZxOuOX7WlN)W)(F(x)p)5VUmvwZFyTNRlM1aC8saD81xFmzn(1hZk76vHr4NXrV(OlEfAVp5X)9)R)(Rpsk(1hleWEVRPkm(6OWN2JV2Dx81OD(XxN1MrK)y0)nomW6dePhHcI9jwSl53HuT5f)6Jix3WGFh5hBWVep61h)tOe0xvyfd)h)8VseY6KKDXF96RFYlz9(fud)APh1IitIPnDbAS7YpF70zFA2iY4xu4kpFY4lAzIxyq8ODry2WJ9cFKl2zL)(OOxE9xoQ(FY(AYV3ID9sq0Q(W(ySt4QvopT01EI6geNGr(jRfF0p4TY(Qf7xTAuw1J2VBqmojXl4PyszOOehVaNSkleSn(zu8r6LkS1mPSji87bdY(JDltUZUqOzn1zTOitTWWamzeBB9euXJRsuRrjj4iNL7JIX1uC8nrHizLKQ020T5AoGWjpMZUWJDN1x(LsqHk24TCdvueF6t4KrlrX0gY)elr((oS)0X3lo5d0SF7TiVGeY)7G)TDHSbZcLsTtwXoOOTKSqoPH2UyF8A6JpCiye1abrXAIt4oCaoAqIhr7JTgqJGdj9lIzqqfize4GK7MzXRRipInKi7xwfUCFmB8JkWNEzKF492SwnkRjKS14eEr9ekkkKikUgpC4vWM5bHQEgf4rQIev64I2sGqHm)bx5ItZ7Y0hjVtOhXe0XbcdjgtwpiVLPbfhuiVbap6Xdg51thmSgOVhb1HOUR7TNyDyycYNu0ONwtKM)lexDK3g8iCaAHp2fYO0B)IIkRfldd9Dj)sU6imY9fRbmCnX6CcW)wcv2cd2eyYDOigskBmwJEhuHEpCL2(pPxLlDbi8JeUyTsYwSYJf9sIqCw4hg6EKC5QssOC1CSe5Nr6izkuPKufQRqUfXG3z)PzLoAciCWMJ8VSsZCRdZfSlgLS2zlkAtUypKBSr73LSpk3HLfzLxi17l4(t7YoR2h9II8TRa7)h0m0KQqHYLJ50QuDAv3G(GIMLlCwJK0Cz7yAdOvdirzppAcx5KK7RGE4U3OT4qaAOmf6VyYe6rBiiAQCV5D(yFVLeO9axhxYpYurwDCrAml7WqDnJ59LQH4)lcyKLxEekx5kcsL8A9AlFauyI0I0c2Kb4MdwegM4SjWBfbnLu592ZoavZTG1CdyntvutbKKY51SVHhQ6ZJPza9bJv0OOjk5UimbJBdkpP8kfLwM5KvAbYA2dJCj9D6YjXorKv6ib3PSwwKJCv8HoI2LwzvyFYvtM1JSs047L7aU7zZEBzvHvUY7P1jozI5UQ0JLfG5lwMRxmZRWVYQVmwi9vsdPr9C(WzJ5Mduv(mqIzrEg2FFaoMSSDs)lF6ziCvtWsppyPERnq9aVgZK53aIkgaoZo)eTf1WKwP4ue)neo2KlOIVUcH2MubtyDFpSwfgyxV2ttsHysbTHD0GtpO3ysX75P48(ADVTL6HE4Gjnbl0xP5edWBzuCldInrX99OyDtuPafmBQk(A4MSsjSPjpWYsmtq7iXzU)2mZ2K(2ZtFRAsO2g0WgpSNm5wtmqVpgi9rv49vjEL(NZS7PR9eDTJWeH3ZJWPxvLeFStcwvy(q(DxCYSbWhAgGbX18PZipJWFpauALUCXJ3v60DZhVSNXfKiCQDhKo1oUwqSgXrD7PJLSxRYdUuOxLkYSsOHsQpl7ddbVHdCX)CLMhppeSUIZ7xOkHO5JBJQMu0NN8r6kOoaFyOhngzsQ79j1AUvx00AOJOY4w73U1YStiV4923A8I9CVy2urIxnSIB5cDxGJ35NEjclWGZQDnMaDhTg9e)1acim4GMl4IYZO(E7BOh4(r3YLb0dQo9U(rVAwojHK3HfFN9hjpRU53E3m1NvXIAw5J(UpooMyU4L7zISyy2Ku1RtQe3HfHClv7atrmWyOeOjL3iZDrEHoIcGg8lTWOFCsimr799O9YRyPQ3ztvaT9SIlu7wc0g9BvOIzdULImoS5BUz5BkWDfGvMcvgo9Sx8sCesZvlM7ry3U4FqY1gOB3Yzx9yHkmhF57G0ZYGv4es618dATBIxD(fOLBItqlSGE(BkgHlsTzor1RBRSBE017o1VYvAA02pozAWBYrTwby2dfJJOUw6yeYfh3SBnEEqnzX21rPNvaydqsFhir8B)ifmb4ZMjxHcBxAt3f1BnR9R)htuUjaPXdkNQOaeLBhdiVjpWNaNXL3ZD55Uv25oZYDv(9OPEHdqFQDdpRZUCOcHx2DhQ(XORZ)NYQkVRWw8)5EEXdx1UnfG3f(P3th)JfqUUY4xM0yLaMJELAycGe62H0iAQ6XFQkB9oByybZwI8oaJm)vF0UiPZkSrNc4v8MCgapdGNbWZa4v17bCL6L(bafkM4A9EczK7vAmyJgSX3aSXbqKNYqvLoq9UTCF6oXQNKpKYsnyY9Dm5yVaVyk7pXTHD5d3I7nFXNvnhCwwf)O(o8sdog0Bd69Bb6TbfTxJIoIknoIIZMpyh8L7TNP)OivNRDO68Px)L5p8moIs1GsSrjLA7IPKwPKbtk6BP0Iz2K4Z)d5mZiPiofn)HLrEe4qp08h6Y(un6uZti)3dzezPk7L7sLqRS0(zKUiVPxnLckYuJen)TPadpfuXyZuGmdosvXnqQGNEgBOAuWSJuvDBnh84OUXMP4J58rQAN1a16vWOJnxZEYSbjv5Fey4LYoK8QqKLiPT8tsTS8zbJ1lfVm1sYYcDy0lRCEirzFgWmzuVOqg4zHCjP2Wxa7WhFlN4ztY5pKEjgt9Lq(2SNNQMjJb1JEINSdzEYsdlRqU(a1eRlmdZie7caVYvtiSsfxRSoLXkBjLv2coR8ejTYuNbeimhlwk5b0yrvYMLNv6S88WNLNjcT80z0Y2qPLfRnRAoTmn6qE(tOu1sARriy5kWrNslP28DzQbv3zzbmiTwKo)fiTsMAvYtcxAfLcs0oaeNkIkQwmvuN1F4FZXMk00Xc51ea6HkistXqgGTqit9zvEmtu2sQOSimSUCrzAFuE1lv6V779kq69lT7cT(PuyhPzhGzZsn0zPg(SudHw2b0VPE(38IAXIwwd3EIwU)eTDdkU07qrNVffnBpkK2KI0Cc51ZNNtiPuHSdoxCLu05BihDAcMUWbttLFPT2UQgahJMobZXce3maCLhcRdORySqU4UMtYFDel)zI9V0X(qBsQoG0oF5ZMeNJtCeoH7tCaQx0Hmib9BKa5TIc84h4Iju)wwaUgnbCAcOsFlStnpOTb7Tnw3eS3Zd2HozQ6mTxDzn0tI2q))QSfH8f9JhN9oDdnDtIE)orVU7yn8SAToUInC1ckg1eLCPJsQ7X4ZeMq8HkvR0)D2DFDTNQkj3yhLjlOFNfu3ZoIJTsLo(bUTyTcEkvT1Y1EkrLEYmvAlOQuTCvA3rwPha(KqA7LCTD3Y1dAAu13GnRdAyS0tNYsnaaxAaa5dwfcaq4gEWdb0jCAQXVFP97qNWCzADvo5gt5PgN8L2jdFfiRI4tBfZN((K6tFtMg9mq(PM0Rlz6v5vbMf1kEJBVrZLcw1(kveDOHwu7h8I6Bt2Ijv49qQGyiPugrDVd6Lx6xX5Raix1Zb7QEAF6JCXKY0RQIlc)LGFvFBYzhO9qf6ekw1KNFjZZPzXqF8cLHXvN1MErpBkfS2yoyfKewlgeEZyH13S8rnBDtTwnAfeXAHfwBMyToQ98IwBqC65ioqhBV43ZKaQtxqvRDixTAIzU0XmYNaCEmt5UzieVOM4poJu5QjI4shra(9IL5Tfp)FwM)LGPxpTjVoufpX0mIIPPK96Pz8eRhMJyQGKyKyjM3vNGMfeOGYGCM4yLaNldrvmaz(TevsYCRaSQQe7ULUyQ04nqQDmKkevuK)Ey1AjzNxiMogFSPCd7Pz8g8rd(ObF89l(i0NSoWlH0qEKvIIkFNHK2CUK90mFdwQblvdwkiXYw0NQpZYwf1YkL4AGX75W4GuXHiRQQ8di4nI6zpnSYogQVLSp7P1hm49g8EZANFVc6MKEDJPPViLSKAoeSa5pLCm9MwV7YCYXKwkudZiMsESE2EfNvHW(dltNLPDmsxdTpznLBn)B4nE(EV(4W)sye(zCeRNp))9]]
)
spec:RegisterPack(
    "Assassination (wowsims.com)",
    20261209002,
    [[Hekili:TZv6oQoow4Nf(tgI6sua3I7MQus9OzRBnZDgnvp)LuMedKHqckju3UKq8Sp2XzX2y7SqGkChRw9vuE54J957C8A(Mpz(Vn)zxqcC(3MoE6hNmD8xgpE68NtEBhC(Z7aoBaRq)iaSf9V)CCmio2laK4fgC8LHFp87XEBJh5eU1ex438dbUybUyVNFYVemFHqzhVd6m)5)9)8V(F(ZFfqlY5pV2Z1fsQhm2rDl(1JVKSgE8LS0UFzye8vy0XxCHlb79to(Yp)V(7hFbLm6xCYzV39yTi((OWv7H37Ul(EWo)47ZQ6i0Fm6)ghgyEhQrIabX(OUHl63H4g1l(4lax3WG)a6hBGVfp64l)jqc4RcuMH)JF53qczDsYU4VE)9R8swVFbw)VNROMizI05PlaJDD(8dtN9PzJqdQrHl98rJ9ahSQhpAxeev5fGeRf(axO9s)9rrVD8xpj)FY6E0V3cD9ss713TpgAhUCP9khxRjIRqCce4NSMTO35T0AWI9lxokl7r73zedts8cwfJsdeLy7fyNLzHGTGVcIpPDXcBnrkBcc)EGr2FSZj5rRcHMvv71SImvdddGOrST1tqffxKOwdssGr2o7JIH1uC0vrGijPK2OTPBtvDjchvm7DHNAoRV8lLGGMyJNZgSOq20vWKroGyCfPlHdW33M8N2(EXj3HJmyTf4fKG(FB4VVlKmyw0Oy9KKSniAlYzKsAGTl2hVgx8HdLIOmyefPk2H7GbWiJepuRp20aJGdr9lKAGcoG8iGbjpoZKUTwbIIctG3Tm0zFmzeB4WbYL9bMSEfe4HYcbLSDbBrXeL1MgdCHPolzThYzHrnic6uR3qKYqkvrntTKheipdjffR2REBKF4twC57egNyAOUhjRdHhJFYAI5HHjaFusJwTgjn)3q2NiVnWrWaWcFORmLsT(ZkQSA4eg67I(fF2rqG7BMgKGrS5zha)9eSSzgSrX22bIiH)iJXkAxJkA3ddu2)r9QCPZe39eHZMlNSzZ8ur7GeI9c)Wq3tKlvwCcLkNtLi90iNitMm5KktEfYTad(O1NMvAOrrod2CI9LKAMzDyUGDHGK12BbrBYf7HCLnA)UK9r5gSmKvEIyRpJ5pTlBVCF0Bc83giT)FqXqtAdYKopMtzJQQvvnOBuuTCHtQexlxwpsRjPwgiu2RJMqLoY5EGSc39kTjveGgktM(lenlC0guenrM38oFSVNdk0EGRTl6hznrwEuinIMDyOQQrS(C5GS)fagE5LJqPs)eqAQpqw0PCpRWWe7nbElrHEqz(K1SdYY5bP58bP5mvqof(VcNeW6d0(1FEmgU0huwwLcJQYTequaHnGCe8abPwcZYsTimuwHbUO(oEbtq7i0Yc4InimxcaHplAecREPuwf6hF2OPiqR1k(j(oG7EYuDMMvOLl9wToXotmpwv7yAkr9ztZ1lMyvOxgYxgZG15AHuupLnC2yQjme52kX)ZOW(6VpagJwykQ)LpxMSGqAWsphSuVjsfpWRqnj2njOcdPtdspRuroePvkob4VHYXMuGk68keABCf0W6(oSwumWUEHAANcwNcCf7ObNEqVr7I3ZDXPT1Q2AI4HE5GjfGf8oxotaElrXTeeRrX9DuSQjQeefmBQk6COMSsyytTFGPjRNGYrIlC)TzQT29TN7(w1KqTf0qgpSMm5bngO3JbslQaRViXl0(CHnpDTLORneAeEphHJFmgj(q7eOiy(q6txCYmd53WKefIQ6tNHkdZFBivALMC27cL7QqZhVSMrbsyUIRdCxXfvnqAd7OU10XC6Rz5T8X0RsfzwkyOK4l(9WqP3Hpf(Nk1C88qP5vC54mzXGMpToIQsrFEYhXRG6G8Bo8KXiTtDV3PwX7wc7wl7kQ0M1(TzT07uMv8jRh0wXEUvmBQi23rvXtcbFkWX78tFMCfXGZYDnef6oAnyf9BMrcm4GIxdIW7O(jRpGISp4KNeIb(IQtFnB43XKDsiApSWhT(iQSQMF7MzQpZIf1S0h8DFyCmsDHo7jISyyw7u1RDQypHfgFlrNatbgySmhOjLpFXDrEH2Scad(5wy0pooeA0EFhTx(EefTNnraARzfV(0TOqB4xJFfZg8aoY4WMF4ML7uG69Yk0fQeo9QxSdmcO4D4sveYtX9heFndvNwo5D6YKH(6lVbCplbRYDiXpZpzRDJ9DMVa4SjobSWuw5)qXiCHRnXikEDBLDZtEl0P2vQutrB)44Pj)qoQ1kaZkummcBAXJraxyCZEI15GA0ITRtJErdaRdK03dKW(HsKgmrY3ysEdYCCPn9uuFqV2V(pMO8qasXdcNQOiik1jgG2jVKpYlTjVNBYZnRK7DM47k8J3s8chK9DPn8Io7YHkeEz3DO4IHxN)pLLvExHS4)l98Ihg0UdfG2e(PBPR)XuIVUq8lrAKuK6JoqCycjo0TlsdRQQo(tvERpAjpSG(irUbIrMV1hLls6Ig2Otd4vStoDapDapDapDaVQ2hWaXl9tsOqwhxZBPiJuBPrhBuhB8Di2OHmMgzOOuneFAlpLEsSQzedoVuDm5(Em5yVaVym)grDGD5d3SNnFXNvnv4SSm(rDp8Cdo6O36O3VhrV1rr71rrhHLgfvOzrd2LU5ERzQVksX(AhQ2F64Vo)5xHryY0JJegXK3wmMRg5uyusFlLuiZMeF(FmN7brjr1qZF2jYdfo0dm)5USpvJo18e0)9CgvnksFPEuj4ml1FcTcsR6vtAESCriQL)2ujdpfKnyZAaEoke3eFqwtqtaHnSzeWDH4M6HAo4rroHnRHpLvdXn7Sg0SEfCwyZBzpE(oe34FuYWlM)dPBcwEqexZpXvZYYkfRxkEEYtK4fAtixvE)quJ9zjQjHNcz8aVi0Niwh(I0oSA2tSdPpXYoEwIZFo9bsIXjinCY4AcLikbBxqYwHAcRlk45E1P0Uyl5DXwq8INjZlMAmKn3bfvmYzbuOrvsjJxuoz8YqkJxiwz88PLX2WlJfRzQAIzmfDWp1Pmx1s6KHbSmq6OtPMuBsBmvH4NOTHkKsnsL9sk3iMQv8ZjxQfLcIvpKioreiuTyqOoR)qVJUMk00XI6UqHs2GKfYizR9znFwMNseKTKjilGH1Lkit7JYwpsQFix4s50UOcExubXlQG5f7aEIunrrEv1ywnRH7JULBKUT7K(AVv6oFV0nBZ0C7Mo1NGFL25(eCnkJ3bLjUsUK8DKmj1GPRnyIFNuTDAEjggfDcIHvcUXq6uXmtm2vuRhfUR5SrxhrhDAS)1g7ZVd(6eiTZxpP2X5uhhMRI9mhG6fDiDKGEDKGP19GYOXeI3mLetJcaNcav6MTox)G2c2Blwxd275GDzhezDM2RU0B5zXVL)FL3cJ)I6XJlENUHQU2rVF7Ox3Zuw(SATgxrgUAbxyQrjxBusDpOFIWyWhIAAH2VlU5RRTuvj5gBO0Eb9BVG6(ypOOvtURFG6iwRGqnfRTu1hZOMNnLA2co1ujPA2DSQ5bjF7cT91y2UNJ5bfvQ6NAL5bfuR55ZTM6aax7aa192uzEYd0Ha6eY3uB3V22Dz3WCPBDvg5gZnNAJ812il)XjwfdD2kk682KJoFxMg9cWsNA3RRP7vraZmul7tqDk)9lt55j6CLkqhk4VZ(bbE((4TODfUfCfyHKCEe836SSfAw(kyzNVsclGEjOb0Z7B0JctYZdOcEz4xdIa99XN1q5Lk0jCbQ2p)A6NJ)mK4VX4CV2syC1ETPp0ZMYvOnMSqLYwOfdcVB0f67M)OIJUPwRgTcgdTqdRnLHwNM9YgTwhXPNhXr212Z(b(mVQV(0MYPODiPIQXmxBmJSpi3YtZGbViMHkUGCoQgrCTreY((PZT2S3)pXZ)AqjPN3KxhQIqtAgJM0uwj98uEK2lNmtQGnt4OZKBQBqZuwqbHGCI4iPi3xwgNMiXZVLrL4u3kcwvLJD3YRjvQ86qQDCivzFtQ57dRwlj7YgIPJJp2usm98uED8rD8rD8XB34J8VSI84Js2esdj8uoUu8glsAZj90Zt91Xs1XsvelvkdOw0NQpfOwfhOY54QdJ3ZdJlLkoyP)tHFabVtCK65fRSJd13sAs986d64964961oFRg0nj95gJDFbcPZZ8qWmSFvYP8Wz9ElZjNYUMYQygdkshRNCwXzzWC(W88UyAhd11a7twJjbY)gCJNV3Xxg(xcJGVcJi985)V)]]
)
spec:RegisterPack(
    "Subtlety (wowsims.com)",
    20261209002,
    [[Hekili:TZv6oQoow4Nf(ddrDjkGBXDtvkPz0S1TM5oJg65VKYqmqAcjOetD7scXZ(yhNfBJTZcbQu3XQvFfLxo(yFoNpVMV5JN)RZN5cqW5FBYOjFC8KrFz0OjZNHEDpC(S9GLBbRX)iaSd)VZoSa5drVE65bFp87XE7IhUmCNfPCV6hcCjYAXbpF0phmFHuXgVhUC(S)Z)6V9F)lFnovAZNTXZ1fsRcmEPY25RNEgTbE6500UFvye8fy0PNDHRah8rNE(p(V)hNEgN8PNzeXbV7jnB89rHRpaV3DF89G9(X3NwRH4)y4VfhgyDhw(rGGyFSE7I)DiP98Ip9mW1nm4pG)Xw4RXdp98FgGaFvIEm4F(Z)kwiBqO9XF9(7x7H2Cybr1VxOOwyzIv3jlaJCx(5hMm9tthIhfJcx55JhNblrEHbXd3hbXvEbazVWh4cDw5Fik61t)Yz5)t23J)9oORhcqY6UdXqNWvRCwV01ES8keJGaF0g(IEN3k7EloSA1W0ShEyF)yic5fSogNgic54f4KMzUGTHVaIpRDjcBdvkBdc)Eq)0)y)s0J25cnTQoB4fzIgggaXJy7QMGYlUmrTbGqWiNLhIIHvuCSvrIiPPK0OnPBZuDfchxmN9HNBoRU8lKGKMyR3YTerHTPRHOHlbXKkYwILaFFh6F647fJUJGcyVd4fGW)Vd833hshmZBuIEst2beTdhhYinWUfhI3qk(Gbk9O6ZjkAvCc3ddGr9rE4wFKvFIhCiUFHvdmUaoIagGECQfBBTgeffIG3TkC5Hy6i2Gb9ul7JCz9ciWdNf2vYXfSdJ)PQn73ZfMeSK2E4Gfo1GkOZTEdWkdTu51mXsEuI86ROOe1E9Rd9dFYwi)LHXiR(67rQ6qKX4NShBDCac4JtA46nyP5)k2(e5Tfoegaw4dDvPu61FErLwJLHH(U4FjMDee4(QvFkyeFEobWFhrKn3GngBBpiIc)rhJ10U9lPDp2tB)h3RYKohU7zcNpxbzZN55IEjwiol8ddDptUmzjiuMCoxIStJCMm5YuqQC5Ll3CFWhT)00cdng5my7z2xAQPM1bzc2fcqBC2bI2Mj2JzkB0H9OdrzgSupRSejwFoZFsx2z1HOxLeV1tz))OMHMKgKlDrFoTnQUwv3GE)8QLjCALeA5I6rBnf1Qp2l7LHJzshhC3tvHBFL2IbbOMYKR)cXZchTfJOjZ8M15J99wIH2dCDCX)iTjsZJXtJQzhhORAuRVqoy7FUdJO8Y8qzs)mN0KyGu0PSiRWqKZ2aVvyOhCMpzp9OQCEqzoFqzotKKtE8R0jbS)aBC9NhrCx6cklVsr8QYSeqmGWwqMhCpjPw4MLMAomuAHbU4(ozbtqNi8YceWgKMl1brmlwpeE9sRSY1pXSXtrGxRv8tIDa3d0P6SSkrlx5TEdYjvmpww7yzPq95tZ1lMAvyxgYxgX5Rl0cjE9m2WPJyMWqwyRI4V(52x)dbWy8ctX9VS5YubczCw64olvBIu5d8AutQDtHxrFLtdYoRuEouPvioj(Fdu7BY4uXMxUqBsOGXTUR7wlddSTxOMjOGpOGuXwAWPd0BmH4D8qCwBTUTMiFOxTZKgNfYoxUqh8g6f3qNyJxCx3lw3evsqbtNQInhMjRKcBAIdSS4Je0osCL7V1tTnHVD8W3YMeQPon0Xd7XJFW4d059bskQeRVmXl1(CLnpTTLOTnegp8oUho5XyG8HoiOm38bSNU44P9vFdtkuiMQpzkUmC)DFLsRWKZFxOcxfA24L9ugNeUR46OWvCXudS2WpQBpzKG(AvClFC9QerMMcXvs(f)ECGY7WNX)Nj1m)5bkZl)YX5YIZB(86iRk595XFKScQJQV5WZgJmb1D(GAnVBjsyTQROYyw72M1IOtvwXNSFWyf74wX0PI4Fhv5pjeYPahV3p5zYLJbNM7gig6oAdyn7BMrHBWrnVgeP3r9t2FaJS37SNesFYfvN8A2iVJjhuiEpSWhT)iUS6MF7DZuFw5lQzLp47(W4yS6cxEGkY8HztqvNoOI)ew4ITKDcm5(aJufanU45lUpYl0HxaeNFHfg9duargAK3U9rHVaDf685Wsz69zVcit8sxpEP4fnkBxFYcjSNM)(v3HbhjVN)sMp5bc26G6F8Of71G5f3kniSWD6fV4LWiGMxYltrOpM3FyIw1CE70x6lxgMla9Dq4zHZQ6asYdfu1Q)4FP6lal3gJalSuv(pKpcNhAtnIYx5xr38SxtDIDLj1eVTFCI0uFmjvAnKPfkggrmTKXiGlmUEps7mNA8Y1RsJEvbGnajDDGe(p1IeWefFLkzni3bUw3ZH9bZr(399jkogHe)bPtvKdIYCMdh2R6ZeZyY74M8mZk9MRPXUs)8VKVWbvFzBdUQZUCSeHx0DhiVyK15)tPzL1vOl()ApV4XEn7yfynHF690fizPiwxQ)lvA0uugJ2tomHIa6MH0WRQ6XFklA9rB1WcwMPf7(yKzB9r7IKUQWgTkGx(o5maEgapdGNbWRS9b0t(s)uafYh4A9EczKzlngSrd24Ba2yFvCvYazP2x(PT8uYjXQNtneIsnyYDDm5yVaVycdjXCGDzd38NnF(hMndCwAg)OUhEHbhd6Tb9(Ta92GI2PrrhsKgdzQzZ6SRCZ92t1FvKYJ1owE80PFz(SxGre64tG3gj0)wmHEhfuyCsFlHcjtNeF(FkJ9cXjX0qZNTmYddh6bMpRn7tvOtnhH)VzPK9Om9L5rLqYSq)PetiRQxoT7XZMH4w(Btum8KtxH1Rbez5qst8bvnblfgwZMrc7hsAQhQ4Ghd9gwVg(CErK0StRrZ6LZ6H1VL9ezmrsJ)rfdVeguKTj4zsrsn)KqnlkRsF9cXls)I0OqhkvSkghIBSpRqnPmDixe4vHagj6Wxu2H1Z)ITibmw0XttC(SKNyjXpbRHJhvrxjQsW3fuSvO6WBJsEUxTkXn2qMBSbu34fYDJjgdvZDWqMJcwanAuPK64vLvhVo064vIxhVCIDSjm7y(AMkNAht8oeN6uvOAbH0W5S0t5OtHMuzAFmrHeNOTMkKwnsN9sj7kMOvIZjxOffcIxpuiozuquL4GOwR)WUJU6k0KXIQUqHc(KK3LrXw7tB(0mpNkjBixsM7gwvYKmPpQA9ijXHcWLQjUrnm3OgQBud3n2cmnPEQM8MQX8Awn3hDd3iDt3j9TER0T(EPR3MPf2nDsmH4kTZIjeAuUOdgtCPSr5BiDuACMU1otI7KQPtZRWWOPtqnSk8B6RCQyUjgBlY5JXVR(8zxlrODgF)BTVV4o4RcqARVEstGZ5boCxf7foa1j6qgKGonsWKQEqzS(eY3mLctJghonoujB26sJdAQZEt91no7DCNDvhezvM2RQeK5fXqM)Fv0cx8I(XJRENUMQUjqVBhOx1Zuw9SAn2VIoC1a2004LCR9sQ6b9tfgN)HSMwQ97QB(ABlvzsU2gktuq3okOQp2dgI5u46hyoI1sOKt5Alt9jCY5ftkNnGvo1slNThVCEuX3UqtFnMn75yEutLk)PwzDud5CE5SZPba4wdau1BtL7jpWcb0k03PXUFRT7QUH5IW6YmY1MDpng5BTrw9JtSmo(SrK857tw(8nzA0RapFAcVULHx5aMPET8pb1jI3VmtKNSZvk37qddG2nOa03OOLQscOTglGAIMEtIM4nRcbvIxCTQ1Qw8qA5NYtbrIEnys0l7Z8JXNuKkrL84YVfCj6BvyVU7LOvOtutC(TmoN8LmjEPZzrTfUXLh1M8wrRlDJwB(gvjHJMpi8MX4OVzXJAo9NkTG2siD0CnSYSoAvA2RlATbXPJJ4O6M)5)gHMx2hWADPL0wKxsn(m3AFgvFtVfhicN)ICsU4ksBPgpIBThHQpb7mRn)tiGg5Fly10lBYRJLXjk1JuuQlXMEzkpw7vZhkLqikcmIY7QlHZsfOGuNCQ4OPOowwfTOOiYVHOscQBjGvLfy3UuJsPkVbsTLHuv9zTMTpSkTKSRletlJpwxEq9YuEd(ObF0Gp((fFu8XzKHpQyti1KZufOJX3ziP1N3uVm13GLAWs1GLQKevZ7tvNfvlJgvfcCnW4DCyCLS5bpdIk9Bq4nIMvVmSYwgQVHmT6L1hm49g8EZANFVc6IsEXYKWxGugbndcMJaTqNtLNv75qJoNGovvXusyKfRNEwXPzWD(WIu3yshd31ahqBi8i5FhU1Z370Zd(RHrWxGr0E(8)3p]]
)

-- (1.0.0 settings) each priority's stable id: the store keeps its setting values under it, so a renamed pack keeps
-- them. Hand-written, never changed.
spec:RegisterPackIDs({
    ["Combat (wowsims.com)"] = "rogue-combat-wowsims",
    ["Assassination (wowsims.com)"] = "rogue-assassination-wowsims",
    ["Subtlety (wowsims.com)"] = "rogue-subtlety-wowsims",
})
