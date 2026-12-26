-- tests/Forever/wowsims_paladin_spec.lua (wowsims packs plan, Task 9): the Paladin wowsims.com packs against
-- wowsims/forever's own fights (tests/Forever/wowsims/*.log, MIT) and at three levels.
local ab = require("Game.harness.ab")
local ws = require("Forever.helpers.wowsims")
local pw = require("Forever.helpers.paladin_world")

local function content(spec, base, pack, level, extra)
    local o = {
        pack = pack,
        level = level,
        talents = ws.header(spec).talents,
        learn = ws.learn("PALADIN"),
        race = ws.race(spec),
    }
    for k, v in pairs(extra or {}) do
        o[k] = v
    end
    return ws.content(base, o)
end

-- `base` as wowsims's character: without the spells in `drop` (by ID: ws.content only adds) and `world` over its WORLD.
local function wowsims(base, drop, world)
    return setmetatable({
        WORLD = setmetatable(world, { __index = base.WORLD }),
        character = function()
            local c, known = base.character(), {}
            for _, id in ipairs(c.known) do
                if not drop[id] then
                    known[#known + 1] = id
                end
            end
            c.known = known
            return c
        end,
    }, { __index = base })
end

-- Content `C` with the logged character's spell haste, UnitSpellHaste's percent: the three damage builds' 1.3.5 gear (two
-- Arcanum of Rapidity and 11 haste rating; every log's GCD 1.454 s = 1.5 / 1.0313, Holy Strike's 1.5 s). Replay-only.
local function hasted(C)
    return setmetatable({
        character = function()
            local c = C.character()
            c.spellHaste = 3.13
            return c
        end,
    }, { __index = C })
end

local function set(...)
    local out = {}
    for _, list in ipairs({ ... }) do
        for _, id in ipairs(list) do
            out[id] = true
        end
    end
    return out
end

-- Replay alias example: wowsims logs Holy Shock's damage row 25902; the kit casts it as rank 3, 20930 (DB2 20930 is a
-- dummy the server turns into 25902 or the heal 25903).
-- Holy Shock (wowsims.com)'s floors (new pack, 2026-11-12, R6 first measurement): replay decisions on-GCD 0.97 (0.977,
-- 43 of 44: seal_of_righteousness -> consecration once, the recipe's header), its ON flicker ceiling 0.7 (0.67/min
-- measured, 2 flips; traced 2026-11-13, both drop out once the log's own presses are applied (loop.flips with a press
-- array; a replay passes none): divine_favor -> holy_strike -> divine_favor at 25.4 s and hammer_of_wrath -> holy_strike
-- -> hammer_of_wrath at 188.2 s each show Holy Strike one tick before the log presses it, so none is a flip live), the live limits per level: L40 4.8 and L60 4.8 under the 6 s bar; L10 8.4, traced 2026-11-13:
-- Retribution L10's shape, nothing useful to cast (t 5.0-13.2): Holy Strike cooling (10 s, no Shieldsworn yet; 8.4 s
-- left at 5.0), Seal of Righteousness and Retribution Aura up, Judgement (off the GCD) cooling, Exorcism (level 20),
-- Consecration and Holy Shock (talents) not reachable at 10. Re-measured after the seeded regen phase (forever
-- c740f3242): replay 0.977, flicker 0.67, live 8.4 / 4.8 / 4.8, the same; only the timing fixture's cost rows moved
-- HS_FLICKER 0.7 -> 0 (0.00/min measured at the batch): replay-flips-09 ade4d6379 (a flip whose middle icon wowsims casts before the next tick is excused, L1317)
-- 0.97 -> 0.98 re-pin a4bb3482df (RP-PAL): the Seal of Command build (builds/holy_shock.siml) and its new log, 0.985
-- (65) top [seal_of_command -> consecration 1] (log 22.0: the 10 s seal refresh one poll late); 0.954 before the engine's
-- caller-recheck fix 67e7a80c9 (L2094: the hoisted seal variable's times never reached its call line)
-- HS_FLICKER 0 -> 0.34 re-pin 09ff1b358c (PAL-B, L2234): 0.33/min measured, one flip (decisions 0.984 (64) unchanged): log
-- 123.50 judgement -> consecration -> judgement. The oracle's Major Mana Potion (+2031.7) makes Consecration (305) affordable
-- while Judgement is 0.200003 s from ready (the belief's cooldown read ends 1179.400003, 3 us past the world's 1179.4: the
-- replay's EPS line places), just over Core.lua's EARLY_EXIT (0.2 + 1e-6), so the walk lets Consecration displace it; the
-- next tick Judgement is ready and retakes slot 1 with no fact between. Live, the same shape needs Judgement 0.2-0.4 s
-- from ready as the potion lands (the engine's walk); the oracle queues Judgement (400 ms) and casts both at 123.90
-- HS_FLICKER 0.34 -> 0 (controller ruling, PAL-C, L2234), back to 0.34 (L2268 traced, core-110 fix 5; FABLE-FOR-OWNER
-- decision Q1, fable-110-decision.md): the cause is the harness clock, not the core's pad (PAL-B's scratch pad of 1e-5 only
-- covered this one cast). The replay feeds each line of a wowsims stamp at its own microsecond (replay.lua's line places,
-- loop.feed's clock per line), so the belief hears Judgement's success 3 us after the stamp and models ready = that + 8 s,
-- while the world's cooldown ends at the stamp + 8; the live client reads one time per frame. With the heard clock (the
-- client hears a stamp's lines at the stamp) the flicker reads 0.00 and the decisions are unchanged (63/64); that patch
-- moves every replay's timing rows, so the cause fix is the 1.1.1 heard-clock lane, which brings this back to 0
-- HS_FLICKER 0.34 -> 0 re-pin f93a490633 (REPIN-135-PALADIN): 0.00 measured, the 123.50 stamp is not in the new log. Replay
-- 0.983 (59), floor kept: top [seal_of_command -> consecration 1] (log 1.90, the opener's seal, in the omitted move_to_melee)
-- HS_LIVE_LIMIT level 40 6 -> 8.4 (REPIN-135-PALADIN, traced): the pool runs dry sooner (3422 mana and 30.13 a second, was 4097
-- and 32.52; 6.0 with the old regen). Consecration leaves 5 mana at 68.6 and Holy Strike goes at 70.2: until its 10 s
-- cooldown ends (80.2) nothing else is affordable, and the metric counts Holy Strike as usable while it cools
local HS_FLOOR, HS_FLICKER, HS_LIVE_LIMIT = 0.98, 0, { [10] = 8.4, [40] = 8.4, [60] = 6 }

-- wowsims's Paladin knows the 879 ranks of Exorcism only (Undead or Demon targets; its target has no creature type).
local EXORCISM_ANY = { 415068, 415069, 415070, 415071, 415072, 415073 }
-- The seals' hits (Seal of Command 20424, Seal of Righteousness 25713, Seal of Fury 20418, Vindication 440667) log
-- under their own IDs, never a seal's: no kit key, nothing to list in `procs`.
local REPLAY = {}
-- Protection's GCD-0 Casting lines under a kit ID are the procs' hits, not presses: Holy Shield's block damage
-- {SpellID: 20928, Tag: 2} and a Shieldsworn Holy Strike's {20928, Tag: 1328544} (each restarted the believed 10 s
-- cooldown: holy_shield -> holy_strike, re-pin e2842f0a78) and Retribution Aura's {10301, Tag: 2}
local PROT_REPLAY = {
    procs = {
        ["20928:2"] = true,
        ["20928:1328544"] = true,
        ["1239570:2"] = true,
        ["1239570:1328544"] = true,
        ["10301:2"] = true,
    },
}

describe("the Paladin wowsims.com packs #slow #wowsims", function()
    pw.Retribution.character() -- fills IDS
    pw.Protection.character()

    -- Mana: its regen per second, the world's { spirit part from 5 s after the last spend, the part inside the rule }
    -- (Retribution: 3.252 and 1.440 each 0.1 s in the a4bb3482df log, was 1.700 outside and 0.510 inside; Protection:
    -- 1.650 and none; the spirit part is the outside tick less the inside one, L2173). The replay's log regen wins over
    -- these (replay.lua's R.manaIdle).
    -- The replay world's main hand is the log's plain white hits (replay.lua, L2343: the class world's UNMEASURED 150-230
    -- refused 22 of 51 landings by the swing's amount band, Melee.lua classOf, so those swings reached the swing timer
    -- only at their tickets' expiry). The loops roll their own swings from the class world.
    local RET = wowsims(pw.Retribution, set(EXORCISM_ANY), { fsr = { [0] = { 18.13, 12 } } })
    local RET_LIVE = wowsims(pw.Retribution, set(EXORCISM_ANY), {})

    -- the replay floor: 0.860 measured on central fix 13 (49/57: removals shown as removals, the cooldown restart); 0.877
    -- (50/57) on central fix 14 (Judgement's percent-of-base cost from base mana); 0.912 (52/57) once the replay ends a
    -- cooldown at its log timestamp (the ready-time ruling); 0.895 (51/57) under the owner's ruling (2026-10-21) that the
    -- pre-pull must not twist, one starter seal (the recipe's prepullSkip): wowsims's -3 s Seal of Command is now ours
    -- Seal of the Crusader, one decision
    it("Retribution (wowsims.com) follows wowsims's casts", function()
        local C = hasted(content("paladin_retribution", RET, "Retribution (wowsims.com)", 60))
        -- 0.860 over central fix 12 too (floor 0.85). Before central fix 13: 0.56 (0.561), lowered from 0.57 (0.579) by
        -- central fix 12's mana tick padding: with the tick's phase unknown (a secret pool) the icon for a mana-gated
        -- seal comes one tick late, so one decision of 57 (Seal of Command on the tick that pays for it) shows Seal of
        -- Righteousness. Recover after the in-game UNIT_POWER_FREQUENT-for-mana
        -- checkpoint by rounding up to the observed tick; the belief's precision at near-ties is GAP AB.
        -- 0.89 -> 0.93 re-pin e2842f0a78 (fresh floor, Task 17: the Unsealed Wrath APL, default.apl.json, the build's
        -- talents, 25 yd with the opener move, Movement ON): 0.933 (45) top [consecration -> seal_of_command 3]; each at
        -- a white swing 0.02-0.05 s before wowsims's cast that completes an Echo, which wowsims reads with
        -- includeReactionTime (100 ms; the translator ignores it, rule 5) so it casts Consecration first (log 17.40,
        -- 47.22, 77.04). ON flicker ceiling 2.4 (2.33/min measured: 7 flips, 4 at an Echo-completing swing, 3
        -- Judgement / Holy Strike at Judgement's ready edge; 2.00 at the old pin, the same kinds)
        -- ON flicker 2.4 -> 2.0 (R61, the swing-clock recheck at the guard's window end: 2.33 -> 2.00/min; decisions
        -- unchanged, 0.933 (45)). ON THE BAR (= measured 2.00): re-measure at integration.
        -- 2.0 -> 2.7 (CN8 D2, 2.66 measured, the same with steady icons off): two more one-tick Holy Strike leads
        -- (n219, n319), the shape traced on Arms and Beast Mastery (an end the old probe read 0.50 now leads for a tick)
        -- re-pin e5a9cd2a2d -> e4ef929e54: 0.949 (39) top [consecration -> seal_of_command 2], ON flicker 1.00; both
        -- bars kept
        -- ON flicker 2.7 -> 0 (0.00/min measured at the batch): replay-flips-09 ade4d6379 (a flip whose middle icon wowsims casts before the next tick is excused, L1317)
        -- Trinket fix d868ecf6f (L1960, FABLE-FOR-OWNER 2026-11-26, fable-trinket-flash-decision.md): a
        -- `use_items,use_off_gcd=1` line's flag now reaches the trinkets it walks. Timing fixture re-recorded, one row:
        -- everlook_pathcarver at log 3.50 in:grain -> early (-1.4; off-GCD real 5 -> 6, no floor reads off-GCD rows): it
        -- now shows ready during the GCD, and wowsims presses it at its GCD's end (generator rule 7,
        -- tools/wowsims/apl.lua: use_off_gcd=1 is the documented deviation from wowsims's GCD wait). Off the GCD per the
        -- wowsims pin ab0f00e4fc (paladin_retribution.log 297: `GCD = 0s`; Items.lua's `gcd = "off"` from the pin's
        -- db.json); no live capture yet (L1973). Decisions, agreement and flicker unchanged.
        -- 0.93 -> 0.96 re-pin a4bb3482df (RP-PAL: builds/unsealed_wrath.siml with its consumables and buffs, the new
        -- log): 0.970 (66) top [consecration -> hammer_of_wrath 1 (187.0); consecration -> seal_of_command 1 (107.7)]
        -- 0.970 -> 0.955 -> 0.970 (66) re-pin 4348258107 (PAL-120 round 2), top [consecration -> holy_strike 2] (log
        -- times). 105.9: Holy Strike 0.110 s from ready ends the walk (Core.lua EARLY_EXIT 0.2 s), the oracle casts
        -- Consecration (the Seal of Fury row below, same stamp). 113.9: the lo carries the 30.50 Demonic Rune's roll (log
        -- 1191, belief 900-1500): lo 362.5 under the 423.2 of `mana.pct_lo>=10`, truth 522.3 over it (the accepted
        -- roll-spread cause, L2269). The 56.0 miss (Seal of Righteousness for Consecration: the 55.42 swing reached the
        -- swing timer late) was the replay world's weapon damage, now the log's (replay.lua, L2343)
        -- 0.96 -> 0.98 re-pin f93a490633 (REPIN-135-PALADIN, the Phase 1 gear's log): 0.984 (61) top [consecration ->
        -- seal_of_righteousness 1] (log 159.11: Judgement at the same stamp, wowsims's 0.1 s input delay bars the seal).
        -- 0.951 with a swing clock that moves at the swing's row, about 0.47 s late (54.42, 87.51), not at PLAYER_SWING
        local r, line, keys = ws.gate("Retribution (wowsims.com)", C, "paladin_retribution", 0.98, REPLAY)
        -- ON flicker 0 -> 0.34 (CORE-REGEN-120, L2349 whole-step mana floor; 0.33/min, one flip, decisions unchanged): log
        -- 175.5 hammer_of_wrath > seal_of_righteousness > hammer_of_wrath. Hammer of Wrath (255) comes off cooldown at
        -- 175.90; base lo sat 0.54 over the truth (the L2349 breach), so lo crossed 255 before the cooldown's end and
        -- Seal of Righteousness led two polls (175.50, 175.70: no flip); the whole-step lo (one step, 1.44 lower) crosses
        -- at +0.23 > the cooldown's +0.20 at 175.70, so Core.lua's near-cost hold keeps Hammer of Wrath there and the
        -- Seal's lead is one poll (the truth crosses 255 at 175.85, wowsims casts Hammer of Wrath at 175.90)
        -- 0.34 -> 0 re-pin f93a490633: 0.00 measured, the 175.5 stamp is not in the new log
        ab.check(r.flicker <= 0 + 1e-9, "Retribution (wowsims.com)", "ON flicker ceiling: " .. line)
        -- fable-eng3-decision.md Q1 test 3: the opener's sequence opens in the belief (the gate checks it followed)
        local opened = 0
        for _, name in ipairs({ "move1", "move2" }) do
            local k = keys["Retribution (wowsims.com):" .. name .. "#Primary"]
            opened = opened + (k and k.OPEN >= 1 and k.up > 0 and 1 or 0)
        end
        assert.is_true(opened > 0, "neither move1 nor move2 opened in the belief")
    end)
    -- the pack's own worst idle at 60: wowsims's priority spends itself dry (its own Retribution is out of mana from 60 s
    -- of its log), so its longest wait is for mana. 4.4 before central fix 8, while
    -- the collapsed mana lower bound kept Consecration's and Exorcism's `mana.pct>=10` from passing.
    -- 8.4 -> 5.2 (R41 task, measured at the base and after: the old 8.4 had not been re-measured since the re-pin); the
    -- 5.2 is no longer a mana wait: Holy Strike, Consecration and Judgement cooling, the seals up (t 57.2-62.2, mana
    -- about 60%)
    -- 5.2 -> 5.0 re-pin e2842f0a78 (Task 17, with the recipe's Seal of Command kick-start; 86.4 without it: the twist
    -- deadlocks from a melee start, see the recipe): nothing useful to cast, the strikes cooling, a seal up
    -- 5.0 -> 5.2 pin move 2 on CN8 (steady icons on), measured 5.2 at L60 (the same cause; the 6 s bar governs)
    -- 5.2 -> 6.4 re-pin a4bb3482df (RP-PAL; L40 6.4 too, its own limit): nothing useful to cast, traced tick by tick
    -- (L60 and L40 t 26.6-32.8): Holy Strike 23.4, Consecration 25.0, Judgement 26.0, then nothing until
    -- Consecration 33.0. With Seal of Command up, the swap to Seal of Righteousness waits for the next Judgement
    -- (upstream's $judgement_outlasts_the_swap), and Judgement and Consecration (both 8 s) drift into phase because
    -- only Consecration waits on the GCD. wowsims idles the same: its seed 101 log never reaches that phase (longest
    -- 5.6 s), but the same request at seeds 1-20 idles 6.5-6.6 s in all 20 (seed 1: Judgement and Consecration both
    -- at 97.90, Holy Strike 96.01, nothing until 105.90)
    local RET_LIVE60, RET_LIVE40 = 6.4, 6.4
    -- R41 (owner policy: no filler for filling's sake): the old `remains<24` Seal of Righteousness refresh held L10 at
    -- 4.4; it re-seals now only under two GCDs left. Nothing useful to cast: Holy Strike and Judgement cooling, Seal of
    -- Righteousness up (L10-L15 8.6, t 5.2-13.6). L40 is RET_LIVE40, L60 follows LIVE60 (R22)
    -- 8.6 -> 8.8 re-pin e2842f0a78 (Task 17): the same cause, Holy Strike (now waiting for Judgement on cooldown,
    -- wowsims's line), Judgement and Exorcism cooling, Seal of Righteousness up (t 5.0-13.2); L40 5.2
    -- 8.8 -> 8.6 (R61, the swing-clock recheck: the same cause, one tick shorter)
    -- 8.6 -> 8.4 re-pin a4bb3482df (RP-PAL, the world on the new build: no Reverence, its regen): the same cause
    local RET_LIVE10 = 8.4
    for _, level in ipairs({ 10, 40, 60 }) do
        it("Retribution (wowsims.com) stays live at level " .. level, function()
            local C = content("paladin_retribution", RET_LIVE, "Retribution (wowsims.com)", level)
            local limit = level == 60 and math.max(6, RET_LIVE60)
                or level == 40 and RET_LIVE40
                or level == 10 and RET_LIVE10
                or 6
            ws.live("Retribution (wowsims.com)", C, limit)
        end)
    end

    -- Holy Shock (wowsims.com): the Holy Shock build (wowsims/forever's builds/holy_shock.siml) on its own list. Its
    -- casts log as rank 3's damage row 25902, replayed as the kit's 20930 (replay.lua's alias; the recipe's header).
    -- Mana: the a4bb3482df log's 3.252 and 1.984 each 0.1 s (was 2.513 outside and 0.754 inside).
    local HS = wowsims(pw.HolyShock, set(EXORCISM_ANY), { fsr = { [0] = { 12.69, 17.44 } } })
    local HS_LIVE = wowsims(pw.HolyShock, set(EXORCISM_ANY), {})
    local HS_REPLAY = { alias = { [25902] = 20930 } }
    it("Holy Shock (wowsims.com) follows wowsims's casts", function()
        local C = hasted(content("paladin_holy_shock", HS, "Holy Shock (wowsims.com)", 60))
        local r, line = ws.gate("Holy Shock (wowsims.com)", C, "paladin_holy_shock", HS_FLOOR, HS_REPLAY)
        ab.check(r.flicker <= HS_FLICKER + 1e-9, "Holy Shock (wowsims.com)", "ON flicker ceiling: " .. line)
    end)
    for _, level in ipairs({ 10, 40, 60 }) do
        it("Holy Shock (wowsims.com) stays live at level " .. level, function()
            local C = content("paladin_holy_shock", HS_LIVE, "Holy Shock (wowsims.com)", level)
            ws.live("Holy Shock (wowsims.com)", C, HS_LIVE_LIMIT[level])
        end)
    end

    -- (RP-PAL) Retribution Seal of Fury (wowsims.com): the Unsealed Wrath build (builds/unsealed_wrath.siml) on upstream's
    -- Seal of Fury twist list (apls/uw_sor_sof.apl.siml); floors: SOF_FLOOR (replay), SOF_LIVE (per level)
    local SOF = wowsims(pw.RetributionSoF, set(EXORCISM_ANY), { fsr = { [0] = { 18.13, 12 } } })
    local SOF_LIVE_W = wowsims(pw.RetributionSoF, set(EXORCISM_ANY), {})
    -- R6 first measurement (re-pin a4bb3482df): 0.955 (67) top [consecration -> seal_of_fury 2 (139.5, 172.5);
    -- consecration -> hammer_of_wrath 1 (181.5)], flicker 0
    -- Live limits (first measurement): nothing useful to cast at every level, traced tick by tick. L10 8.4 (t
    -- 53.8-62.0): no Consecration at 10, the Holy Strike window (Holy Strike and Judgement cooling), Seal of
    -- Righteousness up and Seal of Fury waiting on Echo of Righteousness 3; the world avoiding three swings in a row
    -- (54.43 dodge, 57.58 and 61.14 miss: the harness's own avoid rates) stretched the wait. L40 and L60 6.4 (t 26.6-32.8): Retribution's shape (the swap waits for
    -- the next Judgement, in phase with Consecration). wowsims's seed 101 log idles 5.5 s at most (from 78.52); the same
    -- request at seeds 1-20 idles 6.5-6.6 s at its longest in all 20
    -- 0.95 -> 0.90 re-pin 09ff1b358c (PAL, L2234; traced PAL-B): 0.909 (66) top [consecration -> holy_strike 4, ->
    -- hammer_of_wrath 1, -> seal_of_fury 1], no pack change (the APL, recipe and request are the a4bb ones; the Data header
    -- line is the only text moved). Six misses, each with its cause (log times; decision t = log t + 20.5):
    -- 113.9, 146.3 (holy_strike) and 162.3 (hammer_of_wrath, Hammer 1.0 s from ready leads): Consecration's
    -- `mana.pct_lo>=10` (423.2 of 4232) fails on the belief's lo while the truth passes (lo 357 / 379 / 368, truth 655 / 984 /
    -- 901). The lo carries the oracle's random-roll refills: Demonic Rune 30.50 +1327.7 (900-1500: lo 427.7 under), Major
    -- Mana Potion 123.50 +1952.3 (1350-2250: 602.3 under), Demonic Rune 151.1 +1153 (Consumables.lua books mid +- spread);
    -- the range holds the truth (belief-range-is-a-range), as Retribution's timing floor records (helpers/wowsims.lua,
    -- RP-PAL part 2): the roll spread in mana lo, an accepted shared-belief cause (L2269). A scratch pack with `mana.pct>=10` drops exactly these three (0.909 -> 0.955). (162.3 is not the
    -- running GCD: the GCD is free there, and the slot-1 walk takes no early exit.)
    -- 105.9: Holy Strike 0.110 s from ready ends the walk (Core.lua EARLY_EXIT 0.2 s, printed at that poll); the oracle
    -- casts Consecration.
    -- 137.9: Judgement and Consecration at one stamp: the list's Judge realism protection (`time_to_ready <= full_cooldown
    -- - input_delay`, 0.1 s) bars Holy Strike for the delay; our input_delay is 0 by design (tools/wowsims/apl.lua M.VALUES
    -- inputDelay, docs/wiki/Pack-Translator-Rules.md); a scratch export with 0.1 drops this row only.
    -- 154.3 (seal_of_fury): Echo of Righteousness's third stack refreshed 0.07 s before (154.23); the oracle reads it with
    -- includeReactionTime (ledger L88, the translator ignores it: docs/dev/wowsims-packs.md rule 5). Decisive rerun: the
    -- request with all four includeReactionTime false (the oracle CLI at the pin; the unchanged request reproduces the log
    -- byte for byte) replays 0.923 (65) without this row, the other five unchanged in kind.
    -- Tick agreement 0.888 -> 0.773 is the same rows' ticks, not scored. The Sanctified Judgement fix (the refund at the
    -- seal's current cost, 108 = 180 x 0.6 as the log) took 0.939 -> 0.909: the old 24-mana over-credit per Judgement had
    -- lifted the lo over 423 at 113.9 and 146.3, luck, not a pass
    -- 0.90 -> 0.98 re-pin f93a490633 (REPIN-135-PALADIN): 1.000 (62); 0.968 with a swing clock that moves at the
    -- swing's row, about 0.47 s late (54.42, 87.51), not at PLAYER_SWING
    local SOF_FLOOR, SOF_LIVE = 0.98, { [10] = 8.4, [40] = 6.4, [60] = 6.4 }
    it("Retribution Seal of Fury (wowsims.com) follows wowsims's casts", function()
        local C = hasted(content("paladin_retribution_sof", SOF, "Retribution Seal of Fury (wowsims.com)", 60))
        local r, line =
            ws.gate("Retribution Seal of Fury (wowsims.com)", C, "paladin_retribution_sof", SOF_FLOOR, REPLAY)
        ab.check(r.flicker <= 0 + 1e-9, "Retribution Seal of Fury (wowsims.com)", "ON flicker ceiling: " .. line)
    end)
    for _, level in ipairs({ 10, 40, 60 }) do
        it("Retribution Seal of Fury (wowsims.com) stays live at level " .. level, function()
            local C = content("paladin_retribution_sof", SOF_LIVE_W, "Retribution Seal of Fury (wowsims.com)", level)
            ws.live("Retribution Seal of Fury (wowsims.com)", C, SOF_LIVE[level])
        end)
    end

    -- The build takes no Holy Shock.
    local PROT_DROP = set(pw.Protection.IDS.holy_shock, EXORCISM_ANY)
    local PROT = wowsims(pw.Protection, PROT_DROP, { fsr = { [0] = { 16.5, 0 } } })
    local PROT_LIVE = wowsims(pw.Protection, PROT_DROP, {})

    -- the replay floor: 0.750 (28) was measured on a fight the target never swung in (the export set no tank, GAP AE);
    -- as the tank, 0.583 (48), 0.625 over central fix 12: blocks and hits return mana (Improved Seal of Fury, 61 gains; Shield Specialization, 18)
    -- that the class file does not model and the replay cannot drive (it replays no target swings), so the belief
    -- waits for mana it has (holy_shield -> holy_strike 9, seal_of_fury -> holy_strike 4)
    it("Protection (wowsims.com) follows wowsims's casts", function()
        local C = content("paladin_protection", PROT, "Protection (wowsims.com)", 60)
        -- 0.964 on central fix 12 (GAP R) was the untanked fight's; the tanked one's floor is 0.62 (30/48)
        -- 0.62 -> 0.84 re-pin e2842f0a78: 0.846 (52) top [holy_shield -> holy_strike 6; seal_of_fury -> holy_strike 2]
        -- (0.788 before PROT_REPLAY's procs: Holy Shield's block hits restarted its believed cooldown); the 8 left have
        -- the belief under the truth: wowsims returns 105.08 mana on every landed Shieldsworn Holy Strike (the kit does
        -- not model it, gaps.md CU; 45.00, 103.90, 163.00 follow one) and Holy Shield's price, ours 240 (DB2) vs
        -- wowsims's 195, is a necessary cause in 5 of the 8 (the log's mana before Holy Shield: 196-275, five under 240)
        -- 0.84 -> 0.88 (R31 owner fact: Holy Shield rank 3 costs 195, the kit's 240 was DB2 70707's Era ladder): 0.885
        -- (52) top [holy_shield -> holy_strike 4; seal_of_fury -> holy_strike 2]; 45.00 and 163.00 now agree. The 6 left
        -- (34.04, 88.04, 103.90, 128.04 Holy Shield; 108.04, 172.04 Seal of Fury) all have the truth over the cost and
        -- the belief's lo under it (lo 119 / 161 / 171 / 22 / 162 / 23 vs truth 225 / 275 / 196 / 214 / 300 / 256): the
        -- unmodelled Shieldsworn Holy Strike return (gaps.md CU), no longer the price
        -- 0.88 -> 0.95 pin move 2 (e5a9cd2a2dfc, logs identical to 4b0030a44b's but the header) on CN8: 0.958 (46/48), top
        -- [holy_shield -> holy_strike 1; seal_of_fury -> holy_strike 1] (decisions on-GCD; tick agreement 0.866). Cause of the
        -- rise from 0.885 (old pin, rank 3 at 195): the log casts Holy Shield rank 4 (1239570), and PROT_REPLAY's procs now
        -- hold its block hits (Tag 2) and Shieldsworn returns (Tag 1328544), which were replayed as casts that restarted
        -- Holy Shield's believed cooldown and spent 240 mana. The 2 left are the unmodelled Shieldsworn Holy Strike
        -- return (gaps.md CU)
        -- 0.95 -> 0.89 re-pin e5a9cd2a2d -> e4ef929e54: 0.894 (47) top [consecration -> holy_shield 2; seal_of_fury ->
        -- holy_strike 2; holy_shield -> holy_strike 1]. The flip alone measures the same 0.894 (no CN22 rounding, no
        -- GCD-edge fix), so the new log is the cause: its unmodelled returns grew (Shieldsworn's 1310925 Tag 1328544 21 ->
        -- 26, Shield Specialization's 17 -> 18, 98.48 each). All 5 misses have the belief under the truth at a cost
        -- crossing (log 61.50, 79.10, 106.81, 130.31, 142.31: lo 110-249 vs truth 201-402): gaps.md CU
        -- 0.89 -> 0.90 re-pin a4bb3482df (RP-PAL, the new log; pack unchanged): 0.907 (43) top [holy_shield ->
        -- holy_strike 2; seal_of_fury -> holy_strike 2]
        -- 0.930 (43) at 4348258107 -> 1.000 (43) PAL-120 round 2 (floor kept): the world wears its shield (the Shieldsworn
        -- return was the kit's all along) and Shield Specialization's block return is modelled; gaps.md CU closed.
        -- ON flicker ceiling 0.34 (PAL-120 fix 1; 0.33/min measured, one flip, 0.00 before round 2): log 154.2,
        -- holy_strike > judgement > holy_strike, the EARLY_EXIT near-tie of gaps.md DB with no fact between (the timing
        -- floor's 154.22 row, helpers/wowsims.lua paladin_protection)
        -- 0.00/min measured at CORE-REGEN-120 (the 154.2 flip gone: the whole-step lo keeps Holy Strike first at 154.10,
        -- helpers/wowsims.lua paladin_protection); the ceiling kept
        -- FLOORS 1.2.0: 0.34 -> 0, the reading (0.00/min, oracle 0.00, make accuracy 50704775877 on the frozen tip 621d9d878;
        -- one flip in this 180 s replay reads 0.33)
        local r, line = ws.gate("Protection (wowsims.com)", C, "paladin_protection", 0.90, PROT_REPLAY)
        ab.check(r.flicker <= 0 + 1e-9, "Protection (wowsims.com)", "ON flicker ceiling: " .. line)
    end)
    -- the pack's own worst idle at 60: wowsims's priority spends itself dry (its own Protection is out of mana from 24 s),
    -- so its longest wait is for mana. 10.4 on central fix 22 rebased (the live world's presses resolve from the driving
    -- instance's current state: L60 11.8 -> 10.4, L40 11.0 -> 9.4, L10 8.6, measured with the gate counting only on-GCD
    -- presses, final review fix 3); 17.8 before (the untanked fight's)
    -- 11.0 at L40 with the world's parry haste (decision 63: every seeded fight reordered; L60 8.4)
    -- 12.6 at L60 from Swift Judgement as a second Judgement (hotfix 113554, 66573cf37: no Judgement reset, no free
    -- Judgement charge; wowsims swift_judgement.go): a mana wait for Holy Strike, Retribution Aura the only usable
    -- on-GCD press (L10 8.6, L40 8.4)
    -- 12.6 -> 4.6 re-pin e2842f0a78 (the new build's Shieldsworn: Holy Strike every 6 s); L10/L40 keep the 6 s bar,
    -- only L60 may follow LIVE60 (R22): L10 8.6 -> 4.4 with the recipe's Seal of Fury refresh (R28); L40 8.4, its own
    -- measured limit (R28, a one-bracket exception to R7): out of mana, nothing castable; a filler would spend mana the
    -- character lacks (10.6 s with the refresh, so the refresh stops at Holy Shield). R28a ratifies that guard
    -- (`!talent.holy_shield.enabled`): the exception is a band, L32-L40 (Holy Shield learned, Shieldsworn not,
    -- mana-dry), idle over 6 s either way (L32 11.0, L35-L40 8.4); gated at L40 only; no other bracket got a higher limit
    -- 4.6 -> 4.4 (R31: Holy Shield rank 3 costs 195, not 240; the price is the only change, L10 4.4 and L40 8.4 hold,
    -- rank 3 is learned at 60 only)
    -- 4.4 -> 4.6 at L60 (Holy Shield's four ranks, the owner's in-game tooltips 2026-11-06: 100 / 150 / 195 / 240 at
    -- 30 / 40 / 50 / 60, was the DB2's 150 / 195 / 195 at 40 / 50 / 60): rank 4's 240 is L60's price again, under
    -- the 6 s bar; L10 8.6 and L40 8.4 (rank 2 at 150, the old rank 1's price) hold; the replay keeps rank 3 (PROT);
    -- the L32-L40 band above was measured on the DB2 ladder
    -- R41 (owner policy, supersedes R28's L10 filler and R28a's guard): the Seal of Fury refresh (`remains<24`) is gone;
    -- wowsims's own line re-seals when the seal is down. L10 4.4 -> 8.6, its measured limit: nothing useful to cast:
    -- Holy Strike and Judgement cooling, Seal of Fury and Righteous Fury up (L10-L15 8.6, t 6.6-15.0). L20-L25 6.4,
    -- nothing useful to cast: Holy Strike (10 s) and Consecration (8 s) cooling, the seal up, Judgement off the GCD, Exorcism (879 ranks)
    -- unusable off Undead/Demon (the kit refuses; the harness world's missing creature-type check,
    -- paladin_world.lua:132, made it look castable); mana 70-92%, no gap-AB effect; reported, never gated (the gates
    -- sample L10/L40/L60).
    -- L40 8.4 keeps R28's cause: out of mana (86), nothing castable; the band L32 11.0
    -- (mana 13), L35-L40 8.4
    -- is the same cause, gated at L40 only; L41 and up 4.4 (Shieldsworn)
    -- pin move 2 on CN8 (steady icons on), measured: L10 8.6 -> 8.4 (the same cause: nothing useful to cast), L60 4.6
    -- (rank 4's 240 as above; the 6 s bar governs), L40 8.4 holds
    -- re-pin e5a9cd2a2d -> e4ef929e54: L10 8.4, L40 8.4, L60 4.6 hold. Between them CN22 (Judgement 90 -> 91) moved the
    -- L40 band to 14.4 s (ledger L1210: Judgement pressed off the GCD at 115.2 ahead of Holy Strike); the new log's
    -- regen (16.5 a second outside the rule, was 17.38; Protection's only change after it) moves it back to 8.4
    local PROT_LIVE60 = 4.6
    local PROT_LIVE40 = 8.4
    local PROT_LIVE10 = 8.4
    for _, level in ipairs({ 10, 40, 60 }) do
        it("Protection (wowsims.com) stays live at level " .. level, function()
            local C = content("paladin_protection", PROT_LIVE, "Protection (wowsims.com)", level)
            local limit = level == 60 and math.max(6, PROT_LIVE60)
                or level == 40 and PROT_LIVE40
                or level == 10 and PROT_LIVE10
                or 6
            ws.live("Protection (wowsims.com)", C, limit)
        end)
    end
end)
