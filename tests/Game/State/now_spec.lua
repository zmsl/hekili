-- tests/Game/State/now_spec.lua (event-facade spec §12a): a cast's effects on the belief. The automatic ones from the
-- ability's declared fields (cost, cooldown, GCD) and the class file's `now` function, run in VirtualState's context
-- with Hekili's verb names, as `modelled` samples at the cast's time; never Hekili's `state`.
local rt = require("Game.State.helpers.rule_trace") -- lane 9: the deciding rules
local load = require("Game.State.helpers.load")
local fake = require("Game.State.helpers.fake_api")
local fs = require("Game.State.helpers.fake_spec")
local alloc = require("Game.State.helpers.alloc")
local scenario = require("Game.harness.scenario")

-- A `now` that spends the rest of the pool (after an optional target debuff), out of reach of the spec's local `rage`.
local function spendRest(debuff)
    return function()
        if debuff then
            applyDebuff("target", "spender_c", 15) -- luacheck: ignore 113 (the `now` context's verb)
        end
        spend(rage.hi, "rage") -- luacheck: ignore 113 (the `now` context's verb and resource)
    end
end

-- A `now` that clamps the pool to `c` (the estimate's rest over it spent, then the ceiling said: capResource), out of
-- reach of the spec's local `rage`.
local function clampTo(c)
    return function()
        if rage.current > c then -- luacheck: ignore 113 (the `now` context's resource)
            spend(rage.current - c, "rage") -- luacheck: ignore 113 (the `now` context's verb and resource)
        end
        capResource("rage", c) -- luacheck: ignore 113 (the `now` context's verb)
    end
end

describe("now handlers", function()
    local ns, VS, I, api, ctl, h, state, saved, rows, cleu

    local function register(key, t)
        t.key, t.funcs = key, { now = t.now }
        t.now = nil
        t.cast, t.cooldown, t.charges, t.recharge = t.cast or 0, t.cooldown or 0, t.charges or 1, t.recharge or 0
        h.Class.abilities[key], h.Class.abilities[t.id] = t, t
    end

    local function cast(id, t)
        ctl.now = t
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", id)
        ctl.Tick(t + 0.01)
        VS.Drain(t + 0.02)
        ctl.Tick(t + 0.03) -- the drain's rows reach Hekili at the next delivery point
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
        h = fs.new(9)
        state = h.State
        fs.clock = api.GetTime
        ns.spendResources = fs.spend
        ns.ResourceRegenerates = function()
            return false
        end
        load.schema(ns, h)
        rows = {}
        cleu = I.Events.CreateFrame("Frame")
        cleu:SetScript("OnEvent", function()
            local _, sub, _, _, _, _, _, dst, _, _, _, spellID, _, _, a15, _, a17 =
                ns.Facade.CombatLogGetCurrentEventInfo()
            rows[#rows + 1] = { sub, dst, spellID, a15, a17, ns.Facade.GetTime() }
        end)
        cleu:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
    end)

    after_each(function()
        for k, v in pairs(saved) do
            _G[k] = v or nil
        end
        fs.clock = nil
    end)

    -- the scenario builder on this spec's client: plain amounts, no frame loop (only the ticks and drains given)
    local function sc()
        return scenario.new({ ctl = ctl, ns = ns }, { plain = true, dt = false })
    end

    local function start()
        VS.Start(api)
        ns.BuildTracked()
        ctl.Tick(1)
        I.ObsLog.Clear(I.log)
    end

    it("writes the cost, the GCD and the `now` debuff as modelled samples at the cast's time", function()
        start()
        ctl.usable[fs.SPENDER_C] = { true, false } -- rage >= 10 (the poll's rung)
        ctl.now = 4
        VS.Drain(4)
        ctl.usable[fs.SPENDER_C] = nil
        cast(fs.SPENDER_C, 5)
        local rage = VS.Power(fs.RAGE, 5.1)
        assert.are.same({ 0, "modelled", 5 }, { rage.est, rage.basis, rage.last.modelled.t })
        local spender_c, stacks = VS.Aura("target", fs.SPENDER_C, 5.1)
        assert.are.same({ 20, "modelled", 1 }, { spender_c.est, spender_c.basis, stacks })
        assert.are.equal("modelled", VS.Gcd(5.1).basis)
        assert.is_true(VS.Gcd(5.1).est > 5)
        assert.are.same({ 0, 0, 0 }, { state.resets, state.offset, state.delay }) -- Hekili's state untouched
    end)

    it("our cast's aura write marks that application ours (cdm-default rule 2.5.1)", function()
        start()
        local k = I.AURA_UNIT + I.auras.bySpell[fs.SPENDER_C]
        assert.are.equal(0, I.auraOurs[k])
        cast(fs.SPENDER_C, 5)
        assert.is_true(I.auraOurs[k] ~= 0)
    end)

    it("our cast's write carries its travel (rMax / velocity) into the verdict's W (cdm-verdict §2.3)", function()
        register("bolt_test", {
            id = 2687,
            expects = "travel",
            school = "nature",
            velocity = 20,
            now = function()
                applyDebuff("target", "spender_c", 15) -- luacheck: ignore 113 (the `now` context's verb)
            end,
        })
        start()
        local a, k = I.ab.bySpell[2687], I.AURA_UNIT + I.auras.bySpell[fs.SPENDER_C]
        assert.are.equal(20, I.ab.velocity[a])
        I.ab.rMax[a] = 30 -- the range read's (Sources/Spellbook.lua)
        cast(2687, 5)
        assert.is_true(math.abs(I.auraVerdict.W[k] - 2.0) < 1e-9, I.auraVerdict.W[k]) -- 30 / 20 + TOL 0.5
        I.ab.rMax[a] = 0 -- no range read: 40 yd, every spell range (a window too short would close a landed cast)
        cast(2687, 5.5)
        assert.is_true(math.abs(I.auraVerdict.W[k] - 2.5) < 1e-9, I.auraVerdict.W[k]) -- 40 / 20 + TOL 0.5
        cast(fs.SPENDER_C, 6) -- no velocity: W0
        assert.are.equal(0.5, I.auraVerdict.W[k])
    end)

    -- L482: a cast that `startsAtLanding` starts its `now`'s target auras at its landing, the target's believed
    -- distance over its velocity after the cast (wowsims's WaitTravelTime); with no range known, at the cast as before.
    describe("an ability that lands after its travel (startsAtLanding)", function()
        local function begin()
            register("sting_test", {
                id = 2688,
                expects = "travel",
                school = "nature",
                velocity = 40,
                startsAtLanding = true,
                now = function()
                    applyDebuff("target", "spender_c", 15) -- luacheck: ignore 113 (the `now` context's verb)
                end,
            })
            start()
        end
        local function debuffAt(t) -- its expiry and applied time at t (nil: down)
            local rec, _, applied = VS.Aura("target", fs.SPENDER_C, t)
            return rec and rec.est, applied
        end

        it("starts the debuff at the cast plus the target's distance over its velocity", function()
            begin()
            I.Sources.Direct(VS.Obs.TargetRange, 4, 10, 15) -- the bracket's middle: 12.5 yd, 0.3125 s at 40 yd/s
            VS.Drain(4)
            cast(2688, 5)
            local e, applied = debuffAt(5.1) -- in flight: believed up (no second cast), from its landing
            assert.is_true(math.abs(e - 20.3125) < 1e-9, e)
            assert.is_true(math.abs(applied - 5.3125) < 1e-9, applied)
            assert.is_truthy(debuffAt(20.2)) -- up past the cast's own 15 s
            assert.is_nil(debuffAt(20.32))
        end)

        -- L1781 M6 (lane R12, on the verdict's deadline): the write already starts at the landing (applied = cast +
        -- flight), so its window adds only the rest of the longest travel: the deadline is the cast + the longest
        -- travel + TOL, as for a cast that does not start at its landing (it counted the flight twice)
        it("its verdict window counts the travel once: the deadline is the cast + the longest travel + TOL", function()
            begin()
            I.Sources.Direct(VS.Obs.TargetRange, 4, 10, 15) -- 12.5 yd: flight 0.3125 s
            VS.Drain(4)
            local a, k = I.ab.bySpell[2688], I.AURA_UNIT + I.auras.bySpell[fs.SPENDER_C]
            I.ab.rMax[a] = 30 -- the longest travel 0.75 s
            cast(2688, 5)
            local _, applied = debuffAt(5.1)
            assert.is_true(math.abs(I.auraVerdict.W[k] - 0.9375) < 1e-9, I.auraVerdict.W[k]) -- 0.75 - 0.3125 + 0.5
            assert.is_true(math.abs(applied + I.auraVerdict.W[k] - 6.25) < 1e-9) -- 5 + 0.75 + 0.5
            I.ab.rMax[a] = 10 -- a believed distance past the range: the flight covers it, W0
            cast(2688, 8)
            assert.are.equal(0.5, I.auraVerdict.W[k])
        end)

        it("starts it at the cast with no range known (the old timing)", function()
            begin()
            cast(2688, 5)
            assert.are.same({ 20, 5 }, { debuffAt(5.1) })
        end)

        it("leaves an ability without the field at the cast whatever the range", function()
            begin()
            I.Sources.Direct(VS.Obs.TargetRange, 4, 10, 15)
            VS.Drain(4)
            cast(fs.SPENDER_C, 5)
            assert.are.same({ 20, 5 }, { debuffAt(5.1) })
        end)
    end)

    -- LANDING-135 (L2365 (b)): what a projectile does to the target when it lands, `now_impact`, run at the cast plus the
    -- target's believed distance over its velocity. A bolt of 20 yd/s at 10-14 yd flies 0.6 s and adds a stack (5 at most,
    -- 15 s); the cone spends every stack at once.
    describe("an ability's now_impact (a projectile's landing)", function()
        local BOLT, CONE = 2688, 2689
        local ab, k, slot

        local function begin(extra)
            local bolt = {
                id = BOLT,
                expects = "travel",
                school = "frost",
                velocity = 20,
                now_impact = function()
                    applyDebuff("target", "spender_c", 15, min(5, debuff.spender_c.stack + 1)) -- luacheck: ignore 113
                end,
            }
            for f, v in pairs(extra or {}) do
                bolt[f] = v
            end
            register("bolt_test", bolt)
            register("cone_test", {
                id = CONE,
                now = function()
                    removeDebuff("target", "spender_c") -- luacheck: ignore 113 (the `now` context's verb)
                end,
            })
            start()
            I.Sources.Direct(VS.Obs.TargetSwap, 3, 1, 1, 1)
            I.Sources.Direct(VS.Obs.TargetRange, 4, 10, 14)
            VS.Drain(4)
            ab, k, slot = I.ab.bySpell[BOLT], I.AURA_UNIT + I.auras.bySpell[fs.SPENDER_C], I.curSlot
            assert.are.equal(1, slot)
        end
        local function at(t) -- drains at t: the believed stacks (0 down), the applied time and expiry
            VS.Drain(t)
            local rec, n, applied = VS.Aura("target", fs.SPENDER_C, t)
            return rec and n or 0, applied, rec and rec.est
        end
        local function light(t) -- the Cooldown Manager's item lights at t
            I.Sources.Direct(VS.Obs.Read, t, k, 3600, I.ReadOf.AuraOpen)
        end
        local function missed(castT, t, kind) -- our own avoid row at t of the bolt cast at castT
            I.Sources.Direct(VS.Obs.Avoided, t, ab, castT, kind or I.HitKind.MISS)
        end
        local function stacks(t, n) -- the target's stacks as a walk reads them
            I.Sources.Direct(VS.Obs.Read, t, k, 15, I.ReadOf.Aura + n * I.AURA_STACK)
            VS.Drain(t)
        end

        after_each(function()
            assert.are.equal(0, I.nowErrors, tostring(I.nowError))
        end)

        it("adds its stack at the landing and keeps the old record until then", function()
            begin()
            stacks(4.5, 3)
            cast(BOLT, 5)
            assert.are.equal(3, (at(5.5)))
            local n, applied, e = at(5.7)
            assert.are.equal(4, n)
            assert.is_true(math.abs(applied - 5.6) < 1e-9 and math.abs(e - 20.6) < 1e-9, applied .. " " .. e)
        end)

        it("lands at the cast with no range known", function()
            begin()
            I.Sources.Direct(VS.Obs.TargetRange, 4.2, -1, math.huge)
            VS.Drain(4.2)
            cast(BOLT, 5)
            assert.are.equal(1, (at(5.05)))
        end)

        it("a spend in the flight takes what has landed, and the flying bolt's stack stays", function()
            begin()
            stacks(4.5, 5)
            cast(BOLT, 5)
            cast(CONE, 5.1)
            assert.are.equal(0, (at(5.5)))
            assert.are.equal(1, (at(5.7)))
        end)

        it("a landing before a later cast in one drain comes first: the cone takes it", function()
            begin()
            cast(BOLT, 5)
            ctl.now = 6
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", CONE)
            assert.are.equal(0, (at(6.5)))
            assert.are.equal(0, (at(7)))
        end)

        it("a cone at the bolt's end, then that bolt misses: nothing lands", function()
            begin()
            stacks(4.5, 5)
            cast(BOLT, 5)
            cast(CONE, 5.05)
            missed(5, 5.58) -- before our estimate
            assert.are.equal(0, (at(5.7)))
            assert.are.equal(0, (at(9)))
        end)

        it("the same with its row after our estimate: the landed stack goes back", function()
            begin()
            stacks(4.5, 5)
            cast(BOLT, 5)
            cast(CONE, 5.05)
            assert.are.equal(1, (at(5.62)))
            missed(5, 5.7)
            assert.are.equal(0, (at(5.72)))
        end)

        it("a miss row after our estimate gives the old record back, its time too", function()
            begin()
            stacks(4.5, 3)
            local _, was, e = at(4.6)
            cast(BOLT, 5)
            assert.are.equal(4, (at(5.65)))
            missed(5, 5.7)
            assert.are.same({ 3, was, e }, { at(5.72) })
            missed(5, 5.8) -- a second row of the cast takes nothing more
            assert.are.equal(3, (at(5.82)))
        end)

        it("a late miss row takes nothing once the landed stacks were spent", function()
            begin()
            stacks(4.5, 3)
            cast(BOLT, 5)
            cast(CONE, 5.65)
            missed(5, 5.7)
            assert.are.equal(0, (at(5.72)))
        end)

        it("a late miss row under a later bolt's landing takes its own stack alone", function()
            begin()
            stacks(4.5, 2)
            cast(BOLT, 5)
            cast(BOLT, 5.05)
            assert.are.equal(4, (at(5.68)))
            missed(5, 5.7)
            local n, applied = at(5.72)
            assert.are.equal(3, n)
            assert.is_true(math.abs(applied - 5.65) < 1e-9, applied) -- the later landing's record
            missed(5.05, 5.73)
            assert.are.equal(2, (at(5.75)))
        end)

        it("two late miss rows, the later cast's first: both stacks go back", function()
            begin()
            stacks(4.5, 2)
            cast(BOLT, 5)
            cast(BOLT, 5.05)
            assert.are.equal(4, (at(5.68)))
            missed(5.05, 5.7)
            assert.are.equal(3, (at(5.71)))
            missed(5, 5.72)
            assert.are.equal(2, (at(5.73)))
        end)

        it("a late miss row at the cap: the later bolt's stack takes the place of the missed one's", function()
            begin()
            stacks(4.5, 4)
            cast(BOLT, 5)
            cast(BOLT, 5.05)
            assert.are.equal(5, (at(5.68)))
            missed(5, 5.7)
            assert.are.equal(5, (at(5.72)))
        end)

        it("a walk after the landing is the truth: a late miss row takes nothing from it", function()
            begin()
            cast(BOLT, 5)
            at(5.62)
            stacks(5.65, 1)
            missed(5, 5.7)
            assert.are.equal(1, (at(5.72)))
        end)

        it("runs with its cast's ID, and refuses to share its function with `impact`", function()
            local id
            begin({
                now_impact = function()
                    id(cast_id) -- luacheck: ignore 113 (the `now` context's name)
                end,
            })
            local seen
            id = function(v)
                seen = v
            end
            cast(BOLT, 5)
            at(5.7)
            assert.are.equal(BOLT, seen)
            local f = function() end
            h.Class.abilities.bolt_test.now_impact, h.Class.abilities.bolt_test.impact = f, f
            ns.BuildTracked()
            assert.are.same({ 1, false }, { I.nowErrors, I.ab.impact[I.ab.bySpell[BOLT]] })
            I.nowErrors = 0
        end)

        it("a full resist and an evade land nothing either", function()
            begin()
            cast(BOLT, 5)
            missed(5, 5.5, I.UNLANDED)
            assert.are.equal(0, (at(5.7)))
            cast(BOLT, 7)
            missed(7, 7.5, I.HitKind.EVADE)
            assert.are.equal(0, (at(7.7)))
        end)

        it("our own hit row lands it at the row, once", function()
            begin()
            cast(BOLT, 5)
            I.Sources.Direct(VS.Obs.Landed, 5.4, ab, 5)
            local n, applied = at(5.42)
            assert.are.same({ 1, 5.4 }, { n, applied })
            assert.are.equal(1, (at(5.7)))
        end)

        it("a Cooldown Manager light before our estimate is this bolt's own: one stack", function()
            begin()
            cast(BOLT, 5)
            light(5.4)
            assert.are.equal(1, (at(5.42)))
            for t = 5.46, 5.58, 0.04 do -- drains between: past the early-light guard's two
                at(t)
            end
            assert.are.equal(1, (at(5.7)))
            cast(BOLT, 7)
            assert.are.equal(2, (at(7.7)))
        end)

        it("a light after our estimate changes nothing", function()
            begin()
            cast(BOLT, 5)
            assert.are.equal(1, (at(5.62)))
            light(5.7)
            assert.are.equal(1, (at(5.72)))
            cast(BOLT, 7)
            assert.are.equal(2, (at(7.7)))
        end)

        it("lands on the mob it was cast at: away from the target, and there on the way back", function()
            begin()
            stacks(4.5, 2)
            cast(BOLT, 5)
            I.Sources.Direct(VS.Obs.TargetSwap, 5.2, 2, 2, 1) -- to mob B
            assert.are.equal(0, (at(5.7)))
            I.Sources.Direct(VS.Obs.TargetSwap, 6, 1, 1, 1) -- back
            assert.are.equal(3, (at(6.05)))
        end)

        it("back before it lands: on the target as if never left", function()
            begin()
            stacks(4.5, 2)
            cast(BOLT, 5)
            I.Sources.Direct(VS.Obs.TargetSwap, 5.2, 2, 2, 1)
            I.Sources.Direct(VS.Obs.TargetSwap, 5.4, 1, 1, 1)
            assert.are.equal(2, (at(5.5)))
            assert.are.equal(3, (at(5.7)))
        end)

        it("a mob with no memory slot left behind: the bolt lands nowhere", function()
            begin()
            I.Sources.Direct(VS.Obs.TargetSwap, 4.5, 0, 3, 1)
            cast(BOLT, 5)
            I.Sources.Direct(VS.Obs.TargetSwap, 5.2, 0, 4, 1) -- another with none
            assert.are.equal(0, (at(5.7)))
        end)

        it("the target dead in the flight: nothing lands, nor on the next mob of its slot", function()
            begin()
            stacks(4.5, 2)
            cast(BOLT, 5)
            I.Sources.Direct(VS.Obs.TargetGone, 5.3, slot)
            assert.are.equal(0, (at(5.7)))
        end)

        it("bolts in flight land each in its turn; a fifth lands the first at once, none is lost", function()
            begin({ velocity = 4 }) -- 3 s of flight
            for i = 0, 3 do
                cast(BOLT, 5 + i / 4)
            end
            assert.are.equal(0, (at(5.9)))
            cast(BOLT, 6)
            assert.are.equal(1, (at(6.05)))
            assert.are.equal(1, (at(8.2)))
            assert.are.equal(2, (at(8.3)))
            assert.are.equal(5, (at(9.1)))
        end)

        it("lands out of combat too, and a rebuild forgets it", function()
            begin()
            ctl.Fire("PLAYER_REGEN_DISABLED")
            cast(BOLT, 5)
            ctl.Fire("PLAYER_REGEN_ENABLED")
            assert.are.equal(1, (at(5.7)))
            cast(CONE, 6)
            cast(BOLT, 7)
            ns.BuildTracked()
            assert.are.equal(0, (at(7.7)))
        end)

        it("its verdict window counts the travel once, from the landing", function()
            begin()
            I.ab.rMax[ab] = 30 -- the longest travel 1.5 s
            cast(BOLT, 5)
            at(5.7)
            assert.is_true(math.abs(I.auraVerdict.W[k] - 1.4) < 1e-9, I.auraVerdict.W[k]) -- 1.5 - 0.6 + 0.5
        end)

        it("is no other cast's to undo: a landing between a strike and its dodge row stays", function()
            begin()
            cast(BOLT, 5)
            cast(CONE, 5.55)
            at(5.62)
            I.Sources.Direct(VS.Obs.Avoided, 5.7, I.ab.bySpell[CONE], 5.55, I.HitKind.DODGE)
            assert.are.equal(1, (at(5.72)))
        end)

        it("allocates nothing", function()
            begin()
            function h:ForceUpdate() end
            cleu:UnregisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
            local t = 50
            local runs = I.nowRuns
            local bytes = alloc.bytes(function()
                t = t + 5
                cast(BOLT, t)
                cast(BOLT, t + 0.1)
                VS.Drain(t + 1)
                missed(t + 0.1, t + 1.1)
                cast(CONE, t + 2)
            end, 1000)
            assert.are.equal(0, bytes)
            assert.is_true(I.nowRuns - runs >= 3000)
        end)
    end)

    it("shifts a resource by `gain` (est, lo and hi) and writes its energize row back-dated to the cast", function()
        register("rage_test", {
            id = 2687,
            cooldown = 60,
            now = function()
                gain(10, "rage")
            end,
        })
        start()
        local before = VS.Power(fs.RAGE, 9)
        local est, lo, hi = before.est, before.lo, before.hi
        cast(2687, 9)
        local after = VS.Power(fs.RAGE, 9.1)
        assert.are.same({ est + 10, lo + 10, math.min(hi + 10, 100) }, { after.est, after.lo, after.hi })
        assert.are.same(
            { "modelled", 9, VS.Obs.CastSuccess },
            { after.basis, after.last.modelled.t, after.last.modelled.event }
        )
        assert.are.equal(0, state.rage.actual) -- the `now` never touches Hekili's state
        assert.are.same({ "SPELL_ENERGIZE", "Player-1", 2687, 10, fs.RAGE, 9 }, rows[#rows])
        assert.is_true(VS.Cooldown(2687, 9.1).est > 60) -- the declared cooldown
    end)

    -- L481: a roll the belief cannot see (a potion's restore) credits its average, the floor and the top its ends.
    it("shifts est by a `gain` with a spread, lo by the amount less it and hi by the amount plus it", function()
        register("rage_test", {
            id = 2687,
            cooldown = 60,
            now = function()
                gain(20, "rage", 5) -- luacheck: ignore 113 (the `now` context's verb)
            end,
        })
        start()
        local before = VS.Power(fs.RAGE, 9)
        local est, lo, hi = before.est, before.lo, before.hi
        cast(2687, 9)
        local after = VS.Power(fs.RAGE, 9.1)
        assert.are.same({ est + 20, lo + 15, math.min(hi + 25, 100) }, { after.est, after.lo, after.hi })
    end)

    -- One ability, several use spells (a ranked consumable's): its `now` reads which of its IDs the cast was.
    it("hands the cast's own spell ID to the `now` as cast_id, 0 outside a cast", function()
        local seen = {}
        register("rank_test", {
            id = 2687,
            copy = { 2688, 2689 },
            now = function()
                seen[#seen + 1] = cast_id -- luacheck: ignore 113 (the `now` context's read)
            end,
        })
        start()
        cast(2689, 9)
        cast(2687, 12)
        cast(2688, 15)
        assert.are.same({ 2689, 2687, 2688 }, seen)
        assert.are.equal(0, I.nowCtx.cast_id)
    end)

    -- A cheaper rank the player casts (wowsims's Balance casts Starfire rank 6, RP-DRU): the cost priced at the success
    -- reads the cast's own ID too, so a ranked `spend` pays the rank cast, not the top known one.
    it("prices a cast success with its own spell ID as cast_id, 0 after", function()
        register("rank_test", {
            id = 2687,
            copy = { 2688, 2689 },
            spendType = "rage",
            spend = function()
                return cast_id == 2689 and 15 or 10 -- luacheck: ignore 113 (the `now` context's read)
            end,
        })
        start()
        local paid = {}
        I.On(VS.Obs.CastSuccess, function(o)
            paid[#paid + 1] = o.b
        end)
        cast(2689, 9)
        cast(2687, 12)
        assert.are.same({ 15, 10 }, paid)
        assert.are.equal(0, I.nowCtx.cast_id)
    end)

    it("keeps a `now` gain over a short answer read before the gain can show, and caps on one after", function()
        register("rage_test", {
            id = 2687,
            cooldown = 60,
            now = function()
                gain(15, "rage")
            end,
        })
        start()
        assert.are.equal(0, VS.Power(fs.RAGE, 9).est)
        cast(2687, 9)
        ctl.usable[fs.SPENDER_C] = { false, true } -- short of its 10 rage: the client's answer before the gain shows
        ctl.now = 9.05
        VS.Drain(9.05)
        assert.are.equal(15, VS.Power(fs.RAGE, 9.05).est)
        ctl.now = 9.5 -- still short once the gain would show: the answer wins
        VS.Drain(9.5)
        assert.is_true(VS.Power(fs.RAGE, 9.5).est < 10)
    end)

    it("emits our casts' aura rows: APPLIED, REFRESH back-dated, REMOVED at the modelled expiry", function()
        start()
        ctl.Fire("PLAYER_TARGET_CHANGED")
        cast(fs.SPENDER_C, 5)
        assert.are.same({ "SPELL_AURA_APPLIED", "Creature-1", fs.SPENDER_C, "DEBUFF", nil, 5 }, rows[#rows])
        cast(fs.SPENDER_C, 8)
        assert.are.same({ "SPELL_AURA_REFRESH", 8 }, { rows[#rows][1], rows[#rows][6] })
        ctl.Tick(23.5) -- past spender_c's modelled expiry (8 + 15)
        assert.are.same({ "SPELL_AURA_REMOVED", "Creature-1", fs.SPENDER_C, "DEBUFF", nil, 23.5 }, rows[#rows])
        cast(fs.SPENDER_A, 30)
        assert.are.same(
            { "SPELL_AURA_APPLIED", "Player-1", fs.SPENDER_A, "BUFF" },
            { rows[#rows][1], rows[#rows][2], rows[#rows][3], rows[#rows][4] }
        )
        local shout = VS.Aura("player", fs.SPENDER_A, 30.1)
        assert.are.equal(150, shout.est) -- the aura's registered duration (120) when the `now` passes none
    end)

    it("works out a function duration at each application: gear put on after login counts (review c4)", function()
        local long = false -- an idol's aura, say: up from the second cast on
        h.Class.auras.spender_a.duration = function()
            return long and 14 or 12
        end
        start()
        cast(fs.SPENDER_A, 5)
        assert.are.equal(17, VS.Aura("player", fs.SPENDER_A, 5.1).est)
        long = true
        cast(fs.SPENDER_A, 20)
        assert.are.equal(34, VS.Aura("player", fs.SPENDER_A, 20.1).est)
    end)

    it("pays an on-next-swing strike's cost at its success, which arrives with its swing", function()
        start()
        cast(fs.SPENDER_B, 14)
        local rage = VS.Power(fs.RAGE, 14.1)
        assert.are.equal(14, rage.last.modelled.t)
        assert.are.equal(-15, I.res.pinDelta[1])
    end)

    it("lets a later observation win over a `now` write, and not an earlier one", function()
        start()
        local j = I.auras.bySpell[fs.SPENDER_C]
        I.Sources.Direct(VS.Obs.Read, 4.9, I.AURA_UNIT + j, 0, I.ReadOf.Aura) -- an earlier read: down
        cast(fs.SPENDER_C, 5)
        assert.are.equal("modelled", VS.Aura("target", fs.SPENDER_C, 5.5).basis)
        I.Sources.Direct(VS.Obs.Read, 6, I.AURA_UNIT + j, 0, I.ReadOf.Aura) -- a newer read: down
        I.Fold(6.5)
        assert.is_nil(VS.Aura("target", fs.SPENDER_C, 6.5))
    end)

    it("changes only cost, cooldown and GCD for an ability without `now`", function()
        register("plain_test", { id = 4444, cooldown = 6, spend = 5, spendType = "rage" })
        start()
        local gen = VS.AuraGen("player") + VS.AuraGen("target")
        local n = #rows
        cast(4444, 12)
        assert.are.equal(gen, VS.AuraGen("player") + VS.AuraGen("target"))
        assert.are.equal("modelled", VS.Cooldown(4444, 12.1).basis)
        local rage = VS.Power(fs.RAGE, 12.1)
        assert.are.equal(12, rage.last.modelled.t) -- the cost, written at the cast (the ladder's pin ties it)
        assert.are.equal(n + 1, #rows) -- only the cast's own SPELL_CAST_SUCCESS row
    end)

    -- reads the real Warrior.lua by design: this checks a content file's `now` in the core context (as the scan below)
    it("believes Warrior.lua's Battle Shout up on us for its 180 s from a rank 3 cast (6192)", function()
        local w = require("Forever.helpers.load_warrior").load()
        local a, aura = w.abilities.battle_shout, w.auras.battle_shout
        register("battle_shout", { id = a.id, copy = a.copy, spend = 10, spendType = "rage", now = a.now })
        h.Class.auras.battle_shout = { key = "battle_shout", id = aura.id, copy = aura.copy, duration = aura.duration }
        start()
        cast(6192, 40)
        local rec = VS.Aura("player", aura.id, 40.1)
        assert.are.same({ 220, "modelled" }, { rec.est, rec.basis })
        assert.are.equal(0, I.nowErrors)
    end)

    -- Every Forever ability whose sim `handler` (or a channel's `start`) changes an aura or gains a resource declares
    -- a `now`: the belief never runs the sim handler, and own auras are secret in combat. A text scan of the files.
    local EXEMPT = {
        heroic_strike = "the queued-strike pseudo-aura has no spell id: untracked; poll 3 reads the queue",
        cleave = "as heroic_strike",
        maul = "as heroic_strike",
        raptor_strike = "as heroic_strike",
        revenge = "revenge_usable has no spell id: untracked",
        starfire = "no `now` yet (removeStack is a `now` verb since aura audit C4: the Druid lane's)",
        fire_blast = "no `now` yet (removeStack is a `now` verb since aura audit C4: the Mage lane's)",
        claw = "combo points are read plainly in combat (poll 1)",
        shred = "as claw",
        premeditation = "as claw",
        healthstone = "health is no tracked resource",
        feral_charge_interrupt = "a variant (L1808): the belief runs its original's `now` (Tracked.lua)",
    }
    it("declares a `now` beside every handler with an aura or resource effect", function()
        local VERB = {
            "applyBuff%(",
            "applyDebuff%(",
            "removeBuff%(",
            "removeDebuff%(",
            "addStack%(",
            "removeStack%(",
            "gain%(",
            "swap_stance%(",
            "swap_form%(",
        }
        local missing, scanned = {}, 0
        local files = {}
        for _, path in ipairs(require("helpers.addons").lua(require("helpers.addons").CONTENT)) do
            files[#files + 1] = path
        end
        for _, path in ipairs(files) do
            local fh = assert(io.open(path))
            local text = fh:read("*a")
            fh:close()
            local function check(key, body, ind)
                -- an `effect` (RegisterAbility's one factory for both) is a handler with its `now`
                local sim = body:match("\n" .. ind .. "handler = function%(%)(.-)\n" .. ind .. "end,")
                    or body:match("\n" .. ind .. "start = function%(%)(.-)\n" .. ind .. "end,")
                    or body:match("\n" .. ind .. "effect = function%(%)(.-)\n" .. ind .. "end,")
                if not sim then
                    return
                end
                for _, v in ipairs(VERB) do
                    if sim:find(v) then
                        scanned = scanned + 1
                        local now = body:find("\n" .. ind .. "now = function") or body:find("\n" .. ind .. "effect = ")
                        if not now and not EXEMPT[key] then
                            missing[#missing + 1] = path .. ": " .. key
                        end
                        return
                    end
                end
            end
            -- multi-line opens only: a one-line entry (a talent row) must not swallow the next ability
            for key, body in text:gmatch("\n    ([%w_]+) = ({\n.-)\n    },") do
                check(key, body, "        ")
            end
            for key, body in text:gmatch('RegisterAbility%("([%w_]+)", {(.-)\n}%)') do
                check(key, body, "    ")
            end
        end
        assert.is_true(scanned > 60, "the scan found " .. scanned .. " handlers") -- the patterns still match
        table.sort(missing)
        assert.are.same({}, missing)
    end)

    it("runs removeBuff, spend, addStack and setCooldown through the context with Hekili's signatures", function()
        register("verbs_test", {
            id = 6161,
            now = function()
                removeBuff("spender_a")
                spend(4, "rage")
                addStack("spender_c", 15, 2)
                setCooldown("verbs_test", 30)
            end,
        })
        h.Class.auras.spender_c.max_stack = 5 -- addStack clamps at max_stack (1 when none), as Hekili's does
        start()
        cast(fs.SPENDER_A, 20) -- spender_a up (its `now`)
        local before = VS.Power(fs.RAGE, 21)
        local est = before.est
        cast(6161, 21)
        assert.is_nil(VS.Aura("player", fs.SPENDER_A, 21.1)) -- removeBuff
        assert.are.equal(math.max(est - 4, 0), VS.Power(fs.RAGE, 21.1).est) -- spend
        local spender_c, stacks = VS.Aura("player", fs.SPENDER_C, 21.1)
        assert.are.same({ 36, 2 }, { spender_c.est, stacks }) -- addStack( aura, duration, stacks ) on us
        local cd = VS.Cooldown(6161, 21.1)
        assert.are.same({ 51, "modelled" }, { cd.est, cd.basis }) -- setCooldown( action, duration )
        assert.are.equal("SPELL_AURA_REMOVED", rows[#rows - 1][1])
    end)

    it("evaluates a function `cooldown` in the belief's context at the cast (an aura shortens it)", function()
        register("cd_func", {
            id = 6162,
            cooldown = function()
                return buff.spender_a.up and 4 or 9 -- `buff` is the belief's: this file's _G has none
            end,
        })
        start()
        cast(6162, 20)
        assert.are.same({ 29, "modelled" }, { VS.Cooldown(6162, 20.1).est, VS.Cooldown(6162, 20.1).basis })
        assert.are.equal(9, VS.CooldownLength(6162))
        cast(fs.SPENDER_A, 30) -- spender_a up (its `now`)
        cast(6162, 31)
        assert.are.equal(35, VS.Cooldown(6162, 31.1).est)
        assert.are.equal(0, I.nowErrors)
    end)

    it("starts the cooldown at the cast's own time when its success folds late (GAP W)", function()
        register("cd_late", { id = 6167, cooldown = 9 })
        start()
        ctl.now = 20
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 6167) -- staged at 20
        I.Sources.Direct(VS.Obs.Haste, 20.3, 0, 0, 2) -- logged first: the fold's clock reaches 20.3 before the success
        ctl.Tick(20.31)
        VS.Drain(20.32)
        assert.are.equal(29, VS.Cooldown(6167, 20.4).est)
    end)

    it("starts a charged ability's recharge at the cast's own time when its success folds late (GAP W)", function()
        register("ch_late", { id = 6170, cooldown = 20, charges = 2, recharge = 20 })
        start()
        ctl.now = 20
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 6170) -- staged at 20
        I.Sources.Direct(VS.Obs.Haste, 20.3, 0, 0, 2) -- logged first: the fold's clock reaches 20.3 before the success
        ctl.Tick(20.31)
        VS.Drain(20.32)
        local ch, nx = VS.Charges(6170, 20.4)
        assert.are.same({ 1, 40 }, { ch.est, nx.est })
    end)

    it("brings a charged ability's next charge sooner with reduceCooldown", function()
        register("ch_test", { id = 6168, cooldown = 20, charges = 2, recharge = 20 })
        register("ch_cut", {
            id = 6169,
            now = function()
                reduceCooldown("ch_test", 5)
            end,
        })
        start()
        cast(6168, 10) -- 2 -> 1 charge, the next at 30
        local ch, nx = VS.Charges(6168, 10.1)
        assert.are.same({ 1, 30 }, { ch.est, nx.est })
        cast(6169, 12)
        ch, nx = VS.Charges(6168, 12.1)
        assert.are.same({ 1, 25, "modelled" }, { ch.est, nx.est, nx.basis })
        cast(6169, 13)
        cast(6169, 14)
        cast(6169, 15)
        cast(6169, 16) -- 20 s taken off: the charge came back at 10
        ch = VS.Charges(6168, 16.1)
        assert.are.equal(2, ch.est)
        assert.are.equal(0, I.nowErrors)
    end)

    it("lets a `now` end or shorten another ability's running cooldown (setCooldown, reduceCooldown)", function()
        register("cd_long", { id = 6163, cooldown = 60 })
        register("cd_reset", {
            id = 6164,
            now = function()
                setCooldown("cd_long", 0)
            end,
        })
        register("cd_cut", {
            id = 6165,
            now = function()
                reduceCooldown("cd_long", 20)
            end,
        })
        start()
        cast(6163, 10)
        assert.are.equal(70, VS.Cooldown(6163, 10.1).est)
        cast(6165, 12)
        assert.are.same({ 50, "modelled" }, { VS.Cooldown(6163, 12.1).est, VS.Cooldown(6163, 12.1).basis })
        cast(6164, 14)
        assert.are.equal(14, VS.Cooldown(6163, 14.1).est) -- ready at the reset
        cast(6165, 16)
        assert.are.equal(14, VS.Cooldown(6163, 16.1).est) -- a ready cooldown stays ready
        assert.are.equal(0, I.nowErrors)
    end)

    -- L2196 F3: a cooldown running unseen since the build (truth in [now, high end]) keeps its low end at now when cut
    it("keeps an unseen cooldown's low end at now when reduceCooldown cuts its high end (L2196)", function()
        register("cd_long", { id = 6163, cooldown = 60 })
        register("cd_cut", {
            id = 6165,
            now = function()
                reduceCooldown("cd_long", 20)
            end,
        })
        start()
        ctl.combat = true
        ctl.Fire("PLAYER_REGEN_DISABLED")
        ctl.cooldown[6163] = { isActive = true, isOnGCD = false } -- running at the first read, its times secret
        ctl.now = 10
        ctl.Fire("SPELL_UPDATE_COOLDOWN")
        ctl.Tick(10.01)
        VS.Drain(10.02)
        local hi = VS.Cooldown(6163, 10.1).est
        assert.is_true(hi >= 70, "the high end, a full length out: " .. hi)
        assert.are.equal(10.1, VS.Cooldown(6163, 10.1).lo)
        cast(6165, 12)
        local rec = VS.Cooldown(6163, 12.1)
        assert.are.same({ hi - 20, 12.1 }, { rec.est, rec.lo })
        assert.are.equal(0, I.nowErrors)
    end)

    it("keeps an unseen next charge's low end at now when reduceCooldown cuts its high end (L8)", function()
        register("ch_long", { id = 6163, cooldown = 60, charges = 2, recharge = 60 })
        register("cd_cut", {
            id = 6165,
            now = function()
                reduceCooldown("ch_long", 20)
            end,
        })
        start()
        ctl.combat = true
        ctl.Fire("PLAYER_REGEN_DISABLED")
        ctl.cooldown[6163] = { isActive = true, isOnGCD = false } -- no charge at the first read, the times secret
        ctl.now = 10
        ctl.Fire("SPELL_UPDATE_COOLDOWN")
        ctl.Tick(10.01)
        VS.Drain(10.02)
        local _, nx = VS.Charges(6163, 10.1)
        local hi = nx.est
        assert.is_true(hi >= 70, "the high end, a full recharge out: " .. hi)
        assert.are.equal(10.1, nx.lo)
        cast(6165, 12)
        _, nx = VS.Charges(6163, 12.1)
        assert.are.same({ hi - 20, 12.1 }, { nx.est, nx.lo })
        assert.are.equal(0, I.nowErrors)
    end)

    it("reads the player's level: UnitLevel at the start, then PLAYER_LEVEL_UP's new one", function()
        register("level_test", {
            id = 6166,
            now = function()
                gain(level / 10, "rage")
            end,
        })
        start()
        local est = VS.Power(fs.RAGE, 9).est
        cast(6166, 9)
        assert.are.equal(est + 2, VS.Power(fs.RAGE, 9.1).est) -- the fake client's level 20
        ctl.now = 10
        ctl.Fire("PLAYER_LEVEL_UP", 21)
        cast(6166, 11)
        assert.are.equal(est + 4.1, VS.Power(fs.RAGE, 11.1).est)
        assert.are.equal(0, I.nowErrors)
    end)

    it("writes summonTotem's slot expiry and facts as modelled, kept through our summon's in-combat update", function()
        register("totem_test", {
            id = 6262,
            now = function()
                summonTotem("totem_test", "air", 120) -- Hekili's signature: name, element, duration
                summonTotem("totem_test", "no_such_element", 5) -- an unknown element writes nothing
            end,
        })
        h.Class.totemSlots = { fire = 1, earth = 2, water = 3, air = 4 } -- the pack's declaration (L1827 row 5)
        start()
        ctl.Fire("PLAYER_REGEN_DISABLED")
        cast(6262, 20)
        ctl.now = 20.1
        ctl.Fire("PLAYER_TOTEM_UPDATE", 4) -- the summon's own update (no read in combat): not a destruction
        VS.Drain(20.2)
        local rec = VS.Totem(4, 21)
        assert.are.same({ 140, "modelled" }, { rec.est, rec.basis })
        assert.are.same({ 6262, "totem_test", 0, 20, 120 }, { VS.TotemFacts(4) })
        assert.are.same({ true, "totem_test", 20, 120, 0, 1, 6262 }, { ns.Facade.GetTotemInfo(4) })
        for slot = 1, 3 do
            assert.is_nil(VS.Totem(slot, 21))
        end
        ctl.now = 30
        ctl.Fire("PLAYER_TOTEM_UPDATE", 4) -- no cast of ours near it: destroyed
        VS.Drain(30.1)
        assert.is_nil(VS.Totem(4, 30.2))
    end)

    it("counts a gain or spend naming no tracked resource as the `now`'s error, writing nothing", function()
        register("bad_test", {
            id = 6262,
            now = function()
                gain(10, "health")
            end,
        })
        start()
        local est = VS.Power(fs.RAGE, 22).est
        cast(6262, 22)
        assert.are.equal(1, I.nowErrors)
        assert.is_truthy(tostring(I.nowError):find("health", 1, true))
        assert.are.equal(est, VS.Power(fs.RAGE, 22.1).est)
    end)

    describe("a debuff applied with no duration (gear-aware spec §5)", function()
        local IDOL = 900001
        -- spender_c's aura takes a function duration: 10 s, 12 s with the idol worn; dur_test applies it bare
        local function setup(duration)
            h.Class.auras.spender_c.duration = duration
            h.Class.gear = { idol = { IDOL } }
            register("dur_test", {
                id = 2688,
                now = function()
                    applyDebuff("target", "spender_c")
                end,
            })
            start()
        end
        local function idolDuration()
            return 10 + 2 * set_bonus.idol
        end
        local function wearIdol()
            ctl.inventory[18] = IDOL
            ctl.now = 40
            ctl.Fire("PLAYER_EQUIPMENT_CHANGED", 18, false)
            ctl.Tick(41.5) -- past the gear source's 1 s re-read
            VS.Drain(41.5)
        end

        it("writes the aura's own duration function's answer in the `now` context", function()
            setup(idolDuration)
            cast(2688, 20)
            assert.are.equal(30, VS.Aura("target", fs.SPENDER_C, 20.1).est)
            wearIdol()
            assert.are.equal(1, I.nowCtx.set_bonus.idol)
            cast(2688, 50)
            assert.are.equal(62, VS.Aura("target", fs.SPENDER_C, 50.1).est)
            assert.are.equal(0, I.nowErrors)
        end)

        it("counts a raising duration function once and writes nothing", function()
            setup(function()
                error("duration raised")
            end)
            cast(2688, 20)
            cast(2688, 30)
            assert.are.equal(1, I.nowErrors)
            assert.is_truthy(tostring(I.nowError):find("duration raised", 1, true))
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 30.1))
        end)

        it("allocates nothing across 1000 casts evaluating the duration", function()
            setup(idolDuration)
            wearIdol()
            function h:ForceUpdate() end
            cleu:UnregisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
            local t = 50
            local bytes = alloc.bytes(function()
                t = t + 1
                cast(2688, t)
            end, 1000)
            assert.are.equal(0, bytes)
            assert.are.equal(t + 12, VS.Aura("target", fs.SPENDER_C, t + 0.1).est)
        end)
    end)

    it("writes nothing when a `now` runs outside a cast (RunStressTest, an APL reading action.x.now)", function()
        start()
        local a = I.ab.bySpell[fs.SPENDER_C]
        local gen = VS.AuraGen("target")
        pcall(I.ab.now[a]) -- as DevTools' RunStressTest calls every function in ability.funcs
        assert.are.equal(gen, VS.AuraGen("target"))
        assert.is_nil(VS.Aura("target", fs.SPENDER_C, 1.5))
    end)

    -- mage-mana-belief review M6: the context's reads (I.NowAt) run before the verbs go live, so a raise there leaves
    -- them inert
    it("keeps the verbs inert after the context's reads raise before a `now`", function()
        start()
        local haste = I.Haste
        I.Haste = function()
            error("haste raised")
        end
        pcall(cast, fs.SPENDER_C, 30)
        I.Haste = haste
        local gen = VS.AuraGen("target")
        pcall(I.ab.now[I.ab.bySpell[fs.SPENDER_C]])
        assert.are.equal(gen, VS.AuraGen("target"))
    end)

    it("gives a tracked passive (ns.TrackPassive) no effects: no GCD, no cooldown", function()
        ns.TrackPassive(9898)
        start()
        local g = VS.Gcd(30).basis
        cast(9898, 30)
        assert.are.equal(g, VS.Gcd(30.1).basis)
        assert.are.equal(0, I.castsRun)
    end)

    it("counts a raising `now` and keeps folding the observations after it", function()
        register("boom_test", {
            id = 7777,
            now = function()
                error("now raised")
            end,
        })
        start()
        cast(7777, 30)
        assert.are.equal(1, I.nowErrors)
        assert.is_truthy(tostring(I.nowError):find("now raised"))
        cast(fs.SPENDER_C, 31)
        assert.are.equal(31 + 15, VS.Aura("target", fs.SPENDER_C, 31.1).est)
        assert.is_truthy(VS.Snapshot():find("errors=1", 1, true))
    end)

    it("reads talents, auras and resources through the context and answers knownRank from the belief", function()
        local seen = {}
        register("read_test", {
            id = 5151,
            now = function()
                seen.rank = talent.talent_a.rank
                seen.none = talent.not_a_talent.rank
                seen.spender_c = debuff.spender_c.up
                seen.shout = buff.spender_a.remains
                seen.rage = rage.current
                seen.known = knownRank({ fs.SPENDER_C, fs.SPENDER_C_R2 })
                seen.t = now
            end,
        })
        start()
        I.SetTalentRank(1, 2)
        cast(fs.SPENDER_C, 40)
        cast(5151, 41)
        assert.are.same({ 2, 0, true, 0, 41 }, { seen.rank, seen.none, seen.spender_c, seen.shout, seen.t })
        assert.is_number(seen.rage)
        assert.are.equal(0, seen.known) -- no rank in the fake spellbook
        ctl.known[fs.SPENDER_C_R2] = true
        ctl.Fire("SPELLS_CHANGED")
        cast(5151, 42)
        assert.are.equal(2, seen.known)
    end)

    it("reads totem.<element> from the belief's slots: up, remains; an unknown element is down", function()
        local seen = {}
        register("totem_air", {
            id = 6262,
            now = function()
                summonTotem("totem_air", "air", 120)
            end,
        })
        register("totem_read", {
            id = 6263,
            now = function()
                seen[1], seen[2], seen[3], seen[4] =
                    totem.air.up, totem.air.remains, totem.fire.up, totem.no_such_element.up
                seen[5], seen[6] = totem.air.expires, totem.air.active
            end,
        })
        h.Class.totemSlots = { fire = 1, earth = 2, water = 3, air = 4 }
        start()
        ctl.Fire("PLAYER_REGEN_DISABLED") -- out of combat poll 7 would read the fake client's empty slots
        cast(6262, 20)
        cast(6263, 25)
        assert.are.same({ true, 115, false, false, 140, true }, seen)
        cast(6263, 141) -- past the modelled expiry
        assert.are.same({ false, 0, false, false, 0, false }, seen)
        assert.are.equal(0, I.nowErrors)
    end)

    -- lane 6 (L1827 row 5): the element names are the pack's (def.totemSlots), none the core's; a rebuild drops the last
    it("takes totem.<element> and summonTotem's element names from the declared slots alone", function()
        local seen = {}
        register("totem_spirit", {
            id = 6262,
            now = function()
                summonTotem("totem_spirit", "spirit", 120)
                summonTotem("totem_spirit", "fire", 60) -- declared by no pack here: writes nothing
            end,
        })
        register("totem_read", {
            id = 6263,
            now = function()
                seen[1], seen[2], seen[3] = totem.spirit.up, totem.spirit.remains, totem.fire.up
            end,
        })
        h.Class.totemSlots = { spirit = 2 }
        start()
        ctl.Fire("PLAYER_REGEN_DISABLED")
        cast(6262, 20)
        cast(6263, 25)
        assert.are.same({ true, 115, false }, seen)
        assert.are.equal(140, VS.Totem(2, 21).est)
        assert.is_nil(VS.Totem(1, 21))
        h.Class.totemSlots = {}
        ns.BuildTracked()
        cast(6263, 26)
        assert.are.same({ false, 0, false }, seen)
        assert.are.equal(0, I.nowErrors)
    end)

    it(
        "reads action.<key>.in_range from the range poll's last plain answer: true unless the client said false",
        function()
            local seen = {}
            register("range_read", {
                id = 6264,
                now = function()
                    seen[1], seen[2], seen[3] =
                        action.spender_a.in_range, action.spender_c.in_range, action.no_such.in_range
                end,
            })
            start()
            ctl.known[fs.SPENDER_A], ctl.known[fs.SPENDER_C] = true, true
            ctl.ranges[fs.SPENDER_A], ctl.ranges[fs.SPENDER_C] = { 0, 5 }, { 8, 35 } -- a melee strike, a band
            ctl.Fire("SPELLS_CHANGED")
            cast(6264, 10)
            assert.are.same({ true, true, true }, seen) -- no poll yet: nothing said false
            ctl.distance.target = 20 -- in the band, out of melee
            ctl.Fire("PLAYER_TARGET_CHANGED")
            VS.Drain(10.5) -- the swap folded: the poll asks only with a target slot
            ctl.Tick(11)
            I.Sources.RunPolls(11)
            cast(6264, 12)
            assert.are.same({ false, true, true }, seen)
            ctl.distance.target = 2
            ctl.Tick(13)
            I.Sources.RunPolls(13)
            cast(6264, 14)
            assert.are.same({ true, false, true }, seen)
            assert.are.equal(0, I.nowErrors)
        end
    )

    it("reads settings.<name> as the core's plain copy, refreshed by Hekili:SettingsChanged", function()
        local seen = {}
        register("settings_read", {
            id = 6265,
            now = function()
                seen[1], seen[2], seen[3] = settings.behind, settings.threshold, settings.missing
            end,
        })
        h.State.spec = { id = 7 }
        local prof = { behind = true, threshold = 55, nested = {} }
        -- the shipped settings store (Engine/Settings.lua): unregistered keys pass through to the effective values
        local env = setmetatable({ Hekili = { Engine = {} } }, { __index = _G })
        local f = assert(loadfile("src/Hekili/Engine/Settings.lua"))
        setfenv(f, env)
        f("Hekili", {})
        h.Engine = env.Hekili.Engine
        h.Engine.settings.specs = { [7] = { settings = prof } }
        ns.PackID = function() end -- Spec/Packs.lua's (no priority here): the spec's own values only
        start() -- the build copies the active spec's settings
        cast(6265, 10)
        assert.are.same({ true, 55 }, seen)
        assert.is_nil(seen[3])
        assert.is_nil(I.nowCtx.settings.nested) -- plain values only
        prof.threshold, prof.behind = 60, false
        cast(6265, 11)
        assert.are.same({ true, 55 }, seen) -- a write without SettingsChanged: the copy stands
        h:SettingsChanged()
        cast(6265, 12)
        assert.are.same({ false, 60 }, seen)
        assert.are.equal(0, I.nowErrors)
    end)

    it("reads `haste` as the sim's 1 / (1 + spell haste) from the belief's last plain read", function()
        local seen = {}
        register("haste_read", {
            id = 6266,
            now = function()
                seen[1] = haste
            end,
        })
        start() -- clears the start read's log entry: read again
        ctl.spellHaste = 25
        ctl.Fire("UNIT_SPELL_HASTE", "player")
        cast(6266, 10)
        assert.are.equal(0.8, seen[1])
        ctl.spellHaste = -20 -- a slow: the sim does not clamp (State.lua: 1 / (1 + spell_haste))
        ctl.Fire("UNIT_SPELL_HASTE", "player")
        cast(6266, 10.5)
        assert.are.equal(1.25, seen[1])
        ctl.spellHaste = 0
        ctl.Fire("UNIT_SPELL_HASTE", "player")
        cast(6266, 11)
        assert.are.equal(1, seen[1])
        assert.are.equal(0, I.nowErrors)
    end)

    it("KnownID answers a tracked ability's known rank id, else its input unchanged (core edit E5)", function()
        start()
        assert.are.equal(fs.SPENDER_C, VS.KnownID(fs.SPENDER_C)) -- no rank known yet
        ctl.known[fs.SPENDER_C_R2] = true
        ctl.Fire("SPELLS_CHANGED")
        assert.are.equal(fs.SPENDER_C_R2, VS.KnownID(fs.SPENDER_C))
        assert.are.equal(fs.SPENDER_C_R2, VS.KnownID(fs.SPENDER_C_R2))
        assert.are.equal(424242, VS.KnownID(424242)) -- untracked
        assert.is_nil(VS.KnownID(nil))
        assert.are.equal("spender_c", VS.KnownID("spender_c"))
        assert.is_nil(ns.KnownSpellID) -- the engine asks range by ability ID; the facade's IsSpellInRange resolves the rank
    end)

    it("anchors a GCD at a hard cast's start once: a later instant cast of the same ability starts its own", function()
        register("slam_test", { id = 1464, cast = 1.5 })
        start()
        ctl.now = 10
        ctl.casting = { 10000, 11500 }
        ctl.Fire("UNIT_SPELLCAST_START", "player", "Cast-3", 1464)
        ctl.Tick(10.05)
        ctl.casting = nil
        cast(1464, 11.5)
        assert.are.equal(0, I.ab.castStartT[I.ab.bySpell[1464]])
        cast(1464, 20) -- instant this time
        local gcd = VS.Gcd(20.1)
        assert.are.equal("modelled", gcd.basis)
        assert.is_true(gcd.est > 20)
    end)

    it(
        "models the automatic GCD by kind: totem t + 1.0, spell t + 1.5 / haste, a declared gcdTime, the learned slot",
        function()
            register("totem_test", { id = 4501, gcd = "totem" })
            register("fixed_test", { id = 4502, gcdTime = 0.8 })
            start()
            cast(4501, 10)
            assert.are.equal(11, VS.Gcd(10.1).est)
            cast(fs.SPENDER_C, 20)
            assert.are.equal(21.5, VS.Gcd(20.1).est) -- haste 1
            cast(4502, 30)
            assert.are.equal(30.8, VS.Gcd(30.1).est)
            I.gcdLearned[1] = 1.4 -- the spell kind's learned length (Families/Casts.lua's falling edge)
            cast(fs.SPENDER_C, 40)
            assert.are.equal(41.4, VS.Gcd(40.1).est)
            cast(4501, 50)
            assert.are.equal(51, VS.Gcd(50.1).est) -- the totem kind keeps its own
        end
    )

    it(
        "models a spell-kind cast at t + 1.5 after three totem ones learned 1.0, and the next totem one at t + 1.0",
        function()
            register("totem_test", { id = 4501, gcd = "totem" })
            start()
            for _, t in ipairs({ 10, 12, 14 }) do
                cast(4501, t)
                I.Sources.Direct(VS.Obs.Cooldown, t, 0, 1, 1) -- the GCD's edges, 1.0 s apart
                I.Sources.Direct(VS.Obs.Cooldown, t + 1, 0, 0, 1)
                VS.Drain(t + 1.01)
            end
            assert.are.same({ 0, 1 }, I.gcdLearned)
            cast(fs.SPENDER_C, 16)
            assert.are.equal(17.5, VS.Gcd(16.1).est)
            cast(4501, 18)
            assert.are.equal(19, VS.Gcd(18.1).est)
        end
    )

    it("clears a stopped cast's start", function()
        register("slam_test", { id = 1464, cast = 1.5 })
        start()
        ctl.now = 10
        ctl.casting = { 10000, 11500 }
        ctl.Fire("UNIT_SPELLCAST_START", "player", "Cast-3", 1464)
        ctl.Tick(10.05)
        ctl.casting = nil
        ctl.Fire("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-3", 1464)
        ctl.Tick(10.5)
        VS.Drain(10.5)
        assert.are.equal(0, I.ab.castStartT[I.ab.bySpell[1464]])
    end)

    -- aura audit C11: a channel's `now_finish` (the belief's twin of the sim's `finish`) runs once the channel ran to
    -- its believed end; a channel broken earlier runs nothing.
    it("runs a channel's now_finish at a stop at its end, never at an earlier stop (aura audit C11)", function()
        h.Class.auras.inspire_test = { key = "inspire_test", id = 4611, duration = 5 }
        register("flay_test", { id = 4601, channeled = true })
        h.Class.abilities.flay_test.funcs.now_finish = function()
            applyBuff("inspire_test")
        end
        start()
        local function channel(t0, t1, stopAt)
            ctl.now = t0
            ctl.channel = { t0 * 1000, t1 * 1000 }
            ctl.Fire("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-9", 4601)
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-9", 4601)
            ctl.Tick(t0 + 0.01)
            VS.Drain(t0 + 0.02)
            ctl.now = stopAt
            ctl.channel = nil
            ctl.Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "Cast-9", 4601)
            ctl.Tick(stopAt + 0.01)
            VS.Drain(stopAt + 0.02)
        end
        channel(10, 13, 13) -- ran to its end
        local rec = VS.Aura("player", 4611, 13.1)
        assert.is_truthy(rec)
        assert.are.equal(18, rec.est)
        channel(20, 23, 21.5) -- broken: nothing
        assert.is_nil(VS.Aura("player", 4611, 21.6))
        channel(30, 33, 34) -- a stop a second past the end: another channel's, nothing
        assert.is_nil(VS.Aura("player", 4611, 34.1))
    end)

    -- aura audit C12: a pack's GCD modifier ({ aura, pct, spells }, Engine/Schema/Races.lua's list) cuts a spell-kind
    -- GCD in its scope while the aura is believed up, on top of the learned length (floor 1.0); a GCD it cut teaches
    -- no length.
    it("cuts a spell-kind GCD in scope while the modifier's aura is up, and learns no length from it (C12)", function()
        h.Class.auras.grace_test = { key = "grace_test", id = 4701, duration = 3 }
        register("grace_cast", {
            id = 4702,
            gcd = "off",
            now = function()
                applyBuff("grace_test")
            end,
        })
        register("other_test", { id = 4703 })
        ns.raceMods = {
            maxMods = {},
            costMods = {},
            gcdMods = { { aura = "grace_test", pct = -0.1, spells = { fs.SPENDER_C } } },
        }
        ns.ResourceIsPoints = function() -- unread since lane 6 (the build reads meta `points`); kept, no old-code cleanup
            return false
        end
        start()
        cast(4702, 10)
        cast(fs.SPENDER_C, 10.5)
        I.Sources.Direct(VS.Obs.Cooldown, 10.5, 0, 1, 1) -- its GCD's edges, 1.35 s apart
        I.Sources.Direct(VS.Obs.Cooldown, 11.85, 0, 0, 1)
        VS.Drain(11.9)
        assert.are.same({ 0, 0 }, I.gcdLearned) -- a cut GCD teaches nothing
        cast(4703, 12) -- out of scope
        assert.are.equal(13.5, VS.Gcd(12.1).est)
        I.gcdLearned[1] = 1.4
        cast(4702, 20)
        cast(fs.SPENDER_C, 20.5)
        assert.is_true(math.abs(VS.Gcd(20.6).est - (20.5 + 1.26)) < 0.002)
        I.gcdLearned[1] = 1.05
        cast(4702, 30)
        cast(fs.SPENDER_C, 30.5)
        assert.are.equal(31.5, VS.Gcd(30.6).est) -- 1.05 x 0.9 floors at 1.0
        cast(fs.SPENDER_C, 40) -- the aura ran out at 33
        assert.is_true(math.abs(VS.Gcd(40.1).est - 41.05) < 0.002)
    end)

    -- review M2: whether a modifier cut the GCD is fixed at its opening; an aura re-applied inside it (its window no
    -- longer covering the GCD's start) does not make the cut length a learned one at the fall.
    it("latches a GCD modifier's cut at the GCD's opening, not at its fall (C12, review M2)", function()
        h.Class.auras.grace_test = { key = "grace_test", id = 4701, duration = 3 }
        register("grace_cast", {
            id = 4702,
            gcd = "off",
            now = function()
                applyBuff("grace_test")
            end,
        })
        ns.raceMods = {
            maxMods = {},
            costMods = {},
            gcdMods = { { aura = "grace_test", pct = -0.1, spells = { fs.SPENDER_C } } },
        }
        ns.ResourceIsPoints = function()
            return false
        end
        start()
        cast(4702, 10)
        cast(fs.SPENDER_C, 10.5)
        I.Sources.Direct(VS.Obs.Cooldown, 10.5, 0, 1, 1)
        cast(4702, 11) -- re-applied inside the cut GCD: its window now starts after the GCD's
        I.Sources.Direct(VS.Obs.Cooldown, 11.85, 0, 0, 1)
        VS.Drain(11.9)
        assert.are.same({ 0, 0 }, I.gcdLearned)
    end)

    -- A modifier's aura gained after a GCD opened does not cut it, though the cast folds after the gain (a proc a
    -- spell batch after the cast, its walk heard before the cast's staged success).
    it("judges a GCD modifier at the GCD's opening, not at the fold of its cast (C12)", function()
        h.Class.auras.grace_test = { key = "grace_test", id = 4701, duration = 3 }
        ns.raceMods = {
            maxMods = {},
            costMods = {},
            gcdMods = { { aura = "grace_test", pct = -0.1, spells = { fs.SPENDER_C } } },
        }
        ns.ResourceIsPoints = function()
            return false
        end
        start()
        ctl.now = 10.5
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C) -- staged until the frame's flush
        ctl.now = 10.51
        ctl.auras.player.HELPFUL[1] = { spellId = 4701, expirationTime = 13.51, duration = 3, applications = 1 }
        ctl.Fire("UNIT_AURA", "player")
        ctl.Tick(10.51)
        VS.Drain(10.52)
        assert.is_true(VS.Gcd(10.6).est >= 12 - 0.002, tostring(VS.Gcd(10.6).est)) -- 1.5 s, not 1.35
    end)

    it(
        "spends a charge from the count caught up to the cast: recharges finished since the last sample count",
        function()
            register("charge_test", { id = 3131, charges = 2, recharge = 10 })
            start()
            local a = I.ab.bySpell[3131]
            I.ab.charges0[a], I.ab.next0[a] = 1, 10
            cast(3131, 25) -- the recharge at 10 finished: 2 charges at the cast
            local ch, nx = VS.Charges(3131, 25.1)
            assert.are.same({ 1, 35 }, { ch.est, nx.est })
        end
    )

    it("clamps addStack at the aura's max_stack", function()
        h.Class.auras.sunder_test = { key = "sunder_test", id = 7386, duration = 30, max_stack = 5 }
        register("stack_test", {
            id = 7387,
            now = function()
                addStack("sunder_test", 30, 3)
            end,
        })
        start()
        cast(7387, 5)
        cast(7387, 6)
        local _, stacks = VS.Aura("player", 7386, 6.1)
        assert.are.equal(5, stacks)
    end)

    it("spends stacks with removeStack (aura audit C4): expiry kept, down at 0, a down aura untouched", function()
        h.Class.auras.sunder_test = { key = "sunder_test", id = 7386, duration = 30, max_stack = 5 }
        register("stack_test", {
            id = 7387,
            now = function()
                addStack("sunder_test", 30, 2)
            end,
        })
        register("spend_test", {
            id = 7388,
            now = function()
                removeStack("sunder_test")
            end,
        })
        register("spend_all", {
            id = 7389,
            now = function()
                removeStack("sunder_test", 5)
            end,
        })
        start()
        cast(7388, 4) -- down: nothing to spend, nothing applied
        assert.is_nil(VS.Aura("player", 7386, 4.1))
        cast(7387, 5)
        cast(7388, 8)
        local rec, stacks = VS.Aura("player", 7386, 8.1)
        assert.are.same({ 35, 1, "modelled" }, { rec.est, stacks, rec.basis }) -- Hekili's removeStack( aura, stacks )
        cast(7388, 9) -- the last stack: down
        assert.is_nil(VS.Aura("player", 7386, 9.1))
        cast(7387, 10)
        cast(7389, 11) -- more than it holds: down
        assert.is_nil(VS.Aura("player", 7386, 11.1))
    end)

    describe("a stacking aura's cast beside a plain read of it", function()
        local j
        local function stackCast()
            h.Class.auras.sunder_test = { key = "sunder_test", id = 7386, duration = 30, max_stack = 5 }
            register("stack_test", {
                id = 7387,
                now = function()
                    addStack("sunder_test", 30, 1)
                end,
            })
            start()
            j = I.auras.bySpell[7386]
        end
        local function read(t, stacks) -- a plain read of the player's aura, logged at once (the cast is staged)
            I.Sources.Direct(VS.Obs.Read, t, j, 30, I.ReadOf.Aura + stacks * I.AURA_STACK)
        end
        local function stacks(t)
            return select(2, VS.Aura("player", 7386, t))
        end

        it("lets a read in the cast's frame win: the cast's stack is not added on top of it", function()
            stackCast()
            read(5, 1)
            cast(7387, 5)
            assert.are.same({ 1, "observed" }, { stacks(5.1), VS.Aura("player", 7386, 5.1).basis })
            read(6, 2)
            cast(7387, 6)
            assert.are.equal(2, stacks(6.1))
            assert.are.equal(2, I.auraReadsWon)
            assert.is_truthy(VS.Snapshot():find("aura reads won=2", 1, true))
        end)

        it("adds a stack per cast when no read is in the frame", function()
            stackCast()
            cast(7387, 5)
            assert.are.equal(1, stacks(5.1))
            read(5.5, 1) -- an older frame's read does not stop the next cast
            cast(7387, 6)
            assert.are.same({ 2, "modelled" }, { stacks(6.1), VS.Aura("player", 7386, 6.1).basis })
            assert.are.equal(0, I.auraReadsWon)
        end)

        it("applies a cast on a new target despite the old target's read in the same frame", function()
            start()
            local k = I.auras.bySpell[fs.SPENDER_C]
            I.Sources.Direct(VS.Obs.Read, 5, I.AURA_UNIT + k, 30, I.ReadOf.Aura + I.AURA_STACK) -- target A: up
            I.Sources.Direct(VS.Obs.TargetSwap, 5, 2, 1, 1) -- to target B (slot 2)
            cast(fs.SPENDER_C, 5)
            local rec, n = VS.Aura("target", fs.SPENDER_C, 5.1)
            assert.are.same({ "modelled", 1 }, { rec.basis, n })
            assert.are.equal(0, I.auraReadsWon)
        end)

        it("a Cooldown Manager light folded just before the cast is its own application: no double stack", function()
            stackCast()
            -- the CDM's open of a record believed down (Sources/Auras.lua apply), a frame before the cast's event
            I.Sources.Direct(VS.Obs.Read, 4.98, j, 3600, I.ReadOf.AuraOpen)
            cast(7387, 5)
            local rec, n = VS.Aura("player", 7386, 5.1)
            assert.are.same({ 1, 35 }, { n, rec.est }) -- addStack read it down: one stack, the cast's 30 s (F3)
            cast(7387, 6) -- the next cast stacks on our own record
            assert.are.equal(2, stacks(6.1))
        end)

        -- review S3: the light is the cast's own only when folded in the drain just before the cast's (or in it):
        -- drains, not seconds (the old 0.05 s window answered the opposite in both cases below)
        it("a CDM light 0.1 s before the cast, in the drain just before its drain, is its own application", function()
            stackCast()
            I.Sources.Direct(VS.Obs.Read, 4.9, j, 3600, I.ReadOf.AuraOpen)
            VS.Drain(4.92)
            cast(7387, 5)
            assert.are.equal(1, stacks(5.1))
        end)

        it("a CDM light 0.03 s before the cast but two drains before is an earlier application", function()
            stackCast()
            I.Sources.Direct(VS.Obs.Read, 4.97, j, 3600, I.ReadOf.AuraOpen)
            VS.Drain(4.975)
            VS.Drain(4.99)
            cast(7387, 5)
            assert.are.equal(2, stacks(5.1))
        end)

        it("lets a read after the modelled change win, as before", function()
            stackCast()
            cast(7387, 5)
            read(5.5, 3)
            I.Fold(5.6)
            assert.are.same({ 3, "observed" }, { stacks(5.6), VS.Aura("player", 7386, 5.6).basis })
        end)
    end)

    it("reaches no game API, no Hekili state and no _G from a `now`", function()
        local seen = {}
        -- compiled apart, so `state` is the global name, not this file's upvalue
        local make = loadstring(
            "local seen = ... return function() seen[1], seen[2], seen[3] = type(state), type(GetTime), type(_G) end"
        )
        register("iso_test", { id = 6363, now = make(seen) })
        start()
        cast(6363, 5)
        assert.are.same({ "nil", "nil", "nil" }, seen)
    end)

    it("counts a `now` assigning a global as its error, and the verbs survive it", function()
        register("glob_test", {
            id = 6464,
            now = function()
                gain = nil -- luacheck: ignore 121
            end,
        })
        start()
        cast(6464, 5)
        assert.are.equal(1, I.nowErrors)
        assert.is_truthy(tostring(I.nowError):find("gain", 1, true))
        assert.is_function(I.nowCtx.gain)
    end)

    it("skips and counts a `now` that is the ability's own handler (its environment stays Hekili's)", function()
        local f = function() end
        register("same_test", { id = 6565, now = f })
        h.Class.abilities.same_test.funcs.handler = f
        local env = getfenv(f)
        start()
        assert.is_false(I.ab.now[I.ab.bySpell[6565]])
        assert.are.equal(1, I.nowErrors)
        assert.are.equal(env, getfenv(f))
    end)

    it("allocates nothing across 1000 casts with `now` handlers", function()
        register("rage_test", {
            id = 2687,
            now = function()
                gain(1, "rage")
                applyDebuff("target", "spender_c", 15)
                summonTotem("rage_test", "fire", 30)
                summonPet("pet_a", 3600)
                summonPet("guardian_a", 18)
                local _ = talent.talent_a.rank + rage.current
            end,
        })
        register("charge_test", { id = 3131, charges = 2, recharge = 10 }) -- the charge step too
        h.Class.pets.guardian_a = { token = "guardian_a", cap = 2, duration = 18 }
        h.Class.totemSlots = { fire = 1 }
        start()
        function h:ForceUpdate() end -- the fake records each call; Hekili's own only sets fields
        cleu:UnregisterEvent("COMBAT_LOG_EVENT_UNFILTERED") -- the capturing subscriber allocates by design
        local t = 50
        local bytes = alloc.bytes(function()
            t = t + 1
            cast(2687, t)
            cast(fs.SPENDER_C, t + 0.5)
            cast(3131, t + 0.7)
        end, 1000)
        assert.are.equal(0, bytes)
    end)

    it("allocates nothing emitting aura rows, an energize row and the modelled-expiry REMOVED at the tick", function()
        register("rage_test", {
            id = 2687,
            now = function()
                gain(1, "rage")
            end,
        })
        start()
        function h:ForceUpdate() end
        cleu:UnregisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
        ctl.Fire("PLAYER_TARGET_CHANGED") -- a target GUID, so spender_c's rows have a destination
        local t = 50
        local emitted = I.Log.emitted
        local bytes = alloc.bytes(function()
            t = t + 20
            cast(fs.SPENDER_C, t) -- SPELL_AURA_APPLIED
            cast(2687, t + 1) -- SPELL_ENERGIZE
            ctl.Tick(t + 16) -- past spender_c's modelled expiry: SPELL_AURA_REMOVED
        end, 1000)
        assert.are.equal(0, bytes)
        assert.is_true(I.Log.emitted - emitted >= 1200 * 5) -- two casts, an aura, an energize and a removal each
    end)

    describe("our cast's own outcome (Obs.Avoided)", function()
        -- the cast, then the target's outcome `act` (nil: none) `dt` s later, then the drain
        local function castOutcome(id, t, act, dt, amount)
            ctl.now = t
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", id)
            if act then
                ctl.now = t + (dt or 0)
                ctl.Fire("UNIT_COMBAT", "target", act, "", amount or 0, 1)
            end
            ctl.Tick(t + 0.01)
            VS.Drain(t + 0.02)
            ctl.Tick(t + 0.03)
        end
        local function begin()
            h.Class.resources.rage.state.meta = { refundOnAvoid = 0.8 } -- the class's default share
            h.Class.abilities.spender_c.refundOnAvoid = true -- the ability refunds: the default share
            start()
            ctl.Fire("PLAYER_TARGET_CHANGED")
            ctl.usable[fs.SPENDER_C] = { true, false } -- rage >= 10: pinned at 10 before the cast
            ctl.now = 4
            VS.Drain(4)
            ctl.usable[fs.SPENDER_C] = nil
        end

        it("a crit in the cast's frame runs the ability's onCrit: its gain at the crit (GAP T)", function()
            h.Class.abilities.spender_c.funcs.onCrit = function()
                gain(5, "rage") -- luacheck: ignore 113 (the `now` context's verb)
            end
            begin()
            h.Class.abilities.spender_c.funcs.onCrit = nil
            ctl.now = 5
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C) -- 10 paid: 0
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 100, 1)
            ctl.Tick(5.01)
            VS.Drain(5.02)
            assert.are.equal(5, VS.Power(fs.RAGE, 5.1).est)
            ctl.now = 6
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_C)
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 100, 1) -- a plain hit: nothing
            ctl.Tick(6.01)
            VS.Drain(6.02)
            assert.are.equal(0, VS.Power(fs.RAGE, 6.1).est)
        end)

        -- (SHA-120 r6, owner 2026-12-19: Water Shield's globe at our own spell crit) `consume(aura)` in an onCrit (or a
        -- reaction) spends one stack of our aura as a `consumedBy` hit does: at most one a `consumeIcd` window, the window
        -- shared with those hits (wowsims's one ICD timer for both triggers, shields.go spendGlobe), the aura down at 0;
        -- it answers whether it spent
        it("an onCrit's consume spends one stack a consumeIcd window shared with consumedBy hits, down at 0", function()
            h.Class.auras.sunder_test = {
                key = "sunder_test",
                id = 7386,
                duration = 600,
                max_stack = 3,
                consumedBy = { BLOCK = true },
                consumeIcd = 3.5,
            }
            register("stack_test", {
                id = 7387,
                now = function()
                    applyBuff("sunder_test", 600, 3) -- luacheck: ignore 113 (the `now` context's verb)
                end,
            })
            local spent = {}
            h.Class.abilities.spender_c.funcs.onCrit = function()
                spent[#spent + 1] = consume("sunder_test") -- luacheck: ignore 113 (the `now` context's verb)
            end
            begin()
            h.Class.abilities.spender_c.funcs.onCrit = nil
            local function after(t)
                ctl.Tick(t + 0.01)
                VS.Drain(t + 0.02)
                return select(2, VS.Aura("player", 7386, t + 0.05)) or 0
            end
            local function crit(t)
                ctl.now = t
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 100, 1)
                return after(t)
            end
            local function hit(t)
                ctl.now = t
                ctl.Fire("UNIT_COMBAT", "player", "BLOCK", "", 0, 1)
                return after(t)
            end
            cast(7387, 4.5)
            -- inside the first crit's window: a crit and a hit spend none; at the window's end the hit takes the last
            assert.are.same({ 2, 2, 2, 1, 0, 0 }, { crit(5), crit(6), hit(7), crit(8.5), hit(12), crit(16) })
            assert.are.same({ true, false, true, false }, spent)
            assert.are.equal(0, I.nowErrors, tostring(I.nowError))
        end)

        -- aura audit C10: the ability's `onLand` runs once its cast is settled as landed (a hit or a crit paid to
        -- it), never on an avoid, and never at a close with no row (live, avoids pay nothing either: L317).
        it("runs onLand at a landed hit or crit, never at an avoid or an unpaid close (aura audit C10)", function()
            local lands = {}
            h.Class.abilities.spender_c.funcs.onLand = function()
                lands[#lands + 1] = now -- luacheck: ignore 113 (the `now` context's time)
            end
            begin()
            h.Class.abilities.spender_c.funcs.onLand = nil
            castOutcome(fs.SPENDER_C, 5, "WOUND", 0, 100) -- a hit
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_C)
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 100, 1) -- a crit lands too
            ctl.Tick(10.01)
            VS.Drain(10.02)
            castOutcome(fs.SPENDER_C, 15, "DODGE") -- avoided: nothing
            castOutcome(fs.SPENDER_C, 20) -- no row: not presumed (an avoid's row would be as unseen live)
            ctl.now = 25
            ctl.Tick(25)
            VS.Drain(25.01)
            assert.are.same({ 5, 10 }, lands)
        end)

        -- hotfix 0.8.6 (L1239): `onAvoid` runs at the latest cast's own dodge, parry or miss, at the outcome; never at
        -- a hit, a deflect or evade (reactions only), or an outcome nobody can attribute.
        it("runs onAvoid at the latest cast's own avoid only, at the outcome's time", function()
            local avoids = {}
            h.Class.abilities.spender_c.funcs.onAvoid = function()
                avoids[#avoids + 1] = now -- luacheck: ignore 113 (the `now` context's time)
            end
            begin()
            h.Class.abilities.spender_c.funcs.onAvoid = nil
            castOutcome(fs.SPENDER_C, 5, "WOUND", 0, 100)
            castOutcome(fs.SPENDER_C, 10, "PARRY", 0.3)
            castOutcome(fs.SPENDER_C, 15, "EVADE")
            castOutcome(fs.SPENDER_C, 20, "MISS", 0.7) -- past the landing window: no one's
            assert.are.same({ 10.3 }, avoids)
            assert.are.equal(0, I.nowErrors)
        end)

        -- (L2061, the twin of lane R14's reopen rule) a full resist's undo is a fact only when it changes a believed
        -- value: a record it closes (or a landing-only gain it takes back, L1845); a cast whose `now` wrote nothing
        -- changes nothing, so it counts none
        for _, aura in ipairs({ true, false }) do
            it(
                ("a full resist of a cast that wrote %s counts %s"):format(
                    aura and "a target aura" or "nothing",
                    aura and "one fact" or "none"
                ),
                function()
                    if not aura then
                        h.Class.abilities.spender_c.funcs.now = function() end
                    end
                    begin()
                    local n = ns.Facade.FactCount()
                    castOutcome(fs.SPENDER_C, 5, "RESIST")
                    assert.are.equal(1, I.avoidsRun)
                    assert.are.equal(n + (aura and 1 or 0), ns.Facade.FactCount())
                end
            )
        end

        -- (L1917, fable-tr1-decision.md D2) an avoid two of our casts could own in their own frames, one the latest
        -- success: the latest's, as a full resist (target undo only): its debuff down, no refund, no onAvoid, its
        -- SPELL_MISSED; the payment is final at once (pass 1: never held, so no later stage can refund either)
        it("a same-frame avoid goes to the latest success as a target undo only: no refund, no onAvoid", function()
            rt.on(I)
            local avoids = 0
            register("frame_test", { id = 2690, startsCombat = true }) -- a default FRAME ticket, any school
            h.Class.abilities.spender_c.funcs.onAvoid = function()
                avoids = avoids + 1
            end
            begin()
            h.Class.abilities.spender_c.funcs.onAvoid = nil
            local T = I.Tickets
            ctl.now = 5
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 2690)
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_C) -- 10 paid: 0
            local n = #rows
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            for i = 1, T.CAP do
                assert.are_not.equal(T.TENT, T.state[i])
                assert.are.equal(0, T.held[i])
            end
            ctl.Tick(5.01)
            VS.Drain(5.02)
            ctl.Tick(5.03)
            VS.Drain(5.5)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 5.5))
            assert.are.same({ 0, 0, 1 }, { VS.Power(fs.RAGE, 5.5).est, avoids, I.avoidsRun })
            assert.are.same({ 1, 0 }, { T.ties, T.divergent })
            local missed = {}
            for k = n + 1, #rows do
                if rows[k][1] == "SPELL_MISSED" then
                    missed[#missed + 1] = rows[k][3]
                end
            end
            assert.are.same({ fs.SPENDER_C }, missed)
            assert.are.equal("cast_narrow>pay_cast>latest_success_tie>=cast", rt.chain("latest_success_tie"))
        end)

        it("a crit a pending swing explains runs no onCrit; one in the newer cast's frame is its (GAP T)", function()
            rt.on(I)
            local crits = 0
            h.Class.abilities.spender_c.funcs.onCrit = function()
                crits = crits + 1
            end
            begin()
            h.Class.abilities.spender_c.funcs.onCrit = nil
            ctl.now = 4.526
            ctl.Fire("PLAYER_SWING", 3.6, 0) -- due to land about 5.0 (the main hand's 0.474 s)
            ctl.now = 5
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 100, 1) -- the swing's crit, not the cast's
            ctl.Tick(5.01)
            VS.Drain(5.02)
            assert.are.equal(0, crits)
            ctl.now = 20
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_C)
            ctl.now = 20.2
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", fs.SPENDER_C) -- two of ours pending
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 100, 1)
            ctl.Tick(20.21)
            VS.Drain(20.22)
            -- unit-registry spec §3.4: only the newer cast's frame holds it at pass (a), so it is that cast's (before
            -- 2026-10-22 any other cast in its landing window made it nobody's)
            assert.are.equal(1, crits)
            ctl.now = 30
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-4", fs.SPENDER_C)
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 100, 1) -- alone: the cast's
            ctl.Tick(30.01)
            VS.Drain(30.02)
            assert.are.equal(2, crits)
            assert.are.equal(
                "cast_narrow>tie_crit_not_cast>pay_cast>=cast>cast_narrow>pay_cast>=cast>cast_narrow>pay_cast>=cast",
                rt.chain("tie_crit_not_cast")
            )
        end)

        it("keeps an onCrit's target writes out of the cast's undo: an avoid after it leaves them (GAP T)", function()
            h.Class.abilities.spender_c.funcs.onCrit = function()
                applyDebuff("target", "spender_a", 120) -- luacheck: ignore 113 (the `now` context's verb)
            end
            begin()
            h.Class.abilities.spender_c.funcs.onCrit = nil
            ctl.now = 5
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 100, 1)
            ctl.Tick(5.01)
            VS.Drain(5.02)
            I.Sources.Direct(VS.Obs.Avoided, 5.1, I.ab.bySpell[fs.SPENDER_C], 5, I.HitKind.DODGE) -- the latest cast's
            VS.Drain(5.12)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 5.2)) -- the cast's own write, undone
            assert.are.equal(125, VS.Aura("target", fs.SPENDER_A, 5.2).est) -- the crit's write stays
        end)

        it("Map (secret GUIDs): an avoid after a tab leaves the new target's auras alone (lane A)", function()
            ctl.guid.target = fake.SECRET
            begin()
            ctl.now = 5
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C) -- on mob A
            ctl.Tick(5.01)
            VS.Drain(5.02)
            ctl.now = 5.05
            ctl.Fire("PLAYER_TARGET_CHANGED") -- tab to mob B (its GUID secret, no plate: a new ID)
            VS.Drain(5.06)
            assert.is_true(I.curSlot > 0) -- the Map premise: an ID's slot, no identity to compare
            local j = I.auras.bySpell[fs.SPENDER_C]
            I.AuraModel(2, j, 5.06, 20, 1, 5.06, VS.Obs.CastSuccess, true) -- B carries the debuff (an earlier cast)
            I.Sources.Direct(VS.Obs.Avoided, 5.1, I.ab.bySpell[fs.SPENDER_C], 5, I.HitKind.DODGE) -- the cast on A
            VS.Drain(5.12)
            local rec = VS.Aura("target", fs.SPENDER_C, 5.2)
            assert.is_not_nil(rec) -- A's pre-cast auras are not B's
            assert.are.equal(20, rec.est)
        end)

        it("a dodge in the cast's frame: no debuff, 80% of the cost back, a REMOVED row", function()
            begin()
            castOutcome(fs.SPENDER_C, 5, "DODGE")
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 5.1))
            local rage = VS.Power(fs.RAGE, 5.1)
            assert.are.same({ 8, "modelled", VS.Obs.Avoided }, { rage.est, rage.basis, rage.last.modelled.event })
            assert.are.same({ "SPELL_AURA_REMOVED", fs.SPENDER_C }, { rows[#rows][1], rows[#rows][3] })
            assert.are.equal(1, I.avoidsRun)
        end)

        it('a declared "debuff": its dodge refunds the same 80% (Obs.Avoided)', function()
            h.Class.abilities.spender_c.expects = "debuff"
            begin()
            castOutcome(fs.SPENDER_C, 5, "DODGE")
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 5.1))
            assert.are.equal(8, VS.Power(fs.RAGE, 5.1).est)
            assert.are.equal(1, I.avoidsRun)
        end)

        -- (L1832) what the `now` gained the ability's own slot comes only with a landing (wowsims rogue.go:107-114: Relentless
        -- Strikes inside ApplyFinisher, eviscerate.go:35-38): an avoid takes it back with the refund, as no spend
        it("an avoid takes back what the `now` gained the cost's slot, then refunds", function()
            h.Class.abilities.spender_c.funcs.now = function()
                gain(5, "rage") -- luacheck: ignore 113 (the `now` context's verb)
            end
            begin()
            castOutcome(fs.SPENDER_C, 5, "DODGE") -- 10 -> 0 paid, +5 gained, dodged: 8 back, the 5 out
            assert.are.same({ 8, 1 }, { VS.Power(fs.RAGE, 5.1).est, I.avoidsRun })
        end)
        it("a cast whose avoid refunds nothing keeps what its `now` gained (no landing's gain)", function()
            h.Class.abilities.spender_c.funcs.now = function()
                gain(5, "rage") -- luacheck: ignore 113 (the `now` context's verb)
            end
            h.Class.resources.rage.state.meta = { refundOnAvoid = 0.8 }
            start()
            ctl.Fire("PLAYER_TARGET_CHANGED")
            ctl.usable[fs.SPENDER_C] = { true, false } -- pinned at 10 before the cast
            ctl.now = 4
            VS.Drain(4)
            ctl.usable[fs.SPENDER_C] = nil
            castOutcome(fs.SPENDER_C, 5, "DODGE")
            assert.are.same({ 5, 1 }, { VS.Power(fs.RAGE, 5.1).est, I.avoidsRun })
        end)
        it("a landed cast keeps what its `now` gained the cost's slot", function()
            h.Class.abilities.spender_c.funcs.now = function()
                gain(5, "rage") -- luacheck: ignore 113 (the `now` context's verb)
            end
            begin()
            castOutcome(fs.SPENDER_C, 5, "WOUND", 0, 40)
            assert.are.same({ 5, 0 }, { VS.Power(fs.RAGE, 5.1).est, I.avoidsRun })
        end)

        it("a wound: the debuff stays and nothing comes back", function()
            begin()
            castOutcome(fs.SPENDER_C, 5, "WOUND", 0, 40)
            assert.are.equal(20, VS.Aura("target", fs.SPENDER_C, 5.1).est)
            assert.are.equal(0, VS.Power(fs.RAGE, 5.1).est)
            assert.are.equal(0, I.avoidsRun)
        end)

        -- L2058 (stage 4 Fable S4-2): the server refunds an avoided cast at its success, so a usable answer between the
        -- cast and its late avoid row already saw the refund; a ticketless spend from the slot before the row must not
        -- make the row's refund count it a second time (the floor over the truth by the share)
        it(
            "an avoided cast, an answer that saw its refund, a ticketless spend, then its late row: refunded once",
            function()
                h.Class.resources.rage.state.meta = { refundOnAvoid = 0.8 }
                h.Class.abilities.spender_c.refundOnAvoid = true
                h.Class.abilities.spender_b.spend = 35 -- the usable probe
                start()
                ctl.Fire("PLAYER_TARGET_CHANGED")
                ctl.power[fs.RAGE] = 40
                ctl.now = 4
                ctl.Fire("UNIT_POWER_FREQUENT", "player", "RAGE")
                VS.Drain(4)
                ctl.power[fs.RAGE] = nil -- secret from here
                ctl.Fire("PLAYER_REGEN_DISABLED")
                VS.Drain(4.5)
                assert.are.equal(40, VS.Power(fs.RAGE, 4.5).est)
                cast(fs.SPENDER_C, 5) -- dodged: 10 paid, 8 back at the success (the truth 38)
                ctl.usable[fs.SPENDER_B] = { true, false } -- the client shows 38: 35 usable
                ctl.Fire("SPELL_UPDATE_USABLE")
                ctl.now = 5.1
                VS.Drain(5.1)
                ctl.usable[fs.SPENDER_B] = nil
                assert.is_true(VS.Power(fs.RAGE, 5.1).lo >= 35)
                cast(fs.SPENDER_A, 5.2) -- ticketless: 10 more (the truth 28)
                ctl.now = 5.45
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- the dodge's row, late
                ctl.Tick(5.46)
                VS.Drain(5.47)
                assert.are.equal(1, I.avoidsRun)
                local r = VS.Power(fs.RAGE, 5.5)
                assert.is_true(
                    r.lo <= 28 and 28 <= r.hi,
                    ("lo %.2f est %.2f hi %.2f, truth 28"):format(r.lo, r.est, r.hi)
                )
            end
        )

        -- REFUND-B (L2058 trace, Fury L24 viewer-recast seed 6): the avoided cast's own onAvoid spends back its `now` gain,
        -- the only spend since the cast; an answer since raised lo by less than the refund, so it may not hold it: the
        -- slot after the cast plus the share, less what the onAvoid took, is a floor (the late branch's). An answer that
        -- did see the refund (over the pool without it) keeps lo there: the share is not counted again.
        local function strikeAvoided(probe)
            h.Class.resources.rage.state.meta = { refundOnAvoid = 0.8 }
            h.Class.abilities.spender_c.refundOnAvoid = true
            h.Class.abilities.spender_a.funcs.now = function()
                gain(10, "rage", 10) -- luacheck: ignore 113 (the `now` context's verb; floor none, est 10, top 20)
            end
            h.Class.abilities.spender_c.funcs.now = function()
                gain(2, "rage", 2) -- luacheck: ignore 113 (a landing's proc: est 2, top 4)
            end
            h.Class.abilities.spender_c.funcs.onAvoid = function()
                spend(2, "rage") -- luacheck: ignore 113 (its avoid takes that gain back)
            end
            h.Class.abilities.spender_b.spend = probe -- the usable probe
            start()
            ctl.Fire("PLAYER_TARGET_CHANGED")
            ctl.power[fs.RAGE] = 40
            ctl.now = 4
            ctl.Fire("UNIT_POWER_FREQUENT", "player", "RAGE")
            VS.Drain(4)
            ctl.power[fs.RAGE] = nil -- secret from here
            ctl.Fire("PLAYER_REGEN_DISABLED")
            VS.Drain(4.5)
            cast(fs.SPENDER_A, 4.6) -- 10 paid, its roll 10 +- 10 (the truth its average 40): lo 30 est 40 hi 50
            cast(fs.SPENDER_C, 5) -- dodged: 10 paid, 8 back at the success, no proc: the truth 38 (30 without the refund)
            ctl.usable[fs.SPENDER_B] = { true, false }
            ctl.Fire("SPELL_UPDATE_USABLE")
            ctl.now = 5.1
            VS.Drain(5.1)
            ctl.usable[fs.SPENDER_B] = nil
            assert.is_true(VS.Power(fs.RAGE, 5.1).lo >= probe)
            ctl.now = 5.45
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- the dodge's row, late
            ctl.Tick(5.46)
            VS.Drain(5.47)
            assert.are.equal(1, I.avoidsRun)
            return VS.Power(fs.RAGE, 5.5)
        end

        it("an avoided cast's onAvoid spend, an answer under the refund: the refund's floor still holds", function()
            local r = strikeAvoided(25) -- the pool without the refund (30) answers 25 too
            assert.is_true(r.lo <= 38 and 38 <= r.hi, ("lo %.2f est %.2f hi %.2f, truth 38"):format(r.lo, r.est, r.hi))
            assert.is_true(r.lo >= 26 - 1e-9, ("lo %.2f: 20 after the spend + 8, less the onAvoid's 2"):format(r.lo))
            assert.is_true(r.est >= 38 - 1e-9, ("est %.2f: 30 after the spend + 2 + 8 - 2"):format(r.est))
        end)

        it("an avoided cast's onAvoid spend, an answer over the pool without it: the refund once", function()
            local r = strikeAvoided(35) -- only the refunded pool answers 35
            assert.is_true(r.lo <= 38 and 38 <= r.hi, ("lo %.2f est %.2f hi %.2f, truth 38"):format(r.lo, r.est, r.hi))
        end)

        -- (L2379 round 4, rage-forecast-ruling-2 I1 by the real path) the avoid row's refund (I.Refund with castT)
        -- clamps the top to a short answer's from before a white swing: the swing's lift stays in it, and that swing's
        -- row then takes it back once
        it(
            "a spend, a short answer, a white swing, the spend's avoid row, the swing's row: hi holds the truth",
            function()
                begin() -- usable at 10: the truth 14 here
                local calls, refund = 0, I.Refund
                I.Refund = function(r, d, t, held, dL, dH, fE, fL, castT)
                    calls = calls + 1
                    assert.are.same({ false, 5 }, { held, castT })
                    return refund(r, d, t, held, dL, dH, fE, fL, castT)
                end
                local function at(t, ...)
                    ctl.now = t
                    ctl.Fire(...)
                    ctl.Tick(t + 0.01)
                    VS.Drain(t + 0.02)
                end
                at(5, "UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C) -- 10 paid, 8 back: the truth 12
                ctl.usable[fs.SPENDER_B] = { false, true } -- 15 short: the top 14.99
                at(5.1, "SPELL_UPDATE_USABLE")
                ctl.usable[fs.SPENDER_B] = nil
                at(5.2, "PLAYER_SWING", 3.6, 0) -- the truth 12 + 9 = 21
                at(5.35, "UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- the cast's avoid row
                local r = VS.Power(fs.RAGE, 5.4) -- held: the swing is a second candidate for that row (T.Divergent)
                assert.is_true(r.hi >= 21, ("avoid row: lo %.2f est %.2f hi %.2f, truth 21"):format(r.lo, r.est, r.hi))
                at(5.65, "UNIT_COMBAT", "target", "WOUND", "", 45, 1) -- the swing's row
                r = VS.Power(fs.RAGE, 5.7)
                I.Refund = refund
                assert.are.same({ 1, 1 }, { calls, I.avoidsRun }) -- the avoid ran at the swing's row: the refund, then its step
                assert.is_true(r.hi >= 21, ("swing row: lo %.2f est %.2f hi %.2f, truth 21"):format(r.lo, r.est, r.hi))
            end
        )

        -- (L1832) The point fact: a cast whose `now` gains a slot the client answers plain in combat landed when a plain
        -- read after it shows the slot risen, and was avoided when a read PT_AVOID (0.3 s) or more after it shows no rise; that
        -- read beats the rows' timing. Silent at the slot's max, on a secret read (the target-bound read's substituted 0),
        -- and with no plain read past the window: the row's verdict stands.
        describe("the point fact (a `now` gain of a slot read plain in combat)", function()
            local POINTS = 4
            local TARGET_POINTS = { onTarget = true, points = true } -- the packs' combo points (L1827 rows 1, 3)
            local function beginPoints(before, noAura)
                h.Class.resources.combo_points = { type = POINTS, state = { meta = TARGET_POINTS } }
                h.Class.abilities.spender_c.funcs.now = function()
                    if not noAura then -- noAura: a builder that writes no target aura (Shred)
                        applyDebuff("target", "spender_c", 15) -- luacheck: ignore 113 (the `now` context's verb)
                    end
                    gain(1, "combo_points") -- luacheck: ignore 113 (the `now` context's verb)
                end
                ctl.power[POINTS], ctl.powerMax[POINTS] = before, 5
                begin()
                ctl.Fire("PLAYER_REGEN_DISABLED")
                ctl.now = 4.5
                VS.Drain(4.5) -- an in-combat plain read: the slot is readable
            end
            -- the cast at 5, the points `after` from its success on, its outcome row `act` (nil: none) 4 ms after, then a
            -- drain inside the window (5.02) and one past it (5.4)
            local function castRead(act, after)
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.comboPoints.target = after
                if act then
                    ctl.now = 5.004
                    ctl.Fire("UNIT_COMBAT", "target", act, "", 0, 1)
                end
                ctl.Tick(5.01)
                VS.Drain(5.02)
                ctl.now = 5.4
                ctl.Tick(5.4)
                VS.Drain(5.4)
            end
            local function landedState()
                local rec = VS.Aura("target", fs.SPENDER_C, 5.5)
                return { rec and rec.est or false, VS.Power(fs.RAGE, 5.5).est, I.avoidsRun }
            end

            it("a dodge row in the cast's frame and the points risen: landed, the row is another's", function()
                beginPoints(2)
                castRead("DODGE", 3)
                assert.are.same({ 20, 0, 0 }, landedState())
            end)
            it("an extra point (a crit's) proves the landing as well", function()
                beginPoints(2)
                castRead("DODGE", 4)
                assert.are.same({ 20, 0, 0 }, landedState())
            end)
            it("no row and no rise by a read past the window: avoided, undone with 80% back", function()
                beginPoints(2)
                castRead(nil, 2)
                assert.are.same({ false, 8, 1 }, landedState())
            end)
            it("a dodge row and no rise: undone once", function()
                beginPoints(2)
                castRead("DODGE", 2)
                assert.are.same({ false, 8, 1 }, landedState())
            end)
            it("at the slot's max: silent, a cast with no row stays landed", function()
                beginPoints(5)
                castRead(nil, 5)
                assert.are.same({ 20, 0, 0 }, landedState())
            end)
            it("at the slot's max: silent, a dodge row's verdict stands", function()
                beginPoints(5)
                castRead("DODGE", 5)
                assert.are.same({ false, 8, 1 }, landedState())
            end)
            it("a secret read (the target-bound read's 0) is no fact: a cast with no row stays landed", function()
                beginPoints(2)
                castRead(nil, fake.SECRET)
                assert.are.same({ 20, 0, 0 }, landedState())
            end)
            it("a secret read is no fact: a dodge row's verdict stands", function()
                beginPoints(2)
                castRead("DODGE", fake.SECRET)
                assert.are.same({ false, 8, 1 }, landedState())
            end)
            -- a drain at t reading `points` on the target
            local function readAt(t, points)
                ctl.now = t
                ctl.comboPoints.target = points
                ctl.Tick(t)
                VS.Drain(t)
            end
            -- probe-cp-lag-2026-11-25.txt: 4 of 33 landed builders' points came 0.102-0.119 s after the success
            it("a point 0.119 s late: the read before it, inside the window, waits; landed", function()
                beginPoints(2)
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                readAt(5.1, 2)
                readAt(5.2, 3)
                assert.are.same({ 20, 0, 0 }, landedState())
            end)
            -- (review I1) live, the point comes in the success's frame and a row ~0.47 s after it: a foreign avoid paid to
            -- the cast after the fact decided "landed" goes out as the cast's SPELL_MISSED at the cast's stamp, and
            -- Hekili's missable hook drops a record applied at that stamp; the record re-opens at the row instead
            it(
                "a foreign avoid row after the deciding read: landed, its record no longer at the cast's stamp",
                function()
                    beginPoints(2)
                    ctl.now = 5
                    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                    readAt(5.02, 3) -- the fact: landed
                    ctl.now = 5.47
                    ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                    readAt(5.5, 3)
                    local rec, _, applied = VS.Aura("target", fs.SPENDER_C, 5.5)
                    assert.are.same({ 20, 0, 0 }, landedState())
                    assert.is_true(rec ~= nil and math.abs(applied - 5) >= 0.01, tostring(applied))
                end
            )
            -- (L1848, cp-fact-3 open item 2) an off-GCD cast that opens no ticket (expects none: Feral Berserk/Dash,
            -- Rogue Cold Blood/Sprint/Evasion) between the builder and its late row took the undo journal, so the row's
            -- Obs.Avoided no longer named the latest cast: a landed builder's record was not re-opened (Hekili's missable
            -- hook drops it: Rake suggested again), an avoided one's late row undid and refunded nothing
            local function offGcd(t)
                h.Class.abilities.spender_a.spend = 0 -- expects none (no startsCombat): no ticket, no avoid row
                ctl.now = t
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_A)
            end
            it("an off-GCD cast between a landed builder and a foreign late avoid row: the record re-opens", function()
                beginPoints(2)
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                readAt(5.02, 3) -- the fact: landed
                offGcd(5.2)
                readAt(5.22, 3)
                ctl.now = 5.47
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                readAt(5.5, 3)
                local rec, _, applied = VS.Aura("target", fs.SPENDER_C, 5.5)
                assert.are.same({ 20, 0, 0 }, landedState())
                assert.is_true(rec ~= nil and math.abs(applied - 5) >= 0.01, tostring(applied))
            end)
            it("an off-GCD cast between an avoided builder and its own late avoid row: undone, 80% back", function()
                beginPoints(2)
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                readAt(5.1, 2) -- no rise yet, inside PT_AVOID: the fact waits
                offGcd(5.2)
                readAt(5.22, 2)
                ctl.now = 5.47
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                readAt(5.5, 2)
                assert.are.same({ false, 8, 1 }, landedState())
            end)
            -- (review I2, re-review R1) a ticketless cast that gains the fact's own slot inside an avoided builder's
            -- PT_AVOID: its points are no rise of the builder's, so it ends the fact silently (the rows' verdict
            -- stands), whether the builder's row came before it or after. The cast is the real Rogue pack's
            -- Premeditation (expects none, its `now`: +2)
            local premeditation
            local function pointsOffGcd()
                premeditation = premeditation
                    or require("Forever.helpers.load_druid").load(nil, "src/Hekili_Rogue/Rogue.lua", "ROGUE").abilities.premeditation
                assert.is_false(premeditation.startsCombat)
                h.Class.abilities.spender_a.funcs.now = premeditation.now
            end
            it("an avoided builder's early row, then a ticketless cast gaining 2 points: undone, 80% back", function()
                pointsOffGcd()
                beginPoints(2)
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.now = 5.08
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                readAt(5.09, 2) -- the row held by the fact, inside PT_AVOID
                offGcd(5.1)
                readAt(5.15, 4) -- the ticketless cast's two points
                readAt(5.5, 4)
                assert.are.same({ false, 8, 1 }, landedState())
            end)
            it("a ticketless cast gaining 2 points, then the avoided builder's late row: undone, 80% back", function()
                pointsOffGcd()
                beginPoints(2)
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                offGcd(5.1)
                readAt(5.15, 4)
                ctl.now = 5.47
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                readAt(5.5, 4)
                assert.are.same({ false, 8, 1 }, landedState())
            end)
            -- (L2053, L1848-R3) a landed builder whose point reads only after the ticketless +2 (live: 4 of 33 points
            -- came 0.10-0.12 s late): the +2 raises the fact's base by 2 and the fact stays open, so the read 5 (2 + 1 +
            -- 2) still proves the landing and a foreign late row is another's (was: the fact ended silently and that
            -- row undid the landed builder, 80% of its cost refunded over the truth)
            it("a ticketless cast gaining 2 points, then the landed builder's point late: still landed", function()
                pointsOffGcd()
                beginPoints(2)
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                offGcd(5.05)
                readAt(5.12, 5) -- the builder's late point with the +2
                ctl.now = 5.47
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                readAt(5.5, 5)
                assert.are.same({ 20, 0, 0 }, landedState())
            end)
            -- the +2 at the slot's max leaves no room for the builder's point: silent, the rows' verdict stands
            it("a ticketless cast gaining 2 points up to the max: silent, the late row's verdict stands", function()
                pointsOffGcd()
                beginPoints(3)
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                offGcd(5.05)
                readAt(5.12, 5)
                ctl.now = 5.47
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                readAt(5.5, 5)
                assert.are.same({ false, 8, 1 }, landedState())
            end)
            -- (L2053 precondition, today's order) a +2 read folded before the ticketless cast's success already reads
            -- as the builder's landing (raising the base at the success adds no new wrong case)
            it("a +2 read folded before the ticketless cast's success reads as the builder's landing", function()
                pointsOffGcd()
                beginPoints(2)
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                readAt(5.12, 4) -- the +2 first (the builder avoided)
                offGcd(5.13)
                readAt(5.5, 4)
                assert.are.same({ 20, 0, 0 }, landedState())
            end)
            -- (re-review R2) the fact ends after the ticketless cast's `now`, not inside its gain: the held row's undo
            -- runs the builder's onAvoid (Rogue Ghostly Strike's), whose nested call must not leave the rest of the
            -- cast's `now` inert or timed at the row
            it(
                "an early held row undone for a builder with an onAvoid: the ticketless cast's later verbs still run",
                function()
                    h.Class.abilities.spender_c.funcs.onAvoid = function() end
                    h.Class.abilities.spender_a.funcs.now = function()
                        gain(2, "combo_points") -- luacheck: ignore 113 (the `now` context's verb)
                        applyBuff("spender_a", 120) -- luacheck: ignore 113
                    end
                    beginPoints(2)
                    ctl.now = 5
                    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                    ctl.now = 5.08
                    ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                    readAt(5.09, 2)
                    offGcd(5.1)
                    readAt(5.15, 4)
                    readAt(5.5, 4)
                    local buff = VS.Aura("player", fs.SPENDER_A, 5.5)
                    assert.are.same({ false, 8, 1 }, landedState())
                    assert.is_true(buff ~= nil and buff.est > 120, buff and tostring(buff.est))
                    assert.are.same({ 0, 4 }, { I.nowErrors, VS.Power(4, 5.5).est })
                end
            )
            it(
                "a landed builder, then a ticketless cast gaining 2 points and a foreign late row: still landed",
                function()
                    pointsOffGcd()
                    beginPoints(2)
                    ctl.now = 5
                    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                    readAt(5.02, 3) -- the fact: landed, decided before the ticketless cast
                    offGcd(5.1)
                    readAt(5.15, 5)
                    ctl.now = 5.47
                    ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                    readAt(5.5, 5)
                    assert.are.same({ 20, 0, 0 }, landedState())
                end
            )
            -- (lane R14, review m2) the re-open is a fact only when a record comes back: a builder whose `now` wrote no
            -- target aura (Shred) re-opens nothing, and its point is a resource reading (not counted)
            for _, aura in ipairs({ true, false }) do
                it(
                    ("a foreign avoid after the deciding read counts %s"):format(aura and "one fact" or "none"),
                    function()
                        beginPoints(2, not aura)
                        ctl.now = 5
                        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                        readAt(5.02, 3) -- the fact: landed
                        readAt(5.3, 3)
                        local n = ns.Facade.FactCount()
                        ctl.now = 5.47
                        ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                        readAt(5.5, 3)
                        assert.are.equal(n + (aura and 1 or 0), ns.Facade.FactCount())
                    end
                )
            end
            -- the same with the Cooldown Manager on (its item proven, lit by the landing): no regression against the
            -- undo's close and the light's re-open that came before the point fact
            it("the same with the cast's Cooldown Manager item proven and lit: landed, no refund", function()
                table.insert(ctl.viewer.sets[2], 502)
                ctl.viewer.infos[502] = { spellID = fs.SPENDER_C }
                local ti = ctl.ViewerItem("BuffIconCooldownViewer", 1, 502)
                beginPoints(2)
                ctl.auras.target.HARMFUL[1] = fake.SECRET
                ctl.Fire("UNIT_AURA", "target")
                readAt(4.6, 2)
                ctl.ViewerAura(ti, "target")
                readAt(4.7, 2)
                ctl.ViewerClear(ti)
                readAt(4.8, 2)
                assert.is_true(I.PRESENCE.viewer.proven[502])
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.now = 5.015
                ctl.ViewerAura(ti, "target") -- the landing's light
                readAt(5.02, 3)
                ctl.now = 5.47
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                readAt(5.5, 3)
                readAt(6, 3)
                local rec, _, applied = VS.Aura("target", fs.SPENDER_C, 6)
                assert.are.same({ 0, 0 }, { VS.Power(fs.RAGE, 6).est, I.avoidsRun })
                assert.is_true(rec ~= nil and rec.est > 6 and math.abs(applied - 5) >= 0.01, tostring(applied))
            end)
            -- the same capture (seq 121 -> 124): a crit's second point 0.089 s after the first, with no cast of its own;
            -- the next builder's slot before it is the count after that point, so its avoid is not read as a rise
            it("a crit's late extra point, then an avoided builder: that builder is undone", function()
                beginPoints(2)
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                readAt(5.02, 3)
                readAt(5.2, 4)
                ctl.now = 6
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_C)
                readAt(6.02, 4)
                readAt(6.4, 4)
                local rec = VS.Aura("target", fs.SPENDER_C, 6.5)
                assert.are.same({ 20, 1 }, { rec and rec.est or false, I.avoidsRun }) -- the first cast's record back
            end)
            -- (review M9) the other silences: the rows' verdict stands (a dodge row refunds 8), or with no row the cast
            -- stays landed
            local function rageAvoids(t)
                return { VS.Power(fs.RAGE, t).est, I.avoidsRun }
            end
            local function castDodge()
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.now = 5.004
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            end
            it("a target swap since the cast is silent: a rise on the new target proves nothing", function()
                beginPoints(2)
                castDodge()
                ctl.Tick(5.006)
                VS.Drain(5.008) -- the cast's fold: the fact opens on this target
                ctl.now = 5.01
                ctl.guid.target = "Creature-2"
                ctl.Fire("PLAYER_TARGET_CHANGED")
                readAt(5.02, 3)
                readAt(5.4, 3)
                assert.are.same({ 8, 1 }, rageAvoids(5.5))
            end)
            it("the target's death since the cast is silent: a rise read after it proves nothing", function()
                beginPoints(2)
                castDodge()
                ctl.Tick(5.006)
                VS.Drain(5.008)
                I.Sources.Direct(VS.Obs.TargetGone, 5.01, I.targetSlot)
                readAt(5.02, 3)
                readAt(5.4, 3)
                assert.are.same({ 8, 1 }, rageAvoids(5.5))
            end)
            it(
                "a death told with no slot is the target's, silent too: a rise read after it proves nothing #pin",
                function()
                    beginPoints(2)
                    castDodge()
                    ctl.Tick(5.006)
                    VS.Drain(5.008)
                    I.Sources.Direct(VS.Obs.TargetGone, 5.01, 0)
                    readAt(5.02, 3)
                    readAt(5.4, 3)
                    assert.are.same({ 8, 1 }, rageAvoids(5.5))
                end
            )
            -- (TIF-B fix round 2) Only the target's own death ends the check: a remembered mob's (or, under Map, its lost
            -- plate) says nothing of our points. World "guid" the open world, "token" a dungeon (every GUID secret).
            local function twoMobs(world)
                local function mob(m)
                    return world == "token" and fake.SECRET or "Creature-" .. m
                end
                ctl.guid.target = mob(1)
                beginPoints(2)
                for m = 1, 2 do -- mob 2 is remembered, then mob 1 is the target
                    ctl.guid["nameplate" .. m] = mob(m)
                    ctl.Fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. m)
                end
                for m = 2, 1, -1 do
                    ctl.guid.target, ctl.unitIs.target = mob(m), "nameplate" .. m
                    ctl.now = 4.8 - m * 0.1
                    ctl.Fire("PLAYER_TARGET_CHANGED")
                    readAt(ctl.now, 2)
                end
                local gone = {}
                I.On(VS.Obs.TargetGone, function(o)
                    gone[#gone + 1] = o.a == I.curSlot and "target" or "other"
                end)
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                readAt(5.02, 2)
                return gone
            end
            for _, w in ipairs({ { "guid", "the open world" }, { "token", "a dungeon" } }) do
                it(
                    "another remembered mob's death leaves the check on: avoided, undone with 80% back, " .. w[2],
                    function()
                        local gone = twoMobs(w[1])
                        ctl.dead.nameplate2 = true
                        ctl.Fire("UNIT_DIED", ctl.guid.nameplate2)
                        readAt(5.1, 2)
                        readAt(5.4, 2)
                        assert.are.same({ "other" }, gone)
                        assert.are.same({ false, 8, 1 }, landedState())
                    end
                )
                -- the open world remembers a mob past its plate, so nothing is told there
                local pin = w[1] == "guid" and " #pin" or ""
                it("so does its lost plate, " .. w[2] .. pin, function()
                    local gone = twoMobs(w[1])
                    ctl.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
                    ctl.guid.nameplate2 = nil
                    readAt(5.1, 2)
                    readAt(5.4, 2)
                    assert.are.same(w[1] == "token" and { "other" } or {}, gone)
                    assert.are.same({ false, 8, 1 }, landedState())
                end)
                it("the target's own death ends it: no undo, no refund, " .. w[2] .. " #pin", function()
                    local gone = twoMobs(w[1])
                    ctl.dead.target, ctl.dead.nameplate1 = true, true
                    readAt(5.1, 2)
                    readAt(5.4, 2)
                    assert.are.same({ "target" }, gone)
                    assert.are.same({ false, 0, 0 }, landedState()) -- its debuffs died with it
                end)
            end
            -- (TIF-B) A builder SENT at one mob whose success finds another one targeted is not judged by the new target's
            -- points (I.CastSlot, L1734); one SENT at the current target is, a tab away and back between included.
            -- `at`: the mob it is SENT at; `path`: the targets between the SENT and the success.
            local function sentAt(world, at, path, points)
                local function mob(m)
                    return world == "token" and fake.SECRET or "Creature-" .. m
                end
                local function target(m, t)
                    ctl.guid.target, ctl.unitIs.target, ctl.now = mob(m), "nameplate" .. m, t
                    ctl.Fire("PLAYER_TARGET_CHANGED")
                    readAt(t + 0.005, points)
                end
                ctl.guid.target = mob(1)
                beginPoints(points)
                for m = 1, 2 do
                    ctl.guid["nameplate" .. m] = mob(m)
                    ctl.Fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. m)
                end
                target(3 - at, 4.6)
                target(at, 4.7)
                ctl.now = 4.9
                ctl.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", "Cast-1", fs.SPENDER_C)
                for k, m in ipairs(path) do
                    target(m, 4.9 + 0.02 * k)
                end
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
            end
            for _, w in ipairs({ { "guid", "the open world" }, { "token", "a dungeon" } }) do
                -- the kill in the success's frame forgets the mob's slot before the cast folds (I.CastSlot -1)
                for _, m in ipairs({ { "dies at the success", 5 }, { "dies after it", 5.1 }, { "lives on" } }) do
                    it(("sent at a mob that %s, then a tab: no undo, no refund, %s"):format(m[1], w[2]), function()
                        sentAt(w[1], 2, { 1 }, 0)
                        for _, t in ipairs({ 5, 5.1, 5.4 }) do
                            if m[2] == t then
                                ctl.dead.nameplate2 = true
                                ctl.Fire("UNIT_DIED", ctl.guid.nameplate2)
                            end
                            readAt(t + 0.01, 0)
                        end
                        assert.are.same({ false, 0, 0 }, landedState()) -- its debuff is the other mob's
                    end)
                end
                it("sent at the current target: avoided is found out, " .. w[2] .. " #pin", function()
                    sentAt(w[1], 1, {}, 2)
                    readAt(5.02, 2)
                    readAt(5.4, 2)
                    assert.are.same({ false, 8, 1 }, landedState())
                end)
                it("sent at the current target: landed stays landed, " .. w[2] .. " #pin", function()
                    sentAt(w[1], 1, {}, 2)
                    readAt(5.02, 3)
                    readAt(5.4, 3)
                    assert.are.same({ 20, 0, 0 }, landedState())
                end)
                it("a tab away and back before the success: avoided is found out, " .. w[2] .. " #pin", function()
                    sentAt(w[1], 1, { 2, 1 }, 2)
                    readAt(5.02, 2)
                    readAt(5.4, 2)
                    assert.are.same({ false, 8, 1 }, landedState())
                end)
                it("a tab away and back before the success: landed stays landed, " .. w[2] .. " #pin", function()
                    sentAt(w[1], 1, { 2, 1 }, 2)
                    readAt(5.02, 3)
                    readAt(5.4, 3)
                    assert.are.same({ 20, 0, 0 }, landedState())
                end)
            end
            it("a fall since the cast is silent: a cast with no row stays landed", function()
                beginPoints(2)
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                readAt(5.02, 1)
                readAt(5.4, 1)
                assert.are.same({ 20, 0, 0 }, landedState())
            end)
            it("the next cast silences the fact: its own fact decides it", function()
                beginPoints(2)
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                readAt(5.02, 2)
                ctl.now = 5.1
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_C)
                readAt(5.2, 2)
                readAt(5.45, 2) -- the second cast avoided: undone once; the first stays landed
                assert.are.equal(1, I.avoidsRun)
                assert.are.equal(20, VS.Aura("target", fs.SPENDER_C, 5.5).est)
            end)
            -- (review M8) a secret UnitPower read ends the slot's plainness: no fact opens, the row decides at once
            it("a secret read of a pooled counter before the cast: no fact, a dodge row undoes at once", function()
                h.Class.resources.holy_power = { type = 9 }
                h.Class.abilities.spender_c.funcs.now = function()
                    applyDebuff("target", "spender_c", 15) -- luacheck: ignore 113 (the `now` context's verb)
                    gain(1, "holy_power") -- luacheck: ignore 113 (the `now` context's verb)
                end
                ctl.power[9], ctl.powerMax[9] = 2, 5
                begin()
                ctl.Fire("PLAYER_REGEN_DISABLED")
                ctl.now = 4.5
                VS.Drain(4.5) -- plain
                ctl.power[9] = fake.SECRET
                ctl.now = 4.8
                ctl.Tick(4.8)
                VS.Drain(4.8) -- secret
                castDodge()
                ctl.Tick(5.01)
                VS.Drain(5.02)
                assert.are.same({ 8, 1 }, rageAvoids(5.02))
            end)
            -- (RP-ROG part 2) The spend fact, the mirror for a finisher whose `now` spends the points (wowsims: only a
            -- landed finisher spends them, rogue.go ApplyFinisher; an avoided one keeps them): a plain read after the
            -- cast showing the slot fallen proves the landing, so a white swing's avoid row in the cast's frame (the
            -- loop's Subtlety Rupture / Death Mark) is another's and refunds nothing. No fall decides nothing (the
            -- point's timing is measured for builders only): the row's verdict stands.
            local function beginSpend(before, gainRage, may)
                h.Class.resources.combo_points = { type = POINTS, state = { meta = TARGET_POINTS } }
                h.Class.abilities.spender_c.funcs.now = function()
                    applyDebuff("target", "spender_c", 15) -- luacheck: ignore 113 (the `now` context's verb)
                    if gainRage and may then -- a landing-only chance gain (Relentless Strikes under 100%, L1852 a)
                        mayGain(gainRage, "rage") -- luacheck: ignore 113 (the `now` context's verb)
                    elseif gainRage then -- a landing-only gain of the cost's slot (Rogue's Relentless Strikes)
                        gain(gainRage, "rage") -- luacheck: ignore 113 (the `now` context's verb)
                    end
                    spend(before, "combo_points") -- luacheck: ignore 113 (the `now` context's verb)
                end
                ctl.power[POINTS], ctl.powerMax[POINTS] = before, 5
                begin()
                ctl.Fire("PLAYER_REGEN_DISABLED")
                ctl.now = 4.5
                VS.Drain(4.5)
            end
            it(
                "a finisher: a dodge row in the cast's frame and the points spent: landed, the row is another's",
                function()
                    beginSpend(3)
                    castRead("DODGE", 0)
                    assert.are.same({ 20, 0, 0 }, landedState())
                end
            )
            it("a finisher: a dodge row and the points kept: the row's verdict stands, undone once", function()
                beginSpend(3)
                castRead("DODGE", 3)
                assert.are.same({ false, 8, 1 }, landedState())
            end)
            it("a finisher: no row and the points kept: silent, the cast stays landed", function()
                beginSpend(3)
                castRead(nil, 3)
                assert.are.same({ 20, 0, 0 }, landedState())
            end)
            -- (SPEND-HI, L2127, owner belief-range-is-a-range) While the fact holds the cast's own avoid row, the
            -- outcome is unknown: hi carries the refund an avoid would give (the share, 8), lo and est stay (the refund
            -- is no fact yet). The decision collapses it: avoided, est and lo take it; landed, hi drops back.
            local function rage(t)
                local p = VS.Power(fs.RAGE, t)
                local function c(v) -- to the hundredth: the probe's top is 11 - EPS
                    return math.floor(v * 100 + 0.5) / 100
                end
                return { c(p.est), c(p.lo), c(p.hi) }
            end
            -- the cast at 5 with the points `after`, its dodge row 4 ms on, and the drain inside the hold
            local function castHeld(after)
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.comboPoints.target = after
                ctl.now = 5.004
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                ctl.Tick(5.01)
                VS.Drain(5.02)
            end
            local function drainAt(t, points)
                ctl.comboPoints.target = points
                ctl.now = t
                ctl.Tick(t)
                VS.Drain(t)
            end
            -- `boot` (beginSpend / beginPoints) with a probe at 11 rage short before the cast: rage in [10, 11), so after
            -- the cast's 10 the top (1) is under an avoid's truth (8)
            local function tight(boot, n)
                local probe = h.Class.abilities.spender_a
                probe.spendType, probe.spend = "rage", 11
                boot(n)
                ctl.usable[fs.SPENDER_A] = { false, true }
                drainAt(4.7, n)
                ctl.usable[fs.SPENDER_A] = nil
            end
            it("a finisher held: hi holds the possible refund, est and lo do not; avoided: they take it", function()
                tight(beginSpend, 3)
                castHeld(3)
                assert.are.same({ 0, 0, 8.99 }, rage(5.02))
                drainAt(5.4, 3)
                assert.are.same({ 8, 8, 8.99 }, rage(5.4))
                assert.are.equal(1, I.avoidsRun)
            end)
            it("a finisher held, then its points fall late inside the hold: landed, hi back, no lift left", function()
                tight(beginSpend, 3)
                castHeld(3)
                assert.are.same({ 0, 0, 8.99 }, rage(5.02))
                drainAt(5.15, 0) -- the capture's late Bite fall (0.134 s)
                assert.are.same({ 0, 0, 0.99 }, rage(5.15))
                drainAt(5.4, 0)
                assert.are.same({ 0, 0, 0.99 }, rage(5.4))
                assert.are.same({ 20, 0, 0 }, landedState())
            end)
            it("a finisher whose fall comes with its row: landed in that drain, no lift", function()
                tight(beginSpend, 3)
                castHeld(0)
                assert.are.same({ 0, 0, 0.99 }, rage(5.02))
            end)
            -- (SPEND-LO, L2153, owner belief-range-is-a-range) The floor's mirror: a finisher whose `now` gains the cost's
            -- slot more than the avoid gives back (12 against the share's 8) holds a range whose landed truth is [12, 13)
            -- and avoided truth [8, 9): while held, lo carries no part of the gain the avoid would take back (12 - 8),
            -- est and hi stay; the decision collapses it as before.
            local function gaining(n)
                beginSpend(n, 12)
            end
            it(
                "a finisher gaining more than its share, held: lo without the gain's excess; avoided: as before",
                function()
                    tight(gaining, 3)
                    castHeld(3)
                    assert.are.same({ 12, 8, 12.99 }, rage(5.02))
                    drainAt(5.4, 3)
                    assert.are.same({ 8, 8, 8.99 }, rage(5.4))
                    assert.are.equal(1, I.avoidsRun)
                end
            )
            it("a finisher gaining more than its share, held, then its points fall late: landed, lo back", function()
                tight(gaining, 3)
                castHeld(3)
                assert.are.same({ 12, 8, 12.99 }, rage(5.02))
                drainAt(5.15, 0)
                assert.are.same({ 12, 12, 12.99 }, rage(5.15))
                drainAt(5.4, 0)
                assert.are.same({ 12, 12, 12.99 }, rage(5.4))
                assert.are.equal(0, I.avoidsRun)
            end)
            it(
                "a finisher gaining more than its share, held, an answer raising lo, then landed: lo not lifted past it",
                function()
                    local b = h.Class.abilities.spender_b
                    b.spendType, b.spend = "rage", 9
                    tight(gaining, 3)
                    castHeld(3)
                    ctl.usable[fs.SPENDER_B] = { true, false } -- usable at 9: lo up to 9, a fact (the truth is [12, 13))
                    drainAt(5.1, 3)
                    ctl.usable[fs.SPENDER_B] = nil
                    assert.are.same({ 12, 9, 12.99 }, rage(5.1))
                    drainAt(5.15, 0)
                    assert.are.same({ 12, 9, 12.99 }, rage(5.15)) -- not 13: the lowered part is not added on the answer's floor
                end
            )
            it("a finisher gaining more than its share, held, a ticketless spend clamped at 0, then landed", function()
                tight(gaining, 3)
                castHeld(3)
                drainAt(5.08, 3)
                ctl.now = 5.1 -- the probe (11 rage, no ticket: the hold stays) takes lo 8 to 0, 3 short of its 11
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_A)
                drainAt(5.12, 3)
                assert.are.same({ 1, 0, 1.99 }, rage(5.12))
                drainAt(5.15, 0)
                assert.are.same({ 1, 0, 1.99 }, rage(5.15)) -- a spend since: lo stays low (wide), the truth [1, 2)
            end)
            it("a finisher gaining more than its share whose fall comes with its row: landed, its gain kept", function()
                tight(gaining, 3)
                castHeld(0)
                assert.are.same({ 12, 12, 12.99 }, rage(5.02))
            end)
            -- (MAY-HI, L1852 (a), owner 2026-11-28) a finisher whose `now` may gain the cost's slot (a chance under
            -- 100%) lifts hi alone by it, so the run's own-slot accounting books it as the `now`'s top gain: while
            -- held, hi holds the larger of the landed-and-procced truth and the avoided one (no second lift); avoided,
            -- the lift goes back out with the undo (no landing, no proc), the share comes in.
            local function mayGaining(n)
                beginSpend(n, 12, true)
            end
            local function mayGaining5(n)
                beginSpend(n, 5, true)
            end
            it("a finisher that may gain more than its share, held: hi holds the gain, no second lift", function()
                tight(mayGaining, 3)
                castHeld(3)
                assert.are.same({ 0, 0, 12.99 }, rage(5.02))
                drainAt(5.4, 3)
                assert.are.same({ 8, 8, 8.99 }, rage(5.4)) -- avoided: the lift out, the share in
                assert.are.equal(1, I.avoidsRun)
            end)
            it("a finisher that may gain more than its share, held, then its points fall late: hi keeps it", function()
                tight(mayGaining, 3)
                castHeld(3)
                drainAt(5.15, 0)
                assert.are.same({ 0, 0, 12.99 }, rage(5.15))
                drainAt(5.4, 0)
                assert.are.same({ 0, 0, 12.99 }, rage(5.4))
                assert.are.equal(0, I.avoidsRun)
            end)
            it("a finisher that may gain less than its share, held: hi holds the share; landed: the gain", function()
                tight(mayGaining5, 3)
                castHeld(3)
                assert.are.same({ 0, 0, 8.99 }, rage(5.02))
                drainAt(5.15, 0)
                assert.are.same({ 0, 0, 5.99 }, rage(5.15))
            end)
            -- a fact inside the hold (a short answer at 10: the truth [8, 9) avoided or [0, 1) landed without the proc)
            -- already holds the pool without the lift: the avoid's undo then takes no top back (hi holds the share)
            it("a finisher that may gain, a short answer inside the hold, then avoided: hi keeps the share", function()
                local b = h.Class.abilities.spender_b
                b.spendType, b.spend = "rage", 10
                tight(mayGaining, 3)
                castHeld(3)
                ctl.usable[fs.SPENDER_B] = { false, true } -- short of 10: the top 10 - EPS, under the lifted 12.99
                drainAt(5.11, 3) -- past I.GAIN_SHOWS: a fact, not a read before the proc showed
                ctl.usable[fs.SPENDER_B] = nil
                drainAt(5.4, 3)
                local p = rage(5.4)
                assert.are.equal(1, I.avoidsRun)
                assert.is_true(p[3] >= 8.99 and p[2] <= 8, ("lo %.2f hi %.2f, the truth [8, 9)"):format(p[2], p[3]))
            end)
            -- the same guard on a certain gain's top (`gain`, booked): a short answer at 10 past I.GAIN_SHOWS (the gain
            -- did not come: the truth [8, 9) avoided) already holds the pool without it; the undo takes no top back
            it("a finisher that gains, a short answer inside the hold, then avoided: hi keeps the share", function()
                local b = h.Class.abilities.spender_b
                b.spendType, b.spend = "rage", 10
                tight(gaining, 3)
                castHeld(3)
                ctl.usable[fs.SPENDER_B] = { false, true } -- short of 10: the top 10 - EPS, under the booked 12.99
                drainAt(5.11, 3)
                ctl.usable[fs.SPENDER_B] = nil
                drainAt(5.4, 3)
                local p = rage(5.4)
                assert.are.equal(1, I.avoidsRun)
                assert.is_true(p[3] >= 8.99 and p[2] <= 8, ("lo %.2f hi %.2f, the truth [8, 9)"):format(p[2], p[3]))
            end)
            it("a builder held: the same ceiling, then avoided (no rise) or landed (a late rise)", function()
                tight(beginPoints, 2)
                castHeld(2)
                assert.are.same({ 0, 0, 8.99 }, rage(5.02))
                drainAt(5.4, 2)
                assert.are.same({ 8, 8, 8.99 }, rage(5.4))
            end)
            it("a builder held, then its point late: landed, hi back", function()
                tight(beginPoints, 2)
                castHeld(2)
                drainAt(5.12, 3)
                assert.are.same({ 0, 0, 0.99 }, rage(5.12))
                assert.are.same({ 20, 0, 0 }, landedState())
            end)
            it("a fact under the top inside the hold (a short answer) keeps its top at the landing", function()
                local b = h.Class.abilities.spender_b
                b.spendType, b.spend = "rage", 5
                tight(beginSpend, 3)
                castHeld(3)
                ctl.usable[fs.SPENDER_B] = { false, true } -- short of 5: the top 5 - EPS, under the lifted 9
                drainAt(5.1, 3)
                ctl.usable[fs.SPENDER_B] = nil
                local held = rage(5.1)
                drainAt(5.15, 0)
                local p = rage(5.15)
                assert.is_true(held[3] < 5, ("held hi %.3f"):format(held[3]))
                assert.are.same({ 0, 0, held[3] }, p) -- not the lift taken off a top a fact set since
            end)
            -- (ROWS-2, L2152 M1: the max guard, Families/Now.lua drop()) A regen pool (100 a second declared, its top rate
            -- 10% over), secret in combat, pinned at 98 - EPS at 4.99 (usable at 90, short of 98). The finisher costs 30 (an
            -- avoid gives back 24) at 5. Held, hi carries the 24 and its regen reaches the max: the top then holds less of
            -- the lift than it took. Landed late (points fallen at 5.15): the truth is at most 98 + 0.16 x 110 - 30 = 85.6,
            -- so taking the whole 24 off the max would put hi under it (at est, 84).
            it(
                "a finisher held while its lifted top reaches the max, then landed late: hi not under the truth",
                function()
                    local ENERGY = 3
                    h.Class.resources.energy =
                        { type = ENERGY, state = { meta = { regen = 100, refundOnAvoid = 0.8 } } }
                    local c, probe, short =
                        h.Class.abilities.spender_c, h.Class.abilities.spender_a, h.Class.abilities.spender_b
                    c.spendType, c.spend = "energy", 30
                    probe.spendType, probe.spend = "energy", 90
                    short.spendType, short.spend = "energy", 98
                    ctl.power[ENERGY], ctl.powerMax[ENERGY] = fake.SECRET, 100
                    beginSpend(3)
                    ctl.usable[fs.SPENDER_A], ctl.usable[fs.SPENDER_B] = { true, false }, { false, true }
                    drainAt(4.99, 3)
                    ctl.usable[fs.SPENDER_A], ctl.usable[fs.SPENDER_B] = nil, nil
                    -- the pin: (L2243) its published top keeps the regen the short answer may lag (top rate 110), at the
                    -- max at most
                    local top = math.min(100, 98 + 110 * (I.GAIN_SHOWS + I.BAND_STAMP))
                    assert.is_true(math.abs(VS.Power(ENERGY, 4.99).hi - top) < 0.02, VS.Power(ENERGY, 4.99).hi)
                    castHeld(3)
                    assert.is_true(VS.Power(ENERGY, 5.12).hi > 99.99) -- the lifted top at the max
                    drainAt(5.15, 0) -- the late fall: landed
                    local p = VS.Power(ENERGY, 5.15)
                    assert.are.equal(0, I.avoidsRun)
                    assert.is_true(
                        p.lo <= 85.6 and p.hi >= 85.6,
                        ("lo %.2f hi %.2f, truth up to 85.6"):format(p.lo, p.hi)
                    )
                end
            )
            -- (ROWS-2, L2158: the restore's band guards, Families/Now.lua drop()) a live 1% band of a pool 1000 wide is 10
            -- points: `band(t, lo)` stamps [lo, lo + 10) at t, `reband(t)` re-asserts the live one at t (Sources/Bands.lua
            -- does every drain, its stamp unchanged while the pool stays inside it), `unband(t)` ends it (lo over hi)
            local function band(t, lo, bt)
                local s = I.res.slotOf[fs.RAGE]
                I.bandT[s], I.bandShows[s] = bt or t, 1 / 6
                I.Sources.Direct(VS.Obs.Band, t, s, lo, lo + 10)
            end
            local function bandDrain(t, points, lo, bt)
                band(t, lo, bt)
                drainAt(t, points)
            end
            -- the gaining finisher (12 against the share's 8) with the band [10, 20) live from 4.8: the landed truth [12, 13)
            -- stays in it (one stamp), the avoided [8, 9) would not. Held, lo leaves out the 4; once our spend's hold-back
            -- (1/6 s) is over the band raises lo back to its low end (10) every drain, unseen by the lift's stamps
            it("a gaining finisher held under a live band, landed late: lo not lifted past the band's floor", function()
                tight(gaining, 3)
                bandDrain(4.8, 3, 10)
                castHeld(3)
                bandDrain(5.1, 3, 10, 4.8)
                assert.are.same({ 12, 8, 12.99 }, rage(5.1)) -- held back: our spend at 5 is under 1/6 s old
                bandDrain(5.2, 3, 10, 4.8)
                assert.are.same({ 12, 10, 12.99 }, rage(5.2)) -- the band's floor
                bandDrain(5.25, 0, 10, 4.8) -- the late fall: landed
                assert.are.equal(0, I.avoidsRun)
                -- the band holds the slot: the lowered 4 is not added on its floor (that reads 12, clamped at est)
                assert.are.same({ 12, 10, 12.99 }, rage(5.25))
            end)
            -- a band that comes inside the hold and ends before the landing: its stamp (bandAt) is a fact under the top
            -- though no band is live at the drop. The pin before the cast put the truth after it in [0, 1); a band
            -- [0, 2) (a 1% band of a 200 pool) at 5.08 cuts the lifted top, then ends (5.1)
            it("a finisher held, a band since that has ended, then landed late: hi not under the truth", function()
                tight(beginSpend, 3)
                castHeld(3)
                local s = I.res.slotOf[fs.RAGE]
                I.bandT[s], I.bandShows[s] = 5.08, 1 / 6
                I.Sources.Direct(VS.Obs.Band, 5.08, s, 0, 2)
                drainAt(5.08, 3)
                local cut = rage(5.08)
                assert.is_true(cut[3] <= 2 and I.res.bandOn[s], ("cut hi %.2f"):format(cut[3]))
                I.Sources.Direct(VS.Obs.Band, 5.1, s, 5, 4) -- no band (low end over the top)
                drainAt(5.1, 3)
                assert.is_false(I.res.bandOn[s])
                drainAt(5.15, 0) -- the late fall: landed
                assert.are.equal(0, I.avoidsRun)
                local p = rage(5.15)
                assert.is_true(p[2] <= 0 and p[3] >= 0.99, ("lo %.2f hi %.2f, truth in [0, 1)"):format(p[2], p[3]))
            end)
            -- (ROWS-2, L2159 part 3: the three spend-fact corners of the stage 26 Fable review N2) current behaviour,
            -- pinned so a change to any of them names its test
            local function castRow(act, cost)
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                if cost then -- a ticketless spend of the slot between the cast and its row (the probe's 11)
                    ctl.now = 5.002
                    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_A)
                end
                ctl.now = 5.004
                ctl.Fire("UNIT_COMBAT", "target", act, "", 0, 1)
                ctl.Tick(5.01)
                VS.Drain(5.02)
            end
            -- N2a: lift() lowers the measured floor (lo0) only, clamped at 0: a ticketless spend between the cast and its
            -- row leaves lo0 1, so lo falls by 1 of the 4 (truth landed [1, 2)). This slot has no modelled floor (over 0):
            -- the review's case, lo0 under y with `over` above 0, does not arise here
            it(
                "corner N2a: a ticketless spend before the row: lift() lowers the measured floor only, at most to 0",
                function()
                    tight(gaining, 3)
                    castRow("DODGE", true)
                    assert.are.same({ 1, 0, 1.99 }, rage(5.02))
                end
            )
            -- N2b: a free gaining finisher with its top at the max: the gain raised lo (gainL 5) but not hi (gainH 0).
            -- Held, y counts the gain: lo 95, wide over the landed 100 and the avoided [95, 100]. Avoided, the undo takes
            -- the gain back from est and lo though hi took none (L2163: it once needed gainH > 0, leaving lo 100 over an
            -- avoided truth that may be 95)
            it(
                "corner N2b: a free gaining finisher with its top at the max: y counts the gain, the undo takes it back",
                function()
                    local c, probe = h.Class.abilities.spender_c, h.Class.abilities.spender_a
                    probe.spendType, probe.spend, c.spend = "rage", 95, 0
                    beginSpend(3, 12)
                    ctl.usable[fs.SPENDER_A] = { true, false } -- usable at 95: rage in [95, 100]
                    drainAt(4.7, 3)
                    ctl.usable[fs.SPENDER_A] = nil
                    assert.are.same({ 95, 95, 100 }, rage(4.7))
                    castRow("DODGE")
                    assert.are.same({ 100, 95, 100 }, rage(5.02))
                    drainAt(5.4, 3)
                    assert.are.equal(1, I.avoidsRun)
                    assert.are.same({ 95, 95, 100 }, rage(5.4))
                end
            )
            -- N2c (L1845): a full resist or immunity (I.UNLANDED) lifts no top (its undo refunds nothing), but its
            -- landing-only gain (12) is no fact while held: lo leaves it out. Unlanded, the undo takes the gain off est
            -- and lo (the unlanded truth [0, 1): the cost paid, no refund, no gain); hi keeps it (the outcome is
            -- unmeasured). Once, lo stayed 12 over that truth.
            it(
                "corner N2c (L1845): a full resist lowers lo by the gain while held, its undo takes the gain back",
                function()
                    tight(gaining, 3)
                    castRow("RESIST")
                    assert.are.same({ 12, 0, 12.99 }, rage(5.02))
                    drainAt(5.4, 3)
                    assert.are.equal(1, I.avoidsRun)
                    assert.is_nil(VS.Aura("target", fs.SPENDER_C, 5.4)) -- the target undo ran
                    assert.are.same({ 0, 0, 12.99 }, rage(5.4))
                end
            )
            local function thousand(gainRage, may)
                beginSpend(3, gainRage, may)
                function h:ForceUpdate() end
                cleu:UnregisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
                local t, k = 50, 0
                local bytes = alloc.bytes(function()
                    t, k = t + 1, k + 1
                    ctl.comboPoints.target = 3
                    ctl.now = t
                    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                    ctl.now = t + 0.004
                    ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                    ctl.Tick(t + 0.01)
                    VS.Drain(t + 0.02)
                    drainAt(t + 0.15, k % 2 == 0 and 0 or 3)
                    drainAt(t + 0.4, k % 2 == 0 and 0 or 3)
                end, 1000)
                assert.are.equal(0, bytes)
                assert.is_true(I.avoidsRun >= 400)
            end
            it("allocates nothing across 1000 held finishers, avoided and landed in turn", function()
                thousand()
            end)
            it(
                "allocates nothing across 1000 held gaining finishers (lo lowered and back), avoided and landed",
                function()
                    thousand(12)
                end
            )
            it("allocates nothing across 1000 held finishers that may gain (MAY-HI), avoided and landed", function()
                thousand(12, true)
            end)
        end)

        -- (L1832, owner 2026-11-25 "guard every refund") No regen measurement while a refund on the slot is unsettled:
        -- an exact flip pin inside a pending point fact, or before the latest refundable cast's avoid row could still
        -- come, measures nothing; a refund booked after a pin since its cast leaves that pin measuring nothing either.
        describe("a refund unsettled on the slot", function()
            local ENERGY, POINTS = 3, 4
            local function bootEnergy(points, cost)
                h.Class.resources.energy = { type = ENERGY, state = { meta = { regen = 10, refundOnAvoid = 0.8 } } }
                local probe, c = h.Class.abilities.spender_a, h.Class.abilities.spender_c
                probe.spendType, probe.spend = "energy", 40 -- the probe: its flips at 40 pin the pool
                c.spendType, c.spend, c.refundOnAvoid = "energy", cost or 30, true
                if points then
                    h.Class.resources.combo_points =
                        { type = POINTS, state = { meta = { onTarget = true, points = true } } }
                    c.funcs.now = function()
                        gain(1, "combo_points") -- luacheck: ignore 113 (the `now` context's verb)
                    end
                    ctl.power[POINTS], ctl.powerMax[POINTS] = 2, 5
                end
                start()
                ctl.Fire("PLAYER_TARGET_CHANGED")
                ctl.Fire("PLAYER_REGEN_DISABLED")
            end
            -- the probe's answer at t (usable or short of its 40), then the drain
            local function answer(t, ok)
                ctl.now = t
                ctl.usable[fs.SPENDER_A] = { ok, not ok }
                ctl.Tick(t)
                VS.Drain(t)
            end
            local function regen(t)
                return VS.Regen(ENERGY, t).est
            end
            -- an exact pin at 40 at 2.1, spender_c (30) at 4.6, a short answer at 4.62 and an exact flip at 4.67 (the
            -- live capture's Hemorrhage: 0.107 s): 30 over 2.57 s measures 11.7 a second unless the guard holds it
            local function pinCastFlip(act)
                answer(2.0, false)
                answer(2.1, true)
                answer(4.5, true)
                ctl.now = 4.6
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                if act then -- a row in the cast's frame
                    ctl.now = 4.604
                    ctl.Fire("UNIT_COMBAT", "target", act, "", 40, 1)
                end
                answer(4.62, false)
                answer(4.67, true)
            end

            it("a flip pin inside a pending point fact does not calibrate", function()
                bootEnergy(true)
                pinCastFlip() -- the points read 2 at 4.62 and 4.67: no rise yet, inside the window
                assert.are.equal(10, regen(4.67))
            end)
            it("a wound row paid to the cast does not end the pending fact: the flip pin does not calibrate", function()
                bootEnergy(true)
                pinCastFlip("WOUND") -- read as its landing by timing; the point that has not come yet still decides
                assert.are.equal(10, regen(4.67))
            end)
            it("a flip pin between a cast and its late avoid row does not calibrate, nor the next window", function()
                bootEnergy(false)
                pinCastFlip()
                assert.are.equal(10, regen(4.67))
                ctl.now = 5.0 -- the cast's DODGE 0.4 s after it (a live row's lag): 24 back after the pin
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                ctl.Tick(5.01)
                VS.Drain(5.02)
                assert.are.equal(1, I.avoidsRun)
                answer(6.9, false)
                answer(7.0, true) -- its window holds the refund the pin at 4.67 already saw: no measurement
                assert.are.equal(10, regen(7.0))
            end)
            -- (review M2) the server refunded at the success, so a pin since the cast already holds the refund the row
            -- books later: the window from that pin would count it twice (a small refund, 4: inside the noise filter)
            it("a refund booked after a pin since its cast invalidates that pin's window", function()
                bootEnergy(false, 5)
                pinCastFlip()
                ctl.now = 5.0 -- the cast's DODGE 0.4 s after it: 4 back, after the pin at 4.67
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                ctl.Tick(5.01)
                VS.Drain(5.02)
                assert.are.equal(1, I.avoidsRun)
                ctl.now = 6.0 -- the probe spends 40: the pool 40 + 13.3 - 40, back at 40 by 8.67
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_A)
                answer(8.6, false)
                answer(8.7, true) -- with the refund counted twice: 36 over 4 s, 9 a second
                assert.are.equal(10, regen(8.7))
            end)
            it("a flip pin past the cast's row window calibrates", function()
                bootEnergy(false)
                answer(2.0, false)
                answer(2.1, true)
                ctl.now = 4.6
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                answer(5.5, false)
                answer(5.6, true)
                assert.is_true(regen(5.6) ~= 10, tostring(regen(5.6)))
            end)
        end)

        it("a parry of a refresh puts the earlier application back, its expiry and stacks", function()
            begin()
            castOutcome(fs.SPENDER_C, 5, "WOUND", 0, 40)
            castOutcome(fs.SPENDER_C, 8, "PARRY")
            local rec, stacks = VS.Aura("target", fs.SPENDER_C, 8.1)
            assert.are.same({ 20, 1 }, { rec.est, stacks })
        end)

        it(
            "unattributed: two casts pending, an outcome past the landing window, a secret action; none changes",
            function()
                begin()
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.now = 5.01
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_B)
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                ctl.Tick(5.02)
                VS.Drain(5.03)
                -- (L1917) both in their own frames: the latest's (spender_b, a target undo of nothing); spender_c's stays
                assert.are.equal(20, VS.Aura("target", fs.SPENDER_C, 5.1).est)
                assert.are.same({ 1, 1 }, { I.Tickets.ties, I.avoidsRun })
                castOutcome(fs.SPENDER_C, 30, "MISS", 0.7) -- past the landing window (0.474 + 3 x 0.06)
                assert.are.equal(45, VS.Aura("target", fs.SPENDER_C, 30.8).est)
                castOutcome(fs.SPENDER_C, 50, fake.SECRET)
                assert.are.equal(65, VS.Aura("target", fs.SPENDER_C, 50.1).est)
                assert.are.equal(1, I.avoidsRun) -- the tie's only
            end
        )

        it("unattributed: a white swing of ours due to land then could own the avoid as well", function()
            begin()
            ctl.now = 4.526
            ctl.Fire("PLAYER_SWING", 3.6, 0) -- the main hand's landing lag is about 0.474 s
            castOutcome(fs.SPENDER_C, 5, "DODGE")
            assert.are.equal(20, VS.Aura("target", fs.SPENDER_C, 5.1).est)
            assert.are.equal(0, I.avoidsRun)
        end)

        it("a white swing's miss due 0.3 s after the cast is the swing's: the debuff stays, no SPELL_MISSED", function()
            begin()
            ctl.now = 4.83
            ctl.Fire("PLAYER_SWING", 3.6, 0) -- its outcome due about 5.30 (the main hand's 0.474 s)
            castOutcome(fs.SPENDER_C, 5, "MISS", 0.3)
            ctl.Tick(7.5) -- past every window
            assert.are.equal(20, VS.Aura("target", fs.SPENDER_C, 7.5).est)
            for _, r in ipairs(rows) do
                assert.is_false(r[1] == "SPELL_MISSED" and r[3] == fs.SPENDER_C, "the cast's miss row")
            end
            assert.are.equal(0, I.avoidsRun)
        end)

        -- gap AS (Fury L30 live loop, Sunder 60.40): the swing's own row late (lag 0.731), 80 ms past the cast's frame
        it("a miss past the cast's frame while a swing from before it owes its row: the debuff stays", function()
            h.Class.abilities.spender_c.expects = "debuff" -- no damage: avoids only (Sunder Armor's declaration)
            begin()
            ctl.now = 4.349
            ctl.Fire("PLAYER_SWING", 3.6, 0)
            castOutcome(fs.SPENDER_C, 5, "MISS", 0.08)
            ctl.Tick(7.5) -- past every window
            VS.Drain(7.5)
            local rec = VS.Aura("target", fs.SPENDER_C, 7.5)
            assert.are.equal(20, rec and rec.est) -- nil: undone
            assert.are.same({ 0, 0 }, { VS.Power(fs.RAGE, 7.5).est, I.avoidsRun }) -- nothing refunded
        end)

        it("a white avoid in our swing's own frame 0.25 s after the cast is not the cast's (P log 2's)", function()
            begin()
            castOutcome(fs.SPENDER_C, 5) -- no outcome of its own yet
            ctl.now = 5.25
            ctl.Fire("PLAYER_SWING", 3.6, 0)
            ctl.Fire("UNIT_COMBAT", "target", "PARRY", "", 0, 1) -- in the swing's ms: the unexplained avoid
            ctl.Tick(5.3)
            VS.Drain(5.3)
            assert.are.equal(20, VS.Aura("target", fs.SPENDER_C, 5.3).est)
            assert.are.equal(0, I.avoidsRun)
        end)

        it("a dodge in the cast's own frame 20 ms after our swing: the swing refuses it, the cast refunds", function()
            begin()
            ctl.now = 4.98
            ctl.Fire("PLAYER_SWING", 3.6, 0) -- the tie's SAME_FRAME (0.05 s) holds the row; the swing's LR refuses it
            castOutcome(fs.SPENDER_C, 5, "DODGE", 0) -- the instant special's own avoid, in its frame
            ctl.Tick(5.4)
            VS.Drain(5.4)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 5.4))
            assert.are.equal(8, VS.Power(fs.RAGE, 5.4).est) -- 10 paid, 8 back (the 0.8 share)
            assert.are.equal(1, I.avoidsRun)
        end)

        -- Fix A (L1763): live, 28 of 287 cat instants logged their target row 1-20 ms before their success, while the
        -- ticket was still COMMITTED (opened at SENT): the row is held on that ticket and paid when the success arms it.
        local function sentEarly(t, act, lead) -- the row first: at lead 0 it still comes before the success
            sc()
                :row(t - lead, act)
                :cast(t, fs.SPENDER_C, { sent = 0.1, guid = "Cast-1" })
                :tick(t + 0.01)
                :drain(t + 0.02)
                :tick(t + 0.03)
                :run()
        end

        it("fix A: a dodge logged 15 ms before its success, the cast committed: no debuff, 80% back", function()
            begin()
            sentEarly(5, "DODGE", 0.015)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 5.1))
            assert.are.equal(8, VS.Power(fs.RAGE, 5.1).est)
            assert.are.equal(1, I.avoidsRun)
            assert.are.same({ "SPELL_AURA_REMOVED", fs.SPENDER_C }, { rows[#rows][1], rows[#rows][3] })
        end)

        it("fix A: the row logged first in its success's own ms is the cast's", function()
            begin()
            sentEarly(5, "MISS", 0)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 5.1))
            assert.are.equal(8, VS.Power(fs.RAGE, 5.1).est)
            assert.are.equal(1, I.avoidsRun)
        end)

        it(
            "fix A: a dodge 15 ms early, 20 ms after our swing: the swing refuses it at the arm, the cast refunds",
            function()
                begin()
                ctl.now = 4.965
                ctl.Fire("PLAYER_SWING", 3.6, 0)
                sentEarly(5, "DODGE", 0.015)
                ctl.Tick(5.4)
                VS.Drain(5.4)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 5.4))
                assert.are.equal(8, VS.Power(fs.RAGE, 5.4).est)
                assert.are.equal(1, I.avoidsRun)
            end
        )

        it("fix A: a row more than a frame before the success is not held for it (a long commit's swing)", function()
            begin()
            ctl.now = 4.5
            ctl.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", "Cast-1", fs.SPENDER_C)
            ctl.now = 4.6
            ctl.Fire("PLAYER_SWING", 3.6, 0)
            ctl.Fire("UNIT_COMBAT", "target", "PARRY", "", 0, 1) -- the swing's own frame
            ctl.Tick(4.7)
            ctl.now = 5
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
            ctl.Tick(5.01)
            VS.Drain(5.02)
            assert.are.equal(20, VS.Aura("target", fs.SPENDER_C, 5.1).est)
            assert.are.equal(0, I.avoidsRun)
        end)

        -- fix round 1 M1: the early limit is the measured lead (1-22 ms), not the 50 ms frame
        it("fix A: a dodge logged 22 ms before its success is the cast's", function()
            begin()
            sentEarly(5, "DODGE", 0.022)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 5.1))
            assert.are.equal(1, I.avoidsRun)
        end)

        it("fix A: a dodge logged 40 ms before its success is not the cast's", function()
            begin()
            sentEarly(5, "DODGE", 0.04)
            assert.are.equal(20, VS.Aura("target", fs.SPENDER_C, 5.1).est)
            assert.are.equal(0, I.avoidsRun)
        end)

        -- fix round 1 I1: a held row is scored against our swings at its own time; only the cast's own-frame band
        -- reads the success's. A white avoid inside the swing's core band (main 0.474 +/- 0.12 s, off 0.703 +/- 0.04 s)
        -- at its own time is the swing's, whatever instant succeeds just after it.
        local function swingThenEarly(hand, swingT, act, rowT, lead) -- SENT at 4.9, the success `lead` after the row
            local swing = { speed = 3.6, hand = hand, act = false }
            sc()
                :swing(1.0, swing)
                :tick(2.0)
                :swing(swingT, swing)
                :row(rowT, act)
                :cast(rowT + lead, fs.SPENDER_C, { sent = rowT + lead - 4.9, guid = "Cast-1" })
                :tick(rowT + 0.1)
                :drain(rowT + 0.1)
                :tick(7.5)
                :drain(7.5)
                :run()
        end
        for _, c in ipairs({
            { "main-hand DODGE at lag 0.59, 15 ms before the success", 0, 4.41, "DODGE", 0.015 },
            { "main-hand DODGE at lag 0.574, 40 ms before the success", 0, 4.426, "DODGE", 0.04 },
            { "main-hand PARRY at lag 0.59, 15 ms before the success", 0, 4.41, "PARRY", 0.015 },
            { "off-hand DODGE at lag 0.73, 15 ms before the success", 1, 4.27, "DODGE", 0.015 },
        }) do
            it("fix A: a swing's " .. c[1] .. " stays the swing's: the debuff stays, nothing back", function()
                begin()
                swingThenEarly(c[2], c[3], c[4], 5.0, c[5])
                assert.are.equal(0, I.avoidsRun)
                assert.is_not_nil(VS.Aura("target", fs.SPENDER_C, 7.5))
            end)
        end

        it("an avoid 0.3 s after the cast is still the cast's: the hit and the refund come at the cast", function()
            begin()
            castOutcome(fs.SPENDER_C, 5, "DODGE", 0.3)
            ctl.Tick(5.4)
            VS.Drain(5.4)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 5.4))
            assert.are.equal(8, VS.Power(fs.RAGE, 5.4).est)
            assert.are.equal(1, I.avoidsRun)
        end)

        it("GAP AX: past the cast's 0.2 s, once others avoid on the target, a late dodge is not ours", function()
            begin() -- pinned at 10
            ctl.Fire("PLAYER_REGEN_DISABLED")
            ctl.now = 4.5
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- nothing of ours pending: a group member's
            ctl.Tick(4.51)
            assert.is_true(I.Log.bg[7] > 0, "the background avoid rate")
            ctl.now = 5
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C) -- 10 paid: the truth 0
            ctl.Tick(5.01)
            VS.Drain(5.01)
            ctl.now = 5.4 -- no swing of ours pending, no usable answer between
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            ctl.Tick(5.41)
            VS.Drain(5.42)
            assert.are.equal(0, I.avoidsRun)
            assert.are.equal(20, VS.Aura("target", fs.SPENDER_C, 5.5).est) -- the cast keeps its debuff
            for _, t in ipairs({ 5.42, 5.5, 6, 7 }) do
                local lo = VS.Power(fs.RAGE, t).lo
                assert.is_true(lo <= 1e-9, ("lo %.2f at %.2f, truth 0"):format(lo, t))
            end
        end)

        it("dates the refund at the cast: a usable answer between the cast and the avoid already held it", function()
            begin() -- pinned at 10; the truth is 20 here (spender_b usable)
            ctl.usable[fs.SPENDER_B] = { true, false }
            ctl.now = 4.5
            ctl.Fire("SPELL_UPDATE_USABLE")
            VS.Drain(4.5) -- at least 15
            ctl.now = 5
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C) -- 10 paid, 8 back at once: truth 18
            ctl.Tick(5.01)
            VS.Drain(5.01)
            ctl.now = 5.1 -- the client already shows 18: spender_b usable (at least 15)
            ctl.Fire("SPELL_UPDATE_USABLE")
            VS.Drain(5.1)
            ctl.usable[fs.SPENDER_B] = nil
            ctl.now = 5.3
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            ctl.Tick(5.31)
            VS.Drain(5.32)
            local rage = VS.Power(fs.RAGE, 5.4)
            assert.are.equal(1, I.avoidsRun)
            assert.is_true(rage.lo <= 18 and rage.lo >= 15, ("lo %.2f, truth 18"):format(rage.lo)) -- not 15 + 8
        end)

        it("an ability's own share overrides the class's; an ability without one refunds nothing", function()
            begin()
            h.Class.abilities.spender_c.refundOnAvoid = 0.5
            ns.BuildTracked()
            ctl.usable[fs.SPENDER_C] = { true, false }
            ctl.now = 4
            VS.Drain(4)
            ctl.usable[fs.SPENDER_C] = nil
            castOutcome(fs.SPENDER_C, 5, "DODGE")
            assert.are.equal(5, VS.Power(fs.RAGE, 5.1).est)
            h.Class.abilities.spender_c.refundOnAvoid = nil
            ns.BuildTracked()
            ctl.usable[fs.SPENDER_C] = { true, false }
            ctl.now = 9
            VS.Drain(9)
            ctl.usable[fs.SPENDER_C] = nil
            castOutcome(fs.SPENDER_C, 10, "DODGE")
            assert.are.equal(0, VS.Power(fs.RAGE, 10.1).est)
        end)

        it(
            "a target swap between the cast and its avoid: the new target's auras stay, the refund still comes",
            function()
                begin()
                ctl.now = 5
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.Tick(5.01)
                VS.Drain(5.01)
                I.curSwapN = I.curSwapN + 1 -- as a swap's TargetSwap fold moves it (Families/Auras.lua; lane A)
                ctl.now = 5.02
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                ctl.Tick(5.03)
                VS.Drain(5.04)
                assert.are.equal(20, VS.Aura("target", fs.SPENDER_C, 5.1).est)
                assert.are.equal(8, VS.Power(fs.RAGE, 5.1).est)
            end
        )

        -- (L1868, L1093/L1096 m6) a target change in the same drain as the cast's success, after it: the cast was on the
        -- old target (its SENT's pin, L1734), so its `now` debuff is not the new target's
        it("a target change after the cast in the same drain: the new target carries no debuff of the cast", function()
            begin()
            ctl.now = 4.99
            ctl.Fire("UNIT_SPELLCAST_SENT", "player", "", "Cast-1", fs.SPENDER_C)
            ctl.now = 5
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C) -- on Creature-1
            ctl.now = 5.005
            ctl.guid.target = "Creature-2"
            ctl.Fire("PLAYER_TARGET_CHANGED")
            ctl.Tick(5.01)
            VS.Drain(5.02)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 5.1))
        end)

        it("in the cast's frame the cast wins over a pending swing not due then", function()
            begin()
            ctl.now = 4.8
            ctl.Fire("PLAYER_SWING", 3.6, 0) -- due at about 5.27
            castOutcome(fs.SPENDER_C, 5, "DODGE")
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 5.1))
            assert.are.equal(1, I.avoidsRun)
        end)

        it("two casts pending: an avoid is attributed to neither", function()
            begin()
            castOutcome(fs.SPENDER_C, 4.9) -- no outcome of its own yet (a DoT's)
            castOutcome(fs.SPENDER_C, 5, "DODGE", 0.1)
            ctl.Tick(5.2)
            VS.Drain(5.2)
            assert.is_true(math.abs(VS.Aura("target", fs.SPENDER_C, 5.2).est - 20) < 1e-9) -- the 5 application
            assert.are.equal(0, I.avoidsRun)
            for _, r in ipairs(rows) do -- nor a row: `missable` would drop the older cast's debuff on it
                assert.is_false(r[1] == "SPELL_MISSED", "a miss row for one of two pending casts")
            end
        end)

        -- Fix 31 G4: an outcome names no source, so a cast of ours the kit does not map (a thrown item, its outcome a
        -- travel later) leaves an avoid in its window, past our cast's own frame, nobody's, as a second pending cast
        -- does; past the window, or in our cast's frame, ours.
        it("an unmapped cast of ours in its window: an avoid past our cast's frame is attributed to neither", function()
            begin()
            ctl.now = 4
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-9", 999999) -- no ability's: an item's use
            ctl.now = 5
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
            ctl.now = 5.4 -- 1.4 s after the item's success, in our cast's landing window
            ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
            ctl.Tick(5.41)
            VS.Drain(5.42)
            ctl.Tick(5.43)
            assert.is_not_nil(VS.Aura("target", fs.SPENDER_C, 5.5))
            assert.are.equal(0, I.avoidsRun)
            for _, r in ipairs(rows) do
                assert.is_false(r[1] == "SPELL_MISSED", "a miss row for our cast")
            end
            castOutcome(fs.SPENDER_C, 9, "DODGE") -- the item's window over: the cast's own
            assert.are.equal(1, I.avoidsRun)
            ctl.now = 20
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-10", 999999)
            castOutcome(fs.SPENDER_C, 20, "MISS") -- in our cast's own frame (an opener's item use): the cast's
            assert.are.equal(2, I.avoidsRun)
        end)

        it("no `refundOnAvoid`: the debuff is undone, the cost stays spent", function()
            start()
            ctl.usable[fs.SPENDER_C] = { true, false }
            ctl.now = 4
            VS.Drain(4)
            ctl.usable[fs.SPENDER_C] = nil
            castOutcome(fs.SPENDER_C, 5, "MISS")
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 5.1))
            assert.are.equal(0, VS.Power(fs.RAGE, 5.1).est)
        end)

        it("allocates nothing across 1000 avoided casts", function()
            begin()
            function h:ForceUpdate() end
            cleu:UnregisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
            local t = 50
            local bytes = alloc.bytes(function()
                t = t + 1
                castOutcome(fs.SPENDER_C, t, "DODGE")
            end, 1000)
            assert.are.equal(0, bytes)
            assert.is_true(I.avoidsRun >= 1000)
        end)
    end)

    -- (L1832, cp-fact-4) A gain the cast may give (a proc chance below 100%): `mayGain` books none of it, and a pin
    -- window that holds its stamp (a pin at the stamp included) measures no regen; a booked `gain` still measures.
    describe("a gain the cast may give (mayGain)", function()
        local ENERGY = 3
        -- energy (regen 10), the probe spender_a at 40 (its flips pin the pool), spender_c at `cost` whose `now` runs
        -- `now`; nothing refunds on an avoid
        local function boot(cost, now)
            h.Class.resources.energy = { type = ENERGY, state = { meta = { regen = 10 } } }
            local probe, c = h.Class.abilities.spender_a, h.Class.abilities.spender_c
            probe.spendType, probe.spend = "energy", 40
            c.spendType, c.spend, c.funcs.now = "energy", cost, now
            start()
            ctl.Fire("PLAYER_TARGET_CHANGED")
            ctl.Fire("PLAYER_REGEN_DISABLED")
        end
        local function answer(t, ok)
            ctl.now = t
            ctl.usable[fs.SPENDER_A] = { ok, not ok }
            ctl.Tick(t)
            VS.Drain(t)
        end
        local function castAt(id, t)
            ctl.now = t
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", id)
        end
        local function regen(t)
            return VS.Regen(ENERGY, t).est
        end
        local function maybe25()
            mayGain(25, "energy") -- luacheck: ignore 113 (the `now` context's verb)
        end

        -- true regen 12: pinned at 40 at 1.5; at 5.0 (pool 82) spender_c spends 70 and the proc gives 25 (37), back
        -- at 40 by 5.25; the window 1.5 -> 5.3 measures (40 + 70) / 3.8 = 18.4 a second unless the stamp holds it;
        -- then the probe spends 40 at 5.5 (pool 43 -> 3), back at 40 by 8.6: that window measures
        it("a window holding the possible gain's stamp measures nothing; the next window measures", function()
            boot(70, maybe25)
            answer(1.4, false)
            answer(1.5, true)
            castAt(fs.SPENDER_C, 5.0)
            answer(5.05, false)
            assert.is_true(math.abs(VS.Power(ENERGY, 5.05).est - 5.5) < 1e-6) -- 40 + 35.5 (regen 10) - 70: no 25 booked
            answer(5.2, false)
            answer(5.3, true)
            assert.are.equal(10, regen(5.3))
            castAt(fs.SPENDER_A, 5.5)
            answer(5.55, false)
            answer(8.5, false)
            answer(8.6, true)
            assert.is_true(regen(8.6) > 10, tostring(regen(8.6)))
        end)
        -- (integ5 tracer A, seed 2) true regen 10: pinned at 40 at 2.1; the probe spends 40 at 2.5 (44 -> 4); at 3.0
        -- spender_c (free) procs 35 (44) and the probe flips usable in the cast's frame: a pin at the stamp (40, the
        -- pool 44); the probe spends 40 at 3.5 (49 -> 9), back at 40 by 6.6: the window from the stamp's pin measures
        -- 40 / 3.6 = 11.1 a second unless the stamp holds it
        it("a pin at the possible gain's own stamp starts no measuring window", function()
            boot(0, function()
                mayGain(35, "energy") -- luacheck: ignore 113 (the `now` context's verb)
            end)
            answer(2.0, false)
            answer(2.1, true)
            castAt(fs.SPENDER_A, 2.5)
            answer(2.55, false)
            answer(2.95, false)
            castAt(fs.SPENDER_C, 3.0)
            answer(3.0, true)
            castAt(fs.SPENDER_A, 3.5)
            answer(3.55, false)
            answer(6.5, false)
            answer(6.6, true)
            assert.are.equal(10, regen(6.6))
        end)
        -- the same as the first, the gain at 100% (`gain`): booked, and its window measures 12
        it("a certain gain is booked and its window still measures", function()
            boot(70, function()
                gain(25, "energy") -- luacheck: ignore 113 (the `now` context's verb)
            end)
            answer(1.4, false)
            answer(1.5, true)
            castAt(fs.SPENDER_C, 5.0)
            answer(5.05, false)
            assert.is_true(math.abs(VS.Power(ENERGY, 5.05).est - 30.5) < 1e-6) -- 40 + 35.5 (regen 10) - 70 + 25
            answer(5.2, false)
            answer(5.3, true)
            assert.is_true(regen(5.3) > 10, tostring(regen(5.3)))
        end)
        -- (MAY-HI, L1852 (a), owner 2026-11-28: "lift hi by a chance gain's amount, top only, floor never; same rule
        -- as critMay") the cast's possible gain is in the top alone, capped at the max; est and lo book none (L1397)
        local function power(t)
            local p = VS.Power(ENERGY, t)
            return { est = p.est, lo = p.lo, hi = p.hi }
        end
        local function castFree(now)
            boot(0, now)
            answer(1.4, false)
            answer(1.5, true) -- pinned at 40
            castAt(fs.SPENDER_C, 2.0)
            ctl.now = 2.05
            ctl.usable[fs.SPENDER_A] = nil -- no answer: the drain alone
            ctl.Tick(2.05)
            VS.Drain(2.05)
            return power(2.05)
        end
        it("lifts the top by the amount, never the floor or the estimate", function()
            local base = castFree(function() end)
            local p = castFree(maybe25)
            assert.is_true(math.abs(p.est - base.est) < 1e-9, ("est %.3f base %.3f"):format(p.est, base.est))
            assert.is_true(math.abs(p.lo - base.lo) < 1e-9, ("lo %.3f base %.3f"):format(p.lo, base.lo))
            assert.is_true(math.abs(p.hi - (base.hi + 25)) < 1e-9, ("hi %.3f base %.3f"):format(p.hi, base.hi))
        end)
        it("caps the lifted top at the max", function()
            local p = castFree(function()
                mayGain(200, "energy") -- luacheck: ignore 113 (the `now` context's verb)
            end)
            assert.are.equal(I.res.max[I.res.slotOf[ENERGY]], p.hi)
        end)
        it("lifts nothing for a gain of 0 or a non-number", function()
            local base = castFree(function() end)
            local p = castFree(function()
                mayGain(0, "energy") -- luacheck: ignore 113 (the `now` context's verb)
                mayGain("x", "energy") -- luacheck: ignore 113 (the `now` context's verb)
            end)
            assert.are.same(base, p)
        end)
        -- the lift is the top's, like a crit's possible proc (critMay): a fact since (here a short answer at the probe's
        -- 40) sets the top again
        it("a short answer after the cast sets the top again", function()
            local p = castFree(function()
                mayGain(50, "energy") -- luacheck: ignore 113 (the `now` context's verb)
            end)
            assert.is_true(p.hi > 90, ("hi %.3f"):format(p.hi)) -- the base top 47.15, lifted 50
            answer(2.15, false) -- past I.GAIN_SHOWS (0.1 s): the gain would show by now
            -- (L2243) the published top keeps the regen the answer may lag (top rate 11)
            local top = 40 + 11 * (I.GAIN_SHOWS + I.BAND_STAMP) + 1e-6
            assert.is_true(VS.Power(ENERGY, 2.15).hi < top, ("hi %.3f"):format(VS.Power(ENERGY, 2.15).hi))
        end)
        -- the lifted top no longer shows a proc that came as a jump over it, so a yes since a short answer with a chance
        -- gain between them is a rung (at least the cost), never a crossing pin at it: true regen 10, pinned at 40 at
        -- 1.5; the probe spends 40 at 2.0 (45 -> 5), short at 2.05; spender_c (free) procs 50 at 2.5 (60); usable at
        -- 2.6 (61): a pin at 40 (its top 40 + the regen since the short answer) would put the top under the truth
        it("a yes after a short answer and a possible gain is a rung, not a pin at the cost", function()
            boot(0, function()
                mayGain(50, "energy") -- luacheck: ignore 113 (the `now` context's verb)
            end)
            answer(1.4, false)
            answer(1.5, true)
            castAt(fs.SPENDER_A, 2.0)
            answer(2.05, false)
            castAt(fs.SPENDER_C, 2.5)
            answer(2.6, true)
            local p = VS.Power(ENERGY, 2.6)
            assert.is_true(p.hi >= 61 and p.lo <= 61, ("lo %.2f est %.2f hi %.2f, truth 61"):format(p.lo, p.est, p.hi))
        end)
        -- (MAY-HI review, Important 1) the same, but a short answer after the cast and before its proc shows (inside
        -- I.GAIN_SHOWS) cuts the lifted top under the cost; the yes after it must still hold the proc
        it(
            "a short answer after the chance-gain cast but before its proc shows, then a yes: hi holds the proc",
            function()
                boot(0, function()
                    mayGain(50, "energy") -- luacheck: ignore 113 (the `now` context's verb)
                end)
                answer(1.4, false)
                answer(1.5, true) -- pinned at 40
                castAt(fs.SPENDER_A, 2.0) -- 45 -> 5
                answer(2.05, false)
                castAt(fs.SPENDER_C, 2.5) -- 10, may gain 50
                answer(2.55, false) -- truth 10.5: the proc not shown yet (inside I.GAIN_SHOWS)
                answer(2.65, true) -- the proc shown: truth 61.5
                local p = VS.Power(ENERGY, 2.65)
                assert.is_true(p.hi >= 61.5 and p.lo <= 61.5, ("lo %.2f hi %.2f, truth 61.5"):format(p.lo, p.hi))
            end
        )
        -- the cast's own frame: the short answer read after the lift (the proc not shown yet), the yes in the next poll
        it("a short answer in the chance-gain cast's own frame, then a yes: hi holds the proc", function()
            boot(0, function()
                mayGain(50, "energy") -- luacheck: ignore 113 (the `now` context's verb)
            end)
            answer(1.4, false)
            answer(1.5, true)
            castAt(fs.SPENDER_A, 2.0)
            answer(2.05, false)
            castAt(fs.SPENDER_C, 2.5)
            answer(2.5, false) -- truth 10
            answer(2.6, true) -- truth 61
            local p = VS.Power(ENERGY, 2.6)
            assert.is_true(p.hi >= 61 and p.lo <= 61, ("lo %.2f hi %.2f, truth 61"):format(p.lo, p.hi))
        end)
        -- the estimate at the cost (spender_b's rolled gain at 2.2, 30 +/- 30, rolled 0; its top under the short
        -- answer's cap: est 40, lo 9, truth 10) when the short answer comes: the floor, not the estimate, says whether it may predate the proc
        it(
            "a short answer with the estimate over the cost but the floor under it, then a yes: hi holds the proc",
            function()
                local b = h.Class.abilities.spender_b
                b.spendType, b.spend, b.onNextSwing, b.gcd = "energy", 0, nil, nil -- an instant cast here
                b.funcs.now = function()
                    gain(30, "energy", 30) -- luacheck: ignore 113 (the `now` context's verb)
                end
                boot(0, function()
                    mayGain(50, "energy") -- luacheck: ignore 113 (the `now` context's verb)
                end)
                answer(1.4, false)
                answer(1.5, true)
                castAt(fs.SPENDER_A, 2.0)
                answer(2.05, false)
                castAt(fs.SPENDER_B, 2.2)
                castAt(fs.SPENDER_C, 2.5)
                ctl.usable[fs.SPENDER_A] = nil -- no answer: the drain alone
                VS.Drain(2.5)
                local q = VS.Power(ENERGY, 2.5)
                assert.is_true(q.est >= 40 and q.lo < 40, ("lo %.2f est %.2f"):format(q.lo, q.est))
                answer(2.55, false) -- truth 10.5: the proc not shown yet
                answer(2.65, true) -- truth 61.5
                local p = VS.Power(ENERGY, 2.65)
                assert.is_true(p.hi >= 61.5 and p.lo <= 61.5, ("lo %.2f hi %.2f, truth 61.5"):format(p.lo, p.hi))
            end
        )
        -- the same with no proc: the short answer inside I.GAIN_SHOWS keeps the lifted top, the next one past it cuts the
        -- top again, and the regen's crossing at 5.5 (truth 40) is a pin, its top no longer lifted
        it("with no proc, a short answer past I.GAIN_SHOWS cuts the top and the regen yes pins", function()
            boot(0, function()
                mayGain(50, "energy") -- luacheck: ignore 113 (the `now` context's verb)
            end)
            answer(1.4, false)
            answer(1.5, true)
            castAt(fs.SPENDER_A, 2.0)
            answer(2.05, false)
            castAt(fs.SPENDER_C, 2.5)
            answer(2.55, false)
            assert.is_true(VS.Power(ENERGY, 2.55).hi >= 60, ("hi %.2f"):format(VS.Power(ENERGY, 2.55).hi))
            answer(2.7, false) -- truth 12
            -- (L2243) the published top keeps the regen the answer may lag (top rate 11)
            local top = 40 + 11 * (I.GAIN_SHOWS + I.BAND_STAMP) + 1e-6
            assert.is_true(VS.Power(ENERGY, 2.7).hi < top, ("hi %.2f"):format(VS.Power(ENERGY, 2.7).hi))
            answer(5.4, false)
            answer(5.5, true) -- truth 40
            local p = VS.Power(ENERGY, 5.5)
            assert.is_true(p.lo <= 40 and p.hi >= 40 and p.hi < 45, ("lo %.2f hi %.2f, truth 40"):format(p.lo, p.hi))
        end)
        it("raises on an untracked resource, as the other verbs", function()
            boot(0, function()
                mayGain(25, "no_such_resource") -- luacheck: ignore 113 (the `now` context's verb)
            end)
            castAt(fs.SPENDER_C, 3.0)
            answer(3.0, false)
            assert.are.equal(1, I.nowErrors)
            assert.is_truthy(tostring(I.nowError):find("no_such_resource", 1, true))
        end)
    end)

    -- L1029 (owner, reverses L318(3)): the CDM verdict's close of our missed cast's target aura refunds the cast's
    -- `refundOnAvoid` share once, through the avoid's own refund (I.Refund); an avoid or a hand-back of the same cast
    -- refunds it at most once with the verdict, whichever comes first.
    describe("the CDM verdict's refund (L1029)", function()
        local ti, k
        local function drain(t)
            ctl.now = t
            ctl.Tick(t)
            VS.Drain(t)
        end
        local function rage(t)
            return VS.Power(fs.RAGE, t)
        end
        -- the target item (cooldownID 502) for spender_c's debuff, rage plain at `pool` out of combat, then secret in
        -- combat, the target walk secret; the item proven by a light the dark then closes (mob A, 4 - 4.5)
        local function begin(pool, off, extra, share)
            h.Class.resources.rage.state.meta = { refundOnAvoid = 0.8 }
            h.Class.abilities.spender_c.refundOnAvoid = share ~= false or nil -- false: no share of the cost
            h.cdmOff = off
            table.insert(ctl.viewer.sets[2], 502)
            ctl.viewer.infos[502] = { spellID = fs.SPENDER_C }
            ti = ctl.ViewerItem("BuffIconCooldownViewer", 1, 502)
            start()
            k = I.AURA_UNIT + I.auras.bySpell[fs.SPENDER_C]
            ctl.power[fs.RAGE] = pool
            ctl.now = 2
            ctl.Fire("PLAYER_TARGET_CHANGED")
            ctl.Fire("UNIT_POWER_FREQUENT", "player", "RAGE")
            drain(2)
            ctl.power[fs.RAGE] = nil -- secret from here
            ctl.Fire("PLAYER_REGEN_DISABLED")
            ctl.auras.target.HARMFUL[1] = fake.SECRET
            ctl.Fire("UNIT_AURA", "target")
            drain(3)
            ctl.ViewerAura(ti, "target")
            if extra then -- a second target item, proven with the first
                ctl.ViewerAura(extra, "target")
            end
            drain(4)
            ctl.ViewerClear(ti)
            if extra then
                ctl.ViewerClear(extra)
            end
            drain(4.5)
            assert.are.equal(pool, rage(4.5).est)
        end
        -- spender_c's cast writes two target debuffs (a stun and a bleed): spender_c's own (item 502) and spender_a's
        -- record on the target (item 503). Returns the second item and its key.
        local function two()
            h.Class.abilities.spender_c.funcs.now = function()
                applyDebuff("target", "spender_c", 15) -- luacheck: ignore 113 (the `now` context's verb)
                applyDebuff("target", "spender_a", 15) -- luacheck: ignore 113
            end
            table.insert(ctl.viewer.sets[2], 503)
            ctl.viewer.infos[503] = { spellID = fs.SPENDER_A }
            return ctl.ViewerItem("BuffIconCooldownViewer", 2, 503)
        end
        local function key2()
            return I.AURA_UNIT + I.auras.bySpell[fs.SPENDER_A]
        end

        it("a missed cast the verdict closes: 80% of its cost back, once", function()
            begin(40)
            assert.is_true(I.PRESENCE.viewer.proven[502])
            cast(fs.SPENDER_C, 5) -- no row, the item stays dark
            assert.are.equal(30, rage(5.1).est)
            for t = 5.3, 6.9, 0.2 do
                drain(t)
            end
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 7))
            assert.are.equal(1, I.auraVerdict.n[k])
            assert.are.equal(38, rage(7).est)
            for t = 7.2, 9, 0.2 do
                drain(t)
            end
            assert.are.equal(38, rage(9).est)
            assert.are.equal(1, I.auraVerdict.refunds[k])
        end)

        -- (L2309 VERDICT-REFUND-BAND) a live band stamped at the missed cast (re-asserted every drain, as
        -- Sources/Bands.lua does) already holds the server's refund, as the avoid undo's guard says: the verdict's
        -- refund lifts neither lo nor est over it at any poll (Guardian shipped seed 9: lo 25 vs the truth 13.25)
        it("a band since the missed cast holds its refund: the verdict lifts no poll over it", function()
            begin(40)
            cast(fs.SPENDER_C, 5) -- 40 - 10 = 30; missed, no row: the game refunds 8 at the cast, 38
            local s = I.res.slotOf[fs.RAGE]
            I.bandT[s], I.bandShows[s] = 5, 1 / 6
            for t = 5.1, 6.9, 0.2 do
                I.Sources.Direct(VS.Obs.Band, t, s, 38, 39) -- the 1% band [38, 39), stamped at the cast
                drain(t)
                local r = rage(t)
                assert.is_true(r.lo <= 38 + 1e-9, ("t %.1f lo %s over the truth 38"):format(t, r.lo))
                assert.is_true(r.est < 39, ("t %.1f est %s past the band"):format(t, r.est))
            end
            assert.are.equal(1, I.auraVerdict.n[k])
            local r = rage(7)
            assert.are.equal(38, r.lo)
            assert.is_true(r.hi >= 38, "hi " .. r.hi .. " under the truth 38")
        end)

        -- (L2309, ARMS-111 review M1) the verdict takes a missed cast's `now` gain back as a gain (I.Unrefund's
        -- `gain`): the net since a swing before it never counted that gain, so a capping swing's confirmation after
        -- the verdict reaches 95 -> 100 (capped) - 10 + 8 = 98, not 5 under it
        it("a swing that capped the pool before a gaining cast, its verdict, the swing confirmed after: 98", function()
            h.Class.abilities.spender_c.funcs.now = function()
                applyDebuff("target", "spender_c", 15) -- luacheck: ignore 113 (the `now` context's verb)
                gain(5, "rage") -- luacheck: ignore 113 (the `now` context's verb)
            end
            begin(95)
            ctl.now = 4.9
            ctl.Fire("PLAYER_SWING", 3.6, 0) -- its 9 rage: 95 -> 100 in the game
            I.Sources.Stage(VS.Obs.Swing, 4.9, 1, 6, 5) -- a provider's HIT: record 6, assumed
            drain(4.95)
            cast(fs.SPENDER_C, 5) -- 100 - 10 = 90; missed: no gain, 8 back, 98
            for t = 5.3, 6.9, 0.2 do
                drain(t)
            end
            assert.are.equal(1, I.auraVerdict.refunds[k])
            I.Sources.Stage(VS.Obs.Swing, 4.9, 1, 6, 7) -- its row confirms it after the verdict
            drain(7)
            local r = rage(7.1)
            assert.is_true(r.lo <= 98 + 1e-9, "lo " .. r.lo .. " over the truth 98")
            assert.is_true(r.lo >= 98 - 1e-9, "lo " .. r.lo .. " short of 98")
            assert.is_true(r.hi >= 98 - 1e-9, "hi " .. r.hi .. " under the truth 98")
        end)

        it("another cast of ours between the miss and the verdict: the miss is still refunded, once", function()
            begin(40)
            cast(fs.SPENDER_C, 5)
            cast(fs.SPENDER_A, 5.2) -- a press before the verdict (cast + 0.5 s): the latest cast is no longer the miss
            assert.are.equal(20, rage(5.25).est)
            for t = 6.1, 7.5, 0.2 do
                drain(t)
            end
            assert.are.equal(1, I.auraVerdict.n[k])
            assert.are.equal(28, rage(7.5).est)
        end)

        -- (L2069 m2, pins today's VerdictRefund paths) the verdict on the latest cast takes its `now`'s gain back out with
        -- the share (a miss gains nothing: the undo's rule), and consumes the cast's undo, so its own avoid row after
        -- the verdict undoes and refunds nothing again
        it("a verdict on a gaining cast: its `now` gain goes back out, the share comes in, once", function()
            h.Class.abilities.spender_c.funcs.now = function()
                applyDebuff("target", "spender_c", 15) -- luacheck: ignore 113 (the `now` context's verb)
                gain(5, "rage") -- luacheck: ignore 113 (the `now` context's verb)
            end
            begin(40)
            cast(fs.SPENDER_C, 5) -- 10 paid, 5 gained: 35 if it landed
            assert.are.equal(35, rage(5.1).est)
            for t = 5.3, 6.9, 0.2 do
                drain(t)
            end
            assert.are.equal(1, I.auraVerdict.refunds[k])
            local r = rage(6.9)
            assert.are.same({ 38, 38, 38 }, { r.lo, r.est, r.hi }) -- missed: 40 - 10 + 8, no gain
        end)

        it("a verdict, then the cast's own avoid row: no second undo, no second refund", function()
            begin(40)
            cast(fs.SPENDER_C, 5)
            drain(5.3)
            drain(5.5)
            assert.are.same({ 1, 38 }, { I.auraVerdict.refunds[k], rage(5.5).est })
            ctl.now = 5.55
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- its own row, late (inside the cast ticket's window)
            for t = 5.6, 6.4, 0.2 do
                drain(t)
            end
            assert.are.same({ 0, 38 }, { I.avoidsRun, rage(6.4).est })
        end)

        it("an avoid refunded the cast first: the later verdict refunds nothing", function()
            begin(40)
            cast(fs.SPENDER_C, 5)
            I.curSwapN = I.curSwapN + 1 -- the record stays up past the avoid (as a swap's fold moves it, lane A)
            ctl.now = 5.05
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            ctl.Tick(5.06)
            VS.Drain(5.07)
            I.curSwapN = I.curSwapN - 1
            assert.are.equal(1, I.avoidsRun)
            assert.are.equal(38, rage(5.1).est)
            for t = 5.3, 7.5, 0.2 do
                drain(t)
            end
            assert.are.equal(1, I.auraVerdict.n[k])
            assert.are.equal(38, rage(7.5).est)
            assert.are.equal(0, I.auraVerdict.refunds[k])
        end)

        it(
            "the verdict refunded first: a later avoid of the same cast (a hand-back) undoes and refunds nothing",
            function()
                begin(40)
                cast(fs.SPENDER_C, 5)
                for t = 5.3, 6.9, 0.2 do
                    drain(t)
                end
                assert.are.equal(38, rage(6.9).est)
                I.Sources.Direct(VS.Obs.Avoided, 7, I.ab.bySpell[fs.SPENDER_C], 5, I.HitKind.DODGE)
                drain(7.1)
                assert.are.equal(38, rage(7.1).est)
                assert.are.equal(0, I.avoidsRun)
            end
        )

        it("a cast's two target debuffs: one lit proves it landed, the other's verdict refunds nothing", function()
            local si = two()
            begin(40, nil, si)
            cast(fs.SPENDER_C, 5)
            ctl.ViewerAura(si, "target") -- the second debuff lights (the bleed); spender_c's item stays dark (the stun)
            for t = 5.3, 7.5, 0.2 do
                drain(t)
            end
            assert.are.equal(1, I.auraVerdict.n[k])
            assert.are.equal(30, rage(7.5).est)
            assert.are.equal(0, I.auraVerdict.refunds[k])
        end)

        it("a cast's two target debuffs, one lit in the cast's own drain: no refund either", function()
            local si = two()
            begin(40, nil, si)
            ctl.ViewerAura(si, "target") -- read UP by the cast's drain's polls, before its write folds
            cast(fs.SPENDER_C, 5)
            for t = 5.3, 7.5, 0.2 do
                drain(t)
            end
            assert.are.equal(1, I.auraVerdict.n[k])
            assert.are.equal(30, rage(7.5).est)
            assert.are.equal(0, I.auraVerdict.refunds[k])
        end)

        it("a cast's two target debuffs, neither lit: the two verdicts refund the cast once", function()
            local si = two()
            begin(40, nil, si)
            local k2 = key2()
            cast(fs.SPENDER_C, 5)
            for t = 5.3, 7.5, 0.2 do
                drain(t)
            end
            assert.are.equal(1, I.auraVerdict.n[k])
            assert.are.equal(1, I.auraVerdict.n[k2])
            assert.are.equal(38, rage(7.5).est) -- not 46
            assert.are.equal(1, I.auraVerdict.refunds[k] + I.auraVerdict.refunds[k2])
        end)

        it("an avoid refunded a two-debuff cast first: neither verdict refunds", function()
            local si = two()
            begin(40, nil, si)
            local k2 = key2()
            cast(fs.SPENDER_C, 5)
            I.curSwapN = I.curSwapN + 1 -- the records stay up past the avoid (as a swap's fold moves them)
            ctl.now = 5.05
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            ctl.Tick(5.06)
            VS.Drain(5.07)
            I.curSwapN = I.curSwapN - 1
            assert.are.equal(1, I.avoidsRun)
            assert.are.equal(38, rage(5.1).est)
            for t = 5.3, 7.5, 0.2 do
                drain(t)
            end
            assert.are.equal(1, I.auraVerdict.n[k])
            assert.are.equal(1, I.auraVerdict.n[k2])
            assert.are.equal(38, rage(7.5).est)
            assert.are.equal(0, I.auraVerdict.refunds[k] + I.auraVerdict.refunds[k2])
        end)

        it("a deflected or evaded cast (no refund on the avoid): the verdict refunds nothing either", function()
            begin(40)
            cast(fs.SPENDER_C, 5)
            I.Sources.Direct(VS.Obs.Avoided, 5.05, I.ab.bySpell[fs.SPENDER_C], 5, I.HitKind.DEFLECT)
            for t = 5.3, 7.5, 0.2 do
                drain(t)
            end
            assert.are.equal(1, I.auraVerdict.n[k])
            assert.are.equal(30, rage(7.5).est)
            assert.are.equal(0, I.auraVerdict.refunds[k])
        end)

        it("a target change after the cast's success, folded before its staged write: no refund", function()
            begin(40)
            ctl.now = 5
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C) -- on mob A
            ctl.now = 5.05
            ctl.guid.target = "Creature-2" -- tab to mob B in the same drain: the swap (direct) folds first
            ctl.Fire("PLAYER_TARGET_CHANGED")
            ctl.Tick(5.06)
            VS.Drain(5.07)
            for t = 5.3, 7.5, 0.2 do
                drain(t)
            end
            assert.are.equal(30, rage(7.5).est) -- the cast landed on A: nothing to give back
            assert.are.equal(0, I.auraVerdict.refunds[k])
        end)

        it("landed, then removed (the item lit after the cast): the verdict's close refunds nothing", function()
            begin(40)
            cast(fs.SPENDER_C, 5)
            ctl.ViewerAura(ti, "target")
            drain(5.3) -- lit once, inside D14's REFRESH_LAG: rule 1 does not close it
            ctl.ViewerClear(ti)
            for t = 5.5, 7.5, 0.2 do
                drain(t)
            end
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 7.5))
            assert.are.equal(1, I.auraVerdict.n[k])
            assert.are.equal(30, rage(7.5).est)
            assert.are.equal(0, I.auraVerdict.refunds[k])
        end)

        -- (refactor Pr-4, lane R13, axis c) Landing evidence counts from the cast, not from the modelled landing: a
        -- startsAtLanding cast's write starts at the cast plus its worst-case travel, but its light can come before it
        -- (a nearer target, a faster missile); one that came and went before the modelled landing still proves it.
        it("a light after the cast but before its modelled landing, gone before it: it landed, no refund", function()
            h.Class.abilities.spender_c.startsAtLanding = true
            begin(40)
            I.ab.velocity[I.ab.bySpell[fs.SPENDER_C]] = 40 -- a projectile (the def keeps it for `expects = "travel"`)
            I.Sources.Direct(VS.Obs.TargetRange, 4.6, 10, 15) -- 12.5 yd: lands 0.3125 s after the cast
            drain(4.6)
            cast(fs.SPENDER_C, 5)
            local _, _, applied = VS.Aura("target", fs.SPENDER_C, 5.05)
            assert.is_true(math.abs(applied - 5.3125) < 1e-9, applied)
            ctl.ViewerAura(ti, "target")
            drain(5.1) -- lit after the cast, before its modelled landing
            ctl.ViewerClear(ti)
            for t = 5.2, 7.6, 0.2 do
                drain(t)
            end
            assert.are.equal(1, I.auraVerdict.n[k])
            assert.are.equal(0, I.auraVerdict.refunds[k])
            assert.are.equal(30, rage(7.6).est) -- base: 38 (refunded: no UP answer at or after the modelled landing)
        end)

        -- (refactor Pr-4, lane R13, axis a) A light already on at the cast is no evidence that the cast landed: a
        -- refresh into its own lit item whose old application then ends inside REFRESH_LAG (rule 1 does not close it)
        -- and stays dark W is the refresh's miss, refunded by the verdict like any other.
        it(
            "a refresh into the lit item, missed, the old light gone inside REFRESH_LAG: the verdict refunds it",
            function()
                begin(40)
                cast(fs.SPENDER_C, 5) -- lands
                ctl.ViewerAura(ti, "target")
                for t = 5.2, 19.8, 0.4 do
                    drain(t)
                end
                assert.are.equal(30, rage(19.8).est)
                cast(fs.SPENDER_C, 19.9) -- the refresh misses with no row; the old application's light stays to 20
                drain(19.95)
                ctl.now = 20
                ctl.ViewerClear(ti)
                for t = 20, 21.4, 0.2 do
                    drain(t)
                end
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 21.4))
                assert.are.equal(1, I.auraVerdict.n[k])
                assert.are.equal(1, I.auraVerdict.refunds[k])
                assert.are.equal(28, rage(21.4).est) -- base: 20 (the old light's UP answers after the write read as landed)
            end
        )

        it("a refresh into the lit item that lands (the light stays on): no verdict, no refund", function()
            begin(40)
            cast(fs.SPENDER_C, 5)
            ctl.ViewerAura(ti, "target")
            for t = 5.2, 19.8, 0.4 do
                drain(t)
            end
            cast(fs.SPENDER_C, 19.9)
            for t = 20, 21.4, 0.2 do
                drain(t)
            end
            assert.is_not_nil(VS.Aura("target", fs.SPENDER_C, 21.4))
            assert.are.equal(0, I.auraVerdict.n[k])
            assert.are.equal(20, rage(21.4).est)
        end)

        -- (lane R13 axis a, the owner's condition; R13 review m1) The approved exposure: a refresh that LANDED and whose
        -- debuff is then removed inside REFRESH_LAG reads as a miss, so est and lo sit over the truth by the share. The
        -- owner's condition is that a re-pin corrects it: a plain read or a band stamp at once, else (the pool secret,
        -- no band) the next cost crossing sets lo to the cost; a short answer only trims lo to the cost line.
        local function landedThenRemoved()
            begin(40)
            cast(fs.SPENDER_C, 5)
            ctl.ViewerAura(ti, "target")
            for t = 5.2, 19.8, 0.4 do
                drain(t)
            end
            cast(fs.SPENDER_C, 19.9) -- the truth: it landed (40 - 10 - 10 = 20); its debuff removed at 20
            drain(19.95)
            ctl.now = 20
            ctl.ViewerClear(ti)
            for t = 20, 21.4, 0.2 do
                drain(t)
            end
            assert.are.equal(1, I.auraVerdict.refunds[k])
            local p = rage(21.4)
            assert.are.same({ 28, 28, 28 }, { p.lo, p.est, p.hi }) -- the exposure: the truth is 20
        end

        it("axis a's exposure: without a band, the next cost crossing re-pins lo under the truth", function()
            landedThenRemoved()
            cast(fs.SPENDER_A, 22) -- the truth 10
            drain(22.1)
            local p = rage(22.1)
            assert.are.same({ 18, 18, 18 }, { p.lo, p.est, p.hi }) -- still over by the share
            ctl.usable[fs.SPENDER_B] = { false, true } -- 15 short: the truth (10) under it
            drain(22.3)
            p = rage(22.3)
            assert.is_true(p.lo > 10 and p.lo < 15, p.lo) -- a short answer only trims lo to the cost line
            ctl.now = 22.5
            ctl.Fire("PLAYER_SWING", 3.6, 0) -- the truth 10 + 9 = 19 (a hit)
            drain(22.5)
            ctl.now = 22.97
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 45, 1)
            drain(22.97)
            drain(23.1)
            ctl.usable[fs.SPENDER_B] = { true, false } -- 15 usable again: the crossing
            drain(23.3)
            p = rage(23.3)
            assert.are.equal(15, p.lo) -- re-pinned at the cost
            assert.is_true(p.lo <= 19 and 19 <= p.hi, ("lo %.2f hi %.2f, truth 19"):format(p.lo, p.hi))
        end)

        it("axis a's exposure: a plain read re-pins at once", function()
            landedThenRemoved()
            ctl.power[fs.RAGE] = 20
            ctl.Fire("UNIT_POWER_FREQUENT", "player", "RAGE")
            drain(21.5)
            ctl.power[fs.RAGE] = nil
            local p = rage(21.5)
            assert.are.same({ 20, 20, 20 }, { p.lo, p.est, p.hi })
        end)

        it("axis a's exposure: a band stamp re-pins at once", function()
            landedThenRemoved()
            local s = I.res.slotOf[fs.RAGE]
            I.bandT[s], I.bandShows[s] = 21.5, 1 / 6 -- a live band [15, 25) stamped now
            I.Sources.Direct(VS.Obs.Band, 21.5, s, 15, 25)
            drain(21.5)
            local p = rage(21.5)
            assert.are.equal(15, p.lo)
            assert.is_true(p.lo <= 20 and 20 <= p.hi, ("lo %.2f hi %.2f, truth 20"):format(p.lo, p.hi))
        end)

        it(
            "a usable answer since the cast already holds the refund: no over-count, no floor above the truth",
            function()
                begin(20) -- the truth: 20, 10 paid, 8 back at the miss: 18
                cast(fs.SPENDER_C, 5)
                ctl.usable[fs.SPENDER_B] = { true, false } -- the client shows 18: spender_b (15) usable
                ctl.Fire("SPELL_UPDATE_USABLE")
                drain(5.5)
                ctl.usable[fs.SPENDER_B] = nil
                assert.is_true(rage(5.5).lo >= 15)
                for t = 5.7, 7.1, 0.2 do
                    drain(t)
                end
                assert.are.equal(1, I.auraVerdict.n[k])
                local r = rage(7.1)
                assert.is_true(r.lo <= 18 and r.est <= 18 + 1e-9, ("lo %.2f est %.2f, truth 18"):format(r.lo, r.est))
            end
        )

        it("an answer since the cast, then another spend before the verdict: still no floor above the truth", function()
            begin(20)
            cast(fs.SPENDER_C, 5) -- truth 18 after the miss
            ctl.usable[fs.SPENDER_B] = { true, false }
            ctl.Fire("SPELL_UPDATE_USABLE")
            drain(5.5) -- at least 15
            ctl.usable[fs.SPENDER_B] = nil
            cast(fs.SPENDER_A, 5.8) -- 10 more: truth 8
            for t = 6.1, 7.3, 0.2 do
                drain(t)
            end
            assert.are.equal(1, I.auraVerdict.n[k])
            local r = rage(7.3)
            assert.is_true(r.lo <= 8 and r.est <= 8 + 1e-9, ("lo %.2f est %.2f, truth 8"):format(r.lo, r.est))
        end)

        it(
            "a late light with no cast of ours (a strike) proves the verdict wrong: the refund comes back out, once",
            function()
                begin(40)
                cast(fs.SPENDER_C, 5)
                for t = 5.3, 6.9, 0.2 do
                    drain(t)
                end
                assert.are.equal(38, rage(6.9).est)
                ctl.ViewerAura(ti, "target") -- the item lights late (decision 122): it did land
                for t = 7, 7.6, 0.2 do
                    drain(t)
                end
                assert.are.equal(1, I.auraVerdict.strikes[k])
                assert.are.equal(30, rage(7.6).est) -- the post-cast value
                assert.are.equal(1, I.auraVerdict.back[k])
                ctl.ViewerClear(ti)
                for t = 7.8, 10, 0.2 do
                    drain(t)
                end
                assert.are.equal(30, rage(10).est)
                assert.are.equal(1, I.auraVerdict.back[k])
            end
        )

        -- owner ruling O1 (b), L1770: a light within LATE (1 s) of the verdict is late, not a wrong item: the take-back
        -- runs, no strike counts toward STRIKES_MAX
        it("a light 0.6 s after a 0.5 s verdict is taken back with strikes unchanged", function()
            begin(40)
            cast(fs.SPENDER_C, 5)
            drain(5.3)
            drain(5.5)
            assert.are.same({ 1, 5.5, 38 }, { I.auraVerdict.n[k], I.auraVerdict.at[k], rage(5.5).est })
            ctl.ViewerAura(ti, "target") -- it did land, 1.1 s after the cast
            drain(6.1)
            drain(6.3)
            assert.is_not_nil(VS.Aura("target", fs.SPENDER_C, 6.3))
            assert.are.same({ 0, 0, 1, 30, true }, {
                I.auraVerdict.strikes[k],
                I.PRESENCE.viewer.strikes[502],
                I.auraVerdict.back[k],
                rage(6.3).est,
                I.PRESENCE.viewer.proven[502],
            })
        end)

        -- L2188 (VTRACE part 3, Guardian viewer-late): a short answer between the wrong verdict's refund and the light
        -- already cut the refund out of the top (it saw the pool without it); the take-back gives back only what each of
        -- est, lo and hi still holds of it, so hi stays over the truth (was: hi 15 - 8 = 7 under the truth 10)
        it("a short answer clipped the wrong refund: the take-back leaves the range on the truth", function()
            begin(20)
            cast(fs.SPENDER_C, 5) -- it landed: the truth 10 from here
            drain(5.3)
            drain(5.5)
            assert.are.same({ 1, 18 }, { I.auraVerdict.n[k], rage(5.5).est }) -- the verdict's wrong refund
            ctl.usable[fs.SPENDER_B] = { false, true } -- 15 short: the client shows the truth (10)
            ctl.Fire("SPELL_UPDATE_USABLE")
            drain(5.7)
            ctl.usable[fs.SPENDER_B] = nil
            assert.is_true(rage(5.7).hi < 15)
            ctl.ViewerAura(ti, "target") -- it did land: the light, 0.6 s after the verdict
            drain(6.1)
            drain(6.3)
            assert.are.equal(1, I.auraVerdict.back[k])
            local r = rage(6.3)
            assert.is_true(
                r.lo <= 10 + 1e-9 and 10 <= r.hi + 1e-9 and math.abs(r.est - 10) < 1e-6,
                ("lo %.12f est %.12f hi %.4f, truth 10"):format(r.lo, r.est, r.hi)
            )
        end)

        it("a plain read measured the pool after the wrong refund: the take-back leaves the read alone", function()
            begin(20)
            cast(fs.SPENDER_C, 5) -- it landed: the truth 10
            drain(5.3)
            drain(5.5)
            assert.are.equal(18, rage(5.5).est)
            ctl.power[fs.RAGE] = 10 -- one plain read: the pin
            ctl.Fire("UNIT_POWER_FREQUENT", "player", "RAGE")
            drain(5.7)
            ctl.power[fs.RAGE] = nil
            ctl.ViewerAura(ti, "target")
            drain(6.1)
            drain(6.3)
            assert.are.equal(1, I.auraVerdict.back[k])
            local r = rage(6.3)
            assert.are.same({ 10, 10, 10 }, { r.lo, r.est, r.hi })
        end)

        -- (L2188 fix round) a flip our declared gain explains is a bound (crossed(): lo kept from before the flip), not
        -- a measurement, though it goes through the pin: the take-back still lowers lo by the refund lo holds (a
        -- take-back of none there left lo over the truth)
        it(
            "a short answer, our declared gain, then a flip it explains: the take-back lowers lo to the truth",
            function()
                begin(20)
                local s, b = I.res.slotOf[fs.RAGE], I.ab.bySpell[fs.SPENDER_B]
                I.res.swing[s] = 0 -- a slot no swing pays (crossed() keeps lo from before the flip there)
                cast(fs.SPENDER_C, 5) -- it landed: the truth 10
                drain(5.3)
                drain(5.5)
                assert.are.equal(18, rage(5.5).est) -- the wrong refund
                I.Sources.Direct(VS.Obs.Usable, 5.6, b, 0, 1) -- 15 short: 14.99
                I.Fold(5.6, false)
                I.ResourceShift(s, 10, 5.65, VS.Obs.CastSuccess) -- our cast's declared gain of 10: the truth 20
                I.Sources.Direct(VS.Obs.Usable, 5.7, b, 1, 0) -- 15 usable: the gain explains the crossing
                I.Fold(5.7, false)
                assert.is_true(I.res.pinT[s] > 5) -- crossed()'s pin
                ctl.ViewerAura(ti, "target")
                drain(6.1)
                drain(6.3)
                assert.are.equal(1, I.auraVerdict.back[k])
                local r = rage(6.3)
                assert.is_true(
                    r.lo <= 20 + 1e-6 and 20 <= r.hi + 1e-9,
                    ("lo %.4f est %.4f hi %.4f, truth 20"):format(r.lo, r.est, r.hi)
                )
            end
        )

        it("a usable answer under the refunded floor, then a short one: lo ends under the truth, hi over it", function()
            begin(20)
            cast(fs.SPENDER_C, 5) -- the truth 10
            drain(5.3)
            drain(5.5)
            ctl.usable[fs.SPENDER_A] = { true, false } -- 10 usable: under the refunded floor (18), no rise
            ctl.Fire("SPELL_UPDATE_USABLE")
            drain(5.7)
            ctl.usable[fs.SPENDER_A] = nil
            ctl.usable[fs.SPENDER_B] = { false, true } -- 15 short
            ctl.Fire("SPELL_UPDATE_USABLE")
            drain(5.9)
            drain(6.0)
            ctl.usable[fs.SPENDER_B] = nil
            ctl.ViewerAura(ti, "target")
            drain(6.1)
            drain(6.3)
            assert.are.equal(1, I.auraVerdict.back[k])
            local r = rage(6.3)
            assert.is_true(
                r.lo <= 10 + 1e-9 and 10 <= r.hi + 1e-9 and r.est <= 10 + 1e-6,
                ("lo %.12f est %.12f hi %.4f, truth 10"):format(r.lo, r.est, r.hi)
            )
        end)

        -- (L2216) on the swing-paid slot, a yes between our swing and its wound lifts lo from the wrongly refunded floor
        -- and owes the wound only that lift: the take-back must still give back the whole refund on est and lo, or the
        -- wound's credit (its step less the owed lift) leaves lo over the truth (was: lo 22, truth 15)
        local function swingThenLight(short, woundFirst, band, late)
            local function wound()
                ctl.now = 6.07
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 45, 1) -- the swing's wound: its credit
                drain(6.07)
            end
            begin(16)
            cast(fs.SPENDER_C, 5) -- it landed: the truth 6
            drain(5.3)
            drain(5.5)
            assert.are.equal(14, rage(5.5).lo) -- the verdict's wrong refund
            if short then
                ctl.usable[fs.SPENDER_B] = { false, true } -- 15 short (the truth 6)
                ctl.Fire("SPELL_UPDATE_USABLE")
                drain(5.55)
            end
            ctl.now = 5.6
            ctl.Fire("PLAYER_SWING", 3.6, 0) -- the truth 6 + 9 = 15
            if not late then
                drain(5.6)
            end
            local yesT = late and 5.71 or 5.7 -- `late`: no answer inside the swing's window, the yes clear of its end
            if band then -- a live band a point wide [15, 16): an exact read, pinned
                local s = I.res.slotOf[fs.RAGE]
                I.bandT[s], I.bandShows[s] = 5.7, 1 / 6
                I.Sources.Direct(VS.Obs.Band, 5.7, s, 15, 16)
                drain(5.7)
            else
                ctl.usable[fs.SPENDER_B] = { true, false } -- 15 usable: lo 14 -> 15 (a rung, or after `short` the pin)
                ctl.Fire("SPELL_UPDATE_USABLE")
                drain(yesT)
                ctl.usable[fs.SPENDER_B] = nil
            end
            assert.is_true(rage(yesT).lo >= 15)
            if woundFirst then
                wound()
            end
            ctl.ViewerAura(ti, "target") -- the light: the verdict was wrong
            drain(6.1)
            drain(6.2)
            assert.are.equal(1, I.auraVerdict.back[k])
            if not woundFirst then
                wound()
            end
            drain(6.3)
            local r = rage(6.3)
            assert.is_true(
                r.lo <= 15 + 1e-9 and 15 <= r.hi + 1e-9,
                ("lo %.4f est %.4f hi %.4f, truth 15"):format(r.lo, r.est, r.hi)
            )
        end

        it("a swing, a yes before its wound, then the light: the wound's credit leaves lo under the truth", function()
            swingThenLight(false)
        end)

        it("a swing, the crossing pin before its wound, then the light: lo stays under the truth", function()
            swingThenLight(true)
            -- (L2379 round 3) the short answer at the swing's own instant keeps the lifted top only: it stays short, so
            -- the yes after it is the flip
            assert.is_true(I.res.pinT[I.res.slotOf[fs.RAGE]] > 5.5) -- the crossing pin ran
        end)

        it(
            "a swing with no answer inside its window, the crossing pin, then the light: lo stays under the truth",
            function()
                swingThenLight(true, false, false, true)
                assert.is_true(I.res.pinT[I.res.slotOf[fs.RAGE]] > 5.5) -- the crossing pin ran
            end
        )

        it("a swing, a yes, its wound, then the light: the take-back still lowers lo under the truth", function()
            swingThenLight(false, true)
        end)

        it("a swing, an exact band before its wound, then the light: lo stays under the truth", function()
            swingThenLight(false, false, true)
            assert.is_true(I.res.banded[I.res.slotOf[fs.RAGE]]) -- the band's pin ran
        end)

        -- L451 (D): a plain target walk that saw the debuff gone after the verdict and then back spares the light's
        -- strike, never the take-back: here the "back" is our own cast landing late, and the refund it kept would put
        -- the floor above the truth (30)
        it("a late landing a walk saw gone then back: no strike, the refund still taken back", function()
            begin(40)
            local function walk(t, up)
                ctl.now = t
                ctl.auras.target.HARMFUL[1] = up
                        and { spellId = fs.SPENDER_C, expirationTime = 30, applications = 0, sourceUnit = "player" }
                    or nil
                ctl.Fire("UNIT_AURA", "target")
                drain(t)
            end
            walk(4.6, true) -- seen readable in combat: its miss is a fact
            walk(4.8, false)
            cast(fs.SPENDER_C, 5)
            drain(5.3)
            drain(5.5)
            assert.are.same({ 1, 5.5, 38 }, { I.auraVerdict.n[k], I.auraVerdict.at[k], rage(5.5).est })
            walk(5.7, false) -- gone after the verdict
            walk(6.0, true) -- back: it landed late
            ctl.ViewerAura(ti, "target") -- its light, 1.2 s after the verdict (past LATE)
            drain(6.7)
            drain(6.9)
            local r = rage(6.9)
            assert.are.same({ 0, 0, 1 }, {
                I.auraVerdict.strikes[k],
                I.PRESENCE.viewer.strikes[502] or 0,
                I.auraVerdict.back[k],
            })
            assert.is_true(
                r.lo <= 30 and 30 <= r.hi and r.est == 30,
                ("lo %.2f est %.2f hi %.2f"):format(r.lo, r.est, r.hi)
            )
        end)

        it("our recast's light after the verdict is no strike: the refund stands", function()
            begin(40)
            cast(fs.SPENDER_C, 5)
            for t = 5.3, 6.3, 0.2 do
                drain(t)
            end
            assert.are.equal(38, rage(6.3).est)
            cast(fs.SPENDER_C, 6.5) -- pressed again: 10 more
            ctl.ViewerAura(ti, "target")
            for t = 6.7, 7.5, 0.2 do
                drain(t)
            end
            assert.are.equal(0, I.auraVerdict.strikes[k])
            assert.are.equal(28, rage(7.5).est)
        end)

        -- L2005 fix round 1 (review finding 1): the recast's own-frame avoid undoes its write (lit since the cast, F4b:
        -- no refund) and its light's open folds after it in the same drain; still our recast: the refund stands
        it("our recast undone in its frame, its light folded after the undo: no strike, the refund stands", function()
            begin(40)
            cast(fs.SPENDER_C, 5)
            for t = 5.3, 6.3, 0.2 do
                drain(t)
            end
            assert.are.equal(38, rage(6.3).est)
            ctl.now = 6.5
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C) -- pressed again: 10 more
            ctl.now = 6.525
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- in the recast's frame: credited to it
            ctl.ViewerAura(ti, "target") -- it landed and lights before the drain
            for t = 6.7, 7.5, 0.2 do
                drain(t)
            end
            assert.are.equal(1, I.avoidsRun)
            assert.are.same({ 0, 0, 1, 28 }, {
                I.auraVerdict.strikes[k],
                I.auraVerdict.back[k],
                I.auraVerdict.refunds[k],
                rage(7.5).est,
            })
        end)

        -- aura families (L727) and other player auras: the refund is for our missed cast's target aura only
        local function player(family)
            h.Class.abilities.spender_a.refundOnAvoid = true
            h.Class.auras.spender_a.family = family
            table.insert(ctl.viewer.sets[2], 501)
            ctl.viewer.infos[501] = family and { spellID = 9000, linkedSpellIDs = { fs.SPENDER_A } }
                or { spellID = fs.SPENDER_A }
            local pi = ctl.ViewerItem("BuffIconCooldownViewer", 2, 501)
            begin(40)
            ctl.auras.player.HELPFUL[1] = fake.SECRET
            ctl.Fire("UNIT_AURA", "player")
            cast(fs.SPENDER_A, 4.6) -- the item proven on our buff up, then dark
            ctl.ViewerAura(pi, "player")
            drain(4.8)
            ctl.ViewerClear(pi)
            drain(5)
            return pi, I.auras.bySpell[fs.SPENDER_A]
        end

        it("a player buff our cast wrote, closed by the verdict (dark from the cast), refunds nothing", function()
            local _, kp = player(nil)
            cast(fs.SPENDER_A, 5.2)
            local spent = rage(5.3).est
            for t = 5.5, 8, 0.25 do
                drain(t)
            end
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 8))
            assert.is_true(I.auraVerdict.n[kp] >= 1)
            assert.are.equal(spent, rage(8).est)
            assert.are.equal(0, I.auraVerdict.refunds[kp])
        end)

        it("a family member on the player closed by its entry's silence after a light refunds nothing", function()
            local pi, kp = player("set_a")
            cast(fs.SPENDER_A, 5.2)
            local spent = rage(5.3).est
            ctl.ViewerAura(pi, "player")
            drain(5.4)
            ctl.ViewerClear(pi)
            for t = 5.6, 8, 0.2 do
                drain(t)
            end
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 8))
            assert.are.equal(spent, rage(8).est)
            assert.are.equal(0, I.auraVerdict.refunds[kp])
        end)

        it("the Cooldown Manager off (Hekili.cdmOff): no verdict, no refund, the record stands", function()
            begin(40, true)
            cast(fs.SPENDER_C, 5)
            for t = 5.3, 7.5, 0.2 do
                drain(t)
            end
            assert.are.equal(20, VS.Aura("target", fs.SPENDER_C, 7.5).est)
            assert.are.equal(30, rage(7.5).est)
            assert.are.equal(0, I.auraVerdict.n[k])
        end)

        -- L1237: an ability declaring `refundNowOnAvoid` gets back, at its own avoid, what its `now` took from its own
        -- slot (here a strike whose `now` spends the rest of the pool past its cost: an avoid costs the cost alone),
        -- once with its cost share, and never twice with the verdict's refund.
        describe("what the `now` took, back at the cast's avoid (refundNowOnAvoid, L1237)", function()
            -- spender_c (cost 10) spends the rest of the pool in its `now`; `field` sets refundNowOnAvoid, `share`
            -- its cost share (false: none), `debuff` its target debuff (the verdict's record)
            local function rest(field, share, debuff)
                h.Class.abilities.spender_c.refundNowOnAvoid = field or nil
                h.Class.abilities.spender_c.funcs.now = spendRest(debuff)
                begin(40, nil, nil, share)
            end
            local function outcome(t, act)
                ctl.now = t
                ctl.Fire("UNIT_COMBAT", "target", act, "", act == "WOUND" and 100 or 0, 1)
                ctl.Tick(t + 0.01)
                VS.Drain(t + 0.02)
            end

            it("an avoided cast keeps the pool past its cost: 40 - 10 = 30, not 0", function()
                rest(true, false)
                cast(fs.SPENDER_C, 5)
                assert.are.equal(0, rage(5.04).est)
                outcome(5.05, "DODGE")
                local r = rage(5.1)
                assert.are.equal(1, I.avoidsRun)
                assert.are.same({ 30, 30, 30 }, { r.est, r.lo, r.hi })
                assert.are.same({ "modelled", VS.Obs.Avoided }, { r.basis, r.last.modelled.event })
            end)

            -- (L2064) the avoid gives the pool back, so its cast's own emptied mark goes; a newer mark (a ticketless
            -- cost-free cast that emptied the pool again before the late row: cd03c421f) is that cast's and stays
            it("a late avoid row keeps a newer cast's emptied mark", function()
                register("swap_test", {
                    id = 2691,
                    startsCombat = false,
                    now = function()
                        gain(5, "rage") -- luacheck: ignore 113 (the `now` context's verb)
                        spend(5, "rage") -- luacheck: ignore 113
                    end,
                })
                rest(true, false)
                local s = I.res.slotOf[fs.RAGE]
                cast(fs.SPENDER_C, 5)
                assert.are.equal(5, I.res.emptyT[s])
                cast(2691, 5.1)
                assert.are.equal(5.1, I.res.emptyT[s])
                outcome(5.3, "DODGE")
                assert.are.equal(1, I.avoidsRun)
                assert.are.equal(5.1, I.res.emptyT[s])
            end)

            -- (L2319 TICK-DRAIN-TIE) an in-combat tick (1.5 every 3.1 s from the combat's start, 2) dated at the
            -- instant a cast's `now` spends the whole pool: the game paid it before the cast, which spent it with the
            -- rest. The advance to 5.1 rounds it out ((5.1 - 2) / 3.1 floors to 0), the next one counts it after the
            -- spend: est and lo keep none of it, hi may (the order at one instant is the game's)
            it("a tick at the instant a cast spends the whole pool goes with the pool", function()
                h.Class.resources.rage.state.regenModel.tick_test = { interval = 3.1, value = 1.5 }
                rest(true, false)
                ctl.now = 5.1
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C) -- 40 + 1.5, all spent: 0
                VS.Drain(5.1)
                local r = rage(5.12) -- the forecast past the drain's instant
                assert.are.same({ 0, 0 }, { r.lo, r.est })
                assert.is_true(r.hi >= 0)
                drain(5.12)
                r = rage(5.2)
                assert.are.same({ 0, 0 }, { r.lo, r.est })
                drain(6)
                r = rage(6.1)
                assert.are.same({ 0, 0 }, { r.lo, r.est })
                drain(8.2) -- the next tick (2 + 2 x 3.1) pays
                assert.are.equal(1.5, rage(8.3).est)
            end)

            it("a landed cast, or one with no row, keeps nothing back: 0", function()
                rest(true, false)
                cast(fs.SPENDER_C, 5)
                outcome(5.05, "WOUND")
                assert.are.equal(0, rage(5.1).est)
                drain(9)
                ctl.power[fs.RAGE] = 40
                ctl.Fire("PLAYER_REGEN_ENABLED")
                ctl.Fire("UNIT_POWER_FREQUENT", "player", "RAGE")
                drain(9.5)
                ctl.power[fs.RAGE] = nil
                assert.are.equal(40, rage(9.5).est)
                cast(fs.SPENDER_C, 10)
                drain(11)
                assert.are.equal(0, rage(11).est)
                assert.are.equal(0, I.avoidsRun)
            end)

            it(
                "an onAvoid that spends from the slot runs before the give-back check: the share alone (L1295)",
                function()
                    h.Class.abilities.spender_c.funcs.onAvoid = function()
                        spend(2, "rage") -- luacheck: ignore 113 (the `now` context's verb)
                    end
                    rest(true, true)
                    cast(fs.SPENDER_C, 5)
                    outcome(5.05, "DODGE")
                    assert.are.equal(1, I.avoidsRun)
                    assert.are.equal(8, rage(5.1).est) -- the take back first, then the spend, would read 38 - 2 = 36
                end
            )

            it("without the field the avoid gives back none of the `now`'s spend", function()
                rest(false, false)
                cast(fs.SPENDER_C, 5)
                outcome(5.05, "MISS")
                assert.are.equal(1, I.avoidsRun)
                assert.are.equal(0, rage(5.1).est)
            end)

            it("with the cost share: one refund of both (30 + 8), and the later verdict adds nothing", function()
                rest(true, true, true)
                cast(fs.SPENDER_C, 5)
                I.curSwapN = I.curSwapN + 1 -- the record stays up past the avoid, for the verdict to close
                outcome(5.05, "PARRY")
                I.curSwapN = I.curSwapN - 1
                assert.are.equal(38, rage(5.1).est)
                for t = 5.3, 7.5, 0.2 do
                    drain(t)
                end
                assert.are.equal(1, I.auraVerdict.n[k])
                assert.are.equal(0, I.auraVerdict.refunds[k])
                assert.are.equal(38, rage(7.5).est)
                I.Sources.Direct(VS.Obs.Avoided, 7.6, I.ab.bySpell[fs.SPENDER_C], 5, I.HitKind.DODGE) -- again
                drain(7.7)
                assert.are.equal(38, rage(7.7).est)
                assert.are.equal(1, I.avoidsRun)
            end)

            it(
                "with the cost share, the verdict first: its share alone; a later plain avoid row gives the `now`'s take once",
                function()
                    rest(true, true, true)
                    cast(fs.SPENDER_C, 5)
                    for t = 5.3, 6.9, 0.2 do
                        drain(t)
                    end
                    assert.are.equal(1, I.auraVerdict.refunds[k])
                    assert.are.equal(8, rage(6.9).est) -- the verdict's refund is the cost share only (Now.lua shortcut)
                    I.Sources.Direct(VS.Obs.Avoided, 7, I.ab.bySpell[fs.SPENDER_C], 5, I.HitKind.DODGE) -- a hand-back
                    drain(7.1)
                    assert.are.equal(38, rage(7.1).est) -- the `now`'s 30, not the share again
                    assert.are.equal(1, I.avoidsRun)
                    I.Sources.Direct(VS.Obs.Avoided, 7.2, I.ab.bySpell[fs.SPENDER_C], 5, I.HitKind.DODGE) -- again
                    drain(7.3)
                    assert.are.equal(38, rage(7.3).est)
                    assert.are.equal(1, I.avoidsRun)
                end
            )

            it("no cost share: the verdict refunds nothing, the avoid after it gives the `now`'s back once", function()
                rest(true, false, true)
                cast(fs.SPENDER_C, 5)
                for t = 5.3, 6.9, 0.2 do
                    drain(t)
                end
                assert.are.equal(1, I.auraVerdict.n[k])
                assert.are.equal(0, I.auraVerdict.refunds[k])
                assert.are.equal(0, rage(6.9).est)
                I.Sources.Direct(VS.Obs.Avoided, 7, I.ab.bySpell[fs.SPENDER_C], 5, I.HitKind.DODGE)
                drain(7.1)
                assert.are.equal(30, rage(7.1).est)
                I.Sources.Direct(VS.Obs.Avoided, 7.2, I.ab.bySpell[fs.SPENDER_C], 5, I.HitKind.DODGE) -- again
                drain(7.3)
                assert.are.equal(30, rage(7.3).est)
                assert.are.equal(1, I.avoidsRun)
            end)

            it(
                "a usable answer between the cast and its avoid: the give-back still comes (30), the rung's lift explained",
                function()
                    rest(true, false)
                    local s = I.res.slotOf[fs.RAGE]
                    cast(fs.SPENDER_C, 5)
                    ctl.usable[fs.SPENDER_B] = { true, false } -- the client already shows 30: spender_b (15) usable
                    ctl.Fire("SPELL_UPDATE_USABLE")
                    drain(5.03)
                    ctl.usable[fs.SPENDER_B] = nil
                    assert.is_true(rage(5.03).lo >= 15)
                    assert.is_true(I.res.liftE[s] > 0) -- the rung's lift, owed by a swing (Resources.lua owe)
                    outcome(5.05, "DODGE")
                    local r = rage(5.1)
                    assert.are.equal(1, I.avoidsRun)
                    assert.are.same({ 30, 30 }, { r.lo, r.est })
                    assert.is_true(r.hi >= 30 - 1e-9, ("hi %.2f, truth 30"):format(r.hi))
                    -- the give-back explains the rung's lift: no later swing's wound is netted against it
                    assert.are.same({ 0, 0 }, { I.res.liftE[s], I.res.liftL[s] })
                end
            )

            -- review I1 check (a): a swing's rage is in at PLAYER_SWING, its wound ~0.47 s later; a rung between them
            -- lifts lo/est and is owed by that wound (Resources.lua owe). The give-back explains the lift, so the
            -- wound after the avoid pays its whole step: 40 - 10 + 9 = 39, not 30
            it("a swing before the rung, its wound after the avoid: the wound pays its whole step", function()
                rest(true, false)
                cast(fs.SPENDER_C, 5)
                ctl.now = 5.03
                ctl.Fire("PLAYER_SWING", 3.6, 0) -- the swing's rage (9) is in; its wound comes later
                ctl.usable[fs.SPENDER_B] = { true, false } -- the rung: at least 15
                ctl.Fire("SPELL_UPDATE_USABLE")
                drain(5.04)
                ctl.usable[fs.SPENDER_B] = nil
                outcome(5.05, "DODGE")
                assert.are.equal(30, rage(5.1).est) -- the floor: no gain since the cast counted
                ctl.now = 5.5
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 100, 1) -- the swing's wound lands
                drain(5.55)
                assert.are.equal(39, rage(5.6).est)
            end)

            -- Fury L24 harness gate (lane swing-avoid-fix, L1793): a swing's rage was in the game's pool before the
            -- cast whose `now` spent the whole pool (Execute); its wound after the cast credits nothing on top: 0, not 9
            local function swingThenRest()
                rest(true, false)
                ctl.now = 4.9
                ctl.Fire("PLAYER_SWING", 3.6, 0) -- its rage (9) is in; the cast below spends it with the rest
                drain(4.95)
                cast(fs.SPENDER_C, 5)
                assert.are.equal(0, rage(5.04).est)
            end
            local function wound()
                ctl.now = 5.374 -- the swing's wound (lag 0.474)
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 100, 1)
                drain(5.4)
                return rage(5.5)
            end

            it("a swing before a cast whose `now` emptied the pool, its wound after: no rage on top", function()
                swingThenRest()
                local r = wound()
                assert.are.equal(1, I.Log.credited[1]) -- the credit itself stands
                assert.are.same({ 0, 0, 0 }, { r.lo, r.est, r.hi })
            end)

            -- RF-2 review I1: a cost-free cast (no `spend`, as a stance swap that keeps nothing: Warrior.lua stanceLost)
            -- whose `now` spends the whole pool empties it too; ticketless (startsCombat false, ROWS-1's L1848) or not
            for _, starts in ipairs({ false, true }) do
                it(
                    "a swing before a cost-free cast whose `now` emptied the pool, its wound after: no rage on top, "
                        .. "startsCombat "
                        .. tostring(starts),
                    function()
                        register("swap_test", { id = 2691, startsCombat = starts, now = spendRest() })
                        rest(true, false)
                        ctl.now = 4.9
                        ctl.Fire("PLAYER_SWING", 3.6, 0) -- its rage (9) is in; the swap below loses it with the rest
                        drain(4.95)
                        cast(2691, 5)
                        assert.are.equal(0, rage(5.04).est)
                        assert.are.equal(5, I.res.emptyT[I.res.slotOf[fs.RAGE]])
                        local r = wound()
                        assert.are.same({ 0, 0, 0 }, { r.lo, r.est, r.hi })
                    end
                )
            end

            -- ARMS-111 (seed 15 of the Arms solo gate): the game pays a swing's rage at the swing, so a full pool
            -- wastes what is over its top then; a cast after it spends from the top, and the swing's wound row, landing
            -- after the cast, may lift the floor (and the estimate) only to the top plus the net of our spends and
            -- refunds since the swing. `gainer`: a cost-free cast's 5 rage between the swing and the spend, lost at the
            -- top in the game (gains since the swing are not counted: the room the pool had at the swing is not enough)
            for _, gainer in ipairs({ false, true }) do
                it(
                    "a swing that capped the pool before a cast, its wound after: the floor stays under the truth, "
                        .. "a gain while capped "
                        .. tostring(gainer),
                    function()
                        register("gainer_test", {
                            id = 2692,
                            startsCombat = false,
                            now = function()
                                gain(5, "rage") -- luacheck: ignore 113 (the `now` context's verb)
                            end,
                        })
                        h.Class.abilities.spender_c.funcs.now = nil
                        begin(95, nil, nil, false)
                        ctl.now = 4.9
                        ctl.Fire("PLAYER_SWING", 3.6, 0) -- its 9 rage: 95 -> 100 in the game, 4 wasted
                        drain(4.92)
                        if gainer then
                            cast(2692, 4.95) -- the game stays at 100
                        end
                        drain(4.99)
                        cast(fs.SPENDER_C, 5) -- the truth 100 - 10 = 90
                        local r = wound()
                        assert.is_true(r.lo <= 90 + 1e-9, "lo " .. r.lo .. " over the truth 90")
                        assert.is_true(r.est <= 90 + 1e-9, "est " .. r.est .. " over the truth 90")
                        assert.is_true(r.hi >= 90 - 1e-9, "hi " .. r.hi .. " under the truth 90")
                    end
                )
            end

            -- the same with a crit (5 more): the hit's step stays under the truth (80 + 8.1), its crit's extra would not
            it(
                "a swing that capped the pool with its crit before a cast, its wound after: the floor stays under",
                function()
                    h.Class.abilities.spender_c.funcs.now = nil
                    h.Class.resources.rage.state.regenModel.mainhand.crit = 5
                    begin(90, nil, nil, false)
                    ctl.now = 4.9
                    ctl.Fire("PLAYER_SWING", 3.6, 0) -- its rage and the crit's (9 + 5): 90 -> 100 in the game
                    drain(4.95)
                    cast(fs.SPENDER_C, 5) -- the truth 100 - 10 = 90
                    ctl.now = 5.374
                    ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 100, 1)
                    drain(5.4)
                    local r = rage(5.5)
                    assert.is_true(r.lo <= 90 + 1e-9, "lo " .. r.lo .. " over the truth 90")
                    assert.is_true(r.est <= 90 + 1e-9, "est " .. r.est .. " over the truth 90")
                    assert.is_true(r.hi >= 90 - 1e-9, "hi " .. r.hi .. " under the truth 90")
                end
            )

            -- an avoided cast's refund since the swing counts (the game refunded it at the cast): 100 - 10 + 8 = 98, and
            -- the floor reaches it
            it("a swing that capped the pool before an avoided cast, its wound after: the floor reaches 98", function()
                h.Class.abilities.spender_c.funcs.now = nil
                begin(95)
                ctl.now = 4.9
                ctl.Fire("PLAYER_SWING", 3.6, 0) -- 95 -> 100 in the game
                drain(4.95)
                cast(fs.SPENDER_C, 5) -- 100 - 10 = 90
                ctl.now = 5.05
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- 80% of 10 back: 98
                drain(5.1)
                local r = wound()
                assert.is_true(r.lo <= 98 + 1e-9, "lo " .. r.lo .. " over the truth 98")
                assert.is_true(r.lo >= 98 - 1e-9, "lo " .. r.lo .. " short of 98")
                assert.is_true(r.hi >= 98 - 1e-9, "hi " .. r.hi .. " under the truth 98")
            end)

            -- (ARMS-111 round 4) the provider's path: the capping swing assumed (c = 5), its confirmation (c = 7) after
            -- the spend lifts the floor to the top plus our net since the swing at most (90)
            it("a capping swing assumed, a cast, its confirmation after: the floor stays under the truth", function()
                h.Class.abilities.spender_c.funcs.now = nil
                begin(95, nil, nil, false)
                ctl.now = 4.9
                ctl.Fire("PLAYER_SWING", 3.6, 0) -- its 9 rage: 95 -> 100 in the game
                I.Sources.Stage(VS.Obs.Swing, 4.9, 1, 6, 5) -- a provider's HIT: record 6, assumed
                drain(4.95)
                cast(fs.SPENDER_C, 5) -- 100 - 10 = 90
                I.Sources.Stage(VS.Obs.Swing, 4.9, 1, 6, 7) -- its row confirms it after the cast
                drain(5.4)
                local r = rage(5.5)
                assert.is_true(r.lo <= 90 + 1e-9, "lo " .. r.lo .. " over the truth 90")
                assert.is_true(r.est <= 90 + 1e-9, "est " .. r.est .. " over the truth 90")
                assert.is_true(r.hi >= 90 - 1e-9, "hi " .. r.hi .. " under the truth 90")
            end)

            -- (ARMS-111 round 4) the same cast with a `now` gain (5) the avoid takes back (I.Unrefund): the game never
            -- gave it, and the net since the swing never counted it, so taking it back leaves that net alone: 98 again
            it(
                "a swing that capped the pool before an avoided gaining cast, its wound after: the floor reaches 98",
                function()
                    h.Class.abilities.spender_c.funcs.now = function()
                        gain(5, "rage") -- luacheck: ignore 113 (the `now` context's verb)
                    end
                    begin(95)
                    ctl.now = 4.9
                    ctl.Fire("PLAYER_SWING", 3.6, 0) -- 95 -> 100 in the game
                    drain(4.95)
                    cast(fs.SPENDER_C, 5) -- 100 - 10 = 90; its gain needs the landing
                    ctl.now = 5.05
                    ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- 80% of 10 back, no gain: 98
                    drain(5.1)
                    local r = wound()
                    assert.is_true(r.lo <= 98 + 1e-9, "lo " .. r.lo .. " over the truth 98")
                    assert.is_true(r.lo >= 98 - 1e-9, "lo " .. r.lo .. " short of 98")
                    assert.is_true(r.est >= 98 - 1e-9, "est " .. r.est .. " short of 98")
                    assert.is_true(r.hi >= 98 - 1e-9, "hi " .. r.hi .. " under the truth 98")
                end
            )

            -- (L2310 REFUND-FOLD-DATE) an avoided cast before the capping swing: the game refunded it at the cast, so
            -- it was in the pool the swing capped; its undo folds after the swing, but the swing's top counts it at
            -- the cast's time (none since the swing): 99 - 10 + 8 = 97, the swing caps 100, a spend 90
            it(
                "an avoided cast before a capping swing, its undo folded after: the floor stays under the truth",
                function()
                    h.Class.abilities.spender_c.funcs.now = nil
                    begin(99)
                    cast(fs.SPENDER_C, 4.8) -- 99 - 10 = 89; dodged: 8 back at the cast, 97
                    ctl.now = 4.9
                    ctl.Fire("PLAYER_SWING", 3.6, 0) -- 97 + 9 -> 100 in the game, 6 wasted
                    ctl.now = 4.97
                    ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- X's avoid row
                    cast(fs.SPENDER_A, 5) -- 100 - 10 = 90
                    local r = wound()
                    assert.is_true(r.lo <= 90 + 1e-9, "lo " .. r.lo .. " over the truth 90")
                    assert.is_true(r.est <= 90 + 1e-9, "est " .. r.est .. " over the truth 90")
                    assert.is_true(r.hi >= 90 - 1e-9, "hi " .. r.hi .. " under the truth 90")
                end
            )

            -- (L2311 REFUND-CAP-ORDER) the same miss with no row: the CDM verdict's refund folds after the swing's
            -- capped step (its wound), which already holds it (the swing capped the refunded pool): lo stays at 90. A
            -- pool far under the top (40: 38, 47, 37) takes the whole refund: the floor reaches 37 - 0.9
            for _, pool in ipairs({ 99, 40 }) do
                it("a missed cast before a swing, its verdict after the wound: pool " .. pool, function()
                    h.Class.abilities.spender_c.funcs.now = function()
                        applyDebuff("target", "spender_c", 15) -- luacheck: ignore 113 (the `now` context's verb)
                    end
                    local truth = pool == 99 and 90 or 37
                    begin(pool)
                    cast(fs.SPENDER_C, 4.8) -- missed, no row: 8 back at the cast
                    ctl.now = 4.9
                    ctl.Fire("PLAYER_SWING", 3.6, 0) -- 9 more (97 -> 100 in the game, 6 wasted; or 38 -> 47)
                    cast(fs.SPENDER_A, 5) -- 10 off
                    wound()
                    for t = 5.5, 6.9, 0.2 do
                        drain(t)
                    end
                    assert.are.equal(1, I.auraVerdict.refunds[I.AURA_UNIT + I.auras.bySpell[fs.SPENDER_C]])
                    local r = rage(7)
                    assert.is_true(r.lo <= truth + 1e-9, "lo " .. r.lo .. " over the truth " .. truth)
                    assert.is_true(r.lo >= truth - 0.9 - 1e-9, "lo " .. r.lo .. " short of " .. truth - 0.9)
                    assert.is_true(r.est <= truth + 1e-9, "est " .. r.est .. " over the truth " .. truth)
                    assert.is_true(r.est >= truth - 1e-9, "est " .. r.est .. " short of " .. truth)
                    assert.is_true(r.hi >= truth - 1e-9, "hi " .. r.hi .. " under the truth " .. truth)
                end)
            end

            -- FURY-111 round 2 (L2301): a cast that clamps the pool to a ceiling (25) says so (capResource): a swing
            -- from before it whose wound lands after lifts the floor and the estimate to the ceiling plus our net since
            -- the clamp at most; a swing after it pays its step, and a pool under the ceiling keeps the swing's step
            describe("a cast that clamps the pool to a ceiling (capResource)", function()
                before_each(function()
                    register("clamp_test", { id = 2693, startsCombat = false, now = clampTo(25) })
                    h.Class.abilities.spender_c.funcs.now = nil
                end)

                it("a swing before the clamp, its wound after: the floor stays at the ceiling", function()
                    begin(40, nil, nil, false)
                    ctl.now = 4.9
                    ctl.Fire("PLAYER_SWING", 3.6, 0) -- its 9 rage: 40 -> 49 in the game
                    drain(4.95)
                    cast(2693, 5) -- the truth min(49, 25) = 25
                    assert.are.equal(25, rage(5.04).lo)
                    local r = wound()
                    assert.is_true(r.lo <= 25 + 1e-9, "lo " .. r.lo .. " over the truth 25")
                    assert.is_true(r.est <= 25 + 1e-9, "est " .. r.est .. " over the truth 25")
                    assert.is_true(r.hi >= 25 - 1e-9, "hi " .. r.hi .. " under the truth 25")
                end)

                it(
                    "a swing before the clamp, a spend and its refund after, its wound after: the floor reaches 23",
                    function()
                        begin(40)
                        ctl.now = 4.9
                        ctl.Fire("PLAYER_SWING", 3.6, 0) -- 40 -> 49
                        drain(4.95)
                        cast(2693, 5) -- 25
                        cast(fs.SPENDER_C, 5.05) -- 25 - 10 = 15
                        ctl.now = 5.1
                        ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- 80% of 10 back: 23
                        drain(5.15)
                        local r = wound()
                        assert.is_true(r.lo <= 23 + 1e-9, "lo " .. r.lo .. " over the truth 23")
                        assert.is_true(r.lo >= 23 - 1e-9, "lo " .. r.lo .. " short of 23")
                        assert.is_true(r.hi >= 23 - 1e-9, "hi " .. r.hi .. " under the truth 23")
                    end
                )

                it("a swing after the clamp pays its whole step (25 + 9)", function()
                    begin(40, nil, nil, false)
                    cast(2693, 5)
                    ctl.now = 5.1
                    ctl.Fire("PLAYER_SWING", 3.6, 0)
                    ctl.now = 5.574 -- its wound (lag 0.474)
                    ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 100, 1)
                    drain(5.6)
                    local r = rage(5.7)
                    assert.are.equal(34, r.est)
                    assert.is_true(math.abs(r.lo - 33.1) < 1e-9, "lo " .. r.lo) -- the floor's step (8.1), uncut
                end)

                it("a pool under the ceiling keeps the step of a swing before the clamp (15 + 9)", function()
                    begin(15, nil, nil, false)
                    ctl.now = 4.9
                    ctl.Fire("PLAYER_SWING", 3.6, 0) -- 15 -> 24, under the ceiling: the clamp takes nothing
                    drain(4.95)
                    cast(2693, 5)
                    local r = wound()
                    assert.are.equal(24, r.est)
                    assert.is_true(math.abs(r.lo - 23.1) < 1e-9, "lo " .. r.lo) -- the floor's step (8.1), uncut
                end)
            end)

            -- review of swing-avoid-fix, Minor 5: the mark compares the swing's own time, not "a cast emptied it"
            it("a swing after a cast whose `now` emptied the pool still pays its step (0 + 9)", function()
                rest(true, false)
                cast(fs.SPENDER_C, 5)
                assert.are.equal(0, rage(5.04).est)
                ctl.now = 5.1
                ctl.Fire("PLAYER_SWING", 3.6, 0)
                ctl.now = 5.574 -- its wound (lag 0.474)
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 100, 1)
                drain(5.6)
                assert.are.equal(9, rage(5.7).est)
            end)

            it(
                "a provider's swing before the emptying cast, assumed then confirmed after it: nothing on top",
                function()
                    rest(true, false)
                    I.Sources.Stage(VS.Obs.Swing, 4.9, 1, 6, 5) -- a provider's HIT: record 6, assumed (est and hi)
                    drain(4.95)
                    cast(fs.SPENDER_C, 5)
                    assert.are.equal(0, rage(5.04).est)
                    I.Sources.Stage(VS.Obs.Swing, 4.9, 1, 6, 7) -- its row confirms it after the cast
                    drain(5.4)
                    local r = rage(5.5)
                    assert.are.same({ 0, 0, 0 }, { r.lo, r.est, r.hi })
                end
            )

            it(
                "an avoided cast that emptied the pool: the swing before it pays on the give-back (40 - 10 + 9)",
                function()
                    swingThenRest()
                    outcome(5.05, "DODGE")
                    assert.are.equal(30, rage(5.1).est)
                    assert.are.equal(39, wound().est)
                end
            )

            -- review I1: poll 2 re-asks every tracked spender each drain, so a standing usable answer (the live case)
            -- lifts lo and est to its rung right after the cast zeroes them
            for _, field in ipairs({ true, false }) do
                it("a standing usable answer from the poll alone, field " .. tostring(field), function()
                    rest(field, false)
                    ctl.usable[fs.SPENDER_B] = { true, false } -- usable before the cast; never an event
                    drain(4.9)
                    cast(fs.SPENDER_C, 5)
                    drain(5.03)
                    assert.are.same({ 15, 15 }, { rage(5.03).lo, rage(5.03).est }) -- the rung
                    outcome(5.05, "DODGE")
                    local r = rage(5.1)
                    ctl.usable[fs.SPENDER_B] = nil
                    assert.are.equal(1, I.avoidsRun)
                    assert.are.same(field and { 30, 30 } or { 15, 15 }, { r.lo, r.est })
                end)
            end

            it(
                "a short answer between the cast and its avoid: the give-back stays under its top (review M4)",
                function()
                    register("big_test", { id = 2688, spend = 35, spendType = "rage" })
                    rest(true, false)
                    cast(fs.SPENDER_C, 5)
                    ctl.usable[2688] = { false, true } -- 35 is short: the truth is 30
                    ctl.Fire("SPELL_UPDATE_USABLE")
                    drain(5.03)
                    ctl.usable[2688] = nil
                    assert.is_true(I.res.sinceShort[I.res.slotOf[fs.RAGE]] < 35) -- the short answer's top, heard
                    outcome(5.05, "DODGE")
                    local r = rage(5.1)
                    assert.are.equal(1, I.avoidsRun)
                    assert.are.same({ 30, 30 }, { r.lo, r.est })
                    assert.is_true(r.hi >= 30 - 1e-9 and r.hi < 35, ("hi %.2f, truth 30, short at 35"):format(r.hi))
                end
            )

            it("a swing's crossing after the give-back is no gain of ours (review M3)", function()
                register("big_test", { id = 2688, spend = 35, spendType = "rage" })
                rest(true, false)
                local s = I.res.slotOf[fs.RAGE]
                cast(fs.SPENDER_C, 5)
                ctl.usable[fs.SPENDER_B] = { true, false } -- the rung: at least 15
                ctl.Fire("SPELL_UPDATE_USABLE")
                drain(5.02)
                ctl.usable[fs.SPENDER_B] = nil
                -- 35 is short (the truth 30), and stays so: the poll re-asks it every drain, the avoid's included, so
                -- the short's gain mark (Resources.lua shortGain) already holds the give-back when the swing crosses
                ctl.usable[2688] = { false, true }
                ctl.Fire("SPELL_UPDATE_USABLE")
                drain(5.03)
                outcome(5.05, "DODGE")
                assert.are.same({ 30, 30 }, { rage(5.1).lo, rage(5.1).est })
                ctl.now = 5.5
                ctl.Fire("PLAYER_SWING", 3.6, 0) -- a swing's rage: past 35
                drain(5.55)
                ctl.usable[2688] = { true, false }
                ctl.Fire("SPELL_UPDATE_USABLE")
                drain(5.6)
                ctl.usable[2688] = nil
                assert.is_true(I.res.crossT[s] < 5.5, "the swing's crossing read as our own gain")
                assert.is_true(I.res.pinValid[s]) -- the swing's crossing, measured (Resources.lua pin)
            end)

            -- the avoid and the swing's crossing in one drain (no re-ask of the short between): the give-back must
            -- count in the slot's gain (R.gain) as what est took, not the whole take, or the crossing reads as ours
            it("a swing's crossing in the avoid's own drain is no gain of ours either (review M3)", function()
                register("big_test", { id = 2688, spend = 35, spendType = "rage" })
                rest(true, false)
                local s = I.res.slotOf[fs.RAGE]
                cast(fs.SPENDER_C, 5)
                ctl.usable[fs.SPENDER_B] = { true, false } -- the rung: at least 15
                ctl.Fire("SPELL_UPDATE_USABLE")
                drain(5.02)
                ctl.usable[fs.SPENDER_B] = nil
                ctl.usable[2688] = { false, true } -- 35 is short (the truth 30)
                ctl.Fire("SPELL_UPDATE_USABLE")
                drain(5.03)
                ctl.now = 5.04
                ctl.Fire("PLAYER_SWING", 3.6, 0) -- a swing's rage: past 35
                ctl.now = 5.05
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                ctl.usable[2688] = { true, false }
                ctl.Fire("SPELL_UPDATE_USABLE")
                ctl.Tick(5.06)
                VS.Drain(5.07)
                ctl.usable[2688] = nil
                local r = rage(5.1)
                assert.are.equal(1, I.avoidsRun)
                assert.is_true(I.res.crossT[s] < 5, "the swing's crossing read as our own gain")
                assert.is_true(I.res.pinValid[s]) -- the swing's crossing, measured (Resources.lua pin)
                assert.is_true(r.lo >= 35 - 1e-9 and r.hi > 35, ("lo %.2f hi %.2f, truth 39"):format(r.lo, r.hi))
            end)

            it("a spend from the slot between the cast and its avoid: no floor above the truth", function()
                rest(true, false)
                local s = I.res.slotOf[fs.RAGE]
                cast(fs.SPENDER_C, 5)
                ctl.usable[fs.SPENDER_B] = { true, false } -- the rung: at least 15
                ctl.Fire("SPELL_UPDATE_USABLE")
                drain(5.03)
                ctl.usable[fs.SPENDER_B] = nil
                I.ResourceShift(s, -5, 5.04, VS.Obs.CastSuccess) -- a `now` verb's spend (a reaction's): the truth 25
                outcome(5.05, "DODGE")
                local r = rage(5.1)
                assert.are.equal(1, I.avoidsRun)
                assert.is_true(r.lo <= 25 and r.est <= 25, ("lo %.2f est %.2f, truth 25"):format(r.lo, r.est))
            end)

            it("a plain read between the cast and its avoid wins: the avoid gives back nothing on top of it", function()
                rest(true, false)
                cast(fs.SPENDER_C, 5)
                ctl.power[fs.RAGE] = 30 -- the server never spent the rest: the read shows it
                ctl.Fire("UNIT_POWER_FREQUENT", "player", "RAGE")
                drain(5.03)
                ctl.power[fs.RAGE] = nil
                assert.are.equal(30, rage(5.03).est)
                outcome(5.05, "DODGE")
                local r = rage(5.1)
                assert.are.equal(1, I.avoidsRun)
                assert.are.same({ 30, 30, 30 }, { r.lo, r.est, r.hi })
            end)

            it("a band: the floor and the top each get back what the `now` took from them", function()
                rest(true, false)
                local s = I.res.slotOf[fs.RAGE]
                I.res.lo0[s], I.res.est0[s], I.res.hi0[s] = 30, 40, 50 -- a secret pool between 30 and 50
                cast(fs.SPENDER_C, 5)
                outcome(5.05, "DODGE")
                local r = rage(5.1) -- the truth 20-40 (the pool less the cost)
                assert.are.same({ 20, 30, 40 }, { r.lo, r.est, r.hi })
            end)

            it("allocates nothing across 1000 avoided casts", function()
                rest(true, true)
                function h:ForceUpdate() end
                cleu:UnregisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
                local t = 50
                local bytes = alloc.bytes(function()
                    t = t + 1
                    ctl.now = t
                    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                    ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                    ctl.Tick(t + 0.01)
                    VS.Drain(t + 0.02)
                    ctl.Tick(t + 0.03)
                end, 1000)
                assert.are.equal(0, bytes)
                assert.is_true(I.avoidsRun >= 1000)
            end)
        end)
    end)
end)
