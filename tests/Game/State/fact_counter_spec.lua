-- tests/Game/State/fact_counter_spec.lua (refactor Pr-5, lane R14; the owner's approved crossing L1819 (2)): the belief's
-- fact counter (VirtualState.lua I.facts, read by the core as Facade.FactCount). It moves where an observed fact changes
-- a believed value (a retarget, the target's death, a verdict; an avoid undo and a point-fact re-open in now_spec /
-- auras_spec) and never on a model step or a resource reading: drains with nothing new, a combo point read. Monotone;
-- never reset by a build.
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

    -- Resource values are not counted (measured, lane R14 gate rows): a combo point read (default arm) or a rage
    -- point band (bands arm) after every swing released the hold so often that Feral, Rogue and rage flicker rose
    -- (Feral 0 -> 0.12/min, Warrior Protection bands 0.20 -> 2.19/min). Only aura, verdict, undo and target facts count.
    it("does not move at a resource read, even one that changes the value", function()
        drain()
        local n = drain()
        ctl.power[POINTS] = 3 -- a builder's points, read plain
        assert.are.equal(n, drain())
        assert.are.equal(3, VS.Power(POINTS, t).est)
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

    -- (lane R14, review I1) the target's death is a fact once, whichever tell comes first: the registry's event
    -- (UNIT_DIED, PLAYER_TARGET_DIED: Sources/Target.lua died) or poll 4's plain UnitIsDead read
    local function targeted(g)
        ctl.guid.target = g
        ctl.Fire("PLAYER_TARGET_CHANGED")
        drain()
        return drain()
    end
    it("moves once at an event-told death of the target; poll 4's read of it adds nothing", function()
        local n = targeted("Creature-0-0-0-0-1-0")
        ctl.Fire("UNIT_DIED", "Creature-0-0-0-0-1-0")
        assert.are.equal(n + 1, ns.Facade.FactCount())
        ctl.dead.target = true
        assert.are.equal(n + 1, drain())
        assert.are.equal(n + 1, drain())
    end)

    it("moves once at a poll-told death; the event after it adds nothing", function()
        local n = targeted("Creature-0-0-0-0-1-0")
        ctl.dead.target = true
        assert.are.equal(n + 1, drain())
        ctl.Fire("UNIT_DIED", "Creature-0-0-0-0-1-0")
        assert.are.equal(n + 1, drain())
    end)

    it("does not move at a remembered mob's death that is not the target", function()
        targeted("Creature-0-0-0-0-2-0")
        local n = targeted("Creature-0-0-0-0-1-0")
        ctl.Fire("UNIT_DIED", "Creature-0-0-0-0-2-0")
        assert.are.equal(n, drain())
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
        local fs = require("Game.State.helpers.fake_spec")
        I.Build(fs.def(fs.new(9)), t) -- a spec with tracked auras, for the verdict
        drain()
        local k = 0
        local bytes = alloc.bytes(function()
            k = k + 1
            ctl.power[POINTS] = k % 2 * 3
            drain()
            I.AuraVerdictClosed(I.AURA_UNIT + 1, t, 0) -- a fact every drain
        end, 200)
        assert.are.equal(0, bytes)
    end)
end)
