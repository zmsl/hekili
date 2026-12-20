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
    20261219000,
    [[Hekili:TZvBVnoUr4Fl(lQw4w4eNx272fRdqFV3H2Tfnx)QvuSOJvTSKHKC2lac53EjfLOiP4q9ILDu2sC4w4qkoCiNzE4lA0ZY5l)1L375MIw(1RU8Qpo)Q5F6YlVC59PVShT8(9UR26(e(hHU7W)7FmA3JUPV(W0Vf9Te)DjZwfTZM8uVee56rK0Jh8ds)5WLpQuOj7rRwE))(F(x)p)5pVkxwlVFJVNhI2auYkG(4ZV(q6g0Rpuu2fRJIrpJIF9bp0A3db4h)3)V(7V(aU4xFGjGd(xq6WKlIJE6a6cV9jx4Upi5II2md)hZ(VjrH2Fal9y3WKaSg7H)DeP38tE9bxpVOWFh(hBrVKm71h(tUPUFwHwm9F8Z)kwiBst3N85lU4j)0nhEKO4xi9O2yzIvTBU(MF6QB)P5x(JRxpdp)fhT2pap)6Uk1pkmz2(yeD6zXJbUEiN1bhIJF51FPw9)WIlW)EhYZp1Lu1hoKGCIwV25PvElMRUbjPi3G0nIp6h8xVyYJhWQtr1ZoS3kbLM6h(ucUm34uh)qNIkzcEb6z3KA9lryBOszBy03cTk(J9Rs)YcMqlAQZgrrMRHrHi8m2U2ji2JRsuBCttrXoRoeNGAP44BIcrsljVt7ZWMR5ach)yo7JQBoBV8RKGIUGitCiakmX)zKJFkAxsF6hfIrrNT1F1wI8WoqpHsNTYnH0A(NyLBqGd9pDc8ts)abQzXox)Wu8)7G(T9rulNqptl2XnEhoKNtAU7E8qYgYJpDkO7RLGOOnXjApkefBL6J79lTTiHlr4jrSAGHGWHFOW0VCRnFFf7J1HuzNG1rRoKqNejc8PxMfeD3cARMv0em0qskVOEYnooclkUgpD6ey1mtOQNDd9XvHdbC8C3HXRHuFRjEO8G8I(dhKlmIOcQU3WuSYumckBzUNrMc5zb8O1NmkRNmzyBPFebnGiMR7wm3oBAQBaUOzpTblTGxWM6y)TOzOq3hdqEqkLE9xuufTyvuuGh(xYvhJC9EX2IcIkwNti63sjYwyYgJjV3nMcBtNJ10Vwn0Vzt0o(XJQsPlSErnHlwRKSfRSUOxHfIZJbrrE1KlxvscLRM6sKF5VAYuOsjPkuhtUmFqoCmoZGdTENvU7R8cWlheUTMXNwAHnFAzV6HCt34SZnEBzFMvosIpSp9qCP1SWTRSqIRHfx8oVo5UMSyenGGjn6FwBgPOyQAj6TLpd7S(q8lkcVNaoDNPXsKpeekx2fxxNI)bwrj48jFzXLZUXAQo1qNr3I1SYEJ2ijvPQD0WnGwzHN8FE2CUYXGltGE4HxPT5qG6OmfgVi8UxI3IDNuyVzoALslX5B49SgDi1jj0ZHG6Y8KZMuotLe4VcVoe(b8W)OqFkQJZZNomYM2RMzPTzuxoPAWoDmVuz5vgOXvoXhv2lvY1Wm9yb5WlVrsGTpAMcTLofs42If5lxGkkk1zBO)A8k44kVBXTzq1CdynxdwZvkQHTmOY9sT4ALlpMR6ClmsadhdJHwPReO0sdhcVq7w3sy7jkkTcBTOu2Y7fpSRhEMIC6kKt8HYLFzEgkRL6pjxfVdLOEPvwm9tU6I1rVtEa4DGUjcB7g0Y1(pTj1PC54M6hBBa1xSmp)eQXIFV)F6sHidPEipgHZ0E7LCBetvuoq4kd)cfCieLGpyjE8vOKqqBgNLXUZsp3oPAlHg9MAibCtSa3mi)EZy1uSxCM4u4qof2zLZlJVoMq7tSHXpFS7NRcue0DSNhxXeuiguqA4an5mcgnMq8rEioVTUnlMnr74id27sJ3d5euhPhFpDR7PxTXTES7wRBLlfWIfRDXxd3QxkXrnXb22IrcANjoXJ3UP2MW3rE4R(vL6VtdD(yX853y8bg9(a5pQcRVkXR0(CInpdTLyOnegp8rUhoj3UsdqoPivU541gRE7fCpQdEGrYRMQl63c8T(solj)1yo)wl4xrmW4IR5xDl(ze(B4UUYZrmthKs0b2PlULZxt4DuNj9oQ5AbwBenElU6sj91U61SimQYfzrjeps1P1r2uWK9HlmIR0YWIPG1Xs9fHQeckQ3gvnHnMN)rYgXYGF1)1MJY9HpwFlljpb28H8BMkt5BMs9l)5ABXeqGx3IcdEPubPwUmLizTXEBqhh9OJAYNuc(i07o0ywh3M1kuG8v5uzgVBXnwK3TBEMAssSoN0i8P3qFzXhnXTJEdCX60IPqklB4ix9EY(G8mBMTavrTBq411I34(eF6cc4GKPjx3uU0YDlUMKoj1s4nqpnRj6w8)DZ(cSz74BDG73cqjjy1fT6avKSPztq1OoOs8wSeITuDlxmFGlHcGMNXLKN(roIcG48lTRXVJcikrJ83Tpo6zKNJ8Sxr(abTHwauj(eaclQDU)Md)JLP5KxC7L(ojP4h6V7WUIKjsVmMi0Y8TltY1nhC1iVeNd7108klH4X1aMcklx4KA2wqPNVUSBVLhxODhoS(TsBWZgJ4zvjBVQB(qv01IBzFAf7WlEr(e5Ay9(BiR9nT7VIGQdkZ9XGOeKSYD6z)KvOyxnFKjCpc97m57g0uMcv)Dor)iueQWKvaVdcpRCwHdijzzl4X3e8FF0D12Ku3hTHE(RzZWSqBQre4mGSHzTp0NC7kxP5EBF)ePbV8DJ7XhyUSsOjOyIbNmZ56Hs62houPRo(qwnRkNyyzd8YyhEr8Bde8EG(YTwk3uQv72LjZH5gZoch)(evx(J43Td)cimOvUBk6WEOprAJjFKBYlnR0C6Gg7Q87vw92jG(uSNEsxDjRbHxnCNQ(Xi7()hkQQCOqpsWPEDXSj97YG4nH)47P3jQnqSUs)xQ0OLagJornmbqaD)qAevv94pnfT(LfWWcMlk5Dagz5bI0UjPtkSXGc4XoFNbWZa4za8maEnDoGjQ36hauOyGR97jKrUJ0yWgnyJVbyJGV9UPQk1s9TTCx(9ZQNeOKIsnyYJDm5e)q)ec7pXDHDLt3I3ypJud4GZkQ471ZWln5yqVnO3VfO3gu0rnk6mI04is0f8o7GhUFXT6FbLQJ1YAoE61Fz59pJIj8ERe1itO(0ecdklPW4I(AohnxSi(Y)qjnbJlIRJwE)QyFmCOV7Y7hYXulgultX)39fSQSk9LlvtivwP)ugaMx1BM3zfPnyCp)1RaMEy8cC36az6eM0fxd1f8CfCh7gf0mmPRUPLtEC8iC3646eqmPBVTdDRpJEH7Ep7ltnXKo)JTSZjLlX5WDtduiao14hbSYesmMVFejZysl)jPww9SGHCvIxMbKPGboukxxgoa3zFcqnPmeSaqWjHdKj6W8lbhX1ZblEwpE595jrBUzfYmx8859Jmwc)GthbjpGmKCLIvui3yGOIY4pqdlQsioeao6xxiwzfj92GYSY9KAL7b3kFKKRCUXacPMJsDLSaA0OgzD5tkTlFA4D5teXlFIzE5(q9YSnqomCVmtCTJ8LZ9gB7I5vCJLGZ5eqRrL20AIzoxHA7Y8QvOUXzZz6Cya5)4C1uEdbvQvLGedJbeNk6rRv8J2GnE4pcDxfA(CH8UsanzmgFwyMH5yx2r6yI3gOIxyU4TbY4DOzJxM3FRPJ38Ps5TP1OBLzYtpDqNpRkVFuD7EV2E2ntXv(NxjVP6YzU8L8K22cmhmRHeM1WcZAOH5thxsRNmPpRdKwPWD82(651913777CFHFd(n(1TR8t6o)YJGGUQmPoviwIZY3iFt)gs40gNPZTZuBpyFN3SmGLsZOIAPbCKSa3qRW2lhk63LZrS7mw7arzTMGHZDWa0fROdzf0HTVNkZe4upWridsoYjOrXaYGemUrcA7LAX7tOFHXg4Ywn06REEUTrIUT5aJ(693xNFJ3)i37x(gul92BZ6GTLcSpkoW()RIweIx0pFCYh0Du1nb6J7a92MucqlZ1KLPPrrF4lBJxY52lPTVDgQWe8pu11kTFNCZ3qBPAsYD2qzIcg3rbYVynOOaoEfwopyoAIr2UBKUT6bnx7jSU9rt729G3T1s82dhZBNb8PC13KtVFzNEMMg1CMNANPH(TvZ)2Ntc4(eYa3QPGB1(0swEdA6yhnTTVqDH8cJhpDqiPBJD)mB3Vg61)xHF0yw(pGC4TX(FUT)6Y1zw2vQKjV7fvE)(KlVFt2NXjGnVnHxNZWRQVTaQxRyk8FT8B6NlYt193X8o0WZ3JdI((nkAPTu99qZ13dczFFSS9To6(gIVVbj87oY43DJYV7gNFpiK(Tb27nb2tm(tc9to1oGoVr1xmI4Eta4n8tbXHFCF)(C(KYmhUIVIQZb1H)wHpZujfVOUbH9WnX5NZ4CsuSCAzug1w5g3CuBEwx3v2fVZ0loi)IZMeEZiy83S4rnBzOXtEanHA1ijJZu8wZY4nRnNAqCdq0ihickdze)gzB8QS6knKpG8qUXN5C7Za9bFwDHwQ)OX4xj6ust5gpIZThbezCuATft1gAK)5GfZpUfVYAId06gjO1vIm)4uE7mn8FwdeGMedO9U6TmBdbkO0jNkoAjWXYq0GgqKFprLKu3gaRAkWEyPcTgvEdK6adPc95VxE8SwTLStleZaJp2vEp)4uEd(ObF0Gp((fFeIy1aoesh5iDj6x(DgsA35j9Jt9nyPgSunyPWVa0PQkwlRP3eTPlf4AGXh3W43aYIoImgUYVvN3iAv)4WkhyO(EYS6h3yWG3BW7n7D(9kOBAEYOtcFDvYa4LqWceTxADQ7UDz6EADc5gQHfSDmpwp9UIlQq4(HL5i58bgEO5EiDdHWM)BOT(b(V(W0)sum6zumDKV8)n]]
)
spec:RegisterPack(
    "Assassination (wowsims.com)",
    20261219000,
    [[Hekili:TZ16UnoUv4Nf)hvlSdCSZLzMDqCa2IEBx0oTOz7FTcJfDSQLLmeLYmbqip7LuuIIKMKsYw2rzkXIDGdP4HhYZ58X7FlMT43xCVpifU4Rxo9Ypo7Yz)80PtxCF6l7GlUFhy5gWt4Feb2I)3FbHaiuqeinio61hg)T4VHc2IMSmERl5JFjmg4te4JzbHP)A0IhvkB0o4Yf3)V)N)1)ZF(laErU4(1b((qA5GOLMRXV86dPRHV(qzAxSkob(mm51h8HRazHPV(WV8V(7V(aoz8VKKtwWfeTaDrs8tzWl83HUaSleDrzrNG)Jj)xuCK7hWvscicfIBg(4FhtQ0a0Rpa89JJ(d4FSb(cAYRp8NaPGVOqzg)p(1FhlK1PP7qF5IlEkiDD2Je9)cPp1fltSoF9vx)5lV5ZZM(PvRMG7utIxfeI77bljQoAYUeiUWpcsN)yiWh6Tkmlj5Lx)T9Y)NMFb(3BH(bPfT6pKHGEXRw590s)5ZuxaukeeMUw8t)qWQ5JEmdRoLzpjBNdcMMge9ecNgij1liYRmtMGNdFgG2REjcBnvkBII)wKt5FSBz6TZzcTSOERffzHgghbX9yBBNGyFUkrTgKMct8wMLGGTuC8frHiPPuuPhsZMR4Aeo(Z82fVV5S9YVwckQcImXHaWiuWZqVGu4w0HupkeJIkBtWYne5HDGEcMozjarkn)xSeeg6r)tVWau6hiWqZ3ccIsX)Vh877IPwoHAMMShizloYNtAGTpMHwt(8XJ16(6iikAr8I3bJGjoPb4AFQRdjCjg3jIvdmseo8dgLE7nU811tGKK4u4hwfVmdr72gpEKEzNlK1ZGOaCwy)wpFWwmaSU60zKpSiYSS(WrMcQbvq7BchJvg6xXkzH5mxH8C08Pe1(PxMegF3CP8xgJsDDm3I01Gi9X3nFMB(4uqioPjpTglTWxW2NKGnWjWiWJHqFDkLz9xuuLLyzCCOp(xYzNab(V46qr(eZZlc(9uISf6SXaP7ajuSwAFSH61PH6nFKX2pUvvjDbq(9eUyUsYwmZ9f9sSq8Emmo2Fp5YLLKq5YzFjYpM1EYuitjPkKhtUmFqoWhoZGhnFVLGD1Ebym8On7z8PPwAZhxvR(qq6AVTGKnv1zEvljjBxAwsL1S0TRkrIRHdx8oVobwrgbHgqWKg9p3RhPmzQAj6Tv0d7Tkl5ffH3J02DNBWsu0eesx2f3uLI)bwrjGZOBNpDY1oJnPgMm6oSIvvB0cjPk1LJgUPPuo4o)NNmJlDm4YiDFC)R0UCiqDuMcTxiEkhjBWUtkS3mhTkPH8(gEIMXzPEOiFpcQlZtoFuvpfkmyjECi8h4J)rP(uMhNNpTzKp(GkMJXIrD5KYb70X8sLLxvGgx6eFurVus)JM5Uy7PCLMcC0MYbRQaAJJt92efScpseoZ7MFtUUCUwBoxPnNlvKddox5CcMFLsy(cvNdGNeupeAdTsxjqcvgoiEaJnGk4NrksTgJOmv2WuLFmWh3trMAp0ljRAyeMNHYCP(tYzX7qjQxgLft)KZUC8G7KBa(z0bdDDBqlxf806uVQHvAQECD1O(IP5hGOgl(5W(ZtfImKQHIyeot7nt5MqHQOCnHRom7ByweeHxvdU9vnSVUrqSoldCNLdCArQTeg0BQHuJBIJ2j1WphdwoLZPKjofoKJ17SY5LXNhtOhsSH1pFO7NRcuSVN2TnOqmOGuWEQZza0ASH4d8qCEBDBgmBKX2rUEVldEpKvqDKE8hOB9b6vBDRh6U1Mg5sbSy5yx85Wn6LsCuBCGRRyKGXEItC7TBQTn8DGh(AEuPd3PH2FmF2SRT(adEFGIpvH1xL4vAFoXMN(2s03gcRh(a3dNCXIsdHEPqvU54XgRp9cUp1d3WixQJ6n63r7Pxswlj)2yo7gh9h1PM2fxXV8g83i836R6AphXtSx6a7zRU4goFnHZAnx6Sw5kbwBenEZVCQK(6wFmlcTQcrwMcXJu91tiFS2BAcxyexQvHfJ1Mh7kCiKLqqX(LrvryT5zFKmrSC9hH9E9rf(WhRVLJKNaR)q(KPYvEYuQp8NRCfpiDEDlok8LkfKA5YvIK1g7TfDCWJoA4YmsWh1D2HwZ6W2SwJcumkNkZ4DZV2HC2UfxtqYfeZlngV6n4TZ)OnUDWBGlhNw8QqYUvxKTEhTlS4A1YgGQm31q84AjRbpXFT304GKB4oBPCOL7MJhBHn4B9f3sRNMZitd()UzEbUSz8Tke8TqicHvx4YmQizDZ2GQbDqL4UyjeBPAxUy(at1fanlN7Ykge7jkaIZV0Sg)bkGOcnky7UK4NH(EY9EL3hiDtOvdQe)faclQTGV7X)z5gw5f3CPVtskbrbBZ2wEzImlJrcLSy6YK76MhoBOpYlBNHIxBjexUMMUGQ0fwPMRJURzUPBPDlxUq7wC4(7kTfpBiINvFPXvTZhQIUMFd7jcSfp4f59z1W49xtg7BC3pIG6fkZ9Ogucsw7o9CaAjmby4XsW9j03lXpmOPmfA)ZCI(ykeYWERaEheEw7SQpGKClB1U8nb)3hbl3Gsbp6Q77VI1dZcTPgrnRbK1m37bRuyx5sTWB7hNin9dF34C810xwluemHyWj9CaFiQBpaMkxD8ISAwvoXWYw4LHo8I4BCt7(aD7nokNuQt7MLjZH5A7mch((e1B(J472HFaeg0k3ofLTt37Z1AYh4M8kZk9oDqJDv(UBvpDcDpP4XN0rxYBq41n3XQ)mYS))PYSQAk0LeCQhxmF0HTzq8MWp9E6mrD1eRR0)LknAkAJrhPgMqta9HH0iQQMXFAkA9256HfSBuY7amYQfezCssNuyJEfWJT(olGNfWZc4zb8AADaJup1pnqHIbUUVNqg5wsJfB0In(gGnQ907gRkvh172YDf7pRzYmskk1Ijp0XKrbrbiclgXTHDvD3I7ypJud4GZkZ4h11Wl15yrVTO3VfO3wu0bnk6eI04yXY58o7AxC)8BmFaLQJ1YBoE61FBX9pdtiKUQez9s4DteHtFLuyCsFTG8GlheFXFSIJAXjXvrlUFzsagomaS4((Sn1Ig1Iu8)DFjL(QsF5UQjKmR1Fk9ZYR6nt6PICwlUM)6LA6EyKsB3QazUSLufxPRk4jQ2ownk44wsvDDl784iX2UvX7Z(TKQ9MouTbmUTT71CGmV4sQ8p2YkNKUeH32nnqHa4uJpPXktyqx(6rKjDjL8ZsLS(B1gYvlEz63Lcg4r5cCz4aCL9ZAutkt3kaeCsiGxIomBQ2wSzc4ThzG36wEzIlUV4c6sCziQyBHHOkHytqZsY6cX9Q4YO1Rm37bsDVha39EKK3BHXqhinhLTkzbmOrnYQVNuA990WRVNiI99eZSVhc1(YMyx)WTVmX1oY9TWBuE8CDqd1CwLGZ5iTwJATP1e)BHc12r9vRqDJtGZn5WOLFDlut5zjuRw1csmmwJ4urBzTI3Y6T2d)sB7Qql6lA7KwQzuyHEgMJDvfzIHCBGIC1ZrUnqsU9nl5Y8(Bnn5w0vkpXltZ)BVz9z7j56jLNiAvpxb4S0aS6zXxd04RbE81ar(E6yJyZ0r8zTH0kfUJ7x0bUHrh6ogDU3YOEFpJ62MgjTRrfrqAxDLyLkelXz5BKXIFdPSyRZ0z2z6s5vj3BtRtJLYqRIAP14i5ODQxcteQViWvohXUZ5P9ePNAdgo3bd62gBtiR9(6hSbo7h4iCheoYoObrdYIemSrcK3mqThqeNpH5bgBGnunqmSMzk1gPk1MdmouV)d15369pW9(1DyITzCW2sIYhflk))vrlcXlM7po5n6oQ62a9HDGEB3uFDdZ1KLPPwXHW4YwVKZTxsBV5fuHj4FOQQvA)o5MV(2s1KK7SHYgfmSJcA7PPXXmTY3yJJMADD7gTnRUrZvEcVnF0e38bWCZgPU5(J7MZ18yGo0R38HD)MZnuOMV7IU5giWz1m485KcNpHC4SAsCwTpTKL3IMo0rtB7bQlCdM4Xt7fAE2A3p32DDh)Fn(rJ3t8EKfOT2)ZT9x(WR5NGe7EaQKlOpiYG(9jBq)MmpJtaFqBdVoNHxmS0sVwXlB(vgUp8Q2)oM3HbMIEyqv0VrrlTLSO7B2IUxOl6JLVOnry06ymATugDh5m6UrA0DJ1O7fAJ2c79Ma7jg)jH(12NAt9BBqCUjAyE6tb1tFCVaCoFszUNwX795Cq(0Vv4ZmvsXb11l8pTno)CgNtII19gTQDJBoQT4wx3v(PUZeuTwgQM1j8Mrr1VzXJgMYqJR8qxhQtJ0untXBnpv3S2CQbXTardCGiD3qgXxZzJBLvxjY6EKjRT(mNBFg5lBrLpt9gAP(rJXps0PKORTEeNBpcTpw1sRT4vTHg5Fo4b7JBWR8MyrRUrJwDLkSpoL3n3adA1afAjXHwVRoLzxDGckDYPIJMI(yzDePLMi)devssDBaSQPa7(LmTAu5TqQ9mKQ8T0PcsTA5zTAkzNwiMEgFSRmN9XP8w8rl(OfF89l(OogetZIq6ilBlrGVVZqs7otBFCQVfl1ILAalv)bGowvYg5D7MiEBPaxlm(ahgxll6iY50kFRoVreZ9XHv2Zq9hi3CFCTblEVfV3o353RGUPfxgDs4lqjhsxbblW0GP7t(ZT7MUNUpLoRRGL8LlpwpDVIlZqy)HLzz3IggUPbYsxtO83)gCtqyWRpm(VeNaFgMqB5l(Fp]]
)
spec:RegisterPack(
    "Subtlety (wowsims.com)",
    20261219000,
    [[Hekili:TZ16UnoUv4Nf)hvlSdCSZLzMDqCaArVTlANw0S9VwH2IowRLLm0Lmtae8ZEjfLOiPjPUyzhLPel2boKIhEipNZhV)Ty2IFBXJUGe4IVE90R)4SRN9ZtNoDXJjVUhU4X9GvBbpJ(rayh6FFmDzIpm51dpn(BHFl2Bx8KvH7SXF3R(HaxSSwM65N8lblwkvSX7HRw84)5F93(V)LVexiTfpUXZ1fskcmELY65lhEkzd8WtfPD16Wi4lWOdp5cxds9to80F8F)po8ek5dpXiIuVRWvB8vrHpNcVYDF8vG9(XxvuQjO)yYVhhgy)bK8JabX(i92f97qC95fF4jGRByWFa9JTWxJNC4P)mib8fj6X4)5V8BiHSjjzF8xU6QN9s2KUeR6xj8P2izIu3BV52pF9DFE20pTE9euVyu4ApFu)myvIxyq8K9rquHxcsMV0h4cDw7Ngf96HF9O8)P5xH(9oORxcaN1hsJHoHRx788k35ZKxG4eiWpzd)N(bV1ZhTmfPofzpjDVvmmjXl45yuAGOehVaNImPcEo8fq8r1lwyBiszBq43cSk(J9RsUFovOff1zdViZ1WWaiQhBxZee9ZLjQnGKeyKZQ0OyydfhBrKissk5vAxA2mfxHWrFMZ(WJnNnx(vsqsvGLjkeage79c0XlbUlUl1JeXiPY26TAlwEihONHjtwbIXLM9lwb89Di)PJVxCYhWqoZ3b8csq)Vd877djwoUAMKSdiAhkONrAGDltJ3G)8XJv6(AXjksrCc3ddGrwjEOAFQTfoCje1jIudeiek8dgKC)D2S11ZGOOWe4hwhUknM0TnE8i1YoJlRxabEOSq(ToUGDiWwv1P1ixyEKzr9HIm5udIGo2eogPmKVIwYCZzMe5zP4tXQ9ZVoXp8H5c5VkmoX2sFlsvdc3h)W8z2zJta(OKM88gK08FfzFI82cNadal9HUQuk96pVOkkXQWqFx0VeZoccCF12IG8XNNta87jyzZ1zJas3dIiyTK(yn1Rvn1B2iTTFuRQu6CG8hjC(CfKnFMhl6viH4S0pm09i5YKLGqzY5yjYoM1rYKltbPYLhvUuFqgWhgZGdjFNvG9vEbim8GThz8jPwyZhxwRUqqYgNDGOTL1zwzljkDFsAuP1SWTRmrSRHft8oRobwJhbHeqqLg5ppQhPizIAX7TL3d7Son6vjH3Ju2DNPXsK3e4sx0fxxLI(bsrXGZX3pF6KBTgRtn0z0TOfRS2ifsqvQkhjCtrPSqD(Vmzgt6iWLrQ(4(xPTzqGAPm5AVq0uoI2ICNKyVPoALsl25BOjAgMM4eh46GrDPEYzJk7PI99wHghc9bUOFuOpf5X45tAgzJ7uXS0wmIlNqoiNoQxQO8kd0ysh7JY7LI7Fum3ftpLTWuGd2wmyvjqByyIZ2aV1OrIqz(W87YuLZTkZ5gL5CTKCOW5sNtW8BKcZNR6ma84G6HqBOr6kgsO0WbrdySfuc)mssQvyefPshMQ4JbUOEk8u7HorPLdJq9mKMlXFsmlwhkE9sRSO6Ny2fJh8GydWnLmyOTDnA5AVN3K4uoSsD1JTTc1NpnxVyIXIDoS)8uUidHAipgHX0E3uMjuilkxr4Qf1(6NgaJrRQb1(kh2x1iigNLbUZshNwKClHg9Myiv4MyPCsnSZXGMtXCkPItId5y1oRmEzS5rfAxInm(5dD)CzGI990Unbf8bf4c2tDodGwJjeFGhIZARBYGzJ02oYu7DPX7bVcQt0JVJU1D0R24wp0DR1nYLeyXIXUyZHz0lP4OM4aBB(ibT9eN52B7uBt47ap8v)OsD3PH0FmF2SBn(adEFG8pvI1xM4LAFoZMN(2s03gcJh(a3dhFXIs8HojqzU5OXgRo9cMp1b1WWxQJQn63s5PxIxlj72yo7ol1h1PI2ftXV(o03W93QR6kph(tSx4a7PRU4ogFnUZAnt4SwzkbsB4nEZVEQG(AxDmlCTQCrwKc2Ju(1tiBSYBActyetQLHfJvMh9kCWLfxqXXLrwrOT5zFeprSm1hH9r9r5(WNQVLLGNaT)q8KPYKEYuYp8NBS5piDwDlmW)1sfKy5YKIK1e7TbDCWJoQ5YmIXhvD2HgZ6W2SwHcKpkNmZ4dZV1cF2U5xtq8feZjjeT6n49Z)OjUDWBGlgNM)QqsVvx4TEpEVF(1QLoavrUBGOX1I2aEM9AVPWbjtZD2s6qlpmhn2cDW3QlULspnRr6g8)DZ8cSPZ4BTp4B(W4yK6cxLsejTB2eunOdQ43flUylz7Yf1hyQQaOzzmxwrVqhEbGD(fM14pqbeLOrE72hf(c01rS3R4(aPAcTkqLyVaqirTd8Dh2pltZkVyMl9dcsXlWBx6UIltKEzmIRK5txgFx3CqzdDJDs3RP4vwc(LRPOlOmDUvQzBP6AMR7wA3WLl0SfhE8UsBWZgI4zvxACz78HSOR53rFIa7qdEHFFw1mE)T4X(g3(JiOAHYmpQbPGKvUtV4fVcgb08yjy(eY7L4hg0uQcD8zorEmfCzyUvaVdcpRCwvhqIVLTkx(gN)7sWQTXjGL2Q((BO9W0qBIruXAaPnZJEWk52vMuZ92(Xjst9W31ohFf9LvcnggHn44EoGlmUDpaMsxD0ISQxvoZWYg4LHo8c)BCt5(aD)DwsNuQvZMLj1H5wZmch((evB(d)72HDaek0kZofLUx17Z1yYh4M8sZk5oDqIDL(UBLpDcvpP4XN1rxYQr4vn3XY)m8S))PISkBkKLeCUhxmBu32miwt4NEpDMO2kI1L6)sKgjfLXOJKdtOiGUBin8QQE8N6IwVFUAybZgL8oaJSCbrANK0zf2Oxb8ORVZa4za8maEgaV6whWi5t9tbuiFGR97jKrML0yWgnyJVbyJkp9UXYs1s(UT8q((ZQNmJeIsnyYdDm5yVaVymlgXSHDLD387ypLudyGZkY4h11Wl05yqVnO3VfO3gu0bnk6eS0yyXY5So7kxC)870FaLYJ1YQpE6WVU4XxGrysxvGDEX8UzmMeFfuyusFnNOGlgeFXFQKJArjXurlECvKhco0dS4X(Sn1Gg1Ie0)9ybL(ktFzUQj4mR0Fc9ZYQ61t6P8CwlQM)61k6EOKsB7QarUSfxf3OQkyjQ2wwns44wCvDBd78yiX22vXhZ(T4Q9UwuTEuUTT91SNiV4IR8p2WkhNUaH32onqIayuJpPWkJzqx26HNjDXL8ZcLS6BvgYvjEr63Lag4q49Br4auL9Zkutct3YbeCwiGxSomBQYwSEc4ThzG3QwErIlEm)c6IDzWQytHHikbFtqXsYAdX9k5YO1Rm3BhPU3oWDVNi59MBmubsZqzRcwanAuTS67zLwFpp867zIyFpZm7BxO2x6e76hU9LkUMrUV5EJIJNRcAOIZQ4CohP0AuPnnM4FZvOMoQVCfQDCcCMohgL8RBUAkolHk1Qsq8HXkeNmAlRr8wwV1EyxABBfAEFrtN0sfJcZ1ZqDSlRiDmKBnuKRAoYTgsYTVzjxQ3FJPj38UsXjEPB(FhnRptpjtpP4erl75YbNfgGvnl(QHgF1WJVAiY3ZhBeRNoIVOnKgPWTC)I64gg11Dm6sVLr9(Eg1UnnsyxJYJGuU6k(kLlwIXYxlJf)gszXgNPlSZ01IRsU3MwNclLMwfXsRWrYs5uV4MiuFrGRmoITNZt7jsp1emCPdguTn26qw791pycCooWH7oiCIDqdIgKbjyyJeiUzGkpGigFc9dmwdBOQHyy1ZuQ1svQ1hy0vV)U68B8(h4E)QomXMmoytjr5tIfL))QOfU4f99hN9gDlvDtG(WoqVPBQVQH5QZYuxROlmUSXl5s7L00BEbryC(hYQAP2VZU5RVTu1j5wBOmrbd7OGMEAAmmtR4n24KPwx72rBZYB0mLhZBZNmXn3bMBwl1n3FC3CMIhduxVEZD7(nNPPq1F3fTZ0qGZYzW5ljfoFg5Wz5K4SCFAblVbnDOJM20duN7gmXIN2l08SXUFPT7Qo()k8JAVN49ilqBS)xA7V4HxZobj69aukxq3jYG(9jBq)MmpJZaFqBcVUKHxuS0cVw(lB(nAUp8Y2)oQ3HgMIEyqv0VrrlnLSO7B2IUxOl6tLVO1ry0QymALugDl5m62rA0TJ1O7fAJ2a79Ma7Xh)jG(10NAt1BBGFUjkyE6Zb1tFAVaCgFsrUNwY795sq(0Vv4ZuvsYb11l8pTjo)sgNJJIv9gTQCJRpQn)wx3w(PU1euTsgQM2j8Mrr1VzXJAMYqTR8qvhQvT0unvXBmpvxV2CUbXnardCGiv3qg(xZzTBLvBjY6EKjRn(mxAFgXlBrPpt1gAj)rJXos05KORnEexApcLpw1cRn)vTHe5Fj4b7tBWRS6yrR2rJwTLkSpnL3otddAvdfAjWHwVRoLzBvGcsDYjIJKI6yzvePLIi)oIkjOU1awvxGD)sMw1Q8gi1Egsv8w6ucPwU8SgnLSZletpJp2wMZ(0uEd(ObF0Gp((fFufdIPyriTKLTfiW33ziPTNPTpn13GLAWs1GLQ(aqhllzT8UDDeVTqGRbgFGdJRKfD45CAPVvN3iI5(0Wk7zO(oYn3NwBWG3BW7nZD(9kOBs(Lrhh(cKYH0LqWCmnyYXK)CZUP7jhtPZQkybF5YI1t2R4Im42Fyrw2nVHHAAG0Knyk)9Vd3657D4PX)1Wi4lWislFX)l]]
)

-- (1.0.0 settings) each priority's stable id: the store keeps its setting values under it, so a renamed pack keeps
-- them. Hand-written, never changed.
spec:RegisterPackIDs({
    ["Combat (wowsims.com)"] = "rogue-combat-wowsims",
    ["Assassination (wowsims.com)"] = "rogue-assassination-wowsims",
    ["Subtlety (wowsims.com)"] = "rogue-subtlety-wowsims",
})
