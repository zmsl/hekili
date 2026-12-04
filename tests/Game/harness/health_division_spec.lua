-- tests/Game/harness/health_division_spec.lua (L2174): a health percentage never divides by a maximum of 0. The client
-- raises on x/0 where stock Lua returns inf or nan, so the health read below raises on a division by 0 here too.
local headless = require("Game.harness.headless")

describe("health percentages with a maximum of 0", function()
    local H, S, ctl

    -- a health reading that raises, as the client does, when it is divided by 0
    local health = setmetatable({}, {
        __div = function(_, d)
            if d == 0 then
                error("Division by zero")
            end
            return 0.5
        end,
    })

    setup(function()
        H = headless.new({ raw = { "UnitHealth", "UnitHealthMax", "UnitExists", "UnitIsDeadOrGhost" } })
        S, ctl = H.Hekili.State, H.ctl
        ctl.healthPlain = true
    end)

    it("pet.health_pct reads 100 while the pet's maximum reads 0", function()
        ctl.exists.pet = true
        ctl.unitHealth.pet, ctl.unitHealthMax.pet = 50, 0
        assert.are.equal(100, S.pet.health_pct)
    end)

    it("FindLowHpPlayerWithoutBuffByID skips a member and the player whose maximum reads 0", function()
        ctl.inGroup, ctl.groupMembers = true, 1
        ctl.exists.party1 = true
        ctl.unitHealth.party1, ctl.unitHealthMax.party1 = health, 0
        ctl.unitHealth.player, ctl.unitHealthMax.player = health, 0
        assert.are.equal(0, H.ns.FindLowHpPlayerWithoutBuffByID(1))
    end)
end)
