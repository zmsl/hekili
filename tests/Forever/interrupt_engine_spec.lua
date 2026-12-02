-- tests/Forever/interrupt_engine_spec.lua (INT-0, L1805): the target cast's interruptibility from the facade through
-- debuff.casting.v2 to state.timeToInterrupt, the readyTime of every interrupt ability. Unknown reads 3600 (no
-- interrupt), as does known not; known yes reads the cast's time.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")
local DW = require("Forever.helpers.druid_loop_world")
local fake = require("Game.State.helpers.fake_api")

-- timeToInterrupt after a target cast (or channel) start and an optional interruptible event.
local function tti(event, channel)
    local H = headless.new({ character = ww.character(), pack = ww.PACK })
    local st, VI = H.Hekili.State, H.ns.VirtualStateInternal
    H.ctl.now = 1100 -- the harness clock starts at 1000: an earlier event sits behind the boot rows and never folds
    assert(headless.cycle(H, 1100))
    H.Fire(channel and "UNIT_SPELLCAST_CHANNEL_START" or "UNIT_SPELLCAST_START", "target", fake.SECRET, fake.SECRET, 77)
    if event then
        H.Fire(event, "target")
    end
    assert(headless.cycle(H, 1100.2))
    VI.Sources.Flush() -- the update alone does not fold the staged cast
    VI.Fold(1100.2, false)
    st.reset("Primary", true)
    return st.timeToInterrupt()
end

describe("timeToInterrupt on a target cast", function()
    for _, channel in ipairs({ false, true }) do
        local what = channel and "channel" or "cast"
        it("reads 3600 on an unknown or uninterruptible " .. what .. ", its time on an interruptible one", function()
            assert.are.equal(3600, tti(nil, channel), what .. " unknown")
            assert.is_true(tti("UNIT_SPELLCAST_INTERRUPTIBLE", channel) < 3600, what .. " interruptible")
            assert.are.equal(3600, tti("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", channel), what .. " not interruptible")
        end)
    end
end)

-- (L2115, owner 2026-12-01) a kick that triggers the GCD is due once the time left is under the player's STANDARD GCD
-- (the one a rotation ability triggers for the spec and form, as the engine computes it; not the kick's own) + the
-- Interrupt Timing; a kick off the GCD keeps the timing alone, a wait none.
describe("timeToInterrupt by the player's standard GCD", function()
    -- `character` / `pack` booted with an interruptible target cast 0.2 s old (the 2 s guess: 1.8 s left); returns the
    -- state and the class's abilities.
    local function boot(character, pack)
        local H = headless.new({ character = character, pack = pack })
        assert.are.same({}, H.loadErrors)
        local st, VI = H.Hekili.State, H.ns.VirtualStateInternal
        H.ctl.now = 1100
        assert(headless.cycle(H, 1100))
        H.Fire("UNIT_SPELLCAST_START", "target", fake.SECRET, fake.SECRET, 77)
        H.Fire("UNIT_SPELLCAST_INTERRUPTIBLE", "target")
        assert(headless.cycle(H, 1100.2))
        VI.Sources.Flush()
        VI.Fold(1100.2, false)
        st.reset("Primary", true)
        return st, H.Hekili.Class.abilities
    end
    local function at(st, key)
        st.this_action = key
        return st.timeToInterrupt()
    end

    it("Warrior: Pummel 1.5 s earlier, also were it declared a 1 s GCD; off the GCD the timing alone", function()
        local st, ab = boot(ww.character(), ww.PACK)
        local bare = at(st, "wait")
        assert.are.near(1.55, bare, 1e-9) -- the guess's 1.8 s left less the timing
        assert.are.near(bare - 1.5, at(st, "pummel"), 1e-9)
        ab.pummel.gcd = "totem" -- its own GCD 1 s: the player's standard GCD (1.5 s) still sets the threshold
        assert.are.near(1, st.gcd.execute, 1e-9)
        assert.are.near(bare - 1.5, at(st, "pummel"), 1e-9)
        ab.pummel.gcd = "off"
        assert.are.near(bare, at(st, "pummel"), 1e-9)
    end)

    it("Druid: Feral Charge as declared (off) the timing alone; on the GCD the form's (Bear 1.5 s, Cat 1 s)", function()
        for _, c in ipairs({ { "bear_form", 1.5 }, { "cat_form", 1 } }) do
            local ch = DW.Guardian.character()
            ch.form = DW.FORM[c[1]]
            local st, ab = boot(ch, DW.Guardian.PACK)
            assert.is_true(st.buff[c[1]].up, c[1])
            local bare = at(st, "wait")
            assert.are.near(1.55, bare, 1e-9, c[1])
            assert.are.near(bare, at(st, "feral_charge_interrupt"), 1e-9, c[1] .. ": declared off the GCD")
            ab.feral_charge_interrupt.gcd = "spell" -- its own 1.5 s in either form
            assert.are.near(bare - c[2], at(st, "feral_charge_interrupt"), 1e-9, c[1] .. ": on the GCD")
        end
    end)
end)

-- target.casting (L1807): a target cast the client said can be interrupted; unknown and known-not read false.
describe("target.casting", function()
    local function casting(event, channel)
        local H = headless.new({ character = ww.character(), pack = ww.PACK })
        local st = H.Hekili.State
        H.ctl.now = 1100
        assert(headless.cycle(H, 1100))
        if channel ~= nil then
            local e = channel and "UNIT_SPELLCAST_CHANNEL_START" or "UNIT_SPELLCAST_START"
            H.Fire(e, "target", fake.SECRET, fake.SECRET, 77)
        end
        if event then
            H.Fire(event, "target")
        end
        assert(headless.cycle(H, 1100.2)) -- the update alone folds the staged cast
        st.reset("Primary", true)
        return st.target.casting
    end

    it("reads false with no cast", function()
        assert.is_false(casting(nil, nil))
    end)
    for _, channel in ipairs({ false, true }) do
        local what = channel and "channel" or "cast"
        it("reads true only on a known-interruptible " .. what, function()
            assert.is_false(casting(nil, channel), what .. " unknown")
            assert.is_true(casting("UNIT_SPELLCAST_INTERRUPTIBLE", channel), what .. " interruptible")
            assert.is_false(casting("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", channel), what .. " not interruptible")
        end)
    end
end)

-- L1683 (owner-approved restore of upstream 10ead7837): each fact about the target's cast asks for an update at once.
describe("the target's cast events", function()
    local EVENTS = {
        "UNIT_SPELLCAST_START",
        "UNIT_SPELLCAST_CHANNEL_START",
        "UNIT_SPELLCAST_STOP",
        "UNIT_SPELLCAST_CHANNEL_STOP",
        "UNIT_SPELLCAST_INTERRUPTED",
        "UNIT_SPELLCAST_FAILED",
        "UNIT_SPELLCAST_SUCCEEDED",
        "UNIT_SPELLCAST_INTERRUPTIBLE",
        "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
    }
    it("each force an update", function()
        local H = headless.new({ character = ww.character(), pack = ww.PACK })
        local engine = H.ns.EngineFrame
        H.ctl.now = 1100
        assert(headless.cycle(H, 1100))
        for _, e in ipairs(EVENTS) do
            engine.criticalUpdate = false
            H.Fire(e, "target", fake.SECRET, fake.SECRET, 77)
            assert.is_true(engine.criticalUpdate, e)
        end
    end)
end)
