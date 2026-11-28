-- tests/Game/State/epochs_spec.lua: the aura application serial (refactor lane 8, Pr-6 epochs; Families/Auras.lua U.ser)
-- and the same-drain recast (belief-systematic part A, D-A5 / Q1), pinned on the tree before the lane (forever 950cb85dd).
local load = require("Game.State.helpers.load")
local fake = require("Game.State.helpers.fake_api")
local fs = require("Game.State.helpers.fake_spec")

describe("epochs: the aura application serial (Pr-6)", function()
    local VS, I, S, Obs, ctl, api
    local SHOUT, REND = 1, 2 -- aura indices in fs.def

    before_each(function()
        api, ctl = fake.new()
        local ns = load.module()
        VS, I = ns.VirtualState, ns.VirtualStateInternal
        S, Obs = I.Sources, VS.Obs
        I.Build(fs.def(fs.new(9)), 1)
        VS.Start(api)
        ctl.Tick(1)
        ctl.Fire("PLAYER_REGEN_DISABLED")
        ctl.auras.player.HELPFUL[1] = fake.SECRET -- both walks secret: a tab's walk of the old mob closes nothing
        ctl.auras.target.HARMFUL[1] = fake.SECRET
        I.ObsLog.Clear(I.log)
    end)

    local function fold(t)
        ctl.now = t
        ctl.Tick(t)
        I.Fold(t, false)
        I.Settle(t)
    end
    local function ser(u, j)
        return I.auras.ser[u][j]
    end
    local function inst(u, j)
        return I.auras.inst[u][j]
    end
    -- A plain read of aura j on unit u staged at t (rem 0: down).
    local function read(u, j, t, rem, stacks)
        S.Direct(Obs.Read, t, (u - 1) * I.AURA_UNIT + j, rem, I.ReadOf.Aura + (stacks or 0) * I.AURA_STACK)
    end
    local function tab(guid, t)
        ctl.now = t
        ctl.guid.target = guid
        ctl.Fire("PLAYER_TARGET_CHANGED")
        fold(t + 0.05) -- the drain a frame later
    end

    it("is new at an open and at our cast's refresh, kept by a read of the up aura and a dose, 0 down", function()
        read(1, SHOUT, 10, 30, 1)
        fold(10)
        local s1, i1 = ser(1, SHOUT), inst(1, SHOUT)
        assert.is_true(s1 > 0)
        read(1, SHOUT, 11, 29, 2) -- the same application read again, one more stack
        fold(11)
        assert.are.same({ s1, i1 }, { ser(1, SHOUT), inst(1, SHOUT) })
        I.AuraModel(1, SHOUT, 12, 42, 2, 12, Obs.CastSuccess, false) -- our cast refreshes it: applied moves to 12
        local s2 = ser(1, SHOUT)
        assert.are_not.equal(s1, s2)
        assert.are.equal(i1, inst(1, SHOUT)) -- the instance ID does not move on a refresh (the client's shape)
        I.AuraModel(1, SHOUT, 12, 42, 1, 12.5, Obs.CastSuccess, false) -- a dose: applied kept (removeStack's write)
        assert.are.equal(s2, ser(1, SHOUT))
        read(1, SHOUT, 13, 0)
        fold(13)
        assert.are.equal(0, ser(1, SHOUT))
        read(1, SHOUT, 14, 30, 1)
        fold(14)
        assert.is_true(ser(1, SHOUT) > s2)
    end)

    it("comes from one counter: two records opened in one fold differ", function()
        read(1, SHOUT, 10, 30, 1)
        read(1, REND, 10, 30, 1)
        fold(10)
        assert.is_true(ser(1, SHOUT) > 0 and ser(1, REND) > 0)
        assert.are_not.equal(ser(1, SHOUT), ser(1, REND))
    end)

    it("names the application, not its time: a close and a re-open at the old applied time is a new one", function()
        I.AuraModel(1, SHOUT, 10, 40, 1, 10, Obs.CastSuccess, false)
        local s1 = ser(1, SHOUT)
        I.AuraModel(1, SHOUT, 0, 0, 0, 10, Obs.CastSuccess, false) -- closed
        I.AuraModel(1, SHOUT, 10, 40, 1, 10, Obs.CastSuccess, false) -- opened again, applied 10 again
        assert.are.equal(10, I.auras.applied[1][SHOUT])
        assert.are_not.equal(s1, ser(1, SHOUT))
    end)

    it("goes to memory with the target's mob and comes back on a tab back (A, B, A)", function()
        tab("Creature-1", 10)
        I.AuraModel(2, REND, 10, 25, 1, 10, Obs.CastSuccess, true)
        local sA = ser(2, REND)
        tab("Creature-2", 11)
        assert.are.equal(0, ser(2, REND)) -- nothing on mob B
        I.AuraModel(2, REND, 11, 26, 1, 11, Obs.CastSuccess, true)
        local sB = ser(2, REND)
        assert.are_not.equal(sA, sB)
        tab("Creature-1", 12)
        assert.are.equal(sA, ser(2, REND))
        tab("Creature-2", 13)
        assert.are.equal(sB, ser(2, REND))
    end)

    it("a pinned write to a remembered mob's slot (I.AuraMem) is a new application there; a gone mob's is 0", function()
        tab("Creature-1", 10)
        I.AuraModel(2, REND, 10, 25, 1, 10, Obs.CastSuccess, true)
        local sA, slotA = ser(2, REND), I.curSlot
        tab("Creature-2", 11)
        I.AuraMem(slotA, REND, 11.5, 26.5, 2) -- our cast SENT at A lands after the tab (L1734)
        tab("Creature-1", 12)
        assert.is_true(ser(2, REND) > sA)
        assert.are.equal(2, I.auras.stacks[2][REND])
        tab("Creature-2", 13)
        S.Direct(Obs.TargetGone, 13.5, slotA)
        fold(13.5)
        tab("Creature-1", 14) -- A's slot was forgotten: a fresh mob
        assert.are.equal(0, ser(2, REND))
    end)
end)

-- Part A D-A5 / Q1 (belief-systematic research): a rule-1 close (a reduced DOWN on a record our evidence opened) is
-- staged by the drain's polls before its fold; our recast's success, logged before the drain, folds first. Pinned on
-- base: what the close does to the recast. (The verdict's close names its application, Families/Auras.lua; rule 1's
-- does not.)
describe("epochs: a rule-1 close staged in the drain our recast folds (part A Q1)", function()
    local VS, I, S, Obs, ctl, api, ti
    local REND = 2

    before_each(function()
        api, ctl = fake.new()
        local ns = load.module()
        VS, I = ns.VirtualState, ns.VirtualStateInternal
        S, Obs = I.Sources, VS.Obs
        ctl.viewer.sets[2] = { 502 }
        ctl.viewer.infos[502] = { spellID = fs.SPENDER_C }
        ti = ctl.ViewerItem("BuffIconCooldownViewer", 1, 502)
        local def = fs.def(fs.new(9))
        for _, ab in ipairs(def.abilities) do -- the plain record's `now` (Engine/Schema/Tracked.lua flattens it)
            ab.now = ab.funcs and ab.funcs.now
        end
        ctl.now = 1
        def.providers = { presence = "router", viewer = true }
        I.Build(def, 1)
        VS.Start(api)
        ctl.now = 10
        ctl.Fire("PLAYER_TARGET_CHANGED") -- mob A (Creature-1) in its memory slot
        I.Fold(10, false)
        ctl.Fire("PLAYER_REGEN_DISABLED")
        ctl.auras.player.HELPFUL[1] = fake.SECRET -- both walks secret: only the reduced facts speak
        ctl.auras.target.HARMFUL[1] = fake.SECRET
        ctl.Fire("UNIT_AURA", "player")
        ctl.Fire("UNIT_AURA", "target")
        I.ObsLog.Clear(I.log)
    end)

    local function drain(t) -- VS.Drain's order (Sources.lua): staged, polls, fold, settle
        ctl.now = t
        ctl.Tick(t)
        S.Flush()
        S.RunPolls(t)
        I.Fold(t)
        I.Settle(t)
    end
    local function est(t)
        local r = VS.Aura("target", fs.SPENDER_C, t)
        return r and r.est
    end

    it("today: it closes the recast that folded first; the recast's light re-opens it as the CDM's", function()
        I.AuraModel(2, REND, 10, 25, 1, 10, Obs.CastSuccess, true) -- our first cast, as Families/Now.lua writes it
        I.AuraOurs(2, REND)
        ctl.ViewerAura(ti, "target")
        drain(10.2)
        drain(10.5) -- lit REFRESH_LAG past our write: a NONE now closes by rule 1
        assert.are.equal(25, est(10.5))
        ctl.now = 11.9
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C) -- our recast, logged before the drain
        ctl.ViewerClear(ti) -- the old application's item goes dark in the same frame
        drain(12)
        assert.is_nil(est(12)) -- Q1: yes, the rule-1 close took the recast down
        ctl.ViewerAura(ti, "target") -- the recast's own light
        drain(12.1)
        assert.are.equal(2, I.auraOurs[I.AURA_UNIT + REND]) -- re-opened by the CDM (BY_CDM), no longer our cast's
        assert.is_truthy(est(12.1))
    end)
end)
