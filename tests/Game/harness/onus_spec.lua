-- tests/Game/harness/onus_spec.lua (harness design §4.3): hits on us from two attackers through the real
-- Attackers.lua (their speeds secret: clocks from the gaps), and every hit reaching the belief as a PlayerHit,
-- attributed or not (§4.4). Parry-haste spec decision 63: the 2x bars are the worst of seed sets 1-100 / 101-200 /
-- 201-300 (precision 0.950 / 0.943 / 0.951, coverage 0.817 / 0.782 / 0.823): a pulled hit can land before its parry
-- row. We die in every fight (~80 s); the counts end at our death (L2125 ends combat there, metrics.score).
local metrics = require("Game.harness.metrics")
local ab = require("Game.harness.ab") -- the bars: asserted in the default arm, recorded in a provider arm (§4.1)

local function mobs(a, b)
    return { { damage = a, period = 2.0 }, { damage = b, period = 2.6 } }
end

describe("hits on us (harness gates) #slow", function()
    it(
        "two attackers of 2x different strength, the second joining at 15 s: precision >= 0.94, coverage >= 0.77",
        function()
            local m = metrics.fights({ attackers = 2, joinAt = { [2] = 15 }, mobs = mobs({ 10, 14 }, { 20, 28 }) }, 100)
            local line = metrics.onusLine(m)
            ab.check(m.onusRight >= 0.94 * m.onusCredited and m.onusCredited >= 0.77 * m.onusAll, "onus", line)
            assert.are.equal(m.hitsFed, m.hitsStaged)
        end
    )

    it("two attackers of the same strength on us from the pull: precision >= 0.90, coverage reported", function()
        local m = metrics.fights({ attackers = 2, mobs = mobs({ 10, 14 }, { 10, 14 }) }, 100)
        print("\nsame strength, from the pull: " .. metrics.onusLine(m))
        ab.check(m.onusCredited == 0, "onus", metrics.onusLine(m)) -- no clock starts while two are on us
        assert.are.equal(m.hitsFed, m.hitsStaged)
    end)

    it(
        "two of the same strength, the second joining at 15 s: reported (the first one's clock takes some of its hits)",
        function()
            local m = metrics.fights({ attackers = 2, joinAt = { [2] = 15 }, mobs = mobs({ 10, 14 }, { 10, 14 }) }, 30)
            print("\nsame strength, the second joining: " .. metrics.onusLine(m))
            assert.are.equal(m.hitsFed, m.hitsStaged)
        end
    )
end)
