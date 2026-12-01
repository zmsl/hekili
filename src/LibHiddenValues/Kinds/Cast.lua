-- Kinds/Cast.lua: the seconds left of a unit's cast or channel, as a band [lo, hi) between the caller's edges (seconds;
-- hi math.huge above the top edge), nil while unknown or while the unit casts nothing (State() "gone"). The band is the
-- bars' firing state. On falls hi is never passed (left < hi after each crossing); lo trails each crossing by the
-- firing lag (median 0.03 s in game, up to 0.22 s seen), no margin guaranteed. At a prime the band rests on every
-- bar's rise firing: a lost or late one reads too low until the overdue check primes again. That check: a band with
-- lo > 0 and a finite hi whose lo crossing is due (t + hi - lo, as the seconds left fall 1 s per s) and has not fired
-- SETTLE + 1 fed frames later primes again (desyncs). Two bands have no due time. The top band (no finite hi) needs
-- the cast's length: bars that stop firing above the top edge keep it, on the "not ending" side. The bottom band (0 to
-- the lowest edge) ends with the end event, not a firing: a prime whose rise firings all come after its SETTLE window
-- reads it too low for the rest of the cast ("about to end"; the fake's lag 5: 1.77 s above hi).
--
-- The bars (LHVProbe 0.11.0 route D, 2026-12-01, target under the lockdown): UnitCastingDuration /
-- UnitChannelDuration give a plain object holding secret values; its EvaluateRemainingDuration(step curve) pushed into
-- a bar fired each edge once as the seconds left fell through it, median 0.025-0.031 s late, 0 misses over 12-15
-- crossings per edge, a channel too. Here each edge is one bar of the shared edges machinery (Bars.lua), its Step
-- curve in seconds (low below the edge, 2 at or above it), fed the object's value every frame the unit casts; nothing
-- is pushed while it casts nothing. A new cast (its START, CHANNEL_START or EMPOWER_START event, or a read finding a
-- cast after none) and a pushback (DELAYED, CHANNEL_UPDATE, EMPOWER_UPDATE) prime the bars again: they hold low, then
-- take the live value, and the source says nothing until a firing came after that push (s.wait). So a cast under
-- every edge at its start, or bars that never fire after a prime, read unknown. A cast's end event (STOP,
-- CHANNEL_STOP, EMPOWER_STOP, INTERRUPTED, FAILED) reads the unit at once: nothing there, the answer drops at the
-- event; a frame whose read finds nothing drops it too. An event with a secret unit is ignored.
-- Not run in game: the bars' rise after a prime (the probe's bars rested above every edge), pushback events, the
-- library's unfiltered event registration, the player and plates.
--
-- This file wraps lib.sync, lib.feed, lib.fire, lib.reprime, lib.priming and lib.event for cast sources, as
-- Kinds/Bool.lua does; other kinds go through unchanged.
local lib = LibStub and LibStub("LibHiddenValues-1.0", true)
if not (lib and lib.loading) then
    return
end

local EPS = 0.0005 -- seconds: the curve's guard point below each edge (the probe's)
local GAP = 0.05 -- seconds: edges closer merge into the lower (3 frames: a late firing cannot swap their order)
local START = { -- a new cast or a new end: the bars prime again
    UNIT_SPELLCAST_START = true,
    UNIT_SPELLCAST_CHANNEL_START = true,
    UNIT_SPELLCAST_EMPOWER_START = true,
    UNIT_SPELLCAST_DELAYED = true,
    UNIT_SPELLCAST_CHANNEL_UPDATE = true,
    UNIT_SPELLCAST_EMPOWER_UPDATE = true,
}
local STOP = { -- the cast may have ended (a FAILED press while it goes on keeps it)
    UNIT_SPELLCAST_STOP = true,
    UNIT_SPELLCAST_CHANNEL_STOP = true,
    UNIT_SPELLCAST_EMPOWER_STOP = true,
    UNIT_SPELLCAST_INTERRUPTED = true,
    UNIT_SPELLCAST_FAILED = true,
}
lib.castCurves = lib.castCurves or {} -- one per edge in seconds, shared

local function curve(e)
    local c = lib.castCurves[e]
    if not c then
        c = C_CurveUtil.CreateCurve()
        c:SetType(Enum.LuaCurveType.Step)
        c:AddPoint(0, lib.LOW)
        c:AddPoint(e - EPS, lib.LOW)
        c:AddPoint(e, 2)
        lib.castCurves[e] = c
    end
    return c
end

-- The unit's cast's duration object, else its channel's; nil when it casts nothing. A secret object cannot be called:
-- it raises here, which turns the kind off.
local function object(unit)
    local d = UnitCastingDuration(unit)
    if not issecretvalue(d) and d == nil and UnitChannelDuration then
        d = UnitChannelDuration(unit)
    end
    if issecretvalue(d) then
        error("LibHiddenValues: a cast's duration object is secret")
    end
    return d
end

local cur -- the object of the cast source being fed, for its bars' reads (lib.feed)

local function validate(spec, h)
    local E = lib.ERR
    local unit, edges = spec.unit, spec.edges
    if type(unit) ~= "string" or not unit:match("^%a%w*$") then
        return E.UNIT_INVALID
    end
    if edges ~= nil and type(edges) ~= "table" then
        return E.EDGES_INVALID
    end
    if edges == nil or #edges == 0 then
        return E.EDGES_REQUIRED
    end
    local list = {}
    for i = 1, #edges do
        local e = edges[i]
        if type(e) ~= "number" then
            return E.EDGES_INVALID
        end
        if not (e > 0.01 and e < math.huge) then
            return E.EDGES_OUT_OF_RANGE
        end
        list[i] = e
    end
    table.sort(list)
    local out = {}
    for i = 1, #list do
        if #out == 0 or list[i] - out[#out] >= GAP then
            out[#out + 1] = list[i]
        end
    end
    h.unit, h.edges, h.top, h.single = unit, out, math.huge, #out == 1
    if not lib.kinds.cast.units[unit] then
        h.unproven = "unproven"
    end
end

lib.kinds.cast = {
    api = "UnitCastingDuration",
    units = { target = true }, -- the probed token only
    validate = validate,
    curve = curve,
    read = function(_, c)
        return cur:EvaluateRemainingDuration(c)
    end,
}

-- The wraps -----------------------------------------------------------------------------------------------------------

local baseSync, baseFeed, baseFire, baseReprime = lib.sync, lib.feed, lib.fire, lib.reprime
local basePriming, baseEvent = lib.priming, lib.event

-- The shared sync (bars per edge, fed while the unit is there), then the kind's own gone: no cast is no answer.
function lib.sync(s)
    if s.kind ~= "cast" then
        return baseSync(s)
    end
    if not lib.castLeftEv and lib.realised and #s.handles > 0 then
        lib.castLeftEv = true
        for _, set in ipairs({ START, STOP }) do
            for ev in pairs(set) do
                pcall(lib.evf.RegisterEvent, lib.evf, ev) -- the client raises on an event it does not have
            end
        end
    end
    baseSync(s)
    s.gone = s.gone or not s.has
end

-- One frame of a fed cast source: the read once, then every bar through it while the unit casts.
function lib.feed(s)
    if s.kind ~= "cast" then
        return baseFeed(s)
    end
    local d = object(s.unit)
    local has = d ~= nil
    if has ~= (s.has == true) then
        s.has, s.dirty = has, true
        if has then
            lib.reprime(s) -- a cast seen with no start event (its event primed already: the same frame, no cost)
        else
            lib.forget(s)
        end
    end
    s.gone = not has
    if has then
        local now, hs = GetTime(), s.handles
        for j = 1, #hs do
            local h = hs[j]
            -- lo's crossing is due by t + hi - lo (1 s per s); SETTLE + 1 fed frames past it without a firing: lost.
            -- Frames, not seconds: a hitch jumps the clock before the push that would tell the crossing.
            if h.lo and h.lo > 0 and h.hi < math.huge and now - h.t > h.hi - h.lo then
                h.late = (h.late or 0) + 1
                if h.late > lib.SETTLE + 1 then
                    h.late = nil
                    lib.desyncs = lib.desyncs + 1
                    lib.reprime(s)
                    break
                end
            else
                h.late = nil
            end
        end
        cur = d
        baseFeed(s)
        cur = nil
    end
end

-- A counted firing (after the prime's live push) ends the wait.
function lib.fire(i)
    local s = lib.barSrc[i]
    if s ~= nil and s.kind == "cast" and lib.barPrime[i] <= lib.SETTLE then
        s.wait = nil
    end
    return baseFire(i)
end

function lib.reprime(s)
    baseReprime(s)
    if s.kind == "cast" then
        s.wait = true
    end
end

function lib.priming(s, h)
    return s.wait == true or basePriming(s, h)
end

function lib.event(event, unit, ...)
    local start = START[event]
    if (start or STOP[event]) and not issecretvalue(unit) then
        local srcs = lib.sources
        for k = 1, #srcs do
            local s = srcs[k]
            if s.kind == "cast" and s.active and s.unit == unit then
                if start then
                    lib.reprime(s)
                else
                    local ok, d = pcall(object, unit)
                    if not ok then -- outside the feed: only this kind goes off
                        lib.feeding = "cast"
                        lib.fail(d)
                        break
                    end
                    if d == nil then -- the cast is over
                        lib.forget(s)
                        s.has, s.gone, s.dirty = false, true, true
                        lib.wake()
                    end
                end
            end
        end
    end
    return baseEvent(event, unit, ...)
end
