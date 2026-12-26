-- tests/Forever/wowsims_warrior_spec.lua (wowsims packs plan, Tasks 5-6): the Warrior wowsims.com packs against
-- wowsims/forever's own fights (tests/Forever/wowsims/*.log; wowsims/forever (MIT, https://github.com/wowsims/forever))
-- and at three levels.
-- The Adaptive Combat Assistant (272437) is a Defensives toggle item (ledger L2193); Protection casts it as
-- adaptive_combat_assistant_offensive (TRK-3, its wowsims offensive-trinket group) on the Cooldowns toggle, which the
-- timing rows read under the item's key (timing.poll: a variant is its original), so decision 6 is shown at 0.00.
local ws = require("Forever.helpers.wowsims")
local ww = require("Forever.helpers.warrior_world")
local loop = require("Game.harness.loop")
local replay = require("Game.harness.replay")

local function content(spec, base, pack, level, extra)
    local o = {
        pack = pack,
        level = level,
        talents = ws.header(spec).talents,
        learn = ws.learn("WARRIOR", spec),
        race = ws.race(spec),
    }
    for k, v in pairs(extra or {}) do
        o[k] = v
    end
    return ws.content(base, o)
end

-- Forever's Overpower window (aura 1282733, 5 s): wowsims's Overpower condition; the client cannot list it, so the
-- replay keeps it in the truth (`hidden`) and answers Overpower's usability from it.
local ARMS = {
    kit = { "spearing_strike", "berserker_rage" },
    requires = {
        overpower = function(_, e)
            return e.auras[1282733] ~= nil and e.form == 1, "no window"
        end,
    },
}
local ARMS_REPLAY = { hidden = { [1282733] = true }, procs = {} }
-- The replay's character wields the wowsims build's main hand, so the client's swing speed is the log's swings', not
-- the loop world's 3.6 s weapon: 3.53 s at a4bb3482df (prebis_arms: Destiny, 647, 3.6 s in wowsims's db, the log's 46
-- main-hand periods 3.53); 3.8 s before (p1_arms: Arcanite Reaper, 12784, ItemDelay 3800 in the Forever DB2).
local ARMS_CHAR = setmetatable({
    character = function()
        local c = ww.character()
        c.speed = { 3.53 }
        return c
    end,
}, { __index = ww })

-- Fury: the same Overpower window (its Overpower Weaving group reads 1282733); Berserker Rage is a trained ability the
-- loop kit lacks. The base is the dual-wield world (ww.Fury), the log's own weapon speeds.
local FURY = { kit = { "berserker_rage", "reckless_swings" }, requires = ARMS.requires }
-- A live loop (no replay) keeps the world's own Overpower rule, as fury_gate.lua's loops do: `requires` reads aura
-- 1282733, which only a replay's log writes. With it, a dodge opened the belief's window out of Battle Stance, the
-- client then refused Overpower in it, and Fury swapped stances every ~1.2 s until the dodge aged out (L1077).
local ARMS_LIVE_KIT, FURY_LIVE_KIT = { kit = ARMS.kit }, { kit = FURY.kit }
-- Whirlwind's off-hand hit (1680 Tag 15, the off hand's item slot) is logged as its own Casting line: a hit of the one cast, not a decision.
-- wowsims logs the Heroic Strike queue (25286 Tag 1) as an aura the client never shows (the client sees
-- IsCurrentSpell): hidden.
-- Every rank's queue, so a build casting a lower rank (R30) hides it too.
local HEROIC_STRIKE_RANKS = { 78, 284, 285, 1608, 11564, 11565, 11566, 11567, 25286 }
local function hideQueue(hidden)
    for _, id in ipairs(HEROIC_STRIKE_RANKS) do
        hidden[id] = true
    end
    return hidden
end
local FURY_REPLAY = { hidden = hideQueue({ [1282733] = true }), procs = { ["1680:15"] = true }, speed = 2.1 }
-- Fury 2H (RP-WAR, a4bb3482df): Fury's knobs on a two-hander: no off-hand hit, the log's own first main-hand period
-- (3.53 s, Destiny)
local FURY2H_REPLAY = { hidden = hideQueue({ [1282733] = true }), procs = {} }
-- new pack (RP-WAR, R6 first measurement): 0.935 (87 of 93); top misses whirlwind -> reckless_swings 2, whirlwind ->
-- sunder_armor 2, bloodthirst -> overpower 1
-- Re-pin 09ff1b358c (WAR 1.1.0, L2234): measured 0.936 (88 of 94), floor kept; timing fixture re-recorded (89 -> 90
-- on-GCD decisions: the re-timed log, upstream's Execute rework)
-- Re-pin 09ff1b358c -> 4348258107 (WAR 1.2.0, L2339): measured 0.938 (90 of 96), floor kept (Execute under Whirlwind);
-- top misses whirlwind -> reckless_swings 2, whirlwind -> sunder_armor 2, bloodthirst -> overpower 1
-- L2320 (the queue-window term, as Fury's): measured 0.938, floor kept; timing fixture re-recorded: Battle Stance 87.60
-- early 1.40 -> 0.40 s; replay flicker 0 -> 2.00/min (ungated): Fury's ENG-QW class
-- L2374 (TIMING-130, 1.3.0): measured 0.938, floor kept; replay flicker 2.00 -> 0, total agreement 0.742 -> 0.710
-- Re-pin 4348258107 -> f93a490633 (REPIN-135-WARRIOR, R6): 0.93 -> 0.92 (87 of 94; measured 0.926): wowsims's own roll. The
-- list is unchanged; Reckless Swings' global cooldown is 1.5 s (was 1), so the log is another fight from its first press.
-- The same request on random seeds 101-120 reads .946 (sd .023, .895-.979) at the old pin and .942 (sd .023, .903-.978)
-- at this one; the kit's 1.5 s gains one decision on this log (execute 154.77)
local FURY2H_FLOOR = 0.92
-- The pack's own worst idle per bracket (R7, R22a, R41 as Fury's; first measurement, traced seed 1): L10 10.4 (23.4-33.8
-- s: Rend up and waiting to drop, rage 14-50 to the off-GCD Heroic Strike: nothing useful to cast, Fury's L10 class);
-- L40 8.8 (107.4-116.2 s: rage 9.7-10.1 under Sunder Armor's cost, rage-starved); L60 8.4 (81.2-89.6 s: rage 5-23 under
-- Whirlwind's 25 and Bloodthirst's 30, pooling as wowsims does; its own log's longest on-GCD gap is 5.96 s)
-- L10 10.4 -> 10.6 (RAGE-FLOOR-135, one poll): the same class at 74.6-85.0 s, Rend up at rage 57-75; the fight re-times
-- from 47.0 s, where the forecast no longer pays a white hit for the swing a Heroic Strike replaced
local FURY2H_LIVE = { [10] = 10.6, [40] = 8.8, [60] = 8.4 }

-- Protection: wowsims's Revenge window is an aura it logged under Revenge's own ID (25288) before e2842f0a78, and logs
-- as the DB2's Defensive State 5302 since (5 s, from a block, dodge or parry of the target's swing). The replay does not replay the target's swings, so the
-- window stays in the truth (`hidden`) and answers Revenge's usability; the live world's mob swings at us, so there
-- Revenge keeps the world's own requirement. The Heroic Strike queue (25286 Tag 1) as Fury's. Shield Slam is the talent's
-- rank 1 plus its trained ranks (the log casts rank 4, 23925).
local PROT_KIT =
    { "berserker_rage", "retaliation", "revenge", "shield_block", "shield_slam", "shield_wall", "shield_bash", "taunt" }
local PROT = {
    kit = PROT_KIT,
    requires = {
        revenge = function(_, e)
            return (e.auras[5302] ~= nil or e.auras[25288] ~= nil) and e.form == 2, "no window"
        end,
    },
}
-- speed: the log's main-hand period (2.40 s at e4ef929e54: the Pre-BiS gear; 2.35 s before)
local PROT_REPLAY = { hidden = hideQueue({ [5302] = true, [25288] = true }), procs = {}, speed = 2.40 }

describe("the Warrior wowsims.com packs #slow #wowsims", function()
    it("Arms (wowsims.com) follows wowsims's casts", function()
        -- carries L2343 (FLOORS 1.2.0: OPEN in the ledger; replay weapon range, REPLAY 92ca06cb4 reads the log's
        -- main-hand range only for single-wield logs with >= 10 plain hits, else the content range; off hand L2394)
        ws.gate(
            "Arms (wowsims.com)",
            content("warrior_arms", ARMS_CHAR, "Arms (wowsims.com)", 60, ARMS),
            "warrior_arms",
            -- measured 0.896: 0.910 after central fixes 7, 13 and 16 (was 0.86, provisional), less the pre-pull Berserker
            -- Rage wowsims casts at -4.5 without Improved Berserker Rage (the build has none), which the user's ruling
            -- (2026-10-21) gates on that talent (berserker_rage -> battle_shout, 1 of 67); 0.881 (59 of 67) with the world's
            -- parry haste (decision 63): the same-frame Bloodrage gap (gaps.md, fix 40); 0.896 (60 of 67) with fix 40.
            -- Re-pin e2842f0a78 (lane 14, R6): 0.917 (66 of 72; base 0.943, inside max(0.02, 2/72)); the recipe header
            -- names each disagreement
            -- Re-pin 4b0030a44b/e5a9cd2a2d (0.7 warrior lane, R6): 0.88 (62 of 70; measured 0.886 under steady icons) from 0.91: the
            -- ruled berserker_rage gate (1), Overpower weaves (overpower -> rend 9.55 and 92.45, -> sunder 65.85, -> slam 101.55:
            -- the usability answer's delay after a dodge), spearing_strike -> mortal_strike (50.65, 100.05) and mortal_strike
            -- slam (131.95) at the cooldown's edge
            -- Re-pin e5a9cd2a2d -> e4ef929e54 (0.9 warrior lane, R6): 0.91 (61 of 67; measured 0.910) from 0.88: wowsims's new
            -- Arms gear re-times the fight after 79.85 (the old log with today's kit still reads 0.886, so the Overpower window
            -- fix f2812da55 moves none of its decisions): the shared four (berserker_rage -> battle_shout -4.50, overpower
            -- -> rend 10.05, spearing_strike -> mortal_strike 57.00, overpower -> sunder_armor 79.85) and two of the old
            -- classes (mortal_strike -> spearing_strike 144.45 at the cooldown's edge, overpower -> slam 163.45, R46)
            -- Re-pin e4ef929e54 -> ab0f00e4fc (R6): 0.91 kept (61 of 67; measured 0.910), the same six misses: the new log
            -- (Unbridled Wrath 5/5 on the two-hander, 1 rage a proc) re-times no decision; the kit's Unbridled Wrath
            -- (59.5%, 1 rage a proc with any weapon, owner L1397 (3) / L1419) moves none either
            -- Re-pin ab0f00e4fc -> a4bb3482df (RP-WAR, R6): 0.91 kept (76 of 83; measured 0.916): the new log (Pre-BiS
            -- Arms gear, Destiny 3.53 s; Weaponmaster's extra swings; Stance Dance on, the list's default) and pack;
            -- top misses mortal_strike -> rend 2, the ruled berserker_rage -> battle_shout (-4.50), execute -> slam 1
            -- Re-pin 09ff1b358c -> 3d2959e686 (ARMS-111, L2300, R6): 0.91 kept (100 of 105; measured 0.952, 0.916 at
            -- 09ff1b358c): upstream's list (Improved Slam's Slam first, Heroic Strike from 80 rage) on the new talents
            -- (Reckless Swings, Enrage); top misses overpower -> rend 2, the ruled berserker_rage -> battle_shout,
            -- mortal_strike -> execute 1
            -- Re-pin d4c2819d1c -> f93a490633 (REPIN-135-WARRIOR, R6): 0.91 -> 0.97 (101 of 104; measured 0.971, was 0.952):
            -- upstream's Slam through the execute phase, Reckless Swings' 1.5 s global cooldown in log and kit. Over random
            -- seeds 101-120 .958 (sd .014) -> .962 (sd .016). Total agreement 0.845 -> 0.818 is the roll (seeds .828 -> .839)
            0.97,
            ARMS_REPLAY
        )
    end)
    -- the replay's world is the log's: loop.run presses nothing of ours (Task 3's loop_spec check runs on a stub pack)
    it("Arms (wowsims.com)'s replay presses nothing", function()
        local C = content("warrior_arms", ARMS_CHAR, "Arms (wowsims.com)", 60, ARMS)
        local L = loop.new(C)
        local R = replay.new(ws.log("warrior_arms"), L.oracle, ws.replayOptions(C, "warrior_arms", ARMS_REPLAY))
        local run = loop.run(L, 1, { replay = R, trace = false }, { { H = L.us } })
        assert.are.equal(0, run.presses)
        assert.is_true(#run.dec.ours > 40, "decisions scored")
    end)
    -- The pack's own worst idle per bracket (R7; R22a: L10 and L40 keep the 6 s bar unless a measured limit names its
    -- cause; R41, owner 2026-11-05: an idle with nothing useful to cast is correct and gets a measured limit, never a
    -- filler). L60: wowsims's pooling, 9.2 after fixes 7, 13 and 16, 5.0 measured with R41 (the shared max(6, LIVE60)
    -- lifted L10 and L40 to 9.2 before). L10 7.4 and L40 12.8 since R41 removed the leveling Hamstring (5.6 / 5.6 with
    -- it; 9.0 / 11.2 before it): nothing useful to cast before Mortal Strike's talent: L10 Rend, Thunder Clap and five
    -- Sunders up, the rage going to the off-GCD Heroic Strike; L40 the same with Slam and Spearing Strike cooling.
    -- Re-pin e2842f0a78 (lane 14): 7.4 / 8.6 / 5.6 measured; L40 12.8 -> 8.6 (R6, R41: 37.4-45.4 s, Slam 8.5 s and
    -- Spearing Strike cooling, Rend up 8.1 s, five Sunders up, rage 12-28 pooling to the off-GCD Heroic Strike: nothing
    -- useful to cast); L10 and L60 stay
    -- Re-pin 4b0030a44b (R6, R41): L40 10.0 from 8.6 (measured 14.0 before the v0.6.2 melee-range
    -- fix merged: Heroic Strike now hides out of melee): Slam's cooldown is now 15 s (no Improved Slam at L40) and Mortal Strike is
    -- not learned. Traced (seed 1, 38.2-48.2 s): the only on-GCD ability the world would accept was Rend (772), whose debuff is
    -- up, so the pack correctly does not recast it: nothing useful to cast (R41)
    -- L60 6.0 -> 6.2 (regen phase lane, R22 LIVE60 = the pack's own worst idle at 60; cause harness: the indexed poll
    -- clock (ledger L606/L667; a rage world has no regen grid) re-times the fight: worst idle 6.2 s, presses 49)
    -- L60 6.2 -> 9.6 (0.8.5 accuracy-timing, controller L1098): rage-starved (R41), 33.6-43.0 s: truth 4.1 rage, only
    -- the racial defensive (Shatter Curse) usable; Mortal Strike cooling, then Rend waiting on rage. The fight is
    -- re-timed because the live world now accepts Overpower (731c670e2: the world's own dodge rule)
    -- L10 7.4 -> 9.0 (WT-1, L2019 (3): the Warrior worlds pay damage-taken rage, so the fight re-times; traced, seed 1 t 25.4-35.6 s:
    -- rage 0.5-21, the only on-GCD abilities the world would accept were Shatter Curse (the racial defensive, never pressed
    -- at full health) and Rend, whose debuff is up: nothing useful to cast, as the L40 / L60 notes above)
    local ARMS_LIVE = { [10] = 9.0, [40] = 10.0, [60] = 9.6 } -- 9.0 / 10.0 / 9.6
    for _, level in ipairs({ 10, 40, 60 }) do
        it("Arms (wowsims.com) stays live at level " .. level, function()
            ws.live(
                "Arms (wowsims.com)",
                content("warrior_arms", ww, "Arms (wowsims.com)", level, ARMS_LIVE_KIT),
                ARMS_LIVE[level]
            )
        end)
    end
    it("Fury (wowsims.com) follows wowsims's casts", function()
        ws.gate(
            "Fury (wowsims.com)",
            content("warrior_fury", ww.Fury, "Fury (wowsims.com)", 60, FURY),
            "warrior_fury",
            -- measured 0.917: 0.933 after central fixes 7, 13 and 16 (was 0.81 with GAP AD), less the pre-pull Berserker
            -- Rage the user's ruling (2026-10-21) gates on Improved Berserker Rage, which the build lacks (1 of 60);
            -- 0.897 (61 of 68) after the harness corrected to the measured swing timing (2026-10-22): the log's swings
            -- take health at the swing, so the execute phase opens a landing lag earlier than the rows show it; 0.926 (68)
            -- with the world's parry haste (decision 63). Re-pin e2842f0a78 (lane 14, R6): 0.851 (74 of 87; base 0.922):
            -- owner R46 accepts it: the belief holds an avoid on our own swing provisional until the swing ticket closes
            -- (1.5 s main hand, 2.0 s off hand: Events/Rows.lua, Events/Melee.lua L.PAIR_WINDOW_MS), so the dodge row the
            -- Overpower Weaving swap reads (enemy_dodged) reaches the kit 1.57-2.17 s late, after wowsims has swapped and
            -- cast (0.1-1.1 s after the dodge): the top misses are overpower -> bloodthirst / whirlwind / execute (3, 3, 2)
            -- Re-pin 4b0030a44b/e5a9cd2a2d (R6): 0.86 (86 of 99; measured 0.869) from 0.85: Overpower weaves (the R46 latency, and
            -- the stance keep fixed to 25: 4 overpower -> bloodthirst), 3 Reckless Swings (the 20-rage shortcut moves the belief's
            -- rage, blocker note warrior-1), execute -> death_wish, execute -> reckless_swings
            -- Re-pin e5a9cd2a2d -> e4ef929e54 (0.9 warrior lane, R6): 0.82 (82 of 100; measured 0.820, after the Overpower
            -- window fix f2812da55; 0.800 before it) from 0.86. The old log with today's kit reads 0.879 (87 of 99), so the
            -- drop is the new log (wowsims's new Fury gear, 3 slots, re-times the fight after 43.50). Misses by class, new
            -- log 18 / old log 12: Overpower weaves (R46 latency) 5 / 5 (10.50, 19.43, 32.00, 98.06, 155.94); a cast on a
            -- swing's rage inside one poll 2 / 1 (167.34; 177.34: the off-hand miss at 176.00, then Bloodrage +12.5 and
            -- Execute at 177.34); an own main-hand miss just before the GCD, its rage still forecast (Sunder over
            -- Execute) 2 / 0 (171.84, 175.84); gap AS, a Sunder avoid credited across our own swings (central, blocker
            -- note repin-warrior-09-2) 1 / 0 (123.24, now fixed); Sunder's own avoid on a fresh application 2 / 0
            -- (94.00, 135.24, ledger L1323); Reckless Swings (the 20-rage
            -- shortcut, warrior-1) 3 / 3 (13.50, 43.50, 154.74); execute -> death_wish 1 / 1 (149.88); the opening
            -- whirlwind -> sunder_armor 1 / 1 (0.00); a Sunder fade at or just before wowsims's cast 1 / 1 (79.00). The one avoided
            -- Execute (145.09) moves no decision (belief 12 vs truth 14.9)
            -- 0.82 -> 0.83 (83 of 100; measured 0.830) with gap-as-09 merged: 123.24 bloodthirst agrees (the 93.76 swing's
            -- MISS no longer undoes the 94.00 Sunder's refresh). 94.00 and 135.24 stay, a different class than the gap AS
            -- above: Sunder's own MISS / DODGE on a fresh application (80.50, 126.24) keeps the belief's first stack, so a
            -- later Sunder reads 5 one cast early (central, repin-warrior-09-4). The avoided Execute's give-back
            -- (refundNowOnAvoid) moves no decision: the same-frame avoid reads lo 12 with the field on or off
            -- Re-pin e4ef929e54 -> ab0f00e4fc (R6): 0.89 (90 of 101; measured 0.891) from 0.83: the new log, wowsims's rage
            -- rules (#1069/#1099: Unbridled Wrath rolls on Heroic Strike and Cleave, which spend a Reckless Swings and a
            -- Flurry charge a cast; Heroic Strike 12 -> 5 casts) re-time the fight; the old kit reads the same 0.891 on
            -- this log, so the kit's Unbridled Wrath 59.5% / strike changes move no decision. Misses (11): Overpower weaves
            -- (R46 latency) overpower -> rend 12.00, -> bloodthirst 18.10, -> whirlwind 29.40 and 51.61, -> reckless_swings
            -- 139.36; whirlwind -> sunder_armor 0.00 (the opening) and 117.30, -> rend 53.15, -> reckless_swings 62.26;
            -- sunder_armor -> overpower 124.96; execute -> sunder_armor 161.30 (not traced per row)
            -- 0.89 -> 0.881 (89 of 101; L1560): fix (a): a reaction gain netted against its own swing's lift (L1504/L1538);
            -- one decision moves, 141.96 rend -> bloodthirst: at 141.80 the old floor read 6.49 over the log's 5.43 after
            -- each un-netted Reckless Swings +5 (133.20, 135.40, 137.40), the netted one 1.87, so the 10-rage Rend waits
            -- lane eng3-p3 (L138 windows): measured 0.891 (90 of 101), floor kept; timing fixture re-recorded, 2 decisions:
            -- 12.00 overpower never -> shown at the cast: in Battle Stance (11.87) the client's yes opens the window
            -- (base: the 6.00 Sunder dodge's row, age 5.99997 < 6, applied a non-positive span and shadowed the yes);
            -- 79.76 sunder_armor a 1.5 -> 0: the raw set at 79.60 is the same (sunder, then battle_stance), base held its
            -- weave icon one update (steady icons: new at 79.40 from the 77.63 dodge's row), the head's showed since 78.80
            -- (the window from the client's yes at 77.80)
            -- 0.881 -> 0.891 (90 of 101; L2037, form-reread): the replay's client answers form 0 for one poll inside our own
            -- stance cast's window (1093.12, 1152.23); the same-frame rule waits and reads the stance on the next poll instead
            -- of logging the 0. One decision moves, 53.15 whirlwind (cost on): never -> late 1.89 s
            -- Re-pin ab0f00e4fc -> a4bb3482df (RP-WAR, R6): 0.891 -> 0.92 (94 of 102; measured 0.922): the new log
            -- (upstream's Fury talents and Pre-BiS Fury gear, the trainer ranks) and pack (no rage <= 73 cap on the
            -- Overpower weave; rage <= 40 on the Battle Stance swaps); top misses bloodthirst -> sunder_armor 1,
            -- bloodthirst -> whirlwind 1, execute -> reckless_swings 1
            -- Re-pin a4bb3482df -> 09ff1b358c (WAR 1.1.0, L2234): 0.92 -> 0.91 (95 of 104; measured 0.913), a RECORDED
            -- DEVIATION (gap 5, `includeReactionTime`, apl.lua rule 5), no helper/kit/translator defect: the first 141 s miss
            -- the same six decisions as a4bb; the execute phase is re-timed (upstream's Execute rework, EV-0272) and its
            -- first divergence is log 151.04: Sunder Armor fades at that timestamp, and the Sunder group's stack read
            -- (auraNumStacks includeReactionTime) still sees 5, so wowsims casts Death Wish; our client shows the fade
            -- (death_wish -> sunder_armor). Decisive rerun (WAR-B: the checked-in request with only that flag removed, on
            -- the pin's wowsimcli-sim-pin; the unchanged request reproduces the log byte for byte): wowsims casts Sunder
            -- Armor at 151.04. Then sunder_armor -> execute 154.04 (a swing's rage 0.03 s before the
            -- decision, rage 10.3 vs 17.5) and overpower -> execute 158.54 (no belief Overpower window)
            -- Re-pin 09ff1b358c -> 4348258107 (WAR 1.2.0, L2339): measured 0.953 (102 of 107), floor kept: the new log
            -- (upstream's preset talents with Spearing Strike, Execute under Whirlwind); one miss each, bloodthirst ->
            -- overpower, execute -> sunder_armor, overpower -> whirlwind
            -- L2320 (the translator's queue-window term on an off-GCD strictSequence first member): measured 0.953,
            -- floor kept; timing fixture re-recorded: early Battle Stance rows 12 -> 7, each at most 0.40 s early (the
            -- spell queue window, the ruling's exit criterion); 44.76 / 65.42 / 90.92 / 123.57 / 172.03 early -> in
            -- grain; Heroic Strike 8.50 late -> never, 26.86 never -> in:queue; its landing rows 60.07, 62.19 and 87.00
            -- moved (scope rows, no gate reads them). Replay flicker 0.67 -> 3.67/min
            -- (ungated, L499): one-poll `<on-GCD pick> -> battle_stance -> <pick>` flips with gcd.remains in
            -- (0.2, 0.4], the walk's EARLY_EXIT 0.2 against wowsims's 0.4 window (ENG-QW)
            -- L2374 (TIMING-130, 1.3.0; the term's recheck surely past its crossing): measured 0.953, floor kept; total
            -- agreement 0.727 -> 0.732, replay flicker 3.67 -> 0.67/min; timing fixture re-recorded
            -- Re-pin 4348258107 -> f93a490633 (REPIN-135-WARRIOR, R6): 0.91 -> 0.90 (103 of 114; measured 0.904, was
            -- 0.953): wowsims's own roll. The list is unchanged; Reckless Swings' global cooldown is 1.5 s (was 1), so the
            -- log is another fight from 0.00 (22 dodges for 13, 14 Overpowers for 10). The same request on random seeds
            -- 101-120, replayed: .897 (sd .055, .729-.953) at the old pin, .893 (sd .033, .838-.963) here: the old log
            -- (seed 101) was the best of its 20. Top misses, the old classes: overpower -> spearing_strike and rend ->
            -- spearing_strike (the rage under a weave's cost in the belief's floor), overpower -> bloodthirst (R46).
            -- Total agreement 0.732 -> 0.638 likewise (.692 and .680 over the seeds); its first pair, sunder_armor ->
            -- battle_stance (59 ticks, now 58), is L2363's queue window, not the fall
            0.90,
            FURY_REPLAY
        )
    end)
    -- The pack's own worst idle per bracket (R7, R22a, R41 as Arms's). L60 6.8: wowsims's pooling, after fix 16 (8.2
    -- with GAP AD's Intercept). Below Bloodthirst nothing useful to cast: L10 7.6 (Battle Stance: Rend up, five Sunders
    -- up, the rage pooling for the off-GCD Heroic Strike; the world's off hand by rank moved it from 7.4); L40 8.4 since
    -- R41 removed the leveling Hamstring (2.4 with it): Berserker Stance (no Rend or Overpower), Whirlwind cooling, five
    -- Sunders up, the rage going to Heroic Strike
    -- Re-pin e2842f0a78 (lane 14, R41 measured limits; the build's new talents): L10 10.4 (28.4-38.8 s: Rend up, its
    -- refresh 10 -> 0.8 s out, five Sunders up, Battle Shout up, the rage to the off-GCD Heroic Strike); L60 8.6 (24.0-32.4 s:
    -- Bloodthirst 3.9 s and Whirlwind 8.4 s cooling, Death Wish not in the queue, five Sunders up, rage 3-28 pooling
    -- for Bloodthirst: wowsims's pooling). L40 8.4 unchanged.
    -- L10 10.4 -> 10.6 (re-pin a4bb3482df, RP-WAR, R41): the header's new Fury talents re-time the fight; traced seed 1,
    -- 71.2-81.8 s: Rend up and waiting to drop (second in the queue), rage 23-52 to the off-GCD Heroic Strike: nothing
    -- useful to cast, the class above
    -- L10 10.6 -> 11.0 (fury-weapons fix round 2, A/B on the melee haste the world tells the addon: haste 0, base read 2.11, 10.4; the
    -- consistent 2.8 read, 11.0; not traced past that: one 0.4 s idle in the single L10 fight)
    local FURY_LIVE = { [10] = 11.0, [40] = 8.4, [60] = 8.6 } -- 11.0 / 8.4 / 8.6
    for _, level in ipairs({ 10, 40, 60 }) do
        it("Fury (wowsims.com) stays live at level " .. level, function()
            ws.live(
                "Fury (wowsims.com)",
                content("warrior_fury", ww.Fury, "Fury (wowsims.com)", level, FURY_LIVE_KIT),
                FURY_LIVE[level]
            )
        end)
    end
    it("Fury 2H (wowsims.com) follows wowsims's casts", function()
        -- carries L2343 (FLOORS 1.2.0: OPEN in the ledger; replay weapon range, REPLAY 92ca06cb4 reads the log's
        -- main-hand range only for single-wield logs with >= 10 plain hits, else the content range; off hand L2394)
        ws.gate(
            "Fury 2H (wowsims.com)",
            content("warrior_fury_2h", ww.Fury2H, "Fury 2H (wowsims.com)", 60, FURY),
            "warrior_fury_2h",
            FURY2H_FLOOR,
            FURY2H_REPLAY
        )
    end)
    for _, level in ipairs({ 10, 40, 60 }) do
        it("Fury 2H (wowsims.com) stays live at level " .. level, function()
            ws.live(
                "Fury 2H (wowsims.com)",
                content("warrior_fury_2h", ww.Fury2H, "Fury 2H (wowsims.com)", level, FURY_LIVE_KIT),
                FURY2H_LIVE[level]
            )
        end)
    end
    -- Central fix 18 (in game, level 30 beta: no Mortal Strike or Bloodthirst before 40): the leveling Sunder line
    -- fired at 5 stacks. Below 40, with ours driving on the secret client (target auras raise in combat), the first
    -- icon is never Sunder while the target's true 5 stacks have more than 15 s left (past any wait the queue shows)
    -- and the fifth is older than one tick (the cast's frame, before its success folds in).
    for _, case in ipairs({
        { "warrior_arms", ww, "Arms (wowsims.com)", ARMS_LIVE_KIT },
        { "warrior_fury", ww.Fury, "Fury (wowsims.com)", FURY_LIVE_KIT },
        { "warrior_fury_2h", ww.Fury2H, "Fury 2H (wowsims.com)", FURY_LIVE_KIT },
    }) do
        it(case[3] .. " stops Sunder Armor at 5 stacks at level 30", function()
            local L = loop.new(content(case[1], case[2], case[3], 30, case[4]))
            local H = L.us
            local id = H.Hekili.Class.auras.sunder_armor.id
            local at5, five, raised = {}, 0, 0
            loop.run(L, 1, {
                duration = 120,
                on = function(run, steps, t)
                    if H.ctl.auraError.target then
                        raised = raised
                            + (pcall(H.api.C_UnitAuras.GetAuraDataByIndex, "target", 1, "HARMFUL") and 0 or 1)
                    end
                    -- a killed target's stacks are no client's: the kill clears `target` (2026-10-22 kill capture)
                    local a = not run.W.killAt and run.us.target and run.us.target.auras[id]
                    local left = a and a.stacks == 5 and a.expires - t or 0
                    if left > 15 and left < 30 - loop.TICK then
                        five = five + 1
                        if steps[1].q.name[1] == "sunder_armor" then
                            at5[#at5 + 1] = ("%.1f"):format(t)
                        end
                    end
                end,
            }, { { H = H } })
            assert.is_true(raised > 0 and five > 0, raised .. " raised reads, " .. five .. " ticks at 5")
            assert.are.same({}, at5)
        end)
    end
    -- R30 (owner, 2026-11-05): every rank of an ability is that ability in the replay's comparison, whatever rank
    -- wowsims casts (its builds may remap Heroic Strike 25286 -> 11567 and Battle Shout 25289 -> 11551: an era choice,
    -- not ours; no spell-id remap). The rank lists are the Forever DB2's (wowdb 70707 `spell <name>`, the WARRIOR rows;
    -- Execute's 20647 is its triggered damage spell, learned at no level, so not a rank).
    local RANKS = {
        battle_shout = { 6673, 5242, 6192, 11549, 11550, 11551, 25289 },
        bloodthirst = { 23881, 23892, 23893, 23894 },
        charge = { 100, 6178, 11578 },
        cleave = { 845, 7369, 11608, 11609, 20569 },
        demoralizing_shout = { 1160, 6190, 11554, 11555, 11556 },
        execute = { 5308, 20658, 20660, 20661, 20662 },
        hamstring = { 1715, 7372, 7373 },
        heroic_strike = HEROIC_STRIKE_RANKS,
        intercept = { 20252, 20616, 20617 },
        mocking_blow = { 694, 7400, 7402, 20559, 20560 },
        mortal_strike = { 12294, 21551, 21552, 21553 },
        overpower = { 7384, 7887, 11584, 11585 },
        pummel = { 6552, 6554 },
        rend = { 772, 6546, 6547, 6548, 11572, 11573, 11574 },
        revenge = { 6572, 6574, 7379, 11600, 11601, 25288 },
        shield_bash = { 72, 1671, 1672 },
        shield_slam = { 23922, 23923, 23924, 23925 },
        slam = { 1240193, 1464, 8820, 11604, 11605 },
        sunder_armor = { 7386, 7405, 8380, 11596, 11597 },
        thunder_clap = { 6343, 8198, 8204, 8205, 11580, 11581 },
    }
    local HEAD = "# wowsims e5a9cd2a2dfc9e29e63fd6ec1fc7245ad4b44664 warrior_protection seed 1 180 s target 63\n"
    local CAST = "[%.2f] [Protection (#1)] Casting {SpellID: %d} (Cost = 0.000, Cast Time = 0s, GCD = 1.5s, "
        .. "Effective Time = 1.5s) APL: priority 1\n[%.2f] [Protection (#1)] Completed cast {SpellID: %d}\n"
    it("scores every rank of a Warrior ability as that ability (R30)", function()
        local C = content("warrior_protection", ww.Protection, "Protection (wowsims.com)", 60, PROT)
        local L = loop.new(C)
        local keys, want, text = {}, {}, { HEAD }
        for key in pairs(RANKS) do
            keys[#keys + 1] = key
        end
        table.sort(keys)
        for _, key in ipairs(keys) do
            for _, id in ipairs(RANKS[key]) do
                local t = 2 * #want
                text[#text + 1] = CAST:format(t, id, t, id)
                want[#want + 1] = key .. " " .. id
            end
        end
        local R = replay.new(table.concat(text), L.oracle, ws.replayOptions(C, "warrior_protection", PROT_REPLAY))
        local got = {}
        for i, d in ipairs(R.decisions) do
            got[i] = d.key .. " " .. want[i]:match("%d+$")
        end
        assert.are.same(want, got)
    end)
    -- and the feed: the Fury log with the book's top ranks (11567 -> 25286, 11551 -> 25289 in every line: the log casts
    -- the trainer ranks since a4bb3482df, 163727b08) gives the same decisions, keyed the same; the replay knobs list
    -- every rank (hideQueue: the Heroic Strike queue aura)
    it("replays the Fury log the same with the other ranks (R30)", function()
        local C = content("warrior_fury", ww.Fury, "Fury (wowsims.com)", 60, FURY)
        local L = loop.new(C)
        local o = ws.replayOptions(C, "warrior_fury", FURY_REPLAY)
        local text = ws.log("warrior_fury")
        local low = text:gsub("SpellID: 11567([,}])", "SpellID: 25286%1")
            :gsub("SpellID: 11551([,}])", "SpellID: 25289%1")
        assert.are_not.equal(text, low)
        local a, b = replay.new(text, L.oracle, o), replay.new(low, L.oracle, o)
        local function keys(R)
            local out = {}
            for i, d in ipairs(R.decisions) do
                out[i] = ("%.3f %s"):format(d.t, d.key)
            end
            return out
        end
        assert.are.same(keys(a), keys(b))
        assert.is_true(#a.decisions > 40)
    end)
    -- SB-11601's re-pin guard: Shield Block's line reads the Revenge window under an ID the sim never registers (11601;
    -- the window's aura is 5302), so the pack drops that term. Red = upstream repaired one side: regenerate; an APL
    -- naming 5302 resolves to buff.revenge_usable by the kit's own aura ID, while 11601 or 25288 registered by the sim
    -- needs the recipe's `auras = { [id] = "revenge_usable" }` again. Then re-read Shield Block's timing rows and floors.
    it("Protection's Shield Block reads the Revenge window under an ID wowsims never registers", function()
        local f = assert(io.open(ws.DIR .. "warrior_protection.json", "rb"))
        local request, read = f:read("*a"), {}
        f:close()
        for id in request:gmatch('"auraId"%s*:%s*{%s*"spellId"%s*:%s*(%d+)') do
            if id == "5302" or id == "11601" or id == "25288" then
                read[#read + 1] = id
            end
        end
        assert.are.same({ "11601" }, read, "the window's IDs the APL reads")
        local log = ws.log("warrior_protection")
        assert.is_truthy(log:find("Aura gained: {SpellID: 5302}", 1, true), "the window's own aura, 5302")
        for _, id in ipairs({ 11601, 25288 }) do
            assert.is_nil(
                log:find(("Aura gained: {SpellID: %d}"):format(id), 1, true),
                id .. " is an aura in the sim now"
            )
        end
        -- and what that does: Shield Block is cast below the line's 40 rage with the window up (in log order)
        local up, low = false, 0
        for line in log:gmatch("[^\n]+") do
            if line:find("Aura gained: {SpellID: 5302}", 1, true) then
                up = true
            elseif line:find("Aura faded: {SpellID: 5302}", 1, true) then
                up = false
            end
            local rage = line:match("rage from {SpellID: 2565} %(([%d%.]+) %-%->")
            if up and rage and tonumber(rage) < 40 then
                low = low + 1
            end
        end
        assert.is_true(low > 0, "no Shield Block under 40 rage with 5302 up")
    end)
    it("Protection (wowsims.com) follows wowsims's casts", function()
        -- carries L2343 (FLOORS 1.2.0: OPEN in the ledger; replay weapon range, REPLAY 92ca06cb4 reads the log's
        -- main-hand range only for single-wield logs with >= 10 plain hits, else the content range; off hand L2394)
        ws.gate(
            "Protection (wowsims.com)",
            content("warrior_protection", ww.Protection, "Protection (wowsims.com)", 60, PROT),
            "warrior_protection",
            -- measured 0.904 (94); 0.979 once the replay ends a cooldown at its log timestamp (ready-time ruling), held with
            -- partial blocks replayed as BLOCK_REDUCED wounds (gap AH); 0.97 -> 0.93 (0.938, 91 of 97, after gap AS's
            -- Rend give-back): W2's fight exposes exact-1.5 s Shield Slam ties (sim artifact; reverting upstream #755
            -- alone gives 0.989); 0.93 -> 0.98 (0.9898, 97 of 98) re-pin e2842f0a78 (Task 14): the new talents
            -- (presets.ts ProtectionTalents) and gear; the Revenge window's id 5302 mapped (recipe `auras`); the one
            -- miss is shatter_curse -> shield_slam (45.03: the Orc racial at <= 50% health; the replay does not replay our
            -- health, the old class)
            -- Re-pin 4b0030a44b/e5a9cd2a2d (R6): 0.92 (92 of 100; measured 0.920) from 0.98: the new rotation (Revenge reorder, Retaliation
            -- precombat) leaves Shield Slam ties at the cooldown's edge (sunder_armor -> shield_slam x2, rend -> shield_slam),
            -- shatter_curse -> revenge (our health is not replayed: the old class), shield_slam -> thunder_clap 5.50
            -- Re-pin e5a9cd2a2d -> e4ef929e54 (0.9 warrior lane, R6): 0.91 (91 of 99; measured 0.919) from 0.92: wowsims's
            -- pre-raid Protection gear (14 slots) and healing 770 (L1154(4)) re-time the fight; every miss is an old class:
            -- Shield Slam at its cooldown edge (shield_slam -> thunder_clap 3.03, rend -> shield_slam 60.12), a cast 0.08-0.09 s
            -- after a hit taken's or a block's rage, before its row reaches the belief (shield_slam -> sunder_armor 16.03,
            -- -> demoralizing_shout 42.43, revenge -> sunder_armor 78.42; the old log had 2 of its 11 such casts),
            -- shatter_curse -> revenge 6.43 (health not replayed), rend -> battle_shout 166.92 (the pack's remains <= 10 vs
            -- wowsims recasting after the fade), sunder_armor -> battle_shout 179.19 (the log's fight-end fade at 180.00)
            -- Re-pin e4ef929e54 -> ab0f00e4fc (R6): 0.91 kept (90 of 98; measured 0.918): the new log (wowsims's rage rules
            -- #1069/#1099, Heroic Strike 45 -> 39) re-times the fight; the old kit reads the same 0.918. Misses, the old
            -- classes: Shield Slam at its cooldown edge (shield_slam -> thunder_clap 3.03, shield_wall -> shield_slam 54.54,
            -- sunder_armor -> shield_slam 66.34, shield_slam -> revenge 133.62), shield_slam -> demoralizing_shout 78.34,
            -- shatter_curse -> revenge 95.14 (health not replayed), rend -> battle_shout 167.62 and sunder_armor ->
            -- battle_shout 174.42 (the fight-end fades)
            -- Re-pin ab0f00e4fc -> a4bb3482df (RP-WAR, R6): 0.91 -> 0.97 (103 of 106; measured 0.972): the new log
            -- (Pre-BiS Balanced gear, the trainer ranks: Revenge 11601's window read through `auras`) and pack (the
            -- execute group, Sunder Armor after Thunder Clap and as the filler); misses rend -> shield_slam,
            -- sunder_armor -> battle_shout, sunder_armor -> shield_slam (one each)
            -- 0.97 -> 0.96 (hs-forecast@9e7f86749, L2199; Fable 1.0.2 review ruling A): measured 0.962 (102 of 106), one
            -- new miss shield_slam -> revenge: the queued Heroic Strike is now paid at its swing, so the belief's floor
            -- (20.7 rage under the truth at the Shield Slam 103.74 cast, the old floor gap) no longer hides it; the
            -- honest side under the accuracy and range rules
            -- Re-pin a4bb3482df -> 09ff1b358c (WAR 1.1.0, L2234): 0.96 -> 0.90 (100 of 110; measured 0.909), old classes
            -- and one recorded oracle deviation, no helper/kit/translator defect: the new log (prebis_balanced enchant 1886, healing 985: seq diff
            -- 221) runs a strict 6 s Shield Slam cycle whose decisions land exactly 4.5 s after it, the exact-1.5 s tie
            -- above (sim artifact: wowsims reads remains 1.5 at its GCD end, our engine evaluates 0.27 ms later, past the
            -- `cooldown.shield_slam.remains>=1.5` edge; the 0.27 ms is the belief's 2^-10 s GCD grid, Families/Casts.lua
            -- quantise (WAR-B trace; a 2^-20 grid reads 0.945 and flips two other ties the other way: the log's 10 ms
            -- stamps cannot decide an exact tie); controller ruling L2234 keeps 0.90 on this cause, ledger L2262):
            -- rend -> shield_slam x2, sunder_armor -> shield_slam x3,
            -- -> revenge, -> demoralizing_shout (7, base 1); Battle Shout at <= 10 s vs wowsims's own <= 3 s recast gate
            -- (battle_shout.go ShoutExpirationThreshold, sim-internal, not in the APL nor a game rule: a recorded oracle
            -- deviation, L2274; rend / sunder_armor -> battle_shout, 1 -> 2 on the new log, 0.918 without the extra one);
            -- shield_slam -> revenge
            -- 160.33 (swing rage 0.01 s before the decision, the old class)
            -- Re-pin 09ff1b358c -> 4348258107 (WAR 1.2.0, L2339): measured 0.951 (98 of 103), floor kept (the new log;
            -- upstream's larger boss swing, about +11%); top misses sunder_armor -> battle_shout 2, shield_slam ->
            -- thunder_clap 1, sunder_armor -> shield_slam 1
            -- Re-pin 4348258107 -> d4c2819d1c (PROT-REPIN-121, the new Balanced talents re-time the fight; pack unchanged):
            -- measured 0.950 (95 of 100), floor kept. Misses: shield_slam / sunder_armor -> revenge 69.10, 100.30, 160.30
            -- (a boss swing's block 0.08 s before wowsims's cast pays +25-27 rage the belief has not read: ours waits for
            -- Revenge's cooldown, the cost class of the ready-time rows); sunder_armor / rend -> battle_shout 174.80, 179.30
            -- (the log's fight-end fade at 180.00, the old class)
            0.90,
            PROT_REPLAY
        )
    end)
    -- the pack's own worst idle by level over seeds 1-20, 120 s (gap CK, 2026-10-31; was 5.4 at 60 and 40 from one
    -- seed): L60 median 11.8 worst 17.2, L40 11.8 / 19.0; L10 7.8 / 10.4 in those 120 s fights while this check's own
    -- fight reads 5.6, so 10 keeps the 6 s floor. The world pays rage for our white swings only (wowsims's Protection log earns 55% of its rage
    -- from damage taken, 20% from white swings) and raises no block for Shield Block (no `us.taking`), so the character
    -- pools at 7-10 rage through runs of avoided swings while the APL waits on Shield Slam (Rend and Sunder gated on its
    -- cooldown). 5.4 was measured while Revenge's window never reached the client (review C1), which held the APL in
    -- the Shield Block fishing branch. A world fix (gap CK) tightens these again. Re-pin e2842f0a78 (lane 14, the new
    -- talents; the pack's lines unchanged): this check's fight 6.0 / 17.2 / 17.2 (was 6.0 / 10.2 / 14.6), L60 at its
    -- limit; re-traced (95-112 s): rage 0.9-9.1, Rend, Shield Block and Sunder waiting on rage: rage-starved, gap CK's
    -- cause. The seeds 1-20 sweep behind 19.0 / 17.2 predates the new export (not re-run)
    -- L40 19.0 -> 21.8, L60 17.2 -> 21.8 (CN8 D2; this check's fight, seed 1): the same rage-starved stretch (95-116.6 s,
    -- rage 4-7, Shield Block and Sunder waiting on rage, only Shield Wall usable), 4.6 s longer on the re-timed fight
    -- 0.7 warrior lane (R6): CN8's steady-icons limits 21.8 at L40/L60 kept; this check's fight measures 10.2 / 14.6 at the new pin; the
    -- seeds 1-20 stretch the cause names is rage-starved (gap CK: rage 0.9-9, only Shield Wall usable), not re-swept here
    -- Release fix (batch review B S5): 21.8 -> 10.2 (L40) / 14.6 (L60), the worst idle this check measures (seed 1) at the new pin; the older
    -- 21.8 was the re-timed fight under CN8 D2 and no longer happens, so the limit follows the measurement (a larger idle fails)
    -- 0.8.5 accuracy-timing (controller L1077): L10 6.0 -> 10.4 (49.6-60.0 s), L40 10.2 -> 21.8 and L60 14.6 -> 21.8
    -- (90.6-112.6 s), rage-starved (R41): truth 1-9 rage, only the racial defensive (Shatter Curse), Shield Wall or the
    -- Shield Bash interrupt usable (L10's last two ticks Rend, not a Protection line). The fights are re-timed by the
    -- loop world's Bloodrage paid by talent rank (dc913a80e: 12.5 + 1.25 a tick at Improved Bloodrage 1, as the class
    -- file and wowsims pay; it was a flat 10 + 1)
    local PROT_LIVE = { [10] = 10.4, [40] = 21.8, [60] = 21.8 }
    for _, level in ipairs({ 10, 40, 60 }) do
        it("Protection (wowsims.com) stays live at level " .. level, function()
            ws.live(
                "Protection (wowsims.com)",
                content("warrior_protection", ww.Protection, "Protection (wowsims.com)", level, { kit = PROT_KIT }),
                PROT_LIVE[level]
            )
        end)
    end
end)
