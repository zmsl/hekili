-- tools/wowsims/specs/mage_frost.lua (new packs, owner-approved 2026-11-12): Frost (wowsims.com)'s wowsims/forever
-- request and translation.
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever) at the pin: ui/specs/mage/dps/apls/frost.apl.json,
-- the Frost Incin talents 203205-3-053500031121331251 (presets.ts FrostIncinTalents; sim/mage/mage_test.go
-- FrostTalents: 12 Arcane, 3 Fire, 36 Frost), the old pin's gear p1Arcane.gear.json, Human (apply_defaults.ts: the class's
-- first), 100 ms reaction time, 28 yd.
-- Disagreements (P7; floor 0.93), decisions on-GCD 0.934 (57 of 61) top [frostbolt -> cone_of_cold 3; cone_of_cold ->
-- frostbolt 1] (log times):
--   frostbolt -> cone_of_cold (13.0, 43.5, 86.0): the kit adds Winter's Chill's stack at the Frostbolt's cast end,
--   wowsims at its hit 0.3 s later (13.30, 43.80, 86.30), so the belief reads 5/5 one bolt early (at 13.0 it also counts
--   the 8.29 miss, which the client does not show). A gap: an impact-time stack would close it (Mage.lua `chilled`).
--   cone_of_cold -> frostbolt (145.7): wowsims's mana gem at the same instant, its mana not believed at the instant (lo
--   914 under the truth): the shared gap CR (mage_frostfire.lua's 148.90).
-- Deviations: Blink (pre-pull #3) is omitted, its time an aura duration the translator does not fold, so Blink is not
-- registered; Winter's Chill's 20% a rank roll is unseen, so ranks 1-4 add a stack on every Frostbolt as rank 5 does
-- (the kit's shortcut; this build is 5/5); the kit declares Fire's regen starting point for Frost (Mage Armor's half
-- while casting, 14.56 mp5), which the out-of-combat read and the in-combat calibration replace, where the world runs
-- the log's pool (6348).
-- Loops (20 fights, seeds 1-20 / 21-40 / 41-60; the harness's seeded regen phase, 2026-11-13): agreement .996 / .998 /
-- .998, flicker 0 x3, heldReady 112 / 111 / 109.
-- Re-pin e2842f0a78 -> e4ef929e54 (lane mage 0.9, R6): the gear is the pin's default preraid.gear.json (so "the gear
-- p1Arcane.gear.json" above is the old pin's) and its trinket then the Weakness Analyzer 272438, mapped to `use_items`
-- (18820 before); Robe of the Archmage (item 14152, spell 18385) is a kit ability under the Potions toggle, emitted as
-- robe_of_the_archmage,use_off_gcd=1 before use_items; the world rolls Arcane Concentration at a sixth of its chance
-- at a channel's start and at each landed missile (wowsims 5ad9515c15).
-- Re-pin e4ef929e54 -> ab0f00e4fc (lane repin-ab0f-mage): preraid.gear.json's contents (wowsims #1085/#1090: Eye of
-- the Beast 13968 for the Weakness Analyzer 272438, main hand 22383, off hand 19315, Sorcerer's Regalia 3 -> 6
-- pieces (crown 226935, mantle 226936, sandals 226931 for 22267, 19050, 22231: set 1671's 4-piece Sudden Insight,
-- 200 mana at random on a cast (450554), unmodelled per owner L1396), enchants); APL and talents unchanged.
-- Re-pin a4bb3482df -> 09ff1b358c (1.1.0 MP): the APL, talents and gear are the same; the log's pool 6018 -> 6108 and its
-- regen tick moved. frostbolt -> cone_of_cold 1 (13.05; 43.5 and 86.0 gone); floor 0.98 kept (0.982, 55 of 56). A new
-- frostbolt -> evocation at 60.55 (wowsims's mana 5.8% against the 5% line, our lo at Frostbolt's 247 cost) was a helper
-- gap: the Frost world knew no Fire Blast, whose usable answer at 340 pins lo over the line (tests/Forever/wowsims_mage_spec.lua's
-- re-pin note).
-- Re-pin 4348258107 -> f93a490633 (1.3.5, REPIN-135-MAGE): the talents (Incineration 5 -> 3, Frost Channeling 1 -> 3:
-- Frostbolt 247 -> 221) and two Arcanum of Rapidity (2543) for Arcanum of Focus (2544) on head and legs (GCD 1.47 s); the
-- list is the same. Floor 0.98 -> 0.95 (0.952, 59 of 62): 10.28, 69.10 frostbolt -> cone_of_cold and 55.37 cone_of_cold -> frostbolt,
-- all Winter's Chill booked at the cast's end and not at the landing (tests/Forever/wowsims_mage_spec.lua's re-pin note).
-- LANDING-135: Winter's Chill lands with the bolt (Mage.lua `chilled`, `now_impact`): floor 0.95 -> 1.00 (62 of 62), the
-- disagreements above are gone.
return {
    class = "MAGE",
    pack = "Frost (wowsims.com)",
    spec = "frost",
    name = "Frost",
    talentTree = "mage",
    apl = "ui/specs/mage/dps/apls/frost.apl.json",
    player = {
        race = "RaceHuman",
        class = "ClassMage",
        gear = "ui/specs/mage/dps/gear_sets/preraid.gear.json",
        talentsString = "203205-3-053500031121331251",
        specKey = "mage",
        options = { classOptions = { defaultMageArmor = "MageArmorMageArmor" } },
        profession1 = "Engineering",
        profession2 = "Tailoring",
        reactionTimeMs = 100,
        distanceFromTarget = 28,
    },
    -- the preraid gear's on-use trinket: Eye of the Beast 13968 since ab0f00e4fc (wowsims #1085/#1090), the Weakness
    -- Analyzer 272438 before (still mapped: wowsims_trinket_spec)
    map = { ["item:272438"] = "use_items", ["item:13968"] = "use_items" },
    -- by role (docs/dev/wowsims-packs.md): Cone of Cold on five Winter's Chill stacks and Ice Lance (one Fingers of
    -- Frost charge while Frostbolt casts; 0 casts in wowsims's fight) are windows to catch (1); Ice Barrier, kept up for Frigid Power, is upkeep (2)
    focus = { cone_of_cold = 1, ice_lance = 1, ice_barrier = 2 },
    -- extra (L1808, owner "Setting per line"; content outside wowsims's model, which never casts it): Ice Block (a talent:
    -- silent without it) at or below 15%, each the def-int-beyond-wowsims review's default and a per-spec setting,
    -- shown in the Defensives display only while the player's health is read (rule 23). The Healthstone and healing
    -- potion lines come from the shared settings (rule 25).
    -- DEFX (owner decision 2026-12-03): Ice Barrier (the defensive key; a talent, silent without it; one cast per cooldown and buff,
    -- shared with the rotation key) at or below 60%, then Mana Shield (physical damage only on Forever; a 40% mana floor read
    -- on the lower bound, its drain is unmodelled) at or below 35%.
    extra = {
        { first = true, line = "ice_block,if=health.known&health.pct<=settings.ice_block_health" },
        {
            first = true,
            line = "ice_barrier_defensive,if=health.known&health.pct<=settings.ice_barrier_defensive_health&(!action.ice_barrier.known|!buff.ice_barrier.up)",
        },
        {
            first = true,
            line = "mana_shield,if=health.known&health.pct<=settings.mana_shield_health&!buff.mana_shield.up&mana.pct_lo>=40",
        },
    },
    settings = {
        ice_block_health = { default = 15, desc = "player health threshold, percent" },
        ice_barrier_defensive_health = { default = 60, desc = "player health threshold, percent" },
        mana_shield_health = {
            default = 35,
            desc = "player health threshold, percent; Mana Shield absorbs physical damage only and is shown at 40% mana or more",
        },
    },
}
