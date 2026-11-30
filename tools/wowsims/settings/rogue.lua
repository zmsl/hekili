-- tools/wowsims/settings/rogue.lua: the Rogue's wowsims settings (lane SET-D), read by the translator (rule 26: each
-- `var` is read as `settings.<key>`) and by tools/wowsims/settings.lua, which writes their registrations into
-- src/Hekili_Rogue/Rogue.lua. Defaults are not here: each comes from the packs' `# Setting` header (the pin's value).
-- Text is player text (wowsims-settings-plan.md): what the setting does; the page adds the default.
-- rogue/dps/apls/default.apl.json at the pin (one APL for the three specs; matrix: wowsims-settings-matrix.md).
-- `advanced`: an APL constant wowsims's Rotation tab does not show (Ambush Opener, Vanish for Damage, Prio SnD).
return {
    sections = {
        rotation = { name = "Rotation", desc = "Which abilities the priority recommends." },
    },
    settings = {
        {
            key = "use_backstab",
            var = "Use Backstab",
            section = "rotation",
            spell = "backstab",
            name = "Use Backstab",
            desc = "Builds combo points with Backstab, keeps Hemorrhage on the target and spends 4 combo points on Eviscerate, for a dagger in your main hand.",
        },
        {
            key = "use_expose_armor",
            var = "Use Expose Armor",
            section = "rotation",
            spell = "expose_armor",
            name = "Use Expose Armor",
            desc = "Keeps Expose Armor on the target and holds your other finishers while it needs refreshing, for when your raid assigns it to you.",
        },
        {
            key = "start_in_stealth",
            var = "Start In Stealth",
            section = "rotation",
            spell = "stealth",
            name = "Start in Stealth",
            desc = "Recommends Stealth before the pull.",
        },
        {
            key = "use_ambush_opener",
            var = "Use Ambush Opener",
            section = "rotation",
            spell = "ambush",
            advanced = true,
            name = "Use Ambush Opener",
            desc = "Opens the fight with Ambush from Stealth, and uses Vanish to set up another Ambush. Does nothing with Use Vanish for Damage off.",
        },
        {
            key = "use_vanish_for_damage",
            var = "Use Vanish for Damage",
            section = "rotation",
            spell = "vanish",
            advanced = true,
            name = "Use Vanish for Damage",
            desc = "Recommends Vanish during the fight for its damage, then Garrote from the stealth it gives. Off: neither.",
        },
        {
            key = "prio_slice_and_dice",
            var = "Prio Slice and Dice",
            section = "rotation",
            spell = "slice_and_dice",
            advanced = true,
            name = "Prioritise Slice and Dice",
            desc = "Refreshes Slice and Dice before your damage finishers.",
        },
    },
}
