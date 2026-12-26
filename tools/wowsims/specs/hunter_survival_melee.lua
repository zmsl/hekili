-- tools/wowsims/specs/hunter_survival_melee.lua (non-weave Hunter packs, owner 2026-11-12, ledger L661): Survival
-- Melee (wowsims.com)'s wowsims/forever request and translation.
-- Values from wowsims/forever (MIT, https://github.com/wowsims/forever), read at 4348258107 (re-pin 09ff1b358c -> 4348258107,
-- HUN-120: list and build as at 09ff1b358c but upstream's new missed_weaves 0.1, sent as 0 by Q3 ruling A); at 09ff1b358c
-- (re-pin a4bb3482df -> 09ff1b358c, HUN
-- 1.1.0: multi-target lines, Explosive Trap at 2+ in melee, Volley at 5+, the 3-target Serpent Sting above 50% mana;
-- Natural Precision flask, dense sharpening stones; talents unchanged. Disagreements (P7; floor 1.00): none, 1.000 of 78,
-- after REPLAY.procs read the trap's Tag 1 trigger as its effect): the request is the
-- SIML build ui/specs/hunter/dps/builds/sv_melee.siml (wowsims's "SV Melee" build: talents :3, retuned again
-- 53200005001-005005-5302002300500221 (c635d67fca, #1081; owner L1396: follow), gear
-- ../gear_sets/prebis_melee.gear.siml :4 (Pre-BiS, two one-handers), rotation ../apls/melee.apl.siml :5, settings
-- :7-14 at 5 yd; pet_type raptor (:12), whose casts are not scored; its own consumables :17-31, both hands sharpened),
-- layered over the spec's defaults.siml as wowsims's siml.LoadBuild does, converted by `make wowsims-siml`
-- (tests/Forever/wowsims/hunter_survival_melee.build.json).
-- The Melee list: Aspect of the Beast, Raptor Strike on every swing, Hunter's Mark kept up, the run out for Serpent
-- Sting (Strider Kick's speed up, the Sting down, mana over 30%: the walk in's group, which stings on the way back in),
-- the walk into melee (Serpent Sting, Arcane Shot and Multi-Shot on the way in), then Mongoose Bite, Strider Kick,
-- Immolation Trap, Summon Hawk and Wing Clip. Talents (the build's): Survivalist's Discipline taken (no other Hunter
-- build of wowsims's takes it).
-- Immolation Trap is the first melee cast (c635d67fca: ahead of Mongoose Bite and Strider Kick). Lacerating Strikes
-- (1310536) is the bite's bleed (the kit applies it at the bite; no list reads it). 1265634 (an arcane hit, no cost, off the GCD) is a
-- gear proc no key maps.
-- The Major Mana Potion line is back at ab0f00e4fc (rule 13 writes one line per cooldown the log's "Major cooldown
-- used" lines name; the build's resource_pot drinks it).
-- Movement (rule 19): the walk in's move reaches the shots on the way in.
-- Re-pin 4348258107 -> f93a490633 (1.3.5 REPIN-135-HUNTER-ROGUE): list, talents, gear and request unchanged. The log moves:
-- a26aeb6c24 draws fewer reactions from the request's 150-350 ms range, which re-rolls the fight, and Arcanum of Rapidity
-- shortens the spells' global cooldown (1.485 -> 1.456 s).
-- Deviation (docs/dev/wowsims-packs.md, Deviations by ruling): Serpent Sting's global cooldown stays 1.5 s in the kit, as every
-- strike's and shot's in the game; wowsims shortens it with the spells. No replay decision moves (log 1.46: 0.04 s late).
return {
    class = "HUNTER",
    pack = "Survival Melee (wowsims.com)",
    spec = "survival",
    name = "Survival Melee",
    talentTree = "hunter",
    siml = "ui/specs/hunter/dps/builds/sv_melee.siml",
    -- the spec defaults the build is layered over (race Orc, professions, consumables, player buffs: siml.LoadBuild)
    defaults = "ui/specs/hunter/dps/defaults.siml",
    -- Hyjal Summit: at 09ff1b358c the build's Flask of Natural Aggression (274274) works only in its zones (owner L2234 Q2)
    zoneId = 16597,
    -- every weave window taken (Q3 ruling A, L2339): the builds' missed_weaves 0.1 is a roll on player error, not game
    -- state; only the weave lists read it (hunter_weave_window), so the turret and melee logs are the same at 0
    classOptions = { missedWeaves = 0 },
    map = {},
    -- by role (docs/dev/wowsims-packs.md): the strikes rotational, the upkeep Mark at 2, Serpent Sting at 1, as the
    -- weave packs
    focus = { raptor_strike = 1, hunters_mark = 2, serpent_sting = 1 },
    -- rule 19 (R4): the DB2's ranges (Combat Range 0-5, Hunter Range 8-35) of the strikes and shots the APL gives no
    -- bracket
    ranges = {
        raptor_strike = { 0, 5 },
        mongoose_bite = { 0, 5 },
        strider_kick = { 0, 5 },
        wing_clip = { 0, 5 },
        arcane_shot = { 8, 35 },
        multi_shot = { 8, 35 },
        serpent_sting = { 8, 35 },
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
