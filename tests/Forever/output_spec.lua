-- tests/Forever/output_spec.lua (restructure plan, Task 3): the engine output, src/Hekili/Engine/Output.lua. Pure
-- Begin/Publish/Subscribe/Annotate on the file alone, then stock Hekili headless as Arms: a build suspended at every
-- yield never shows a half-built set, a snapshot during a suspended build drops the stale thread (R1), and the status
-- record bumps on a combat flip only.
local alloc = require("Game.State.helpers.alloc")
local fake = require("Game.State.helpers.fake_api")
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

-- The belief's fact counter as the pure Output reads it (Facade.FactCount, lane R14): FACTS.n, bumped by fact().
local FACTS = { n = 0 }
local function fact()
    FACTS.n = FACTS.n + 1
end

-- A fresh Output.lua: returns Hekili.Engine (public) and ns.Output (private).
local function load()
    local env = setmetatable({ Hekili = { Engine = {} } }, { __index = _G })
    local f = assert(loadfile("src/Hekili/Engine/Output.lua"))
    setfenv(f, env)
    local ns = { READY = 0.05, UPDATE_INTERVAL = 0.2 } -- Engine/Sim/Constants.lua's, which loads first in game
    ns.Facade = { -- Game/API/Facade.lua's, which loads first in game
        FactCount = function()
            return FACTS.n
        end,
    }
    f("Hekili", ns)
    return env.Hekili.Engine, ns.Output
end

-- One build of `n` records into `name`, published.
local function build(Out, name, n)
    local s = Out.Begin(name)
    for i = 1, n do
        s[i].actionName, s[i].time = "a" .. i, i
    end
    Out.Publish(name, n)
end

describe("Engine.Output (pure)", function()
    local Engine, Out
    before_each(function()
        Engine, Out = load()
    end)

    it(
        "keeps the functions on ns.Output, off the public display table, with every display and the status record",
        function()
            for _, name in ipairs({ "Interrupts", "Defensives", "Cooldowns", "Primary", "AOE", "status" }) do
                assert.is_table(Out[name], name)
                assert.are.equal(Engine.Output[name], Out[name], name)
                assert.are.equal(0, Out[name].version)
            end
            for _, fn in ipairs({ "Begin", "Publish", "Wanted", "Annotate", "Unannotate" }) do
                assert.is_function(Out[fn], fn)
                assert.is_nil(Engine.Output[fn], fn)
            end
            assert.is_nil(Engine.Publish)
            assert.is_nil(Engine.Begin)
        end
    )

    it(
        "Begin hands out scratch (not recs) cleared of its scalars; Publish swaps them and bumps version and count",
        function()
            local o = Out.Primary
            local recs, scratch = o.recs, o.scratch
            scratch[2].stale, scratch[2].belief.lo = 1, 1
            local res = scratch[2].resources
            assert.are.equal(scratch, Out.Begin("Primary"))
            assert.is_nil(scratch[2].stale)
            assert.is_nil(scratch[2].belief.lo)
            assert.are.equal(res, scratch[2].resources)
            scratch[1].actionName = "x"
            Out.Publish("Primary", 1)
            assert.are.equal(scratch, o.recs)
            assert.are.equal(recs, o.scratch)
            assert.are.equal(1, o.version)
            assert.are.equal(1, o.count)
            assert.are.equal("x", o.recs[1].actionName)
            build(Out, "Primary", 0)
            assert.are.equal(2, o.version)
            assert.are.equal(0, o.count)
            assert.are.equal(recs, o.recs)
        end
    )

    it("calls subscribers in order with (name, version, output); Wanted counts only non-passive ones", function()
        local seen = {}
        local function mk(tag)
            return function(name, version, o)
                seen[#seen + 1] = tag .. name .. version .. tostring(o == Out.AOE)
            end
        end
        local a, b, c = mk("a"), mk("b"), mk("c")
        assert.is_false(Out.Wanted("AOE"))
        Engine.Subscribe("AOE", a, true)
        assert.is_false(Out.Wanted("AOE"))
        Engine.Subscribe("AOE", b)
        Engine.Subscribe("AOE", b) -- idempotent
        Engine.Subscribe("AOE", c)
        assert.is_true(Out.Wanted("AOE"))
        build(Out, "AOE", 2)
        assert.are.same({ "aAOE1true", "bAOE1true", "cAOE1true" }, seen)
        Engine.Unsubscribe("AOE", b) -- mid-list
        build(Out, "AOE", 2)
        assert.are.same({ "aAOE1true", "bAOE1true", "cAOE1true", "aAOE2true", "cAOE2true" }, seen)
        Engine.Unsubscribe("AOE", c)
        assert.is_false(Out.Wanted("AOE"))
        Engine.Unsubscribe("AOE", a)
        assert.are.equal(0, Out.AOE.subs.n)
        assert.is_true(Engine.Subscribe("AOE", a))
        assert.is_true(Engine.Subscribe("AOE", b))
        assert.is_true(Engine.Subscribe("AOE", c))
        assert.is_true(Engine.Subscribe("AOE", function() end))
        assert.is_false(Engine.Subscribe("AOE", function() end)) -- four slots
    end)

    it("calls every subscriber once when one unsubscribes itself mid-publish; the next publish skips it", function()
        local calls = { 0, 0, 0 }
        local s2
        local function s1()
            calls[1] = calls[1] + 1
        end
        s2 = function()
            calls[2] = calls[2] + 1
            Engine.Unsubscribe("Primary", s2)
        end
        local function s3()
            calls[3] = calls[3] + 1
        end
        Engine.Subscribe("Primary", s1)
        Engine.Subscribe("Primary", s2)
        Engine.Subscribe("Primary", s3)
        build(Out, "Primary", 1)
        assert.are.same({ 1, 1, 1 }, calls)
        assert.are.equal(2, Out.Primary.subs.n)
        assert.are.equal(2, Out.Primary.wanted)
        build(Out, "Primary", 1)
        assert.are.same({ 2, 1, 2 }, calls)
    end)

    it("re-subscribing with another passive flag updates Wanted", function()
        local function s() end
        Engine.Subscribe("AOE", s, true)
        assert.is_false(Out.Wanted("AOE"))
        Engine.Subscribe("AOE", s)
        assert.is_true(Out.Wanted("AOE"))
        assert.are.equal(1, Out.AOE.subs.n)
        Engine.Subscribe("AOE", s, true)
        assert.is_false(Out.Wanted("AOE"))
        Engine.Unsubscribe("AOE", s)
        assert.are.equal(0, Out.AOE.wanted)
    end)

    it(
        "counts subscribers needing alts, rising and falling with Subscribe/Unsubscribe; Wanted ignores needs",
        function()
            local function a() end
            local function b() end
            local o = Out.Primary
            assert.are.equal(0, o.needAlts)
            Engine.Subscribe("Primary", a, true, { alts = true })
            assert.are.equal(1, o.needAlts)
            assert.is_false(Out.Wanted("Primary"))
            Engine.Subscribe("Primary", b, false, { alts = true })
            assert.are.equal(2, o.needAlts)
            assert.are.equal(1, o.wanted)
            Engine.Subscribe("Primary", b, false, {}) -- re-subscribing updates the need
            assert.are.equal(1, o.needAlts)
            Engine.Subscribe("Primary", b, false, { alts = true })
            assert.are.equal(2, o.needAlts)
            Engine.Unsubscribe("Primary", a)
            assert.are.equal(1, o.needAlts)
            assert.is_true(Out.Wanted("Primary"))
            Engine.Unsubscribe("Primary", b)
            assert.are.equal(0, o.needAlts)
            Engine.Unsubscribe("Primary", b) -- not subscribed: no change
            assert.are.equal(0, o.needAlts)
        end
    )

    it("every record has an alts list (n = 0, two preallocated entries) that Begin empties", function()
        local o = Out.Primary
        for _, set in ipairs({ o.recs, o.scratch }) do
            for i = 1, 10 do
                assert.are.equal(0, set[i].alts.n)
                assert.is_table(set[i].alts[1])
                assert.is_table(set[i].alts[2])
            end
        end
        local alts = o.scratch[1].alts
        alts.n, alts[1].actionName = 1, "x"
        Out.Begin("Primary")
        assert.are.equal(0, o.scratch[1].alts.n)
        assert.are.equal(alts, o.scratch[1].alts)
    end)

    it("status is the one record it publishes: count is always 1", function()
        assert.are.equal(1, Out.status.count)
        Out.Publish("status", 1)
        assert.are.equal(1, Out.status.version)
        assert.are.equal(1, Out.status.count)
    end)

    it("allocates nothing over 1000 build rounds with two subscribers", function()
        local n = 0
        local function s1()
            n = n + 1
        end
        local function s2()
            n = n + 1
        end
        Engine.Subscribe("Primary", s1)
        Engine.Subscribe("Primary", s2, true)
        local s = Out.Begin("Primary")
        for i = 1, 3 do -- first fill sizes each record's hash part
            s[i].actionName, s[i].time = "a", 1
        end
        local fill = { "a", "b", "c" }
        local bytes = alloc.bytes(function(r)
            local sc = Out.Begin("Primary")
            for i = 1, 3 do
                sc[i].actionName, sc[i].time = fill[i], r
            end
            Out.Publish("Primary", 3)
        end, 1000)
        assert.are.equal(0, bytes)
        assert.is_true(n >= 2000)
    end)

    it("runs annotators over exactly `count` records before subscribers see them, allocation-free", function()
        local calls = 0
        local function ann(name, rec, i)
            calls = calls + 1
            rec.belief.lo = i
        end
        local got
        Engine.Subscribe("Cooldowns", function(_, _, o)
            got = { o.recs[1].belief.lo, o.recs[2].belief.lo, o.recs[3].belief.lo }
        end)
        assert.is_true(Out.Annotate(ann))
        build(Out, "Cooldowns", 2)
        assert.are.equal(2, calls)
        assert.are.same({ 1, 2 }, got)
        Out.Unannotate(ann)
        build(Out, "Cooldowns", 2)
        assert.are.equal(2, calls)
        assert.are.same({}, got)

        Out.Annotate(ann)
        local bytes = alloc.bytes(function()
            Out.Begin("Interrupts")
            Out.Publish("Interrupts", 3)
        end, 1000)
        assert.are.equal(0, bytes)
    end)

    it("Subscribe drops slots blanked by a publish a subscriber error cut short before the slot check", function()
        local s1
        s1 = function()
            Engine.Unsubscribe("AOE", s1) -- mid-publish: blanks the slot, compaction waits for the loop's end
        end
        local function s2()
            error("subscriber error")
        end
        Engine.Subscribe("AOE", s1)
        Engine.Subscribe("AOE", s2)
        assert.is_false(pcall(build, Out, "AOE", 1)) -- the raise skips Publish's compaction
        Engine.Unsubscribe("AOE", s2)
        for _ = 1, 4 do
            assert.is_true(Engine.Subscribe("AOE", function() end))
        end
        for _ = 1, 4 do -- the last two fit only once the two blanked slots are dropped
            assert.is_true(Out.Subscribe("AOE", function() end))
        end
    end)

    it("an outside caller gets 4 slots per display and never the ones Hekili's own subscribers use", function()
        local outside = {}
        for i = 1, 4 do
            outside[i] = function() end
            assert.is_true(Engine.Subscribe("Primary", outside[i]))
        end
        assert.is_false(Engine.Subscribe("Primary", function() end))
        local calls = 0
        for _ = 1, 4 do -- the display, the integrations' bridge, the action bar glow, one spare
            assert.is_true(Out.Subscribe("Primary", function()
                calls = calls + 1
            end))
        end
        assert.is_false(Engine.Subscribe("Primary", function() end))
        build(Out, "Primary", 1)
        assert.are.equal(4, calls)
        Engine.Unsubscribe("Primary", outside[2]) -- an outside slot freed is an outside slot again
        assert.is_true(Engine.Subscribe("Primary", function() end))
        assert.is_false(Engine.Subscribe("Primary", function() end))
        local bytes = alloc.bytes(function()
            Engine.Unsubscribe("Primary", outside[1])
            Engine.Subscribe("Primary", outside[1])
            build(Out, "Primary", 1)
        end, 1000)
        assert.are.equal(0, bytes)
    end)
end)

-- One publish of `list` ({ name, time } per record) into Primary.
local function pub(Out, list)
    local s = Out.Begin("Primary")
    for i = 1, #list do
        s[i].actionName, s[i].time = list[i][1], list[i][2]
    end
    Out.Publish("Primary", #list)
end

-- Each publish's shown first name, for `lists` in turn.
local function shown(Out, lists)
    local q = {}
    for i, list in ipairs(lists) do
        pub(Out, list)
        q[i] = Out.Primary.recs[1].actionName
    end
    return q
end

describe("Engine.Output steady icons (the experimental hold, pure)", function()
    local Out
    before_each(function()
        Out = select(2, load())
    end)

    for _, on in ipairs({ true, false }) do
        local function run(lists)
            Out.steady = on
            return shown(Out, lists)
        end

        it("holds a countdown icon replaced by another countdown one poll when on, swaps at once when off", function()
            local q = run({ { { "a", 1.0 } }, { { "b", 0.8 } }, { { "b", 0.6 } } })
            assert.are.same(on and { "a", "a", "b" } or { "a", "b", "b" }, q)
            assert.are.equal(false, Out.Primary.held[1])
        end)

        it("keeps a countdown icon through a raw a/b/a/b alternation when on", function()
            local q = run({ { { "a", 1 } }, { { "b", 1 } }, { { "a", 1 } }, { { "b", 1 } } })
            assert.are.same(on and { "a", "a", "a", "a" } or { "a", "b", "a", "b" }, q)
        end)

        it(
            "shows at once: a new ready icon, a ready icon going back to waiting, and anything after our own cast",
            function()
                assert.are.same({ "a", "b" }, run({ { { "a", 1.0 } }, { { "b", 0 } } }))
                assert.are.same({ "c", "d" }, run({ { { "c", 0 } }, { { "d", 1.0 } } }))
                pub(Out, { { "e", 1.0 } })
                Out.Acted()
                assert.are.same({ "f" }, run({ { { "f", 1.0 } } }))
            end
        )
    end

    -- Raw a, then b every publish: b shows once it has been the raw choice for N+1 publishes.
    for n, want in pairs({
        [1] = { "a", "a", "b", "b" },
        [2] = { "a", "a", "a", "b", "b" },
        [3] = { "a", "a", "a", "a", "b" },
    }) do
        it("updates to hold " .. n .. ": a new countdown icon shows on its " .. n + 1 .. "th publish", function()
            Out.steady, Out.hold = true, n
            local lists = { { { "a", 1 } } }
            for i = 2, #want do
                lists[i] = { { "b", 1 } }
            end
            assert.are.same(want, shown(Out, lists))
        end)
    end

    it(
        "a hold of 3 still shows a ready icon, a ready one going back to waiting and anything after our cast at once",
        function()
            Out.steady, Out.hold = true, 3
            assert.are.same({ "a", "b" }, shown(Out, { { { "a", 1 } }, { { "b", 0 } } }))
            assert.are.same({ "c", "d" }, shown(Out, { { { "c", 0 } }, { { "d", 1 } } }))
            Out.Acted()
            pub(Out, { { "e", 1 } })
            pub(Out, { { "f", 1 } }) -- held, one of three
            assert.are.equal("e", Out.Primary.recs[1].actionName)
            Out.Acted()
            pub(Out, { { "f", 1 } })
            assert.are.equal("f", Out.Primary.recs[1].actionName)
        end
    )

    it("does not start a hold when the new icon is due within the hold window", function()
        Out.steady, Out.hold = true, 1
        -- window = 0.05 + 1 * 0.2: b at 0.20 is the next press and shows at once, b at 0.30 is held
        assert.are.same({ "a", "b" }, shown(Out, { { { "a", 1 } }, { { "b", 0.2 } } }))
        Out = select(2, load())
        Out.steady, Out.hold = true, 1
        assert.are.same({ "a", "a" }, shown(Out, { { { "a", 1 } }, { { "b", 0.3 } } }))
        Out = select(2, load())
        Out.steady, Out.hold = true, 2 -- window 0.45
        assert.are.same({ "a", "b" }, shown(Out, { { { "a", 1 } }, { { "b", 0.4 } } }))
    end)

    -- L1328: a return to the icon the hold just kept shown is held too, even inside the window, so a raw a,b,b,a never
    -- shows b for one publish (repin-druid-09-6: Feral's shifting_power/rake/shifting_power@0.20). Times as traced.
    it("holds the return to the icon a released hold kept shown, inside the window too", function()
        Out.steady, Out.hold = true, 1
        local q = shown(Out, { { { "a", 0.8 } }, { { "b", 0.49 } }, { { "b", 0.29 } }, { { "a", 0.2 } } })
        assert.are.same({ "a", "a", "b", "b" }, q)
        assert.is_true(Out.Primary.held[1]) -- the snapshot's "(held)"
        pub(Out, { { "a", 0 } }) -- ready: shows at once, so the hold never delays a press
        assert.are.equal("a", Out.Primary.recs[1].actionName)
        Out = select(2, load())
        Out.steady, Out.hold = true, 1 -- outside the window the return was already held
        assert.are.same(
            { "a", "a", "b", "b" },
            shown(Out, { { { "a", 1 } }, { { "b", 1 } }, { { "b", 1 } }, { { "a", 1 } } })
        )
    end)

    it("a single-publish raw icon and every return but the held one behave as before", function()
        Out.steady, Out.hold = true, 1
        assert.are.same({ "a", "a", "a" }, shown(Out, { { { "a", 0.8 } }, { { "b", 0.6 } }, { { "a", 0.2 } } }))
        local function from(last)
            Out = select(2, load())
            Out.steady, Out.hold = true, 1
            return shown(Out, { { { "a", 0.8 } }, { { "b", 0.49 } }, { { "b", 0.29 } }, last })
        end
        assert.are.same({ "a", "a", "b", "a" }, from({ { "a", 0 } })) -- a ready return
        assert.are.same({ "a", "a", "b", "a" }, from({ { "a", 0.05 } })) -- ready at READY: never held
        assert.are.same({ "a", "a", "b", "b" }, from({ { "a", 0.06 } })) -- just past READY: held
        assert.are.same({ "a", "a", "b", "c" }, from({ { "c", 0.2 } })) -- another icon due within the window
        Out = select(2, load())
        Out.steady, Out.hold = true, 1 -- the held return lives one publish: b shown twice, then a returns at once
        assert.are.same(
            { "a", "a", "b", "b", "a" },
            shown(Out, { { { "a", 0.8 } }, { { "b", 0.69 } }, { { "b", 0.49 } }, { { "b", 0.29 } }, { { "a", 0.2 } } })
        )
        Out = select(2, load())
        -- a hold cut short by an in-window c still shows c, and the return to a with no fact since is held (lane
        -- R14, L1791 at the display: every shown change arms the return hold, not only a held one coming through)
        Out.steady, Out.hold = true, 1
        assert.are.same(
            { "a", "a", "c", "c" },
            shown(Out, { { { "a", 0.8 } }, { { "b", 0.49 } }, { { "c", 0.2 } }, { { "a", 0.2 } } })
        )
        Out = select(2, load())
        Out.steady, Out.hold = true, 1
        shown(Out, { { { "a", 0.8 } }, { { "b", 0.49 } }, { { "b", 0.29 } } })
        Out.Acted()
        pub(Out, { { "a", 0.2 } }) -- after our own cast
        assert.are.equal("a", Out.Primary.recs[1].actionName)
        Out = select(2, load())
        Out.steady, Out.hold = true, 1 -- b due within the window shows at once: no hold, so no held return
        assert.are.same(
            { "a", "b", "b", "a" },
            shown(Out, { { { "a", 0.8 } }, { { "b", 0.2 } }, { { "b", 0.2 } }, { { "a", 0.2 } } })
        )
    end)

    it("allocates nothing on the held-return path over 1000 publishes", function()
        Out.steady, Out.hold = true, 1
        local names, times = { "a", "b", "b", "a" }, { 0.8, 0.49, 0.29, 0.2 }
        local holds = 0
        local bytes = alloc.bytes(function(r)
            local sc = Out.Begin("Primary")
            sc[1].actionName, sc[1].time = names[r % 4 + 1], times[r % 4 + 1]
            Out.Publish("Primary", 1)
            holds = holds + (r % 4 == 3 and Out.Primary.held[1] and 1 or 0) -- the return a@0.2, held
        end, 1000)
        assert.are.equal(0, bytes)
        assert.is_true(holds > 0)
    end)

    -- Lane R14 (Pr-5, the owner's approved crossing L1819; L1768, L1813): the belief's fact counter. A fact since the last
    -- publish shows the new set at once (as our own cast does), and a return to the icon a shown change replaced needs a
    -- fact of its own (L1791): without one it is held one publish, inside the window too; a ready return never waits.
    describe("the fact counter (lane R14)", function()
        it("a fact since the last publish shows a countdown swap at once (L1768)", function()
            Out.steady, Out.hold = true, 1
            pub(Out, { { "a", 1.0 } })
            fact()
            assert.are.same({ "b" }, shown(Out, { { { "b", 0.8 } } }))
            assert.are.same({ "b", "b" }, shown(Out, { { { "b", 0.6 } }, { { "c", 0.6 } } })) -- no fact: held again
        end)

        it("holds a no-fact return after a change shown at once (the Frostfire band edge, L1813)", function()
            Out.steady, Out.hold = true, 1
            -- bands seed 2 t 144.4-145.0: Scorch 0.51, the band crossing (a fact) shows Frostfire Bolt 0.21 at once
            -- (inside the window), Scorch back at 0.11 with nothing new: held; Scorch ready at 145.0 shows at once
            pub(Out, { { "scorch", 0.51 } })
            fact()
            local q = shown(Out, { { { "ffb", 0.21 } }, { { "scorch", 0.11 } }, { { "scorch", 0 } } })
            assert.are.same({ "ffb", "ffb", "scorch" }, q)
        end)

        -- lane R14 round 5 (MM Turret replay, log 58.57): after our own cast the shown change is the cast's, not a guess,
        -- so a return inside the window shows at once as before the lane; held, Arcane Shot (0.07 s) never showed before
        -- wowsims pressed it
        it("a return after a change our own cast showed is not held", function()
            Out.steady, Out.hold = true, 1
            pub(Out, { { "arcane", 0.47 } })
            Out.Acted()
            assert.are.same({ "aimed", "arcane" }, shown(Out, { { { "aimed", 0.10 } }, { { "arcane", 0.07 } } }))
        end)

        it("a fact before the return shows it at once", function()
            Out.steady, Out.hold = true, 1
            pub(Out, { { "scorch", 0.51 } })
            fact()
            pub(Out, { { "ffb", 0.21 } })
            fact()
            assert.are.same({ "scorch" }, shown(Out, { { { "scorch", 0.11 } } }))
            Out = select(2, load())
            Out.steady, Out.hold = true, 1
            pub(Out, { { "scorch", 0.51 } })
            pub(Out, { { "ffb", 0.21 } })
            Out.Acted() -- our own cast is a fact too
            assert.are.same({ "scorch" }, shown(Out, { { { "scorch", 0.11 } } }))
        end)

        it("no fact: the counter unmoved changes nothing of the hold (every case above as before)", function()
            Out.steady, Out.hold = true, 1
            local n = FACTS.n
            assert.are.same({ "a", "a", "b" }, shown(Out, { { { "a", 1.0 } }, { { "b", 0.8 } }, { { "b", 0.6 } } }))
            assert.are.equal(n, FACTS.n)
        end)

        it("allocates nothing on the fact path over 1000 publishes", function()
            Out.steady, Out.hold = true, 1
            local names, times = { "a", "b", "a", "a" }, { 0.51, 0.21, 0.11, 0 }
            local bytes = alloc.bytes(function(r)
                if r % 4 == 1 then
                    fact()
                end
                local sc = Out.Begin("Primary")
                sc[1].actionName, sc[1].time = names[r % 4 + 1], times[r % 4 + 1]
                Out.Publish("Primary", 1)
            end, 1000)
            assert.are.equal(0, bytes)
        end)
    end)

    it("N=2 hides a two-publish countdown blip", function()
        Out.steady, Out.hold = true, 2
        assert.are.same(
            { "a", "a", "a", "a" },
            shown(Out, { { { "a", 1 } }, { { "b", 1 } }, { { "b", 1 } }, { { "a", 1 } } })
        )
    end)

    it("a raw icon that changes again restarts the count", function()
        Out.steady, Out.hold = true, 2
        assert.are.same(
            { "a", "a", "a", "a", "a", "a", "c" },
            shown(Out, {
                { { "a", 1 } },
                { { "b", 1 } },
                { { "c", 1 } },
                { { "b", 1 } },
                { { "c", 1 } },
                { { "c", 1 } },
                { { "c", 1 } },
            })
        )
    end)

    it("marks only the held slot, and holds slot 2 independently of slot 1", function()
        Out.steady = true
        pub(Out, { { "a", 0 }, { "x", 1 } })
        pub(Out, { { "a", 0 }, { "y", 1 } })
        local o = Out.Primary
        assert.are.equal("a", o.recs[1].actionName)
        assert.are.equal("x", o.recs[2].actionName)
        assert.are.same({ false, true }, { o.held[1], o.held[2] })
    end)

    it("allocates nothing on the held path over 1000 publishes", function()
        Out.steady = true
        local names = { "a", "b" }
        pub(Out, { { "a", 1 }, { "x", 1 } })
        local bytes = alloc.bytes(function(r)
            local sc = Out.Begin("Primary")
            sc[1].actionName, sc[1].time = names[r % 2 + 1], 1
            sc[2].actionName, sc[2].time = names[(r + 1) % 2 + 1], 1
            Out.Publish("Primary", 2)
        end, 1000)
        assert.are.equal(0, bytes)
        assert.is_true(Out.Primary.held[1] or Out.Primary.held[2])
    end)
end)

describe("Engine.Output (headless Arms)", function()
    local H, out, t

    local function boot()
        H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        t = H.ctl.now + 0.2
        assert(headless.cycle(H, t))
        out = H.Hekili.Engine.Output.Primary
        assert.is_true(out.count >= 2) -- Arms (wowsims.com) before the pull: Bloodrage, Battle Shout
    end

    -- The first `n` published names and times, copied.
    local function names(n)
        local q = {}
        for i = 1, n do
            q[#q + 1] = tostring(out.recs[i].actionName) .. "@" .. tostring(out.recs[i].time)
        end
        return q
    end

    -- Every published record holds a complete recommendation.
    local function complete()
        for i = 1, out.count do
            local r = out.recs[i]
            assert.is_table(H.Hekili.Class.abilities[r.actionName], tostring(r.actionName))
            assert.is_number(r.time)
            assert.is_number(r.exact_time)
        end
    end

    -- Update in a coroutine that yields at every Yield site.
    local function suspendable()
        H.Hekili.maxFrameTime, H.Hekili.activeFrameStart = 0.001, -math.huge
        t = t + 0.2
        H.ctl.now = t
        return coroutine.create(H.Hekili.Update)
    end

    before_each(boot)

    -- dry-forecast (engine pass E2): one ready margin and one combat update interval (Engine/Sim/Constants.lua), which
    -- the harness's press threshold and poll model; Output, the Timeline and the driver read the engine's.
    it("publishes the ready margin and the update interval the harness models", function()
        local loop = require("Game.harness.loop")
        assert.are.equal(loop.REACT, H.Hekili.Engine.READY)
        assert.are.equal(loop.TICK, H.Hekili.Engine.UPDATE_INTERVAL)
    end)

    it("steady icons: always on, hold 1, whatever an old profile saved; our casts bridged", function()
        local id = H.Hekili.State.spec.id
        H.Hekili.DB.profile.specs[id].steadyIcons = false -- an old profile's saved toggle: ignored, never raises
        H.Hekili.DB.profile.specs[id].steadyHold = 3
        t = t + 0.2
        assert(headless.cycle(H, t))
        assert.is_true(H.ns.Output.steady)
        assert.are.equal(1, H.ns.Output.hold)
        -- our cast reaches Output.Acted through Hekili's own cast handler (Engine/Sim/Events.lua), not the belief
        local acts, acted = 0, H.ns.Output.Acted
        H.ns.Output.Acted = function()
            acts = acts + 1
        end
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-acted", 6673) -- Battle Shout, a registered ability
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-none", 999999) -- not one: nothing
        H.ns.Output.Acted = acted
        assert.are.equal(1, acts)
        assert.is_nil(H.ns.VirtualStateInternal.acted) -- the belief no longer pokes the engine's publish
        assert.are.same({}, H.errors)
    end)

    -- L2261: an ability declaring `rangedSwing` (the ranged auto-attack) succeeds at every shot of its auto-repeat; a
    -- shot is no press, so it does not bypass the steady icons' hold (MM Turret shipped seed 4 t 13.8: a return shown)
    it("steady icons: a ranged auto-attack's shot is no cast of ours", function()
        local ab = H.Hekili.Class.abilities[6673] -- Battle Shout, declared a ranged swing for this case only
        local acts, acted = 0, H.ns.Output.Acted
        finally(function() -- also when an event raises: the shared tables never keep the case's stand-ins
            ab.rangedSwing = nil
            H.ns.Output.Acted = acted
        end)
        H.ns.Output.Acted = function()
            acts = acts + 1
        end
        ab.rangedSwing = true
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-shot", 6673)
        ab.rangedSwing = nil
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-press", 6673)
        assert.are.equal(1, acts)
        assert.are.same({}, H.errors)
    end)

    -- Minor 8 (integ-110 review): a spec rebuild wipes class.rankKeys with the other class tables
    it("a spec rebuild wipes the rank-variant index", function()
        H.Hekili.Class.rankKeys[999999] = {}
        H.Hekili:SpecializationChanged()
        assert.is_nil(H.Hekili.Class.rankKeys[999999])
    end)

    -- L842: at the pull the whole list changes at once (time-gated lines open); a hold there showed the pre-pull icon
    -- one more update.
    it("steady icons: entering combat shows the next set at once, as after our own cast", function()
        local acts, acted = 0, H.ns.Output.Acted
        H.ns.Output.Acted = function()
            acts = acts + 1
        end
        H.Fire("PLAYER_REGEN_DISABLED")
        H.ns.Output.Acted = acted
        assert.are.equal(1, acts)
        assert.are.same({}, H.errors)
    end)

    -- L1810 F3: a target full update is a fact (in combat only the belief's reach Hekili: a Cooldown Manager edge, the
    -- verdict's deadline wake, a whole-set change, a death's cleared auras), so the change it brings shows at once; a
    -- target delta (the drain's own bookkeeping: our write, a believed expiry) and a player event stay held
    -- (finisher-miss-fix-2: a delta release moved Warrior recommendations with no new fact). Kept beside the fact
    -- counter (lane R14 round 3): a death the core hears through the full update before the belief's death read
    -- showed one publish late without it (shipped Arms party fight 3 t 83.8: Victory Rush)
    it(
        "steady icons: a target full update shows the next set at once; a target delta or a player one does not",
        function()
            local acts, acted = 0, H.ns.Output.Acted
            H.ns.Output.Acted = function()
                acts = acts + 1
            end
            H.Fire("UNIT_AURA", "target", { isFullUpdate = true })
            local delta = { addedAuras = {}, updatedAuraInstanceIDs = {}, removedAuraInstanceIDs = { 7 } }
            H.ns.VirtualStateInternal.Events.Deliver("UNIT_AURA", "target", delta) -- as the drain delivers it
            H.Fire("UNIT_AURA", "player", { isFullUpdate = true })
            H.ns.Output.Acted = acted
            assert.are.equal(1, acts)
            assert.are.same({}, H.errors)
        end
    )

    -- review M3: the behaviour, not the call: a countdown icon replaced by another at the first publish after the pull
    -- shows at once; the same swap with no pull between is held one publish.
    for _, pull in ipairs({ true, false }) do
        it("steady icons: a countdown swap " .. (pull and "after the pull shows at once" or "is held"), function()
            local Out = H.ns.Output
            pub(Out, { { "bloodrage", 1.0 } })
            if pull then
                H.Fire("PLAYER_REGEN_DISABLED")
            end
            pub(Out, { { "battle_shout", 0.8 } })
            assert.are.equal(not pull, Out.Primary.held[1])
            assert.are.equal(pull and "battle_shout" or "bloodrage", Out.Primary.recs[1].actionName)
            assert.are.same({}, H.errors)
        end)
    end

    it("never shows a half-built set: recs and version hold until the swap, then every record is complete", function()
        assert.are.same({}, H.errors)
        local v0, recs0, before = out.version, out.recs, names(2)
        local co = suspendable()
        local yields, published = 0, false
        while true do
            assert(coroutine.resume(co))
            if coroutine.status(co) == "dead" then
                break
            end
            yields = yields + 1
            if out.version == v0 then
                assert.is_false(published)
                assert.are.equal(recs0, out.recs)
                assert.are.same(before, names(2))
            else
                published = true
                assert.are.equal(v0 + 1, out.version)
                complete()
            end
        end
        H.Hekili.maxFrameTime = 0
        assert.is_true(yields > 20, "yields: " .. yields)
        assert.are.equal(v0 + 1, out.version)
        complete()
        assert.are.same({}, H.errors)
    end)

    it("R1: a snapshot during a suspended build drops the stale thread and leaves recs the snapshot's set", function()
        local v0 = out.version
        local co = suspendable()
        H.ns.EngineFrame.activeThread = co
        repeat
            assert(coroutine.resume(co))
        until H.Hekili.State.display == "Primary" or coroutine.status(co) == "dead"
        assert.are.equal("suspended", coroutine.status(co))
        assert.are.equal(v0, out.version)
        H.Hekili.maxFrameTime = 0
        -- the snapshot's report (GenerateProfile) trips on a harness talent stub; the run and the thread drop are the point
        H.Hekili.SaveDebugSnapshot = function()
            return false
        end
        H.Hekili:MakeSnapshot()
        assert.is_nil(H.ns.EngineFrame.activeThread)
        assert.are.equal(v0 + 1, out.version)
        local recs, after = out.recs, names(out.count)
        complete()
        -- one engine frame tick (before its refresh is due): the stale thread is not resumed, recs stay the snapshot's
        local f = H.ns.EngineFrame
        f.refreshTimer = 0
        f.__scripts.OnUpdate(f, 0.01)
        assert.is_nil(f.activeThread)
        assert.are.equal("suspended", coroutine.status(co))
        assert.are.equal(v0 + 1, out.version)
        assert.are.equal(recs, out.recs)
        assert.are.same(after, names(out.count))
    end)

    it("bumps the status version on a combat flip and not otherwise", function()
        local st = H.Hekili.Engine.Output.status
        assert.are.equal(ww.SPEC, st.specID)
        assert.is_false(st.combat)
        local v = st.version
        assert.is_true(v >= 1)
        t = t + 0.2
        assert(headless.cycle(H, t))
        assert.are.equal(v, st.version)
        H.Fire("PLAYER_REGEN_DISABLED")
        t = t + 0.2
        assert(headless.cycle(H, t))
        assert.is_true(st.combat)
        assert.are.equal(v + 1, st.version)
        t = t + 0.2
        assert(headless.cycle(H, t))
        assert.are.equal(v + 1, st.version)
    end)

    it("records carry texture (the spec's icon override first), item, offGCD and name", function()
        local abilities = H.Hekili.Class.abilities
        local opts = H.Hekili:GetActiveSpecOption("abilities")
        local first = out.recs[1].actionName
        opts[first].icon = 4242
        t = t + 0.2
        assert(headless.cycle(H, t))
        assert.are.equal(first, out.recs[1].actionName)
        for i = 1, out.count do
            local r = out.recs[i]
            local a = abilities[r.actionName]
            assert.are.equal(r.actionName == first and 4242 or (a.texture or 136000), r.texture, r.actionName)
            assert.is_nil(r.item, r.actionName)
            assert.are.equal(a.gcd == "off", r.offGCD, r.actionName)
            assert.are.equal(a.name, r.name, r.actionName)
        end
        opts[first].icon = nil
        assert.are.same({}, H.errors)
    end)

    it("records carry the entry's focus flag, and a reused record drops it when the entry has none", function()
        local r = out.recs[1]
        local entry = H.Hekili.DB.profile.packs[r.pack].lists[r.list][r.action]
        assert.are.equal(r.actionName, entry.action)
        assert.is_nil(r.focus)
        entry.focus = 1
        t = t + 0.2
        assert(headless.cycle(H, t))
        local flagged = 0
        for i = 1, out.count do
            local ri = out.recs[i]
            local e = H.Hekili.DB.profile.packs[ri.pack].lists[ri.list][ri.action]
            assert.are.equal(e.focus, ri.focus, ri.actionName)
            flagged = flagged + (ri.focus or 0)
        end
        assert.is_true(flagged > 0, "no published record came from the flagged entry")
        entry.focus = nil
        t = t + 0.2
        assert(headless.cycle(H, t)) -- this publish reuses the records the flagged set was built into last time
        t = t + 0.2
        assert(headless.cycle(H, t))
        for i = 1, out.count do
            assert.is_nil(out.recs[i].focus, out.recs[i].actionName)
        end
        assert.are.same({}, H.errors)
    end)

    it("the in-game importer stores focus=1 as the number 1, and only when the line sets it", function()
        local out1 = H.Hekili:ParseActionList("actions=mortal_strike,focus=1,if=rage>30\nactions+=/slam\n")
        assert.are.equal("mortal_strike", out1[1].action)
        assert.are.equal(1, out1[1].focus)
        assert.is_nil(out1[2].focus)
    end)

    -- APL label=/label_if= and icon=/icon_if= (owner 2026-11-12): sets `fields` on the entry record 1 came from,
    -- recompiles its script, runs two updates and returns the entry and the published records it made.
    local function marked(fields, entry)
        local r = out.recs[1]
        local pack, list, id = r.pack, r.list, r.action
        if entry then
            pack, list, id = entry.__pack, entry.__list, entry.__id
        end
        entry = H.Hekili.DB.profile.packs[pack].lists[list][id]
        for k, v in pairs(fields) do
            entry[k] = v
        end
        H.Hekili:LoadScript(pack, list, id)
        for _ = 1, 2 do
            t = t + 0.2
            assert(headless.cycle(H, t))
        end
        local hits = {}
        for i = 1, out.count do
            local ri = out.recs[i]
            if ri.pack == pack and ri.list == list and ri.action == id then
                hits[#hits + 1] = ri
            elseif ri.label ~= nil or ri.iconOverride ~= nil then
                error("record " .. i .. " (" .. tostring(ri.actionName) .. ") carries another entry's label or icon")
            end
        end
        assert.is_true(#hits > 0, "no published record came from the marked entry")
        return { __pack = pack, __list = list, __id = id }, hits
    end

    it("label= reaches the published record (the subscription data); records from other entries carry none", function()
        local seen
        local function sub(_, _, o)
            seen = nil
            for i = 1, o.count do
                seen = seen or o.recs[i].label
            end
        end
        H.Hekili.Engine.Subscribe("Primary", sub, true)
        local _, hits = marked({ label = "R6" })
        for _, ri in ipairs(hits) do
            assert.are.equal("R6", ri.label, ri.actionName)
            assert.is_nil(ri.iconOverride, ri.actionName)
        end
        assert.are.equal("R6", seen)
        H.Hekili.Engine.Unsubscribe("Primary", sub)
        assert.are.same({}, H.errors)
    end)

    it("label_if false drops the label; label_if true keeps it", function()
        local key, hits = marked({ label = "R6", label_if = "time<0" })
        for _, ri in ipairs(hits) do
            assert.is_nil(ri.label, ri.actionName)
        end
        hits = select(2, marked({ label_if = "time>=0" }, key))
        for _, ri in ipairs(hits) do
            assert.are.equal("R6", ri.label, ri.actionName)
        end
        assert.are.same({}, H.errors)
    end)

    it("label_if and icon_if are read in each pick's own slot state: true at record 1, false at later ones", function()
        local pack = out.recs[1].pack
        for list, entries in pairs(H.Hekili.DB.profile.packs[pack].lists) do
            for id, e in ipairs(entries) do -- every line the same condition on the queue slot (state.index)
                e.label, e.label_if, e.icon, e.icon_if = "R1", "index=1", "136006", "index=1"
                H.Hekili:LoadScript(pack, list, id)
            end
        end
        for _ = 1, 2 do
            t = t + 0.2
            assert(headless.cycle(H, t))
        end
        assert.is_true(out.count >= 2)
        assert.are.equal("R1", out.recs[1].label)
        assert.are.equal(136006, out.recs[1].iconOverride)
        for i = 2, out.count do
            assert.are.equal(pack, out.recs[i].pack)
            assert.is_nil(out.recs[i].label, out.recs[i].actionName)
            assert.is_nil(out.recs[i].iconOverride, out.recs[i].actionName)
        end
        assert.are.same({}, H.errors)
    end)

    it(
        "icon= with icon_if true sets iconOverride (a path's file ID) and leaves texture alone; icon_if false none",
        function()
            local abilities = H.Hekili.Class.abilities
            local key, hits = marked({ icon = "Interface\\Icons\\Spell_Nature_StarFall", icon_if = "time>=0" })
            for _, ri in ipairs(hits) do
                assert.are.equal(134400, ri.iconOverride, ri.actionName) -- the fake client's file ID for any path
                assert.are.equal(abilities[ri.actionName].texture or 136000, ri.texture, ri.actionName)
                assert.is_nil(ri.label, ri.actionName)
            end
            hits = select(2, marked({ icon_if = "time<0" }, key))
            for _, ri in ipairs(hits) do
                assert.is_nil(ri.iconOverride, ri.actionName)
            end
            -- a bare number is a texture file ID, used as given and kept a number (SetTexture("136006") is a path)
            for _, v in ipairs({ "136006", 136006 }) do
                hits = select(2, marked({ icon = v, icon_if = false }, key))
                for _, ri in ipairs(hits) do
                    assert.are.equal("number", type(ri.iconOverride), ri.actionName)
                    assert.are.equal(136006, ri.iconOverride, ri.actionName)
                end
            end
            assert.are.same({}, H.errors)
        end
    )

    it(
        "icon=<a path the client lacks, or whose file ID reads secret>: no override, one warning naming the line",
        function()
            -- the client's answer for each path: none, or a secret (a script reload in combat must not raise)
            for _, case in ipairs({
                { "Interface\\Icons\\NoSuchX", false },
                { "Interface\\Icons\\SecretX", fake.SECRET },
            }) do
                local path = case[1]
                H.ctl.fileIDs = { [path] = case[2] }
                local before = #H.errors
                local key, hits = marked({ icon = path })
                for _, ri in ipairs(hits) do
                    assert.is_nil(ri.iconOverride, ri.actionName)
                end
                assert.are.equal(before + 1, #H.errors, path)
                hits = select(2, marked({}, key)) -- loaded again: the same warning, counted, not a second line in the log
                assert.is_nil(hits[1].iconOverride)
                local line = key.__pack .. ":" .. key.__list .. ":" .. key.__id
                local found = 0
                for _, w in ipairs(H.Hekili.ErrorKeys) do
                    if w:find("icon=" .. path, 1, true) then
                        found = found + 1
                        assert.truthy(w:find(line, 1, true), w)
                        assert.truthy(w:find("not a texture file", 1, true), w)
                    end
                end
                assert.are.equal(1, found, path)
            end
            H.ctl.fileIDs = nil
        end
    )

    it("a label, label_if, icon or icon_if that raises gives nil, never an error", function()
        marked({ label = "R6", icon = "Interface/Icons/X", icon_if = "time>=0" })
        local mods = H.Hekili.Scripts.DB[out.recs[1].script].Modifiers
        local function boom()
            error("injected")
        end
        local function check()
            t = t + 0.2
            assert(headless.cycle(H, t))
            for i = 1, out.count do
                assert.is_nil(out.recs[i].label, out.recs[i].actionName)
                assert.is_nil(out.recs[i].iconOverride, out.recs[i].actionName)
            end
        end
        mods.label, mods.icon = boom, boom
        check()
        mods.label = function()
            return "R6"
        end
        mods.icon = function()
            return "Interface/Icons/X"
        end
        mods.label_if, mods.icon_if = boom, boom
        check()
        assert.are.same({}, H.errors)
    end)

    it("the in-game importer keeps label=, label_if=, icon= and icon_if= on the entry", function()
        local e = H.Hekili:ParseActionList(
            "actions=mortal_strike,label=R6,label_if=rage>30,icon=Interface/Icons/X,icon_if=rage>50,if=rage>10\n"
        )[1]
        assert.are.equal("mortal_strike", e.action)
        assert.are.equal("R6", e.label)
        assert.are.equal("rage > 30", e.label_if)
        assert.are.equal("Interface/Icons/X", e.icon)
        assert.are.equal("rage > 50", e.icon_if)
        assert.are.equal("rage > 10", e.criteria)
        assert.is_nil(H.Hekili:ParseActionList("actions=slam,label=,label_if=,icon=,icon_if=\n")[1].label_if)
    end)

    it("alts is empty on every record when no subscriber declares the need", function()
        assert.are.equal(0, out.needAlts)
        for _ = 1, 5 do
            t = t + 0.2
            assert(headless.cycle(H, t))
            for i = 1, out.count do
                assert.are.equal(0, out.recs[i].alts.n, i)
            end
        end
    end)

    it("records carry cost (the spend of resource_type, 0 when none) and busy (GCD, or cast if longer)", function()
        local abilities = H.Hekili.Class.abilities
        local spent = 0
        for i = 1, out.count do
            local r = out.recs[i]
            local a = abilities[r.actionName]
            assert.is_number(r.cost, r.actionName)
            assert.is_number(r.busy, r.actionName)
            assert.is_true(r.busy >= 0, r.actionName)
            assert.is_true(r.busy >= (a.cast or 0), r.actionName)
            if a.gcd ~= "off" then
                assert.is_true(r.busy > 0, r.actionName)
            end
            if r.resource_type == nil then
                assert.are.equal(0, r.cost, r.actionName)
            end
            if r.cost > 0 then
                spent = spent + 1
            end
        end
        assert.is_true(spent > 0, "no published record costs anything")
    end)

    it(
        "WeakAuras: a passive subscriber from PLAYER_ENTERING_WORLD fills payload and scans the six arguments",
        function()
            local calls = {}
            H.env.WeakAuras = {
                ScanEvents = function(...)
                    calls[#calls + 1] = { n = select("#", ...), ... }
                end,
            }
            local wanted = H.ns.Output.Wanted("Primary")
            H.Fire("PLAYER_ENTERING_WORLD", false, false)
            assert.are.equal(wanted, H.ns.Output.Wanted("Primary")) -- passive
            t = t + 0.2
            assert(headless.cycle(H, t))
            local c
            for _, call in ipairs(calls) do
                if call[2] == "Primary" then
                    c = call
                end
            end
            assert.is_table(c, "no Primary scan")
            local p = out.payload
            assert.are.equal(6, c.n)
            assert.are.equal("HEKILI_RECOMMENDATION_UPDATE", c[1])
            assert.are.equal(out.recs[1].actionID, c[3])
            assert.are.equal(out.recs[1].indicator, c[4])
            assert.is_nil(c[5])
            assert.are.equal(p, c[6])
            assert.are.equal(out.recs[1].actionName, p[1].actionName)
            assert.are.equal(out.recs[2].actionName, p[2].actionName)
            assert.are_not.equal(out.recs[1], p[1])
            assert.are.equal(p[1].actionName, p.actionName) -- the stock __index = payload[1]
            assert.are.equal("kv", getmetatable(p).__mode)
            assert.are.same({}, H.errors)
            assert.are.same({}, headless.unexpected(H, "run"))
        end
    )

    it(
        "WeakAuras: slots past count are blank tables, payload reads blank at 0, and a publish allocates nothing",
        function()
            local scans = 0
            H.env.WeakAuras = {
                ScanEvents = function()
                    scans = scans + 1
                end,
            }
            H.Fire("PLAYER_ENTERING_WORLD", false, false)
            local Out = H.ns.Output
            local s = Out.Begin("Primary")
            s[1].actionName, s[1].actionID, s[2].actionName, s[2].actionID = "a", 1, "b", 2
            Out.Publish("Primary", 2)
            local p = out.payload
            assert.are.equal("a", p.actionName)
            assert.are.equal("b", p[2].actionName)
            Out.Begin("Primary")
            Out.Publish("Primary", 0)
            assert.is_nil(p.actionName)
            assert.is_table(p[2])
            assert.is_nil(p[2].actionID)
            assert.are.equal(out.payload, p)

            local fill = { "a", "b" }
            local bytes = alloc.bytes(function(r)
                local sc = Out.Begin("Primary")
                for i = 1, 2 do
                    sc[i].actionName, sc[i].actionID = fill[i], r
                end
                Out.Publish("Primary", 2)
            end, 1000)
            assert.are.equal(0, bytes)
            assert.is_true(scans >= 1202)
            assert.are.same({}, H.errors)
        end
    )
end)
