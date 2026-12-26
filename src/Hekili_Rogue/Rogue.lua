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
        gcdTime = 1.5, -- spell haste does not shorten it (the "ability" flag, Attributes[0] 0x10; Hunter.lua's strikes)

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
    20261225000,
    [[Hekili:TZ1AVnoUv7Fl(lQwyh44CB2odghGE5TT7I2PVOz7xTIIfDSQLLmKKZmbqi)2lPOefjfpuxSSJYuIf7ahsXdpKNZ5Hx0rplVC5VT8Ep3u0YVE18R(4LxD1TZNpF59PVShT8(9UR26(e(hHU7W)7FkA3JUPV(W0Vf9Te)DjZwfTZM8uVee56rK0Jh8ds)LWLpQuOj7rRwE))6F(x)3)FFEvUSwE)gFppeTbOKva9XNF9H0nOxFOOSlwhfJEgf)6dEO1UhcWp(F4))V)6d4IF9bMao4FbPdtUio6PdOl82NCH7(GKlkAZm8Fm7)KefA)bS0JDdtcWASh(3rKEZp51hC98Ic)D4FSf9sYSxF4p7M6(zfAX0)XV8ByHSjnDFYNV4IN8t3C4rIIFH0JAJLjw1w)PRDV5tZ)41x)Zxodp)fhT2pap)6Uk1pkmz2(yeD6zXJbUEiN1bhIJF51FTw9)0IlW)EhYZp1Lu1hoKGCIwV25PvElUuDdssrUbPBeF0p4VEXKhpSE9SIQNDyVvckn1p8PeCzUXPo(HofvYe8c0ZUj16xIW2qLY2WOVfAv8h7xL(LfmHw0uNnIImxdJcr4zSDTtqShxLO24MMIIDwDiob1sXX3efIKwsEN2NHnxZbeo(XC2hv3C2E5xjbfDbrM4qauyI)Zih)u0UK(0pkeJIoBR)QTe5HDGEcLoBLBcP18pXk3Gah6F6e4NK(bcuZIDU(HP4)3b999rulNqptl2XnEhoKNtAU7E8qYgYJpDkO7RLGOOnXjApkefBL6J7952wKWLi8KiwnWqq4Wpuy6xU1MVVI9X6qQStW6OvhsOtIeb(0lZcIUBbTvZkAcgAijLxup5ghhHffxJNoDcSAMju1ZUH(4QWHaoEU7W41qQV1epuEqEr)HdYfgrubv3BykwzkgbLTm3ZitH8SaE06tgL1tMmST0pIGgqeZ1DlU0oBAQBaUOzpTblTGxWM6y)TOzOq3hdqEqkLE9xuufTyvuuGh(xYvhJC9EX2IcIkwNti67PezlmzJXK37gtHTPZXA6xRg63SjAh)4rvP0fwVOMWfRvs2Ivwx0RWcX5XGOiVAYLRkjHYvtDjYV8xnzkuPKufQJjxMpihogNzWHwVZk39vEb4Ldc3wZ4tlTWMpTSx9qUPBC25gVTSpZkhjXh2NEiU0Aw42vwiX1WIlENxNCxtwmIgqWKg9pRnJuumvTe92YNHDwFi(ffH3taNUZ0yjYhccLl7IRRtX)aROeC(KVSy(SBSMQtn0z0TynRS3OnssvQAhnCdOvw4j)NNDjx5yWLjqp8WR02CiqDuMcJxeE3lXBXUtkS3mhTsPL48n8EwJoK6Ke65qqDzEYztkNPsc8xHxhc)aE4FuOpf1X55thgzt7vZS02mQlNunyNoMxQS8kd04kN4Jk7Lk5AyMESGC4L3ijW2hntH2sNcjCBXI8LlqffL6Sn0FnEfCCL3T42mOAUbSMRbR5kf1Wwgu5EPwCD5YJB8fpnu4wUfgjGHJHXqR0vcuAPHdHxODRBjS9efLwHTwukB59Ih21dptroDfYj(q5YVmpdL1s9NKRI3HsuV0klM(jxDX6O3jpa8oq3eHTDdA5A)N2K6uUCCt9JTnG6lwMNFc1yXV3)pnxiYqQhYJr4mT3oNBJyQIYbcxz4xOGdHOe8blXJVcLecAZ4Sm2Dw652jvBj0O3udjGBIf4Mb53BgRMI9IZeNchYPWoRCEz81XeAFInm(5JD)CvGIGUJ984kMGcXGcsdhOjNrWOXeIpYdX5T1TzXSjAhhzWExA8EiNG6i947PBDp9QnU1JD3ADRCPawSyTl(A4w9sjoQjoW2wmsq7mXjE82n12e(oYdF1VQu)DAOZhlU8YBm(aJEFG8hvH1xL4vAFoXMNH2sm0gcJh(i3dNKBxPbiNuKk3C8AJvV9cUh1bpWi5vt1f9Bb(wFjNLK)AmV8wl4xrmW4IR5xDl(ze(B4UUYZrmthKs0b2PlULZxt4DuNj9oQ5AbwBenElUAUK(Ax9Awegv5ISOeIhP606iBkyY(WfgXvAzyXuW6yP(Iqvcbf1BJQMWgZx(rYgXYGF1)1MJY9HpwFlljpb28H8BMkt5BMs9l)5ABXeqGx3IcdEPubPwUmLizTXEBqhh9OJAYNuc(i07o0ywh3M1kuG8v5uzgVBXnwK3TBEMAssSoN0i8P3qFzXhnXTJEdCX60IPqklB4ix9EY(G8mBMTavrTBq411I34(eF6cc4GKPjx3uU0YDlUMKoj1s4nqpnRj6w8)DZ(cSz74BDG73cqjjy1fT6avKSPztq1OoOs8wSeITuDlxmFG5qbqxMXLKN(roIcG48lTRXFGcikrJ83Tpo6zKNJ8Sxr(abTHwauj(eaclQDUF3H)XY0CYl2EPjMErP4h6V7WUIKjsVmMi0Y8TltY1nhC1iVeNd7108klH4X1aMcklx4KA2wqPNVUSBVLhxODhoS(TsBWZgJ4zvjBVQB(qv01IBzFAf7WlEr(e5Ay9(BiR9nT7VIGQdkZ9XGOeKSYD6z)KvOyxnFKjCpc97m5hg0uMcv)Dor)iueQWKvaVdcpRCwHdijzzl4X3e8FF0D12Ku3hTHE(RzZWSqBQre4mGSHzTp0NC7kxP5EB)4ePbV8DJ7XhyUSsOjOyIbNmZ56Hs62houPRo(qwnRkNyyzd8YyhEr8Bde8EG(YTwk3uQv72LjZH5gZoch)(evx(J43Td)cimOvUBk6WEOprAJjFKBYlnR0C6Gg7Q87vw92jG(uSNEsxDjRbHxnCNQ(Xi7()NkQQCOqpsWPEDXSj97YG4nH)87P3jQnqSUs)xQ0OLagJornmbqaD)qAevv94pnfT(LfWWcMlk5Dagz5bI0UjPtkSXGc4XoFNbWZa4za8maEnDoGjQ36hauOyGR97jKrUJ0yWgnyJVbyJGV9UPQk1s9TTCx(9ZQNeOKIsnyYJDm5e)q)ec7pXDHDLt3I3ypJud4GZkQ4h1ZWln5yqVnO3VfO3gu0rnk6mI04is0f8o7GhUFXT6FbLQJ1YAoE61FD59pJIj8ERe1itO(0ecdklPW4I(AohnxSi(Y)yjnbJlIRJwE)QyFmCOV7Y7hYXulgultX)39fSQSk9LlvtivwP)ugaMx1BM3zfPnyCp)1RaMEy8cC36az6eM0fxd1f8CfCh7gf0mmPRUPLtEC8iC3646eqmPBVTdDRpJEH7Ep7ltnXKo)JTSZjLlX5WDtduiao14NbSYesmMVFejZysl)9sTS6zbd5QeVmditbdCOuUUmCaUZ(eGAsziybGGtchit0HlNdoIRNdw8SE8Y7ZtI2CZkKzU45Z7hzSe(bNocsEazi5kfROqUXarfLXFGgwuLqCiaC0VUqSYks6TbLzL7j1k3dUv(ijx5CJbesnhL6kzb0OrnY6YNuAx(0W7YNiIx(eZ8Y9H6LzBGCy4EzM4Ah5lN7n22fZR4glbNZjGwJkTP1eZCUc12L5vRqDJZMZ05WaY)X5QP8gcQuRkbjggdiov0JwR4hTbB8WFe6Uk085c5DLaAYym(SWmdZXUSJ0XeVnqfVWCXBdKX7qZgVmV)wthV5tLYBtRr3kZKNE6GoFwvE)O629ET9SBMIR8pVsEt1LZC5l5jTTfyoywdjmRHfM1qdZNoUKwpzsFwhiTsH74T91ZR7RV3335(c)g8B8RBx5N0D(LhbbDvzsDQqSeNLVr(M(nKWPnotNBNP2EW(oVzzalLMrf1sd4izbUHwHTxou0VlNJy3zS2bIYAnbdN7GbOlwrhYkOdBFpvMjWPEGJqgKCKtqJIbKbjyCJe02l1I3Nq)cJnWLTAO1x98CBJeDBZbg917VVo)gV)rU3V8nOw6T3M1bBlfyFuCG9)tfTieVOF(4KpO7OQBc0h3b6TnPeGwMRjlttJI(Wx2gVKZTxsBF7muHj4FOQRvA)o5MVH2s1KK7SHYefmUJcKFXAqrbC8kSCEWC0eJSD3iDB1dAU2tyD7JM2T7bVBRL4ThoM3od4t5QVjNE)Yo9mnnQ5mp1otd9BRM)TpNeW9jKbUvtb3Q9PLS8g00XoAABFH6c5fgpE6Gqs3g7(z2UFn0R)Vc)OXS8Fa5WBJ9)CB)1LRZSSRujtE3lQ8(9jxE)MSpJtaBEBcVoNHxvFBbuVwXu4)A530pxKNQ7VJ5DOHNVhhe99Bu0sBP67HMRVheY((yz7BD09neFFds43DKXV7gLF3no)Eqi9BdS3BcSNy8Ne6NCQDaDEJQVyeX9MaWB4NcId)4((958jLzoCfFfvNdQd)TcFMPskErDdc7HBIZpNX5KOy50YOmQTYnU5O28SUURSlENPxCq(fNnj8MrW4VzXJA2YqJN8aAc1QrsgNP4TMLXBwBo1G4gGOroqeugYi(nY24vz1vAiFa5HCJpZ52Nb6d(S6cTu)rJXVs0PKMYnEeNBpciY4O0AlMQn0i)ZblMFClEL1ehO1nsqRRez(XP82zA4)Sgianjgq7D1Bz2gcuqPtovC0sGJLHObnGi)EIkjPUnaw1uG9WsfAnQ8gi1bgsf6ZFV84zTAlzNwiMbgFSR8E(XP8g8rd(ObF89l(ieXQbCiKoYr6s0V87mK0UZt6hN6BWsnyPAWsHFbOtvvSwwtVjAtxkW1aJpUHXVbKfDezmCLFRoVr0Q(XHvoWq99Kz1pUXGbV3G3B2787vq308KrNe(6QKbWlHGfiAV06u3D7Y0906eYnudly7yESE6DfxuHW9dlZrY5dm8qZ9q6gcHn)3qB9d8F9HP)LOy0ZOy6iF5)9]]
)
spec:RegisterPack(
    "Assassination (wowsims.com)",
    20261225000,
    [[Hekili:TZ1AVnoUv7Fl(lQwyh44CBModghGTOTVDx0UTOzF)QvySOJvTSKHOuMjac53EjfLOiPjPUyzhLPel2boKIhEipNZdV)S8YL)(Y79bPWL)2vZV6JxE1v3oF(8L3N(YE4Y73dwTf8e(hrGD4)9NriacfebsdIJE9HPFl(BOGDOzRI35s(4xcJb(eb(ywqy6VeT8rLYgThUA59)7)5)3))F5laErU8(nb((qA5GOvMRXV86dPBGV(qzAxSoob(mm51h8HRbzHPV(Wp)V(7V(aoz8VKKtwWfeTaDrs8tzWl83JUaSpeDrzrNH)Jz)huCK7hWvscicfIBg(4FhtQ0a0Rpa89JJ(d4FSf(cA2Rp8NbPGVOqzM(p(LFhlKnPP7rF5IlEkiDt2Je9)cPp1fltSoV(ZxdU5ZZ)41x)PlNH7utIxheI77bRiQoA2(eiUWpcsx8yiWh6Tomlj5Lx)1dY)NwCb(37G(bPfT6pKHGEXRx790k)fxQUaOuiimDJ4N(HG1lM8y261ZkZEw2Ehemnni6jeonqsQxqKxzMmbVa(maDq9se2gQu2gf)TiNY)y)Q0VUGj0YI6TruKfAyCee3JTRDcI95Qe1gqAkmXBvwcc2sXXxefIKMsrL2NMnxX1iC8N5Tp(qZz7LFTeuufezIdbGrOGNHEbPWDO(upkeJIkBBWQTe5HDGEcMoBfarkn)xSceg6r)tVWau6hiWql2bcIsX)Vh877JPwoHAMMShizhoYNtAGDpMH2q(8Pt16(6iikAr8I3dJGjoPb4AFURdjCjg3jIvdmseo8dgL(1BD5RRNajjXPWpSoEvgI2TnD6e9YoxiRNbrb4SW(TE(GDyayD1PZeFyrKzz9HJmfudQGo0eofRm0VIvYcZzUc55O5tjQ9tVmlm(Ufs5VkgL66yUfPRbr6JVBXLU5ttbH4KM90gS0cFbBFsc2cNbJapgc91PuM1FrrvwIvXXH(4FjNDce4)IRdf5tmpVi43tjYwOZgdKUhKqXAP9XgQxNgQ38jgB)4wvL0fa5pq4I5kjBXmpu0RWcX7XW4y)dKlxwscLlNdLi)ywhitHmLKQqEm5Y8b5aF4mdE089wb2x7fGXWJ2EGXNMAPnFAvT6dbPB82bs2wvN5vTKKS9PzjvwZs3UQejUgoCX786eynzeeAabtA0)8GEKYKPQLO3wrpS36SKxueEprB3DUblrrtqiDzxCtvk(hyfLaoJ(6I5ZUXzQj1WKr3HvSQAJwijvPUC0WnnLYb35)8Sl5shdUmr3hp8kTlhcuhLPq7fINYrYwS7Kc7nZrRsAiVVHNOzCwQhkY3JG6Y8KZNu1tHcdwHhhc)b(4FuQpL5X55tBg5t7vXCmwmQlNuoyNoMxQS8Qc04sN4Jk6Ls6F0m3fBpLR0uGJ2woyvfqBCCQ32OG14rIWzE3IBZ1LZnAZ5AT5CLICyW5kNtWIRRG53eiov8OTCa8KG6XqBOv6kbsOYWbXdySfub)mrrQ1yeLPYgMQ8Jb(4EkYu7HEjzvdJW8muMl1FsolEhkr9YOSy6NC2LJhCNCdWpJoyORBdA56GN2K6vnSst1JRRg1xmn)ae1yXph2ppxiYqQgkIr4mT3oNBcfQIY1eU6WSVHzrqeEvn42x1W(6gbX6SmYDw650IuBjmO3udPg3ehTtQHFogSCkNtjtCkCiNQ3zLZlJppMq7tSH1pFS7NRcuCON2TnOqmOGuWbQZze0ASH4J8qCEBDBgmBIX2rUEVldEpKvqDKE890TUNE1w36XUBTPrUualwo2fFoCJEPeh1gh46kgjySN4e3E7MABdFh5HVMhvQ)on0(JfxE5nwFGrVpqXNQW6Rs8kTpNyZZqBjgAdH1dFK7HtUyrPHqVuOk3C8yJ1NEb3N6HByKl1r9g97O90ljRLKFBmV8wh9h1PM2fxXV6w83i836R6AphXtSx6a7zRU4woFnHZAnx6Sw5kbwBenElUAUK(6wFmlcTQcrwMcXJu91tiFQ2BAcxyexQvHft1Mh7kCiKLqqXHLrvryT5l)izIy56pc7d6Jk8HpwFlhjpbw)H8jtLR8KPuF4px7kEq686wCu4lvki1YLRejRn2Bl64OhD0WLzKGpQ7SdTM1XTzTgfOyuovMX7wCJd5SDlUMGKliMxAmE1BWVU4J242rVbUCCAXRcj7wDr26D0(WIRvlBaQYC3aXJRLSb8e)1EtJdsUH7SLYHwUBbESf2GV1xClTEAotmn4)7M5f4YMX36qW3cHiewDHRYOIK1nBdQg1bvI7ILqSLQD5I5dmxxa0L5CxwXGyprbqC(LM14pqbevOrb72Ne)m03tU3R8(aPBcTAqL4VaqyrTd8Dp(pl3WkVyZLMy6fLsquWUSDLxMiZYyIqjlMUm5UU5HZg6J8Y2BO41wcXLRPPlOkDHvQ56O7AMB6wA3YLl0UfhE4UsBXZgJ4z1xACv78HQORf3YEIa7WdErEFwnmE)nKX(M29JiOEHYCpQbLGK1UtphGwbtagESeCFc99s8ddAktHo8mNOpMcHmS3kG3bHN1oR6dij3YwTlFtW)9rWQTOuWJU6((Rz9WSqBQruZAaznZdEWkf2vUul82(Xjst)W3nohFn9L1cfbtigCsphWhI62dGPYvhViRMvLtmSSfEzSdVi(g30UpqF9whLtk1PDZYK5WCJDgHJFFI6n)r8D7WpacdALBNIY2R795An5JCtELzLENoOXUkF3TQNoHUNu80t6Ol5ni86M7u1Fgz2))uzwvnf6sco1JlMpPFBgeVj8tVNotuxnX6k9FPsJMI2y0jQHj0eq3pKgrv1m(ttrRFDHEyb7gL8oaJSAbrgNK0jf2yqb8yRVZc4zb8SaEwaVMwhWe1t9tduOyGR77jKrUL0yXgTyJVbyJAp9UPQs1r9UTCxX(ZAMmJKIsTyYJDmzuquaIWIrCByxv3T4o2Zi1ao4SYm(rDn8sDow0Bl69Bb6TffDuJIoJinowSCbVZU2f3V4wZhqP6yT8MJNE9xxE)ZWecPRkrwVeE3er40xjfgN0VvqEWLdIV8pvXrT4K4QOL3VkjadhgawE)q2MArJAzk()UVKsFvPVCx1esM16pL(z5v9Mj9uroRfxZ)2vA6EyKsB3QazUSLufxRRk4jQ2ownk44wsvDtl784iX2UvXhY(TKQ92ouTbmUTT71CGmV4sQ8p2YkNKUeH32nnqHa4uJpPXktyqx(6rKjDjL8pkvY6VvBixT4LPFxkyGhLlWLHdWv2N1OMuMUvai4KqaVeD4Y5ABXMjG3bKbERB5LjU8(IlOlXLHOITfgIQeInbnljRle3RIlJ2GYCV9K6E7b39EKK3BHXqhinhLTkzbmOrnYQVNuA990WRVNiI99eZSV9HAFztSBy42xM4Ah5(w4nkpEUoOHAoRsW5CIwRrT20AI)TqHA7O(QvOUXjW5MCy0YVUfQP8SeQvRAbjggRrCQOTSwXBzdw7HFPTDvOf9fTDsl1mkSqpdZXUQImXqUnqrU65i3gij3HMLCzE)TMMCl6kLN4LP5)DWS(S9KC9KYteTQNRaCwAaw9S4RbA81ap(AGiFpDSrSz6i(S2qALc3X9lQNByuF3XOZ9wgn47zu320iPDnQics7QReRuHyjolFJmw8BiLfBDMoZotxjVk5bBADASugAvulTghjhTt9syIqdfbUY5i2DopDGi9uBWW5oyq32yBczDWx)GnW5WahH7GWr2bnkAqwKGXnsG8MbQ9aI48jmpWydSHQbIH1mtP2ivP2CGrF9(7RZV17FK79R7WeBZ4GTLeLpkwu()PIweIxm3FCYB0Du1Tb6J7a92UP(6gMRjlttTI(W4YwVKZTxsBV5fuHj4FOQQvA)o5MVH2s1KK7SHYgfmUJcA7PPXXmTY3yJJMADD7gTnRUrZvEcVnF0e3CpyUzJu38WXDZ5AEmq996n3V73CUHc18Dx0n3aboRMbNpNu48jKdNvtIZQ9PLS8w00XoAABpqDHBWepE6GqZZw7(52UR74)RXpA8EIpGSaT1(FUT)YhEn)eKy3dqLCbDVid63NSb9BY8mob8bTn86CgEXWsl9AfVS5xB4(WRA)7yEhgyk6Xbvr)gfT0wYIEOzl6bHUOpw(I2eHrRJXO1sz0DKZO7gPr3nwJEqOnAlS3BcSNy8Ne6xBFQn1VTbX5MOH5Ppfup9X9cW58jL5EAfV3NZb5t)wHpZujfhu3GW)0248ZzCojkw3B0Q2nU5O2IBDDx5N6otq1AzOAwNWBgfv)MfpAykdnUYdDDOonst1mfV18uDZAZPge3cenYbI0DdzeFnNnUvwDLiRhqMS26ZCU9zKVSfv(m1BOL6hng)irNsIU26rCU9i0(yvlT2Ix1gAK)5GhSpUbVYBIfT6gnA1vQW(4uE3CdmOvduOLehA9U6uMD1bkO0jNkoAk6JL1rKwAI87jQKK62ayvtb2dlzA1OYBHuhyiv5BPtfKA1YZA1uYoTqmdm(yxzo7Jt5T4Jw8rl(47x8rDmiMMfH0rw2wIaFFNHK2DM2(4uFlwQfl1awQ(daDQQKnY72nr82sbUwy8romUww0rKZPv(wDEJiM7JdRCGH67j3CFCTblEVfV3o353RGUPfxgDs4lqjhsxbblW0GPhs(ZT7MUNEiLoRRGL8LlpwpDVIlZqy)HLzz3IggUPbYs3qO83)gCBqyWRpm9VgNaFgMqB5l)Vp]]
)
spec:RegisterPack(
    "Subtlety (wowsims.com)",
    20261225000,
    [[Hekili:TZ16UnoUv4Nf)hvlSdCStINPZGXbOf92UODBrZ2)AfAl6yvllzOlzMai4N9skkrrstsDXYoktjwSdCifp8qEoNpE)B5SL)2YhDbjWL)6TtV9JZU925tNoD5JjVEaU8XdG17apJ(rayp6FFmDvIpm51Jpn(BHFl2BF8K1H7TXF3R(HaxSSwL65N8ZblxjvSXhGRx(4)(F(x)p)5VexiTLpU1Z1fskcmETY65lhFkzl84tfPDZMWi4lWOJp5c3as9to(0F4F93p(ek5JpXiIuVBWvB8nrHpNcVX9q8nGd(X3uuQjO)yY)nomW(di5hbcI9r6Tl63H46Zl(4tax3WGFh6h7GVgp54t)jqc4ls0JX)JF(3qczBsYH4VCZnp7LSnDfw1Vr4tTrYePUB(8DG7)80pE3DFA2euVyu4gpFu)myDIxyq8KdrquHxbswSYh4cD24Ngf96XF5K8)Pf3G(9EORxcaN1hsJHoHB2488A3fZKxG4eiWpzl)N(bVnlgTkDZMjfzpj9GvmmjXl45yuAGOehVaNImPcEb8fq8j1lwyBjszxq43cSk(JdRt(6cQqlkQZwErMRHHbqup2(Mji6NltuBbjjWiN1PrXWgko2IirKKuYR0U0SzkUcHJ(mNdHNAoBU8RKGKQaltuiami27fOJxcCFCxQhjIrsLTZB9oS8qoqpdtMSgeJln7xSg477q(thFV4KpGHCwSh4fKG(Fh43pesSCC1mjzhq0EuqpJ0a7xLgVf)5JhR091ItuKI4eEagaJSs8q1(uBlC4siQtePgiqiu4hmi5RZTzRRNbrrHjWpSjCDAmPBB84rQLDgxwVac8qzH8BDCb7rGTQQtRrUW8iZI6dfzYPgebDQjCmsziFfTK5MZmjYZsXNIv7NFDIF4dleYFDyCITL(wKQgeUp(HfZSZgNa8rjn55TiP5)kY(e5Tdobgaw5dDvPu61FErvuI1HH(UOFjMDee4(QTfb5JppNa43tWYMRZgbKEaerWAj9XAQxRAQ3SrAB)OwvP05a5pr485kiB(mpv0RrcXzLFyO7jYLjlbHYKZPsKDmRtKjxMcsLlpQCP(GmGpmMbhs(oRbhQ8cqy4b7oX4tsTWMpUSwDHGKTo7br7kRZSYwsu6HK0OsRzHBxzIyxdlM4DwDcSbpccjGGknYFEspsrYe1I3BlVh2ztA0RscVhPS7otJLiVjWLUOlUUkf9dKIIbNJ)6IPtU3ASo1qNr3IwSYAJuibvPQCKWnfLYc15)YKzmPJaxgP6J7FL2MbbQLYKR9crt5iAhYDsI9M6OvkTyNVHMOzyAItCGRdg1L6jNnQSNk23BnACi0h4I(rH(uKhJNpPzKnUtfZsBXiUCc5GC6OEPIYRmqJjDSpkVxkU)rXCxm9u2ctboyxXGvLaTHHjo7c82GgjcL5dlMNPkN7vMZDkZ5wj5qHZLoNGf3vcZV1JFQ4b7ya4Xb1dH2qJ0vmKqPHdIgWyhOe(zKKuRWiksLomvXhdCr9u4P2dDIslhgH6zinxI)KywSou86Lwzr1pXSlgp4bXgGBkzWqB7A0YnEpVnXPCyL6QhBBfQpFAUEXeJf7Cy)8uUidHAipgHX0oFkZekKfLRiC1IAF9tdGXOv1GAFLd7RAeeJZYa3zPJtlsULqJEtmKkCtSuoPg25yqZPyoLuXjXHCSANvgVm28OcTlXgg)8HUFUmqX(EA3MGc(GcCb7PoNbqRXeIpWdXzT1nzWSrABhzQ9U049Gxb1z6X3r36o6vBCRh6U16g5scSyXyxS5Wm6LuCutCGTnFKG2EIlC7TDQTj8DGh(QFuPU70q6pwmB29gFGbVpq(NkX6lt8sTpxyZtFBj6BdHXdFG7HJVyrj(qNeOm3C0yJvNEbZN6GAy4l1r1g9BP80lXRLKDBmNn3s9rDQODXu8BNJ(gU)wDvx55WFI9chypD1fZz814oR1mHZALPeiTH34T42Pc6RD1XSW1QYfzrkyps5xpHSXkVPjmHrmPwgwmwzE0RWbxwCbfNwgzfH2MN9r8eXYuFe2N0hL7dFU(wwcEc0(dXtMkt6jtj)WFUZM)G0z1TWa)xlvqILltkswtS3g0Xbp6OMlZigFu1zhAmRdBZAfkq(OCYmJpS4El8z7MFnbXxqmNKq0Q3GFDXhnXTdEdCX408xfs6T6cV17Xh8ZVwT0bOkYDlenUw0wWZSx7nfoizAUZwshA5HfOXwOd(wDXTu6Pzns3G)VBMxGnDgFB8bFZhghJux46uIiPDZMGQbDqf)UyXfBjBxUO(atvfanlJ5Yk6f6WlaSZVWSg)bkGOenYB)HOWxGUoI9Ef3hivtOvbQe7facjQ9GV7W(zzAw5fDU0ytpVu8c82NUV4YePxgJ4kz(0LX31nhu2q3yN0dAkELLGF5Ak6cktNBLA2wQUM56UL2nC5cnBXHNUR0g8SHiEw1Lgx2oFil6AXC6teypAWl87ZQMX7Vhp2342FebvluM5rnifKSYD6fV41WiGMhlbZNqEVe)WGMsvOtpZjYJPGldZTc4Dq4zLZQ6as8TSv5Y348FxbwVlobSYw13FhThMgAtmIkwdiTzEYdwj3UYKAU32porAQh(U254ROVSsOXWiSbh3ZbCHXT7bWu6QJwKv9QYfgw2aVm0Hx4FJBk3hOVo3s6KsTA2SmPom3BMr4W3NOAZF4F3oSdGqHwz2PO0dQEFUgt(a3KxAwj3PdsSR03DR8PtO6jfp(Io6swncVQ5ow(NHN9)pvKvztHSKGl94IzJ62MbXAc)07PZe1wrSUu)xI0iPOmgDKCycfb0DdPHxv1J)ux06xxOgwWSrjVdWilxqK2jjDrHn6vap667maEgapdGNbWRU1bms(u)uafYh4A)EczKzjngSrd24Ba2OYtVBSSuTKVBlpKV)S6jZiHOudM8qhto2lWlgZIrmByxz3n)o2tj1ag4SIm(rDn8cDog0Bd69Bb6TbfDqJIoblngwSCbRZUYf3VyU(dOuESww9Xth)LLp(cmct6QcSZlM3nJXK4RGcJs6xZjk4IbXx(hl5Owusmv0Yhxh5HGd9alFSpBtnOrTmb9FpwqPVY0xMRAcoZk9Nq)SSQE9KEkpN1IQ5F9wfDpusPTDvGix2IRI7uvfSevBlRgjCClUQUVHDEmKyB7Q4tz)wC1oVfvRhLBBBFn7jYlU4k)JnSYXPlq4TTtdKiag14tkSYyg0LTE4zsxCj)9cLS6BvgYvjEr63Lag4q49Br4auL9zfQjHPB5acUieWlwhMnvzlwpb82JmWBvlViXLpMFbDXUmyvSPWqeLGVjOyjzTH4ELCz06vM7TJu3Bh4U3ZK8EZngQaPzOSvblGgnQww99IsRVxgE99crSVxyM9Tlu7lDID9d3(sfxZi33CVrXXZvbnuXzvCoNJuAnQ0Mgt8V5kuth1xUc1oobotNdJs(1nxnfNLqLAvji(WyfItgTL1iElR3ApSlTTTcnVVOPtAPIrH56zOo2LvKogYTgkYvnh5wdj523SKl17VX0KBExP4eV0n)VtM1NPNKPNuCIOL9C5GZcdWQMfF1qJVA4Xxne57LJnI1thXx1gsJu4wUFrDCdJ66ogDT3YOEFpJA3MgjSRr5rqkxDfFLYflXy5RLXIFdPSyJZ0v2z6wXvj3BtRtHLstRIyPv4izPCQxCteQViWvghX2Z5P9ePNAcgU2bdQ2gBDiR9(6hmboNg4WDheoZoObrdYGemSrce3mqLhqeJpH(bgRHnu1qmS6zk1APk16dm6Q3FxD(nE)dCVFvhMytghSPKO8zXIY)Fv0cx8I((JlEJULQUjqFyhO30n1x1WC1zzQRv0fgx24LCT9sA6nVGimo)dzvTu73f3813wQ6KCRnuMOGHDuqtpnngMPv8gBC2uRRD7OTz5nAMYJ5T5ZM4M7aZnRL6M7pUBotXJbQRxV5UD)MZ0uO6V7I2zAiWz5m481KcNVGC4SCsCwUpTGL3GMo0rtB6bQZDdMyXt7fAE2y3V22Dvh)Ff(rT3t8EKfOn2)RT9x8WRzNGe9EakLlO7ezq)(KnOFtMNXfGpOnHxxZWlkwAHxl)Ln)on3hEz7Fh17qdtrpmOk63OOLMsw09nBr3l0f95Yx06imAvmgTskJULCgD7in62XA09cTrBG9EtG94J)eq)A6tTP6TnWp3efmp9LG6PpVxaoJpPi3tl59(CniF63k8zQkj5G66f(N2eNFnJZXrXQEJwvUX1h1MFRRBl)u3AcQwjdvt7eEZOO63S4rntzO2vEOQd1QwAQMQ4nMNQRxBU0G4gGOboqKQBid)R5S2TYQTezDpYK1gFMRTpJ4LTO0NPAdTK)OXyhj6ss01gpIRThHYhRAH1M)Q2qI8Vg8G95n4vwDSOv7OrR2sf2NNYBNPHbTQHcTe4qR3vNYSTkqbPo5eXrsrDSSkI0srKFhrLeu3AaRQlWUFjtRAvEdKApdPkElDkHulxEwJMs2LfIPNXhBlZzFEkVbF0GpAWhF)IpQIbXuSiKwYY2ce477mK02Z02NN6BWsnyPAWsvFaOJLLSwE3UoI3wiW1aJpWHXvYIo8CoT03QZBeXCFEyL9muFh5M7ZRnyW7n49M5o)Ef0nj)YOJdFbs5q6siyoMgm5uYFUz309KtP0zvfSGVCzX6j7vCrgC7pSil7M3WqnnqAYwmL)(3G7889o(04)sye8fyePLV8)b]]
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
