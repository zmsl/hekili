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
    desc = L["Opens the fight with {spell:8676} from {spell:1784}, and uses {spell:1856} to set up another {spell:8676}. Does nothing with Use {spell:1856} for Damage off."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "ambush",
    advanced = true,
}, "combat", "assassination", "subtlety")
spec:RegisterSetting("use_vanish_for_damage", true, {
    type = "toggle",
    name = L["Use {spell:1856} for Damage"],
    desc = L["Recommends {spell:1856} during the fight for its damage, then {spell:703} from the {spell:1784} it gives. Off: neither."],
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
    20261129000,
    [[Hekili:TZ16okoow4Nf(twIMwCPU0tpTQus79DgTBVRwM9VemedKLqck2u9usiE2x74CXoyNBeGqTwJMwuXXNZX(8Do(A(MoE6VoDIdadN(Thg9WNhp(HFA0OrtNGFFhC6KDGfBaRi)WhSL8V)XGTZb4JZ6)9GVJC3IgSiyRj9TE3la4qL089UE4F2F6CPcfTdUy6K)9)8V(F(ZFDrKSMozTRJdKvbiAHcD81JZWRHhNf)SHldcHVbdpoZbUeS3J86)()1F)4mYJpolva7DhsviAyyWQ9WHo7qdb78qdJRZaYFm4)Ic8n)er6HaFKhXIDi)oGQnx0XzahNa)Fh5hBGVJgCC2FcGbFvIv0)F8Z)kriRX4DOVoC4kx869ZPg(WCVQjrMetdmF0YrJGpTCXxECaP)lmyPRhP)fSa7g4JgSleY6ESM7bCG2l92hg((XF5KY)bRHKFVf64Ib0I(0Ee0oy5s7vlCSglVcime4Hxl(QFYDPvV57xUCqCXd2VZabXyx)viYZaHyBxF74ctfSf8na6e9sf2AMu24h8DFJ4)y3c8lwPcnUQ2RffjXczpbHd8HnrWCvxHWjVM9UGt7WQU8ZKGevSa45zZ(tBpxe(t0OhRTaxFm5)TH)2UaeKQRursTc2JTbHBjOyoPb2oFpAn917l8(Vb8DrRTjilBhWwsuQHqXSQzhSd6ddnOE)aIftmbsefbnb9XV8SjVEcDj6hNVhFzWI9iwpdvqREFGxWRwSAniUkeKocZlQvGWWaIO4QC)EfyDL0UKB8g9CGri2yTrqScThMCo1b3VFVyZpPIr(6dseNHIx90EIKYP9eMgxG2AMvJ8CxqeQVJTd5hXwel0vSesIbcCd9I1dMzADxOBGT4lAAGD3cF1ACn7(yTlLDjXfZ6r(a0HqYHUdeYsZgbOJvpZKtarlcc8Ci)k5XHqGZ7cYzUxqGJ9Y9HVlPZnrO859JfDFLfze1yfEob8wDLwKwtBpcLXAvgPvlr4SkLtZz1JPnf1YG0b)2GXCp38aNLL7LBFJ2KlCVMYuO9cdrWWneSvbU3kdzZLt7KoZMiqdvDQ8AcTg4VH5V6JbEKGUbZdcW2B8DxsIKif(Q1ZhuvYtkl5rLL8GKsG(G5Eqht5zbSE0inTZlwFzefV0fmwrJIcRsW8W9HWnGeiCpjpndNf)0yuBwwxhsBNobeODyw63(fvkl)q(IiiHdYTRcLvQ9LV44SRVMVb4SNL000SeRCP7Q1y7KK0LPhttfMV4ZCCrmVc)iu)0iHOQCAic1Z5dFEKX5fNb927drKPcsAFXgPQqqnyPRdwQ2iPY74lWmz(nfOcdLJdYpSuAjmPLjoj4V(QXMCGk(YsfAtcf0W6UoSwwoW2EMA6GcXGcAfBPoNoqRrhI3XdX591YwBsHM9b1GPcaleB)Cb4nef3qqSgf31rXfnqLKSGXdvXxc3GvstBQJdmnfJekSN4c3ERNzRdF74HVLniutbnS(dRXJFsJb68yGOxvI3xM4L6FUWUN22t02ocncVJJWPxFaSh0gdLbZ7ZV7IJF2Ox8Ej7ab412BbHBs3lz5gex1F4zY7i83zowo5X8PXNWj3ZJh0u62R)4H(kpGAoOg3ttGo9vww6H2kuKaW506iRkPNL34pBQ0XXQg7j6PhCpe4uWTzHg6O6yG0U1UTBnlJJkV4RwpP9IDCVy4(DyYBlCTEspV1ODAfTZdGXWWKXVsoL01qso7W1GvLCKUVsILtgHiwB0lIg9uDdxbXdO3ldBCazbFWxS(SjPGcgH6UzWlZ0zaS0d8Dpicrmx4I9mrM0FPJo62rhIBhHqqsHxgPrYN(fzTShk(sk1RVyB9duaHgT31r7liAYokPVKf4idpBDPVZEzqJ3CrlGKoq1xxtUxj(gB(XiUXOOTjMD)UfkqFUD3bHAzGv2mUKpAXZhKh29uAh2wYek8YIkeq1Zbl2GWG5uRw1eZKphSpoXoQ3ggITgxgcgsDe0uFahikDEUj6ozsRcQn5HjqqRh1JW19d7wTMmYG372iCO7gOYX1EHBd3e)kbY99eKI3Es7878o)SfSE6hEtsUY0mrCRULSyvfFQnAxEh3LN4wzNdjl0vifGTp83OtzYqoAqzYHl5SEpuIWZAU9L)A0P)(dXfL0uyZj28YoFDZd9A26E5DH)4Z3rNrHPIyDP43ChDH8xQN80ekcOBwMgrtT48pLfT(IL60c6v9FhKJmzjefpBOlzAJwnHx6kI0j80j80j80j8kBDa9(Oo1pULWOZfQZfEdYfAK6ue2ffd57IYRwFHGHI3uoXLPLUNCcqfDU2oFUwKRVlcdd53XTKUBX9Uo9ZNLlTvCbFutqNRZrNLwNL(wKLwNfTtNfDavACKmLfpyVOJMVWqu5XAhkpE64VmDYBWqknFLJj4O0IfIsyC5myYJ(weL0fpi(0)qcROrEeNIMozrOljDOly6K2SnvHg1um5)MetICYSxU7dbTWm7Nr4z8ME5KnMilPr083EOIQJJg0QNkpL)0OQ9XAOw3u2rR(A2npZQrv(t5uEMqv6JZSO80Xgd9zZO0W84pIYEwb(JrBvcipbT3geYgv)FwzJ90lYcpdSnDs0DolYBOY7e)(u18JkvZ1HR2YmQ4hYz)eZ7lveVXmbbZpD4fXZJTom8MK7m0TMI3oV5YLsPz0(2FQf6Bfy)njDx3w6FRf7Sgpsr(aocHtm6j2WeigovmdxKgQ6iiz0zHufkH1YsNvrLznUidQQJXOWGk0Is7hQd5Sfzv5hckZkYeKODOqCYiWKkXGjTw7HFLg1vOr9f5hruPhkLo6KczQEWdnJnvXQgDuPtOrQsjbzfzd5hHmXgIiToreqb8bxbecxbmcxbucxlqGDfZGDxvlw0YQ5c)A4k)A6s)U2R9R1x8x9w9xUL)fftKF6CjXe5uQq0bNlUusUR0i1lhl3PbtxBWuvN8DzJ)RWXuqJG5yvGBmuogTWiMTfNFXH7Qpnz1s8KLg7FTX(5xCuvsK26t0uh4CAGt0ze2sDqDIgKotqNotWd5x4VYn2LdtiU0NcBthkGlXkMCTkLDTkpoOPG9MI11G9ooyx1PUuLH9QkV7DweV3)xfTieVuC)XfVrxttxhO3Td0R6E7QEuTgJRyDxnGK(0OKRnkPQh3ltyc4dzQwQ)7I7(ABpvzsU2okDuq3okOQNYchF)L74h42I1sy6p5wlx9Pu9x156VAt2Fn9A61S7P3HcQu53bhv9w5UsE6aSUEaw(ttuvaMaVaYhI1kmcO2VFT97Qob3SSvL5KRnHbQDYxBNCb3WSsOnW7qEd8Mmm4fG5a1HjxZWKSlMjd1kEhiFi)5WYfbv4fCRaofSBqQG3MOfDOW9qOGiKmxervV6Qz8t40k8PcCHVoPzWR8utOKlo71GBcVnHFgfUp6Tc9eQdzVMHS0plev3o6myS4e)uXEH1L(cvYFHDccm8gfGDouyyQYVuCyOo28AhBQ6mDf)G5lDas1uCy7XXHAWX1gCK)CatahzR5w9N621Gce1iIRnIq53xtS3w8uGzb(xdgs88M99HY4HH6red1LKeppJNy9Q5GHsiHHCSWWD157yQkPGuqEUJ9rXBPIkgue53WSs5m3sswvwGD7shdLA86uQTCk18hGCsk1KfZuT5EDrtX0Y5hRlNkEEgVo)Oo)Oo)49B(rvFnXkwesltVxNxUNwoXz9PGXZZ81Po1Poli1zd4JXYiKrruJo5Cxp5SsAwqKlcLE5WVre245LsSLZO3qoB88Ad6066066zeFVM0fhDvxPHVaPClyskyb22bxDsbu8E0IRoT(rYJfrgFC56z7aCCbc76ljfEi2213oPwywtdShVMYmF)n4gxp3JZ6)xccHVbdzT8P)V]]
)
spec:RegisterPack(
    "Assassination (wowsims.com)",
    20261129000,
    [[Hekili:TZ1ApoUTv0Fl(lQwid8J5XMDxmAasrBttq72I40VAzAlABvllzispBgad)BVKI6bPgs9YY2YtjkAWSIsxEjVN7Hp9z64P)(0joamC63UF09FA847)YOrJMob)2o40j7al2awr(dFWwY)9Nqiac56dWUb(hN1)7bFh5UfnyrWwt6l)MxaWHAW57D9W)I)05sTnAhCX0j)2)6N)p)1Vc4n50jRDDCGSVdIwuCn(1JZWRHhNf)SHldcHVcdpoZbUeS3dFC2p9V)hhNrEm5VYzN9UdPEbAyyWQ9WHo7qdb78qdJ)0bK)XG)lkW38osLec8rEKMHd5VdOvQl64mGJtG)FI8hBGVHgCC2FbGbFvIZ0)F(l)oXiRX4DOVoC4kx869ZP()WCVQjXMeFgmF0YrJGpUCXNFyaPtnmyPRhPVhSG66Ob7cHKpEoaBn3d4aTx6Tpm8TJ)67k)hSgs(7TqhxCuR(U9iODWYL2Rw4ynw(hGWqGhET4REN7sREZ3VC5G4IhSFNbcIXU(RqKNbcX2U(2XfMAyl4Ra07QxQXwZSYg)GV7Be)p2Ta)SvQrJ)u71IMK4HSNGWb(WMyyUpxHXjVM9UG33HvD7NzbjvXcGNNn7FA75IW3rZSS2cC9XK)Vn8p2fGG06k1KuVG9yBq4wcyMZAGTZ3JwtF9(cV)RaFx0ABcYY2bSLKbBium7ZSd2b9HHg0OFaXJjUajXIGMG(4NFYKVEwbcddWW7wgSypI1x0VxbMSeNrEnA0ZbgbZIRncmtWjy259rL(97XEP0pmkaDqI5mu8QuNE1Bd8cEXkx5lcqytJZqBnZRrEUlig13X2H8hXEelFtSes2mbJGE26EZSADxOBGT4lAAGD3cFXACn7(yTlLDjXfZ6r(a0Hqi(2bczCJra64QN5YjGOfbbEoK)k5XHqGZBc2zUxqGJ9Y9HVjPZnXO8K1XMUVYImIAScpNaERELwuTM2EekJ1Qms)SeJZ(OC1C23XQnfFLbPd(1bJ5EU5bopl3l3(oTjx6EnTPq7fgIGHBiyRccVvgYMJtdTg4VH1l2hd8iPcdMheGT347UKGVjf(I1thuvYJkl5bLLCVKsG(G5Eqht55MwpyKsg8S1NhrJIDbNv0POb7eKiCFiCdiby1tYtZI(XpnglLXf6qA70XYH2HzKI9lQuwwB(Iib8dY9RcTvQ)LV4yoVxY3aC2ZOYmnlXlx6UAn2oH6SS6X0uH7l(mhxelQWpUXxgjG1ZvdrOEUy4tJmAu6KrA81BVperMvfP9f7KQyB0GLUoyPAJVjVJVa3Kf3uogKk8c)GfPLWSwM5KG)6RgBYbQ4ll1OnjvqdR76WAzCGT98N0jfIjf0pSL6C6aTgDkEhpfNpwlBfdf62hudMkaSq89tfG3quCdbXAuCxhfx0avsybJhQIVeUbRKsBQZdmnfZekSN4m3ERNBRtF74PVLniutbnS(dRXJFuJb68yGOxvs0xM5LgFoZHN2os02bcncVJJWPNep2dAJHYG5953DXXpz0lEVKDGa8A7TGWnP7LSChI7ZV)jY7i8VZcSC2JftJp3rUNhpOP0Tx)Hd9vEwVCqnUNMaD6RSS0JsvOibGZ7)gzFs6jSn(tMkdCSpJ9e90dUfsCk4IHqtDuDmq6WA3oSMX4Okk(I1J6OyhpkgUFhM82cx2M0ZBnANwr78aymmmz8RKtjDnKWzhUgSQKJ09fsUCYieX1g9oDrpv3Wvq8a6TLWghqwWh8zRpzskOGrOUzg8YmDgal9aF3dIqe3fUypZKj9x6SJUD2H42riKKu4veAK8PFrwl7HIV6q96l2w)aLqOr7DD0(csnzhr6lzboYWZwN7Bsxg04vx0ciPdu9LOK7vIVhLFmYBmkABIzxvAHc0NB3nqQwgyLnJl5Jw80b5PDpM2HTLmHcVSScbu9CWInimyo1RvnXm5Zb7JtUJ6THH4RXLHGH0abL6d4arPZZnPUtM0Qq1M8WeiO1d6r46(PDRwtgzW7nBeo0Ddu54ApZTHBI3D)C3Y)u82J6GFNp4NTG13)ByjHRmLjIB1TKfRQ4xTIoK3Xd5jHv25qYsDfOaS9H)bDktgYrdkjhoNZ69qjgpR52x(RrN(7pexustHnNyZZ781np0RzR7Lpe(JpDdDgfMkY1LIFZD0fYFPEYPjuKq3mMgrxTy(NYYwF2snTGEv)3aCKjlHO4zdDoPnAvcV0vePj80eEAcpnHxzRdO3h1P(XTegnxOMl8kWfAKgue2ffd57IYlwFMGHI3uoXLPLUNCcqfnxBNNRf567IWWq(DClP7wCVRt)5ZYrBfxWhvc6CDoAwAnl91GLwZI2PzrhqTgNEnzXd2l6O5lmfvEU2HYZNo(RtN8kmKQyw5uAnQctHOcYwohM8OVfP8BXdIp9pNiWyKhXvrtNSi0Lqh6cMoPnBtvOrnft(FtI1Jnz(l39HGwyM)Z0omExVCD7suWXi183UVIvhNIIvVQ89srgTAFOgvRBQqJv)A2nViLrR8hZv5zgvzmoZJYRSzm0Nnt5aZJ)iv2tkWFmXKsa5ju7TH2MrR)pPSXEzK2SSwC8dNoj6YSrdZe37hRiqG5ccUFkVV4bLwhbrtYL55ARiAN2KSsvamAF7NBH(wbXsts311vT0AXoRVOipLt(0etEI9lbzutLoQrRGXJQy4itMjKwHs04R0r7RSgRf5qvDOgfouHEuA)qDKYSiVk)iszErMHe9dfMtMWIujLfP1Ap8RaOUgnQVOQdtMjEBsHmvp3HsytR48drMurrc5MyVFbAKwbIKwbQKwbYKwliQBfRQBxupw0ZQ5IHA4QHA6YHU0RhQ1xqu9wruULefLtOCMCIvQq2bxiUuHF7kQ8BAW0LgmLFA5nDSxfbMcAeSaRYrbvHOegTQT0bloCx9LoQws7O0y)ln2p)A(QcrARpjpDIZ7tCIo3SwQdQt0G0mbDBMGQUdf8ycXv4uyB6qb6RvXcovPkov55bnfS3uSUgS3Xb7Q2HPQmSxv1IUtsm6()QSfH8LI7po7n6A666e9oDI(9vDJEvpQwJXvSURgiCDAuYLgLu1DFNzmb8HSQwA87Sh(A7ivzwU2bkDwq3olOQ3)aonWl3XpWTfRLO(DY9wUVNk)Dvx)7QTa410RUwZU7Ahk4Jk)EPOQ3k31utNG11tWQ6rikOvE8PyTIk5PJ7x64UQtWnJTQSGCTfrpDq(shKZFKK8dmwSu6DdQLExLHbpdQPNon5sMMKs8fJAfV(H3xW1JSW7wwb6Sx3qO9Uozl6uHBHubrizUmIQEJCZ0SVQC95pZ3KZm4vE56tYDw9sOxFxN0pJc3h9wrY(0PSxYuwAcz(djnjbmdgloXpvk6xDL0pLA6xNqu)UsjyNIS(Lw5NlD9tNBEPZnvDMUI)iYlDas1Y(x7P7FAWXfgC8q(ZbmbCKTMB1)8VUeYcOgrCPreQ(XOMeTfpfywI)Lq1apTzFFOmTjOEItqDfoWtZ5jEVADjOeHjiNYeCtD(oMQifKcYZDSpkElvYtGIm)gYkLZDlHSQSe72vIck151uQTmLQQFUGjlMPAZ96SsX0Y8J1vNbpnNxZpQ5h18J3U8J5p))e(rflcPLL8QtJ7PLjoRVSeEAUVM6utDwa1zd0OWYePqruJMCURtoRuMfe1NpPxo8RKigEAuITmJEd1XWtRnOP11066zeFRs6IJUQR00xGu92lHcwqUHWvxO8eVhT4Ql1DeESibQJJRNTdWXfiSRVek8qSTRVDYxHznnWE8AQA193HBC9CpoR)Flie(kmK1YN()o]]
)
spec:RegisterPack(
    "Subtlety (wowsims.com)",
    20261129000,
    [[Hekili:TZ1ApoUTv0Fl(lQwid8J5XMDxmAaAqBAtq72I60VAzAlABfllzisnBgad)BVKM6bPgs9YY2YtjkAWSIsxEjVN7Hp9z64P)20joamC63UF09FA847)YOrJMob)2o40j7al2awr(dFWwY)Ds0CShe)2Hz9)EW3rUBrdweS1K(EV5faCO2AEKRh(x8NoxQzr7GlMo5)8V(B)3)6xrXwB6K1Uooq2NarluwpF9Wm8A4HzXpB4YGq4RWWdZCGlbrE4dZ(Z)7)XHzKhFygNjIChsRw0WWGvrWHo7qdb78qdJ)QbK)XGFhf4BEhX(HaFKhXVDi)DaT(CrhMbCCc8)tK)yd8n0GdZ(lam4Rs8J()ZF53igzngVd91Hdx5IxhnN66dZ9QMeBsCxW8rlhnc(4YfF(HbKEXWGLUEK(zWcSBGpAWUqi5JNdWwZ9aoq7LErHHVD4xFx5)G1qYFVf64Ib0IUlcbTdwU0E1chRXY)aegc8WRfF17CxA1BE0YLdIlEq0odeeJD9xHipdeITD9TJlm1WwWxbO3vVuJTMzLn(bF33i(FSBb(zRuJg)P2RfnjXdzpbHd8HnXWCFUcJtEn7DbVVdR62pZcsQIfappB2)02ZfHVJMfzTf46Jj)FB4FSlabP1vQjPEb7X2GWTeCmN1aBNhHwtF9(cV)RaFx0ABcYY2bSLKTAium7ZSd2b9HHg0OFaXJjUajNIGMG(4NFYKVEwbcddWW7wgSicX6l63RatwIZiVgn65apcZIRncmtWjy259rL(97XEP0p8yaAVeZzO4vPo9Q3g4f8IvUYxeGWMgNH2AMxJ8CxqmQVJTd5pI9iw(MyjKSzcgb9S19Mz16Uq3aBXx00a7Uf(I14A29XAxk7sIlM1J8bOdHq8TdeY4gpcOJREMlNaIwee45q(RKhhcboVjyN5Ebbo2lJcFtsNBIr5jRJnDFLfzCSXk8Cc4T6vAr1AA7rOmwRYi9Zsmo7JYvZzFhR2u8vgKo4xhmM75M758SCVC770MCP710McTxyicgUHGTki8wziBoon0AG)gwVyFmWJKkmyEqa2EJV7sc(Mu4lwpTxvjpQSKhuwY9skb6dM7bDmLNBA9GrkzWZwFEenk2fCwrNIgStqIWOq4gqcWQNKNMf9JFAmwkJl0H02PJLdTdZif7xuPSS28frc47L7xfARu)lFXXCEVKVb4eXOYmnlXlx6UAn2oH6SS6X0uH7l(mhxelQWpUXxgjG1Zvdhr9CXWNgz0O0jJ04RxKperMvfP9f7KQyB0GLUoyPAJVjVJVa3Kf3uogKk8c)GfPLWSwM5KG)6RgBYbQ4ll1OnjvqdR76WAzCGT98N0jfIjf0pSL6C6aTgDkEhpfNpwlBfdf627vdMkaSq89tfG3quCdbXAuCxhfx0avsybJhQIVeUbRKsBQZdmnfZekSN4m3ERNBRtF74PVLniutbnS(dRXJFuJb68yGJVQKOVmZln(CMdpTDKOTdeAeEhhHtpjESh0gdLbZ7ZV7IJFYOx8Ej7ab412BbHBs3lz5oe3NF)tK3r4FNfy5ShlMgFUJCppEqtPBV(d77R8SE5GACpnb60xzzPhLQqrcaN3)nY(K0tyB8Nmvg4yFg7j6PhClK4uWfdHM6O6yG0H1UDynJXrvu8fRh1rXoEummAhM82cx2M0ZB94oTI25bWyyyY4xjNs6AiHZoCnyvjhP7lKC5KriIRn6D6IEQUHRG4b0BlHnoGSGp4ZwFYKuqbJqDZm4Lz6maw6b(UheHiUlCreZKj9x6SJUD2H42riKKu4veAK8PFrwl7(IV6q96l2w)aLqOr7DD0(csnzFK0xYcCKHNTo33KUmOXRUOfqshO6lrj3ReFpk)yK3yu02eZUQ0cfOp3UBGuTmWkBgxYhT4P9Yt7EmTdBlzcfEzzfcO65GfBqyWCQxRAIzYNd2hNCh1BddXxJldbdPbck1hWbIsNNBsDNmPvHQn5HjqqRh0JW19t7wTMmYG3B2iCO7gOYX1EMBd3eV7(5UL)P4Th1b)oFWpBbRV)3Wscxzkte3QBjlwvXVAfDiVJhYtcRSZHKL6kqby7d)d6uMmKJgusoCoN17(smEwZTV8xJo93FiUOKMcBoXMN35RBUVxZw3lFi8hF6g6mkmvKRlf)M7OlK)s9KttOiHUzmnIUAX8pLLT(SLAAb9Q(Vb4itwcrXZg6CsB0QeEPRist4Pj80eEAcVYwhqVpQt9JBjmAUqnx4vGl0inOiSlkgY3fLxS(mbdfVPCIltlDp5eGkAU2opxlY13fHHH874ws3T4ExN(ZNLJ2kUGpQe056C0S0Aw6RblTMfTtZIoGAno9AYIhSx0rZxykQ8CT9LNpD4xNo5vyivXSYjTAufMcrvGTCom5rF7OkVfpi(0FkrGXipIRIMozrOlHo0fmDsB2MQqJAkM8)MeRhBY8xU7dbTWm)NPDy8UE562LOGJrQ5VDFfRooffREv57LImA1(qnQw3uHgR(1SBErkJw5pMRYZmQYyCMhLxzZyOpBMkbMh)rQSNuG)yIjLaYtO2BdTnJw)FszJ9YiTzzT44hoDYXlZgnmtCVFSIabMli4(P8(IhuADeenjxMNRTIODAtYkvbWO9TFUf6BfelnjDxxx1sRf7S(II8uo5ttm5j2VeKrnv6OgTcgpQIHJmzMqAfkrJVshTVYAS2rhQQd1OWHk0Js7hQJuMD0RYpIuMxKzir)qH5KjSivszrAT2d)kaQRrp2xu1HjZeVnPqMQN7qjSPvC(HitQOJc5MyVFbAKwbIKwbQKwbYKwliQBfRQBxupw0ZQ5IHA4QHA6YHU0RhQ1xqu9wruULeDmNq5m5eRuHSdUqCPc)2vu530GPlnyk)0YB6yVkcmf0iybwLJcQcrjmAvBPdwC4U6lDuTK2rPX(xASF(18vfI0wFsE6eN3N4C8CZAPoOordsZe0TzcQ6ouWJjexHtHTP9fOVwfl4uLQ4uLNh0uWEtX6AWEhhSRAhMQYWEvvl6ojXO7)RYweYxkU)4S3ORPRRt070j63x1n6v9OAngxX6UAGW1PrjxAusv39DMXeWhYQAPXVZE4RTJuLz5AhO0zbD7SGQE)d40aVCh)a3wSwI63j3B5(EQ83vD9VR2cGxtV6An7URTVGpQ87LIQERCxtnDcwxpbRQhHOGw5XNI1kQKNoUFPJ7Qob3m2QYcY1we90b5lDqo)rsYpWyXsP3nOw6Dvgg8mOME60KlzAskXxmQv86hEFbxpYcVBzfOZEDdH276KTOtfUfsfeHK5YiQ6nYntZ(QY1N)mFtoZGx5LRpj3z1lHE9DDs)mkCF0Bfj7tNYEjtzPjK5pK0KeWmyS4e)uPOF1vs)uQPFDcr97kLGDkY6xALFU01pDU5Lo3u1z6k(JiV0bivl7FTNU)PbhxyWXd5phWeWr2AUv)Z)6silGAeXLgrO6hJAs0w8uGzj(xcvd80M99(Y0MG6job1v4apnNN49Q1LGseMGCktWn157yQIuqkip3X(O4TujpbkY8BiRuo3TeYQYsSBxjkOuNxtP2YuQQ(5cMSyMQn3RZkftlZpwxDg80CEn)OMFuZpE7YpM)8)t4hvSiKwwYRonUNwM4S(Ys4P5(AQtn1zbuNnqJcltKcfrnAY5Uo5SszwquF(KE5WVsIy4Prj2Ym6nuhdpT2GMwxtRRNr8TkPl(4vDLM(cKQ3EjuWcYneU6cLN49OfxDPUJWJDuG6446z7aCCbc76lHcpeB76BN8vywtdeHxtvRU)oCJRN7Hz9)5Gq4RWqwlF6)l]]
)

-- (1.0.0 settings) each priority's stable id: the store keeps its setting values under it, so a renamed pack keeps
-- them. Hand-written, never changed.
spec:RegisterPackIDs({
    ["Combat (wowsims.com)"] = "rogue-combat-wowsims",
    ["Assassination (wowsims.com)"] = "rogue-assassination-wowsims",
    ["Subtlety (wowsims.com)"] = "rogue-subtlety-wowsims",
})
