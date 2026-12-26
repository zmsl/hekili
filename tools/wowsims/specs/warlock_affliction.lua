-- tools/wowsims/specs/warlock_affliction.lua (wowsims packs plan, Task 13): Affliction (wowsims.com)'s wowsims/forever
-- request and translation; wowsims's preset build "Aff (Wrack)" (presets.ts Builds).
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever)
-- ui/specs/warlock/dps/builds/aff_wrack.build.json (the build: race Orc, talents 25500020135201351-0050203001-05,
-- the Imp sacrificed (no demon out), Demon Armor, curse Elements, 32 Soul Shards, Engineering/Tailoring, 20 yd; its
-- rotation) and presets.ts (AFF_WRACK_APL, the Builds list) at the pin. The build's own gear (#1048,
-- owner L1397; was preraid.gear.json, central fix 27). Spec binding: 35 Affliction points to 11 Demonology and 5 Destruction:
-- Affliction's default.
-- Rotation (09ff1b358c, the "Cooldowns (Aff)" rewrite below): Bane of Doom only on 2+ targets (one target never casts
-- it). In game `fight_remains` reads 3600 (API-forced); the replay answers it from the log. The Major Mana Potion line
-- is the log's autocast of item 13444. Wrack (6de4dee7b9 and on) no longer raises the damage the other DoTs deal: while
-- it channels, Corruption, Siphon Life and Bane of Agony tick on their half points too (the loop world models it; the
-- kit reads no tick). wowsims's expected tick counts its crits (2e9186a04a): no Affliction line reads it (log only).
-- Disagreements (P7; floor 0.87 on fix 31, was 0.72), decisions on-GCD 0.877 (81) top [shadow_bolt -> corruption 2;
-- shadow_bolt -> wrack 2; immolate -> corruption 1] (log times):
--   shadow_bolt / immolate / siphon_life / wrack -> corruption (87.5-101 s): central (G6, deferred to central fix 32):
--   the Shadow Bolt completed at 84.50 misses at 85.50 (its travel), inside our Corruption's landing window, and
--   Events/Rows.lua credits the MISS to Corruption, undoing its debuff.
--   shadow_bolt -> wrack (12.50, 15.00): central (G6): the Agony tick's crit at 10.00 shares a frame with a Shadow
--   Bolt's success, so the bolt's `onCrit` puts Shadow Vulnerability up in the belief (the bolt's own outcome lands
--   1 s later): Shadow Bolt's `onCrit` is a recorded known deviation until fix 32's travel time.
--   wrack -> shadow_bolt / immolate (106.5, 112.5): the same (Shadow Vulnerability believed or not, API-forced: the
--   target's aura is unreadable).
-- Re-pin e2842f0a78 (Task 11; floor 0.87 -> 0.98): decisions on-GCD 0.988 (84) top [wrack -> shadow_bolt 1 (log
-- 142.5)]: the wrack -> shadow_bolt pair of the Shadow Vulnerability class above, not traced at this time (was
-- 0.989, 87: within tolerance). The build is still Orc and still carries
-- `curseOptions: Elements`, so `select` stays (no Bane rule); the request drops executeProportion25/45/90 and sends
-- Greater Blessing of Wisdom at 2, the top rank (R25; the build's rank 1 measured 0.977). Omitted 2 -> 2.
-- Follow-up: the world and kit regen were not refreshed from the new log (the world's pool 5353, the log's 6277 at
-- e5a9cd2a2d; casting tick 1.12, was 1.04): within tolerance, lane 10's precedent. The 0.9 re-pin's fix round moved
-- the loop world to the build (35/11/5, instant Corruption, the Imp sacrificed, pool 6277, Spirit 235, regen 35.625 /
-- 15.2: warlock_world.lua); the kit's fsr seed stays the Human logs' { 38.13, 15.2 }.
-- Fix 31 (G4: an outcome past an unmapped cast's frame is nobody's) took the dynamite's two misses off Corruption:
-- 0.728 -> 0.877.
-- Worked (P6): Corruption's `now` passes its rank's duration (the belief wrote nothing for a function duration);
-- Shadow Bolt's `onCrit` Shadow Vulnerability (kit and world).
-- Deviations: Berserking (Troll) is another race's racial, never known to the Orc. The Weakness Analyzer
-- trinket (272438) is `use_items` (rule 13), in the Cooldowns (Aff) group.
-- Filler (owner 2026-11-12, a player's report: "after putting my dots, Hekili wants me to spam Life Tap, even with full
-- mana"; owner: "Life tap is not a good filler"): wowsims's list ends `wrack` then an unconditional Life Tap, so a
-- Warlock without Wrack (the talent) was shown Life Tap at full mana. An `extra` Shadow Bolt (known at 1) goes before
-- that last Life Tap, and `guard` "default #12" shows the Life Tap only under Shadow Bolt's cost. In wowsims's build
-- Wrack (200 mana) is cheaper than Shadow Bolt and always castable above its cost, so neither line moves the replay or
-- the loops (docs/dev/wowsims-packs.md, Deviations by ruling).
-- Leveling (owner ruling 2026-10-21: no low-level filler): each list ends in Shadow Bolt then Life Tap under its cost,
-- so no bracket idles (worst 0.2 s at 10, 40 and 60; LIVE60 0.2).
-- Re-pin e4ef929e54 -> ab0f00e4fc (owner L1396/L1397: follow wowsims): each build carries its own gear (wowsims #1048/#1070)
-- (Affliction already was Orc; Succubus summoned, Major Spellblasting Potion 250937 added) (Blood Fury is the race's racial; the Human's logs are gone), so the request loses the Human
-- gear and Elixir of Firepower, and the Orc's Life Tap / regen are the world's seeds (Spirit 170, 1.2 a 0.1 s tick inside
-- the rule; warlock_world.lua).
-- Re-pin a4bb3482df -> 09ff1b358c (1.1.0 WLK, L2234): upstream rewrote the rotation (e94215c5, 2bbc8c24, 356b3c2e). A new
-- first group "Cooldowns (Aff)": Amplify Curse while Bane of Agony is down and more than 12 s remain; Blood Fury, the
-- Weakness Analyzer (272438, `use_items`) and the potion once all three DoTs are up. The old "Cooldowns" group is
-- hidden (ignored: Frozen Heart, Eureka!, the Doom-gated lines, Life Tap at 1800 mana are gone). DoTs: Corruption,
-- Bane of Agony (more than 6 s, was 12), Siphon Life; Life Tap under 6% mana with more than 15 s left (was under 30% and
-- 60 s); one Shadow Bolt line on Shadow Trance. The Boosts group's potion is now `OtherActionOffensivePotion` (still
-- unmapped, omitted: ledger L2238). Replay 0.897 (68) -> 0.969 (64), a fresh floor: the 2 misses are near ties, log
-- 102.36 Siphon Life over our Bane of Agony (Bane faded 0.18 s after the GCD: the walk stops at a pick ready within
-- EARLY_EXIT) and 144.60 Wrack over our Corruption refresh (remains 1.59 s against the line's 1.5 s).
-- Re-pin 09ff1b358c -> 4348258107 (1.2.0 WLK, L2339): the export's seeded log fires no Major Mana Potion (0 "Major cooldown
-- used" rows for 13444, were 4; request and APL unchanged), so rule 13's sampling dropped the pack's potion line (apl.lua:195-224,
-- M.autocasts). The `extra` line restores it (as the other four Warlock packs still carry it, from their logs): the upstream
-- APL still casts the potion through `autocastOtherCooldowns` (the build's `OtherActionOffensivePotion` line is omitted above),
-- so the loss is the log's sampling, not a rotation change. It sits before Demonic Rune (the log's old order was
-- Berserking, Demonic Rune, potion: `before` cannot place a line after one).
-- Re-pin 4348258107 -> f93a490633 (1.3.5): the build wears its Phase 1 gear; talents, options and rotation unchanged. The new log
-- fires Major Mana Potion again (one 13444), so that `extra` line is gone and the potion stands after Demonic Rune, as in the log.
-- The offensive potion (`OtherActionOffensivePotion`, omitted before) is Major Spellblasting Potion, the build's `offensivePotId`
-- 250937, since the key exists (REPIN-135-PRIEST): `map` names it.
return {
    class = "WARLOCK",
    pack = "Affliction (wowsims.com)",
    spec = "affliction",
    name = "Affliction",
    talentTree = "warlock",
    build = "ui/specs/warlock/dps/builds/aff_wrack.build.json",
    -- no `gear`: the build carries its own since ab0f00e4fc, still at a4bb3482df (wowsims #1048; owner L1397)
    map = { ["item:272438"] = "use_items", OtherActionOffensivePotion = "major_spellblasting_potion" }, -- Headmaster's Charge 13937 unmapped (the worn staff, cast pre-pull: Shared Items.lua registers it, the line names it; lane gear-2), the Weakness Analyzer (ItemSparse 272438: a trinket, InventoryType 12)
    -- the build's "Improved Shadow Bolt Known" variable is auraIsKnown(Shadow Vulnerability 17794): the talent that makes it
    knownAs = { [17794] = "improved_shadow_bolt" },
    select = {
        castWarlockAssignedCurse = {
            setting = "assigned_curse",
            option = "curseOptions",
            zero = "Elements", -- proto/warlock.proto CurseOptions: Elements = 0 (protojson omits it)
            candidates = {
                Elements = "curse_of_the_elements",
                Recklessness = "curse_of_recklessness",
                Weakness = "curse_of_weakness",
                NoCurse = false,
            },
            active = "warlockAssignedCurseIsActive",
            activeAll = "warlockAssignedCurseIsActiveOnAllTargets", -- rule 20: its swap is the curse lines' cycle_targets=1
            is = "warlockIsAssignedCurse",
        },
    },
    -- L1902 (Fable rulings): Amplify Curse's `remainingTime>12` (Single Target DoT Logic, inline) is judged by the
    -- empowered curse's life on this target; its own aura is a buff of ours, so the rule cannot see it
    targetBound = { amplify_curse = true },
    -- focus by role (docs/dev/wowsims-packs.md): tier 1 the proc lines, tier 2 the upkeep (the DoTs, the Banes, the
    -- curses, a debuff kept up); the cooldowns (Amplify Curse, the racials), the core casts and Life Tap none
    focus = {
        shadow_bolt = { 2, 1, false },
        bane_of_agony = 2,
        corruption = 2,
        siphon_life = 2,
        immolate = 2,
        curse_of_the_elements = 2,
        curse_of_recklessness = 2,
        curse_of_weakness = 2,
    },
    -- extra (L1808, owner "Setting per line"; content outside wowsims's model, which never casts it): Death Coil's
    -- defensive key (the offensive line keeps death_coil) at or below 35%, each the def-int-beyond-wowsims review's
    -- default and a per-spec setting, shown in the Defensives display only while the player's health is read (rule 23).
    -- The Healthstone and healing potion lines come from the shared settings (rule 25).
    extra = {
        {
            first = true,
            line = "death_coil_defensive,if=health.known&health.pct<=settings.death_coil_defensive_health",
        },
        { before = "life_tap", last = true, line = "shadow_bolt" }, -- the filler (header)
    },
    guard = {
        ["default #12"] = { expect = "life_tap", cond = "!action.shadow_bolt.known|mana.lo<action.shadow_bolt.cost" },
    }, -- the final Life Tap (header)
    leveling = {},
    settings = {
        death_coil_defensive_health = { default = 35, desc = "player health threshold, percent" },
    },
}
