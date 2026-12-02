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
    20261202000,
    [[Hekili:TZ16UnUUr4Nf)hvlCw4eNl7nehGEVNdA3w0C6FTcTfTTQLLmKKZEcGrE2lPOUqsZH6ILDK3YDXUiHuC4qoFZmuKuFthp9xN(Klkbp9B3C9nFCm5)U(6RN(uYRBXtFAlA(A0sYpeG2q())y4MzOK3EE43d)ES3M4rZd3ytFQx9drUujnBNNFYphmDMsHgVfpF6t)7)5F9)8N)68uzn9PvEUUywdWXZb6JV(2ZjRWV9CwzxTimc)co6TNDXlq78jp(V)F93F7zsXV9CHa25DfTdJVkkC5o8vUBJVcT1p(QS2mI8lJ(VXHb2FGi9iuqSprJDj)CiT38IF7zKRByWVJ8dRXVgp6TN)tOe0xvOfd)h)8VseYQKKTXF9QRw6LSA3mQIFL0JAtKjr1q3nB2T395BCxS4lJiZFrHl88jZVO5jEHbXJ2gHztptM5JCXol83ff96B)Yb1)ttUI8ZBWUEjiAvFyxm2jCXcNLZDNmwDdItWi)KvIp6h8wmzWSDlwmkR6r72AfJts8cwgtkdfL44f4KvzHGNGFbfFq)sf2kMuwhe(9aRSFz78KhMui0SM6SsuKenKvsCsyaUncMR5acN8yoBdpCcR(YVuck6I1EZxtffzwBjoz0CumTH8pXCKVVd7xD89It(a1)AYgKxqc5Fo4FBBymMkIIoLQNSIDqrBi4CoPH2mBx8k6JpC4qqJMLGSyTXjCloahzL4r6(RT3pu4zEbf4rEgc21XfTHehWkb5Jdsg5THazFb7MjLr4a0mFSR1WbzpWYvHXj(Vs66iV14863pKPZJwIIIctWztYU4uGxEHe8mzoi(Xpzt(Jff2gsMQjZmKqbe3aI4F4EB(HFKhzAjrgQSiC(UyMjLoex(6i)WhNKPaznH4IgNWlQmDGVXdhoaEIRYjSb6NXahGwdKMv2TvymZ6PdrVeaWavtY7viplGh9WPR86Ptx2wAMpSQy6aAWwQ1X(EZjcnW1XL8dzAelWKynzWKhMCJDzVUnYl0r8bTtb3pozmbDxoGfXNSEby6aaEozEyOVl5bKfw2dyZn)Mz0HMEZQ(0m7o52Z00Ra(KKWzlkILtI5eLPamTohuwmhMvCeg5(kpWuLDAa8mVyRfsnEqJfRvUTZjpLZm)Wq3dAixvYTIpD9bTtOYSwwagEyYNfJQL2bol2f9QcVCn93qWQSsTZcLtIcu)ovxVQDqw0SCHZAKupx2owVb0klID7LrJ5k3EpNMj9WDVsBR3CRtMcJxCumoAnXTsJ5T2ERszhoyYSnc0cAsLVNIxHcwNL4jlv3SWWeN1bElioKKkFCY97HQ5oWAUfSMBuutE2uWiG8Uz0L5mOpOSIkffwLJ5X7IWRr5q4bkkTeNLvQCKiKlzStxNk2jQm3ZqD1YIpixfbjSxTEPvwf6NC155pLhaU7yPlSTRqlx4TCvItE(PQ6hBBa1xSmxVyMvHp98xUwWRsQhsr9C2W7V2648ZW(7cWXK3hGm(YusixqdyPVdwQxMu1t8AutMDdavybMhKpTurnmPvkof4VHWytoqfFDfcTnUcgyDFhwRkgyxVsnJtHOtbTHD0Ktpy0yCX75U482AvVBIw1EpmysdyHFRzAjaVLO4wcInO4(okwxIkfrbZsvXxdxYkLHnn(b22IEcANjoXJ3MP2g33EU7BvjHAlOjBV7hp(odgO3JbsFufwFvIxP95eBE6AlrxBimi8EocNElts8XojyvW8H87U447lolzxmkzLZgu06I9swTcX18BUN8mc)EPHLtEmBA2jEYvEwstLBV(Tshco)TuGdQXvAo0ziyDfh)TqvcaNdBJQMuCmMJ)OnOHJ1mwjMLhCj44O5sprDDGogiJzTFBwlJ4azfFCYDgRyp3kgTBBc5PfVev5NdA6oTgV1hLKGJkUyyz1UctIzhTcTSIJ09r6LAjlCFwVrVVI0t1n9g3rVskojHKx4d)WKpAtQqtgQlMKx2fRayHp67(44yI6INVJjY85lJ3r)27qC7ieCs0EpSUw9YViVl7E93pRbdfhR)a5qyq79D0E5DLt1l4Ocqp5(95jl2qcTrVt(f3VyGveqJmEsVIJLWPx8INJJqAURSCps2f68hdFnlDBTm7thqOcZz9Db4EwcwHDiP3joGkUt8gjpdnFDCcAMn0ZFBXmCHRnZiQEDB2)448aV3nwfF0eX4iQLGgVe5IJp4RMiFLUcDBEH5yWj3EQJgA8Q77E1Ixl(upBGp8IslP438qwHCVpwA52Lop15t45bsQzGwa2dwqFalqFgg3mMdmjlU8wXvEzdnlH8IanxA7srYkZ4ue4MZqVBl0hpMXK3Zn55Mv2z9Y87fIP5eG)n6smvV(dOpZSHN08I7Rq4Ld3HQFm6Rl8tzvLpuyVdXPoJ((bTBVf4nHF6(lOZbYgWxxj(LjnwjG(OduhMaWHUDrAevv9XFQYB9HjWHfmPfVaIrM)guvS8UtyyJonGxXleAc4zc4zc4zc4v17bm4h1L(X9kmMyHMyHVdXcTazreOnH5ZeqQUxtJBFMuXOdQ6l(DosrBSQGfikM7f3OQgoWUJZauNg8WnJzzt2xbt4i47ys(07t(e7f4fNGJ43t18PBXZYO4B2wEViT(HnJL0KJjTLjT17rAltu0EDu0ruPXrVDt4b7G7IXK71FoVQ912xT)0B)Y0NEbhrPGqjwQKsiFXuYSusHjf9Tu6Ymlj(0)qoJnskIRJM(08ips4qp00N6YXungutti)9PmcUuL(YDjCOvwQ)mYyKx1RMiefzWrsp)TBQz3XrrJnRlpKBhPD7TnOB9kyUXM3ZEYS(iTZVdasqzbs(UqKniPT8EPww(SGOJsXltHKmCRdJOwLrUKo7JaQjJH5eWShjjswjPiEKSijWs7bwcVwAKKoX8jqRWHxUlEEJC6tP3DZuageGl75PDZNb7MHAzyYkNn7skMSuZZkKBqsgdFPM(zmLuctP(9OAcXuQ4229EZmLh3IylPMYQ4MsiYPSZzNsfZXV30tzhnhN6Sp(AGWGCewPKVzMQjqCLTK5kpoQRS9CxzRjVYgXELPZV1DbhLuUJW0ToDziyDamBzQcv3LKaOqA1iTtofTtI62s1k5vSuQfLcsupaeNkswQwSSuNnESRacPtOPZfYlGc0cvqzMkHm1p2bnrhTJLx)vLgHw1vGK4xQoaTSSuI1ukdkmNvQH0k1WALAOTYoGKn1ZYMNvnwuZA4(e0YnkOT7uW5ERc689kOzBwG0UfK6tiVI8CFcPovW7GZexjrCwPN6PJjonGPZnys(9UAB(FadJMbbZWcGBSaZrlKXSR4LqoCxZPYVoIl)my)Zn2x(91RtG0oFHMghNdDCspJ9oAcQxmGmrc61rcUrEBpaphaomH4R(ODmTxdFhQNaaRKbaR2pOTG92I1nG9Eoyh6q6QtAV6YnOhf5G()vElc(l6Npo5d6gQ6gh9(TJED3Bx4SATgxLDmlnNirnOKZnkPU3oaMWeWhQ6AL2VtU5RRTuvj5gBOmEb9BVG6EklCCsQ0XpWTfRvWgPQ1wU2tPJ06ZhPnMqsB7T6SDxRZ9AAu1xzlOzlw7yLywmYfGdM8Pjc5GjC298UyDcRLAS7NB7o0j4wgTQkJCJj1uJr(CBKHVKGvrTPxGCB67sAWta7MACtoNUjLx6vgQv8QJEJM7)Q273NgEpTFq8PVpElgxHlbxbriPKhrDVn1LxztX8oaSN6PG(upYRGBjMuM)uvCDJpheO67JpRL2nFVt4qvJF(50pN(PhbDHYlHXv71MEHiBkhR2ysw9SYYQVtEyhdpRw05DhrRECXnn((9CFFOdAw8J7yAvFpOAiIvyMyTfuXkexS2CYyTLSXANthRgi)5gYlFKR5q(stQaCxzURtjBTAqeNBeb4NYuM1w8a3zHnohK56XL7DFvmKsZOiLMYNRhNYt0Ey2rPc6rrIFuUOoknBOGckb5mXXkb2xgIKua88Bzujj1TIGvv5y3TeLsLkVjKAhhsfIsjYFHUAUIYtziMoo(ytP)1Jt5nXhnXhnXhVCJpc9HBd8siDmX7DCXE64aNnNTypo13e60e6utOtyQJ9uXDSaKh7rYESfMG6rFSnN)yRKazRIbzfDMm5S675Saj6drYtv5NNW7edZECzk64eDTKKzpUXGjBNjBN5ffUud6MKEzRPUViLKHAEiyb(EkP(SyQ4n5oP(8qAgzAYhRNTeOSke2mCzk4mDGrgAODjROec6FdV2Z37TNh(xcJWVGJyJ8P)Vd]]
)
spec:RegisterPack(
    "Assassination (wowsims.com)",
    20261202000,
    [[Hekili:TZv6UToUv4Nf)hvlmx4e7KC3qCaMIUndAVTOz6FTcTfTTQvKmePZDcGrE2lPOwiPjPwSSJ8TCgmdC46H88DohUPVzJN9BZE0hGHZ(2KRN8XXK)31xF9ShXVUfo7XTGfBaRi)ic8m5))ZieaHcIa4G4O3EA43J)ok4z0OfXp7sl8RHXaFAdoFxqi(xIMnxzBJ2cxm7X)9)8V(F(ZFfW3KZECDGVpKvpiAH5E8RV9eEn8TNYs7QLXjWxGjV9KpCjyxi(TN(5)1F)TNijt(Lu7Sl4kQuGUkjE1o4v(Brxb2gIUkRQJi)XO)lkoY9dKojbeHcjddFYVJPDAa6TNa((Xr)bYp2aFfn6TN(tam4RkeMH)JF53inYAmEl6RxD1Qa86DZPY)vsf1L0MezgC7853C7NN4VC5xgrMutIxgesM7blOIoA02eiPYZb4PZdb(qVLH7ssE9TF9G8)PPxr(9Zq)aC6O(d7qqV4Ll9wTWF6y1vaHHGq8AXI(HGLthmF3YLJYYE0UToiigheTcrsdKG9cI8YYSOHNcFbGoOFPn2AwRSjk(7roz)X2f47Nw0Ozv1BTytsKqwkiCCeSnnmx1104KI5Tn(WjS63(LTGIUytWIn0MImRTcIhTaGOvKVelaHHES)0lmaH)a12B6ZGGim5)8G)(2yeK2efDkvozj7bsEMa35AnWZZ3Hwtl(WHd1Q0CeAlwD8I3cJGjo4as3FT7(HcL5fquaPmeSRNp4zIpchmiegHhf8mbY(c0pRvgbJaZdH(odhKvGvRJr4WxjDDsWgyE(7hYK5rRajjXyy2KSpmf4LNibptMdqp8jxY)4qHTXKPAYmdXJaXmG083FNl)WpRIFyz8IDiMsC4Wb6hTvokhyEyQvQCginu2Tvqqz90HqoIwBGQzM9kAphnfLoWw96OW4hMkL)cIQW1XW8Htfth6gSLsnkmybPrJ898j)itIyEteZjt3E)0jUL962KGypXc6MIiFy6ycKSCalcQy9IMPdnyQPlIJd9jfqUXYkGl38BMsx30Bw2NMz3P3CMMEfWNKOeBbjSajmJOmbGj15GYI5WSKtGa)x5bMQ0td0pZlwBH4zhuzXCLR7csP8Mhgh7Fqf5YsUw8XypOEczMvZcWW9t)SORO0oWB5UKxvyLBO)gQnlNu9Sq6eVa1Vtn1RghKfvlVXzvsQNlRhR30ulhIE7LrJ5s3DpNKjv4UxODnRUn1McJxyccMSHywzq9wBRvPOdO1GOnzHdYcanpog7TjkyjXmHK5dtVBVUCUvBo3OnNjkYjpgNw)s8GF6kgg0hewrHIQSZrIWDjWnGCG1afPwQ9Zsv2)aWNm2Pl5d6LugryOPCzwTYzru47vlxgBRc5to78OAYda)DmN4UUviLldwTg7Lh1OQ(X1vJ4lMMFaIPv4dA(LRfW6s9qkQNthE31oTYCYPq)gUlcIilTMm(YesDEBSGL(oyPEX3upXBqmz6nTXG0Hx4dwuKdR1kBof4VH6XMCGk(8kA02ykyH19DyTkFGD96NSgfIgf0k2rto9GrJ1eVNBIZRRvTJbJI9E9GjdGf(dmPLa8wIIBji2II77OytbQu4fmlufFoCbRu620Ah46kAjyCM4epEBMyBnF75MVvfeQTGMStuF84BTyGEpgiTOk0(QAEL6NtS6PR1eDTIWIW75iC6d2ahc9WqvW8H8NU447kUHxFiaV27zqYMIZswTaXv9j3rkJWFxQy5ApMon7Ei5splOPYJx)gPRMM)c)5GACPMdDgQnVIlLwilbGZH1rvvkUCXXF0vRIJvnwk2LhCjy4y49drnD0Dnqw1A)wTw6XrNw8HP3A1I9CTyYUTysPfFAt53dA6jTI2gcWyysXBSkl31qIp7K1GvvCLUpqFQjzU7Z6n6t)JERUPpEn6dfXdht2Wh8(PF0LKHHiuxmbVClwbWYqW3dHierCHl2XAY85lR1r)26q84iemsm(6OUw9YVi7LDV5xn1GHIJ1FGmiSO9(oAV8fSPAdoQa0tVBFEWINjU2OpV9INQRMveq9mEsF4HLWPxcqlGjadVGvUIK9ml)XWwZX0rlZEf(czyVRVlaZZsWQEds6BIttg3k(oHNdwSbHbZD1v(BkMHlmTzkr1RBZ9hhJh9NDJtX3FacMq1eu)LaFi6GpaH8v6k0T5jMJbNEZP2BO1QUVBvl(y1tTS185quQjf)seYsKB)yPP7wA8uNVgM7jHM1udT9GJUpReDFCetgZbMKBU8AXLEzfTlH8IanxQ7srYkJ4u44MtrVBRUVdlRkVNRYZvRS76Lz3l4tZlc(70LyQE9h6(4VgEsJlUVIgVC4ouDXOBx4NYYkFOW2dXPoI((bT7Sf4vHF6UlO7bYvJTUs8lR1yPO1gDGA3eAmOBNNgrr1S)NQSwVFQE3c2WIxa(iZ3bvflV7e62OtD4vSHqRdpRdpRdpRdVQ2hWGFux6h3wyS(cT(cFh8f6OLBp0DimFMasnTnnUZzsfplOQV4p5if1XPcUzOyUx8GQA4a7wofqDQW9tgZIMSVcsLrW2Xg8P3h8bfefGWWe(ZunF6w8Umk(MTLplsNFyJyjn5ydBzdB9Ee2Y6fTx7fDeT14ykUP8GDTNIX07mFpVQT12xT90B)6ShFbMqzZpjwGKYTDikzrkjWKK(wkRuMfeF2FmN8djjX1rZECrsaXDyay2JD5yQgdQzyY)(ygxrQsE5Eeo0mlLFgVgYl6vZPGIKHiPN)2KA2DCSDyZ6YdPjrA3Etd62GcsqS59CGmbks78B1ajOeQiFxisSI0AENunllRw0rzZlZgJmCRhJpuLrUKo7JAetgVVjGzps(ySsQk8ijKrnlTxZs4nYiJ0jMpPvlm0iHmw5WSlzKXs9vwIZEm9LJsH3KXWNRPbatiLu2Q3Gtt4XrfpdU3BIC84wDzjtowfvoQJlh7CYCuXC87nBo2rZXPwHFrJ7jo6DuY0mtYeO5XwYZJhhrp2EMES1u9yJ46r6074RRPhIsQWry62KSmuBEA4bYubQURmrJazuImo5uupjkvlvQKxatPuu2qIYHMMtf5hvl2pQZgpUvaHm1OPZf1DvvLemPsit9DDqJZr7yDROkLSjLcEPNhhnqKJgyYrdu5yhq8KMzEYZQelkznCVZTCZZTD3ZN7Tp357FUzBGwAh0P2eY7vi3MqQtfSo4uXvsoLVJStPfmDUbtY7fSTXE1OymmiykwTrb1HOeIw1vC1hhUR50BxhXVDwS)5g7lVD)64iTZxKN1W5qdN07DUJMG6fdiRNG(TNG6EOz8ycXD4yCmT3ahaAMu8QKv8Q2oOTG92I1TG9Eoyx35RvNWE1LVmpkcZ8)RSweSxmpFCYh0nu0Tg69Ad9j19GE1hvR14QSB4O5KRPfLCUrj1903znMa(qvxRu)DYvFDTMQQwUXkkRvq)2kOUpxfoE6u66h4oI1kyOt1slx9Pu0z95OZgtsNT9Lo2UN64EdvQ6NXKUzlw9yPyxmYfGbwDVcrH7nN3eRtyYtRE)CR31DdULERQsj3yI(0QKp3kz9pFXQO7Zlq((8Djm4jGXpTMjNtZKchFzOwXxT5e57HLZcY4tRZaxG2pid03hRfRPWLGPGiKuYIq(2z1TGXYNlPyChnmk6PGsrpYx)AjMuMtrv8sFphKk67JnRJXdFVt4vuRD(50oNAflFZQ5wTLW4QTAtFqKnL3rBmXJEwzE03jlSJH7rl68UJ8rpo)MwB)EUTVUlAw8dRywvFJKgiNu9StAlONuD8tAZjO0wYqPDofLAH8Nzi)nYx5AoKVuLka3vg76uYGPweX5grO7ZepxBlEH7m3gNdco94I9UVkwdPz0gst540Jt4jsVEgdPckdrIZqUOUknxDofucYznhlf92Y6ioenw(T0RKK4wHZQQmS7wYdPsH36sTJDPQ7lZmFdD1CfLNsxmDS)XMsjQhNWB9pA9pA9pE56Fu(PwK7FuZMq6yYO74890XooBodQECIV11P11PbxN6Pt1tfFQQHqvpsgvTqfupkvT5CQALKQAvSQQOXKnMvFpMLwI(qKqrv(5j8oX6QhxKIooqxljE1JBmyJ2zJ2z3OWLQtxC6JTMA(cusqO5UGfi8kC9z2tXxYnU(CZzgbtY7RNTeOSmeomCzAPmDGrgAGD41usY8Vb3eeg82td)lXjWxGjSr(S)3p]]
)
spec:RegisterPack(
    "Subtlety (wowsims.com)",
    20261202000,
    [[Hekili:TZ1EVjUow8pl8pzj6oIwOTZlvQ0UAFDVA3zxTC3)LudXa5sibLy6CReIp7RDCEyBSDEqacZ6z0mQ1pp2NFNZXVYVPdN(RtN4cqWPFB09J(4q8)D)93pDc69TWPt2cMVgSe)dbGn4)FYUziFi69dV2)7HFp2Bt8G5HBSjL7D)qGlPTMTZZh9ZbtNjTzJ3cNpDY)5F93(V)LVgN2AtNSYZ1fsRcmEUY(5RhEfTcE4100UBrye8ny0HxDHla78rhE9p(V)hhEfN8HxzAIDE3r6247IcxUdEN7247aB9JVlTwdW)YGFlomW(d42pcee7JLBx8phs6pV4dVcCDdd(d4Fyn894bhE9pdqGVkro6)p)5Ff3iRqOTXF9U7w6HwTBgr0VtOO242elUGhNn7Hh)8i3fl(Ya8Syu4cpF88myoYlmiEW2iiUYZaOXZ8bUqNf(7IIE)WVCu()047W)8gORhcqY6d7IHoHlw4SCU74HYRqmcc8rR4l6h8wmU3SDlwmin7b72AfdriVGLX40arihVaN0mZB4XW3aXh1VKgBfTvwhe(9aR0Fz7C0ZJZB00Q6SIVjXsinLyuyaSjnmt1v044I5Sn84jSQ3(fTGKUyT381KMcpRTeIgmhetQiBjMd89DO)QJVxm6de7SXBaEbi8)CG)(2WyiPjY7uICst2beTbJ0zAnWMz7IxrkE)(9vQ0S4AlADCc3cdGrwipC3FV9((CL5nqGhUmySRJlyd2FGfc4ddqd82GHSVbDtBLbWaWmFORv)EPfy5QWyK)74UoYBnml)99PY8GLGOOqemDs2fMa8YseJNXZbXV8jB8FSiW2q8unEMb7maBgGB(NFYMD4NwXpSiC(UyQsSF)EQhTLok7PFyQuQS6jmu2TLtqP90XqoSwRNSzM9sAplffLmWw((a)WxglK)CSQW2sZ8HvjthQgSfsDSV3CCJg464I)HujI6nHpNuD7ZJhzx0RBJ8cD4lODcI8LXdXqYIbmpOI2lkMouGPgppm03fxaXglTa2mZVPkDvtVPzFEMDh)WfA6LdFIJsSferdKqnIsfaQuNbkZNdttoccCFNfyktp1t9mpFT5INDuL5ZvSUZXLYzMFyO7rvKjlXAXgJ9O6XLzAnZbdpp(Z8UIs6aNf7IExIvUM(RVYSSs0ZCPJ9cu9ovxVQDqMxTSgNwjHEUOE0EtrTSW6T3gmKjD79msMqHBFH2wV6wxBYnEHrXWO1yZknQ3kBTkeDiEfiyDA4G0aqZcdroRd8wGntWz(Y4N2RkNhvMZdkZzKKCYIXP0Vel4NSIHEDbHLxOik7mKiCxeCnidy1tsQfA)0uf9paCXJDYs(Gorfre6RlxQvRywyf(E5YL22kx(eZolQM4aWDh1jUTDjs5cVLRqozrnkRFSTvi(8P56ft1kSbn)Y9CyDHEib1ZOdF6ERgzozLRF93faJXlTgp(sfsvEBmGLUoyPAX3KpXRrmP6nLXGuHxydwKNdT1kAoj4V(QXMmGk28YB0MykyG1DDyTmFGT96Nmgf8gfKk2stoDGrJXeVJBIZQRLTJbTI9E1GjnGf2dmPHa8gIIBii2GI76OyDbQK4fmnufBombRK620yhyBZBjODM4mpERNyBmF74MVLfeQPGM0tuF4WhnyGopgiPOs0(YAEP6NZS6PT1eTTIWGW74iCYd2a5dDqqzW8(SNU4WNYVHxxiaTYzdiAD(zjlxGyQ(ONWLH73luSmThvNMEpKmPNg0u6XR)GWvtZEH)mqnMuZGo9vMx(LsZLfhW546iRk5xU4WpARuXrRgnfZYdUfmC08(HiMoQUgiJATBRwl84Osl(Y4hnAXoUwmA3weU08pTPS7bn5KwJ36dqiyu(BSkn3vqSp7OvGLLCLUVqEQjPU7t7nYt)JCRUjpEnYdfXbfI3Wh85XF0gNHMiu3mbVSZxbWcFW39HXXyXfoFhTjZMVmwhDBRd(JJGZir7RJ6E5l)cVx296F1u96Zpw)bYGWG276O9IxWMSn4idqp(P9zbl2GDTrEE75pvxfRiG4z8S(WdlGtV5fphgb08cwzks6ZS8hdBnlDhTm9v4ZLH5U(UbmplaRQnijVjofz8i)7eEgy(6yeyMTQY)q(mCUPnvjkFDB2)4y8O(SBSY)(dIHrenbXFjWfgF0hGq2kD562SeZWGJF4C7n0yv31TQ5FS6jw2k(Cik0K8FjcPjYSFSK0TlmEQYxdZZ4qZkQHYEWs1NvIQpoIrdzatInxwTysVOIMLqEtGMl0DjizPrCYDCZOO3Tv13HLrL3Xv5zQv6D9sT758P5ea)DYsmLV(dvF8x9pRXf3xsJxmC7lVyKTl8tPzLnuO7H4ChrFFVMD2cSQWp90n09azRWwxk(L2A0uuAJ2tUBcfg0nZtdVOQ3)tzwRppwTBbtyXBaFKz7GQKL3DgDB0Qo8Y3qOXHNXHNXHNXHxz7dO3pQl9JzlmgFHgFHxbFHwk52dvhcZNXGuDBtJ5CMKXZcY6l2tossDSkHBgYN75pOQAoWEKrbuLk88OH0Oj7lHuz4SDmbF68bFI9c8IrWi2ZunB6M)UmY)MTfplsRFyJyjm5ycBzcBDncBz8I2P9IoG0Ammf3ywWUYtXy8t6VNx52A7l3E6WVmDYBWicB(jq7JeUTlMWoKccmoPVLWaLPbXN(NYi)qCsmD00jZJ8WUd9atN0MJPkmOMIW)DskxrktEzEeoKmlKFkVgYk6LZPG8KHiUN)2Ok2DmSDy96YJPjrs3(qn6wVCsqS(9SNibks68hvajieQiBxWtSIKA(KqnlkRs0rrZlYgJuCRdL7tfrU4o7JketkVVXHzpr(ySuQk8ejKrflTxXs41YiJKjMpPul0xlHmw6WSnzKXc9vAItNK8YrjWB8y4Zv0aGkKckB5BWPo84OKNb31MihpTvxwWKJLrLJQ4YXwNmhLmhFTzZXwAooXk8lkCpXqVJcMMPsghnp2qEE80i6XMZ0JnMQhRfxpsMEhEFf9quqfoCt36KL(kZtbpqMiqvDLjkeiTsK2jN86jqPAjsL4cykKIIgIxou0CYi)OkX(rT24XUeiKUgnzUOQRQQGGjLczQURdsCoshRAfvjKnPqWl184OgICudtoQHkhBbINupZtErLyEjRM7DUHBEUP7E(sV95wF)Z1Bd0c7GoXMqCVcz2ecDkN1bJkUuYP8kYoLgW0LgmjUxWMg7vHIrZGGQyvgfufIIlAvBXvFm4U6tVDTe)2zW(xASV429RIJ0wFrEgdNJnCsU35wAcQtmGmEc62EcQ6HMXIj43HJ2X0EnCaOEsXRuwXRC7GMc2Bkw3a274GDvNVwvc7vv(Y8KimZ)VYAHZEr)8XzFqxtr3yO3Pn0hv1d6vDuTgJRsVHJ6tUMguYLgLu1tFN2yC4dzDTu93zx912AQYA5AROmwbDBRGQ(Cvy4PtHRFG5iwlHHoLlTm1NqrNvNJoRnjD20x6yZEQJ71uPYFgtQMTO1JMIzXi3agyv9ke5U3CwtSwHjpn69lTEx1n4w4TQmLCTj6tJs(sRKv)8flJUpVb57ZRsyWZaJFAmtUKMj5o(srT8VAZrI3dlJfK2NwNgUaTBqgOxhRfJPWTGPapKuWIq82zvTGXINljFChfmk65GsrpXx)AbMuKtrL8sFVeKk61XM1s7HV3k8kQXo)sANtSIfVz1mR2cyC5wTjpiY6Y7O1M4rVOmp6vYc7u4E08oV9iF0tZVPX2VJB7R6IM5)WkMw23iPgYjvn7K2a6jvf)KwFckTHmuARtrPgi)fgY)G4vUMb5luPCWDPXUoNmyQbrCPreQ(mXZ028x4o1TXLGGtpTyV7lJ1qQhTHuxoo90eES0RMXqkHYqe4mKBQRsZwLtbPGCAZrtrTTSkIdrHLFd9kjiUL4SQmd72L8qkv4nUuBzxQQ(YmZ2qxfxr550ftl7FSUuI6Pj8g)Jg)Jg)J3U(hfFQfz(hvSjKwMm6onFpTSJZ6ZGQNM4BCDACDQX1PA6u9CXNQkiu1tKrvZvbvJsvRpNQwkPQwgRQYBmzIz11JzPKOp4juuPFEcxjwx90Iu0Yb6AiXREAJbt0ot0oZgfUvD6IsES1eZxGuccnZfmhHxHQoZEY)sUrvNBotjyswF90LaLMb3HHlslLjdm8qdSdTIqsM)D4ApFVdV2)VggbFdgrh5t)F)]]
)

-- (1.0.0 settings) each priority's stable id: the store keeps its setting values under it, so a renamed pack keeps
-- them. Hand-written, never changed.
spec:RegisterPackIDs({
    ["Combat (wowsims.com)"] = "rogue-combat-wowsims",
    ["Assassination (wowsims.com)"] = "rogue-assassination-wowsims",
    ["Subtlety (wowsims.com)"] = "rogue-subtlety-wowsims",
})
