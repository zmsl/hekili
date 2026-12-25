local addon, ns = ...
-- UI/Kit/Gallery.lua (UI kit core, lane B): the hidden developer gallery, `/hek uikit` (unlisted; English only, no
-- locale strings: developer output). Every kit control in every state (plain, changed, advanced, disabled, long text,
-- spell and item names, data the client has not loaded), a page-width drag, an outlines switch (each control's box,
-- padding box and type name), a soak button (build and release the page many times) and a build-time readout.
-- The page sits in a stock scroll frame here: in the options window AceConfig's scroll hosts it the same way.
-- Spell and item tokens come from the registry at runtime (no class content named here), plus an id no client knows.

local K = ns.UIKit
local AceGUI = LibStub("AceGUI-3.0")
local Hekili = _G[addon]

local format, pairs, ipairs, sort, type, tostring, select =
    string.format, pairs, ipairs, table.sort, type, tostring, select
local debugprofilestop = debugprofilestop

local UNKNOWN_ID = 999999 -- no client has it: the "not loaded" rows stay so, after one failed request

local state = { width = 640, long = false, advanced = true }
local values, defaults = {}, {}
local gallery -- { frame, page, readout }

-- a few spell ids and two item ids (first and last) from the registry, sorted by key so the page is the same each time
local function samples()
    local spells, item, lastItem = {}, nil, nil
    local keys = {}
    for key, a in pairs(Hekili.Engine.Registry.Abilities() or {}) do
        if type(key) == "string" and type(a) == "table" then
            keys[#keys + 1] = key
        end
    end
    sort(keys)
    local abilities = Hekili.Engine.Registry.Abilities()
    for _, key in ipairs(keys) do
        local a = abilities[key]
        if type(a.item) == "number" and a.item > 0 then
            item, lastItem = item or a.item, a.item
        elseif type(a.id) == "number" and a.id > 0 and #spells < 3 then
            spells[#spells + 1] = a.id
        end
    end
    return spells, item, lastItem
end

local function spellTok(id)
    return id and format("{spell:%d}", id) or "a spell"
end

local LONG = " that is much longer than any English label, the way a translated one can be, so it has to wrap"

local function text(s)
    return state.long and (s .. LONG) or s
end

-- the stored value; `start` seeds a "changed" row with a value off its default
local function value(key, default, start)
    if defaults[key] == nil then
        defaults[key] = default
    end
    if values[key] == nil then
        if start ~= nil then
            values[key] = start
        else
            values[key] = default
        end
    end
    return values[key]
end

local function changedText(key, shown)
    if values[key] ~= defaults[key] then
        return "default " .. tostring(shown or defaults[key])
    end
end

-- A field bound to the fake store: a value change updates the field in place (no rebuild: review 2.3).
local function bind(field, key, default, shown, start)
    field:SetValue(value(key, default, start))
    field:SetChanged(changedText(key, shown and shown(defaults[key])))
    field:SetCallback("OnValueChanged", function(_, _, v)
        values[key] = v
        field:SetChanged(changedText(key, shown and shown(defaults[key])))
    end)
end

local function toggle(parent, key, label, o)
    o = o or {}
    local f = AceGUI:Create("HekiliKitToggle")
    f:SetLabel(text(label))
    f:SetTooltip("What this does to the recommendations: " .. label .. ".", "Default: " .. tostring(o.default or false))
    bind(f, key, o.default or false, nil, o.start)
    f:SetAdvanced(o.advanced)
    f:SetDisabled(o.disabled)
    if o.style then
        f:SetStyle(o.style)
    end
    parent:AddChild(f)
    return f
end

local function slider(parent, key, label, o)
    local f = AceGUI:Create("HekiliKitSlider")
    f:SetLabel(text(label))
    f:SetSliderValues(o.min, o.max, o.step)
    -- the settings page's form (owner 11-30): the number alone in the box, the unit on the tooltip's own line
    local unit = o.unit and (" " .. o.unit) or ""
    local function amount(v)
        return K.FormatValue(v, o.step) .. unit
    end
    f:SetTooltip(
        "A number the priority compares with." .. (o.unit and ("\nEntered in " .. o.unit .. ".") or ""),
        "Default: " .. amount(o.default)
    )
    bind(f, key, o.default, amount, o.start)
    f:SetAdvanced(o.advanced)
    f:SetDisabled(o.disabled)
    if o.style then
        f:SetStyle(o.style)
    end
    parent:AddChild(f)
    return f
end

local function choice(parent, key, label, list, order, o)
    o = o or {}
    local f = AceGUI:Create("HekiliKitChoice")
    f:SetLabel(text(label))
    f:SetList(list, order)
    f:SetTooltip("Pick one.", "Default: " .. tostring(list[o.default]))
    bind(f, key, o.default, function(v)
        return list[v]
    end, o.start)
    f:SetAdvanced(o.advanced)
    f:SetDisabled(o.disabled)
    parent:AddChild(f)
    return f
end

local function card(page, title, blurb, style)
    local c = AceGUI:Create("HekiliKitCard")
    c:SetTitle(title)
    c:SetBlurb(blurb)
    if style then
        c:SetStyle(style)
    end
    page:AddChild(c)
    return c
end

local function label(parent, s, o)
    local t = AceGUI:Create("HekiliKitText")
    t:SetText(s)
    if o and o.color then
        t:SetColor(o.color)
    end
    if o and o.style then
        t:SetStyle(o.style)
    end
    parent:AddChild(t)
    return t
end

local function button(parent, s, o)
    local b = AceGUI:Create("HekiliKitButton")
    b:SetText(s)
    if o and o.style then
        b:SetStyle(o.style)
    end
    if o and o.disabled then
        b:SetDisabled(true, "Why it is off.")
    end
    if o and o.onClick then
        b:SetCallback("OnClick", o.onClick)
    end
    parent:AddChild(b)
    return b
end

local build -- forward: the header's advanced switch rebuilds

-- the topics the sample texts' names stand for, and the window behind them
local infos = {
    buff = { title = "Buffs", kind = "Category", summary = "What is on you.", see = { "up", "spell" } },
    up = {
        title = "Up",
        kind = "Property",
        summary = "True while it is on you.",
        details = "It turns false the moment the buff ends.",
        example = "buff.x.up|time<3",
        type = "Yes/No",
        value = "Yes",
        see = { "buff", "spell" },
    },
    spell = { title = "{spell:6603}", kind = "Ability", spell = 6603, see = { "up" } },
}
local function info(key)
    return infos[key]
end
local function openInfo(key)
    K.Info.Open({ key = key, info = info, parent = gallery.frame, words = { back = "Back", see = "See also" } })
end

-- things to pick from, under two headers: named spells, one the client has not loaded, one that is off, one long name
local function groups()
    local spells = samples()
    local named, plain = { label = "Named Things", sub = "from the client", items = {} }, { label = "Plain Things", items = {} }
    for i, id in ipairs(spells) do
        named.items[i] = { key = "s" .. i, text = spellTok(id), icon = ns.Facade.C_Spell.GetSpellTexture(id) }
    end
    named.items[#named.items + 1] = { key = "missing", text = "Not loaded {spell:" .. UNKNOWN_ID .. "}", icon = 134400 }
    for i = 1, 300 do
        plain.items[i] = {
            key = "p" .. i,
            text = text("Thing " .. i),
            sub = i % 7 == 0 and "a second line" or nil,
            icon = 132000 + i,
            disabled = i % 11 == 5,
            reason = "Why it is off.",
        }
    end
    return { named, plain }
end

local function flat()
    local all = groups()
    return all[2].items
end

-- One field that names one thing of many; `o` over a sample's usual options.
local function pick(key, name, start, o)
    local f = AceGUI:Create("HekiliKitSelect")
    o.label, o.tip, o.value = name, "Pick one of the list, or search for it.", value(key, start)
    o.unknown, o.noSearch = "Not in the list: %s. Kept as written.", "Nothing to search."
    o.itemTip = function(item)
        return { title = item.text, kind = "Sample", summary = "Help for this one." }
    end
    if o.search then
        o.search.title, o.search.parent, o.search.placeholder = name, gallery.frame, "Search"
        o.search.words = { accept = "Accept", cancel = "Cancel", none = "No matches.", pick = "Pick one first." }
    end
    o.onChange = function(v)
        values[key] = v
    end
    f:SetOptions(o)
    return f
end

-- The list in its uses: a long one searched from a box, a grid of icons, rows of controls on shared columns, rows of
-- texts with linked names, and rows with children.
local function lists(page)
    local function list(parent, o)
        local l = AceGUI:Create("HekiliKitList")
        l:SetOptions(o)
        parent:AddChild(l)
        return l
    end
    local spells, item = samples()
    local c = card(page, "List", "10,000 rows; type to search, Up and Down in the box move the pick.", { columns = 1 })
    local first, second = { label = "First half", sub = "1 to 5000", items = {} }, { label = "Second half", items = {} }
    for i = 1, 10000 do
        local half = i <= 5000 and first.items or second.items
        half[#half + 1] = {
            key = i,
            text = i % 50 == 3 and spells[1] and spellTok(spells[1]) or text("Row " .. i),
            icon = i % 3 > 0 and 134400 or nil,
            marker = i % 9 == 4 and "error" or i % 9 == 7 and "warning" or i % 9 == 8 and "off" or nil,
            tip = i % 50 == 3 and { spell = spells[1] } or i == 1 and item and { item = item } or "Help for row " .. i,
            disabled = i % 11 == 5,
            reason = "Why it is off.",
        }
    end
    local find = AceGUI:Create("HekiliKitInput")
    c:AddChild(find)
    local long
    local function search(query)
        long:SetRows(K.GroupRows({ first, second }, { query = query }))
    end
    find:SetOptions({ label = "Search", placeholder = "Search", onChange = search })
    find:SetCallback("OnArrowPressed", function(_, _, key)
        if key == "UP" or key == "DOWN" then
            long:Step(key == "DOWN" and 1 or -1)
        end
    end)
    long = list(c, { height = 200, empty = "No matches." })
    search("")

    c = card(page, "Icon grid", nil, { columns = 1 })
    local icons = {}
    for i = 1, 2000 do
        icons[i] = { key = i, icon = 132000 + i, text = "Icon " .. i }
    end
    list(c, { layout = "grid", cellSize = 36, height = 160, rows = icons, selected = 40 })

    c = card(page, "Rows of controls", "Click a grip or the free part of a row to pick it.", { columns = 1 })
    local function row(key, indent)
        local op = AceGUI:Create("HekiliKitChoice")
        op:SetList({ a = "is above", b = "is below" }, { "a", "b" })
        op:SetValue("a")
        op:SetBare(true)
        local what = pick("cell" .. key, nil, "s1", { getGroups = groups, search = {} })
        local cells = { what = what, op = op, n = tostring(key * 10) }
        return { key = key, text = text("Check " .. key), indent = indent, cells = cells }
    end
    list(c, {
        columns = {
            { key = "text", width = "fill" },
            { key = "what", width = 140 },
            { key = "op", width = 110 },
            { key = "n", width = 60, align = "end" },
        },
        handle = "Select",
        rows = { row(1), row(2, 1), row(3, 2), row(4, 3), row(5) },
        selected = 2,
        detail = function(r)
            local line = AceGUI:Create("HekiliKitRow")
            for _, name in ipairs({ "Move Up", "Delete" }) do
                button(line, name .. " " .. r.key, { onClick = function() end })
            end
            return line
        end,
    })

    c = card(page, "Rows to drag", "Drag a row by its handle to move it, a group with all it holds.", { columns = 1 })
    local plan, moving = {}, nil
    for i, name in ipairs({ "Opener", "First", "Second", "Empty Group", "Main", "Third", "Last" }) do
        local group = i == 1 or i == 4 or i == 5
        plan[i] = { key = i, text = text(name), holds = group or nil, indent = (group or i == 7) and 0 or 1 }
    end
    local function block(key) -- the places of the row and of the last one in it
        local from = 1
        while plan[from].key ~= key do
            from = from + 1
        end
        local to = from
        while plan[to + 1] and plan[to + 1].indent > plan[from].indent do
            to = to + 1
        end
        return from, to
    end
    moving = list(c, {
        rows = plan,
        handle = "Click to pick.",
        drag = {
            handle = "Click to pick. Drag to move.",
            canDrop = function()
                return true
            end,
            onDrop = function(row, place)
                local from, to = block(row.key)
                local taken = {}
                for i = 1, to - from + 1 do
                    taken[i] = table.remove(plan, from)
                end
                local at, last = block(place.key)
                local deeper = place.where == "first" and 1 or 0
                local by = plan[at].indent + deeper - row.indent
                at = place.where == "after" and last + 1 or at + deeper
                for i, r in ipairs(taken) do
                    r.indent = r.indent + by
                    table.insert(plan, at + i - 1, r)
                end
                moving:SetRows(plan)
            end,
        },
    })

    c = card(page, "Linked names in rows", "Hover and click a name; a click anywhere on a row, a name too, picks it.", { columns = 1 })
    local linked
    local function condition(key, s, from, to, topic)
        local t = AceGUI:Create("HekiliKitText")
        t:SetOptions({
            text = s,
            spans = { { from = from, to = to, kind = "name", key = topic } },
            colors = { name = "link" },
            tip = info,
            onOpen = openInfo,
        })
        return { key = key, tip = "The row's own help " .. key, cells = { text = t, n = tostring(key) } }
    end
    local function conditions() -- made anew at each pick, as an editor does
        return {
            condition(1, "{spell:6603} is up", 1, 12, "spell"),
            condition(2, "Time to die is above 3 | the buff is up", 38, 39, "up"),
            condition(3, "Buffs of yours", 1, 5, "buff"),
        }
    end
    linked = list(c, {
        columns = { { key = "text", width = "fill" }, { key = "n", width = 60, align = "end" } },
        rows = conditions(),
        onSelect = function()
            linked:SetRows(conditions())
        end,
    })

    c = card(page, "Rows with children", nil, { columns = 1 })
    list(c, {
        rows = { { key = 1, text = "Cycle Targets" }, { key = 2, text = "Line Cooldown" } },
        children = function(r)
            return r.key == 1 and { { key = 11, text = "Max Targets" }, { key = 12, text = "Target Condition" } } or nil
        end,
    })
end

--- The gallery's content on `page` (released and built again on each call).
local editorsCards -- below
local function content(page)
    local spells, item, lastItem = samples()
    local s1, s2, s3 = spells[1], spells[2], spells[3]

    -- the header row: a choice in the left slot, a toggle in the right one
    local head = AceGUI:Create("HekiliKitRow")
    page:AddChild(head)
    local order = { "a", "b", "c" }
    choice(
        head,
        "priority",
        "Priority",
        { a = spellTok(s1) .. " First", b = spellTok(s2) .. " Second", c = "Third" },
        order,
        { default = "a" }
    )
    local adv = toggle(head, "advanced", "Show advanced settings", { default = true })
    adv:SetCallback("OnValueChanged", function(_, _, v) -- a structure change: the page is built again
        values.advanced, state.advanced = v, v
        build()
    end)

    -- the spec header (sample data): icon and title, two check boxes, then two labelled rows
    local function bag() -- the helpers add to a parent: this one only collects
        return {
            AddChild = function(self, w)
                self[#self + 1] = w
            end,
        }
    end
    local left, prio, more = bag(), bag(), bag()
    toggle(left, "h_active", "Active", { default = true })
    toggle(left, "h_disable", "Disable")
    choice(
        prio,
        "h_priority",
        "Priority",
        { a = spellTok(s1) .. " First", b = "Second" },
        { "a", "b" },
        { default = "a" }
    )
    prio[1]:SetBare(true) -- as the settings page's: the row's label names it
    local spy = AceGUI:Create("HekiliKitIcon")
    spy:SetIcon("communities-icon-searchmagnifyingglass", 24)
    prio[2] = spy
    toggle(more, "h_advanced", "Show advanced settings")
    -- the preset picker (sample data): a locked built-in, a line, two of the player's; the second one changed
    state.preset = state.preset or "mine"
    local picker = AceGUI:Create("HekiliPresetPicker")
    picker:SetTexts({
        label = "Preset",
        tooltip = "A sample preset list.",
        save = "Save",
        saveTip = "Saves the sample.",
        revert = "Revert",
        revertTip = "Reverts the sample.",
        menuTip = "More actions",
    })
    picker:SetPresets(
        { default = "|A:QuestSharing-QuestLog-Padlock:14:14|a Default", mine = "Mine (changed)", other = "Other" },
        { "default", ns.UIKit.DIVIDER, "mine", "other" },
        state.preset
    )
    picker:SetState(state.preset == "mine", state.preset == "mine")
    picker:SetMenu({ { key = "saveas", text = "Save as..." }, { divider = true }, { key = "export", text = "Export" } })
    picker:SetCallback("OnValueChanged", function(_, _, v)
        state.preset = v
        build()
    end)
    local header = AceGUI:Create("HekiliSpecHeader")
    page:AddChild(header)
    header:SetContent({
        icon = spells[1] and ns.Facade.C_Spell.GetSpellTexture(s1) or nil,
        title = text("Sample Spec"),
        left = left,
        rows = {
            { label = "Priority", children = prio },
            { label = "Settings", children = more },
            { label = "Preset", children = { picker } },
        },
    })

    -- the tab strip (sample data): the selected tab, a marked one, and labels long enough to wrap when narrow
    state.tab = state.tab or 1
    local tabs = AceGUI:Create("HekiliKitTabs")
    page:AddChild(tabs)
    local list = {}
    for i, name in ipairs({ "First Sample (example.com)", "Second Sample (example.com)", "Third Sample (example.com)" }) do
        list[i] = { label = name, selected = i == state.tab, marked = i == 1, tooltip = "Shows this sample's cards." }
    end
    tabs:SetTabs(list)
    tabs:SetCallback("OnTabSelected", function(_, _, i)
        state.tab = i
        build()
    end)

    local c = card(page, "Toggles", "Every toggle state; the action slot holds a reset button.")
    local reset = AceGUI:Create("HekiliKitButton")
    reset:SetText("Reset to defaults")
    reset:SetCallback("OnClick", function()
        for k in pairs(values) do
            if k ~= "advanced" then
                values[k] = defaults[k]
            end
        end
        build()
    end)
    c:SetAction(reset)
    toggle(c, "t_plain", "Plain toggle")
    toggle(c, "t_changed", "Changed toggle", { default = true, start = false })
    toggle(c, "t_spell", "Use " .. spellTok(s1))
    toggle(c, "t_missing", "Not loaded {spell:" .. UNKNOWN_ID .. "}")
    toggle(c, "t_disabled", "Disabled toggle", { disabled = true })
    if state.advanced then
        toggle(c, "t_adv", "Advanced toggle", { advanced = true })
    end

    c = card(page, "Sliders", "The compact row: label, slider and value; the label goes above when the row is narrow.")
    slider(c, "s_plain", "Percent", { min = 0, max = 100, step = 1, unit = "percent", default = 40 })
    slider(c, "s_changed", "Seconds", { min = 0, max = 5, step = 0.1, unit = "seconds", default = 1.5, start = 2.3 })
    slider(c, "s_disabled", "Disabled slider", { min = 0, max = 10, step = 1, default = 3, disabled = true })
    if state.advanced then
        slider(c, "s_adv", "Advanced " .. spellTok(s2), { min = 1, max = 5, step = 1, default = 2, advanced = true })
    end
    slider(
        c,
        "s_full",
        "A slider spanning the card",
        { min = 0, max = 1, step = 0.05, default = 0.5, style = { span = "full" } }
    )

    c = card(page, "Choices", "The stock drop-down inside a kit field; entries show icon and name.")
    local list = { a = spellTok(s1), b = spellTok(s2), c = spellTok(s3), x = "Not loaded {spell:" .. UNKNOWN_ID .. "}" }
    local lorder = { "a", "b", "c", "x" }
    choice(c, "c_plain", "Choice", list, lorder, { default = "a" })
    choice(c, "c_changed", "Changed choice", list, lorder, { default = "b", start = "c" })
    choice(c, "c_disabled", "Disabled choice", list, lorder, { default = "a", disabled = true })
    if state.advanced then
        choice(c, "c_adv", "Advanced choice", list, lorder, { default = "c", advanced = true })
    end

    c = card(page, "Text, divider, button", "Three columns; a divider and a text spanning the card.", { columns = 3 })
    label(c, text("Spell: " .. spellTok(s1)))
    label(c, text(item and ("Item: {item:" .. item .. "}") or "Item: (no item in this class's registry)"))
    label(c, "Not loaded: {item:" .. UNKNOWN_ID .. "}", { color = "dim" })
    local d = AceGUI:Create("HekiliKitDivider")
    d:SetStyle({ span = "full" })
    c:AddChild(d)
    if lastItem then -- the game's item tooltip with our line under it; no label here names it, so its data may come late
        local icon = AceGUI:Create("HekiliKitIcon")
        icon:SetOptions({
            texture = select(5, ns.Facade.C_Item.GetItemInfoInstant(lastItem)),
            tip = { item = lastItem, text = "Our help line, under the item's own." },
        })
        c:AddChild(icon)
    end
    button(c, "Button")
    button(c, "Disabled button", { disabled = true })
    label(
        c,
        text("A text spanning all three columns, in the dim colour."),
        { color = "dim", style = { span = "full" } }
    )

    c = card(page, "Stack row", "A wrapping row stack; the middle child grows.", {
        layout = "stack",
        direction = "row",
        wrap = true,
        align = "center",
    })
    button(c, "One")
    button(c, "Grows", { style = { grow = 1 } })
    button(c, "Three")
    label(c, text("A label in the row"))

    c = card(page, "Grid by width", "Columns at least 200 wide: drag the page width to see them reflow.", {
        columns = { minWidth = 200 },
    })
    for i = 1, 5 do
        toggle(c, "g" .. i, "Cell " .. i)
    end

    -- (K0) the form row (12b): every control on the same label, field and action columns, one height a row; an issue
    -- changes no height. The layout checks read this card.
    c = card(page, "Form", "Each row is a control and its issue slot.", { columns = 1, gap = 0 })
    c:SetCollapsible(true)
    c:SetSummary("5 rows")
    c:SetIssue(true)
    c:SetInfo(function() end)
    choice(c, "f_type", "Entry Type", { a = "Use Ability", b = "Set Variable" }, { "a", "b" }, { default = "a" })
        :SetForm(true)
    local function field(key, name, o)
        local f = AceGUI:Create("HekiliKitInput")
        o.label, o.tip, o.value = text(name), "What it is for.", value(key, o.value)
        o.onChange = function(v)
            values[key] = v
        end
        f:SetOptions(o)
        c:AddChild(f)
        return f
    end
    field("f_name", "Name", { value = "burst", placeholder = "a name" })
    field("f_value", "Value", {
        value = "2+x",
        monospace = true,
        unit = "sec",
        validate = function(s)
            return tonumber(s) ~= nil, tonumber(s) == nil and "Must be a number." or nil
        end,
        actions = { { text = "{ }", tip = "Edit", onClick = function() end } },
    })
    slider(c, "f_max", "Max Targets", { min = 0, max = 10, step = 1, default = 3, advanced = true }):SetForm(true)
    toggle(c, "f_on", "Enabled", { default = true }):SetForm(true)

    c = card(page, "Cut body", nil, { columns = 1, gap = 0 })
    c:SetMaxLines(5)
    for i = 1, 7 do
        label(c, "Row " .. i)
    end
    local foot = AceGUI:Create("HekiliKitText")
    foot:SetText("Result: the last line, never scrolled")
    c:SetFooter(foot)

    lists(page)

    c = card(page, "Notices and dialogs", "Each banner tone; a dialog over this window, one over that, a prompt.", {
        columns = 1,
    })
    for _, tone in ipairs({ "info", "warning", "error" }) do
        local n = AceGUI:Create("HekiliKitNotice")
        n:SetOptions({ text = text("A " .. tone .. " line."), tone = tone, action = { text = "Act", onClick = function() end } })
        c:AddChild(n)
    end
    local function dialog(parent)
        K.Dialog.Open({
            title = "A dialog",
            subtitle = "It covers its own window only: move, cast and open bags while it is up.",
            notice = "A notice line.",
            parent = parent,
            build = function(body, dlg)
                local f = AceGUI:Create("HekiliKitInput")
                f:SetOptions({ label = "Name", placeholder = "Escape leaves the box first" })
                body:AddChild(f)
                button(body, "Open another", { onClick = function()
                    dialog(dlg)
                end })
            end,
            width = 640,
            buttons = { { key = "accept", text = "Accept", accept = true }, { key = "cancel", text = "Cancel" } },
        })
    end
    button(c, "Open a dialog", { onClick = function()
        dialog(gallery.frame)
    end })
    button(c, "Open a prompt", { onClick = function()
        K.Prompt.Open({
            title = "New List",
            text = "Name it.",
            input = { value = "" },
            choices = { { key = "ok", text = "OK" }, { key = "cancel", text = "Cancel", accept = false } },
            parent = gallery.frame,
        })
    end })

    -- text whose names answer the pointer, the info window behind them, the code box one line, many, marked and read only
    c = card(page, "Info and code", "Hover a coloured name, click it; type a | in a box; the hint follows the caret.", {
        columns = 1,
    })
    local st = AceGUI:Create("HekiliKitText")
    st:SetOptions({
        text = "{spell:6603} is up, and a|b stays as written.",
        spans = { { from = 1, to = 12, kind = "name", key = "spell" }, { from = 17, to = 18, kind = "name", key = "up" } },
        colors = { name = "link" },
        tip = info,
        onOpen = openInfo,
    })
    c:AddChild(st)
    local pack = { colors = { name = "link", number = "gold" } }
    function pack.tokenize(s)
        local out = {}
        for from, word, to in s:gmatch("()(%w+)()") do
            out[#out + 1] = { from = from, to = to - 1, kind = tonumber(word) and "number" or "name", key = infos[word] and word }
        end
        return out
    end
    local function code(o)
        local box = AceGUI:Create("HekiliKitCode")
        o.pack, o.tip, o.onOpen = pack, info, openInfo
        box:SetOptions(o)
        c:AddChild(box)
        return box
    end
    code({ label = text("One line"), text = "buff.x.up|time<3", hint = true, actions = { { text = "+", tip = "Hands the text out" } } })
    code({ label = text("Many lines"), text = "buff.up &\n3 | up", lines = { 3, 6 }, hint = true }):SetIssues({
        { from = 11, to = 11, severity = "error" },
        { from = 15, to = 16, severity = "warning" },
    })
    code({ label = text("Read only"), text = "buff.x.up|time<3", readOnly = true })
    code({ label = text("Off"), text = "buff.up", disabled = true, reason = "Why it is off." })

    -- the field that names one thing of many, and the search behind its "…": every shape the pop-up has
    c = card(page, "Select and search", "The drop-down, or … to search; Up, Down and Enter work in the search box.", {
        columns = 1,
        gap = 0,
    })
    local chips = {
        { key = "all", text = "All" },
        { key = "odd", text = "Odd", match = function(t) return tonumber(t.text:match("%d+")) % 2 == 1 end },
    }
    for _, f in ipairs({
        pick("p_group", text("Grouped"), "s1", { getGroups = groups, itemSort = "label", search = {} }),
        pick("p_flat", text("Flat"), "p2", { getItems = flat, search = { chips = chips } }),
        pick("p_grid", text("Icons"), "p3", { getItems = flat, search = { layout = "grid", cellSize = 36 } }),
        pick("p_none", text("Not searchable"), "a", { items = { { key = "a", text = "Only" }, { key = "b", text = "Two" } } }),
        pick("p_unknown", text("Unknown"), "burst|phase", { getGroups = groups, search = {} }),
        pick("p_off", text("Off"), "s1", { getGroups = groups, search = {}, disabled = true, reason = "Why it is off." }),
    }) do
        f:SetForm(true)
        c:AddChild(f)
    end

    -- the status pill in every colour, the segmented control (plain and disabled), the check-box grid
    c = card(page, "Status, segmented, check-box grid", "Pills in each colour; a one-of choice; a filtered grid.", {
        layout = "stack",
        direction = "row",
        wrap = true,
        align = "center",
    })
    for _, p in ipairs({ { "good", "Managed" }, { "dim", "Yours" }, { "advanced", "Pending" }, { "gold", "Gold" } }) do
        local pill = AceGUI:Create("HekiliStatus")
        pill:SetText(text(p[2]))
        pill:SetColor(p[1])
        c:AddChild(pill)
    end
    local SEGS = { { key = "all", text = "All" }, { key = "a", text = "Group A" }, { key = "b", text = "Group B" } }
    for _, disabled in ipairs({ false, true }) do
        local seg = AceGUI:Create("HekiliSegmented")
        seg:SetList(SEGS)
        seg:SetValue(value("seg", "all"))
        seg:SetDisabled(disabled, "Why it is off.")
        seg:SetCallback("OnValueChanged", function(_, _, v)
            values.seg = v
        end)
        c:AddChild(seg)
    end

    c = card(page, "Check-box grid", "Search, segment filter, note and count; three columns, then two below.")
    for _, cols in ipairs({ 3, 2 }) do
        local items = {}
        for i = 1, 9 do
            local key = "cg" .. i
            local id = spells[(i - 1) % #spells + 1]
            items[i] = {
                key = key,
                text = text("Item " .. i),
                icon = id and ns.Facade.C_Spell.GetSpellTexture(id) or nil,
                value = value(key, i % 4 ~= 0),
                group = i % 2 == 0 and "a" or "b",
                color = i % 2 == 0 and "gold" or "dim",
                tooltip = "Item " .. i .. " of the grid.",
            }
        end
        local grid = AceGUI:Create("HekiliCheckGrid")
        grid:SetStyle({ span = "full", columns = cols })
        grid:SetSearch("Search")
        local segs = {}
        for i, s in ipairs(SEGS) do
            segs[i] = { key = s.key, text = s.text }
            if s.key ~= "all" then
                segs[i].match = function(item)
                    return item.group == s.key
                end
            end
        end
        grid:SetSegments(segs, "all")
        grid:SetCountFormat("%d of %d on")
        grid:SetNote("|cffffd100Gold|r: group A   |cffa19d92Dim|r: group B")
        grid:SetEmptyText("Nothing matches.")
        grid:SetItems(items)
        grid:SetCallback("OnValueChanged", function(_, _, key, v)
            values[key] = v
        end)
        c:AddChild(grid)
    end
    editorsCards(page)
end

-- Edit Conditions, Edit Entry and Edit Priority (lanes E1V to E3V): the windows on made-up texts with the loaded class's own names; nothing is saved

-- each: the button, the condition ("AURA" and "ABILITY": the first names the class has), other fields of the input, and values
-- now by text: made up as well, for the game answers only for an entry that is saved
local HOSTS = {
    { "Change a value (1 to 5)", "buff.AURA.up&(active_enemies>1|!cooldown.ABILITY.ready)", { resultLabel = "Action Result" } },
    { "Fix a Not (6)", "!(active_enemies+10)>50" },
    {
        "Whole number (7)",
        "active_enemies-2",
        { restrict = { resultType = "integer", min = 1 }, resultLabel = "Max Cycle Targets" },
        { ["active_enemies-2"] = 0, active_enemies = 2 },
    },
    { "Number (8)", "moving", { restrict = { resultType = "number" } } },
    { "Number or yes/no (8)", "moving", { restrict = { resultType = "value" } } },
    { "Empty", "" },
    { "Moving values (4)", "active_enemies>30&moving&!(active_enemies+10)>50", nil, function(n) -- another value with every look
        return { active_enemies = n, ["active_enemies>30"] = n > 30, moving = n % 4 < 2 }
    end },
    { "Read-only", "buff.AURA.up&active_enemies>1", { readOnly = true, notice = "Read-only in combat." } },
    { "20 checks", ("active_enemies>1&"):rep(19) .. "buff.AURA.remains<3" },
}

-- the same for Edit Entry, with an entry
local ENTRIES = {
    {
        "Every card",
        {
            action = "ABILITY",
            enabled = true,
            criteria = "buff.AURA.up&(active_enemies>1|moving)",
            cycle_targets = 1,
            max_cycle_targets = "3",
            target_if = "target.time_to_die>5",
            line_cd = "3",
            focus = 2,
            caption = "Now",
        },
    },
    { "Set Variable", { action = "variable", enabled = true, var_name = "many", op = "set", value = "active_enemies-2" } },
    {
        "Errors in three cards",
        { action = "ABILITY", enabled = true, criteria = "moving&", target_if = "active_enemies>", label_if = "moving moving" },
    },
    {
        "Off, with a comment",
        { action = "ABILITY", enabled = false, use_off_gcd = "moving", cycle_targets = 0, criteria = "moving -- on foot" },
    },
    { "New", { enabled = true } },
    { "Moving values", { action = "ABILITY", enabled = true, criteria = "active_enemies>30&moving" }, nil, function(n)
        return { active_enemies = n, ["active_enemies>30"] = n > 30, moving = n % 4 < 2 }
    end },
    { "Read-only", { action = "ABILITY", enabled = true, criteria = "moving" }, { readOnly = true, notice = "Read-only in combat." } },
}

local function first(names, kind)
    for _, g in ipairs(names.groups(kind)) do
        for _, item in ipairs(g.items) do
            return item.key
        end
    end
    return kind
end

-- and for Edit Priority, with action lists
local ONE = { { action = "ABILITY", enabled = true, criteria = "moving" } }
local LISTS = {
    {
        "A few lists",
        {
            default = {
                { action = "ABILITY", enabled = true, criteria = "buff.AURA.up" },
                { action = "call_action_list", enabled = true, list_name = "many", criteria = "active_enemies>1" },
                { action = "variable", enabled = false, var_name = "ready", value = "active_enemies-2" },
            },
            many = { { action = "ABILITY", enabled = true }, { action = "wait", enabled = true, sec = "1" } },
        },
    },
    { "A list nobody calls", { default = ONE, opener = ONE } },
    { "Old errors", { default = { { action = "ABILITY", enabled = true, criteria = "moving&" }, { action = "nobody_knows", enabled = true } } } },
    { "Two hundred entries", { default = 200 } },
    { "Moving values", { default = ONE }, nil, function(n)
        return { moving = n % 4 < 2 }
    end },
    { "Read-only", { default = ONE }, { readOnly = true, notice = "Read-only in combat." } },
}

local TITLES = { EditConditions = "Edit Conditions", EditEntry = "Edit Entry", EditPriority = "Edit Priority" }

local function editor(which, host, said)
    local Input = ns.AplInput
    local names = Input.Names(Hekili.State.spec.id, {})
    local function fill(text)
        if type(text) == "string" then
            text = text:gsub("AURA", first(names, "aura")):gsub("ABILITY", first(names, "ability"))
        end
        return text
    end
    local function filled(from)
        local out = {}
        for key, v in pairs(from) do
            out[key] = fill(v)
        end
        return out
    end
    local entry = which == "EditEntry" and filled(host[2]) or nil
    local lists = which == "EditPriority" and {} or nil
    for name, given in pairs(lists and host[2] or {}) do
        lists[name] = {}
        for i = 1, type(given) == "number" and given or #given do
            lists[name][i] = filled(type(given) == "number" and ONE[1] or given[i])
        end
    end
    local looks = 0
    local input = {
        title = TITLES[which],
        subtitle = host[1],
        text = which == "EditConditions" and fill(host[2]) or nil,
        entry = entry,
        lists = lists,
        contract = ns.Apl,
        names = names,
        strings = Input.Strings(),
        pack = Input.CodePack(ns.Apl, names),
        info = Input.Info(ns.Apl, names),
        evaluate = function()
            looks = looks + 1
            return type(host[4]) == "function" and host[4](looks) or host[4] or {}
        end,
        parent = gallery.frame,
        onAccept = function(r)
            said:SetOptions({ text = "Accepted: " .. r.text })
        end,
        onCancel = function(how)
            said:SetOptions({ text = "Cancelled: " .. how })
        end,
    }
    for k, v in pairs(host[3] or {}) do
        input[k] = v
    end
    local dlg = ns.AplEditor[which].Open(input)
    if dlg and not input.readOnly then
        Input.Watch(dlg)
    end
    return dlg
end

local function editorCard(page, which, title, about, hosts)
    local c = card(page, title, about)
    local row = AceGUI:Create("HekiliKitRow")
    c:AddChild(row)
    local said
    for _, host in ipairs(hosts) do
        button(row, host[1], { onClick = function()
            editor(which, host, said)
        end })
    end
    said = label(c, "Nothing accepted yet.", { color = "dim" })
end

function editorsCards(page)
    editorCard(page, "EditPriority", "Edit Priority", "The window on made-up action lists of your class. Nothing is saved.", LISTS)
    editorCard(page, "EditEntry", "Edit Entry", "The window on made-up entries of your class. Nothing is saved.", ENTRIES)
    editorCard(page, "EditConditions", "Edit Conditions", "The window on made-up conditions of your class. Nothing is saved.", HOSTS)
end

-- the stock widgets' and the kit's constructions so far (a pool leak shows as a count that keeps climbing)
local STOCK = { "Dropdown", "EditBox" }
local function counts()
    local t, n = {}, 0
    for name, v in pairs(K.created) do
        t[name] = v
        n = n + v
    end
    for _, name in ipairs(STOCK) do
        t[name] = AceGUI:GetWidgetCount(name)
        n = n + t[name]
    end
    return t, n
end

local function live()
    local n = 0
    for _, v in pairs(K.live) do
        n = n + v
    end
    return n
end

--- Builds the gallery page again; returns the milliseconds the build and layout took.
function build()
    local page = gallery and gallery.page
    if not page then
        return 0
    end
    local t0 = debugprofilestop()
    page:PauseLayout() -- one layout for the whole tree, not one per child (review 3.1 consequence 4)
    page:ReleaseChildren()
    content(page)
    page:ResumeLayout()
    page:DoLayout()
    local ms = debugprofilestop() - t0
    gallery.readout:SetText(
        format(
            "build + layout %.1f ms, %d layout passes so far, %d kit controls live, page %d wide",
            ms,
            K.passes,
            live(),
            state.width
        )
    )
    return ms
end

--- Builds and releases the page `n` times, alternating long and short text; reports the time and whether the pools
--- stopped growing (the second half of the soak must construct nothing new).
local function soak(n)
    local long = state.long
    local total, half = 0, nil
    for i = 1, n do
        state.long = i % 2 == 0
        total = total + build()
        if i == 2 then
            half = select(2, counts())
        end
    end
    state.long = long
    build()
    local _, after = counts()
    gallery.readout:SetText(
        format(
            "soak %d: %.1f ms a build; constructed after the first two builds: %d (0 = pools hold); %d kit controls live",
            n,
            total / n,
            after - (half or after),
            live()
        )
    )
end

--- Whether the gallery window exists.
function K.GalleryOpen()
    return gallery ~= nil
end

--- Opens the gallery (one window; `/hek uikit` again shows it).
function K.OpenGallery()
    if not Hekili.IsDev then
        return -- developer builds only
    end
    if gallery then
        gallery.frame:Show()
        return
    end
    local f = AceGUI:Create("Frame")
    f:SetTitle("Hekili UI kit gallery")
    f:SetStatusText("Developer page: every kit control in every state.")
    f:SetLayout("Flow")
    f:SetWidth(1000)
    f:SetHeight(760)
    f:SetCallback("OnClose", function(w)
        gallery = nil
        AceGUI:Release(w)
    end)

    local width = AceGUI:Create("Slider")
    width:SetLabel("Page width")
    width:SetSliderValues(200, 940, 10)
    width:SetValue(state.width)
    width:SetWidth(260)
    f:AddChild(width)

    local outlines = AceGUI:Create("CheckBox")
    outlines:SetLabel("Outlines")
    outlines:SetValue(K.outlines)
    outlines:SetWidth(110)
    f:AddChild(outlines)

    local long = AceGUI:Create("CheckBox")
    long:SetLabel("Long text")
    long:SetValue(state.long)
    long:SetWidth(110)
    f:AddChild(long)

    local border = AceGUI:Create("Dropdown") -- of every kit window there is; until the next /reload
    border:SetLabel("Border")
    border:SetList({ soft = "Soft", pencil = "Pencil", dropdown = "Drop-Down" }, K.Theme.border.styles)
    border:SetValue(K.border)
    border:SetWidth(150)
    border:SetCallback("OnValueChanged", function(_, _, key)
        K.SetBorder(key)
    end)
    f:AddChild(border)

    local rebuild = AceGUI:Create("Button")
    rebuild:SetText("Rebuild")
    rebuild:SetWidth(100)
    f:AddChild(rebuild)

    local soakButton = AceGUI:Create("Button")
    soakButton:SetText("Soak x50")
    soakButton:SetWidth(110)
    f:AddChild(soakButton)

    local readout = AceGUI:Create("Label")
    readout:SetFullWidth(true)
    f:AddChild(readout)

    local scroll = AceGUI:Create("ScrollFrame")
    scroll:SetLayout("List")
    scroll:SetFullWidth(true)
    scroll:SetFullHeight(true)
    f:AddChild(scroll)

    local page = AceGUI:Create("HekiliKitPage")
    scroll:AddChild(page)
    gallery = { frame = f, page = page, readout = readout }

    width:SetCallback("OnValueChanged", function(_, _, v) -- a resize only lays out again, never rebuilds (review L7)
        state.width = v
        page:SetWidth(v)
        scroll:DoLayout()
    end)
    outlines:SetCallback("OnValueChanged", function(_, _, v)
        K.outlines = v and true or false
        K.RelayoutAll()
    end)
    long:SetCallback("OnValueChanged", function(_, _, v)
        state.long = v and true or false
        build()
    end)
    rebuild:SetCallback("OnClick", function()
        build()
    end)
    soakButton:SetCallback("OnClick", function()
        soak(50)
    end)

    page:SetWidth(state.width)
    build()
end

-- tests and the soak spec
K.GalleryBuild, K.GallerySoak = function()
    return build()
end, function(n)
    return soak(n)
end
K.GalleryPage = function() -- the page the gallery builds into (tests)
    return gallery and gallery.page
end
K.GalleryClose = function()
    if gallery then
        gallery.frame:Fire("OnClose")
    end
end
