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
    20261209000,
    [[Hekili:TZv6UToUv4Nf)hvlmx4eNL7gIdq37mO92IMP)1k0w02QwwYqso3jag5zVKIAHKMhQfl7iFlNbZahUCohYZg3030Xt)1Pp5IsWt)2nxFZhhFZ1F56RVE6tjVUfp9PTO5Rrlj)iaTH8))JHBMHsE75HFp87XEBIhnpCJnTvV6hICPuA2op)KFoy6mLenElE(0N(3)Z)6)5p)15P0A6tR8CDXSoGJNdWJV(2ZjRWV9CwzxTimc)co6TNDXlq78jn)3)V(7V9mP43EUGa78UIYW4RIcxUdFL724RqB9JVkRpJi)XO)BCyG9hiupcfe7tKyxYVdPCZl(TNrUUHb)oYpwJFnE0Bp)NqjOVQqkg(p(5FLqKvjjBJ)6vxT0lz1Uzub)kPMAtOjr0q3nB2T395BCxS4lJiZFrHl88jZVO5jEHbXJ2gHztptM5JCXol83ff96B)Yb1)ttUI87nyxVeeTQpSlg7eUyHZY5UtgRUdXjyKFYkXM(bVftgmB3IfJYQE0UTwX4KeVGLXKYqrjoEbozvwq4j4xqXhWxkXwXOY6GWVhyL9hBNN8WKcIM1vNvIKmvcddWKzSn1JqfnxfPwHssWroZ3ffJRj547IcsYkjLPTzyZ1DaItAMZ2WdvN1N(LuqblO0K4cGdI9Eb74LG3e3g(OGmky2AV5RP0JyaTeNmAokM2B(wmh577W(thFV4Kpqd1mzdYliH8Fo4FBBitZjWzwXoOOnexEoQH2mBx8kAZhoCiO9RLaTy9XjCloahzL4ry)127hk0MxqbEK2qSYCCrBiHeTsq(4GKrEBiEVVGDZOYiCaAMp21A4GSgSCvyCI)Rewh5TgNx)(HmzE0suuuycoBM2fN6dMxiX1Mmhe)4NSj)Jf1doKOxjZmKOIKiceY)W928d)ipY0sISD5IW57Iz6v6qC5RJ8dFCsMaK1fs0Q4eEsLjd8DE4WbWtCvoHnq)mg4a0AG0SYUTcJzgNo0eMyamq1K8Ef0ZcOPhoDLxpD6Y2sZ8Hvfthqd2sPo23BoHObUoUKFKjrSy0I1KzM8WKBSl562iVqhXgANAC)4KXeR7YbSO9jJlathaMNtMhg67sAGmXYAGn38BMshA6nR6tZS7KBpttVc2NKCVBrrS0ZmNOmbGj15gLfZHzfhHrUVYByQspnaEMxS3cRs4GolwRCFNtALZm)Wq3d6ixvY9IFLlh0pHkZ6zHXWdt(SyuTug4Syx0Rk8Y1WVHGvzLQNfkNefO(mvhx1oil6woXzDsIZL9JXnGEzr0BVmAmx5275KmPg39cTTE1ToAkmEXKfAfTM4wPr9wBVvPSdhmz2gcAbnPkVUkGvt1kMkTm2G1zj1YsJolmmXzDG3cIZoPYhNC)EOAUdSMBbR5gf1KNPgm6kVlmDjud6dcROqrnzZ9NW7IWRr5UhduuAPnCwPYr5qUKXoDb3yNOY8Ad1vll2JCvef(E1YLwAviFYvNNBwEa4UJLkY2UcPCH3Yvjo55(QIp22aIVyzUEXmTcFQ)VCTGTUehsT650H3FTvRCNk8HX(7cWXK9AqgFzcjK7TXyPVBSuVS0QN41iMm9gGvHfyow(uEf1WOwj5uy)ne22KZOIVUcI2gxbJzDF3SwvmWUEvGgNcrNcAh7OjNEWOX4I3ZDX511Q2XGwXEpSXKgJf(J9PLg4T0kULgXgR4(UvSUevkIcMLQIVgUKvkdBA8dSTf9e0otCIhVntSnUV9C33Qsc1wJMS7fy847m2a9EBG0MQq7RI8k1pNy1txRj6AfHXcVNBHtFmpj(yNeSkZ8H8NU447lUNAxmkzLZgu06IZswTaX19BUN0gH)UuXYrpMon72u5kplPPYJx)wPlyN)fqWzQXvAUPZqW6kUADHQemCoSpQ6sXvKo(J2Gkow3yLywEWLGJJM3wg11b6AGmQ1(TATmIdKw8Xj3z0I9CTy0UTjKwl(aTYVh00tAnERF6tzS4rNLv7kmjMD0k0YkUs3hPpyMSW9zCJ(SqP3QB6R5J(CxCscjB4d)WKpAtQqtgQlMKx2fRayHp67(44yI4INVJrY85lJ3r)27q84ieCs0(gVUw9YVi7LDV(3(1GHIJ1FGCimw79DR9Y3HNQn4OYGEY97ZtwSHeAJ(Ppu82LbwranY4j95twAo9Ix8CCesZ7WLRjzpw0Fm81S0D0YSVqdHkm313fG7zPXkSdj9nXbuXDIV25zO5RJtqZSHA)TfZWfU2mLO61Tz)JJZd8z3yv8bzeJJOAcA8sKlo(GViJ8v6kW28cZTbNC7PoAOXRUV7vl(K7t9Sb(Ook1KIFpfzfYTFS0YTlDEQZNh0dKuZa9aKdwqFCmqFIh3mMZysMC59IR8YoAwc5fH1CPUl1swzgNIa3Ck6DBH(W0mQ8EUkpxTYURxMFVqmnNa8VrxIP61Fa9jSn8KMxCFfeVC4ouDZOBx4NYQkFOW2dXPoJ((bT7Sf4vHF6(lO7bYgWxxP9lJASsa9rhOombGdD7I0ikQ6J)uL36dtGdlyslEbeJmFhuvS8UtyyJonGxXgcnb8mb8mb8mb8QAFad(rDPFCBHXel0el8DiwOficLaDimFMyKQBBACNZKk0IqfV4p5if9XQceMOyUx8GQA4a7oofqD6Wd3mMLnzFfOSJGVJj5tVp5tSxGxmf8T4ot18PBX7YO4B2w(SiT(HnJL0KJjTLjT17rAltu0EDu0ruQXbDEt4n2bpfJj3R)EEv7RTVA)P3(LPp9coII0JsGbkfS)IPygQKatk6BPOsAws8P)HCGXKuehJM(08ips4qp00N6YXungutti)7tz4iQk5L7r4qRSu(zyEjVOxnslkcuMeo)TBaMEkqcZMXaza0KYIBHybp6y2q2OaynPS6UAo5XHCMnJXhc5Mu2EFdyRxbGA2Co7jdgNuM)XAYCA5sOSzZKafeGtm(eGwMcBN88re(oP98Zs9SSTGUCLKxgZpzbdCyGmSC4acZ(cGyYGeqHabhjQFwjkwEKW(jW(La2xKwC)KoXm(Aq1WHpzoEK(C6tPVi2uBniBVS2NYh5aC8Z46af0kNp7subTu0ZkKBusheYHnHg4mPuYSs9(tBcyIQ4vm(EJMOh3MdkHt0QWtuiafTZruufZXV3qkAhnhZ83HslZbYOsoNzIMayJ2s0g94GB02J3OTgWrBeIJMo)w31IucLrct36KLHG1bGgPPcuDxLcGaPvI0o5u0pjiXlvQKx(sPuusir5aGCQaVQAHEvD24XUctiDenDUqEnuGAOcyovPjt9JDqZ0rzS8sWQuj0kwbcoIPYG8kZ0To2dw9A7eO0najVUNC(KcuQszUHXGunGqQguivdmK2bGMQEut9SkXIswdp3NwEWpT9KFo3h9tNF2pn7WFKo9NuFcOdnrIPcEhCQ4kbw1kJqC6qwvJX052yQU7vQQ1DaOy0miykwa7glW1giKPURWzso7UMdnJDe2mAS9p32(qBYsxG0oFbUghNdDCsFZeD0euVyazIe0VJeu3JdG3MqChoAht71GFL6b0Xkr0XQ9dARXEBT1ng79CJD5JAk34UoP9QlwVEuG96)x5Ti4VOF(4KpOBOOBC073o619YNHZQ1A7QSR3P5adRXk5CBLu3Z1Mrmb7dvSwP(7KR(6AnvvuUXkkJxq)2lq(swG8c4WywPRFG7iwRaDzvlTC9NcVS1hFzBmaZ22xPB7EMU710PQFcEqZwS(XkXSyKlahS6EdIcVzaExSobfAn69ZSE)wOBWTmAvvk5gdsTgL85wjR7zdQhQAVaXQ23L0GNa0Q14MCoDtkFUTmRwX3S6TY3dlNhK23vOgCSTFaKTVpElgxHlbxbrtsjpc5BNfAbJLpvuX8oaOH7PaoCpYN(BPnPmE4Q4zoFoae33hFwlTh(ENGjUg)8ZPFo1lw(MvZ9AlnJR2Rn9br2umZTXGM7zf1CFN8WogCZTG5DhW5ECXnn((9CFFOlAw8JkrW)VHaRlmY62cO1fcBDBo462s01TZHxxJj)52Kh6dMPuLkyURm31Pe9DnweNBlcOp96CTT4fUZcBCoaN3Jl37(Qq8MMb5nnfFEpoHNi9WODtfWDJeE3CrDvA2qbfuAKZihReyFziqVbWZVLrLKe3kcwvLJD3c8nvk8MqQDCivOpiY8n0vZvuEkdX0XXhBkC(ECcVj(Oj(Oj(4LB8riy0bytiDmqkECXE64aNnh9FpoX3e60e6utOtyOa(uHfWaGb8rIgWfQG6bhWnhpGReqGRcrGfDMm5S655SUdeOpebdxLFEcVtig8XLPOJt01sqd(4gdMSDMSDMnkCPg0nj9XwtDFrkb328qWc4mvYHOsB9Ej3jhI1SqDmdhp5J1ZwcuwfchgUm6FMoWidn0UKvuSi9VHx75792Zd)lHr4xWrSr(0)h]]
)
spec:RegisterPack(
    "Assassination (wowsims.com)",
    20261209000,
    [[Hekili:TZv6UToUv4Nf)hvlmx4eNL7gIdWu0Tzq7Tfnt)RvOTOTvTSKHKCUtamYZEjf1cjnpulw2r(wodMboC5CoKNnUPVPJN(BtFYfLGN(TBU(Mpo(MR)Y1xF90NsEDlE6tBrZxJws(raAd5))ZXXO4yVauIxyWBpp87HFp2Bt8O5HBSPn(v)qKlLGZ255N8lbtNPK2XBXZN(0)(F(x)p)5VI4j50Nw556Iz9dhpxph)6BpNSc)2ZzLD1IWi8l4O3E2fVaTZp5TN)5)1F)TNjft(LeD25DfvkIVkkC5o8vUBJVcT1p(QSUoI8hJ(VXHb2FGWKiuqSpzy4s(DiLPEXV9mY1nm4pq(XA8RXJE75)ekb9vfcZW)XV8BeISkjzB8xV6QLEjR2nJk)xj1uBcnjYm6UzZU9UpFJ7IfFzezsnkCHNpzUhnNk6XJ2gHjDEgkzYmFKl2zH)UOOxF7xpO(FAYvKFVb76LKoQ)WUySt4IfolN7ozS6oeNGr(jReB6h8wmzWSDlwmkR6r72AfJts8cwgtkdfL44f4KvzbHNGFbfFaFPeBfJkRdc)EGv2FSDEYdtkiAwxDwjsYujmmatMX2upcv0CvKAfkjbh5mFxumUMKJVlkijRKuM2MHnx3bioPzoBdpuDwF6xsbfSGstIlaoi27fSJxcEtCB4JcYOGzR9MVMspIb0sCYO5OyAV5BXCKVVd7pD89It(anm0KniVGeY)5G)9THmnNaNzf7GI2q885OgAZSDXROnF4WHG2Vwc0I1hNWT4aCKvIhH9xBVFOqBEbf4rAdXkZXfTHeU0kb5Jdsg5TH49(c2nJkJWbOz(yxRHdYAWYvHXj(VsyDK3ACE97hYK5rlrrrHj4SzAxCQpyEHexBYCq8JFYM8pwup4qIELmZqcosIiqi)d3BZp8Z64hweoFxmttoC4a4rBLJYb6hMGsL1aPHYUTcckJthA3r0AdunZSxb9SaAkDGT81r(HporQ(5evHTLM5dRkMoGgSLsDSV3CcrdCDCj)itIybwfRjt3(WKBSl562iVqhXgANAr(4KXetYYbSOrfJlatha2utMhg67sAGmXYAGn38BMshA6nR6tZS7KBpttVc2NKeMBrrSCQmNOmbGj15gLfZHzfhHrUVYByQspnaEMxS3cP2pOZI1k335Kw5mZpm09GoYvLCV4xUXb9tOYSEwym8WKplgkkLbol2f9QcVCn8BiyvwP6zHYjrbQpt1XvTdYIULtCwNK4Cz)yCdOxwe92lJgZvU9EojtQXDVqBRxDRJMcJxmz1rrRjUvAuV12Bvk7aLIalm5OPnz5DbRZs1KLCBwyyIZ6aVfexqsLpo5(9q1Chyn3cwZnkQjp)jympEhl6Qrg0hewrHIAiLBLJ3fHxJYnAhOO0slRSsLJ9GCjJD6AxXorLzBgQRwweb5Qik89QLlT0Qq(KRopJP8aWDhlbHTDfs5cVLRsCYZivfFSTbeFXYC9IzAf(eYF5AbBDjoKA1ZPdV)ARw5ozvOF93fGJjlBNm(YesOizgJL(UXs9YDQEIxJyY0BawfwGz(4tevudJALKtH93qyBtoJk(6kiABCfmM19DZAvXa761MzCkeDkODSJMC6bJgJlEp3fNxxRAhdAf79WgtAmw4pmMwAG3sR4wAeBSI77wX6suPikywQk(A4swPmSPXpW2w0tq7mXjE82mX24(2ZDFRkjuBnAYoT(XJVZyd07TbsBQcTVkYRu)CIvpDTMORvegl8EUfo9DXK4JDsWQmZhYF6IJVV42JDXOKvoBqrRlolz1cex3V5EsBe(7sflh9y60S74KR8SKMkpE9BLU2B(htaNPgxP5ModbRR4cVfQsWW5W(OQlfxC54pAdQ4yDJvIz5bxcooAEMwuxhORbYOw73Q1YioqAXhNCNrl2Z1Ir72MqAT4ZMk)EqtpP14T(PVkWI3VvwTRWKy2rRqlR4kDFK(mwYc3NXn6lSKERUPpmo6JqXjjKSHp8dt(OnPcnzOUysEzxScGf(OV7JJJjIlE(ogjZNVmEh9BVdXJJqWjr7lV6A1l)ISx296Frwdgkow)bYHWyT33T2lFDCQ2GJkd6j3VppzXgsOn6xrqXZagyfb0iJN0h1yP50lEXZXrinVowUMK9eo)XWxZs3rlZ(yheQWCxFxaUNLgRWoK03ehqf3j(gKNHMVoobnZgQ93wmdx4AZuIQx3M9poopWNDJvX32qmoIQjOXlrU44d(4gYxPRaBZlm3gCYTN6OHgV6(UxT4dHp1Zg4tTOutk(voKvi3(Xsl3U05PoFPnpqsnd0dqoyb9jRa9HxCZyoJjzYL3lUYl7OzjKxewZL6UulzLzCkcCZPO3Tf6B8YOY75Q8C1k7UEz(9cX0CcW)oDjMQx)b0hw2WtAEX9vq8YH7q1nJUDHFkRQ8HcBpeN6m67h0UZwGxf(P7VGUhiBaFDL2VmQXkb0hDG6Weao0TlsJOOQp(tvERpmboSGjT4fqmY8DqvXY7oHHn60aEfBi0eWZeWZeWZeWRQ9bm4h1L(XTfgtSqtSW3HyHwG4gc0HW8zIrQUTPXDotQWWbv8I)KJu0hRkW9HI5EXdQQHdS74ua1PdpCZyw2K9vaync(oMKp9(KpXEbEXuCSI7mvZNUfVlJIVzB5ZI06h2mwstoM0wM0wVhPTmrr71rrhrPghk0nH3yh8umMCV(75vTV2(Q9NE7xN(0l4ikOjkb2MuCZlMIjNscmPOVLc(NzjXN(hZXyssrCmA6tZJ8iHd9qtFQlht1yqnnH8VpLbjNQKxUhHdTYs5NbFK8IE1GwOiMts483Uby6PaujBgdKXIsklUfIf8anzdzJcmQKYQ7Q5Khhiu2mgFi6vsz79nGTEfytzZ5SNmUwsz(hRjZPLlbyLntcuqaoX4taAzkcyYZhrKWK2Zpl1ZY2c6YvsEz4ZKfmWHHLVYHdim7laIjdO(eceCKaOzLyl5rIGMa7xcyFrAHqt6eZ4Rbvdd1cHMvoo7sm0SuHLv40NsFpUulD6GOUrpzsPK6w9(gBc0BQ41f(EJ9Mh3I2lbFZQqFti43SZXFtfZXV3aWzhnhZ8dHYiZbjNsoNzIMa0C2sS584aNZ2JoNTgEoBe(CMo)kVCeOqeLqmKW0TozziyDay3zQav3fTaiqALiTtof9tcQ6sLk510ukfLesuoaiNkqLQwOkvNnESRWeshrtNlQ7sSkbfuLMm1p2bnthLXYlQs3A7oyfDhbFLxswoFsbpuPSMW4YPgG5udYCQbAo7aGevpsIEwLyrjRHNfslpmK2EAiN7JdPZppKMDGisNisQpb4ohezQG3bNkUsWg9DeTrngtNzJPBK3SvBZ5dOy0miykwa7glW8Yczj7kSxKZUR5WvyhHxHgB)ZTTp0jYQlqANV4sJJZHooPVJGoAcQxmGmrc63rcKpQdW76GZMqChoAht71GPJ6b5Wkr5WQ9dARXEBT1ng79CJDORbRoP9Ql(NEuaG6)x5Ti4VOF(4KpOBOOBC073o6198CHZQ1A7QSRwP5GLQXk5CBLu33maJyc2hQyTs93jx911AQQOCJvugVG(TxqDVzfoCxv66h4oI1kqCv1slx)PqUA9XC1gd6QT9LR2UNU6EnDQ6NLg0SfRFSsmlg5cWbRU3GOW91Z7I1jiZQrVFU17q3GBz0QQuYng4wnk5ZTsw(kj5tmQh(wVaXV13L0GNaeC14MCoDtkc8Lz1k(ErVvZJEv7B6td2U2pa313hVfJRWLGRGOjPKhrDFb1LpttX8oaie7PaIypYNDBPnPmgXQ4jgFoaj23hFwlTh(ENGtSg)8ZPFo1lg6rKxAgxTxB6dISP4iBJbs2ZksY(o5HDmyjBbZ7oWK94IBA8975((qx0S4h0HG)FdbBwy0MTfWnleEZ2CaNTLioBNd5Sgt(ZTjV8vUMBYxQsfm3vM76uIiTglIZTfb4NVuM2w8c3zHnohaw7XL7DFvOatZGbMMIzThNWtKEyeGPciGrcdyUOUknBOGcknYzKJvcSVmeqWa453YOssIBfbRQYXUBbdMkfEti1ooKQ8D1NhsnFdD1CfLNYqmDC8XMcXThNWBIpAIpAIpE5gFecbCa2eshdUGhxSNooWzZre3Jt8nHonHo1e6egECpv4Jlaa5EKiKBHkOEqKBZXi3kbj3QqjxrNjtoR(EolqG(qeGyv(5j8oHIUhxMIoorxlbs3JBmyY2zY2z2OWLAq3K0hBn19fPeWxZdbla0wjhIuR17LCNCi(Rc1XmSTKpwpBjqzviCy4YiIz6aJm0q7swrXNZ)gETNV3Bpp8VegHFbhXg5t)F]]
)
spec:RegisterPack(
    "Subtlety (wowsims.com)",
    20261209000,
    [[Hekili:TZv6UToUv4Nf)hvlmx4eNL7gIdql62mO92IMP)1k0w0XASSKHKCUtam8ZEjf1cjnpulw2r(wodMboC5CoKNnUPVPJN(RtFYfLGN(TBU(Mpo(MR)Y1xF90NsEBdE6tBqZxHEH8Ja0AY))PTZs8XjVT)5HFp87XERJhnpCTnTDV5hICP0A2wp)KFoy6mLKnEdE(0N(p)R)2)9V814mQn9PLEUUywxWXZb5Zx3)CYs8(NZk7QfHr4xXr7F2fVaT1pz)Z)X)9)y)ZKI3)mhj26DfLTXxff(Yw8vUBIVcTXp(QSEnI8hJ(T4Wa7pqOFeki2Ni3UKFhs5Nx8(NrUUHb)bYpwHFlE0(N)ZOe0xvihd)N)8VsiYYKKnXF9QREXlz52zur)kPMAtOjrCr3nB2T395BCxS4lJiZIrHl88jZZO5jEHbXJ2eHjDEgkzYmFKl2zH)2OO32)lhu)pn5kYVxJD9sq0Q(W2ySt4IfoVm3DYy1DiobJ8twk20p4TyYGzBxSyuw1J2UXkgNK4f8smPmuuIJxGtwLfeEc(vu8b8LsSLmQSki87bwz)XM5jpmPGOzD1zPijtLWWamzgBD9iurZvrQLOKeCKZ8TrX4Aso(UOGKSsszABg2CDhG4KM5Sj8q1z9PFjfuWcknjUa4GyVxXoEj41XTHpkiJcMTYB(kk9igqVGtgnhft7nFlMJ89Dy)PJVxCYhOHCMSg5fKq(ph8VVjKP5e4mRyhu0AItph1qRNTnEjT5dhoe0(1sGwS(4eUbhGJSs8iS)A7DdfAZROapsBiwzoUO1KqJwjiFCqYiV1eV3xXUzuzeoanZh7AnCqwdEzzyCI)Bewh5TcNx)UHmzE0lOOOWeC2mTlo1hmVqIRnzoi(Xpzt(hlQhCirVsMziXfjreiK)H7T5h(zD8dlcNVnMPjhoCa8OTYr5a9dtqPYAG0qz7gbbLXPdT7iATbQMz2PGEwanLoWE5Tr(HporQ(5evHTLM5dRkMoGgSLsDSV3CcrdCDCj)itIybwfRjt3(WKBSl56MiVqhXgANAr(4KXetYYbSOrfJlatha2utMhg67sAGmXYAGn38BMshA6nR6tZS7KBpttVc2NKeMBqrSCQmNOmbGj15gLfZHzfhHrUVXByQspnaEMxS3cP2pOZI1k335Kw5mZpm09GoYvLCV4xUXb9tOYSEwym8WKplgkkLbol2g9McVCn8BiyvwP6zHYjrbQpt1XvTdYIULtCwNK4Cz)yCdOxwe92RJgZvU9oojtQXDVqBRxDRJMcJxmz1rrRiUvAuV12Bvk7aLIalm5OPnz5DbRYs1KLCBwyyIZQaVfexqsLpo5(Dq1Chyn3cwZnkQjp)jympEhl6Qrg0hewrHIAiLBLJ3gHxHYnAhOO0slRSsLJ9GCjJD6AxXorLzBgQRwweb5Qik8DQLlT0Qq(KRopJP8aWDllbHTDfs5cVxwM4KNrQk(yBdi(IL56fZ0k8jK)Y1c26sCi1QNthE)1wTYDYQq)6Vnahtw2oz8LjKqrYmgl9DJL6L7u9eVgXKP3aSkSaZ8XNiQOgg1kjNc7VHW2MCgv81vq024kymR77M1QIb21RnZ4ui6uq7yhn50dgngx8EUloVUw1og0k27GnM0ySWFymT0aVLwXT0i2yf33TI1LOsruWSuv81WLSszytJFGTTONG2zIt84TzITX9TN7(wvsO2A0KDA9JhFNXgO3BdK2ufAFvKxP(5eRE6AnrxRimw49ClC67IjXh7KGvzMpK)0fhFFXTh7IrjlDwJIwvCwYQfiUUFZ9K2i83Lkwo6X0Pz3Xjx5zjnvE863kDT38pMaotnUsZnDgcwxXfEluLGHZH9rvxkU4YXF0guXX6gReZYdUeCC08mTOUoqxdKrT2VvRLrCG0Ipo5oJwSNRfJ2UjH0AXNnv(9GMEsRXB8tFvGfVFRSAxIjXSJwIEPIR09r6ZyjlCFg3OVWs6T6M(W4OpcfNKqYg(Wpm5J2Kk0KH6Ij5LDXkaw4J(UpooMiU45BzKmF(Y4D0V9oepocbNeTV8QRvV8lYEz3P)fznyO4y9hihcJ1EF3AV81XPAdoQmONC)U8KfRjH2OFfbfpdyGveqJmEsFuJLMtV6fphhH086y5As2t48hdFnlDhTm7JDqOcZD9Db4EwASc7qsFtCavCN4BqEgA(Q4e0mBO2FBXmCHRntjQEDB2)448aF2nwfFBdX4iQMGgVe5IJp4JBiFLUcSnVWCBWj3EQJgA8Q77E1Ipe(upBGp1IsnP4x5qwHC7hlTC7sNN68L28aj1mqpa5Gf0NSc0hEXnJ5mMKjxEV4kVSJMLqErynxQ7sTKvMXPiWnNIE7gOVXlJkVNRYZvRS76L53letZja)70LyQE9hqFyzdpP5f3vbXlhUdv3m62f(PSQYhkS9qCQZOVBq7oBbEv4NU)c6EGSb81vA)YOgReqF0bQdta4q3UinIIQ(4pv5T(We4WcM0IxaXiZ3bvflV7eg2Otd4vSHqtaptaptaptaVQ2hWGFux6h3wymXcnXcFhIfAbIBiqhcZNjgP62Mg35mPcdhuXl(tosrFSQa3hkM7fpOQgoWUJtbuNo8WnJzzt2vbG1i47ys(07t(e7f4ftXXkUZunF6w8Umk(MTLplsRFyZyjn5ysBzsB9EK2YefTxhfDeLACOq3eEJDWtXyY96VNx1(A7Q2FA)Vm9PxXruqtucDnP4MxmfeoLeysrFlfOpZsIp9pLJXKKI4y00NMh5rch6HM(uxoMQXGAAc5FFkdsovjVCpchALLYpd(i5f9QbTqrmNKW5VDdW0tbOs2mgiJfLuwClel4bAYgYgfyujLv3vZjpoqOSzm(q0RKY27BaB9kWMYMZzpzCTKY8pwtMtlxcWkBMeOGaCIXNa0YueWKNpIiHjTNFwQNLTf0LRK8YWNjlyGdd3ELdhqy2xaetgq9jei4ibqZkXwYJebnb2VeW(I0cHM0jMXxdQggQfcnRCC2LyOzPclRWPpL(ECPw60brDJEYKsj1T69n2eO3uXRl89g7npUfTxc(MvH(MqWVzNJ)MkMJFVbGZoAoM5hcLrMdsoLCoZenbO5SLyZ5XboNThDoBn8C2i85mD(vE5iqHikHyiHPBDYYqW6aWUZubQUlAbqG0krANCk6Neu1LkvYRPPukkjKOCaqovGkvTqvQoB8yxHjKoIMoxu3LyvckOknzQFSdAMokJLxuLU12DWk6oc(kVKSC(KcEOsznHXLtnaZPgK5ud0C2bajQEKe9SkXIswdplKwEyiT90qo3hhsNFEin7arKorKuFcWDoiYubVdovCLGn67iAJAmMoZgt3iVzR2MZhqXOzqWuSa2nwG5LfYs2vyViNDxZHRWocVcn2(NBBFOtKvxG0oFXLghNdDCsFhbD0euVyazIe0VJeiFuhG31bNnH4oC0oM2Pbth1dYHvIYHv7h0wJ92ARBm275g7qxdwDs7vx8p9Oaa1)VYBrWFr)8XjFq3qr34O3VD0R755cNvR12vzxTsZblvJvY52kPUVzagXeSpuXAL6VtU6RR1uvr5gROmEb9BVG6EZkC4UQ01pWDeRvG4QQLwU(tHC16J5Qng0vB7lxTDpD1DA6u1plnOzlw)yLywmYfGdwDVbrH7RN3fRtqMvJE)CR3HUb3YOvvPKBmWTAuYNBLS8vsYNyup8TEbIFRVlPbpbi4QXn5C6Mue4lZQv89IERMh9Q230NgSDTFaURVpElgxHlbxbrtsjpI6(cQlFMMI5Daqi2tbeXEKp72sBszmIvXtm(CasSVp(SwAp89obNyn(5Nt)CQxm0JiV0mUAV20heztXr2gdKSNvKK9DYd7yWs2cM3DGj7Xf30473Z99HUOzXpOdb))gc2SWOnBlGBwi8MT5aoBlrC2ohYznM8NBtE5RCn3KVuLkyURm31PerAnweNBlcWpFPmTT4fUZcBCoaS2Jl37UQqbMMbdmnfZApoHNi9WiatfqaJegWCrDvA2qbfuAKZihReyFziGGbWZVLrLKe3kcwvLJD3cgmvk8MqQDCiv57QppKA(g6Q5kkpLHy644JnfIBpoH3eF0eF0eF8Yn(iec4aSjKogCbpUypDCGZMJiUhN4BcDAcDQj0jm84EQWhxaaY9iri3cvq9Gi3MJrUvcsUvHsUIotMCw99CwGa9HiaXQ8Zt4DcfDpUmfDCIUwcKUh3yWKTZKTZSrHl1GUjPp2AQ7lsjGVMhcwaOTsoePwR3l5o5q8xfQJzyBjFSE2sGYQq4WWLreZ0bgzOH2MSKIpN)D8kpFV9pp8VggHFfhXg5t)Fd]]
)

-- (1.0.0 settings) each priority's stable id: the store keeps its setting values under it, so a renamed pack keeps
-- them. Hand-written, never changed.
spec:RegisterPackIDs({
    ["Combat (wowsims.com)"] = "rogue-combat-wowsims",
    ["Assassination (wowsims.com)"] = "rogue-assassination-wowsims",
    ["Subtlety (wowsims.com)"] = "rogue-subtlety-wowsims",
})
