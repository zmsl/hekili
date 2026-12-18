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
    20261218000,
    [[Hekili:TZ1EVnoUr8pl(FuTWTWjop2BVfRdqF37q71IMR)RvuSOJvTSKHEKDdGq(SxsrjksAoupSSJYwId3chsXHd5mZp(qJ(TC(YFB59EUPOL)6vxE1hNF18pD5LxU8(0x2JwE)E3vBDFc)Jq3D4)9pgT7r30xFy6xJ(AI)UKzRI2ztEQxcIC9is6Xm)G0FoC5JkfAYE0QL3)V)N)1)ZF(ZRkK1Y73475HOnaLScOp(8RpKUb96dLLDX6Oy0ZO4xFWdT2nla)4)()1F)1hWf)6dmbK5FbPdtUio6Pm0fE7tUWDFqYfLTzg(pM9FtIcT)aw6XUHjbyn2d)7isV5N86dUEErH)o8p2IEjz2Rp8NCtD)ScTy6)4N)nSq2KMUp5ZxCXt(PBYEKO4xi9O2yzIvTBU(MpD1TFA(L)461ZWZFXrR9dWZVURs9JctMTpgrNEw8yGRhYzDqwC8lV(lhu)pS4c8V3H88tDjv9HSeKt061opTYBXC1nijf5gKUr8r)G)6ftEmdRoLvplBVvckn1p8PeCzUXPo(HoLvYe8c0ZUjh0VeHTHkLTHrFn0Q8p2Vk9llycTSPoBefzHggfIWZy7ANGypUkrTXnnff7Sklob1sXX3efIKwsrN2NHnxZbeo(XC2hDO5S9YVwck6cImXHaOWe)Nro(PODj9PFuigfD2w)vBjYd7a9ekD2k3esR5FIvUbbo0)0jWpj9deOMf7C9dtX)Vd6B7JOwoHEMwSJB8oCipN0C39ywYgYJpDkO7RLGOOnXjApkefBL6J79lTTiHlr4jrSAGHGWHFOW0VCRnFFf7J1HuzNG1rRYsOtIeb(0lZcIUBbTvZkBcgAijLxup5ghhHffxJNoDcSAMlu1ZUH(4QWHaoEU7W41qQV1epurqEz)HdYfgrubDO3WuSYuocQAzHNrUc5zb8OhozuvpzYW2s)icAarmx3TyUD(0u3aCrZEAdwAbVGn1X(BrZqHUpgG8Guk96VOOkBXQOOap8VKRog569ITffevSoNq03sjYwyYgJjV3nMcBtNJ10Vwn0V5t0o(XJQkPlSEXbcxSwjzlw5HIEfwiopgef5DGC5QssOC1COe5x(7azkuPKufQJjxMpihogNzWHwVZk391Eb4Ldc3EGXNwAPnFAvV6HCt34SZnEBvFMxnsIZ2NMfxznlD7QkK4AyXfVZRtURjlgrdiysJ(NhmJuwmvTe92kMHDwNf)IIW7jGt35ASefdbHYLDX12P66vD2ylwZQeoTrs9CD7O9gqRSWZ1ppBox5ySKjqp8WR02CaoDuMcJxeEZkXBXEpkMPz(vvslX5R4TOgLL6Ke65qazzoU5tQMPsc8xHx2b)aE4FuQpL1X5Othg5t7vZS02mQhMunyFmMtPS8QIR4kN4sk7uk5AyMESGC4L33iWUfntH2sh6iCB5A6vRhffL6Sn0FnEbBCL3T42COAUbSMRbR5kf1Ww1t5wNwCTYvdluDU1bjGHJHXqR0vcuALHdHxxDRBfS9efLwJTwwkB18Yh21dptromfYjoRA1wMNHYAP(tYvX7qjQxALft)KRgVnm8rJsUtEa4Lr3ZGTDdA5A)N2K6ukMV0u)yBdO(IL55Nqnw8B1)NUuiYqQhkIr4mT3Ej3(UufLdeUYWVqbzHOe85iXJVsLecAZ4Sm2DwA3UhvpXRrnP2naVclW9(XVvmwnL70Mjof(FtH9n5CQ4RJj0(ekyCRh7U1QWabDh75PtmbfIbfKgoqtoJGrJjeFKhIZBRvDDlAv7CyNjnolKZhDKo490lUNoXgV4XUxSUfQuGcwUufFnClwPe20ehyBlgjODM4epE7MABcFh5HVnTiuFDAOZhlMp)gJpWO3hO4rvy9vjEL2NtS5zOTedTHW4HpY9WjjQvAaYjfPYnhV2y97MG7rDWdmssYuFn(wGVcxYrh5VKY53Ab)(EbgxCn)QBXpJWFd311EoIPTGuwlunTV4woFnHx4CU0lCMRfyTr04T4QlL0x76xIIWOQqKLLq8ivNJg5tbZChUWiUsRclMcwhlpweQsiO4W2OQjSX88ps2iwo87X)G5OcF4J13YsYtGnFi)ENYv(ENu)QDU2wmBc41TOWGxQuqQLlxjswBS3g0Xrp6OMKdLGpc9MbnM1XTzTgfOyvovMX7wCJf5n3wK2LKSKZjncF6n0xw8rtC7O3axUoTy(GYsTnYnTNSpOinLzlqvw7geEDT4nUpXN7Faoi5AsCnLlTC3IRjjlYbzVgONM1eDl()UzFb2SD8ToW9RbOKeS6IwLrfjBA2eunQdQeVflHylv3YfZh4sOaO55CzSPFKJOaio)s7A87OaIk0i)D7JJEg55ip7vMTpqBOfavIp9EWIAN73C4FSCnN8IBV03jjf)q)Dz7ktvi9YyIqll2Umjt2CWvJ8sCY2RP51wcXJRbmfuvUWj1STGY1EDPQElpUq7oC4H3kTbpBmINvN58QU5dvrxlUL9DsSdV4f57DRH17VHS230U)kcQpOm3x2HsqYA3PN9twHID18fJW9i0pAKVBqtzk0HVZj6xuIqfMKa4Dq4zTZkCajjhAbp(MG)7JUR2MK6(On0ZFnBgMfAtnIaNbKnmp4R2PWUYvAH323prAWlF34E8bMlRfAckMyWjZCUEOKU9vav5QJpKvZQYjgw2aVm2Hxe)q)aVhOVCRLYnLA1UDzYCyUXSJWXVpr9L)i(v5WVacdAL7MIY2d99oBm5JCtELzLMth0yxLF8XQ3ob03v90t6Ql5ni86H7u1pgz3))qzvvdf6rco1RlMpPFxgeVj8hFp9orTbI1v6)sLgTeWy0jQHjacO7hsJOQQh)PPO1VSagwWCrjVdWiRoqK2njDsHnguap257maEgapdGNbWRPZbmr9w)aGcfdCTFpHmYDKgd2ObB8naBe8T3nvvPwQVTL7kUFw9m6KuuQbtESJjN4h6NqOYjUlSRA6w8g7zuwahCwzfFVEgEPjhd6Tb9(Ta92GIoQrrNrKghRGUG3zh8W9lUv)lOuDSwEZXtV(llV)zumHeBL45ycpMMqOdzjfgx0Vwq4YLlIV8puX5V4I46OL3Vk2hdh67U8(HCm1Ib1Yu8)DFjfjRsF5s1esL16pLoF5v9Mjrwroag3Z)6vatpms(TBDGm3at6IRH6cEI)TJDJcodM0v30YjposbUBD8HSjmPBVTdDRpJRG7Ep7lZZWKo)JTSZjLlrGWDtduiao14hbSYegjMVFezMysl)KulRFwWqUAXltNXuWahk)PldhG7SFcqnP09RaqWjHqJj6W8lbhXhMdw8uy8Y7lsI2cZkKzU85l6hzSe(bNo2oEaP74AfRSqUXarfLXFGgwuLqCiaC0VUWsYks6TbLMK7jpj3dIs(izk5cJbesnh)4kzb0OrnsHYNuou(0qIYNiwu(etJY9HhLzBGCyiszM4Ahtkx4n22fZRPclbNZjGwJATP1SSCHc12L5buiTAKo)dqYmUqRKx)VwlQfKOEaiovKFwRy)SbB8WFI5Uk0I5c5nHaAHy03SWmdZpUQJ0rRUnWRUWeRBdmR7qtTUmN9wZTUftLY7kRr3kZKNEUDUywvE7N62S(bBr3mfx7FEL8EORM5kwHtAxkWeQSggvwdLkRHtLpDedTEMH(SoqALc3Xl3RN3UxFVEVZ997n4xWx3UHpPR4Ricc6MXK6uHyjolFJKh9Bi7rBCMo3otT9C8nT3yadJMbb1Wc43ybU)vHDtouCPlNFx3PF2bI)zn((NBFFORnrhqkOdBFpeMjW5WahH8d5iNGgfdidsW4gjOTxzfVpH4LwPDmLRHJE1tATnYATnhh0xN9(6RBC2h5o7YxhALZDBw2RT8z9rrO1)Fv0Iq8I(5Jt(GUJQUjqFChO32mmaEvTE7xrNU6b5xB8so3EjT9DVqfMG)HQUwP97KB(gAlvtsUZgktuW4okq(1MbffWrsWYj1YrZYX2DJbTvpO5ApHcTpAo0UhKOTww0E4Or7CGVlR(MP59lvZZ10OMtJu7CnCPTAY0(CYM2Nq60wnFAR2NwYYBqth7OPT91LlKKx84PdcJBBS7Nz7(1qVC)A8Jgtz)bKqUn2)ZT9xxIlZsvsL0YDV4L73NeZ9BY(mobuZTj86CgEv)Hcq9AfZh)RLFp(CrEQU)oM3Hgs7ECWA3VrrlTL3UhAI7EqyU7JL6U1XD3qK3ni7D3r67UB83D3iW7bHbVnWEVjWEIXFsOFYzYb05nQ)8pe3BcajGFkyb8J7JXNZNuMgWv8jrDo4b83k8zMkP4f1niubUjo)CgNtIILZcJQO2A34MJAlYP6Usv4DMRWbjlC2KWBgBH)MfpQzldnEYdOjuRgzmCMI3AkdVzT5udIBaIg5arqziJ4h8AJxLvx5u8bKuXn(mNBFgOpNZ6l0s9Neg)krNsoh34rCU9iGywJkRTyQ2qJ8phus(XT4vEteAw3y0SUYk5hNYBNRHmZAGnZKOZS3vVLzBiqbLo5uXrlbowgItZaI87jQKK62ayvtb2dlVM1OYBGuhyivOpU9QJN1QTKDAHygy8XUsI5hNYBWhn4Jg8X3V4JqSKgWHq6iHNlXLYVZqs7oPNFCQVbl1GLQblf(fGovvXAPa9M4aDPaxdm(4gg)gqoYrK(Vv(T68gXr6hhw5ad13tAs)4gdg8EdEVzVZVxbDtlsgDs4RRs68UccwGg9spKhUBxMUNEi7Ad1WsQlMhRNExXLviC)WYeECXadp0CZs3qyF5)gARFG)Rpm9VefJEgfth5l)Fp]]
)
spec:RegisterPack(
    "Assassination (wowsims.com)",
    20261218000,
    [[Hekili:TZ16UnoUv4Nf)hvlSdCIZLzMDW4aSf92UODBrZ2)Afgl6yvllzikLzdGqE2lPOefjnj1fl7OmLyXoWHu8Wd55C(49VLZx(BlV3hKcx(RxD5vFC(vZ)8LxE5Y7tFzpC597bR2cEc)JiWo8)(tieaHcIaPbXrV(W0Vf)nuWo0SvX7CjF8lHXaFIaFmlim9NJw(OszJ2dxT8()9)8V(F(ZFbWlYL3VjW3hslheTYCn(LxFiDd81hkt7I1XjWNHjV(GpCnilm91h(P)1F)1hWjJ)LKCYcUGOfOlsIFkdEH)E0fG9HOlkl6m8Fm7)IIJC)aUssarOqCZWh)7ysLgGE9bGVFC0Fa)JTWxqZE9H)eif8ffkZ0)Xp)ByHSjnDp6lxCXtbPBYEKO)xi9PUyzI15BU(MpF1TFE(LFA96z4o1K41bH4(EWkIQJMTpbIl8JG0fpgc8HERdZssE51F5G8)HfxG)9oOFqArR(dziOx861EpTYFXC1faLcbHPBe)0peSEXKhZWQtz2ZY27GGPPbrpHWPbss9cI8kZKj4fWNbOdQxIW2qLY2O4Vf5u(h7xL(1fmHwwuVnIISqdJJG4ESDTtqSpxLO2astHjERYsqWwko(IOqK0ukQ0(0S5kUgHJ)mV9XhAoBV8RLGIQGitCiamcf8m0lifUd1N6rHyuuzBdwTLipSd0tW0zRaisP5)IvGWqp6F6fgGs)abgAXoqquk()9G)((yQLtOMPj7bs2HJ85Kgy3JzOnKpF6uTUVocIIweV49WiyItAaU2V01HeUeJ7eXQbgjch(bJs)6TU811tGKK4u4hwhVkdr72MoDIEzNlK1ZGOaCwy)wpFWomaSU60zIpSiYSS(WrMcQbvqhAcNIvg6xXkzH5mxH8C08Pe1(PxMfgF3cP8xfJsDDm3I01Gi9X3TyUB(0uqioPzpTblTWxW2NKGTWzWiWJHqFDkLz9xuuLLyvCCOp(xYzNab(V46qr(eZZlc(7Pezl0zJbs3dsOyT0(yd1Rtd1B(eJTFCRQs6cG8hiCXCLKTyMhk6vyH49yyCS)bYLlljHYLZHsKFmRdKPqMssvipMCz(GCGpCMbpA(ERa7R9cWy4rBpW4ttT0MpTQw9HG0nE7ajBRQZ8Qwss2(0SKkRzPBxvIexdhU4DEDcSMmccnGGjn6FEqpszYu1s0BROh2BDwYlkcVNOT7o3GLOOjiKUSlUXk1uTAYg7WkwLWPfsQMRlhT20ukhCF9ZZMZLoglzIUpE4vAxoaNoktH2lepdJKTyVhf90m)QkPH8(gEELXzPEOiFpcilZXnFsvpfkmyfEyh8h4J)rP(uMhNJoTzKpTxfZXyXOEys5G9XyoLYYRkUIlDIlPOtjP)rZuvS9uUsZ4nAB5ytv4QXXPEBJcwJh4bN5DlUnxxo3OnNR1MZvkYHHERCkalUwjQEHQZHNtcQhdTHwPReiHkdhep(Wwqf8ZefPwJruMkBuPYpg4J7PiZKh6LKvnQbZZqzUu)j5S4DOe1lJYIPFYzJNobEE5O7KBa(z0X(CDBqlxh80MuVsX81MQhxxnQVyA(biQXIFkR)4Lcrgs1qrmcNP92l5M)GQOCnHRom7ByweeHxedU9vnkVUrqSolJCNL2nli1D8gutQDtJxHJ25WWpLcwoLZyKjof(Ft17BY5uXNhtO9juW6wp2DRvHbo0ZY2guiguqk4a15mcAn2q8rEioVTw12gyuTZ17mzWzHS(OJ0bVNEX90j26fp29InnqLcuWYHQ4ZHBWkLWM24axxXibJ9eN42B3uBB47ip8TPbH6RtdT)yX853y9bg9(afFQcRVkXR0(CInpdTLyOnewp8rUho5wcLgc9sHQCZXJnwF2eCFQhUHrUHg1BJVJ2JIKS0r(nPC(To6p3snTlUIF1T4Vr4V1x11EoIh)U0PVx1TV4woFnHdonx6Gt5kbwBenElU6sj91T(queAvfISmfIhP67Aq(uTxBeUWiUuRclMQnp29XqilHGIdlJQIWAZZ)izIy56pp6d6Jk8HpwFlhjpbw)H85oLR8CNuF0ox7kEQ486wCu4lvki1YLRejRn2Bl64OhD0WntKGpQ7KbTM1XTzTgfOyuovMX7wCJd5KBlUZFKB7LxAmE1BWVU4J242rVbUCCAX71i7kAr2PD0(WI7ilBaQYC3aXJRLSb8e)DytJdsUHlGLYHwUBbESf2GV13clTEAotmn4)7M5f4YMX36qW3cHiewDHRYOIK1nBdQg1bvI7ILqSLQD5I5dCPUaO55C38WGyprbqC(LM143rbevOrb72Ne)m03tU3R82(OBcTAqL4VEpyrTd87E8FwUHvEXnx67KKsquWUSDLxviZYyIqjlMUm5MS5HZg6J8Y2BO41wcXLRPPlOkDHvQ56O7oJB6kx3YLl0UfhE4UsBXZgJ4z13aCv78HQORf3YUV)7WdErESvnmE)nKX(M29JiOEHYCVqbLGK1UtphGwbtagE5dCFc9Xp8DdAktHo8mNOVmcHmSxcG3bHN1oR6dij3HwTlFtW)9rWQTOuWJU6((Rz9WSqBQruZAaznZdE9jf2vUul82((jst)W3nohFn9L1cfbtigCsphWhI62RzPYvhViRMvLtmSSfEzSdVi(G10UpqF9whLtk1PDZYK5WCJDgHJFFI6n)r8v5WpacdALBNIY2R7X2An5JCtELzLENoOXUkFeTQNoHU3h80t6Ol5ni86M7u1Fgz2))qzwvnf6sco1JlMpPFBgeVj8tVNotuxnX6k9FPsJMI2y0jQHj0eq3pKgrv1m(ttrRFDHEyb7gL8oaJSAbrgNK0jf2yqb8yRVZc4zb8SaEwaVMwhWe1t9tduOyGR77jKrUL0yXgTyJVbyJAp9UPQs1r9UTCxX(ZAMzIKIsTyYJDmzuquaIqjrCByxv3T4o2ZOSao4SYm(EDn8sDow0Bl69Bb6TffDuJIoJinokPCbVZU2f3V4wZhqP6yT8MJNE9xwE)ZWecdQkX8Ues0eriOxjfgN0VwWeWLdIV8pwr4S4K4QOL3VkjadhgawE)q2MArJAzk()UVKFEvPVCx1esM16pLlz5v9MzWurcOfxZ)6vA6EymmB3QazIPLufxRRk4zD2ownkiSwsvDtl784yK2UvXhsLTKQ92ouTbmIQT71CGmj3sQ8p2YkNKUe712nnqHa4uJpPXktOdx(6rKwCjL8ZsLS(B1gYvlEzU0Lcg4rj2Bz4aCL9JAutkT1kaeCsytxIom)sTTyZSP7asNU1T8YexEFXf0L4YquX2cdrvcXMGMLK1fw4vXLrBqPH3EYdV9GiEpsM4TWyOdKMJ)vLSag0OgPO3tkh9EAiP3tel9EIPP3(WtVSj2nme1ltCTJPEl8gLhpxh0qnfvj4CorR1OwBAnl(wOqTDuFnkKrnYK)HwYYTqRKNuqTwulir9qJ4urkzTIvYgS2d)kz7Qql6lA7CuQPhyHEgMFCvfzIUBBGVB1t4TnW4TdnL3YC2BnN3w0vkppltt37Gj5z7j56jLN3zvpxbwS04P6PKxdCYRbs51aR8E6OwyZCl8zTH0kfUJBpup3FO(UbrN7DiAW3IOUThrsBsureK2ftjwPcXsCw(gPF43q(h26mDMDMUsErX9DwCAmmgAeudRg)ghTZ0syEpdfBSY531DcmDGyWuRV)523x3MuBciDWxUGnW5WahHByWr2bnkAqwKGXnsG8w9P94F48je3EfJTPCdS8QzApTrEpT54G(6S3xFDRZ(i3zx3jd2MH9AlJiFuuI8)xfTieVyU)4K3O7OQBd0h3b6TDh61pQwV9RODx9G(KTEjNBVK2EnkOctW)qvvR0(DYnFdTLQjj3zdLnkyChf02ZkJJMzLV(fhnp562noywDJMR8esy(OzH5EqdZg5H5HJiMZ18YE67DvUFxw5CdfQ5lIOBUb2ywnDmFo5J5tiHmRMrMv7tlz5TOPJD002EC5cxhjE80bHZMT29ZTDx3H7xJF04L(EaP0zR9)CB)LpAA(jiXUuFkj25EXSZVpP253K5zCci3zB415m8IHLw61kEZXV2WLBx1(3X8omq7ZJdEF(nkAPTm)8qt9Zdc3pFSK)Sj2Fwh9pRL)N7ibq3ngGUBua9GWb0wyV3eypX4pj0V2(UzQFOcIZnrdnsFk4r6J75CZ5tktK0kE8oNdMK(TcFMPskoOUbHmPTX5NZ4CsuSUhCvTBCZrTf3P6Us20DMTP1s30SoH3m(M(nlE0WugACLh66qDAKZPzkERjD6M1MtniUfiAKdeP7gYi(0mBCRS6kRupG0sT1N5C7ZiFzlQ8zQ3ql1pjm(rIoLSwT1J4C7rO9POwATfVQn0i)ZbPwFCdEL3eLy1noXQR8A9XP8U5gOdRg4dljcX6D1Pm7QduqPtovC0u0hlRJvS0e53tujj1TbWQMcShwMXQrL3cPoWqQY3sNki1QLN1QPKDAHygy8XUsd2hNYBXhT4Jw8X3V4J6OdmnlcPJuMTeB8(odjT70M9XP(wSulwQbSu9ha6uvjBKeTBIfTLcCTW4JCyCTCKJibsR8T68gXY2hhw5ad13tI2(4Adw8ElEVDUZVxbDtlUm6KWxGscHUccwGhbtpKjNB3nDp9q(zwxblj)wESE6EfxMHW(dltzUfnmCtdKLUHWFV)n42GWGxFy6Fjob(mmH2Yx()o]]
)
spec:RegisterPack(
    "Subtlety (wowsims.com)",
    20261218000,
    [[Hekili:TZ1AVnoUv7Fl(lQwyh4eNlZm7GXbOfT9T7I2Tfn77xTIIfDSQLLm0LmtaeYV9skkrrsZd1fl7OmLyXoWHu8Wd55CE49NLZx(7lV3ZnfT83U6YR(48RM)5lV8YL3N(YE0Y737UAR7t4Fe6Ud)V3N9yAak9LxFy63I(wI)UKzRI2zt(UxcIC9iY6Xm)G0FjC5JkfBYE0QL3)V)N)F)))LVKukTL3VX3Zdrlckzfy98LxFiDd61hkt7I1rXONrXV(GhATBwq6Rp8h)x)9xFaN8RpWjIm)livBYfXrpLHUWBFYfU7dsUOSuZW)XS)tsuO9hWYp2nmjaR3E4FhrQp)KxFW1Zlk8pG)Xw0ljZE9H)SBQ7xuOht)h)YVJfYM009jF5IlEYpDt2Jev)cPp1gltS6EZ1385RU9ZZV8tRxpd3lghT2pa3p7Uk1pkmz2(yeUWp6MU4XaxpKZ6GS44xE9xpi)FAXf4FVd55N6sY6dzjiNO1RDEAL3I5QlqskYniDJ4N(b)1lM8ygwDkZEw2EReuAQF4tj40CJtD8dDkZKj4fONDtoOEjcBdvkBdJ(wOv5FSFv6xxWeAzrD2ikYcnmkeH7X21obX(CvIAJBAkk2zvwCcQLIJVikejnLIkTpnBUIdiC8N5Sp6qZz7LFTeuufezIdbqHj(pJC8tr7s6t9OqmkQST(R2sKh2b6ju6SvUjKsZ)fRCdcCO)PtGFs6hiqol256hMI)Fh033hrTCc1mnzh34D4GEoP5U7XSKnKpF6uq3xlbrrlIt0Euik2k1hx7xABrcxIWDIy1adcHd)qHPF9wB(66j344Ou0hwhTklH2TnD6eyzNlK1ZUH(4SW(ToEU7WGTq1P1epurKzz9HJmfudQGo0eofRm0VIvYcZzUc5zb8Pe1(PxMfeD3cP8xfLKABPVfb1Gi9X3TyUD(0u3aCsZEAdwAbVGTpX(BrZqHUpgG8Guk96VOOklXQOOap8VKZog569ITff5tmpNq03tjYwOZgdKU3nMI1s7J1uVwnuV5t02(XTQkPlaYFGWfZvs2IzEOOxHfIZJbrrEhixUSKekxohkr(XSoqMczkjvH8yYL5dYb(WzgCO57SYDFTxagdpC7bgFAQL28Pv1QhYnDJZo34Tv1zEvljoBFAwCL1S0TRkrIRHfx8oVo5UMmccnGGjn6FEqpszYu1s0BROh2zDw8lkcVNa2DNRXsu0eesx2fxBLQRw1zJTyfRs40cjvZ1LJwBaLYc3x)8S5CPJXsMa9XdVsBZb40rzk0Er4zyeVf79OONM5xvjTeNVHNxzuwQtsONdbKL54MpPQNkjWFfEyh8h4H)rP(uMhNJoTzKpTxfZsBXOEys5G9XyoLYYRkUIlDIlPOtjP)byQkMEkBPz8gUTCSPkC1OOuNTH(RXd8GZ8Uf3MdLZnG5CnyoxPihg6TYPaS4ALO6fQohEojOEm0gALUsGeQmCi84dBDRGFMOi1AmIYuzJkv(XUE4EkYm5roXzvJAW8muMl1FsolEhkr9sRSy6NC24PtGNxEYDYnaVm6yF22nOLR9FAtQtPy(At1JTnG6lMMNFc1yXpL1F(sHidPAOigHZ0E7LCZFqvuoq4QfZ(gKfIsWlIb3(QgLhAeeJZYi3zPDZcsDhVg1KA3a8kSaNdd)uky5uoJrM4u4)nf23KZPIppMq7tOGXTES7wRcdCONLTjOqmOGuWbQZze0AmH4J8qCEBTQTnqRANd7mPXzHS(OJ0bVNEX90j24fp29I1nqLcuWYHQ4ZHBWkLWMM4aBBXibT9eN42B3uBt47ip8TPbH6RtdT)yX853y8bg9(afFQcRVkXR0(CInpdTLyOnegp8rUho5wcLgGCsrQCZXJnwF2eCFQdUHrUHg1BJVf4rrsw6i)Muo)wl4ZTeODXv8RUf)nc)nCvx75iE87sN(Ev3(IB581eo40CPdoLReyTr04T4QlL0x76drrOvviYYuiEKQVRb5tbV2iCHrCPwfwmfmp29XqilHGIdlJQIWAZZ)izIy5WNh9b9rf(WhRVLLKNaR)q(CNYvEUtQpANRTfpvCEDlkm4LkfKA5YvIK1g7TbDC0JoQ5MjsWhHozqJzDCBwRrbkgLtLz8Uf3yro52I78h52E5KgHx9g6Rl(OjUD0BGlhNw8EnYUIwKDApzFqXDKLnavzUBq4X1I34(e)DydWbjxZfWs5ql3Tap2cBW36BHfONM1eDd()UzEb2Sz8ToW9BbOKeS6IwLrfjRB2eunQdQe3flHylv7YfZh4sOaO55C38q)ihrbqC(LM14pqbevOr(72hh9mYZrU3R82(anHwauj(R3dwu7C)Ud)NLRzLxCZL(ojP4h6VlBx5vfsVmMiuYIPltUjBo4SrEjoz71u8AlH4Y1a6cQsxyLA2wq3zCDx56wUCH2T4Wd3vAdE2yepR(gGRANpufDT4w299FhEWlYJTQHX7VHm230UFeb1luM7fkOeKS2D6z)KvOyxnV8bUpH(4h(HbnLPqhEMt0xgHqgMlbW7GWZANv4asYDOfC5Bc(Vp6UABsQ7J2qF)1SEywOn1icSgqwZ8GxFsHDLl1cVTFCI0Gh(UX54d0xwl0eumXGt65C9qjD71Su5QJxKvZQYjgw2aVm2HxeFWAG7d0xV1s5KsTA3Smzom3yMr443NOEZFeFvo8dGWGw52POS9qp2wJjFKBYRmR070bn2v5JOv90jGEFWtpPJUK3GWRBUtv)zKz))tLzv1uOlj4upUy(K(Tzq8MWp9E6mrTbI1v6)sLgnfWy0jQHjacO7hsJOQQh)PPO1VUagwWSrjVdWiRwqK2jjDsHnguap267maEgapdGNbWRP1bmr9u)aGcfdCTFpHmYTKgd2ObB8naBe807MQkvl172YDf7pREMjskk1Gjp2XKt8d9tiuse3g2v1DlUJ9mklGdoRmJFuxdVuNJb92GE)wGEBqrh1OOZisJJskxW7SdU4(f3Q)akvhRL3C80R)6Y7FgftyqvjQ2LqIMjeg5vsHXj9BfS(B5G4l)tveolojUkA59RI9XWH(UlVFiBtTOrTmf)F3xYpVQ0xURAcjZA9NYLS8QEZmyQib0IR5F7kGUhgdZ2TkqMyAjvX1qvbpRZ2XQrbH1sQQBAzNhhJ02Tk(qQSLuT32HQ1NruTDVM9Lj5wsL)Xww5K0LyV2UPbkeaNA8jaRmHoC5RhrAXLuYplvY6VfmKRw8YCPlfmWHsI3YWb4k7NbutkT1kaeCsytxIom)sWwSE20DaPt36wEzIlVV4c6sCziQyBHHOkHytayjzDHfEvCz0guA4TN8WBpiI3JKjElmgqG0C8VQKfqJg1if9Es5O3tdj9EIyP3tmn92hE6LnXUHHOEzIRDm1BH3O845qqd1uuLGZ5eqRrT20Aw8TqHA7O(akKwnsN)biz5wOvYtkOwlQfKOEaiovKswRyLSbR9WVs2Uk0I(I2ohLA6bwONH5hxvr6O72g47wycVTbgVDOP8wMZER582IUs55zPB6EhmjptpjxpP88oR65kWILgpfMsE1WjVAiLxnSY7PJAH1ZTWN1gsRu4oU9q9C)H67geDU3HObFlI62EejTjrfrqGlMsSsfIL4S8ns)WVH8pSXz6m7mDL8II77S4ammAAeudlGFJf4mTeM3ZqXgRC(DDNathigm147FU99H2KADaPd(Yfmbohg4iCddoYoOrrdYGemUrcK3QpWJ)HZNqC7v02MY1WYR6P90g590MJd6RZEF91no7JCNDOtgSnd71wgr(OOe5)NkAriErF)XjVr3rv3eOpUd0B7o0dpQwV9RODx9G(KnEjNBVK2EnkOctW)qvvR0(DYnFdTLQjj3zdLjkyChf02ZkJJMzLV(fhnp5A3noywDJMR8esy(OzH5EqdZA5H5HJiMZbEzp99Uk3VlRCUMc18fr0oxdBmRMoMpN8X8jKqMvZiZQ9PLS8g00XoAABpUCHRJepE6GWzZg7(52UdD4(14hnEPVhqkD2y)p32F5JMMFcsSl1NsIDUxm787tQD(nzEgNaYD2eEDodVyyPLETI3C8R1C52vT)DmVdn0(84G3NFJIwAlZpp0u)8GW9Zhl5pRJ9NHO)zq(FUJeaD3ya6Urb0dchqBG9EtG9eJ)Kq)A77MP(Hkio3eaAK(uWJ0h3Z5MZNuMiPv84Dohmj9Bf(mtLuCqDdczsBIZpNX5KOyOhCvTBCZrTf3P6Us20DMTPbPBAwNWBgFt)MfpQzkdnUYdOouRg5CAMI3AsNUzT5udIBaIg5arq3qgXNMzJBLvxzL6bKwQn(mNBFg5lBrLpt9gAP(jHXps0PK1QnEeNBpcWNIAP1w8Q2qJ8phKA9Xn4vEtuIv34eRUYR1hNYBNRHoSAGpSKieR3vNYSneOGsNCQ4OPahldXkwar(9evssDBaSQPa7HLzSAu5nqQdmKQ8T0PcsTA5zTAkzNwiMbgFSR0G9XP8g8rd(ObF89l(ieDGbSiKosz2sSX77mK0UtB2hN6BWsnyPAWsHpa0PQswljA3elAlf4AGXh5W4GCKJibsR8T68gXY2hhw5ad13tI2(4Adg8EdEVzUZVxbDtlUm6KWxxLecDfeSapcMEito3UB6E6H8Zmublj)wESE6EfxMHW(dltzUfnmCtZnlDdH)E)BOT(b(V(W0)Aum6zumTLV8)c]]
)

-- (1.0.0 settings) each priority's stable id: the store keeps its setting values under it, so a renamed pack keeps
-- them. Hand-written, never changed.
spec:RegisterPackIDs({
    ["Combat (wowsims.com)"] = "rogue-combat-wowsims",
    ["Assassination (wowsims.com)"] = "rogue-assassination-wowsims",
    ["Subtlety (wowsims.com)"] = "rogue-subtlety-wowsims",
})
