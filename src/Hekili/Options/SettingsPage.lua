local _, ns = ...
-- Options/SettingsPage.lua (settings lane C): the spec settings page's controllers, pure Lua (no frames, no game
-- reads; busted loads this file alone). A spec's setting registrations (Spec.lua RegisterSetting's entries) and a
-- context (Options/SettingsPageView.lua's P.Context: the spec, the locale, the class abilities, the priorities) in,
-- the page's view tree out, in six steps: collect, scope, group, filter, bind, compose. Every string comes in
-- translated (ns.L); `{spell:id}` / `{item:id}` tokens are the only markup (the kit resolves them). Every view node
-- carries a stable id ("<spec>/<key>"). The renderer (SettingsPageView.lua) turns the tree into UI kit controls.

local L = ns.L
local P = ns.SettingsPage or {}
ns.SettingsPage = P

local format, find, sub, concat = string.format, string.find, string.sub, table.concat
local type, ipairs, pairs, tostring, error = type, ipairs, pairs, tostring, error

P.COLUMNS = 2 -- every card's most columns (the kit uses fewer when a field would not fit: owner 11-30)
P.OPEN = "communities-icon-searchmagnifyingglass" -- the old page's spyglass (its openPackage image), an atlas

local KINDS = { toggle = "toggle", range = "slider", select = "choice" }

local function call(v)
    if type(v) == "function" then
        return v()
    end
    return v
end

-- (owner 11-30) a setting's unit KIND (RegisterSetting's `unit`, checked there): the box shows the number only; the
-- tooltip says the unit on its own line, the default line the amount. [kind] = { line, amount format } from the
-- locale, or true: a power, named by the client (ctx.powerName: its GlobalStrings ENERGY, RAGE...). A count's amount
-- uses the client's plural code |4singular:plural; (GlobalStrings SECONDS "|4Second:Seconds;"): "1 combo point".
P.UNITS = {
    seconds = { L["Entered in seconds."], L["%s |4second:seconds;"] },
    percent = { L["Entered in percent."], L["%s%%"] },
    combo_points = { L["Entered in combo points."], L["%s |4combo point:combo points;"] },
    mana = true,
    rage = true,
    energy = true,
    focus = true,
    runic_power = true,
}

--- kind's tooltip line and its amount format ("%s |4second:seconds;"; nil, nil with no kind). A power the client does
--- not name reads as its key.
function P.Unit(kind, ctx)
    local u = kind and P.UNITS[kind]
    if u == true then
        local name = ctx.powerName and ctx.powerName(kind) or (kind:gsub("_", " "))
        -- the amount's own format: the locale places the number and the power name ("%s %s"; zhCN joins them with no space)
        return format(L["Entered in %s."], name), format(L["%s %s"], "%s", (name:gsub("%%", "%%%%")))
    elseif u then
        return u[1], u[2]
    end
end

--- `text` (a tooltip), then the unit's line on its own (none without a unit).
function P.UnitLine(text, kind, ctx)
    local line = P.Unit(kind, ctx)
    if not line then
        return text
    end
    return text and text ~= "" and (text .. "\n" .. line) or line
end

--- `label` with ability `a`'s name drawn as icon + name: a spell's `{spell:id}` token (the kit resolves it through
--- Hekili:GetSpellLinkWithTexture); for an item, the setting's `item` as an `{item:id}` token (drawn as a spell's:
--- owner 11-30), else its list label without the brackets; unchanged when the label does not name it.
function P.Mark(label, a, item)
    if type(a) ~= "table" or type(a.name) ~= "string" or a.name == "" then
        return label
    end
    local mark = (type(a.id) == "number" and a.id > 0) and format("{spell:%d}", a.id)
        or (item and format("{item:%d}", item))
        or (type(a.listName) == "string" and (a.listName:gsub("%[(.-)%]", "%1")))
    local s, e = find(label, a.name, 1, true)
    if not mark or not s then
        return label
    end
    return sub(label, 1, s - 1) .. mark .. sub(label, e + 1)
end

-- a choice's entries, each value its registration's `spells` names drawn as that ability's icon + name (a copy)
local function marked(values, spells, ctx)
    if not spells then
        return values
    end
    local out = {}
    for v, label in pairs(values) do
        local a = spells[v] and ctx.abilities[spells[v]]
        out[v] = a and P.Mark(a.name, a) or label
    end
    return out
end

--- collect: the spec's own Potion choice (ctx.potion), then each registration, as a field node.
function P.Collect(entries, ctx)
    local out = {}
    if ctx.potion then
        out[1] = {
            key = "potion",
            type = "choice",
            label = L["Potion"],
            tooltip = L["Unless otherwise specified in the priority, the selected potion will be recommended."],
            list = ctx.potion.list,
            order = ctx.potion.order,
            common = true,
            consumable = true,
            apl = true, -- `settings.potion` resolves (the spec's profile); the header's Priority and Disable are not set here
        }
    end
    for _, e in ipairs(entries) do
        local o = e.info
        local kind = KINDS[o.type]
        if not kind then
            error("settings page: " .. tostring(e.name) .. " is a " .. tostring(o.type) .. " option (no field for it)")
        end
        out[#out + 1] = {
            key = e.name,
            type = kind,
            -- the card's own short name when the option has one (ns.HealthOption: the card's title says the form);
            -- the registration's `spell` and `item`
            label = P.Mark(
                call(ns.shortNames and ns.shortNames[o.name] or o.name) or e.name,
                e.spell and ctx.abilities[e.spell],
                e.item
            ),
            tooltip = P.UnitLine(call(o.desc), e.unit, ctx),
            min = o.min,
            max = o.max,
            step = o.step,
            amount = select(2, P.Unit(e.unit, ctx)), -- the default line's "%s |4second:seconds;"
            list = kind == "choice" and marked(call(o.values), e.spells, ctx) or nil,
            order = kind == "choice" and o.sorting or nil,
            section = e.section,
            apl = true, -- a registration: Engine.FillSettings gives it to `settings.<key>`
            advanced = e.advanced or nil,
            common = (e.common or ctx.common[e.name]) and true or nil, -- saved per spec (P.Scope)
            -- the shared content's settings are the consumables (Healthstone, Healing Potion) but those it registers
            -- `own` (Shared:RegisterSetting; SettingsPageView leaves them out of ctx.common): the spec's own card
            consumable = ctx.common[e.name] or nil, -- placed on the Consumables card (P.Group)
        }
    end
    return out
end

--- The settings priority `pack` (its saved table) reads: { [key] = true } for each `settings.<key>` in any string of
--- any entry of its lists (L2071: what a priority uses is derived from its text, never registered; a custom or
--- imported priority alike), and each of `keys` ({ [key] = true }, the spec's registered settings) written bare, the
--- state's fallback (L2121 m4; not after a `.`, and never the `action` field). A read from class code cannot be
--- scanned: that setting shows on every tab no priority's text reads it. Options only, never per update.
function P.Reads(pack, keys)
    local out = {}
    for _, list in pairs(type(pack) == "table" and type(pack.lists) == "table" and pack.lists or {}) do
        for _, entry in ipairs(type(list) == "table" and list or {}) do
            for f, v in pairs(type(entry) == "table" and entry or {}) do
                if type(v) == "string" then
                    for k in v:gmatch("settings%.([%w_]+)") do
                        out[k] = true
                    end
                    if keys and f ~= "action" then
                        for dot, w in v:gmatch("(%.?)([%a_][%w_]*)") do
                            if dot == "" and keys[w] then
                                out[w] = true
                            end
                        end
                    end
                end
            end
        end
    end
    return out
end

-- whether a priority of `tabs` reads setting `key`
local function readByAny(tabs, key)
    for _, t in ipairs(tabs) do
        if t.reads[key] then
            return true
        end
    end
    return false
end

--- tabs (lane SET-E, set-e-design.md): ctx.tabs, the spec's priorities in the drop-down's order ({ name, label,
--- reads }), get a strip when there are two or more and one of them reads a per-priority setting (E3). The tab shown is
--- ctx.pick's when it is one (the session's pick), else the running priority's, else the first (E4); it is set as
--- ctx.tab, the priority the store binds the per-priority fields to. Its fields: every shared one (common), and each
--- per-priority one its priority reads, or that no priority's text reads (one read from code shows on every tab).
--- Returns the fields and the strip node (nil: no strip, the fields as they came).
function P.Tabs(fields, ctx)
    local tabs = ctx.tabs or {}
    local any = false
    for _, f in ipairs(#tabs >= 2 and fields or {}) do
        any = any or (not f.common and readByAny(tabs, f.key))
    end
    if not any then
        ctx.tab = nil
        return fields, nil
    end
    local shown
    for _, t in ipairs(tabs) do
        shown = shown or (t.name == ctx.pick and t) or nil
    end
    for _, t in ipairs(tabs) do
        shown = shown or (t.name == ctx.priority and t) or nil
    end
    shown = shown or tabs[1]
    ctx.tab = shown.name
    local out, advanced = {}, false
    for _, f in ipairs(fields) do
        local read = readByAny(tabs, f.key)
        advanced = advanced or f.advanced or false -- (E9) any tab's: every field is on some tab
        if f.common or shown.reads[f.key] or not read then
            out[#out + 1] = f
        end
    end
    local strip = { id = ctx.key .. "/tabs", type = "tabs", marker = L["Hekili uses this priority now."], tabs = {} }
    strip.advanced = advanced
    local tip = L["Show and change this priority's settings. The Priority drop-down above picks the one Hekili uses."]
    for i, t in ipairs(tabs) do
        local marked = t.name == ctx.priority or nil
        strip.tabs[i] = {
            id = ctx.key .. "/tab/" .. i,
            name = t.name,
            label = t.label,
            selected = t == shown or nil,
            marked = marked,
            tooltip = marked and (tip .. "\n" .. strip.marker) or tip,
        }
    end
    return out, strip
end

--- scope: the layer each setting is saved in: "spec" for a common one (a consumable, a class defensive), else the
--- shown priority's (the tab's, P.Tabs; with no strip the selected priority's).
function P.Scope(fields, ctx)
    for _, f in ipairs(fields) do
        f.scope = f.common and "spec" or ctx.tab or ctx.priority
    end
    return fields
end

--- group: the cards: Consumables (the consumables) first, then the spec's own (no section), then each section (a
--- registration's `section`: title and blurb) in the order it first appears. `prefix` (default the spec's key) starts
--- every card id, `ownTitle` (default "<Spec> Preferences") titles the no-section card: a tab's cards (P.View).
function P.Group(fields, ctx, prefix, ownTitle)
    local key = prefix or ctx.key
    local common = { id = key .. "/consumables", title = L["Consumables"], fields = {} }
    local own = { id = key .. "/preferences", title = ownTitle or format(L["%s Preferences"], ctx.name), fields = {} }
    local cards, bySection = { common, own }, {}
    for _, f in ipairs(fields) do
        local card = own
        if f.consumable then -- not `common`: a class defensive is saved per spec but stays on its own card
            card = common
        elseif f.section then
            card = bySection[f.section]
            if not card then
                local title = f.section.name -- every card has a title (owner 11-30): else the spec's own
                title = (type(title) == "string" and title ~= "") and title or own.title
                card = { id = key .. "/section/" .. f.key, title = title, blurb = f.section.desc, fields = {} }
                bySection[f.section] = card
                cards[#cards + 1] = card
            end
        end
        card.fields[#card.fields + 1] = f
    end
    return cards
end

--- filter: each card's advanced settings after its other ones and a divider (both `advanced`: the page's Advanced
--- switch shows them in place); a card of advanced settings only is `advancedOnly`; a card with none is dropped.
function P.Filter(cards)
    local out = {}
    for _, c in ipairs(cards) do
        local plain, adv = {}, {}
        for _, f in ipairs(c.fields) do
            local t = f.advanced and adv or plain
            t[#t + 1] = f
        end
        if #plain > 0 and #adv > 0 then
            plain[#plain + 1] = { type = "divider", advanced = true, style = { span = "full" } }
        end
        for _, f in ipairs(adv) do
            plain[#plain + 1] = f
        end
        c.fields, c.advancedOnly = plain, (#adv > 0 and #adv == #plain) or nil
        if #plain > 0 then
            out[#out + 1] = c
        end
    end
    return out
end

-- a value as the player reads it: on/off, the choice's entry, the number with its unit ("60 seconds")
local function shown(f, v)
    if f.type == "toggle" then
        return v and L["on"] or L["off"]
    elseif f.type == "choice" then
        return f.list and f.list[v] or tostring(v)
    end
    local n = ns.UIKit.FormatValue(v, f.step)
    return f.amount and format(f.amount, n) or n
end

--- bind (one field): its value from `store`, its default, the tooltip's "Default: x" line (generated from the bound
--- default, never written into a string: review 2.3) and the changed text (that line, while the value differs).
--- A field with no default (the priority, Disable) gets neither. A per-priority field (P.Scope) with no priority
--- (ctx.packExists false: "(none)" or a deleted one, where the store refuses the write) is disabled, and its tooltip says
--- why.
function P.BindField(f, store, ctx)
    f.value = store.get(f.key)
    f.default = store.default(f.key)
    f.disabled = (f.scope ~= nil and f.scope ~= "spec" and not (ctx.tab or ctx.packExists)) or nil -- a tab names one
    -- the code a priority reads the setting by, last in the tooltip (owner 11-30); the key is code, never translated
    local apl = f.apl and format(L["In APL: %s"], "settings." .. f.key) or nil
    if f.default == nil then
        f.footer, f.changed = apl, nil
        return f
    end
    local default = format(L["|cffffd100Default:|r %s"], shown(f, f.default))
    f.changed = f.value ~= f.default and default or nil
    f.footer = default
    if f.disabled then
        f.footer = f.footer .. "\n" .. L["Select a priority to change this setting."]
    end
    if apl then
        f.footer = f.footer .. "\n" .. apl
    end
    return f
end

--- bind: every field of every card; a card is changed (its Reset enabled) while one of its fields is.
function P.Bind(cards, store, ctx)
    for _, c in ipairs(cards) do
        c.changed = false
        for _, f in ipairs(c.fields) do
            if f.type ~= "divider" then
                P.BindField(f, store, ctx)
                -- a hidden advanced field (the switch off) is not the card's to reset
                c.changed = c.changed or (f.changed ~= nil and (ctx.advanced or not f.advanced))
            end
        end
    end
    return cards
end

P.LOCK = "|A:QuestSharing-QuestLog-Padlock:14:14|a " -- a built-in preset's mark (the Forever client's atlas)

--- (1.2.0 presets, L2328) The header's preset picker from ctx.presets ({ builtIns = { { name, label } }, mine = {
--- names }, selected, builtIn (the selected one is), changed }): the built-ins (locked) on top, a line, the player's;
--- the selected entry says when the values differ from it; Save and Revert act only then; Rename and Delete only on
--- the player's own.
function P.PresetNode(ctx)
    local pr = ctx.presets
    local list, order = {}, {}
    for _, b in ipairs(pr.builtIns) do
        list[b.name], order[#order + 1] = P.LOCK .. b.label, b.name
    end
    if #pr.mine > 0 then
        order[#order + 1] = ns.UIKit.DIVIDER
    end
    for _, name in ipairs(pr.mine) do
        list[name], order[#order + 1] = name, name
    end
    if pr.changed and list[pr.selected] then
        list[pr.selected] = format(L["%s (changed)"], list[pr.selected])
    end
    return {
        id = ctx.key .. "/preset",
        type = "presets",
        list = list,
        order = order,
        value = pr.selected,
        canSave = pr.changed or false,
        canRevert = pr.changed or false,
        texts = {
            label = L["Preset"],
            tooltip = L["A saved set of this specialization's settings. Pick one to use its values; Save keeps your changes in it."]
                .. (pr.desc and "\n\n" .. pr.desc or ""),
            save = L["Save"],
            saveTip = pr.builtIn and L["Save your changes as a new preset."] or L["Save your changes in this preset."],
            revert = L["Revert"],
            revertTip = L["Undo your changes: back to this preset's values."],
            menuTip = L["More preset actions"],
        },
        menu = {
            { key = "saveas", text = L["Save as New Preset..."] },
            { key = "rename", text = L["Rename..."], disabled = pr.builtIn or nil },
            { key = "delete", text = L["Delete"], disabled = pr.builtIn or nil },
            { divider = true },
            { key = "export", text = L["Export"] },
            { key = "import", text = L["Import..."] },
        },
    }
end

--- compose: the page: the header band (the spec's icon and name, then the Active and Disable check boxes, left; the
--- Priority choice with the spyglass and the Advanced switch as labelled rows, right), then the cards (at most
--- P.COLUMNS columns, a Reset icon in the title row).
function P.Compose(ctx, cards, store, strip, tabCards)
    local key = ctx.key
    local priority = P.BindField({
        id = key .. "/package",
        key = "package",
        type = "choice",
        label = L["Priority"], -- the tooltip's title; the header's row is what names it on the page
        bare = true, -- so the drop-down takes no room for the label
        tooltip = L["The priority Hekili uses for this specialization's recommendations."],
        list = ctx.priorities,
        order = ctx.priorityOrder,
    }, store, ctx)
    local hasAdvanced = strip and strip.advanced or false
    for _, c in ipairs(cards) do
        for _, f in ipairs(c.fields) do
            hasAdvanced = hasAdvanced or (f.advanced and f.type ~= "divider") or false
        end
    end
    local advanced = {
        id = key .. "/advanced",
        type = "switch",
        action = "advanced",
        label = L["Show advanced settings"],
        value = ctx.advanced and true or false,
        disabled = not hasAdvanced or nil,
        tooltip = hasAdvanced and L["Show each card's advanced settings in orange, below its other settings."]
            or L["This specialization has no advanced settings yet."],
    }
    local active = {
        id = key .. "/active",
        type = "switch",
        action = "activate",
        label = L["Active"],
        value = ctx.active and true or false,
        -- (owner 11-30) the active spec's box is greyed: switching is ticking another spec's empty box
        disabled = ctx.active or nil,
        tooltip = ctx.active and L["To switch, tick Active on another specialization's page."]
            or format(
                L["Recommend for %s from now on. The choice is kept for your current talent tree: " .. "a talent swap to another tree activates the specialization chosen for that one (also " .. "|cFFFFD100/hekili spec name|r)."],
                ctx.name
            ),
    }
    local disable = P.BindField({
        id = key .. "/disabled",
        key = "disabled",
        type = "toggle",
        label = L["Disable"],
        tooltip = L["No recommendations while this specialization is active."],
    }, store, ctx)
    local tree = {
        id = key,
        type = "page",
        hasAdvanced = hasAdvanced,
        children = {
            {
                id = key .. "/header",
                type = "header",
                icon = ctx.icon,
                title = ctx.name,
                left = { active, disable },
                rows = {
                    {
                        id = key .. "/header/priority",
                        label = L["Priority"],
                        children = {
                            priority,
                            {
                                id = key .. "/open",
                                type = "icon",
                                action = "open",
                                icon = P.OPEN,
                                tooltip = L["Open this priority and its action lists."],
                                disabled = not ctx.packExists,
                            },
                        },
                    },
                    { id = key .. "/header/settings", label = L["Settings"], children = { advanced } },
                    -- (1.2.0 presets) the third row: only where the context has the spec's presets
                    ctx.presets and { id = key .. "/header/preset", label = L["Preset"], children = { P.PresetNode(ctx) } }
                        or nil,
                },
            },
        },
    }
    local function card(c)
        local node = {
            id = c.id,
            type = "card",
            title = c.title,
            blurb = c.blurb,
            style = { columns = P.COLUMNS },
            changed = c.changed,
            advancedOnly = c.advancedOnly,
            reset = format(L["Reset %s to defaults"], c.title),
            children = {},
        }
        for i, f in ipairs(c.fields) do
            f.id = f.type == "divider" and c.id .. "/advanced" or key .. "/" .. f.key
            node.children[i] = f
        end
        tree.children[#tree.children + 1] = node
    end
    for _, c in ipairs(cards) do
        card(c)
    end
    if strip then -- (lane SET-E) the shared cards above, the shown priority's own under the strip
        tree.children[#tree.children + 1] = strip
        tree.tabs = strip
        for _, c in ipairs(tabCards) do
            card(c)
        end
        local shown = false -- a card the switch off leaves on screen
        for _, c in ipairs(tabCards) do
            shown = shown or not c.advancedOnly
        end
        if not shown then -- (E10) none, or only advanced ones (review M-3): the line goes with the switch on
            tree.children[#tree.children + 1] = {
                id = key .. "/tab/none",
                type = "text",
                text = L["This priority has no settings of its own."],
                hideAdvanced = #tabCards > 0 or nil,
            }
        end
    end
    return tree
end

--- The view tree of the spec in `ctx`, bound to `store` (get, set, default, reset).
function P.View(ctx, store)
    local fields, strip = P.Tabs(P.Collect(ctx.entries or {}, ctx), ctx)
    fields = P.Scope(fields, ctx)
    if not strip then
        local cards = P.Filter(P.Group(fields, ctx), ctx)
        return P.Compose(ctx, P.Bind(cards, store, ctx), store)
    end
    -- (E1, E13a) the shared fields' cards above the strip; the shown priority's own in cards of the same titles under it
    local shared, own = {}, {}
    for _, f in ipairs(fields) do
        local t = f.scope == "spec" and shared or own
        t[#t + 1] = f
    end
    local top = P.Bind(P.Filter(P.Group(shared, ctx), ctx), store, ctx)
    local below = P.Bind(P.Filter(P.Group(own, ctx, ctx.key .. "/tab", L["Priority Preferences"]), ctx), store, ctx)
    return P.Compose(ctx, top, store, strip, below)
end
