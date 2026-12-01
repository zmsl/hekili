-- tests/Forever/interrupt_lines_spec.lua (INT-1, owner 2026-12-01: interrupts in 1.0.0, real kicks only): each class's
-- shipped kick line (translator rule 28) shows in the Interrupts display on a target cast the client said can be
-- interrupted, never on an unknown or uninterruptible one, never with the Interrupts toggle off, never in Primary.
local headless = require("Game.harness.headless")
local fake = require("Game.State.helpers.fake_api")

-- Boots `world` (a world content: character(), PACK) on its shipped pack in combat with a target, `setup(H)` first;
-- then (unless `event` is false) the target starts a cast (`start`: that start event, bar 77) and `event` (nil: no
-- interruptibility answer) follows. Returns the Interrupts and Primary displays' action names, the Interrupts records
-- and the instance.
local function run(world, event, setup, start)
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
        H.Fire(start or "UNIT_SPELLCAST_START", "target", fake.SECRET, fake.SECRET, 77)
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

-- Owner question (INT-1 report, L2110): the target's cast end is secret, so the kick's timing reads a guessed end at
-- start + 2 s, and the engine's interrupt timing (Interrupt Timing, 0.25 s) readies a kick 1.75 s after the start: past
-- the 1.5 s casts of the owner's kick probe, until the library answers the cast's remaining time. Pinned so a change to
-- either is seen.
describe("the kick's timing on a secret cast end", function()
    it("is the guessed end less the Interrupt Timing", function()
        local _, _, recs = run(CLASSES[1][2], YES)
        assert.are.equal("kick", recs[1].actionName)
        assert.is_true(math.abs(recs[1].time - 1.70) < 0.01, tostring(recs[1].time))
    end)
end)

-- (review I1, r2) a target cast lives until its own end event (STOP, CHANNEL_STOP, INTERRUPTED, a FAILED of its bar),
-- never until the guessed end: past the guess the kick reads ready; a missed end event clears at I.TARGET_CAST_CAP.
describe("the kick on a running cast", function()
    local rogue = CLASSES[1][2]
    local S = fake.SECRET

    -- The Rogue's kick on an interruptible cast or channel (`start`); returns H, the start time and kick(t): the
    -- kick's time at t (false: no kick).
    local function begin(start)
        local _, _, _, H = run(rogue, YES, nil, start)
        local function kick(t)
            assert(headless.cycle(H, t))
            assert.are.same({}, H.errors)
            local r = H.Hekili.Engine.Output.Interrupts.recs[1]
            return r and r.actionName == "kick" and r.time or false
        end
        return H, H.ctl.now - 0.05, kick
    end

    it("stays through a 3 s cast until its STOP, ready past the guessed end", function()
        local H, s, kick = begin()
        assert.is_true(math.abs(kick(s + 1) - 0.75) < 0.01)
        assert.are.equal(0, kick(s + 2.5))
        assert.are.equal(0, kick(s + 2.9))
        H.Fire("UNIT_SPELLCAST_STOP", "target", S, S, 77)
        assert.is_false(kick(s + 3))
    end)

    it("stays on a channel until its CHANNEL_STOP", function()
        local H, s, kick = begin("UNIT_SPELLCAST_CHANNEL_START")
        assert.are.equal(0, kick(s + 2.5))
        assert.are.equal(0, kick(s + 9.7))
        H.Fire("UNIT_SPELLCAST_CHANNEL_STOP", "target", S, S, nil, 77)
        assert.is_false(kick(s + 9.8))
    end)

    for _, start in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START" }) do
        it("clears at the cap with no end event (" .. start .. ")", function()
            local H, s, kick = begin(start)
            local cap = H.ns.VirtualStateInternal.TARGET_CAST_CAP
            assert.are.equal(10, cap) -- All.lua's own channel ceiling (the controller's default)
            assert.are.equal(0, kick(s + cap - 0.1))
            assert.is_false(kick(s + cap + 0.1))
        end)
    end

    it("leaves on STOP and on INTERRUPTED", function()
        local H, s, kick = begin()
        assert.is_truthy(kick(s + 0.5))
        H.Fire("UNIT_SPELLCAST_STOP", "target", S, S, 77)
        assert.is_false(kick(s + 0.6))
        H, s, kick = begin()
        assert.is_truthy(kick(s + 0.5))
        H.Fire("UNIT_SPELLCAST_INTERRUPTED", "target", S, S, "Player-1", 77)
        assert.is_false(kick(s + 0.6))
    end)

    it("leaves on a FAILED of its own bar only", function()
        local H, s, kick = begin()
        H.Fire("UNIT_SPELLCAST_FAILED", "target", S, S, 99) -- another bar's failure: the cast goes on
        assert.is_true(math.abs(kick(s + 0.5) - 1.25) < 0.01)
        H.Fire("UNIT_SPELLCAST_FAILED", "target", S, S, nil) -- no bar: says nothing of this one
        assert.is_truthy(kick(s + 0.6))
        H.Fire("UNIT_SPELLCAST_FAILED", "target", S, S, 77)
        assert.is_false(kick(s + 0.7))
    end)
end)

-- (review M1) the kicks a stance, a shield or a form gates: shown only with it.
describe("a gated kick", function()
    local WW = require("Forever.helpers.warrior_world")
    local function rage(H)
        H.ctl.power[1] = 60
    end
    local function shieldBash(c)
        c.known[#c.known + 1] = 72 -- Shield Bash (the world's kit lacks it)
    end

    it("Shield Bash shows with a shield, not with a two-hander", function()
        local prot = with({ PACK = WW.PACK, character = WW.Protection.character }, shieldBash)
        assert.is_true(has((run(prot, YES, rage)), "shield_bash"), "shield")
        assert.is_false(has((run(with(WW, shieldBash), YES, rage)), "shield_bash"), "two-hander")
    end)

    it("Pummel shows in Berserker Stance only", function()
        assert.is_true(has((run(FURY, YES, CLASSES[4][4])), "pummel"), "Berserker")
        local battle = with(WW, function(c)
            c.form = 1 -- Battle Stance
        end)
        assert.is_false(has((run(battle, YES, rage)), "pummel"), "Battle")
    end)

    it("Feral Charge shows in Bear Form only, not in Cat or caster form", function()
        for _, form in ipairs({ DW.FORM.cat_form, 0 }) do
            local w = with(BEAR, function(c)
                c.form = form
            end)
            assert.is_false(has((run(w, YES, charge(15))), "feral_charge_interrupt"), tostring(form))
        end
    end)
end)

-- INT-1 phase 2: the target's interruptibility from LibHiddenValues's bool kind (minor 11, what = "interruptible"),
-- staged as the cast's Kickable fact (Sources/Bands.lua): the kick shows on its "yes" only, never on "no", unknown, a
-- library that is missing or reports the kind unavailable (today's behaviour: no kick), and never carries one cast's
-- answer to the next.
describe("the library's interruptible answer", function()
    local fake_lhv = require("Game.harness.fake_lhv")
    local rogue = CLASSES[1][2]

    -- The Rogue booted with the fake library (`avail` false: the bool kind unavailable), a watch made out of combat;
    -- returns H, the library and a function running `answer` (1, 0, nil) through a new cast, giving the Interrupts names.
    local function boot(avail)
        local H = headless.new({ character = rogue.character(), pack = rogue.PACK })
        assert.are.same({}, H.loadErrors)
        local lhv = fake_lhv.new({
            now = function()
                return H.ctl.now
            end,
        })
        if avail == false then
            lhv:SetAvailable("unavailable", "api", "bool")
        end
        local major, minor = lhv:GetVersion()
        local stub = rawget(H.env, "LibStub")
        stub.libs[major], stub.minors[major] = lhv, minor
        H.Hekili.bandOff = false
        H.Hekili:ProvidersChanged()
        local hk = H.Hekili
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        assert(headless.cycle(H, H.ctl.now + 0.2)) -- out of combat: the watches are made
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        assert.is_true(hk.Engine.Subscribe("Interrupts", function() end))
        assert(headless.cycle(H, H.ctl.now + 0.2))
        local function cast(answer)
            lhv:SetBool("target", nil) -- no cast between casts
            assert(headless.cycle(H, H.ctl.now + 0.05))
            H.Fire("UNIT_SPELLCAST_START", "target", fake.SECRET, fake.SECRET, 77)
            lhv:SetBool("target", answer)
            assert(headless.cycle(H, H.ctl.now + 0.05)) -- the drain reads the answer
            assert(headless.cycle(H, H.ctl.now + 0.05)) -- the update after it walks Interrupts
            assert.are.same({}, H.errors)
            local out = {}
            for i, r in ipairs(hk.Engine.Output.Interrupts.recs) do
                out[i] = r.actionName
            end
            return out
        end
        return H, lhv, cast
    end

    it("shows the kick on the library's yes, not on its no or unknown", function()
        local _, _, cast = boot()
        assert.are.equal("kick", cast(1)[1], "yes")
        assert.is_false(has(cast(0), "kick"), "no")
        assert.is_false(has(cast(nil), "kick"), "unknown")
        assert.are.equal("kick", cast(1)[1], "yes again")
    end)

    it("never carries one cast's yes to the next while the answer is unknown", function()
        local H, lhv, cast = boot()
        assert.are.equal("kick", cast(1)[1])
        H.Fire("UNIT_SPELLCAST_STOP", "target", fake.SECRET, fake.SECRET, 77)
        H.Fire("UNIT_SPELLCAST_START", "target", fake.SECRET, fake.SECRET, 78) -- chained: the library re-reads unknown
        lhv:SetBool("target", nil)
        assert(headless.cycle(H, H.ctl.now + 0.05))
        assert(headless.cycle(H, H.ctl.now + 0.05))
        assert.is_false(
            has(
                { H.Hekili.Engine.Output.Interrupts.recs[1] and H.Hekili.Engine.Output.Interrupts.recs[1].actionName },
                "kick"
            )
        )
    end)

    -- the next cast's own yes is logged again even when no drain saw the answer unknown between the two (the cast's
    -- start makes the belief's answer unknown; the library's unchanged yes must reach the new cast)
    it("logs a chained cast's yes again when the answer never read unknown between the casts", function()
        local H, _, cast = boot()
        assert.are.equal("kick", cast(1)[1])
        H.Fire("UNIT_SPELLCAST_STOP", "target", fake.SECRET, fake.SECRET, 77)
        H.Fire("UNIT_SPELLCAST_START", "target", fake.SECRET, fake.SECRET, 78)
        assert(headless.cycle(H, H.ctl.now + 0.05))
        assert(headless.cycle(H, H.ctl.now + 0.05))
        local rec = H.Hekili.Engine.Output.Interrupts.recs[1]
        assert.are.equal("kick", rec and rec.actionName)
    end)

    -- (review M3) a cast already running at a target change: the swap reads it (a present name, its plain castBarID,
    -- as the library reads presence) and the library's answer for it shows the kick
    for _, channel in ipairs({ false, true }) do
        it("shows the kick on a " .. (channel and "channel" or "cast") .. " running at a target change", function()
            local H, lhv = boot()
            H.ctl.targetCast = { bar = 55, channel = channel }
            H.ctl.guid.target = "Creature-2"
            lhv:SetBool("target", 1)
            H.Fire("PLAYER_TARGET_CHANGED")
            assert(headless.cycle(H, H.ctl.now + 0.05))
            assert(headless.cycle(H, H.ctl.now + 0.05))
            local ch, bar = H.ns.VirtualState.TargetCastFacts()
            assert.are.same({ channel, 55 }, { ch, bar })
            local rec = H.Hekili.Engine.Output.Interrupts.recs[1]
            assert.are.equal("kick", rec and rec.actionName)
            H.ctl.targetCast = nil -- a swap to a target casting nothing: none
            H.ctl.guid.target = "Creature-3"
            H.Fire("PLAYER_TARGET_CHANGED")
            assert(headless.cycle(H, H.ctl.now + 0.05))
            assert.is_nil(H.ns.VirtualState.TargetCastFacts())
        end)
    end

    it("shows nothing with the bool kind unavailable (library off)", function()
        local _, _, cast = boot(false)
        assert.is_false(has(cast(1), "kick"))
    end)
end)
