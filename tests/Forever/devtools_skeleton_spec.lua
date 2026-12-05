-- tests/Forever/devtools_skeleton_spec.lua (L2006 M2): the dev tools' class skeleton declares what CONTENT_API 18 made
-- explicit on a resource (Content.lua: the core no longer guesses onTarget, points or rest from the key name). Its
-- resources are the core's resource keys (Constants.lua ns.GetResourceInfo: lower case), written as Enum.PowerType names.
local headless = require("Game.harness.headless")

describe("dev tools skeleton", function()
    local H = headless.new()
    local g = H.ns.SkeletonGen

    it("walks the core's resource keys", function()
        assert.are.equal(H.ns.GetResourceInfo(), g.ResourceInfo)
    end)

    it("writes combo points' target binding and the rest at the maximum of energy and mana", function()
        assert.are.equal(
            "spec:RegisterResource( Enum.PowerType.ComboPoints, nil, nil, { onTarget = true, points = true } )",
            g.ResourceLine("combo_points")
        )
        assert.are.equal(
            'spec:RegisterResource( Enum.PowerType.Energy, nil, nil, { rest = "max" } )',
            g.ResourceLine("energy")
        )
        assert.are.equal(
            'spec:RegisterResource( Enum.PowerType.Mana, nil, nil, { rest = "max" } )',
            g.ResourceLine("mana")
        )
        assert.are.equal("spec:RegisterResource( Enum.PowerType.Rage )", g.ResourceLine("rage"))
    end)
end)
