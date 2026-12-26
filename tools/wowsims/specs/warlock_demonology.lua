-- tools/wowsims/specs/warlock_demonology.lua (wowsims packs plan, Task 13): Demonology (wowsims.com)'s wowsims/forever
-- request and translation; wowsims's preset build "Demo (Fire Brand)" (presets.ts Builds).
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever)
-- ui/specs/warlock/dps/builds/demo_fire_brand.build.json (the build: race Orc, talents
-- 011-0305003201220301351-0050055003, the Imp out and the Succubus sacrificed (Touch of Fire), Demon Armor, curse
-- Elements, 32 Soul Shards, Engineering/Tailoring, 20 yd; its rotation, which is also wowsims's Auto rotation:
-- spec.ts:125 autoRotation) and presets.ts:9,18,27,89 (DEMO_FIRE_BRAND_APL, DemoFireBrandTalents, the Builds list's
-- first) at the pin. The build's own gear (#1048, owner L1397; was preraid.gear.json, central fix 27).
-- Spec binding: 31 Demonology points to 18 Destruction and 2 Affliction: Demonology's default.
-- Re-pin e2842f0a78 (Task 16): the build is now Human (Sesam's lists: Life Tap below 30% mana, Major Mana Potion and
-- Demonic Rune lines); the replay answers `fight_remains` from the log's length (R42, a replay-world assumption; in
-- game it reads 3600, gap AN, so the last-minute lines take the long-fight branch).
-- Disagreements (P7; floor 0.89, was 0.77), decisions on-GCD 0.897 (117) top [searing_pain -> life_tap 5; corruption
-- -> searing_pain 2; bane_of_agony -> searing_pain 1] (log times), 12 misses:
--   class A (6, t=32-45; R50, accepted limit): the Demonic Rune and Major Mana Potion refills are invisible to the
--   mana belief (gaps "Potion mana refill"; mana is secret in combat), so lo sits ~2800 under the truth for 20-40 s and
--   `life_tap,if=mana.pct_lo<30` fires.
--   class C (1, the first decision; R50, accepted limit): the pre-pull Soul Fire's doAtValue `-(castTime +
--   travelTime) x 0.9` does not fold (spellTravelTime), so the precombat hard cast is omitted.
--   the rest (5: 10.9 searing_pain -> corruption, 81.8 / 92.3 / 93.9 / 125.6): Searing Pain / Life Tap near-ties with
--   lo 32 under the truth, not traced one by one.
--   The measured top also has corruption -> searing_pain (2) and bane_of_agony -> searing_pain (1), the other way: untraced.
-- Omitted 2 -> 7 (dry.lua 10 before option D): petAttack, the pre-pull doAtValue (C), the move (R8: it reaches
-- Hellfire; the spec opts into Movement), two changeTarget (rule 20 absorbs the other three: option D), the APL's trinket 18820 (not worn) and the Major Spellblasting Potion
-- 250937; unitIsMoving dropped (Task 5), listed.
-- Known API deviations: the demon's attacks spend Demonic Brand's charges, unseen (the kit keeps
-- the brand its full 10 s); before the Demonic Brand talent the brand is never up, so `searing_pain,if=!debuff.
-- demonic_brand.up` leads the list (as wowsims's own list at that level would).
-- "Execute at" (35%) reads 0.35 (rule 8); wowsims's pet-spell cost 115 ("Firebolt cost") is kept verbatim (ruling W7).
-- Deviations: Berserking (Troll) and Eureka! are other races' racials, never known to the Orc. The on-use trinkets
-- (Weakness Analyzer 272438, Eye of the Beast 13968) are `use_items` (rule 13).
-- Filler (owner 2026-11-12, a player's report: "after putting my dots, Hekili wants me to spam Life Tap, even with full
-- mana"; owner: "Life tap is not a good filler"): wowsims's list ends `searing_pain` then an unconditional Life Tap, so
-- a Warlock below Searing Pain (18) was shown Life Tap at full mana. An `extra` Shadow Bolt (known at 1) goes before
-- that last Life Tap, and `guard` "default #14" shows the Life Tap only under Shadow Bolt's cost. In wowsims's build
-- Searing Pain (168 mana) is cheaper than Shadow Bolt and always castable above its cost, so neither line moves the
-- replay or the loops (docs/dev/wowsims-packs.md, Deviations by ruling).
-- Leveling (owner ruling 2026-10-21: no low-level filler): each list ends in Shadow Bolt then Life Tap under its cost,
-- so no bracket idles (worst 0.2 s at 10, 40 and 60; LIVE60 0.2).
-- Re-pin e5a9cd2a2d -> e4ef929e54 (0.9): the build, talents and gear are unchanged; the log moves on the Weakness
-- Analyzer's 6 min cooldown (was 90 s: one use in the fight, was two).
-- Re-pin e4ef929e54 -> ab0f00e4fc (owner L1396/L1397: follow wowsims): each build carries its own gear (wowsims #1048/#1070)
-- and every build is Orc (Blood Fury is the race's racial; the Human's logs are gone), so the request loses the Human
-- gear and Elixir of Firepower, and the Orc's Life Tap / regen are the world's seeds (Spirit 170, 1.2 a 0.1 s tick inside
-- the rule; warlock_world.lua).
-- Re-pin 4348258107 -> f93a490633 (1.3.5): the build wears its Phase 1 gear; talents, options and rotation unchanged. Only the
-- cooldowns list's Life Tap moves, 41 -> 40%: 2600 mana's share of the larger pool (rule 22). Eye of the Beast is not worn any more.
-- The offensive potion (`OtherActionOffensivePotion`, omitted before) is Major Spellblasting Potion, the build's `offensivePotId`
-- 250937, since the key exists (REPIN-135-PRIEST): `map` names it.
return {
    class = "WARLOCK",
    pack = "Demonology (wowsims.com)",
    spec = "demonology",
    name = "Demonology",
    talentTree = "warlock",
    build = "ui/specs/warlock/dps/builds/demo_fire_brand.build.json",
    -- no `gear`: the build carries its own since ab0f00e4fc, still at a4bb3482df (wowsims #1048; owner L1397)
    map = {
        ["item:272438"] = "use_items",
        ["item:13968"] = "use_items",
        OtherActionOffensivePotion = "major_spellblasting_potion",
    }, -- Headmaster's Charge 13937 unmapped (the worn staff, cast pre-pull: Shared Items.lua registers it, the line names it; lane gear-2), the Weakness Analyzer (ItemSparse 272438: a trinket, InventoryType 12)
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
        searing_pain = { 2, false },
        bane_of_doom = 2,
        bane_of_agony = 2,
        immolate = 2,
        corruption = 2,
        curse_of_the_elements = 2,
        curse_of_recklessness = 2,
        curse_of_weakness = 2,
    },
    -- the low-level behaviour, in the pack's description
    notes = {
        "Below level 18 (before Searing Pain) this priority fills with Shadow Bolt.",
        "Before the Demonic Brand talent, Searing Pain leads the list (its brand is never up), as wowsims's own list would.",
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
        ["default #14"] = { expect = "life_tap", cond = "!action.shadow_bolt.known|mana.lo<action.shadow_bolt.cost" },
    }, -- the final Life Tap (header)
    leveling = {},
    settings = {
        death_coil_defensive_health = { default = 35, desc = "player health threshold, percent" },
    },
}
