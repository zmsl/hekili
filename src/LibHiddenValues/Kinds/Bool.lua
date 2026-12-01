-- Kinds/Bool.lua: a boolean the client may hide, for a unit token. The caller's read (spec.read, called with the unit
-- every frame the watch is fed) gives true, false, a secret boolean, or anything else for "no value"; what =
-- "interruptible" is a ready-made read: the unit's cast or channel can be interrupted (its notInterruptible, false).
-- A handle reads lo == hi: 1 true, 0 false, nil unknown or no value (State() "gone": nothing cast, no unit).
--
-- The bars (LHVProbe 0.10.0, 2026-12-01, target under the lockdown): C_CurveUtil.EvaluateColorValueFromBoolean turns
-- the boolean, secret or not, into a level that fills a bar ranged 0-1; bar A gets 1 when true and 0.5 when false,
-- bar B the other way, so the bar whose fill rises fires (its anchored child, as for every bar here). One true bar is
-- the answer; neither (not converted yet) or both (a flip half landed) is unknown, never a guess. With no value both
-- rest at the converter's own plain low level (it rounds to 8 bits: 0.5 gives 0.50196), so resting is no change.
-- Measured: notInterruptible secret in every cast frame, bar B fired on 8/8 casts 12-28 ms after the start, no firing
-- outside a cast. Not measured: a shielded cast (bar A firing), a channel's notInterruptible (UnitChannelInfo return
-- 7, from the API reference), UNIT_SPELLCAST_INTERRUPTIBLE / NOT_INTERRUPTIBLE (never seen).
-- A new value (a read giving one after none; for interruptible also a cast's START or INTERRUPTIBLE events, from the
-- event on) reads unknown until a firing lands or SETTLE + 1 frames pass without one (the bars did not change): late firings of the
-- last value are never read as the new one. A value turning into another with no such sign reads the old one until
-- its firings land (h:Latency()). A bad state held SETTLE + 1 frames (a lost firing) primes the source again.
-- A cast's end event (CAST_END) reads the unit at once: nothing there, the answer drops at the event.
--
-- This file wraps lib.sync, lib.feed, lib.decodeSource, lib.decode, lib.reprime, lib.need, lib.event, lib.drive and
-- lib:IsAvailable for bool sources, as Kinds/Aura.lua does; other kinds go through unchanged.
local lib = LibStub and LibStub("LibHiddenValues-1.0", true)
if not (lib and lib.loading) then
    return
end

local HI, LO = 1, 0.5 -- the converter's two levels, on a bar ranged 0-1 (the probe's)
-- A new cast of the unit, or a change of its interruptibility (unit events). One with a secret unit is ignored: it
-- would put every interruptible source in doubt for each cast of the pull. Measured plain on the target with a
-- target-filtered registration (LHVProbe 0.10.0); this unfiltered registration and plate units are unmeasured.
local CAST_EV = {
    UNIT_SPELLCAST_START = true,
    UNIT_SPELLCAST_CHANNEL_START = true,
    UNIT_SPELLCAST_EMPOWER_START = true,
    UNIT_SPELLCAST_INTERRUPTIBLE = true,
    UNIT_SPELLCAST_NOT_INTERRUPTIBLE = true,
}
-- A cast may have ended: the answer drops at the event when the read already gives nothing (a FAILED press while the
-- cast goes on keeps it).
local CAST_END = {
    UNIT_SPELLCAST_STOP = true,
    UNIT_SPELLCAST_CHANNEL_STOP = true,
    UNIT_SPELLCAST_EMPOWER_STOP = true,
    UNIT_SPELLCAST_INTERRUPTED = true,
    UNIT_SPELLCAST_FAILED = true,
}

-- The unit's cast's notInterruptible, else its channel's; nil when it casts nothing.
local function notInterruptible(unit)
    local name, _, _, _, _, _, _, ni = UnitCastingInfo(unit)
    if issecretvalue(name) or name ~= nil then
        return ni
    end
    local _, _, _, _, _, _, cni = UnitChannelInfo(unit)
    return cni
end
local READS = { interruptible = notInterruptible } -- each reads the opposite of its answer: the source swaps the bars

local function validate(spec, h)
    local E = lib.ERR
    local unit, read, what = spec.unit, spec.read, spec.what
    if type(unit) ~= "string" or not unit:match("^%a%w*$") then
        return E.UNIT_INVALID
    end
    if (read == nil) == (what == nil) or (read ~= nil and type(read) ~= "function") then
        return E.READ_INVALID
    end
    if what ~= nil and not READS[what] then
        return E.WHAT_INVALID
    end
    lib.boolRecheck()
    h.unit, h.read, h.what, h.edges, h.top = unit, read or READS[what], what, {}, 1
    h.key = "bool|" .. unit .. "|" .. (what or tostring(read)) -- one source per read function and unit
    if not lib.kinds.bool.units[unit] then
        h.unproven = "unproven"
    end
end

-- The converter's plain rest levels { A's, B's }, read once; false when it is missing, raises or gives no two levels.
local function rests()
    if lib.boolRest == nil then
        local ev = C_CurveUtil and C_CurveUtil.EvaluateColorValueFromBoolean
        local okA, a = pcall(ev, false, HI, LO)
        local okB, b = pcall(ev, true, LO, HI)
        local okH, h = pcall(ev, true, HI, LO)
        local plain = okA and okB and okH and not (issecretvalue(a) or issecretvalue(b) or issecretvalue(h))
        lib.boolRest = plain
                and type(a) == "number"
                and type(b) == "number"
                and type(h) == "number"
                and h > a
                and { a, b }
            or false
    end
    return lib.boolRest
end

-- A failed check is made again on each Watch and IsAvailable (never on State: no retry per frame); a pass is told to
-- the callbacks, and the sources synced, on the next frame.
function lib.boolRecheck()
    if lib.boolRest == false then
        lib.boolRest = nil
        if rests() then
            lib.boolDue = true
            lib.wake()
        end
    end
end

lib.kinds.bool = {
    api = "C_CurveUtil",
    -- the probed token only; player and plates (whose change the library also sees) wait for their own run
    units = { target = true },
    validate = validate,
    why = function()
        return not rests() and "api" or nil
    end,
}

-- The source's handles drop their answer now (h:Get() never gives one the unit or the read no longer has); the sink's
-- unknown call is owed to the next decode.
local function forget(s)
    local hs = s.handles
    for j = 1, #hs do
        local h = hs[j]
        if h.lo ~= nil then
            h.lo, h.hi, h.q, h.owe = nil, nil, lib.UNKNOWN, true
        end
    end
end

local function freeBars(s)
    for k = 2, 1, -1 do
        local i = s.core[k]
        if i then
            lib.barFrame[i]:SetMinMaxValues(0, 2) -- back to the pool's shape
            lib.freeBar(i)
            s.core[k] = nil
        end
    end
end

-- Brings a bool source in line with the capability, its unit and its handles: two bars while it has handles and the
-- kind is ready; fed while a handle is neither paused nor suspended and the unit is there.
local function sync(s)
    s.mode, s.read, s.inv = "bool", s.read or (s.handles[1] and s.handles[1].read), s.what == "interruptible"
    local ready = lib.realised and lib.capOf("bool") == "ready"
    local want = false
    if ready and #s.handles > 0 then
        if s.inv and not lib.castEv then
            lib.castEv = true
            for _, set in ipairs({ CAST_EV, CAST_END }) do
                for ev in pairs(set) do
                    pcall(lib.evf.RegisterEvent, lib.evf, ev) -- the client raises on an event it does not have
                end
            end
        end
        if not s.core[1] then
            for k = 1, 2 do
                local i = lib.allocBar(s, nil)
                if not i then
                    freeBars(s) -- both or none: the handles read "suspended"
                    break
                end
                lib.barFrame[i]:SetMinMaxValues(0, 1)
                s.core[k] = i
            end
        end
        if lib.present(s.unit) then
            s.gone = s.none == true
            for j = 1, #s.handles do
                local h = s.handles[j]
                if not h.paused and lib.served(s, h) then
                    want = true
                    break
                end
            end
        else
            s.gone, s.none, s.has = true, nil, nil
            forget(s)
        end
    else
        freeBars(s)
    end
    if want and not s.active then
        lib.reprime(s)
    end
    s.active = want
    s.dirty = true
    lib.wake()
end

-- One frame of a fed bool source: the read, then both bars (held at rest while priming).
local function feed(s)
    local ok, x = pcall(s.read, s.unit)
    local has = ok and (issecretvalue(x) or x == true or x == false)
    local ev, va, vb = C_CurveUtil.EvaluateColorValueFromBoolean, nil, nil
    if has and s.what then
        va, vb = ev(x, HI, LO), ev(x, LO, HI) -- the ready-made read: a raise here turns the kind off
    elseif has then
        ok, va = pcall(ev, x, HI, LO) -- a caller's read may give a secret non-boolean: unknown, as a raise
        local err = va
        if ok then
            ok, vb = pcall(ev, x, LO, HI)
            err = vb
        end
        if not ok then
            x, has = err, false
        end
    end
    if not ok and not s.readErr then
        s.readErr = true
        lib.report(x) -- the caller's read: reported once, the source reads unknown while it raises
    end
    local none = ok and not has
    if has and not s.has then
        s.mark = lib.frameNo -- a value begins: its firings come from this frame's push
    end
    if has ~= s.has or none ~= s.none then
        s.dirty, s.seen, s.seenFrame = true, GetTime(), lib.frameNo
        if not has then
            forget(s)
        end
    end
    s.has, s.none, s.gone = has, none, none
    local rest, prime, settle = lib.boolRest, lib.barPrime, lib.SETTLE
    for k = 1, 2 do
        local i = s.core[k]
        local p, v = prime[i], rest[k]
        if p > settle + 1 then
            prime[i] = p - 1
        else
            if p == settle + 1 then
                lib.barState[i] = false
            end
            if p > 0 then
                prime[i] = p - 1
            end
            if p == 1 then
                s.dirty, s.seen, s.seenFrame = true, GetTime(), lib.frameNo
            end
            if has and k == 1 then -- never "has and va or vb": va is secret, a truth test on it raises
                v = va
            elseif has then
                v = vb
            end
        end
        lib.barFrame[i]:SetValue(v)
        lib.nPush = lib.nPush + 1
    end
end

-- The source's answer (s.val: 1, 0 or nil) from its bars, once per frame before its handles.
local function decodeSource(s)
    local i, j = s.core[1], s.core[2]
    s.val = nil
    if not i or not s.active or lib.barPrime[i] > 0 then -- unfed bars say nothing (no unit, paused)
        s.run = 0
        return true
    end
    local A, B = lib.barState[i], lib.barState[j]
    local m, settle = s.mark, lib.SETTLE
    local bad = false
    if not s.has then
        bad = A or B -- at rest: a firing still owed, or lost
    elseif m and (s.firedAt or -1) < m and lib.frameNo <= m + settle + 1 then
        s.dirty = true -- a new value: the bars show the last one until a firing lands
    elseif A == B then
        bad = true -- neither (not converted yet) or both (a flip half landed)
    else
        s.mark = nil
        s.val = (A ~= s.inv) and 1 or 0
    end
    if bad then
        s.run = (s.run or 0) + 1
        if s.run > settle + 1 then
            lib.desyncs = lib.desyncs + 1
            lib.reprime(s)
            return true
        end
        s.dirty = true
    else
        s.run = 0
    end
    return true
end

-- The handle's answer and its sink when it changed (one call per handle per frame, as lib.decode).
local function decode(h)
    local s = h.src
    local lo = lib.stateOf(h) == "live" and s.val or nil
    if lo == h.lo and not h.owe then
        return
    end
    local frame = lib.frameNo
    if h.stamp == frame then
        s.dirty = true
        return
    end
    local dir = 0
    if lo and h.lo then
        dir = lo > h.lo and 1 or -1
    end
    local sf = s.seenFrame
    local t = (lo and sf and sf >= frame - 2) and s.seen or GetTime()
    local q = lo and lib.EXACT or lib.UNKNOWN
    h.lo, h.hi, h.t, h.q, h.stamp, h.owe = lo, lo, t, q, frame, nil
    local fn = h.sink
    if fn then
        local ok, err = pcall(fn, h, lo, lo, dir, t, q)
        if not ok and not h.sinkErr then
            h.sinkErr = true
            lib.report(err)
        end
    end
end

-- The wraps -----------------------------------------------------------------------------------------------------------

local baseSync, baseFeed, baseDecodeSource, baseDecode = lib.sync, lib.feed, lib.decodeSource, lib.decode
local baseReprime, baseNeed, baseEvent = lib.reprime, lib.need, lib.event
local baseDrive, baseIsAvailable = lib.drive, lib.IsAvailable

function lib:IsAvailable(kind, ...)
    if kind == "bool" then
        lib.boolRecheck()
    end
    return baseIsAvailable(self, kind, ...)
end

function lib.drive(elapsed)
    if lib.boolDue then -- a converter check passed again: the callbacks and the sources, never from IsAvailable
        lib.boolDue = nil
        lib.capChanged()
    end
    return baseDrive(elapsed)
end

function lib.sync(s)
    if s.kind == "bool" then
        return sync(s)
    end
    return baseSync(s)
end

function lib.feed(s)
    if s.kind == "bool" then
        return feed(s)
    end
    return baseFeed(s)
end

function lib.decodeSource(s)
    if s.kind == "bool" then
        return decodeSource(s)
    end
    return baseDecodeSource(s)
end

function lib.decode(h)
    if h.kind == "bool" then
        return decode(h)
    end
    return baseDecode(h)
end

-- The shared prime (both bars in s.core) and a fresh read after it: the token may name another unit now.
function lib.reprime(s)
    baseReprime(s)
    if s.kind == "bool" then
        s.has, s.none, s.gone, s.mark = nil, nil, false, nil
    end
end

-- A bool source holds two bars (the pool's admission count).
function lib.need(s, add, ...)
    if s.kind == "bool" then
        return (#s.handles > 0 or add) and 2 or 0, 0, 0
    end
    return baseNeed(s, add, ...)
end

function lib.event(event, unit, ...)
    local start = CAST_EV[event]
    if start or CAST_END[event] then
        if issecretvalue(unit) then
            return
        end
        local srcs = lib.sources
        for k = 1, #srcs do
            local s = srcs[k]
            if s.kind == "bool" and s.inv and s.active and s.unit == unit then
                if start then
                    s.mark, s.dirty = lib.frameNo + 1, true -- the next frame's push carries the new cast
                    forget(s) -- h:Get() never gives the last cast's answer for this one
                    lib.wake()
                else
                    local ok, x = pcall(s.read, s.unit)
                    if not (ok and (issecretvalue(x) or x == true or x == false)) then -- the cast is over
                        forget(s)
                        s.has, s.none, s.gone, s.dirty = false, ok, ok, true
                        lib.wake()
                    end
                end
            end
        end
        return
    end
    return baseEvent(event, unit, ...)
end
