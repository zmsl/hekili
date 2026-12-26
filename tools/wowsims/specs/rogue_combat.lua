-- tools/wowsims/specs/rogue_combat.lua (wowsims packs plan, Task 8): Combat (wowsims.com)'s wowsims/forever request and
-- translation.
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever) ui/specs/rogue/dps/presets.ts:30-35
-- (TALENTS_COMBAT_SS, "Combat SS", the default), :163-165 (DefaultOptions), :241-243 (OtherDefaults) and
-- ui/features/settings/model/apply_defaults.ts:68,87-95 (the race, the professions and the reaction time the UI
-- defaults to: the class's first race, Engineering, 100 ms) at the pin. One APL for the three builds
-- (ui/specs/rogue/dps/apls/default.apl.json, "Direct APL"), played as the build plays it: the build is TypeSimple
-- (spec.ts:82) with presets.ts:57 DEFAULT_SIMPLE_ROTATION (:58 SIMPLE_ROTATION; useBackstab and useExposeArmor false), whose simpleRotation writes
-- those two variables over the raw APL (spec.ts:186-204); the recipe's `vars` does the same (ruling R29: the raw APL
-- has Use Backstab true since upstream 0dbe35317d, a Backstab rotation unlike the build). The talents and the build's `vars` pick the lines.
-- Translation: the APL's "Use X" variables are constants (inlined and folded, rule 1); omitted (rule 2): Maintain
-- Expose (its call folds to never: "Use Expose Armor" false; its strictSequence, RL3, never reached), autocastOtherCooldowns (#7: rule
-- 13 finds no "Major cooldown used" in the log, so no line), the potion; the pin's APL no longer reads Thousand Cuts's buff (1310723), and the pack has neither it nor the talent. Known deviations (Forever API): remainingTime reads 3600 (time
-- to die unknown), so the "Fight About to End" terms never fire; energy is secret in combat, so an unannounced energize
-- (Rogue Armor Energize 27788, +20) is invisible to the belief until the next read.
-- At the old pin d33930d0, disagreements worked (P7; decisions on-GCD 0.944, n 71): sinister_strike -> slice_and_dice 2 (replay limit: Slice and
-- Dice's last 0.4 s at the 75-energy cap threshold, the energize above lowering our forecast; one at the fight's last
-- second); adrenaline_rush -> sinister_strike 1 (the #10 Blood Fury -> Adrenaline Rush strictSequence: wowsims's
-- opener Adrenaline Rush at 64 energy, which the APL's own Adrenaline Rush line (energy <= 50) never allows; gone since
-- central fix 13 translates it (rule 14), 0.958: Adrenaline Rush follows `prev.1.blood_fury` and keeps the sequence's
-- Slice and Dice and readiness terms, not Blood Fury's own readiness, false once it is cast); garrote -> sinister_strike 1 (replay limit: the harness's IsStealthed always answers false, so
-- the Vanish wowsims pressed is invisible; checkpoint).
-- Re-pin e2842f0a78 (Task 13): omitted 7 -> 9 (the Energy Pooling Checks waitUntil and its group, Gnome-gated: see
-- rogue_assassination.lua; Gnome A/B 1.000 (68)). Rogue Armor Energize 27788 in the log 6 times (old 2). No untagged
-- GCD-0 kit cast in the log (Hack and Slash's extra swings are OtherID 3 melee).
-- Disagreements (P7; floor 0.95 -> 0.97, decisions on-GCD 0.973, n 73): sinister_strike -> slice_and_dice 13.86
-- (Slice and Dice 0.19 s from its end, the old header's class); eviscerate -> sinister_strike 176.62 (the fight's last
-- 6 s, gap AN). Regen/pool not refreshed (as Assassination).
-- Re-pin e5a9cd2a2d -> e4ef929e54 (0.9): two APL lines change (Eviscerate: no 4-point Slice and Dice branch, waits for Rupture >= 3 s
-- under Serrated Blades; Hemorrhage: + energy >= 75), four gear slots (the gear wears the Darkmantle reissue pieces; see the ab0f00e4fc note before `return`),
-- Poised's attribute word; no recipe key changes. Strict sequences (prev.1 chains) as before: no rule 14 in this build.
-- For this build only the dropped 4-point branch acts (no Serrated Blades, no Hemorrhage): Eviscerate 10 at 4 points + 2 at 5 -> all
-- at 5 in the log.
-- Re-pin e4ef929e54 -> ab0f00e4fc (wowsims #1067 gear sets, #1086 PPM sweep): the build's gear (muti / sinister / hemo) wears four Darkmantle
-- reissue pieces again, so the 4-piece Rogue Armor Energize (27788, +20 energy, 0.8 PPM on landed white swings) fires in the log (the oracle set has no
-- Darkmantle set-ID patch: the reissue pieces carry their own set ID), and Stormshroud's 3-piece 23863 (+30 energy) too. Both are random
-- resource procs and are NOT modelled (owner L1396/L1397); energy is secret in combat, so the belief sees each gain at its next read.
-- Lane TR-1 (L1246): Blade Flurry's in-fight cast is the #8 strict sequence after Blood Fury, which wowsims prunes for
-- any race but the Orc, so #9's autocast casts it there (the Human log: 117.53, "priority 9"); the pack's #9 line
-- `blade_flurry,if=...&!action.blood_fury.known` gives it to every non-Orc (rule 13).
-- Re-pin ab0f00e4fc -> a4bb3482df (RP-ROG): the shared APL rework (as rogue_assassination.lua); the talents and
-- sinister.gear.json are a4bb's (presets.ts TALENTS_COMBAT_SS, SINISTER_GEAR "Slow Main Hand"); the gear no longer wears
-- the Stormshroud set (no 23863 in the log), Darkmantle 27788 six times (was once).
-- Re-pin a4bb3482df -> 2ba0dc8425 (ROGUE-REPIN, owner fast-track 2026-12-09; M.NEXT_PIN): upstream's Rogue APL commits
-- ac91216c4f, f7fc553bef, da5bd57318, d2a4dd1b21 (Slice and Dice only with Improved Slice and Dice, talentIsKnown 14165;
-- Rupture at 4 points with Death Mark; Eviscerate also under Cold Blood and with Flawless Execution; Preparation waits on
-- Shank and on Rupture with Death Mark; Ghostly Strike only for Garrote; a third Vanish branch, Ghostly Strike missed;
-- Berserking with Death Mark; Thistle Tea's Death Mark and fight-end terms). "Use Ambush when Vanishing" (false and
-- Improved Ambush) and the new "Use Ambush with Ghostly" (false) are inlined, as RP-ROG inlined the first. Deviation:
-- reactionTimeMs stays 100; the 2ba0 site's default is 150 to 350 ms for every spec (705ea7d876), which the other
-- specs' pin (a4bb3482df) predates: it moves with M.PIN for every spec at once, not per class.
-- Re-pin 2ba0dc8425 -> 09ff1b358c (1.1.0 RP-0, M.NEXT_PIN, owner L2234): the request and the log's body are unchanged
-- (only the header's pin); the pack moves only its pin line. Reaction time stays 100 (Q2: today's request values).
-- Owner deviation 2026-12-09 (ROGUE-REPIN fix round 1, review I2): wowsims's Slice and Dice line needs Improved Slice and
-- Dice (talentIsKnown 14165), and Adrenaline Rush, the in-fight Blade Flurry, Berserking and the autocast cooldowns wait
-- on Slice and Dice, so a Rogue without the talent (levelling) would lose them all. The owner: Assassination and Combat
-- keep Slice and Dice without the talent; only Subtlety follows wowsims's no-Slice branch (the Death Mark build).
-- `talentHeld` reads 14165 as held (its one read, the Slice and Dice line). The recipe build holds the talent, so no
-- replay decision moves.
-- Talents and sinister.gear.json unchanged upstream. Log: Darkmantle 27788 5.
-- Re-pin 09ff1b358c -> 90ac634298 (ROGUE-112, owner 2026-12-17; M.NEWEST_PIN): upstream 581825d3f2 and 09dad04162 (Death
-- Mark not on a dying target; Slice and Dice under "Use Slice and Dice" and, with Death Mark, at 3 points or fewer;
-- Eviscerate also at the fight's end). "Use Slice and Dice": the request sends the build's derived `true` (spec.ts:245,
-- Improved Slice and Dice 3/3), the pack reads it as the talent at 3/3 or Death Mark not known (`varRead`, shape A; it
-- replaces the 2026-12-09 talentHeld). The nine advanced settings are built into the APL (`aplEdit`); at their defaults
-- the log is the same as without them. Requests send no consumables, so upstream's new defaults (sharpening stones,
-- Deadly Poison main hand) do not reach them. talents (TALENTS_COMBAT_SS) unchanged; gear sinister/sinister_preraid.gear.json (the old sinister.gear.json renamed,
-- unchanged; upstream's new Deep Combat BiS set sinister_ar is not taken: same gear keeps the replay's moves the APL's).
-- Re-pin 90ac634298 -> 4348258107 (1.2.0 RP0-120, owner L2339): flip only. The APL (default.apl.json blob 76dc2b68),
-- the preraid gear and the request are unchanged; the log's body is byte-identical (only the header's pin line moves);
-- export's with/without-aplEdit check (L2335) passes. No replay row or floor moves.
-- Re-pin 4348258107 -> f93a490633 (1.3.5 REPIN-135-HUNTER-ROGUE): flip only. List, talents, gear and request unchanged; the log's
-- body is byte-identical; export's with/without-aplEdit check (L2335) passes. No replay row or floor moves.
local D = dofile("tools/wowsims/settings/rogue.lua")

return {
    class = "ROGUE",
    pack = "Combat (wowsims.com)",
    spec = "combat",
    name = "Combat",
    talentTree = "rogue",
    apl = "ui/specs/rogue/dps/apls/default.apl.json",
    player = {
        race = "RaceHuman",
        class = "ClassRogue",
        gear = "ui/specs/rogue/dps/gear_sets/sinister/sinister_preraid.gear.json", -- the pre-raid set (renamed, unchanged, at 90ac634298)
        talentsString = "00530320201-3200132202012321551",
        specKey = "rogue",
        options = { classOptions = setmetatable({}, { __jsontype = "object" }) }, -- an empty message (dkjson: {} is [])
        profession1 = "Engineering",
        reactionTimeMs = 100,
        distanceFromTarget = 5,
    },
    -- the build's simple rotation (presets.ts:57 DEFAULT_SIMPLE_ROTATION (:58 SIMPLE_ROTATION)) writes these over the raw APL (spec.ts:195-196;
    -- ruling R29): Use Backstab and Use Expose Armor are already `false` raw at a4bb3482df
    vars = { ["Use Backstab"] = "false", ["Use Expose Armor"] = "false", ["Use Slice and Dice"] = "true" },
    -- ROGUE-112 (owner 2026-12-17): the settings built into the APL (tools/wowsims/settings/rogue.lua `edit`), and
    -- "Use Slice and Dice" read from the talents (shape A) where the request sends the build's derived `true`
    aplEdit = D.edit,
    aplEditWhy = D.editWhy,
    varRead = D.varRead,
    map = {},
    -- by role (docs/dev/wowsims-packs.md): Garrote a stealth-window cast; Slice and Dice and Rupture both at 1, so they
    -- sort by soonest; Venom none (the user, 2026-10-21)
    focus = { garrote = 1, slice_and_dice = 1, rupture = 1 },
    -- L1902 (Fable ruling 1b): the 3-point "Fight About to End" Eviscerate dumps points bound to this target, so it reads
    -- the target's death; Slice and Dice's read of the same variable (a buff of ours) stays the fight's
    targetBound = { eviscerate = "Fight About to End" },
    leveling = {},
    -- Riposte (owner ruling R70, 2026-11-06: "add it to the apl and make it focus=1"): not from wowsims, which never plays it
    -- (its fight has no parry on us; at 4b0030a44b the Combat SS build does not even take the talent). Off the global
    -- cooldown, so it leads the list (anchored on Garrote, the first line left once upstream dropped its Ambush opener:
    -- L143); it is a reaction to a parry, a real need (R41), and shows only in the 5 s `window.riposte` (Rogue.lua: the
    -- client's usability answer, L138), which the ability's own `usable` reads, so the line carries the energy term only;
    -- skipped for a Rogue without the talent. Tier 1 in the line itself, as Victory Rush.
    -- extra (L1808, owner "Setting per line"; content outside wowsims's model, which never casts it): Evasion at or below
    -- 50%, each the def-int-beyond-wowsims review's default and a per-spec setting, shown in the Defensives display
    -- only while the player's health is read (rule 23). The Healthstone and healing potion lines come from the shared
    -- settings (rule 25).
    extra = {
        { first = true, line = "evasion,use_off_gcd=1,if=health.known&health.pct<=settings.evasion_health" },
        {
            before = "garrote",
            line = "riposte,use_off_gcd=1,focus=1,if=energy.lo>=action.riposte.cost",
        },
    },
    settings = {
        evasion_health = { default = 50, desc = "player health threshold, percent" },
    },
}
