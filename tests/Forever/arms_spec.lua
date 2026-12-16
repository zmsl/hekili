-- tests/Forever/arms_spec.lua: the Arms kit on the headless engine: a booted Arms Warrior (helpers/warrior_world.lua's
-- character) on its default priority, Arms (wowsims.com).
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

local IMPROVED_SLAM = 12862

-- L2300 (lane ARMS-111): wowsims 3d2959e686's Heroic Strike row has no Improved Slam guard and queues at 80 rage (the
-- 09ff1b358c row skipped every Improved Slam build, so the default Arms talents never showed it).
describe("Arms (wowsims.com)'s Heroic Strike with Improved Slam", function()
    local H, S

    -- An Arms Warrior with Improved Slam 2/2 at `rage` (plain), in Battle Stance and in combat, in melee with a level 60
    -- target, polled once.
    local function boot(rage)
        local c = ww.character()
        local talents = {}
        for k, v in pairs(ww.TALENTS) do
            talents[k] = v
        end
        talents[IMPROVED_SLAM] = 2
        c.talents = talents
        c.power.value = rage
        H = headless.new({ character = c, pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        assert(headless.cycle(H, H.ctl.now + 0.2))
        S = H.Hekili.State
        S.reset("Primary", true)
        -- the line under test, not the leveling one (Heroic Strike at 30 rage before Mortal Strike)
        assert.is_true(S.talent.improved_slam.enabled)
        assert.is_true(S.action.mortal_strike.known)
        assert.is_false(S.execute_phase)
        assert.are.equal(rage, S.rage.lo)
    end

    it("is offered in the queue at 95 rage, outside execute", function()
        boot(95)
        local p, names = H.Hekili.Engine.Output.Primary, {}
        for i = 1, p.count do -- off the GCD: it rides beside the on-GCD queue
            names[#names + 1] = p.recs[i].actionName
        end
        assert.is_truthy(table.concat(names, " "):find("heroic_strike", 1, true), table.concat(names, " "))
        assert.are.same({}, H.errors)
    end)

    it("fires from its threshold, 80 by default", function()
        boot(80)
        assert.are.equal(80, S.settings.heroic_strike_rage)
        local id
        for list, entries in pairs(H.Hekili.DB.profile.packs[ww.PACK].lists) do
            for i, e in ipairs(entries) do
                if (e.criteria or ""):find("settings.heroic_strike_rage", 1, true) then
                    id = ww.PACK .. ":" .. list .. ":" .. i
                end
            end
        end
        local function fires(rage) -- believed exactly
            S.reset("Primary", true)
            S.rage.actual, S.rage.actual_lo, S.rage.actual_hi = rage, rage, rage
            S:ForecastSwingbasedResources()
            return H.Hekili.Scripts:CheckScript(assert(id)) == true
        end
        assert.is_true(fires(80), "at 80 rage")
        assert.is_false(fires(79), "at 79 rage")
        assert.are.same({}, H.errors)
    end)
end)
