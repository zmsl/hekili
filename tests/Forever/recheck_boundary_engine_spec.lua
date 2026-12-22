-- tests/Forever/recheck_boundary_engine_spec.lua (L2374, RECHECK-BOUNDARY): a line held only by a `<=` on a falling value
-- is forecast at the crossing, whatever the clock's rounding. The recheck time (Engine/Sim/Scripts.lua
-- ConvertTimeComparison) is exact, but the walk puts it on the clock and the comparison reads the value back off it, each
-- rounded to the clock's grain: at the bare crossing the value reads a hair over the threshold for some GCD ends, and the
-- line fell to an unrelated later time. Here the GCD's end moves one grain (ulp) at a time, on a harness-sized clock and
-- on a client's after a week and after a hundred days up.
local headless = require("Game.harness.headless")
local mw = require("Forever.helpers.mage_world")

describe("a decreasing <= recheck lands on the met side of its crossing", function()
    for _, clock in ipairs({ 1035, 604800, 8640000 }) do
        it("one ulp either side of it, the clock at " .. clock, function()
            local C = mw.Fire
            local H = headless.new({ character = C.character(), pack = C.PACK, now = clock })
            assert.are.same({}, H.loadErrors)
            H.ctl.inRange.target, H.ctl.level.target = true, 60
            H.Fire("PLAYER_TARGET_CHANGED")
            local t = H.ctl.now + 0.2
            assert(headless.cycle(H, t))
            H.Hekili.DB.profile.packs[C.PACK].lists = {
                default = {
                    { enabled = true, action = "combustion", use_off_gcd = 1, criteria = "gcd.remains<=0.4" },
                    { enabled = true, action = "fireball" },
                },
            }
            H.Hekili:LoadScripts()
            assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
            local start = 0
            H.ns.VirtualState.GcdInfo = function()
                return start, 1.5
            end
            local ulp = 2 ^ (math.floor(math.log(clock) / math.log(2)) - 52)
            for poll = 1, 5 do
                t = t + 0.2
                for k = -1, 1 do
                    for _, wait in ipairs({ 0.7, 0.2 }) do
                        start = t + 0.4 + wait - 1.5 + k * ulp
                        assert(headless.cycle(H, t))
                        local slot = H.Hekili.Engine.Output.Primary.recs[1]
                        local at = ("poll %d, %d ulp"):format(poll, k)
                        assert.are.equal("combustion", slot.actionName, at)
                        assert.is_true(math.abs(slot.wait - wait) < 0.011, at .. ": " .. slot.wait)
                        -- one due in 0.2 s ends the walk at every poll: the recheck's pad stays under EARLY_EXIT's
                        assert.is_true(wait > 0.2 or slot.wait <= H.ns.EARLY_EXIT, at .. ": " .. slot.wait - 0.2)
                    end
                end
            end
            assert.are.same({}, H.errors)
        end)
    end
end)
