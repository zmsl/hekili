-- tests/Forever/swing_clock_spec.lua: the core's swing clock (nextMH, nextOH) and the belief's
-- against what the live client sends (saved ForeverProbe captures, 2026-11-10 and 12-05): PLAYER_SWING at every swing, a
-- queued strike's too (228 of 228, in its success's frame); its combat row 0.47 s later, or none; Barkskin restarts it.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")
local dw = require("Forever.helpers.druid_loop_world").Guardian

local fake = require("Game.State.helpers.fake_api")

local HEROIC_STRIKE, BARKSKIN, SLAM, IMPROVED_SLAM = 25286, 22812, 11605, 12862

local function fight(world)
    local H = headless.new({ character = world.character(), pack = world.PACK })
    assert.are.same({}, H.loadErrors)
    H.ctl.inCombat = true
    H.Fire("PLAYER_REGEN_DISABLED")
    assert(headless.cycle(H, H.ctl.now + 1))
    return H, H.Hekili.State, H.ns.VirtualState
end

local function near(want, got, what)
    assert.is_true(math.abs(want - got) < 0.002, ("%s: %.3f, not %.3f"):format(what, got, want))
end

describe("the swing clock", function()
    it("moves at the swing, not at its row 0.47 s later (d)", function()
        local H, st = fight(ww)
        local s = H.ctl.now
        H.Fire("PLAYER_SWING", 3.6, 0)
        assert(headless.cycle(H, s + 0.2))
        near(s + 3.6, st.nextMH, "the next swing, before the row")
    end)

    it("moves at a queued strike's swing, which has no white row (a)", function()
        local H, st, VS = fight(ww)
        local w = H.ctl.now
        H.Fire("PLAYER_SWING", 3.6, 0)
        assert(headless.cycle(H, w + 0.47))
        H.Fire("UNIT_COMBAT", "target", "WOUND", "", 100, 1)
        assert(headless.cycle(H, w + 0.6))
        near(w + 3.6, st.nextMH, "the control: a white swing with its row")
        assert(headless.cycle(H, w + 3.6))
        local s = H.ctl.now
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", HEROIC_STRIKE)
        H.Fire("PLAYER_SWING", 3.6, 0)
        assert(headless.cycle(H, s + 1.5))
        near(s, VS.LastSwing(1), "the belief heard it")
        near(s + 3.6, st.nextMH, "the next swing after the strike")
    end)

    it("starts anew at a cast that restarts it (b)", function()
        local H, st, VS = fight(dw)
        local s = H.ctl.now
        H.Fire("PLAYER_SWING", 2.5, 0)
        assert(headless.cycle(H, s + 0.75))
        local c = H.ctl.now
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", BARKSKIN)
        assert(headless.cycle(H, c + 0.2))
        near(c + 2.5, VS.Swing(1, H.ctl.now).est, "the belief's next swing")
        near(c + 2.5, st.nextMH, "the core's next swing")
    end)

    it("keeps an unreadable payload, a ranged shot and an empty speed out of the clock", function()
        local H, st = fight(ww)
        local s = H.ctl.now
        H.Fire("PLAYER_SWING", 3.6, 0)
        assert(headless.cycle(H, s + 0.5))
        for _, p in ipairs({ {}, { fake.SECRET, 0 }, { 3.6, fake.SECRET }, { 2.8, 2 }, { 0, 0 } }) do
            H.Fire("PLAYER_SWING", p[1], p[2])
            near(s, st.swings.mh_actual, "the main hand")
            assert.are.equal(0, st.swings.oh_actual)
        end
        assert.are.same({}, H.errors)
    end)

    it("moves both hands at two swings of one frame", function()
        local H, st = fight(ww)
        local s = H.ctl.now
        H.ctl.speed = { 3.6, 1.8 }
        H.Fire("PLAYER_SWING", 3.6, 0)
        H.Fire("PLAYER_SWING", 1.8, 1)
        assert(headless.cycle(H, s + 0.2))
        near(s + 3.6, st.nextMH, "main")
        near(s + 1.8, st.nextOH, "off")
    end)

    it("counts the swing that began the fight, and none from before it", function()
        local H = headless.new({ character = ww.character(), pack = ww.PACK })
        local st = H.Hekili.State
        local s = H.ctl.now
        H.Fire("PLAYER_SWING", 3.6, 0)
        assert(headless.cycle(H, s + 0.1))
        H.ctl.inCombat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        assert(headless.cycle(H, s + 0.3))
        near(s + 3.6, st.nextMH, "the opener's next swing")
        H.ctl.inCombat = false
        H.Fire("PLAYER_REGEN_ENABLED")
        assert.are.equal(0, st.swings.mh_actual)
        H.Fire("PLAYER_SWING", 3.6, 0) -- a last one, heard after the end
        assert(headless.cycle(H, H.ctl.now + 10))
        H.ctl.inCombat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        assert(headless.cycle(H, H.ctl.now + 0.2))
        assert.are.equal(0, st.nextMH)
        near(st.combat, st.swings.mainhand, "the combat start is the anchor")
    end)

    it("takes a parry's pull at once, after a swing with no row and after a restart", function()
        local H, st, VS = fight(dw)
        local s = H.ctl.now
        H.Fire("PLAYER_SWING", 2.5, 0)
        assert(headless.cycle(H, s + 0.2))
        H.Fire("UNIT_COMBAT", "player", "PARRY", "", 0, 1)
        assert(headless.cycle(H, s + 0.4))
        local x = VS.SwingPull(1)
        assert.is_true(x > 0)
        near(s + 2.5 - x, st.nextMH, "pulled")
        local c = H.ctl.now
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", BARKSKIN)
        assert(headless.cycle(H, c + 0.2))
        near(c + 2.5, st.nextMH, "the pull went with the old swing")
        H.Fire("UNIT_COMBAT", "player", "PARRY", "", 0, 1)
        assert(headless.cycle(H, c + 0.4))
        x = VS.SwingPull(1)
        assert.is_true(x > 0)
        near(c + 2.5 - x, st.nextMH, "pulled from the restart")
        near(VS.Swing(1, H.ctl.now).est, st.nextMH, "the belief agrees")
        near(s, VS.LastSwing(1), "a restart is no swing")
    end)

    -- Slam: DB2 Attributes[6] 0x2000000, only a cast that ran restarts; Improved Slam's own spells never do
    local function slam(rank, ran)
        local world = setmetatable({
            character = function()
                local c = ww.character()
                local t = {}
                for id, r in pairs(c.talents) do
                    t[id] = r
                end
                t[IMPROVED_SLAM] = rank > 0 and rank or nil
                c.talents = t
                return c
            end,
        }, { __index = ww })
        local H, st, VS = fight(world)
        local s = H.ctl.now
        H.ctl.speed = { 3.6, 1.8 }
        H.Fire("PLAYER_SWING", 3.6, 0)
        H.Fire("PLAYER_SWING", 1.8, 1)
        assert(headless.cycle(H, s + 0.2))
        if ran then
            H.ctl.casting = { H.ctl.now * 1000, (H.ctl.now + 1.5) * 1000 }
            H.Fire("UNIT_SPELLCAST_START", "player", "Cast-4", SLAM)
            assert(headless.cycle(H, s + 1.7))
            H.ctl.casting = nil
        end
        local c = H.ctl.now
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-4", SLAM)
        assert(headless.cycle(H, c + 0.05))
        near(st.nextMH, VS.Swing(1, H.ctl.now).est, "main: both clocks")
        near(st.nextOH, VS.Swing(2, H.ctl.now).est, "off: both clocks")
        return s, c, st, H
    end

    it("starts anew at a Slam that ran: the main hand whole, the off hand half", function()
        local _, c, st, H = slam(0, true)
        near(c + 3.6, st.nextMH, "main")
        near(c + 0.9, st.nextOH, "off")
        assert.are.same({}, H.errors)
    end)

    it("stays at a Slam that took no time, and at an improved one", function()
        for _, case in ipairs({ { 0, false }, { 1, true }, { 2, true } }) do
            local s, _, st = slam(case[1], case[2])
            near(s + 3.6, st.nextMH, "main, rank " .. case[1])
        end
    end)

    it("starts anew in the walk at the cast that restarts it, on the forecast's copy only", function()
        local H, st = fight(dw)
        local s = H.ctl.now
        H.Fire("PLAYER_SWING", 2.5, 0)
        assert(headless.cycle(H, s + 1))
        st.reset("Primary", true)
        near(s + 2.5, st.nextMH, "the reset")
        st.advance(0.5)
        local q = st.query_time
        st.runHandler("barkskin")
        near(q + 2.5, st.nextMH, "the next swing")
        near(q, st.swings.mainhand, "the forecast's anchor")
        near(s, st.swings.mh_actual, "the events' clock")
        for i = 1, st.rage.fcount do
            local f = st.rage.forecast[i]
            if f.e == "mainhand" then
                assert.is_true(f.t >= q + 2.5 - 0.002, "a swing before the whole one: " .. f.t - q)
            end
        end
        st.runHandler("faerie_fire_feral")
        near(q + 2.5, st.nextMH, "another cast keeps it")
        st.reset("Primary", true)
        near(s + 2.5, st.nextMH, "the next reset")
    end)
end)
