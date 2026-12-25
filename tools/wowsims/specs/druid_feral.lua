-- tools/wowsims/specs/druid_feral.lua (wowsims packs plan, Task 7): Feral (wowsims.com)'s wowsims/forever request
-- and translation.
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever) ui/specs/druid/feralcat/presets.ts:19
-- (DefaultOptions), :31-37 (OtherDefaults), :109 (CatTalents, "Monocat") at d33930d040; the re-pin (e2842f0a78) moves the
-- APL to apls/adaptive.apl.siml (presets.ts:9, :65-68 JVMES_APL "Adaptive Cat", spec.ts:79 the default rotation;
-- 2250 lines); the gear moves to gear_sets/cat.gear.siml (it was pre_raid.gear.json) (presets.ts:11, spec.ts:65).
-- Replay (re-pin e2842f0a78, Movement on): decisions on-GCD 0.916 (76/83), flicker 1.33/min (oracle 0.00). The
-- request follows the preset build (Tauren, 25 yd, CatTalents); assumeBleedActive only moves wowsims's own damage for
-- Feral (no Feral line reads druid_bleed_active). The Rip line's "two Blood Frenzy points with Shifting Power" read
-- `action.shifting_power.known` under R52 until central-talents registered Shifting Power as a Forever talent (Druid.lua's
-- talent table, 1322605); it now reads `talent.shifting_power.enabled` (the build takes it: 1322605=1@2).
-- Misses (log times), none content: 21.25 shred -> rip and 39.88 shred -> faerie_fire (energy is secret: the belief's
-- lo 3.2 and 1.0 under the truth at Rip's 62 threshold and Shred's 42 cost); 140.38 shred -> rip (Rip fades in the
-- instant wowsims Shreds); 19.25 shifting_power -> shred (a not-ready flag 0.05 s before the ready pushes it to now +
-- CD_PROBE: shared); 111.89 shifting_power -> shred (mana 687 against the 684 cost: the belief's mana near cost,
-- shared); 162.38 shred -> faerie_fire (after the missed 160.88 Faerie Fire: the belief holds Faerie Fire ready about
-- 0.1 s after every cast, kit or belief undetermined; a scalar 6 clears it in scratch); 15.04 innervate -> cat_form
-- (a 0.04 s tie at the Innervate powershift, pre-existing).
-- Owner deviation R69 (2026-11-06; L86): wowsims's "Drop Prowl for this opener" drops Prowl at once solo (its Ravage
-- opener needs another druid's Faerie Fire, tag -1, never known solo). The owner: recommend the optimal opener; a
-- player who cannot get behind the target simply does not press Ravage. So the pack has no Prowl cancel line
-- (`condition = { cancel_buff = false }`): while Prowl is up and the target in range (wowsims's Ravage line, with the
-- Movement gating) Ravage is the first icon; wowsims's Faerie Fire line above it (a cast breaks Prowl) waits while
-- Prowl is up (`guard`). Prowl ends when Ravage lands or the player attacks; the list then runs as wowsims's. The
-- pre-pull Prowl and Dash stay. Not yet checked in game.
-- Owner deviation Claw vs Shred (2026-11-11; L597, L599, L601-L603): solo, the mob attacks the player, who then cannot
-- be behind it, and Claw r2 (140% + 39 for 40 energy with Ferocity 5/5) out-damages Shred r2 (200% + 32 for 60) per
-- energy unless Shredding Attacks (16966, -6 a rank) has 2+ ranks; under Clearcasting both are free and Shred's 200%
-- wins. Every Shred line takes `guard.shred`: from behind (`settings.behind`, the class's "Always Behind" option, or
-- the target not attacking us: `target.is_targeting_player`, a secret or unknown answer false) and Shredding Attacks
-- 2+ or Clearcasting. The Claw line's `!action.shred.ready` becomes the other cases, and it fires at Claw's cost, not
-- Shred's (`condition.claw`). The replay world says the target attacks someone else (wowsims stands behind) and the
-- build has 3/3, so the replay sees wowsims's lines.
-- Content kept from the old pin: the forms', Shifting Power's and Innervate's costs are percent of base mana (1244 at
-- 60); Shredding Attacks 3 points (Shred 42); the Howling Idol (272427, aura 1291059) takes 0.5 s off Shifting Power;
-- the Wolfshead Helm (8345, aura 17768) adds energy to Shifting Power; wowsims refunds 80% of a dodged strike's energy.
-- Translation gaps: Thistle Tea (selectedConjured), potions, sapper charges, item swaps, autocastOtherCooldowns (GAP
-- 14: no class cooldown lost). Time to die is unknown on Forever (3600), so the `fight_remains` lines read a long fight
-- (API-forced).
-- Re-pin e4ef929e54 (0.9): the talents follow the new preset CatTalents (presets.ts:71, Rend and Tear 5/5; owner L1154
-- (4)). The idol branches resolve to the kit's auras (Idol of Ferocity 27851, Idol of the Dream 446212; the request
-- wears neither).
-- Re-pin ab0f00e4fc (wowsims #1087, "feral-apl-simplify"): the adaptive APL is one flat list at every enemy count (no
-- 2/3-target groups, no target swaps, no other target's read), with shared tuning: Shifting Power at 53 energy or
-- less, Ferocious Bite pooling to 75 energy (60 at 5 combo points, 45 under Clearcasting). The 0.9 owner deviation
-- L1169 (omit the 2/3-target group calls) and CN24 (other-target reads) have nothing left to apply to: gone. Claw: two
-- adjacent lines (`condition.claw`, re-derived on the new lines).
-- Re-pin ab0f00e4fc -> a4bb3482df (RP-DRU): `bleed_immune` (the player's setting, hand-registered beside Always
-- Behind), "Preferred Rip CP" for the old Rip CP variable, the Blood Frenzy pooling CP gone; the new constants (Rake
-- minimum fight left, the Blood Frenzy 1/2 Bite energies, the bleed-immune Bite, the Ferocity and Howling builder
-- energies, the Howling Shifting Power energy, low mana, the mana cooldowns' fight left) are settings; the Howling
-- cooldown cutoff stays the literal 8 (FABLE-FOR-OWNER D3: it only tells the idol's 7.5 s from 8 s)
-- (tools/wowsims/settings/druid.lua). `condition.claw` re-derived. Replay 0.978 (89/91), floor 0.97; timing real 6
-- (rip 78.14: the Wildheart set's random energy proc 27784, not modelled, owner L1397).
-- Re-pin a4bb3482df -> 09ff1b358c (DRU-110, 1.1.0): upstream adds Dark Rune (20520, the shared dark_rune key, TR-A gap 4)
-- beside Demonic Rune; nothing else in the list moved. Replay 0.966 (85/88), floor 0.96: the new log's fight; misses
-- 32.25 innervate -> cat_form (the powershift tie), 31.25 shred -> rake (same-instant Rake fade), 169.25 shifting_power
-- -> rake (mana at the 684 cost: the belief's mana near cost, shared).
-- Re-pin 09ff1b358c -> 4348258107 (DRU-120, 1.2.0): request, list and pack lines unchanged; the log's energy now
-- comes in stretch lines (e592b30a0e). Replay 0.966 (85/88), the base's reading, floor 0.96 holds.
-- Re-pin 4348258107 -> f93a490633 (REPIN-135-DRUID, 1.3.5): request, list, pack lines and log unchanged. The Guardian lists
-- it runs in Bear Form gain Guardian's two lines for more than one target (druid_guardian.lua).
return {
    class = "DRUID",
    pack = "Feral (wowsims.com)",
    spec = "feral",
    name = "Feral",
    talentTree = "druid",
    apl = "ui/specs/druid/feralcat/apls/adaptive.apl.siml",
    player = {
        race = "RaceTauren",
        class = "ClassDruid",
        gear = "ui/specs/druid/feralcat/gear_sets/cat.gear.siml",
        talentsString = "050021-53200032123012125001-055",
        specKey = "feralCatDruid",
        options = { assumeBleedActive = true },
        profession1 = "Engineering",
        profession2 = "Enchanting",
        reactionTimeMs = 250,
        distanceFromTarget = 25,
    },
    executePhase = "execute_phase",
    map = {},
    -- Faerie Fire's armor reduction is an exclusive effect (one slot with Curse of Recklessness: wowsims
    -- sim/core/debuffs_generated_test.go TestGeneratedCurseOfRecklessnessAndFaerieFireDoNotStack): rule 10
    exclusive = { [9907] = true },
    condition = {
        -- owner deviation R69 (header): no Prowl cancel line; Prowl ends when Ravage lands or the player attacks
        cancel_buff = false,
        -- Claw vs Shred (header): wowsims's two adjacent Claw lines (rule 7 keys a condition by action, so both take
        -- this one: adjacent lines of one action are their conditions' OR, so it is `(A)|(B)`): A, the Claw builder of
        -- a build without Shredding Attacks, as generated; B, "Claw can replace Shred" (the APL variable, inlined here)
        -- with `!action.shred.ready` -> the cases the Shred guard refuses and `energy.lo>=action.shred.cost` ->
        -- `energy.lo>=action.claw.cost`, then the line's own `energy.lo>=action.claw.cost`; the rest as generated
        -- (re-derive both on a re-pin: translate with this key removed, take the first Claw line's condition and the
        -- `v_claw_can_replace_shred` value, each without the movement gate)
        claw = "(((!action.cat_form.known|buff.cat_form.up)&!talent.improved_shred.enabled&energy.lo>=action.claw.cost&variable.v_paid_builder_fits_the_energy_pool))|(((!(settings.bleed_immune&combo_points.current>=settings.bleed_immune_bite_cp)&(!action.cat_form.known|buff.cat_form.up)&(!action.shred.known|(!settings.behind&target.is_targeting_player|talent.improved_shred.rank<2&!buff.clearcasting.up))&(!action.shred.known|energy.lo>=action.claw.cost)&(buff.clearcasting.up|!(((!action.cat_form.known|buff.cat_form.up)&talent.predatory_discipline.enabled&((talent.primal_fury.enabled&combo_points.current>=settings.bite_min_cp_blood_frenzy)|(!talent.primal_fury.enabled&combo_points.current>=settings.bite_min_cp))&((talent.primal_fury.enabled&(!action.rip.known|debuff.rip.remains>=settings.bite_min_rip_remains_blood_frenzy))|(!talent.primal_fury.enabled&(((!talent.improved_shred.enabled&!(!talent.primal_fury.enabled&!talent.improved_shred.enabled&talent.predatory_discipline.enabled&talent.shifting_power.enabled&buff.idol_of_ferocity.up)&(time+fight_remains)<=settings.short_fight_length)&(!action.rip.known|debuff.rip.remains>=settings.short_fight_rip_remains))|(!(!talent.improved_shred.enabled&!(!talent.primal_fury.enabled&!talent.improved_shred.enabled&talent.predatory_discipline.enabled&talent.shifting_power.enabled&buff.idol_of_ferocity.up)&(time+fight_remains)<=settings.short_fight_length)&(!action.rip.known|debuff.rip.remains>=settings.bite_min_rip_remains))))))&!((buff.clearcasting.up&energy.lo>=settings.bite_energy_clearcasting)|(!buff.clearcasting.up&(((!talent.primal_fury.enabled&energy.lo>=settings.bite_energy)|(talent.primal_fury.rank=1&energy.lo>=settings.bite_energy_blood_frenzy_1)|(talent.primal_fury.rank>=2&energy.lo>=settings.bite_energy_blood_frenzy_2))|((combo_points.current>=5|(talent.primal_fury.rank>=2&!talent.improved_shred.enabled))&energy.lo>=settings.bite_energy_reduced)))))))&energy.lo>=action.claw.cost))",
    },
    guard = {
        -- R69 too: Faerie Fire (wowsims's line above Ravage) breaks Prowl, so it waits while Prowl is up
        faerie_fire = "!action.prowl.known|!buff.prowl.up",
        -- Claw vs Shred (header): Shred only from behind (or `settings.behind`) and where it beats Claw
        shred = "(settings.behind|!target.is_targeting_player)&(talent.improved_shred.rank>=2|buff.clearcasting.up)",
    },
    -- by role (docs/dev/wowsims-packs.md): Shred's first line (Clearcasting) at 1, not the builder; Claw's lines are
    -- wowsims's "Claw can replace Shred" builder fallback (one condition, above), kept at tier 1 as before (R66): every
    -- Claw line. Shred's occurrences: the Clearcasting line first, the paid builder second
    focus = {
        shred = { 1, false },
        claw = 1,
        rip = 2,
        rake = 2,
    },
    leveling = {},
    -- extra (L1808, owner "Setting per line"; content outside wowsims's model, which never casts it): Barkskin at or below
    -- 50%, each the def-int-beyond-wowsims review's default and a per-spec setting, shown in the Defensives display
    -- only while the player's health is read (rule 23). The Healthstone and healing potion lines come from the shared
    -- settings (rule 25).
    -- Lane FMT (owner 2026-11-29; content beyond wowsims, whose Feral list never swaps): bleeds spread to other enemies,
    -- only with Recommend Target Swaps on and 2+ enemies (`other_target=1`: never the current target), each just before
    -- the filler Shred/Claw, at 0 combo points on the current target (a builder elsewhere would throw them away: the
    -- research sim's rk row, -4 to -8%). Under an armed swap `target.time_to_die` is the fight's (fmt-research.md: the
    -- sim's ">6 s left" and ">16 s left" guards). Option A: Rake another enemy lacking our Rake. Option B: build on an
    -- enemy lacking our Rip while ours carries it (`cycle_aura=rip`), the filler builder the list would pick there at 0
    -- points (its pooling variable is true at 0 points); its Rip then follows from the list's own Rip line.
    -- `target.ttd_known` (owner 2026-11-30, L2090; under an armed swap the fight's: fight_remains_known): no swap while
    -- the fight has no time-to-die estimate, none at all with the library off (it lost 5.7% there on mixed pulls).
    extra = {
        { first = true, line = "barkskin,if=health.known&health.pct<=settings.barkskin_cat_health" },
        {
            before = "shred",
            last = true,
            line = "rake,other_target=1,if=(!action.cat_form.known|buff.cat_form.up)&combo_points.current=0&target.ttd_known&target.time_to_die>6&(toggle.movement&target.outside5|target.within5)",
        },
        {
            before = "shred",
            last = true,
            line = "shred,other_target=1,cycle_aura=rip,if=(!action.cat_form.known|buff.cat_form.up)&combo_points.current=0&target.ttd_known&target.time_to_die>16&talent.improved_shred.enabled&energy.lo>=action.shred.cost&(settings.behind|!target.is_targeting_player)&(talent.improved_shred.rank>=2|buff.clearcasting.up)&(toggle.movement&target.outside5|target.within5)",
        },
        {
            before = "shred",
            last = true,
            line = "claw,other_target=1,cycle_aura=rip,if=(!action.cat_form.known|buff.cat_form.up)&combo_points.current=0&target.ttd_known&target.time_to_die>16&energy.lo>=action.claw.cost&(!talent.improved_shred.enabled|!action.shred.known|!settings.behind&target.is_targeting_player|talent.improved_shred.rank<2&!buff.clearcasting.up)&(toggle.movement&target.outside5|target.within5)",
        },
    },
    settings = {
        barkskin_cat_health = { default = 50, desc = "player health threshold, percent" },
        -- owner 2026-11-28 (L2035): upstream's targetIsBleedImmune, which the client never tells, is this setting
        bleed_immune = { default = false, desc = "the target takes no bleeds, set by the player" },
    },
}
