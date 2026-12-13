-- tools/wowsims/settings/shaman.lua: the Shaman's wowsims settings. Shield (owner 2026-12-12, lane sha-110): which shield
-- the Elemental priority casts before the pull and keeps up in combat (the translator's rule 31, the recipe's `chosen`).
-- wowsims casts Water Shield before the pull and has its in-combat line commented out; Water is the default.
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
            desc = "The shield you keep up, before the pull and in combat. {spell:408510} falls back to {spell:324} while it is not known. None: the priority never recommends a shield.",
        },
    },
}
