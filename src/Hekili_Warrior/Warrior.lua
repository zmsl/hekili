-- Hekili_Warrior/Warrior.lua
-- The Forever Warrior (Arms, Fury and Protection, one spec a talent tree: Hekili:NewClass): the Classic Warrior kit
-- with Forever's spell data (ranks, costs, cooldowns, cast times and durations from the Forever DB2 at build
-- 1.60.1.70338, wowdb, a cost of 100 there being 10 rage; the client is 1.60.1.70374, and its export wins where they
-- differ), Forever's Victory Rush and Spearing Strike, rage per hit for both hands, Bloodrage's and Anger Management's
-- rage over time, stances from the belief's Forms source, and the default priorities.
-- Talents: the 52 live nodes (a ForeverProbe export of the client, 1.60.1.70374, 2026-10-15; confirmed by the trait
-- walk of 2026-10-16, docs/research/2026-10-16-warrior-talent-dump.md: no Improved Shield Block, Improved Taunt or
-- Toughness, Defiance max 3, so Shield Block stays 7 s and Taunt 8 s). Only rank 1 of each
-- talent is in the Forever DB2, so a cost modifier is rank 1's value x the rank (Classic's own convention), floored
-- at 0; no cooldown or duration modifier is modelled but Improved Slam's (Slam). The in-game checkpoint compares the
-- costs (Snapshot cost= / read=).
-- Credits: Hekili (registration API and pack format); the abilities, auras and stance swap are ported
-- from Hekili's Classic profile (origin/classic:Classic/Warrior.lua); call shapes from
-- upstream Hekili's TheWarWithin/WarriorArms.lua; the priorities are translated from wowsims/forever's APLs (MIT,
-- https://github.com/wowsims/forever; tools/wowsims/specs/warrior_*.lua).
-- The one- and two-hander rage rates as in Taco Dog Forever's Warrior pack
-- (src/TacoDogForever_Warrior/Warrior.lua:21-24).

local Facade = Hekili.Client
local C_SpellBook, C_Spell, UnitClassBase = Facade.C_SpellBook, Facade.C_Spell, Facade.UnitClassBase
local CombatLogGetCurrentEventInfo, GetTime = Facade.CombatLogGetCurrentEventInfo, Facade.GetTime
local GetShapeshiftForm, GetShapeshiftFormInfo = Facade.GetShapeshiftForm, Facade.GetShapeshiftFormInfo
local issecretvalue = Facade.issecretvalue
local L = Hekili:GetLocale("Hekili_Warrior")

if UnitClassBase("player") ~= "WARRIOR" then
    return
end

local state = Hekili.State
local IsSpellKnown, IsCurrentSpell, IsSpellUsable =
    C_SpellBook.IsSpellKnown, C_Spell.IsCurrentSpell, C_Spell.IsSpellUsable
local floor, max, min = math.floor, math.max, math.min

-- The class kit and one spec a talent tree (ids the core's: Arms 100011, Fury 100012, Protection 100013; the client's
-- one pseudo-spec, 1491, only keys the legacy profile the core migrates). Icons are the DB2 talent tabs' (wowdb
-- TalentTab.SpellIconID), numeric: Options formats them with %d.
local spec = Hekili:NewClass("WARRIOR", {
    specs = {
        {
            key = "arms",
            name = L["Arms"],
            tree = 1,
            icon = 132292,
            role = "attack",
            package = "Arms (wowsims.com)",
            settingsPage = true,
        },
        {
            key = "fury",
            name = L["Fury"],
            tree = 2,
            icon = 132347,
            role = "attack",
            package = "Fury (wowsims.com)",
            settingsPage = true,
        },
        {
            key = "protection",
            name = L["Protection"],
            tree = 3,
            icon = 134952,
            role = "tank",
            package = "Protection (wowsims.com)",
            settingsPage = true,
        },
    },
})
if not spec then
    return
end

-- Rank IDs, lowest first (the DB2's).
local BATTLE_SHOUT = { 6673, 5242, 6192, 11549, 11550, 11551, 25289 }
local REND = { 772, 6546, 6547, 6548, 11572, 11573, 11574 }
local REND_DURATION = { 9, 12, 15, 18, 21, 21, 21 }
local HEROIC_STRIKE = { 78, 284, 285, 1608, 11564, 11565, 11566, 11567, 25286 }
local BLOODTHIRST = { 23881, 23892, 23893, 23894 }
local CHARGE = { 100, 6178, 11578 }
local CHARGE_RAGE = { 9, 12, 15 }
local CLEAVE = { 845, 7369, 11608, 11609, 20569 }
local DEMORALIZING_SHOUT = { 1160, 6190, 11554, 11555, 11556 }
local EXECUTE = { 5308, 20658, 20660, 20661, 20662 }
local HAMSTRING = { 1715, 7372, 7373 }
local INTERCEPT = { 20252, 20616, 20617 }
local IMPROVED_DISARM = { [0] = 0, 7, 13, 20 } -- the cooldown cut by Improved Disarm's rank
local MOCKING_BLOW = { 694, 7400, 7402, 20559, 20560 }
local MORTAL_STRIKE = { 12294, 21551, 21552, 21553 }
local OVERPOWER = { 7384, 7887, 11584, 11585 }
local PUMMEL = { 6552, 6554 }
local REVENGE = { 6572, 6574, 7379, 11600, 11601, 25288 }
local SHIELD_BASH = { 72, 1671, 1672 }
local SHIELD_SLAM = { 23922, 23923, 23924, 23925 }
-- Slam: Forever's rank 1 (1240193), then Improved Slam's replacements of each rank (1310196-1310200, the talent's
-- override effects), so a cast of either is ours.
local SLAM = { 1240193, 1464, 8820, 11604, 11605, 1310196, 1310197, 1310198, 1310199, 1310200 }
local SUNDER_ARMOR = { 7386, 7405, 8380, 11596, 11597 }
local THUNDER_CLAP = { 6343, 8198, 8204, 8205, 11580, 11581 }
local THUNDER_CLAP_DURATION = { 10, 14, 18, 22, 26, 30 }
local VICTORY_RUSH = { 402927 }
local WHIRLWIND = { 1680 }
local TACTICAL_MASTERY = 1310185 -- Forever's level 14 passive: rage kept on a stance swap

local function rest(ids)
    local out = {}
    for i = 2, #ids do
        out[#out + 1] = ids[i]
    end
    return out
end

-- The highest known rank of a rank list, from the belief's spellbook (the plain IsSpellKnown reads it keeps): the
-- same answer in the sim's `state` environment and in a `now` handler's (event-facade spec §12a). An upvalue, as this
-- file's plain helpers run in the file's own environment.
local knownRank = state.knownRank

-- Tactical Mastery is a passive, not an ability: declared so the belief's spellbook knows it.
local TACTICAL_MASTERY_IDS = { TACTICAL_MASTERY }
spec:RegisterAbility("tactical_mastery", { id = TACTICAL_MASTERY, passive = true })

-- The rage a stance swap keeps (Tactical Mastery's 10 and Improved Tactical Mastery's 5 a rank, 15 at 3/3: wowsims/forever's
-- curve {5, 10, 15} at 4b0030a44b, {3, 6, 9, 12, 15} at the old pin, both logging 25 kept at the top rank; the kit's old
-- "15 a rank" (85 kept at 5/5) was never measured): shared by swap_stance and the stances' `now`.
local function stanceKeep(improvedRank)
    return (knownRank(TACTICAL_MASTERY_IDS) > 0 and 10 or 0) + 5 * improvedRank
end

-- The rage a stance swap takes in the belief's `now`, kept `keep`: the estimate's rest; with nothing kept the whole
-- pool, its top too (as Execute's: the emptied test, Now.lua, sees the pool spent; L2019 (8)).
local function stanceLost(rage, keep)
    return (keep > 0 and rage.current or rage.hi) - keep
end

local function knows(ids)
    return function()
        return knownRank(ids) > 0
    end
end

-- A reactive ability's window (Execute, Revenge, Victory Rush) from the plain usability read:
-- usable, or unusable only for lack of rage. The client's answer now, not at the simulated time (as Classic's
-- reset_precast read it).
local function reactive(ids)
    local r = knownRank(ids)
    if r == 0 then
        return false
    end
    local usable, noMana = IsSpellUsable(ids[r])
    return usable == true or noMana == true
end

-- Usable now by the plain read, not merely short of a cost. Overpower needs the 5 s window a dodge opens (1282733,
-- from Offensive State 1282735); the DB2 prices that as a second cost row, 1 point of power type 4, which the window
-- spell energizes: no resource a Warrior sees. Whether the client reads "short" or unusable outside the window is
-- unprobed; `== true` holds either way. reset_precast's fallback when no dodge row timed the window (event-facade §6).
local function usableNow(ids)
    local r = knownRank(ids)
    return r > 0 and IsSpellUsable(ids[r]) == true
end

-- The client's own stance is Battle Stance, by spell (its bar slot is unproved). The belief's buff turns at our press,
-- a moment before the client's form does.
local function clientInBattle()
    local form = GetShapeshiftForm()
    if issecretvalue(form) or form == 0 then
        return false
    end
    local _, _, _, spell = GetShapeshiftFormInfo(form)
    return not issecretvalue(spell) and spell == 2457
end

-- Rage per white swing, as measured on Forever (build 1.60.1; https://github.com/magey/forever-warrior/issues/3 and
-- the warrior compendium v3.1.0, 2026-10-01, https://ppach-warriorcompendium.share.connect.posit.cloud/rage.html):
-- the weapon's unhasted speed x a rate by hand, independent of damage, level and haste: 3.46 main hand with a
-- one-hander, 4.5 with a two-hander, 1.73 off hand. Misses, dodges and parries give none, glancing blows full rage, a
-- white crit doubles the swing's rage, the two-hand rate too (owner ruling W1 2026-11-02, wowsims 7c28cfa731 from
-- Forever combat logs; supersedes the compendium's 3.46 for two-handers; yellow crits none): the swing entries' `crit`. Dual Wield Specialization: the tooltip's +10% off-hand rage a rank (unverified on
-- Forever). Unbridled Wrath: 1 rage a proc with any weapon (owner L1419, wowsims ab0f00e4fc: the Arms log's two-hander procs
-- all give 1.000) at 11.9% a rank: 59.5% at 5/5, measured in game over
-- 5,252 landed swings, strikes, Heroic Strikes and Cleave hits (wowsims EV-0148, build 1.60.1.70938; owner ruling L1397
-- (3); wowsims's own ladder is the tooltip's 12% a rank); the belief cannot see a proc, so its floor counts none: the
-- swing entries pass the expected rage in their value and a whole proc's room as its `width` (wrathWidth), a strike's
-- `now` the same as its gain's spread. The two-hander flag is Hekili's gear scan (main_hand.size from C_Item.GetItemInfo's equip location on
-- PLAYER_EQUIPMENT_CHANGED, and the belief's own read of the same answers; the Forever API data marks neither it nor
-- GetInventoryItemID secret). The helpers below run in the file's environment: the entry functions, which run in the sim's
-- `state` and the belief's context both, read those names and pass them in.
local WRATH_CHANCE = 0.119 -- a rank
local function wrathRage(rank)
    return WRATH_CHANCE * rank
end
-- The roll's half-width around that mean: the top holds a whole proc (1 rage) at every rank (L2019 (1), L1982).
-- shortcut: a symmetric width, so below 5/5 (a mean under half a proc) a swing's floor sits 1 - 0.238 x rank under the
-- no-proc swing; upgrade with a top-only swing allowance if the owner adds one (a registry field).
local function wrathWidth(rank)
    local p = WRATH_CHANCE * rank
    return p > 0 and max(p, 1 - p) or 0
end

-- Rage from damage taken: wowsims/forever's rule (MIT, sim/core/rage.go:11-49 and 91-103; owner ruling 2026-10-25,
-- "stick with wowsims": armor does not change it): 2.5 x (1 - A) x the hit before every mitigation / c, A and c by the
-- attacker's level only (our health, level and armor play no part), x 2 under Berserker Rage
-- (sim/warrior/berserker_rage.go). A partly blocked hit gives the rage of its unblocked amount; a hit blocked in full
-- gives none (rage.go:112-115; 6 of 6 in wowsims's in-game logs, 144ca5865f). The client
-- reports the hit after armor, so the pre-armor amount is rebuilt as post / (1 - armor / (armor + 400 + 85 x attacker
-- level)), the armor the belief's out-of-combat cached armor times the armor buffs it sees on us (ARMOR_BUFFS), the
-- block value the cached one. Defensive Stance's 10% and Shield Wall's reduction stay off: rage is from the hit after
-- the defender's multipliers (owner ruling W2 2026-11-02, wowsims b3784e45b6; supersedes 2026-10-16). Shield
-- Specialization (a 20% chance a rank to gain 5 on a block) and Master of Defense (50% a rank on a dodge or parry with a shield) as their
-- expected values, the band carrying the spread (tooltips read in game 2026-10-16).
local TAKEN_RAGE_FACTOR = 2.5
-- A by the attacker's level: wowsims's measured rows at e4ef929e54 (rage.go:34-46: 21.8% up to 38, 40% from 63),
-- interpolated between two rows.
local ASSUMED_LEVEL = { 38, 42, 44, 46, 47, 50, 55, 59, 63 }
local ASSUMED_REDUCTION = { 0.218, 0.239, 0.31, 0.36, 0.377, 0.38, 0.381, 0.38, 0.40 }
local BERSERKER_RAGE_TAKEN = 2
local TAKEN_SPREAD = 0.15 -- a stale cached armor or block value, and an unseen armor buff or debuff
-- The armor buffs on us the rebuild multiplies the cached armor by (aura key, multiplier): Inspiration (14893, the
-- priest's talent 14892: 8% a rank, DB2 base points 8; 25% at 3/3, as wowsims's healing model applies it).
-- shortcut: the belief cannot see the priest's rank, so it is taken as 3/3; read the aura's points if a lower rank
-- shows in game.
local ARMOR_BUFFS = { "inspiration" }
local ARMOR_BUFF_MULTIPLIER = { 1.25 }
local PROC_RAGE = 5
local SHIELD_SPECIALIZATION_CHANCE, MASTER_OF_DEFENSE_CHANCE = 0.2, 0.5 -- a rank
-- wowsims's A at an attacker's level (damageTakenRageArmorReduction).
local function assumedReduction(level)
    local n = #ASSUMED_LEVEL
    for i = 1, n do
        if level <= ASSUMED_LEVEL[i] then
            if i == 1 then
                return ASSUMED_REDUCTION[1]
            end
            local lo, a = ASSUMED_LEVEL[i - 1], ASSUMED_REDUCTION[i - 1]
            return a + (ASSUMED_REDUCTION[i] - a) * (level - lo) / (ASSUMED_LEVEL[i] - lo)
        end
    end
    return ASSUMED_REDUCTION[n]
end

-- The rage of a post-armor amount `post` from an attacker of level `attacker` (`own`: the player's), divided back by `reduced` (the percentage
-- reductions' product), with `armor` the cached armor x its buffs. Allocates nothing.
local function rageTaken(post, attacker, own, reduced, armor)
    local level = attacker > 0 and attacker or own -- the source's 0: unreadable; ours keeps the rage near right
    local mitigated = armor / (armor + 400 + 85 * level) -- below 1: 400 + 85 x level > 0
    local conversion = 0.0091107836 * level * level + 3.225598133 * level + 4.2652911 -- wowsims's rageConversion: > 4
    return post / (1 - mitigated) / reduced * TAKEN_RAGE_FACTOR * (1 - assumedReduction(level)) / conversion
end

-- A proc's expected rage at chance p and its half-width (none for a certain proc).
local function proc(p)
    if p >= 1 then
        return PROC_RAGE, 0
    end
    return p * PROC_RAGE, max(p, 1 - p) * PROC_RAGE
end

-- Reckless Swings' charges in the sim's rage forecast (L872 (3); the belief pays them by the reckless_swings reaction
-- and a strike's `now`): a forecast swing pays 5 while it is one of the stack's next swings of either hand in real-time
-- order. A queued Heroic Strike or Cleave spends one charge too (wowsims ab0f00e4fc, EV-0138), and the sim counts its
-- swing as a white one (it ignores onNextSwing, heroic_strike below), so the count holds for it. The sim keeps
-- the stack as the reset read it, so the swings count from the reset (state.now); an unpaid pending swing (the reset's
-- mh_pending / oh_pending, forecast by State.lua's GAP AK branch) still holds its charge (the reaction runs at its row)
-- and is counted at its own time, before the forecast's own swings. Allocates nothing.
-- hand() reads the pending swing forecastResources accepted from the regen entry's `pending` (flicker-085); shortcut:
-- it still repeats the core's origin test (newer than the last swing row, mh_actual / oh_actual + 1 ms: the swings
-- after it run off it, else off the anchor's grid), and a pending event is told from the grid swings by its time off
-- the hand's grid (GRID); read the entry's `resume` instead if the core's origin rule changes again.
local GRID = 0.005 -- the forecast rounds each swing step to 1 ms (State.lua's roundDown)

-- Hand h's forecast swings: its speed, its grid's origin (0: none) and its pending swing's time (0: none), as
-- forecastResources places them (the rule above: a pending swing newer than the last swing row, L872 (2)'s opener
-- swing after the combat-start pseudo swing or an early swing, is the origin of the swings after it).
local function hand(h)
    local s = h == 1 and state.mainhand_speed or state.offhand_speed
    local a = h == 1 and state.swings.mainhand or state.swings.offhand
    if s <= 0 or a <= 0 then
        return s, 0, 0
    end
    local e = state.rage.regenModel[h == 1 and "reckless_mainhand" or "reckless_offhand"]
    local p = e and e.pending or 0 -- the pending swing this forecast accepted (State.lua's GAP AK branch; 0: none)
    if p > 0 then
        local actual = (h == 1 and state.swings.mh_actual or state.swings.oh_actual) or 0
        return s, p > actual + 0.001 and p or a, p
    end
    return s, a, 0
end

-- The Reckless Swings rage of hand `own`'s forecast swing at `now` (nil: a caller with no time, 0).
local function recklessRage(own, now)
    local stack = state.buff.reckless_swings.stack
    if not now or stack <= 0 then
        return 0
    end
    local i, g, pOwn = hand(own)
    local x = i > 0 and (now - g) / i or 0
    local isPending = pOwn > 0 and math.abs(x - floor(x + 0.5)) * i > GRID
    local before = 0
    for h = 1, 2 do
        local s, a, p = hand(h)
        if s > 0 then
            if isPending then -- the pending swing: only an older pending one is before it (main first at a tie)
                if h ~= own and p > 0 and (p < pOwn or (p == pOwn and h == 1)) then
                    before = before + 1
                end
            else
                if p > 0 then
                    before = before + 1
                end
                if a > 0 then -- the grid swings in (state.now, now): k from the first after the reset to the last before now
                    local k0 = floor((state.now - a) / s) + 1
                    local k1 = floor((now - a - GRID) / s)
                    if k1 >= k0 then
                        before = before + k1 - k0 + 1
                    end
                end
            end
        end
    end
    return before < stack and 5 or 0
end

spec:RegisterResource(
    Enum.PowerType.Rage,
    {
        mainhand = {
            swing = "mainhand",

            last = function()
                local swing = state.swings.mainhand
                local t = state.query_time
                if state.mainhand_speed == 0 then
                    return 0
                end
                return swing + floor((t - swing) / state.mainhand_speed) * state.mainhand_speed
            end,

            interval = "mainhand_speed",

            stop = function()
                return state.swings.mainhand == 0
            end,
            value = function()
                local speed, twoHand = swingBase(1), weapon.size == 2 -- speed 0: no plain base read yet
                speed = speed > 0 and speed or mainhand_speed
                return (twoHand and 4.5 or 3.46) * speed + wrathRage(talent.unbridled_wrath.rank)
            end,
            -- Unbridled Wrath's part is a roll the belief cannot see: the value carries its mean, the half-width
            -- (wrathWidth) lets the floor count no proc and the top a whole one (L1456 i, L2019 (1); no optimistic proc
            -- modelling)
            width = function()
                return wrathWidth(talent.unbridled_wrath.rank)
            end,
            crit = function()
                local speed = swingBase(1)
                return (weapon.size == 2 and 4.5 or 3.46) * (speed > 0 and speed or mainhand_speed)
            end,
            -- The belief's rage from a hit on us (kind: "WOUND", "BLOCKED", "BLOCK", "DODGE", "PARRY", "MISS"): the
            -- expected gain and its half-width. Run in the belief's `now` context: `buff`, `talent` and `stat` read the belief
            -- at the hit; the helpers it calls get those values as arguments (their own environment is the file's).
            taken = function(kind, amount, attacker)
                local reduced = 1
                if buff.berserker_rage.up then
                    reduced = reduced / BERSERKER_RAGE_TAKEN -- divides the rage back up: x 2
                end
                local armorScale = 1
                for i = 1, #ARMOR_BUFFS do
                    if buff[ARMOR_BUFFS[i]].up then
                        armorScale = armorScale * ARMOR_BUFF_MULTIPLIER[i]
                    end
                end
                local _, armor = stat("UnitArmor")
                armor = armor * armorScale
                local gain, width = 0, 0
                if kind == "WOUND" or kind == "BLOCKED" then
                    local post = amount
                    if kind == "BLOCKED" then
                        post = post + stat("GetShieldBlock") -- the unblocked amount
                    end
                    gain = rageTaken(post, attacker, level, reduced, armor)
                    width = TAKEN_SPREAD * gain
                end
                local rank = talent.shield_specialization.rank
                if (kind == "BLOCK" or kind == "BLOCKED") and rank > 0 then
                    local g, w = proc(SHIELD_SPECIALIZATION_CHANCE * rank)
                    gain, width = gain + g, width + w
                end
                rank = talent.master_of_defense.rank
                if (kind == "DODGE" or kind == "PARRY") and rank > 0 and equipped.shield then
                    gain, width = proc(MASTER_OF_DEFENSE_CHANCE * rank)
                end
                return gain, width
            end,
        },

        offhand = {
            swing = "offhand",

            last = function()
                local swing = state.swings.offhand
                local t = state.query_time
                if state.offhand_speed == 0 then
                    return 0
                end
                return swing + floor((t - swing) / state.offhand_speed) * state.offhand_speed
            end,

            interval = "offhand_speed",

            stop = function()
                return state.swings.offhand == 0
            end,
            value = function()
                local speed = swingBase(2)
                speed = speed > 0 and speed or offhand_speed
                return 1.73 * speed * (1 + 0.1 * talent.dual_wield_specialization.rank)
                    + wrathRage(talent.unbridled_wrath.rank)
            end,
            width = function() -- Unbridled Wrath's roll, as the main hand's
                return wrathWidth(talent.unbridled_wrath.rank)
            end,
            -- A crit doubles the off hand's rage, Dual Wield Specialization included (W1, wowsims core/rage.go).
            crit = function()
                local speed = swingBase(2)
                return 1.73 * (speed > 0 and speed or offhand_speed) * (1 + 0.1 * talent.dual_wield_specialization.rank)
            end,
        },

        -- Reckless Swings' 5 rage a landed swing of either hand while charges last, for the sim's forecast only
        -- (`forecastOnly`: the belief pays it by the reaction; recklessRage above)
        reckless_mainhand = {
            swing = "mainhand",
            aura = "reckless_swings",
            forecastOnly = true,
            last = function()
                local swing = state.swings.mainhand
                if state.mainhand_speed == 0 then
                    return 0
                end
                return swing + floor((state.query_time - swing) / state.mainhand_speed) * state.mainhand_speed
            end,
            interval = "mainhand_speed",
            stop = function()
                return state.swings.mainhand == 0
            end,
            value = function(now)
                return recklessRage(1, now)
            end,
        },
        reckless_offhand = {
            swing = "offhand",
            aura = "reckless_swings",
            forecastOnly = true,
            last = function()
                local swing = state.swings.offhand
                if state.offhand_speed == 0 then
                    return 0
                end
                return swing + floor((state.query_time - swing) / state.offhand_speed) * state.offhand_speed
            end,
            interval = "offhand_speed",
            stop = function()
                return state.swings.offhand == 0
            end,
            value = function(now)
                return recklessRage(2, now)
            end,
        },

        -- Anger Management (12296): 1.5 rage every 5 s in combat (DB2 effect 0: aura 85, power regen 15 tenths of rage
        -- per 5 s; m2 = 1, m3 = 3 are only tooltip values), from the combat start, as wowsims/forever's log ticks it.
        anger_management = {
            talent = "anger_management",

            last = function()
                local start = state.combat
                if start == 0 then
                    return state.query_time
                end
                return start + floor((state.query_time - start) / 5) * 5
            end,

            interval = 5,

            stop = function()
                return state.combat == 0
            end,
            value = 1.5,
        },

        -- Bloodrage's aura (29131): 1 rage every second for 10 s (DB2 effect: periodic energize 10 every 1000 ms).
        -- Its ten ticks all land; the tenth, at the expiry, meets the decay's first quantum (the meta table below).
        bloodrage = {
            aura = "bloodrage",
            pausesDecay = true, -- no out-of-combat decay while it is up (in game, user-confirmed)

            last = function()
                local app = state.buff.bloodrage.applied
                return app + floor(state.query_time - app)
            end,

            interval = 1,
            -- Improved Bloodrage (12301): +25% a rank on each tick too (wowsims bloodrage.go:21-23)
            value = function()
                return 1 + 0.25 * talent.improved_bloodrage.rank
            end,
        },
    },
    nil,
    {
        -- Out-of-combat rage loss per second, the belief's `decay` (in the meta table: Hekili takes every regen entry for
        -- a model): the client's Rage tooltip, "1.25 Rage is lost every 1 sec" (measured 100 -> 0 in 82.2 s: 80 s plus
        -- reaction time); Anger Management's tooltip: 30% less.
        -- No `max`: rage is 100, and a Gnome's 105 comes from Expansive Mind in the Gnome's race pack
        -- (Hekili_Shared/Races/Gnome.lua, the belief's `maxMods`, event-facade spec §12b).
        decay = function()
            return 1.25 * (1 - 0.3 * talent.anger_management.rank)
        end,
        -- Stepped and front-loaded (stepped-decay design): 1.25 lost at once at the start of each 1 s window, the first
        -- when the decay starts (combat end, a tick aura's expiry), so Bloodrage's last tick ends at 10 - 1.25.
        decayInterval = function()
            return 1
        end,
        -- The share of the rage an ability flagged `refundOnAvoid = true` gives back when dodged, parried or missed:
        -- wowsims/forever's MissRefund (spelldata/attributes.go), 0.8 where the DB2 flags Discount Power On Miss and
        -- the spell issues the refund (the log's "Gained 12.000 rage from {OtherID: 8}" after a dodged 15-rage Sunder
        -- Armor); unmeasured in game. Not Cleave, Whirlwind, Thunder Clap, Victory Rush, Intercept or Charge.
        refundOnAvoid = 0.8,
    }
)

-- Talents: { talent tree (1 Arms, 2 Fury, 3 Protection: the dominant tree picks the spec), the definition spell,
-- max rank }: the 53 nodes of Forever's one talent tree (Raging Blows became Improved Whirlwind and Reckless Swings is
-- new at 4b0030a44b), grouped by their columns as the pane shows them. The tree is
-- wowsims/forever's ui/sim/talents/trees/warrior.json (tools/wowsims/talents.lua writes it; tests/Forever/
-- talent_trees_spec.lua checks it and the spec detection over it). Keys are Classic's where the talent exists (Bastion keeps Classic's
-- one_handed_weapon_specialization), snake_case names for the Forever-only ones. Each node reported one definition
-- spell at every rank the export saw (owned nodes at ranks 1-5 report their rank 1 spell; Iron Will and Defiance
-- define themselves by a higher DB2 rank's ID), so there are no rank aliases. The belief maps the trait walk's
-- spells to them.
spec:RegisterTalents({
    -- Arms (tree 1)
    improved_heroic_strike = { 1, 12282, 3 },
    deflection = { 1, 16462, 5 },
    improved_rend = { 1, 12286, 3 },
    improved_charge = { 1, 12285, 2 },
    improved_tactical_mastery = { 1, 12295, 3 }, -- 5 ranks before 4b0030a44b (e430b5e640)
    improved_overpower = { 1, 12290, 2 },
    anger_management = { 1, 12296, 1 },
    deep_wounds = { 1, 12834, 3 },
    spearing_strike = { 1, 1310222, 1 },
    two_handed_weapon_specialization = { 1, 12163, 3 },
    impale = { 1, 16493, 2 },
    bloodthrill = { 1, 1289682, 2 }, -- 5 ranks before 4b0030a44b (e430b5e640)
    sweeping_strikes = { 1, 12292, 1 },
    weaponmaster = { 1, 1290261, 5 },
    improved_slam = { 1, 12862, 2 }, -- the DB2 tab is Fury
    improved_hamstring = { 1, 12289, 3 },
    mortal_strike = { 1, 12294, 1 },
    -- Fury (tree 2)
    booming_voice = { 2, 12321, 5 },
    cruelty = { 2, 12320, 5 },
    lingering_rage = { 2, 1323964, 5 },
    unbridled_wrath = { 2, 12322, 5 },
    furious_precision = { 2, 1323963, 3 },
    piercing_howl = { 2, 12323, 1 },
    blood_craze = { 2, 16487, 3 },
    enrage = { 2, 12317, 5 },
    dual_wield_specialization = { 2, 23584, 5 },
    reckless_swings = { 2, 1329555, 1 },
    improved_execute = { 2, 20502, 2 },
    improved_berserker_rage = { 2, 20500, 2 },
    death_wish = { 2, 12328, 1 },
    gore_drinker = { 2, 1323967, 2 },
    improved_intercept = { 2, 20504, 2 },
    improved_whirlwind = { 2, 1310315, 2 },
    flurry = { 2, 12319, 3 }, -- 5 ranks before 4b0030a44b (e430b5e640)
    bloodthirst = { 2, 23881, 1 },
    -- Protection (tree 3)
    improved_bloodrage = { 3, 12301, 2 },
    shield_specialization = { 3, 12298, 5 },
    iron_will = { 3, 12962, 5 },
    anticipation = { 3, 12297, 5 },
    improved_revenge = { 3, 12797, 3 },
    improved_thunder_clap = { 3, 12287, 3 }, -- the DB2 tab is Arms
    last_stand = { 3, 12975, 1 },
    master_of_defense = { 3, 1310316, 2 },
    improved_disarm = { 3, 12313, 3 },
    defiance = { 3, 12792, 3 },
    improved_sunder_armor = { 3, 12308, 3 },
    vanguard = { 3, 1310317, 1 },
    improved_shield_bash = { 3, 12311, 2 },
    improved_shield_wall = { 3, 12312, 2 },
    concussion_blow = { 3, 12809, 1 },
    focused_rage = { 3, 29787, 3 },
    one_handed_weapon_specialization = { 3, 16538, 5 }, -- "Bastion" on Forever
    shield_slam = { 3, 23922, 1 },
})

spec:RegisterAuras({
    battle_shout = {
        id = 6673,
        copy = rest(BATTLE_SHOUT),
        duration = 180,
        max_stack = 1,
    },
    battle_stance = {
        id = 2457,
        duration = 3600,
        max_stack = 1,
    },
    berserker_rage = {
        id = 18499,
        duration = 10,
        max_stack = 1,
    },
    berserker_stance = {
        id = 2458,
        duration = 3600,
        max_stack = 1,
    },
    blood_craze = {
        id = 16488,
        copy = { 16490, 16491 },
        duration = 6,
        tick_time = 1,
        max_stack = 1,
        reapplies = true, -- L451: wowsims ab0f00e4fc talents_fury.go registerBloodCraze: a crit or big hit taken
    },
    bloodrage = {
        id = 29131,
        copy = { 2687 }, -- the viewer's Bloodrage entry names the cast, links the buff
        duration = 10,
        tick_time = 1,
        max_stack = 1,
    },
    challenging_shout = {
        id = 1161,
        duration = 6,
        max_stack = 1,
    },
    charge_stun = {
        id = 7922,
        duration = 1,
        max_stack = 1,
    },
    -- Cleave or Heroic Strike queued on the next swing (C_Spell.IsCurrentSpell, applied in reset_precast). A full
    -- swing long, not the time to the swing, so it can outlast the real queue by up to one swing after a reset.
    cleave = {
        duration = function()
            return state.mainhand_speed
        end,
        max_stack = 1,
    },
    concussion_blow = {
        id = 12809,
        copy = { 1324556 }, -- the CDM item's spell
        duration = 5,
        max_stack = 1,
    },
    death_wish = {
        id = 12328,
        duration = 30,
        max_stack = 1,
    },
    deep_wound = {
        id = 23255,
        copy = { 23256, 412609 }, -- 412609: the CDM item's spell
        duration = 12,
        max_stack = 1,
        reapplies = true, -- L451: wowsims ab0f00e4fc talents_arms.go registerDeepWounds: any physical crit
    },
    defensive_stance = {
        id = 71,
        duration = 3600,
        max_stack = 1,
    },
    demoralizing_shout = {
        id = 1160,
        copy = rest(DEMORALIZING_SHOUT),
        duration = 45,
        max_stack = 1,
    },
    disarm = {
        id = 676,
        copy = { 1324558 }, -- the CDM item's spell
        duration = 10,
        max_stack = 1,
    },
    enrage = {
        id = 12880,
        copy = { 14201, 14202, 14203, 14204 },
        duration = 12,
        max_stack = 1,
        reapplies = true, -- L451: wowsims ab0f00e4fc talents_fury.go registerEnrage: a roll on damage taken
    },
    -- A rogue's armor debuff; the Sunder Armor condition skips a target that has it.
    expose_armor = {
        id = 8647,
        copy = { 8649, 8650, 11197, 11198 },
        duration = 30,
        max_stack = 1,
    },
    flurry = {
        id = 12966,
        copy = { 12967, 12968, 12969, 12970 },
        duration = 15,
        max_stack = 3,
        reapplies = true, -- L451: wowsims ab0f00e4fc talents_fury.go registerFlurry: any melee crit
    },
    -- Gore Drinker's heal buff (the talent's trigger): 3 charges, 8 s, from the five abilities the tooltip names.
    gore_drinker = {
        id = 1323969,
        duration = 8,
        max_stack = 3,
    },
    hamstring = {
        id = 1715,
        copy = rest(HAMSTRING),
        duration = 15,
        max_stack = 1,
    },
    heroic_strike = {
        duration = function()
            return state.mainhand_speed
        end,
        max_stack = 1,
    },
    improved_hamstring = {
        id = 23694,
        duration = 5,
        max_stack = 1,
        reapplies = true, -- L451: wowsims ab0f00e4fc talents_arms.go registerImprovedHamstring: a roll on Hamstring
    },
    -- a priest's armor buff on us (rage from damage taken: ARMOR_BUFFS); the one Forever ID (DB2), 15 s
    inspiration = {
        id = 14893,
        duration = 15,
        max_stack = 1,
    },
    intercept_stun = {
        id = 20253,
        copy = { 20614, 20615 },
        duration = 3,
        max_stack = 1,
    },
    intimidating_shout = {
        id = 20511,
        copy = { 5246 },
        duration = 8,
        max_stack = 1,
    },
    last_stand = {
        id = 12976,
        copy = { 12975 }, -- as Bloodrage: the viewer entry names the cast, links the buff
        duration = 20,
        max_stack = 1,
    },
    mocking_blow = {
        id = 694,
        copy = rest(MOCKING_BLOW),
        duration = 6,
        max_stack = 1,
    },
    mortal_strike = {
        id = 12294,
        copy = rest(MORTAL_STRIKE),
        duration = 10,
        max_stack = 1,
    },
    -- Forever's Overpower window: a 5 s player aura (DB2 1282733, "Overpower"), unseen in combat (checkpoint Q6: the
    -- aura walk raises). Modelled as Classic did, from the dodge in the combat log (reset_precast).
    overpower_ready = {
        reapplies = true, -- L451: it comes back on its own
        id = 1282733,
        duration = 5,
        max_stack = 1,
    },
    -- Bloodthrill's own aura (1289681), the buff the CDM links; its proc opens the overpower_ready window above, which
    -- the plain usability read observes. Declared for the CDM mapping only: never applied. The 5 s is unsourced:
    -- it matches the Overpower window 1282733 (1289681 is not in the pin's spell data).
    bloodthrill = {
        reapplies = true, -- L451: it comes back on its own
        id = 1289681,
        duration = 5,
        max_stack = 1,
    },
    piercing_howl = {
        id = 12323,
        duration = 6,
        max_stack = 1,
    },
    reckless_swings = {
        id = 1329555,
        duration = 8,
        max_stack = 4,
    },
    recklessness = {
        id = 1719,
        duration = 15,
        max_stack = 1,
    },
    rend = {
        id = 772,
        copy = rest(REND),
        duration = function()
            return REND_DURATION[knownRank(REND)] or 9
        end,
        tick_time = 3,
        max_stack = 1,
    },
    retaliation = {
        id = 20230,
        duration = 15,
        max_stack = 30,
    },
    -- Revenge's window from the block, dodge or parry on us in the combat log, while Revenge is usable (reset_precast).
    revenge_usable = {
        reapplies = true, -- L451: it comes back on its own
        id = 5302, -- Defensive State, wowsims G/revenge.go:19-26: the same 5 s window
        duration = 5,
        max_stack = 1,
    },
    -- Victory Rush's window: 20 s from a kill that yields XP or honor (DB2 402974's PROC_FLAG_KILL triggers 402975).
    -- Timed from the plain usability flip (reset_precast), as the aura walk is secret in combat.
    victorious = {
        reapplies = true, -- L451: it comes back on its own
        id = 402975,
        duration = 20,
        max_stack = 1,
    },
    shield_bash_silenced = {
        id = 18498,
        copy = { 1324551 }, -- the CDM item's spell (Improved Shield Bash, "Silenced")
        duration = 3,
        max_stack = 1,
    },
    -- Shield Block's blocks are the aura's charges (DB2: SpellAuraOptions.ProcCharges = 2, no charge category): its
    -- stacks, each block or partial block on us spending one (the belief's `consumedBy`).
    shield_block = {
        id = 2565,
        duration = 7,
        max_stack = 2,
        consumedBy = { BLOCK = true, BLOCKED = true },
    },
    shield_wall = {
        id = 871,
        duration = 12,
        max_stack = 1,
    },
    sunder_armor = {
        id = 7386,
        copy = rest(SUNDER_ARMOR),
        duration = 30,
        max_stack = 5,
    },
    sweeping_strikes = {
        id = 12292,
        duration = 20,
        max_stack = 5,
    },
    taunt = {
        id = 355,
        duration = 3,
        max_stack = 1,
    },
    thunder_clap = {
        id = 6343,
        copy = rest(THUNDER_CLAP),
        duration = function()
            return THUNDER_CLAP_DURATION[knownRank(THUNDER_CLAP)] or 10
        end,
        max_stack = 1,
        shared = "target", -- any warrior's Thunder Clap slows the target (read from the target since GAP AJ)
    },
    -- A shaman's Windfury Totem raid aura on us (its three ranks). Its proc is a weapon strike (10610, wowsims
    -- core/buffs/drivers.go): main-hand weapon damage on the special's table, no extra swing and no swing reset; a landed
    -- strike pays rage as a main-hand swing does (rage.go:155, SpellFlagSwingRage). The belief does not pay that rage:
    -- the strike is a target row, secret live (shortcut: upgrade if a strike row turns plain).
    windfury = {
        id = 8515,
        copy = { 10609, 10612 },
        duration = 300,
        max_stack = 1,
    },
    -- Weaponmaster's three branches (talent 1290261; wowsims talents_arms.go:276-384 registers one aura each, tags 1/2/3 of
    -- the one spell id, so ours are id-less): up while the talent is known and either hand holds the branch's weapon kind
    -- (the gear scan's main_hand.sword and kin), applied at reset_precast. Display and custom priorities only; the sim-only
    -- auras are not tracked by the belief. Axe/polearm crit and mace/staff armor ignore are damage-only effects no
    -- priority consumes. The sword branch's extra attack (a chance roll on a landed melee hit, Whirlwind/Cleave once a
    -- cast, none from Sweeping Strikes; Windfury Totem's strike rolls it as a white swing does) stays unmodelled: the roll
    -- is unseen, and an observed
    -- extra swing already pays its rage through the swing rows. Needs in-game check: whether PLAYER_SWING fires for it.
    weaponmaster_axe_polearm = { duration = 3600, max_stack = 1 },
    weaponmaster_mace_staff = { duration = 3600, max_stack = 1 },
    weaponmaster_sword = { duration = 3600, max_stack = 1 },
})

-- A stance change drops all rage above what is kept: Forever's Tactical Mastery passive keeps 10, Improved Tactical
-- Mastery 15 more a rank (DB2: 1310185 keeps $m1 + $12295m1; 12295's m1 is 15). Rage tops out at 100, so no cap.
spec:RegisterStateFunction("swap_stance", function(stance)
    removeBuff("battle_stance")
    removeBuff("defensive_stance")
    removeBuff("berserker_stance")

    local lost = rage.lo - stanceKeep(talent.improved_tactical_mastery.rank) -- the sim's floor (border batch 2)
    if lost > 0 then
        spend(lost, "rage")
    end

    applyBuff(stance)
end)

-- Focused Rage: -1 rage a rank on the abilities its effect's class mask names (DB2 29787's SpellEffect
-- EffectSpellClassMask against each ability's SpellClassOptions: every strike, Disarm, Death Wish and the shouts
-- but Battle Shout), floored at 0. The DB2 holds one value (-30, rank 3's); the per-rank step is wowsims/forever's
-- logged costs at rank 3 (Shield Slam 17, Revenge 2, Sunder Armor 12: tests/Forever/wowsims/warrior_protection.log).
-- A file-local reading the caller's `talent`: the belief prices a cast in Families/Now.lua's context, which has
-- `talent` but no state functions.
local function offensive_cost(talent, cost)
    return max(0, cost - talent.focused_rage.rank)
end

-- Booming Voice: -5% a rank on the four shouts and, since 4b0030a44b, Piercing Howl (DB2 12321 effect 1, -25% at rank 5, class mask 983040; Battle Shout
-- 9 at rank 2 in wowsims/forever's Fury log), applied after the flat modifiers as the client's spell mods are;
-- `focused`: the shout is in Focused Rage's mask too.
local function shout_cost(talent, cost, focused)
    if focused then
        cost = offensive_cost(talent, cost)
    end
    return cost * (1 - 0.05 * talent.booming_voice.rank)
end

-- Improved Execute's -3 / -5 (DB2 20502: -50, rank 2's); rank 1's -3 is the rank curve wowsims/forever's spell data
-- generates from the DB2 (its log charges it), not wowsims's own logic.
local IMPROVED_EXECUTE = { [0] = 0, 3, 5 }

-- The reactive spans (L138): belief windows (Families/Windows.lua), so the forecast sees them (the sim's window copy)
-- and nothing of them lives here. The client's usability flip is the truth where it can answer (the engine's rule,
-- Spec.lua RegisterReaction); the outcome reactions time the span from its row (the row's own time: a held avoid's row
-- arrives late, R46) and open what the flip cannot show. `reopen`: a flip still true past the span (a second avoid,
-- kill or proc the client counts) opens it again, unless our cast spent it. These functions run in the belief's `now`
-- context.

-- Overpower's window (1282733, 5 s from our dodged swing or strike; Bloodthrill's proc opens it too). The client answers
-- only in Battle Stance: its plain no there is the truth; its short-of-rage answer tells nothing (the window's second
-- cost row, see usableNow). Out of the stance the dodge reaction alone opens it, as Fury's weave needs. A target change
-- ends it (its dodge was on that target, as Classic's origin/classic:Classic/Warrior.lua:400-456).
local function overpowerSeen()
    local r = knownRank(OVERPOWER)
    if r == 0 then
        return false
    end
    local usable, short = IsSpellUsable(OVERPOWER[r])
    if clientInBattle() and usable == true then
        return true
    elseif clientInBattle() and short ~= true then
        return false
    end
    return window.overpower.up -- no answer: the window holds as it is
end
spec:RegisterWindow("overpower", {
    evaluator = overpowerSeen,
    duration = 5,
    close_on_false = true,
    reopen = true,
    reset_on_target_change = true,
})
-- A dodge row can be another player's credited to our cast: in Battle Stance the client's plain no refuses it.
spec:RegisterReaction("overpower_dodge", {
    who = "target",
    outcome = "dodge",
    now = function()
        local r = knownRank(OVERPOWER)
        if r == 0 then
            return
        end
        local usable, short = IsSpellUsable(OVERPOWER[r])
        if not clientInBattle() or usable == true or short == true then
            closeWindow("overpower") -- the newest dodge restarts it, from its row
            openWindow("overpower")
        end
    end,
})

-- Revenge's window (Defensive State 5302, 5 s from a dodge, parry or block on us; a partly blocked swing too, as in game
-- and in wowsims, sim/warrior/revenge.go:31: the reaction's `block` covers BLOCKED): usable, or short only of rage.
local function revengeSeen()
    return reactive(REVENGE)
end
spec:RegisterWindow("revenge", { evaluator = revengeSeen, duration = 5, close_on_false = true, reopen = true })
local function revengeAvoid()
    if reactive(REVENGE) then
        closeWindow("revenge") -- the newest avoid restarts it, from its row
        openWindow("revenge")
    end
end
for _, outcome in ipairs({ "dodge", "parry", "block" }) do
    spec:RegisterReaction("revenge_" .. outcome, { who = "player", outcome = outcome, now = revengeAvoid })
end

-- Victory Rush's window (Victorious 402975, 20 s from a kill that yields XP or honor): IsSpellUsable ignores the
-- cooldown, so its flip is the kill. It outlasts combat (mob to mob): `reopen` opens it again after combat end.
local function victorySeen()
    return reactive(VICTORY_RUSH)
end
spec:RegisterWindow("victory_rush", { evaluator = victorySeen, duration = 20, close_on_false = true, reopen = true })

spec:RegisterHook("reset_precast", function()
    -- The stance comes from the belief's Forms source (Game/State/Sources/Forms.lua) through the aura walk.
    local hs, cl = knownRank(HEROIC_STRIKE), knownRank(CLEAVE)
    if hs > 0 and IsCurrentSpell(HEROIC_STRIKE[hs]) then
        applyBuff("heroic_strike")
    end
    if cl > 0 and IsCurrentSpell(CLEAVE[cl]) then
        applyBuff("cleave")
    end

    if talent.weaponmaster.rank > 0 then
        local mh, oh = main_hand, off_hand
        if mh.axe or mh.polearm or oh.axe or oh.polearm then
            applyBuff("weaponmaster_axe_polearm")
        end
        if mh.mace or mh.staff or oh.mace or oh.staff then
            applyBuff("weaponmaster_mace_staff")
        end
        if mh.sword or oh.sword then
            applyBuff("weaponmaster_sword")
        end
    end

    -- The windows above as the auras the priorities and the Cooldown Manager name (the translator maps 1282733, 5302 /
    -- 25288 and 402975 to them), with the belief's expiry: the forecast refuses past it.
    -- shortcut: mirrored, not read as window.<name>; upgrade when the Warrior re-pin regenerates its priorities (RP-WAR)
    if now == query_time then
        -- in Battle Stance the client's short answer withholds it (the span holds): the belief's rage floor can sit
        -- over the truth, and the client's yes is the cost check base had (Arms loop: 19 presses short of rage)
        if window.overpower.up and not (clientInBattle() and not usableNow(OVERPOWER)) then
            applyBuff("overpower_ready", window.overpower.remains)
        end
        if window.revenge.up then
            applyBuff("revenge_usable", window.revenge.remains)
        end
        if window.victory_rush.up then
            applyBuff("victorious", window.victory_rush.remains)
        end
    end
end)

-- `timeToReady` of the three stances: they share a 1 s category cooldown.
local function stanceReady()
    return max(cooldown.battle_stance.remains, cooldown.defensive_stance.remains, cooldown.berserker_stance.remains)
end

-- Reckless Swings' charges (wowsims talents_fury.go:374-420 at ab0f00e4fc): each landed white swing of either hand spends
-- one and pays 5 rage, at the swing's own time (a reaction at the landed outcome; Families/Now.lua). A Heroic Strike or
-- Cleave spends one a cast: its `now` (strikeNow below), as its swing is no white one (Events/Rows.lua T.Swallows).
spec:RegisterReaction("reckless_swings", {
    who = "target",
    outcome = "land",
    now = function()
        if buff.reckless_swings.up then
            gain(5, "rage")
            removeStack("reckless_swings")
        end
    end,
})

-- A landed Heroic Strike or Cleave (wowsims talents_fury.go:65-87 and :374-420 at ab0f00e4fc; EV-0148, EV-0138): it
-- rolls Unbridled Wrath (its expected rage; the floor gains none, as no proc is seen) and spends one Reckless Swings
-- charge for 5 rage once a cast. Paid at the cast, which comes with its swing (onNextSwing): an `onLand` would idle on
-- live (target rows secret). Its own avoid (strikeAvoid) takes both back and gives the charge back. Its Flurry charge
-- (one a cast, landed or not) is not modelled: the belief reads the swings live.
-- shortcut: one Unbridled Wrath roll a Cleave, as on one target (wowsims rolls each target it lands on: a second target
-- is a roll short, the low side); upgrade with the belief's enemy count if a pack line reads rage after a Cleave.
local strikeWrath, strikeCharge = 0, 0 -- the latest strike's Unbridled Wrath rage and its charge's expiry (0: none)
local function strikeNow()
    strikeWrath = wrathRage(talent.unbridled_wrath.rank)
    strikeCharge = 0
    if strikeWrath > 0 then
        gain(strikeWrath, "rage", wrathWidth(talent.unbridled_wrath.rank)) -- the floor none, the top a whole proc
    end
    if buff.reckless_swings.up then
        strikeCharge = buff.reckless_swings.expires
        gain(5, "rage")
        removeStack("reckless_swings")
    end
end
local function strikeAvoid()
    if strikeWrath > 0 then
        spend(strikeWrath, "rage")
    end
    if strikeCharge > now then -- the charge back, to the aura's own expiry
        spend(5, "rage")
        addStack("reckless_swings", strikeCharge - now)
    end
    strikeWrath, strikeCharge = 0, 0
end

spec:RegisterAbilities({
    battle_shout = {
        id = 6673,
        copy = rest(BATTLE_SHOUT),
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = function()
            return shout_cost(talent, 10)
        end,
        spendType = "rage",

        startsCombat = false,
        known = knows(BATTLE_SHOUT),

        now = function()
            applyBuff("battle_shout")
        end,

        handler = function()
            applyBuff("battle_shout")
        end,
    },

    battle_stance = {
        id = 2457,
        cast = 0,
        cooldown = 1,
        gcd = "off",

        startsCombat = false,
        known = knows({ 2457 }),
        nobuff = "battle_stance",
        timeToReady = stanceReady,

        -- what the cast did to the now-state, in the belief's context (spec §12a)
        now = function()
            removeBuff("defensive_stance")
            removeBuff("berserker_stance")
            local lost = stanceLost(rage, stanceKeep(talent.improved_tactical_mastery.rank))
            if lost > 0 then
                spend(lost, "rage")
            end
            applyBuff("battle_stance")
        end,

        handler = function()
            swap_stance("battle_stance")
        end,
    },

    berserker_rage = {
        id = 18499,
        cast = 0,
        cooldown = 30,
        gcd = "spell",

        startsCombat = false,
        known = knows({ 18499 }),
        form = "berserker_stance",

        -- what the cast did to the now-state, in the belief's context (spec §12a)
        now = function()
            applyBuff("berserker_rage")
            if talent.gore_drinker.rank > 0 then
                applyBuff("gore_drinker", nil, 3)
            end
            if talent.improved_berserker_rage.enabled then
                gain(5 * talent.improved_berserker_rage.rank, "rage")
            end
        end,

        handler = function()
            applyBuff("berserker_rage")
            if talent.gore_drinker.rank > 0 then
                applyBuff("gore_drinker", nil, 3)
            end
            -- wowsims spell data curve {50, 100} tenths: 5 / 10 rage (the DB2's 100 on rank 1 is not it; wowsims wins)
            if talent.improved_berserker_rage.enabled then
                gain(5 * talent.improved_berserker_rage.rank, "rage")
            end
        end,
    },

    berserker_stance = {
        id = 2458,
        cast = 0,
        cooldown = 1,
        gcd = "off",

        startsCombat = false,
        known = knows({ 2458 }),
        nobuff = "berserker_stance",
        timeToReady = stanceReady,

        -- what the cast did to the now-state, in the belief's context (spec §12a)
        now = function()
            removeBuff("battle_stance")
            removeBuff("defensive_stance")
            local lost = stanceLost(rage, stanceKeep(talent.improved_tactical_mastery.rank))
            if lost > 0 then
                spend(lost, "rage")
            end
            applyBuff("berserker_stance")
        end,

        handler = function()
            swap_stance("berserker_stance")
        end,
    },

    -- 10 rage now (DB2: energize 100), then 10 over 10 s from its aura (the resource's bloodrage entry). Its health
    -- cost is not simulated: the player's health is secret on Forever.
    bloodrage = {
        id = 2687,
        cast = 0,
        cooldown = 60,
        gcd = "off",

        startsCombat = false,
        known = knows({ 2687 }),

        -- what the cast did to the now-state, in the belief's context (spec §12a)
        now = function()
            gain(10 * (1 + 0.25 * talent.improved_bloodrage.rank), "rage")
            applyBuff("bloodrage")
            if talent.gore_drinker.rank > 0 then
                applyBuff("gore_drinker", nil, 3)
            end
        end,

        handler = function()
            -- 12301 (in-game tooltip): +25% of the rage Bloodrage generates a rank.
            gain(10 * (1 + 0.25 * talent.improved_bloodrage.rank), "rage")
            applyBuff("bloodrage")
            if talent.gore_drinker.rank > 0 then
                applyBuff("gore_drinker", nil, 3)
            end
        end,
    },

    bloodthirst = {
        id = 23881,
        copy = rest(BLOODTHIRST),
        cast = 0,
        cooldown = 6,
        gcd = "spell",

        spend = function()
            return offensive_cost(talent, 30)
        end,
        spendType = "rage",

        talent = "bloodthirst",
        startsCombat = true,
        refundOnAvoid = true, -- wowsims talents_fury.go; DB2 Discount Power On Miss
        known = knows(BLOODTHIRST),

        now = function()
            if talent.gore_drinker.rank > 0 then
                applyBuff("gore_drinker", nil, 3)
            end
        end,

        handler = function()
            if talent.gore_drinker.rank > 0 then
                applyBuff("gore_drinker", nil, 3)
            end
        end,
    },

    challenging_shout = {
        id = 1161,
        expects = "debuff", -- no damage (DB2, wowsims): its ticket takes its own avoid only
        cast = 0,
        cooldown = 600,
        gcd = "spell",

        spend = function()
            return shout_cost(talent, 5, true)
        end,
        spendType = "rage",

        startsCombat = true,
        known = knows({ 1161 }),
        toggle = "defensives",

        now = function()
            applyDebuff("target", "challenging_shout")
        end,

        handler = function()
            applyDebuff("target", "challenging_shout")
        end,
    },

    charge = {
        id = 100,
        copy = rest(CHARGE),
        -- no damage (DB2, wowsims charge.go): its ticket takes its own avoid only. The stun lands when the charge
        -- arrives, so its speed widens the verdict's window for it alone (cdm-facts fix round 1 I3).
        -- shortcut: 21 yd/s is Feral Charge's (one 863 ms sample, Druid.lua), borrowed, unmeasured; upgrade with a probe
        -- pairing distance with the stun's light
        expects = "debuff",
        velocity = 21,
        cast = 0,
        cooldown = 15,
        gcd = "off",

        startsCombat = true,
        known = knows(CHARGE),
        -- Vanguard: Charge also in Defensive Stance (Forever, 1310317)
        form = function()
            if talent.vanguard.enabled and buff.defensive_stance.up then
                return "defensive_stance"
            end
            return "battle_stance"
        end,

        -- The spell's own range check: exact, where target.minR/maxR are only the coarse bracket (VS.TargetRange).
        usable = function()
            return combat == 0 and not action.rend.in_range, "cannot be in combat; target must be outside melee range"
        end,

        -- what the cast did to the now-state, in the belief's context (spec §12a)
        now = function()
            gain((CHARGE_RAGE[knownRank(CHARGE)] or 9) + 3 * talent.improved_charge.rank, "rage")
            applyDebuff("target", "charge_stun")
        end,

        handler = function()
            setDistance(7)
            if not target.is_boss then
                applyDebuff("target", "charge_stun")
            end
            gain((CHARGE_RAGE[knownRank(CHARGE)] or 9) + 3 * talent.improved_charge.rank, "rage")
        end,
    },

    cleave = {
        id = 845,
        copy = rest(CLEAVE),
        cast = 0,
        cooldown = 0,
        gcd = "off",

        spend = function()
            return offensive_cost(talent, 20)
        end,
        spendType = "rage",

        startsCombat = true,
        onNextSwing = true, -- The belief: paid at the main hand's next swing, which then brings no rage
        known = knows(CLEAVE),
        now = strikeNow,
        onAvoid = strikeAvoid,

        usable = function()
            return not buff.heroic_strike.up and not buff.cleave.up, "a strike is already queued"
        end,

        handler = function()
            applyBuff("cleave")
        end,
    },

    concussion_blow = {
        id = 12809,
        cast = 0,
        cooldown = 45,
        gcd = "off",

        spend = function()
            return offensive_cost(talent, 10)
        end,
        spendType = "rage",

        talent = "concussion_blow",
        startsCombat = true,
        refundOnAvoid = true, -- wowsims talents_protection.go; DB2 Discount Power On Miss
        known = knows({ 12809 }),

        now = function()
            applyDebuff("target", "concussion_blow")
        end,

        handler = function()
            applyDebuff("target", "concussion_blow")
        end,
    },

    death_wish = {
        id = 12328,
        cast = 0,
        cooldown = 180,
        gcd = "spell",

        spend = function()
            return offensive_cost(talent, 10)
        end,
        spendType = "rage",

        talent = "death_wish",
        startsCombat = true,
        known = knows({ 12328 }),
        toggle = "cooldowns",

        now = function()
            applyBuff("death_wish")
            if talent.gore_drinker.rank > 0 then
                applyBuff("gore_drinker", nil, 3)
            end
        end,

        handler = function()
            applyBuff("death_wish")
            if talent.gore_drinker.rank > 0 then
                applyBuff("gore_drinker", nil, 3)
            end
        end,
    },

    defensive_stance = {
        id = 71,
        cast = 0,
        cooldown = 1,
        gcd = "off",

        startsCombat = false,
        known = knows({ 71 }),
        nobuff = "defensive_stance",
        timeToReady = stanceReady,

        -- what the cast did to the now-state, in the belief's context (spec §12a)
        now = function()
            removeBuff("battle_stance")
            removeBuff("berserker_stance")
            local lost = stanceLost(rage, stanceKeep(talent.improved_tactical_mastery.rank))
            if lost > 0 then
                spend(lost, "rage")
            end
            applyBuff("defensive_stance")
        end,

        handler = function()
            swap_stance("defensive_stance")
        end,
    },

    demoralizing_shout = {
        id = 1160,
        expects = "debuff", -- no damage (DB2, wowsims): its ticket takes its own avoid only
        copy = rest(DEMORALIZING_SHOUT),
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = function()
            return shout_cost(talent, 10, true)
        end,
        spendType = "rage",

        startsCombat = true,
        known = knows(DEMORALIZING_SHOUT),

        -- what the cast did to the now-state, in the belief's context (spec §12a)
        now = function()
            applyDebuff("target", "demoralizing_shout")
        end,

        handler = function()
            applyDebuff("target", "demoralizing_shout")
            active_dot.demoralizing_shout = active_enemies
        end,
    },

    disarm = {
        id = 676,
        expects = "debuff", -- no damage (DB2, wowsims): its ticket takes its own avoid only
        cast = 0,
        -- Improved Disarm (12313): -7 / -13 / -20 s (the pin's spell data curve)
        cooldown = function()
            return 60 - IMPROVED_DISARM[talent.improved_disarm.rank]
        end,
        gcd = "spell",

        spend = function()
            return offensive_cost(talent, 20)
        end,
        spendType = "rage",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims disarm.go; DB2 Discount Power On Miss
        known = knows({ 676 }),
        toggle = "defensives",
        form = "defensive_stance",

        now = function()
            applyDebuff("target", "disarm")
        end,

        handler = function()
            applyDebuff("target", "disarm")
        end,
    },

    -- Usable below 20% health: the target's health is secret on Forever, so the window is the plain usability read.
    execute = {
        id = 5308,
        copy = rest(EXECUTE),
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = function()
            return offensive_cost(talent, 15 - IMPROVED_EXECUTE[talent.improved_execute.rank])
        end,
        spendType = "rage",

        startsCombat = true,
        -- An avoid costs the base rage alone, none of it back, and keeps the extra rage (wowsims execute.go at e4ef929e54,
        -- 7025f28b98: 36 avoided Executes in in-game logs), so no `refundOnAvoid`; the extra the `now` below spent
        -- comes back on the avoid (L1237).
        refundNowOnAvoid = true,
        known = knows(EXECUTE),
        nobuff = "defensive_stance",
        healthGate = 0.2, -- usable at or below 20% of the target's health: the belief's target health reads it

        usable = function()
            return reactive(EXECUTE), "requires target health under 20 percent"
        end,

        -- the belief's side of the handler: the rest after the cost goes into the strike (wowsims execute.go; gaps.md
        -- "Execute floor": with the cost alone the floor stayed above the truth); the band's top, so est, lo and hi
        -- all reach 0 (each clamps there)
        now = function()
            spend(rage.hi, "rage")
        end,

        handler = function()
            spend(rage.lo, "rage") -- the rest of the rage goes into the strike (the sim's floor, border batch 2)
        end,
    },

    hamstring = {
        id = 1715,
        copy = rest(HAMSTRING),
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = function()
            return offensive_cost(talent, 10)
        end,
        spendType = "rage",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims hamstring.go; DB2 Discount Power On Miss
        known = knows(HAMSTRING),
        nobuff = "defensive_stance",

        -- what the cast did to the now-state, in the belief's context (spec §12a)
        now = function()
            applyDebuff("target", "hamstring")
        end,

        handler = function()
            applyDebuff("target", "hamstring")
        end,
    },

    heroic_strike = {
        id = 78,
        copy = rest(HEROIC_STRIKE),
        cast = 0,
        cooldown = 0,
        gcd = "off",

        -- Improved Heroic Strike: -1 a rank
        spend = function()
            return offensive_cost(talent, 15 - talent.improved_heroic_strike.rank)
        end,
        spendType = "rage",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims heroic_strike_cleave.go; DB2 Discount Power On Miss
        -- The belief: paid at the main hand's next swing, which then brings no rage. Hekili's own simulation ignores
        -- onNextSwing: it spends the cost at the press and still adds the replaced swing's rage, so its forward
        -- projection is one swing of rage optimistic per queued strike until the belief's next drain corrects the
        -- belief (checkpoint Q9). Cleave alike.
        onNextSwing = true,
        known = knows(HEROIC_STRIKE),
        now = strikeNow,
        onAvoid = strikeAvoid,

        usable = function()
            return not buff.heroic_strike.up and not buff.cleave.up, "a strike is already queued"
        end,

        handler = function()
            applyBuff("heroic_strike")
        end,
    },

    intercept = {
        id = 20252,
        copy = rest(INTERCEPT),
        -- The stun lands when the charge arrives: Charge's velocity (cdm-facts fix round 1 I3). Its damage is the stun's
        -- (wowsims intercept.go), at the arrival; the ticket takes its avoid only, so the stun's own wound (a secret
        -- amount on live: background) or crit row (routed by kind) goes to nobody's ticket.
        expects = "debuff",
        velocity = 21,
        cast = 0,
        -- Improved Intercept (20504): -5 s a rank
        cooldown = function()
            return 30 - 5 * talent.improved_intercept.rank
        end,
        gcd = "off",

        spend = function()
            return offensive_cost(talent, 10)
        end,
        spendType = "rage",

        startsCombat = true,
        known = knows(INTERCEPT),
        form = "berserker_stance",

        -- The spell's own range check: exact, where target.minR/maxR are only the coarse bracket (VS.TargetRange).
        usable = function()
            return action.intercept.in_range, "target must be within Intercept's range"
        end,

        -- what the cast did to the now-state, in the belief's context (spec §12a)
        now = function()
            applyDebuff("target", "intercept_stun")
        end,

        handler = function()
            setDistance(7)
            applyDebuff("target", "intercept_stun")
        end,
    },

    intimidating_shout = {
        id = 5246,
        expects = "debuff", -- no damage (DB2, wowsims): its ticket takes its own avoid only
        cast = 0,
        cooldown = 180,
        gcd = "spell",

        spend = function()
            return shout_cost(talent, 25, true)
        end,
        spendType = "rage",

        startsCombat = true,
        known = knows({ 5246 }),

        now = function()
            applyDebuff("target", "intimidating_shout")
        end,

        handler = function()
            applyDebuff("target", "intimidating_shout")
        end,
    },

    -- Classic also raised the simulated maximum health; the player's health is secret on Forever.
    last_stand = {
        id = 12975,
        cast = 0,
        cooldown = 180,
        gcd = "off",

        talent = "last_stand",
        startsCombat = false,
        known = knows({ 12975 }),
        toggle = "defensives",

        now = function()
            applyBuff("last_stand")
        end,

        handler = function()
            applyBuff("last_stand")
        end,
    },

    mocking_blow = {
        id = 694,
        copy = rest(MOCKING_BLOW),
        cast = 0,
        cooldown = 120,
        gcd = "spell",

        spend = function()
            return offensive_cost(talent, 10)
        end,
        spendType = "rage",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims mocking_blow.go; DB2 Discount Power On Miss
        known = knows(MOCKING_BLOW),
        form = "battle_stance",

        now = function()
            applyDebuff("target", "mocking_blow")
        end,

        handler = function()
            applyDebuff("target", "mocking_blow")
        end,
    },

    mortal_strike = {
        id = 12294,
        copy = rest(MORTAL_STRIKE),
        cast = 0,
        cooldown = 6,
        gcd = "spell",

        spend = function()
            return offensive_cost(talent, 30)
        end,
        spendType = "rage",

        talent = "mortal_strike",
        startsCombat = true,
        refundOnAvoid = true, -- wowsims talents_arms.go; DB2 Discount Power On Miss
        known = knows(MORTAL_STRIKE),

        now = function()
            applyDebuff("target", "mortal_strike")
        end,

        handler = function()
            applyDebuff("target", "mortal_strike")
        end,
    },

    overpower = {
        id = 7384,
        copy = rest(OVERPOWER),
        cast = 0,
        cooldown = 5,
        gcd = "spell",

        spend = function()
            return offensive_cost(talent, 5)
        end,
        spendType = "rage",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims overpower.go; DB2 Discount Power On Miss
        known = knows(OVERPOWER),
        form = "battle_stance",
        -- (ruling 36) a strict sequence's default start test (no start_on_first) may pass it out of Battle Stance when
        -- the sequence's first member is the stance (Arms battle_stance_overpower)
        sequence_ignore = { "form" },

        usable = function()
            return buff.overpower_ready.up, "only usable after dodging"
        end,

        now = function()
            closeWindow("overpower") -- the cast spends the window (L138)
        end,

        handler = function()
            removeBuff("overpower_ready")
        end,
    },

    piercing_howl = {
        id = 12323,
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        -- Focused Rage's class mask names it (29787, unchanged between the pins: the old kit missed it) and, since
        -- 4b0030a44b, Booming Voice's does too (12321's mask gained its bit)
        spend = function()
            return shout_cost(talent, 10, true)
        end,
        spendType = "rage",

        talent = "piercing_howl",
        startsCombat = true,
        known = knows({ 12323 }),

        -- what the cast did to the now-state, in the belief's context (spec §12a)
        now = function()
            applyDebuff("target", "piercing_howl")
        end,

        handler = function()
            applyDebuff("target", "piercing_howl")
        end,
    },

    pummel = {
        id = 6552,
        copy = rest(PUMMEL),
        cast = 0,
        cooldown = 10,
        gcd = "spell", -- the DB2's (start recovery 1500 ms); Classic had it off the GCD (checkpoint question)

        spend = function()
            return offensive_cost(talent, 10)
        end,
        spendType = "rage",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims pummel.go; DB2 Discount Power On Miss
        known = knows(PUMMEL),
        toggle = "interrupts",
        form = "berserker_stance",
        debuff = "casting",
        readyTime = state.timeToInterrupt,

        handler = function()
            interrupt()
        end,
    },

    -- Fury talent (1329555, new at 4b0030a44b): 15 s cooldown, a 1 s GCD, 25% of base health (unsimulated, like
    -- Bloodrage's: the player's health is secret) for 4 charges in 8 s; each white swing spends one and gives 5 rage.
    -- The belief pays it at each landed white swing (the reckless_swings reaction), not at the cast; Hekili's own
    -- forecast does not see it (the reaction is belief-only).
    reckless_swings = {
        id = 1329555,
        cast = 0,
        cooldown = 15,
        gcd = "spell",
        gcdTime = 1,

        startsCombat = false,
        talent = "reckless_swings",
        known = knows({ 1329555 }),

        now = function()
            applyBuff("reckless_swings", nil, 4)
            if talent.gore_drinker.rank > 0 then
                applyBuff("gore_drinker", nil, 3)
            end
        end,

        handler = function()
            applyBuff("reckless_swings", nil, 4)
            if talent.gore_drinker.rank > 0 then
                applyBuff("gore_drinker", nil, 3)
            end
        end,
    },

    recklessness = {
        id = 1719,
        cast = 0,
        cooldown = 1800,
        gcd = "spell",

        startsCombat = false,
        known = knows({ 1719 }),
        toggle = "cooldowns",
        form = "berserker_stance",

        now = function()
            applyBuff("recklessness")
        end,

        handler = function()
            applyBuff("recklessness")
        end,
    },

    rend = {
        id = 772,
        copy = rest(REND),
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = function()
            return offensive_cost(talent, 10)
        end,
        spendType = "rage",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims rend.go; DB2 Discount Power On Miss
        known = knows(REND),
        nobuff = "berserker_stance",
        sequence_ignore = { "nobuff" }, -- (ruling 36) as Overpower's: Arms battle_stance_rend

        -- what the cast did to the now-state, in the belief's context (spec §12a)
        now = function()
            applyDebuff("target", "rend", REND_DURATION[knownRank(REND)] or 9)
        end,

        handler = function()
            applyDebuff("target", "rend")
        end,
    },

    retaliation = {
        id = 20230,
        cast = 0,
        cooldown = 900,
        gcd = "spell",

        startsCombat = false,
        known = knows({ 20230 }),
        toggle = "cooldowns",
        form = "battle_stance",

        now = function()
            applyBuff("retaliation", nil, 30)
        end,

        handler = function()
            applyBuff("retaliation", nil, 30)
        end,
    },

    revenge = {
        id = 6572,
        copy = rest(REVENGE),
        cast = 0,
        cooldown = 5,
        gcd = "spell",

        spend = function()
            return offensive_cost(talent, 5)
        end,
        spendType = "rage",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims revenge.go; DB2 Discount Power On Miss
        known = knows(REVENGE),

        form = "defensive_stance",
        buff = "revenge_usable",

        handler = function()
            removeBuff("revenge_usable")
        end,
    },

    shield_bash = {
        id = 72,
        copy = rest(SHIELD_BASH),
        cast = 0,
        cooldown = 12,
        gcd = "spell", -- the DB2's (start recovery 1500 ms); Classic had it off the GCD (checkpoint question)

        spend = function()
            return offensive_cost(talent, 10)
        end,
        spendType = "rage",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims shield_bash.go; DB2 Discount Power On Miss
        known = knows(SHIELD_BASH),
        toggle = "interrupts",
        form = function()
            return buff.battle_stance.up and "battle_stance" or "defensive_stance"
        end,
        equipped = "shield",
        debuff = "casting",
        readyTime = state.timeToInterrupt,

        now = function()
            if talent.improved_shield_bash.rank >= 1 then
                applyDebuff("target", "shield_bash_silenced")
            end
        end,

        handler = function()
            interrupt()
            if talent.improved_shield_bash.rank >= 1 then
                applyDebuff("target", "shield_bash_silenced")
            end
        end,
    },

    shield_block = {
        id = 2565,
        cast = 0,
        cooldown = 5,
        gcd = "off",

        spend = 10,
        spendType = "rage",

        startsCombat = false,
        known = knows({ 2565 }),
        form = "defensive_stance",
        equipped = "shield",

        now = function()
            applyBuff("shield_block", nil, 2)
        end,

        handler = function()
            applyBuff("shield_block", nil, 2)
        end,
    },

    shield_slam = {
        id = 23922,
        copy = rest(SHIELD_SLAM),
        cast = 0,
        cooldown = 6,
        gcd = "spell",

        spend = function()
            return offensive_cost(talent, 20)
        end,
        spendType = "rage",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims talents_protection.go; DB2 Discount Power On Miss
        known = knows(SHIELD_SLAM),
        equipped = "shield",
    },

    shield_wall = {
        id = 871,
        cast = 0,
        -- Improved Shield Wall (12312): -330 s a rank (the pin's curve, 900 -> 570 / 240; the 240 is unmeasured in game)
        cooldown = function()
            return 900 - 330 * talent.improved_shield_wall.rank
        end,
        gcd = "spell", -- the DB2's (start recovery 1500 ms); Classic had it off the GCD (checkpoint question)

        startsCombat = false,
        known = knows({ 871 }),
        toggle = "defensives",
        form = "defensive_stance",
        equipped = "shield",

        now = function()
            applyBuff("shield_wall")
        end,

        handler = function()
            applyBuff("shield_wall")
        end,
    },

    -- Forever gave Slam a 15 s cooldown (wowsims/forever's category recovery from 4b0030a44b, 18 s before: hotfix 113600)
    -- and a rank 1 at level 20.
    slam = {
        id = 1240193,
        copy = rest(SLAM),
        -- Improved Slam (12862, wowsims/forever's curves at 4b0030a44b): the cast and the GCD 0.25 s a rank shorter (1 s
        -- at 2/2: wowsims's log) and the cooldown 2.5 s a rank (10 s at 2/2); at 2/2 Slam no longer delays the swing (its
        -- tooltip), and this kit models no delay either way
        cast = function()
            return 1.5 - 0.25 * talent.improved_slam.rank
        end,
        cooldown = function()
            return 15 - 2.5 * talent.improved_slam.rank
        end,
        gcd = "spell",
        gcdTime = function()
            return talent.improved_slam.enabled and 1.5 - 0.25 * talent.improved_slam.rank or nil
        end,

        spend = function()
            return offensive_cost(talent, 15)
        end,
        spendType = "rage",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims slam.go; DB2 Discount Power On Miss
        known = knows(SLAM),
    },

    -- Forever: a strike with a 20 s cooldown, an Arms talent (node 1310222; the DB2's level 1 is not the gate).
    spearing_strike = {
        id = 1310222,
        cast = 0,
        cooldown = 20,
        gcd = "spell",

        spend = function()
            return offensive_cost(talent, 15)
        end,
        spendType = "rage",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims talents_arms.go; DB2 Discount Power On Miss
        talent = "spearing_strike",
        known = knows({ 1310222 }),
        form = "battle_stance",
    },

    sunder_armor = {
        id = 7386,
        expects = "debuff", -- no damage (DB2, wowsims): its ticket takes its own avoid only
        copy = rest(SUNDER_ARMOR),
        cast = 0,
        cooldown = 0,
        gcd = "spell",

        spend = function()
            return offensive_cost(talent, 15 - talent.improved_sunder_armor.rank)
        end,
        spendType = "rage",

        startsCombat = true,
        refundOnAvoid = true, -- wowsims sunder_armor.go; DB2 Discount Power On Miss
        known = knows(SUNDER_ARMOR),

        -- what the cast did to the now-state, in the belief's context (spec §12a)
        now = function()
            applyDebuff("target", "sunder_armor", nil, min(5, debuff.sunder_armor.stack + 1))
        end,

        handler = function()
            applyDebuff("target", "sunder_armor", nil, min(5, debuff.sunder_armor.stack + 1))
        end,
    },

    sweeping_strikes = {
        id = 12292,
        cast = 0,
        cooldown = 30,
        gcd = "off",

        spend = 30,
        spendType = "rage",

        talent = "sweeping_strikes",
        startsCombat = false,
        known = knows({ 12292 }),
        form = "battle_stance",
        toggle = "cooldowns",

        now = function()
            applyBuff("sweeping_strikes", nil, 5)
        end,

        handler = function()
            applyBuff("sweeping_strikes", nil, 5)
        end,
    },

    taunt = {
        id = 355,
        expects = "debuff", -- no damage (DB2, wowsims): its ticket takes its own avoid only
        cast = 0,
        cooldown = 8,
        gcd = "off",

        startsCombat = true,
        known = knows({ 355 }),
        form = "defensive_stance",

        now = function()
            applyDebuff("target", "taunt")
        end,

        handler = function()
            applyDebuff("target", "taunt")
        end,
    },

    thunder_clap = {
        id = 6343,
        copy = rest(THUNDER_CLAP),
        cast = 0,
        cooldown = 6,
        gcd = "spell",

        spend = function()
            return offensive_cost(talent, 20 - 2 * talent.improved_thunder_clap.rank)
        end,
        spendType = "rage",

        startsCombat = true,
        known = knows(THUNDER_CLAP),
        nobuff = "berserker_stance",

        -- what the cast did to the now-state, in the belief's context (spec §12a)
        now = function()
            applyDebuff("target", "thunder_clap", THUNDER_CLAP_DURATION[knownRank(THUNDER_CLAP)] or 10)
        end,

        handler = function()
            applyDebuff("target", "thunder_clap")
            active_dot.thunder_clap = min(active_enemies, 4 + active_dot.thunder_clap)
        end,
    },

    -- Forever: usable within Victorious (20 s) after a kill that yields experience or honor; free, 30 s cooldown (DB2 402927).
    victory_rush = {
        id = 402927,
        cast = 0,
        cooldown = 30,
        gcd = "spell",

        startsCombat = true,
        known = knows(VICTORY_RUSH),

        usable = function()
            return buff.victorious.up, "only usable after a kill"
        end,

        -- what the cast did to the now-state, in the belief's context (spec §12a): the cast spends the window (L138)
        now = function()
            closeWindow("victory_rush")
        end,

        handler = function()
            removeBuff("victorious") -- confirmed in game (user, 2026-10-18)
        end,
    },

    whirlwind = {
        id = 1680,
        cast = 0,
        -- Improved Whirlwind (1310315): -1 s a rank (wowsims/forever's curve {-1000, -2000}, misc 11)
        cooldown = function()
            return 10 - talent.improved_whirlwind.rank
        end,
        gcd = "spell",

        spend = function()
            return offensive_cost(talent, 25)
        end,
        spendType = "rage",

        startsCombat = true,
        known = knows(WHIRLWIND),
        form = "berserker_stance",
    },
})

-- The rage a stance swap would leave (swap_stance's rule: the rage now, up to what is kept), for a priority's guard:
-- Tactical Mastery is a passive, which no priority can read (Fury's overpower_weaving guard, the user's ruling
-- 2026-10-21).
spec:RegisterStateExpr("stance_rage_kept", function()
    local keep = stanceKeep(talent.improved_tactical_mastery.rank)
    if rage.lo < keep then -- the sim's floor, as every APL read (border batch 2)
        return rage.lo
    end
    return keep
end)

-- The execute phase: Execute's plain usability window (the target's health is secret on Forever).
spec:RegisterStateExpr("execute_phase", function()
    return reactive(EXECUTE)
end)

-- The time to the next main-hand swing, ported from Hekili's Classic profile (Classic/Warrior.lua:462-575, without its
-- debug lines); the Slam weave reads it.
spec:RegisterStateExpr("mainhand_remains", function()
    -- out of combat no swing runs (nextMH is 0): anchor it at this evaluation, or its phase free-runs with the clock
    local mh = (nextMH == 0 and combat == 0) and now or nextMH
    if now == query_time then
        local real = mh - now
        return real > 0 and real or 0
    end
    if query_time <= mh then
        return mh - query_time
    end
    if mainhand_speed <= 0 then
        return 0
    end -- no swing speed read yet
    return mainhand_speed - (query_time - mh) % mainhand_speed
end)

-- The time to the next off-hand swing (translator-5: wowsims's MeleeAuto is the earlier hand), mainhand_remains's clock
-- on the off hand; with no off-hand weapon that hand never swings: 3600 s, so min() takes the main hand.
spec:RegisterStateExpr("offhand_remains", function()
    if offhand_speed <= 0 then
        return 3600 -- no off-hand weapon: that hand never swings (wowsims's NeverExpires)
    end
    local oh = (nextOH == 0 and combat == 0) and now or nextOH
    if now == query_time then
        local real = oh - now
        return real > 0 and real or 0
    end
    if query_time <= oh then
        return oh - query_time
    end
    return offhand_speed - (query_time - oh) % offhand_speed
end)

-- BEGIN generated settings: `make wowsims-settings` writes these lines from tools/wowsims/settings/warrior.lua
-- (edit that file, not these lines; tests/Forever/settings_generated_spec.lua)
local SETTINGS_SECTIONS = {
    rotation = { name = L["Rotation"], desc = L["Which abilities the priority recommends."] },
}
spec:RegisterSetting("sunder_armor", "help", {
    type = "select",
    name = "{spell:7386}",
    desc = L["None: never uses {spell:7386}. Help: stacks {spell:7386} to 5 on a single target. Maintain: also refreshes it before it runs out."],
    values = { none = L["None"], help = L["Help"], maintain = L["Maintain"] },
    sorting = { "none", "help", "maintain" },
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "sunder_armor",
}, "fury", "arms")
spec:RegisterSetting("overpower_weaving", true, {
    type = "toggle",
    name = L["{spell:7384} Weaving"],
    desc = L["Swaps to {spell:2457} for {spell:7384} when it becomes usable, then back to {spell:2458}."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "overpower",
}, "fury")
-- END generated settings

-- The wowsims.com priorities' switches (each .simc header's Setting lines), on the specs whose priority reads them.
-- Their keys keep the wowsims_ prefix (saved values); the text is the player's (SET-D); in the generated block's
-- Rotation card, after it (SET-D3 M7: one card title above them all).
spec:RegisterSetting("wowsims_recklessness", false, {
    type = "toggle",
    name = L["Use {spell:1719}"],
    desc = L["Recommends {spell:1719} when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it. Only with Stance Dance on."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "recklessness",
}, "arms")

-- on by default since the re-pin a4bb3482df (the Arms list's own default; owner-approved D-row): a saved value is kept
spec:RegisterSetting("wowsims_stance_dance", true, {
    type = "toggle",
    name = L["Stance Dance"],
    desc = L["Fights from {spell:2457}. On: leaves {spell:2458} at once for {spell:7384} or {spell:772}, and lets {spell:1719} swap to {spell:2458}. Off: goes back to {spell:2457} only when nothing else is ready."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
}, "arms")

spec:RegisterSetting("wowsims_recklessness", false, {
    type = "toggle",
    name = L["Use {spell:1719}"],
    desc = L["Recommends {spell:1719} when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "recklessness",
}, "fury")

-- Protection's execute group (re-pin a4bb3482df): both switches off, as wowsims's own list hides them
spec:RegisterSetting("wowsims_execute_swap", false, {
    type = "toggle",
    name = L["{spell:5308} Swap"],
    desc = L["Below 20% target health, swaps to {spell:2458} for {spell:5308}. Off: stays in {spell:71}."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "execute",
}, "protection")

spec:RegisterSetting("wowsims_recklessness", false, {
    type = "toggle",
    name = L["Use {spell:1719}"],
    desc = L["Recommends {spell:1719} below 20% target health, in {spell:2458} (turn on {spell:5308} Swap)."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "recklessness",
}, "protection")

spec:RegisterSetting("wowsims_rend_weave", true, {
    type = "toggle",
    name = L["{spell:772} Weave"],
    desc = L["Swaps to {spell:2457} to keep {spell:772} on a single target outside {spell:5308} range, then back to {spell:2458}."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
    spell = "rend",
}, "fury")

-- The maintenance debuffs (tools/wowsims/apl.lua rule 15; the recipes' `maintenance`): a raid's debuffs, off in game
-- (open-world mobs die before they pay off); the harness turns them on for wowsims's raid boss (its own setup, tests/Forever/helpers/harness_settings.lua).
spec:RegisterSetting("maintain_demoralizing_shout", false, {
    type = "toggle",
    name = L["Maintain {spell:1160}"],
    spell = "demoralizing_shout",
    desc = L["Keep {spell:1160} on the target, as a raid tank does. Off: the priority never shows it."],
    width = "full",
}, "protection")

spec:RegisterSetting("maintain_thunder_clap", false, {
    type = "toggle",
    name = L["Maintain {spell:6343}"],
    spell = "thunder_clap",
    desc = L["Keep {spell:6343}'s slow on the target, recasting it only when it is missing (that includes the levels before {spell:12294}). Off: the priority never " .. "shows {spell:6343}."],
    width = "full",
    section = SETTINGS_SECTIONS.rotation,
}, "arms")

-- (L1808, owner "Setting per line") the health thresholds of Protection's defensive lines, wowsims's values (the
-- Healthstone's is the shared content's, on every spec)
for _, s in ipairs({
    { key = "last_stand_health", default = 40, ability = "last_stand" },
    { key = "shield_wall_health", default = 35, ability = "shield_wall" },
}) do
    spec:RegisterSetting(s.key, s.default, spec:HealthOption(s.ability), "protection")
end
-- (X4) the defensive racials' thresholds: every pack's low-health line (translator rule 13, Protection Warrior's 50%),
-- every spec, shown to that race alone (L1839 (b), the race its `known` reads)
for _, r in ipairs({ { "stoneform", "dwarf" }, { "shatter_curse", "orc" } }) do
    local option = spec:HealthOption(r[1])
    option.hidden = function()
        return state.race[r[2]] ~= true
    end
    spec:RegisterSetting(r[1] .. "_health", 50, option)
end

-- The four priorities, written by `make packs` (tools/make_pack.lua) from APLs/packs.lua and APLs/*.simc; edit
-- those and run it, never these blocks (tests/Forever/warrior_spec.lua checks they match). Pick one with
-- /hekili priority <name>.
spec:RegisterPack(
    "Protection (wowsims.com)",
    20261209000,
    [[Hekili:DRvupUTns4Fl5LT2OlS96SjTjxCaAsArtrABqCaYBsMsI2sNLffiPI7wSW)2VzOOKOKiLLYD3d39qcKPg(nd)4WHZmA9UZ7ZEBJisQ3FSE16NF36vVy1QvEBLpKt92MtcpsoapKrob))h5mjnuMWYUSB2z2zrYjXIq2P5OKpKYiriAbfjPY3N5fyfyron0B7x(Pp9P3)NF6L51i6TnojkIwonQiCaT9Yl7KX0l70JTCpJt)kLFzxeDpPivEz3p9XpCzhm8LDTaPizjQEXYZeopHXx2O(LK8uXsnalGFS4FkyzZVfufNKjsHfse8mdvDI4Yosuel77GhosFqS4YU3rKKxAXKM97V)ZaiXszU4LlxEirgxeGRILDeDoGjy5K7dcE69)46O97Fba7BzS0i25mbQ7dhsHvnqtubOQprLK0ecA8GcEhLiJVS7ljI4BX3fEmLkezW)aBGKkadpGgNKblIejmgUZEzNGkLjzhGzW2VhK4HAoex5BptP5WRHNK8KJuCzJaOiFojmbWfq)nPmgm6VuWFaM0BOCbLFSe1FUGtpsWhslYOiD9HKdXY5Wk7deHebgqevvCcnfa5lK0u8NswgfiMtQxrKsKkFBbGmmWVsjPYybkI2GWru25hzL70NjjsTdqk7mWzQPaA9ZXuynkIXbzzPWZNJtqw9xPhtstUSlKatNtjaQpWk4vtfynyCyBlGi)h4KOzirQKpJjbRQqqvmZPsAmgmm0TGEIXbJ7VlPXywbmh0)rX3fzPQniqtWCl4zOrDz3VtsYKeuHwMoUiyOBhnV0cMvAmGZQMn(CCrwKIWsj5AwiGjeub6nNG77VHHQ9NZczfzkU9pvCbQCzmdxjKaGoKjQ5GaKJgE5YtJUYl4TfW(am2Dv(NlqNpLxMqXjrLOIE4GcKe(bkYwbkdabgyVfq4doBpSp4TLOonkwKZPLS9Ma09IdrHUfGZh4n)dHrBU7YV1t0VFZs4)LPuFbYu3MSFZtck2VFH5OlkYhEQGhzyhD1hjLqau3m7jLyTao3qZejFT(LhZGZTpwoTEVSiFUDRG3CQ2UaDHYLLArL1aUjeoM5x(d)0eH8wm((MWiei9SGt8zhPqOIQjb6gvvIKEs4yRaejfowR0yuFdtFkurmaXntzNntaSWhNPztHkEG)zWo1YRe2CyGcNFJgY8q5R2OdMjmG0V89ZnTqdm6BuwXZygAaV5jZQSud73WqBTQM)OvJVLrvhWRNjbeLdv9OlYA(Jt0(MiT7G3Rxe2PDvyC)qvu8)xEvAUqSTsJBUF6kNbSIVX01O3fCqm)C1nDFR43GGfvGy2e9WY59XPhlWyrz5fNorvhelVByriSNH321)eBabYTzqb560E8fNrtW8vry(r(NH0Jmh1zCWQSBSyfPSWJ95Jz4nulszVEZ9RECwziymVUSdu)cbjiT9Tf6xP9Wd1z5vpmNEcU)x8Qn3T4zZ7ePqNug4xRYjRVPGYcmonJEcU)(1TcpllZnWpesnWISRVo5q)lAyHK2M2vw9T7zHfI2xhOjni)5tMd)1KqjJ)GpVa2sTmn1D(qI2CihrJHHKHGBh1R8jSSgKcM9KiQA7s)I9qES4Ev7rvI3SV8827jLIq4GbIqQNQ5WqWriJ7x9S2(Knz31KYs9bOt60a97lxLX1)ngMylcTtEr9tlQXLBv79w4MCtwchO0vEg41HP56d1urJ2SccW2zKg)Dd)GU(8MVsBeVw73pijpBaw(Xz)BP5BSbTbbnVt8Eolju7v254yPV9AL922PCZD3uhYy9QwagMsjFD8i9AdKUVnsoYDgbrpLx9IvdsY22LDXS3CDM1iRxRzBUjGeDaTuFO8cimoyihki8ix5(BfeyDCmbUfOcLCOIz(uraS9hGsz9d5ui03eNS6EViC6h4j5ykiy5u)nWS1IpvijrKC1UEzLa(eHibtTr(TdzqkCyb3Bf(byjVY4bqqFJyz5y(yqYRlmQJM2bmgXPLnmyuIITuqa3mDi25(J(YQnARa4FxfnnRoSRUVm(65IoH53u9J8yIGoVNcmY9aB5IDanLyeaQFcXQLWx(nVTq10cq8oTwdVKwO6NxzpCGh)dv)9OzycirEVPQ(AVTDVCVC2(L95ZQdJNeuxh0mOruv1OxxOioPNoYj1KToybCy68eI32ru04utSFSvnIg)9o4pdmDBT)xQAs7LtIw7ZCzTvvM52whOaSbQaBQLGn1TQXwPjU4FUZTkJc2()fcWwrOij8dJ8WMrvMoPKrwEkQ2FCcQTP4ZPR5EfUIk)fJu5wQiDAwG7sArZ4UvoCalRX1uvTlHvnzxbQnk(9ki0n4CfcDQkwjB3yYvY2uMSsmxr)U2Th6BPvy0nMKRDhZ6RnxPTQSEYLwF1ARv2y3qhoTXofFBANOmMjLRaU7XXkGmRQCaqwRaP7HRrTlOZzqbq3dinEgkkXBRQ4cCLI3X7Yn2iPELCU8ynlUVd0UCrnQ3xjNl3ZwnaqjPlp0rsWLMLRRnDbY3yldu6Y5TugvEzQRbQYvHNlpS(TgWe1)J1KbLn4Yb1SbdMAFWUpOq0ThB7SdhvBjMuFjgr7b0rnEQZdko2khSJfd2YIryuxVNfkBU7HwdRR9rJo9NO(G86HUC3OrikT198UtT1PhgJrBLDjrPMXwHrD7qmTKMgHOWYzc)U2uT6W5ANCmTiXdJbUT(B(5zPkURVaL9lw7ANkT(TsvCYy1U5hh1nYJ(BNoWhpfnlx7ugFcvuSXM)rx10FbyXqk3RQURDk7uD6irlxQP0lIH2Pn74WWkyGEtyZdOsbvlCdSBn5s6XiHWPWq1nAY2s8k8QoN4X65w22jBovoNHr3NQxLwAAYuwW2B95uw99B75uyHwT8CkKXiA35uojoIwDIWn2K273Mtp9wgPqgJrZR(J)z2VO)BXs9AV)1]]
)
spec:RegisterPack(
    "Fury (wowsims.com)",
    20261209000,
    [[Hekili:TZvBVnUns4Fl5lETXUWVLn71S36a0T9k6w0BVI1lq)MKPLOTuTSKGiv8fGf(3(nd1BKuuYsoobT5kk2cfX5DoCi5ONeRzwF1APlHtT(88PZF3S5tVD60Pwl5petTwgtC2r2cpes2d))Fkn5HJRgEi6aZFpBSt0(rinpeerCr5So1pG)PqR1gfjlM6yT83)(V8Lp9F(Y73aYYAPNVRlnJbkZXOgE)XvCp6Xv5VBYMOe690KJRCPBiPb8JR((F7xpUcE9Xv5SN6pbvgBYbssIFuYe3y2esCaWmqWy4PX)blkC0BarNqczbGX6cphHQYNDCfX1nk8vWd7OpWgFC1ps4K3BWeg(V)0xbH4X5XS3pzYwFUx6A0QNOr6iqMGLsE761x)2VBU7Mn3cI9hIIcCJoeYqDVDBa4LqaHYav9Juc374QF3N5bk4luNDbugle(hOvsadm11up)qWS95W7WzQJRyuo3pClWr0MnafpugLqFD5bkngggEIN4VJIokkar4nH44dYfK(hdIICZILatFKMWOj7YK6)knHUJGpeKgsXa0V6V1JpAmkYOqk4T7rf5r4Cm(8dPaZWl(zkjG7XqsY1j(gHP8BrC)Oqi2s855ZIbrhGaHGfqWF1JcUbZdFzuya88bpFmu9Z0D(b(hx5qa2tOeqQpeLMuWkeyG3dZfRj8)jYeneJvc6dJ4GvLYOcNFFwKYdmSXySweuzIXDrDECfofcuWjjBPiNRJW5b0wbjngwdKeTbSjRLeh0ByJJtOzAEX6S4hnXobwj9g)nl4KaAiFS)EGR7PU2QumMgswhak(xQjRxVyYACUriiW4SHjz7ToUlM1aXWSqa1gcDPCuXxToDZMXYVDCASzwtYt4SzhGzjMzICibb2zdyh4Z4VbRsSaOWoofgzp4DLmUGvMFaws(K7Uqi5Fq(pe7W)WI8ey24sYTZNnleeOxww6LTJi7QBItMfdI0RkbvnY2nXlXEdchiZowKQFUYVscgubktyLonK5Fp12Nt3Zoh9yqmguwC6(90GSuzCbXyhcd5xDoYNga52eO(vReAojYX1gkrfUJYzNMywAOlm3ss2hLGkBy10U0ixT4vHW8ZRgG8dEhnKU3NYwmBu)0GDcDtcnZTmRPfVApXpKd)7Sug47ffJLO1f3qW(GFUI3G1Dbtb1e7dleRSRizSBAcb58Bk0D3qN8DCmr7Rh2KuMmF0ifdprA)i14q((E2YumWO1ktXPTxJuNBXghtyZkgnlF7pBw2UF1xGOozD3mzUHnDscGIHUNIqZtQqTWK4OdqkYbk5EC3uqmLrTAJQy3XussLDlI3xLnCzXCoj0HMTY(Bkv5Zginwjsq)VuNuUqs5pAh7ryuJ(RIVfaMNEfYnroPSfZf2LEGzGylTGO7wm)gft4EFhEuYd2jPqcDMeuIIIn6GdJLW4QLstI8DkIenBhd1x3n4kfpTYUE70rFB4WRgweqR0BE4mFGY4r2Rfm1ipLPTYdvKuVWaBGhmAqPa10vL4QgqxyvJGIA0Osh8DtvxfOKyymcoZWmjeanTgp0vKWs1JULEcssUtCLlnF1k8kiHSAky2ujF3ugDv4uzWY6jtlf2hW5ZkHvUUkxqdZ4uCql7D0yEz8RIsNigFqPgREFH2eor1cw8GNpumOEvsOArTSsZ(4a4yt3pEM6qqswlHLb)vEocYqFUnFz1360upScnnQOqLvDLNX34cprYr)RPp4QHdBEpKbgZuLnYBAELIXfaa)JGCYEeF69SK5ZzOFnKMVjuwOu9ueQvJfAR4ucLjf3cBdOEkL5FByd(s(RlQPKlIxdwFz5KcsWIjJAIt93MfGhS3pCiAc49rlSM3aoO8pp6UPJLM90tVuYA0hdc5JAi5S4kQVe3qSBx724ELfxG(LyyPEpbklzRvdt)AwTFlRgD6b5l)L5cUUpXz3hUPuDJv6IWchp8(JgwP3)AMnOcW)GRSrtCGdf0ME65cTkTvDRUfIqIn2ksdAY0vLQy40xuYaT5xtYWiQxStYgRQkGxvPJwzjdDWkRtBHvwFK2SsAwhj7MfMr8PTon6YTmT32QvHThLbx)dKVPSPZ46YYISdEGjQl8dtJPDD5E5oNWBQocG010Z3bS(93XdeO6vZUrlIC3SBVrBZ6fxlFnh1UXOx3Qt1Fm1XN6nA6f4(bMIog3rySup6wGjfg66OrIfBS6UfjZM7b1MpaAzBkjXTBmZcipafjSDG5eE3yzNpCgYc1f7dEw347pI2BVLSEnPJ0ZG9PClu0gsaCIdCZGoYn(vgG52D2XeUNdj5(UAMRdGSx84Hm714Hi5Ep(IoZNQvC56zthzE2VRwWZEDIR1DcOoXnYorT7mTORTh55)ExMfBHRcwyXZxY7P3tdTug)5Ohm1NBGu1Y3PoF2Ci7SAnZFNF0E(bMH8N5y0LWhpN8WhxiPrp)4VyTeEfdSgnuzGFIcgcEd5D8HF(ZcKHKFRyRpw8PT1OBPtcSTFIpbbWrJhRYId)3sPDmmjFPAT4GL6R8OfGm(88oYudhWafX1DuekhZaz8TDKX6h2a5(MoYD1roqUExh5QPdEGY4F0rzy44hi7FxhzV(raKZooJJFy68hObD7LXGo)tJ8yooIPZJKT8ihOoTU0RaueYoYP)Q(6yPW0cjPePkGs0t1yaJf9zbNeik6NIRJ(I(SCvfBf9xZ(64YOpR2X3Rb4I(zbgeGKzOx(OqTzi4qwtQa0WuzJQmKsKD0Ua0lCuia9pqE2Eq2zqmuEtcdR1nT(TBG8OJ6xz3nWaMnTNwqRG)4mmIIMpimMMkmCQqAERCeYOPv(v4(qXj7kqtUGinryM6vnkmt5QU9PEE3HGYLgdkc3PRvJ0bPISlQMoD3mHG1R0uiOYg7CsjOxKOI8MpmAht9QZhQWgRSOc0f1JpKVDSPRS0qN(f6QPIq5FZnzDO81(emRx9PESf3jTLke6XBf4WyTuCWFCV4gthYaCJqnnT2xgjnLIumZoVPL6sDquqN(AnjpOFaPPDK00ylrBTNOx6MIEwDfvgnnDzEtbNsIySEbGgZsUa4G4XGJJE2aGwA0ZZqNEKY3B5QGsUHyQqVKPE6EVAd0ZneDEoNBFsaPtpqPJ8U(4gzLR7WzXM32QpwyBa4Pv131BvR)vHvt3oJT1Ecb9tBO(5rd7NtH7hruTPTR1acKG2U3hGCu)Og6ppmcvdKqDeLqpcyc90JtO2akK4g86hXPEYD947lZdc0ruejIAnDInz028)dXmL6y1GyKiu1y7OAOzZpbypYs0fUYF)MSAPpCnN23T0dldnG70vVm0kTtLrz834lldnhRL6SnDbZwV4Nc2QYISgBQXz8DgEPUk5uaVOm)ukW2JpJsge6Ue3PURzUL4PZSs77wrwfFePIMz1dNVc6BNS3wMWA3feSD9jawbfUtB1gWE3fe8DMQ904NrsatUtAX6yX7cagptf2A0kLG0MA(5z0hrZyZ7sdoptfJ7T798)vVqW6zcTEzRNR3HqdlRLl()8F1NUdAGl5LV7RPwkK)k2rMNXgY83jqNmb6PeBoxKW0fXlRYhlhxT95T0v8hxWPXqWPmjrftsk3dprCXF(lg(t5)jgrmS1)l]]
)
spec:RegisterPack(
    "Arms (wowsims.com)",
    20261209000,
    [[Hekili:DZvFVTTnA8pl5FCTr75y7KSBjxuaA3UH1d76gAkW(pltlrhPzzjDIuXxakYN975H6nskkzkhNEyRanqvKpVYNxiP(LUC(YVS8EFcNU8tlMT47MVy21ZMnB598NsPlVpL4TL8a8qmzh8Z3NTJ98QX7t2Zc3XM6LSBcoNNIsi(iFwNhgX)y8Y1gzjlL6T8(F)9F(ZF8x)8neGxlVpi03NwqaL5zuc388kEa95vLV78njz0hPzpVYNUHKhXFE17)TF55vWRHNkipp8CuySZ3tYYctYo3pLDojnc(bmHPWtt)dws8K3bSoJeZIaL1hEobfviWbIVFs8BGh2sFIn95v)iHtUXGkm(F)XVamjGZtz3C(5peYdYxJA95AtDcWtqtjxUE9fx(9l83S5AGT)qssKFY(ygk7hEicSsWHqzGO(rkHh88QFpKfac4ZuVTruglg(livsedu110GWyqTd5W7WvQNxXOCEy8dafjB2aZ4PAVeAR3VNstHHHN4zHBPOHImq4EZiEHaFbU)HOKe4T)uE2tarFGMXOzBl46)mpJULGpeLhtrh0Ve(qaFYuKLjXuWA3HckGW5O)5hYbIHx8ZusepGHtPuM4BeQYVLWdtIbFljKxUkgLShCecsag)LakygSa8LjXrWZ7dcrx1pt3ggf(8kpcqEgLaC9PK8Sksbhd8EyTynH)pqIOXOVsm)4eoOv5mQW43v4PcafBk6RfovMyCFuMpVcxcHzWjzpqrkxNGRdOUcCAkKdKLSb0PL3t8qRHnnnJwizN1f(pAMBgKj9UWnoCsenMpnChq1JuFx1zmLgtwhbc(F1IxV15CpsuKBXaUrHm(7WethygUP5Wimoj2JAM014YQqha7YfIpCFWZ3zEhtgwaJOUGxpNJ68zRZ3SzQ8BNMNAM0SYyvx2EybMDu2XoWXutOdRo0c0KY4ITXqEZOY)rQh)wNYyF206P7wgiuXiqUSIitxprGPDStMedSmOj2w1ZAh7LiVdMdtZnvKLCS8VHdgebYtOibnMf(i1nKt3Xog5yGngewA(UD0OISamxAQhHH0RUgfsJG0ccu6R3jAoiYZ3fQUfVLYzhEYS8yFyTfAlKKHcBCZYU0iN58Myy95nJq6bRJgt3fszoZNmmj4Mr3KrlmlZsY5n7iHXC4VhLWaBVQoU0C9XEjU7dlf8gSKnOkOKy36iYSBMYu)8mcs5xvM3DJ9kBwzAUVDCxC58ftMOO4myXXJ7YO)NCkuRQqVBkbwubZntQH37G3LXDbdDtygJdbKbGMOgFoUXDw25vHfJAnAPC8XFoz04ZkuWP6ksre)xll)PpyE6HjT2T1A86vGzsCrwR15GYy2s94XDo2itrcktRAvCYxTLlsXjg5uzKIXXeXkWFUr3vPwp6gzILdTucAobbfw7E6mv5iDbk5lLBAZLvSNT21MvRtC38dNTv2gVWAHwTzPj7PzhzEMStB0z0)l1lNdTXdim6btoSjTswzBLtPmOukXKrcwxBBU4(dFc4S53xTYb2z1ZJeBglk5oNRAuMA60vKMbKvIBu0pTO4g)(MeVCMJY6wRbfo)(8jkBqR2pkZZ(ZQkwD1ILCw0y7WUUZIGT05RB7ndiCMGVV21T4QQNV15YzJKCVG)zu3vvLv7A2Biw3zH8mFec1tYEYnlh60zWPc9xH9ExMiPKLer2P4GvMzP9woeoxXMrU14Cbt0I2DkjGzWbo(RvUNu)O6WfFAzvVyPya5PHEUMiN5Z6p7r40kwJxO2dO59flPD5vSohAKvQU54PoeUnXx350za2iuhWJRw3YXP(nSuk1)VnE2BNn9cTojPuswtNKtrfLUxGk4Urwm6SttzgfvP0rJIvXNRSN5ik5rD9uowrtTM3eoE5SjQhlllj0RYr2nd1w)Rz31qXp9RbqSWxE4))pv3Unx6SeTwTCvf28nnGAAv3GRNzAJBLxzGWK0dXV1PE542RMzmmS6YkgpU3eTAhG6G1PsDN2P5MVDr92I1CYJm6Kv5FZiiVR2XIYvS0y6hv4xpoHMqXluwj4bfhg1lIKISOUJt1XsDLNXO(KWzLLnLjq(sJWksAN(U)dF3NWkLLmDtHyvVT3EvTaNQDnzohO8L5QxgyhEBvoEb49uyQi4XxIvveGddwdOzE0uEFYzGT7BKwZTh4isHD3GxbCBjz6CrneC4tfzyULNjYWiQxGGKo2uzeVBAl1YAcSqlBp3kTS9i9PL0Iln3onSyYhw70MxPMP92E1k8g8zUri)nfn9kC2zzrAHfAA2v2PPX0o78Gm3xO12Z9VCw7d7J7Pu1QNFLMh7U5xF1x18Hxmt26uU1q9cPwvo00nt2(cr)ZzVutoaJDtNkDDXoyCHHla34Kf77W)bCAqprO89EqkpKtY8TJyy7Epb1rC9a3o3os2gcBrQsCPHGLzhD)rYo3hiRxtSC(mOvMFLG2qIG9PIb8wsn(TYGY4BDtj8aps2J2QMRJGauClFm314os5bV(1LwmtR(ZfZNnXC0HTA4lubp9LsUq3iHsjxHg5Y7H1ggimTpup(9ey43ZxY6H)5NeyfO8ekl)WY7LSDCWYp(zX7fPrl5aNTKOosMqwCHLSqjLcj8sljSDIfs9vwsDt6fs13zjvDLKH84VBjpmKQHK)9wsE7Wzyjpdw5YcjlV)vivZuUgQWxFAu4xO(2tM3lj1ZuU3sm88EtnGnLNvhYinFvdV3E0N0M0Ft7sx4MkrWsVEMQp5VSB5WFZADKcyQELu(AdmagOymGGGHuxtcIadtWTXwWqQkQICGHl5qDuhmKIQ471GtWW0admqsn0Rsxj2c8jiljv4hyQ6CtesnUf6Nb61NRyG(30VOtSBb27K7fBOKPu1GbcHblLVsXhqbMpBGAqVqB4iuI6kMOY0vHHd5slpGOGhDL53GQbfJ0wyuCcXrHqn1RAGfut2xAs9cKIxJMLDCBtVeetCcGmXleZeNkqt8nf1eyxqAAZg1R30KMtSvn3QMEveOeYi6al)TifvPzkFTs191Q(bpfHS6DCmkPtyWP1lrDNCEKldcZ12EC6q7q2fOwH8oXQ0C9UwQP(Mr1Xb8RYEUH(fKp2pHSvFdzbVFTXVXHaWrN5uY69btOKwleFDMI5CcYR03jI8H36Z)B(ZoCif(tZT(GLTk5ihdQfA333Q8vfKjctsFFuvMqT86jP0zHyPwFJqvSqgokQoYfDTDfLJGjMzNhhjISZ4cUXtawoMfyxri0(3IrlWR8N1smMGPYrGtLttrIchzzuYIts9Hf69DLdxgaSyEr4IPhl8tl07u2D09aasZRdsAe6BxhBudAnV4kXOSS9sa1cZKLSrUpm430h(BeQzxhMTCbtwHuwdfe3ZPy10rvS4ifg1PFPaTpOyUONJQE0i0XgvqbNgcnX2Rq)Bsh02SXA4(imgRVA)k8ajBfnibsWl9wonfnuGgKIFqp3vdIqc(21rpKXzZY)kCxQk56TqpKWxOxTTXQTePqhxmFxfnLbgKSYC6XCKqn68A764w1FvaJurF96Ft4w2ZDA3KfQN6y3VaH17WyOxlMgmPeoVbNPZBFpZhk1Z4VJHiJ6Axc61g4DFVU2zWikRw26tZ03Iuxbp2ecijZb8XvlWz2jzhgwkXAqNzwOdDJ7f2V0DVoaJVbFylp0vXAcqANqePnehydEXoSwBaGANqeQnKC5cSKDqnwhWANaeRzQ4rNAPeUUuJpFfUdrZay7uJGntL8gS5)cT(xHVfoIOntqAtREyztNHuuORdaz(8pc5bsKKZdWI2v)3iW4FQ8)QgedV8)n]]
)
spec:RegisterPack(
    "Fury 2H (wowsims.com)",
    20261209000,
    [[Hekili:TZ1)VTTnw8)wYV4AJw4y70SU0RoaRB3qBXUEd1fy)MKPLOT0SSKGiv8fGc)3(9EuFJKIswYXjxxUHHoOiY3x5JVh5tFsSMA9vRfUeo16ZZMm7hMoBYntMmXAb)(yQ1IyIZwYg4HqYo4))RPj3Fy5SpCy5W9r7z(7yJDI2ncN39brexKxRs9d4Fm0ALr2YIPowl(JF6lF5J)7V821a)Sw4576sZiGYCAukV9WsUh9WY83D56Oe6D0KdlDPRjPb8dl)PF)3oSeE9HLsSi1)suOSl3tss8JsU0nMDjjoayamj7zEJHFy8FYIch9kqcjKqwaO3UWZrOe9zhwsCDJcFb8Ww69SXhw(leo5Tg0KH)Rp(vGjECEm7TxE5gFUx6ku5VuBQJaEckm51RwD1R)XzURxFdW2FokkWnAFidL9MnbGXc(gkde1VqjCVdl)dFMhiGVqD2gqzSq4FGujbmqvxr98db12NdVdx4oSKr5C)WnafrRxdZ4(sNfARl2tPXWWWt8e)Tu0qrgi8YjehFGVa3FFquKBMlfi690egnzBgx)NPj0Te8HG0qk6G(n)nE8rJrwgfsbRDhkipcNJ(NFofigEXhOKaUhdNsUmX3iuLFpI7hfc(wIppFXmiAp4ieKam(REuWmyE4lJcdGN375JUQpq36h4FyPdbipHsaUEFuAsbPGJbEpSwSIW)hir0q0xjMFyeh0Qugvy87Y8uEGIng91cNktmUlkZdlXLqygCsYgks5QiCDa1vGtJHTdjrRbDYAbXbTg244eAMKNVkZ)rtStGnwVYF9CojGgYh7VdO6oQRT6mgtdjRcab)PA86LZVCfU2iyeOC2WIS9gh35tByYWQqa1gCDPCuWxSkD96XYVDCASzstYd4Sz7HvjM5j5qccSZgWoWNXFfM0yomd74uyKDG1vs4Cwz8bOj5lUBdHG)b5)qSd)DZZdGzJlNUD(QzbJa5YYcVSDerxDJDYKyGLEvbOQE2UXEjYBG5W0SJfH6Nk)R4GbrG8e2Ptdz(3rT950DStrogyJbHfNUBhnilug3qm2HWq6vxJ8PbqSnbYF16enhe54AdPOc3s5SJpzwAOlS2ss2fLGcBy1YU0ixm)fHW6ZlgG0dwhnKUZNYMpDu)KGDcDDcnZSmlP5VyhXpKd)7Kegy7fjJLMRlwqWEVFUGxJ5DbvbLe7DZf7SRMYy30ecs53uM3TdDYR4yAUVCytC5YzJgPO4js1Ju9d519SLNXaJAR8moU(AC25ASXXe6SIsZYl)zZYQ(vFdI6I1TtLPgk6KeajdDp2enVOc5ctIJ2dHi7PK7WQPaBk9A1gvrVJPKKk9w4VViB4YK5CsOdnBN93uYYNnqASING(FOoPCbNYF0o2JWOgTxfBlaup9mKRJCszZNj0lDhZarjTGOBNF1efv4oFhEeCCSKuiGoJdkErrHo4WyjmUAQ0KiFNcprZ6Xq99DdUqXsR0R3mz03go8IHfo0k5M7oZhO0FK9AbrnstzyR8qfb1ZnqgybJguYqnzvXUQb0zw1iiRgnQ0ab7tXXReyy0donZdAylDORi(KQ7mlvCCk568fU08nNWRG4Vkp(0jsMQPa4kVNYGLPpMuYS3HHvvmRCBuoJgMrP4Cv2BPX8s3v1mDIy8bLsS69fstyev7pXZzEFXG6jfHKd1ccnBJdGtjD34PQdbXuT4wg8xOLei(7rwBLLwRlc9ql0KOIav2cvEGDJ7Iel99pb9GlKCz1kimWyCOSsEDZ7dmgEd0pcI46H)P3RsMp0G(DkA(AnzUs1JeOMAviTIs(Lbf3a50vpYXSVnSbBj)1fzmYzXlbTVmzrXuWufJAIs93M5GhSZpCiQc4Lll0MxbgO8pp62jJLw90dVuIA0hdC5JAi4S4(MphRU1T7qBSWxXTHFo6wQFb)Ym0A5W0VZu7xzQrJEq(2FzQG7UtC2(URlf3yLwcm3XdVmOHD69pNzdIaSp4(x0ehOKFBYPNB0QKw1v0MlCj2yRfnijt37PIGJFRhdZn)opggr9wAs6yvwb8EhDulljOdAz95wOL1hPnTKM1EXUPHzt(4AN28Y1mT32QwH96Kb3Ld4VPOPt4UVYSSdwGPzxyhMgt7UV9YCoI1uDeaP7CNxbS(LXXdeOAvtVwZJC70BUwRyT4eKvAVsRv0ZB1P8pMAFt9Ug9mSEGjVJXkcJLA42CmOWqlenozrHv3n40S5EqU59Gu2KssC7gXSaY9qscBhynH3ns26dNHSqCX(GL1n6(ZOD2BiRwr648zqDk3cbTMeaN4alg0rQXpzaS2U1oMW9Cij31v1Cvae9IhpKzVcpej37HN0z2eTKlxnDYiZR(DvdEYZtCLUra5jUw2iQDNP59Vxhpv37YmBlmvqdlE(8DT83mPNkAjp((Odl1xBGq1Y3PUE2Sl7b24L)o(Wu8HA7E((ZhDoSXtjo8H5sA0Yp8jRfWRyG2OH2c87nWqqzixXh(5plq9r(TITEFX3PwBElCsGY(j(eeygnESklo8FlKQyyI)s5AXblLx5rlaE85zDKOgoGbYIR6iluoMbs4R7iH1pSbs91DK6QJCGu9dDKQMo4bYJ30rEy44hi5)yhjV(raKJooHJFy68hOcDZ5rHo9tJ8qooIPZJKT9ih1nTU1RaHdYgYX)e96aJW0gjPaPkup0tXyaWe9zdNeIi6NGRdLI(SDvfOe9xY(6GSOp72X3RHEI(PbgyGKAON(OqSzWXqwsQOTWuAJQiKsyA0od0tCuWa9V2Dwni7m4dkxKWWEDt7F7gIn6O8vQUbkW0j9udAfjhNGsu08bHY0uIHJ5sZBLJGhnTZVcehkgzxrnYze2ic1upRrHAkN1Tp5Z7oEso3akryoDnBKoItKnr1WPBNkySEMMcgv2yNJYb9KevtV5dJ2XqV60HcSXmlQOwr94d5LJnDLLg60VqwnLek)BUjldLV2NGy9Sp19TyL0wYqO7VvW2I1cXb)XAXngoKHEgHyAAVVmSykzPyLDwtB1L6GOyE671KSG(HkM2HftJTeT1EIEUBk6j1vuzOX0L1nfqhj8X6jaK9XpWpO(dbLg96((TICMNGg7ifE3Yn)KmdHNxpdPE0DV66tNB7Z3)lLNde30di3ixchRkvUjcxJAUguF0W2qJtRIVRxrw)t8QgmDc1OEerWtBq45bJHNJbIhHxTPAVAO6rm3UFP(Ci8O66pna)udXpDeYppam)84d6N2q9J4646NxPEWDD)7ZZQ6DesqcVwth)sg6m))Gptjpwn8cjCvn2BPg6C8JaqISeTuR838iRwAQwZH9Dl8WYq30oE2ld9f7yrug)DXYYqNUAjpBt3wS1BXPauQmpRXouCcF0GNR7sogkkkJpLCS94BIKHhUZXfK7AKBj44ml0(wkYQ4lcv0zQEy8v4y7OnQYeW5oJiNRpoWkCTDCT2aq6oJiPZuUNg)MqcmVDunwhyDNbK1zkXwJAPe(0uJppHMcAgODNBK2zkzCVnVN(pHfI8otqVlB)C929zyBTXgF8KD1NUJaGZ3DTBdcbhddb)fSFl)pPDl)DaudbqpMaT5S4Molwzv8y54Q9cVLwC)WCon6coMkjYyss5E4jIl(dtXWFn)p(hIHT(V)]]
)

-- (1.0.0 settings) each priority's stable id: the store keeps its setting values under it, so a renamed pack keeps
-- them. Hand-written, never changed.
spec:RegisterPackIDs({
    ["Protection (wowsims.com)"] = "warrior-protection-wowsims",
    ["Fury (wowsims.com)"] = "warrior-fury-wowsims",
    ["Arms (wowsims.com)"] = "warrior-arms-wowsims",
    ["Fury 2H (wowsims.com)"] = "warrior-fury-2h-wowsims",
})

-- The hand-built lists the wowsims.com packs replace (wowsims packs plan, P9): a saved choice of one falls back to the
-- spec's default.
spec:RetirePacks({ "Arms", "Fury", "Protection" })
