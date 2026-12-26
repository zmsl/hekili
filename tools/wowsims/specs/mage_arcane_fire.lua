-- tools/wowsims/specs/mage_arcane_fire.lua (lane MAGE-AF, ledger L2360): Arcane Fire (wowsims.com)'s wowsims/forever
-- request and translation.
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever) ui/specs/mage/dps/presets.ts:139-146
-- (ArcaneFireBuild: :41 ArcaneFireTalents, :34 ArcaneFireAplPreset = apls/arcaneFireFill.apl.json, :28 RaidArcaneGear =
-- gear_sets/raidArcane.gear.json, :80-87 DefaultConsumables with the build's Scroll of Imbue Precision, :64-68
-- DefaultOptions) at the pin. As the other Mage recipes: Human (spec.ts names no race: the class's first), 100 ms
-- reaction time flat (the 1.0.0 request value, owner L2234 Q2; the preset's 150-350 ms range is not sent), 20 yd;
-- raid buffs and debuffs not sent.
-- Spec binding: the build is 32 Arcane points to 16 Fire (Pyroblast, Heating Up) and 3 Frost, and our active spec is
-- the tree with the most points, so the pack is Arcane's second; Arcane's default stays "Arcane (wowsims.com)" (Deep
-- Arcane: Incineration, Accelerant and Improved Flamestrike, no Pyroblast or Heating Up). Mage.lua's selector picks this
-- pack on an Arcane build with Heating Up.
-- Disagreements (P7; floor 0.92, first measurement), decisions on-GCD 0.923 (78) top [pyroblast -> arcane_missiles 3;
-- pyroblast -> arcane_blast 1; pyroblast -> arcane_wrath 1] (log times):
--   pyroblast -> arcane_missiles / arcane_blast / arcane_wrath (9.00, 30.00, 46.00, 68.00, 92.50): translation (rule 5
--   ignores includeReactionTime): the Pyroblast line reads Heating Up's stacks with the reaction time, so at the
--   instant the Heating Up Pyroblast lands and spends the three stacks (each row: "Completed cast {18809}", "stacks: 3
--   --> 0") wowsims reads the stacks 100 ms back and starts a second, 6 s hard Pyroblast; we read none and show the
--   next line.
--   scorch -> arcane_blast (19.50): an equality tie (mage_fire.lua's 52.00 class): the Arcane Blast aura (18 s from
--   3.00) has exactly the 1.5 s cast left as the 18.00 Blast lands, `remains<cast` false in wowsims, a hair under in
--   ours.
--   Found and fixed on the way (not a recipe matter): the replay read this build's casting regen as 0 (a full casting
--   share, Arcane Meditation 3/3 on Mage Armor, logs the same tick in and out of the rule; the casting tick read a float
--   bit over the idle one counted as a boost: tests/Game/harness/replay.lua manaRegen), so the belief regenerated
--   nothing while casting and showed Evocation five times (0.859 before).
-- In game: the last Arcane Blast line reads fight_remains (L1902), which is 3600 while the target's time to die is
-- unknown, so the Blast at high mana late in a fight shows only once that estimate exists; Scorch fills before it.
-- Worked (kit): Manaflare Regalia (the raid gear wears five pieces): Counterspell -5 s (3-piece), Arcane Power -60 s
-- (5-piece; the log casts it at 16.50 and 138.00). Major Mana Potion (the build's resource potion) under the Potions
-- toggle, off in the harness (the log drinks two: 16.50 +2230, 136.50 +1799). Prism of Duality's procs (1308131/2)
-- and Ignite (412538) are procs no key maps.
-- Re-pin 4348258107 -> f93a490633 (1.3.5, REPIN-135-MAGE): two Arcanum of Rapidity (2543) for Arcanum of Focus (2544) on head and legs (GCD
-- 1.47 s); upstream's default consumables gain Scroll of Greater Cryoblast (an explosive: autocast off the GCD three times in the
-- log; no key, so omitted) and Scroll of Cat Familiar (Intellect); the Major Mana Potion's line moves below the mana gem's. The
-- old request at the new pin parts from the old log at 68.83 only: Prism of Duality's rate went 2.8 -> 2.6 a minute and one
-- roll fails. Missile Barrage rolled at the cast at both pins (EV-0330 confirms it). Floor 0.92 -> 0.89 (0.892, 66 of 74): six
-- pyroblasts of the class above, two arcane_blast -> evocation (`mana.pct_lo<=10` on the floor under the potion's roll).
return {
    class = "MAGE",
    pack = "Arcane Fire (wowsims.com)",
    spec = "arcane",
    name = "Arcane Fire",
    talentTree = "mage",
    apl = "ui/specs/mage/dps/apls/arcaneFireFill.apl.json",
    player = {
        race = "RaceHuman",
        class = "ClassMage",
        gear = "ui/specs/mage/dps/gear_sets/raidArcane.gear.json",
        talentsString = "050205203100311531-525000012001-003",
        specKey = "mage",
        options = { classOptions = { defaultMageArmor = "MageArmorMageArmor" } },
        -- presets.ts DefaultConsumables (consumables_auto_gen.ts ids), the build's main-hand Scroll of Imbue Precision
        consumables = {
            flaskId = 13512, -- Flask of Supreme Power
            elixirIds = { 13454, 250348, 250341, 250329 }, -- Greater Arcane, the Whale, Greater Mageblood, the Phalanx
            foodId = 13933, -- Lobster Stew
            mhImbueId = 20750, -- Wizard Oil
            explosiveId = 277499, -- Scroll of Greater Cryoblast
            mhWeaponImbueId = 277502, -- Scroll of Imbue Precision
            resourcePotId = 13444, -- Major Mana Potion
            extraIds = { 277493 }, -- Scroll of Cat Familiar
        },
        profession1 = "Engineering",
        profession2 = "Tailoring",
        reactionTimeMs = 100,
        distanceFromTarget = 20,
    },
    map = { ["item:272438"] = "use_items" },
    focus = { arcane_missiles = 1, pyroblast = 1 }, -- by role (docs/dev/wowsims-packs.md)
    -- the list's filler is Scorch (learned at 22): Fireball fills before it (Frostfire's Fireball-until-Frostfire-Bolt,
    -- ruling R22); silent at 60
    leveling = { "fireball,if=!action.scorch.known" },
    -- extra (L1808, DEFX): the Mage packs' defensive lines and settings (mage_arcane.lua)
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
