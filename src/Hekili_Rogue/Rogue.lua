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
    20261209003,
    [[Hekili:TZ16UToUr4NL8hvBSh44CXNBika9E3fTNw0S9VwH2I2w1YsgsY5SbWip7LuuxiP5qDXYoYNsSypWHuCMHCM5JuKuFtVz6Vo9jxucE63UD8TF8MBh)LXJVB6tjVUfp9PTO5Rrlj)iaTH8V)XWnZqjV98GVh(9yVnXJMhUzi9PE1pe5sL0SDE(j)CW0zkfA8w88Pp9V)N)1)ZF(RZtL10Nw556IznahphqhF9TNtwHF75SYUErye(fC0Bp7IxG25tE8F))6V)2ZKIF75cbSZ7AQcJVokC5o81UBJVgT1p(6S2mI8hJ(VXHbd)ar6rOGyFIf7s(DivBEXV9mY1nm43r(XA8RXJE75)ekb9vfwXG)Xp)ReHSkjzB8xV(6LEjR2nJA4xl9OdjYKyA3odn2D(NV)2jFAYiY4xu4cpFY4lAEIxyq8OTry2WJ9mFKl2zH)UOOxF7xoO(FY(AYV3GD9sq0Q(WUySt4IfolN7AFJ6geNGr(jReF0p4TW(Qz7wSyuw1J2T1kgNK4fSmMugkkXXlWjRYcbBJFbfFGEPcBftkRdc)EGv2FSDEYd2fcnRPoRefzQfggGjJyBQNGkECvIAfkjbh5mFxumUMIJVjkejRKuL2MUnxZbeo5XC2gEO7S(YVuckubvMKuaCqS3lyhVe8M42OhfIrHYw7nFnvEKaOL4KrZrX0wZ)eZr((oS)0X3lo5duOg7niVGeY)7G)TTHmpNGMzf7GI2qs55KgAZSDXROp(GbGHVwcII1eNWT4aCKvIhr7JhArtxcjdIeZGabrs)WbjpmziVUI8i2qICqWIW57IzdIubU81r(HpAZA1OSMqGgIt4f1suuuiruCnEWGRGnZ9cv9ckWJufjfWXfTHGxdz(wx5IttYZ0hjjxOhXe0HrddigtwpiVLPrg7viplGh9WbJ86PdgdT03JG6qu31J23mC)GeKpPOrlxrKM)RexDK3A8iCaAMp2fYO0B)IIkRfZdd9Dj)sU6imY91HwmquX6CcW)wcv2cd2em5TOigSnBmwJETQqV7VsB)N0RYLUW8fhiCXALKTyLhk65eH4mZpm09a5YvLKq5Q5qjYp93bYuOsjPkuxHClIbFW(ttkD0ee)G1h4FzLM5whKlyxmkzLZgu06CXUp3yJ2TnzxuUdllYkVqQ3xW9N2LDwSl6vf5Bxb2)3RzOjvHcLlhZPvP60QUbDRIMLlCwJK0Cz7yAdOvwKOSxgDdx5KK7RGE4U3OhYHa0qzk0FXKvpeTMGOPY9M35J99MtG2dCDCj)itfz1XfPXSS9d01mM3xQgI)ViGrwE5rOCLRiivYR1RTClOWe5L)aSON(DVtAzTbRZM1ihXlmmXzDG3cYucKkF0EYEOAUhSM7aR5wf1uGRQCYz774XB)8yAACFWyfnkA2EUNataQxJYrwUsrPLP)zLwm9q2dJCj9D6cWXorKLRjHzRSwwaICv8riI2LwzvyFYvtM6MSC64hL7aU7ylbz4WkSYfElxL4KjMhQspdhcy(IL56fZ8k8lp8lJfI1L0qAupNpCYyUjYvL2cK)vawG93fGJjV7bP)LzKq4iMGL(EWs9wGJ6bEnMjZVbevybU8e(vluudtALItr83a4ytUGk(6keABsfmH199WAvyGD9cOnjfIjf0g2rdo9GEJjfVNNIZ7R19QjQh6HdM0eSqFZLJmaVLrXTmi2ef33JI1nrLcuWSPQ4RHBYkLWMM8GHdfZe0osCI7VnZSnPV9803QMeQTbnSXd7BU5EtmqVpgi9rv49vjEL(NtS7PR9eDTJWeH3ZJWPxUNeFStcwvy(a(Dx8MjwWN8hGbX18BNqEgH)2cuALUCXZOw6iQZhVSNWfKiC0J7Lo6rUwqSgXrD7BhlzVdlp9vHEvQiZkHgkP(a53pa8AAWf)ZvAE88aW6kU0ccvjenFyBu1KI(8nFKUcQ9WNO7bJrMK6EFsTM7bhnTg6iQmU1(TBTm7eYl(O99gVyp3lMnvK49BR4Q6q3f44T(Px7Ycm4SAxHjq3rRql5VltaHb71ClDuEg1pAFh9wdCWv1XIEq1Pxyr69lZjjK8oS4hS)i5z1n)2fZuFdlwuZcF039XXXeZfpFhtKfdZMKQEDsL4oSiKBPAhykIbgdLaDt51kDBKxOJOaOb)slm6hNect0EFpAV8EIQ6D2ufqBpP4wbVHaTr)6oQy2G7PiJdA(MBw(McC3JzLPqLHtV4fphhH0C)O5Ee2vK(hKCnlD7wo7(tluH54lVaspldwHtiPxZpO1UjE))NHMVoobnBi0ZFxXiCrQnZjQEDBLDZdUJ6P(vUstJ2(XjtdEtoQ1kaZEOyCe11shJqU44MD13ZdQjl2Uok9KcaBas67ajIFalPGjaF7p5kuy7sB6UOEVzTF9)yIYnbinEq5uffGOC7ya5n5b(o(mU8EUlp3TYo3zwURYpQo1lCa67fCWjD2L9vi8YU7a1pgDD()uwv5Df2I)p1ZlU)Q2TPa8UWpDjD8pdbY1vg)YKgReWC0RudtaKq3oKgrtvp(tvzRpyddly2sKlamY8x9r7IKoPWgDkGxXBYza8maEgapdGxvVhWvQx6hauOyI7WljKrUxPXGnAWgFhWgTGyaMbQk1s9UT8y6oXQNPsKYsnyY9Dm5yVaVykFzXTHD5d3I7nFXNvnhCwwf)O(o8sdog0Bd697b6TbfTxJIoIkno2UZMpyh8L7TNO)OivNRTV68P3(LPp9coIsoJs83jLF(IP08PKbtk6BPejA2K4t)d5CzjPiofn9P5rEe4qp00N6Y(un6utti)3tzu)Pk7L7sLqRS0(z0ujVPxn5ikYTLen)TBbgEkiVYMPazoVKQI7GubpHw2q1OGlmPQ6(Ao4Xr2LntXhYsMu1oPbQ1RGdmBUM9K5ptQY)ynvoTCjIXSzwGcbWzgFcWltzAtE9iY4M0w(zPww(SGPCLIxMMozGbomEbwgoGOSVayMmASuai4KquNuB4MXG94dVTv8uZ50NsVmLPUvi3C2ZNQhzSe(oNow8SdPXZsdlRqU(a1eLXFG6wmJqSla8QFnH9pvC926u6)SL8)zlia0JKbqtDgqi1CucQKhqJfvj1GEs5g0td5GEIyh0JNEqBd)GwSgXQji00OJ6o5Aj95ieSCf4OtPLuBYdn1GQ70UagKwlsN)cKJotTk55JlTIsbjAhaItfHjvlgtQZ6p8VbBtfA6yH8Ica9qfSsQyidWwzKP(SkpK4lBjZxwegwxQVmTpkV8Lk9399EfindM2DLxaLULBEWIm79990xjsE5z5DPuKvPjaHjounmhQgQdvd3H2bmDQEQo9SAXIwwd3jOwUvqTDVGo3BguNVBqnB7GK2pO0CcOTrrsPczhCU4kzd13r6q1emDUdMQ7l9v1c3aCmA6emhlqCJf4IRewQtxroKCXDnNpf7icv0e7FUJ9HEhBDaPD(BiysComXr4YeCKdq9IoKbjOFJeu39tHpMq9ltb4A0eWPjGk9LTo28G2gS32yDtWEppyxEV6YdURZ0E1LGwpkgA9)RYweYx0pECY70n00nj697e96EC0WZQ164k2WvlyZvtuY5okPUhmatycXhQuTs)3j3911EQQKCJDuMSG(DwG8rhbLfWrmSsh)a3wSwbLWQ2A5ApLtypAsHTfScRwAHT74f29aF9nT9(e3Ulu8EnnQ6ll4W9Aih2JNDynaaNBaG6EyQcxIfEiGoH(yn(9ZSF)oOtyUmTUkNCJzxwJt(C7K1D7l1ZXSTIKzVmzz23LPrpb8mRj96CMEvEBNzrTIxQ47KpFzUmpv7Rur0HggOTFqbTVpzlMuHlHubXqsPmc5tDgAHML3RzX5Ra4X2tbr2ECFLPCXKYmzRI76)5GkBFFYzT0EOcDcB2AYZpN550Sy5tmopRTmmU6S20l6ztz72gt3TG8DBXGW7gH3(ULpQzRBQ1QrRGZBlSWAt6T1rTNw0AdItphXb6y7f)KTeqD6cwXTdPfxtmZ5oMb6dGQC3meIxuZXkNqwZ1erCUJiG(2WZ92IN)plZ)CqQUh3Kx7RIsEAgN80uE194mEI1dthpvWhpseYZf1jOnecuqzqotCSsGZLHyLhGm)wIkjzUvawvvID3YmpvA8gi1ogsf6Ron)9WQ1sYoTqmDm(ytPH3JZ4n4Jg8rd(4Ll(iep)a8sinKYELyd0lmK0MtBVhN5BWsnyPAWsb5W3I(u9jX3QyXxPexdmE)gg)EqQ4qKaBv(be8oXYVhhwzhd13sI(946dg8EdEVzTZxQGUjPx3yA6lsjH0MdblWVvjhYKS17UmNCi)Wc1WmY3KhRNTxXzviS)WYu2zAhJ01q7swr5p0)gETNV3Bpp4VegHFbhX65t)Fd]]
)
spec:RegisterPack(
    "Assassination (wowsims.com)",
    20261209003,
    [[Hekili:TZ16UnoUv4Nf)hvlSdCStINBikaBrVTlANw0S9VwH2I2w1YsgIYz2ayKN9skQlK0KuxSSJ8uIf7ahsXZ5qEoNpsrs9nBYSFB2tEGe4SVD74B)4KBh)LXJVB2tjVUdo7PDGfBaRW)ieSf)V)mcbqi)qqIFu4Bpp87rFh5VfnAr0wBYd)AqeWJiW579ds(LWzZLkB0o4Izp9V)N)1)ZF(Rawro7P1(EEqA7GOf614xF75K1W3EoRSBwgfdFbg)2ZEWLG9bjV98p)V(7V9mUy8VeKZE)Biwb6M4Ov7H34TdDdyxa6MSMoc)hJ(VOOq7pGvsmiefG7gE4FhruQp6TNbEErH)b8p2aFfn6TN)tGeWxLymd)h)YVHfY6KKDOVEZnR8twVFoX(Vr4rTXYeBZ3ohm2BXNV)2PFA6i8GAC0s)a8ypybX0rJ2fdXnEoiXzEaWd6UmyFC8RV9Rhv)p5Cd(3BHE(jP96pShbDJwU0D1cpNjYBakbccswZ)OFWFPZG57xUCuw1J2VZcbts8dxHWLbItC9dDZQSqWoWxaOJ0lryRPszty03dTY(JDlsEWPqOzn1DnVitTWOqiEeBB9euXJltuRbjjWy3f7JrWAko2MirK0ssvAB62mnxHWXpM7UOJDN1x(LsqIkiYeNcadr(VaD9tGBrTrpseJeLTXFXgI8WbqRGjJwaqKwZ(elabbU0)0nWhL8bcmKZwGFyc()DH)(UiQNJtZ0IDbXBXz(msdSD(E0AYJpCOYWxlorrBIB0oyim2kXhR9X2wK0Li8Gi2mWir40pyyYdtTz11kqCCuc8dlJwShrh2goCGAzFGRQxaH(4QWXTUEGTyayv60AGhmnZmtF4mtoZGkOJDHdXgd9PkAzQ78Ge5zP4rjM9Qxhfe9OJq9lIqj2w67rQ6qKX4hDMyFyyciax0OvRXsl4vS)j2FdCemempa6PYO0B)8IkRflIIc8W)sS6yiW7vBlkYhFDUHWFpHiBUbBmq6oqmfRLogRrVwvO3dd02)X9QCPZbYFKW5Rvq28vESOxGfI78GOiVJKltvccLPMJLi7CwhjtUkfKkxDfYTig8bNpnT0rJHPd3CK)LwAMBDyUG9GGK1UBbXBYf7HCJnE)UK9X5oSSiR8cjEFo3FAx2D5(4xLKVnqz))GMHMufYvUymNwLQtR6g0TkAwUWPnsqZLTJQnfTYchL9YOjmLJtUhO6H7EJ2MbbOHYKR)cXt5hVbJOjZ9M35rb(lWq7HEUE4FKPIS6yI0Ow2HH6Ag17lud2)xeWikV8iuMYpkiLy6kMw)6PtKMiNbXMdpefL4Uj0Fjg)ex5JotpOQM7vwZDkR5wj1uacjDMmN7ybN(8ysmFFWy5nksQrUNaIr12aYtdhiP0YCLSslWsZEyGhUVtwIj0ngV2gbaoP1sdqeRIncH3U0kRc7tSA88C4fmIEuSd4TNoFTTDfw5s)vRtCZeZdvPhBBfMpFzE(iQxHDTuFzmxSUGgsJ6z8HthZmRNS0wf5Fwf(3G9HqeE114(x(eYQqsnbl98GL6TAa5d8AmtQFtruHLY5YzNATOgQ0kfNK4VHQJnzcQyRRqOTjvWew33dRLHb21R20KuWNuqAyhn40d6nMu8EEkoRVw3RMiFOxDWKMGfYBUCIb4TmkULbXMO4(EuSUjQKGcMnvfBnmtwjf20KhyBZNjODK4m3FBMzBsF75PVvnjuBdAOJhotMCVjgO3hdK(Os8(YeVu)Zz2901EIU2ryIW75r4KRVssa0nbklmFi7UlozQL6JjtHbX08BNIFgU)2sP0kD58hORW55MpE5mLjiH7C6oiCoDmTaBn8J6o3owWETlpQsUEvQiZkHekj)0Rpmu5frGj(NP0845HkRR4e(5QIlA(42iRjf95jFKScQdQp(ZJgJmj19(KAn30lsATQJOY4w73U1YStvEXhDU34f75EXSPI4Vmyf3RfYUaJ2fKEXclWGZQDnedDhVgSI9I)Oim4GMR0I0ZO(rN7Wi7do6ETyroO60RKh5Yy5MeHFhw4doFe)S6MF7QzQp7If1Sma89aicHnx4I9urwmmBsQ61jv87WcxULSDGPigySQeOjL3bZDX(rU8cGe8lSWOFCsimr799O9YlvPS3ztwaTZ0IRq7wm0g57xOIzdUNGmoS5BUz5BkWCPFLMcvgo9IpAbmgO5YeZ8i07t8pi5Aw62TC6LnMRcZXxEfKEwgSQoHKCn)uT2n(ll)CWInOeWCBvp)DfJWfP2uNO81Tv2np6cDN6xzknnA7hNmn1BYrTwby2dHGXexlzmc4brn7EINhuJxSDDu6zfa2aK03bs4)Apsbtu8HYKRqUTlTP7I69M1(1)Jjk3eG04bPtvuaIYSJb43KxXxQMXL3ZD55Uv65otZDL(fOjFHdQ(46gEwND5qfcVS7ou(JrwN)pLvvExHU4)Z98Ihg0UnfG1f(PRPJ)XwrUU04xQ0OLOmhDGCycfj0TdPH3u1J)uv26doQHfmBjYvagz(R(ODrsNvyJofWR4n5maEgapdGNbWRQ3dyG8L(PakKpX1(AczK5vAmyJgSX3bSrlv0LYqzLAjF3wEmDNy1tRhczPgm5(oMmYp0hryekMnSlF4MFV5l(SQzGZYQ4h13HxyWXGEBqVFpqVnOO9Au0rePXWNBoSb7kF5ENP6pks55AhQoF6TFD2tVaJj0pOaTvsyGoeHDlfmyCrFlLgnZMeF2FmNTgXfXOOzpTi2hdh6dM9ux2NQrNAwc()EkJClLzVmxQesLL2pLigzn9QP)pE2BeR5VDRIHNc6zSzkqKvhjQ4ovQGLYgBOAKW2JevDFnh8yOZXMP4J5bsIAN2a16xWYJnxZ(Imejr5FSMkNuUa1p2mlqIaymJpPWlt4ssw9WZPKKw(zHww(Skt5kfVirusbdCPSIRiCawzFrHzs58roGGZcvusSHjJv2J1tfLDixuw2ZZkC2tPxutsidXeRlme1i47ckELSMqHLsU2zDkhw2ssSSfSy5jsJLPodvG0m8APGhqJfvj)wEwj4YZddxEMO4YtNJlBdjxwS2TQz5Y0OdX5xvLQwsRnCblduo6uAj1MbmtnO6olScdsRfPZFPKOjtTkXjPlTIsbXBhkeNmImQwmzuN1FyFZYMk00XI6UMHsQ1KpKrXwmKP(SkpMqkBjJuwegwxkPmTpkUGeDRl6OvdDD0ffx5uExkfQrygb1mCPgkUudhxQHKl7ak5upNCErTyElRHBzrl3ZI2UPfx6DTOZ32IMTVfcBCrAoHYf4ZRuUSdgxCL0257iVDAcMUWbt3k(IATDLmkCmA6euhRI4glLR2GBU)UIfdzI7AoX)1rm)Nj2)sh7RAJt1bK25lz2K4CCId3PEFIdq9IoKbjOFJeiU9tkpscMyc5VmLcxJMaonbuPVS1PMh02G92gRBc275b7QoTQ6mTxDzs0tIkr))QSfU8f9JhN9oDdnDtIE)orVU7sT6z1ADCfD4Qf0oQjk5shLu3J2NkmU4dzQwQ)7S7(6ApvvsUXoktwq)olOUNxeddMkC8dmBXAfCxQCRLP9eYl9KzV0wqFPA5V0UJatpO4ZePTx812DZxpOPrvFR2SpOHftpDAm1aaCPbaQ7HPYDRoyHa6eEo143V0(DvNWCzADvo5gtdQgN8L2jlEKPStCRNmuBfBOEDshQVltJEgievt61Lm9QaWmlQL)w2ENMlcSS9vQi6qdvP2p4k13NSftQW1qQaFiPqgrDV35Lx0x(5Ruq4QNdgx90(CizIjfPCvjx(9lbNR((KZAP9qf6eAx1KNFjZZjzXQ(GfkdJRoRn9IE2uAzTX8YQsIzTyq4DJzwF3Yh1S1n1A1OvqoRfwyTzN16O2ZlATbXPNJ4O6y75)gM4qD6c6BTd5VvtmZLoMr8eGZJzk3ndU4f5KbYzKExnrex6icLFJyzEB(Z)NM5Fjy)1tBYRdvXDmnJ8yAkbWEAgp26vZBmvqCmcmhZv1jOzRcuqAqovC0suNlRI(yuK53sujbZTcWQQsS7wkKPsJ3aP2XqQIxDGCi183dRwlj78cX0X4JnLVypnJ3GpAWhn4JxV4JQ4nhfVesd5wwbAR8kdjT58l7Pz(gSudwQgSuLKnBrFQ(SnBv0nRqIRbgVNdJRKko4zAvPFabVt0r7PHv2Xq9TKrApT(GbV3G3Bw781kOBs61nMK(cKYCQ5qWCe8vYXuEA9UlZjhtKPQAyglrYI1t3R4Sk42FyrULmTJH7AG9jRjeD5FdUXpW)TNh(xIIHVaJP98z)Vd]]
)
spec:RegisterPack(
    "Subtlety (wowsims.com)",
    20261209003,
    [[Hekili:TZ16okoow4Nf(dlrtlkOQI(MkkPD1EBgTBVRwM9VKYqmqgcjOet1tjH4zFTJZfBhBNleOc9AnAArzhFoh7Z58zhBNV5JN)RZN5aqW5F7(r3)XX3p6lJg9W8zO32dNpBpy5wWA8p8b7W)7SdlqEq0BNEzW3d(EK7UOHld2zrEU38caoezT4GRh6N9NVqQyJ2dxoF2)5F93(V)LVgLiT5Z2464aPnbgTuPE(6PxqBGNEjPS7wfecFfgE6fh4kWbp0Px(J)7)XPxWfF6fgrCW9oIAJUlmy9b4Do7JUdS3l6UKwne)hd)TOaFRpGLFiWpYdB3o4Fhq0NB0Pxaoob()b8p2cFlA4Px(Zae4RsSJb)ZF(xXczdcTp6R3D3Ax0MdliM(DcpQfwMyZ9(fGrol)8J3p5ttgIhfddw56HhNblrUb(rd3hcXnEbanDHhWbAVY7qy4BN(Lc1)ttVd)7DqhxeGu1hoebTdwTYE9sNPJL3Giee4H2W)OFWD10EloSA1WKQhEyF)iic56Vocxgiez76BNuzMGNcFfevqVeHTHkLT(bF3VFYFSFj6PPzcnPP2B4fzSfg4dXJy7QMGYECzIAdaHGH2lpegbRO4yBIersljwPnPBZ0Cfch)y27dk6oRU8ZLGevqKjofa6h5(k02fb3f1e9irmsu2w3LBjYdhaTgIgUeerAn7tSe45zt)tBp3i0hiqot3bC9r4)3g(77dOEoontl2geUdN0ZinWUfhI2qE8bdug(2Ntu0MyhSh6dd7JCXAFKvFs6saEqeBgyqiC6h0h90elwDTgeggGGFyvWYdr0HTbd6Pw2h5Q6vGVlUkCCRTdyhgSvLo73ZbgNzMOpCMjNzqfurx4aSXqFQSwg7opkrE9v8OeZE9Bd9cEEQq9ldIqw913Ju1HiJXppDS1XbiGhUOHR3GLM3By)tO7w4qOpyHh0rLrP3(5fvslwge45G)Ly1HqGZBw9PiF81z7d)Der2Cd2yG09GqkwlDmwJE7xIEp2tB)h3RsLohiFbHZxRGS5RSOOxIfI9cVGaNcYLPkbHYutrjYoNvbzYvPGu5QltUzXGpn9ttYD0yyA)Tf8V0stCRdsfSdeG2yVdeUnvShtn2Wd7rhctDyjrwPfs8(CU)4US9QdHVjjFRNY()rndnXkKRCXyoTkvNw1nO3pRzPcN2ibnN3oQ2u0Q(4OSxhoMPCCYDpvpC7B0wmia1uMC9xiEk)WTyenzU30oFKN7sm0UVJTd(hjQiPoMinQLDCGUMr9(c1G9)zbmIYlncLP8cbPetxX063oDI4e5ei2u4HGaK9wF3vy8tCLppDYrv18OYAEqzn3lPMmqiPZKn9bwWPppIeZ3fmwEJIKAK6jGyuTTG00WEsknpxjP0mS0Khg4G77KLycTdXRTraGtAT0aeXQyJq4TlTYkZ(eRgpphEbJrpl2bCoqNV2YQeRCL76ni7eX8uz6XYsH5ZxMJBe1RWUwQVmIlwxqdXr9m(WjJyM1twARI8V(z(xVd(Wi8QRX9V0jKvHKAcw64blvB1aYh41yMu)MIOI(kNlNDQ1SAOslxCsI)gOo2KjOITUmH2KubtyDxpSwggyBVAttsbFsbPHT0GthO3ysX74P4S(ADVAI8HE1btAcwiV5YzgG3WO4ggeBII76rX6MOsckyYuvS1WmzLuyttEGLfFMG2rIlC)TEMTj9TJN(w2KqnnOHoEmD84hnXaD(yG4hvI3xM4L6FUWUN22t02octeEhpcNC9vqEqBeuwy(a2DxC8K(QpMmfgetZVFc(z4(7(kLwUlN)aDfop30XRPtycs4oNUJcNthtlWwd)O(07hjyVw5hvjxVkwKjLqcLKF61hhO8IiWe)ZuAA88aL1LDc)CvXfnxSnYAswFE8hjRG6O6J)SWyKjPUZNuR5MErsRvDevg3A32TMNDQYl(80hnEXoUxmzQi(ldw29AHSlWr79IVyHzyWj1UbIHUd3awZEXFuegCuZvAr6zu)80hWi79kCVw6toO64RKh5YyzJcWVdl8PPFe)S6MF7MzQpRSf1SYd8Dpyue2CHlpqfz2WSjPQtNuXVdlC5wY2bMSyGrQsGgNFhm3h6gyZlasWVWcJ(bkHifnYD3(WGxHocD(myPu7UWTaYKV01ZxYVwMYERpzPetNKDjC3HbhjFbeLmFYJeS1b1F7rZFxdMRnS0KW8WPxDJwcdbAUoYmpc9gj)dt2QM9BNEDL5QWCaO3aPN5bRQtijxuqvR(J)62VaSCBecSWs1Z)q2iCwQn1jkFLF5DZcxj8y)ktPXrB)4KPPEBsQ0AitEOiyiX1sgJaoWO6DtZtdQXlxVkk9IcaBas66aj8FViXGjk(uBsvi3gUw39H9rZw(39JjY3gH44bPtvKbIYSNdh2R6BDZ4Y74U8u3k9KRP5Us)g2KVWbvFEEdUOZUCSeHN3Dhi)XiRZ)NsQkTRqx8)LEEXJ9A22kW6c)0T0bizPixxA8lvA0suMJ2tomHIe6MH0WBQ6XFklB9PPQHfSmtl29XitF1hTls6IcB0QaEzVjNbWZa4za8maEL9Ea9KV0pfqH8jUw3siJmVsJbB0Gn(oGn2xfHRmqwP9LVBlphVtS6jgeHSudMCxhtoY13nIWPumByx6Wn)EZN9HzZaNLuXpQVdVWGJb92GE)EGEBqr70OOdjsJHr4MYgSR8L7Nor)rrkpx7y55tN(L5ZEfgsiWqbMUKWHDrecXuWGXf9Tys3mzs85)Pu(EexeJIMpBzOlgo0fmFwB2NQqNAoc)FZsOhtz2lZLkHuzU9tPYrwtVCceKN)hXA(B3Ry4jJGhRNce5fsIkEqLkyj9XAQgj8fjrvpwXbpgcHSEkUitssu7KAOw3mEIS(A2vKJjjk)Jvu5KYfipY6zbseaJz8jfEzcBuYQhEwPK0Ypl0Y8NvzkxU4fPYskyGnLdDfHdWk7lkmtkRrYbeCriZsInmEKYESEYSSfzZY8EEsHZNfFvpjHmetSQWquJGVlO4vYQdjyk5AN1QSGzdPbZgWdMNjryg7mubsZWmMcEanwuPmK5fLImVmCK5fIKmpFwYSj0Kz2A3kNNmJJoeNFvvQAoX4WfS0t5OtULuzo0m2GQ6SWkmiTwKo)LsQQm2QeNKo3kYfeVDOqCYOcPkXfsTw)H9nlRRqJhlQ6AgYjNt(qgfBXqI6tQSiLw2qoTmlmSQKAzCFuCbj6wxuHvdDB0ffx5uAxkgQrygb1CKPgsYudlzQHMmBbs9upREEvTyElRMBzrd3ZIMUPfx7DTO132I6TVfcBCrCoHYf4ZRuUSdgxCPe)57iZFAcMUYbt3l(IAnDLmkCmA6euhRI4M(kxTb3C)TfpiYe3vFQdSL4oqtS)1o2x1gNQdiT1xYSjXPyId3PEFMdqDIoKbjOBJeiU9tkpscMyc5VmLcxJMaonbuXVS15Mh00G9MgRBc274b7QoTQQmTxv5I0ZIms))QSfU8f9Jhx8oDnnDtIE3orVQ7sT6z1ACCfD4QbexQjk5AhLu1J2NkmU4dzQwQ)7I7(ABpvzsU2oktwq3olOQNxedhOkC8dmBXAjSFQCRLP9e6p9S5)0gqaQAza12JcupQ4ZePPx81MDZxpQPrLFR2SoQHhupFIq1aaCTbaQ6HPYDRoyHaAfMs143V2(DvNWCEADzo5AtKQgN812jlEKPStCRNovBeFQEBsOQVltJEbOuvt611m9kdWmjQL)w2(GMlcSS9vkl6qdzR2nyB13PSLQY3QTgHRAYMExYM4DRcjvv9QRNFxH5NYtbNTEjiT1Z7lQKjMuK1wLC)5Vg0267vAVUZLOvyUvtE(1mpNKfR6BEipmU8S247kADz21AtTRk521SbH3nYD9DlFuZU)uPf0wc)UMzHvMGxRIAVSO1geNooIJQt(N)ZGId1Pnya2wKcynXmx7ygXdronMjFdr4IxKZNixqgI1erCTJiu(zML4T5Vcb0m)RbbYEEtEDSm6NPE8ptD5q2ZZ4XwVAQNPeUNrG8zUPoeolvGcsdYPIJwI6CzvmqJIm)gIkjyULawvwID7YcnLA8gi1wgsv82hKcPM(EyvAjzxwiMwgFSUuo75z8g8rd(ObF82fFuf17O4LqQj90kW8L3yiP1NIAppZ3GLAWs1GLQKVAZ6tvNWAlJXAfsCnW4DCyCLS5bpzTk9Bq4DIrBppSYwgQVHKA751hm49g8EZANVvbDrX3yzs6lqk5RMcbZXryOISMA1Uo0OICHQQgMq0KSy909koPcU9hwKEkJ7y4Ug4aAdHRm)7WTUEUNEzWFnie(kmK2ZN))(]]
)

-- (1.0.0 settings) each priority's stable id: the store keeps its setting values under it, so a renamed pack keeps
-- them. Hand-written, never changed.
spec:RegisterPackIDs({
    ["Combat (wowsims.com)"] = "rogue-combat-wowsims",
    ["Assassination (wowsims.com)"] = "rogue-assassination-wowsims",
    ["Subtlety (wowsims.com)"] = "rogue-subtlety-wowsims",
})
