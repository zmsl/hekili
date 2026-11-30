-- tools/wowsims/settings/paladin.lua: the Paladin's wowsims settings (lane SET-D; tools/wowsims/settings.lua writes
-- their registrations into src/Hekili_Paladin/Paladin.lua, defaults from the packs' `# Setting` headers).
-- Retribution's Delay Major CDs (retribution/inputs.ts delayMajorCds: a Rotation tab box, basic); only the Retribution
-- priority reads it (Holy Shock omits the line).
-- SET-D2 (translator rule 27): the Rotation tab's three icon choices at the pin (retribution/inputs.ts:36-88,
-- spec.ts:141-176): the assigned judgement and aura replace a group's cast (Inputs.JUDGE_SPELLS / AURA_SPELLS) and the
-- judgement writes `Has assigned judgement`; the seal writes `Use Seal of Command` / `Use Seal of Righteousness` (both
-- true with Unsealed Wrath, as the pin's builds: "both" here). Owner 11-29: Assigned judgement defaults to None in game
-- (the replay keeps the request's Crusader), the aura and seal to the pin's.
return {
    sections = {
        rotation = { name = "Rotation", desc = "When the priority recommends its cooldowns." },
        pull = { name = "Before the pull", desc = "What the priority casts before the fight starts." },
        seals = { name = "Seals", desc = "Which seals the priority keeps up." },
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
            name = "Delay Major Cooldowns",
            desc = "Holds your major cooldowns until this many seconds into the fight.",
        },
        {
            key = "assigned_judgement",
            values = { "none", "crusader", "light", "wisdom" },
            default = "none",
            labels = {
                none = "None",
                crusader = "Seal of the Crusader",
                light = "Seal of Light",
                wisdom = "Seal of Wisdom",
            },
            spells = { crusader = "seal_of_the_crusader", light = "seal_of_light", wisdom = "seal_of_wisdom" },
            reads = { ["Has assigned judgement"] = { "crusader", "light", "wisdom" } },
            casts = { ["Cast assigned judgement"] = { crusader = 20308, light = 20349, wisdom = 20357 } },
            section = "pull",
            name = "Assigned Judgement",
            desc = "The judgement your raid assigned you: its seal is cast before the pull and judged on your way in, then you switch to your own seals. None: you open with your own seal.",
        },
        {
            key = "assigned_aura",
            values = {
                "retribution",
                "devotion",
                "concentration",
                "fire_resistance",
                "frost_resistance",
                "shadow_resistance",
            },
            labels = {
                retribution = "Retribution Aura",
                devotion = "Devotion Aura",
                concentration = "Concentration Aura",
                fire_resistance = "Fire Resistance Aura",
                frost_resistance = "Frost Resistance Aura",
                shadow_resistance = "Shadow Resistance Aura",
            },
            spells = {
                retribution = "retribution_aura",
                devotion = "devotion_aura",
                concentration = "concentration_aura",
                fire_resistance = "fire_resistance_aura",
                frost_resistance = "frost_resistance_aura",
                shadow_resistance = "shadow_resistance_aura",
            },
            casts = {
                ["Activate assigned aura"] = {
                    retribution = 10301,
                    devotion = 10293,
                    concentration = 19746,
                    fire_resistance = 19900,
                    frost_resistance = 19898,
                    shadow_resistance = 19896,
                },
            },
            section = "pull",
            name = "Assigned Aura",
            desc = "The aura you turn on before the pull.",
        },
        {
            key = "seal",
            values = { "command", "righteousness", "both" },
            labels = { command = "Seal of Command", righteousness = "Seal of Righteousness", both = "Both" },
            spells = { command = "seal_of_command", righteousness = "seal_of_righteousness" },
            -- wowsims spec.ts:157-158 also sets each Use with Unsealed Wrath (1310735, the kit's twist_of_light); not
            -- mapped (SET-D3 M2): the longer seal term is hoisted into a pure variable in Holy Shock, which moves its
            -- replay at the default (0.977 -> 0.932). Retribution's twist lines carry the talent term already.
            reads = {
                ["Use Seal of Command"] = { "command", "both" },
                ["Use Seal of Righteousness"] = { "righteousness", "both" },
            },
            section = "seals",
            name = "Seal",
            desc = "Which seal you keep up. Both: as your talents favour, twisted with Unsealed Wrath, otherwise Seal of Command (Holy Shock keeps Seal of Righteousness). With Unsealed Wrath, Retribution twists both whichever you pick.",
        },
    },
}
