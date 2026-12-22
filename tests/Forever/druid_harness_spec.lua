-- tests/Forever/druid_harness_spec.lua (GCD kinds design §4, D9): the Druid in the combat harness, through the real
-- VirtualState and Rows.lua, its content from tests/Forever/helpers/druid_world.lua: solo bear (the rage model), solo
-- cat (energy secret, combo points plain), the shift fight (the stale caches, GCD kinds across shifts, resources on
-- entry), the Furor variants and Enrage's decay pause. The gates in make check (#slow) run a tenth of the design's
-- fights; the design's counts run behind make test-druid (#druid, druid_harness_gates_a_spec.lua and _b_spec.lua).
-- The gates: helpers/druid_harness_gates.lua. Each gate prints its tally line, which is also its failure message.
local dw = require("Forever.helpers.druid_world")
local metrics = require("Game.harness.metrics")
local scenarios = require("Game.harness.scenarios")
local GATES = require("Forever.helpers.druid_harness_gates").GATES

describe("the Druid world's true rage from a hit on us (wowsims rage.go)", function()
    it("pays in Bear Form only, by the attacker's level, as the Guardian log's 6.03 hit", function()
        local bear, cat = { form = dw.BEAR }, { form = dw.CAT }
        assert.are.equal(0, dw.takenRage(cat, 1000, 60))
        -- L60: A between the 59 and 63 rows (0.385), c 230.60 (the pin ab0f00e4fc's table, Game.harness.rage_taken)
        local l60 = 2.5 * (1 - 0.385) * 1000 / 230.60
        assert.is_true(math.abs(dw.takenRage(bear, 1000, 60) - l60) < 1e-3)
        local l10 = 2.5 * (1 - 0.218) * 100 / (0.91107836 + 32.25598133 + 4.2652911) -- A 0.218 up to 38
        assert.is_true(math.abs(dw.takenRage(bear, 100, 10) - l10) < 1e-9)
        -- the log's 6.03 hit: 1216.573 after its 66.2 absorb, at 7395.6 armor against a level 63 attacker
        -- (armor / (armor + 400 + 85 x 63) mitigated): 18.046 rage
        local pre = (1216.573 + 66.2) / (1 - 7395.6 / (7395.6 + 400 + 85 * 63))
        assert.is_true(math.abs(dw.takenRage(bear, pre, 63) - 18.046) < 0.01)
        local R = dw.rules() -- opt-in: the fights' world pays it only when asked
        assert.is_nil(dw.knobs({}, R).takenRage)
        assert.are.equal(dw.takenRage, dw.knobs({ takenRage = true }, R).takenRage)
    end)
end)

describe("the shift fight's usability answers", function()
    it("answers the Cat spenders short in Cat after a Bear section (seed 1: the 61.05 Cat entry)", function()
        dw.fights("shift", 1, {}, function(f)
            local W, s, R = f.W, f.s, f.R
            local spenders = {}
            for _, key in ipairs({ "claw", "shred", "rake", "rip", "ferocious_bite", "shifting_power" }) do
                spenders[dw.press(key, R).spell] = true
            end
            local entry, leave -- the second Cat entry and the next shift
            for _, ev in ipairs(W.truth) do
                if ev.kind == "form" and ev.form == dw.CAT and ev.t > 31 and not entry then
                    entry = ev.t
                elseif ev.kind == "form" and entry and not leave then
                    leave = ev.t
                end
            end
            assert.is_true(math.abs(entry - 61.05) < 1e-6, tostring(entry))
            local short = 0
            for i = 1, s.n do
                if s.ev[i] == "@usable" and spenders[s.a1[i]] and s.a2[i] == 2 then
                    short = short + ((s.t[i] >= entry and s.t[i] < leave) and 1 or 0)
                end
            end
            assert.is_true(short > 0)
        end)
    end)
end)

-- L703 / L897: Furor 5/5, seed 9: a Cat swing at 90.895, Bear Form at 91.050 (rage set to 10), a Bear swing at 91.895
-- that misses, then the Cat swing's own row at 91.980. That row paid the Bear swing: lo was a swing over the truth.
describe("a Cat swing's row that comes after the first Bear swing (L703)", function()
    -- answers: the usability answers; crit: live's shape, every amount secret and the late row critical
    for _, x in ipairs({ { true, false }, { false, false }, { true, true }, { false, true } }) do
        local answers, crit = x[1], x[2]
        it(
            ("pays that swing nothing (answers %s, %s)"):format(tostring(answers), crit and "a secret crit" or "plain"),
            function()
                local v = {
                    onEnter = { bear = dw.entryRules("bear_form", 5), cat = dw.entryRules("cat_form", 5) },
                    talents = { [17056] = 5 },
                }
                local o = dw.SCENARIOS.shift(dw.rules(), v)
                o.usable = answers
                local stream, flagged = scenarios.stream, 0
                if crit then
                    scenarios.stream = function(k, seed)
                        k.observe.secretAmount = true
                        local s, W = stream(k, seed)
                        for i = 1, s.n do
                            if s.ev[i] == "UNIT_COMBAT" and s.a2[i] == "WOUND" and math.abs(s.t[i] - 91.98) < 0.01 then
                                s.a3[i], flagged = "CRITICAL", flagged + 1
                            end
                        end
                        return s, W
                    end
                end
                local ok, f = pcall(dw.fight, o, 9)
                scenarios.stream = stream
                assert(ok, f)
                local at, r, polls, worst = metrics.truthOf(f.W, dw.RAGE), f.c.trk[dw.RAGE], 0, 0
                for k = 1, r.n do
                    local t = r.t[k]
                    if t > 91.05 and t < 92.4 then
                        polls, worst = polls + 1, math.max(worst, r.lo[k] - at(t))
                    end
                end
                dw.done(f)
                assert.are.equal(crit, flagged > 0) -- on the target and its nameplate
                assert.is_true(polls > 0)
                assert.is_true(worst <= 0.05, ("lo %.2f over the truth"):format(worst))
            end
        )
    end
end)

describe("Druid harness scenarios, a tenth of the fights (GCD kinds design §4.6) #slow", function()
    for _, name in ipairs({ "bear", "cat", "regenAfter", "reload", "shift", "furor", "decay" }) do
        it(name, function()
            GATES[name](0.1)
        end)
    end
end)
