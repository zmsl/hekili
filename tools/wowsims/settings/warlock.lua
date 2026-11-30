-- tools/wowsims/settings/warlock.lua: the Warlock's wowsims settings (lane SET-D; tools/wowsims/settings.lua writes
-- their registrations into src/Hekili_Warlock/Warlock.lua, defaults from the packs' `# Setting` headers). The SM Ruin
-- build's Doom tick constant (builds/sm_ruin.build.json; the other builds derive it from Bane of Doom's duration,
-- no constant): an APL constant, advanced. Only SM Ruin reads it; Affliction's other priority does not.
return {
    sections = {
        rotation = { name = "Rotation", desc = "When the priority recommends its spells." },
    },
    settings = {
        {
            key = "doom_tick",
            var = "Doom tick",
            section = "rotation",
            spell = "bane_of_doom",
            advanced = true,
            unit = "seconds",
            min = 1,
            max = 120,
            step = 1,
            name = "Bane of Doom Minimum Time to Die",
            desc = "Bane of Doom is cast only on a target with at least this long left to live.",
        },
    },
}
