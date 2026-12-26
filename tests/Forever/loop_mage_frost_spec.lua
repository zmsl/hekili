-- tests/Forever/loop_mage_frost_spec.lua: the Frost 20-fight gate (#mage), one pack a file so each runs in its own
-- process; loop_mage_spec.lua keeps the boot checks and the 3-fight #slow gates.
local pack_gate = require("Forever.helpers.pack_gate")
local w = require("Forever.helpers.mage_world")
local loop = require("Game.harness.loop")

local WINTERS_CHILL = 12579
-- The belief lands a bolt by its range bracket's middle, the world by the true yards: a poll this near a change of the
-- world's stacks says nothing (half a 5 yd bracket at 28 yd/s, and a client row's lag)
local EDGE = 0.1

-- The polls of `n` fights of `world` where our belief's Winter's Chill stands over or under the world's own stacks
-- (LANDING-135: the world's Frostbolt flies, and a Cone of Cold may spend while one does). Agreement alone would not
-- see it: the oracle runs the same class file.
local function chill(world, n)
    local polls, changes = {}, {}
    loop.tally(loop.new(world), n, {
        on = function(run, steps, t)
            local rec, stacks = steps[1].H.ns.VirtualState.Aura("target", WINTERS_CHILL, steps[1].base + t)
            local a = run.us.target and run.us.target.auras[WINTERS_CHILL]
            polls[#polls + 1] = { run.W, t, rec and stacks or 0, a and a.stacks or 0 }
        end,
    })
    local over, under, seen = {}, {}, 0
    for _, p in ipairs(polls) do
        local at = changes[p[1]]
        if not at then
            at = {}
            changes[p[1]] = at
            for _, ev in ipairs(p[1].truth) do
                if ev.kind == "aura" and ev.aura == WINTERS_CHILL then
                    at[#at + 1] = ev.t
                end
            end
        end
        local near = false
        for _, t in ipairs(at) do
            near = near or math.abs(t - p[2]) < EDGE
        end
        if not near then
            seen = seen + 1
            local list = p[3] > p[4] and over or p[3] < p[4] and under
            if list then
                list[#list + 1] = ("%.2f: %d for %d"):format(p[2], p[3], p[4])
            end
        end
    end
    return over, under, seen
end

describe("the headless Mage gates, 20 fights a pack #mage", function()
    it("Frost solo, level 60, one mob, 20 fights of up to 3 minutes", function()
        local r, line = pack_gate.solo("Frost", w.Frost, 20)
        print("Frost focus ticks: " .. r.focus)
        assert.is_true(r.focus > 0, "no flagged line ran: " .. line)
    end)

    for _, name in ipairs({ "Frost", "FrostMed" }) do
        it(name .. ": the belief's Winter's Chill stands with the world's while bolts fly, 4 fights", function()
            local over, under, seen = chill(w[name], 4)
            local line = ("%s Winter's Chill: %d polls, %d over (%s), %d under (%s)"):format(
                name,
                seen,
                #over,
                tostring(over[1]),
                #under,
                tostring(under[1])
            )
            print("\n" .. line)
            assert.is_true(seen > 3000, line)
            assert.are.same({ 0, 0 }, { #over, #under }, line)
        end)
    end
end)
