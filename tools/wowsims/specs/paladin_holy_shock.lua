-- tools/wowsims/specs/paladin_holy_shock.lua (new packs, owner-approved 2026-11-12): Holy Shock (wowsims.com)'s
-- wowsims/forever request and translation.
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever) at the pin (a4bb3482df): builds/holy_shock.siml
-- (talents 05025210221001--0523330110130035, 21 Holy / 30 Retribution, Seal of Command, a two-hander, gear
-- holy_shock.gear.siml, Engineering and Blacksmithing, Human, its consumables and buffs: Demonic Rune and Major Mana
-- Potion are the pack's demonic_rune and major_mana_potion lines), the list ui/specs/paladin/retribution/apls/
-- holy_shock.apl.siml.
-- Spec binding: Retribution's second pack, picked by the talents (Paladin.lua's `holy_shock` selector: Retribution the
-- most points and Holy Shock taken), as wowsims's own Retribution page picks this list (spec.ts `holyShock`). Its Seal
-- setting starts at Seal of Command (Paladin.lua's per-pack default).
-- Disagreements (P7; floor 0.98): 0.985 (65) top [seal_of_command -> consecration 1] (log 22.0: the 10 s seal refresh one
-- poll late); tests/Forever/wowsims_paladin_spec.lua.
-- Deviations: the item swaps (precombat itemSwap, the mcp_swap group: wowsims swaps a Manual Crowd Pummeler in) are
-- omitted, so the request's gear stays on; the move_to_melee sequence of a group reference and autocast are omitted (the
-- pack's `# Omitted:` lines; the None opener, move to melee 2, is carried, SET-D3); wowsims casts and logs Holy Shock as
-- rank 3's damage row 25902 (the DB2's 20930 is a dummy the server turns into 25902 or the heal 25903), so the map names
-- 25902 and the replay renames it to the kit's 20930 (wowsims_paladin_spec.lua's `alias`, tests/Game/harness/replay.lua).
-- Loops (20 fights, seeds 1-20, LuaJIT default): agreement .976, flicker 0 (oracle 4.17/min), heldReady 47, loOver 4
-- (tests/Forever/helpers/pack_gate.lua's row and its cause).
return {
    class = "PALADIN",
    pack = "Holy Shock (wowsims.com)",
    spec = "retribution",
    -- (SET-D3) rule 14b as Retribution's: wowsims's None opener (move to melee 2: Consecration once in its range) as an
    -- APL sequence in the span before the first main-hand swing; the Crusader opener (move to melee) casts a group, omitted
    sequences = true,
    sequenceIf = { move_to_melee_2 = "window.before_first_swing.up" },
    name = "Holy Shock",
    talentTree = "paladin",
    apl = "ui/specs/paladin/retribution/apls/holy_shock.apl.siml",
    siml = "ui/specs/paladin/retribution/builds/holy_shock.siml", -- talents, gear, race, professions, reaction time, distance, consumables, buffs
    -- the 1.1.0 re-pin keeps the a4bb request's flat timing over the 09ff build's ranges (owner L2234 Q2)
    timing = { reactionTimeMs = 100 },
    -- 25902: Holy Shock rank 3's damage row (DB2: 20930 is a dummy the server turns into 25902 or the heal 25903), the
    -- ID wowsims casts and logs; the kit's holy_shock (its ranks 1311606, 20473, 20929, 20930)
    -- Major Spellblasting Potion has a key since 1.3.5 (REPIN-135-PRIEST); this pack takes its line with its own class's
    -- re-pin, which drops this entry
    omitItems = { 250937 },
    map = { [25902] = "holy_shock" },
    -- (SET-D2) with no assigned judgement wowsims casts the selected seal once at -1.5 s; its list is the fight's
    -- too, so rule 1's pre-pull guard is not on it: this guard keeps the pre-pull call from recasting over a seal
    -- stoneform (X4, Protection's owner ruling 2026-11-24): rule 13's low-health Stoneform waits while Divine Shield is up
    -- (L2164) and under Divine Protection before 34: the one shared aura, as Lay on Hands
    guard = {
        ["precombat #4"] = { expect = "groupReference", cond = "!seal_up" },
        stoneform = "!buff.divine_shield.up",
    },
    -- by role (docs/dev/wowsims-packs.md): Hammer of Wrath's execute window 1, the seal and Consecration kept up 2
    focus = { hammer_of_wrath = 1, seal_of_righteousness = 2, consecration = 2 },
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
    },
    settings = {
        divine_shield_health = { default = 20, desc = "player health threshold, percent" },
        divine_protection_health = {
            default = 20,
            desc = "player health threshold, percent; full immunity for 6 or 8 s without attacking, only before Divine Shield is learned",
        },
        lay_on_hands_health = { default = 15, desc = "player health threshold, percent" },
    },
}
