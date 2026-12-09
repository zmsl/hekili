-- tests/Forever/hs_forecast_spec.lua (HS-FORECAST, ledger L2199): an on-next-swing strike that pays at its swing
-- (`spendAtSwing`) is paid in the sim's forecast at the main hand's next swing, which then brings no white rage (the
-- swing entry's `strike`), whether the engine pressed it or the player queued it before the reset; a wait for another
-- ability's cost reads the forecast at the end of its other waits, after that swing.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

describe("a swing-paid strike in the rage forecast (HS-FORECAST)", function()
    local H, st
    local SPEED, NEXT = 2.6, 1.0 -- the main hand's speed; its next swing, seconds from now

    before_each(function()
        H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        assert(headless.cycle(H, H.ctl.now + 0.2))
        st = H.Hekili.State
        st.reset("Primary", true)
    end)

    -- In combat, `rage` believed (floor `lo`, top `hi`; default exactly), the main hand's next swing `next` s from now
    -- (default NEXT), no off hand.
    local function fight(rage, lo, hi, next)
        st.combat = st.now - 10
        st.swings.mh_actual, st.swings.mh_speed, st.mainhand_speed = st.now + (next or NEXT) - SPEED, SPEED, SPEED
        st.swings.mh_pseudo, st.swings.mh_pending = nil, 0
        st.swings.oh_actual, st.swings.oh_speed, st.offhand_speed, st.swings.oh_pending = 0, 0, 0, 0
        st.removeBuff("heroic_strike")
        st.removeBuff("cleave")
        st.removeBuff("reckless_swings")
        st.rage.actual, st.rage.actual_lo, st.rage.actual_hi = rage, lo or rage, hi or rage
        st:ForecastSwingbasedResources()
    end

    -- The forecast's three streams `dt` s from now (the last slice at or before it).
    local function at(dt)
        local v, l, h
        for i = 1, st.rage.fcount do
            local f = st.rage.forecast[i]
            if f.t <= st.now + dt + 1e-9 then
                v, l, h = f.v, f.l, f.h
            end
        end
        return v, l, h
    end

    -- The engine's press of `key`, as Core.lua's instants: its spend, then its handler.
    local function press(key)
        H.ns.spendResources(key)
        st:RunHandler(key)
    end

    local function near(want, got, what)
        assert.is_true(math.abs(want - got) < 1e-6, ("%s: %.3f, want %.3f"):format(what, got, want))
    end

    for _, key in ipairs({ "heroic_strike", "cleave" }) do
        it("pays an engine-pressed " .. key .. " at the next main-hand swing, which brings no rage", function()
            fight(40)
            local white = select(1, at(NEXT + 0.1)) - 40 -- the swing's own rage, unqueued
            assert.is_true(white > 5, "a white swing pays rage")
            local cost = st.action[key].cost
            assert.is_true(cost > 0)
            press(key)
            near(40, (at(NEXT - 0.1)), "before the swing: not paid at the press")
            local v, l, h = at(NEXT + 0.5) -- a 30-rage cooldown ready half a second after the swing
            near(40 - cost, v, "the estimate at the swing")
            near(40 - cost, l, "the floor at the swing")
            near(40 - cost, h, "the top at the swing")
            near(40 - cost + white, (at(NEXT + SPEED + 0.1)), "the swing after: white again")
        end)
    end

    it("pays a strike the player queued before the reset at its swing (IsCurrentSpell)", function()
        fight(40)
        local white = select(1, at(NEXT + 0.1)) - 40
        H.ctl.power[1] = 40 -- the client's rage, plain: the belief's at the next drain
        assert(headless.cycle(H, H.ctl.now + 0.1))
        for _, id in ipairs(ww.IDS.heroic_strike) do -- the client answers every known rank together
            H.ctl.current[id] = true
        end
        st.combat = st.now - 10
        st.swings.mh_actual = st.now + NEXT - SPEED
        st.reset("Primary", true)
        assert.is_true(st.buff.heroic_strike.up, "the reset reads the queue")
        local speed = st.mainhand_speed -- the reset's: the client's weapon
        local swing = st.swings.mh_actual + speed - st.now -- the reset's own clock
        local cost = st.action.heroic_strike.cost
        local base = (at(0))
        assert.is_true(base >= st.action.heroic_strike.cost, ("%.1f rage at the reset"):format(base))
        near(base, (at(swing - 0.1)), "before the swing")
        near(base - cost, (at(swing + 0.1)), "the swing pays the queued strike, no white rage")
        assert.is_true((at(swing + speed + 0.1)) > base - cost + 5, "the swing after: white")
    end)

    it("leaves the swing white when the pool no longer covers the strike's cost at the swing", function()
        fight(40)
        local white = select(1, at(NEXT + 0.1)) - 40
        press("heroic_strike")
        st.spend(35, "rage") -- a 35-rage press before the swing: 5 left, under the strike's cost
        near(5 + white, (at(NEXT + 0.1)), "the strike falls off: a white swing")
    end)

    it("times a 30-rage cooldown after the swing by the rage the strike leaves, not the cooldown's end", function()
        fight(40)
        local cost = st.action.heroic_strike.cost
        local white = select(1, at(NEXT + 0.1)) - 40
        local need = st.action.mortal_strike.cost -- the build's 30-rage cooldown (Fury's Bloodthirst alike)
        assert.is_true(40 - cost < need and 40 - cost + white >= need, "the test's numbers: short after the strike")
        press("heroic_strike")
        st.setCooldown("mortal_strike", NEXT + 0.5)
        st.setCooldown("global_cooldown", 0)
        assert.is_true(math.abs(st.cooldown.mortal_strike.remains - NEXT - 0.5) < 1e-6, "its cooldown")
        local wait = st:TimeToReady("mortal_strike")
        assert.is_true(wait > NEXT + SPEED - 0.05, ("ready at %.2f, before the next white swing"):format(wait))
    end)

    it("brings the next strike's rage no sooner: the line's rage after the swing is the paid pool", function()
        fight(52)
        local cost = st.action.heroic_strike.cost
        press("heroic_strike")
        local v = at(NEXT + 0.5)
        assert.is_true(v < 40, ("%.1f rage after the swing: a >=40 strike line would fire again"):format(v))
        near(52 - cost, v, "the estimate after the swing")
    end)

    -- a swing within the forecast's 5 ms of the press is not the strike's: the one after it is, paid once
    it("pays a strike pressed 2 ms before a swing at the swing after it, once", function()
        fight(40, nil, nil, 0.002)
        local c1, c2, c3 = at(0.1), at(SPEED + 0.1), at(2 * SPEED + 0.1) -- unqueued
        local white, cost = c1 - 40, st.action.heroic_strike.cost
        fight(40, nil, nil, 0.002)
        press("heroic_strike")
        near(c1, (at(0.1)), "the swing 2 ms after the press: white")
        near(c2 - white - cost, (at(SPEED + 0.1)), "the next swing pays the strike")
        near(c3 - white - cost, (at(2 * SPEED + 0.1)), "the one after: white")
    end)

    it("pays a strike read at a reset 2 ms before a swing at the swing after it, once", function()
        fight(40, nil, nil, 0.002)
        local c1, c2, c3 = at(0.1), at(SPEED + 0.1), at(2 * SPEED + 0.1) -- unqueued
        local white, cost = c1 - 40, st.action.heroic_strike.cost
        st.applyBuff("heroic_strike") -- the reset's read (reset_precast), a swing long from now
        st:ForecastSwingbasedResources()
        near(c1, (at(0.1)), "the swing 2 ms on: white")
        near(c2 - white - cost, (at(SPEED + 0.1)), "the next swing pays the strike")
        near(c3 - white - cost, (at(2 * SPEED + 0.1)), "the one after: white")
    end)

    it("holds both outcomes when the band straddles the strike's cost at the swing", function()
        fight(14)
        local white = select(1, at(NEXT + 0.1)) - 14
        local cost = st.action.heroic_strike.cost
        assert.is_true(10 < cost and cost <= 20 and 14 < cost, "the test's numbers")
        fight(14, 10, 20)
        press("heroic_strike")
        local v, l, h = at(NEXT + 0.1)
        near(14 + white, v, "the estimate: short of the cost, a white swing")
        near(0, l, "the floor: the strike paid at exactly its cost")
        near(math.max(20 - cost, cost + white), h, "the top: a white swing just under the cost")
    end)

    it("checks the cost before the swing's Reckless Swings rage (a same-time tie)", function()
        fight(14)
        local white = select(1, at(NEXT + 0.1)) - 14
        local cost = st.action.heroic_strike.cost
        assert.is_true(14 < cost and 14 + 5 >= cost, "the test's numbers: short only without the charge")
        fight(14)
        st.applyBuff("reckless_swings", 8, 1)
        st:ForecastSwingbasedResources()
        press("heroic_strike")
        near(14 + white + 5, (at(NEXT + 0.1)), "the strike falls off; the white swing pays the charge")
    end)
end)

-- The Guardian's Maul declares the same: paid at the main hand's next swing in Bear Form, that swing white no more.
describe("Maul in the rage forecast (HS-FORECAST)", function()
    local DW = require("Forever.helpers.druid_loop_world")

    it("pays an engine-pressed Maul at the next main-hand swing, which brings no rage", function()
        local c = DW.Guardian.character()
        c.form, c.power = DW.FORM.bear_form, { type = 1, token = "RAGE", max = 100, value = 40 }
        local H = headless.new({ character = c, pack = "Guardian (wowsims.com)" })
        assert.are.same({}, H.loadErrors)
        assert(headless.cycle(H, H.ctl.now + 0.2))
        local st = H.Hekili.State
        st.reset("Primary", true)
        assert.is_true(st.buff.bear_form.up, "in Bear Form")
        local speed = 2.5
        st.combat = st.now - 10
        st.swings.mh_actual, st.swings.mh_speed, st.mainhand_speed = st.now + 1 - speed, speed, speed
        st.swings.mh_pseudo, st.swings.mh_pending = nil, 0
        st.swings.oh_actual, st.swings.oh_speed, st.offhand_speed, st.swings.oh_pending = 0, 0, 0, 0
        st.removeBuff("maul")
        st.rage.actual, st.rage.actual_lo, st.rage.actual_hi = 40, 40, 40
        st:ForecastSwingbasedResources()
        local function at(dt)
            local v
            for i = 1, st.rage.fcount do
                local f = st.rage.forecast[i]
                if f.t <= st.now + dt + 1e-9 then
                    v = f.v
                end
            end
            return v
        end
        local white = at(1.1) - 40
        assert.is_true(white > 5, "a white swing pays rage")
        local cost = st.action.maul.cost
        H.ns.spendResources("maul")
        st:RunHandler("maul")
        assert.are.equal(40, at(0.9), "before the swing: not paid at the press")
        local paid = at(1.1)
        assert.is_true(math.abs(paid - (40 - cost)) < 1e-6, ("at the swing %.2f, want %d"):format(paid, 40 - cost))
    end)
end)
