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
            name = "Use {spell:53}",
            desc = "Builds combo points with {spell:53}, keeps {spell:16511} on the target and spends 4 combo points on {spell:2098}, for a dagger in your main hand.",
        },
        {
            key = "use_expose_armor",
            var = "Use Expose Armor",
            section = "rotation",
            spell = "expose_armor",
            name = "Use {spell:8647}",
            desc = "Keeps {spell:8647} on the target and holds your other finishers while it needs refreshing, for when your raid assigns it to you.",
        },
        {
            key = "start_in_stealth",
            var = "Start In Stealth",
            section = "rotation",
            spell = "stealth",
            name = "Start in {spell:1784}",
            desc = "Recommends {spell:1784} before the pull.",
        },
        {
            key = "use_ambush_opener",
            var = "Use Ambush Opener",
            section = "rotation",
            spell = "ambush",
            advanced = true,
            name = "Use {spell:8676} Opener",
            desc = "Opens the fight with {spell:8676} when you start in {spell:1784}. While on, {spell:703} is suggested only if Use {spell:1856} for Damage is on too.",
        },
        {
            key = "use_vanish_for_damage",
            var = "Use Vanish for Damage",
            section = "rotation",
            spell = "vanish",
            advanced = true,
            name = "Use {spell:1856} for Damage",
            desc = "Recommends {spell:1856} during the fight, then {spell:703} from the {spell:1784} it gives, while {spell:703}'s effect is not on the target. Even when off, {spell:1856} follows a missed {spell:14278} if you have it.",
        },
        {
            key = "prio_slice_and_dice",
            var = "Prio Slice and Dice",
            section = "rotation",
            spell = "slice_and_dice",
            advanced = true,
            name = "Prioritise {spell:5171}",
            desc = "Refreshes {spell:5171} before your damage finishers.",
        },
    },
}
