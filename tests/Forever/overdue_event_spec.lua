-- tests/Forever/overdue_event_spec.lua (lane OVERDUE, VTRACE part 2 row 1): an event the update's loop finds already
-- past (event.time < now + offset: the client's cast finish or channel tick still in the real queue, up to 0.2 s past
-- its time) is handled as having happened at its own time, never in the future (Core.lua's overdue branch handled it
-- |t| after now, 2|t| after its own time: an aura it applied read down at now, its stacks priced at none). Resources
-- are held as of now, so the spend lands on now's pool: no regen re-added over the overdue gap.
local headless = require("Game.harness.headless")

local DUE = 0.1 -- the in-flight cast's finish this far in the past (the client's success not yet seen)

local function boot()
    local C = require("Forever.helpers.mage_world").Arcane
    local H = headless.new({ character = C.character(), pack = C.PACK })
    assert.are.same({}, H.loadErrors)
    return H, H.Hekili.State, H.Hekili.Class.abilities
end

-- the pool at now (offset 0, no delay), whatever the loop's offset is
local function poolAtNow(st)
    local o, d = st.offset, st.delay
    st.offset, st.delay = 0, 0
    local m = st.mana
    local v = { m.current, m.lo, m.hi }
    st.offset, st.delay = o, d
    return v
end

-- an Arcane Blast finish DUE s overdue (with `entry` as the pool's only regen-model entry when given): its spend moves
-- the estimate, the floor and the ceiling at now by its cost, no more, no less
local function overdueSpend(H, st, entry)
    local now = H.ctl.now
    local due = now - DUE
    if entry then
        rawset(st.mana, "regenModel", { probe = entry })
    end
    local spend, pre, post = H.ns.spendResources, nil, nil
    H.ns.spendResources = function(key, ...)
        if key == "arcane_blast" and not pre then
            pre = poolAtNow(st)
            pre.cost = st.action.arcane_blast.cost -- the price at the event (no charge yet)
            spend(key, ...)
            post = poolAtNow(st)
            return
        end
        return spend(key, ...)
    end
    st:QueueEvent("arcane_blast", due - 1.5, due, "CAST_FINISH", nil, true)
    assert(headless.cycle(H, now))
    H.ns.spendResources = spend
    assert.are.same({}, H.errors)
    assert.is_table(post, "the overdue finish paid nothing")
    assert.is_true(pre.cost > 0, "a free cast tests nothing")
    for i = 1, 3 do
        local moved = pre[i] - post[i]
        assert.is_true(
            math.abs(moved - pre.cost) < 1e-6,
            ("stream %d moved %.3f, cost %.3f"):format(i, moved, pre.cost)
        )
    end
end

describe("an overdue event in the update's event loop", function()
    it("applies an in-flight cast's finish at its own time: its stack up at now, not |t| ahead", function()
        local H, st, ab = boot()
        local now = H.ctl.now
        local due = now - DUE
        local seen
        local handler = ab.arcane_blast.handler
        ab.arcane_blast.handler = function(...)
            handler(...)
            local b = st.buff.arcane_blast
            seen = seen or { q = st.query_time, applied = b.applied, count = b.count }
        end
        st:QueueEvent("arcane_blast", due - 1.5, due, "CAST_FINISH", nil, true) -- the client's start, no success yet
        assert(headless.cycle(H, now))
        assert.are.same({}, H.errors)
        assert.is_table(seen, "the overdue finish was not handled")
        assert.is_true(math.abs(seen.q - due) < 1e-6, ("handled at %.3f, due %.3f"):format(seen.q, due))
        assert.is_true(math.abs(seen.applied - due) < 1e-6, ("applied %.3f, due %.3f"):format(seen.applied, due))
        assert.are.equal(1, seen.count)
    end)

    -- #pin: green on the base too (the future-handled spend anchored its forecast after now); handled at its own time
    -- it re-added the gap's regen until the forecast's anchor was held at now (State.lua forecastResources)
    it("pays its cost on now's pool: no regen re-added over the overdue gap #pin", function()
        local H, st = boot()
        assert.is_true(st.mana.regen > 0, "no regen tests nothing")
        overdueSpend(H, st)
    end)

    -- a regen entry's tick that fell between the event's time and now is in now's pool already: the forecast books it
    -- once (red before: each entry's last() read the negative offset, the tick came again on top of now's pool)
    it("books a regen entry's tick inside the overdue gap once", function()
        local H, st = boot()
        local app = H.ctl.now - 0.05 - 10 -- applied 10 s before a tick 0.05 s ago (after the event's time)
        overdueSpend(H, st, {
            resource = "mana",
            last = function()
                return app + math.floor(st.query_time - app)
            end,
            interval = 1,
            value = 100,
        })
    end)

    -- the core taken entry's shape (Regen.lua: now + floor(offset)): any negative offset read a tick due at now
    it("books no tick for an entry anchored at now + floor(offset) while the event is overdue", function()
        local H, st = boot()
        overdueSpend(H, st, {
            resource = "mana",
            last = function()
                return st.now + math.floor(st.offset)
            end,
            interval = 1,
            value = 100,
        })
    end)

    -- the sibling path (state.advance handles every event at its own time) shares the pool's anchor
    it("pays an overdue cost on now's pool through state.advance too", function()
        local H, st = boot()
        local now = H.ctl.now
        assert(headless.cycle(H, now)) -- the boot's pool read
        st.reset("Primary", true)
        local pre = poolAtNow(st)
        pre.cost = st.action.arcane_blast.cost
        st:QueueEvent("arcane_blast", now - DUE - 1.5, now - DUE, "CAST_FINISH")
        st.advance(0)
        local post = poolAtNow(st)
        assert.are.same({}, H.errors)
        assert.is_true(pre.cost > 0 and st.mana.regen > 0, "a free cast or no regen tests nothing")
        for i = 1, 3 do
            local moved = pre[i] - post[i]
            assert.is_true(
                math.abs(moved - pre.cost) < 1e-6,
                ("stream %d moved %.3f, cost %.3f"):format(i, moved, pre.cost)
            )
        end
    end)

    it("runs an overdue channel tick at its own time", function()
        local H, st, ab = boot()
        local now = H.ctl.now
        local due = now - 0.15
        local ticks = {}
        ab.arcane_missiles.tick = function()
            ticks[#ticks + 1] = st.query_time
        end
        st:QueueEvent("arcane_missiles", due - 1, due, "CHANNEL_TICK", nil, true)
        assert(headless.cycle(H, now))
        assert.are.same({}, H.errors)
        assert.are.equal(1, #ticks)
        assert.is_true(math.abs(ticks[1] - due) < 1e-6, ("ticked at %.3f, due %.3f"):format(ticks[1], due))
    end)
end)
