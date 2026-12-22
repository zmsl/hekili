-- tests/Forever/finisher_miss_spec.lua (lane finisher-miss, L1810; L1763, L1764): a missed 5-point Rip, and a missed
-- Rake, through the real Feral priority, the real belief and the fake client, Hekili.Update at the real driver's cadence
-- (helpers/finisher_world.lua). Owner report L1810: "when a rip misses, it recommends ferocious bite because it thinks
-- rip is up with 5cp". A missed finisher keeps its combo points (wowsims rip.go spends them only when it lands) and gives
-- 80% of its energy back (refundOnMiss), so a Rip believed up at 5 points shows Ferocious Bite.
-- The ways the miss reaches the belief:
--   1 its own avoid row after the success (window 0);
--   2 its row logged 15 ms before the success, the ticket still COMMITTED (L1763 case a, fix A; window 0);
--   3 its row in the frame of a white swing's row: the swing's core lag band takes it (L1763 case b, Rows.lua's MELEE
--     tie); also a swing fired in the row's own frame (SAME_FRAME). Window 0 without the Cooldown Manager, the verdict's
--     W with it;
--   4 no row, the Cooldown Manager's proven item never lights (the verdict at the cast + W, the deadline wake);
--   5 no row and no Cooldown Manager (Hekili.cdmOff, or the bleed not tracked; no LibHiddenValues either): pinned as
--     today's window (the belief keeps the bleed its full duration).
-- The mirror (lane swing-avoid-fix's Feral defect): Rip LANDS and a white swing's avoid falls in its window; Rip must
-- not be refunded nor believed down (the shapes of that lane's traced seeds 2 and 8, the core band, the swing's own ms).
-- Each case's assertions are M.check's (finisher_world.lua): slot 1 past the window, the believed bleed vs the truth,
-- the energy band vs the truth, the combo points, the flicker rule. A failure prints the case's timeline. The information
-- time is the row's, or for Rake (a builder) the point fact's (L1832, run below).
-- Tests only: a failing case is a finding for the controller (lane report), not fixed here.
local fw = require("Forever.helpers.finisher_world")
local mw = require("Forever.helpers.map_world")

local ACTS = { "MISS", "DODGE", "PARRY" }
local TIE = -0.471 -- a swing whose row lands 3 ms after the success (LAND 0.474): the miss's row 1 ms later, in its band

-- (L1832) A missed builder (Rake) is told by its point that never came: no read shows it for PT_AVOID (0.3 s, the owner's
-- two Feral captures, probe-cp-lag-2026-11-25.txt: 4 of 33 landed builders' points 0.102-0.119 s late), so that is
-- the information time; the cast's own row before it is held for the fact
local PT_AVOID = 0.3

-- (FERAL-SPEND) A missed Rip with a row of its own: its points never fell (Rip's `now` declares their spend), so the
-- spend fact holds the row PT_AVOID and the refund comes at the first read past it; with no row the fact is silent
local function run(c)
    if (c.bleed == "rake" or c.row) and c.act ~= "WOUND" and not c.pointFact then
        c.pointFact = PT_AVOID
        c.info = c.info or math.max(PT_AVOID, c.row or 0)
    end
    local W, T = fw.case(c)
    if c.windowW then
        c.window = W.verdictW
    end
    local fails, sum = fw.check(W, T, c)
    assert.are.same({}, W.H.errors)
    return W, T, fails, sum
end

local function expectPass(c)
    local W, T, fails = run(c)
    assert(#fails == 0, table.concat(fails, "\n") .. "\n" .. fw.timeline(W, T, c.span))
end

for _, b in ipairs({ "rip", "rake" }) do
    local name = b == "rip" and "Rip" or "Rake"
    describe("Forever Feral: a missed " .. name .. " (lane finisher-miss)", function()
        for _, act in ipairs(ACTS) do
            it(
                ("1 %s %s, its own row 4 ms after the success: back at its information time (window 0)"):format(
                    name,
                    act
                ),
                function()
                    expectPass({ bleed = b, act = act, row = 0.004 })
                end
            )
            it(
                ("2 %s %s, its row 15 ms before the success (fix A): back at its information time (window 0)"):format(
                    name,
                    act
                ),
                function()
                    expectPass({ bleed = b, act = act, row = -0.015 })
                end
            )
            it(
                ("3 %s %s, its row in a white swing's row frame, secret amounts, no viewer (window 0)"):format(
                    name,
                    act
                ),
                function()
                    expectPass({ bleed = b, act = act, row = 0.004, swingAt = TIE })
                end
            )
            it(
                ("3 %s %s, its row in a white swing's row frame, secret amounts, viewer proven (window W)"):format(
                    name,
                    act
                ),
                function()
                    expectPass({ bleed = b, act = act, row = 0.004, swingAt = TIE, viewer = "proven", windowW = true })
                end
            )
            it(
                ("3 %s %s, its row in a white swing's row frame, plain amounts, no viewer (window 0)"):format(name, act),
                function()
                    -- Rake has a direct hit: the swing's plain wound in Rake's own frame reads as its landing by timing
                    -- alone; the combo point that never came is the fact that it was avoided (L1832). Rip: window 0.
                    -- Rake: slot 1 already shows Shred when that fact comes, so the steady icons hold it one publish
                    expectPass({
                        bleed = b,
                        act = act,
                        row = 0.004,
                        swingAt = TIE,
                        plain = true,
                        window = b == "rake" and 0.25 or nil,
                    })
                end
            )
            it(
                ("3b %s %s, a swing fired 20 ms before the row (its SAME_FRAME), secret amounts (window 0)"):format(
                    name,
                    act
                ),
                function()
                    expectPass({ bleed = b, act = act, row = 0.004, swingAt = -0.016 })
                end
            )
            it(
                ("4 %s %s, no row, the viewer's proven item stays dark (window W, the verdict)"):format(name, act),
                function()
                    expectPass({ bleed = b, act = act, viewer = "proven", windowW = true })
                end
            )
        end

        -- 5: no row and no Cooldown Manager fact. Rip: nothing tells the belief, so it keeps the bleed its full duration
        -- (not a defect of a path: there is no information; pinned as today's window so a change shows). Rake: the
        -- combo point that never came tells it (L1832): back at the first read past the fact's lag.
        for _, arm in ipairs({ { "Hekili.cdmOff", { viewer = "proven", cdmOff = true } }, { "not tracked", {} } }) do
            it(
                ("5 %s DODGE, no row, viewer %s: today's window (Rake: the missing point's)"):format(name, arm[1]),
                function()
                    local c = { bleed = b, act = "DODGE", span = b == "rip" and 13 or 10 }
                    for k, v in pairs(arm[2]) do
                        c[k] = v
                    end
                    local W, T, _, sum = run(c)
                    local msg = fw.timeline(W, T, c.span)
                    if b == "rip" then
                        -- Bite while the believed Rip has 4 s or more left (bite_min_rip_remains_blood_frenzy: 4 at
                        -- a4bb3482df, was 3; RP-DRU dc388431f), Rip at its believed expiry (12 s)
                        assert(sum.wrongLast and sum.wrongLast > 7.5 and sum.wrongLast < 8.1, msg)
                        assert(sum.back and sum.back >= 12 and sum.back < 12.6, msg)
                    else
                        -- the first read past PT_AVOID decides (+0.367), the steady icons hold Shred one publish
                        assert(sum.back and sum.back < 0.6, msg)
                    end
                end
            )
        end
    end)
end

-- The controls: a bleed that lands cleanly. Rip: Shred after it (0 points), Ferocious Bite once 5 points come back at
-- +1.5 s (builders not modelled), so the finisher the owner saw is reachable from this state. Rake: Shred after it.
describe("Forever Feral: a landed bleed, no avoid anywhere (lane finisher-miss controls)", function()
    it("Rip lands: Shred, then Ferocious Bite at 5 points, Rip believed up, no refund", function()
        expectPass({ act = "WOUND", pointsAt = { 1.5, 5 }, expect = { { 0.004, "shred" }, { 1.5, "ferocious_bite" } } })
    end)
    it("Rake lands (its hit row 4 ms after): Shred, Rake believed up, no refund", function()
        expectPass({ bleed = "rake", act = "WOUND", row = 0.004, expect = { { 0.004, "shred" } } })
    end)
end)

-- The mirror: Rip lands (no row: it deals no direct damage) and our white swing's avoid comes in its window. Combo points
-- come back to 5 at +1.5 s, so slot 1 must show Ferocious Bite then, not Rip. This world's swing lag band is the
-- default (L.med 0.474, L.spr 0.060: core band 0.354-0.594; Rip's landing window med + 3 spr = 0.654): seed 8's traced
-- lag 0.409 falls inside it here (the gate had med 0.464, spr 0.023), so its shape is re-timed to lag 0.62, past the band
-- and inside Rip's window, as seed 8's was in the gate.
describe("Forever Feral: a landed Rip and a white swing's avoid in its window (lane finisher-miss mirror)", function()
    local SHAPES = {
        { "seed 2's shape: the swing 0.335 s after, its DODGE at a tail lag 0.176", 0.335, "DODGE", 0.176 },
        { "seed 8's shape (re-timed): the swing 5 ms after, its MISS at lag 0.62", 0.005, "MISS", 0.62 },
        { "the core band: the swing's MISS in Rip's frame", TIE, "MISS", 0.474 },
        { "the swing's own ms: its MISS with PLAYER_SWING 11 ms after Rip", 0.011, "MISS", 0 },
    }
    for si, s in ipairs(SHAPES) do
        -- the swing's own ms, secret: pinned below (the owner's same-frame tie ruling)
        local arms = si == #SHAPES and { { "plain amounts", { plain = true } } }
            or { { "secret amounts", {} }, { "plain amounts", { plain = true } } }
        for _, arm in ipairs(arms) do
            it(("%s, %s: Rip stays up, no refund, Bite at 5 points"):format(s[1], arm[1]), function()
                local c = {
                    act = "WOUND",
                    swingAt = s[2],
                    odd = { act = s[3], lag = s[4] },
                    pointsAt = { 1.5, 5 },
                    expect = { { 1.5, "ferocious_bite" } },
                }
                for k, v in pairs(arm[2]) do
                    c[k] = v
                end
                expectPass(c)
            end)
        end
    end
    -- F5 (owner ruling 2026-10-24: a same-frame avoid the swing refuses is the spell's): with no Cooldown Manager fact,
    -- the swing's MISS in its own ms is held to Rip; the spend fact (FERAL-SPEND: Rip's points fell, so it landed) proves
    -- it another's: no refund, Rip up (was PINNED refunded and believed down, ledger lane finisher-miss-fix)
    local OWN_MS = { act = "WOUND", swingAt = 0.011, odd = { act = "MISS", lag = 0 }, pointsAt = { 1.5, 5 } }
    it("the swing's own ms, secret amounts, no viewer: the points' fall keeps Rip up, no refund, Bite at 5", function()
        local c = { expect = { { 1.5, "ferocious_bite" } } }
        for k, v in pairs(OWN_MS) do
            c[k] = v
        end
        expectPass(c)
    end)
    -- F4b: the light (Rip's item lit since the cast) is the fact that Rip landed: no refund, the light's record up
    local function withViewer(base)
        local c = { viewer = "proven", expect = { { 1.5, "ferocious_bite" } } }
        for k, v in pairs(base) do
            c[k] = v
        end
        expectPass(c)
    end
    it("the swing's own ms, secret amounts, viewer proven: the light keeps Rip up, no refund, Bite at 5", function()
        withViewer(OWN_MS)
    end)
    -- the F1 residual: a bleed's tick (a secret white wound) in the swing's core band 1 ms before the swing's own MISS in
    -- Rip's frame reads as the swing's landing, so the MISS goes to Rip; the points' fall (the spend fact, FERAL-SPEND)
    -- proves Rip landed, as the light does with a viewer (was PINNED refunded)
    local TICK =
        { act = "WOUND", swingAt = TIE, odd = { act = "MISS", lag = 0.474 }, tickAt = 0.002, pointsAt = { 1.5, 5 } }
    it("the core band with a tick 1 ms before the swing's MISS, secret, no viewer: Rip stays up, no refund", function()
        local c = { expect = { { 1.5, "ferocious_bite" } } }
        for k, v in pairs(TICK) do
            c[k] = v
        end
        expectPass(c)
    end)
    it(
        "the core band with a tick 1 ms before the swing's MISS, secret, viewer proven: Rip stays up, no refund",
        function()
            withViewer(TICK)
        end
    )
    it("seed 2's shape, plain amounts, viewer proven (the light is the fact that Rip landed): Rip stays up", function()
        expectPass({
            act = "WOUND",
            swingAt = 0.335,
            odd = { act = "DODGE", lag = 0.176 },
            pointsAt = { 1.5, 5 },
            expect = { { 1.5, "ferocious_bite" } },
            plain = true,
            viewer = "proven",
        })
    end)
end)

-- (L1832) The combo point fact: a builder that lands adds a point and an avoided one adds none (wowsims rake.go:26-30),
-- and the points are plain in combat. Rake's `now` predicts its point, so the plain read after the cast confirms or
-- refutes it whatever the rows' timing said. Rip's `now` spends its points (the spend fact, FERAL-SPEND, cases above).
-- The wowsims sources the core's comments (Families/Now.lua) rest on, at a4bb3482df: a builder's point only on a landed
-- hit, rake.go:26-30 and sinister_strike.go:23-27; a finisher spends its points and gives Relentless Strikes' energy
-- only on a landing, rogue.go:107-114 (ApplyFinisher, under result.Landed()) and rupture.go:32-40.
describe("Forever Feral: the combo point fact (lane cp-fact, L1832)", function()
    local function with(base, more)
        local c = {}
        for k, v in pairs(base) do
            c[k] = v
        end
        for k, v in pairs(more or {}) do
            c[k] = v
        end
        return c
    end
    -- the bisect's shape (false-refund-bisect report): Rake's own wound 1 ms after its success, our swing's MISS 30 ms
    -- after it in that swing's core band: the wound reads as the swing's landing (F1) and the MISS is paid to Rake
    local NEAR = {
        bleed = "rake",
        act = "WOUND",
        row = 0.001,
        swingAt = 0.03 - 0.474,
        odd = { act = "MISS", lag = 0.474 },
        expect = { { 0.004, "shred" } },
    }
    it("a landed Rake, our swing's MISS in its frame (core band), secret: its point keeps it up, no refund", function()
        expectPass(NEAR)
    end)
    it("the same with Blood Frenzy's crit point (2 points): Rake stays up, no refund", function()
        expectPass(with(NEAR, { gain = 2 }))
    end)
    -- the old same-frame tie (finisher-miss-trace s36): our swing still owes its row (its MISS comes at a tail lag), so
    -- it takes Rake's own-ms avoid in its core band; the point that never came undoes Rake at the first read past
    -- PT_AVOID (the information time, run's); the window is the steady icons' one held publish of Shred
    for _, act in ipairs(ACTS) do
        it(("a %s Rake tied to our open swing, secret: the missing point undoes it"):format(act), function()
            expectPass({
                bleed = "rake",
                act = act,
                row = 0.004,
                swingAt = TIE,
                odd = { act = "MISS", lag = 1.2 },
                window = 0.25,
            })
        end)
    end
end)

-- (TIF-B fix round 2) A dodged Rake with no row and no Cooldown Manager (case 5: only the missing point tells it) while
-- another mob we had targeted dies, or loses its plate, 0.1 s after the cast: that mob's end is not our target's, so
-- Rake is asked for again as without it, not at its believed expiry (9 s). World "A" the open world, "C" a dungeon in
-- combat (helpers/map_world.lua).
describe("Forever Feral: a missed Rake while another mob goes (TIF-B)", function()
    local function other(world, ends)
        return function(W)
            local H = W.H
            H.world = world
            fw.at(W, W.t0 - 0.4, "the other mob targeted", function()
                mw.plate(H, 1)
                mw.plate(H, 2)
                mw.target(H, 2)
            end)
            fw.at(W, W.t0 - 0.2, "ours targeted", function()
                mw.target(H, 1)
            end)
            fw.at(W, W.t0 + fw.CAST_AT + 0.1, "the other mob goes", function()
                if ends == "dies" then
                    H.ctl.dead.nameplate2 = true
                    H.Fire("UNIT_DIED", H.ctl.guid.nameplate2)
                else
                    mw.unplate(H, 2)
                end
            end, true)
        end
    end
    for _, a in ipairs({
        { "A", "dies", "it dies, the open world" },
        { "C", "dies", "it dies, a dungeon" },
        { "C", "plate", "it loses its plate, a dungeon" },
    }) do
        it(a[3] .. ": Rake back at the missing point", function()
            local c = { bleed = "rake", act = "DODGE", span = 10, onWorld = other(a[1], a[2]) }
            local W, T, _, sum = run(c)
            assert(sum.back and sum.back < 0.6, "back " .. tostring(sum.back) .. "\n" .. fw.timeline(W, T, 1))
        end)
    end
end)

-- (TIF-B) Rake sent at mob A, a tab to B before its success: it lands on A, and B's points, which cannot rise, do not
-- judge it: its energy stays spent, and Rake is asked for on B.
describe("Forever Feral: a Rake sent before a tab (TIF-B)", function()
    for _, w in ipairs({ { "A", "the open world" }, { "C", "a dungeon" } }) do
        it("no refund, Rake asked for on the new target, " .. w[2], function()
            local c = { bleed = "rake", act = "WOUND" }
            function c.onWorld(W)
                local H, T = W.H, W.t0 + fw.CAST_AT
                H.world = w[1]
                fw.at(W, W.t0 - 0.4, "mob A targeted", function()
                    mw.plate(H, 1)
                    mw.plate(H, 2)
                    mw.target(H, 1)
                end)
                fw.at(W, T - 0.06, "tab to B", function() -- after the SENT (0.08 s before the success)
                    H.ctl.comboPoints.target = 0 -- the points are A's
                    mw.target(H, 2)
                end)
            end
            local W, T = fw.case(c)
            local n = 0
            for _, p in ipairs(W.pubs) do
                if p.t > T + 0.01 and p.t < T + 3 then
                    n = n + 1
                    local msg = ("%+.3f\n%s"):format(p.t - T, fw.timeline(W, T, 3))
                    assert(p.trueE >= p.energy[2] - 0.5 and p.trueE <= p.energy[3] + 0.5, msg)
                    assert(math.abs(p.trueE - p.energy[1]) < 1 and p.name == "rake" and not p.rake, msg)
                end
            end
            assert.is_true(n >= 4)
            assert.are.same({}, W.H.errors)
        end)
    end
end)
