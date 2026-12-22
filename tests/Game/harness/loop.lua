-- tests/Game/harness/loop.lua (headless loop design §2, §4): stock Hekili pressing its own first icon against the
-- harness's world. Two instances in lockstep on one world (§2.2): ours, reading the Forever client the observer
-- encodes, and the oracle, reading a secret-free client (k.plain, design §4/D4) with the target's health rows raw.
-- Run A: ours drives, the oracle shadows; run B: the same seed, a fresh world, the oracle drives (§2.3).
-- Class-neutral (the boundary rule): the content passes the character, the pack, the press resolution, the usability
-- answers, the true power gain per hit (content.gain, for the content's power type), the world's knobs and the debuff
-- list.
local ab = require("Game.harness.ab")
local headless = require("Game.harness.headless")
local observer = require("Game.harness.observer")
local scenarios = require("Game.harness.scenarios")
local drive = require("Game.harness.drive")
local fake = require("Game.State.helpers.fake_api")
local flicker = require("Game.harness.flicker")
local timing = require("Game.harness.timing")
local rng = require("Game.harness.rng")
local edgestats = require("Game.harness.edgestats")
local fake_lhv = require("Game.harness.fake_lhv")
local ttd_rig = require("Game.harness.ttd_rig")
local world = require("Game.harness.world")

local M = {}

-- [class data] = its item categories (world.itemCategories), built once per class table
local itemGroups = setmetatable({}, { __mode = "k" })

--- The press of `key` of class data `class` when it is an item in a category (an on-use trinket: lane gear-1b), else
--- nil (the content resolves it): its use spell's cast (its first `copy`; no spell cooldown, the item's is answered
--- through C_Item), off the GCD, free, the item's cooldown and its category's hold (W.itemUse) in its effect.
function M.itemPress(class, key)
    local groups = itemGroups[class] or world.itemCategories(class)
    itemGroups[class] = groups
    local group = groups[key]
    if not group then
        return nil
    end
    local a = class.abilities[key]
    local copy, cd = a.copy, tonumber(a.cooldown) or 0
    return {
        spell = type(copy) == "table" and copy[1] or copy,
        cost = 0,
        offGcd = true,
        effect = function(W, e)
            e.cdUntil[key] = W.t + cd
            W.itemUse(e, key, group, cd)
        end,
    }
end

--- The spell IDs of the aura ability `key`'s cooldown waits for (the pack's `cooldownAfter`: cooldown on event), or nil.
function M.heldBy(class, key)
    local aura = class.auras[class.abilities[key].cooldownAfter or false]
    if not aura then
        return nil
    end
    local ids = { aura.id }
    for _, id in ipairs(type(aura.copy) == "table" and aura.copy or { aura.copy }) do
        ids[#ids + 1] = id
    end
    return ids
end

-- (ttd arms, lane B8) A fight's time-to-die row: of the in-combat polls, how many answered (not 3600: the library
-- live), and against the kill's time (killAt, the world's clock; nil: no kill, no error) the absolute error of each
-- answer in seconds and relative to the truth: median and p90, and the share of them short of the truth (an end-of-fight
-- line fires early). A record-only line for .ab/ttd.tsv, the pack first (parallel files share the file).
local UNKNOWN = 60 * 60 -- the core's unknown time to die (Targets.lua FOREVER)
local function pct(t, q)
    if #t == 0 then
        return 0
    end
    table.sort(t)
    return t[math.max(1, math.ceil(q * #t))]
end
function M.ttdRow(r, killAt, seed, pack)
    local err, rel, short = r.err, r.rel, 0
    for k = 1, r.polls do
        local est, tc = r[k], r[-k]
        if est < UNKNOWN then
            r.live = r.live + 1
            if killAt and killAt > tc then
                local truth = killAt - tc
                err[#err + 1] = math.abs(est - truth)
                rel[#rel + 1] = math.abs(est - truth) / truth
                short = short + (est < truth and 1 or 0)
            end
        end
    end
    return ("%s seed %d polls %d live %d scored %d err med %.2f p90 %.2f rel med %.2f p90 %.2f short %.2f"):format(
        tostring(pack),
        seed,
        r.polls,
        r.live,
        #err,
        pct(err, 0.5),
        pct(err, 0.9),
        pct(rel, 0.5),
        pct(rel, 0.9),
        #err > 0 and short / #err or 0
    )
end

-- (mobHealths worlds, lane h-hw) The multi-life row: the core's fight_remains and the target's time_to_die at each
-- in-combat poll (r[k] = { fr, tt, tc, guid }), each against its truth: fight_remains against the last death
-- (W.killAt), the target's against that mob's own death (its diedAt). Per figure: polls answered (under UNKNOWN), those
-- scored (a truth ahead), the absolute error's median and p90 in seconds and the share short of the truth. Record-only;
-- `deaths` lists each life's end from the pull, `ens` the most enemies the core counted.
local function figure(label, got, truths, tcs)
    local err, live, short = {}, 0, 0
    for k = 1, #got do
        local est, truth = got[k], truths[k]
        if est < UNKNOWN then
            live = live + 1
            if truth and truth > tcs[k] then
                local left = truth - tcs[k]
                err[#err + 1] = math.abs(est - left)
                short = short + (est < left and 1 or 0)
            end
        end
    end
    return ("%s live %d scored %d err med %.2f p90 %.2f short %.2f"):format(
        label,
        live,
        #err,
        pct(err, 0.5),
        pct(err, 0.9),
        #err > 0 and short / #err or 0
    )
end
function M.ttdmRow(r, W, seed, pack, arm)
    local died = {}
    for _, e in ipairs(W.ents) do
        if e.kind == "mob" then
            died[e.guid] = e.diedAt
        end
    end
    local fr, tt, tcs, ft, ftt = {}, {}, {}, {}, {}
    for k = 1, #r do
        local p = r[k]
        fr[k], tt[k], tcs[k], ft[k], ftt[k] = p[1], p[2], p[3], W.killAt, died[p[4]]
    end
    local deaths = {}
    for _, e in ipairs(W.ents) do
        if e.kind == "mob" then
            deaths[#deaths + 1] = e.diedAt and ("%.1f"):format(e.diedAt - M.PULL) or "-"
        end
    end
    return ("%s arm %s seed %d polls %d ens %d deaths %s %s | %s"):format(
        tostring(pack),
        arm,
        seed,
        #r,
        r.ens or 0,
        table.concat(deaths, "/"),
        figure("fight_remains", fr, ft, tcs),
        figure("target.ttd", tt, ftt, tcs)
    )
end

-- (bands arms) The containment check of one drain (LibHiddenValues integration design 5.4, L1666 a): at every fold the
-- true value (the fake library's pushes, lhv:TruthAt) lies inside the band the family applied. A channel a family reads
-- (Sources/Bands.lua's I.bandUsed rose since the last check; b.used starts at the run's start) is checked against what
-- it applied (I.bandUsedLo/Hi); a channel no family has read since the build against the band the belief logged
-- (I.bandLo/Hi) while live, as a living target's live band is (the count is the family's own: it excuses no drain); any
-- other channel a family reads that applied nothing this drain (a corpse's band, ignored) is not checked.
-- run.bands: checked = held (the truth at the fold, the poll's clock, inside) + lagged (outside at the fold,
-- inside no longer ago than the library's Latency: at that age, or at the band's own stamp I.bandT if newer; the stamp
-- alone is no age, a still value's is old until it changes) + missed (neither: a wrong channel, unit, stamp or applied
-- band, a frozen one, or a band logged while not live; the first five in misses); live (checks by channel).
-- est: what the target's family made of its band (VS.Health("target"), clipped), checked apart from the band at each
-- drain it applied one or the living target had one live. outside: its interval excludes the truth, unless the band
-- lagged and the interval lies no farther from the truth than that band. Its estimate (what a `target.health.pct` line
-- reads): n = within (one cell, 0.01, of the truth at the fold: every threshold line reads as the truth does unless the
-- truth lies within one band of it) + lagged (beyond, the band lagged and the estimate no farther than its middle) +
-- floored (the truth under the family's live-target floor, the estimate that floor) + off; offs: the first five off or
-- outside; worst.
-- On a power also (re-review H3, H4): applied, whether this drain applied it, and the branches the order arms are for:
-- late, the drains a spend's paid low end alone held the band back (a stamp newer than our change that cannot show the
-- spend: review I3); shown, the gains the band had risen by before they were heard (review I4: the rise consumed).
-- (the aura-bands arm) an aura watch's placement, as the real library answers it (Cdm.lua statusOf): true when a
-- Tracked Buffs or Tracked Bars entry names the spell; else cdm-not-tracked when any entry names it, not-in-cdm when
-- none does. shortcut: an entry placed only in Essential/Utility reads cdm-not-tracked (the library: cdm-cooldown-only);
-- Bands.lua moves on not-in-cdm only, so only the snapshot text differs.
local function names(info, spell)
    if info.spellID == spell or info.overrideSpellID == spell then
        return true
    end
    for _, l in ipairs(info.linkedSpellIDs or {}) do
        if l == spell then
            return true
        end
    end
    return false
end
function M.auraPlacement(viewer, spell)
    for c = 2, 3 do -- Tracked Buffs, Tracked Bars
        for _, id in ipairs(viewer.sets[c]) do
            if names(viewer.infos[id] or {}, spell) then
                return true
            end
        end
    end
    for _, info in pairs(viewer.infos) do
        if names(info, spell) then
            return "cdm-not-tracked"
        end
    end
    return "not-in-cdm"
end

local BAND_EPS, CELL = 1e-9, 0.01
local LATENCY = fake_lhv.DEFAULTS.latency * fake_lhv.DEFAULTS.frame
local HOLD = fake_lhv.DEFAULTS.hold * fake_lhv.DEFAULTS.frame
local function away(x, lo, hi) -- how far x lies outside [lo, hi]
    return math.max(lo - x, x - hi, 0)
end
function M.bandCheck(run, H, lhv)
    local VI, b = H.ns.VirtualStateInternal, run.bands
    local now = H.ctl.now
    for ch, on in pairs(VI.bandLive) do
        local used = VI.bandUsed[ch] or 0
        local applied = used > 0 and used ~= (b.used[ch] or 0)
        b.used[ch] = used
        if ch > 0 then
            local res = VI.res
            b.applied[ch] = applied
            local at, by = res.bandAt[ch], res.roseBy[ch]
            if on and res.bandOn[ch] and not applied and at > res.shiftT[ch] and at >= res.stepT[ch] then
                b.late = b.late + 1
            end
            if by == 0 and (b.rose[ch] or 0) > 0 then
                b.shown = b.shown + 1
            end
            b.rose[ch] = by
        end
        local alive = ch < 0 and on and (lhv:TruthAt("health", "target", nil, now) or 0) > 0
        if applied or alive or (on and used == 0) then
            local kind, unit, pt = "health", ch < 0 and "target" or "player", nil
            if ch > 0 then
                kind, pt = "power", VI.res.type[ch]
            end
            local lo, hi = VI.bandLo[ch], VI.bandHi[ch]
            if applied then
                lo, hi = VI.bandUsedLo[ch], VI.bandUsedHi[ch]
            end
            local function value(v, m)
                return v and (kind == "health" and v / m or v) -- nonzero: a health push carries its max
            end
            local function inside(x)
                return x and x >= lo - BAND_EPS and x <= hi + BAND_EPS
            end
            local truth = value(lhv:TruthAt(kind, unit, pt, now))
            b.checked, b.live[ch] = b.checked + 1, (b.live[ch] or 0) + 1
            local atFold, lagged = inside(truth), false
            if atFold then
                b.held = b.held + 1
            elseif inside(value(lhv:TruthAt(kind, unit, pt, math.max(VI.bandT[ch], now - LATENCY)))) then
                b.lagged, lagged = b.lagged + 1, true
            else
                b.missed = b.missed + 1
                if #b.misses < 5 then
                    b.misses[#b.misses + 1] = ("%s at %.3f: band %s-%s, truth %s"):format(
                        ch,
                        now,
                        lo,
                        hi,
                        tostring(truth)
                    )
                end
            end
            if (applied or alive) and ch < 0 and truth then
                local e, h = b.est, H.ns.VirtualState.Health("target", now)
                local est, floor = h.est, VI.TARGET_HEALTH_FLOOR
                local d, out = math.abs(est - truth), away(truth, h.lo, h.hi)
                local bad = out > BAND_EPS and not (lagged and out <= away(truth, lo, hi) + BAND_EPS)
                e.n, e.worst = e.n + 1, math.max(e.worst, d)
                if bad then
                    e.outside = e.outside + 1
                end
                if d <= CELL + BAND_EPS then
                    e.within = e.within + 1
                elseif lagged and d <= math.abs((lo + hi) / 2 - truth) + BAND_EPS then
                    e.lagged = e.lagged + 1
                elseif truth < floor and math.abs(est - floor) <= BAND_EPS then
                    e.floored = e.floored + 1
                else
                    e.off, bad = e.off + 1, true
                end
                if bad and #e.offs < 5 then
                    e.offs[#e.offs + 1] = ("%.3f: est %.4f [%.4f, %.4f] truth %.4f band %s-%s"):format(
                        now,
                        est,
                        h.lo,
                        h.hi,
                        truth,
                        lo,
                        hi
                    )
                end
            end
        end
    end
end

--- A run's M.bandCheck counts, empty.
function M.newBands()
    return {
        checked = 0,
        held = 0,
        lagged = 0,
        missed = 0,
        live = {},
        misses = {},
        used = {},
        applied = {},
        rose = {},
        late = 0,
        shown = 0,
        est = { n = 0, within = 0, lagged = 0, floored = 0, off = 0, outside = 0, worst = 0, offs = {} },
    }
end

--- A run's "power" row, empty (re-review H4: M.powerPoll, M.powerLine).
function M.newPower()
    return {
        n = 0,
        over = 0,
        under = 0,
        underHeld = 0,
        err = 0,
        live = 0,
        applied = 0,
        moves = 0,
        scale = nil,
        regE = 0,
    }
end

--- One in-combat poll of driver `st`'s belief of power `pt` against the truth before this poll's press (run.preTruth):
--- the floor over it and the top under its whole points (by M.LO_EPS: the client and an exact band read whole points,
--- the world keeps fractions), the error, the band live and applied, the step scale and the regen. `underHeld` (L2400):
--- the top under the truth from before the library's hold too, while a band is live (it cannot show a younger gain).
--- `replay`: a replay's poll, which the gate's run.loOver never counts.
function M.powerPoll(run, st, pt, now, replay)
    local VI = st.H.ns.VirtualStateInternal
    local res = VI and VI.res
    local r = res and res.slotOf and res.slotOf[pt]
    if not r then
        return
    end
    local p, v, truth = run.power, st.H.ns.VirtualState.Power(pt, now), run.preTruth
    p.n, p.err = p.n + 1, p.err + math.abs(v.est - truth)
    if v.lo > truth + M.LO_EPS then
        p.over = p.over + 1
        if not replay then
            run.loOver = run.loOver + 1
        end
    end
    if v.hi < math.floor(truth) - M.LO_EPS then
        p.under = p.under + 1
        local was = st.lhv and VI.bandLive[r] and st.lhv:TruthAt("power", "player", pt, now - HOLD)
        if not was or v.hi < math.floor(was) - M.LO_EPS then
            p.underHeld = p.underHeld + 1
        end
    end
    if st.lhv and VI.bandLive[r] then
        p.live = p.live + 1
        p.applied = p.applied + (run.bands.applied[r] and 1 or 0)
    end
    if p.scale and res.scale[r] ~= p.scale then
        p.moves = p.moves + 1
    end
    p.scale, p.regE = res.scale[r], res.regE[r]
end

--- The "power" row of a run (written in every arm, ab.record): M.powerPoll's counts, then M.bandCheck's branches.
function M.powerLine(run)
    local p, b = run.power, run.bands
    local line = "polls %d lo over %d hi under %d abs err %.3f live %d applied %d scale %.3f (%d moves) regE %.3f"
    return (line .. " held late %d shown %d hi under past hold %d"):format(
        p.n,
        p.over,
        p.under,
        p.err / math.max(1, p.n),
        p.live,
        p.applied,
        p.scale or 0,
        p.moves,
        p.regE,
        b.late,
        b.shown,
        p.underHeld
    )
end

--- (L1805) The "health" row of driver `st`'s run: the player-health band's holds begun and readings dropped this fight
--- (Families/Player.lua I.healthHolds, I.healthSnaps), the Defensives-toggle abilities shown first in Primary in combat
--- (ticks) and pressed, and (L1808) the combat ticks the Defensives display showed one (the driver presses Primary only).
function M.healthLine(run, st)
    local VI = st.H.ns.VirtualStateInternal
    local abilities = st.H.Hekili.Class.abilities
    local function shielded(key)
        local a = key and abilities[key]
        return a and a.toggle == "defensives" or false
    end
    local shown, pressed = 0, 0
    for n = 1, run.combat do
        if shielded(run.ours[n]) then
            shown = shown + 1
        end
    end
    for key, k in pairs(run.pressedBy) do
        if shielded(key) then
            pressed = pressed + k
        end
    end
    return ("holds %d snaps %d defensives shown %d pressed %d in Defensives %d"):format(
        (VI and VI.healthHolds or 0) - st.holds0,
        (VI and VI.healthSnaps or 0) - st.snaps0,
        shown,
        pressed,
        run.defShown or 0
    )
end

--- An order arm's extra cycles (ab.lua `midPoll`, re-review H3): `after` s into each delay knobs k make (observer.delays).
function M.newMidPolls(after, k, us)
    return { after = after, k = k, us = us, seen = 0, at = {} }
end

--- Before the poll at T: runs the world up to it event by event, and `step`s every instance at each extra cycle due on
--- the way. A cast is found when the world makes it, at a press or between two polls (a hard cast's end, a strike's
--- swing).
function M.midPolls(mid, W, T, step)
    local at = mid.at
    while true do
        while mid.seen < #W.truth do
            mid.seen = mid.seen + 1
            if observer.delays(mid.k, mid.us, W.truth, mid.seen) then
                at[#at + 1] = W.truth[mid.seen].t + mid.after
            end
        end
        local nextT = W.q[1] and W.q[1].t
        if nextT and nextT < T and not (at[1] and at[1] < nextT) then
            W.run(nextT)
        elseif at[1] and at[1] < T then
            step(table.remove(at, 1))
        else
            return
        end
    end
end

M.VERDICT_ARM = {} -- the verdict arms (ab.VERDICT; a -novd twin by its base name): their layout line adds `wrong`
for _, name in ipairs(ab.VERDICT) do
    M.VERDICT_ARM[name] = true
end

--- The truth check of one tick (`vt` = { VI, seen }): each key whose verdict count rose since the last tick is a close
--- folded in this tick's drain; one of an aura the world still has on that unit (us, or our target now) counts in
--- run.verdictsWrong[u]. The belief's per-fight reset (a count falling) resets the tally with it.
function M.verdictTruth(vt, run, us, t)
    local VI = vt.VI
    for k, n in pairs(VI.presenceVerdict) do
        local was = vt.seen[k] or 0
        if n < was then
            run.verdictsWrong[1], run.verdictsWrong[2] = 0, 0
        elseif n > was then
            local u = k > VI.AURA_UNIT and 2 or 1
            if M.auraUp(u == 1 and us or us.target, VI.def.auraIds[k - (u - 1) * VI.AURA_UNIT], t) then
                run.verdictsWrong[u] = run.verdictsWrong[u] + n - was
            end
        end
        vt.seen[k] = n
    end
end

--- Whether `e` (an entity, or nil) carries one of `ids` (a belief aura's IDs) at world time `t` (expires 0: none); a
--- dead mob carries none (the world leaves its auras to expire).
function M.auraUp(e, ids, t)
    for _, id in ipairs((e and not e.dead) and ids or {}) do
        local a = e.auras[id]
        if a and (a.stacks or 1) > 0 and (a.expires == 0 or a.expires > t) then
            return true
        end
    end
    return false
end

-- The CPU calibration (pack_gate.CPU_RATIO): a fixed pure-Lua workload, hash reads through a metatable chain over a
-- preallocated working set (the engine's state reads, in miniature), timed in the same process before every
-- M.CAL_EVERY-th counted tick, so load that slows the engine through shared cores and cache slows it too, and a load
-- that changes during a fight changes the calibration of the ticks it slows. About 6 ms here alone; allocates nothing.
local CAL_N, CAL_ROUNDS = 4096, 30
local calSet = {}
do
    local meta = { __index = { x = 1, y = 2 } }
    for i = 1, CAL_N do
        calSet[i] = setmetatable({ a = i, b = 2 * i }, meta)
    end
end

-- 50 ticks of a ~6 ms pack (0.3 s) per ~6 ms calibration: about 2% more process time, outside the timed ticks.
M.CAL_EVERY = 50

--- The calibration workload's process CPU time, in ms (and its checksum, so no step is dead code).
function M.calibrate()
    local c0, sum = os.clock(), 0
    for _ = 1, CAL_ROUNDS do
        for i = 1, CAL_N do
            local t = calSet[i]
            sum = sum + t.a + t.x + t.y - t.b
        end
    end
    return (os.clock() - c0) * 1000, sum
end
-- LuaJIT compiles this tight loop to ~1 ms (6.8 ms on PUC) while the engine's code gains far less, which would inflate the
-- ratio about 3x: keep the calibration interpreted, the yardstick for "engine cost per interpreted read".
local luajit = rawget(_G, "jit")
if luajit then
    luajit.off(M.calibrate, true)
end

--- Each tick's ms (`cpu`) over its window's calibration: tick i's window is ceil(i / `every`), `cals[w]` timed just
--- before that window's first tick. Appended to `out` (a new list if nil), which is returned.
function M.ratios(cpu, cals, every, out)
    out = out or {}
    for i, ms in ipairs(cpu) do
        out[#out + 1] = ms / cals[math.floor((i - 1) / every) + 1]
    end
    return out
end

-- Bytes per Update (reported, never gated): every this many counted ticks, one cycle with the collector stopped. A
-- running collector's sweep inside a cycle makes the delta negative; stopping it on every tick would keep the timed
-- cycles from doing any collection at all.
M.BYTES_EVERY = 8

M.TICK = 0.2 -- 5 Hz, the in-game combat rate (D1); o.hz = 10 the option
-- A poll at t owns the world's events due up to t + TIE: a float sum (a swing chain's 170.0000000000002) lands on its
-- poll, paid before that poll's press and fed at it (L1281 a); under replay.EPS, a log line's place in its timestamp
M.TIE = 1e-9
-- One client frame per wowsims timestamp (L1793): event times within this of the last one fed share a frame. A replay
-- puts a timestamp's lines replay.EPS (1e-6) apart (up to 30 lines in the checked-in logs, so chained, not a window) and
-- its timestamps 0.01 s apart (the log's grain); far under observer.FRAME (1e-4) and a real frame (~16 ms)
M.SAME_FRAME = 1e-5
M.REACT = 0.05 -- a first icon whose wait is at most this is shown as ready: pressed

--- Ready while short (the owner's rule, dim never promote): an icon pressed as ready with the truth before the press
--- under its cost and nothing in flight whose spend explains it. The frames read after the press, so they can't see it.
function M.readyShort(pre, p, us, t)
    return (p.cost or 0) > pre and (us.castUntil or 0) <= t and us.gcdUntil <= t + 1e-9
end

--- Held while ready, the mirror: our first icon (queue `q`) waits past `react` while the truth `pre` covers its cost
--- and the oracle shadow (queue `q2`, the same tick) shows the same icon ready. The cost is the oracle's pricing
--- (q2.cost, the pack's cost in the truth instance; 0 for another resource, so a cooldown wait counts too).
function M.heldReady(q, q2, react, pre)
    local key = q.name[1]
    return key and q.time[1] > react and not M.unmatched(key, q2, react) and (q2.cost[1] or 0) <= pre or false
end
--- The floor above the truth (L1504, the danger mirror of readyShort): run A's believed floor `lo` over the world's
--- power at the same poll, before that poll's press (the frames' truth reads after it), by more than M.LO_EPS. A run
--- of our driver alone counts it too (run.loOver: tests/Forever/loop_bands_spec.lua's ratchets), run B and a replay
--- never (M.powerPoll).
M.LO_EPS = 0.05
M.PULL = 3 -- the world starts this long before the pull, the target selected (precombat presses)
M.GAP = 30 -- out of combat between two fights on one boot (consecutive pulls)
-- The display-side hold experiment (flicker.hold) on our instance's shown queue: o.hold, else this switch (off)
M.HOLD = os.getenv("HEKILI_LOOP_HOLD") == "1"
-- The shipped steady icons (Engine/Output.lua, always on for players) on our instance: o.steady, else this switch
-- (1, what players see, so the gates and make accuracy measure it; the oracle shadow stays plain). o.steady is true (hold 1) or the updates to hold (1 to 3); HEKILI_LOOP_STEADY=N sets the switch to N, 0 off.
M.STEADY = tonumber(os.getenv("HEKILI_LOOP_STEADY")) or os.getenv("HEKILI_LOOP_HOLD") == "3" or 1
-- The oracle's facade rows answered by the client (§4's override): the target's health, and the debuff row Hekili's
-- aura scan reads (raw since VirtualState counted a modelled stack on top of a plain read that arrived before the
-- cast's drain, fixed in Auras.lua's I.AuraModel and pinned in loop_warrior_spec). The buff row stays VirtualState's: our
-- forms become buffs in the belief, and the client's list does not hold them.
M.RAW = { "UnitHealth", "UnitHealthMax", "C_UnitAuras.GetDebuffDataByIndex" }

-- The class setups' setting values for wowsims's scenario, by class token and spec key (written on each instance's
-- profile after its boot, M.applySettings): the content side's table, so this file names no class or key.
M.SETTINGS = require("Forever.helpers.harness_settings")

--- Writes M.SETTINGS's values for instance `H`'s class on its profile, under each priority of each listed spec, through
--- the settings store; then the effective values and the belief's copy follow.
function M.applySettings(H)
    local hk = H.Hekili
    local kit = hk.Class.kit
    local Engine = hk.Engine
    for key, values in pairs(kit and M.SETTINGS[kit.token] or {}) do
        local spec = assert(kit.specs[key], "loop.SETTINGS: no spec " .. key)
        local sp = rawget(hk.DB.profile.specs, spec.id)
        for name, pack in pairs(hk.DB.profile.packs) do
            if type(pack) == "table" and pack.spec == spec.id then
                for k, v in pairs(values) do
                    local entry = assert(H.ns.SettingEntry(spec.id, k), "loop.SETTINGS: no setting " .. k)
                    assert(Engine.SetSetting(sp, entry, H.ns.PackID(name), v))
                end
            end
        end
    end
    hk:SettingsChanged()
end

--- Boots the two instances for `content` (one boot per busted block, §1.3): { content, us, oracle }. `content`:
--- character(), PACK, resolve(key, H, e) (`e`: the world's us at the press, its auras now), usable(H), gain(pt, hand, amount, flag, character) (what a landed wound of ours
--- pays in power type `pt`, the character's), WORLD (scenario knobs), uptime(H); optional OBSERVE (observer knobs over
--- the loop's: another power's reads, the forms), SCENARIO (default "sim": the harness's setting values, M.SETTINGS,
--- wowsims's scenario; "game" leaves both instances on the in-game defaults).
function M.new(content)
    local L = { content = content }
    local character = content.character()
    L.form, L.power = character.form, character.power
    local pt = L.power.type
    L.gain = function(hand, amount, flag) -- the swing-paid power is the character's (scenarios.world's `pt`)
        return content.gain(pt, hand, amount, flag, character)
    end
    L.us = headless.new({ character = character, pack = content.PACK })
    L.oracle = headless.new({ character = character, pack = content.PACK, raw = M.RAW })
    if (content.SCENARIO or "sim") ~= "game" then
        M.applySettings(L.us)
        M.applySettings(L.oracle)
    end
    -- the raw rows (M.RAW) take the player's health too, which State.lua does arithmetic on: the oracle reads the
    -- truth, plain in combat (ours is secret there, owner L1461)
    L.oracle.ctl.healthPlain = true
    -- the core's missable tracker (Spec/Abilities.lua trackMisses) off in the oracle: its raw debuff row is the truth,
    -- and a SPELL_MISSED its belief synthesized from another source's avoid would remove a debuff that row shows
    for _, spec in pairs(L.oracle.Hekili.Class.specs) do
        for id in pairs(type(spec) == "table" and spec.missAura or {}) do
            spec.missAura[id] = nil
        end
    end
    for _, H in ipairs({ L.us, L.oracle }) do
        H.ctl.inRange.target = true -- a world without positions (no W.distance): every target in range
    end
    L.answers = content.usable(L.oracle)
    L.uptime = content.uptime(L.oracle)
    return L
end

-- Fires the client events `obs` releases up to world time `t` into instance `H`, each at its own time (base + t);
-- a cooldown's start, an aura's expiry, a totem's start and our cast bar (ms) move to the instance's clock.
-- Each event time is its own client frame (L1793), times within M.SAME_FRAME of the last one fed sharing it (one
-- wowsims timestamp): a frame (headless.frame) runs after one time's events, before the next time's, and after the
-- last time's unless the poll's cycle covers it (its own frame). `sub`: a step inside the poll (step's world walk);
-- the last time's frame is left open and returned, for the next stop's feed (`open`) to run or join. A staged cast thus
-- folds before a later time's Direct row.
local function feed(H, obs, t, base, sink, sub, open)
    local s = obs.s
    local first, last = obs.step(t + M.TIE) -- the poll's tie, as step runs the world (M.TIE)
    local ctl = H.ctl
    local prev = open
    for i = first, last do
        local at = base + math.min(s.t[i], t) -- a tied event at the poll: the instance's clock never steps back
        if prev and at > prev + M.SAME_FRAME then
            headless.frame(H, prev)
        end
        prev = prev and prev > at and prev or at
        ctl.now = prev
        local ev = s.ev[i]
        if ev:byte(1) == 64 then -- "@"
            local a1, a2, a3, a4 = s.a1[i], s.a2[i], s.a3[i], s.a4[i]
            if (ev == "@casting" or ev == "@channel") and a1 then -- gap BD: the bar was on the world's clock
                a1, a2 = a1 + base * 1000, a2 + base * 1000
            elseif (ev == "@cooldown" or ev == "@itemCooldown") and type(a2) == "number" and a2 > 0 then
                a2 = base + a2
            elseif ev == "@aura" and a4 > 0 then
                a4 = base + a4
            elseif ev == "@totem" and type(a3) == "number" and a3 > 0 then
                a3 = base + a3
            end
            drive.op(sink, ctl, ev, a1, a2, a3, a4, s.a5[i])
        elseif s.secretAmount and ev == "UNIT_COMBAT" then -- the secret arm (observer.secretAmount): as live
            H.Fire(ev, s.a1[i], s.a2[i], s.a3[i], fake.SECRET, s.a5[i])
        else
            H.Fire(ev, s.a1[i], s.a2[i], s.a3[i], s.a4[i], s.a5[i])
        end
    end
    if sub then
        return prev
    end
    if prev and prev + M.SAME_FRAME < base + t then
        headless.frame(H, prev)
    end
end
M.feed = feed -- a spec with its own ticks over a world (a fight past a kill: tests/Forever/kill_rows_spec.lua)

-- The first `n` entries of an instance's Primary queue into `q` (names, waits, costs in power `res`, else 0, the resource
-- each spends now: the cost declaration's key, false none or free, as a Cat's Faerie Fire) and its focus entry into
-- slot flicker.FOCUS (the display's focus: the best tier within the Timeline's 2 s horizon, then the soonest); returns
-- how many.
local function queue(H, q, n, res)
    local out = H.Hekili.Engine.Output.Primary
    local k = math.min(n, out.count)
    for i = 1, k do
        local r = out.recs[i]
        q.name[i], q.time[i], q.cost[i] = r.actionName, r.time or 0, r.resource_type == res and r.cost or 0
        q.res[i] = (r.cost or 0) > 0 and r.resource_type or false
    end
    for i = k + 1, n do
        q.name[i], q.time[i], q.cost[i], q.res[i] = false, 0, 0, false
    end
    local F = flicker.FOCUS
    q.name[F], q.time[F], q.cost[F], q.res[F] = false, 0, 0, false
    local best -- the display's rule (Timeline.lua FOCUS_BEST_TIER): the best tier, then the soonest; focus=0 is no tier
    for i = 1, out.count do
        local r = out.recs[i]
        if type(r.focus) == "number" and r.focus >= 1 and (best == nil or r.focus < best) and (r.time or 0) <= 2 then
            q.name[F], q.time[F], q.cost[F] = r.actionName, r.time or 0, r.resource_type == res and r.cost or 0
            q.res[F] = (r.cost or 0) > 0 and r.resource_type or false
            best = r.focus
            if best == 1 then
                break
            end
        end
    end
    return k
end
M.queue = queue -- loop_spec pins the spend resource rule (L2004 C)

-- Our events in the world's truth from index `from` into `e` (flicker.EVENTS flags, OR-ed in); the next index.
local function events(W, us, from, e)
    local truth = W.truth
    for i = from, #truth do
        local ev = truth[i]
        local k = ev.kind
        if ev.src == us then
            -- a hard cast's start and a channel's end are ours too (fix 22: the client sees them at the press)
            local cast = k == "cast"
                or k == "castStart"
                or k == "castStop"
                or k == "channelStop"
                or k == "strike"
                or k == "queue"
                or k == "unqueue"
            local spend = (k == "cast" or k == "strike" or k == "gain") and (ev.cost or 0) > 0
            local avoid = ev.act ~= nil and ev.act ~= "WOUND" and k ~= "tick"
            e.cast, e.spend, e.avoid = e.cast or cast, e.spend or spend, e.avoid or avoid
            -- the gated flicker's press and avoid facts (L1762 round 2): a ranged auto shot's cast and outcome (`auto`:
            -- world.lua W.startRanged, replay.lua) are no press of ours; the ledger's classes above keep them
            e.press = e.press or ((cast or spend) and not ev.auto)
            e.outcome = e.outcome or (avoid and not ev.auto)
            e.swing = e.swing or k == "swing"
            e.aura = e.aura or k == "cdreset"
            -- the jitter rule's late fact (L1762): an avoid row of our press, not of a white swing nor a ranged auto
            -- shot (world.lua W.startRanged's `auto`); a wand's shot is its Shoot press's channel, so it stays
            e.miss = e.miss or (avoid and (k == "spell" or k == "strike") and not ev.auto)
        end
        e.aura = e.aura or k == "form" or (k == "aura" and (ev.dst == us or (us.target ~= nil and ev.dst == us.target)))
        e.target = e.target or k == "target" or (k == "kill" and ev.dst == ev.ourTarget) -- a retarget, our target's death
    end
    return #truth + 1
end
M.events = events -- loop_spec pins the flags (the jitter rule's facts, L1762)

-- The power band of type `pt` the belief last applied (Sources/Bands.lua I.bandUsedLo/Hi of its resource slot), or
-- false, false: none applied yet.
local function band(VI, pt)
    for r, d in ipairs(VI.def and VI.def.resources or {}) do
        if d.type == pt and (VI.bandUsed[r] or 0) > 0 then
            return VI.bandUsedLo[r], VI.bandUsedHi[r]
        end
    end
    return false, false
end

-- (L2004) The band the belief applied to each resource and the belief's lo and hi into frame `f`'s bands (by the
-- resource's lowercase token: the cost declaration's key, flicker.frame) at tick n: an ability spending another
-- resource than the displayed one takes that resource's band crossing as a fact.
local function bands(f, n, VS, VI, now)
    for r, d in ipairs(VI.def and VI.def.resources or {}) do
        if (VI.bandUsed[r] or 0) > 0 then
            local key, p = d.token:lower(), VS.Power(d.type, now)
            local b = f.bands[key] or { bLo = {}, bHi = {}, lo = {}, hi = {} }
            f.bands[key], b.bLo[n], b.bHi[n], b.lo[n], b.hi[n] = b, VI.bandUsedLo[r], VI.bandUsedHi[r], p.lo, p.hi
        end
    end
end

-- The believed cooldown remaining of ability `x` of instance `H` into `cd` (false: untracked), once a tick.
local function cooldown(cd, H, x, now)
    if x and cd[x] == nil then
        local a = H.Hekili.Class.abilities[x]
        local rec = a and type(a.id) == "number" and a.id > 0 and H.ns.VirtualState.Cooldown(a.id, now)
        cd[x] = rec and math.max(0, rec.est - now) or false
    end
end

--- Whether a refusal of `key` is the driver's own (§5.2 as built, the round-3 ruling): not when the shadow's queue `q`
--- (the oracle's, the same tick) showed the same first icon ready (wait at most `react`), a press it would have made
--- too: the harness's press protocol meeting the world's rage timing, not a belief error. No shadow (run B, a replay):
--- every refusal is the driver's.
function M.unmatched(key, q, react)
    return not (q and q.name[1] == key and q.time[1] <= react)
end

-- The world's out-of-combat decay `d` over the gap after a fight whose instances' clocks ran to `tEnd`: how many beats
-- fall in it, the first at the combat's end or a pausing aura's expiry (W.startDecay), and the next one's time past it
-- (to the microsecond: one due at the pull's own instant is a tie, never a rounding before it).
-- shortcut: the pausing aura's own gains in the gap are not paid; pay them when a fight ends inside one near a floor
local function gapBeats(W, e, d, tEnd)
    local from = W.stopAt
    if W.combat then -- the world's own stop did not come: a kill's combat end
        from = W.killAt + observer.COMBAT_END
    end
    local a = d.pausedBy and e.auras[d.pausedBy]
    from = math.max(from, a and a.expires or 0) - tEnd
    local n = math.max(0, math.floor((M.GAP - from) / d.interval + 1e-9) + 1)
    return n, math.floor((from + n * d.interval - M.GAP) * 1e6 + 0.5) / 1e6, from
end

--- What pool `pt` of `e` at `v` (cap `max`) reaches over the out-of-combat gap between two fights (M.GAP): its regen
--- (the world's rates: casting while the five-second window our last spend or a paid channel opened is still open, as
--- the game, wowsims's mana.go:215-237 and the belief keep it with no combat condition; idle after), else the world's
--- out-of-combat `decay` ({ pt, rate, interval }: stepped, the first quantum at combat's end: already taken when the
--- world's own stop came, else now), else nil (the content's start: combo points go with their target). `past`: how far
--- the instances' clocks ran beyond the world's (a kill's combat end, observer.COMBAT_END): regen covers it too, as the
--- belief's gap does (next base = its clock + M.GAP).
function M.rest(W, e, pt, v, decay, max, past)
    local rate = W.regenRate(e, pt, "idle")
    if rate > 0 then
        local gap, left = M.GAP + (past or 0), 0
        if W.fsr[pt] then
            left = math.max(0, (e.spentAt[pt] or -1e9) + 5 - W.t, (e.heldUntil[pt] or 0) - W.t)
            left = math.min(gap, left)
        end
        return math.min(max, v + W.regenRate(e, pt, "casting") * left + rate * (gap - left))
    elseif decay and decay.pt == pt then
        -- decay runs over M.GAP, not `past`: the kill's second is still in combat (the belief's decay starts at its end, L1020)
        local n, _, from = gapBeats(W, e, decay, W.t + (past or 0))
        n = n - (not W.combat and from <= 0 and 1 or 0) -- the world's stop took its first
        return math.max(0, v - n * decay.rate * decay.interval)
    end
    return nil
end

-- The world's out-of-combat decay under world options `wo` (scenarios.world's `decay`: a table or fn(o) returning one).
local function decayOf(wo)
    local d = wo.decay
    if type(d) == "function" then
        d = d(wo)
    end
    return d
end

-- The first on-GCD name of an instance's Primary queue (false: none): the replay's decision-point pick.
local function firstGcd(H)
    local out, abilities = H.Hekili.Engine.Output.Primary, H.Hekili.Class.abilities
    for i = 1, out.count do
        local a = abilities[out.recs[i].actionName]
        if a and a.gcd ~= "off" then
            return out.recs[i].actionName
        end
    end
    return false
end

-- scenarios.world's first mob: the only one whose health is the fight's (the others 1e9)
local function firstMob(W)
    for _, e in ipairs(W.ents) do
        if e.kind == "mob" then
            return e
        end
    end
end

--- One run of fight `seed`: the instances in `drivers` (each { H, plain }) stepped on one world in lockstep, the
--- first one's first icon pressed, each press resolved from the run's truth instance (the oracle when it is driven,
--- else the first driver). `o`: duration (combat seconds [180]), mobHealth, hz [5], react [REACT], reaction
--- (seconds an icon shows ready before the press [0]), others (archetypes on our target), trace (the facade's trace
--- each tick), on(run, steps, t) (a per-tick hook), arm (an ab.ARMS name over HEKILI_AB's: a spec's own). Returns the run { W, us, ticks, presses, pressedBy (by key), refused (by reason),
--- attempts, episodes, errors, raises, misses (unexpected run names), secrets (Facade.secrets), selfCheck (ticks where
--- the oracle's belief missed the truth, by field), combat, full, idle, up (by debuff key: in-combat ticks), ours and
--- theirs (first icons by in-combat tick), pressed and shadowPress (the driver's press, the shadow's would-be press, by
--- in-combat tick: loop.flips; a replay's pressed: the set of keys wowsims casts before the next tick), focus
--- (in-combat ticks whose first record of ours has `focus` set), gap (believed minus true power where they differ), cpu
--- (ms per tick of the first instance, timed around headless.cycle: VirtualState's flush and the timers as well as
--- Update, so it errs high; empty in a traced run, whose debug pass is not runtime cost), cals (M.calibrate's ms, timed
--- before every M.CAL_EVERY-th cpu tick: M.ratios), cal (their mean, nil in a traced run), bytes and sampled (allocated
--- over `sampled` cycles, every M.BYTES_EVERY-th cpu tick, the collector stopped for each), damage, t }. `o.replay`
--- (replay.lua's R: its world, no presses, wowsims's next cast as `theirs`, a cycle just before each decision;
--- `run.dec` { ours, theirs }: our first on-GCD icon and wowsims's on-GCD cast).
function M.run(L, seed, o, drivers)
    o = o or {}
    local content = L.content
    local tick = 1 / (o.hz or 5)
    local wo = setmetatable({
        pull = M.PULL,
        prepull = 0.1,
        duration = o.duration or 180,
        mobHealth = o.mobHealth or content.WORLD.mobHealth,
        pt = L.power.type,
        rage = L.gain,
        form = L.form,
        tag = "-" .. seed .. "-" .. #drivers, -- a fresh mob per run
        others = o.others, -- other sources on our target (scenarios.ARCHETYPES: the party report)
    }, { __index = content.WORLD })
    local R = o.replay -- a wowsims log's world (replay.lua): no presses, its casts as `theirs`
    if R then
        wo.pull, wo.duration, wo.targetLevel = R.pull, R.duration, R.targetLevel or wo.targetLevel
    end
    -- the pools the driver's last fight left, through the gap (M.rest): a fresh world of one boot starts there, as the
    -- belief does (a fight that ended dry starts dry, not full)
    local carry = not R and L.carry and L.carry[drivers[1].H]
    if carry then
        wo.power = carry.power or wo.power
        local res = {}
        for pt, r in pairs(content.WORLD.res or {}) do
            res[pt] = { cur = carry.res[pt] or r.cur, max = r.max }
        end
        wo.res = res
    end
    local armName = o.arm or ab.arm()
    local arm = ab.ARMS[armName] -- o.arm: a spec's own arm (its shapes; the floors stay the env's)
    local aw = arm.world or {} -- a verdict arm's world knobs that shape the world's build (ab.lua; not a replay's)
    wo.mobAvoid, wo.swapEvery, wo.extraMobs = aw.mobAvoid, aw.swapEvery, aw.extraMobs
    if o.mobHealths then -- (lane h-hw) several lives: o.mobHealths, o.drains, o.switchTo, scenarios.world's
        wo.mobHealths, wo.drains, wo.switchTo = o.mobHealths, o.drains, o.switchTo
        wo.extraMobs, wo.swapEvery = #o.mobHealths - 1, o.swapEvery
    end
    -- the instance whose state is the run's truth, a press resolving from it: the oracle when it is driven, else the
    -- driver (a run of ours alone, ws.live, never steps the oracle, whose state then stays at its boot); a
    -- replay's computed cooldowns are its answers at each cast
    local truth = drivers[1].H
    for _, d in ipairs(drivers) do
        truth = d.H == L.oracle and d.H or truth
    end
    local W = R and R.world(wo, seed, truth) or scenarios.world(wo, seed)
    local us = W.ents[1]
    for _, c in ipairs(carry and carry.items or {}) do -- an item's cooldown still running after the gap: world and client
        us.cdUntil[c.key] = W.t + c.cd
        W.emit({ kind = "itemCooldown", src = us, item = c.item, key = c.key, cd = c.cd })
    end
    if carry and carry.beat then -- (L2441) out of combat until the pull: the decay runs on, as the belief's does
        W.at(math.max(0, carry.beat), function()
            W.startDecay(us, decayOf(wo))
        end)
    end
    W.comboTarget = o.comboTarget or aw.comboTarget -- (lane FMT) combo points on one mob (world.lua W.comboMove)
    local run = {
        W = W,
        us = us,
        ticks = 0,
        presses = 0,
        pressedBy = {},
        defShown = 0, -- (L1808) combat ticks the Defensives display showed an icon (M.healthLine)
        refused = {},
        unmatched = {},
        raises = 0,
        selfCheck = {},
        readyShort = 0,
        heldReady = 0,
        loOver = 0,
        bands = M.newBands(), -- a bands arm's M.bandCheck
        power = M.newPower(), -- every arm's "power" row (M.powerPoll)
        ttd = { polls = 0, live = 0, err = {}, rel = {} }, -- a ttd arm's fight_remains against the kill (M.ttdRow)
        ttdm = {}, -- a mobHealths world's fight_remains and target time to die per poll (M.ttdmRow)
    }
    -- the metrics' per-tick record (§5.1): in-combat ticks only, both queues' first icons, the truth
    run.combat, run.full, run.idle, run.attempts, run.episodes, run.up = 0, 0, 0, 0, 0, {}
    run.ours, run.theirs, run.gap, run.cpu, run.secrets, run.focus = {}, {}, {}, {}, {}, 0
    run.pressed, run.shadowPress = {}, {}
    run.dec = R and { ours = {}, theirs = {}, flips = 0 } or nil
    -- the flicker ledger's frames (flicker.frame), one an instance, over the run's events between two polls: run A
    -- and a replay only (run B, the oracle driving alone, is never read)
    local ledger = R ~= nil or #drivers > 1
    run.ev, run.frames = flicker.events(), {}
    for i = 1, ledger and #drivers or 0 do
        run.frames[i] = flicker.frame(run.ev)
    end
    local hold = o.hold
    if hold == nil then
        hold = M.HOLD
    end
    local steady = o.steady
    if steady == nil then
        steady = M.STEADY
    end
    if steady == 0 then
        steady = false -- 0 updates to hold is off
    end
    local res = L.power.token and L.power.token:lower()
    local pollEv, tickEv, nextEv = {}, {}, 1
    local steps = {}
    if arm.world then -- an edge-anchor stress arm's world knobs (ab.lua), each from its own draw
        W.auraOnAvoid = arm.world.auraOnAvoid ~= false
        local jit, dur, drng, scale = arm.world.castJitter, arm.world.durError, rng.new(seed + 86028121), {}
        W.castJitter, W.jrng = jit, rng.new(seed + 104395301) -- its own offset (L2066: it shared prng's)
        W.lateLight = arm.world.lateLight -- a share of the viewer's lights late (observer.lua), its own draw
        W.lrng = W.lateLight and rng.new(seed + 61031) or nil
        W.durScale = dur
                and function(id) -- per aura and fight, the truth's duration 1 - dur or 1 + dur of the pack's
                    scale[id] = scale[id] or (drng.next() < 0.5 and 1 - dur or 1 + dur)
                    return scale[id]
                end
            or nil
    end
    local mid = nil -- an order arm's extra cycles
    for i, d in ipairs(drivers) do
        local out = d.H.ns.Output -- the steady icons (no player setting): this instance's measurement arm
        out.steady = (steady and not d.plain) and true or false -- the oracle shadow never holds
        out.hold = type(steady) == "number" and steady or 1
        -- Movement ON in a replay (wowsims's rotation moves: tested as it runs), OFF in a loop and ws.live
        d.H.Hekili.DB.profile.toggles.movement.value = (R ~= nil)
        -- the A/B arm's providers, applied out of combat (no option since cdm-default Task 6): the viewer through the
        -- debug session switch Hekili.cdmOff, the driver's only (the plain oracle shadow stays the viewer-off
        -- reference); the meter, which no build selects any more, written into the build's providers (harness only)
        local ctl = d.H.ctl -- a fresh world: the client's answers about it start fresh too
        local cdm = arm.viewer and not d.plain
        local first = cdm and ctl.viewer.layout == nil -- this call builds the instance's frames (scenarios.viewerLayout)
        local layout = cdm and M.viewerLayout(d.H, arm.layout, seed, wo) or nil
        d.H.Hekili.cdmOff = not cdm
        -- a bands arm's driver (ab.lua): the fake library in this instance's LibStub, once (the belief keeps the
        -- library it found), on the instance's clock, with its pushed truth (M.bandCheck); the switch is the debug
        -- session flag Hekili.bandOff, as cdmOff (with no library in the default arm it changes nothing)
        local bands = arm.bands and not d.plain or false
        if bands and not ctl.lhv then
            local placed = nil -- (the aura-bands arm) the aura kind's placement (M.auraPlacement)
            if arm.bandKnobs and arm.bandKnobs.auraBands then
                placed = function(spell)
                    return M.auraPlacement(ctl.viewer, spell)
                end
            end
            ctl.lhv = fake_lhv.new({
                now = function()
                    return ctl.now
                end,
                history = true,
                auras = placed,
            })
            local major, minor = ctl.lhv:GetVersion()
            local stub = rawget(d.H.env, "LibStub")
            stub.libs[major], stub.minors[major] = ctl.lhv, minor
        end
        -- a capability lost in the last fight comes back, but "error" (the bands-drop arm's) is kept for the session, as
        -- the real library keeps it (design 5.2; L1666 d)
        if ctl.lhv and select(3, ctl.lhv:IsAvailable("health", "player")) ~= "error" then
            ctl.lhv:SetAvailable("ready")
        end
        if ctl.lhv then
            ctl.lhv:AuraReset() -- a fresh world: no aura of the last one shows
        end
        -- a ttd arm's driver (lane B8): the real LibTimeToDie over the fake library (ttd_rig.lua), once, so the core's
        -- time to die (Targets.lua) answers from it
        if bands and arm.ttd and not ctl.ttdRig then
            ctl.ttdRig = ttd_rig.install(d.H, ctl.lhv)
        elseif bands and arm.ttd then
            ttd_rig.newFight(ctl.ttdRig) -- the last world's plates are gone (ttd_rig.lua)
        end
        -- lib-absent (ab.lua): the switch on, neither library in this instance's LibStub
        local absent = arm.libAbsent and not d.plain or false
        if absent then
            local stub = rawget(d.H.env, "LibStub")
            assert(stub.libs["LibHiddenValues-1.0"] == nil and stub.libs["LibTimeToDie-1.0"] == nil, "lib-absent")
        end
        d.H.Hekili.bandOff = not (bands or absent)
        d.H.Hekili:ProvidersChanged()
        local VI = d.H.ns.VirtualStateInternal
        if VI and VI.def then -- (loop_spec's fake drivers have no belief)
            VI.def.providers.outcomes = arm.outcomes
        end
        if VI then -- a *-novd verdict arm's driver: the belief's verdict off (verdict spec §6; harness only)
            VI.verdictOff = (cdm and arm.novd) or nil
        end
        -- a verdict arm's full-update reshuffle at each target change (fake_api), its counter seeded by the fight
        ctl.viewer.reshuffle, ctl.viewer.reshuffleN = (cdm and arm.reshuffle) or false, seed
        ctl.viewer.reshuffleDark = (cdm and arm.reshuffleDark) or false -- a re-pointed frame dark for one poll (fake_api)
        if first and layout then -- the viewer is on from boot (no option), so its map predates the instance's first
            -- layout: the client's data-loaded event, once (as at login; later fights reuse the frames and the map)
            d.H.Fire("COOLDOWN_VIEWER_DATA_LOADED")
        end
        ctl.combat, ctl.form, ctl.stealthed = false, L.form, false
        if aw.followCycle then -- option D's arms (ab.lua; every other arm leaves all this at the defaults)
            -- Recommend Target Swaps per the arm, the enemy plates shown and counted (the spec's default Enemy Range
            -- Radius: 30 yd for a ranged spec; past 10 yd only plates in combat count, L644), and the observer's
            -- nameplate1..N existing
            local sp = d.H.Hekili.Engine.settings.specs[d.H.Hekili.State.spec.id]
            sp.cycle = aw.cycle or false
            ctl.cvars.nameplateShowEnemies = aw.plates and "1" or nil
            ctl.cvars.nameplateShowAll = aw.plates and "1" or nil
            for i = 1, 1 + (aw.extraMobs or 0) do
                ctl.exists["nameplate" .. i] = aw.plates or nil
            end
        end
        if o.mobHealths then -- (lane h-hw) every mob's plate shown and counted, the client's enemy plates on
            ctl.cvars.nameplateShowEnemies, ctl.cvars.nameplateShowAll = "1", "1"
            for i = 1, #o.mobHealths do
                ctl.exists["nameplate" .. i] = true
            end
        end
        local fresh = {
            ctl.dead,
            ctl.current,
            ctl.cooldown,
            ctl.usable,
            ctl.unitHealth,
            ctl.unitHealthMax,
            ctl.totems,
            ctl.distance,
            ctl.comboPoints,
        }
        for _, t in ipairs(fresh) do
            for key in pairs(t) do
                t[key] = nil
            end
        end
        for _, list in pairs(ctl.auras) do
            list.HELPFUL, list.HARMFUL = {}, {}
        end
        ctl.auraError.target, ctl.auraError.player = nil, nil
        -- UnitLevel is plain in combat on Forever (the facade's passthrough row); fake_api answers an unset unit secret
        -- `targetLevel` the content's answer for the target (-1: a boss, as Hekili's `boss` reads it)
        ctl.level.target, ctl.level.nameplate1 = wo.targetLevel or wo.level, wo.targetLevel or wo.level
        ctl.creature.target = us.target and us.target.creatureType -- the world's mob (nil: the fake's default)
        local k = setmetatable({
            usable = L.answers,
            gcdSpell = d.H.ns.VirtualStateInternal.GCD_SPELL,
            powerType = L.power.type, -- the content's power, not the observer's default
            powerToken = L.power.token,
        }, {
            __index = observer.DEFAULTS,
        })
        k.meter, k.viewer = arm.outcomes == "meter", cdm -- the arm's shapes (none in the default arm)
        k.bands = bands
        for key, v in pairs(bands and arm.bandKnobs or {}) do -- a lead arm's (ab.lua): the run's arm, HEKILI_AB's or its own
            k[key] = v
        end
        k.platesDie = wo.mobHealths and true or nil -- (lane x5) several lives: a dead mob's plate reads dead
        k.comboTarget = W.comboTarget -- (lane FMT) GetComboPoints answers per mob (observer `@combo`)
        ab.observe(k) -- and its other knobs (the meter arm's taken lead, as the gates' streams)
        for key, v in pairs(content.OBSERVE or {}) do -- the content's client knobs (other powers' reads, forms)
            k[key] = v
        end
        if o.replay then
            k.powerMax = true -- the log's pools (replay.lua's maxOf), not the character sheet's
            k.notTargeted = o.replay.notTargeted -- the replay's knob (replay.lua M.new)
        end
        if d.plain then
            k.plain, k.usableDelay = true, 0
        end
        if i == 1 and bands and arm.midPoll and not R then -- an order arm's driver (M.midPolls)
            mid = M.newMidPolls(arm.midPoll, k, us)
        end
        if bands and VI then -- M.bandCheck counts from here: the run's first applied band is checked too
            for ch, n in pairs(VI.bandUsed) do
                run.bands.used[ch] = n
            end
        end
        local base = d.H.ctl.now + M.GAP -- this instance's clock continues from its last fight
        -- the fresh world holds none of our buffs, cooldowns or totems and starts in the content's form: the client says
        -- so (plain reads out of combat, at the new fight's clock: a GCD flag's fall read at the old one would teach
        -- its length), or the instance keeps believing the last fight's (a self-buff or a long cooldown of run A
        -- carried into run B, a different world)
        ctl.now = base
        if d.plain then -- two world lines (run A's, run B's): its last read is the other world's, its gain to this one's
            -- first read no regen, yet a measurement over the 30 s gap (the Protection oracle's 18.12 for a world's 17.38)
            local res = d.H.ns.VirtualStateInternal.res
            for r = 1, res.n do
                res.pinValid[r] = false
            end
        end
        d.H.Fire("UNIT_AURA", "player")
        d.H.Fire("SPELL_UPDATE_COOLDOWN")
        d.H.Fire("UPDATE_SHAPESHIFT_FORM")
        for slot = 1, 4 do
            d.H.Fire("PLAYER_TOTEM_UPDATE", slot)
        end
        steps[i] = {
            H = d.H,
            obs = observer.new(W, k),
            base = base,
            sink = {}, -- drive.op's reused records (the cast bar): one an instance, each on its own clock (gap BD)
            q = { name = {}, time = {}, cost = {}, res = {} },
            plain = d.plain,
            hold = (hold and not d.plain) and flicker.newHold() or nil,
            layout = layout, -- the viewer arm's fight events and the next one's index (M.viewerLayout)
            li = 1,
            edge = (arm.world or arm.edge) and layout and VI and VI.presence and edgestats.start(d.H, VI) or nil, -- a stress arm's record
            -- (L972, L1009) a later fight's map rebuilt just before the pull, out of combat, as live's pre-pull form shift
            rebuild = layout ~= nil and arm.rebuild and not first or false,
            lhv = bands and ctl.lhv or nil, -- a bands arm's driver: its fake library (M.bandCheck)
            dropAt = bands and arm.bandDrop and wo.pull + arm.bandDrop or nil, -- bands-drop: the capability lost then
            ttd = bands and arm.ttd and ctl.ttdRig or nil, -- a ttd arm's driver: the library's rig (ttd_rig.poll)
            -- (L1805) the player-health band's holds and snaps before this fight (M.healthLine)
            holds0 = VI and VI.healthHolds or 0,
            snaps0 = VI and VI.healthSnaps or 0,
        }
    end
    local errors0 = {}
    for i, st in ipairs(steps) do
        errors0[i] = #st.H.errors
    end
    local stopAt = W.stopAt
    local t, polls = 0, 0 -- the poll clock, indexed: t = polls x tick, never a running sum (L606)
    local lastRefused, readySince = false, {}
    -- option D's driver (ab.lua world.followCycle): a pressed record with the cycle icon is pressed on the first live
    -- mob whose truth lacks its debuff, and the target goes back to mob 1 at the next tick
    local follow, mob1 = aw.followCycle or o.stayCycle, us.target
    -- (lane FMT) o.stayCycle: the target stays on the swapped mob (the list then runs there); a swap onto a mob we had
    -- targeted before is a return (run.cycleReturns)
    local stay, visited = o.stayCycle, { [us.target or false] = true }
    local back, backIds = false, nil
    run.cyclePresses, run.cycleLanded, run.cycleMobs, run.cycleReturns = 0, 0, 0, 0
    local landedOn = {} -- the mobs a swapped press landed on (run.cycleMobs counts them)
    -- a verdict arm's recast (ab.lua world.recast): an uptime aura's press whose hit was avoided is pressed again at
    -- the next free GCD, whatever the driver shows (the recast inside the verdict's drain, review M1)
    local recastOf, recastKey = nil, nil
    if aw.recast then
        recastOf = {}
        for _, u in ipairs(L.uptime) do
            recastOf[u[1]] = true
        end
    end
    run.recasts = 0
    -- a verdict arm's truth check: each close the driver's belief folds, against the world's aura at that tick
    -- (run.verdictsWrong[u]: closes of an aura truly up; the layout line's `wrong p/t`)
    run.verdictsWrong = { 0, 0 }
    local vt = nil
    local VI1 = steps[1].H.ns.VirtualStateInternal
    if steps[1].layout and VI1 and VI1.presenceVerdict and M.VERDICT_ARM[(armName:gsub("%-novd$", ""))] then
        vt = { VI = VI1, seen = {} }
        for k, n in pairs(VI1.presenceVerdict) do
            vt.seen[k] = n
        end
    end
    local traced = {}
    run.cals = {}
    run.bytes, run.sampled = 0, 0
    if o.trace then -- the facade's trace (§5.1): Hekili's own debug pass, its lines counted and dropped
        for i, st in ipairs(steps) do
            local hk = st.H.Hekili
            traced[i] = { hk.Debug, hk.SaveDebugSnapshot }
            hk.Debug = function() end
            hk.SaveDebugSnapshot = function()
                return false
            end
        end
    end
    -- R42, a replay-world assumption: wowsims knows its fight's length, so a replay answers `fight_remains` (the
    -- engine's GetGreatestTTD) as the time to the log's end on each instance's clock; loops outside a ttd arm keep
    -- the unknown (3600 s, gap AN). Restored with the trace hooks at the run's end. Its one target dies at that end, so
    -- the target's time to die (GetTTD, target.time_to_die: L1902's target-bound lines) answers the same.
    local ttd, ttdTarget = {}, {}
    for i, st in ipairs(R and steps or {}) do
        local hk, ctl, endAt = st.H.Hekili, st.H.ctl, st.base + R.pull + R.duration
        local own = hk.GetTTD
        ttd[i], ttdTarget[i] = hk.GetGreatestTTD, own
        hk.GetGreatestTTD = function()
            return endAt - ctl.now
        end
        hk.GetTTD = function(self, unit, isGUID)
            if unit == "target" and not isGUID then
                return endAt - ctl.now
            end
            return own(self, unit, isGUID)
        end
    end
    -- (L1814) a ttd arm's plain instances answer the true time left (fix1_helper's truth override), so the arm measures
    -- what our estimate costs, not the oracle's blindness: the killable mob's health over the rate it fell at in this
    -- world's calibration (o.ttdRate: M.truthRate, by the driving side), no more than the fight's cap leaves. Our driver
    -- keeps the library's estimate. shortcut: the rate is a mean, so the answer is near the kill, not on it (the truth
    -- arm's median error 2-13 s, batch 4); replace it if that error nears the library's.
    local rate = not R and arm.ttd and o.ttdRate
    if rate then
        local perS, mob = drivers[1].plain and rate.B or rate.A, firstMob(W)
        local function left()
            return math.max(0, math.min(mob.health / perS, W.stopAt - math.max(W.t, M.PULL)))
        end
        for i, st in ipairs(steps) do
            if st.plain then -- the mob is the target: its own time to die (L1902's target-bound lines) the same truth
                local own = st.H.Hekili.GetTTD
                ttd[i], st.H.Hekili.GetGreatestTTD = st.H.Hekili.GetGreatestTTD, left
                ttdTarget[i], st.H.Hekili.GetTTD =
                    own, function(self, unit, isGUID)
                        if unit == "target" and not isGUID then
                            return left()
                        end
                        return own(self, unit, isGUID)
                    end
            end
        end
    end
    local function step(tc) -- the world to `tc`, every instance fed and cycled
        for _, st in ipairs(steps) do -- a viewer arm: the last poll's lagged lights land now, before this poll's events
            -- (one poll late, I-B; the walk below feeds the @viewer ops it queues, L1793 I1)
            if st.layout and st.H.ctl.viewer.pending[1] then
                st.H.ctl.ViewerFlush()
            end
        end
        -- each world event time before the poll its own client frame (L1793): the world to it, then every instance's
        -- observer and feed, so an answer reads the world as of its time (a due one, usableDelay late, stops it too);
        -- a stop's frame waits in st.open, joined by the next stop or the poll within M.SAME_FRAME (one timestamp)
        while true do
            local T = W.q[1] and W.q[1].t
            for _, st in ipairs(steps) do
                local d = st.obs.due()
                T = d and (not T or d < T) and d or T
            end
            if not T or T >= tc then
                break
            end
            T = math.max(T, W.t) -- an answer already due answers now: the world's clock never steps back
            W.run(T)
            -- shortcut: a viewer arm's layout events still land at the poll (below); give them their own time here if a
            -- viewer arm's numbers hinge on their order against these events
            for _, st in ipairs(steps) do
                st.open = feed(st.H, st.obs, T, st.base, st.sink, true, st.open)
            end
        end
        W.run(tc + M.TIE)
        W.t = tc
        -- in combat as the poll loop's inCombat (L2264): the world's stop runs inside step(stopAt), so not there (L2283)
        local fighting = tc >= wo.pull and tc < stopAt
        if ledger or hold then -- the events the ledger and the hold read
            for _, key in ipairs(flicker.EVENTS) do
                pollEv[key] = false
            end
            nextEv = events(W, us, nextEv, pollEv)
            for _, key in ipairs(flicker.EVENTS) do
                tickEv[key] = tickEv[key] or pollEv[key]
            end
        end
        for i, st in ipairs(steps) do
            local lay = st.layout
            if lay then -- a viewer arm (outside the sampled bytes): the walk's last frame, if before this poll's
                -- time, then the layout's own events up to this poll (the lagged lights landed at the step's top)
                if st.open and st.open + M.SAME_FRAME < st.base + tc then
                    headless.frame(st.H, st.open)
                    st.open = nil
                end
                while lay[st.li] and lay[st.li][1] <= tc do
                    local e = lay[st.li]
                    drive.op(st.sink, st.H.ctl, e[2], e[3], e[4], e[5], e[6])
                    st.li = st.li + 1
                end
            end
            feed(st.H, st.obs, tc, st.base, st.sink, nil, st.open)
            st.open = nil
            if st.dropAt and tc >= st.dropAt then -- bands-drop (ab.lua): the capability lost mid-fight
                st.lhv:SetAvailable("unavailable", "error")
                st.dropAt = nil
            end
            if st.ttd then -- the library's sinks and driver, outside the cycle's time and its sampled bytes
                ttd_rig.poll(st.ttd)
            end
            st.H.Hekili.ActiveDebug = o.trace or false
            local counted = i == 1 and not o.trace -- the traced fight's debug pass is not runtime cost
            -- the seed turns the phase: a fight's first cycle, the most expensive, must not be every fight's first sample
            if counted and #run.cpu % M.CAL_EVERY == 0 then -- outside the tick's time and its sampled bytes
                run.cals[#run.cals + 1] = M.calibrate()
            end
            local sampled = counted and (#run.cpu + seed) % M.BYTES_EVERY == 0
            local b0
            if sampled then -- a sweep inside the cycle would swamp the delta
                collectgarbage("stop")
                b0 = collectgarbage("count")
            end
            local c0 = os.clock()
            local ok = headless.cycle(st.H, st.base + tc)
            if counted then
                run.cpu[#run.cpu + 1] = (os.clock() - c0) * 1000
            end
            if sampled then
                run.bytes, run.sampled = run.bytes + (collectgarbage("count") - b0) * 1024, run.sampled + 1
                collectgarbage("restart")
            end
            st.H.Hekili.ActiveDebug = false
            if not ok then
                run.raises = run.raises + 1
            end
            if st.lhv then -- outside the cycle's time and its sampled bytes
                M.bandCheck(run, st.H, st.lhv)
            end
            if st.ttd and fighting then -- fight_remains as the core answers it this poll (the kill is known later)
                local r = run.ttd
                r.polls = r.polls + 1
                r[r.polls] = st.H.Hekili:GetGreatestTTD()
                r[-r.polls] = tc
            end
            if wo.mobHealths and st.H == drivers[1].H and fighting then -- the multi-life record (M.ttdmRow)
                local r, hk = run.ttdm, st.H.Hekili
                r[#r + 1] = { hk:GetGreatestTTD(), hk:GetTTD("target"), tc, st.H.ctl.guid.target }
                r.ens = math.max(r.ens or 0, hk.State.active_enemies or 0)
            end
            queue(st.H, st.q, 3, res)
            if st.edge then
                edgestats.tick(st.H, st.H.ns.VirtualStateInternal, st.base + tc, tick, fighting)
            end
            if st.hold then
                flicker.hold(st.hold, st.q, o.react or M.REACT, pollEv.cast)
            end
        end
        if R and R.timing then -- the ready-time recorder (timing.lua): our queue and power band at this poll
            timing.poll(R.timing, tc, steps[1].H, W)
        end
    end
    local di = 1
    local lastGcd, tickPolled = nil, false -- the replay's first on-GCD icon at the last poll, and that poll a tick's
    while t < stopAt and not W.killAt do
        -- wowsims's decisions before this tick (replay): a cycle just before each cast; the on-GCD ones scored
        -- against our first on-GCD icon (an off-GCD cast would agree with whatever shows during a GCD)
        while R and R.decisions[di] and R.decisions[di].t < (polls + 1) * tick do
            local d = R.decisions[di]
            di = di + 1
            if d.t > t then
                step(d.at and d.at > t and d.at or d.t) -- d.at: a reacted aura's window (replay.lua o.reacted)
                if run.combat > 0 and not d.landing then -- wowsims's presses in [t_n, t_n+1): tick n's (loop.flips)
                    run.pressed[run.combat][d.key] = true
                end
                if d.gcd then
                    local n = #run.dec.ours + 1
                    run.dec.ours[n], run.dec.theirs[n] = firstGcd(steps[1].H), d.key
                    -- a flip at a decision point: the icon changed since the tick's poll, no cast, spend, avoid or
                    -- aura change between
                    local moved = pollEv.cast or pollEv.spend or pollEv.avoid or pollEv.aura
                    if tickPolled and not moved and lastGcd ~= nil and run.dec.ours[n] ~= lastGcd then
                        run.dec.flips = run.dec.flips + 1
                    end
                end
                tickPolled = false
            end
        end
        if mid then
            M.midPolls(mid, W, (polls + 1) * tick, step)
        end
        polls = polls + 1
        t = polls * tick
        for _, st in ipairs(steps) do
            if st.rebuild and t >= wo.pull then -- before this tick's stream: its PLAYER_REGEN_DISABLED comes after
                st.rebuild = false
                st.H.Fire("COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED")
            end
        end
        step(t)
        if vt then -- this tick's closes against the world as the drain saw it: before this tick's press
            if not vt.pulled and t >= wo.pull then -- the belief zeroed its counts at this tick's PLAYER_REGEN_DISABLED:
                -- a close in the same drain would leave the count where the last fight left it
                vt.pulled = true
                for k in pairs(vt.seen) do
                    vt.seen[k] = 0
                end
                run.verdictsWrong[1], run.verdictsWrong[2] = 0, 0
            end
            M.verdictTruth(vt, run, us, t)
        end
        if R then
            lastGcd, tickPolled = firstGcd(steps[1].H), true
        end
        run.ticks = run.ticks + 1
        -- the world's stop runs inside step(stopAt): a poll there is out of combat for every instance (L2264)
        local inCombat = t >= wo.pull and t < stopAt
        local gcdFree = us.gcdUntil <= t
        -- the oracle's self-check (§4), before this tick's press: its believed power is the true power, its target
        -- debuffs the world's
        for _, st in ipairs(steps) do
            if st.plain then
                local VS = st.H.ns.VirtualState
                local now = st.base + t
                local p = VS.Power(L.power.type, now)
                if math.abs(p.est - us.power) > 1e-6 then
                    run.selfCheck.power = (run.selfCheck.power or 0) + 1
                end
                local tgt = us.target
                local debuff = st.H.ns.Facade.C_UnitAuras.GetDebuffDataByIndex -- what Hekili's aura scan reads
                for _, u in ipairs(L.uptime) do
                    local a = tgt and tgt.auras[u[2]]
                    local seen
                    for i = 1, 40 do
                        local d = debuff("target", i)
                        if not d then
                            break
                        elseif d.spellId == u[2] then
                            seen = d
                        end
                    end
                    -- up: expiring after this tick, on each side's clock (a tick and an expiry can meet within a ulp)
                    local up = a ~= nil and a.expires > t + 1e-6
                    local upSeen = seen ~= nil and seen.expirationTime > now + 1e-6
                    if up ~= upSeen or (up and a.stacks ~= seen.applications) then
                        run.selfCheck[u[1]] = (run.selfCheck[u[1]] or 0) + 1
                    end
                end
            end
        end
        run.preTruth = W.res(us, L.power.type) -- before this tick's press (M.LO_EPS)
        -- the press policy (§2.2 step 6): the driver's first icon, once it has shown as ready for `o.reaction` s
        local q = steps[1].q
        local key = q.name[1]
        local gcdPress, refusedKey, pressedKey = false, false, false
        local shown = not R and key and q.time[1] <= (o.react or M.REACT)
        if shown then
            readySince[key] = readySince[key] or t
        end
        for k in pairs(readySince) do
            if k ~= key or not shown then
                readySince[k] = nil
            end
        end
        local press, forced = shown and t - readySince[key] >= (o.reaction or 0) - 1e-9, false -- one attempt a tick
        if recastKey and gcdFree then -- one attempt, pressed or refused
            key, press, forced, recastKey = recastKey, true, true, nil
        end
        if back and t >= (us.castUntil or 0) and not us.channel then -- once its cast has landed (or not)
            if M.auraUp(us.target, backIds, t) then
                run.cycleLanded = run.cycleLanded + 1 -- the swapped press's debuff is up on that mob (world truth)
                if not landedOn[us.target] then
                    landedOn[us.target], run.cycleMobs = true, run.cycleMobs + 1
                end
            end
            if stay then
                back = false
            else
                us.target, back = mob1, false
                W.emit({ kind = "target", relist = true })
            end
        end
        -- (lane FMT) a player re-targets after the death (once the client has cleared the dead target: the observer's
        -- clear lands a few ms after the kill): the first live mob
        if stay and us.target and us.target.dead and t - us.target.diedAt > 0.1 then
            for _, e in ipairs(W.ents) do
                if e.kind == "mob" and not e.dead then
                    us.target = e
                    W.emit({ kind = "target", relist = true })
                    break
                end
            end
        end
        visited[us.target or false] = true
        local rec1 = follow and steps[1].H.Hekili.Engine.Output.Primary.recs[1]
        if press and rec1 and rec1.indicator == "cycle" and rec1.actionName == key then
            local ab_ = truth.Hekili.Class.abilities[key]
            -- the line's key aura (cycle_aura, lane FMT), else the ability's own
            local sc = rec1.script and steps[1].H.Hekili.Scripts.DB[rec1.script]
            local keyed = sc and sc.Modifiers and sc.Modifiers.cycle_aura and sc.Modifiers.cycle_aura()
            local aura = truth.Hekili.Class.auras[keyed or ab_.cycle or ab_.aura or key]
            local ids = { aura and aura.id }
            for _, id in ipairs(aura and type(aura.copy) == "table" and aura.copy or {}) do
                ids[#ids + 1] = id
            end
            for _, e in ipairs(W.ents) do
                if not back and e.kind == "mob" and e ~= us.target and not e.dead and not M.auraUp(e, ids, t) then
                    us.target, back, backIds = e, true, ids
                    if visited[e] then
                        run.cycleReturns = run.cycleReturns + 1
                    end
                    visited[e] = true
                    W.emit({ kind = "target", relist = true })
                end
            end
            run.cyclePresses = run.cyclePresses + 1
        end
        if press then
            truth.Hekili.State.reset("Primary", true) -- Update leaves its last prediction (a predicted buff, query_time ahead of now)
            -- the world's us: its auras price the press (L1233); an on-use trinket is the harness's own (M.itemPress)
            local p = M.itemPress(truth.Hekili.Class, key) or content.resolve(key, truth, us)
            -- the driver's shown press of another spell during our channel cuts it, as a player's press does in game
            -- (the engine moved off the channel: a pack's interrupt_if, CheckChannel); W.press keeps the GCD and the
            -- queue's reach. A verdict arm's forced recast is not the engine's pick: refused "casting", as before.
            p.clip = not forced and us.channel ~= nil and us.channel.spell ~= p.spell
            p.heldBy = M.heldBy(truth.Hekili.Class, key) -- the client holds its cooldown until that aura leaves us
            local pre = W.res(us, p.pt)
            local n0 = #W.truth
            local ok, why = W.press(us, key, p)
            if ok and forced then
                run.recasts = run.recasts + 1
            elseif ok and recastOf and recastOf[key] then
                for i = n0 + 1, #W.truth do
                    local ev = W.truth[i]
                    if ev.kind == "spell" and ev.src == us and ev.act ~= "WOUND" then
                        recastKey = key
                    end
                end
            end
            if inCombat then
                run.attempts = run.attempts + 1
                if steps[2] and M.readyShort(pre, p, us, t) then
                    run.readyShort = run.readyShort + 1
                end
            end
            if ok then
                run.presses = run.presses + 1
                run.pressedBy[key] = (run.pressedBy[key] or 0) + 1
                gcdPress, pressedKey = not p.offGcd, key
            else
                if inCombat then -- over the in-combat attempts (per100)
                    run.refused[why] = (run.refused[why] or 0) + 1
                    if M.unmatched(key, steps[2] and steps[2].q, o.react or M.REACT) then
                        run.unmatched[why] = (run.unmatched[why] or 0) + 1
                    end
                end
                refusedKey = key
                if inCombat and lastRefused ~= key then
                    run.episodes = run.episodes + 1 -- a refusal episode: consecutive refused ticks of one key
                end
            end
        end
        lastRefused = refusedKey
        if inCombat then
            local n = run.combat + 1
            run.combat = n
            if steps[2] and M.heldReady(q, steps[2].q, o.react or M.REACT, W.res(us, L.power.type)) then
                run.heldReady = run.heldReady + 1
            end
            run.full = run.full + (us.power >= us.powerMax and 1 or 0)
            run.idle = run.idle + ((gcdFree and not gcdPress) and 1 or 0)
            local tgt = us.target
            for _, u in ipairs(L.uptime) do
                run.up[u[1]] = (run.up[u[1]] or 0) + ((tgt and tgt.auras[u[2]]) and 1 or 0)
            end
            run.ours[n] = steps[1].q.name[1]
            local out = steps[1].H.Hekili.Engine.Output.Primary
            if out.count > 0 and out.recs[1].focus then
                run.focus = run.focus + 1
            end
            if steps[1].H.Hekili.Engine.Output.Defensives.count > 0 then
                run.defShown = run.defShown + 1
            end
            run.pressed[n] = R and {} or pressedKey -- the driver's own press this tick; a replay's casts (loop.flips)
            if R then
                run.theirs[n] = R.next(t)
            else
                run.theirs[n] = steps[2] and steps[2].q.name[1] or false
                -- the shadow presses nothing: the press its policy would make, its first icon shown ready
                local sq = steps[2] and steps[2].q
                run.shadowPress[n] = sq and sq.name[1] and sq.time[1] <= (o.react or M.REACT) and sq.name[1] or false
            end
            if not steps[1].plain then -- our belief's power: run A's, a lone driver's of ours and a replay's
                M.powerPoll(run, steps[1], L.power.type, steps[1].base + t, R ~= nil)
            end
            for k = 1, #run.frames do -- the ledger's frame (flicker.frame)
                local st = steps[k]
                local f, sq = run.frames[k], st.q
                local VS = st.H.ns.VirtualState
                local now = st.base + t
                local cd = {}
                for s = 1, flicker.SLOTS do
                    f.name[s][n], f.wait[s][n], f.cost[s][n], f.res[s][n] =
                        sq.name[s], sq.time[s], sq.cost[s], sq.res[s]
                    cooldown(cd, st.H, sq.name[s], now)
                    cooldown(cd, st.H, n > 1 and f.name[s][n - 1], now)
                end
                local p = VS.Power(L.power.type, now)
                f.lo[n], f.est[n], f.hi[n], f.truth[n] = p.lo, p.est, p.hi, us.power
                f.pend[n] = VS.SwingPending(1) > 0 or VS.SwingPending(2) > 0
                -- the power band the belief applied (the jitter rule's band fact, L1762 round 2): its slot's last
                f.bLo[n], f.bHi[n] = band(st.H.ns.VirtualStateInternal, L.power.type)
                bands(f, n, VS, st.H.ns.VirtualStateInternal, now)
                f.facts[n] = st.H.ns.VirtualStateInternal.facts -- the belief's fact counter (lane R14, L2004's reconcile)
                f.cd[n], f.gcd[n], f.t[n], f.n = cd, math.max(0, us.gcdUntil - t), t, n
            end
            for _, key in ipairs(ledger and flicker.EVENTS or {}) do
                run.ev[key][n], tickEv[key] = tickEv[key], false
            end
            if steps[2] and run.ours[n] ~= run.theirs[n] then -- the belief's power error where they disagree
                local VS = steps[1].H.ns.VirtualState
                run.gap[#run.gap + 1] = VS.Power(L.power.type, steps[1].base + t).est - us.power
            end
        end
        if o.on then
            o.on(run, steps, t)
        end
    end
    -- the out-of-combat gap: each instance's clock moves past the fight, after the last tick's own events (a kill by
    -- this tick's press, and the combat end it brings: else the next fight starts in combat for the instance); our cast
    -- still running ends there (fix 31 G3: its start would be the next fight's GCD anchor), after the last tick's metrics
    run.ahead = 0 -- the answers' look-ahead (observer.lua obs.ahead): step's world walk keeps it within M.TIE
    for _, st in ipairs(steps) do
        run.ahead = math.max(run.ahead, st.obs.ahead)
    end
    W.endCasts(us)
    -- a kill's combat end comes 1 s on (observer.COMBAT_END): fed up to it, on the tick grid (a clock off the grid
    -- reorders the next fights' float sums: Feral's flicker 2.12 -> 2.34 with the gap ending at the kill + 1 s)
    local tEnd = t
    while W.killAt and tEnd < W.killAt + observer.COMBAT_END do
        polls = polls + 1
        tEnd = polls * tick
    end
    for i, st in ipairs(steps) do
        feed(st.H, st.obs, tEnd, st.base, st.sink)
        st.H.ctl.now = st.base + tEnd
        if not headless.cycle(st.H, st.H.ctl.now) then
            run.raises = run.raises + 1
        end
        if vt and i == 1 then -- a close in the gap's drain (after a kill) is checked too
            M.verdictTruth(vt, run, us, tEnd)
        end
        if st.lhv then -- a bands arm's containment row (record-only arms write it to .ab/<arm>.tsv)
            M.bandCheck(run, st.H, st.lhv)
            local b, live = run.bands, {}
            for ch, n in pairs(b.live) do
                live[#live + 1] = ch .. ":" .. n
            end
            table.sort(live)
            local e = b.est
            ab.check(
                b.missed == 0 and e.off == 0 and e.outside == 0,
                "bands",
                ("seed %d checked %d held %d lagged %d live %s%s%s"):format(
                    seed,
                    b.checked,
                    b.held,
                    b.lagged,
                    table.concat(live, ","),
                    e.n > 0
                            and (" est %d within %d lagged %d floored %d off %d outside %d worst %.3f"):format(
                                e.n,
                                e.within,
                                e.lagged,
                                e.floored,
                                e.off,
                                e.outside,
                                e.worst
                            )
                        or "",
                    (b.misses[1] and (" misses " .. table.concat(b.misses, "; ")) or "")
                        .. (e.offs[1] and (" offs " .. table.concat(e.offs, "; ")) or "")
                )
            )
        end
        if wo.mobHealths and i == 1 then
            ab.record("ttdm", M.ttdmRow(run.ttdm, W, seed, content.PACK, armName))
        end
        if st.ttd then
            ab.check(true, "ttd", M.ttdRow(run.ttd, W.killAt, seed, content.PACK))
        end
        if i == 1 and not st.plain and not R then -- (L1805) the record-only "health" row, every arm's
            local who = tostring(st.H.ctl.class) .. " " .. tostring(st.H.Hekili.State.spec.key)
            ab.record("health", ("%s arm %s seed %d %s"):format(who, armName, seed, M.healthLine(run, st)))
        end
        if i == 1 and run.power.n > 0 then -- the record-only "power" row: every arm's, a replay's too (re-review H4)
            local who = tostring(st.H.ctl.class) .. " " .. tostring(st.H.Hekili.State.spec.key)
            local row = R and "%s arm %s seed %d replay %s" or "%s arm %s seed %d %s"
            ab.record("power", row:format(who, armName, seed, M.powerLine(run)))
        end
        if traced[i] then
            st.H.Hekili.Debug, st.H.Hekili.SaveDebugSnapshot = traced[i][1], traced[i][2]
        end
        if ttd[i] then
            st.H.Hekili.GetGreatestTTD = ttd[i]
        end
        if ttdTarget[i] then
            st.H.Hekili.GetTTD = ttdTarget[i]
        end
        for name, n in pairs(st.H.ns.Facade.secrets) do
            run.secrets[name] = (run.secrets[name] or 0) + n
        end
        if st.layout then -- a viewer arm: the layout's coverage at the fight's end, a line in the arm's .ab file
            local VI = st.H.ns.VirtualStateInternal
            local ctl, Q, P = st.H.ctl, VI.PRESENCE.viewer, VI.presence
            local who = tostring(ctl.class) .. " " .. tostring(st.H.Hekili.State.spec.key)
            -- the fight's CDM audit (Sources/Auras.lua's snapshot counters, per fight) as player/target sums (Task 9)
            local function sum(c)
                local p, tg = 0, 0
                for k, n in pairs(c or {}) do
                    if k > VI.AURA_UNIT then
                        tg = tg + n
                    else
                        p = p + n
                    end
                end
                return p .. "/" .. tg
            end
            local line = (
                "%s seed %d covered %d overflow %d slots %d lag %s facts %s beliefDisagree %s itemDisagree %s"
                .. " lost %s exitFix %s ambiguous %d"
            ):format(
                who,
                seed,
                Q.covered,
                Q.overflow,
                Q.nSlots,
                tostring(ctl.viewer.lag),
                sum(VI.presenceFacts),
                sum(VI.presenceDisagree),
                sum(P and P.disagree),
                sum(P and P.lost),
                sum(VI.auraExitFix),
                Q.ambiguous
            )
            if VI.presenceVerdict or VI.presenceStrike then -- the verdict's per-fight counters, once the belief has them
                line = line .. " verdicts " .. sum(VI.presenceVerdict) .. " strikes " .. sum(VI.presenceStrike)
            end
            if vt and i == 1 then -- verdict arms only: the closes of an aura truly up (M.verdictTruth)
                line = line .. " wrong " .. run.verdictsWrong[1] .. "/" .. run.verdictsWrong[2]
            end
            ab.check(Q.overflow == 0, "layout", line)
            local el = st.edge and edgestats.line(st.H, VI)
            if el then
                ab.check(true, "edge", who .. " seed " .. seed .. " " .. el)
            end
        end
    end
    run.damage = 0 -- our true damage dealt (white wounds count at their land)
    for _, ev in ipairs(W.truth) do
        if ev.src == us and ev.act == "WOUND" and ev.kind ~= "swing" then
            run.damage = run.damage + (ev.amount or 0)
        end
    end
    run.errors, run.misses = 0, {}
    for i, st in ipairs(steps) do
        run.errors = run.errors + #st.H.errors - errors0[i]
        local VI = st.H.ns.VirtualStateInternal -- the arm's Outcomes provider ran (the meter arm's write above is not
        -- reverted by a rebuild: buildDef gives "default")
        assert(not (VI and VI.outcomes) or VI.outcomes.name == arm.outcomes, "outcomes provider is not the arm's")
        for _, name in ipairs(headless.unexpected(st.H, "run")) do
            run.misses[#run.misses + 1] = name
        end
    end
    run.t = t
    if run.cals[1] then
        local sum = 0
        for _, ms in ipairs(run.cals) do
            sum = sum + ms
        end
        run.cal = sum / #run.cals
    end
    if not R then
        local past = tEnd - W.t -- the instances' clocks ran to tEnd: the next base is that + M.GAP
        local decay = decayOf(wo)
        local c = { power = M.rest(W, us, us.pt, us.power, decay, us.powerMax, past), res = {}, items = {} }
        for pt, r in pairs(us.res) do
            c.res[pt] = M.rest(W, us, pt, r.cur, decay, r.max, past)
        end
        if decay then -- (L2441) the first beat M.rest did not take, in the next world's time
            c.beat = select(2, gapBeats(W, us, decay, tEnd))
        end
        -- (SHA-120 r3) an item cooldown (an `itemCooldown` naming its `key`) runs on through the gap as the pool does
        local items, gapEnd = {}, tEnd + M.GAP
        for _, ev in ipairs(W.truth) do
            if ev.kind == "itemCooldown" and ev.src == us and ev.key and not items[ev.key] then
                items[ev.key] = true
                local left = (us.cdUntil[ev.key] or 0) - gapEnd
                if left > 0 then
                    c.items[#c.items + 1] = { key = ev.key, item = ev.item, cd = left }
                end
            end
        end
        L.carry = L.carry or {}
        L.carry[drivers[1].H] = c
    end
    return run
end

--- A viewer arm's Cooldown Manager layout on driver H for the fight of `seed` (scenarios.viewerLayout over the
--- belief's def; the fixture by the character's class from tools/data/cooldownviewer): its layout events. A class with
--- no fixture runs viewer-fixture with no item and says so once in the arm's .ab file.
function M.viewerLayout(H, preset, seed, wo)
    local ctl, I = H.ctl, H.ns.VirtualStateInternal
    local who = tostring(ctl.class) .. " " .. tostring(H.Hekili.State.spec.key)
    local fixture
    if preset == "fixture" then
        local f = loadfile("tools/data/cooldownviewer/" .. tostring(ctl.class):upper() .. ".lua")
        fixture = f and f()
    end
    local o = { pull = wo.pull, duration = wo.duration, fixture = fixture }
    local ev = scenarios.viewerLayout(ctl, I.def, preset, seed, o)
    if ev == nil and not ctl.viewer.skipNoted then
        ctl.viewer.skipNoted = true
        local line = who .. " skipped: no tools/data/cooldownviewer fixture"
        print("\n" .. preset .. " layout: " .. line) -- once a boot, in the log too (review m3)
        ab.check(true, "layout " .. preset, line)
    end
    return ev
end

--- Fight `seed`: run A (ours drives, the oracle shadows) and run B (the oracle drives a fresh world of the same seed).
function M.fight(L, seed, o)
    local a = M.run(L, seed, o, { { H = L.us }, { H = L.oracle, plain = true } })
    local b = M.run(L, seed, o, { { H = L.oracle, plain = true } })
    return a, b
end

-- Flicker: A -> B -> A within 3 ticks in a first-icon sequence, unless the instance pressed B at the tick it showed or
-- the next (`press[i]`: the key it pressed at in-combat tick i, false none; a replay's: the set of keys wowsims cast
-- in [t_i, t_i+1), B excused only if cast before the tick after it showed; nil: no presses). Owner rule
-- 2026-10-26: a show-then-press within one tick is not jitter (a proc at a hard cast's landing, pressed at once).
-- The jitter rule (L1762 round 2): `why` (flicker.changes: by tick, the fact a first-icon change follows, "stale" or
-- false; nil: presses only) also excuses a flip whose change to B and return to A each follow a fact (L1791: a return
-- needs its own), neither stale; `by` (optional) counts the excused ones by the change's fact.
local function flips(seq, n, press, why, by)
    local f = 0
    for i = 1, n - 2 do
        local b = seq[i + 1]
        local p = press and press[i + 1]
        local pressed
        if type(p) == "table" then
            pressed = p[b]
        else
            -- an empty slot (false) is never a press: false also means "no press" (L1791)
            pressed = press and b and (p == b or press[i + 2] == b)
        end
        if seq[i] ~= b and seq[i + 2] == seq[i] and not pressed then
            local w, r = why and why[i + 1], why and why[i + 2]
            if w and r and w ~= "stale" and r ~= "stale" then
                if by then
                    by[w] = (by[w] or 0) + 1
                end
            else
                f = f + 1
            end
        end
    end
    return f
end

-- Cycles to react (§5.1): for each change of the oracle's first icon to X lasting >= 2 ticks, the ticks until ours
-- shows X, censored at the oracle's next change (-1: never). Appends to `out`.
local function reactions(ours, theirs, n, out)
    for i = 2, n - 1 do
        local x = theirs[i]
        if x and x ~= theirs[i - 1] and theirs[i + 1] == x then
            local d = -1
            for j = i, n do
                if theirs[j] ~= x then
                    break
                elseif ours[j] == x then
                    d = j - i
                    break
                end
            end
            out[#out + 1] = d
        end
    end
end

--- An empty tally (M.tally's and M.replay's).
local function blank()
    local m = {
        fights = 0,
        both = 0,
        agree = 0,
        conf = {},
        react = {},
        refused = {},
        attempts = 0,
        episodes = 0,
        readyShort = 0,
        heldReady = 0,
        loOver = 0,
    }
    m.unmatched = {} -- run A's refusals the oracle shadow would not have made (M.unmatched)
    m.refusedB, m.attemptsB = {}, 0 -- the oracle's own, driving run B (the projection's share: §5.2 as built)
    m.A = { combat = 0, full = 0, idle = 0, up = {}, damage = 0, time = 0, flicker = 0, flickerOld = 0 }
    m.B = { combat = 0, full = 0, idle = 0, up = {}, damage = 0, time = 0, flicker = 0, flickerOld = 0 }
    m.oracleFlicker, m.errors, m.raises, m.misses, m.secrets, m.selfCheck = 0, 0, 0, {}, {}, 0
    -- the flips the jitter rule excused (L1762 round 2), ours by fact; the press-only count (the old rule): the oracle's
    m.excused, m.oracleOld = {}, 0
    m.cpu, m.gap, m.focus, m.pressedBy = {}, {}, 0, {}
    m.ratio, m.cal = {}, {} -- per counted tick its cpu over its window's calibration (M.ratios); per counted run their mean
    m.bytes, m.sampled = 0, 0 -- allocated over the sampled ticks (M.BYTES_EVERY)
    m.led = { ours = flicker.merge(), oracle = flicker.merge() } -- run A's ledgers (flicker.ledger): ours, the shadow's
    return m
end

M.TRUTH_SEEDS = 4 -- M.truthRate's calibration fights (fix1_helper's seeds 1-4)
local truthRates = setmetatable({}, { __mode = "k" }) -- by content, then arm/mobHealth/duration/others

--- (L1814) A ttd arm's truth: the killable mob's health lost a second, { A = run A (ours driving), B = run B (the
--- oracle) }, over M.TRUTH_SEEDS fights on a fresh boot of `content` under `o`'s arm (o.mobHealth, o.duration and
--- o.others: a party's damage on the target counts), the rows they would write dropped; one calibration a content,
--- arm, health, duration and party. nil where the mob cannot die (health 1e8 or more: the fight ends at its cap, and
--- both sides answer the unknown, 3600).
function M.truthRate(content, o)
    local health = o.mobHealth or content.WORLD.mobHealth
    if health >= 1e8 then
        return nil
    end
    -- each arm drives its own rate A (live-like review M1)
    local key = (o.arm or ab.arm())
        .. "/"
        .. health
        .. "/"
        .. (o.duration or 180)
        .. "/"
        .. table.concat(o.others or {}, ",")
    local byKey = truthRates[content] or {}
    truthRates[content] = byKey
    if byKey[key] then
        return byKey[key]
    end
    local lost, secs = { A = 0, B = 0 }, { A = 0, B = 0 }
    local check, record = ab.check, ab.record
    ab.check, ab.record = function() end, function() end -- the calibration's rows are not the arm's
    local ok, err = pcall(function()
        local L = M.new(content)
        for seed = 1, M.TRUTH_SEEDS do
            local a, b = M.fight(
                L,
                seed,
                { trace = false, mobHealth = health, duration = o.duration, others = o.others, arm = o.arm }
            )
            for side, r in pairs({ A = a, B = b }) do
                local mob = firstMob(r.W)
                lost[side] = lost[side] + mob.healthMax - mob.health
                secs[side] = secs[side] + r.combat * M.TICK
            end
        end
    end)
    ab.check, ab.record = check, record
    assert(ok, err)
    assert(lost.A > 0 and lost.B > 0 and secs.A > 0 and secs.B > 0, "no damage in the calibration")
    byKey[key] = { A = lost.A / secs.A, B = lost.B / secs.B }
    return byKey[key]
end

--- `n` fights (seeds 1..n, from `o.seed0` + 1) on `L`'s boot: run A and run B each, tallied (§5.1). The first fight
--- runs traced when `o.trace` is unset (one per scenario: the facade's secret passthroughs), and adds no cpu sample
--- (the debug pass's cost is not runtime). Returns the tally; its
--- `focus` (run A's in-combat ticks whose first record of ours has `focus` set) shows a pack's flagged lines ran.
function M.tally(L, n, o)
    o = o or {}
    local m = blank()
    local lo = { tick = 1 / (o.hz or 5), react = o.react or M.REACT }
    -- our ledger's late facts (L1762) where the arm's viewer is on, as loop.run turns it on: the driver only
    local arm = ab.ARMS[o.arm or ab.arm()]
    local lv = { tick = lo.tick, react = lo.react, viewer = arm.viewer }
    -- (L1814) a ttd arm's plain oracle answers the true time left (M.run): the world's calibrated rate, once
    local ttdRate = o.ttdRate
    if ttdRate == nil and arm.ttd then
        ttdRate = M.truthRate(L.content, o)
    end
    if o.hold == nil then
        m.hold = M.HOLD
    else
        m.hold = o.hold
    end
    m.steady = o.steady
    if m.steady == nil then
        m.steady = M.STEADY
    end
    if m.steady == 0 then
        m.steady = false
    end
    for f = 1, n do
        local seed = (o.seed0 or 0) + f
        local po = setmetatable({ trace = o.trace == nil and f == 1 or o.trace, ttdRate = ttdRate }, { __index = o })
        local a, b = M.fight(L, seed, po)
        m.fights = m.fights + 1
        for i = 1, a.combat do
            local x, y = a.ours[i], a.theirs[i]
            if x and y then
                m.both = m.both + 1
                if x == y then
                    m.agree = m.agree + 1
                else
                    local key = y .. " -> " .. x
                    m.conf[key] = (m.conf[key] or 0) + 1
                end
            end
        end
        reactions(a.ours, a.theirs, a.combat, m.react)
        for why, k in pairs(a.refused) do
            m.refused[why] = (m.refused[why] or 0) + k
        end
        for why, k in pairs(a.unmatched) do
            m.unmatched[why] = (m.unmatched[why] or 0) + k
        end
        m.attempts, m.episodes = m.attempts + a.attempts, m.episodes + a.episodes
        m.readyShort = m.readyShort + a.readyShort
        m.heldReady = m.heldReady + a.heldReady
        m.loOver = m.loOver + a.loOver
        m.focus = m.focus + a.focus
        for key, k in pairs(a.pressedBy) do
            m.pressedBy[key] = (m.pressedBy[key] or 0) + k
        end
        for why, k in pairs(b.refused) do
            m.refusedB[why] = (m.refusedB[why] or 0) + k
        end
        m.attemptsB = m.attemptsB + b.attempts
        -- the shadow takes the world's facts (its frame: the shared events), never the viewer's late ones nor a band
        m.oracleFlicker = m.oracleFlicker + flips(a.theirs, a.combat, a.shadowPress, flicker.changes(a.frames[2], lo))
        m.oracleOld = m.oracleOld + flips(a.theirs, a.combat, a.shadowPress)
        m.led.ours = flicker.merge(m.led.ours, flicker.ledger(a.frames[1], lv))
        m.led.oracle = flicker.merge(m.led.oracle, flicker.ledger(a.frames[2], lo))
        for side, r in pairs({ A = a, B = b }) do
            local s = m[side]
            s.combat, s.full, s.idle = s.combat + r.combat, s.full + r.full, s.idle + r.idle
            s.damage, s.time = s.damage + r.damage, s.time + r.combat / (o.hz or 5)
            local why = side == "A" and flicker.changes(a.frames[1], lv) or nil -- run B has no frames: presses only
            s.flicker = s.flicker + flips(r.ours, r.combat, r.pressed, why, side == "A" and m.excused or nil)
            s.flickerOld = s.flickerOld + flips(r.ours, r.combat, r.pressed)
            for key, k in pairs(r.up) do
                s.up[key] = (s.up[key] or 0) + k
            end
        end
        for _, r in ipairs({ a, b }) do
            m.errors, m.raises = m.errors + r.errors, m.raises + r.raises
            for _, name in ipairs(r.misses) do
                m.misses[name] = true
            end
            for name in pairs(r.secrets) do
                m.secrets[name] = true
            end
            for _, k in pairs(r.selfCheck) do
                m.selfCheck = m.selfCheck + k
            end
        end
        for _, ms in ipairs(a.cpu) do
            m.cpu[#m.cpu + 1] = ms
        end
        M.ratios(a.cpu, a.cals, M.CAL_EVERY, m.ratio)
        m.cal[#m.cal + 1] = a.cal
        m.bytes, m.sampled = m.bytes + a.bytes, m.sampled + a.sampled
        for _, g in ipairs(a.gap) do
            m.gap[#m.gap + 1] = g
        end
    end
    return m
end

M.blank = blank
M.flips = flips

--- One replay of wowsims log `R` (replay.lua) on `L`'s boot: ours alone on the log's world, no presses, wowsims's
--- next cast as `theirs` each tick. A tally for summary and line: the per-tick agreement with wowsims's next cast
--- (reported) and `dec` { both, agree, conf } (our first on-GCD icon just before each on-GCD cast of wowsims's).
function M.replay(L, R, o)
    local a = M.run(L, 1, setmetatable({ replay = R, trace = false }, { __index = o or {} }), { { H = L.us } })
    local m = blank()
    m.fights = 1
    for i = 1, a.combat do
        local x, y = a.ours[i], a.theirs[i]
        if x and y then
            m.both = m.both + 1
            if x == y then
                m.agree = m.agree + 1
            else
                local key = y .. " -> " .. x
                m.conf[key] = (m.conf[key] or 0) + 1
            end
        end
    end
    reactions(a.ours, a.theirs, a.combat, m.react)
    local s = m.A
    s.combat, s.full, s.idle, s.damage, s.time = a.combat, a.full, a.idle, a.damage, a.combat / (o and o.hz or 5)
    local tick = 1 / (o and o.hz or 5)
    local viewer = ab.ARMS[o and o.arm or ab.arm()].viewer -- our ledger's late facts (L1762)
    s.flicker =
        flips(a.ours, a.combat, a.pressed, flicker.changes(a.frames[1], { tick = tick, viewer = viewer }), m.excused)
    s.flickerOld = flips(a.ours, a.combat, a.pressed)
    m.B = s -- one side: a replay has no oracle run (the line's A/B fields read 1)
    m.errors, m.raises, m.cpu = a.errors, a.raises, a.cpu
    m.cal[1], m.bytes, m.sampled = a.cal, a.bytes, a.sampled
    M.ratios(a.cpu, a.cals, M.CAL_EVERY, m.ratio)
    for _, name in ipairs(a.misses) do
        m.misses[name] = true
    end
    m.led.ours = flicker.ledger(a.frames[1], { tick = tick, react = o and o.react or M.REACT, viewer = viewer })
    -- the decision points' flips (loop.run) and our unjustified retracted readies that wowsims's own cast of that
    -- ability within a tick confirms as wrong
    m.dec = { both = 0, agree = 0, conf = {}, flips = a.dec.flips, confirmed = 0 }
    m.hold = M.HOLD
    if o and o.hold ~= nil then
        m.hold = o.hold
    end
    m.steady = M.STEADY
    if o and o.steady ~= nil then
        m.steady = o.steady
    end
    if m.steady == 0 then
        m.steady = false
    end
    for _, e in ipairs(m.led.ours.entries) do
        if e.kind == "retracted" and e.slot == 1 and not e.justified then -- the now slot (the jitter rule, L1762)
            local te = a.frames[1].t[e.tick]
            for _, d in ipairs(R.decisions) do
                if d.key == e.from and math.abs(d.t - te) <= tick + 1e-9 then
                    m.dec.confirmed = m.dec.confirmed + 1
                    break
                end
            end
        end
    end
    for i, y in ipairs(a.dec.theirs) do
        local x = a.dec.ours[i]
        m.dec.both = m.dec.both + 1
        if x == y then
            m.dec.agree = m.dec.agree + 1
        else
            local key = y .. " -> " .. tostring(x)
            m.dec.conf[key] = (m.dec.conf[key] or 0) + 1
        end
    end
    return m
end

-- The `p` quantile of a list (sorted in place).
local function quantile(list, p)
    table.sort(list)
    return list[math.max(1, math.ceil(p * #list))] or 0
end

--- The tally's derived metrics: agreement, react (median, p90, share never; in ticks), refusals per 100 attempts by
--- reason (per100; per100U the unmatched ones, M.unmatched; per100B the oracle's own in run B), episodes per minute,
--- damage per second A / B, full-power and GCD-idle shares and debuff uptimes (A, B), flicker per minute (ours, the
--- oracle's), CPU per Update (mean, p99 ms; cpuRatio the mean of each tick's ms over its window's calibration
--- (M.ratios), calMean the counted runs' mean calibration ms; bytes allocated per Update, sampled, reported only), and
--- the tally's focus and run A's presses by key (pressedBy) (neither in M.line).
function M.summary(m)
    local r = { focus = m.focus, pressedBy = m.pressedBy, readyShort = m.readyShort or 0, heldReady = m.heldReady or 0 }
    r.loOver = m.loOver or 0
    r.agreement = m.agree / math.max(1, m.both)
    local reacted, never = {}, 0
    for _, d in ipairs(m.react) do
        if d < 0 then
            never = never + 1
        else
            reacted[#reacted + 1] = d
        end
    end
    r.reactMedian, r.reactP90 = quantile(reacted, 0.5), quantile(reacted, 0.9)
    r.never = never / math.max(1, #m.react)
    r.per100, r.per100B, r.per100U = {}, {}, {}
    for why, k in pairs(m.refused) do
        r.per100[why] = 100 * k / math.max(1, m.attempts)
        r.per100U[why] = 100 * (m.unmatched[why] or 0) / math.max(1, m.attempts)
    end
    for why, k in pairs(m.refusedB) do
        r.per100B[why] = 100 * k / math.max(1, m.attemptsB)
    end
    local minutes = m.A.time / 60
    r.episodes = m.episodes / math.max(1e-9, minutes)
    r.dps = (m.A.damage / math.max(1e-9, m.A.time)) / math.max(1e-9, m.B.damage / math.max(1e-9, m.B.time))
    for _, side in ipairs({ "A", "B" }) do
        local s = m[side]
        r["full" .. side], r["idle" .. side] = s.full / math.max(1, s.combat), s.idle / math.max(1, s.combat)
        r["up" .. side] = {}
        for key, k in pairs(s.up) do
            r["up" .. side][key] = k / math.max(1, s.combat)
        end
    end
    r.flicker, r.oracleFlicker = m.A.flicker / math.max(1e-9, minutes), m.oracleFlicker / math.max(1e-9, minutes)
    -- the press-only count (the rule before L1762 round 2) beside it, and the flips the jitter rule excused, by fact
    r.flickerOld, r.oracleFlickerOld = m.A.flickerOld / math.max(1e-9, minutes), m.oracleOld / math.max(1e-9, minutes)
    r.excused = m.excused
    r.led, r.ledO = flicker.summary(m.led.ours, minutes), flicker.summary(m.led.oracle, minutes)
    r.retracted, r.retractedO = r.led.now.retracted, r.ledO.now.retracted -- the gated now slot (L1762)
    local sum = 0
    for _, ms in ipairs(m.cpu) do
        sum = sum + ms
    end
    r.cpuMean, r.cpuP99 = sum / math.max(1, #m.cpu), quantile(m.cpu, 0.99)
    sum = 0
    for _, x in ipairs(m.ratio) do
        sum = sum + x
    end
    r.cpuRatio = sum / math.max(1, #m.ratio)
    sum = 0
    for _, ms in ipairs(m.cal) do
        sum = sum + ms
    end
    r.calMean = sum / math.max(1, #m.cal)
    r.bytes = m.bytes / math.max(1, m.sampled)
    if m.dec then
        r.decisions = m.dec.agree / math.max(1, m.dec.both)
    end
    return r
end

-- A confusion table's top three disagreements, "key count" joined by "; ".
local function top3(conf)
    local list = {}
    for key, k in pairs(conf) do
        list[#list + 1] = { key, k }
    end
    table.sort(list, function(x, y)
        return x[2] > y[2] or (x[2] == y[2] and x[1] < y[1])
    end)
    local top = {}
    for i = 1, math.min(3, #list) do
        top[i] = list[i][1] .. " " .. list[i][2]
    end
    return table.concat(top, "; ")
end

--- One line for a failure message: the summary, the confusion table's top three disagreements (oracle -> ours) and
--- the believed power minus the truth where they disagree (mean), reported, never gated.
--- The refusal list of a summary, every reason either side has.
function M.refusedLine(r)
    local keys, refused = {}, {}
    for why in pairs(r.per100) do
        keys[why] = true
    end
    for why in pairs(r.per100B) do
        keys[why] = true
    end
    for why in pairs(keys) do
        refused[#refused + 1] = ("%s %.1f (oracle %.1f, unmatched %.1f)"):format(
            why,
            r.per100[why] or 0,
            r.per100B[why] or 0,
            r.per100U[why] or 0
        )
    end
    table.sort(refused)
    return table.concat(refused, ", ")
end

function M.line(m)
    local r = M.summary(m)
    local up = {}
    for key, v in pairs(r.upA) do
        up[#up + 1] = ("%s %.2f/%.2f"):format(key, v, r.upB[key] or 0)
    end
    table.sort(up)
    local gap = 0
    for _, g in ipairs(m.gap) do
        gap = gap + g
    end
    local line = (
        "fights=%d agreement %.3f (%d ticks); react median %d p90 %d never %.3f; ready while short %d; held while ready %d; refused per 100 [%s], episodes %.2f/min; "
        .. "dps A/B %.3f; full %.3f/%.3f idle %.3f/%.3f; uptime [%s]; flicker %.2f/min (oracle %.2f); "
        .. "errors %d raises %d self-check %d; cpu mean %.2f p99 %.2f ms ratio %.3f (calibration %.2f ms) "
        .. "bytes("
        .. (luajit and "lj" or "puc")
        .. ") %.0f per Update; top [%s]; power est-truth at disagreements %.1f" -- per VM: a LuaJIT count is not a PUC one
    ):format(
        m.fights,
        r.agreement,
        m.both,
        r.reactMedian,
        r.reactP90,
        r.never,
        r.readyShort,
        r.heldReady,
        M.refusedLine(r),
        r.episodes,
        r.dps,
        r.fullA,
        r.fullB,
        r.idleA,
        r.idleB,
        table.concat(up, ", "),
        r.flicker,
        r.oracleFlicker,
        m.errors,
        m.raises,
        m.selfCheck,
        r.cpuMean,
        r.cpuP99,
        r.cpuRatio,
        r.calMean,
        r.bytes,
        top3(m.conf),
        gap / math.max(1, #m.gap)
    )
    if m.dec then -- a replay's headline (loop.replay): every other line is unchanged
        line = line .. ("; decisions on-GCD %.3f (%d) top [%s]"):format(r.decisions, m.dec.both, top3(m.dec.conf))
        line = line
            .. ("; decision flips %d (%.1f per 100), retracted confirmed by wowsims %d"):format(
                m.dec.flips,
                100 * m.dec.flips / math.max(1, m.dec.both),
                m.dec.confirmed
            )
    end
    local x = r.excused
    line = line
        .. ("; flicker press-only %.2f (oracle %.2f) excused [press %d; avoid %d; aura %d; target %d; band %d; verdict %d]"):format(
            r.flickerOld,
            r.oracleFlickerOld,
            x.press or 0,
            x.avoid or 0,
            x.aura or 0,
            x.target or 0,
            x.band or 0,
            x.verdict or 0
        )
    line = line .. "; " .. flicker.line(r.led, r.ledO) -- the flicker ledger's fields, last (layout.md's columns)
    if m.hold then
        line = line .. "; hold on"
    end
    if m.steady then
        line = line
            .. "; steady icons on"
            .. (type(m.steady) == "number" and m.steady > 1 and " (hold " .. m.steady .. ")" or "")
    end
    return line
end

return M
