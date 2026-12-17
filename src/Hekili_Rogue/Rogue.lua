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
    name = L["{spell:9512} During {spell:1316709}"],
    desc = L["Uses {item:7676} at 25 energy or less while {spell:1316709} is on the target and you have fewer than 3 combo points, in place of its usual timing. The default matches the simulated rotation."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    advanced = true,
}, "combat", "assassination", "subtlety")
spec:RegisterSetting("thistle_tea_only_during_eureka", false, {
    type = "toggle",
    name = L["{spell:9512} Only During {spell:1259812}"],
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
    20261217001,
    [[Hekili:TZvBVnoUr4Fl5lQw4w4eNx292fRdqFV3H2Tfnx)QvySOJvTSKHKC2nac53EjfLOiP5qjzl7OKsC4w4qkoCiNzE4lA0ZSjZ(Tz35JYWZ(2LxC5hNC5KpDXftMDx2ZBWZUBdA(k0JKFeHwt(3)y86hqzVC)OVh)90G1PJNhV2L(uphgJ8Ps6HTbHz)s0Sh0k00n45ZU7F)p)R)N)8xMxiRz3TmW3hZAaoDoqF8LxUpBj(L7ll78fXj4NWjVCVpEbABi5X)9)R)(l3tk(L75cyBW50om98K4h3Ip3Ft65OnHPNx2MXK)y8)nnoY9dePNGIsdjASp53X0Eli9L7r((Xr)oYpwHFoD8l3)NqzOVOrlg9p(LFJiKLzzBs)Y5N)yq2YTpqv8ZvEuxImjQ2NVan)JxD9LF(NVanMm)LeViiKm)IMNfehLoEtcMn9m9HqKp2Br42KKNF5x3P(FA65KFVg7hKHOv9HTPyV4fl8ECU)0j6BqAggfMTu(r)qWIPN9W2flgxw94TBCsXzzbrpMskdLK5fe5vwjxWtXpHs3PFPcBjtkRII)EKt5FSzE2xNYfAzt9wklYcnmoctMXw3obXFCDIAjkldN4nFBskULItSjAejRKIoDFg2cnhq4KhZBt8UMZ2l)AjOPlOYKecGJsdEc7fKHxNUp9JgXOPZwfmFfvEehOhXzJNJsPTw8jMJcd9y)PxyqA2hOqntxJcIYi)Vh(hBIzwoPEMvShkznjKxqAO1pSnDj9Xhnc091rsuSM4fVbhHtCYci9(fUo0WLyYKirniqqKWpCu2xVXvSVsci6qMQtWI45BtztIub(4ZJdJVDkRvJlBcbAintuupIssIjIsOXJgDgSAMlv1tOOasvKqapF0AcEnK67CMpUiiVS)ib5sJiMG21ByerzkhbvTSWZixJ8CaE0DNmQQNoz46yEebnGOMRBNoXnFugkKu04hxsKw4ZetDsWk8yCe6HqSpKszw)LfvzlMhhh6t(LA1jyK)ZUomqu568IW)iJkBPjBcM8gucd2MnhBOFDAOFZpZ44NmQQKU06f7iC5AvKTCL7k65eH49qyCS)oYvOkfHkuZUsuC5VDKPuLksvQoUC5(Gc4ycMbpw9EZrBQ9cilheTAhJpR0sB(OQE1hJYw6TgLSQQpZRgjjB3KTnPYAw62vvi11WriExuNqlOlgXci4sJ9N7mJuwmtTK92kMH9wSn5znH3NboDNBWsumeKkx1f3yNAQxnzJD4nRs4SgP0Z1TJ1BaTYHmx)04jcLtWsod6H7FL2vaWPJYuA8IjBwjzfX7rZmn3VQsAPEFNSf14TzEPr(EuqwUJBoFMknmyozzhYd4t(rP(uwNGJoBy4ySzmxfLAiolCVlv5vfGiuo13s17sXg)oAC6a5cQUtoG9V9EAUqz)8rRkxUScQpooZBvuWcYAHKkVD6n5q1CnynxbwZLAQHVGI2DLm9kTl0uO6clXqXzgcJHwPRuuQkdhMSK1kufI4zAkTg2QSu(cLLpmYNmtrpNc2lzB1czCpdT1Y8NuRs0HswVmklU(PwnzhoKtDKER6aWFlB5yx3g0YfbpUmZRumFTP(X1fq9LlZpiLzSe3f9NVqkYqPhkIremT3CHWwA0fLdeUYbIWHBJWPKJOrgFvB8aArnRZYa3zPDBmt)eVb1Kz3a8kCa3wL4UC41uUjwU404)nc23uWPsSoUq3NqbRB9q3TwhgyFVXFBqHCqbTH90KZay0ydXh4H4I2AD3KHr1oh2zYGZcr3puh890lEpDITEXdDVytluPbfSCPkXAewSslSPnoW1vosW4mXrE82n12g(oWdFBArO91PHnFmDYKRT(adEFGIhvJ1xN41AFoYMN(2s03gcRh(a3dNMduzHyVmSo3CYAJ1VKbHh1JmWO5Fs9147a(2rPhDu8skNCJd8RsfyCj08lVH8ms)nCxx75iNrakjeq10(0Be81KExU5kVlxHwq0gzJ30lVqrFDRFjksJQcrwwc1JuF6pKpcmPyecJekTkSyeyD8uerQkPGIDBJUMWhZt(iDJy5WVI8DMJk8HpuFlhfpb(8H67Dkx77Ds)R25kx5xuVOUfhf(CLcYSC5ArYAJ92Ioo4rhnK3Lu8rO3mO1SoSnR1OafRYPZmE70RDOV52ImAKMaAEzXKtVH)60pAJBh8g4Y1PLt1sEwJrVP90nHfzamFbQYAxIjRRLSe9OyA1b4GKBiNW0U0YTtVIM1h7KyyGEAoNzAX)3m7lWLVJVfHOVhIttjQlE(wMi5tZ2GQbDqL8TyjfBP7wU4(axafanjxizidI9Kfa15xzxJVJciQqJcwVjj(jSVN6Sxz2(aTHwaujX07HiQ1OF4j(y5go5LWEPVvrkbrbR3UUmvHmlJZKAzX2LPPKMhPASFQ32ngAETLq(4AatbvLlDsnxhO0y3uwG3YJl0UdhU7TsBXZgI4z1jLUUB(qx010B4FccRjlEr)uYAy9(RPR9nQ7VIG6dkl8rtOfKS2D6PG054eKHpgdHhH99y8UbnLRq7(oNyFSgsvytcG3aHN1oRWbK0COf84Bs(VpGMVknd9Gl0ZFfFgMhAZmIaNbKpm35dIPWUkuAH327Nin4LVBCp(aZL1cnfNqn40zoKpoTBFGnvU6Kdz1SQCKHLTWldD4f5VHoW7b6R34ODtPoTBxMChMRT7iC47tuF5pYFEnIlGWHwfUPOTBG(uITM8bUjVYSYYPdwSR2VRx9BNa6twE0rD1L8geE9WDK(hJU7)FQSQQHc7ibh71fZpB)Umirt4NEl9orDbI116)YKgReWy0Z0dtaeqVFinYQQz8NMIw)6uyyb7fL8gaJS6arg3K0rf2Oxb84NVZc4zb8SaEwaVMohWz636hauOCGR7BjKrHJ0yXgTyJVcyJGV9Ur6k1r)TTCBX9ZAMSKuIsTyYdDm50GOGukljjCHDvt3Y3ypNYceGZkR496z4vMCSO3w07xd0Blk6GgfDmvAceU5urNDWd3p9gZVGs9XA5nhp9YVo7UNWju(HvHcHPueAkLPHvuysrFRGlJlxeF2FOIoDjfj0rZUBEsaboman7U(Cm1Ib1SmY)Dxj7dRtFfs1eAL16pJPCfv9M5Nvz61L0ZF7sGPho)52ToqL2DPDXvqDHiN62XUrdD8s7QRB5KNaF72ToExI6L2T30HUnGtdVDVNduPWxAN)Xw250Yv4M3UPbAeGGA8jaRmLSFf7hzs)L2YFwPL1plyixT4vzkygyGhJAYvHdiD2Nbutgt6kbeCu4kyQom5cWr8U5GLi7ap7UIKOTWSczMlF(I(rflrCWzIiH7rMeUwXkluymqvrv8hOHftjKhcah9RleqSMKERxzG49KcI3doi(ajH4cJbesTa1ZQybmOrnYoXhv6j(4WpXhjck(iZqX7dffZ3az)WrXCX1oskUWBSTlMxtfwsoNNbAnQ1MwtGXfkuBxMhqHmQrM8pa5j4cTsD9)ATOwqY6bG40r(zTI9Z6TXJ4jM7QqlMlu3ecOfIZmYsZmC)4QoYe)42ab523mKl3NT1uKBXmI6MRA07491CaiDKwm5OUzqtBDENnm)oBMQ4WGQBmTAcOyzdLL(HzPyd0uSbEk2arfF8yBzZ0T8jDG0kfUJ3y2EELz77DMDQV0SE)wZ621MPCVzfrqqx3KsNkfljy5BKrMFfPKzRZ0P2zQThoUPnCcyymmiygwa)ghWnfkTfT(IGAf876oNU2tK6Q13)u77dDxeMas79t2ydC2nWrkPloWjObXaYIemSrcA79aj6tiFtqght5gi(wZmbBJubBZXb7RZ((6RBD2h4o7Q3XyLZDBw2RTKe9bXs0)Fv0Iu8I55JJ(GUJQUnqFyhO32xBp8QA7TFfB6ApyuARxYP2lPTVqdMWK8p011ATFhDZxFBPAsYD2qzJcg2rbQVelOOabM3vntroyQd2TB0sT(bTq7P8s9btm17bZuBKAQ7pUPoh4JDAFtF79l)TZn0OMZnt3CdeuTEgQ(usr1hroQwpjvR3NwXYBrth6OPT9TElL5uI4P9cnwBT7Ny7(vqVC)A8JgZd(EKLRT2)tT93u2aZZ)qTCD9Er21Vnz76xL9zCe47AB41Pm8Qo77zETYj5(vQVhFHipD3Fh37WatypmOc7xPOL2sg29nBy3l0H9HYh2MieBigXgKsS7iNy3nsXUBSIDVql2wyVxfyp54pf0p1m5a68g1FtfY7nbGzTpguR9H9fUl4tQYT2A(oJofKR9Rf(mxL08I66f(12gNFkJZPrXQzHrvuBTBCZrTf5uDx5F7ota3GmWnFs4vJcUF1IhnSLHgp5b0eQtJ0WnxXBnpC3S2CSbXTardCGiOmKr(RiTXRYQRe1DpYu3wFMtTpd03iz9fAP)l7sCLOJjrEB9io1Eeq0vrL1wovByr(NcE((Ww8kVjwcRB0ewxP67dt5jApmdH1afHPWryVPElZUqGcADYzIJvcCSmerHbe5VNOskQBdGvnfy3VKfwJkVfsTNHuH(uZRoEwR2s2XfIPNXh7kZGFykVfF0IpAXhF7Ipcr9yahcPJSiUcbf)gdjT7mj(HP(wSulwQbSu4xa6iDfBKxXBIyXvcCTW4dBy8Rb5ihzo1w73QZReXJFyyL9mu)EY94h2yWI3BX7T7D(TkOBwrYOtdFrA5i7kiyjsTlBxYTUDz6E2Uuwnudl5dyrSE2DfxwH09dRYIWfdmYqdTnBjLsJ)B4vbHbVC)O)sCc(jCcBKp7)n]]
)
spec:RegisterPack(
    "Assassination (wowsims.com)",
    20261217001,
    [[Hekili:TZ16UnoUv4Nf)hvlSdCIZLz2zW4aSf92UODBrZ2)Afgl6yvllzikLzdGqE2lPOefjnj1fl7OmLyXoWHu8Wd55C(49VLZx(BlV3hKcx(RxD5vFC(vZ)0LxoF59PVShU8(9GvBbpH)reyh(F)jecGqbrG0G4OxFy63I)gkyhA2Q4DUKp(LWyGprGpMfeM(ZrlFuPSr7HRwE))(F(x)p)5Va4f5Y73e47dPLdIwzUg)YRpKUb(6dLPDX64e4ZWKxFWhUgKfM(6d)0)6V)6d4KX)ssozbxq0c0fjXpLbVWFp6cW(q0fLfDg(pM9FrXrUFaxjjGiuiUz4J)DmPsdqV(aW3po6pG)Xw4lOzV(WFcKc(IcLz6)4N)nSq2KMUh9LlU4PG0nzps0)lK(uxSmX68NVeS6JxFZvF(hVemd3PMeVoie33dwruD0S9jqCHFeKU4XqGp0BDywsYlV(lhK)pS4c8V3b9dslA1Fidb9IxV27Pv(lMRUaOuiimDJ4N(HG1lM8y261ZkZEw2Ehemnni6jeonqsQxqKxzMmbVa(maDq9se2gQu2gf)TiNY)y)Q0VUGj0YI6TruKfAyCee3JTRDcI95Qe1gqAkmXBvwcc2sXXxefIKMsrL2NMnxX1iC8N5Tp(qZz7LFTeuufezIdbGrOGNHEbPWDO(upkeJIkBBWQTe5HDGEcMoBfarkn)xSceg6r)tVWau6hiWql2bcIsX)Vh833htTCc1mnzpqYoCKpN0a7EmdTH85tNQ191rqu0I4fVhgbtCsdW1(LUoKWLyCNiwnWir4Wpyu6xV1LVUEcKKeNc)W64vziA320Pt0l7CHSEgefGZc7365d2HbG1vNot8HfrML1hoYuqnOc6qt4uSYq)kwjlmN5kKNJMpLO2p9YSW47wiL)QyuQRJ5wKUgePp(UfZDZNMccXjn7PnyPf(c2(KeSfodgbEme6RtPmR)IIQSeRIJd9X)so7eiW)fxhkYNyEErWFpLiBHoBmq6EqcfRL2hBOEDAOEZNyS9JBvvsxaK)aHlMRKSfZ8qrVcleVhdJJ9pqUCzjjuUCouI8JzDGmfYusQc5XKlZhKd8HZm4rZ3BfyFTxagdpA7bgFAQL28Pv1QpeKUXBhizBvDMx1ssY2NMLuznlD7QsK4A4WfVZRtG1KrqObemPr)Zd6rktMQwIEBf9WERZsErr49eTD35gSefnbH0LDXnwPMQvt2yhwXQeoTqs1CD5O1MMs5G7RFE2CU0Xyjt09XdVs7Yb40rzk0EH4zyKSf79OONM5xvjnK33WZRmol1df57razzoU5SEkuyWk8Wo4pWh)Js9PmpohDAZWXyXOUks5GDwyExYYRkaHlDIVLO3fPHQzohFV2KlGDkhTOcPloo1BBuWA8qb4mVBXT56Y5gT5CT2CUsrom8uLdkV4AL4SfQohcljmBm0gALUscsRmCqmI9wqfGWefPwh1wMkBCIYpg4J7PiZTg6LKvHJZ8muMl1FsolEhkr9YOSy6NC24b4XZugDNCdWpJoAKRBdA56GN2K6vkMV2u946Qr9ftZparnw8tI8ZxkezivdfXiCM2BVKBeDvr5AcxDy23WSiicVScC7RACxDy6wNLrUZs7MxI6oEdQj1UPXRWr7Sk4hKNLt5C4yItH)3u9(MCov85XeAFcfSU1JD3AvyGd98ETbfIbfKcoqDoJGwJneFKhIZBRvTqEJQDUENjdolyD)yDW7PxCpDITEXJDVytduPafSCOk(C4gSsjSPnoW1vmsWypXjU92n12g(oYdFBAqO(60q7pwmF(nwFGrVpqXNQW6Rs8kTpNyZZqBjgAdH1dFK7HtU3oPHqVuOk3C8yJ1hYa3N6HByK7mr9247O9WbjlDKFtkNFRJ(tsut7IR4xDl(Be(B9vDTNJ4bIlDE4vD7lULZxt4OmZLoktUsG1grJ3IRUusFDRpefHwvHiltH4rQ(0)ZNQ9ICWfgXLAvyXuT5XUHeczjeuCyzuvewBE(hjtelx)jeFqFuHp8X6B5i5jW6pKp3PCLN7K6J25AxXZPMx3IJcFPsbPwUCLizTXEBrhh9OJgURGe8rDNmO1SoUnR1OafJYPYmE3IBCiNCBXTWJC)R8sJXREd(1fF0g3o6nWLJtlEtdzxAkYoTJ2hwCRvzdqvM7giECTKnGN4VvzACqYnCLOuo0YDlWJTWg8T(ErP1tZzIPb)F3mVax2m(whc(wieHWQlCvgvKSUzBq1OoOsCxSeITuTlxmFGl1fanpN7Uage7jkaIZV0Sg)okGOcnky3(K4NH(EY9EL32hDtOvdQe)17blQDGF3J)ZYnSYlU5sFNKucIc2LTR8QczwgtekzX0LjxjnpC2qFKx2EdfV2siUCnnDbvPlSsnxhD3IBtxc6wUCH2T4Wd3vAlE2yepR(ozRANpufDT4w2nWFhEWlYZFQHX7VHm230UFeb1luM7ndOeKS2D65a0kycWWBrG7tOphHVBqtzk0HN5e9TkiKH9sa8oi8S2zvFaj5o0QD5Bc(VpcwTfLcE0v33FnRhMfAtnIAwdiRzEW7bPWUYLAH323prA6h(UX54RPVSwOiycXGt65a(qu3EFjvU64fz1SQCIHLTWlJD4fXNqM29b6R36OCsPoTBwMmhMBSZiC87tuV5pIpVg(bqyqRC7uu2EDp)vRjFKBYRmR070bn2v5ZAv90j09IDNEshDjVbHx3CNQ(ZiZ()hkZQQPqxsWPECX8j9BZG4nHF690zI6QjwxP)lvA0u0gJornmHMa6(H0iQQMXFAkA9Rl0dly3OK3byKvliY4KKoPWgdkGhB9DwaplGNfWZc4106aMOEQFAGcfdCDFpHmYTKgl2OfB8naBu7P3nvvQoQ3TL7k2FwZCfKuuQftESJjJcIcqescIBd7Q6Uf3XEgLfWbNvMX3RRHxQZXIEBrVFlqVTOOJAu0zePXrsKl4D21U4(f3A(akvhRL3C80R)YY7FgMq40ujUWLqRLicL5kPW4K(1cU5TCq8L)XkkGfNexfT8(vjby4WaWY7hY2ulAultX)39LmMRk9L7QMqYSw)PS7kVQ3mNIksjS4A(xVst3dJZx7wfitvSKQ4ADvbppW2XQrbfYsQQBAzNhhhX2Tk(qYLLuT32HQnGrDSDVMdKPDwsL)Xww5K0L4t2UPbkeaNA8jnwzcb1YxpIevlPK)OujR)wTHC1IxMDBPGbEuQ2wgoaxzFwJAsjswbGGtc)2s0H5xQTfBMFBhqcUTULxM4Y7lUGUexgIk2wyiQsi2e0SKSUWlUkUmAdkX42tMXThuJ7rYnUfgdDG0CmIQKfWGg1iP5Eszn3tdT5EI4n3tmX52hMZLnXUHH6CzIRDCNBH3O8456GgQPOkbNZjATg1AtR5v3cfQTJ6RrHmQrM8p0sFTfAL8KcQ1IAbjQhAeNksjRvSs2G1E4xjBxfArFrBNJsnH9k0ZW8JRQit8wBdex7qZCTmF2wtDTf9iYtxY0S2oyUAFp2HiplWQoGcKrPr30tqUgyixduKRboY90r0VMz63ZAdPvkCh3SMEUBn9D7Ao37xZGVHnDBhBK2YMIiiTlTrSsfIL4S8nsgWVHSbS1z6m7mDL8su77CQ0yym0iOgwn(noAN3JWSqgkUrLZVR70j6aXNOwF)ZTVVUTm2eq6Gp5DBGZHbocN3)r2bnkAqwKGXnsG8gVP9Wy48je3SdJTPCdCUQzsiTrwiT54G(6S3xFDRZ(i3zx3501MH9Al)eFueu8)xfTieVyU)4K3O7OQBd0h3b6TD)Y1pQwV9RODx9GmJTEjNBVK2EPgOctW)qvvR0(DYnFdTLQjj3zdLnkyChf02tUIJ0xLVmehnR162ngrwDJMR8ekr(O5e5EqkYgzf5HJwKZ18oB67nhUFxD4CdfQ5RfOBUbUrwn5iFozh5ti9iRMFKv7tlz5TOPJD002EQ3cxoiE80bHbLT29ZTDx3H7xJF04vWEajyzR9)CB)LpAA(jiXUIDkPz5EXZYVpjA53K5zCcOAzB415m8IHLw61kEpUV2Wvnx1(3X8omqcZJdwy(nkAPT8W8qteZdctmFSuXSjUywhzmRLnM7iDm3n(yUBeY8GWiZwyV3eypX4pj0V2(kwQF2aIZnrdPoFky15J7XvZ5tktRZkEknNdED(TcFMPskoOUbHANTX5NZ4CsuSUN)uTBCZrTf3P6Us9ZDM7N1s(ZSoH3m2F(nlE0WugACLh66qDAKbOzkERPa6M1MtniUfiAKdeP7gYi(qjBCRS6khrpGKeT1N5C7ZiFzlQ8zQ3ql1VSl(rIoLCiT1J4C7rO9HHwATfVQn0i)ZbftFCdEL3ebv1ngQQRSm9XP8yTxp5u1a7ujrpvVRoLzxDGckDYPIJMI(yzDCuLMi)EIkjPUnaw1uG9WYtvnQ8wi1bgsv(w6ubPwT8SwnLStleZaJp2vsP(4uEl(OfF0Ip((fFuh5CPzriDKaRL4g33ziPDNeRpo13ILAXsnGLQ)aqNQkzJuADtCATuGRfgFKdJRLJCePZzLVvN3ioV(4WkhyO(Es71hxBWI3BX7TZD(9kOBAXLrNe(cuspZvqWcS6x6H8QC7UP7PhYwY6kyjv0YJ1t3R4Yme2FyzcSTOHHBAGS0ne209Vb3geg86dt)lXjWNHj0w(Y)3p]]
)
spec:RegisterPack(
    "Subtlety (wowsims.com)",
    20261217001,
    [[Hekili:TZ16UnoUv4Nf)hvlSdCIZLz2zqCaArVTlANw0S9VwH2I2wRLLm0Lmtae8ZEjfLOiPjPUyzhLPel2boKIhEipNZhV)nF68FB(tUGe48VEZ138XP3m9txF905pL86E48N2dwUfSg9JaWo0)(u6IeFyYRhEE83c)wS3U4jld3zJ)Ux9dbUyzTi1Zp5xcMVqQyJ3dxo)P)Z)6V9F)lFjUqAZFAJNRlKuey8sL1Zxo8CYg4HNls7QvHrWxGrhE2fUcK6NC45)4)(FC4zuYhEMrePExHR24RIcxNcVYDF8vG9(XxvuQjO)yYVhhgy)bK8JabX(i92f97qC95fF4zGRByWFa9JTWxJNC45)mib8fj6X4)5V8BiHSjjzF8xU6Q1EjBsxGv9Re(uBKmrQ7NVgS8J3E3nF(NVgmb1lgfUYZh1pdwM4fgepzFeev4fGKzl8bUqNv(PrrVE4xpk)FA2vOFVd66LaWz9H0yOt4QvoRx6oBQ8ceNab(jB4)0p4TA2OfPRwnPi7jP7TIHjjEbRJrPbIsC8cCkYKk4zWxaXhvVyHTHiLTbHFlWQ4p2Vm5HzuHwuuNn8ImxdddGOESDntq0pxMO2assGroltJIHnuCSfrIijPKxPDPzZuCfch9zo7dp2C2C5xjbjvbwMOqayqS3lqhVe4U4UupseJKkBR3YTy5HCGwdtMSeeJln7xSe477q(thFV4KpGHCMTd4fKG(Fh433hsSCC1mjzhq0ouqpJ0a7wKgVb)5JhR091ItuKI4eUhgaJSs8q1(12w4WLquNisnqGqOWpyqYd3BZwxRbrrHjWpSkCzAmPBB84rQLDgxwVac8qzH8BDCb7qGTQQtRrUW8iZI6dfzYPgebDSjCmsziFfTK5MZmjYZsXNIv71VoXp8Xzc5VmmoX2sFlsvdc3h)4SP2zJta(OKMSEdsA(VISprEBHtGbGf(qxvkLE9NxufLyzyOVl6xIzhbbUVABrq(4ZZja(9eSS56SraP7breSwsFSM61QM6nBK22pQvvkDoq(JeoFUcYMpZJf9sKqCw4hg6EKCzYsqOm5CSezhZ6izYLPGu5YJkxQpid4dJzWHKVZsW(kVaegEW2Jm(KulS5JlRvxiizJZoq02Y6mRSLeLUpjnQ0Aw42vMi21WIjENvNaRWJGqciOsJ8Nh1JuKmrT492Y7HDwLg9QKW7rk7UZ0yjYBcCPl6IRTs1vR6SXw0IvkCsHeQ5QYrQnfLYc1x)YKPmPJWsgP6J7FL2MbWPLYKR9crZWiAlY7rspn1VQuAXoFdnVYW0eN4axhmil1XnJ2tf77TenSd6dCr)OqFkYJXrN0mS0wmIRIqoiNfQ3LO8kdqysh7BX7DHBOkMZXpQn5CyNIrlkr6cdtC2g4TcnuakZhNDFMQCUtzo3QmNBKKdfpv6GYZUvkoBUQZGWIdZgcTHgPR4G0sdheHyVfucimssQvrTfPshNO4JbUOEk8CRHorPL44updP5s8NeZI1HIxV0klQ(jMnAaE0mLJFuSb4MsgnY2UgTCL36njofI5H6QhBBfQpFAUEXeJf7Ki)81Crgc1qEmcJP9(RzgrxwuUIWvlQ91pnagJwwbQ9voURkmDJZYa3zPzZlrEhVg1Ky3u4vyPCwfSdYtZPyoCuXjX)BSAFtgNk28OcTlHcg36HUBTmmW(EEVMGc(GcCb7PoNbqRXeIpWdXzT1YwiVw1otTZKgNfKUFQo4D0lUJoXgV4HUxSUbQKGcwmufBomdwjf20ehyBZhjOTN4m3EBNABcFh4HV1niuxDAi9hZMo9oJpWG3hi)tLy9LjEP2NZS5PVTe9THW4HpW9WX3BNeFOtcuMBoASXQdzG5tDqnm8DMOAB8TuE4G4LoYUjLtV3s9jjQODXu8BUh9nC)T6QUYZH)aXfop8YU9z3Z4RXDuMzchLjtjqAdVXB2nxlOV2vhIcxRkxKfPG9iLF6)zJvEroycJysTmSySY8O3qcUS4ckoUmYkcTnp9J4jILP(eIpQpk3h(u9TSe8eO9hIN7uM0ZDs(r7CRn)5uZQBHb(VwQGelxMuKSMyVnOJdE0rn3vqm(OQtg0ywh2M1kuG8r5KzgFC2Dw4tUn)w4HV)vojHOvVbFy2hnXTdEdCX40830q6LMcVt7X79ZV1Q0bOkYDdenUw0gWA2BvMchKmnxjkPdT84m0yl0bFRUxuk90SgPBW)3nZlWMoJVv(GV5dJJrQlCzkrK0Uztq1GoOIFxS4ITKTlxuFGRvfannJ5Ua6f6WlaSZVWSg)bkGOenYB3(OWxGUoI9Ef32hvtOvbQe717bjQDGV7W(zzAw5fZCPFuqkEbE7s3vCvH0lJrCLmF6Y4RKMdkBOBSt6EnfVYsWVCnfDbLPZTsnBlv3IBDxc6gUCHMT4WJ3vAdE2qepR6ozlBNpKfDn7E6nWFhAWl8ZFQMX7Vdp2342FebvluM5ndifKSYD6fV4LWiGM3IaZNqEoc)WGMsvOJpZjYBvGldZLa4Dq4zLZQ6as8DOv5Y348FxawUnobSWw13FlThMgAtmIkwdiTzE07bj3UYKAU32porAQh(U254ROVSsOXWiSbh3ZbCHXT79Lu6QJwKv9QYzgw2aVm0Hx4Fczk3hOhU3s6KsTA2SmPom3zMr4W3NOAZF4FEnSdGqHwz2PO09QE(Rgt(a3KxAwj3PdsSR0N1Q8PtO6f7o(So6swncVQ5ow(NHN9)pvKvztHSKGZ94IzJ62MbXAc)07PZe1wrSUu)xI0iPOmgDKCycfb0DdPHxv1J)ux06dZudly2OK3byKLlis7KKoRWg9kGhD9DgapdGNbWZa4v36agjFQFkGc5dCTFpHmYSKgd2ObB8naBu5P3nwwQwY3TLhZ3Fw9CfKquQbtEOJjh7f4fJjjiMnSRS7MFh7PuwadCwrg)OUgEHohd6Tb9(Ta92GIoOrrNGLgdjroJ1zx5I7NDV(dOuESww9Xth(15p9cmcZPPcKFlMwlJXCKRGcJs6R58WBXG4Z)tLualkjMkA(tlJ8qWHEG5p1NTPg0OMNG(VNkymxz6lZvnbNzL(ty3vwvVEofLNsyr18xVrr3dLZxBxfisvS4Q4wvvblpW2YQrcfYIRQ7AyNhdhX2Uk(yYLfxT33IQ1JsDSTVM9ePDwCL)Xgw540f4t22PbseaJA8jfwzmb1Ywp8evlUK)SqjR(wLHCvIxKDBjGboeA1weoavzFwHAsiswoGGZc)2I1HPxRSfRNFB7rcUTQLxK48NYVGUyxgSk2uyiIsW3euSKS2WlUsUmA9kX42rMXTduJ7jYnU5gdvG0mmIQGfqJgvlP5Ewzn3ZdT5EM4n3ZmX52fMZLoXU(H6CPIRzCNBU3O445QGgQOOkoNZrkTgvAtJ5v3CfQPJ6RqH0Qr68pusFT5AL4KcQ0IkbXRhkeNmsjRrSswV1EyxjBBfAEFrtNJsfH9Y1Zq9JlRiD8wBnexBFZCTuF2gtDT59iItxs3S2oAUA)i2HiolWYoGCKrHr3utqUAyixnuKRgoY98r0V6z63lAdPrkCl3SMoUBnDD7AU07xtVVHnTBhBe2YM8iiLlTHVs5ILyS81sgWVHSbSXz6c7mDJ4su76CQuyy00iigwf(nwkN3d3Sq6lUrLXVR90jApXNOgF)lTVVQTmwhqAVp5DtGZXboCN3)j2bniAqgKGHnsG4gVP8Wyy8j43SdTTPmnCUQEsiTwwiT(4GU6S3vFDJZ(a3zx1501KH9Ak)eFseu8)xfTWfVOV)4S3OBPQBc0h2b6nD)YvpQwN9RiDxDGmJnEjxAVKMEPgicJZ)qwvl1(D2nF9TLQoj3AdLjkyyhf00tUIH0xfVmeNmR1A3ogrwEJMP8ykr(K5e5oqkYAzf5(JwKZu8oB66nhUBxD4mnfQ(RfODMgUrwo5iFjzh5Zi9ilNFKL7tly5nOPdD00MEQ3Cxoiw80EHbLn29lTDx1H7xHFu7vWUhjyzJ9)sB)fpAA2jirVIDsPz5oXZYVpjA53K5zCgOAzt41Lm8IILw41YFpUVvZvnx2(3r9o0qcZddwy(nkAPP8WCFteZ9ctmFQuXSoUywfzmRKnMBjDm3o(yUDeYCVWiZgyV3eyp(4pb0VM(kwQE2a8ZnrbPoFoy15t7XvZ4tksRZsEknxcED(TcFMQssoOUEHANnX5xY4CCuSQN)uLBC9rT53P62s9ZTM7Nvs(Z0oH3m2F(nlEuZugQDLhQ6qTQLbOPkEJPa661MZniUbiAGdeP6gYW)qjRDRSAlhr3JKeTXN5s7ZiEzlk9zQ2ql5VSl2rIoNCiTXJ4s7rO8HHwyT5VQnKi)lbftFAdELvhbv1ogQQTSm9PP8iTxn5uvd7ujqpvVRoLzBvGcsDYjIJKI6yzvCuLIi)oIkjOU1awvxGD)Ytv1Q8gi1Egsv8w6ucPwU8SgnLSZletpJp2wsP(0uEd(ObF0Gp((fFuf5CPyriTKaRf4g33ziPTNeRpn13GLAWs1GLQ(aqhllzTuADDCATqGRbgFGdJRKJC4PZzPVvN3ioV(0Wk7zO(os71NwBWG3BW7nZD(9kOBs(Lrhh(cKspZLqWCS6xYX8QCZUP7jhZwYQkybv0YI1t2R4Im42FyrcSnVHHAAG0Kny209Vd3657D45X)1Wi4lWislF()l]]
)

-- (1.0.0 settings) each priority's stable id: the store keeps its setting values under it, so a renamed pack keeps
-- them. Hand-written, never changed.
spec:RegisterPackIDs({
    ["Combat (wowsims.com)"] = "rogue-combat-wowsims",
    ["Assassination (wowsims.com)"] = "rogue-assassination-wowsims",
    ["Subtlety (wowsims.com)"] = "rogue-subtlety-wowsims",
})
