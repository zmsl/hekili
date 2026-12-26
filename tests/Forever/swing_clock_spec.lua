-- tests/Forever/swing_clock_spec.lua: RED until SWING-135 step 2 (never merged red). The core's main-hand clock (nextMH)
-- against what the live client sends (saved ForeverProbe captures, 2026-11-10 and 12-05): PLAYER_SWING at every swing, a
-- queued strike's too (228 of 228, in its success's frame); its combat row 0.47 s later, or none; Barkskin restarts it.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")
local dw = require("Forever.helpers.druid_loop_world").Guardian

local HEROIC_STRIKE, BARKSKIN = 25286, 22812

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

describe("the main-hand swing clock #red #swing135", function()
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
end)
