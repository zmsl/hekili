-- tools/wowsims/specs/druid_balance.lua (wowsims packs plan, Task 7): Balance (wowsims.com)'s wowsims/forever request
-- and translation.
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever) ui/specs/druid/balance/presets.ts:15
-- (StandardTalents, "Moonkin"), :57-61 (DefaultOptions), :95-100 (OtherDefaults) at the pin.
-- Replay (P7, Task 7b): decisions on-GCD 0.564 (n 55). Worked:
-- - Content: mana declares the five-second rule (22 a second outside it, none inside: the log's regen lines; the kit's
--   and the loop world's), Moonglow's and Improved Wrath's costs (Wrath 45, the log's), Innervate 5% of base mana (62).
-- 1. wrath -> false 14 (80-177 s, the mana floor): wowsims casts Wrath once regen reaches its 45; our belief
--    regenerates (22 a second outside the rule), but the simulation's forecast reads GetManaRegen's casting rate (the
--    mp5 part, 0) for every in-combat moment (Engine/Sim/State.lua `regen`: active_regen in combat), so no Wrath is
--    ever affordable and no icon shows. Shared gap R (not worked around): with the forecast reading the not-casting
--    rate outside the rule (a scratch edit), 0.818.
-- 2. wrath -> insect_swarm 4, 3. starfire -> moonfire 2: a DoT refresh decided a fraction of a second before the debuff
--    ends (Insect Swarm's 16 s with the build's Swarming Idol, Moonfire's 15 s, the log's): wowsims casts the filler
--    and refreshes after, our first icon is the refresh (the replay's casts land at their completion: no cast bars;
--    replay limit).
-- Since central fixes 12-15 (gap R closed): 0.855 (n 55), top [wrath -> insect_swarm 4; starfire -> moonfire 2;
-- starfire -> insect_swarm 1], all the DoT-refresh replay limit (2. above); LIVE L10 1.6, L40 1.4, L60 1.4 s (8.6 at
-- 60 before gap R's fix).
-- Since central fix 22 (the replay's cast bars: limit 2. gone): 0.909 (n 55), top [wrath -> insect_swarm 3;
-- starfire -> insect_swarm 1; wrath -> starfire 1]; LIVE L10 0.0, L40 0.0, L60 0.0 s. Mana: wowsims dips to 133 at
-- 41 s (Innervate at 41.18 s) and sits at the floor from ~73 s; ours dips to 57 at 48.4 s and from ~83 s, casting
-- slower: our world's Starfire is 3.5 s against wowsims's 2.5 s (the kit's Eclipse charge, unmodelled: gaps.md BE).
-- Re-pin e2842f0a78 (Task 10): the build's talents (presets.ts StandardTalents 5232220115501351--5053: Genesis 5 -> 2,
-- Reflection 3/3), the APL's pre-pull Wrath, Innervate at `(fight_remains>380&mana<70%)|(mana<40%&fight_remains>30)`,
-- Starfire rank 6 (9876, in the kit's copy) and its Eclipse/executing guard. Omitted 2 -> 2 (the two trinkets).
-- Disagreements (P7; floor 0.86), decisions on-GCD 0.861 (79) top [starfire -> innervate 3; wrath -> innervate 3;
-- wrath -> insect_swarm 2]:
--   * -> innervate (log 10.45-22.59: 8 of the 11 misses, the top's 6 and 2 more; with them 76/79 = 0.962, over the
--     0.909 base, so the drop is this line's alone): API-forced, gap AN: fight_remains reads
--     3600, so the `fight_remains>380&mana.pct_lo<70` branch holds once mana dips under 70% (the truth from 11.82 s;
--     10.45 s at 67.9% truth after Starfire's cost, 2756 -> 2520 of 3709); wowsims casts it at 24.86 s on the 40% branch.
--   wrath -> insect_swarm (36.73, 52.73): Insect Swarm lasts 16 s in wowsims's log (21.09 -> 37.09, 38.23 -> 54.23;
--     the old log's too) against the kit's 14 s at the time (the DB2's 12 s + Nature's Splendor's 2000 ms effect,
--     mask 2097152 = Insect Swarm's): the other 2 s are the build's Swarming Idol (272430, +2 s; R32), now modelled
--     (gear-aware, task #3); before that our belief showed the refresh 2 s early (wrath -> insect_swarm 3 in the
--     base's top).
--   Next (1): wrath -> starfire 55.73: the kit's Wrath grants Eclipse at its cast end; the 52.73 Wrath missed (no proc).
--   LIVE L10 0.2, L40 0.2, L60 0.2 s. The ready-time row (tests/Forever/helpers/wowsims.lua M.READY) 17 -> 22 real:
--   the new log's 79 decisions (42 Wraths, was 28 of 55), 17 of the 22 a Wrath at the mana floor (cost class).
-- Owner deviation R20a (2026-11-04) kept only wowsims's low-mana Innervate branch: an unknown fight length read as a
-- long one (gap AN), so the `fight_remains>380` branch fired under 70% mana in every fight. Retired by X2 (L1885 D5):
-- the line is wowsims's again, its 380 s claim guarded by `fight_remains_known` (apl.lua rule 10), so with the time
-- unknown it reads R20a's `mana.pct_lo<40&fight_remains>30`, and with a live estimate wowsims's whole line.
-- Disagreements (P7; floor 0.93), decisions on-GCD 0.937 (79) top [wrath -> insect_swarm 3; wrath -> starfire 2]
-- (the 8 Innervate misses gone; the rest were behind them):
--   wrath -> insect_swarm (19.59, 36.73, 52.73): Insect Swarm's 16 s (4.23 -> 20.23 in the log too), the idol's,
--     above (gone since task #3).
--   wrath -> starfire (11.82, 55.73): wowsims's Wrath that missed (the 10.45 cast, Miss at 12.82; the 52.73 cast, Miss
--     at 55.23) grants no Eclipse; the kit grants it at every Wrath's cast end, so we show Starfire. The hit roll can't
--     be forecast: a replay limit.
--   LIVE L10 0.2, L40 0.2, L60 0.2 s; ready-time median 0.260 (22 real), the M.READY ceiling 0.71 -> 0.26.
-- Gear-aware (task #3; floor 0.97): the replay wears the request's gear (ws.gear), the Swarming Idol's 16 s Insect
-- Swarm; decisions on-GCD 0.975 (79) top [wrath -> starfire 2] (the 3 wrath -> insect_swarm gone); LIVE L10 0.2,
-- L40 0.2, L60 0.2 s; ready-time median 0.260 (22 real, never 5 -> 2), M.READY kept.
-- Re-pin ab0f00e4fc -> a4bb3482df (RP-DRU, owner Q2 L2035): a new list of 29 lines (Hurricane at 3+ enemies, Starfire
-- under Revelation and Wrath otherwise, Read Ley Line then two Wraths, the DoT refresh), the siml build (its `player`
-- table dropped), `hitCapped = false` (the log's Wrath miss at 52.10 s), Headmaster's Charge (13937) pre-pull by its
-- own key (lane gear-2); the Major Spellblasting Potion (250937) omitted (a potion, ledger L2120). Dreamstate replaced Moonfury
-- in the tree; Starfire's cast follows Starlight Wrath (16814). The belief prices a heard Starfire at its own rank
-- (`cast_id`: wowsims casts rank 6, 236.25 mana). Replay 0.918 (90/98), floor 0.91: 5 early Innervates (the
-- Wildheart 5-piece's random mana procs 27782, the Demonic Rune's floor), two same-instant DoT fades, one hasted
-- Wrath end; timing real 0.
-- Re-pin a4bb3482df -> 09ff1b358c (DRU-110, 1.1.0): upstream's new list (e844d950, caad7f63: runes under 70% mana,
-- Innervate under 40%, Hurricane at 5+ (4 with both DoTs), Moonfire in its last 2.5 s, 4-target Moonfire / Insect Swarm,
-- Starfire under Eclipse with `is_casting`, else Wrath); Dark and Demonic Rune lines by TR-A (gaps 3, 4). Replay 0.845
-- (82/97), fresh floor 0.84. Recorded deviation (Fable F1 ruling, ledger L2237): the Starfire line's
-- `include_reaction_time=true` on Eclipse is not honoured, so we show Starfire the moment Eclipse is up (owner rule: game
-- accuracy over wowsims) where wowsims casts one more Wrath after its modelled 100 ms reaction: 10 wrath -> starfire
-- rows, one at each in-combat Eclipse gain (13.98 ... 165.44; the list is in tests/Forever/wowsims_druid_spec.lua).
-- Honouring it is an owner option (about 0.95). Other misses: 3 early Innervates (mana lo under the truth: the
-- Wildheart 5-piece's random procs, L1397, and the rune's roll floor) and 2 starfire -> moonfire (same-instant DoT fade).
-- Re-pin 09ff1b358c -> 4348258107 (DRU-120, 1.2.0): request, list and pack lines unchanged. wowsims now drinks its
-- potion and rune before Innervate (179.10), so the early-Innervate rows run from 95 s: replay 0.510 (50/98), floor
-- 0.51 with the cause (Fable low-resource-test-ruling.md: the line stays on the mana floor); the bands (library-on)
-- replay 0.867, floor 0.86, guards Balance (tests/Forever/wowsims_druid_spec.lua).
-- Re-pin 4348258107 -> f93a490633 (REPIN-135-DRUID, 1.3.5): upstream's defaults wear the Phase 1 gear (two Arcanums of
-- Rapidity: a 1.427 s GCD); the list is unchanged, and Eye of the Beast's own line goes with the trinket (a player who
-- wears it still gets it from `use_items`). Replay 0.860 (86/100), floor 0.51 -> 0.86; with the bands 0.870, floor 0.87.
-- Disagreements: wrath -> starfire 11 (the Eclipse-reaction deviation, L2237), starfire -> moonfire 2 (the same-instant
-- DoT fade), starfire -> innervate 1 (the mana floor; not with the bands).
-- Both potion rows since (ROUND-FIX): Major Mana Potion under 80% mana, else Major Spellblasting Potion (the log drinks the
-- latter at 0.48, the former at 121.59); off the GCD, so no decision moves. The replay's world has the log's haste
-- (5.08%) and its Starfire rank 6.
return {
    class = "DRUID",
    pack = "Balance (wowsims.com)",
    spec = "balance",
    name = "Balance",
    talentTree = "druid",
    siml = "ui/specs/druid/balance/defaults.siml",
    -- the 1.1.0 re-pin keeps the a4bb request's flat timing over the 09ff build's ranges (owner L2234 Q2)
    timing = { reactionTimeMs = 100, channelClipDelayMs = 100 },
    executePhase = "execute_phase",
    -- Headmaster's Charge (13937, the build's worn staff) needs no map: Shared Items.lua registers it, so the pre-pull
    -- line names it (lane gear-2; a pre-pull `use_items` offered the longest-cooldown trinket instead).
    -- the build's resourcePotId 13444 and offensivePotId 250937
    map = {
        OtherActionResourcePotion = "major_mana_potion",
        OtherActionOffensivePotion = "major_spellblasting_potion",
    },
    -- spellIsHitCapped (Wrath): the build is not spell-hit capped against the level 63 target; the a4bb log's Wrath
    -- misses (52.10 s) show it
    hitCapped = false,
    focus = { moonfire = 2, insect_swarm = 2, starfire = 1 }, -- by role (docs/dev/wowsims-packs.md); Starfire on Eclipse 1
    -- wowsims's sim starts in Moonkin Form (its list never casts it): the form first, once known (a talent, 40)
    levelingFirst = { "moonkin_form,if=!buff.moonkin_form.up" },
    -- extra (L1808, owner "Setting per line"; content outside wowsims's model, which never casts it): Barkskin at or below
    -- 50%, each the def-int-beyond-wowsims review's default and a per-spec setting, shown in the Defensives display
    -- only while the player's health is read (rule 23). The Healthstone and healing potion lines come from the shared
    -- settings (rule 25).
    extra = {
        { first = true, line = "barkskin,if=health.known&health.pct<=settings.barkskin_health" },
    },
    settings = {
        barkskin_health = { default = 50, desc = "player health threshold, percent" },
    },
}
