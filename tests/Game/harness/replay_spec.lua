-- tests/Game/harness/replay_spec.lua (wowsims packs plan, Task 3): the wowsims log parser and the log-driven world on
-- the fixture (fixtures/wowsims_test.log, invented IDs), each of the plan's Review Focus lies pinned. The class
-- data is a stand-in H (replay.new reads only H.Hekili.Class).
local replay = require("Game.harness.replay")
local observer = require("Game.harness.observer")

local function text()
    local f = assert(io.open("tests/Game/harness/fixtures/wowsims_test.log", "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

-- The stand-in class data: ability keys by rank IDs, aura durations.
local H = {
    Hekili = {
        Class = {
            abilities = {
                strike = { key = "strike", id = 900001, cooldown = 6, gcd = "spell" },
                shout = { key = "shout", id = 900002, gcd = "spell" },
                surge = { key = "surge", id = 900003, cooldown = 30, gcd = "off" },
                echo = { key = "echo", id = 900004, gcd = "off" },
                stance_a = { key = "stance_a", id = 900010, gcd = "off" },
                stance_b = { key = "stance_b", id = 900011, gcd = "off" },
                lunge = { key = "lunge", id = 900060, gcd = "off", onNextSwing = true },
            },
            auras = {
                shout = { id = 900002, duration = 120 },
                mark = { id = 900030, duration = 12, max_stack = 5 },
                window = { id = 900020, duration = 5 },
                proc = { id = 900040, duration = 15, icd = 10 }, -- a proc aura: gained, then refreshed by a re-proc
                veil = { id = 900050, duration = 3600, isStealthed = true }, -- a stealth aura: IsStealthed's
            },
        },
    },
}
local O = { forms = { 900010, 900011 }, hidden = { [900020] = true }, procs = { [900004] = true } }
local WO = { level = 60, max = 100, pt = 1, weapons = { { 100, 150, 3.6 } } }

local function at(W, t) -- the world run to world time `t`
    W.run(t)
    return W
end

describe("the wowsims log parser", function()
    local p = replay.parse(text())

    it("reads the header: pin, spec, seed, duration, target level, talents with their trees", function()
        local h = p.header
        assert.are.same(
            { "0123456789abcdef0123456789abcdef01234567", "test_spec", 101, 10, 63 },
            { h.pin, h.spec, h.seed, h.duration, h.targetLevel }
        )
        assert.are.same({ { 900100, 2, 2 }, { 900101, 1, 1 }, { 900102, 3, 2 } }, h.talents)
    end)

    it("reads casts with their cast time and GCD, powers, auras, stacks and outcomes", function()
        local kinds = {}
        for _, e in ipairs(p.ev) do
            kinds[e.kind] = (kinds[e.kind] or 0) + 1
        end
        assert.are.same({ casting = 6, completed = 8, power = 5, aura = 10, stacks = 2, hit = 4 }, kinds)
        local c = p.ev[2]
        assert.are.same({ "casting", -2, 900010, 0, 0 }, { c.kind, c.t, c.id, c.cast, c.gcd })
        local hit = p.ev[12]
        assert.are.same(
            { "hit", "swing", 1, "WOUND", "", 100 },
            { hit.kind, hit.what, hit.hand, hit.act, hit.flag, hit.amount }
        )
        local tick
        for _, e in ipairs(p.ev) do
            if e.kind == "hit" and e.what == "tick" then
                tick = e
            end
        end
        assert.are.same({ 900030, 20 }, { tick.id, tick.amount })
    end)

    it("reads a swing's hand from its tag: 1 or 14 (main hand's item slot) main, 2 or 15 off", function()
        local hands = {}
        for i, tag in ipairs({ 1, 14, 2, 15 }) do
            local line = "[1.00] [Tester (#1)] [Target 1] {OtherID: 3, Tag: %d} Hit for 10.000 damage (SpellSchool: 1)."
            hands[i] = replay.parse(line:format(tag) .. "\n").ev[1].hand
        end
        assert.are.same({ 1, 1, 2, 2 }, hands)
    end)

    it("reads the target's Parry, Dodge and Block on us as `taken`, a partial block a BLOCK_REDUCED wound", function()
        local q = replay.parse(table.concat({
            "[4.03] [Target 1] [Tester (#1)] {OtherID: 3, Tag: 1} Parry (SpellSchool: 1). (Threat: 0.000)",
            "[6.34] [Target 1] [Tester (#1)] {OtherID: 3, Tag: 1} Block for 15.9 damage (SpellSchool: 1). (Threat: 15.9)",
            "[7.00] [Target 1] [Tester (#1)] {OtherID: 3, Tag: 1} Block for 0.000 damage (SpellSchool: 1). (Threat: 0.000)",
        }, "\n"))
        assert.are.equal(3, #q.ev)
        assert.are.same({ 4.03, "taken", "PARRY" }, { q.ev[1].t, q.ev[1].kind, q.ev[1].act })
        local e = q.ev[2]
        assert.are.same({ 6.34, "taken", "WOUND", "BLOCK_REDUCED", 15.9 }, { e.t, e.kind, e.act, e.flag, e.amount })
        assert.are.same({ 7, "taken", "BLOCK", 0 }, { q.ev[3].t, q.ev[3].kind, q.ev[3].act, q.ev[3].amount })
    end)

    it("reads the target's plain Hit on us as a `taken` wound of its amount", function()
        local q = replay.parse(
            "[51.94] [Target 1] [Tester (#1)] {OtherID: 3, Tag: 1} Hit for 1880.168 damage (SpellSchool: 1). (Threat: 1880.168)"
        )
        assert.are.equal(1, #q.ev)
        local e = q.ev[1]
        assert.are.same({ 51.94, "taken", "WOUND", "", 1880.168 }, { e.t, e.kind, e.act, e.flag, e.amount })
    end)

    it("reads the target's Crit and Crush on us as `taken` wounds flagged CRITICAL and CRUSHING", function()
        local q = replay.parse(table.concat({
            "[12.03] [Target 1] [Tester (#1)] {OtherID: 3, Tag: 14} Crush for 2347.908 damage (SpellSchool: 1). (Threat: 2347.908)",
            "[30.03] [Target 1] [Tester (#1)] {OtherID: 3, Tag: 14} Crit for 2990.5 damage (SpellSchool: 1). (Threat: 2990.5)",
        }, "\n"))
        assert.are.equal(2, #q.ev)
        local a, b = q.ev[1], q.ev[2]
        assert.are.same({ 12.03, "taken", "WOUND", "CRUSHING", 2347.908 }, { a.t, a.kind, a.act, a.flag, a.amount })
        assert.are.same({ 30.03, "taken", "WOUND", "CRITICAL", 2990.5 }, { b.t, b.kind, b.act, b.flag, b.amount })
    end)
end)

describe("the replay world", function()
    it("maps casts to keys and decisions: on-GCD flagged, procs neither decisions nor casts", function()
        local R = replay.new(text(), H, O)
        local keys, gcd = {}, {}
        for i, d in ipairs(R.decisions) do
            keys[i], gcd[i] = d.key, d.gcd
        end
        assert.are.same({ "stance_a", "shout", "strike", "surge", "strike" }, keys)
        assert.are.same({ false, true, true, false, true }, gcd)
        -- each decision just before its Casting line (log time + pull), after the earlier lines of its timestamp
        assert.is_true(R.decisions[3].t > R.pull + 0.1 and R.decisions[3].t < R.pull + 0.1 + 1e-4)
        assert.are.equal("surge", R.next(R.pull + 0.2))
        assert.are.equal("strike", R.next(R.pull + 1.5))
        assert.is_false(R.next(R.pull + 9))
        assert.are.equal(3.8, R.speed) -- the first two main-hand swings
    end)

    it("ends a GCD at its cast's log time plus the GCD, whatever the cast's line in its timestamp", function()
        -- the shout completes as line 4 of 1.00, the strike as line 2 of 2.50: the shout's GCD end must not land after the
        -- strike's GCD rise and clear the client's GCD flag inside the strike's GCD
        local log = table.concat({
            "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
            "[1.00] [Tester (#1)] Completed cast {OtherID: 3, Tag: 1}",
            "[1.00] [Tester (#1)] [Target 1] {OtherID: 3, Tag: 1} Hit for 100.000 damage (SpellSchool: 1).",
            "[1.00] [Tester (#1)] Casting {SpellID: 900002} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
            "[1.00] [Tester (#1)] Completed cast {SpellID: 900002}",
            "[2.50] [Tester (#1)] Casting {SpellID: 900001} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
            "[2.50] [Tester (#1)] Completed cast {SpellID: 900001}",
        }, "\n")
        local R = replay.new(log, H, O)
        local W = at(R.world(setmetatable({ tag = "-gcd" }, { __index = WO }), 1), R.pull + 5)
        local GCD = 900
        local s = observer.observe(W, setmetatable({ gcdSpell = GCD }, { __index = observer.DEFAULTS }))
        local flag -- the GCD flag just after the strike: up (a rise's start) or down (an end's nil)
        for i = 1, s.n do
            if s.ev[i] == "@cooldown" and s.a1[i] == GCD and s.t[i] <= R.pull + 2.6 then
                flag = s.a2[i] ~= nil
            end
        end
        assert.is_true(flag)
    end)

    it("keeps the GCD flag up when the last GCD's end prints a log step after the next cast's rise", function()
        -- wowsims prints 10 ms: the shout's GCD (1.501 s, or 1.509 s, from 1.00) truly ends where the strike is cast,
        -- printed 2.50; its end at 2.501 (2.509) must not clear the strike's GCD flag (risen at 2.500)
        for _, gcd in ipairs({ "1.501", "1.509" }) do
            local log = table.concat({
                "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
                "[1.00] [Tester (#1)] Casting {SpellID: 900002} (Cost = 0.000, Cast Time = 0s, GCD = "
                    .. gcd
                    .. "s, Effective Time = 1.5s)",
                "[1.00] [Tester (#1)] Completed cast {SpellID: 900002}",
                "[2.50] [Tester (#1)] Casting {SpellID: 900001} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
                "[2.50] [Tester (#1)] Completed cast {SpellID: 900001}",
            }, "\n")
            local R = replay.new(log, H, O)
            local W = at(R.world(setmetatable({ tag = "-gcd" }, { __index = WO }), 1), R.pull + 5)
            local GCD = 900
            local s = observer.observe(W, setmetatable({ gcdSpell = GCD }, { __index = observer.DEFAULTS }))
            local flag -- the GCD flag after the strike's rise, before its own end (4.00)
            for i = 1, s.n do
                if s.ev[i] == "@cooldown" and s.a1[i] == GCD and s.t[i] <= R.pull + 3.9 then
                    flag = s.a2[i] ~= nil
                end
            end
            assert.is_true(flag, gcd)
        end
    end)

    -- the bridge is bounded: an end a log step or more past the rise is a real end and clears the flag
    for _, case in ipairs({
        { "1.511", true, "11 ms past the rise" },
        { "1.525", true, "25 ms past the rise" },
        { "1.501", false, "a world without W.logStep bridges only a float ulp (1 ms is not bridged)" },
    }) do
        it("clears the GCD flag when the last GCD's end trails the next rise: " .. case[3], function()
            local log = table.concat({
                "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
                "[1.00] [Tester (#1)] Casting {SpellID: 900002} (Cost = 0.000, Cast Time = 0s, GCD = "
                    .. case[1]
                    .. "s, Effective Time = 1.5s)",
                "[1.00] [Tester (#1)] Completed cast {SpellID: 900002}",
                "[2.50] [Tester (#1)] Casting {SpellID: 900001} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
                "[2.50] [Tester (#1)] Completed cast {SpellID: 900001}",
            }, "\n")
            local R = replay.new(log, H, O)
            local W = R.world(setmetatable({ tag = "-gcd" }, { __index = WO }), 1)
            if not case[2] then
                W.logStep = nil -- a loop world
            end
            at(W, R.pull + 5)
            local GCD = 900
            local s = observer.observe(W, setmetatable({ gcdSpell = GCD }, { __index = observer.DEFAULTS }))
            local flag
            for i = 1, s.n do
                if s.ev[i] == "@cooldown" and s.a1[i] == GCD and s.t[i] <= R.pull + 2.6 then
                    flag = s.a2[i] ~= nil
                end
            end
            assert.is_false(flag)
        end)
    end

    it("scores a decision inside a reacted aura's reaction window as of just before its gain (o.reacted)", function()
        local log = table.concat({
            "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
            "[1.00] [Tester (#1)] Completed cast {SpellID: 900001}",
            "[1.00] [Tester (#1)] Aura gained: {SpellID: 900040}",
            "[1.00] [Tester (#1)] Casting {SpellID: 900002} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
            "[2.50] [Tester (#1)] Casting {SpellID: 900001} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
        }, "\n")
        local plain = replay.new(log, H, O)
        local R = replay.new(log, H, setmetatable({ reacted = { [900040] = 0.1 } }, { __index = O }))
        local gain = R.pull + 1 + 2 * replay.EPS -- the aura's line, the second of its timestamp
        assert.is_true(plain.decisions[1].t > gain and plain.decisions[1].at == nil) -- after the gain: the proc seen
        local at = R.decisions[1].at
        assert.is_true(at < gain and at > R.pull + 1 + replay.EPS) -- scored before it, after the cast
        assert.are.equal(plain.decisions[1].t, R.decisions[1].t) -- its cast's time unchanged
        assert.is_nil(R.decisions[2].at) -- 1.5 s on: outside the window
    end)

    it("the pull: the log's earliest line 0.5 s in (at least 5 s), or o.pull; the world runs from it", function()
        assert.are.equal(5, replay.new(text(), H, O).pull) -- its prepull starts at -2
        local early = text():gsub(
            "(\n%[%-2%.00%])",
            "\n[-10.00] [Tester (#1)] Casting {SpellID: 900002} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)\n[-10.00] [Tester (#1)] Completed cast {SpellID: 900002}%1",
            1
        )
        local R = replay.new(early, H, O)
        assert.are.equal(10.5, R.pull)
        assert.are.equal("shout", R.decisions[1].key)
        assert.is_true(math.abs(R.decisions[1].t - 0.5) < 1e-4) -- the prepull cast, a scored decision
        assert.is_true(R.decisions[1].gcd)
        assert.are.equal(12, replay.new(early, H, setmetatable({ pull = 12 }, { __index = O })).pull)
        assert.has_error(function()
            replay.new(early, H, setmetatable({ pull = 5 }, { __index = O }))
        end)
    end)

    it("the mob's creature type: the request's (o.creatureType), else the loop's world knob", function()
        local R = replay.new(text(), H, setmetatable({ creatureType = "undead" }, { __index = O }))
        assert.are.equal("undead", R.world(setmetatable({ tag = "-c" }, { __index = WO }), 1).ents[2].creatureType)
        R = replay.new(text(), H, O)
        local wo = setmetatable({ tag = "-d", creatureType = "demon" }, { __index = WO })
        assert.are.equal("demon", R.world(wo, 1).ents[2].creatureType)
    end)

    it("procs: a mapped proc emits no cast", function()
        local R = replay.new(text(), H, O)
        local W = at(R.world(setmetatable({ tag = "-p" }, { __index = WO }), 1), R.pull + 0.2)
        for _, ev in ipairs(W.truth) do
            assert.is_false(ev.kind == "cast" and ev.spell == 900004)
        end
    end)

    it(
        "power: the truth is each logged after-value, the start the first line's before-value, no regen ticks",
        function()
            local R = replay.new(text(), H, O)
            local W = R.world(setmetatable({ tag = "-w", regen = { [1] = 0.5 } }, { __index = WO }), 1)
            local us = W.ents[1]
            assert.are.equal(50, us.power)
            at(W, R.pull - 1.5)
            assert.are.equal(40, us.power)
            at(W, R.pull + 0.5)
            assert.are.equal(22, us.power)
            at(W, R.pull + 2)
            assert.are.equal(32, us.power)
            assert.are.equal(0.5, W.rates[1]) -- the client reads the content's rate
            for _, ev in ipairs(W.truth) do
                assert.are_not.equal("regen", ev.kind)
            end
        end
    )

    it(
        "a swing and a cast at one instant: the swing and the cast at once, the swing's outcome one landing lag later",
        function()
            local R = replay.new(text(), H, O)
            local W = at(R.world(setmetatable({ tag = "-l" }, { __index = WO }), 1), R.pull + 1)
            local swing, cast, land
            for _, ev in ipairs(W.truth) do
                if ev.kind == "swing" and not swing then
                    swing = ev
                elseif ev.kind == "cast" and ev.spell == 900001 then
                    cast = ev
                elseif ev.kind == "land" then
                    land = ev
                end
            end
            assert.is_true(math.abs(swing.t - (R.pull + 0.1)) < 1e-4 and math.abs(cast.t - swing.t) < 1e-4)
            assert.are.equal(swing, land.swing)
            assert.is_true(math.abs(land.t - swing.t - replay.LAND[1]) < 1e-9) -- after the cast, as the client sees it
            assert.are.equal(42 - 20, W.ents[1].power) -- the truth: the swing's rage paid the strike at 0.10
        end
    )

    it("auras: forms from the stance auras; a hidden aura in the truth only; a natural fade's real duration", function()
        local R = replay.new(text(), H, O)
        local W = R.world(setmetatable({ tag = "-a" }, { __index = WO }), 1)
        local us, mob = W.ents[1], W.ents[2]
        at(W, 0.05)
        assert.are.equal(2, us.form) -- the log's opening aura: the second form
        at(W, R.pull - 1.5)
        assert.are.equal(1, us.form)
        at(W, R.pull + 2)
        assert.is_not_nil(us.auras[900020]) -- hidden: in the truth
        for _, ev in ipairs(W.truth) do
            assert.is_false(ev.kind == "aura" and ev.aura == 900020)
        end
        at(W, R.pull + 4.1)
        assert.is_nil(us.auras[900020])
        local mark = mob.auras[900030]
        assert.are.equal(2, mark.stacks)
        local function near(x, y)
            return math.abs(x - y) < 1e-4
        end
        assert.is_true(near(R.pull + 10.1, mark.expires)) -- faded at 10.10 with no cast of ours: 10 s, not the class's 12
        assert.is_true(near(R.pull - 1 + 120, us.auras[900002].expires)) -- never faded: the class's duration
        assert.is_not_nil(us.avoidAt.DODGE)
        at(W, R.pull + 10.2)
        assert.is_nil(mob.auras[900030]) -- faded at 10.10: removed then
    end)

    it("ends a cooldown at its cast's log timestamp, not its line's place within it (ready-time ruling)", function()
        local R = replay.new(text(), H, O)
        local W = at(R.world(setmetatable({ tag = "-c" }, { __index = WO }), 1), R.pull + 0.2)
        -- strike's Completed line is the fifth of 0.10: its cooldown still ends at 0.10 + 6, as wowsims's does
        assert.is_true(math.abs(W.ents[1].cdUntil.strike - (R.pull + 0.1 + 6)) < 1e-9)
    end)

    it("keeps an aura whose computed duration grows the aura table while it is read (GAP AT)", function()
        local auras = {}
        for k, a in pairs(H.Hekili.Class.auras) do
            auras[k] = a
        end
        local n = 0
        local grow = { -- the engine's computed field: its read caches entries in the aura table
            __index = function(_, k)
                if k == "duration" then
                    for _ = 1, 4 do -- 3 such entries of 4 each: pairs skipped the stand-in's mark (Lua 5.1's order)
                        n = n + 1
                        auras["cached" .. n] = { id = 920000 + n }
                    end
                    return 1
                end
            end,
        }
        for i = 1, 3 do
            auras["computed" .. i] = setmetatable({ id = 910000 + i }, grow)
        end
        local HG = { Hekili = { Class = { abilities = H.Hekili.Class.abilities, auras = auras } } }
        local R = replay.new(text(), HG, O)
        local W = at(R.world(setmetatable({ tag = "-g" }, { __index = WO }), 1), R.pull + 4.1)
        local mob = W.ents[2]
        assert.is_not_nil(mob.auras[900030]) -- read after the table grew: still kept
    end)

    it("a proc aura's gain and refresh both reach the client: each re-application restarts its expiry", function()
        local R = replay.new(text(), H, O)
        local W = R.world(setmetatable({ tag = "-r" }, { __index = WO }), 1)
        at(W, R.pull + 6)
        local seen = {}
        for _, ev in ipairs(W.truth) do
            if ev.kind == "aura" and ev.aura == 900040 then
                seen[#seen + 1] = ev.expires - R.pull
            end
        end
        assert.are.equal(2, #seen)
        assert.is_true(math.abs(seen[1] - 17) < 1e-3 and math.abs(seen[2] - 20) < 1e-3)
    end)

    it(
        "an aura a cast removes shows its declared duration, then the removal; a refresh re-reports its expiry",
        function()
            -- the prepull shout (120 s) recast 1.5 s later (wowsims: the cast, faded, gained), refreshed at 2, removed by
            -- a strike at 3; the mark (12 s) fades on its own at 14 (the log's run)
            local R = replay.new(
                table.concat({
                    "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
                    "[-3.00] [Tester (#1)] Aura gained: {SpellID: 900002}",
                    "[-1.50] [Tester (#1)] Casting {SpellID: 900002} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
                    "[-1.50] [Tester (#1)] Completed cast {SpellID: 900002}",
                    "[-1.50] [Tester (#1)] Aura faded: {SpellID: 900002}",
                    "[-1.50] [Tester (#1)] Aura gained: {SpellID: 900002}",
                    "[0.00] [Target 1] Aura gained: {SpellID: 900030}",
                    "[2.00] [Tester (#1)] Aura refreshed: {SpellID: 900002}",
                    "[3.00] [Tester (#1)] Completed cast {SpellID: 900001}",
                    "[3.00] [Tester (#1)] Aura faded: {SpellID: 900002}",
                    "[14.00] [Target 1] Aura faded: {SpellID: 900030}",
                }, "\n"),
                H,
                O
            )
            local W = R.world(setmetatable({ tag = "-e" }, { __index = WO }), 1)
            at(W, R.pull + 15)
            local seen = {}
            for _, ev in ipairs(W.truth) do
                if ev.kind == "aura" then
                    local x = ev.expires > 0 and ev.expires - R.pull or 0
                    seen[#seen + 1] = ("%d %.2f %g"):format(ev.aura, x, ev.duration)
                end
            end
            assert.are.same({
                "900002 117.00 120", -- the prepull application: the declared 120 s, not the 1.5 s it ran
                "900002 0.00 0", -- the recast's removal
                "900002 118.50 120",
                "900030 14.00 14", -- a natural fade: the log's run, not the declared 12 s
                "900002 122.00 120", -- the refresh: its new expiry
                "900002 0.00 0", -- removed at 3
                "900030 0.00 0",
            }, seen)
        end
    )

    it("keeps an aura when another wowsims aura sharing its ID (a tagged one) comes and goes", function()
        local R = replay.new(
            table.concat({
                "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
                "[-1.00] [Tester (#1)] Aura gained: {SpellID: 900002}",
                "[0.50] [Tester (#1)] Aura gained: {SpellID: 900002, Tag: 1}",
                "[0.50] [Tester (#1)] {SpellID: 900002, Tag: 1} stacks: 0 --> 35",
                "[1.00] [Tester (#1)] Aura faded: {SpellID: 900002, Tag: 1}",
                "[1.00] [Target 1] Aura gained: {SpellID: 900030, Tag: -1}", -- a tag alone: still the aura
            }, "\n"),
            H,
            O
        )
        local W = R.world(setmetatable({ tag = "-g" }, { __index = WO }), 1)
        local us, mob = W.ents[1], W.ents[2]
        at(W, R.pull + 2)
        assert.are.same({ 1, true }, { us.auras[900002] and us.auras[900002].stacks, mob.auras[900030] ~= nil })
    end)

    it("a stealth aura flips IsStealthed with UPDATE_STEALTH at its gain and at its removal", function()
        local observer = require("Game.harness.observer")
        local R = replay.new(
            table.concat({
                "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
                "[-1.00] [Tester (#1)] Aura gained: {SpellID: 900050}",
                "[0.00] [Tester (#1)] Completed cast {SpellID: 900001}",
                "[0.00] [Tester (#1)] Aura faded: {SpellID: 900050}",
            }, "\n"),
            H,
            O
        )
        local W = R.world(setmetatable({ tag = "-s" }, { __index = WO }), 1)
        local obs = observer.new(W, observer.DEFAULTS)
        at(W, R.pull + 1)
        obs.step(R.pull + 1)
        local got = {}
        for i = 1, obs.s.n do
            local ev = obs.s.ev[i]
            if ev == "@stealthed" or ev == "UPDATE_STEALTH" then
                got[#got + 1] = ("%s %s %.1f"):format(ev, tostring(obs.s.a1[i]), obs.s.t[i] - R.pull)
            end
        end
        assert.are.same({
            "@stealthed true -1.0",
            "UPDATE_STEALTH nil -1.0",
            "@stealthed false 0.0",
            "UPDATE_STEALTH nil 0.0",
        }, got)
    end)

    it("execute: the mob is above 20% before pull + 0.8 x duration and at or under it from then, never dead", function()
        local R = replay.new(text(), H, O)
        local W = R.world(setmetatable({ tag = "-e" }, { __index = WO }), 1)
        local mob = W.ents[2]
        at(W, R.pull + 0.8 * R.duration - 0.01)
        assert.is_true(mob.health > 0.2 * mob.healthMax)
        at(W, R.pull + 0.8 * R.duration)
        assert.is_true(mob.health <= 0.2 * mob.healthMax)
        at(W, R.pull + R.duration)
        assert.is_true(mob.health > 0 and not mob.dead)
        assert.are.equal(R.pull + R.duration, W.stopAt)
    end)

    it("replays the target's Parry on us as its swing at us, at the line's time", function()
        local line = "[0.10] [Target 1] [Tester (#1)] {OtherID: 3, Tag: 1} Parry (SpellSchool: 1). (Threat: 0.000)"
        local log = text():gsub("(\n%[0%.10%][^\n]*)", "%1\n" .. line, 1) -- in time order, after the first 0.10 line
        local R = replay.new(log, H, O)
        local W = at(R.world(setmetatable({ tag = "-y" }, { __index = WO }), 1), R.pull + 0.2)
        local got = {}
        for _, ev in ipairs(W.truth) do
            if ev.kind == "swing" and ev.dst == W.ents[1] then
                got[#got + 1] = { math.floor((ev.t - R.pull) * 1000 + 0.5), ev.act, ev.src == W.ents[2] }
            end
        end
        assert.are.same({ { 100, "PARRY", true } }, got)
    end)

    it("replays an on-next-swing strike's free cast as its queueing press and its paid cast as its landing", function()
        local function line(t, tag, cost)
            local b = "{SpellID: 900060" .. (tag and ", Tag: 1}" or "}")
            local c = "(Cost = " .. cost .. ".000, Cast Time = 0s, GCD = 0s, Effective Time = 0s)"
            return ("\n[%s] [Tester (#1)] Casting %s %s"):format(t, b, c)
                .. ("\n[%s] [Tester (#1)] Completed cast %s"):format(t, b)
        end
        local queued = "\n[2.05] [Tester (#1)] Aura gained: {SpellID: 900060, Tag: 1}" -- its queue aura
        -- Heroic Strike's tags (Tag 1 the free queueing cast) and Maul's (the paid landing tagged)
        for _, tags in ipairs({ { true, false }, { false, true } }) do
            local log = text():gsub("(\n%[2%.00%][^\n]*)", "%1" .. line("2.00", tags[1], 0) .. queued, 1)
            log = log:gsub("(\n%[3%.90%][^\n]*Dodge)", "%1" .. line("3.90", tags[2], 9), 1)
            local R = replay.new(log, H, O)
            local W = at(R.world(setmetatable({ tag = "-q" }, { __index = WO }), 1), R.pull + 4)
            local got = {}
            for _, ev in ipairs(W.truth) do
                if ev.spell == 900060 then
                    got[#got + 1] = { ev.kind, math.floor((ev.t - R.pull) * 100 + 0.5) }
                end
            end
            assert.are.same({ { "queue", 200 }, { "unqueue", 390 }, { "cast", 390 } }, got)
            assert.are.equal("strike", R.next(R.pull + 2.5)) -- the landing is no press: the next is 8.10's strike
            local landing = {} -- each lunge decision's flag: the landing excuses no flip (loop.flips)
            for _, d in ipairs(R.decisions) do
                if d.key == "lunge" then
                    landing[#landing + 1] = d.landing or false
                end
            end
            assert.are.same({ false, true }, landing)
        end
    end)

    it("fails an on-next-swing strike's free cast that queues no aura before its next cast (a free landing)", function()
        local function line(t, cost)
            local b, c =
                "{SpellID: 900060}", "(Cost = " .. cost .. ".000, Cast Time = 0s, GCD = 0s, Effective Time = 0s)"
            return ("\n[%s] [Tester (#1)] Casting %s %s"):format(t, b, c)
                .. ("\n[%s] [Tester (#1)] Completed cast %s"):format(t, b)
        end
        local log = text():gsub("(\n%[2%.00%][^\n]*)", "%1" .. line("2.00", 0), 1)
        log = log:gsub("(\n%[3%.90%][^\n]*Dodge)", "%1" .. line("3.90", 9), 1)
        assert.has_error(function()
            replay.new(log, H, O)
        end, "the free lunge at 2 queues no aura")
    end)

    -- R53: Guardian's log, 60.95: Clearcasting made the Maul landing free; its queue aura and Clearcasting fade after it
    -- in the same instant
    it(
        "replays a free cast followed in its timestamp by its queue aura's and another aura's fade as a landing",
        function()
            local function line(t)
                local b, c = "{SpellID: 900060}", "(Cost = 0.000, Cast Time = 0s, GCD = 0s, Effective Time = 0s)"
                return ("\n[%s] [Tester (#1)] Casting %s %s"):format(t, b, c)
                    .. ("\n[%s] [Tester (#1)] Completed cast %s"):format(t, b)
            end
            local queued = "\n[%s] [Tester (#1)] Aura gained: {SpellID: 900060, Tag: 1}"
            local unqueued = "\n[3.90] [Tester (#1)] Aura faded: {SpellID: 900060, Tag: 1}"
            local log = text():gsub("(\n%[2%.00%][^\n]*)", "%1" .. line("2.00") .. queued:format("2.05"), 1)
            local requeue = line("3.90") .. queued:format("3.95") -- the next queueing press, at the landing's instant
            -- the landing and its queue aura's fade before the 3.90 fade of 900020 (the aura that made it free), the next
            -- press after it
            local landed = log:gsub("(\n%[3%.90%][^\n]*Dodge)", "%1" .. line("3.90") .. unqueued, 1)
                :gsub("(\n%[3%.90%][^\n]*Aura faded: {SpellID: 900020})", "%1" .. requeue, 1)
            local R = replay.new(landed, H, O)
            local W = at(R.world(setmetatable({ tag = "-q" }, { __index = WO }), 1), R.pull + 4)
            local got = {}
            for _, ev in ipairs(W.truth) do
                if ev.spell == 900060 then
                    got[#got + 1] = { ev.kind, math.floor((ev.t - R.pull) * 100 + 0.5) }
                end
            end
            assert.are.same({ { "queue", 200 }, { "unqueue", 390 }, { "cast", 390 }, { "queue", 390 } }, got)
            -- no fade after it in its timestamp: still the free landing the log cannot explain
            local unexplained =
                log:gsub("(\n%[3%.90%][^\n]*Aura faded: {SpellID: 900020})", "%1" .. line("3.90") .. requeue, 1)
            assert.has_error(function()
                replay.new(unexplained, H, O)
            end, "the free lunge at 3.9 queues no aura")
        end
    )

    -- a queued strike the rage no longer covers at its swing falls off (Fury's log, 132.86: its queue aura fades, a white
    -- swing, no paid cast): IsCurrentSpell clears there, as wowsims's queue aura and the loop harness's fall-off do
    it(
        "unqueues a strike whose queue aura fades with no landing in its timestamp; a landing or re-queue keeps it",
        function()
            local function line(t, tag, cost)
                local b = "{SpellID: 900060" .. (tag and ", Tag: 1}" or "}")
                local c = "(Cost = " .. cost .. ".000, Cast Time = 0s, GCD = 0s, Effective Time = 0s)"
                return ("\n[%s] [Tester (#1)] Casting %s %s"):format(t, b, c)
                    .. ("\n[%s] [Tester (#1)] Completed cast %s"):format(t, b)
            end
            local queued = "\n[%s] [Tester (#1)] Aura gained: {SpellID: 900060, Tag: 1}"
            local faded = "\n[3.90] [Tester (#1)] Aura faded: {SpellID: 900060, Tag: 1}"
            local log = text():gsub("(\n%[2%.00%][^\n]*)", "%1" .. line("2.00", true, 0) .. queued:format("2.05"), 1)
            local function run(s)
                local R = replay.new(s, H, O)
                local W = R.world(setmetatable({ tag = "-u" }, { __index = WO }), 1)
                local obs = observer.new(W, setmetatable({}, { __index = observer.DEFAULTS }))
                at(W, R.pull + 4)
                obs.step(R.pull + 4)
                local got, current = {}, nil
                for _, ev in ipairs(W.truth) do
                    if ev.spell == 900060 then
                        got[#got + 1] = { ev.kind, math.floor((ev.t - R.pull) * 100 + 0.5) }
                    end
                end
                for i = 1, obs.s.n do
                    if obs.s.ev[i] == "@current" and obs.s.a1[i] == 900060 then
                        current = obs.s.a2[i]
                    end
                end
                return got, current
            end
            -- the fade, then the white swing, nothing paid: unqueued at the fade
            local fell = log:gsub("(\n%[3%.90%] [^\n]*Completed cast {OtherID: 3)", faded .. "%1", 1)
            local got, current = run(fell)
            assert.are.same({ { "queue", 200 }, { "unqueue", 390 } }, got)
            assert.is_false(current)
            -- a re-queue press later in the fade's timestamp keeps its queue
            local requeue = line("3.90", true, 0) .. queued:format("3.95") -- after the 3.90 fade of 900020
            local requeued = fell:gsub("(\n%[3%.90%][^\n]*Aura faded: {SpellID: 900020})", "%1" .. requeue, 1)
            got, current = run(requeued)
            assert.are.same({ { "queue", 200 }, { "unqueue", 390 }, { "queue", 390 } }, got)
            assert.is_true(current)
            -- the fade, its paid landing, a re-queue (Protection's log, 106.62): one unqueue (the landing's), still queued
            local landed = log:gsub("(\n%[3%.90%][^\n]*Dodge)", "%1" .. faded .. line("3.90", false, 9), 1)
                :gsub("(\n%[3%.90%][^\n]*Aura faded: {SpellID: 900020})", "%1" .. requeue, 1)
            got, current = run(landed)
            assert.are.same({ { "queue", 200 }, { "unqueue", 390 }, { "cast", 390 }, { "queue", 390 } }, got)
            assert.is_true(current)
        end
    )

    it("replays a free cast followed only by another aura's fade in its timestamp as a queueing press", function()
        local b, c = "{SpellID: 900060}", "(Cost = 0.000, Cast Time = 0s, GCD = 0s, Effective Time = 0s)"
        local press = ("\n[3.90] [Tester (#1)] Casting %s %s\n[3.90] [Tester (#1)] Completed cast %s"):format(b, c, b)
        -- the press, then the 3.90 fade of 900020 (no queue aura fades: nothing landed), then its queue aura
        local log = text():gsub("(\n%[3%.90%][^\n]*Dodge)", "%1" .. press, 1):gsub(
            "(\n%[3%.90%][^\n]*Aura faded: {SpellID: 900020})",
            "%1\n[3.95] [Tester (#1)] Aura gained: {SpellID: 900060, Tag: 1}",
            1
        )
        local R = replay.new(log, H, O)
        local W = at(R.world(setmetatable({ tag = "-q" }, { __index = WO }), 1), R.pull + 4)
        local got = {}
        for _, ev in ipairs(W.truth) do
            if ev.spell == 900060 then
                got[#got + 1] = { ev.kind, math.floor((ev.t - R.pull) * 100 + 0.5) }
            end
        end
        assert.are.same({ { "queue", 390 } }, got)
    end)

    it("replays a partial block on us as the client's BLOCK_REDUCED wound, our health untouched", function()
        local line =
            "[0.10] [Target 1] [Tester (#1)] {OtherID: 3, Tag: 1} Block for 40 damage (SpellSchool: 1). (Threat: 40)"
        local R = replay.new(text():gsub("(\n%[0%.10%][^\n]*)", "%1\n" .. line, 1), H, O)
        local W = R.world(setmetatable({ tag = "-b" }, { __index = WO }), 1)
        local h = W.ents[1].health
        at(W, R.pull + 0.2)
        local got = {}
        for _, ev in ipairs(W.truth) do
            if ev.kind == "swing" and ev.dst == W.ents[1] then
                got[#got + 1] = { ev.act, ev.flag, ev.amount }
            end
        end
        assert.are.same({ { "WOUND", "BLOCK_REDUCED", 40 } }, got)
        assert.are.equal(h, W.ents[1].health)
    end)
end)

describe("the replay's swing intake: weapon damage and spell schools from the log (L2343)", function()
    local HEAD = "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63"
    local function swing(t, tag, word, amount)
        return ("[%.2f] [Tester (#1)] [Target 1] {OtherID: 3, Tag: %d} %s for %.3f damage (SpellSchool: 1)."):format(
            t,
            tag,
            word,
            amount
        )
    end

    -- a single-wield log: `n` plain main-hand hits 275.4 .. 484.2 (from 1.00 s, 0.5 s apart), then a crit, a glance and
    -- a block (not the weapon's plain range); `extra` lines after
    local function hits(n, extra)
        local out = { HEAD }
        for k = 1, n do
            out[#out + 1] = swing(0.5 + 0.5 * k, k % 2 == 0 and 1 or 14, "Hit", k == n and 484.2 or 275.4 + k)
        end
        out[#out + 1] = swing(0.6 + 0.5 * n, 14, "Crit", 900)
        out[#out + 1] = swing(0.7 + 0.5 * n, 1, "Glance", 120)
        out[#out + 1] = swing(0.8 + 0.5 * n, 14, "Block", 90)
        for _, l in ipairs(extra or {}) do
            out[#out + 1] = l
        end
        return table.concat(out, "\n")
    end
    local function weapons(text)
        return replay.new(text, H, O).world(setmetatable({ tag = "-w" }, { __index = WO }), 1).ents[1].weapons
    end

    it("gives a single-wield world the log's main-hand plain hits as its weapon damage, rounded outward", function()
        assert.are.equal(10, replay.MIN_HITS)
        assert.are.same({ { 276, 485, 0.5 } }, weapons(hits(replay.MIN_HITS)))
    end)

    it("keeps the content's weapon damage for a dual-wield log (the off hand is not read: L2394)", function()
        assert.are.same({ { 100, 150, 0.5 } }, weapons(hits(replay.MIN_HITS, { swing(9.9, 15, "Hit", 600) })))
    end)

    it("keeps the content's weapon damage for a thin log (fewer plain main-hand hits than replay.MIN_HITS)", function()
        assert.are.same({ { 100, 150, 0.5 } }, weapons(hits(replay.MIN_HITS - 1)))
    end)

    it("gives a spell hit the log's school (a proc's too); a miss stays physical", function()
        local text = table.concat({
            HEAD,
            "[1.00] [Tester (#1)] [Target 1] {SpellID: 27655} Hit for 166.000 damage (SpellSchool: 4). (Threat: 132.800)",
            "[1.50] [Tester (#1)] [Target 1] {SpellID: 900001} Crit for 300.000 damage (SpellSchool: 2). (Threat: 300.000)",
            "[2.00] [Tester (#1)] [Target 1] {SpellID: 900001} Miss (SpellSchool: 2). (Threat: 0.000)",
        }, "\n")
        assert.are.equal(4, replay.parse(text).ev[1].school)
        local R = replay.new(text, H, O)
        local W = at(R.world(setmetatable({ tag = "-sch" }, { __index = WO }), 1), R.pull + 3)
        local got = {}
        for _, ev in ipairs(W.truth) do
            if ev.kind == "spell" and ev.src == W.ents[1] then
                got[#got + 1] = { ev.act, ev.school }
            end
        end
        assert.are.same({ { "WOUND", 4 }, { "WOUND", 2 }, { "MISS", 1 } }, got)
    end)
end)

describe("the replay's move-only casts (an ability's `movesOnly`)", function()
    local LOG = table.concat({
        "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
        "[-1.00] [Tester (#1)] Casting {SpellID: 900070} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
        "[-1.00] [Tester (#1)] Completed cast {SpellID: 900070}",
        "[1.00] [Tester (#1)] Casting {SpellID: 900001} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
        "[1.00] [Tester (#1)] Completed cast {SpellID: 900001}",
    }, "\n")
    local HM = {
        Hekili = {
            Class = {
                abilities = {
                    strike = { key = "strike", id = 900001, gcd = "spell" },
                    leap = { key = "leap", id = 900070, cooldown = 15, gcd = "spell", movesOnly = true },
                },
                auras = {},
            },
        },
    }

    it("is a cast in the world (its GCD, its cooldown) but neither a decision nor a next press", function()
        local R = replay.new(LOG, HM, {})
        local keys, casts = {}, {}
        for i, d in ipairs(R.decisions) do
            keys[i] = d.key
        end
        for i, d in ipairs(R.casts) do
            casts[i] = d.key
        end
        assert.are.same({ "strike" }, keys)
        assert.are.same({ "leap", "strike" }, casts) -- timing.new walks every mapped Casting line by R.casts' index
        assert.are.equal("strike", R.next(R.pull - 2))
        local W = at(R.world(setmetatable({ tag = "-mv" }, { __index = WO }), 1), R.pull)
        local leap
        for _, ev in ipairs(W.truth) do
            leap = leap or (ev.kind == "cast" and ev.spell == 900070 and ev)
        end
        assert.is_truthy(leap)
        assert.is_true(math.abs(leap.gcd - 1.5) < 1e-3)
        assert.is_true(math.abs(leap.cd - 15) < 1e-3)
    end)
end)

describe("the replay's rank keys (an ability's `rank`)", function()
    local LOG = table.concat({
        "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
        "[1.00] [Tester (#1)] Casting {SpellID: 900001} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
        "[1.00] [Tester (#1)] Completed cast {SpellID: 900001}",
        "[8.00] [Tester (#1)] Casting {SpellID: 900005} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
        "[8.00] [Tester (#1)] Completed cast {SpellID: 900005}",
    }, "\n")
    -- `strike`: ranks 900001 and 900005; `strike_rank1` casts rank 1 (its id the original's own); `strike_guard`, a
    -- variant without a rank (a defensive's key: the spell's IDs), never takes a cast
    local HR = {
        Hekili = {
            Class = {
                abilities = {
                    strike = { key = "strike", id = 900001, copy = { 900005 }, cooldown = 6, gcd = "spell" },
                    strike_guard = {
                        key = "strike_guard",
                        id = 900001,
                        copy = { 900005 },
                        variantOf = "strike",
                        cooldown = 6,
                        gcd = "spell",
                    },
                    strike_rank1 = {
                        key = "strike_rank1",
                        id = 900001,
                        variantOf = "strike",
                        rank = 1,
                        cooldown = 6,
                        gcd = "spell",
                    },
                },
                auras = {},
            },
        },
    }

    it(
        "scores a logged cast of its own id as the rank key, the world's cooldown on every rank the original's",
        function()
            local R = replay.new(LOG, HR, {})
            local keys = {}
            for i, d in ipairs(R.decisions) do
                keys[i] = d.key
            end
            assert.are.same({ "strike_rank1", "strike" }, keys)
            local W = at(R.world(setmetatable({ tag = "-rk" }, { __index = WO }), 1), R.pull + 1.5)
            local cast
            for _, ev in ipairs(W.truth) do
                cast = cast or (ev.kind == "cast" and ev.spell == 900001 and ev)
            end
            assert.is_truthy(cast)
            assert.are.same({ 900001, 900005 }, cast.ids) -- the client answers the cooldown on both ranks
            assert.is_true(math.abs(cast.cd - 6) < 1e-3)
        end
    )
end)

describe("the replay's casts: tags, items, pets, totems", function()
    local LOG = table.concat({
        "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
        "[-1.00] [Tester (#1)] Casting {SpellID: 900005} (Cost = 0.000, Cast Time = 0s, GCD = 1s, Effective Time = 1s)",
        "[-1.00] [Tester (#1)] Completed cast {SpellID: 900005}",
        "[0.50] [Tester (#1)] Casting {SpellID: 900005, Tag: 1} (Cost = 0.000, Cast Time = 0s, GCD = 0s, Effective Time = 0s)",
        "[0.50] [Tester (#1)] Completed cast {SpellID: 900005, Tag: 1}",
        "[1.00] [Tester (#1)] Casting {ItemID: 800001} (Cost = 0.000, Cast Time = 0s, GCD = 0s, Effective Time = 0s)",
        "[1.00] [Tester (#1)] Completed cast {ItemID: 800001}",
        "[2.00] [Tester (#1) - Wolf] Casting {SpellID: 900001} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
        "[2.00] [Tester (#1) - Wolf] Completed cast {SpellID: 900001}",
        "[3.00] [Tester (#1)] Casting {ItemID: 800003} (Cost = 0.000, Cast Time = 0s, GCD = 0s, Effective Time = 0s)",
        "[3.00] [Tester (#1)] Completed cast {ItemID: 800003}",
    }, "\n")
    local HT = {
        Hekili = {
            Class = {
                abilities = {
                    strike = { key = "strike", id = 900001, gcd = "spell" },
                    fire_post = { key = "fire_post", id = 900005, gcd = "totem" },
                    rune = { key = "rune", id = -101, items = { 800002, 800001 }, cooldown = 120, gcd = "off" },
                    -- L481: an item whose use spell the kit names (`copy`): the client's success of that spell
                    tonic = {
                        key = "tonic",
                        id = -102,
                        copy = { 900077 },
                        items = { 800003 },
                        cooldown = 120,
                        gcd = "off",
                    },
                },
                auras = {},
            },
        },
    }
    local OT = { procs = { ["900005:1"] = true }, totems = { fire_post = { 1, 300 } } }

    it("drops only the proc's tag, maps an item cast, skips a pet's, summons a totem", function()
        local R = replay.new(LOG, HT, OT)
        local keys = {}
        for i, d in ipairs(R.decisions) do
            keys[i] = d.key
        end
        assert.are.same({ "fire_post", "rune", "tonic" }, keys)
        local W = at(R.world(setmetatable({ tag = "-t" }, { __index = WO }), 1), R.pull + 1.5)
        local us = W.ents[1]
        local tt = W.totem(us, 1)
        assert.are.equal(900005, tt and tt.spell)
        assert.is_true(math.abs(us.cdUntil.rune - (R.pull + 1 + 120)) < 1e-3)
        local casts = 0
        for _, ev in ipairs(W.truth) do
            casts = casts + (ev.kind == "cast" and 1 or 0)
        end
        assert.are.equal(1, casts) -- the totem's; the proc, the item and the pet emit none
        W.run(R.pull + 3.5)
        local use
        for _, ev in ipairs(W.truth) do
            use = use or (ev.kind == "cast" and ev.spell == 900077 and ev)
        end
        assert.is_truthy(use) -- the item with a named use spell: its success, as the client sends it
        assert.is_true(math.abs(us.cdUntil.tonic - (R.pull + 3 + 120)) < 1e-3)
    end)
end)

-- A totem stands only after its cast's own spend, the log's next line (REPIN-135-SHAMAN): between the two a spell that needs
-- it would answer usable on the mana the cast has just used.
describe("the replay's totem and its cast's spend", function()
    it("summons after the spend", function()
        local LOG = table.concat({
            "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
            "[1.00] [Tester (#1)] Casting {SpellID: 900005} (Cost = 650.000, Cast Time = 0s, GCD = 1s, Effective Time = 1s)",
            "[1.00] [Tester (#1)] Completed cast {SpellID: 900005}",
            "[1.00] [Tester (#1)] Spent 650.000 mana from {SpellID: 900005} (672.000 --> 22.000) of 5000 total.",
        }, "\n")
        local H = {
            Hekili = {
                Class = { abilities = { fire_post = { key = "fire_post", id = 900005, gcd = "totem" } }, auras = {} },
            },
        }
        local R = replay.new(LOG, H, { totems = { fire_post = { 1, 300 } } })
        local W = at(
            R.world(setmetatable({ tag = "-t", power = { type = 0, max = 5000 } }, { __index = WO }), 1),
            R.pull + 1.5
        )
        local spent, stood
        for i, ev in ipairs(W.truth) do
            spent = spent or (ev.cost and i)
            stood = stood or (ev.kind == "totem" and i)
        end
        assert.is_true(spent ~= nil and stood ~= nil and spent < stood)
    end)
end)

-- A ranked item (one ability, its `items` and their use spells in `copy`, same order): a logged use of a rank emits that
-- rank's use spell, so the belief credits the rank used (the mana gems).
describe("the replay's ranked item use", function()
    local LOG = table.concat({
        "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
        "[1.00] [Tester (#1)] Casting {ItemID: 800005} (Cost = 0.000, Cast Time = 0s, GCD = 0s, Effective Time = 0s)",
        "[1.00] [Tester (#1)] Completed cast {ItemID: 800005}",
        "[3.00] [Tester (#1)] Casting {ItemID: 800004} (Cost = 0.000, Cast Time = 0s, GCD = 0s, Effective Time = 0s)",
        "[3.00] [Tester (#1)] Completed cast {ItemID: 800004}",
    }, "\n")
    local HR = {
        Hekili = {
            Class = {
                abilities = {
                    strike = { key = "strike", id = 900001, gcd = "spell" },
                    gem = {
                        key = "gem",
                        id = -103,
                        copy = { 900078, 900079 },
                        items = { 800004, 800005 },
                        cooldown = 1,
                        gcd = "off",
                    },
                },
                auras = {},
            },
        },
    }

    it("emits the use spell of the rank the log used", function()
        local R = replay.new(LOG, HR, {})
        local W = at(R.world(setmetatable({ tag = "-rk" }, { __index = WO }), 1), R.pull + 4)
        local got = {}
        for _, ev in ipairs(W.truth) do
            if ev.kind == "cast" then
                got[#got + 1] = ev.spell
            end
        end
        assert.are.same({ 900079, 900078 }, got)
    end)
end)

-- Fix 31 G4: an item use the kit does not map is still our cast to the client (its UNIT_SPELLCAST_SUCCEEDED, of a
-- spell no ability has), so its outcome a travel later is not our pending cast's to claim (Rows.lua's another()).
describe("the replay's unmapped item use", function()
    local LOG = table.concat({
        "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
        "[0.00] [Tester (#1)] Casting {ItemID: 800009} (Cost = 0.000, Cast Time = 1s, GCD = 0s, Effective Time = 1s)",
        "[1.00] [Tester (#1)] Completed cast {ItemID: 800009}",
        "[1.00] [Tester (#1)] Casting {SpellID: 900001} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
        "[1.00] [Tester (#1)] Completed cast {SpellID: 900001}",
        "[2.43] [Tester (#1)] [Target 1] {ItemID: 800009} Miss (SpellSchool: 4). (Threat: 0.000)",
    }, "\n")

    it("emits its success as a cast of no ability's spell, then ours, then its outcome", function()
        local R = replay.new(LOG, H, O)
        local W = at(R.world(WO, 1), R.pull + 3)
        local got = {}
        for _, ev in ipairs(W.truth) do
            if ev.kind == "cast" or ev.kind == "castStart" or ev.kind == "spell" then
                got[#got + 1] = ev.kind .. ":" .. tostring(ev.spell or ev.act)
            end
        end
        assert.are.same({ "cast:" .. replay.UNMAPPED_SPELL, "cast:900001", "spell:MISS" }, got)
        assert.is_nil(H.Hekili.Class.abilities[replay.UNMAPPED_SPELL])
    end)
end)

-- Fix 31 G5: our pet's power lines ("<Name> (#1) - <Pet>") are its pool's truth, as the log's after-values are ours:
-- the world's pet follows them (no modelled regen), the client's UnitPower("pet") answers them, and they are never ours.
describe("the replay's pet power", function()
    local observer = require("Game.harness.observer")
    local LOG = table.concat({
        "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
        "[1.00] [Tester (#1) - Imp] Spent 115.000 mana from {SpellID: 900070} (2000.000 --> 1885.000) of 2000 total.",
        "[1.10] [Tester (#1) - Imp] Gained 1.700 mana from {OtherID: 2, Tag: 2} (1885.000 --> 1886.700) of 2000 total.",
        "[2.00] [Tester (#1) - Imp] Spent 115.000 mana from {SpellID: 900070} (1886.700 --> 1771.700) of 2000 total.",
    }, "\n")

    it("moves the world's pet to each logged after-value and answers it to the client", function()
        local p = replay.parse(LOG)
        assert.is_nil(replay.manaRegen(p.ev)) -- the pet's regen lines are not our mana's
        local R = replay.new(LOG, H, O)
        local wo = setmetatable({ pet = { pt = 0, max = 2000, regen = 50, tick = 2 } }, { __index = WO })
        local W = R.world(wo, 1)
        local us = W.ents[1]
        local obs = observer.new(W, setmetatable({}, { __index = observer.DEFAULTS }))
        W.run(R.pull + 1.5)
        assert.is_true(math.abs(us.pet.power - 1886.7) < 1e-9)
        W.run(R.pull + 5)
        obs.step(R.pull + 5)
        assert.is_true(math.abs(us.pet.power - 1771.7) < 1e-9) -- no modelled regen on top
        local got = {}
        for i = 1, obs.s.n do
            if obs.s.ev[i] == "@petPower" then
                got[#got + 1] = obs.s.a1[i]
            end
        end
        assert.are.same({ 1885, 1886.7, 1771.7 }, got)
        assert.are.equal(0, us.power0) -- our own pool untouched
    end)
end)

describe("an item's buff in the log", function()
    local LOG = table.concat({
        "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
        "[1.00] [Tester (#1)] Aura gained: {ItemID: 900200}",
        '[1.00] [Tester (#1)] Gained {"Spirit": 72.000,} from {ItemID: 900200}.',
        "[3.00] [Tester (#1)] Aura faded: {ItemID: 900200}",
        "[3.10] [Tester (#1)] Aura gained: {ItemID: 900201}", -- no regen entry names this one
    }, "\n")
    local CLASS = {
        abilities = {},
        auras = { charm = { id = 900080, duration = 15 } },
        resources = { mana = { state = { regenMult = { { aura = "charm", item = 900200, spirit = 2 } } } } },
    }

    it("applies the aura a regen entry's `item` names over the log's window, as a buff the client sees", function()
        local R = replay.new(LOG, { Hekili = { Class = CLASS } }, {})
        local W = R.world(WO, 1)
        local us = W.ents[1]
        assert.is_nil(at(W, R.pull + 0.5) and us.auras[900080])
        local a = at(W, R.pull + 2) and us.auras[900080]
        assert.is_table(a)
        assert.is_true(math.abs(a.expires - (R.pull + 3)) < 0.01) -- the log's fade, not the declared 15 s
        local shown
        for _, ev in ipairs(W.truth) do
            shown = shown or (ev.kind == "aura" and ev.aura == 900080)
        end
        assert.is_true(shown)
        assert.is_nil(at(W, R.pull + 4) and us.auras[900080])
    end)

    it("skips an item's aura line no regen entry names", function()
        local R = replay.new(LOG, H, O) -- no resources: nothing names the item
        local W = R.world(WO, 1)
        assert.are.same({}, at(W, R.pull + 2).ents[1].auras)
    end)
end)

describe("the replay's channels and hard casts (central fix 22, gap BC)", function()
    local LOG = table.concat({
        "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 15 s target 63",
        "[0.00] [Tester (#1)] Casting {SpellID: 900060} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
        "[0.00] [Tester (#1)] Completed cast {SpellID: 900060}",
        "[0.00] [Target 1] Aura gained: {SpellID: 900060}",
        "[1.00] [Tester (#1)] [Target 1] {SpellID: 900060} tick Hit for 50.000 damage (SpellSchool: 64). (Threat: 50.000)",
        "[2.00] [Tester (#1)] [Target 1] {SpellID: 900060} tick Hit for 50.000 damage (SpellSchool: 64). (Threat: 50.000)",
        "[2.50] [Target 1] Aura faded: {SpellID: 900060}",
        "[2.50] [Tester (#1)] Casting {SpellID: 900061} (Cost = 0.000, Cast Time = 2s, GCD = 1.5s, Effective Time = 2s)",
        "[4.50] [Tester (#1)] Completed cast {SpellID: 900061}",
        "[5.00] [Tester (#1)] Casting {SpellID: 900062} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
        "[5.00] [Tester (#1)] Completed cast {SpellID: 900062}",
        "[9.00] [Tester (#1)] Casting {SpellID: 900060} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
        "[9.00] [Tester (#1)] Completed cast {SpellID: 900060}",
        "[9.00] [Target 1] Aura gained: {SpellID: 900060}",
        "[14.00] [Target 1] Aura faded: {SpellID: 900060}",
    }, "\n")
    local HC = {
        Hekili = {
            Class = {
                abilities = {
                    beam = { key = "beam", id = 900060, cast = 5, channeled = true, gcd = "spell" },
                    bolt = { key = "bolt", id = 900061, cast = 2, gcd = "spell" },
                    drain = { key = "drain", id = 900062, cast = 3, channeled = true, gcd = "spell" },
                },
                auras = {},
            },
        },
    }

    -- L2142: the client's channel end is its full length (the beam's natural 5 s run at 9.00; UnitChannelInfo in game):
    -- the clip at 2.50 only stops it early
    it("feeds a channel's start (full length), its stop at the fade (else its length), a cast's START", function()
        local R = replay.new(LOG, HC)
        local W = at(R.world(WO, 1), R.pull + 15)
        local s = require("Game.harness.observer").observe(W, require("Game.harness.observer").DEFAULTS)
        local function rel(ms)
            return ms and ("%.2f"):format(ms / 1000 - R.pull) or "nil"
        end
        local out = {}
        for i = 1, s.n do
            local ev = s.ev[i]
            local head = ("%.2f %s"):format(s.t[i] - R.pull, ev)
            if ev == "@casting" or ev == "@channel" then
                out[#out + 1] = head .. " " .. rel(s.a1[i]) .. " " .. rel(s.a2[i]) .. " " .. tostring(s.a3[i])
            elseif ev:match("^UNIT_SPELLCAST") and ev ~= "UNIT_SPELLCAST_SENT" and s.a1[i] == "player" then
                out[#out + 1] = head .. " " .. tostring(s.a3[i])
            end
        end
        assert.are.same({
            "0.00 @channel 0.00 5.00 900060",
            "0.00 UNIT_SPELLCAST_CHANNEL_START 900060",
            "0.00 UNIT_SPELLCAST_SUCCEEDED 900060",
            "2.50 @channel nil nil nil",
            "2.50 UNIT_SPELLCAST_CHANNEL_STOP 900060",
            "2.50 @casting 2.50 4.50 nil",
            "2.50 UNIT_SPELLCAST_START 900061",
            "4.50 @casting nil nil nil",
            "4.50 UNIT_SPELLCAST_SUCCEEDED 900061",
            "4.50 UNIT_SPELLCAST_STOP 900061",
            "5.00 @channel 5.00 8.00 900062",
            "5.00 UNIT_SPELLCAST_CHANNEL_START 900062",
            "5.00 UNIT_SPELLCAST_SUCCEEDED 900062",
            "8.00 @channel nil nil nil",
            "8.00 UNIT_SPELLCAST_CHANNEL_STOP 900062",
            "9.00 @channel 9.00 14.00 900060",
            "9.00 UNIT_SPELLCAST_CHANNEL_START 900060",
            "9.00 UNIT_SPELLCAST_SUCCEEDED 900060",
            "14.00 @channel nil nil nil",
            "14.00 UNIT_SPELLCAST_CHANNEL_STOP 900060",
        }, out)
    end)
end)

describe("the replay's cooldowns: the engine's, a shared category's, the log's", function()
    local LOG = table.concat({
        "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 20 s target 63",
        "[0.00] [Tester (#1)] Casting {SpellID: 900051} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
        "[0.00] [Tester (#1)] Completed cast {SpellID: 900051}",
        "[1.50] [Tester (#1)] Casting {SpellID: 900060} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
        "[1.50] [Tester (#1)] Completed cast {SpellID: 900060}",
        "[9.50] [Tester (#1)] Casting {SpellID: 900060} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
        "[9.50] [Tester (#1)] Completed cast {SpellID: 900060}",
        "[12.00] [Tester (#1)] Casting {SpellID: 900052} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
        "[12.00] [Tester (#1)] Completed cast {SpellID: 900052}",
        "[15.00] [Tester (#1)] Casting {SpellID: 900052} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
        "[15.00] [Tester (#1)] Completed cast {SpellID: 900052}",
    }, "\n")
    local function talented() -- a talent-shortened cooldown: the kit's function, the engine's answer
        return 6
    end
    local HC = {
        Hekili = {
            Class = {
                abilities = {
                    shock_a = { key = "shock_a", id = 900050, copy = { 900051 }, cooldown = talented, gcd = "spell" },
                    shock_b = { key = "shock_b", id = 900052, cooldown = talented, gcd = "spell" },
                    quake = { key = "quake", id = 900060, cooldown = talented, gcd = "spell" },
                },
                auras = {},
            },
            State = {
                action = setmetatable({}, {
                    __index = function(_, k)
                        assert(k ~= "quake", "the engine cannot say") -- quake falls back to the log's spacing
                        return { cooldown = 5 } -- Reverberation-like: 6 s less a talent's 1 s
                    end,
                }),
            },
        },
    }

    it("passes the engine's talent-modified cooldown, a category's on every member, the log's spacing else", function()
        local R = replay.new(LOG, HC, { shared = { shock_a = "shock_b", shock_b = { "shock_a" } } })
        local W = at(R.world(setmetatable({ tag = "-cd" }, { __index = WO }), 1), R.pull + 10)
        local us, casts = W.ents[1], {}
        for _, ev in ipairs(W.truth) do
            if ev.kind == "cast" then
                casts[#casts + 1] = ev
            end
        end
        assert.are.equal(3, #casts)
        assert.are.same({ 900051, { 900050, 900051, 900052 } }, { casts[1].spell, casts[1].ids })
        -- less its line's place in its timestamp, n x replay.EPS by construction (the ready-time ruling), not float order:
        -- the cast's cooldown runs from the timestamp's start, so do not "fix" the subtraction
        assert.is_true(math.abs(casts[1].cd - 5) < 1e-5)
        assert.is_true(math.abs(us.cdUntil.shock_a - (R.pull + 5)) < 1e-3)
        assert.is_true(math.abs(us.cdUntil.shock_b - (R.pull + 5)) < 1e-3) -- the category: both together
        assert.are.same({ 8, { 900060 } }, { tonumber(("%.4f"):format(casts[2].cd)), casts[2].ids })
        -- the engine's 5 s capped at the log's 3 s spacing: wowsims did cast it that soon
        at(W, R.pull + 13)
        local last
        for _, ev in ipairs(W.truth) do
            last = ev.kind == "cast" and ev or last
        end
        assert.are.same({ 900052, 3 }, { last.spell, tonumber(("%.4f"):format(last.cd)) })
        local plain = replay.new(LOG, HC) -- no category: only the cast's own ranks
        W = at(plain.world(setmetatable({ tag = "-cd2" }, { __index = WO }), 1), plain.pull + 1)
        for _, ev in ipairs(W.truth) do
            if ev.kind == "cast" then
                assert.are.same({ 900050, 900051 }, ev.ids)
            end
        end
        assert.is_nil(W.ents[1].cdUntil.shock_b)
    end)

    it("reads a state-dependent cooldown at each cast from the run's instance, reset to now first", function()
        local log = table.concat({
            "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 20 s target 63",
            "[0.00] [Tester (#1)] Aura gained: {SpellID: 900010}",
            "[1.00] [Tester (#1)] Casting {SpellID: 900070} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
            "[1.00] [Tester (#1)] Completed cast {SpellID: 900070}",
            "[5.00] [Tester (#1)] Aura faded: {SpellID: 900010}",
            "[11.00] [Tester (#1)] Casting {SpellID: 900070} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
            "[11.00] [Tester (#1)] Completed cast {SpellID: 900070}",
        }, "\n")
        -- the engine's shape (Abilities.lua): the kit's function in `funcs`, `cooldown` its answer in the state now,
        -- here the boot state's: not in the form yet, so the out-of-form 0
        local gust = setmetatable({ key = "gust", id = 900070, gcd = "spell", funcs = {} }, {
            __index = function(t, k)
                return t.funcs[k] and t.funcs[k]()
            end,
        })
        gust.funcs.cooldown = function()
            return 0
        end
        local HF = {
            Hekili = {
                Class = { abilities = { gust = gust }, auras = {} },
                State = { action = { gust = { cooldown = 0 } } },
            },
        }
        local W
        local fresh = false
        local TH = { -- the run's instance: 6 s in the world's form 1, answered only after a reset to now
            Hekili = {
                State = {
                    reset = function()
                        fresh = true
                    end,
                    action = setmetatable({}, {
                        __index = function()
                            local v = fresh and W.ents[1].form == 1 and 6 or 0
                            fresh = false
                            return { cooldown = v }
                        end,
                    }),
                },
            },
        }
        local R = replay.new(log, HF, { forms = { 900010 } })
        W = R.world(setmetatable({ tag = "-fn" }, { __index = WO }), 1, TH)
        at(W, R.pull + 2)
        local us = W.ents[1]
        local function lastCast()
            local last
            for _, ev in ipairs(W.truth) do
                last = ev.kind == "cast" and ev or last
            end
            return last
        end
        -- cast in the form: the in-form 6 s (the log's 10 s spacing caps nothing)
        assert.are.equal(6, tonumber(("%.4f"):format(lastCast().cd)))
        assert.is_true(math.abs(us.cdUntil.gust - (R.pull + 1 + 6)) < 1e-3)
        at(W, R.pull + 12)
        assert.are.equal(0, us.form)
        assert.are.equal(0, lastCast().cd) -- out of the form: no cooldown
        assert.is_true(math.abs(us.cdUntil.gust - (R.pull + 1 + 6)) < 1e-3)
    end)

    it("a form's higher rank (its copy ID) in the log enters the form: every rank maps", function()
        local log = table.concat({
            "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 20 s target 63",
            "[0.00] [Tester (#1)] Aura gained: {SpellID: 900081}",
        }, "\n")
        local HR = {
            Hekili = {
                Class = {
                    abilities = { stance_r = { key = "stance_r", id = 900080, copy = { 900081 }, gcd = "off" } },
                    auras = {},
                },
            },
        }
        local R = replay.new(log, HR, { forms = { 900080 } })
        local W = R.world(setmetatable({ tag = "-rank" }, { __index = WO }), 1)
        at(W, 0.05)
        assert.are.equal(1, W.ents[1].form)
    end)

    it("caps the run instance's answer at the log's spacing (replay-fncd M3)", function()
        local log = table.concat({
            "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 20 s target 63",
            "[1.00] [Tester (#1)] Casting {SpellID: 900070} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
            "[1.00] [Tester (#1)] Completed cast {SpellID: 900070}",
            "[4.00] [Tester (#1)] Casting {SpellID: 900070} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
            "[4.00] [Tester (#1)] Completed cast {SpellID: 900070}",
        }, "\n")
        local gust = { -- a raw function cooldown (a stand-in's): no boot value, the log's spacing is its cap
            key = "gust",
            id = 900070,
            gcd = "spell",
            cooldown = function()
                return 6
            end,
        }
        local HF = { Hekili = { Class = { abilities = { gust = gust }, auras = {} }, State = { action = {} } } }
        local TH = { -- answers 6 s at every cast: wowsims cast it 3 s apart, so the log's spacing wins
            Hekili = { State = { reset = function() end, action = { gust = { cooldown = 6 } } } },
        }
        local R = replay.new(log, HF)
        local W = at(R.world(setmetatable({ tag = "-fn3" }, { __index = WO }), 1, TH), R.pull + 2)
        local first
        for _, ev in ipairs(W.truth) do
            first = first or ev.kind == "cast" and ev
        end
        assert.are.equal(3, tonumber(("%.4f"):format(first.cd)))
    end)
end)

describe("the replay's position", function()
    local f = assert(io.open("tests/Game/harness/fixtures/wowsims_move.log", "rb"))
    local log = f:read("*a")
    f:close()

    it("reads the Movement aura's stacks as our yards to the target, its fade as no news", function()
        local moves = {}
        for _, e in ipairs(replay.parse(log).ev) do
            if e.kind == "move" then
                moves[#moves + 1] = e.distance
            end
            assert.is_not_equal("stacks", e.kind) -- an OtherID aura's stacks are no spell's
        end
        assert.are.same({ 11, 10, 9, 8, 7, 6, 5 }, moves)
    end)

    it("starts at the request's distance and steps it on the log's moves", function()
        local R = replay.new(log, H, { distance = 25 })
        local W = R.world(WO, 1)
        assert.are.equal(25, at(W, 0.05).distance)
        assert.are.equal(11, at(W, replay.PULL + 0.515).distance)
        assert.are.equal(5, at(W, replay.PULL + 2).distance)
        local n = 0
        for _, ev in ipairs(W.truth) do
            n = n + (ev.kind == "move" and 1 or 0)
        end
        assert.are.equal(8, n)
        assert.is_nil(replay.new(log, H).world(WO, 1).distance) -- no request distance: no positions until a move
    end)
end)

describe("the replay's pools (replay.pools)", function()
    local function pools(lines)
        local out = { "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63" }
        for _, l in ipairs(lines) do
            out[#out + 1] = l
        end
        return replay.pools(replay.parse(table.concat(out, "\n")).ev)
    end
    local GAIN = "[-3.60] [Tester (#1)] Gained 379.500 mana from {OtherID: 21} (5690.200 --> 6069.700) of 6070 total."
    local CAPPED =
        "[-3.50] [Tester (#1)] Gained 1.200 mana from {OtherID: 2, Tag: 1} (6069.700 --> 6069.700) of 6070 total."

    it("takes a capped regen line's value as the pool: the log prints its total rounded (rp-wlk r2)", function()
        local start0, maxOf = pools({ GAIN, CAPPED })
        assert.are.equal(5690.2, start0[0])
        assert.is_true(math.abs(maxOf[0] - 6069.7) < 1e-9)
    end)

    it("follows a maximum that moves before the pull, not one that moves in the fight (WLK-120)", function()
        local _, maxOf = pools({
            "[-3.60] [Tester (#1)] Spent 370.000 mana from {SpellID: 11661} (6060.200 --> 5690.200) of 5690 total.",
            GAIN,
        })
        assert.are.equal(6070, maxOf[0])
        _, maxOf = pools({
            "[-3.60] [Tester (#1)] Spent 370.000 mana from {SpellID: 11661} (6060.200 --> 5690.200) of 5690 total.",
            "[9.00] [Tester (#1)] Gained 379.500 mana from {OtherID: 21} (5690.200 --> 6069.700) of 6070 total.",
        })
        assert.are.equal(5690, maxOf[0])
    end)

    it("keeps the printed total with no capped line, or a capped one at a moved maximum", function()
        local _, maxOf = pools({ GAIN })
        assert.are.equal(6070, maxOf[0])
        _, maxOf = pools({
            GAIN,
            "[9.00] [Tester (#1)] Gained 1.200 mana from {OtherID: 2, Tag: 1} (6300.000 --> 6300.000) of 6300 total.",
        })
        assert.are.equal(6070, maxOf[0])
    end)
end)

-- L2172 (HAR-1a2): a boosted regen line (Innervate, Evocation) carries ", N of it from regen boosts" before its
-- values; dropping it left the replay's mana flat under the boost (Feral 44.00).
describe("the replay's boosted regen lines", function()
    it("parses '..., N of it from regen boosts (a --> b)' as a power line with its after-value", function()
        local p = replay.parse(table.concat({
            "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
            "[1.00] [Tester (#1)] Gained 11.800 mana from {OtherID: 2, Tag: 1}, 11.640 of it from regen boosts "
                .. "(14.200 --> 26.000) of 4000 total.",
        }, "\n"))
        local e = p.ev[1]
        assert.is_truthy(e, "the boosted line is an event")
        assert.are.same(
            { "power", "mana", 11.8, 14.2, 26, 2, 1, 4000 },
            { e.kind, e.name, e.amount, e.from, e.to, e.other, e.tag, e.total }
        )
    end)
end)

-- ROGUE-112: since wowsims e592b30a0e (energy) and 62ec921027 (mana) a pool's regen ticks are credited when the pool is
-- next read or changed, one line for the ticks since the last credit (", regenerating from S to L in N ticks from F"):
-- the line's time is the read's, each tick's own is F + k(F - S). The truth follows each tick at its own time, as the
-- per-tick lines did, so a lump read late leaves the world's pool short of the game's in between.
describe("the replay's credited regen ticks", function()
    local function parse(line)
        return replay.parse(table.concat({
            "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
            line,
        }, "\n")).ev
    end

    it("splits a credited stretch into one power line a tick, at the tick's own time", function()
        local ev = parse(
            "[0.72] [Tester (#1)] Gained 3.000 energy from {OtherID: 5} (87.000 --> 90.000) of 100 total, "
                .. "regenerating from 0.126865s to 0.426865s in 3 ticks from 0.226865s."
        )
        local got = {}
        for _, e in ipairs(ev) do
            got[#got + 1] = { e.kind, e.name, e.other, e.amount, e.from, e.to, e.total }
            assert.is_true(math.abs(e.t - (0.226865 + 0.1 * (#got - 1))) < 1e-9, "tick " .. #got .. " at its time")
        end
        assert.are.same({
            { "power", "energy", 5, 1, 87, 88, 100 },
            { "power", "energy", 5, 1, 88, 89, 100 },
            { "power", "energy", 5, 1, 89, 90, 100 },
        }, got)
    end)

    it("caps the ticks at the line's after-value (a full pool gains nothing)", function()
        local ev = parse(
            "[0.00] [Tester (#1)] Gained 3.000 energy from {OtherID: 5} (98.500 --> 100.000) of 100 total, "
                .. "regenerating from -0.373135s to -0.073135s in 3 ticks from -0.273135s."
        )
        local got = {}
        for _, e in ipairs(ev) do
            got[#got + 1] = { e.from, e.to }
        end
        assert.are.same({ { 98.5, 99.5 }, { 99.5, 100 }, { 100, 100 } }, got)
        assert.is_true(math.abs(ev[1].t + 0.273135) < 1e-9)
    end)

    -- (review M2) the events stay in time order: a tick before the line's timestamp goes before that timestamp's earlier
    -- lines, so the same-timestamp scans (timing's aura class, the on-next-swing landings) see the whole group
    it("keeps the events in time order around a credit line", function()
        local ev = parse(table.concat({
            "[17.40] [Tester (#1)] Aura faded: {SpellID: 900099}",
            "[17.40] [Tester (#1)] Gained 2.000 energy from {OtherID: 5} (27.000 --> 29.000) of 100 total, "
                .. "regenerating from 17.126865s to 17.326865s in 2 ticks from 17.226865s.",
            "[17.40] [Tester (#1)] Casting {SpellID: 900099, Tag: 2} (Cost = 25.000, Cast Time = 0s, GCD = 1s, "
                .. "Effective Time = 1s) APL: priority 21",
        }, "\n"))
        local got = {}
        for _, e in ipairs(ev) do
            got[#got + 1] = e.kind
        end
        assert.are.same({ "power", "power", "aura", "casting" }, got)
        for i = 2, #ev do
            assert.is_true(ev[i].t >= ev[i - 1].t, "event " .. i .. " at " .. ev[i].t .. " after " .. ev[i - 1].t)
        end
    end)

    -- L2331 (RP0-120): real mana credit lines at wowsims 4348258107 (the scratch re-export's logs; only the unit's name
    -- is Tester). Mana credits at any read and splits at the five-second rule's edge (sim/core/mana.go creditRegenUntil:
    -- a casting line, Tag 1, then a not-casting line, Tag 2; no line spans the edge), so a stretch can start off the
    -- 100 ms tick grid: F - S is then not the tick, and a partial tick's F can lie past the line's own time. Each tick
    -- is at F + k x 100 ms, at most L, and carries the stretch's amount for the time it covers. (The expected values are
    -- strings with a space: the boundary scan reads the digits after a bare decimal point as an ID.)
    local function ticks(ev)
        local got = {}
        for _, e in ipairs(ev) do
            got[#got + 1] = { ("at %.6f"):format(e.t), ("%.3f mana"):format(e.from), ("%.3f mana"):format(e.to), e.tag }
        end
        return got
    end

    it("puts a mana stretch's ticks on the 100 ms grid when it starts between ticks", function()
        -- hunter_beast_mastery_turret.log [5.52]: 0.234282 s; the first tick covers 0.034282 s of it
        local ev = parse(
            "[5.52] [Tester (#1)] Gained 5.330 mana from {OtherID: 2, Tag: 1}, 1.874 of it from regen buffs "
                .. "(2849.795 --> 2855.125) of 3765 total, regenerating from 5.265718s to 5.500000s in 3 ticks from 5.300000s."
        )
        local r = 5.330 / 0.234282
        assert.are.same({
            { "at 5.300000", "2849.795 mana", ("%.3f mana"):format(2849.795 + r * 0.034282), 1 },
            {
                "at 5.400000",
                ("%.3f mana"):format(2849.795 + r * 0.034282),
                ("%.3f mana"):format(2849.795 + r * 0.134282),
                1,
            },
            { "at 5.500000", ("%.3f mana"):format(2849.795 + r * 0.134282), "2855.125 mana", 1 },
        }, ticks(ev))
    end)

    it("keeps a partial tick at the stretch's end, not past the line's time", function()
        -- hunter_beast_mastery_turret.log [5.27]: the tick that would come at 5.3 is credited at the read
        local ev = parse(
            "[5.27] [Tester (#1)] Gained 1.495 mana from {OtherID: 2, Tag: 1}, 0.526 of it from regen buffs "
                .. "(2848.300 --> 2849.795) of 3765 total, regenerating from 5.200000s to 5.265718s in 1 ticks from 5.300000s."
        )
        assert.are.same({ { "at 5.265718", "2848.300 mana", "2849.795 mana", 1 } }, ticks(ev))
        -- paladin_holy_shock.log [33.60]: 51 ticks over 5 s, the 51st (33.1) is the partial past L
        ev = parse(
            "[33.60] [Tester (#1)] Gained 99.188 mana from {OtherID: 2, Tag: 1}, 40.000 of it from regen buffs "
                .. "(3147.306 --> 3246.494) of 4097 total, regenerating from 28.000000s to 33.000000s in 51 ticks from 28.100000s."
        )
        assert.are.equal(51, #ev)
        assert.are.same({ "at 28.100000", "3147.306 mana", "3149.290 mana", 1 }, ticks(ev)[1])
        assert.are.same({ "at 33.000000", "3244.510 mana", "3246.494 mana", 1 }, ticks(ev)[50])
        assert.are.same({ "at 33.000000", "3246.494 mana", "3246.494 mana", 1 }, ticks(ev)[51])
    end)

    it("follows the five-second rule's edge: the casting ticks to it, the not-casting ticks from it", function()
        -- mage_frost.log [19.55]: the rule ends at 18.05, between the 18.0 and 18.1 ticks
        local ev = parse(table.concat({
            "[19.55] [Tester (#1)] Gained 16.183 mana from {OtherID: 2, Tag: 1} (3803.825 --> 3820.008) of 6108 total, "
                .. "regenerating from 17.000000s to 18.050000s in 11 ticks from 17.100000s.",
            "[19.55] [Tester (#1)] Gained 42.376 mana from {OtherID: 2, Tag: 2} (3820.008 --> 3862.384) of 6108 total, "
                .. "regenerating from 18.050000s to 19.500000s in 15 ticks from 18.100000s.",
            "[19.55] [Tester (#1)] Gained 1.461 mana from {OtherID: 2, Tag: 2} (3862.384 --> 3863.846) of 6108 total, "
                .. "regenerating from 19.500000s to 19.550000s in 1 ticks from 19.600000s.",
        }, "\n"))
        local got = ticks(ev)
        assert.are.equal(27, #got)
        assert.are.same({ "at 18.000000", "3817.696 mana", "3819.237 mana", 1 }, got[10])
        assert.are.same({ "at 18.050000", "3819.237 mana", "3820.008 mana", 1 }, got[11]) -- 0.05 s of the 18.1 tick, casting
        assert.are.same({ "at 18.100000", "3820.008 mana", "3821.469 mana", 2 }, got[12]) -- the rest of the 18.1 tick, not casting
        assert.are.same({ "at 19.550000", "3862.384 mana", "3863.846 mana", 2 }, got[27])
        for i = 2, #ev do
            assert.is_true(ev[i].t >= ev[i - 1].t, "event " .. i .. " at " .. ev[i].t .. " after " .. ev[i - 1].t)
        end
    end)
end)

describe("the replay's mana regen (wowsims's regen lines)", function()
    local observer = require("Game.harness.observer")
    local fake = require("Game.State.helpers.fake_api")
    local function line(t, amount, tag)
        return ("[%.2f] [Tester (#1)] Gained %.3f mana from {OtherID: 2, Tag: %d} (100.000 --> 102.200) of 4000 total."):format(
            t,
            amount,
            tag
        )
    end
    local function log(rows)
        local out = { "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63" }
        for _, r in ipairs(rows) do
            out[#out + 1] = line(r[1], r[2], r[3])
        end
        return table.concat(out, "\n")
    end

    it("reads each tag's usual tick a second; a casting rate above the idle one is a boost (casting 0)", function()
        -- not casting 2.2 a tick (one partial 0.132, one boosted 3.1), casting only under a boost (11 a tick)
        local p = replay.parse(
            log({ { 1, 11, 1 }, { 1.1, 11, 1 }, { 3, 0.132, 2 }, { 3.1, 2.2, 2 }, { 3.2, 2.2, 2 }, { 3.3, 3.1, 2 } })
        )
        local idle, casting = replay.manaRegen(p.ev)
        assert.is_true(math.abs(idle - 22) < 1e-9)
        assert.are.equal(0, casting)
        idle, casting = replay.manaRegen(replay.parse(log({ { 1, 0.3, 1 }, { 1.1, 0.3, 1 }, { 7, 2.5, 2 } })).ev)
        assert.is_true(math.abs(idle - 25) < 1e-9 and math.abs(casting - 3) < 1e-9) -- mp5 while casting
        assert.is_nil(replay.manaRegen(replay.parse(log({})).ev))
    end)

    -- REPIN-135-MAGE (mage_arcane_fire.log at f93a490633): Evocation ran past the five-second rule, and its ticks
    -- outnumbered the few idle ones
    it("leaves a buff's regen ticks out of the usual one, unless every tick carries a buff's part", function()
        local head = "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63"
        local buffed = "[3.00] [Tester (#1)] Gained 448.000 mana from {OtherID: 2, Tag: 2}, 416.250 of it from regen buffs "
            .. "(100.000 --> 548.000) of 4000 total, regenerating from 2.000000s to 3.000000s in 10 ticks from 2.100000s."
        local plain = { line(1, 3.175, 1), line(9, 3.175, 2) }
        local idle, casting =
            replay.manaRegen(replay.parse(table.concat({ head, plain[1], buffed, plain[2] }, "\n")).ev)
        assert.is_true(math.abs(idle - 31.75) < 1e-9 and math.abs(casting - 31.75) < 1e-9)
        idle = replay.manaRegen(replay.parse(table.concat({ head, buffed }, "\n")).ev)
        assert.is_true(math.abs(idle - 448) < 1e-9)
    end)

    it("reads the usual tick off an off-grid stretch whose equal middle ticks differ in the last float bits", function()
        -- one 3-tick stretch starting between ticks (a partial first tick, two whole ones): the split shares the
        -- amount by time, so the whole ticks are equal only to 1e-15 and the exact-float mode took the partial one
        local ev = replay.parse(table.concat({
            "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
            "[5.52] [Tester (#1)] Gained 5.330 mana from {OtherID: 2, Tag: 2} (100.000 --> 105.330) of 4000 total, "
                .. "regenerating from 5.265718s to 5.500000s in 3 ticks from 5.300000s.",
        }, "\n")).ev
        assert.is_true(ev[2].amount ~= ev[3].amount, "the setup: the whole ticks differ in the last bits")
        local idle = replay.manaRegen(ev)
        assert.is_true(math.abs(idle - 22.75036) < 1e-4, idle) -- the whole tick a second, not the partial's 7.8
    end)

    -- MAGE-AF (mage_arcane_fire.log): a full casting share (Arcane Meditation 3/3 on Mage Armor) logs the same tick in
    -- and out of the rule, but the split stretch's ticks and a one-tick line differ in the last float bits; the casting
    -- rate read a hair above the idle one was a boost (casting 0), so the belief regenerated nothing while casting
    it("reads a casting tick equal to the idle one up to the last float bits as the idle rate, not a boost", function()
        local ev = replay.parse(table.concat({
            "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
            "[0.00] [Tester (#1)] Gained 104.775 mana from {OtherID: 2, Tag: 1} (100.000 --> 204.775) of 4000 total, "
                .. "regenerating from -3.300000s to 0.000000s in 33 ticks from -3.200000s.",
            line(3, 3.175, 2),
            line(3.1, 3.175, 2),
        }, "\n")).ev
        local tick, whole = nil, nil
        for _, e in ipairs(ev) do
            if e.kind == "power" and e.tag == 1 then
                tick = tick or e.amount
            elseif e.kind == "power" and e.tag == 2 then
                whole = whole or e.amount
            end
        end
        assert.is_true(tick > whole, "the setup: the casting tick reads above the idle one in the last bits")
        local idle, casting = replay.manaRegen(ev)
        assert.is_true(math.abs(idle - 31.75) < 1e-9, idle)
        assert.are.equal(idle, casting) -- the idle rate, never above it
    end)

    it("seeds the casting rate from ticks with no declared casting-share aura up", function()
        local function withAura(rows) -- rows: ticks and the aura lines, in log order
            local out = { "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63" }
            for _, r in ipairs(rows) do
                out[#out + 1] = r[1] == "aura" and ("[%.2f] [Tester (#1)] Aura %s: {SpellID: 77}"):format(r[2], r[3])
                    or line(r[1], r[2], r[3])
            end
            return replay.parse(table.concat(out, "\n")).ev
        end
        local shares = { [77] = 0.5 }
        -- every casting tick boosted (0.794 a tick under a +50% share of the 15.88 idle): the unboosted rate is 0
        local ev = withAura({ { "aura", 1, "gained" }, { 1.1, 0.794, 1 }, { 1.2, 0.794, 1 }, { 1.3, 1.588, 2 } })
        local idle, casting = replay.manaRegen(ev, shares)
        assert.is_true(math.abs(idle - 15.88) < 1e-9 and casting == 0)
        -- the modal tick is boosted but an unboosted one was logged: that one is the rate
        ev = withAura({
            { 0.5, 0.2, 1 },
            { "aura", 1, "gained" },
            { 1.1, 0.794, 1 },
            { 1.2, 0.794, 1 },
            { "aura", 2, "faded" },
            { 2.1, 0.2, 1 },
            { 2.2, 1.588, 2 },
        })
        idle, casting = replay.manaRegen(ev, shares)
        assert.is_true(math.abs(casting - 2) < 1e-9)
        assert.is_true(math.abs(select(2, replay.manaRegen(ev)) - 7.94) < 1e-9, "no shares declared: the modal tick")
    end)

    it("reads a function share (a rank's value) as the booted character answers it", function()
        local text = table.concat({
            "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
            line(0.5, 0.2, 1),
            "[1.00] [Tester (#1)] Aura gained: {SpellID: 77}",
            line(1.1, 0.794, 1),
            line(1.2, 0.794, 1),
            "[2.00] [Tester (#1)] Aura faded: {SpellID: 77}",
            line(2.1, 0.2, 1),
            line(2.2, 1.588, 2),
        }, "\n")
        local HC = {
            Hekili = {
                Class = {
                    abilities = {},
                    auras = { boost = { id = 77, duration = 15 } },
                    resources = {
                        mana = {
                            state = {
                                regenMult = {
                                    {
                                        aura = "boost",
                                        share = function()
                                            return 0.25 * talent.boosting.rank -- luacheck: ignore 113
                                        end,
                                    },
                                },
                            },
                        },
                    },
                },
                State = { talent = { boosting = { rank = 2 } } },
            },
        }
        local R = replay.new(text, HC, {})
        assert.is_true(math.abs(R.manaCasting - 2) < 1e-9, tostring(R.manaCasting)) -- the 0.5 share's unboosted rate
    end)

    it("fails when a share function raises (the replay must not seed from a wrong share)", function()
        local text = table.concat({
            "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
            line(0.5, 0.2, 1),
            "[1.00] [Tester (#1)] Aura gained: {SpellID: 77}",
            line(1.1, 0.794, 1),
            line(1.2, 0.794, 1),
            "[2.00] [Tester (#1)] Aura faded: {SpellID: 77}",
            line(2.1, 0.2, 1),
            line(2.2, 1.588, 2),
        }, "\n")
        local HC = {
            Hekili = {
                Class = {
                    abilities = {},
                    auras = { boost = { id = 77, duration = 15 } },
                    resources = {
                        mana = {
                            state = {
                                regenMult = {
                                    {
                                        aura = "boost",
                                        share = function()
                                            error("no rank")
                                        end,
                                    },
                                },
                            },
                        },
                    },
                },
                State = { talent = { boosting = { rank = 2 } } },
            },
        }
        assert.has_error(function()
            replay.new(text, HC, {})
        end)
    end)

    -- MANA-FLOOR (L2356): Shadow's log holds Dark Inspiration through nearly every casting tick, and the usual one was
    -- handed to the client's read before the pull, where the buff is down: the belief applied it a second time.
    it("reads the ticks with no Spirit buff up, and the client's read follows the buff", function()
        local HC = {
            Hekili = {
                Class = {
                    abilities = {},
                    auras = { spirited = { id = 77, duration = 15 } },
                    resources = {
                        mana = {
                            state = {
                                regenMult = { { aura = "spirited", spirit = 1.5 } },
                                meta = { fsr = { spirit = 10, mp5 = 10, share = 0.5 } },
                            },
                        },
                    },
                },
                State = {},
            },
        }
        local up, down =
            "[%.2f] [Tester (#1)] Aura gained: {SpellID: 77}", "[%.2f] [Tester (#1)] Aura faded: {SpellID: 77}"
        local function replayed(rows)
            return replay.new(
                "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63\n"
                    .. table.concat(rows, "\n"),
                HC,
                {}
            )
        end
        -- a second: mp5 10, Spirit 20 (30 with the buff), half of it while casting: 30 / 20, with the buff 40 / 25
        local R = replayed({
            line(-0.9, 3, 2),
            line(0.1, 2, 1),
            up:format(0.15),
            line(0.2, 2.5, 1),
            line(0.3, 2.5, 1),
            line(6.1, 4, 2),
            line(6.2, 4, 2),
            down:format(6.25),
        })
        assert.is_true(math.abs(R.manaIdle - 30) < 1e-9 and math.abs(R.manaCasting - 20) < 1e-9, R.manaCasting)
        local fsr = { [0] = { 10, 20, share = 0.5, auras = { [77] = { spirit = 1.5 } } } }
        local W = R.world(setmetatable({ tag = "-sp", fsr = fsr }, { __index = WO }), 1)
        local us = W.ents[1]
        assert.are.same({ 30, 20 }, { W.regenRate(us, 0, "idle"), W.regenRate(us, 0, "casting") })
        us.auras[77] = { expires = 1e9 }
        assert.are.same({ 40, 25 }, { W.regenRate(us, 0, "idle"), W.regenRate(us, 0, "casting") })
        -- no tick without the buff: the usual one stands
        R = replayed({ up:format(0.05), line(0.2, 2.5, 1), line(6.1, 4, 2) })
        assert.is_true(math.abs(R.manaIdle - 40) < 1e-9 and math.abs(R.manaCasting - 25) < 1e-9, R.manaCasting)
    end)

    it("splits a casting-only log by the static share and the character's Spirit (no not-casting line)", function()
        -- every tick inside the five-second rule: 1.261 a tick = M + c x S at c 0.5, Spirit 104 (S = 6.25 + 104 / 8 =
        -- 19.25), so M = 2.985 and the not-casting rate M + S = 22.235
        local text = log({ { 0.5, 1.261, 1 }, { 0.6, 1.261, 1 } })
        local function booted(share)
            return {
                Hekili = {
                    Class = {
                        abilities = {},
                        auras = {},
                        resources = { mana = { state = { meta = { fsr = { spirit = 22, mp5 = 0, share = share } } } } },
                    },
                    State = { talent = { boosting = { rank = 3 } } },
                },
            }
        end
        local R = replay.new(
            text,
            booted(function()
                return 0.5 * talent.boosting.rank / 3 -- luacheck: ignore 113
            end),
            {}
        )
        local W = R.world(setmetatable({ tag = "-s", stats = { [5] = 104 } }, { __index = WO }), 1)
        local us = W.ents[1]
        local idle, casting = W.regenRate(us, 0, "idle"), W.regenRate(us, 0, "casting")
        assert.is_true(math.abs(idle - 22.235) < 1e-9 and math.abs(casting - 12.61) < 1e-9, idle .. " / " .. casting)
        -- no static share: the casting rate stands for both, as before
        R = replay.new(text, booted(nil), {})
        W = R.world(setmetatable({ tag = "-s", stats = { [5] = 104 } }, { __index = WO }), 1)
        us = W.ents[1]
        idle, casting = W.regenRate(us, 0, "idle"), W.regenRate(us, 0, "casting")
        assert.is_true(math.abs(idle - 12.61) < 1e-9 and math.abs(casting - 12.61) < 1e-9, idle .. " / " .. casting)
    end)

    it(
        "keeps the content's mp5 auras that the log gains out of the part A, the client's read following them",
        function()
            local text = table.concat({
                "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
                "[-1.00] [Tester (#1)] Aura gained: {SpellID: 77}",
                line(0.5, 0.5, 1),
                line(0.6, 0.5, 1),
                line(0.7, 2.2, 2),
            }, "\n")
            local R = replay.new(text, H, {})
            local fsr = { [0] = { 0, 0, auras = { [77] = { mp5 = 5 }, [900078] = { mp5 = 9 } } } } -- 900078 is never gained
            local W = R.world(setmetatable({ tag = "-a", fsr = fsr }, { __index = WO }), 1)
            local us = W.ents[1]
            us.auras[77] = { expires = 1e9 }
            assert.are.same({ 22, 5 }, { W.regenRate(us, 0, "idle"), W.regenRate(us, 0, "casting") }) -- the logged rates
            us.auras[77] = nil
            assert.are.same({ 17, 0 }, { W.regenRate(us, 0, "idle"), W.regenRate(us, 0, "casting") }) -- without the aura
        end
    )

    it("leaves an mp5 aura up for part of the fight in the part A only while it is up (L2345)", function()
        -- aura 77 (5 a second) up 0.75-0.95 only: the usual casting tick 0.5 is without it, the two at 0.8 and 0.9 with
        -- it (1.0); the part A is the usual tick's 5, not 5 - 5
        local text = table.concat({
            "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
            line(0.5, 0.5, 1),
            line(0.6, 0.5, 1),
            line(0.7, 0.5, 1),
            "[0.75] [Tester (#1)] Aura gained: {SpellID: 77}",
            line(0.8, 1.0, 1),
            line(0.9, 1.0, 1),
            "[0.95] [Tester (#1)] Aura faded: {SpellID: 77}",
            line(1.0, 0.5, 1),
            line(1.1, 2.2, 2),
        }, "\n")
        local R = replay.new(text, H, {})
        local W = R.world(
            setmetatable({ tag = "-p", fsr = { [0] = { 0, 0, auras = { [77] = { mp5 = 5 } } } } }, {
                __index = WO,
            }),
            1
        )
        local us = W.ents[1]
        assert.are.same({ 22, 5 }, { W.regenRate(us, 0, "idle"), W.regenRate(us, 0, "casting") }) -- the logged rates
        us.auras[77] = { expires = 1e9 }
        assert.are.same({ 27, 10 }, { W.regenRate(us, 0, "idle"), W.regenRate(us, 0, "casting") }) -- the read follows it
    end)

    it("answers them to the client out of combat (W.fsr, the fake's GetManaRegen), secret in combat", function()
        local R = replay.new(log({ { 0.5, 2.2, 2 }, { 0.6, 2.2, 2 } }), H, {})
        local W = R.world(setmetatable({ tag = "-m" }, { __index = WO }), 1)
        local us = W.ents[1]
        assert.are.same({ 22, 0 }, { W.regenRate(us, 0, "idle"), W.regenRate(us, 0, "casting") })
        local obs = observer.new(W, setmetatable({}, { __index = observer.DEFAULTS }))
        W.run(R.pull + 0.1)
        obs.step(R.pull + 0.1)
        local api = fake.new()
        local s, seen = obs.s, 0
        for i = 1, s.n do
            if s.ev[i] == "@regen" and s.a1[i] == 0 then
                api.ctl.regen[0] = s.a2[i] and { s.a2[i], s.a3[i] } or nil -- as drive.lua applies it
                seen = seen + 1
                if seen == 1 then
                    assert.are.same({ 22, 0 }, { api.GetManaRegen() }) -- the prepull read: plain
                end
            end
        end
        assert.are.equal(2, seen)
        assert.are.equal(fake.SECRET, (api.GetManaRegen())) -- the pull: secret, the facade's model answers
    end)

    it("gives the world each logged pool at the log's maximum, and the client its UnitPowerMax", function()
        local R = replay.new(log({ { 0.5, 2.2, 2 } }), H, {}) -- a mana line "of 4000 total"; the world's power: rage
        local W = R.world(setmetatable({ tag = "-x" }, { __index = WO }), 1)
        local us = W.ents[1]
        assert.are.same({ 100, 4000 }, { us.res[0].cur, us.res[0].max }) -- its first line's before-value, its pool
        local obs = observer.new(W, setmetatable({ powerMax = true }, { __index = observer.DEFAULTS }))
        W.run(R.pull - 0.2)
        obs.step(R.pull - 0.2)
        local got = {}
        for i = 1, obs.s.n do
            if obs.s.ev[i] == "@powerMax" then
                got[obs.s.a1[i]] = obs.s.a2[i]
            end
        end
        assert.are.same({ [1] = 100, [0] = 4000 }, got)
    end)
end)

describe("the replay's avoided casts", function()
    -- wowsims's order for an avoided ability: the cast, its spend, the 80% refund (OtherID 8), then the outcome
    local LOG = table.concat({
        "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
        "[1.00] [Tester (#1)] Casting {SpellID: 900001} (Cost = 15.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
        "[1.00] [Tester (#1)] Completed cast {SpellID: 900001}",
        "[1.00] [Tester (#1)] Spent 15.000 rage from {SpellID: 900001} (50.000 --> 35.000) of 100 total.",
        "[1.00] [Tester (#1)] Gained 12.000 rage from {OtherID: 8} (35.000 --> 47.000) of 100 total.",
        "[1.00] [Tester (#1)] [Target 1] {SpellID: 900001} Dodge (SpellSchool: 1). (Threat: 0.000)",
    }, "\n")

    it("emits the cast, its powers, then the target's DODGE of it (no wound), in the log's order", function()
        local R = replay.new(LOG, H, O)
        local W = at(R.world(WO, 1), R.pull + 2)
        local kinds = {}
        for _, ev in ipairs(W.truth) do
            if ev.kind == "cast" or ev.kind == "gain" or ev.kind == "spell" then
                kinds[#kinds + 1] = ev.kind .. ":" .. tostring(ev.act or ev.rage or ev.cost)
            end
        end
        assert.are.same({ "cast:nil", "gain:15", "gain:12", "spell:DODGE" }, kinds)
        assert.are.equal(47, W.ents[1].power)
    end)

    it("a white swing's Miss 0.06 s after a cast stays the swing's (the Rogue log's opening Garrote)", function()
        local log = table.concat({
            "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
            "[1.00] [Tester (#1)] Casting {SpellID: 900001} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, Effective Time = 1.5s)",
            "[1.00] [Tester (#1)] Completed cast {SpellID: 900001}",
            "[1.06] [Tester (#1)] Completed cast {OtherID: 3, Tag: 1}",
            "[1.06] [Tester (#1)] [Target 1] {OtherID: 3, Tag: 1} Miss (SpellSchool: 1). (Threat: 0.000)",
        }, "\n")
        local R = replay.new(log, H, O)
        local W = at(R.world(WO, 1), R.pull + 2)
        local kinds = {}
        for _, ev in ipairs(W.truth) do
            if ev.kind == "cast" or ev.kind == "swing" or ev.kind == "land" or ev.kind == "spell" then
                kinds[#kinds + 1] = ev.kind .. ":" .. tostring(ev.act)
            end
        end
        assert.are.same({ "cast:nil", "swing:MISS", "land:MISS" }, kinds)
    end)
end)

-- R18: wowsims's OtherActionShoot (OtherID 4, proto/common.proto: the ranged auto attack) is the client's ranged auto attack: the
-- cast success of the content's `rangedSwing` ability at each completed shot, and UnitRangedDamage's speed the log's
-- usual gap between shots.
describe("the replay's ranged auto attack", function()
    local LOG = table.concat({
        "# wowsims 0123456789abcdef0123456789abcdef01234567 test_spec seed 101 10 s target 63",
        "[0.00] [Tester (#1)] Casting {OtherID: 4} (Cost = 0.000, Cast Time = 500ms, GCD = 0s, Effective Time = 500ms)",
        "[0.50] [Tester (#1)] Completed cast {OtherID: 4}",
        "[3.28] [Tester (#1)] Completed cast {OtherID: 4}",
        "[6.48] [Tester (#1)] Completed cast {OtherID: 4}",
        "[9.68] [Tester (#1)] Completed cast {OtherID: 4}",
    }, "\n")

    it("emits each completed shot as the rangedSwing ability's cast, its speed the usual gap", function()
        local abilities = { salvo = { key = "salvo", id = 900070, gcd = "off", rangedSwing = true } }
        for k, a in pairs(H.Hekili.Class.abilities) do
            abilities[k] = a
        end
        local Hs = { Hekili = { Class = { abilities = abilities, auras = H.Hekili.Class.auras } } }
        local R = replay.new(LOG, Hs, O)
        local W = at(R.world(WO, 1), R.pull + 10)
        local shots = {}
        for _, ev in ipairs(W.truth) do
            if ev.kind == "cast" then
                shots[#shots + 1] = ("%d@%.2f"):format(ev.spell, ev.t - R.pull)
            end
        end
        assert.are.same({ "900070@0.50", "900070@3.28", "900070@6.48", "900070@9.68" }, shots)
        assert.are.equal(3.2, W.ents[1].ranged[3])
        -- without a rangedSwing ability nothing is emitted (another class's log)
        local W2 = at(replay.new(LOG, H, O).world(WO, 1), R.pull + 10)
        for _, ev in ipairs(W2.truth) do
            assert.are_not.equal("cast", ev.kind)
        end
    end)
end)
