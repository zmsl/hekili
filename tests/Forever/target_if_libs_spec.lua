-- tests/Forever/target_if_libs_spec.lua (lane TIF-E): the Target Condition on the real LibHiddenValues and LibTimeToDie,
-- not the doubles of target_if_spec.lua: both on their fake client (secret health behind status bars, priming, 60 frames
-- a second), their handles read by a headless Arms instance in a dungeon. Two clocks, stepped together; the engine
-- compares none of the libraries' times with its own.
local headless = require("Game.harness.headless")
local mw = require("Forever.helpers.map_world")
local ww = require("Forever.helpers.warrior_world")

local FAKE = "src/LibTimeToDie/Testing/FakeClient.lua"

local function examples()
    local Fake, H, t, mobs, before

    before_each(function()
        before = {}
        for k in pairs(_G) do
            before[k] = true
        end
        Fake = dofile(FAKE)
        mobs = { { health = 1, loses = 0.001 }, { health = 0.4, loses = 0.02 }, { health = 0.9, loses = 0.005 } }
        H = mw.new("C")
        t = H.ctl.now
        local stub = rawget(H.env, "LibStub")
        for _, major in ipairs({ "LibHiddenValues-1.0", "LibTimeToDie-1.0" }) do
            stub.libs[major], stub.minors[major] = LibStub(major), 99
        end
        H.ctl.power[1] = 100
        H.Hekili.Engine.settings.specs[ww.SPEC].cycle = true
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        for k, mob in ipairs(mobs) do
            Fake.plate("nameplate" .. k, mob)
            mw.plate(H, k)
            H.ctl.inRange["nameplate" .. k] = true
        end
        Fake.world.unit.target = mobs[1]
        mw.target(H, 1)
        assert.is_true(Fake.login())
        Fake.event("PLAYER_REGEN_DISABLED")
    end)

    after_each(function()
        local errors = Fake.errors
        Fake.restore()
        assert.are.same({}, errors)
        for k in pairs(_G) do
            assert.is_true(before[k], tostring(k))
        end
    end)

    local function line(action, target)
        H.Hekili.DB.profile.packs[ww.PACK].lists = {
            default = {
                { action = action, target_if = target, enabled = true },
                { action = "battle_shout", enabled = true },
            },
        }
        H.Hekili:LoadScripts()
        assert.is_not_nil(H.Hekili.Scripts.DB[ww.PACK .. ":default:1"].Other)
    end

    -- a fight of `seconds`; how the first icon changed: { { its text, mob 2's health, mob 3's, the second }, ... }
    local function fight(seconds)
        local out = {}
        for i = 1, seconds * 10 do
            for _ = 1, 6 do
                for _, mob in ipairs(mobs) do
                    mob.health = math.max(0.02, mob.health - mob.loses / 60)
                end
                Fake.tick(1)
            end
            t = math.max(t, H.ctl.now) + 0.1
            assert.is_true(headless.cycle(H, t))
            assert.are.same({}, H.errors)
            local r = H.Hekili.Engine.Output.Primary.recs[1]
            local text = r.actionName .. (r.indicator == "cycle" and "@cycle" or "")
            if not out[1] or out[#out][1] ~= text then
                out[#out + 1] = { text, 100 * mobs[2].health, 100 * mobs[3].health, i / 10 }
            end
        end
        return out
    end

    -- how many ask the library for mob 3's health: its time to die, and a line that names another enemy's health
    local function asked()
        for _, r in ipairs(LibStub("LibHiddenValues-1.0"):GetSources()) do
            if r.kind == "health" and r.unit == "nameplate3" then
                return r.handles
            end
        end
        return 0
    end

    it("Execute: the swap comes when the low mob is surely at 20 or less, once, and goes with its plate", function()
        line("execute", "target.health.pct<=20")
        local seen = fight(14)
        assert.are.same({ "battle_shout", "execute@cycle" }, { seen[1][1], seen[2] and seen[2][1] })
        assert.is_nil(seen[3])
        assert.is_true(seen[2][2] < 20 and seen[2][2] > 18, seen[2][2])
        assert.are.equal(2, asked())
        Fake.plate("nameplate2")
        mw.unplate(H, 2)
        seen = fight(2)
        assert.are.equal("battle_shout", seen[#seen][1])
        assert.is_true(seen[#seen][4] <= 0.5, seen[#seen][4])
        line("rend", "refreshable") -- no line names health any more
        fight(1)
        assert.are.equal(1, asked())
    end)

    it("a health number: the swap comes as the 5% step below it begins", function()
        line("rend", "debuff.rend.down&target.health.pct<=35")
        local seen = fight(6)
        assert.are.same({ "battle_shout", "rend@cycle" }, { seen[1][1], seen[2] and seen[2][1] })
        assert.is_nil(seen[3])
        assert.is_true(seen[2][2] < 35 and seen[2][2] > 33, seen[2][2])
    end)

    it("a time to die: no swap before the first estimate, then for the mob that lives long", function()
        mobs[2].loses, mobs[2].health = 0.04, 1 -- dead in 25 s
        line("rend", "debuff.rend.down&target.time_to_die>60") -- mob 3: 180 s
        H.ctl.now = t + 0.05
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-tl1", H.Hekili.Class.abilities.rend.id)
        local seen = fight(40)
        local swap
        for _, s in ipairs(seen) do
            swap = swap or s[1] == "rend@cycle" and s
        end
        assert.is_not_nil(swap, "no swap")
        assert.is_true(swap[4] > 5, swap[4])
        assert.is_true(#seen <= 5, #seen .. " changes")
    end)
end

describe("Target Condition on the real libraries", examples)
describe("Target Condition on the real libraries, on PUC #puc", examples)
