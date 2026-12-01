-- tests/LibHiddenValues/bool_spec.lua: the bool kind (minor 11). A caller's read gives a boolean for a unit token,
-- maybe secret; the library puts it through C_CurveUtil.EvaluateColorValueFromBoolean into two bars (one fills when it is
-- true, one when false) and reads them back: lo == hi == 1 (true), 0 (false), nil (unknown, or no value: State()
-- "gone"). what = "interruptible": the unit's cast or channel can be interrupted. MEASURED (LHVProbe 0.10.0, 2026-12-01,
-- target under the lockdown): notInterruptible secret in every cast frame, the converter's bar fired 8/8 casts 12-28 ms
-- after the start, never outside a cast. The fake client proves nothing about the client.
local FAKE = "src/LibHiddenValues/Testing/FakeClient.lua"

describe("LibHiddenValues bool", function()
    local Fake, W, lib, calls

    local function sink(h, lo, hi, dir, t, q)
        calls[#calls + 1] = { lo = lo, hi = hi, dir = dir, q = q }
    end

    local function boot(opts)
        Fake = opts and loadfile(FAKE)(opts) or dofile(FAKE)
        W = Fake.world
        lib = LibStub("LibHiddenValues-1.0")
        W.unit.target = { health = 0.6 }
        calls = {}
    end

    local function kick(unit)
        return lib:Watch("K", { kind = "bool", unit = unit or "target", what = "interruptible" }, sink)
    end

    -- Frames until the handle reads a value (at most n), or nil.
    local function known(h, n)
        for f = 1, n or 30 do
            Fake.tick(1)
            if h:Get() ~= nil then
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

    it("answers bool on target only (the probed token)", function()
        boot()
        assert.are.same({ false, "pending" }, { lib:IsAvailable("bool", "target") })
        Fake.login()
        assert.are.same({ true, "ready" }, { lib:IsAvailable("bool", "target") })
        for _, u in ipairs({ "player", "nameplate1", "nameplate40", "focus", "boss1", "nameplate41" }) do
            assert.are.same({ false, "unavailable", "unproven" }, { lib:IsAvailable("bool", u) }, u)
        end
        local h = lib:Watch("K", { kind = "bool", unit = "focus", what = "interruptible" })
        assert.are.same({ "unavailable", "unproven" }, { h:State() })
    end)

    it("refuses a spec without exactly one of read or what = interruptible", function()
        boot()
        Fake.login()
        local E = lib.ERR
        local function code(spec)
            spec.kind = "bool"
            return select(2, lib:Watch("K", spec))
        end
        assert.are.equal(E.READ_INVALID, code({ unit = "target" }))
        assert.are.equal(E.WHAT_INVALID, code({ unit = "target", what = "dead" })) -- as the aura kind
        assert.are.equal(E.READ_INVALID, code({ unit = "target", read = 5 }))
        assert.are.equal(E.READ_INVALID, code({ unit = "target", what = "interruptible", read = print }))
        assert.are.equal(E.UNIT_INVALID, code({ unit = 7, what = "interruptible" }))
        assert.is_string(lib:GetMessage(E.READ_INVALID))
    end)

    it("reads a secret cast both ways, and no cast as gone", function()
        boot()
        Fake.login()
        local h = kick()
        Fake.tick(12)
        assert.are.same({ "gone" }, { h:State() })
        assert.are.same({}, get(h))
        Fake.cast("target", false) -- interruptible
        assert.is_true(known(h, 3) <= 2)
        assert.are.same({ 1, 1 }, get(h))
        assert.are.equal("live", h:State())
        assert.are.equal(lib.EXACT, select(4, h:Get()))
        assert.are.same({ nil, 0, 1 }, { h:Domain() })
        Fake.cast("target", nil)
        Fake.tick(1)
        assert.are.same({ "gone" }, { h:State() })
        assert.are.same({}, get(h))
        Fake.cast("target", true) -- shielded
        assert.is_true(known(h, 3) <= 2)
        assert.are.same({ 0, 0 }, get(h))
        Fake.cast("target", nil, nil, "INTERRUPTED")
        Fake.tick(1)
        assert.are.equal("gone", h:State())
        Fake.cast("target", false, true) -- a channel
        known(h, 3)
        assert.are.same({ 1, 1 }, get(h))
        Fake.cast("target", nil)
        Fake.cast("target", true, true)
        known(h, 3)
        assert.are.same({ 0, 0 }, get(h))
        local vals = {}
        for _, c in ipairs(calls) do
            vals[#vals + 1] = c.lo == nil and "nil" or c.lo
        end
        assert.are.same({ 1, "nil", 0, "nil", 1, "nil", 0 }, vals)
    end)

    it("reads plain booleans the same way", function()
        boot()
        Fake.login()
        W.secret = false
        local h = kick()
        Fake.tick(12)
        Fake.cast("target", true)
        known(h, 3)
        assert.are.same({ 0, 0 }, get(h))
        Fake.cast("target", nil)
        Fake.cast("target", false)
        known(h, 3)
        assert.are.same({ 1, 1 }, get(h))
    end)

    it("reads a caller's read, secret or plain, as it gives it", function()
        boot()
        Fake.login()
        local flag, hide = true, true
        local function read(unit)
            assert.are.equal("target", unit)
            return hide and Fake.secret(flag) or flag
        end
        local h = lib:Watch("R", { kind = "bool", unit = "target", read = read }, sink)
        known(h)
        assert.are.same({ 1, 1 }, get(h))
        for i = 1, 6 do
            flag, hide = i % 2 == 0, i > 3
            Fake.tick(3)
            assert.are.same({ flag and 1 or 0, flag and 1 or 0 }, get(h), i)
        end
        for _, c in ipairs(calls) do -- a flip lands whole: no unknown in between
            assert.is_not_nil(c.lo)
        end
    end)

    it("a read giving no boolean is no value, never an error", function()
        boot()
        Fake.login()
        local h = lib:Watch("R", {
            kind = "bool",
            unit = "target",
            read = function()
                return 5
            end,
        }, sink)
        Fake.tick(15)
        assert.are.equal("gone", h:State())
        assert.are.same({}, Fake.errors)
    end)

    it("a read that raises is reported once and reads unknown; other watches carry on", function()
        boot()
        Fake.login()
        local bad = lib:Watch("R", {
            kind = "bool",
            unit = "target",
            read = function()
                error("mine")
            end,
        }, sink)
        local h = kick()
        local hp = lib:Watch("H", { kind = "health", unit = "target", edges = { 50 } })
        Fake.cast("target", false)
        Fake.tick(20)
        assert.are.equal(1, #Fake.errors)
        assert.are.equal("priming", bad:State())
        assert.are.same({ 1, 1 }, get(h))
        assert.are.same({ true, "ready" }, { lib:IsAvailable("bool") })
        assert.are.equal("live", hp:State())
    end)

    it("a target change reads unknown at once, then the new target's answer, never the old one", function()
        boot()
        Fake.login()
        Fake.set("secretlag", 1)
        local h = kick()
        Fake.cast("target", false)
        known(h)
        calls = {}
        W.unit.target = { health = 0.4, cast = { notInterruptible = true } }
        Fake.event("PLAYER_TARGET_CHANGED")
        assert.are.same({}, get(h))
        assert.are.equal("priming", h:State())
        known(h)
        assert.are.same({ 0, 0 }, get(h))
        for _, c in ipairs(calls) do
            assert.is_true(c.lo ~= 1)
        end
        W.unit.target = nil
        Fake.event("PLAYER_TARGET_CHANGED")
        assert.are.equal("gone", h:State())
    end)

    it("a unit leaving while its answer is known reads gone and stays gone", function()
        boot()
        Fake.login()
        lib.kinds.bool.units.nameplate2 = true -- plates are unproven; granted here as a plate probe would
        Fake.plate("nameplate2", { health = 1 })
        local flag = true
        local h = kick()
        local p = lib:Watch("R", {
            kind = "bool",
            unit = "nameplate2",
            read = function()
                return Fake.secret(flag)
            end,
        }, sink)
        Fake.cast("target", false)
        known(h)
        known(p)
        local d = lib.desyncs
        W.unit.target = nil
        Fake.event("PLAYER_TARGET_CHANGED")
        Fake.plate("nameplate2", nil)
        assert.are.same({}, get(h))
        assert.are.same({}, get(p))
        Fake.tick(20)
        assert.are.same({ "gone", "gone" }, { h:State(), p:State() })
        assert.are.equal(d, lib.desyncs)
        Fake.plate("nameplate2", { health = 1 })
        flag = false
        known(p)
        assert.are.same({ 0, 0 }, get(p))
    end)

    it("allocates nothing per frame with a secret cast in progress", function()
        boot()
        Fake.login()
        local h = kick()
        Fake.cast("target", false)
        known(h)
        Fake.tick(10)
        collectgarbage("collect")
        collectgarbage("stop")
        local before = collectgarbage("count")
        Fake.tick(1000)
        local grown = collectgarbage("count") - before
        collectgarbage("restart")
        assert.is_true(grown < 1, "KB grown: " .. grown)
        assert.are.same({ 1, 1 }, get(h))
    end)

    it("a nameplate token naming another mob reads unknown at once, then the new mob", function()
        boot()
        Fake.login()
        lib.kinds.bool.units.nameplate3 = true -- plates are unproven; granted here as a plate probe would
        Fake.plate("nameplate3", { health = 1, cast = { notInterruptible = false } })
        local h = kick("nameplate3")
        known(h)
        assert.are.same({ 1, 1 }, get(h))
        Fake.plate("nameplate3", nil)
        assert.are.equal("gone", h:State())
        Fake.plate("nameplate3", { health = 1, cast = { notInterruptible = true } })
        assert.are.same({}, get(h))
        known(h)
        assert.are.same({ 0, 0 }, get(h))
    end)

    it("back-to-back casts never read the first cast's answer for the second (late firings)", function()
        for seed = 1, 20 do
            boot()
            Fake.login()
            Fake.set("secretlag", 1)
            Fake.set("jitter", 2)
            Fake.set("seed", seed)
            local h = kick()
            local truth = false
            Fake.cast("target", truth)
            known(h)
            for n = 1, 8 do
                calls = {}
                Fake.cast("target", nil)
                if n % 2 == 0 then
                    Fake.tick(1) -- a one-frame gap; else the next cast starts in the same frame
                end
                truth = n % 3 == 0 and truth or not truth
                Fake.cast("target", truth)
                local want = truth and 0 or 1
                local now = h:Get()
                assert.is_true(now == nil or now == want, "seed " .. seed .. " cast " .. n .. " at the event")
                for _ = 1, 12 do
                    Fake.tick(1)
                    local lo = h:Get()
                    assert.is_true(lo == nil or lo == want, "seed " .. seed .. " cast " .. n)
                end
                assert.are.same({ want, want }, get(h), "seed " .. seed .. " cast " .. n)
            end
            Fake.restore()
        end
        boot() -- for after_each
    end)

    it("a cast turning shielded reads unknown from its event, then 0, never the old 1", function()
        boot()
        Fake.login()
        Fake.set("secretlag", 1)
        local h = kick()
        Fake.cast("target", false)
        known(h)
        calls = {}
        W.unit.target.cast.notInterruptible = true
        Fake.event("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "target")
        assert.are.same({}, get(h))
        for _ = 1, 10 do
            Fake.tick(1)
            assert.is_true(h:Get() ~= 1)
        end
        assert.are.same({ 0, 0 }, get(h))
        Fake.event("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", Fake.secret("target")) -- a secret unit is ignored
        assert.are.same({ 0, 0 }, get(h))
        Fake.event("UNIT_SPELLCAST_START", "nameplate4") -- another unit's cast changes nothing here
        assert.are.same({ 0, 0 }, get(h))
        for _, c in ipairs(calls) do
            assert.is_true(c.lo ~= 1)
        end
    end)

    it("lost firings read unknown, then heal, never a wrong value", function()
        boot()
        Fake.login()
        Fake.set("drop", 3)
        local h = kick()
        local truth = true
        for n = 1, 12 do
            Fake.cast("target", nil)
            Fake.tick(1)
            truth = not truth
            Fake.cast("target", truth)
            local want = truth and 0 or 1
            for _ = 1, 30 do
                Fake.tick(1)
                local lo = h:Get()
                assert.is_true(lo == nil or lo == want, "cast " .. n)
            end
            assert.are.same({ want, want }, get(h), "cast " .. n)
        end
        assert.is_true(lib.desyncs > 0)
    end)

    it("stays unknown when secret pushes never fire (the leak closed)", function()
        boot()
        Fake.login()
        Fake.set("closed", true)
        local h = kick()
        Fake.cast("target", false)
        Fake.tick(60)
        assert.are.same({}, get(h))
        assert.are.equal("priming", h:State())
        for _, c in ipairs(calls) do
            assert.is_nil(c.lo)
        end
    end)

    it("a steady cast is called once, with no flicker", function()
        boot()
        Fake.login()
        Fake.set("secretlag", 1)
        local h = kick()
        Fake.tick(12)
        Fake.cast("target", false)
        Fake.advance(1.5)
        assert.are.equal(1, #calls)
        assert.are.same({ 1, 1, lib.EXACT }, { calls[1].lo, calls[1].hi, calls[1].q })
    end)

    it("is called within its Latency of a cast start", function()
        boot()
        local early = kick() -- before login: the figure does not wait for a source
        assert.are.equal(lib.SETTLE + 3, math.floor(early:Latency() / lib.frameSec + 0.5))
        Fake.login()
        Fake.set("secretlag", 1)
        local h = kick()
        Fake.tick(12)
        Fake.cast("target", true)
        local f = known(h, 30)
        assert.are.equal(3, f) -- the README's measured figure
        local most = math.floor(h:Latency() / lib.frameSec + 0.5)
        assert.is_true(f <= most, f .. " frames")
        Fake.cast("target", nil) -- back to back with the same answer: the START's wait is the longest
        Fake.cast("target", true)
        f = known(h, 30)
        assert.are.equal(7, f)
        assert.is_true(f <= most, f .. " frames, Latency " .. most)
    end)

    it("a paused watch reads paused, and primes again when resumed", function()
        boot()
        Fake.login()
        local h = kick()
        Fake.cast("target", false)
        known(h)
        h:SetPaused(true)
        Fake.tick(2)
        assert.are.equal("paused", h:State())
        assert.are.same({}, get(h))
        h:SetPaused(false)
        Fake.tick(1)
        assert.are.equal("priming", h:State())
        known(h)
        assert.are.same({ 1, 1 }, get(h))
    end)

    it("shares one source of two bars per read and unit", function()
        boot()
        Fake.login()
        local a, b = kick(), kick()
        Fake.tick(1)
        local rows = lib:GetSources()
        assert.are.equal(1, #rows)
        assert.are.same({ "bool", "target", 2, 2 }, { rows[1].kind, rows[1].unit, rows[1].bars, rows[1].handles })
        assert.are.equal("bool", rows[1].mode)
        a:Release()
        b:Release()
    end)

    it("a released watch's bars serve a health watch again", function()
        boot()
        Fake.login()
        local hs = {}
        for i = 1, 16 do
            hs[i] = lib:Watch("R", {
                kind = "bool",
                unit = "target",
                read = function()
                    return i % 2 == 0
                end,
            })
        end
        Fake.tick(15)
        for i = 1, 16 do
            hs[i]:Release()
        end
        Fake.tick(1)
        local hp = lib:Watch("H", { kind = "health", unit = "target", edges = { 10, 20, 30, 40, 50, 60, 70, 80 } })
        Fake.tick(15)
        assert.are.same({ 60, 70 }, get(hp))
        W.unit.target.health = 0.15
        Fake.tick(3)
        assert.are.same({ 10, 20 }, get(hp))
    end)

    it("is unavailable (api) when the converter is missing; health carries on", function()
        boot({
            before = function()
                rawget(_G, "C_CurveUtil").EvaluateColorValueFromBoolean = nil
            end,
        })
        Fake.login()
        assert.are.same({ false, "unavailable", "api" }, { lib:IsAvailable("bool", "target") })
        local h = kick()
        assert.are.same({ "unavailable", "api" }, { h:State() })
        assert.are.same({ true, "ready" }, { lib:IsAvailable("health", "target") })
    end)

    it("is unavailable (api) when the converter raises from the start", function()
        boot({
            before = function()
                rawget(_G, "C_CurveUtil").EvaluateColorValueFromBoolean = function()
                    error("refused")
                end
            end,
        })
        Fake.login()
        local h = kick()
        Fake.tick(5)
        assert.are.same({ "unavailable", "api" }, { h:State() })
        assert.are.same({}, Fake.errors)
    end)

    it("turns off (error) when the converter raises mid-feed; health stays live", function()
        boot()
        Fake.login()
        local caps = {}
        lib:OnCapability("T", function(kind, state, reason)
            caps[#caps + 1] = kind .. ":" .. state .. ":" .. tostring(reason)
        end)
        local h = kick()
        local hp = lib:Watch("H", { kind = "health", unit = "target", edges = { 50 } })
        Fake.cast("target", false)
        known(h)
        local C = rawget(_G, "C_CurveUtil")
        C.EvaluateColorValueFromBoolean = function()
            error("refused")
        end
        Fake.tick(2)
        assert.are.same({ "unavailable", "error" }, { h:State() })
        assert.are.same({}, get(h))
        assert.are.same({ "bool:unavailable:error" }, caps)
        assert.are.equal(1, #Fake.errors)
        W.unit.target.health = 0.3
        Fake.tick(2)
        assert.are.equal("live", hp:State())
        assert.are.same({ 0, 50 }, get(hp))
        W.unit.target = { health = 0.9 } -- a target change does not raise either
        Fake.event("PLAYER_TARGET_CHANGED")
        Fake.tick(15)
        assert.are.same({ 50, 100 }, get(hp))
        assert.are.equal(1, #Fake.errors)
    end)

    it("a cast's end drops the answer at its event; a FAILED with the cast still on keeps it", function()
        boot()
        Fake.login()
        Fake.set("secretlag", 1)
        Fake.set("jitter", 2)
        local h = kick()
        Fake.cast("target", false)
        known(h)
        local d = lib.desyncs
        calls = {}
        Fake.event("UNIT_SPELLCAST_FAILED", "target") -- a failed press while the cast goes on
        assert.are.same({ 1, 1 }, get(h))
        for _ = 1, 10 do
            Fake.tick(1)
            assert.are.equal(1, h:Get())
        end
        assert.are.same({}, calls)
        for _, ev in ipairs({ "STOP", "CHANNEL_STOP", "EMPOWER_STOP", "INTERRUPTED", "FAILED" }) do
            Fake.cast("target", false, ev == "CHANNEL_STOP")
            known(h)
            assert.are.same({ 1, 1 }, get(h), ev)
            W.unit.target.cast = nil
            Fake.event("UNIT_SPELLCAST_" .. ev, "target")
            assert.are.same({}, get(h), ev) -- before any frame
            assert.are.equal("gone", h:State(), ev)
            Fake.tick(1)
            assert.are.same({}, get(h), ev)
            Fake.tick(10)
            assert.are.equal("gone", h:State(), ev)
        end
        assert.are.equal(d, lib.desyncs) -- the drop at the event adds no re-prime
    end)

    it("a read giving a secret non-boolean reads unknown for its source; the kind stays on", function()
        boot()
        Fake.login()
        local five = Fake.secret(5)
        local C = rawget(_G, "C_CurveUtil")
        local ev = C.EvaluateColorValueFromBoolean
        C.EvaluateColorValueFromBoolean = function(b, ...) -- as the client's likely would: a boolean expected
            if b == five then
                error("a boolean expected")
            end
            return ev(b, ...)
        end
        local bad = lib:Watch("R", {
            kind = "bool",
            unit = "target",
            read = function()
                return five
            end,
        }, sink)
        local h = kick()
        Fake.cast("target", false)
        Fake.tick(20)
        assert.are.equal(1, #Fake.errors)
        assert.are.equal("priming", bad:State())
        assert.are.same({}, get(bad))
        assert.are.same({ 1, 1 }, get(h))
        assert.are.same({ true, "ready" }, { lib:IsAvailable("bool") })
    end)

    it("a converter failing before login is checked again by Watch and IsAvailable", function()
        for _, via in ipairs({ "IsAvailable", "Watch" }) do
            local broken = true
            boot({
                before = function()
                    local C = rawget(_G, "C_CurveUtil")
                    local ev = C.EvaluateColorValueFromBoolean
                    C.EvaluateColorValueFromBoolean = function(...)
                        if broken then
                            error("not yet")
                        end
                        return ev(...)
                    end
                end,
            })
            assert.are.same({ false, "unavailable", "api" }, { lib:IsAvailable("bool", "target") })
            Fake.login()
            local h = kick()
            assert.are.same({ "unavailable", "api" }, { h:State() }, via)
            broken = false
            local h2
            if via == "IsAvailable" then
                assert.are.same({ true, "ready" }, { lib:IsAvailable("bool", "target") })
            else
                h2 = kick()
            end
            Fake.cast("target", false)
            known(h)
            assert.are.same({ 1, 1 }, get(h), via)
            assert.are.equal("live", h:State(), via)
            if h2 then
                assert.are.same({ 1, 1 }, get(h2), via)
            end
            assert.are.same({}, Fake.errors)
            Fake.restore()
        end
        boot() -- for after_each
    end)
    -- LHVProbe 0.11.0's second run counted 9 bool firings outside a cast (A 6, B 3; the first run 0), with two casts
    -- ended by a target change: a firing with no cast must never be read as an answer (no value = gone).
    it("never reads an answer without a cast: casts ended by target changes, firings late, every seed", function()
        for seed = 1, 8 do
            boot()
            Fake.login()
            Fake.set("secretlag", seed % 3)
            Fake.set("jitter", 1)
            Fake.set("seed", seed)
            local h = kick()
            local caster = { health = 0.6 }
            W.unit.target = caster
            Fake.tick(12) -- primed
            local d = lib.desyncs
            for n = 1, 6 do
                Fake.cast("target", n % 2 == 0) -- shielded every other cast: both bars fire over the run
                local answered = false
                for _ = 1, 8 + n do
                    Fake.tick(1)
                    local lo = h:Get()
                    if lo ~= nil then
                        assert.is_not_nil(W.unit.target.cast, "an answer with no cast")
                        assert.are.equal(n % 2 == 0 and 0 or 1, lo)
                        answered = true
                    end
                end
                assert.is_true(answered, "seed " .. seed .. " cast " .. n .. " never answered")
                if n % 3 == 0 then
                    W.unit.target = { health = 0.5 } -- the cast ends by a target change: no end event for it
                    Fake.event("PLAYER_TARGET_CHANGED")
                    caster.cast = nil
                else
                    Fake.cast("target", nil)
                end
                assert.are.same({}, get(h))
                for _ = 1, 12 do
                    Fake.tick(1)
                    assert.are.same({}, get(h), "seed " .. seed .. " cast " .. n)
                    assert.are.equal("gone", h:State())
                end
                W.unit.target = caster
                Fake.event("PLAYER_TARGET_CHANGED")
            end
            assert.are.equal(d, lib.desyncs)
            Fake.restore()
        end
        boot() -- for after_each
    end)
end)
