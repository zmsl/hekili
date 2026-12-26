-- tools/wowsims/specs/warrior_protection.lua (wowsims packs plan, Task 6): Protection (wowsims.com)'s wowsims/forever
-- request and translation. Values from wowsims/forever (MIT, https://github.com/wowsims/forever)
-- ui/specs/warrior/protection/presets.ts (ProtectionTalents :32, DefaultOptions :93-102, OtherDefaults :127-142) and spec.ts
-- (default gear: Pre-BiS Balanced, prebis_balanced.gear.json, spec.ts:87 at a4bb3482df) at the pin.
-- Disagreements (P7; floor 0.90): decisions on-GCD 0.904 (94) top [shield_slam -> demoralizing_shout 3; shield_slam ->
-- sunder_armor 3; rend -> shield_slam 1], on the tanked export (central fix 13: the target swings at us, 76 swings;
-- the incoming healing model; Revenge's window then read through the aura-only map). Each disagreement once, wowsims ->
-- ours, at the log's time:
-- 1. shield_slam -> sunder_armor / demoralizing_shout / battle_shout (13.53, 19.53, 81.15, 123.15, 165.17, 171.17):
--    wowsims casts Shield Slam the instant its cooldown ends; the decision runs just before, while the client still
--    answers "on cooldown", so the belief pushes the ready time a probe (0.5 s, VirtualState CD_PROBE) out and a filler
--    ready now wins: replay limit (the decision instant at a cooldown's end).
-- 2. shatter_curse -> shield_slam (30.38): the Orc racial at 50% health; the replay does not replay our health, so
--    health.pct reads full: replay limit.
-- 3. rend -> shield_slam (85.65): Rend's condition needs cooldown.shield_slam.remains>=1.5; Shield Slam was cast at
--    81.15 on a 6 s cooldown, so wowsims reads exactly 1.5 and ours reads an ulp under it (the engine's clock sums):
--    replay limit (an exact tie at the GCD's length).
-- Worked: shield_slam -> thunder_clap (18 at 0.585): the state read a `shared = "target"` aura from the player's
-- debuffs, so Thunder Clap's debuff always read down (central GAP AJ fixed the read; the kit shares it on the target); the kit's talent costs (Focused Rage 1 a rank, on the shouts too) priced as wowsims logs them.
-- The replay does not replay the target's swings (replay limit: rage from damage taken reaches the belief only
-- through the truth's after-values); Revenge's window (25288, 5302 since e2842f0a78) is a hidden aura in the replay knobs.
-- Precombat calls no list (fix 16 does not reach this pack). Automatic cooldowns (rule 13): none in the log.
-- Re-pin 4b0030a44b (0.7 warrior lane): talents 05-05050005-150531120300001351 (presets.ts:32, the owner's #841 build), the APL's
-- precombat Bloodrage, Battle Shout, Battle Stance, Retaliation and Defensive Stance (Retaliation sits under the Cooldowns
-- toggle and needs Battle Stance), Heroic Strike at 20 rage, Revenge moved up, Reckless Swings (no talent in this build:
-- the line is never usable). Revenge's window is read by 25288 again (mapped by `auras` then; SB-11601 below).
-- Re-pin e2842f0a78 (Task 14): talents from presets.ts:32 ProtectionTalents (35301003002-03-050530120301011351),
-- hasBsT2 false (DefaultOptions; battle_shout.go:30-36: +30 attack power only), the APL's 5 changed lines (Revenge's
-- window read as 5302 in Bloodrage's condition, mapped by `auras` then; "Battle Shout: No Raid Buff" folds to true solo),
-- prebis gear (5 slots; main hand 2.35 s as before). Omitted 23 -> 23 (+1 `dropped the unresolved aura 5302` until
-- the `auras` entry, then gone); the pack's lines are unchanged. No untagged GCD-0 kit cast in the log (melee OtherID
-- 3; Deep Wound 412609, unmapped, not fed). The R29 audit's stale request (it lacked the APL's new variable) is
-- re-exported. Kit and world regen not refreshed (rage from wowsims's own numbers, the
-- 11-02 catch-up ruling).
-- Disagreements (P7; floor 0.93 -> 0.98, decisions on-GCD 0.990 (97 of 98), n 98): shatter_curse -> shield_slam 45.03 (the Orc
-- racial at <= 50% health; the replay does not replay our health: the old class). Nothing else disagrees.
-- Owner L1805 (translator rule 23, replacing L1462's omission): the five lines reading the player's health (Last Stand
-- <= 40%, Shield Wall <= 35%, Stoneform and Shatter Curse <= 50%, Healthstone <= 30%) read the hidden-value band under
-- `health.known`. The 45.03 disagreement stays (the replay does not replay our health: the guard reads false).
-- Thunder Clap's and Demoralizing Shout's `debuff.X.remains<=6` are wowsims's own refresh lines, kept as wowsims has
-- them (R47, owner 2026-11-05: a refresh in the debuff's last 6 s is a maintenance need, not a filler).
-- Measured after 5049ede22 (the replay's GCD end): 0.990 (98); ready-time real 3, all early (wowsims's queued Shield
-- Block holds the GCD; wowsims.lua M.READY); live 6.0 / 17.2 / 17.2 (was 10.2 / 14.6 at L40 / L60; rage-starved, gap
-- CK; L60 at its limit; the seeds 1-20 sweep behind the limits predates this export).
-- Re-pin ab0f00e4fc -> a4bb3482df (RP-WAR; recipe patch warrior_protection.patch): gear prebis_balanced; the APL
-- casts the trainer ranks (Revenge 11601, Heroic Strike 11567), Sunder Armor after Thunder Clap and as the filler
-- (41db2c3fa6 / 69b290bbf4), and a new `execute` group behind two hidden ON/OFF switches (Execute Swap, Recklessness:
-- settings off). Floors: tests/Forever/wowsims_warrior_spec.lua.
-- Re-pin 09ff1b358c -> 4348258107 (WAR 1.2.0, L2304, L2339): talents, gear and healing 770 kept (upstream's Dense
-- Weightstone, healing model and Onyxia preset are presets this request does not read; Iron Will 5 -> 3 ranks is a
-- talent the build does not take); the autocastOtherCooldowns row is shown (its `hide` dropped): `use_items`, the
-- worn on-use items (rule 13); upstream's larger boss swing (5e2eadd504, about +11%) is accepted (L2339 Q2).
-- Re-pin 4348258107 -> d4c2819d1c (1.2.1 PROT-REPIN-121; owner 1.2.0 tag decision A): talents 05-05050005-150531120300001351
-- -> 04-05050005-050530120301021351, upstream's new Balanced preset (presets.ts BalancedTalents, 2ba0ebcd65: Deflection
-- 5 -> 4, Improved Bloodrage and Improved Thunder Clap out, Vanguard 1 and Improved Shield Wall 2 in), the talents of
-- its "Pre-BiS - Balanced" build, which still wears prebis_balanced. Kept: that gear, healing 770 and the 2601 target
-- (upstream's new defaults, BiS Balanced gear, BiS consumables and the Umbrinoth encounter, are presets this request does
-- not read; the test world's armor, block and swing come from this gear). The APL did not change and the pack's lines
-- are unchanged; at d4c2819d1c the old talents give a log identical to 4348258107's, so the log moves by the talents only.
-- Re-pin d4c2819d1c -> f93a490633 (1.3.5 REPIN-135-WARRIOR): flip only; request and log identical below the header.
return {
    class = "WARRIOR",
    pack = "Protection (wowsims.com)",
    spec = "protection",
    name = "Protection",
    talentTree = "warrior",
    apl = "ui/specs/warrior/protection/apls/default.apl.json",
    player = {
        race = "RaceOrc",
        class = "ClassWarrior",
        gear = "ui/specs/warrior/protection/gear_sets/prebis_balanced.gear.json",
        talentsString = "04-05050005-050530120301021351",
        specKey = "protectionWarrior",
        options = {
            classOptions = {
                queueDelay = 250,
                startingRage = 0,
                useBattleShout = true,
                defaultStance = "WarriorStanceDefensive",
                hasBsT2 = false,
                stanceSnapshot = true,
            },
        },
        profession1 = "Engineering",
        profession2 = "Blacksmithing",
        reactionTimeMs = 100, -- apply_defaults.ts: `other.reactionTime || 100` (OtherDefaults sets none)
        distanceFromTarget = 0,
    },
    -- player-facing lines of the in-game description (the user's audit rulings, 2026-10-21)
    notes = {
        "Cooldowns toggle hides: Retaliation, Death Wish, Recklessness (also behind its pack setting, off by default), Sweeping Strikes and the racials (Blood Fury, Berserking, Eureka, Elune's Light).",
        "Last Stand, Shield Wall, Stoneform, Shatter Curse, Healthstone and Healing Potion wait for low health. They show only while Hekili can read your health in combat; when it cannot, use them by hand.",
        "Demoralizing Shout is off unless you turn on Maintain Demoralizing Shout. To keep it (when on) and Thunder Clap for bosses, tick Boss Encounter Only on those abilities, or put them under the Custom 1 toggle.",
        "Rend is used on every target, boss or not.",
    },
    -- a tank: the raid's tank (the target swings at it) and presets.ts:130-147's healing model (apply_defaults.ts:108-122);
    -- hps 770 at e4ef929e54 (abc0b19e9c: 2.4 x the Pre-BiS gear's 321 damage taken a second; was 815; owner L1154 (4))
    tank = true,
    healingModel = {
        hps = 770,
        cadenceSeconds = 0.3,
        cadenceVariation = 0.64,
        absorbFrac = 0.015,
        burstWindow = 6,
        inspirationUptime = 0.25,
    },
    -- Shield Block's line reads the Revenge window as Revenge's own ID (11601), but the sim registers it only as 5302
    -- (sim/warrior/revenge.go:23-27), so wowsims drops that term and casts Shield Block with the window up: so do we
    -- (SB-11601, L2206). wowsims_warrior_spec's re-pin guard goes red when upstream repairs it. An APL naming 5302 then
    -- needs nothing here (the kit's revenge_usable has that ID); 11601 or 25288 registered needs { [id] = "revenge_usable" }
    auras = { [11601] = false },
    -- the default list's `execute` group (isExecutePhase 20%) at a4bb3482df, as Arms and Fury read it
    executePhase = "execute_phase",
    exclusive = { [11556] = true }, -- Demoralizing Shout bids in wowsims's "Demoralizing" category (an exclusive effect)
    -- Sweeping Strikes's effect id (wowdb; the kit's ability is 12292). TRK-3: "CD: Offensive Trinkets" casts the
    -- Adaptive Combat Assistant (272437, the Pre-BiS Balanced gear's, cast at 0.00 in the a4bb3482df log) and
    -- Defender's Grip Stabilizer (272440), wowsims's Survival kind (Defensives), as offensive cooldowns: their Cooldowns
    -- keys (Hekili_Shared Items.lua OFFENSIVE_TOO)
    map = {
        [12723] = "sweeping_strikes",
        ["item:272437"] = "adaptive_combat_assistant_offensive",
        ["item:272440"] = "defenders_grip_stabilizer_offensive",
    },
    -- the user's tiers (2026-10-21): Revenge 1 (its reactive window); Heroic Strike and Cleave always 2 (the owner's
    -- ruling, 2026-10-22); Victory Rush 1 on its extra line; Shield Slam, Bloodthirst, Mortal Strike and Sunder Armor rotational (untiered)
    focus = { revenge = 1, heroic_strike = 2, cleave = 2 },
    -- Rule 15: the raid debuff, a setting off in game and on in the harness (the user's ruling, 2026-10-21); Thunder
    -- Clap stays always on here, as wowsims has it (the user's ruling: not a Protection option)
    maintenance = { demoralizing_shout = "maintain_demoralizing_shout" },
    leveling = {},
    -- extra (content outside wowsims's model): Victory Rush; wowsims never goes mob to mob, so its kill window never
    -- opens there. The user's ruling (2026-10-21): "just above bloodthirst (since it's a mini bloodthirst)". The bare
    -- line: the kit's usable already refuses it outside Victorious.
    -- TRK-3: the trinket line the 272437 map gave before (owner L2035 Q2, 12-05: shipped packs use use_items), so any
    -- other worn offensive on-use item is still offered, right after the offensive trinkets' call
    extra = {
        { before = "bloodthirst", line = "victory_rush,focus=1" },
        { before = "last_stand", line = "use_items,use_off_gcd=1" },
    },
}
