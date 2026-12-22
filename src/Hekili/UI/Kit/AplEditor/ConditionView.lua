local _, ns = ...
-- UI/Kit/AplEditor/ConditionView.lua (L2409 lane E1V, APL editor code design 2.6): the Edit Conditions window. It draws what
-- ConditionModel.lua says and hands the player's clicks to it; it reads no condition itself. One window for a yes/no and for a
-- number, every tool always there (owner, 12c, 12d): the caller's `restrict` only judges the result.
--   dlg = E.EditConditions.Open( input )   ConditionModel.New's input; the kit's dialog, or nil when it could not open.
--     onAccept( { text, issues, changed } ) or onCancel( how ), once; dlg:SetReadOnly( flag, notice ) while the player fights.
-- For the mouse (owner 2026-12-21). Two panes where there is room (the board, 19.9): the checks on the left, what they say and what
-- is wrong on the right; else the right one goes below. Every check is a framed row whose controls are always there; a click
-- beside them picks the row, for its tools on a second line. A typed value counts when the box is left, by Enter or a click;
-- Escape puts the old one back. A row keeps its controls until what it is built from changes: the click that left a box may be
-- on one of them.

local K, E = ns.UIKit, ns.AplEditor
local AceGUI = LibStub("AceGUI-3.0")
local C_Timer = C_Timer
local ipairs, pairs, next, tostring, tonumber, max, min, floor = ipairs, pairs, next, tostring, tonumber, math.max, math.min, math.floor
local pcall, error = pcall, error

local WIDTH, HEIGHT = 780, 584 -- with no window to fill
local WIDE = 1120 -- the body's width from which the panes stand side by side: the checks then have what the default window gives them
local LEFT = 7 / 10 -- the checks' share then: the board has 13 / 20, and cuts words a check needs
local BELOW = 3 / 5 -- the Summary's share beside the Issues, under the checks
local LEAST = 4 * K.Theme.size.control -- the rows' part, however little room there is
local EVERY = 0.5 -- seconds between two looks at the values now
local PAD, GAP = K.Space("l"), K.Space("m")

-- A check's columns, after the handle; a depth is paid for by the operand: category, name and property together.
local COLUMNS = {
    { key = "not", width = 36 },
    { key = "operand", width = "fill", min = 150 },
    { key = "op", width = 108 },
    { key = "value", width = 92 },
    { key = "now", width = 16, align = "end" },
}
local HEAD = { operand = 3 } -- a group's name and its switch, and a check with no parts, up to the value
local FOOT = { ["not"] = 5 } -- a group's own Add buttons
local ASKED = 108 + 92 + 2 * GAP -- the operator and the value, which a yes/no check has not
local FIXED = 36 + 108 + 92 + 16 + K.Theme.size.indent + 5 * GAP + 2 * K.Space("s") -- all but the operand
local SLIM = 46 -- a drop-down of the operand is never narrower while another can give
local TOOL = { size = 14, hit = 24 }

local View = {}
local meta = { __index = View }
E.EditConditions = { COLUMNS = COLUMNS, WIDTH = WIDTH, HEIGHT = HEIGHT }

local function plain(s) -- as it is written, a "|" in it no code
    return K.ColorSpans(s, {}, nil, { escape = true })
end

-- a small flat button; o as HekiliKitIcon's
local function button(o, act)
    local b = AceGUI:Create("HekiliKitIcon")
    o.boxed, o.hit = true, o.hit or TOOL.hit
    b:SetOptions(o)
    b:SetCallback("OnClick", act)
    return b
end

-- children in one line, none of them on another
local function line(gap)
    local w = AceGUI:Create("HekiliKitRow")
    w:SetStyle({ wrap = false, justify = "start", gap = gap or "s" })
    return w
end

local function find(list, key)
    for _, o in ipairs(list) do
        if o.key == key then
            return o
        end
    end
end

-- Words -----------------------------------------------------------------------------------------------------------------------

function View:Op(symbol)
    return self.m.Docs.OP[symbol]
end

-- A row's controls ------------------------------------------------------------------------------------------------------------

function View:Choice(id, label, tip, list, value, onChange)
    local c = AceGUI:Create("HekiliKitChoice")
    local texts, order = {}, {}
    for i, o in ipairs(list) do
        texts[o.key], order[i] = o.text, o.key
    end
    if value and not texts[value] then -- what the player wrote and no list has
        texts[value], order[#order + 1] = plain(value), value
    end
    c:SetList(texts, order)
    c:SetValue(value)
    c:SetBare(true)
    c:SetFlat(true)
    c:SetLabel(label)
    c:SetTooltip((texts[value] or "") .. (tip and "\n" .. tip or "")) -- the narrow column may cut it
    c:SetCallback("OnValueChanged", function(_, _, key)
        self:Edit(id, onChange, key)
    end)
    return c
end

-- a box whose text counts when the player leaves it; back( ) is what it said before
function View:Box(id, label, back, take, unit)
    local box = AceGUI:Create("HekiliKitInput")
    box:SetOptions({ label = label, value = back(), cell = true, unit = unit })
    box:SetCallback("OnEnterPressed", function()
        box:ClearFocus()
    end)
    box:SetCallback("OnEscapePressed", function()
        box:SetValue(back())
    end)
    box:SetCallback("OnFocusLost", function(_, _, text)
        if self:Open() and text ~= back() then
            self:Edit(id, take, text)
        end
    end)
    return box
end

function View:NameField(row)
    local m, strings = self.m, self.m.input.strings
    local category = row.category
    local function groups()
        return m:Names(category)
    end
    local s = AceGUI:Create("HekiliKitSelect")
    s:SetOptions({
        label = strings.name,
        value = row.name,
        getGroups = groups,
        itemSort = "label",
        get = function(key)
            if key == row.name then
                return row.item
            end
            for _, g in ipairs(groups()) do
                local item = find(g.items, key)
                if item then
                    return item
                end
            end
        end,
        unknown = strings.unknown,
        noSearch = strings.no_search,
        search = {
            title = strings.name,
            placeholder = strings.search,
            parent = self.dlg,
            words = self.words,
        },
        onChange = function(key)
            self:Edit(row.id, m.SetName, key)
        end,
    })
    s:SetFlat(true)
    return s
end

local COMPARE_ONE = { ["="] = true, ["!="] = true } -- what a setting's choice can be asked

-- a check's or a group's Not: gold while it is on
function View:Not(row)
    local b = button({ text = self:Op("!").label, on = row.negated, tip = self:Op("!").info }, function()
        self:Edit(row.id, self.m.SetNot, not self:Row(row.id).negated)
    end)
    return b
end

-- a group's own row: what it is called, whether the operators' order alone made it, and at its end, beside the block, its
-- two-part switch: as wide in every group, so they stand in one column
function View:Head(row, c)
    local m = self.m
    local head = line("m")
    c.title = AceGUI:Create("HekiliKitText")
    head:AddChild(c.title)
    local rest = AceGUI:Create("HekiliKitText")
    rest:SetStyle({ grow = 1 })
    rest:SetFontObject("GameFontHighlightSmall")
    rest:SetColor("dim")
    rest:SetText(row.implied and "(" .. m.input.strings.implied_group .. ")" or "")
    head:AddChild(rest)
    c.any = AceGUI:Create("HekiliSegmented")
    c.any:SetList({ { key = "&", text = self:Op("&").label }, { key = "|", text = self:Op("|").label } })
    K.Tip(c.any, self:Op("&").info .. "\n\n" .. self:Op("|").info)
    c.any:SetCallback("OnValueChanged", function(_, _, key)
        self:Edit(row.id, m.SetAny, key == "|")
    end)
    head:AddChild(c.any)
    return head
end

-- whether the check is a yes or no by itself: no operator, no value
local function asksNothing(row, property)
    local kind = property and property.type or not property and row.item and row.item.type
    return kind == "bool"
end

-- the controls of a row by column in `cells`, the columns each covers, and those Values writes to in `c`
function View:Controls(row, c)
    local m, strings = self.m, self.m.input.strings
    c.no = self:Not(row)
    local cells = { ["not"] = c.no }
    if row.kind == "group" then
        cells.operand = self:Head(row, c)
        return cells, HEAD
    end
    local function written(part) -- the box's text as the model has it now
        return function()
            local now = self:Row(row.id)
            return now and (now.draft and now.draft.text or now[part]) or ""
        end
    end
    if row.raw then
        c.raw = self:Box(row.id, strings.value, written("raw"), m.SetRaw)
        cells.operand = c.raw
        return cells, HEAD
    end
    local categories = m:Categories()
    local category = find(categories, row.category)
    local operand = AceGUI:Create("HekiliKitPage")
    cells.operand, c.operand = operand, operand
    c.category =
        self:Choice(row.id, strings.category, category and category.info, categories, row.category, m.SetCategory)
    operand:AddChild(c.category)
    if not (category and category.nameless) then
        c.name = self:NameField(row)
        operand:AddChild(c.name)
    end
    local properties = m:Properties(row.id)
    if properties[1] or row.property then
        c.property = self:Choice(row.id, strings.property, nil, properties, row.property, m.SetProperty)
        operand:AddChild(c.property)
    end
    local operators = m:Operators()
    if row.choices then
        operators = {}
        for _, o in ipairs(m:Operators()) do
            operators[#operators + 1] = COMPARE_ONE[o.key] and o or nil
        end
    end
    if not row.op and asksNothing(row, find(properties, row.property)) then
        return cells, HEAD
    end
    local op = row.op and self:Op(row.op)
    c.op = self:Choice(row.id, strings.operator, op and op.info, operators, row.op or "", m.SetOperator)
    if row.op and row.choices then
        local list = {}
        for i, choice in ipairs(row.choices) do
            list[i] = { key = choice.write, text = choice.text }
        end
        c.value = self:Choice(row.id, strings.value, nil, list, row.value, m.SetValue)
    elseif row.op then
        local property = find(properties, row.property)
        local unit = property and property.type == "seconds" and strings.seconds or nil
        c.value = self:Box(row.id, strings.value, written("value"), m.SetValue, unit)
    end
    cells.op, cells.value = c.op, c.value
    return cells
end

-- the picked row's second line: its tools; one that is off says why
function View:Tools(row)
    local m, strings = self.m, self.m.input.strings
    local tools = line("xs")
    local own = row.depth > 0 -- the outermost group is the condition itself
    local function tool(icon, text, on, reason, act)
        local o = { icon = icon, size = TOOL.size, tip = text, disabled = not on, reason = own and reason or strings.is_whole }
        tools:AddChild(button(o, act))
    end
    local function edit(f, where)
        return function()
            self:Edit(row.id, f, where)
        end
    end
    tool("editmode-up-arrow", strings.move_up, row.up, strings.is_first, edit(m.Move, "up"))
    tool("editmode-down-arrow", strings.move_down, row.down, strings.is_last, edit(m.Move, "down"))
    tool("common-icon-backarrow", strings.move_out, row.out, strings.is_outermost, edit(m.Move, "out"))
    tool("common-icon-forwardarrow", strings.move_into_group, row.into, strings.no_group, function()
        self:PickGroup()
    end)
    tool("friends-icon-battlenet-copy", strings.duplicate, own, nil, edit(m.Duplicate))
    tool("common-icon-redx", strings.delete, own, nil, function()
        self:Delete()
    end)
    return tools
end

-- the buttons at the end of the group `id`
function View:Foot(id)
    local m, strings = self.m, self.m.input.strings
    local foot = line()
    for _, b in ipairs({ { strings.add_check, m.AddCheck }, { strings.add_group, m.AddGroup } }) do
        foot:AddChild(button({ icon = "itemupgrade_greenplusicon", size = 12, label = b[1] }, function()
            self:Edit(id, b[2])
        end))
    end
    return foot
end

-- the group the picked row moves into, picked from the others as they are written
function View:PickGroup()
    local m, items = self.m, {}
    for i, id in ipairs(m:Targets(m.selected)) do
        local row = self:Row(id)
        local text = self:GroupName(id) .. "  " .. K.ColorCode("dim") .. plain(row.expr) .. "|r"
        items[i] = { key = id, text = text }
    end
    K.SearchDialog.Open({
        title = m.input.strings.move_into_group,
        placeholder = m.input.strings.search,
        items = items,
        words = self.words,
        parent = self.dlg,
        onAccept = function(pick)
            self:Edit(m.selected, m.MoveInto, pick.key)
        end,
        onCancel = function() end,
    })
end

-- Drawing ---------------------------------------------------------------------------------------------------------------------

function View:Row(id)
    for i, row in ipairs(self.m:Rows()) do
        if row.id == id then
            return row, i
        end
    end
end

-- the groups by number from top to bottom; the outermost is the condition, and only a tooltip or a list names it
function View:GroupName(id)
    local strings, n = self.m.input.strings, 0
    for _, row in ipairs(self.m:Rows()) do
        if row.id == id then
            return n == 0 and strings.whole or strings.group:format(n)
        end
        n = n + (row.kind == "group" and 1 or 0)
    end
end

-- what a row's controls are built from: with the same answer it keeps them, and only their values change. A drop-down's tooltip
-- says what it shows, so another answer there builds it again.
local function shapeOf(row)
    local part = row.category and (row.category .. "\n" .. (row.name or "") .. "\n" .. (row.property or "") .. "\n" .. (row.op or ""))
    return row.kind .. "\n" .. (row.raw and "raw" or part or "") .. "\n" .. (row.choices and row.value or "") .. tostring(row.implied)
end

-- the list's rows: the model's, and at the end of each group its Add buttons
function View:Build(rows)
    local out, was, open = {}, self.built or {}, {}
    local built = {}
    local function close(depth) -- the groups that end before a row this deep
        while open[#open] and open[#open].depth >= depth do
            local group = table.remove(open)
            local key = "+" .. group.id
            local b = was[key] or { shown = { key = key, bare = true, span = FOOT, cells = {} } }
            b.shown.cells["not"] = b.shown.cells["not"] or self:Foot(group.id)
            b.shown.indent = group.depth + 1
            out[#out + 1], built[key] = b.shown, b
        end
    end
    for _, row in ipairs(rows) do
        close(row.depth)
        local shape, b = shapeOf(row), was[row.id]
        if not b or b.shape ~= shape then
            b = { shape = shape, controls = {} }
            local cells, span = self:Controls(row, b.controls)
            b.block = E.Block(function()
                return self:Tell(row.id)
            end, function()
                self.m:Select(row.id)
                self:Draw()
            end)
            cells.now = b.block.w
            b.shown = { key = row.id, cells = cells, span = span }
        end
        b.shown.indent = row.depth
        out[#out + 1], built[row.id] = b.shown, b
        if row.kind == "group" then
            b.shown.tail = "+" .. row.id -- a dotted line runs to the end of its Add buttons
            open[#open + 1] = row
        end
    end
    close(0)
    self.built = built
    return out
end

-- a control's value, where it is another one
local function put(c, value)
    if c and c.value ~= value then
        c:SetValue(value)
    end
end

local MUST = {
    [">"] = "must_more",
    [">="] = "must_least",
    ["<"] = "must_less",
    ["<="] = "must_most",
    ["="] = "must_be",
    ["!="] = "must_not",
}
local MANY = 6 -- the checks a group's tooltip names

-- whether something is true now, as far as it can be said: nothing is in combat
function View:Pass(pass)
    if self:Combat() then
        return nil
    end
    return pass
end

function View:Combat()
    return self.dlg.readOnly and not self.m.input.readOnly
end

-- "Your Rage is 42. It must be more than 30."
function View:TellCheck(row)
    local strings, c = self.m.input.strings, self.built[row.id].controls
    if row.now == nil or not row.op then
        return nil
    end
    local property = find(self.m:Properties(row.id), row.property)
    local unit = property and property.type == "seconds" and " " .. strings.seconds or ""
    local function word(k)
        return c[k] and c[k].shownList and c[k].shownList[c[k].value]
    end
    local name, is, said = word("name"), strings.value_is, word("property")
    if row.category == "resource" and row.property == "current" then
        is, said = strings.yours_is, name
    elseif name and said then
        said = name .. ": " .. said
    end
    said = is:format(said or name or plain(row.key), E.ValueText(strings, row.now) .. unit)
    local wanted = row.choice and row.choice.text or tonumber(row.value) and row.value .. unit or plain(row.value)
    return MUST[row.op] and said .. " " .. strings[MUST[row.op]]:format(wanted) or said
end

-- which of its checks decide a group
function View:TellGroup(row)
    local m, strings = self.m, self.m.input.strings
    local inner = row.pass -- without its Not
    if row.negated and inner ~= nil then
        inner = not inner
    end
    if inner ~= nil and inner ~= row.any then
        return inner and strings.all_yes or strings.none_yes
    end
    local told, lines = {}, { inner == nil and strings.these_unknown or inner and strings.these_yes or strings.these_no }
    for _, s in ipairs(m:Summary()) do
        told[s.id] = s.text
    end
    for _, item in ipairs(m:Find(row.id).items) do
        local r = self:Row(item.id)
        if r.pass == inner and #lines <= MANY then
            lines[#lines + 1] = r.kind == "group" and self:GroupName(r.id) or told[r.id] or plain(r.expr)
        end
    end
    return table.concat(lines, "\n")
end

--- What the block of the row `id` says on hover (nil: the Result's): whether it is true, or why nobody knows, and what that
--- comes from.
function View:Tell(id)
    local m, strings = self.m, self.m.input.strings
    local row = id and self:Row(id) or m:Rows()[1]
    local pass = row and self:Pass(row.pass)
    if pass == nil then
        local draft = row and row.draft or row and row.kind == "group" and next(m.drafts) ~= nil
        local why = not m.tree and strings.text_error or draft and strings.check_error or strings.no_value
        return {
            title = K.ColorCode("dim") .. strings.unknown_result:format(why) .. "|r",
            -- in combat the window is off: the tooltip says so itself
            text = row and row.kind == "group" and not draft and not self:Combat() and self:TellGroup(row) or nil,
        }
    end
    local what = (row.depth == 0 and "whole" or row.kind) .. (pass and "_yes" or "_no")
    local text
    if row.kind == "group" then
        text = self:TellGroup(row)
    else
        text = self:TellCheck(row)
    end
    if row.negated then
        text = (text and text .. "\n" or "") .. strings.not_on
    end
    return { title = K.ColorCode(pass and "good" or "bad") .. strings[what] .. "|r", text = text }
end

-- what a row's controls say now
function View:Values(row)
    local b = self.built[row.id]
    local c, shown = b.controls, b.shown
    c.no:Box(true, row.negated)
    if row.kind == "group" then
        c.title:SetText(self:GroupName(row.id))
        K.SetHidden(c.title, row.depth == 0)
        put(c.any, row.any and "|" or "&")
        shown.edge = row.any and "link" or "gold"
    else
        local bad = row.draft and row.draft.issue and self.m.Docs.IssueText(row.draft.issue) or nil
        local box = c.raw or not row.choices and c.value
        if box then
            put(box, row.draft and row.draft.text or row.raw or row.value)
            if box.issue ~= bad then
                box:SetIssue(bad)
            end
        end
    end
    b.block:Set(self:Pass(row.pass))
    -- the line under a row: the same text until its issue is another
    local issue = row.issues[1]
    if issue ~= b.issue then
        b.issue, b.said = issue, issue and plain(self.m.Docs.IssueText(issue)) or nil
    end
    shown.note = b.said or row.kind == "check" and "" or nil
    shown.tip = b.said
    shown.marker = row.marker
end

-- how wide a check's category, name and property are: as their words need, the same in every row, and what a deep row lacks
-- is taken from the longest first
function View:Widths(rows)
    local most, room = {}, self.listWidth - FIXED
    local own = {}
    for _, row in ipairs(rows) do
        local c = self.built[row.id].controls
        if c.operand then
            local w = {}
            for i, k in ipairs({ "category", "name", "property" }) do
                w[i] = c[k] and (k == "name" and c[k]:MinWidth() or c[k]:FlatWidth()) or 0
                most[i] = max(most[i] or 0, w[i])
            end
            w.more = c.name and c.name:MinWidth() - c.name:FlatWidth() or 0 -- the "..." beside the name is no word's room
            own[row] = w
        end
    end
    for row, w in pairs(own) do
        local left, parts = room - row.depth * K.Theme.size.indent, 0
        left = left + (self.built[row.id].controls.op and 0 or ASKED)
        for i = 1, 3 do
            if w[i] > 0 then
                left, parts = left - w[i], parts + 1
            end
        end
        left = left - (parts - 1) * K.Space("s")
        if left >= 0 then -- the rows' words begin at the same places, as far as there is room
            for i = 1, 3 do
                local more = w[i] > 0 and min(left, most[i] - w[i]) or 0
                w[i], left = w[i] + more, left - more
            end
        end
        while left < 0 do
            local name = w[2] - w.more
            local i = name >= w[1] and name >= w[3] and 2 or w[3] >= w[1] and 3 or 1
            if (i == 2 and name or w[i]) <= SLIM then
                break
            end
            w[i], left = w[i] - 1, left + 1
        end
        local columns = {}
        for i = 1, 3 do
            columns[#columns + 1] = w[i] > 0 and floor(w[i]) or nil
        end
        local key = table.concat(columns, " ")
        local operand = self.built[row.id].controls.operand
        if operand.kitColumns ~= key then
            operand.kitColumns = key
            operand:SetStyle({ layout = "grid", columns = columns, gap = "s" })
        end
    end
end

function View:DrawRows()
    local m, list = self.m, self.list
    local rows, same = m:Rows(), {}
    for i, row in ipairs(rows) do
        same[i] = row.id .. " " .. row.depth .. "\n" .. shapeOf(row)
    end
    local shape = table.concat(same, "\n\n")
    local build = shape ~= self.shape
    self.shape = shape
    if build then
        self.rows = self:Build(rows)
    end
    for _, row in ipairs(rows) do
        self:Values(row)
    end
    self:Widths(rows)
    if build then
        list:SetRows(self.rows)
    end
    if list.selected ~= m.selected then
        list:SetSelected(m.selected)
    elseif not build then
        list:Redraw()
    end
end

--- Everything as the model says it is now, in one layout: each change would ask for its own.
function View:Draw()
    local body = self.dlg.body
    body:PauseLayout()
    local ok, err = pcall(self.DrawParts, self)
    body:ResumeLayout()
    K.RequestLayout(body)
    if not ok then
        error(err, 0)
    end
end

function View:DrawParts()
    local m = self.m
    local checks = m.view == "checks"
    self.views:SetValue(m.view)
    K.SetHidden(self.list, not checks)
    K.SetHidden(self.well, not (checks and self.wide))
    K.SetHidden(self.code, checks)
    self.pane:SetTitle(checks and m.input.strings.checks or m.input.strings.text)
    if self.strip.value ~= m.text then
        self.strip:SetText(m.text)
    end
    if checks then
        self:DrawRows()
    elseif self.code.value ~= m.text then
        self.code:SetText(m.text)
    end
    local issues = {}
    for _, issue in ipairs(m.issues) do
        issues[#issues + 1] = issue
    end
    for _, row in ipairs(checks and m:Rows() or {}) do
        issues[#issues + 1] = row.draft and row.draft.issue
    end
    if not checks then
        self.code:SetIssues(issues)
    end
    self.issues:Draw(issues, m.dropped and m.input.strings.not_kept:format(m.dropped.text))
    local label, value = m:Total()
    self.summary:Draw(m:Summary(), label, value)
    self.dark = self:Combat()
    local errors, warnings = 0, 0
    for _, issue in ipairs(issues) do
        errors = errors + (issue.severity == "error" and 1 or 0)
        warnings = warnings + (issue.severity == "warning" and 1 or 0)
    end
    self.pill:SetText(
        errors > 0 and E.Count(m.input.strings.errors, errors)
            or warnings > 0 and E.Count(m.input.strings.warnings, warnings)
            or m.input.strings.valid
    )
    self.pill:SetColor(errors > 0 and "bad" or warnings > 0 and "advanced" or "good")
    self.dlg:SetButton("accept", { disabled = not m.accept, reason = m.reason })
end

-- Edits -----------------------------------------------------------------------------------------------------------------------

function View:Open()
    return self.dlg.status == "open"
end

--- One edit of the row `id`, `f` a call of the model's (nothing for a row that is gone), and what comes of it.
function View:Edit(id, f, ...)
    f(self.m, id, ...)
    self:Did()
end

function View:Did()
    if self:Open() then
        self.m:Evaluate()
        self:Draw()
    end
end

-- the row that takes the place is picked, so one click after another deletes a stretch
function View:Delete()
    local m = self.m
    local _, i = self:Row(m.selected)
    m:Delete(m.selected)
    local rows = m:Rows()
    local next_ = rows[i] or rows[#rows]
    m:Select(next_ and next_.id)
    self:Did()
end

-- The window ------------------------------------------------------------------------------------------------------------------

-- The places: the panes side by side or one over the other, and the rows get what the others leave of the `room` the body has, so
-- the window's parts stay where they are.
function View:Fit(room)
    self.room = room or self.room
    local inner = self.dlg.width - 2 * PAD
    local wide = inner >= WIDE
    local left = wide and floor((inner - GAP) * LEFT) or inner
    if self.wide ~= wide or self.inner ~= inner then
        self.wide, self.inner, self.listWidth = wide, inner, left - 2 * PAD - K.SCROLLBAR
        local right = wide and inner - GAP - left or inner
        self.body:SetStyle({ layout = "grid", columns = wide and { left, right } or { inner }, gap = "m" })
        local summary = floor((right - GAP) * BELOW)
        self.right:SetStyle({
            layout = "grid",
            columns = wide and { right } or { summary, right - GAP - summary },
            gap = "m",
        })
        if self.shape then
            self:Draw()
        end
    end
    if not self.room then
        return
    end
    if wide then -- the Summary has what the Issues leave
        local right = inner - GAP - left
        self.summary:SetHeight(self.room - GAP - self.issues.card:CachedMeasure(right), right)
    else
        self.summary:SetHeight(nil, floor((inner - GAP) * BELOW))
    end
    local h = self.room - 2 * PAD - K.TextHeight("0", "GameFontNormal", inner) - GAP
    if not wide then
        h = h - self.right:CachedMeasure(inner) - GAP
    end
    local code = max(LEAST, h)
    if wide then
        h = h - self.well:CachedMeasure(left - 2 * PAD) - GAP
    end
    h = max(LEAST, floor(h))
    if h ~= self.height then
        self.height = h
        self.list:SetFixedHeight(h)
        local lineH = K.TextHeight(" ", "ChatFontNormal", inner) -- the code box's font
        local lines = max(2, floor((code - 2 * K.Theme.size.issue - GAP) / max(1, lineH)))
        self.code:SetLines({ lines, lines })
    end
end

-- the title line's end: how the condition stands, and its two views
function View:BuildTools(row)
    local m, strings = self.m, self.m.input.strings
    self.pill = AceGUI:Create("HekiliStatus")
    row:AddChild(self.pill)
    local views = AceGUI:Create("HekiliSegmented")
    views:SetList({ { key = "checks", text = strings.checks }, { key = "text", text = strings.text } })
    views:SetCallback("OnValueChanged", function(_, _, view)
        if self:Open() then
            m:SetView(view)
            self:Did()
        end
    end)
    row:AddChild(views)
    self.views = views
end

function View:BuildBody(body)
    local m = self.m
    local input = m.input
    local strings = input.strings
    self.body = body
    local pane = AceGUI:Create("HekiliKitCard")
    pane:SetStyle({ columns = 1, gap = "m" })
    body:AddChild(pane)
    self.pane = pane
    self.right = AceGUI:Create("HekiliKitPage")
    body:AddChild(self.right)
    local list = AceGUI:Create("HekiliKitList")
    pane:AddChild(list)
    list:SetOptions({
        columns = COLUMNS,
        framed = true,
        handle = strings.select,
        height = LEAST,
        detail = function(row)
            return self:Tools((self:Row(row.key)))
        end,
        onSelect = function(id)
            m:Select(id)
            self:Draw()
        end,
    })
    local strip = AceGUI:Create("HekiliKitCode") -- the condition as it is written, beside the checks that write it
    local well = AceGUI:Create("HekiliKitPage")
    well:SetStyle({ background = "well" })
    pane:AddChild(well)
    well:AddChild(strip)
    self.well = well
    strip:SetOptions({
        text = m.text,
        pack = input.pack,
        lines = { 2, 2 },
        readOnly = true,
        cell = true,
        tip = input.info,
        onOpen = self.open,
    })
    local code = AceGUI:Create("HekiliKitCode")
    pane:AddChild(code)
    code:SetOptions({
        text = m.text,
        pack = input.pack,
        lines = { 2, 2 },
        hint = true,
        tip = input.info,
        onOpen = self.open,
    })
    code:SetCallback("OnFocusLost", function(_, _, text)
        if self:Open() and m.view == "text" then
            text = text:gsub("[\r\n]+", " ") -- a condition is one line of the priority
            m:SetText(text)
            self:Did()
        end
    end)
    self.list, self.strip, self.code = list, strip, code
    local ctx = {
        input = input,
        dlg = self.dlg,
        pass = function(pass)
            return self:Pass(pass)
        end,
        tell = function(id)
            return self:Tell(id)
        end,
        fix = function(issue)
            m:Fix(issue)
            self:Did()
        end,
        pick = function(issue)
            if issue.id and m.view == "checks" then
                m:Select(issue.id)
                self:Draw()
            end
        end,
    }
    self.summary = E.SummaryView(self.right, ctx)
    self.issues = E.IssuesView(self.right, ctx)
    self:Fit()
end

function E.EditConditions.Open(input)
    local self = setmetatable({ m = E.ConditionModel.New(input) }, meta)
    local strings = input.strings
    self.words =
        { accept = strings.accept, cancel = strings.cancel, none = strings.no_matches, pick = strings.pick_first }
    local ticker
    local function stop()
        if ticker then
            ticker:Cancel()
            ticker = nil
        end
    end
    local dlg = K.Dialog.Open({
        title = input.title,
        subtitle = input.subtitle,
        notice = input.notice,
        parent = input.parent,
        width = WIDTH,
        height = HEIGHT,
        fill = true,
        tools = function(row)
            self:BuildTools(row)
        end,
        buttons = {
            { key = "cancel", text = strings.cancel },
            { key = "accept", text = strings.accept, accept = true },
        },
        build = function(body, dlg)
            self.dlg = dlg
            function self.open(topic)
                E.Explain(input, dlg, topic)
            end
            self:BuildBody(body)
            self.m:Evaluate()
            self:Draw()
        end,
        onRoom = function(room)
            self:Fit(room)
        end,
        result = function()
            return self.m:Result()
        end,
        onAccept = function(result)
            stop()
            input.onAccept(result)
        end,
        onCancel = function(how)
            stop()
            input.onCancel(how)
        end,
    })
    if not dlg then
        return nil
    end
    dlg.view = self
    if input.readOnly then
        dlg:SetReadOnly(true, input.notice)
    end
    if input.evaluate then
        ticker = C_Timer.NewTicker(EVERY, function()
            if self:Open() and (self.m:Evaluate() or self.dark ~= self:Combat()) then
                self:Draw()
                if dlg.readOnly then -- the issues' buttons are new
                    dlg:SetReadOnly(true, dlg.readOnlyReason)
                end
            end
        end)
    end
    return dlg
end
