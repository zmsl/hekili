-- tools/wowsims/specs/paladin_retribution.lua (wowsims packs plan, Task 9): Retribution (wowsims.com)'s wowsims/forever
-- request and translation.
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever) at the pin (a4bb3482df): the build
-- builds/unsealed_wrath.siml (talents 050050002-503-05233011201301351 as the request writes them, Unsealed Wrath with
-- Seal of Command, Human, Engineering and Blacksmithing, its consumables and buffs: Demonic Rune and Major Mana Potion
-- are the pack's demonic_rune and major_mana_potion lines, the explosive 284868 is `use_items` below), the list
-- ui/specs/paladin/retribution/apls/default.apl.siml. The pack's `# Omitted:` lines list what is dropped (the item
-- swaps, the pre-pull move, the unmapped autocast items, the mcp_swap group).
-- Disagreements (P7; floor 0.96): 0.970 (66) top [consecration -> hammer_of_wrath 1 (log 187.0); consecration ->
-- seal_of_command 1 (107.7)]; tests/Forever/wowsims_paladin_spec.lua. Live idle (nothing useful to cast): L10 8.4, L40
-- and L60 6.4 (the Seal of Command -> Righteousness swap waits for the next Judgement, in phase with Consecration;
-- wowsims idles 6.5 s the same way at other seeds; the spec's comment).
-- Leveling (R41, owner policy: no filler for filling's sake; a line is a real ability cast for a genuine need). Below
-- Twist of Light (wowsims plays no seal line there): Seal of Command when it is down; Seal of Righteousness, before it,
-- when it is down or has less than two GCDs left (`remains<gcd.max*2`: one competing GCD plus about half a second of
-- reaction; Judgement is off the GCD). The kit's Judgement does not consume the seal, so this threshold alone decides
-- the recast. Exorcism is unusable off Undead/Demon (the kit refuses it).
return {
    class = "PALADIN",
    pack = "Retribution (wowsims.com)",
    spec = "retribution",
    -- rule 14b (windows design v6 10.3, Phase 3; L1374): move1 / move2 as APL sequences (was the class's Lua windows).
    -- wowsims runs each until the move ends in melee, where the first main-hand swing lands: `sequenceIf` keeps that
    -- span (L898: `window.before_first_swing.up`, the class's Lua window on PLAYER_SWING), and closes a sequence the
    -- swing cut short (the move_to_melee list is no longer walked in melee).
    sequences = true,
    -- SET-D2: move3 (Judgement alone, wowsims's opener with no assigned judgement) runs in the same span
    sequenceIf = {
        move1 = "window.before_first_swing.up",
        move2 = "window.before_first_swing.up",
        move3 = "window.before_first_swing.up",
    },
    name = "Retribution",
    talentTree = "paladin",
    apl = "ui/specs/paladin/retribution/apls/default.apl.siml",
    siml = "ui/specs/paladin/retribution/builds/unsealed_wrath.siml", -- talents, gear, race, professions, reaction time, distance, consumables, buffs
    -- the 1.1.0 re-pin keeps the a4bb request's flat timing over the 09ff build's ranges (owner L2234 Q2)
    timing = { reactionTimeMs = 100 },
    -- owner 2026-12-02 (L2035 Q2): the autocast item 284868 (Holy Hand Grenade of Alterac, the build's explosive, a 1 s
    -- cast) is `use_items`; the Everlook Pathcarver (274759) left the gear at a4bb3482df
    -- Major Spellblasting Potion has a key since 1.3.5 (REPIN-135-PRIEST); this pack takes its line with its own class's
    -- re-pin, which drops this entry
    omitItems = { 250937 },
    map = { ["item:284868"] = "use_items" },
    -- by role (docs/dev/wowsims-packs.md); the Twist of Light seals (1) open
    focus = { hammer_of_wrath = 1, seal_of_command = 1, seal_of_righteousness = 1, consecration = 2 },
    -- The Twist of Light lines need the talent (wowsims's Auto rotation picks this APL by it): without it they swap the
    -- seals every GCD (seen again at the re-pin in the L20-L35 worlds, which know Seal of Command without its talent).
    requires = { seal_of_command = "twist_of_light", seal_of_righteousness = "twist_of_light" },
    -- Not wowsims (no fight of its reaches it): the twist's kick-start. With Unsealed Wrath and Seal of Command,
    -- wowsims's Should refresh SoC needs an Echo of Righteousness and Should refresh SoR three Echoes of Command, so
    -- neither fires until one of the two seals is up; wowsims's opener (Move to melee) casts Seal of Command, but it
    -- runs only from out of Crusader Strike's range (its build pulls from 25 yd). A fight that starts in melee (or one
    -- whose first swing closes the opener before its seal, R16) would never cast either: the live loop idled 86 s
    -- from the Crusader seal's end. Seal of Command when neither is up, once the Crusader's Judgement is out (or no
    -- seal is up at all); a genuine need (no damage seal), R41. Silent while either seal is up.
    -- extra (L1808, owner "Setting per line"; content outside wowsims's model, which never casts it): Divine Shield (its
    -- usable check refuses it under Forbearance) at or below 20%; Lay on Hands (all Paladin specs, the controller's
    -- L1808 default; drains all mana) at or below 15%, each the def-int-beyond-wowsims review's default and a per-spec
    -- setting, shown in the Defensives display only while the player's health is read (rule 23). The Healthstone and
    -- healing potion lines come from the shared settings (rule 25).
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
        {
            before = "seal_of_command",
            -- the other abilities' reads guarded (rule 6, tools/check_pack_levels.lua): an unlearned Seal of
            -- Righteousness is not up, an unlearned Judgement never cooling
            -- (SET-D2) the Seal choice holds it as wowsims's Use Seal of Command holds its own seal lines
            line = "seal_of_command,if=settings.seal!='righteousness'&talent.twist_of_light.enabled"
                .. "&talent.seal_of_command.enabled&!buff.seal_of_command.up"
                .. "&(!action.seal_of_righteousness.known|!buff.seal_of_righteousness.up)"
                .. "&(!seal_up|(action.judgement.known&cooldown.judgement.remains>0))",
        },
    },
    leveling = {
        -- (SET-D2) the Seal choice: Righteousness keeps Seal of Righteousness up once Seal of Command is known too
        "seal_of_command,focus=2,if=settings.seal!='righteousness'&!talent.twist_of_light.enabled&!buff.seal_of_command.up",
        "seal_of_righteousness,focus=2,if=(!action.seal_of_command.known|settings.seal='righteousness')"
            .. "&buff.seal_of_righteousness.remains<gcd.max*2",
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
