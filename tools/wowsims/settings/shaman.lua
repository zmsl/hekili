-- tools/wowsims/settings/shaman.lua: the Shaman's wowsims settings. Shield (owner 2026-12-12, lane sha-110): which shield
-- the Elemental priority casts before the pull and keeps up in combat (the translator's rule 31, the recipe's `chosen`).
-- wowsims casts Water Shield before the pull and has its in-combat line commented out; Water is the default.
-- Water Shield Refresh and its threshold (owner 2026-12-18, SHA-120; rule 31's `refresh`): Water Shield in combat only
-- with Refresh on (off by default, as wowsims) and mana under the threshold (20 by default).
return {
    sections = {
        rotation = { name = "Rotation", desc = "Which abilities the priority recommends." },
    },
    settings = {
        {
            key = "shield",
            values = { "water", "lightning", "none" },
            default = "water",
            labels = { water = "{spell:408510}", lightning = "{spell:324}", none = "None" },
            spells = { water = "water_shield", lightning = "lightning_shield" },
            section = "rotation",
            name = "Shield",
            desc = "The shield you put up before the pull. {spell:324} is also kept up in combat; {spell:408510} only with {spell:408510} Refresh. {spell:408510} falls back to {spell:324} while it is not known. None: the priority never recommends a shield.",
        },
        {
            key = "shield_refresh",
            section = "rotation",
            spell = "water_shield",
            name = "{spell:408510} Refresh",
            desc = "Recasts {spell:408510} in combat once it is gone, while your mana is under {spell:408510} Refresh Threshold. Off: only before the pull.",
        },
        {
            key = "shield_refresh_threshold",
            section = "rotation",
            spell = "water_shield",
            unit = "percent",
            min = 0,
            max = 100,
            step = 1,
            name = "{spell:408510} Refresh Threshold",
            desc = "With {spell:408510} Refresh on, {spell:408510} is recast in combat while your mana is under this share of your maximum.",
        },
    },
}
