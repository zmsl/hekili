-- tools/wowsims/specs/shaman_elemental.lua (wowsims packs plan, Task 14): Elemental (wowsims.com)'s wowsims/forever
-- request and translation.
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever) ui/specs/shaman/elemental/builds/default.build.json
-- at the pin: the player (Troll before the re-pin, Windshaper Skyborne at e2842f0a78; talents
-- 5500331023001351-053002001-053, gear, options) and the rotation, wowsims's Auto list for the build.
-- Disagreements (P7; floor 0.93: decisions on-GCD 0.937 of 95 on the first clean run, 0.853 before the translator's
-- multidot, central fix 28):
-- 1. "lightning_bolt -> searing_totem" (3, log 112.68-122.38): central (ranks; deviation until central fix 30): wowsims
--    down-ranks (`castSpell` Lightning Bolt rank 8, 10392, 144 mana, at mana < 20%) and the translator keys every rank
--    as the ability (rule 5), which the kit prices at its top rank (198), so at ~150 mana Searing Totem (170) is the
--    sooner wait. Deviation: the pack shows the top rank.
-- 2. "earth_shock -> lightning_bolt" (2, log 80.18 and 101.18): central (travel time): wowsims spends Revelation when
--    a Lightning Bolt, Lava Burst or Earth Shock lands (1 s after the cast; a miss keeps it), the kit at the cast's end,
--    so at a Lava Burst cast's end our state has it gone while wowsims's Earth Shock still reads it.
-- 3. "searing_totem -> flame_shock" (1, log 124.58): central (the mana belief): the Major Mana Potion at 124.55 is a
--    refill the secret-mana belief does not credit (nor Demonic Rune's), so Searing Totem (170) reads unaffordable and
--    the cheaper Flame Shock (Convection's 153) is the sooner wait; lo sits up to 2286 under the truth after them.
-- Re-pin e2842f0a78 (Task 11; floor 0.93 -> 0.92, ruling R26): decisions on-GCD 0.928 (97) top
-- [earth_shock -> lightning_bolt 3; lightning_bolt -> searing_totem 3; flame_shock -> searing_totem 1] (base 0.957
-- (92): lightning_bolt -> searing_totem 4). The build is now Windshaper Skyborne (was Troll), its list puts Elemental
-- Mastery and the racial lines on Flame Shock's DoT; Greater Blessing of Wisdom at 2, the top rank (R25).
--   earth_shock -> lightning_bolt (log 53.44, 73.07, 80.42): central, gaps.md "Travel time" (core belief): the Lava
--   Burst completing at 53.44 spends Revelation (gained 52.49) at its cast end in our belief; wowsims spends it at the
--   landing, so its Earth Shock at 53.44 still reads it. New at the re-pin (0 at base): the new build's casts.
--   lightning_bolt -> searing_totem (112.83, 117.19, 121.75): class 1 above (gap BL, rank 8 at 144 mana).
--   flame_shock -> searing_totem (109.06): the same low-mana phase: our mana belief sits under the truth (at-cost
--   lo-truth -388.7; the poll's lo was not dumped: plausibly the rank-8 Lightning Bolts, 144 in wowsims, read at the top
--   rank's 198), so Flame Shock (170.8) reads unaffordable. Without the three travel-time misses 93 of 97 (0.959, the base).
-- Deviation: multidot (Flame Shock) keeps the DoT on the current target only (the header's `# Deviation:` line).
-- Worked: the shaman world's Elemental distance 20 yd (the build's), its mana and regen from the 0.9 log (5950; 31.31
-- a second casting with Mana Spring Totem's buff, 45.62 outside the five-second rule; the kit's seeds likewise: no
-- decision moved), the Troll's Berserking in the world's MAP (unused since). Windshaper Skyborne has no race file:
-- its Skysight is movement only (no regen mod, unlike the High Order's Read Ley Line); the shared Wind Blessed is
-- +2% cast speed in wowsims (Lightning Bolt 2.0 s -> 1.961 s in the log). The Blood Fury and Berserking lines stay
-- silent (other races'). The Weakness Analyzer (item 272438) is `use_items` (rule 13; as Shadow and Affliction).
-- Omitted 1 -> 0.
-- Re-pin 0.7 (4b0030a44b, lane shaman): Lava Burst is gone from the game (owner, 2026-11-07; the sim dropped it at
-- 4fe09d45b7 and Call of Thunder 16120 took its talent slot), so the kit, the world and the pack have none, and
-- disagreements 2 (Revelation spent at a Lava Burst's landing) and the Lava Burst clauses of the 4 above are gone.
-- The list: Water Shield and the Weakness Analyzer after Mana Tide Totem, Chain Lightning also on a single target at
-- mana >= 40% without Elemental Mastery up, Fire Nova after it, Earth Shock single-target only; Chain Lightning costs
-- 245/360/425/495 (was 145..315). The disagreements above are re-counted at the floors step.
-- Levels (P8; learn_shaman.lua regenerated with the Elemental kit's ranks): L10 0.0, L40 0.0, L60 5.0 s, no leveling
-- line needed. The spells the DB2 lacks (Lava Burst rank 4, 1326047; Elemental Mastery, 16166) still count as learned
-- at level 1, so the lower brackets can press them early (the check's limit, docs/dev/wowsims-packs.md).
-- Re-pin 0.9 (e4ef929e54, lane repin-shaman-09): the request and the pack's lines are unchanged; the log moves with
-- upstream's Searing Totem cadence (an attack every 2.425 s, the first at 2.2 s: 91a36310d6, its Tag 1 rows are no
-- choice), the spell resistance constant 8L + 19 (dffbd4b05a) and the Weakness Analyzer's on-use cooldown (90 s -> 6
-- min in the item db: one use a fight, the ~91 s one gone). The shaman world's Elemental mana and regen follow this
-- log (5950; 26.31 a second casting without Mana Spring Totem's buff, 31.31 with it, 45.62 outside the five-second
-- rule; the kit's seeds likewise, spirit 14.31 and mp5 26.31): no replay decision moved.
-- Re-pin 1.1.0 (09ff1b358c, lane sha-110, L2234): single-target Chain Lightning whenever Lightning Mastery is down (no
-- Clearcasting term), the Revelation Earth Shock line gone (the `focus` row for it is moot), a Dark Rune line beside
-- the Demonic Rune (TR-A). Kit: Lightning Mastery 120 s, Call of Thunder -50% mana on Lightning Bolt / Chain Lightning
-- (the log prices rank 10 at 99, Chain Lightning 222.75). The Shield setting (owner 2026-12-12): `chosen`, rule 31.
-- Re-pin 1.2.0 (4348258107, lane SHA-120, L2339): the siml's new character (talents 3500331023101351-04-053150001001
-- with Water Shield 408510 and Mana Tide Totem 16190, Phase 1 gear, 5080 mana, Major Spellblasting Potion 250937 as an
-- autocast item: unmapped, `# Omitted: default #7`, a ledger row). Water Shield in combat only with Shield Refresh
-- (owner 2026-12-18; `refresh` below). Replay (base 1.000 (104) at 09ff): 0.962 (106), top lightning_bolt ->
-- mana_tide_totem 3, chain_lightning -> mana_tide_totem 1, all in 55.20-61.20, before wowsims's own Mana Tide at 65.09:
-- the line reads lo at the running cast's end (`mana.pct_lo<50`), lo 404 under the truth (2582 / 2986 at 55.20): three
-- Water Shield globes (305: a chance, on the top only) and the Demonic Rune's roll over the booked floor (102), less the
-- replay's 0.1 s regen step (lo 2.9 over the stepped truth). The kit prices the log's lower ranks (Flame Shock rank 5,
-- Strength of Earth Totem rank 4) at their own cost (cast_id) and Mana Tide's 363 lumps every 3 s (wowsims: 121 a second).
-- Re-pin 1.3.5 (f93a490633, lane REPIN-135-SHAMAN): two Arcanum of Rapidity (4.04% cast speed), the list unchanged; Major
-- Spellblasting Potion has its line now. Replay 0.944 (108): lightning_bolt / flame_shock -> mana_tide_totem 3 (as above),
-- three ties the faster casts bring (tests/Forever/wowsims_shaman_spec.lua).
return {
    class = "SHAMAN",
    pack = "Elemental (wowsims.com)",
    spec = "elemental",
    name = "Elemental",
    talentTree = "shaman",
    -- Re-pin ab0f00e4fc (lane repin-ab0f-shaman; the list below is that pin's, superseded by the siml line): default.build.json (renamed from testing.build.json): new gear,
    -- main-hand imbue 20750 (was 20749), an extra elixir 250335, distance 20, Eye of the Beast 13968 as the on-use
    -- trinket; the list's variables inlined (Fire Nova above Elemental Mastery; Chain Lightning only at mana.pct_lo >
    -- 40 without Elemental Mastery up, no multi-target branch; Earth Shock on Revelation at any target count).
    -- Elemental Focus also rolls once per Lightning Overload launch (sim/shaman/talents_elemental.go): the world does.
    -- Re-pin a4bb3482df (lane rp-sha): the build is defaults.siml (a .siml build, parsed by the pinned CLI), not a build
    -- json: recast_totems group, Elemental Mastery / Blood Fury / Berserking / Chain Lightning on 2+ targets, Fire Nova
    -- under the cooldowns, single-target Chain Lightning on Clearcasting, in-combat Water Shield hidden; Headmaster's Charge
    -- 13937 worn, cast before the pull (unmapped: Shared Items.lua registers it, the line names it; lane gear-2).
    siml = "ui/specs/shaman/elemental/defaults.siml",
    -- the Shield setting (owner 2026-12-12; the translator's rule 31): the pre-pull Water Shield becomes the chosen shield's
    -- line (Water by default: the build's), and the same lines follow Mana Tide Totem in combat (Water's under `refresh`)
    chosen = {
        setting = "shield",
        what = "shield",
        default = "water",
        order = { "water", "lightning" },
        candidates = { water = "water_shield", lightning = "lightning_shield" },
        -- Water Shield is a Restoration talent on Forever, Lightning Shield baseline (owner 2026-12-13): Water, else Lightning
        fallback = {
            from = "water",
            to = "lightning",
            note = "lightning_shield: stands in for water_shield while Water Shield is not known (a talent on Forever); wowsims has no such fallback.",
        },
        replace = "water_shield",
        after = "mana_tide_totem",
        -- owner 2026-12-18 (SHA-120): Water Shield in combat only with Shield Refresh on (off by default, "so it matches
        -- wowsims": its in-combat line is commented out) and mana under the threshold, 20 by default: wowsims's own "mana
        -- is short" number in the same list (`lightning_bolt_rank8 if current_mana_percent < 20%`)
        refresh = {
            value = "water",
            toggle = "shield_refresh",
            threshold = "shield_refresh_threshold",
            read = "mana.pct_lo",
            default = 20,
        },
    },
    -- the 1.1.0 re-pin keeps the a4bb request's flat timing over the 09ff build's ranges (owner L2234 Q2)
    timing = { reactionTimeMs = 100 },
    -- the build's resourcePotId 13444, Major Mana Potion; the Weakness Analyzer (ItemSparse 272438: a trinket) as
    -- Shadow and Affliction map it
    map = {
        OtherActionResourcePotion = "major_mana_potion",
        ["item:272438"] = "use_items",
        ["item:13968"] = "use_items",
    },
    -- by role (docs/dev/wowsims-packs.md): Flame Shock upkeep, Earth Shock on Revelation; Chain Lightning, Lightning
    -- Bolt and the AoE lines rotational; the totems none (the user, 2026-10-21)
    focus = { flame_shock = 2, earth_shock = 1 },
}
