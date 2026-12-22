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
local HIDDEN = {
    label = L["You Are Hidden"],
    doc = L["Yes while you are hidden."],
    type = "bool",
    say = { yes = L["You are hidden"], no = L["You are not hidden"] },
}
local HIDDEN_LEFT = {
    label = L["Hidden Time Left"],
    doc = L["The time until you are no longer hidden; 0 while you are not."],
    type = "seconds",
}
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
    }),
    {
        label = L["Hidden"],
        doc = L["Whether you are hidden by one of these: {spell:1784}, {spell:1856}."],
        category = L["Hidden"],
        fields = {
            all = HIDDEN,
            rogue = HIDDEN,
            remains = HIDDEN_LEFT,
            all_remains = HIDDEN_LEFT,
            rogue_remains = HIDDEN_LEFT,
        },
    }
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
-- (`targetOnly` beside it: the points are the current target's)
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
        targetOnly = true,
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
        targetOnly = true,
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
        targetOnly = true,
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
        targetOnly = true,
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
        targetOnly = true,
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
        targetOnly = true,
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
        targetOnly = true, -- works on some creature types only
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
    20261219001,
    [[Hekili:TZ1EVnoUr8pl(FuTWTWjop272fRdqF37q72IMR)RvuSOJvTSKHEK9cGq(SxsrjksAoupSSJYwId3chsXHd5mZp(qJ(TC(YFD59EUPOLF9QlV6JZVA(NU8Y5lVp9L9OL3V3D1w3NW)i0Dh(F)Jr7E0n91hM(TOVL4Vlz2QOD2KN6LGixpIKEmZpi9Ndx(OsHMShTA59)7)5F9)8N)8QczT8(n(EEiAdqjRa6Jp)6dPBqV(qzzxSokg9mk(1h8qRDZcWp(V)F93F9bCXV(ataz(xq6WKlIJEkdDH3(KlC3hKCrzBMH)Jz)3KOq7pGLESBysawJ9W)oI0B(jV(GRNxu4Vd)JTOxsM96d)j3u3pRqlM(p(5FflKnPP7t(8fx8KF6MShjk(fspQnwMyv7MRV5NU62FA(L)461ZWZFXrR9dWZVURs9JctMTpgrNEw8yGRhYzDqwC8lV(lhu)pS4c8V3H88tDjv9HSeKt061opTYBXC1nijf5gKUr8r)G)6ftEmdRoLvplBVvckn1p8PeCzUXPo(HoLvYe8c0ZUjh0VeHTHkLTHrFl0Q8p2Vk9llycTSPoBefzHggfIWZy7ANGypUkrTXnnff7Sklob1sXX3efIKwsrN2NHnxZbeo(XC2hDO5S9YVwck6cImXHaOWe)Nro(PODj9PFuigfD2w)vBjYd7a9ekD2k3esR5FIvUbbo0)0jWpj9deOMf7C9dtX)Vd632hrTCc9mTyh34D4qEoP5U7XSKnKhF6uq3xlbrrBIt0Euik2k1h37xABrcxIWtIy1adbHd)qHPF5wB((k2hRdPYobRJwLLqNejc8PxMfeD3cARMv2em0qskVOEYnooclkUgpD6ey1mxOQNDd9XvHdbC8C3HXRHuFRjEOIG8Y(dhKlmIOc6qVHPyLPCeu1YcpJCfYZc4rpCYOQEYKHTL(re0aIyUUBXC78PPUb4IM90gS0cEbBQJ93IMHcDFma5bPu61Frrv2IvrrbE4FjxDmY17fBlkiQyDoHOFlLiBHjBmM8E3ykSnDowt)A1q)Mpr74hpQQKUW6fhiCXALKTyLhk6vyH48yquK3bYLRkjHYvZHsKF5VdKPqLssvOoMCz(GC4yCMbhA9oRC3x7fGxoiC7bgFAPL28Pv9QhYnDJZo34Tv9zE1ijoBFAwCL1S0TRQqIRHfx8oVo5UMSyenGGjn6FEWmszXu1s0BRyg2zDw8lkcVNaoDNRXsumeekx2fxxNI)bwrj48jFzXLZUXAQo1qNr3I1SQEJ2ijvPUD0WnGwzHN8FE2CUYXGltGE4HxPT5qG6OmfgVi8UxI3IDNuyVzoAvslX5B49SgLL6Ke65qqDzEY5tQMPsc8xHxhc)aE4FuQpL1X55thg5t7vZS02mQlNunyNoMxQS8Qc04kN4Jk7Lk5AyMESGC4L3ijW2hntH2sNcjCB5I8vlqffL6Sn0FnEfCCL3T42COAUbSMRbR5kf1Wwgu5EPwCD1YJB8fpnu4wUfgjGHJHXqR0vcuALHdHxODRBfS9efLwJTwwkB59Yh21dptroDfYjoRA5xMNHYAP(tYvX7qjQxALft)KRUCD07KhaEz0nryB3GwU2)PnPovlh3u)yBdO(IL55Nqnw879)txkezi1dfXiCM2BVKBJyQIYbcxz4xOGSquc(GL4XxPscbTzCwg7ol9C7KQTeA0BQHeWnXcCZG87nJvt5EXzItHd5uyNvoVm(6ycTpXgg)8XUFUkqrq3XEECftqHyqbPHd0KZiy0ycXh5H48262Sy2eTJJCyVlnEpKtqDKE890TUNE1g36XUBTUvUualwU2fFnCREPeh1ehyBlgjODM4epE7MABcFh5HV6xvQ)on05JfZNFJXhy07du8OkS(QeVs7Zj28m0wIH2qy8Wh5E4KC7kna5KIu5MJxBS(TxW9Oo4bgjVAQVOFlW36l5SK8xJ58BTGFfXaJlUMF1T4Nr4VH76AphXmDqkrhyNU4woFnH3rDU07OMRfyTr04T4QlL0x76xZIWOQqKLLq8ivNwh5tbt2hUWiUsRclMcwhl1xeQsiO4W2OQjSX88ps2iwo8R()G5OcF4J13YsYtGnFi)MPYv(MPu)YFU2wmbe41TOWGxQuqQLlxjswBS3g0Xrp6OM8jLGpc9UdnM1XTzTgfOyvovMX7wCJf5D7wKPMKeRZjncF6n0xw8rtC7O3axUoTykKYYgoYvVNSpOiZMzlqvw7geEDT4nUpXNUGaoi5AY1nLlTC3IRjPtYbj8gONM1eDl()UzFb2SD8ToW9BbOKeS6IwLrfjBA2eunQdQeVflHylv3YfZh4sOaO55Cj5PFKJOaio)s7A87OaIk0i)D7JJEg55ip7vMpqqBOfavIpbGWIAN7V5W)y5Ao5fBV0etVOu8d93LTRmzI0lJjcTSy7YKCDZbxnYlXjBVMMxBjepUgWuqv5cNuZ2ck981LD7T84cT7WHhER0g8SXiEwDY2R6MpufDT4w2NwXo8IxKprUgwV)gYAFt7(RiO(GYCFmikbjRDNE2pzfk2vZhzc3Jq)ot(UbnLPqh(oNOFekcvyYkG3bHN1oRWbKKSSf84Bc(Vp6UABsQ7J2qp)1SzywOn1icCgq2W8Gp0Nc7kxPfEBF)ePbV8DJ7XhyUSwOjOyIbNmZ56Hs62houLRo(qwnRkNyyzd8YyhEr8Bde8EG(YTwk3uQv72LjZH5gZoch)(e1x(J43Td)cimOvUBkkBp0NiTXKpYn5vMvAoDqJDv(9kRE7eqFk2tpPRUK3GWRhUtv)yKD))dLvvnuOhj4uVUy(K(Dzq8MWF8907e1giwxP)lvA0saJrNOgMaiGUFinIQQE8NMIw)YcyybZfL8oaJS6arA3K0jf2yqb8yNVZa4za8maEgaVMohWe1B9dakumW1(9eYi3rAmyJgSX3aSrW3E3uvLAP(2wUR4(z1tcusrPgm5XoMCIFOFcH9N4UWUQPBXBSNrQbCWzLv896z4LMCmO3g073c0Bdk6OgfDgrACej6cENDWd3V4w9VGs1XA5nhp96VS8(NrXeEVvIAKjuFAcHbLLuyCrFTGJMlxeF5FOIMGXfX1rlVFvSpgo03D59d5yQfdQLP4)7(swvwL(YLQjKkR1FkdaZR6nZ7SI0gmUN)6vatpmEbUBDGmDct6IRH6cEUcUJDJcAgM0v30YjpoEeUBD8HeqmPBVTdDRpJEH7Ep7ltnXKo)JTSZjLlX5WDtduiao14hbSYesmMVFejZysl)jPww)SGHC1IxMbKPGboukxxgoa3zFcqnPmeSaqWjHdKj6W8lbhXhMdw8SE8Y7lsI2cZkKzU85l6hzSe(bNocsEazi5AfRSqUXarfLXFGgwuLqCiaC0VUqSYks6TbLzL7j1k3dUv(ijx5cJbesnhL6kzb0OrnY6YNuAx(0W7YNiIx(eZ8Y9H6LzBGCy4EzM4Ah5lx4n22fZR5glbNZjGwJATP1eZCHc12L5vRqDJZMZ15WaY)XfQP8gcQvRAbjggdiov0JwR4hTbB8WFe6Uk0I5c5DLaAYym(SWmdZXUQJ0XeVnqfVWCXBdKX7qZgVmV)wthVftLYBtRr3kZKNE6GUywvE)O629(b7z3mfx7FEL8MQRM5kwYtABlWCWSgsywdlmRHgMpDCjTEYK(SoqALc3XB7RNx3xFVVVZ9f(n434x3UYpP78Ricc6QYK6uHyjolFJ8n9BiHtBCMo3otT9G9DEZYawknJkQLgWrYcCdTcBVCOOFxohXUZyTdeL1Acgo3bdqxSIoKvqh2(EQmtGZHboczqYrobnkgqgKGXnsqBVulEFc9lm2ax2QHwF1ZZTns0Tnhy0xV)(68B8(h5E)Y3GAL3EBwhSTuG9rXb2)Fv0Iq8I(5Jt(GUJQUjqFChO32KsaAzUMSmnnk6dFzB8so3EjT9TZqfMG)HQUwP97KB(gAlvtsUZgktuW4okq(fRbffWXRWY5bZrtmY2DJ0TvpO5ApH1TpAA3Uh8UTwI3E4yE7CGpLR(MC69l70Z10OMZ8u7Cn0VTA(3(Csa3Nqg4wnfCR2NwYYBqth7OPT9fQlKxy84PdcjDBS7Nz7(1qV()A8JgZY)bKdVn2)ZT9xxUoZYUsLm5DVOY73NC59BY(mobS5Tj86CgEv)Tfq9AftH)RLFt)CrEQU)oM3HgE(ECq03VrrlTLQVhAU(Eqi77JLTV1r33q89niHF3rg)UBu(D3487bH0VnWEVjWEIXFsOFYP2b05nQ)Ire3BcaVHFkio8J773NZNuM5Wv8vuDoOo83k8zMkP4f1niShUjo)CgNtIILtlJQO2A34MJAlY66UYU4DMEXb5xC2KWBgbJ)MfpQzldnEYdOjuRgjzCMI3AwgVzT5udIBaIg5arqziJ43iBJxLvxPH8bKhYn(mNBFgOp4Z6l0s9hng)krNsAk34rCU9iGiJJkRTyQ2qJ8phSy(XT4vEtCGw3ibTUsK5hNYBNRH)ZAGa0KyaT3vVLzBiqbLo5uXrlbowgIg0aI87jQKK62ayvtb2dlvO1OYBGuhyivOp)9QJN1QTKDAHygy8XUY75hNYBWhn4Jg8X3V4JqeRgWHq6ihPlr)YVZqs7opPFCQVbl1GLQblf(fGovvXAzn9MOnDPaxdm(4gg)gqw0rKXWv(T68grR6hhw5ad13tMv)4gdg8EdEVzVZVxbDtlsgDs4RRsgaVccwGO9spK6UBxMUNEiHCd1Ws2oMhRNExXLviC)WYCKCXadp0CZs3qiS5)gARFG)Rpm9VefJEgfth5l)F]]
)
spec:RegisterPack(
    "Assassination (wowsims.com)",
    20261219001,
    [[Hekili:TZ16UnoUv4Nf)hvlSdCIZLz2DW4aSf92UODArZ2)Afgl6yvllzikLzdGqE2lPOefjnj1fl7OmLyXoWHu8Wd55C(49VLZx(BlV3hKcx(1RU8Qpo)Q5)0LxoF59PVShU8(9GvBbpH)reyh(F)zecGqbrG0G4OxFy63I)gkyhA2Q4DUKp(LWyGprGpMfeM(lrlFuPSr7HRwE))(F(x)p)5pd4f5Y73e47dPLdIwzUg)8RpKUb(6dLPDX64e4ZWKxFWhUgKfM(6d)8)6V)6d4KX)ssozbxq0c0fjXpLbVWFp6cW(q0fLfDg(pM9FrXrUFaxjjGiuiUz4J)DmPsdqV(aW3po6pG)Xw4lOzV(WFcKc(ScLz6)4x(nSq2KMUh95lU4PG0nzps0)lK(uxSmX68nxFZpE1T)48l)061ZWDQjXRdcX99GvevhnBFcex4hbPlEme4d9whMLK8YR)6b5)dlUa)7Dq)G0Iw9hYqqV41R9EAL)I5Qlakfcct3i(PFiy9IjpMHvNYSNLT3bbttdIEcHtdKK6fe5vMjtWlGpdqhuVeHTHkLTrXFlYP8p2Vk9llycTSOEBefzHgghbX9y7ANGyFUkrTbKMct8wLLGGTuC8frHiPPuuP9PzZvCnch)zE7Jp0C2E5xlbfvbrM4qayek4zOxqkChQp1JcXOOY2gSAlrEyhONGPZwbqKsZ)fRaHHE0)0lmaL(bcm0IDGGOu8)7b)99XulNqntt2dKSdh5ZjnWUhZqBiF(0PADFDeefTiEX7HrWeN0aCTFPRdjCjg3jIvdmseo8dgL(LBD5RRNajjXPWpSoEvgI2TnD6e9YoxiRNbrb4SW(TE(GDyayD1PZeFyrKzz9HJmfudQGo0eofRm0VIvYcZzUc55O5tjQ9tVmlm(Ufs5VkgL66yUfPRbr6JVBXC38PPGqCsZEAdwAHVGTpjbBHZGrGhdH(6ukZ6VOOklXQ44qF8VKZobc8FX1HI8jMNxe83tjYwOZgdKUhKqXAP9XgQxNgQ38jgB)4wvL0fa5pq4I5kjBXmpu0RWcX7XW4y)dKlxwscLlNdLi)ywhitHmLKQqEm5Y8b5aF4mdE089wb2x7fGXWJ2EGXNMAPnFAvT6dbPB82bs2wvN5vTKKS9PzjvwZs3UQejUgoCX786eynzeeAabtA0)8GEKYKPQLO3wrpS36SKxueEprB3DUblrrtqiDzxCtvk(hyfLaoJ(YIlNDJZutQHjJUdRyv1gTqsQsD5OHBAkLdUZ)5zZ5shdUmr3hp8kTlhcuhLPq7fINYrYwS7Kc7nZrRsAiVVHNOzCwQhkY3JG6Y8KZNu1tHcdwHhhc)b(4FuQpL5X55tBg5t7vXCmwmQlNuoyNoMxQS8Qc04sN4Jk6Ls6F0m3fBpLR0uGJ2woyvfqBCCQ32OG14rIWzE3IBZ1LZnAZ5AT5CLICyW5kNtWIRRG53eiov8OTCa8KG6XqBOv6kbsOYWbXdySfub)mrrQ1yeLPYgMQ8Jb(4EkYu7HEjzvdJW8muMl1FsolEhkr9YOSy6NC2LJhCNCdWpJoyORBdA56GN2K6vnSst1JRRg1xmn)ae1yXph2F6sHidPAOigHZ0E7LCtOqvuUMWvhM9nmlcIWRQb3(Qg2x3iiwNLrUZspNwKAlHb9MAi14M4ODsn8ZXGLt5CkzItHd5u9oRCEz85XeAFInS(5JD)CvGId90UTbfIbfKcoqDoJGwJneFKhIZBRBZGztm2oY17DzW7HScQJ0JVNU190R26wp2DRnnYLcyXYXU4ZHB0lL4O24axxXibJ9eN42B3uBB47ip818Os93PH2FSy(8BS(aJEFGIpvH1xL4vAFoXMNH2sm0gcRh(i3dNCXIsdHEPqvU54XgRp9cUp1d3WixQJ6n63r7Pxswlj)2yo)wh9h1PM2fxXV6w83i836R6AphXtSx6a7zRU4woFnHZAnx6Sw5kbwBenElU6sj91T(yweAvfISmfIhP6RNq(uT30eUWiUuRclMQnp2v4qilHGIdlJQIWAZZ)izIy56pc7d6Jk8HpwFlhjpbw)H8jtLR8KPuF4px7kEq686wCu4lvki1YLRejRn2Bl64OhD0WLzKGpQ7SdTM1XTzTgfOyuovMX7wCJd5SDlUMGKliMxAmE1BWVS4J242rVbUCCAXRcj7wDr26D0(WIRvlBaQYC3aXJRLSb8e)1EtJdsUH7SLYHwUBbESf2GV1xClTEAotmn4)7M5f4YMX36qW3cHiewDHRYOIK1nBdQg1bvI7ILqSLQD5I5dCPUaO55CxwXGyprbqC(LM143rbevOrb72Ne)m03tU3R8(aPBcTAqL4VaqyrTd87E8FwUHvEXMlnX0lkLGOGDz7kVmrMLXeHswmDzYDDZdNn0h5LT3qXRTeIlxttxqv6cRuZ1r31m30T0ULlxODlo8WDL2INngXZQV04Q25dvrxlUL9eb2Hh8I8(SAy8(BiJ9nT7hrq9cL5EudkbjRDNEoaTcMam8yj4(e67L47g0uMcD4zorFmfczyVvaVdcpRDw1hqsULTAx(MG)7JGvBrPGhD199xZ6HzH2uJOM1aYAMh8GvkSRCPw4T99tKM(HVBCo(A6lRfkcMqm4KEoGpe1ThatLRoErwnRkNyyzl8YyhEr8nUPDFG(YTokNuQt7MLjZH5g7mch)(e1B(J472HFaeg0k3ofLTx37Z1AYh5M8kZk9oDqJDv(UBvpDcDpP4PN0rxYBq41n3PQ)mYS))HYSQAk0LeCQhxmFs)2miEt4NEpDMOUAI1v6)sLgnfTXOtudtOjGUFinIQQz8NMIw)Yc9Wc2nk5Dagz1cImojPtkSXGc4XwFNfWZc4zb8SaEnToGjQN6NgOqXax33tiJClPXInAXgFdWg1E6DtvLQJ6DB5UI9N1mzgjfLAXKh7yYOGOaeHfJ42WUQUBXDSNrQbCWzLz896A4L6CSO3w073c0Blk6OgfDgrACSy5cENDTlUFXTMpGs1XA5nhp96VU8(NHjesxvISEj8UjIWPVskmoPVwqEWLdIV8pwXrT4K4QOL3VkjadhgawE)q2MArJAzk()UVKsFvPVCx1esM16pL(z5v9Mj9uroRfxZF9knDpmsPTBvGmx2sQIR1vf8evBhRgfCClPQUPLDECKyB3Q4dz)ws1EBhQ2ag3229AoqMxCjv(hBzLtsxIWB7MgOqaCQXN0yLjmOlF9iYKUKs(JsLS(B1gYvlEz63Lcg4r5cCz4aCL9tAutkt3kaeCsiGxIom)sTTyZeW7aYaV1T8YexEFXf0L4YquX2cdrvcXMGMLK1fI7vXLrBqzU3EsDV9G7EpsY7TWyOdKMJYwLSag0Ogz13tkT(EA413teX(EIz23(qTVSj2nmC7ltCTJCFl8gLhpxh0qnNvj4CorR1OwBAnX)wOqTDuF1ku34e4CtomA5x3c1uEwc1QvTGedJ1iov0wwR4TSbR9WV02Uk0I(I2oPLAgfwONH5yxvrMyi3gOix9CKBdKK7qZsUmV)wttUfDLYt8Y08)oywF2EsUEs5jIw1ZvaolnaREw81an(AGhFnqKVNo2i2mDeFwBiTsH74(f1ZnmQV7y05ElJg89mQBBAK0UgvebPD1vIvQqSeNLVrgl(nKYITotNzNPRKxL8GnTonwkdTkQLwJJKJ2PEjmrOHIax5Ce7oNNoqKEQny4ChmOBBSnHSo4RFWg4CyGJWDq4i7GgfnilsW4gjqEZa1EarC(eMhySb2q1aXWAMPuBKQuBoWOVE)915369pY9(1DyITzCW2sIYhflk))vrlcXlM7po5n6oQ62a9XDGEB3uFDdZ1KLPPwrFyCzRxY52lPT38cQWe8puv1kTFNCZ3qBPAsYD2qzJcg3rbT9004yMw5BSXrtTUUDJ2Mv3O5kpH3MpAIBUhm3SrQBE44U5CnpgO(E9M739Bo3qHA(Ul6MBGaNvZGZNtkC(eYHZQjXz1(0swElA6yhnTThOUWnyIhpDqO5zRD)CB31D8)14hnEpXhqwG2A)p32F5dVMFcsS7bOsUGUxKb97t2G(nzEgNa(G2gEDodVyyPLETIx28RnCF4vT)DmVddmf94GQOFJIwAlzrp0Sf9Gqx0hlFrBIWO1Xy0APm6oYz0DJ0O7gRrpi0gTf27nb2tm(tc9RTp1M632G4Ct0W80NcQN(4Eb4C(KYCpTI37Z5G8PFRWNzQKIdQBq4FABC(5moNefR7nAv7g3CuBXTUUR8tDNjOATmunRt4nJIQFZIhnmLHgx5HUouNgPPAMI3AEQUzT5udIBbIg5ar6UHmIVMZg3kRUsK1ditwB9zo3(mYx2IkFM6n0s9JgJFKOtjrxB9io3EeAFSQLwBXRAdnY)CWd2h3Gx5nXIwDJgT6kvyFCkVBUbg0Qbk0sIdTExDkZU6afu6Ktfhnf9XY6islnr(9evssDBaSQPa7HLmTAu5TqQdmKQ8T0PcsTA5zTAkzNwiMbgFSRmN9XP8w8rl(OfF89l(OogetZIq6ilBlrGVVZqs7otBFCQVfl1ILAalv)bGovvYg5D7MiEBPaxlm(ihgxll6iY50kFRoVreZ9XHvoWq99KBUpU2GfV3I3BN787vq30IlJoj8fOKdPRGGfyAW0dj)52Dt3tpKsN1vWs(YLhRNUxXLziS)WYSSBrdd30azPBiu(7FdUnim41hM(xItGpdtOT8L)V]]
)
spec:RegisterPack(
    "Subtlety (wowsims.com)",
    20261219001,
    [[Hekili:TZ16UnoUv4Nf)hvlSdCIZLzMDqCaArVTlANw0S9VwH2I2wRLLm0Lmtae8ZEjfLOiPjPUyzhLPel2boKIhEipNZhV)nF68FB(tUGe48VEZ138XP3m9NV(6PZFk519W5pThSClyn6hbGDO)9P0fj(WKxp884Vf(TyVDXtwgUZg)DV6hcCXYArQNFYVemFHuXgVhUC(t)N)1F7)(x(sCH0M)0gpxxiPiW4LkRNVC45KnWdpxK2vRcJGVaJo8SlCfi1p5WZ)X)9)4WZOKp8mJis9UcxTXxffUofEL7(4Ra79JVQOutq)XKFpomW(di5hbcI9r6Tl63H46Zl(WZax3WG)a6hBHVgp5WZ)zqc4ls0JX)ZF53qcztsY(4VC1vR9s2KUaR6xj8P2izIu37U9UpFZ9FE61FA1QjOEXOWvE(O(zWYeVWG4j7JGOcVaKmBHpWf6SYpnk61d)6r5)tZUc97DqxVeaoRpKgdDcxTYz9s3ztLxG4eiWpzd)N(bVvZgTifPofzpjDVvmmjXlyDmknquIJxGtrMubpd(ci(O6flSnePSni8Bbwf)X(LjpmJk0II6SHxK5Ayyae1JTRzcI(5Ye1gqscmYzzAumSHIJTisejjL8kTlnBMIRq4OpZzF4XMZMl)kjiPkWYefcadI9Eb64La3f3L6rIyKuzB9wUflpKd0AyYKLGyCPz)ILaFFhYF647fN8bmKZSDaVGe0)7a)((qILJRMjj7aI2Hc6zKgy3I04n4pF8yLUVwCIIueNW9WayKvIhQ2V22chUeI6erQbcecf(bdsE4EB26Anikkmb(HvHltJjDBJhpsTSZ4Y6fqGhklKFRJlyhcSvvDAnYfMhzwuFOito1GiOJnHJrkd5ROLm3CMjrEwk(uSAV(1j(Hpoti)LHXj2w6BrQAq4(4hNn1oBCcWhL0K1BqsZ)vK9jYBlCcmaSWh6QsP0R)8IQOeldd9Dr)sm7iiW9vBlcYhFEobWVNGLnxNnciDpiIG1s6J1uVw1uVzJ02(rTQsPZbYFKW5Zvq28zESOxIeIZc)Wq3JKltwccLjNJLi7ywhjtUmfKkxEu5s9bzaFymdoK8Dwc2x5fGWWd2EKXNKAHnFCzT6cbjBC2bI2wwNzLTKO09jPrLwZc3UYeXUgwmX7S6eyfEeesabvAK)8OEKIKjQfV3wEpSZQ0OxLeEpsz3DMglrEtGlDrxCDvk6hiffdoh)WSRNCN1yDQHoJUfTyL1gPqcQsv5iHBkkLfQZ)LjtzshbUms1h3)kTndculLjx7fIMYr0wK7Ke7n1rRuAXoFdnrZW0eN4axhmQl1toBuzpvSV3s04qOpWf9Jc9PipgpFsZiBCNkML2IrC5eYb50r9sfLxzGgt6yFuEVuC)JI5Uy6PSfMcCW2IbRkbAddtC2g4TcnsekZhNDFMQCUtzo3QmNBKKdfox6CcMDBjm)gp(PIhSLbGhhupeAdnsxXqcLgoiAaJTGs4NrssTcJOiv6WufFmWf1tHNAp0jkTCyeQNH0Cj(tIzX6qXRxALfv)eZUy8GhfBaUPKbdTTRrlx5TEtIt5Wk1vp22kuF(0C9Ijgl25W(ZxZfziud5XimM27VMzcfYIYveUArTV(PbWy0QAqTVYH9vncIXzzG7S0XPfj3sOrVjgsfUjwkNud7CmO5umNsQ4K4qowTZkJxgBEuH2LydJF(q3pxgOyFpTBtqbFqbUG9uNZaO1ycXh4H4S26Mmy2iTTJm1ExA8EWRG6e947OBDh9QnU1dD3ADJCjbwSySl2Cyg9skoQjoW2MpsqBpXzU92o12e(oWdF1pQu3DAi9hZMo9oJpWG3hi)tLy9LjEP2NZS5PVTe9THW4HpW9WXxSOeFOtcuMBoASXQtVG5tDqnm8L6OAJ(TuE6L41sYUnMtV3s9rDQODXu8BUh9nC)T6QUYZH)e7foWE6QlUNXxJ7SwZeoRvMsG0gEJ3SBUwqFTRoMfUwvUilsb7rk)6jKnw5nnHjmIj1YWIXkZJEfo4YIlO44YiRi0280pINiwM6JW(O(OCF4t13YsWtG2FiEYuzspzk5h(ZT28hKoRUfg4)APcsSCzsrYAI92Goo4rh1CzgX4JQo7qJzDyBwRqbYhLtMz8Xz3zHpB38Rji(cI5KeIw9g8HzF0e3o4nWfJtZFviP3Ql8wVhV3p)A1shGQi3nq04ArBaRzV2BkCqY0CNTKo0YJZqJTqh8T6IBP0tZAKUb)F3mVaB6m(w5d(MpmogPUWLPers7Mnbvd6Gk(DXIl2s2UCr9bUwva00mMlROxOdVaWo)cZA8hOaIs0iVD7JcFb66i27vCFGunHwfOsSxaiKO2b(Ud7NLPzLx05sJn98sXlWBx6UIltKEzmIRK5txgFx3CqzdDJDs3RP4vwc(LRPOlOmDUvQzBP6AMR7wA3WLl0SfhE8UsBWZgI4zvxACz78HSORz3tFIa7qdEHFFw1mE)D4X(g3(JiOAHYmpQbPGKvUtV4fVegb08yjy(eY7L4hg0uQcD8zorEmfCzyUvaVdcpRCwvhqIVLTkx(gN)7cWYTXjGf2Q((BP9W0qBIruXAaPnZJEWk52vMuZ92(Xjst9W31ohFf9LvcnggHn44EoGlmUDpaMsxD0ISQxvoZWYg4LHo8c)BCt5(a9W9wsNuQvZMLj1H5oZmch((evB(d)72HDaek0kZofLUx17Z1yYh4M8sZk5oDqIDL(UBLpDcvpP4XN1rxYQr4vn3XY)m8S))PISkBkKLeCUhxmBu32miwt4NEpDMO2kI1L6)sKgjfLXOJKdtOiGUBin8QQE8N6IwFyMAybZgL8oaJSCbrANK0zf2Oxb8ORVZa4za8maEgaV6whWi5t9tbuiFGR97jKrML0yWgnyJVbyJkp9UXYs1s(UT8y((ZQNmJeIsnyYdDm5yVaVymlgXSHDLD387ypLudyGZkY4h11Wl05yqVnO3VfO3gu0bnk6eS0yyXYzSo7kxC)S71FaLYJ1YQpE6WVo)PxGrysxvGDEX8UzmMeFfuyusFnNOGlgeF(FQKJArjXurZFAzKhco0dm)P(Sn1Gg18e0)9ubL(ktFzUQj4mR0Fc9ZYQ61t6P8CwlQM)6nk6EOKsB7QarUSfxf3QQkyjQ2wwns44wCvDxd78yiX22vXhZ(T4Q9(wuTEuUTT91SNiV4IR8p2WkhNUaH32onqIayuJpPWkJzqx26HNjDXL8ZcLS6BvgYvjEr63Lag4q49Br4auL9Zkutct3YbeCwiGxSom9ALTy9eWBpYaVvT8IeN)u(f0f7YGvXMcdruc(MGILK1gI7vYLrRxzU3osDVDG7EprY7n3yOcKMHYwfSaA0OAz13ZkT(EE413ZeX(EMz23UqTV0j21pC7lvCnJCFZ9gfhpxf0qfNvX5CosP1OsBAmX)MRqnDuF5ku74e4mDomk5x3C1uCwcvQvLG4dJvioz0wwJ4TSER9WU022k08(IMoPLkgfMRNH6yxwr6yi3AOix1CKBnKKBFZsUuV)gttU5DLIt8s38)oAwFMEsMEsXjIw2ZLdolmaRAw8vdn(QHhF1qKVNp2iwpDeFrBinsHB5(f1XnmQR7y0LElJ699mQDBAKWUgLhbPC1v8vkxSeJLVwgl(nKYInotxyNPBexLCVnTofwknTkILwHJKLYPEXnrO(IaxzCeBpNN2tKEQjy4shmOABS1HS27RFWe4CCGd3Dq4e7GgenidsWWgjqCZavEarm(e6hySg2qvdXWQNPuRLQuRpWORE)D15349pW9(vDyInzCWMsIYNelk))vrlCXl67po7n6wQ6Ma9HDGEt3uFvdZvNLPUwrxyCzJxYL2lPP38cIW48pKv1sTFNDZxFBPQtYT2qzIcg2rbn900yyMwXBSXjtTU2TJ2ML3OzkpM3MpzIBUdm3SwQBU)4U5mfpgOUE9M729BottHQ)UlANPHaNLZGZxskC(mYHZYjXz5(0cwEdA6qhnTPhOo3nyIfpTxO5zJD)sB3vD8)v4h1EpX7rwG2y)V02FXdVMDcs07bOuUGUtKb97t2G(nzEgNb(G2eEDjdVOyPfET8x28B1CF4LT)DuVdnmf9WGQOFJIwAkzr33SfDVqx0NkFrRJWOvXy0kPm6wYz0TJ0OBhRr3l0gTb27nb2Jp(ta9RPp1MQ32a)CtuW80NdQN(0Eb4m(KICpTK37ZLG8PFRWNPQKKdQRx4FAtC(LmohhfR6nAv5gxFuB(TUUT8tDRjOALmunTt4nJIQFZIh1mLHAx5HQouRAPPAQI3yEQUET5CdIBaIg4arQUHm8VMZA3kR2sK19itwB8zU0(mIx2IsFMQn0s(JgJDKOZjrxB8iU0EekFSQfwB(RAdjY)sWd2N2Gxz1XIwTJgTAlvyFAkVDMgg0Qgk0sGdTExDkZ2QafK6Ktehjf1XYQislfr(DevsqDRbSQUa7(LmTQv5nqQ9mKQ4T0PesTC5znAkzNxiMEgFSTmN9PP8g8rd(ObF89l(OkgetXIqAjlBlqGVVZqsBptBFAQVbl1GLQblv9bGowwYA5D76iEBHaxdm(ahgxjl6WZ50sFRoVreZ9PHv2Zq9DKBUpT2GbV3G3BM787vq3K8lJoo8fiLdPlHG5yAWKJj)5MDt3toMsNvvWc(YLfRNSxXfzWT)WISSBEdd10aPjBWu(7FhU1Z37WZJ)RHrWxGrKw(8)3d]]
)

-- (1.0.0 settings) each priority's stable id: the store keeps its setting values under it, so a renamed pack keeps
-- them. Hand-written, never changed.
spec:RegisterPackIDs({
    ["Combat (wowsims.com)"] = "rogue-combat-wowsims",
    ["Assassination (wowsims.com)"] = "rogue-assassination-wowsims",
    ["Subtlety (wowsims.com)"] = "rogue-subtlety-wowsims",
})

-- (1.2.0 presets, L2336) Slice and Dice waits for 100 energy: the long-fight value, read on the Subtlety loop worlds with
-- no new loop and no flicker over the floor (lane report presets-b).
spec:RegisterPreset("Long boss fights", {
    packSettings = { ["rogue-subtlety-wowsims"] = { snd_minimum_energy = 100 } },
    desc = L["{spell:5171} waits for full energy. For long boss fights; costs on short ones."],
}, "subtlety")
