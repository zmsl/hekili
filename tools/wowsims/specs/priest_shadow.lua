-- tools/wowsims/specs/priest_shadow.lua (wowsims packs plan, Task 14): Shadow (wowsims.com)'s wowsims/forever
-- request and translation.
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever) ui/specs/priest/dps/builds/testing.build.json
-- (the Shadow Testing build: Human, talents 00530200103-3-50042201251312051 at a4bb3482df, its rotation the spec's default,
-- presets.ts:12 ROTATION_PRESET_DEFAULT) at the pin. The request takes the build's `player` whole (race, gear,
-- consumables, options, reaction 100 ms, channel clip delay 100 ms, 20 yd); its raid buffs and debuffs are not sent.
-- Disagreements (P7; floor 1.00), first run decisions on-GCD 0.859 (85) top [mind_flay -> shadow_word_death 5;
-- devouring_plague -> mind_blast 3; devouring_plague -> mind_flay 2] (and devouring_plague -> shadow_word_death 2):
--   all kit: wowsims's spell data (build 70450) gives Devouring Plague a 24 s and Shadow Word: Death an 18 s category
--   cooldown, the DB2 at 70338 60 s and 15 s; the log recasts Devouring Plague 24.5-26 s apart (log 3.0, 29.0, 55.0,
--   79.5) and Shadow Word: Death 18.3 s apart at the least (wowsims casts Mind Flay at log 39.7, 16.8 s after the 22.9
--   one, where our 15 s read it ready). Fixed in Priest.lua (the Mage lane's ruling M9 precedent: wowsims's newer data
--   where its log casts it; in-game checks): decisions on-GCD 1.000 (85), no disagreement left.
-- Re-pin e2842f0a78 (Task 11): decisions on-GCD 1.000 (85) before and after, no disagreement. The build moves four gear
-- slots; its Greater Blessing of Wisdom `1` is rank 1 (25894), so the request sends `2`, the top rank 25918 (R25);
-- the hidden Starshards line now compares spellExpectedDpet (still hidden, omitted). Omitted 4 -> 4.
-- Re-pin 4b0030a44b (0.7 lane priest): talents 00530300103-3-50042201251302051 (Improved Mind Blast 4, Twilight Focus 3
-- in the Holy tree, Martyrdom out); the Night Elf's Elune's Light and the Gnome's Eureka! lines are gated on the GCD
-- and on Shadow Word: Pain / Devouring Plague having 10 s (Eureka! 8 s) left, no longer on the clock (5ba44c16f6);
-- default #11 (Starshards vs Mind Flay on spellExpectedDpet) is no longer `hidden` but still omitted (CN5: the
-- translator does not support spellExpectedDpet; owner question). Binding Heal (left the game) is out of the kit.
-- Re-pin a4bb3482df (RP-SMALL): Mental Strength 2 (was 3), Silence 1 (15487, a Shadow talent), pool 5596 (was 4846), the
-- log's pre-pull tick 2.706 (was 2.838) and its Dark Inspiration tick 2.881; the loop world follows (priest_world.lua
-- max 5596, mp5 part 27.06, talents). Headmaster's Charge 13937 (worn staff, cast at -3) is named by its key (gear-2).
-- Worked (P8): Smite fills below Mind Flay (a talent: the L10 bracket idled 8.0 s on Mind Blast's cooldown); the world's
-- Shadow character knows Smite (P9.4), silent at 60.
-- Mind Flay's channelSpell.interruptIf (MF3: clip at its third tick) is its line's interrupt_if (translator rule 24,
-- L1748); with three ticks to a channel it is the channel's own end, so no decision moves (1.000).
-- Deviations: the Dark Sac variable reads `mana.current<=2000` (absolute, as wowsims): the belief answers its floor on the secret
-- pool; the line is for an Undead build (Dark Sacrifice is the Undead's), never this Human one. The replay's mana belief
-- runs about 1000 under the truth after the Demonic Rune and Major Mana Potion (rule 13 lines; the replay emits no cast
-- for an item's use: the Mage lane's shared gap); no decision reads it here.
-- Re-pin 09ff1b358c (1.1.0 MP): flip only; the replay and floors are identical (same log casts). Upstream's
-- `# cast vampiric_embrace` and `# strict_sequence(cast inner_focus, cast starshards)` are comments there: the
-- `use_vampiric_embrace` and `inner_focus_starshards` settings (off by default) generate them (extra, seqSwap below).
-- The replay's Human build knows no Starshards, so its identity is vacuous for `inner_focus_starshards`: there it rests
-- on the seqSwap's `when` being false at the default and on priest_shadow_options_spec's Night Elf run.
-- Omitted (a4bb: hidden entries #10 Vampiric Embrace, #12 the Inner Focus -> Starshards sequence) and #11 (Starshards on
-- its expected damage: spellExpectedDpet, unsupported since the re-pin un-hid it). Race lines: the Troll's pre-pull Shadowguard (`action.shadowguard.known`), the Night Elf's
-- Elune's Light and the Gnome's Eureka! (wowsims's variables: at the old pin `time=3|time>=N|known`, now the GCD and the DoTs' time left, see Re-pin 4b0030a44b), the Undead's Dark Sacrifice: each
-- silent for another race (the engine skips an unknown action). The Cooldowns group is not empty: use_items and eye_of_the_beast.
-- Re-pin 4348258107 -> f93a490633 (REPIN-135-PRIEST, 1.3.5): Phase 1 gear and a reordered list (upstream 73b7c4c3b6): a
-- second Shadow Word: Pain line keeps it on up to five targets (multidot, rule 17: with Recommend Target Swaps), Major
-- Mana Potion waits for 25% mana (50% with two or more enemies), the racials, potions and trinkets moved into one
-- Cooldowns group, and Shadowform is cast at -60 s only. Replay 1.000 (84); preShadowform is off (below): with it on wowsims
-- presses Shadowform inside the form, a press that leaves it in the client, and the belief rightly priced every spell
-- without it (0.976, agreement 0.929 against 0.971). From -1.5 s on the log is the same with either.
-- Major Spellblasting Potion (250937) has a key since this pin (decision 6: Hekili_Shared's Consumables.lua, under
-- Potions); its line's condition is the target's type, read from the client (`readMobType`, `varRead` below).
-- Omitted at f93a490633: Potion of Elemental Purging (250954, precombat #1 and cooldowns #7: elementals only), the hidden
-- Vampiric Embrace and Inner Focus -> Starshards entries (#7, #9; settings below), Starshards on its expected damage (#8).
-- Kit notes (owner rulings on the kit task): mana regen is declared from this build's log (one value per class); talent max ranks stay at the DB2's Era values where wowsims differs (per-rank lookups
-- clamp to wowsims's last value).
return {
    class = "PRIEST",
    pack = "Shadow (wowsims.com)",
    spec = "shadow",
    name = "Shadow",
    talentTree = "priest",
    siml = "ui/specs/priest/dps/defaults.siml",
    -- the 1.1.0 re-pin keeps the a4bb request's flat timing over the 09ff build's ranges (owner L2234 Q2)
    timing = { reactionTimeMs = 100, channelClipDelayMs = 100 },
    -- the fight starts out of Shadowform, so its pre-pull cast at -60 s (new at this pin) is a press the client allows:
    -- upstream's option starts it in the form as well, and the client's Shadowform cast in the form leaves it
    classOptions = { preShadowform = false },
    -- wowsims holds the potion against an elemental until Potion of Elemental Purging's buff is up. We have no key for that
    -- potion (omitted below), so against an elemental the line stays silent
    readMobType = true,
    varRead = {
        ["Spellblasting Potion"] = {
            why = "the potion is not suggested against an elemental (wowsims: there only with Elemental Purging up); in"
                .. " dungeons and raids the game hides the target's type, and it is.",
            value = { ["not"] = { val = { targetIsMobType = { mobType = "MobTypeElemental" } } } },
        },
    },
    map = { ["item:272438"] = "use_items" }, -- Headmaster's Charge 13937 unmapped (the worn staff, cast in the pre-pull at -3: Shared Items.lua registers it, the line names it; lane gear-2), the Weakness Analyzer (ItemSparse 272438: a trinket, InventoryType 12)
    -- Ruling P5: the content focus picks (no retired list): the DoT upkeep and Inner Focus
    focus = { shadow_word_pain = 2, devouring_plague = 2, inner_focus = 1 },
    -- before Mind Flay (a Shadow talent): Smite fills while Mind Blast and the DoTs wait; silent once Mind Flay is known,
    -- and so at 60
    leveling = { "smite,if=!action.mind_flay.known" },
    -- owner 2026-11-07: Starshards by user preference replaces spellExpectedDpet default #11 (wowsims casts Starshards when
    -- its expected damage per execution time beats Mind Flay's and Mind Blast is 4 s or more from ready; the translator
    -- cannot compute the first term, CN5). The player's `prefer_starshards` setting (off by default, so the default pack is
    -- wowsims's without it) stands for it; upstream's second condition is kept.
    -- extra (L1808, owner "Setting per line"; content outside wowsims's model, which never casts it): Power Word: Shield on
    -- yourself (refused under Weakened Soul) at or below 50%, each the def-int-beyond-wowsims review's default and a
    -- per-spec setting, shown in the Defensives display only while the player's health is read (rule 23). The
    -- Healthstone and healing potion lines come from the shared settings (rule 25).
    extra = {
        { first = true, line = "power_word_shield,if=health.known&health.pct<=settings.power_word_shield_health" },
        -- owner L1808: Desperate Prayer, Dwarf priests only (its `known`), 40% (the review's proposal)
        { first = true, line = "desperate_prayer,if=health.known&health.pct<=settings.desperate_prayer_health" },
        -- 1.3.5 (decision 3 of the re-pin, the controller for the owner): upstream's list casts Shadowform before the pull
        -- only, so a Priest who left the form in a fight would no longer be told; the old list's line, where it stood. It
        -- never fires in wowsims's fight
        { before = "call_action_list", line = "shadowform,if=!buff.shadowform.up" },
        {
            before = "mind_flay",
            line = "starshards,if=settings.prefer_starshards&(!action.mind_blast.known|cooldown.mind_blast.remains>=4)",
        },
        -- owner 2026-12-12 (L2234, MP): upstream's commented `# cast vampiric_embrace` between Shadow Word: Death and
        -- Starshards (defaults.siml:106 at 09ff1b358c), behind the player's `use_vampiric_embrace` (off by default, so the
        -- default pack shows none); before the Inner Focus line, which leads the sequence that follows it in wowsims, so
        -- after Shadow Word: Death and before every Starshards
        {
            before = "inner_focus",
            line = "vampiric_embrace,if=settings.use_vampiric_embrace&!debuff.vampiric_embrace.up",
        },
    },
    -- owner 2026-12-12 (L2234, MP): upstream's commented `strict_sequence(cast inner_focus, cast starshards)` (defaults.siml:110
    -- at 09ff1b358c) in place of the live (Inner Focus, Mind Flay), behind the player's `inner_focus_starshards` (off by
    -- default: the pack is wowsims's live line) and only with Starshards (the Night Elf racial) and Inner Focus known. On:
    -- Inner Focus is cast only when Starshards is ready, Starshards follows it, and Mind Flay needs no Inner Focus.
    seqSwap = {
        inner_focus = {
            member = 2,
            to = "starshards",
            when = "settings.inner_focus_starshards&action.starshards.known&action.inner_focus.known",
            -- Inner Focus is off the GCD, so the engine shows it while a GCD runs, ahead of the on-GCD lines above Starshards
            -- (a free Shadow Word: Pain instead): on, it waits until Starshards is the next pick, i.e. it is ready, both DoTs
            -- are up and neither Mind Blast nor Shadow Word: Death is ready by the GCD's end
            -- (each read guarded, rule 6: tools/check_pack_levels.lua reads the recipe's text as written)
            first = "(!action.starshards.known|cooldown.starshards.ready)"
                .. "&(!action.shadow_word_pain.known|debuff.shadow_word_pain.up)"
                .. "&(!action.devouring_plague.known|debuff.devouring_plague.up)"
                .. "&(!action.mind_blast.known|cooldown.mind_blast.remains>gcd.remains)"
                .. "&(!action.shadow_word_death.known|cooldown.shadow_word_death.remains>gcd.remains)"
                -- and the Vampiric Embrace line above it has nothing to cast (it is one of Inner Focus's free spells)
                .. "&(!action.vampiric_embrace.known|(!settings.use_vampiric_embrace|debuff.vampiric_embrace.up))",
        },
    },
    settings = {
        -- owner 2026-12-12 (L2234, MP): registered by hand in Priest.lua, off by default (the extra and seqSwap lines read them)
        use_vampiric_embrace = { default = false, desc = "Shadow recommends Vampiric Embrace, set by the player" },
        inner_focus_starshards = { default = false, desc = "Inner Focus goes with Starshards, set by the player" },
        power_word_shield_health = { default = 50, desc = "player health threshold, percent" },
        desperate_prayer_health = { default = 40, desc = "player health threshold, percent" },
    },
}
