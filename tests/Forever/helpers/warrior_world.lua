-- tests/Forever/helpers/warrior_world.lua (headless loop design §7): the Warrior content of the class-neutral headless
-- loop: the character the instance logs in as, each ability's press in the world's generic verbs (W.press's
-- `requires` and `effect`), the client's usability answers and the true rage per landed hit. Spell and aura IDs,
-- costs, cooldowns, durations and stance requirements come from the class file (load_warrior's recording load for the
-- character; the booted instance's Hekili.Class and Hekili.State for the rest), never copied here. Damage amounts are
-- Classic's rank-60 values: the loop compares two runs of one model (A/B), so they set only what a choice is worth.
local loadWarrior = require("Forever.helpers.load_warrior")
local world = require("Game.harness.world")

local M = {}

-- M.SPEC: the Arms spec's id (Hekili:NewClass); M.CLIENT_SPEC: the client's pseudo-spec the character reports.
M.SPEC, M.CLIENT_SPEC, M.CLASS_ID, M.PACK = 100011, 1491, 1, "Arms (wowsims.com)"

-- The Arms kit a level 60 Warrior has trained (every rank: Classic trains them all by 60) and the talent-granted
-- Mortal Strike and Spearing Strike of the build below.
M.KIT = {
    "battle_shout",
    "battle_stance",
    "berserker_rage",
    "berserker_stance",
    "bloodrage",
    "charge",
    "cleave",
    "defensive_stance",
    "demoralizing_shout",
    "execute",
    "hamstring",
    "heroic_strike",
    "intercept",
    "mortal_strike",
    "overpower",
    "pummel",
    "recklessness",
    "rend",
    "slam",
    "spearing_strike",
    "sunder_armor",
    "thunder_clap",
    "victory_rush",
    "whirlwind",
}
-- An Arms build by definition spell (the SPIKE's): Mortal Strike, Anger Management, Deep Wounds 3, Improved Tactical Mastery 3 (its max at 4b0030a44b),
-- Impale 2, Improved Rend 3, and Spearing Strike (the Arms talent the wowsims.com build takes).
M.TALENTS = { [12294] = 1, [12296] = 1, [12834] = 3, [12295] = 3, [16493] = 2, [12163] = 3, [1310222] = 1 }
-- How many of an ability's rank list (`id`, then `copy`) the character knows when the list runs past its trained ranks:
-- Slam's list ends in Improved Slam's override IDs, which this build (no Improved Slam) does not know.
M.RANKS = { slam = 5 }
-- Forever's Tactical Mastery passive (the user's Warrior knows it): the stance keep is 25 (the class file's swap_stance: 10 + 5 a rank of 3).
M.PASSIVES = { 1310185 }

-- Every known rank's spell ID of each kit ability (the class file reads the usability of the highest rank known).
M.IDS = {}

-- The stances as the client's forms, in order (GetShapeshiftForm's index).
M.FORMS = { "battle_stance", "defensive_stance", "berserker_stance" }
M.FORM = {}
for i, key in ipairs(M.FORMS) do
    M.FORM[key] = i
end

--- The character for headless.new (§1.3): level 60, the kit known, the Arms talents, rage of 100 (secret, as on
--- Forever), a two-hand weapon (speed 3.6; the gear scan reads it as one), the three stances as forms, Battle Stance up.
function M.character()
    local w = loadWarrior.load()
    local known = {}
    for _, key in ipairs(M.KIT) do
        local a = assert(w.abilities[key], key)
        local ids = { a.id }
        for i, id in ipairs(type(a.copy) == "table" and a.copy or {}) do
            if i < (M.RANKS[key] or math.huge) then
                ids[#ids + 1] = id
            end
        end
        M.IDS[key] = ids
        for _, id in ipairs(ids) do
            known[#known + 1] = id
        end
    end
    for _, id in ipairs(M.PASSIVES) do
        known[#known + 1] = id
    end
    local forms = {}
    for i, key in ipairs(M.FORMS) do
        forms[i] = w.abilities[key].id
    end
    return {
        class = "WARRIOR",
        classID = M.CLASS_ID,
        specID = M.CLIENT_SPEC,
        level = 60,
        known = known,
        talents = M.TALENTS,
        power = { type = 1, token = "RAGE", max = 100 },
        speed = { 3.6 },
        items = { [16] = { 1, "Two-Hander", "INVTYPE_2HWEAPON" } },
        forms = forms,
        form = 1,
    }
end

-- The world the loop fights in (scenarios.world's knobs): level 60 against a level 60 mob in melee range, the
-- two-hander's damage (Arcanite Reaper's range, rounded), rage capped at 100, a mob of 15000 health (killed in about
-- 3 minutes by this build: measured 13700-17700 damage in 3 minutes over seeds 1-3). Out of combat rage decays as the
-- class file's meta says: 1.25 a second, 30% less a rank of Anger Management by the build's own rank (Fury L24 and
-- Warrior Protection lack it: L2232), stepped each second and front-loaded (between fights too: loop.rest), and not
-- while Bloodrage's aura is up, as the class file's `pausesDecay` (in game, user-confirmed).
local ANGER_MANAGEMENT, SHIELD_SPECIALIZATION, MASTER_OF_DEFENSE, DEFLECTION = 12296, 12298, 1310316, 16462
local BLOODRAGE = 29131
local DECAY = {
    [0] = { pt = 1, rate = 1.25, interval = 1, pausedBy = BLOODRAGE },
    [1] = { pt = 1, rate = 1.25 * (1 - 0.3), interval = 1, pausedBy = BLOODRAGE },
}
M.WORLD = {
    level = 60,
    weapons = { { 150, 230, 3.6 } },
    max = 100,
    mobHealth = 15000,
    decay = function(o)
        local c = o.character and o.character()
        return DECAY[c and c.talents and c.talents[ANGER_MANAGEMENT] or 0]
    end,
    -- at each world's pull (scenarios.lua's o.script): Reckless Swings' charges left by another world (a fight or run that
    -- ended inside the aura) are dropped; a precombat cast in this world keeps its own
    script = function(W, us, o)
        if M.chargesW ~= W then
            M.charges = 0
        end
        M.wrng = W.krng -- this world's Unbridled Wrath rolls (wrath below)
        -- Anger Management (12296): 1.5 rage every 5 s in combat from the pull, as wowsims/forever's log pays it
        -- ("[5.00] Gained 1.500 rage from {SpellID: 12296}"); none without the talent
        local c = o and o.character and o.character()
        -- the build's avoid-rage ranks (M.avoidRage): Shield Specialization, Master of Defense (a shield equipped); the
        -- world's own block roll and Shield Block's charges are M.blocks (a block pays only where that rolls one)
        local shield = c and c.items and c.items[17]
        M.avoid = {
            block = c and c.talents and c.talents[SHIELD_SPECIALIZATION] or 0,
            dodge = shield and shield[3] == "INVTYPE_SHIELD" and c.talents and c.talents[MASTER_OF_DEFENSE] or 0,
        }
        M.blocks(W, us, c, shield)
        if c and c.talents and (c.talents[ANGER_MANAGEMENT] or 0) > 0 then
            local function tick()
                if W.combat then
                    W.gain(us, 1.5)
                    W.at(W.t + 5, tick)
                end
            end
            W.at(W.t + 5, tick)
        end
    end,
}
M.WORLD.character = M.character -- this base's build (M.TALENTS) for its own script; ws.content's set their own

-- Unbridled Wrath's rage on a landed white swing, Heroic Strike or Cleave at talent rank `rank`: rolled, 11.9% a rank,
-- 1 rage a proc with any weapon (wowsims ab0f talents_fury.go:65-87, aura_helpers.go:163; EV-0148, owner L1419), from
-- the world's own stream (W.krng, handed over at the pull) so no other draw moves. No rank, no draw.
local WRATH, UNBRIDLED_WRATH = 0.119, 12322
local function wrath(rank)
    return (rank or 0) > 0 and M.wrng.chance(WRATH * rank) and 1 or 0
end
-- True rage per landed white wound: the class file's own model restated (Hekili_Warrior/Warrior.lua, "Rage per white
-- swing": 4.5 x the unhasted speed with a two-hander; a crit doubles it, W1), plus Unbridled Wrath's roll at the
-- character's rank (none at M.TALENTS). Circular on purpose:
-- the loop measures recommendations, not the rage model (its own specs measure that). The loop's gain hook: rage is
-- the character's only power, so `pt` is always rage's.
function M.gain(_, hand, _, flag, character)
    if hand ~= 1 then
        return 0
    end
    return 4.5 * 3.6 * (flag == "CRITICAL" and 2 or 1) + wrath(character and character.talents[UNBRIDLED_WRATH])
end

-- The TRUE rage a landed hit on us pays (M.WORLD.takenRage, the world's `W.takenRage`): the shared rule
-- (Game.harness.rage_taken, rage.go), doubled while Berserker Rage is up (sim/warrior/berserker_rage.go:9). The loop
-- worlds have no special or periodic hit on us (the avoids' rage is M.avoidRage's).
local rageTaken = require("Game.harness.rage_taken")
local berserkerAura
function M.takenRage(us, preArmor, level)
    berserkerAura = berserkerAura or loadWarrior.load().auras.berserker_rage.id
    return (us.auras[berserkerAura] and 2 or 1) * rageTaken.amount(preArmor, level)
end
M.WORLD.takenRage = M.takenRage

-- The rage our own avoid of a swing at us pays (M.WORLD.avoidRage, the world's `W.avoidRage`): wowsims
-- talents_protection.go registerRageOnAvoid at 4348258107: Shield Specialization 5 on a block at 20% a rank, Master of
-- Defense 5 on a dodge or a parry at 50% a rank with a shield (ranks handed over at the pull: M.avoid). A certain one
-- (5/5, 2/2) draws nothing; a chance rolls from the world's own stream (M.wrng). A partial block (M.blocks) is a block
-- here (world.lua). L2348.
local AVOID_CHANCE = { block = 0.2, dodge = 0.5 }
function M.avoidRage(_, act)
    local kind = act == "BLOCK" and "block" or (act == "DODGE" or act == "PARRY") and "dodge"
    local rank = kind and M.avoid and M.avoid[kind] or 0
    if rank <= 0 then
        return 0
    end
    local chance = AVOID_CHANCE[kind] * rank
    return (chance >= 1 or M.wrng.chance(chance)) and 5 or 0
end
M.WORLD.avoidRage = M.avoidRage

-- Our block of a swing at us (L2348 step 1b), as wowsims rolls it for this build, only with a shield (PseudoStats.CanBlock,
-- core/character.go:186-189): the mob's hand block 0.05 + levelDelta (core/target.go:542, levelDelta = -0.002 x the levels
-- it stands above us up to 3, :528), Shield Specialization's block effect +1% a rank (talents_protection.go:61-71, spell
-- 12298's curve at spells_auto_gen.go:40376), Shield Block's +75% while its aura is up (spell 2565's effect 680000,
-- A_MOD_BLOCK_PERCENT 75, spells_auto_gen.go:1757; parse_effects_table.go:575) (core/unit.go:1250: the sum), and Defense at
-- 0.04% a point (unit.go:949, constants.go:36): Anticipation 5/5 +20 (spell 12297, spells_auto_gen.go:9187-9189) and the
-- gear's 18 DefenseRating (Horn of Ve'han 5, Pauldrons 5, Wristguards 3, Handguards 5 in the pin's db.json; 1 rating = 1
-- Defense, base_stats_auto_gen.go:13); no gear BlockRating is modelled. Miss, dodge and parry take the same Defense
-- share and level delta (unit.go:1247-1248, target.go:541-546), parry 1% a rank of Deflection on top (talents_arms.go:56-61,
-- spell 16462; the base dodge is the gear's, PROT_DODGE), and the mob's crit loses the share (target.go:222: 5% at
-- our level, 5.6% at three over). Rolled after parry in the table
-- (core/spell_outcome.go:535-546). A block against a hit over the block value is partial: the world's swing becomes the
-- client's WOUND flagged BLOCK_REDUCED, the block value (stats.block) off it (world.lua pays the damage rage on the hit
-- before, rage.go:114, and Shield Specialization's); a hit at or under it is a full BLOCK row (behaviours.lua). Each block,
-- either kind, spends one of Shield Block's two charges (shield_block.go:41-58); wowsims ends the aura after the last one
-- in the spell batch, 10 ms later: no effect at the world's step.
local DEFENSE_SHARE = (20 + 18) * 0.0004
local SHIELD_BLOCK, SHIELD_BLOCK_PCT = 2565, 0.75
function M.blocks(W, us, c, shield)
    if not us then -- a spec's bare call of the script
        return
    end
    us.partialBlock = shield and shield[3] == "INVTYPE_SHIELD" or nil
    local rank = c and c.talents and c.talents[SHIELD_SPECIALIZATION] or 0
    local deflection = c and c.talents and c.talents[DEFLECTION] or 0
    us.taking = function(_, mob, rates)
        if us.partialBlock then
            local over = math.min((mob and mob.level or us.level) - us.level, 3)
            local delta = 0.002 * over
            local avoid = DEFENSE_SHARE - delta
            rates.miss, rates.dodge = rates.miss + avoid, rates.dodge + avoid
            rates.parry = rates.parry + avoid + 0.01 * deflection
            rates.block = 0.05 + avoid + 0.01 * rank + (us.auras[SHIELD_BLOCK] and SHIELD_BLOCK_PCT or 0)
            rates.crit = 0.05 + delta - DEFENSE_SHARE
            rates.crushing = over >= 3 and 0.15 or 0 -- no Defense off it (target.go:534); export.lua's canCrush
        end
    end
    us.took = function(_, _, act, flag)
        local a = us.auras[SHIELD_BLOCK]
        if a and (act == "BLOCK" or flag == "BLOCK_REDUCED") then
            a.stacks = a.stacks - 1
            if a.stacks <= 0 then
                us.auras[SHIELD_BLOCK] = nil
            end
            W.emit({
                kind = "aura",
                dst = us,
                aura = SHIELD_BLOCK,
                stacks = math.max(0, a.stacks),
                expires = a.stacks > 0 and a.expires or 0,
                duration = a.stacks > 0 and a.duration or 0,
            })
        end
    end
end

-- The avoids each press rolls when not the special melee tables' (world.OUTCOMES, from wowsims/forever's warrior/*.go):
-- Overpower can be missed only (OutcomeMeleeSpecialNoBlockDodgeParry), the shouts and Thunder Clap are magic hits
-- (OutcomeMagicHit*), Intercept always hits.
M.OUTCOMES = {
    overpower = "miss",
    demoralizing_shout = "spell",
    thunder_clap = "spell",
    intercept = "none",
}

-- A weapon hit's amount: the main hand's roll plus `bonus`.
local function weapon(W, e, bonus)
    local w = e.weapons[1]
    return W.rng.int(w[1], w[2]) + bonus
end

-- Each recommendable ability's press: `requires(W, e, X)` (beyond the stance, which the ability's buff/nobuff fields
-- give) and `effect(W, e, p, X)` in the world's verbs; `X` holds the class data (X.aura[key] = { id, duration,
-- max_stack }). An ability missing here fails the loop ("unmapped key").
local function aura(W, X, dst, key, stacks)
    local a = X.aura[key]
    W.applyAura(dst, a.id, a.duration, stacks or 1, a.max_stack)
end
local function stance(key)
    return {
        effect = function(W, e, _, X)
            W.setForm(e, M.FORM[key])
            if e.power > X.keep then -- the class file's swap_stance keep (Tactical Mastery and its talent)
                W.gain(e, X.keep - e.power)
            end
        end,
    }
end
local function selfAura(key)
    return {
        effect = function(W, e, _, X)
            aura(W, X, e, key)
        end,
    }
end
-- Ends the world's Reckless Swings aura now (at the swing's own time); a no-op once it expired.
function M.dropReckless()
    local W, e, X = M.chargesW, M.chargesE, M.chargesX
    local id = X.aura.reckless_swings.id
    W.at(W.t, function()
        if e.auras[id] then
            e.auras[id] = nil
            W.emit({ kind = "aura", dst = e, aura = id, stacks = 0, expires = 0, duration = 0 })
        end
    end)
end
-- Our queued Heroic Strike's or Cleave's outcome (behaviours.lua's `e.struck`), set at its press: a landed one rolls
-- Unbridled Wrath and spends one Reckless Swings charge for 5 rage, once a cast (wowsims talents_fury.go at
-- ab0f00e4fc; EV-0148, EV-0138). shortcut: one target, so one roll a Cleave. Its Flurry charge is not modelled (the
-- world's swings keep their speed).
local function struck(e, X)
    e.struck = e.struck
        or function(W, act)
            if act ~= "WOUND" then
                return
            end
            local n = wrath(X.talent.unbridled_wrath.rank)
            if M.charges > 0 and M.chargesE == e then
                M.charges, n = M.charges - 1, n + 5
                if M.charges == 0 then
                    M.dropReckless()
                end
            end
            if n > 0 then
                W.gain(e, n)
            end
        end
end
local function strike(amount, key) -- a hit on the target for `amount` (nil: none), and debuff `key` when it lands
    return {
        effect = function(W, e, _, X)
            if W.hit(e, e.target, amount, 1).act == "WOUND" and key then
                aura(W, X, e.target, key)
            end
        end,
    }
end
M.MAP = {
    battle_stance = stance("battle_stance"),
    berserker_stance = stance("berserker_stance"),
    defensive_stance = stance("defensive_stance"),
    battle_shout = {
        effect = function(W, e, _, X)
            aura(W, X, e, "battle_shout")
        end,
    },
    -- 10 at once, then 1 a second for 10 s (the class file's tick aura), each x (1 + 0.25 x Improved Bloodrage's rank)
    -- (wowsims bloodrage.go:21-23)
    bloodrage = {
        effect = function(W, e, _, X)
            local m = 1 + 0.25 * X.talent.improved_bloodrage.rank
            aura(W, X, e, "bloodrage")
            W.gain(e, 10 * m)
            for k = 1, 10 do
                W.at(W.t + k, function()
                    W.gain(e, m)
                end)
            end
        end,
    },
    -- shortcut: no positions, so Charge only pays its rage (rank 3: 15); the pull starts combat; its function-valued
    -- stance `buff` and its out-of-combat, in-range `usable` are not checked. Upgrade with positions.
    charge = {
        effect = function(W, e)
            W.gain(e, 15)
        end,
    },
    -- shortcut: a queued strike that lands has no crit or armour. It rolls its avoids (W.hit's sets, the swing's).
    cleave = {
        amount = 50,
        effect = function(_, e, _, X)
            struck(e, X)
        end,
    },
    heroic_strike = {
        amount = 157,
        effect = function(_, e, _, X)
            struck(e, X)
        end,
    },
    demoralizing_shout = strike(nil, "demoralizing_shout"),
    sunder_armor = strike(nil, "sunder_armor"),
    hamstring = strike(45, "hamstring"),
    rend = { -- rank 7: 147 over the aura's duration, a tick every 3 s
        effect = function(W, e, _, X)
            if W.hit(e, e.target, nil, 1).act == "WOUND" then
                local d = X.aura.rend.duration
                aura(W, X, e.target, "rend")
                W.dot(e, e.target, 3, math.floor(d / 3), math.floor(147 * 3 / d), 1)
            end
        end,
    },
    -- wowsims talents_fury.go:360-391: four charges for 8 s, each landed white hit spends one and pays 5 rage (M.Fury.gain
    -- pays them); M.WORLD's script drops charges another world left.
    reckless_swings = {
        effect = function(W, e, _, X)
            aura(W, X, e, "reckless_swings", 4)
            M.charges, M.chargesW, M.chargesE, M.chargesX = 4, W, e, X
            W.at(W.t + X.aura.reckless_swings.duration, function()
                M.charges = 0
            end)
        end,
    },
    recklessness = selfAura("recklessness"),
    sweeping_strikes = selfAura("sweeping_strikes"),
    death_wish = selfAura("death_wish"),
    berserker_rage = { -- Improved Berserker Rage: 5 rage a rank (wowsims berserker_rage.go:16)
        effect = function(W, e, _, X)
            aura(W, X, e, "berserker_rage")
            local n = 5 * X.talent.improved_berserker_rage.rank
            if n > 0 then
                W.gain(e, n)
            end
        end,
    },
    blood_fury = selfAura("blood_fury"), -- the Orc racial (Hekili_Shared/Races/Orc.lua; the wowsims Arms build's race)
    shatter_curse = selfAura("shatter_curse"), -- the Orc defensive racial (L1805: Protection's line at <= 50% health)
    shield_block = { -- both charges (shield_block.go:62: SetStacks(MaxStacks))
        effect = function(W, e, _, X)
            aura(W, X, e, "shield_block", X.aura.shield_block.max_stack)
        end,
    },
    last_stand = selfAura("last_stand"), -- its health gain not modelled
    shield_wall = selfAura("shield_wall"),
    spearing_strike = { -- UNMEASURED amount: a plain weapon hit; its 15 rage at the cast, avoided or not (hotfix 115073)
        effect = function(W, e)
            W.gain(e, 15)
            W.hit(e, e.target, weapon(W, e, 0), 1)
        end,
    },
    bloodthirst = strike(450), -- 45% of attack power, at about 1000
    shield_slam = strike(342),
    thunder_clap = strike(103, "thunder_clap"),
    mocking_blow = strike(93, "mocking_blow"),
    concussion_blow = strike(nil, "concussion_blow"),
    -- threat and interrupts are not modelled: these only press
    shield_bash = {},
    pummel = {},
    taunt = {},
    challenging_shout = {},
    revenge = { -- a dodge, parry or block of a swing at us within 5 s (the class file's window)
        requires = function(W, e)
            for i = #W.truth, 1, -1 do
                local ev = W.truth[i]
                if W.t - ev.t > 5 then
                    break
                elseif
                    ev.kind == "swing"
                    and ev.dst.guid == e.guid -- by guid: the observer's usability answers see a proxy of us, not us
                    and (ev.act == "DODGE" or ev.act == "PARRY" or ev.act == "BLOCK" or ev.flag == "BLOCK_REDUCED")
                then
                    return true
                end
            end
            return false, "no avoid"
        end,
        effect = function(W, e)
            W.hit(e, e.target, 80, 1)
        end,
    },
    mortal_strike = {
        effect = function(W, e)
            W.hit(e, e.target, weapon(W, e, 160), 1)
        end,
    },
    whirlwind = {
        effect = function(W, e)
            W.hit(e, e.target, weapon(W, e, 0), 1)
        end,
    },
    slam = {
        effect = function(W, e)
            W.hit(e, e.target, weapon(W, e, 87), 1)
        end,
    },
    intercept = {
        effect = function(W, e)
            W.hit(e, e.target, 65, 1)
        end,
    },
    -- shortcut: `avoidAt` and `W.killAt` are not per target or source (any dodge of ours opens Overpower, any death
    -- Victory Rush); right solo, upgrade for the party report.
    overpower = { -- a dodge of ours on the target within 5 s opens it; the press uses it up
        requires = function(W, e)
            return W.t - (e.avoidAt.DODGE or -1e9) <= 5, "no dodge"
        end,
        effect = function(W, e)
            e.avoidAt.DODGE = nil
            W.hit(e, e.target, weapon(W, e, 35), 1)
        end,
    },
    -- the target's true health under 20%; rank 5: 600, and 15 a point of the rage past its cost, spent only by a landed
    -- strike: an avoided one keeps it (wowsims execute.go at e4ef929e54; the kit gives no refund of the cost)
    execute = {
        requires = function(_, e)
            local v = e.target
            return v ~= nil and v.health <= 0.2 * v.healthMax, "not in execute range"
        end,
        effect = function(W, e)
            local extra = e.power
            if W.hit(e, e.target, 600 + 15 * extra, 1).act == "WOUND" then
                W.gain(e, -extra)
            end
        end,
    },
    victory_rush = { -- a kill of ours within 20 s
        requires = function(W)
            return W.killAt ~= nil and W.t - W.killAt <= 20, "no kill"
        end,
        effect = function(W, e)
            W.hit(e, e.target, 200, 1)
        end,
    },
}

-- The class data the mapping reads, from a booted instance `H` (once per instance): each aura's ID, duration and
-- stacks; `keep`, the rage a stance swap keeps, from the class file's own swap_stance run on the character's known
-- spells and talents.
local cache = setmetatable({}, { __mode = "k" })
local function classData(H)
    if cache[H] then
        return cache[H]
    end
    local X = { aura = {}, talent = H.Hekili.State.talent }
    cache[H] = X
    for key, a in pairs(H.Hekili.Class.auras) do
        if type(key) == "string" and type(a) == "table" and a.id then
            X.aura[key] = { id = a.id, duration = a.duration, max_stack = a.max_stack }
        end
    end
    local w = loadWarrior.load()
    w.game.known = H.ctl.known
    local env = loadWarrior.env(w)
    env.talent, env.rage.current = H.Hekili.State.talent, 100
    env.swap_stance("battle_stance")
    X.keep = 100 - (env.spent[1] or 0)
    return X
end

-- Whether `e`'s true stance meets ability `a`'s form / nobuff stance fields.
local function stanceOk(a, e)
    if a.form and M.FORM[a.form] and e.form ~= M.FORM[a.form] then
        return false, a.form
    elseif a.nobuff and M.FORM[a.nobuff] and e.form == M.FORM[a.nobuff] then
        return false, "not " .. a.nobuff
    end
    return true
end

-- Every rank of mapped key `key` (ability `a`): the kit's (M.IDS), else every rank the class registers, as the other
-- worlds do (a key the kit lacks: ws.content's additions, Protection's Revenge, Shield Slam and Shield Bash), so a press
-- flags its cooldown on the base rank the sim asks about and the client's usability answers carry the mapping's
-- requirement (gap CI: Shield Slam read ready through its cooldown, Revenge usable without an avoid).
local function ranks(key, a)
    local ids = M.IDS[key]
    if ids then
        return ids
    end
    ids = { a.id }
    for _, id in ipairs(type(a.copy) == "table" and a.copy or { a.copy }) do
        ids[#ids + 1] = id
    end
    return ids
end

--- The resolved press of `key` (headless loop design §7), read from instance `H` (the loop passes the oracle's: its
--- state is true): the ability's highest known rank's ID and every known rank's, its cost as the state resolves it, its
--- cooldown and GCD, on-next-swing; the mapping's requirement (after the stance's) and effect. Raises "unmapped key" for a key the mapping lacks.
function M.resolve(key, H)
    local m = M.MAP[key]
    if not m then
        error("unmapped key " .. tostring(key), 2)
    end
    assert(next(M.IDS), "M.character() fills M.IDS before a press resolves")
    local a = H.Hekili.Class.abilities[key]
    local X = classData(H)
    local p = {
        spell = H.ns.VirtualState.KnownID(a.id), -- the rank the client casts: the highest known
        ids = ranks(key, a),
        cost = H.Hekili.State.action[key].cost or 0,
        cooldown = tonumber(a.cooldown) or 0,
        gcd = type(a.gcdTime) == "number" and a.gcdTime or 1.5, -- Reckless Swings' 1 s (Slam's, a function, keeps 1.5)
        offGcd = a.gcd == "off",
        cast = tonumber(a.cast) or 0,
        onNextSwing = a.onNextSwing or a.nextSwing,
        refund = world.refundOf(H.Hekili.Class, key), -- an avoid gives back the kit's share (W.hit)
        outcomes = M.OUTCOMES[key], -- nil: the special melee tables
    }
    if m.amount then
        local w = M.WORLD.weapons[1]
        p.amount = { w[1] + m.amount, w[2] + m.amount }
    end
    p.requires = function(W, e)
        local ok, why = stanceOk(a, e)
        if ok and m.requires then
            ok, why = m.requires(W, e, X)
        end
        return ok, why
    end
    if m.effect then
        p.effect = function(W, e)
            m.effect(W, e, p, X)
        end
    end
    return p
end

--- The client's usability answers (observer `k.usable`) for every rank of every mapped ability the character knows
--- (the kit's, and a ws.content addition any rank of which is known), from instance `H`: unusable (not for power) when
--- the stance or the mapping's requirement fails in the true world (Execute's phase, Overpower's opening, Victory
--- Rush's kill, Revenge's avoid: the class file reads these, as in game), else usable when the power (the client's
--- view) covers the cost, short when it does not.
function M.usable(H)
    local out = {}
    local X = classData(H)
    for key, m in pairs(M.MAP) do
        local a = H.Hekili.Class.abilities[key]
        local ids = a and ranks(key, a)
        local known = ids and M.IDS[key] ~= nil
        for _, id in ipairs(ids or {}) do
            known = known or H.ctl.known[id] ~= nil
        end
        if known then
            local cost = H.Hekili.State.action[key].cost or 0
            local function answer(W, e, power)
                if not stanceOk(a, e) or (m.requires and not m.requires(W, e, X)) then
                    return false, false
                end
                return power >= cost, power < cost
            end
            for _, id in ipairs(ids) do
                out[#out + 1] = { id, answer }
            end
        end
    end
    table.sort(out, function(x, y)
        return x[1] < y[1]
    end)
    return out
end

-- The Fury base (wowsims packs plan, Task 6; ws.content's base for Fury (wowsims.com)): the world above dual wielding
-- the a4bb log's weapons (wowsims/forever's prebis_fury, MIT, https://github.com/wowsims/forever) at the periods of the
-- first swing pairs of tests/Forever/wowsims/warrior_fury.log under Flurry: the main hand 2.11 s (Heroic Strike's swings
-- at 0.05 and 2.16), the off hand 1.13 s (Tag 15 white swings at 0.75 and 1.88: the Flurry Axe, base 1.5 s); damage
-- UNMEASURED. Mortal Strike is an Arms talent, so the Fury character does not know it.
local FURY_SPEED = { 2.11, 1.13 }
-- A swing's rage is priced by the weapon's BASE speed, not by the Flurry period it lands at: the log's first crits pay
-- 19.376 (Tag 14: 3.46 x 2 x 2.8) and 7.785 (Tag 15: 1.73 x 1.5 x 2 x 1.5).
local FURY_PRICE = { 2.8, 1.5 }
-- What the addon is told: the hasted period above and the melee haste (Flurry) that takes it back to the price, so
-- its base read (speed x (1 + haste)) is 2.80 / 1.50 (2.8 / 2.11 and 1.5 / 1.13 are both 1.327; just under, lo stays a floor).
local FURY_HASTE = 32.7
M.charges = 0 -- Reckless Swings' charges left (its effect sets them)
local DUAL_WIELD_SPEC = 23584
--- Reckless Swings' charge on a white hit: 5 rage while a charge is left (one spent), else 0.
function M.recklessCharge()
    if M.charges <= 0 then
        return 0
    end
    M.charges = M.charges - 1
    if M.charges == 0 then -- wowsims's RemoveStack ends the aura at the last charge
        M.dropReckless()
    end
    return 5
end
M.Fury = setmetatable({
    PACK = "Fury (wowsims.com)", -- its own (ARMS-111, FURY-WORLD-SPEARING): M's is Arms, which a dual-wield Fury never runs
    WORLD = setmetatable(
        { weapons = { { 100, 180, FURY_SPEED[1] }, { 60, 110, FURY_SPEED[2] } } },
        { __index = M.WORLD }
    ),
    character = function()
        local c = M.character()
        local ms, known = {}, {}
        for _, id in ipairs(M.IDS.mortal_strike) do
            ms[id] = true
        end
        for _, id in ipairs(c.known) do
            if not ms[id] then
                known[#known + 1] = id
            end
        end
        c.known, c.speed, c.meleeHaste = known, FURY_SPEED, FURY_HASTE
        c.items = { [16] = { 1, "One-Hander", "INVTYPE_WEAPON" }, [17] = { 2, "Off Hand", "INVTYPE_WEAPON" } }
        return c
    end,
    -- The class file's rates restated (as M.gain): 3.46 x speed main hand with a one-hander, 1.73 x speed off hand, +10%
    -- per rank of Dual Wield Specialization the character has (5/5 at 60, 0 at L24: the cut stops short of it); a crit
    -- doubles the swing's rage (W1); Unbridled Wrath's roll (wrath above) at the character's rank.
    gain = function(_, hand, _, flag, character)
        local rate = hand == 1 and 3.46 or 1.73 * (1 + 0.1 * (character.talents[DUAL_WIELD_SPEC] or 0))
        local paid = M.recklessCharge()
        return rate * FURY_PRICE[hand] * (flag == "CRITICAL" and 2 or 1)
            + paid
            + wrath(character.talents[UNBRIDLED_WRATH])
    end,
}, { __index = M })

-- The Fury 2H base (RP-WAR, re-pin a4bb3482df; ws.content's base for Fury 2H (wowsims.com)): the Fury character (no
-- Mortal Strike) with the world above's two-hander (3.6 s, Destiny's speed in wowsims/forever's db, the Pre-BiS Fury 2H
-- main hand) and its rage (M.gain, plus Reckless Swings' charge as Fury's); damage UNMEASURED.
local SPEARING_STRIKE = 1310222
M.Fury2H = setmetatable({
    PACK = "Fury 2H (wowsims.com)",
    character = function()
        local c, two = M.Fury.character(), M.character()
        c.speed, c.items, c.meleeHaste = two.speed, two.items, 0
        -- no Spearing Strike: the Fury 2H build lacks the talent (its log's header has no 1310222), so the world does not
        -- know the spell either (L2308); Fury's and Arms's keep both
        local known = {}
        for _, id in ipairs(c.known) do
            if id ~= SPEARING_STRIKE then
                known[#known + 1] = id
            end
        end
        local talents = {}
        for id, rank in pairs(c.talents) do
            talents[id] = id ~= SPEARING_STRIKE and rank or nil
        end
        c.known, c.talents = known, talents
        return c
    end,
    gain = function(w, hand, x, flag, character)
        local rage = M.gain(w, hand, x, flag, character)
        return hand == 1 and rage + M.recklessCharge() or rage
    end,
}, { __index = M })

-- The Protection base (wowsims packs plan, Task 6; ws.content's base for Protection (wowsims.com)): the world above with
-- wowsims/forever's prebis Protection gear (MIT, https://github.com/wowsims/forever): a one-hander (10271) at the 2.40 s
-- period of the swing pairs ({OtherID: 3, Tag: 14}) of tests/Forever/wowsims/warrior_protection.log (e4ef929e54) and a
-- shield. The mob is that log's too (L2391): level 63, a swing every 2.4 s (wowsims's 2.0 under Thunder Clap) for
-- 2640-4030 before armor (the damage rage lines, 2.5 x 0.6 x hit / c(63)), so a landed hit pays the log's rage, about 20.
-- It crushes too (x1.5, 15% of the table after its crit; 2 of the log's 76 swings: Shield Block's +75% leaves little of
-- the table). Our swings at it keep the equal-level table.
-- Our health is the log's 6299 and a healer gives back its {OtherID: 12} rate, 757 a second. The mob's 30000 health is
-- one fight of the old length, about 164 s: the log's 180 s is the loop's own cap, and a kill past it is cut off before the
-- execute phase ends. Defensive Stance up (wowsims's defaultStance); Mortal Strike is an Arms talent, so the
-- character does not know it. The client's armor and block value (UnitArmor, GetShieldBlock) are the log's:
-- Inspiration's "Armor *= 1.25" line adds 1628.5, so 6514 armor without it. The block value is (the share a "Hit for" keeps
-- of its rage line's hit) x a blocked swing's hit - the "Block for N" amount, median 107.3 over the 52 blocks, all partial;
-- the pin's own is 108: floor(260 Strength x 0.05 - 1 + 96 gear) (core/unit.go:651, Crusader's Strength not modelled).
-- PROT_DODGE: the pin gives a warrior no base dodge; the log's character has 151 Agility at 0.05% each (character.go:159)
-- and 12 dodge rating, 1% (unit.go:928), its sheet's 10.07% less Defense's 1.52 (M.blocks adds that).
local PROT_DODGE = (151 * 0.05 + 12 / 12) / 100
local PROT_SPEED = 2.40
local PROT_HEALTH, PROT_ARMOR, PROT_MOB = 6299, 6514, 63
M.Protection = setmetatable({
    PACK = "Protection (wowsims.com)", -- its own (L2308): M's is Arms
    WORLD = setmetatable({
        weapons = { { 60, 120, PROT_SPEED } },
        stats = { armor = PROT_ARMOR, block = 108 },
        targetLevel = PROT_MOB,
        mobHealth = 30000,
        mobDamage = { 2640, 4030 },
        mobPeriod = 2.4,
        heals = { 1, 757 },
        script = function(W, us, o)
            M.WORLD.script(W, us, o)
            if us then -- a spec's bare call
                us.health, us.healthMax = PROT_HEALTH, PROT_HEALTH
                us.target.level = PROT_MOB
                us.avoid.dodge = PROT_DODGE
                us.dr = PROT_ARMOR / (PROT_ARMOR + 400 + 85 * PROT_MOB) -- scenarios.lua takes our level for the mob's
            end
        end,
    }, { __index = M.WORLD }),
    character = function()
        local c = M.Fury.character()
        c.speed, c.form, c.meleeHaste = { PROT_SPEED }, M.FORM.defensive_stance, 0
        c.items = { [16] = { 1, "One-Hander", "INVTYPE_WEAPON" }, [17] = { 2, "Shield", "INVTYPE_SHIELD" } }
        return c
    end,
    -- The class file's rate restated (as M.gain): 3.46 x speed with a one-hander; a crit one more base swing; Unbridled
    -- Wrath's roll at the character's rank.
    gain = function(_, hand, _, flag, character)
        if hand ~= 1 then
            return 0
        end
        return 3.46 * PROT_SPEED * (flag == "CRITICAL" and 2 or 1) + wrath(character.talents[UNBRIDLED_WRATH])
    end,
}, { __index = M })

--- The debuffs whose uptime the loop reports (§5.1): Sunder Armor (Arms (wowsims.com) stacks it to 5) and Demoralizing
--- Shout (never cast). Returns { { key, auraID } } from instance `H`.
function M.uptime(H)
    local out = {}
    for _, key in ipairs({ "sunder_armor", "demoralizing_shout" }) do
        out[#out + 1] = { key, H.Hekili.Class.auras[key].id }
    end
    return out
end

return M
