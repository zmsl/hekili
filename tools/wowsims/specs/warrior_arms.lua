-- tools/wowsims/specs/warrior_arms.lua (wowsims packs plan, Task 5): Arms (wowsims.com)'s wowsims/forever request and
-- translation. Values from wowsims/forever (MIT, https://github.com/wowsims/forever) ui/specs/warrior/dps/presets.ts
-- (ArmsTalents :102, DefaultOptions :143-152, OtherDefaults :169-175) at the pin; gear p1_arms (the spike's, a level
-- 60 set; the presets' default is the Fury build).
-- Re-pin 4b0030a44b (0.7 warrior lane): talents 30303213132215201-55050000002-2 (presets.ts:104; Bloodthrill 2 ranks, Improved
-- Tactical Mastery 3), the APL's Slam through execute, Whirlwind and the Berserker Stance weave from 2 targets (Battle
-- Stance below, waiting for Whirlwind), Slam cooldown 15 s and Improved Slam -2.5 s a rank (10 s at 2/2). The build has no
-- Improved Berserker Rage, so the ruled pre-pull gate below stays.
-- Re-pin e2842f0a78 (lane 14): hasBsT2 false (the pin's DefaultOptions; +30 AP only). Replay assumption (R42): the
-- replay world answers `fight_remains` from the log's known length (the game reads 3600, gap AN), so the translated
-- multipleCdUsages lines (Death Wish, Recklessness, the racials) follow wowsims's 180 s fight there and fire on
-- cooldown in game. Floor 0.91, on-GCD 0.917 (72; base 0.943) after the spellGcdHastedDuration fix (Slam's
-- `action.mortal_strike.gcd` read; 0.875 before) and the replay's GCD fix (a late-line GCD end cleared the client's
-- flag; the belief learned a 1.3 s GCD at 78.85). Disagreements, wowsims -> ours:
-- 1. berserker_rage -> battle_shout (-4.50): the ruled pre-pull gate (below).
-- 2. overpower -> execute (155.85): wowsims casts Overpower on a white swing's rage logged at the same instant (3.0 ->
--    20.1); the replay lands the swing one landing lag later and Overpower's window line reads the client's usability
--    now (short at 3.0), so ours shows Execute: replay limit (landing lag; item 2 below).
-- 3. execute -> sunder_armor (159.65): Sunder's five stacks fade on the cast's own timestamp, logged after the cast;
--    wowsims decides before the fade, ours sees the fade due: a same-instant tie.
-- Since the user's Berserker Rage ruling (2026-10-21; recipe `requires`): floor 0.89, on-GCD 0.896 (67): the build has no
-- Improved Berserker Rage, so the pre-pull Berserker Rage wowsims casts at -4.5 is gated off (berserker_rage ->
-- battle_shout at -4.50, a ruled deviation). Before it:
-- Disagreements (P7; floor 0.91, final): decisions on-GCD 0.910 (67) top [execute -> overpower 1; execute ->
-- sunder_armor 1; mortal_strike -> slam 1] after central fixes 7 (outcome belief), 13 and 16 (0.866 before them,
-- 0.836 before fix 6), with Improved Slam (12862) and Anger Management's 1.5 rage per 5 s (12296, DB2 aura 85)
-- modelled in the kit and the replay character at the build's 3.8 s Arcanite Reaper. Each disagreement once, wowsims
-- -> ours, at the log's time:
-- 1. execute -> overpower (165.08) and slam -> mortal_strike (64.08): wowsims casts 0.08 s after a tick crosses the
--    15 the cast costs (Anger Management 13.5 -> 15.0 at 165.00; Bloodrage 13.8 -> 15.3 at 64.00); the client answers
--    usability 0.1 s after a gain, so at the cast its last answer is still "short" (believed hi 14.99, the sim's
--    floor(lo) 14): replay limit (the usability answer's delay). At 64.08 the belief is also 1.3 short because
--    Improved Bloodrage 2/2's +50% on the periodic ticks (wowsims logs 1.5 a second) cannot be modelled: the belief's
--    aura regen entries take a fixed number, not a talent-rank-scaled one (shared gap, lane report); with 1.5 forced in
--    a scratch run the belief reads 14.99 there and agreement stays 0.910.
-- 2. execute -> sunder_armor (171.08), mortal_strike -> slam (110.28), spearing_strike -> sunder_armor (34.28): wowsims
--    casts on a white swing's rage logged at the same instant; the replay lands the swing one landing lag later (fix
--    6's M.LAND, as the client hears it): replay limit (landing lag).
-- 3. overpower -> sunder_armor (79.98): Bloodthrill's proc (1289682) opens the hidden window 0.09 s before the cast,
--    seen only by usability: replay limit (the 0.2 s tick).
-- Fixed since the provisional floor: sunder_armor -> rend (7.58, a dodged Sunder counted as a stack) and rend -> slam
-- (78.08, a missed Rend kept up) by fix 7's undo of an avoided cast's target auras; sunder_armor -> overpower (177.88)
-- no longer disagrees. Fix 6 cleared 45.68, 60.88 and 102.68 (the belief's rage at a same-instant swing, gap B).
-- Pre-pull: Berserker Rage at -4.5 and Battle Shout at -3 are on-GCD decisions and agree; Battle Stance,
-- Bloodrage, Charge and Blood Fury are off the GCD (not scored).
-- Automatic cooldowns (rule 13): cd_trinkets's two castAllStatBuffCooldowns entries cast nothing in the log (no
-- stat-buff cooldown in this gear): no lines; GAP 14 (autocastOtherCooldowns) costs Arms nothing (none in its APL).
-- Not a deviation: Blood Fury's cooldown is the DB2's 120 s; wowsims holds it to 180 s (queued at 3m), so from 120 s
-- our off-GCD icon shows it while wowsims waits (off the GCD: not scored).
-- Re-pin ab0f00e4fc -> a4bb3482df (RP-WAR): gear prebis_arms (upstream PreBiSArmsGear; p1_arms is no preset there),
-- talents unchanged (ArmsTalents). The list's Stance Dance ON/OFF group is shown (default on; Warrior.lua's
-- registration follows) and its non-dance branches fold into shared lines; Berserker Stance -> Recklessness is a
-- strict sequence; Reckless Swings before the pull and at `mainhand_remains<=1&rage<50`. The log fights from Battle
-- Stance (one swap, -4.00) and shows Weaponmaster's (1290261) extra swings. Floors: tests/Forever/wowsims_warrior_spec.lua.
-- Re-pin 09ff1b358c -> 3d2959e686 (ARMS-111, L2300; M.NEXT_PIN): talents 30303213132215201-05050005012-1 (presets.ts:104,
-- a62ff5a933: Enrage 5/5 for Booming Voice, Reckless Swings for one Improved Bloodrage point). Upstream's list (b34c3eb656,
-- fdb8fec483, 51f6bedabb, c965279aeb, 3d2959e686, b484c3d74b): Slam with Improved Slam ahead of Mortal Strike outside
-- execute, Execute right under Mortal Strike, the swing-timed Slam without Improved Slam, Heroic Strike from 80 rage with
-- no Improved Slam check, the Berserker Stance swap for Whirlwind at 4+ targets or 25-40 rage, the rage potion's second
-- row (2+ targets; omitted like the first) and Autocast Other Cooldowns last. Hotfix 115073 (wowsims 9043860dad), in the
-- kit: Spearing Strike free, 15 rage at the cast (kept when avoided) and a 15 s cooldown.
-- Re-pin 3d2959e686 -> 4348258107 (1.2.0 RP0-120, owner L2339): flip only. Recipe files and request unchanged; the log
-- differs in two pre-cast failure lines' text (upstream b0fff51980 drops ", curTime = ..." from "still on cooldown";
-- no reader parses the line), so no replay row or floor moves.
-- Re-pin 4348258107 -> d4c2819d1c (1.2.1 ARMS-REPIN-121, L2420): one value upstream, Cleave from 30 rage (was 40) with more
-- than one enemy (9713a3d7da): the cleave_rage setting's default. Talents, gear and options unchanged. The log's one target
-- never opens the row: old request, new request and the 4348258107 log are byte-identical below the header, so no replay row
-- or floor moves.
-- Re-pin d4c2819d1c -> f93a490633 (1.3.5 REPIN-135-WARRIOR): Slam with Improved Slam ahead of Mortal Strike through the
-- execute phase too (upstream f6334ef490), Reckless Swings 1.5 s before the pull (d6853e7743: its global cooldown is 1.5 s
-- since hotfix 115209 in the client's cache, 115255 in wowsims's store; in the kit). Spearing
-- Strike's double damage to mounted targets (ab403993dc) has no line. Talents, gear and options unchanged.
return {
    class = "WARRIOR",
    pack = "Arms (wowsims.com)",
    spec = "arms",
    sequences = true, -- rule 14: the strict sequences as strict_sequence lines (windows Phase 3 Part B, the Arms probe)
    name = "Arms",
    talentTree = "warrior",
    apl = "ui/specs/warrior/dps/apls/arms.apl.json",
    player = {
        race = "RaceOrc",
        class = "ClassWarrior",
        gear = "ui/specs/warrior/dps/gear_sets/prebis_arms.gear.json", -- upstream PreBiSArmsGear (warrior/dps/presets.ts:106, PreBiSArmsBuild)
        talentsString = "30303213132215201-05050005012-1",
        specKey = "dpsWarrior",
        options = {
            classOptions = {
                queueDelay = 250,
                startingRage = 50,
                useBattleShout = true,
                defaultStance = "WarriorStanceBerserker",
                hasBsT2 = false,
                stanceSnapshot = true,
            },
        },
        profession1 = "Engineering",
        profession2 = "Blacksmithing",
        reactionTimeMs = 100,
        distanceFromTarget = 25,
    },
    -- player-facing lines of the in-game description (the user's audit rulings, 2026-10-21)
    notes = {
        "Cooldowns toggle hides: Death Wish, Recklessness (also behind its pack setting, off by default), Sweeping Strikes and the racials (Blood Fury, Berserking, Eureka, Elune's Light).",
        "Stoneform, Shatter Curse, Healthstone and Healing Potion wait for low health. They show only while Hekili can read your health in combat; when it cannot, use them by hand.",
        "Rend is used on every target, boss or not.",
    },
    executePhase = "execute_phase",
    -- the user's ruling (2026-10-21): Berserker Rage only "if talented for the rage gain", precombat and in combat
    requires = { berserker_rage = "improved_berserker_rage" },
    map = { [12723] = "sweeping_strikes" }, -- Sweeping Strikes's effect id (wowdb); the kit's ability is 12292
    -- the user's tiers (2026-10-21): Rend's uptime and Overpower are focus; Mortal Strike, Slam and Execute rotational
    -- (untiered); Arms casts no Revenge. Heroic Strike and Cleave always 2, Victory Rush 1 on its extra line (the owner's
    -- ruling, 2026-10-22)
    focus = { overpower = 1, heroic_strike = 2, cleave = 2, rend = 2 },
    -- Rule 15: Thunder Clap, a setting off in game and on in the harness (the user's ruling, 2026-10-21); its only
    -- line is the leveling line below (the slow missing: a need, R41). Fury casts no Thunder Clap, so its recipe names
    -- none (rule 15 errors on a key with no cast line) and the setting is registered for Arms only.
    maintenance = { thunder_clap = "maintain_thunder_clap" },
    -- leveling: before Mortal Strike's talent (the brackets' L40 has 31 points, short of it) Arms has only cooldown
    -- strikes (Slam 15 s, Spearing Strike 15 s), Rend, Thunder Clap and five Sunders; the rest goes to the off-GCD Heroic
    -- Strike (a rage dump). Each line is a genuine need (R41): Heroic Strike spends rage, Thunder Clap puts its debuff
    -- back, Sunder Armor builds the stack (wowsims's own "Sunder Armor" group casts it below 5 stacks). The Hamstring
    -- filler that pressed the idle GCD is gone (R41: not a PvE rotation ability, no need); the idle that leaves is a
    -- measured per-bracket limit (tests/Forever/wowsims_warrior_spec.lua). Thunder Clap has no rage hold: wowsims's Arms
    -- list has no Thunder Clap line to take one from, and the harness (rule 15's setting on) never cast it
    -- (tests/Forever/maintenance_spec.lua); in game the setting is off and the line silent.
    leveling = {
        "heroic_strike,use_off_gcd=1,focus=2,if=!action.mortal_strike.known&rage.lo>=30",
        "thunder_clap,if=!action.mortal_strike.known&!debuff.thunder_clap.up",
        -- the Sunder Armor choice (rule 27) holds this one too: None never shows Sunder
        "sunder_armor,if=settings.sunder_armor!='none'&!action.mortal_strike.known&debuff.sunder_armor.stack<5",
    },
    -- extra (content outside wowsims's model): Victory Rush; wowsims never goes mob to mob, so its kill window never
    -- opens there. The user's ruling (2026-10-21): "just above bloodthirst (since it's a mini bloodthirst)". The bare
    -- line: the kit's usable already refuses it outside Victorious.
    -- Arms has no Bloodthirst: above its main strike, Mortal Strike (the owner's placement; the user may move it).
    extra = { { before = "mortal_strike", line = "victory_rush,focus=1" } },
}
