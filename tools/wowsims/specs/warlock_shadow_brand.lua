-- tools/wowsims/specs/warlock_shadow_brand.lua (wowsims packs plan, Task 13): Shadow Brand (wowsims.com)'s
-- wowsims/forever request and translation; wowsims's preset build "Demo (Shadow Brand)" (presets.ts Builds).
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever)
-- ui/specs/warlock/dps/builds/demo_shadow_brand.build.json (the build: race Orc, talents
-- 011-0005003231220301351-0550005003, the Succubus out and the Imp sacrificed (Burning Shadow), Demon Armor, curse
-- Elements, 32 Soul Shards, Engineering/Tailoring, 20 yd; its rotation) and presets.ts:10,19,28,90
-- (DEMO_SHADOW_BRAND_APL, DemoShadowBrandTalents, the Builds list) at the pin. The build's own gear (#1048,
-- owner L1397; was preraid.gear.json, central fix 27).
-- Spec binding: 31 Demonology points to 18 Destruction and 2 Affliction, so the pack is Demonology's second (the
-- Fire/Frostfire shape: mage_frostfire.lua); Demonology's default stays "Demonology (wowsims.com)" (demo_fire_brand,
-- wowsims's Auto rotation). The name is wowsims's "Demo (Shadow Brand)" without the spec.
-- Re-pin e2842f0a78 (Task 16): the build is now Human (Sesam's lists: Life Tap below 30% mana, Major Mana Potion and
-- Demonic Rune lines); the replay answers `fight_remains` from the log's length (R42, a replay-world assumption; in
-- game it reads 3600, gap AN, so the last-minute lines take the long-fight branch).
-- Disagreements (P7; floor 0.71, LOWERED from 0.73 with the causes below), decisions on-GCD 0.718 (103) top
-- [shadow_bolt -> searing_pain 5; life_tap -> searing_pain 4; searing_pain -> corruption 4] (log times), 29 misses:
--   class A (14, t=23-52; R50, accepted limit): the refill-blind mana belief's Life Tap (warlock_demonology.lua).
--   class C (1; R50): the pre-pull Shadow Bolt is omitted (warlock_demonology.lua).
--   Demonic Brand charges (API-forced, the old header's class, larger now the list leads with the brand's Searing
--   Pain line): the brand 1293696 is a 6-charge target aura the Succubus's attacks spend (155.12 -> 164.88: 6 -> 0,
--   faded), and wowsims recasts Searing Pain on the early fade; ours keeps it the full 10 s (the target's charges
--   unreadable, the demon's hits unseen): 157-170 s (8, all Searing Pain pairs), 74-99 (4) and 138.9 (1) show the
--   brand 6-9.5 s left in ours too (not verified row by row); 10.88 is C's knock-on. Without A and C 0.841.
-- Omitted 2 -> 8 (dry.lua 11 before option D): Demonology's seven plus a `never` (default #9); unitIsMoving dropped, listed. Aura lane
-- 2026-11-11: the kit now registers Revelation (1323392), so default #9 is translated, not omitted (knownAs: the
-- build's "Improved Shadow Bolt Known" variable is the talent).
-- Known deviations: warlock_demonology.lua's (the same list but Shadow Bolt the filler and the Life Tap line's constant
-- "Lash of Pain cost" 160, the Succubus's, kept verbatim: ruling W7).
-- Deviations: Berserking (Troll) and Eureka! are other races' racials, never known to the Orc. The on-use trinkets
-- (Weakness Analyzer 272438, Eye of the Beast 13968) are `use_items` (rule 13).
-- Filler (owner 2026-11-12, a player's report: "after putting my dots, Hekili wants me to spam Life Tap, even with full
-- mana"; owner: "Life tap is not a good filler"): wowsims's list ends `shadow_bolt` then an unconditional Life Tap;
-- `guard` "default #15" shows that Life Tap only under Shadow Bolt's cost, so never at full mana. In wowsims's build it
-- fires only when Shadow Bolt cannot be paid, so the guard moves neither the replay nor the loops
-- (docs/dev/wowsims-packs.md, Deviations by ruling).
-- Leveling (owner ruling 2026-10-21: no low-level filler): each list ends in Shadow Bolt then Life Tap under its cost,
-- so no bracket idles (worst 0.2 s at 10, 40 and 60; LIVE60 0.2).
-- Re-pin e5a9cd2a2d -> e4ef929e54 (0.9): the build, talents and gear are unchanged; the log moves on the Weakness
-- Analyzer's 6 min cooldown (was 90 s: one use in the fight, was two).
-- Re-pin e4ef929e54 -> ab0f00e4fc (owner L1396/L1397: follow wowsims): each build carries its own gear (wowsims #1048/#1070)
-- and every build is Orc (Blood Fury is the race's racial; the Human's logs are gone), so the request loses the Human
-- gear and Elixir of Firepower, and the Orc's Life Tap / regen are the world's seeds (Spirit 170, 1.2 a 0.1 s tick inside
-- the rule; warlock_world.lua).
-- Re-pin a4bb3482df -> 09ff1b358c (1.1.0 WLK, L2234): upstream (25beeb89) removed the pre-pull Headmaster's Charge,
-- swapped the trinket 18820 -> 272438 (the Weakness Analyzer, a `use_items` line in the cooldowns group, as `map` says),
-- and hid the single-target Immolate line (no Immolate on one target; the pack says `Omitted: ... hidden`). The
-- potion line is `OtherActionOffensivePotion` (unmapped, omitted: ledger L2238). Replay 0.835 (103) -> 0.827 (98),
-- floor 0.83 -> 0.82, traced: 17 misses at both, 5 fewer on-GCD decisions (the Immolate casts are gone from the log); 12 misses
-- are the oracle's second Searing Pain in the instant the first one's brand lands (the line reads the brand with
-- `includeReactionTime`, the gap-5 class: our client shows the aura on landing); rows and evidence in the replay spec header.
-- Re-pin 4348258107 -> f93a490633 (1.3.5): the build wears its Phase 1 gear; talents, options and rotation unchanged. Only the
-- cooldowns list's Life Tap moves, 42 -> 40%: 2600 mana's share of the larger pool (rule 22). Eye of the Beast is not worn any more.
-- The offensive potion (`OtherActionOffensivePotion`, omitted before) is Major Spellblasting Potion, the build's `offensivePotId`
-- 250937, since the key exists (REPIN-135-PRIEST): `map` names it.
return {
    class = "WARLOCK",
    pack = "Shadow Brand (wowsims.com)",
    spec = "demonology",
    name = "Shadow Brand",
    talentTree = "warlock",
    build = "ui/specs/warlock/dps/builds/demo_shadow_brand.build.json",
    -- no `gear`: the build carries its own since ab0f00e4fc, still at a4bb3482df (wowsims #1048; owner L1397)
    map = {
        ["item:272438"] = "use_items",
        ["item:13968"] = "use_items",
        OtherActionOffensivePotion = "major_spellblasting_potion",
    }, -- the Weakness Analyzer (ItemSparse 272438: a trinket, InventoryType 12)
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
    -- focus by role (docs/dev/wowsims-packs.md): tier 1 the proc lines, tier 2 the upkeep (the DoTs, the Banes, the
    -- curses, a debuff kept up); the cooldowns (Amplify Curse, the racials), the core casts and Life Tap none
    focus = {
        soul_fire = 1,
        searing_pain = 2,
        bane_of_doom = 2,
        bane_of_agony = 2,
        immolate = 2,
        corruption = 2,
        curse_of_the_elements = 2,
        curse_of_recklessness = 2,
        curse_of_weakness = 2,
    },
    -- the low-level behaviour (owner ruling 2026-10-21: no low-level filler), in the pack's description
    notes = {
        "Before the Demonic Brand talent, Searing Pain leads the list (its brand is never up), as wowsims's own list would.",
    },
    guard = {
        ["default #15"] = { expect = "life_tap", cond = "!action.shadow_bolt.known|mana.lo<action.shadow_bolt.cost" },
    }, -- the final Life Tap (header)
    leveling = {},
    -- extra (L1808, owner "Setting per line"; content outside wowsims's model, which never casts it): Death Coil's
    -- defensive key (the offensive line keeps death_coil) at or below 35%, each the def-int-beyond-wowsims review's
    -- default and a per-spec setting, shown in the Defensives display only while the player's health is read (rule 23).
    -- The Healthstone and healing potion lines come from the shared settings (rule 25).
    extra = {
        {
            first = true,
            line = "death_coil_defensive,if=health.known&health.pct<=settings.death_coil_defensive_health",
        },
    },
    settings = {
        death_coil_defensive_health = { default = 35, desc = "player health threshold, percent" },
    },
}
