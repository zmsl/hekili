-- tests/Forever/queue_window_engine_spec.lua (L2363): the walk compares when each of two entries could really be pressed
-- (Engine/Sim/Core.lua queueLead), on a booted Fire Mage and Fury Warrior with hand-set lists and the GCD stubbed. A pick
-- can be queued (wowsims spell_queueing.go CanQueue) in the last 0.4 s of the GCD or its cooldown once its cost is met, so
-- an entry below it, on or off the GCD, displaces it only if it comes ready before that; one above it still wins.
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

-- A Fury Warrior, every cost met: three real entries, on the GCD with a cooldown, off the GCD, on the GCD without one
describe("the entries below a pick that can be queued (L2363, TIMING-130 round 3)", function()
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
        H.Hekili.Engine.Output.Primary.count = 0 -- the priority's own icons, shown above, are gone
        assert(headless.cycle(H, t + 0.2))
        assert.are.same({}, H.errors)
        return H.Hekili.Engine.Output.Primary.recs[1], H
    end

    local function shown(slot, action, wait)
        assert.are.equal(action, slot.actionName)
        assert.is_true(math.abs(slot.time - wait) < 0.015, action .. " at " .. slot.time)
    end

    for _, left in ipairs({ 0.15, 0.25, 0.3, 0.39 }) do
        it("neither the off-GCD entry nor the filler takes the place of a pick " .. left .. " s from ready", function()
            shown(walk({ line(BT), OFFGCD, line(SUNDER) }, { [BT] = left }), BT, left)
        end)

        it("a filler on the GCD does not either, " .. left .. " s from ready", function()
            shown(walk({ line(BT), line(SUNDER) }, { [BT] = left }), BT, left)
        end)
    end

    it("the ready entries below show, in their order, before the last 0.4 s", function()
        shown(walk({ line(BT), OFFGCD, line(SUNDER) }, { [BT] = 0.45 }), ROAR, 0)
        shown(walk({ line(BT), line(SUNDER) }, { [BT] = 0.45 }), SUNDER, 0)
    end)

    it("holds with the GCD running too: it ends at 0.3 s, the pick's cooldown at 0.38 s", function()
        shown(walk({ line(BT), OFFGCD, line(SUNDER) }, { [BT] = 0.38 }, 0.3), BT, 0.38)
    end)

    -- CanQueue's cooldown clause has no GCD test, so a spell off the GCD is queued in its cooldown's last 0.4 s too
    it("holds for a pick off the GCD in its cooldown's last 0.4 s", function()
        shown(walk({ OFFGCD, line(SUNDER) }, { [ROAR] = 0.3 }), ROAR, 0.3)
        shown(walk({ OFFGCD, line(SUNDER) }, { [ROAR] = 0.45 }), SUNDER, 0)
    end)

    -- wowsims casts a ready entry at once, so none is still there when the pick's last 0.4 s begin; a player who has not
    -- pressed it yet keeps it, as before, until the walk stops at the pick (0.2 s, EARLY_EXIT)
    it(
        "an entry already shown ready keeps its place until 0.2 s before the pick; one shown in the wait does not",
        function()
            for _, below in ipairs({ OFFGCD, line(SUNDER) }) do
                local slot, H = walk({ line(BT), below }, { [BT] = 0.5 })
                shown(slot, below.action, 0)
                local out, now = H.Hekili.Engine.Output.Primary, H.ctl.now
                assert(headless.cycle(H, now + 0.2))
                shown(out.recs[1], below.action, 0)
                assert(headless.cycle(H, now + 0.4))
                shown(out.recs[1], BT, 0.1)
            end
            local slot, H = walk({ line(BT), OFFGCD }, { [BT] = 0.5, [ROAR] = 0.15 })
            shown(slot, BT, 0.5)
            assert(headless.cycle(H, H.ctl.now + 0.2))
            shown(H.Hekili.Engine.Output.Primary.recs[1], BT, 0.3)
        end
    )

    -- What the pin never queues off the GCD: the ready entry below goes first
    describe("a pick off the GCD that wowsims does not queue gets no lead:", function()
        it("a next-swing strike: its press asks for the cooldown and the cost now (heroic_strike_cleave.go)", function()
            local strike = line("heroic_strike", { use_off_gcd = 1 })
            shown(walk({ strike, line(SUNDER) }, { heroic_strike = 0.3 }), SUNDER, 0)
        end)

        it("a racial: wowsims casts it on its own, once it is ready (major_cooldown.go getFirstReadyMCD)", function()
            local racial = line("blood_fury", { use_off_gcd = 1 })
            shown(walk({ racial, line(SUNDER) }, { blood_fury = 0.3 }), SUNDER, 0)
        end)

        it("an item: the same", function()
            local EYE = 13968 -- a worn trinket, 0.3 s of its cooldown left
            local function worn(H, now)
                rawset(H.Hekili.State.equipped, EYE, true)
                H.ctl.itemUsable[EYE], H.ctl.itemCooldown[EYE] = true, { now - 299.7, 300 }
                H.Hekili:FireToggle("cooldowns", "on")
            end
            local trinket = line("eye_of_the_beast", { use_off_gcd = 1 })
            shown(walk({ trinket }, nil, nil, worn), "eye_of_the_beast", 0.3)
            shown(walk({ trinket, line(SUNDER) }, nil, nil, worn), SUNDER, 0)
        end)

        -- A Fireball with 0.4 s left holds the rotation, Combustion is ready `left` s from now (spell_queueing.go waitsForCastEnd)
        for _, c in ipairs({ { 0.7, 0.1, ON, 0.4 }, { 0.7, 0.6, OFF, 0.7 } }) do
            it(("one under a cast 0.4 s from its end, the GCD's at %.1f s"):format(c[2]), function()
                local slot = first(c[2], ABOVE, function(H, now)
                    H.ctl.casting = { (now - 1) * 1000, (now + 0.4) * 1000 }
                    H.Fire(
                        "UNIT_SPELLCAST_START",
                        "player",
                        "cast-1",
                        H.ns.VirtualState.KnownID(H.Hekili.Class.abilities[ON].id)
                    )
                    local id = H.Hekili.Class.abilities[OFF].id
                    H.ctl.cooldown[id] =
                        { isActive = true, isOnGCD = false, startTime = now + c[1] - 180, duration = 180 }
                    H.Fire("SPELL_UPDATE_COOLDOWN")
                end)
                shown(slot, c[3], c[4])
            end)
        end
    end)

    it("a wait line below it does not hold the pick back", function()
        shown(walk({ line(BT), line("wait", { sec = "0.8" }), line(SUNDER) }, { [BT] = 0.3 }), BT, 0.3)
    end)

    it("a list and a variable below it are still read", function()
        local read = {}
        local slot = walk(
            {
                default = { line(BT), line("call_action_list", { list_name = "low" }), line(SUNDER) },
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
        local below = line(SUNDER, { criteria = "cooldown.whirlwind.remains<=0" })
        shown(walk({ line(BT), below }, { [BT] = 0.9, whirlwind = 0.6 }), BT, 0.9)
        shown(walk({ line(BT), below }, { [BT] = 0.9, whirlwind = 0.4 }), SUNDER, 0.4)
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
                shown(walk({ line(BT), OFFGCD, line(SUNDER) }, nil, nil, rule(key, value)), ROAR, 0)
                shown(walk({ line(BT), line(SUNDER) }, nil, nil, rule(key, value)), SUNDER, 0)
            end)
        end

        it("nobuff", function()
            shown(
                walk({ line(BT), line(SUNDER) }, nil, nil, function(H, now)
                    rawset(H.Hekili.Class.abilities[BT], "nobuff", "bloodrage")
                    local b = H.Hekili.State.buff.bloodrage
                    rawset(b, "remains", 0.3)
                end),
                SUNDER,
                0
            )
        end)

        it("line_cd", function()
            shown(
                walk({ line(BT, { line_cd = "6" }), line(SUNDER) }, nil, nil, function(H, now)
                    H.Hekili.State.combat = now - 60
                    rawset(H.Hekili.Class.abilities[BT], "lastCast", now - 5.7)
                end),
                SUNDER,
                0
            )
        end)

        it("one that ends 0.1 s before the cooldown leaves that 0.1 s", function()
            local over = rule("timeToReady", 0.25)
            shown(walk({ line(BT), line(SUNDER) }, { [BT] = 0.35 }, nil, over), SUNDER, 0)
            shown(walk({ line(BT), line(SUNDER) }, { [BT] = 0.35, [SUNDER] = 0.27 }, nil, over), BT, 0.35)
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
