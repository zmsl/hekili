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

-- A Fury Warrior, every cost met: a pick on the GCD with a cooldown, an entry off the GCD below it
describe("an off-GCD entry below a pick that can be queued: what it may wait for (L2363)", function()
    local fury = require("Forever.helpers.fury_gate")
    local BT, ROAR, SUNDER = "bloodthirst", "bloodrage", "sunder_armor"

    local function line(action, more)
        local e = { enabled = true, action = action }
        for k, v in pairs(more or {}) do
            e[k] = v
        end
        return e
    end
    local OFFGCD = line(ROAR, { use_off_gcd = 1 })

    -- `cd`: seconds left of each key's cooldown; `gcd`: of the GCD; `before(H, now)` as above. Returns the first slot, H
    local function walk(lists, cd, gcd, before)
        local C = fury.content(60)
        local H = headless.new({ character = C.character(), pack = C.PACK })
        assert.are.same({}, H.loadErrors)
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        local t = H.ctl.now + 0.2
        assert(headless.cycle(H, t))
        H.Hekili.DB.profile.packs[C.PACK].lists = lists.default and lists or { default = lists }
        H.Hekili:LoadScripts()
        H.Hekili:UpdateDisplayVisibility()
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        rawset(H.Hekili.State, "TimeToResource", function()
            return 0
        end)
        for key, left in pairs(cd or {}) do
            local id = H.ns.VirtualState.KnownID(H.Hekili.Class.abilities[key].id)
            H.ctl.cooldown[id] = { isActive = true, isOnGCD = false, startTime = t + 0.2 + left - 60, duration = 60 }
        end
        H.Fire("SPELL_UPDATE_COOLDOWN")
        if gcd then
            H.ns.VirtualState.GcdInfo = function(now)
                return now - (1.5 - gcd), 1.5
            end
        end
        if before then
            before(H, t + 0.2)
        end
        assert(headless.cycle(H, t + 0.2))
        assert.are.same({}, H.errors)
        return H.Hekili.Engine.Output.Primary.recs[1], H
    end

    local function shown(slot, action, wait)
        assert.are.equal(action, slot.actionName)
        assert.is_true(math.abs(slot.time - wait) < 0.015, action .. " at " .. slot.time)
    end

    -- Not as wowsims, which queues the pick (gaps.md, the 400 ms row): pinned until the full rule can go in
    it("a ready entry on the GCD still takes the place of a pick 0.3 s from ready", function()
        shown(walk({ line(BT), line(SUNDER) }, { [BT] = 0.3 }), SUNDER, 0)
    end)

    it("a list and a variable below it are still read", function()
        local read = {}
        local slot = walk(
            {
                default = { line(BT), line("call_action_list", { list_name = "low" }), OFFGCD },
                low = { line("variable", { var_name = "low_read", value = "7" }) },
            },
            { [BT] = 0.3 },
            nil,
            function(H)
                local S = H.Hekili.State
                local register = S.RegisterVariable
                rawset(S, "RegisterVariable", function(self, key, ...)
                    read[key] = read[key] or self.offset == 0 -- by the first icon's walk
                    return register(self, key, ...)
                end)
            end
        )
        shown(slot, BT, 0.3)
        assert.is_true(read.low_read)
    end)

    -- The entry below is ready 0.6 s from now by its condition, the pick at 0.9 s: the recheck stops at the queue's start
    it("an entry below whose condition turns true inside the pick's last 0.4 s waits", function()
        local below = line(ROAR, { use_off_gcd = 1, criteria = "cooldown.whirlwind.remains<=0" })
        shown(walk({ line(BT), below }, { [BT] = 0.9, whirlwind = 0.6 }), BT, 0.9)
        shown(walk({ line(BT), below }, { [BT] = 0.9, whirlwind = 0.4 }), ROAR, 0.4)
    end)

    -- What CanQueue does not wait for: the spell's own ready rules, auras and the priority's timers must be over first
    describe("a wait wowsims cannot queue over gets no lead:", function()
        local function rule(key, value)
            return function(H)
                rawset(H.Hekili.Class.abilities[BT], key, value)
            end
        end
        for key, value in pairs({ readyTime = 0.3, timeToReady = 0.3 }) do
            it(key, function()
                shown(walk({ line(BT), OFFGCD }, nil, nil, rule(key, value)), ROAR, 0)
            end)
        end

        it("nobuff", function()
            shown(
                walk({ line(BT), OFFGCD }, nil, nil, function(H, now)
                    rawset(H.Hekili.Class.abilities[BT], "nobuff", "bloodrage")
                    local b = H.Hekili.State.buff.bloodrage
                    rawset(b, "remains", 0.3)
                end),
                ROAR,
                0
            )
        end)

        it("line_cd", function()
            shown(
                walk({ line(BT, { line_cd = "6" }), OFFGCD }, nil, nil, function(H, now)
                    H.Hekili.State.combat = now - 60
                    rawset(H.Hekili.Class.abilities[BT], "lastCast", now - 5.7)
                end),
                ROAR,
                0
            )
        end)

        it("one that ends 0.1 s before the cooldown leaves that 0.1 s", function()
            local over = rule("timeToReady", 0.25)
            shown(walk({ line(BT), OFFGCD }, { [BT] = 0.35 }, nil, over), ROAR, 0)
            shown(walk({ line(BT), OFFGCD }, { [BT] = 0.35, [ROAR] = 0.27 }, nil, over), BT, 0.35)
        end)
    end)

    -- sync= judges the other spell inside the same call: the pick's own marks must survive it
    it("keeps when the pick's own cost is met with sync=", function()
        local function cost(H, now)
            rawset(H.Hekili.State, "TimeToResource", function(_, _, amount)
                return amount < 30 and 0 or math.max(0, now + 0.8 - H.Hekili.State.query_time)
            end)
        end
        local list = { line(BT, { sync = SUNDER }), OFFGCD }
        shown(walk(list, { [BT] = 0.9, [ROAR] = 0.6 }, nil, cost), ROAR, 0.6)
    end)
end)
