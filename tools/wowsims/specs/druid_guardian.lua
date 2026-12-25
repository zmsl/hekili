-- tools/wowsims/specs/druid_guardian.lua: Guardian (wowsims.com)'s wowsims/forever request and translation, at 4b0030a44b.
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever) ui/specs/druid/feralbear/presets.ts: BearTalents
-- (:16, '050022-2322030212310212501-055', the same string as at e2842f0a78), DefaultOptions (:44-47), OtherDefaults
-- (:78-93: Tauren, Engineering/Enchanting, 25 yd, 250 ms reaction, the healing model below); the APL is
-- apls/adaptive.apl.siml (:10, :12 ROTATION_ADAPTIVE "Adaptive Bear"), the gear gear_sets/bear.gear.siml (:11). The
-- re-pin from e2842f0a78 changed only the APL: b19089ff45 dropped its autocastOtherCooldowns entry (6 lines), so the
-- pack's lines are the old pin's (the translator already omitted that entry).
-- Re-pin e5a9cd2a2d -> e4ef929e54: BearTalents '050022-5023030212310112501-055' (presets.ts:14); the gear file
-- unchanged.
-- Re-pin e4ef929e54 -> ab0f00e4fc (wowsims #1087; owner L1397 (2): follow it): the adaptive list is one flat list at
-- every enemy count (Enrage, Faerie Fire, Demoralizing Roar, Primal Bite, Lacerate, Maul behind the movement gate): no
-- 2/3-target groups and no Swipe at all, no pre-pull Furor Bear Form shift (the pre-pull Enrage stays), no pre-pull
-- 3-target Maul (CN21's line: gone). Talents and gear unchanged; the log's casts are the old pin's, in time.
-- Replay (e4ef929e54; the same at ab0f00e4fc, identical casts, 0.574 (66/115); `procs { ["9881:0"] = true }`: Maul's
-- untagged Casting lines are wowsims's queue at each swing):
-- the kit has no rage-from-damage-taken rule (`taken`: CN7's hook, a named gap), so the belief sees only the bear's own
-- rage (white swings, Primal Fury, Enrage): decisions on-GCD 0.574 (115). NAMED GAP (owner ruling 2026-11-07, extended
-- to this pin by the controller, L1319): the shipped kit has no rage from hits taken (CN7; the belief cannot read hit
-- amounts in game, L67); the floor is measured without it. The log's rage by source over 180 s: hits taken 1779.7 of
-- ~2150 (~83%), white swings 101.2 (Maul replaces 64 of 72 swings), Primal Fury 105.0, Enrage 62.0. The re-pinned list
-- spends 15 rage every GCD (Lacerate to 5 stacks, then Lacerate as the filler under Primal Bite), so all 49 misses are
-- one class: the belief's rage 0-12 against a truth of 25-90 (Lacerate / Primal Bite cost 15); with rage believed ~0 the
-- queue waits Primal Bite 3-5 s and a Faerie Fire / Demoralizing Roar refresh due at its believed expiry comes first.
-- By pair (theirs -> ours): lacerate -> primal_bite 30, lacerate -> demoralizing_roar 9, lacerate -> faerie_fire 6,
-- primal_bite -> faerie_fire 2, primal_bite -> demoralizing_roar 1, lacerate -> bear_form 1. Two carry a second cause:
--   121.90 primal_bite -> faerie_fire: Faerie Fire fades 0.05 s after wowsims's Primal Bite (same-instant order:
--   replay limit);
--   178.90 lacerate -> bear_form: the believed Bear Form expiry at the log's end (180.00).
-- With the archived kit rule (lane-feralguardian-taken-wip.patch, scratch, NOT shipped: do not land it blind) the old
-- pin's replay was 0.923 (117) with 14.65/min flicker (off-GCD Maul alternation; oracle 0.00).
-- Worked (Task 7g): the bear's 11.25 rage a white swing and a crit's 8.65 more; Primal Fury's 5 on our crits (16959) as
-- the strikes' `onCrit`.
-- Translation: Frenzied Regeneration (< 25%) and Barkskin (<= 60%) read the player's health, which the client hides:
-- both lines read the hidden-value band under `health.known` (translator rule 23, owner L1805, replacing L1462's
-- omission); Feral imports this list, so its bear lines have them too. The replay does not replay our health (full):
-- neither fires there.
-- Sim-setup difference (ruling L16): wowsims's sim starts in Dire Bear Form (its pre-pull) and its list never shifts, so out of form
-- the list showed nothing; the `bear_form` line (the Feral APL's own cat_form pattern) never fires in the replay.
-- Re-pin ab0f00e4fc -> a4bb3482df (RP-DRU, owner Q3 L2035): the talents follow upstream's HybridTalents
-- 050012-50230302123110125011-055 (gear stays BearGear); upstream's Maul line has no rage floor (maul_min_rage gone)
-- and the in-combat Enrage line is gone (the pre-pull one stays); Frenzied Regeneration at <= 28%; Swipe at the
-- bleed-immune Swipe rage on a bleed-immune target (`bleed_immune`). Replay 0.965 (109/113), floor 0.96 (two
-- same-instant Roar fades, two hits-taken rage reads: CN7); live L60 re-floored 6.0 -> 6.9 (owner (A): Maul spends
-- each swing's rage off the GCD in a world with no hits-taken rage; with a 20 rage floor back, 4.3).
-- Re-pin a4bb3482df -> 09ff1b358c (DRU-B, L2234): talents unchanged; the gear file moved six slots (back 18413, waist
-- 226802, legs 226797, the two rings swapped, trinket 272437 Adaptive Combat Assistant, one of the reactive trinkets
-- below); the main hand (18531) is unchanged. The APL gains a pre-pull Maul (adaptive.apl.siml:26, `-0.15s cast maul`):
-- the pack's precombat `maul` line puts Maul ahead of Faerie Fire before the pull, in melee range once the rage is there
-- (the sim queues it at 25 yd; our engine refuses a queued strike beyond melee). Replay 0.990 (101/102), floor 0.96 -> 0.99.
-- Re-pin 09ff1b358c -> 4348258107 (DRU-120, 1.2.0): request, list and pack lines unchanged; the larger boss swing
-- (5e2eadd504) and the new fight. Replay 1.000 (112/112), floor 0.99 holds; flicker 0.33 -> 1.00/min traced
-- (tests/Forever/wowsims_druid_spec.lua).
-- Re-pin 4348258107 -> f93a490633 (REPIN-135-DRUID, 1.3.5): the list gains two lines for more than one target (upstream
-- 87a2622fa1, c36977f716): Lacerate to five stacks on the main target, refreshed under 7 s, at 2+; Swipe as the filler at
-- 3+. A third, Lacerate on the second target, is not translated: the client tells nothing of the next target's bleed
-- immunity (decision 5 of the 1.3.5 plan), so at two targets the filler stays Lacerate on the current one. One target is
-- unchanged: the same 350 casts, replay 1.000 (112/112), floor 0.99 holds.
return {
    class = "DRUID",
    pack = "Guardian (wowsims.com)",
    spec = "guardian",
    name = "Guardian",
    talentTree = "druid",
    apl = "ui/specs/druid/feralbear/apls/adaptive.apl.siml",
    player = {
        race = "RaceTauren",
        class = "ClassDruid",
        gear = "ui/specs/druid/feralbear/gear_sets/bear.gear.siml",
        talentsString = "050012-50230302123110125011-055",
        specKey = "feralBearDruid",
        options = { startingRage = 0, assumeBleedActive = true },
        profession1 = "Engineering",
        profession2 = "Enchanting",
        reactionTimeMs = 250,
        distanceFromTarget = 25,
    },
    -- player-facing lines of the in-game description
    notes = {
        "Barkskin and Frenzied Regeneration wait for low health. They show only while Hekili can read your health in combat; when it cannot, use them by hand.",
    },
    -- a tank: the raid's tank (the target swings at it) and presets.ts:55-69's healing model (apply_defaults.ts:108-125)
    tank = true,
    healingModel = {
        hps = 2200,
        cadenceSeconds = 0.4,
        cadenceVariation = 1.2,
        absorbFrac = 0.02,
        burstWindow = 6,
        inspirationUptime = 0.25,
    },
    executePhase = "execute_phase",
    map = {},
    -- TRK-3: the reactive defensive trinkets (Vigilance Charm 18370, Defiler's Talisman 20072, Talisman of Arathor
    -- 20071, Adaptive Combat Assistant 272437) are translated with wowsims's own health numbers (rule 23: a defensive
    -- item's line), on the Defensives toggle; any other worn defensive item is the shared use_defensive_items line's
    -- Faerie Fire's armor and Demoralizing Roar's attack power are exclusive effects (wowsims
    -- sim/core/debuffs_generated_test.go:326 with Curse of Recklessness, :446 with Demoralizing Shout): rule 10
    exclusive = { [9907] = true, [9898] = true },
    -- by role (docs/dev/wowsims-packs.md): Maul a rage dump as Heroic Strike, always tier 2, every line (owner ruling
    -- 2026-10-22 extended to Guardian, Fable for the owner 2026-11-17); Lacerate (every line) and Demoralizing Roar at 2
    focus = { maul = 2, lacerate = 2, demoralizing_roar = 2 },
    -- Before Primal Bite Maul is the only rage sink: queued whenever affordable instead of at
    -- wowsims's 20, which pools for the on-GCD strikes a low-level bear lacks (ruling L18; silent once Primal Bite is
    -- known). The adaptive list maintains Faerie Fire (#15) and Demoralizing Roar (#16, "Maintain the attack-power
    -- debuff") itself, whenever the debuff is down and at every level, above every strike: the leveling Roar and
    -- Faerie Fire lines R45 guarded were dead behind them and are gone (L47).
    -- Rule 15: the raid debuff, a setting off in game and on in the harness (the user's ruling, 2026-10-21)
    maintenance = { demoralizing_roar = "maintain_demoralizing_roar" },
    -- (re-pin a4bb3482df) the leveling Maul line (`!action.primal_bite.known`) is gone: upstream's Maul line lost its
    -- rage floor and reads `!action.primal_bite.known|...` itself, so it already Mauls whenever affordable (ruling L18)
    leveling = {},
    -- wowsims's sim starts in Dire Bear Form (its pre-pull shift only with Furor under 10 rage): the form first, as
    -- Balance's Moonkin Form (ruling L16); the re-pin's Faerie Fire line has no form gate, so a trailing line came after
    -- it. Silent in the replay (the log is in Bear Form from the pre-pull on).
    levelingFirst = { "bear_form,if=!buff.bear_form.up" },
    -- owner 2026-11-28 (L2035): upstream's targetIsBleedImmune, which the client never tells, is this setting
    settings = {
        bleed_immune = { default = false, desc = "the target takes no bleeds, set by the player" },
    },
}
