-- tools/wowsims/settings/hunter.lua: the Hunter's wowsims settings (lane SET-D; tools/wowsims/settings.lua writes
-- their registrations into src/Hekili_Hunter/Hunter.lua, defaults from the packs' `# Setting` headers: each
-- priority its own build's value). wowsims's Rotation tab boxes (hunter/dps/inputs.ts), so none is advanced.
-- Each spec registers only those its priorities read (matrix: BM no Sniper Shot; Rapid Fire at the pull only the
-- Survival weave; Survival Melee only Summon Hawk).
return {
    sections = {
        rotation = { name = "Rotation", desc = "Which shots the priority recommends." },
        opener = { name = "Opener", desc = "How the priority starts the fight." },
    },
    settings = {
        {
            key = "use_multi_shot",
            var = "Use {spell:2643}",
            section = "rotation",
            spell = "multi_shot",
            name = "Use {spell:2643}",
            desc = "Recommends {spell:2643} in the rotation.",
        },
        {
            key = "use_aimed_shot",
            var = "Use {spell:19434}",
            section = "rotation",
            spell = "aimed_shot",
            name = "Use {spell:19434}",
            desc = "Recommends {spell:19434} in the rotation.",
        },
        {
            key = "use_sniper_shot",
            var = "Use {spell:1310687}",
            section = "rotation",
            spell = "sniper_shot",
            name = "Use {spell:1310687}",
            desc = "Recommends {spell:1310687} before the pull and in the rotation.",
        },
        {
            key = "use_summon_hawk",
            var = "Use {spell:1293241}",
            section = "rotation",
            spell = "summon_hawk",
            name = "Use {spell:1293241}",
            desc = "Recommends {spell:1293241} in the rotation.",
        },
        {
            key = "use_arcane_shot",
            var = "Use {spell:3044}",
            section = "rotation",
            spell = "arcane_shot",
            name = "Use {spell:3044}",
            desc = "Recommends {spell:3044} in the rotation.",
        },
        {
            key = "rapid_fire_at_pull",
            var = "Rapid Fire at the pull",
            section = "opener",
            spell = "rapid_fire",
            name = "{spell:3045} at the Pull",
            desc = "Opens the fight with {spell:3045}; off, {spell:3045} waits 5 seconds into the fight.",
        },
    },
}
