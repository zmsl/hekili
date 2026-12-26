-- tests/Forever/helpers/rogue_world.lua (class-completion plan, "The per-pack gate"): the Rogue content of the
-- class-neutral headless loop, in warrior_world.lua's shape, one content per spec (M.Combat, M.Assassination,
-- M.Subtlety, each on its "<Spec> (wowsims.com)" pack): the character the instance logs in as, each ability's press in
-- the world's generic verbs, the client's usability answers. IDs, costs, cooldowns and durations come from the class
-- file (load_druid's recording load of Rogue.lua for the character, the booted oracle's Hekili.Class and Hekili.State
-- for the rest); the finishers' per-point durations and Relentless Strikes's refund restate the class file's rules
-- (circular on purpose, as warrior_world's rage: the loop measures the picks, not the rules). Damage amounts and the
-- weapons are UNMEASURED. Shortcuts: the client's IsStealthed answers false throughout (fake_api; UPDATE_STEALTH never
-- fires), so the belief holds Stealth and Vanish from our casts only, the in-combat secret case. Slice and Dice splits
-- (Task 8c): the belief's Slice and Dice, Rupture and combo points equal the oracle's at every `-> slice_and_dice`
-- split (Subtlety rupture 284, hemorrhage 67; Combat sinister_strike 20, eviscerate 17 over seeds 1-20); the split is
-- pooled energy's ready time landing 0.1-0.2 s later than the oracle's, past Slice and Dice's expiry or its 2 s line.
-- API deviation (energy secret in combat): the sim seeds energy from floor(Power().lo) (Facade UnitPower), and not
-- knowing the regen tick phase pads TimeToResource up to 0.1 s. Shared replay/harness limit (reported centrally, RL10):
-- this world's 0.1 s regen tick orders after a same-instant press, keeping the belief up to 1 energy under truth;
-- seeding the sim from the true energy (scratch counterfactual) leaves Subtlety 27 and 0. Credit:
-- wowsims/forever (MIT) as the reference for the priorities the packs follow; no code copied.
local ld = require("Forever.helpers.load_druid")
local world = require("Game.harness.world")

local M = {}

M.CLIENT_SPEC, M.CLASS_ID = 1488, 4 -- the client's Rogue pseudo-spec
local ENERGY, POINTS = 3, 4 -- Enum.PowerType
local TOKENS = { [ENERGY] = "ENERGY", [POINTS] = "COMBO_POINTS" }
local GCD = { totem = 1.0, spell = 1.5, off = 0 }
local ENERGY_REGEN = 10 -- a second (the Druid's probe: 10.001 out of combat)
local RELENTLESS = 25

-- UNMEASURED: the hits' amounts.
local AMOUNT = {
    sinister_strike = 120,
    backstab = 200,
    mutilate = 220,
    hemorrhage = 110,
    ghostly_strike = 130,
    ambush = 300,
    eviscerate = 450,
    shank = 90,
}

local W0
local function class()
    W0 = W0 or ld.load(nil, "src/Hekili_Rogue/Rogue.lua", "ROGUE")
    return W0
end

local function aura(W, X, dst, key, duration)
    local a = X.aura[key]
    W.applyAura(dst, a.id, duration or a.duration, 1, a.max_stack)
end
local function drop(W, e, X, key) -- aura `key` off us, if up
    local id = X.aura[key].id
    if e.auras[id] then
        e.auras[id] = nil
        W.emit({ kind = "aura", dst = e, aura = id, stacks = 0, expires = 0, duration = 0 })
    end
end
local function stealthed(e, X)
    return e.auras[X.aura.stealth.id] ~= nil or e.auras[X.aura.vanish.id] ~= nil
end

-- A builder: its hit, Cold Blood taken; `debuffKey` on a landed hit.
local function strike(key, debuffKey)
    return {
        effect = function(W, e, _, X)
            drop(W, e, X, "cold_blood")
            if W.hit(e, e.target, AMOUNT[key], 1).act == "WOUND" and debuffKey then
                aura(W, X, e.target, debuffKey)
            end
        end,
        points = key == "mutilate" and 2 or 1,
    }
end
-- A finisher: `effect(W, e, cp, X)` before its points go; Relentless Strikes's 25, rolled.
local function finisher(effect)
    return {
        effect = function(W, e, _, X)
            local cp = W.res(e, POINTS)
            drop(W, e, X, "boot_knife") -- its charge goes with the cast, landed or not (EV-0263); the press is priced
            effect(W, e, cp, X)
            -- an avoided finisher keeps its points and procs nothing (wowsims ApplyFinisher runs on a landed one only)
            -- the proc is chance x points (rank x 4% a point, one proc, wowsims rogue.go:107-114): the world rolls it
            -- (W.krng, its own proc stream), as the game does; the belief counts it only at 100% (L1832, owner L1397)
            local share = math.min(1, 0.04 * X.relentless * cp)
            if share > 0 and (not e.lastHit or e.lastHit.act == "WOUND") and (share >= 1 or W.krng.chance(share)) then
                W.emit({ kind = "gain", src = e, pt = ENERGY, rage = RELENTLESS })
            end
        end,
        points = "all",
        requires = function(W, e)
            return W.res(e, POINTS) > 0, "no combo points"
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

-- The avoids each press rolls when not the special melee tables' (world.OUTCOMES, from wowsims/forever's rogue/*.go):
-- the from-behind strikes can be missed only (OutcomeMeleeSpecialNoBlockDodgeParry*).
M.OUTCOMES = { backstab = "miss", ambush = "miss", garrote = "miss" }

-- Each recommendable ability: `effect(W, e, p, X)`, `requires(W, e, X)`, `points`, `extra(p)`. A key missing here
-- fails the loop.
M.MAP = {
    sinister_strike = strike("sinister_strike"),
    backstab = strike("backstab"),
    mutilate = strike("mutilate"),
    hemorrhage = strike("hemorrhage", "hemorrhage"),
    ghostly_strike = {
        effect = function(W, e, _, X)
            W.hit(e, e.target, AMOUNT.ghostly_strike, 1)
            aura(W, X, e, "ghostly_strike")
            aura(W, X, e, "ghostly_strike_next")
        end,
        points = 1,
    },
    ambush = {
        effect = function(W, e, _, X)
            drop(W, e, X, "cold_blood")
            drop(W, e, X, "ghostly_strike_next")
            W.hit(e, e.target, AMOUNT.ambush, 1)
        end,
        points = 1,
        requires = function(_, e, X)
            return stealthed(e, X) or e.auras[X.aura.ghostly_strike_next.id] ~= nil, "not stealthed"
        end,
    },
    garrote = {
        effect = function(W, e, _, X)
            drop(W, e, X, "ghostly_strike_next")
            if W.hit(e, e.target, nil, 1).act == "WOUND" then
                -- Blood Splatter (1329256): +9 s, three more 3 s ticks (wowsims's logs: 27 s)
                aura(W, X, e.target, "garrote", 18 + 9 * X.bs)
                W.dot(e, e.target, 3, 6 + 3 * X.bs, 50, 1)
            end
        end,
        points = 1,
        requires = function(_, e, X)
            return stealthed(e, X) or e.auras[X.aura.ghostly_strike_next.id] ~= nil, "not stealthed"
        end,
    },
    eviscerate = finisher(function(W, e, _, X)
        drop(W, e, X, "cold_blood")
        W.hit(e, e.target, AMOUNT.eviscerate, 1)
    end),
    slice_and_dice = finisher(function(W, e, cp, X)
        aura(W, X, e, "slice_and_dice", (6 + 3 * cp) * (1 + 0.15 * X.isnd))
    end),
    death_mark = finisher(function(W, e, _, X)
        if W.hit(e, e.target, nil, 1).act == "WOUND" then
            aura(W, X, e.target, "death_mark")
        end
    end),
    shank = { -- no combo point (wowsims's Shank is no builder); an always-hit strike, energy back, Venom's buff
        effect = function(W, e, _, X)
            W.hit(e, e.target, AMOUNT.shank, 1)
            W.emit({ kind = "gain", src = e, pt = ENERGY, rage = 25 + 3 * X.fos })
            if X.boot then
                W.emit({ kind = "gain", src = e, pt = POINTS, rage = 2 })
                aura(W, X, e, "boot_knife") -- the next finisher's -10 energy (build 71309)
            end
            if X.venom then
                aura(W, X, e, "venom")
            end
        end,
    },
    rupture = finisher(function(W, e, cp, X)
        if W.hit(e, e.target, nil, 1).act == "WOUND" then
            aura(W, X, e.target, "rupture", 6 + 2 * cp + 6 * X.bs) -- Blood Splatter: +6 s, three more 2 s ticks
            W.dot(e, e.target, 2, 3 + cp + 3 * X.bs, 60, 1)
        end
    end),
    expose_armor = finisher(function(W, e, _, X)
        if W.hit(e, e.target, nil, 1).act == "WOUND" then
            aura(W, X, e.target, "expose_armor")
        end
    end),
    kick = {},
    adrenaline_rush = { -- +100% energy regen: the world's 10 a second again, while it lasts
        extra = function(p)
            local a = class().auras.adrenaline_rush
            p.aura = {
                id = a.id,
                duration = a.duration,
                tick = { pt = ENERGY, every = 0.1, amount = ENERGY_REGEN * 0.1 },
            }
        end,
    },
    blade_flurry = selfAura("blade_flurry"),
    berserking = selfAura("berserking"), -- the Troll racial (Hekili_Shared): its buff only; its haste is not modelled
    cold_blood = selfAura("cold_blood"),
    eureka = selfAura("eureka"), -- the Gnome racial (Hekili_Shared/Races/Gnome.lua): its 8 s buff; the cost cut is the state's
    premeditation = {
        extra = function(p)
            p.gain = { POINTS, 2 }
        end,
    },
    -- the world's cooldowns and the client's answers (every rank): every other Rogue ability the pack registers (its
    -- `resets`; owner, ledger L854: Forever's Preparation resets them all, wowsims's list is narrower)
    preparation = {
        effect = function(W, e)
            for _, key in ipairs(assert(class().abilities.preparation.resets, "preparation.resets")) do
                local a = class().abilities[key]
                local ids = { a.id }
                for _, id in ipairs(type(a.copy) == "table" and a.copy or {}) do
                    ids[#ids + 1] = id
                end
                W.resetCooldown(e, key, ids)
            end
        end,
    },
    stealth = {
        effect = function(W, e, _, X)
            aura(W, X, e, "stealth")
        end,
        requires = function(W)
            return not W.combat, "in combat"
        end,
    },
    vanish = selfAura("vanish"),
}

-- The three packs' worlds: `kit` the abilities the character knows (every rank), `talents` by spell ID, `uptime` the
-- debuffs reported.
local COMMON = {
    "sinister_strike",
    "backstab",
    "eviscerate",
    "slice_and_dice",
    "rupture",
    "expose_armor",
    "kick",
    "ambush",
    "garrote",
    "shank",
    "stealth",
    "vanish",
}
local function kit(extra)
    local out = {}
    for _, k in ipairs(COMMON) do
        out[#out + 1] = k
    end
    for _, k in ipairs(extra) do
        out[#out + 1] = k
    end
    return out
end
-- The wowsims.com builds (tools/wowsims/specs/rogue_<spec>.lua's talent strings): the abilities and the talents the
-- packs and the kit read.
local PACKS = {
    -- Combat SS (presets.ts TALENTS_COMBAT_SS at 4b0030a44b): Efficient Strikes 2, Improved Slice and Dice 3, Flawless
    -- Execution, Flash of Steel 5, Adrenaline Rush, Blade Flurry, Cold Blood (no Relentless Strikes).
    Combat = {
        kit = kit({ "adrenaline_rush", "blade_flurry", "cold_blood" }),
        talents = { [13732] = 2, [14165] = 3, [1310711] = 1, [1329284] = 5 },
        uptime = { "rupture", "garrote" },
    },
    -- Asn Muti: Efficient Strikes 2, Improved Slice and Dice 3, Relentless Strikes 5, Flawless Execution, Cold Blood,
    -- Mutilate, Venom, Blood Splatter (Garrote and Rupture longer: the kit reads it).
    Assassination = {
        kit = kit({ "mutilate", "cold_blood" }),
        talents = { [13732] = 2, [14165] = 3, [14179] = 5, [1310711] = 1, [1329328] = 1, [1329256] = 1 },
        uptime = { "rupture", "garrote" },
    },
    -- Subtlety "Death Mark with Slice" (TALENTS_SUB_DM at 2ba0dc8425; a4bb's Improved Ambush 3 gone, Serrated Blades 3 in):
    -- Efficient Strikes 2, Improved Slice and Dice 3, Serrated Blades 3, Dirty Deeds 2, Hemorrhage, Premeditation,
    -- Preparation, Ghostly Strike, Death Mark, Blood Splatter, Boot Knife 5 (no Cold Blood, no Relentless Strikes).
    Subtlety = {
        kit = kit({ "hemorrhage", "premeditation", "preparation", "ghostly_strike", "death_mark" }),
        talents = {
            [13732] = 2,
            [14165] = 3,
            [14171] = 3,
            [14082] = 2,
            [16511] = 1,
            [14183] = 1,
            [14185] = 1,
            [14278] = 1,
            [1316709] = 1,
            [1329256] = 1,
            [1329286] = 5,
        },
        uptime = { "rupture", "hemorrhage" },
    },
}

-- The class data a press reads from a booted instance `H` (once per instance): each aura's ID, duration and stacks,
-- and the talents the rules read.
local cache = setmetatable({}, { __mode = "k" })
local function classData(H)
    if cache[H] then
        return cache[H]
    end
    local X = { aura = {} }
    cache[H] = X
    for key, a in pairs(H.Hekili.Class.auras) do
        if type(key) == "string" and type(a) == "table" and a.id then
            local d = a.duration
            X.aura[key] = { id = a.id, duration = type(d) == "function" and d() or d or 0, max_stack = a.max_stack }
        end
    end
    local talent = H.Hekili.State.talent
    X.relentless = talent.relentless_strikes.rank or 0
    X.fos = talent.flash_of_steel.rank or 0
    X.venom = talent.venom.enabled == true
    X.boot = (talent.boot_knife.rank or 0) >= 5
    X.isnd = talent.improved_slice_and_dice.rank or 0
    X.bs = talent.blood_splatter.rank or 0
    return X
end

-- `race` "Gnome": the Gnome character (race, its Eureka! known by the Rogue's ID, Expansive Mind's +5% energy: 105).
local EUREKA_ID = 1259812
-- Whether Eureka!'s cost cut reaches ability `a` (the race pack's scope list: its ID or a rank), once at boot.
local function eurekaScope(H, a)
    local mods = H.ns.raceMods.costMods[1]
    if not mods then
        return false
    end
    for _, spell in ipairs(mods.spells) do
        if spell == a.id then
            return true
        end
        for _, c in ipairs(type(a.copy) == "table" and a.copy or {}) do
            if c == spell then
                return true
            end
        end
    end
    return false
end

local function content(name, race)
    local P = PACKS[name]
    local C = { PACK = name .. " (wowsims.com)", IDS = {} }
    local gnome = race == "Gnome"
    local max = gnome and 105 or 100
    C.SPEC = ({ Assassination = 100041, Combat = 100042, Subtlety = 100043 })[name]

    function C.character()
        local w = class()
        local known = {}
        for _, key in ipairs(P.kit) do
            local a = assert(w.abilities[key], key)
            local ids = { a.id }
            for _, id in ipairs(type(a.copy) == "table" and a.copy or {}) do
                ids[#ids + 1] = id
            end
            C.IDS[key] = ids
            for _, id in ipairs(ids) do
                known[#known + 1] = id
            end
        end
        if gnome then -- only its own class's Eureka! is learned (the others are other classes' spells)
            C.IDS.eureka = { EUREKA_ID }
            known[#known + 1] = EUREKA_ID
        end
        return {
            race = race,
            class = "ROGUE",
            classID = M.CLASS_ID,
            specID = M.CLIENT_SPEC,
            level = 60,
            known = known,
            talents = P.talents,
            power = { type = ENERGY, token = TOKENS[ENERGY], max = max },
            speed = { 2.6, 1.8 },
        }
    end

    -- Level 60 against a level 60 mob in melee range, a sword and a dagger, energy at 100 regenerating 10 a second,
    -- combo points beside it, a mob of 15000 health (about 3 minutes).
    C.WORLD = {
        level = 60,
        weapons = { { 70, 130, 2.6 }, { 40, 75, 1.8 } },
        max = max,
        res = { [POINTS] = { cur = 0, max = 5 } },
        regen = { [ENERGY] = ENERGY_REGEN },
        power = max,
        mobHealth = 15000,
    }

    -- The client's other power reads: combo points plain (research addendum), energy never. UnitPowerMax answers the
    -- world's pools, plain [W PR16]: the points' 5 as live (2026-11-23 capture, SNAP resource COMBO_POINTS max=5), not
    -- the fake's 100, so a builder at 5 points is at the cap (L1832: the point fact is silent there).
    C.OBSERVE = { plainPower = { [POINTS] = "always" }, powerTokens = TOKENS, powerMax = true }

    -- No power is swing-paid.
    function C.gain()
        return 0
    end

    --- The resolved press of `key` from instance `H` (the oracle's: its state is true): the highest known rank's ID
    --- and every known rank's, the state's cost, the cooldown and GCD, the mapping's effects; an ability that starts
    --- combat breaks Stealth and Vanish first. Raises "unmapped key".
    function C.resolve(key, H)
        local m = M.MAP[key]
        if not m then
            error("unmapped key " .. tostring(key), 2)
        end
        local a = H.Hekili.Class.abilities[key]
        local X = classData(H)
        local S = H.Hekili.State
        local p = {
            spell = H.ns.VirtualState.KnownID(a.id),
            ids = C.IDS[key],
            cost = a.spendType == "energy" and (S.action[key].cost or 0) or 0,
            pt = a.spendType == "energy" and ENERGY or nil,
            cooldown = tonumber(a.cooldown) or S.action[key].cooldown or 0,
            restartsSwing = a.restartsSwing,
            gcd = GCD[a.gcd or "spell"],
            offGcd = a.gcd == "off",
            cast = 0,
            refund = world.refundOf(H.Hekili.Class, key), -- an avoid gives back the kit's share (W.hit)
            outcomes = M.OUTCOMES[key], -- nil: the special melee tables
        }
        if m.points then
            p.points = { POINTS, m.points }
        end
        if m.extra then
            m.extra(p)
        end
        p.requires = function(W, e)
            if m.requires then
                return m.requires(W, e, X)
            end
            return true
        end
        p.effect = function(W, e)
            if a.startsCombat then
                drop(W, e, X, "stealth")
                drop(W, e, X, "vanish")
            end
            if m.effect then
                m.effect(W, e, p, X)
            end
        end
        return p
    end

    --- The client's usability answers for every known rank of every mapped kit ability: unusable (not for power)
    --- when the mapping's requirement fails in the true world, else usable when energy covers the cost, short when
    --- not.
    function C.usable(H)
        local out = {}
        local X = classData(H)
        for key, m in pairs(M.MAP) do
            local a = H.Hekili.Class.abilities[key]
            if a and C.IDS[key] then
                local c = a.spendType == "energy" and (H.Hekili.State.action[key].cost or 0) or 0
                local scoped = eurekaScope(H, a) -- Eureka! up cuts the price of what it scopes (the press's price does)
                local function answer(W, e, power)
                    if m.requires and not m.requires(W, e, X) then
                        return false, false
                    end
                    local price = scoped and e.auras[X.aura.eureka.id] and c * 0.9 or c
                    return power + 1e-9 >= price, power + 1e-9 < price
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

M.Combat, M.Assassination, M.Subtlety = content("Combat"), content("Assassination"), content("Subtlety")
-- The same three packs as a Gnome (GNOME-120, L2317): Eureka! pressed when the pack recommends it.
M.Gnome = {
    Combat = content("Combat", "Gnome"),
    Assassination = content("Assassination", "Gnome"),
    Subtlety = content("Subtlety", "Gnome"),
}

return M
