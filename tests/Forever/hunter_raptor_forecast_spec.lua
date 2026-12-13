-- tests/Forever/hunter_raptor_forecast_spec.lua (HUN-F, L2234; owner-approved 2026-12-13): Raptor Strike on the next
-- main-hand swing in the sim's mana forecast, as the loop world (behaviours.lua: priced at the swing, a white swing
-- when short, the cooldown from the swing) and wowsims raptor_strike.go do: a landed strike pays at its swing and its
-- 6 s cooldown starts there; a strike short at its swing falls off (no cost, no cooldown); the estimate decides, a
-- band straddling the cost holds both outcomes. Unprobed on Forever (the client's own swing behaviour): see the ledger.
local headless = require("Game.harness.headless")
local hw = require("Forever.helpers.hunter_world")

describe("Raptor Strike paid at its swing in the mana forecast (HUN-F)", function()
    local H, st
    local SPEED, NEXT = 2.6, 1.0 -- the main hand's speed; its next swing, seconds from now

    before_each(function()
        H = headless.new({ character = hw.Survival.character(), pack = "Survival (wowsims.com)" })
        assert.are.same({}, H.loadErrors)
        assert(headless.cycle(H, H.ctl.now + 0.2))
        st = H.Hekili.State
        st.reset("Primary", true)
    end)

    -- In combat, `mana` believed (floor `lo`, top `hi`; default exactly), the main hand's next swing `next` s from now,
    -- no strike queued, Raptor Strike's cooldown ready.
    local function fight(mana, lo, hi, next)
        st.combat = st.now - 10
        st.swings.mh_actual, st.swings.mh_speed, st.mainhand_speed = st.now + (next or NEXT) - SPEED, SPEED, SPEED
        st.swings.mh_pseudo, st.swings.mh_pending = nil, 0
        st.nextMH = st.now + (next or NEXT) -- the reset's: the queue aura's end (mainhand_remains)
        st.swings.oh_actual, st.swings.oh_speed, st.offhand_speed, st.swings.oh_pending = 0, 0, 0, 0
        st.removeBuff("raptor_strike")
        st.setCooldown("raptor_strike", 0)
        st.mana.actual, st.mana.actual_lo, st.mana.actual_hi = mana, lo or mana, hi or mana
        st.forecastResources("mana")
    end

    -- The forecast's three streams `dt` s from now (the last slice at or before it).
    local function at(dt)
        local v, l, h
        for i = 1, st.mana.fcount do
            local f = st.mana.forecast[i]
            if f.t <= st.now + dt + 1e-9 then
                v, l, h = f.v, f.l, f.h
            end
        end
        return v, l, h
    end

    -- The engine's press of an instant, as Core.lua's: its cooldown, its spend, then its handler.
    local function press(key)
        local a = H.Hekili.Class.abilities[key]
        if a.cooldown and a.cooldown > 0 then
            st.setCooldown(key, a.cooldown)
        end
        H.ns.spendResources(key)
        st:RunHandler(key)
    end

    -- Raptor Strike's wait from the swing it lands at (its `readyTime`, beside the cooldown table: that stays ready while
    -- the strike is queued, as the client's GetSpellCooldown and wowsims's cooldown.raptor_strike.ready)
    local function landing()
        return H.Hekili.Class.abilities.raptor_strike.readyTime
    end

    local function near(want, got, what)
        assert.is_true(math.abs(want - got) < 1e-6, ("%s: %.3f, want %.3f"):format(what, got, want))
    end

    -- the forecast's regen from now to the swing `next` s on (default NEXT): a slice comes only at an event, so read
    -- it off a queued strike that falls off there (no mana: a white swing)
    local function gainToSwing(next)
        fight(0, nil, nil, next)
        st.applyBuff("raptor_strike", next or NEXT)
        st.forecastResources("mana")
        return (at((next or NEXT) + 0.1))
    end

    it("pays an engine-pressed strike at the next swing and starts its cooldown there", function()
        local cost, gain = st.action.raptor_strike.cost, gainToSwing()
        assert.is_true(cost > 0)
        fight(300)
        press("raptor_strike")
        near(300, (at(NEXT - 0.1)), "before the swing: not paid at the press")
        local v, l, h = at(NEXT + 0.1)
        local after = 300 + gain
        near(after - cost, v, "the estimate at the swing")
        near(after - cost, l, "the floor at the swing")
        near(after - cost, h, "the top at the swing")
        near(NEXT + 6, landing(), "the 6 s cooldown from the swing")
        assert.is_true(
            st.cooldown.raptor_strike.ready,
            "the cooldown table ready while queued (the press's taken back)"
        )
        near(NEXT + 6, st:TimeToReady("raptor_strike"), "its wait")
    end)

    -- as hunter_spec's R13 case: in melee, a swing every 2.6 s, the strike queued 0.8 s before the next
    it("pays a strike the player queued before the reset at its swing, its cooldown from the swing", function()
        local c = hw.Survival.character()
        c.speed = { 2.6 }
        H = headless.new({ character = c, pack = "Survival (wowsims.com)" })
        st = H.Hekili.State
        local a = H.Hekili.Class.abilities.raptor_strike
        H.ctl.level.target, H.ctl.distance.target = 60, 3
        H.Fire("PLAYER_TARGET_CHANGED")
        local t = H.ctl.now + 1
        H.ctl.now = t
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        H.Fire("PLAYER_SWING", 2.6, 0)
        assert.is_true(headless.cycle(H, t + 0.1))
        H.ctl.now = t + 1.8
        H.ctl.current[a.id] = true -- the client answers every known rank together
        for _, id in ipairs(type(a.copy) == "table" and a.copy or { a.copy }) do
            H.ctl.current[id] = true
        end
        assert.is_true(headless.cycle(H, t + 1.8))
        st.reset("Primary", true)
        near(0.8, st.buff.raptor_strike.remains, "queued until the swing")
        local cost = st.action.raptor_strike.cost
        assert.is_true(st.mana.current >= cost + 20, ("%.1f mana at the reset"):format(st.mana.current))
        local before, after = at(0.7), at(0.9)
        assert.is_true(
            before - after > cost - 10 and before - after <= cost,
            ("%.1f -> %.1f: the swing pays"):format(before, after)
        )
        near(0.8 + 6, landing(), "the 6 s cooldown from the swing")
        assert.is_true(st.cooldown.raptor_strike.ready, "the cooldown table ready while queued (GetSpellCooldown 0)")
        assert.are.same({}, H.errors)
    end)

    it("pays a strike pressed 2 ms before a swing at that swing (its queue ends there)", function()
        local cost, gain = st.action.raptor_strike.cost, gainToSwing(0.002)
        fight(300, nil, nil, 0.002)
        press("raptor_strike")
        near(300, (at(0.001)), "before the swing")
        near(300 + gain - cost, (at(0.1)), "the swing 2 ms on pays it")
        near(0.002 + 6, landing(), "the cooldown from that swing")
    end)

    it("keeps a landed strike's cooldown once its swing has passed", function()
        fight(300)
        press("raptor_strike")
        st.advance(NEXT + 0.1)
        assert.is_true(st.buff.raptor_strike.down, "the swing took it")
        st.setCooldown("global_cooldown", 0)
        press("arcane_shot")
        near(6 - 0.1, landing(), "still from the swing")
    end)

    -- HUN-G: with the swing overdue (mainhand_remains 0: out of melee) the queue aura lasts a whole swing, so it can
    -- outlive the swing that took the strike; a spend after that swing must not re-decide the landing
    it("keeps a landed strike's cooldown while its queue aura outlives the swing that took it", function()
        fight(300)
        st.nextMH = 0 -- no swing row this fight: mainhand_remains 0, the aura a whole swing
        press("raptor_strike")
        near(SPEED, st.buff.raptor_strike.remains, "a whole-swing queue aura")
        near(NEXT + 6, landing(), "landed at the swing")
        st.advance(NEXT + 0.1)
        assert.is_true(st.buff.raptor_strike.up, "the aura outlives the swing")
        st.setCooldown("global_cooldown", 0)
        press("arcane_shot")
        near(6 - 0.1, landing(), "still from the swing")
    end)

    -- HUN-G: before the fight's first swing row (nextMH 0) a press the engine forecasts later than now reads the queue
    -- aura's end off the swing clock the forecast's swings run on, so the strike lands at the swing that takes it
    it("lands a strike pressed ahead of now before the fight's first swing row", function()
        local q = st.now + 0.3
        local zero = q + SPEED - q % SPEED -- the swing a clock phased from 0 would name
        local next = zero - st.now + 0.5
        if next - 0.3 >= SPEED then
            next = next - SPEED
        end
        fight(300, nil, nil, next)
        st.nextMH = 0 -- no swing row this fight yet
        assert.is_true(st.target.within5, "in melee")
        st.advance(0.3)
        press("raptor_strike")
        near(next - 0.3, st.buff.raptor_strike.remains, "queued until the swing that takes it")
        near(next + 6 - 0.3, landing(), "landed at its swing")
    end)

    -- a regen entry's `swing` marks a swing-paid pool (no near-cost hold, State.lua TimeToReady): mana is not one
    it("leaves mana a regenerating pool, not a swing-paid one", function()
        assert.is_false(st.mana.swingGen)
    end)

    it("drops a strike short at its swing: no cost, no cooldown", function()
        local cost = st.action.raptor_strike.cost
        local m = cost - gainToSwing() - 5
        assert.is_true(m >= 0, "the test's numbers")
        fight(m)
        press("raptor_strike")
        near(m, (at(NEXT - 0.1)), "before the swing")
        near(cost - 5, (at(NEXT + 0.1)), "the strike falls off: a white swing")
        near(0, landing(), "no cooldown")
        near(0, st.cooldown.raptor_strike.remains, "the press's cooldown taken back")
    end)

    it("takes back the cooldown when a later press leaves the strike short at its swing", function()
        local cost, shot = st.action.raptor_strike.cost, st.action.arcane_shot.cost
        local m = cost + shot - gainToSwing() - 5 -- covers the strike until the shot
        fight(m)
        press("arcane_shot")
        st.applyBuff("raptor_strike", NEXT) -- the shot, then a strike that falls off
        st.forecastResources("mana")
        local white = at(NEXT + 0.1)
        assert.is_true(white < cost, ("%.1f after the shot: short"):format(white))
        fight(m)
        st.setCooldown("global_cooldown", 0)
        press("raptor_strike")
        near(NEXT + 6, landing(), "landed so far: from the swing")
        press("arcane_shot")
        near(white, (at(NEXT + 0.1)), "the strike falls off: a white swing")
        near(0, landing(), "no cooldown from the swing")
        near(0, st.cooldown.raptor_strike.remains, "nor the press's")
    end)

    it("holds both outcomes when the band straddles the cost; the estimate decides the cooldown", function()
        local cost = st.action.raptor_strike.cost
        local gain = gainToSwing()
        local m = cost - gain - 5 -- the estimate 5 short at the swing, the band to 15 over
        assert.is_true(m >= 0, "the test's numbers")
        fight(m, 0, m + 20)
        press("raptor_strike")
        local v, l, h = at(NEXT + 0.1)
        near(cost - 5, v, "the estimate: short, a white swing")
        near(0, l, "the floor: the strike paid at exactly its cost")
        near(cost, h, "the top: a white swing just under the cost (landed: 15)")
        near(0, landing(), "white by the estimate: no cooldown")

        fight(m + 10, 0, m + 20) -- the estimate covers it
        press("raptor_strike")
        near(5, (at(NEXT + 0.1)), "the estimate pays it")
        near(NEXT + 6, landing(), "landed by the estimate: from the swing")
    end)
end)
