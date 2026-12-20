-- tools/wowsims/settings/rogue.lua: the Rogue's wowsims settings (lane SET-D), read by the translator (rule 26: each
-- `var` is read as `settings.<key>`) and by tools/wowsims/settings.lua, which writes their registrations into
-- src/Hekili_Rogue/Rogue.lua. Defaults are not here: each comes from the packs' `# Setting` header (the pin's value).
-- Text is player text (wowsims-settings-plan.md): what the setting does; the page adds the default.
-- rogue/dps/apls/default.apl.json at the pin (one APL for the three specs; matrix: wowsims-settings-matrix.md).
-- `advanced`: an APL constant wowsims's Rotation tab does not show (Ambush Opener, Vanish for Damage, Prio SnD).
-- ROGUE-112 (owner 2026-12-17, central-needs rogue-112-settings-build.py): nine more settings that are not upstream's own,
-- built into its APL as value variables by `edit` below (each recipe's `aplEdit`, applied to the request: the sim runs
-- them); every default is the constant or the behaviour upstream's APL has, so at the defaults the packs play as
-- wowsims (the oracle's log is the same with or without the edit). Each term is inert where its spell or talent is
-- absent (Death Mark, Eureka, Shank, Preparation, Vanish).

local DM_T = { talentIsKnown = { talentId = { spellId = 1316709 } } } -- Death Mark talent
local DM_UP = { dotIsActive = { spellId = { spellId = 1325758, rank = 4 } } }
local GAR_UP = { dotIsActive = { spellId = { spellId = 11290, rank = 6 } } }
local RUP_UP = { dotIsActive = { spellId = { spellId = 11275, rank = 6 } } }
local EUREKA_KNOWN = { spellIsKnown = { spellId = { spellId = 1259812 } } }
local EUREKA_UP = { auraIsActive = { auraId = { spellId = 1259812 }, includeReactionTime = true } }
local EMPTY = { __jsontype = "object" } -- an empty message (dkjson writes a bare {} as [])
local EN, CP = { currentEnergy = setmetatable({}, EMPTY) }, { currentComboPoints = setmetatable({}, EMPTY) }
-- name, default (upstream's behaviour), in the order the APL lists them (after upstream's own variables)
local VARIABLES = {
    { "SnD Minimum Energy", "0" },
    { "SnD Max Combo Points", "3" },
    { "SnD Only With Bleeds Up", "false" },
    { "Thistle Tea During Death Mark", "false" },
    { "Thistle Tea Only During Eureka", "false" },
    { "Shank Energy Cap", "80" },
    { "Cooldowns Without SnD or Death Mark", "false" },
    { "Preparation Energy Cap", "75" },
    { "Preparation After Vanish", "false" },
}

local function c(v)
    return { const = { val = tostring(v) } }
end
local function var(n)
    return { variableRef = { name = n } }
end
local function cmp(op, l, r)
    return { cmp = { op = op, lhs = l, rhs = r } }
end
local function AND(...)
    return { ["and"] = { vals = { ... } } }
end
local function OR(...)
    return { ["or"] = { vals = { ... } } }
end
local function NOT(v)
    return { ["not"] = { val = v } }
end

-- the one priority-list entry `f` picks (an upstream move that leaves none or two raises)
local function row(rot, f, what)
    local hit
    for _, x in ipairs(rot.priorityList) do
        if x.action and f(x.action) then
            assert(not hit, what .. ": two entries")
            hit = x.action
        end
    end
    return assert(hit, what .. ": no entry")
end
local function castId(a)
    return a.castSpell and a.castSpell.spellId or {}
end
-- replaces each const `old` under `node` with `new` (a node whose only key is that const); returns the count
local function consts(node, old, new)
    local n = 0
    if type(node) == "table" then
        if node.const and node.const.val == old and next(node, next(node)) == nil then
            node.const = nil
            for k, v in pairs(new) do
                node[k] = v
            end
            return 1
        end
        for _, v in pairs(node) do
            n = n + consts(v, old, new)
        end
    end
    return n
end

--- The edit of upstream's Rogue APL `rot` (in place; rogue-112-settings-build.py, the owner's reference).
local function edit(rot)
    -- Slice and Dice: the Death Mark combo point cap's 3 a setting; an energy floor and a bleeds-up wait (Death Mark only)
    local snd = row(rot, function(a)
        return castId(a).spellId == 6774
    end, "Slice and Dice")
    local terms = snd.condition["and"].vals
    local cap = terms[#terms]["or"].vals[1].cmp
    assert(cap.rhs.const and cap.rhs.const.val == "3", "Slice and Dice: the Death Mark combo point cap moved")
    cap.rhs = var("SnD Max Combo Points")
    terms[#terms + 1] = OR(cmp("OpGe", EN, var("SnD Minimum Energy")), NOT(DM_T))
    terms[#terms + 1] = OR(NOT(var("SnD Only With Bleeds Up")), NOT(DM_T), AND(GAR_UP, DM_UP, RUP_UP))
    -- Thistle Tea: its own condition, or (the setting, Death Mark talented only) energy <= 25 under Death Mark with fewer than
    -- 3 points; Eureka gate
    local tea = row(rot, function(a)
        return castId(a).itemId == 7676
    end, "Thistle Tea")
    local own = tea.condition
    tea.condition = AND(
        OR(
            AND(NOT(AND(var("Thistle Tea During Death Mark"), DM_T)), own),
            AND(var("Thistle Tea During Death Mark"), DM_T, AND(cmp("OpLe", EN, c(25)), DM_UP, cmp("OpLt", CP, c(3))))
        ),
        OR(NOT(var("Thistle Tea Only During Eureka")), NOT(EUREKA_KNOWN), EUREKA_UP)
    )
    -- Shank: both `energy <= 80` terms
    local shank = row(rot, function(a)
        return castId(a).spellId == 1329549
    end, "Shank")
    assert(consts(shank.condition, "80", var("Shank Energy Cap")) == 2, "Shank: not two 80s")
    -- the automatic cooldowns (trinkets, racials): also without Slice and Dice or Death Mark up
    local cds = row(rot, function(a)
        return a.autocastOtherCooldowns ~= nil
    end, "autocastOtherCooldowns")
    -- the setting, or the row's own condition; wowsims drops that condition (the row casts) while neither Slice and Dice
    -- nor Death Mark is known, which an OR with the setting would lose (a levelling Rogue's cooldowns), so that is kept
    -- (Death Mark as spellIsKnown, as upstream's own row reads it; rogue-112-settings-build.py writes talent_is_known
    -- there, the same for any real character: Death Mark is a talent's spell)
    cds.condition = OR(
        var("Cooldowns Without SnD or Death Mark"),
        NOT(
            OR(
                { spellIsKnown = { spellId = { spellId = 5171 } } },
                { spellIsKnown = { spellId = { spellId = 1316709 } } }
            )
        ),
        cds.condition
    )
    -- Preparation: its energy cap a setting; optionally also waits for Vanish on cooldown
    local prep = row(rot, function(a)
        return castId(a).spellId == 14185
    end, "Preparation")
    assert(consts(prep.condition, "75", var("Preparation Energy Cap")) == 1, "Preparation: not one 75")
    local vanish = row(rot, function(a)
        return a.condition
            and a.condition["or"]
            and a.condition["or"].vals[1].variableRef
            and a.condition["or"].vals[1].variableRef.name == "Vanish - Garrote"
    end, "Vanish")
    local pv = prep.condition["and"].vals
    pv[#pv + 1] = OR(NOT(var("Preparation After Vanish")), NOT({ spellIsReady = { spellId = castId(vanish) } }))
    for _, v in ipairs(VARIABLES) do
        for _, x in ipairs(rot.valueVariables) do
            assert(x.name ~= v[1], v[1] .. ": already in the APL")
        end
        rot.valueVariables[#rot.valueVariables + 1] = { name = v[1], value = c(v[2]) }
    end
end

return {
    edit = edit,
    -- each Rogue recipe's `aplEditWhy` (the pack header's Deviation line for `edit`)
    editWhy = "the advanced Rogue settings (Slice and Dice, Thistle Tea, Shank, Preparation, the automatic cooldowns) are built into wowsims's APL as value variables; at their defaults the priority plays as wowsims (owner 2026-12-17).",
    -- each Rogue recipe's `varRead` (shape A, owner 2026-12-17): "Use Slice and Dice" follows Improved Slice and Dice at
    -- 3/3, as wowsims's own settings derive it (ui/specs/rogue/dps/spec.ts derivedSettings), or holds while Death Mark is
    -- not known (owner 2026-12-09: a levelling Rogue keeps Slice and Dice)
    varRead = {
        ["Use Slice and Dice"] = {
            why = "Use Slice and Dice follows Improved Slice and Dice at 3/3, as wowsims's settings derive it, or holds while Death Mark is not known: a levelling Rogue keeps Slice and Dice (owner rulings 2026-12-09, 2026-12-17).",
            value = OR(
                { talentIsKnown = { talentId = { spellId = 14165, rank = 3 } } },
                NOT({ spellIsKnown = { spellId = { spellId = 1316709 } } })
            ),
        },
    },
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
        -- ROGUE-112 (owner 2026-12-17): the nine settings of `edit` above, defaults wowsims's behaviour
        {
            key = "snd_minimum_energy",
            var = "SnD Minimum Energy",
            section = "rotation",
            spell = "slice_and_dice",
            advanced = true,
            unit = "energy",
            min = 0,
            max = 100,
            step = 5,
            name = "{spell:5171} Minimum Energy",
            desc = "With {spell:1316709}, waits for this much energy before {spell:5171}. Helps on long fights, costs on short ones. The default matches the simulated rotation.",
        },
        {
            key = "snd_max_combo_points",
            var = "SnD Max Combo Points",
            section = "rotation",
            spell = "slice_and_dice",
            advanced = true,
            unit = "combo_points",
            min = 1,
            max = 5,
            step = 1,
            name = "{spell:5171} Combo Point Cap",
            desc = "With {spell:1316709}, casts {spell:5171} at up to this many combo points. The default matches the simulated rotation.",
        },
        {
            key = "snd_only_with_bleeds_up",
            var = "SnD Only With Bleeds Up",
            section = "rotation",
            spell = "slice_and_dice",
            advanced = true,
            name = "{spell:5171} Only With Bleeds",
            desc = "With {spell:1316709}, casts {spell:5171} only while {spell:703}, {spell:1316709} and {spell:1943} are all on the target. The default matches the simulated rotation.",
        },
        {
            key = "thistle_tea_during_death_mark",
            var = "Thistle Tea During Death Mark",
            section = "rotation",
            advanced = true,
            name = "{item:7676} During {spell:1316709}",
            desc = "With {spell:1316709}, uses {item:7676} at 25 energy or less while {spell:1316709} is on the target and you have fewer than 3 combo points, in place of its usual timing. The default matches the simulated rotation.",
        },
        {
            key = "thistle_tea_only_during_eureka",
            var = "Thistle Tea Only During Eureka",
            section = "rotation",
            advanced = true,
            name = "{item:7676} Only During {spell:1259812}",
            desc = "With {spell:1259812}, uses {item:7676} only while {spell:1259812} is active. The default matches the simulated rotation.",
        },
        {
            key = "shank_energy_cap",
            var = "Shank Energy Cap",
            section = "rotation",
            spell = "shank",
            advanced = true,
            unit = "energy",
            min = 0,
            max = 110,
            step = 5,
            name = "{spell:1329283} Energy Cap",
            desc = "Uses {spell:1329283} only at or below this much energy. 110 removes the cap. The default matches the simulated rotation.",
        },
        {
            key = "cooldowns_without_snd_or_death_mark",
            var = "Cooldowns Without SnD or Death Mark",
            section = "rotation",
            advanced = true,
            name = "No Wait for {spell:5171} or {spell:1316709}",
            desc = "Uses your trinkets, racial abilities and the other cooldowns the priority saves for {spell:5171} or {spell:1316709} as soon as they are ready. The default matches the simulated rotation.",
        },
        {
            key = "preparation_energy_cap",
            var = "Preparation Energy Cap",
            section = "rotation",
            spell = "preparation",
            advanced = true,
            unit = "energy",
            min = 0,
            max = 100,
            step = 5,
            name = "{spell:14185} Energy Cap",
            desc = "Uses {spell:14185} only at or below this much energy. The default matches the simulated rotation.",
        },
        {
            key = "preparation_after_vanish",
            var = "Preparation After Vanish",
            section = "rotation",
            spell = "preparation",
            advanced = true,
            name = "{spell:14185} After {spell:1856}",
            desc = "Also waits for {spell:1856} to be on cooldown before {spell:14185}. The default matches the simulated rotation.",
        },
    },
}
