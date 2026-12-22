-- tests/Forever/queue_window_engine_spec.lua (L2363): the walk compares when each of two entries could really be pressed
-- (Engine/Sim/Core.lua queueLead), on a booted Fire Mage with a hand-set two-entry list and the GCD stubbed. An on-GCD pick
-- can be queued (wowsims spell_queueing.go CanQueue) in the last 0.4 s of the GCD or its cooldown once its cost is met, so
-- an off-GCD entry below it displaces it only if it comes ready before that; the same entry above the pick still wins.
-- The width is a constant, not the player's SpellQueueWindow CVar.
local headless = require("Game.harness.headless")
local mw = require("Forever.helpers.mage_world")

local ON, OFF = "fireball", "combustion" -- an on-GCD and an off-GCD ability the Fire build knows

-- Boots with the GCD `left` s from its end (the belief's GCD stubbed), loads `list`, calls `before(H)` if given and
-- runs one cycle; returns the first slot.
local function first(left, list, before)
    local C = mw.Fire
    local H = headless.new({ character = C.character(), pack = C.PACK })
    assert.are.same({}, H.loadErrors)
    H.ctl.inRange.target, H.ctl.level.target = true, 60
    H.Fire("PLAYER_TARGET_CHANGED")
    local t = H.ctl.now + 0.2
    assert(headless.cycle(H, t))
    H.Hekili.DB.profile.packs[C.PACK].lists = { default = list }
    H.Hekili:LoadScripts()
    assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
    H.ns.VirtualState.GcdInfo = function(now)
        return now - (1.5 - left), 1.5
    end
    if before then
        before(H, t + 0.2)
    end
    assert(headless.cycle(H, t + 0.2))
    assert.are.same({}, H.errors)
    local slot = H.Hekili.Engine.Output.Primary.recs[1]
    assert.is_table(slot)
    return slot
end

local BELOW = { { enabled = true, action = ON }, { enabled = true, action = OFF, use_off_gcd = 1 } }
local ABOVE = { { enabled = true, action = OFF, use_off_gcd = 1 }, { enabled = true, action = ON } }

describe("an off-GCD entry below an on-GCD pick (L2363)", function()
    it("keeps an on-GCD pick 0.3 s from ready over a ready off-GCD entry below it", function()
        local slot = first(0.3, BELOW)
        assert.are.equal(ON, slot.actionName)
        assert.is_true(slot.wait > 0.25 and slot.wait < 0.35, slot.wait)
    end)

    it("lets the same off-GCD entry win from above the pick", function()
        local slot = first(0.3, ABOVE)
        assert.are.equal(OFF, slot.actionName)
        assert.are.equal(0, slot.wait)
    end)

    it("lets the ready off-GCD entry below displace a pick 0.5 s from ready, as before", function()
        local slot = first(0.5, BELOW)
        assert.are.equal(OFF, slot.actionName)
        assert.are.equal(0, slot.wait)
    end)

    it("holds at the constant width, not the player's SpellQueueWindow (100 ms)", function()
        local slot = first(0.3, BELOW, function(H)
            H.Fire("CVAR_UPDATE", "SpellQueueWindow", "100")
            assert.are.equal(0.1, H.ns.SpellQueueWindow())
        end)
        assert.are.equal(ON, slot.actionName)
    end)

    -- The width is the gap between the two: a pick 0.9 s away holds over an entry below it that comes
    -- ready 0.6 s away (its cooldown, not a condition), as the two count down together
    it("keeps a pick 0.9 s away over an off-GCD entry below it ready 0.6 s away", function()
        local slot = first(0.9, BELOW, function(H, now)
            local id = H.Hekili.Class.abilities[OFF].id
            H.ctl.cooldown[id] = { isActive = true, isOnGCD = false, startTime = now - 179.4, duration = 180 }
            H.Fire("SPELL_UPDATE_COOLDOWN")
        end)
        assert.are.equal(ON, slot.actionName)
        assert.is_true(slot.wait > 0.85 and slot.wait < 0.95, slot.wait)
    end)

    it("lets that entry through when it comes ready more than 0.4 s before the pick", function()
        local slot = first(1.2, BELOW, function(H, now)
            local id = H.Hekili.Class.abilities[OFF].id
            H.ctl.cooldown[id] = { isActive = true, isOnGCD = false, startTime = now - 179.4, duration = 180 }
            H.Fire("SPELL_UPDATE_COOLDOWN")
        end)
        assert.are.equal(OFF, slot.actionName)
        assert.is_true(slot.wait > 0.55 and slot.wait < 0.65, slot.wait)
    end)

    -- wowsims queues only a spell whose cost is met (spell_queueing.go CanQueue: meetsCost): a pick that waits on its
    -- resource, not the GCD, is not held over the ready entry below it
    it("lets a ready off-GCD entry below displace a pick 0.3 s from its cost", function()
        local slot = first(0, BELOW, function(H)
            local lo = H.Hekili.State.action[ON].cost - 12 -- 12 mana short at 38 a second: 0.32 s, the floor's wait
            local power = { est = lo, lo = lo, hi = lo, top = lo, conf = 1 }
            local regen = { est = 38, lo = 38, hi = 38, conf = 1 }
            H.ns.VirtualState.Power = function()
                return power
            end
            H.ns.VirtualState.Regen = function()
                return regen
            end
        end)
        assert.are.equal(OFF, slot.actionName)
        assert.are.equal(0, slot.wait)
    end)

    -- The same pick with its cost met only inside the GCD's last 0.4 s is queued from there, not from 0.4 s before
    for met, shows in pairs({ [0.4] = ON, [0.75] = OFF }) do
        it("holds a pick 0.9 s away from where its cost is met, " .. met .. " s from now", function()
            local slot = first(0.9, BELOW, function(H, now)
                local id = H.Hekili.Class.abilities[OFF].id
                H.ctl.cooldown[id] = { isActive = true, isOnGCD = false, startTime = now - 179.4, duration = 180 }
                H.Fire("SPELL_UPDATE_COOLDOWN")
                local S = H.Hekili.State
                rawset(S, "TimeToResource", function()
                    return math.max(0, now + met - S.query_time)
                end)
            end)
            assert.are.equal(shows, slot.actionName)
        end)
    end

    it("does not hold a pick that waits on its own condition, 0.3 s from now", function()
        local list = { { enabled = true, action = ON, criteria = "cooldown.fire_blast.remains<=0" }, BELOW[2] }
        local function blast(H, now)
            local id = H.ns.VirtualState.KnownID(H.Hekili.Class.abilities.fire_blast.id) -- the known rank
            H.ctl.cooldown[id] = { isActive = true, isOnGCD = false, startTime = now - 7.7, duration = 8 }
            H.Fire("SPELL_UPDATE_COOLDOWN")
        end
        local alone = first(0, { list[1] }, blast)
        assert.are.equal(ON, alone.actionName)
        assert.is_true(alone.wait > 0.25 and alone.wait < 0.35, alone.wait)
        assert.are.equal(OFF, first(0, list, blast).actionName)
    end)
end)
