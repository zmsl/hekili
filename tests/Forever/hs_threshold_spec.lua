-- tests/Forever/hs_threshold_spec.lua (HS-FORECAST part 2, ledger L2199; owner 12-09): the Heroic Strike and Cleave rage
-- thresholds of every Warrior priority are advanced spec settings (translator rule 30, tools/wowsims/settings/warrior.lua),
-- each default the APL's own number, and the line follows the player's value. Fury's second Heroic Strike clause (Bloodthirst
-- and Whirlwind a global cooldown away) has its own threshold.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

-- { pack, world, { [setting] = the pin APL's number } } (ui/specs/warrior/*/apls/*.apl.json at each spec's pin; Arms: Heroic Strike 80 at 3d2959e686,
-- Cleave 30 at d4c2819d1c)
local PACKS = {
    {
        "Fury (wowsims.com)",
        ww.Fury,
        { heroic_strike_rage = 40, heroic_strike_rage_cooldowns = 60, cleave_rage = 25 },
    },
    {
        "Fury 2H (wowsims.com)",
        ww.Fury2H,
        { heroic_strike_rage = 70, heroic_strike_rage_cooldowns = 70, cleave_rage = 30 },
    },
    { "Arms (wowsims.com)", ww, { heroic_strike_rage = 80, cleave_rage = 30 } },
    { "Protection (wowsims.com)", ww.Protection, { heroic_strike_rage = 20, cleave_rage = 40 } },
}
local KEYS = { "heroic_strike_rage", "heroic_strike_rage_cooldowns", "cleave_rage" }

for _, P in ipairs(PACKS) do
    local pack, world, want = P[1], P[2], P[3]
    describe("the rage thresholds of " .. pack, function()
        local H, st, enemies

        before_each(function()
            H = headless.new({ character = world.character(), pack = pack })
            assert.are.same({}, H.loadErrors)
            assert(headless.cycle(H, H.ctl.now + 0.2))
            st = H.Hekili.State
            enemies = 1
            H.ns.getNumberTargets = function()
                return enemies, enemies
            end
        end)

        -- the script ids of the pack's lines that read setting `key`
        local function lines(key)
            local ids = {}
            for list, entries in pairs(H.Hekili.DB.profile.packs[pack].lists) do
                for i, e in ipairs(entries) do
                    if (e.criteria or ""):find("settings%." .. key .. "%f[^%w_]") then
                        ids[#ids + 1] = pack .. ":" .. list .. ":" .. i
                    end
                end
            end
            return ids
        end

        -- whether line `id` fires in combat at `rage` (believed exactly), Whirlwind `ww` s from ready
        local function fires(id, rage, wwRemains)
            st.reset("Primary", true)
            st.combat = st.now - 10
            st.rage.actual, st.rage.actual_lo, st.rage.actual_hi = rage, rage, rage
            st:ForecastSwingbasedResources()
            if wwRemains then
                st.setCooldown("whirlwind", wwRemains)
            end
            return H.Hekili.Scripts:CheckScript(id) == true
        end

        it("registers each threshold its lines read, advanced, its default the APL's number", function()
            local spec = H.Hekili.Class.specs[st.spec.id]
            local entries = {}
            for _, e in ipairs(spec.settings) do
                entries[e.name] = e
            end
            for _, key in ipairs(KEYS) do
                if want[key] then
                    local e = assert(entries[key], key .. " not registered")
                    assert.is_true(e.advanced == true, key .. " advanced")
                    assert.are.equal(want[key], st.settings[key], key .. " default")
                    assert.is_true(#lines(key) > 0, key .. " read by a line")
                else
                    assert.are.same({}, lines(key), key .. " read")
                end
            end
        end)

        it("queues Heroic Strike at its threshold, and follows the player's value", function()
            local d = want.heroic_strike_rage
            local ids = lines("heroic_strike_rage")
            assert.are.equal(1, #ids)
            assert.is_true(fires(ids[1], d), "at the default")
            assert.is_false(fires(ids[1], d - 1), "under the default")
            assert.is_true(H.ns.SetSpecSetting(st.spec.id, "heroic_strike_rage", d - 10))
            assert.is_true(fires(ids[1], d - 1), "under the default, the setting lowered")
            assert.is_false(fires(ids[1], d - 11), "under the lowered setting")
            assert.are.same({}, H.errors)
        end)

        it("queues Cleave at its threshold with more than one enemy, and follows the player's value", function()
            local d = want.cleave_rage
            local ids = lines("cleave_rage")
            assert.are.equal(1, #ids)
            enemies = 2
            assert.is_true(fires(ids[1], d), "at the default")
            assert.is_false(fires(ids[1], d - 1), "under the default")
            assert.is_true(H.ns.SetSpecSetting(st.spec.id, "cleave_rage", d + 10))
            assert.is_false(fires(ids[1], d + 9), "under the raised setting")
            assert.is_true(fires(ids[1], d + 10), "at the raised setting")
            enemies = 1
            assert.is_false(fires(ids[1], d + 10), "one enemy")
            assert.are.same({}, H.errors)
        end)

        if want.heroic_strike_rage_cooldowns then
            it("queues Heroic Strike above its second threshold while Whirlwind is away", function()
                local d = want.heroic_strike_rage_cooldowns
                local ids = lines("heroic_strike_rage_cooldowns")
                assert.are.equal(1, #ids)
                assert.is_true(H.ns.SetSpecSetting(st.spec.id, "heroic_strike_rage", 100)) -- the first clause off
                assert.is_true(fires(ids[1], d + 1, 5), "above it, Whirlwind away")
                assert.is_false(fires(ids[1], d, 5), "at it")
                assert.is_false(fires(ids[1], d + 1), "Whirlwind ready")
                assert.is_true(H.ns.SetSpecSetting(st.spec.id, "heroic_strike_rage_cooldowns", d + 10))
                assert.is_false(fires(ids[1], d + 10, 5), "at the raised setting")
                assert.is_true(fires(ids[1], d + 11, 5), "above the raised setting")
                assert.are.same({}, H.errors)
            end)
        end
    end)
end
