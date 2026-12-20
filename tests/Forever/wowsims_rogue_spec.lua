-- tests/Forever/wowsims_rogue_spec.lua (wowsims packs plan, Task 8): the Rogue wowsims.com packs against
-- wowsims/forever's own fights (tests/Forever/wowsims/*.log, MIT) and at three levels.
local ws = require("Forever.helpers.wowsims")
local W = require("Forever.helpers.rogue_world")

local function content(spec, base, pack, level, extra)
    local o = {
        pack = pack,
        level = level,
        talents = ws.header(spec).talents,
        learn = ws.learn("ROGUE"),
        race = ws.race(spec),
    }
    for k, v in pairs(extra or {}) do
        o[k] = v
    end
    return ws.content(base, o)
end

-- { pack, recipe, world content, replay floor (decisions on-GCD, measured 2026-10-20, never lowered; Combat 0.958 and
-- Subtlety 0.963 (0.988 over central fix 12) on central fix 13: the strictSequence opener, the cooldown restart), LIVE60 (the
-- pack's own worst idle at 60: wowsims's energy pooling, seconds rounded up to 0.1; Combat 4.8 -> 4.0 and Subtlety
-- 3.8 -> 4.2 re-set on central fix 22 round 2 from their measurement, both under the 6 s floor and unmoved by fix 22:
-- Combat's L60 fell to 4.0 earlier; Subtlety's rose to 4.2 at 5a9b9987 (each world rolls wowsims's avoids per press:
-- the live world's draws moved, git bisect on the L60 line) }
-- Subtlety 0.98 -> 0.96 (0.963, 79 of 82 = base 0.988 - 2/82, R2) on the oracle refresh (sim pin e2842f0a78 + documented
-- patches: upstream #750's item-slot hand tags, the Darkmantle set ID 512 patch) and its fight-end edges 49.81/153.25/178.55
-- Mutilate's per-hand hits are GCD-0 Casting lines {SpellID: 1241584, Tag: 14/15}: procs, neither decisions nor casts.
local MUTILATE_HANDS = { procs = { ["1241584:14"] = true, ["1241584:15"] = true } }
-- Re-pin e2842f0a78 (Task 13, ruling R29: the recipes' `vars` play the builds' Use Backstab = false): Assassination
-- 0.98 -> 0.93 (0.932 of 59; 3 of the 4 misses are the fight's last 6 s, "Fight About to End" never fires: remainingTime
-- reads 3600, gap AN, API; 1 an unseen Rogue Armor Energize 27788 at log 79.25 (venom at 80.69, belief lo 13.1 vs truth 25);
-- without the 3 fight-end misses 0.949, within max(0.02, 2/59) of base 0.982); LIVE60 5.0 measured. Combat 0.95 -> 0.97
-- (0.973 of 73; LIVE60 4.0 -> 4.4 measured). Subtlety 0.96 -> 0.96 (0.964 of 83; LIVE60 4.2 measured).
-- Floors step on integ/0.7 27add4428, identical to 5deb101c4 (the v0.6.2 melee-range fix moved no Rogue row; CN8 cooldown probe + steady icons default; logs unchanged since pin move 2, R6 truncation):
-- Assassination 0.93 -> 0.97 (0.978 of 91 decisions on-GCD), LIVE60 5.0 -> 5.2 (L60 world re-rolled under the new cooldown
-- handling and steady icons; still under the 6 s bar, which governs: max(6, LIVE60)). Combat 0.97 -> 0.99 (0.991 of 108),
-- LIVE60 4.4 -> 3.0 (measured; same cause). Flicker 0.00/min (Assassination), 1.00/min (Combat), both inside the harness ceiling.
-- Subtlety unchanged and BLOCKED by CN16 (frontOfTarget, rogue-1.md): measured 0.670 (CN8 moved it from the 0.976 the
-- coordinator quotes; the missing Ghostly Strike line is the cause), idle 99.6/84.8 s at L40/L60: fails until CN16 lands.
-- Second translator lane (translator-2): Subtlety UNBLOCKED, 0.96 -> 0.98 (0.980 of 100 decisions on-GCD; was 0.670):
-- CN16 restores the Ghostly Strike line (frontOfTarget folds to the build's behind-the-target) and the kit now applies
-- Blood Splatter (Garrote 27 s, Rupture +6 s: wowsims's logs), so Ghostly Strike's `garrote.remains<=4` and Hemorrhage's
-- `garrote.remains>=8` gates turn at wowsims's times; LIVE60 4.2 -> 3.6 (measured, under the 6 s bar). Assassination and
-- Combat unchanged (0.978 / 0.991; their builds take no Ghostly Strike; Assassination's Blood Splatter moved no row).
-- LIVE40 (Subtlety only; the others keep the 6 s bar): 6.4 measured at L40 on integ/0.7 a9c8a44c0, Hemorrhage usable.
-- Cause: wowsims's own gates (Garrote remaining 6.6 -> 0.6 s, Ghostly Strike likely cooling; translator-2 review S3).
-- Owner ruling Q11 2026-11-09 (ledger L342): accepted as faithful to wowsims. A larger idle still fails.
-- LIVE40 6.4 -> 8.2 (aura lane ROHU round 2; owner rule 2026-11-11: follow wowsims; cause traced in its round 3, batch
-- review M8). The cause is the L40 talent cut, not Boot Knife: tests/Forever/helpers/wowsims.lua:177-206 keeps 31
-- points, dominant tree first, so Blood Splatter is not learned and Garrote lasts 18 s, not wowsims's 27 s
-- (tests/Forever/helpers/rogue_world.lua:135). In the 8.2 s stretch (66.6-74.6 s, seed 1) Hemorrhage is shut by
-- "garrote.remains>=8", Ghostly Strike's 20 s cooldown runs to 75.6 (its "garrote.remains<=4" window opens at 70.6),
-- Shank waits on energy, and Garrote waits for the debuff to end ("combo_points<5&!debuff.garrote.up"). With Blood
-- Splatter learned (counterfactual, 4 seeds) the worst idle is 5.0 s, against wowsims's longest idles of about
-- 6.0-6.1 s in tests/Forever/wowsims/rogue_subtlety.log (rows 18.00-24.00 and 99.08-105.18). The bar stays 8.2.
-- Assassination timing fixture re-recorded (cov-rogue round 1 ruling): 37 rows moved, most less late (decision 9, 10.2 s
-- Mutilate, 0.19 -> 0.20 s, among the few later), and the count floor 35 -> 36 (tests/Forever/helpers/wowsims.lua:447-450).
-- Cause: the belief's Relentless Strikes rule (expected energy 25 x min(1, 4% x rank x points) on every finisher, was
-- 25 at 5/5 and 5 points only); the wowsims log's procs are real rolls, the belief pays the mean.
-- Lane cp-fact-2 (L1832, owner 2026-11-25): back to 25 at 5/5 and 5 points only (no expected gain for a random proc,
-- L1397), taken back on an avoided finisher; with the point fact's 0.3 s hold, Assassination and Subtlety re-recorded
-- (Subtlety: lo/est moved by a few hundredths, the regen guard; every row keeps its verdict).
-- Re-pin e5a9cd2a2d -> e4ef929e54 (0.9; wowsims 41976091ed [Rogue] APL Improvements: the Eviscerate and Hemorrhage lines, and the
-- builds' gear): replay floors Assassination 0.97 -> 0.96 (0.963 of 82), Combat 0.99 -> 0.98 (0.981 of 108), Subtlety 0.98 -> 1.00
-- (1.000 of 99). Each spec's one new miss is Slice and Dice's last poll, an engine ranking class (traced, fix round 1): the belief's
-- Slice and Dice remains equals the log's (Assassination log 162.77: 0.150 s, Combat log 20.20: 0.200 s), energy.lo covers the builder
-- (73.7 vs Mutilate 60; 43.0 vs Sinister Strike 40), and Slice and Dice's `remains<=0` line, ready inside EARLY_EXIT (0.2 s,
-- Engine/Sim/Core.lua), ends the list before the builder; wowsims casts the builder (mutilate, sinister_strike). What moved the rows:
-- Assassination's pack is logically unchanged (the dropped branch is covered by `combo_points.current=4&action.mutilate.known`), its log
-- re-timed by the gear change (four slots, Darkmantle out; log 3.93: 50 energy, was 65, so the 4.00 Mutilate drops); Combat's by the same gear change and the dropped
-- 4-point branch (Eviscerates all at 5 points). The other misses are in the old log too (Assassination opener 1.00/2.00; Combat 120.00
-- blade_flurry, the old 117.18 row: the Human build never shows Blade Flurry in combat, its line needs Blood Fury and default #9 is omitted).
-- Subtlety LIVE40 8.2 -> the 6 s bar (4.2 measured; the new Hemorrhage `energy.lo>=75` term removes the garrote.remains>=8 shut that set 8.2); LIVE60 kept (L60 idle measured 5.0 / 3.0 / 3.0, all inside the 6 s bar that governs).
-- Re-pin e4ef929e54 -> ab0f00e4fc (Rogue lane): replay floors Assassination 0.96 -> 0.99 (0.990 of 100), Combat 0.98 -> 0.97 (0.973 of 113),
-- Subtlety 1.00 -> 0.99 (0.991 of 108). Cause: the new gear sets (wowsims #1067) wear four Darkmantle reissue pieces, whose 4-piece Rogue
-- Armor Energize (27788, +20 energy, 0.8 PPM since #1086) fires in the new logs (Assassination 0 -> 2, Combat 0 -> 1, Subtlety 0 -> 5). The
-- proc is a random resource source and is not modelled (owner L1396/L1397); energy is secret in combat, so the belief sees each gain at the
-- next read. Live idle bars unchanged (L10/40/60 all under 6 s).
-- Re-pin ab0f00e4fc -> a4bb3482df (RP-ROG; the shared APL rework: Ambush after Vanish with Improved Ambush, the 3-4 point
-- finishers with Mutilate, Preparation's waits): replay floors Assassination 0.99 (0.990 of 101), Combat 0.97 -> 0.98 (0.982 of
-- 109), Subtlety 0.99 (0.990 of 100). One miss each: Assassination mutilate -> slice_and_dice, Combat shank -> garrote and
-- sinister_strike -> slice_and_dice, Subtlety ghostly_strike -> hemorrhage. Subtlety's flicker 0.00 -> 0.33/min is one poll:
-- log 12.80, Hemorrhage for one poll between Death Mark polls; Death Mark's cooldown (cast 3.00, 10 s) and Shank's GCD (12.00,
-- 1 s) both end at 13.00, where wowsims casts Death Mark (a tie of a cooldown end with the GCD end; the sub-poll order is not
-- traced further). Live idle L10/40/60: Assassination 3.6/5.0/5.2, Combat 3.6/3.0/3.0, Subtlety 3.6/5.0/3.8 s.
-- Re-pin a4bb3482df -> 2ba0dc8425 (rogue-repin@e0694fb14; integ/rogue stage 2, Fable ruling): replay floors Assassination
-- 0.99 -> 0.95 (0.957 of 92: 31.40 Stormshroud 23863 +18 at 31.33 and 141.40 Darkmantle 27788 +20, unseen random gains,
-- L1397; 38.10 Slice and Dice inside EARLY_EXIT, L2148; 14.30 the plain in-combat aura walk, L2202, fixed below), Combat 0.98
-- -> 0.96 (0.963 of 107: 61.80 / 123.90 Slice and Dice and 116.90 Blade Flurry inside EARLY_EXIT, L2148; 178.90 Darkmantle
-- 27788 at 178.88, L1397), Subtlety 0.99 -> 0.98 (0.982 of 113: 45.40 Darkmantle 27788 at 45.32, L1397; 48.00 Slice and
-- Dice inside EARLY_EXIT, L2148).
-- 1.0.3 stage 1 (aura-walk-gainfade@dfdd9e3f6, L2202): Assassination 0.95 -> 0.96 (0.967 of 92): the 14.30 Mutilate now
-- matches (the belief's plain in-combat aura walk sees a gain and fade between two drains); the misses left are 31.40 and
-- 141.40 (unseen random energy gains, L1397) and 38.10 (Slice and Dice inside EARLY_EXIT, L2148).
-- ENERGY-CEIL (L2316, low-resource-test-ruling.md: Shank's `energy<=settings.shank_energy_cap` reads the top): Combat
-- 0.96 -> 0.95 (0.953, 101/106, LuaJIT and PUC; base 0.962 (102/106)). Cause: an unseen random energy proc, not
-- modelled (owner L1397): ceiling wide, room not yet certain. Log 122.90 (wowsims Shank, ours Sinister Strike): Darkmantle 27788 (+20 at 122.56, unseen, L1397) puts the truth over the
-- top (122.80: hi 44.89, truth 59); a 60-energy usable answer then lands above the top (hi 43.25), which opens to the
-- pool's 110 (the bound helper's yes ruling, no band on the default arm): lo 60, hi 110 over the cap 80, truth 61 under
-- it. The other 4 misses are the base's (61.80, 116.90, 123.90, 179.00). Re-read if the proc is ever put on the top.
local PACKS = {
    { "Assassination (wowsims.com)", "rogue_assassination", W.Assassination, 0.96, 5.2, MUTILATE_HANDS },
    { "Combat (wowsims.com)", "rogue_combat", W.Combat, 0.95, 3.0 },
    { "Subtlety (wowsims.com)", "rogue_subtlety", W.Subtlety, 0.98, 3.6 },
}

describe("the Rogue wowsims.com packs #slow #wowsims", function()
    for _, p in ipairs(PACKS) do
        local pack, spec, base, FLOOR, LIVE60, knobs, LIVE40 = p[1], p[2], p[3], p[4], p[5], p[6], p[7]
        it(pack .. " follows wowsims's casts", function()
            ws.gate(pack, content(spec, base, pack, 60), spec, FLOOR, knobs)
        end)
        for _, level in ipairs({ 10, 40, 60 }) do
            it(pack .. " stays live at level " .. level, function()
                -- R22a: L10 keeps the 6 s bar; L60 may follow the pack's LIVE60, L40 a named-cause LIVE40
                local limit = level == 60 and math.max(6, LIVE60) or level == 40 and LIVE40 or 6
                ws.live(pack, content(spec, base, pack, level), limit)
            end)
        end
    end
end)

-- ROGUE-REPIN (2ba0dc8425, owner fast-track 12-09) and ROGUE-112 (90ac634298, owner 12-17): one Subtlety pack serves
-- wowsims's two Subtlety talent builds, "Death Mark with Slice" (the recipe's, replayed above) and "Death Mark no Slice"
-- (presets.ts TALENTS_SUB_NO_SLICE at 90ac634298, 005320012-320002-025210231321101151: no Improved Slice and Dice). The
-- APL's Slice and Dice line reads "Use Slice and Dice", which wowsims's settings set from Improved Slice and Dice at 3/3;
-- the packs read it so (shape A, `varRead`), or held while Death Mark is not known, so a no-Slice character with Death
-- Mark is never offered Slice and Dice; the build with it is, the contrast.
local NO_SLICE = { -- the no-Slice string decoded on the 90ac634298 tree ({ spell, rank, tree })
    { 14138, 5, 1 },
    { 14156, 3, 1 },
    { 14168, 2, 1 },
    { 1329256, 1, 1 },
    { 14128, 2, 1 },
    { 14162, 3, 2 },
    { 13732, 2, 2 },
    { 13705, 2, 2 },
    { 13958, 2, 3 },
    { 14057, 5, 3 },
    { 14082, 2, 3 },
    { 13975, 1, 3 },
    { 1224782, 2, 3 },
    { 13976, 3, 3 },
    { 14183, 1, 3 },
    { 14171, 3, 3 },
    { 13981, 2, 3 },
    { 14278, 1, 3 },
    { 1310728, 1, 3 },
    { 14185, 1, 3 },
    { 16511, 1, 3 },
    { 1329286, 5, 3 },
    { 1316709, 1, 3 },
}

describe("the Subtlety wowsims.com pack's two builds #slow #wowsims", function()
    local loop = require("Game.harness.loop")
    local pack = "Subtlety (wowsims.com)"
    local function snd(talents)
        local L = loop.new(content("rogue_subtlety", W.Subtlety, pack, 60, { talents = talents }))
        local run = loop.run(L, 1, { duration = 120 }, { { H = L.us } })
        assert.are.equal(0, run.errors + run.raises, pack)
        assert.is_true(run.presses > 0, pack)
        return run.pressedBy.slice_and_dice or 0
    end

    it(
        "never offers Slice and Dice without Improved Slice and Dice once Death Mark is known (Death Mark no Slice)",
        function()
            assert.are.equal(0, snd(NO_SLICE))
        end
    )

    -- ROGUE-FINAL, OWNER DECISION 2026-12-09 (review I4): a levelling Subtlety (no Improved Slice and Dice, no Death Mark
    -- yet) keeps Slice and Dice, and Berserking (which waits on it) fires, until it learns Death Mark
    it(
        "keeps Slice and Dice and Berserking without Improved Slice and Dice before level 40 (Death Mark not known)",
        function()
            local talents = {}
            for _, t in ipairs(NO_SLICE) do
                if t[1] ~= 1316709 then
                    talents[#talents + 1] = t
                end
            end
            local L = loop.new(content("rogue_subtlety", W.Subtlety, pack, 39, { talents = talents, race = "Troll" })) -- Death Mark learns at 40
            local run = loop.run(L, 1, { duration = 120 }, { { H = L.us } })
            assert.are.equal(0, run.errors + run.raises, pack)
            assert.is_true((run.pressedBy.slice_and_dice or 0) > 0, "slice_and_dice")
            assert.is_true((run.pressedBy.berserking or 0) > 0, "berserking")
        end
    )

    it("keeps Slice and Dice up with it (Death Mark with Slice)", function()
        assert.is_true(snd(ws.header("rogue_subtlety").talents) > 0)
    end)
end)

-- ROGUE-REPIN fix round 1, OWNER DECISION 2026-12-09 (review I2), kept by ROGUE-112 (shape A, owner 12-17): Assassination
-- and Combat without Improved Slice and Dice (14165; levelling Rogues) keep Slice and Dice, so the cooldowns that wait on
-- it (Adrenaline Rush, Blade Flurry, Berserking) still fire: no such build has Death Mark (a 31-point Subtlety talent), so
-- "Use Slice and Dice" reads held for them.
describe("the Assassination and Combat wowsims.com packs without Improved Slice and Dice #slow #wowsims", function()
    local loop = require("Game.harness.loop")
    local function without(spec, id)
        local out = {}
        for _, t in ipairs(ws.header(spec).talents) do
            if t[1] ~= id then
                out[#out + 1] = t
            end
        end
        return out
    end
    -- 180 s on a mob that outlives it: Blade Flurry's 120 s cooldown from its pre-pull cast ends in the fight
    local function pressed(spec, base, pack, race)
        local talents = without(spec, 14165)
        assert.is_true(#talents < #ws.header(spec).talents, spec .. " build holds Improved Slice and Dice")
        local L = loop.new(content(spec, base, pack, 60, { talents = talents, race = race }))
        local run = loop.run(L, 1, { duration = 180, mobHealth = 1e9 }, { { H = L.us } })
        assert.are.equal(0, run.errors + run.raises, pack)
        return run.pressedBy
    end

    it(
        "reads Use Slice and Dice from Improved Slice and Dice 3/3 or Death Mark not known (one Deviation a pack)",
        function()
            for _, pack in ipairs({ "Assassination", "Combat", "Subtlety" }) do
                local f = assert(io.open("src/Hekili_Rogue/APLs/" .. pack .. " (wowsims.com).simc"))
                local s = f:read("*a")
                f:close()
                local _, devs =
                    s:gsub("\n# Deviation: default #21: Use Slice and Dice follows Improved Slice and Dice at 3/3", "")
                local _, reads = s:gsub("%(talent%.improved_slice_and_dice%.rank>=3|!action%.death_mark%.known%)", "")
                assert.are.same({ 1, 1 }, { devs, reads }, pack)
            end
        end
    )

    it("Combat keeps Slice and Dice, Adrenaline Rush and Blade Flurry (Human: no Blood Fury)", function()
        local p = pressed("rogue_combat", W.Combat, "Combat (wowsims.com)", "Human")
        assert.is_true((p.slice_and_dice or 0) > 0, "slice_and_dice")
        assert.is_true((p.adrenaline_rush or 0) > 0, "adrenaline_rush")
        -- the pre-pull cast (precombat) and the in-fight one (Combat's Blade Flurry line, which waits on Slice and Dice)
        assert.is_true((p.blade_flurry or 0) >= 2, "blade_flurry")
    end)

    it("Assassination keeps Slice and Dice and Berserking (Troll)", function()
        local p = pressed("rogue_assassination", W.Assassination, "Assassination (wowsims.com)", "Troll")
        assert.is_true((p.slice_and_dice or 0) > 0, "slice_and_dice")
        assert.is_true((p.berserking or 0) > 0, "berserking")
    end)
end)
