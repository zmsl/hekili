-- tests/Game/State/reactions_spec.lua (re-pin design §3a "Reactions", decision 11; plan Task 8a): RegisterReaction's
-- `now` functions, run by a settled outcome in the `now` context (Families/Now.lua) at the outcome row's time, never
-- by the cast fold. Incoming (victim-side UNIT_COMBAT), our casts (paySpell, T.onFinal), our white swings (T.onExpire
-- while the provisional avoid is held). The registration's load checks: tests/Forever/windows_spec.lua.
local load = require("Game.State.helpers.load")
local fake = require("Game.State.helpers.fake_api")
local fs = require("Game.State.helpers.fake_spec")
local alloc = require("Game.State.helpers.alloc")

describe("reactions", function()
    local api, ctl, ns, VS, I, T, X, h, saved, runs

    -- the record Spec.lua's RegisterReaction stores (Engine/Schema/Spec.lua); each counts its runs in runs[key] and
    -- opens the window of its own name
    local function reaction(key, who, outcome)
        runs[key] = 0
        return {
            key = key,
            who = who,
            outcome = outcome,
            now = function()
                runs[key] = runs[key] + 1
                openWindow(key)
            end,
        }
    end

    local function window(key, t)
        t = t or {}
        t.key, t.duration, t.on_deviation = key, t.duration or 6, t.on_deviation or "stay"
        return t
    end

    -- the tracked set (fs.def, as tickets_spec) with reactions and their windows, one per reaction name
    local function build(reactions, windows)
        local def = fs.def(h)
        def.reactions, def.windows = reactions, windows or {}
        for _, r in ipairs(reactions) do
            def.windows[#def.windows + 1] = window(r.key)
        end
        I.Build(def, 1)
        I.nowErrors = 0 -- the fixture's malformed spender_q (`expects = "bogus"`) counts one at the build
        VS.Start(api)
        I.ObsLog.Clear(I.log)
    end

    local function W(name)
        return { ns.Facade.Window(name) }
    end

    local function drain(t)
        ctl.Tick(t)
        VS.Drain(t)
    end

    before_each(function()
        api, ctl = fake.new()
        ctl.now = 1
        saved = {}
        for _, k in ipairs({ "GetTime", "UnitGUID", "CreateFrame", "issecretvalue", "debugprofilestop" }) do
            saved[k] = rawget(_G, k) or false
        end
        _G.GetTime, _G.UnitGUID, _G.CreateFrame, _G.issecretvalue =
            api.GetTime, api.UnitGUID, api.CreateFrame, api.issecretvalue
        _G.debugprofilestop = function()
            return 0
        end
        ns = load.module()
        VS, I = ns.VirtualState, ns.VirtualStateInternal
        T, X = I.Tickets, I.Expect
        h = fs.new(9, false, false, true)
        h.Class.abilities.spender_m.school = "physical"
        runs = {}
    end)

    after_each(function()
        for k, v in pairs(saved) do
            _G[k] = v or nil
        end
    end)

    describe('who = "player" (victim-side UNIT_COMBAT)', function()
        it("a PARRY on us runs the parry reaction; its window counts from the row, folded 0.4 s later", function()
            build({ reaction("parried", "player", "parry"), reaction("dodged", "player", "dodge") })
            ctl.now = 5
            ctl.Fire("UNIT_COMBAT", "player", "PARRY", "", 0, 1)
            drain(5.4)
            assert.are.same({ 1, 0 }, { runs.parried, runs.dodged })
            assert.are.same({ true, 5, 11, 0, 0 }, W("parried"))
            assert.is_false(W("dodged")[1])
        end)

        it(
            "block covers BLOCK and BLOCKED; a CRITICAL wound runs the crit reaction; a plain wound runs none",
            function()
                build({ reaction("blocked", "player", "block"), reaction("critted", "player", "crit") })
                ctl.now = 5
                ctl.Fire("UNIT_COMBAT", "player", "BLOCK", "", 0, 1)
                ctl.Fire("UNIT_COMBAT", "player", "WOUND", "BLOCK_REDUCED", 40, 1)
                ctl.Fire("UNIT_COMBAT", "player", "WOUND", "", 40, 1)
                drain(5.1)
                assert.are.same({ 2, 0 }, { runs.blocked, runs.critted })
                ctl.now = 6
                ctl.Fire("UNIT_COMBAT", "player", "WOUND", "CRITICAL", 80, 1)
                drain(6.1)
                assert.are.same({ 2, 1 }, { runs.blocked, runs.critted })
                assert.are.same({ true, 6, 12, 0, 0 }, W("critted"))
                assert.are.equal(0, I.nowErrors)
            end
        )

        -- (SHA-120 r3) "land" on us: a hit that landed (wowsims's OutcomeLanded: a wound, a crit, a partly or a fully
        -- blocked hit), at its row; an avoid, a miss or a heal runs none
        it("land runs at a wound, a crit and a block on us; never at an avoid, a miss or a heal", function()
            build({ reaction("landed", "player", "land") })
            ctl.now = 5
            for _, row in ipairs({
                { "WOUND", "", 40 },
                { "WOUND", "CRITICAL", 80 },
                { "WOUND", "BLOCK_REDUCED", 30 },
                { "BLOCK", "", 0 },
            }) do
                ctl.Fire("UNIT_COMBAT", "player", row[1], row[2], row[3], 1)
            end
            drain(5.1)
            assert.are.equal(4, runs.landed)
            assert.are.same({ true, 5, 11, 0, 0 }, W("landed"))
            ctl.now = 6
            for _, action in ipairs({ "DODGE", "PARRY", "MISS", "HEAL" }) do
                ctl.Fire("UNIT_COMBAT", "player", action, "", action == "HEAL" and 50 or 0, 1)
            end
            drain(6.1)
            assert.are.equal(4, runs.landed)
            assert.are.equal(0, I.nowErrors)
        end)

        -- a reaction to the hit reads the auras as of the hit: the last stack of an aura that hit spends (`consumedBy`,
        -- Families/Auras.lua) is still up inside it, gone after
        it("land reads an aura the same hit spends as still up", function()
            local seen = {}
            local def = fs.def(h)
            def.auras[1].consumedBy = { WOUND = true }
            def.reactions = {
                {
                    key = "landed",
                    who = "player",
                    outcome = "land",
                    now = function()
                        seen[#seen + 1] = buff.spender_a.up -- luacheck: ignore 113 (the `now` context's)
                    end,
                },
            }
            def.windows = {}
            I.Build(def, 1)
            I.nowErrors = 0 -- the fixture's malformed spender_q counts one at the build (as `build`)
            VS.Start(api)
            I.ObsLog.Clear(I.log)
            I.AuraModel(1, 1, 1, 60, 1, 1, 0) -- spender_a up, one stack
            ctl.now = 5
            ctl.Fire("UNIT_COMBAT", "player", "WOUND", "", 40, 1)
            drain(5.1)
            assert.are.same({ true }, seen)
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 5.1))
            assert.are.equal(0, I.nowErrors)
        end)

        -- (SHA-120 r6, Water Shield's hit-taken globe) a land reaction that spends the charge itself (`consume`, no
        -- `consumedBy`): one a `consumeIcd` window, the last one taking the aura down; it answers whether it spent
        it("land's consume spends one stack a consumeIcd window, the last one included", function()
            local spent = {}
            local def = fs.def(h)
            def.auras[1].consumeIcd = 3.5
            def.reactions = {
                {
                    key = "globe",
                    who = "player",
                    outcome = "land",
                    now = function()
                        spent[#spent + 1] = consume("spender_a") -- luacheck: ignore 113 (the `now` context's verb)
                    end,
                },
            }
            def.windows = {}
            I.Build(def, 1)
            I.nowErrors = 0 -- the fixture's malformed spender_q counts one at the build (as `build`)
            VS.Start(api)
            I.ObsLog.Clear(I.log)
            I.AuraModel(1, 1, 1, 60, 2, 1, 0) -- spender_a up, two stacks
            ctl.auraError.player = true -- our auras secret (live in combat): no plain read closes it
            local function hit(t, act)
                ctl.now = t
                ctl.Fire("UNIT_COMBAT", "player", act, "", act == "BLOCK" and 0 or 40, 1)
                drain(t + 0.1)
                return select(2, VS.Aura("player", fs.SPENDER_A, t + 0.1)) or 0
            end
            assert.are.same({ 1, 1, 0, 0 }, { hit(5, "WOUND"), hit(6, "BLOCK"), hit(8.5, "BLOCK"), hit(13, "WOUND") })
            assert.are.same({ true, false, true, false }, spent)
            assert.are.equal(0, I.nowErrors)
        end)

        -- (SHA-120 r7, re-review I2) rows on us trail the hit by 0.39-0.57 s (Latency.lua wound.taken), so the
        -- window's start is known only to that lag: `consume` also answers "the window may be open" (no stamp, no
        -- stack spent), and a chance gain on the top taken on either answer keeps a globe the game may pay in hi
        it("land's consume answers the window may be open under the hit rows' lag; the top keeps that gain", function()
            local spent, may = {}, {}
            local def = fs.def(h)
            def.auras[1].consumeIcd = 3.5
            def.reactions = {
                {
                    key = "globe",
                    who = "player",
                    outcome = "land",
                    now = function()
                        local s, m = consume("spender_a") -- luacheck: ignore 113 (the `now` context's verb)
                        spent[#spent + 1], may[#may + 1] = s, m
                        if s or m then
                            mayGain(10, "rage") -- luacheck: ignore 113 (the `now` context's verb)
                        end
                    end,
                },
            }
            def.windows = {}
            I.Build(def, 1)
            I.nowErrors = 0 -- the fixture's malformed spender_q counts one at the build (as `build`)
            ctl.power[fs.RAGE] = 20 -- a pool read, so the top is under the max
            VS.Start(api)
            ctl.Fire("PLAYER_REGEN_DISABLED")
            I.ObsLog.Clear(I.log)
            I.AuraModel(1, 1, 1, 60, 3, 1, 0) -- spender_a up, three stacks
            ctl.auraError.player = true -- our auras secret (live in combat): no plain read closes it
            drain(5) -- the pool read; then secret (live in combat), so a read does not pin the top back
            ctl.power[fs.RAGE] = fake.SECRET
            local function hit(t)
                ctl.now = t
                local hi0 = VS.Power(fs.RAGE, t).hi
                ctl.Fire("UNIT_COMBAT", "player", "WOUND", "", 40, 1)
                drain(t + 0.1)
                return select(2, VS.Aura("player", fs.SPENDER_A, t + 0.1)) or 0, VS.Power(fs.RAGE, t + 0.1).hi - hi0
            end
            -- the game's hits at 5.00, 7.18 (2.18 s on: not paid) and 8.60 (3.6 s on: paid), their rows 0.57, 0.39
            -- and 0.39 s late: the paid one's row 3.42 s after the spend's, inside the window as the rows read it
            assert.are.same({ 2, 10 }, { hit(5.57) })
            assert.are.same({ 2, 0 }, { hit(7.57) })
            assert.are.same({ 2, 10 }, { hit(8.99) })
            assert.are.same({ true, false, false }, spent)
            assert.are.same({ true, false, true }, may)
            assert.are.equal(0, I.nowErrors)
        end)
    end)

    describe('who = "target", our casts', function()
        it("a DODGE paid final to our cast's ticket runs the dodge reaction at the row", function()
            build({ reaction("dodged", "target", "dodge"), reaction("missed", "target", "miss") })
            ctl.now = 5
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            drain(5.4)
            assert.are.same({ 1, 0 }, { runs.dodged, runs.missed })
            assert.are.same({ true, 5, 11, 0, 0 }, W("dodged"))
        end)

        it("a crit paid final to our cast runs the target's crit reaction before the ability's onCrit", function()
            build({ reaction("critted", "target", "crit") })
            ctl.now = 5
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 100, 1)
            drain(5.1)
            assert.are.equal(1, runs.critted)
        end)

        it("a TENT avoid runs nothing until T.onFinal, then once, at the row's time", function()
            build({ reaction("missed", "target", "miss") })
            I.ab.rMax[I.ab.bySpell[fs.SPENDER_P]] = 30
            T.Learn("Creature-1", 20, 1.5, 9) -- narrow band [11.35, 11.65] for the 10 s cast
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_P)
            ctl.now = 10.6 -- the widened band, before the narrow one: provisional
            ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 8)
            drain(10.7)
            assert.are.equal(1, T.nTent)
            assert.are.equal(0, runs.missed)
            drain(11.7) -- past the narrow band's end (11.65): final
            drain(11.8)
            assert.are.equal(1, runs.missed)
            assert.are.same({ true, 10.6, 16.6, 0, 0 }, W("missed"))
        end)

        it("a TENT crit displaced at T.onReplace never runs; the avoid that replaced it runs once", function()
            build({ reaction("critted", "target", "crit"), reaction("missed", "target", "miss") })
            I.ab.rMax[I.ab.bySpell[fs.SPENDER_P]] = 30
            T.Learn("Creature-1", 20, 1.5, 9)
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_P)
            ctl.now = 10.6
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 30, 8)
            drain(10.7)
            ctl.now = 11.5
            ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
            assert.are.same({ 1, 1 }, { T.replaced, T.foreign })
            drain(11.6)
            drain(14)
            assert.are.same({ 0, 1 }, { runs.critted, runs.missed })
            assert.are.equal(11.5, W("missed")[2])
        end)

        -- gap AS (tickets_spec's Rend 163.54 case): the MELEE tie first gives the dodge to the swing in flight, the
        -- swing's own wound gives it back to the cast through paySpell
        it(
            "an avoid the MELEE tie gave a swing and gap AS gave back runs the cast's reaction once, no swing's",
            function()
                build({ reaction("dodged", "target", "dodge") })
                ctl.now = 163.13
                ctl.Fire("PLAYER_SWING", 2.6, 0)
                local sw = T.lastSwing[1]
                ctl.now = 163.54
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_M)
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                assert.are.equal(T.PROV, T.state[sw]) -- MELEE wins the tie, for now
                drain(163.56)
                assert.are.equal(0, runs.dodged)
                ctl.now = 163.604
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
                drain(163.62)
                assert.are.equal(1, runs.dodged)
                assert.are.equal(163.54, W("dodged")[2])
                drain(166) -- every window closed: the swing's close holds no avoid
                drain(166.1)
                assert.are.equal(1, runs.dodged)
            end
        )
    end)

    describe('who = "target", our white swings', function()
        it("a swing's DODGE runs only at its window's close (T.onExpire), at the row's time", function()
            build({ reaction("dodged", "target", "dodge") })
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local i = T.lastSwing[1]
            ctl.now = 10.47 -- in the core band
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            drain(10.5)
            assert.are.same({ T.PROV, 0 }, { T.state[i], runs.dodged })
            drain(12) -- past the swing's window
            drain(12.1)
            assert.are.same({ 0, 1 }, { T.state[i], runs.dodged })
            assert.are.same({ true, 10.47, 16.47, 0, 0 }, W("dodged"))
        end)

        it("a held avoid stages nothing at T.onExpire unless its ticket is still provisional", function()
            build({ reaction("dodged", "target", "dodge") })
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local i = T.lastSwing[1]
            ctl.now = 10.47
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            drain(10.5)
            assert.are.equal(T.PROV, T.state[i])
            T.state[i] = T.TENT -- no longer provisional, its avoid field still set
            T.onExpire(i, 10.6)
            drain(10.7)
            assert.are.equal(0, runs.dodged)
        end)

        it("a swing's crit credited final runs the crit reaction once; a provisional one only at its final", function()
            build({ reaction("critted", "target", "crit") })
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.now = 10.47 -- the core band: final at once
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 30, 1)
            drain(10.5)
            assert.are.equal(1, runs.critted)
            ctl.now = 20
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local i = T.lastSwing[1]
            ctl.now = 20.2 -- before the core band: provisional (TENT)
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 30, 1)
            drain(20.25)
            assert.are.same({ T.TENT, 1 }, { T.state[i], runs.critted })
            drain(22)
            drain(22.1)
            assert.are.equal(2, runs.critted)
            assert.are.equal(20.2, W("critted")[2])
        end)
    end)

    -- aura audit C3: outcome "land" (a white swing of ours that landed: a settled wound, or a swing that closed with no
    -- row at all, as live, where a non-crit hit's row is secret and only avoids are plain), optional hand
    describe('outcome "land" (who = "target")', function()
        it("runs at a settled wound and at a swing closing with no row; never at an avoid", function()
            build({ reaction("landed", "target", "land"), reaction("swung", "target", "swing") })
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.now = 10.47 -- the core band: final at once
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            drain(10.5)
            assert.are.same({ 1, 1 }, { runs.landed, runs.swung })
            assert.are.equal(10, W("landed")[2]) -- at the swing's own time, not its row's (10.47)
            ctl.now = 20
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.now = 20.47
            ctl.Fire("UNIT_COMBAT", "target", "PARRY", "", 0, 1)
            drain(20.5)
            drain(22)
            drain(22.1)
            assert.are.same({ 1, 2 }, { runs.landed, runs.swung }) -- avoided: no land
            ctl.now = 30
            ctl.Fire("PLAYER_SWING", 2.6, 0) -- no row (live: its amount secret, the row background)
            drain(30.5)
            assert.are.equal(1, runs.landed)
            drain(32)
            drain(32.1)
            assert.are.same({ 2, 2 }, { runs.landed, runs.swung }) -- landed, presumed; "swing" still needs a row
            assert.are.equal(30, W("landed")[2]) -- at the swing's own time
            assert.are.equal(0, I.nowErrors)
        end)

        -- A landed swing's effects follow the auras up when it swung: a buff applied between the swing and its row
        -- (0.47 s later) reads down, one that fell in between reads up with the stacks it had.
        it("reads the auras as of the swing's time, not its row's", function()
            local seen = {}
            local r = reaction("landed", "target", "land")
            r.now = function()
                seen[#seen + 1] = { now, buff.spender_a.up, buff.spender_c.up, buff.spender_c.stack }
                addStack("spender_c")
            end
            build({ r })
            local A, C, cast = I.auras.bySpell[fs.SPENDER_A], I.auras.bySpell[fs.SPENDER_C], VS.Obs.CastSuccess
            I.AuraModel(1, C, 5, 25, 2, 5, cast)
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            drain(10.1)
            I.AuraModel(1, A, 10.2, 130, 1, 10.2, cast) -- after the swing, before its row
            I.AuraModel(1, C, 0, 0, 0, 10.2, cast)
            ctl.now = 10.47 -- the core band: final at once
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            drain(10.5)
            assert.are.same({ { 10, false, true, 2 } }, seen)
            assert.are.same({ 10, 25 }, { I.auras.applied[1][C], I.auras.exp0[1][C] }) -- written at the swing's time
            assert.are.equal(0, I.nowErrors)
        end)

        -- L1504: a rung (a usable yes) after the swing already showed the pool with the swing's whole rage in it, its
        -- reaction's gain too; the gain, folded at the row, first covers the rest of the lift its own swing still owes
        -- (rungs since that swing, less what its own step covered), never a lift an earlier swing owes (L1525 (a))
        it("a gain covers only the lift its own swing still owes; any other adds in full", function()
            local r = reaction("landed", "target", "land")
            r.now = function()
                gain(5, "rage")
            end
            build({ r })
            local S, Obs, K, R = I.Sources, VS.Obs, I.HitKind, I.res
            local function rung(t, v) -- a rung at t lifted every bound by v (owe's bookkeeping: none for 0)
                if v == 0 then
                    return
                end
                R.liftE[1], R.liftL[1], R.liftH[1] = R.liftE[1] + v, R.liftL[1] + v, R.liftH[1] + v
                R.liftCE[1], R.liftCL[1], R.liftCH[1] = R.liftCE[1] + v, R.liftCL[1] + v, R.liftCH[1] + v
                R.liftT[1] = t
            end
            -- from b: a rung `before` (0: none) at b + 9.95, hand h's swing at b + 10 (main by default), a rung `after`
            -- at b + 10.2, with `again` the same hand's next swing at b + 10.4 (its row is still out), the swing's
            -- landed credit (or none: closed with no row, c = -1) and its row at b + 10.47
            local function land(b, before, after, credited, h, again)
                h = h or 1
                R.est0[1], R.lo0[1], R.hi0[1] = 20, 20, 20
                R.liftE[1], R.liftL[1], R.liftH[1] = 0, 0, 0
                if before > 0 then
                    rung(b + 9.95, before)
                end
                S.Direct(Obs.Swing, b + 10, h, 0, 4)
                VS.Drain(b + 10.01)
                rung(b + 10.2, after)
                if again then
                    S.Direct(Obs.Swing, b + 10.4, h, 0, 4)
                    VS.Drain(b + 10.41)
                end
                if credited then
                    S.Direct(Obs.Swing, b + 10, h, 1, 1)
                end
                S.Direct(Obs.SwingSettled, b + 10.47, h, b + 10, credited and K.WOUND or -1)
                VS.Drain(b + 10.48)
                return { R.est0[1], R.lo0[1], R.hi0[1] }
            end
            -- (L2379) a swing no row booked (c = -1) keeps its PLAYER_SWING lift in the top: the most it may have paid
            local function top(v)
                return v * math.max(R.scale[1] + R.spread[1], 1)
            end
            assert.are.same({ 20, 20, 20 }, land(0, 0, 30, true)) -- its step took 30's part, its gain the rest
            assert.are.same({ 20, 20, 20 + top(9) }, land(20, 0, 30, false)) -- no row (live): the lift since it is its own
            -- and its gain is no floor (RAGE-FLOOR-135): lo stays at 20
            assert.are.same({ 23, 20, 23 + top(9) }, land(40, 30, 2, false)) -- 30 came before it (another swing's): 2 only
            assert.are.same({ 25, 20, 25 + top(9) }, land(60, 30, 0, false)) -- no rung after it: in full
            -- an off-hand row settles after that hand's next swing: the lift since the settled swing is still its own
            R.swingOff[1] = 1
            local off = land(80, 0, 30, false, 2, true)
            assert.are.same({ 20, 20 }, { off[1], off[2] })
            assert.is_true(math.abs(off[3] - (20 + 2 * top(1))) < 1e-9, tostring(off[3])) -- both swings' lifts
            assert.are.equal(0, I.nowErrors)
        end)

        -- BELIEF-CAP-ORDER (FURY-111 round 3, L2301): the game paid a swing's reaction gain at the swing; folded at the
        -- row after our spend, it lifts est and lo to the max plus our net since that swing at most (capCut). Covered
        -- before only by a pack spec with a ceiling (capResource); this one is at the plain max.
        it("a gain at the max, folded after our spend, stays under the max plus our net since its swing", function()
            local r = reaction("landed", "target", "land")
            r.now = function()
                runs.landed = runs.landed + 1
                gain(5, "rage")
            end
            build({ r })
            local S, Obs, R = I.Sources, VS.Obs, I.res
            R.est0[1], R.lo0[1], R.hi0[1] = 100, 100, 100 -- at the max: the swing and its gain paid nothing more
            S.Direct(Obs.Swing, 10, 1, 0, 4)
            VS.Drain(10.01)
            I.ResourceShift(1, -10, 10.2) -- our spend after the swing, before its row: the truth 90
            S.Direct(Obs.SwingSettled, 10.47, 1, 10, -1) -- closed with no row: no step, only the reaction's gain
            VS.Drain(10.48)
            assert.are.equal(1, runs.landed)
            assert.is_true(R.lo0[1] <= 90 + 1e-9, "lo " .. R.lo0[1] .. " over the truth 90")
            assert.is_true(R.est0[1] <= 90 + 1e-9, "est " .. R.est0[1] .. " over the truth 90")
            assert.is_true(R.hi0[1] >= 90 - 1e-9, "hi " .. R.hi0[1] .. " under the truth 90")
            assert.are.equal(0, I.nowErrors)
        end)

        it("hand filters by the swing's hand", function()
            local main, off = reaction("main_land", "target", "land"), reaction("off_land", "target", "land")
            main.hand, off.hand = "main", "off"
            build({ main, off })
            local S, Obs, K = I.Sources, VS.Obs, I.HitKind
            S.Direct(Obs.SwingSettled, 5, 1, 4.9, K.WOUND)
            VS.Drain(5.1)
            S.Direct(Obs.SwingSettled, 6, 2, 5.9, -1) -- closed with no row (0 is an avoid of an unmapped kind)
            VS.Drain(6.1)
            S.Direct(Obs.SwingSettled, 7, 2, 6.9, K.DODGE)
            VS.Drain(7.1)
            assert.are.same({ 1, 1 }, { runs.main_land, runs.off_land })
        end)
    end)

    -- Task 8a-4 (owner 2026-11-04): outcome "swing" (every white swing of ours at its settled outcome, optional hand),
    -- and "deflect" / "evade" through the same settled-only paths
    describe('outcome "swing" (who = "target")', function()
        local function hand(key, which)
            local r = reaction(key, "target", "swing")
            r.hand = which
            return r
        end

        it("runs once per settled swing: final, provisional at its final, avoided at its close", function()
            build({ reaction("swung", "target", "swing"), reaction("critted", "target", "crit") })
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.now = 10.47 -- the core band: final at once
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 30, 1)
            drain(10.5)
            assert.are.same({ 1, 1 }, { runs.swung, runs.critted })
            assert.are.equal(10.47, W("swung")[2])
            ctl.now = 20
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local i = T.lastSwing[1]
            ctl.now = 20.2 -- before the core band: provisional (TENT)
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            drain(20.25)
            assert.are.same({ T.TENT, 1 }, { T.state[i], runs.swung })
            drain(22)
            drain(22.1)
            assert.are.equal(2, runs.swung)
            assert.are.equal(20.2, W("swung")[2])
            ctl.now = 30
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.now = 30.47
            ctl.Fire("UNIT_COMBAT", "target", "PARRY", "", 0, 1)
            drain(30.5)
            assert.are.equal(2, runs.swung) -- provisional: a later wound could give it back
            drain(32)
            drain(32.1)
            assert.are.same({ 3, 1 }, { runs.swung, runs.critted })
            assert.are.equal(30.47, W("swung")[2])
            assert.are.equal(0, I.nowErrors)
        end)

        -- one-event-feed plan Step 1 (Task 8a-6): the verdict's retraction re-opens the swing for the rage model only;
        -- the re-open's row paid again settles nothing twice
        it("runs once across a verdict's retraction and its re-open paid again", function()
            build({ reaction("swung", "target", "swing") })
            local id
            local S, stage = I.Sources, I.Sources.Stage
            S.Stage = function(kind, t, a, b, c)
                if kind == VS.Obs.Swing and c == 1 then
                    id = b
                end
                return stage(kind, t, a, b, c)
            end
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.now = 10.36 -- the core band: final
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            drain(10.38)
            assert.are.equal(1, runs.swung)
            assert.is_true(I.CreditVerdict(id, false, 10.4, true))
            ctl.now = 10.55
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 31, 1)
            drain(10.6)
            drain(13)
            S.Stage = stage
            assert.are.equal(1, runs.swung)
        end)

        it("hand filters by the hand the belief attributed the swing to (Obs.SwingSettled's a)", function()
            build({ hand("main_sw", "main"), hand("off_sw", "off"), reaction("any_sw", "target", "swing") })
            local S, Obs, K = I.Sources, VS.Obs, I.HitKind
            S.Direct(Obs.SwingSettled, 5, 1, 4.9, K.WOUND)
            VS.Drain(5.1)
            assert.are.same({ 1, 0, 1 }, { runs.main_sw, runs.off_sw, runs.any_sw })
            S.Direct(Obs.SwingSettled, 6, 2, 5.9, K.DODGE)
            VS.Drain(6.1)
            assert.are.same({ 1, 1, 2 }, { runs.main_sw, runs.off_sw, runs.any_sw })
            assert.are.equal(6, W("off_sw")[2])
        end)

        -- gap AS (the Rend 163.54 case above): the swing's tied dodge goes back to the cast; the swing landed
        it("never runs on a provisional avoid later given back; the swing runs once, at its own wound", function()
            build({ reaction("swung", "target", "swing"), reaction("dodged", "target", "dodge") })
            ctl.now = 163.13
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.now = 163.54
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_M)
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            drain(163.56)
            assert.are.same({ 0, 0 }, { runs.swung, runs.dodged })
            ctl.now = 163.604
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            drain(163.62)
            drain(166)
            drain(166.1)
            assert.are.same({ 1, 1 }, { runs.swung, runs.dodged })
            assert.are.equal(163.604, W("swung")[2])
        end)

        it("touches no cast history, ticket, GCD, step or strict window", function()
            local on = false
            build({ reaction("swung", "target", "swing") }, {
                window("stepped", {
                    steps = { 1, 2 },
                    evaluator = function()
                        return on
                    end,
                }),
                window("strict", {
                    steps = { 1, 2 },
                    strict = true,
                    evaluator = function()
                        return on
                    end,
                }),
            })
            ctl.now = 5
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
            drain(5.1)
            on = true
            drain(5.2)
            ctl.now = 5.3
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local casts, lastT, opened, gcd = I.castsRun, I.lastCastT, T.opened, VS.Gcd(5.9).est
            local owner, kind, cd = I.gcdOwner, I.gcdKindLast, VS.Cooldown(fs.SPENDER_C, 5.9).est
            local stepped, strict = W("stepped"), W("strict")
            ctl.now = 5.77
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            drain(5.8)
            assert.are.equal(1, runs.swung)
            assert.are.same({ casts, lastT, opened, gcd }, { I.castsRun, I.lastCastT, T.opened, VS.Gcd(5.9).est })
            assert.are.same({ owner, kind, cd }, { I.gcdOwner, I.gcdKindLast, VS.Cooldown(fs.SPENDER_C, 5.9).est })
            assert.are.same(stepped, W("stepped"))
            assert.are.same(strict, W("strict"))
        end)

        it("allocates nothing across 1000 Drains settling a swing each", function()
            build({ hand("main_sw", "main"), reaction("any_sw", "target", "swing") })
            local t = 5
            local bytes = alloc.bytes(function()
                t = t + 3
                ctl.now = t
                ctl.Fire("PLAYER_SWING", 2.6, 0)
                ctl.now = t + 0.47
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
                drain(t + 0.5)
            end, 1000)
            assert.are.equal(0, bytes)
            assert.are.equal(0, I.nowErrors)
            assert.is_true(runs.main_sw >= 500 and runs.any_sw == runs.main_sw, tostring(runs.main_sw))
        end)
    end)

    -- outcome "kill" (Lane R, L695): our PARTY_KILL of a victim that yields XP, the client's own answer (Fable decision 5:
    -- UnitIsTrivial on a token still bound to it, a plain false only); no GUID (the Map restriction's secret one, which
    -- Plain drops), a nil or secret answer runs nothing
    describe('outcome "kill" (who = "target")', function()
        local NONE = {} -- UnitIsTrivial answers nil
        local function kill(killer, trivial, level)
            build({ reaction("killed", "target", "kill") })
            ctl.level.player, ctl.level.target = 60, level or 55
            ctl.trivial.target = trivial ~= NONE and trivial or nil
            if trivial == NONE then
                api.UnitIsTrivial = function() end
            end
            ctl.now = 5
            ctl.Fire("PARTY_KILL", killer, "Creature-1")
            drain(5.1)
            return runs.killed
        end

        it("our kill of a victim the client calls non-trivial runs it at the kill; a boss's too; ours only", function()
            assert.are.equal(1, kill("Player-1", false))
            assert.are.same({ true, 5, 11, 0, 0 }, W("killed"))
            assert.are.equal(1, kill("Player-1", false, -1)) -- a boss: never trivial
            assert.are.equal(1, kill("Player-1", false, 40)) -- the client's line, not a level rule
            assert.are.equal(0, kill("Player-2", false)) -- another's kill
            assert.are.equal(0, I.nowErrors)
        end)

        it("runs nothing for a trivial victim, a nil or secret answer", function()
            assert.are.equal(0, kill("Player-1", true))
            assert.are.equal(0, kill("Player-1", true, 59)) -- grey whatever its level
            assert.are.equal(0, kill("Player-1", fake.SECRET))
            assert.are.equal(0, kill("Player-1", NONE))
        end)

        it("runs nothing for a secret killer GUID (Map restriction) or an unknown victim", function()
            assert.are.equal(0, kill(nil, false))
            build({ reaction("killed", "target", "kill") })
            ctl.level.player = 60
            ctl.Fire("PARTY_KILL", "Player-1", "Creature-77")
            drain(ctl.now + 0.1)
            assert.are.equal(0, runs.killed)
        end)

        -- victim_channel: our channel in progress at the kill when the victim is our target (a pack's "only while our
        -- channel is on the victim", Fable decision 2), its stop in the same instant either side of the kill
        it("names our channel on the victim at the kill, in either same-instant order with its stop", function()
            local seen
            local r = reaction("killed", "target", "kill")
            r.now = function()
                seen = victim_channel
            end
            build({ r })
            ctl.level.player = 60
            ctl.guid.nameplate2 = "Creature-7"
            ctl.Fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
            local function chanKill(t, victim, order)
                seen = "not run"
                ctl.now = t
                ctl.channel = { t * 1000, (t + 15) * 1000 }
                ctl.Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-9", fs.SPENDER_H)
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-9", fs.SPENDER_H)
                drain(t + 0.01)
                ctl.now = t + 2
                if order == "stop first" then
                    ctl.channel = nil
                    ctl.Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "Cast-9", fs.SPENDER_H)
                end
                ctl.Fire("PARTY_KILL", "Player-1", victim)
                ctl.channel = nil
                ctl.Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "Cast-9", fs.SPENDER_H)
                drain(t + 2.01)
                return seen
            end
            assert.are.equal("spender_h", chanKill(10, "Creature-1", "kill first"))
            assert.are.equal("spender_h", chanKill(30, "Creature-1", "stop first"))
            assert.is_false(chanKill(50, "Creature-7", "kill first")) -- a nameplate's mob, not our target
            ctl.now = 70
            ctl.Fire("PARTY_KILL", "Player-1", "Creature-1") -- no channel
            seen = "not run"
            drain(70.01)
            assert.is_false(seen)
            ctl.now = 90
            ctl.channel = { 89000, 104000 }
            ctl.Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-9", fs.SPENDER_H)
            ctl.channel = nil
            ctl.Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "Cast-9", fs.SPENDER_H)
            drain(90.01)
            ctl.now = 91 -- a stop an instant earlier than the kill: no longer ours
            seen = "not run"
            ctl.Fire("PARTY_KILL", "Player-1", "Creature-1")
            drain(91.01)
            assert.is_false(seen)
            assert.are.equal(0, I.nowErrors)
        end)
    end)

    describe('outcomes "deflect" and "evade"', function()
        it("on us (victim-side UNIT_COMBAT): each runs its own reaction", function()
            build({ reaction("deflected", "player", "deflect"), reaction("evaded", "player", "evade") })
            ctl.now = 5
            ctl.Fire("UNIT_COMBAT", "player", "DEFLECT", "", 0, 1)
            drain(5.1)
            assert.are.same({ 1, 0 }, { runs.deflected, runs.evaded })
            ctl.now = 6
            ctl.Fire("UNIT_COMBAT", "player", "EVADE", "", 0, 1)
            drain(6.1)
            assert.are.same({ 1, 1 }, { runs.deflected, runs.evaded })
            assert.are.equal(6, W("evaded")[2])
        end)

        it("our cast deflected runs the reaction at the row; no undo or refund (not an avoid that refuses)", function()
            build({ reaction("deflected", "target", "deflect"), reaction("dodged", "target", "dodge") })
            local avoids = I.avoidsRun
            ctl.now = 5
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
            ctl.Fire("UNIT_COMBAT", "target", "DEFLECT", "", 0, 1)
            drain(5.4)
            assert.are.same({ 1, 0, avoids }, { runs.deflected, runs.dodged, I.avoidsRun })
            assert.are.equal(5, W("deflected")[2])
        end)

        it("our swing evaded runs only at its window's close, with the swing reaction", function()
            build({ reaction("evaded", "target", "evade"), reaction("swung", "target", "swing") })
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.now = 10.47
            ctl.Fire("UNIT_COMBAT", "target", "EVADE", "", 0, 1)
            drain(10.5)
            assert.are.same({ 0, 0 }, { runs.evaded, runs.swung })
            drain(12)
            drain(12.1)
            assert.are.same({ 1, 1 }, { runs.evaded, runs.swung })
            assert.are.equal(10.47, W("evaded")[2])
        end)
    end)

    it("touches no cast history, ticket, GCD, step or strict window", function()
        local on = false
        build({ reaction("parried", "player", "parry") }, {
            window("stepped", {
                steps = { 1, 2 },
                evaluator = function()
                    return on
                end,
            }),
            window("strict", {
                steps = { 1, 2 },
                strict = true,
                evaluator = function()
                    return on
                end,
            }),
        })
        ctl.now = 5
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
        drain(5.1)
        on = true
        drain(5.2)
        local casts, lastT, opened, gcd = I.castsRun, I.lastCastT, T.opened, VS.Gcd(5.3).est
        -- the belief's prev_gcd (the GCD's owner and kind: the core's prev_gcd is its own, from its events) and a cooldown
        local owner, kind, cd = I.gcdOwner, I.gcdKindLast, VS.Cooldown(fs.SPENDER_C, 5.3).est
        assert.is_true(owner > 0)
        local stepped, strict = W("stepped"), W("strict")
        assert.are.same({ true, 1 }, { stepped[1], stepped[5] })
        ctl.now = 5.3
        ctl.Fire("UNIT_COMBAT", "player", "PARRY", "", 0, 1)
        drain(5.4)
        assert.are.equal(1, runs.parried)
        assert.are.same({ casts, lastT, opened, gcd }, { I.castsRun, I.lastCastT, T.opened, VS.Gcd(5.3).est })
        assert.are.same({ owner, kind, cd }, { I.gcdOwner, I.gcdKindLast, VS.Cooldown(fs.SPENDER_C, 5.3).est })
        assert.are.same(stepped, W("stepped"))
        assert.are.same(strict, W("strict"))
        for a = 1, I.ab.n do
            assert.are_not.equal("parried", I.ab.key[a])
        end
    end)

    it("allocates nothing across 1000 Drains firing a reaction each", function()
        build({ reaction("parried", "player", "parry"), reaction("critted", "player", "crit") })
        local t = 5
        local bytes = alloc.bytes(function(i)
            t = t + 0.3
            ctl.now = t
            if i % 2 == 0 then
                ctl.Fire("UNIT_COMBAT", "player", "PARRY", "", 0, 1)
            else
                ctl.Fire("UNIT_COMBAT", "player", "WOUND", "CRITICAL", 50, 1)
            end
            drain(t + 0.01)
        end, 1000)
        assert.are.equal(0, bytes)
        assert.are.equal(0, I.nowErrors)
        assert.is_true(runs.parried >= 500 and runs.critted >= 500)
    end)

    it("allocates nothing across 1000 Drains firing a target-side reaction each (our cast dodged)", function()
        build({ reaction("dodged", "target", "dodge") })
        local t = 5
        local bytes = alloc.bytes(function()
            t = t + 2
            ctl.now = t
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            drain(t + 0.4)
        end, 1000)
        assert.are.equal(0, bytes)
        assert.are.equal(0, I.nowErrors)
        assert.is_true(runs.dodged >= 500, tostring(runs.dodged))
    end)
end)
