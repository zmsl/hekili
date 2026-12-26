-- tests/Forever/warlock_potion_spec.lua (REPIN-135-WARLOCK, wowsims f93a490633): Major Spellblasting Potion's line in the
-- four builds: Affliction's with its three DoTs up, the others' while Bane of Doom is down or in its last 30 s.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warlock_world")

-- The icon the potion is on (nil: none) for build `name` in combat, one in the bags and the Potions toggle on, `debuffs` ({ [key] = seconds
-- left }) of ours on the target
local function icon(name, debuffs)
    local ch = ww[name].character()
    local H = headless.new({ character = ch, pack = ww[name].PACK })
    assert.are.same({}, H.loadErrors)
    H.ctl.level.target, H.ctl.distance.target = 60, 20
    for key, left in pairs(debuffs) do
        local a = H.Hekili.Class.auras[key]
        table.insert(H.ctl.auras.target.HARMFUL, {
            spellId = a.id,
            expirationTime = H.ctl.now + left,
            duration = type(a.duration) == "function" and a.duration() or a.duration,
            applications = 1,
            sourceUnit = "player",
        })
        if key == "bane_of_doom" then -- cast with it: its 60 s cooldown runs as long
            H.ctl.cooldown[a.id] =
                { startTime = H.ctl.now + left - 60, duration = 60, isActive = true, isOnGCD = false }
        end
    end
    H.Fire("PLAYER_TARGET_CHANGED")
    H.Fire("UNIT_AURA", "target")
    H.ctl.itemCount[250937], H.ctl.itemUsable[250937] = 1, true
    H.Hekili:FireToggle("potions", "on")
    H.Fire("PLAYER_REGEN_DISABLED")
    local E = H.Hekili.Engine
    assert.is_true(E.Subscribe("Primary", function() end))
    assert(headless.cycle(H, H.ctl.now + 0.2))
    assert.are.same({}, H.errors)
    for i = 1, E.Output.Primary.count do
        if E.Output.Primary.recs[i].actionName == "major_spellblasting_potion" then
            return i
        end
    end
end

describe("the Warlock builds' Major Spellblasting Potion", function()
    it("Affliction: with Corruption, Bane of Agony and Siphon Life up, not with one of them down", function()
        local at = { curse_of_the_elements = 200, corruption = 12, bane_of_agony = 15, siphon_life = 20 }
        assert.are.equal(1, icon("Affliction", at))
        at.siphon_life = nil
        assert.are.equal(2, icon("Affliction", at)) -- once Siphon Life is back up
    end)

    for _, name in ipairs({ "Demonology", "Destruction", "ShadowBrand" }) do
        it(name .. ": in Bane of Doom's last 30 s, not before", function()
            local at = { curse_of_the_elements = 200, bane_of_doom = 25, corruption = 12, immolate = 12 }
            at.demonic_brand = name ~= "Destruction" and 8 or nil
            assert.are.equal(name == "Destruction" and 2 or 1, icon(name, at)) -- Conflagrate is listed first
            at.bane_of_doom = 45
            assert.is_nil(icon(name, at))
        end)
    end
end)
