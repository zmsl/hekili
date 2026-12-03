-- tests/Forever/loop_warrior_fury24_spec.lua: the Fury (wowsims.com) 20-fight gate at level 24 (#loop;
-- helpers/fury_gate.lua), one level a file so each runs in its own process.
local gate = require("Forever.helpers.fury_gate")

describe("the headless Fury gates, 20 fights #loop", function()
    it("Fury solo, level 24, one mob, 20 fights of up to 3 minutes: the first icon against the oracle's", function()
        -- this branch's run (central fix 21): agreement 0.908, react p90 0, unmatched cost 1.2 per 100, flicker 3.31/min
        -- (oracle 2.16), dps A/B 0.972; before the fix 0.893, 0, 1.8, 4.35, 1.006
        -- unmatched 1.5 -> 0.9, flicker 3.5 -> 1.1 (the world's off hand by rank, pack_gate.lua's Fury L24 row; seeds 1-20 /
        -- 21-40 / 41-60: agreement .930 / .944 / .918, react p90 0 / 1 / 1, unmatched 0.7 / 0.4 / 0.8, flicker 0.86 / 1.08
        -- / 0.98, dps A/B 0.985 / 1.000 / 1.004)
        -- overpower: 76-104 presses over 12 seed sets; a margin for re-timed fights, 0 means the client went dead
        -- reactP90 0 -> 1 (owner 2026-11-03): f9065270a's per-hand heardT moves one reaction in 688 (seed 3, tick 280,
        -- bloodrage) past the p90 edge; traced as correct behaviour (a missed swing's forecast shows for one poll)
        -- fury-weapons (L2131 + fix round 1; seeds 1-20, A/B by period and price): the log's off hand (1.13 s period under
        -- Flurry, rage by the 1.5 s base) reads agreement .951 -> .860, never-reacts .029 -> .120, unmatched 0.36 -> 0.69,
        -- idle ours/oracle .529/.486 (bar +0.03 -> +0.05), dps A/B 1.008 -> 0.999. The period alone does it (price alone .938 / .028): the pack's swing forecast
        -- credits an off-hand swing into lo before it lands (traced, seed 9 t 1053.0: lo 35.54, truth 30.65 until the
        -- swing at 1053.4), and a 1.13 s swing leaves it less room; the oracle shadow's own flicker rises too (0.27 -> 0.47)
        gate.solo(
            24,
            { agreement = 0.85, reactP90 = 1, unmatched = 0.9, dps = 0.95, overpower = 60, never = 0.13, idle = 0.05 }
        )
    end)
end)
