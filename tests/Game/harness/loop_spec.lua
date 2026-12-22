-- tests/Game/harness/loop_spec.lua (class-completion plan, Task 1): the loop is class-neutral. A stub content of a
-- non-rage power (type 3, no pack) drives two fights, and its per-hit gains reach the observer as that power.
local loop = require("Game.harness.loop")

local PT, TOKEN = 3, "ENERGY"

describe("the headless loop, class-neutral", function()
    it(
        "drives two fights of a stub energy world: content.gain answers for its power, the observer reports it",
        function()
            local asked = {}
            local stub = {
                character = function()
                    return { level = 60, power = { type = PT, token = TOKEN, max = 100 } }
                end,
                resolve = function()
                    return {}
                end,
                usable = function()
                    return {}
                end,
                uptime = function()
                    return {}
                end,
                gain = function(pt, hand)
                    asked[pt] = true
                    return hand == 1 and 5 or 0
                end,
                WORLD = { level = 60, max = 100, mobHealth = 1e9 },
            }
            local L = loop.new(stub)
            local seen = { fights = {}, power = 0, tokens = 0 }
            local m = loop.tally(L, 2, {
                duration = 12,
                on = function(run, steps)
                    seen.fights[run.W] = true
                    seen.pt, seen.truth = run.us.pt, run.us.power
                    local s = steps[#steps].obs.s -- the oracle's secret-free client
                    for i = 1, s.n do
                        if s.ev[i] == "@power" and s.a1[i] == PT then
                            seen.power = math.max(seen.power, s.a2[i])
                        elseif s.ev[i] == "UNIT_POWER_FREQUENT" and s.a2[i] == TOKEN then
                            seen.tokens = seen.tokens + 1
                        end
                    end
                end,
            })
            assert.are.equal(2, m.fights)
            local worlds = 0
            for _ in pairs(seen.fights) do
                worlds = worlds + 1
            end
            assert.are.equal(4, worlds) -- run A and run B of each fight
            assert.are.same({ [PT] = true }, asked)
            assert.are.equal(PT, seen.pt)
            assert.is_true(seen.truth > 0 and seen.power > 0 and seen.tokens > 0)
            assert.are.equal(0, m.focus) -- no pack, no flagged record
        end
    )

    it("polls on an indexed clock, t = n x tick, no running sum (L606)", function()
        local stub = {
            character = function()
                return { level = 60, power = { type = PT, token = TOKEN, max = 100 } }
            end,
            resolve = function()
                return {}
            end,
            usable = function()
                return {}
            end,
            uptime = function()
                return {}
            end,
            gain = function()
                return 0
            end,
            WORLD = { level = 60, max = 100, mobHealth = 1e9 },
        }
        local polls, last = 0, nil
        loop.tally(loop.new(stub), 1, {
            duration = 90,
            on = function(run, _, t)
                polls = run == last and polls + 1 or 1 -- each run (A, B) polls from its own 0
                last = run
                assert.are.equal(polls * 0.2, t)
            end,
        })
        assert.is_true(polls > 450)
    end)

    it("counts no poll at the world's stop as in combat: the fight ends there (L2264)", function()
        local stub = {
            character = function()
                return { level = 60, power = { type = PT, token = TOKEN, max = 100 } }
            end,
            resolve = function()
                return {}
            end,
            usable = function()
                return {}
            end,
            uptime = function()
                return {}
            end,
            gain = function()
                return 0
            end,
            WORLD = { level = 60, max = 100, mobHealth = 1e9 },
        }
        -- pull 3, duration 6: the stop at 9.0 is on the tick grid; in combat are the polls 3.0 .. 8.8
        local L = loop.new(stub)
        local run = loop.run(L, 1, { duration = 6, trace = false }, { { H = L.us } })
        assert.are.equal(30, run.combat)
    end)
end)

describe("the headless loop's CPU metric", function()
    local function stub()
        return {
            character = function()
                return { level = 60, power = { type = 1, token = "RAGE", max = 100 } }
            end,
            resolve = function()
                return {}
            end,
            usable = function()
                return {}
            end,
            uptime = function()
                return {}
            end,
            gain = function()
                return 0
            end,
            WORLD = { level = 60, max = 100, mobHealth = 1e9 },
        }
    end

    it("leaves the traced fight (the debug pass) out of the cpu samples", function()
        local L = loop.new(stub())
        -- an unkillable mob: every fight runs its full 6 s, so each counts the same ticks
        local plain = #loop.tally(L, 1, { duration = 6, trace = false }).cpu
        assert.is_true(plain > 0)
        assert.are.equal(0, #loop.tally(L, 1, { duration = 6 }).cpu) -- fight 1 runs traced by default
        assert.are.equal(plain, #loop.tally(L, 2, { duration = 6 }).cpu) -- fight 2 only
    end)

    it("times a fixed calibration workload that allocates nothing", function()
        collectgarbage("collect")
        collectgarbage("stop")
        local b0 = collectgarbage("count")
        local ms = loop.calibrate()
        local grew = collectgarbage("count") - b0
        collectgarbage("restart")
        assert.is_true(ms > 0)
        assert.are.equal(0, grew)
    end)

    it(
        "divides each tick's cpu by its own window's calibration, so a load step mid-fight does not move the ratio",
        function()
            -- the load doubles at tick 5: the ticks cost twice as much and so does the calibration timed before them
            local ratios = loop.ratios({ 4, 4, 4, 4, 8, 8, 8, 8 }, { 7, 14 }, 4)
            assert.are.equal(8, #ratios)
            for _, x in ipairs(ratios) do
                assert.are.equal(4 / 7, x)
            end
            local out = { 1 } -- appended to the caller's list
            assert.are.equal(out, loop.ratios({ 3, 6 }, { 6 }, 4, out))
            assert.are.same({ 1, 0.5, 1 }, out)
        end
    )

    it("re-times the calibration every CAL_EVERY counted ticks and reports cpu as a ratio to it", function()
        local real, every, calls = loop.calibrate, loop.CAL_EVERY, 0
        finally(function()
            loop.calibrate, loop.CAL_EVERY = real, every
        end)
        loop.calibrate = function() -- 7, 14, 21, ...: each window's own calibration
            calls = calls + 1
            return 7 * calls, 0
        end
        loop.CAL_EVERY = 10 -- a 6 s fight's ~45 ticks: several windows
        local m = loop.tally(loop.new(stub()), 2, { duration = 6 })
        local n = #m.cpu
        local windows = math.ceil(n / loop.CAL_EVERY)
        assert.is_true(windows > 1)
        -- fight 2 only (the traced fight 1 times none): run A's windows first, then run B's (the oracle's, uncounted)
        assert.are.equal(2 * windows, calls)
        assert.are.equal(1, #m.cal) -- one entry per counted fight (pack_gate.health's one-fight bar)
        assert.are.equal(7 * (windows + 1) / 2, m.cal[1]) -- the mean of the fight's windows
        local sum = 0
        for i, ms in ipairs(m.cpu) do
            sum = sum + ms / (7 * math.ceil(i / loop.CAL_EVERY))
        end
        local r = loop.summary(m)
        assert.is_true(math.abs(r.cpuRatio - sum / n) < 1e-9)
        assert.are.equal(m.cal[1], r.calMean)
        assert.is_truthy(loop.line(m):find(("ratio %.3f (calibration %.2f ms)"):format(r.cpuRatio, r.calMean), 1, true))
    end)

    it("reports the bytes allocated per counted Update, reported only", function()
        local headless = require("Game.harness.headless")
        local cycle = headless.cycle
        local function bytes(extra) -- a fresh boot each: the same allocations but `extra`
            if extra then
                headless.cycle = function(...)
                    for _ = 1, extra do
                        local _ = {}
                    end
                    return cycle(...)
                end
            end
            local m = loop.tally(loop.new(stub()), 2, { duration = 6 })
            headless.cycle = cycle
            return m, loop.summary(m)
        end
        finally(function()
            headless.cycle = cycle
        end)
        local m, r = bytes()
        assert.are.equal(math.floor(#m.cpu / loop.BYTES_EVERY), m.sampled)
        assert.is_truthy(loop.line(m):find(("bytes%%([a-z]+%%) %.0f per Update"):format(r.bytes)))
        local _, r10 = bytes(10)
        -- ten empty tables a cycle, 32 B or more each: exact whatever the collector did between the sampled cycles
        assert.is_true(r10.bytes - r.bytes >= 10 * 32, r10.bytes - r.bytes)
    end)

    it("counts a ready icon as ready while short only on the truth before its press, nothing in flight", function()
        local us = { gcdUntil = 0 }
        assert.is_true(loop.readyShort(39, { cost = 40 }, us, 1))
        assert.is_false(loop.readyShort(40, { cost = 40 }, us, 1))
        assert.is_false(loop.readyShort(39, {}, us, 1))
        assert.is_false(loop.readyShort(39, { cost = 40 }, { gcdUntil = 2 }, 1)) -- the spend of a press in flight
        assert.is_false(loop.readyShort(39, { cost = 40 }, { gcdUntil = 0, castUntil = 2 }, 1))
    end)

    it(
        "counts a waiting icon as held while ready only when the truth covers it and the oracle shows it ready",
        function()
            local ours = { name = { "x" }, time = { 0.4 }, cost = { 40 } }
            local shadow = { name = { "x" }, time = { 0 }, cost = { 40 } }
            assert.is_true(loop.heldReady(ours, shadow, 0.05, 40))
            assert.is_false(loop.heldReady(ours, shadow, 0.05, 39)) -- the truth is short: an honest wait
            assert.is_false(loop.heldReady({ name = { "x" }, time = { 0 }, cost = { 40 } }, shadow, 0.05, 40)) -- shown
            assert.is_false(loop.heldReady(ours, { name = { "y" }, time = { 0 }, cost = { 0 } }, 0.05, 40)) -- another icon
            assert.is_false(loop.heldReady(ours, { name = { "x" }, time = { 0.4 }, cost = { 40 } }, 0.05, 40)) -- both wait
            assert.is_false(loop.heldReady({ name = { false }, time = { 0 }, cost = { 0 } }, shadow, 0.05, 40))
        end
    )

    it("prints the oracle's refusal reasons ours has none of", function()
        local r = { per100 = {}, per100B = { cost = 5.5 }, per100U = {} }
        assert.is_truthy(loop.refusedLine(r):find("cost 0.0 (oracle 5.5, unmatched 0.0)", 1, true))
    end)

    it("scales the CPU bar by HEKILI_CPU_SCALE (a positive number), else 1", function()
        local gate = require("Forever.helpers.pack_gate")
        assert.are.equal(1, gate.cpuScale(nil))
        assert.are.equal(1.4, gate.cpuScale("1.4"))
        assert.are.equal(2, gate.cpuScale("5")) -- capped (L2121 m2)
        assert.is_truthy(gate.cpuBarLine():find("cpu bar " .. ("%.3f"):format(gate.CPU_RATIO), 1, true))
        if not rawget(_G, "jit") then
            assert.are.equal(1, gate.CPU_SCALE) -- PUC never scales
        end
        for _, bad in ipairs({ "", "abc", "0", "-2", "nan", "inf" }) do
            assert.are.equal(1, gate.cpuScale(bad), bad)
        end
    end)

    it("gates the ratio in pack_gate's health check, the ms figure reported only", function()
        local gate = require("Forever.helpers.pack_gate")
        local h = { errors = 0, raises = 0, selfCheck = 0, misses = {}, secrets = {} }
        assert.has_no.errors(function()
            gate.health(h, { cpuMean = 50, cpuRatio = gate.CPU_RATIO }, "line")
        end)
        assert.has.errors(function()
            gate.health(h, { cpuMean = 0, cpuRatio = gate.CPU_RATIO + 0.001 }, "line")
        end)
        h.cal = { 7 } -- one fight, one calibration: its own bar
        assert.has_no.errors(function()
            gate.health(h, { cpuMean = 0, cpuRatio = gate.CPU_RATIO_ONE_FIGHT }, "line")
        end)
        assert.has.errors(function()
            gate.health(h, { cpuMean = 0, cpuRatio = gate.CPU_RATIO_ONE_FIGHT + 0.001 }, "line")
        end)
        h.cal = { 7, 7 }
        assert.has.errors(function()
            gate.health(h, { cpuMean = 0, cpuRatio = gate.CPU_RATIO + 0.001 }, "line")
        end)
    end)
end)

describe("the headless loop between two fights on one boot", function()
    it("ends a fight killed by the last tick's press out of combat for every instance", function()
        local stub = {
            character = function()
                return { level = 60, power = { type = 1, token = "RAGE", max = 100 } }
            end,
            resolve = function()
                return {}
            end,
            usable = function()
                return {}
            end,
            uptime = function()
                return {}
            end,
            gain = function()
                return 0
            end,
            WORLD = { level = 60, max = 100, mobHealth = 1e9 },
        }
        local L = loop.new(stub)
        local o = {
            duration = 12,
            on = function(run, _, t) -- a kill after this tick's feed, as a press's would be
                if t >= 5 and not run.W.killAt then
                    run.W.emit({ kind = "spell", src = run.us, dst = run.us.target, act = "WOUND", amount = 1e12 })
                end
            end,
        }
        local a = loop.run(L, 1, o, { { H = L.us }, { H = L.oracle, plain = true } })
        assert.is_truthy(a.W.killAt)
        for _, H in ipairs({ L.us, L.oracle }) do
            assert.is_false(H.ns.VirtualStateInternal.inCombat) -- the kill's PLAYER_REGEN_ENABLED arrived
        end
        -- the next fight's fresh world: each instance hears the client's plain reads of it before anything happens
        -- (no buff, cooldown, form or totem of the last fight carried over)
        local heard = {}
        local fire = L.us.Fire
        L.us.Fire = function(ev, ...)
            heard[ev] = (heard[ev] or 0) + 1
            return fire(ev, ...)
        end
        loop.run(L, 2, { duration = 1 }, { { H = L.us } })
        L.us.Fire = fire
        assert.are.same({ 1, 1, 1, 4 }, {
            heard.UNIT_AURA and 1,
            heard.SPELL_UPDATE_COOLDOWN and 1,
            heard.UPDATE_SHAPESHIFT_FORM and 1,
            heard.PLAYER_TOTEM_UPDATE,
        })
    end)
end)

describe("the headless loop's cast bar (gap BD)", function()
    it("answers UnitCastingInfo on each instance's own clock, as GetTime", function()
        local stub = {
            character = function()
                return { level = 60, power = { type = 0, token = "MANA", max = 1000 } }
            end,
            resolve = function()
                return {}
            end,
            usable = function()
                return {}
            end,
            uptime = function()
                return {}
            end,
            gain = function()
                return 0
            end,
            WORLD = { level = 60, max = 1000, mobHealth = 1e9 },
        }
        local L = loop.new(stub)
        local seen = {}
        -- two fights as loop.fight runs them: the oracle's lone run B moves its clock past ours, and every instance's
        -- clock is far from the world's (base = its last clock + loop.GAP)
        for seed = 1, 2 do
            local pressed = false
            loop.run(L, seed, {
                duration = 6,
                on = function(run, steps, t)
                    if t >= 2 and not pressed then
                        pressed = run.W.press(run.us, "hard", { cast = 2, gcd = 1.5, spell = "hard" })
                    elseif pressed and t >= 3 and t < 3.1 then
                        for i, st in ipairs(steps) do
                            local ctl = st.H.ctl
                            local bar = ctl.casting
                            seen[#seen + 1] = bar and bar[1] <= ctl.now * 1000 and ctl.now * 1000 < bar[2] or i
                        end
                    end
                end,
            }, { { H = L.us }, { H = L.oracle, plain = true } })
            loop.run(L, seed, { duration = 20 }, { { H = L.oracle, plain = true } })
        end
        assert.are.same({ true, true, true, true }, seen)
    end)
end)

describe("the headless loop's pools between two fights (loop.rest)", function()
    local function stub(pt, world)
        return {
            character = function()
                return { level = 60, power = { type = pt, token = "POOL", max = 100 } }
            end,
            resolve = function()
                return {}
            end,
            usable = function()
                return {}
            end,
            uptime = function()
                return {}
            end,
            gain = function()
                return 0
            end,
            WORLD = world,
        }
    end
    -- at the pull our pool is drained (or filled) to `v`; the next fight on the boot starts from it through the gap
    local function twoFights(L, v)
        local o = {
            duration = 4,
            on = function(run, _, t)
                if t >= 3.5 and t < 3.7 then
                    local us = run.us
                    run.W.emit({ kind = "gain", src = us, rage = v - us.power })
                end
            end,
        }
        local a = loop.run(L, 1, o, { { H = L.us } })
        local b = loop.run(L, 2, { duration = 1 }, { { H = L.us } })
        return a, b
    end

    it("regenerates a pool at its idle rate through the gap: a fight that ended dry does not start full", function()
        local L = loop.new(stub(3, { level = 60, max = 100, mobHealth = 1e9, power = 100, regen = { [3] = 1 } }))
        local a, b = twoFights(L, 0)
        assert.is_true(a.us.power < 5) -- dry at the end (a few seconds' regen)
        assert.are.equal(math.min(100, a.us.power + loop.GAP), b.us.power0)
    end)

    it("rests at the casting rate while the last spend's five-second window is open, then at the idle rate", function()
        -- spirit 2/s, mp5 1/s: idle 3/s, casting 1/s
        local L = loop.new(stub(0, { level = 60, max = 100, mobHealth = 1e9, power = 100, fsr = { [0] = { 2, 1 } } }))
        local spentAt
        local o = {
            duration = 4,
            on = function(run, _, t)
                if t >= 4.9 and t < 5.1 then -- a spend 2 s before the fight's end
                    local us = run.us
                    run.W.emit({ kind = "gain", src = us, rage = 10 - us.power })
                    us.spentAt[0], spentAt = run.W.t, run.W.t
                end
            end,
        }
        local a = loop.run(L, 1, o, { { H = L.us } })
        local b = loop.run(L, 2, { duration = 1 }, { { H = L.us } })
        local left = spentAt + 5 - a.W.t
        assert.is_true(math.abs(left - 3) < 0.15, "window left " .. left)
        local want = math.min(100, a.us.power + 1 * left + 3 * (loop.GAP - left))
        assert.is_true(math.abs(b.us.power0 - want) < 1e-6, ("start %.3f, want %.3f"):format(b.us.power0, want))
    end)

    it(
        "rests from the instances' clock after a kill: the combat end's second counts, as the belief's gap does",
        function()
            local L = loop.new(stub(3, { level = 60, max = 100, mobHealth = 1e9, power = 100, regen = { [3] = 1 } }))
            local o = {
                duration = 20,
                on = function(run, _, t)
                    if t >= 3.5 and t < 3.7 then -- dry, then the kill at this tick
                        local us = run.us
                        run.W.emit({ kind = "gain", src = us, rage = -us.power })
                        run.W.emit({ kind = "spell", act = "WOUND", src = us, dst = us.target, amount = 2e9 })
                    end
                end,
            }
            local a = loop.run(L, 1, o, { { H = L.us } })
            local b = loop.run(L, 2, { duration = 1 }, { { H = L.us } })
            assert.are.equal(a.W.t, a.W.killAt) -- the world stopped at the kill's tick
            -- the instances' clocks ran to the kill + observer.COMBAT_END (1 s) before their gap
            assert.is_true(math.abs(b.us.power0 - (a.us.power + loop.GAP + 1)) < 1e-6, "start " .. b.us.power0)
        end
    )

    it("decays a pool by the world's stepped out-of-combat decay through the gap", function()
        local decay = { pt = 1, rate = 1, interval = 1 }
        local L = loop.new(stub(1, { level = 60, max = 100, mobHealth = 1e9, decay = decay }))
        local a, b = twoFights(L, 50)
        assert.are.equal(49, a.us.power) -- the world's stop came: its first quantum taken
        assert.are.equal(49 - loop.GAP, b.us.power0)
    end)

    -- L2441: the next world's seconds before its pull are out of combat too; the beats keep the last combat end's grid
    it("decays on through the next world's pre-pull seconds, on the last combat end's grid, to its pull", function()
        for _, killed in ipairs({ false, true }) do
            local decay = { pt = 1, rate = 1, interval = 1 }
            local L = loop.new(stub(1, { level = 60, max = 100, mobHealth = 1e9, decay = decay }))
            local function on(run, _, t)
                if t >= 3.5 and t < 3.7 then
                    run.W.emit({ kind = "gain", src = run.us, rage = 50 - run.us.power })
                    if killed then
                        run.W.emit({ kind = "spell", act = "WOUND", src = run.us, dst = run.us.target, amount = 2e9 })
                    end
                end
            end
            loop.run(L, 1, { duration = 2, on = on }, { { H = L.us } })
            local at = {}
            local b = loop.run(L, 2, {
                duration = 2,
                on = function(run, _, t)
                    if t < 4.9 then -- the stop at 5 takes its own first quantum
                        at[#at + 1] = { t, run.us.power }
                    end
                end,
            }, { { H = L.us } })
            -- the beats at 1 and 2 s; the one due at the pull's own instant (3 s) finds combat on
            local pull = 49 - loop.GAP - (loop.PULL - 1)
            assert.are.equal(49 - loop.GAP, b.us.power0)
            for _, x in ipairs(at) do
                assert.are.equal(math.max(pull, 49 - loop.GAP - math.floor(x[1] + 1e-6)), x[2], x[1])
            end
            assert.is_true(at[#at][1] > loop.PULL)
        end
    end)

    it("holds the gap's decay to a pausing aura's expiry when the fight ends inside one", function()
        local decay = { pt = 1, rate = 1, interval = 1, pausedBy = 88 }
        local L = loop.new(stub(1, { level = 60, max = 100, mobHealth = 1e9, decay = decay }))
        local a = loop.run(L, 1, {
            duration = 2,
            on = function(run, _, t)
                if t >= 3.5 and t < 3.7 then
                    run.W.emit({ kind = "gain", src = run.us, rage = 50 - run.us.power })
                    run.W.applyAura(run.us, 88, 5.9) -- to 9.5, 4.5 s past the stop at 5
                end
            end,
        }, { { H = L.us } })
        assert.are.equal(50, a.us.power) -- paused at the stop
        local b = loop.run(L, 2, { duration = 1 }, { { H = L.us } })
        assert.are.equal(50 - 26, b.us.power0) -- the beats at 4.5, 5.5 .. 29.5 s of the gap's 30
    end)

    -- a kill off the poll grid keeps its own beat phase (its combat end's), a pausing aura's expiry sets both the gap's
    -- first beat and the next fight's: { killed at, the aura's end, the gap's beats, the next fight's beats }
    it("keeps the beats' phase into the next fight: a kill between polls, a pausing aura, a kill inside one", function()
        for _, c in ipairs({
            { 3.57, nil, 31, { 0.97, 1.97, 2.97 } }, -- combat ends at 4.57, the clocks at 4.6
            { nil, 21.5, 26, { 0.5, 1.5, 2.5 } }, -- the stop at 17
            { 3.57, 9.5, 26, { 0.9, 1.9, 2.9 } },
            { 77 * 0.2, nil, 31, { 1, 2 } }, -- on a poll: its beat at 3 is the pull's own instant (float sums say 2.99..)
        }) do
            local decay = { pt = 1, rate = 1, interval = 1, pausedBy = 88 }
            local L = loop.new(stub(1, { level = 60, max = 100, mobHealth = 1e9, decay = decay }))
            local a = loop.run(L, 1, {
                duration = 14,
                on = function(run, _, t)
                    if t >= 3.3 and t < 3.5 then
                        local W, us = run.W, run.us
                        W.emit({ kind = "gain", src = us, rage = 50 - us.power })
                        if c[2] then
                            W.applyAura(us, 88, c[2] - W.t)
                        end
                        if c[1] then
                            W.at(c[1], function()
                                W.emit({ kind = "spell", act = "WOUND", src = us, dst = us.target, amount = 2e9 })
                            end)
                        end
                    end
                end,
            }, { { H = L.us } })
            assert.are.equal(c[1], a.W.killAt)
            local polls = 0
            local b = loop.run(L, 2, {
                duration = 1,
                on = function(run, _, t)
                    if t < 3.9 then
                        local want = 50 - c[3]
                        for _, beat in ipairs(c[4]) do
                            want = want - (beat <= t and 1 or 0)
                        end
                        polls = polls + 1
                        assert.are.equal(want, run.us.power, ("%s %s t %.2f"):format(tostring(c[1]), tostring(c[2]), t))
                    end
                end,
            }, { { H = L.us } })
            assert.are.equal(50 - c[3], b.us.power0)
            assert.is_true(polls > 0)
        end
    end)

    -- L1020: the kill's second is still in combat (the belief's decay starts at the combat end), so it takes no quantum
    it("decays a pool after a kill by the combat end's quantum and the gap's, not the second between", function()
        local decay = { pt = 1, rate = 1, interval = 1 }
        local L = loop.new(stub(1, { level = 60, max = 100, mobHealth = 1e9, decay = decay }))
        local function on(run, _, t)
            if t >= 3.5 and t < 3.7 then -- to 50, then the kill at this tick
                local us = run.us
                run.W.emit({ kind = "gain", src = us, rage = 50 - us.power })
                run.W.emit({ kind = "spell", act = "WOUND", src = us, dst = us.target, amount = 2e9 })
            end
        end
        assert.are.equal(50, loop.run(L, 1, { on = on }, { { H = L.us } }).us.power)
        assert.are.equal(49 - loop.GAP, loop.run(L, 2, { duration = 1 }, { { H = L.us } }).us.power0)
    end)

    -- (SHA-120 r3) an item's cooldown runs on through the gap as the pool regenerates: a consumable used late in one
    -- fight is still cooling at the next pull, in the world and in the client's answer; one that ends in the gap is gone
    it(
        "carries an item's cooldown through the gap: the next world's cooldown and its itemCooldown event (the observer's client answer)",
        function()
            local L = loop.new(stub(3, { level = 60, max = 100, mobHealth = 1e9, power = 100 }))
            local usedAt
            local o = {
                duration = 4,
                on = function(run, _, t)
                    if t >= 3.5 and t < 3.7 then
                        local us, W = run.us, run.W
                        usedAt = W.t
                        us.cdUntil.tonic, us.cdUntil.charm = W.t + 100, W.t + 20
                        W.emit({ kind = "itemCooldown", src = us, item = 900001, key = "tonic", cd = 100 })
                        W.emit({ kind = "itemCooldown", src = us, item = 900002, key = "charm", cd = 20 })
                    end
                end,
            }
            local a = loop.run(L, 1, o, { { H = L.us } })
            local b = loop.run(L, 2, { duration = 1 }, { { H = L.us } })
            local left = usedAt + 100 - a.W.t - loop.GAP
            local ev
            for _, e in ipairs(b.W.truth) do
                if e.kind == "itemCooldown" then
                    assert.is_nil(ev, "one carried item") -- the charm's 20 s ended in the gap
                    ev = e
                end
            end
            assert.is_truthy(ev, "no carried itemCooldown")
            assert.are.same({ 900001, "tonic", b.us }, { ev.item, ev.key, ev.src })
            assert.is_true(math.abs(ev.cd - left) < 1e-6, ("carried %.3f, want %.3f"):format(ev.cd, left))
            assert.is_true(math.abs(b.us.cdUntil.tonic - (ev.t + left)) < 1e-6)
            assert.is_nil(b.us.cdUntil.charm)
        end
    )
end)

describe("the headless loop's paired refusals (loop.unmatched)", function()
    it("counts a refusal against us only when the oracle shadow did not show that icon ready at that tick", function()
        local shown = { name = { "spender" }, time = { 0.02 } }
        local other = { name = { "other" }, time = { 0 } }
        local waiting = { name = { "spender" }, time = { 0.4 } }
        assert.is_false(loop.unmatched("spender", shown, loop.REACT)) -- both would press: no belief error
        assert.is_true(loop.unmatched("spender", other, loop.REACT))
        assert.is_true(loop.unmatched("spender", waiting, loop.REACT))
        assert.is_true(loop.unmatched("spender", nil, loop.REACT)) -- no shadow: ours
        local m = loop.blank()
        m.attempts, m.attemptsB = 10, 10
        m.refused.cost, m.refusedB.cost = 2, 1 -- two refusals at a tick the shadow pressed too: unmatched 0
        local r = loop.summary(m)
        assert.are.same({ 20, 0, 10 }, { r.per100.cost, r.per100U.cost, r.per100B.cost })
        m.unmatched.cost = 1 -- one where the shadow did not show the icon ready
        assert.are.equal(10, loop.summary(m).per100U.cost)
        assert.is_truthy(loop.line(m):find("cost 20.0 (oracle 10.0, unmatched 10.0)", 1, true))
    end)

    it("bars the unmatched cost refusals at a plain 3 per 100 (pack_gate), whatever the oracle's own rate", function()
        local gate = require("Forever.helpers.pack_gate")
        local ab = require("Game.harness.ab")
        local arm = ab.arm
        ab.arm = function() -- the bar itself, in every arm (make gate-ab's provider arms record bars, providers §4.1)
            return "default"
        end
        finally(function()
            ab.arm = arm
        end)
        local h = { errors = 0, raises = 0, selfCheck = 0, misses = {}, secrets = {} }
        local function r(u, b)
            return {
                agreement = 1,
                reactMedian = 0,
                reactP90 = 0,
                cpuMean = 0,
                cpuRatio = 0,
                per100 = { cost = 40 },
                per100U = { cost = u },
                per100B = { cost = b },
            }
        end
        assert.has_no.errors(function()
            gate.gate(h, r(3, 0), "line")
        end)
        assert.has.errors(function()
            gate.gate(h, r(3.1, 30), "line") -- the oracle refusing more does not widen it
        end)
    end)

    it("bars every other unmatched refusal at 0 (pack_gate), except cost and our own cast bar's casting", function()
        local gate = require("Forever.helpers.pack_gate")
        local ab = require("Game.harness.ab")
        local arm = ab.arm
        ab.arm = function()
            return "default"
        end
        finally(function()
            ab.arm = arm
        end)
        local h = { errors = 0, raises = 0, selfCheck = 0, misses = {}, secrets = {} }
        local function r(u)
            return { agreement = 1, reactMedian = 0, reactP90 = 0, cpuRatio = 0, per100 = {}, per100U = u }
        end
        assert.has_no.errors(function()
            gate.gate(h, r({ cost = 1, casting = 1.4, range = 0 }), "line")
        end)
        assert.has.errors(function()
            gate.gate(h, r({ cost = 1, range = 0.5 }), "line")
        end)
    end)
end)

describe("the headless loop's replay injection (o.replay)", function()
    local scenarios = require("Game.harness.scenarios")
    it("presses nothing, cycles at each decision and scores only the on-GCD ones", function()
        local stub = {
            character = function()
                return { level = 60, power = { type = 1, token = "RAGE", max = 100 } }
            end,
            resolve = function()
                error("no press in a replay")
            end,
            usable = function()
                return {}
            end,
            uptime = function()
                return {}
            end,
            gain = function()
                return 0
            end,
            WORLD = { level = 60, max = 100, mobHealth = 1e9 },
        }
        local L = loop.new(stub)
        local R = {
            pull = 3,
            duration = 6,
            decisions = {
                { t = 3.3, key = "a", gcd = true },
                { t = 3.5, key = "b", gcd = false },
                { t = 4.1, key = "c", gcd = true },
            },
        }
        function R.world(wo, seed)
            return scenarios.world(wo, seed)
        end
        function R.next(t)
            for _, d in ipairs(R.decisions) do
                if d.t > t then
                    return d.key
                end
            end
            return false
        end
        local m = loop.replay(L, R)
        assert.are.same({ 2, 0 }, { m.dec.both, m.dec.agree }) -- no pack: our on-GCD icon is false at both
        assert.are.equal(0, m.attempts)
        local r = loop.summary(m)
        assert.are.equal(0, r.decisions)
        assert.is_truthy(loop.line(m):find("; decisions on-GCD 0.000 (2)", 1, true))
        assert.is_truthy(
            loop.line(m):find("; decision flips 0 (0.0 per 100), retracted confirmed by wowsims 0", 1, true)
        )
        local t = loop.tally(L, 1, { duration = 6, hold = true, steady = false }) -- the hold experiment alone
        assert.is_nil(loop.summary(t).decisions) -- the normal tally: unchanged
        -- every line carries the ledger's fields, and says when the hold experiment was on
        assert.is_truthy(loop.line(t):find("; dips 0.00 flashes 0.00; top []", 1, true))
        assert.is_truthy(loop.line(t):find("; hold on$"))
        t = loop.tally(L, 1, { duration = 6, steady = true }) -- the shipped steady icons on our instance
        assert.is_truthy(loop.line(t):find("; steady icons on$"))
        t = loop.tally(L, 1, { duration = 6, steady = 3 })
        assert.is_truthy(loop.line(t):find("; steady icons on %(hold 3%)$"))
    end)

    it("answers fight_remains from the log's length in a replay only (R42), the game's unknown elsewhere", function()
        local stub = {
            character = function()
                return { level = 60, power = { type = 1, token = "RAGE", max = 100 } }
            end,
            resolve = function()
                error("no press in a replay")
            end,
            usable = function()
                return {}
            end,
            uptime = function()
                return {}
            end,
            gain = function()
                return 0
            end,
            WORLD = { level = 60, max = 100, mobHealth = 1e9 },
        }
        local L = loop.new(stub)
        local hk = L.us.Hekili
        local seen = {}
        local R = {
            pull = 3,
            duration = 6,
            decisions = { { t = 3.3, key = "a", gcd = true }, { t = 7.1, key = "b", gcd = true } },
        }
        function R.world(wo, seed)
            return scenarios.world(wo, seed)
        end
        function R.next(t) -- world time `t`: the log's t - 3; wowsims's remaining time 6 - (t - 3)
            seen[#seen + 1] = { t, hk:GetGreatestTTD(), hk.State.fight_remains_known } -- X2: a replay's time is known
            return false
        end
        local before = hk:GetGreatestTTD()
        loop.replay(L, R)
        assert.is_true(#seen > 0)
        for _, s in ipairs(seen) do
            assert.is_near(9 - s[1], s[2], 1e-6)
            assert.is_true(s[3])
        end
        assert.are.equal(before, hk:GetGreatestTTD()) -- restored: the game's unknown
        assert.are.equal(3600, before)
        rawset(hk.State, "longest_ttd", nil) -- the reset's cached read, taken again
        assert.is_false(hk.State.fight_remains_known)
    end)
end)

describe("the headless loop's bags, pet and stats (central fix 27)", function()
    it("gives both instances the world's bag counts, pet power and stats through the facade", function()
        local ITEM = 6000
        local stub = {
            character = function()
                return { level = 60, power = { type = 1, token = "RAGE", max = 100 } }
            end,
            resolve = function()
                return {}
            end,
            usable = function()
                return {}
            end,
            uptime = function()
                return {}
            end,
            gain = function()
                return 0
            end,
            WORLD = {
                level = 60,
                max = 100,
                mobHealth = 1e9,
                bags = { [ITEM] = 4 },
                pet = { pt = 0, max = 500, power = 200, regen = 5, tick = 2 },
                stats = { 10, 20, 30, 40, 55 },
            },
        }
        local L = loop.new(stub)
        local seen = {}
        loop.tally(L, 1, {
            duration = 12,
            on = function(run, steps)
                for i, st in ipairs(steps) do
                    local F, S = st.H.ns.Facade, st.H.Hekili.State
                    seen[i] = {
                        F.C_Item.GetItemCount(ITEM),
                        F.UnitExists("pet"),
                        S.pet.mana,
                        (st.H.ns.VirtualState.Stat("UnitStat", 5)),
                    }
                end
                seen.truth = run.us.pet.power
            end,
        })
        -- the pet regenerated from 200 by 10 every 2 s up to the fight's end (the true value is the client's answer)
        assert.is_true(seen.truth > 200)
        assert.are.same({ 4, true, seen.truth, 55 }, seen[1])
        assert.are.same(seen[1], seen[2])
    end)
end)

describe("the headless loop's ledger events (loop.events)", function()
    it("flags a retarget and our target's death, and a miss of our press but not of a white swing (L1762)", function()
        local us, mob, other = {}, {}, {}
        us.target = mob
        local function flags(ev)
            local e = {}
            loop.events({ truth = { ev } }, us, 1, e)
            return { e.target or false, e.miss or false, e.avoid or false }
        end
        assert.are.same({ true, false, false }, flags({ kind = "target", relist = true }))
        assert.are.same({ true, false, false }, flags({ kind = "kill", dst = mob, ourTarget = mob }))
        assert.are.same({ false, false, false }, flags({ kind = "kill", dst = other, ourTarget = mob }))
        assert.are.same({ false, true, true }, flags({ kind = "spell", src = us, dst = mob, act = "DODGE" }))
        assert.are.same({ false, true, true }, flags({ kind = "strike", src = us, dst = mob, act = "PARRY" }))
        assert.are.same({ false, false, true }, flags({ kind = "swing", src = us, dst = mob, act = "MISS" }))
        -- a ranged auto shot's miss (world.lua W.startRanged marks it `auto`): an avoid row, no press of ours (round 2)
        assert.are.same(
            { false, false, true },
            flags({ kind = "spell", src = us, dst = mob, act = "MISS", auto = true })
        )
        -- the gated flicker's press and avoid facts (`press`, `outcome`): a ranged auto shot's cast and miss are neither
        local function own(ev)
            local e = {}
            loop.events({ truth = { ev } }, us, 1, e)
            return { e.cast or false, e.press or false, e.avoid or false, e.outcome or false }
        end
        assert.are.same({ true, false, false, false }, own({ kind = "cast", src = us, dst = mob, auto = true }))
        assert.are.same(
            { false, false, true, false },
            own({ kind = "spell", src = us, dst = mob, act = "MISS", auto = true })
        )
        assert.are.same({ true, true, false, false }, own({ kind = "cast", src = us, dst = mob }))
        assert.are.same({ false, false, true, true }, own({ kind = "swing", src = us, dst = mob, act = "DODGE" }))
        assert.are.same({ false, false, false }, flags({ kind = "spell", src = us, dst = mob, act = "WOUND" }))
        assert.are.same({ false, false, false }, flags({ kind = "spell", src = other, dst = us, act = "DODGE" }))
    end)

    -- L2004 C (owner 2026-11-27): an ability spends a resource only while its cost in it, judged at that poll, is above
    -- 0: a spell that declares mana but is free in an energy form spends nothing there, and mana out of it
    it("records a slot's spend resource only while its cost at that poll is above 0 (loop.queue)", function()
        local rec = { actionName = "x", time = 0, resource_type = "mana" }
        local H = { Hekili = { Engine = { Output = { Primary = { count = 1, recs = { rec } } } } } }
        local function res(cost)
            local q = { name = {}, time = {}, cost = {}, res = {} }
            rec.cost = cost
            loop.queue(H, q, 3, "energy")
            return { q.res[1], q.res[2], q.res[4], q.cost[1] }
        end
        assert.are.same({ false, false, false, 0 }, res(0)) -- free in the form: no resource
        assert.are.same({ "mana", false, false, 0 }, res(55)) -- priced out of it: mana (not the displayed energy's cost)
    end)
end)

describe("the headless loop's flicker counter (loop.flips)", function()
    -- the owner's rule (2026-10-26): a blip the instance pressed (show-then-press within one tick) is not jitter
    local seq = { "a", "b", "a", "a" }
    it("does not count an A -> B -> A whose B the instance pressed at the tick it showed", function()
        assert.are.equal(0, loop.flips(seq, 4, { false, "b", false, false }))
    end)

    it("still counts an A -> B -> A whose B was not pressed", function()
        assert.are.equal(1, loop.flips(seq, 4, { false, false, false, false }))
        assert.are.equal(1, loop.flips(seq, 4)) -- no press data: every flip counts
    end)

    it("does not excuse the blip for a press of a different ability", function()
        assert.are.equal(1, loop.flips(seq, 4, { "a", "c", "a", false }))
    end)

    it("counts an icon -> empty -> icon blip: an empty slot is no press of it (L1791)", function()
        local blank = { "a", false, "a", "a" } -- an empty slot and "no press" are both false
        assert.are.equal(1, loop.flips(blank, 4, { false, false, false, false }))
        assert.are.equal(1, loop.flips(blank, 4, { false, "c", false, false }))
        assert.are.equal(1, loop.flips(blank, 4, { {}, {}, {}, {} })) -- a replay's sets of casts
        assert.are.equal(0, loop.flips(blank, 4, nil, { [2] = "aura", [3] = "press" })) -- each poll a fact
    end)

    it("takes a replay's set of casts per tick: B cast before the next tick is excused, another cast is not", function()
        assert.are.equal(0, loop.flips(seq, 4, { {}, { c = true, b = true }, {}, {} }))
        assert.are.equal(1, loop.flips(seq, 4, { {}, { c = true }, {}, {} }))
        assert.are.equal(1, loop.flips(seq, 4, { {}, {}, { b = true }, {} })) -- cast after we flipped back
    end)

    it("excuses a flip whose change and return each follow a fact, neither stale (L1762, L1791)", function()
        local by = {}
        assert.are.equal(0, loop.flips(seq, 4, nil, { [2] = "aura", [3] = "press" }, by))
        assert.are.same({ aura = 1 }, by)
        assert.are.equal(1, loop.flips(seq, 4, nil, { [2] = "aura", [3] = false })) -- the change's fact alone
        assert.are.equal(1, loop.flips(seq, 4, nil, { [2] = false, [3] = "press" })) -- the return's fact alone
        assert.are.equal(1, loop.flips(seq, 4, nil, { [2] = "stale" }))
        assert.are.equal(1, loop.flips(seq, 4, nil, { [2] = "aura", [3] = "stale" })) -- taken back by a stale answer
        assert.are.equal(0, loop.flips(seq, 4, { false, "b", false, false }, { [2] = "stale" })) -- the press rule stands
    end)

    it("records in a replay each in-combat tick's casts before the next tick", function()
        local scenarios = require("Game.harness.scenarios")
        local stub = {
            character = function()
                return { level = 60, power = { type = 1, token = "RAGE", max = 100 } }
            end,
            resolve = function()
                error("no press in a replay")
            end,
            usable = function()
                return {}
            end,
            uptime = function()
                return {}
            end,
            gain = function()
                return 0
            end,
            WORLD = { level = 60, max = 100, mobHealth = 1e9 },
        }
        local L = loop.new(stub)
        local R = {
            pull = 3,
            duration = 2,
            decisions = { -- in-combat ticks at 3.0 (n = 1), 3.2, 3.4, ...
                { t = 2.5, key = "pre", gcd = true }, -- before the pull: no tick
                { t = 3.3, key = "a", gcd = true },
                { t = 3.35, key = "b", gcd = false },
                { t = 3.38, key = "hs", gcd = false, landing = true }, -- an on-next-swing paid cast: no press
                { t = 4.1, key = "c", gcd = true },
            },
        }
        local truth
        function R.world(wo, seed, TH)
            truth = TH -- the instance a computed cooldown is read from (replay-fncd M2: the driven oracle, else ours)
            return scenarios.world(wo, seed)
        end
        function R.next()
            return false
        end
        loop.run(L, 1, { replay = R, trace = false }, { { H = L.us }, { H = L.oracle, plain = true } })
        assert.are.equal(L.oracle, truth)
        local run = loop.run(L, 1, { replay = R, trace = false }, { { H = L.us } })
        assert.are.equal(L.us, truth)
        assert.are.same({ a = true, b = true }, run.pressed[2])
        assert.are.same({ c = true }, run.pressed[6])
        for n = 1, run.combat do
            if n ~= 2 and n ~= 6 then
                assert.are.same({}, run.pressed[n])
            end
        end
    end)
end)

describe("the headless loop's verdict truth check (loop.verdictTruth)", function()
    it("counts a close of an aura the world still has as wrong, a close of an absent one not", function()
        local VI = { AURA_UNIT = 100, presenceVerdict = { [3] = 0, [103] = 0 }, def = { auraIds = { [3] = { 11 } } } }
        local mob = { auras = { [11] = { stacks = 1, expires = 10 } } }
        local us = { auras = {}, target = mob }
        local run, vt = { verdictsWrong = { 0, 0 } }, { VI = VI, seen = { [3] = 0, [103] = 0 } }
        VI.presenceVerdict[103] = 1 -- a target close at 5: the mob still carries 11 (up to 10)
        loop.verdictTruth(vt, run, us, 5)
        assert.are.same({ 0, 1 }, run.verdictsWrong)
        VI.presenceVerdict[103] = 2 -- at 12: expired in the world, a correct close
        loop.verdictTruth(vt, run, us, 12)
        VI.presenceVerdict[3] = 1 -- the player's: 11 is not on us
        loop.verdictTruth(vt, run, us, 12)
        assert.are.same({ 0, 1 }, run.verdictsWrong)
        loop.verdictTruth(vt, run, us, 13) -- no count rose: nothing
        assert.are.same({ 0, 1 }, run.verdictsWrong)
        VI.presenceVerdict[103] = 0 -- the belief's per-fight reset resets the tally
        loop.verdictTruth(vt, run, us, 14)
        assert.are.same({ 0, 0 }, run.verdictsWrong)
        assert.is_true(loop.auraUp(mob, { 12, 11 }, 9.9) and not loop.auraUp(nil, { 11 }, 1))
        assert.is_true(loop.VERDICT_ARM["viewer-swap"] and not loop.VERDICT_ARM["viewer-buffs"])
    end)
end)

-- L1793: a replay's lines of one wowsims timestamp sit replay.EPS (1 us) apart; in game they are one client frame
describe("the headless loop's client frames, one per wowsims timestamp (L1793)", function()
    local headless = require("Game.harness.headless")
    local scenarios = require("Game.harness.scenarios")
    local real = headless.frame
    after_each(function()
        headless.frame = real
    end)
    local function near(times, x)
        for _, f in ipairs(times) do
            if math.abs(f - x) < 1e-9 then
                return true
            end
        end
        return false
    end

    it("feeds lines 1 us apart as one frame, after the later; a real frame apart as two (loop.feed)", function()
        local times = {}
        headless.frame = function(_, t)
            times[#times + 1] = t
        end
        local s = { n = 3, t = { 1.000001, 1.000002, 1.5 }, ev = { "A", "B", "C" }, a1 = {}, a2 = {}, a3 = {} }
        s.a4, s.a5 = {}, {}
        local obs = {
            s = s,
            step = function()
                return 1, 3
            end,
        }
        loop.feed({ ctl = {}, Fire = function() end }, obs, 2, 0)
        assert.are.same({ 1.000002, 1.5 }, times)
    end)

    it(
        "walks lines 1 us apart into one frame, one 16 ms on into its own, one 1 us before a decision into its cycle",
        function()
            local stub = {
                character = function()
                    return { level = 60, power = { type = 1, token = "RAGE", max = 100 } }
                end,
                resolve = function()
                    error("no press in a replay")
                end,
                usable = function()
                    return {}
                end,
                uptime = function()
                    return {}
                end,
                gain = function()
                    return 0
                end,
                WORLD = { level = 60, max = 100, mobHealth = 1e9 },
            }
            local L = loop.new(stub)
            local R = {
                pull = 3,
                duration = 6,
                decisions = { { t = 3.3, key = "a", gcd = true }, { t = 5.1, key = "b", gcd = true } },
            }
            local lines = { 4.050001, 4.050002, 4.55, 4.566, 5.1 - 1e-6 } -- world time: a bag count's row each
            function R.world(wo, seed)
                local W = scenarios.world(wo, seed)
                for n, at in ipairs(lines) do
                    W.at(at, function()
                        W.emit({ kind = "item", src = W.ents[1], item = 6948, count = n })
                    end)
                end
                return W
            end
            function R.next()
                return false
            end
            local times, base = {}, nil
            headless.frame = function(H, t)
                if H == L.us then
                    times[#times + 1] = t
                end
                return real(H, t)
            end
            loop.replay(L, R, {
                on = function(_, steps)
                    base = base or steps[1].base
                end,
            })
            assert.is_number(base)
            local seen = {}
            for i, at in ipairs(lines) do
                seen[i] = near(times, base + at)
            end
            assert.are.same({ false, true, true, true, false }, seen)
            assert.is_true(near(times, base + 5.1)) -- the decision's cycle
        end
    )
end)

-- (lane aura-stacks r2) the aura-bands arm's placement answer, as the real library's (Cdm.lua statusOf): an entry of
-- Tracked Buffs or Tracked Bars naming the spell places it; another entry naming it: cdm-not-tracked; none: not-in-cdm
-- (so Bands.lua moves to the aura's next ID, as it does for an aura whose CDM entry links only a copy ID)
describe("the headless loop's aura placement (loop.auraPlacement)", function()
    it("places a Tracked Buffs or Bars entry, tells not tracked from not in the CDM", function()
        local viewer = {
            sets = { [0] = { 501 }, [1] = {}, [2] = { 502 }, [3] = { 503 } },
            infos = {
                [501] = { spellID = 9, linkedSpellIDs = { 77 } }, -- a cooldown entry linking 77 only
                [502] = { spellID = 40, overrideSpellID = 41 },
                [503] = { spellID = 50, linkedSpellIDs = { 51, 52 } },
                [504] = { spellID = 60 }, -- in no set: not displayed
            },
        }
        assert.are.same({ true, true, true, true, "cdm-not-tracked", "cdm-not-tracked", "not-in-cdm" }, {
            loop.auraPlacement(viewer, 40),
            loop.auraPlacement(viewer, 41),
            loop.auraPlacement(viewer, 52),
            loop.auraPlacement(viewer, 50),
            loop.auraPlacement(viewer, 77),
            loop.auraPlacement(viewer, 60),
            loop.auraPlacement(viewer, 61),
        })
    end)
end)

-- L2066: each harness random stream draws from its own seed offset (W.jrng shared W.prng's 49979687)
describe("the harness's random streams", function()
    it("each seed one stream: no two rng.new(seed + N) share an offset", function()
        local seen, dup = {}, {}
        for _, f in ipairs({ "world", "loop", "scenarios" }) do
            local h = assert(io.open("tests/Game/harness/" .. f .. ".lua", "rb"))
            local src = h:read("*a")
            h:close()
            for n in src:gmatch("rng%.new%(seed%s*%+%s*(%d+)%)") do
                if seen[n] then
                    dup[#dup + 1] = n .. " (" .. seen[n] .. ", " .. f .. ")"
                end
                seen[n] = f
            end
        end
        assert.is_not_nil(seen["49979687"], "the scan reads the world's prng")
        assert.are.same({}, dup)
    end)
end)
