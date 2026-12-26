-- tools/wowsims/specs/hunter_beast_mastery_turret.lua (non-weave Hunter packs, owner 2026-11-12, ledger L661): Beast
-- Mastery Turret (wowsims.com)'s wowsims/forever request and translation.
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever), read at 4348258107 (re-pin 09ff1b358c -> 4348258107,
-- HUN-120: list and build as at 09ff1b358c but upstream's new missed_weaves 0.1, sent as 0 by Q3 ruling A); at 09ff1b358c
-- (re-pin a4bb3482df -> 09ff1b358c, HUN
-- 1.1.0: the turret list's multi-target lines (Volley at 4+, Multi-Shot at 2+, Serpent Sting on 3 targets), Serpent
-- Sting rank 4 when not stung, Aimed Shot rank 6 unless mana is behind the fight (remainingTimePercent, TR-A) and rank 1
-- otherwise, Sniper Shot as the filler and opener (silent: no talent); 1.400 mana a tick casting, was 1.500; talents and
-- gear unchanged): the request is the
-- SIML build ui/specs/hunter/dps/builds/bm.siml (wowsims's "BM" build: talents :3, gear
-- ../gear_sets/prebis_turret.gear.siml :4 (Pre-BiS), rotation ../apls/turret_hawk.apl.siml :5, settings :7-14;
-- pet_type raptor (:12): the Raptor, whose casts are not scored), layered over the spec's defaults.siml as wowsims's
-- siml.LoadBuild does, converted by `make wowsims-siml` (tests/Forever/wowsims/hunter_beast_mastery_turret.build.json).
-- The hawk Turret list (upstream 65b3f51f61; owner L1154 (2): follow it): no melee; Hunter's Mark and Serpent Sting
-- kept up, then the "HHA" sequence (Summon Hawk, Summon Hawk, Arcane Shot, reset when complete: the class's `hha`
-- window, Hunter.lua), Aimed Shot, Multi-Shot off, and the walk in from Pull range (pull.apl.siml) to the 12 yd spot.
-- No Sniper Shot (the hawk list has none). The sequence is the pack's own APL sequence (rule 14b, `sequences`; windows
-- design v6 10.2, Phase 3 Part B, L1374): `restart_sequence,name=hha,if=window.hha.done` and
-- `sequence,name=hha,mode=continue,if=time>0:summon_hawk:summon_hawk:arcane_shot`; the class's Lua window is gone.
-- `time>0` (`sequenceIf`, fable-eng3b-decision.md Q1, L1919) binds it to the fight, as wowsims's reset at every pull
-- (sim.reset before PrePull: curIdx 0) and the old Lua window's `combat > 0`: walked out of combat, the bare line
-- reopened at combat end's own poll and counted the fight's last Summon Hawk into the next pull.
-- The weave build's HHA notes (the retired Beast Mastery (wowsims.com) pack, L1154): wowsims's APLActionSequence
-- advances its index only when the cast (or its queued action) fires (sim/core/apl_actions_sequences.go), so a queued
-- hawk can stall the sequence where the kit's stepped window counts each cast (an oracle quirk, re-pin R15).
-- Talents (the build's): Improved Arcane Shot taken, Efficiency not.
-- Deviation (L2357, game accuracy over wowsims; docs/dev/wowsims-packs.md, Deviations by ruling): wowsims's Improved
-- Arcane Shot (2/5) also shortens Summon Hawk's shared cooldown to 5.4 s after an Arcane Shot; the live tooltip says it
-- does not, so the kit keeps the hawk's 6 s. Replay: polls 92.20-92.40 show Serpent Sting where wowsims presses Summon
-- Hawk at 92.59 (Arcane Shot 87.19 + 5.40; agreement 0.847 -> 0.845, on-GCD decisions unchanged 0.952 of 63); the
-- timing fixture's forecast offsets of the hawks at 56.71 and 163.25 move 0 -> 0.6, at 92.59 0 -> 2.703 (behind that
-- Serpent Sting).
-- Movement (rule 19): the walk in's move reaches the shots and cooldowns, as in the weave packs.
-- Re-pin 4348258107 -> f93a490633 (1.3.5 REPIN-135-HUNTER-ROGUE): list, talents, gear and request unchanged. The log moves:
-- a26aeb6c24 draws fewer reactions from the request's 150-350 ms range, which re-rolls the fight; at a flat 150 ms both
-- pins cast the same, player and pets (no haste rating on this gear for the pets to take). The L2357 rows above are the old
-- fight's.
return {
    class = "HUNTER",
    pack = "Beast Mastery Turret (wowsims.com)",
    spec = "beast_mastery",
    sequences = true, -- rule 14b: hha as an APL sequence (windows design v6 10.2, L1374)
    sequenceIf = { hha = "time>0" }, -- fight-bound (L1919): no close line for this term
    name = "Beast Mastery Turret",
    talentTree = "hunter",
    siml = "ui/specs/hunter/dps/builds/bm.siml",
    -- the spec defaults the build is layered over (race Orc, professions, consumables, player buffs: siml.LoadBuild)
    defaults = "ui/specs/hunter/dps/defaults.siml",
    -- Hyjal Summit: at 09ff1b358c the build's Flask of Natural Aggression (274274) works only in its zones (owner L2234 Q2)
    zoneId = 16597,
    -- every weave window taken (Q3 ruling A, L2339): the builds' missed_weaves 0.1 is a roll on player error, not game
    -- state; only the weave lists read it (hunter_weave_window), so the turret and melee logs are the same at 0
    classOptions = { missedWeaves = 0 },
    -- 09ff1b358c's turret list casts two lower ranks on purpose (owner L2234: Hekili recommends a lower rank): Serpent
    -- Sting rank 4 when the target is not stung, Aimed Shot rank 1 when mana is behind; each rank's own ID maps to its
    -- rank key (Hunter.lua), and a read of the rank 4 Sting's debuff stays the one shared debuff (rule 5)
    map = { [19434] = "aimed_shot_rank1", [13551] = "serpent_sting_rank4" },
    auras = { [13551] = "serpent_sting" },
    -- by role (docs/dev/wowsims-packs.md): the upkeep Mark at 2, Serpent Sting at 1, as the weave packs
    focus = { hunters_mark = 2, serpent_sting = 1 },
    -- rule 19 (R4): the DB2's ranges (Hunter Range 8-35) of the shots the APL gives no bracket
    ranges = {
        arcane_shot = { 8, 35 },
        aimed_shot = { 8, 35 },
        multi_shot = { 8, 35 },
        serpent_sting = { 8, 35 },
    },
    -- below 25 (Summon Hawk's learn level) the HHA window never reaches Arcane Shot (its first step is a hawk): wowsims's
    -- own non-hawk line (`cast arcane_shot if $use_arcane_shot and not $use_summon_hawk`), keyed on Summon Hawk being
    -- known, not on the setting (R41: a real rotation shot, silent at 60; carried from the retired weave recipe); its
    -- range gate written in (rule 19 reaches APL lines only)
    leveling = { "arcane_shot,if=!action.summon_hawk.known&target.outside8" },
    -- L1059 (owner): no pet out, call it; the pet dead, revive it: both lead the lists (levelingFirst puts them first
    -- in precombat and default). A Lone Wolf Hunter wants none out.
    levelingFirst = { "call_pet,if=!pet_out&!pet.dead&!talent.lone_wolf.enabled", "revive_pet,if=pet.dead" },
    -- extra (L1808, owner "Setting per line"; content outside wowsims's model, which never casts it): Deterrence (a talent:
    -- silent without it) at or below 35%, each the def-int-beyond-wowsims review's default and a per-spec setting,
    -- shown in the Defensives display only while the player's health is read (rule 23). The Healthstone and healing
    -- potion lines come from the shared settings (rule 25).
    extra = {
        { first = true, line = "deterrence,use_off_gcd=1,if=health.known&health.pct<=settings.deterrence_health" },
    },
    settings = {
        deterrence_health = { default = 35, desc = "player health threshold, percent" },
    },
}
