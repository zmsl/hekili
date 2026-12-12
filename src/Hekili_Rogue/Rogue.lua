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
    20261212000,
    [[Hekili:TZ16UToUr4NL8hxBSh4yNeFUHOa07Dx0EArZ2)AfAlABvllzijNZgad)SxsrDHKMd1fl7iFkXI9ahsXzgYzMpsrs9nD80FD6ZoOy80VD3O7(447gF3OrJM(C8BBXtFElA(A0sYp8rBi)7FmyZmu8Hx6)9GVh5UjA48GndOp1BEbihQKMTZ1l(N9NotPqJ2INp95)9)8V(F(ZFDEISM(8kxhhmRb4O5a64RhEjEf(WlPLD7IGq8R4WdV4GxG25rE8F))6VF4fsXhEjxa7CVLQWOBddwUdFRZ2OBrB9IUnTndj)XW)BuG)GpqKEiYpYJyXoKFhq1MB0Hxqoob()oYpwJFlA4Hx(tOy0xvyf9)h)8VseYQ44TrF92Bx6gVA3mQHFR0JoGitIPn6llwmE29t(8C8KHKXVWGfUEKXx08y3a)OHBdXSHhRzEihS9cVDHHVD4xoQ(FY6wYV3GDCJr0Q(WUiSDWIf2lN7ynwDdIIXiV4vIp6hCxyDZSDlwmmT6H722lchh76VmIugkm2213oTYCbBHFffDKEPcBftkR9d(UFV0)y784hTYfAAtTxjkYelmWhtgX2unbL)4Qe1kuCmo0E(UWiCffhFtuiswjjkTjDBUMdiCYJzVn4y3z1LFHeuOcQmjPay)i3xX2UX4nrnrpkeJcLT2D(AQ8ibqlXXdNJIOTM)jMJ88Sz)PTNBu8hOqnwBqU(XK)3g)BBdyEobnZk2gfUHKYZjn0Mz7IwrF8(9bdF7jikwtSd2I9XH9IDjAF0GE00LaYGiXmiqqK0pSF8JtgWRRqxInelheSiy(Ui2GivGlFBOxWtwSwnmTjeOHOyErTefggqefxJ73)gyZCVqvVI8DjvrsbSDqBi41qMFVBCWjj5P6JKKl0Jyc64OH(eJjThK1YKiJ9kKxpGh94bJS6Pdgd6PVhb1HOURNSgpyF)yKhPOHlxrKM3BexDO7A8qSpAMh2bYO0B)IIkTfZdc8Ci)sU6qmY5Tb9yGOI1z7J)TyQSfgSjyYBrHmyB2ySg92Re9U)gT9FsVkt6cZxCKWfRvs2IvESONteI9mVGaNJKlxvscLRMJLi)0FhjtHkLKQqD5Ynpg8rRpnPWrtq89xFK)LvAQBTFMGDWO4v2BqHRZe7(mJnC324DHzoS0iRScPEFb3Fsx2EXUW3uKVDdy)FVMHMefkuUCmNwLQtR6g07L3SmHZAKKMlAhtBaTQhjk71HJ5kNKCFd0d3(g9aoeGAktH(lMS6HW1eenvU3SoFKN7Cc0UVJTd5hPQiToUinMLTVVUMX8(s1q8)5bmYYllcLRCfbPsEToTL3dkmrE5pal6PB37KwwR)60znYq8ccITx77UGmLaPYNSMShQMhaR5EWAUtrn54QkNC26EE82ppIMg3fmwrJIMTN5jWeG61OmKLBuuAr6FAP5tpK(WihsFNUaCSDiz5Asy2kRLfGixfFeIODPvw52NC1KPUjlNo6j5oGZo2sqgmOeRCH7YvX2PI5XY0ZGbaMVyzoUrmVc)Yd)YiHyDjnKe1Z5dNmIBICvPTa5F5GfyVD(4iY7Eq6FPgjeoIjyPRhSuTf4OEGxJzY8Barf9axEc)QfYRHjTcXPi(RpCSjxqfFD5cTjPcMW6UEyTkmW2Eb0MKcXKcAdBPbNoqVXKI3XtX5916E1e1d9WbtAcwOV5YjgG3WO4ggeBII76rX6MOsbky6uv81WnzLsyttEWGbIzcAhjoZ936z2M03oE6Bztc10Gg24H14XpyIb68XajpQcVVkXR0)CMDpTTNOTDeMi8oEeo9Y9e7HTJXQcZ7ZV7IJN0d(K)amiUMF3eYZi839aLwHlx8mQLoI6SXlRjCbjch94EPJEKRfeRrCu36Urs27GItFvOxLiY0sOHsQpq(99bVMgCX)CLMfp3hSU8lTGqvcrZh3gvnjVpp(J0vqTh(eDpAmYKu35tQ1Cp4OP1qhrLXT2TDRfzNqEXNSEW4f74EX0PIeVFB5xvh6UahT1l5AxMJbNw7kmb6oCfAj)DzcimyVMBPJYZO(jR7P3AGJUQo9OhuDYfwKE)YSJdiVdl(rRpsEwDZVD1m13G8f1SWd9DpCueXCXZ3Xez(WSjPQtNujUdlc5wQ2bM8yGrqjqJlUwPBdDdSffan4xAHr)4KqyI276r7f3tuvVZMQaARj53k4neOn6x3rjZg8afzSF93CZI3uG7EmRmfQiC6v3O54qKM7hn3JWUI0)GKR1t3ULZU)0cvyo(YRG0ZIGv4es618dATBI3))zO5RJIrZga983NpcNNAZCIQx3wr38O7OEIFLR0KOTFCY0G3KJkTcW0hkchsDT0XiKdoQEx99SGAYITRIspRaWgGKUoqI4hWscycW3(tMcf2U06UlQpyw7x3pMOytasIhuovroik3ogqEtEGVJpJlVJ7YZCRSZDML7Q8JQt9chG(Eb7FwNDzFjcVO72x9JrxN)pLwvwxHT4)Z98I7VPzBkaVl8txth)ZaGCDLXVmPXkbmh9g1Weaj0ndPr0u1J)uw26JwWWcMTe5kaJm7vF0UiPZkSrRc4L)MCgapdGNbWZa4v27bCJ6L(bafkM4o4AczK7vAmyJgSX3bSXEqmatFvL2t9UT8uYoXQNPsKYsnyYDDm5ixF3ikFzXTHDzd3I7nF(NvnhCwAf)O(o8sdog0Bd697b6TbfTtJIoKkno2UZIpyh8L7TMO)OivNRTV88Pd)Y0NFfhsjNrj(7KYpFruA(uYGjf9TeIenDs8P)HmUSKueNIM(88qxcCOlA6ZTzFQcDQPXK)75uQ)uL9YDPsOvwy)mAQK30lNCef52sIM)2Dadp5Kxz9uGmNxsvX9qQGNqlRPAuWfMuv9qfh84i7Y6P4JzjtQANud16MZbM1xZUY8Njv5FSIkNwUeXywplqHa4mJpb4LPmTjVEezCtAl)SullEwWuUcXlttNmWaBgValdhqu2xamtgnwkaeCwiQtQnmEeyp(4BBfp1Co95KltzIBfYnN(8j6rglHVZPJfpBrA8SWWslKRpqnrz8hOUfZie7caV6xDy)tfxVTwL(pBi)F2aca9eza0eNbesnhLGk5b0yrLsnONvUb98qoONj2b90Ph0MWpO5RrSCccnj6OQtUwqFocbl3ao6uyjvM8qtmOQoTlGbP1I05Va5OZeRsE(4cROqqI2bG4urysvIXKAT(d)BWwxHMmwiVOaqpuoRKkgYaSvgPQpTYJj(YgY8L5HHvL6lt6JYlFPu)DxVxbsZGjDx5fqPB5MhTiZoFFp5vIKxEwwxkbzvAcqyIdvdZHQH6q1WDOTatNQNQtVOwSOLvZDcQHBfut3lOl9Mb167gu92oiP9dkjNaABuKuQq2bNlUu2q9DKounbtx6GPQ(sFLTWnahJMobZXce30dCXvcl1PTihsU4U6ZNITeHkAI9V0X(qVJToG0w)nemjohN4iCzcoXbOorhYGe0TrcQ6(PWhtO(LPaCnAc40eqL8YwNAEqtd2BASUjyVJhSlVxDzb3vzAVQsqRNedT()vzlc5l6hpo7D6AA6Me9UDIEvpoA4z1ACCfB4QbS5Qjk5shLu1dgGjmH4dvQwP)7S7(ABpvzsU2oktwq3olq(OJGYc4igwPJFGBlwlHsyvBTCTNYjSNmPW2awHvlTW2E8c7EGV(MMEFIB2fkEVMgv(LfCWEnKd7PZoSgaGlnaqvpmvHlXcpeqRqFSg)(f2VFp0jmxKwxMtU2SlRXjFPDY6U9L65y2grYSxNSm77Y0ONbEM1KEDjtVkUTZSOwXlv89YNVmxMNQ9vkp6qdd02nOG23NSftQW1qQGyiPugH8PodTqZI71S48va8y75GiBpTVYuUyszMSvXD9)sqLTVp5S90EOcTcB2AYZVK550Sy5tmolRTimU8S2Kl6zDz72At3TG8DB(GW7gH3(ULpQzRBQ0QrlHZBZTWkt6TvrTNx0AdIthhXb6y7f)KTeqDAdwXTfPfxtmZLoMb6dGQy3meIxuZXkNrwZ1erCPJiG(2WZ82IN)plZ)sqQUN2Kx7lJsEQhN8uxE190mEI1dthpLWhpseYZv1jOnacuqzqotCSsGZLHyLhGm)gIkjzULawvwID7YmpLA8gi1wgsf6Ron79WQ0sYoVqmTm(yDPH3tZ4n4Jg8rd(41l(iep)a8si1KYELyd0RmK06tBVNM5BWsnyPAWsb5W38(u1jX3YyXxPexdmE3gg)bqQ4qKaBv(be8oXYVNgwzld13qI(906dg8EdEVzTZxRGUXjx3yA6lsjH0MbblWVvXhZKSv7UmhFm)Wc1WuY3KhRNTxXPviS)WYu2zshJ01q7Ixr5p0)gETRN7Hx6)xccXVIdz98P)Vd]]
)
spec:RegisterPack(
    "Assassination (wowsims.com)",
    20261212000,
    [[Hekili:TZ16UnoUv4Nf)hvlSdCStINBikaBrVTlANw0S9VwH2I2w1YsgIYz2ayKN9skQlK0KuxSSJ8uIf7ahsXZ5qEoNpsrs9nBYSFB2tEGe4SVD74B)4KBNC74XJN9uYR7GZEAhyXgWk8pcbBX)7pJqaeYpeK4hf(2Zd)E03r(BrJweT1M8WVgeb8icC(E)GKFjC2CPYgTdUy2t)7)5F9)8N)kGvKZEATVNhK2oiAHEn(13Eozn8TNZk7MLrXWxGXV9ShCjyFqYBp)Z)R)(BpJlg)lb5S3)gIvGUjoA1E4nE7q3a2fGUjRPJW)XO)lkk0(dyLedcrb4UHh(3reL6JE7zGNxu4Fa)JnWxrJE75)eib8vjgZW)XV8ByHSojzh6R3CZk)K17NtS)BeEuBSmX284VSC5K53n9ZlGthHhuJJw6hGh7bliMoA0UyiUXZbjoZdaEq3Lb7JJF9TF9O6)jNBW)El0ZpjTx)H9iOB0YLURw45mrEdqjqqqYA(h9d(lDgmF)YLJYQE0(DwiysIF4keUmqCIRFOBwLfc2b(caDKEjcBnvkBcJ(EOv2FSBrYdofcnRPUR5fzQfgfcXJyBRNGkECzIAnijbg7UyFmcwtXX2ejIKwsQsBt3MP5keo(XC3fDS7S(YVucsubrM4uayiY)fORFcClQn6rIyKOSn(l2qKhoaAfmz0caI0A2NybiiWL(NUb(OKpqGHC2c8dtW)Vl833fr9CCAMwSliEloZNrAGTZ3JwtE8Hdvg(AXjkAtCJ2bdHXwj(yTp22IKUeHheXMbgjcN(bdtEyQnRUwbIJJsGFyz0I9i6W2WHdul7dCv9ci0hxfoU11dSfdaRsNwd8GPzMz6dNzYzgubDSlCi2yOpvrltDNhKiplfpkXSx96OGOhDeQFrekX2sFpsvhImg)OZe7ddtab4IgTAnwAbVI9pX(BGJGHG5bqpvgLE7NxuzTyruuGh(xIvhdbEVABrr(4RZne(7jezZnyJbs3bIPyT0Xyn61Qc9EyG2(pUxLlDoq(JeoFTcYMVYJf9cSqCNhef5DKCzQsqOm1CSezNZ6izYvPGu5QRqUfXGp48PPLoAmmD4MJ8V0sZCRdZfSheKS2DliEtUypKBSX73LSpo3HLfzLxiX7Z5(t7YUl3h)QK8Tbk7)h0m0KQqUYfJ50QuDAv3GUvrZYfoTrcAUSDuTPOvw4OSxgnHPCCY9avpC3B02mianuMC9xiEk)4nyenzU38opkWFbgAp0Z1d)JmvKvhtKg1YomuxZOEFHAW()Iagr5LhHYu(rbPetxX06xpDI0e5mi2C4HOOe3nH(lX4N4kF0z6bv1CVYAUtzn3kPMcqiPZK5Chl40NhtI57dglVrrsnY9eqmQ2gqEA4ajLwMRKvAbwA2dd8W9DYsmHUX412iaWjTwAaIyvSri82LwzvyFIvJNNdVGr0JIDaV905RTTRWkx6VADIBMyEOk9yBRW85lZZhr9kSRL6lJ5I1f0qAupJpC6yMz9KL2Qi)ZQW)gSpeIWRUg3)YNqwfsQjyPNhSuVvdiFGxJzs9BkIkSuoxo7uRf1qLwP4Ke)nuDSjtqfBDfcTnPcMW6(EyTmmWUE1MMKc(Kcsd7ObNEqVXKI3ZtXz916E1e5d9QdM0eSqEZLtmaVLrXTmi2ef33JI1nrLeuWSPQyRHzYkPWMM8aBB(mbTJeN5(BZmBt6Bpp9TQjHABqdD8WzYK7nXa9(yG0hvI3xM4L6FoZUNU2t01octeEppcNC9vscGUjqzH5dz3DXjtTuFmzkmiMMF7u8ZW93wkLwPlN)aDfop38XlNPmbjCNt3bHZPJPfyRHFu352Xc2RD5rvY1RsfzwjKqj5NE9HHkVicmX)mLMhppuzDfNWpxvCrZh3gznPOpp5JKvqDq9XFE0yKjPU3NuR5MErsRvDevg3A)2TwMDQYl(OZ9gVyp3lMnve)LbR4ETq2fy0UG0lwybgCwTRHyO741GvSx8hfHbh0CLwKEg1p6ChgzFWr3RflYbvNEL8ixgl3Ki87WcFW5J4Nv38Bxnt9zxSOMLbGVhariS5cxSNkYIHztsvVoPIFhw4YTKTdmfXaJvLanP8oyUl2pYLxaKGFHfg9JtcHjAVVhTxEPkL9oBYcODMwCfA3IH2iF)cvmBW9eKXHnFZnlFtbMl9R0uOYWPx8rlGXanxMyMhHEFI)bjxZs3ULtVSXCvyo(YRG0ZYGv1jKKR5NQ1UXFz5NdwSbLaMBR65VRyeUi1M6eLVUTYU5rxO7u)ktPPrB)4KPPEtoQ1kaZEiemM4AjJrapiQz3t88GA8ITRJspRaWgGK(oqc)x7rkyIIpuMCfYTDPnDxuV3S2V(Fmr5MaKgpiDQIcquMDma)M8k(s1mU8EUlp3Tsp3zAUR0Van5lCq1hx3WZ6SlhQq4LD3HYFmY68)PSQY7k0f)FUNx8WG2TPaSUWpDnD8p2kY1Lg)sLgTeL5OdKdtOiHUDin8MQE8NQYwFWrnSGzlrUcWiZF1hTls6ScB0PaEfVjNbWZa4za8maEv9EadKV0pfqH8jU2xtiJmVsJbB0Gn(oGnAPIUugkRul572YJP7eREA9qil1Gj33XKr(H(icJqXSHD5d387nFXNvndCwwf)O(o8cdog0Bd697b6TbfTxJIoIing(CZHnyx5l37mv)rrkpx7q15tV9RZE6fymH(bfOTscd0HiSBPGbJl6BP0Oz2K4Z(J5S1iUigfn7PfX(y4qFWSN6Y(un6uZsW)3tzKBPm7L5sLqQS0(PeXiRPxn9)XZEJyn)TBvm8uqpJntbIS6irf3PsfSu2ydvJe2EKOQ7R5GhdDo2mfFmpqsu70gOw)cwES5A2xKHijk)J1u5KYfO(XMzbseaJz8jfEzcxsYQhEoLK0Ypl0YYNvzkxP4fjIskyGlLvCfHdWk7lkmtkNpYbeCwOIsInmzSYESEQOSd5IYYEEwHZEk9IAscziMyDHHOgbFxqXRK1ekSuY1oRt5WYwsILTGflprASm1zOcKMHxlf8aASOk53YZkbxEEy4YZefxE6CCzBi5YI1UvnlxMgDio)QQu1sATHlyzGYrNslP2mGzQbv3zHvyqATiD(lLenzQvjojDPvukiE7qH4KrKr1IjJ6S(d7Bw2uHMowu31musTM8Hmk2IHm1Nv5XeszlzKYIWW6sjLP9rXfKOBDrhTAORJUO4kNY7sPqncZiOMHl1qXLA44snKCzhqjN65KZlQfZBznCllA5Ew02nT4sVRfD(2w0S9TqyJlsZjuUaFELYLDW4IRK2oFh5TttW0foy6wXxuRTRKrHJrtNG6yve3yPC1gCZ93vSyitCxZj(VoI5)mX(x6yFvBCQoG0oFjZMeNJtC4o17tCaQx0Hmib9BKaXTFs5rsWeti)LPu4A0eWPjGk9LTo18G2gS32yDtWEppyx1PvvNP9QltIEsuj6)xLTWLVOF84S3PBOPBs073j61DxQvpRwRJROdxTG2rnrjx6OK6E0(uHXfFit1s9FND3xx7PQsYn2rzYc63zb198IyyWuHJFGzlwRG7sLBTmTNqEPNm7L2c6lvl)L2Dey6bfFMiT9IV2UB(6bnnQ6B1M9bnSy6PtJPgaGlnaqDpmvUB1bleqNWZPg)(L2VR6eMltRRYj3yAq14KV0ozXJmLDIB9KHARyd1Rt6q9DzA0ZaHOAsVUKPxfaMzrT83Y270CrGLTVsfrhAOk1(bxP((KTysfUgsf4djfYiQ79oV8I(YpFLccx9CW4QN2NdjtmPiLRk5YVFj4C13NCwlThQqNq7QM88lzEojlw1hSqzyC1zTPx0ZMslRnMxwvsmRfdcVBmZ67w(OMTUPwRgTcYzTWcRn7Swh1EErRnio9CehvhBp)3WehQtxqFRDi)TAIzU0XmINaCEmt5UzWfViNmqoJ07QjI4shrO8BelZBZF()0m)lb7VEAtEDOkUJPzKhttja2tZ4XwVAEJPcIJrG5yUQobnBvGcsdYPIJwI6Czv0hJIm)wIkjyUvawvvID3sHmvA8gi1ogsv8QdKdPM)Ey1AjzNxiMogFSP8f7Pz8g8rd(ObF86fFufV5O4LqAi3YkqBLxziPnNFzpnZ3GLAWs1GLQKSzl6t1NTzRIUzfsCnW49CyCLuXbptRk9di4DIoApnSYogQVLms7P1hm49g8EZANVwbDtsVUXK0xGuMtnhcMJGVsoMYtR3Dzo5yImvvdZyjswSE6EfNvb3(dlYTKPDmCxdSpznHOl)BWn(b(V98W)sum8fymTNp7)9d]]
)
spec:RegisterPack(
    "Subtlety (wowsims.com)",
    20261212000,
    [[Hekili:TZ16okoow4Nf(dlrtlkOQI(MkkPD1EBgTBVRwM9VKYqmqgcjOet1tjH4zFTJZfBhBNleOc9AnAArzhFoh7Z58zhBNV5JN)RZN5aqW5F7(r3)XX3p((rJgnFg6T9W5Z2dwUfSg)dFWo8)o7WcKhe92Pxg89GVh5UlA4YGDwKN7nVaGdrwlo46H(z)5lKk2O9WLZN9F(x)T)7F5RrjsB(SnUooqAtGrlvQNVE6f0g4Pxsk7UvbHWxHHNEXbUcCWdD6L)4)(FC6fCXNEHrehCVJO2O7cdwFaENZ(O7a79IUlPvdX)XWFlkW36dy5hc8J8W2Td(3be95gD6fGJtG)Fa)JTW3IgE6L)mab(Qe7yW)8N)vSq2Gq7J(6D3T2fT5WcIPFNWJAHLj2Ch9LvRgV4HjFEjCYq8OyyWkxp84myjYnWpA4(qiUXlaOPl8aoq7vEhcdF70VuO(FA6D4FVd64IaKQ(WHiODWQv2Rx6mDS8geHGap0g(h9dURM2BXHvRgMu9Wd77hbrix)1r4YaHiBxF7KkZe8u4RGOc6LiSnuPS1p47(9t(J9lrpnntOjn1EdViJTWaFiEeBx1eu2JltuBaiem0E5HWiyffhBtKisAjXkTjDBMMRq44hZEFqr3z1LFUeKOcImXPaq)i3xH2Ui4UOMOhjIrIY26UClrE4aO1q0WLGisRzFILappB6FA75gH(abYz6oGRpc))2WFFFa1ZXPzAX2GWD4KEgPb2T4q0gYJpyGYW3(CII2e7G9qFyyFKlw7JS6tsxcWdIyZadcHt)G(ONMyXQR1GWWae8dRcwEiIoSnyqp1Y(ixvVc8DXvHJBTDa7WGTQ0z)EoW4mZe9HZm5mdQGk6chGng6tL1Yy35rjYRVIhLy2RFBOxWZtfQFzqeYQV(EKQoezm(5PJTooab8WfnC9gS08Ed7FcD3chc9bl8GoQmk92pVOsAXYGaph8VeRoecCEZQpf5JVoBF4VJiYMBWgdKUhesXAPJXA0B)s07XEA7)4EvQ05a5liC(AfKnFLff9sSqSx4fe4uqUmvjiuMAkkr25SkitUkfKkxDzYnlg8PPFAsUJgdt7VTG)LwAIBDqQGDGa0g7DGWTPI9yQXgEyp6qyQdljYkTqI3NZ9h3LTxDi8nj5B9u2)pQzOjwHCLlgZPvP60QUb9(znlv40gjO582r1MIw1hhL96WXmLJtU7P6HBFJ2IbbOMYKR)cXt5hUfJOjZ9M25J8CxIH29DSDW)irfj1XePrTSJd01mQ3xOgS)plGruEPrOmLxiiLy6kMw)2PteNiNaXMcpeeGS367UcJFIR85PtoQQMhvwZdkR5Ej1KbcjDMSPpWco95rKy(UGXYBuKuJupbeJQTfKMg2tsP55kjLMHLM8WahCFNSetODiETncaCsRLgGiwfBecVDPvwz2Ny1455Wlym6zXoGZb681wwLyLRCxVbzNiMNktpwwkmF(YCCJOEf21s9LrCX6cAioQNXhozeZSEYsBvK)1pZ)6DWhgHxDnU)LoHSkKutWshpyPARgq(aVgZK63uev0x5C5StTMvdvA5Its83a1XMmbvS1Lj0MKkycR76H1YWaB7vBAsk4tkinSLgC6a9gtkEhpfN1xR7vtKp0RoystWc5nxoZa8ggf3WGytuCxpkw3evsqbtMQITgMjRKcBAYdSS4Ze0osCH7V1ZSnPVD803YMeQPbn0XJPJh)OjgOZhde)Os8(YeVu)Zf2902EI22ryIW74r4KRVcYdAJGYcZhWU7IJN0x9XKPWGyA(9tWpd3F3xP0YD58hORW55MoEnDctqc350Du4C6yAb2A4h1NE)ib71k)Ok56vXImPesOK8tV(4aLxebM4FMstJNhOSUSt4NRkUO5ITrwtY6ZJ)izfuhvF8NfgJmj1D(KAn30lsATQJOY4w72U18StvEXNN(OXl2X9IjtfXFzWYUxlKDboAVx8flmddoP2nqm0D4gWA2l(JIWGJAUslspJ6NN(agzVxH71sFYbvhFL8ixglBua(DyHpn9J4Nv38B3mt9zLTOMvEGV7bJIWMlC5bQiZgMnjvD6Kk(DyHl3s2oWKfdmsvc0487G5(q3aBEbqc(fwy0pqjePOrU72hg8k0rOZNblLA3fUfqM8LUE(s(1Yu2B9jlLy6KSlH7om4i5lGOK5tEKGToO(BpA(7AWCTHLMeMho9QB0syiqZ1rM5rO3i5FyYw1SF70RRmxfMda9gi9mpyvDcj5IcQA1F8x3(fGLBJqGfwQE(hYgHZsTPor5R8lVBw4kHh7xzknoA7hNmn1BtsLwdzYdfbdjUwYyeWbgvVBAEAqnE56vrPxuaydqsxhiH)7fjgmrXNAtQc52W16UpSpA2Y)UFmr(2iehpiDQImquM9C4WEvFRBgxEh3LN6wPNCnn3v63WM8foO6ZZBWfD2LJLi88U7a5pgzD()usvPDf6I)V0ZlESxZ2wbwx4NULoajlf56sJFPsJwIYC0EYHjuKq3mKgEtvp(tzzRpnvnSGLzAXUpgz6R(ODrsxuyJwfWl7n5maEgapdGNbWRS3dON8L(PakKpX16wczK5vAmyJgSX3bSX(QiCLbYkTV8DB554DIvpXGiKLAWK76yYrU(UreoLIzd7shU53B(SpmBg4SKk(r9D4fgCmO3g073d0BdkANgfDirAmmc3u2GDLVC)0j6pks55AhlpF60VmF2RWqcbgkW0LeoSlIqiMcgmUOVft6MjtIp)pLY3J4Iyu08zldDXWHUG5ZAZ(uf6uZr4)Bwc9ykZEzUujKkZTFkvoYA6LtGG88)iwZF7Efdpze8y9uGiVqsuXdQublPpwt1iHVijQ6Xko4XqiK1tXfzssIANud16MXtK1xZUICmjr5FSIkNuUa5rwplqIaymJpPWltyJsw9WZkLKw(zHwM)Skt5YfVivwsbdSPCORiCawzFrHzsznsoGGlczwsSHXJu2J1tMLTiBwM3ZtkC(S4R6jjKHyIvfgIAe8DbfVswDibtjx7SwLfmBiny2aEW8mjcZyNHkqAgMXuWdOXIkLHmVOuK5LHJmVqKK55ZsMnHMmZw7w58KzC0H48RQsvZjghUGLEkhDYTKkZHMXguvNfwHbP1I05VusvLXwL4K05wrUG4TdfItgvivjUqQ16pSVzzDfA8yrvxZqo5CYhYOylgsuFsLfP0YgYPLzHHvLulJ7JIlir36IkSAOBJUO4kNs7sXqncZiOMJm1qsMAyjtn0KzlqQN6z1ZRQfZBz1CllA4Ew00nT4AVRfT(2wuV9TqyJlIZjuUaFELYLDW4IlL4pFhz(ttW0voy6EXxuRPRKrHJrtNG6yve30x5Qn4M7VT4brM4U6tDGTe3bAI9V2X(Q24uDaPT(sMnjoftC4o17ZCaQt0HmibDBKaXTFs5rsWeti)LPu4A0eWPjGk(LTo38GMgS30yDtWEhpyx1PvvLP9QkxKEwKr6)xLTWLVOF84I3PRPPBs072j6vDxQvpRwJJROdxnG4snrjx7OKQE0(uHXfFit1s9FxC3xB7PktY12rzYc62zbv98Iy4avHJFGzlwlH9tLBTmTNq)PNn)N2acqvldO2EuG6rfFMin9IV2SB(6rnnQ8B1M1rn8G65teQgaGRnaqvpmvUB1bleqRWuQg)(12VR6eMZtRlZjxBIu14KV2ozXJmLDIB90PAJ4t1Btcv9DzA0laLQAsVUMPxzaMjrT83Y2h0CrGLTVszrhAiB1UbBR(oLTuv(wT1iCvt207s2eVBviPQQxD987km)uEk4S1lbPTEEFrLmXKIS2QK7p)1G2wFVs71DUeTcZTAYZVM55KSyvFZd5HXLN1gFxrRlZUwBQDvj3UMni8UrURVB5JA29NkTG2s431mlSYe8Avu7LfT2G40XrCuDY)8FguCOoTbdW2IuaRjM5AhZiEiYPXm5Bicx8IC(e5cYqSMiIRDeHYpZSeVn)viGM5Fniq2ZBYRJLr)m1J)zQlhYEEgp26vt9mLW9mcKpZn1HWzPcuqAqovC0suNlRIbAuK53qujbZTeWQYsSBxwOPuJ3aP2YqQI3(Gui103dRslj7YcX0Y4J1LYzppJ3GpAWhn4J3U4JQOEhfVesnPNwbMV8gdjT(uu75z(gSudwQgSuL8vBwFQ6ewBzmwRqIRbgVJdJRKnp4jRvPFdcVtmA75Hv2Yq9nKuBpV(GbV3G3Bw78TkOlk(gltsFbsjF1uiyoocdvK1uR21HgvKluv1WeIMKfRNUxXjvWT)WI0tzChd31ahqBiCL5FhU11Z90ld(RbHWxHH0E(8)h]]
)

-- (1.0.0 settings) each priority's stable id: the store keeps its setting values under it, so a renamed pack keeps
-- them. Hand-written, never changed.
spec:RegisterPackIDs({
    ["Combat (wowsims.com)"] = "rogue-combat-wowsims",
    ["Assassination (wowsims.com)"] = "rogue-assassination-wowsims",
    ["Subtlety (wowsims.com)"] = "rogue-subtlety-wowsims",
})
