-- tools/wowsims/settings/warrior.lua: the Warrior's wowsims choice settings (lane SET-D2; tools/wowsims/settings.lua
-- writes their registrations into src/Hekili_Warrior/Warrior.lua). Both are wowsims's Rotation tab knobs that flip a
-- group reference's `hide` (warrior/dps/spec.ts:180-208 at the pin): the translator's rule 27 `shows`. The defaults are
-- the pin's (presets.ts:133-138: Sunder Help, Overpower on), today's play. Protection has neither group.
-- The older switches (Recklessness, Stance Dance, Rend Weave) stay hand-registered in Warrior.lua (rule 3).
-- The rage thresholds (HS-FORECAST part 2, owner 12-09, ledger L2199): the rage number each priority's Heroic Strike and
-- Cleave line reads (the translator's rule 30 `threshold`), its default the APL's own (Fury 40 / 25, Fury 2H 70 / 30,
-- Arms 90 / 40, Protection 20 / 40; Fury's Bloodthirst-and-Whirlwind-away clause 60, Fury 2H 70). APL constants
-- wowsims's Rotation tab does not show: advanced.
return {
    sections = {
        rotation = { name = "Rotation", desc = "Which abilities the priority recommends." },
        rage = { name = "Rage", desc = "The rage at which {spell:78} and {spell:845} are queued." },
    },
    settings = {
        {
            key = "sunder_armor",
            values = { "none", "help", "maintain" },
            labels = { none = "None", help = "Help", maintain = "Maintain" },
            shows = { ["Sunder Armor"] = { "help", "maintain" }, ["Sunder Armor: Refresh"] = { "maintain" } },
            spell = "sunder_armor",
            section = "rotation",
            name = "{spell:7386}",
            desc = "None: never uses {spell:7386}. Help: stacks {spell:7386} to 5 on a single target. Maintain: also refreshes it before it runs out.",
        },
        {
            key = "overpower_weaving",
            shows = { ["Overpower Weaving"] = true },
            spell = "overpower",
            section = "rotation",
            name = "{spell:7384} Weaving",
            desc = "Swaps to {spell:2457} for {spell:7384} when it becomes usable, then back to {spell:2458}.",
        },
        {
            key = "heroic_strike_rage",
            threshold = { action = "heroic_strike", read = "rage.lo", op = ">=" },
            section = "rage",
            spell = "heroic_strike",
            advanced = true,
            unit = "rage",
            min = 0,
            max = 100,
            step = 1,
            name = "{spell:78} Threshold",
            desc = "{spell:78} is queued once your rage is at or above this.",
        },
        {
            key = "heroic_strike_rage_cooldowns",
            threshold = { action = "heroic_strike", read = "rage.lo", op = ">" },
            section = "rage",
            spell = "heroic_strike",
            advanced = true,
            unit = "rage",
            min = 0,
            max = 100,
            step = 1,
            name = "{spell:78} Threshold (Cooldowns Away)",
            desc = "While neither {spell:23881} nor {spell:1680} is ready within one GCD, {spell:78} is queued once your rage is above this.",
        },
        {
            key = "cleave_rage",
            threshold = { action = "cleave", read = "rage.lo", op = ">=" },
            section = "rage",
            spell = "cleave",
            advanced = true,
            unit = "rage",
            min = 0,
            max = 100,
            step = 1,
            name = "{spell:845} Threshold",
            desc = "With more than one enemy, {spell:845} is queued once your rage is at or above this.",
        },
    },
}
