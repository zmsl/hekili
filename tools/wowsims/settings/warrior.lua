-- tools/wowsims/settings/warrior.lua: the Warrior's wowsims choice settings (lane SET-D2; tools/wowsims/settings.lua
-- writes their registrations into src/Hekili_Warrior/Warrior.lua). Both are wowsims's Rotation tab knobs that flip a
-- group reference's `hide` (warrior/dps/spec.ts:180-208 at the pin): the translator's rule 27 `shows`. The defaults are
-- the pin's (presets.ts:133-138: Sunder Help, Overpower on), today's play. Protection has neither group.
-- The older switches (Recklessness, Stance Dance, Rend Weave) stay hand-registered in Warrior.lua (rule 3).
return {
    sections = {
        rotation = { name = "Rotation", desc = "Which abilities the priority recommends." },
    },
    settings = {
        {
            key = "sunder_armor",
            values = { "none", "help", "maintain" },
            labels = { none = "None", help = "Help", maintain = "Maintain" },
            shows = { ["{spell:7386}"] = { "help", "maintain" }, ["Sunder Armor: Refresh"] = { "maintain" } },
            spell = "sunder_armor",
            section = "rotation",
            name = "{spell:7386}",
            desc = "None: never uses {spell:7386}. Help: stacks {spell:7386} to 5 on a single target. Maintain: also refreshes it before it runs out.",
        },
        {
            key = "overpower_weaving",
            shows = { ["{spell:7384} Weaving"] = true },
            spell = "overpower",
            section = "rotation",
            name = "{spell:7384} Weaving",
            desc = "Swaps to {spell:2457} for {spell:7384} when it becomes usable, then back to {spell:2458}.",
        },
    },
}
