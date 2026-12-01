-- tests/Forever/interrupt_lines_spec.lua (INT-1, owner 2026-12-01: interrupts in 1.0.0, real kicks only): each class's
-- shipped kick line (translator rule 28) shows in the Interrupts display on a target cast the client said can be
-- interrupted, never on an unknown or uninterruptible one, never with the Interrupts toggle off, never in Primary.
local headless = require("Game.harness.headless")
local fake = require("Game.State.helpers.fake_api")

-- Boots `world` (a world content: character(), PACK) on its shipped pack in combat with a target, `setup(H)` first;
-- then (unless `event` is false) the target starts a cast and `event` (nil: no interruptibility answer) follows.
-- Returns the Interrupts and Primary displays' action names, the Interrupts records and the instance.
local function run(world, event, setup)
    local H = headless.new({ character = world.character(), pack = world.PACK })
    assert.are.same({}, H.loadErrors)
    local hk = H.Hekili
    H.ctl.inRange.target, H.ctl.level.target = true, 60
    if setup then
        setup(H)
    end
    H.Fire("PLAYER_TARGET_CHANGED")
    H.ctl.combat = true
    H.Fire("PLAYER_REGEN_DISABLED")
    assert.is_true(hk.Engine.Subscribe("Primary", function() end))
    assert.is_true(hk.Engine.Subscribe("Interrupts", function() end))
    local t = H.ctl.now + 0.2
    assert(headless.cycle(H, t))
    if event ~= false then
        H.Fire("UNIT_SPELLCAST_START", "target", fake.SECRET, fake.SECRET, 77)
        if event then
            H.Fire(event, "target")
        end
    end
    assert(headless.cycle(H, t + 0.05))
    assert.are.same({}, H.errors)
    local function names(disp)
        local out = {}
        for i, r in ipairs(hk.Engine.Output[disp].recs) do
            out[i] = r.actionName
        end
        return out
    end
    return names("Interrupts"), names("Primary"), hk.Engine.Output.Interrupts.recs, H
end

local function has(list, key)
    for _, k in ipairs(list) do
        if k == key then
            return true
        end
    end
    return false
end

local YES, NO = "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE"

-- `world` with `edit(c)` applied to its character.
local function with(world, edit)
    return {
        PACK = world.PACK,
        character = function()
            local c = world.character()
            edit(c)
            return c
        end,
    }
end
local FURY = with(require("Forever.helpers.warrior_world"), function(c)
    c.form = 3 -- Berserker Stance (warrior_world's M.FORMS order): Pummel's
end)
local SHADOW = with(require("Forever.helpers.priest_world").Shadow, function(c)
    c.known[#c.known + 1], c.talents[15487] = 15487, 1 -- Silence, the Shadow talent the world's build skips
end)
local DW = require("Forever.helpers.druid_loop_world")
local BEAR = with(DW.Guardian, function(c)
    c.form = DW.FORM.bear_form
    c.known[#c.known + 1] = 1238122 -- Feral Charge (the world's kit has none)
    c.known[#c.known + 1] = 16979
end)
-- Feral Charge's range (DB2 1238122 / 16979: MinRange 8, MaxRange 25) with the target at `d` yards.
local function charge(d)
    return function(H)
        H.ctl.ranges[1238122], H.ctl.ranges[16979] = { 8, 25 }, { 8, 25 }
        H.ctl.distance.target = d
    end
end

local CLASSES = {
    { "Rogue", require("Forever.helpers.rogue_world").Combat, "kick" },
    { "Mage", require("Forever.helpers.mage_world").Arcane, "counterspell" },
    { "Shaman", require("Forever.helpers.shaman_world").Elemental, "earth_shock_interrupt" },
    { -- rage read plain at 60 (the world's is secret: the belief's floor 0 would pool Pummel past the forecast)
        "Warrior",
        FURY,
        "pummel",
        function(H)
            H.ctl.power[1] = 60
        end,
    },
    { "Priest", SHADOW, "silence" },
    { "Druid", BEAR, "feral_charge_interrupt", charge(15) },
}

for _, c in ipairs(CLASSES) do
    local name, world, key, setup = c[1], c[2], c[3], c[4]
    describe(name .. "'s " .. key .. " line", function()
        it("shows in the Interrupts display on a known-interruptible cast only", function()
            local int, primary = run(world, YES, setup)
            assert.are.equal(key, int[1], "interruptible")
            assert.is_false(has(primary, key), "never in Primary")
            assert.is_false(has((run(world, nil, setup)), key), "unknown")
            assert.is_false(has((run(world, NO, setup)), key), "not interruptible")
            assert.is_false(has((run(world, false, setup)), key), "no cast")
        end)

        it("shows nothing with the Interrupts toggle off", function()
            local int = run(world, YES, function(H)
                if setup then
                    setup(H)
                end
                H.Hekili.DB.profile.toggles.interrupts.value = false
            end)
            assert.is_false(has(int, key))
        end)
    end)
end

-- Owner 2026-12-01: Feral Charge (Bear) only while the target already stands inside its range (it cannot be used in
-- melee): the client's own range answer, an unknown one no line.
describe("Feral Charge (Bear)'s kick line", function()
    for _, case in ipairs({ { 3, false, "in melee" }, { 15, true, "at 8-25 yd" }, { 30, false, "past 25 yd" } }) do
        it((case[2] and "shows " or "does not show ") .. case[3], function()
            assert.are.equal(case[2], has((run(BEAR, YES, charge(case[1]))), "feral_charge_interrupt"))
        end)
    end
    it("does not show on an unknown range", function()
        assert.is_false(has((run(BEAR, YES, charge(fake.SECRET))), "feral_charge_interrupt"))
    end)
end)

-- Owner question (INT-1 report): the target's cast end is secret, so the belief ends it at start + 2 s (a guess), and
-- the engine's interrupt timing (Interrupt Timing, 0.25 s) readies a kick 1.75 s after the start: past the 1.5 s casts
-- of the owner's kick probe. Pinned so a change to either is seen.
describe("the kick's timing on a secret cast end", function()
    it("is the guessed end less the Interrupt Timing", function()
        local _, _, recs = run(CLASSES[1][2], YES)
        assert.are.equal("kick", recs[1].actionName)
        assert.is_true(math.abs(recs[1].time - 1.70) < 0.01, tostring(recs[1].time))
    end)
end)
