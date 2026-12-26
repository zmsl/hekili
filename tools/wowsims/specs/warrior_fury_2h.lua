-- tools/wowsims/specs/warrior_fury_2h.lua (RP-WAR, re-pin a4bb3482df, ruling D3): Fury 2H (wowsims.com)'s wowsims/forever
-- request and translation, upstream's two-handed Fury build (PreBiSFury2HBuild). Values from wowsims/forever (MIT,
-- https://github.com/wowsims/forever) ui/specs/warrior/dps/presets.ts at the pin: the Fury 2H APL (apls/fury_2h.apl.json),
-- Fury2HTalents (:155), PreBiSFury2HGear (:151), DefaultOptions (:203-212), OtherDefaults (:233-239). The rulings, tiers,
-- guard, leveling and extra lines are the Fury recipe's (warrior_fury.lua), the same class kit.
-- Re-pin 09ff1b358c -> 4348258107 (WAR 1.2.0, L2339): talents and gear unchanged (Fury2HTalents = the recipe); the
-- APL's Spearing Strike row loses its rage wait (its Dragonkin/Giant guard folds to never here, as before), Execute
-- sits below the single-target Whirlwind (0c44d2e876), the appended autocastOtherCooldowns row is `use_items`.
-- Re-pin 4348258107 -> f93a490633 (1.3.5 REPIN-135-WARRIOR): as Fury's: Reckless Swings' global cooldown only.
return {
    class = "WARRIOR",
    pack = "Fury 2H (wowsims.com)",
    spec = "fury",
    name = "Fury 2H",
    talentTree = "warrior",
    apl = "ui/specs/warrior/dps/apls/fury_2h.apl.json",
    player = {
        race = "RaceOrc",
        class = "ClassWarrior",
        gear = "ui/specs/warrior/dps/gear_sets/prebis_fury_2h.gear.json", -- upstream PreBiSFury2HGear (presets.ts:151)
        talentsString = "30303213032-050500350122110231", -- Fury2HTalents (presets.ts:155),
        specKey = "dpsWarrior",
        options = {
            classOptions = {
                queueDelay = 250,
                startingRage = 50,
                useBattleShout = true,
                defaultStance = "WarriorStanceBerserker",
                hasBsT2 = false,
                stanceSnapshot = true,
            },
        },
        profession1 = "Engineering",
        profession2 = "Blacksmithing",
        reactionTimeMs = 100,
        distanceFromTarget = 25,
    },
    -- player-facing lines of the in-game description (the user's audit rulings, 2026-10-21)
    notes = {
        "Cooldowns toggle hides: Death Wish, Recklessness (also behind its pack setting, off by default), Sweeping Strikes and the racials (Blood Fury, Berserking, Eureka, Elune's Light).",
        "Stoneform, Shatter Curse, Healthstone and Healing Potion wait for low health. They show only while Hekili can read your health in combat; when it cannot, use them by hand.",
        "Rend is used on every target, boss or not.",
    },
    executePhase = "execute_phase",
    -- the user's ruling (2026-10-21): Berserker Rage only "if talented for the rage gain", precombat and in combat
    requires = { berserker_rage = "improved_berserker_rage" },
    map = { [12723] = "sweeping_strikes" }, -- Sweeping Strikes's effect id (wowdb); the kit's ability is 12292
    -- the user's tiers (2026-10-21): Bloodthirst and Whirlwind rotational (untiered); Overpower 1; Heroic Strike and
    -- Cleave always 2 (the owner's ruling, 2026-10-22, superseding { 1, 2 }); Victory Rush 1 on its extra line; Rend 2
    -- (the rend weave); Battle Stance 1 (overpower_weaving's swap, Fury's only Battle Stance line). A tier is static:
    -- the weave's lines carry theirs whether Rend Weave is on or off.
    focus = { overpower = 1, heroic_strike = 2, cleave = 2, rend = 2, battle_stance = 1 },
    -- the user's ruling (2026-10-21): "guard against recommending battle stance if there won't be enough time or rage
    -- to cast overpower". wowsims's swap (overpower_weaving #2: Overpower: Can Cast, i.e. the Delay Check, not the
    -- execute phase, the window up with 5 <= rage <= 100, and gcd 0) checks the rage before the swap only: below
    -- Tactical Mastery (level 14; Overpower is 12) the swap keeps no rage, and it never reads Overpower's 5 s cooldown
    -- against the 5 s window. The guard: the rage a swap keeps (the kit's stance_rage_kept: Tactical Mastery's 10, its
    -- improvement's 5 a rank) pays for Overpower, and Overpower is ready before the window closes. A deviation
    -- (docs/dev/wowsims-packs.md).
    guard = {
        battle_stance = "!action.overpower.known|(stance_rage_kept>=action.overpower.cost"
            .. "&cooldown.overpower.remains<buff.overpower_ready.remains)",
    },
    leveling = {
        -- the Sunder Armor choice (rule 27) holds this one too: None never shows Sunder
        "sunder_armor,if=settings.sunder_armor!='none'&!action.bloodthirst.known&debuff.sunder_armor.stack<5",
    },
    -- extra (content outside wowsims's model): Victory Rush; wowsims never goes mob to mob, so its kill window never
    -- opens there. The user's ruling (2026-10-21): "just above bloodthirst (since it's a mini bloodthirst)". The bare
    -- line: the kit's usable already refuses it outside Victorious.
    extra = { { before = "bloodthirst", line = "victory_rush,focus=1" } },
}
