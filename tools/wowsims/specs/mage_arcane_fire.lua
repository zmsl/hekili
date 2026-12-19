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
-- Arcane, no Fire talent past Incineration). Mage.lua's selector picks this pack on an Arcane build with Heating Up.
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
            mhWeaponImbueId = 277502, -- Scroll of Imbue Precision
            resourcePotId = 13444, -- Major Mana Potion
        },
        profession1 = "Engineering",
        profession2 = "Tailoring",
        reactionTimeMs = 100,
        distanceFromTarget = 20,
    },
    map = { ["item:272438"] = "use_items" },
    focus = { arcane_missiles = 1, pyroblast = 1 }, -- by role (docs/dev/wowsims-packs.md)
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
