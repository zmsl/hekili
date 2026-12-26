-- tools/wowsims/specs/rogue_subtlety.lua (wowsims packs plan, Task 8): Subtlety (wowsims.com)'s wowsims/forever request
-- and translation.
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever) ui/specs/rogue/dps/presets.ts:42-47
-- (TALENTS_SUB_HEMO, "Subtlety Hemo"), :163-165 (DefaultOptions), :241-243 (OtherDefaults) and
-- ui/features/settings/model/apply_defaults.ts:68,87-95 (the race, the professions and the reaction time the UI
-- defaults to: the class's first race, Engineering, 100 ms) at the pin. One APL for the three builds
-- (ui/specs/rogue/dps/apls/default.apl.json, "Direct APL"), played as the build plays it: the build is TypeSimple
-- (spec.ts:82) with presets.ts:57 DEFAULT_SIMPLE_ROTATION (:58 SIMPLE_ROTATION; useBackstab and useExposeArmor false), whose simpleRotation writes
-- those two variables over the raw APL (spec.ts:186-204); the recipe's `vars` does the same (ruling R29: the raw APL
-- has Use Backstab true since upstream 0dbe35317d, a Backstab rotation unlike the build). The talents and the build's `vars` pick the lines.
-- Translation: the APL's "Use X" variables are constants (inlined and folded, rule 1); omitted (rule 2): Maintain
-- Expose (its call folds to never: "Use Expose Armor" false; its strictSequence, RL3, never reached), autocastOtherCooldowns
-- (#7: rule 13, no "Major cooldown used" in the log), the potion; the pin's APL no longer reads Thousand Cuts's buff (1310723), and the pack has neither it nor the talent. The Orc's Blood Fury -> Adrenaline Rush strictSequence (#10) is rule 14's
-- two lines since central fix 13 (Adrenaline Rush unlearned here: the Blood Fury line alone). Known deviations (Forever API): remainingTime reads 3600 (time to die unknown),
-- so the "Fight About to End" terms never fire; energy is secret in combat, so an unannounced energize (Rogue Armor
-- Energize 27788, +20) is invisible to the belief until the next read.
-- At the old pin d33930d0, disagreements worked (P7; decisions on-GCD 0.939, n 82): hemorrhage -> rupture 4 (Thousand Cuts's stacks and
-- Hemorrhage's cost: the belief's energy without the unannounced energize above); eviscerate -> rupture 1 (the same
-- energize: wowsims at 75.6 energy, our belief 60). The pre-rebase hemorrhage -> garrote 7 (the opener's Garrote) went
-- away with the central fixes (fix 6's energy belief).
-- Kit fixes from this replay (P6): Dirty Deeds (Garrote 30 at 2/2), Thousand Cuts's -3 a stack on Hemorrhage and
-- Backstab, Improved Sinister Strike's -5 as the whole talent's (Combat's Sinister Strike 40).
-- Re-pin e2842f0a78 (Task 13): omitted 7 -> 9 (the Energy Pooling Checks waitUntil and its group, Gnome-gated: see
-- rogue_assassination.lua). Rogue Armor Energize 27788 in the log 6 times (old 5). Brain Damage 1290950 (the
-- Lobotomizer's proc) is the only untagged GCD-0 cast besides melee, unmapped.
-- Disagreements (P7; floor 0.96 -> 0.96, decisions on-GCD 0.964, n 83): hemorrhage -> rupture 156.49 (wowsims casts on
-- the unseen 27788's instant: lo 12.8, truth 33); eviscerate -> rupture 174.25 and hemorrhage -> slice_and_dice 178.15
-- (the fight's last 6 s: Rupture and SnD skipped, gap AN). Regen/pool not refreshed (as Assassination).
-- Re-pin e5a9cd2a2d -> e4ef929e54 (0.9): two APL lines change (Eviscerate: no 4-point Slice and Dice branch, waits for Rupture >= 3 s
-- under Serrated Blades; Hemorrhage: + energy >= 75), four gear slots (the gear wears the Darkmantle reissue pieces; see the ab0f00e4fc note before `return`),
-- Poised's attribute word; no recipe key changes. Strict sequences (prev.1 chains) as before: no rule 14 in this build.
-- For this build only the Hemorrhage term acts: Death Mark shuts Eviscerate (no cast in either log).
-- Re-pin e4ef929e54 -> ab0f00e4fc (wowsims #1067 gear sets, #1086 PPM sweep): the build's gear (muti / sinister / hemo) wears four Darkmantle
-- reissue pieces again, so the 4-piece Rogue Armor Energize (27788, +20 energy, 0.8 PPM on landed white swings) fires in the log (the oracle set has no
-- Darkmantle set-ID patch: the reissue pieces carry their own set ID), and Stormshroud's 3-piece 23863 (+30 energy) too. Both are random
-- resource procs and are NOT modelled (owner L1396/L1397); energy is secret in combat, so the belief sees each gain at its next read.
-- Re-pin ab0f00e4fc -> a4bb3482df (RP-ROG): talents 00530301-320003-005233031321001151 (presets.ts TALENTS_SUB_HEMO at
-- a4bb, the RP-0 recipe patch); the shared APL rework (as rogue_assassination.lua): with Improved Ambush, Vanish leads to
-- Ambush (with Ghostly Strike talented, only while Garrote lasts over 7 s); Ghostly Strike / Hemorrhage gate on Garrote's and
-- Hemorrhage's remains. No Stormshroud set in the a4bb hemo gear (no 23863).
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
-- Talents 00530301-320003-025210231321101151: presets.ts TALENTS_SUB_DM "Death Mark with Slice", the build
-- PRESET_BUILD_SUB_HEMO's at 2ba0 (TALENTS_SUB_HEMO is now "Death Mark no Slice", 005320011-320003-025210231321101151:
-- the same pack, its Slice and Dice line false without Improved Slice and Dice; tests/Forever/wowsims_rogue_spec.lua).
-- hemo.gear.json: two slots moved upstream. Log: Darkmantle 27788 7; Boot Knife's buff 1329285 19 (the kit's -10).
-- Deviation (owner ruling 2026-12-09, review I4): a Subtlety Rogue without Improved Slice and Dice keeps Slice and Dice
-- (so Berserking and the cooldowns that wait on it fire) until it learns Death Mark; once Death Mark is known the pack
-- follows wowsims's no-Slice branch. `talentHeld` { unless = Death Mark }: the Slice and Dice line reads the talent OR
-- Death Mark not known. The recipe build holds the talent, so no replay decision moves.
-- Re-pin 09ff1b358c -> 90ac634298 (ROGUE-112, owner 2026-12-17; M.NEWEST_PIN): upstream 581825d3f2 and 09dad04162 (Death
-- Mark not on a dying target; Slice and Dice under "Use Slice and Dice" and, with Death Mark, at 3 points or fewer;
-- Eviscerate also at the fight's end). "Use Slice and Dice": the request sends the build's derived `true` (spec.ts:245,
-- Improved Slice and Dice 3/3), the pack reads it as the talent at 3/3 or Death Mark not known (`varRead`, shape A; it
-- replaces the 2026-12-09 talentHeld). The nine advanced settings are built into the APL (`aplEdit`); at their defaults
-- the log is the same as without them. Requests send no consumables, so upstream's new defaults (sharpening stones,
-- Deadly Poison main hand) do not reach them. talents 005303012-320001-025210231321101151 (TALENTS_SUB_WITH_SLICE, the renamed TALENTS_SUB_DM: Lethality 2 in,
-- Precision 3 -> 1); upstream's "Subtlety Death Mark" build presets now take TALENTS_SUB_NO_SLICE with Slice and Dice off,
-- but the recipe keeps the Slice build (the replay keeps testing the Slice and Dice line; the no-Slice build is
-- wowsims_rogue_spec's contrast). Gear hemo/hemo_preraid.gear.json (the old hemo.gear.json renamed, unchanged).
-- Re-pin 90ac634298 -> 4348258107 (1.2.0 RP0-120, owner L2339): flip only. The APL (default.apl.json blob 76dc2b68),
-- the preraid gear and the request are unchanged; the log's body is byte-identical (only the header's pin line moves);
-- export's with/without-aplEdit check (L2335) passes. No replay row or floor moves.
-- Re-pin 4348258107 -> f93a490633 (1.3.5 REPIN-135-HUNTER-ROGUE): flip only. List, talents, gear and request unchanged; the log's
-- body is byte-identical; export's with/without-aplEdit check (L2335) passes. No replay row or floor moves.
local D = dofile("tools/wowsims/settings/rogue.lua")

return {
    class = "ROGUE",
    pack = "Subtlety (wowsims.com)",
    spec = "subtlety",
    name = "Subtlety",
    talentTree = "rogue",
    apl = "ui/specs/rogue/dps/apls/default.apl.json",
    player = {
        race = "RaceHuman",
        class = "ClassRogue",
        gear = "ui/specs/rogue/dps/gear_sets/hemo/hemo_preraid.gear.json", -- the pre-raid set (renamed, unchanged, at 90ac634298)
        talentsString = "005303012-320001-025210231321101151", -- presets.ts TALENTS_SUB_WITH_SLICE at 90ac634298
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
    -- extra (L1808, owner "Setting per line"; content outside wowsims's model, which never casts it): Evasion at or below
    -- 50%, each the def-int-beyond-wowsims review's default and a per-spec setting, shown in the Defensives display
    -- only while the player's health is read (rule 23). The Healthstone and healing potion lines come from the shared
    -- settings (rule 25).
    extra = {
        { first = true, line = "evasion,use_off_gcd=1,if=health.known&health.pct<=settings.evasion_health" },
    },
    settings = {
        evasion_health = { default = 50, desc = "player health threshold, percent" },
    },
}
