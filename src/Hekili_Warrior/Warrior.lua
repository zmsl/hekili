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
-- order. A queued Heroic Strike or Cleave spends one charge too (wowsims ab0f00e4fc, EV-0138), so its swing counts as a
-- white one here (the mainhand entry's `strike` replaces only that swing's own rage). The sim keeps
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

-- The cost of the Heroic Strike or Cleave queued on the main hand's swing at `now` (nil: none, a white swing), for the
-- sim's forecast (the mainhand entry's `strike`): the queue aura lasts a swing from the press or the reset that read
-- it, so the hand's first swing after its application is the one it replaces (GRID: the forecast's 1 ms steps).
local STRIKES = { "heroic_strike", "cleave" }
local function queuedStrike(now)
    for i = 1, #STRIKES do
        local b = state.buff[STRIKES[i]]
        if b.up and b.applied + GRID < now and now <= b.expires + GRID then
            return state.action[STRIKES[i]].cost
        end
    end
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
            -- The sim's (the belief pays a strike at its swing's success): a queued Heroic Strike or Cleave replaces
            -- this swing, paying its cost and its own Unbridled Wrath roll (strikeNow's) instead of the swing's rage.
            strike = function(now)
                local cost = queuedStrike(now)
                if cost then
                    return cost, wrathRage(state.talent.unbridled_wrath.rank)
                end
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
    -- swing long, not the time to the swing, so it can outlast the real queue by up to one swing after a reset; the
    -- sim pays it at the first main-hand swing inside it (queuedStrike).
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
    local queued = false
    if hs > 0 and IsCurrentSpell(HEROIC_STRIKE[hs]) then
        applyBuff("heroic_strike")
        queued = true
    end
    if cl > 0 and IsCurrentSpell(CLEAVE[cl]) then
        applyBuff("cleave")
        queued = true
    end
    if queued then
        forecastResources("rage") -- the reset forecast ran before this hook: pay the queued strike at its swing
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
        onNextSwing = true, -- paid at the main hand's next swing, which then brings no rage (Heroic Strike's)
        spendAtSwing = true,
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
        -- Paid at the main hand's next swing, which then brings no rage: the belief at the swing's success, the sim's
        -- forecast at that swing (`spendAtSwing`; the mainhand entry's `strike`; HS-FORECAST, L2199). Cleave alike.
        onNextSwing = true,
        spendAtSwing = true,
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
    rage = { name = L["Rage"], desc = L["The rage at which {spell:78} and {spell:845} are queued."] },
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
spec:RegisterSetting("heroic_strike_rage", 20, {
    type = "range",
    name = L["{spell:78} Threshold"],
    desc = L["{spell:78} is queued once your rage is at or above this."],
    min = 0,
    max = 100,
    step = 1,
    width = "full",
    section = SETTINGS_SECTIONS.rage,
    spell = "heroic_strike",
    advanced = true,
    unit = "rage",
}, "protection")
spec:RegisterSetting("heroic_strike_rage", 40, {
    type = "range",
    name = L["{spell:78} Threshold"],
    desc = L["{spell:78} is queued once your rage is at or above this."],
    min = 0,
    max = 100,
    step = 1,
    width = "full",
    section = SETTINGS_SECTIONS.rage,
    spell = "heroic_strike",
    advanced = true,
    unit = "rage",
    defaults = { ["warrior-fury-2h-wowsims"] = 70 },
}, "fury")
spec:RegisterSetting("heroic_strike_rage", 90, {
    type = "range",
    name = L["{spell:78} Threshold"],
    desc = L["{spell:78} is queued once your rage is at or above this."],
    min = 0,
    max = 100,
    step = 1,
    width = "full",
    section = SETTINGS_SECTIONS.rage,
    spell = "heroic_strike",
    advanced = true,
    unit = "rage",
}, "arms")
spec:RegisterSetting("heroic_strike_rage_cooldowns", 60, {
    type = "range",
    name = L["{spell:78} Threshold (Cooldowns Away)"],
    desc = L["While neither {spell:23881} nor {spell:1680} is ready within one GCD, {spell:78} is queued once your rage is above this."],
    min = 0,
    max = 100,
    step = 1,
    width = "full",
    section = SETTINGS_SECTIONS.rage,
    spell = "heroic_strike",
    advanced = true,
    unit = "rage",
    defaults = { ["warrior-fury-2h-wowsims"] = 70 },
}, "fury")
spec:RegisterSetting("cleave_rage", 40, {
    type = "range",
    name = L["{spell:845} Threshold"],
    desc = L["With more than one enemy, {spell:845} is queued once your rage is at or above this."],
    min = 0,
    max = 100,
    step = 1,
    width = "full",
    section = SETTINGS_SECTIONS.rage,
    spell = "cleave",
    advanced = true,
    unit = "rage",
}, "protection", "arms")
spec:RegisterSetting("cleave_rage", 25, {
    type = "range",
    name = L["{spell:845} Threshold"],
    desc = L["With more than one enemy, {spell:845} is queued once your rage is at or above this."],
    min = 0,
    max = 100,
    step = 1,
    width = "full",
    section = SETTINGS_SECTIONS.rage,
    spell = "cleave",
    advanced = true,
    unit = "rage",
    defaults = { ["warrior-fury-2h-wowsims"] = 30 },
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
    [[Hekili:DR1wVTnUs4Fl9LCSXjW36LTnBCaA6f0w0BiUa9njtlrBPJLffePI3SiW)23ziPLOKiLL3ZUpS7dTWMAMV5choC(KJ3uVF4TiKiOEFD2KzVy6SjVAYKjElepKr9wKrc2s2aFiLSd()VNZe0arml9WYb7z75X74Jcy7gIs(qcJeIOTQior8XuVvwbMNrd8w8ZxF3DF8B3DvwjIElIIddPk1O8GoS2vhwkIOhwQxB8Awo9EA(HLH01KIeXHLV(7F(Wsy5dlRbsr8y088X7j55XS8XvMFmjlHpwdWi4lJ(FCw6WlbtLts5jqGecFMHMoMFyjjmKL(FGpSL(aF0HLVLiixzXLg8Lp(daKiHiJF14XBIfrfRWOyCdrhcycEo5zRw90N9YzHRx)ka23WyjHS9PC02B2KarnKMOCWu3rfKKyc68GbElLiIoS8NX8OlXNfSnHY5PW)aFGKWbhFfnkofcIybSgUZEyjNkeXPBanyRxds8qzoeJ8f7P0m4XWNe5XBPyyJait(5KGyaxa9Btymy13xK)aO0T0ConFRc13vKt3sWpKuKsX01NJ3ejgcr2NjCbcmGiAQOyAcaYpjjj4xfSukKy2jFeriWu5BkaKHf(aLKiI4OiAhcxr6NFNP2P3tIf6cGe2EiNjvbS6pIOqmYJWfzPjWN3hfJz1pq3gNeFyzabupNsauFGvKFuviRbRdBBRiIFfvIMIjsP8Pmb4vfCQmZStLgJahdllO7y5GZ97Q0yeRa0bRFK57I0e5geyjq3I8u0PoS8lK4ubbnOf1XGGHLD0mLhmq5mqXQoB8JOI0qzclHKPZcRyCoLJvZX4((Tm0SVlnGvKkZTFtMlqJlIyyKqwbPdrSuheGm0XvHNgDzvWBkG9byTPhRphHfFYQmUmNeQqfRWbdii5BOy2AL0bqGHS3iO9roBnSp4TGipnYhLLtvz75RWYRCOl0LaC(qEZFtq48Ph(ulr)VZhd)ViH6ZXm1LXRN)KvfRxpYC1rfzDRkurg0WwTrskea1fdEIcRrW5gAkp((YhUnfo3(OsTwpSiBODViV6uTDbAcLlp1IjlbCEaCmZx9f)KyU4sS)(8GqeiTwWj(0TuOvXrLaBNaNzLWf22Q6JyYOgYkdKorLcG5FCGovXLh293doHwEPWMld5NHxOHmlqC9CDNkUbK(QNp00dnWOTtzfpdn0aEXtgC0tn8FdhTwun8rRoFnNQSBwlxcsuom1JUswdF8m9VZmT7iVxge2t7YE0(bYw0)tokndeBrAu1LpN4mGv8nuxJEtWbX8ZKxJ9Nf)keSyISID7OYZgQEXJcG0iE7s7drRiWSeDkyUEmdF(E06MpkeNhXFpmoI5Qo77CCAclErclyB7uXa8gHrjSBM)Sjpoq1YdNJkDd1VGtwLuV7S(r6IUa9uvLlNt3b33YVE(0rpFyJdV6HGGsn5mqTDfuwOHjnLUdUV8MPMAlu3f7haxfBr2zNo5q)nAqHGwpTl96lxZck4ZNAjPbZRUZC57JdeS8h8ZlGTulQjVJfgSnhMjZyzy4d42iDKFgHvNPGbpjKk3U0pynm3iUxvFvP4v7lVO(EIseso4GiKAvnxg6xbt4E9ZRxtwnnv1icLND2Ph7YVTChDU2pXWfRLqBmhs7XqQk5MuFVfUC1mlHlOkLhavD4yL(ahgA48jqpVgRuvVBuh0SM38rAN4gDDFNj5bDKLFCW)xw(cBqBKGg2OfColoqxv244OQ2EM0FRxuoF6fLTmmAxAaLp(8AwkiHsUV)M4gBMqHrBSDmwlcRgKRF1Ko3pSvq4At4ItVjymqQ1bbNJ(zSGUJ7AqCRQjdvOibDuU)kKALiQde03eOg73hBoCAHrBur7SpItvet7LOi1vo0rgiU6sbDt65AVa2MCnC(GYcdn)FFTUWDOKSlo(LSic3OE5ObmUZfP2Bhqtj6bG6pHyvt4dFYBbWAJdI34v4GxoXLV3i17ka(4xLVhjAkEXBO3Th5X5TO5LAkT9vVpjRfmEcWCnqZinIMQe9QzabWYHIZ8yI3IEqf5ChxSVCrqN)Posfgy62B)BIJIDskO3(mxE7X59D7RDmwFhZ1FUd2FUBv9L)cg8p35wLbnG)TKaSrTbtcVONh2m4U4mL0tspOz)LZWSvuAoFl3IoeA8x6yJxrpY0i1z)G6(QUpFJ0M6gGPtCGqd(uszD1yTIGLuSMDm7B)x99CsmA24Y1oIjZmZiTgNSZMu2jzLj9XMTRC6JnOTz6NOmMtTjb2vRat(iDaYmjinpk1RDb9TUsaAEOOQYqMs8wiN(eJuuAxvXgZ4jLZvfRjTW6qpZvjQbtrPCUkpRrDukPRk0EMGvULR7wDbYFsYMsB58MrJbXnTvh8JK45QcRnPstu)lJEQ0hCvGAsn106DYBvIO7k26dL1lcTNfJ2EqSu31yMZdko2k7KRBNKD7HtDA2UsFU5HwdVR(rJ(YST8e(SUUS1qn5WSnBe40noj73(yFL8sd3SZIlvkjsB6BvuOLy5Q3JZ9FR1MU207d5ApSD5IYFihpluMoDaAHz0PoaB9haZZclfNw38x8YnY9(heRJFrmVoOJy87I5zzWDxEFtZ0oaS4iQ9QJxlFo7unO)xRK6Ci(31oTj9(UnqhViaBvahnWXa3a7AkRspgZoEozOY3QJTq8e5v94Z9TYv9oESvu5udJx1tzuA5nuCgbC5ln7SI3wVWmpT)qkeryRQJ)5km496)6rKp27po]]
)
spec:RegisterPack(
    "Fury (wowsims.com)",
    20261209000,
    [[Hekili:TZXAVTnoYFl5lU2OfYpsYEB6ffGT7EfBxSxVf1fy)MLPLOJ0zzjbrQ4naf(3(nK6fjfPE44eSBUffTqHC48IdNHZWjD18vFD1spefV6ZlMT47MVy2nZMnB1s6Jj4vltqU7q3dFeH2d)7hZsF846XhIpqc2tSCJ3pHbZJHXipgE2Kfes)u0QnArjjb7UA5V)dF5lF6)8L3VfW1QL(bEE48fGjUAPW7pUM6JpUUySPBJtXpGtpU2dVfLfspU(h(TF94Ay4JRlwEwWugXitpGstdItN6LqMIscHfdaybFz9FjXrtEhG6uuejeywp47ygPcihxJ88IJEd8Xo8JeRJR)jef9EnSW4)9N(kGeFknH8(PtVpG6NTHX1tvaDcGtGtrxTzZLx99l82U9gaT)yCCOx8HicJ23FFiiLGcbtas9tye1)46FpG4de4ly3DHycjc(lqvuiby1ny)GiGTdOWySDQJRjykni6EyfXB3cq8yLwIjRlpGXjW0Wx00GDyMGYqax9MICda8cy)dHXXE56syrFaNsWP7YX6)klfVdX(imlcZuq)AW9(0jwmughHbPDpJq(ikLPF(XmyXWa)mgfs9jmqkOjBeoR8BX0G4iq3IcOf7IHXhafbFjaI)QpgedIpBW4Oq47d(bmv1pJ3fegCCTlcwEkgby9X4S0YLckgyCyVydI(pzlchX0vC4JIPaxLrWCHFFUMYhymlMUMRuj859y084A2wiabfLEpMTYnXS9bgVcyYcodKgVf4PvlrUmPHyLKIZPS9MC9ho1jfoj9UGT2uuioIAfShw1dyphziSWrOnHaH)Lg46T2t3W2B4icyohyt25Exp75gag2fcXoGQlJYi8fBY2U1sCuRSe9lnTWGZHCa2Li6bYffg6KpHtyaH(oMxcBacNKmyM9G0vTqBsL9bWjfBU7IaJ)rf)qIl9w7cdyIvf4of7MLicOlj38YXLBD1p0jUenO0V2avwZ2p0lSCdihaZjHBQFQ4VgdAirs2(94WCRlMnQLlIWwQSAlahcMBiWLsRaQFF11Zb8AeTdtjDdmjlYdu3O09XPmInUENqyMlSFteOYEZi26Fa7GJW7dWe75tggfCsXBtX5ILEkz)M9OGik83tIyGSx6FuawpMpANdbfeElZviWkmkrU1MFyRgelVSueBLFtcU7g7weeqhSVDSjSmDXKjsmEQqicz9qrOihrigPLBfHOB(vl0fCS2548SettkIi5qYdi18SH8M1DZfxnehine8p51fG63ub3tPjXhatKdy0dSaCaAQ0AnMvIVtWO0A(MRVViF6k)RuuKlo)q93KC8MprwIKMa)hy3mkhtfF6K4JiyTYRKSfcSNQtRTXUze7fC(svXmIhLjm(UAznhh8Wpsm1dbU040hDsZat8CCkPx5rJGBmLsOY(7sJdCl1nM5SXQNehDHKSRHtLqDod)TXJVyCPUVMHk08ftuP6YhMViJRPYcxCQs7FBnldeTjJQqOcTQrx9eQiREggQMmPsYBrWDkXlr(mLKzMwT)Cn2fGYxNhJipU5pwDNPsyzGuiNx4Hlo7ddbM31BFZNjOE0D(OwJlnzL3Pzvi7w7Rerw1P0cenoFL5kOD4eALkUgs3ycDuffRhVKACHO(4p7MLpwoPQpxW3tdlA9Y4i4ErpynxEkWoSf1YO)kVhbgXV0SVi5BDBAaCHcfLiO0PUQlXR9Gh34y4rigDX4XMJinsRLQitET5tkApaaRFcytoa9ZG3L0FRf18mmNQtUQu(ojYoS5uR8ohvgf3mBI8nzUDX3gBqwkgU0NsbkElW9vUtkbH5mzIPvQoAUcE0(GOXmwGLWzj38oqaf)5j3nZsy3t18sYQrDoqLpXGXzzoOVgJz2V8Q1gRSmd5xJQLMj9x5YwXhMAsBTNZMrHEuXXFXvb5ZJC3D71sfsOUmb2U(SSr1CsF4(mnqcq(GeaXPUWLcAJod8Gwn1QZr0MRsCy1AudL0L4v9c6oTlnWwK0LMzKttuGhR9kWs8PNCz1c6bx2e2sUS5mTXL48so2pomh4U5of4k4mLrBLRy1)Kajtc4xN10jK8Tik7HeOd6s5q3CkjFpiXPdPP(kacj9xebSz1ayxiqwQMFTIg5U53CTsWA7lNjY9s12r1VvV8)OR(rnlB1RW4b60oAJiyjuXpBwfWb2ANtcI67IsHF0ujOfwg)ACGINDZgIZg29FO(p9ZllMPCU4Y5ZMONX7lh8IBIFPQqaM4xlkenUUVDFZS)LpLb9OTuuboS87ZzkMdKrRWXFokFqZ9gWuTAm59tZQStQQc)T9r72hmlK)mRJohY4Pyh(0ujgL8J)YQLWqeGBu6yawT6jSglqmyf8ZFM31cfj0T6dLp7QcClDtdGl8hGynxGXBeSIc)zPqedD4xWxlBYk6PjQiGTpVONlVzKjrM(eIkQlSiJHU88WqNEqYNsusDHjZ31k6THwTikFhzrbP7hCv95N1TRwrcX3wEGKrZZspK9lH3DEyeU5dwZi7vdGSbvph9WPCG6tzZi(1guV5pTTirKF5A2A)oJBnvp5D7i4FyabQVCyUpjN82Hs0PbGJVxbh6o40Vx)UN0xYBhWa3mqgO1hf)e4HY0Oy8Y8zNOgTiPuoomDOU(9WLeY((a8NXxGNZMMCmi6TBi(r7)tZFUFBEU40xNpQpEVOikBoD3CoIvDVuIOQuu7edQ(iQb38Dt6PPxZ1XiOrhlYnaGCy7IWG6UbRHAwYPLjFqfVEGinKE3c(IvD(0u3YGQfpeQ67oAtGvl53mKfv0Obso88qNM8gi2HbvOKVxVW0HFHQJWHt90NGmDMAWG27WaJ1bQ1cbDURe0jvkOb2Lb9zpxcd89hv3jgT5odVp8t59Thy2LTufHxGYiiCwX8L5ffd(wHQdy1JkdQgdV0TUWl5E7ZsZlmGUxq8oeSWIvN7y7IMdcoeoSTgBOvYRgs0O5NYRLjBUDcbjFgBgI26gINC7q0v)qW1QMc(R0GeCyvJ1BoB(IUHqw1FA9orJMNONDpXtO9jE(7FI2AGcUQw9ctnnUBQFFDExHE2Df8Qxy62EIDHW)pOZK8J1O1l4QQHwjZNHEYiVwAv)ID0w10mB23pZdDLrRBVxAkiwxwuA)vDrxjUAXpRPcs1AAKs9CsUMvBjsoHIy)A9usxpiDL9PGIDa1OpV1IohzO3xl3Q(msprhAOOvLVqrzPXgGWx3sqDwPmD9G0zSjKgIcSUfH6MR10tsNXMssNVhJpgeV9H6KJv7rPZqtkPZXMrUuOvFKTppHQsQVNLo3nTKoNXdw8E5F7kwtmPRlMYpp3SEJAowl68)Lp1N()I0NZKVhkRwHK)kwrMxWcY83gqDAa9C24hNf10zrkRThRMxU07TuX2NMYXOkOlwI7XeLr9z3iU837)XFS4)Bf4tV6)n]]
)
spec:RegisterPack(
    "Arms (wowsims.com)",
    20261209000,
    [[Hekili:DV1EVTnos8pl5FCTr7j)in7TnxuaA3El2EyVUlQlW(FsMwIosNLL0jsfFbOWF2VHuViPiLLCu2f7wGgOWhZJFCMHpMjolD(QZAFef785vlw9DlxT4DlwSWzn9PuSZ6uK3E0dWhXOdWpFF2bYPntpMCKeEGy5LCygBmpfLG8z0zBEye9tXoB1sssk2Zz9V9(V8Lp9lF5weqlN1bH((4IjGjEA5WTN2qdWN2u228Djz4hXzN24J3HYJON28(F9NpTbAg(Qy65HZzmJm)ikllmjBUFkzoknc(bmal4lR)djjE2BasNHIjrGW6dFNWyviqbKVFs8RGp2JFIyDAZhru0TAeHP)7p9vGibuAk525ZFiKgKVLj1Zvg6mGMGKIE72Tx)2VFL)UDVdi7pKKe5NCmMW49dpebAjaiycWQpIr0GtB(TqsaWGVG92hHjKy4)axrrequ3IdcJbXoKcTXwPoTHGP0W4hGzKSBhmINQrjMUU(igNcDdFrZc3JzkkJaC4nd5fc0fO(hIssGw)X8SNGj9bCgbNTVGQ)Z8m8Ee7JO8ymdG(5WhcOZSyKmjgdA7bgJcqukdF(HCyYqd)egfrdiSHuYtwlCr5xtOHjXa2IcPLRIrjhbGGpfGWFnadQbjG1ysCe89XGqgu9t49HrHN24HGPNHravFkjpRAQaWaTdRfBr0)bBs4ygwXhFCcfKQCcMR8hkqQaqWSyynhuj8(9z880g2simckk7bmBMBtyRdmzfOKf4dKLSdKjN1ipM2qSsZWfC2EBb(HZCZapP3eUZMIIWXuRWdWSEe77kpclCmABeW4)vlA9A75EOOi3IoCJcj03WCmTHr4MMd9qOOypS(PULTSYLbqVCb7d3h88TxAyWWcye2fq9CktMVAB(UDwITALNQFQzL2QUKJWcm5I0JdaWuprBsTPfijL2f7Jb)MjL)sQh9o7sBFIv9WDlneQieWxsHLPRh3WSFKtCkAizqJTTmY2pYlmDdehgMBk3l5sPFdf0WI08dhWrfgMmZBlpeHnvzylehbwQiiAuNdu)6QNVleWjEpMso)Gj5X(aCdrQtYymBAZkHqpxz)QyaYE1e28Fe7IJXhcXe7LZgghCZW7YWfQLEoz)QdOWyk8)lIzGUxfAvyS(SW7Uhdlz8owuuquyCICNn3zRziw(5zi2m)M04UFQx5(h6g7RNAIkZxnBMKGtGfhpQlb)FZXq4Jc5UjQurqf3mH9GEd0wg1fu0DHzekylgasISP50g4SCZqjsmPvVL8XN9ZztMEvHaAPkifg7FRmIKAN5PNFQ1WwR(RxbwiqfrPwLcs913zpDQX(MOZsqAyvRIZ(wFPIGDIwkvAPOTpUTc8VBvHk5qr3kozrtljJMrWOO3WJrxLlecK8xkphLlP4yuTdllhN4(LN3BRCN1cTf29lln5io7c9ZebTjxH)FyVCkSZAaIGpRZrFCRef2w(usDk4smBcN016Ml7iBpbuwF7vRCGEw99e(5JIsU3(MgHPEEQcsthIcXTsYNIvCdUVlXlNylTU1Qto43fMiDMPACuKMD7vvS6QylzVQr3HdcNfbNYYxv3B6GdMa2xdDRUP677SF7IjcWlGptmhvvuSRjVgBD7vIJ8rWupj7j3SCyNonGkS)kCC4shjjVKi0bjawAKL6BzxSXYpmYDAhlOI9y7ojhWm4oa)1Y3ty)OAZfFCzuVybBaXHXqUglNLl627HdAfRXRK3dOP9ILutOsV9HM0lrxV9KbM3h7R7TnAGnHjdSBqwVLJDDlKum2)VnDXRxyDTYojPyuwZojJrefZlqfuxljMC14eMrsukbAgBLWCPZmhHrpQkNI2kkI1YgZXApVcAWV88m57oLLe6vbTMzHIfrBgirioFMCL6L452iLxD)pOq8TPIXO5kH9Lfy9VtatsR244Dl0DgVYl8ZvjvVH7SRx5U7MfATyREQHPt70NSgaK7S2RZShQcmF3Q6tqRaYt0cYY0VPhgTRoCJ0dK0O6lUe7YoaHgB0RLwjObf3B1lcLYirTfC1nyDfhXKU4WvLryfNG4t(WcEPCr9UVNExmRKxIZZcSv92F3n1m0s5rUSptKo9b60qo2Bnz7fWEsdDXlV8OXYSaamynaN5HtPDXNbEYGgU18qd2Cxy3DShWTnN0DfQMjC(lqPzSLxFstpYV1GGm2ezK9YY9ukRNqpKY2JTskB3txsjU4jV7Newm4ZlDkJRuYuATtPI9(7e3ig91zn9cCnBrw2dnu3OR0tD9PCn7bPUptTTJNQ5Q2Vla74NYA9YBuqS7x(UB(McgE9crTt6bgvdK2RWH6EeZ2VD6Fo3lvhaOD3ulHxw2MLKgic0E3uenWdLb)QPuDimn(jEaSLDAfI7w2HPObV8UuRwO46C9YfZ0Ry9vcFMc447fCTQscEb3WusN1WAdbyMsgIzVAoHLizbTh(1pZtsD5HRD(GZAbDN1zzw3GH02cWHc8ONtVnkdsswiSPDiYz9lGfGotaMaF94iWpt5TddINJfHotcqPPoR1fst3YFL6loEzfVZOEJAyVFxJ7vatLz0VtKPkfOIWY5ZvOAMt158uZcX0Ioq2OjJQdXSxiLPdJXTZ1kJTVDaSnSotQdNZHQzHLX8BmaVfzLvKjYjDLn3VZ4stD2A7Ma)DdeqntMfrMDlkciXyZan(EfAi4goWe32t(l51dcW7gOa0z(CVazOosfillxCHiA5rD50WKtDtQCLuY(M74rm5XCXunWalqwYXsvQZSh)sSjLH7n)Cst8iKN4NzIIhRmf)7AQIz7(GtBo3w9HvuaXwbAR2SPAcsMm8D(etadp0mrkfnsrRvYYd3KvDdgTCAeno79sKzNZlCzGRU9DJn18zlcbYriVNVkTuDtlzxF9PY(m4QiYn00MDP5nRxjoJt7x6KwFUSwB0NsuUpRdLWAb)DMlgZi4xPEqeXln1f(R)bupNa)5LQNBX49JAfYr0guX0URSU8IMzDUkPEmQkvOMFD4uAVItc1dcvrcXCWldKRmDCfPR(WhPXBAeHoODbx7nVk7RhjSNZ0UpIrRm2)N1qm6Yn)fKC(XjirbqwALSAuIpSsDFxrZLbulapRIbOdn8ZRu3P0S19aQEGxMYhGlVMU1Os9e8SJeZ4LAWDJbBLnZe5SwQpSAoORIoGlMMUlB5cMOajTgYNChxIvrgpxbiiyyzePkgpNXDC51XVSe6JSjruMiET6Ee)HUzBBY07ACGRm99LKRlccrTOP8h40Y0lJPupes4GQBUsDrWPRPBPiwCbo)v45oLcl0QKj4yHAG5gTUNLhXLzZBk(Qy1qikmJFHwWfdJpWNHh((fPcmkocq9F8ooD8SZnEHQUo97V5P6dJm0xqtP2q4G3G90PTFk4Z56P9plkgHmzaPgBGA(vC7NcZkTeNwzpPRfjtgp9XeqGNdiTCffxZOCyKEYX6kTrpth6z8l0FHNPDakFtrX4CUxTvxv4mILHZqaWMIK58sTMQYzellNH4lxuanNvIvRsNrOmD0f8WOukumlY2NVap3O(Q2zSlBhDH8gS6)m1(xG0vZkJhD1XJs8WYnDgsqbt3vs)vL48d4ikNgWcAx9x(80FS8VUCE3o))d]]
)
spec:RegisterPack(
    "Fury 2H (wowsims.com)",
    20261209000,
    [[Hekili:TZXApUTnYFl7xCSrcKFSzB7MB1c00Efjf9YvehG(nltlrVsNLLeePwFlqG)T3HuViPi1dVE3lDVIIuitoCEXHZWz4KSA(QVSAPhIIx9PfZw8DZxm76zZMTAj9He8QLji3DO7GpIq7H))VKL(WX1l(WX1JpeFGeSNy5gVFcdUhcJrEmCTjliK(XOvB0Iwsc2D1Y)4h)8N)4)(ZVBlGVvl9d88W5latCnsL3DCn1hFCDXyt3gNIVhNECThElklKEC9p(7)2X1WWhxlGISGPmIsMEaLMgeNo1lHmfLeciaaYzHVf8dR)djoAYBakKIIiHaF7bFhZOya54AKNxC0RGp2HFGyDC9pJOO3PHtg)V(4xaK4tPjK3nD6Dbu)SnmMFQcOtaCcmm6TB2C5B)HfEB3EnG2Fkoo0l(qeHr77Uleewq3GjaP(zmI6FC9Feq8bc8zS7UqmHeb)bOkkKaS6gSFqeW2buym2g3X1emLgeDhSI4TBbiEOszXK1LhW4eyA4lAAWomtqziGRLtrUbaEbS)(W4yVCvkSO3Jtj40D5y9FMLI3HyFeMfHzkOFl4oF6elgkJJWG0UNriFeLY0p)ugSyyGpGrHuFcdKcAYgHZk)Emnioc0TOaAXMzy8bqrWxcG4V4JbXG4Zgmoke((GFatv9b8UGWGJRDrWYtXiaRpeNLwUuqXaJd7fBq0)bBr4iMUIdFumf4QmcMl87Z1u(aJzX01CLkHpVhJMhxZ2cbiOO07WSvUjMTpW4vatwWXH04TapTAjYLjneRKuCoLT3KR)WPoPWbR3eS1MIcXruRG9WQUh75idHfocTjei8V2axV2E6g2EdhraZ5aBYo356zp3aWWUqi2buDzugHVyt22TwIJALLOFPPfgCoKdWUerpqUOWqN8jCcdi03WCAydq4KKbZShKUQfAtQSpaoPyZDxey8pQ4hjU0BSlmGjwvG7uSBwIiGUKCZlhxU1v)qN4s0Gs)AduznB)qVWYnGCamNeUP(PI)AmOHejz73JdZTUy2OwUicBPYQTaCiyUHaxkTcO(9vxphWRr0omL0nWKSipqDJs3hNYi246DcHzUW(vrGk7vJyR)ESdocVpatSNpzyuWjfVnfNlw6PK9R2JcIOWFojIbYEP)rby9y(ODoeuq4TmxHaRWOe5gB(HTAqS8YsrSv(vj4UDSBrqaDW(6XMWY0ftMiX4PcHiK1dfHICeHyKwUveIU5xTqxWXANJZZsmnPiIKdjpGuZZgYBw3oxC1qCG0qW)KxxaQFtfCpLMeFamroGr3ZcWbOPsR1ywj(obJsR5BU((I8PR8VsrrU48d1FvYXB(ezjsAc8)f7Mr5yQ4tNeFebRvELKTqG9uDATn2nJyVGZxQkMr8OmHX3wlR54Gh(rIPUpWLgd3zkndmXZXPKELhncUXukHk7VlnoWTu3yMZgREsC0fsYUgovc15m8xhp(IXL6(AgQqZxmrLQlFy(ImUMklCXPkT)T1Smq0MmQcHk0QgD1tOIS6zyOAYKkjVfb3PeVe5ZusMzA1(ZZ1(ACqe5XT2XQBevYgdKcX6cpCXrDyiWAUE3A(mbTHUJd1kyPjRCgnRcz3yFPiYQouwGOX5RmxFSdNqR0O1q6gtOJQOy94LuJle1N2zxK8HYjvDXcUAAyaRxghbxd6ER5YtbMDTOwg9xOTeWe9jMBfPwRBcdGluOOebLocvDJCTNI4B9d3D)OleuzncVmsRDOitEL5ZbAnVH1pbS4gG(zW7s6VcIAsdMZBjxvkFbdzVVCQvEbIkJIRNnr(Aj3S4RJnilfdx6XOafVg4(kNfLGWCvmX0kvhnxbpAFq0yglWYESKBEdiGI)EYTZSe29unVKSAuNdu5tmyCwMq5lXaG9ljzTb(kt39LOAPzg8vEOv8HPMbw7jGzuOhvC8xCvqY5i3D3CLuvbQZ5321NLAPMt6d3NPbsaYhKnho1fc53gDg4bTAQvNWNnxL4WQDOgkPllQ6f0DouAGTidknZiNZNapw7vGLftp5YQf0dUSjSLCzZzAJlX51pSFCyoWDZDkWvWzkJ2kxXkMjbYmeWVoRPtitAru2djqh0LYHU5uYKEqIthst9vaeYGVicyZu7zxiqwQMFLIg525xFLsWA(niR5EPc1O63Qx(F0vmOM1G6fy8aDAhTreSekFNnRC2aBTZjbr9DrPWpnvpzHLXVghO4z3SH4SHD)hQ)J)8YIzkNlUC(Sj6z8(Ybp7M4xQkeGj(vIcrJR7Bp800FUszqpAlfvGdl)(8Lr53pBGmAfo(2O4an3Bat1QXK3pnRYEK1m4VTp0zFixPIV90rNdz8uSdFCQeJs(XFD1syicWnkDcaRW7ewddigSc(9N4DKqrcDREF5BOQa3s30a4c)biwtdy8gbROW)TuiIHo8l4RLnzf90eveW2Nw0ZL3mYKitFcrf1fwKXqxEEyOtpi5JjkPUWK57AfnQqRweLpkSOG09RNQ(wY62vRiH4dfpqYO5nMhY(LWJipmc381NzK9TdGSbvVT8WPCG67sZi(vguV5VtTirKFgA2A)oJBnvVFD7i47nGa1Nbm3NKtERoj60aWXpOGdDhC63tz3t6l5TdyGRhid06lCFc8qzAumEz(StuJwKukhhMoux)42sczFFn9Z4ZPZzttoge92ne)O9)D2p3p0oxC6RZh1xIxueLnNUDohXQUxkruvkQDIbvFe1GB(Uj900R56ye0OJf5xZxoSDryqD3G1qnl50YKpOIxpqKgsVBbFXQoFAQBzq1Ihcv9DhV5)QL8BgYIkA0ajhEEOttEdeBxGkuY3Rxy6WVq1r4WPE6tqMotDlq7TlGX6a1AHGo3vc6Kkf0aBzG(SNlHb((JQ7eX9Nh5dn(yE96bLmzRDuWZqvdeoAy(U7IIbxZR6Vv9KXGkPqVRPW3(BLNJoryaTIG4fcyX4QoeX2JmhrBiCyBDPqRKxn(MrJlLN(s2y6eI49e2zdT1Adp6EBORMBGRvnfjxPBh4WQg42CQ5fT2GSQ)0AeIgDcrpBfIhrVq803meT1neCvT6TFAAC3u)(YmWFpBvcEPimD1nXwk4)h0zs(XA0hfCv1qll5tqdwKxySQ)kx0wPXmB23pZdD1eRBVxAQUvxwuA)lHIU6v1IFwtvxQ1CcLAGKCnR26DCcvK(L6PKUED5k7tbf7ak4EEFcDos3UVwUvnnKEIo0qrRkFUHY6CnaHVU)E6SSx6AOOZyhfnefyD)(0nxRPbJoJDyKoFpgFzhEVa1jhR2WrNHoosNJnJCPqF7iBFEcLyuFdiDU7ajDoJhS498)quSossxljLFEUzXd1CSwBHpE2s9P)pV85lx72EF6UEG6)cwVL)NuUL)2aYGb0tzxCCwutNfPS2ESAE56O3s5xFCkhJQGUyjUhtug1NDJ4Y)g5p(xk(x9a(0R(Zd]]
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
