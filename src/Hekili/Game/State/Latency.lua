-- Game/State/Latency.lua
-- The latency table (refactor plan Pr-1, L1827; belief-purpose-taxonomy 3.1): one row per CHANNEL of the client, how
-- late (or early) it shows a change, with its unit, source, ledger row (or, where no row exists, the document or
-- capture it comes from: the DM research, P log 2, capture G, the unit-registry spec, TDF) and purpose. The files
-- that used a copy of a value read its row by name, so a measurement changes one row. Loaded after VirtualState.lua,
-- before the families.
-- Sources: measured (a capture or log), wowsims, ruling (owner or review), design (a margin chosen over a core value),
-- unmeasured (guessed or carried over from TDF with no Forever measurement: the probe list). Purposes are the
-- taxonomy's (ATT attribution, STALE-P an answer older than our change, STALE-A age, EXCL kept out of learning, HOLD,
-- CLAMP, DL a verdict deadline, SUPER superseded by a measurement). Learned channels (a travelling spell's flight lag,
-- Events/Tickets.lua; the band library's Latency(), Sources/Bands.lua) have no constant and no row.

local _, ns = ...
local I = ns.VirtualStateInternal

local Lat = { rows = {}, names = {} }
I.Lat = Lat

Lat.SOURCES = { measured = true, wowsims = true, ruling = true, design = true, unmeasured = true }

--- Adds channel `name`: its lag (seconds, or a list by hand or reference), unit, source, ledger row or document, and
--- purposes.
--- Load time only.
local function row(name, lag, unit, source, ledger, purpose)
    assert(not Lat.rows[name] and Lat.SOURCES[source], name)
    Lat.rows[name] = { lag = lag, unit = unit, source = source, ledger = ledger, purpose = purpose }
    Lat.names[#Lat.names + 1] = name
end

--- Channel `name`'s lag (its i-th entry for a list). An unknown name raises. Load and build time only: callers keep
--- the value in a local or a field.
function Lat.lag(name, i)
    local v = assert(Lat.rows[name], name).lag
    if i then
        return v[i]
    end
    return v
end

-- Ours: our cast, its rows and its reads.
row("own.row.early", 0.025, "s", "measured", "L361, L1763 (1-22 ms lead)", "ATT") -- Events/Rows.lua EARLY
row("wound.frame", 0.05, "s", "measured", "capture G 177249/177250", "ATT") -- Events/Melee.lua M.SAME_FRAME
-- The one-frame rows (wound.frame, aura.read) are equal by value only (taxonomy 7.3): merging them needs a measurement.
row("aura.read", 0.05, "s", "unmeasured", "L576 (carried over)", "STALE-P") -- I.SAME_FRAME
row("own.tick", 0.1, "s", "unmeasured", "TDF Belief.OWN_TICK (carried over)", "ATT") -- Families/Swing.lua
row("gcd.edge", 0.1, "s", "unmeasured", "checkpoint G3", "ATT") -- Families/Casts.lua GCD_EDGE
row("channel.stop", 0.05, "s", "unmeasured", "aura audit C11 (no probe)", "ATT") -- Families/Now.lua FINISH_TOL
-- A builder's combo point after its success: 29 of 33 in its frame, 4 at 0.102-0.119 s; 0.3 covers the tail.
row("cp.avoid", 0.3, "s", "measured", "L1847 (n = 33), L1840", "ATT, DL") -- Families/Now.lua PT_AVOID

-- Swings.
row("swing.lag", { 0.474, 0.703, 1.686 }, "s", "measured", "P log 2, G5 (seeds, learned online)", "ATT, SUPER")
row("swing.lag.spread", { 0.060, 0.020, 0.020 }, "s", "measured", "P log 2, G5 (seeds, learned online)", "ATT")
-- the longest landing lag per hand (measured 1287 / 1686 ms plus a margin): L.PAIR_WINDOW_MS, I.LIFT_WINDOW
row("swing.land", { 1.5, 2.0 }, "s", "measured", "P log 2", "ATT, STALE-A")
-- a chosen cut-off, not a measured lag: between the latest row of the swing before (0.063 s after the next swing, 1.0 s
-- swings, solo live captures; the pairing is inferred) and the shortest real landing (0.134 s, P log 2)
row("swing.land.min", 0.1, "s", "design", "L703", "ATT") -- Events/Rows.lua YOUNG
row("combat.first", 0.01, "s", "ruling", "U10 (second melee capture)", "ATT") -- Events/Rows.lua first swing

-- The client's answers.
-- The usability answers' lag: the core's def.oracleMin at the build (the harness's usableDelay); 0.1 until then.
-- Also R.topLag (L2243): with band.stamp, the regen a short answer's published top keeps (Families/Resources.lua).
row("usable.shows", 0.1, "s", "unmeasured", "L1784 (probe G7)", "STALE-P, SUPER, ATT") -- I.GAIN_SHOWS
row("usable.flip", 0.15, "s", "unmeasured", "TDF Belief.PIN_EXACT (carried over)", "CLAMP") -- I.PIN_EXACT
-- The client's delay before a band fires, past the library's Latency(): three frames at 60 fps. Rage, energy and the
-- aura stacks; mana has its own measured row below (probe L1800 measured mana only).
row("band.margin", 0.05, "s", "unmeasured", "L1670 (design bound), probe L1800", "STALE-P, EXCL") -- I.BAND_MARGIN
-- Mana's (I.BAND_MARGIN_MANA): the client's delay before a band shows a change of ours, past the library's Latency()
-- (the hold, I.bandShows) and after our event (a stamp near it, I.NearStamp). L1800 probe p111: a change can move a
-- client step late (7 of 89 spends: 0.094-0.124 s after the success), then the band stamps 2 frames after (0.067 s at
-- 30 fps) and calls back one frame past Latency(): 0.124 + 0.067 = 0.191 s, so 0.2 (frame counts: about 0.16 at 60 fps).
row("band.margin.mana", 0.2, "s", "measured", "L1800 (p111: spends n = 89, stamps), L1967", "STALE-P, EXCL")
-- How late a band crossing's stamp can be against the value's own crossing (L1800 probe p111, out of combat): the bar
-- moves in 0.1 s client steps (to 0.116 s at 63 fps, a step rounded up to a frame) plus a frame of firing jitter; a
-- pair's start read at its whole point (crossing) needed at most 0.143 s over 47 live pairs (0.129 read at the whole
-- point), so 0.15. In the rule not measured (no pair); its 0.4 s of whole-point rounding is the crossing's value side,
-- not this row. A regen pair's floor side reads with it, R.pinOver (an exact flip's yes lags its crossing by at most a
-- client step: 0.116 s, L2122) and R.topLag (L2243: with usable.shows, the regen a short answer's published top keeps).
-- One row for every power: the stamp is the band source's frame delay, the same path for each, measured on mana.
row("band.stamp", 0.15, "s", "measured", "L1800 (p111: pair max 0.143 s, n = 47), L1967", "CLAMP") -- I.BAND_STAMP
-- The server's regen sync under the client's 0.1 s steps (L1800 probe p111, out of combat): every 2.022 s, adjacent
-- spacing median 2.026, max 2.133 (n = 101). The first one after a five-second rule's end pays the interval since the
-- sync before at the new rate (3 of 3), so the value jumps there: a regen pair that may hold that sync keeps the
-- estimate, at the call only widens the range, and still teaches the spread (calibrate). 2.133 is the out-of-combat sample max (n = 101); in combat unmeasured (L2124 REGEN revisits).
row("regen.sync", 2.133, "s", "measured", "L1800 (p111: n = 101), L1967", "EXCL") -- I.REGEN_SYNC
-- The client's mana steps (L1800 probe p111: UnitPower, the band and usability move in 0.1 s steps at the regen rate,
-- never per frame): the floor counts only whole steps since its last fact (L2349; Families/Resources.lua gridCut).
row("regen.step", 0.1, "s", "measured", "L1800 (p111), L2349", "CLAMP") -- I.REGEN_STEP
-- Cast to Cooldown Manager light p99 27 ms, max 109, one 323 ms debuff (L448, L361): Sources/Auras.lua HOLD and
-- REFRESH_LAG.
row("cdm.light", 0.35, "s", "measured", "L448, L361", "HOLD, STALE-P, CLAMP")
-- A light polled a drain before our cast's event was logged: this drain's fold or the one before (Families/Auras.lua).
row("cdm.lead", 2, "drains", "ruling", "review S3 (cdm-default)", "STALE-P")
-- Seconds of regen a capped read sits under the cost: past the core's READY 0.05 (Engine/Output.lua), by hand. Kept a
-- belief row: READY + 0.01 is not 0.06 in doubles, and reading READY would be a new core number in def (lane 1 page).
row("display.cap", 0.06, "s", "design", "L1827 (plan: CAP_WAIT vs READY)", "HOLD, CLAMP") -- I.CAP_WAIT

-- Rows and units (docs/research/2026-10-23-damagemeter-api.md, DM 2-4, 7).
row("wound.taken", 0.6, "s", "measured", "DM research (389-565 ms)", "EXCL, DL") -- I.TAKEN_ROW_LAG
row("meter.merge", 0.003, "s", "measured", "DM research", "ATT") -- Outcomes/Meter.lua
row("meter.swing", 0.015, "s", "measured", "DM research", "ATT")
row("meter.spell.taken", 0.005, "s", "measured", "DM research", "ATT")
row("meter.taken.far", 0.6, "s", "measured", "DM research", "ATT")
row("meter.taken.near", 0.3, "s", "measured", "DM research", "ATT")
row("unit.dup", 0.005, "s", "unmeasured", "unit-registry spec (none stated)", "ATT") -- Sources/Units.lua
row("unit.kill", 0.010, "s", "unmeasured", "unit-registry spec (none stated)", "ATT")

-- a plain aura read at most this long before our cast, or after it, shows its effect (Auras.lua)
I.SAME_FRAME = Lat.lag("aura.read")
I.CAP_WAIT = Lat.lag("display.cap")

-- The core's usability lag replaces the load value at the build (Families/Resources.lua re-reads I.GAIN_SHOWS then).
I.OnBuild(function(def)
    if def.oracleMin then
        Lat.rows["usable.shows"].lag = def.oracleMin
    end
end)
