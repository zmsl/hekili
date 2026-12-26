-- tools/wowsims/specs/hunter_marksmanship_turret.lua (non-weave Hunter packs, owner 2026-11-12, ledger L661):
-- Marksmanship Turret (wowsims.com)'s wowsims/forever request and translation.
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever), read at 4348258107 (re-pin 09ff1b358c -> 4348258107,
-- HUN-120: list and build as at 09ff1b358c but upstream's new missed_weaves 0.1, sent as 0 by Q3 ruling A); at 09ff1b358c
-- (re-pin a4bb3482df -> 09ff1b358c, HUN
-- 1.1.0: the turret list's multi-target lines, Serpent Sting rank 4 when not stung, Aimed Shot rank 6 unless mana is
-- behind the fight (remainingTimePercent, TR-A) and rank 1 otherwise; talents 502-0053552501520051-5: Efficiency 5/5
-- (was 4), Focused Fire 2/2 (pet damage only), no Lone Wolf (a raptor pet now, settings :12) nor Barrage; 1.400 mana a
-- tick casting, was 1.500): the request is the
-- SIML build ui/specs/hunter/dps/builds/mm.siml (wowsims's "MM" build: talents :3, gear
-- ../gear_sets/prebis_turret.gear.siml :4 (Pre-BiS), rotation ../apls/turret.apl.siml :5, settings :8-14; pet_type
-- raptor (:12), whose casts are not scored), layered over the spec's defaults.siml as wowsims's siml.LoadBuild does, converted by `make wowsims-siml`
-- (tests/Forever/wowsims/hunter_marksmanship_turret.build.json).
-- The Turret list: no melee; Hunter's Mark and Serpent Sting kept up, Arcane Shot on cooldown, Aimed Shot, Multi-Shot
-- off, Sniper Shot (this build's 41-point talent) the filler and the pull's opener, and the walk in from Pull range to
-- the 12 yd spot. Talents (the build's): Sniper Shot taken.
-- Movement (rule 19): the walk in's move reaches the shots and cooldowns, as in the weave packs.
-- Re-pin 4348258107 -> f93a490633 (1.3.5 REPIN-135-HUNTER-ROGUE): list, talents, gear and request unchanged. The log moves:
-- a26aeb6c24 draws fewer reactions from the request's 150-350 ms range, which re-rolls the fight; at a flat 150 ms both
-- pins cast the same, player and pets (no haste rating on this gear for the pets to take).
return {
    class = "HUNTER",
    pack = "Marksmanship Turret (wowsims.com)",
    spec = "marksmanship",
    sequences = true, -- rule 14b: hha as an APL sequence (as Beast Mastery Turret; SET-D: Use Summon Hawk emits it)
    sequenceIf = { hha = "time>0" }, -- fight-bound (L1919), as Beast Mastery Turret
    name = "Marksmanship Turret",
    talentTree = "hunter",
    siml = "ui/specs/hunter/dps/builds/mm.siml",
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
    -- rule 19 (R4): the DB2's ranges (Hunter Range 8-35; Sniper Shot 8-45) of the shots the APL gives no bracket
    ranges = {
        arcane_shot = { 8, 35 },
        aimed_shot = { 8, 35 },
        multi_shot = { 8, 35 },
        serpent_sting = { 8, 35 },
        sniper_shot = { 8, 45 },
    },
    leveling = {},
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
