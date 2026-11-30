-- tools/wowsims/settings/paladin.lua: the Paladin's wowsims settings (lane SET-D; tools/wowsims/settings.lua writes
-- their registrations into src/Hekili_Paladin/Paladin.lua, defaults from the packs' `# Setting` headers).
-- Retribution's Delay Major CDs (retribution/inputs.ts delayMajorCds: a Rotation tab box, basic); only the Retribution
-- priority reads it (Holy Shock omits the line). The assigned judgement, aura and seal choices replace a group's
-- spell in wowsims (spec.ts), not a constant: they need their own translator rule (not built here).
return {
    sections = {
        rotation = { name = "Rotation", desc = "When the priority recommends its cooldowns." },
    },
    settings = {
        {
            key = "delay_major_cds",
            var = "Delay Major CDs",
            section = "rotation",
            unit = "seconds",
            min = 0,
            max = 60,
            step = 1,
            name = "Delay major cooldowns",
            desc = "Holds your major cooldowns until this many seconds into the fight.",
        },
    },
}
