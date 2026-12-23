-- tests/Forever/swing_pending_spec.lua (central fix 15, GAP AK): the rage forecast of a swing the game paid but the
-- belief's floor does not hold yet (VS.SwingPending): its gain one poll after the usability answers can show it
-- (2 x ORACLE_MIN after the swing), the swings after it on their own times; none once it is no longer pending.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

describe("the rage forecast of a pending swing (GAP AK)", function()
    local H, st

    before_each(function()
        H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        assert(headless.cycle(H, H.ctl.now + 0.2))
        st = H.Hekili.State
        st.reset("Primary", true)
    end)

    -- The main-hand swing entries of the rage forecast after a swing at p, the model's last swing, 0.05 s ago.
    local function swings(pending)
        local p, speed = st.now - 0.05, 2.6
        st.swings.mh_actual, st.swings.mh_speed, st.mainhand_speed = p, speed, speed
        st.swings.mh_pending = pending and p or 0 -- the reset's read of it (UnitAttackSpeed's third, border batch 2)
        st.rage.actual = 0
        st:ForecastSwingbasedResources()
        local out = {}
        for i = 1, st.rage.fcount do
            local f = st.rage.forecast[i]
            if f.e == "mainhand" then
                out[#out + 1] = f.t - p
            end
        end
        return out
    end

    it("forecasts the pending swing 0.2 s after it, the next one on its own time", function()
        local t = swings(true)
        assert.is_true(math.abs(t[1] - 2 * H.ns.VirtualStateInternal.Log.ORACLE_MIN) < 1e-6, tostring(t[1]))
        assert.is_true(math.abs(t[2] - 2.6) < 1e-3, tostring(t[2]))
        -- review I2: the entry records the pending swing time it accepted, so a pack reads it, not the core's test
        assert.are.equal(st.swings.mh_pending, st.rage.regenModel.mainhand.pending)
        local ready = st.rage.time_to_10 -- a 10-rage line: ready with the pending swing's rage, 0.15 s from now
        assert.is_true(math.abs(ready - 0.15) < 0.01, tostring(ready))
    end)

    it("forecasts nothing at the swing once it is not pending (an answer heard, its credit, a spend)", function()
        local t = swings(false)
        assert.is_true(math.abs(t[1] - 2.6) < 1e-3, tostring(t[1]))
        assert.are.equal(0, st.rage.regenModel.mainhand.pending)
    end)

    -- L872 (2): in the opener the model's anchor is the combat start (no swing landed yet: the pseudo swing), and the
    -- fight's first swing lands after it; that pending swing is newer than the anchor, so its gain is forecast and the
    -- swings after it run off it, not off the combat start, however soon after the pull it lands (review I1: a gap
    -- under half a swing too).
    for _, gap in ipairs({ 1.21, 0.5 }) do
        it(
            "forecasts a pending swing " .. gap .. " s newer than the model's anchor, the next one a swing after it",
            function()
                local speed, p = 2.1, st.now - 0.09
                st.swings.mh_actual, st.swings.mh_pseudo = 0, p - gap -- the combat start, gap s before the swing
                st.swings.mh_speed, st.mainhand_speed, st.swings.mh_pending = speed, speed, p
                st.rage.actual = 0
                st:ForecastSwingbasedResources()
                local t = {}
                for i = 1, st.rage.fcount do
                    local f = st.rage.forecast[i]
                    if f.e == "mainhand" then
                        t[#t + 1] = f.t - p
                    end
                end
                assert.is_true(math.abs(t[1] - 2 * H.ns.VirtualStateInternal.Log.ORACLE_MIN) < 1e-6, tostring(t[1]))
                assert.is_true(math.abs(t[2] - speed) < 1e-3, tostring(t[2]))
            end
        )
    end

    -- review R1: mid-fight, a pending swing newer than the last swing row (an early swing before its row lands, the
    -- model's anchor `gap` s before it): the swings after it run off it, a swing apart, whatever the gap.
    for _, gap in ipairs({ 0.6, 1.5, 2.1, 3.0 }) do
        it(
            "mid-fight, forecasts a pending swing " .. gap .. " s after the last swing row, the next a swing after it",
            function()
                local speed, p = 2.1, st.now - 0.09
                st.swings.mh_pseudo, st.swings.mh_actual = nil, p - gap
                st.swings.mh_speed, st.mainhand_speed, st.swings.mh_pending = speed, speed, p
                st.rage.actual = 0
                st:ForecastSwingbasedResources()
                local t = {}
                for i = 1, st.rage.fcount do
                    local f = st.rage.forecast[i]
                    if f.e == "mainhand" then
                        t[#t + 1] = f.t - p
                    end
                end
                assert.is_true(math.abs(t[1] - 2 * H.ns.VirtualStateInternal.Log.ORACLE_MIN) < 1e-6, tostring(t[1]))
                assert.is_true(math.abs(t[2] - speed) < 1e-3, tostring(t[2]))
            end
        )
    end

    -- review R1: the pending swing is the last swing row's own, pulled back 0.6 s by parry haste: the next one keeps the pull.
    it("mid-fight, a pending swing that is the last swing row's own keeps the anchor's parry pull", function()
        local speed, p = 2.1, st.now - 0.09
        st.swings.mh_actual, st.swings.mh_pseudo = p, p - 0.6
        st.swings.mh_speed, st.mainhand_speed, st.swings.mh_pending = speed, speed, p
        st.rage.actual = 0
        st:ForecastSwingbasedResources()
        local t = {}
        for i = 1, st.rage.fcount do
            local f = st.rage.forecast[i]
            if f.e == "mainhand" then
                t[#t + 1] = f.t - p
            end
        end
        assert.is_true(math.abs(t[2] - (speed - 0.6)) < 1e-3, tostring(t[2]))
    end)

    -- L872 (3): Reckless Swings' charges (wowsims talents_fury.go:360-391) pay 5 rage at each landed white swing of
    -- either hand; the belief pays them by its reaction at the swing's row, so the pending swing still holds its charge
    -- and is the first to pay it in the forecast, then the swings after it until the charges are gone.
    -- The forecast rage at `p + dt` for each dt (the last slice at or before it), from 0 at a swing at p.
    local function rageAt(hand, charges, dts)
        local p, speed = st.now - 0.05, 2.6
        local main = hand == "main"
        st.swings.mh_actual, st.swings.mh_speed, st.mainhand_speed =
            main and p or 0, main and speed or 0, main and speed or 0
        st.swings.oh_actual, st.swings.oh_speed, st.offhand_speed =
            main and 0 or p, main and 0 or speed, main and 0 or speed
        st.swings.mh_pending, st.swings.oh_pending = main and p or 0, main and 0 or p
        if charges > 0 then
            st.applyBuff("reckless_swings", 8, charges)
        else
            st.removeBuff("reckless_swings")
        end
        st.rage.actual = 0
        st:ForecastSwingbasedResources()
        local out = {}
        for k, dt in ipairs(dts) do
            out[k] = 0
            for i = 1, st.rage.fcount do
                local f = st.rage.forecast[i]
                if f.t <= p + dt + 1e-9 then
                    out[k] = f.v
                end
            end
        end
        return out
    end

    for _, hand in ipairs({ "main", "off" }) do
        it(
            "forecasts Reckless Swings' 5 rage on the pending " .. hand .. "-hand swing, then per charge (L872 (3))",
            function()
                local dts = { 0.25, 2.65, 5.25 } -- the pending swing, the next, the one after
                local base = rageAt(hand, 0, dts)
                assert.is_true(base[1] > 0, "the pending swing's own rage") -- the swing entries themselves
                local two = rageAt(hand, 2, dts)
                for k, extra in ipairs({ 5, 10, 10 }) do -- two charges: the pending swing's and the next one's
                    assert.is_true(
                        math.abs(two[k] - base[k] - extra) < 1e-6,
                        ("%s dt %.2f: %.3f vs %.3f + %d"):format(hand, dts[k], two[k], base[k], extra)
                    )
                end
            end
        )
    end

    -- L872 (2) with (3): a pending swing newer than the anchor (the opener's combat-start pseudo swing, the first swing
    -- landing over half a swing later) is forecast too, so it still holds the first charge: with one charge, the
    -- pending main-hand swing (0.09 s ago) pays the 5, not the off hand's next swing 0.05 s from now.
    it("gives a pending swing newer than the anchor the first Reckless charge (L872 (2) + (3))", function()
        local speed, p = 2.1, st.now - 0.09
        st.swings.mh_actual, st.swings.mh_pseudo = 0, st.now - 1.3
        st.swings.mh_speed, st.mainhand_speed, st.swings.mh_pending = speed, speed, p
        st.swings.oh_actual, st.swings.oh_speed, st.offhand_speed, st.swings.oh_pending = st.now - 2.05, speed, speed, 0
        st.applyBuff("reckless_swings", 8, 1)
        local model = st.rage.regenModel
        local orc = 2 * H.ns.VirtualStateInternal.Log.ORACLE_MIN
        assert.are.equal(5, model.reckless_mainhand.value(p + orc), "the pending main-hand swing")
        assert.are.equal(0, model.reckless_offhand.value(st.now + 0.05), "the off hand's next swing")
        assert.are.equal(0, model.reckless_mainhand.value(p + speed), "the main hand's next swing")
    end)

    -- flicker-085 review I1 (5922dc27d): a pending swing that is the last swing row's own (mh_actual, within 1 ms) is
    -- the anchor's swing: a parry-haste pull moved the anchor (mh_pseudo), and the swings after it keep the pulled phase.
    it("keeps a parry-pulled anchor's phase after the anchor's own pending swing (flicker-085 I1)", function()
        local speed = 2.6
        local actual = st.now - 0.05
        local pseudo = actual - 0.4 -- a parry-haste pull of 0.4 s
        st.swings.mh_actual, st.swings.mh_pseudo, st.swings.mh_pending = actual, pseudo, actual
        st.swings.mh_speed, st.mainhand_speed = speed, speed
        st.swings.oh_actual, st.swings.oh_speed, st.offhand_speed, st.swings.oh_pending = 0, 0, 0, 0
        st.applyBuff("reckless_swings", 8, 2)
        local model = st.rage.regenModel
        local orc = 2 * H.ns.VirtualStateInternal.Log.ORACLE_MIN
        assert.are.equal(5, model.reckless_mainhand.value(actual + orc), "the pending swing: the first charge")
        assert.are.equal(5, model.reckless_mainhand.value(pseudo + speed), "the pulled grid's next swing: the second")
        assert.are.equal(0, model.reckless_mainhand.value(pseudo + 2 * speed), "the one after: no charge left")
    end)
end)

-- review R3: in the opener (no main-hand swing row yet) the off hand's combat-start pseudo swing anchors it only until
-- its own first swing row lands; after that the off hand runs off the row, so a pending off-hand swing whose row has
-- landed resumes a swing after it, not off the pseudo grid.
describe("the off hand's opener anchor once its first swing row lands (review R3)", function()
    local H, st, VS, pending0, pull0

    before_each(function()
        H = headless.new({ character = ww.Fury.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        assert(headless.cycle(H, H.ctl.now + 0.2))
        st, VS = H.Hekili.State, H.ns.VirtualState
        pending0, pull0 = VS.SwingPending, VS.SwingPull
        VS.SwingPull = function()
            return 0, 0
        end
    end)

    after_each(function()
        VS.SwingPending, VS.SwingPull = pending0, pull0
    end)

    it("forecasts the swing after a landed first off-hand swing a swing after it, not off the pseudo grid", function()
        local s = H.ctl.now - 0.05 -- the off hand's first swing, its row landed, the game's pending swing
        VS.SwingPending = function(hand)
            return hand == 2 and s or 0
        end
        -- the pull 1.6 s ago: the pseudo off-hand swing at combat + speed / 2 sits 0.65 s before now, off s's grid
        st.combat, st.swings.mh_actual, st.swings.oh_actual = H.ctl.now - 1.6, 0, s
        st.reset("Primary", true)
        local speed, t = st.offhand_speed, {}
        assert.is_true(speed > 1, tostring(speed))
        for i = 1, st.rage.fcount do
            local f = st.rage.forecast[i]
            if f.e == "offhand" then
                t[#t + 1] = f.t
            end
        end
        assert.is_true(#t >= 2, tostring(#t))
        assert.is_true(math.abs(t[1] - (s + 2 * H.ns.VirtualStateInternal.Log.ORACLE_MIN)) < 1e-6, tostring(t[1] - s))
        assert.is_true(math.abs(t[2] - (s + speed)) < 1e-3, ("%.3f vs %.3f"):format(t[2] - s, speed))
    end)

    -- L1456 (i), fix round 1: a swing entry's `width` (a proc the belief cannot see) keeps the forecast's floor stream
    -- off it as the belief's own floor is: each forecast swing, the pending one included, adds value - width to the
    -- floor and the value to the estimate; its top value + width, but the pending one's top nothing (L2379: the belief's
    -- top, the facade's slot 3, already holds the most it may have paid since its PLAYER_SWING).
    it("steps a forecast swing's floor by value - width and its top by value + width", function()
        local model = st.rage.regenModel.mainhand
        model.width = 0.5
        local p, speed = st.now - 0.05, 2.6
        st.swings.mh_actual, st.swings.mh_speed, st.mainhand_speed = p, speed, speed
        st.swings.mh_pending = p
        -- a top that holds the pending swing's gain (L2318 clips it at the believed ceiling)
        st.rage.actual, st.rage.actual_lo, st.rage.actual_hi = 0, 0, 20
        st:ForecastSwingbasedResources()
        model.width = nil
        local seen = 0
        for i = 2, st.rage.fcount do
            local f, prev = st.rage.forecast[i], st.rage.forecast[i - 1]
            if f.e == "mainhand" and f.h < 100 then -- the top 20 over the estimate: unclamped while it is
                local value = f.v - prev.v
                assert.is_true(value > 1, tostring(value))
                assert.is_true(math.abs(f.l - prev.l - (value - 0.5)) < 1e-9, ("lo step %.3f"):format(f.l - prev.l))
                local top = seen == 0 and 0 or value + 0.5 -- the pending swing first: in the belief's top already
                assert.is_true(math.abs(f.h - prev.h - top) < 1e-9, ("hi step %.3f"):format(f.h - prev.h))
                seen = seen + 1
            end
        end
        assert.is_true(seen >= 2, tostring(seen)) -- the pending swing and the one after it
    end)

    -- review M2: a negative gain (a decay) with a width keeps falling: the floor takes gain - width, the top gain + width
    it("steps a decay with a width by gain - width on its floor, never stopping it", function()
        local model = st.rage.regenModel.mainhand
        local value = model.value
        model.width, model.value = 0.5, -3
        local p, speed = st.now - 0.05, 2.6
        st.swings.mh_actual, st.swings.mh_speed, st.mainhand_speed = p, speed, speed
        st.swings.mh_pending = p
        st.rage.actual, st.rage.actual_lo, st.rage.actual_hi = 50, 50, 50
        st:ForecastSwingbasedResources()
        model.width, model.value = nil, value
        local seen = 0
        for i = 2, st.rage.fcount do
            local f, prev = st.rage.forecast[i], st.rage.forecast[i - 1]
            if f.e == "mainhand" and f.l > 0 then
                assert.is_true(math.abs(f.l - prev.l + 3.5) < 1e-9, ("lo step %.3f"):format(f.l - prev.l))
                assert.is_true(math.abs(f.h - prev.h + 2.5) < 1e-9, ("hi step %.3f"):format(f.h - prev.h))
                assert.is_true(f.l <= f.v, ("lo %.3f over est %.3f"):format(f.l, f.v))
                seen = seen + 1
            end
        end
        assert.is_true(seen >= 2, tostring(seen))
    end)
end)

-- L2318 (RAGE-FORECAST A; rage-world-ruling.md, rw-snap-report.md): a pending swing's forecast gain is clipped at the
-- believed ceiling (the facade's slot 3, the engine's actual_hi). With every bound under a line's cost, the forecast
-- must not show that line ready inside the reaction window on our own pending swing (shown ready, refused, withdrawn).
describe("a pending swing's forecast gain under the believed ceiling (L2318)", function()
    local loop = require("Game.harness.loop")
    local fury = require("Forever.helpers.fury_gate")
    local protection = require("Forever.helpers.protection_gate")

    local function boot(content)
        local H = headless.new({ character = content.character(), pack = content.PACK })
        assert.are.same({}, H.loadErrors)
        assert(headless.cycle(H, H.ctl.now + 0.2))
        local st = H.Hekili.State
        st.reset("Primary", true)
        return H, st
    end

    -- In combat, rage believed `est` / `lo` / `hi`; each hand's last swing `mh` / `oh` s before now (nil: no off hand),
    -- pending where `pm` / `po`, its anchor (the swing row before it) one swing earlier.
    local function fight(st, est, lo, hi, mh, pm, oh, po)
        local s, speed = st.swings, 2.4
        st.combat = st.now - 10
        s.mh_pseudo, s.oh_pseudo = nil, nil
        s.mh_speed, st.mainhand_speed, s.mh_actual = speed, speed, st.now - mh - speed
        s.mh_pending = pm and st.now - mh or 0
        if oh then
            s.oh_speed, st.offhand_speed, s.oh_actual = speed, speed, st.now - oh - speed
            s.oh_pending = po and st.now - oh or 0
        else
            s.oh_speed, st.offhand_speed, s.oh_actual, s.oh_pending = 0, 0, 0, 0
        end
        st.rage.actual, st.rage.actual_lo, st.rage.actual_hi = est, lo, hi
        st:ForecastSwingbasedResources()
    end

    -- Protection, rage-world-120 seed 1 t=80.00 (RWSNAP): lo 0.14, est 1.60, hi 6.99 (a short answer's pin), Rend 7,
    -- our main-hand swing pending 0.25 s before the poll (its forecast at max(now, p + 0.2) = now, lo 0 -> 8.30).
    it("Protection: Rend (7) is not ready at wait 0 on a pending main-hand swing with every bound under 7", function()
        local _, st = boot(protection.content())
        assert.are.equal(7, st.action.rend.cost)
        fight(st, 1.60, 0.14, 6.99, 0.25, true)
        local wait = st:TimeToResource(st.rage, 7, true)
        assert.is_true(wait > loop.REACT, ("the floor's wait for 7: %.3f"):format(wait))
        assert.is_true(st:TimeToReady("rend") > loop.REACT, ("Rend's wait %.3f"):format(st:TimeToReady("rend")))
        assert.is_true(st.rage.current < 7, ("the estimate %.3f"):format(st.rage.current))
        assert.is_true(st.rage.lo < 7, ("the floor %.3f"):format(st.rage.lo))
    end)

    -- its twin: a ceiling that holds the swing's gain keeps GAP AK's forecast (ready at the pending swing)
    it("Protection: Rend (7) is ready on the same pending swing when the ceiling holds its gain", function()
        local _, st = boot(protection.content())
        fight(st, 1.60, 0.14, 30, 0.25, true)
        local wait = st:TimeToResource(st.rage, 7, true)
        assert.is_true(wait <= loop.REACT, ("the floor's wait for 7: %.3f"):format(wait))
    end)

    -- Fury L60 seed 5 (fury-111 r3, rage-belief-l2318-seed5.log, the 1057.0 poll): the off hand's swing pending 0.36 s,
    -- lo 25.06, est 25.07, hi 29.99 (Bloodthirst's short answer), Bloodthirst 30, the main hand's next swing 1.4 s off.
    -- With one Reckless Swings charge (assumed: the log does not record the buff; without one the off hand's floor step,
    -- 3.89 here, leaves the floor at 28.95), the pending swing's forecast puts the floor at 33.95 and Bloodthirst at wait 0.
    it("Fury: Bloodthirst (30) is not ready on a pending off-hand swing with every bound under 30 (seed 5)", function()
        local _, st = boot(fury.content(60))
        assert.are.equal(30, st.action.bloodthirst.cost)
        st.applyBuff("reckless_swings", 8, 1)
        fight(st, 25.07, 25.06, 29.99, 1.0, false, 0.36, true)
        local wait = st:TimeToResource(st.rage, 30, true)
        assert.is_true(wait > loop.REACT, ("the floor's wait for 30: %.3f"):format(wait))
        local bt = st:TimeToReady("bloodthirst")
        assert.is_true(bt > loop.REACT, ("Bloodthirst's wait %.3f"):format(bt))
        assert.is_true(st.rage.current < 30, ("the estimate %.3f"):format(st.rage.current))
    end)

    -- seed 5's first poll (1056.8): the off-hand swing 0.16 s old, an answer could show it (ORACLE_MIN after it), its
    -- forecast 0.04 s from now, inside the reaction window: clipped as at 0.36 s
    it("Fury: Bloodthirst (30) is not ready on an off-hand swing pending 0.16 s under a 29.99 ceiling", function()
        local _, st = boot(fury.content(60))
        st.applyBuff("reckless_swings", 8, 1)
        fight(st, 25.07, 25.06, 29.99, 1.0, false, 0.16, true)
        local wait = st:TimeToResource(st.rage, 30, true)
        assert.is_true(wait > loop.REACT, ("the floor's wait for 30: %.3f"):format(wait))
    end)

    -- a swing pending under ORACLE_MIN: no answer can show it yet, so the ceiling may be a pin from before it (its truth
    -- over that top): GAP AK keeps its forecast at p + 2 x ORACLE_MIN, outside the reaction window
    it("Protection: a main-hand swing pending 0.05 s keeps its forecast under a pin from before it", function()
        local H, st = boot(protection.content())
        fight(st, 1.60, 0.14, 6.99, 0.05, true)
        local want = 2 * H.ns.VirtualStateInternal.Log.ORACLE_MIN - 0.05
        local wait = st:TimeToResource(st.rage, 7, true)
        assert.is_true(math.abs(wait - want) < 1e-6, ("the floor's wait for 7: %.3f, want %.3f"):format(wait, want))
        assert.is_true(wait > loop.REACT, ("the floor's wait for 7: %.3f"):format(wait))
    end)

    -- the walk's re-forecast (a spend at a later time re-runs it): "could an answer show it" is read at the reset, the
    -- time the ceiling was read, not at the walk's time (Guardian replay decision 7, Maul 0.58 -> 4.20 s; Protection
    -- decision 193). Here a swing 0.02 s old at the reset, its forecast at +0.18, re-forecast 0.1 s on (before it)
    it(
        "Protection: a swing pending 0.02 s at the reset keeps its forecast when the walk re-forecasts 0.1 s on",
        function()
            local H, st = boot(protection.content())
            fight(st, 1.60, 0.14, 6.99, 0.02, true)
            st.advance(0.1)
            st:ForecastSwingbasedResources()
            local want = 2 * H.ns.VirtualStateInternal.Log.ORACLE_MIN - 0.02 - 0.1
            local wait = st:TimeToResource(st.rage, 7, true)
            assert.is_true(math.abs(wait - want) < 1e-6, ("the floor's wait for 7: %.3f, want %.3f"):format(wait, want))
        end
    )

    -- its twin: a swing an answer could show at the reset (0.15 s old) stays clipped at the walk's re-forecast
    it("Protection: a swing pending 0.15 s at the reset stays clipped when the walk re-forecasts 0.02 s on", function()
        local _, st = boot(protection.content())
        fight(st, 1.60, 0.14, 6.99, 0.15, true)
        st.advance(0.02)
        st:ForecastSwingbasedResources()
        local wait = st:TimeToResource(st.rage, 7, true)
        assert.is_true(wait > loop.REACT, ("the floor's wait for 7: %.3f"):format(wait))
    end)

    -- L2384 (open: its fix waits for L2363 + L2374; set-b-121-ruling.md): the walk's re-forecast after advancing past a
    -- pending swing's forecast event adds that swing's gain again (base c3b311771: est 1.60 -> 10.50 after the advance ->
    -- 19.40 after the re-forecast). Kept pending: the behaviour it states is the fix's, not today's.
    pending("Protection: the walk's re-forecast past a pending swing's event adds its gain once (L2384)", function()
        local _, st = boot(protection.content())
        fight(st, 1.60, 0.14, 30, 0.05, true)
        st.advance(0.3) -- past the pending swing's event at +0.15: the advance books it into actual
        local once, lo = st.rage.actual, st.rage.actual_lo
        st:ForecastSwingbasedResources() -- a spend later in the walk re-runs the forecast
        assert.is_true(math.abs(st.rage.current - once) < 1e-6, ("est %.2f, once %.2f"):format(st.rage.current, once))
        assert.is_true(math.abs(st.rage.lo - lo) < 1e-6, ("lo %.2f, once %.2f"):format(st.rage.lo, lo))
    end)

    -- RF-LAND: the forecast's streams keep l <= v <= h at every slice, whatever the walk re-forecasts.
    local function ordered(st, what)
        local bad
        for i = 1, st.rage.fcount do
            local f = st.rage.forecast[i]
            if not (f.l <= f.v and f.v <= f.h) then
                bad = bad
                    or ("%s: slice %d (%s at +%.3f): l %.2f v %.2f h %.2f"):format(
                        what,
                        i,
                        f.e,
                        f.t - st.now,
                        f.l,
                        f.v,
                        f.h
                    )
            end
        end
        assert.is_nil(bad)
    end

    -- a spend `dt` s on in the walk: the advance books the swings it passed, the press re-forecasts from there
    local function spendAt(st, dt, cost)
        st.advance(dt)
        st.spend(cost, "rage")
        st:ForecastSwingbasedResources()
    end

    -- stream_spec's fight, 1038.40: the main hand's swing 0.022 s old (not `shown`), the off hand's 0.264 s, the top
    -- holding both; two 15-rage presses later the walk's next add of the main hand's gain (L2384) passed the spent top
    it("Fury: a young swing the walk adds again after two spends keeps the estimate under the top (L2384)", function()
        local _, st = boot(fury.content(60))
        fight(st, 3, 3, 33.7823, 0.0221, true, 0.2635, true)
        ordered(st, "the reset")
        spendAt(st, 0.18, 15)
        ordered(st, "the first spend")
        spendAt(st, 1.5, 15)
        ordered(st, "the second spend")
    end)

    -- Protection seed 1370.20: a swing 0.016 s old under a short answer's pin, its gain not in the top
    it("Protection: a young swing under a pin from before it keeps the estimate under the top", function()
        local _, st = boot(protection.content())
        fight(st, 6.99, 6, 6.99, 0.0161, true)
        ordered(st, "the reset")
        -- the top takes the whole step, value + width, not just the estimate's
        local m, f = st.rage.regenModel.mainhand, st.rage.forecast[2]
        assert.are.equal("mainhand", f.e)
        local value, width = m.value(st.now), m.width(st.now)
        assert.is_true(width > 0, "the case needs a width")
        assert.is_true(math.abs(f.h - (6.99 + value + width)) < 1e-9, ("h %.3f"):format(f.h))
    end)

    -- Fury L60, 1143.40: both swings `shown`, the walk past them; the queued strike of the main hand's next swing takes
    -- its cost from the top after the cap (`actual_hi`) was read, so the cap no longer bounds the off hand's next add
    it("Fury: a shown swing the walk adds again after a strike keeps the estimate under the top (L2384)", function()
        local _, st = boot(fury.content(60))
        fight(st, 33.9127, 33, 65.4008, 0.4127, true, 0.2562, true)
        st:RunHandler("heroic_strike")
        spendAt(st, 0.3, 30)
        ordered(st, "the first spend")
        spendAt(st, 1.7, 10)
        ordered(st, "the second spend")
    end)

    -- both hands pending under the same ceiling: the second swing's gain is clipped at the ceiling too, not at the
    -- ceiling stream the first one raised
    it("Fury: Bloodthirst (30) is not ready with both hands' swings pending under a 29.99 ceiling", function()
        local _, st = boot(fury.content(60))
        fight(st, 25.07, 25.06, 29.99, 0.25, true, 0.16, true)
        local wait = st:TimeToResource(st.rage, 30, true)
        assert.is_true(wait > loop.REACT, ("the floor's wait for 30: %.3f"):format(wait))
        assert.is_true(st.rage.current < 30, ("the estimate %.3f"):format(st.rage.current))
    end)

    it("Fury: Bloodthirst (30) is ready on the pending off-hand swing when the ceiling holds its gain", function()
        local _, st = boot(fury.content(60))
        st.applyBuff("reckless_swings", 8, 1)
        fight(st, 25.07, 25.06, 60, 1.0, false, 0.36, true)
        local wait = st:TimeToResource(st.rage, 30, true)
        assert.is_true(wait <= loop.REACT, ("the floor's wait for 30: %.3f"):format(wait))
    end)
end)

-- TIMING-130F (L2512 part 2): the pool at the forecast's start holds every beat up to it (the packs' last(), and
-- state.advance's streams), so an entry's beat due at the start itself is past: its next is an interval on. The division
-- in a pack's last() can round under the whole number and gave that beat again: rage of a swing nobody struck, at now.
describe("a regen entry's beat at the forecast's own start", function()
    local IV, GAIN = 2, 10
    local H, st, entry

    before_each(function()
        H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        assert(headless.cycle(H, H.ctl.now + 0.2))
        st = H.Hekili.State
        st.reset("Primary", true)
        st.swings.mh_actual, st.swings.mh_speed, st.mainhand_speed = st.now - 1, 2.6, 2.6
        st.swings.mh_pending, st.swings.oh_pending = 0, 0
        entry = { resource = "rage", interval = IV, value = GAIN }
        st.rage.actual, st.rage.actual_lo, st.rage.actual_hi = 0, 0, 0
        assert.are.equal(0.001, st.rage.regen) -- the core's "none"
    end)

    after_each(function()
        assert.are.same({}, H.errors)
    end)

    -- the floor's wait for one gain, at the walk's `offset`, with the entry's next beat `off` s from the forecast's start
    local function wait(off, offset)
        st.offset = offset or 0
        local start = st.now + math.max(0, st.offset)
        local beat = start + off
        entry.last = function()
            return beat - IV
        end
        assert.are.equal(beat, entry.last() + IV) -- the case is the instant it names
        rawset(st.rage, "regenModel", { probe = entry })
        st.forecastResources("rage")
        st.offset = math.max(0, st.offset)
        return st:TimeToResource(st.rage, GAIN, true), start
    end

    -- one unit in the last place of the clock's double (st.now is about 1,000)
    local function ulp()
        local _, e = math.frexp(st.now)
        return 2 ^ (e - 53)
    end

    for _, swing in ipairs({ "mainhand", false }) do
        local name = swing and "a swing" or "an entry that is no swing"
        it(name .. ": due at the start it is past, as just before it; just after it, it is to come", function()
            entry.swing = swing or nil
            local u = ulp()
            assert.is_true(st.now + u > st.now and st.now - u < st.now)
            for _, off in ipairs({ 0, -u, -1e-9 }) do
                local w = wait(off)
                assert.is_true(math.abs(w - IV) < 1e-6, ("%g: %.9f"):format(off, w))
                assert.are.equal(0, st.rage.current)
            end
            for _, off in ipairs({ u, 1e-9 }) do
                local w = wait(off)
                assert.is_true(w > 0 and w < 1e-6, ("%g: %.9f"):format(off, w))
                assert.are.equal(0, st.rage.current)
            end
        end)

        it(name .. ": the same from a walk's own time, and under an overdue event's offset", function()
            entry.swing = swing or nil
            for _, offset in ipairs({ 1.5, -0.125 }) do
                local w = wait(0, offset)
                assert.is_true(math.abs(w - IV) < 1e-6, ("offset %g: %.9f"):format(offset, w))
            end
        end)
    end

    it("the walk books a beat once: the advance to it, then a re-forecast from there", function()
        entry.swing = "mainhand"
        local first = st.now + 0.5
        local w = wait(0.5)
        assert.are.equal(0.5, w)
        st.advance(0.5)
        assert.are.equal(first, st.query_time)
        assert.are.equal(GAIN, st.rage.actual)
        st.spend(GAIN, "rage") -- its re-forecast reads the same beat again
        assert.are.equal(0, st.rage.current)
        assert.is_true(math.abs(st:TimeToResource(st.rage, GAIN, true) - IV) < 1e-6)
    end)

    it("a pending swing at now keeps its gain, a poll after the answers can show it", function()
        entry.swing = "mainhand"
        st.swings.mh_actual, st.swings.mh_pending = st.now, st.now
        local w = wait(IV) -- the anchor's swing is the pending one
        assert.are.equal(st.now, entry.pending)
        assert.is_true(math.abs(w - 2 * H.ns.VirtualStateInternal.Log.ORACLE_MIN) < 1e-6, tostring(w))
        st.swings.mh_pending = 0
        assert.is_true(math.abs(wait(0) - IV) < 1e-6)
    end)

    -- the Warrior's own clock: a swing time n swings ago whose division rounds under n
    it("the Warrior's main hand: a swing the division puts at now again is not rage", function()
        local main, speed = st.rage.regenModel.mainhand, nil
        for tenths = 15, 40 do
            speed = tenths / 10
            st.swings.mh_speed, st.mainhand_speed = speed, speed
            for n = 1, 60 do
                st.swings.mh_actual = st.now - n * speed
                if st.swings.mainhand == st.swings.mh_actual and main.last() + speed == st.now then
                    st.forecastResources("rage")
                    local i = 2
                    while st.rage.forecast[i].e ~= "mainhand" do
                        i = i + 1
                    end
                    local at = st.rage.forecast[i].t - st.now
                    assert.is_true(i <= st.rage.fcount and math.abs(at - speed) < 1e-6, tostring(at))
                    assert.are.equal(0, st.rage.current)
                    return
                end
            end
        end
        error("no swing time on the tie: the case tests nothing")
    end)

    it("allocates nothing", function()
        entry.swing = "mainhand"
        wait(0)
        assert.are.equal(
            0,
            require("Game.State.helpers.alloc").bytes(function()
                st.forecastResources("rage")
            end, 100)
        )
    end)
end)
