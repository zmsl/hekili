-- tests/Game/State/fact_counter_spec.lua (refactor Pr-5, lane R14; the owner's approved crossing L1819 (2)): the belief's
-- fact counter (VirtualState.lua I.facts, read by the core as Facade.FactCount). It moves where an observed fact changes
-- a believed value (an exact read that moved a resource, a retarget, a verdict) and never on a model step: drains with
-- nothing new, a usable answer, a re-read that confirms the belief. Monotone; never reset by a build.
local load = require("Game.State.helpers.load")
local fake = require("Game.State.helpers.fake_api")
local alloc = require("Game.State.helpers.alloc")

local ENERGY, POINTS = 3, 4

describe("the fact counter (lane R14)", function()
    local ns, VS, I, api, ctl, saved, t

    before_each(function()
        api, ctl = fake.new()
        saved = {}
        for k, v in pairs({
            CreateFrame = api.CreateFrame,
            issecretvalue = api.issecretvalue,
            GetTime = api.GetTime,
            debugprofilestop = function()
                return 0
            end,
        }) do
            saved[k] = rawget(_G, k) or false
            _G[k] = v
        end
        ns = load.module()
        VS, I = ns.VirtualState, ns.VirtualStateInternal
        I.Build({
            abilities = {},
            abilityIds = {},
            abilitySlot = {},
            resources = {
                { key = "energy", type = ENERGY, token = "ENERGY", max = 100, rest = true, regen = 10 },
                { key = "points", type = POINTS, token = "COMBO_POINTS", max = 5, onTarget = true },
            },
            auras = {},
            auraIds = {},
            talents = {},
            units = { "player", "target" },
            fsr = load.constant("FSR"),
            gcdSpell = load.constant("GCD_SPELL"),
            oracleMin = load.constant("ORACLE_MIN"),
        }, 1)
        VS.Start(api)
        t = 100
        ctl.combat = true
        ctl.power[POINTS] = 0
    end)

    after_each(function()
        for k, v in pairs(saved) do
            _G[k] = v or nil
        end
    end)

    local function drain()
        t = t + 0.2
        ctl.now = t
        VS.Drain(t)
        return ns.Facade.FactCount()
    end

    it("is the facade's one read of I.facts", function()
        I.facts = 41
        assert.are.equal(41, ns.Facade.FactCount())
    end)

    it("moves at an exact read that changes a resource, not at one that confirms it", function()
        drain()
        local n = drain()
        assert.are.equal(n, drain()) -- the points read 0 again: nothing new
        ctl.power[POINTS] = 3 -- a builder's points, read plain
        local m = drain()
        assert.is_true(m > n)
        assert.are.equal(m, drain()) -- read 3 again: no fact
        assert.are.equal(m, drain())
    end)

    it("moves at a retarget", function()
        drain()
        local n = drain()
        ctl.guid.target = "Creature-0-0-0-0-2-0"
        t = t + 0.01
        ctl.now = t
        ctl.Fire("PLAYER_TARGET_CHANGED")
        I.Sources.Flush()
        I.Fold(t)
        assert.is_true(ns.Facade.FactCount() > n)
    end)

    it("moves at a verdict", function()
        local fs = require("Game.State.helpers.fake_spec")
        I.Build(fs.def(fs.new(9)), t) -- a spec with tracked auras
        local n = ns.Facade.FactCount()
        I.AuraVerdictClosed(I.AURA_UNIT + 1, t, 0)
        assert.is_true(ns.Facade.FactCount() > n)
    end)

    it("no fact, no move: many drains of a steady world, and a rebuild keeps the count", function()
        drain()
        local n = drain()
        for _ = 1, 50 do
            assert.are.equal(n, drain())
        end
        I.facts = n + 5
        I.Build(I.def, t)
        assert.is_true(ns.Facade.FactCount() >= n + 5) -- never reset (a rebuild re-announces the target: one more)
    end)

    it("allocates nothing while it counts", function()
        drain()
        local k = 0
        local bytes = alloc.bytes(function()
            k = k + 1
            ctl.power[POINTS] = k % 2 * 3 -- a fact every drain
            drain()
        end, 200)
        assert.are.equal(0, bytes)
    end)
end)
