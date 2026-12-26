-- tools/wowsims/specs/mage_fire.lua (wowsims packs plan, Task 12): Fire (wowsims.com)'s wowsims/forever request
-- and translation.
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever) ui/specs/mage/dps/presets.ts:17,21,31-35
-- (FireAplPreset, FireTalents, DefaultOptions), :37-41 (OtherDefaults), the old pin's gear p1Arcane.gear.json (the spec's
-- default, spec.ts:82) and ui/features/settings/model/apply_defaults.ts:68,97 (spec.ts names no race: the class's
-- first, Human, ui/sim/player/classes/capabilities_auto_gen.ts:65; the reaction time the UI defaults to, 100 ms) at
-- the pin.
-- Disagreements (P7; floor 0.84), decisions on-GCD 0.841 (63) top [fire_blast -> evocation 2; fireball ->
-- arcane_missiles 2; fireball -> evocation 2] (since 0ce5d1a4; first measured 0.794, floor 0.79):
--   Was first (log 13.50, 70.41, 76.41), fire_blast -> fireball: the decision falls the instant Fire Blast's 6 s
--   cooldown ends; the standing not-ready flag pushes the ready time to now + CD_PROBE (0.5 s; Families/Casts.lua
--   OnSettle). Since 0ce5d1a4 the replay's cooldown end is the log's timestamp and these three agree; the loops still
--   show the push (central).
--   fire_blast -> evocation (44.41, 53.41; with fireball / pyroblast / arcane_missiles -> evocation at 38.91-51.91: 6
--   of 12): API-forced and a shared gap: the belief holds its lower bound (est = lo) about 1200-1800 under the truth and
--   reads Evocation's 10%: Master of Elements refunds 30% of a crit's cost (25 refunds of 45-118 in the log; crits are
--   unseen and mana is secret in combat), and the mana gem's restore is not believed (mage_arcane.lua's shared gap).
--   fireball -> evocation (45.91, 48.91): the same lower-bound belief as fire_blast -> evocation.
--   fireball -> arcane_missiles (18.01, 80.91): translation (rule 5 ignores includeReactionTime): Missile Barrage
--   procs at the Fireball's completion, read by wowsims 100 ms later (mage_arcane.lua).
-- Checked (Task 14 review): Heating Up's rule is wowsims's (talents_fire.go:184-232: a stack on a crit of Fireball,
-- Frostfire Bolt, Fire Blast or Scorch; Fire Blast one more on any hit; Pyroblast spends every stack unless Presence of
-- Mind made it instant), as the world's.
-- Worked (P6, world and kit): the replay's procs (Fireball's and Pyroblast's DoT parts are GCD-0 Casting lines {10151 /
-- 18809, Tag: 1}: the belief priced each as another cast); the worlds' character trainer-taught (wowsims casts Fireball
-- rank 11, 395 mana); the world's pools and regen the log's (6168; 29.13 a second, half of it while casting); Evocation's
-- tick (mage_arcane.lua). Evocation is never clipped in this fight.
-- Evocation's clip: wowsims clips Evocation at >= 99% mana (its channelSpell interruptIf); the pack's lines carry it
-- (`interrupt_if=mana.pct_lo>=99`, translator rule 24, L1748). The world clips the channel when the loop's driver
-- presses another spell during it (the engine moved off it, L1752), and the clip ends Evocation's buff there.
-- autocastOtherCooldowns (rule 13): the trinket (`use_items`; Eye of the Beast 13968 since the ab0f00e4fc re-pin, 272438 on e4ef929e54, 18820 on e2842f0a78, 19339 before), Combustion and the
-- mana gem, off the GCD. Rule 12 drops Read Ley Line (mage_arcane.lua); Ignite (412538) and the missiles' 10274 are
-- procs no key maps.
-- Re-pin e2842f0a78 (Task 10): the build's talents (presets.ts FireTalents 0502052001001-55500001230133031-003), the
-- new list (pre-pull Pyroblast, an Arcane Blast line), the gear's trinket the Talisman of Ephemeral Power (18820).
-- Omitted 1 -> 0 (the trinket, mapped).
-- Disagreements (P7; floor 0.97), decisions on-GCD 0.974 (78) top [fireball -> arcane_blast 1; fireball -> scorch 1]:
-- 70.50, a replay limit (line position): the Fireball's Casting is line 9 of [70.50], so its decision falls 7.5e-6 s
-- past the timestamp (replay.lua's per-line offset) while Fire Blast's cooldown end is pinned to 67.50 + 6: remains
-- just under 3, `cooldown.fire_blast.remains>=action.fireball.cast` false where wowsims's 3 = 3 is true, so the
-- Scorch filler. 87.00, untraced: the Arcane Blast aura (400573) gained on line 5 of [70.50] and the decision on line
-- 2 of [87.00] leave about 1.5 + 3.5e-6 s, so `remains<cast` should read false as wowsims's does; ours chose
-- arcane_blast, so the believed aura or its cast differs by more than the offset (not an equality edge).
-- Worked (world): the kit list gains arcane_blast (mage_world.lua).
-- Flicker (replay 0 -> 2.66/min): at each Fire Blast cooldown end the belief's cooldown probe push (CD_PROBE,
-- Families/Casts.lua) freezes its believed wait at 0.50 for two polls; the GCD ends first and the closing Scorch filler
-- shows one poll (fire_blast 0.50, 0.50 -> scorch, every 6 s cycle): central, gaps.md CQ, fixed by Task 10b (R21).
-- Focus: the closing Scorch line is the filler, untiered (`{ 2, false }`; the first line is the upkeep).
-- LIVE L10 0.0, L40 0.2, L60 6.0 s (was 12.6: the new list's Arcane Blast line).
-- Re-pin e2842f0a78 -> e4ef929e54 (lane mage 0.9, R6): the gear is the pin's default preraid.gear.json (so "the gear
-- p1Arcane.gear.json" above is the old pin's) and its trinket then the Weakness Analyzer 272438, mapped to `use_items`
-- (18820 before); Robe of the Archmage (item 14152, spell 18385) is a kit ability under the Potions toggle, emitted as
-- robe_of_the_archmage,use_off_gcd=1 before use_items; the world rolls Arcane Concentration at a sixth of its chance
-- at a channel's start and at each landed missile (wowsims 5ad9515c15).
-- Re-pin e4ef929e54 -> ab0f00e4fc (lane repin-ab0f-mage): preraid.gear.json's contents (wowsims #1085/#1090: Eye of
-- the Beast 13968 for the Weakness Analyzer 272438, main hand 22383, off hand 19315, Sorcerer's Regalia 3 -> 6
-- pieces (crown 226935, mantle 226936, sandals 226931 for 22267, 19050, 22231: set 1671's 4-piece Sudden Insight,
-- 200 mana at random on a cast (450554), unmodelled per owner L1396), enchants); APL and talents unchanged.
-- Re-pin 4348258107 -> f93a490633 (1.3.5, REPIN-135-MAGE): Fire Blast's line asks for its cooldown at 200 ms or less
-- (upstream d7b01535b2: `fire_blast,if=cooldown.fire_blast.remains<=0.2`); two Arcanum of Rapidity (2543) for Arcanum of Focus (2544) on head and legs (GCD 1.47 s).
-- Floor 0.96 -> 0.97 (0.974, 74 of 76): 32.82 arcane_missiles -> arcane_blast, 139.41 fireball -> scorch (the pool at Fireball's cost).
return {
    class = "MAGE",
    pack = "Fire (wowsims.com)",
    spec = "fire",
    name = "Fire",
    talentTree = "mage",
    apl = "ui/specs/mage/dps/apls/deepFire.apl.json",
    player = {
        race = "RaceHuman",
        class = "ClassMage",
        gear = "ui/specs/mage/dps/gear_sets/preraid.gear.json",
        talentsString = "0502052001001-55500001230133031-003",
        specKey = "mage",
        options = { classOptions = { defaultMageArmor = "MageArmorMageArmor" } },
        profession1 = "Engineering",
        profession2 = "Tailoring",
        reactionTimeMs = 100,
        distanceFromTarget = 20,
    },
    -- the preraid gear's on-use trinket: Eye of the Beast 13968 since ab0f00e4fc (wowsims #1085/#1090), the Weakness
    -- Analyzer 272438 before (still mapped: wowsims_trinket_spec)
    map = { ["item:272438"] = "use_items", ["item:13968"] = "use_items" },
    focus = { pyroblast = 1, scorch = { 2, false }, arcane_missiles = 1 }, -- by role (docs/dev/wowsims-packs.md)
    leveling = {},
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
