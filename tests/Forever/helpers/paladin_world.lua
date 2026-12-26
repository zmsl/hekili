-- tests/Forever/helpers/paladin_world.lua (class-completion plan, "The per-pack gate"): the Paladin content of the
-- class-neutral headless loop, in rogue_world.lua's shape, one content per pack (M.Retribution, M.Protection): the
-- character the instance logs in as, each ability's press in the world's generic verbs, the client's usability
-- answers. IDs, costs, cooldowns and durations come from the class file (load_druid's recording load of Paladin.lua for
-- the character, the booted oracle's Hekili.Class and Hekili.State for the rest); the seal twist, Swift Judgement and
-- Holy Shield's charges restate the class file's rules (circular on purpose, as rogue_world's finishers: the loop
-- measures the picks, not the rules). The world's own: our landed swing stores an Echo (`landed`), Holy Shield's +30%
-- block on the mob's swings at us and a block spending a charge (`taking`, `took`), mana under the five-second rule.
-- Damage amounts, the weapons, the regen parts and the mana pool are UNMEASURED.
-- Credit: wowsims/forever (MIT) as the reference for the priorities and the seal, Echo and Holy Shield rules; no code
-- copied.
local ld = require("Forever.helpers.load_druid")
local world = require("Game.harness.world")

local M = {}

M.CLIENT_SPEC, M.CLASS_ID = 1486, 2 -- the client's Paladin pseudo-spec
local MANA = 0 -- Enum.PowerType
local GCD = { totem = 1.0, spell = 1.5, off = 0 }

-- UNMEASURED: the hits' amounts.
local AMOUNT = {
    judgement = 300,
    hammer_of_wrath = 500,
    holy_strike = 250,
    exorcism = 500,
    holy_shock = 350,
}

local W0
local function class()
    W0 = W0 or ld.load(nil, "src/Hekili_Paladin/Paladin.lua", "PALADIN")
    return W0
end

local function aura(W, X, dst, key, duration, stacks)
    local a = X.aura[key]
    W.applyAura(dst, a.id, duration or a.duration, stacks or 1, a.max_stack)
end
local function drop(W, e, X, key) -- aura `key` off us, if up
    local id = X.aura[key].id
    if e.auras[id] then
        e.auras[id] = nil
        W.emit({ kind = "aura", dst = e, aura = id, stacks = 0, expires = 0, duration = 0 })
    end
end
local function up(e, X, key)
    return e.auras[X.aura[key].id] ~= nil
end

-- The ranges in yards (DB2 70707 SpellMisc.RangeIndex -> SpellRange, every rank alike): Very Short Range 0-10
-- (Judgement), Combat Range 0-5 (Holy Strike), Medium Range 0-30 (Exorcism, Hammer of Wrath), Holy Shock 0-20; Self Only
-- (0) is no range check (Consecration, the seals, Swift Judgement, the auras). An unlisted spell answers melee (0-5) in
-- the fake client.
local RANGE = {
    judgement = { 0, 10 },
    swift_judgement = { 0, 0 },
    holy_shock = { 0, 20 },
    holy_strike = { 0, 5 },
    exorcism = { 0, 30 },
    hammer_of_wrath = { 0, 30 },
    consecration = { 0, 0 },
    seal_of_command = { 0, 0 },
    seal_of_righteousness = { 0, 0 },
    seal_of_the_crusader = { 0, 0 },
    seal_of_fury = { 0, 0 },
    retribution_aura = { 0, 0 },
    devotion_aura = { 0, 0 },
    concentration_aura = { 0, 0 },
    fire_resistance_aura = { 0, 0 },
    frost_resistance_aura = { 0, 0 },
    shadow_resistance_aura = { 0, 0 },
    righteous_fury = { 0, 0 },
    holy_shield = { 0, 0 },
    divine_favor = { 0, 0 },
}

local SEALS = { "seal_of_command", "seal_of_righteousness", "seal_of_the_crusader", "seal_of_fury" }
local ECHO = {
    seal_of_command = "echo_of_command",
    seal_of_righteousness = "echo_of_righteousness",
    seal_of_fury = "echo_of_fury",
}
local ECHOES = { "echo_of_command", "echo_of_righteousness", "echo_of_fury" }

-- A seal: the other seal up goes down (Unsealed Wrath's Echoes come from our landed swings: `landed`).
local function seal(key)
    return {
        effect = function(W, e, _, X)
            for _, other in ipairs(SEALS) do
                if other ~= key and up(e, X, other) then
                    drop(W, e, X, other)
                end
            end
            aura(W, X, e, key)
        end,
    }
end
local function strike(key)
    return {
        effect = function(W, e)
            W.hit(e, e.target, AMOUNT[key], 2) -- holy: Hammer of Wrath, Holy Strike, Exorcism (DB2)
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

-- The avoids each press rolls when not the special melee tables' (world.OUTCOMES, from wowsims/forever's paladin/*.go):
-- a judgement (Righteousness's and Fury's OutcomeRangedHitAndCrit since 70938, wowsims 8f7ad04996; Command's
-- OutcomeMeleeSpecialNoBlockDodgeParry) and Hammer of Wrath (OutcomeRangedHitAndCrit) can be missed only, except Seal
-- of the Crusader's judgement, which always hits (seal_of_the_crusader.go, OutcomeAlwaysHit: the judgement's effect
-- picks it); the holy spells are magic hits (OutcomeMagicHit*). Consecration's ground stays (its ticks roll).
M.OUTCOMES =
    { judgement = "miss", hammer_of_wrath = "miss", exorcism = "spell", holy_shock = "spell", holy_wrath = "spell" }

-- Each recommendable ability: `effect(W, e, p, X)`, `requires(W, e, X)`. A key missing here fails the loop.
M.MAP = {
    seal_of_command = seal("seal_of_command"),
    seal_of_righteousness = seal("seal_of_righteousness"),
    seal_of_the_crusader = seal("seal_of_the_crusader"),
    seal_of_fury = seal("seal_of_fury"),
    judgement = {
        effect = function(W, e, _, X)
            W.hit(e, e.target, AMOUNT.judgement, 2, up(e, X, "seal_of_the_crusader") and "none" or nil)
            -- shortcut: the world refunds only at 3/3 (a sure 60%); at ranks 1-2 the belief counts the mean (33/66% x
            -- 20/40%) while the truth would be a roll. No world build takes 1-2 ranks; model the roll if one does.
            -- Sanctified Judgement 3/3: 60% of the seal's current cost, Benediction's cut taken (wowsims 09ff1b358c, the
            -- game's counts; a4bb paid base x (2 - the multiplier)), as the class file books it
            if X.sanctified then
                for _, key in ipairs(SEALS) do
                    if up(e, X, key) then
                        W.gain(e, X.S.action[key].cost * 0.6)
                        break
                    end
                end
            end
        end,
        requires = function(_, e, X)
            for _, key in ipairs(SEALS) do
                if up(e, X, key) then
                    return true
                end
            end
            return false, "no seal"
        end,
    },
    hammer_of_wrath = { -- the target's true health at or under 20%
        effect = strike("hammer_of_wrath").effect,
        requires = function(_, e)
            local v = e.target
            return v ~= nil and v.health <= 0.2 * v.healthMax, "not in execute range"
        end,
    },
    holy_strike = strike("holy_strike"),
    exorcism = strike("exorcism"),
    holy_shock = {
        effect = function(W, e, _, X)
            drop(W, e, X, "divine_favor")
            W.hit(e, e.target, AMOUNT.holy_shock, 2)
        end,
    },
    consecration = {
        effect = function(W, e, _, X)
            aura(W, X, e.target, "consecrated_ground")
            W.dot(e, e.target, 1, 8, 60, 2) -- holy
        end,
    },
    divine_favor = selfAura("divine_favor"),
    holy_shield = {
        effect = function(W, e, _, X)
            aura(W, X, e, "holy_shield", nil, 4)
        end,
    },
    righteous_fury = selfAura("righteous_fury"),
    retribution_aura = selfAura("retribution_aura"),
    devotion_aura = selfAura("devotion_aura"),
    concentration_aura = selfAura("concentration_aura"),
    fire_resistance_aura = selfAura("fire_resistance_aura"),
    frost_resistance_aura = selfAura("frost_resistance_aura"),
    shadow_resistance_aura = selfAura("shadow_resistance_aura"),
    -- Templar's Bulwark: an 8 s absorb and Forbearance (60 s; wowsims templars_bulwark.go), refused under Forbearance
    templars_bulwark = {
        effect = function(W, e, _, X)
            aura(W, X, e, "templars_bulwark")
            aura(W, X, e, "forbearance")
        end,
        requires = function(_, e, X)
            return not up(e, X, "forbearance"), "forbearance"
        end,
    },
}

-- The packs' worlds: `kit` the abilities the character knows (every rank), `talents` by spell ID, `weapon` the main
-- hand, `uptime` the debuffs reported.
local PACKS = {
    -- Twist of Light: Seal of Command and Seal of Righteousness twisted, a two-hander.
    Retribution = {
        kit = {
            "seal_of_command",
            "seal_of_righteousness",
            "seal_of_the_crusader",
            "judgement",
            "hammer_of_wrath",
            "holy_strike",
            "consecration",
            "exorcism",
            "retribution_aura",
        },
        talents = { [1310735] = 1, [20375] = 1 }, -- no Reverence since a4bb3482df (builds/unsealed_wrath.siml; was 2/2)
        weapon = { 150, 230, 3.8 }, -- the speed of the log's two-hander; the amounts UNMEASURED
        -- the true regen parts: wowsims's f93a490633 log at 60 (the class file declares the same, per spec): 30.13
        -- outside (3.013 a 0.1 s tick, the whole gain) = 18.13 spirit + 12.00 casting, the buffs' mp5 (L2173)
        fsr = { 18.13, 12 },
        uptime = { "consecrated_ground" },
    },
    -- (RP-PAL) Retribution Seal of Fury: Retribution's world (the same build at a4bb3482df) that also knows Seal of Fury,
    -- twisted with Seal of Righteousness (upstream's uw_sor_sof list)
    RetributionSoF = {
        kit = {
            "seal_of_fury",
            "seal_of_righteousness",
            "seal_of_the_crusader",
            "judgement",
            "hammer_of_wrath",
            "holy_strike",
            "consecration",
            "exorcism",
            "retribution_aura",
        },
        talents = { [1310735] = 1, [20375] = 1 },
        weapon = { 150, 230, 3.8 }, -- the speed of the log's two-hander; the amounts UNMEASURED
        fsr = { 18.13, 12 }, -- Retribution's: its log's 30.13 outside, 12.00 casting
        uptime = { "consecrated_ground" },
    },
    -- Seal of Fury, Holy Shield and Swift Judgement, a one-hander and a shield; the mob's swings at us blocked.
    Protection = {
        kit = {
            "seal_of_fury",
            "seal_of_the_crusader",
            "judgement",
            "swift_judgement",
            "hammer_of_wrath",
            "holy_strike",
            "consecration",
            "exorcism",
            "holy_shock",
            "holy_shield",
            "righteous_fury",
            "retribution_aura",
            "templars_bulwark",
        },
        talents = { [1310994] = 1, [20925] = 1, [20473] = 1, [1328544] = 1, [1311015] = 1 }, -- Shieldsworn: the pin's preset (R28)
        weapon = { 70, 130, 2.7 },
        -- the off hand the class file's `equipped.shield` reads (Shieldsworn's return and spell block): the request's
        -- Force Reactive Disk
        items = { [17] = { 18168, "Force Reactive Disk", "INVTYPE_SHIELD" } },
        fsr = { 16.5, 0 }, -- the e4ef929e54 log: 16.50 outside, none casting (was 17.38)
        uptime = { "consecrated_ground" },
    },
    -- Holy Shock: Seal of Command, Holy Shock under Divine Favor; wowsims/forever's builds/holy_shock.siml talents at
    -- f93a490633 (05025210221021--0523300121130133, 23 Holy to 28 Retribution: the selector's build), the log's pool
    -- (3422), its regen parts (3.013 a 0.1 s tick outside the rule, 1.744 inside) and its main hand (3.8 s, a two-hander).
    HolyShock = {
        kit = {
            "seal_of_command",
            "seal_of_righteousness",
            "seal_of_the_crusader",
            "judgement",
            "hammer_of_wrath",
            "holy_strike",
            "consecration",
            "exorcism",
            "holy_shock",
            "divine_favor",
            "retribution_aura",
        },
        talents = {
            [20262] = 5, -- Divine Strength
            [1310899] = 2, -- Reverence
            [20224] = 5, -- Improved Seals
            [429144] = 2, -- Purifying Power
            [20216] = 1, -- Divine Favor
            [1237268] = 2, -- Holy Conduit
            [1310904] = 2, -- Divine Precision
            [426065] = 1, -- Infusion of Light
            [1311606] = 1, -- Holy Shock
            [1310905] = 2, -- Consecrated Ground
            [20101] = 5, -- Benediction
            [25956] = 2, -- Improved Judgement
            [20117] = 3, -- Conviction
            [1311074] = 3, -- Sanctified Judgement
            [20375] = 1, -- Seal of Command
            [26022] = 2, -- Pursuit of Justice
            [9799] = 1, -- Eye for an Eye
            [20066] = 1, -- Repentance
            [1311087] = 1, -- Sacred Arbiter
            [20111] = 3, -- Two-Handed Weapon Specialization
            [20049] = 3, -- Vengeance
            [1311084] = 3, -- Champion of the Light
        },
        weapon = { 150, 230, 3.8 }, -- the speed of the log's two-hander; the amounts UNMEASURED
        -- Reverence 2/2 (its talents above): the parts hold its 30%; 30.13 outside = 12.69 + 17.44 casting, the spirit
        -- regen S = 12.69 / 0.7 = 18.13, Retribution's (L2173)
        fsr = { 12.69, 17.44, share = 0.3 },
        max = 3422,
        uptime = { "consecrated_ground" },
    },
}

-- Swift Judgement: a second Judgement on its own cooldown (hotfix 113554, wowsims swift_judgement.go).
M.MAP.swift_judgement = M.MAP.judgement

-- The class data a press reads from a booted instance `H` (once per instance): each aura's ID, duration and stacks,
-- Unsealed Wrath, Sanctified Judgement, each ability's known rank IDs.
local cache = setmetatable({}, { __mode = "k" })
local function classData(H, C)
    if cache[H] then
        return cache[H]
    end
    local X = { aura = {}, ids = C.IDS }
    cache[H] = X
    for key, a in pairs(H.Hekili.Class.auras) do
        if type(key) == "string" and type(a) == "table" and a.id then
            local d = a.duration
            X.aura[key] = { id = a.id, duration = type(d) == "function" and d() or d or 0, max_stack = a.max_stack }
        end
    end
    local talent = H.Hekili.State.talent
    -- Sanctified Judgement's refund in the world: only at 3/3, a sure one (the class file books none at 1-2, a random
    -- proc it only may gain; the world builds take none there)
    X.S, X.sanctified = H.Hekili.State, (talent.sanctified_judgement.rank or 0) >= 3
    return X
end

local function content(name, pack)
    local P = PACKS[name]
    local C = { PACK = pack or name, IDS = {} }
    C.SPEC = ({ Retribution = 100023, Protection = 100022, HolyShock = 100023, RetributionSoF = 100023 })[name]

    function C.character()
        local w = class()
        local known, ranges = {}, {}
        for _, key in ipairs(P.kit) do
            local a = assert(w.abilities[key], key)
            local ids = { a.id }
            for _, id in ipairs(type(a.copy) == "table" and a.copy or {}) do
                ids[#ids + 1] = id
            end
            C.IDS[key] = ids
            for _, id in ipairs(ids) do
                known[#known + 1] = id
                ranges[id] = RANGE[key]
            end
        end
        return {
            class = "PALADIN",
            classID = M.CLASS_ID,
            specID = M.CLIENT_SPEC,
            level = 60,
            known = known,
            talents = P.talents,
            power = { type = MANA, token = "MANA", max = P.max or 6000 },
            speed = { P.weapon[3] },
            items = P.items,
            ranges = ranges,
        }
    end

    -- The class's world hooks on us, from the class file's aura IDs: our landed swing stores an Echo; Holy Shield
    -- raises the block chance on a swing at us by 30% and a block spends one of its charges.
    local function hooks(_, us)
        local A = class().auras
        local hs = A.holy_shield.id
        -- Unsealed Wrath (wowsims applyUnsealedWrath): the active seal's Echo gains a stack, the others are spent.
        -- shortcut: our white swings only; wowsims also hears landed specials, model them if a pack leans on it.
        us.landed = function(W, act)
            if act ~= "WOUND" or not (P.talents and P.talents[1310735]) then
                return
            end
            local own
            for _, key in ipairs(SEALS) do
                if ECHO[key] and us.auras[A[key].id] then
                    own = ECHO[key]
                end
            end
            if not own then
                return
            end
            for _, key in ipairs(ECHOES) do
                local id = A[key].id
                if key == own then
                    W.applyAura(us, id, A[key].duration, 1, A[key].max_stack)
                elseif us.auras[id] then
                    us.auras[id] = nil
                    W.emit({ kind = "aura", dst = us, aura = id, stacks = 0, expires = 0, duration = 0 })
                end
            end
        end
        us.taking = function(_, _, rates)
            if us.auras[hs] then
                rates.block = (rates.block or 0) + 0.3
            end
        end
        us.took = function(W, _, act)
            local a = us.auras[hs]
            if a and act == "BLOCK" then
                a.stacks = a.stacks - 1
                if a.stacks <= 0 then
                    us.auras[hs] = nil
                end
                W.emit({
                    kind = "aura",
                    dst = us,
                    aura = hs,
                    stacks = math.max(0, a.stacks),
                    expires = a.stacks > 0 and a.expires or 0,
                    duration = a.stacks > 0 and a.duration or 0,
                })
            end
        end
    end

    -- Level 60 against a level 60 mob in melee range swinging at us, the pack's main hand, 6000 mana full and under
    -- the five-second rule, a mob of 15000 health (about 3 minutes).
    C.WORLD = {
        level = 60,
        weapons = { P.weapon },
        max = P.max or 6000,
        fsr = { [MANA] = P.fsr },
        power = P.max or 6000,
        mobHealth = 15000,
        script = hooks,
    }

    -- No other power read (mana is secret in combat); our attack speed read out of combat (probe W PR2), which the
    -- swing gap's `mainhand_remains` projects with.
    C.OBSERVE = { powerTokens = { [MANA] = "MANA" }, playerSpeed = true }

    -- No power is swing-paid.
    function C.gain()
        return 0
    end

    --- The resolved press of `key` from instance `H` (the oracle's: its state is true): the highest known rank's ID
    --- and every known rank's, the cost, the cooldown, GCD and cast time, the mapping's effects. Raises "unmapped key".
    function C.resolve(key, H)
        local m = M.MAP[key]
        if not m then
            error("unmapped key " .. tostring(key), 2)
        end
        local a = H.Hekili.Class.abilities[key]
        local X = classData(H, C)
        local S = H.Hekili.State
        local p = {
            spell = H.ns.VirtualState.KnownID(a.id),
            ids = C.IDS[key],
            cost = S.action[key].cost or 0,
            pt = MANA,
            cooldown = tonumber(a.cooldown) or S.action[key].cooldown or 0,
            restartsSwing = a.restartsSwing,
            gcd = GCD[a.gcd or "spell"],
            offGcd = a.gcd == "off",
            cast = S.action[key].cast_time or tonumber(a.cast) or 0,
            refund = world.refundOf(H.Hekili.Class, key), -- an avoid gives back the kit's share (W.hit)
            outcomes = M.OUTCOMES[key], -- nil: the special melee tables
        }
        p.requires = function(W, e)
            if m.requires then
                return m.requires(W, e, X)
            end
            return true
        end
        p.effect = function(W, e)
            if m.effect then
                m.effect(W, e, p, X)
            end
        end
        return p
    end

    --- The client's usability answers for every known rank of every mapped kit ability: unusable (not for power)
    --- when the mapping's requirement fails in the true world, else usable when mana covers the cost, short when not.
    function C.usable(H)
        local out = {}
        local X = classData(H, C)
        for key, m in pairs(M.MAP) do
            if H.Hekili.Class.abilities[key] and C.IDS[key] then
                local function answer(W, e, power)
                    if m.requires and not m.requires(W, e, X) then
                        return false, false
                    end
                    local c = H.Hekili.State.action[key].cost or 0
                    return power >= c, power < c
                end
                for _, id in ipairs(C.IDS[key]) do
                    out[#out + 1] = { id, answer }
                end
            end
        end
        table.sort(out, function(x, y)
            return x[1] < y[1]
        end)
        return out
    end

    --- The debuffs whose uptime the loop reports and self-checks: { { key, auraID } } from instance `H`.
    function C.uptime(H)
        local out = {}
        for _, key in ipairs(P.uptime) do
            out[#out + 1] = { key, H.Hekili.Class.auras[key].id }
        end
        return out
    end

    return C
end

M.Retribution, M.Protection =
    content("Retribution", "Retribution (wowsims.com)"), content("Protection", "Protection (wowsims.com)")
M.HolyShock = content("HolyShock", "Holy Shock (wowsims.com)")
M.RetributionSoF = content("RetributionSoF", "Retribution Seal of Fury (wowsims.com)")

return M
