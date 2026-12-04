-- tests/Forever/devtools_skeleton_spec.lua (L2006 M2): the dev tools' class skeleton declares what CONTENT_API 18 made
-- explicit on a resource (Content.lua: the core no longer guesses onTarget, points or rest from the key name).
local headless = require("Game.harness.headless")

describe("dev tools skeleton", function()
    local g = headless.new().ns.SkeletonGen

    it("writes combo points' target binding and the rest at the maximum of energy and mana", function()
        assert.are.equal(
            "spec:RegisterResource( Enum.PowerType.ComboPoints, nil, nil, { onTarget = true, points = true } )",
            g.ResourceLine("ComboPoints")
        )
        assert.are.equal(
            'spec:RegisterResource( Enum.PowerType.Energy, nil, nil, { rest = "max" } )',
            g.ResourceLine("Energy")
        )
        assert.are.equal(
            'spec:RegisterResource( Enum.PowerType.Mana, nil, nil, { rest = "max" } )',
            g.ResourceLine("Mana")
        )
        assert.are.equal("spec:RegisterResource( Enum.PowerType.Rage )", g.ResourceLine("Rage"))
    end)
end)
