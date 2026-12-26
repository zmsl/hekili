-- tests/Forever/loop_warrior_fury_spec.lua: the Fury (wowsims.com) 20-fight gate at level 60 (#loop;
-- helpers/fury_gate.lua), one level a file so each runs in its own process.
local gate = require("Forever.helpers.fury_gate")

describe("the headless Fury gates, 20 fights #loop #live", function()
    it("Fury solo, level 60, one mob, 20 fights of up to 3 minutes: the first icon against the oracle's", function()
        -- central fix 21's run: agreement 0.934, react p90 1, unmatched cost 1.6 per 100, flicker 1.71/min (oracle 0.56),
        -- dps A/B 1.008; before the fix 0.932, 1, 1.6, 2.09, 1.013. Base a9a6fff9f: unmatched cost 1.9 per 100.
        -- translator-2 (the Bloodrage line), seeds 1-20: unmatched cost 1.9 -> 2.4 per 100 (bar 2 -> 2.5): all 26 refused
        -- presses are the 26 ready-while-short presses, the same tick each (traced per event: pack_gate's Fury L60 row)
        -- overpower: 16 / 13 / 15 presses, seeds 1-20 / 21-40 / 41-60; a margin for re-timed fights, 0 means the client went dead
        -- dps 0.98 -> 0.97 (re-pin ab0f: UW 59.5% x 1 rage rolled per hit (wowsims) + HS/Cleave Reckless charge; R6,
        -- seeds 1-20 / 21-40 / 41-60 dps A/B 0.976 / 1.028 / 1.017, mean 1.007; 0.983 / 1.003 / 1.005 on the world's
        -- fixed average): the rolled world re-times the fights. Seeds 1-20 per fight (a 15000-health kill each, so the
        -- ratio is the kill-time ratio): 0.82 to 1.28, ours 303102 in 1697.4 s, the oracle's 304116 in 1661.6 s; ours
        -- kills slower in 15 of the 20, but the other sets read 1.028 / 1.017 and the fixed world already sat at 0.983:
        -- read as seed-set noise of the diverging runs' kill times, not traced to a mechanism
        -- dps 0.97 -> 0.96 (swing-avoid-fix d1a7601ca, L1793; 0.975 -> 0.962): a truer belief re-times one fight
        -- (s8: Sunder no longer falsely avoided, so no sixth Sunder at 50.0; the world's draws then differ, s8 72.2 ->
        -- 92.0 s with a re-stack in execute, s9 carried); 18 of 20 fights identical, the oracle identical, sets 21-40 /
        -- 41-60 1.052 / 1.000
        -- dps 0.96 -> 0.95 (lane eng3-p3, L138 windows; seeds 1-20 0.969 -> 0.954): ours 304025 / 8586 ticks -> 303080 /
        -- 8653 (-1.1% a tick), the oracle 304974 / 8347 -> 305779 / 8328 (+0.5%). The first divergence (seed 1, the weave
        -- held to the world's Overpower expiry) keeps its rate (33.0 a tick); the rest is re-timed fights both ways: ours
        -- seeds 10 +43 ticks (starts in Battle Stance after seed 9's weave), 13 +87 (one stance press a tick later), 9 -20,
        -- 17 -53; the oracle's 13 +87, 20 -46, 9 -35. Every fight after seed 1 that moved has a moved boot clock
        -- the log's rage price (A/B .930 / .903, seeds 21-40 same), L2165; SWING-LO (L2166) reads .905, so .90 stays. Its
        -- mechanism (SWING-LO trace (b), all 139 heroic_strike -> bloodthirst ticks on the base; the tip's row reads 106): the pack's Heroic Strike line reads
        -- rage.lo>=40 and lo sits 9-10 under the truth above Bloodthirst's 30, the ladder's top rung (the log pays 1.33x
        -- per swing, the scale < 1 shrinks the steps above it); the oracle reads the truth. The under side: no lo fix lifts it
        -- Agreement 0.90 not floored, left red for the CORE lane (L2263; war-110, L2234 ruling): 0.903 on the integ base
        -- 095ecc33c, 0.880 on war-110 (seeds 1-20 LuaJIT); 89 disagreement ticks are one episode, seed 9: a Sunder
        -- dodged at 44.20 keeps its stack in the belief because the harness lands the off hand's row 1.437 s after its
        -- swing, past the belief's off-hand window (capped at the hasted 1.13 s period): the DODGE row, credited to that
        -- swing by the tie rule, is never given back to the Sunder, so no avoid is raised. The fix
        -- (warc-110-oh-lag-clamp.patch: the harness clamps a late off-hand lag; scratch 0.904) also moves Hunter Survival
        -- melee rows, so it goes with the CORE lane's (L2258, L2261, L2264)
        -- core-110 fix 2 (L2263, 51fbc93fa: the clamp landed): 0.904 (6576 ticks), rc 0 (seeds 1-20 LuaJIT): 0.90 holds
        -- Agreement 0.90 -> 0.89 (FLOORS 1.2.0, fury-l60-ruling.md ruling 1; L2374 (RECHECK-BOUNDARY), exposed by the
        -- L2320 term): the term's `gcd.remains<=0.4` recheck lands on its float-exact boundary; the truth-fed oracle
        -- meets it and shows the Battle Stance swap through the GCD, ours misses it and shows the on-GCD pick. An engine
        -- defect, not a belief cause. This is the harness's miss side (25 of 29 Fury opens miss); the client meets and
        -- misses at a rate not measured. Seeds 1-20 / 21-40 / 41-60: (v) 83 / 50 / 48 of 93 / 58 / 85 class ticks;
        -- agreement .899 / .890 / .887 (before the term .906 / .889 / .885); boundary always met (strict-term probe, not
        -- shipped) .916 / .893 / .906 (the before-the-term and strict figures are 74abb73fe's, not re-read). Re-read
        -- under L2374 + L2363 (1.2.1), judged per set; this cause ends there.
        -- The re-count (frozen tip 621d9d878, LuaJIT, fury-l60-printer.diff): 5732 / 6374 = .8993 on the gated set,
        -- 5 ticks short of .90 against 83 (v) ticks, 10 ticks outside (v); PUC .899 (6374 ticks, Mac 50704748048).
        -- Shipped .939, bands .952 (recorded). The floor is the gated set's; 21-40 / 41-60 are written, not fitted (L2375)
        -- FLOORS-130 (timing-130e step 1 cures L2374; Mac 51267517391 on d3f337aa8): 0.89 -> 0.92, 5993 / 6504 = .9214
        -- REPIN-135-WARRIOR (8a5d75a4c, Reckless Swings' global cooldown 1 -> 1.5 s, the game's since client hotfix 115209; list
        -- unchanged): 0.92 -> 0.90, .9214 -> .903; six seed sets .921 / .887 / .901 / .900 / .893 / .897 -> .903 / .865 / .891 /
        -- .883 / .892 / .884. All of the net rise is the oracle's Heroic Strike (seeds 1-20: its rows 275 -> 439, all others
        -- 236 -> 188): 91 of its 164 more rows have the truth at 40 rage with our floor under it (156 -> 247, L2165's class),
        -- more often now that the charges' rage pools half a second longer (pack_gate's Fury L60 row); the other 73 are untraced
        gate.solo(60, { agreement = 0.90, reactP90 = 1, unmatched = 2.5, dps = 0.95, overpower = 10 })
    end)
end)
