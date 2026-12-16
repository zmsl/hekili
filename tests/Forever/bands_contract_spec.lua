-- tests/Forever/bands_contract_spec.lua (LibHiddenValues integration design 5.4 item 1, lane B0): the real
-- LibHiddenValues on its own Testing/FakeClient.lua runs in one busted process beside Hekili's fake_api, the belief and
-- headless Hekili (the B0 spike). The shape the contract specs use:
--   1. dofile the FakeClient first: it installs its globals into the real _G (the library reads _G);
--   2. `api, ctl = fake_api.new()` and `ctl.LibStub = LibStub` (the FakeClient's): api.LibStub then answers the real
--      library, while fake_api's own libraries (LibRangeCheck-3.0) still come from its vendored LibStub;
--   3. the belief is loaded with fake_api's CreateFrame, GetTime and issecretvalue in _G for the load (as
--      tests/Game/State/providers_spec.lua does), so its event facade binds to fake_api, not to the FakeClient;
--   4. two clocks (fake_api's ctl.now, the FakeClient's 60 frames a second from 1000): the spec drives Fake.tick and
--      calls `sync()` (ctl.now = the library's GetTime) before every drain and every fake_api timer it lets run, or
--      the belief runs on a skewed clock;
--   5. Fake.restore() last, after any _G override of step 3 is put back.
-- In game the belief's api is the client's _G (Game/Events/EventFacade.lua `client`), so api.LibStub is the global
-- LibStub that the embed (packaged) or the standalone folder (OptionalDeps, development) loaded the library into.
local fake = require("Game.State.helpers.fake_api")
local load = require("Game.State.helpers.load")
local fs = require("Game.State.helpers.fake_spec")
local headless = require("Game.harness.headless")

local FAKE = "src/LibHiddenValues/Testing/FakeClient.lua"
local MAJOR = "LibHiddenValues-1.0"

describe("the band contract: LibHiddenValues on its FakeClient beside fake_api", function()
    local Fake, W, api, ctl, before, libTime

    before_each(function()
        before = {}
        for k in pairs(_G) do
            before[k] = true
        end
        Fake = dofile(FAKE)
        W = Fake.world
        libTime = rawget(_G, "GetTime") -- the FakeClient's clock
        api, ctl = fake.new()
        ctl.LibStub = LibStub
    end)

    local function sync() -- one clock: the library's
        ctl.now = libTime()
        return ctl.now
    end

    after_each(function()
        Fake.restore()
        local added = {}
        for k in pairs(_G) do
            if not before[k] then
                added[#added + 1] = tostring(k)
            end
        end
        assert.are.same({}, added) -- the FakeClient puts back every global it set
    end)

    it("api.LibStub answers the real library; fake_api's range library stays its own", function()
        local LHV = api.LibStub(MAJOR)
        assert.are.equal(LibStub(MAJOR), LHV)
        assert.are.equal(MAJOR, (LHV:GetVersion()))
        local lrc = api.LibStub("LibRangeCheck-3.0")
        assert.is_table(lrc)
        assert.is_nil(LibStub("LibRangeCheck-3.0", true)) -- not the FakeClient's LibStub
        assert.is_nil(api.LibStub("NoSuchLibrary-1.0", true))
        assert.has_error(function()
            api.LibStub("NoSuchLibrary-1.0")
        end)
    end)

    -- (integration design 3.4, lane B7) the compiler leaves out a resource whose priority compares it with more exact
    -- values than the library takes per source: the two caps are one number
    it("Hekili's APL point cap is the library's points per source", function()
        local ns = {}
        assert(loadfile("src/Hekili/Engine/Sim/AplThresholds.lua"))("Hekili", ns)
        local LHV = api.LibStub(MAJOR)
        assert.are.equal(LHV.POINTS_PER_SOURCE, ns.APL_POINT_CAP)
        assert.are.equal(LHV.POINTS_PER_SOURCE, select(5, LHV:GetPool()))
    end)

    it("a target health watch primes: unknown until login and priming, then the true 1% cell", function()
        local LHV = api.LibStub(MAJOR)
        W.unit.target = { health = 0.537 }
        local h = assert(LHV:Watch("HekiliBelief", { kind = "health", unit = "target", step = 1 }))
        assert.is_nil((h:Get()))
        assert.are.equal("pending", (h:State()))
        assert.is_true(Fake.login())
        Fake.tick(12) -- priming: 10 frames at least (the library's README, "Testing your addon")
        sync()
        local lo, hi, t, q = h:Get()
        assert.are.same({ 53, 54, LHV.BAND }, { lo, hi, q })
        assert.is_true(t <= ctl.now)
        assert.are.equal("live", (h:State()))
        assert.is_true(h:Latency() > 0)
        h:Release()
        assert.are.equal("released", (h:State()))
    end)

    it("the belief loads and starts on fake_api with the FakeClient installed", function()
        local saved = {}
        for k, v in pairs({ CreateFrame = api.CreateFrame, issecretvalue = api.issecretvalue, GetTime = api.GetTime }) do
            saved[k] = rawget(_G, k)
            _G[k] = v
        end
        local ns = load.module()
        for k, v in pairs(saved) do
            _G[k] = v
        end
        local VS, I = ns.VirtualState, ns.VirtualStateInternal
        I.Build(fs.def(fs.new(9)), sync())
        VS.Start(api)
        assert.are.equal(api, I.api)
        assert.are.equal(LibStub(MAJOR), I.api.LibStub(MAJOR, true))
        assert.is_true(api.frame.events.PLAYER_REGEN_ENABLED ~= nil) -- the belief's frame is fake_api's
        assert.is_true(Fake.login())
        VS.Drain(sync())
        assert.are.same({}, Fake.errors)
    end)

    it(
        "headless Hekili loads with no errors and no unexpected reads with the FakeClient installed; its belief's LibStub is the client's own",
        function()
            local H = headless.new()
            assert.are.same({}, H.loadErrors)
            assert.are.same({}, headless.unexpected(H, "load"))
            assert.are.same({}, headless.unexpected(H, "login"))
            local I = H.ns.VirtualStateInternal
            assert.are.equal(H.env, I.api)
            assert.are.equal(rawget(H.env, "LibStub"), I.api.LibStub)
            assert.is_nil(I.api.LibStub(MAJOR, true)) -- the guarded embed loads nothing headless
        end
    )
end)

-- Lane B1 (integration design 2.1-2.3, 5.1-5.3): the band source, Game/State/Sources/Bands.lua, on the real library.
-- The belief on fake_api (the shape above), its def: the fake spec's rage slot (1) and a mana slot (2); the channels
-- -1 target health, 0 player health, r a resource slot. Every Obs.Band the fold reaches is recorded as "ch lo hi"
-- (health in fractions 0-1, power in points; "ch -" unknown) by a spec-side applier: no family reads the kind yet.
describe("the band source on the real library (Game/State/Sources/Bands.lua)", function()
    local alloc = require("Game.State.helpers.alloc")
    local Fake, W, api, ctl, libTime, LHV, VS, I, def, seen, Facade
    local FRAME = 1 / 60
    local MANA = 2 -- the def's mana slot

    local function sync()
        ctl.now = libTime()
        return ctl.now
    end

    -- the belief built and started on fake_api (record = false: no spec-side applier, for the allocation case)
    local function boot(record)
        local saved = {}
        for k, v in pairs({ CreateFrame = api.CreateFrame, issecretvalue = api.issecretvalue, GetTime = api.GetTime }) do
            saved[k] = rawget(_G, k) or false
            _G[k] = v
        end
        local ns = load.module()
        for k, v in pairs(saved) do
            _G[k] = v or nil
        end
        VS, I, Facade = ns.VirtualState, ns.VirtualStateInternal, ns.Facade
        def = fs.def(fs.new(9))
        def.resources[MANA] = { key = "mana", type = 0, token = "MANA", max = 1000 }
        def.providers = { bands = true }
        seen = {}
        if record ~= false then
            I.On(assert(VS.Obs.Band), function(o)
                seen[#seen + 1] = o.b > o.c and (o.a .. " -") or (o.a .. " " .. o.b .. " " .. o.c)
            end)
        end
        VS.Start(api)
        I.Build(def, sync())
    end

    -- n frames, a drain after each; the observations of channel `ch` (nil: every channel) per drain ("" none), "|"
    local function frames(n, ch)
        local row = {}
        for i = 1, n do
            Fake.tick(1)
            local from = #seen + 1
            VS.Drain(sync())
            local got = {}
            for j = from, #seen do
                local c, rest = seen[j]:match("^(%-?%d+) (.*)$")
                if ch == nil then
                    got[#got + 1] = seen[j]
                elseif tonumber(c) == ch then
                    got[#got + 1] = rest
                end
            end
            row[i] = table.concat(got, ",")
        end
        return table.concat(row, "|")
    end

    local function live()
        assert.is_true(Fake.login())
        frames(14)
    end

    before_each(function()
        Fake = dofile(FAKE)
        W = Fake.world
        W.unit.target = { health = 0.637 }
        W.unit.player.health = 0.805
        W.unit.player.power[0], W.unit.player.max[0] = 0.45, 1000
        W.unit.player.power[1] = 0.3
        libTime = rawget(_G, "GetTime")
        api, ctl = fake.new()
        ctl.LibStub = LibStub
        LHV = LibStub(MAJOR)
    end)

    after_each(function()
        Fake.restore()
    end)

    it("primes: nothing before the first band, then the true band every drain, no false lowest band; Q8", function()
        boot()
        frames(3)
        assert.are.same({}, seen) -- pending before login
        assert.is_true(Fake.login())
        local row = frames(14, -1)
        local lead, bands = row:match("^(|*)(.*)$")
        assert.is_true(#lead >= 1, row) -- unknown at first: nothing logged
        assert.are.equal(("|0.63 0.64"):rep(14 - #lead):sub(2), bands)
        assert.are.equal("0.8 0.81", frames(1, 0))
        -- Q8 (design 6.3): { step = 1, points = {} } answers the 1% grid in points
        assert.are.equal("450 460", frames(1, MANA))
        assert.are.equal("", frames(1, 1)) -- rage: paused while the client shows mana
    end)

    -- (ledger L1669) the library's full cell is closed, [100, 100]: in combat (the poll's read secret) the band's middle
    -- is exactly full, so the core reads our max; 99.6% is the cell [99, 100), the middle 0.995
    it("our health at full: the zero-width band 1 1, est 1, the core's read the max; at 99.6% est 0.995", function()
        W.unit.player.health = 1
        boot()
        live()
        ctl.combat = true
        ctl.Fire("PLAYER_REGEN_DISABLED")
        assert.are.equal("1 1", frames(1, 0))
        local h = VS.Health("player", ctl.now)
        assert.are.same({ 1, 1, 1, "observed", VS.Obs.Band }, { h.lo, h.hi, h.est, h.basis, h.last.observed.event })
        assert.are.equal(ctl.healthMax, VS.HealthMax("player"))
        assert.are.equal(ctl.healthMax, Facade.UnitHealth("player"))
        W.unit.player.health = 0.996
        frames(3)
        assert.are.equal("0.99 1", frames(1, 0))
        h = VS.Health("player", ctl.now)
        assert.are.same({ 0.99, 1, "observed" }, { h.lo, h.hi, h.basis })
        assert.are.near(0.995, h.est, 1e-12)
    end)

    -- (minor 9, L1712) exactly empty is the closed band [0, 0], a little left [0, 1): our health reads 0, the target's
    -- family its live floor for both (death comes from the death events), and the floor counts no disagreement
    it("exactly empty: the band 0 0 on both channels; a little left 0 0.01", function()
        boot()
        live()
        ctl.combat = true
        ctl.Fire("PLAYER_REGEN_DISABLED")
        W.unit.player.health, W.unit.target.health = 0, 0
        frames(4)
        assert.are.same({ 0, 0, 0, 0 }, { I.bandLo[-1], I.bandHi[-1], I.bandLo[0], I.bandHi[0] })
        local me, h = VS.Health("player", ctl.now), VS.Health("target", ctl.now)
        assert.are.same({ 0, 0, 0 }, { me.lo, me.hi, me.est })
        assert.are.same({ I.TARGET_HEALTH_FLOOR, 0, I.TARGET_HEALTH_FLOOR }, { h.est, h.lo, h.hi })
        assert.are.equal(0, I.bandDisagree[-1])
        W.unit.player.health, W.unit.target.health = 0.005, 0.005
        frames(4)
        assert.are.same({ 0, 0.01, 0, 0.01 }, { I.bandLo[-1], I.bandHi[-1], I.bandLo[0], I.bandHi[0] })
    end)

    -- INT-1 phase 2: the vendored library's bool kind (minor 11) feeds the target cast's interruptibility: a cast the
    -- client says can be interrupted reads 1 once its bar fires, a shielded one 0, unknown (-1) before either; the end
    -- event ends the cast (Hekili's own cast-present check)
    it("the real library's bool kind: a target cast reads interruptible 1, a shielded one 0, unknown before", function()
        boot()
        live()
        assert.is_true((LHV:IsAvailable("bool", "target")))
        local function start(notInt, bar)
            Fake.cast("target", notInt)
            sync()
            ctl.Fire("UNIT_SPELLCAST_START", "target", fake.SECRET, fake.SECRET, bar)
            local first = select(4, VS.TargetCastFacts())
            frames(12)
            return first, (select(4, VS.TargetCastFacts()))
        end
        local function stop(bar)
            Fake.cast("target", nil)
            sync()
            ctl.Fire("UNIT_SPELLCAST_STOP", "target", fake.SECRET, fake.SECRET, bar)
            frames(2)
            assert.is_nil(VS.TargetCastFacts())
        end
        assert.are.same({ nil, 1 }, { start(false, 77) }) -- not folded at the event, then the library's yes
        stop(77)
        assert.are.same({ nil, 0 }, { start(true, 78) })
        stop(78)
        assert.are.same({}, Fake.errors)
    end)

    -- (L2113 m1) a swap onto a target already casting something shielded: the old target's yes never reaches the new
    -- cast (the library primes at the target change and reads the new cast's answer)
    it("the real library's bool kind: a swap onto a mid-cast shielded target never reads interruptible", function()
        boot()
        live()
        Fake.cast("target", false, nil, 5)
        sync()
        ctl.Fire("UNIT_SPELLCAST_START", "target", fake.SECRET, fake.SECRET, 77)
        frames(12)
        assert.are.equal(1, select(4, VS.TargetCastFacts()))
        W.unit.target = { health = 0.5, cast = { notInterruptible = true, start = libTime() - 1, dur = 3 } }
        Fake.event("PLAYER_TARGET_CHANGED")
        ctl.targetCast, ctl.guid.target = { bar = 55 }, "Creature-2"
        sync()
        ctl.Fire("PLAYER_TARGET_CHANGED")
        local read = {}
        for i = 1, 15 do
            frames(1)
            read[i] = select(4, VS.TargetCastFacts()) or "none"
            assert.are_not.equal(1, read[i], table.concat(read, " "))
        end
        local ch, bar, _, int = VS.TargetCastFacts()
        assert.are.same({ false, 55, 0 }, { ch, bar, int })
        assert.are.same({}, Fake.errors)
    end)

    -- (INT-2, L2110) the vendored library's cast kind (minor 12) gives the facade's target cast end: start + 2 s (the
    -- guess) until a crossing, then t + hi (the crossed edge); a pushback primes again (the old end a floor), then the
    -- later end
    describe("the real library's cast kind", function()
        -- the facade's target cast end in seconds (nil: no cast)
        local function ends()
            local e = select(5, Facade.UnitCastingInfo("target"))
            return e and e / 1000
        end
        -- a cast of `len` s on the target, interruptible, with both clients' START; returns its start (record: boot's)
        local function start(len, record)
            boot(record)
            live()
            assert.is_true((LHV:IsAvailable("cast", "target")))
            Fake.cast("target", false, nil, len)
            local s = sync()
            ctl.Fire("UNIT_SPELLCAST_START", "target", fake.SECRET, fake.SECRET, 77)
            return s
        end

        it("a 3 s cast: the guess, then the end about t + 1.5 from the 1.5 s crossing on", function()
            local s = start(3)
            frames(30)
            assert.are.near(s + 2, ends(), 0.05) -- [1.5, 3): its floor now + 1.5 meets the guess
            frames(66) -- 1.6 s in: past the 1.5 s crossing
            assert.are.near(s + 3, ends(), 0.05)
            -- (INT-2 m3) the snapshot names the cast watch: state, edge, the last dir and the logged end's bounds from now
            local lo, hi = VS.Snapshot()
                :match("band target cast state=live reason=nil edge=0.25 dir=%-1 end=([%d.]+)%-([%d.]+)")
            assert.are.near(1.4, tonumber(lo), 0.05)
            assert.are.near(1.4, tonumber(hi), 0.05)
            frames(60) -- 2.6 s in
            assert.are.near(s + 3, ends(), 0.05)
            assert.are.same({}, Fake.errors)
        end)

        -- (L2115) an interrupt on a 1.5 s GCD adds the edge 1.75 (its GCD + the timing): a 2.5 s cast's first band
        -- [1.75, 3) crosses it at 0.75 s, giving the end there (no edge: the floor now + 1.5 short of it until 1 s)
        it("an interrupt's GCD + the timing is an edge: a 2.5 s cast's end from the 1.75 s crossing on", function()
            boot()
            def.providers.interruptGcd = 1.5
            live()
            Fake.cast("target", false, nil, 2.5)
            local s = sync()
            ctl.Fire("UNIT_SPELLCAST_START", "target", fake.SECRET, fake.SECRET, 77)
            frames(30)
            assert.are.near(s + 2.25, ends(), 0.05) -- 0.5 s in, [1.75, 3): its floor now + 1.75 past the guess
            frames(21) -- 0.85 s in: past the 1.75 s crossing
            assert.are.near(s + 2.5, ends(), 0.05)
            assert.are.same({}, Fake.errors)
        end)

        -- (L2115) the prime under a kick's larger threshold: a 5 s cast's time left each frame from its start. Until the
        -- library's first read (10 frames here) the guess (start + 2 s) holds, then the band [3, inf). The default
        -- timing (Pummel due under 1.75 s left) keeps 0.1 s of margin at 60 fps. At 0.5 (due under 2 s) the guess is
        -- due from the start and the first read takes it back: the belief's end only; the engine holds that due time
        -- while the priming flag is up (INT-3 review I1, the 30 fps case below and interrupt_lines_spec).
        for _, c in ipairs({ { 0.25, false }, { 0.5, true } }) do
            local tm, early = c[1], c[2]
            it("Pummel's threshold through the prime of a 5 s cast, timing " .. tm, function()
                boot()
                def.providers.interruptGcd, def.providers.interruptTiming = 1.5, tm
                live()
                Fake.cast("target", false, nil, 5)
                local s = sync()
                ctl.Fire("UNIT_SPELLCAST_START", "target", fake.SECRET, fake.SECRET, 77)
                for i = 1, 30 do
                    frames(1)
                    local left, guess = ends() - ctl.now, i < 10
                    assert.are.near(guess and s + 2 or ctl.now + 3, ends(), 0.02, "frame " .. i)
                    assert.are.equal(guess and early, left <= 1.5 + tm, "frame " .. i .. ": " .. left)
                end
                assert.are.same({}, Fake.errors)
            end)
        end

        -- (INT-3 review I1, owner 2026-12-01 option b) at 30 fps the prime (10 frames) takes 0.33 s, so the guess puts
        -- Pummel (due under 1.75 s left) due from 0.25 s in, inside the prime. The facade's trailing priming flag (its
        -- 11th return, after the client's castBarID) is up on every frame whose end is still the guess and down from
        -- the first read: the engine holds a due time that rests on the guess while it is up (Engine/Sim/State.lua).
        it("at 30 fps the priming flag is up on every frame the end is the guess, down from the first read", function()
            Fake.restore()
            local f = assert(io.open(FAKE, "rb"))
            local src, n = f:read("*a"):gsub("1 / 60", "1 / 30") -- the FakeClient's frame (its clock and OnUpdate)
            f:close()
            assert.are.equal(2, n)
            Fake = assert(loadstring(src, "@" .. FAKE))()
            W = Fake.world
            W.unit.target = { health = 0.637 }
            libTime = rawget(_G, "GetTime")
            api, ctl = fake.new()
            ctl.LibStub = LibStub
            LHV = LibStub(MAJOR)
            boot()
            def.providers.interruptGcd = 1.5
            live()
            Fake.cast("target", false, nil, 5)
            local s = sync()
            ctl.Fire("UNIT_SPELLCAST_START", "target", fake.SECRET, fake.SECRET, 77)
            local read, dueOnGuess, last = false, 0, s
            for i = 1, 20 do
                frames(1)
                assert.are.near(1 / 30, ctl.now - last, 1e-6) -- the patched frame
                last = ctl.now
                local guess = math.abs(ends() - (s + 2)) < 1e-6
                read = read or not guess
                if guess and ends() - ctl.now <= 1.75 then
                    dueOnGuess = dueOnGuess + 1
                end
                assert.are.equal(not read, select(11, Facade.UnitCastingInfo("target")) == true, "frame " .. i)
            end
            assert.is_true(read)
            assert.is_true(dueOnGuess > 0) -- the case the flag is for
            assert.are.same({}, Fake.errors)
        end)

        it("a 1.5 s cast: the end about s + 1.5 from the 1 s crossing on", function()
            local s = start(1.5)
            frames(20)
            assert.are.near(s + 2, ends(), 1e-6)
            frames(20) -- 0.67 s in: past the 1 s crossing
            assert.are.near(s + 1.5, ends(), 0.05)
        end)

        -- (INT-2 I2) a pushback moves the end later: while the bars prime the known end stays a floor, never the guess
        it("a pushback: the known end holds as a floor while the bars prime, then the later end", function()
            local s = start(3)
            frames(126) -- 2.1 s in: past the 1 s crossing
            assert.are.near(s + 3, ends(), 0.05)
            Fake.delay("target", 1)
            for i = 1, 12 do
                frames(1)
                assert.is_true(ends() >= s + 3 - 0.05, "frame " .. i .. ": " .. ends() - s)
                -- (INT-3 s20 m4) a re-prime after a band keeps its floor: the priming flag (11th) stays false
                assert.is_false(select(11, Facade.UnitCastingInfo("target")), "frame " .. i)
            end
            frames(30) -- 2.7 s in, 1.3 s left: past the new 1.5 s crossing
            assert.are.near(s + 4, ends(), 0.05)
            assert.are.same({}, Fake.errors)
        end)

        -- (INT-2 I1) above the top edge the floor is the poll time + 3: the end never comes nearer than the band; the
        -- 3 s crossing gives the end
        it("a 5 s cast: the end never within 0.25 s of now before its last 0.25 s", function()
            local s = start(5)
            for i = 1, 280 do -- to 4.67 s in
                frames(1)
                assert.is_true(ends() - libTime() > 0.25, "frame " .. i .. ": " .. ends() - libTime())
                if i == 130 then -- 2.17 s in: past the 3 s crossing, the end t + hi
                    assert.are.near(s + 5, ends(), 0.05)
                end
            end
            assert.are.near(s + 5, ends(), 0.05)
            assert.are.same({}, Fake.errors)
        end)

        -- (INT-2 I1) the moving floor logs a Left at each poll in the top band: still no allocation as the clock moves
        it("allocates nothing over 1000 drains in the top band, the clock moving", function()
            start(8, false)
            frames(30)
            local t = sync()
            local e0 = ends()
            local bytes = alloc.bytes(function()
                t = t + 0.001
                ctl.now = t
                VS.Drain(t)
                assert(ends())
            end, 1000)
            assert.are.equal(0, bytes)
            assert.are.near(t + 3, ends(), 0.25) -- the floor moved with the polls (now + 3, polls 0.2 s apart)
            assert.is_true(ends() > e0 + 0.75)
        end)

        it("allocates nothing over 1000 drains with the cast band live", function()
            start(3, false)
            frames(100)
            local bytes = alloc.bytes(function()
                VS.Drain(sync())
                assert(ends())
            end, 1000)
            assert.are.equal(0, bytes)
        end)
    end)

    it("a target change: one unknown, nothing while it primes, then the new band stamped at the prime's end", function()
        boot()
        live()
        W.unit.target = { health = 0.195 }
        Fake.event("PLAYER_TARGET_CHANGED")
        local t0 = libTime()
        assert.are.equal("-||||||||||0.19 0.2|0.19 0.2|0.19 0.2", frames(13, -1))
        assert.are.near(t0 + 9 * FRAME, I.bandT[-1], 1e-9)
        assert.is_true(I.bandLive[-1])
    end)

    -- (LibHiddenValues minor 10, L1804) Get is nil from the target change's own event on; the source read State live
    -- first, so a drain in that same frame, before any tick, stages one unknown and never the last target's band
    it("a target change or a cleared target drained in its own frame: one unknown, never the last band", function()
        boot()
        live()
        local function drainNow()
            local from, got = #seen + 1, {}
            VS.Drain(sync())
            for j = from, #seen do
                if seen[j]:match("^%-1 ") then
                    got[#got + 1] = seen[j]
                end
            end
            return table.concat(got, ",")
        end
        W.unit.target = { health = 0.195 }
        Fake.event("PLAYER_TARGET_CHANGED")
        assert.are.equal("-1 -", drainNow())
        assert.is_false(I.bandLive[-1])
        frames(13)
        assert.are.same({ true, 0.19, 0.2 }, { I.bandLive[-1], I.bandLo[-1], I.bandHi[-1] })
        W.unit.target = nil
        Fake.event("PLAYER_TARGET_CHANGED")
        assert.are.equal("-1 -", drainNow())
        assert.is_false(I.bandLive[-1])
    end)

    -- Lane B2 (design 2.6): the target health family reads the band; a swap to a low target reads full through the
    -- library's prime (no low reading on a swap), then the new band's middle.
    it("a swap to a low target: the family reads full through the prime, then the new band (lane B2)", function()
        boot()
        live()
        assert.are.near(0.635, VS.Health("target", ctl.now).est, 1e-9)
        W.unit.target = { health = 0.195 }
        ctl.guid.target = "Creature-2"
        ctl.Fire("PLAYER_TARGET_CHANGED")
        Fake.event("PLAYER_TARGET_CHANGED")
        local reads = {}
        for i = 1, 13 do
            frames(1)
            reads[i] = ("%.3f"):format(VS.Health("target", ctl.now).est)
        end
        assert.are.equal(("1.000 "):rep(10) .. ("0.195 "):rep(3), table.concat(reads, " ") .. " ")
    end)

    -- L1666 f, decided in lane B2: a rebuild in combat (a pack switch, a /reload) releases the watches and makes none
    -- until combat ends (decision 89: no path change mid-fight); the families run today's code meanwhile.
    it(
        "a rebuild in combat: no band for the rest of the fight, the watches back at the first drain out of it",
        function()
            boot()
            live()
            ctl.Fire("PLAYER_REGEN_DISABLED")
            I.Build(def, sync())
            assert.are.equal(("|"):rep(12), frames(13, -1))
            assert.are.equal(1, VS.Health("target", ctl.now).est)
            ctl.Fire("PLAYER_REGEN_ENABLED")
            frames(13)
            assert.are.equal("0.63 0.64", frames(1, -1))
        end
    )

    it(
        "bandOff: in combat nothing changes; at PLAYER_REGEN_ENABLED one unknown per live channel, the watches released",
        function()
            boot()
            live()
            ctl.Fire("PLAYER_REGEN_DISABLED")
            def.providers.bands = false
            assert.are.equal("0.63 0.64", frames(1, -1))
            assert.is_true(#LHV:GetSources() > 0)
            ctl.Fire("PLAYER_REGEN_ENABLED")
            assert.are.equal("0 -,-1 -,2 -|", frames(2)) -- def.units order: player, target
            assert.are.same({}, LHV:GetSources())
            def.providers.bands = true
            frames(13)
            assert.are.equal("0.63 0.64", frames(1, -1))
        end
    )

    -- Design 2.1's two-cell case (L1624: another addon's point precision at a max over 3175) no longer arises at
    -- minor 7: a step watch beside a ring keeps the 8 position bars (README, `precision`), shown first on the real
    -- library; a band wider than a cell is then planted on the belief's own live handle, State still the library's.
    it("a band wider than one cell passes through as [lo, hi) untouched", function()
        W.unit.player.power[0], W.unit.player.max[0] = 3967 / 6400, 6400
        assert(LHV:Watch("Other", { kind = "power", unit = "player", power = 0, precision = "point" }))
        local twin = assert(LHV:Watch("Twin", { kind = "power", unit = "player", power = 0, step = 1, points = {} }))
        boot()
        live()
        local lo, hi, t = twin:Get()
        assert.are.equal(6400 / 100, hi - lo) -- one cell beside the ring
        assert.are.equal(lo .. " " .. hi, frames(1, MANA))
        local mine
        for _, h in ipairs(LHV.reg) do
            mine = (h.owner == "HekiliBelief" and h.power == 0) and h or mine
        end
        function mine.Get() -- shadows the handle's method: two cells, the L1624 shape
            return lo, hi + 6400 / 100, t, LHV.BAND
        end
        assert.are.equal(lo .. " " .. hi + 6400 / 100, frames(1, MANA))
    end)

    it("a max change: the band in points follows the new max at once (no point bars to place again)", function()
        boot()
        live()
        W.unit.player.max[0] = 1200
        Fake.event("UNIT_MAXPOWER", "player")
        assert.are.equal(("|540 552"):rep(3):sub(2), frames(3, MANA))
    end)

    it("LHV:SetEnabled(false): one unknown per channel, reason off; back on, the bands return", function()
        boot()
        live()
        LHV:SetEnabled(false)
        assert.are.equal("0 -,-1 -,2 -|", frames(2))
        assert.is_truthy(VS.Snapshot():find("state=unavailable reason=off", 1, true))
        LHV:SetEnabled(true)
        frames(140)
        assert.are.equal("0.63 0.64", frames(1, -1))
    end)

    -- (L1805) the enablement per capability: one kind's read gone (capability_spec's "api" loss) turns that kind's
    -- VS.Known off alone, the others staying on; health off reads full at once (the watch broken: no hold). A read
    -- once gone is not asked again here (in game a missing function does not come back).
    -- Both orders (def-1 review minor 3): health first shows power and aura still known with health off.
    local AURA, POWER, HEALTH = { 3, "C_CooldownViewer" }, { 2, "UnitPowerPercent" }, { 1, "UnitHealthPercent" }
    for _, order in ipairs({ { AURA, POWER, HEALTH }, { HEALTH, POWER, AURA } }) do
        it(
            "one kind lost at a time: that kind not known, the others still known (" .. order[1][2] .. " first)",
            function()
                boot()
                live()
                local function known()
                    return { VS.Known(1), VS.Known(2, 0), VS.Known(3) }
                end
                assert.are.same({ true, true, true }, known())
                local want = { true, true, true }
                for _, k in ipairs(order) do
                    rawset(_G, k[2], nil)
                    frames(2)
                    want[k[1]] = false
                    assert.are.same(want, known(), k[2])
                end
                assert.are.equal(1, VS.Health("player", ctl.now).est)
            end
        )
    end

    -- (def-1 review minor 4) the hold on the real library: a run of per-frame health change shorter than the bound
    -- (k = 8 frames: one desync, about 10 frames unknown) keeps health.known on with one hold and no snap; a run
    -- past it (k = 80 frames of -1%, unknown about as long, over 1 s = I.HEALTH_HOLD) drops the reading: known off, one snap.
    for _, case in ipairs({ { 8, false, 0 }, { 80, true, 1 } }) do
        local k, drops, snaps = case[1], case[2], case[3]
        it("the hold on the real library: a per-frame change for " .. k .. " frames", function()
            boot()
            live()
            ctl.combat = true
            ctl.Fire("PLAYER_REGEN_DISABLED")
            frames(3)
            local holds0, snaps0, dropped = I.healthHolds, I.healthSnaps, false
            for f = 1, k + 90 do
                if f <= k then
                    W.unit.player.health = W.unit.player.health - 0.01
                end
                frames(1)
                dropped = dropped or not VS.Known(1)
            end
            assert.are.equal(drops, dropped)
            assert.are.equal(1, I.healthHolds - holds0)
            assert.are.equal(snaps, I.healthSnaps - snaps0)
        end)
    end

    it("a failed self-test: no watch, no band; one retry out of combat 5 s after the first world entry", function()
        Fake.set("closed", true)
        assert.is_false(Fake.login())
        boot()
        ctl.Fire("PLAYER_ENTERING_WORLD")
        assert.are.equal("", (frames(4 * 60):gsub("|", "")))
        assert.are.same({}, LHV:GetSources()) -- the capability was unavailable: no watch made
        assert.is_false((LHV:GetSelfTest()))
        Fake.set("closed", false)
        frames(61) -- past 5 s: the retry runs
        frames(140)
        assert.is_true((LHV:GetSelfTest()))
        assert.are.equal("0.63 0.64", frames(1, -1))
    end)

    it("a power neither shown nor mana is paused; shown, it primes and returns", function()
        boot()
        live()
        assert.are.equal("", frames(1, 1)) -- rage while the client shows mana
        ctl.powerType[1], ctl.powerType[2] = 1, "RAGE"
        ctl.Fire("UNIT_DISPLAYPOWER", "player")
        local row = frames(14, 1)
        assert.is_truthy(row:match("30 31$"), row)
    end)

    it("idle: 2 s with no drain pauses every watch; the next drain resumes them", function()
        boot()
        live()
        for _ = 1, 130 do
            Fake.tick(1)
            ctl.Tick(sync()) -- the frame update, no drain
        end
        assert.is_truthy(VS.Snapshot():find("state=paused", 1, true))
        assert.are.equal("-", frames(1, -1))
        frames(11)
        assert.are.equal("0.63 0.64", frames(1, -1))
    end)

    -- Lane B7 part 2 (design 3.3): the active priority's thresholds (def.bandPoints) reach the handle out of combat.
    describe("the active priority's points", function()
        local function mine()
            for _, h in ipairs(LHV.reg) do
                if h.owner == "HekiliBelief" and h.power == 0 and not h.released then
                    return h
                end
            end
        end

        local function send(points, deficit, pct)
            def.bandPoints = {
                [0] = { points = points or {}, deficit = deficit or {}, pct = pct or {} },
                [4] = { points = { 2, 5 }, deficit = {}, pct = {} }, -- a type with no handle: ignored
            }
            def.bandGen = (def.bandGen or 0) + 1
        end

        before_each(function()
            W.unit.player.power[0] = 0.4555
            ctl.powerMax[0] = 1000
            boot()
            live()
        end)

        it("points as they are, a deficit from the max, a fractional pct up; the sources untouched", function()
            local e = { { 455, 5000, 455 }, { 543, 1200 }, { 62.45 } }
            send(e[1], e[2], e[3])
            frames(14)
            assert.are.same({ 455, 457, 625 }, mine().points)
            assert.are.equal("455 457", frames(1, MANA)) -- the cell 450-460 cut at both
            assert.are.same({ { 455, 5000, 455 }, { 543, 1200 }, { 62.45 } }, e)
        end)

        it("the same list at a new generation keeps the band live", function()
            send({ 455 })
            frames(14)
            assert.are.equal("455 460", frames(1, MANA))
            local h, calls = mine(), 0
            local set = h.SetPoints
            function h.SetPoints(...)
                calls = calls + 1
                return set(...)
            end
            send({ 455 })
            assert.are.equal("455 460|455 460", frames(2, MANA))
            assert.are.equal(0, calls)
        end)

        it("a new max moves the deficit and pct points", function()
            send(nil, { 543 }, { 62.45 })
            frames(14)
            ctl.powerMax[0], W.unit.player.max[0] = 1200, 1200
            Fake.event("UNIT_MAXPOWER", "player")
            frames(2) -- the max folds, then the points follow
            assert.are.same({ 657, 750 }, mine().points) -- ceil(749.4)
        end)

        it("in combat the points wait for its end", function()
            send({ 455 })
            frames(14)
            ctl.combat = true
            ctl.Fire("PLAYER_REGEN_DISABLED")
            send({ 457 })
            frames(3)
            assert.are.same({ 455 }, mine().points)
            ctl.combat = false
            ctl.Fire("PLAYER_REGEN_ENABLED")
            frames(1)
            assert.are.same({ 457 }, mine().points)
        end)

        it("a refusal keeps the old set and shows its code in the snapshot", function()
            send({ 455 })
            frames(2)
            send({ 1, 2, 3, 4, 5, 6, 7, 8, 9 })
            frames(2)
            assert.are.same({ 455 }, mine().points)
            assert.is_truthy(VS.Snapshot():find("points=edge-limit", 1, true))
        end)

        it("refused points are asked again when combat ends (review M4)", function()
            send({ 455 })
            frames(14)
            local h = mine()
            local set, refuse = h.SetPoints, true
            function h.SetPoints(...)
                if refuse then
                    return nil, "edge-limit"
                end
                return set(...)
            end
            send({ 457 })
            frames(2)
            refuse = false
            frames(2)
            assert.are.same({ 455 }, h.points) -- never asked every drain
            ctl.Fire("PLAYER_REGEN_DISABLED")
            ctl.Fire("PLAYER_REGEN_ENABLED")
            frames(1)
            assert.are.same({ 457 }, h.points)
        end)

        it("allocates nothing once the points are set", function()
            boot(false)
            send({ 455 })
            frames(14)
            assert.are.equal(
                0,
                alloc.bytes(function()
                    VS.Drain(sync())
                end, 1000)
            )
        end)
    end)

    -- (ledger L1666 c) a refused watch (the pool, the point caps: transient) is asked again at the next combat's end
    it("a refused watch is asked again when combat ends", function()
        local real, refuse = LHV.Watch, true
        function LHV.Watch(...)
            if refuse then
                return nil, "pool-limit"
            end
            return real(...)
        end
        boot()
        assert.is_true(Fake.login())
        frames(3)
        refuse = false
        frames(3)
        assert.are.same({}, LHV:GetSources()) -- never asked every drain
        ctl.Fire("PLAYER_REGEN_DISABLED")
        ctl.Fire("PLAYER_REGEN_ENABLED")
        frames(14)
        LHV.Watch = real
        assert.are.equal("0.63 0.64", frames(1, -1))
    end)

    -- (lane B4, design 2.4) how long an event of ours outranks the band: the library's worst case from a change's first
    -- firing (h:Latency(), by the measured frame time) and the client's own delay before that firing (3 frames at 60).
    it("the hold covers the band's delay, the client's own included", function()
        boot()
        live()
        local h
        for _, x in ipairs(LHV.reg) do
            h = (x.owner == "HekiliBelief" and x.power == 0) and x or h
        end
        assert.are.equal(h:Latency() + I.BAND_MARGIN_MANA, I.bandShows[MANA]) -- (L1967) mana's own row
        assert.is_true(I.BAND_MARGIN >= 3 * FRAME)
        -- (L1967, probe L1800 p111) a change of ours that shows a client step late (0.124 s) is held until its band
        -- calls back, 3 frames at 30 fps after it moved
        assert.is_true(I.bandShows[MANA] >= 0.124 + 3 / 30, I.bandShows[MANA])
        Fake.set("lag", 3) -- the client's
        local before, t0, shownT = I.bandLo[MANA], nil, nil
        for i = 1, 20 do
            if i <= 5 then -- a change still moving: the library's worst case
                W.unit.player.power[0] = (450 - 10 * i) / 1000
            end
            frames(1)
            t0 = t0 or ctl.now
            if I.bandLive[MANA] and I.bandLo[MANA] ~= before then
                shownT = ctl.now
                break
            end
        end
        assert.is_true(shownT - t0 <= I.bandShows[MANA] + 1e-9, shownT - t0)
    end)

    -- (lane B4 task 4, design 2.3) a slot that proves plain in combat needs no band: the plain read is better and free
    it("a power that reads plain in combat releases its watch when combat ends (decision 89)", function()
        local function watched()
            for _, h in ipairs(LHV.reg) do
                if h.owner == "HekiliBelief" and h.power == 0 and not h.released then
                    return true
                end
            end
            return false
        end
        ctl.power[0] = 450 -- plain out of combat proves nothing
        boot()
        live()
        assert.is_true(watched())
        ctl.combat = true
        ctl.Fire("PLAYER_REGEN_DISABLED")
        frames(2)
        assert.is_true(watched()) -- no watch changes mid-fight
        assert.is_false(I.res.bandOn[MANA]) -- its band is ignored meanwhile
        ctl.combat = false
        ctl.Fire("PLAYER_REGEN_ENABLED")
        frames(1)
        assert.is_false(watched())
        assert.is_false(I.bandLive[MANA])
        frames(3)
        assert.is_false(watched()) -- for this build
    end)

    -- (lane B4 task 5, design 2.4) with no plain max the library answers no points: a percent handle, converted with
    -- the belief's own max and a point wider on each side
    it("max-unknown: a percent watch, in points at the belief's max, widened a point", function()
        W.maxSecret = true
        ctl.powerMax[0] = 1000
        boot()
        live()
        frames(14)
        assert.are.equal("449 461", frames(1, MANA))
        def.bandPoints = { [0] = { points = { 455 }, deficit = {}, pct = {} } }
        def.bandGen = (def.bandGen or 0) + 1
        assert.are.equal("449 461", frames(1, MANA)) -- a percent handle takes no points
        assert.is_truthy(VS.Snapshot():find("points=max-unknown", 1, true))
        W.unit.player.power[0] = 1
        frames(4)
        assert.are.equal("999 1000", frames(1, MANA))
    end)

    -- (review I6) a guessed maximum makes no floor: the fact is the percent
    it("max-unknown and the belief's max never read plain: no band", function()
        W.maxSecret = true
        function api.UnitPowerMax() -- as hidden from the belief as from the library
            return fake.SECRET
        end
        boot()
        live()
        frames(14)
        assert.are.equal("", frames(1, MANA))
        assert.is_false(I.bandLive[MANA])
        assert.are.equal(0, I.bandUsed[MANA])
    end)

    -- (lane B4) the whole path on the real library: secret power in combat, the family's records from the band, the
    -- priority's point cutting the cell, the usable-free read between them
    it("the resources family reads the band in combat, cut at the priority's point", function()
        W.unit.player.power[0] = 0.4555
        ctl.powerMax[0] = 1000
        boot()
        def.bandPoints = { [0] = { points = { 455 }, deficit = {}, pct = {} } }
        def.bandGen = (def.bandGen or 0) + 1
        live()
        frames(14)
        ctl.combat = true
        ctl.Fire("PLAYER_REGEN_DISABLED")
        frames(2)
        local p = VS.Power(0, ctl.now)
        assert.are.same({ 455, "observed" }, { p.lo, p.basis })
        assert.is_true(p.est >= 455 and p.est < 460 and p.hi < 460)
        W.unit.player.power[0] = 0.3125
        frames(3)
        p = VS.Power(0, ctl.now)
        assert.is_true(p.lo == 310 and p.hi < 320)
    end)

    -- (lane aura-stacks, L2023) a player buff's stacks the priority reads, from the Cooldown Manager's count text: the
    -- aura (fs.def's spender_a, max 5) placed as a Tracked Buff icon; the edges 3 and 4 (`stack=3`) plus 1
    describe("stack watches", function()
        local A, CDID = 1, 21
        local CH

        local function stackBoot(place, ids, record)
            W.cdm.catalogue = { [CDID] = { spellID = fs.SPENDER_A, category = 2 } }
            W.cdm.icon = place == false and {} or { CDID }
            boot(record)
            CH = I.STACK_BAND - A
            def.auras[A].max_stack = 5
            def.auraIds[A] = ids or def.auraIds[A]
            def.bandStacks = { [def.auras[A].key] = { 3, 4, 6 } } -- 6: over the max, dropped
            def.bandGen = (def.bandGen or 0) + 1
            live()
            frames(14)
        end

        it("absent reads 0, up with no count 0-2 (never 1 alone), the count from 3 exact, in whole stacks", function()
            stackBoot()
            assert.are.equal("0 0", frames(1, CH))
            W.combat = true
            Fake.setAura("player", fs.SPENDER_A, 1)
            frames(8)
            assert.are.equal("0 2", frames(1, CH))
            Fake.setAura("player", fs.SPENDER_A, 3)
            frames(3)
            assert.are.equal("3 3", frames(1, CH))
            Fake.setAura("player", fs.SPENDER_A, 5)
            frames(3)
            assert.are.equal("4 5", frames(1, CH))
            Fake.setAura("player", fs.SPENDER_A, nil)
            frames(3)
            assert.are.equal("0 0", frames(1, CH))
            assert.is_truthy(
                VS.Snapshot():find(
                    "band stacks spender_a spell=" .. fs.SPENDER_A .. " edges=1,3,4 state=live reason=nil band=0-0",
                    1,
                    true
                )
            )
        end)

        it("an aura not on the Cooldown Manager's bars reads unknown, never 0; the snapshot says why", function()
            stackBoot(false)
            assert.are.equal("", frames(1, CH))
            assert.is_truthy(VS.Snapshot():find("state=unavailable reason=cdm-not-tracked", 1, true))
        end)

        it("watches the first of the aura's IDs the Cooldown Manager names", function()
            stackBoot(true, { 9999, fs.SPENDER_A })
            assert.are.equal("0 0", frames(1, CH))
            assert.are.equal(fs.SPENDER_A, LHV:GetAuraSources()[1].spell)
        end)

        it(
            "a new generation with the same edges keeps the band live; other edges watch again; none releases",
            function()
                stackBoot()
                def.bandGen = def.bandGen + 1
                assert.are.equal("0 0", frames(1, CH))
                def.bandStacks = { [def.auras[A].key] = { 2 } }
                def.bandGen = def.bandGen + 1
                assert.are.equal("-", frames(1, CH)) -- the old watch released: one unknown
                frames(14)
                assert.are.equal("0 0", frames(1, CH))
                def.bandStacks = {}
                def.bandGen = def.bandGen + 1
                assert.are.equal("-", frames(1, CH))
                assert.are.equal("", frames(1, CH))
                assert.are.equal(0, #LHV:GetAuraSources())
            end
        )

        it("the library switched off: one unknown, no band", function()
            stackBoot()
            def.providers.bands = false
            assert.are.equal("-", frames(1, CH))
            assert.are.equal("", frames(2, CH):gsub("|", ""))
        end)

        it("allocates nothing over 1000 drains with a stack band live", function()
            stackBoot(true, nil, false)
            W.combat = true
            Fake.setAura("player", fs.SPENDER_A, 3)
            Fake.tick(8)
            VS.Drain(sync())
            assert.are.equal(3, I.bandLo[CH])
            local bytes = alloc.bytes(function()
                VS.Drain(sync())
                assert(I.bandLo[CH] == 3)
            end, 1000)
            assert.are.equal(0, bytes)
        end)

        -- the whole path: the walk secret in combat (FR-1), the record believed up, its stacks the band's
        it("in combat the belief's stacks follow the count: a record believed at 1 reads 3", function()
            ctl.now = 1000
            ctl.auras.player.HELPFUL[1] = { spellId = fs.SPENDER_A, expirationTime = 1100, applications = 0 }
            stackBoot()
            assert.are.equal(1, select(2, VS.Aura("player", fs.SPENDER_A, ctl.now)))
            ctl.combat, W.combat = true, true
            ctl.Fire("PLAYER_REGEN_DISABLED")
            ctl.auraError.player = true
            ctl.Fire("UNIT_AURA", "player")
            Fake.setAura("player", fs.SPENDER_A, 3)
            frames(4)
            assert.are.equal(3, select(2, VS.Aura("player", fs.SPENDER_A, ctl.now)))
            Fake.setAura("player", fs.SPENDER_A, 2)
            frames(4)
            assert.are.equal(2, select(2, VS.Aura("player", fs.SPENDER_A, ctl.now))) -- the ceiling: 0-2
        end)
    end)

    it("allocates nothing over 1000 drains with every band live", function()
        boot(false)
        live()
        local bytes = alloc.bytes(function()
            VS.Drain(sync())
            assert(I.bandLive[-1] and I.bandLive[0] and I.bandLive[MANA])
        end, 1000)
        assert.are.equal(0, bytes)
    end)
end)
