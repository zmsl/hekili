-- tools/wowsims/specs/paladin_retribution_sof.lua (RP-PAL, the 1.0.0 re-pin; D3 "ship Ret Unsealed Wrath / Seal of
-- Fury"): Retribution Seal of Fury (wowsims.com)'s wowsims/forever request and translation.
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever) at a4bb3482df: the build is
-- builds/unsealed_wrath.siml (presets.ts DefaultBuild 'Unsealed Wrath': talents 050050002-503-05233011201301351, the
-- default gear, Human, Engineering and Blacksmithing, 100 ms, 25 yd, the consumables and buffs.siml), the list
-- apls/uw_sor_sof.apl.siml (presets.ts UwSorSofAplPreset 'Unsealed Wrath SoR/SoF'), the list spec.ts's simple rotation
-- picks for Unsealed Wrath with the Seal of Fury twist (spec.ts:147). Its own variables (Has assigned judgement true, Max
-- Seal of Fury Stacks 1, Max Seal of Righteousness Stacks 3) are what spec.ts writes for that twist once inputs.ts sets
-- the twist's stacks (TWIST_STACKS Fury: own 1, Righteousness 3).
-- Not the Retribution recipe's Seal of Command kick-start: this list never casts Seal of Command and opens Seal of
-- Righteousness itself (Should swap to SoR: Righteousness down and Fury down), so no `requires` and no seal `extra`.
return {
    class = "PALADIN",
    pack = "Retribution Seal of Fury (wowsims.com)",
    spec = "retribution",
    -- rule 14b as Retribution's: the openers move1 / move2 as APL sequences in the span before the first main-hand swing
    sequences = true,
    sequenceIf = {
        move1 = "window.before_first_swing.up",
        move2 = "window.before_first_swing.up",
    },
    name = "Retribution Seal of Fury",
    talentTree = "paladin",
    apl = "ui/specs/paladin/retribution/apls/uw_sor_sof.apl.siml",
    siml = "ui/specs/paladin/retribution/builds/unsealed_wrath.siml", -- talents, gear, race, professions, reaction time, distance, consumables, buffs
    -- the 1.1.0 re-pin keeps the a4bb request's flat timing over the 09ff build's ranges (owner L2234 Q2)
    timing = { reactionTimeMs = 100 },
    -- owner 2026-12-02 (L2035 Q2): the autocast item 284868 (Holy Hand Grenade of Alterac) is `use_items`
    -- Major Spellblasting Potion has a key since 1.3.5 (REPIN-135-PRIEST); this pack takes its line with its own class's
    -- re-pin, which drops this entry
    omitItems = { 250937 },
    map = { ["item:284868"] = "use_items" },
    -- by role (docs/dev/wowsims-packs.md): Hammer of Wrath's execute window and the twisted seals 1, Consecration 2
    focus = { hammer_of_wrath = 1, seal_of_fury = 1, seal_of_righteousness = 1, consecration = 2 },
    -- extra (L1808): Divine Shield and Lay on Hands as in the other Paladin packs (each a per-spec setting)
    extra = {
        { first = true, line = "divine_shield,if=health.known&health.pct<=settings.divine_shield_health" },
        {
            first = true,
            line = "divine_protection,if=health.known&health.pct<=settings.divine_protection_health&!action.divine_shield.known",
        },
        {
            first = true,
            line = "lay_on_hands,if=health.known&health.pct<=settings.lay_on_hands_health&!buff.divine_shield.up",
        },
    },
    -- (X4, Protection's owner ruling 2026-11-24) rule 13's low-health Stoneform waits while Divine Shield is up
    -- (L2164) and under Divine Protection before 34: the one shared aura, as Lay on Hands
    guard = { stoneform = "!buff.divine_shield.up" },
    settings = {
        divine_shield_health = { default = 20, desc = "player health threshold, percent" },
        divine_protection_health = {
            default = 20,
            desc = "player health threshold, percent; full immunity for 6 or 8 s without attacking, only before Divine Shield is learned",
        },
        lay_on_hands_health = { default = 15, desc = "player health threshold, percent" },
    },
}
