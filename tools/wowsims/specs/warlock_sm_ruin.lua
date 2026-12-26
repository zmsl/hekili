-- tools/wowsims/specs/warlock_sm_ruin.lua (wowsims packs plan, Task 13): SM Ruin (wowsims.com)'s wowsims/forever
-- request and translation; wowsims's preset build "SM/Ruin" (presets.ts Builds).
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever) ui/specs/warlock/dps/builds/sm_ruin.build.json
-- (the build: race Orc, talents 2550002013520105--0550205003, Succubus out, Demon Armor, curse Elements, 32 Soul
-- Shards, Engineering/Tailoring, 20 yd; its rotation) and presets.ts:12,21,30,92 (SM_RUIN_APL, SmRuinTalents, the
-- Builds list) at the pin. The build's own gear (#1048, owner L1397; was preraid.gear.json, central fix 27).
-- Spec binding: 30 Affliction points to 21 Destruction (0 Demonology), so the pack is Affliction's second (the
-- Fire/Frostfire shape: mage_frostfire.lua); Affliction's default stays "Affliction (wowsims.com)" (aff_wrack). The
-- name is wowsims's "SM/Ruin" without the slash (a pack name is a file name: src/Hekili_Warlock/APLs/<pack>.simc).
-- Re-pin e2842f0a78 (Task 16): the build is now Human (Sesam's lists: Life Tap below 30% mana, Major Mana Potion and
-- Demonic Rune lines); the replay answers `fight_remains` from the log's length (R42, a replay-world assumption; in
-- game it reads 3600, gap AN, so the last-minute lines take the long-fight branch).
-- Disagreements (P7; floor 0.78, was 0.70), decisions on-GCD 0.787 (94) top [shadow_bolt -> life_tap 9;
-- shadow_bolt -> siphon_life 5; shadow_bolt -> corruption 3] (log times):
--   class B (R49, owner): wowsims gates Amplify Curse, Bane of Agony (#6/#7, "Agony time" / "DPET Non DoT") and
--   Corruption, Siphon Life, Immolate (#8-#10) on spellExpectedDpet, which the translator omits (rule 18; L84, after
--   0.6.0): without the recipe's stand-in DoT lines (`extra`) the pack had no DoTs (0.606). The stand-ins cast each
--   DoT when it is down or within its cast time of falling (the entries' own maxOverlap); the siphon_life /
--   corruption misses are all in the fight's last ~20 s, where wowsims's DPET stops refreshing the DoTs and ours recasts them. Amplify Curse and Bane of Agony (the
--   last-minute Doom-to-Agony swap, not a DoT-down need) stay omitted.
--   class A (shadow_bolt -> life_tap; R50, accepted limit): the refill-blind mana belief's Life Tap
--   (warlock_demonology.lua).
-- Omitted 2 -> 6 (dry.lua 6): the hidden #3 and five spellExpectedDpet (#6-#10).
-- Worked: as warlock_affliction.lua.
-- Deviations: Berserking (Troll) and Eureka! are other races' racials, never known to the Orc. The on-use trinkets
-- (Weakness Analyzer 272438, Eye of the Beast 13968) are `use_items` (rule 13).
-- Filler (owner 2026-11-12, a player's report: "after putting my dots, Hekili wants me to spam Life Tap, even with full
-- mana"; owner: "Life tap is not a good filler"): wowsims's list ends `shadow_bolt` then an unconditional Life Tap;
-- `guard` "default #13" shows that Life Tap only under Shadow Bolt's cost, so never at full mana. In wowsims's build it
-- fires only when Shadow Bolt cannot be paid, so the guard moves neither the replay nor the loops
-- (docs/dev/wowsims-packs.md, Deviations by ruling).
-- Leveling (owner ruling 2026-10-21: no low-level filler): each list ends in Shadow Bolt then Life Tap under its cost,
-- so no bracket idles (worst 0.2 s at 10, 40 and 60; LIVE60 0.2).
-- Re-pin e5a9cd2a2d -> e4ef929e54 (0.9): the build, talents and gear are unchanged; the log moves on the Weakness
-- Analyzer's 6 min cooldown (was 90 s: one use in the fight, was two). wowsims's expected tick now counts its crits
-- (2e9186a04a); the pack reads no expected tick (R49's stand-in DoT lines, CN5), and its replay is identical at the old
-- log and pack.
-- Re-pin e4ef929e54 -> ab0f00e4fc (owner L1396/L1397: follow wowsims): each build carries its own gear (wowsims #1048/#1070)
-- and every build is Orc (Blood Fury is the race's racial; the Human's logs are gone), so the request loses the Human
-- gear and Elixir of Firepower, and the Orc's Life Tap / regen are the world's seeds (Spirit 170, 1.2 a 0.1 s tick inside
-- the rule; warlock_world.lua).
-- Stays at 4348258107 (1.3.5): upstream removed the build, its talents and its rotation (d0cbc504c0, 2026-12-21; settings
-- saved with it run Aff (Wrack) there), so it cannot be exported at f93a490633. The pack is kept as it is until the owner
-- decides (the 1.3.5 plan's decision 1, ruled by the controller for the owner); the pin, its patch set and its checkout stay with it.
return {
    class = "WARLOCK",
    pack = "SM Ruin (wowsims.com)",
    spec = "affliction",
    name = "SM Ruin",
    talentTree = "warlock",
    build = "ui/specs/warlock/dps/builds/sm_ruin.build.json",
    -- no `gear`: the build carries its own since ab0f00e4fc, still at a4bb3482df (wowsims #1048; owner L1397)
    -- Major Spellblasting Potion has a key since 1.3.5 (REPIN-135-PRIEST); this pack takes its line with its own class's
    -- re-pin, which drops this entry
    omitItems = { 250937 },
    map = { ["item:272438"] = "use_items", ["item:13968"] = "use_items" }, -- the Weakness Analyzer (ItemSparse 272438: a trinket, InventoryType 12)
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
            is = "warlockIsAssignedCurse",
        },
    },
    -- focus by role (docs/dev/wowsims-packs.md): tier 1 the proc lines, tier 2 the upkeep (the DoTs, the Banes, the
    -- curses, a debuff kept up); the cooldowns (Amplify Curse, the racials), the core casts and Life Tap none
    focus = {
        shadow_bolt = { 1, false },
        bane_of_doom = 2,
        bane_of_agony = 2,
        corruption = 2,
        siphon_life = 2,
        immolate = 2,
        curse_of_the_elements = 2,
        curse_of_recklessness = 2,
        curse_of_weakness = 2,
    },
    -- R49 (owner): wowsims gates Corruption, Siphon Life and Immolate (#8-#10) on spellExpectedDpet, omitted (rule 18),
    -- so these stand-ins cast each DoT when it is down or about to expire (the entries' own strictMultidot overlap,
    -- `maxOverlap = spellCastTime`): not wowsims; need-based (R41), before the APL's #11 Life Tap as #8-#10 sit
    -- extra (L1808, owner "Setting per line"; content outside wowsims's model, which never casts it): Death Coil's
    -- defensive key (the offensive line keeps death_coil) at or below 35%, each the def-int-beyond-wowsims review's
    -- default and a per-spec setting, shown in the Defensives display only while the player's health is read (rule 23).
    -- The Healthstone and healing potion lines come from the shared settings (rule 25).
    extra = {
        {
            first = true,
            line = "death_coil_defensive,if=health.known&health.pct<=settings.death_coil_defensive_health",
        },
        { before = "life_tap", line = "corruption,focus=2,if=debuff.corruption.remains<=action.corruption.cast" },
        { before = "life_tap", line = "siphon_life,focus=2,if=debuff.siphon_life.remains<=action.siphon_life.cast" },
        { before = "life_tap", line = "immolate,focus=2,if=debuff.immolate.remains<=action.immolate.cast" },
    },
    guard = {
        -- issue #27 (L2415): Shadow Trance copies the Nightfall talent's ID (the Cooldown Manager links both), so rule 6
        -- reads the proc as unknown without the talent (the line unconditional there); the proc exists only with it.
        -- Fable ruling 2026-12-21 (PROC-CDM-121), docs/dev/wowsims-packs.md "Deviations by ruling"
        ["default #5"] = { expect = "shadow_bolt", cond = "talent.nightfall.enabled" },
        ["default #13"] = { expect = "life_tap", cond = "!action.shadow_bolt.known|mana.lo<action.shadow_bolt.cost" },
    }, -- the final Life Tap (header)
    leveling = {},
    settings = {
        death_coil_defensive_health = { default = 35, desc = "player health threshold, percent" },
    },
}
