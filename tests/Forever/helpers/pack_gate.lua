-- tests/Forever/helpers/pack_gate.lua: the per-pack headless gate (class-completion plan, "The per-pack gate"), the
-- Arms gate's body made class-neutral: `world` is a pack's tests/Forever/helpers/<class>_world.lua (the loop's
-- content), `label` the spec name printed before " solo:". Thresholds: headless loop design §5.2 (as built: the plan's
-- Deviations 7-8, 14-15); the Arms values they were set on: helpers/arms_gate.lua.
local assert = require("luassert")
local loop = require("Game.harness.loop")
local ab = require("Game.harness.ab")

local M = {}

-- The most cost refusals per 100 attempts the oracle shadow would not have made (loop.unmatched), a plain bar.
M.UNMATCHED = 3
-- Per label where a named cause re-based it (measured, rounded up to the next 0.1; floors only move up from here).
M.UNMATCHED_BY = {
    -- 5.8 at seeds 1-3 (was 0.5): harness corrected to the measured swing timing (2026-10-22); the world enters
    -- execute range at our swing, a landing lag before the client's rows show it
    ["Arms"] = 5.9,
    -- a tightening: RF-LAND (592b5b291) dropped the 0.4 row (L2318), which left the label on the plain 3 while every arm
    -- reads no cost refusal (seeds 1-20 LuaJIT on 0ae7d3e75; Mac default 50921497917, shipped 50921536605, bands
    -- 50921573989)
    ["Warrior Protection"] = 0,
}

-- The first-icon agreement bar per label, 0.85 where not named (M.gate); a named bar is the measured seeds 1-20 value
-- rounded down, with its cause.
M.AGREEMENT_BY = {
    -- owner ruling 2026-11-20 (L1516): 0.8452 (14959 / 17698) on integ/0.10.1 8e31c1cb7, seeds 1-20 (21-40 / 41-60:
    -- .8758 / .8646); cause: conservative proc-free rage forecast (no-optimistic-proc rule: swing width f4789d144, the
    -- sim's forecast swings step the floor by value - width, so shield_slam -> thunder_clap / sunder_armor where the
    -- truth's Unbridled Wrath procs pay first); .8502 on the lane alone, the harness-timing poll tie re-times the rest.
    -- Revisit after the floor-above-truth lane (L1504)
    -- FLOORS-W2C (L2391, L2165, L2468, L2397): 0.845 -> 0.800. Mac 51051147413, .8002 (21-40 / 41-60: .8074 / .8075).
    -- Of 3346 disagreement polls: honest floor at the 40 / 20 lines 1517, top under the truth 835, other forecast start
    -- 979. The fix costs .020 on the same fights. SB-11601 rewrites the line
    -- FLOORS-130 (Mac 51267517391 on d3f337aa8): 0.800 -> 0.875, the Shield Block line (sb-11601): .8756 (21-40 / 41-60:
    -- .8670 / .8688)
    -- SWING-CLOCK-135: 0.875 -> 0.871 (.8711). Before, belief and oracle both ran on a swing clock wrong in 83% of the polls
    -- and so agreed on a wrong swing; now both have the real one (0.8% off). Where our rage floor equals the truth the
    -- disagreements fell (51 -> 29 polls); where it stands under the truth they rose (2068 -> 2177): L2391 + L2165
    -- RAGE-FLOOR-135: 0.871 -> 0.870 (.8706). Seeds 21-40 / 41-60: .869 / .859, before .869 / .878. Traced on 41-60: all
    -- 2491 disagreements have the floor under the truth, the rise where the oracle presses Heroic Strike or Shield Block
    -- (L2165, L2391): before, a white hit that never came lifted the floor over those lines
    ["Warrior Protection"] = 0.870,
}

-- The first-icon reaction bar's p90 (ticks) per label, 3 where not named (M.gate).
M.REACT_P90_BY = {}

-- The flicker floors at 20 fights: per label the first-icon flicker/min (loop.flips: an A -> B -> A over three ticks,
-- not counted when the instance pressed B at the tick it showed or the next, owner rule 2026-10-26, nor, since the
-- jitter rule L1762 round 2 and L1791, when the change to B and the return to A each follow a fact at their own poll
-- and neither poll is stale) and the
-- unjustified retracted readies/min (tests/Game/harness/flicker.lua). One rule for this table and M.ARM_FLOORS (L1814,
-- batch 5 integration): a floor is the reading on seeds 1-20, the set every gate runs (a flicker or retracted floor
-- + 0.01: the line rounds to two decimals); seeds 21-40 / 41-60 stand beside it as the spread (parry-haste spec
-- decision 63: the loops are deterministic but a world change reorders every seeded fight). Older rows' comments
-- record the earlier worst-of-three floors. A floor only moves down, except with a named cause recorded beside it.
-- The spread (L2493 (3)):
-- - The gate number stays the seeds 1-20 reading (flicker + .01). It is never the mean or the worst of three; that would
--   have let shipped flips go from 7 to 13 unseen.
-- - Each rage row's comment records the three sets and the 60-fight figure.
-- - A red is not judged on one set. The lane reads seeds 1-60 on base and tip, same seeds. Worse means more counted
--   flips, a larger held or floor-over-truth sum, or a lower agreement mean.
--   - Not worse, and the first divergent poll named: it is re-timing. The lane re-floors at its reading with
--     `<lane>@<sha>` and that divergence in the comment; the lane review checks it. No decider.
--   - Worse: a tracer classes what was added, then a decider.
-- - Green on seeds 1-20 is not a pass for a lane that changes rage, the forecast or fight timing; it reports the
--   60-fight figures.
-- The cause field (refactor lane 4, L1827): every floor field above 0 here and in M.ARM_FLOORS names in its row's
-- `cause` table why the floor sits at its value now: "L<n>" (a ledger row), "<lane>@<commit>" (the lane or branch and
-- the commit, 7+ hex, that set it), several joined by " + ", or "untraced" alone (the HAR-1 queue:
-- tools/floors.lua untraced). A re-measure that only tightens names the re-measure (L1814 for batch 5), except a
-- floor above 0 only because of an untraced baseline (L1504): it stays untraced, so the HAR-1 queue keeps it. A value
-- that rose with no traced cause is untraced; an untraced baseline that rises with a named part-cause stays untraced,
-- and the row comment names the part (L1988, RES-1). An arm row's cause explains its excess over this table. A
-- re-floor changes a value and its cause together; pack_gate_spec checks the format. A 0 field needs no cause.
-- Guardian is reported (M.gate's bars and the oracle + K bar are not asserted) but floored: its row below is applied
-- on the reported branch too (gap CH).
-- Flicker re-floored on forever-gap-bd (2026-10-26): the loop's cast bar on each instance's clock (gap BD) made every
-- hard cast and channel visible, and a proc or instant shown at a cast's landing and pressed at once (show-then-press)
-- is no longer counted; every pack's flicker fell (base f09656c8e -> after, seeds 1-20: e.g. Balance 2.36 -> 0.03,
-- SM Ruin 4.81 -> 0.25, Arcane 1.50 -> 0.02, Feral 1.80 -> 1.35). Retracted floors unchanged (the counter does not
-- touch them; lowered to the same rule where they sat above it: Fury L60 0.4 -> 0.2, Smite 0.9 -> 0, Elemental and
-- Affliction 0.1 -> 0). Fury L60's retracted readies: the pre-existing swing-forecast class (a cost-gated ability shown
-- ready on a swing's forecast rage).
-- readyShort (loop.readyShort, the owner's rule dim never promote): ticks an icon was pressed as ready with the truth before
-- the press under its cost and nothing in flight, worst of seeds 1-20 / 21-40 / 41-60, a floor that only tightens; absent
-- is 0. The class left over is swing-paid rage: a forecast swing's gain shows a cost-gated ability ready (Arms, Fury, Guardian).
-- loOver (L1504, the danger mirror: the floor never above the truth): run A's combat polls whose believed floor `lo`
-- sat over the world's power at the same poll, before that poll's press, by more than loop.LO_EPS (0.05); every gated
-- label, absent is 0; worst of seeds 1-20 / 21-40 / 41-60 with a traced cause, a floor that only tightens.
-- heldReady (loop.heldReady, the mirror): ticks our first icon waited past REACT while the truth covered its cost and the
-- oracle shadow showed the same icon ready; the worst of seeds 1-20 / 21-40 / 41-60 on the fix-round-4 sweep (gap CG), a
-- floor that only tightens. Agreement compares names only, so these passed it. The class left over, per family (the
-- fix-round-4 review's per-tick trace of the three head seed sets; base is identical on every pack, the floors are its
-- measurement): Hunters, one tick per episode, the first icon's wait (0.06-0.5 s) read from a floor a few units under
-- the truth at a cost crossing (gap BT's lag bias: the client answers a gain late, G7; its capped variant, the short
-- answer heard a poll ago), Arcane Shot's shared cooldown's last 0.5 s under CD_PROBE and the cost-0 waits; the icon
-- shows one poll later. Rage: Fury L24 2142 ticks in 746 episodes, 297 of them multi-tick (longest 14), 1104 ticks
-- waiting over 0.5 s (before the world's off hand paid by rank: most of it was that artefact, see Fury L24's row);
-- Heroic Strike (1801 ticks: cost 15, lo 30-33, truth 41-45) waits on the APL's own
-- `rage.lo>=40` (Fury (wowsims.com).simc :52), a condition wait on a rage floor 10-35 under truth, not a cost
-- wait; Arms sunder_armor 2.81 s (8 ticks, lo 30, truth 43.7), 175 ticks over 20 under truth. Mana: Retribution a
-- 14-tick judgement episode (2.68 s, lo 68, truth 97); Protection 43 multi-tick episodes (lo 25 under); Fire fire_blast
-- 1.6-3.8 s, lo 46-62 under truth, 124 at worst. Energy: Subtlety an 18-tick rupture episode right after Cold Blood
-- (3.6 s, cost 25, truth 38-42), UNEXPLAINED, not traced (gap CJ with Fire's and the rage floors' depths). Beast
-- Mastery's 2288 / 1929 / 2512 -> 129 / 120 / 121 and Marksmanship's 104 / 140 / 117 -> 101 / 112 / 101 were gap CG (an
-- affordable Serpent Sting held dim for up to 22 s). Limit: the metric counts the first icon only, on the seeds a pack
-- gates (1-20; the floor is the worst of three), so it would have caught Beast Mastery's regression (2288 > 129) but
-- not Marksmanship's (104 <= 112 at seeds 1-20: its Serpent Sting presses 15 -> 26 moved only 3 ticks there, the lost
-- presses hiding under another first icon or an oracle wait).
M.FLICKER = {
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0.04 / 0.04 / 0.04, readyShort 0 / 0 / 0, heldReady 315 / 221 / 228):
    -- flicker 0.3 -> 0.05 (S, steady icons on by default; the measured worst + 0.01: the line rounds to two decimals); readyShort 173 -> 0 (C1, a resource wait inside READY reads 0.06)
    -- regen phase lane, cause harness: the indexed poll clock (ledger L606/L667; a rage world has no regen grid) (R6;
    -- seeds 1-20 / 21-40 / 41-60 flicker 0.02 / 0.04 / 0.08, retracted 0.00 / 0.00 / 0.00, readyShort 3 / 0 / 0,
    -- heldReady 271 / 237 / 240): flicker 0.05 -> 0.08, readyShort 0 -> 3, heldReady 340 -> 271
    -- flicker-085 P3 (L872 (2): a pending swing newer than the last swing row is credited one poll after it; seeds
    -- 1-20 / 21-40 / 41-60 heldReady 279 / 237 / 240): heldReady 271 -> 279, all in seed 11 (t 91-152, one per swing). A
    -- float-rounding edge in the Warrior entry's last(), floor((t - swing) / speed), used to credit a landed swing at once
    -- after a parry pull; P3 confirms it one poll later (GAP AK's ORACLE_MIN), so ours shows the oracle's icon waiting
    -- 0.12-0.20 s. Not a rage error (trace: flicker-085 report, "Trace: Arms/Fury held trips")
    -- re-pin e5a9cd2a2d -> e4ef929e54 (0.9 warrior lane, R6; with gap-as-09, avoid-refund-09 and Execute's
    -- refundNowOnAvoid; seeds 1-20 / 21-40 / 41-60 flicker 0.06 / 0.04 / 0.08, retracted 0 / 0 / 0, readyShort 1 / 0 /
    -- 0, heldReady 316 / 239 / 266): readyShort 3 -> 1; heldReady 279 -> 316, per fight (seeds 1-20, the gate's boot)
    -- only seeds 5 (4 -> 30) and 6 (8 -> 19) move: ab8ad0acc (the re-pin kit: the damage-taken rage rows and the
    -- Execute world rule, not split) moves seed 2's kill 4.8 s, so seeds 5 and 6 start on another boot clock and land on the P3 float-rounding edge
    -- above (one held tick per swing, 0.12-0.20 s; each alone on a fresh boot reads 27 / 8 before and after ab8ad0acc);
    -- seed 6 +1 more: the gap-as-09 / avoid-refund-09 merges (field off reads the same) re-times it from 126 s (a
    -- Rend wait 2.79 s, truth 11.0 against its 10)
    -- harness-timing (L1281 a / L1376 B, L1383; cause harness: a poll owns the world's events due within a float step of it, f3ad60903; seeds 1-20 / 21-40 / 41-60 flicker
    -- 0.04 / 0.04 / 0.06, retracted 0, readyShort 0 / 0 / 0, heldReady 322 / 238 / 285): readyShort 1 -> 0, heldReady 316 ->
    -- 322 (seeds 1-20; fights 11 15 -> 16, 13 14 -> 19). First divergence seed 2 t 117.20: a mob swing at
    -- 117.2000000000000x is paid at that poll, not the next; the fights after re-time
    -- integ/0.10.1 re-floor, worst of three (R6; seeds 1-20 / 21-40 / 41-60 on 8e31c1cb7: flicker 0.038 / 0.039 /
    -- 0.057, retracted 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 322 / 238 / 285): flicker 0.08 -> 0.06, retracted 0.1
    -- -> 0
    -- loOver 2998 (L1504 gate, baseline 2026-11-20, 1b824d9fc: 2528 / 2695 / 2998): untraced -> per-cell follow-
    -- up lane (mostly 0.05-2 rage: the floor's scale - spread step, candidate)
    -- jitter rule L1762 round 2 (the gated flicker takes the facts; seeds 1-20 / 21-40 / 41-60 on 46b3ac9b1:
    -- flicker 0.02 / 0.04 / 0.04, press-only 0.04 / 0.04 / 0.06; excused avoid 2): flicker 0.06 -> 0.05 (the
    -- measured worst + 0.01: the line rounds to two decimals), cause "jitter rule L1762: avoid justified"
    -- jitter rule L1791 (a return needs its own fact; seeds 1-20 / 21-40 / 41-60 on e8e94d5c9: flicker 0.04 / 0.04 /
    -- 0.06, press-only 0.04 / 0.04 / 0.06; the newly counted return traced: seed 49 t 68.8 rend > sunder_armor on an
    -- avoid > rend with no fact): flicker 0.05 -> 0.07 (the measured worst + 0.01), cause "jitter rule L1791: a return
    -- needs its own fact". Seeds 1-20 counted one more (0.02 -> 0.04): seed 5 t 130.6 rend > mortal_strike on an avoid
    -- > rend, no fact at the return
    -- lane finisher-miss-fix-2 (seeds 1-20 / 21-40 / 41-60 on 77707bd1a: loOver 2520 / 2690 / 2984): loOver 2998 ->
    -- 2984, the measured worst (swing-avoid pairing, T.SwingPending fixed)
    -- INTEG re-measured: batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not
    -- re-measured): flicker 0.07 -> 0.05, heldReady 322 -> 282, loOver 2998 -> 2465; flicker 0.04
    -- lane eng3-p3 (L138 windows; seeds 1-20, the reading: flicker 0.06, heldReady 285, loOver 2350): Overpower's span
    -- now starts at the dodge's settled outcome, the world's own dodge time, where the CLEU row's stamp was up to 0.5 s
    -- earlier: seed 6 t 28.4 shows Overpower inside the world's span (24.81-29.81; base's ended 29.32) and ends 135
    -- ticks sooner; the re-timed seed 7 meets one slam > mortal_strike > slam flip (t 68.8, not Overpower): flicker
    -- 0.05 -> 0.07 (reading + 0.01); heldReady 282 -> 285 (seeds 6-7: execute +2, mortal_strike / spearing_strike +1)
    -- WT-1 (L2019 (3); Warrior loop worlds pay wowsims damage-taken rage, Game.harness.rage_taken; seeds 1-20, the
    -- readings on 628bed3d7 -> the lane tip; first divergence seed 1 tick 4, the first hit on us: world truth +rage the
    -- pack had booked, est = truth; later fights re-timed): loOver 2350 -> 2413 (ticks 15294 -> 16097; untraced, the
    -- hit agrees), flicker 0.06 -> 0.04. heldReady 285 -> 327 (seeds 21-40: 236 -> 284), traced (wt1-report fix round
    -- 2): every held poll is a landed white swing the world paid inside the 0.1 s usability delay before a poll (the
    -- client still answers no, the belief has not credited it, the oracle shows the press ready). Per fight the count
    -- follows the swing's phase on the 5 Hz grid: Arms's 3.6 s swing is exactly 18 polls, so a fight's swings all land
    -- in that band or none do until a parry haste or a swing reset moves them (held per landed swing in the band 0.69
    -- -> 0.73 / 0.69 -> 0.74; swings in the band 413 -> 449, 340 -> 384). The world change moves phases by re-timing
    -- only, seed 4 on a fresh boot: base held 0 (1 of 32 swings in the band), head 19 (26 of 34): the taken rage leaves
    -- 5.26 after the t 19.2 Sunder (base 4.80), so Overpower (5) is pressed at t 20.8, the shared outcome stream shifts
    -- (the mob's t 20.904 swing: WOUND -> DODGE; ours at 22.612: MISS -> WOUND), and in head we parry the mob at
    -- t 48.612, whose parry haste pulls our swing 51.412 -> 49.972 (0.012 s after a poll -> 0.028 s before one) for the rest of
    -- the fight

    -- FLOOR-1 (seeds 1-20 on floor-1b 750b09c04, the reading; L1814): heldReady 327 -> 331 and loOver 2413 -> 2403, cause L2125 (the
    -- observer ends combat at our own death; A/B with it reverted reads s35's 327 / 2413)
    -- L2232 (WAR-C re-measure on war-110 60dcaca19, seeds 1-20, LuaJIT; the loop world pays Anger Management, 1.5 / 5 s
    -- in combat, as wowsims and the game): loOver 2403 -> 6, heldReady 331 -> 262 (tightenings; loOver's baseline stays
    -- untraced, L1504); shipped / bands read loOver 2 / 2, heldReady 259 / 259
    -- core-110 (c9e43d480, L2263; core-110-review re-review 1, Minor 2): loOver 6 -> 0, a tightening: the Mac reads 0 at
    -- 1628cd43f on default and all four viewer arms (seed 7: 6 -> 0); by A/B to c9e43d480 alone, mechanism untraced
    -- ARMS-111 (L2300; Mac default 49822740996 on 92c190844, seeds 1-20 on one boot, the gate's own run; LuaJIT here the
    -- same line): flicker 0.05 -> 0.10 (oracle 0.30), the reading. The 3d2959e686 re-pin (free Spearing Strike, +15 rage
    -- at cast) puts Arms on the rage cap more often; the gate boot's fights 5, 6, 12, 13 flip a cost-gated icon for one
    -- tick each, and the oracle flips the same: in 5, 12 and 13 a forecast swing that then misses (traced); fight 6's
    -- (rend > mortal_strike > rend) only shown oracle-identical, mechanism untraced. Controller ruling ARMS round 3 (2)
    -- FLOORS-130 (rule E and step 1 of timing-130e; Mac 51267517391 on d3f337aa8, seeds 1-20 / 21-40 / 41-60): flicker
    -- 0.08 -> 0.03 (.025 / .025 / 0), heldReady 262 -> 101 (101 / 79 / 86), tightenings
    ["Arms"] = {
        loOver = 0,
        -- FLOORS-W2C: flicker 0.10 -> 0.08, a tightening (Mac 51051147413, seeds 1-20: reads 0.07)
        flicker = 0.01, -- SWING-CLOCK-135: reads 0
        retracted = 0,
        readyShort = 0,
        heldReady = 59, -- SWING-CLOCK-135
        cause = { flicker = "L2019 + L2300", heldReady = "L2019 + L2075 + L2125 + L2232" },
    }, -- 0.24 / 0.17 / 0.26, 0 / 0.02 / 0
    -- flickerK 0.6 (this label only): seeds 1-20 read 0.85 vs an oracle of 0.30 (gap 0.55; 21-40: 0.81 vs 0.30). W1 made the
    -- oracle quieter, 0.36 -> 0.30, while our own flicker fell to 0.85 (owner 2026-11-03)
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0.26 / 0.3 / 0.19, readyShort 0 / 0 / 5, heldReady 190 / 228 / 203):
    -- flicker 0.9 -> 0.31 (S, steady icons on by default; the measured worst + 0.01: the line rounds to two decimals); readyShort 116 -> 5 (C1, a resource wait inside READY reads 0.06); heldReady 226 -> 228 (cost crossings, lo < cost <= truth, on fights D2 re-times; C1 shows a crossing one update later)
    -- 0.7 warrior lane (R6; re-pin 4b0030a44b/e5a9cd2a2d on integ/0.7 27add4428; seeds 1-20 / 21-40 / 41-60: readyShort 20 / 3 / 9, flicker
    -- 0.16 / 0.30 / 0.30, heldReady 129 / 130 / 186, retracted 0.16 / 0.10 / -): readyShort 5 -> 20. Traced (seeds 1-20, 20 attempts; 21-40
    -- seed 40: 9): every one is a Whirlwind (25) or Bloodthirst (30) pressed as ready 0.02-4.5 rage under its cost (pre 21.2-28.3),
    -- repeated on the 1-3 ticks the first icon stayed ready before the GCD's end, with no cast or spend in flight; the shortfall is
    -- the size of one forecast off-hand swing's rage (the loop world's off hand was at FURY_SPEED 1.9 s then, recipe header; fury-weapons: 1.13 s, the a4bb log's Flurry Axe). Not traced
    -- to the swing time itself: the off-hand forecast is the named class, not measured per event. heldReady/flicker keep their rows
    -- translator-2 (autoTimeToNext: the Bloodrage line), seeds 1-20 ONLY re-measured (not 21-40 / 41-60): readyShort 20 ->
    -- 26 (counter 20 -> 26), every event the class above (Bloodthirst / Whirlwind shown ready a few rage short on a
    -- forecast swing), on fights Bloodrage's rage re-times; heldReady 129 -> 150 inside its bar; retracted 0.2 -> 0.21
    -- (0.16 -> 0.20+/min, the oracle 0.26 -> 0.47): each of the six unjustified retractions (bloodthirst 3, whirlwind 3,
    -- ledger cause credit, reason cost) has one of those readyShort presses inside its ready window (traced per event)
    -- regen phase lane, cause harness: the indexed poll clock (ledger L606/L667; a rage world has no regen grid) (R6;
    -- seeds 1-20 / 21-40 / 41-60 flicker 0.24 / 0.32 / 0.40, retracted 0.20 / 0.00 / 0.00, readyShort 26 / 7 / 1,
    -- heldReady 150 / 136 / 228): flicker 0.31 -> 0.41. The 21-40 / 41-60 rise predates that lane (L757 I1, bisected
    -- on seeds 41-60: 0.30 at a9a6fff9f, 0.40 at 79feadc67): translator-2's merge above (the Bloodrage line), whose
    -- re-measure covered seeds 1-20 only
    -- 0.41 -> 0.49 (L871): wowsims's per-swing Reckless Swings (world and addon) puts the opener's rage between Death Wish's
    -- 10 and Sunder's 15. 4 of the 6 opener flips (seeds 1-20) are a cooldown near-tie at the EARLY_EXIT edge (src/Hekili/Engine/Sim/Core.lua: the EARLY_EXIT list exit and the 0.05 s clash pad);
    -- 2 involve a landed, unpaid swing. Measured .48 / .39 / .44 (seeds 1-20 / 21-40 / 41-60) after the world charge fix 8a5dfbf2a.
    -- 0.49 -> 0.56 (L880): the world's Reckless Swings aura now ends at the 4th charge as in wowsims; the truer world is more
    -- volatile (oracle flicker 0.48 -> 0.68) and ours measures 0.54 against it.
    -- re-pin e5a9cd2a2d -> e4ef929e54 (0.9 warrior lane, R6; with gap-as-09, avoid-refund-09 and Execute's
    -- refundNowOnAvoid; seeds 1-20 / 21-40 / 41-60 flicker 0.18 / 0.34 / 0.49 (oracle 0.65 / 0.61 / 0.70), retracted
    -- 0.07 / 0.04 / 0, readyShort 15 / 2 / 5, heldReady 156 / 169 / 171): tightened to the measurement, flicker 0.56 ->
    -- 0.51 (the measured worst + 0.01), readyShort 26 -> 15, heldReady 228 -> 171; retracted kept
    -- re-pin ab0f: UW 59.5% x 1 rage rolled per hit (wowsims) + HS/Cleave Reckless charge (R6, the world rolling
    -- Unbridled Wrath from its own stream, eb63112ff; seeds 1-20 / 21-40 / 41-60 flicker 0.18 / 0.30 / 0.26 (oracle
    -- 0.67 / 0.48 / 0.40), retracted 0.07 / 0.04 / 0, readyShort 2 / 6 / 5, heldReady 226 / 197 / 229): tightened to the
    -- measurement, flicker 0.51 -> 0.31 (the measured worst + 0.01), readyShort 15 -> 6; heldReady 171 -> 229: the old
    -- world paid no Unbridled Wrath while the kit credited it, so the belief ran ahead of truth; truth now pays it and
    -- the belief's floor counts strikes only (strikeNow's gain spread = the amount; a white swing's floor carried the expected Unbridled Wrath until the
    -- swing width below), so truth covers a cost before our floor more often (lo-truth at cost -1.1 -> -1.4); retracted kept
    -- swing width (wave 0.10.1, L1456 i: a white swing's floor counts no Unbridled Wrath, the hands pass its expected rage as
    -- their value's `width`, and the sim's forecast swings, the pending one included, step the floor by value - width; R6,
    -- seeds 1-20 / 21-40 / 41-60, base 314a87b86 -> 81a216585: flicker 0.18 / 0.30 / 0.26 -> 0.11 / 0.26 / 0.29, retracted
    -- 0.07 / 0.04 / 0 -> 0.04 / 0.04 / 0, readyShort 2 / 6 / 5 -> 6 / 1 / 0, heldReady 226 / 197 / 229 -> 219 / 217 / 226,
    -- dps .976 / 1.028 / 1.017 -> .977 / 1.026 / 1.022): no floor moves (the belief-only step read readyShort 5 / 7 / 6:
    -- a pending off-hand swing's forecast still carried the proc; traced in the lane report). readyShort sits AT its
    -- floor on the gate's set (seeds 1-20: 6, zero headroom): t 55.60 Whirlwind (on the base too: lo 20.00 under truth
    -- 21.43, an off-hand swing pending in the forecast), 17.40-17.80 Bloodthirst (3: lo 25.06 over truth 23.61, a
    -- Reckless Swings land gain on the floor not netted against a rung's lift, L1504), 73.00-73.20 Whirlwind (2: that
    -- reaction's +5 at an off-hand swing the world shows avoided, never taken back, then a short at 20 collapses the band
    -- to 19.99 over truth 15.09; the same L1504 path, reached since the sim's forecast re-timed the fight). The yes
    -- test's proc-aware hand attribution (review I2) changes none of them
    -- integ/0.10.1 re-floor, worst of three (R6; seeds 1-20 / 21-40 / 41-60 on 8e31c1cb7: flicker 0.105 / 0.255 /
    -- 0.294, retracted 0.035 / 0.036 / 0, readyShort 6 / 1 / 0, heldReady 221 / 217 / 226): flicker 0.31 -> 0.3,
    -- retracted 0.21 -> 0.04, heldReady 229 -> 226 (swing width f4789d144, measured 324100d36 -> 8e31c1cb7: retracted
    -- 0.07 / 0.04 / 0 -> 0.04 / 0.04 / 0)
    -- heldReady 226 -> 276 (276 / 259 / 265; L1560): fix (a): a reaction gain netted against its own swing's lift
    -- (L1504/L1538); each boot's first divergence is that netting (3/3; 40/60 fights directly, 20 via carried
    -- learned/world state), after which fights re-time; loGate 1602 -> 728
    -- loOver 754 (L1504 gate, baseline 2026-11-20, 1b824d9fc: 728 / 754 / 699): fix (a) lowered it from 1602 /
    -- 1556 / 1500; the rest untraced -> follow-up lane; a +5 on an avoided swing whose MISS row L.THETA refused
    -- is one traced class (fix 2, after foreign-avoids)
    -- jitter rule L1762 round 2 (the gated flicker takes the facts; seeds 1-20 / 21-40 / 41-60 on 46b3ac9b1:
    -- flicker 0.11 / 0.15 / 0.18, press-only 0.14 / 0.22 / 0.29; excused aura 1, press 3, avoid 2): flicker 0.3
    -- -> 0.19 (the measured worst + 0.01: the line rounds to two decimals), cause "jitter rule L1762: press,
    -- avoid and aura edge justified"
    -- jitter rule L1791 (a return needs its own fact; seeds 1-20 / 21-40 / 41-60 on e8e94d5c9: flicker 0.14 / 0.15 /
    -- 0.25, press-only 0.14 / 0.22 / 0.29; the newly counted return traced: seed 47 t 23.6 heroic_strike > rend on an
    -- avoid > heroic_strike, seed 60 t 3.2 reckless_swings > death_wish on an avoid > reckless_swings, both with no
    -- fact): flicker 0.19 -> 0.26 (the measured worst + 0.01), cause "jitter rule L1791: a return needs its own fact".
    -- Seeds 1-20 counted one more (0.11 -> 0.14): seed 16 t 9.4 sunder_armor > death_wish on an aura edge >
    -- sunder_armor, no fact at the return
    -- lane swing-avoid-fix (L1793; seeds 1-20 / 21-40 / 41-60 on 94134b110: loOver 712 / 737 / 697, base 728 / 754 /
    -- 699; readyShort 8 / 1 / 0, base 6 / 1 / 0; flicker 0.10 / 0.19 / 0.18, base 0.11 / 0.15 / 0.18): loOver 754 ->
    -- 737. readyShort's 6 -> 8 (seed 8, a fight re-timed by a corrected Sunder refund at 43.463, then a PROV swing
    -- still forecast as pending) is left at 6 for the controller's ruling (lane report)
    -- lane finisher-miss-fix (controller ruling): readyShort 6 -> 8, cause "re-timed fight hits T.SwingPending counting
    -- a swing that already holds its own avoid (swing-avoid-fix; fixed in item 5)". The flicker floor 0.19 has no
    -- headroom: seeds 21-40 read 0.19 since swing-avoid-fix (base 0.15), jitter in re-timed fights, not a fact (the
    -- oracle's own flicker on that set 0.37 -> 0.45; swing-avoid-fix review, check 4 and Minor 8)
    -- lane finisher-miss-fix-2 (seeds 1-20 / 21-40 / 41-60 on 77707bd1a: readyShort 4 / 4 / 0, flicker 0.10 / 0.15 /
    -- 0.15, loOver 712 / 753 / 717, heldReady 274 / 265 / 277): readyShort 8 -> 4, cause "T.SwingPending fixed
    -- (finisher-miss-fix item 5)"; flicker 0.19 -> 0.16 (the measured worst + 0.01). loOver 753 and heldReady 277 on
    -- the ungated sets 21-40 / 41-60 sit over their floors, untraced (not loosened; lane report)
    -- INTEG re-measured: batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not
    -- re-measured): flicker 0.26 -> 0.08, readyShort 6 -> 4, heldReady 276 -> 254, loOver 754 -> 701; flicker 0.07,
    -- retracted 0.04 (floor kept)
    -- lane rage-floor (L1992, owner Hull ruling; seeds 1-20 on 4bb3e2a61, the reading: loOver 676, flicker 0.10,
    -- heldReady 264, readyShort 4): loOver 701 -> 676 (the swing scale per booked step inside the hull); flicker 0.08 ->
    -- 0.11 (reading + 0.01): one added press-only flip, seed 9 t 88.2 sunder_armor -> battle_stance -> sunder_armor, the
    -- APL's truth-driven re-rank at a world swing that the oracle makes on the same ticks, in a fight the learned scale
    -- re-times; heldReady 254 -> 264: the belief credits a landed swing at the learned floor factor (~0.75-0.9) while the
    -- forecast prices it at the declared step, so a press shown ready at the swing waits for a pin (factor-1 run 244)
    -- lane eng3-p3 (L138 windows; seeds 1-20, the reading: loOver 731, dps A/B 0.954): seed 1's Berserker-stance weave
    -- runs to the world's Overpower expiry (53.41-58.41; the swing row's stamp gave 57.71), and the boot re-times; the
    -- +55 sits in seeds 10 (+34: seed 9 ends mid-weave in Battle Stance, seed 10 is 43 ticks longer) and 13 (+20: one
    -- stance press a tick later, 87 ticks longer), not near stance swaps (450 -> 451 polls within 3 s of one):
    -- loOver 676 -> 731
    -- WT-1 (L2019 (3); Warrior loop worlds pay wowsims damage-taken rage, Game.harness.rage_taken; seeds 1-20, the
    -- readings on 628bed3d7 -> the lane tip; first divergence seed 1 tick 5, the first hit on us: world truth +rage the
    -- pack had booked; later fights re-timed): loOver 731 -> 539, heldReady 238 -> 240 (floor 264 -> 240), retracted
    -- 0.03 -> 0.00, flicker 0.07 -> 0.18, readyShort 1 -> 10. Flicker, traced (wt1-report fix round): 2 -> 5 flips;
    -- both base flips stay (seed 15 t 3.8 death_wish > sunder_armor > death_wish, no fact either way; seed 16 t 73.0
    -- rend > heroic_strike > rend, the return at an avoid); added: seed 13 t 90.6 sunder_armor > execute > sunder_armor
    -- and seed 16 t 9.6 sunder_armor > death_wish > sunder_armor (the change at an avoid / an aura edge, the return with
    -- no fact: L1791; the seed 16 one is the flip listed above at t 9.4, re-timed), seed 7 t 19.2 bloodthirst > rend >
    -- bloodthirst (no fact either way at Bloodthirst's cost edge, the floor 29.33 over the truth 28.36: L1992's
    -- floor-over-truth signature, which this row's flicker carried; the floor's source at that tick not traced).
    -- readyShort, traced: all 10 (and base's one, seed 3 t 55.6) are presses after our own white swing was avoided (MISS
    -- / DODGE / PARRY) and before its outcome row (0.35-1.1 s later), with the engine's swings.mh_pending or oh_pending
    -- set at every press: seeds 9 t 37.8 / 39.0, 10 t 53.6 / 53.8, 13 t 86.2 / 88.4, 17 t 15.6 / 15.8 / 16.0 / 73.8
    -- (Whirlwind / Bloodthirst 1.8-3.8 under cost; Execute at a true 0.14-0.22, two of them with the floor about 1.5
    -- over the truth from a one-poll belief rise the world did not pay, L2073). The class is L2072 (an avoided white
    -- swing's rage counted before its outcome row; not the swing-avoid-fix one, whose swing already held its avoid),
    -- one press of it on 628bed3d7; the count rise 1 -> 10 is not located (10 is the highest since the 15 -> 6
    -- tightening: 2, 6, 8, 4, 4, 1)

    -- re-pin a4bb3482df (RP-WAR; seeds 1-20, LuaJIT and PUC the same): the new Fury talents (Booming Voice 3 and Improved
    -- Bloodrage 1 out, Enrage 4 in; 8bf7f4609's log header). Traced: the ab0f00e4fc talents on the new pack read the old
    -- row exactly (0.14 / 0 / 10 / 240 / 539), so the pack moves none of it. loOver 539 -> 572, retracted 0 -> 0.04 (one:
    -- bloodthirst:credit/cost, the swing-forecast class of this header), readyShort 10 -> 5, heldReady 240 -> 180;
    -- flicker reads 0.15 and retracted 0.04: both floors + 0.01 (RP-WAR minors round), 0.16 / 0.05
    -- SWING-LO (L2166, swing-lo@2d2894788; seeds 1-20): a late off-hand row credited to the next swing nets the lift its
    -- previous swing holds: loOver 309 -> 252 (the reading). Up, traced, and kept by the Fable decision
    -- (swing-lo-floor-decision.md, L2166; undoing the raise alone leaves the gate red at .315 / 356): flicker 0.272 ->
    -- 0.315, ONE flip more (6 -> 7: fight 2 tick 158 heroic_strike > berserker_rage > heroic_strike, no fact, about 31 s
    -- after that fight's presses re-timed at t 3.6; it sits at the top rung with lo 15-24 under the truth, L2165's
    -- class); heldReady 337 -> 356 (+5 in same-press segments: the honest floor holds a rage.lo>=c line a tick longer;
    -- +14 in re-timed fights)
    -- core-110 fix 2 (L2263, 51fbc93fa: the harness's off-hand row lag clamp; Mac default 49218669492 -> 49218767636,
    -- seeds 1-20 LuaJIT, the four viewer arms the same): agreement .880 -> .904, flicker 0.28 -> 0.18 (oracle .46 -> .36),
    -- heldReady 345 -> 353. Floors: flicker 0.32 -> 0.19 (the flicker reading + 0.01), heldReady 356 -> 353 (the held
    -- reading); shipped and bands keep their own rows
    -- core-110 CORE-D (c9e43d480, L2263 trace: an own-gain crossing records its lift; seeds 1-20 LuaJIT, local):
    -- heldReady 353 -> 354, traced: seed 17 is the same world on both trees; at t 42.8 the base's landed row lifted lo
    -- 30 -> 33.28 (truth 38.50), the fixed belief nets it against the lift an own-gain crossing made after that swing (lo
    -- stays 30, both under the truth), so Heroic Strike's rage.lo wait reaches 0 one poll later (t 43.6, the oracle's
    -- at 43.4): the honest floor holding a rage.lo>=c line a tick longer (the class swing-lo-floor-decision.md kept,
    -- L2166). Everything else the same (agreement .904, flicker 0.18, readyShort 3)
    -- FURY-111 (L2301; fury-111@9ed7237f4, the Rend weave swaps without an Overpower window; Mac default 49956853560 on
    -- e2824c539, the final tip's run 49959976602 reads the same; seeds 1-20 LuaJIT): flicker 0.18 -> 0.23 (oracle .41), retracted 0 -> 0.09, readyShort 3 -> 7 (under
    -- 14, untraced), heldReady 330, agreement .908. The weave re-times every fight: seed 8 t 25.8 bloodthirst >
    -- battle_stance > bloodthirst is the weave's swap shown one poll; the two retracted readies (seeds 5, 17: Bloodthirst
    -- ready on a pending swing that paid nothing) are SWING-FORECAST-RETRACT L2318. Floors the readings + 0.01. loOver
    -- reads 52 (PUC; base 34) under 252: L2167 classes on re-timed fights, the floor stays
    -- WAR-120 (L2339, the 4348258107 Fury build; Mac default LuaJIT, seeds 1-20: base 50451596946 on 8ccca4d76 0.23,
    -- war-120 50450558474 on ab7909275 0.28, oracle .41 -> .79): flicker 0.24 -> 0.29. One counted flip more (5 -> 6;
    -- the new one spearing_strike > death_wish > spearing_strike). Single-change trees, local LuaJIT, the same readings:
    -- the old pack lines with the new talents 0.24, the Spearing Strike swap pair alone 0.28, Execute under Whirlwind
    -- alone 0.24: the swap pair re-times the fights. Not L2320's missing GCD term: the pair with `gcd.remains<=0` reads
    -- 0.33. agreement .908 -> .906, readyShort 7 -> 2, heldReady 330 -> 290, retracted 0.09 -> 0
    -- FLOORS 1.3.0 (L2480, ruling-world2c D): readyShort 14 -> 0, the reading (seeds 1-20 LuaJIT, Mac default 50992046638
    -- on 595ad07f3; shipped 50978341211 and bands 50978374771 read 0 too)
    -- FLOORS-130 (rule E and step 1 of timing-130e; Mac 51267517391 on d3f337aa8, seeds 1-20 / 21-40 / 41-60): loOver 252 -> 35 (35 / 23 /
    -- 24), flicker 0.29 -> 0.15 (.138 / .472 / .139), heldReady 354 -> 248 (248 / 249 / 253), tightenings
    -- REPIN-135-WARRIOR (8a5d75a4c: Reckless Swings' global cooldown 1 -> 1.5 s, in the game since client hotfix 115209, world and
    -- kit; the list is unchanged; LuaJIT, local, seeds 1-20 / 21-40 / 41-60 / 61-80 / 81-100 / 101-120): heldReady 248 / 249 / 253 /
    -- 255 / 325 / 229 -> 285 / 289 / 265 / 296 / 263 / 278, agreement mean .900 -> .886 (seeds 1-20 .921 -> .903). Traced: the
    -- rage of the charges' swings pools half a second longer before the next spender, so the truth stands at Heroic
    -- Strike's 40 with the floor under it on more ticks (3 s after a press 9.0 -> 15.1%, all others 12.0 -> 14.8%; seeds 1-40):
    -- the oracle shows Heroic Strike and ours waits for the floor (L2165). Flicker 0.14 -> 0.19 on seeds 1-20 (3 -> 4
    -- flips, none shared: the fights are re-timed; .24 -> .25 over the six sets): s5 t 53.0 whirlwind > reckless_swings >
    -- whirlwind (a pending swing's forecast, the return at its avoid) and s12 t 37.6 reckless_swings > bloodthirst >
    -- reckless_swings (the avoid's poll) are L2072's class, s13 t 23.6 heroic_strike > battle_stance > heroic_strike is
    -- L2363's queue window, s9 t 12.6 sunder_armor > heroic_strike > sunder_armor mirrors the oracle. Floors: the held
    -- reading, flicker + 0.01
    ["Fury L60"] = {
        loOver = 7, -- RAGE-FLOOR-135: 16 -> 7, 3 episodes: a bleed tick's row credited to a missed swing (L2167), a crossing
        flicker = 0.15, -- reading 0.14 + 0.01, RAGE-FLOOR-135: no white hit forecast after a Heroic Strike
        flickerK = 0.6,
        retracted = 0.10, -- reading 0.09 + 0.01 (L2072 on the weave's re-timed fights); was 0
        readyShort = 0,
        heldReady = 284,
        cause = {
            loOver = "L2019 + rp-war@8bf7f4609 + L2165 + fury-weapons@191f3b79b + L2166",
            flicker = "L1791 + L1992 + L2165 + fury-weapons@191f3b79b + L2166 + L2263 + fury-111@9ed7237f4 + L2072 + war-120@ab7909275 + repin-135-warrior@8a5d75a4c",
            flickerK = "forever-repin@9b802404f",
            retracted = "fury-111@9ed7237f4 + L2072",
            heldReady = "L2019 + rp-war@8bf7f4609 + L2165 + fury-weapons@191f3b79b + L2166 + L2263 + core-110@c9e43d480 + repin-135-warrior@8a5d75a4c",
        },
    }, -- flicker 0.11 / 0.26 / 0.29, retracted 0.04 / 0.04 / 0 (swing width)
    -- new pack (RP-WAR, re-pin a4bb3482df; R6 first measurement, seeds 1-20 on rp-war, LuaJIT: agreement 0.963, flicker
    -- 0.08 (oracle 0.27), retracted 0, readyShort 0, heldReady 228, loOver 3058, dps A/B 0.975): flicker the reading +
    -- 0.01. loOver: the Arms row's class on the same two-hander world (3.6 s swing, Arms's loOver 2413, untraced)
    -- L2232 (WAR-C re-measure on war-110 60dcaca19, seeds 1-20, LuaJIT; Anger Management paid, a part-cause): loOver
    -- 3058 -> 161, heldReady 228 -> 187 (tightenings; untraced baselines stay untraced, L1504); shipped / bands read
    -- loOver 0 / 0, heldReady 165 / 158
    -- FLOORS 1.1.1 slack table (L2290: untraced, slack over twice the reading): flicker 0.09 -> 0.03, the default reading
    -- 0.02 + 0.01 (the one rule: the line rounds to two decimals; Mac 49310955831 LuaJIT on e941a9a0e, PUC 49363602331
    -- the same line); the shipped and bands arms keep their own rows. Cause stays untraced
    -- WAR-120 (L2339; Mac default LuaJIT, seeds 1-20: base 50451596946 on 8ccca4d76, war-120 50450558474 on ab7909275):
    -- loOver 161 -> 189, heldReady 187 -> 211 (agreement .975 -> .973, dps A/B .999 -> .982). Cause: upstream's
    -- Execute under Whirlwind (4348258107, the pack's one rotational change): war-120 with only those two lines swapped
    -- back reads base's 187 and .975 exactly (local LuaJIT)
    -- FLOORS 1.2.0 (rage-batch-ruling.md question 7): loOver 189 kept, its cause rewritten to L2378 (FURY-TRACE rest item
    -- 2: the off-hand pairing refuses a true late off-hand dodge row, M.LR, so the belief keeps the refund lo over the
    -- truth; 1.2.1). RAGE-TRACE-3 read 132 in 11 episodes on 55df58108 (printer on); the default arm's loOver is not
    -- printed by the gate's Mac run, so not re-read here
    -- FLOORS-130 (timing-130e-ruling.md; Mac 51267517391 on d3f337aa8, seeds 1-20 / 21-40 / 41-60): flicker 0.03 -> 0.05: .040 / .062 / .019
    -- (2 / 3 / 1 flips; 3 > 6 over 60 fights by rule E). Part named: E's one-poll flash, a swing's rage the floor reads a poll
    -- late (s9 98.8), and a near-tie (s8 9.2). Fresh fights 61-120, without E > with it: 6 > 3 flips. Tightenings: loOver
    -- 189 -> 146 (146 / 187 / 494, a known class), heldReady 211 -> 195 (195 / 179 / 202)
    ["Fury 2H L60"] = {
        loOver = 0, -- RAGE-FLOOR-135: 129 -> 0
        flicker = 0.05, -- reading 0.02 (21-40: 0.04); the bands arm reads 0.04 on this row
        retracted = 0,
        readyShort = 0,
        heldReady = 186,
        -- heldReady: the 187 baseline is untraced (L1504); traced part: the move 187 -> 211, war-120@ab7909275
        cause = { flicker = "untraced", heldReady = "untraced" },
    },
    -- Fury L24's flicker up with a named cause (2026-11-01): the loop client's answer for Overpower was always no (a
    -- log-only aura) while presses ran on the dodge row; it now follows the world's window, which reorders the fights.
    -- Same world without Warrior.lua's client read: 0.90 / 1.08 / 0.83. Flips are mostly not Overpower; the mechanism is untraced.
    -- readyShort 41 -> 46, heldReady 910 -> 337 (2026-11-01, the world's off hand pays Dual Wield Specialization by the
    -- character's rank: 0 at L24, the cut stops short of it, where it paid 5/5, 1.73 x 1.5, over the pack's 1.73; gap
    -- CJ's trace, about 70% of L24's Heroic Strike holds were this artefact; seeds 1-20 / 21-40 / 41-60, was 26 / 30 /
    -- 17 and 909 / 372 / 853, flicker 0.84 / 1.04 / 0.77, retracted 0.06 / 0.03 / 0.03, oracle 0.34 / 0.70 / 0.39,
    -- agreement .930 / .944 / .918, was .941 / .932 / .934): truth no longer runs ahead of the pack's swing, so a
    -- forecast swing's gain shows a cost-gated ability ready with less overpaid rage behind it. The rise is real, mean
    -- 31 -> 50 over 12 paired seed sets: the overpaid truth was masking the forecast class
    -- flickerK 0.6 (this label only, M.FLICKER_K's own rule: widest gap 0.59; gaps 0.52 / 0.38 / 0.59): the oracle's
    -- flicker read 0.66 / 0.61 / 0.41 -> 0.34 / 0.70 / 0.39 here, but over 12 paired seed sets its mean went .545 -> .458,
    -- paired change -.09 (SD .17), not significant: seed reordering, not a mechanism
    -- readyShort 46 -> 53, heldReady 337 -> 406 (re-pin e2842f0a78, lane 14, R6; seeds 1-20 / 21-40 / 41-60: 53 / 47 /
    -- 47 and 406 / 328 / 260, agreement .942 / .914 / .940, dps A/B .996 / 1.032 / .989, flicker 0.46 / 0.52 / 1.25,
    -- oracle 0.31 / 0.49 / 1.04, retracted 0.06 / 0.06 / 0.16): (1) wowsims's new order puts Heroic Strike above Rend
    -- and the Sunder fallback, so its `rage.lo>=40` wait is the first icon more often (held 120 -> 207 at seeds 1-20,
    -- 198 of them with the truth at 40-60: lo under the truth at the threshold, gap CJ's class); (2) wowsims's Rend line
    -- reads `!debuff.rend.up` (was remains<=3): a Rend MISS tied with a main-hand swing in flight is held by the swing
    -- (UNIT_COMBAT carries no spell id); gap AS gives such an avoid back when the swing's own wound arrives
    -- (Events/Rows.lua:304-309, tieHolder :56-72; reactions_spec.lua:170-192), but a physical WOUND within SAME_FRAME
    -- (0.05 s, Events/Melee.lua:28) after the tied miss pays the avoided cast's still-OPEN ticket at pass 1 (Rend has
    -- no expects and no school, Warrior.lua:1531-1555, so it accepts any wound in its frame); the guard
    -- `T.state[q] == T.OPEN` (Rows.lua:307) then fails, the give-back never fires and the Rend undo (Families/Now.lua)
    -- is lost (paying-row candidates: the old Rend's tick at +24 ms, the swing's own wound at +6 ms), so the belief
    -- keeps Rend up its full 15 s while the oracle shows it ready (51 held ticks, seeds 7 and 20; 17 and 1 in the
    -- other sets): central, exposed not caused. Smallest central fix (not this lane): in route(), for a non-avoid
    -- WOUND whose pass-1 pick p is the tieP of a PROV swing, try tieHolder first. readyShort: 44 of 53 with no swing
    -- in flight; the three traced (seed 1: Sunder, Rend, Execute) pressed 0.049 s before a main-hand swing pays (the forecast class above). Flicker 1.1 -> 1.3:
    -- seeds 41-60 read 1.25 with the oracle's own 0.39 -> 1.04 (ours over the oracle 0.21, inside flickerK): the new
    -- order re-times the fights (seed reordering, as the note above)
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0.2 / 0.32 / 0.49, readyShort 0 / 0 / 0, heldReady 439 / 336 / 238):
    -- flicker 1.3 -> 0.5 (S, steady icons on by default; the measured worst + 0.01: the line rounds to two decimals); readyShort 53 -> 0 (C1, a resource wait inside READY reads 0.06); heldReady 406 -> 439 (cost crossings, lo < cost <= truth, on fights D2 re-times; C1 shows a crossing one update later)
    -- regen phase lane, cause harness: the indexed poll clock (ledger L606/L667; a rage world has no regen grid) (R6;
    -- seeds 1-20 / 21-40 / 41-60 flicker 0.43 / 0.38 / 0.25, retracted 0.00 / 0.00 / 0.00, readyShort 0 / 0 / 0,
    -- heldReady 309 / 305 / 370): flicker 0.5 -> 0.43, heldReady 439 -> 370
    -- flicker-085 P3 (L872 (2): the opener counts the fight's first off-hand swing, newer than the combat-start
    -- anchor; seeds 1-20 / 21-40 / 41-60 heldReady 309 / 306 / 371, the same after review R3): heldReady 370 -> 371, one
    -- event, seed 58 tick 4: the forecast now equals the truth (15.05 with the off hand's rage), so ours shows the
    -- oracle's sunder_armor waiting 0.20 s for the swing's confirmation where it showed rend before (a disagreement)
    -- re-pin e5a9cd2a2d -> e4ef929e54 (0.9 warrior lane, R6; with gap-as-09, avoid-refund-09 and Execute's
    -- refundNowOnAvoid; seeds 1-20 / 21-40 / 41-60 flicker 0.20 / 0.29 / 0.27 (oracle 0.38 / 0.72 / 0.44), retracted 0
    -- / 0 / 0, readyShort 0 / 0 / 0, heldReady 377 / 282 / 364): flicker 0.43 -> 0.30 (the measured worst + 0.01);
    -- heldReady 371 -> 377 (seeds 1-20 on the gate's boot; 309 at the lane's base d17b7d45e, held ticks mostly Heroic
    -- Strike's `rage.lo>=40` wait at truth 40-41, gap CJ's class (1) above): ab8ad0acc (the re-pin kit: the
    -- damage-taken rage rows and the Execute world rule, not split) moves seed 5's kill 6.4 s, so seeds 6-20 start on
    -- another boot clock (seeds 6, 9, 14, 15, 17, 20 alone on a fresh boot read the same before and after ab8ad0acc;
    -- seed 11 alone 30 -> 14, ab8ad0acc moving that fight directly); the gap-as-09 / avoid-refund-09 merges (field off reads the same) moves seed 1, the boot's
    -- first fight, 21 -> 22 (an Execute held at 102.80)
    -- re-pin ab0f: UW 59.5% x 1 rage rolled per hit (wowsims) + HS/Cleave Reckless charge (R6, the world rolling
    -- Unbridled Wrath from its own stream, eb63112ff; seeds 1-20 / 21-40 / 41-60 flicker 0.35 / 0.26 / 0.23 (oracle
    -- 0.71 / 0.61 / 0.47), retracted 0, readyShort 0, heldReady 484 / 547 / 617; the lane's base b7c26392f read flicker
    -- 0.20 / 0.29 / 0.25, heldReady 377 / 282 / 363): flicker 0.30 -> 0.36 (the measured worst + 0.01), traced (seeds
    -- 1-20, 12 flips over 33.8 min): 7 with the oracle flipping too (5 the queued Heroic Strike cycle: pressed at w0.00,
    -- queued next poll so a long wait shows, back at the swing, e.g. seed 9 t=69.20-69.60; 2 the fight's own), 5 ours
    -- alone (3 the swing row a poll behind truth at a cost edge, e.g. seed 5 t=4.20: truth 7.79 -> 17.05 at a landed
    -- swing, lo 5.50 with the swing pending, rend shown for one poll over sunder_armor, the row lands at 4.40, lo 15.23;
    -- 2 a near-tie at the usability pin, lo 9.99 against rend's 10). Both classes pre-exist; the richer truth rage
    -- (Unbridled Wrath now paid, in 1-rage steps, plus the strike's charge) brings more Heroic Strike casts and more
    -- cost-edge crossings. heldReady 377 -> 617: the old world paid no Unbridled Wrath while the kit credited it, so
    -- the belief ran ahead of truth; truth now pays it and the belief's floor counts strikes only (strikeNow's gain
    -- spread = the amount; a white swing's floor carried the expected Unbridled Wrath until the swing width below), so truth covers a cost before our floor (lo-truth at cost -0.9
    -- -> -1.6 / -2.1 / -2.2, est-truth +0.3 / -0.3 / -0.2): true waits of the floor
    -- harness-timing (L1281 a / L1376 B, L1383; cause harness: a poll owns the world's events due within a float step of it, f3ad60903; seeds 1-20 / 21-40 / 41-60 heldReady
    -- 484 / 550 / 618, flicker 0.35 max, readyShort 0): heldReady 617 -> 618. First divergence seed 50 t 64.80: our rage
    -- gain at 64.8000000000000x is the poll's; fight 50 holds one tick more (48 -> 49)
    -- swing width (wave 0.10.1, L1456 i: a white swing's floor counts no Unbridled Wrath, the hands pass its expected
    -- rage as their value's `width`, the sim's forecast swings step the floor by value - width; R6, seeds 1-20 / 21-40 /
    -- 41-60, base 314a87b86 -> 81a216585: flicker 0.35 / 0.26 / 0.23 -> 0.23 / 0.30 / 0.21, retracted 0, readyShort 0,
    -- heldReady 484 / 547 / 617 -> 797 / 803 / 848, agreement .946 / .958 / .961 -> .948 / .945 / .952): heldReady
    -- 617 -> 848, the floor now waits for the procs it cannot see: at-cost lo-truth -1.6 / -2.1 / -2.2 -> -2.2 / -2.6 /
    -- -2.5 (one proc's expected 0.6 lower), est-truth -0.1 / -0.2 / -0.1, so Heroic Strike's `rage.lo>=40` line and the
    -- cost-gated lines cross later than the truth
    -- heldReady 848 -> 862 (review I2, 8a7885cee: with both hands pending, a yes shows a hand's swing only past the
    -- other hand's step WITH its proc, so a yes the other hand alone may have paid lifts the floor no further than the
    -- rung; R6, seeds 1-20 / 21-40 / 41-60 heldReady 797 / 803 / 862, flicker 0.23 / 0.30 / 0.24, agreement .949 / .945
    -- / .952; an A/B on 8a7885cee alone reads the same, Fury L60, Arms and Protection unchanged)
    -- integ/0.10.1 re-floor, worst of three (R6; seeds 1-20 / 21-40 / 41-60 on 8e31c1cb7: flicker 0.233 / 0.302 /
    -- 0.235, retracted 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 797 / 802 / 863): flicker 0.36 -> 0.31, retracted 0.2
    -- -> 0, heldReady 862 -> 863; heldReady LOOSENED 862 -> 863: per fight (seeds 41-60, one fight a tally) the tip
    -- equals the swing width lane's f4789d144 in 19 of 20 fights; only seed 50 holds one tick more (62 -> 63), the
    -- fight the harness-timing poll tie already moved by one (48 -> 49, f3ad60903: our rage gain at 64.8000000000000x
    -- is the poll's): both lanes' causes, added
    -- loOver 337 (L1504 gate, baseline 2026-11-20, 1b824d9fc: 337 / 177 / 251): untraced -> per-cell follow-up
    -- lane (mostly 0.05-2 rage, as Arms)
    -- jitter rule L1762 round 2 (the gated flicker takes the facts; seeds 1-20 / 21-40 / 41-60 on 46b3ac9b1:
    -- flicker 0.09 / 0.09 / 0.09, press-only 0.23 / 0.30 / 0.24; excused press 16, avoid 1): flicker 0.31 -> 0.1
    -- (the measured worst + 0.01: the line rounds to two decimals), cause "jitter rule L1762: press and avoid
    -- justified"
    -- jitter rule L1791 (a return needs its own fact; seeds 1-20 / 21-40 / 41-60 on e8e94d5c9: flicker 0.12 / 0.09 /
    -- 0.12, press-only 0.23 / 0.30 / 0.24; the newly counted returns traced: seed 13 t 87.8 rend > sunder_armor on an
    -- avoid > rend, seed 50 t 47.6 sunder_armor > heroic_strike on our press > sunder_armor (a swing only), both with
    -- no fact): flicker 0.1 -> 0.13 (the measured worst + 0.01), cause "jitter rule L1791: a return needs its own fact"
    -- jitter rule L1791, the empty blip (review fix round 1: loop.flips read an empty slot as a press of it; seeds 1-20
    -- / 21-40 / 41-60 on 0e4c06a4d: flicker 0.15 / 0.12 / 0.12, press-only 0.26 / 0.33 / 0.24; the newly counted
    -- returns traced: seed 11 t 37.2 and seed 25 t 70.0, rend > an empty slot on our press > rend waiting 14.8 s, the
    -- return poll with no event): flicker 0.13 -> 0.16 (the measured worst + 0.01), cause "jitter rule L1791: an empty
    -- blip's return needs a fact"
    -- loOver 337 -> 451 (seeds 1-20 / 21-40 / 41-60: 451 / 191 / 273, base 337 / 177 / 251; the same fights 324 -> 333):
    -- L1793 frame model re-times the fights; residue = the Execute swing-rage class, fixed in lane swing-avoid-fix
    -- (re-tighten at its merge)
    -- lane swing-avoid-fix (L1793; seeds 1-20 / 21-40 / 41-60 on fd349c7c4: loOver 286 / 127 / 251, flicker 0.09 / 0.09
    -- / 0.09, heldReady 809 / 802 / 863; base 337 / 177 / 251): loOver 337 -> 286. Cause: a swing paid before Execute
    -- (a `now` that empties the pool) credits nothing after it, and the swing-avoid pairing above. Untraced, under the
    -- floor: heldReady 797 -> 809 on seeds 1-20 (base 797 / 802 / 863), the only measured signal for a landed swing's
    -- rage the emptying mark could drop (swing-avoid-fix review, Minor 8)
    -- lane finisher-miss-fix-2 (seeds 1-20 / 21-40 / 41-60 on 77707bd1a: loOver 276 / 116 / 249, heldReady 838 / 793 /
    -- 863): loOver 286 -> 276, the measured worst
    -- cp-fact L1832 (traced, integ5 tracer A move 3): the refund guard (I.RefundPending) skips a window of the swing
    -- scale's one calibration (1.160 -> 1.111 before seed 9, power abs err lower on seeds 9-20); the re-timed seed 9
    -- meets one forecast sunder_armor > heroic_strike > sunder_armor (change no fact, return aura): 0.15 -> 0.18;
    -- seeds 21-40 / 41-60 0.15 / 0.14 (unchanged): flicker 0.16 -> 0.19
    -- INTEG re-measured: batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not
    -- re-measured): heldReady 863 -> 679, loOver 451 -> 344; flicker 0.18 (its row 0.19, tracer A)
    -- lane rage-floor (L1992, owner Hull ruling; seeds 1-20 on 4bb3e2a61, the reading: loOver 226, readyShort 3,
    -- heldReady 901, flicker 0.18): loOver 344 -> 226 (the swing scale per booked step inside the hull, the first window
    -- keeping the boot spread: L2011 (4)); readyShort 0 -> 3: one episode, seed 18 t 10.2-10.6, sunder_armor shown ready
    -- by the forecast's pending off-hand swing priced at the declared step (the forecast-swing class of Fury L60's 4),
    -- re-timed into seed 18; heldReady 679 -> 901: the belief credits a landed swing at the learned floor factor while
    -- the forecast prices it at the declared step, so a press shown ready at the swing waits for a pin (factor-1 run 709)
    -- lane eng3-p3 (L138 windows; seeds 1-20, the reading: heldReady 917, loOver 233): Overpower's span ends at the
    -- world's own expiry (the dodge's settled outcome, 50.27-55.27 in seed 18; the swing row's stamp gave 54.83), so seed
    -- 18 presses Overpower at 55.2 and re-times; the whole move is seed 18: heldReady 901 -> 917 (Heroic Strike swing
    -- waits 43 -> 60, the L1992 class), loOver 226 -> 233 (14 -> 21)
    -- lane ROWS-1 (L1850, traced; seeds 1-20 on 53639bfca: loOver 245, readyShort 6, heldReady 1110, flicker 0.21):
    -- seed 4 t14.2 Sunder Armor is parried in its own frame (world: the kit's 12 rage back) while the main hand's swing
    -- lands 0.568 s later, past its core band; the tie gave the PARRY to the swing and its wound read foreign (Sunder
    -- unrefunded, est 10 vs truth 12.27); now the wound takes the swing back and the PARRY goes to Sunder (est 12).
    -- Every tie_holder_wound give-back in the set (3) matches the world's avoid, the splits by commit leave L1850 the
    -- only change moving the set, and its first divergence (seed 4 tick 58) is that verified give-back, so the rest is
    -- the boot's re-timed fights from seed 4 on and their learned state (re-timing, not located to a seed or tick; seeds
    -- 21-60 unmeasured): loOver 226 -> 245, readyShort 3 -> 6, heldReady 901 -> 1110, flicker 0.19 -> 0.22, retracted
    -- 0 -> 0.04 (one sunder_armor credit/cost retraction in the re-timed set, 0.03 + 0.01)
    -- INTEG (integ/1.0.0-w3 stage 4, ROWS-1 + ENG-3 L138 merged; first_divergence ROWS-1 e0971a79b vs merged, seeds 1-20):
    -- readyShort 6 -> 7: seed 18 only, ENG-3's Overpower span (at t 57.0, inside the dodge's own window, the oracle shadow's
    -- icon changes, `theirs` rend -> overpower; ours shows rend on both trees and the belief is identical at that tick)
    -- meets ROWS-1's re-timed seed-18 state: readyShort 3 -> 4, flips 0 -> 1, held 69 -> 66; every other fight has the
    -- same ticks, readyShort and flips as ROWS-1's (seeds 1, 12 and 19 differ in an icon or belief only; seed 20's boot
    -- clock moves too). The trace locates the extra tick to a fight, not to a tick or an ability, and the cause is by
    -- elimination (base to head spans stages 2-3). loOver 245 is ROWS-1's reading alone: seed 18 reads 13 on both sides
    -- of the trace, so ENG-3's own seed-18 rise (14 -> 21) is not in it. Measured (stage 5 gate): held 1107, flicker
    -- 0.21, retracted 0.03
    -- INTEG (integ/1.0.0-w3 stage 6, R14 merged; seeds 1-20, the reading): flicker 0.21 -> 0.18 + 0.01 (lane R14, L1813:
    -- one flip fewer, the same field-by-field delta R14 read on its base, .18 -> .15; the flip not traced by name);
    -- every other field unchanged.
    -- Shipped and bands read 0.21, so both arms name their own row again
    -- WT-1 (L2019 (3); Warrior loop worlds pay wowsims damage-taken rage, Game.harness.rage_taken; seeds 1-20, the readings on
    -- 628bed3d7 -> the lane tip; first divergence seed 1: the first hit on us, world truth +rage the pack had booked): loOver 245 -> 79, readyShort 7 -> 5, heldReady 1107 -> 1091, flicker 0.21 -> 0.18, retracted 0.03 -> 0.00 (all better)

    -- re-pin a4bb3482df (RP-WAR; seeds 1-20, LuaJIT and PUC the same): the new Fury talents' level-24 cut (15 points:
    -- Booming Voice 3, Cruelty 5, Unbridled Wrath 5, Furious Precision 2 -> Cruelty 5, Unbridled Wrath 5, Furious
    -- Precision 3, Enrage 2). Traced as Fury L60's: the ab0f00e4fc talents on the new pack read the old row exactly
    -- (0.18 / 0 / 5 / 1091 / 79). heldReady 1091 -> 1109; the rest tighter: loOver 79 -> 27, flicker 0.18 -> 0.12 + 0.01,
    -- readyShort 5 -> 3
    -- SWING-LO (L2166, swing-lo@2d2894788; seeds 1-20): loOver 77 -> 19, flicker 0.195 -> 0.16 (+ 0.01), heldReady 1339
    -- -> 1222 (the readings; hi under truth 9.7% -> 9.8%, est error 7.23 -> 5.34)
    -- core-110 fix 2 (L2263, 51fbc93fa; Mac default 49218669492 -> 49218767636, seeds 1-20 LuaJIT, the four viewer arms
    -- the same): heldReady 1222 -> 1067 (the reading). Flicker 0.16 -> 0.20 (oracle .35 -> .39), traced (CORE-C, L2279's
    -- class): 4 -> 5 counted flips, the four the same on both trees (fight 13 t 4 / t 95, fight 15 t 6 / t 40); new: fight 18
    -- tick 366 (t 76.0) heroic_strike > rend > heroic_strike, no fact either side. Fight 18's world (swings, outcomes, truth)
    -- is identical on both trees; only 9 of its off-hand rows (lag 1.24-1.62 s >= the 1.13 s period) land at the own lag.
    -- Without the clamp those late rows' credits had raised the belief's learned rage scale to 1.050 (0.946 with it), so
    -- every later credit was larger and est ran over the truth (t 74.6: est +9.34, lo -7.46; clamped est -0.12, lo -8.77);
    -- at tick 365 the same landed row lifts lo to 39.52 (Heroic Strike's rage.lo>=40 wait counts down, no flip) against
    -- 37.93 clamped (truth 53.16): the forecast swing no longer reaches 40 in time, Rend 0.10 takes slot 1 for one poll.
    -- The false credits masked the estimate's own under-read (K14f's, L2279; 1.1.1 belief work): flicker 0.17 -> 0.21.
    -- The same fix moved loOver 18 -> 28 (over its floor 19; LuaJIT seeds 1-20), traced (CORE-D): every added poll is L2166's named path,
    -- an own-gain flip (crossed(): the gain test counts no spend since the short answer) that lifts the floor while a
    -- swing is in flight, whose row then pays it again (fight 11 t 49.2: lo 8 -> 15 with both hands' rage in the truth,
    -- lo 18.62 vs 16.50 for 17 polls); the base had 10 of its 18 polls in it, the clamp re-timed fights into 20.
    -- core-110 CORE-D fix (c9e43d480: crossed() records its lift, owe()): loOver 28 -> 8 (the reading; agreement .941,
    -- flicker, readyShort and heldReady unchanged). The 8 left are the yes-liftTo class (a yes shows a pending swing that
    -- is not there: seed 1 t 40.8-42.6, seed 16 t 65.4). Seed 11's range now reads lo = est = hi = 15 under the truth
    -- 16.50 (crossed()'s top holds no swing in flight: hi under truth 9.4% -> 9.6%)
    -- FLOORS-130 (timing-130e-ruling.md; Mac 51267517391 on d3f337aa8, seeds 1-20 / 21-40 / 41-60): heldReady 1067 -> 1074 (1074 / 867 /
    -- 1065; 3026 > 3006 over 60 fights): rule E re-times the fights, first s1 5.4 (Rend ready, Sunder Armor short). loOver
    -- 8 -> 6 (6 / 46 / 21), a tightening
    ["Fury L24"] = {
        loOver = 0, -- RAGE-FLOOR-135
        flicker = 0.21, -- reading 0.20 + 0.01 (oracle 0.39); was 0.17 (swing-lo), 0.21 (fury-weapons)
        flickerK = 0.6,
        retracted = 0,
        readyShort = 0,
        -- RAGE-FLOOR-135: 1035 -> 1260 (21-40: 867 -> 1080). All of them have the floor under the truth, 1218 at Heroic
        -- Strike's rage line (L2165): before, the phantom white hit after a Heroic Strike lifted it over that line by luck
        heldReady = 1260,
        cause = {
            flicker = "L2019 + rp-war@8bf7f4609 + L2165 + fury-weapons@191f3b79b + L2166 + L2263 + L2279",
            flickerK = "forever-repin@dd94c1854",
            heldReady = "L2019 + rp-war@8bf7f4609 + L2165 + fury-weapons@191f3b79b + L2166 + L2263 + timing-130e@d3f337aa8 + rage-floor-135@94c85f9c0",
        },
    }, -- flicker 0.23 / 0.30 / 0.24, retracted 0 / 0 / 0 (swing width)
    -- none -> floored (gap CI, 2026-10-31; seeds 1-20 / 21-40 / 41-60, measured after the Warrior world resolved every
    -- rank of a kit addition and Revenge's window reached the client (review C1: the world tests the swing's target by
    -- guid, the observer's answers see a proxy of us); oracle flicker 0.42 / 0.42 / 0.45, gap 0.32 / 0.15 / 0.12 under K;
    -- agreement 0.925 / 0.929 / 0.926, unmatched cost 1.0 / 0.6 / 0.6, cooldown 0): the swing-paid rage class
    -- (sunder_armor <-> shield_block, shield_slam <-> thunder_clap, shield_block <-> rend near-ties on a forecast swing's
    -- rage)
    -- heldReady 378 -> 383 (seeds 1-20; 377 with f1f5cf772 reversed): Blood Fury's 2 min cooldown (owner, live 2026-11-02)
    -- readyShort 203 -> 204 (seeds 1-20; 203 at its parent f9065270a): 79f79d52c's floor lift on a yes that shows a
    -- pending swing landed (GAP AK; controller ruling 2026-11-03)
    -- flicker 0.8 -> 0.7 (Task 10b, gap CQ: the not-ready flag keeps a modelled end the GCD covers; seeds 1-20 / 21-40 /
    -- 41-60 0.62 / 0.64 / 0.54, was 0.68 / 0.64 / 0.54)
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0.05 / 0.15 / 0.03, readyShort 0 / 0 / 0, heldReady 329 / 343 / 311):
    -- flicker 0.7 -> 0.16 (S, steady icons on by default; the measured worst + 0.01: the line rounds to two decimals); readyShort 204 -> 0 (C1, a resource wait inside READY reads 0.06)
    -- 0.7 warrior lane (R6; seeds 1-20 / 21-40 / 41-60: readyShort 1 / 0 / 0, flicker 0.10 / 0.02 / 0.13, heldReady 320 / 331 / 330):
    -- readyShort 0 -> 1, traced: one Shield Slam (17 rage) at 60.80 s pressed with the truth at 16.74, 0.26 short (the belief's lo
    -- above the truth at the cost edge; no cooldown involved)
    -- regen phase lane, cause harness: the indexed poll clock (ledger L606/L667; a rage world has no regen grid) (R6;
    -- seeds 1-20 / 21-40 / 41-60 flicker 0.12 / 0.00 / 0.22, retracted 0.00 / 0.00 / 0.00, readyShort 1 / 0 / 0,
    -- heldReady 321 / 333 / 342): flicker 0.16 -> 0.22, heldReady 383 -> 342
    -- 0.8.5 close (ledger L1132, measured on integ/0.8.5-w2 fa22dc2ad; seeds 1-20 / 21-40 / 41-60 heldReady 344 / 362 /
    -- 359, flicker 0.17 / 0.05 / 0.17, retracted 0 / 0 / 0, readyShort 0 / 0 / 0): heldReady 342 -> 362 (worst set);
    -- cause harness, the world made more correct (L966): accuracy-085-timing dc913a80e pays Bloodrage by Improved
    -- Bloodrage's rank (this build rank 1: 12.5 at once and 1.25 a tick, was 10 and 1, wowsims bloodrage.go), as the
    -- class file already did; ablation (that world change reverted on the same tree) 322 / 336 / 341. Then +2 at
    -- flicker-085 P3 (the opener's swing credit). Seeds 1-20 held ticks in the first 10 s 18 -> 39: the opener's
    -- Bloodrage tick now crosses Demoralizing Shout's 7 (truth 6.2 -> 7.5, t 4.2) with our lo / est / hi at 7.0, so
    -- ours waits one poll (w 1.00, to the next tick) in 12 of 20 fights: the cost-crossing class one poll late. Heroic
    -- Strike's long waits (seed 6 t 124.4-125.4, w 0.99 -> 0.19): its line needs rage.lo >= 20 while our lo sits at
    -- 17.0 (Shield Slam's cost) under the truth 21.9, so it waits for the next swing's credit (lo 27 the poll after
    -- it); the same shape is in the ablated tree (seeds 12, 15) and before the change (seeds 12, 15, 18)
    -- re-pin e5a9cd2a2d -> e4ef929e54 (0.9 warrior lane, R6; seeds 1-20 / 21-40 / 41-60 flicker 0.12 / 0.13 / 0.07,
    -- retracted 0 / 0 / 0, readyShort 0 / 0 / 2, heldReady 351 / 270 / 327, agreement .890 / .906 / .896): flicker 0.22 ->
    -- 0.14 (the measured worst + 0.01) and heldReady 362 -> 351 tightened to the measurement (the step that moved them
    -- not split: the re-pin flip, the world follow, the mana-09 and harness-gcd-edge merges); readyShort 1 -> 2, cause:
    -- the world's main hand follows the new log, 2.35 -> 2.40 s (3becdf582; seeds 41-60 at d17b7d45e and ab8ad0acc read
    -- readyShort 0). 2.40 s is 12 polls, so a swing that lands on a poll stays there: in seed 59 (on the gate's boot) the mob's swing at 164.72 is
    -- parried and parry haste pulls our swing to 20% of 2.40 (0.48), onto the poll at 165.20, then 167.60 ... 177.20. At
    -- 170.00 (Shield Block, 10) and 177.20 (Revenge, 2; that swing misses) the swing is due at the poll's own instant:
    -- ours and the oracle both count it and show the icon at 0.00, and the loop presses before the world resolves the swing
    -- (truth 2.95 / 0.86 before the press; lo 2.13 / 1.99): a same-instant press-order tie in the harness, not a rage
    -- error (refused cost 0.1, unmatched 0.0). Seed 59 alone reads 0 (the mob's swings fall at .69, off the poll grid)
    -- re-pin ab0f: UW 59.5% x 1 rage rolled per hit (wowsims) + HS/Cleave Reckless charge (R6, the world rolling
    -- Unbridled Wrath from its own stream, eb63112ff; seeds 1-20 / 21-40 / 41-60 flicker 0.12 / 0.12 / 0.02 (oracle
    -- 0.42 / 0.50 / 0.59), retracted 0, readyShort 0 / 0 / 0, heldReady 402 / 310 / 335; the lane's base b7c26392f
    -- read 349 / 270 / 320): flicker 0.14 -> 0.13 (the measured worst + 0.01); heldReady 351 -> 402, every set up: the old world
    -- paid no Unbridled Wrath while the kit credited it (est-truth at cost +0.8), so the belief ran ahead of truth and
    -- hid held ticks; truth now pays it (est-truth +0.3 / +0.5 / +0.4) and the belief's floor counts strikes only
    -- (strikeNow's gain spread = the amount; a white swing's floor carried the expected Unbridled Wrath until the swing width below): true waits of the floor
    -- harness-timing (L1281 a / L1376 B, L1383; cause harness: a poll owns the world's events due within a float step of it, f3ad60903; seeds 1-20 / 21-40 / 41-60 flicker
    -- 0.15 / 0.12 / 0.02, retracted 0, readyShort 0 / 0 / 0, heldReady 392 / 295 / 337): flicker 0.13 -> 0.16 (the measured
    -- worst rounded up), heldReady 402 -> 392. First divergence seed 2 t 129.60: a swing at 129.6000000000000x is paid
    -- and fed at that poll (lo 2.62 -> 2.75); fights 16-18 re-time: two new one-poll flips at near-ties, seed 17 t 119.00
    -- (shield_block > sunder_armor > shield_block, Shield Block pressed the poll after) and seed 18 t 61.20 (heroic_strike
    -- > shield_slam > heroic_strike on a swing's credit), the classes this row already names. readyShort stays 0. The
    -- seed 59 tie above no longer reproduces on v0.10.0 (seeds 41-60 read readyShort 0 before this change too). The
    -- e4ef929e54 paragraph's numbers do not reproduce (L1376): integ-09-measure 9bf1a0a81 read flicker 0.07 / 0.13 /
    -- 0.07, heldReady 349 / 270 / 320, the ab0f lane's base b7c26392f the same
    -- swing width (wave 0.10.1, L1456 i; R6, seeds 1-20 / 21-40 / 41-60, base 314a87b86 -> 81a216585: flicker 0.12 /
    -- 0.12 / 0.02 -> 0.12 / 0.08 / 0.02, retracted 0, readyShort 0, heldReady 402 / 310 / 335 -> 394 / 303 / 329,
    -- agreement .885 / .882 / .885 -> .850 / .873 / .865): no floor moves
    -- integ/0.10.1 re-floor, worst of three (R6; seeds 1-20 / 21-40 / 41-60 on 8e31c1cb7: flicker 0.102 / 0.084 /
    -- 0.017, retracted 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 383 / 289 / 331): flicker 0.16 -> 0.11, retracted 0.1
    -- -> 0, heldReady 402 -> 383 (swing width f4789d144 on top of harness-timing: flicker 0.15 / 0.12 / 0.02 -> 0.10 /
    -- 0.08 / 0.02, heldReady 392 / 295 / 337 -> 383 / 289 / 331, measured 324100d36 -> 8e31c1cb7)
    -- loOver 2007 (L1504 gate, baseline 2026-11-20, 1b824d9fc: 2007 / 1647 / 1889): untraced -> per-cell follow-
    -- up lane (mostly 0.05-2 rage, as Arms)
    -- jitter rule L1762 round 2 (the gated flicker takes the facts; seeds 1-20 / 21-40 / 41-60 on 46b3ac9b1:
    -- flicker 0.08 / 0.08 / 0.00, press-only 0.10 / 0.08 / 0.02; excused aura 2): flicker 0.11 -> 0.09 (the
    -- measured worst + 0.01: the line rounds to two decimals), cause "jitter rule L1762: aura edge justified"
    -- jitter rule L1791 (a return needs its own fact; seeds 1-20 / 21-40 / 41-60 on e8e94d5c9: flicker 0.10 / 0.08 /
    -- 0.02, press-only 0.10 / 0.08 / 0.02; the newly counted return traced: seed 9 t 130.0 shield_block > sunder_armor
    -- on an aura edge > shield_block with no fact): flicker 0.09 -> 0.11 (the measured worst + 0.01), cause "jitter
    -- rule L1791: a return needs its own fact". Seeds 41-60 also count seed 44 t 10.0 shield_block > sunder_armor on
    -- an aura edge > shield_block (a swing only at the return)
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): heldReady 383
    -- -> 379, loOver 2007 -> 1939
    -- lane eng3-p3 (L138 windows; seeds 1-20, the reading: heldReady 389, flicker 0.08, agreement .845 -> .859): the
    -- owner-approved one-update wait (2026-11-28) refuses the client's yes at Revenge's exact expiry poll (avoid age
    -- 5.00: the window ends at open + 5, the world keeps it usable through 5.00 inclusive), 26 polls per 20 fights;
    -- first divergence seed 2 t 116.6 (base pressed Revenge, the head Shield Block), later fights re-timed; the +10 is
    -- spread over keys (shield_block 127 -> 135, thunder_clap 20 -> 26, sunder_armor 56 -> 51): heldReady 379 -> 389
    -- WT-1 (L2019 (3); Warrior loop worlds pay wowsims damage-taken rage, Game.harness.rage_taken; seeds 1-20, the
    -- readings on 628bed3d7 -> the fix-round tip, all better): the world's hits on us now meet the client's 5693 armor
    -- (scenarios armorShare, wowsims's GetArmorDamageModifier), so the pack's pre-armor rebuild books what the world pays
    -- (first divergence seed 1 tick 4, the first hit on us: est 6.3450 = truth 6.3450; without the armor the pack booked
    -- 2.04x the paid rage). loOver 1905 -> 1289 (the residual is not taken rage, the hit agrees: untraced), heldReady
    -- 389 -> 318, flicker 0.08 -> 0.03 (2 flips: seed 2 t 169.4 sunder_armor > shield_slam > sunder_armor, the change
    -- with no fact; seed 8 t 123.2 sunder_armor > demoralizing_shout > sunder_armor, no fact either way)
    -- re-pin a4bb3482df (RP-WAR; seeds 1-20, LuaJIT and PUC the same): the new pack (8bf7f4609: aura 11601, the execute
    -- group; b4318407a's two switches, off), the talents unchanged: loOver 1289 -> 1117, heldReady 318 -> 295, flicker
    -- 0.03 -> 0.02 + 0.01 (all tighter)
    -- RAGE-WORLD alone (L2348; rage-batch-ruling 5 + 6 fallback, rage-forecast-ruling-2 4; seeds 1-20, LuaJIT, default
    -- arm, rage-world-120 merged with integ 0de04e3f0; same-VM base 0de04e3f0 beside each value). The world's swings
    -- and avoids re-time every fight (15602 ticks, base 18000).
    -- readyShort 0 -> 6 (base 0): L2318, the engine's forecast of a pending swing (GAP AK), exposed by the truer world,
    -- not caused; fix on rage-forecast-120. All six polls show a cost-7 line ready at 0.00 with our swing pending, truth
    -- 0.46-2.16 (s8 14.80, s9 103.20 / 103.40, s12 18.00 / 18.20, s14 152.60).
    -- heldReady 295 -> 391 (base 295): warrior_world pays Shield Specialization and Master of Defense rage as wowsims
    -- does (L2348): the truth reaches Heroic Strike's 20 gate; ours reads `rage.lo>=20` with lo at the Shield Slam rung
    -- 17 and no cost between to show more (honest floor, L2165 class). Heroic Strike held 96 ticks: lo at the rung 95 of
    -- 96 (top under the truth at 5, L2400); by the landing-row test (c1f.py) lift-pool lag 0, fresh row 0; own-gain
    -- re-pin 8 (L2389). Never to Heroic Strike 111 episodes, 417 polls (never .065 -> .086, reported, not gated): lo at
    -- the rung with the truth at 20 or over 276; the oracle's forecast with the truth under 20 (ours forecasts from lo,
    -- L2376) 88; top under the truth 51 (our swing pending 27, L2379; none pending 24, L2400); other 2. Of the same
    -- episodes, by the landing-row test (c1f.py): lift-pool lag 1, fresh row 1; own-gain re-pin 4. lo over the truth at
    -- 1 press poll only. Steady
    -- hold +11 (hold off: base 280, head 365). The loop world's mob damage is still a placeholder (5-7 a hit against
    -- the log's 900-1650), so this world is rage-poor; re-read under L2391.
    -- flicker 0.03 -> 0.23 + 0.01 (base 0.02, oracle 0.30): re-timed fights (L2348): oracle flicker .30 -> 1.06; 3
    -- identical in the oracle; returns follow swing rows and usability answers, which flicker.lua's fact list does not
    -- hold (L2390). The 12 flips: 4 follow a fact before the hold, 3 mirror the oracle, 5 are the clock near-tie of
    -- the __taken forecast entry meeting a timer with no fact (L1791, L2397); no belief value over the truth.
    -- flicker 0.24 -> 0.29 + 0.01 (PROT-REPIN-121, re-pin d4c2819d1c: the world takes upstream's new Balanced talents
    -- from the log header, no Improved Bloodrage (10 + 1 a tick) nor Improved Thunder Clap (17 rage); mean true rage
    -- 10.15 -> 9.58, re-timed fights 15602 -> 16368 ticks; oracle 1.06 -> 0.75). Flip by flip, seeds 1-20, 12 -> 16,
    -- each class with a base twin: a swing or avoid row's rage read a poll late (L2400 A1, L2390, L1816) 1 -> 5, the
    -- top under the truth but at s15 21.0 and s16 74.0 (there the truth is inside lo..hi at every poll the dump
    -- prints, and the oracle makes the same change a poll earlier; L2442); Heroic Strike hidden one poll at the Shield
    -- Slam rung 17 after our swing until its rage reaches lo (L2348, L1816, L2389) 2 -> 4; a cost-17 line shown on a pending swing's forecast, then withdrawn
    -- (L2318) 1 -> 2; the clock near-tie of a fixed wait meeting a timer with no fact (L1791, L2397's shape; two of
    -- the after run's are Revenge's 2.00 wait with its window up: L2397's __taken entry, PROT-TRACE) 5 -> 3; mirror the
    -- oracle 3 -> 2. lo over the truth only at press polls; no Bloodrage flip.
    -- readyShort 6 -> 0 (RF-LAND: the forecast fix landed; set-b-121-ruling.md 4; seeds 1-20 LuaJIT on 0ae7d3e75): 0 with
    -- no cost refusal on default, shipped and bands (Mac 50921497917 / 50921536605 / 50921573989), so the unmatched row
    -- goes 0.4 (L2318) -> 0. The base 0934029fb read 0 already: PROT-REPIN-121 re-timed the six polls away. The
    -- flicker cause keeps L2318: the reading is the base's 0.29.
    -- L2397 is fixed (eng-l2397@3810aef80): its __taken shares above are history, and it leaves the flicker cause.
    -- FLOORS-W2C (Mac 51051147413, seeds 1-20 / 21-40 / 41-60; harder Protection fights and the rage forecast fix):
    -- loOver 1117 -> 248: 248 / 131 / 108; 239 polls in 29 episodes on the lift (Resources.lua:2331), 9 in one on a
    -- shift (:3466), which has its own ledger line.
    -- flicker 0.30 -> 0.31: L2442's T1 used: .305 / .305 / .301, 17 flips each, 51 over 60 fights. None on a `__taken`
    -- wait, so L2397 and L2424 leave. The 17 are not classed by name on this tip (SB-11601's first step). Delay 0 reads
    -- .44 / .38 / .35, so L1784 is not the cause of the excess.
    -- heldReady 391 -> 527: 527 / 491 / 501. Of the 527: Heroic Strike's 20 line 333, Shield Block's 40 line 58, own
    -- cost 5, top under the truth 82, steady hold 46, rest 3. L2389 not recounted.
    -- Live-like (shipped + takenLag .48 + secretAmount), record only: agreement .951, held 58, flicker .125, floor over 1.
    -- FLOORS-130 (the Shield Block line, sb-11601; Mac 51267517391 on d3f337aa8, seeds 1-20 / 21-40 / 41-60): loOver 248 -> 145
    -- (145 / 282 / 155), heldReady 527 -> 480 (480 / 501 / 540), tightenings
    ["Warrior Protection"] = {
        loOver = 0, -- RAGE-FLOOR-135: 147 -> 0 (21-40: 254 -> 0), all 24 episodes a white hit for the swing a Heroic Strike replaced
        flicker = 0.11, -- reading 0.10 + 0.01 (21-40: 0.43 -> 0.17): the same phantom hit in the forecast
        retracted = 0,
        readyShort = 0,
        -- RAGE-FLOOR-135: 459 -> 502 (21-40: 465 -> 459): the floor under the truth at Heroic Strike's 20 (297 -> 337) and
        -- Shield Block's 40, which the phantom hit had lifted it over by luck
        heldReady = 502,
        cause = {
            flicker = "L2348 + L2391 + L1791 + L1816 + L2400 + L2390 + L2389 + L2318 + swing-clock-135@817b50a00 + rage-floor-135@94c85f9c0",
            heldReady = "L2391 + L2165 + L2468 + rage-floor-135@94c85f9c0",
        },
    }, -- flicker 0.10 / 0.08 / 0.02 (L1791), retracted 0 / 0 / 0
    -- 1.1 -> 1.3 (gap CE; seeds 1-20 / 21-40 / 41-60: 1.20 / 1.24 / 1.10, was 0.82 / 1.05 / 0.81; oracle 1.42 / 1.70 / 1.25):
    -- the mark on a floor inside the ready wait gives back part of the near-tie gain to close dim never promote (refused
    -- 0.8 / 1.6 / 1.5 -> 0, agreement .970 / .969 / .958 -> .973 / .971 / .971); under base's 1.23 / 1.44 / 1.16 on every
    -- seed set; owner standing approval 2026-10-30
    -- heldReady 383 -> 393 (seeds 1-20; 347 with Druid.lua and druid_world as of its parent): Shifting Power's 8 s
    -- cooldown (hotfix 113554, 8b07b2d58)
    -- re-pin e2842f0a78 (lane feralguardian fix round 1; the adaptive list, Movement on, the DB2 ranges in the Feral
    -- world): seeds 1-20 / 21-40 / 41-60 flicker 0.56 / 0.89 / 0.56 (oracle 0.59 / 0.99 / 0.94), retracted 0 / 0 / 0,
    -- heldReady 236 / 263 / 283, agreement .984 / .983 / .977: flicker 1.3 -> 0.9, heldReady 393 -> 283 (the worst set)
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0.02 / 0 / 0.02, readyShort 0 / 0 / 0, heldReady 200 / 259 / 266):
    -- flicker 0.9 -> 0.03 (S, steady icons on by default; the measured worst + 0.01: the line rounds to two decimals)
    -- integ/auras 0.8 (R6; druid-fix + claw-shred; the loop world takes wowsims's Feral build: Furor 3/5 and Shredding
    -- Attacks 3/3 (log header 17056=3, 16966=3), the target not attacking the player): seeds 1-20 / 21-40 / 41-60
    -- heldReady 283 / 311 / 285, flicker 0.00 / 0.02 / 0.04 (oracle 0.80 / 0.74 / 0.67), agreement .982 / .980 / .980.
    -- heldReady 283 -> 311 (the worst set): Shred at 42 instead of 60 lands more cost crossings on a poll while the
    -- belief's energy sits one regen tick under the stepped truth, the harness clock artifact (world regen and the
    -- loop's poll clock are float running sums; held ticks at belief-minus-truth -1/-2: 236 / 254 / 221, was 202 / 208 /
    -- 186; at 0: 47 / 57 / 63, was 81 / 60 / 68): exposed, not caused. The old and the new Feral list read identically
    -- in this world. Flicker row NOT moved: the 0.04 at seeds 41-60 is two flips, (1) Shifting Power vs a Clearcasting
    -- Shred, which the oracle makes one poll earlier (Shifting Power's mana forecast trails the crossing), (2) gap AS's
    -- residual (a Rake MISS tied with a swing in flight). Over the row on that set: owner decision pending. Re-measure
    -- when the harness clock lane lands (ledger). Decided by Fable in the owner's place 2026-11-12, owner review
    -- pending (fable-decision-feral-clock.md).
    -- regen phase lane, cause harness: seeded random regen phase per fight (ledger L667) (R6; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.00 / 0.02 / 0.02, retracted 0.00 / 0.00 / 0.00, readyShort 0 / 0 / 0, heldReady 335 / 357 / 350):
    -- heldReady 311 -> 357; flicker kept at 0.03 (the owner's hold, ledger L660 (b)). The clock lane showed the cause
    -- above is the phase of each stepped regen tick against the poll, not the float sums: the base's drift was a lottery
    -- between the belief one tick under and level; a random phase keeps some of each (L667)
    -- heldReady 357 -> 479 (R6, cause Faerie Fire 1.0 s Cat GCD (pin Cat Form passive 3025; owner in game, Rake shown
    -- ~0.5 s late); seeds 1-20 / 21-40 / 41-60 flicker 0.02 / 0 / 0, readyShort 0 / 0 / 0, heldReady 369 / 407 / 479,
    -- agreement .971 / .947 / .975, was .971 / .974 / .974): flicker under the held 0.03
    -- re-pin e5a9cd2a2d -> e4ef929e54 (repin-druid-09 round 4; seeds 1-20 / 21-40 / 41-60 flicker 0.04 / 0.00 / 0.02
    -- (oracle 0.00 / 0.02 / 0.02), retracted 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 301 / 326 / 322, agreement
    -- .977 / .980 / .972): heldReady 479 -> 326. Cause: the world plays the new Feral log's build (Blood Frenzy 2/2's
    -- combo point on a builder's crit, Predatory Discipline's Bite, Shifting Power, Ferocity 5/5's Rake 35); at seeds
    -- 1-20 the round 2 world read flicker 0.02, heldReady 426. Flicker row NOT moved: the owner's hold at 0.03 (L660
    -- (b)); seeds 1-20's 0.04 is red for the owner (both flips traced in repin-druid-09-6.md; green with steady-hold-09, ledger L1328)
    -- re-pin e4ef929e54 -> ab0f00e4fc: wowsims #1087 (repin-ab0f-druid; seeds 1-20 / 21-40 / 41-60 flicker 0.00 / 0.00 /
    -- 0.00 (oracle 0.00 / 0.02 / 0.04), retracted 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 309 / 336 / 314, agreement
    -- .981 / .989 / .982): heldReady 326 -> 336 (the worst set). Cause: #1087's flat Feral list; A/B on one tree (the tip
    -- with the e4ef Feral .simc + make packs), seeds 21-40: old list 321, new list 336
    -- harness-timing (L1281 a / L1376 B, L1383; cause harness: a poll owns the world's events due within a float step of it, f3ad60903; seeds 1-20 / 21-40 / 41-60 heldReady
    -- 307 / 325 / 314): heldReady 336 -> 325 (the fights re-timed by the tie)
    -- integ/0.10.1 re-floor, worst of three (R6; seeds 1-20 / 21-40 / 41-60 on 8e31c1cb7: flicker 0 / 0 / 0, retracted
    -- 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 307 / 325 / 314): flicker 0.03 -> 0
    -- loOver 73 (L1504 gate, baseline 2026-11-20, 1b824d9fc: 35 / 73 / 45): untraced -> per-cell follow-up lane
    -- lane swing-avoid-fix (L1793; seeds 1-20 / 21-40 / 41-60 on fd349c7c4: loOver 36 / 23 / 21, flicker 0 / 0 / 0,
    -- heldReady 296 / 301 / 308; base 35 / 73 / 45, 307 / 325 / 314): loOver 73 -> 36, heldReady 325 -> 308. Cause: our
    -- swing's avoid no longer refunds Rip (a swing after the cast that owes its row, or a provisional credit's core
    -- band, takes it). 1-20's 35 -> 36: re-timed fights; its three episodes are an orphaned tail row and two sameMs
    -- avoids in Rip's frame (the owner's tie hand-back), traced in the lane report
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): heldReady 308
    -- -> 296, loOver 36 -> 14
    -- lane R14 (Pr-5 fact counter, L1768; seeds 1-20 on e39b2db1a, the reading): flicker 0 -> 0.13 (0.12). Cause: the point
    -- fact's undo (L1832) is a counted fact, so a dodged builder shows again at once (L1768): Rake, Shred (our press),
    -- Rake one poll later; base held Shred a second poll. The ledger books the dodge at the press poll, so the return
    -- has no ledger fact (6 flips: seeds 2, 4, 11, 13, 15, 17); now dips 0.60 -> 0.56
    -- re-pin a4bb3482df (RP-DRU part 4; seeds 1-20, one machine, A/B: base dc2a26f82 14 / 296, the flip dc388431f 8 /
    -- 312, the 4b settings b1f74bce3 identical, the 4c world 5efff2b80 30 / 324; the regen-step fix 0aa440612 read 30 /
    -- 323 and is reverted (part 5, FABLE-FOR-OWNER option b, L2124): its tip reads 30 / 324, the reading; loOver /
    -- heldReady): heldReady 296 -> 324 (the a4bb list, then the world's pool 3349 and its regen); loOver 14 -> 30,
    -- all seed 10: two Rip presses (46.6, 154.2) the energy belief books at about 4 against
    -- the world's 30 (lo 26.3 over a truth 3 for 13 polls), the 4c world re-timing seed 10 into it; untraced below that
    -- FERAL-SPEND (L2125; seeds 1-20 local LuaJIT, every field, base 815739a06 / fix 2adccee0a: flicker 0.10 / 0.12,
    -- retracted 0 / 0, readyShort 0 / 0, heldReady 324 / 323, loOver 30 / 0): both Rips had LANDED in the world and were
    -- paid a white swing's avoid row, the undo refunding 0.8 x 30 (traced: every poll after rip@46.60 / @153.80 WOUND);
    -- Rip and Bite now declare their points' spend in `now`, so the spend fact proves the landing. loOver 30 -> 0 (row
    -- removed; cause feral-spend@2adccee0a). Flicker +0.02 under the floor, one flip added (FLIP trace, base 6, fix 7): seed 2 t 78.0 rip ->
    -- faerie_fire -> rip, a dodged Rip whose refund waits out the spend fact's 0.3 s hold (Subtlety's class, owner
    -- question 3)
    -- FERAL-SPEND review M6: heldReady 324 -> 323, the reading since feral-spend@2adccee0a (default LuaJIT and PUC, Mac
    -- 47012590991 / 47014513865); SPEND-HI (hi carries a held row's refund) reads every field the same
    -- BANDS-111 (L1967, fe86a211f: no regen pair may hold the first server sync after a five-second rule's end; Mac
    -- LuaJIT default 49694342113 -> 49699046701, seeds 1-20): flicker 0.12 -> 0.14 (agreement .989 -> .984, heldReady
    -- 322 -> 316): attributed by the per-commit Mac runs (C1 98f01f26f 49698991429 = base; fe86a211f carries the move),
    -- mechanism not traced per poll
    -- BANDS-111 (L1967, 69af4ec35: a pair that may hold the sync widens the range only at the call; Mac LuaJIT default 49712891272,
    -- local LuaJIT A/B vs fe86a211f's skip, controller ruling option A): flicker 0.14 -> 0.16 (8 counted blips vs 7):
    -- 69af4ec35 shifts seed 16's timeline at t741 (Shifting Power one poll later off the widened mana floor), so later
    -- fights start from another world; the extra counted blip is the L1832 refund-lag class (seed 18 t492, an avoided
    -- Rake's full spend for one poll); seeds 21-40 / 41-60 read the same with and without it (0.14 / 0.31)
    -- ENERGY-CEIL (L2316, energy-ceil-ruling-2.md ruling 4; default LuaJIT, base 0a131cde7 -> tip b3afa2655): flicker
    -- 0.16 -> 0.23 (0.22; heldReady 322 -> 297, kept). Cause energy-ceil@b8c80b01d: Feral's two refill lines (Shifting Power,
    -- Thistle Tea) read the top (low-resource-test-ruling.md), which re-times the fights (the mechanism inferred: every
    -- tip flip is of a known class, see below). Seeds 1-20 / 21-40 / 41-60:
    -- held 322 -> 297 / 302 -> 319 / 313 -> 297, flicker .16 -> .22 / .12 -> .14 / .31 -> .18, dps A/B .983 -> .983 /
    -- .986 -> .980 / .998 -> 1.024; flips over 60 fights 30 -> 27. Tip flips, seeds 1-20, all the post-press class: seed
    -- 1 46.4, 3 15.2 (Rake, a dodged Rake's refund held for the spend fact's 0.3 s, the top opened to 100 by Shred's
    -- usable yes), 4 6.4, 5 35.4, 10 19.4 (Shred), 4 63.4, 20 119.2 (Rip), 9 82.4, 16 112.2, 17 136.0, 19 38.0 (Rake).
    -- Seed 25 33.8 (seeds 21-40; Rip, Shifting Power middle at hi 40.57, return 34.0 hi 66.53 / truth 40.6): top read;
    -- the held avoid row's release (a client fact) counts the refund twice on the top (new row); re-read when it is
    -- fixed. (a) / (b): 2 -> 6 / 0 -> 0 on seeds 1-20, 0 -> 1 / 0 -> 1 on 21-40, 0 -> 2 / 0 -> 0 on 41-60
    -- FLOORS 1.2.0 (Mac 50704723136 / PUC 50704748048 on the frozen tip 621d9d878, seeds 1-20; 21-40 / 41-60 make
    -- accuracy 50704775877): heldReady 323 -> 297, the reading (297 / 319 / 297; shipped 313, bands 327: their rows);
    -- per poll (scratch printer, seeds 1-20): 251 with lo under the cost and the truth over it (the cost crossing a
    -- poll late), 36 cost 0 or a cooldown wait, 10 other. Flicker 0.23 kept (0.22 / 0.14 / 0.18): L2322's untraced
    -- 0.12 -> 0.14 (fe86a211f) leaves the cause. The frozen tip's 11 counted flips (scratch printer, seeds 1-20) are
    -- ENERGY-CEIL's listed eleven above, seed for seed and time for time (the printer's combat clock + 2.8 s), every
    -- change after our press, the return with no fact (the post-press refund class, L1832 / L1768)
    ["Feral"] = {
        flicker = 0.23,
        retracted = 0,
        heldReady = 297,
        cause = {
            flicker = "L1832 + L1768 + energy-ceil@b8c80b01d",
            heldReady = "floors-120@621d9d878",
        },
    }, -- 0.56 / 0.89 / 0.56, 0
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 133 / 125 / 136):
    -- flicker 0.1 -> 0 (S, steady icons on by default)
    -- regen phase lane, cause harness: seeded random regen phase per fight (ledger L667) (R6; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.00 / 0.00 / 0.00, retracted 0.00 / 0.00 / 0.00, readyShort 0 / 0 / 0, heldReady 147 / 154 / 136):
    -- heldReady 140 -> 154
    -- Lane R2 (ledger L1082; seeds 1-20 / 21-40 / 41-60 heldReady 188 / 183 / 171, flicker 0 / 0 / 0): heldReady
    -- 154 -> 188. The world now regenerates 12.61 a second while casting (the export's Reflection 3/3 share; was 0), so
    -- the OOM phase runs Wrath to Wrath at 120 mana; each cost crossing shows one poll late (gap BT / G7: est 1-3 under
    -- the truth, one tick per episode): Wrath held ticks 144 -> 181 at seeds 1-20
    -- 0.8.5 close (ledger L1118, measured on integ/0.8.5-w2 fa22dc2ad; seeds 1-20 / 21-40 / 41-60 heldReady 200 / 184 /
    -- 180, flicker 0 / 0 / 0, retracted 0 / 0 / 0, readyShort 0 / 0 / 0): heldReady 188 -> 200. Cause harness: the
    -- integ rest window (047aa7e82 + 97ba2a8e9, fights start at the true mana) adds to the Reflection share's OOM phase
    -- above, the same cost-crossing class one poll late; reverting the rest change gives 188 (L1118). Balance-cc
    -- (021dece2f, L1119) leaves it flat (199 -> 200)
    -- re-pin e5a9cd2a2d -> e4ef929e54 (repin-druid-09 round 4; seeds 1-20 / 21-40 / 41-60 heldReady 189 / 174 / 174,
    -- flicker 0 / 0 / 0, retracted 0 / 0 / 0, readyShort 0 / 0 / 0, agreement .997 / .997 / .998): heldReady 200 -> 189,
    -- cause not proven: likely mana-09 (043d29b57: the Innervate entry's regen = 5, druid_loop_world.lua:37 / :404, and CN22's percent-cost
    -- rounding), not the re-pin (the Balance .simc changed only its header); likely, not A/B'd
    -- re-pin e4ef929e54 -> ab0f00e4fc (repin-ab0f-druid; the Balance .simc moved only its header): seeds 1-20 / 21-40 /
    -- 41-60 every cell identical (heldReady 189 / 174 / 174, flicker 0 / 0 / 0, agreement .997 / .997 / .998)
    -- loOver 107 (L1504 gate, baseline 2026-11-20, 1b824d9fc: 0 / 0 / 107): untraced -> per-cell follow-up lane
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): heldReady 189
    -- -> 183, loOver 107 -> 0
    -- re-pin a4bb3482df (RP-DRU part 4; seeds 1-20, one machine, A/B: base dc2a26f82 0 / 183, the flip f6c8e9f23 0 /
    -- 178, the 4c world 5efff2b80 597 / 51, the reading (part 5's tip, the regen-step fix reverted: 597 / 51;
    -- loOver / heldReady): loOver 0 -> 597 (seed 2 152 + seed 3 445, every other seed 0; LuaJIT and PUC), traced in
    -- part 4: the test world pays mana regen in 0.1 s steps at the rate in force at each step, the belief sums it
    -- continuously, so seeds 2-3's never-read mana point sits up to one step x the rate change over the truth at each
    -- five-second-window end (+1.06 a window end, 2.12-4.24 standing). Exposed by the 4c world (pool 6409 + a4bb
    -- regen), not caused by a belief change; the fix (0aa440612, kept on shelf/regen-step: 597 -> 0) moved untraced
    -- rows in other mana classes and waits for its own lane (FABLE-FOR-OWNER option b, L2124). Whether the live server
    -- steps mana regen is unmeasured (L1800). FLOOR-1 part 3 (FABLE-FOR-OWNER, floor-open-decision.md item 1): heldReady
    -- 183 -> 51, the reading; the fall landed at stage 23 (the A/B above: base 183, the flip 178, the 4c world 5efff2b80 51;
    -- Mac rows 183 at s1-s22, 51 from s23)
    -- re-pin a4bb3482df -> 09ff1b358c (DRU-110: upstream's rewritten Balance list; seeds 1-20, LuaJIT, A/B on one tree,
    -- the tip with the a4bb Balance .simc against the 09ff one, nothing else moved): loOver 597 -> 707 and heldReady
    -- 51 -> 54. loOver: the same regen-step class (polls over by whole step quanta: a4bb 1.06 x 1 / 2 / 3 / 4 at
    -- seeds 2 + 3 (152 + 445; one 1.44), 09ff 0.455 x 1 / 2 at seeds 1 + 2 (257 + 450)); the new list's casting moves which
    -- seeds stand on a stepped window end and the rate change a step carries. heldReady: all 54 (as all 51) are Wrath
    -- shown with a wait of at most 0.5 s while the oracle's Wrath is ready (the cost crossing a poll late, the class
    -- above), now on 16 seeds (was 11)
    ["Balance"] = {
        loOver = 707,
        flicker = 0,
        retracted = 0,
        heldReady = 54,
        cause = {
            loOver = "rp-dru@5efff2b80 + L2124 + L1800 + dru-110@1f0f3ba10",
            heldReady = "L1814 + rp-dru@5efff2b80 + dru-110@1f0f3ba10",
        },
    }, -- 0.03 / 0.05 / 0.07, 0
    -- none -> floored (gap CH, 2026-10-31, measured on d7b972d76 at seeds 1-20 / 21-40 / 41-60; oracle flicker 0.30 /
    -- 0.37 / 0.21): the swing-paid rage class (a forecast swing's gain shows Lacerate or Primal Bite ready; retracted
    -- is lacerate:swing/cost). Applied on the reported branch: Guardian clears M.gate's agreement (0.900 / 0.896 /
    -- 0.881), react and health, but its unmatched cost refusals read 2.3 / 2.5 / 3.5 against the plain bar 3 and its
    -- flicker sits 0.47 / 0.54 / 0.83 over the oracle's against FLICKER_K 0.5, so the gated branch would hold only at
    -- seeds 1-20; neither bar is loosened for it.
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0.07 / 0.05, readyShort 0 / 0 / 0, heldReady 325 / 288 / 305):
    -- flicker 1.1 -> 0.08 (S, steady icons on by default; the measured worst + 0.01: the line rounds to two decimals); readyShort 190 -> 0 (C1, a resource wait inside READY reads 0.06)
    -- flicker 0.08 -> 0.23 (floors step, re-pin e5a9cd2a2d; seeds 1-20 / 21-40 / 41-60 read 0.22 / 0.14 / 0.09, retracted 0 / 0 / 0, heldReady
    -- 284 / 308 / 298; the worst + 0.01): TRACED by A/B on one tree: the old-pin Guardian pack gives 0.00 at seeds 1-20, the new adaptive list
    -- (rage-gated Primal Bite / Lacerate / Enrage lines, no rage from hits yet, CN7) 0.22 (that loop world enters Bear Form by its own press; the replay's form gap is fixed, replay-form-ranks); the Movement opt-in is not it (off: identical 0.22).
    -- The flicker pairs are primal_bite <-> lacerate (929 / 476 ticks), the swing-paid rage class the row already names
    -- regen phase lane, cause harness: the indexed poll clock (ledger L606/L667; a rage world has no regen grid) (R6;
    -- seeds 1-20 / 21-40 / 41-60 flicker 0.19 / 0.17 / 0.07, retracted 0.00 / 0.00 / 0.00, readyShort 0 / 0 / 0,
    -- heldReady 299 / 285 / 293): flicker 0.23 -> 0.2 (seeds 1-20's 0.1900 is rounded: the raw value sits just over
    -- 0.19), heldReady 330 -> 299
    -- flicker-085 P3 (L872 (2), the opener: the fight's first swing, newer than the combat-start anchor, is credited
    -- one poll after it; seeds 1-20 / 21-40 / 41-60 heldReady 300 / 285 / 294): heldReady 299 -> 300, one event, seed 8
    -- tick 9 (t 4.6): lacerate waiting 0.12 s on that swing's confirmation, truth 19.25 over its 15 cost
    -- 0.8.5 close (ledger L1110 / L1119, measured on integ/0.8.5-w2 fa22dc2ad; seeds 1-20 / 21-40 / 41-60 flicker 0.23
    -- / 0.09 / 0.10, retracted 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 284 / 307 / 286): flicker 0.2 -> 0.24 (the
    -- measured worst + 0.01: the line rounds to two decimals), heldReady 300 -> 307 (the worst set). Cause harness:
    -- the Druid loop world grants Clearcasting at its cast's success (owner in game, L1110; a queued Maul's at its
    -- swing, after the strike), not 0.25 s later (balance-cc 021dece2f), so the fights are re-timed. Traced flips 11 ->
    -- 13 at seeds 1-20: 10 the lacerate <-> primal_bite swing-paid rage class above, one new maul -> primal_bite -> maul
    -- (seed 6 t 122.0-122.6, both free under Clearcasting, swapped one poll at the swing); held ticks the same icons
    -- (lacerate, maul, primal_bite) spread +0..+5 a fight, no single event (balance-cc-085 report)
    -- re-pin e5a9cd2a2d -> e4ef929e54 (repin-druid-09 round 4; seeds 1-20 / 21-40 / 41-60 flicker 0.28 / 0.34 / 0.24
    -- (oracle 0.09 / 0.05 / 0.09), retracted 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 420 / 411 / 396, agreement
    -- .906 / .923 / .907): flicker 0.24 -> 0.35 (the measured worst + 0.01), heldReady 307 -> 420. Cause: the new
    -- adaptive list (its single-target Maul at rage.lo>=20, Lacerate as the filler) and the new Bear build in the world
    -- (Blood Frenzy 1/2, Feral Instinct 3/3, Thick Hide 3/3, no Furor, Ferocity 5/5: Maul 10, Primal Bite 15; a Maul
    -- crit's Primal Fury). Traced (seeds 1-20, 16 flips): maul <-> lacerate 9, maul -> primal_bite 4, the rest
    -- lacerate -> primal_bite and maul -> demoralizing_roar; seed 5 t 60.6-61.2: Maul shows on a forecast swing's rage (lo 15,
    -- maul@0.08), drops for one poll when the swing is due but not yet credited (truth 29.0, lo 15), and returns at
    -- its credit (lo 28.5): the swing-paid rage class this row already names, now on the Maul line
    -- heldReady's two causes, separated (round 5 A/B, loop.tally, on repin-druid-09 13272efff; the world's Maul-crit
    -- Primal Fury, f0b6fc018, off / on): seeds 1-20 / 21-40 / 41-60 off 423 / 423 / 402 (flicker 0.31 / 0.35 / 0.25),
    -- on 420 / 411 / 396 (0.28 / 0.34 / 0.24). The re-pin (list + build) moves it 307 -> 423 (worst, off); the world fix
    -- lowers it 3 / 12 / 6 (its truth now pays the 2.5 the kit's Maul onCrit declares). The row stays the worst on, 420.
    -- retracted 0.7 -> 0 (round 5 review M2: all three sets measured 0, the measured worst)
    -- avoid-refund-09, replay-fncd-09 and replay-flips-09 merged: every cell identical (seeds 1-20 re-run)
    -- 0.9 batch (integ/0.9 a464ca6a4; seeds 1-20 / 21-40 / 41-60 flicker 0.26 / 0.32 / 0.16, retracted 0 / 0 / 0,
    -- readyShort 0 / 0 / 0, heldReady 423 / 411 / 410, agreement .908 / .924 / .907): heldReady 420 -> 423, bisected to gap-as-09
    -- (the swing-avoid give-back, which the Druid lane did not carry), mechanism not traced (no held tick read): the
    -- Druid merge e98ef8506 reads 423, the same minus gap-as's src + harness diff 420; steady-hold-09 moves flicker 0.28 -> 0.26 (its own A/B)
    -- re-pin e4ef929e54 -> ab0f00e4fc: wowsims #1087 (repin-ab0f-druid; seeds 1-20 / 21-40 / 41-60 flicker 0.29 / 0.28 /
    -- 0.24 (oracle 0.09 / 0.04 / 0.10), retracted 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 450 / 381 / 412, agreement
    -- .900 / .912 / .914): heldReady 423 -> 450 (the worst set). Cause: #1087's Guardian list; the A/B proves the #1087
    -- list as a whole (its diff: Enrage under Lacerate's cost, no 5-stack Lacerate refresh line; the old Swipe line
    -- needs 2+ enemies, so it cannot act in the one-mob loop); A/B on one tree (the tip with the e4ef Guardian .simc +
    -- make packs), seeds 1-20: old list 423 (flicker 0.26), new list 450 (0.29). Flicker row unchanged (worst 0.29)
    -- harness-timing (L1281 a / L1376 B, L1383; cause harness: a poll owns the world's events due within a float step of it, f3ad60903; seeds 1-20 / 21-40 / 41-60 flicker
    -- 0.29 / 0.25 / 0.26, heldReady 447 / 390 / 410): heldReady 450 -> 447 (the fights re-timed by the tie)
    -- integ/0.10.1 re-floor, worst of three (R6; seeds 1-20 / 21-40 / 41-60 on 8e31c1cb7: flicker 0.295 / 0.249 /
    -- 0.261, retracted 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 447 / 390 / 410): flicker 0.35 -> 0.3
    -- loOver 2374 (L1504 gate, baseline 2026-11-20, 1b824d9fc: 745 / 2374 / 999): untraced -> per-cell follow-up lane
    -- jitter rule L1762 round 2 (the gated flicker takes the facts; seeds 1-20 / 21-40 / 41-60 on 46b3ac9b1:
    -- flicker 0.26 / 0.25 / 0.24, press-only 0.29 / 0.25 / 0.26; excused press 3): flicker 0.3 -> 0.27 (the
    -- measured worst + 0.01: the line rounds to two decimals), cause "jitter rule L1762: press justified"
    -- jitter rule L1791 (a return needs its own fact; seeds 1-20 / 21-40 / 41-60 on e8e94d5c9: flicker 0.29 / 0.25 /
    -- 0.24, press-only 0.29 / 0.25 / 0.26; the newly counted return traced: seed 5 t 63.0 demoralizing_roar > maul on
    -- our press > demoralizing_roar, t 123.0 lacerate > maul on our press > lacerate, both with no fact): flicker 0.27
    -- -> 0.30 (the measured worst + 0.01), cause "jitter rule L1791: a return needs its own fact"
    -- harness-frames (L1793; cause harness: each event time its own client frame re-times the boot chain; seeds 1-20 /
    -- 21-40 / 41-60 flicker 0.28 / 0.17 / 0.19): flicker 0.27 -> 0.29 (the measured worst + 0.01). Traced: the same
    -- fights on fresh boots count 14 flips with frames against 15 without (a subset: none added); every counted flip,
    -- both trees, is the maul -> X -> maul jitter with no fact at either change (the forecast swing's time passing,
    -- seed 6 122.4), so seeds 1-20's 15 -> 16 is which fights the chain runs, not a new flip (the chain has forked by
    -- seed 5's first poll: the rage belief the earlier fights carry, est 6.10 -> 6.31; the presses part at 3.4 s)
    -- INTEG re-measured: batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not
    -- re-measured): heldReady 447 -> 443, loOver 2374 -> 428; flicker 0.30 (floor kept: the one rule's 0.31 would
    -- loosen it; forever read 0.29, the 0.30 already at stage 1 e59706ac9, untraced on this arm)
    -- wave-2 integration (L1984 / L1988; seeds 1-20 on integ/1.0.0-w2 952767330, the reading: loOver 1023, flicker
    -- 0.26, heldReady 443): loOver 428 -> 1023. Cause: the world now rolls Primal Fury (L1984: the fixed world paid the
    -- belief's 2.5 expectation; the pack line lowers it); residue untraced (L1990, L1992). Three trees, seeds 1-20 /
    -- 21-40 / 41-60: loOver (a) 428 / 2160 / 945, (b) 1372 / 1896 / 1877, (c) 1023 / 1869 / 1403; flicker 0.30 / 0.18 /
    -- 0.19 -> 0.31 / 0.11 / 0.30 -> 0.26 / 0.23 / 0.37. The cause field stays untraced (L1504 rule, L1988)
    -- wave-2 stage 2 (fable-primal-fury-decision.md decision 3, owner-accepted reading L1988; seeds 1-20 on integ/1.0.0-w2
    -- 7805f5676, the reading: flicker 0.26, unchanged since 952767330): flicker 0.30 -> 0.27 (the one rule L1814, reading
    -- + 0.01). Cause: the pack line (L1984) lowered the gated reading 0.30 -> 0.26; the seeds 41-60 spread 0.37 is the
    -- swing-window class (L1989, L1990), not floored here. The cause field stays untraced (L1504 rule, L1988)
    -- lane rage-floor (L1992, owner Hull ruling; seeds 1-20 on 4bb3e2a61, the reading: loOver 12, heldReady 488, flicker
    -- 0.26): loOver 1023 -> 12: the swing scale measures per booked landed step (its +15% reference bias gone) and the
    -- hull caps the floor factor at the declared step; the 12 are seed 8's truth falling under a flat floor at a spend
    -- (the pre-existing spend class). heldReady 443 -> 488: base's floor sat over the truth at cost crossings, so a press
    -- went at the crossing; the honest floor waits out the usability lag (not the factor: factor-1 run 484; inferred).
    -- loOver's cause field stays untraced: the 12 left are seed 8's spend class (L1504 rule, L1988), not this lane's
    -- re-pin a4bb3482df (RP-DRU part 4; seeds 1-20, one machine, A/B: base dc2a26f82 12 / 488 / 0.26, the flip
    -- dc388431f 157 / 263 / 0.05, the 4b settings b1f74bce3 identical, the 4c world 5efff2b80 (Hybrid talents, no Blood
    -- Frenzy) 167 / 262 / 0.04, the regen-step fix 0aa440612 identical, the reading; loOver / heldReady / flicker):
    -- loOver 12 -> 167, traced shape: the pull's rage (seeds 4, 5, 8, 11, 14, 15, 17, 19, 20: lo 1-9.99 over a truth
    -- 0 from t 3.0, the belief carrying the last fight's rage over the gap, the top at a short answer's 9.99) and the
    -- first Primal Bite's 1.25 after it; untraced below that. heldReady and flicker read under their floors (kept)
    -- FLOOR-1 (seeds 1-20 on floor-1b 750b09c04, the reading; L1814): loOver 167 -> 0, cause L2125 (HAR-1a row 2c: our death now ends
    -- combat, so no pull carries the last fight's rage; A/B with it reverted reads s35's rows); flicker 0.27 -> 0.06 (the
    -- re-pin's 0.04 + L2125 0.04 -> 0.05), heldReady 488 -> 263 (the re-pin's 262 + L2125 262 -> 263)
    -- 1.0.2 (seeds 1-20, Mac default arm 48458851778 = PUC 48460819641; Fable 1.0.2 review rulings C1 / C2): heldReady
    -- 263 -> 261 and flicker 0.06 -> 0.04 (reading 0.03 + 0.01), part-cause hs-forecast@9e7f86749 (L2199: Maul paid at
    -- its swing); both rest on the L2204 assumption (the client clears a queued strike's flag when its aura falls off).
    -- Not a steadier Guardian: the same row's agreement fell 0.911 -> 0.907
    -- re-pin a4bb3482df -> 09ff1b358c (DRU-C; seeds 1-20, LuaJIT, A/B on one tree at 82f5f533c, the a4bb Guardian
    -- .simc against the 09ff one, whose only new line is the pre-pull Maul: 261 / 0.03 -> 268 / 0.07, agreement 0.907
    -- -> 0.901; loOver 0 in both, after 82f5f533c, which took the 09ff pack's 12 (seed 10: one Clearcasting charge
    -- priced two staged casts)): heldReady 261 -> 268, flicker 0.04 -> 0.08 (the reading + 0.01). The pre-pull Maul
    -- re-paths every fight. Held: the same classes on both packs (one icon, ours waiting under 0.3 s or Primal Bite a
    -- swing out at a truth of 15-19 over its 15 cost, the floor under the truth at a cost crossing); the latter 28 -> 42
    -- spread over 19 seeds. Flips 2 -> 4: three lacerate -> maul -> lacerate (press, then no fact; the a4bb's class),
    -- one seed 1 t 7.20 primal_bite -> lacerate -> primal_bite: Lacerate shown one poll before a queued Maul's swing.
    -- Traced (DRU-E, a fold print at 078816ab4, seed 1 = seed0 0 + f 1): the belief books Enrage's +2 tick at 7.200
    -- (lo / est / hi 6 / 7.75 / 11.99), then Demoralizing Roar's short answer read at that same instant, before the
    -- gain can show to the client's usable check (usable.shows), caps hi at 9.99 under the truth 10.25 (printed). With
    -- the whole band under Maul's 10, State.lua's strike rule books no Maul at its swing and credits that swing's rage
    -- (read from the code, DRU-D; not printed at this poll). A stale short answer across a periodic gain: ledger
    -- L2243's class (shared belief, goes with the 1.1.1 belief work; controller ruling L2234), so the flip stays in the
    -- 0.08 floor
    -- WORLD-2A (L127; seeds 1-20, LuaJIT, c31ca572f -> 7a0c37473, Mac default 50921497917 -> 50935651557 the same):
    -- heldReady 268 -> 286. Cause: the world's bear has its armor (12643) and no longer dies: 17 of the 20 fights ended
    -- at its death (160.7-182.8 s), now all run 180 s, 17166 -> 18000 ticks. All 18 held ticks fall in those 834; up to
    -- each base fight's end every seed holds what it held (268), and the base world with the bear kept alive and no armor
    -- reads the same 286. By class (ours = the oracle's icon, the floor under its cost, the truth over it, every tick):
    -- under 0.3 s 225 -> 238, Primal Bite a swing out 42 -> 47, one Maul at 1 s under a short answer's 9.99 (seed 12, in
    -- both). The swing-out class is a pending swing whose expected rage on top of the floor still misses the 15 cost; its
    -- truth runs to 30.5 on both trees, not the 15-19 written above. Flicker: the same four flips on both (0.07)
    -- FLOORS-130 (Mac 51267517391 on d3f337aa8, seeds 1-20 / 21-40 / 41-60): flicker 0.08 -> 0.06 (.050 / .050 / .067), a tightening
    ["Guardian"] = {
        loOver = 0,
        flicker = 0.06,
        retracted = 0,
        readyShort = 0,
        -- FLOORS-W2C: heldReady 286 -> 276, a tightening (Mac 51051147413, seeds 1-20: reads 276)
        heldReady = 276,
        cause = {
            flicker = "untraced", -- the field stays untraced (L1504 rule, L1988); its move's causes are above
            heldReady = "L1992 + rp-dru@dc388431f + L2125 + hs-forecast@9e7f86749 + dru-110@464520db5 + L127",
        },
    }, -- 0.77 / 0.91 / 1.03, 0.35 / 0.54 / 0.60
    -- regen phase lane, cause harness: seeded random regen phase per fight (ledger L667) (R6; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.00 / 0.00 / 0.00, retracted 0.00 / 0.00 / 0.00, readyShort 0 / 0 / 0, heldReady 159 / 156 / 150):
    -- heldReady 329 -> 159
    -- re-pin e5a9cd2a2d -> e4ef929e54 (0.9; R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, retracted 0 / 0 / 0, readyShort
    -- 0 / 0 / 0, heldReady 130 / 142 / 126): unchanged. The pack is logically unchanged for this build (the dropped branch is
    -- covered by `combo_points.current=4&action.mutilate.known`) and the loop world reads no gear: three-tree A/B on seeds
    -- 21-40 (base + mana-09 without the flip / the flip alone / the tip) 142 / 142 / 142, so no re-pin move
    -- integ/0.10.1 re-floor, worst of three (R6; seeds 1-20 / 21-40 / 41-60 on 8e31c1cb7: flicker 0 / 0 / 0, retracted
    -- 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 130 / 141 / 127): heldReady 159 -> 141
    -- loOver 105 (L1504 gate, baseline 2026-11-20, 1b824d9fc: 86 / 105 / 83): untraced -> per-cell follow-up lane
    -- lane cp-fact-2 (L1832; seeds 1-20, the gated reading, L1814): loOver 105 -> 119. Cause: Relentless Strikes counted
    -- only at 100% (owner L1397: no expected gain for a random proc), the world rolling it (W.krng) as the game does: a
    -- proc below 100% is unseen energy, and the next exact pin measures it as regen (seed 1: regE 10 -> 11.83 over the
    -- 1.2-4.4 window holding Slice and Dice's roll), so the floor runs ahead of the truth until the EMA decays. The 86 it
    -- replaces was the expected-energy class (the belief's mean kept after an avoided finisher, cp-fact trace); a window
    -- that may hold a proc measuring nothing gives 39 (counterfactual, not built: needs a pack declaration, owner call)
    -- Same lane and cause (seeds 1-20 on c2206d81f: heldReady 166, dps A/B 0.971; the expected-energy helper with the world
    -- paying its mean on the same tree: 133, 1.004): heldReady 141 -> 166. A roll the belief does not count leaves its
    -- energy under the truth until a usable answer or a pin finds it, so the oracle shows the builder ready first.
    -- Cause split (cp-fact-3, seeds 1-20 on the tip; world mean/rolled x the expected-energy helper/100%, default arm;
    -- bands arm in brackets): mean+expected loOver 0 [0], heldReady 133 [119], dps 1.004 [1.002]; rolled+expected 369 [6],
    -- 171 [145], 0.966 [0.954]; rolled+100% (the tip) 119 [0], 166 [145], 0.971 [0.954]; mean+100% 708 [0], 178 [119],
    -- 1.018 [1.002]. So heldReady and dps move with the world's rolls alone (bands: identical under both rules); the
    -- 100% rule's share is loOver, 369 -> 119 on the rolled world (the expected gain over a roll that did not come).
    -- The rolled dps A/B is partly the two runs' own rolls: A and B fight differently, so their W.krng draws part
    -- (Relentless procs A 355 / B 350 default, 361 / 350 bands), while bands agreement is 0.999
    -- lane cp-fact-4 (L1832, integ5 tracer A move 2; seeds 1-20, A/B on one tree with the pin guard off / on): loOver
    -- 119 -> 0, heldReady 166 -> 167. Cause: Relentless Strikes below 100% declares `mayGain`, and a pin window holding
    -- its stamp measures no regen (Families/Resources.lua pin): regE 10.000 on all 20 fights (was 10.0-11.75), so the
    -- floor no longer runs ahead of the truth. heldReady: the fights re-time (14 held ticks gone, among them 2 Vanish and
    -- 1 Cold Blood; 15 come, each a Mutilate, Eviscerate or Slice and Dice with the truth at its cost); agreement 0.993
    -- -> 0.992, dps A/B 0.971 -> 0.969, readyShort 0 / 0; bands arm unchanged (loOver 0, heldReady 145, regE 10)
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): heldReady 167
    -- -> 166; held 130 on forever: cp-fact L1832 + cp-fact-4 (their rows above)
    -- lane R14 (Pr-5 fact counter, L1768; seeds 1-20 on e39b2db1a, the reading): flicker 0 -> 0.10 (0.09), the same
    -- point-fact undo class as Feral's row (Mutilate dodged; 3 flips: seeds 4, 16, 20); now dips unchanged
    -- re-pin ab0f00e4fc -> a4bb3482df (RP-ROG; seeds 1-20, Mac runs 46923355733 default LuaJIT / 46924405008 PUC, equal to
    -- the local run; non-Rogue rows identical): heldReady 166 -> 188, flicker 0.09 -> 0.13 (floor 0.14), dps A/B 0.969 ->
    -- 0.996. Cause: the a4bb pack alone (A/B on 316c16e6f with the three ab0f packs regenerated: 166 / 0.09 exactly, the
    -- base row); the a4bb list finishes at 3-4 points with Mutilate (Eviscerate 3+, Cold Blood 4), so more finishers
    -- roll Relentless Strikes below 100% (unbooked, L1397): more cost-lag held ticks (the mechanism inferred, not
    -- traced tick by tick); top mutilate -> shank 45 -> 62. Shipped / bands read 165 / 165 (were 142 / 145)
    -- ENERGY-CEIL (L2316, energy-ceil-ruling-2.md ruling 4; default LuaJIT, base 0a131cde7 -> tip b3afa2655): heldReady
    -- 188 -> 203, flicker 0.14 -> 0.17 (0.16). Cause energy-ceil@02a44f752: the pull's full-energy Shank is gone
    -- (L2200): more fights run the standard opener; held = cost lag at its fixed crossings (Eviscerate at 7.2 or 8.4 s
    -- and 19.2 or 20.4 s, Slice and Dice at 23.2 / 24.4 / 25.6 s; lo 0.5-1.2 under the cost, the truth at it; the
    -- same clock moments on base, in fewer fights) (the mechanism inferred, not traced tick by tick). Held over 60
    -- fights: before 30 s 126 -> 185, after 30 s 409 -> 401. Seeds 1-20 / 21-40 / 41-60: held 188 -> 203 / 168 -> 189
    -- / 179 -> 194, flicker .13 -> .16 / .13 -> .29 (4 -> 9 flips) / .12 -> .13, dps A/B .996 -> 1.004 / .972 -> .994
    -- / .973 -> 1.015; flips over 60 fights 12 -> 18. Tip flips, seeds 1-20, all the post-press class (Mutilate,
    -- its middle at lo 40 / hi 54.63, truth 51-52): seed 7 53.0 (Slice and Dice), 16 40.2, 18 39.8, 18 80.0, 20 99.6
    -- (Shank). (a) / (b) 0 -> 0 / 0 -> 0 on every set
    ["Assassination"] = {
        loOver = 0,
        flicker = 0.17,
        retracted = 0,
        heldReady = 203,
        cause = {
            flicker = "L1832 + L1768 + rp-rog@316c16e6f + energy-ceil@02a44f752",
            heldReady = "L1832 + L1814 + rp-rog@316c16e6f + energy-ceil@02a44f752",
        },
    }, -- 0 / 0 / 0, 0
    -- 0.1 -> 0.2 (gap CE; 0.15 / 0 / 0.02, was 0.04 / 0 / 0, oracle 0.04 / 0.06 / 0.04): seeds 1-20 flips 2 (round 2)
    -- -> 7, base 15; the extra 5 are fight 8, t 23.0-24.2, sinister_strike vs slice_and_dice, no capped read in either
    -- tree, flips match base's tick for tick; Sinister Strike's entry is gated on `!(buff.slice_and_dice.remains<=2)`,
    -- inferred as an energy wait against that window; base's floor was 0.4; owner standing approval 2026-10-30
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0.02 / 0.04, readyShort 0 / 0 / 0, heldReady 341 / 356 / 350):
    -- flicker 0.2 -> 0.05 (S, steady icons on by default; the measured worst + 0.01: the line rounds to two decimals)
    -- regen phase lane, cause harness: seeded random regen phase per fight (ledger L667) (R6; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.03 / 0.03 / 0.03, retracted 0.00 / 0.00 / 0.00, readyShort 0 / 0 / 0, heldReady 156 / 153 / 152):
    -- flicker 0.05 -> 0.03, heldReady 356 -> 156
    -- re-pin e5a9cd2a2d -> e4ef929e54 (0.9; wowsims 41976091ed; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, retracted 0 / 0 / 0,
    -- readyShort 0 / 0 / 0, heldReady 155 / 160 / 152): flicker 0.03 -> 0.01 (the measured worst + 0.01), heldReady 156 -> 160 (the
    -- worst set). Cause: only the dropped 4-point Eviscerate branch acts for this build (no Serrated Blades, no Hemorrhage); A/B
    -- seeds 21-40 without the flip / the flip alone / the tip 139 / 160 / 160, 14 of 20 fights +1..+4 (4 at -1..-2): every held tick on both
    -- sides is the cost-lag class (energy.lo under the cost, truth at it, wait ~0.1 s); held Sinister Strike 113 -> 142, Eviscerate
    -- 13 -> 6: finishing at 5 points takes one more builder a cycle, so more Sinister Strike cost crossings
    -- harness-timing (L1281 a / L1376 B, L1383; cause harness: a poll owns the world's events due within a float step of it, f3ad60903; seeds 1-20 / 21-40 / 41-60 heldReady
    -- 164 / 160 / 157, flicker 0): heldReady 160 -> 164. First divergence seed 1 t 8.60: an energy tick at
    -- 8.6000000000000x is the poll's; fights 12 (10 -> 9) and 20 (0 -> 10) re-time
    -- integ/0.10.1 re-floor, worst of three (R6; seeds 1-20 / 21-40 / 41-60 on 8e31c1cb7: flicker 0 / 0 / 0, retracted
    -- 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 164 / 160 / 157): flicker 0.01 -> 0
    -- loOver 419 (L1504 gate, baseline 2026-11-20, 1b824d9fc: 0 / 419 / 386): untraced -> per-cell follow-up lane
    -- lane cp-fact-2 (L1832; seeds 1-20 on c2206d81f: flicker 0.06, PT_AVOID 0.08 on the same tree 0.00): flicker
    -- 0 -> 0.06. Cause: the point fact's "no rise" window, 0.08 -> 0.3 s (owner 2026-11-25, the two Feral captures'
    -- late points): an avoided builder's held avoid and its refund land a poll or two later. Owner-visible cost.
    -- Traced (cp-fact-3, 2 flips): seeds 6 (66.6) and 11 (71.6), each an avoided Sinister Strike (PARRY / MISS) shown
    -- wrong until its usable flip: the "no rise" refund at +0.3 s leaves the pool under the cost (the late floor without
    -- regen), the usable flip at +0.8 s shows it one poll before the APL's own change (Shank's cooldown / Slice and
    -- Dice at 0 s, the oracle's change at the same tick); each change follows a fact, the ledger lists none of them
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): loOver 419 ->
    -- 0
    -- lane R14 (Pr-5 fact counter, L1768; seeds 1-20 on e39b2db1a, the reading): flicker 0.06 -> 0.20 (0.20), the same
    -- point-fact undo class (Sinister Strike dodged or parried; 7 flips: seeds 2, 4, 8, 11, 16, 18, 19); now dips 0.82
    -- -> 0.79. At its reading, as before
    -- ENERGY-CEIL (L2316, energy-ceil-ruling-2.md ruling 4; default LuaJIT, base 0a131cde7 -> tip b3afa2655): heldReady
    -- 164 -> 177, flicker 0.2 -> 0.24 (0.23). Cause energy-ceil@02a44f752: the pull's full-energy Shank is gone
    -- (L2200): more fights run the standard opener; held = cost lag at its fixed crossings (Sinister Strike held one
    -- poll at 9.0-9.4 s, lo 38.2-39.0, truth 41, cost 40, in 17 / 12 / 14 tip fights, base 1 / 0 / 2; base's one at
    -- seeds 1-20 is a boot's first fight; traced). Held over 60 fights: before 30 s 87 -> 147, after 30 s 393 -> 399.
    -- Seeds 1-20 / 21-40 / 41-60: held 164 -> 177 / 160 -> 179 / 156 -> 190, flicker .20 -> .23 / .14 -> .11 / .20 ->
    -- .26, dps A/B .997 -> 1.007 / .991 -> .989 / 1.000 -> 1.009; flips over 60 fights 19 -> 21. Tip flips, seeds 1-20,
    -- the post-press class (Sinister Strike, its middle at lo 25 / hi 38.6-42.5, truth 36-40): seed 2 57.0, 10 58.6,
    -- 14 115.8, 17 58.0, 20 56.8 (Shank), 9 76.8, 12 93.2 (Slice and Dice); except seed 13 17.6 (Shank, return 17.8 lo
    -- 61.46 / hi 100 / truth 63): top read; the held avoid row's release (a client fact) counts the refund twice on the
    -- top (new row); re-read when it is fixed. (a) / (b): 0 -> 4 / 0 -> 1 on seeds 1-20 (all seed 13), 0 -> 0 on 21-60
    -- FLOORS-130 (step 1 of timing-130e; Mac 51267517391 on d3f337aa8): flicker 0.24 -> 0.18 (.17), heldReady 177 -> 175, tightenings
    ["Combat"] = {
        loOver = 0,
        flicker = 0.18,
        retracted = 0,
        heldReady = 175,
        cause = {
            flicker = "L1832 + L1768 + energy-ceil@02a44f752",
            heldReady = "L1376 + energy-ceil@02a44f752",
        },
    }, -- 0.15 / 0 / 0.02, 0
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 382 / 364 / 363):
    -- flicker 0.1 -> 0 (S, steady icons on by default)
    -- regen phase lane, cause harness: seeded random regen phase per fight (ledger L667) (R6; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.03 / 0.00 / 0.00, retracted 0.00 / 0.00 / 0.00, readyShort 0 / 0 / 0, heldReady 201 / 192 / 168):
    -- flicker 0 -> 0.03, heldReady 382 -> 201
    -- re-pin e5a9cd2a2d -> e4ef929e54 (0.9; wowsims 41976091ed; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, retracted 0 / 0 / 0,
    -- readyShort 0 / 0 / 0, heldReady 194 / 239 / 197): flicker 0.03 -> 0.01; heldReady 201 -> 239 (the worst set, seed-noise rule, ledger L1245).
    -- Only the Hemorrhage term acts for this build (Death Mark shuts Eviscerate). A/B seeds 21-40 without the flip / the flip
    -- alone / the tip 197 / 239 / 239: seed 33 alone 8 -> 39, the other 19 fights +11 net. Seed 33 (traced): a Rupture pressed
    -- at t 23.0 is avoided (the world keeps the points, applies no debuff), our belief keeps the modelled Rupture for its whole
    -- duration (the known avoided-debuff class, ledger L317), so from t 34.6 at 5 points our Rupture waits 6.4 s while the
    -- oracle's (raw debuff read) shows it ready: 27 held ticks; the flip only re-times that avoid into a fight; seeds 1-20 (this gate) read 194
    -- integ/0.10.1 re-floor, worst of three (R6; seeds 1-20 / 21-40 / 41-60 on 8e31c1cb7: flicker 0 / 0 / 0, retracted
    -- 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 189 / 216 / 197): flicker 0.01 -> 0, heldReady 239 -> 216 (seeds 21-40
    -- heldReady 223 -> 216 from crowd-harness bc6bef45c, the oracle without the missable tracker; measured at 0a8e22c7d
    -- -> 324100d36)
    -- loOver 9 (L1504 gate, baseline 2026-11-20, 1b824d9fc: 5 / 9 / 5): untraced -> per-cell follow-up lane
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): heldReady 216
    -- -> 172, loOver 9 -> 0
    -- re-pin ab0f00e4fc -> a4bb3482df (RP-ROG; seeds 1-20, Mac default LuaJIT / PUC equal to local): heldReady 172 ->
    -- 193, flicker 0 -> 0.03 (floor 0.04), agreement 0.996 -> 0.998. Cause: the a4bb pack (A/B with the ab0f packs on
    -- 316c16e6f: 172 / 0.00 exactly); the world's talent refresh (Setup 3 -> Improved Ambush 3) moves the row by one held
    -- tick (194 with Setup). Shipped 181 -> 197, bands 181 -> 202 (record-only arm)
    -- RP-ROG part 2 (seeds 1-20, local LuaJIT): the a4bb re-timing showed 15 polls of loOver (a landed Rupture / Death
    -- Mark paid a swing's avoid row, refunded into lo); the spend fact (49e354567) takes them to 0 and holds a finisher's
    -- own avoid row PT_AVOID for its points: flicker 0.03 -> 0.08 (floor 0.09), the two added flips (seeds 7 t 12.2, 13
    -- t 66.4) each a truly missed Rupture refunded one poll late (the builders' L1832 class); held, shipped, bands same
    -- re-pin a4bb3482df -> 2ba0dc8425 (rogue-repin@e0694fb14; integ/rogue stage 1 Mac default 48397122614 / PUC
    -- 48399823453, seeds 1-20, equal; stage 2 Fable ruling): heldReady 193 -> 201: the pre-existing pull energy floor
    -- (L2200: energy secret, after the first contradiction the rest assumption is over, Subtlety's Shank line
    -- energy.lo<=80 fires at full energy), exposed by the 2ba0 pack and Boot Knife 5/5; flicker 0.09 -> 0.04 (reads
    -- 0.03, the one rule's + 0.01)
    -- re-pin 09ff1b358c -> 90ac634298 (ROGUE-112, rogue-112b@a58781db1; Fable for the owner 2026-12-17): heldReady
    -- 201 -> 208, all of it upstream 581825d3f2 (Slice and Dice at 3 points or fewer with Death Mark): the base pack with
    -- only upstream's Slice and Dice line reads 208 with a tick trace byte-identical to the tip's (the Death Mark and
    -- Eviscerate lines alone, and Improved Slice and Dice rank>=3 alone, read 201, base's trace); agreement 0.994 -> 0.997,
    -- flicker 0.03 and loOver unchanged (Mac gate-body 50073337113 / 50100339261, local LuaJIT seeds 1-20 the same)
    -- FLOORS 1.2.0 (plan-to-1.2.0 amendment 3; Mac 50704723136 / PUC 50704748048 on the frozen tip 621d9d878, seeds 1-20; 21-40 / 41-60 make accuracy
    -- 50704775877): heldReady 208 -> 193, the reading (193 / 200 / 204; shipped 174: its row; bands 183); L2200 leaves
    -- the cause (ENERGY-CEIL fixed it: the at-most energy reads take the top)
    -- FLOORS-130 (step 1 of timing-130e; Mac 51267517391 on d3f337aa8): heldReady 193 -> 190, a tightening
    ["Subtlety"] = {
        loOver = 0,
        flicker = 0.04,
        retracted = 0,
        heldReady = 190,
        cause = {
            flicker = "rogue-repin@e0694fb14",
            heldReady = "floors-120@621d9d878",
        },
    }, -- 0.02 / 0 / 0, 0 (gap CE)
    -- 0.1 -> 0.2 (Task 5b, gap BV: the world takes the export's Resourcefulness 2/2, so wowsims's 60% cut makes the
    -- strikes cheap; seeds 1-20 / 21-40 / 41-60: 0.20 / 0.02 / 0.07, was 0.05 / 0 / 0; oracle 2.18 / 1.68 / 2.26, was 0):
    -- no longer mana-gated, Raptor Strike comes up on its cooldown end beside Wing Clip or Strider Kick, and in its last
    -- 0.5 s the client's not-ready flag holds our ready time at now + CD_PROBE while the truth counts down, so the other
    -- shows one tick (every one of the 17 flips; Fire Blast's CD_PROBE class in layout.md); owner standing approval
    -- 2026-10-30
    -- 0.2 -> 0.3 (Task 12, the world prices Strider Kick as the pack does: 0.0581 of the class file's base mana 1720 =
    -- 99.9, x 0.4 under Resourcefulness = 39.97, wowsims's log 39.6, not 0.0581 of the world's 5000-mana pool = 290; seeds
    -- 1-20 / 21-40 / 41-60: 0.27 / 0.08 / 0.15, was 0.20 / 0.02 / 0.07; oracle 2.03 / 2.00 / 1.96, agreement 0.987 /
    -- 0.988 / 0.988, was 0.978 / 0.978 / 0.981): Strider Kick now comes up with Raptor Strike's cooldown and the same
    -- raptor_strike -> wing_clip -> raptor_strike flip rests on CD_PROBE (all 16 flips of seeds 1-20 traced, each at the
    -- tick before Raptor Strike's cooldown ends); owner standing approval 2026-10-30
    -- 0.3 / 258 -> 0.2 / 254, readyShort 1 (forever-gates fix round 1, 2026-10-31: Mongoose Bite's window reaches the
    -- client, the Hunter world tests the swing's target by guid; seeds 1-20 / 21-40 / 41-60, was 0.27 / 0.08 / 0.15 and
    -- 258 / 223 / 242 with the bite never usable): the bite's icon takes the ticks after our dodge, so the
    -- strider_kick <-> wing_clip near-ties fall (197 / 190 / 192 -> 168 / 151 / 170 pairs) and its own held ticks
    -- arrive (by key at 21-40 / 41-60: mongoose_bite 19 / 20, wing_clip 218 / 233 -> 209 / 221, raptor_strike 5 / 9
    -- -> 4 / 13)
    -- 0.2 / 254 -> 1.6 / 400, flickerK 1.5 (re-pin e2842f0a78, Task 19, R6; seeds 1-20 / 21-40 / 41-60: flicker 1.51 /
    -- 1.10 / 0.93, oracle 0.07 / 0.02 / 0.02, held 400 / 348 / 347, agreement .966 / .972 / .971, dps A/B .971 / .973 /
    -- 1.017; identical with R61 (7a8972d4c, its retries compiling)): wowsims's new Wing Clip line
    -- `(!action.strider_kick.known|cooldown.strider_kick.remains>1.5)` takes away the always-ready Wing Clip that won
    -- every near-tie of the strikes. Ablation (seeds 1-20, the generated Wing Clip line without that prefix): held 400 ->
    -- 255, flips 91 -> 16. What it exposes are two named classes: Raptor Strike's and Strider Kick's last 0.5 s under
    -- CD_PROBE (the not-ready flag holds ours at now + 0.5 while the oracle counts down; held ticks at 21-40: 52 of 348)
    -- and, at a dry pool (mana 32-41), the two strikes' near-tie at their mana crossing (costs 40 and 39.6) read from a
    -- floor a few units under the truth (gap BT; held 296 of 348; flips 79 of 91 at seeds 1-20 raptor <-> strider, 30
    -- of them beside a CD_PROBE 0.50). The oracle reads the exact pool, so the gap over it is ours. Owner FYI
    -- (R67, controller: ship the new pack with this measured limit, no pack deviation, no old-pin fallback)
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0.03 / 0.02 / 0.02, readyShort 0 / 1 / 1, heldReady 323 / 304 / 311):
    -- flicker 1.6 -> 0.04 (S, steady icons on by default; the measured worst + 0.01: the line rounds to two decimals); flickerK 1.5 dropped (its cause, the probe and the near-tie flips, gone)
    -- regen phase lane, cause harness: seeded random regen phase per fight (ledger L667) (R6; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.08 / 0.05 / 0.13, retracted 0.00 / 0.00 / 0.00, readyShort 1 / 1 / 1, heldReady 267 / 294 / 299):
    -- flicker 0.04 -> 0.14, heldReady 400 -> 299
    -- rest window lane (L987 addendum, L1069), cause harness: the between-fight rest keeps the five-second window
    -- (047aa7e82): fights start at the true mana, so fights are re-timed; same cost/cooldown near-tie class (seeds 1-20
    -- / 21-40 / 41-60 flicker 0.18 / 0.05 / 0.08, retracted 0.00 / 0.00 / 0.00, readyShort 0 / 1 / 1, heldReady 280 /
    -- 280 / 276): flicker 0.14 -> 0.19
    -- flicker-085 P1 (L755 / ruling L960: a mana pool with no tick seen pads nothing; seeds 1-20 / 21-40 / 41-60
    -- heldReady 292 / 313 / 323): heldReady 299 -> 323. At the gap BT cost crossing (floor pinned at cost - 1.01,
    -- truth just over) raptor_strike's wait no longer jumps a tick, so ours shows the oracle's raptor_strike waiting
    -- 0.23 s where strider_kick showed before (agreement rises).
    -- 0.19 -> 0.03, heldReady 323 -> 314: FINAL, measured on integ/0.8.5-w2 after the Survival-moving lanes merged
    -- (Serpent Sting debuff at landing, flicker-085, timing merges; L1037/L1103; close-085 seeds 1-20 / 21-40 / 41-60
    -- flicker 0 / 0 / 0.017, heldReady 314 / 283 / 313): the worst printed + 0.01, the worst set
    -- 0.03 -> 0.09 (re-pin e5a9cd2a2d -> e4ef929e54 with mana-09's CN22, the percent cost rounded to the nearest whole
    -- before the cut; seeds 1-20 / 21-40 / 41-60 flicker 0.08 / 0.07 / 0.07, oracle 0.20 / 0.10 / 0.13, heldReady 269 /
    -- 279 / 277, readyShort 0 / 1 / 0, agreement .977 / .983 / .978): Strider Kick 0.0581 of 1720 rounds to 100, so
    -- under Resourcefulness 2/2 it costs 40 (was 39) and ties Raptor Strike's 40; a queued Raptor Strike's mana now shows
    -- Strider Kick for one poll and flips() no longer excludes it. Traced in mana-09's review round (L1210/L1212: the
    -- oracle shows the same flips, its own flicker rose 0.05 -> 0.13 with it); the measured worst + 0.01
    -- flicker 0.09 -> 0.11, heldReady 314 -> 112 (re-pin e5a9cd2a2d -> e4ef929e54, repin-hunter-09 fix round 1: the
    -- world's pool and regen from its e4ef929e54 log, 3555 mana, 12.00 mp5 + 17.50 spirit with Resourcefulness's 50%
    -- share while casting (was 5000 and spirit 15.88, no mp5: nothing while casting), so the pool sits at the strikes'
    -- 40 less often; seeds 1-20 / 21-40 / 41-60 flicker 0.08 / 0.0999 / 0.08, oracle 0.12 / 0.13 / 0.25, heldReady
    -- 112 / 102 / 76, readyShort 0 / 0 / 0, agreement .993 / .984 / .989). Flicker: the Strider Kick / Raptor Strike
    -- 40-mana tie (L1210, the oracle flips more). Held ticks traced per tick (seeds 1-20): the near-cost edge, the pool
    -- dry at a cost with our est a few mana under truth (raptor_strike 62 at 40-41, wing_clip 31, strider_kick 13,
    -- hunters_mark 5, mongoose_bite 1; cooldowns and Hunter's Mark equal in ours, the oracle and the world): the worst
    -- printed + 0.01, the worst set
    -- integ/0.10.1 re-floor, worst of three (R6; seeds 1-20 / 21-40 / 41-60 on 8e31c1cb7: flicker 0.017 / 0.033 / 0.05,
    -- retracted 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 83 / 107 / 86): flicker 0.11 -> 0.05, readyShort 1 -> 0,
    -- heldReady 112 -> 107
    -- loOver 5711 (L1504 gate, baseline 2026-11-20, 1b824d9fc: 5711 / 2335 / 2664): untraced -> per-cell follow-up lane
    -- jitter rule L1762 round 2 (the gated flicker takes the facts; seeds 1-20 / 21-40 / 41-60 on 46b3ac9b1:
    -- flicker 0.00 / 0.03 / 0.02, press-only 0.02 / 0.03 / 0.05; excused press 3): flicker 0.05 -> 0.04 (the
    -- measured worst + 0.01: the line rounds to two decimals), cause "jitter rule L1762: press justified"
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): flicker 0.04
    -- -> 0, heldReady 107 -> 83
    -- RES-1 L1828 same-instant rule (seeds 1-20 on 2e236fa65, the gate's set; 21-60 not re-measured): heldReady 83
    -- -> 92. Traced (first_divergence 950cb85dd..cb3e43359, the move is that commit's alone): seeds 1-9
    -- identical, seed 10 parts at the pre-pull: base's flips cut the top under the truth (856 < 886) and showed Raptor
    -- Strike first, head keeps [239, 1063] and shows Hunter's Mark; fights 10-20 re-timed; dps A/B 0.992 -> 1.003
    -- hun-110 (L2234): flicker reads 0.02 (seed 17 t 151.8 raptor_strike > wing_clip > raptor_strike), left red for
    -- the CORE lane (L2258, fix A): the core's straddle floor (Engine/Sim/State.lua ~1580) moves Raptor Strike's wait
    -- past Wing Clip's for one tick; the floor stays 0 (owner rule)
    -- core-110 (L2258): fix A as ledgered (the estimate takes a straddled strike as paid) measured a no-op on this flip
    -- (both waits read the floor's reach, State.lua TimeToReady; 28 straddles, the row identical): not landed, the row
    -- stays red at 0 for a reader-side design (controller)
    -- flicker 0 -> 0.02: owner-accepted for 1.1.0 (L2258); the one flip at seed 17 t151.8; fix in 1.1.1 after the in-game
    -- Raptor Strike probe (L2254)

    ["Survival"] = {
        -- FLOOR-1 part 3 (FABLE-FOR-OWNER item 1): loOver 5711 -> 4490, the reading; by stage (not A/B'd on the count): seeds 1-5
        -- the same, seed 6 now 635, seeds 7-8 now 0, the one streak (lo over a never-read mana point) ending in fight 6, not 8;
        -- the row changed at stage 24 only: RP-SMALL's world (pool 3975 -> 3465). Cause stays untraced (the Hunter loOver class, L2124)
        -- FLOORS 1.1.1 (L2290, 1.1.0 Fable review Important 5): loOver 4490 -> 6, the reading (seed 11's 6 polls; Mac
        -- default 49310955831 LuaJIT on e941a9a0e, the power rows bit-identical on PUC 49363602331 at 7822077d1), margin 0:
        -- the loop is seeded and both VMs read the same rows. The slack sat over the unprobed Raptor Strike model (L2254).
        -- The shipped and bands arms read 32: their own rows. Cause stays untraced
        loOver = 6,
        flicker = 0.02,
        retracted = 0,
        readyShort = 0,
        heldReady = 107,
        cause = { loOver = "untraced", flicker = "L2258", heldReady = "rp-small@d69c3586d" },
    }, -- heldReady 92 -> 107 (re-pin a4bb3482df, lane rp-small, seeds 1-20, LuaJIT): the world's pool 3975 -> 3465 and regen
    -- 17.5 -> 16.75 spirit part from the new log (A/B: the old world on the new log reads exactly 92). 1.51 / 1.10 / 0.93, 0 (oracle 0.07 / 0.02 / 0.02), 400 / 348 / 347
    -- wowsims's non-weave builds (owner 2026-11-12, ledger L661), first measured (R6; seeds 1-20 / 21-40 / 41-60, steady
    -- icons on): flicker 0 / 0 / 0 each (Survival Melee's oracle 0.02 / 0.03 / 0.02, the others' 0), retracted 0,
    -- readyShort 0; heldReady the Hunter rows' cost-crossing class (the floor a few units under the truth, gap BT),
    -- not traced per tick; agreement .993 or better each set (Survival Melee .993). Re-measured after the seeded regen
    -- phase (L667, cause harness), seeds 1-20 / 21-40 / 41-60 flicker 0 each, retracted 0, readyShort 0; floors the
    -- worst of the two measurements (first, then after L667)
    -- heldReady 128 -> 132 (re-pin e5a9cd2a2d -> e4ef929e54: wowsims's hawk rotation, turret_hawk.apl.siml: Summon Hawk
    -- twice, then Arcane Shot, each 189 mana, Sniper Shot gone; seeds 1-20 / 21-40 / 41-60 heldReady 130 / 132 / 104,
    -- flicker 0 / 0 / 0, retracted 0, readyShort 0, agreement .994 / .995 / .997, refused [] (no on-cooldown Summon Hawk
    -- since its 5.4 s after an Arcane Shot). NOT traced per tick: the lines' wait counters put the held ticks on the new
    -- list's summon_hawk 61 / 60 / 54 and arcane_shot 26 / 20 / 25 (class "unknown"; the old list pressed neither), with
    -- est - truth at disagreements +19 / +34 / +33 (the opposite sign to the other Hunter rows), so the mechanism is
    -- open; the move rides the hawk rotation): the worst set
    -- heldReady 132 -> 237 (re-pin e5a9cd2a2d -> e4ef929e54, repin-hunter-09 fix round 1: the world's pool and regen
    -- from its log, 3330 mana, casting 21.15 = 12.40 mp5 + Bestial Discipline's half of 17.50 spirit (was 5000 and 7.94
    -- / 7.94), and The Beast Within in the world, every cost x0.5 for 18 s after Bestial Wrath (owner L1105); seeds
    -- 1-20 / 21-40 / 41-60 heldReady 226 / 236 / 237, flicker 0, retracted 0, readyShort 0, agreement .997 each).
    -- Traced per tick (seeds 1-60, this tip and d17b7d45e): the near-cost edge, the pool dry at the 189 cost (94.5 under
    -- The Beast Within) with our est 2-3 mana under truth, our wait 0.07-0.42 s, the oracle's 0 (summon_hawk 146 / 150 /
    -- 150, arcane_shot 69 / 73 / 74); the smaller pool puts more ticks at the edge (d17b7d45e: arcane_shot 110-118 of
    -- 118-125). The +19..+34 est - truth above was the world charging full price inside the window the belief halved.
    -- rapid_fire 11 / 13 / 13: Rapid Fire behind an Aimed Shot whose 310 is paid at the cast's end waits from the
    -- belief's floor at a fight-opening pool no read has pinned (t 8.6: lo 381.9, (100 - (lo - 310)) / 21.15 = 1.33
    -- s; the oracle's exact 430.6 covers both; central, repin-hunter-09-3): the worst set
    -- re-pin e4ef929e54 -> ab0f00e4fc (Hunter lane; seeds 1-20 / 21-40 / 41-60, retracted 0, readyShort 0 each, flicker 0
    -- but Survival's; the worst set of the three): the worlds take the new logs' pools and regen (turret builds 3750 mana
    -- and 15.40 mp5, was 3330 and 12.40: the builds' mana consumables and one gear slot; Survival Melee 3915 and 12.00,
    -- was 3270 and 12.40; Survival 3975, was 3555), Survival Melee's off hand 1.3 s and bow 2.4 s; then (fix round) the
    -- worlds' Hunter trainer-taught as wowsims's (hunter_world.lua BOOK: Serpent Sting rank 8's 230, was rank 9's 250),
    -- which re-times every pool. BM Turret 237 -> 249 (234 / 235 / 249), flicker 0 (the lane's pre-fix 0.017 a set, seed
    -- 13's aimed_shot -> arcane_shot -> aimed_shot at 9.0 s, traced: a 0.14 s Aimed-mana / Arcane-cooldown tie under the
    -- belief's lo 4 mana short; gone on the trainer-rank pool), Marksmanship Turret 213 -> 218 (218 / 218 / 211), Survival
    -- Turret 236 -> 279 (246 / 270 / 279), Survival Melee 361 -> 290 (280 / 285 / 290); Survival holds (flicker .017 /
    -- .033 / .067, oracle .133 / .200 / .283, heldReady 92 / 93 / 71, under 0.11 and 112). The held ticks, classified per
    -- tick (fix round, the worst sets): BM 41-60, 248 of 249 at truth within 5 mana of the cost, 247 shown under 0.3 s
    -- late (summon_hawk 170, arcane_shot 66, serpent_sting 9, aimed_shot 3, hunters_mark 1): the near-cost edge (the
    -- secret pool's lower bound a few mana under the truth at the crossing); Survival Turret 41-60, 263 of 279 the same
    -- edge (arcane_shot 258, hunters_mark 5), 16 rapid_fire at truth 60+ over the cost, 12 of them 3 s+ late: the unpinned
    -- fight-opening floor (repin-hunter-09-3, below)
    -- harness-timing (L1281 a / L1376 B, L1383; cause harness: a poll owns the world's events due within a float step of it, f3ad60903; seeds 1-20 / 21-40 / 41-60 flicker
    -- 0 / 0 / 0.0166, heldReady 234 / 235 / 249): flicker 0 -> 0.02, one flip in the set. First divergence seed 41
    -- t 156.00: our Auto Shot (75) and its hit at 156.0000000000000x, now at that poll; seed 53, re-timed, shows
    -- summon_hawk > aimed_shot > summon_hawk at 26.20 (aimed_shot 4.15 vs Summon Hawk 4.60 s out, a near-tie)
    -- loOver 302 (L1504 gate, baseline 2026-11-20, 1b824d9fc: 302 / 103 / 2): untraced -> per-cell follow-up lane
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): flicker 0.02
    -- -> 0, heldReady 249 -> 234, loOver 302 -> 272
    -- FLOOR-1 part 3 (FABLE-FOR-OWNER item 1): loOver 272 -> 262, the reading; the fall landed at stage 24 (RP-SMALL's world
    -- refresh d69c3586d; all 262 polls are seed 1; lo over 272 / regE 24.150 at s1-s23, 262 / 23.750 from s24); cause stays
    -- untraced (the shape is the shelved regen-step fix's class, L2124)
    -- hun-110 (L2234, re-pin 09ff1b358c; seeds 1-20 default LuaJIT on 5e924e86a, Mac 49073429281; HUN-E per-tick
    -- class probe): heldReady 259 -> 301, the near-cost edge class (298 of 301 at truth within 5 mana of the cost, shown
    -- under 0.3 s late; the base's 259 of 259 the same) moved onto the 09ff list's rank lines (aimed_shot_rank1 98,
    -- serpent_sting_rank4 92; summon_hawk 166 -> 69, arcane_shot 76 -> 31); the flip d3a6dc6c6 read 325, The Beast
    -- Within's removal and the loop world's rank keys (5e924e86a) 301; the other 3 are rapid_fire (seeds 5 / 8 / 11,
    -- 0.96-1.56 s at truth 100.9-102.2 against its 100; their times not read). Flicker read 0.02, one flip: seed 12
    -- t 182.8 aimed_shot_rank1 > summon_hawk > aimed_shot_rank1 after our Aimed Shot R1 press (182.738, -75, the
    -- world's truth 59.1 until its next 0.1 s step): the poll holds a 60-mana short answer older than that step (lo =
    -- est = hi = 59.99, truth 62.27), Aimed Shot R1's mana wait reads 6.1 s past Summon Hawk's cooldown 5.56 for one
    -- tick; the return (tick 901) is the poll at the world's stop, after combat ended (HUN-H, below), not a stale answer
    -- hun-110 HUN-H / HUN-I (L2234; seeds 1-20 default LuaJIT on e2ed6e96c, Mac 49154103932 at eca0d6a86; A/B with
    -- the 8d9ba58ef tree: flicker 0.02 / held 301 there, 0.03 / 306 at the integ merge d8ba553eb alone): flicker reads
    -- 0.03 (two flips / 60.07 min = 0.033), left red for the CORE lane (L2264, harness stop poll); the floor stays 0
    -- (controller, L2264: no part of the reading rests on a pack or belief cause). Both flips (seed 12, and seed 20,
    -- seed 12's shape re-timed by the merge: Summon Hawk first at tick 900 after our Aimed Shot R1 lands, in ours and
    -- the oracle alike) return at tick 901, the poll at the world's stop (183.0): combat is over in both instances
    -- (time 0, the sequence line's time>0 false), so the return is no jitter. Scratch A/B not counting that poll
    -- (loop.lua inCombat also t < stopAt): flicker 0.00, held 305. heldReady 301 -> 305: the near-cost edge class
    -- (truth within 5 mana of the cost), counted without the stop poll; the 306th tick the gate reads is one held
    -- aimed_shot_rank1 at that stop poll, left red with the flicker for the CORE lane. Held per key against 8d9ba58ef,
    -- every tick the edge class: serpent_sting_rank4 92 -> 99, aimed_shot_rank1 98 (99 with the stop poll), summon_hawk
    -- 69 -> 68, arcane_shot 31, hunters_mark 8 -> 5, rapid_fire 3 -> 4
    -- core-110 fix 1 (L2264, 6123668a5: the poll at the world's stop is out of combat): flicker 0.03 -> 0.00 and held
    -- 306 -> 305 (seeds 1-20 default LuaJIT at the core-110 fix-3 head), so both floors hold as set (flicker 0, held 305).
    -- Flicker floor history: 0.02 (batch 5 one rule) -> 0 (batch 5 reading) -> 0.04 (HUN-H 7a0a66313, a stop-poll
    -- count, reversed by ruling) -> 0 (HUN-I) -> green at 0 with the stop-poll fix
    -- FLOORS 1.1.1 (L2290, 1.1.0 Fable review Important 5): loOver 262 -> 181, the reading (Mac default 49310955831 LuaJIT
    -- on e941a9a0e, the power rows bit-identical on PUC 49363602331 at 7822077d1), margin 0: the loop is seeded and both
    -- VMs read the same rows; shipped and bands read 0. Cause stays untraced
    ["Beast Mastery Turret"] = {
        loOver = 181,
        flicker = 0,
        retracted = 0,
        heldReady = 305,
        cause = { loOver = "untraced", heldReady = "hun-110@5e924e86a + hun-110@d8ba553eb" },
    }, -- heldReady 234 -> 259 (re-pin a4bb3482df, lane rp-small, seeds 1-20, LuaJIT): the world's pool 3750 -> 3765 and
    -- casting regen 15.4 -> 15.0 mp5 part from the new log (A/B: the old world on the new log reads exactly 234). 125 / 128 / 118; after L667 121 / 111 / 127
    -- Marksmanship Turret, 0.8.5 close (ledger L1132, measured on integ/0.8.5-w2 fa22dc2ad; seeds 1-20 / 21-40 / 41-60
    -- heldReady 132 / 115 / 108, flicker 0 / 0 / 0, retracted 0 / 0 / 0, readyShort 0 / 0 / 0): heldReady 118 -> 132
    -- (the worst set). Cause harness: ladder-usable-085 cc02f47e5's between-fight rest window (fights start at the true
    -- mana, re-timed; the same cause as Balance, L1118; bisected 113 at its parent -> 132); the Hunter cost-crossing
    -- class, seeds 1-20 held ticks arcane_shot 100 -> 118, rapid_fire 4 -> 8, hunters_mark 9 -> 6, +1..+4 a fight
    -- heldReady 132 -> 213 (re-pin e5a9cd2a2d -> e4ef929e54, repin-hunter-09 fix round 1: the world's pool and regen
    -- from its log, 3330 mana, 12.40 mp5 + 17.50 spirit, Rapid Recuperation's 50% share while casting for 15 s after
    -- each Serpent Sting (was 5000 and spirit 15.88, no mp5); seeds 1-20 / 21-40 / 41-60 heldReady 201 / 204 / 213,
    -- flicker 0, retracted 0, readyShort 0, agreement .998 / .999 / .995). Traced per tick (seeds 1-20): the near-cost
    -- edge, arcane_shot 199 at mana 166-169 against its 166.32 (our est a few mana under truth, the oracle's wait 0),
    -- hunters_mark 2; the smaller pool sits at the edge more often: the worst set
    -- harness-timing (L1281 a / L1376 B, L1383; cause harness: a poll owns the world's events due within a float step of it, f3ad60903; seeds 1-20 / 21-40 / 41-60 flicker
    -- 0 / 0 / 0.0166, heldReady 211 / 218 / 211): flicker 0 -> 0.02, one flip in the set. First divergence seed 41
    -- t 179.40: our Auto Shot (75) and its hit at 179.4000000000002, now at that poll; seed 43, re-timed, shows arcane_shot >
    -- rapid_fire > arcane_shot at 182.80, the poll after an Arcane Shot press
    -- loOver 196 (L1504 gate, baseline 2026-11-20, 1b824d9fc: 0 / 196 / 0): untraced -> per-cell follow-up lane
    -- jitter rule L1762 round 2 (the gated flicker takes the facts; seeds 1-20 / 21-40 / 41-60 on 46b3ac9b1:
    -- flicker 0 / 0 / 0, press-only 0 / 0 / 0.02; excused press 1): flicker 0.02 -> 0, cause "jitter rule L1762:
    -- press justified"
    -- jitter rule L1791 (a return needs its own fact; seeds 1-20 / 21-40 / 41-60 on e8e94d5c9: flicker 0 / 0 / 0.02,
    -- press-only 0 / 0 / 0.02; the newly counted return traced: seed 43 t 182.6 arcane_shot > rapid_fire on our press >
    -- arcane_shot with only the auto shot's cast (no fact)): flicker 0 -> 0.03 (the measured worst + 0.01), cause
    -- "jitter rule L1791: a return needs its own fact"
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): flicker 0.03
    -- -> 0; loOver 196 not tightened (controller ruling): default 0, but bands / shipped read 15 vs forever's 14 (seed 2,
    -- one poll), untraced and ledgered
    -- FLOOR-1 (seeds 1-20 on floor-1b 750b09c04, the reading; L1814): loOver 196 -> 0 (L1889 item 7, HAR-1a row 3c: all three arms
    -- read 0, the arms' 15 gone), heldReady 218 -> 199 (L1799, HAR-1b: 199 in every arm; the shipped row dropped)
    -- hun-110 (L2234, re-pin 09ff1b358c; seeds 1-20 default LuaJIT on 5e924e86a, Mac 49073429281; HUN-E per-tick
    -- class probe): heldReady 199 -> 234, the near-cost edge class (234 of 234 at truth within 5 mana of the cost, 233
    -- shown under 0.3 s late; the base's 199 the same, all arcane_shot) spread over the 09ff list's rank lines
    -- (arcane_shot 112, aimed_shot_rank1 75, serpent_sting_rank4 44, hunters_mark 3)
    -- CORE-REGEN-LOOPS (seeds 1-20 local LuaJIT on 2bce91957; the commit before it 0): flicker 0 -> 0.02 (oracle 0.05),
    -- exposed: 2bce91957 publishes a late yes's floor at the cost, not an ulp under it, so seed 5 t 174.6 presses
    -- arcane_shot a poll sooner (lo = 160.65, its cost) and the later fights re-time; seed 11 t 119.8 hunters_mark >
    -- serpent_sting_rank4 > hunters_mark is the oracle's own flip at the same poll (the truth 152.1 -> 94.6 there)
    ["Marksmanship Turret"] = {
        loOver = 0,
        flicker = 0.02,
        retracted = 0,
        heldReady = 234,
        cause = { flicker = "core-regen-loops@2bce91957", heldReady = "hun-110@5e924e86a" },
    }, -- heldReady 101 / 116 / 104; after L667 118 / 102 / 101 (116 -> 118, cause harness)
    -- heldReady 117 -> 236 (re-pin e5a9cd2a2d -> e4ef929e54, repin-hunter-09 fix round 1: the world's pool and regen
    -- from its log, 3330 mana, 12.40 mp5 + 17.50 spirit, Resourcefulness's 50% share while casting (was 5000 and
    -- spirit 15.88, no mp5); seeds 1-20 / 21-40 / 41-60 heldReady 210 / 236 / 186, flicker 0, retracted 0, readyShort
    -- 0, agreement .997 / .999 / .997). Traced per tick (seeds 1-20): the near-cost edge, arcane_shot 194 at mana
    -- 189-192 against its 189, hunters_mark 2; rapid_fire 14 = 11 + 1 + 2: 11 are Rapid Fire behind an Aimed Shot whose
    -- 310 is paid at the cast's end, waiting from the belief's floor at a fight-opening pool no read has pinned (t 8.6:
    -- lo 352.2, (100 - (lo - 310)) / 12.40 = 4.67 s; the oracle's exact 513.3 covers both; central, repin-hunter-09-3);
    -- 1 is untraced (fight 15 at t 8.80, 3.23 s at truth 101; plausibly the same unpinned floor, not shown); 2 are near-cost edge
    -- ticks (0.09 s, 0.07 s): the worst set
    -- harness-timing (L1281 a / L1376 B, L1383; cause harness: a poll owns the world's events due within a float step of it, f3ad60903; seeds 1-20 / 21-40 / 41-60 heldReady
    -- 224 / 260 / 248): heldReady 279 -> 260 (the fights re-timed by the tie)
    -- loOver 164 (L1504 gate, baseline 2026-11-20, 1b824d9fc: 164 / 0 / 1): untraced -> per-cell follow-up lane
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): heldReady 260
    -- -> 224
    -- hun-110 (L2234, seeds 1-20 default LuaJIT on 5e924e86a, Mac 49073429281): loOver 164 -> 168, seed 1's 164 as
    -- before; the part named (HUN-E apply trace): seed 11 t 105.6 (1 poll) and seed 20 t 97.0-97.4 (3), each the five-
    -- second rule ending between two of the world's 0.1 s steps (the belief at its continuous end, the world's step at
    -- the in-rule rate: L2124's class) on fights the 09ff lists re-time
    ["Survival Turret"] = {
        loOver = 168,
        flicker = 0,
        retracted = 0,
        heldReady = 222,
        cause = { loOver = "untraced", heldReady = "L1814 + rp-small@b74a966b9" },
    }, -- FLOOR-1 part 3 (FABLE-FOR-OWNER item 1): heldReady 224 -> 222, the reading; the fall landed at stage 24, proven per lane (lane small's tip b74a966b9 reads 222; the s23 and the other lane tips 224). heldReady 115 / 117 / 106; after L667 104 / 103 / 105
    -- heldReady 183 -> 361 (re-pin e5a9cd2a2d -> e4ef929e54, repin-hunter-09 fix round 1: the world's pool and regen
    -- from its log, 3270 mana, 12.40 mp5 + 16.75 spirit (was 5000 and spirit 15.88, no mp5); seeds 1-20 / 21-40 /
    -- 41-60 heldReady 346 / 342 / 361, flicker 0 (oracle 0.13 / 0 / 0.02), retracted 0, readyShort 0, agreement .992 /
    -- .995 / .996). Traced per tick (seeds 1-20): the near-cost edge, wing_clip 301 at mana 80-83 against its 80,
    -- mongoose_bite 37, hunters_mark 8 (cooldowns and Hunter's Mark equal in ours, the oracle and the world): the worst
    -- set
    -- harness-timing (L1281 a / L1376 B, L1383; cause harness: a poll owns the world's events due within a float step of it, f3ad60903; seeds 1-20 / 21-40 / 41-60 heldReady
    -- 272 / 295 / 290): heldReady 290 -> 295. First divergence seed 22 t 110.00: a swing at 110.0000000000000x is
    -- the poll's; fights 26-40 re-time (per fight -2 to +5)
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): heldReady 295
    -- -> 273; held 272 on forever: untraced (stage 1, already at e59706ac9)
    ["Survival Melee"] = { flicker = 0, retracted = 0, heldReady = 285, cause = { heldReady = "rp-small@d69c3586d" } }, -- 273 -> 285 (re-pin a4bb3482df, lane rp-small, seeds 1-20, LuaJIT): the world's pool 3915 -> 3690 from the new log (A/B: the old world reads exactly 273); -- heldReady 166 / 183 / 177; after L667 173 / 169 / 174
    -- 0.1 -> 0.9 (Task 7; seeds 1-20 / 21-40 / 41-60: 0.47 / 0.88 / 0.77, was 0.04 / 0 / 0.02; oracle 0.66 / 1.23 / 1.01):
    -- wowsims's logged regen (Ret 8.25/s casting) runs the world at an empty mana pool; the oracle's flicker rose too; our
    -- extra disagreement is gap AB (lo = 0 at an empty pool vs truth ~16: Judgement vs Holy Strike); controller ruling
    -- 2026-10-30 while the owner was away
    -- 0.9 -> 0.6 (gap CE, the facade's whole-number read gone; oracle 0 / 0.29 / 0)
    -- 0.6 -> 0.5 (decision 63's rule, gap CE, the capped read follows the fold)
    -- readyShort 1: judgement at wait 0.04 with lo 0.04 under truth, no short answer yet, the oracle showing the same wait
    -- 0.5 -> 1.2, flickerK 1.0 (this label only; re-pin e2842f0a78, Task 17, ruling R60; seeds 1-20: 1.13, oracle 0.21,
    -- gap 0.92): the Unsealed Wrath APL guards Judgement and Holy Strike 0.1 s each side of a main-hand swing; a ready
    -- time in the guard's pre-swing half is rechecked only at swing + 0.01 s (the engine's swing-clock recheck,
    -- Engine/Sim/Scripts.lua), where the other half is false, so the line drops for one tick. Our floor-paced mana wait
    -- (gap BT) slides the ready time through that half far more often than the oracle's. Probe (both rechecks, swing +
    -- 0.01 and + 0.11, lane-ret-wrap-recheck-experiment.patch): flips 59 -> 4, oracle 11 -> 1. Re-floor after R61.
    -- 1.2 -> 0.1, flickerK dropped (R61, the swing-clock `<`/`<=` guard rechecked at its window end, central-swing-recheck
    -- 6bf4474f6 + 7a8972d4c; seeds 1-20 / 21-40 / 41-60: 0.04 / 0.04 / 0.04, oracle 0.04 / 0.00 / 0.11; agreement 0.999 / 0.999 /
    -- 0.996); heldReady 271 -> 241 (230 / 241 / 227); readyShort 1 (1 / 0 / 0)
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 98 / 99 / 100):
    -- flicker 0.1 -> 0 (S, steady icons on by default); readyShort 1 -> 0 (C1, a resource wait inside READY reads 0.06)
    -- regen phase lane, cause harness: seeded random regen phase per fight (ledger L667) (R6; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.00 / 0.00 / 0.02, retracted 0.00 / 0.00 / 0.00, readyShort 0 / 0 / 0, heldReady 92 / 87 / 72):
    -- flicker 0 -> 0.02, heldReady 241 -> 92
    -- re-pin e5a9cd2a2d -> e4ef929e54 (R6; seeds 1-20 / 21-40 / 41-60 flicker 0.00 / 0.02 / 0.00, retracted 0 / 0 / 0,
    -- readyShort 0 / 0 / 0, heldReady 159 / 177 / 155, agreement .997 / .991 / .987): heldReady 92 -> 177 (the worst
    -- set) in two steps, both the cost-edge lag (every held tick has the truth over the cost, lo about 2 mana under it).
    -- CN22 re-times it by Judgement 90 -> 91 (96 / 97 / 101, ledger L1210); the new log's regen (its gear lost the
    -- Soulforge pieces: 17.0 a second outside the rule, 5.1 casting, was 21.9 / 8.25) keeps the world mana-dry longer
    -- (idle 0.81 -> 0.855), so more crossings, each waited out slower (seeds 21-40 held ticks 97 -> 177, mean wait 0.124 ->
    -- 0.177 s, mean truth - lo 2.23 -> 2.05). Unsealed Wrath's 0.1 s proc cooldown is inert here (reverted: 177, the same)
    -- integ/0.10.1 re-floor, worst of three (R6; seeds 1-20 / 21-40 / 41-60 on 8e31c1cb7: flicker 0 / 0 / 0, retracted
    -- 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 155 / 151 / 140): flicker 0.02 -> 0, heldReady 177 -> 155
    -- re-pin a4bb3482df (RP-PAL; seeds 1-20 local LuaJIT default, the Mac's arms re-measure): heldReady 155 -> 200, loOver
    -- 0 -> 25. The flip alone (the new pack, the world at ecadc2927): heldReady 178, loOver 0. The world's a4bb build
    -- (no Reverence, its regen 32.52 / 14.40 a second, was 11.9 / 5.1: the true rate near three times the old one) moves
    -- 178 -> 200 and brings the lo over the truth: in the five-second rule the lo's regen runs about 0.8% over the true
    -- casting rate (2.905 vs 2.880 a poll), 0.07-0.16 over the truth for a few polls. Untraced to its source: inside
    -- the rule with no Reverence (kit share 0) the spirit part does not run, so not L1975's spirit branch; suspected:
    -- the mp5 part's floor over its own truth (Resources.lua ema()'s invariant, its header). The kit seeds do not
    -- matter: the old seeds measure the same 200 / 25
    -- WORLD-2 (L2173; seeds 1-20 local LuaJIT, default / shipped / bands): the world pays its log's 32.52 outside the
    -- rule (18.12 spirit + 14.40 casting, was 32.52 + 14.40 = 46.92) and the seed the same: heldReady 200 -> 152, loOver
    -- 25 -> 0 (agreement .975 -> .990, hi under 14.8% -> 15.7%); shipped / bands heldReady 84 -> 75
    -- ROUND-FIX (re-pin f93a490633's list and gear; Mac 51889603160 on 874f5e737, seeds 1-20): heldReady 152 -> 38, the
    -- default arm's reading (shipped and bands 10)
    ["Retribution"] = {
        flicker = 0,
        retracted = 0,
        readyShort = 0,
        heldReady = 38,
        cause = { heldReady = "repin-135-paladin@874f5e737" },
    }, -- 0.04 / 0.04 / 0.04, 0 (oracle 0.04 / 0.00 / 0.11)
    -- 0.5 -> 0.8 (Task 7; seeds 1-20 / 21-40 / 41-60: 0.54 / 0.71 / 0.49, was 0.45 / 0.03 / 0.68; oracle 0.59 / 1.81 / 1.73):
    -- wowsims's logged regen (Prot 0 casting) runs the world at an empty mana pool; the oracle's flicker rose to 0.59-1.81;
    -- our extra disagreement is gap AB (lo = 0 at an empty pool vs truth ~16: Judgement vs Holy Strike, agreement .99 ->
    -- .91); controller ruling 2026-10-30 while the owner was away. Supersedes the 2026-10-29 owner ruling (seed chaos at
    -- 41-60 after Task 4a, floor kept): that note's near-tie wobble is gap AB too; steady icons (experimental) is the
    -- player's remedy.
    -- 0.8 -> 0.2 (gap CE, the facade's whole-number read gone): most of the flicker the two notes above blame on gap AB
    -- was that read; gap AB's agreement cost stands
    -- heldReady 252 -> 326 (seeds 1-20; 243 with Paladin.lua and paladin_world as of its parent): Swift Judgement as a
    -- second Judgement on its own 60 s cooldown (hotfix 113554, 66573cf37)
    -- re-pin e2842f0a78 (Task 12; the world's Protection takes the preset's Shieldsworn, R28: Holy Strike every 6 s):
    -- agreement 0.916 / 0.897 / 0.901 -> 1.000 / 1.000 / 1.000 (gap AB's Judgement vs Holy Strike near-tie gone with the
    -- cadence); flicker 0.2 -> 0.1 (0.02 / 0.02 / 0.02, oracle 0.00 / 0.05 / 0.03); heldReady 326 -> 296 (296 / 284 /
    -- 293, was 326 / 285 / 310)
    -- heldReady 296 -> 289 (R31, Holy Shield rank 3 costs 195, not 240: 253 / 289 / 275); agreement 1.000 / 1.000 /
    -- 1.000 -> 0.981 / 1.000 / 0.986, top judgement -> holy_strike: lo 60-83 with hi 110-133 at Judgement's 90, truth
    -- 90-115 before the press, casting regen 0; gap AB family at a 50-wide band (R39)
    -- heldReady 289 -> 296 (Holy Shield rank 4, 1239570 at 240 mana from level 60: the owner's in-game tooltips
    -- 2026-11-06; the world's level-60 Protection casts it, R31's 195 rank 3 is no longer its top rank): 296 / 284 /
    -- 293, R31's pre-change values at the same price; agreement 1.000 / 1.000 / 1.000; flicker 0.02 / 0.02 / 0.02
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 118 / 88 / 80):
    -- flicker 0.1 -> 0 (S, steady icons on by default)
    -- regen phase lane, cause harness: seeded random regen phase per fight (ledger L667) (R6; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.00 / 0.00 / 0.00, retracted 0.00 / 0.00 / 0.00, readyShort 0 / 0 / 0, heldReady 287 / 265 / 233):
    -- heldReady 296 -> 287
    -- re-pin e5a9cd2a2d -> e4ef929e54 (R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, retracted 0 / 0 / 0, readyShort
    -- 0 / 0 / 0, heldReady 186 / 177 / 198, agreement 1.000 / 1.000 / 1.000): heldReady 287 -> 198 (the worst set). 178 /
    -- 183 / 153 with the flip and CN22 alone; the rest is the new log's regen (16.5 outside the rule, was 17.38: kit seed
    -- and world), the only later change Protection runs (no Twist of Light: Unsealed Wrath's cooldown never runs)
    -- Re-measured after the review fixes (Protection keeps its own 16.5 / 0 seed with the Holy Shock seed gated on
    -- Retribution; mana-09 e2d7b1187 merged): 186 / 177 / 198, flicker 0, retracted 0, readyShort 0: unchanged
    -- harness-timing (L1281 a / L1376 B, L1383; cause harness: a poll owns the world's events due within a float step of it, f3ad60903; seeds 1-20 / 21-40 / 41-60 heldReady
    -- 200 / 177 / 198, flicker 0): heldReady 198 -> 200. First divergence: seed 5's last mob swing and the fight's kill
    -- event at 174.0000000000000x now fall at the 174.00 poll, so the fight ends a poll earlier (its in-combat ticks ran
    -- on to 175.2 before) and fight 6 starts on another pool (33.1 -> 16.6); fights 7-20 re-time
    ["Protection"] = { flicker = 0, retracted = 0, heldReady = 182, cause = { heldReady = "L1376 + L1828 + L2125" } }, -- FLOOR-1 part 3 (FABLE-FOR-OWNER item 1): 200 -> 175 at stage 3 (RES-1, L1828), 175 -> 182 is L2125 (FLOOR-1's A/B); -- 0.02 / 0.02 / 0.02, 0 (oracle 0.38 / 0.00 / 0.00)
    -- new pack 2026-11-12 (R6 first measurement; seeds 1-20 / 21-40 / 41-60 flicker 0.00 / 0.00 / 0.00 (oracle 0 / 0 /
    -- 0.08), retracted 0, readyShort 0 / 0 / 0, heldReady 65 / 70 / 94, agreement .998 / .999 / .997): flicker 0.01 (the
    -- measured worst + 0.01: the line rounds to two decimals), heldReady 94 (the worst set)
    -- regen phase lane, cause harness: seeded random regen phase per fight (ledger L667) (R6; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.06 / 0.00 / 0.00 (oracle 0 / 0 / 0), retracted 0.00 / 0.00 / 0.00, readyShort 0 / 0 / 0,
    -- heldReady 53 / 80 / 67, agreement .994 / .994 / .999): flicker 0.01 -> 0.07 (a rise: our flips, the oracle's 0),
    -- heldReady 94 -> 80. Traced (2 flips, seeds 1-20; none in 21-40, 41-60): gap AB's class, a mana wait against a
    -- cooldown countdown at a near-tie, one regen tick from the cost. Fight 3 t 96.4: Judgement (off cooldown, its
    -- mana short until the regen tick at 96.8; truth 80.0) -> Holy Strike (0.2 s cooldown left) for one poll; fight 6 t 21.8: Exorcism (mana
    -- wait) <-> Judgement (0.4 s left). The seeded regen phase moved where the ticks fall against the costs. Core, not
    -- the pack (wowsims's own order; no pack line reads the tie)
    -- cov-hunter-paladin (controller-approved re-floor; seeds 1-20 / 21-40 / 41-60 heldReady 94 / 96 / 104, agreement
    -- .980 / .983 / .987, flicker 0.00 / 0.00 / 0.00, retracted 0 / 0 / 0, readyShort 0 / 0 / 0): heldReady 80 -> 110 (the
    -- worst set + 6). Cause: Purifying Power's game-true Exorcism cadence (2/2: 15 -> 10.05 s, pin 429144) exposes gap
    -- AB, a mana wait racing a cooldown or seal countdown with the belief 0-5 mana under truth (judgement -> holy_strike,
    -- exorcism -> seal_of_righteousness / holy_strike / judgement). Traced (now-state, seeds 1-6 and 41-60): the belief's
    -- cooldowns and seal timers match the oracle in all 307 confused ticks; only mana differs. Flicker floor unchanged
    -- re-pin e5a9cd2a2d -> e4ef929e54 (R6; seeds 1-20 / 21-40 / 41-60 flicker 0.00 / 0.00 / 0.00 (oracle 0 / 0.25 / 0),
    -- retracted 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 93 / 93 / 81, agreement .994 / .997 / .997): flicker 0.07 ->
    -- 0.01 (the measured worst + 0.01), heldReady 110 -> 93 (the worst set). 66 / 68 / 73 with the flip and CN22 alone;
    -- the rest is the world's regen from the new log, 17.59 / 7.54 (was 18.37 / 7.88). Traced, seeds 1-20: with that
    -- world reverted 66, A's line exactly; with the kit seed reverted 93, the same line (the out-of-combat read replaces
    -- a seed that differs from it); the held ticks are the cost-edge lag (truth over the cost, lo 1.6-3.1 under):
    -- holy_strike 6 -> 22, seal_of_righteousness 14 -> 32. Then the build's own seed (17.59 / 7.54, its log): 77 / 93 /
    -- 93, flicker 0 / 0 / 0, agreement .998 / .997 / .998, the worst set unchanged. Traced (fight 1, tick by tick): a seed
    -- equal to the game's rate makes the out-of-combat read no news (Sources/Power.lua skips a read equal to the
    -- belief's), so the declared spread band stays (lo 2-13 under est from the first tick) where a differing seed's read
    -- collapsed it; the seed moves which crossings hold, not the class. The regen-read band fix (89d1613b5, L1341: an
    -- equal read narrows a still-open band) and mana-09 e2d7b1187 merged: 93 / 93 / 81 (L1342), the floor holds
    -- integ/0.10.1 re-floor, worst of three (R6; seeds 1-20 / 21-40 / 41-60 on 8e31c1cb7: flicker 0 / 0 / 0, retracted
    -- 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 85 / 93 / 81): flicker 0.01 -> 0
    -- loOver 5 (L1504 gate, baseline 2026-11-20, 1b824d9fc: 5 / 3 / 0): untraced -> per-cell follow-up lane
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): heldReady 93
    -- -> 89, loOver 5 -> 0; held 85 on forever. Likely cause (inferred for this arm, traced on bands by integ5 tracer
    -- C: 60 -> 86): priest-cost-rounding 3e0023f5c prices Judgement 82 -> 81.9, which re-times the mana-floor fights
    -- cooldown-on-event (L2012; seeds 1-20 / 21-40 / 41-60 on dc0c77fa0, default 75 / 88 / 75, shipped 68 / 70 / 67):
    -- heldReady 89 -> 88. The world holds Divine Favor until its aura is spent (no second press at 120 s with the
    -- first still up), so the boot's later fights start at other mana and re-time
    -- re-pin a4bb3482df (RP-PAL; seeds 1-20 local LuaJIT default): heldReady 88 -> 47 kept at 88 (a fall), loOver 0 -> 4.
    -- The flip alone: heldReady 86, loOver 0; the world's a4bb build (Seal of Command, a 3.6 s two-hander, 4097 mana,
    -- regen 32.52 / 19.84, was 17.59 / 7.54) moves both: 4 polls of lo 0.1-0.3 over the truth outside the rule
    -- (untraced; suspected: the floor-rate lanes' L1975 spirit branch, Reverence's share outside the rule, not
    -- confirmed); the old kit seeds measure the same. The oracle's flicker 0.00 -> 4.17/min (ours 0,
    -- steady icons): its top pairs exorcism / seal_of_command both ways (81 / 69), wowsims's seal-refresh variable (Seal
    -- of Command at 10 s left while Consecration, Holy Shock and Holy Strike cool a GCD or more) against Exorcism's
    -- line; read from the line's top pairs only
    -- WORLD-2 (L2173; seeds 1-20 local LuaJIT): the world pays its log's 32.52 outside the rule (12.68 + 19.84 casting,
    -- was 32.52 + 19.84 = 52.36) and the seed the same: heldReady 47 (floor 88) -> 74, loOver 4 -> 0 (agreement .976 ->
    -- .994, the oracle's flicker 4.17 -> 0.03, hi under 22.3% -> 22.2%); shipped / bands heldReady 51 -> 68, loOver 5 -> 0
    -- heldReady 74 -> 80 re-pin 09ff1b358c (PAL-B, L2234; seeds 1-20 local LuaJIT default, agreement .994 -> .990): Sanctified
    -- Judgement now refunds 60% of the seal's current cost in the class file (f835644ff) and the world (paladin_world.lua),
    -- the game's and 09ff's count, less than a4bb's base x (2 - multiplier): the tighter mana puts more polls at a cost.
    -- Single variable: both back on the old count read .994 / 74 again (scratch). With the class file alone moved the world
    -- still paid the old count and the belief's floor rose over the truth (loOver 28): hence the world's change
    -- ROUND-FIX (re-pin f93a490633's list and gear; Mac 51889603160 on 874f5e737, seeds 1-20): heldReady 80 -> 0, the
    -- default arm's reading (shipped and bands 3: their rows)
    ["Holy Shock"] = { flicker = 0, retracted = 0, readyShort = 0, heldReady = 0 },
    -- new pack (RP-PAL, re-pin a4bb3482df, R6 first measurement; seeds 1-20 local LuaJIT default, the Mac's arms
    -- re-measure): flicker 0 (oracle 0), retracted 0, readyShort 0, heldReady 247, loOver 8 (agreement .978). On the
    -- world before its a4bb regen: heldReady 122, loOver 0 (agreement .877); the loOver is Retribution's shape (lo
    -- 0.06-0.19 over the truth in the five-second rule, no Reverence: suspected the mp5 part's floor, untraced)
    -- WORLD-2 (L2173; seeds 1-20 local LuaJIT): Retribution's world regen fix (32.52 outside, was 46.92): heldReady 247
    -- -> 114, loOver 8 -> 0 (agreement .978 -> .995, hi under 21.4% -> 14.6%); shipped / bands heldReady 43 -> 33
    -- CORE-REGEN-LOOPS (L2349 whole-step mana floor; seeds 1-20 local LuaJIT on 2bce91957, base integ a7ecee450 114,
    -- Mac e11de0005 122): heldReady 114 -> 123. Every head held tick has lo >= the cost (base 95 of 114): consecration
    -- 108 on `mana.pct_lo>=10` and seal_of_fury 15 on `mana.lo>=(seal_of_fury.cost+seal_of_righteousness.cost)`, lo
    -- ~150 under the truth; the floor reaches each APL threshold up to one 0.1 s client step later; per fight -2..+4
    -- (the fights re-time from tick 1)
    -- ROUND-FIX (re-pin f93a490633's list and gear; Mac 51889603160 on 874f5e737, seeds 1-20): heldReady 123 -> 113, the
    -- default arm's reading (shipped and bands 11)
    ["Retribution Seal of Fury"] = {
        flicker = 0,
        retracted = 0,
        readyShort = 0,
        heldReady = 113,
        cause = { heldReady = "repin-135-paladin@874f5e737" },
    },
    -- 0.1 -> 0.2 (Task 4, wowsims's Shaman regen in): estimate pinned at the crossing floor, 3-8 mana low at ~30 mana/s;
    -- a pick ~0.23 s from its cost slips a tick (owner ruling 2026-10-29, fallback of option 2)
    -- 0.2 -> 0.3 (Task 11, Mana Spring Totem's mp5 as its own entry; seeds 1-20 / 21-40 / 41-60: 0.10 / 0.25 / 0.22, was
    -- 0.12 / 0.07 / 0.1996; oracle 0.13 / 0.00 / 0.02): Task 11 re-times Enhancement's fights (the world's starting mana
    -- now truthful to the log) onto Stormstrike / Lightning Shield near-ties where the estimate sits 2-3 mana under truth
    -- at the crossing floor (Task 4's mechanism, gap BT; the swap test shows the Mana Spring entry is not involved); the
    -- one-poll-wider near-cost window (task-4c-wip.patch) fixes it but loosens Protection and Affliction instead;
    -- owner-approved standing named-cause policy, 2026-10-30 (controller ruling (b), task-4c-report.md)
    -- 0.3 -> 0.2 (decision 63's rule, gap CE; most of the Task 11 near-ties above went with the whole-number read)
    -- heldReady 230 -> 256 re-pin e2842f0a78 (lane 15, R6; seeds 1-20: 256, flicker 0.02, retracted 0; 249 at Fire
    -- Nova's DB2 520): the build's own list (Magma Totem 40 s, Windfury Totem, Fire Nova the filler at wowsims's 375,
    -- R57a) and the world's mana from the Skyborne log (6565, 12.8 / 31.25, was 5000 / 4.8 / 28.62)
    -- 0.7 re-pin (R6; seed set 1-20, steady icons on): heldReady 256 -> 152, flicker 0.00 (oracle 0.00), agreement 0.912, the
    -- mana-wait tie named at M.REACT_P90_BY (the held count fell with it)
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 145 / 145 / 147):
    -- flicker 0.2 -> 0 (S, steady icons on by default)
    -- regen phase lane, cause harness: seeded random regen phase per fight (ledger L667) (R6; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.13 / 0.10 / 0.05, retracted 0.00 / 0.00 / 0.00, readyShort 1 / 0 / 0, heldReady 136 / 138 / 126):
    -- flicker 0 -> 0.14, readyShort 0 -> 1, heldReady 152 -> 138
    -- re-measured on 246abf322 (L757 M2): flicker 0.13 / 0.12 / 0.05, heldReady 136 / 138 / 126 (the bar is the worst
    -- set); every flip is a mana wait against Stormstrike's cooldown at the mana crossing: the tick pad, with no tick
    -- seen, jumps between nothing and a whole tick from one poll to the next (Engine/Sim/State.lua tickReach; flicker-085).
    -- With no pad at no tick seen (b97e59df0, ruling L960): flicker 0.02 / 0.03 / 0.08, heldReady 132 / 136 / 129
    -- rest window lane (L987 addendum, L1069), cause harness: the between-fight rest keeps the five-second window
    -- (047aa7e82): fights start at the true mana, so fights are re-timed; same cost/cooldown near-tie class (seeds 1-20
    -- / 21-40 / 41-60 flicker 0.20 / 0.15 / 0.07, retracted 0.00 / 0.00 / 0.00, readyShort 0 / 1 / 0, heldReady 127 /
    -- 128 / 132): flicker 0.14 -> 0.21
    -- 0.21 -> 0.08: FINAL, measured on integ/0.8.5-w2 after the merges (close-085 seeds 1-20 / 21-40 / 41-60 flicker
    -- 0.033 / 0.05 / 0.067): the worst printed (0.07) + 0.01; the lanes' flicker-085 no-tick-pad change settled it
    -- re-pin e5a9cd2a2d -> e4ef929e54 (lane repin-shaman-09, R6; seeds 1-20 / 21-40 / 41-60 flicker 0.00 / 0.02 / 0.00, retracted
    -- 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 146 / 128 / 130, agreement .990 / .992 / .996, react p90 0 / 0 / 0):
    -- flicker 0.08 -> 0.03 (the worst, 0.017, + 0.01), readyShort 1 -> 0, heldReady 138 -> 146 (the worst set). Cause:
    -- Stormstrike 8 s (hotfix push 113722), the world's Windfury Totem strike and the Five Thunders gear's 6250 mana /
    -- 25.75 / 12.0 re-time every fight; the held ticks are the same Flame Shock cost crossing against Stormstrike's
    -- cooldown (top flame_shock -> stormstrike 112 of 18020 ticks; at cost lo-truth -3.4, gap BT). Draw-identical A/B
    -- (the strike's outcome rolled, its row dropped; repin-shaman-09-2; mana-09 merged), one boot per arm as here: flame_shock ->
    -- stormstrike 144 / 128 / 31 with the rows, 79 / 37 / 15 without (agreement .987 / .992 / .995 vs .992 / .994 /
    -- .997; heldReady 153 / 166 / 155 vs - / 179 / 171); on a fresh boot a fight 51 / 47. The traced episodes (seed 19,
    -- fresh boot) are the gap BT tie (belief and truth agree Flame Shock down and Stormstrike's cooldown; lo 5 under the
    -- truth puts Flame Shock's cost 0.08 s past Stormstrike's ready) and no avoid row paid a Flame Shock ticket; not traced:
    -- how the rows raise the count across a boot's fights (swing-ticket payments unlogged)
    -- lane mana-09 merged (8827f860d; CN22 nearest rounding, Stormstrike 121 -> 122; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 /
    -- 0, retracted 0 / 0 / 0, readyShort 0 / 0 / 1, heldReady 153 / 166 / 155, agreement .987 / .992 / .995, react p90 0 / 0 / 0):
    -- heldReady 146 -> 166 (the worst set), readyShort 0 -> 1, flicker 0.03 -> 0.01 (the worst, 0, + 0.01). Cause: CN22 nearest
    -- rounding (Stormstrike 121 -> 122) re-times the gap-BT near tie (flame_shock -> stormstrike, our lower mana bound ~4
    -- under truth; traced seed 1 and seed 19). The one readyShort event (seed 44 t 183.00, traced on the seeds 41-60 boot:
    -- the fight's last tick, Lightning Bolt shown ready at cost 0 with 5 Maelstrom Weapon stacks; belief and world both held
    -- 5 from 182.20 (no lost decrement, no stack or consume at the 183.00 tick, so not gap CT's last-tick shape), and the
    -- press's price (content.resolve in the loop) read no stack: 220 against 58.8 mana, a refusal for cost): the harness
    -- pricing the press, not the belief
    -- react bar 8 -> 3 (owner L1205): the 0.7 mana-wait tie no longer occurs (react p90 0 on all seed sets)
    -- readyShort 1 -> 0 (re-pin batch, L1267): harness-press-price-09 prices the press with the world's current auras
    -- (loop.lua passes the world's us to content.resolve), so seed 44's last-tick Lightning Bolt reads its 5 Maelstrom
    -- Weapon stacks; A/B seeds 41-60 readyShort 1 -> 0, every other cell identical
    -- harness-timing (L1281 a / L1376 B, L1383; cause harness: a poll owns the world's events due within a float step of it, f3ad60903; seeds 1-20 / 21-40 / 41-60 heldReady
    -- 153 / 166 / 169, flicker 0, readyShort 0): heldReady 166 -> 169. First divergence seed 45 t 129.60: the mob's
    -- parried swing and a cooldown reset of ours at 129.6000000000000x are the poll's; fights 46-60 re-time (per fight -5 to +5)
    -- integ/0.10.1 re-floor, worst of three (R6; seeds 1-20 / 21-40 / 41-60 on 8e31c1cb7: flicker 0 / 0 / 0, retracted
    -- 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 153 / 166 / 169): flicker 0.01 -> 0
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): heldReady 169
    -- -> 153
    -- re-pin a4bb3482df (RP-SHA, seeds 1-20 local LuaJIT default, the reading; A/B per commit on one tree: base 2a2dc74b5 and
    -- the pack flip cd7abaff9 both heldReady 153, agreement .987): heldReady 153 -> 134, agreement .987 -> .893 (bar .85)
    -- with the world's a4bb build (8cef245ee: a Dwarf, mana 4690 from 6250, regen 20.38 / 14.0, Blackrock Slicer 4.0 s). The
    -- smaller pool keeps the fights at the Flame Shock / Stormstrike mana crossing (seed 1 t 48-51: hi 5.7 over lo, the
    -- truth inside the band on that window, Flame Shock's cost in it): flame_shock -> stormstrike 137 -> 1909 ticks, the
    -- belief's range at a near-cost wait (the band's width as on base, 3.8 mean); not a lo-above-truth row (loOver 0). Over
    -- all polls the ceiling sits under the truth on about 38% (hi under the truth 6554 -> 6842 of 18020: the known ceiling-rate
    -- class, L1969, folded into L1967); the decisions read lo. Also moved: dps A/B 1.016 / .985 -> .966, waits 0.33 -> 2.48
    -- a minute (oracle 0.05), never-react .007 -> .037
    -- world-1 (L2144; Mac runs on 339cac5c2: default LJ 47131957388, shipped 47132451242, bands 47132945089, PUC
    -- 47133451711; stage 27 47097695842 / 47105947698 / 47112586494 / 47117215004): the world carries Call of Flame 3/3, Flame
    -- Shock 21 s (was 12). Every arm reads heldReady 126, so the arm rows (145: RP-SHA's arm excess, the viewer's facts
    -- re-timing the fights at the same cost crossing) are dropped. Moved: agreement .893 -> .971
    -- (default) / .964 (shipped, bands), never-react .037 -> .005, dps A/B .966 -> .990, flame_shock -> stormstrike 1909 ->
    -- 453 ticks, flame_shock uptime .44 -> .65, waits 2.48 -> 0.95 a minute (oracle 0.00); at cost lo-truth p90 6.8 -> 115.4
    -- (default only): a metric artifact (world-1 review), not a lo-over-truth break. The field is the signed median / p90 of
    -- |lo - truth| against the truth after the press; every gap over 50 (631 -> 637 polls, seeds 1-20 trace) is a press
    -- tick within the pressed spell's cost, unpressed polls over the truth 0, loOver 0 in every fight
    -- re-pin 09ff1b358c (lane sha-110, L2234; local PUC default arm, seeds 1-20 / 21-40 / 41-60: flicker 0 / 0 / 0, retracted
    -- 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 202 / 204 / 194, agreement .964 / .972 / .972): heldReady 126 -> 204, the worst
    -- of three. Traced: the loop world took the build's whole talent table (the log header's, was three entries), so the
    -- shocks cost the log's 247.5 / 225.5 (Shamanistic Focus -45%; the oracle's Earth Shock Cost 247.500 on every cast; the
    -- old world charged 450 / 410). A/B on one tree, new pack + new constants: old three-entry table 118, + Shamanistic
    -- Focus alone 186, whole table 200 (those A/B runs before the Improved Stormstrike roll was wired; wired: 202). The 200 held polls of one seed set all sit 0-7 mana over the pressed spell's cost
    -- with a wait of 0.06-0.14 s (under one regen tick): the same cost crossing as before, at more crossings because the
    -- character now lives nearer its shocks' price; no readyShort, no lo-over-truth. The weapon (3.6 s), 6130 mana and
    -- Improved Stormstrike's 50% rolls, wired, move it by 2 (200 -> 202); on the always-aura world (before the wiring) the A/B
    -- of one constant back at a time read old weapon 197 (the 3.6 s weapon +3) and old mana and regen 260 (6130 mana -60).
    -- then the world's player drinks the log's potions and runes (sha-110 SHA-B, L2234; the log: 13444 at 4.50 / 124.50 s,
    -- 12662 at 31.57 / 152.00, under the APL's mana.pct 75 / 70; local LuaJIT default, seeds 1-20 / 21-40 / 41-60:
    -- heldReady 115 / 124 / 99, flicker 0 / 0 / 0, retracted 0 / 0 / 0, readyShort 0 / 0 / 0, agreement .978 x3;
    -- shipped and bands seeds 1-20 95, under it): heldReady 204 -> 115, the seeds 1-20 reading. The same cost-crossing
    -- class at fewer crossings: the pool spends less time near the shocks' price
    -- core-110 fix 1 (L2264, 6123668a5: the poll at the world's stop is out of combat; Mac default 49218612983 ->
    -- 49218669492, seeds 1-20 LuaJIT, the four viewer arms the same): heldReady 115 -> 114 (the reading)
    -- BANDS-111 (L1967, fe86a211f: no regen pair may hold the first server sync after a five-second rule's end; Mac
    -- LuaJIT default 49694342113 -> 49699046701, seeds 1-20): heldReady 114 -> 130 (agreement .978 -> .981, dps .988 ->
    -- .991, waits .23 -> .20): attributed by the per-commit Mac runs (C1 98f01f26f 49698991429 = 114; fe86a211f
    -- 49699046701 = 130), mechanism not traced per poll. Re-read at 69af4ec35
    -- (such a pair widens the range only, never moves the estimate; Mac default 49712891272, local LuaJIT A/B): 130
    -- with 69af4ec35, 130 with fe86a211f's whole skip, 114 with no sync window: the cause stays fe86a211f
    -- sha-120 (L2339; Mac 9cc0cd78b default LuaJIT 50482116671 / PUC 50482132519 163, shipped 138, bands 138; local LuaJIT on
    -- the integ/1.2.0 merge the same): heldReady 130 -> 163, the near-cost class (L1468 / L1469's Turret precedent), per
    -- poll through the gate's own loop.tally (seeds 1-20): 163 of 163 with lo under the pressed spell's cost and the truth
    -- over it (cost - lo at most 6.1, truth - cost at most 4.1; stormstrike 75, earth_shock 50, flame_shock 35, fire_nova
    -- 3); shipped 133 of 138 the same (7.5 / 4.1), 5 earth_shock at a short answer's cap (the press read CAP_WAIT under
    -- the cost, the truth 4.7-5.2 over it). Cause: the cautious floor near an empty pool. The harness's item carry
    -- (4b7427788) keeps the potion and the rune on the game's 120 s cooldowns through the gaps (base 40 + 40 drinks in
    -- 20 fights, now 35 + 35), so fights 2-20 pull from 916-2340 and run dry more often (base A/B e31cf4c4f: 130)
    -- flicker 0 -> 0.03 (sha-120 r5, controller ruling: a ceiling): the reading 0.02 (one flip in 60 min) + 0.01. Fight 10
    -- t 27.00 / 27.20 / 27.40: stormstrike (its cooldown 0.6 s out; the truth 199.7 under Earth Shock's 247.5) -> earth_shock
    -- (our drink press at 27.20: the truth 2448.0, Earth Shock ready) -> stormstrike (its cooldown now inside the engine's
    -- 0.2 s reach outranks the lower line): the return follows the clock, no fact (L1791), and the oracle shows the same
    -- three icons (its flicker 0.07). It came with the item carry's drink timings (4b7427788)
    -- FLOORS 1.2.0 (L2322; Mac 50704723136 / PUC 50704748048 on the frozen tip 621d9d878, seeds 1-20; 21-40 / 41-60
    -- make accuracy 50704775877): heldReady 163 -> 14, the reading (14 / 10 / 18; shipped and bands 42: their rows). Under
    -- the 114 before BANDS-111, so fe86a211f's untraced 114 -> 130 step (L2322) and sha-120's 163 leave the cause
    ["Enhancement"] = {
        flicker = 0.03,
        retracted = 0,
        heldReady = 14,
        readyShort = 0,
        cause = {
            flicker = "sha-120@4b7427788",
            heldReady = "floors-120@621d9d878",
        },
    },
    -- heldReady 134 -> 100 (re-pin e2842f0a78, the Mage fix round: seeds 1-20 / 21-40 / 41-60 100 / 100 / 95)
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0.02 / 0 / 0, readyShort 0 / 0 / 0, heldReady 109 / 102 / 93):
    -- flicker 0.1 -> 0.03 (S, steady icons on by default; the measured worst + 0.01: the line rounds to two decimals); heldReady 100 -> 109 (cost crossings, lo < cost <= truth, on fights D2 re-times; C1 shows a crossing one update later)
    -- 0.7 re-pin e5a9cd2a2d (lane mage, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0.02 / 0, readyShort 0 / 0 / 0, heldReady 95 / 93 / 81, agreement .990 / .987 / .984): heldReady 109 -> 95 (the Arcane Concentration channel-start roll re-timed the fights); flicker 0.03 kept (0.02 + 0.01)
    -- regen phase lane, cause harness: seeded random regen phase per fight (ledger L667) (R6; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.00 / 0.00 / 0.00, retracted 0.00 / 0.00 / 0.00, readyShort 0 / 0 / 0, heldReady 97 / 85 / 84):
    -- flicker 0.03 -> 0, heldReady 95 -> 97
    -- re-pin e5a9cd2a2d -> e4ef929e54 (lane mage 0.9, R6; with item-restores-09, mana-09 CN22, harness-gcd-edge-09;
    -- seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, retracted 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 96 / 97 / 102,
    -- agreement .989 / .988 / .990): heldReady 97 -> 102, the worst of three seed sets (96 / 97 / 102); partly traced
    -- to wowsims 5ad9515c15's Arcane Concentration chance (a sixth a roll): seeds 41-60 with the old full chance
    -- (everything else equal) read 98 (A/B, not draw-identical), already over the old floor of 97; 84 -> 98 is the
    -- changes since the regen phase lane's measurement (not separated)
    -- 0.9 batch (integ/0.9 a464ca6a4; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, retracted 0 / 0 / 0, readyShort
    -- 0 / 0 / 0, heldReady 109 / 97 / 102, agreement .990 / .989 / .990): heldReady 102 -> 109. Cause regen-read-09 (an
    -- out-of-combat regen read equal to the seed narrows the band), A/B on one tree: the Paladin merge 03b05f947 (which
    -- carries it) reads 109, the same minus its Power.lua diff 96. Traced (integ-09-fixes, both arms on one tree): the
    -- world's regen is 29.13/s in and out of the five-second rule, so the boot's read (29.13, the seed) closes the band at
    -- the in-combat rate (the in-combat EMA re-opens it about 2 %); seeds 21-40 and 41-60 hold the same ticks in both
    -- arms (97 / 102; only lo and the wait's length differ, shorter with the read). Seeds 1-20 fight 1: an Arcane Wrath
    -- pressed under Arcane Power (t 18.6) lands after it; the world charges 513.5 at the press, the belief 395 at the
    -- success (L1110's rule, not checked in game for a cost-raising aura), so est runs 118.5 over truth from t 22.2 in
    -- both arms. By t 51 the old seed band's lo sat under truth and hid it; the read puts lo = est, the first decision
    -- difference is t 51.6 (arcane_blast wait 1.30 vs 5.27, oracle 4.55; Evocation pressed at 53.0 vs 54.6) and fights 2-20 run
    -- on other trajectories (per seed -2 to +3). The held ticks are the cost crossing one poll late in both arms
    -- harness-timing (L1281 a / L1376 B, L1383; cause harness: a poll owns the world's events due within a float step of it, and a cast bar pays at its landing, cdde1c984; seeds 1-20 / 21-40 / 41-60
    -- flicker 0 / 0 / 0, retracted 0, readyShort 0, heldReady 93 / 104 / 97): heldReady 109 -> 104. The landing price
    -- alone moves it (f3ad60903 reads 109 / 97 / 102): the Wrath of seeds 1-20 fight 1 pressed under Arcane Power at
    -- 18.6 now pays 395 at its landing, so the belief's est no longer runs 118.5 over truth (the L1375 trace)
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): heldReady 104
    -- -> 93
    -- FLOOR-1 (seeds 1-20 on floor-1b 750b09c04, the reading; L1814): heldReady 93 -> 91, the default's reading; bands / shipped read 93 (rows)
    -- REPIN-135-MAGE (L494; seeds 1-20, local LuaJIT, the default arm): heldReady 91 -> 0, the reading
    ["Arcane"] = { flicker = 0, retracted = 0, heldReady = 0 }, -- 0 / 0 / 0, 0
    -- MAGE-AF (L2360, first measurement, default arm, seeds 1-20, agreement .994; local PUC and local LuaJIT both read
    -- heldReady 263): flicker 0, retracted 0, readyShort 0, loOver 0. heldReady traced (LuaJIT, every held tick logged):
    -- 263 of 263 ticks are Scorch at its 150 cost crossing, one tick an episode (waits 0.07-0.75 s), lo 128.2-149.9
    -- against the truth's 150.0-152.9 (gap BQ, Fire's 180 class): the list runs dry onto the Scorch filler
    -- REPIN-135-MAGE (L494; seeds 1-20, local LuaJIT, the default arm): heldReady 263 -> 0, the reading
    ["Arcane Fire"] = { flicker = 0, retracted = 0, readyShort = 0, heldReady = 0 },
    -- heldReady 116 -> 175 (re-pin e2842f0a78; seeds 1-20 / 21-40 / 41-60 175 / 171 / 175, the fix round): the new
    -- list runs dry onto the Scorch filler; 174 of the 175 ticks (seeds 1-20) are Scorch at its 150 cost crossing, one
    -- tick an episode, lo 141-150 against the truth's 150-152 (gap BQ)
    -- flicker 0.3 -> 0.1 (the same sweep: 0 / 0 / 0; the loops do not show gap CQ's replay flash)
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 180 / 182 / 177):
    -- flicker 0.1 -> 0 (S, steady icons on by default); heldReady 175 -> 182 (cost crossings, lo < cost <= truth, on fights D2 re-times; C1 shows a crossing one update later)
    -- 0.7 re-pin e5a9cd2a2d (lane mage, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 171 / 174 / 180, agreement .995 / .994 / .997): heldReady 182 -> 180 (the Fire Arcane Concentration 5/5 stream; cost crossings as before)
    -- regen phase lane, cause harness: seeded random regen phase per fight (ledger L667) (R6; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.00 / 0.00 / 0.00, retracted 0.00 / 0.02 / 0.00, readyShort 1 / 1 / 0, heldReady 169 / 173 / 175):
    -- retracted 0 -> 0.02, readyShort 0 -> 1, heldReady 180 -> 175. The 21-40 / 41-60 readyShort and retracted predate
    -- that lane (L757 I1, bisected on seeds 21-40: readyShort 0 / retracted 0 at 2a65a4d79, 2 / 0.03 at 1e75b58e2, the
    -- aura-paladin-mage merge's Mage auras); the lane measured them first
    -- re-pin e5a9cd2a2d -> e4ef929e54 (lane mage 0.9, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, retracted 0 / 0 /
    -- 0, readyShort 0 / 0 / 0, heldReady 172 / 170 / 175, agreement .996 / .991 / .997): floors kept (heldReady at the
    -- floor; retracted and readyShort under it, not separated)
    -- loOver 2260 (L1504 gate, baseline 2026-11-20, 1b824d9fc: 1769 / 2260 / 2143): harness gap: the Mage world
    -- pays no Master of Elements refund, the belief pays it as wowsims does
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): retracted
    -- 0.02 -> 0, readyShort 1 -> 0, heldReady 175 -> 168, loOver 2260 -> 1769
    -- RES-1 L1828 same-instant rule (seeds 1-20 on 2e236fa65, the gate's set; 21-60 not re-measured): heldReady 168
    -- -> 174. Traced (first_divergence 950cb85dd..cb3e43359, the move is that commit's alone): the 30 s gap's
    -- usable flips (short answers a fight old) pin at their costs; base walked the pre-pull floor down to scorch's 150 and
    -- pressed Evocation at the pull, head keeps the dearest (595) and precasts Pyroblast as the oracle does, so fights 2-20
    -- start about 1200 mana lower (re-timed); dps A/B 0.982 -> 1.014, agreement 0.998 -> 0.982 (ours Evocation at the
    -- start of the low fights; the stale-flip pins' floor, ledgered)

    -- loOver 1769 -> 3150 (RES-1, the same gate run, default arm): the over-truth episodes are base's classes unchanged
    -- (seeds 1-3 dumped: identical in fight 1; over 43 for about 4 s then decaying, the belief's Master of Elements refund
    -- the world does not pay, the L1504 harness gap), more of them on the fights the L1828 pre-pull re-times (they run
    -- dry longer); seeds 1-3 370 -> 458 polls
    ["Fire"] = {
        loOver = 0,
        flicker = 0,
        retracted = 0,
        heldReady = 0,
        readyShort = 0,
    }, -- 0 / 0 / 0, 0
    -- 0.2 -> 0.3 (Task 6; seeds 1-20 / 21-40 / 41-60: 0.12 / 0.20 / 0.23, was 0.17 / 0.13 / 0.07): the world credits
    -- Evocation's mana on the 0.1 s regen tick (wowsims) instead of 1 s channel lumps; same total, every fight re-timed
    -- after its Evocation, more fights reach the existing frostfire_bolt <-> scorch pooling edge (gap BS); isolated by
    -- swapping pack and world; controller ruling 2026-10-30 while the owner was away
    -- 0.2 -> 0.1 (decision 63's rule, gap CE, a short answer's cap reads a whole unit under)
    -- heldReady 124 -> 106 (re-pin e2842f0a78, the Mage fix round: 96 / 100 / 106)
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0.02 / 0, readyShort 0 / 0 / 0, heldReady 110 / 119 / 104):
    -- flicker 0.1 -> 0.03 (S, steady icons on by default; the measured worst + 0.01: the line rounds to two decimals); heldReady 106 -> 119 (cost crossings, lo < cost <= truth, on fights D2 re-times; C1 shows a crossing one update later)
    -- 0.7 re-pin e5a9cd2a2d (lane mage, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0.02 / 0, readyShort 0 / 0 / 0, heldReady 110 / 119 / 104, agreement .919 / .898 / .930): floors unchanged (the 21-40 set is the CN8 figure, accepted: gap BS's Scorch `fire_vulnerability.remains<5` edge and the Evocation pull-lo edge, lo about 520 against truth 1190, both pre-existing)
    -- regen phase lane, cause harness: seeded random regen phase per fight (ledger L667) (R6; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.02 / 0.03 / 0.00, retracted 0.00 / 0.00 / 0.00, readyShort 0 / 0 / 0, heldReady 97 / 121 / 111):
    -- flicker 0.03 -> 0.04, heldReady 119 -> 121
    -- re-pin e5a9cd2a2d -> e4ef929e54 (lane mage 0.9, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0.02 / 0, retracted 0,
    -- readyShort 0, heldReady 109 / 109 / 113, agreement .916 / .918 / .914): floors kept (under them; not separated:
    -- seeds 41-60 read 113 with Arcane Concentration's old full chance too)
    -- integ/0.10.1 re-floor, worst of three (R6; seeds 1-20 / 21-40 / 41-60 on 8e31c1cb7: flicker 0 / 0.017 / 0,
    -- retracted 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 109 / 109 / 113): flicker 0.04 -> 0.02, heldReady 121 -> 113
    -- loOver 877 (L1504 gate, baseline 2026-11-20, 1b824d9fc: 877 / 570 / 492): untraced -> per-cell follow-up
    -- lane (candidate: Fire's Master of Elements harness gap)
    -- jitter rule L1762 round 2 (the gated flicker takes the facts; seeds 1-20 / 21-40 / 41-60 on 46b3ac9b1:
    -- flicker 0 / 0 / 0, press-only 0 / 0.02 / 0; excused press 1): flicker 0.02 -> 0, cause "jitter rule L1762:
    -- press justified"
    -- jitter rule L1791 (a return needs its own fact; seeds 1-20 / 21-40 / 41-60 on e8e94d5c9: flicker 0 / 0.02 / 0,
    -- press-only 0 / 0.02 / 0; the newly counted return traced: seed 31 t 40.6 scorch > fire_blast on our press >
    -- scorch with no fact): flicker 0 -> 0.03 (the measured worst + 0.01), cause "jitter rule L1791: a return needs its
    -- own fact"
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): flicker 0.03
    -- -> 0, heldReady 113 -> 109, loOver 877 -> 862
    -- RES-1 L1828 same-instant rule (seeds 1-20 on 2e236fa65, the gate's set; 21-60 not re-measured): heldReady 109
    -- -> 121. Traced (first_divergence 950cb85dd..cb3e43359, the move is that commit's alone): as Fire (seed 3
    -- parts at the pre-pull: base's Evocation; fights 3-20 re-timed); dps A/B 0.981 -> 1.004

    -- loOver 862 -> 1109 (RES-1, the same gate run, default arm): seeds 1-4 dumped: fights 1-2 identical, fights 3-4 (re-timed
    -- by the L1828 pre-pull) add plateaus of the base's class (lo a constant 8-11 over the truth for 5-30 s): seeds 1-3
    -- sum 340 -> 523 (seed 4's rows are not told apart from Fire's in the tsv);
    -- the cause stays "untraced" (the base plateaus themselves are)
    -- FLOORS 1.1.1 slack table (L2290: untraced, slack over twice the reading): loOver 1109 -> 0, the reading on every
    -- arm (Mac 49310955831 default, 49310999437 shipped / bands, LuaJIT on e941a9a0e; default PUC 49363602331 the same
    -- rows), margin 0: the loop is seeded and both VMs read the same rows. A 0 takes no cause
    ["Frostfire"] = {
        loOver = 0,
        flicker = 0,
        retracted = 0,
        heldReady = 0,
    }, -- 0 / 0.02 / 0, 0 (oracle 0.05 / 0.03 / 0.68)
    -- new pack 2026-11-12 (R6 first measurement; seeds 1-20 / 21-40 / 41-60 flicker 0.00 / 0.00 / 0.00 (oracle 0 / 0 /
    -- 0), retracted 0, readyShort 0 / 0 / 0, heldReady 113 / 113 / 109, agreement .999 / .998 / .997): flicker 0.01 (the
    -- measured worst + 0.01), heldReady 113 (the worst set)
    -- regen phase lane, cause harness: seeded random regen phase per fight (ledger L667) (R6; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.00 / 0.00 / 0.00 (oracle 0 / 0 / 0), retracted 0.00 / 0.00 / 0.00, readyShort 0 / 0 / 0,
    -- heldReady 112 / 111 / 109, agreement .996 / .998 / .998): heldReady 113 -> 112, flicker kept
    -- rest window lane (L987 addendum, L1069), cause harness: the between-fight rest keeps the five-second window
    -- (047aa7e82): fights start at the true mana, so fights are re-timed; same cost/cooldown near-tie class (seeds 1-20
    -- / 21-40 / 41-60 flicker 0.00 / 0.00 / 0.00, retracted 0.00 / 0.00 / 0.00, readyShort 0 / 0 / 0, heldReady 116 /
    -- 117 / 110, agreement .995 / .997 / .998): heldReady 112 -> 117
    -- re-pin e5a9cd2a2d -> e4ef929e54 (lane mage 0.9, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, retracted 0,
    -- readyShort 0, heldReady 116 / 117 / 110, agreement .995 / .997 / .999): floors kept (heldReady at the floor)
    -- crowd-harness lane 2026-11-20 (0.10.1, L1507), cause harness: the world's frost spells' rows carry school 16 (inv
    -- crowd-drops F1) (seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, retracted 0, readyShort 0, heldReady 116 / 110 /
    -- 110, agreement .995 / .999 / .999): heldReady 117 -> 116
    -- integ/0.10.1 re-floor, worst of three (R6; seeds 1-20 / 21-40 / 41-60 on 8e31c1cb7: flicker 0 / 0 / 0, retracted
    -- 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 116 / 110 / 110): flicker 0.01 -> 0 (seeds 21-40 heldReady 117 -> 110
    -- from crowd-harness d7fba5a8a, the Frost row school; floored 116 there)
    -- FLOOR-1 part 3 (FABLE-FOR-OWNER item 1): heldReady 116 -> 113, RES-1 (stage 3, L1828; the lane's base vs head 116 -> 113)
    -- CORE-REGEN-LOOPS (L2349; seeds 1-20 local LuaJIT on 2bce91957, Mac e11de0005 50526767197 / 50526786454 the same;
    -- base integ a7ecee450 flicker 0, heldReady 113): flicker 0 -> 0.03, CAUSED by the lane, ACCEPTED
    -- (frost-flicker-ruling.md, owner rule 11-14: resource accuracy over flicker; the engine's forward read -> L2366).
    -- Seeds 7 and 16 t 9.4 frostbolt > evocation > frostbolt (theirs frostbolt): the five-second rule ends at 9.3
    -- (14.565 -> 29.13/s) and the whole-step floor's cut is the trailing part step at the new rate (1.456 at 9.2, 2.913
    -- at 9.4); the engine forecasts the floor continuously from the poll, so the Frostbolt end's `mana.pct_lo<=5`
    -- (mana_tools) reads 5.01 at 9.2 and 4.99 at 9.4 (edge 317.4 of 6348, the truth 372).
    -- The belief's own stepped floor at the cast end is 4.99% from either poll (566.58 - 2.913 - 247 = 316.67): the
    -- 9.2 read is the artefact (the poll's in-rule cut carried past the rule end), the 9.4 read the floor's; a LOW
    -- mana test on lo is early by design (L2316). The change at 9.4 has no new fact: jitter, not excused. L2366
    -- makes every poll read the cast end alike, which removes that change; the counted flips may not fall with it.
    -- heldReady 113 -> 0 (a tightening, not traced; left)
    -- 0.03 -> 0.04 (RET-FLICKER trace 12-20, seeds 1-20 LuaJIT and PUC on 55df58108): the same two flips the
    -- ruling counted (seeds 7 / 16 at 9.4, L2366, CAUSED) read 2 / 60.0 min = 0.0333 > 0.03; the gate compares unrounded
    -- FLOORS 1.2.0 (Mac 50704723136 / PUC 50704748048 on the frozen tip 621d9d878, seeds 1-20; make accuracy 50704775877 for 21-40 / 41-60):
    -- heldReady 113 -> 0, the reading (0 / 0 / 0; shipped and bands 5: their rows). Flicker 0.04 kept: 0.03 / 0.02 / 0.02
    -- (frost-flicker-ruling.md: no set reads over seeds 1-20, so no move)
    ["Frost"] = {
        flicker = 0.04,
        retracted = 0,
        readyShort = 0,
        heldReady = 0,
        cause = { flicker = "core-regen-loops@2bce91957 + L2366 + ret-flicker@55df58108" },
    },
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 396 / 398 / 399):
    -- flicker 0.1 -> 0 (S, steady icons on by default)
    -- Priest re-pin lane (pin e5a9cd2a2dfc, CN8 merged, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, retracted 0, readyShort 0, heldReady 395 / 395 / 397):
    -- heldReady 405 -> 397 (the measured worst: the world's Shadow build now has Improved Mind Blast 4, the pack's Elune's Light and Eureka lines moved)
    -- regen phase lane, cause harness: seeded random regen phase per fight (ledger L667) (R6; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.02 / 0.02 / 0.00, retracted 0.00 / 0.00 / 0.00, readyShort 0 / 0 / 0, heldReady 400 / 400 / 403):
    -- flicker 0 -> 0.02, heldReady 397 -> 403
    -- flicker-085 P1 (L755 / ruling L960: a mana pool with no tick seen pads nothing; seeds 1-20 / 21-40 / 41-60
    -- heldReady 406 / 404 / 403): heldReady 403 -> 406. The fights re-time; the event kind is the same as before
    -- (mind_flay waiting 0.07-0.2 s at the mana crossing, the floor under the cost, the truth over it)
    -- re-pin e5a9cd2a2d -> e4ef929e54 (Priest lane, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, retracted 0, heldReady 405 / 406 / 396):
    -- flicker 0.02 -> 0 (the worst set reads 0); heldReady 406 holds. The new log moves 3 fixture rows and one decision (85 -> 86, a mind_flay tail), no loop-world value
    -- cooldown-on-event (L2012; seeds 1-20 / 21-40 / 41-60 on dc0c77fa0, default 404 / 406 / 412, shipped 415 / 406 /
    -- 411): heldReady 406 -> 415. The world starts Inner Focus's cooldown at its spend, not its press (the game's rule),
    -- so it is no longer pressed again in a fight's last second; the boot's later fights re-time. Held ticks the same
    -- class (mind_flay waiting 0.07-0.09 s at the mana crossing, L755): base 405 of 406, lane 413 of 415
    -- RP-SMALL fix round 1 (the world refreshed to the a4bb3482df log: pool 5596, mp5 part 27.06; seeds 1-20, flicker 0 / 0 / 0,
    -- retracted 0, heldReady default 413, shipped 420, bands 420): heldReady 415 -> 420. A/B on the shipped arm, old world 406:
    -- the pool alone 423, the mp5 part alone 418, both 420 (the mana crossing's class, L755, at a larger pool)
    -- FLOOR-1 (seeds 1-20 on floor-1b 750b09c04, the reading; L1814): heldReady 420 -> 413, the default's reading above; bands / shipped 420 (rows)
    -- REPIN-135-PRIEST (f93a490633; seeds 1-20 / 21-40 / 41-60 local LuaJIT 0 / 0 / 0; base on the same PC 413): heldReady 413
    -- -> 0, the test world and not the pack: its regen is wowsims's exact 12.5625 / 24.5625 a second now. On the same tree the
    -- rounded 12.56 / 24.56 reads 376, a floor a hair under the truth at each cost crossing
    ["Shadow"] = { flicker = 0, retracted = 0, heldReady = 0 },
    -- 0.1 -> 0.2 (Task 4, wowsims's Shaman regen in; seeds 1-20 / 21-40 / 41-60: 0.15 / 0.1996 / 0.17, was 0.03 / 0.03 /
    -- 0.02; oracle 0.03 / 0.03 / 0.03): estimate pinned at the crossing floor, 3-8 mana low at ~30 mana/s; a pick ~0.23 s
    -- from its cost slips a tick (owner ruling 2026-10-29, fallback of option 2). After Task 11 (Mana Spring Totem's
    -- mp5 as its own entry): 0.13 / 0.17 / 0.08, oracle 0.05 / 0.07 / 0.05, floor kept
    -- 0.2 -> 0.1 (decision 63's rule, gap CE, the whole-number read gone)
    -- re-pin e2842f0a78 (Task 11; the world's regen from the Windshaper log, 5650 / 31.13 / 45.25, was 5590 / 29.75 /
    -- 42.5): heldReady 301 -> 302 (seeds 1-20 / 21-40 / 41-60: 302 / 299 / 302, was 301 / 282 / 277); readyShort
    -- 0 -> 1 (ruling R27), the one traced event: seed set 1-20, t 183.20 (the fight's last tick), Lava Burst shown
    -- ready at cost 238.5 with the truth at 103.2 and our engine's mana 198.1 (belief over the truth by ~95, still under
    -- the cost: the icon priced it lower). Cause unconfirmed (the poll's pricing was not dumped), belief-side either way,
    -- gaps.md CT: (a) the belief kept a Clearcasting the world had spent, or (b) gap CE's open first-touch-with-no-answer
    -- shape. With the old world regen 0. The other moved Elemental cells (L10 idle 0.0 -> 0.2, the dps A/B both ways,
    -- refused-for-cost 0.0 -> 0.1) move as a group with the world/log change. Flicker 0.00 / 0.00 / 0.00 (oracle
    -- 0.05 / 0.05 / 0.07): ceiling 0.1 kept
    -- re-pin 0.7 (e5a9cd2a2dfc, lane shaman, R6; seeds 1-20, steady icons on, melee-range tree): heldReady 321 -> 284 (the
    -- bar is seeds 1-20 only; flicker 0.00, readyShort 0, oracle 0.02): the new list has no Lava Burst
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, readyShort 1 / 0 / 0, heldReady 285 / 301 / 321):
    -- flicker 0.1 -> 0 (S, steady icons on by default); heldReady 302 -> 321 (cost crossings, lo < cost <= truth, on fights D2 re-times; C1 shows a crossing one update later)
    -- regen phase lane, cause harness: seeded random regen phase per fight (ledger L667) (R6; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.00 / 0.00 / 0.00, retracted 0.00 / 0.00 / 0.00, readyShort 0 / 0 / 0, heldReady 285 / 294 / 274):
    -- heldReady 284 -> 294
    -- 0.8.5 close (ledger L1132, measured on integ/0.8.5-w2 fa22dc2ad; seeds 1-20 / 21-40 / 41-60 heldReady 300 / 292 /
    -- 299, flicker 0 / 0 / 0, retracted 0 / 0 / 0, readyShort 0 / 0 / 0): heldReady 294 -> 300 (the worst set). Cause
    -- flicker-085 b4036d424 (P1: a mana pool with no tick seen pads nothing; bisected 275 at its parent -> 300): every
    -- mana wait is re-timed, the same cost-crossing class as above (gap BT, lo / est 2-6 under the truth at the cost,
    -- our wait 0.07-0.20 s, the oracle ready); seeds 1-20 held ticks lightning_bolt 169 -> 191, flame_shock 73 -> 80,
    -- searing_totem 33 -> 29, every fight the same length
    -- re-pin e5a9cd2a2d -> e4ef929e54 (lane repin-shaman-09, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, retracted 0 / 0 /
    -- 0, readyShort 0 / 0 / 0, heldReady 300 / 292 / 299, agreement .996 / .996 / .997): readyShort 1 -> 0; heldReady
    -- 300 unchanged (the request is unchanged; the world models no Searing Totem attack, resist or item cooldown)
    -- the world's mana and regen from the e4ef929e54 log (5950 / 26.31 / 31.31 / 45.62, was 5650 / 26.13 / 31.13 /
    -- 45.25; repin-shaman-09 fix round 1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, retracted 0, readyShort 0 / 0
    -- / 0, heldReady 277 / 290 / 300, agreement .997 / .997 / .997), the same after the mana-09 merge: floors unchanged
    -- heldReady 300 -> 308 re-pin e4ef929e54 -> ab0f00e4fc (lane repin-ab0f-shaman, R6; seeds 1-20 / 21-40 / 41-60
    -- flicker 0 / 0 / 0, retracted 0, readyShort 0 / 0 / 0, heldReady 288 / 308 / 297): re-pin; causes not separated
    -- by an A/B. Candidates: the world's mana 6295 and regen 13.25 / 26.85 from the new log, the Lightning Overload roll
    -- of Elemental Focus (more Clearcasting, so seeded fights reorder) and the new list (Fire Nova above Elemental
    -- Mastery, Chain Lightning only above 40% mana); the worst set is 21-40 (cost crossings, lo under the truth at the
    -- threshold, as before)
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): heldReady 308
    -- -> 288
    -- re-pin a4bb3482df (RP-SHA, seeds 1-20 local LuaJIT default, the reading; A/B per commit on one tree: base 2a2dc74b5 288,
    -- the Elemental flip 5bc79fb51 299, the world's a4bb build 8cef245ee 303; flicker 0, retracted 0, readyShort 0,
    -- loOver 0, agreement .995 -> .996): heldReady 288 -> 303, the same cost-crossing class as above (lo under the truth
    -- at the threshold); the commits' share by A/B, the per-tick cause not traced
    -- re-pin 09ff1b358c (lane sha-110, L2234): Call of Thunder halves Lightning Bolt (99) under Flame Shock (202.95) in a
    -- world that ran dry (fights 2-20 started at 900-1050 mana; the log never drops under ~4200, refilled by two Major Mana
    -- Potions and a Demonic Rune): heldReady 564, flame_shock 0.32 (A/B without Call of Thunder 306 / 0.89). The world's
    -- player now drinks them (sha-110 SHA-B; local LuaJIT default, seeds 1-20 / 21-40 / 41-60: heldReady 0 / 0 / 0,
    -- flicker 0, retracted 0, readyShort 0, agreement 1.000 x3, flame_shock 0.93 / 0.90 / 0.92; shipped and bands seeds 1-20
    -- 0): heldReady 303 -> 0, no cost crossing left (the pool stays over 3000)
    -- re-pin 4348258107 (lane sha-120, L2339; Mac 9cc0cd78b default LuaJIT 50482116671 / PUC 50482132519 60, shipped and
    -- bands 56; local LuaJIT on the integ/1.2.0 merge the same): heldReady 0 -> 60, the near-cost class (L1468 / L1469's
    -- Turret precedent), per poll through the gate's own loop.tally (seeds 1-20): all 60 lightning_bolt at its 103.4, 58
    -- with lo under the cost and the truth over it (cost - lo at most 5.0, truth - cost at most 2.9); shipped 56 of 56 the
    -- same (7.4 / 2.8). Cause: the cautious floor near an empty pool. The other 2 (fight 16 t 169.20, fight 17 t 148.80;
    -- truth 4.6 / 3.2 over the cost) are no cap (capped false at the poll, sha-120 r5 trace): the usable answer after the
    -- cycle pins lo at the cost exactly (103.39999999999999), and the core's readiness wait asks TimeToResource for
    -- spendAmount's tostring round trip of it (103.40000000000001, Engine/Sim/State.lua): 1e-6 s, ceil 0.01, under READY,
    -- so 0.06 (a core float mismatch, L2361(a)). Its share is wider than those 2: spendAmount sending the cost unrounded
    -- (sha-120 r5 A/B, sha-120-raw/r5/ab-spendamount-ele.txt) reads 60 -> 55, so 5 of the 60 rest on L2361(a), 3 of them
    -- among the 58 near-cost polls (CORE-FIX 05b5246dc fixed L2361(a): 55). The 4348 character's 5080 mana (was 6145) and the drinks on the
    -- game's 120 s cooldowns carried through the gaps (4b7427788, the harness's item carry) make every fight after the
    -- first pull from 1250-3120 and run dry (lows 4-65), so Lightning Bolt's price is crossed by regen many times a fight
    -- FLOORS 1.2.0 (Mac 50704723136 / PUC 50704748048 on the frozen tip 621d9d878, seeds 1-20; 21-40 / 41-60 make accuracy 50704775877):
    -- heldReady 60 -> 0, the reading (0 / 3 / 0; shipped and bands 2: their rows); the fall from CORE-FIX's 55 not traced
    ["Elemental"] = {
        flicker = 0,
        retracted = 0,
        heldReady = 0,
        readyShort = 0,
    },
    -- 0.4 -> 0 (Task 10, a paid channel holds the five-second rule's casting rate to its end; seeds 1-20 / 21-40 / 41-60:
    -- 0 / 0 / 0, was 0 / 0.32 / 0.02): Wrack's 6 s paid channel no longer resumes the spirit part 5 s in, so the mana
    -- estimate stops running ahead of truth at its end, where Life Tap and Wrack were a near-tie (agreement .993 -> .996
    -- on seeds 21-40); controller rule, the measured values beside the line
    -- 0.7 re-pin (e5a9cd2a2d, merged tree 27add4428+, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 0 / 0 / 0):
    -- heldReady 5 -> 0 (the rewritten list, steady icons and C1)
    -- 0.9 re-pin e5a9cd2a2d -> e4ef929e54 (R6; the new Wrack APL, the world's Wrack half points, then the world on
    -- wowsims's 35/11/5 build: instant Corruption, the Imp sacrificed, pool 6277): every cell 0 / 0 / 0 on all three
    -- sets, agreement .995 / .996 / .994; nothing moves
    -- re-pin a4bb3482df -> 09ff1b358c (wlk-110, L2234 controller ruling; seeds 1-20 default 2, shipped 1, bands 1):
    -- heldReady 0 -> 2, cause: client usable-answer lag (G7/gap BT): seed 15 poll 581, seed 16 poll 526. Life Tap now
    -- waits for 6% mana, so the fight regens across Corruption's cost; at the crossing poll the client's usable answer
    -- is still short (the harness's usableDelay), the belief takes it as a fact and the icon waits one poll (the a4bb
    -- pack on the same belief code: 0)
    ["Affliction"] = {
        flicker = 0,
        retracted = 0,
        heldReady = 2,
        cause = { heldReady = "L1783 + L2234" }, -- L1783: a stale usability answer under the harness lag
    }, -- 0 / 0 / 0, 0
    -- heldReady 7 -> 0 (lane harness-frames, measured 0 over 20 fights, agreement 0.997): the harness models a full
    -- client frame per event time (L1793), so a channel-cutting Corruption press is stamped at the press
    -- heldReady 0 -> 7 (batch 3, the 20-fight case, measured 7): the harness feeds a poll's events in one frame, so a
    -- channel-cutting press is stamped up to 0.2 s late (L1793; frame-model lane owed)
    -- heldReady 6 -> 8 (re-pin e2842f0a78, Task 16, R6, R49; seeds 1-20 / 21-40 / 41-60: 7 / 8 / 2, flicker 0.17 / 0.17 /
    -- 0.05, oracle 0): traced at 21-40, all 8 the stand-in Siphon Life after a hard cast, ours 0.10 s vs the oracle's
    -- 0.00 (the same icon one poll late; mana est within 2 of the truth): the wait class above
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 3 / 5 / 2):
    -- flicker 0.3 -> 0 (S, steady icons on by default)
    -- 0.7 re-pin (R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 3 / 5 / 2): heldReady 8 -> 5 (the worst set)
    -- 0.8 aura lane (C8, fcceb5577: Shadow Trance is spent only by an instant Shadow Bolt, wowsims
    -- talents_affliction.go:186-190, as the loop world; agreement .979 -> .983; seeds 1-20 / 21-40 / 41-60 flicker
    -- 0.02 / 0.00 / 0.00, oracle the same, heldReady 5 / 4 / 0): flicker 0 -> 0.03 (the measured worst + 0.01: the line
    -- rounds to two decimals). Traced, the only flip in 60 fights, seed 8, ticks 823-825 (167.4-167.8 s): filler
    -- shadow_bolt@0.10 / immolate@0.20 (the GCD over, Immolate 0.2 s from its refresh line: the core's EARLY_EXIT) /
    -- shadow_bolt@0.00 from a Nightfall proc, pressed at once by ours and the oracle. Each icon is right when shown and
    -- the oracle's first icon is identical on every tick: the list plus a random proc, not the belief. The flip rule
    -- excuses a press of the middle icon only; here the pressed proc is the returning one (owner rule 2026-10-25: name it
    -- as the cause, never hide a correct icon). Reverting C8 alone restores .979 / 3 / 0.00. Decision:
    -- fable-decision-smruin.md, ledger L631
    -- regen phase lane, cause harness: seeded random regen phase per fight (ledger L667) (R6; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.02 / 0.00 / 0.02, retracted 0.00 / 0.00 / 0.00, readyShort 0 / 0 / 0, heldReady 5 / 3 / 1):
    -- flicker 0.03 -> 0.02
    -- re-pin e4ef929e54 -> ab0f00e4fc (R6; the five Orc builds, the world's pools and regen seeds; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.017 / 0 / 0.033 (the oracle's the same), retracted 0, heldReady 2 / 1 / 1, readyShort 0): heldReady 5 -> 2
    -- flicker 0.02 -> 0.033 (seeds 41-60, the oracle's the same 0.033: the worst of the three sets)
    -- integ/0.10.1 re-floor, worst of three (R6; seeds 1-20 / 21-40 / 41-60 on 8e31c1cb7: flicker 0 / 0 / 0.033,
    -- retracted 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 2 / 1 / 1): flicker 0.033 -> 0.034; flicker LOOSENED 0.033
    -- -> 0.034: the floor was the line's two-decimal rounding of seeds 41-60's one flip, 0.0333 unrounded (the same on
    -- 314a87b86 before this wave, L1499 item 3), so the set never sat under it; nothing moved
    -- jitter rule L1762 round 2 (the gated flicker takes the facts; seeds 1-20 / 21-40 / 41-60 on 46b3ac9b1:
    -- flicker 0 / 0 / 0.02, press-only 0 / 0 / 0.03; excused press 1): flicker 0.034 -> 0.03 (the measured worst
    -- + 0.01: the line rounds to two decimals), cause "jitter rule L1762: press justified"
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): flicker 0.03
    -- -> 0, heldReady 2 -> 0
    -- re-pin a4bb3482df (rp-wlk; seeds 1-20, flicker 0.017, oracle 0.017, retracted 0, readyShort 0, heldReady 0, loOver 0): flicker
    -- 0 -> 0.02. A/B on the tree: the world's pool 5113 -> 5323, Spirit 170 -> 150 and fsr 27.5 -> 25 (the new log's Life Tap and
    -- pool) alone move 0.000 -> 0.017; the old world values read 0.000
    ["SM Ruin"] = { flicker = 0.02, retracted = 0, heldReady = 0, cause = { flicker = "rp-wlk@2683c8f0c" } }, -- 0.017 / 0 / 0.033, 0
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 0 / 2 / 0):
    -- flicker 0.1 -> 0 (S, steady icons on by default)
    -- 0.7 re-pin (R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 0 / 0 / 0): heldReady 4 -> 0
    ["Demonology"] = { flicker = 0, retracted = 0, heldReady = 0 }, -- 0 / 0 / 0, 0
    -- heldReady 3 -> 6 (re-pin e2842f0a78, Task 16, R6; seeds 1-20 / 21-40 / 41-60: 6 / 6 / 6, flicker 0.03 / 0.02 /
    -- 0.02, oracle 0): traced at 1-20, each the same icon (Searing Pain 4, Life Tap, Bane of Agony) at 0.10-0.11 s vs
    -- the oracle's 0.00-0.01, mana est within 2-29 of the truth: the wait class above, more often in the new list
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 6 / 5 / 6):
    -- flicker 0.1 -> 0 (S, steady icons on by default)
    -- 0.7 re-pin (R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 6 / 5 / 6): unchanged, still ON THE BAR (the wait class above)
    -- translator-2 (the pre-pull Shadow Bolt, travel-time fold), seeds 1-20: heldReady 6 -> 7; all 7 ticks (base: all 6)
    -- are one shape, searing_pain@0.11 against the oracle's @0.01 at its ready edge (one poll), on re-timed fights
    -- regen phase lane, cause harness: seeded random regen phase per fight (ledger L667) (R6; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.00 / 0.00 / 0.00, retracted 0.00 / 0.00 / 0.00, readyShort 0 / 0 / 0, heldReady 11 / 11 / 10):
    -- heldReady 7 -> 11
    -- re-pin e4ef929e54 -> ab0f00e4fc (R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, heldReady 10 / 18 / 21, readyShort 0):
    -- heldReady 11 -> 21 (traced: the held ticks are Searing Pain waiting 0.11 s at an exact Demonic Brand remains =
    -- 2.500 s boundary tie (remains<2.5); no Life Tap or mana hold; oracle flicker 0)
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): heldReady 21
    -- -> 1
    -- FLOOR-1 (seeds 1-20 on floor-1b 750b09c04, the reading; L1814): heldReady 1 -> 0, the default's reading; bands / shipped read 1 (rows)
    ["Shadow Brand"] = { flicker = 0, retracted = 0, heldReady = 0 }, -- 0 / 0 / 0, 0
    -- the excess over the oracle (0 / 0 / 0) is at Conflagrate's and Shadowburn's cooldown ends, as Fire's Fire Blast
    -- (the not-ready flag's CD_PROBE, central). 0.4 -> 0.2 (Task 10b, gap CQ: the flag keeps a modelled end the GCD or a
    -- hard cast covers; 0.13 / 0.17 / 0.07, was 0.23 / 0.40 / 0.25; agreement .995 / .992 / .996); the rest is the probe
    -- on a free GCD, where the loops' grid puts the world's end a ulp after the tick
    -- flicker 0.2 -> 0.5 (re-pin e2842f0a78, Task 16, R6; seeds 1-20 / 21-40 / 41-60: 0.50 / 0.30 / 0.30, oracle 0;
    -- heldReady 1 / 0 / 0): gap CQ's uncovered shape (an end just past a hard cast's): traced seed 13, 49.4 s, one poll
    -- `life_tap(0.10) conflagrate(1.60)` between `conflagrate(0.50)` and `conflagrate(0.00)`, at the end of the
    -- Immolate refresh's hard cast, which the new list (`immolate,if=remains<=cast`, Conflagrate gated on Immolate up)
    -- lands on Conflagrate's cooldown end in nearly every fight (~46 s into combat; 28 of the 30 flips at 1-20 are
    -- conflagrate > incinerate / life_tap). Central (belief casts), existing; PROPOSED-warlock-5
    -- CN8 (D2 + S + C1, R6; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 0 / 0 / 2):
    -- flicker 0.5 -> 0 (S, steady icons on by default)
    -- 0.7 re-pin (R6; seeds 1-20 / 21-40 / 41-60 flicker 0.02 / 0.00 / 0.02 (one flip a set), readyShort 0 / 0 / 0, heldReady 1 / 2 / 3,
    -- oracle flicker 0.02 / 0.02 / 0.03): heldReady 8 -> 3 (the worst set). flicker 0 -> 0.03 (the measured worst + 0.01: the
    -- line rounds to two decimals). Traced, seed 1 fight 1, 16.2-16.6 s: immolate@0.00 / conflagrate@0.20 / immolate@0.10 as
    -- the first icon on consecutive polls; Conflagrate's cooldown ends at 16.6 s while Immolate sits at its refresh
    -- threshold (`immolate,if=remains<incinerate cast`), so each of the two lines is the first icon on alternate polls. The
    -- oracle's own queue shows the identical three firsts (or[] equals us[] on all three ticks), so it is the wowsims list's
    -- near-tie, not the kit or pack: a cooldown end beside a refresh threshold, which the steady-icons hold does not cover (a
    -- 3-poll swap with neither line pressed). The only flip in seeds 1-20; sets 21-40 and 41-60 read 0.00 and 0.02.
    -- regen phase lane, cause harness: seeded random regen phase per fight (ledger L667) (R6; seeds 1-20 / 21-40 /
    -- 41-60 flicker 0.02 / 0.00 / 0.00, retracted 0.00 / 0.00 / 0.00, readyShort 0 / 0 / 0, heldReady 0 / 0 / 0):
    -- flicker 0.03 -> 0.02, heldReady 3 -> 0
    -- re-pin e4ef929e54 -> ab0f00e4fc (R6; Orc build, pool 5323, Spirit 170; seeds 1-20 / 21-40 / 41-60 flicker 0 / 0 / 0,
    -- heldReady 1 / 1 / 0, readyShort 0, agreement .999): heldReady 0 -> 1, one tick of 18020: Corruption held one 0.20 s poll
    -- at seed 15, 47.2 s (not mana; cause untraced)
    -- integ/0.10.1 re-floor, worst of three (R6; seeds 1-20 / 21-40 / 41-60 on 8e31c1cb7: flicker 0 / 0 / 0, retracted
    -- 0 / 0 / 0, readyShort 0 / 0 / 0, heldReady 1 / 1 / 0): flicker 0.02 -> 0
    -- batch 5 one rule (L1814; seeds 1-20 on integ/batch5 9a8a95e23, the reading; 21-60 not re-measured): heldReady 1
    -- -> 0
    ["Destruction"] = { flicker = 0, retracted = 0, heldReady = 0 }, -- 0 / 0 / 0, 1
}

local LIVE = "L2488 + timing-130e@d3f337aa8" -- the cause of every field of M.ARM_FLOORS.live
-- Fury's held rows, traced (RAGE-FLOOR-135; pre-re-pin / re-pin / tip: L60 24 / 34 / 30, 2H 85 / 99 / 99, L24 55 / - / 57):
-- the re-pin's 1.5 s global cooldown of Reckless Swings re-times the fights; 2H's are single polls (120 of 121) on a band
-- from before a swing whose rage the truth has. The oracle does not wait there
local RF = " + repin-135-warrior@8a5d75a4c + L2400"
local SC = " + repin-135-warrior@8a5d75a4c + swing-clock-135@817b50a00"

-- An arm's own floors (L1795, Fable T2; L1814), by arm then label: each field named here replaces that label's
-- M.FLICKER field in that arm only (ab.arm()), so a ruled row reads ok there and a new row still prints MISS (the
-- record-only bands arm) or fails (the gated shipped arm, ab.lua). Each value carries its cause. One rule for both
-- arms (live-like-arm-2, controller ruling on the live-like review's I2): the floor is the arm's reading on seeds
-- 1-20, the only set a gate or gate-ab run gives it (a flicker floor + 0.01: the line rounds to two decimals), named
-- only where it reads worse than M.FLICKER; seeds 21-40 / 41-60 stand beside it as the spread, not the floor, so a
-- seed-stream shift is a re-measure with its cause. An arm or label not named is judged on M.FLICKER (bands-drop,
-- the stress arm, has none). `agreement` is the arm's own first-icon agreement bar (M.agreementBar), over the label's
-- M.AGREEMENT_BY. The live arm (ab.lua, L2488) names every field and only records.
M.ARM_FLOORS = {
    bands = {
        -- L1783 (B4 round 4 trace; batch 3 bands run 22675171a: Arms 0.40, Fury L60 0.36, Fury L24 0.18 /min): a
        -- stale usability answer under the harness's unmeasured G7 delay (L1675 clip) takes the icon back after the
        -- band showed the crossing; the measured value + 0.01 (the line rounds to two decimals). L1783 names Fury and
        -- Arms only: Warrior Protection stays judged on M.FLICKER and reads MISS
        -- then jitter rule L1791: a return needs its own fact (batch 4 bands run 76cc46e51, seeds 1-20, + 0.01): Fury
        -- L60 0.36 -> 0.40 (seed 15 t3.6 death_wish > sunder_armor > death_wish, change a band, return none), Fury L24
        -- 0.18 -> 0.21 (seed 9 t4.8 rend > sunder_armor > rend, change an avoid, return none)
        -- then harness-frames L1793 (5ee7dce0c, seeds 1-20 0.44 + 0.01): Fury L60 0.41 -> 0.45, the re-timed seed 6
        -- t87.6 execute > sunder_armor > execute: the change at the GCD's end with no fact (the oracle makes it too), the
        -- return a stale band read at a white swing (L1783); every other flip identical to fd666cd8a
        -- then harness-frames L1793 (5ee7dce0c; seeds 1-20 0.42 in both arms, 21 -> 22 flips): Arms 0.41 -> 0.43, the
        -- fights re-time from seed 10, every moved flip the L1783 stale class (no fact / stale) (integ5-trace-B-report.md
        -- moves 3 and 5)
        -- then lane eng3-p3 (L138 windows; seeds 1-20 0.47 + 0.01, 17 -> 18 flips): seed 3 t 56.2 the weave's Overpower
        -- is pressed inside the world's span (the dodge's own time; base pressed reckless_swings) and the fight re-times:
        -- seed 3 t 80.0 reckless_swings > execute > reckless_swings and seed 4 t 12.4 sunder_armor > death_wish >
        -- sunder_armor come (a band rising under the truth: the L1783 class), seed 4 t 54.4 whirlwind > reckless_swings >
        -- whirlwind goes: Fury L60 0.45 -> 0.48
        -- WT-1 (L2019 (3); seeds 1-20): Arms 0.42 -> 0.30, Fury L60 0.47 -> 0.43, the measured + 0.01
        -- loOver 2 (seed 11; Mac 49248731155 at 159246f98, bit-identical at 1628cd43f by core-110-review): the arm keeps
        -- the L2232 reading while M.FLICKER's Arms row reads 0 (d3b830062); baseline untraced (L2180)
        -- ARMS-111 (L2300; fb9d6ad0e, Mac bands 49855111873 on 2575fd5e7, seeds 1-20 one boot): flicker 0.43 -> 0.07
        -- (3 flips / 40.05 min = 0.075, oracle 0.10), under M.FLICKER's 0.10: the field goes (a bands row names only a
        -- worse reading), so the arm is judged on M.FLICKER's 0.10; the shipped row holds the reading + 0.01
        -- FLOORS-W2C: M.FLICKER's is 0.08 now; the arm reads 0.05 (Mac bands 51051147413)
        -- FLOORS-130 (Mac bands 51267589553 on d3f337aa8): a flicker row again, .075 (3 flips; 21-40 / 41-60: .049 / 0) + 0.01,
        -- now that M.FLICKER's is 0.03
        -- RAGE-FLOOR-135: the default row fell to 0; here one poll (s8 5.2, +0.41, read before it too): a band's whole
        -- point, then a landed swing's low step past the part the band already held
        ["Fury L24"] = { loOver = 1, cause = { loOver = "L2019 + L2166" } },
        ["Arms"] = {
            flicker = 0.08, -- SWING-CLOCK-135: reads 0.07, floor over truth 2 -> 0
            cause = { flicker = "L2300 + timing-130e@d3f337aa8" },
        },
        -- fury-weapons round 3 (seeds 1-20, local round 2 reading + 0.01): the log's rage price, mechanism open (L2165)
        -- FURY-111 (L2301; Mac bands 49956935805 on e2824c539): loOver 0 -> 2 polls, judged on M.FLICKER's 252 (no field
        -- here): seed 8 t 1763.6 a same-ms avoid row refunds a landed Rend (L2167 (c), phantom refund); seed 11 t 2072.2
        -- a 5 s rage tick tied with Execute folds after its drain (L2319 TICK-DRAIN-TIE); both pre-existing code
        -- FLOORS 1.2.0 (L2324; Mac bands 50704723136 on the frozen tip 621d9d878, seeds 1-20 LuaJIT): Fury L60 (0.42) and
        -- Fury L24 (0.29) rows dropped, stale since fb9d6ad0e (the L2290 class): the arm reads 0.24 (oracle 0.72) and 0.16
        -- (oracle 0.64), under M.FLICKER's 0.29 / 0.21, and a bands row names only a worse reading
        -- Fury L24's row (0.22) went with lane ROWS-1's default re-floor to 0.22 (L1850): bands reads 0.21 on 53639bfca
        -- INTEG (integ/1.0.0-w3 stage 6): back at 0.21 + 0.01, the default floor now 0.19 (lane R14)
        -- INTEG (integ/1.0.0-w3 stage 8, WT-1 merged; seeds 1-20, the reading): 0.20 + 0.01 (was 0.21 + 0.01; the flips not traced)
        -- re-pin a4bb3482df (RP-WAR; seeds 1-20, the reading, shipped the same): the new Protection pack holds 319 against
        -- the default 295 (its flicker 0.17 stays judged on M.FLICKER, as above); Fury 2H (new pack) 0.35 + 0.01, the
        -- flips not traced
        -- FLOOR-1 (seeds 1-20 on floor-1b 750b09c04, the reading; L1814): Warrior Protection flicker 0.166 + 0.01 (HAR-1b: L1783 + L1791, as
        -- the shipped arm's); Fury 2H's 0.356 traced (HAR-1b: 13 of 18 flips L1783, the rest L1791 or oracle-identical).
        -- The one rule's rows (the arm worse than the default's new floor): Combat held 170 (L1797 / L1784, HAR-1b),
        -- Guardian held 283 (L2125 re-timed) and loOver 5 (untraced; 3 with L2125 reverted, 5 with it, ledger L2125), Arcane 93, Shadow 420, Shadow Brand 1 (L1814)
        -- RAGE-WORLD alone (L2348): the row (flicker 0.18, heldReady 319) goes, under M.FLICKER's new 0.24 / 391 (an arm
        -- row names only a worse reading); FLOORS 1.2.0: the frozen tip 621d9d878 reads
        -- flicker 0.24 (oracle 0.98), heldReady 124, readyShort 0 (Mac bands 50704723136, seeds 1-20): M.FLICKER's floors hold
        -- FLOORS 1.2.0 (L2324; Mac 50704723136 on the frozen tip 621d9d878, seeds 1-20 LuaJIT, the reading + 0.01): 0.36 -> 0.05 (0.04,
        -- oracle 0.12); the label's 0.03 stays the default arm's
        -- FLOORS-130 (Mac bands 51267589553 on d3f337aa8): the row goes, .039 reads under M.FLICKER's new 0.05
        -- Combat { heldReady = 170 } dropped (ENERGY-CEIL, energy-ceil@02a44f752, L2316): reads 170 (round 1, local
        -- LuaJIT), under M.FLICKER's 177, judged on M.FLICKER (the shipped row's ONE_RULE_EXCEPTIONS entry)
        -- re-pin 09ff1b358c (DRU-C, Mac bands 49075960858 on 464520db5, the reading; base 49060821333 283): held 283 -> 293,
        -- UNTRACED on this arm (no bands-arm A/B): by analogy only with the default and shipped arms' one-tree A/B, where
        -- the 09ff pack's pre-pull Maul re-paths every fight (DRU-D, review minor 4). loOver 5 -> 6 (Mac bands 49148041250
        -- on ffa6585b1, the reading; base 49060821333 5): the shipped arm's polls, the same seeds 2, 6, 8, 10, 13, 14, one
        -- each (per-seed tsv), so the same fight-end class, L2257 (see the shipped row; controller ruling L2257)
        -- FLOORS 1.1.1 (L2290): loOver 6 -> M.FLICKER's 0, the reading (Mac bands 49310999437 on e941a9a0e). L2257 is
        -- HIDDEN, not fixed: as on the shipped row, its six polls were each a fight's last, which no longer counts
        -- WORLD-2A (L127; Mac bands 50935726997 on 7a0c37473): the row (heldReady 293) goes: the arm reads 110, under
        -- M.FLICKER's 286, and a bands row names only a worse reading (the shipped row's ONE_RULE_EXCEPTIONS entry)
        -- FLOORS-W2C: M.FLICKER's is 276 now; the arm still reads 110 (Mac bands 51051147413)
        -- core-110 fix 1 (L2264, 6123668a5; Mac 49218612983 -> 49218669492, seeds 1-20 LuaJIT): heldReady 420 -> 419
        -- FLOORS 1.2.0 (Mac bands 50704723136 on the frozen tip 621d9d878, seeds 1-20; MISS at 419): 419 -> 448, the shipped
        -- row's value and cause. CORE-REGEN-LOOPS (L2349) moved the shipped row only; the two arms' Shadow lines are
        -- identical field for field but cpu and bytes (agreement .999, held 448, oracle flicker 0.02), as they were at 420
        -- REPIN-135-PRIEST (seeds 1-20 local LuaJIT): 448 -> 7, both arms alike; the cause of the default row's move. The 7 ticks
        -- left are not traced
        ["Shadow"] = { heldReady = 7, cause = { heldReady = "untraced" } },
        -- FLOORS 1.2.0 (plan-to-1.2.0 amendment 3; Mac bands 50704723136 on the frozen tip 621d9d878, seeds 1-20, MISS at
        -- the label's 323; local LuaJIT the same 327): a row at the reading, over the default's new 297. Per poll (scratch
        -- printer): 264 with lo under the cost and the truth over it (the cost crossing a poll late), 54 cost 0 or a
        -- cooldown wait, 9 other: the default arm's classes (251 / 36 / 10). The excess is the arm's own re-timed fights
        -- (per seed 13-23 against 9-21 from seed 2); bands read 316 and shipped 328 on both sides of ENERGY-CEIL
        -- (energy-ceil-120-report: identical runs); a later merge moved both (bands 327, shipped 313), the commit not
        -- A/B'd: untraced, L2410
        ["Feral"] = { heldReady = 327, cause = { heldReady = "untraced" } },
        -- FLOORS 1.2.0 (Mac bands 50704723136 on the frozen tip 621d9d878, seeds 1-20, MISS at M.FLICKER's 0): the shipped
        -- row's value and cause. The arm's one counted flip (scratch printer, local LuaJIT, the same 0.02) is the shipped
        -- arm's traced one: seed 9 at 121.2, seal_of_righteousness > judgement > seal_of_righteousness, no fact either way
        ["Retribution"] = { flicker = 0.03, cause = { flicker = "ret-flicker@55df58108 + L2396" } },
        ["Shadow Brand"] = { heldReady = 1, cause = { heldReady = "L1814" } },
        -- jitter rule L1791: a return needs its own fact (batch 4 bands run 76cc46e51, seeds 1-20: 0.08, + 0.01): five
        -- scorch > frostfire_bolt > scorch, the change at the mana band's crossing of 308.4, the return with no fact
        -- (seeds 2, 11, 12, 16, 20); the default arm reads 0 / 0.02 / 0 on the same rule (M.FLICKER 0.03)
        -- then band-edge (L1947 round 2, the band.stamp bound lowers the floor rate; integ/1.0.0-w1 stage 4 836403e07,
        -- seeds 1-20 0.10 + 0.01, bands and shipped the same): one new flip of L1813's flash, seed 15 i 742 t 151.40
        -- scorch > frostfire_bolt > scorch, the five above unchanged
        -- then RES-1 (L1828; first_divergence 950cb85dd..43a312a01, seeds 1-20, shipped and bands per fight the same):
        -- fights 1-2 identical, fight 3 parts at its pre-pull (start mana 2170 -> 947: the dearest flip's floor kept
        -- after the 30 s gap, no pre-pull Evocation), fights 3-20 re-timed. flicker 0.10 -> 0.12 + 0.01: every counted
        -- flip on both trees is L1813's scorch > frostfire_bolt > scorch at lo 308.4, 6 -> 7 on the re-timed fights;
        -- heldReady 109 -> 122 (default floor 121)
        -- Frostfire { flicker = 0.11 } and Enhancement { flicker = 0.03 } dropped (lane R14, L1813; seeds 1-20 on
        -- e39b2db1a read 0 / 0): a return with no fact of its own waits one publish, so the band-edge flash is no
        -- flip (it now shows two publishes, S, F, F, S: loop.flips counts A, B, A only)
        -- band-edge (L1947 round 2, stage 4 836403e07, seeds 1-20 0.02 + 0.01, bands and shipped the same): the
        -- band.stamp bound keeps the spirit floor rate under the truth; one flip, seed 13 i 385 t 80.00 flame_shock >
        -- stormstrike > flame_shock, no fact (lo under flame_shock's cost for one poll). Pr-5 (L1813) removes it
        -- T1 (L1794, traced on tag-blockers d578acd86): a regen pair of band crossings is stamped on the world's
        -- 0.1 s regen step (world.lua W.startRegen; the fake sees the pool only there), so each end reads up to one
        -- step late (the truth at the stamp sits that far into the cell: SM Ruin seed 2 104.010 3.87 over the low
        -- end, 105.210 0.14) and a 1.1-2.1 s window measures the rate 5-11% high; one such sample lifts the learned
        -- rate past the floor's 2% spread, and the floor kept inside the band (applyBand) holds the excess, at most
        -- 0.1-0.5 mana, until a band edge. Inferred to be the harness's step, not measured: the mechanism is traced,
        -- but whether the client's bar moves per frame or in steps is not (probe owed, L1800). Seeds 1-20 as measured: SM Ruin seeds 2 and 3, Destruction
        -- 2 and 14, Frost 15 (69.107: residues 2.705 and 0.398), Elemental 20 (171.762: 2.595 and 0.160)
        -- then band-edge (L1947 round 2: a pair's floor rate bounded by its stamp lateness, so the floor no longer
        -- climbs over the truth): SM Ruin, Destruction, Frost, Elemental and Affliction read loOver 0 (stage 4
        -- 836403e07, seeds 1-20, bands and shipped the same): their loOver rows removed (were 279 / 303 / 4 / 1 / 43)
        -- FLOOR-1 (seeds 1-20 on floor-1b 750b09c04, the reading; L1814): Destruction's row dropped (reads 0 = the default: L1799, HAR-1b)
        -- batch 5 one rule (L1814): rows the arm read inside the old M.FLICKER floors, named once the default table
        -- tightened to its seeds 1-20 reading (integ/batch5 9a8a95e23, + 0.01 on flicker / retracted). Each reading is
        -- unchanged against forever b72b09cd0's bands run (batch 4, 76cc46e51; Subtlety 184 there), the
        -- difference from the default arm is the arm's own (bands on), not traced: Fire retracted 0.02 / readyShort 1
        -- (default 0 / 0; old floor 0.02 / 1), Subtlety held 181 (172; 216), Survival flicker 0.02 / held 84 (0 / 83;
        -- 0.04 / 107), Survival Melee held 274 (273; 295), Destruction held 1 (0; 1, merged into its loOver row)
        -- Fire's retracted .03 / readyShort 1 rows dropped (FLOOR-1 part 3, FABLE-FOR-OWNER item 1): both arms read 0 / 0 since stage 3 (RES-1)
        -- re-pin a4bb3482df (RP-ROG, Mac run 46924142485): 181 -> 202, the a4bb pack (the default row's A/B)
        -- Subtlety { heldReady = 202 } dropped (re-pin 2ba0dc8425, rogue-repin@e0694fb14; Mac bands 48398987267): reads
        -- 181, under M.FLICKER's 201, judged on M.FLICKER (the shipped row's ONE_RULE_EXCEPTIONS entry)
        -- then band-edge (L1947 (1) edgeFloor, stage 4 836403e07, seeds 1-20, bands and shipped the same; controller
        -- ruling L1957): heldReady 84 -> 85: the rung top kept after a short answer removes seed 18 n 846's held tick
        -- (strider_kick pressed a poll earlier), which re-times seeds 19-20 (+2, other fights from tick 1)
        -- then RES-1 (L1828; first_divergence 950cb85dd..43a312a01, seeds 1-20, shipped and bands per fight the same):
        -- fights 1-9 identical, fight 10 parts at its pre-pull (the dearest flip's floor kept after the 30 s gap), fights
        -- 10-20 re-timed: heldReady 85 -> 94 (default floor 92)
        -- hun-110 (HUN-F, L2234; seeds 1-20 LuaJIT on hun-110 727bb12dd, bands and shipped the same): loOver 8 = one
        -- episode, seed 11 t 49.2-50.6, lo 0.388 over the truth: the belief's five-second rule ends at 49.1385, between the
        -- world's 0.1 s steps, and the world pays its 49.1-49.2 step at the in-rule rate (belief 22.75 x 0.1385 + 31.50 x
        -- 0.0615 = 5.0885 vs the world's 2 x 2.275 = 4.55; the belief was 0.150 under at 49.0: 0.388 over, held by equal
        -- slopes until the 50.8 band) = L2124's class. Flicker 0.02 (seed 4 t 13.8 arcane_shot > aimed_shot_rank1 >
        -- arcane_shot) not floored, left red for the CORE lane: traced (HUN-G) to the core counting our Auto Shot's
        -- cast success as our own action (Events.lua UNIT_SPELLCAST_SUCCEEDED -> Output.Acted), which disarms the steady
        -- icons' return hold; a scratch A/B skipping Acted for a `rangedSwing` ability reads 0.00
        -- core-110 fix 3 (L2261, 7b19cfb88: a `rangedSwing` ability's success is no Acted): bands flicker 0.02 -> 0.00,
        -- held 177 (Mac bands 49218925468 at fix 3, 49222582943 at fix 6, seeds 1-20 LuaJIT; no bands MISS, so loOver
        -- within its 8): the default flicker floor 0 holds
        -- bands-111 (L1967; 98f01f26f band.stamp 0.15 + the pair's start read at its whole point: Mac shipped 49704239839
        -- reads 0; 69af4ec35 keeps it 0, Mac bands 49740756316; f99790adc too, Mac bands 49776315221): loOver 8 -> 0,
        -- row dropped (M.FLICKER's 0)
        -- FLOORS 1.1.1 (L2290): loOver 32, the reading (Mac bands 49310999437 on e941a9a0e, seeds 5 and 14: 25 + 7 polls),
        -- now that M.FLICKER's row is 6 (was 4490 for every arm); cause untraced, as the default row's. Slack table: flicker
        -- 0.03 (untraced) dropped, reads 0.00 on both arms: the bands arm inherits M.FLICKER's 0.02 (L2258; an arm row sits above it)
        ["Survival"] = {
            loOver = 32,
            heldReady = 121,
            cause = { loOver = "untraced", heldReady = "rp-small@d69c3586d" },
        }, -- 94 -> 121 (a4bb3482df, Mac bands 47001402642; own A/B in rp-small-r2: the old world on this arm reads 94, the refreshed 121, the shipped arm's reading too; Survival Melee 273 -> 285 default reads above both arms: the row is gone)
        -- FLOORS 1.2.0 (Mac bands 50704723136 on the frozen tip 621d9d878, seeds 1-20 LuaJIT, the readings): the label rows
        -- tightened to the default arm's reading (Enhancement 163 -> 14, Frost 113 -> 0, Elemental 60 -> 0); this arm reads
        -- more, so it keeps its own (shipped and bands read the same here). The excess over the default is the arm's own
        -- re-timed fights (bands, time to die and the Cooldown Manager on), not traced; each still a tightening (from 163 /
        -- 113 / 60). Frost's flicker reads 0 here, under the label's 0.04: no field (frost-flicker-ruling left it to FLOORS;
        -- a bands row names only a worse reading, and the two arms name the same fields)
        ["Enhancement"] = { heldReady = 42, cause = { heldReady = "floors-120@621d9d878" } },
        -- REPIN-135-MAGE (seeds 1-20, local LuaJIT, shipped and bands alike, traced tick by tick): one poll late at a cost
        -- crossing on a dry pool (gap BQ, lo at most 3.5 under it, the truth over). Frost 5 -> 15: its f93a490633 talents (Frostbolt 247
        -- -> 221: more casts on the dry pool). Arcane Fire, Fire and Frostfire were under the default's old rows (263 / 174 / 121),
        -- which now read 0. Fire's flicker 0 -> 0.02 (one flip in 60 min, seed 14 at 7.6: scorch, evocation, scorch): mana.lo
        -- crosses Pyroblast's 440 as the GCD ends; its fights re-rolled by the world's Missile Barrage roll at the cast
        -- LANDING-135 (its Frostbolts fly, from 8 yd; Winter's Chill at the landing; seeds 1-20 / 21-40 / 41-60, LuaJIT): Frost
        -- 15 -> 17, re-timed and not worse: 17 / 14 / 15 against 16 / 12 / 26 before the mend in the same world (15 / 11 / 16
        -- with no flight). FROST-TRACE-135 (that world on 0ff3acb8c): seeds 1-200 hold 167 polls in 2532 short-pool bolts
        -- against 176 in 2553 before it. The first icon to differ: seed 1 at 12.4, a bolt on the bar at 4 stacks; its 5th
        -- counted at the bar's end (Cone of Cold next), now 0.27 s later (a Frostbolt first). Every held poll is the cost
        -- crossing above: one poll, 0.06-0.08 out, mana.lo at most 2.2 under the cost, the truth over it, no pick
        -- behind a landing: the belief's mana floor, not the landing's event
        ["Frost"] = { heldReady = 17, cause = { heldReady = "landing-135@c3d0a7c9c" } },
        ["Arcane Fire"] = { heldReady = 1, cause = { heldReady = "repin-135-mage@a63952432" } },
        ["Fire"] = {
            flicker = 0.02,
            heldReady = 6,
            cause = { flicker = "repin-135-mage@a63952432", heldReady = "repin-135-mage@a63952432" },
        },
        ["Frostfire"] = { heldReady = 3, cause = { heldReady = "repin-135-mage@a63952432" } },
        -- ROUND-FIX (Mac 51889603160 on 874f5e737, shipped and bands alike; untraced): 3, over the default's new 0
        ["Holy Shock"] = { heldReady = 3, cause = { heldReady = "repin-135-paladin@874f5e737" } },
        ["Elemental"] = { heldReady = 2, cause = { heldReady = "floors-120@621d9d878" } },
    },
    -- The gated shipped arm (L1814: bands, time to die and the Cooldown Manager on, as the addon ships). Measured on
    -- live-like-arm 04ca28b70 (batch 4 b72b09cd0 + the arm), seeds 1-20 / 21-40 / 41-60 beside each row (the floor is
    -- the first), against the bands arm (b4: the batch 4 run's seeds 1-20; 21-40 and 41-60 on this tree) and the
    -- default arm on the same seeds. Re-floored to seeds 1-20 on live-like-arm-2 (was the worst of three): Fury L60
    -- 0.40 -> 0.37, Fury L24 0.35 -> 0.19, Frostfire 0.11 -> 0.09, SM Ruin 452 -> 279, Frost 49 -> 4, Combat 173 ->
    -- 168, Elemental held 345 -> 336. Rows that read within M.FLICKER on seeds 1-20 dropped out (their 21-60 rows
    -- were the spread): Retribution held 129 / 144 / 158 (default floor 155), Enhancement flicker 0 / 0.02 / 0.02,
    -- held 153 / 170 / 163 (169), loOver 0 / 5 / 38 (0), Shadow flicker 0 / 0 / 0.02, loOver 0 / 132 / 31 (0 / 0),
    -- Smite loOver 0 / 1 / 0 (0), Beast Mastery Turret flicker 0 / 0.02 / 0.03 (0.02), Affliction held 7 / 26 / 58
    -- (7; the default arm reads 45 / 49 on 21-60, L1793)
    shipped = {
        -- Equal to or under the bands arm on every set: L1783 (a stale usability answer under the harness's G7 delay)
        -- and L1791 (a return needs its own fact), the bands arm's causes. Arms 0.40 / 0.20 / 0.23 (bands the same),
        -- Fury L60 0.36 / 0.32 / 0.39 (bands 0.40 / 0.58 / 0.43), Fury L24 0.18 / 0.18 / 0.34 (bands 0.21 / 0.18 /
        -- 0.40)
        -- then harness-frames L1793 (5ee7dce0c; seeds 1-20 0.42 in both arms, 21 -> 22 flips): Arms 0.41 -> 0.43, the
        -- fights re-time from seed 10, every moved flip the L1783 stale class (no fact / stale) (integ5-trace-B-report.md
        -- move 5)
        -- harness-frames-5 (L1793, traced integ5 tracer A move 3b, fd666cd8a -> 5ee7dce0c): one client frame per event
        -- time re-times every fight; seeds 1-20 / 21-40 / 41-60 0.21 / 0.18 / 0.23 (was 0.18 / 0.18 / 0.34): s7
        -- sunder_armor > rend > sunder_armor (stale change, verdict return) and s11 heroic_strike > rend > heroic_strike
        -- (no-fact change, band return) come, s12 bloodrage > sunder_armor > bloodrage goes; all L1783 / L1791 kinds:
        -- Fury L24 0.19 -> 0.22
        -- lane eng3-p3 (L138 windows; seeds 1-20 0.24 + 0.01): Overpower's span runs to the world's own dodge time, so
        -- seed 3 t 99.0 shows Overpower inside it (96.16-101.16, the client's yes) and seed 9's oracle at 96.8; the
        -- boot re-times from seed 10, and the re-timed seed 19 meets one bloodrage > sunder_armor > bloodrage at t 100.8
        -- (the oracle changes there too; the near-tie class above): Fury L24 0.22 -> 0.25
        -- then lane ROWS-1 (L1850, traced; seeds 1-20 on 53639bfca 0.23 + 0.01): seed 4's t14.2 Sunder Armor PARRY goes
        -- back to Sunder when the swing's own wound lands past its core band (the default arm's row), so Sunder is
        -- shown again at t16.2 as the oracle shows it; the boot's later fights re-time (not located). Every
        -- tie_holder_wound give-back in the set (Sunder PARRY / MISS, Rend DODGE) matches the world's avoid: Fury L24
        -- 0.22 -> 0.24
        -- WT-1 (L2019 (3); seeds 1-20): Arms 0.42 -> 0.30, Fury L60 0.29 -> 0.30 (floor 0.37 -> 0.31), the measured + 0.01.
        -- Fury L24 0.21 -> 0.27 (floor 0.28; the oracle's own 0.38 -> 0.36), traced (wt1-report fix round): 7 -> 9 flips,
        -- the same two on both trees (seed 7 t 12.8 rend > sunder_armor > rend, no fact / a stale band; seed 9 t 5.0 rend >
        -- sunder_armor > rend, an avoid / no fact); gone: seeds 7 t 61.0, 10 t 8.2, 11 t 80.8, 12 t 56.6, 20 t 17.8; new:
        -- seeds 1 t 91.2 sunder_armor > rend (stale / aura), 3 t 91.0 rend > sunder_armor (avoid / none), 10 t 4.2 rend >
        -- sunder_armor (none / band), 15 t 56.0 and t 101.6 overpower > sunder_armor (band / stale), 17 t 60.2
        -- sunder_armor > rend (stale / none), 18 t 50.2 heroic_strike > sunder_armor (none / band). Every flip, gone or
        -- new, has a stale band read (L1783) or a change or return with no fact (L1791) on one side: re-timed fights
        -- loOver 2 (seed 11; Mac 49248731155 at 159246f98, bit-identical at 1628cd43f by core-110-review): the arm keeps
        -- the L2232 reading while M.FLICKER's Arms row reads 0 (d3b830062); baseline untraced (L2180)
        -- ARMS-111 (L2300; fb9d6ad0e, Mac shipped 49855111873 on 2575fd5e7, seeds 1-20 one boot): flicker 0.31 -> 0.08,
        -- the reading 0.07 (3 flips / 40.05 min = 0.075, oracle 0.10) + 0.01: a short usable answer read before a swing's
        -- rage no longer clips a band stamped at that swing (ARMS-ARM-FLICKER)
        -- FLOORS-W2C: flicker 0.08 -> 0.06, a tightening (Mac shipped 51051147413, seeds 1-20: reads 0.05)
        -- SWING-CLOCK-135: loOver 2 -> 0; flicker 0.06 -> 0.08 (0.07): the world now restarts the swing at a Slam, so other
        -- fights: 0.10 with the old clock, 0.07 with the new. All its flips are the old clock's too: one-poll near-ties
        ["Arms"] = { flicker = 0.08, cause = { flicker = "L2300 + swing-clock-135@817b50a00" } },
        -- fury-weapons round 3 (seeds 1-20, local round 2 reading + 0.01): the log's rage price, mechanism open (L2165)
        -- FLOORS 1.2.0 (L2324; Mac 50704723136 on the frozen tip 621d9d878, seeds 1-20 LuaJIT, the reading + 0.01): 0.50 -> 0.24 (0.23,
        -- oracle 0.70), under the label's 0.29 (the default arm's own reading)
        -- FLOORS-W2C: the Fury L60 row (flicker 0.24) is removed: judged on the label's .29; reads .28 (6 flips; .28 /
        -- .38 / .28, 20 over 60 fights, base 19). L2441's decay commits re-time seed 2 (pull rage 3.66 to 8.91),
        -- TRACE-W2C T4
        -- core-110 fix 2 (L2263, 51fbc93fa; Mac 49218767636 / 49248731155, seeds 1-20 LuaJIT): 0.24 -> 0.28, traced
        -- (CORE-C): one flip more, fight 10 t 76.6 (tick 369) bloodrage > execute > bloodrage, facts none / avoid. Fight
        -- 10's world, truth and rage (lo = est = hi, exact in this arm) are the same on both trees; two forecast waits on
        -- one swing tie within a poll (1.0655 vs 1.066 s; the unclamped tree has the same sub-ms order, 1.2152 vs 1.216),
        -- and the clamp's shorter off-hand lags re-time the poll that breaks the tie. A pre-existing near-tie (L2280:
        -- a stable tie-break for near-equal waits is 1.1.1 work), not a rage error: 0.25 -> 0.29 (the reading 0.28 +
        -- 0.01: 7 flips over 7472 ticks is 0.281/min, over a 0.28 floor)
        -- FLOORS 1.2.0 (L2324; Mac 50704723136 on the frozen tip 621d9d878, seeds 1-20 LuaJIT, the reading + 0.01): 0.29 -> 0.05 (0.04,
        -- oracle 0.64): the shipped twin of L2324's bands row, stale the same way
        -- SWING-CLOCK-135: 0.05 -> 0.09 (0.08, oracle 0.28), two more flips, both Rend shown one poll after the oracle's
        -- while the floor stands 0.2-0.8 under the truth: seed 15 54.0 (a re-timed fight), and seed 3 3.4, traced: the off
        -- hand swung at 3.27; the old clock still took its first swing for due (in 0.15 s) and so showed Rend in time by luck
        ["Fury L24"] = {
            flicker = 0.09,
            cause = { flicker = "floors-120@621d9d878 + L2165 + swing-clock-135@817b50a00" },
        },
        -- INTEG (integ/1.0.0-w3 stage 5, merged tree: shipped 0.21, bands 0.21, default 0.21): the shipped arm no longer reads
        -- worse than the default floor 0.22, so its Fury L24 row is dropped (the one rule) and the arm is judged on M.FLICKER
        -- INTEG (integ/1.0.0-w3 stage 6): the default floor is now 0.19 (lane R14) and shipped reads 0.21: its row is back
        -- L1813, a real flash (Fable batch 4 I2, owner ruling owed): scorch > frostfire_bolt > scorch at the mana
        -- band's crossing of 308.4, counted under L1791. 0.08 / 0.07 / 0.10, the bands arm the same; default 0 /
        -- 0.02 / 0
        -- then band-edge (L1947 round 2, see the bands arm's): seeds 1-20 0.10 + 0.01, one new flip seed 15 t 151.40
        -- then RES-1 (L1828; first_divergence 950cb85dd..43a312a01, seeds 1-20, shipped and bands per fight the same):
        -- fights 1-2 identical, fight 3 parts at its pre-pull (start mana 2170 -> 947: the dearest flip's floor kept
        -- after the 30 s gap, no pre-pull Evocation), fights 3-20 re-timed. flicker 0.10 -> 0.12 + 0.01: every counted
        -- flip on both trees is L1813's scorch > frostfire_bolt > scorch at lo 308.4, 6 -> 7 on the re-timed fights;
        -- heldReady 109 -> 122 (default floor 121)
        -- Frostfire { flicker = 0.11 } and Enhancement { flicker = 0.03 } dropped (lane R14, L1813; seeds 1-20 on
        -- e39b2db1a read 0 / 0): a return with no fact of its own waits one publish, so the band-edge flash is no
        -- flip (it now shows two publishes, S, F, F, S: loop.flips counts A, B, A only)
        -- band-edge (L1947 round 2, see the bands arm's): seeds 1-20 0.02 + 0.01, the one flip seed 13 t 80.00
        -- T1 (L1794, see the bands arm's): a regen pair of band crossings stamped on the world's 0.1 s regen step;
        -- inferred the harness's step (probe owed, L1800). Every value the bands arm's on the same set: SM Ruin 279 /
        -- 452 / 0, Destruction 303 / 0 / 0, Frost 4 / 49 / 0
        -- then band-edge (L1947 round 2, see the bands arm's): SM Ruin, Destruction, Frost, Elemental and Affliction
        -- read loOver 0 (stage 4 836403e07, seeds 1-20): their loOver fields removed
        -- FLOOR-1 (seeds 1-20 on floor-1b 750b09c04, the reading; L1814): Destruction's row dropped (reads 0 = the default: L1799, HAR-1b)
        -- The bands arm's untraced held-while-ready rows (L1799: they read MISS in that arm since batch 3), the shipped
        -- arm equal or under: Combat 168 / 161 / 173 (bands 169 / 173 / 177; default 160 / 157 on 21-60), Marksmanship
        -- Turret 219 / 218 / 211 (bands the same). Elemental 336 / 345 / 314, loOver 1 / 0 / 0 (bands the same; default
        -- 308 / 297): held icons at a mana cost crossing with bands on, likely L1797's waits (conditional on the G7
        -- probe, L1784), not traced. Warrior Protection held 400 / 304 / 374 (L1799; bands the same; default 289 /
        -- 331) and flicker 0.29 / 0.10 / 0.13 (bands 0.29 / 0.12 / 0.12): its 0.25 -> 0.29 is L1791 (Fable batch 4
        -- m1), the rest above the default 0.11 untraced (L1823)
        -- FLOOR-1 (seeds 1-20 on floor-1b 750b09c04, the reading; L1814): Combat held 168 traced (L1797 / L1784, HAR-1b); Marksmanship
        -- Turret's row dropped (199 in every arm, L1799, HAR-1b). The one rule's rows: Guardian held 285 (L2125
        -- re-timed) and loOver 5 (untraced; 3 with L2125 reverted, 5 with it, ledger L2125), Arcane 93, Shadow 420, Shadow Brand 1 (L1814)
        -- FLOORS-130 (Mac shipped 51267554860 on d3f337aa8): Combat 168 -> 166, a tightening
        ["Combat"] = { heldReady = 166, cause = { heldReady = "L1797 + L1784" } },
        -- re-pin 09ff1b358c (DRU-C; seeds 1-20, LuaJIT, A/B on one tree at 82f5f533c, a4bb / 09ff Guardian .simc):
        -- heldReady 285 -> 293. loOver 5 -> 6 (the reading; Mac shipped 49147485339 on ffa6585b1; controller ruling
        -- L2257): every counted poll on both packs is a fight's last (the world's stop, 183.0 s), pre-existing (a4bb seeds
        -- 2, 5, 8, 9, 20: 5). Printed at all six 09ff polls (DRU-E, PUC fold prints, seed = seed0 + f): the CombatEnd
        -- beat takes the out-of-combat decay off the pool, then a rage band stamped BEFORE the stop puts the pre-decay
        -- value back (beat() starts no band hold), lo over the truth: seed 2 band 12-13 @ 182.075 (truth 10.75), 6 6-7 @
        -- 178.600 (4.75), 8 23-24 @ 182.724 (22.25), 10 13-14 @ 182.107 (11.75), 13 12-13 @ 181.182 (11.25), 14 12-13 @
        -- 180.874 (11.25). Shared belief (Warrior's rage decay takes the same beat): ledger L2257, fix with the 1.1.1
        -- belief work. Seed 8's poll before the stop (182.800, hi 14.99 under the truth 23.5) is L2243's class
        -- (printed, DRU-F reading DRU-E's print): Lacerate's short answer read 0.076 s after a white swing's +11.5,
        -- before the gain shows to the usable check, pins the pool under its cost over the live band's 23
        -- FLOORS 1.1.1 (L2290): loOver 6 -> M.FLICKER's 0, the reading (Mac shipped 49310999437 on e941a9a0e). L2257 is
        -- HIDDEN by the stop-poll fix, NOT fixed: the six polls were each a fight's last, and the power poll counts in
        -- combat only (loop.lua inCombat, t < stopAt since 6123668a5), so the poll that showed them is no longer
        -- counted; beat() still starts no band hold (its fix gets its own red spec on beat(), L2257)
        -- ARMS-111 (L2300; Mac shipped 49855111873 on 2575fd5e7; bands reads 0): loOver 0 -> 1. Seed 9: a dodged cast
        -- booked as landed (wound row 0.039 s later), CDM verdict refund 12 on a band already holding it
        -- (I.VerdictRefund, no band guard); exposed by fb9d6ad0e re-timing; fix L2309 (1.2.0)
        -- WORLD-2A (L127; seeds 1-20, Mac shipped 50935689052 on 7a0c37473 = local LuaJIT): heldReady 293 -> 110, the
        -- reading. 293 -> 103 is arms-111's (fb9d6ad0e: Mac 49826760665 -> 49855111873), never floored; 103 -> 110 is the
        -- armor: the bear no longer dies (14 of 20 fights ended at its death), all 7 in the ticks past the base fights'
        -- ends, 103 = 103 seed by seed before them, the default row's classes with four waits of 1 s under a short
        -- answer's top (seeds 4, 5, 12, 13; in both)
        -- FLOORS 1.3.0 (L2480, ruling-world2c D): loOver 1 -> M.FLICKER's 0, the reading (Mac shipped 50978341211 on 1310cd0ee)
        -- FLOORS-130 (Mac shipped 51267554860 on d3f337aa8): heldReady 110 -> 108, a tightening
        ["Guardian"] = {
            heldReady = 108,
            cause = { heldReady = "arms-111@fb9d6ad0e + L127" },
        },
        -- Balance (DRU-C; seeds 1-20, LuaJIT, A/B on one tree at 82f5f533c, the a4bb Balance .simc / the 09ff one;
        -- the Mac shipped 49075945280 the same): heldReady 47 -> 55 (every held tick Wrath shown under 0.1 s from ready
        -- at a truth 0.4-2.1 over its 120 cost: the regen-step cost crossing of the default row), flicker 0 -> 0.07 (the
        -- reading 0.06 + 0.01, the oracle's own 0.06): two flips at a Moonfire's fall, seed 1 t 92.60 moonfire > wrath
        -- > moonfire (the DoT 0.20 s from its end, ours Wrath for one poll) and seed 20 t 79.00 wrath > moonfire > wrath
        -- (Moonfire shown 0.20 s before the DoT's end, then Wrath pressed): the 09ff list's Moonfire-when-down line
        -- against a poll at the DoT's last 0.2 s, no fact at either change; the list edge is traced, the mechanism inside
        -- the poll that shows the other icon for one poll is untraced, no defect shown (DRU-D, review minor 5)
        ["Balance"] = {
            flicker = 0.07,
            heldReady = 55,
            cause = { flicker = "untraced", heldReady = "L1814 + dru-110@1f0f3ba10" },
        },
        -- core-110 fix 1 (L2264, 6123668a5; Mac 49218612983 -> 49218669492, seeds 1-20 LuaJIT): heldReady 420 -> 419
        -- CORE-REGEN-LOOPS (L2349; seeds 1-20 local LuaJIT on 2bce91957, base integ a7ecee450 419, Mac e11de0005 479):
        -- heldReady 419 -> 448: base's 419 class (mind_flay at its 102.5 crossing, lo and the continuous floor under the
        -- cost, L755) plus 29 ticks (seeds 7, 9, 16, 20) with the continuous floor at or over the cost after a band's exact
        -- read and the published floor one 0.1 s step (2.88 at 28.8/s) under it: the whole-step floor's designed wait
        -- REPIN-135-PRIEST (seeds 1-20 local LuaJIT): 448 -> 7, both arms alike; the cause of the default row's move. The 7 ticks
        -- left are not traced
        ["Shadow"] = { heldReady = 7, cause = { heldReady = "untraced" } },
        ["Shadow Brand"] = { heldReady = 1, cause = { heldReady = "L1814" } },
        -- re-pin a4bb3482df (RP-SHA, local shipped run): Elemental reads 303, the default floor's, so its row is dropped
        -- re-pin a4bb3482df (RP-PAL, Mac shipped run 46922643827 on a446173c2): Holy Shock loOver 5 (the default arm's 4;
        -- heldReady 51, agreement .967), the same untraced lo-over-truth shape at the world's a4bb regen; WORLD-2 (L2173,
        -- the world's regen at its log's 32.52 outside, was 52.36): loOver 5 -> 0, heldReady 68, so the row is dropped
        -- then batch 5 (controller ruling, stage 3; seeds 1-20 on 9a8a95e23): flicker 0.30 -> 0.31, heldReady 400 -> 391.
        -- The Rows.lua gate (df3072694, L1810) keeps a cast's own-stamp MISS on the cast, and the frames-merge step
        -- (integ5 tracer C, seed 16 t166.0, the L1783 stale class: 17 -> 18 flips, 0.304/min) now shows in this arm too:
        -- its 20 per-seed rows are identical to the bands arm's; held 394 -> 391 and agreement 0.966 -> 0.968 improve.
        -- Inferred: the viewer verdict used to re-time the shipped fights away from that flip
        -- then lane eng3-p3 (L138 windows; seeds 1-20, the reading: heldReady 422, flicker 0.20): the owner-approved
        -- one-update wait (2026-11-28) refuses the client's yes at Revenge's exact expiry poll (avoid age 5.00; 21
        -- polls in 20 fights, 16 yes and 5 short, none with the window up and the client's no); first divergence seed 3 t 69.8 (base
        -- pressed Revenge, the head Shield Block; that fight 22 ticks longer, held 2 -> 15), then re-timed seeds 7
        -- (+10), 8 (+11), 15 (+4): heldReady 391 -> 422
        -- then WT-1 (L2019 (3), the Protection world's armor included; seeds 1-20, shipped and bands the same per fight):
        -- flicker 0.20 -> 0.13 (8 flips, each a stale band read or a fact-less change), heldReady 422 -> 304 (under the
        -- default floor 318: no row)
        -- then re-pin a4bb3482df (RP-WAR; seeds 1-20, the reading, bands the same): the new pack (8bf7f4609, the talents
        -- unchanged): flicker 0.13 -> 0.17 + 0.01, heldReady 304 -> 319 (default floor 295); the flips then not traced by name, since traced by HAR-1b (L1783 + L1791, as the bands row below)
        -- RAGE-WORLD alone (L2348): the row (flicker 0.18, heldReady 319) goes, under M.FLICKER's new 0.24 / 391 (an arm
        -- row names only a worse reading); this arm is not read on that tip: the Mac set reads it
        -- then the Mac set (50624058273 on 11c52fe50; seeds 1-20, LuaJIT): flicker 0.27 (oracle 0.98) + 0.01, heldReady
        -- 124 (no field). 14 flips, classed first match (rage-world-alone-ruling-2; fcls.py on the local reading, the
        -- same line): a fact before the hold 3, identical in the oracle 2, the clock near-tie 2 (L1791, L2397), the
        -- oracle's own flip a poll late under the hold 2, a stale short answer after a booked tick or band pin takes
        -- the icon back 5 (L1783's cause, L2312's shape: s16 123.80, s18 10.00, 124.00, 129.00, 141.40; the top a whole
        -- point under the truth, so ours presses Rend for Sunder once, Sunder for Shield Slam three times and skips the
        -- oracle's Demoralizing Shout once). Fix: the rage belief lane after 1.2.2 (L2312, L2400)
        -- PROT-REPIN-121 (Mac 50897354374 on 0b9b740e3, seeds 1-20 LuaJIT): Warrior Protection reads 0.16 (oracle 0.60),
        -- under M.FLICKER's 0.30: the row goes (an arm row names only a worse reading)
        -- L2443 (floors-121-ruling 2): the row is back at the reading + 0.01, so the gated arm is not loosened to the
        -- default's 0.30 (ONE_RULE_EXCEPTIONS): 0.16 (oracle 0.60) on 0ae7d3e75, Mac 50921536605, seeds 1-20 LuaJIT
        -- L2397 is fixed (eng-l2397@3810aef80): the clock near-tie classes above naming it are history.
        -- FLOORS-W2C (Mac 51051147413, seeds 1-20 / 21-40 / 41-60): flicker 0.17 -> 0.13: .125 / .072 / .227 (7 / 4 / 13,
        -- 24 over 60); heldReady 72: 72 / 92 / 72 (top under the truth 53, hold 10); loOver 1: 1 / 0 / 0.
        -- Bands: agreement .9545 / .9550 / .9572, held 81 / 94 / 73, flicker .124 / .091 / .192 (7 / 5 / 11), floor over
        -- 1 / 0 / 0. Live-like: agreement .9510 / .9473 / .9518, held 58 / 91 / 85, flicker .125 / .091 / .245 (7 / 5 /
        -- 14), floor over 1 / 2 / 0.
        -- FLOORS-130 (timing-130e-ruling.md; Mac shipped 51267554860 on d3f337aa8, seeds 1-20 / 21-40 / 41-60): the Shield
        -- Block line (sb-11601). flicker 0.13 -> 0.17: .156 / .157 / .188 (9 / 9 / 11 flips; 24 over 60 before). heldReady
        -- 72 -> 87: 87 / 91 / 112 (Shield Block +11, rule E +4). loOver 1 -> 2: 2 / 1 / 1, opens at our own Heroic
        -- Strike's swing. readyShort stays 0 by the forecast's tie (L2512)
        ["Warrior Protection"] = {
            flicker = 0.13, -- RAGE-FLOOR-135: 0.17 -> 0.12, the phantom hit after a Heroic Strike
            heldReady = 73,
            cause = {
                flicker = "sb-11601@ff0841fd1 + L2400 + L2468 + L2318 + L1791 + swing-clock-135@817b50a00",
                heldReady = "L2391 + L2468 + sb-11601@ff0841fd1 + timing-130e@d3f337aa8",
            },
        },
        -- new pack (RP-WAR, re-pin a4bb3482df; seeds 1-20, the reading 0.31 + 0.01; default 0.08): the flips not traced
        -- FLOOR-1 (seeds 1-20 on floor-1b 750b09c04, the reading; L1814): 0.298 + 0.01 -> 0.31 (HAR-1b: 13 of 16 flips L1783, the rest
        -- L1791 or oracle-identical; L2125 re-timed 0.31 -> 0.30)
        -- FLOORS 1.2.0 (L2324; Mac 50704723136 on the frozen tip 621d9d878, seeds 1-20 LuaJIT, the reading + 0.01): 0.31 -> 0.07 (0.06,
        -- oracle 0.14)
        -- FLOORS-130 (timing-130e-ruling.md; Mac shipped 51267554860 on d3f337aa8, seeds 1-20 / 21-40 / 41-60): 0.07 -> 0.11:
        -- .099 / .065 / .020 (5 / 3 / 1 flips; 10 > 9 over 60 fights by rule E). E's flash on a rage row read a poll late 2 >
        -- 8, near-ties 8 > 1; first s1 158.0
        ["Fury 2H L60"] = { flicker = 0.11, cause = { flicker = "floors-120@621d9d878 + timing-130e@d3f337aa8" } },
        -- Shipped only, traced (arms-trace-2, L1823). Balance held 194 / 187 / 165 against the bands arm's 189 / 174 /
        -- 174 and the ttd arm's 189 (seeds 1-20): re-timed fights after one viewer fact: seed 6 t7.6, without the
        -- viewer the belief drops a landed Insect Swarm on an avoid row and recasts it; all 5 extra polls are Wrath's
        -- cost crossing one poll late (L1118). Feral flicker 0.04 / 0 / 0, two flips on seeds 1-20 (bands 0 / 0.02 / 0;
        -- the ttd arm 0.02 on 1-20): G7 stale-usability return (L1784): a return from a reading older than the band
        -- (seed 12 t78.2; seed 2 t47.2), the shipped arm's viewer re-times the boot after seed 4 t75.4's missed Rake
        -- then harness-frames L1793 (5ee7dce0c; seeds 1-20 201, the I1 viewer fix reversed reads 201 too): 194 -> 201,
        -- every held tick Wrath within 0.25 s (L1118), the fights re-timed from seed 1 (default 189 -> 183)
        -- (integ5-trace-B-report.md move 4)
        -- then rip-orphan (L2005; 63825dc0a, seeds 1-20, shipped only): 201 -> 202. Seed 6 t 7.6: an avoid row undid our
        -- Insect Swarm (7.4) in the drain of the light's LONG open, which stayed up for the fight (rule 1 could not close
        -- it); now its DOWN closes it at 19.6 and ours recasts Insect Swarm as the oracle does (top insect_swarm ->
        -- starfire 79 gone, insect_swarm -> wrath 71 -> 4, agreement 0.991 -> 1.000). The fight re-times from there
        -- (seeds 6-20); every held tick of seed 6 on both trees is Wrath's cost crossing within 0.21 s (L1118): 8 -> 9,
        -- seeds 7-20 net 0
        -- lane R14 (e39b2db1a, seeds 1-20): Balance flicker 0 -> 0.03 (0.02, one flip: seed 14 t 27.8): a white swing's
        -- MISS row landing just after Insect Swarm's refresh (the aura already up, so no light since the cast) is paid to
        -- Insect Swarm (cast_avoid_wide); the undo is a counted fact, Insect Swarm shows one publish, the next read
        -- re-opens it (lane report 1c; base's hold hid it)
        -- lane R14 review round (aa1123e17, seeds 1-20): Feral reads 0.02 (one flip, seed 2 t 59.0: the point-fact undo
        -- class, as M.FLICKER's row); M.FLICKER's 0.13 would leave the arm loose, so its own row at the reading + 0.01
        -- FERAL-SPEND (L2125; seeds 1-20 local LuaJIT, base 815739a06 / fix 2adccee0a: flicker 0 / 0, retracted 0 / 0,
        -- readyShort 0 / 0, heldReady 321 / 328, loOver 1 / 0): heldReady 324 (M.FLICKER's) -> 328, re-timed fights:
        -- the held count of seeds 1, 11, 12 unchanged (only seed 1's fight identical: 11 and 12 re-time too), the others
        -- move both ways (-4 .. +6), and no held tick falls inside the 0.4 s after an avoided Rip or Bite (the hold
        -- itself holds nothing here)
        -- FLOOR-1 part 3 (FABLE-FOR-OWNER item 1): Feral flicker .03 -> 0 (reads 0.00 since stage 23; a 0 takes no cause; the row
        -- stays: M.FLICKER's 0.13 would loosen it); shipped Balance's row (.03 / 202) dropped: reads 0.00 / 47 since stage 23, and
        -- M.FLICKER's 0 / 51 is tighter
        -- FLOORS 1.2.0 (Mac shipped 50704723136 on the frozen tip 621d9d878, seeds 1-20): heldReady 328 -> 313, the reading
        -- (over the default's new 297)
        ["Feral"] = {
            flicker = 0,
            heldReady = 313,
            cause = { heldReady = "floors-120@621d9d878" },
        },
        -- Feral { flicker = 0.05 } dropped (batch 5 one rule, 9a8a95e23): seeds 1-20 read 0, inside M.FLICKER
        -- batch 5 one rule (L1814): rows the arm read inside the old M.FLICKER floors, named once the default table
        -- tightened to its seeds 1-20 reading (integ/batch5 9a8a95e23, + 0.01 on flicker / retracted). Each reading is
        -- unchanged against forever b72b09cd0's bands run (batch 4, 76cc46e51; Subtlety 184 there), the bands arm the same on every row; the
        -- difference from the default arm is the arm's own (bands on), not traced: Fire retracted 0.02 / readyShort 1
        -- (default 0 / 0; old floor 0.02 / 1), Subtlety held 181 (172; 216), Survival flicker 0.02 / held 84 (0 / 83;
        -- 0.04 / 107), Survival Melee held 274 (273; 295), Destruction held 1 (0; 1, merged into its loOver row)
        -- Fire's retracted .03 / readyShort 1 rows dropped (FLOOR-1 part 3, FABLE-FOR-OWNER item 1): both arms read 0 / 0 since stage 3 (RES-1)
        -- re-pin a4bb3482df (RP-ROG, Mac run 46923818514): 181 -> 197, the a4bb pack (the default row's A/B)
        -- re-pin 2ba0dc8425 (rogue-repin@e0694fb14; Mac shipped 48397952850, seeds 1-20): 197 -> 175, the reading; kept
        -- under the default's 208 (ONE_RULE_EXCEPTIONS: dropping it would loosen the gated arm to 208)
        -- FLOORS 1.2.0 (Mac shipped 50704723136 on 621d9d878, seeds 1-20): 175 -> 174, the reading; under the default's
        -- 193 (bands 183, no row)
        -- FLOORS-130 (Mac shipped 51267554860 on d3f337aa8): 174 -> 172, a tightening
        ["Subtlety"] = { heldReady = 172, cause = { heldReady = "floors-120@621d9d878" } },
        -- shipped flicker 0 -> 0.03 (RET-FLICKER trace 12-20, seeds 1-20 local LuaJIT = Mac 50582871055, 55df58108): one
        -- flip, seed 9 at 121.2 (SoR -> Judgement -> SoR, oracle 0): lo 6.2 under truth puts SoR's cost crossing 0.02 s
        -- after the predicted swing that closes the twist (L2349 whole-step grid + the pre-existing regen floor-rate
        -- gap); the swing's poll returns SoR on mainhand_remains' 0 read (pre-existing, the oracle's too, L2396).
        -- Exposed, not a value over truth. 1 flip / 46.49 min = 0.0215 > 0.02 unrounded
        ["Retribution"] = { flicker = 0.03, cause = { flicker = "ret-flicker@55df58108 + L2396" } },
        -- then band-edge (L1947 (1) edgeFloor, stage 4 836403e07, seeds 1-20, bands and shipped the same; controller
        -- ruling L1957): heldReady 84 -> 85: the rung top kept after a short answer removes seed 18 n 846's held tick
        -- (strider_kick pressed a poll earlier), which re-times seeds 19-20 (+2, other fights from tick 1)
        -- then RES-1 (L1828; first_divergence 950cb85dd..43a312a01, seeds 1-20, shipped and bands per fight the same):
        -- fights 1-9 identical, fight 10 parts at its pre-pull (the dearest flip's floor kept after the 30 s gap), fights
        -- 10-20 re-timed: heldReady 85 -> 94 (default floor 92)
        -- hun-110 (HUN-F, L2234; seeds 1-20 LuaJIT on hun-110 727bb12dd, bands and shipped the same): loOver 8 = one
        -- episode, seed 11 t 49.2-50.6, lo 0.388 over the truth: the belief's five-second rule ends at 49.1385, between the
        -- world's 0.1 s steps, and the world pays its 49.1-49.2 step at the in-rule rate (belief 22.75 x 0.1385 + 31.50 x
        -- 0.0615 = 5.0885 vs the world's 2 x 2.275 = 4.55; the belief was 0.150 under at 49.0: 0.388 over, held by equal
        -- slopes until the 50.8 band) = L2124's class. Flicker 0.02 (seed 4 t 13.8 arcane_shot > aimed_shot_rank1 >
        -- arcane_shot) not floored, left red for the CORE lane: traced (HUN-G) to the core counting our Auto Shot's
        -- cast success as our own action (Events.lua UNIT_SPELLCAST_SUCCEEDED -> Output.Acted), which disarms the steady
        -- icons' return hold; a scratch A/B skipping Acted for a `rangedSwing` ability reads 0.00
        -- core-110 fix 3 (L2261, 7b19cfb88: a `rangedSwing` ability's success is no Acted): shipped flicker 0.02 -> 0.00,
        -- held 177, loOver 8 unchanged (seeds 1-20 LuaJIT at the core-110 fix-3 head; Mac shipped 49218925468 and
        -- 49222582943 read 0.00 / 177): the default flicker floor 0 holds
        -- bands-111 (L1967; 98f01f26f band.stamp 0.15 + the pair's start read at its whole point: Mac shipped 49704239839
        -- reads 0; 69af4ec35 keeps it 0, Mac shipped 49740756316; f99790adc too, Mac shipped 49776315221): loOver 8 -> 0,
        -- row dropped (M.FLICKER's 0)
        -- FLOORS 1.1.1 (L2290): loOver 32, the reading (Mac shipped 49310999437 on e941a9a0e, seeds 5 and 14: 25 + 7 polls),
        -- now that M.FLICKER's row is 6 (was 4490 for every arm); cause untraced, as the default row's. Slack table: flicker
        -- 0.03 (untraced) dropped: reads 0.00, and L2258's 0.02 covers the default arm only, so the shipped arm keeps its own flicker 0
        -- row (Mac 49391357308; ONE_RULE_EXCEPTIONS); only bands inherits the 0.02
        ["Survival"] = {
            loOver = 32,
            flicker = 0,
            heldReady = 121,
            cause = { loOver = "untraced", heldReady = "rp-small@d69c3586d" },
        }, -- 94 -> 121 (re-pin a4bb3482df, Mac shipped 47001312476, seeds 1-20): the refreshed world (default arm 92 -> 107); own A/B in rp-small-r2: the old world on this arm reads 94
        -- FLOORS 1.2.0 (Mac shipped 50704723136 on the frozen tip 621d9d878, seeds 1-20 LuaJIT, the readings): the label rows
        -- tightened to the default arm's reading (Enhancement 163 -> 14, Frost 113 -> 0, Elemental 60 -> 0); this arm reads
        -- more, so it keeps its own (shipped and bands read the same here). The excess over the default is the arm's own
        -- re-timed fights (bands, time to die and the Cooldown Manager on), not traced; each still a tightening (from 163 /
        -- 113 / 60). Frost's flicker reads 0 here, under the label's 0.04: no field (frost-flicker-ruling left it to FLOORS;
        -- a bands row names only a worse reading, and the two arms name the same fields)
        ["Enhancement"] = { heldReady = 42, cause = { heldReady = "floors-120@621d9d878" } },
        -- REPIN-135-MAGE (seeds 1-20, local LuaJIT, shipped and bands alike, traced tick by tick): one poll late at a cost
        -- crossing on a dry pool (gap BQ, lo at most 3.5 under it, the truth over). Frost 5 -> 15: its f93a490633 talents (Frostbolt 247
        -- -> 221: more casts on the dry pool). Arcane Fire, Fire and Frostfire were under the default's old rows (263 / 174 / 121),
        -- which now read 0. Fire's flicker 0 -> 0.02 (one flip in 60 min, seed 14 at 7.6: scorch, evocation, scorch): mana.lo
        -- crosses Pyroblast's 440 as the GCD ends; its fights re-rolled by the world's Missile Barrage roll at the cast
        -- LANDING-135 (its Frostbolts fly, from 8 yd; Winter's Chill at the landing; seeds 1-20 / 21-40 / 41-60, LuaJIT): Frost
        -- 15 -> 17, re-timed and not worse: 17 / 14 / 15 against 16 / 12 / 26 before the mend in the same world (15 / 11 / 16
        -- with no flight). FROST-TRACE-135 (that world on 0ff3acb8c): seeds 1-200 hold 167 polls in 2532 short-pool bolts
        -- against 176 in 2553 before it. The first icon to differ: seed 1 at 12.4, a bolt on the bar at 4 stacks; its 5th
        -- counted at the bar's end (Cone of Cold next), now 0.27 s later (a Frostbolt first). Every held poll is the cost
        -- crossing above: one poll, 0.06-0.08 out, mana.lo at most 2.2 under the cost, the truth over it, no pick
        -- behind a landing: the belief's mana floor, not the landing's event
        ["Frost"] = { heldReady = 17, cause = { heldReady = "landing-135@c3d0a7c9c" } },
        ["Arcane Fire"] = { heldReady = 1, cause = { heldReady = "repin-135-mage@a63952432" } },
        ["Fire"] = {
            flicker = 0.02,
            heldReady = 6,
            cause = { flicker = "repin-135-mage@a63952432", heldReady = "repin-135-mage@a63952432" },
        },
        ["Frostfire"] = { heldReady = 3, cause = { heldReady = "repin-135-mage@a63952432" } },
        -- ROUND-FIX (Mac 51889603160 on 874f5e737, shipped and bands alike; untraced): 3, over the default's new 0
        ["Holy Shock"] = { heldReady = 3, cause = { heldReady = "repin-135-paladin@874f5e737" } },
        ["Elemental"] = { heldReady = 2, cause = { heldReady = "floors-120@621d9d878" } },
    },
    -- The live arm's own bars (timing-130e-ruling.md 6; Mac live 51267622857 on d3f337aa8, seeds 1-20): record-only until two
    -- integration tips in a row read with no miss and the Sunder Armor miscount (L2512 part 3) is traced. Full rows: every
    -- field at this arm's own reading (ONE_RULE_EXCEPTIONS). Agreement is the reading rounded down.
    live = {
        ["Warrior Protection"] = {
            agreement = 0.968,
            flicker = 0.08,
            retracted = 0,
            readyShort = 0,
            heldReady = 76,
            loOver = 0,
            cause = { agreement = LIVE, flicker = LIVE, heldReady = LIVE },
        },
        ["Arms"] = {
            agreement = 0.993,
            flicker = 0.08,
            retracted = 0,
            readyShort = 0,
            heldReady = 28,
            loOver = 0,
            cause = { agreement = LIVE, flicker = LIVE .. SC, heldReady = LIVE },
        },
        ["Fury L60"] = {
            agreement = 0.960,
            flicker = 0.01,
            retracted = 0,
            readyShort = 0,
            heldReady = 30,
            loOver = 0,
            cause = { agreement = LIVE, flicker = LIVE, heldReady = LIVE .. RF },
        },
        ["Fury L24"] = {
            agreement = 0.954,
            flicker = 0.09,
            retracted = 0,
            readyShort = 0,
            heldReady = 57,
            loOver = 0,
            cause = { agreement = LIVE, flicker = LIVE .. SC, heldReady = LIVE .. RF },
        },
        ["Fury 2H L60"] = {
            agreement = 0.967,
            flicker = 0.05,
            retracted = 0,
            readyShort = 0,
            heldReady = 99,
            loOver = 0,
            cause = { agreement = LIVE, flicker = LIVE, heldReady = LIVE .. RF },
        },
        ["Guardian"] = {
            agreement = 0.994,
            flicker = 0.04,
            retracted = 0,
            readyShort = 0,
            heldReady = 108,
            loOver = 0,
            cause = { agreement = LIVE, flicker = LIVE, heldReady = LIVE },
        },
    },
}

-- Where the one rule is not uniform across the three tables (L1889 item 7; refactor lane 4 listed them, no floor
-- value changed): { table, label, field, why }. pack_gate_spec holds every field named in one arm table and not the
-- other to this list. Arm readings: gate-ab on 672c0df31 (the bands arm MISS rows are L1799's).
M.ONE_RULE_EXCEPTIONS = {
    {
        "shipped",
        "Fury L24",
        "flicker",
        why = "FLOORS 1.2.0 (L2324): bands reads 0.16, under M.FLICKER's 0.21, and a bands row names only a worse reading",
    },
    {
        "shipped",
        "Warrior Protection",
        "flicker",
        why = "floors-121-ruling 2 (L2443): the gated arm is read alone; bands reads 0.07 under M.FLICKER's 0.11 (RAGE-FLOOR-135), and a bands row names only a worse reading",
    },
    {
        "shipped",
        "Warrior Protection",
        "heldReady",
        why = "FLOORS-W2C: the gated arm is not loosened to M.FLICKER's 502; bands reads 78 (RAGE-FLOOR-135), and a bands row names only a worse reading",
    },
    {
        "bands",
        "Fury L24",
        "loOver",
        why = "RAGE-FLOOR-135: M.FLICKER's row fell to 0; bands reads 1 (s8 5.2), shipped 0, and an arm row names only a worse reading",
    },
    {
        "shipped",
        "Combat",
        "heldReady",
        why = "ENERGY-CEIL: bands reads 167 (Mac 51267589553), under M.FLICKER's 175, and a bands row names only a worse reading",
    },
    {
        "shipped",
        "Balance",
        "flicker",
        why = "DRU-C: bands reads 0 (Mac 49075960858), M.FLICKER's 0; only the shipped arm's fights read 0.06",
    },
    {
        "shipped",
        "Balance",
        "heldReady",
        why = "DRU-C: bands reads 54 (Mac 49075960858), M.FLICKER's 54; only the shipped arm's fights read 55",
    },
    {
        "shipped",
        "Guardian",
        "heldReady",
        why = "WORLD-2A: bands reads 108 (Mac 51267589553), under M.FLICKER's 276, and a bands row names only a worse reading",
    },
    {
        "shipped",
        "Feral",
        "flicker",
        why = "lane R14 review round: bands reads 0, under M.FLICKER's 0.13, and a bands row names only a worse reading",
    },
    {
        "shipped",
        "Survival",
        "flicker",
        why = "shipped reads 0.00 (Mac 49391357308); default 0.02 is L2258's, and the owner's bar for Survival is 0",
    },
    {
        "shipped",
        "Subtlety",
        "heldReady",
        why = "FLOORS 1.2.0: bands reads 180 (Mac 51267589553), under M.FLICKER's 190, and a bands row names only a worse reading",
    },
    {
        "shipped",
        "Fury 2H L60",
        "flicker",
        why = "FLOORS-130: bands reads 0.04 (Mac 51267589553), under M.FLICKER's 0.05, and a bands row names only a worse reading",
    },
    {
        "FLICKER",
        "Fury L60",
        "retracted",
        why = "reads 0.00 (WT-1, L2019) and floors 0: the one rule's + 0.01 would loosen it, and a floor only moves down",
    },
    {
        "live",
        why = "the whole arm (timing-130e-ruling.md 6): its rows name every field at its own reading, better or worse",
    },
}

-- Our first-icon flicker at most the oracle shadow's plus K, every gated 20-fight loop: the widest measured gap rounded
-- up to the next 0.1. It tightens the bar when a change lowers the oracle's own flicker. 1.8 -> 0.5 (forever-gap-bd,
-- 2026-10-26, the press rule and gap BD's cast bar; every gated pack but a row's own flickerK, seeds 1-20 / 21-40 /
-- 41-60): the widest gap is
-- Fury L60 seeds 21-40, 0.70 vs 0.23 (0.466); next Protection seeds 1-20, 0.46 vs 0. Before, Balance seeds 1-20 read
-- 2.36 vs 1.23 on f09656c8e (gap 1.13: the old comment's oracle 0.65 was stale), all of it gap BD's invisible cast bar.
M.FLICKER_K = 0.5

--- The first-icon agreement bar of `label` in the current arm: the arm's own (M.ARM_FLOORS), else M.AGREEMENT_BY's,
--- else 0.85.
function M.agreementBar(label)
    local own = (M.ARM_FLOORS[ab.arm()] or {})[label]
    return own and own.agreement or M.AGREEMENT_BY[label] or 0.85
end

--- The flicker floors of `label` (M.FLICKER) and, unless `reported`, flicker <= oracle + FLICKER_K, reported next to
--- react p90 and the unmatched cost refusals (the line).
function M.flicker(label, r, line, reported)
    ab.batch(function() -- every failing field of the row is reported (L2123)
        M.flickerFields(label, r, line, reported)
    end)
end

function M.flickerFields(label, r, line, reported)
    local fl, own = M.FLICKER[label], (M.ARM_FLOORS[ab.arm()] or {})[label]
    if own then -- the arm's fields over the label's (M.ARM_FLOORS)
        local merged = {}
        for k, v in pairs(fl or {}) do
            merged[k] = v
        end
        for k, v in pairs(own) do
            merged[k] = v
        end
        fl = merged
    end
    if ab.ARMS[ab.arm()].agreement then -- (L2488) here, not in M.gate: a reported label (Guardian) has the row too
        ab.check(r.agreement >= M.agreementBar(label), label, "agreement floor: " .. line)
    end
    if fl then
        ab.check(r.flicker <= fl.flicker, label, "flicker floor: " .. line)
        ab.check(r.retracted <= fl.retracted, label, "retracted-ready floor: " .. line)
        ab.check(r.readyShort <= (fl.readyShort or 0), label, "ready-while-short floor: " .. line)
        ab.check(r.heldReady <= (fl.heldReady or 0), label, "held-while-ready floor: " .. line)
    end
    ab.check(
        r.loOver <= (fl and fl.loOver or 0),
        label,
        ("floor-above-truth floor (%d polls lo > truth + %.2f): "):format(r.loOver, loop.LO_EPS) .. line
    )
    if not reported then
        ab.check(
            r.flicker <= r.oracleFlicker + (fl and fl.flickerK or M.FLICKER_K),
            label,
            "flicker over the oracle's + K: " .. line
        )
    end
end

-- The CPU bar (D5), on the ratio of each tick's process CPU to the in-process calibration (loop.calibrate) re-timed
-- every loop.CAL_EVERY counted ticks (loop.ratios), not on ms: load from other processes slows both, so the bar does not
-- depend on what else runs, also when the load changes during a fight. 20-fight lines read under 0.6 quiet; load moves
-- a line by under 0.1 (Feral 3 fights: about 0.61 quiet, 0.63-0.70 under a 16-wide `make test`).
-- Per VM, the same headroom over the slowest loop spec (seeds 1-20, 32 solo lines): PUC 5.1.5 reads 0.27-0.59, bar 1.0
-- (1.7x); LuaJIT (compiler on, loop.calibrate interpreted) reads 0.11-0.36, bar 0.6 (1.65x).
local LUAJIT = rawget(_G, "jit") ~= nil
-- HEKILI_CPU_SCALE (a positive finite number up to 2, else 1) scales the LuaJIT bar for a runner whose interpreted calibration runs faster than
-- the PC's (the Mac, ~1.4: fury-cpu-trace, L2098); the local bar is unscaled.
function M.cpuScale(raw)
    local n = tonumber(raw)
    return (n and n > 0 and n < math.huge) and math.min(n, 2) or 1 -- capped at 2 (L2121 m2)
end
-- Only the LuaJIT bar scales (L2121 m2): PUC's bar stays 1.0 on every runner.
M.CPU_SCALE = LUAJIT and M.cpuScale(os.getenv("HEKILI_CPU_SCALE")) or 1
M.CPU_RATIO = (LUAJIT and 0.6 or 1.0) * M.CPU_SCALE
--- The effective bar on its own log line (L2121 m1), so a runner's scale is visible.
function M.cpuBarLine()
    return ("cpu bar %.3f (bar %.1f x scale %.2f, %s)"):format(
        M.CPU_RATIO,
        LUAJIT and 0.6 or 1.0,
        M.CPU_SCALE,
        LUAJIT and "LuaJIT" or "PUC"
    )
end
-- A one-fight line's bar (wowsims.gate's replay): headroom over a replay's ratio (PUC 0.23-0.60 quiet, about 20
-- calibration windows a replay); 1.2 times the loop bar.
M.CPU_RATIO_ONE_FIGHT = M.CPU_RATIO * 1.2

--- The engine's health, gated at any fight count: no error, raise, self-check miss, unlisted read or secret, CPU.
local barShown
function M.health(m, r, line)
    if not barShown then
        barShown = true
        print(M.cpuBarLine())
    end
    assert.are.same({ 0, 0, 0 }, { m.errors, m.raises, m.selfCheck })
    assert.are.same({}, m.misses)
    assert.are.same({}, m.secrets) -- no facade passthrough answered a secret (the traced first fight)
    local oneFight = m.cal ~= nil and #m.cal == 1
    assert.is_true(r.cpuRatio <= (oneFight and M.CPU_RATIO_ONE_FIGHT or M.CPU_RATIO), line) -- the ms mean and p99 reported
end

--- The engine and the first icon, gated at any fight count; `label` picks a re-based unmatched bar (M.UNMATCHED_BY).
function M.gate(m, r, line, label)
    ab.batch(function() -- every failing field of the row is reported (L2123)
        M.gateFields(m, r, line, label)
    end)
end

function M.gateFields(m, r, line, label)
    local at = label or "gate" -- loop_spec's bar checks pass no label
    ab.check(r.agreement >= M.agreementBar(label), at, line)
    ab.check(r.reactMedian <= 1 and r.reactP90 <= (M.REACT_P90_BY[label] or 3), at, line)
    ab.check((r.per100.gcd or 0) == 0 and (r.per100.cooldown or 0) == 0, at, line)
    -- our cost refusals the oracle shadow would not have made at that tick (loop.unmatched: the round-3 ruling); a
    -- refusal both make is the press protocol meeting the world's rage timing, kept visible in the raw rate
    ab.check((r.per100U.cost or 0) <= (M.UNMATCHED_BY[label] or M.UNMATCHED), at, line)
    -- every other refusal the oracle would not have made is 0; `casting` is our own cast bar meeting the press protocol
    for key, n in pairs(r.per100U) do
        ab.check(key == "cost" or key == "casting" or n == 0, at, line)
    end
    M.health(m, r, line)
end

--- `n` fights of `world` on a fresh boot (seeds `seed0` + 1 ..), the `<label> solo:` line printed (`tag` appended in
--- brackets), gated; `reported`: the engine's health and the label's M.FLICKER floors only (not M.gate's bars nor the
--- oracle + K bar), " (reported)" appended. DPS A/B and never-reacts are reported, not gated. Returns the summary
--- (`r.focus`: run A's in-combat ticks whose first record has `focus` set, kept out of the line) and the line.
function M.solo(label, world, n, seed0, tag, reported)
    local m = loop.tally(loop.new(world), n, { seed0 = seed0 })
    local r, line = loop.summary(m), loop.line(m)
    print(
        "\n" .. label .. " solo: " .. line .. (tag and " [" .. tag .. "]" or "") .. (reported and " (reported)" or "")
    )
    ab.batch(function() -- the gate's and the flicker's fields in one report (L2123)
        if reported then
            M.health(m, r, line)
        else
            M.gate(m, r, line, label)
        end
        if n >= 20 and not m.hold and (m.steady == 1 or m.steady == true) then -- the floors are the shipped display's
            M.flicker(label, r, line, reported)
        end
    end)
    return r, line
end

return M
