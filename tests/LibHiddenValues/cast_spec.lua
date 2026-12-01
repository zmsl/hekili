-- tests/LibHiddenValues/cast_spec.lua: the cast kind (minor 12). The target's cast (or channel) time left, in seconds,
-- as a band between the caller's edges: left never above hi on falls, under lo by a crossing's firing lag at most (hi
-- math.huge above the top edge), nil while unknown or with no cast (State() "gone"). MEASURED (LHVProbe 0.11.0 route D, 2026-12-01, target under the lockdown):
-- UnitCastingDuration / UnitChannelDuration return a plain object holding secret values, and
-- EvaluateRemainingDuration(step curve) into a bar fires each edge once, median +0.025-0.031 s after the true moment.
-- The fake client proves nothing about the client.
local FAKE = "src/LibHiddenValues/Testing/FakeClient.lua"
local EDGES = { 0.25, 0.5, 1, 1.5 }

describe("LibHiddenValues cast", function()
    local Fake, W, lib, calls

    local function sink(h, lo, hi, dir, t, q)
        calls[#calls + 1] = { lo = lo, hi = hi, dir = dir, t = t, q = q }
    end

    local function boot(opts)
        Fake = opts and loadfile(FAKE)(opts) or dofile(FAKE)
        W = Fake.world
        lib = LibStub("LibHiddenValues-1.0")
        W.unit.target = { health = 0.6 }
        calls = {}
    end

    local function watch(edges, owner)
        return lib:Watch(owner or "K", { kind = "cast", unit = "target", edges = edges or EDGES }, sink)
    end

    -- The target's cast's seconds left now (the fake's truth), nil with no cast.
    local function left()
        local u = W.unit.target
        local c = u and u.cast
        return c and math.max(0, c.start + c.dur - GetTime()) or nil
    end

    -- One frame, then the contract: a band only while a cast is up, its seconds left never above hi, and under lo by
    -- at most slack frames (a fall is told a frame or two after the true moment).
    local function step(h, slack)
        Fake.tick(1)
        local lo, hi = h:Get()
        if lo ~= nil then
            local l = left()
            assert(l, "a band with no cast")
            local s = (slack or 3) / 60
            assert(l >= lo - s and l <= hi, ("left %.3f outside %s-%s"):format(l, lo, hi))
        end
        return lo, hi
    end

    -- Frames until the handle reads a band (at most n), or nil.
    local function known(h, n)
        for f = 1, n or 30 do
            if step(h) ~= nil then
                return f
            end
        end
    end

    local function get(h)
        local lo, hi = h:Get()
        return { lo, hi }
    end

    after_each(function()
        Fake.restore()
    end)

    it("answers cast on target only (the probed token)", function()
        boot()
        assert.are.same({ false, "pending" }, { lib:IsAvailable("cast", "target") })
        Fake.login()
        assert.are.same({ true, "ready" }, { lib:IsAvailable("cast", "target") })
        for _, u in ipairs({ "player", "nameplate1", "focus", "boss1" }) do
            assert.are.same({ false, "unavailable", "unproven" }, { lib:IsAvailable("cast", u) }, u)
        end
        local h = lib:Watch("K", { kind = "cast", unit = "player", edges = { 1 } })
        assert.are.same({ "unavailable", "unproven" }, { h:State() })
    end)

    it("refuses a spec without edges in seconds", function()
        boot()
        Fake.login()
        local E = lib.ERR
        local function code(edges, unit)
            return select(2, lib:Watch("K", { kind = "cast", unit = unit or "target", edges = edges }))
        end
        assert.are.equal(E.EDGES_REQUIRED, code(nil))
        assert.are.equal(E.EDGES_REQUIRED, code({}))
        assert.are.equal(E.EDGES_INVALID, code(5))
        assert.are.equal(E.EDGES_INVALID, code({ "1" }))
        for _, e in ipairs({ 0, 0.01, -1, math.huge }) do
            assert.are.equal(E.EDGES_OUT_OF_RANGE, code({ e }), tostring(e))
        end
        assert.are.equal(E.UNIT_INVALID, code({ 1 }, 7))
        local h = lib:Watch("K", { kind = "cast", unit = "target", edges = { 1, 0.5, 1, 0.52 } })
        assert.are.same({ 0.5, 1 }, h.edges) -- sorted, duplicates and edges under 0.05 s apart merged into the lower
        assert.are.same({ nil, 0, math.huge }, { h:Domain() })
    end)

    it("reads a cast's seconds left through each edge, and no cast as gone", function()
        boot()
        Fake.login()
        local h = watch()
        Fake.tick(12)
        assert.are.same({ "gone" }, { h:State() })
        assert.are.same({}, get(h))
        Fake.cast("target", false, nil, 2)
        assert.are.same({}, get(h))
        assert.is_true(known(h) * lib.frameSec <= h:Latency())
        assert.are.same({ 1.5, math.huge }, get(h))
        assert.are.equal("live", h:State())
        assert.are.equal(lib.BAND, select(4, h:Get()))
        calls = {}
        local seen = {}
        for _ = 1, 150 do
            local lo, hi = step(h)
            if #calls > #seen then -- a crossing: told within 2 frames of the true moment
                seen[#seen + 1] = true
                assert.is_true(left() > hi - 3 / 60 and left() <= hi, ("%.3f vs %s"):format(left(), hi))
            end
            if lo == 0 then
                break
            end
        end
        local bands = {}
        for _, c in ipairs(calls) do
            bands[#bands + 1] = { c.lo, c.hi, c.dir }
        end
        assert.are.same({ { 1, 1.5, -1 }, { 0.5, 1, -1 }, { 0.25, 0.5, -1 }, { 0, 0.25, -1 } }, bands)
        Fake.cast("target", nil)
        assert.are.same({}, get(h)) -- in the end event's frame
        assert.are.equal("gone", h:State())
        Fake.tick(20)
        assert.are.equal("gone", h:State())
        assert.are.same({}, get(h))
    end)

    it("a cast under an edge at its start reads below it, never above (firings a frame or two late)", function()
        for lag = 0, 2 do
            boot()
            Fake.login()
            Fake.set("secretlag", lag)
            local h = watch()
            Fake.cast("target", false, nil, 0.8)
            known(h)
            assert.are.same({ 0.5, 1 }, get(h), "lag " .. lag)
            Fake.restore()
        end
    end)

    it("a cast under every edge reads unknown, never a band", function()
        boot()
        Fake.login()
        local h = watch({ 1, 1.5 })
        Fake.cast("target", false, nil, 0.6)
        for _ = 1, 40 do
            assert.is_nil(step(h))
        end
        assert.are.equal("priming", h:State())
    end)

    it("reads a channel the same way, and its pushback", function()
        boot()
        Fake.login()
        local h = watch()
        Fake.cast("target", false, true, 1.2)
        known(h)
        assert.are.same({ 1, 1.5 }, get(h))
        Fake.delay("target", 1)
        assert.are.same({}, get(h)) -- unknown from the event
        known(h)
        assert.are.same({ 1.5, math.huge }, get(h))
        Fake.cast("target", nil)
        assert.are.equal("gone", h:State())
    end)

    it("a pushback reads unknown at its event, then the new band; no desync", function()
        for lag = 0, 2 do
            boot()
            Fake.login()
            Fake.set("secretlag", lag)
            local h = watch()
            Fake.cast("target", false, nil, 2)
            known(h)
            while left() > 0.4 do
                step(h)
            end
            Fake.tick(3)
            assert.are.same({ 0.25, 0.5 }, get(h))
            local d = lib.desyncs
            Fake.delay("target", 1) -- to about 1.35 s: 1.0-1.5 once primed
            assert.are.same({}, get(h))
            known(h)
            assert.are.same({ 1, 1.5 }, get(h), "lag " .. lag)
            for _ = 1, 30 do
                step(h)
            end
            assert.are.equal(d, lib.desyncs)
            Fake.restore()
        end
    end)

    it("an interrupted cast drops at its event; the next cast reads right", function()
        boot()
        Fake.login()
        Fake.set("secretlag", 1)
        local h = watch()
        Fake.cast("target", false, nil, 3)
        known(h)
        Fake.advance(0.5)
        Fake.cast("target", nil, nil, "INTERRUPTED")
        assert.are.same({}, get(h))
        assert.are.equal("gone", h:State())
        for _ = 1, 20 do
            step(h)
        end
        assert.are.equal("gone", h:State())
        Fake.cast("target", false, nil, 1.2)
        known(h)
        assert.are.same({ 1, 1.5 }, get(h))
    end)

    it("back-to-back casts never read the first cast's band for the second (late firings)", function()
        for seed = 1, 6 do
            boot()
            Fake.login()
            Fake.set("secretlag", seed % 3)
            Fake.set("jitter", 1)
            Fake.set("seed", seed)
            local h = watch()
            Fake.cast("target", false, nil, 3)
            known(h)
            Fake.advance(1)
            Fake.cast("target", nil, nil, "INTERRUPTED")
            Fake.cast("target", true, nil, 0.7) -- same frame: the second cast's band is 0.5-1, then lower
            assert.are.same({}, get(h))
            for _ = 1, 50 do
                step(h, 4)
            end
            Fake.restore()
        end
    end)

    it("a target change reads unknown at once, then the new target's cast, never the old", function()
        boot()
        Fake.login()
        Fake.set("secretlag", 1)
        local h = watch()
        Fake.cast("target", false, nil, 3)
        known(h)
        W.unit.target = { health = 0.4, cast = { notInterruptible = false, start = GetTime(), dur = 0.8 } }
        Fake.event("PLAYER_TARGET_CHANGED")
        assert.are.same({}, get(h))
        assert.are.equal("priming", h:State())
        known(h)
        assert.are.same({ 0.5, 1 }, get(h))
        W.unit.target = { health = 0.4 }
        Fake.event("PLAYER_TARGET_CHANGED")
        assert.are.same({}, get(h))
        for _ = 1, 20 do
            step(h)
        end
        assert.are.equal("gone", h:State())
        W.unit.target = nil
        Fake.event("PLAYER_TARGET_CHANGED")
        assert.are.equal("gone", h:State())
    end)

    it("a target health event between casts keeps gone (the kind owns gone)", function()
        boot()
        Fake.login()
        local h = watch()
        Fake.tick(12)
        Fake.event("UNIT_HEALTH", "target")
        for _ = 1, 3 do
            step(h)
            assert.are.equal("gone", h:State())
        end
        Fake.cast("target", false, nil, 1.2)
        known(h)
        Fake.cast("target", nil)
        Fake.event("UNIT_HEALTH", "target")
        for _ = 1, 3 do
            step(h)
            assert.are.equal("gone", h:State())
        end
    end)

    it("stays unknown when secret pushes never fire (the leak closed)", function()
        boot()
        Fake.login()
        Fake.set("closed", true)
        local h = watch()
        Fake.cast("target", false, nil, 3)
        for _ = 1, 120 do
            assert.is_nil(step(h))
        end
        assert.are.equal("priming", h:State())
        assert.are.same({}, calls)
    end)

    it("a cast seen with no start event primes as one with it", function()
        boot()
        Fake.login()
        Fake.set("secretlag", 2)
        local h = watch()
        Fake.tick(12)
        W.unit.target.cast = { notInterruptible = false, start = GetTime(), dur = 1.2 }
        known(h)
        assert.are.same({ 1, 1.5 }, get(h))
        W.unit.target.cast = nil -- and its end with no event, the bars up to 1 s
        step(h)
        assert.are.equal("gone", h:State())
        Fake.tick(5)
        W.unit.target.cast = { notInterruptible = false, start = GetTime(), dur = 0.6 } -- under the bars it left up
        known(h)
        assert.are.same({ 0.25, 0.5 }, get(h))
    end)

    it("lost firings never read a band without a cast, and the next cast's prime heals them", function()
        -- only that: under drop 3 the bands themselves can be wrong (hi passed at a prime's lost rise); see the
        -- overdue tests below for what heals inside a cast
        boot()
        Fake.login()
        local h = watch()
        Fake.set("drop", 3)
        for _ = 1, 4 do
            Fake.cast("target", false, nil, 1.6)
            for _ = 1, 110 do
                Fake.tick(1)
                if h:Get() ~= nil then
                    assert.is_not_nil(left())
                end
            end
            Fake.cast("target", nil)
            assert.are.same({}, get(h))
        end
        Fake.set("drop", 0)
        Fake.cast("target", false, nil, 2)
        known(h)
        assert.are.same({ 1.5, math.huge }, get(h))
        for _ = 1, 125 do
            step(h)
        end
        assert.are.same({ 0, 0.25 }, get(h))
    end)

    it("a lost crossing goes unknown within SETTLE + 2 frames of its due time, then reads the right band", function()
        for lag = 0, 2 do
            boot()
            Fake.login()
            Fake.set("secretlag", lag)
            local h = watch()
            Fake.cast("target", false, nil, 2)
            known(h)
            while left() > 1.1 do
                step(h)
            end
            assert.are.same({ 1, 1.5 }, get(h), "lag " .. lag)
            local _, _, t = h:Get()
            local d = lib.desyncs
            Fake.set("drop", 1) -- the 1 s crossing's firing is lost
            while left() > 0.95 do
                Fake.tick(1)
            end
            Fake.set("drop", 0)
            local late = 0
            while h:Get() ~= nil do
                Fake.tick(1)
                if GetTime() - t > 1.5 - 1 then -- lo's crossing due by t + (hi - lo): seconds left fall 1 s per s
                    late = late + 1
                end
                assert.is_true(late <= lib.SETTLE + 2, "lag " .. lag .. ": still " .. tostring(h:Get()))
            end
            assert.are.equal(d + 1, lib.desyncs)
            known(h)
            assert.are.same({ 0.5, 1 }, get(h), "lag " .. lag)
            Fake.restore()
        end
    end)

    it("a hitch across a crossing is followed with no desync (the overdue check counts frames, not seconds)", function()
        for _, at in ipairs({ 0.6, 0.35 }) do
            boot()
            Fake.login()
            local h = watch()
            Fake.cast("target", false, nil, 2)
            known(h)
            while left() > at do
                step(h)
            end
            local d, base = lib.desyncs, GetTime
            local ok, err = pcall(function()
                rawset(_G, "GetTime", function()
                    return base() + 0.3
                end)
                W.unit.target.cast.start = W.unit.target.cast.start - 0.3 -- 0.3 s gone in one frame
                for _ = 1, 3 do
                    Fake.tick(1)
                end
                local want = at > 0.5 and { 0.25, 0.5 } or { 0, 0.25 }
                assert.are.same(want, get(h), "at " .. at)
                for _ = 1, 10 do -- never unknown (no re-prime) while the cast goes on
                    Fake.tick(1)
                    assert.is_not_nil(h:Get(), "at " .. at)
                end
            end)
            rawset(_G, "GetTime", base)
            assert(ok, err)
            assert.are.equal(d, lib.desyncs)
            Fake.restore()
        end
    end)

    it("a FAILED with the cast still up keeps the band", function()
        boot()
        Fake.login()
        local h = watch()
        Fake.cast("target", false, nil, 2)
        known(h)
        calls = {}
        Fake.event("UNIT_SPELLCAST_FAILED", "target") -- a failed press while the cast goes on
        assert.are.same({ 1.5, math.huge }, get(h))
        assert.are.equal("live", h:State())
        for _ = 1, 5 do
            step(h)
        end
        assert.are.same({ 1.5, math.huge }, get(h))
        assert.are.same({}, calls)
    end)

    it("allocates nothing per frame with a secret cast in progress", function()
        boot()
        Fake.login()
        local h = watch()
        Fake.cast("target", false, nil, 30)
        known(h)
        Fake.tick(10)
        collectgarbage("collect")
        collectgarbage("stop")
        local before = collectgarbage("count")
        Fake.tick(1000)
        local grown = collectgarbage("count") - before
        collectgarbage("restart")
        assert.is_true(grown < 1, "KB grown: " .. grown)
        assert.are.same({ 1.5, math.huge }, get(h))
    end)

    it("a paused watch reads paused, and primes again when resumed", function()
        boot()
        Fake.login()
        local h = watch()
        Fake.cast("target", false, nil, 3)
        known(h)
        h:SetPaused(true)
        assert.are.equal("paused", h:State())
        Fake.tick(5)
        assert.are.same({}, get(h))
        h:SetPaused(false)
        assert.are.equal("priming", h:State())
        known(h)
        assert.are.same({ 1.5, math.huge }, get(h))
    end)

    it("shares one source per unit; its edges are the union of its watches'", function()
        boot()
        Fake.login()
        local a = watch({ 1 })
        local b = watch({ 0.5, 1 }, "B")
        local rows = {}
        for _, r in ipairs(lib:GetSources()) do
            if r.kind == "cast" then
                rows[#rows + 1] = r
            end
        end
        assert.are.equal(1, #rows)
        assert.are.equal(2, rows[1].bars)
        assert.are.equal(2, rows[1].handles)
        Fake.cast("target", false, nil, 0.8)
        known(a)
        known(b)
        assert.are.same({ 0, 1 }, get(a))
        assert.are.same({ 0.5, 1 }, get(b))
        b:Release()
        assert.are.equal(1, lib:GetSources()[1].bars)
    end)

    it("is unavailable (api) without UnitCastingDuration; health carries on", function()
        boot({
            before = function()
                rawset(_G, "UnitCastingDuration", nil)
            end,
        })
        Fake.login()
        assert.are.same({ false, "unavailable", "api" }, { lib:IsAvailable("cast", "target") })
        local h = watch()
        assert.are.equal("unavailable", h:State())
        local hp = lib:Watch("K", { kind = "health", unit = "target", edges = { 50 } })
        Fake.tick(12)
        assert.are.equal("live", hp:State())
    end)

    it("turns off (error) when the read raises mid-feed; health and bool stay live", function()
        boot()
        Fake.login()
        local h = watch()
        local hp = lib:Watch("K", { kind = "health", unit = "target", edges = { 50 } })
        local k = lib:Watch("K", { kind = "bool", unit = "target", what = "interruptible" })
        Fake.cast("target", false, nil, 3)
        known(h)
        Fake.tick(5)
        local errs = #Fake.errors
        Fake.set("refuse", "UnitCastingDuration")
        Fake.tick(3)
        assert.are.same({ "unavailable", "error" }, { h:State() })
        assert.are.same({}, get(h))
        assert.are.equal("live", hp:State())
        assert.are.equal("live", k:State())
        assert.are.equal(errs + 1, #Fake.errors)
    end)

    it("a raise in the end event's read turns only the cast kind off", function()
        boot()
        Fake.login()
        local h = watch()
        local hp = lib:Watch("K", { kind = "health", unit = "target", edges = { 50 } })
        local k = lib:Watch("K", { kind = "bool", unit = "target", what = "interruptible" })
        Fake.cast("target", false, nil, 3)
        known(h)
        Fake.tick(5)
        Fake.set("refuse", "UnitCastingDuration")
        Fake.cast("target", nil)
        Fake.tick(2)
        assert.are.same({ "unavailable", "error" }, { h:State() })
        assert.are.equal("live", hp:State())
        assert.are.equal("gone", k:State())
    end)

    it("a secret duration object turns the kind off (error); the others carry on", function()
        boot()
        Fake.login()
        W.secretDuration = true
        local h = watch()
        local hp = lib:Watch("K", { kind = "health", unit = "target", edges = { 50 } })
        Fake.cast("target", false, nil, 3)
        Fake.tick(12)
        assert.are.same({ "unavailable", "error" }, { h:State() })
        assert.are.equal("live", hp:State())
    end)

    it("is called within its Latency of a cast start, a pushback and a crossing", function()
        for lag = 0, 2 do
            boot()
            Fake.login()
            Fake.set("secretlag", lag)
            local h = watch({ 1 })
            Fake.cast("target", false, nil, 2)
            local n = known(h)
            assert.is_true(n * lib.frameSec <= h:Latency(), "start " .. n)
            Fake.delay("target", 0.5)
            n = known(h)
            assert.is_true(n * lib.frameSec <= h:Latency(), "pushback " .. n)
            calls = {}
            local f = 0
            while #calls == 0 do
                step(h)
                f = f + (left() < 1 and 1 or 0)
            end
            assert.is_true(f * lib.frameSec <= h:Latency(), "crossing " .. f)
            Fake.restore()
        end
    end)
end)
