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
            end
        end,

        handler = function()
            gain((knownRank(SHANK) >= 2 and 25 or 15) + 3 * talent.flash_of_steel.rank, "energy")
            if talent.venom.enabled then
                applyBuff("venom")
            end
            if talent.boot_knife.rank >= 5 then
                gain(2, "combo_points")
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
    desc = L["Opens the fight with {spell:8676} when you start in {spell:1784}. While on, {spell:1856} is not used for damage."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "ambush",
    advanced = true,
}, "combat", "assassination", "subtlety")
spec:RegisterSetting("use_vanish_for_damage", true, {
    type = "toggle",
    name = L["Use {spell:1856} for Damage"],
    desc = L["Recommends {spell:1856} during the fight for its damage, then {spell:8676} from the {spell:1784} it gives with {spell:14079}; without it, {spell:703} only if its effect is not already on the target. Off: neither."],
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
    20261207000,
    [[Hekili:TZv6UToUv4Nf)hvlmx4eNL7gIdq37mO92IMP)1k0w02QwwYqso3jag5zVKIAHKMhQfl7iFlNbZahUC4HNvUPVPJN(RtFYfLGN(TBU(Mpo(MR)01xF90NsEDlE6tBrZxJws(raAd5))hd3mdL82Zd)E43J92epAE4gBARE1pe5sP0SDE(j)CW0zkjA8w88Pp9V)N)1)ZF(RZtP10Nw556IzDahphym(6BpNSc)2ZzLD1IWi8l4O3E2fVaTZN08F))6V)2ZKIF75ccSZ7k6agFvu4YD4RC3gFfARF8vz9ze5pg9FJddS)aH6rOGyFch7s(DiD08IF7zKRByWVJ8J14xJh92Z)juc6Rk4IH)JF(xjezvsY24VE1vl9swTBgLXVsQP2eAsyn0DZMD7DF(g3fl(YiI8lkCHNpr(IMN4fgepABeMjEMmZh5IDw4Vlk613(LdQ)NMCf53BWUEjiAvFyxm2jCXcNLZDNmwDhItWi)KvIn9dElMmy2UflgLv9ODBTIXjjEblJjLHIsC8cCYQSGWtWVGIpyCPeBfJkRdc)EGv2FSDEYdtkiAwxDwjsYuommatKyBQhHkAUksTcLKGJCMVlkgxtYX3ffKKvs6G2MPnx3bioPzoBdpuDwF6xsbfdXAV5RPKIOtxItgnhft7iFlMJ89Dy)PJVxCYhOE)t2G8csi)Nd(32gYeMfdkLpzf7GI2q8c5OgAZSDXROnF4WHGMuwc0I1hNWT4aCKvIhz4V2E)qH28ckWJ0gII3XfTHeLYkb5Jdsg5TH4q9c2nJkJWbOz(yxRHdYAWYvHXj(Vsg6iV14863pKXZJwIIIctWzczxCQBrEHeVnImi(Xpzt(hlQtvirutKmKaveNuc5F4EB(PFKhrSKiBQSiC(UyMkLofx(6i)WhNKXazDHeajoHNuz8aFNhoCaSGRsb2a9smWjO1ajPYUTcZz2iDO1lXayGkH8Ef0ZcOPhkUYRNkUST0ipSQqCanzl56yFV5eIg464s(rghXcBkwtMzYdtUXUCu3g5f6i2q7uJ7hNmMyDxoHfTpzJcG4aW8CY8WqFxsdKjwwdS5KVzkDiXBw1NgP7KBptIxb7ts6WTOiwgtMtugdW46CJYczywXryK7R8gMQ0tdGL8I9wiX9bDwSw5(oN0kNz(HHUh0rUQK7f)IjoOFcvM1ZcJHhM8zXOAPdGZIDrVQWlxZ4neSkRu9Sq5KOa1Fq1nQANKfDlN4SojnYL9JnAa9YIO3Ez0yUYT3ZXzsnU7zAB9QBD0uy(IjR9jAnXTsJ6T2ERszhoqy2gcAbju5hjkV7LG3eFcMfKLjgSolPwwA0zHHjoRd8wqC2jv(4K73dvZDG1Clyn3OOM8m1Grx5DHPlHAqFGzfzkQjBU)eExeEnk39yGIslTHZkvokhYLm3PRbg7evMxBOUAzXEKRIOW3RMV0sRc(tU68CZYta3DSur22vWLl8wUkXjp3xvJJTna7lwMRxmtRWN6)lxlyRlncPw9C6W7V2QvUtf(Wy)Db4yYEniZVmMeY92yS03nwQxwA1cEnSjtVbyvybMJLpLxrnmQvsof2FdHTn5mQ4RRGOTXvWyw33nRvfdSRxfOXPq0PG2Xos40dMngx8EUloVUw1og0Y27HnM0ySWFSpT0aVLwXT0i2yf33TI1LOsruWSuv81WLSszytJFGTTONGwjXjE(2m224(2ZDFRkjuBnAYUxGXJVZyd07TbsBQcTVkYRu)CIvpDTMORvegl8EUfo991K4JDsWQmZhYF6IJVV4EQDXOKvoBqrRlolz1mex3V5EsBe(7sflh9y60SBtLR8SKMkpE9BLUGD(xabNPgxP5ModbRR4Q1fQsWW5W(OQlfxr64pAdQ4yDJvIz5bxcooAEUxuxhORbYOw73Q1YioqAXhNCNrl2Z1Ir72MqAT4d0k)EqtpP14T(PVUWIhDwwTRWKy2rRqlR4kDFK(GzYc3NnA0xQj9wDtFnF0N7ItsizdF4hM8rBsfAYqDXK8YUyfal8rF3hhhtyx88DmsMlVmEh9BVdXJJqWjr7B86A1l)ISx296F7xdgkox)bYHWyT33T2lFhEQ2GJkd6j3VppzXgsOn6xJqXBxgyfb0iJN0NpzP50lEXZXrinVdxUMK9yr)XWxZs3rlZ(OjeQWCxFxaUNLgRWoK03ehqf3j(ANNHMVoobnZgQ93wiHlCTzkr1RBZ(hhNh4ZUXQ4dYighr1e04LixC8bFrg5R0vyyZlm3gCYTN6OHgV6(UxT4tUp1Zg4J6Outk(9uKvi3(Xsl3U05PoFEqpqsnd0dWrWc6JJb6t84MXCgtYKlVxCLx2rZsiViSMl1DPwYkZ4ue4MtrVBl0hMMrL3Zv55Qv2D9Y87fIP5eG)n6smvV(dOpHTHN08I7RG4Lt3HQBgD7c)uwv5tf2Eio1z03pODNTaVk8t3FbDpq2a(6kTFzuJvcOp6a1HjaCOBxKgrwvF8NQ8wFycCybtAXlGyK57GQIL3DcdB0Pb8k2qOjGNjGNjGNjGxv7dyWpQl9JBlmMyHMyHVdXcTarOeOdH5ZeJuDBtJ7CMuHweQgl(tosrFSQaHjkK9IhuvdNy3XPaQthE4MXSSj7RaLDe8DmjF69jFI9c8IP4Hf3zQMlUfVlJIVzB5ZI06h2mwschtAltAR3J0wMOO96OOJOuJd68MWBSdEkgtUx)98Q2xBF1(tV9ltF6fCef8fLWNtky)ftHXtjgMu03sbk0SK4t)d5yvjPiUbA6tZJ8iHd9qtFQlNt1ysnnH8VpLbTNQ4xUhHdTYs(NbdL8SE1GSOi2vsg5VDdG4PaCkB2aiJPL0H4wOHGhWkB4WOaRlPd1D1u4XbMLnBGpefmPd79nyy9kW4YMpYEY4JjDW)iG4LIxM8dHiUzs75NK6zzBbT1ljVmyBY8cDyaURSFizW(maBYWIpbpWJeUnRe(ips82eyJkaBirlGBsfmFbulC4tvJhHnN(u6lrn1adYGlR90Hz81GJZqTGXzLIZUenolz9Sc5ML0jrDJoY4sjRk17lSjG4PIxp47nkEEClkVegpRchpHaYZohjpviJFVHYZosgN6UpgkJlh4Ek5CMXAcG8zlr5ZJdMpBpoF2AG(Sri9zQ8vE5gqHikHqibXToEziyDaOaAkdv3fLaWqA5iTcNI(jbfDPCL8Awk5IscjYhaKtfOrvluJQZMp2vycPJOPYc5LqbQHkGxuLMm1p2bnthDGLxbwLkHwnuGGsykpiVWmOjpT8uqj94zO0XvEDp5JtkaLkL5gg7p1a(NAq)tnW)zhawP6rR0ZkhlYzn88wA5bU02tC5CFKlD(zU0SdDr6uxs3mU8A0Z9jKgubVdovCLaAALrioDiAQXy6CBmv39kv16oaumAMemflGDJf4AdeYu3v47iNDxZHeXocten2(NBBFOnzPlqANVaxJJZHooPVvHosa1lMqMib97ib194a4Tje3HJ250En4gPEGuSsKuSA)G2AS3wBDJXEp3yx(OMYnURtAV6IXQhfiR()vElc(l6LhN8jDdzDJJE)2rVU34mCwTwBxLD9onhqwnwjNBRK6EU2mIjyFOAOvQ)o5QVUwtvfLBSIY4f0V9cKVKfiVaoSDv66h4oI1kq1v1Clx)PW6A9X11gdSRT91X2UNh7EnDQ6N(gK0I1pwjMfJCb4Gv3Bqu4ndW7I1jO)QrVFU17q3GBz0QQuYngCynk5ZSs(wDpBq9qe7figX(UKg8eGsSg3KZPBs5ZTLz1k(MvVv(Ey58G0(Uc1GFS9daK99XBX4kCj4kiAsk5riF7SqlyS8PIkM3bafApfWq7r(0FlTjLXHwfpZ5Zbq0((4ZAP9W37eSO14NFo9ZPEXqFxxLMXv71M(GiBkw12yWQ9SIwTVtEyhdE1wm4DhG1ECXnn((9CFFOlAw8JkrW)VHaAlmI22ciTfctBBoO22suTTZH1wJj)52Kh6dMPuLkyURm31Pe1BnweNBlcOV86CTT4fUZcBCoaf3Jl37(QqAMMb1mnfxCpoMNW9WOmtfWmJeoZCrDvA2qbfuAKZihReyFziWMbWZVLrLKy3kcwvLJD3c4mvY8MqQDCivOpiY8n0vZvuEkdX0XXhBkm6ECmVj(Oj(Oj(4LB8riu0bytiDmagECXE64aNnh1Dpo23e60e6utOtyi49uHbVaGW7rIcVfQG6bdVnhhEReiERcjEfDMm5S675Sab6drqOv5NNW7es9ECzk64eDTeSEpU5GjBNjBNzJcxQbDtsFS1u3xKsqLnpeSaotLCiAWwVxYDYHy8kuhZGXt(y9SLaLvHWHHld(NPtmYudTlzffks)B41E(EV98W)sye(fCeBMp9)n]]
)
spec:RegisterPack(
    "Assassination (wowsims.com)",
    20261207000,
    [[Hekili:TZv6UToUv4Nf)hvlmx4e7KC3qCaMIUndAVTOz6FTcTfDSQLLmKKZDcGrE2lPOwiP5HAXYoY3YzWmWHlNZH8SXn9nB8SFB2JUOe8SVn56jFC8KR)01xF9ShtEDlE2JBrlwJEM8Ja0gY))NJJrXXEbOeVWG3EA43d)ES3M4rlc3ytB8R(HixkbNVZZp5xcMnxjTJ3Ixm7X)9)8V(F(ZFfXtYzpUYZ1fZ6hoEHEo(13Ekzf(TNYk7QLHr4xWrV9KlEjANFYBp9Z)R)(BprkM8lj6SZ7kQueFvu4Z7Wx5Un(k0w)4RY66iYFm6)ghgy)bctIqbX(KHHl53HuM6f)2tix3WG)a5hRXVgp6TN(tOe0xvimd)h)YVriYQKKTXF9QRE2lz1U5u5)kPMAtOjrMr3oF(n3(5jUlx(LrKj1OWLE(K5E0cQOhpABeM055OKPZ9rUyNL(7IIE9TF9G6)PPxr(9gSRxs6O(d7IXoHlx688c3PJv3H4emYpzLyt)G3YPdMVB5YrzvpA3wRyCsIxWZXKYqrjoEbozvwq4P4xqXhWxkXwXOY6GWVhyL9hBxKC)0cIM1vNvIKmvcddWKzSn1JqfnxfPwHssWrol2ffJRj547IcsYkjLPTzyZ1DaItAMZ2WdvN1N(Luqblw7TynLueD6Z4KrlqX0oY3IfiFFh2F647fN8bAKHPBqEbjK)Zb)7BdztMfmLkNSIDqrBioJCudTz(U4v0MpC4qqtklbAX6Jt4wCaoYkXJW(RT3puOnVGc8iTHO4DCrBirWSsq(4GKrEBiouVGDZOYiCaAUp21A4GSg88QW4e)xjSoYBnoV(9dzY8ONrrrHj4SjzxCQBrEHeVnYCq8dFYM8pwuNQqYunzMHeVI4Ksi)93zZp8Z64hwgUyxmtjoC4a4rBLJYb6hMGsL1aPHYUTcckJthAYr0AdunZSxb9SaAkDG98RJ8dFyQu9liQcBlnZhwvmDanylL6yFVfeIg464s(rMeXI1jwtMU9(PtSl562iVqhXgANAr(W0XetYYbSOrfJlatha2utxeg67sAGmXYAGn38BMshA6nR6tZS70BottVc2NKCyBrrS0CmNOmbGj15gLfZHzfhHrUVYByQspnaEMxS3czBpOZI1k33fKw5m3pm09GoYvLCV4xbWb9tOYSEwymC)0plgkkLbol3f9QcVCn8BiyvwP6zHYjrbQpt1XvTdYIULtCwNK4Cz)yCdOxwe92lJgZvU9EojtQXDVqBRxDRJMcJxmzblrRjUvAuV12Bvk7aLIEj4nXNaAtwXvW6Sunzj3MhgM4SoWBjXfKu5dtVBpun3cwZnG1mrrn55pbJ5X7yrxnYG(GWkkuudPCRC8Ui8AuUr7afLwAzLvQCShKlzStxoj2jQmBZqD1YIiixfrHVxTCPLwfYNC15zmLhaU7yjiSTRqkx698QeN8msvXhBBaXxSmxVyMwHpH8xUwWwxIdPw9C6W7U2QvUtwf6x)Db4yYY2jJVmHeksMXyPVBSuVCNQN41iMm9gGvHfyMp(erf1WOwj5uy)ne22KZOIVUcI2gxbJzDF3SwvmWUETzgNcrNcAh7OjNEWOX4I3ZDX511Q2XGwXEpSXKgJf(dJPLg4T0kULgXgR4(UvSUevkIcMLQIVgUKvkdBA8dSTf9e0otCIhVntSnUV9C33Qsc1wJMStRF84Bn2a9EBG0MQq7RI8k1pNy1txRj6AfHXcVNBHtFQkj(yNeSkZ8H8NU447kU9yxmkzLZgu06IZswTaX19j3rAJWFxQy5OhtNMDhNCLNL0u5XRFJ01EZ)yc4m14kn30ziyDfx4Tqvcgoh2hvDP4Ilh)rBqfhRBSsmlp4sWXrZlNI66aDnqg1A)wTwgXbsl(W0BnAXEUwmA32esRfF2u53dA6jTgV1p9H6v8(TYQDfMeZoAf65kUs3hOpJLSW9zCJ(OhP3QB6dJJ(iuCscjB4dF)0pAtQqtgQlMKx2fRayPp67(44yI4IxSJrY85lJ3r)27q84ieCs0(YRUw9YVi7LDV(xK1GHIJ1FGCimw79DR9YxhNQn4OYGE6D7ZtwSHeAJ(W(lEgWaRiGgz8K(OglnNEXlEbocP51XY1KSNW5pg(Aw6oAz23FGqfM767cW9S0yf2HK(M4aQ4wX3G8C0I1XjO52qT)MIz4cxBMsu962S)XX5b(SBSk(2gIXrunbnEjYfhFWh3q(kDfyBEH52GtV5uhn04v339QfFi8PE2aFQfLAsXVYHSc52pwA52Lop15lT5EsQzGEaYblOpzfOp8IjJ5mMKjxEV4kVSJMLqErynxQ7sTKvMXPiWnNIE3wOVXlJkVNRYZvRS76L53letZja)70LyQE9hqFyzdpP5f3xbXlhUdv3m62f(PSQYhkS9qCQZOVFq7oBbEv4NU7c6EGSb81vA)YOgReqF0bQdta4q3UinIIQ(4pv5TE)u4WcM0IxaXiZ3bvflV7eg2Otd4vSHqtaptaptaptaVQ2hWGFux6h3wymXcnXcFhIfAbIBiqhcZNjgP62Mg35mPcdhuXl(tosrFSQa3hkM7fpOQgoWULtbuNoC)KXSSj7RaWAe8DmjF69jFI9c8IPqlf3zQMpDlExgfFZ2YNfP1pSzSKMCmPTmPTEpsBzII2RJIoIsnouOBkVXo4Pym9o93ZRAFT9v7p92Vo7XxWruCmuc)lP4MxmfMmLeysrFlfpoZsIp7pMd7JKI4y0Shxe5rch6HM9yxoMQXGAwc5FFmdLmvjVCpchALLYpdrh5f9QXRqryGKW5Vnby6PaNhBgdKHhsklUbIf8y)ydzJcyJKYQBR5KhhUq2mgFiGssz7DnGTEfWfzZ5SNmutsz(hbMEPqpjpleHGsAp)KuplBlOTEj5LXTsMxOddxBL9djm7ZaIjdH8e8apsKRSsqD8iHUsGnQaSHeTyxjDI5lGAHHAHUYkhMDj2vwQVYkC2JPVdwQ5nzmm(6A6bWKsjTT69R1eiVuXR679gZlpUflxc6LvH6LqWEzNJ7LkMJFVb(YoAoo1nCm0cf4GctjNZmrtasmBjMyECGIz7rfZwdlMncxmtNFLxPbuiIsO9ry6wNSmeSoamZmvGKxxsdfiTsK2jNI(jbrCPsL8sykLIscjkhaKtfyovl0CQZgp2vycPJOPZf1DDvLGXPstM6h7GMPJYy51ubXyA5Pa1zhXx5vKLZNuq7ukRjmEyQbqm1GiMAGeZoaap1JGNNvjwuYA4zq0YdHOTNcX5(yi68ZHOzheH0jrK6taUXbrMk4DWPIReKpFhr5tJX052ysEZwTnNpGIrZGGPybSBSaZllKLSRW8qo7UMdtGDeobAS9pZ2(tK3JEDcK25lU044COJt6933rtq9IbKjsq)osqTVJboBcXD4ODmTxdwkQhCbReDbR2pOTg7T1w3yS3Zn2HUHR6K2RU4o6rb8O)FL3IG)I(5Jt(GUHIUXrVF7Ox3ZZfoRwRTRYUALMdsPgRKZTvsDFIamIjyFOI1k1FNC1xxRPQIYnwrz8c63Eb19Mv4W7uPRFG7iwRaPtvlTC9Nc1P1hRtBmyN22xmA7EYO710PQFoyqZwS(XkXSyKlahS6EdIc3xpVlwNGiQg9(5wVdDdULrRQsj3yat1OKp3kz5RKKpXOEyt9ce3uFxsdEcqovJBY50nPiWxMvR47fDIMh9Q230NgmvTFaQQVpElgxHlbxbrtsrpIBQ7lOU8zAkM3bazwpfqZ6r(SBlTjLXMvfpX4Zb4S((4ZAP9W37e8z14NFo9ZPEXGFTzfMXv71M(GiBk(T2yaC9SIGRVtEyhdgUwW8UdexpU4MgF)EUVp0fnl(bDmRQV1unG8kmkV2cyEfcNxBoqV2sKETZH6vJj)52Kh6t7TuLkyURm31PejynweNBlcWpFPmTT4fUZcBCoak2Jl37(QqFLMb)knfRypoHNi9WiVsfqVIe2RCrDvA2qbfuAKZihReyFziaybWZVLrLKe3kcwvLJD3cclvk8MqQDCiv57QppKA(g6Q5kkpLHy644JnfAzpoH3eF0eF0eF8Yn(iea4aSjKogu)oUypDCGZMJeThN4BcDAcDQj0jmS0EQWLwaGP9irM2cvq9GM2MJnTvcoTvHoTIotMCw99CwGa9HiWSQ8Zt4Dc9ApUmfDCIUwcGTh3yWKTZKTZSrHl1GUjPp2AQ7lsjqRMhcwaOTsoeHuR3l5o5qCpfQJzqBjFSE2sGYQq4WWLbeZ0bgzOH2LSIcpN)n8ApFV3EA4Fjmc)coInYN9)c]]
)
spec:RegisterPack(
    "Subtlety (wowsims.com)",
    20261207000,
    [[Hekili:TZ1EVPoow8pl8pzjAUIwOT3xQuPD1(AgT7DxTm7)sQHykziqqjHENkH4Z(AhNh2gFCEqGgURNrZiQFCoh7Zl)k)MoC6VoDIlkgp9BJUD0hho62pD7T3oDs8BBXtNSfnFf6fYp2Gwt()t2nl2hh)2HN7)9GVh5ToAW8G12029MFaYLsRz788J)5ntNPKSrBXZNo5)8V(B)3)YxJsP20jl9CDXSUGJMdYNVE454L4dpNw2nlccXVIdp8SlEbANF8HN)J)7)XHNjfF4zosSZ7gkBJUjm4LD4BC3gDdARF0nP9Aa5pg8BrbBS)aH(HOnr(e52L87ak)8Io8mY1nyZFG8Jv43IgC45)mkg9vfYr))5p)ReISmoEB0xV5Mx8IxUBgv0VrQP2eAsex09ZMD39FEK7IfFzazwmmyHNpzEgnp2lyt0GTHysNNHIhpZh5IDw4Vlm8Td)Yr1)tJVH871yxVyeTQpSlc7eSyHZlZDhpuDhIIXi)4LIn9dElg3B2UflgKw9GDBTIWXXEBEjIugkm2XBJtAL5eEm(vu0r8LsSLmQSAtW33yL(hBNh)44CIM2vNLIKmrcd2GjZyRRgHYBUksTefhJdDMVlmcxrYX3ffKKvsctBYWMR7aeN0mNTbhRoRo9lOGcwSYB(kkPi60xWXdMJIODKVfZr((oS)0X3lk(d0OaJxJ82et(ph8VVnGnzMZuQCYk2bfUM4hYrn06z7IwsBE)(9bnPSeOfRpobBXBWHwXEe2FR9((cT5v0gpsBikEhx0As0kRyKpEt8aV1ehQxXUPuzaEdAMp21QFV0g8YYGOy)3iSo0BfoR(99zY8GxqHHbX40jzxCIBrwHeVnYCq0tFYM8pwuNQaYunzMHeQI4Ksi)JpyZp8t74hwemFxetj2VFp4rBPJYE6hMGsLvpPHYUTcckJthBYr0A9unZSxb9SaAkDG9YBd8dEASu9ZjQcBlnZhwLmDanylK6iFV5eIUX1XL8JujIfRtSMuD7JJhzxW1THEboIn0oXI8PXdjMKfdyrJkgxaMoaSPgppiW3L0azIL2aBU53uLo00BA1NNz3X3DHMEfSpj5W2IczP5yorPcatQZmkZNdtloeJCFJ3WuLEQh8mVyVfY2EuNfRvUVZjTYzMFqG7rDKRk5EXVcGJ6NqLP9m3y4XXFwmuucdCwSl8nfE5A4xFWQSs0ZcLtIcuDMQJRAhK5DlJ4SojX5I(X4gqVSi6TxhmKRC79CsMuJBFH2wV6whnfgVyYcwcxrCR0OERS3Qu2bkf9IXRJod0MSIRnRst1KMCBwqqSZQnEliUGKkFA8d7HQ5EWAUdSMrkQjl)jympEhl6Qr61fewrHIAiLzLJ3fIxHYmA7PO0clR0sLJ9GCjJD6YjXoHfzB6RRwweb5Qik89QLlT0kx(KRolJP8aWDhlbHTDjs5cVxwg7KLrQm(yBdi(IL56fX0k8jK)YTc26sCiXQNth(WTwnYDYkx)6VBdoISSDY4lviHIKzmw66glvl3P6jEnIjtVbyvybM5JpruEnmQvqof2F9HTn5mQ4RlNOnXvWyw31nRvfdSTxBMXPq0PG2XwAYPdmAmU4DCxCEDTQDmOvS3dBmPXyH)WyAObEdTIBOrSXkURBfRlrLIOGPPQ4RHlzLYWMg)aBBrpbTZeN5XB9eBJ7Bh39TSKqn1Oj906ho8EJnqN3giPPk0(QiVs9Zzw902AI2wrySW74w40NQsSp2jgRYmVp)Plo8H8Bp2fJIx6SgfUk)SKvlqCDF0dK2i83fkwo6X0PP3Xjx5PjnvE863jDT38pMaotnUsZmD6dwx(fEluLGHZX9rvxYV4YHF0guXX6gReZYdUgCC08YPOUoqxdKrT2TvRfrCG0Ipn(EJwSJRfd3TnM0AXNnv29GMCsRrB9tEOE5VFR0AxIjXSdxIEPKR09j6ZyjnCFk3Op6r6T6M8W4OpcfN4aYg(Wpo(J2Kk0KH6Qj5LD(kaw4J(UpokIiU457yKmB(Y4D0T9oepocbNeTV8QBvV8lYEz3R)fz1RV4y9hihcJ1Ex3AV41XPAdoQmOh)W(SKfRjH2OpS)8NbmWkcOrgpRpQXcZPx9IMJdrAEDSCnj9jC(JHVMLUJwM99hiuH5U(UcCplmwHDiPVjoGkUx8nipdnFvumAMnu7VlFgo31MPevVUn7FCCEGp7gR8VTHiCivtqJxICXrh9XnKTsxb2MvyMn447o3rdnE1DDVAXhcFINnWNArHMu8RCiTqU9JLuUDHZtv(sBEKKAgOhGCWc6twb6dVy0qoJjzYL1lUYl6OzjKxfwZf6UelzLzCYdCZPO3Tf6B8YOY74Q8m1k7UEz(9cX0C2G)D6smvV(dOpSS(N18I7lH4fd3(QBgD7c)uAvzdf2Eio3z033RzNTaVk8tpCfDpq2a(6kTFzuJvcOpAp1HjaCOBwKgrrvF8NY8wFCmCybtAXRGyKz7GQKL3DgdB0Qb8Y3qOjGNjGNjGNjGxz7dO3pQl9JBlmMyHMyHVdXcTaXneOdH5ZeJuDBtJ7CMuHHdQ4f)jhPOpwLG7d5Z9Ihuvnhy3ZPaQshEC0qw2K9Laync(oMKpD(KprEB8IOqlf3zQMnDlExg5FZ2YNfP1pSzSKMCmPTmPTEpsBzII2PJIoGsnouOBmVXo4Pym(b93ZRAFT9L7pD4xMo5vCifhdLa8skU5frXftjbMu03sWEZ0K4t)tzW(iPiognDY8qps4qp00jT5yQcdQPXK)DskkzQsE5Eeo0klKFgIoYl6LJxHIWajHZFBeW0toopwpgidpKuwChel4X(XAYgfWgjLv3xXjpoCHSEm(yaLKY2hQbB9YHlY6ZzpzOMKY8pcm9sHEsEwicbL0E(jPEw0wqB9cYlJBLmVqhgg2k7hsy2Nbetgc5j4bEIixzPG64jcDLaBubydjAXUs6eZxa1c91cDLLomBtSRSqFLw40jjVdwQ5nzmm82k6bWKsjTT69RvhiVuXR679gZlpTflxa6LLH6LqWEzRJ7LkMJFVb(YwAooXnCi0cf4GctjNZurtasmBiMyEAGIzZrfZgdlM1cxmtMFLxPbuiIcO9ry6wNS0hSoamZmrGKxxsnfiTsK2jN8(jbrCjsL8sykKIccjkhaKtfyovj0CQ1gp2LycPJOjZfvDDvfGXPstMQh7GMPJYy51ubXyA5ja1zlXx5vKLXNeq7ukRjmEyQbqm1GiMAGeZwaap1JGNxujwuYQ5zq0WdHOPNcXL(yiA9ZHOEheH0jrK4taUXbrMk4DWPIlfKpFhr5tJX0L2ysEZwnnNpGIrZGGPybSBSaZllKLSTW8qo7U6dtGTeobAS9VW2(JK3JEvcK26lU044CSJtY933stqDIbKjsq3osqLVJboBcXD4ODmTxdwkQhCblfDbl3pOPg7n1w3yS3Xn2HUHRQK2RQ4o6jb8O)FL3IG)I(5JZ(GUMIUXrVB7Ox1ZZfoRwJTRsVAL6dsPgRKlTvsvFIamIjyFOI1k1FND1xBRPkJY1wrz8c62Ebv9Mv4W7uPRFG7iwlbPtvlTC9Nc1PvhRtRnyN20xmAZEYO710PYFoyqZwS(XkXSyKRahSQEdIc3xpVlwRGiQg9(LwVdDdUfrRktjxBat1OKV0kz5RKKpXOEyt9ke3uFxsdEgqovJBYL0njpWxQvR47fDKMh9Q230NgmvTBaQQVpElgxHRbxbrtsrpI7Q6lOU4zAkM3bazwphqZ6j(SBlSjLXMvfpX4lb4S((4ZAP9W3Bf8z14NFj9ZPEXGFTz5MXL71M8GiRl(TwBaC9IIGRVtEyNcgUMZ82dexpT4MgF)oUVp0fnl(bDmTSV1unG8kmkV2ayEfcNxRpqV2qKET1H6vJj)L2Kh6t7TqLkyURm315ejynwexAlcWpFPuTT4fUZcBCjak2tl37(YqFL6b)k1fRypnHNi9WiVsjqVIe2RCvDvA2qbfuAKZihReyFziaybWZVHrLKe3scwvMJD7cclLk8MqQTCiv57QplKA2g6Q4kkpNHyA54J1fAzpnH3eF0eF0eF86n(iea4aSjKwgu)oTypTCGZ6JeTNM4BcDAcDQj0jmS0EUWLwaGP9erM2Cvq1GM26JnTLcoTLHoTIotMCwD9CwGa9HiWSQ8Zt4Dc9ApTmfTCIUgcGTN2yWKTZKTZSrHR1GUXjp2AQ7lsjqRMfcwaOTIpgHuR2l5o(yCpfQJPqBjFSE2sGsRq4WWLbeZKbgzOH2fVKcpN)D8kpFVdp3)VgeIFfhYg5t)Fp]]
)

-- (1.0.0 settings) each priority's stable id: the store keeps its setting values under it, so a renamed pack keeps
-- them. Hand-written, never changed.
spec:RegisterPackIDs({
    ["Combat (wowsims.com)"] = "rogue-combat-wowsims",
    ["Assassination (wowsims.com)"] = "rogue-assassination-wowsims",
    ["Subtlety (wowsims.com)"] = "rogue-subtlety-wowsims",
})
