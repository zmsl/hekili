-- tests/Forever/settings_page_spec.lua (settings lane C, ui-kit-review.md 5 lane C and "Testing"): the spec settings
-- page's controllers, pure (collect, scope, group, filter, bind, compose: registrations and a context in, the view
-- tree out), on fake registrations and a fake store.

-- the locale: every string its own key (as enUS)
local L = setmetatable({}, {
    __index = function(_, k)
        return k
    end,
})

local SHORT = setmetatable({}, { __mode = "k" }) -- ns.shortNames: the card's own short label of an option

local function page()
    local ns = { L = L, shortNames = SHORT }
    for _, f in ipairs({
        "src/Hekili/UI/Kit/Style.lua",
        "src/Hekili/UI/Kit/Solver.lua",
        "src/Hekili/Options/SettingsPage.lua",
    }) do
        assert(loadfile(f))("Hekili", ns)
    end
    return ns.SettingsPage
end

local P = page()

local SECTION = { name = "Bear Form (Guardian)", desc = "These settings come from the Guardian priority." }

-- Spec.lua RegisterSetting's entries: { name, default, section, info }
-- a card list as { id, title, blurb or false, field keys }
local function groups(cards)
    local t = {}
    for i, c in ipairs(cards) do
        local keys = {}
        for j, f in ipairs(c.fields) do
            keys[j] = f.key
        end
        t[i] = { c.id, c.title, c.blurb or false, keys }
    end
    return t
end

local function rawEntries()
    return {
        {
            name = "healthstone_health",
            spell = "healthstone",
            default = 30,
            item = 5509, -- the registration's item: the label draws it (icon + name)
            info = {
                type = "range",
                min = 1,
                max = 100,
                step = 1,
                name = function()
                    return "Healthstone Threshold"
                end,
                desc = "Healthstone tip",
            },
        },
        { name = "behind", default = false, info = { type = "toggle", name = "Always Behind", desc = "Behind tip" } },
        {
            name = "barkskin_cat_health",
            spell = "barkskin",
            default = 50,
            info = {
                type = "range",
                min = 1,
                max = 100,
                step = 1,
                name = "Barkskin Threshold (Cat Form)", -- the old page's name: the form told apart
                desc = "Bark tip",
            },
        },
        {
            name = "maintain_demoralizing_roar",
            spell = "demoralizing_roar",
            default = false,
            section = SECTION,
            info = { type = "toggle", name = "Maintain Demoralizing Roar", desc = "Roar tip" },
        },
        {
            name = "frenzied_regeneration_health",
            spell = "frenzied_regeneration",
            default = 25,
            section = SECTION,
            info = {
                type = "range",
                min = 1,
                max = 100,
                step = 1,
                name = "Frenzied Regeneration Threshold",
                desc = "Frenzy tip",
            },
        },
        {
            name = "fine_tune",
            default = 3,
            advanced = true,
            info = { type = "range", min = 1, max = 5, step = 1, name = "Fine tune", desc = "Advanced tip" },
        },
    }
end

local function entries()
    local e = rawEntries()
    SHORT[e[3].info.name] = function() -- barkskin_cat_health: the card's label, its title says the form
        return "Barkskin Threshold"
    end
    return e
end

local ABILITIES = {
    barkskin = { id = 22812, name = "Barkskin" },
    cat_form = { id = 768, name = "Cat Form" },
    healthstone = { id = -102, name = "Healthstone", listName = "|T538745:0|t [Healthstone]" },
    demoralizing_roar = { id = 99, name = "Demoralizing Roar" },
    frenzied_regeneration = { id = 22842, name = "Frenzied Regeneration" },
}

local function ctx(o)
    o = o or {}
    return {
        id = 100112,
        key = "feral",
        name = "Feral",
        icon = 136097,
        entries = entries(),
        abilities = ABILITIES,
        common = { healthstone_health = true },
        priority = "Feral (wowsims.com)",
        priorities = { ["Feral (wowsims.com)"] = "Feral (wowsims.com)", ["(none)"] = "(none)" },
        priorityOrder = { "Feral (wowsims.com)", "(none)" },
        packExists = true,
        potion = { list = { default = "Default", major = "{item:13444}" }, order = { "default", "major" } },
        active = o.active ~= false,
        activeText = "[icon] Active",
        advanced = o.advanced,
    }
end

-- a store over plain tables (review 2.2.3: get, set, default, reset)
local function store(values, defaults)
    local s = { values = values, defaults = defaults }
    function s.get(k)
        local v = values[k]
        if v == nil then
            return defaults[k]
        end
        return v
    end
    function s.set(k, v)
        values[k] = v
    end
    function s.default(k)
        return defaults[k]
    end
    function s.reset(keys)
        for _, k in ipairs(keys) do
            values[k] = nil
        end
    end
    return s
end

local DEFAULTS = {
    potion = "default",
    healthstone_health = 30,
    behind = false,
    barkskin_cat_health = 50,
    maintain_demoralizing_roar = false,
    frenzied_regeneration_health = 25,
    fine_tune = 3,
}

describe("the settings page controllers", function()
    -- lane SET-D: the label's icon + name come from the registration's `spell` (an ability key), never the key's words
    it("marks a label from its registration's spell field, and only from it", function()
        local e = entries()
        e[3].spell = nil -- barkskin_cat_health without its field: no icon, though its key names Barkskin
        e[2].spell = "barkskin" -- a field names the ability even when the key does not
        e[2].info.name = "Barkskin behind"
        local s = P.Collect(e, ctx())
        assert.are.equal("{spell:22812} behind", s[3].label)
        assert.are.equal("Barkskin Threshold", s[4].label) -- the card's short name (KIT-FIX), no icon
        assert.is_nil(P.AbilityOf)
    end)

    it("collects each registration as a field: kind, label with the spell's icon and name, tooltip, range", function()
        local s = P.Collect(entries(), ctx())
        local keys = {}
        for i, f in ipairs(s) do
            keys[i] = f.key
        end
        -- the potion choice first (the spec's own option), then the registrations in order
        assert.are.same({
            "potion",
            "healthstone_health",
            "behind",
            "barkskin_cat_health",
            "maintain_demoralizing_roar",
            "frenzied_regeneration_health",
            "fine_tune",
        }, keys)
        assert.are.same(
            { "choice", "slider", "toggle", "slider", "toggle", "slider", "slider" },
            (function()
                local t = {}
                for i, f in ipairs(s) do
                    t[i] = f.type
                end
                return t
            end)()
        )
        assert.are.equal("Potion", s[1].label)
        assert.are.equal("{item:13444}", s[1].list.major) -- drop-down entries carry icon tokens
        -- an item: the registration's `item` token, drawn as a spell's (icon + name, one piece, the spell colour)
        assert.are.equal("{item:5509} Threshold", s[2].label)
        -- an item setting with no `item`: the ability's list label without the brackets
        local stone = { id = -102, name = "Healthstone", listName = "|T538745:0|t [Healthstone]" }
        assert.are.equal("|T538745:0|t Healthstone Threshold", P.Mark("Healthstone Threshold", stone))
        assert.are.equal("Always Behind", s[3].label) -- no ability: as registered
        assert.are.equal("{spell:22812} Threshold", s[4].label) -- a spell: its token; the card's short name
        assert.are.equal("Maintain {spell:99}", s[5].label)
        assert.are.same({ 1, 100, 1 }, { s[4].min, s[4].max, s[4].step })
        assert.are.equal("Bark tip", s[4].tooltip)
        assert.is_true(s[1].common and s[2].common)
        assert.is_nil(s[3].common)
        assert.is_true(s[7].advanced)
    end)

    -- lane SET-D2: a choice's entries carry their ability's icon + name (the registration's `spells`), in its order
    it("marks a choice's entries from its spells field, in its sorting order", function()
        local e = {
            {
                name = "assigned_judgement",
                default = "none",
                spells = { crusader = "barkskin" },
                info = {
                    type = "select",
                    name = "Assigned judgement",
                    values = { none = "None", crusader = "Seal of the Crusader" },
                    sorting = { "none", "crusader" },
                },
            },
        }
        local s = P.Collect(e, ctx())
        assert.are.same({ none = "None", crusader = "{spell:22812}" }, s[2].list)
        assert.are.same({ "none", "crusader" }, s[2].order)
        assert.are.same({ none = "None", crusader = "Seal of the Crusader" }, e[1].info.values) -- the option is untouched
    end)

    it("refuses a registration it has no field for", function()
        local e = { { name = "odd", default = "", info = { type = "input", name = "Odd" } } }
        assert.has_error(function()
            P.Collect(e, ctx())
        end)
    end)

    it("scopes common settings to the spec and the rest to the selected priority", function()
        local s = P.Scope(P.Collect(entries(), ctx()), ctx())
        assert.are.equal("spec", s[1].scope)
        assert.are.equal("spec", s[2].scope)
        assert.are.equal("Feral (wowsims.com)", s[3].scope)
    end)

    it("groups into cards: Consumables first, the spec's own preferences, then each section in order", function()
        local cards = P.Group(P.Collect(entries(), ctx()), ctx())
        assert.are.same({
            { "feral/consumables", "Consumables", false, { "potion", "healthstone_health" } },
            { "feral/preferences", "Feral Preferences", false, { "behind", "barkskin_cat_health", "fine_tune" } },
            {
                "feral/section/maintain_demoralizing_roar",
                "Bear Form (Guardian)",
                "These settings come from the Guardian priority.",
                { "maintain_demoralizing_roar", "frenzied_regeneration_health" },
            },
        }, groups(cards))
    end)

    it("keeps a class defensive saved per spec (common) on its own card, not on Consumables", function()
        local e = entries()
        for _, x in ipairs(e) do
            if x.name == "barkskin_cat_health" or x.name == "frenzied_regeneration_health" then
                x.common = true -- the settings store marks class defensive thresholds common (owner 11-29)
            end
        end
        local fields = P.Scope(P.Collect(e, ctx()), ctx())
        for _, f in ipairs(fields) do
            if f.key == "barkskin_cat_health" or f.key == "frenzied_regeneration_health" then
                assert.are.equal("spec", f.scope)
            end
        end
        local cards = P.Group(fields, ctx())
        assert.are.same({
            { "feral/consumables", "Consumables", false, { "potion", "healthstone_health" } },
            { "feral/preferences", "Feral Preferences", false, { "behind", "barkskin_cat_health", "fine_tune" } },
            {
                "feral/section/maintain_demoralizing_roar",
                "Bear Form (Guardian)",
                "These settings come from the Guardian priority.",
                { "maintain_demoralizing_roar", "frenzied_regeneration_health" },
            },
        }, groups(cards)) -- the grouping above, unchanged
    end)

    it("keeps advanced settings in their card after a divider; a card of only advanced ones is marked", function()
        local cards = P.Filter(P.Group(P.Collect(entries(), ctx()), ctx()), ctx())
        assert.are.equal(3, #cards)
        local own = cards[2].fields
        assert.are.same(
            { "behind", "barkskin_cat_health", "divider", "fine_tune" },
            { own[1].key, own[2].key, own[3].type, own[4].key }
        )
        assert.is_true(own[3].advanced and own[4].advanced) -- both shown only with the Advanced switch
        assert.are.equal("full", own[3].style.span)
        assert.is_nil(cards[2].advancedOnly)
        local only = {
            {
                name = "fine_tune",
                default = 3,
                advanced = true,
                info = { type = "range", min = 1, max = 5, step = 1, name = "F", desc = "tip" },
            },
        }
        local c = ctx()
        c.potion = nil
        local o = P.Filter(P.Group(P.Collect(only, c), c), c)
        assert.are.equal(1, #o)
        assert.is_true(o[1].advancedOnly) -- shown only with the switch on
        assert.are.equal("fine_tune", o[1].fields[1].key) -- no divider before nothing
        assert.are.same({}, P.Filter(P.Group(P.Collect({}, c), c), c)) -- an empty card is dropped
    end)

    it("gives every card a title: an untitled section falls back to the spec's preferences title", function()
        local e = entries()
        e[#e + 1] = {
            name = "untitled_one",
            default = false,
            section = { name = "" },
            info = { type = "toggle", name = "Untitled", desc = "tip" },
        }
        local c = ctx()
        c.entries = e
        local st = store({ package = "Feral (wowsims.com)", disabled = false }, DEFAULTS)
        local tree = P.View(c, st)
        local n = 0
        for _, card in ipairs(tree.children) do
            if card.type == "card" then
                n = n + 1
                assert.is_true(type(card.title) == "string" and card.title ~= "", card.id)
            end
        end
        assert.are.equal(4, n)
        assert.are.equal("Feral Preferences", tree.children[5].title)
    end)

    -- (SET-S F5) a power's amount is a translated format string with the client's power name in it, so a language
    -- that sets a unit against its number without a space (zhCN) gets none
    it("builds a power's amount from the locale's own format: no extra space where the language has none", function()
        local ns = { shortNames = SHORT }
        ns.L = setmetatable({ ["%s %s"] = "%s%s" }, { __index = L })
        for _, f in ipairs({
            "src/Hekili/UI/Kit/Style.lua",
            "src/Hekili/UI/Kit/Solver.lua",
            "src/Hekili/Options/SettingsPage.lua",
        }) do
            assert(loadfile(f))("Hekili", ns)
        end
        local ctx = {
            powerName = function()
                return "能量"
            end,
        }
        local _, amount = ns.SettingsPage.Unit("energy", ctx)
        assert.are.equal("53能量", string.format(amount, "53"))
        local _, plain = P.Unit("energy", {
            powerName = function()
                return "Energy"
            end,
        })
        assert.are.equal("53 Energy", string.format(plain, "53"))
        local _, pct = P.Unit("energy", {
            powerName = function()
                return "100%"
            end,
        }) -- a % in a name stays literal
        assert.are.equal("5 100%", string.format(pct, "5"))
    end)

    -- (owner 11-30, in-game "60secon", "Default (60seconds)"): a registration declares a unit KIND; the box shows the
    -- number only, the tooltip states the unit on its own line after the description, the default line is spaced;
    -- a power's name is the client's (ctx.powerName: GlobalStrings), the rest the locale's
    it(
        "states a setting's unit on its own tooltip line and in the spaced default, a power by the client's name",
        function()
            local function range(key, unit, desc)
                return {
                    name = key,
                    default = 5,
                    unit = unit,
                    info = { type = "range", min = 0, max = 120, step = 1, name = key, desc = desc },
                }
            end
            local c = ctx()
            c.entries = {
                range("delay", "seconds", "Delay tip"),
                range("pool", "energy", "Pool tip"),
                range("rage_min", "rage"),
                range("points", "combo_points", "Points tip"),
                range("share", "percent", "Share tip"),
                range("plain", nil, "Plain tip"),
            }
            c.powerName = function(k)
                return k == "energy" and "Energie" or nil -- the client's ENERGY; no RAGE here: the key stands in
            end
            local st = store(
                { delay = 60 },
                { delay = 60, pool = 50, rage_min = 20, points = 5, share = 40, plain = 3 }
            )
            local f = {}
            for _, x in ipairs(P.Collect(c.entries, c)) do
                f[x.key] = P.BindField(x, st, c)
            end
            assert.are.equal("Delay tip\nEntered in seconds.", f.delay.tooltip)
            assert.are.equal("|cffffd100Default:|r 60 |4second:seconds;\nIn APL: settings.delay", f.delay.footer)
            assert.are.equal("Pool tip\nEntered in Energie.", f.pool.tooltip)
            assert.are.equal("|cffffd100Default:|r 50 Energie\nIn APL: settings.pool", f.pool.footer)
            assert.are.equal("Entered in rage.", f.rage_min.tooltip) -- no description: the unit line alone
            assert.are.equal("|cffffd100Default:|r 20 rage\nIn APL: settings.rage_min", f.rage_min.footer)
            assert.are.equal("Points tip\nEntered in combo points.", f.points.tooltip)
            assert.are.equal(
                "|cffffd100Default:|r 5 |4combo point:combo points;\nIn APL: settings.points",
                f.points.footer
            )
            assert.are.equal("Share tip\nEntered in percent.", f.share.tooltip)
            assert.are.equal("|cffffd100Default:|r 40%\nIn APL: settings.share", f.share.footer)
            assert.are.equal("Plain tip", f.plain.tooltip) -- no unit: no line
            assert.are.equal("|cffffd100Default:|r 3\nIn APL: settings.plain", f.plain.footer)
            -- every kind the registry takes says its line and its amount
            for kind in pairs(P.UNITS) do
                local line, amount = P.Unit(kind, c)
                assert.is_true(type(line) == "string" and line:find("%S") ~= nil, kind)
                assert.is_true(string.format(amount, "7"):find("7", 1, true) ~= nil, kind)
            end
            assert.is_nil(P.Unit(nil, c))
        end
    )

    it("binds value, default and the changed marker; a card is changed when one of its fields is", function()
        local st = store({ barkskin_cat_health = 35, behind = false }, DEFAULTS)
        local cards = P.Bind(P.Filter(P.Group(P.Collect(entries(), ctx()), ctx()), ctx()), st, ctx())
        local bark, behind, potion = cards[2].fields[2], cards[2].fields[1], cards[1].fields[1]
        assert.are.equal(35, bark.value)
        assert.are.equal(50, bark.default)
        assert.are.equal("|cffffd100Default:|r %s", L["|cffffd100Default:|r %s"])
        assert.are.equal("|cffffd100Default:|r 50\nIn APL: settings.barkskin_cat_health", bark.footer)
        assert.are.equal("|cffffd100Default:|r 50", bark.changed) -- the Default line alone
        assert.are.equal("|cffffd100Default:|r off\nIn APL: settings.behind", behind.footer)
        assert.is_nil(behind.changed) -- a stored value equal to the default is not a change
        assert.are.equal("|cffffd100Default:|r Default\nIn APL: settings.potion", potion.footer)
        assert.is_true(cards[2].changed)
        assert.is_false(cards[1].changed)
        st.set("barkskin_cat_health", 50)
        P.BindField(bark, st, ctx())
        assert.is_nil(bark.changed)
    end)

    it(
        "with no priority, disables the per-priority fields and says why; common fields and the page's own stay",
        function()
            local none = ctx()
            none.priority, none.packExists = "(none)", false
            local st = store({ package = "(none)", disabled = false, barkskin_cat_health = 35 }, DEFAULTS)
            local tree = P.View(none, st)
            local byKey = {}
            local function walk(n)
                if n.key then
                    byKey[n.key] = n
                end
                for _, c in ipairs(n.children or {}) do
                    walk(c)
                end
                for _, c in ipairs(n.left or {}) do -- the header's own columns
                    walk(c)
                end
                for _, r in ipairs(n.rows or {}) do
                    for _, c in ipairs(r.children) do
                        walk(c)
                    end
                end
            end
            walk(tree)
            local note = L["Select a priority to change this setting."]
            for _, k in ipairs({ "behind", "maintain_demoralizing_roar" }) do
                assert.is_true(byKey[k].disabled, k)
                assert.are.equal("|cffffd100Default:|r off\n" .. note .. "\nIn APL: settings." .. k, byKey[k].footer)
            end
            for _, k in ipairs({ "potion", "healthstone_health", "package", "disabled" }) do
                assert.is_nil(byKey[k].disabled, k)
            end
            -- a common field (a class defensive threshold, as in the game: HealthOption) stays enabled and keeps its
            -- changed marker (the Default line only); a selected priority enables the rest again
            local e = entries()
            for _, x in ipairs(e) do
                if x.name == "barkskin_cat_health" or x.name == "frenzied_regeneration_health" then
                    x.common = true
                end
            end
            none.entries = e
            byKey = {}
            local view = P.View(none, st)
            walk(view)
            local bark = view.children[3].children[2]
            assert.are.equal("barkskin_cat_health", bark.key)
            assert.is_nil(bark.disabled)
            assert.is_nil(byKey.frenzied_regeneration_health.disabled)
            assert.are.equal(
                "|cffffd100Default:|r 25\nIn APL: settings.frenzied_regeneration_health",
                byKey.frenzied_regeneration_health.footer
            )
            assert.is_true(byKey.behind.disabled)
            assert.are.equal("|cffffd100Default:|r 50", bark.changed)
            none.packExists = true
            local behind = byKey.behind
            P.BindField(behind, st, none)
            assert.is_nil(behind.disabled)
            assert.are.equal("|cffffd100Default:|r off\nIn APL: settings.behind", behind.footer)
        end
    )

    it(
        "composes the page: full width, the header (icon, name, Active, Disable; Priority, spyglass; Advanced), titled cards",
        function()
            local st = store({ package = "Feral (wowsims.com)", disabled = false }, DEFAULTS)
            local tree = P.View(ctx(), st)
            assert.are.equal("page", tree.type)
            assert.are.equal("feral", tree.id)
            assert.is_nil(tree.style and tree.style.maxWidth) -- the cards fill the window (owner 11-30)
            local head = tree.children[1]
            assert.are.same(
                { "header", "feral/header", 136097, "Feral" },
                { head.type, head.id, head.icon, head.title }
            )
            -- the left column: Active (ticked and greyed while active), then Disable (the footer row's, moved here)
            local active, disable = head.left[1], head.left[2]
            assert.are.equal(2, #head.left)
            assert.are.same(
                { "switch", "activate", "Active", true },
                { active.type, active.action, active.label, active.value }
            )
            assert.is_true(active.disabled)
            assert.are.equal("To switch, tick Active on another specialization's page.", active.tooltip)
            assert.are.same(
                { "feral/disabled", "disabled", "toggle", "Disable" },
                { disable.id, disable.key, disable.type, disable.label }
            )
            assert.are.equal("No recommendations while this specialization is active.", disable.tooltip)
            assert.is_false(disable.value) -- the store's value, bound as before
            assert.is_nil(disable.footer) -- no setting: no default
            -- the right column: a labelled form
            assert.are.equal(2, #head.rows)
            local prio, set = head.rows[1], head.rows[2]
            assert.are.equal("Priority", prio.label)
            assert.are.same({ "feral/package", "feral/open" }, { prio.children[1].id, prio.children[2].id })
            assert.are.equal("Feral (wowsims.com)", prio.children[1].value)
            assert.is_nil(prio.children[1].footer) -- the priority is no setting: no default, no reset
            assert.are.equal("Priority", prio.children[1].label) -- the tooltip's title (fix round 1: I3)
            assert.is_true(prio.children[1].bare) -- no label room beside the drop-down
            local open = prio.children[2]
            assert.are.same({ "icon", "open", P.OPEN }, { open.type, open.action, open.icon }) -- the old spyglass
            assert.is_string(open.tooltip)
            assert.are.equal("Settings", set.label)
            local adv = set.children[1]
            assert.are.same({ "switch", "advanced", "Show advanced settings" }, { adv.type, adv.action, adv.label })
            assert.is_nil(adv.disabled) -- the fixture has an advanced setting (fine_tune)
            assert.is_string(adv.tooltip)
            local inactive = P.View(ctx({ active = false }), st).children[1].left[1]
            assert.are.same({ "switch", "activate", false }, { inactive.type, inactive.action, inactive.value })
            assert.is_nil(inactive.disabled)
            assert.is_truthy(inactive.tooltip:find("Feral", 1, true)) -- names the spec
            local plain = ctx()
            plain.entries = {}
            local none = P.View(plain, st).children[1].rows[2].children[1]
            assert.is_true(none.disabled) -- no advanced setting: greyed, and says so
            assert.are.equal("This specialization has no advanced settings yet.", none.tooltip)
            local ids = {}
            for i = 2, #tree.children do -- the footer row is gone: the last child is a card
                local c = tree.children[i]
                assert.are.equal("card", c.type)
                assert.is_true(type(c.title) == "string" and c.title ~= "")
                assert.are.equal(P.COLUMNS, c.style.columns)
                assert.are.equal("number", type(c.style.columns)) -- a most: fewer only when a field would not fit
                ids[#ids + 1] = c.id
                for _, f in ipairs(c.children) do
                    if f.type ~= "divider" then
                        assert.is_string(f.tooltip, f.key) -- a tooltip on every setting
                        assert.is_string(f.footer, f.key) -- and its default shown
                    end
                end
            end
            assert.are.same(
                { "feral/consumables", "feral/preferences", "feral/section/maintain_demoralizing_roar" },
                ids
            )
        end
    )
end)
