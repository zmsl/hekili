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
-- Feral Charge's range (DB2 1238122 / 16979: MinRange 8, MaxRange 25) with the target at `d` yards; rage read plain at
-- 60 for its 5 (the Warrior's reason: the world's is secret, the belief's floor 0). At a4bb3482df upstream dropped the
-- in-combat Enrage line (RP-DRU dc388431f), whose forecast rage paid the kick at 0 rage: the tip with that line put back
-- (packs rebuilt) shows it again. A kick that cannot be paid (0 rage) not showing is right, not a regression
-- (RP-DRU part 5)
local function charge(d)
    return function(H)
        H.ctl.ranges[1238122], H.ctl.ranges[16979] = { 8, 25 }, { 8, 25 }
        H.ctl.distance.target = d
        H.ctl.power[1] = 60
    end
end

-- (INT-3 review m4) Shield Bash: on the GCD as Pummel is (Warrior.lua's `gcd = "spell"`), Protection with a shield
local WARRIOR_WORLD = require("Forever.helpers.warrior_world")
local SHIELD_BASH = {
    "Warrior",
    with({ PACK = WARRIOR_WORLD.PACK, character = WARRIOR_WORLD.Protection.character }, function(c)
        c.known[#c.known + 1] = 72 -- Shield Bash (the world's kit lacks it)
    end),
    "shield_bash",
    function(H)
        H.ctl.power[1] = 60
    end,
}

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
-- (L2115) a kick on the GCD readies one standard GCD earlier (the player's: 1 s for the Rogue, 1.5 s here for the
-- others): the guessed end less that GCD and the timing; library off, the same rule on the guess.
describe("the kick's timing on a secret cast end", function()
    for _, c in ipairs({
        { CLASSES[2], 1.70, "off the GCD" },
        { CLASSES[1], 0.70, "a 1 s GCD" },
        { CLASSES[4], 0.20, "a 1.5 s GCD" },
        { CLASSES[5], 0.20, "a 1.5 s GCD" },
        { CLASSES[3], 0.20, "a 1.5 s GCD" },
        { CLASSES[6], 1.70, "off the GCD" },
        { SHIELD_BASH, 0.20, "a 1.5 s GCD" },
    }) do
        local key = c[1][3]
        it("is the guessed end less the timing and the standard GCD: " .. key .. " (" .. c[3] .. ")", function()
            local _, _, recs = run(c[1][2], YES, c[1][4])
            assert.are.equal(key, recs[1].actionName)
            assert.is_true(math.abs(recs[1].time - c[2]) < 0.01, tostring(recs[1].time))
        end)
    end
    -- an explicit action (`action.counterspell.ready_time` from another line) reads whether that kick triggers the GCD,
    -- not whether the acting line does (Arcane Blast on the GCD, Counterspell off it)
    it("TimeToReady given a kick reads that kick's GCD declaration whatever line is acting", function()
        for _, c in ipairs({ { CLASSES[2], "arcane_blast" }, { CLASSES[4], "battle_shout" } }) do
            local key = c[1][3]
            local _, _, recs, H = run(c[1][2], YES, c[1][4])
            local st = H.Hekili.State
            st.reset("Interrupts", true)
            st.this_action = key
            local own = st:TimeToReady()
            assert.is_true(own > 0 and own < 3, key .. ": " .. own)
            st.this_action = c[2]
            assert.are.near(own, st:TimeToReady(key), 1e-9, key)
            assert.are.equal(c[2], st.this_action)
            assert.are.near(recs[1].time, own, 0.06, key)
        end
    end)

    it("a channel: every kick at once, on the GCD or not", function()
        for _, c in ipairs({ CLASSES[1], CLASSES[2], CLASSES[4] }) do
            local _, _, recs = run(c[2], YES, c[4], "UNIT_SPELLCAST_CHANNEL_START")
            assert.are.equal(c[3], recs[1].actionName)
            assert.are.equal(0, recs[1].time, c[3])
        end
    end)
end)

-- (review I1, r2) a target cast lives until its own end event (STOP, CHANNEL_STOP, INTERRUPTED, a FAILED of its bar),
-- never until the guessed end: past the guess the kick reads ready; a missed end event clears at I.TARGET_CAST_CAP.
describe("the kick on a running cast", function()
    local rogue = CLASSES[1][2]
    local S = fake.SECRET

    -- The Mage's Counterspell (off the GCD: the timing alone) on an interruptible cast or channel (`start`); returns H,
    -- the start time and kick(t): the kick's time at t (false: no kick).
    local function begin(start)
        local _, _, _, H = run(CLASSES[2][2], YES, nil, start)
        local function kick(t)
            assert(headless.cycle(H, t))
            assert.are.same({}, H.errors)
            local r = H.Hekili.Engine.Output.Interrupts.recs[1]
            return r and r.actionName == "counterspell" and r.time or false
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

    -- (L2112) a cast staged with no plain bar (bar 0) ends on its STOP whatever bar the STOP names
    it("leaves a cast staged with bar 0 on a STOP naming a bar", function()
        local _, _, _, H = run(rogue, false)
        local s = H.ctl.now
        H.Fire("UNIT_SPELLCAST_START", "target", S, S, nil)
        H.Fire(YES, "target")
        assert(headless.cycle(H, s + 0.05))
        local r = H.Hekili.Engine.Output.Interrupts.recs[1]
        assert.are.equal("kick", r and r.actionName)
        H.Fire("UNIT_SPELLCAST_STOP", "target", S, S, 77)
        assert(headless.cycle(H, s + 0.1))
        assert.is_nil(H.ns.VirtualState.TargetCastFacts())
        r = H.Hekili.Engine.Output.Interrupts.recs[1]
        assert.is_false(r ~= nil and r.actionName == "kick")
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

    -- The Rogue (or class entry `cls` of CLASSES, its setup run) booted with the fake library (`avail` false: the bool
    -- kind unavailable; `castAvail` false: the cast kind, as on minor 11), a watch made out of combat; returns H, the
    -- library and a function running `answer` (1, 0, nil) through a new cast, giving the Interrupts names. `frame`: the
    -- fake library's frame time (default 1/60).
    local function boot(avail, castAvail, cls, frame)
        local world = cls and cls[2] or rogue
        local H = headless.new({ character = world.character(), pack = world.PACK })
        if cls and cls[4] then
            cls[4](H)
        end
        assert.are.same({}, H.loadErrors)
        local lhv = fake_lhv.new({
            now = function()
                return H.ctl.now
            end,
            frame = frame,
        })
        if avail == false then
            lhv:SetAvailable("unavailable", "api", "bool")
        end
        if castAvail == false then
            lhv:SetAvailable("unavailable", "unproven", "cast")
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

    -- (INT-2, L2110, owner option c) the kick's timing from the library's cast kind (minor 12): the end the facade
    -- reports is t + hi after a crossing, max(the guess, t + lo) on a first band or a rise, and at most t + hi once hi is
    -- at or under the Interrupt Timing; unknown, gone or no cast kind keep the guess (start + 2 s); a re-prime mid-cast
    -- keeps the known end as a floor (I2).
    describe("the kick's timing from the cast's time left", function()
        -- the band arithmetic on the Mage's Counterspell (off the GCD: the timing alone)
        local CS = CLASSES[2]
        -- An interruptible cast of `len` s starting now (its true end in the fake library); returns the start s and
        -- kick(dt): the time at s + dt of `key` (default Counterspell; false: none).
        local function timed(H, lhv, len, key)
            key = key or "counterspell"
            lhv:SetBool("target", nil)
            lhv:SetCast("target", nil)
            assert(headless.cycle(H, H.ctl.now + 0.05))
            local s = H.ctl.now
            H.Fire("UNIT_SPELLCAST_START", "target", fake.SECRET, fake.SECRET, 77)
            lhv:SetBool("target", 1)
            lhv:SetCast("target", s + len)
            local function kick(dt)
                assert(headless.cycle(H, s + dt))
                assert.are.same({}, H.errors)
                local r = H.Hekili.Engine.Output.Interrupts.recs[1]
                return r and r.actionName == key and r.time or false
            end
            return s, kick
        end
        local function near(want, got, what)
            assert.is_true(type(got) == "number" and math.abs(got - want) < 0.02, what .. ": " .. tostring(got))
        end

        it("a 3 s cast: ready about 0.25 s before its end, not 1.75 s in", function()
            local H, lhv = boot(nil, nil, CS)
            local _, kick = timed(H, lhv, 3)
            near(1.55, kick(0.2), "the first band [1.5, 3): the guess") -- floor now + 1.5 under start + 2
            near(1.0, kick(1.75), "past the 1.5 s crossing: the end t + hi")
            near(0.15, kick(2.6), "past the 0.5 s crossing") -- (L2113 m5) past the guess, the cast still up to its end
            assert.are.equal(0, kick(2.8))
        end)

        it("a 1.5 s cast: ready about 1.25 s in", function()
            local H, lhv = boot(nil, nil, CS)
            local _, kick = timed(H, lhv, 1.5)
            near(1.55, kick(0.2), "the first band [1, 1.5): max(guess, t + lo)")
            near(0.65, kick(0.6), "past the 1 s crossing")
            near(0.05, kick(1.2), "past the 0.5 s crossing")
            assert.are.equal(0, kick(1.3))
        end)

        -- (INT-2 I2) a pushback only moves a cast's end later: while the bars prime the known end stays a floor
        it("a pushback: the known end stays a floor while the bars prime, then the later end", function()
            local H, lhv = boot(nil, nil, CS)
            local s, kick = timed(H, lhv, 3)
            near(1.55, kick(0.2), "the first band")
            near(1.0, kick(1.75), "past the 1.5 s crossing: the end t + hi")
            near(0.65, kick(2.1), "past the 1 s crossing")
            lhv:SetCast("target", s + 4) -- pushed back 1 s
            H.Fire("UNIT_SPELLCAST_DELAYED", "target", fake.SECRET, fake.SECRET, 77)
            for _, dt in ipairs({ 2.15, 2.2, 2.25 }) do
                near(2.75 - dt, kick(dt), "the old end s + 3 as a floor while the bars prime, at " .. dt)
            end
            near(1.15, kick(2.6), "past the new 1.5 s crossing: the end t + hi")
            assert.are.equal(0, kick(3.8))
        end)

        -- (INT-2 I2 residual) a pushback whose old due time falls inside the prime: the old end holds as the floor, so
        -- the kick reads due once at that time before the new band corrects it (bounded by one prime, ~0.18 s)
        it("a pushback at the old due time: one read on the old end, then the later end", function()
            local H, lhv = boot(nil, nil, CS)
            local s, kick = timed(H, lhv, 2)
            near(0.15, kick(1.6), "past the 0.5 s crossing")
            lhv:SetCast("target", s + 3.5) -- pushed back 1.5 s
            H.Fire("UNIT_SPELLCAST_DELAYED", "target", fake.SECRET, fake.SECRET, 77)
            near(0.05, kick(1.7), "the old end s + 2 while the bars prime")
            near(1.25, kick(1.9), "the first band [1.5, 3): its floor now + 1.5")
            near(1.05, kick(2.2), "past the new 1.5 s crossing: the end t + hi")
            assert.are.equal(0, kick(3.3))
        end)

        -- (INT-2 I1, owner accepted 2026-12-01; the 3 s edge, owner 2026-12-01) above the top edge the live band [3, inf)
        -- says at least 3 s left at each poll, so the floor is the poll time + 3: the kick waits for the 3 s crossing,
        -- then counts down to the end less 0.25 s
        it("a 5 s cast: the 3 s crossing, never ready before its end less 0.25 s", function()
            local H, lhv = boot(nil, nil, CS)
            local _, kick = timed(H, lhv, 5)
            for i = 1, 9 do
                near(2.75, kick(i / 5), "the band's floor now + 3 at " .. i / 5)
            end
            near(2.55, kick(2.2), "past the 3 s crossing: the end t + hi")
            near(1.15, kick(3.6), "past the 1.5 s crossing")
            assert.are.equal(0, kick(4.8))
        end)

        it("the cast kind unavailable (minor 11): today's timing", function()
            local H, lhv = boot(nil, false, CS)
            local _, kick = timed(H, lhv, 3)
            near(0.75, kick(1), "the guess: start + 2 s")
            assert.are.equal(0, kick(1.8))
            assert.are.equal(0, kick(2.9))
        end)

        it("a new Interrupt Timing watches again with its edge, out of combat", function()
            local H, lhv = boot(nil, nil, CS)
            local function watched()
                for _, h in ipairs(lhv.handles) do
                    if h.cast and not h.released then
                        return h
                    end
                end
            end
            local old = watched()
            assert.are.same({ 0.25, 0.5, 1, 1.5, 3 }, old.edges)
            H.Hekili.Engine.settings.toggles.interrupts.castRemainingThreshold = 1
            H.Hekili:ProvidersChanged()
            assert(headless.cycle(H, H.ctl.now + 0.2))
            assert.are.equal(old, watched(), "in combat the watch stands")
            H.ctl.combat = false
            H.Fire("PLAYER_REGEN_ENABLED")
            assert(headless.cycle(H, H.ctl.now + 0.2))
            local new = watched()
            assert.is_true(old.released)
            assert.are.same({ 0.5, 1, 1, 1.5, 3 }, new.edges)
            H.ctl.combat = true
            H.Fire("PLAYER_REGEN_DISABLED")
            -- a 0.9 s cast: its first band [0.5, 1) has hi at the timing, so the kick is due at once
            local _, kick = timed(H, lhv, 0.9)
            assert.are.equal(0, kick(0.2))
        end)

        -- (L2115) a kick on the GCD is due once the time left is under the player's standard GCD + the timing, so a
        -- rotation press cannot lock it out of the cast's last GCD: Kick at 1.25 s left (the Rogue's 1 s), Pummel at
        -- 1.75 s left (the Warrior's 1.5 s); the band's edges hold that threshold for a class with a kick on the GCD
        describe("a kick on the GCD", function()
            local ROGUE, WARRIOR = CLASSES[1], CLASSES[4]
            local function watched(lhv)
                for _, h in ipairs(lhv.handles) do
                    if h.cast and not h.released then
                        return h
                    end
                end
            end

            it("the band's edges add the kick's GCD + the timing", function()
                local _, lhv = boot(nil, nil, ROGUE)
                assert.are.same({ 0.25, 0.5, 1, 1.25, 1.5, 3 }, watched(lhv).edges)
                _, lhv = boot(nil, nil, WARRIOR)
                assert.are.same({ 0.25, 0.5, 1, 1.5, 1.75, 3 }, watched(lhv).edges)
            end)

            -- the player's standard GCD (1 s Rogue, 1.5 s Warrior) is added only for a class with a kick on the GCD
            it("no kick on the GCD (Counterspell, Feral Charge): the five edges and nothing more", function()
                for _, cls in ipairs({ CS, CLASSES[6] }) do
                    local _, lhv = boot(nil, nil, cls)
                    assert.are.same({ 0.25, 0.5, 1, 1.5, 3 }, watched(lhv).edges, cls[1])
                end
            end)

            it("a new Interrupt Timing moves the kick's edge too, out of combat", function()
                local H, lhv = boot(nil, nil, ROGUE)
                H.Hekili.Engine.settings.toggles.interrupts.castRemainingThreshold = 1
                H.Hekili:ProvidersChanged()
                H.ctl.combat = false
                H.Fire("PLAYER_REGEN_ENABLED")
                assert(headless.cycle(H, H.ctl.now + 0.2))
                assert.are.same({ 0.5, 1, 1, 1.5, 2, 3 }, watched(lhv).edges)
            end)

            -- A 5 s cast's kick `key` sampled every 0.05 s from 0.2 s to 4.8 s: the times by i (dt = i / 20); each
            -- sample shows it and never moves back (no flicker), and once due it stays due.
            local function sampled(cls, key)
                local H, lhv = boot(nil, nil, cls)
                local _, kick = timed(H, lhv, 5, key)
                local at, last = {}, math.huge
                for i = 4, 96 do
                    local got = kick(i / 20)
                    assert.is_true(type(got) == "number", "shown at " .. i / 20)
                    assert.is_true(got <= last + 0.02, "never back at " .. i / 20 .. ": " .. got .. " after " .. last)
                    at[i], last = got, got
                end
                assert.are.equal(0, last)
                return at
            end

            -- the band [3, inf) floors the end at now + 3, the 3 s crossing gives it, then the kick counts down to
            -- its threshold
            for _, c in ipairs({ { WARRIOR, 1.75 }, { ROGUE, 1.25 } }) do
                local cls, due = c[1], c[2]
                it(cls[3] .. " on a 5 s cast is due at " .. due .. " s left, and stays", function()
                    local at = sampled(cls, cls[3])
                    near(3 - due, at[20], "the band [3, inf) at 1 s")
                    near(2 - due, at[60], "past the 3 s crossing, 2 s left")
                    local i = math.floor((5 - due) * 20 + 0.5)
                    near(0.05, at[i - 1], "0.05 s before its threshold")
                    assert.are.equal(0, at[i], "at " .. due .. " s left")
                end)
            end

            -- the case the rule is for: the player's GCD runs through the kick's threshold; the kick still shows at each
            -- sample, due at 1.75 s left, the GCD's end (0.65 s before the cast's) the moment it can be pressed
            it("pummel on a 5 s cast with the player's GCD running: shown, due at 1.75 s left", function()
                local H, lhv = boot(nil, nil, WARRIOR)
                local s, kick = timed(H, lhv, 5, "pummel")
                local last = math.huge
                for i = 4, 63 do
                    if i == 58 then -- 2.9 s in: a 1.5 s GCD to 4.35 s
                        H.ctl.cooldown[H.ns.GCD_SPELL] =
                            { isActive = true, isOnGCD = false, startTime = s + 2.9, duration = 1.5 }
                    end
                    local got = kick(i / 20)
                    assert.is_true(type(got) == "number", "shown at " .. i / 20)
                    assert.is_true(got <= last + 0.02, "never back at " .. i / 20 .. ": " .. got .. " after " .. last)
                    last = got
                end
                local st = H.Hekili.State
                st.reset("Interrupts", true)
                assert.is_true(st.cooldown.global_cooldown.remains > 1, tostring(st.cooldown.global_cooldown.remains))
                near(0.05, kick(3.2), "0.05 s before")
                assert.are.equal(0, kick(3.25))
            end)

            -- the ceiling: a first band whose hi is at or under the kick's threshold says the kick is due now
            it("Kick on a 1 s or 1.4 s cast is due from its first band", function()
                for _, len in ipairs({ 1, 1.4 }) do
                    local H, lhv = boot(nil, nil, ROGUE)
                    local _, kick = timed(H, lhv, len, "kick")
                    assert.are.equal(0, kick(0.2), tostring(len))
                end
            end)

            -- the limit (reported, L2115): a first band above the threshold reads the guess or its floor now + lo, so on
            -- a 3 s cast (band [1.75, 3)) Pummel reads due from about 0.4 s in, the time left still about 2.6 s
            it("Pummel on a 3 s cast: due from its first band [1.75, 3) (the limit)", function()
                local H, lhv = boot(nil, nil, WARRIOR)
                local _, kick = timed(H, lhv, 3, "pummel")
                assert.are.equal(0, kick(0.4))
                assert.are.equal(0, kick(2))
            end)

            it("Counterspell (off the GCD) keeps the timing alone", function()
                local at = sampled(CS, "counterspell")
                near(2.75, at[20], "the band [3, inf) at 1 s")
                near(0.05, at[94], "0.3 s left")
                assert.are.equal(0, at[95])
            end)

            -- (INT-3 review I1, owner 2026-12-01 option b) the cast watch primes for about 10 frames after START (the
            -- fake's 11); until its first band the end is the guess (start + 2 s), under which Pummel reads due from
            -- 0.25 s in at the default timing (at once at 0.5) and the first read takes it back. While the watch primes
            -- the guess's due time is held to 0.5 s after the start, so an update inside the prime never reads ready
            -- before the next one (0.2 s later, the Driver's wait during a target cast), at 60 or 30 fps.
            local function pummelAt(tm)
                return {
                    "Warrior",
                    FURY,
                    "pummel",
                    function(H)
                        H.ctl.power[1] = 60
                        H.Hekili.Engine.settings.toggles.interrupts.castRemainingThreshold = tm
                    end,
                }
            end
            -- the kick's time, which must be at least 0.2 s (the next update's): never ready before it (false: none)
            local function notReady(got, what)
                assert.is_true(type(got) == "number" and got >= 0.2 - 0.01, what .. ": " .. tostring(got))
            end
            -- by fps, the first updates sampled (30 fps: the fake's prime is 0.37 s; an update past 0.3 s is the limit below)
            for _, f in ipairs({ { 60, { 0.05, 0.1, 0.15 } }, { 30, { 0.05, 0.1 } } }) do
                local fps, dts = f[1], f[2]
                for _, tm in ipairs({ 0.25, 0.5 }) do
                    it(
                        "pummel on a 5 s cast through the prime at " .. fps .. " fps, timing " .. tm .. ": no ready",
                        function()
                            for _, dt in ipairs(dts) do
                                local H, lhv = boot(nil, nil, pummelAt(tm), 1 / fps)
                                local _, kick = timed(H, lhv, 5, "pummel")
                                for k = 0, 3 do -- updates 0.2 s apart from dt: inside the prime, then the band [3, inf)
                                    notReady(kick(dt + k * 0.2), dt .. " + " .. k .. " x 0.2")
                                end
                                near(3 - 1.5 - tm, kick(dt + 0.8), "the band [3, inf) at " .. dt + 0.8)
                            end
                        end
                    )
                end
            end

            -- the limit (the cap): under about 33 fps the prime runs past 0.3 s, so an update between then and its end
            -- reads the hold's end (s + 0.5), under 0.2 s ahead; the next update gives the band
            it("pummel on a 5 s cast at 30 fps: an update 0.35 s in reads the hold's end, the next the band", function()
                local H, lhv = boot(nil, nil, WARRIOR, 1 / 30)
                local _, kick = timed(H, lhv, 5, "pummel")
                near(0.15, kick(0.35), "inside the prime: held to s + 0.5")
                near(1.25, kick(0.55), "the band [3, inf)")
            end)

            -- the cost: a cast under about 2 s shows the kick due at the first read, not on the guess inside the prime
            it("pummel on a 1.5 s cast, timing 0.5: held inside the prime, due at the first read", function()
                local H, lhv = boot(nil, nil, pummelAt(0.5))
                local _, kick = timed(H, lhv, 1.5, "pummel")
                notReady(kick(0.05), "inside the prime")
                assert.are.equal(0, kick(0.2), "the first band [1, 1.5)")
            end)

            -- (INT-3 s20 m4) the flag is read live: an update begun in the prime whose frames carry past the first read
            -- publishes the guess's due time (the reset's end is the guess, the flag already down), not the hold
            it("pummel: a reset in the prime read after the first read gives the guess's due time", function()
                local H, lhv = boot(nil, nil, WARRIOR)
                local s, kick = timed(H, lhv, 5, "pummel")
                near(0.45, kick(0.05), "held inside the prime")
                for i = 1, 20 do -- the frames of a long update: the first read lands, no new reset
                    headless.frame(H, s + 0.05 + i / 60)
                end
                local st = H.Hekili.State
                st.this_action = "pummel"
                assert.are.equal(
                    0,
                    st.timeToInterrupt(),
                    "the guess's due (start + 2 s less the GCD and the timing: now), not the hold"
                )
            end)

            -- the cap: a watch whose bars never fire after START holds 0.5 s from the start, then the guess applies
            it("pummel on a cast whose prime never ends: held to 0.5 s from the start, then the guess", function()
                local H, lhv = boot(nil, nil, WARRIOR)
                local _, kick = timed(H, lhv, 5, "pummel")
                lhv.casts.target.from = math.huge -- the bars never fire: the watch primes to the cast's end
                near(0.45, kick(0.05), "held to s + 0.5")
                near(0.05, kick(0.45), "held to s + 0.5")
                assert.are.equal(0, kick(0.55), "past the cap: the guess (start + 2 s), due")
            end)

            -- library off (the cast kind unavailable, as on minor 11; or the bands switched off): the guess at 0.25 s
            -- as today, and a hold read before the switch never carries to the next cast
            it("pummel with the cast kind unavailable: the guess, due 0.25 s in", function()
                local H, lhv = boot(nil, false, WARRIOR)
                local _, kick = timed(H, lhv, 5, "pummel")
                near(0.2, kick(0.05), "the guess: start + 2 s")
                assert.are.equal(0, kick(0.3))
            end)

            -- the bands switched off after a held read: the next cast (its interruptibility from the client's event)
            -- reads the guess, the flag never latched
            it("pummel with the bands switched off after a held read: the next cast's guess, due 0.25 s in", function()
                local H, lhv = boot(nil, nil, WARRIOR)
                local _, kick = timed(H, lhv, 5, "pummel")
                near(0.45, kick(0.05), "held inside the prime")
                H.Hekili.bandOff = true
                H.Hekili:ProvidersChanged()
                H.ctl.combat = false
                H.Fire("PLAYER_REGEN_ENABLED")
                assert(headless.cycle(H, H.ctl.now + 0.2))
                H.ctl.combat = true
                H.Fire("PLAYER_REGEN_DISABLED")
                local s = H.ctl.now
                H.Fire("UNIT_SPELLCAST_START", "target", fake.SECRET, fake.SECRET, 78)
                H.Fire(YES, "target")
                assert(headless.cycle(H, s + 0.05))
                assert.are.same({}, H.errors)
                local r = H.Hekili.Engine.Output.Interrupts.recs[1]
                near(0.2, r and r.actionName == "pummel" and r.time, "the guess: start + 2 s")
            end)
        end)
    end)
end)
