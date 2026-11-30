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

local format, find, sub, concat, gmatch = string.format, string.find, string.sub, table.concat, string.gmatch
local type, ipairs, tostring, error = type, ipairs, tostring, error

P.COLUMNS = 2 -- every card's most columns (the kit uses fewer when a field would not fit: owner 11-30)
P.OPEN = "communities-icon-searchmagnifyingglass" -- the old page's spyglass (its openPackage image), an atlas

local KINDS = { toggle = "toggle", range = "slider", select = "choice" }

local function call(v)
    if type(v) == "function" then
        return v()
    end
    return v
end

--- The class ability a setting's key names: the longest run of the key's words that is an ability key
--- (barkskin_cat_health: barkskin; maintain_demoralizing_roar: demoralizing_roar), or nil.
--- shortcut: inferred from the key; upgrade to a registration field when the settings generator (lane D) writes one.
function P.AbilityOf(key, abilities)
    local parts = {}
    for w in gmatch(key, "[^_]+") do
        parts[#parts + 1] = w
    end
    for len = #parts, 1, -1 do
        for i = 1, #parts - len + 1 do
            local a = abilities[concat(parts, "_", i, i + len - 1)]
            if a then
                return a
            end
        end
    end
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
            -- the card's own short name when the option has one (ns.HealthOption: the card's title says the form)
            label = P.Mark(
                call(ns.shortNames and ns.shortNames[o.name] or o.name) or e.name,
                P.AbilityOf(e.name, ctx.abilities),
                e.item
            ),
            tooltip = call(o.desc),
            min = o.min,
            max = o.max,
            step = o.step,
            unit = e.unit,
            list = kind == "choice" and call(o.values) or nil,
            section = e.section,
            advanced = e.advanced or nil,
            common = (e.common or ctx.common[e.name]) and true or nil, -- saved per spec (P.Scope)
            -- shortcut: the shared content's settings are the consumables (Healthstone, Healing Potion); a shared
            -- setting that is not one needs its own marker
            consumable = ctx.common[e.name] or nil, -- placed on the Consumables card (P.Group)
        }
    end
    return out
end

--- scope: the layer each setting is saved in: "spec" for a common one (a consumable, a class defensive), else the
--- selected priority's (one priority on today's pages; the priority tabs pass each tab's).
function P.Scope(fields, ctx)
    for _, f in ipairs(fields) do
        f.scope = f.common and "spec" or ctx.priority
    end
    return fields
end

--- group: the cards: Consumables (the consumables) first, then the spec's own (no section), then each section (a
--- registration's `section`: title and blurb) in the order it first appears.
function P.Group(fields, ctx)
    local key = ctx.key
    local common = { id = key .. "/consumables", title = L["Consumables"], fields = {} }
    local own = { id = key .. "/preferences", title = format(L["%s Preferences"], ctx.name), fields = {} }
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

-- a value as the player reads it: on/off, the choice's entry, the number with its unit
local function shown(f, v)
    if f.type == "toggle" then
        return v and L["on"] or L["off"]
    elseif f.type == "choice" then
        return f.list and f.list[v] or tostring(v)
    end
    return ns.UIKit.FormatValue(v, f.step, f.unit)
end

--- bind (one field): its value from `store`, its default, the tooltip's "Default (x)" line (generated from the bound
--- default, never written into a string: review 2.3) and the changed text (that line, while the value differs).
--- A field with no default (the priority, Disable) gets neither. A per-priority field (P.Scope) with no priority
--- (ctx.packExists false: "(none)" or a deleted one, where the store refuses the write) is disabled, and its tooltip says
--- why.
function P.BindField(f, store, ctx)
    f.value = store.get(f.key)
    f.default = store.default(f.key)
    f.disabled = (f.scope ~= nil and f.scope ~= "spec" and not ctx.packExists) or nil
    if f.default == nil then
        f.footer, f.changed = nil, nil
        return f
    end
    f.footer = format(L["Default |cffffd100(%s)|r"], shown(f, f.default))
    f.changed = f.value ~= f.default and f.footer or nil
    if f.disabled then
        f.footer = f.footer .. "\n" .. L["Select a priority to change this setting."]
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

--- compose: the page: the header row (the Priority choice and the spyglass left; the Advanced and Active switches
--- right), the cards (at most P.COLUMNS columns, a Reset icon in the title row), the Disable row.
function P.Compose(ctx, cards, store)
    local key = ctx.key
    local priority = P.BindField({
        id = key .. "/package",
        key = "package",
        type = "choice",
        label = L["Priority"],
        tooltip = L["The priority Hekili uses for this specialization's recommendations."],
        list = ctx.priorities,
        order = ctx.priorityOrder,
    }, store, ctx)
    local hasAdvanced = false
    for _, c in ipairs(cards) do
        for _, f in ipairs(c.fields) do
            hasAdvanced = hasAdvanced or (f.advanced and f.type ~= "divider") or false
        end
    end
    local right = {
        id = key .. "/switches",
        type = "row",
        style = { justify = "end" },
        children = {
            {
                id = key .. "/advanced",
                type = "switch",
                action = "advanced",
                label = L["Advanced"],
                value = ctx.advanced and true or false,
                disabled = not hasAdvanced or nil,
                tooltip = hasAdvanced and L["Show each card's advanced settings in orange, below its other settings."]
                    or L["This specialization has no advanced settings yet."],
            },
            {
                id = key .. "/active",
                type = "switch",
                action = "activate",
                label = L["Active"],
                value = ctx.active and true or false,
                -- (owner 11-30) the active spec's box is greyed: switching is ticking another spec's empty box
                disabled = ctx.active or nil,
                tooltip = ctx.active and L["To switch, tick Active on another specialization's page."] or format(
                    L["Recommend for %s from now on. The choice is kept for your current talent tree: " .. "a talent swap to another tree activates the specialization chosen for that one (also " .. "|cFFFFD100/hekili spec name|r)."],
                    ctx.name
                ),
            },
        },
    }
    local tree = {
        id = key,
        type = "page",
        hasAdvanced = hasAdvanced,
        children = {
            {
                id = key .. "/header",
                type = "row",
                children = {
                    {
                        id = key .. "/header/priority",
                        type = "row",
                        style = { justify = "start" },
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
                    right,
                },
            },
        },
    }
    for _, c in ipairs(cards) do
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
    tree.children[#tree.children + 1] = {
        id = key .. "/footer",
        type = "row",
        style = { justify = "start" },
        children = {
            P.BindField({
                id = key .. "/disabled",
                key = "disabled",
                type = "toggle",
                label = format(L["Disable %s"], ctx.name),
                tooltip = L["No recommendations while this specialization is active."],
            }, store, ctx),
        },
    }
    return tree
end

--- The view tree of the spec in `ctx`, bound to `store` (get, set, default, reset).
function P.View(ctx, store)
    local cards = P.Filter(P.Group(P.Scope(P.Collect(ctx.entries or {}, ctx), ctx), ctx), ctx)
    return P.Compose(ctx, P.Bind(cards, store, ctx), store)
end
