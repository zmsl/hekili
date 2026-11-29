-- tests/Game/harness/rage_taken_spec.lua: the one damage-taken rage rule the loop worlds share (rage_taken.lua), written
-- from wowsims/forever's sim/core/rage.go at the pin of the specs that opt in (tools/wowsims/export.lua SPEC_PIN).
local rage = require("Game.harness.rage_taken")

describe("the shared damage-taken rage rule (rage.go)", function()
    local function c(l)
        return 0.0091107836 * l * l + 3.225598133 * l + 4.2652911
    end

    it("pays 2.5 x (1 - A) x the hit before armor / c, A interpolated by the attacker's level", function()
        assert.is_near(2.5 * (1 - 0.385) * 1000 / c(60), rage.amount(1000, 60), 1e-9) -- 0.38 at 59, 0.40 at 63
        assert.is_near(2.5 * (1 - 0.40) * 1000 / c(63), rage.amount(1000, 63), 1e-9)
        assert.is_near(2.5 * (1 - 0.40) * 1000 / c(70), rage.amount(1000, 70), 1e-9) -- above the table: its last row
        assert.is_near(2.5 * (1 - 0.218) * 100 / c(30), rage.amount(100, 30), 1e-9) -- below it: its first row
    end)

    it("reads the pin the opting specs sit at", function()
        local M = loadfile("tools/wowsims/export.lua")()
        for _, spec in ipairs({ "druid_feral", "druid_guardian", "warrior_arms", "warrior_fury", "warrior_protection" }) do
            assert.are.equal(rage.PIN, M.pin(spec), spec)
        end
    end)
end)
