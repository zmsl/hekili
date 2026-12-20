-- tests/Forever/gnome_eureka_spec.lua (GNOME-111): Eureka! is one spell ID per class (Gnome.lua); the sim's known check asks the
-- spellbook for the ability's own id only, so it must read all five. A Gnome of each class, with only its own Eureka! learned.
local headless = require("Game.harness.headless")

local WORLDS = {
    { "WARRIOR", 1259813, require("Forever.helpers.warrior_world") },
    { "ROGUE", 1259812, require("Forever.helpers.rogue_world").Assassination },
    { "MAGE", 1259817, require("Forever.helpers.mage_world").Fire },
    { "WARLOCK", 1259821, require("Forever.helpers.warlock_world").Affliction },
    { "PRIEST", 1259823, require("Forever.helpers.priest_world").Shadow },
}

local function boot(world, race, eureka)
    local ch = world.character()
    ch.race = race
    ch.known[#ch.known + 1] = eureka
    local H = headless.new({ character = ch, pack = world.PACK })
    assert.are.same({}, H.loadErrors)
    return H
end

describe("Gnome Eureka! is known", function()
    for _, w in ipairs(WORLDS) do
        local class, id, world = w[1], w[2], w[3]
        it(class .. ": known with only its own Eureka! (" .. id .. ") learned", function()
            local H = boot(world, "Gnome", id)
            assert.is_true(H.Hekili.State:IsKnown("eureka") and true or false)
        end)
    end

    -- GNOME-120 round 1: Mutilate's three live IDs carry the set-8 class mask bit Eureka!'s cost effect names (wowsims pin
    -- 09ff1b358c: mask word 1 bit 2097152; Eureka! 1259812 effect 0 word 1 = 2097408), so its cost is cut with Eureka! up.
    it("a Gnome Rogue's Mutilate costs 10% less with Eureka! up", function()
        local H = boot(WORLDS[2][3], "Gnome", 1259812)
        local mutilate = H.Hekili.Class.abilities.mutilate
        local state = H.Hekili.State
        assert.are.equal(60, mutilate.spend)
        state.reset("Primary", true)
        state.applyBuff("eureka", 8)
        assert.is_true(state.buff.eureka.up)
        assert.are.equal(54, mutilate.spend)
        assert.are.equal(54, state.action.mutilate.cost)
    end)

    -- GNOME-120 round 2 (L2377): Death Mark's ranks carry set-8 mask word 2 bit 4, which Eureka!'s cost effect names in DB2
    -- 70707, the live hotfix cache and both pins (1259812 effect 0 word 2 = 4).
    it("a Gnome Subtlety Rogue's Death Mark costs 10% less with Eureka! up", function()
        local H = boot(require("Forever.helpers.rogue_world").Subtlety, "Gnome", 1259812)
        local death_mark = H.Hekili.Class.abilities.death_mark
        local state = H.Hekili.State
        assert.are.equal(25, death_mark.spend)
        state.reset("Primary", true)
        state.applyBuff("eureka", 8)
        assert.is_true(state.buff.eureka.up)
        assert.are.equal(22.5, death_mark.spend)
        assert.are.equal(22.5, state.action.death_mark.cost)
    end)

    it("an Orc Rogue with the ID learned has no Eureka!", function()
        local H = boot(WORLDS[2][3], "Orc", 1259812)
        assert.is_falsy(H.Hekili.State:IsKnown("eureka"))
    end)

    it("a Gnome Assassination Rogue with Cooldowns on and energy 95 is told to cast it", function()
        local H = boot(WORLDS[2][3], "Gnome", 1259812)
        H.Hekili.Engine.settings.toggles.cooldowns.value = true
        H.ctl.inRange.target, H.ctl.level.target, H.ctl.power[3] = true, 60, 95
        H.Fire("PLAYER_TARGET_CHANGED")
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        local t = H.ctl.now + 1
        assert.is_true(headless.cycle(H, t))
        assert.is_true(headless.cycle(H, t + 0.2))
        local p, names = H.Hekili.Engine.Output.Primary, {}
        for i = 1, p.count do
            names[i] = tostring(p.recs[i].actionName)
        end
        assert.is_truthy(table.concat(names, " "):find("eureka", 1, true), table.concat(names, " "))
    end)
end)
