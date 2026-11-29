-- tests/Game/harness/flicker.lua (headless loop design §5.1, the flicker ledger): what moved on the displayed slots
-- tick to tick, and why, from per-tick frames loop.lua records (one frame per instance: the queue's first three
-- positions, Primary's numIcons, and the focus entry; their waits and costs; the belief's power band; the cooldowns
-- of the shown abilities) and the world's events between two polls (shared by the instances on one world). Pure:
-- no instance, no world; flicker_spec.lua drives it on synthetic frames. Class-neutral: abilities are names.
--
-- Kinds, per slot: a DIP (the slot's icon leaves and returns within WINDOW ticks), a FLASH (an icon appears and
-- leaves within WINDOW ticks, the slot moving on to another), a RETRACTED READY (the slot's icon shown ready, within
-- WINDOW ticks shown waiting again), a WAIT oscillation (the same icon's wait jumping up more than one poll's worth
-- above its countdown: the snap-back; a wait that falls early is a gain arriving, not counted). The cause class is read from the belief and the events at the change's two polls, first match:
-- press (our cast or a spend), avoid (an avoid of ours), credit (a provisional credit vetoed: the estimate fell with
-- no spend, or a pending swing ended with no credit), usability (an answer cut the floor, the estimate steady: G7),
-- cooldown (a believed cooldown of either icon moved off its countdown), aura (an aura or form edge), swing (a swing
-- of ours, or a pending one at either poll: the swing window), near-tie (the two icons' waits within one poll at the
-- earlier poll), unknown. A press, an avoid or an aura change justifies a change; the all-slot numbers count the rest.
--
-- The jitter rule (L1762, the owner 2026-11-23): jitter is the now icon flip-flopping with no new fact. The gate reads
-- slot 1 only (M.summary's `now`), a now<->next swap tagged on it (slot 2's icon taking slot 1, or slot 1's going to
-- slot 2 and back); slots 2-3 (`next`) and the focus (`focus`) are reported. A change with a fact is a correction,
-- never counted: the three classes above, and the facts the world emits at the change (`fact`): a death of our target
-- or a retarget, an aura edge at the change, and in an arm with the Cooldown Manager on (o.viewer) two late ones: an
-- aura edge one poll before the change (its light lands 3-5 ms after the edge, past the poll's end or flushed a poll
-- late) and the first change within LATE after a miss of our press (the CDM verdict: the belief learns of a lost avoid
-- row at cast + 1.0 s, at its next drain). A retraction takes only facts after its icon turned ready. A builder's lost combo point
-- and an avoid's refund come in the same instant as the avoid row (world.lua W.hit, W.effects): the avoid class.
-- The old all-slot numbers stay as they were (M.summary's top-level fields: history comparable).
-- Round 2 (L1762): the gated flicker (loop.flips, first icon) takes the same facts per change (M.changes): a flip whose
-- change follows a fact at its poll is a correction, unless that poll or the return's is stale. Two more facts: a
-- crossing of the belief's power band (the band the power family applied moved, the belief inside it), and `stale`, the
-- same crossing with the belief outside it: the reading follows an answer older than the band (lane B4 round 4's
-- Fury class A and B), which vetoes every fact at its poll but our own press (a spend after the band's stamp).
-- The return (L1791, the owner 2026-11-23: "new facts are always required"): in a, b, a the return to a needs its own
-- new fact too, in loop.flips and in the ledger's dips; one aura edge is one fact, so its late light at the next poll
-- does not excuse the change after the one it already excused.
-- The spend resource (L2004, the owner's rulings 2026-11-27): a crossing of the band of the resource the ability the
-- change brings in spends at that poll (its cost there above 0: loop.lua queue), the belief inside it, is the band fact
-- too (a Cat's mana spell under the displayed energy); outside it, no fact. Staleness counts per resource: a stale
-- displayed band vetoes the poll's facts (`stale`) but not that fresh crossing of the incoming ability's own resource.
local M = {}

M.WINDOW = 5 -- ticks (1 s at 5 Hz): an episode ends within this or is not one
M.SLOTS = 4 -- queue positions 1-3 (Primary's numIcons) and the focus entry
M.FOCUS = 4
M.EVENTS = { "cast", "spend", "avoid", "aura", "swing", "target", "miss", "press", "outcome" }
M.LATE = 1.5 -- s: the CDM verdict's window (Auras.lua W0 1.0 s) plus one unforced update (0.5 s)
local EPS = 1e-6
local JUSTIFIED = { press = true, avoid = true, aura = true }

--- The world's events between two polls, by in-combat tick: one table per run, shared by its instances' frames.
function M.events()
    local ev = {}
    for _, k in ipairs(M.EVENTS) do
        ev[k] = {}
    end
    return ev
end

--- An empty frame over the run's events `ev`: per slot name, wait, cost (in the character's power, 0 otherwise); per
--- tick lo, est, hi (the belief), truth (the world's power), pend (a swing pending: GAP AK), cd ({ [name] = believed
--- cooldown remaining } for the abilities shown this tick or the last), gcd (the world's GCD remaining), t, bLo and
--- bHi (the power band the belief last applied, I.bandUsedLo/Hi; false or nil: none); per slot res (the resource its
--- ability spends, the cost declaration's lowercase key; false: none) and by that key bands[key] = { bLo, bHi, lo, hi }
--- by tick (the band the belief applied to that resource, the belief's lo and hi; nil: none applied).
function M.frame(ev)
    local f = { n = 0, name = {}, wait = {}, cost = {}, res = {}, bands = {}, ev = ev }
    for s = 1, M.SLOTS do
        f.name[s], f.wait[s], f.cost[s], f.res[s] = {}, {}, {}, {}
    end
    f.lo, f.est, f.hi, f.truth, f.pend, f.cd, f.gcd, f.t = {}, {}, {}, {}, {}, {}, {}, {}
    f.bLo, f.bHi = {}, {}
    f.facts = {} -- by tick the belief's fact counter (Facade.FactCount, lane R14): beside the ledger's own facts
    return f
end

local function waitOf(f, i, x)
    for s = 1, M.SLOTS do
        if f.name[s][i] == x then
            return f.wait[s][i]
        end
    end
    return nil
end

local function event(f, c)
    local ev = f.ev
    return ev.cast[c] or ev.spend[c] or ev.avoid[c] or ev.aura[c]
end

-- A crossing of the belief's power band at poll c: the band it applied moved since c - 1; "stale" when the belief lies
-- outside it (its reading follows an answer older than the band), else true; false: no crossing.
local function band(f, c)
    local lo, hi = f.bLo[c], f.bHi[c]
    if not lo or c < 2 or (lo == f.bLo[c - 1] and hi == f.bHi[c - 1]) then
        return false
    elseif f.hi[c] < lo - EPS or f.lo[c] > hi + EPS then
        return "stale"
    end
    return true
end

-- A crossing at poll c of the band of resource `key` (f.bands) the belief follows (lies inside); outside it, none.
local function crossed(f, key, c)
    local b = key and f.bands[key]
    local lo, hi = b and b.bLo[c], b and b.bHi[c]
    if not lo or c < 2 or (lo == b.bLo[c - 1] and hi == b.bHi[c - 1]) then
        return false
    end
    return b.hi[c] >= lo - EPS and b.lo[c] <= hi + EPS
end

-- The jitter rule's fact at poll c of slot s beyond the cause classes (L1762): a death or retarget, an aura edge now or
-- (`viewer`: the Cooldown Manager on, its light late) one poll before, a band crossing the belief follows: of the
-- displayed power, or (L2004) of the resource the ability the change brings in spends, else nil.
local function fact(f, c, viewer, s)
    local ev = f.ev
    if ev.target[c] then
        return "target"
    elseif ev.aura[c] or (viewer and c > 1 and ev.aura[c - 1]) then
        return "aura"
    elseif band(f, c) == true or crossed(f, f.res[s][c], c) then
        return "band"
    end
    return nil
end

--- The jitter rule on slot 1's changes (L1762 round 2: the gated flicker, loop.flips): by poll c where the first icon
--- changed, the fact it follows ("press", "avoid", fact()'s, or in a `viewer` arm "verdict": the first change left
--- without one within LATE after a miss of our press), "stale" (a displayed band crossing the belief lies outside: every fact
--- but our press and the incoming ability's own fresh spend crossing vetoed, L2004 A), else false. o: tick, viewer.
function M.changes(f, o)
    local why, ev, name = {}, f.ev, f.name[1]
    for c = 2, f.n do
        if name[c] ~= name[c - 1] then
            local w
            if ev.press[c] then -- our cast or spend, a ranged auto shot's not (loop.lua `press`)
                w = "press"
            elseif band(f, c) == "stale" then
                -- staleness counts per resource (L2004 A): the incoming ability's own fresh crossing stands
                w = crossed(f, f.res[1][c], c) and "band" or "stale"
            elseif ev.outcome[c] then -- an avoid row of ours, a ranged auto shot's not (loop.lua `outcome`)
                w = "avoid"
            else
                w = fact(f, c, o.viewer, 1) or false
                -- the late light of the edge the change at c - 1 followed is that change's fact, not a new one (L1791)
                if w == "aura" and not ev.aura[c] and why[c - 1] == "aura" then
                    w = false
                end
            end
            why[c] = w
        end
    end
    local late = math.ceil(M.LATE / o.tick - EPS)
    for k = 1, o.viewer and f.n or 0 do
        if ev.miss[k] then
            for c = k + 1, math.min(f.n, k + late) do
                if why[c] == false then
                    why[c] = "verdict"
                    break
                end
            end
        end
    end
    return why
end

-- The cause class of a change between polls p and c (= p + 1) involving icons a (before) and b (after); a == b (a
-- retracted ready): a near-tie when another shown icon's wait was within one poll of it at p (re-ranked).
local function cause(f, p, c, a, b, tick)
    local ev = f.ev
    if ev.cast[c] or ev.spend[c] then
        return "press"
    elseif ev.avoid[c] then
        return "avoid"
    elseif f.est[c] < f.est[p] - EPS or (f.pend[p] and not f.pend[c] and f.est[c] <= f.est[p] + EPS) then
        return "credit"
    elseif f.lo[c] < f.lo[p] - EPS then
        return "usability"
    end
    for _, x in ipairs({ a, b }) do
        local cp, cc = x and f.cd[p][x], x and f.cd[c][x]
        -- half a poll: a stall of one poll at a cooldown's end (0.5 held where 0.3 was due) is off by one tick
        if cp and cc and math.abs(cc - math.max(0, cp - tick)) > tick / 2 + EPS then
            return "cooldown"
        end
    end
    if ev.aura[c] then
        return "aura"
    elseif ev.swing[c] or f.pend[p] or f.pend[c] then
        return "swing"
    end
    local wa, wb = a and waitOf(f, p, a), b and waitOf(f, p, b)
    if a ~= b and wa and wb and math.abs(wa - wb) <= tick + EPS then
        return "near-tie"
    elseif a == b and wa then
        for s = 1, M.SLOTS do
            local x = f.name[s][p]
            if x and x ~= a and math.abs(f.wait[s][p] - wa) <= tick + EPS then
                return "near-tie"
            end
        end
    end
    return "unknown"
end

-- The engine's stated wait after a retraction of `x` in slot `s` at poll c: its cooldown, its cost, the GCD, else a
-- condition (an aura, an APL line).
local function reason(f, s, c, x, react, tick)
    local w, cd, k = f.wait[s][c], f.cd[c][x], f.cost[s][c]
    if cd and cd > react and cd >= w - tick then
        return "cooldown"
    elseif k > 0 and f.lo[c] < k then
        return "cost"
    elseif f.gcd[c] > react and f.gcd[c] >= w - tick then
        return "gcd"
    end
    return "condition"
end

--- The ledger of frame `f` (o: tick, react, window, viewer: the arm's Cooldown Manager on, L1762's late facts):{ entries, gapLo, gapEst }. Each entry { kind, slot, tick (the
--- change's poll), from, to, len (ticks), cause, justified, lo, est, truth (at the change), cost (the slot's, 0:
--- not cost-gated), floor (the floor crossed the cost while the estimate stayed above it: floor jitter); a retracted
--- one adds ready (its first ready tick), wait, reason and the belief's delta between the two polls: loP/loC, estP/estC,
--- pendP/pendC, cdP/cdC (the icon's believed cooldown remaining, false: untracked) }. gapLo/gapEst: lo - truth and est - truth at every
--- cost-gated decision (the first icon's cost inside the belief's band, lo < cost <= hi) and every change of a
--- cost-gated slot.
function M.ledger(f, o)
    local tick, react, W = o.tick, o.react, o.window or M.WINDOW
    local led = { entries = {}, gapLo = {}, gapEst = {} }
    local n = f.n
    for i = 1, n do
        local k = f.cost[1][i]
        if k > 0 and f.lo[i] < k and k <= f.hi[i] then
            led.gapLo[#led.gapLo + 1], led.gapEst[#led.gapEst + 1] = f.lo[i] - f.truth[i], f.est[i] - f.truth[i]
        end
    end
    local function add(e, s, p, c)
        e.slot, e.tick = s, c
        e.cause = e.cause or cause(f, p, c, e.from, e.to, tick)
        e.old = e.justified or JUSTIFIED[e.cause] or false -- the all-slot numbers' rule
        -- a retraction's fact is its ready run's (ledger below): fact() at c reaches back to the run's first poll
        e.fact = not e.old and (e.fact or (e.kind ~= "retracted" and fact(f, c, o.viewer, s))) or nil
        e.front = e.old or e.fact ~= nil
        if e.kind == "dip" then -- the return to `from` needs its own fact (L1791): a cause class or a fact at its poll
            local j = c + e.len
            local back = cause(f, j - 1, j, f.name[s][j - 1], e.from, tick)
            back = JUSTIFIED[back] and back or fact(f, j, o.viewer, s)
            -- the late light of the change's own aura edge is the change's fact, not the return's
            if back == "aura" and not f.ev.aura[j] and j - 1 == c and (e.cause == "aura" or e.fact == "aura") then
                back = nil
            end
            e.back = back
        end
        e.justified = e.front and (e.kind ~= "dip" or e.back ~= nil)
        if s == 1 and (e.kind == "dip" or e.kind == "flash") then -- a now<->next swap
            e.swap = f.name[2][p] == e.to or f.name[2][c] == e.from
        end
        e.lo, e.est, e.truth = f.lo[c], f.est[c], f.truth[c]
        local k = f.cost[s][p] > 0 and f.cost[s][p] or f.cost[s][c]
        e.cost, e.floor = k, false
        if k > 0 then
            e.floor = (f.lo[p] >= k) ~= (f.lo[c] >= k) and f.est[p] >= k and f.est[c] >= k
            led.gapLo[#led.gapLo + 1], led.gapEst[#led.gapEst + 1] = e.lo - e.truth, e.est - e.truth
        end
        led.entries[#led.entries + 1] = e
    end
    for s = 1, M.SLOTS do
        local name, wait = f.name[s], f.wait[s]
        -- icon changes: dips and flashes
        local i = 2
        while i <= n do
            local a, b = name[i - 1], name[i]
            if a ~= b then
                local j = nil
                -- an empty slot never dips: an icon appearing in it and leaving is a flash
                for k = i + 1, a and math.min(n, i + W) or 0 do
                    if name[k] == a then
                        j = k
                        break
                    end
                end
                if j then
                    add({ kind = "dip", from = a, to = b, len = j - i }, s, i - 1, i)
                    i = j + 1
                else
                    local e = i
                    while e < n and name[e + 1] == b do
                        e = e + 1
                    end
                    if e - i + 1 <= W and e < n then
                        add({ kind = "flash", from = a, to = b, len = e - i + 1 }, s, i - 1, i)
                    end
                    i = e + 1
                end
            else
                i = i + 1
            end
        end
        -- readiness and waits of the same icon
        local since = nil -- the current ready run's first tick
        for c = 1, n do
            local x = name[c]
            local ready = x and wait[c] <= react
            local p = c - 1
            local same = p >= 1 and name[p] == x and x
            if ready and not (same and wait[p] <= react) then
                since = c
            elseif same and not ready and wait[p] <= react then
                if since and c - since <= W then
                    local len = 0
                    while c + len <= n and name[c + len] == x and wait[c + len] > react do
                        len = len + 1
                    end
                    local just, why = false, nil
                    for k = since + 1, c do
                        -- not fact(): its late aura reaches back to `since`, the edge that made the icon ready
                        just, why = just or event(f, k), why or (f.ev.target[k] and "target")
                    end
                    add({
                        kind = "retracted",
                        from = x,
                        to = x,
                        len = len,
                        ready = since,
                        wait = wait[c],
                        reason = reason(f, s, c, x, react, tick),
                        justified = just,
                        fact = not just and why or nil,
                        loP = f.lo[p],
                        loC = f.lo[c],
                        estP = f.est[p],
                        estC = f.est[c],
                        pendP = f.pend[p],
                        pendC = f.pend[c],
                        cdP = f.cd[p][x] or false,
                        cdC = f.cd[c][x] or false,
                    }, s, p, c)
                end
            elseif same and wait[c] > math.max(0, wait[p] - tick) + tick + EPS and not event(f, c) then
                add({ kind = "wait", from = x, to = x, len = 1 }, s, p, c)
            end
        end
    end
    -- a miss of our press found late (the CDM verdict, `viewer` arms only): the first unjustified change of each slot
    -- within LATE after it
    -- shortcut: any own avoid row of kind spell or strike (a ranged auto shot's too); split by press if a floor needs it
    local late = math.ceil(M.LATE / tick - EPS)
    for k = 1, o.viewer and n or 0 do
        if f.ev.miss[k] then
            -- an entry's poll still short of a fact: the change's, else a dip's return (L1791)
            local first, at = {}, {}
            for _, e in ipairs(led.entries) do
                local x, t = first[e.slot], e.front and e.tick + e.len or e.tick
                if not e.justified and t > k and t <= k + late and (x == nil or t < at[x]) then
                    first[e.slot], at[e] = e, t
                end
            end
            for _, e in pairs(first) do
                if e.front then
                    e.back = "verdict"
                else
                    e.fact, e.front = "verdict", true
                end
                e.justified = e.kind ~= "dip" or e.back ~= nil
            end
        end
    end
    return led
end

--- Ledgers merged across fights (`into` nil: a new one; `led` nil: none).
function M.merge(into, led)
    into = into or { entries = {}, gapLo = {}, gapEst = {} }
    for _, key in ipairs({ "entries", "gapLo", "gapEst" }) do
        for _, x in ipairs(led and led[key] or {}) do
            into[key][#into[key] + 1] = x
        end
    end
    return into
end

local function quantile(list, p)
    local t = {}
    for i, x in ipairs(list) do
        t[i] = x
    end
    table.sort(t)
    return t[math.max(1, math.ceil(p * #t))] or 0
end

local function abs(list)
    local t = {}
    for i, x in ipairs(list) do
        t[i] = math.abs(x)
    end
    return t
end

-- "key n" of a count table's top `k`, joined by "; ".
local function top(counts, k)
    local list = {}
    for key, v in pairs(counts) do
        list[#list + 1] = { key, v }
    end
    table.sort(list, function(x, y)
        return x[2] > y[2] or (x[2] == y[2] and x[1] < y[1])
    end)
    local out = {}
    for i = 1, math.min(k, #list) do
        out[i] = list[i][1] .. " " .. list[i][2]
    end
    return table.concat(out, "; ")
end

--- A merged ledger over `minutes` of combat: per minute dips, flashes (not our presses'), retracted readies and wait
--- oscillations (unjustified), justified retractions (per minute), the top causes of the dips and flashes, their p90
--- length (ticks), the top retracted and wait abilities (ability:cause), floor jitter (count), the decision gaps
--- (lo - truth and est - truth: median, p90 of the magnitude, n), and `byKind` counts (all slots) for the report.
--- Those are the old all-slot numbers. The jitter rule's (L1762), per minute, the unjustified episodes of each kind
--- (dips, flashes, retracted, waits; swaps: the now<->next ones among the dips and flashes): `now` (slot 1, gated),
--- `next` (slots 2-3) and `focus` (reported); `facts` counts slot 1's changes the rule's facts justified, by fact.
function M.summary(led, minutes)
    local mins = math.max(1e-9, minutes)
    local r = { dips = 0, flashes = 0, retracted = 0, justified = 0, waits = 0, floor = 0, facts = {} }
    local causes, lens, rtop, wtop, bySlot = {}, {}, {}, {}, {}
    local group = { "now", "next", "next", "focus" }
    for _, key in ipairs({ "now", "next", "focus" }) do
        r[key] = { dips = 0, flashes = 0, swaps = 0, retracted = 0, waits = 0 }
    end
    local plural = { dip = "dips", flash = "flashes", retracted = "retracted", wait = "waits" }
    for _, e in ipairs(led.entries) do
        local g = r[group[e.slot]]
        if not e.justified then
            g[plural[e.kind]] = g[plural[e.kind]] + 1
            g.swaps = g.swaps + (e.swap and 1 or 0)
        elseif e.fact and e.slot == 1 then
            r.facts[e.fact] = (r.facts[e.fact] or 0) + 1
        end
        local slot = bySlot[e.slot] or {}
        bySlot[e.slot] = slot
        if e.kind == "dip" or e.kind == "flash" then
            if e.cause ~= "press" then
                local key = e.kind == "dip" and "dips" or "flashes"
                r[key] = r[key] + 1
                causes[e.cause] = (causes[e.cause] or 0) + 1
                lens[#lens + 1] = e.len
                slot[e.kind] = (slot[e.kind] or 0) + 1
            end
        elseif e.kind == "retracted" then
            if e.old then
                r.justified = r.justified + 1
            else
                r.retracted = r.retracted + 1
                local key = tostring(e.from) .. ":" .. e.cause .. "/" .. e.reason
                rtop[key] = (rtop[key] or 0) + 1
                slot.retracted = (slot.retracted or 0) + 1
            end
        elseif e.kind == "wait" then
            r.waits = r.waits + 1
            local key = tostring(e.from) .. ":" .. e.cause
            wtop[key] = (wtop[key] or 0) + 1
            slot.wait = (slot.wait or 0) + 1
        end
        if e.floor and not e.old and e.cause ~= "press" then
            r.floor = r.floor + 1
        end
    end
    r.counts = { dips = r.dips, flashes = r.flashes, retracted = r.retracted, waits = r.waits }
    for _, key in ipairs({ "dips", "flashes", "retracted", "justified", "waits" }) do
        r[key] = r[key] / mins
    end
    for _, g in ipairs({ r.now, r.next, r.focus }) do
        for key, v in pairs(g) do
            g[key] = v / mins
        end
    end
    r.causes, r.top = causes, top(causes, 2)
    r.lenP90 = quantile(lens, 0.9)
    r.rtop, r.wtop, r.bySlot = top(rtop, 2), top(wtop, 2), bySlot
    r.gapN = #led.gapLo
    r.gapLoMed, r.gapLoP90 = quantile(led.gapLo, 0.5), quantile(abs(led.gapLo), 0.9)
    r.gapEstMed, r.gapEstP90 = quantile(led.gapEst, 0.5), quantile(abs(led.gapEst), 0.9)
    return r
end

--- The ledger's fields for a loop line: ours `s` and the oracle shadow's `o` (M.summary): the old all-slot fields, then
--- the jitter rule's (L1762): `now` (gated), its facts, `next` and `focus` (dips/flashes/retracted/waits per minute).
function M.line(s, o)
    local function g(x)
        return ("%.2f/%.2f/%.2f/%.2f"):format(x.dips, x.flashes, x.retracted, x.waits)
    end
    local facts = ("target %d; aura %d; verdict %d"):format(
        s.facts.target or 0,
        s.facts.aura or 0,
        s.facts.verdict or 0
    )
    local now = ("; now dips %.2f flashes %.2f swaps %.2f retracted %.2f/min (oracle %.2f) waits %.2f; facts [%s]"):format(
        s.now.dips,
        s.now.flashes,
        s.now.swaps,
        s.now.retracted,
        o.now.retracted,
        s.now.waits,
        facts
    ) .. "; next " .. g(s.next) .. "; focus " .. g(s.focus)
    return (
        "dips %.2f flashes %.2f; top [%s]; p90 length %d ticks; retracted %.2f/min (oracle %.2f) [%s] justified %.2f; "
        .. "waits %.2f/min (oracle %.2f) [%s]; floor jitter %d; at cost lo-truth %.1f/%.1f est-truth %.1f/%.1f (%d)"
    ):format(
        s.dips,
        s.flashes,
        s.top,
        s.lenP90,
        s.retracted,
        o.retracted,
        s.rtop,
        s.justified,
        s.waits,
        o.waits,
        s.wtop,
        s.floor,
        s.gapLoMed,
        s.gapLoP90,
        s.gapEstMed,
        s.gapEstP90,
        s.gapN
    ) .. now
end

--- A display hold's state (M.hold), one per instance per run.
function M.newHold()
    return { name = {}, time = {}, cost = {}, res = {}, rawN = {}, rawT = {} }
end

--- The display-side hold experiment (o.hold, off by default): queue `q` (slots 1..SLOTS: name, time, cost, res) as shown
--- after holding each slot's change one poll. A slot shows its new state (icon, ready or not) once the raw queue
--- has held it two polls; before that it shows the last shown one. Unheld: a retraction (the shown icon no longer
--- ready: a hold never keeps a ready the engine withdrew) and any change after our own cast (`cast`: the addon sees
--- its own cast succeed, and the queue moves on from it).
function M.hold(h, q, react, cast)
    for s = 1, M.SLOTS do
        local n, w = q.name[s], q.time[s]
        local r, hn, hw = w <= react, h.name[s], h.time[s]
        local keep = false
        if hn ~= nil and not cast then
            local pn, pw = h.rawN[s], h.rawT[s]
            local same = n == hn and r == (hw <= react)
            local persisted = n == pn and r == (pw <= react)
            local retract = n == hn and hw <= react and not r
            keep = not (same or persisted or retract)
        end
        h.rawN[s], h.rawT[s] = n, w
        if keep then
            q.name[s], q.time[s], q.cost[s], q.res[s] = hn, hw, h.cost[s], h.res[s]
        end
        h.name[s], h.time[s], h.cost[s], h.res[s] = q.name[s], q.time[s], q.cost[s], q.res[s]
    end
end

return M
