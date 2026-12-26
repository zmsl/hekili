-- tests/Game/State/resources_spec.lua: the resources family (spec §6.1). Golden scenario 2 (TDF
-- tests/model/belief_spec.lua:197, 568): the cost ladder bounds a resource, and regen is measured between two pins
-- net of our own spends.
local load = require("Game.State.helpers.load")
local fake = require("Game.State.helpers.fake_api")
local fs = require("Game.State.helpers.fake_spec")
local alloc = require("Game.State.helpers.alloc")

local ENERGY = 3

local function within(want, got, tol)
    assert.is_true(math.abs(want - got) <= (tol or 1e-6), ("want %s, got %s"):format(want, got))
end

-- (L2243) a short answer's published top (VS.Power's hi) on a plain-rate slot r of belief I: the cost less EPS plus the
-- most regen the answer may lag (usable.shows + band.stamp), at most the top before it (`was`)
local function shortTop(I, r, c, was)
    local top = c - I.EPS + I.res.regH[r] * (I.GAIN_SHOWS + I.BAND_STAMP)
    return was and was < top and was or top
end

describe("resources", function()
    local ns, VS, I, S, Obs

    local function boot(def)
        local api = fake.new()
        ns = load.module()
        VS, I = ns.VirtualState, ns.VirtualStateInternal
        S, Obs = I.Sources, VS.Obs
        def.fsr = def.fsr or load.constant("FSR") -- a hand-built def carries the core's constants as the build does
        def.gcdSpell = def.gcdSpell or load.constant("GCD_SPELL")
        def.oracleMin = def.oracleMin or load.constant("ORACLE_MIN")
        I.Build(def, 1)
        I.api = api
    end

    local function obs(kind, t, a, b, c)
        S.Direct(kind, t, a, b, c)
        -- a swing's ticket, as Events/Rows.lua opens it at PLAYER_SWING and pays it at its credit (the pending swing's
        -- single owner: Events/Tickets.lua's T.SwingPending)
        local T = I.Tickets
        if kind == Obs.Swing and c == 4 then
            T.OpenSwing(t, a, "", I.Log.PAIR_WINDOW_MS[a] / 1000, 0, false)
        elseif kind == Obs.Swing and c == 1 and T.lastSwingT[a] == t then
            T.Close(T.lastSwing[a], t, "paid")
        end
    end

    describe("the pending swing's owner (unit-registry plan, Task 6b)", function()
        local saved, ctl

        before_each(function()
            local api
            api, ctl = fake.new()
            saved = {}
            for k, v in pairs({
                CreateFrame = api.CreateFrame,
                issecretvalue = api.issecretvalue,
                GetTime = api.GetTime,
            }) do
                saved[k] = rawget(_G, k) or false
                _G[k] = v
            end
            ns = load.module()
            VS, I = ns.VirtualState, ns.VirtualStateInternal
            I.Build(fs.def(fs.new(9)), 1)
            VS.Start(api)
        end)

        after_each(function()
            for k, v in pairs(saved) do
                _G[k] = v or nil
            end
        end)

        it("asks the swing ticket whether a swing is pending (no private copy)", function()
            local src = assert(io.open("src/Hekili/Game/State/Families/Resources.lua")):read("*a")
            assert.is_nil(src:find("pendT", 1, true))
            assert.is_nil(src:find("LAND_CAP", 1, true))
            ctl.now = 40
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            I.Sources.Flush()
            I.Fold(40.05)
            I.clock = 40.05
            assert.are.equal(40, VS.SwingPending(1))
        end)

        it("takes a replaced credit back: lo at once, hi down to est at most, est only when settled", function()
            local R = I.res
            local slot = R.slotOf[fs.RAGE]
            ctl.now = 150 -- after the fake client's start (100): the fold is in order
            I.Sources.Stage(VS.Obs.Swing, 150, 1, 1, 1) -- record 1: a landed main-hand swing
            I.Sources.Flush()
            I.Fold(150)
            local e1, lo1 = R.est0[slot], R.lo0[slot]
            assert.is_false(I.CreditFixed(1)) -- live: replaceable
            I.Sources.Stage(VS.Obs.Swing, 150.5, 1, 1, 6) -- record 1 replaced
            I.Sources.Flush()
            I.Fold(150.5)
            assert.is_true(R.lo0[slot] < lo1 - 1e-9)
            assert.are.equal(e1, R.est0[slot]) -- the hold: est waits for an answer or a spend
            assert.is_true(R.hi0[slot] >= R.est0[slot])
            I.SettleDebt(slot)
            assert.is_true(R.est0[slot] < e1 - 1e-9 and R.est0[slot] >= R.lo0[slot])
            I.SettleDebt(slot) -- settled once
            assert.is_true(R.est0[slot] >= R.lo0[slot])
        end)

        it("takes nothing back once a spend of ours from the slot measured the pool", function()
            local R = I.res
            local slot = R.slotOf[fs.RAGE]
            ctl.now = 160
            I.Sources.Stage(VS.Obs.Swing, 160, 1, 2, 1) -- record 2
            I.Sources.Flush()
            I.Fold(160)
            R.spends[slot] = R.spends[slot] + 1
            assert.is_true(I.CreditFixed(2)) -- the spend measured the pool: Rows makes its swing final
            local lo1 = R.lo0[slot]
            I.Sources.Stage(VS.Obs.Swing, 160.5, 1, 2, 6)
            I.Sources.Flush()
            I.Fold(160.5)
            assert.are.equal(lo1, R.lo0[slot])
        end)

        it("an assumed hit (EV) adds hitRate x the step to est and hi, never to lo", function()
            local R = I.res
            local slot = R.slotOf[fs.RAGE]
            local step = I.SwingValue(slot, 1, 170) * R.scale[slot]
            ctl.now = 170
            I.Sources.Stage(VS.Obs.Swing, 170, 1, 4, 4) -- a swing: the hit rate decays below 1
            local e0, lo0 = R.est0[slot], R.lo0[slot]
            I.Sources.Stage(VS.Obs.Swing, 170, 1, 3, 5)
            I.Sources.Flush()
            I.Fold(170)
            local rise = R.est0[slot] - e0
            assert.is_true(rise > 0 and rise < step - 1e-6) -- hitRate x the step: under a step
            assert.are.equal(lo0, R.lo0[slot])
        end)

        it("a confirmed assumption (EV) lifts lo by the landed step and est by the step's (1 - f) remainder", function()
            local R = I.res
            local slot = R.slotOf[fs.RAGE]
            local step = I.SwingValue(slot, 1, 180) * R.scale[slot]
            ctl.now = 180
            I.Sources.Stage(VS.Obs.Swing, 180, 1, 4, 4) -- a swing: the hit rate f decays below 1
            local e0 = R.est0[slot]
            I.Sources.Stage(VS.Obs.Swing, 180, 1, 4, 5)
            I.Sources.Flush()
            I.Fold(180)
            local e1, lo1 = R.est0[slot], R.lo0[slot]
            assert.is_true(e1 - e0 < step - 1e-6) -- the assumption: f x the step
            I.Sources.Stage(VS.Obs.Swing, 180, 1, 4, 7)
            I.Sources.Flush()
            I.Fold(180.8)
            assert.is_true(math.abs(R.est0[slot] - e0 - step) < 1e-6) -- f x the step + (1 - f) x the step
            assert.is_true(R.lo0[slot] > lo1)
        end)

        it("an answer between an assumption and its row judges nothing: the row's confirmation still lands", function()
            local R = I.res
            local slot = R.slotOf[fs.RAGE]
            ctl.now = 200
            R.est0[slot], R.lo0[slot], R.hi0[slot] = 5, 5, 5 -- the step crosses a spender's cost: that spender judges
            I.Sources.Stage(VS.Obs.Swing, 200, 1, 6, 5) -- a provider's HIT: record 6
            I.Sources.Flush()
            I.Fold(200)
            local a, cost = 0, math.huge -- the judge predict picks: the cheapest cost the step crosses
            for j = 1, I.ab.n do
                local c = I.ab.slot[j] == slot and I.CostOf(j) or 0
                if c > 5 and c <= R.est0[slot] and c < cost then
                    a, cost = j, c
                end
            end
            assert.is_true(a > 0)
            I.Sources.Stage(VS.Obs.Usable, 200.2, a, 0, 1) -- the assumption's spender answers short before the row
            I.Sources.Flush()
            I.Fold(200.3)
            local lo1 = R.lo0[slot]
            I.Sources.Stage(VS.Obs.Swing, 200, 1, 6, 7) -- its row
            I.Sources.Flush()
            I.Fold(200.5)
            assert.is_true(R.lo0[slot] > lo1)
        end)

        it(
            "holds est through an assume-then-refund pair (EV): the icon moves only at the next answer or spend",
            function()
                local R = I.res
                local slot = R.slotOf[fs.RAGE]
                ctl.now = 190
                local e0, lo0 = R.est0[slot], R.lo0[slot]
                I.Sources.Stage(VS.Obs.Swing, 190, 1, 5, 5)
                I.Sources.Stage(VS.Obs.Swing, 190.01, 1, 5, 6) -- a late avoid in the same poll
                I.Sources.Flush()
                I.Fold(190.02)
                local e1 = R.est0[slot]
                assert.is_true(e1 > e0 and R.hi0[slot] >= e1)
                assert.are.equal(lo0, R.lo0[slot]) -- lo never held the assumption
                I.SettleDebt(slot)
                assert.is_true(math.abs(R.est0[slot] - e0) < 1e-6)
            end
        )
    end)

    describe("a continuous resource (energy, 10/s declared)", function()
        local FINISHER, BUILDER = 1, 2

        before_each(function()
            boot({
                abilities = { { key = "finisher", spend = 25 }, { key = "builder", spend = 40 } },
                abilityIds = { { 1001 }, { 1002 } },
                abilitySlot = { 1, 1 },
                resources = { { key = "energy", type = ENERGY, token = "ENERGY", max = 100, rest = true, regen = 10 } },
                auras = {},
                auraIds = {},
                talents = {},
                units = { "player", "target" },
            })
        end)

        it("bounds a resource by the cost ladder: affordable finisher (25), unaffordable builder (40)", function()
            obs(Obs.Usable, 10, FINISHER, 1, 0)
            obs(Obs.Usable, 10, BUILDER, 0, 1)
            I.Fold(10, false)
            local e = VS.Power(ENERGY, 10)
            assert.are.equal(25, e.lo)
            within(shortTop(I, 1, 40), e.hi) -- (L2243) the regen the short answer may lag
            within(40 - I.EPS, e.est) -- the estimate (100 at rest) snaps into the interval
            within(0.5 * (1 - (shortTop(I, 1, 40) - 25) / 100), e.conf) -- a snap halves the confidence for a while
            assert.are.equal("pinned", e.basis)
            within(25 + 10 * 0.9 * 2, VS.Power(ENERGY, 12).lo, 1e-6) -- then it moves with regen
        end)

        it(
            "bounds a usable answer above the believed top (a refill it did not see): lo the cost, hi the pool",
            function()
                obs(Obs.Usable, 10, FINISHER, 0, 1) -- short of 25: [0, 25)
                I.Fold(10, false)
                obs(Obs.Usable, 10.5, BUILDER, 1, 0) -- usable at 40 half a second later: well above the believed top
                I.Fold(10.5, false)
                local e = VS.Power(ENERGY, 10.5)
                assert.are.same({ 40, 40, 100 }, { e.lo, e.est, e.hi }) -- a bound, not the pin [40, 40]
            end
        )

        it("keeps the floor our cast's declared gain lifted past the flips it explains (gap BD round 2)", function()
            obs(Obs.Usable, 10, FINISHER, 0, 1) -- short of 25
            obs(Obs.Usable, 10, BUILDER, 0, 1) -- short of 40
            I.Fold(10, false)
            I.Settle(10.5)
            I.ResourceShift(1, 50, 10.5, Obs.CastSuccess) -- our cast's declared gain: lo moves by it
            I.Fold(10.7, false)
            local before = VS.Power(ENERGY, 10.7).lo
            assert.is_true(before > 50)
            obs(Obs.Usable, 10.7, FINISHER, 1, 0) -- both flip at once: each proves only "at least its cost"
            obs(Obs.Usable, 10.7, BUILDER, 1, 0)
            I.Fold(10.7, false)
            within(before, VS.Power(ENERGY, 10.7).lo) -- not the last flip's cost (40), nor the first's (25)
        end)

        it("gives up an estimated gain once for every flip of one instant (gap BD fix round 1)", function()
            obs(Obs.Usable, 10, FINISHER, 0, 1)
            obs(Obs.Usable, 10, BUILDER, 0, 1)
            I.Fold(10, false)
            I.Settle(10.5)
            I.ResourceShift(1, 50, 10.5, Obs.CastSuccess) -- trusted
            I.ResourceShift(1, 5, 10.5, Obs.PlayerHit) -- estimated: lo may be 5 over the truth
            I.Fold(10.7, false)
            local before = VS.Power(ENERGY, 10.7).lo
            obs(Obs.Usable, 10.7, FINISHER, 1, 0)
            obs(Obs.Usable, 10.7, BUILDER, 1, 0)
            I.Fold(10.7, false)
            within(before - 5, VS.Power(ENERGY, 10.7).lo) -- not before - 10
        end)

        -- L2021: flips of one instant an estimated gain explains (a burst gain, a fresh fight's answers): the dearer
        -- one's yes is a fact, so a cheaper flip folded after it keeps that floor (was: the last flip's cost, 25)
        it("keeps the dearest same-instant flip's floor when a cheaper one folds after it (L2021)", function()
            obs(Obs.Usable, 10, FINISHER, 0, 1)
            obs(Obs.Usable, 10, BUILDER, 0, 1)
            I.Fold(10, false)
            I.Settle(10.5)
            I.ResourceShift(1, 60, 10.5, Obs.PlayerHit) -- estimated: it explains both crossings
            I.Fold(10.7, false)
            obs(Obs.Usable, 10.7, BUILDER, 1, 0) -- the dearer flip first
            obs(Obs.Usable, 10.7, FINISHER, 1, 0)
            I.Fold(10.7, false)
            local e = VS.Power(ENERGY, 10.7)
            assert.are.equal(40, e.lo)
        end)

        -- Fable 1.0.4 minor 3: our spend between the two flips of that instant takes its cost off the dearer yes's
        -- fact (at least 40 before it: at least 40 - spend after), so the cheaper flip's floor is never the pre-spend 40
        for _, case in ipairs({ { 30, 25 }, { 10, 30 } }) do
            local spend, lo = case[1], case[2]
            it(
                ("keeps only what the dearer yes proves after a same-instant spend of %d (L2021)"):format(spend),
                function()
                    obs(Obs.Usable, 10, FINISHER, 0, 1)
                    obs(Obs.Usable, 10, BUILDER, 0, 1)
                    I.Fold(10, false)
                    I.Settle(10.5)
                    I.ResourceShift(1, 60, 10.5, Obs.PlayerHit)
                    I.Fold(10.7, false)
                    obs(Obs.Usable, 10.7, BUILDER, 1, 0)
                    I.Fold(10.7, false)
                    I.ResourceShift(1, -spend, 10.7, Obs.CastSuccess) -- our cast, folded between the two flips
                    obs(Obs.Usable, 10.7, FINISHER, 1, 0)
                    I.Fold(10.7, false)
                    assert.are.equal(lo, VS.Power(ENERGY, 10.7).lo) -- the truth may be 25 (40 - 30 < 25) or 30 (40 - 10)
                end
            )
        end

        -- rage-110 review 1: the spend lowers only the floor's fact; the jump test still reads the dearer yes's pre-spend
        -- cost, so a cheaper flip no gain explains stays a rung, not the exact pin [25, 25 + width] under the truth
        it("keeps a cheaper unexplained flip a rung after a same-instant spend under a dearer yes (L2021)", function()
            boot({ -- the review's repro: a builder of 35, so a spend of 10 >= 35 - 25
                abilities = { { key = "finisher", spend = 25 }, { key = "builder", spend = 35 } },
                abilityIds = { { 1001 }, { 1002 } },
                abilitySlot = { 1, 1 },
                resources = { { key = "energy", type = ENERGY, token = "ENERGY", max = 100, rest = true, regen = 10 } },
                auras = {},
                auraIds = {},
                talents = {},
                units = { "player", "target" },
            })
            obs(Obs.Read, 9.5, 1, 0, I.ReadOf.Resource)
            I.Fold(9.5, false)
            I.ResourceMayGain(1, 19, 9.6)
            obs(Obs.Usable, 10, FINISHER, 0, 1)
            I.Fold(10, false)
            I.ResourceShift(1, 15, 10.05, Obs.PlayerHit)
            I.Fold(10.05, false)
            obs(Obs.Usable, 10.12, BUILDER, 1, 0) -- the dearer yes: the pool held 35 (truth 38.71)
            I.Fold(10.12, false)
            I.ResourceShift(1, -10, 10.12, Obs.CastSuccess) -- our spend: the truth 28.71
            obs(Obs.Usable, 10.12, FINISHER, 1, 0)
            I.Fold(10.12, false)
            local e = VS.Power(ENERGY, 10.12)
            assert.is_true(e.hi >= 28.71, ("lo %.2f hi %.2f under the truth 28.71"):format(e.lo, e.hi)) -- head before: 26.32
        end)

        it("bounds a flip an estimated gain explains at max(cost, floor - that gain)", function()
            obs(Obs.Usable, 10, FINISHER, 0, 1)
            I.Fold(10, false)
            I.Settle(10.5)
            I.ResourceShift(1, 50, 10.5, Obs.CastSuccess)
            I.ResourceShift(1, 20, 10.5, Obs.PlayerHit)
            I.Fold(10.7, false)
            local before = VS.Power(ENERGY, 10.7).lo
            obs(Obs.Usable, 10.7, FINISHER, 1, 0)
            I.Fold(10.7, false)
            within(math.max(25, before - 20), VS.Power(ENERGY, 10.7).lo)
            assert.is_true(before - 20 > 25) -- the subtraction, not the cost, set it
        end)

        it("measures regen between two pins, net of our own spends", function()
            local function pinAt(t)
                obs(Obs.Usable, t, BUILDER, 0, 1)
                obs(Obs.Usable, t, BUILDER, 1, 0)
            end
            pinAt(10) -- 40 at 10
            I.Fold(10, false)
            I.ResourceShift(1, -40, 10, Obs.CastSuccess) -- our builder: 0 at 10
            pinAt(12) -- 40 again at 12: (40 - 40 + 40) / 2 = 20/s, exactly 2x the declared 10/s: accepted
            I.Fold(12, false)
            local rr = VS.Regen(ENERGY, 12)
            within(10 + I.ALPHA * 10, rr.est)
            assert.is_true(rr.lo < rr.est and rr.est < rr.hi)
            assert.are.equal("modelled", rr.basis)
        end)

        -- (L2349) a window holding a chance gain (I.ResourceMayGain) measures when no whole gain fits in it: the most
        -- the truth could have gained (the end pin's late yes included) under the smallest amount declared since the
        -- window's start, and no ranged gain booked at its mean in it (CORE-REGEN-LOOPS r3); it then measures either
        -- way (lowering only ratcheted the rate under the truth on pin jitter: Mage replays, Fire 158.6-183.4)
        local function mayWindow(d, back)
            local function pinAt(t)
                obs(Obs.Usable, t, BUILDER, 0, 1)
                obs(Obs.Usable, t, BUILDER, 1, 0)
            end
            pinAt(10) -- 40 at 10
            I.Fold(10, false)
            I.ResourceShift(1, -40, 10, Obs.CastSuccess) -- our builder: 0 at 10
            I.ResourceMayGain(1, d, 10.5)
            pinAt(back) -- 40 again
            I.Fold(back, false)
            return VS.Regen(ENERGY, back).est
        end

        it("measures a chance gain's window that no whole gain fits in, lowering the rate", function()
            within(10 - I.ALPHA * 2, mayWindow(50, 15)) -- 40 in 5 s: 8 a second, 40 + the late yes under 50
        end)

        it("leaves a chance gain's window out when a whole gain fits in it", function()
            assert.are.equal(10, mayWindow(30, 15)) -- 40 is over 30: the gain may be in it
        end)

        it("measures a chance gain's window that no whole gain fits in, raising the rate", function()
            within(10 + I.ALPHA * (40 / 3 - 10), mayWindow(50, 13)) -- 40 in 3 s: 13.3 a second, over the rate
        end)

        -- (CORE-REGEN-LOOPS r4, Frostfire replay 135.0 / 147.6: 124.5 read where the regen gave 84-95, an unbooked
        -- refund) an admitted chance-gain window may hold a gain the belief never booked: the estimate learns it, the
        -- floor's rate only lowers (belief-range-is-a-range), and a later plain window at the truth keeps it at or under
        it(
            "raises the estimate from a chance gain's window holding an unbooked refund, never the floor's rate",
            function()
                local function pinAt(t)
                    obs(Obs.Usable, t, BUILDER, 0, 1)
                    obs(Obs.Usable, t, BUILDER, 1, 0)
                end
                pinAt(10) -- 40 at 10
                I.Fold(10, false)
                local floor = I.res.regL[1]
                I.ResourceShift(1, -40, 10, Obs.CastSuccess) -- our builder: 0 at 10
                I.ResourceMayGain(1, 50, 10.5) -- that never comes
                pinAt(13) -- 40 again: the truth's 10 a second plus an unbooked refund of 10
                I.Fold(13, false)
                within(10 + I.ALPHA * (40 / 3 - 10), VS.Regen(ENERGY, 13).est)
                assert.is_true(I.res.regL[1] <= floor, ("floor rate %.3f over %.3f"):format(I.res.regL[1], floor))
                I.ResourceShift(1, -40, 13, Obs.CastSuccess)
                I.ResourceMayGain(1, 50, 13.5)
                pinAt(16) -- a second such window: 13.3 a second again
                I.Fold(16, false)
                I.ResourceShift(1, -40, 16, Obs.CastSuccess)
                pinAt(20) -- a plain window at the truth: 40 in 4 s
                I.Fold(20, false)
                local l = I.res.regL[1]
                assert.is_true(l <= 10 + 1e-9, ("floor rate %.4f over the truth 10"):format(l))
            end
        )

        -- (CORE-REGEN-LOOPS r3, Mage replays: Arcane 111.0, Fire 158.6-183.4, Frostfire 97.4) a chance gain declared on
        -- every cast that never comes: the windows read the truth's rate, their pins a little either side of it; the
        -- learned rate stays at the truth (only the low readings kept, it fell under it)
        it("keeps a chance gain's windows at the truth's rate when their pins jitter either side of it", function()
            local function pinAt(t)
                obs(Obs.Usable, t, BUILDER, 0, 1)
                obs(Obs.Usable, t, BUILDER, 1, 0)
            end
            local t = 10
            pinAt(t) -- 40 at 10
            I.Fold(t, false)
            for k = 1, 12 do
                I.ResourceShift(1, -40, t, Obs.CastSuccess) -- our builder: 0
                I.ResourceMayGain(1, 50, t + 0.5) -- that never comes
                t = t + (k % 2 == 1 and 3.9 or 4.1) -- 40 again: 10.26 / 9.76 a second, the truth 10 between
                pinAt(t)
                I.Fold(t, false)
            end
            local est = VS.Regen(ENERGY, t).est
            assert.is_true(math.abs(est - 10) < 0.1, ("est %.3f, the truth 10"):format(est))
        end)

        -- (CORE-REGEN-LOOPS r3, Frost replay 164.8: a Mana Citrine booked at 850, rolled 831, in a window that lowered
        -- the out-of-rule rate 13.84 -> 11.85) a ranged gain is booked at its mean and its roll is unseen: the window
        -- reads the roll's distance from the mean as regen, so a chance gain's window holding one stays out
        it("leaves a chance gain's window out when it holds a ranged gain booked at its mean", function()
            local function pinAt(t)
                obs(Obs.Usable, t, BUILDER, 0, 1)
                obs(Obs.Usable, t, BUILDER, 1, 0)
            end
            pinAt(10) -- 40 at 10
            I.Fold(10, false)
            I.ResourceShift(1, -40, 10, Obs.CastSuccess) -- our builder: 0 at 10
            I.ResourceMayGain(1, 50, 10.5) -- that never comes
            I.ResourceGainSpread(1, 20, 15, 11, Obs.CastSuccess) -- booked at 20; the truth rolled 5
            pinAt(13.5) -- the truth 5 + 10 x 3.5 = 40: a window of 20 booked, 5.7 a second read
            I.Fold(13.5, false)
            assert.are.equal(10, VS.Regen(ENERGY, 13.5).est)
        end)

        -- (CORE-REGEN-LOOPS r4, re-review 2 Minor 4) a ranged gain folded before a pin in the pin's own frame may be
        -- after the client's read: the next window still holds its roll (as a chance gain's own frame, mayD)
        it("leaves a chance gain's window out when a ranged gain came in its first pin's frame", function()
            obs(Obs.Read, 10, 1, 0, I.ReadOf.Resource) -- 0 at 10
            I.Fold(10, false)
            I.ResourceGainSpread(1, 20, 15, 12, Obs.CastSuccess) -- booked at 20 (the truth rolled 5), folded first
            obs(Obs.Read, 12, 1, 20, I.ReadOf.Resource) -- the client's read from before the gain: 20 at 12
            I.Fold(12, false)
            I.ResourceMayGain(1, 50, 13) -- that never comes
            obs(Obs.Read, 15, 1, 55, I.ReadOf.Resource) -- 20 + the roll's 5 + 10 x 3: 11.7 a second read
            I.Fold(15, false)
            assert.are.equal(10, VS.Regen(ENERGY, 15).est)
        end)

        it("caps a late usable rung's regen at the pool's maximum", function()
            obs(Obs.Read, 9, 1, 40.5, I.ReadOf.Max)
            I.Fold(9, false)
            I.Settle(10.5)
            obs(Obs.Usable, 10, BUILDER, 1, 0) -- heard 0.5 s late: 40 + 4.5 of regen, but the pool holds 40.5
            I.Fold(10.5, false)
            assert.is_true(I.res.lo0[1] <= 40.5, tostring(I.res.lo0[1]))
        end)

        it("keeps the modelled floor past a short answer read before the regen's crossing could show", function()
            I.Fold(10, false)
            I.ResourceShift(1, -80, 10, Obs.CastSuccess) -- from rest: 20, its floor moving with the spend
            assert.is_true(I.res.assume[1])
            obs(Obs.Usable, 10.58, FINISHER, 0, 1) -- 25.8 believed, 24.8 a tenth of a second ago: the crossing's tick
            I.Fold(10.58, false)
            local e = VS.Power(ENERGY, 10.58)
            within(25 - I.EPS, e.est, 1e-6) -- still a rung
            assert.is_true(I.res.assume[1]) -- the floor stays
            obs(Obs.Usable, 10.9, FINISHER, 0, 1) -- short again well past the crossing: the floor was wrong
            I.Fold(10.9, false)
            assert.is_false(I.res.assume[1])
        end)

        -- (band-edge review finding 5) the allowance is a timely answer's: one folded after the clock (lag) gets
        -- ladder's lag move alone, so a short answer 10 ms late with the floor over the cost drops the floor
        it("keeps no modelled floor past a short answer folded late (the lag's move is its only allowance)", function()
            I.Fold(10, false)
            I.ResourceShift(1, -80, 10, Obs.CastSuccess) -- from rest: 20, its floor moving with the spend
            I.Settle(10.58) -- the clock moved on first
            obs(Obs.Usable, 10.57, FINISHER, 0, 1) -- the floor then 25.13, 24.23 a tenth of a second before
            I.Fold(10.58, false)
            assert.is_false(I.res.assume[1])
        end)

        it(
            "marks a read standing on a short answer's cap: a ceiling, not a measurement (Facade's UnitPower)",
            function()
                I.Fold(10, false)
                assert.is_false(VS.Power(ENERGY, 10).capped)
                I.ResourceShift(1, -70, 10, Obs.CastSuccess) -- from rest: 30, the floor with it
                obs(Obs.Usable, 10, FINISHER, 1, 0) -- a measured floor at the cost
                I.Fold(10, false)
                obs(Obs.Usable, 10.2, FINISHER, 0, 1) -- then short: the belief above the truth sits on the cap
                I.Fold(10.2, false)
                local e = VS.Power(ENERGY, 10.2)
                within(25 - I.EPS, e.lo)
                assert.is_true(e.capped)
                assert.is_true(VS.Power(ENERGY, 10.216).capped) -- a later frame's read, no answer since: it stands
                obs(Obs.Usable, 10.2, BUILDER, 0, 1) -- a dearer ability's short answer, same poll: nothing of the floor
                I.Fold(10.2, false)
                assert.is_true(VS.Power(ENERGY, 10.2).capped)
                I.ResourceShift(1, -5, 10.2, Obs.CastSuccess)
                I.ResourceShift(1, 5, 10.2, Obs.CastSuccess) -- back on the old value: the spend ended the answer
                assert.is_false(VS.Power(ENERGY, 10.2).capped)
            end
        )

        it("ends a short answer's cap at the next fold, the client's yes at the same cost included", function()
            I.Fold(10, false)
            I.ResourceShift(1, -55, 10, Obs.CastSuccess) -- from rest: 45
            obs(Obs.Usable, 10, BUILDER, 1, 0) -- a measured floor at the cost, 40
            I.Fold(10, false)
            obs(Obs.Usable, 10.2, BUILDER, 0, 1)
            I.Fold(10.2, false)
            assert.is_true(VS.Power(ENERGY, 10.2).capped)
            obs(Obs.Usable, 10.4, BUILDER, 1, 0)
            I.Fold(10.4, false)
            assert.is_false(VS.Power(ENERGY, 10.4).capped)
        end)

        it("marks a short answer whose floor sits inside the ready wait: the mark reads past that wait", function()
            I.Fold(10, false)
            I.ResourceShift(1, -80, 10, Obs.CastSuccess) -- from rest: 20
            I.res.lo0[1], I.res.est0[1], I.res.over[1], I.res.assume[1] = 24.7, 24.7, 0, false -- 0.03 s from the cost at 10/s
            obs(Obs.Usable, 10, FINISHER, 0, 1)
            I.Fold(10, false)
            local e = VS.Power(ENERGY, 10)
            within(24.7, e.lo)
            assert.is_true(e.capped)
            within(25 - I.EPS - 10 * I.CAP_WAIT, e.capB)
            assert.is_true((25 - e.capB) / 10 > 0.05)
        end)

        it("ends the mark at a fold with no answer and at a NOT answer", function()
            I.Fold(10, false)
            I.ResourceShift(1, -70, 10, Obs.CastSuccess) -- from rest: 30
            obs(Obs.Usable, 10, FINISHER, 1, 0)
            I.Fold(10, false)
            obs(Obs.Usable, 10.2, FINISHER, 0, 1)
            I.Fold(10.2, false)
            assert.is_true(VS.Power(ENERGY, 10.2).capped)
            I.Settle(10.4) -- the drain's end: no answer this time
            assert.is_false(VS.Power(ENERGY, 10.4).capped)
            obs(Obs.Usable, 10.4, FINISHER, 0, 1)
            I.Fold(10.4, false)
            assert.is_true(VS.Power(ENERGY, 10.4).capped)
            obs(Obs.Usable, 10.6, FINISHER, 0, 0) -- not usable, not for its cost
            I.Fold(10.6, false)
            assert.is_false(VS.Power(ENERGY, 10.6).capped)
        end)

        it("clears the mark when a usable answer above the top contradicts the short one on the same fold", function()
            I.Fold(10, false)
            I.ResourceShift(1, -70, 10, Obs.CastSuccess) -- from rest: 30
            obs(Obs.Usable, 10.2, FINISHER, 0, 1) -- short at 25: the floor sits on the cap
            obs(Obs.Usable, 10.2, BUILDER, 1, 0) -- usable at 40, above that top: the short answer is contradicted
            I.Fold(10.2, false)
            local e = VS.Power(ENERGY, 10.2)
            within(40, e.lo)
            assert.is_false(e.capped)
        end)

        it("keeps the mark when the usable answer on the same fold sits inside the band (under the top)", function()
            I.Fold(10, false)
            I.ResourceShift(1, -55, 10, Obs.CastSuccess) -- from rest: 45
            obs(Obs.Usable, 10, BUILDER, 1, 0) -- a measured floor at the cost, 40
            I.Fold(10, false)
            obs(Obs.Usable, 10.2, BUILDER, 0, 1) -- then short at 40: the top is 39.99, the floor sits on the cap
            obs(Obs.Usable, 10.2, FINISHER, 1, 0) -- usable at 25 on the same fold: inside [25, 39.99], no contradiction
            I.Fold(10.2, false)
            local e = VS.Power(ENERGY, 10.2)
            within(40 - I.EPS, e.lo)
            assert.is_true(e.capped) -- the read stays under the cap (38.99), not on it
        end)

        it("leaves a read under a short answer's cap a measurement", function()
            I.Fold(10, false)
            I.ResourceShift(1, -80, 10, Obs.CastSuccess) -- from rest: 20
            obs(Obs.Usable, 10.2, FINISHER, 0, 1) -- 22 believed, short at 25: true, and no news
            I.Fold(10.2, false)
            local e = VS.Power(ENERGY, 10.2)
            assert.is_true(e.lo < 25 - 2 * I.EPS)
            assert.is_false(e.capped)
        end)

        it("drops the modelled floor on an exact read after a short answer that was no rung", function()
            I.Fold(10, false)
            I.ResourceShift(1, -80, 10, Obs.CastSuccess) -- from rest: 20, its floor moving with the spend
            I.ab.multiCost[FINISHER] = true -- an ambiguous answer: no rung, so its kept floor must not outlive it
            obs(Obs.Usable, 10.58, FINISHER, 0, 1) -- short at the regen crossing's tick, as above
            I.Fold(10.58, false)
            I.ab.multiCost[FINISHER] = false
            assert.is_true(I.res.assume[1])
            obs(Obs.Read, 10.6, 1, 15, I.ReadOf.Resource) -- an exact read under the floor: the floor was wrong
            I.Fold(10.6, false)
            assert.is_false(I.res.assume[1])
        end)

        it("rests at its maximum of 100, as before rest became a flag", function()
            assert.are.same({ 100, 100 }, { VS.Power(ENERGY, 1).est, I.res.rest[1] })
        end)

        it("pins an exact plain read and widens a late one by the regen spread", function()
            obs(Obs.Read, 20, 1, 55, I.ReadOf.Resource)
            I.Fold(20, false)
            local e = VS.Power(ENERGY, 20)
            assert.are.same({ 55, 55, 55, "observed" }, { e.est, e.lo, e.hi, e.basis })
        end)
    end)

    -- (L1828, arms-trace-2 item 5) Assassination 67.70: one client frame runs Mutilate's spend (60 -> 0), the answers
    -- after it (short at 5, 20, 25, 40), the dodge's refund (0 -> 48), the answers after it (usable at all four) and
    -- then the avoid row. The four yeses are one jump the belief has not booked, not four regen crossings.
    describe("a same-instant cost crossing (L1828: energy, 10/s; costs 5, 20, 25, 40)", function()
        local SHANK, EVIS, KICK, SS = 1, 2, 3, 4
        local T0 = 10 -- the cast; its answers 1 and 2 us later, as the frame model stamps them

        before_each(function()
            boot({
                abilities = {
                    { key = "shank", spend = 5 },
                    { key = "eviscerate", spend = 20 },
                    { key = "kick", spend = 25 },
                    { key = "sinister_strike", spend = 40 },
                },
                abilityIds = { { 1001 }, { 1002 }, { 1003 }, { 1004 } },
                abilitySlot = { 1, 1, 1, 1 },
                resources = { { key = "energy", type = ENERGY, token = "ENERGY", max = 100, rest = true, regen = 10 } },
                auras = {},
                auraIds = {},
                talents = {},
                units = { "player", "target" },
            })
        end)

        -- the frame up to the avoid row: spend, the shorts it leaves (every cost but `noShort`'s), the yeses in `order`
        local function frame(order, noShort)
            I.Fold(T0, false)
            I.ResourceShift(1, -60, T0, Obs.CastSuccess) -- the spend; the pool was 60 (the belief: 100 at rest)
            for a = 1, 4 do
                if a ~= noShort then
                    obs(Obs.Usable, T0 + 1e-6, a, 0, 1)
                end
            end
            I.Fold(T0 + 1e-6, false)
            within(shortTop(I, 1, 5), VS.Power(ENERGY, T0 + 1e-6).hi) -- under the cheapest (L2243: and its lag)
            for _, a in ipairs(order) do
                obs(Obs.Usable, T0 + 2e-6, a, 1, 0)
            end
            I.Fold(T0 + 2e-6, false)
        end

        for _, case in ipairs({
            { "ascending", { SHANK, EVIS, KICK, SS } },
            { "descending", { SS, KICK, EVIS, SHANK } },
            { "the frame's (a rung first, then the flips)", { EVIS, KICK, SHANK, SS }, EVIS },
        }) do
            it("bounds the jump at the dearest yes, never under it, the top open (" .. case[1] .. ")", function()
                frame(case[2], case[3])
                local e = VS.Power(ENERGY, T0 + 2e-6)
                within(40, e.lo) -- every answer proved at least its cost: the dearest holds
                assert.is_true(e.est >= 40 - 1e-9, tostring(e.est))
                assert.is_true(e.hi >= 48, tostring(e.hi)) -- the truth (0 + the refund 48) stays under the top
            end)
        end

        it("leaves the floor a same-instant yes proved when a cheaper flip folds after it", function()
            frame({ SS, SHANK })
            within(40, VS.Power(ENERGY, T0 + 2e-6).lo)
        end)

        it("lets no short answer from before the jump cap the refund (I.Refund's top)", function()
            frame({ EVIS, KICK, SHANK, SS }, EVIS)
            I.Refund(1, 48, T0) -- the avoid row's refund, dated at the cast
            local e = VS.Power(ENERGY, T0 + 2e-6)
            assert.is_true(e.lo <= 48 + 1e-9 and e.lo >= 40 - 1e-9, tostring(e.lo))
            assert.is_true(e.hi >= 48, tostring(e.hi)) -- truth 48: the .700003 shorts saw the pool before the refund
        end)

        it("learns no regen from a pin window holding the jump", function()
            obs(Obs.Usable, T0, SS, 0, 1)
            obs(Obs.Usable, T0, SS, 1, 0) -- a pin at 40
            I.Fold(T0, false)
            I.ResourceShift(1, -40, T0, Obs.CastSuccess) -- 0
            obs(Obs.Usable, T0 + 1.5, KICK, 0, 1) -- 15 at 10/s: short at 25
            I.Fold(T0 + 1.5, false)
            obs(Obs.Usable, T0 + 1.5 + 1e-6, SHANK, 0, 1) -- and at 5: the regen model's floor was over the truth
            I.Fold(T0 + 1.5 + 1e-6, false)
            obs(Obs.Usable, T0 + 1.5 + 2e-6, KICK, 1, 0) -- 4.99 at most, then 25: an unseen gain, no 16.7/s regen
            I.Fold(T0 + 1.5 + 2e-6, false)
            within(10, VS.Regen(ENERGY, T0 + 1.5 + 2e-6).est)
            obs(Obs.Usable, T0 + 2.9, SS, 0, 1) -- 39 at 10/s from 25
            I.Fold(T0 + 2.9, false)
            obs(Obs.Usable, T0 + 3, SS, 1, 0) -- the next crossing: its window from the pin at T0 holds the jump
            I.Fold(T0 + 3, false)
            within(10, VS.Regen(ENERGY, T0 + 3).est)
        end)

        -- (WLK-T, L2234) the plain slot's branch: a pair whose first yes comes late after its crossing reads the rate
        -- high; the floor's rate stays at or under the truth (10)
        it("keeps the floor rate at or under the truth over flip pairs whose first yes is late", function()
            for k = 1, 6 do
                local t = 20 * k
                I.Fold(t, false)
                I.ResourceShift(1, -85, t, Obs.CastSuccess) -- 100 (the pool at its cap) to 15
                obs(Obs.Usable, t + 0.95, KICK, 0, 1) -- 25 at t + 1
                I.Fold(t + 0.95, false)
                obs(Obs.Usable, t + 1.09, KICK, 1, 0) -- the pair's first end, late
                I.Fold(t + 1.09, false)
                obs(Obs.Usable, t + 2.45, SS, 0, 1) -- 40 at t + 2.5
                I.Fold(t + 2.45, false)
                obs(Obs.Usable, t + 2.5, SS, 1, 0) -- its second, on time
                I.Fold(t + 2.5, false)
            end
            assert.is_true(I.res.regE[1] > 10, I.res.regE[1])
            assert.is_true(I.res.regL[1] <= 10, I.res.regL[1])
        end)

        -- (WLK-U, L2234 review finding 1) a pair whose ends both come on time reads the rate it measures: its floor
        -- rate is E - spread (9.8), not lowered by a lateness its ends never had
        it("keeps the floor rate of on-time flip pairs at the estimate less its spread", function()
            for k = 1, 8 do
                local t = 20 * k
                I.Settle(t)
                I.ResourceShift(1, -85, t, Obs.CastSuccess) -- 100 to 15
                for _, x in ipairs({ { KICK, t + 1 }, { SS, t + 2.5 } }) do -- 25 at t + 1, 40 at t + 2.5
                    obs(Obs.Usable, x[2] - 0.05, x[1], 0, 1)
                    I.Fold(x[2] - 0.05, false)
                    obs(Obs.Usable, x[2], x[1], 1, 0) -- on time
                    I.Fold(x[2], false)
                end
            end
            within(10, I.res.regE[1])
            within(10 - 10 * I.REGEN_SPREAD_MIN, I.res.regL[1], 1e-9)
        end)

        it("still pins a lone regen crossing at its cost (the short and the yes a frame apart) #pin", function()
            I.Fold(T0, false)
            I.ResourceShift(1, -80, T0, Obs.CastSuccess) -- 20
            obs(Obs.Usable, T0 + 0.4, KICK, 0, 1) -- 24 believed: short at 25
            I.Fold(T0 + 0.4, false)
            obs(Obs.Usable, T0 + 0.5, KICK, 1, 0) -- the crossing, inside PIN_EXACT
            I.Fold(T0 + 0.5, false)
            local e = VS.Power(ENERGY, T0 + 0.5)
            assert.are.same({ 25, 25 }, { e.lo, e.est })
        end)

        -- the crossing came at most 0.1 s ago: the truth is 25 to 26 at 10/s; an exact pin measures at the cost, but its
        -- top must hold that regen (belief-range-is-a-range: the rogue replays' hi-under polls, 0.04-1 under)
        it("keeps the regen since the short answer under an exact crossing's top", function()
            I.Fold(T0, false)
            I.ResourceShift(1, -80, T0, Obs.CastSuccess)
            obs(Obs.Usable, T0 + 0.4, KICK, 0, 1)
            I.Fold(T0 + 0.4, false)
            obs(Obs.Usable, T0 + 0.5, KICK, 1, 0)
            I.Fold(T0 + 0.5, false)
            assert.is_true(VS.Power(ENERGY, T0 + 0.5).hi >= 26 - 1e-9, tostring(VS.Power(ENERGY, T0 + 0.5).hi))
        end)

        -- (L2243) the short answer itself saw the pool up to usable.shows before it, and the value moves in regen steps
        -- (band.stamp): the crossing may lie that much before the short answer, so the top holds that regen too
        it("keeps the regen a short answer may lag under an exact crossing's top (L2243)", function()
            I.Fold(T0, false)
            I.ResourceShift(1, -80, T0, Obs.CastSuccess)
            obs(Obs.Usable, T0 + 0.4, KICK, 0, 1)
            I.Fold(T0 + 0.4, false)
            obs(Obs.Usable, T0 + 0.5, KICK, 1, 0)
            I.Fold(T0 + 0.5, false)
            local hi = VS.Power(ENERGY, T0 + 0.5).hi
            assert.is_true(hi >= 25 + 10 * (0.1 + I.GAIN_SHOWS + I.BAND_STAMP) - 1e-9, tostring(hi))
        end)

        -- (L2243) a short answer proves the pool under the cost when the client read it, up to usable.shows before, and
        -- the value moves in regen steps (band.stamp): the top keeps that regen over the cost; est stays on the rung
        it("keeps the regen a short answer may lag under its top, est on the rung (L2243)", function()
            I.Fold(T0, false)
            I.ResourceShift(1, -80, T0, Obs.CastSuccess) -- 20, the top over it by its regen
            obs(Obs.Usable, T0 + 0.8, KICK, 0, 1) -- short at 25
            I.Fold(T0 + 0.8, false)
            local e = VS.Power(ENERGY, T0 + 0.8)
            assert.is_true(e.hi >= 25 - I.EPS + 10 * (I.GAIN_SHOWS + I.BAND_STAMP) - 1e-9, tostring(e.hi))
            assert.is_true(e.est < 25, tostring(e.est))
            -- (L2243, I1) and `top`, what "can it be paid" reads (the facade's slot 3), stays the answer's: under the cost
            within(25 - I.EPS, e.top)
        end)
    end)

    describe("a ladder precondition (C9: a spender that also needs points)", function()
        local FINISHER, PLAIN, NOLADDER = 1, 2, 3

        before_each(function()
            boot({
                abilities = {
                    {
                        key = "finisher",
                        spend = 30,
                        usable = function()
                            return points.current > 0, "requires points" -- luacheck: ignore 113
                        end,
                    },
                    {
                        key = "reader",
                        spend = 20,
                        usable = function()
                            return target.missing.field -- luacheck: ignore 113 (a name the context lacks)
                        end,
                    },
                    { key = "noladder", spend = 50, ladder = false },
                },
                abilityIds = { { 1001 }, { 1002 }, { 1003 } },
                abilitySlot = { 1, 1, 1 },
                resources = {
                    { key = "energy", type = ENERGY, token = "ENERGY", max = 100, rest = true, regen = 10 },
                    { key = "points", type = 4, token = "COMBO_POINTS", max = 5 },
                },
                auras = {},
                auraIds = {},
                talents = {},
                units = { "player", "target" },
            })
        end)

        it("pins nothing from a finisher's short answer at 0 points, nor the flip once points come", function()
            obs(Obs.Usable, 10, FINISHER, 0, 1)
            I.Fold(10, false)
            assert.are.same( -- untouched: at rest, the modelled floor too
                { 100, 100, 100 },
                { VS.Power(ENERGY, 10).est, VS.Power(ENERGY, 10).lo, VS.Power(ENERGY, 10).hi }
            )
            I.ResourceShift(2, 1, 10.5, Obs.CastSuccess) -- a builder's point
            obs(Obs.Usable, 11, FINISHER, 1, 0) -- usable now: the points crossed, not the energy
            I.Fold(11, false)
            local e = VS.Power(ENERGY, 11)
            assert.are.same({ 100, 100 }, { e.est, e.lo }) -- a floor at the cost under the rest, no exact pin at 30
            assert.are.equal(30, I.res.lo0[1]) -- the measured floor
        end)

        it("pins the short answer once the precondition holds", function()
            I.ResourceShift(2, 2, 9, Obs.CastSuccess)
            obs(Obs.Usable, 10, FINISHER, 0, 1)
            I.Fold(10, false)
            within(30 - I.EPS, VS.Power(ENERGY, 10).est)
        end)

        it("keeps the ladder for a precondition that raises, and drops it for `ladder = false`", function()
            obs(Obs.Usable, 10, NOLADDER, 1, 0)
            obs(Obs.Usable, 10, NOLADDER, 0, 1)
            I.Fold(10, false)
            assert.are.same({ 100, 100 }, { VS.Power(ENERGY, 10).est, VS.Power(ENERGY, 10).lo }) -- no rung: at rest
            obs(Obs.Usable, 11, PLAIN, 0, 1)
            I.Fold(11, false)
            within(20 - I.EPS, VS.Power(ENERGY, 11).est)
        end)

        it("takes a `ladder = false` ability's usable answer as a floor, never its short one", function()
            I.Fold(10, false)
            I.ResourceShift(1, -80, 10, Obs.CastSuccess) -- 20, under noladder's 50
            obs(Obs.Usable, 10, NOLADDER, 1, 0) -- usable: at least 50, whatever else it needs
            I.Fold(10, false)
            assert.are.same({ 50, 50 }, { VS.Power(ENERGY, 10).est, I.res.lo0[1] })
            obs(Obs.Usable, 10, NOLADDER, 0, 1) -- short: maybe its other requirement, no cap
            I.Fold(10, false)
            assert.are.same({ 50, 50 }, { VS.Power(ENERGY, 10).est, I.res.lo0[1] })
        end)

        it("allocates nothing evaluating the precondition", function()
            local t = 10
            assert.are.equal(
                0,
                alloc.bytes(function()
                    t = t + 0.01
                    obs(Obs.Usable, t, FINISHER, 0, 1)
                    obs(Obs.Usable, t, PLAIN, 0, 1)
                    I.Fold(t, false)
                end, 1000)
            )
        end)
    end)

    describe("the out-of-combat regen read", function()
        local RAGE = 1
        local api

        before_each(function()
            boot({
                abilities = {},
                abilityIds = {},
                abilitySlot = {},
                resources = {
                    { key = "energy", type = ENERGY, token = "ENERGY", max = 100, rest = true, regen = 10 },
                    { key = "rage", type = RAGE, token = "RAGE", max = 100, regen = 2 },
                },
                auras = {},
                auraIds = {},
                talents = {},
                units = { "player", "target" },
            })
            api = I.api
            VS.Start(api)
        end)

        local function poll(t)
            api.ctl.Tick(t)
            S.RunPolls(t)
            I.Fold(t, false)
        end

        it("skips a 0 for a resource resting at its maximum, and takes a positive read", function()
            api.ctl.regen[ENERGY] = { 0, 0 }
            poll(105)
            assert.are.equal(10, VS.Regen(ENERGY, 105).est)
            api.ctl.regen[ENERGY] = { 12, 12 }
            poll(110)
            assert.are.equal(12, VS.Regen(ENERGY, 110).est)
        end)

        it("takes a 0 for a resource resting at 0, as before", function()
            api.ctl.regen[RAGE] = { 0, 0 }
            poll(105)
            assert.are.equal(0, VS.Regen(RAGE, 105).est)
        end)

        -- ledger L1289: a read equal to the seed is still news for the band (the build's +- REGEN_SPREAD)
        for _, rate in ipairs({ 10, 12 }) do
            it(("narrows the seed's band to a read of %s (seed 10)"):format(rate), function()
                api.ctl.regen[ENERGY] = { rate, rate }
                poll(105)
                local g = VS.Regen(ENERGY, 105)
                assert.are.same({ rate, rate, rate }, { g.lo, g.est, g.hi })
                poll(110) -- the same rate on a closed band is no news: not taken again
                assert.are.equal(105, I.res.readT[1])
            end)
        end

        for _, read in ipairs({ { 15, 3 }, { 17, 4 } }) do
            it(
                ("narrows an `fsr` slot's two bands to a read of %s / %s (seed 15 / 3)"):format(read[1], read[2]),
                function()
                    boot({
                        abilities = {},
                        abilityIds = {},
                        abilitySlot = {},
                        resources = {
                            {
                                key = "mana",
                                type = 0,
                                token = "MANA",
                                max = 1000,
                                rest = true,
                                fsr = { spirit = 12, mp5 = 3 },
                            },
                        },
                        auras = {},
                        auraIds = {},
                        talents = {},
                        units = { "player", "target" },
                    })
                    api = I.api
                    VS.Start(api)
                    api.ctl.regen[0] = read
                    poll(105)
                    local R = I.res
                    local sp = read[1] - read[2]
                    assert.are.same(
                        { read[2], read[2], read[2], sp, sp, sp },
                        { R.regL[1], R.regE[1], R.regH[1], R.spL[1], R.spE[1], R.spH[1] }
                    )
                end
            )
        end
    end)

    describe("a swing-paid resource (rage, 9 a main-hand swing)", function()
        before_each(function()
            boot(fs.def(fs.new(9)))
        end)

        it("starts at its rest value with basis default, and moves only at swings", function()
            local r = VS.Power(fs.RAGE, 0)
            assert.are.same({ 0, "default" }, { r.est, r.basis })
            obs(Obs.Swing, 5, 1, 2.6, 1)
            I.Fold(5, false)
            r = VS.Power(fs.RAGE, 7)
            assert.are.same({ 9, "modelled" }, { r.est, r.basis })
            within(9 * (1 - I.REGEN_SPREAD), r.lo)
            assert.are.equal(100, r.hi) -- nothing bounded it from above yet
        end)

        -- L2019 (1): a roll under half a proc (Unbridled Wrath below 5/5: 0.238 at 2/5, the top a whole 1) has a spread
        -- over its mean; a gain never takes rage away, so its floor gains none and loses none
        it("never lowers the floor by a gain whose spread is over its amount (I.ResourceGainSpread)", function()
            local R = I.res
            R.est0[1], R.lo0[1], R.hi0[1] = 12, 10, 20
            I.ResourceGainSpread(1, 0.238, 0.762, 5, Obs.CastSuccess)
            local r = VS.Power(fs.RAGE, 5)
            within(10, r.lo)
            within(12.238, r.est)
            within(21, r.hi)
        end)

        it("dates an avoided cast's refund at the cast: a short answer since bounds it (I.Refund)", function()
            local R = I.res
            R.est0[1], R.lo0[1], R.hi0[1] = 12, 10, 20
            I.ResourceShift(1, -10, 5, Obs.CastSuccess) -- the cast's spend: 2 [0, 10]
            obs(Obs.Usable, 5.1, I.ab.bySpell[fs.SPENDER_A], 0, 1) -- short of 10: the refunded pool is under 10
            I.Fold(5.1, false)
            I.Refund(1, 8, 5.3) -- the avoid's report: 8 back, dated at the cast
            local r = VS.Power(fs.RAGE, 5.3)
            assert.are.same({ 8, 9.99, 9.99 }, { r.lo, r.est, r.hi }) -- not hi 10 + 8: the answer already saw it
        end)

        it("bounds a flip our cast's gain explains at the cost: the floor holds swing steps (gaps.md BD)", function()
            local R = I.res
            local A = I.ab.bySpell[fs.SPENDER_A]
            R.est0[1], R.lo0[1], R.hi0[1] = 2, 0, 5
            obs(Obs.Usable, 5, A, 0, 1) -- short of 10
            I.Fold(5, false)
            I.ResourceShift(1, 30, 5.2, Obs.CastSuccess) -- a declared gain: lo 30
            I.Fold(5.4, false)
            assert.is_true(R.lo0[1] > 10)
            obs(Obs.Usable, 5.4, A, 1, 0)
            I.Fold(5.4, false)
            assert.are.equal(10, VS.Power(fs.RAGE, 5.4).lo)
        end)

        -- (L1828, Fury L60 readyShort 4 -> 5) a yes over a rage top is a swing's rage its row has not booked yet, not an
        -- unseen gain: the jump rule (no regen slack on a swing slot) marked it, and the pin windows it voided moved the
        -- swing scale
        it("marks no jump on a swing-paid slot: a yes over the top keeps the pin window", function()
            local R = I.res
            obs(Obs.Usable, 5, I.ab.bySpell[fs.SPENDER_A], 0, 1) -- short of 10: the top 9.99
            I.Fold(5, false)
            R.pinValid[1] = true
            obs(Obs.Usable, 5.5, I.ab.bySpell[fs.SPENDER_B], 1, 0) -- the first answer at 15: over the top
            I.Fold(5.5, false)
            assert.is_true(VS.Power(fs.RAGE, 5.5).lo >= 15 - 1e-9) -- still at least its cost
            assert.are.same({ true, false }, { R.pinValid[1], R.jumpT[1] > 0 })
        end)

        it("moves a short answer's cap on a refund by what the slot gained since that answer", function()
            local R = I.res
            R.est0[1], R.lo0[1], R.hi0[1] = 12, 10, 20
            I.ResourceShift(1, -10, 5, Obs.CastSuccess) -- 2 [0, 10]
            obs(Obs.Usable, 5.1, I.ab.bySpell[fs.SPENDER_A], 0, 1) -- short of 10, at 2
            I.Fold(5.1, false)
            I.ResourceShift(1, 3, 5.2, Obs.PlayerHit) -- 3 gained since (a hit taken): 5 [3, 13]
            I.Refund(1, 8, 5.3)
            local r = VS.Power(fs.RAGE, 5.3)
            assert.are.same({ 11, 12.99, 12.99 }, { r.lo, r.est, r.hi }) -- capped at 9.99 + 3, not 9.99
        end)

        it("keeps a refund out of an estimate a usable answer since the cast already raised", function()
            local R = I.res
            R.est0[1], R.lo0[1], R.hi0[1] = 12, 10, 20
            I.ResourceShift(1, -10, 5, Obs.CastSuccess) -- 2 [0, 10]
            obs(Obs.Usable, 5.1, I.ab.bySpell[fs.SPENDER_A], 1, 0) -- usable at 10: the refund already in it
            I.Fold(5.1, false)
            I.Refund(1, 8, 5.3)
            local r = VS.Power(fs.RAGE, 5.3)
            assert.are.same({ 10, 10 }, { r.lo, r.est }) -- not 18: the answer's bound already holds the refund
        end)

        it("takes a struck refund out of pinDelta only while no pin came since it (I.Unrefund)", function()
            local R = I.res
            R.est0[1], R.lo0[1], R.hi0[1] = 12, 10, 20
            I.ResourceShift(1, -10, 5, Obs.CastSuccess) -- 2 [0, 10]
            local before, p0 = R.pinDelta[1], R.pinT[1]
            local dE, dL, dH = I.Refund(1, 8, 5.3)
            I.Unrefund(1, 8, dE, dL, dH, 5.4, p0) -- no pin since: the refund leaves the measurement too
            assert.are.equal(before, R.pinDelta[1])
            dE, dL, dH = I.Refund(1, 8, 5.5)
            obs(Obs.Read, 5.6, 1, 2, I.ReadOf.Resource) -- an exact read: the pin measures from here
            I.Fold(5.6, false)
            assert.are.equal(0, R.pinDelta[1])
            I.Unrefund(1, 8, dE, dL, dH, 5.7, p0) -- the pin since already saw the pool without it
            assert.are.equal(0, R.pinDelta[1])
        end)

        it("lets a short answer right after a refund cap it: a refund is no declared gain (I.GAIN_SHOWS)", function()
            local R = I.res
            R.est0[1], R.lo0[1], R.hi0[1] = 12, 10, 20
            I.ResourceShift(1, -10, 5, Obs.CastSuccess) -- 2 [0, 10]
            I.Refund(1, 8, 5.3) -- the avoid's 8 back: 10
            obs(Obs.Usable, 5.35, I.ab.bySpell[fs.SPENDER_A], 0, 1) -- short of 10 within I.GAIN_SHOWS: still caps
            I.Fold(5.35, false)
            within(10 - I.EPS, VS.Power(fs.RAGE, 5.35).est)
        end)

        it("names a swing pending until an answer that can show its rage, its credit or a spend (GAP AK)", function()
            local R, A = I.res, I.ab.bySpell[fs.SPENDER_A]
            R.est0[1], R.lo0[1], R.hi0[1] = 5, 5, 5 -- floor 5 + the swing's low step reaches spender_a's 10
            obs(Obs.Swing, 10, 1, 2.6, 4) -- PLAYER_SWING: the game paid it, the floor does not hold it yet
            I.Fold(10, false)
            assert.are.equal(10, VS.SwingPending(1))
            assert.are.equal(5, VS.Power(fs.RAGE, 10).lo)
            obs(Obs.Usable, 10.05, A, 0, 1) -- too soon to show it: still pending
            I.Fold(10.05, false)
            assert.are.equal(10, VS.SwingPending(1))
            obs(Obs.Usable, 10.1, A, 0, 1) -- an answer that could show it, short: the swing gave none here
            I.Fold(10.1, false)
            assert.are.equal(0, VS.SwingPending(1))
            obs(Obs.Swing, 12.6, 1, 2.6, 4)
            obs(Obs.Swing, 12.6, 1, 0, 1) -- its credit (the wound row at the swing's time)
            I.Fold(12.6, false)
            assert.are.equal(0, VS.SwingPending(1))
            obs(Obs.Swing, 15.2, 1, 2.6, 4)
            I.Fold(15.2, false)
            I.ResourceShift(1, -5, 15.25, Obs.CastSuccess) -- a spend: its cast's rung holds what the game had
            assert.are.equal(0, VS.SwingPending(1))
        end)

        it("keeps a swing pending past a short answer its gain would not have reached (it proves nothing)", function()
            -- floor 0 + the 9-rage swing's low step is under spender_a's 10: short is what a paid swing answers too, so
            -- the forecast keeps its gain until the credit (Fury flicker 1.20 -> traced to this, 2026-11-03)
            local A = I.ab.bySpell[fs.SPENDER_A]
            obs(Obs.Swing, 10, 1, 2.6, 4)
            I.Fold(10, false)
            obs(Obs.Usable, 10.1, A, 0, 1)
            I.Fold(10.1, false)
            assert.are.equal(10, VS.SwingPending(1))
            obs(Obs.Usable, 10.3, A, 1, 0) -- a yes above the floor shows it: no longer pending
            I.Fold(10.3, false)
            assert.are.equal(0, VS.SwingPending(1))
        end)

        it(
            "ends only the hand whose gain a yes shows: the other hand's could not reach its cost (GAP AK, dual wield)",
            function()
                -- floor 5; off hand (4.5) at 4.8, main (9) at 5.1. spender_a's 10 is past 5 + the off hand's low step, not
                -- past 5 + the main hand's: the yes shows the main hand's gain, the off hand's still pends (Fury flicker)
                local def = fs.def(fs.new(9))
                def.resources[1].swingOff = 4.5
                boot(def)
                local R, A = I.res, I.ab.bySpell[fs.SPENDER_A]
                R.est0[1], R.lo0[1], R.hi0[1] = 5, 5, 20
                obs(Obs.Swing, 4.8, 2, 1.8, 4)
                obs(Obs.Swing, 5.1, 1, 2.6, 4)
                I.Fold(5.1, false)
                assert.are.same({ 5.1, 4.8 }, { VS.SwingPending(1), VS.SwingPending(2) })
                obs(Obs.Usable, 5.3, A, 1, 0)
                I.Fold(5.3, false)
                assert.are.same({ 0, 4.8 }, { VS.SwingPending(1), VS.SwingPending(2) })
            end
        )

        it("lifts the floor to the shown swing's low step past a yes under it, and its credit pays no more", function()
            -- floor 5, the 9-rage swing at 10: a yes at spender_a's 10, above all the pool can hold without the swing (9),
            -- shows it landed, so the floor holds its low step (5 + 8.1), not just the cost (Fury flicker: the rest of the
            -- gain was lost until the credit). A top of 20 proves nothing: tests/Forever/rage_floor_spec.lua
            local R, A = I.res, I.ab.bySpell[fs.SPENDER_A]
            R.est0[1], R.lo0[1], R.hi0[1] = 5, 5, 9
            obs(Obs.Swing, 10, 1, 2.6, 4)
            I.Fold(10, false)
            obs(Obs.Usable, 10.1, A, 1, 0)
            I.Fold(10.1, false)
            assert.are.equal(0, VS.SwingPending(1))
            within(5 + 9 * (1 - I.REGEN_SPREAD), VS.Power(fs.RAGE, 10.1).lo)
            obs(Obs.Swing, 10, 1, 0, 1) -- its credit, folded late
            I.Fold(10.47, false)
            I.Settle(10.47)
            within(5 + 9 * (1 - I.REGEN_SPREAD), VS.Power(fs.RAGE, 10.47).lo)
        end)

        it("lifts no floor past a yes the band already reached: the swing may have been avoided", function()
            -- [5, 20], est and truth 12; the main hand's swing at 10 is dodged (no rage). A yes at spender_a's 10 proves
            -- only truth >= 10, which 12 already was: the floor must not take the swing's low step (5 + 8.1 > 12)
            local R, A = I.res, I.ab.bySpell[fs.SPENDER_A]
            R.est0[1], R.lo0[1], R.hi0[1] = 12, 5, 20
            obs(Obs.Swing, 10, 1, 2.6, 4)
            I.Fold(10, false)
            obs(Obs.Usable, 10.1, A, 1, 0)
            I.Fold(10.1, false)
            I.Settle(10.1)
            assert.is_true(VS.Power(fs.RAGE, 10.1).lo <= 12)
        end)

        it("keeps a swing pending past answers under the floor (they cannot show it) to its credit", function()
            local R, A = I.res, I.ab.bySpell[fs.SPENDER_A]
            R.est0[1], R.lo0[1], R.hi0[1] = 22, 20, 30 -- spender_a's 10 is under the floor: proves nothing
            obs(Obs.Swing, 10, 1, 2.6, 4)
            obs(Obs.Usable, 10.1, A, 1, 0)
            obs(Obs.Usable, 10.3, A, 1, 0)
            I.Fold(10.3, false)
            I.Settle(10.3)
            assert.are.equal(10, VS.SwingPending(1)) -- the forecast keeps its gain
            obs(Obs.Swing, 10, 1, 0, 1) -- its credit, folded late (the wound row at the swing's time)
            I.Fold(10.47, false)
            I.Settle(10.47)
            assert.are.equal(0, VS.SwingPending(1))
        end)

        it("ends a swing pending at an answer whose cost is above the floor", function()
            local R, A = I.res, I.ab.bySpell[fs.SPENDER_A]
            R.est0[1], R.lo0[1], R.hi0[1] = 6, 5, 30 -- spender_a's 10 is above the floor: its answer shows the swing
            obs(Obs.Swing, 10, 1, 2.6, 4)
            obs(Obs.Usable, 10.1, A, 1, 0)
            I.Fold(10.1, false)
            assert.are.equal(0, VS.SwingPending(1))
        end)

        it("keeps a swing pending past an above-floor answer that sets no rung (not usable, a second cost)", function()
            local R, A = I.res, I.ab.bySpell[fs.SPENDER_A]
            R.est0[1], R.lo0[1], R.hi0[1] = 6, 5, 30 -- spender_a's 10 is above the floor
            obs(Obs.Swing, 10, 1, 2.6, 4)
            obs(Obs.Usable, 10.1, A, 0, 0) -- not usable (another requirement): no rung
            I.Fold(10.1, false)
            assert.are.equal(10, VS.SwingPending(1))
            I.ab.multiCost[A] = true -- a second power cost makes the answer ambiguous
            obs(Obs.Usable, 10.2, A, 1, 0)
            I.Fold(10.2, false)
            assert.are.equal(10, VS.SwingPending(1))
            I.ab.multiCost[A] = false
            obs(Obs.Usable, 10.3, A, 1, 0)
            I.Fold(10.3, false)
            assert.are.equal(0, VS.SwingPending(1))
        end)

        it("ends a swing pending one landing lag after it with no credit (an avoided swing)", function()
            local R, A = I.res, I.ab.bySpell[fs.SPENDER_A]
            R.est0[1], R.lo0[1], R.hi0[1] = 22, 20, 30
            obs(Obs.Swing, 10, 1, 2.6, 4)
            obs(Obs.Usable, 10.1, A, 1, 0)
            I.Fold(10.1, false)
            local lag = I.Log.LandWindow(1) -- the learned main-hand landing lag window (Rows.lua)
            I.Settle(10 + lag - 0.01)
            assert.are.equal(10, VS.SwingPending(1))
            I.Settle(10 + lag + 0.01)
            assert.are.equal(0, VS.SwingPending(1))
        end)

        it("caps the no-credit end at 1 s however wide the learned landing window grows", function()
            local R, spr = I.res, I.Log.spr[1]
            R.est0[1], R.lo0[1], R.hi0[1] = 22, 20, 30
            I.Log.spr[1] = 0.4 -- learn()'s widest spread: a 1.67 s window
            obs(Obs.Swing, 10, 1, 2.6, 4)
            I.Fold(10, false)
            I.Settle(10.99)
            assert.are.equal(10, VS.SwingPending(1))
            I.Settle(11.01)
            local pending = VS.SwingPending(1)
            I.Log.spr[1] = spr
            assert.are.equal(0, pending)
        end)

        it("never believes more than the maximum, however many swings land", function()
            for k = 1, 20 do
                obs(Obs.Swing, 5 + 2.6 * k, 1, 2.6, 1)
            end
            I.Fold(60, false)
            local r = VS.Power(fs.RAGE, 60)
            assert.are.same({ 100, 100 }, { r.est, r.hi })
            assert.is_true(r.lo <= 100)
        end)

        it("measures the swing scale only over enough steps to drown one step's lumpiness (GAP AC)", function()
            obs(Obs.Read, 10, 1, 0, I.ReadOf.Resource) -- a measuring pin
            obs(Obs.Swing, 10.5, 1, 2.6, 4) -- a swing, and a speed to calibrate against (9 / 2.6 a second)
            obs(Obs.Swing, 10.5, 1, 0, 1) -- landed: 9
            obs(Obs.Read, 11.5, 1, 9, I.ReadOf.Resource) -- one step in 1.5 s: 6/s, 1.73x the model, by its lumps alone
            I.Fold(11.5, false)
            assert.are.equal(1, I.res.scale[1]) -- not 1.22 from one interval
            for k = 1, 4 do -- the hand keeps swinging (an idle hand starts the window over)
                obs(Obs.Swing, 10.5 + 2.6 * k, 1, 2.6, 4)
                obs(Obs.Swing, 10.5 + 2.6 * k, 1, 0, 1)
            end
            I.Fold(21, false)
            local per = I.SwingPerSecond(1)
            local v = 9 + 1.2 * per * 12 -- 20% above the model for 12 s more: 13.5 s since the first pin, five steps
            obs(Obs.Read, 23.5, 1, v, I.ReadOf.Resource)
            I.Fold(23.5, false)
            obs(Obs.Read, 24, 1, v, I.ReadOf.Resource) -- the next instant's first pin closes the window at 23.5
            I.Fold(24, false)
            within(1 + I.ALPHA * (v / 45 - 1), I.res.scale[1]) -- per booked step (L1992): five landed steps of 9
        end)

        -- (L2011 (4)) the boot spread is the scale's deviation before any window: one window's ratio moves it by alpha,
        -- it does not replace it (a deviation booted at 0 left alpha x |ratio - scale|, 0.1 -> ~0.03 on the first close)
        it("keeps the boot spread's weight through the swing scale's first window", function()
            obs(Obs.Read, 10, 1, 0, I.ReadOf.Resource)
            for k = 0, 4 do
                obs(Obs.Swing, 10.5 + 2.6 * k, 1, 2.6, 4)
                obs(Obs.Swing, 10.5 + 2.6 * k, 1, 0, 1)
            end
            I.Fold(21, false)
            local v = 45 * 1.05 -- five landed steps of 9, 5% over the model
            obs(Obs.Read, 23.5, 1, v, I.ReadOf.Resource)
            I.Fold(23.5, false)
            obs(Obs.Read, 24, 1, v, I.ReadOf.Resource)
            I.Fold(24, false)
            local s = 1 + I.ALPHA * 0.05
            within(s, I.res.scale[1])
            within(I.REGEN_SPREAD + I.ALPHA * (math.abs(1.05 - s) - I.REGEN_SPREAD), I.res.spread[1])
        end)

        it(
            "learns the swing scale alike with an own gain inside one step, several pins at one instant or a crit (GAP AC)",
            function()
                local function scale(own, stack, crit)
                    local def = fs.def(fs.new(9))
                    def.resources[1].swingCrit = 7
                    boot(def)
                    obs(Obs.Read, 10, 1, 0, I.ReadOf.Resource)
                    I.Fold(10, false)
                    local truth = 0
                    for k = 1, 12 do
                        local t = 10 + 2.6 * k
                        obs(Obs.Swing, t - 1.3, 1, 2.6, 4)
                        obs(Obs.Swing, t - 1.3, 1, 0, 1)
                        I.Fold(t - 1.3, false)
                        truth = truth + 9 * 1.2 -- 20% above the model
                        if crit and k == 4 then -- a crit's exact extra, its wound row heard only after the next pin
                            truth = truth + 7
                        end
                        if own and k == 3 then
                            -- a gain the belief knows besides the swings (a hit taken, a Bloodrage-like own gain), its
                            -- amount the model's 10 where the game gave 14: no part of it is the swings'
                            I.ResourceShift(1, 10, t - 0.5, Obs.CastSuccess)
                            truth = truth + 14
                        end
                        obs(Obs.Read, t, 1, stack and truth - 3 or truth, I.ReadOf.Resource)
                        I.Fold(t, false)
                        if crit and k == 4 then
                            obs(Obs.Swing, t - 1.3, 1, 0, 3) -- the same swing's crit, folded late
                            I.Fold(t + 0.01, false)
                        end
                        if stack then -- re-estimates at the same instant, the first 3 low: the instant counts once
                            obs(Obs.Read, t, 1, truth, I.ReadOf.Resource)
                            I.Fold(t, false)
                        end
                        if I.res.scale[1] ~= 1 then
                            return I.res.scale[1] -- its first measurement
                        end
                    end
                    return I.res.scale[1]
                end
                local plain = scale(false, false)
                assert.is_true(plain > 1)
                within(plain, scale(true, false))
                within(plain, scale(false, true))
                within(plain, scale(true, true)) -- an excluded interval's instant: its re-estimate adds nothing
                within(plain, scale(false, false, true)) -- a crit's extra comes back out of the window
            end
        )

        -- (L1832 call 4, owner 2026-11-25 "guard every refund") the server refunds an avoided spender at its success,
        -- the belief at its row ~0.47 s later: an exact pin between them holds 8 rage the belief has not booked, so its
        -- interval adds nothing to the swing-scale window (Resources.lua pin, the swing branch's I.RefundPending)
        it("a pin between an avoided rage spender's cast and its row adds nothing to the swing-scale window", function()
            local def = fs.def(fs.new(9))
            def.abilities[3].refundOnAvoid = 0.8 -- spender_c: 10 rage, 8 back on an avoid
            boot(def)
            local R = I.res
            obs(Obs.Read, 10, 1, 0, I.ReadOf.Resource)
            obs(Obs.Swing, 11.3, 1, 2.6, 4)
            obs(Obs.Swing, 11.3, 1, 0, 1)
            obs(Obs.Read, 12.6, 1, 10.8, I.ReadOf.Resource) -- 20% above the model
            I.Fold(12.6, false)
            local g, d = R.swAccG[1], R.swAccT[1]
            assert.is_true(d > 0)
            obs(Obs.Swing, 13.9, 1, 2.6, 4)
            obs(Obs.Swing, 13.9, 1, 0, 1)
            obs(Obs.CastSuccess, 14.9, I.ab.bySpell[fs.SPENDER_C], 10, 1)
            obs(Obs.Read, 15.2, 1, 10.8 + 10.8 - 10 + 8, I.ReadOf.Resource) -- the server's refund in it, 0.3 s on
            I.Fold(15.2, false)
            assert.are.same({ g, d, true }, { R.swAccG[1], R.swAccT[1], R.pinSkip[1] })
        end)

        it("starts the swing-scale window over after the hand was idle past LIFT_WINDOW (GAP AC)", function()
            obs(Obs.Read, 10, 1, 0, I.ReadOf.Resource)
            obs(Obs.Swing, 10.5, 1, 2.6, 4)
            obs(Obs.Swing, 10.5, 1, 0, 1)
            obs(Obs.Read, 11.5, 1, 30, I.ReadOf.Resource) -- 30 in 1.5 s: lumpy, below the window
            I.Fold(11.5, false)
            -- 28.5 s with no swing seen: the window does not reach across (with it, 1.25x the model: scale 1.07)
            obs(Obs.Read, 40, 1, 30 + I.SwingPerSecond(1) * 28.5, I.ReadOf.Resource)
            I.Fold(40, false)
            assert.are.same({ 1, 0, 0 }, { I.res.scale[1], I.res.swAccT[1], I.res.swAccG[1] })
        end)

        -- (L1992, owner L1947 + L1969) a world whose landed swing pays exactly the model's 9: a landed swing's floor step
        -- (value x (scale - spread)) never above 9 and its top step (value x (scale + spread)) never under it, whatever
        -- else the hand did. Exact reads, so every window's gain is the truth: any lift is the scale's reference.
        describe("on a fixed-step world (L1992)", function()
            -- 40 swings 2.6 s apart from t 12.6; `avoided(k)` swings land nothing (settled as a dodge), `held(k)` ones are
            -- a swing an on-next-swing strike took (no white step) inside an interval held out by a known gain of 5. An
            -- exact read 0.1 s after each swing (the flip a swing's rage causes, before its credit's row, ~0.35 s on)
            -- and 1.3 s after it; each landed credit folds after the first read. Returns the worst floor and top factors.
            local function chain(avoided, held)
                local R, truth, worstLo, worstHi = I.res, 0, -math.huge, math.huge
                local function check()
                    local s, sp = R.scale[1], R.spread[1]
                    worstLo = math.max(worstLo, s - sp)
                    worstHi = math.min(worstHi, s + sp)
                end
                obs(Obs.Read, 10, 1, 0, I.ReadOf.Resource)
                I.Fold(10, false)
                for k = 1, 40 do
                    local t = 10 + 2.6 * k
                    obs(Obs.Swing, t, 1, 2.6, 4)
                    I.Fold(t, false)
                    local landed = not avoided(k) and not held(k)
                    if landed then
                        truth = truth + 9
                    elseif held(k) then
                        I.ResourceShift(1, 5, t, Obs.CastSuccess)
                        truth = truth + 5
                    end
                    obs(Obs.Read, t + 0.1, 1, truth, I.ReadOf.Resource)
                    I.Fold(t + 0.1, false)
                    check()
                    if landed then
                        obs(Obs.Swing, t, 1, 0, 1)
                        obs(Obs.SwingSettled, t + 0.45, 1, t, I.HitKind.WOUND)
                    elseif avoided(k) then
                        obs(Obs.SwingSettled, t + 0.45, 1, t, I.HitKind.DODGE)
                    end
                    I.Fold(t + 0.45, false)
                    check()
                    obs(Obs.Read, t + 1.3, 1, truth, I.ReadOf.Resource)
                    I.Fold(t + 1.3, false)
                    check()
                end
                assert.is_true(R.regen[1].last.modelled.t > 10, "no window closed") -- the chain measured
                return worstLo, worstHi
            end

            it("keeps the floor and top steps around the true step with a quarter of the swings avoided", function()
                local lo, hi = chain(function(k)
                    return k % 4 == 0
                end, function()
                    return false
                end)
                assert.is_true(lo <= 1 + 1e-9, ("floor factor %.4f over the true step"):format(lo))
                assert.is_true(hi >= 1 - 1e-9, ("top factor %.4f under the true step"):format(hi))
            end)

            -- (L1992 hull) a scale that reads off the declared step (source C: usable pins are bracket middles) still
            -- leaves the declared step inside the range: a landed swing's floor step at most value x 1, its top step at
            -- least value x 1, and the regen's lo / hi around the declared rate.
            local function hull(s, sp)
                local R = I.res
                R.scale[1], R.spread[1] = s, sp
                R.est0[1], R.lo0[1], R.hi0[1] = 20, 20, 20
                obs(Obs.Swing, 10.5, 1, 2.6, 4)
                obs(Obs.Swing, 10.5, 1, 0, 1)
                I.Fold(11, false)
                local v, w, per = I.SwingValue(1, 1), I.SwingWidth(1, 1), I.SwingPerSecond(1)
                local fl, fh = math.min(s - sp, 1), math.max(s + sp, 1)
                within(20 + (v - w) * fl, R.lo0[1], 1e-9)
                within(20 + (v + w) * fh, R.hi0[1], 1e-9)
                local g = VS.Regen(fs.RAGE, 11)
                within(per * fl, g.lo, 1e-9)
                within(per * fh, g.hi, 1e-9)
            end

            it("keeps a landed swing's floor step at most the declared step when the scale reads high", function()
                hull(1.2, 0.05)
            end)

            it("keeps a landed swing's top step at least the declared step when the scale reads low", function()
                hull(0.8, 0.05)
            end)

            it("books a landed step whose row is heard after the pin into the window that holds its swing", function()
                local R = I.res
                obs(Obs.Read, 10, 1, 0, I.ReadOf.Resource)
                obs(Obs.Swing, 10.5, 1, 2.6, 4)
                obs(Obs.Read, 10.6, 1, 9, I.ReadOf.Resource) -- the flip its rage caused, before its row
                I.Fold(10.6, false)
                assert.are.same({ 0, 9 }, { R.swAccV[1], R.swAccG[1] })
                obs(Obs.Swing, 10.5, 1, 0, 1)
                I.Fold(11, false)
                assert.are.equal(9, R.swAccV[1])
            end)

            it("books an assumed share and its confirmation's rest: one whole step", function()
                local R = I.res
                obs(Obs.Read, 10, 1, 0, I.ReadOf.Resource)
                obs(Obs.Swing, 10.5, 1, 2.6, 4)
                obs(Obs.Swing, 10.5, 1, 2, 5) -- record 2 assumed at the hit rate's share
                obs(Obs.Swing, 10.5, 1, 2, 7) -- and confirmed
                obs(Obs.Read, 11, 1, 9, I.ReadOf.Resource)
                I.Fold(11, false)
                within(9, R.swAccV[1], 1e-9)
            end)

            it("closes no window while a swing inside it has no outcome yet", function()
                local R = I.res
                obs(Obs.Read, 10, 1, 0, I.ReadOf.Resource)
                I.Fold(10, false)
                for k = 1, 5 do
                    local t = 10 + 2.6 * k
                    obs(Obs.Swing, t, 1, 2.6, 4)
                    obs(Obs.Swing, t, 1, 0, 1)
                end
                obs(Obs.Swing, 25.6, 1, 2.6, 4) -- a sixth swing, its row still out at the next two pins
                obs(Obs.Read, 25.7, 1, 6 * 10.8, I.ReadOf.Resource) -- 20% over the model
                I.Fold(25.7, false)
                obs(Obs.Read, 26, 1, 6 * 10.8, I.ReadOf.Resource)
                I.Fold(26, false)
                assert.are.equal(1, R.scale[1]) -- the window ends at 25.7 and holds the sixth swing: no close
                obs(Obs.Swing, 25.6, 1, 0, 1)
                I.Fold(26.1, false)
                obs(Obs.Read, 26.5, 1, 6 * 10.8, I.ReadOf.Resource)
                I.Fold(26.5, false)
                within(1 + I.ALPHA * (6 * 10.8 / 54 - 1), R.scale[1]) -- six booked steps of 9, the truth's 10.8 each
            end)

            it("drops the window and holds the open interval out when a credit is taken back", function()
                local R = I.res
                obs(Obs.Read, 10, 1, 0, I.ReadOf.Resource)
                obs(Obs.Swing, 10.5, 1, 2.6, 4)
                obs(Obs.Swing, 10.5, 1, 1, 1) -- record 1 credited
                obs(Obs.Read, 11, 1, 9, I.ReadOf.Resource)
                I.Fold(11, false)
                assert.is_true(R.swAccT[1] > 0)
                obs(Obs.Swing, 11.2, 1, 1, 6) -- taken back
                I.Fold(11.2, false)
                assert.are.same({ 0, 0, 0, true }, { R.swAccG[1], R.swAccT[1], R.swAccV[1], R.pinOwn[1] })
            end)

            it(
                "keeps them there when the swings an on-next-swing strike took are held out with a known gain",
                function()
                    local lo, hi = chain(function()
                        return false
                    end, function(k)
                        return k % 3 == 0
                    end)
                    assert.is_true(lo <= 1 + 1e-9, ("floor factor %.4f over the true step"):format(lo))
                    assert.is_true(hi >= 1 - 1e-9, ("top factor %.4f under the true step"):format(hi))
                end
            )
        end)

        -- L2379 (rage-batch-ruling 1, L1852 (a)): the game pays a swing's rage at PLAYER_SWING, its row comes about
        -- 0.45 s later; until then the top holds the most that swing may have paid (I.ResourceMayGain: top only), its
        -- row takes that lift back for its own step, an avoid takes it back, and an answer that could show the swing
        -- (I.GAIN_SHOWS after it) still cuts it
        describe("a pending swing's lift in the top (L2379)", function()
            local SW = 1187.52 -- a swing time on the harness's clock (float ages as the loop's)

            local function pinned(def)
                boot(def or fs.def(fs.new(9)))
                local R = I.res
                R.scale[1], R.spread[1] = 1, 0.1
                R.est0[1], R.lo0[1], R.hi0[1] = 5, 5, 5 -- the top a short answer's pin from before the swing
                obs(Obs.Swing, SW, 1, 2.6, 4)
                I.Fold(SW, false)
                return R
            end

            it("lifts the top by the swing's high step at the swing; lo and est stay", function()
                local R = pinned()
                within(5, R.lo0[1])
                within(5, R.est0[1])
                within(5 + 9 * 1.1, R.hi0[1])
            end)

            it("holds the truth through a landed row: the row's step replaces the lift, never adds to it", function()
                local R = pinned()
                obs(Obs.Swing, SW, 1, 2.6, 1)
                I.Fold(SW + 0.45, false)
                within(5 + 9 * 0.9, R.lo0[1])
                within(5 + 9, R.est0[1])
                within(5 + 9 * 1.1, R.hi0[1]) -- one high step, not two
            end)

            it("lifts by the crit and its possible proc too; a critical row ends at the old row's top", function()
                local def = fs.def(fs.new(9))
                def.resources[1].swingCrit, def.resources[1].swingCritMay = 7, 3
                local R = pinned(def)
                within(5 + 9 * 1.1 + 7 + 3, R.hi0[1])
                obs(Obs.Swing, SW, 1, 2.6, 1)
                obs(Obs.Swing, SW, 1, 0, 3)
                I.Fold(SW + 0.45, false)
                within(5 + 9 * 1.1 + 7 + 3, R.hi0[1])
            end)

            it("lifts by a proc's width (swingWidth); a plain row keeps the step without the crit's part", function()
                local def = fs.def(fs.new(9))
                def.resources[1].swingWidth, def.resources[1].swingCrit = 2, 7
                local R = pinned(def)
                within(5 + 11 * 1.1 + 7, R.hi0[1])
                obs(Obs.Swing, SW, 1, 2.6, 1)
                I.Fold(SW + 0.45, false)
                within(5 + 11 * 1.1, R.hi0[1])
                within(5 + 7 * 0.9, R.lo0[1])
            end)

            it("takes the lift back when the swing settles as avoided", function()
                local R = pinned()
                obs(Obs.SwingSettled, SW + 0.45, 1, SW, I.HitKind.DODGE)
                I.Fold(SW + 0.45, false)
                within(5, R.hi0[1])
                within(5, R.est0[1])
                within(5, R.lo0[1])
            end)

            it("keeps the lift from a short answer inside I.GAIN_SHOWS after the swing", function()
                local R = pinned()
                obs(Obs.Usable, SW + 0.04, I.ab.bySpell[fs.SPENDER_A], 0, 1) -- short of 10: read before it showed
                I.Fold(SW + 0.04, false)
                within(5 + 9 * 1.1, R.hi0[1])
            end)

            -- (L2379 round 3) inside that window the answer withholds only the top's cut: est and lo take it, it stays
            -- the ability's short answer (a yes at its cost after it is the crossing pin) and it is heard for an older
            -- swing already showing (I.Missed); a non-swing slot's window keeps the answer out (now_spec MAY-HI rows)
            it(
                "keeps only the top from a short answer inside I.GAIN_SHOWS: est and lo take it, a yes then pins",
                function()
                    boot(fs.def(fs.new(9)))
                    local R, A = I.res, I.ab.bySpell[fs.SPENDER_A]
                    R.scale[1], R.spread[1] = 1, 0.1
                    R.est0[1], R.lo0[1], R.hi0[1] = 12, 5, 12
                    obs(Obs.Swing, SW, 1, 2.6, 4)
                    obs(Obs.Usable, SW + 0.04, A, 0, 1) -- short of 10: read before the swing showed
                    I.Fold(SW + 0.04, false)
                    within(12 + 9 * 1.1, R.hi0[1])
                    within(10 - I.EPS, R.est0[1])
                    within(5, R.lo0[1])
                    obs(Obs.Usable, SW + 0.2, A, 1, 0) -- usable at the same cost: it crossed at the swing
                    I.Fold(SW + 0.2, false)
                    within(SW + 0.2, R.pinT[1]) -- the crossing pin (was: a rung, no pin)
                    within(10, R.lo0[1])
                end
            )

            it("hears a short answer inside one hand's window for the other hand's showing swing", function()
                local def = fs.def(fs.new(9))
                def.resources[1].swingOff = 4.5
                boot(def)
                local R = I.res
                R.scale[1], R.spread[1] = 1, 0.1
                R.est0[1], R.lo0[1], R.hi0[1] = 8, 8, 8
                obs(Obs.Swing, SW - 0.13, 2, 1.8, 4) -- the off hand's swing: shows by the answer
                obs(Obs.Swing, SW, 1, 2.6, 4) -- the main hand's: not yet
                obs(Obs.Usable, SW + 0.006, I.ab.bySpell[fs.SPENDER_A], 0, 1) -- short of 10
                I.Fold(SW + 0.006, false)
                assert.is_true(I.Missed(2, SW - 0.13)) -- 8 + the off hand's low step would have reached 10
                assert.is_false(I.Missed(1, SW))
                within(8 + 4.5 * 1.1 + 9 * 1.1, R.hi0[1]) -- both lifts stay in the top
            end)

            it("takes the lift back on an avoid after a short answer inside I.GAIN_SHOWS", function()
                local R = pinned()
                obs(Obs.Usable, SW + 0.04, I.ab.bySpell[fs.SPENDER_A], 0, 1)
                obs(Obs.SwingSettled, SW + 0.45, 1, SW, I.HitKind.DODGE)
                I.Fold(SW + 0.45, false)
                within(5, R.hi0[1]) -- the answer set no fact on the top: the lift was the swing's alone
            end)

            -- the crossing pin's top (c + one hand's top step, L2216) with both hands' swings between a short answer
            -- and the yes: the pool may hold both steps over the cost
            it("holds the truth with both hands' swings between a short answer and the yes", function()
                local def = fs.def(fs.new(9))
                def.resources[1].swingOff = 4.5
                boot(def)
                local R, A = I.res, I.ab.bySpell[fs.SPENDER_A]
                R.scale[1], R.spread[1] = 1, 0.1
                R.est0[1], R.lo0[1], R.hi0[1] = 8, 8, 30
                obs(Obs.Usable, SW - 0.3, A, 0, 1) -- short of 10: the truth 9.99 at most
                obs(Obs.Swing, SW - 0.1, 2, 1.8, 4)
                obs(Obs.Swing, SW, 1, 2.6, 4)
                obs(Obs.Usable, SW + 0.2, A, 1, 0) -- usable: both landed plain, the truth in [8, 9.99] + 4.5 + 9
                I.Fold(SW + 0.2, false)
                local low, top = 8 + 4.5 + 9, 10 - I.EPS + 4.5 + 9
                assert.is_true(R.hi0[1] >= top, ("hi %.3f, truth up to %.3f"):format(R.hi0[1], top))
                obs(Obs.Swing, SW - 0.1, 2, 1.8, 1)
                obs(Obs.Swing, SW, 1, 2.6, 1)
                I.Fold(SW + 0.5, false)
                assert.is_true(R.hi0[1] >= top, ("rows: hi %.3f, truth up to %.3f"):format(R.hi0[1], top))
                assert.is_true(R.lo0[1] <= low, ("rows: lo %.3f, truth from %.3f"):format(R.lo0[1], low))
            end)

            it("lets a short answer I.GAIN_SHOWS or more after the swing cut the top", function()
                for _, age in ipairs({ I.GAIN_SHOWS, 0.2 }) do
                    local R = pinned()
                    obs(Obs.Usable, SW + age, I.ab.bySpell[fs.SPENDER_A], 0, 1) -- short of 10, the swing showing
                    I.Fold(SW + age, false)
                    assert.is_true(R.hi0[1] < 10, ("age %.2f: hi %.3f"):format(age, R.hi0[1]))
                    -- and that fact holds the swing: an avoid after it takes nothing back
                    local hi = R.hi0[1]
                    obs(Obs.SwingSettled, SW + 0.45, 1, SW, I.HitKind.DODGE)
                    I.Fold(SW + 0.45, false)
                    within(hi, R.hi0[1])
                end
            end)

            -- an on-next-swing strike (spender_b, 15) replaces its main-hand swing: no white rage, so no lift stays,
            -- whichever of the swing and the strike's success comes first in its frame
            it("leaves no lift for a main-hand swing an on-next-swing strike replaced", function()
                local function strike(swingAt, castAt)
                    boot(fs.def(fs.new(9)))
                    local R = I.res
                    R.scale[1], R.spread[1] = 1, 0.1
                    R.est0[1], R.lo0[1], R.hi0[1] = 20, 20, 20
                    local evs = {}
                    if swingAt then
                        evs[#evs + 1] = { swingAt, Obs.Swing, 1, 2.6, 4 }
                    end
                    evs[#evs + 1] = { castAt, Obs.CastSuccess, I.ab.bySpell[fs.SPENDER_B] }
                    table.sort(evs, function(a, b)
                        return a[1] < b[1]
                    end)
                    for _, e in ipairs(evs) do
                        obs(e[2], e[1], e[3], e[4], e[5])
                    end
                    I.Fold(SW + 0.1, false)
                    return R.hi0[1]
                end
                local none = strike(nil, SW)
                within(none, strike(SW, SW))
                within(none, strike(SW, SW + 0.01)) -- the swing first
                within(none, strike(SW + 0.01, SW)) -- the success first (Events/Rows.lua's strike wait)
            end)

            -- (L2379 round 4, rage-forecast-ruling-2 I1) a top clamp that is no fact about the time after the swing
            -- (I.Refund's short-answer top, a band stamped before it, the max) leaves in the top the lift its row or
            -- avoid still takes back, else that take-back cuts it a second time and the top ends under the truth
            describe("a clamp with no fact after the swing", function()
                local TOP -- a short answer of 10's top (slot())
                local function slot(e, l, h)
                    boot(fs.def(fs.new(9)))
                    local R = I.res
                    R.scale[1], R.spread[1] = 1, 0.1
                    R.est0[1], R.lo0[1], R.hi0[1] = e, l, h
                    TOP = 10 - I.EPS
                    return R
                end
                local function short(t, spell) -- short of the spell's cost (spender_a 10, spender_b 15)
                    obs(Obs.Usable, t, I.ab.bySpell[spell or fs.SPENDER_A], 0, 1)
                    I.Fold(t, false)
                end
                local function swing(c, t)
                    obs(Obs.Swing, SW, 1, 2.6, c)
                    I.Fold(t or SW, false)
                end
                local function avoid(t)
                    obs(Obs.SwingSettled, t, 1, SW, I.HitKind.DODGE)
                    I.Fold(t, false)
                end
                local function atLeast(want, got, what)
                    assert.is_true(got >= want - 1e-6, ("%s %.3f, want at least %.3f"):format(what, got, want))
                end
                local function atMost(want, got, what)
                    assert.is_true(got <= want + 1e-6, ("%s %.3f, want at most %.3f"):format(what, got, want))
                end

                it("A: a short answer before the swing, its refund's clamp, then the landed row", function()
                    local R = slot(4, 2, 30)
                    short(SW - 0.3) -- the truth 9.99 at most, the refund below already in it
                    swing(4)
                    I.Refund(1, 3, SW + 0.2)
                    atLeast(TOP + 9 * 1.1, R.hi0[1], "refund: hi") -- the swing may have paid its top step
                    within(7, R.est0[1]) -- est and lo as before the lift (base: 4 + 3, 2 + 3)
                    within(5, R.lo0[1])
                    swing(1, SW + 0.45)
                    atLeast(TOP + 9, R.hi0[1], "row: hi")
                end)

                it(
                    "A, held: a fact after the swing, then a lower short top from before it clamps at the refund",
                    function()
                        local R = slot(4, 2, 30)
                        short(SW - 0.3) -- 9.99: the lowest top since the cast
                        swing(4)
                        short(SW + 0.2, fs.SPENDER_B) -- 14.99, the swing showing: a fact after it
                        I.Refund(1, 3, SW + 0.3) -- clamps to 9.99, which predates the swing
                        swing(1, SW + 0.45)
                        atLeast(15 - I.EPS, R.hi0[1], "row: hi") -- the truth up to 14.99 (9.99 + 9.9 over it)
                    end
                )

                it("B: a short answer inside the swing's window, the refund, then the landed row", function()
                    local R = slot(12, 5, 12)
                    swing(4)
                    short(SW + 0.04)
                    I.Refund(1, 3, SW + 0.2)
                    atMost(TOP, R.est0[1], "refund: est") -- as base: the short answer's top clamps est
                    swing(1, SW + 0.45)
                    atLeast(TOP + 9 * 1.1, R.hi0[1], "row: hi")
                end)

                it("B for lo: lo under the short answer's top after the refund and after the swing's avoid", function()
                    local R = slot(12, 8.5, 12)
                    swing(4)
                    short(SW + 0.04)
                    I.Refund(1, 3, SW + 0.2)
                    atMost(TOP, R.lo0[1], "refund: lo")
                    avoid(SW + 0.45)
                    atMost(TOP, R.lo0[1], "avoid: lo")
                end)

                it("the max: a gain clipped at the max took the lift's headroom; the avoid leaves the max", function()
                    local R = slot(80, 70, 95)
                    swing(4) -- lifts 5, to the max
                    I.ResourceShift(1, 10, SW + 0.1, Obs.CastSuccess) -- 95 + 10: the truth may be 100
                    avoid(SW + 0.45)
                    atLeast(100, R.hi0[1], "avoid: hi")
                end)

                it("the max, then a spend: the clipped gain's headroom stays the gain's", function()
                    local R = slot(80, 70, 95)
                    swing(4)
                    I.ResourceShift(1, 10, SW + 0.1, Obs.CastSuccess)
                    I.ResourceShift(1, -3, SW + 0.2, Obs.CastSuccess) -- the truth up to 97
                    avoid(SW + 0.45)
                    atLeast(97, R.hi0[1], "avoid: hi")
                end)

                it("guard: a lift into the max with no gain comes back out at the avoid", function()
                    local R = slot(80, 70, 95)
                    swing(4)
                    within(100, R.hi0[1])
                    avoid(SW + 0.45)
                    within(95, R.hi0[1])
                end)

                -- a live band (bandT the stamp, as the source writes it), applied at t
                local function band(stamp, t, lo, hi)
                    I.bandT[1], I.bandShows[1] = stamp, 1 / 6
                    S.Direct(Obs.Band, t, 1, lo, hi)
                    I.Fold(t, false)
                end

                it("a wide band stamped before the swing, re-asserted at its drain, then the landed row", function()
                    local R = slot(22, 20, 40)
                    band(SW - 0.2, SW - 0.15, 20, 30) -- the truth in [20, 30)
                    swing(4)
                    band(SW - 0.2, SW + 0.02, 20, 30) -- the same stamp: no news on the swing
                    atLeast(30 - I.EPS + 9 * 1.1, R.hi0[1], "re-assert: hi")
                    swing(1, SW + 0.45)
                    atLeast(30 - I.EPS + 9, R.hi0[1], "row: hi")
                end)

                it(
                    "a disjoint band stamped before the swing raises the top: the swing's avoid leaves the band's",
                    function()
                        local R = slot(22, 20, 25)
                        swing(4)
                        band(SW - 0.1, SW + 0.02, 40, 50) -- over the whole range: the truth in [40, 50) before the swing
                        atLeast(50 - I.EPS + 9 * 1.1, R.hi0[1], "band: hi")
                        avoid(SW + 0.45)
                        atLeast(50 - I.EPS, R.hi0[1], "avoid: hi")
                    end
                )

                it("guard: a wide band stamped after the swing holds it: the lift is not added on top", function()
                    local R = slot(22, 20, 40)
                    band(SW - 0.2, SW - 0.15, 20, 30)
                    swing(4)
                    band(SW + 0.15, SW + 0.2, 29, 39) -- the swing showing: [29, 39)
                    atMost(39, R.hi0[1], "band: hi")
                    swing(1, SW + 0.45)
                    atMost(39, R.hi0[1], "row: hi")
                end)

                it("an exact band stamped before the swing, re-asserted at its drain, then the landed row", function()
                    local R = slot(22, 20, 40)
                    band(SW - 0.2, SW - 0.15, 25, 25) -- an exact read: 25
                    swing(4)
                    band(SW - 0.2, SW + 0.02, 25, 25)
                    swing(1, SW + 0.45)
                    atLeast(25 + 9, R.hi0[1], "row: hi")
                end)

                it("guard: a short answer I.GAIN_SHOWS or more after the swing, then a refund: hi as base", function()
                    local R = slot(4, 2, 30)
                    swing(4)
                    short(SW + 0.2) -- the swing showing: 9.99 holds it
                    I.Refund(1, 3, SW + 0.3)
                    within(TOP, R.hi0[1]) -- the lift that answer saw is not added back
                    within(7, R.est0[1])
                    within(5, R.lo0[1])
                end)

                it("guard: a slot no swing pays keeps the plain clamp", function()
                    local R = slot(4, 2, 30)
                    R.swing[1] = 0
                    short(SW - 0.3)
                    I.Refund(1, 3, SW + 0.2)
                    within(TOP, R.hi0[1])
                    within(7, R.est0[1])
                end)

                -- (L2379 bounded step) I.ResourceSet is a fact after the swing: its avoid takes no lift out of the set's
                -- top (red on 97e0b1a15: hi 0.10; base 10.00)
                it("a set after the swing (resetResource), then the swing's avoid: hi holds the set's top", function()
                    local R = slot(30, 20, 40)
                    swing(4)
                    I.ResourceSet(1, 0, 10, SW + 0.2, Obs.CastSuccess) -- the truth 0 .. 10 (a roll), the swing's pay gone
                    avoid(SW + 0.45)
                    atLeast(10, R.hi0[1], "avoid: hi")
                end)

                -- est 9 / lo 8.1 pin a breach that base 94854e3ac has too: the row books the swing's step into lo and est
                -- over the set, whose truth is 0 .. 10. Not wanted: the fix of that breach changes this row.
                it("guard: a set after the swing, then the landed row: est and lo as before the mark", function()
                    local R = slot(30, 20, 40)
                    swing(4)
                    I.ResourceSet(1, 0, 10, SW + 0.2, Obs.CastSuccess)
                    swing(1, SW + 0.45)
                    atLeast(10, R.hi0[1], "row: hi") -- 10.00 on 97e0b1a15 and with the mark; base 19.90
                    within(9, R.est0[1]) -- base's and 97e0b1a15's: the mark moves the top only
                    within(8.1, R.lo0[1])
                end)
            end)
        end)

        describe("a white crit (Swing c = 3 after the landed swing)", function()
            local function crits(crit)
                local def = fs.def(fs.new(9))
                def.resources[1].swingCrit = crit
                boot(def)
                I.res.scale[1] = 1.2
            end

            it("adds value x scale for a plain swing and value x scale + crit, unscaled, for a critical one", function()
                crits(7)
                obs(Obs.Swing, 5, 1, 2.6, 1)
                I.Fold(5, false)
                within(9 * 1.2, VS.Power(fs.RAGE, 5).est)
                obs(Obs.Swing, 7.6, 1, 2.6, 1)
                obs(Obs.Swing, 7.6, 1, 0, 3)
                I.Fold(7.6, false)
                local r = VS.Power(fs.RAGE, 7.6)
                within(2 * 9 * 1.2 + 7, r.est)
                within(2 * 9 * math.min(1.2 - I.REGEN_SPREAD, 1) + 7, r.lo) -- the floor's factor at most 1 (L1992 hull)
            end)

            it("loses the bonus above the cap", function()
                crits(7)
                for k = 1, 9 do
                    obs(Obs.Swing, 2.6 * k, 1, 2.6, 1) -- 9 x 10.8 = 97.2
                end
                obs(Obs.Swing, 2.6 * 9, 1, 0, 3)
                I.Fold(30, false)
                assert.are.equal(100, VS.Power(fs.RAGE, 30).est)
            end)

            it("nets a confirmed assumption's crit against a rung's lift as it nets a landed swing's", function()
                local function lifted(cs)
                    crits(7)
                    local R = I.res
                    R.liftE[1], R.liftL[1], R.liftH[1], R.liftT[1] = 20, 20, 20, 7.6 -- a rung held this swing's rage
                    for _, c in ipairs(cs) do
                        obs(Obs.Swing, 7.6, 1, 3, c) -- record 3
                    end
                    I.Fold(7.6, false)
                    return { R.est0[1], R.lo0[1] }
                end
                local landed = lifted({ 1, 3 }) -- the row alone: landed, its crit
                assert.are.same({ 0, 0 }, landed) -- the lift covered the step and the crit
                local confirmed = lifted({ 5, 7, 3 }) -- a provider's HIT: assumed, confirmed, its crit
                within(landed[1], confirmed[1])
                within(landed[2], confirmed[2])
            end)

            -- (L1969, L1992 round 4) a crit's possible proc (`critMay`: a chance under 1, the Guardian's Primal Fury at
            -- 1/2) is in the top, never in the floor or the estimate: the range holds the truth either way
            it("lets the top allow a crit's possible proc (`critMay`), the floor and the estimate never", function()
                local function crit(may)
                    crits(7)
                    I.res.swingCritMay[1] = may
                    I.res.hi0[1] = 0 -- the top from 0 too (it starts at the maximum)
                    obs(Obs.Swing, 7.6, 1, 2.6, 1)
                    obs(Obs.Swing, 7.6, 1, 0, 3)
                    I.Fold(7.6, false)
                    local r = VS.Power(fs.RAGE, 7.6)
                    return r.lo, r.est, r.hi
                end
                local lo0, est0, hi0 = crit(0)
                local lo, est, hi = crit(5)
                assert.are.same({ lo0, est0 }, { lo, est })
                within(hi0 + 5, hi)
            end)

            it("changes nothing for a swing entry without `crit`", function()
                crits(nil)
                obs(Obs.Swing, 5, 1, 2.6, 1)
                obs(Obs.Swing, 5, 1, 0, 3)
                I.Fold(5, false)
                within(9 * 1.2, VS.Power(fs.RAGE, 5).est)
            end)
        end)

        -- L1456 (i): a swing entry's `width` is the half-width of its value, a random part the belief cannot see (a
        -- proc's expected gain): the floor steps without it, the top with it, the estimate on the value.
        describe("a swing value's width (swingWidth)", function()
            local function widths(main, off)
                local def = fs.def(fs.new(9))
                def.resources[1].swingWidth, def.resources[1].swingOff = main, off and 4.5 or nil
                def.resources[1].swingOffWidth = off
                boot(def)
                I.res.scale[1] = 1.2
                I.res.hi0[1] = 0 -- the top from 0 too (it starts at the maximum)
            end

            it("steps lo by (value - width) and hi by (value + width), each scaled; est by the value", function()
                widths(2, 1)
                local sp = I.res.spread[1]
                obs(Obs.Swing, 5, 1, 2.6, 1)
                I.Fold(5, false)
                local r = VS.Power(fs.RAGE, 5)
                within(9 * 1.2, r.est)
                within(7 * math.min(1.2 - sp, 1), r.lo) -- the floor's factor at most 1 (L1992 hull)
                within(11 * (1.2 + sp), r.hi)
                obs(Obs.Swing, 5.5, 2, 2.6, 1) -- the off hand: its own width
                I.Fold(5.5, false)
                r = VS.Power(fs.RAGE, 5.5)
                within((9 + 4.5) * 1.2, r.est)
                within((7 + 3.5) * math.min(1.2 - sp, 1), r.lo)
            end)

            it("lifts lo by the step without the width when a provider's assumed hit is confirmed", function()
                widths(2)
                local R, sp = I.res, I.res.spread[1]
                obs(Obs.Swing, 5, 1, 3, 5) -- record 3: assumed (est and hi only)
                I.Fold(5, false)
                assert.are.equal(0, R.lo0[1])
                obs(Obs.Swing, 5, 1, 3, 7) -- its row
                I.Fold(5.1, false)
                within(7 * math.min(1.2 - sp, 1), R.lo0[1])
                within(9 * 1.2, R.est0[1])
            end)

            it("judges a landed swing missed only by a short answer under the floor without the width", function()
                local function missed(w)
                    widths(w)
                    local R = I.res
                    R.scale[1] = 1
                    R.est0[1], R.lo0[1], R.hi0[1] = 5, 5, 5
                    obs(Obs.Swing, 10, 1, 2.6, 4) -- the swing: its floor before, 5
                    obs(Obs.Usable, 10.5, I.ab.bySpell[fs.SPENDER_A], 0, 1) -- short of 10, once the swing shows
                    I.Fold(10.5, false)
                    return I.Missed(1, 10)
                end
                assert.is_true(missed(nil)) -- 5 + 9 x 0.98 > 10: a landed swing would have made it usable
                assert.is_false(missed(4)) -- 5 + 5 x 0.98 < 10: a landed swing without the proc stays short
            end)

            it("judges a yes a hand's gain only past the other hand's step with its proc", function()
                -- floor 6; main 9 +-2 at 5.1, off 4.5 +-1 at 4.8, both pending. A yes at spender_a's 10 is past 6 + the
                -- off hand's proc-free step (3.5) but not past 6 + its step with the proc (5.5): the off hand alone may
                -- have paid it (main avoided), so no hand's low step lifts the floor (L1456 i, review I2)
                widths(2, 1)
                local R, A = I.res, I.ab.bySpell[fs.SPENDER_A]
                R.scale[1] = 1
                R.est0[1], R.lo0[1], R.hi0[1] = 6, 6, 30
                obs(Obs.Swing, 4.8, 2, 1.8, 4)
                obs(Obs.Swing, 5.1, 1, 2.6, 4)
                I.Fold(5.1, false)
                obs(Obs.Usable, 5.3, A, 1, 0)
                I.Fold(5.3, false)
                assert.is_true(R.lo0[1] <= 10 + I.EPS, "lo " .. R.lo0[1]) -- the rung, not 6 + 7 x 0.98
            end)

            -- L2019 (6), review m1: "what the other hand alone may have paid" is an upper bound: the top factor, its
            -- crit and the crit's possible proc, never the floor factor
            it(
                "bounds the other hand's pay by its top step (top factor, crit, critMay) before a yes shows a hand",
                function()
                    -- floor 4, spread 0.1: the off hand (4.5 +- 1) alone may have paid 5.5 x 1.1 = 6.05, so a yes at 10 (6
                    -- over the floor) does not show the main hand (its low step 7 x 0.9 would lift lo to 10.3)
                    widths(2, 1)
                    local R, A = I.res, I.ab.bySpell[fs.SPENDER_A]
                    R.scale[1], R.spread[1] = 1, 0.1
                    R.est0[1], R.lo0[1], R.hi0[1] = 4, 4, 30
                    obs(Obs.Swing, 4.8, 2, 1.8, 4)
                    obs(Obs.Swing, 5.1, 1, 2.6, 4)
                    I.Fold(5.1, false)
                    obs(Obs.Usable, 5.3, A, 1, 0)
                    I.Fold(5.3, false)
                    assert.is_true(R.lo0[1] <= 10 + I.EPS, "lo " .. R.lo0[1]) -- the rung, not 4 + 7 x 0.9
                end
            )

            it("counts the other hand's crit and its possible proc in what it alone may have paid", function()
                -- no spread; off hand 4.5 +- 1, crit 4.5, critMay 2: alone up to 5.5 + 6.5 = 12 over the floor 4, so
                -- a yes at 10 (6 over it) shows no main-hand swing: lo is the rung 10, not 4 + 7
                local def = fs.def(fs.new(9))
                local d = def.resources[1]
                d.swingWidth, d.swingOff, d.swingOffWidth, d.swingOffCrit, d.swingOffCritMay = 2, 4.5, 1, 4.5, 2
                boot(def)
                local R, A = I.res, I.ab.bySpell[fs.SPENDER_A]
                R.scale[1], R.spread[1] = 1, 0
                R.est0[1], R.lo0[1], R.hi0[1] = 4, 4, 40
                obs(Obs.Swing, 4.8, 2, 1.8, 4)
                obs(Obs.Swing, 5.1, 1, 2.6, 4)
                I.Fold(5.1, false)
                obs(Obs.Usable, 5.3, A, 1, 0)
                I.Fold(5.3, false)
                assert.is_true(R.lo0[1] <= 10 + I.EPS, "lo " .. R.lo0[1])
            end)

            -- the top holds the most that one swing may have paid (its width; L1969, L1992 round 4), the midpoint
            -- stays on the value step
            it("pins a swing's crossing to one value step, measured at its midpoint: no width (review M1)", function()
                widths(2)
                local R, A = I.res, I.ab.bySpell[fs.SPENDER_A]
                R.scale[1] = 1
                R.est0[1], R.lo0[1], R.hi0[1] = 5, 5, 20
                obs(Obs.Usable, 10, A, 0, 1) -- short of 10
                I.Fold(10, false)
                obs(Obs.Usable, 11, A, 1, 0) -- usable at the same cost, no gain of ours: a swing crossed it
                I.Fold(11, false)
                local fh = 1 + R.spread[1]
                local step = 9 * fh
                within(10, R.lo0[1])
                within(10 + (9 + 2) * fh, R.hi0[1])
                within(10 + step / 2, R.pinV[1])
            end)

            -- (L1969, L1992 round 4) the swing that crossed is not heard yet: it may have been a crit with its proc, so
            -- the top allows the largest hand's whole possible step; the floor, the estimate and the midpoint (the
            -- scale's measurement) stay on the value step
            it("lets a crossing pin's top hold the width, crit and crit proc, nothing else", function()
                local function cross(crit, may)
                    widths(2, 1)
                    local R, A = I.res, I.ab.bySpell[fs.SPENDER_A]
                    R.swingCrit[1], R.swingCritMay[1], R.swingOffCrit[1] = crit, may, 3
                    R.scale[1] = 1
                    R.est0[1], R.lo0[1], R.hi0[1] = 5, 5, 20
                    obs(Obs.Usable, 10, A, 0, 1) -- short of 10
                    I.Fold(10, false)
                    obs(Obs.Usable, 11, A, 1, 0)
                    I.Fold(11, false)
                    return R.lo0[1], R.est0[1], R.pinV[1], R.hi0[1]
                end
                local lo0, est0, v0, hi0 = cross(0, 0)
                local lo, est, v, hi = cross(7, 5)
                assert.are.same({ lo0, est0, v0 }, { lo, est, v })
                local fh = 1 + I.res.spread[1]
                within(10 + (9 + 2) * fh, hi0)
                within(10 + (9 + 2) * fh + 7 + 5, hi) -- the main hand's, over the off hand's (4.5 + 1) x fh + 3
            end)

            it("changes nothing for a swing entry without `width`", function()
                widths(nil)
                obs(Obs.Swing, 5, 1, 2.6, 1)
                I.Fold(5, false)
                local r = VS.Power(fs.RAGE, 5)
                within(9 * math.min(1.2 - I.res.spread[1], 1), r.lo)
                within(9 * (1.2 + I.res.spread[1]), r.hi)
            end)
        end)

        it("pays nothing for a swing that did not land (PLAYER_SWING, c = 4), and models the hit rate", function()
            obs(Obs.Swing, 5, 1, 2.6, 4)
            I.Fold(5, false)
            assert.are.equal(0, VS.Power(fs.RAGE, 5).est)
            within(9 / 2.6 * 0.9, I.SwingPerSecond(1))
            for k = 1, 40 do -- three of four land
                obs(Obs.Swing, 5 + 2.6 * k, 1, 2.6, 4)
                if k % 4 ~= 0 then
                    obs(Obs.Swing, 5.4 + 2.6 * k, 1, 0, 1)
                end
            end
            I.Fold(120, false)
            within(9 / 2.6 * 0.75, I.SwingPerSecond(1), 9 / 2.6 * 0.1)
        end)

        it("counts a lost close (c = 5, no record) in the hit rate at its expected share, not as an avoid", function()
            for k = 1, 40 do -- half land credited, a quarter close lost (each a landed swing), a quarter avoided
                obs(Obs.Swing, 5 + 2.6 * k, 1, 2.6, 4)
                if k % 4 == 1 then
                    obs(Obs.Swing, 6.4 + 2.6 * k, 1, 0, 5)
                elseif k % 4 ~= 0 then
                    obs(Obs.Swing, 5.4 + 2.6 * k, 1, 0, 1)
                end
            end
            I.Fold(120, false)
            -- each swing decays h by alpha, a land adds alpha and a lost close alpha x the decayed h: over 4 swings
            -- h = 0.5 + 0.25 x 0.9 h, so about 0.645 (0.63 here, mid-cycle); as avoids the lost ones would hold it at
            -- 0.5 and inflate the scale
            within(9 / 2.6 * 0.645, I.SwingPerSecond(1), 9 / 2.6 * 0.04)
        end)

        it(
            "alternates pinned (the ladder) and modelled (a swing, a cast) and keeps lo at or above what was seen",
            function()
                obs(Obs.Usable, 5, 3, 1, 0) -- spender_c (10) usable
                obs(Obs.Usable, 5, 2, 0, 1) -- spender_b (15) short
                I.Fold(5, false)
                local r = VS.Power(fs.RAGE, 5)
                assert.are.equal("pinned", r.basis)
                assert.is_true(r.lo >= 10 and r.hi < 15)
                I.ResourceShift(1, -10, 6, Obs.CastSuccess)
                r = VS.Power(fs.RAGE, 6)
                assert.are.equal("modelled", r.basis)
                assert.is_true(r.hi - r.lo <= 15)
            end
        )

        describe("a swing and our cast at the same instant (spender_a, 10)", function()
            -- 9 before (one swing at 2.4), a swing at 5 and spender_a's success at 5: 9 + 9 - 10 = 8 either way round
            local function scenario(swingFirst)
                obs(Obs.Swing, 2.4, 1, 0, 1)
                I.Fold(2.4, false)
                if swingFirst then
                    obs(Obs.Swing, 5, 1, 0, 1)
                end
                obs(Obs.CastSuccess, 5, 1) -- the rung (at least 10 at 5), then Families/Now.lua's pay
                I.Fold(5, false)
                if not swingFirst then
                    I.Settle(5.47) -- the clock moves on: the credit below folds late (lag 0.47)
                    obs(Obs.Swing, 5, 1, 0, 1) -- its wound came 0.47 s after the success: back-dated to the swing
                    I.Fold(5.47, false)
                end
                return VS.Power(fs.RAGE, 6)
            end

            it("ends at the rage of the swing credited before the spend, in both delivery orders", function()
                local a = scenario(true)
                boot(fs.def(fs.new(9)))
                local b = scenario(false)
                within(8, a.est)
                within(a.est, b.est)
                within(a.lo, b.lo) -- (hi differs only by the cap: 100 + 9.9 clamps in the first order)
                assert.is_true(b.lo <= 8) -- lo stays a floor
            end)

            it("adds a swing whose wound lands late to a short answer sampled before it", function()
                -- a short answer (spender_a, 10) at 4.9 bounds the rage before the swing at 5 (the rage taken as in at
                -- the swing: Resources.lua's owe); the wound 0.47 s later adds the swing to it
                obs(Obs.Swing, 2.4, 1, 0, 1)
                obs(Obs.Usable, 4.9, 1, 0, 1)
                obs(Obs.Swing, 5, 1, 2.6, 4)
                I.Fold(5, false)
                I.Settle(5.47)
                obs(Obs.Swing, 5, 1, 0, 1)
                I.Fold(5.47, false)
                local r = VS.Power(fs.RAGE, 6)
                within(9 + 9, r.est)
                assert.is_true(r.hi < 10 + 9 * (1 + I.REGEN_SPREAD))
            end)

            it("nets a usable answer's lift in the swing's window against its late wound", function()
                -- 9 believed (floor 8.1); the swing at 5 makes 18; spender_a (10) answers usable at 5.1, before the
                -- wound: the rung, above the estimate, shows the swing landed and lifts the floor by its low step (8.1 +
                -- 8.1), so the wound at 5.47 adds only the rest of its 9: 18, not 18 + 9
                obs(Obs.Swing, 2.4, 1, 0, 1)
                obs(Obs.Swing, 5, 1, 2.6, 4)
                obs(Obs.Usable, 5.1, 1, 1, 0)
                I.Fold(5.1, false)
                within(2 * 9 * (1 - I.REGEN_SPREAD), VS.Power(fs.RAGE, 5.1).est)
                I.Settle(5.47)
                obs(Obs.Swing, 5, 1, 0, 1)
                I.Fold(5.47, false)
                local r = VS.Power(fs.RAGE, 6)
                within(18, r.est)
                assert.is_true(r.lo <= 18)
            end)

            it(
                "gives a taken-back credit's netted lift back to the swing's next credit (L2167 repeat credit)",
                function()
                    -- as above (truth 18, lo 16.2 after the yes), but the wound at 5.47 is another row credited to this
                    -- swing (record 1, netting the lift), taken back (c = 6) when the swing's own row comes and credits
                    -- it again (record 2): that credit nets the same lift, never adds its floor step on top (base 24.3)
                    obs(Obs.Swing, 2.4, 1, 0, 1)
                    obs(Obs.Swing, 5, 1, 2.6, 4)
                    obs(Obs.Usable, 5.1, 1, 1, 0)
                    I.Fold(5.1, false)
                    I.Settle(5.47)
                    obs(Obs.Swing, 5, 1, 1, 1)
                    I.Fold(5.47, false)
                    I.Settle(5.6)
                    obs(Obs.Swing, 5.6, 1, 1, 6)
                    obs(Obs.Swing, 5, 1, 2, 1)
                    I.Fold(5.6, false)
                    local r = VS.Power(fs.RAGE, 6)
                    assert.is_true(r.lo <= 18 + 1e-6, ("lo %.2f, truth 18"):format(r.lo))
                    assert.is_true(r.hi >= 18, ("hi %.2f, truth 18"):format(r.hi))
                end
            )

            it(
                "undoes a taken-back credit's own cover, so its swing's reaction gain covers the lift (L2222)",
                function()
                    -- truth: 9, the swing at 5 lands 9 and its reaction gains 5: 23. A yes of a 21 cost at 5.1 lifts lo
                    -- past the swing's step (the pool showed the reaction's gain too). Record 1 (another row) credits the
                    -- swing, netting the lift, and is taken back; record 2 (the swing's own row) credits it again. The
                    -- reaction's gain, folded at the row, covers what the swing's step left of the lift: the swing's
                    -- own cover counts that step once, not once per credit
                    local h = fs.new(9)
                    h.Class.abilities.spender_c.spend = 21
                    boot(fs.def(h))
                    obs(Obs.Swing, 2.4, 1, 0, 1)
                    obs(Obs.Usable, 2.5, 3, 0, 1) -- short of 21 (truth 9): a finite top, so the yes is a flip
                    I.Fold(2.5, false)
                    obs(Obs.Swing, 5, 1, 2.6, 4)
                    obs(Obs.Usable, 5.1, 3, 1, 0)
                    I.Fold(5.1, false)
                    I.Settle(5.47)
                    obs(Obs.Swing, 5, 1, 1, 1)
                    I.Fold(5.47, false)
                    I.Settle(5.6)
                    obs(Obs.Swing, 5.6, 1, 1, 6)
                    obs(Obs.Swing, 5, 1, 2, 1)
                    I.Fold(5.6, false)
                    I.ResourceShift(1, 5, 5, Obs.CastSuccess, 1) -- the reaction's gain at its row (Families/Now.lua)
                    local r = VS.Power(fs.RAGE, 6)
                    assert.is_true(r.lo <= 23 + 1e-6, ("lo %.2f, truth 23"):format(r.lo))
                    assert.is_true(r.hi >= 23, ("hi %.2f, truth 23"):format(r.hi))
                    local R = I.res -- the reaction's gain covered the whole lift, the top's part too (snCH)
                    assert.are.same({ 0, 0, 0 }, { R.liftE[1], R.liftL[1], R.liftH[1] })
                end
            )

            it("gives no lift back for a record id an assumed credit reused (L2167 repeat credit)", function()
                -- record 1 credits the swing at 5 (netting the yes's lift); an assumed credit (c = 5) of a later swing
                -- reuses record 1 and is taken back (c = 6): the previous owner's netted lift stays netted
                obs(Obs.Swing, 2.4, 1, 0, 1)
                obs(Obs.Swing, 5, 1, 2.6, 4)
                obs(Obs.Usable, 5.1, 1, 1, 0)
                I.Fold(5.1, false)
                local R = I.res
                local before = R.liftL[1]
                I.Settle(5.47)
                obs(Obs.Swing, 5, 1, 1, 1)
                I.Fold(5.47, false)
                local e, l, h = R.liftE[1], R.liftL[1], R.liftH[1]
                assert.is_true(l < before, ("the credit netted no lift (%.2f -> %.2f)"):format(before, l))
                I.Settle(5.6)
                obs(Obs.Swing, 5.3, 1, 1, 5)
                obs(Obs.Swing, 5.6, 1, 1, 6)
                I.Fold(5.6, false)
                assert.are.same({ e, l, h }, { R.liftE[1], R.liftL[1], R.liftH[1] })
            end)

            it("keeps an off-hand swing's lift past a later main-hand wound (dual wield)", function()
                -- truth: 5, the off hand's swing at 4.8 makes 10, spender_a pays it at 5 (0), the main hand's at 5.1
                -- makes 9. Believed 0: the rung lifts 10; the main wound (5.57) owes nothing (after the rung), the
                -- off-hand wound (6.0) pays its 4.5 from the lift: 9, lo below it
                local def = fs.def(fs.new(9))
                def.resources[1].swingOff = 4.5
                boot(def)
                obs(Obs.Swing, 4.8, 2, 1.8, 4)
                obs(Obs.CastSuccess, 5, 1)
                obs(Obs.Swing, 5.1, 1, 2.6, 4)
                I.Fold(5.1, false)
                I.Settle(5.57)
                obs(Obs.Swing, 5.1, 1, 0, 1)
                I.Fold(5.57, false)
                I.Settle(6)
                obs(Obs.Swing, 4.8, 2, 0, 1)
                I.Fold(6, false)
                local r = VS.Power(fs.RAGE, 6)
                within(9, r.est)
                assert.is_true(r.lo <= 9)
            end)

            it("keeps lo a floor with two lifting rungs and a PLAYER_SWING between them (dual wield)", function()
                -- truth 5; the off hand's swing at 4.8 makes 14; spender_a (10) pays at 5 (4); the main hand's swing
                -- at 5.1 makes 13; spender_c (10) answers usable at 5.2; the main wound at 5.57, the off one at 6.0
                local def = fs.def(fs.new(9))
                def.resources[1].swingOff = 9
                boot(def)
                obs(Obs.Swing, 4.8, 2, 1.8, 4)
                obs(Obs.CastSuccess, 5, 1)
                obs(Obs.Swing, 5.1, 1, 2.6, 4)
                obs(Obs.Usable, 5.2, 3, 1, 0)
                I.Fold(5.2, false)
                I.Settle(5.57)
                obs(Obs.Swing, 5.1, 1, 0, 1)
                I.Fold(5.57, false)
                I.Settle(6)
                obs(Obs.Swing, 4.8, 2, 0, 1)
                I.Fold(6, false)
                local r = VS.Power(fs.RAGE, 6)
                assert.is_true(r.lo <= 13, ("lo %.2f, truth 13"):format(r.lo))
            end)

            -- L2166 (SWING-LO): a fast off hand's late row is paired with its NEXT swing (Events/Rows.lua stages it at
            -- that swing's stamp). Truth: the main hand's 9 at 1.0; the off hand's swing N at 4.8 makes 13.5;
            -- spender_a (10) answers usable at 5.0 (the rung lifts the floor over N's rage); N + 1 at 6.1 misses; N's
            -- row lands at 6.6, credited to N + 1. The floor already holds N's rage: its step covers the lift first.
            for _, assumed in ipairs({ false, true }) do
                it(
                    "keeps lo a floor when a late off-hand row is credited to the next swing after a rung"
                        .. (assumed and " (after N's assumed credit, c = 5)" or ""),
                    function()
                        local def = fs.def(fs.new(9))
                        def.resources[1].swingOff = 4.5
                        boot(def)
                        obs(Obs.Swing, 1.0, 1, 2.6, 4)
                        obs(Obs.Swing, 1.0, 1, 0, 1)
                        I.Fold(1.47, false)
                        obs(Obs.Swing, 4.8, 2, 1.3, 4)
                        obs(Obs.Usable, 5.0, 1, 1, 0)
                        I.Fold(5.0, false)
                        obs(Obs.Swing, 6.1, 2, 1.3, 4)
                        I.Fold(6.1, false)
                        if assumed then -- N's close lost: its expected share into est and hi, never lo
                            obs(Obs.Swing, 4.8, 2, 0, 5)
                            I.Fold(6.3, false)
                        end
                        I.Settle(6.6)
                        obs(Obs.Swing, 6.1, 2, 0, 1)
                        I.Fold(6.6, false)
                        local r = VS.Power(fs.RAGE, 6.6)
                        assert.is_true(r.lo <= 13.5 + 1e-6, ("lo %.2f, truth 13.5"):format(r.lo))
                        if not assumed then -- (with it, est keeps the assumption's expected share: its own rule)
                            -- est too: the rung's lift holds N's rage (a double count kept in est stops a later yes
                            -- above it from re-pinning)
                            assert.is_true(r.est <= 13.5 + 1e-6, ("est %.2f, truth 13.5"):format(r.est))
                        end
                        assert.is_true(r.hi >= 13.5, ("hi %.2f, truth 13.5"):format(r.hi)) -- the top keeps its step
                    end
                )
            end

            -- L2263 trace (CORE-D, Fury L24 fight 11 t 49.2): a flip our own gain seems to explain (crossed(): the gain
            -- since the short answer, our spend between not counted) while a swing is in flight lifts the floor to the
            -- cost over that swing's rage; its row lands after and must not pay it again. Truth: 5, short of 10; our
            -- spend -5 (0), our gain +7 (7), the main hand's swing at 4.8 makes 16; the yes at 5.0; the row at 5.3.
            it("keeps lo a floor when a swing in flight under an own-gain flip lands after it", function()
                boot(fs.def(fs.new(9)))
                local R, A = I.res, I.ab.bySpell[fs.SPENDER_A]
                R.scale[1], R.spread[1] = 1, 0.1
                R.est0[1], R.lo0[1], R.hi0[1] = 5, 5, 20
                obs(Obs.Usable, 4.0, A, 0, 1) -- short of 10
                I.Fold(4.0, false)
                I.ResourceShift(1, -5, 4.2, Obs.CastSuccess)
                I.ResourceShift(1, 7, 4.4, Obs.PlayerHit) -- 7 >= 10 - 5: the flip branch reads it as the crossing
                obs(Obs.Swing, 4.8, 1, 2.6, 4)
                I.Fold(4.8, false)
                obs(Obs.Usable, 5.0, A, 1, 0)
                I.Fold(5.0, false)
                I.Settle(5.3)
                obs(Obs.Swing, 4.8, 1, 0, 1)
                I.Fold(5.3, false)
                local r = VS.Power(fs.RAGE, 5.3)
                assert.is_true(r.lo <= 16 + 1e-6, ("lo %.2f, truth 16"):format(r.lo))
                assert.is_true(r.est <= 16 + 1e-6, ("est %.2f, truth 16"):format(r.est))
                assert.is_true(r.hi >= 16, ("hi %.2f, truth 16"):format(r.hi))
            end)

            it("credits a late row in full to the next swing when the swing before it settled as avoided", function()
                -- the branch test of the avoided-swing term: as above, but N's avoid row is heard (SwingSettled, a DODGE)
                -- before the late WOUND, so the row is N + 1's own and its whole floor step counts, nothing netted.
                -- L2168: the yes at 5.0 lifted the floor to 12.15 by reading N's pending swing as landed; N's avoid
                -- takes that lift back to the yes's own proof (10), so N + 1's step lands on 10: lo 14.05, under the
                -- truth (13.5, or 14.5 with the yes honoured; base read 16.2)
                local def = fs.def(fs.new(9))
                def.resources[1].swingOff = 4.5
                boot(def)
                obs(Obs.Swing, 1.0, 1, 2.6, 4)
                obs(Obs.Swing, 1.0, 1, 0, 1)
                I.Fold(1.47, false)
                obs(Obs.Swing, 4.8, 2, 1.3, 4)
                obs(Obs.Usable, 5.0, 1, 1, 0)
                I.Fold(5.0, false)
                obs(Obs.Swing, 6.1, 2, 1.3, 4)
                obs(Obs.SwingSettled, 6.2, 2, 4.8, I.HitKind.DODGE)
                I.Fold(6.2, false)
                local lo1 = VS.Power(fs.RAGE, 6.2).lo
                assert.is_true(lo1 <= 10 + 1e-6, ("lo %.2f after N's avoid, the yes proved 10"):format(lo1))
                I.Settle(6.6)
                obs(Obs.Swing, 6.1, 2, 0, 1)
                I.Fold(6.6, false)
                local r = VS.Power(fs.RAGE, 6.6)
                within(lo1 + 4.5 * (1 - I.REGEN_SPREAD), r.lo, 1e-3)
                assert.is_true(r.lo <= 14.5 + 1e-6, ("lo %.2f, truth 14.5"):format(r.lo))
                assert.is_true(r.hi >= 14.5, ("hi %.2f, truth 14.5"):format(r.hi))
            end)

            it("takes a lagged yes's lift back too when the swing it showed settles as avoided (L2168)", function()
                -- as above, but an exact read at 4.9 (9, before the yes) and the yes at 5.0 both fold late, at 5.2:
                -- the read's pin is stamped at the fold, so the lift's time must be the same clock, or the take-back
                -- reads that pin as a measurement since the yes and keeps the lift (base: lo 13.05)
                local def = fs.def(fs.new(9))
                def.resources[1].swingOff = 4.5
                boot(def)
                obs(Obs.Swing, 1.0, 1, 2.6, 4)
                obs(Obs.Swing, 1.0, 1, 0, 1)
                I.Fold(1.47, false)
                obs(Obs.Swing, 4.8, 2, 1.3, 4)
                I.Fold(4.8, false)
                I.Settle(5.2)
                obs(Obs.Read, 4.9, 1, 9, I.ReadOf.Resource)
                obs(Obs.Usable, 5.0, 1, 1, 0)
                I.Fold(5.2, false)
                obs(Obs.Swing, 6.1, 2, 1.3, 4)
                obs(Obs.SwingSettled, 6.2, 2, 4.8, I.HitKind.DODGE)
                I.Fold(6.2, false)
                local r = VS.Power(fs.RAGE, 6.2)
                assert.is_true(r.lo <= 10 + 1e-6, ("lo %.2f after N's avoid, the yes proved 10"):format(r.lo))
            end)

            it(
                "takes back no lift a late row already netted when the swing it showed settles avoided after (L2168)",
                function()
                    -- the other order: N + 1's row (6.6) comes before N's avoid settles (6.7), so it is read as N's and nets
                    -- the lift pool (lo stays 12.15); N's avoid then finds nothing left to take back: lo 12.15, under the
                    -- truth (13.5, or 14.5 with the yes honoured), never the lift taken out twice (10)
                    local def = fs.def(fs.new(9))
                    def.resources[1].swingOff = 4.5
                    boot(def)
                    obs(Obs.Swing, 1.0, 1, 2.6, 4)
                    obs(Obs.Swing, 1.0, 1, 0, 1)
                    I.Fold(1.47, false)
                    obs(Obs.Swing, 4.8, 2, 1.3, 4)
                    obs(Obs.Usable, 5.0, 1, 1, 0)
                    I.Fold(5.0, false)
                    obs(Obs.Swing, 6.1, 2, 1.3, 4)
                    I.Fold(6.1, false)
                    I.Settle(6.6)
                    obs(Obs.Swing, 6.1, 2, 0, 1)
                    I.Fold(6.6, false)
                    obs(Obs.SwingSettled, 6.7, 2, 4.8, I.HitKind.DODGE)
                    I.Fold(6.7, false)
                    local r = VS.Power(fs.RAGE, 6.7)
                    within((9 + 4.5) * (1 - I.REGEN_SPREAD), r.lo, 1e-3) -- 12.15: the yes's floor with N's step
                    assert.is_true(r.lo <= 13.5 + 1e-6, ("lo %.2f, truth 13.5"):format(r.lo))
                end
            )

            it("keeps a read since the yes when the swing its lift showed settles as avoided (L2168)", function()
                -- as above, but an exact read at 5.5 measures 14 after the lift: N's avoid takes nothing back from it
                local def = fs.def(fs.new(9))
                def.resources[1].swingOff = 4.5
                boot(def)
                obs(Obs.Swing, 1.0, 1, 2.6, 4)
                obs(Obs.Swing, 1.0, 1, 0, 1)
                I.Fold(1.47, false)
                obs(Obs.Swing, 4.8, 2, 1.3, 4)
                obs(Obs.Usable, 5.0, 1, 1, 0)
                I.Fold(5.0, false)
                obs(Obs.Read, 5.5, 1, 14, I.ReadOf.Resource)
                I.Fold(5.5, false)
                obs(Obs.SwingSettled, 6.2, 2, 4.8, I.HitKind.DODGE)
                I.Fold(6.2, false)
                within(14, VS.Power(fs.RAGE, 6.2).lo)
            end)

            it(
                "keeps a read after a lagged yes in the same late fold when its swing settles avoided (L2168)",
                function()
                    -- the yes (5.0) and an exact read of 14 after it (5.1) both fold at 5.2: one clock for both stamps, so
                    -- the take-back must still see the read as a measurement since the yes
                    local def = fs.def(fs.new(9))
                    def.resources[1].swingOff = 4.5
                    boot(def)
                    obs(Obs.Swing, 1.0, 1, 2.6, 4)
                    obs(Obs.Swing, 1.0, 1, 0, 1)
                    I.Fold(1.47, false)
                    obs(Obs.Swing, 4.8, 2, 1.3, 4)
                    I.Fold(4.8, false)
                    I.Settle(5.2)
                    obs(Obs.Usable, 5.0, 1, 1, 0)
                    obs(Obs.Read, 5.1, 1, 14, I.ReadOf.Resource)
                    I.Fold(5.2, false)
                    obs(Obs.SwingSettled, 6.2, 2, 4.8, I.HitKind.DODGE)
                    I.Fold(6.2, false)
                    within(14, VS.Power(fs.RAGE, 6.2).lo)
                end
            )

            it("takes a short answer in the frame of a modelled gain (an avoid's refund) as after the gain", function()
                -- 9 believed; spender_a (10) at 5 pays from a rung-lifted 10, then its avoid refunds 8 (the outcome's
                -- modelled gain) and the client answers short in that frame: the answer bounds 8, not the 0 before
                -- the refund (the client answers the frame's net: harness observer.lua M.FRAME)
                obs(Obs.Swing, 2.4, 1, 0, 1)
                obs(Obs.CastSuccess, 5, 1)
                I.Fold(5, false)
                I.ResourceShift(1, 8, 5, Obs.CastSuccess)
                obs(Obs.Usable, 5, 1, 0, 1)
                I.Fold(5, false)
                local r = VS.Power(fs.RAGE, 5)
                within(8, r.est)
                assert.is_true(r.hi < 10 and r.lo <= 8)
            end)

            it("owes nothing to a swing after the rung", function()
                obs(Obs.CastSuccess, 5, 1) -- 0 believed: the rung lifts 10, the pay takes it
                I.Fold(5, false)
                obs(Obs.Swing, 6, 1, 0, 1)
                I.Fold(6, false)
                within(9, VS.Power(fs.RAGE, 6).est)
            end)
        end)

        it("keeps basis default at rest when a rung bounds the interval without moving the estimate", function()
            obs(Obs.Usable, 5, 1, 0, 1) -- spender_a (10) short at 0 rage, out of combat
            I.Fold(5, false)
            local r = VS.Power(fs.RAGE, 5)
            assert.are.same({ 0, "default" }, { r.est, r.basis })
            assert.is_true(r.hi < 10)
        end)

        it("opens the interval down to rest at combat end", function()
            obs(Obs.Usable, 5, 3, 1, 0)
            obs(Obs.CombatEnd, 6)
            I.Fold(6, false)
            assert.are.equal(0, VS.Power(fs.RAGE, 6).lo)
        end)

        it("decays out of combat at the slot's rate down to rest, lo and hi with it, and not in combat", function()
            local def = fs.def(fs.new(9))
            def.resources[1].decay = 2
            boot(def)
            S.Direct(Obs.CombatStart, 2)
            I.Fold(2, false)
            I.ResourceShift(1, 50, 2, Obs.CastSuccess) -- est 50, lo 50, hi 100
            I.Settle(10)
            local r = VS.Power(fs.RAGE, 10)
            assert.are.same({ 50, 50, 100 }, { r.est, r.lo, r.hi }) -- no decay in combat
            S.Direct(Obs.CombatEnd, 10)
            I.Fold(10, false)
            I.Settle(15)
            r = VS.Power(fs.RAGE, 15)
            assert.are.same({ 40, 0, 90, "modelled" }, { r.est, r.lo, r.hi, r.basis }) -- 50 - 2 x 5; lo opened to rest
            I.Settle(40)
            r = VS.Power(fs.RAGE, 40)
            assert.are.same({ 0, 0, 40 }, { r.est, r.lo, r.hi }) -- est stops at rest (0) at 35; hi 100 - 2 x 30
            I.Settle(100)
            assert.are.equal(0, VS.Power(fs.RAGE, 100).hi)
            I.ResourceShift(1, 100, 100, Obs.CastSuccess)
            local t = 100
            assert.are.equal(
                0,
                alloc.bytes(function()
                    t = t + 0.01
                    I.Settle(t)
                end, 2000)
            )
            assert.is_true(VS.Power(fs.RAGE, t).est < 100)
        end)

        it("applies a declared maximum at build until a plain max read overrides it for good", function()
            local def = fs.def(fs.new(9))
            local declared = 105
            def.resources[1].max = function()
                return declared
            end
            boot(def)
            assert.are.equal(105, I.res.max[1])
            declared = 110
            S.Direct(Obs.CombatEnd, 2)
            I.Fold(2, false)
            assert.are.equal(110, I.res.max[1]) -- re-read at combat end while nothing plain was read
            S.Direct(Obs.Read, 3, 1, 120, I.ReadOf.Max)
            I.Fold(3, false)
            assert.are.equal(120, I.res.max[1])
            S.Direct(Obs.CombatEnd, 4)
            I.Fold(4, false)
            assert.are.equal(120, I.res.max[1]) -- the plain read keeps winning
        end)

        it("leaves the estimate unchanged out of combat when the slot's decay is 0", function()
            local def = fs.def(fs.new(9))
            def.resources[1].decay = function()
                return 0
            end
            boot(def)
            I.ResourceShift(1, 50, 2, Obs.CastSuccess)
            S.Direct(Obs.CombatEnd, 3)
            I.Fold(3, false)
            I.Settle(30)
            assert.are.equal(50, VS.Power(fs.RAGE, 30).est)
        end)

        it("pays nothing for an off-hand swing when only the main hand pays", function()
            obs(Obs.Swing, 5, 2, 1.8, 1)
            I.Fold(5, false)
            assert.are.equal(0, VS.Power(fs.RAGE, 5).est)
        end)

        it("pays each hand its own value when both hands pay it, and calibrates against their sum", function()
            local def = fs.def(fs.new(9))
            def.resources[1].swingOff = 4.5
            boot(def)
            obs(Obs.Swing, 5, 1, 2.6, 4) -- each hand's swing, then its landed wound
            obs(Obs.Swing, 5, 1, 0, 1)
            obs(Obs.Swing, 5.5, 2, 1.8, 4)
            obs(Obs.Swing, 5.5, 2, 0, 1)
            I.Fold(5.5, false)
            assert.are.equal(13.5, VS.Power(fs.RAGE, 6).est)
            within(9 / 2.6 + 4.5 / 1.8, I.SwingPerSecond(1))
            within(9 / 2.6 + 4.5 / 1.8, VS.Regen(fs.RAGE, 6).est)
            obs(Obs.Swing, 7.3, 2, 0, 1)
            I.Fold(7.3, false)
            assert.are.equal(18, VS.Power(fs.RAGE, 7.3).est)
        end)

        it("allocates nothing paying and projecting two hands", function()
            local def = fs.def(fs.new(9))
            def.resources[1].swingOff = 4.5
            boot(def)
            local t = 5
            local bytes = alloc.bytes(function(i)
                t = t + 0.1
                obs(Obs.Swing, t, i % 2 + 1, 2, 1)
                I.Fold(t, false)
                VS.Power(fs.RAGE, t)
                VS.Regen(fs.RAGE, t)
            end, 2000)
            assert.are.equal(0, bytes)
        end)

        it("answers an untracked power type with the unknown record", function()
            local u = VS.Power(99, 1)
            assert.are.same({ 0, "unknown" }, { u.conf, u.basis })
        end)
    end)

    describe("aura-gated regen (rage, regen_aura_a: 1 a second while its aura is up)", function()
        local REGEN_AURA_A = 3 -- the aura index

        before_each(function()
            local def = fs.def(fs.new(9))
            def.auras[REGEN_AURA_A] = { key = "regen_aura_a", id = 1021 }
            def.auraIds[REGEN_AURA_A] = { 1021 }
            def.resources[1].auraRegen = {
                { aura = "regen_aura_a", interval = 1, value = 1 },
                { aura = "not_tracked", interval = 1, value = 5 }, -- no such aura: ignored
            }
            boot(def)
            I.Fold(10, false) -- the clock starts at 10
        end)

        it("adds value at each interval after the aura's application while it is believed up", function()
            I.AuraModel(1, REGEN_AURA_A, 10, 20, 1, 10, 0) -- applied at 10, expires at 20
            I.Settle(15.5)
            assert.are.equal(5, VS.Power(fs.RAGE, 15.5).est) -- ticks at 11, 12, 13, 14, 15
            assert.are.equal(10, VS.Power(fs.RAGE, 25).est) -- projected: 16 to 20, none after the expiry
            I.Settle(25)
            local r = VS.Power(fs.RAGE, 30)
            assert.are.same({ 10, 10 }, { r.est, r.lo })
            assert.are.equal(10, I.res.pinDelta[1]) -- kept out of the next regen measurement
            assert.are.equal(1, I.res.auraRegen.n)
        end)

        it("adds nothing while the aura is down", function()
            I.Settle(20)
            assert.are.equal(0, VS.Power(fs.RAGE, 25).est)
        end)

        it("stops when the aura is believed gone early", function()
            I.AuraModel(1, REGEN_AURA_A, 10, 20, 1, 10, 0)
            I.Settle(12.5)
            I.AuraModel(1, REGEN_AURA_A, 0, 0, 0, 12.5, 0) -- gone at 12.5 (expiry 0: down)
            I.Settle(20)
            assert.are.equal(2, VS.Power(fs.RAGE, 20).est)
        end)

        -- (L2402; Protection s11 70.40) the last tick falls at the expiry: the aura is swept before the band is read
        it("keeps a held band's rise and the last tick in the top once the aura is down", function()
            I.AuraModel(1, REGEN_AURA_A, 10, 20, 1, 10, 0)
            I.bandT[1], I.bandShows[1] = 19.5, 1 / 6
            S.Direct(Obs.Band, 19.9, 1, 9, 10)
            I.Fold(19.9, false)
            I.Settle(20)
            I.AuraModel(1, REGEN_AURA_A, 0, 0, 0, 20, 0)
            I.bandT[1] = 19.95 -- a hit on us just before: 5 on 9.87
            S.Direct(Obs.Band, 20, 1, 14, 15)
            I.Fold(20, false)
            local r = VS.Power(fs.RAGE, 20)
            assert.are.same({ 10, 10 }, { r.est, r.lo })
            assert.is_true(r.hi >= 15.87 and r.hi < 16.87, r.hi)
        end)

        it("pauses the out-of-combat decay while an aura-gated entry's aura is up, resumes after it expires", function()
            local def = fs.def(fs.new(9))
            def.auras[REGEN_AURA_A] = { key = "regen_aura_a", id = 1021 }
            def.auraIds[REGEN_AURA_A] = { 1021 }
            def.resources[1].decay = 2
            def.resources[1].auraRegen = { { aura = "regen_aura_a", interval = 1, value = 1, pausesDecay = true } }
            boot(def)
            I.Fold(10, false)
            I.ResourceShift(1, 20, 10, Obs.CastSuccess) -- est 20, out of combat
            I.AuraModel(1, REGEN_AURA_A, 10, 20, 1, 10, 0) -- applied at 10, expires at 20
            I.Settle(15)
            assert.are.equal(25, VS.Power(fs.RAGE, 15).est) -- 5 ticks, no decay
            I.Settle(22)
            assert.are.equal(26, VS.Power(fs.RAGE, 22).est) -- 5 more ticks, then 2 s x 2/s after the expiry
        end)

        it("does not pause the decay for an aura entry without `pausesDecay`", function()
            local def = fs.def(fs.new(9))
            def.auras[REGEN_AURA_A] = { key = "regen_aura_a", id = 1021 }
            def.auraIds[REGEN_AURA_A] = { 1021 }
            def.resources[1].decay = 2
            def.resources[1].auraRegen = { { aura = "regen_aura_a", interval = 1, value = 1 } }
            boot(def)
            I.Fold(10, false)
            I.ResourceShift(1, 20, 10, Obs.CastSuccess) -- est 20, out of combat
            I.AuraModel(1, REGEN_AURA_A, 10, 20, 1, 10, 0) -- applied at 10, expires at 20
            I.Settle(15)
            assert.are.equal(15, VS.Power(fs.RAGE, 15).est) -- 5 ticks and 5 s x 2/s of decay
        end)

        it("lands the tick at the expiry: a 10 s aura ticking 1 a second lands 10", function()
            I.AuraModel(1, REGEN_AURA_A, 10, 20, 1, 10, 0) -- applied at 10, expires at 20
            assert.are.equal(5, VS.Power(fs.RAGE, 15).est) -- (10, 15]: 11 to 15
            assert.are.equal(10, VS.Power(fs.RAGE, 20).est) -- (10, 20]: 11 to 20, the expiry's tick too
            assert.are.equal(10, VS.Power(fs.RAGE, 30).est) -- (10, 30]: nothing after it
        end)

        it("leaves decay at the full rate when the tick aura is down or already expired", function()
            local def = fs.def(fs.new(9))
            def.auras[REGEN_AURA_A] = { key = "regen_aura_a", id = 1021 }
            def.auraIds[REGEN_AURA_A] = { 1021 }
            def.resources[1].decay = 2
            def.resources[1].auraRegen = { { aura = "regen_aura_a", interval = 1, value = 1 } }
            boot(def)
            I.Fold(10, false)
            I.ResourceShift(1, 50, 10, Obs.CastSuccess) -- est 50, out of combat, aura never applied
            I.Settle(15)
            assert.are.equal(40, VS.Power(fs.RAGE, 15).est) -- 2/s x 5
            I.AuraModel(1, REGEN_AURA_A, 5, 12, 1, 15, 0) -- applied at 5, expired at 12, before this advance
            I.Settle(20)
            assert.are.equal(30, VS.Power(fs.RAGE, 20).est) -- still 2/s x 5
        end)

        it("credits a plain periodic entry only in combat, from the combat start, and only with its talent", function()
            local def = fs.def(fs.new(9))
            def.resources[1].auraRegen = { { talent = "talent_a", interval = 3, value = 1 } }
            boot(def)
            I.Fold(10, false)
            I.Settle(20)
            assert.are.equal(0, VS.Power(fs.RAGE, 20).est) -- out of combat
            S.Direct(Obs.CombatStart, 21)
            I.Fold(21, false)
            I.Settle(28)
            assert.are.equal(0, VS.Power(fs.RAGE, 28).est) -- in combat, but the talent is not taken
            I.SetTalentRank(1, 1)
            I.Settle(31)
            assert.are.equal(1, VS.Power(fs.RAGE, 31).est) -- the tick at 30 (combat start 21 + 3 x 3)
            assert.are.equal(2, VS.Power(fs.RAGE, 33.5).est) -- projected: 33
            S.Direct(Obs.CombatEnd, 34)
            I.Fold(34, false)
            I.Settle(40)
            assert.are.equal(2, VS.Power(fs.RAGE, 40).est) -- 33 was the last tick
            S.Direct(Obs.CombatStart, 50)
            I.Fold(50, false)
            local t = 50
            assert.are.equal(
                0,
                alloc.bytes(function()
                    t = t + 0.1
                    I.Settle(t)
                    VS.Power(fs.RAGE, t + 0.5)
                end, 2000)
            )
        end)

        it("credits a plain periodic entry after a build in combat, from the build", function()
            local def = fs.def(fs.new(9))
            def.resources[1].auraRegen = { { interval = 3, value = 1 } }
            boot(def)
            I.inCombat = true -- a /reload or a spec change in combat: no CombatStart comes
            I.Build(def, 10)
            I.Fold(10, false)
            I.Settle(16.5)
            assert.are.equal(2, VS.Power(fs.RAGE, 16.5).est) -- ticks at 13 and 16
        end)

        it("allocates nothing advancing or projecting through an entry", function()
            I.AuraModel(1, REGEN_AURA_A, 10, 1e9, 1, 10, 0)
            local t = 10
            local bytes = alloc.bytes(function()
                t = t + 0.1
                I.Settle(t)
                VS.Power(fs.RAGE, t + 0.5)
            end, 10000)
            assert.are.equal(0, bytes)
        end)
    end)

    describe("stepped decay (rage: 1.25 lost at the start of each 1 s window out of combat)", function()
        local REGEN_AURA_A = 3 -- the aura index

        before_each(function()
            local def = fs.def(fs.new(9))
            def.auras[REGEN_AURA_A] = { key = "regen_aura_a", id = 1021 }
            def.auraIds[REGEN_AURA_A] = { 1021 }
            def.resources[1].decay = 1.25
            def.resources[1].decayInterval = function() -- a function, as a class file's meta table declares it
                return 1
            end
            def.resources[1].auraRegen = { { aura = "regen_aura_a", interval = 1, value = 1, pausesDecay = true } }
            boot(def)
            S.Direct(Obs.CombatStart, 2)
            I.Fold(2, false)
        end)

        -- 50 rage in combat from 2; the combat ends at 10.
        local function combatEnd()
            I.ResourceShift(1, 50, 2, Obs.CastSuccess)
            I.Settle(10)
            S.Direct(Obs.CombatEnd, 10)
            I.Fold(10, false)
        end

        it("takes the first quantum at the combat end, then one at each window's start, down to rest", function()
            combatEnd()
            assert.are.equal(48.75, VS.Power(fs.RAGE, 10).est) -- at once
            I.Settle(10.5)
            assert.are.equal(48.75, VS.Power(fs.RAGE, 10.5).est)
            I.Settle(11)
            assert.are.equal(47.5, VS.Power(fs.RAGE, 11).est)
            I.Settle(12.9)
            local r = VS.Power(fs.RAGE, 12.9)
            assert.are.same({ 46.25, 0, 96.25, "modelled" }, { r.est, r.lo, r.hi, r.basis }) -- beats at 10, 11, 12
            assert.are.same({ 13, 12 }, { I.res.decayNext[1], VS.DecayAnchor(fs.RAGE) })
            I.Settle(60)
            assert.are.same({ 0, 0, 0 }, { VS.Power(fs.RAGE, 60).est, I.res.decayNext[1], VS.DecayAnchor(fs.RAGE) })
            -- the top: 50 at 49 (96.25 - 37 x 1.25), the estimate resting there; it keeps the same grid in whole quanta
            -- (50 .. 60) in the same fold, never under a stepped truth (rage-fix)
            assert.are.equal(36.25, VS.Power(fs.RAGE, 60).hi)
            assert.are.equal(11.25, VS.Power(fs.RAGE, 80).hi) -- projected ahead of the fold: 61 .. 80
            I.Settle(100)
            r = VS.Power(fs.RAGE, 100)
            assert.are.same({ 0, 0, 0 }, { r.est, r.lo, r.hi })
        end)

        -- (L2257, DRU-E seeds 2-14) the combat end's quantum is a modelled step: a live band stamped before it shows
        -- the value before it, so it is held for its delay (as after a tick), not applied over the quantum; tested on
        -- beat() itself (in the harness the fight's stop poll hid it)
        it("holds a band stamped before the combat end's quantum for its delay (L2257)", function()
            I.ResourceShift(1, 12, 2, Obs.CastSuccess)
            I.Settle(9.9)
            I.bandT[1], I.bandShows[1] = 9.85, 1 / 6 -- the truth 12.5: the bar's 12
            S.Direct(Obs.Band, 9.9, 1, 12, 13)
            I.Fold(9.9, false)
            I.Settle(10)
            S.Direct(Obs.CombatEnd, 10)
            I.Fold(10, false)
            S.Direct(Obs.Band, 10.05, 1, 12, 13) -- the same band, re-asserted inside its delay
            I.Fold(10.05, false)
            local r = VS.Power(fs.RAGE, 10.05)
            -- the truth 11.25 (12.5 less the quantum; the bar's 12 allows up to 12.99): lo at most it, hi at least it
            assert.is_true(r.lo <= 11.25 and r.hi >= 11.74 - 1e-9, r.lo .. " " .. r.hi)
        end)

        it("lands regen_aura_a's tenth tick at its expiry, then the first quantum at once: 10 - 1.25", function()
            S.Direct(Obs.CombatEnd, 5)
            I.Fold(5, false) -- at rest (0): no quantum
            I.Settle(10)
            I.AuraModel(1, REGEN_AURA_A, 10, 20, 1, 10, 0) -- applied at 10, expires at 20
            I.Settle(15)
            assert.are.same({ 5, 0 }, { VS.Power(fs.RAGE, 15).est, I.res.decayNext[1] }) -- paused while it is up
            I.Settle(20)
            assert.are.same({ 8.75, 21 }, { VS.Power(fs.RAGE, 20).est, I.res.decayNext[1] }) -- the tick, then the step
            I.Settle(21)
            assert.are.equal(7.5, VS.Power(fs.RAGE, 21).est)
        end)

        it("pauses for a tick aura applied while decaying and re-anchors at its expiry", function()
            combatEnd()
            I.Settle(12.5) -- 46.25: beats at 10, 11, 12
            I.AuraModel(1, REGEN_AURA_A, 13, 23, 1, 12.5, 0) -- applied at 13, expires at 23
            I.Settle(13)
            assert.are.same({ 46.25, 0 }, { VS.Power(fs.RAGE, 13).est, I.res.decayNext[1] }) -- no beat at 13
            I.Settle(18)
            assert.are.equal(51.25, VS.Power(fs.RAGE, 18).est) -- ticks at 14 to 18
            I.Settle(23)
            assert.are.same({ 55, 24 }, { VS.Power(fs.RAGE, 23).est, I.res.decayNext[1] }) -- 19 to 23, then a step
            I.Settle(24)
            assert.are.equal(53.75, VS.Power(fs.RAGE, 24).est)
        end)

        it("stops at a combat start and front-loads again at the next combat end", function()
            combatEnd()
            I.Settle(11.5) -- 47.5
            S.Direct(Obs.CombatStart, 11.5)
            I.Fold(11.5, false)
            assert.are.equal(0, I.res.decayNext[1])
            I.Settle(20)
            assert.are.equal(47.5, VS.Power(fs.RAGE, 20).est) -- no quantum in combat
            S.Direct(Obs.CombatEnd, 20.5)
            I.Fold(20.5, false)
            assert.are.same({ 46.25, 21.5 }, { VS.Power(fs.RAGE, 20.5).est, I.res.decayNext[1] })
        end)

        it("stamps each quantum's modelled sample at its beat", function()
            combatEnd()
            local m = I.res.power[1].last.modelled
            assert.are.same({ 48.75, 10 }, { m.v, m.t }) -- the front-loaded one, at the combat end
            I.Settle(11.9)
            assert.are.same({ 47.5, 11 }, { m.v, m.t })
            I.Settle(12.9)
            assert.are.same({ 46.25, 12 }, { m.v, m.t })
        end)

        it("clamps the last quantum at rest from an estimate not a multiple of it, the clamp in pinDelta", function()
            I.ResourceShift(1, 49, 2, Obs.CastSuccess)
            I.Settle(10)
            S.Direct(Obs.CombatEnd, 10)
            I.Fold(10, false)
            local before = I.res.pinDelta[1] + 1.25 -- before the front-loaded quantum
            I.Settle(48.5) -- 39 quanta at 10 to 48: 0.25 left
            assert.are.same({ 0.25, 49 }, { I.res.est0[1], I.res.decayNext[1] })
            I.Settle(60)
            assert.are.same({ 0, 0 }, { I.res.est0[1], I.res.decayNext[1] }) -- the 40th lost 0.25, not 1.25
            assert.are.equal(before - 49, I.res.pinDelta[1]) -- exactly the 49 lost, out of the regen measurement
        end)

        it("starts from a rise above rest out of combat, and allocates nothing over combat cycles", function()
            S.Direct(Obs.CombatEnd, 5)
            I.Fold(5, false)
            I.Settle(6)
            I.ResourceShift(1, 20, 6, Obs.CastSuccess) -- out of combat, at the clock
            I.Settle(6.5)
            assert.are.same({ 18.75, 7 }, { VS.Power(fs.RAGE, 6.5).est, I.res.decayNext[1] }) -- the first beat at 6
            local t = 10
            assert.are.equal(
                0,
                alloc.bytes(function(i)
                    t = t + 0.1
                    if i % 50 == 0 then
                        S.Direct(i % 100 == 0 and Obs.CombatEnd or Obs.CombatStart, t)
                        I.Fold(t, false)
                        I.ResourceShift(1, 30, t, Obs.CastSuccess)
                    end
                    I.Settle(t)
                    VS.Power(fs.RAGE, t)
                    VS.DecayAnchor(fs.RAGE)
                end, 2000)
            )
        end)
    end)

    describe("a resource resting at its maximum, and a fractional cost (mana, 0.55 of the maximum)", function()
        local MANA, FORM, BIG = 0, 1, 2
        local def

        before_each(function()
            def = {
                abilities = { { key = "form", spend = 0.55 }, { key = "big", spend = 1200 } },
                abilityIds = { { 768 }, { 1001 } },
                abilitySlot = { 1, 1 },
                resources = { { key = "mana", type = MANA, token = "MANA", max = 100, rest = true } },
                auras = { { key = "clearcasting", id = 16870 } },
                auraIds = { { 16870 } },
                talents = {},
                units = { "player", "target" },
            }
            boot(def)
        end)

        local function maxRead(t, v)
            obs(Obs.Read, t, 1, v, I.ReadOf.Max)
            I.Fold(t, false)
        end

        it("seeds at its declared maximum, and a plain maximum read moves the rest and raises the estimate", function()
            assert.are.same({ 100, 100, 100 }, { VS.Power(MANA, 1).est, I.res.rest[1], I.res.max[1] })
            maxRead(2, 1200)
            local m = VS.Power(MANA, 2)
            assert.are.same({ 1200, 1200, 1200, 1200 }, { m.est, m.hi, I.res.rest[1], I.res.max[1] })
            assert.are.equal(1100, I.res.pinDelta[1]) -- kept out of the next regen measurement
        end)

        it("raises the estimate only by an increase; a lower maximum only caps it", function()
            I.ResourceShift(1, -60, 2, Obs.CastSuccess) -- 40 of 100
            maxRead(3, 1200)
            assert.are.equal(1140, VS.Power(MANA, 3).est)
            maxRead(4, 1000)
            assert.are.same({ 1000, 1000, 1000 }, { VS.Power(MANA, 4).est, I.res.max[1], I.res.rest[1] })
            assert.are.equal(-60 + 1100 - 140, I.res.pinDelta[1]) -- the capped-away 140 kept out of the regen measurement
        end)

        it("follows a maximum raised through maxMods at combat end, and caps at a lowered one", function()
            local on = false
            def.resources[1].maxMods = {
                {
                    pct = 0.2,
                    when = function()
                        return on
                    end,
                },
            }
            boot(def)
            on = true
            obs(Obs.CombatEnd, 2)
            I.Fold(2, false)
            assert.are.same({ 120, 120, 120 }, { I.res.est0[1], I.res.hi0[1], I.res.max[1] })
            on = false
            obs(Obs.CombatEnd, 3)
            I.Fold(3, false)
            assert.are.same({ 100, 100, 100 }, { I.res.est0[1], I.res.hi0[1], I.res.max[1] })
        end)

        it("prices a cost below 1 as that fraction of the maximum; a cost of 1 or more is unchanged", function()
            within(55, I.CostOf(FORM)) -- 0.55 x the declared 100
            assert.are.equal(1200, I.CostOf(BIG))
            maxRead(2, 1200)
            assert.are.same({ 660, 1200 }, { I.CostOf(FORM), I.CostOf(BIG) })
        end)

        it("pins the ladder at 660 when the form reads usable and below 660 when it reads short", function()
            maxRead(2, 1200)
            I.ResourceShift(1, -1000, 2, Obs.CastSuccess) -- 200 believed
            obs(Obs.Usable, 3, FORM, 1, 0)
            I.Fold(3, false)
            local m = VS.Power(MANA, 3)
            assert.are.same({ 660, 660 }, { m.est, m.lo })
            obs(Obs.Usable, 4, FORM, 0, 1)
            I.Fold(4, false)
            within(660 - I.EPS, VS.Power(MANA, 4).hi)
        end)

        it("pays 660 at the cast's cost step, and 330 under a cost modifier pct = -0.5", function()
            maxRead(2, 1200)
            obs(Obs.CastSuccess, 3, FORM)
            I.Fold(3, false)
            assert.are.equal(540, VS.Power(MANA, 3).est)
            def.resources[1].costMods = { { aura = "clearcasting", pct = -0.5 } }
            I.Build(def, 4)
            maxRead(4, 1200)
            I.AuraModel(1, 1, 4, 19, 1, 4, Obs.CastSuccess, false)
            I.Settle(5)
            assert.are.equal(330, I.CostOf(FORM))
            obs(Obs.CastSuccess, 6, FORM)
            I.Fold(6, false)
            assert.are.equal(870, VS.Power(MANA, 6).est)
        end)

        it("allocates nothing over 1000 maximum reads (setMax) and fractional casts", function()
            local t = 2
            local bytes = alloc.bytes(function(i)
                t = t + 1
                maxRead(t, i % 2 == 0 and 1200 or 1300)
                obs(Obs.CastSuccess, t + 0.5, FORM)
                I.Fold(t + 0.5, false)
                VS.Power(MANA, t + 0.6)
            end, 1000)
            assert.are.equal(0, bytes)
        end)

        it("leaves a slot resting at 0 (rage) unchanged by a maximum read", function()
            boot(fs.def(fs.new(9)))
            I.ResourceShift(1, 30, 2, Obs.CastSuccess)
            obs(Obs.Read, 3, 1, 120, I.ReadOf.Max)
            I.Fold(3, false)
            assert.are.same({ 30, 0, 120 }, { VS.Power(fs.RAGE, 3).est, I.res.rest[1], I.res.max[1] })
        end)
    end)

    describe("a never-plain regenerating slot (mana): the modelled floor", function()
        local MANA, SEAL, BIG = 0, 1, 2
        local function bootMana(seal)
            boot({
                abilities = { { key = "seal", spend = seal or 150 }, { key = "big", spend = 305 } },
                abilityIds = { { 1001 }, { 1002 } },
                abilitySlot = { 1, 1 },
                resources = {
                    {
                        key = "mana",
                        type = MANA,
                        token = "MANA",
                        max = 3737,
                        rest = true,
                        fsr = { spirit = 13.65, mp5 = 8.25 },
                    },
                },
                auras = {},
                auraIds = {},
                talents = {},
                units = { "player", "target" },
            })
            I.res.regL[1], I.res.spL[1] = 8.25, 13.65 -- the out-of-combat read made both parts exact
            I.res.regH[1], I.res.spH[1] = 8.25, 13.65
            I.Settle(10)
        end

        it("keeps the rest assumption through a usable answer heard before the plain maximum", function()
            boot({ -- the declared maximum is the default 100 until the read: a usable 450 lifts lo0 past it first
                abilities = { { key = "big", spend = 450 } },
                abilityIds = { { 1001 } },
                abilitySlot = { 1 },
                resources = {
                    { key = "mana", type = MANA, token = "MANA", rest = true, fsr = { spirit = 13, mp5 = 2 } },
                },
                auras = {},
                auraIds = {},
                talents = {},
                units = { "player", "target" },
            })
            I.Settle(10)
            obs(Obs.Usable, 10, 1, 1, 0)
            obs(Obs.Read, 10, 1, 5000, I.ReadOf.Max)
            I.Fold(10, false)
            assert.are.same({ 5000, 5000 }, { VS.Power(MANA, 10).lo, VS.Power(MANA, 10).est })
        end)

        it("drops the floor to the ladder's at a short answer below it", function()
            bootMana()
            obs(Obs.Usable, 10, BIG, 0, 1) -- short of 305: the rest was wrong
            I.Fold(10, false)
            local r = VS.Power(MANA, 10)
            -- (L2243) the published top keeps the regen the answer may lag: both parts (out of the window) over the lag
            assert.is_true(r.lo < 305 and r.est < 305 and r.hi < 305 + 21.9 * (I.GAIN_SHOWS + I.BAND_STAMP))
            assert.is_true(I.res.hi0[1] < 305) -- the record's top: the answer's
            assert.are.equal(0, I.res.over[1]) -- the measured floor alone: what regen gave since the build
        end)

        -- (L2349, CORE-REGEN-120 review Minor 1) a late yes that raises the floor counts the client's steps from the
        -- answer's own time, even when a later fact already moved the grid: lo <= truth. (Since CORE-REGEN-LOOPS the
        -- short answer here keeps the grid, so the yes's anchor is the only move; the test still pins it at 12.03)
        it("anchors a late yes's step grid at the answer's time under a newer grid", function()
            bootMana(280)
            obs(Obs.Usable, 12.05, BIG, 0, 1) -- short of 305: the floor drops to the measured one, its grid kept
            I.Fold(12.05, false)
            assert.is_true(I.res.lo0[1] + I.res.over[1] < 280)
            I.Settle(12.5)
            obs(Obs.Usable, 12.03, SEAL, 1, 0) -- usable at 280, heard 0.47 s late: the floor rises from it
            I.Fold(12.5, false)
            -- 4 whole 0.1 s steps surely shown since 12.03 (the 5th may show at 12.53)
            local s = (I.res.regL[1] + I.res.spL[1]) * I.REGEN_STEP
            assert.is_true(VS.Power(MANA, 12.5).lo <= 280 + 4 * s + 1e-6, ("lo %.3f"):format(VS.Power(MANA, 12.5).lo))
            within(12.03, I.res.gridT[1])
        end)

        -- (L2349, CORE-REGEN-LOOPS: Marksmanship Turret shipped, seed 11 t 46.8, lo 59.99 over the truth 59.90) a
        -- short answer is a ceiling, not a read: it lowers the continuous floor to its top but starts no step grid
        -- there, so the floor it publishes never rises (lo <= truth)
        it("keeps the floor's step grid through a short answer under the continuous floor", function()
            bootMana()
            I.ResourceShift(1, 300 - I.res.est0[1], 10, Obs.CastSuccess) -- a spend at 10: the window's 8.25/s to 15
            obs(Obs.Read, 10, 1, 300, I.ReadOf.Resource) -- read at 300: the floor's fact, its grid from 10
            I.Fold(10, false)
            local s = I.res.regL[1] * I.REGEN_STEP -- 0.825
            local before = VS.Power(MANA, 10.65).lo -- 6 whole steps since the grid's 10: 304.95
            within(300 + 6 * s, before)
            I.Settle(10.65)
            obs(Obs.Usable, 10.65, BIG, 0, 1) -- short of 305: the continuous floor (305.36) drops to 304.99
            I.Fold(10.65, false)
            local lo = VS.Power(MANA, 10.65).lo
            assert.is_true(lo <= before + 1e-9, ("lo %.4f over %.4f"):format(lo, before))
        end)

        -- (L2349, CORE-REGEN-LOOPS: Shadow fight 19, mind_flay held 0.06 s at lo = 102.5 - 1.4e-14) a late yes at c
        -- raises the floor to c plus the regen over its lag, and the step cut takes that regen back off: the two sums
        -- must not leave the floor a float's noise under c (the press gate's `lo >= cost` then waits a whole step)
        it("publishes a late yes's floor at its cost, not a float's noise under it", function()
            local worst
            for i = 1, 25 do
                bootMana()
                I.ResourceShift(1, 300 - I.res.est0[1], 10, Obs.CastSuccess)
                obs(Obs.Read, 10, 1, 300, I.ReadOf.Resource)
                I.Fold(10, false)
                -- the continuous floor (300 + 8.25/s) still under 305 at the fold: the yes lifts it
                local at = 10.3 + i * 0.01
                local heard = at + 0.003 * (i % 9 + 1)
                I.Settle(heard)
                obs(Obs.Usable, at, BIG, 1, 0) -- usable at 305, heard late
                I.Fold(heard, false)
                for k = 0, 4 do -- the polls inside the first step after the answer
                    local d = VS.Power(MANA, heard + k * 0.013).lo - 305
                    worst = (worst == nil or d < worst) and d or worst
                end
            end
            assert.is_true(worst >= 0, ("lo 305 %+.3g"):format(worst))
        end)

        it(
            "follows a 30 s fight's spends and regen, where the measured floor sat at the dearest usable cost",
            function()
                -- the Retribution collapse (Paladin lane, task 9): a seal (150) every 3 s, the dearest spell (305) usable
                -- at each; the truth is the rest less the spends plus the window-aware regen (8.25 inside, 21.9 after)
                bootMana()
                obs(Obs.CombatStart, 10, 0, 0, 0)
                I.Fold(10, false)
                local truth, last = 3737, 10
                for k = 0, 9 do
                    local t = 10 + 3 * k
                    truth = math.min(3737, truth + 8.25 * (t - last)) -- inside the window since the last spend (3 s < 5)
                    last = t
                    obs(Obs.Usable, t, BIG, 1, 0)
                    obs(Obs.CastSuccess, t, SEAL)
                    I.Fold(t, false)
                    truth = truth - 150
                    local r = VS.Power(MANA, t)
                    -- (L2349) the floor counts whole client steps: this world's continuous truth, up to a step under it
                    local step = 8.25 * I.REGEN_STEP
                    assert.is_true(
                        r.lo <= truth + 1e-6 and r.lo >= truth - step - 1e-6,
                        ("lo %.1f truth %.1f"):format(r.lo, truth)
                    )
                end
                assert.is_true(I.res.lo0[1] < 400) -- the measured floor alone: the dearest usable cost and what regen adds
                -- then the window closes at last + 5; the floor counts whole steps through it (the trailing one cut)
                local lo = VS.Power(MANA, last + 10).lo
                local cont = truth + 8.25 * 5 + 21.9 * 5
                assert.is_true(lo <= cont + 1e-6 and lo >= cont - (8.25 + 21.9) * I.REGEN_STEP - 1e-6, tostring(lo))
            end
        )

        for _, plain in ipairs({ false, true }) do
            it(
                "keeps a 375 spender affordable against a 2000+ pool (the Enhancement Fire Nova case"
                    .. (plain and ", after a plain read)" or ", never read)"),
                function()
                    bootMana()
                    if plain then
                        obs(Obs.Read, 10, 1, 2600, I.ReadOf.Resource) -- a plain pre-combat read: exact
                    end
                    obs(Obs.CombatStart, 10, 0, 0, 0)
                    I.Fold(10, false)
                    local truth, last = plain and 2600 or 3737, 10
                    for k = 1, 6 do -- 375 every 4 s, usable at each: the floor stays above the cost
                        local t = 10 + 4 * k
                        -- no spend before the first cast: the full rate, then the window's mp5 part (4 s < 5)
                        truth = math.min(3737, truth + (k == 1 and 21.9 or 8.25) * (t - last))
                        last = t
                        obs(Obs.Usable, t, BIG, 1, 0)
                        S.Direct(Obs.CastSuccess, t, BIG, 375, 1)
                        I.Fold(t, false)
                        truth = truth - 375
                        local r = VS.Power(MANA, t)
                        assert.is_true(r.lo > 375 and r.lo <= truth + 1e-6, ("lo %.1f truth %.1f"):format(r.lo, truth))
                    end
                end
            )
        end

        it("opens the five-second window at a paid cast only, not at a free one", function()
            bootMana()
            obs(Obs.CombatStart, 10, 0, 0, 0)
            S.Direct(Obs.CastSuccess, 11, SEAL, 0, 1) -- priced 0 when heard (a free-cast aura): no spend, no window
            I.Fold(11, false)
            assert.are.equal(0, I.res.fsrUntil[1])
            S.Direct(Obs.CastSuccess, 12, SEAL, 150, 1)
            I.Fold(12, false)
            assert.are.equal(17, I.res.fsrUntil[1])
            within(3737 - 150, VS.Power(MANA, 12).est)
        end)

        it(
            "opens the window at the cast's own time when its success folds after a later observation (GAP W)",
            function()
                bootMana()
                obs(Obs.CombatStart, 10, 0, 0, 0)
                I.Fold(10, false)
                S.Direct(Obs.Moving, 12.142, 0, 1, 0) -- a direct observation of the next frame, in the log first
                S.Direct(Obs.CastSuccess, 12, SEAL, 150, 1) -- the staged success of 12, flushed after it
                I.Fold(12.2, false)
                assert.are.equal(17, I.res.fsrUntil[1]) -- not 17.142: the window opened at the cast
            end
        )

        it("takes back the spirit regen credited since a late-folded spend: lo as the timely fold's (GAP W)", function()
            local function lo(late)
                bootMana()
                obs(Obs.Read, 10, 1, 1000, I.ReadOf.Resource) -- a plain pre-combat read: far from the cap
                obs(Obs.CombatStart, 10, 0, 0, 0)
                I.Fold(10, false)
                if late then
                    S.Direct(Obs.Moving, 16.142, 0, 1, 0) -- the next frame's observation, in the log first
                end
                S.Direct(Obs.CastSuccess, 16, SEAL, 150, 1)
                I.Fold(16.2, false)
                return VS.Power(MANA, 30).lo -- after the window's end at 21
            end
            within(lo(false), lo(true))
        end)
    end)

    describe("the five-second rule (C3: mana's `fsr`, spirit 10/s and mp5 2/s declared)", function()
        local MANA = 0

        before_each(function()
            boot({
                abilities = {},
                abilityIds = {},
                abilitySlot = {},
                resources = {
                    {
                        key = "mana",
                        type = MANA,
                        token = "MANA",
                        max = 1000,
                        rest = true,
                        fsr = { spirit = 10, mp5 = 2 },
                    },
                },
                auras = {},
                auraIds = {},
                talents = {},
                units = { "player", "target" },
            })
            I.Settle(10)
        end)

        local function read(t, v)
            obs(Obs.Read, t, 1, v, I.ReadOf.Resource)
            I.Fold(t, false)
        end

        it("opens a 5 s window at our own spend: only the mp5 part regenerates in it", function()
            I.ResourceShift(1, -500, 10, Obs.CastSuccess) -- 500 at 10, the window to 15
            within(510, VS.Power(MANA, 15).est) -- 2/s for 5 s
            within(534, VS.Power(MANA, 17).est) -- then 12/s
            assert.are.same({ 2, 12, 2 }, {
                VS.Regen(MANA, 12).est,
                VS.Regen(MANA, 16).est,
                VS.Regen(MANA, 16, true).est, -- casting: the mp5 part
            })
            -- the client's pair ignores the window (the sim applies it from FsrUntil): not casting, both parts
            assert.are.same({ 12, 15 }, { VS.Regen(MANA, 12, VS.NOT_CASTING).est, VS.FsrUntil(MANA) })
            assert.is_nil(VS.FsrUntil(99))
            I.Settle(13)
            I.ResourceShift(1, -100, 13, Obs.CastSuccess) -- a second spend: the window to 18
            I.Settle(20)
            within(500 + 6 - 100 + 2 * 7 + 10 * 2, VS.Power(MANA, 20).est)
        end)

        it("calibrates each part in its own state, across windows", function()
            read(10, 500)
            read(12, 530) -- outside: 15/s, the spirit part (30 - 2 x 2) / 2 = 13
            within(10 + I.ALPHA * 3, I.res.spE[1])
            assert.are.equal(2, I.res.regE[1])
            I.ResourceShift(1, -100, 12, Obs.CastSuccess) -- the window to 17
            read(14, 436) -- inside: (436 - 530 + 100) / 2 = 3/s, the mp5 part
            local mp5 = 2 + I.ALPHA * 1
            within(mp5, I.res.regE[1])
            within(10 + I.ALPHA * 3, I.res.spE[1])
            local spirit = 10 + I.ALPHA * 3
            -- (L1967) 14 -> 20 may hold the first server sync after the window's end (17): it measures nothing
            read(20, 436 + mp5 * 6 + 12 * 3)
            within(spirit, I.res.spE[1])
            read(23, 436 + mp5 * 9 + 12 * 6) -- 3 s outside, past the sync: (gain - mp5 x 3) / 3 = 12
            within(spirit + I.ALPHA * (12 - spirit), I.res.spE[1])
            within(mp5, I.res.regE[1])
            within(mp5 + spirit + I.ALPHA * (12 - spirit), VS.Regen(MANA, 23).est)
        end)

        it("takes no measurement from less than PIN_GAP outside the window (0 < pinB < PIN_GAP)", function()
            read(10, 500)
            I.ResourceShift(1, -100, 10, Obs.CastSuccess) -- the window to 15
            read(15.5, 400 + 2 * 5 + 30) -- 0.5 s outside: no part moves
            assert.are.same({ 2, 10 }, { I.res.regE[1], I.res.spE[1] })
        end)

        it("reads both parts out of combat: not casting is spirit + mp5, casting the mp5 part", function()
            local api = fake.new()
            I.api = api
            VS.Start(api)
            local function poll(t)
                api.ctl.Tick(t)
                S.RunPolls(t)
                I.Fold(t, false)
            end
            api.ctl.regen[MANA] = { 14, 3 }
            poll(105)
            assert.are.same({ 3, 11 }, { I.res.regE[1], I.res.spE[1] })
            assert.are.same({ 14, 3 }, { VS.Regen(MANA, 105).est, VS.Regen(MANA, 105, true).est })
            api.ctl.regen[MANA] = { 0, 0 } -- a total 0 for a slot at rest at its maximum: no news
            poll(110)
            assert.are.equal(14, VS.Regen(MANA, 110).est)
        end)

        -- The lower bound mana floors (D7, `mana.pct>=N`) are judged on: the build assumes rest, the floor too (mana is
        -- secret even out of combat, so nothing measures it), and only a measurement below it drops it.
        it("rests a fresh boot's floor at the maximum, a secret read never in the maths", function()
            within(1000, VS.Power(MANA, 10).lo)
            local api = fake.new() -- its clock at 100
            I.api = api
            VS.Start(api)
            api.ctl.powerMax[MANA] = 1000
            api.ctl.regen[MANA] = { 15, 3 } -- exact once read: spirit 12 + mp5 3
            -- ctl.power[MANA] unset: every UnitPower answers the SECRET proxy, which raises on any compare or maths
            api.ctl.Tick(101)
            S.RunPolls(101)
            I.Fold(101, false)
            assert.are.same({ 1000, 1000, 1000 }, { VS.Power(MANA, 101).lo, VS.Power(MANA, 101).est, I.res.max[1] })
        end)

        it(
            "carries the rested bound through combat: lowered by our spend, the window at the mp5 part's low edge",
            function()
                I.Settle(120)
                assert.are.equal(1000, VS.Power(MANA, 120).lo)
                obs(Obs.CombatStart, 120, 0, 0, 0)
                I.Fold(120, false)
                I.ResourceShift(1, -300, 120, Obs.CastSuccess) -- the window to 125
                assert.are.equal(700, VS.Power(MANA, 120).lo)
                -- (L2349) whole client steps: 49 of 0.1 s by 125 (the 50th may show at 125 only); the grid runs on
                -- through the window's end, so by 127 all 50 inside and 19 of 12 x 0.9 outside
                within(700 + 2 * 0.9 * 4.9, VS.Power(MANA, 125).lo)
                within(700 + 2 * 0.9 * 5 + 12 * 0.9 * 1.9, VS.Power(MANA, 127).lo)
            end
        )

        it("learns an mp5 part declared 0 (or read 0) from a measurement inside the window", function()
            boot({
                abilities = {},
                abilityIds = {},
                abilitySlot = {},
                resources = {
                    {
                        key = "mana",
                        type = MANA,
                        token = "MANA",
                        max = 1000,
                        rest = true,
                        fsr = { spirit = 10, mp5 = 0 },
                    },
                },
                auras = {},
                auraIds = {},
                talents = {},
                units = { "player", "target" },
            })
            I.Settle(10)
            read(10, 500)
            I.ResourceShift(1, -100, 10, Obs.CastSuccess) -- the window to 15
            read(12, 400 + 4) -- 2/s inside: the mp5 part
            within(I.ALPHA * 2, I.res.regE[1])
        end)

        -- A `spirit` entry with `share = 1` (a regen-while-casting aura): its multiple of the spirit regen runs inside the
        -- window too while the aura is up, and its seconds weigh the spirit part's calibration.
        it("runs a `spirit` and `share` aura's spirit part inside the window, and calibrates it there", function()
            boot({
                abilities = {},
                abilityIds = {},
                abilitySlot = {},
                resources = {
                    {
                        key = "mana",
                        type = MANA,
                        token = "MANA",
                        max = 1000,
                        rest = true,
                        fsr = { spirit = 10, mp5 = 0 },
                        mult = { { aura = "surge", spirit = 5, share = 1 } },
                    },
                },
                auras = { { key = "surge", id = 1021 } },
                auraIds = { { 1021 } },
                talents = {},
                units = { "player", "target" },
            })
            I.Settle(10)
            read(10, 500)
            I.ResourceShift(1, -100, 10, Obs.CastSuccess) -- the window to 15
            I.AuraModel(1, 1, 9, 30, 1, 10, 0) -- up 9 to 30 (an edge at the pin's instant would measure nothing)
            within(400 + 50 * 2, VS.Power(MANA, 12).est) -- 5 x 10 inside the window
            assert.are.same({ 50, 50 }, { VS.Regen(MANA, 12).est, VS.Regen(MANA, 12, VS.CASTING).est })
            read(14, 400 + 55 * 4) -- 11 a second of spirit, x 5
            within(10 + I.ALPHA * 1, I.res.spE[1])
            assert.are.equal(0, I.res.regE[1])
            within(10 + I.ALPHA * 1, VS.Regen(MANA, 31).est) -- the aura gone: the spirit part alone
            assert.are.equal(0, VS.Regen(MANA, 31, VS.CASTING).est)
        end)

        -- a regen-while-casting aura multiplies the spirit part alone (SpiritRegenMultiplier): mp5 stays at x 1.
        it("multiplies only the spirit part by a `spirit` aura, mp5 at x 1", function()
            boot({
                abilities = {},
                abilityIds = {},
                abilitySlot = {},
                resources = {
                    {
                        key = "mana",
                        type = MANA,
                        token = "MANA",
                        max = 1000,
                        rest = true,
                        fsr = { spirit = 20, mp5 = 4 },
                        mult = { { aura = "surge", spirit = 5, share = 1 } },
                    },
                },
                auras = { { key = "surge", id = 1021 } },
                auraIds = { { 1021 } },
                talents = {},
                units = { "player", "target" },
            })
            I.Settle(10)
            read(10, 500)
            I.ResourceShift(1, -100, 10, Obs.CastSuccess) -- the window to 15
            I.AuraModel(1, 1, 10, 30, 1, 10, 0) -- up 10 to 30
            assert.are.equal(104, VS.Regen(MANA, 12).est) -- 4 + 5 x 20 inside the window, not (4 + 20) x 5
            within(400 + 104 * 2, VS.Power(MANA, 12).est)
            assert.are.equal(24, VS.Regen(MANA, 31).est) -- the aura gone
        end)

        it("keeps the stored regen split when an out-of-combat read lands under a `spirit` and `share` aura", function()
            boot({
                abilities = {},
                abilityIds = {},
                abilitySlot = {},
                resources = {
                    {
                        key = "mana",
                        type = MANA,
                        token = "MANA",
                        max = 1000,
                        rest = true,
                        fsr = { spirit = 20, mp5 = 4 },
                        mult = { { aura = "surge", spirit = 5, share = 1 } },
                    },
                },
                auras = { { key = "surge", id = 1021 } },
                auraIds = { { 1021 } },
                talents = {},
                units = { "player", "target" },
            })
            I.Settle(10)
            I.AuraModel(1, 1, 10, 30, 1, 10, 0) -- up 10 to 30
            local before = { I.res.regE[1], I.res.spE[1], I.res.decl[1], I.res.spDecl[1] }
            obs(Obs.Read, 12, 1, 104, I.ReadOf.Regen) -- a regen-while-casting aura: the game's total is mixed
            obs(Obs.Read, 12, 1, 0, I.ReadOf.RegenSpirit)
            I.Fold(12, false)
            assert.are.same(before, { I.res.regE[1], I.res.spE[1], I.res.decl[1], I.res.spDecl[1] })
        end)

        it("allocates nothing over 1000 spends, advances and projections", function()
            local t = 10
            local bytes = alloc.bytes(function()
                t = t + 1
                I.ResourceShift(1, -1, t, Obs.CastSuccess)
                I.Settle(t + 0.5)
                VS.Power(MANA, t + 6)
                VS.Regen(MANA, t + 6)
            end, 1000)
            assert.are.equal(0, bytes)
        end)

        -- Regen entries as wowsims's mana PseudoStats (A = 12, B = 10, c = 0.5: S = 20, M = 2).
        local function shaped(fsr, mult)
            boot({
                abilities = {},
                abilityIds = {},
                abilitySlot = {},
                resources = {
                    { key = "mana", type = MANA, token = "MANA", max = 1000, rest = true, fsr = fsr, mult = mult },
                },
                auras = { { key = "surge", id = 1021 }, { key = "focus", id = 1022 }, { key = "spring", id = 1023 } },
                auraIds = { { 1021 }, { 1022 }, { 1023 } },
                talents = {},
                units = { "player", "target" },
            })
            I.Settle(10)
        end

        it("doubles the whole rate in and out of the window under a `mult` entry, out of the calibration", function()
            shaped({ spirit = 10, mp5 = 12, share = 0.5 }, { { aura = "surge", mult = 2 } })
            read(10, 500)
            I.ResourceShift(1, -100, 10, Obs.CastSuccess) -- the window to 15
            I.AuraModel(1, 1, 10, 40, 1, 10, 0) -- surge up 10 to 40
            -- inside (M + c x S) x 2 = (2 + 10) x 2, outside (M + S) x 2 = 22 x 2 (wowsims mana.go:186-211)
            assert.are.same({ 24, 44 }, { VS.Regen(MANA, 12).est, VS.Regen(MANA, 16).est })
            read(20, 400 + 5 * 24 + 5 * 44) -- the model's own answer: no news for either part
            within(12, I.res.regE[1])
            within(10, I.res.spE[1])
        end)

        -- CN23: an `mp5Mult` entry multiplies the gear and buff MP5 (the learned mp5 part and every other entry's `mp5`)
        -- but not an `energize` entry's mp5, which ticks its own amount (wowsims e4ef929e54 mana.go:176-183
        -- multipliedManaRegen: ((MP5 + spirit) x I - EnergizeMP5 / 5 x (I - 1)) x mult).
        it("multiplies the gear and buff MP5 by an `mp5Mult` entry, an `energize` entry's mp5 at x 1", function()
            shaped({ spirit = 10, mp5 = 12, share = 0.5 }, {
                { aura = "surge", spirit = 5, share = 1, mp5Mult = 5 },
                { aura = "focus", mp5 = 2 },
                { aura = "spring", mp5 = 3, energize = true },
            })
            read(10, 500)
            I.ResourceShift(1, -100, 10, Obs.CastSuccess) -- the window to 15
            I.AuraModel(1, 2, 10, 50, 1, 10, 0) -- focus up 10 to 50
            I.AuraModel(1, 3, 10, 50, 1, 10, 0) -- spring up 10 to 50
            -- without surge: M + focus + spring + c x S inside, M + focus + spring + S outside
            assert.are.same({ 17, 27 }, { VS.Regen(MANA, 12).est, VS.Regen(MANA, 16).est })
            I.AuraModel(1, 1, 20, 40, 1, 20, 0) -- surge up 20 to 40
            I.ResourceShift(1, -10, 20, Obs.CastSuccess) -- the window to 25
            -- 5 x (M + focus + S) + spring, in and out of the window: 5 x (2 + 2 + 20) + 3
            assert.are.same({ 123, 123 }, { VS.Regen(MANA, 22).est, VS.Regen(MANA, 26).est })
            assert.are.same({ 17, 27 }, { VS.Regen(MANA, 41, VS.CASTING).est, VS.Regen(MANA, 41).est }) -- surge gone
        end)

        -- (L2350, l2350-ruling.md) an `energize` entry by rank ({ [spell ID] = amount }) whose amount may be up to x
        -- `mp5Top` (a caster's hidden talent). Netted off the read at its rank: outside the x5 entry lo = est = hi;
        -- under it lo nets the top (rank x 1.2), est the rank, hi nothing (until a probe shows the read holds it).
        local function ranged(upAtRead, sid)
            shaped({ spirit = 10, mp5 = 12, share = 0.5 }, {
                { aura = "surge", spirit = 5, share = 1, mp5Mult = 5 },
                { aura = "spring", mp5 = { [1023] = 8, [1099] = 2 }, mp5Top = 1.2, energize = true },
            })
            I.auras.sid[3] = sid or 1023 -- the rank the player walk found
            if upAtRead then
                I.AuraModel(1, 3, 5, 100, 1, 5, 0) -- spring up 5 to 100
            end
            obs(Obs.Read, 10, 1, 40, I.ReadOf.Regen) -- casting 40 a second, no spirit part
            obs(Obs.Read, 10, 1, 0, I.ReadOf.RegenSpirit)
            I.Fold(10, false)
        end
        local function bounds(t)
            local g = VS.Regen(MANA, t)
            return { g.lo, g.est, g.hi }
        end
        local function near(want, got)
            for n = 1, 3 do
                within(want[n], got[n])
            end
        end

        it(
            "nets a ranked energize at its rank: lo, est and hi 40 outside the x5 entry, 161.6 / 168 / 200 under it",
            function()
                ranged(true)
                near({ 40, 40, 40 }, bounds(12))
                I.AuraModel(1, 1, 20, 40, 1, 20, 0) -- surge up 20 to 40
                near({ 161.6, 168, 200 }, bounds(22))
                I.Settle(21)
                I.ResourceShift(1, -900, 21, Obs.CastSuccess) -- off the cap (the same rate in the window under surge)
                local a = VS.Power(MANA, 22) -- one reused record: read it before the next call
                local aEst, aHi = a.est, a.hi
                local b = VS.Power(MANA, 24)
                within(2 * 168, b.est - aEst)
                within(2 * 200, b.hi - aHi)
            end
        )

        it(
            "takes a ranked energize's per-bound amounts out at a seen fall: lo the top, est the rank, hi none",
            function()
                ranged(true)
                I.AuraModel(1, 3, 5, 30, 1, 5, 0) -- spring falls at 30
                I.AuraModel(1, 1, 20, 40, 1, 20, 0) -- surge up 20 to 40
                near({ 152, 160, 200 }, bounds(32)) -- 5 x (40 - 9.6), 5 x 32, 5 x 40
                near({ 30.4, 32, 40 }, bounds(45))
            end
        )

        it("adds a ranked energize first seen after the read: lo and est its rank, hi the top", function()
            ranged(false)
            near({ 40, 40, 40 }, bounds(12)) -- not up: nothing moves
            I.AuraModel(1, 3, 15, 100, 1, 15, 0) -- spring up 15 to 100
            near({ 48, 48, 49.6 }, bounds(16))
            I.AuraModel(1, 1, 20, 40, 1, 20, 0) -- surge up 20 to 40
            near({ 208, 208, 209.6 }, bounds(22))
        end)

        -- (L2359 d) a rank the table does not list (ranked's fallback): lo the smallest amount, est the largest, hi the
        -- largest's top; first seen after the read, so the ends show (held at the read, the largest rank's numbers)
        it("takes an unknown rank's ends: lo the smallest amount, est the largest, hi the largest's top", function()
            ranged(false, 4242)
            near({ 40, 40, 40 }, bounds(12)) -- not up: nothing moves
            I.AuraModel(1, 3, 15, 100, 1, 15, 0) -- spring up 15 to 100
            near({ 42, 48, 49.6 }, bounds(16))
            I.AuraModel(1, 1, 20, 40, 1, 20, 0) -- surge up 20 to 40
            near({ 202, 208, 209.6 }, bounds(22))
        end)

        -- (L2382 review minor 5) a band pair's floor side nets lo's known gain, which may sit under the estimate's (an
        -- unknown rank up unheld: lo its smallest amount, 6 a second under): its low may then pass the gain measured, a
        -- read-high under 0 that would pull the floor's offset Q under 0 too; it clamps at 0
        it("clamps a band pair's read-high at 0 when lo's known gain sits under the estimate's", function()
            ranged(false, 4242)
            I.AuraModel(1, 3, 15, 100, 1, 15, 0) -- spring up 15 to 100: the estimate 8 a second, lo 2
            I.Settle(20)
            I.ResourceShift(1, -100, 20, Obs.CastSuccess) -- the window to 25: a pair measures the mp5 part
            local function cell(stamp, lo)
                if I.log.n > 0 and I.bandT[1] ~= stamp then
                    I.Fold(stamp - 1e-9, false)
                end
                I.bandT[1], I.bandShows[1] = stamp, 1 / 6
                I.Settle(stamp + 0.05)
                obs(Obs.Band, stamp + 0.05, 1, lo, lo + 25)
                I.Fold(stamp + 0.05, false)
            end
            for k = 0, 3 do
                cell(20.2 + k * 25 / 42, 900 + 25 * k) -- the truth at lo's 40 + 2 a second
            end
            assert.are.equal(0, I.res.regQ[1])
        end)

        -- (L2350, CORE-REGEN-120 review Minor 3) a read that stores nothing (a mixed pair under the x5 entry) leaves a
        -- held entry the rank its stored rate netted, as refresh() does: the walk's new rank waits for a read that stores
        it("keeps a held entry's netted rank through a read that stores nothing", function()
            ranged(true)
            I.AuraModel(1, 1, 20, 40, 1, 20, 0) -- surge up 20 to 40
            near({ 161.6, 168, 200 }, bounds(22))
            I.auras.sid[3] = 1099 -- the walk now finds the other rank
            obs(Obs.Read, 21, 1, 200, I.ReadOf.Regen) -- under surge: the game's pair is mixed, no news
            obs(Obs.Read, 21, 1, 0, I.ReadOf.RegenSpirit)
            I.Fold(21, false)
            near({ 161.6, 168, 200 }, bounds(22))
        end)

        -- (L2349, SHA r4) a regen entry's aura that fell inside an interval the fold has not reached yet (its record
        -- already swept) still paid its regen up to the fall: one fall deep (fellFrom, fellAt), as edged() reads it
        it("keeps a fallen regen aura's regen up to its fall over an interval folded after the fall", function()
            local function run(inOrder)
                shaped({ spirit = 10, mp5 = 12, share = 0.5 }, { { aura = "focus", mp5 = 30 } })
                read(10, 500)
                I.ResourceShift(1, -100, 10, Obs.CastSuccess) -- the window to 15
                I.AuraModel(1, 2, 10, 100, 1, 10, 0) -- focus up 10 to 100
                if inOrder then
                    I.Settle(12)
                end
                I.AuraModel(1, 2, 0, 0, 0, 12, 0) -- focus falls at 12
                I.Settle(14)
                return VS.Power(MANA, 14)
            end
            local a = run(true)
            local b = run(false)
            within(a.est, b.est)
            within(a.hi, b.hi)
            within(a.lo, b.lo)
        end)

        it("multiplies the learned mp5 part alone by an `mp5Mult` entry with no `spirit`", function()
            shaped({ spirit = 10, mp5 = 12, share = 0.5 }, { { aura = "surge", mp5Mult = 2 } })
            read(10, 500)
            I.ResourceShift(1, -100, 10, Obs.CastSuccess) -- the window to 15
            I.AuraModel(1, 1, 10, 40, 1, 10, 0) -- surge up 10 to 40
            -- inside 2 x M + c x S = 4 + 10, outside 2 x M + S = 4 + 20
            assert.are.same({ 14, 24 }, { VS.Regen(MANA, 12).est, VS.Regen(MANA, 16).est })
        end)

        it("keeps the stored regen split when an out-of-combat read lands under an `mp5Mult` aura", function()
            shaped({ spirit = 10, mp5 = 12, share = 0.5 }, { { aura = "surge", mp5Mult = 2 } })
            I.AuraModel(1, 1, 10, 30, 1, 10, 0) -- up 10 to 30
            local before = { I.res.regE[1], I.res.spE[1], I.res.decl[1], I.res.spDecl[1] }
            obs(Obs.Read, 12, 1, 24, I.ReadOf.Regen) -- the game's pair scales the mp5 part: no news
            obs(Obs.Read, 12, 1, 10, I.ReadOf.RegenSpirit)
            I.Fold(12, false)
            assert.are.same(before, { I.res.regE[1], I.res.spE[1], I.res.decl[1], I.res.spDecl[1] })
        end)

        it("runs a function that raised at the build again at the next combat edge, counted once", function()
            local ready = false
            boot({
                resources = {
                    {
                        type = ENERGY,
                        token = "ENERGY",
                        max = 100,
                        decay = function()
                            if not ready then
                                error("not yet")
                            end
                            return 2
                        end,
                    },
                },
                abilities = {},
                auras = {},
                talents = {},
                units = { "player", "target" },
            })
            assert.are.same({ 0, 1 }, { I.res.decay[1], I.nowErrors })
            obs(Obs.CombatEnd, 5, 0, 0, 0) -- still raising: no second count
            I.Fold(5, false)
            assert.are.same({ 0, 1 }, { I.res.decay[1], I.nowErrors })
            ready = true
            obs(Obs.CombatEnd, 6, 0, 0, 0)
            I.Fold(6, false)
            assert.are.same({ 2, 1 }, { I.res.decay[1], I.nowErrors })
        end)

        it("evaluates a declared function with the context of this build, not the last one's", function()
            boot({
                resources = {
                    {
                        type = ENERGY,
                        token = "ENERGY",
                        max = 100,
                        decay = function()
                            return talent.talent_a.spell -- luacheck: ignore 113 (the context's name)
                        end,
                    },
                },
                abilities = {},
                auras = {},
                talents = { { key = "talent_a", spell = 1011, max = 3 } },
                units = { "player", "target" },
            })
            assert.are.equal(1011, I.res.decay[1])
        end)

        it("evaluates a swing function at the swing's own time", function()
            boot({
                resources = {
                    {
                        type = ENERGY,
                        token = "ENERGY",
                        max = 100,
                        swing = 1,
                        swingValue = function()
                            return now -- luacheck: ignore 113 (the context's name)
                        end,
                    },
                },
                abilities = {},
                auras = {},
                talents = {},
                units = { "player", "target" },
            })
            I.clock = 20
            assert.are.equal(25, I.SwingValue(1, 1, 25))
        end)

        it("re-reads function `spirit`, `mp5` and `share` values at each combat start", function()
            local m, x, c = 2, 5, 0.5
            shaped({
                spirit = 10,
                mp5 = 12,
                share = function()
                    return c
                end,
            }, {
                {
                    aura = "surge",
                    spirit = function()
                        return m
                    end,
                },
                {
                    aura = "spring",
                    mp5 = function()
                        return x
                    end,
                },
            })
            I.AuraModel(1, 1, 10, 1e6, 1, 10, 0)
            I.AuraModel(1, 3, 10, 1e6, 1, 10, 0)
            assert.are.equal(22 + 20 + 5, VS.Regen(MANA, 12).est) -- outside: 12 + 10 + (2 - 1) x 20 + 5
            m, x, c = 3, "bad", 0
            obs(Obs.CombatStart, 20, 0, 0, 0)
            I.Fold(20, false)
            assert.are.equal(12 + 10 + 2 * 10, VS.Regen(MANA, 21).est) -- c 0: S = 10; mp5 inert
        end)

        it(
            "makes a regen function that returns NaN, infinity or nil, or errors, inert and keeps the estimates finite",
            function()
                local bad = { 0 / 0, math.huge, -math.huge, false, "x" }
                local mode = 0
                local function val()
                    if mode == 6 then
                        error("TacoDog: no stat yet")
                    end
                    return bad[mode] or nil
                end
                for k = 1, 6 do
                    mode = k
                    shaped({ spirit = 10, mp5 = 12, share = val }, {
                        { aura = "surge", spirit = val },
                        { aura = "spring", mp5 = val },
                    })
                    I.AuraModel(1, 1, 10, 1e6, 1, 10, 0)
                    I.AuraModel(1, 3, 10, 1e6, 1, 10, 0)
                    local e = VS.Regen(MANA, 12).est
                    assert.is_true(e == e and e < math.huge and e > -math.huge, "regen mode " .. k)
                    assert.are.equal(22, e) -- all three inert: A 12 + B 10 (share 0: S = 10, spirit 1)
                end
                mode = 1
                boot({
                    abilities = {},
                    abilityIds = {},
                    abilitySlot = {},
                    resources = {
                        {
                            key = "mana",
                            type = MANA,
                            token = "MANA",
                            max = 1000,
                            rest = true,
                            auraRegen = {
                                {
                                    aura = "spring",
                                    interval = 2,
                                    value = function()
                                        return mode == 1 and 0 / 0 or math.huge
                                    end,
                                },
                            },
                        },
                    },
                    auras = { { key = "spring", id = 1023 } },
                    auraIds = { { 1023 } },
                    talents = {},
                    units = { "player", "target" },
                })
                I.Settle(10)
                read(10, 500)
                I.AuraModel(1, 1, 10, 100, 1, 10, 0)
                within(500, VS.Power(MANA, 12).est)
                mode = 2
                obs(Obs.CombatStart, 12, 0, 0, 0)
                I.Fold(12, false)
                within(500, VS.Power(MANA, 14).est)
            end
        )

        it("credits a function auraRegen `value`, read at the build and at each combat start", function()
            local v = 7
            boot({
                abilities = {},
                abilityIds = {},
                abilitySlot = {},
                resources = {
                    {
                        key = "mana",
                        type = MANA,
                        token = "MANA",
                        max = 1000,
                        rest = true,
                        auraRegen = {
                            {
                                aura = "spring",
                                interval = 2,
                                value = function()
                                    return v
                                end,
                            },
                        },
                    },
                },
                auras = { { key = "spring", id = 1023 } },
                auraIds = { { 1023 } },
                talents = {},
                units = { "player", "target" },
            })
            I.Settle(10)
            read(10, 500)
            I.AuraModel(1, 1, 10, 100, 1, 10, 0)
            within(500 + 7, VS.Power(MANA, 12).est)
            v = 9
            obs(Obs.CombatStart, 12, 0, 0, 0)
            I.Fold(12, false)
            within(500 + 7 + 9, VS.Power(MANA, 14).est)
        end)

        it("reads a function `share` of a rate entry at the build and each combat start (a rank's value)", function()
            local s = 0.25
            shaped({ spirit = 10, mp5 = 12, share = 0.5 }, {
                {
                    aura = "focus",
                    share = function()
                        return s
                    end,
                },
            })
            read(10, 500)
            I.ResourceShift(1, -100, 10, Obs.CastSuccess) -- the window to 15
            I.AuraModel(1, 2, 10, 1e6, 1, 10, 0) -- focus up
            -- inside: M + S x (0.5 + 0.25) = 2 + 15
            assert.are.equal(17, VS.Regen(MANA, 12).est)
            s = 2 -- out of range: inert after the next combat start
            obs(Obs.CombatStart, 13, 0, 0, 0)
            I.Fold(13, false)
            assert.are.equal(12, VS.Regen(MANA, 14).est)
        end)

        it("caps a `share` aura's casting share at all of the spirit regen with the slot's static share", function()
            shaped({ spirit = 10, mp5 = 12, share = 0.5 }, { { aura = "focus", share = 0.75 } })
            read(10, 500)
            I.ResourceShift(1, -100, 10, Obs.CastSuccess) -- the window to 15
            I.AuraModel(1, 2, 10, 30, 1, 10, 0) -- focus up 10 to 30
            -- inside: M + S x min(0.5 + 0.75, 1) = 2 + 20, not 12 + 0.75 / 0.5 x 10 = 27
            assert.are.same({ 22, 22, 22 }, {
                VS.Regen(MANA, 12).est,
                VS.Regen(MANA, 12, VS.CASTING).est,
                VS.Regen(MANA, 16).est,
            })
            within(400 + 22 * 2, VS.Power(MANA, 12).est)
        end)

        it("runs a `spirit` and `share` aura at M + m x S in and out of the window", function()
            shaped({ spirit = 10, mp5 = 12, share = 0.5 }, { { aura = "surge", spirit = 16, share = 1 } })
            I.AuraModel(1, 1, 10, 30, 1, 10, 0)
            I.ResourceShift(1, -100, 10, Obs.CastSuccess)
            assert.are.same({ 322, 322, 22, 12 }, {
                VS.Regen(MANA, 12).est,
                VS.Regen(MANA, 16).est,
                VS.Regen(MANA, 31).est,
                VS.Regen(MANA, 31, VS.CASTING).est,
            })
        end)

        it("takes the spirit regen from the mp5 part when the static share is all of it (shortcut: no mp5)", function()
            shaped({ spirit = 0, mp5 = 20, share = 1 }, { { aura = "surge", spirit = 16, share = 1 } })
            I.AuraModel(1, 1, 10, 30, 1, 10, 0)
            I.ResourceShift(1, -100, 10, Obs.CastSuccess)
            assert.are.same({ 320, 320 }, { VS.Regen(MANA, 12).est, VS.Regen(MANA, 16).est })
        end)

        -- (L2382) a full static share with gear mp5: the slot learns one rate M + S (both reads hold all of it), so a
        -- x 16 spirit entry must boost the declared S (`spiritRegen`) only, never M. Truth here M 4, S 27.75: 448 a
        -- second under the entry. The bounds are checked every 0.1 s of an 8 s entry, inside and outside the window.
        describe("a full share with gear mp5 and a declared spirit regen (L2382)", function()
            local function full(spiritRegen, mp5)
                boot({
                    abilities = {},
                    abilityIds = {},
                    abilitySlot = {},
                    resources = {
                        {
                            key = "mana",
                            type = MANA,
                            token = "MANA",
                            max = 20000,
                            rest = true,
                            fsr = { spirit = 0, mp5 = mp5 or 31.75, share = 1, spiritRegen = spiritRegen },
                            mult = { { aura = "surge", spirit = 16, share = 1 } },
                        },
                    },
                    auras = { { key = "surge", id = 1021 } },
                    auraIds = { { 1021 } },
                    talents = {},
                    units = { "player", "target" },
                })
                I.Settle(10)
            end

            -- pinned at 1000 at 10, a spend of 100 (the window to 15), the entry 10 to 18; `rate` the truth's, `after`
            -- its rate after the entry (default `rate`); reads (exact pins at the truth) at the `pins` steps of 0.1 s
            -- after 10, for `n` steps (default 80). Returns the worst lo - truth and truth - hi, then the same of the
            -- regen rate (VS.Regen) against the truth's, away from the entry's end.
            local function run(rate, pins, n, after)
                read(10, 1000)
                I.ResourceShift(1, -100, 10, Obs.CastSuccess)
                I.AuraModel(1, 1, 10, 18, 1, 10, 0)
                after = after or rate
                local over, under, rOver, rUnder = -math.huge, -math.huge, -math.huge, -math.huge
                for i = 1, n or 80 do
                    local t = 10 + i / 10
                    local truth = t <= 18 and 900 + rate * (t - 10) or 900 + rate * 8 + after * (t - 18)
                    if pins and pins[i] then
                        read(t, truth)
                    else
                        I.Settle(t)
                    end
                    local p = VS.Power(MANA, t)
                    over = math.max(over, p.lo - truth)
                    under = math.max(under, truth - p.hi)
                    if math.abs(t - 18) > 0.05 then
                        local g, want = VS.Regen(MANA, t), t < 18 and rate or after
                        rOver, rUnder = math.max(rOver, g.lo - want), math.max(rUnder, want - g.hi)
                    end
                end
                return over, under, rOver, rUnder
            end

            it("holds lo <= truth <= hi every 0.1 s, the estimate on the truth", function()
                full(27.75)
                local over, under = run(4 + 16 * 27.75)
                assert.is_true(over <= 1e-6, "lo over the truth by " .. over)
                assert.is_true(under <= 1e-6, "hi under the truth by " .. under)
                within(448, VS.Regen(MANA, 12).est)
                within(448, VS.Regen(MANA, 16).est)
            end)

            -- (review minor 2) seeded off the truth (30 for M + S = 31.75): a pin pair inside the entry teaches nothing
            -- (I1: its sample carries the declared S's error), one after it measures M + S
            it("keeps the learned rate over a pin pair inside the entry and measures M + S after it", function()
                full(27.75, 30)
                local over, under = run(4 + 16 * 27.75, { [20] = true, [40] = true })
                assert.is_true(over <= 1e-6 and under <= 1e-6, over .. " " .. under)
                assert.are.equal(30, I.res.regE[1]) -- the pair 12 -> 14 (inside the window, before its end's sync)
                I.Settle(19)
                I.ResourceShift(1, -100, 19, Obs.CastSuccess) -- a window to 24: outside one a full share measures nothing
                local v = 900 + 448 * 8 + 31.75 * 2 - 100
                read(20, v)
                read(22, v + 2 * 31.75)
                within(30 + I.ALPHA * (31.75 - 30), I.res.regE[1]) -- the pair 20 -> 22
            end)

            -- (review I1) the declared S 10% off the truth's (M + S still 31.75), pin pairs at 12 and 14 inside the
            -- entry: each bound holds, the position's and the rate's, inside the entry and after it to 25 s
            for _, case in ipairs({ { "under", 0.9 * 27.75 }, { "over", 27.75 / 0.9 } }) do
                it("holds both bounds past the entry with pins inside it, the true S 10% " .. case[1], function()
                    full(27.75)
                    local s = case[2]
                    local over, under, rOver, rUnder = run(31.75 - s + 16 * s, { [20] = true, [40] = true }, 150, 31.75)
                    assert.is_true(over <= 1e-6, "lo over the truth by " .. over)
                    assert.is_true(under <= 1e-6, "hi under the truth by " .. under)
                    assert.is_true(rOver <= 1e-6, "lo's rate over the truth's by " .. rOver)
                    assert.is_true(rUnder <= 1e-6, "hi's rate under the truth's by " .. rUnder)
                end)
            end

            it("holds both bounds when the true S is 10% under the declared one (read at the combat start)", function()
                local S = 0
                full(function()
                    return S > 0 and S or nil
                end)
                S = 27.75
                obs(Obs.CombatStart, 10, 0, 0, 0)
                I.Fold(10, false)
                local s = 0.9 * 27.75 -- the truth's S, and M = 31.75 - S
                local over, under = run(31.75 - s + 16 * s)
                assert.is_true(over <= 1e-6, "lo over the truth by " .. over)
                assert.is_true(under <= 1e-6, "hi under the truth by " .. under)
            end)

            it("keeps today's rate with no valid declaration (absent, not a number, 0 or less)", function()
                for _, v in ipairs({ false, "27.75", -1 }) do
                    full(v or nil)
                    I.AuraModel(1, 1, 10, 18, 1, 10, 0)
                    assert.are.equal(16 * 31.75, VS.Regen(MANA, 12).est)
                end
                -- and today's learning: a pin pair inside the entry measures 448 / 16 = 28 as the whole rate
                full(nil)
                run(4 + 16 * 27.75, { [20] = true, [40] = true })
                within(31.75 + I.ALPHA * (28 - 31.75), I.res.regE[1])
            end)
        end)

        -- the game credits regen in ticks, so a rate change (an entry's edge) lands on a grid the belief does not see:
        -- the interval across it is off by up to a tick of the new rate (a replay's first channel tick, 55 mana
        -- under a x 16 entry, cut the spirit part 11.43 -> 10.58)
        it("takes no measurement across a regen entry's edge, and measures inside it", function()
            shaped({ spirit = 10, mp5 = 12, share = 0.5 }, { { aura = "surge", spirit = 16, share = 1 } })
            read(10, 500)
            I.ResourceShift(1, -100, 10, Obs.CastSuccess) -- the window to 15
            I.AuraModel(1, 1, 11.5, 30, 1, 11.5, 0) -- surge from 11.5: 2 + 16 x 20 = 322 a second
            local v = 400 + 12 * 1.5 + 322 * 0.4 -- the game's tick at 12 not yet in: a tenth of a second short
            read(12, v)
            assert.are.same({ 12, 10 }, { I.res.regE[1], I.res.spE[1] })
            -- a second inside it: spirit weight (16 - 0.5) / 0.5 = 31, so 31 more is a spirit part of 11
            read(13, v + 322 + 31)
            local sp = 10 + I.ALPHA * 1
            within(sp, I.res.spE[1])
            assert.are.equal(12, I.res.regE[1])
            -- its end, swept from the record before the next pin (a fall by time keeps fellAt), measures nothing
            I.AuraModel(1, 1, 11.5, 13.5, 1, 13, 0)
            I.Settle(14)
            assert.are.equal(0, I.auras.exp0[1][1])
            read(15, v + 322 + 31 + (12 + sp * 31) * 0.5 + 12 * 1.5 + 60) -- a tick of it more than the model's
            within(sp, I.res.spE[1])
            assert.are.equal(12, I.res.regE[1])
        end)

        it(
            "takes no measurement from an interval starting at an entry's edge (the pin at the cast's instant)",
            function()
                shaped({ spirit = 10, mp5 = 12, share = 0.5 }, { { aura = "surge", spirit = 16, share = 1 } })
                read(10, 500)
                I.ResourceShift(1, -100, 10, Obs.CastSuccess) -- the window to 15
                read(11, 412)
                I.AuraModel(1, 1, 11, 30, 1, 11, 0) -- surge from 11, the pin's own instant
                read(12, 412 + 322 * 0.9) -- the game's first tick after 11 not yet in
                assert.are.same({ 12, 10 }, { I.res.regE[1], I.res.spE[1] })
            end
        )

        -- (band-edge fix round 1, MM Turret seed 2) a band pair is folded after its stamp: an entry that fell between
        -- the pair's end and the fold is gone from the window spans reads, so its share would be booked as mp5 (the
        -- floor's rate then climbs faster than the truth: 25 a second for 15.4)
        it("takes no measurement from a band pair whose entry fell between the pair's end and its fold", function()
            shaped({ spirit = 10, mp5 = 12 }, { { aura = "focus", share = 0.5 } })
            read(10, 500)
            I.ResourceShift(1, -100, 10, Obs.CastSuccess) -- the window to 15: 12 + 0.5 x 10 = 17 with focus
            I.AuraModel(1, 2, 9, 12.96, 1, 9, 0) -- focus up 9 to 12.96
            local function cell(stamp, lo)
                if I.log.n > 0 and I.bandT[1] ~= stamp then
                    I.Fold(stamp - 1e-9, false)
                end
                I.bandT[1], I.bandShows[1] = stamp, 1 / 6
                I.Settle(stamp + 0.05) -- the fold's sweep first, as the harness's (fellAt = the fold's clock)
                obs(Obs.Band, stamp + 0.05, 1, lo, lo + 25)
                I.Fold(stamp + 0.05, false)
            end
            cell(10.2, 400) -- the first band: no pair
            cell(10 + 25 / 17, 425) -- the crossing that starts the pair
            cell(10 + 50 / 17, 450) -- 12.941: folded at 12.991, after focus fell
            assert.are.equal(0, I.auras.exp0[1][2])
            assert.are.equal(12, I.res.regE[1])
            assert.is_true(I.res.regL[1] <= 12, I.res.regL[1])
        end)

        -- (band-edge round 2, the fsr branch Elemental seed 3 runs) pairs inside the window, each with its first end a
        -- step late, read the mp5 part high: its floor rate stays at or under the truth (12) while its estimate learns
        it(
            "keeps the mp5 part's floor rate at or under the truth over in-window pairs each read a step short",
            function()
                shaped({ spirit = 10, mp5 = 12 })
                read(10, 500)
                local function cell(stamp, lo)
                    if I.log.n > 0 and I.bandT[1] ~= stamp then
                        I.Fold(stamp - 1e-9, false)
                    end
                    I.bandT[1], I.bandShows[1] = stamp, 1 / 6
                    I.Settle(stamp + 0.05)
                    obs(Obs.Band, stamp + 0.05, 1, lo, lo + 25)
                    I.Fold(stamp + 0.05, false)
                end
                local late, cross = 0.09, 25 / 12 -- a cell at the truth's 12 a second
                for k = 1, 6 do
                    local t = 20 * k
                    I.Settle(t)
                    I.ResourceShift(1, -100, t, Obs.CastSuccess) -- the window to t + 5
                    cell(t + 0.2, 400) -- under the last band: no pair
                    cell(t + 0.2 + cross + late, 425) -- the pair's first end, stamped late
                    cell(t + 0.2 + 2 * cross, 450) -- its second, on time, inside the window
                end
                assert.is_true(I.res.regE[1] > 12, I.res.regE[1])
                assert.is_true(I.res.regL[1] <= 12, I.res.regL[1])
            end
        )

        -- (band-edge round 3) the spirit branch (high / b): pairs outside the window, each with its first end a step
        -- late, read the spirit part high; its floor rate stays at or under the truth (10), the mp5 part untouched
        it(
            "keeps the spirit part's floor rate at or under the truth over pairs outside the window read a step short",
            function()
                shaped({ spirit = 10, mp5 = 12 })
                read(10, 100)
                local function cell(stamp, lo)
                    if I.log.n > 0 and I.bandT[1] ~= stamp then
                        I.Fold(stamp - 1e-9, false)
                    end
                    I.bandT[1], I.bandShows[1] = stamp, 1 / 6
                    I.Settle(stamp + 0.05)
                    obs(Obs.Band, stamp + 0.05, 1, lo, lo + 25)
                    I.Fold(stamp + 0.05, false)
                end
                local late, cross = 0.09, 25 / 22 -- a cell at the truth's 12 + 10 a second
                for k = 1, 6 do
                    local t, lo = 20 * k, 100 * k
                    cell(t, lo) -- a jump: no pair
                    cell(t + cross + late, lo + 25) -- the pair's first end, stamped late
                    cell(t + 2 * cross, lo + 50) -- its second, on time
                end
                assert.are.equal(12, I.res.regE[1])
                assert.is_true(I.res.spE[1] > 10, I.res.spE[1])
                assert.is_true(I.res.spL[1] <= 10, I.res.spL[1])
            end
        )

        -- (WLK-T, L2234: a 20-fight loop's floor over the truth) a usable flip pins at the cost, but its yes may come up to
        -- the answers' lag (usable.shows) plus a regen step (band.stamp) after the value's own crossing: a pair whose
        -- first yes is that late reads the rate high, and its floor side reads with that lateness (as a band pair's)
        local CHEAP, DEAR = 1, 2
        local function costed(fsr, cheap, dear)
            boot({
                abilities = { { key = "cheap", spend = cheap }, { key = "dear", spend = dear } },
                abilityIds = { { 1001 }, { 1002 } },
                abilitySlot = { 1, 1 },
                resources = { { key = "mana", type = MANA, token = "MANA", max = 1000, rest = true, fsr = fsr } },
                auras = {},
                auraIds = {},
                talents = {},
                units = { "player", "target" },
            })
            I.Settle(10)
        end
        local function flip(a, cross, late) -- the short answer a frame before the crossing, the yes `late` after it
            obs(Obs.Usable, cross - 0.05, a, 0, 1)
            I.Fold(cross - 0.05, false)
            obs(Obs.Usable, cross + late, a, 1, 0)
            I.Fold(cross + late, false)
        end

        it(
            "keeps the mp5 part's floor rate at or under the truth over in-window flip pairs whose first yes is late",
            function()
                costed({ spirit = 10, mp5 = 12 }, 200, 215)
                read(10, 500)
                local v = 500 + 22 * 10 -- the truth at 20, no window
                for k = 1, 6 do
                    local t = 20 * k
                    I.Settle(t)
                    I.ResourceShift(1, 194 - v, t, Obs.CastSuccess) -- 194, the window to t + 5: 12 a second
                    flip(CHEAP, t + 0.5, 0.09) -- the pair's first end, late
                    flip(DEAR, t + 1.75, 0) -- its second, on time
                    v = 194 + 12 * 5 + 22 * 15
                end
                assert.is_true(I.res.regE[1] > 12, I.res.regE[1])
                assert.is_true(I.res.regL[1] <= 12 + 1e-9, I.res.regL[1]) -- at the truth at most (a float's noise)
            end
        )

        -- (L2248: Feral's Shifting Power at 37.25, a regen step landing right after its short answer) our cast succeeds
        -- over a short answer's top: the pool after the spend keeps the regen the answer may have lagged (L2243), so the
        -- range holds the truth (the step) instead of closing under it until the next pin
        it("keeps a short answer's lagged regen through our spend over it (L2248)", function()
            costed({ spirit = 10, mp5 = 12 }, 200, 215)
            read(20, 190)
            obs(Obs.Usable, 20.8, CHEAP, 0, 1) -- short at 200: the believed 190 + 0.8 s of regen cut to the cost
            I.Fold(20.8, false)
            I.ResourceShift(1, -200, 20.85, Obs.CastSuccess) -- our cast over it: the truth was at least 200
            I.Fold(20.85, false)
            local e = VS.Power(MANA, 20.85)
            local rate = VS.Regen(MANA, 20.85).est
            assert.is_true(e.hi >= rate * (I.GAIN_SHOWS + I.BAND_STAMP) - 1e-9, tostring(e.hi) .. " " .. rate)
        end)

        it("keeps the mp5 part's floor rate of on-time in-window flip pairs at the estimate less its spread", function()
            costed({ spirit = 10, mp5 = 12 }, 200, 215)
            read(10, 500)
            local v = 500 + 22 * 10
            for k = 1, 6 do
                local t = 20 * k
                I.Settle(t)
                I.ResourceShift(1, 194 - v, t, Obs.CastSuccess) -- 194, the window to t + 5: 12 a second
                flip(CHEAP, t + 0.5, 0) -- both ends on time
                flip(DEAR, t + 1.75, 0)
                v = 194 + 12 * 5 + 22 * 15
            end
            within(12, I.res.regE[1], 1e-9)
            within(12 - 12 * I.REGEN_SPREAD_MIN, I.res.regL[1], 1e-9)
        end)

        -- (WLK-U, L2234 review finding 3) the first end's lateness accrued outside the window (the full rate) while the
        -- pair's interval holds window time: its overshoot is the full rate over that lateness, more than the
        -- interval's average rate covers; the spirit part's floor rate stays at or under the truth (10)
        for _, late in ipairs({ 0.1, 0.15, 0.2 }) do
            it(
                "keeps the spirit part's floor rate at or under the truth over a mixed window, yes "
                    .. late
                    .. " s late",
                function()
                    costed({ spirit = 10, mp5 = 2 }, 200, 300)
                    for k = 1, 8 do
                        local t = 30 * k
                        I.Settle(t)
                        read(t, 100) -- out of the window: 12 a second
                        local cross = t + 100 / 12
                        local yes = cross + late
                        obs(Obs.Usable, yes - 0.14, CHEAP, 0, 1) -- a stale short (after the crossing at 0.15 and 0.2)
                        I.Fold(yes - 0.14, false)
                        obs(Obs.Usable, yes, CHEAP, 1, 0) -- the first end, late
                        I.Fold(yes, false)
                        local s = yes + 0.5 -- a spend 0.5 s later: the window to s + 5, the pool 12 under the cost at its end
                        I.Settle(s)
                        I.ResourceShift(1, -(200 + 12 * late + 6 - 178), s, Obs.CastSuccess)
                        flip(CHEAP, s + 6, 0) -- the second end, on time, 1 s after the window
                    end
                    assert.is_true(I.res.spL[1] <= 10, I.res.spL[1])
                end
            )
        end

        it("keeps the spirit part's floor rate at or under the truth over flip pairs outside the window", function()
            costed({ spirit = 10, mp5 = 12 }, 200, 230)
            for k = 1, 6 do
                local t = 20 * k
                read(t, 194) -- an exact read: its pin is no flip
                flip(CHEAP, t + 6 / 22, 0.09) -- 22 a second: the first end, late
                flip(DEAR, t + 36 / 22, 0)
            end
            assert.are.equal(12, I.res.regE[1])
            assert.is_true(I.res.spE[1] > 10, I.res.spE[1])
            assert.is_true(I.res.spL[1] <= 10, I.res.spL[1])
        end)

        -- (band-edge review finding 4) a read is a fact: it clears each part's read-high (Q) with its EMA
        it("clears each part's read-high at an out-of-combat regen read", function()
            I.res.regQ[1], I.res.spQ[1] = 1, 2
            obs(Obs.Read, 12, 1, 3, I.ReadOf.Regen)
            obs(Obs.Read, 12, 1, 11, I.ReadOf.RegenSpirit)
            I.Fold(12, false)
            assert.are.same({ 3, 11, 0, 0 }, { I.res.regE[1], I.res.spE[1], I.res.regQ[1], I.res.spQ[1] })
        end)

        -- (band-edge review finding 4) a stamp's k: in-window pairs under an `mp5` entry (5 a second, up throughout)
        -- read the mp5 part high; the entries' k over the measured dt, the cell over dt + band.stamp
        it("keeps the mp5 part's floor rate at or under the truth over in-window pairs under an `mp5` entry", function()
            shaped({ spirit = 10, mp5 = 12 }, { { aura = "spring", mp5 = 5 } })
            I.AuraModel(1, 3, 5, 1000, 1, 5, 0) -- spring up 5 to 1000
            read(10, 500)
            local function cell(stamp, lo)
                if I.log.n > 0 and I.bandT[1] ~= stamp then
                    I.Fold(stamp - 1e-9, false)
                end
                I.bandT[1], I.bandShows[1] = stamp, 1 / 6
                I.Settle(stamp + 0.05)
                obs(Obs.Band, stamp + 0.05, 1, lo, lo + 25)
                I.Fold(stamp + 0.05, false)
            end
            local late, cross = 0.09, 25 / 17 -- a cell at the truth's 12 + 5 a second
            for k = 1, 6 do
                local t = 20 * k
                I.Settle(t)
                I.ResourceShift(1, -100, t, Obs.CastSuccess) -- the window to t + 5
                cell(t + 0.2, 400) -- under the last band: no pair
                cell(t + 0.2 + cross + late, 425) -- the pair's first end, stamped late
                cell(t + 0.2 + 2 * cross, 450) -- its second, on time, inside the window
            end
            assert.is_true(I.res.regE[1] > 12, I.res.regE[1])
            assert.is_true(I.res.regL[1] <= 12, I.res.regL[1])
        end)

        -- (L1967, probe L1800 p111) the first server sync after the rule's end pays the interval since the sync before
        -- at the new rate: the value jumps (up to 2.02 s x the rate change) at a sync up to 2.13 s after the end, so a
        -- pair that may hold that sync reads the spirit part high; no stamp allowance covers it
        it("measures no pair that may hold the first server sync after the rule's end (L1967)", function()
            shaped({ spirit = 10, mp5 = 2 })
            read(10, 100)
            local function cell(stamp, lo)
                if I.log.n > 0 and I.bandT[1] ~= stamp then
                    I.Fold(stamp - 1e-9, false)
                end
                I.bandT[1], I.bandShows[1] = stamp, 1 / 6
                I.Settle(stamp + 0.05)
                obs(Obs.Band, stamp + 0.05, 1, lo, lo + 25)
                I.Fold(stamp + 0.05, false)
            end
            for k = 1, 6 do
                local t = 20 * k
                I.Settle(t)
                I.ResourceShift(1, -100, t, Obs.CastSuccess) -- the window to t + 5
                cell(t + 0.2, 400) -- a fall: no pair
                cell(t + 5.3, 425) -- out of the rule: the pair's first end, on time
                cell(t + 5.3 + 19 / 12, 450) -- the sync at t + 6 paid 6 more: 19 of the cell at 12 a second
            end
            assert.is_true(I.res.spL[1] <= 10, I.res.spL[1])
        end)

        -- (L1967 round 2) the jump only lifts a pair's gain: a pair that may hold the sync bounds the spirit part from
        -- above, so it may lower the floor or raise the top, never move the estimate. Skipped whole, a steady caster whose every
        -- out-of-rule pair ends within regen.sync of a rule's end learned nothing: its floor sat on the declared estimate
        -- with no spread (MM Turret shipped seed 19: 0.12 over the truth for 22 polls after a rule start's step)
        it("only widens the range from a pair that may hold the sync (L1967)", function()
            shaped({ spirit = 10, mp5 = 2 })
            obs(Obs.Read, 9, 1, 2, I.ReadOf.Regen) -- the out-of-combat read: both parts exact, no spread
            obs(Obs.Read, 9, 1, 10, I.ReadOf.RegenSpirit)
            read(10, 100)
            local function cell(stamp, lo)
                if I.log.n > 0 and I.bandT[1] ~= stamp then
                    I.Fold(stamp - 1e-9, false)
                end
                I.bandT[1], I.bandShows[1] = stamp, 1 / 6
                I.Settle(stamp + 0.05)
                obs(Obs.Band, stamp + 0.05, 1, lo, lo + 25)
                I.Fold(stamp + 0.05, false)
            end
            for k = 1, 6 do
                local t = 20 * k
                I.Settle(t)
                I.ResourceShift(1, -100, t, Obs.CastSuccess) -- the window to t + 5
                cell(t + 0.2, 400) -- a fall: no pair
                cell(t + 5.3, 425) -- out of the rule: the pair's first end
                -- the cell takes 25 / 12 = 2.083 s; its stamps read it 2.0 or 2.2 (the spirit part 10.5 or 9.36), each
                -- pair ending before the sync window's end (t + 7.133) is out
                cell(t + 5.3 + (k % 2 == 0 and 2.0 or 2.2), 450)
            end
            local R = I.res
            assert.is_true(R.spL[1] < 9.9, R.spL[1])
            assert.are.equal(10, R.spE[1])
            assert.is_true(R.spH[1] >= 10, R.spH[1])
        end)

        -- (band-edge review finding 4) the spirit branch with regE off the truth, on the side the bound covers: the
        -- mp5 part's truth 11.5 under regE 12, so each spirit sample reads low by the gap; spL stays under 10
        it("keeps the spirit part's floor rate at or under the truth with regE over the mp5 part's truth", function()
            shaped({ spirit = 10, mp5 = 12 })
            read(10, 100)
            local function cell(stamp, lo)
                if I.log.n > 0 and I.bandT[1] ~= stamp then
                    I.Fold(stamp - 1e-9, false)
                end
                I.bandT[1], I.bandShows[1] = stamp, 1 / 6
                I.Settle(stamp + 0.05)
                obs(Obs.Band, stamp + 0.05, 1, lo, lo + 25)
                I.Fold(stamp + 0.05, false)
            end
            local late, cross = 0.09, 25 / 21.5 -- a cell at the truth's 11.5 + 10 a second
            for k = 1, 6 do
                local t, lo = 20 * k, 100 * k
                cell(t, lo) -- a jump: no pair
                cell(t + cross + late, lo + 25) -- the pair's first end, stamped late
                cell(t + 2 * cross, lo + 50) -- its second, on time
            end
            assert.are.equal(12, I.res.regE[1])
            assert.is_true(I.res.spE[1] > 10, I.res.spE[1])
            assert.is_true(I.res.spL[1] <= 10, I.res.spL[1])
        end)

        it("multiplies overlapping `spirit` auras and adds their shares", function()
            shaped(
                { spirit = 10, mp5 = 2 },
                { { aura = "surge", spirit = 2 }, { aura = "focus", spirit = 3, share = 0.5 } }
            )
            I.AuraModel(1, 1, 10, 30, 1, 10, 0)
            I.AuraModel(1, 2, 10, 30, 1, 10, 0)
            I.ResourceShift(1, -100, 10, Obs.CastSuccess)
            assert.are.same({ 32, 62 }, { VS.Regen(MANA, 12).est, VS.Regen(MANA, 16).est })
        end)

        it("integrates a regen aura applied mid-interval and the window's end inside it", function()
            shaped({ spirit = 10, mp5 = 2 }, { { aura = "focus", share = 0.5 } })
            read(10, 500)
            I.ResourceShift(1, -100, 10, Obs.CastSuccess) -- the window to 15
            I.AuraModel(1, 2, 12, 30, 1, 12, 0) -- focus from 12
            within(400 + 2 * 2 + 7 * 3 + 12 * 1, VS.Power(MANA, 16).est) -- 10-12 mp5, 12-15 + half the spirit, 15-16 all
        end)

        it("keeps a `share` aura's gain out of the calibration, its seconds weighing the spirit part", function()
            shaped({ spirit = 10, mp5 = 0 }, { { aura = "focus", share = 0.5 } })
            read(10, 500)
            I.ResourceShift(1, -100, 10, Obs.CastSuccess)
            I.AuraModel(1, 2, 9, 30, 1, 10, 0) -- up before the pin (an edge at its instant would measure nothing)
            read(14, 400 + 5.5 * 4) -- 11 a second of spirit, half of it in the window
            within(10 + I.ALPHA * 1, I.res.spE[1])
            assert.are.equal(0, I.res.regE[1])
        end)

        it("adds an `mp5` aura's rate in both windows, out of the calibration and out of the read", function()
            shaped({ spirit = 10, mp5 = 2 }, { { aura = "spring", mp5 = 5 } })
            I.AuraModel(1, 3, 10, 300, 1, 10, 0)
            read(10, 500)
            I.ResourceShift(1, -100, 10, Obs.CastSuccess)
            assert.are.same({ 7, 17 }, { VS.Regen(MANA, 12).est, VS.Regen(MANA, 16).est })
            read(14, 400 + 7 * 4)
            assert.are.same({ 2, 10 }, { I.res.regE[1], I.res.spE[1] })
            local api = fake.new()
            I.api = api
            VS.Start(api)
            api.ctl.auras.player.HELPFUL[1] = { spellId = 1023, expirationTime = 300, applications = 0 }
            api.ctl.regen[MANA] = { 18, 8 } -- the client's pair with the aura's 5 inside both: mp5 3, spirit 10
            api.ctl.Tick(105)
            S.RunPolls(105)
            I.Fold(105, false)
            assert.are.same({ 3, 10 }, { I.res.regE[1], I.res.spE[1] })
        end)

        it("clamps an out-of-combat read at 0 when a believed-up `mp5` aura exceeds the game's rate", function()
            shaped({ spirit = 10, mp5 = 2 }, { { aura = "spring", mp5 = 5 } })
            local api = fake.new()
            I.api = api
            VS.Start(api)
            I.AuraModel(1, 3, 100, 300, 1, 100, 0) -- believed up; the game dropped it
            api.ctl.regen[MANA] = { 13, 3 } -- mp5 3, spirit 10: 3 - 5 would store -2
            api.ctl.Tick(105)
            S.RunPolls(105)
            I.Fold(105, false)
            assert.are.same({ 0, 0, 0 }, { I.res.regE[1], I.res.regL[1], I.res.regH[1] })
        end)

        it("advances an `mp5` aura's gain on a slot whose learned parts are both 0, as VS.Power projects it", function()
            shaped({ spirit = 0, mp5 = 0 }, { { aura = "spring", mp5 = 5 } })
            I.AuraModel(1, 3, 10, 300, 1, 10, 0)
            I.ResourceShift(1, -500, 10, Obs.CastSuccess)
            local projected = VS.Power(MANA, 12).est
            I.Settle(12)
            assert.are.same({ 510, 510 }, { projected, VS.Power(MANA, 12).est })
        end)

        it("takes no out-of-combat read while a `spirit` or `share` aura is up", function()
            shaped({ spirit = 10, mp5 = 12, share = 0.5 }, { { aura = "surge", spirit = 16, share = 1 } })
            local api = fake.new()
            I.api = api
            VS.Start(api)
            I.AuraModel(1, 1, 100, 130, 1, 100, 0)
            api.ctl.auras.player.HELPFUL[1] = { spellId = 1021, expirationTime = 130, applications = 0 }
            api.ctl.regen[MANA] = { 322, 322 }
            api.ctl.Tick(105)
            S.RunPolls(105)
            I.Fold(105, false)
            assert.are.same({ 12, 10 }, { I.res.regE[1], I.res.spE[1] })
        end)

        -- aura audit C9: a share-only entry (a regen-while-casting aura, Mage Armor) mixes the client's pair by a known
        -- share s, so an out-of-combat read unmixes it: casting M + (c + s)S, the rest (1 - c - s)S. At c + s >= 1 the
        -- pair holds only the total, which rescales the stored split.
        local function readPair(t, idle, act)
            local api = fake.new()
            I.api = api
            VS.Start(api)
            I.AuraModel(1, 2, 100, 1e6, 1, 100, 0) -- focus up
            api.ctl.auras.player.HELPFUL[1] = { spellId = 1022, expirationTime = 1e6, applications = 0 }
            api.ctl.regen[MANA] = { idle, act }
            api.ctl.Tick(t)
            S.RunPolls(t)
            I.Fold(t, false)
        end

        it("unmixes an out-of-combat read under a share-only entry and calibrates both parts (C9)", function()
            shaped({ spirit = 10, mp5 = 12, share = 0.5 }, { { aura = "focus", share = 0.25 } })
            readPair(105, 28, 22) -- truth M 4, S 24: idle M + S, casting M + 0.75 S
            within(16, I.res.regE[1]) -- M + cS
            within(12, I.res.spE[1]) -- (1 - c)S
        end)

        it("clears each part's read-high at an unmixed pair (C9; band-edge review finding 4)", function()
            shaped({ spirit = 10, mp5 = 12, share = 0.5 }, { { aura = "focus", share = 0.25 } })
            I.res.regQ[1], I.res.spQ[1] = 1, 2
            readPair(105, 28, 22)
            assert.are.same({ 0, 0 }, { I.res.regQ[1], I.res.spQ[1] })
        end)

        it("rescales the stored split by the total when the shares reach all of the spirit regen (C9)", function()
            shaped({ spirit = 10, mp5 = 12, share = 0.5 }, { { aura = "focus", share = 0.5 } })
            readPair(105, 33, 33) -- the total only: 22 stored, 33 read
            within(18, I.res.regE[1])
            within(15, I.res.spE[1])
        end)

        it("allocates nothing with regen auras up over 1000 spends, advances and projections", function()
            shaped({ spirit = 10, mp5 = 12, share = 0.5 }, {
                { aura = "surge", spirit = 16, share = 1 },
                { aura = "spring", mp5 = 5 },
                { aura = "focus", mult = 2 },
            })
            I.AuraModel(1, 1, 10, 1e6, 1, 10, 0)
            I.AuraModel(1, 3, 10, 1e6, 1, 10, 0)
            local t = 10
            local bytes = alloc.bytes(function()
                t = t + 1
                I.ResourceShift(1, -1, t, Obs.CastSuccess)
                I.Settle(t + 0.5)
                VS.Power(MANA, t + 6)
                VS.Regen(MANA, t + 6)
            end, 1000)
            assert.are.equal(0, bytes)
        end)

        -- One channel ability (index 1) for the Channel observations (Families/Casts.lua).
        local function bootChannel(fsr, decayInterval, max, maxMods)
            boot({
                abilities = { { key = "chan", spend = 100 }, { key = "chan_b", spend = 100 } },
                abilityIds = { { 1001 }, { 1002 } },
                abilitySlot = { 1, 1 },
                resources = {
                    {
                        key = "mana",
                        type = MANA,
                        token = "MANA",
                        max = max or 1000,
                        maxMods = maxMods,
                        rest = true,
                        fsr = fsr or { spirit = 10, mp5 = 2 },
                        decayInterval = decayInterval,
                    },
                },
                auras = {},
                auraIds = {},
                talents = {},
                units = { "player", "target" },
            })
            I.Settle(10)
        end

        it("holds the window to a paid channel's end, either event order, and to its stop when clipped", function()
            bootChannel()
            I.ResourceShift(1, -100, 10, Obs.CastSuccess)
            obs(Obs.ChannelStart, 10, 1, 18, 0) -- an 8 s channel from 10 (a = ability index 1, b = its end)
            I.Fold(10, false)
            assert.are.equal(18, VS.FsrUntil(MANA))
            obs(Obs.ChannelStop, 16, 1, 0, 0)
            I.Fold(16, false)
            assert.are.equal(16, VS.FsrUntil(MANA))
            obs(Obs.ChannelStart, 30, 1, 38, 0)
            I.Fold(30, false)
            I.ResourceShift(1, -100, 30, Obs.CastSuccess) -- the spend after the start
            assert.are.equal(38, VS.FsrUntil(MANA))
            obs(Obs.ChannelUpdate, 32, 1, 40, 0) -- pushed back
            I.Fold(32, false)
            assert.are.equal(40, VS.FsrUntil(MANA))
            obs(Obs.ChannelStop, 40, 1, 0, 0)
            I.Fold(40, false)
            obs(Obs.ChannelStart, 50, 1, 58, 0) -- a free channel: no spend
            I.Fold(50, false)
            assert.are.equal(40, VS.FsrUntil(MANA))
            obs(Obs.ChannelStop, 52, 1, 0, 0) -- its stop holds nothing either
            I.Fold(52, false)
            assert.are.equal(40, VS.FsrUntil(MANA))
        end)

        it("ignores a stop or update of an older channel while a newer paid one holds the window", function()
            bootChannel()
            I.ResourceShift(1, -100, 10, Obs.CastSuccess)
            obs(Obs.ChannelStart, 10, 1, 18, 0)
            I.Fold(10, false)
            obs(Obs.ChannelStart, 20, 2, 28, 0) -- the next channel (ability 2), paid
            I.Fold(20, false)
            I.ResourceShift(1, -100, 20, Obs.CastSuccess)
            assert.are.equal(28, VS.FsrUntil(MANA))
            obs(Obs.ChannelStop, 21, 1, 0, 0) -- the old channel's late stop
            I.Fold(21, false)
            assert.are.equal(28, VS.FsrUntil(MANA))
            obs(Obs.ChannelUpdate, 22, 1, 40, 0) -- and its late update
            I.Fold(22, false)
            assert.are.equal(28, VS.FsrUntil(MANA))
            obs(Obs.ChannelStop, 24, 2, 0, 0) -- the new one's own clip: back to the 5 s rule
            I.Fold(24, false)
            assert.are.equal(25, VS.FsrUntil(MANA))
        end)

        it("ends the window at spend + 5 when the paid channel is clipped before it", function()
            bootChannel()
            I.ResourceShift(1, -100, 10, Obs.CastSuccess)
            obs(Obs.ChannelStart, 10, 1, 18, 0)
            I.Fold(10, false)
            obs(Obs.ChannelStop, 13, 1, 0, 0)
            I.Fold(13, false)
            assert.are.equal(15, VS.FsrUntil(MANA))
        end)

        it("credits the spirit part a late-folded clip freed: est as the timely fold's (GAP W)", function()
            local function est(late)
                bootChannel()
                obs(Obs.CombatStart, 10, 0, 0, 0)
                I.ResourceShift(1, -800, 10, Obs.CastSuccess)
                obs(Obs.ChannelStart, 10, 1, 18, 0)
                I.Fold(10, false)
                if late then
                    S.Direct(Obs.Moving, 16.142, 0, 1, 0) -- the next frame's observation, in the log first
                end
                obs(Obs.ChannelStop, 16, 1, 0, 0)
                I.Fold(16.2, false)
                return VS.Power(MANA, 30).est
            end
            local timely = est(false)
            assert.is_true(timely < 1000) -- not capped: the comparison means something
            within(timely, est(true))
        end)

        it("keeps the default maximum when `max` throws, and a throwing maxMod `when` holds nothing", function()
            local function bad()
                error("TacoDog: no stat yet")
            end
            bootChannel(nil, nil, bad, { { pct = 0.5, when = bad } })
            assert.are.equal(100, I.res.max[1])
        end)

        it("makes a throwing or non-finite `spirit`, `mp5` or `decayInterval` inert at the build", function()
            local function bad()
                error("TacoDog: no stat yet")
            end
            bootChannel({
                spirit = bad,
                mp5 = function()
                    return 0 / 0
                end,
            }, bad)
            assert.are.same({ 0, 0, 0 }, { I.res.spDecl[1], I.res.decl[1], I.res.decayIv[1] })
        end)
    end)

    -- (L2349, L1800 p111) the client pays mana regen in I.REGEN_STEP (0.1 s) steps at a phase the belief does not see:
    -- the floor counts only the whole steps since its last fact (strictly: a step stamped at the read may not show yet),
    -- the estimate and the top stay continuous. Mana 1000, spirit 10 / mp5 2 a second declared (the floor's rates 0.9 of
    -- them), spent to 500 at 10 from its maximum (the window to 15: only the mp5 part, a step `s` = 0.18 on the floor).
    describe("whole client steps on the mana floor (L2349)", function()
        local MANA = 0
        local s

        before_each(function()
            boot({
                abilities = {},
                abilityIds = {},
                abilitySlot = {},
                resources = {
                    {
                        key = "mana",
                        type = MANA,
                        token = "MANA",
                        max = 1000,
                        rest = true,
                        fsr = { spirit = 10, mp5 = 2 },
                    },
                },
                auras = {},
                auraIds = {},
                talents = {},
                units = { "player", "target" },
            })
            I.Settle(10)
            I.ResourceShift(1, -500, 10, Obs.CastSuccess)
            s = I.res.regL[1] * I.REGEN_STEP
        end)

        local function lo(t)
            return VS.Power(MANA, t).lo
        end

        it("counts no step before one has surely shown, then whole steps", function()
            within(0.18, s)
            within(500, lo(10.05))
            within(500, lo(10.1)) -- one step's time: its step may be stamped at the read
            within(500 + s, lo(10.15))
            within(500 + s, lo(10.2))
            within(500 + 2 * s, lo(10.25))
            within(500 + 2 * 0.25, VS.Power(MANA, 10.25).est) -- the estimate stays continuous
        end)

        it("reads the same after many small folds as after one read ahead", function()
            local ahead = lo(11.37)
            for k = 1, 23 do
                I.Settle(10 + k * 0.0583)
            end
            within(ahead, lo(11.37))
            within(500 + 13 * s, ahead)
        end)

        -- (CORE-REGEN r2 Feral trace) the client's steps keep their phase through a rate change (the pool keeps the
        -- steps it paid), so the floor carries its grid through the window's end: only the trailing part step is cut,
        -- no part step is dropped for good at the edge (that drifted Feral's floor 2.52 per 8 s cycle)
        it("carries the grid through a rate edge", function()
            local o = (lo(16.55) - lo(16.05)) / 0.5 -- the floor's rate outside the window, a second
            within(500 + 50 * s + o, lo(16.05)) -- 50 steps inside the window, 10 outside
            I.Settle(16.05)
            within(500 + 50 * s + o, lo(16.05)) -- the fold agrees
        end)

        -- (CORE-REGEN-120 review Minor 1) a read folded late counts its steps from the read's own time, not the fold's
        it("anchors a late read's step grid at the read's time", function()
            I.Fold(10, false) -- the clock runs (a first fold starts it at its first observation)
            I.Settle(12.5)
            obs(Obs.Read, 12.03, 1, 520, I.ReadOf.Resource) -- heard 0.47 s late
            I.Fold(12.5, false)
            within(520 + 4 * s, lo(12.5)) -- 4 whole steps since 12.03 (the 5th may show at 12.53): 520.720, not 520.846
            within(520 + 5 * s, lo(12.6))
            within(12.03, I.res.gridT[1])
        end)

        it("counts from a fact anew", function()
            I.Settle(12.03)
            obs(Obs.Read, 12.03, 1, 520, I.ReadOf.Resource)
            I.Fold(12.03, false)
            within(520, lo(12.08))
            within(520, lo(12.13))
            within(520 + s, lo(12.2))
        end)

        -- (L2349, controller 12-19) a late refund's floor regen over a past interval (Families/Now.lua) counts whole steps
        -- from the interval's start too: lo <= truth
        it("counts whole steps in the least regen over a past interval (I.RegenLo)", function()
            I.Settle(10.35)
            within(0, I.RegenLo(1, 10, 0.1)) -- one step's time: its step may be stamped at the interval's end
            within(s, I.RegenLo(1, 10, 0.15))
            within(3 * s, I.RegenLo(1, 10, 0.35))
            within(3 * s, I.RegenLo(1, 10.03, 0.35)) -- the grid runs from the interval's start, not from a fact
        end)

        -- (L2349, mp-120 review I-3: Arcane 108.6-120.0) a cast declaring a gain that may not come (Sudden Insight's
        -- roll, I.ResourceMayGain) on nearly every cast voids the regen windows, so a floor learned at the truth's rate
        -- (lo == est) climbs at it from a fact: a continuous floor sat up to a step (2.4 mana at 24/s) over the client's
        -- stepped pool for 11.5 s. Whole steps keep it at or under the pool at any step phase.
        it("keeps a truth-rate floor under the stepped pool while chance gains void the regen windows", function()
            boot({
                abilities = {},
                abilityIds = {},
                abilitySlot = {},
                resources = { { key = "mana", type = MANA, token = "MANA", max = 1000, regen = 24 } },
                auras = {},
                auraIds = {},
                talents = {},
                units = { "player", "target" },
            })
            I.Settle(108.5)
            obs(Obs.Read, 108.5, 1, 100, I.ReadOf.Resource) -- the Fire Blast's spend, read
            I.Fold(108.5, false)
            I.res.regE[1], I.res.regL[1], I.res.regH[1] = 24, 24, 24 -- learned at the truth's rate
            local cast = 108.6
            for k = 1, 57 do
                local t = 108.5 + k * 0.2 + 0.03
                if t >= cast then -- a cast every 0.9 s declares a chance gain (the top only)
                    I.ResourceMayGain(1, 50, cast)
                    cast = cast + 0.9
                end
                I.Settle(t)
                -- the least pool at any step phase: the whole steps surely shown since the read
                local pool = 100 + 2.4 * (math.ceil((t - 108.5) / I.REGEN_STEP - 1e-6) - 1)
                local lo = VS.Power(MANA, t).lo
                assert.is_true(lo <= pool + 1e-6, ("lo %.2f over the pool %.2f at %.2f"):format(lo, pool, t))
            end
        end)

        it("leaves a slot off mana continuous", function()
            boot({
                abilities = {},
                abilityIds = {},
                abilitySlot = {},
                resources = { { key = "energy", type = ENERGY, token = "ENERGY", max = 100, regen = 10 } },
                auras = {},
                auraIds = {},
                talents = {},
                units = { "player", "target" },
            })
            I.Settle(10)
            I.ResourceShift(1, -50, 10, Obs.CastSuccess)
            assert.is_true(VS.Power(ENERGY, 10.05).lo > VS.Power(ENERGY, 10).lo) -- within half a step
        end)
    end)

    -- L961/L963: the static share reads an aura our own cast moves (an armor's casting share); the stored pair is the
    -- game's, so only a change after it moves the parts: (c' - c) x S between casting M + cS and the spirit (1 - c)S.
    describe("a static share our own cast changes (spirit regen S 20, mp5 M 2)", function()
        local MANA = 0

        -- gear: the full share's gear mp5 M (then the mp5 part is M + S and the pack declares S, L2382)
        local function bootShare(full, share, gear)
            boot({
                abilities = {
                    {
                        key = "don",
                        now = function()
                            applyBuff("ward", 1800) -- luacheck: ignore 113 (the `now` context's verb)
                        end,
                    },
                    {
                        key = "doff",
                        now = function()
                            removeBuff("ward") -- luacheck: ignore 113 (the `now` context's verb)
                        end,
                    },
                },
                abilityIds = { { 1101 }, { 1102 } },
                abilitySlot = { 0, 0 },
                resources = {
                    {
                        key = "mana",
                        type = MANA,
                        token = "MANA",
                        max = 1000,
                        rest = true,
                        -- full: the ward's 0.5 on a talent's 0.5 (all of it: the mp5 part holds M + S, M 0)
                        fsr = {
                            spirit = full and 0 or 10,
                            mp5 = full and 20 + (gear or 0) or 12,
                            share = share or function()
                                return (buff.ward.up and 0.5 or 0) + (full and 0.5 or 0) -- luacheck: ignore 113
                            end,
                            spiritRegen = gear and 20 or nil,
                        },
                        mult = { { aura = "surge", spirit = 16, share = 1 } },
                    },
                },
                auras = { { key = "ward", id = 1021 }, { key = "surge", id = 1022 } },
                auraIds = { { 1021 }, { 1022 } },
                talents = {},
                units = { "player", "target" },
            })
            I.AuraModel(1, 1, 1, 1801, 1, 1, 0) -- worn before the pull
            I.Settle(10)
            obs(Obs.CombatStart, 10, 0, 0, 0)
            I.Fold(10, false)
        end

        local function parts()
            local R = I.res
            return { R.share[1], R.regE[1], R.spE[1], R.decl[1], R.spDecl[1] }
        end

        it("moves half of S from casting to the spirit part when our cast takes the ward off, and back", function()
            bootShare(false)
            assert.are.same({ 0.5, 12, 10, 12, 10 }, parts())
            obs(Obs.CastSuccess, 11, 2)
            I.Fold(11, false)
            assert.are.same({ 0, 2, 20, 2, 20 }, parts())
            assert.are.same({ 2, 22 }, { VS.Regen(MANA, 11, VS.CASTING).est, VS.Regen(MANA, 11, VS.NOT_CASTING).est })
            obs(Obs.CastSuccess, 12, 1)
            I.Fold(12, false)
            assert.are.same({ 0.5, 12, 10, 12, 10 }, parts())
            -- the interval across the change measures nothing
            assert.is_false(I.res.pinValid[1])
        end)

        -- (band-edge review finding 2) a share change reshares each part's read-high EMA (Q) with E: E - Q stays the
        -- reshared EMA of the samples' lower ends, so the next measurement's floor is exact
        it("reshares each part's read-high with E in combat: E - Q stays exact", function()
            bootShare(false)
            local R = I.res
            R.regQ[1], R.spQ[1] = 1, 2 -- earlier band pairs' read-highs: lows 11 and 8
            obs(Obs.CastSuccess, 11, 2) -- c 0.5 -> 0: S = 8 / 0.5 = 16, lows (11 - 8, 16)
            I.Fold(11, false)
            within(3, R.regE[1] - R.regQ[1])
            within(16, R.spE[1] - R.spQ[1])
            local v = VS.Power(MANA, 12).est
            obs(Obs.Read, 12, 1, v, I.ReadOf.Resource)
            I.Fold(12, false)
            obs(Obs.Read, 14, 1, v + 2 * 2 + 2 * 22, I.ReadOf.Resource) -- outside: the spirit part (48 - 2 x 2) / 2
            I.Fold(14, false)
            within(20 + I.ALPHA * 2, R.spE[1])
            within(16 + I.ALPHA * (22 - 16), R.spE[1] - R.spQ[1]) -- a pin: its high 0
        end)

        it("takes S from the mp5 part when the share was all of it (shortcut: M 0)", function()
            bootShare(true)
            assert.are.same({ 1, 20, 0, 20, 0 }, parts())
            obs(Obs.CastSuccess, 11, 2)
            I.Fold(11, false)
            assert.are.same({ 0.5, 10, 10, 10, 10 }, parts())
            I.AuraModel(1, 2, 12, 20, 1, 12, 0) -- a x 16 surge: M + 16 x S whatever the share
            assert.are.equal(320, VS.Regen(MANA, 13).est)
            obs(Obs.CastSuccess, 14, 1)
            I.Fold(14, false)
            assert.are.same({ 1, 20, 0, 20, 0 }, parts())
            assert.are.equal(320, VS.Regen(MANA, 15).est)
        end)

        -- (L2382) with gear mp5 the mp5 part is M + S: the declared S moves, each band's part taking the S end that
        -- keeps it on its side (the casting floor all of it, the spirit floor S less the spread; the top the reverse)
        it("moves the declared S off a full share with gear mp5, each bound on its side", function()
            bootShare(true, nil, 4)
            assert.are.same({ 1, 24, 0, 24, 0 }, parts())
            obs(Obs.CastSuccess, 11, 2)
            I.Fold(11, false)
            assert.are.same({ 0.5, 14, 10, 14, 10 }, parts())
            local function holds(want, rec)
                within(want, rec.est)
                assert.is_true(rec.lo <= want + 1e-9 and rec.hi >= want - 1e-9, rec.lo .. " " .. want .. " " .. rec.hi)
            end
            holds(4 + 0.5 * 20, VS.Regen(MANA, 11, VS.CASTING))
            holds(4 + 20, VS.Regen(MANA, 11, VS.NOT_CASTING))
            I.AuraModel(1, 2, 12, 20, 1, 12, 0) -- a x 16 surge: M + 16 x S whatever the share
            holds(4 + 16 * 20, VS.Regen(MANA, 13))
            holds(4 + 16 * 20, VS.Regen(MANA, 13, VS.NOT_CASTING))
            obs(Obs.CastSuccess, 14, 1)
            I.Fold(14, false)
            assert.are.same({ 1, 24, 0, 24, 0 }, parts())
            holds(4 + 16 * 20, VS.Regen(MANA, 15))
        end)

        it("moves only the share out of combat: the poll's regen read keeps the parts the game's", function()
            bootShare(false)
            obs(Obs.CombatEnd, 10.5, 0, 0, 0)
            I.Fold(10.5, false)
            obs(Obs.CastSuccess, 11, 2)
            I.Fold(11, false)
            assert.are.same({ 0, 12, 10, 12, 10 }, parts())
        end)

        it("runs a share that raised no more at our casts (the build and combat start retry it)", function()
            local calls = 0
            bootShare(false, function()
                calls = calls + 1
                error("TacoDog: no stat yet")
            end)
            local before = calls
            obs(Obs.CastSuccess, 11, 2)
            I.Fold(11, false)
            obs(Obs.CastSuccess, 12, 1)
            I.Fold(12, false)
            assert.are.equal(before, calls)
        end)
    end)

    describe("a regen `mult` (C3b: energy 10/s, x2 while rate_aura is up)", function()
        local RATE_AURA = 1

        before_each(function()
            boot({
                abilities = {},
                abilityIds = {},
                abilitySlot = {},
                resources = {
                    {
                        key = "energy",
                        type = ENERGY,
                        token = "ENERGY",
                        max = 200,
                        rest = true,
                        regen = 10,
                        mult = { { aura = "rate_aura", mult = 2 }, { aura = "not_tracked", mult = 5 } },
                    },
                },
                auras = { { key = "rate_aura", id = 1021 } },
                auraIds = { { 1021 } },
                talents = {},
                units = { "player", "target" },
            })
            I.Settle(10)
            I.ResourceShift(1, -200, 10, Obs.CastSuccess) -- 0 at 10
            I.AuraModel(1, RATE_AURA, 10, 15, 1, 10, 0) -- applied at 10, expires at 15
        end)

        it("scales the rate while its aura is up", function()
            within(40, VS.Power(ENERGY, 12).est)
            within(100 + 30, VS.Power(ENERGY, 18).est) -- 20/s to 15, then 10/s
            assert.are.same({ 20, 10 }, { VS.Regen(ENERGY, 12).est, VS.Regen(ENERGY, 16).est })
            I.Settle(18)
            within(130, I.res.est0[1])
        end)

        it("calibrates the unscaled rate: a measurement under the aura is divided by its mult", function()
            obs(Obs.Read, 10, 1, 0, I.ReadOf.Resource)
            I.Fold(10, false)
            obs(Obs.Read, 12, 1, 48, I.ReadOf.Resource) -- 24/s under x2: 12/s unscaled
            I.Fold(12, false)
            within(10 + I.ALPHA * 2, I.res.regE[1])
            within(2 * (10 + I.ALPHA * 2), VS.Regen(ENERGY, 12).est)
        end)

        it("calibrates across the aura's expiry between two pins (x2 to 15, then x1)", function()
            obs(Obs.Read, 10, 1, 0, I.ReadOf.Resource)
            I.Fold(10, false)
            obs(Obs.Read, 18, 1, 12 * (2 * 5 + 3), I.ReadOf.Resource) -- 12/s unscaled over 13 weighted seconds
            I.Fold(18, false)
            within(10 + I.ALPHA * 2, I.res.regE[1])
            within(10 + I.ALPHA * 2, VS.Regen(ENERGY, 18).est)
        end)

        -- (band-edge round 1, review finding 3) a plain slot's band pair folded after its stamp: the aura that fell
        -- between the pair's end and the fold is gone from the window spans reads, so the x2 would read as unscaled
        it("takes no measurement from a band pair whose aura fell between the pair's end and its fold", function()
            I.AuraModel(1, RATE_AURA, 10, 12.8, 1, 10, 0) -- x2 to 12.8; the truth 9 unscaled: 18 a second
            local function cell(stamp, lo)
                if I.log.n > 0 and I.bandT[1] ~= stamp then
                    I.Fold(stamp - 1e-9, false)
                end
                I.bandT[1], I.bandShows[1] = stamp, 1 / 6
                I.Settle(stamp + 0.05) -- the fold's sweep first, as the harness's (fellAt = the fold's clock)
                obs(Obs.Band, stamp + 0.05, 1, lo, lo + 25)
                I.Fold(stamp + 0.05, false)
            end
            cell(10.2, 0) -- the first band: no pair
            cell(10 + 25 / 18, 25) -- the crossing that starts the pair
            cell(10 + 50 / 18, 50) -- 12.778: folded at 12.828, after the aura fell
            assert.are.equal(0, I.auras.exp0[1][RATE_AURA])
            assert.are.equal(10, I.res.regE[1])
        end)

        it("an out-of-combat regen read taken under the aura is stored unscaled", function()
            obs(Obs.Read, 12, 1, 24, I.ReadOf.Regen) -- the game's 24/s already includes the x2
            I.Fold(12, false)
            assert.are.same({ 12, 12 }, { I.res.decl[1], I.res.regE[1] })
            assert.are.same({ 24, 12 }, { VS.Regen(ENERGY, 12).est, VS.Regen(ENERGY, 16).est })
        end)
    end)

    -- a `mult` of 0 pauses the slot's regen while its aura is up (a pool that stops in a form); an out-of-combat rate
    -- read under it says nothing of the stored rate (it would divide by 0). A negative one is ignored.
    it("pauses the regen under a `mult` of 0, learns nothing from a read under it, and ignores one below 0", function()
        boot({
            abilities = {},
            abilityIds = {},
            abilitySlot = {},
            resources = {
                {
                    key = "energy",
                    type = ENERGY,
                    token = "ENERGY",
                    max = 200,
                    rest = true,
                    regen = 10,
                    mult = { { aura = "rate_aura", mult = 0 }, { aura = "rate_aura", mult = -1 } },
                },
            },
            auras = { { key = "rate_aura", id = 1021 } },
            auraIds = { { 1021 } },
            talents = {},
            units = { "player", "target" },
        })
        I.Settle(10)
        I.ResourceShift(1, -200, 10, Obs.CastSuccess) -- 0 at 10
        I.AuraModel(1, 1, 10, 15, 1, 10, 0) -- up 10 to 15
        assert.are.same({ 1, true }, { I.res.regenMult.n, I.res.shaped[1] })
        within(0, VS.Power(ENERGY, 12).est)
        within(30, VS.Power(ENERGY, 18).est) -- 10/s from 15
        obs(Obs.Read, 12, 1, 0, I.ReadOf.Regen)
        I.Fold(12, false)
        assert.are.same({ 10, 0, 10 }, { I.res.decl[1], VS.Regen(ENERGY, 12).est, VS.Regen(ENERGY, 16).est })
    end)

    describe("a swing entry gated on a player aura (swings pay only while form_a is up)", function()
        local GATE, SPENDER_C = 3, 3 -- the aura index; fs.def's ability index of spender_c (10 rage)

        local function gated(aura)
            local def = fs.def(fs.new(9))
            def.auras[GATE] = { key = "form_a", id = 1041 }
            def.auraIds[GATE] = { 1041 }
            def.resources[1].swingAura = aura
            boot(def)
            I.Fold(10, false)
        end

        local function swing(t)
            obs(Obs.Swing, t, 1, 2.5, 4)
            obs(Obs.Swing, t, 1, 0, 1)
            I.Fold(t, false)
            return VS.Power(fs.RAGE, t).est
        end

        it("pays only while the aura is believed up: never applied, applied (as a `now` writes it), expired", function()
            gated("form_a")
            assert.are.equal(0, swing(11))
            I.AuraModel(1, GATE, 12, 30, 1, 12, Obs.CastSuccess, false) -- the shift's applyBuff
            assert.are.equal(9, swing(13.5))
            assert.are.equal(18, swing(16))
            assert.are.equal(18, swing(31)) -- past the believed expiry
        end)

        it("pays by the aura at the swing, not at its wound's fold (rage is gained at the swing)", function()
            -- the druid shift fight: a Cat swing whose wound pairs after the shift into Bear paid nothing in game
            gated("form_a")
            I.AuraModel(1, GATE, 16, 30, 1, 16, Obs.CastSuccess, false) -- up from 16
            I.Settle(16.2) -- the belief's clock past the shift when the swing's wound pairs
            obs(Obs.Swing, 15.5, 1, 2.5, 4)
            obs(Obs.Swing, 15.5, 1, 0, 1) -- swung at 15.5, before it
            I.Fold(16.2, false)
            assert.are.equal(0, VS.Power(fs.RAGE, 16.2).est)
            obs(Obs.Swing, 17, 1, 2.5, 4)
            obs(Obs.Swing, 17, 1, 0, 1) -- swung at 17, in it
            I.Fold(17, false)
            assert.are.equal(9, VS.Power(fs.RAGE, 17).est)
        end)

        it("pays nothing when the gate names an untracked aura, and as before without a gate", function()
            gated("form_b_test")
            I.AuraModel(1, GATE, 12, 30, 1, 12, Obs.CastSuccess, false)
            assert.are.equal(0, swing(13.5))
            gated(nil)
            assert.are.equal(9, swing(11))
        end)

        it("out of the aura: no swing rate to calibrate against, and a zero-width pin on the ladder", function()
            gated("form_a")
            swing(11) -- a speed to divide by
            I.AuraModel(1, GATE, 12, 30, 1, 12, Obs.CastSuccess, false)
            I.Settle(12)
            within(9 / 2.5, I.SwingPerSecond(1))
            I.AuraModel(1, GATE, 0, 0, 0, 13, Obs.CastSuccess, false) -- left form_a
            I.Settle(13)
            assert.are.equal(0, I.SwingPerSecond(1))
            obs(Obs.Usable, 14, SPENDER_C, 0, 1)
            obs(Obs.Usable, 14, SPENDER_C, 1, 0) -- the flip pins at spender_c's 10 with a step of 0
            I.Fold(14, false)
            local r = VS.Power(fs.RAGE, 14)
            assert.are.same({ 10, 10, 10 }, { r.est, r.lo, r.hi })
            obs(Obs.Usable, 16, SPENDER_C, 0, 1)
            obs(Obs.Usable, 16, SPENDER_C, 1, 0) -- a second measuring pin: nothing to calibrate against
            I.Fold(16, false)
            assert.are.same({ 1, 0 }, { I.res.scale[1], VS.Regen(fs.RAGE, 16).est })
        end)

        it("allocates nothing over 1000 swings and casts in and out of the aura", function()
            gated("form_a")
            local t = 10
            local bytes = alloc.bytes(function(i)
                t = t + 1
                if i % 2 == 0 then
                    I.AuraModel(1, GATE, t, t + 1.5, 1, t, Obs.CastSuccess, false)
                end
                obs(Obs.Swing, t + 0.5, 1, 2.5, 1)
                obs(Obs.CastSuccess, t + 0.6, SPENDER_C)
                I.Fold(t + 0.6, false)
                VS.Power(fs.RAGE, t + 0.7)
                I.SwingPerSecond(1)
            end, 1000)
            assert.are.equal(0, bytes)
        end)
    end)

    describe(
        "the in-game trace (2026-10-16, recorded on a Warrior's Bloodrage): a usability answer bounds the estimate",
        function()
            local REGEN_AURA_A = 3 -- the aura index
            local FIVE = 1 -- the abilities cost 5, 10 (spender_a), 10 (spender_c), 15 (spender_b): pins before caps
            local COST = { 5, 10, 10, 15 }

            before_each(function()
                local def = fs.def(fs.new(9))
                local five = { key = "five", spend = 5, spendType = "rage" }
                def.abilities = { five, def.abilities[1], def.abilities[3], def.abilities[2] }
                def.abilityIds = { { 1007 }, def.abilityIds[1], def.abilityIds[3], def.abilityIds[2] }
                def.abilitySlot = { 1, 1, 1, 1 }
                def.auras[REGEN_AURA_A] = { key = "regen_aura_a", id = 1021 }
                def.auraIds[REGEN_AURA_A] = { 1021 }
                def.resources[1].decay = 1.25
                def.resources[1].decayInterval = 1
                def.resources[1].auraRegen = { { aura = "regen_aura_a", interval = 1, value = 1, pausesDecay = true } }
                boot(def)
                I.Fold(50, false)
            end)

            -- The truth: 0; regen_aura_a at 50.3 (+10, then +1 a second); spender_a at 51.0 (-10).
            local function truth(t)
                if t < 50.3 then
                    return 0
                elseif t < 51 then
                    return 10
                end
                return math.floor(t - 50.3)
            end

            it(
                "keeps est on the modelled chain (= lo); a gain-explained flip bounds it at the cost, measuring nothing",
                function()
                    local t, raged, shouted = 50.1, false, false
                    while t < 59 do
                        if not raged and t >= 50.3 then
                            raged = true
                            I.Settle(50.3)
                            I.ResourceShift(1, 10, 50.3, Obs.CastSuccess) -- regen_aura_a's `now` gain
                            I.AuraModel(1, REGEN_AURA_A, 50.3, 60.3, 1, 50.3, 0)
                        end
                        if not shouted and t >= 51 then
                            shouted = true
                            I.Settle(51)
                            I.ResourceShift(1, -10, 51, Obs.CastSuccess) -- spender_a's spend
                        end
                        local v, cap = truth(t), 100
                        for a = 1, 4 do
                            if v >= COST[a] then
                                obs(Obs.Usable, t, a, 1, 0)
                            elseif a == FIVE and t < 51 then
                                obs(Obs.Usable, t, a, 0, 0) -- not usable for another reason: no rung
                            else
                                obs(Obs.Usable, t, a, 0, 1)
                                cap = math.min(cap, COST[a] - I.EPS)
                            end
                        end
                        I.Fold(t, false)
                        I.Settle(t)
                        local r = VS.Power(fs.RAGE, t)
                        -- the regen_aura_a flip bounds [10, the believed top]: hi stays the short answers' cap
                        local hi = cap
                        local got = ("%.2f est=%.2f lo=%.2f hi=%.2f"):format(t, r.est, r.lo, r.hi)
                        local want = ("%.2f est=%.2f lo=%.2f hi=%.2f"):format(t, v, v, hi)
                        assert.are.equal(want, got)
                        if t == 50.35 then
                            assert.is_false(I.res.pinValid[1]) -- the regen_aura_a flip is no regen measurement
                        end
                        t = t + 0.25
                    end
                    assert.are.equal(0, I.res.regen[1].last.modelled.t) -- no calibration from any flip
                end
            )

            it("clamps a wide flip's estimate down to its top when a tick took it past cost + step", function()
                local def = fs.def(fs.new(9))
                def.auras[REGEN_AURA_A] = { key = "regen_aura_a", id = 1021 }
                def.auraIds[REGEN_AURA_A] = { 1021 }
                def.resources[1].auraRegen = { { aura = "regen_aura_a", interval = 1, value = 10 } }
                boot(def)
                I.Fold(9.5, false)
                I.ResourceShift(1, 20, 9.5, Obs.CastSuccess) -- shown by 10 (I.GAIN_SHOWS)
                obs(Obs.Usable, 10, 2, 0, 1) -- spender_b (15) short: est 14.99
                I.Fold(10, false)
                within(15 - I.EPS, VS.Power(fs.RAGE, 10).est)
                I.AuraModel(1, REGEN_AURA_A, 10, 20, 1, 10, 0)
                I.Settle(11) -- a +10 tick, not our own gain: 24.99
                within(25 - I.EPS, VS.Power(fs.RAGE, 11).est)
                obs(Obs.Usable, 11, 2, 1, 0) -- usable: the swing-width flip [15, 15 + 9 x 1.1]
                I.Fold(11, false)
                local r = VS.Power(fs.RAGE, 11)
                within(15 + 9.9, r.est)
                within(15, r.lo)
                within(15 + 9.9, r.hi)
            end)
        end
    )

    describe("rage from damage taken (tank design §1.2: the paying entry's `taken`)", function()
        local WOUND, BLOCKED, BLOCK, DODGE, PARRY, MISS, HEAL = 1, 2, 3, 4, 5, 6, 7
        local calls

        local function taken(fn)
            local def = fs.def(fs.new(9))
            def.resources[1].taken = fn
            boot(def)
            I.Fold(10, false)
        end

        local function hit(t, kind, amount, level)
            obs(Obs.PlayerHit, t, kind, amount or 0, level or 20)
            I.Fold(t, false)
        end

        before_each(function()
            calls = {}
        end)

        it("gains on every kind but a heal, with the kind's name, the amount and the level", function()
            taken(function(kind, amount, level)
                calls[#calls + 1] = kind .. " " .. amount .. " " .. level
                return 2, 0.5
            end)
            hit(11, WOUND, 40, 12)
            hit(12, BLOCKED, 30)
            hit(13, BLOCK)
            hit(14, DODGE)
            hit(15, PARRY)
            hit(16, MISS)
            hit(17, HEAL, 50)
            assert.are.same({
                "WOUND 40 12",
                "BLOCKED 30 20",
                "BLOCK 0 20",
                "DODGE 0 20",
                "PARRY 0 20",
                "MISS 0 20",
            }, calls)
            local r = VS.Power(fs.RAGE, 17)
            assert.are.same({ 12, 9, 100, "modelled" }, { r.est, r.lo, r.hi, r.basis }) -- lo += 1.5 a hit; hi was 100
            assert.are.equal(12, I.res.gain[1]) -- our own gain: a flip it explains pins exactly
        end)

        it(
            "runs no `taken` for a wound or partial block whose amount is unknown (b = -1); an avoid still runs",
            function()
                taken(function(kind, amount)
                    calls[#calls + 1] = kind .. " " .. amount
                    return 2, 0
                end)
                local before = VS.Power(fs.RAGE, 10).est
                hit(11, WOUND, -1)
                hit(12, BLOCKED, -1)
                assert.are.same({}, calls)
                assert.are.equal(before, VS.Power(fs.RAGE, 12).est)
                hit(13, DODGE)
                assert.are.same({ "DODGE 0" }, calls)
            end
        )

        it(
            "lets a short answer right after a hit's rage cap it: an estimate, not a declared gain (I.GAIN_SHOWS)",
            function()
                taken(function()
                    return 20, 0
                end)
                hit(11, BLOCKED, 30)
                obs(Obs.Usable, 11.05, 2, 0, 1) -- spender_b (15) short within I.GAIN_SHOWS: the answer wins
                I.Fold(11.05, false)
                within(15 - I.EPS, VS.Power(fs.RAGE, 11.05).est)
            end
        )

        it("moves lo by gain - width (never below 0) and hi by gain + width, clamped to the maximum", function()
            taken(function()
                return 3, 5
            end)
            obs(Obs.Usable, 10, 2, 0, 1) -- spender_b (15) short: hi 14.99
            I.Fold(10, false)
            hit(11, WOUND, 40)
            local r = VS.Power(fs.RAGE, 11)
            within(3, r.est)
            within(0, r.lo)
            within(15 - I.EPS + 8, r.hi)
            for k = 1, 40 do
                hit(11 + k, WOUND, 40)
            end
            r = VS.Power(fs.RAGE, 60)
            assert.are.same({ 100, 100 }, { r.est, r.hi })
        end)

        it("ignores a gain that is not a positive number, and a `taken` that raises counts as a now error", function()
            local answer
            taken(function()
                if answer == "raise" then
                    error("boom")
                end
                return answer
            end)
            for _, a in ipairs({ 0, -4, "5" }) do
                answer = a
                hit(11, WOUND, 40)
            end
            answer = "raise"
            hit(12, WOUND, 40)
            local r = VS.Power(fs.RAGE, 12)
            assert.are.same({ 0, "default" }, { r.est, r.basis })
            assert.are.equal(1, I.nowErrors)
        end)

        it("changes nothing for a slot without `taken`", function()
            boot(fs.def(fs.new(9)))
            hit(11, WOUND, 40)
            local r = VS.Power(fs.RAGE, 11)
            assert.are.same({ 0, "default" }, { r.est, r.basis })
        end)

        it("reads the belief at the hit's time through the `now` context (buff, talent, the resources)", function()
            taken(function()
                -- luacheck: ignore 113 (the `now` context's names)
                calls[#calls + 1] = talent.talent_a.rank .. " " .. rage.current .. " " .. combat
                return buff.spender_a.up and 4 or 1
            end)
            I.AuraModel(1, 1, 10, 20, 1, 10, 0) -- spender_a (aura 1) up from 10 to 20
            obs(Obs.CombatStart, 11)
            hit(12, WOUND, 40)
            I.SetTalentRank(1, 2)
            hit(25, WOUND, 40)
            assert.are.equal(5, VS.Power(fs.RAGE, 25).est)
            assert.are.same({ "0 0 11", "2 4 11" }, calls) -- the talent's rank, the rage before the hit, combat's start
        end)

        it(
            "explains a later flip by its gain: a bound at the cost, no swing calibration (the scale stays 1)",
            function()
                taken(function()
                    return 8
                end)
                obs(Obs.Usable, 10, 2, 0, 1) -- spender_b (15) short at 0
                I.Fold(10, false)
                hit(11, WOUND, 40)
                hit(12, WOUND, 40)
                obs(Obs.Usable, 12.1, 2, 1, 0) -- usable: the hits crossed 15
                I.Fold(12.1, false)
                local r = VS.Power(fs.RAGE, 12.1)
                assert.are.same({ 16, 15, "pinned" }, { r.est, r.lo, r.basis }) -- the flip proves 15, not the modelled 16
                assert.is_true(r.hi >= 16)
                assert.are.same({ 1, false }, { I.res.scale[1], I.res.pinValid[1] })
            end
        )

        it("keeps a hit's gain out of the swing calibration between two measuring pins (pinDelta)", function()
            taken(function()
                return 5
            end)
            obs(Obs.Swing, 10, 1, 2.6, 1) -- a landed swing: 9, and a speed to calibrate against
            obs(Obs.Read, 10.5, 1, 9, I.ReadOf.Resource) -- an exact read: a measuring pin
            I.Fold(10.5, false)
            hit(11, WOUND, 40)
            assert.are.equal(14, VS.Power(fs.RAGE, 12.5).est) -- the read below is explained by the hit's 5
            obs(Obs.Read, 12.5, 1, 14, I.ReadOf.Resource) -- 2 s on: no swing, so a swings-only regen of 0 (noise)
            I.Fold(12.5, false)
            -- with the 5 leaking into the measurement, 2.5/s against 9/2.6 would pull the scale to about 0.87
            assert.are.same({ 1, "observed" }, { I.res.scale[1], VS.Power(fs.RAGE, 12.5).basis })
        end)

        it("learns the rate: the last 10 s of gains / 10, in combat only, cleared at combat end", function()
            taken(function()
                return 2
            end)
            assert.are.equal(0, VS.TakenRate(fs.RAGE, 10))
            obs(Obs.CombatStart, 10)
            hit(11.5, WOUND, 40)
            hit(14.2, WOUND, 40)
            hit(18.9, WOUND, 40)
            within(0.6, VS.TakenRate(fs.RAGE, 19))
            within(0.4, VS.TakenRate(fs.RAGE, 21.5)) -- the second 11 left the window
            within(0.2, VS.TakenRate(fs.RAGE, 27.9))
            assert.are.equal(0, VS.TakenRate(fs.RAGE, 28)) -- ten quiet seconds
            hit(30, WOUND, 40)
            within(0.2, VS.TakenRate(fs.RAGE, 30))
            obs(Obs.CombatEnd, 31)
            I.Fold(31, false)
            assert.are.equal(0, VS.TakenRate(fs.RAGE, 31))
            obs(Obs.CombatStart, 32)
            I.Fold(32, false)
            assert.are.equal(0, VS.TakenRate(fs.RAGE, 32)) -- nothing kept from the last fight
            assert.are.equal(0, VS.TakenRate(ENERGY, 32)) -- an untracked type
        end)

        it("allocates nothing over 100 hits and rate reads", function()
            taken(function(kind, amount)
                return amount / 10, amount / 40
            end)
            obs(Obs.CombatStart, 10)
            I.Fold(10, false)
            local t = 10
            assert.are.equal(
                0,
                alloc.bytes(function()
                    t = t + 0.7
                    hit(t, WOUND, 40)
                    VS.TakenRate(fs.RAGE, t)
                end, 100)
            )
        end)
    end)

    it(
        "runs a function swing value in the belief's context: its talent rank; a raise answers 0, counted once",
        function()
            boot(fs.def(fs.new(function()
                return 5 + talent.talent_a.rank -- luacheck: ignore 113 (the context's name: the belief's own rank)
            end)))
            I.SetTalentRank(1, 2)
            assert.are.equal(7, I.SwingValue(1, 1, 1))
            local errors = I.nowErrors
            I.res.swingValue[1] = function()
                return sim.rage -- luacheck: ignore 113 (a name the context lacks: raises there)
            end
            assert.are.equal(0, I.SwingValue(1, 1, 1))
            assert.are.equal(0, I.SwingValue(1, 1, 2)) -- no second raise, no second count
            assert.are.equal(errors + 1, I.nowErrors)
        end
    )
end)

describe("the usability oracle (harness design §2: Rows' credits judged by the next usability answer)", function()
    local api, ctl, ns, VS, I, L, R, saved, rows
    local SPENDER_A, SPENDER_B = fs.SPENDER_A, fs.SPENDER_B -- the fake spec's spenders at 10 and 15
    local USABLE, SHORT, NOT_KNOWN = { true, false }, { false, true }, { false, false }

    before_each(function()
        api, ctl = fake.new()
        saved = {}
        for k, v in pairs({ CreateFrame = api.CreateFrame, issecretvalue = api.issecretvalue, GetTime = api.GetTime }) do
            saved[k] = rawget(_G, k) or false
            _G[k] = v
        end
        ns = load.module()
        VS, I = ns.VirtualState, ns.VirtualStateInternal
        L, R = I.Log, I.res
        I.Build(fs.def(fs.new(9)), 1)
        ctl.damage[1], ctl.damage[2], ctl.damage[3], ctl.damage[4] = 36, 50, 24, 32
        ctl.now = 2
        VS.Start(api)
        rows = {}
        local GetInfo = ns.Facade.CombatLogGetCurrentEventInfo
        local sink = I.Events.CreateFrame("Frame")
        sink:SetScript("OnEvent", function()
            local t, ev, _, _, _, _, _, _, _, _, _, a12 = GetInfo()
            if rows and (ev == "SWING_DAMAGE" or ev == "SWING_MISSED") then -- nil: not recorded (the alloc case)
                rows[#rows + 1] = { ev, a12, t }
            end
        end)
        sink:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
    end)

    after_each(function()
        for k, v in pairs(saved) do
            _G[k] = v or nil
        end
    end)

    -- The client event at t, then a drain, then the rows it queued.
    local function at(t, event, ...)
        ctl.Tick(t)
        ctl.Fire(event, ...)
        ctl.Tick(t)
        fs.fold(ns, t)
        ctl.Tick(t)
    end
    local function answer(t, spell, ok)
        ctl.usable[spell] = ok and USABLE or SHORT
        at(t, "SPELL_UPDATE_USABLE")
    end
    -- In combat from 9.9 s at `est` (lo `lo`, hi `hi`); no spender has answered yet (no rung).
    local function setup(est, lo, hi)
        at(9.9, "PLAYER_REGEN_DISABLED")
        R.est0[1], R.lo0[1], R.hi0[1] = est, lo or est, hi or est
    end
    local function credit(t, amount, lag)
        at(t, "PLAYER_SWING", 2.2, 0)
        at(t + (lag or 0.47), "UNIT_COMBAT", "target", "WOUND", "", amount or 45, 1)
    end
    local function power(t)
        local p = VS.Power(fs.RAGE, t)
        return { p.lo, p.est, p.hi }
    end

    -- Rage is gained at the swing (checkpoint R1): the client's answers show it from about ORACLE_MIN after the swing,
    -- before its wound. `shown`: the client's answer of spender_a heard 0.1 s after the swing (nil: none heard); Rows
    -- polls usability when the wound pairs (its landing poll) and the client answers as ctl.usable stands.
    local function swing(t, shown)
        at(t, "PLAYER_SWING", 2.2, 0)
        if shown ~= nil then
            answer(t + 0.1, SPENDER_A, shown)
        end
    end

    it("confirms a credit by the usable answer heard between its swing and its wound, and lowers its bar", function()
        setup(8)
        answer(9.95, SPENDER_A, false)
        swing(10, true) -- the client shows the swing's rage: 8 + 9 crosses 10
        at(10.47, "UNIT_COMBAT", "target", "WOUND", "", 45, 1)
        assert.are.same({ 1, 1 }, { L.oracle.judged, L.oracle.confirmed })
        assert.are.equal(L.THETA / 1.1, L.theta[1]) -- main, exact, core band
        assert.are.same({ { "SWING_DAMAGE", 45, 10 } }, rows)
    end)

    it(
        "judges a credit by its spender's answer since the swing when the landing poll has none (the look-back)",
        function()
            setup(8)
            answer(9.95, SPENDER_A, false)
            at(10, "PLAYER_SWING", 2.2, 0)
            answer(10.05, SPENDER_A, true) -- under ORACLE_MIN after the swing: not yet the swing's rage
            ctl.usable[SPENDER_A] = NOT_KNOWN -- the landing poll: not usable for another reason, no rung
            at(10.47, "UNIT_COMBAT", "target", "WOUND", "", 45, 1)
            assert.are.equal(0, L.oracle.judged)
            R.est0[1], R.lo0[1], R.hi0[1] = 8, 8, 8
            answer(19.95, SPENDER_A, false)
            at(20, "PLAYER_SWING", 2.2, 0)
            answer(20.2, SPENDER_A, true) -- the swing's rage shows
            ctl.usable[SPENDER_A] = NOT_KNOWN
            at(20.47, "UNIT_COMBAT", "target", "WOUND", "", 45, 1)
            assert.are.same({ 1, 1 }, { L.oracle.judged, L.oracle.confirmed })
        end
    )

    it("judges nothing when one of our casts spent from the slot between the credit and its answer", function()
        setup(8)
        answer(9.95, SPENDER_A, false)
        at(10, "PLAYER_SWING", 2.2, 0)
        ctl.Tick(10.47)
        ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 45, 1) -- credited: 8 + 9
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", SPENDER_B) -- 15 paid in the same frame
        ctl.Tick(10.47) -- the landing poll: short of 10 (after the spend: not the credit's evidence)
        fs.fold(ns, 10.47)
        ctl.Tick(10.47)
        assert.are.same({ 0, 0 }, { L.oracle.judged, L.oracle.retracted })
    end)

    it("vetoes a wound for a swing whose answer since it showed says it gave no rage (another source's)", function()
        setup(8)
        answer(9.95, SPENDER_A, false)
        swing(10, false) -- still short a tenth after the swing: below 8 + its low step (16.1), it gave no rage
        at(10.47, "UNIT_COMBAT", "target", "WOUND", "", 45, 1)
        assert.are.same({ 1, 0 }, { L.oracle.vetoed, L.credited[1] })
        assert.are.same({}, rows)
        assert.is_true(power(10.5)[1] < 10)
    end)

    it("vetoes nothing when one of our casts spent from the slot since the swing (the short is the spend's)", function()
        setup(8)
        answer(9.95, SPENDER_A, true)
        at(10, "PLAYER_SWING", 2.2, 0)
        at(10.05, "UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", SPENDER_A) -- 10 paid
        ctl.usable[SPENDER_A] = NOT_KNOWN
        answer(10.1, SPENDER_A, false) -- short of 10 after the spend
        ctl.usable[SPENDER_A] = NOT_KNOWN
        at(10.47, "UNIT_COMBAT", "target", "WOUND", "", 45, 1)
        assert.are.same({ 0, 1 }, { L.oracle.vetoed, L.credited[1] })
    end)

    it("reads the swing's form for the veto: a swing out of the paying form gave no rage to rule out", function()
        -- the druid shift: swung in Cat (its rage 0), the shift into Bear, then a short answer: no evidence against it
        local def = fs.def(fs.new(9))
        def.auras[3] = { key = "form_a", id = 1041 }
        def.auraIds[3] = { 1041 }
        def.resources[1].swingAura = "form_a"
        I.Build(def, 9.8)
        setup(8)
        answer(9.95, SPENDER_A, false)
        at(10, "PLAYER_SWING", 2.2, 0)
        I.AuraModel(1, 3, 10.05, 60, 1, 10.05, VS.Obs.CastSuccess, false) -- the shift's applyBuff, after the swing
        answer(10.1, SPENDER_A, false) -- under 10: against 8 + a Bear swing's 8.1, not against 8 + a Cat swing's 0
        at(10.47, "UNIT_COMBAT", "target", "WOUND", "", 45, 1)
        assert.are.same({ 0, 1 }, { L.oracle.vetoed, L.credited[1] })
    end)

    it("credits a swing whose answer since it shows only a short above its landed floor (no veto)", function()
        setup(4)
        answer(11.95, SPENDER_B, false)
        at(12, "PLAYER_SWING", 2.2, 0)
        answer(12.1, SPENDER_B, false) -- under 15: no evidence against 4 + its low step (12.1)
        at(12.47, "UNIT_COMBAT", "target", "WOUND", "", 45, 1)
        assert.are.same({ 0, 1 }, { L.oracle.vetoed, L.credited[1] })
    end)

    it("retracts a firm credit its landing poll answers short: est, lo and hi back, the swing pending again", function()
        setup(8)
        answer(9.95, SPENDER_A, false) -- no answer between swing and wound: the landing poll answers short
        credit(10)
        assert.are.same({ 1, 1 }, { L.oracle.judged, L.oracle.retracted })
        -- lo never above its pre-credit value; the top is the short answer's (L2379: the top before the credit held the
        -- swing's lift, and the answer that showed the swing cut it)
        assert.are.same({ 8, 8, 9.99 }, power(10.5))
        assert.are.equal(L.THETA * 1.5, L.theta[1])
        -- the swing is pending again: a wound in its tail is scored to it, and its answers since it showed (short)
        -- say it gave no rage, so the veto denies it
        at(10.9, "UNIT_COMBAT", "target", "WOUND", "", 44, 1)
        assert.are.equal(1, L.oracle.vetoed)
        assert.are.same({ { "SWING_DAMAGE", 45, 10 } }, rows)
    end)

    -- one-event-feed plan Step 1 (owner 2026-11-04): the retraction is the belief's; the core keeps its one row (was
    -- a second SWING_MISSED, decision D9)
    it("retracts a swing past its window with no second row", function()
        setup(8)
        answer(9.95, SPENDER_A, false)
        ctl.usable[SPENDER_A] = NOT_KNOWN -- the landing poll: no rung, the record stays open
        credit(10, 45, 1.2)
        answer(11.6, SPENDER_A, false) -- 0.4 s after the wound, 1.6 s after the swing: past its 1.5 s window
        assert.are.equal(1, L.oracle.retracted)
        assert.are.same({ { "SWING_DAMAGE", 45, 10 } }, rows)
    end)

    it("retracts a credited crit with its swing: lo back at its pre-credit value", function()
        setup(3)
        R.swingCrit[1] = 4
        answer(9.94, SPENDER_A, false)
        answer(9.95, SPENDER_B, false) -- 3 + 9 + 4 crosses 15 by the crit alone (its floor 15.1): spender_b judges it
        at(10, "PLAYER_SWING", 2.2, 0)
        at(10.47, "UNIT_COMBAT", "target", "WOUND", "CRITICAL", 90, 1)
        assert.are.equal(1, L.oracle.retracted)
        assert.are.same({ 3, 3, 9.99 }, power(10.5)) -- the top the short answer's (L2379, as above)
    end)

    it("bounds a flip a credit explains as a rung, not the pin at the cost plus one white step", function()
        setup(5)
        R.swingCrit[1] = 20
        answer(9.95, SPENDER_A, false)
        at(10, "PLAYER_SWING", 2.2, 0)
        ctl.usable[SPENDER_A] = USABLE -- the client shows the swing's rage at its wound's landing poll
        at(10.47, "UNIT_COMBAT", "target", "WOUND", "CRITICAL", 90, 1) -- Rows' landing poll: the flip
        assert.are.same({ 5 + 9 * 0.9 + 20, 34, 5 + 9 * 1.1 + 20 }, power(10.5)) -- not [10, 10 + 9.9]
    end)

    it("labels a soft credit (only its estimate crossed) at half weight and retracts nothing", function()
        setup(8, 0, 8)
        answer(9.95, SPENDER_A, false)
        credit(10)
        assert.are.same({ 1, 0 }, { L.oracle.soft, L.oracle.retracted })
        assert.are.equal(L.THETA * 1.22, L.theta[1])
        assert.are.equal(8.1, power(10.5)[1]) -- the credit's floor stays; the ladder clamped est and hi under 10
    end)

    it("allocates nothing over a retraction, a soft verdict, a confirmation and a veto", function()
        setup(8)
        rows = nil
        local o, b = L.oracle, 0
        local function cycle()
            b = b + 20
            R.est0[1], R.lo0[1], R.hi0[1] = 8, 8, 8
            for k = 1, #L.theta do -- every class's bar back at THETA: each cycle credits as the first
                L.theta[k] = L.THETA
            end
            answer(b - 1, SPENDER_A, false)
            credit(b) -- retracted by its landing poll
            R.est0[1], R.lo0[1], R.hi0[1] = 8, 0, 8
            credit(b + 4) -- soft: only the estimate crossed
            R.est0[1], R.lo0[1], R.hi0[1] = 8, 8, 8
            swing(b + 8, true)
            at(b + 8.47, "UNIT_COMBAT", "target", "WOUND", "", 45, 1) -- confirmed
            R.est0[1], R.lo0[1], R.hi0[1] = 8, 8, 8
            answer(b + 11.9, SPENDER_A, false)
            swing(b + 12, false)
            at(b + 12.47, "UNIT_COMBAT", "target", "WOUND", "", 45, 1) -- vetoed
        end
        local function counts()
            return { o.retracted, o.soft, o.confirmed, o.vetoed }
        end
        local before = counts()
        cycle()
        local one = counts()
        for i = 1, 4 do
            assert.are.equal(before[i] + 1, one[i], "path " .. i)
        end
        assert.are.equal(0, alloc.bytes(cycle, 100))
        local after = counts()
        for i = 1, 4 do -- each path at least once a cycle (the learned scale moves the soft one to firm at times)
            assert.is_true(after[i] >= one[i] + 101, "path " .. i)
        end
    end)

    it("caps a class's bar at THETA_MAX after ten negatives and floors it at THETA_MIN after positives", function()
        setup(8)
        for k = 0, 9 do
            answer(9.95 + 3 * k, SPENDER_A, false)
            credit(10 + 3 * k)
        end
        assert.are.equal(L.THETA_MAX, L.theta[1])
        for k = 10, 39 do
            R.est0[1], R.lo0[1], R.hi0[1] = 8, 8, 8
            answer(9.95 + 3 * k, SPENDER_A, false)
            swing(10 + 3 * k, true)
            at(10.47 + 3 * k, "UNIT_COMBAT", "target", "WOUND", "", 45, 1)
        end
        assert.are.equal(L.THETA_MIN, L.theta[1])
    end)
end)

-- Lane B4 (LibHiddenValues integration design 2.4, both columns, owner L1671; usable answers win, L1675): the family
-- reads Obs.Band on the resource channels. A band is [lo, hi): its top is hi - EPS (a closed cell, lo == hi, itself).
describe("resource bands (lane B4)", function()
    local RAGE, MANA, NRG = 1, 2, 3 -- the slots
    local SHOWS = 1 / 6 -- what the source sets for a watch at 60 fps (I.bandShows)
    -- costs 20, 460, 40, 40 (its own need fails), 100, 60, 30 (JAB: 80% back on an avoid), 658.8 (BANE: L1946's rung)
    local PUNCH, SPELL, STAB, GUARDED, NUKE, SMASH, JAB, BANE = 1, 2, 3, 4, 5, 6, 7, 8
    local VS, I, R, S, Obs, EPS

    before_each(function()
        local api = fake.new()
        local ns = load.module()
        VS, I = ns.VirtualState, ns.VirtualStateInternal
        S, Obs, R, EPS = I.Sources, VS.Obs, I.res, I.EPS
        I.Build({
            school = load.school(),
            fsr = load.constant("FSR"),
            gcdSpell = load.constant("GCD_SPELL"),
            oracleMin = load.constant("ORACLE_MIN"),
            abilities = {
                { key = "punch", spend = 20 },
                { key = "spell", spend = 460 },
                { key = "stab", spend = 40 },
                {
                    key = "guarded",
                    spend = 40,
                    usable = function()
                        return false
                    end,
                },
                { key = "nuke", spend = 100 },
                { key = "smash", spend = 60 },
                -- startsCombat: a ticket (expects "instant") as every pack's refundable strike; one with expects none
                -- has no avoid row to name it (L1848)
                { key = "jab", spend = 30, refundOnAvoid = 0.8, startsCombat = true },
                { key = "bane", spend = 658.8 },
            },
            abilityIds = { { 1001 }, { 1002 }, { 1003 }, { 1004 }, { 1005 }, { 1006 }, { 1007 }, { 1008 } },
            abilitySlot = { RAGE, MANA, NRG, NRG, MANA, NRG, MANA, MANA },
            resources = {
                {
                    key = "rage",
                    type = fs.RAGE,
                    token = "RAGE",
                    max = 100,
                    swing = 1,
                    swingValue = 10,
                    swingCrit = 4,
                    taken = function(_, amount)
                        return amount > 0 and amount / 10 or nil
                    end,
                    auraRegen = { { value = 3, interval = 3 } },
                },
                { key = "mana", type = 0, token = "MANA", max = 1000, rest = true, regen = 10 },
                { key = "energy", type = 3, token = "ENERGY", max = 100, rest = true, regen = 10 },
            },
            reactions = {
                {
                    who = "player",
                    outcome = "block",
                    now = function()
                        gain(2, "rage")
                    end,
                },
                {
                    who = "player",
                    outcome = "crit",
                    now = function()
                        gain(5, "rage")
                    end,
                },
            },
            auras = {},
            auraIds = {},
            talents = {},
            units = { "player", "target" },
        }, 1)
        I.api = api
    end)

    -- the source's poll: a live band [lo, hi) of slot r stamped bt, re-asserted at t
    local function band(t, r, lo, hi, bt)
        if I.log.n > 0 and I.bandT[r] ~= (bt or t) then
            I.Fold(t - 1e-9) -- the source writes the stamp at its poll: what it logged before reads the old one
        end
        I.bandT[r], I.bandShows[r] = bt or t, SHOWS
        S.Direct(Obs.Band, t, r, lo, hi)
    end
    local function unknown(t, r)
        S.Direct(Obs.Band, t, r, 1, 0)
    end
    local function answer(t, a, yes)
        S.Direct(Obs.Usable, t, a, yes and 1 or 0, yes and 0 or 1)
    end
    local function set(r, lo, est, hi)
        R.lo0[r], R.est0[r], R.hi0[r], R.over[r], R.assume[r] = lo, est, hi, 0, false
    end
    local function is(r, lo, est, hi)
        local got = { R.lo0[r], R.est0[r], R.hi0[r] }
        for i, want in ipairs({ lo, est, hi }) do
            assert.is_true(
                math.abs(got[i] - want) < 1e-6,
                ("%d: want %s %s %s, got %s %s %s"):format(i, lo, est, hi, got[1], got[2], got[3])
            )
        end
    end
    local function at(t) -- the clock at t with nothing heard (regen moves the values: set them after it)
        I.Fold(t)
        I.Settle(t)
    end

    describe("the band's columns", function()
        before_each(function()
            at(10)
        end)

        it("a ceiling, a floor and the rest assumption's end; never a cap mark", function()
            band(10, MANA, 450, 460)
            I.Fold(10)
            is(MANA, 450, 460 - EPS, 460 - EPS)
            assert.are.same({ false, 0 }, { R.assume[MANA], R.over[MANA] })
            local p = VS.Power(0, 10)
            assert.are.same({ 450, "observed", false }, { p.lo, p.basis, p.capped })
            assert.are.equal(1, I.bandUsed[MANA])
            assert.are.same({ 450, 460 }, { I.bandUsedLo[MANA], I.bandUsedHi[MANA] })
        end)

        it("narrower bounds inside the band stand; est is clamped into it", function()
            set(MANA, 453, 455, 458)
            band(10, MANA, 450, 460)
            I.Fold(10)
            is(MANA, 453, 455, 458)
            set(MANA, 430, 440, 455)
            band(10, MANA, 450, 460)
            I.Fold(10)
            is(MANA, 450, 450, 455)
        end)

        -- (review M3) a band that moved over a point is no disagreement: only the settle counts (Sources/Bands.lua)
        it("a disjoint band wins both ends and counts nothing", function()
            set(MANA, 480, 485, 490)
            band(10, MANA, 450, 460)
            I.Fold(10)
            is(MANA, 450, 460 - EPS, 460 - EPS)
            assert.are.equal(0, I.bandDisagree[MANA])
            set(MANA, 380, 400, 420)
            band(10, MANA, 450, 460)
            I.Fold(10)
            is(MANA, 450, 450, 460 - EPS)
            assert.are.equal(0, I.bandDisagree[MANA])
            set(MANA, 463, 464, 465) -- within a cell: the crossing the band has yet to show
            band(10, MANA, 450, 460)
            I.Fold(10)
            is(MANA, 450, 460 - EPS, 460 - EPS)
            assert.are.equal(0, I.bandDisagree[MANA])
        end)

        it("a band of at most a point is an exact read; a wider one or an unknown clears it", function()
            band(10, NRG, 42, 43)
            I.Fold(10)
            is(NRG, 42, 42, 42)
            assert.is_true(R.banded[NRG])
            assert.is_false(R.readable[NRG]) -- never ReadOf.Resource's path
            band(10, NRG, 42, 44)
            I.Fold(10)
            assert.is_false(R.banded[NRG])
            band(10, NRG, 100, 100) -- full: the closed cell
            I.Fold(10)
            is(NRG, 100, 100, 100)
            unknown(10, NRG)
            I.Fold(10)
            assert.is_false(R.banded[NRG])
            is(NRG, 100, 100, 100) -- the bounds folded stay, and age as any
        end)

        it("this drain's plain read wins", function()
            S.Direct(Obs.Read, 10, MANA, 702, I.ReadOf.Resource)
            band(10, MANA, 450, 460)
            I.Fold(10)
            is(MANA, 702, 702, 702)
            assert.are.equal(0, I.bandUsed[MANA])
        end)

        it("a slot that reads plain in combat ignores its band", function()
            R.readable[MANA] = true
            set(MANA, 700, 700, 700)
            band(10, MANA, 450, 460)
            I.Fold(10)
            is(MANA, 700, 700, 700)
        end)
    end)

    -- The controller's ruling (it replaces design 2.4's "read wherever R.readable is read"): a band never switches the
    -- rungs off; while one is live a usable answer is a bound, never a flip pin, and only the side it contradicts yields.
    describe("usable always wins (L1675)", function()
        before_each(function()
            at(10)
        end)

        it("a short answer under an exact band's floor: the bottom yields", function()
            band(10, NRG, 42, 43)
            answer(10, STAB, false)
            I.Fold(10)
            is(NRG, 40 - EPS, 40 - EPS, 40 - EPS)
        end)

        it("a usable answer over the band's top: lo = hi = the cost, never opened to the max", function()
            band(10, RAGE, 12, 13)
            answer(10, PUNCH, true)
            I.Fold(10)
            is(RAGE, 20, 20, 20)
            band(10.05, RAGE, 12, 13, 10) -- the bound was about its drain
            I.Fold(10.05)
            is(RAGE, 12, 12, 12)
        end)

        it("agreeing, both narrow", function()
            band(10, MANA, 450, 470)
            answer(10, SPELL, true)
            I.Fold(10)
            is(MANA, 460, 470 - EPS, 470 - EPS)
            band(10, MANA, 450, 470)
            answer(10, SPELL, false)
            I.Fold(10)
            assert.are.equal(460 - EPS, R.hi0[MANA])
        end)

        -- (review I2) inside one band the record and the band differ: the band's side that no answer contradicts stands
        it("a yes over the record's top, inside the band: the band's top stands", function()
            set(MANA, 451, 451.5, 452)
            band(10, MANA, 450, 470)
            answer(10, SPELL, true)
            I.Fold(10)
            is(MANA, 460, 460, 470 - EPS)
        end)

        it("a short answer under the record's floor, inside the band: the band's floor stands", function()
            set(MANA, 462, 465, 468)
            band(10, MANA, 450, 470)
            answer(10, SPELL, false)
            I.Fold(10)
            is(MANA, 450, 460 - EPS, 460 - EPS)
        end)

        -- (L1946, fable-bandedge-decision.md 1) a short answer the floor's own regen over the usability lag
        -- (I.GAIN_SHOWS) explains is no proof against the floor: lo = the rung top, as with no band
        it("the L1946 frame: a short answer at the crossing cuts lo to the rung top, not the band's low end", function()
            R.regE[MANA], R.regL[MANA], R.regH[MANA] = 12, 12 * (1 - I.REGEN_SPREAD), 12 * (1 + I.REGEN_SPREAD)
            set(MANA, 659.42, 659.51, 659.87)
            band(10, MANA, 629.4, 692.3)
            answer(10, BANE, false)
            I.Fold(10)
            is(MANA, 658.8 - EPS, 658.8 - EPS, 658.8 - EPS)
            assert.is_true(VS.Power(0, 10).capped)
            answer(10.006, BANE, true)
            I.Fold(10.006)
            assert.is_true(R.lo0[MANA] >= 658.8)
        end)

        for _, case in ipairs({ { "just inside", -0.01, "the top" }, { "just outside", 0.01, "450" } }) do
            it("a floor " .. case[1] .. " the lag's regen over the top: lo " .. case[3], function()
                -- the lag's floor regen as edgeFloor reads it: continuous (a plain slot's spans; I.RegenLo counts whole
                -- client steps since L2349)
                local w = R.regL[MANA] * I.GAIN_SHOWS
                local lo = 460 - EPS + w + case[2]
                set(MANA, lo, lo + 0.05, lo + 0.4)
                band(10, MANA, 450, 470)
                answer(10, SPELL, false)
                I.Fold(10)
                is(MANA, case[2] < 0 and 460 - EPS or 450, 460 - EPS, 460 - EPS)
            end)
        end

        it("the test is on the floor, not est: a floor just over the top, est far over it: lo = the top", function()
            set(MANA, 460.2, 480, 485)
            band(10, MANA, 450, 500)
            answer(10, SPELL, false)
            I.Fold(10)
            is(MANA, 460 - EPS, 460 - EPS, 460 - EPS)
        end)

        it("a swing-paid slot inside the lag window still takes the band's low end", function()
            R.regE[RAGE], R.regL[RAGE], R.regH[RAGE] = 10, 10, 10 -- a window the regen-slot test would pass
            set(RAGE, 20.05, 21, 22)
            band(10, RAGE, 12, 30)
            answer(10, PUNCH, false)
            I.Fold(10)
            is(RAGE, 12, 20 - EPS, 20 - EPS)
        end)

        it("a band low end over the top (a true conflict): lo = the top", function()
            set(MANA, 460.3, 460.5, 461)
            band(10, MANA, 460.2, 470)
            answer(10, SPELL, false)
            I.Fold(10)
            is(MANA, 460 - EPS, 460 - EPS, 460 - EPS)
        end)

        it("a flip with a band live pins nothing", function()
            band(10, MANA, 440, 470)
            answer(10, SPELL, false)
            band(10.05, MANA, 450, 470)
            answer(10.05, SPELL, true)
            I.Fold(10.05)
            assert.are.equal(460, R.lo0[MANA])
            assert.is_true(R.hi0[MANA] >= 460 and R.pinT[MANA] == 0)
        end)

        it("an exact slot's flip is a bound too", function()
            band(10, NRG, 39, 40)
            answer(10, STAB, false)
            band(10.2, NRG, 39, 40, 10)
            answer(10.2, STAB, true)
            I.Fold(10.2)
            is(NRG, 40, 40, 40) -- not the pin [40, 40 + the regen since]
        end)

        it("the precondition check runs for a banded slot", function()
            band(10, NRG, 42, 43)
            answer(10, GUARDED, false) -- short for its own requirement: no rung
            I.Fold(10)
            is(NRG, 42, 42, 42)
        end)
    end)

    describe("swing-paid", function()
        it("a banded slot pends no swing (the band shows it)", function()
            at(9.8)
            S.Direct(Obs.Swing, 9.9, 1, 0, 4)
            I.Tickets.OpenSwing(9.9, 1, "", I.Log.PAIR_WINDOW_MS[1] / 1000, 0, false)
            I.Fold(9.9)
            assert.are.equal(9.9, VS.SwingPending(1))
            band(10, RAGE, 12, 13, 9.9)
            I.Fold(10)
            assert.are.equal(0, VS.SwingPending(1))
        end)

        -- (round 3) the display trails the swing: until then the band describes the moment before it (L1673)
        it("an exact band older than the swing pends it while the band's delay may hide it, no longer", function()
            at(9.8)
            band(9.8, RAGE, 2, 3, 9.6)
            S.Direct(Obs.Swing, 9.9, 1, 0, 4)
            I.Tickets.OpenSwing(9.9, 1, "", I.Log.PAIR_WINDOW_MS[1] / 1000, 0, false)
            band(9.91, RAGE, 2, 3, 9.6)
            I.Fold(9.91)
            assert.are.equal(9.9, VS.SwingPending(1))
            local past = 9.9 + I.bandShows[RAGE] + 0.01
            band(past, RAGE, 2, 3, 9.6) -- past the delay: it would have shown that swing's rage
            I.Fold(past)
            assert.are.equal(0, VS.SwingPending(1))
        end)

        -- (review M1) the band lost (priming, a pause, the drop) after it showed the swing
        for _, case in ipairs({ { "at it", 9.9, 0 }, { "before it", 9.7, 9.9 } }) do
            it("the band lost, one stamped " .. case[1] .. ": pending " .. case[3], function()
                at(9.6)
                band(9.8, RAGE, 2, 3, case[2] < 9.8 and case[2] or 9.6)
                S.Direct(Obs.Swing, 9.9, 1, 0, 4)
                I.Tickets.OpenSwing(9.9, 1, "", I.Log.PAIR_WINDOW_MS[1] / 1000, 0, false)
                band(10, RAGE, 12, 13, case[2])
                I.Fold(10)
                unknown(10.2, RAGE)
                I.Fold(10.2)
                assert.are.equal(case[3], VS.SwingPending(1))
            end)
        end

        it("a rise is a lift: the swing in flight does not pay twice (L1504)", function()
            set(RAGE, 5, 5, 5)
            S.Direct(Obs.Swing, 9.9, 1, 0, 4)
            band(10, RAGE, 22, 23, 9.9) -- that swing's rage
            unknown(10.2, RAGE) -- the band lost before the wound
            S.Direct(Obs.Swing, 9.9, 1, 1, 1)
            I.Fold(10.4)
            is(RAGE, 22, 22, 22)
        end)

        -- (ARMS-ARM-FLICKER, L2300) a short answer read within the usability lag after a swing (I.Log.ORACLE_MIN)
        -- predates that swing's rage; a band stamped at or after the swing already shows it: the band stands (Arms
        -- shipped/bands: the clip ended the pending swing's forecast too, and a free filler flashed for one tick)
        it("a short answer the swing's rage cannot show yet leaves a band stamped at the swing", function()
            at(9.8)
            set(RAGE, 5, 5, 5)
            S.Direct(Obs.Swing, 9.95, 1, 0, 4)
            band(10, RAGE, 22, 23, 9.95) -- that swing's rage
            answer(10, PUNCH, false) -- read before it
            I.Fold(10)
            is(RAGE, 22, 22, 22)
        end)

        -- each a band over the cost the record keeps without the answer, so only the answer can bring hi under 20:
        -- { name, the swing, the record before, the band's low end, our spend's time (nil: none) }
        for _, case in ipairs({
            { "past the usability lag", 9.85, 5, 22, nil },
            { "after our spend since the band", 9.95, 5, 32, 9.98 },
            { "after our spend at the swing's own instant (its band held)", 9.95, 37, 32, 9.95 },
        }) do
            it("a short answer " .. case[1] .. " still wins (L1675)", function()
                at(9.8)
                set(RAGE, case[3], case[3], case[3])
                S.Direct(Obs.Swing, case[2], 1, 0, 4)
                if case[5] == case[2] then
                    I.ResourceShift(RAGE, -5, case[5], Obs.CastSuccess) -- an on-next-swing strike's spend
                end
                band(9.97, RAGE, case[4], case[4] + 1, case[2])
                I.Fold(9.97)
                if case[5] and case[5] ~= case[2] then
                    I.ResourceShift(RAGE, -5, case[5], Obs.CastSuccess)
                end
                assert.is_true(R.hi0[RAGE] >= 20, R.hi0[RAGE])
                answer(10, PUNCH, false)
                I.Fold(10)
                assert.is_true(R.hi0[RAGE] < 20, R.hi0[RAGE])
            end)
        end

        it("re-asserts after a usable clip do not pile the lift up", function()
            set(RAGE, 12, 12, 12)
            band(10, RAGE, 12, 13)
            answer(10, PUNCH, true)
            I.Fold(10)
            assert.are.equal(8, R.liftE[RAGE])
            for i = 1, 3 do
                band(10 + i / 20, RAGE, 12, 13, 10)
                answer(10 + i / 20, PUNCH, true)
            end
            I.Fold(10.2)
            assert.are.same({ 8, 8 }, { R.liftE[RAGE], R.liftL[RAGE] })
        end)
    end)

    describe("regen from crossings", function()
        local function crossings(...)
            local rows = { ... }
            for _, x in ipairs(rows) do
                band(x[1] + 0.05, x[4] or MANA, x[2], x[3], x[1])
                I.Fold(x[1] + 0.05)
            end
            return R.regE[rows[1][4] or MANA]
        end

        it("two true crossings a pin gap apart measure the rate between their instants", function()
            local e = crossings({ 9.5, 440, 450 }, { 10, 450, 460 }, { 11.2, 460, 470 })
            assert.is_true(math.abs(e - (10 + I.ALPHA * (10 / 1.2 - 10))) < 1e-6, e)
        end)

        it("crossings closer than the gap add up until it", function()
            local e = crossings({ 9.5, 440, 450 }, { 10, 450, 460 }, { 10.8, 460, 470 }, { 11.6, 470, 480 })
            assert.is_true(math.abs(e - (10 + I.ALPHA * (20 / 1.6 - 10))) < 1e-6, e)
        end)

        -- (band-edge round 2, Elemental seed 3; the L1794 class) each end of a pair is stamped up to a regen step late,
        -- so a pair can read the rate a step's share high (the world's 0.1 s step over 2 s: +5%); the floor's rate is
        -- a fact's (owner): over a run of such pairs it stays at or under the truth, while the estimate learns them
        it("keeps the floor's rate at or under the truth over pairs each read a step short", function()
            local late = 0.09 -- the pair's first end, under one step (the latency row band.stamp)
            for k = 1, 6 do
                local t = 20 * k
                -- the truth is 10 a second: 450 at t, 470 at t + 2; the first end stamped late, the second on time
                crossings({ t - 1, 440, 450 }, { t + late, 450, 460 }, { t + 1, 460, 470 }, { t + 2, 470, 480 })
                unknown(t + 3, MANA)
            end
            assert.is_true(R.regE[MANA] > 10, R.regE[MANA])
            assert.is_true(R.regL[MANA] <= 10, R.regL[MANA])
        end)

        -- (band-edge review finding 4) the bound's edge: a first end exactly band.stamp late reads the pair's low end
        -- at the truth itself
        it("reads a pair whose first end is exactly band.stamp late with its low end at the truth", function()
            crossings({ 19, 440, 450 }, { 20 + I.BAND_STAMP, 450, 460 }, { 21, 460, 470 }, { 22, 470, 480 })
            assert.is_true(R.regE[MANA] > 10, R.regE[MANA])
            within(10, R.regE[MANA] - R.regQ[MANA], 1e-9) -- the seed 10, then the low end 20 / 2
        end)

        -- (L1967, probe L1800 p111) a live pair's first end, against the value's own crossing, was late by up to
        -- 0.143 s out of the rule (47 pairs, 1% edges): a client step (0.1 s, to 0.116 at 63 fps) and a frame of
        -- firing jitter; the floor's rate stays at or under the truth over such pairs
        it("keeps the floor's rate at or under the truth over pairs whose first end is 0.143 s late (L1967)", function()
            for k = 1, 6 do
                local t = 20 * k
                crossings({ t - 1, 440, 450 }, { t + 0.143, 450, 460 }, { t + 1, 460, 470 }, { t + 2, 470, 480 })
                unknown(t + 3, MANA)
            end
            assert.is_true(R.regL[MANA] <= 10, R.regL[MANA])
        end)

        -- (L1967, probe L1800 p111) the bar shows whole points: a 1% edge such as 87.2 is crossed when the display
        -- reaches 88, (88 - 87.2) / rate after the value passed it (0.08 s at 10 a second, 0.4 s at 2 inside the rule),
        -- then up to a client step more; read at its whole point, the pair's start needs only the step
        it(
            "reads a pair's start at its whole point: a fractional edge crossed late keeps the floor under the truth",
            function()
                for k = 1, 6 do
                    local t = 20 * k
                    -- cells 21.8 wide, truth 10 a second: 87.2 at t - 0.18, the bar's 88 at t - 0.1, stamped a client step
                    -- later at t; 109 (a whole edge) at t + 2, on time
                    crossings({ t - 2.5, 65.4, 87.2 }, { t, 87.2, 109 }, { t + 2, 109, 130.8 })
                    unknown(t + 3, MANA)
                end
                assert.is_true(R.regL[MANA] <= 10, R.regL[MANA])
            end
        )

        it("the first band, a widened one, one whose hi alone moved and a jump are none", function()
            assert.are.equal(10, crossings({ 9.5, 450, 460 }, { 11.2, 460, 470 }))
            assert.are.equal(10, crossings({ 12.5, 460, 480 }, { 14, 460, 475 }, { 16, 440, 480 }))
            assert.are.equal(10, crossings({ 17, 480, 490 }, { 18.5, 500, 510 }, { 20, 540, 550 }))
        end)

        it("an own spend, a gain or a new max between voids the pair", function()
            crossings({ 9.5, 440, 450 }, { 10, 450, 460 })
            I.ResourceShift(MANA, -1, 10.1, Obs.CastSuccess)
            assert.are.equal(10, crossings({ 11.3, 460, 470 }))
            S.Direct(Obs.Read, 11.4, MANA, 1000 + 1, I.ReadOf.Max)
            assert.are.equal(10, crossings({ 12.5, 470, 480 }))
        end)

        -- T1 (Holy Shock seed 13): a gain at 30.800 lifted the value mid-cell, the band stamped 30.800 rose to the last
        -- top, and the next crossing read 11.6 a second for 7.54
        it("a band rising at our own change, or within the margin after it, starts no pair", function()
            for k, lag in ipairs({ 0, 1 / 60, I.BAND_MARGIN_MANA - 0.01 }) do
                local t = 20 * k -- later than the iteration before, whose bands run to t + 2
                crossings({ t - 1, 440, 450 }, { t - 0.5, 450, 460 })
                I.ResourceShift(MANA, 5, t, Obs.CastSuccess) -- inside the cell: the bar shows it as the next one
                crossings({ t + lag, 460, 470 })
                assert.are.equal(10, crossings({ t + lag + 1.2, 470, 480 }), lag)
                unknown(t + 2, MANA)
            end
        end)

        -- (L1967, probe L1800 p111) live, a change of ours can show a client step late (7 of 89 spends moved
        -- 0.094-0.124 s after their success) and the band stamps it two frames after (0.067 at 30 fps): a rise stamped
        -- 0.19 s after our change is still that change shown
        it("a band rising a client step and two frames at 30 fps after our change starts no pair (L1967)", function()
            crossings({ 19, 440, 450 }, { 19.5, 450, 460 })
            I.ResourceShift(MANA, 5, 20, Obs.CastSuccess)
            crossings({ 20.19, 460, 470 })
            assert.are.equal(10, crossings({ 21.39, 470, 480 }))
        end)

        -- (L1832 call 5a) the server refunds an avoided cast at its success, the belief at its row ~0.47 s later: a
        -- crossing measures band values only, the cast's booked spend and the late refund each start the pair over,
        -- so no pair holds the unbooked refund (no I.RefundPending guard here)
        it("a refundable cast between crossings, its avoid row late: the pairs measure the true regen", function()
            crossings({ 9.5, 440, 450 }, { 10, 450, 460 }) -- the mark at 450
            S.Direct(Obs.CastSuccess, 10.3, JAB, 30, 1) -- truth 453 - 30 + 24 (the server's refund) = 447
            band(11.05, MANA, 450, 460, 11) -- 454: the same cell as the mark's, across the cast
            I.Fold(11.05)
            crossings({ 11.6, 460, 470 }, { 12.6, 470, 480 })
            S.Direct(Obs.Avoided, 12.9, JAB, 10.3, I.HitKind.DODGE) -- the late row: 24 booked now
            I.Fold(12.9)
            local e = crossings({ 13.6, 480, 490 }, { 14.6, 490, 500 })
            assert.are.equal(1, I.avoidsRun)
            assert.is_true(math.abs(e - 10) < 1e-6, e)
        end)

        it("an exact band's pins measure nothing themselves", function()
            assert.are.equal(10, crossings({ 10, 40, 41, NRG }, { 12, 45, 46, NRG }, { 14, 58, 59, NRG }))
        end)
    end)

    -- The hold after our own change, generalised to every event we know of after the stamp (owner L1673): the band
    -- describes an earlier moment, so what stepped forward from it stands until the band moves or its delay has passed.
    describe("events after the stamp step forward from it", function()
        local function held(r, lo, hi, bt, from, want)
            for _, after in ipairs({ 0, 0.04, 0.08, 0.12, 0.16 }) do -- the same band at every drain
                band(from + after, r, lo, hi, bt)
                I.Fold(from + after)
                assert.is_true(
                    math.abs(R.est0[r] - want) < 2.5,
                    ("+%s: want %s, got %s"):format(after, want, R.est0[r])
                )
            end
        end

        it("an own spend: a band older than it is skipped, for the band's delay at most", function()
            at(10)
            band(10, MANA, 450, 460)
            I.Fold(10)
            I.ResourceShift(MANA, -100, 10.05, Obs.CastSuccess)
            held(MANA, 450, 460, 10, 10.05, 360) -- no flash back over the spend
            band(10.05 + SHOWS + 0.01, MANA, 450, 460, 10) -- the spend stayed inside the band
            I.Fold(10.05 + SHOWS + 0.01)
            assert.are.equal(450, R.lo0[MANA])
        end)

        it("spend-late: the old band is held; the band that shows the spend applies at once", function()
            at(10)
            band(10, MANA, 450, 460)
            I.Fold(10)
            I.ResourceShift(MANA, -100, 10.05, Obs.CastSuccess)
            band(10.06, MANA, 450, 460, 10)
            band(10.1, MANA, 340, 350, 10.09)
            I.Fold(10.1)
            is(MANA, 340, 350 - EPS, 350 - EPS)
        end)

        it("spend-first: counted twice for the band's delay at most, low", function()
            at(10)
            band(10, MANA, 450, 460)
            band(10.02, MANA, 350, 360, 10.01)
            S.Direct(Obs.CastSuccess, 10.05, NUKE, 100, 0) -- folded with the band that already shows it
            band(10.05, MANA, 350, 360, 10.01)
            I.Fold(10.05)
            assert.is_true(R.lo0[MANA] < 350 and R.est0[MANA] < 350)
            band(10.05 + SHOWS + 0.01, MANA, 350, 360, 10.01)
            I.Fold(10.05 + SHOWS + 0.01)
            assert.are.equal(350, R.lo0[MANA])
        end)

        it("a band stamped in our change's own frame is held too", function()
            at(10)
            band(10, MANA, 450, 460)
            I.Fold(10)
            I.ResourceShift(MANA, -100, 10.05, Obs.CastSuccess)
            band(10.08, MANA, 450, 460, 10.05)
            I.Fold(10.08)
            assert.is_true(R.est0[MANA] < 400)
        end)

        it("an own gain steps forward", function()
            at(10)
            band(10, MANA, 450, 460)
            I.Fold(10)
            I.ResourceShift(MANA, 200, 10.05, Obs.CastSuccess)
            held(MANA, 450, 460, 10, 10.05, 660)
        end)

        it("a landed swing after the stamp steps forward, est, lo and hi", function()
            at(9.9)
            band(10, RAGE, 20, 21)
            S.Direct(Obs.Swing, 10.05, 1, 0, 4)
            S.Direct(Obs.Swing, 10.05, 1, 1, 1)
            I.Fold(10.05)
            held(RAGE, 20, 21, 10, 10.05, 30)
            assert.is_true(R.lo0[RAGE] > 20 and R.hi0[RAGE] > 30)
            band(10.05 + SHOWS + 0.01, RAGE, 20, 21, 10) -- no change shown: it paid none
            I.Fold(10.05 + SHOWS + 0.01)
            is(RAGE, 20, 20, 20)
        end)

        it("a swing at or before the stamp is in the band", function()
            at(9.9)
            S.Direct(Obs.Swing, 10, 1, 0, 4)
            band(10.02, RAGE, 30, 31, 10)
            S.Direct(Obs.Swing, 10.02, 1, 1, 1)
            band(10.04, RAGE, 30, 31, 10.02)
            I.Fold(10.04)
            is(RAGE, 30, 30, 30)
        end)

        -- (review I5 a; owner L1723, option A) the rage of a hit on us shows at the damage, its row up to 0.57 s later
        for _, case in ipairs({
            { "a plain amount", 1, 80 },
            { "a secret amount", 1, -1 },
            { "a block and its reaction's gain", 3, 30 },
            { "a partly blocked wound and its reaction's gain", 2, 80 },
            { "a critical wound and its reaction's gain", 1, 80, true },
            { "an avoid", 4, 30 },
        }) do
            it("a hit row on us changes nothing in the value: " .. case[1], function()
                at(10)
                S.Direct(Obs.CombatStart, 10) -- the taken rate is a fight's
                band(10.04, RAGE, 17, 18, 10)
                S.Direct(Obs.PlayerHit, 10.45, case[2], case[3], 20)
                if case[4] then
                    S.Direct(Obs.PlayerCrit, 10.45)
                end
                I.Fold(10.45)
                is(RAGE, 17, 17, 17)
                local bin = case[3] > 0 and case[3] / 100 or 0
                assert.are.equal(bin, VS.TakenRate(fs.RAGE, 10.45)) -- the bin stays
                local used = I.bandUsed[RAGE]
                band(10.46, RAGE, 17, 18, 10) -- and no hold
                I.Fold(10.46)
                assert.are.equal(used + 1, I.bandUsed[RAGE])
                assert.are.equal(0, I.nowErrors)
            end)
        end

        it("no band live: a hit row and its reaction's gain step as today", function()
            at(10)
            set(RAGE, 20, 20, 20)
            S.Direct(Obs.PlayerHit, 10.05, 1, 80, 20)
            S.Direct(Obs.PlayerCrit, 10.05)
            S.Direct(Obs.PlayerHit, 10.05, 1, -1, 20) -- a secret amount: none
            I.Fold(10.05)
            assert.are.equal(20 + 8 + 5, R.est0[RAGE])
        end)

        it("a periodic tick steps forward from its own time", function()
            at(6)
            S.Direct(Obs.CombatStart, 7)
            band(9.9, RAGE, 20, 21)
            I.Fold(9.9)
            I.Settle(10) -- the tick at 10
            held(RAGE, 20, 21, 9.9, 10, 23)
        end)

        -- (L2402) a tick modelled after the band's stamp: the value then lay in that band, so the top is at least the
        -- band's top and the tick (the bar's whole point drops up to one point, and rage no row may book can show there);
        -- lo and est only step (they stay under)
        local function ticked(lo, bt, shift) -- a band pinned at 20, stamped 9.5, `shift` at 9.8; then [lo, lo + 1) at 10
            at(6)
            S.Direct(Obs.CombatStart, 7)
            band(9.5, RAGE, 20, 21)
            I.Fold(9.5)
            I.ResourceShift(RAGE, shift or 0, 9.8, Obs.CastSuccess)
            I.Settle(10) -- the tick at 10: 3
            band(10, RAGE, lo, lo + 1, bt)
            I.Fold(10)
        end
        local function step(want, truth)
            assert.are.same({ want, want }, { R.lo0[RAGE], R.est0[RAGE] })
            local hi = R.hi0[RAGE]
            assert.is_true(hi >= truth - 1e-9 and hi < truth + 1, hi .. " against " .. truth)
        end

        it("a tick on a pinned band: the top moves from the band's top (L2402)", function()
            ticked(20, 9.5) -- the truth 20.87
            step(23, 23.87)
        end)

        it("a tick after a spend the pinned band's point still covers: the same (L2402)", function()
            ticked(20, 9.5, -0.4) -- a cast of 2 that gave 1.6 back: 20.87 -> 20.47, the bar's 20
            step(22.6, 23.47)
        end)

        it("a band that rose just before a tick, held by it: the top keeps the rise (L2402)", function()
            ticked(25, 9.95) -- a block's 5 at 9.95 on 20.87: its row books nothing under a live band
            step(23, 28.87)
        end)

        it("a held band's rise with a swing in flight keeps the swing's lift in the top (L2402)", function()
            at(6)
            S.Direct(Obs.CombatStart, 7)
            band(9.5, RAGE, 20, 21)
            I.Fold(9.5)
            band(9.92, RAGE, 25, 26, 9.9)
            I.Fold(9.92)
            S.Direct(Obs.Swing, 9.95, 1, 0, 4) -- a main swing at 9.95, its row to come
            I.Fold(9.95)
            I.Settle(10)
            band(10, RAGE, 25, 26, 9.9)
            I.Fold(10)
            assert.is_true(R.hi0[RAGE] >= 28.87 + 10, R.hi0[RAGE])
            S.Direct(Obs.SwingSettled, 10.01, 1, 9.95, I.HitKind.DODGE)
            I.Fold(10.01)
            assert.is_true(R.hi0[RAGE] >= 28.87 and R.hi0[RAGE] < 29.87, R.hi0[RAGE])
        end)

        it("a short answer since the tick stays in the top under the held band (L2402)", function()
            ticked(25, 9.95)
            answer(10.05, PUNCH, false)
            band(10.1, RAGE, 25, 26, 9.95)
            I.Fold(10.1)
            assert.are.equal(20 - EPS, R.hi0[RAGE])
        end)

        it("a tick the band had the time to show and did not is not counted again (L2402)", function()
            ticked(20, 9.5)
            band(12.9, RAGE, 20, 21, 9.5) -- past the delay: the tick at 10 paid nothing
            I.Fold(12.9)
            I.Settle(13) -- the next tick
            band(13, RAGE, 20, 21, 9.5)
            I.Fold(13)
            step(23, 23.87)
        end)

        it("a wide band narrowed by the record's own top keeps that top and the tick's step (L2402)", function()
            at(6)
            S.Direct(Obs.CombatStart, 7)
            band(9.5, RAGE, 20, 30)
            I.Fold(9.5)
            set(RAGE, 20, 22, 24)
            I.Settle(10)
            band(10, RAGE, 20, 30, 9.5)
            I.Fold(10)
            is(RAGE, 23, 25, 27)
        end)

        it("a spend the band cannot show yet holds it: a tick moves the top by its step alone (L2402)", function()
            at(6)
            S.Direct(Obs.CombatStart, 7)
            band(9.5, RAGE, 20, 21)
            I.Fold(9.5)
            I.ResourceShift(RAGE, -10, 9.9, Obs.CastSuccess)
            I.Settle(10)
            band(10, RAGE, 20, 21, 9.5)
            I.Fold(10)
            is(RAGE, 13, 13, 13)
        end)

        it("a tick with no live band, or a hold with no tick, moves the top by its step alone (L2402)", function()
            at(6)
            S.Direct(Obs.CombatStart, 7)
            band(20, RAGE, 20, 21)
            I.Fold(20)
            unknown(20.1, RAGE)
            I.Fold(20.1)
            I.Settle(22) -- the tick at 22
            is(RAGE, 23, 23, 23)
            band(22.3, RAGE, 20, 21, 22.2)
            I.Fold(22.3)
            S.Direct(Obs.Swing, 22.35, 1, 0, 4)
            S.Direct(Obs.Swing, 22.35, 1, 1, 1)
            I.Fold(22.35)
            local hi = R.hi0[RAGE]
            band(22.4, RAGE, 60, 61, 22.3) -- a rise of its own, held by the swing's step
            I.Fold(22.4)
            assert.are.equal(hi, R.hi0[RAGE])
        end)

        -- (review I3) the bars show the spend late and a regen crossing stamps a newer band first
        it("spend-late, a newer stamp that cannot show the spend: still held", function()
            at(10)
            band(10, NRG, 90, 91)
            I.Fold(10)
            I.ResourceShift(NRG, -40, 10.01, Obs.CastSuccess)
            band(10.07, NRG, 91, 92, 10.02)
            I.Fold(10.07)
            assert.is_true(R.lo0[NRG] < 52 and R.est0[NRG] < 52, R.lo0[NRG])
            band(10.1, NRG, 51, 52, 10.06) -- it shows the spend: at once
            I.Fold(10.1)
            is(NRG, 51, 51, 51)
            band(10.14, NRG, 95, 96, 10.12) -- and the hold is over: a gain since is no held band
            I.Fold(10.14)
            is(NRG, 95, 95, 95)
        end)

        it("a spend that stayed unseen is held for the band's delay at most", function()
            at(10)
            band(10, NRG, 90, 91)
            I.Fold(10)
            I.ResourceShift(NRG, -40, 10.01, Obs.CastSuccess)
            band(10.01 + SHOWS + 0.01, NRG, 91, 92, 10.1)
            I.Fold(10.01 + SHOWS + 0.01)
            is(NRG, 91, 91, 91)
        end)

        -- (review I4) the display ahead of the cast event: the band already holds the gain
        local function gainFirst()
            at(10)
            band(10, NRG, 5, 6)
            band(10.08, NRG, 45, 46, 10.06)
            band(10.1, NRG, 46, 47, 10.08) -- a regen crossing since
            I.Fold(10.1)
            I.ResourceShift(NRG, 40, 10.11, Obs.CastSuccess)
            band(10.11, NRG, 46, 47, 10.08)
        end

        it("gain-first: no hold for a gain the band already shows", function()
            gainFirst()
            I.Fold(10.11)
            is(NRG, 46, 46, 46)
        end)

        it("gain-first: a short answer over that band stands", function()
            gainFirst()
            answer(10.11, SMASH, false) -- 60: the double count would have explained it
            I.Fold(10.11)
            is(NRG, 46, 46, 46)
            assert.is_true(R.sinceShort[NRG] < math.huge) -- heard short, never "not"
        end)

        it("gain-first: a short answer under that band still wins (L1675)", function()
            gainFirst()
            answer(10.11, STAB, false) -- 40: inside what the gain would explain
            I.Fold(10.11)
            is(NRG, 40 - EPS, 40 - EPS, 40 - EPS)
        end)

        it("gain-first inside a wide band: the gain is in the low end already, never twice in lo", function()
            at(10)
            band(10, MANA, 450, 460)
            band(10.08, MANA, 460, 470, 10.06) -- 457 and a gain of 5: 462
            I.Fold(10.11)
            I.ResourceShift(MANA, 5, 10.11, Obs.CastSuccess)
            band(10.11, MANA, 460, 470, 10.06)
            I.Fold(10.11)
            assert.is_true(R.lo0[MANA] < 462, R.lo0[MANA]) -- the truth
            assert.is_true(R.est0[MANA] >= 460 and R.hi0[MANA] >= 465)
        end)

        -- (re-review N3) a roll's floor (amount - spread) is no second step in lo either
        it("gain-first, a spread gain inside a wide band: never twice in lo", function()
            at(10)
            band(10, MANA, 450, 460)
            band(10.08, MANA, 460, 470, 10.06) -- 457 and a gain of 5 +-1: 462
            I.Fold(10.11)
            I.ResourceGainSpread(MANA, 5, 1, 10.11, Obs.CastSuccess)
            band(10.11, MANA, 460, 470, 10.06)
            I.Fold(10.11)
            assert.is_true(R.lo0[MANA] < 462, R.lo0[MANA])
            assert.is_true(R.est0[MANA] >= 460 and R.hi0[MANA] >= 465)
        end)

        -- (L2269) characterization, green on the base before this lane: a random-roll restore keeps its whole spread in
        -- lo until a fact narrows it; a band stamped after the restore, past its hold, is that fact (the default arm has
        -- none: no band, and no plain restore amount reaches the belief), so the roll's spread leaves lo at the first band
        -- that shows it; a band stamped before the restore shows the value before it and narrows nothing
        it("characterization (L2269): a band narrows a roll's spread once the restore shows", function()
            at(10)
            band(10, MANA, 400, 410)
            I.Fold(10)
            I.ResourceGainSpread(MANA, 300, 100, 10.05, Obs.CastSuccess) -- a roll of 200 to 400; the truth 723
            I.Fold(10.05)
            assert.is_true(R.lo0[MANA] < 620 and R.hi0[MANA] > 800, R.lo0[MANA] .. " " .. R.hi0[MANA])
            band(10.3, MANA, 720, 730, 10.25)
            I.Fold(10.3)
            assert.is_true(R.lo0[MANA] >= 720 - 1e-9 and R.hi0[MANA] <= 730, R.lo0[MANA] .. " " .. R.hi0[MANA])
        end)

        it("characterization (L2269): a band stamped before the restore keeps the roll's spread", function()
            at(10)
            band(10, MANA, 400, 410)
            I.Fold(10)
            I.ResourceGainSpread(MANA, 300, 100, 10.05, Obs.CastSuccess) -- a roll of 200 to 400; the truth 723
            I.Fold(10.05)
            -- a regen crossing before the restore, re-asserted inside the band's delay behind it (SHOWS: past it, a band
            -- that still shows no restore says none came)
            band(10.15, MANA, 410, 420, 10.02)
            I.Fold(10.15)
            local lo, hi = R.lo0[MANA], R.hi0[MANA]
            assert.is_true(lo <= 723 and hi >= 723 and hi - lo >= 200, lo .. " " .. hi)
        end)

        -- (L2243, review minor 8) a short answer's lag rides on the published top only up to the top before it; a yes that
        -- opens the top (to a live band's, L1675) ends as much of it, so the published top stays the band's ceiling
        it("a yes opening the top to a live band's ends a short answer's lag there (L2243)", function()
            at(10)
            band(10, NRG, 30, 70)
            I.Fold(10)
            answer(10.05, STAB, false) -- short at 40: the published top 40 - EPS plus the regen the answer may lag
            I.Fold(10.05)
            assert.is_true(VS.Power(NRG, 10.05).hi > 40, VS.Power(NRG, 10.05).hi)
            answer(10.06, SMASH, true) -- a yes at 60 over that top: it opens to the band's 70 - EPS
            I.Fold(10.06)
            assert.is_true(R.hi0[NRG] >= 70 - EPS - 1e-9, R.hi0[NRG])
            assert.is_true(VS.Power(NRG, 10.06).hi <= 70 - EPS + 1e-9, VS.Power(NRG, 10.06).hi)
        end)

        it("a rise smaller than the gain is another's: the gain still steps forward", function()
            at(10)
            band(10, NRG, 5, 6)
            band(10.08, NRG, 6, 7, 10.06)
            I.Fold(10.08)
            I.ResourceShift(NRG, 40, 10.11, Obs.CastSuccess)
            band(10.11, NRG, 6, 7, 10.06)
            I.Fold(10.11)
            assert.is_true(R.est0[NRG] >= 46, R.est0[NRG])
        end)

        it("one rise explains one gain", function()
            gainFirst()
            I.Fold(10.11)
            I.ResourceShift(NRG, 40, 10.11, Obs.CastSuccess)
            band(10.12, NRG, 46, 47, 10.08)
            I.Fold(10.12)
            assert.is_true(R.est0[NRG] >= 86, R.est0[NRG])
        end)

        it("a refund is no change of now (paid at the cast): no hold", function()
            at(10)
            band(10, MANA, 450, 460)
            I.Fold(10)
            I.Refund(MANA, 80, 10.05)
            band(10.05, MANA, 450, 460, 10)
            I.Fold(10.05)
            assert.are.equal(460 - EPS, R.est0[MANA])
        end)

        it("the rest assumption outlives a held band", function()
            at(10)
            I.ResourceShift(MANA, -100, 10, Obs.CastSuccess)
            band(10.02, MANA, 990, 1000, 9.9)
            I.Fold(10.02)
            assert.is_true(R.assume[MANA] and R.lo0[MANA] + R.over[MANA] >= 900)
            assert.are.equal(0, I.bandUsed[MANA])
        end)
    end)

    -- Calibration from band pins (owner L1673): a band change covers (the last stamp, this stamp]; only a window with
    -- exactly one source teaches, into the existing scale. A hit on us teaches nothing (owner L1723).
    describe("clean windows", function()
        before_each(function()
            at(6)
            S.Direct(Obs.CombatStart, 7)
            I.Fold(7)
            band(8, RAGE, 10, 11) -- past the ticks at 7: the next ones at 10, 13
            band(9, RAGE, 10, 11, 8)
            band(10.01, RAGE, 13, 14, 10) -- the tick's own window
            I.Fold(10.01)
            I.Settle(10.01)
        end)

        -- one main-hand swing at 11 whose rage shows at 11.03: `rise` points; settled at its row by `outcome`
        local function swing(rise, outcome, more, crit, waiting)
            S.Direct(Obs.Swing, 11, 1, 0, 4)
            if more then
                more()
            end
            band(11.05, RAGE, 13 + rise, 14 + rise, 11.03)
            I.Fold(11.05)
            I.Settle(11.05)
            if outcome == I.HitKind.WOUND then
                S.Direct(Obs.Swing, 11, 1, 1, 1)
                if crit then
                    S.Direct(Obs.Swing, 11.45, 1, 1, 3)
                end
            end
            if outcome then
                S.Direct(Obs.SwingSettled, 11.45, 1, 11, outcome)
            end
            band(11.46, RAGE, 13 + rise, 14 + rise, 11.03)
            I.Fold(11.46)
            I.Settle(11.46)
            if not waiting then -- past the row's lag (review I5 b)
                band(11.7, RAGE, 13 + rise, 14 + rise, 11.03)
                I.Fold(11.7)
                I.Settle(11.7)
            end
            return R.scale[RAGE]
        end

        it("one landed swing alone teaches the scale its rise", function()
            assert.is_true(math.abs(swing(14, I.HitKind.WOUND) - (1 + I.ALPHA * 0.4)) < 1e-6, R.scale[RAGE])
        end)

        it("its crit's extra is no part of the step", function()
            assert.is_true(math.abs(swing(18, I.HitKind.WOUND, nil, true) - (1 + I.ALPHA * 0.4)) < 1e-6, R.scale[RAGE])
        end)

        it("a swing and a hit in one window teach nothing; the value is still pinned", function()
            local s = swing(14, I.HitKind.WOUND, function()
                S.Direct(Obs.PlayerHit, 11.01, I.HitKind.WOUND, -1, 20)
            end)
            assert.are.equal(1, s)
            is(RAGE, 27, 27, 27)
        end)

        for _, case in ipairs({
            {
                "our cast",
                function()
                    S.Direct(Obs.CastSuccess, 11.01, 1, 0, 0)
                end,
            },
            {
                "a gain of ours",
                function()
                    I.Fold(11.01)
                    I.ResourceShift(1, 2, 11.01, Obs.CastSuccess)
                end,
            },
            {
                "a second swing",
                function()
                    S.Direct(Obs.Swing, 11.02, 1, 0, 4)
                end,
            },
            {
                "an avoid on us",
                function()
                    S.Direct(Obs.PlayerHit, 11.01, I.HitKind.DODGE, 0, 20)
                end,
            },
        }) do
            it(case[1] .. " beside the swing teaches nothing", function()
                assert.are.equal(1, swing(14, I.HitKind.WOUND, case[2]))
            end)
        end

        it("an avoided swing teaches nothing", function()
            assert.are.equal(1, swing(14, I.HitKind.DODGE))
        end)

        it("a swing with no row is no landed one", function()
            assert.are.equal(1, swing(14, -1))
        end)

        it("a swing not settled yet teaches nothing", function()
            assert.are.equal(1, swing(14))
        end)

        it("a gain dated back into the window (a reaction of that swing) unteaches it", function()
            S.Direct(Obs.Swing, 11, 1, 0, 4)
            band(11.05, RAGE, 27, 28, 11.03)
            I.Fold(11.05)
            I.Settle(11.05)
            S.Direct(Obs.SwingSettled, 11.45, 1, 11, I.HitKind.WOUND)
            I.Fold(11.45)
            I.ResourceShift(RAGE, 5, 11, Obs.SwingSettled, 1)
            I.Settle(11.7)
            assert.are.equal(1, R.scale[RAGE])
        end)

        it("a periodic tick in the window teaches nothing", function()
            S.Direct(Obs.Swing, 12.95, 1, 0, 4) -- the tick at 13
            band(13.02, RAGE, 27, 28, 13.01)
            S.Direct(Obs.SwingSettled, 13.4, 1, 12.95, I.HitKind.WOUND)
            I.Fold(13.7)
            I.Settle(13.7)
            assert.are.equal(1, R.scale[RAGE])
        end)

        it("an event past the margin after the stamp is the next window's", function()
            S.Direct(Obs.Swing, 11.02, 1, 0, 4)
            band(11.03, RAGE, 14, 15, 10.95) -- a change before the swing (rage keeps the 0.05 row: L1800 measured mana)
            band(11.07, RAGE, 28, 29, 11.05) -- its rage
            S.Direct(Obs.SwingSettled, 11.45, 1, 11.02, I.HitKind.WOUND)
            I.Fold(11.7)
            I.Settle(11.7)
            assert.is_true(math.abs(R.scale[RAGE] - (1 + I.ALPHA * 0.4)) < 1e-6, R.scale[RAGE])
        end)

        -- (review I5 b) a hit's rage is in the band up to 0.57 s before its row on us
        it("a swing's sample waits out the row's lag", function()
            assert.are.equal(1, swing(14, I.HitKind.WOUND, nil, nil, true))
        end)

        for _, kind in ipairs({ 1, 2 }) do
            it("a wound row on us within the lag after the window unteaches it, kind " .. kind, function()
                swing(14, I.HitKind.WOUND, nil, nil, true)
                S.Direct(Obs.PlayerHit, 11.55, kind, -1, 20) -- damage at 11, in the window
                I.Fold(11.7)
                I.Settle(11.7)
                assert.are.equal(1, R.scale[RAGE])
            end)
        end

        -- (re-review N4) a row of any kind whose `taken` pays was rage up to the lag ago
        for _, kind in ipairs({ 3, 4, 5 }) do
            it("a row of kind " .. kind .. " whose taken pays unteaches it, as a wound's", function()
                swing(14, I.HitKind.WOUND, nil, nil, true)
                S.Direct(Obs.PlayerHit, 11.55, kind, 30, 20)
                I.Fold(11.7)
                I.Settle(11.7)
                assert.are.equal(1, R.scale[RAGE])
            end)

            it("a row of kind " .. kind .. " that pays nothing leaves it taught", function()
                swing(14, I.HitKind.WOUND, nil, nil, true)
                S.Direct(Obs.PlayerHit, 11.55, kind, 0, 20)
                I.Fold(11.7)
                I.Settle(11.7)
                assert.is_true(math.abs(R.scale[RAGE] - (1 + I.ALPHA * 0.4)) < 1e-6, R.scale[RAGE])
            end)
        end

        it("a wound row past the lag leaves it taught", function()
            swing(14, I.HitKind.WOUND, nil, nil, true)
            S.Direct(Obs.PlayerHit, 11.68, 1, -1, 20)
            I.Fold(11.7)
            I.Settle(11.7)
            assert.is_true(math.abs(R.scale[RAGE] - (1 + I.ALPHA * 0.4)) < 1e-6, R.scale[RAGE])
        end)

        -- (review I5 d) an event within the margin after a stamp may lie on either side of it
        it("an event just after the stamp, heard before the band: neither window is clean", function()
            S.Direct(Obs.Swing, 11.02, 1, 0, 4)
            band(11.03, RAGE, 14, 15, 11.01)
            band(11.07, RAGE, 28, 29, 11.05)
            S.Direct(Obs.SwingSettled, 11.45, 1, 11.02, I.HitKind.WOUND)
            I.Fold(11.7)
            I.Settle(11.7)
            assert.are.equal(1, R.scale[RAGE])
        end)

        it("an event just after the stamp, heard after the band: the window it closed is unclean", function()
            S.Direct(Obs.Swing, 11, 1, 0, 4)
            band(11.05, RAGE, 27, 28, 11.03)
            S.Direct(Obs.CastSuccess, 11.07, 1, 0, 0)
            S.Direct(Obs.SwingSettled, 11.45, 1, 11, I.HitKind.WOUND)
            I.Fold(11.7)
            I.Settle(11.7)
            assert.are.equal(1, R.scale[RAGE])
        end)

        it("an event just after the stamp, heard after the band: the open window is unclean", function()
            band(10.99, RAGE, 14, 15, 10.97)
            S.Direct(Obs.Swing, 11, 1, 0, 4)
            band(11.05, RAGE, 28, 29, 11.03)
            S.Direct(Obs.SwingSettled, 11.45, 1, 11, I.HitKind.WOUND)
            I.Fold(11.7)
            I.Settle(11.7)
            assert.are.equal(1, R.scale[RAGE])
        end)

        -- (review I5 c, cut; owner L1723) a hit's row is not its moment: rage per hit is not learned
        for _, kind in ipairs({ 1, 2 }) do
            it("a hit alone in a window teaches nothing, kind " .. kind, function()
                S.Direct(Obs.PlayerHit, 11, kind, -1, 20)
                band(11.02, RAGE, 20, 21, 11)
                band(11.3, RAGE, 20, 21, 11)
                S.Direct(Obs.PlayerHit, 11.4, kind, -1, 20)
                band(11.4, RAGE, 20, 21, 11)
                I.Fold(11.4)
                is(RAGE, 20, 20, 20)
                assert.is_nil(R.hitE)
                assert.are.equal(0, VS.TakenRate(fs.RAGE, 11.4))
            end)
        end

        it("allocates nothing", function()
            local t = 20
            assert.are.equal(
                0,
                alloc.bytes(function()
                    t = t + 2
                    S.Direct(Obs.Swing, t, 1, 0, 4)
                    band(t + 0.05, RAGE, 20 + t % 4 * 5, 21 + t % 4 * 5, t + 0.03)
                    S.Direct(Obs.SwingSettled, t + 0.45, 1, t, I.HitKind.WOUND)
                    S.Direct(Obs.PlayerHit, t + 0.9, 1, -1, 20)
                    band(t + 0.95, RAGE, 27 + t % 4 * 5, 28 + t % 4 * 5, t + 0.93)
                    I.Fold(t + 0.95)
                    I.Settle(t + 0.95)
                end, 500)
            )
        end)
    end)

    it("allocates nothing over bands, re-asserts and answers", function()
        local t = 10
        assert.are.equal(
            0,
            alloc.bytes(function()
                t = t + 0.05
                local k = math.floor(t) % 2
                band(t, MANA, 450 + 10 * k, 460 + 10 * k, math.floor(t))
                band(t, RAGE, 12 + 10 * k, 13 + 10 * k, math.floor(t))
                answer(t, PUNCH, k == 1)
                I.Fold(t)
                I.Settle(t)
            end, 1000)
        )
    end)
end)
