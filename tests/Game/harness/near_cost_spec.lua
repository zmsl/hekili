-- tests/Game/harness/near_cost_spec.lua (mana-regen plan, Task 4a): the sim marks an ability "near its cost" when
-- its resource alone holds it, the belief's estimate (the `current` stream) reaches the cost within
-- EARLY_EXIT (at the estimate the pick would end the list scan) and the floor reaches it within one more update
-- (the usability poll that settles it). Core keeps such a pick over a later entry that is merely ready sooner
-- (Engine/Sim/Core.lua); its wait stays the floor's, so it shows as a countdown and never ready early.
local headless = require("Game.harness.headless")

describe("the sim's near-cost mark (TimeToReady)", function()
    local H, S, r
    setup(function()
        H = headless.new()
        S = H.Hekili.State
        local class = H.Hekili.Class
        local spec = class.specs[0]
        spec:RegisterResource(H.env.Enum.PowerType.Mana)
        r = spec.resources.mana.state
        rawset(S, "mana", r)
        rawset(S, "gcd", { remains = 0 }) -- no character booted: no GCD ability to read
        rawset(S.cooldown, "global_cooldown", { remains = 0 }) -- nor its cooldown row (a booted class registers it)
        local defs = {
            surge = { id = -9201, spend = 370, spendType = "mana" },
            focus = { id = -9202, spend = 121, spendType = "mana" },
            veil = { id = -9203, spend = 370, spendType = "mana", nobuff = "veil_up" },
            snap = { id = -9204, spend = 370, spendType = "mana", toggle = "interrupts" }, -- off the GCD
            -- a computed cost whose 17-digit double is not its 14-digit print's (prints 103.4, reads back 103.40000000000001)
            pin = { id = -9205, spend = 103.39999999999999, spendType = "mana" },
        }
        for k, d in pairs(defs) do
            spec:RegisterAbility(k, d)
            class.abilities[k] = spec.abilities[k]
        end
    end)

    before_each(function()
        S.now, S.offset, S.delay = 100, 0, 0
        r.actual, r.max, r.regen, r.tick_rate, r.last_tick = 366, 10000, nil, 0, nil -- the estimate 366: 0.11 s from 370
        r.actual_lo, r.actual_hi = 360, 366 -- the floor 360, 0.26 s; continuous 38/s
        r.active_regen, r.inactive_regen, r.fsr_until = 38, 38, false
        S.forecastResources("mana")
    end)

    it(
        "marks an ability the resource alone holds whose estimate reaches the cost within EARLY_EXIT; the wait stays the floor's",
        function()
            local w = S:TimeToReady("surge")
            assert.is_true(S.nearCost)
            assert.is_true(w >= 0.26 and w <= 0.27, w) -- (370 - 360) / 38 from the floor, not 4 / 38 from the estimate
            S:TimeToReady("focus") -- affordable now: no resource wait, not near
            assert.is_false(S.nearCost)
        end
    )

    it(
        "does not mark it when the estimate's reach exceeds EARLY_EXIT, nor when the floor's exceeds it by over an update",
        function()
            r.actual = 360 -- the estimate is the floor: 0.26 s > EARLY_EXIT
            S.forecastResources("mana")
            S:TimeToReady("surge")
            assert.is_false(S.nearCost)
            r.actual, r.actual_lo = 368, 340 -- the estimate 368 (0.05 s), the floor 0.79 s away: past one update
            S.forecastResources("mana")
            S:TimeToReady("surge")
            assert.is_false(S.nearCost)
        end
    )

    -- CN8 C1 (dim never promote): a resource wait inside Output's READY (0.05 s) would show ready while the floor is
    -- still under the cost; the press then meets the client's no (the forecast's regen not yet landed)
    it("reads a floor wait inside READY (0.05 s) as 0.06: never ready while the floor is under the cost", function()
        r.actual, r.actual_lo = 369.5, 369 -- the floor 1 under: 0.026 s at 38/s
        S.forecastResources("mana")
        assert.are.equal(0.06, S:TimeToReady("surge"))
        r.actual, r.actual_lo = 369.5, 367 -- 3 under: 0.079 s, past READY, unchanged
        S.forecastResources("mana")
        assert.are.equal(0.08, S:TimeToReady("surge"))
    end)

    -- L2361 (a): a floor pinned exactly at the cost (a usable answer) is ready: the cost is compared as the same double,
    -- never through tostring and back (which made it 1.4e-14 over the floor, a 1e-6 s reach, then READY's 0.06)
    it("reads a floor pinned at the exact cost as ready, whatever the cost's printed digits", function()
        r.actual, r.actual_lo, r.actual_hi = 103.39999999999999, 103.39999999999999, 103.39999999999999
        r.tick_rate = 0.1 -- a ticked pool: a reach of 1.4e-14 mana is a tick's 1e-6 s pad, not 0
        S.forecastResources("mana")
        assert.are.equal(0, S:TimeToReady("pin"))
    end)

    it("does not mark it when a cooldown, or a check after the resource, holds it", function()
        rawset(S.cooldown, "surge", { remains = 2 })
        local w = S:TimeToReady("surge")
        assert.are.equal(2, w)
        assert.is_false(S.nearCost)
        rawset(S.cooldown, "surge", nil)
        rawset(S.buff, "veil_up", { remains = 12 }) -- the nobuff check, applied after the resource wait
        w = S:TimeToReady("veil")
        assert.are.equal(12, w)
        assert.is_false(S.nearCost)
        rawset(S.buff, "veil_up", nil)
    end)

    -- L628 option A (GCD only): the window opens at the end of the running GCD, so a crossing that falls under it is
    -- near; `nearPre` carries the GCD's remains to Core's hold
    it("measures the window from the end of the GCD when the resource's wait runs past it", function()
        local gcd = S.cooldown.global_cooldown
        gcd.remains = 0.4
        r.actual, r.actual_lo, r.actual_hi = 366, 342, 366 -- the estimate 0.11 s, the floor 0.74 s: under 0.4 + 0.4
        S.forecastResources("mana")
        local w = S:TimeToReady("surge")
        local near, pre = S.nearCost, S.nearPre
        r.actual, r.actual_hi = 345, 345 -- the estimate 0.66 s: past 0.4 + EARLY_EXIT
        S.forecastResources("mana")
        S:TimeToReady("surge")
        local estLate = S.nearCost
        r.actual, r.actual_lo, r.actual_hi = 366, 335, 366 -- the floor 0.92 s: past 0.4 + EARLY_EXIT + one update
        S.forecastResources("mana")
        S:TimeToReady("surge")
        local floorLate = S.nearCost
        gcd.remains = 0
        assert.is_true(w >= 0.73 and w <= 0.74, w) -- the floor's wait, as ever
        assert.is_true(near)
        assert.are.equal(0.4, pre)
        assert.is_false(estLate)
        assert.is_false(floorLate)
    end)

    -- only the GCD opens it: a cast in progress or the ability's own cooldown runs further out, where the forecast is
    -- less settled (the gate-wide window toggled the mark on cast-time specs: Elemental flicker and readyShort)
    it("keeps the window at now when the gate before the resource is the ability's cooldown, not the GCD", function()
        rawset(S.cooldown, "surge", { remains = 0.4 })
        r.actual, r.actual_lo, r.actual_hi = 366, 342, 366 -- as above: near, were the window opened at 0.4
        S.forecastResources("mana")
        local w = S:TimeToReady("surge")
        local near = S.nearCost
        rawset(S.cooldown, "surge", nil)
        assert.is_true(w >= 0.73 and w <= 0.74, w)
        assert.is_false(near)
    end)

    it("keeps the window at now for a pick off the GCD (an interrupt): the running GCD does not hold it", function()
        local gcd = S.cooldown.global_cooldown
        gcd.remains = 0.4
        r.actual, r.actual_lo, r.actual_hi = 366, 342, 366 -- as the GCD case: near there, at pre 0.4
        S.forecastResources("mana")
        local w = S:TimeToReady("snap")
        local near, pre = S.nearCost, S.nearPre
        S:TimeToReady("surge") -- the same state on the GCD: near, pre 0.4
        local gNear, gPre = S.nearCost, S.nearPre
        gcd.remains = 0
        assert.is_true(w >= 0.73 and w <= 0.74, w)
        assert.are.equal(0, pre)
        assert.is_false(near) -- the floor's 0.74 s is past now + EARLY_EXIT + one update
        assert.is_true(gNear)
        assert.are.equal(0.4, gPre)
    end)

    it("does not mark a swing-paid resource: it moves only at swings, so no regen is answered late", function()
        r.swingGen = true -- Spec.lua's flag for a resource a swing entry pays
        local w = S:TimeToReady("surge")
        r.swingGen = false
        assert.is_true(w >= 0.26 and w <= 0.27, w)
        assert.is_false(S.nearCost)
    end)

    -- Press decisions read the floor (`lo`), never the estimate: an estimate over the truth must not light an ability.
    it(
        "holds a press the estimate affords but the floor does not: hasRequiredResources, the wait, pct_lo, timeToLo",
        function()
            r.actual, r.actual_lo, r.actual_hi = 380, 360, 400
            S.forecastResources("mana")
            assert.is_false(H.ns.hasRequiredResources("surge"), "hasRequiredResources promoted on the estimate")
            local w = S:TimeToReady("surge")
            assert.is_true(w >= 0.26 and w <= 0.27, w)
            assert.is_true(r.pct_lo < r.pct)
            assert.are.equal(0, r.timeTo(370))
            assert.is_true(r.timeToLo(370) > 0.2, r.timeToLo(370))
        end
    )

    it("compiles a `.lo` or `.pct_lo` line's recheck to timeToLo", function()
        local Sc = H.Hekili.Scripts
        assert.is_truthy((Sc:BuildRecheck("mana.lo>=370") or ""):find("timeToLo", 1, true))
        assert.is_truthy((Sc:BuildRecheck("mana.pct_lo>=50") or ""):find("timeToLo", 1, true))
    end)

    -- X3 (translator rule 29): "at most N" reads the ceiling, `.hi` and `.pct_hi`, on the ceiling's own stream
    it("answers pct_hi and timeToHi on the ceiling's stream", function()
        r.actual, r.actual_lo, r.actual_hi = 380, 360, 400
        S.forecastResources("mana")
        assert.are.equal(4, r.pct_hi) -- 400 of 10000
        assert.is_true(r.pct_lo < r.pct and r.pct < r.pct_hi)
        assert.are.equal(0, r.timeToHi(390))
        local t = r.timeToHi(419) -- 19 over the ceiling at 38/s: 0.5 s
        assert.is_true(t > 0.49 and t < 0.56, t)
        assert.is_true(r.timeTo(419) > t and r.timeToLo(419) > r.timeTo(419)) -- each stream keeps its own reach
    end)

    -- X3 review M1: a pool can read max 0 (Facade's UnitPowerMax for a pool the belief has no slot for); the client
    -- raises on x/0 (stock Lua gives nan), so the percent reads answer 0 there
    it("answers 0 for pct, pct_lo and pct_hi of a pool whose max is 0", function()
        r.max, r.actual, r.actual_lo, r.actual_hi = 0, 0, 0, 0
        S.forecastResources("mana")
        assert.are.equal(0, r.pct)
        assert.are.equal(0, r.pct_lo)
        assert.are.equal(0, r.pct_hi)
    end)

    it(
        "compiles a `.hi` or `.pct_hi` line's recheck as the floor's: timeToHi turning true, at-most on the fallback",
        function()
            local Sc = H.Hekili.Scripts
            assert.is_truthy((Sc:BuildRecheck("mana.hi>=370") or ""):find("timeToHi", 1, true))
            assert.is_truthy((Sc:BuildRecheck("mana.pct_hi>=50") or ""):find("timeToHi", 1, true))
            assert.is_truthy((Sc:BuildRecheck("370<=mana.hi") or ""):find("timeToHi", 1, true))
            -- an at-most read turns true only on a spend (no clock): the same fallback as the floor's, so the ceiling
            -- changes the value read, not the recheck
            for _, x in ipairs({ "mana.%s<=370", "mana.%s<370", "mana.pct_%s<50", "370>=mana.%s" }) do
                local lo, hi = Sc:BuildRecheck(x:format("lo")), Sc:BuildRecheck(x:format("hi"))
                assert.are.equal(lo and (lo:gsub("lo", "hi")), hi, x)
            end
            -- a plain pool line's end (`ends`): the time the ceiling passes N, on its own stream
            assert.is_truthy(
                (Sc:BuildRecheck("mana.hi<=370", nil, true) or ""):find("0.01+mana.timeToHi(370)", 1, true)
            )
        end
    )
end)
