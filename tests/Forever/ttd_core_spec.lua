-- tests/Forever/ttd_core_spec.lua (lane B8, owner L1676): the core's time to die from LibTimeToDie, called directly
-- (owner "Hekili", the target by token), inside Engine/Sim/Targets.lua's existing functions; every caller unchanged.
-- A live estimate answers GetTTD, GetTimeToPct and fight_remains (GetGreatestTTD); every other state answers today's
-- unknown, 3600, priming too (nothing is kept through it). Tracked on the first query, released by Hekili.bandOff (the
-- bands' hidden switch) and at disable.
-- The library here is a double in the instance's LibStub (its own specs pin the real one).
local headless = require("Game.harness.headless")
local alloc = require("Game.State.helpers.alloc")
local ww = require("Forever.helpers.warrior_world")
local fake = require("Game.State.helpers.fake_api")

local MAJOR = "LibTimeToDie-1.0"

-- A LibTimeToDie double: one handle a token (the target's `lib.h`; a plate's `lib.plates[token]`, priming until the test
-- sets it: X5's plate join), its answer and life id set by the test; counts Track and Release, records hints.
local function double()
    local lib = { tracks = 0, released = 0, hints = {}, plates = {} }
    local H = {}
    H.__index = H
    function H:Get()
        return self.est, self.lo, self.hi, self.state, self.reason, self.id
    end
    function H:Release()
        lib.released = lib.released + 1
        self.released = true
    end
    local h = setmetatable({ state = "priming" }, H)
    function lib:Track(owner, token)
        lib.tracks, lib.owner, lib.token = lib.tracks + 1, owner, token
        if lib.refuse then
            return nil, "pool-limit"
        end
        if token == "target" then
            return h
        end
        local p = setmetatable({ state = "priming" }, H)
        lib.plates[token] = p
        return p
    end
    function lib:HintBelow(owner, pct, factor)
        lib.hints[#lib.hints + 1] = { "below", owner, pct, factor }
        return true
    end
    lib.h = h
    return lib
end

local function install(H, lib)
    local stub = rawget(H.env, "LibStub")
    stub.libs[MAJOR], stub.minors[MAJOR] = lib, 2
end

describe("time to die from LibTimeToDie (lane B8)", function()
    local H, hk, lib

    before_each(function()
        H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        hk = H.Hekili
        H.ctl.exists.target = true
        lib = double()
    end)

    it("without the library every answer is today's unknown, 3600", function()
        assert.are.equal(3600, hk:GetTTD("target"))
        assert.are.equal(3600, hk:GetGreatestTTD())
        assert.are.equal(3600, hk:GetLowestTTD())
        assert.are.equal(3600, hk:GetTimeToPct("target", 35))
    end)

    -- L1703: the GUID tracker was never fed (removed); its getters keep the answers its empty table gave.
    it("the getters only the GUID tracker could answer keep their empty-tracker answers", function()
        H.ctl.exists.focus = true
        assert.are.same({ 3600, 3600 }, { hk:GetTTD("focus"), hk:GetTimeToPct("focus", 35) })
        assert.are.same({ 3600, 3600 }, { hk:GetDeathClockByGUID("Creature-0-1-2-3-4-5"), hk:GetGreatestTimeToPct(35) })
        assert.are.equal(0.35 * 3600, hk:GetTimeToPctByGUID("Creature-0-1-2-3-4-5", 35))
        assert.are.equal(0.2 * 3600, hk:GetTimeToPctByGUID(nil, 0.2))
        assert.are.same({ 0, 0 }, { hk:GetNumTTDsWithin(10), hk:GetNumTTDsBefore(10) })
        assert.are.equal(hk.State.active_enemies, hk:GetNumTTDsAfter(10))
        assert.are.same({ 0, 0 }, { hk:GetNumTargetsAboveHealthPct(20), hk:GetNumTargetsBelowHealthPct(20, true) })
        assert.are.equal(3600, hk:GetAddWaveTTD())
        assert.is_truthy(hk:GetTTDInfo():match("\ntargets:  none$"))
        H.ctl.exists.boss1 = true
        assert.are.equal(0, hk:GetAddWaveTTD()) -- a boss up: the empty table's 0
        hk:ExpireTTDs()
        rawset(hk.State.target, "is_dummy", true)
        assert.are.same({ 180, 180, 180, 180 }, {
            hk:GetTTD("focus"),
            hk:GetDeathClockByGUID("x"),
            hk:GetGreatestTTD(),
            hk:GetAddWaveTTD(),
        })
        assert.are.equal(3600, hk:GetTimeToPct("focus", 35))
        assert.are.equal(0, hk:GetNumTTDsWithin(10))
        assert.is_truthy(
            hk:GetTTDInfo():match("\ntargets:    Target TTDs overridden; target is a training dummy  none$")
        )
    end)

    it("tracks the target lazily, once, as owner Hekili", function()
        install(H, lib)
        assert.are.equal(0, lib.tracks)
        hk:GetTTD("target")
        hk:GetTTD("target")
        hk:GetGreatestTTD()
        assert.are.same({ 1, "Hekili", "target" }, { lib.tracks, lib.owner, lib.token })
    end)

    it("a live estimate answers GetTTD, GetGreatestTTD, GetLowestTTD and fight_remains", function()
        install(H, lib)
        lib.h.state, lib.h.est, lib.h.lo, lib.h.hi, lib.h.reason = "live", 12.5, 8, 20, "fit"
        assert.are.equal(12.5, hk:GetTTD("target"))
        assert.are.equal(12.5, hk:GetGreatestTTD())
        assert.are.equal(12.5, hk:GetLowestTTD())
        local st = hk.State
        st.reset()
        assert.are.equal(12.5, st.fight_remains)
        assert.are.equal(12.5, st.target.time_to_die)
    end)

    -- The future state (State.lua): target.time_to_die is real_ttd less offset + delay, floored at 1, real_ttd read once
    -- per reset (3600, unknown, is kept as it is); fight_remains, interpolated_fight_remains and the state-level
    -- time_to_die are longest_ttd less offset + delay, floored at 1, with no unknown case: an unknown 3600 counts down.
    it(
        "in the future state: the estimate less offset + delay, floored at 1; an unknown target time stays 3600",
        function()
            install(H, lib)
            lib.h.state, lib.h.est, lib.h.lo, lib.h.hi, lib.h.reason = "live", 20, 15, 25, "fit"
            local st = hk.State
            local function reads()
                return { st.target.time_to_die, st.fight_remains, st.interpolated_fight_remains, st.time_to_die }
            end
            st.reset()
            assert.are.same({ 0, 0 }, { st.offset, st.delay })
            assert.are.same({ 20, 20, 20, 20 }, reads())
            st.advance(3)
            st.delay = 0.5
            assert.are.same({ 3, 0.5 }, { st.offset, st.delay })
            assert.are.same({ 16.5, 16.5, 16.5, 16.5 }, reads())
            lib.h.est = 99 -- read once per reset: a new answer waits for the next
            assert.are.same({ 16.5, 16.5, 16.5, 16.5 }, reads())
            st.advance(30)
            assert.are.same({ 1, 1, 1, 1 }, reads())

            lib.h.state = "unknown"
            st.reset()
            assert.are.same({ 3600, 3600, 3600, 3600 }, reads())
            st.advance(3)
            st.delay = 0.5
            -- reported (vendor-libs-next), not changed: fight_remains and the state-level time_to_die count an unknown down
            assert.are.same({ 3600, 3596.5, 3596.5, 3596.5 }, reads())
            st.advance(30)
            assert.are.same({ 3600, 3567, 3567, 3567 }, reads())
        end
    )

    -- X2 (L1885 D5): the known terms read the raw values (longest_ttd, target.real_ttd): known only with a real
    -- estimate, never on today's unknown 3600 (library missing, any other library state) nor a dummy's fixed 180;
    -- unmoved by the look-ahead, which counts an unknown fight_remains down off 3600.
    it("X2: fight_remains_known and target.ttd_known read a live estimate only", function()
        local st = hk.State
        local function known()
            st.reset()
            return { st.fight_remains_known, st.target.ttd_known }
        end
        assert.are.same({ false, false }, known()) -- no library
        install(H, lib)
        lib.h.est = 9
        for _, s in ipairs({ "priming", "unknown", "gone", "unavailable", "paused" }) do
            lib.h.state = s
            assert.are.same({ false, false }, known(), s)
        end
        lib.h.state, lib.h.reason = "live", "seed" -- a seed answer reads unknown (owner L1742)
        assert.are.same({ false, false }, known())
        lib.h.reason = "fit"
        assert.are.same({ true, true }, known())
        st.advance(30) -- the look-ahead past the estimate: still the estimate's
        assert.are.same({ true, true }, { st.fight_remains_known, st.target.ttd_known })
        lib.h.state = "unknown"
        st.reset()
        st.advance(3) -- fight_remains counts 3600 down; the known term does not follow it
        assert.are.same({ false, false, 3597 }, { st.fight_remains_known, st.target.ttd_known, st.fight_remains })
        hk.bandOff = true
        assert.are.same({ false, false }, known())
        hk.bandOff = nil
        lib.h.state = "live"
        st.reset()
        rawset(st.target, "is_dummy", true) -- a dummy's 180 is an assumed number
        assert.are.equal(180, st.fight_remains)
        assert.are.same({ false, false }, { st.fight_remains_known, st.target.ttd_known })
    end)

    it("priming, unknown, gone, unavailable and paused answer 3600", function()
        install(H, lib)
        lib.h.est = 9
        for _, s in ipairs({ "priming", "unknown", "gone", "unavailable", "paused" }) do
            lib.h.state = s
            assert.are.equal(3600, hk:GetTTD("target"), s)
            assert.are.equal(3600, hk:GetGreatestTTD(), s)
            assert.are.equal(3600, hk:GetTimeToPct("target", 35), s)
        end
    end)

    -- vendor-libs: B8's 0.5 s keep is gone. LibTimeToDie answers priming only with no estimate, after a target change
    -- (a re-prime of the same unit keeps answering), and minor 4 then answers nothing before 1.5 s of the new target's
    -- loss: the keep bridged to no answer and showed the last target's time on this one.
    -- X5 (L1903 5) amends it: the one-second hold below needs the library to name the same life; with no life id
    -- nothing is kept.
    it(
        "priming after a live answer with no life id: fight_remains reads 3600 too, the last answer is not kept",
        function()
            install(H, lib)
            lib.h.state, lib.h.est = "live", 12
            assert.are.equal(12, hk:GetGreatestTTD())
            lib.h.state = "priming"
            H.ctl.now = H.ctl.now + 0.1
            assert.are.same({ 3600, 3600 }, { hk:GetGreatestTTD(), hk:GetLowestTTD() })
            local st = hk.State
            st.reset()
            assert.are.same({ 3600, 3600 }, { st.fight_remains, st.target.time_to_die })
        end
    )

    -- X5 (L1903 5): the 1 s hold, per enemy: while the library reports the same life (id) with its read missing
    -- (priming), the last death time is kept, counting down, for at most 1 s; never across unknown, a new life, bandOff.
    it("the 1 s hold: the same life priming keeps its death time, counting down, at most 1 s", function()
        install(H, lib)
        local now = H.ctl.now
        lib.h.state, lib.h.est, lib.h.id = "live", 12, 4
        assert.are.equal(12, hk:GetTTD("target"))
        lib.h.state, lib.h.est = "priming", nil
        H.ctl.now = now + 0.5
        assert.near(11.5, hk:GetTTD("target"), 1e-9)
        assert.near(11.5, hk:GetGreatestTTD(), 1e-9)
        H.ctl.now = now + 1.01
        assert.are.equal(3600, hk:GetTTD("target"), "past 1 s")
        local function after(state, id)
            H.ctl.now = H.ctl.now + 0.1
            lib.h.state, lib.h.est, lib.h.id = "live", 12, 4
            assert.are.equal(12, hk:GetTTD("target"))
            H.ctl.now = H.ctl.now + 0.1
            lib.h.state, lib.h.est, lib.h.id = state, nil, id
            return hk:GetTTD("target")
        end
        assert.near(11.9, after("priming", 4), 1e-9)
        assert.are.equal(3600, after("priming", 5), "a new life")
        assert.are.equal(3600, after("unknown", 4), "the library says the rate is wrong")
        assert.are.equal(3600, after("gone", 4))
        H.ctl.now = H.ctl.now + 0.1
        lib.h.state, lib.h.est, lib.h.id = "live", 12, 4
        hk:GetTTD("target")
        hk.bandOff = true
        hk:GetTTD("target")
        hk.bandOff = nil
        lib.h.state, lib.h.est = "priming", nil
        assert.are.equal(3600, hk:GetTTD("target"), "bandOff in between")
    end)

    it("a secret answer to the hostility test is never truth-tested: 3600", function()
        install(H, lib)
        lib.h.state, lib.h.est = "live", 9
        H.ctl.exists.target = fake.SECRET
        assert.are.equal(3600, hk:GetTTD("target"))
        H.ctl.exists.target, H.ctl.friendly.target = true, fake.SECRET
        assert.are.equal(3600, hk:GetTTD("target"))
    end)

    it("a refused track is asked again at most once a second", function()
        install(H, lib)
        lib.refuse = true
        for _ = 1, 1000 do
            assert.are.equal(3600, hk:GetTTD("target"))
        end
        assert.are.equal(1, lib.tracks)
        H.ctl.now = H.ctl.now + 0.75
        hk:GetGreatestTTD()
        assert.are.equal(1, lib.tracks)
        H.ctl.now = H.ctl.now + 0.25
        lib.refuse, lib.h.state, lib.h.est = nil, "live", 9
        assert.are.equal(9, hk:GetTTD("target"))
        assert.are.equal(2, lib.tracks)
    end)

    it("a friendly target answers 3600 (the existing hostility test)", function()
        install(H, lib)
        lib.h.state, lib.h.est = "live", 9
        H.ctl.friendly.target = true
        assert.are.equal(3600, hk:GetTTD("target"))
        assert.are.equal(3600, hk:GetTimeToPct("target", 35))
    end)

    it("time to a percent: est x (h - p) / h, h the facade's target health; 0 at or below it", function()
        install(H, lib)
        lib.h.state, lib.h.est = "live", 20
        -- the belief's target health with no band: full (100)
        assert.are.equal(13, hk:GetTimeToPct("target", 35))
        assert.are.equal(13, hk:GetTimeToPct("target", 0.35))
        assert.are.equal(0, hk:GetTimeToPct("target", 100))
    end)

    it("time to a percent below full health: scaled by the target health's band, 0 at 0 percent", function()
        H.ctl.guid.target = "Creature-1"
        assert.is_true(headless.cycle(H, H.ctl.now + 1))
        local I, Obs, t = H.ns.VirtualStateInternal, H.ns.VirtualState.Obs, H.ctl.now
        install(H, lib)
        lib.h.state, lib.h.est = "live", 20
        local function band(lo, hi)
            I.Sources.Direct(Obs.Band, t, -1, lo, hi)
            I.Fold(t)
        end
        band(0.30, 0.31) -- reads 30.5
        assert.is_true(math.abs(hk:GetTimeToPct("target", 20) - 20 * 10.5 / 30.5) < 1e-9) -- not 16, full health's
        assert.are.equal(0, hk:GetTimeToPct("target", 35))
        I.Sources.Direct(Obs.TargetGone, t, 1)
        I.Fold(t)
        assert.are.equal(0, hk:GetTimeToPct("target", 0)) -- health 0 and 0 percent: never 0 / 0
    end)

    it("Hekili.bandOff releases the track and answers 3600; off again tracks anew", function()
        install(H, lib)
        lib.h.state, lib.h.est = "live", 9
        assert.are.equal(9, hk:GetTTD("target"))
        hk.bandOff = true
        assert.are.equal(3600, hk:GetTTD("target"))
        assert.are.equal(3600, hk:GetGreatestTTD())
        assert.are.same({ 1, 1 }, { lib.tracks, lib.released })
        hk.bandOff = nil
        assert.are.equal(9, hk:GetTTD("target"))
        assert.are.same({ 2, 1 }, { lib.tracks, lib.released })
    end)

    it("disable releases the track", function()
        install(H, lib)
        hk:GetTTD("target")
        hk:OnDisable()
        assert.are.equal(1, lib.released)
    end)

    it("the snapshot's time to die line: state, reason, est/lo/hi (English only)", function()
        install(H, lib)
        assert.is_truthy(hk:GetTTDInfo():match("time to die: not tracked"))
        lib.h.state, lib.h.est, lib.h.lo, lib.h.hi, lib.h.reason = "live", 12.5, 8, 20, "fit"
        hk:GetTTD("target")
        local s = hk:GetTTDInfo()
        assert.is_truthy(s:match("live fit est 12%.5 lo 8 hi 20;"), s)
    end)

    -- L1736, owner's A (L1742), kept by vendor-libs on its fight runs: a live seed reads unknown everywhere.
    it("a live seed answers 3600 everywhere; every other live reason answers; the line says the reason", function()
        install(H, lib)
        lib.h.state, lib.h.est, lib.h.lo, lib.h.hi, lib.h.reason = "live", 3.5, 1.75, 10.5, "seed"
        assert.are.same(
            { 3600, 3600, 3600 },
            { hk:GetTTD("target"), hk:GetGreatestTTD(), hk:GetTimeToPct("target", 35) }
        )
        assert.is_truthy(hk:GetTTDInfo():match("time to die: live seed est 3%.5 lo 1%.75 hi 10%.5;"))
        for _, why in ipairs({ "prior", "fit", "stalled" }) do
            lib.h.state, lib.h.est, lib.h.lo, lib.h.hi, lib.h.reason = "live", 20, 10, 40, why
            assert.are.same(
                { 20, 20, 13 },
                { hk:GetTTD("target"), hk:GetGreatestTTD(), hk:GetTimeToPct("target", 35) },
                why
            )
            assert.is_truthy(hk:GetTTDInfo():match("time to die: live " .. why .. " est 20 lo 10 hi 40;"), why)
        end
    end)

    it("a debug snapshot carries the line", function()
        install(H, lib)
        lib.h.state, lib.h.est, lib.h.lo, lib.h.hi, lib.h.reason = "live", 12.5, 8, 20, "fit"
        hk:GetTTD("target")
        hk.GenerateProfile = function() -- it trips on a harness talent stub (output_spec)
            return "profile"
        end
        H.env.Screenshot = function() end
        hk.Engine.Snapshot()
        local snap = H.ns.snapshots[#H.ns.snapshots]
        assert.is_truthy(snap, "no snapshot stored")
        assert.is_truthy(snap.log:find("time to die: live fit est 12.5", 1, true))
    end)

    it("reads allocate nothing, live, through priming or refused", function()
        install(H, lib)
        lib.h.state, lib.h.est = "live", 9
        hk:GetTTD("target")
        hk:GetGreatestTTD()
        local function reads()
            -- hand-rolled, no warm-up: the first reads after each state change are what is measured
            collectgarbage("stop")
            local before = collectgarbage("count")
            for _ = 1, 1000 do
                hk:GetTTD("target")
                hk:GetGreatestTTD()
                hk:GetTimeToPct("target", 35)
            end
            local after = collectgarbage("count")
            collectgarbage("restart")
            assert.are.equal(before, after)
        end
        reads()
        lib.h.state = "priming"
        reads()
        hk.bandOff = true
        hk:GetTTD("target")
        hk.bandOff, lib.refuse = nil, true
        hk:GetTTD("target")
        reads()
    end)
end)

-- L1935 (a-ttd review I1): a strict `target.time_to_die<X` is rechecked 0.01 past x - X, where it first holds (as the
-- generic rule gives `fight_remains<X`); `<=` a hair (1e-7 s, L2374) past x - X.
describe("the time-to-die recheck (Scripts.lua)", function()
    it("L1935: a strict '<' lands 0.01 past the crossing, '<=' a hair past it, as fight_remains", function()
        local Sc = headless.new({ character = ww.character(), pack = ww.PACK }).Hekili.Scripts
        local function at(cond)
            local rs = assert(Sc:BuildRecheck(cond), cond)
            local env = { target = { time_to_die = 10 }, fight_remains = 10, safenum = tonumber }
            return setfenv(assert(loadstring("return " .. rs)), env)()
        end
        assert.is_true(math.abs(at("target.time_to_die<6") - 4.01) < 1e-9)
        assert.is_true(math.abs(at("fight_remains<6") - 4.01) < 1e-9)
        assert.is_true(math.abs(at("target.time_to_die<=6") - 4.0000001) < 1e-9)
        assert.is_true(math.abs(at("fight_remains<=6") - 4.0000001) < 1e-9)
        -- X2 review I1: a negated strict '<' is not captured with its `!(` (`(not x+0.01)-6` raised in Update)
        assert.is_false(at("!(target.time_to_die<6)"))
    end)

    -- WLK-120: a strict '<' on an expression of a time_to_ read (the generic rule) is padded too: at the equality it
    -- first holds just past now, and a time of 0 is dropped (State.lua recheckHelper), so the line's list was skipped
    it("a strict '<' on a time_to_ expression lands 0.01 past the equality, '<=' a hair past it", function()
        local Sc = headless.new({ character = ww.character(), pack = ww.PACK }).Hekili.Scripts
        local function at(cond)
            local rs = assert(Sc:BuildRecheck(cond), cond)
            return setfenv(assert(loadstring("return " .. rs)), { target = { time_to_die = 10 } })()
        end
        assert.is_true(math.abs(at("((target.time_to_die-5)/5)<1") - 0.01) < 1e-9)
        assert.is_true(math.abs(at("((target.time_to_die-5)/5)<=1") - 0.0000001) < 1e-9)
        assert.is_false(at("!(((target.time_to_die-5)/5)<1)")) -- a negated one is not padded (`not x + 0.01` raises)
    end)
end)

-- Upstream's meaning (owner decision 2026-11-22): fight_remains and longest_ttd are the LONGEST time to die among the
-- enemies. Only the target is tracked, so with more than one enemy the longest (and the shortest) is unknown; the
-- target's own time_to_die is its estimate at any count. The count is the real one, from plates (caster_range_spec's).
describe("time to die with more than one enemy (lane B8)", function()
    -- `secret`: the units' GUIDs are secret (the Map restriction), so plates are counted by token; `countsFirst` (X5
    -- H-MT3): every GetGreatestTTD / GetLowestTTD reads the swap counts first, as a cycle line does before fight_remains
    local function boot(secret, countsFirst)
        local new = fake.new
        fake.new = function(...) -- both plate CVars on, before the facade resolves GetCVar
            local api, ctl = new(...)
            api.GetCVar = function()
                return "1"
            end
            return api, ctl
        end
        local ok, H = pcall(headless.new, { character = ww.character(), pack = ww.PACK })
        fake.new = new
        assert(ok, H)
        assert.are.same({}, H.loadErrors)
        local ctl = H.ctl
        ctl.exists.target, ctl.inRange.target, ctl.level.target = true, true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        assert(headless.cycle(H, ctl.now + 0.2))
        if secret then
            ctl.guid.target = fake.SECRET
            ctl.unitIs.target = "nameplate1" -- a token plate is compared as ("target", plate)
        end
        ctl.guid.nameplate1, ctl.exists.nameplate1, ctl.unitIs.nameplate1 = ctl.guid.target, true, "target"
        ctl.distance.nameplate1, ctl.unitCombat.nameplate1 = 3, true
        H.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
        local lib = double()
        install(H, lib)
        lib.h.state, lib.h.est = "live", 5
        if countsFirst then
            local hk = H.Hekili
            for _, key in ipairs({ "GetGreatestTTD", "GetLowestTTD" }) do
                local f = hk[key]
                hk[key] = function(self)
                    self:GetNumTTDsBefore(6)
                    self:GetNumTTDsAfter(6)
                    return f(self)
                end
            end
        end
        return H
    end

    local function count(H, n)
        for i = 2, n do
            local unit = "nameplate" .. i
            H.ctl.guid[unit] = H.ctl.guid.target == fake.SECRET and fake.SECRET or "Creature-p" .. i
            H.ctl.exists[unit] = true
            H.ctl.distance[unit], H.ctl.unitCombat[unit] = 3, true
            H.Fire("NAME_PLATE_UNIT_ADDED", unit)
        end
        for i = math.max(2, n + 1), 3 do
            local unit = "nameplate" .. i
            if H.ctl.exists[unit] then
                H.Fire("NAME_PLATE_UNIT_REMOVED", unit)
                H.ctl.exists[unit] = false
            end
        end
        H.ctl.now = H.ctl.now + 0.2 -- past LibRangeCheck's cache
        return H.ns.getNumberTargets(true)
    end

    it("one enemy: fight_remains is the target's estimate", function()
        local H = boot()
        assert.are.equal(1, count(H, 1))
        local st = H.Hekili.State
        st.reset()
        assert.are.same({ 5, 5, 5 }, { st.fight_remains, st.longest_ttd, st.target.time_to_die })
    end)

    it("three enemies, the target dying in 5 s: fight_remains 3600, target.time_to_die 5", function()
        local H = boot()
        assert.are.equal(3, count(H, 3))
        assert.are.equal(3, count(H, 3)) -- held one update
        local st, hk = H.Hekili.State, H.Hekili
        st.reset()
        assert.are.same({ 3, 3600, 5 }, { st.active_enemies, st.fight_remains, st.target.time_to_die })
        -- (X5) the plates untracked (out of combat): the longest unknown (strict); the shortest skips them (L1903 1)
        assert.are.same({ 3600, 5, 5 }, { hk:GetGreatestTTD(), hk:GetLowestTTD(), hk:GetTTD("target") })
    end)

    -- X2: the translator's guarded long claims in a list: shown only while the time is known and above the claim
    it("X2: a guarded long-fight line shows only with a known time above its bound", function()
        local H = boot()
        assert.are.equal(1, count(H, 1))
        local lib = rawget(H.env, "LibStub").libs[MAJOR]
        local out = H.Hekili.Engine.Output.Primary
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        H.Fire("PLAYER_REGEN_DISABLED")
        H.Hekili.DB.profile.packs[ww.PACK].lists = {
            default = {
                {
                    enabled = true,
                    action = "defensive_stance",
                    use_off_gcd = 1,
                    criteria = "fight_remains_known&fight_remains>380",
                },
                { enabled = true, action = "battle_shout", criteria = "target.ttd_known&target.time_to_die>120" },
            },
        }
        H.Hekili:LoadScripts()
        H.Hekili:ReviewPacks()
        local function first(state, est)
            lib.h.state, lib.h.est = state, est
            H.ctl.now = H.ctl.now + 0.2
            assert(headless.cycle(H, H.ctl.now))
            assert.are.same({}, H.errors)
            return out.recs[1] and out.recs[1].actionName or "none"
        end
        assert.are.equal("defensive_stance", first("live", 400))
        assert.are.equal("battle_shout", first("live", 200))
        assert.are.equal("none", first("live", 100))
        assert.are.equal("none", first("priming", 400)) -- unknown: 3600 reads as no long fight
    end)

    -- X2 review I1: a custom line's negated strict '<' on a live estimate: its recheck reads, Update raises nothing
    it("L1935: !(target.time_to_die<6) in a list with a live estimate runs without error", function()
        local H = boot()
        assert.are.equal(1, count(H, 1))
        rawget(H.env, "LibStub").libs[MAJOR].h.est = 3
        local out = H.Hekili.Engine.Output.Primary
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        H.Fire("PLAYER_REGEN_DISABLED")
        H.Hekili.DB.profile.packs[ww.PACK].lists = {
            default = { { enabled = true, action = "battle_shout", criteria = "!(target.time_to_die<6)" } },
        }
        H.Hekili:LoadScripts()
        H.Hekili:ReviewPacks()
        H.ctl.now = H.ctl.now + 0.2
        assert(headless.cycle(H, H.ctl.now))
        assert.are.same({}, H.errors)
        assert.is_nil(out.recs[1] and out.recs[1].actionName) -- 3 s left: the line reads false
    end)

    -- X2 review M4: on a line checked for a target swap, target.time_to_die is the fight's (raid_event.adds.remains), so
    -- ttd_known answers as fight_remains_known; the one-enemy case pins the term's `active_enemies > 1` (in play a
    -- swap is never set up with one enemy: cycle_enemies is 1)
    it("X2: target.ttd_known on a cycling line reads the fight's known term", function()
        local H = boot()
        local st = H.Hekili.State
        local cycling = st.IsCycling
        local function known(n, cycle, longest)
            count(H, n)
            assert.are.equal(n, count(H, n))
            st.reset()
            st.longest_ttd = longest or st.longest_ttd
            st.IsCycling = cycle and function()
                return true
            end or cycling
            local r = st.target.ttd_known
            st.IsCycling = cycling
            return r
        end
        assert.are.same({ true, false }, { known(3, false), known(3, true) }) -- several: the fight's time unknown
        assert.are.same({ true, false }, { known(1, false), known(1, true) }) -- one: the guard term
        assert.is_true(known(3, true, 40)) -- several, the fight's time known (as X5 would read it)
    end)

    it("X2: three enemies: the fight's time unknown, the target's known", function()
        local H = boot()
        count(H, 3)
        assert.are.equal(3, count(H, 3))
        local st = H.Hekili.State
        st.reset()
        assert.are.same({ false, true }, { st.fight_remains_known, st.target.ttd_known })
    end)

    it("exactly two enemies: fight_remains 3600", function()
        local H = boot()
        count(H, 2)
        assert.are.equal(2, count(H, 2))
        assert.are.same({ 3600, 5 }, { H.Hekili:GetGreatestTTD(), H.Hekili:GetLowestTTD() }) -- (X5) as above
    end)

    -- X5 (H-MT2): while `several` holds one update after a fall to one (steps 8 and 10), the join reads the enemies
    -- counted now, the target alone: its estimate, not 3600 (a last add's death reads the join, then the target's,
    -- with no unknown poll between). The plates here are untracked (out of combat), so several reads 3600 (strict).
    it("a change of one or several is followed after it held one update; the count itself is not held", function()
        local H = boot()
        local counts, greatest = {}, {}
        for i, n in ipairs({ 1, 2, 1, 1, 2, 2, 3, 1, 2, 1, 1 }) do
            counts[i], greatest[i] = count(H, n), H.Hekili:GetGreatestTTD()
            assert.are.equal(5, H.Hekili:GetTTD("target"))
        end
        assert.are.same({ 1, 2, 1, 1, 2, 2, 3, 1, 2, 1, 1 }, counts)
        assert.are.same({ 5, 5, 5, 5, 5, 3600, 3600, 5, 3600, 5, 5 }, greatest)
    end)

    -- X5 (H-MT2, L1903 1 and 3): with several enemies in combat each counted plate (not the target's) is tracked on the
    -- join's first read; fight_remains is the longest of the target and the plates, 3600 while any counted one has no
    -- estimate (strict); the shortest skips the unknown ones; GetTTD answers a tracked plate's own time.
    local function fighting(H)
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
    end
    local function plate(lib, tok, state, est, id, why)
        local p = assert(lib.plates[tok], tok .. " tracked")
        p.state, p.est, p.id, p.reason = state, est, id, why or "fit"
    end

    it("X5: several in combat: the longest of the target and its plates, 3600 while one is unknown", function()
        local H = boot()
        fighting(H)
        count(H, 3)
        assert.are.equal(3, count(H, 3))
        local hk, st, lib = H.Hekili, H.Hekili.State, rawget(H.env, "LibStub").libs[MAJOR]
        assert.are.equal(3600, hk:GetGreatestTTD(), "both plates priming")
        assert.are.equal(5, hk:GetLowestTTD(), "the unknown ones skipped")
        assert.is_nil(lib.plates.nameplate1, "the target's plate: the target's own estimate")
        plate(lib, "nameplate2", "live", 20, 2)
        assert.are.equal(3600, hk:GetGreatestTTD(), "nameplate3 still priming")
        plate(lib, "nameplate3", "live", 30, 3)
        assert.are.same({ 30, 5, 20, 30, 5 }, {
            hk:GetGreatestTTD(),
            hk:GetLowestTTD(),
            hk:GetTTD("nameplate2"),
            hk:GetTTD("nameplate3"),
            hk:GetTTD("target"),
        })
        st.reset()
        assert.are.same({ 30, true, 5 }, { st.fight_remains, st.fight_remains_known, st.target.time_to_die })
        lib.h.est = 40 -- the target's own estimate is always in the maximum
        assert.are.equal(40, hk:GetGreatestTTD())
        lib.h.state = "priming" -- the counted target unknown: strict
        assert.are.same({ 3600, 20 }, { hk:GetGreatestTTD(), hk:GetLowestTTD() })
        assert.are.equal(3600, hk:GetTTD("nameplate4"), "an untracked token")
        assert.are.same({}, H.errors)
    end)

    it("X5: a counted plate a fact ends leaves the join at once: plainly dead, or its watch gone", function()
        local H = boot()
        fighting(H)
        count(H, 3)
        count(H, 3)
        local hk, lib = H.Hekili, rawget(H.env, "LibStub").libs[MAJOR]
        hk:GetGreatestTTD()
        plate(lib, "nameplate2", "live", 20, 2)
        plate(lib, "nameplate3", "live", 30, 3)
        assert.are.equal(30, hk:GetGreatestTTD())
        H.ctl.dead.nameplate3 = true -- no forced count since: the join reads the fact itself
        assert.are.equal(20, hk:GetGreatestTTD())
        H.ctl.dead.nameplate3 = nil
        lib.plates.nameplate3.state, lib.plates.nameplate3.est = "gone", nil
        assert.are.same({ 20, 5 }, { hk:GetGreatestTTD(), hk:GetLowestTTD() })
    end)

    it("X5: more counted plates than 4 slots, or a counted enemy with no plate: 3600", function()
        local H = boot()
        fighting(H)
        count(H, 6)
        assert.are.equal(6, count(H, 6))
        local hk, lib = H.Hekili, rawget(H.env, "LibStub").libs[MAJOR]
        hk:GetGreatestTTD()
        local n = 0
        for tok in pairs(lib.plates) do
            plate(lib, tok, "live", 20, 10)
            n = n + 1
        end
        assert.are.equal(4, n, "four slots tracked")
        assert.are.equal(3600, hk:GetGreatestTTD(), "five counted plates: one has no slot")
        for i = 4, 6 do
            H.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate" .. i)
            H.ctl.exists["nameplate" .. i] = false
        end
        count(H, 3)
        assert.are.equal(3, count(H, 3))
        -- (fix round) both plates slotted first: the one of 2-6 left out above (pairs order) takes a gone plate's slot
        hk:GetGreatestTTD()
        for tok, p in pairs(lib.plates) do
            p.state, p.est = "live", tok == "nameplate2" and 20 or 25
        end
        assert.are.equal(25, hk:GetGreatestTTD(), hk:GetTTDInfo())
        H.Hekili.Engine.settings.specs[ww.SPEC].damageOnScreen = false -- (default on: a plate is required)
        H.ns.updateTarget("Creature-nop", H.ctl.now, true) -- an enemy we hit that has no plate: no estimate
        assert.are.equal(4, count(H, 3))
        assert.are.equal(3600, hk:GetGreatestTTD())
    end)

    -- a target swap with every slot taken: the old target's plate takes the slot of the new target's (not counted as a
    -- plate any more), so fight_remains does not read unknown for the release delay
    it("X5: a swap with four plates tracked: the old target's plate takes the new target's slot", function()
        local H = boot()
        fighting(H)
        count(H, 5)
        assert.are.equal(5, count(H, 5))
        local hk, lib, ctl = H.Hekili, rawget(H.env, "LibStub").libs[MAJOR], H.ctl
        hk:GetGreatestTTD()
        for i = 2, 5 do
            plate(lib, "nameplate" .. i, "live", 10 + i, i)
        end
        assert.are.equal(15, hk:GetGreatestTTD())
        ctl.unitIs.nameplate1, ctl.unitIs.nameplate2 = nil, "target" -- swap to nameplate2's mob
        ctl.guid.target = ctl.guid.nameplate2
        H.Fire("PLAYER_TARGET_CHANGED")
        count(H, 5)
        assert.are.equal(5, count(H, 5))
        hk:GetGreatestTTD()
        assert.is_true(lib.plates.nameplate2.released, "the new target's slot freed")
        plate(lib, "nameplate1", "live", 30, 1)
        assert.are.equal(30, hk:GetGreatestTTD())
    end)

    -- (X5 H-MT3) each case twice: as built, and with the swap counts read before every join read (they walk the same
    -- members and slots): fight_remains, the Track and Release counts and the allocation figures identical
    for _, first in ipairs({ false, true }) do
        local tag = first and " (the swap counts read first)" or ""
        -- X5 fix round I1: a slot not counted this pass is taken at once only when its plate is now plainly the target (the
        -- swap above), gone or plainly dead; two plates flapping at the range edge wait for the 5 s release (no re-Track:
        -- a fresh Track primes again, and allocates)
        it("X5: two plates flapping in and out of range: no Track churn, no allocation per poll" .. tag, function()
            local H = boot(nil, first)
            fighting(H)
            count(H, 6)
            assert.are.equal(6, count(H, 6))
            local hk, lib, ctl = H.Hekili, rawget(H.env, "LibStub").libs[MAJOR], H.ctl
            local function pass()
                ctl.now = ctl.now + 0.2 -- past LibRangeCheck's cache
                return H.ns.getNumberTargets(true)
            end
            ctl.distance.nameplate6 = 20 -- 2-5 counted: four plates, every slot taken
            assert.are.equal(5, pass())
            hk:GetGreatestTTD()
            local tracks, released = lib.tracks, lib.released
            for k = 1, 20 do
                local out, inn =
                    k % 2 == 1 and "nameplate5" or "nameplate6", k % 2 == 1 and "nameplate6" or "nameplate5"
                ctl.distance[out], ctl.distance[inn] = 20, 3
                assert.are.equal(5, pass())
                -- hand-rolled, no warm-up: the first read after each flap's pass() is what is measured
                collectgarbage("stop")
                local before = collectgarbage("count")
                hk:GetGreatestTTD()
                hk:GetLowestTTD()
                local after = collectgarbage("count")
                collectgarbage("restart")
                assert.are.equal(before, after, "pass " .. k)
            end
            assert.are.same({ tracks, released }, { lib.tracks, lib.released })
        end)

        -- X5 fix round I1 (its residue): with the slots taken by four plates counted within 5 s, a fifth counted in turn
        -- with one of them has no slot: fight_remains reads 3600 until the release (the cap, L1903 3), never 3600 and the
        -- known time in turn; 5 s after the fifth was last counted the four tracked ones answer again
        it("X5: a fifth plate trading places with a tracked one: 3600 until the release, then known" .. tag, function()
            local H = boot(nil, first)
            fighting(H)
            count(H, 6)
            assert.are.equal(6, count(H, 6))
            local hk, lib, ctl = H.Hekili, rawget(H.env, "LibStub").libs[MAJOR], H.ctl
            local function pass()
                ctl.now = ctl.now + 0.2
                H.ns.getNumberTargets(true)
                return hk:GetGreatestTTD()
            end
            ctl.distance.nameplate6 = 20
            pass()
            for _, p in pairs(lib.plates) do
                p.state, p.est, p.id, p.reason = "live", 20, 9, "fit"
            end
            assert.are.equal(20, pass(), "four plates tracked and live")
            local trade = {}
            for k = 1, 10 do
                local out, inn =
                    k % 2 == 1 and "nameplate5" or "nameplate6", k % 2 == 1 and "nameplate6" or "nameplate5"
                ctl.distance[out], ctl.distance[inn] = 20, 3
                trade[k] = pass()
            end
            assert.are.same({ 3600, 3600, 3600, 3600, 3600, 3600, 3600, 3600, 3600, 3600 }, trade)
            ctl.distance.nameplate6 = 20 -- the fifth leaves (nameplate5 counted)
            local last = ctl.now
            while ctl.now < last + 4.5 do -- nameplate6 last counted 0.2 s before `last`
                assert.are.equal(3600, pass())
            end
            ctl.now = last + 5.5
            assert.are.equal(20, pass())
        end)

        -- X5 fix round 2 (N1): the slotless plate becoming the target (or gone, or plainly dead) ends the slotless rule at
        -- once; here the old target's plate takes a removed plate's slot and answers, so the join reads known
        it("X5: the slotless plate becoming the target clears the slotless rule" .. tag, function()
            local H = boot(nil, first)
            fighting(H)
            count(H, 5)
            assert.are.equal(5, count(H, 5))
            local hk, lib, ctl = H.Hekili, rawget(H.env, "LibStub").libs[MAJOR], H.ctl
            local function pass()
                ctl.now = ctl.now + 0.2
                H.ns.getNumberTargets(true)
                return hk:GetGreatestTTD()
            end
            hk:GetGreatestTTD()
            for _, p in pairs(lib.plates) do
                p.state, p.est, p.id, p.reason = "live", 20, 9, "fit"
            end
            assert.are.equal(20, pass(), "four plates tracked and live")
            ctl.guid.nameplate6, ctl.exists.nameplate6 = "Creature-p6", true
            ctl.distance.nameplate6, ctl.unitCombat.nameplate6 = 3, true
            H.Fire("NAME_PLATE_UNIT_ADDED", "nameplate6")
            ctl.distance.nameplate5 = 20 -- 2, 3, 4 and 6 counted: 6 finds no slot (5's kept for its release)
            assert.are.equal(3600, pass())
            ctl.unitIs.nameplate1, ctl.unitIs.nameplate6 = nil, "target" -- swap to nameplate6's mob
            ctl.guid.target = ctl.guid.nameplate6
            H.Fire("PLAYER_TARGET_CHANGED")
            H.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate5")
            ctl.exists.nameplate5 = false
            pass()
            local p1 = assert(lib.plates.nameplate1, "the old target's plate took nameplate5's slot")
            p1.state, p1.est, p1.id, p1.reason = "live", 30, 1, "fit"
            assert.are.equal(30, pass())
        end)

        -- X5 fix round I2: on a pass where the token count holds its fall (one update), the join keeps the last pass's
        -- members, so fight_remains does not contradict the held active_enemies (L1903 5: no X, other, X with no new fact)
        it(
            "X5: dungeon plates, one flapping at the range edge or idle/engaged (L671): fight_remains steady" .. tag,
            function()
                local H = boot(true, first)
                fighting(H)
                count(H, 2)
                assert.are.equal(2, count(H, 2))
                local hk, st, lib, ctl = H.Hekili, H.Hekili.State, rawget(H.env, "LibStub").libs[MAJOR], H.ctl
                hk:GetGreatestTTD()
                plate(lib, "nameplate2", "live", 20, 2)
                local function reads(flap)
                    local out = {}
                    for pass = 1, 8 do
                        flap(pass % 2 == 1)
                        H.ctl.now = H.ctl.now + 0.2
                        H.ns.getNumberTargets(true)
                        st.reset()
                        out[pass] = { st.active_enemies, st.fight_remains, st.fight_remains_known }
                    end
                    return out
                end
                local steady = {}
                for pass = 1, 8 do
                    steady[pass] = { 2, 20, true }
                end
                assert.are.same(
                    steady,
                    reads(function(away)
                        ctl.distance.nameplate2 = away and 20 or 3
                    end),
                    "range edge"
                )
                assert.are.same(
                    steady,
                    reads(function(idle)
                        ctl.unitCombat.nameplate2 = not idle
                    end),
                    "L671 idle/engaged"
                )
                ctl.dead.nameplate2 = true -- a kill: the held join drops it at once, no 3600 between
                H.ctl.now = H.ctl.now + 0.2
                assert.are.equal(2, H.ns.getNumberTargets(true), "the fall held one update")
                st.reset()
                assert.are.same({ 5, true }, { st.fight_remains, st.fight_remains_known })
            end
        )
    end

    -- X5 fix round I3: the 5 s release runs with one enemy too (a boss after its adds keeps no plate watch)
    it("X5: a fall to one enemy in combat: the plates' slots are released after 5 s", function()
        local H = boot()
        fighting(H)
        count(H, 3)
        assert.are.equal(3, count(H, 3))
        local hk, lib, ctl = H.Hekili, rawget(H.env, "LibStub").libs[MAJOR], H.ctl
        hk:GetGreatestTTD()
        assert.is_truthy(lib.plates.nameplate2 and lib.plates.nameplate3)
        local released, start = lib.released, ctl.now
        ctl.distance.nameplate2, ctl.distance.nameplate3 = 20, 20
        while ctl.now < start + 15 do
            H.ns.getNumberTargets(true)
            hk:GetGreatestTTD()
            hk:GetLowestTTD()
            if ctl.now < start + 4.8 then
                assert.are.equal(released, lib.released, "kept within 5 s")
            end
            ctl.now = ctl.now + 0.25
        end
        assert.are.equal(1, H.ns.getNumberTargets(true))
        assert.are.equal(released + 2, lib.released)
        assert.is_true(lib.plates.nameplate2.released and lib.plates.nameplate3.released)
    end)

    it("X5: no plate is tracked out of combat; combat's end releases them", function()
        local H = boot()
        count(H, 3)
        count(H, 3)
        local hk, lib = H.Hekili, rawget(H.env, "LibStub").libs[MAJOR]
        assert.are.equal(3600, hk:GetGreatestTTD())
        assert.is_nil(next(lib.plates), "out of combat: none")
        fighting(H)
        hk:GetGreatestTTD()
        assert.is_truthy(lib.plates.nameplate2 and lib.plates.nameplate3)
        local released = lib.released
        H.ctl.combat = false
        H.Fire("PLAYER_REGEN_ENABLED")
        assert.are.equal(released + 2, lib.released)
        assert.is_true(lib.plates.nameplate2.released and lib.plates.nameplate3.released)
    end)

    it("X5: library off or Hekili.bandOff: several reads 3600, no plate tracked, the slots released", function()
        local H = boot()
        local stub = rawget(H.env, "LibStub")
        local lib = stub.libs[MAJOR]
        stub.libs[MAJOR] = nil -- no library
        fighting(H)
        count(H, 3)
        count(H, 3)
        local hk = H.Hekili
        assert.are.same({ 3600, 3600, 3600 }, { hk:GetGreatestTTD(), hk:GetLowestTTD(), hk:GetTTD("nameplate2") })
        assert.are.same({}, H.errors)
        stub.libs[MAJOR] = lib
        hk:GetGreatestTTD()
        plate(lib, "nameplate2", "live", 20, 2)
        plate(lib, "nameplate3", "live", 30, 3)
        assert.are.equal(30, hk:GetGreatestTTD())
        local released = lib.released
        hk.bandOff = true
        assert.are.same({ 3600, 3600 }, { hk:GetGreatestTTD(), hk:GetTTD("nameplate2") })
        assert.are.equal(released + 3, lib.released, "the target's and both plates' tracks")
        local tracks = lib.tracks
        hk:GetGreatestTTD()
        assert.are.equal(tracks, lib.tracks, "nothing tracked while off")
    end)

    -- the target's seed rule (owner L1742) on each plate: a seed reads unknown until its life gave a non-seed answer
    it("X5: a plate's seed answer counts only after its life gave a real one", function()
        local H = boot()
        fighting(H)
        count(H, 2)
        count(H, 2)
        local hk, lib = H.Hekili, rawget(H.env, "LibStub").libs[MAJOR]
        hk:GetGreatestTTD()
        plate(lib, "nameplate2", "live", 12, 7, "seed")
        assert.are.same({ 3600, 3600 }, { hk:GetTTD("nameplate2"), hk:GetGreatestTTD() })
        plate(lib, "nameplate2", "live", 12, 7, "fit")
        assert.are.equal(12, hk:GetGreatestTTD())
        plate(lib, "nameplate2", "live", 11, 7, "seed")
        assert.are.equal(11, hk:GetGreatestTTD(), "the same life: its seed counts")
        plate(lib, "nameplate2", "live", 11, 8, "seed")
        assert.are.equal(3600, hk:GetGreatestTTD(), "a new life's seed")
    end)

    it("X5: a plate's 1 s hold (L1903 5): the same life priming keeps the join's maximum, then 3600", function()
        local H = boot()
        fighting(H)
        count(H, 2)
        count(H, 2)
        local hk, lib = H.Hekili, rawget(H.env, "LibStub").libs[MAJOR]
        hk:GetGreatestTTD()
        local now = H.ctl.now
        plate(lib, "nameplate2", "live", 20, 2)
        assert.are.equal(20, hk:GetGreatestTTD())
        plate(lib, "nameplate2", "priming", nil, 2)
        H.ctl.now = now + 0.5
        assert.near(19.5, hk:GetGreatestTTD(), 1e-9)
        H.ctl.now = now + 1.2
        assert.are.equal(3600, hk:GetGreatestTTD())
    end)

    it("X5: the join's reads allocate nothing, three plates live", function()
        local H = boot()
        fighting(H)
        count(H, 4)
        count(H, 4)
        local hk, lib = H.Hekili, rawget(H.env, "LibStub").libs[MAJOR]
        hk:GetGreatestTTD()
        for tok in pairs(lib.plates) do
            plate(lib, tok, "live", 20, 9)
        end
        assert.are.equal(20, hk:GetGreatestTTD())
        assert.are.equal(
            0,
            alloc.bytes(function()
                hk:GetGreatestTTD()
                hk:GetLowestTTD()
                hk:GetTTD("nameplate3")
            end, 1000)
        )
    end)

    -- X5 H-MT3 (L1903 4): GetNumTTDsBefore(x) counts the join's members with a live estimate at most x (one a fact
    -- ended: as 0); GetNumTTDsAfter(x) is the rest of active_enemies (known over x, unknown, beyond the members).
    -- Today's 0 and active_enemies with one enemy, without the library and on Hekili.bandOff.
    local function counts(H, x)
        H.Hekili.State.reset()
        return { H.Hekili:GetNumTTDsBefore(x), H.Hekili:GetNumTTDsAfter(x) }
    end
    -- the swap count's own reader (State.lua cycle_enemies): the unheld count less Before(6 + delay + offset)
    local function swaps(H)
        H.Hekili.Engine.settings.specs[ww.SPEC].cycle = true
        H.Hekili.State.reset()
        return H.Hekili.State.cycle_enemies
    end

    it("X5 H-MT3: one enemy, no library or Hekili.bandOff: today's counts", function()
        local H = boot()
        local stub = rawget(H.env, "LibStub")
        local lib = stub.libs[MAJOR]
        stub.libs[MAJOR] = nil -- no library
        fighting(H)
        count(H, 3)
        assert.are.equal(3, count(H, 3))
        assert.are.same({ 0, 3 }, counts(H, 10))
        H.ctl.dead.nameplate3 = true -- a fact, but no library: today's
        assert.are.same({ 0, 3 }, counts(H, 10))
        H.ctl.dead.nameplate3 = nil
        stub.libs[MAJOR] = lib
        H.Hekili:GetGreatestTTD()
        plate(lib, "nameplate2", "live", 20, 2)
        plate(lib, "nameplate3", "live", 3, 3)
        assert.are.same({ 2, 1 }, counts(H, 10), "the target's 5 and nameplate3's 3")
        H.Hekili.bandOff = true
        assert.are.same({ 0, 3 }, counts(H, 10))
        H.Hekili.bandOff = nil
        count(H, 1)
        assert.are.equal(1, count(H, 1))
        assert.are.same({ 0, 1 }, counts(H, 10), "one enemy: the target's 5 is not counted")
        assert.are.equal(1, swaps(H))
        assert.are.same({}, H.errors)
    end)

    it(
        "X5 H-MT3: Before counts known members at most x; unknown, priming past the hold and seeds stay After",
        function()
            local H = boot()
            fighting(H)
            count(H, 4)
            assert.are.equal(4, count(H, 4))
            local lib, ctl = rawget(H.env, "LibStub").libs[MAJOR], H.ctl
            assert.are.same({ 1, 3 }, counts(H, 10), "the target's 5; the plates priming (tracked by the count itself)")
            plate(lib, "nameplate2", "live", 20, 2)
            plate(lib, "nameplate4", "live", 8, 4) -- nameplate3 stays priming
            assert.are.same({ 0, 4 }, counts(H, 4))
            assert.are.same({ 1, 3 }, counts(H, 5), "a tie counts Before (upstream's Within)")
            assert.are.same({ 2, 2 }, counts(H, 10))
            assert.are.same({ 3, 1 }, counts(H, 30), "nameplate3 unknown: After at any x")
            assert.are.equal(3600, H.Hekili:GetGreatestTTD(), "fight_remains strict meanwhile")
            plate(lib, "nameplate4", "live", 8, 5, "seed") -- a new life's seed: unknown
            assert.are.same({ 1, 3 }, counts(H, 10))
            plate(lib, "nameplate4", "live", 8, 4)
            assert.are.same({ 2, 2 }, counts(H, 10))
            local now = ctl.now
            plate(lib, "nameplate4", "priming", nil, 4) -- the same life's read missing: the 1 s hold, counting down
            ctl.now = now + 0.5
            assert.are.same({ 1, 3 }, counts(H, 7.4), "held 7.5")
            assert.are.same({ 2, 2 }, counts(H, 7.5))
            ctl.now = now + 1.2
            assert.are.same({ 1, 3 }, counts(H, 10), "past the hold: unknown")
            assert.are.same({}, H.errors)
        end
    )

    it("X5 H-MT3: a kill keeps the swap count steady (the dead counts Before until the count drops it)", function()
        local H = boot()
        fighting(H)
        count(H, 3)
        assert.are.equal(3, count(H, 3))
        local lib, ctl = rawget(H.env, "LibStub").libs[MAJOR], H.ctl
        lib.h.est = 30
        counts(H, 6)
        plate(lib, "nameplate2", "live", 20, 2)
        plate(lib, "nameplate3", "live", 3, 3)
        ctl.dead.target = true -- the target plainly dead: ended, Before (its 30 is over 6)
        assert.are.same({ 2, 1 }, counts(H, 6))
        ctl.dead.target = nil
        assert.are.same({ 0, 3 }, counts(H, 2))
        H.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate3") -- its plate gone, no forced count since: ended, Before
        assert.are.same({ 1, 2 }, counts(H, 2), "nameplate3's 3 is over 2")
        H.Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
        local seen = { swaps(H) }
        ctl.dead.nameplate3 = true -- no forced count since
        seen[2] = swaps(H)
        assert.are.same({ 1, 2 }, counts(H, 6))
        assert.are.equal(2, count(H, 3))
        seen[3] = swaps(H)
        assert.are.same({ 0, 2 }, counts(H, 6))
        assert.are.same({ 2, 2, 2 }, seen)
        lib.plates.nameplate2.state, lib.plates.nameplate2.est = "gone", nil -- its watch gone: ended, Before
        assert.are.same({ 1, 1 }, counts(H, 6))
        -- library on, nothing known, one plate plainly dead between passes: Before 1 (the design's choice, a fact)
        lib.h.state = "priming"
        lib.plates.nameplate2.state = "priming"
        ctl.dead.nameplate2 = true
        assert.are.same({ 1, 1 }, counts(H, 6))
    end)

    -- the token count holds a fall one update (active_enemies), the swap count reads the unheld count (L709): the
    -- counts read that pass's members, so neither a kill nor a range fall of a dying add is subtracted twice
    it("X5 H-MT3: dungeon plates, the held fall: the counts read the pass's own members", function()
        local H = boot(true)
        fighting(H)
        count(H, 3)
        assert.are.equal(3, count(H, 3))
        local lib, ctl = rawget(H.env, "LibStub").libs[MAJOR], H.ctl
        lib.h.est = 30
        counts(H, 6)
        plate(lib, "nameplate2", "live", 20, 2)
        plate(lib, "nameplate3", "live", 3, 3)
        assert.are.same({ 1, 2 }, counts(H, 6))
        assert.are.equal(2, swaps(H))
        ctl.dead.nameplate3 = true
        assert.are.equal(2, swaps(H))
        ctl.now = ctl.now + 0.2
        assert.are.equal(3, H.ns.getNumberTargets(true), "the fall held one update")
        assert.are.equal(2, swaps(H), "a kill")
        assert.are.same({ 0, 3 }, counts(H, 6))
        ctl.now = ctl.now + 0.2
        assert.are.equal(2, H.ns.getNumberTargets(true))
        assert.are.equal(2, swaps(H))
        -- a range fall of a live dying add, held one update
        ctl.dead.nameplate3 = nil
        ctl.now = ctl.now + 0.2
        assert.are.equal(3, H.ns.getNumberTargets(true))
        plate(lib, "nameplate3", "live", 3, 3)
        assert.are.equal(2, swaps(H))
        ctl.distance.nameplate3 = 20
        ctl.now = ctl.now + 0.2
        assert.are.equal(3, H.ns.getNumberTargets(true), "held")
        assert.are.equal(2, swaps(H), "a range fall")
    end)

    it("X5 H-MT3: more than 4 plates: the slotted known count, the slotless one After", function()
        local H = boot()
        fighting(H)
        count(H, 6)
        assert.are.equal(6, count(H, 6))
        local lib = rawget(H.env, "LibStub").libs[MAJOR]
        counts(H, 6)
        local n = 0
        for tok in pairs(lib.plates) do
            plate(lib, tok, "live", 3, 10)
            n = n + 1
        end
        assert.are.equal(4, n)
        assert.are.same({ 5, 1 }, counts(H, 6), "the target's 5 and four plates' 3")
        assert.are.equal(3600, H.Hekili:GetGreatestTTD())
    end)

    it(
        "X5 H-MT3: the counts track plates in combat on their own, out of combat none; reads allocate nothing",
        function()
            local H = boot()
            count(H, 3)
            count(H, 3)
            local hk, lib = H.Hekili, rawget(H.env, "LibStub").libs[MAJOR]
            assert.are.same({ 1, 2 }, counts(H, 6))
            assert.is_nil(next(lib.plates), "out of combat: none")
            fighting(H)
            assert.are.same({ 1, 2 }, counts(H, 6))
            assert.is_truthy(lib.plates.nameplate2 and lib.plates.nameplate3, "no join read: the count tracked them")
            plate(lib, "nameplate2", "live", 20, 2)
            plate(lib, "nameplate3", "live", 3, 3)
            assert.are.same({ 2, 1 }, counts(H, 6))
            local tracks = lib.tracks
            assert.are.equal(
                0,
                alloc.bytes(function()
                    hk:GetNumTTDsBefore(6)
                    hk:GetNumTTDsAfter(6)
                    hk:GetNumTTDsWithin(30)
                end, 1000)
            )
            assert.are.equal(tracks, lib.tracks)
        end
    )

    it("secret plates: a fall the count already held one update waits no second one", function()
        local H = boot(true)
        count(H, 2)
        assert.are.equal(2, count(H, 2))
        assert.are.equal(3600, H.Hekili:GetGreatestTTD())
        -- (X5) the count holds its fall one update; the join reads the enemies counted now (the target alone): its time
        assert.are.same({ 2, 5 }, { count(H, 1), H.Hekili:GetGreatestTTD() })
        assert.are.same({ 1, 5 }, { count(H, 1), H.Hekili:GetGreatestTTD() })
    end)

    it("the target's time read while several is not what priming keeps for one", function()
        local H = boot()
        count(H, 2)
        count(H, 2)
        assert.are.same({ 5, 3600 }, { H.Hekili:GetTTD("target"), H.Hekili:GetGreatestTTD() })
        count(H, 1)
        count(H, 1)
        rawget(H.env, "LibStub").libs[MAJOR].h.state = "priming"
        assert.are.equal(3600, H.Hekili:GetGreatestTTD())
    end)

    -- L1902 caveat (b) (Fable lane check): a cycle set up by a swap line that turns out unusable (a usable one reaches
    -- Core.lua's clear after its ready test, picked or not) must not leak into a later call_action_list line's condition
    -- (a call line checks its condition without reaching the cycle block), where target.time_to_die would read
    -- raid_event.adds.remains (fight_remains, 3600 with several) instead of the target's own estimate: the Warlocks'
    -- cooldowns gate after their multi-target DoT list. The control has no swap line before the call.
    it("a cycle left by an unpicked swap line does not reach a call line's target.time_to_die", function()
        local H = boot()
        count(H, 3)
        assert.are.equal(3, count(H, 3))
        H.Hekili.Engine.settings.specs[ww.SPEC].cycle = true
        H.Hekili.Class.abilities.execute.cycle = "rend" -- its swap keyed on a debuff the kit models (SetupCycle)
        local out = H.Hekili.Engine.Output.Primary
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        H.Fire("PLAYER_REGEN_DISABLED")
        local function first(swap)
            local default = {
                { enabled = true, action = "call_action_list", list_name = "cds", criteria = "target.time_to_die<10" },
                { enabled = true, action = "battle_shout" },
            }
            if swap then -- a swap line set up, then unusable (Execute above 20%): never picked, its cycle left set
                table.insert(default, 1, { enabled = true, action = "execute", other_target = 1 })
            end
            H.Hekili.DB.profile.packs[ww.PACK].lists = {
                default = default,
                cds = { { enabled = true, action = "defensive_stance", use_off_gcd = 1 } },
            }
            H.Hekili:LoadScripts()
            H.Hekili:ReviewPacks() -- the new lists active
            local st, cycled = H.Hekili.State, false
            local setup = st.SetupCycle
            st.SetupCycle = function(...) -- the swap line set a live cycle (the leak's precondition)
                setup(...)
                cycled = cycled or st.IsCycling(nil, true)
            end
            H.ctl.now = H.ctl.now + 0.2
            assert(headless.cycle(H, H.ctl.now))
            st.SetupCycle = setup
            assert.are.same({}, H.errors)
            assert.are.equal(swap, cycled)
            return out.recs[1] and out.recs[1].actionName
        end
        assert.are.equal("defensive_stance", first(false))
        assert.are.equal("defensive_stance", first(true))
    end)

    -- L1902 (CN24's fold dropped; Fable condition (ii)): the translator's comparison of the target's death with the
    -- fight's end reads the old fold's constants (false for `<`, `>`, `!=`; true for `<=`, `>=`, `=`) with one enemy,
    -- known or not, with several both unknown and with the library off, in the look-ahead too; only several with the
    -- target's estimate known compare (5 s against the unknown longest)
    it("the translated target's death against the fight's end: the fold's constants unless it is known", function()
        local apl = require("tools.wowsims.apl")
        local H = boot()
        local st, lib = H.Hekili.State, rawget(H.env, "LibStub").libs[MAJOR]
        local kit = { abilities = { x = { key = "x", id = 1, gcd = "spell" } }, auras = {}, talents = {} }
        local FOLD = { OpLt = false, OpGt = false, OpNe = false, OpLe = true, OpGe = true, OpEq = true }
        local function reads()
            local out = {}
            for op in pairs(FOLD) do
                local text = apl.translate({
                    priorityList = {
                        {
                            action = {
                                castSpell = { spellId = { spellId = 1 } },
                                condition = {
                                    cmp = { op = op, lhs = { timeUntilTargetDies = {} }, rhs = { remainingTime = {} } },
                                },
                            },
                        },
                    },
                }, apl.context(kit, {}))
                local f = assert(loadstring("return " .. H.Hekili.Scripts.SimToLua(text:match(",if=(.*)$"))))
                out[op] = setfenv(f, st)() and true or false
            end
            return out
        end
        local function world(n, state)
            count(H, n)
            assert.are.equal(n, count(H, n))
            lib.h.state = state
            st.reset()
            st.advance(3)
            st.delay = 0.5
            return reads()
        end
        assert.are.same(FOLD, world(1, "live"))
        assert.are.same(FOLD, world(1, "priming"))
        assert.are.same(FOLD, world(3, "priming"))
        H.Hekili.bandOff = true
        assert.are.same(FOLD, world(3, "live"))
        assert.are.same(FOLD, world(1, "live"))
        H.Hekili.bandOff = nil
        local several = world(3, "live")
        assert.are.same({ true, false, true }, { several.OpLt, several.OpGe, several.OpNe })
    end)
end)
