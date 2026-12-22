local _, ns = ...
-- UI/Kit/AplEditor/ConditionView.lua (L2409 lane E1V, APL editor code design 2.6): the Edit Conditions window. It draws what
-- ConditionModel.lua says and hands the player's clicks to it; it reads no condition itself. One window for a yes/no and for a
-- number, every tool always there (owner, 12c, 12d): the caller's `restrict` only judges the result.
--   dlg = E.EditConditions.Open( input )   ConditionModel.New's input; the kit's dialog, or nil when it could not open.
--     onAccept( { text, issues, changed } ) or onCancel( how ), once; dlg:SetReadOnly( flag, notice ) while the player fights.
-- For the mouse (owner 2026-12-21). A click on a row picks it: that row alone holds controls, in the columns the others have
-- their words in, and its tools on a second line. A typed value counts when the box is left, by Enter or a click; Escape puts
-- the old one back. While a value is all that changes the row's controls stay the same ones: the click that left the box may
-- be on one of them.

local K, E = ns.UIKit, ns.AplEditor
local AceGUI = LibStub("AceGUI-3.0")
local C_Timer = C_Timer
local ipairs, pairs, tostring, max, floor = ipairs, pairs, tostring, math.max, math.floor
local pcall, error = pcall, error

local WIDTH, HEIGHT = 780, 584 -- the options window is 800 x 608 unless the player made it another size
local LEAST = 4 * K.Theme.size.control -- the rows' part, however little room there is
local EVERY = 0.5 -- seconds between two looks at the values now

-- A check's columns (code design V37, V38), after the handle; a depth is paid for by the name. The layout checks read them.
local COLUMNS = {
    { key = "not", width = 44 },
    { key = "marker", width = 14 },
    { key = "category", width = 96 },
    { key = "name", width = "fill", min = 90 },
    { key = "property", width = 100 },
    { key = "op", width = 108 }, -- the drop-down's own art takes 44 of it
    { key = "value", width = 76 },
    { key = "now", width = 84, align = "end" },
}
local WHOLE = { category = 5 } -- a group's words, and a check with no parts, from the category to the value
local GROUP = { category = 2 } -- a picked group's drop-down
local LINKS = { name = "link" } -- l10n: verbatim

local View = {}
local meta = { __index = View }
E.EditConditions = { COLUMNS = COLUMNS, WIDTH = WIDTH, HEIGHT = HEIGHT }

local function plain(s) -- as it is written, a "|" in it no code
    return K.ColorSpans(s, {}, nil, { escape = true })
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

-- what a check's category, property, operator and value are called
function View:Said(row)
    local category = find(self.m:Categories(), row.category)
    local property = row.property and find(self.m:Properties(row.id), row.property)
    local choice = row.choice and find(row.choices, row.choice)
    return category and category.text or row.category,
        property and property.text or row.property or "",
        row.op and (self:Op(row.op) or {}).label or row.op or "",
        choice and choice.text or row.value and plain(row.value) or ""
end

-- a text whose keywords answer the pointer: `spans` with keys
function View:Linked(text, spans, colors)
    local t = AceGUI:Create("HekiliKitText")
    t:SetOptions({ text = text, spans = spans, colors = colors, tip = self.m.input.info, onOpen = self.open })
    return t
end

-- the check's name, linked to what explains it
function View:Name(row)
    local text = row.item and row.item.text or row.name
    if not text then
        return ""
    end
    local topic
    for _, span in ipairs(self.m.input.pack.tokenize(row.key)) do
        if span.key and (not topic or span.key:sub(1, 4) == "obj:") then
            topic = span.key
        end
    end
    return self:Linked(text, { { from = 1, to = #text, kind = "name", key = topic } }, LINKS)
end

-- the texts that change while the row stays as it is built: written into `cells`
function View:Texts(row, cells)
    local strings = self.m.input.strings
    local value = row.now
    if row.kind == "group" then
        value = row.pass
    end
    cells["not"] = row.negated and self:Op("!").label or ""
    cells.now = E.NowText(strings, value, row.pass)
    if row.id == self.m.selected then
        return
    elseif row.kind == "group" then
        local automatic = row.implied and "  " .. K.ColorCode("dim") .. "(" .. strings.implied_group .. ")|r" or ""
        cells.category = self:Op(row.any and "|" or "&").label .. automatic
    elseif not row.raw then
        cells.category, cells.property, cells.op, cells.value = self:Said(row)
    end
end

-- The picked row's controls ---------------------------------------------------------------------------------------------------

function View:Choice(label, tip, list, value, onChange)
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
    c:SetLabel(label)
    c:SetTooltip((texts[value] or "") .. (tip and "\n" .. tip or "")) -- the narrow column may cut it
    c:SetCallback("OnValueChanged", function(_, _, key)
        self:Edit(onChange, key)
    end)
    return c
end

-- a box whose text counts when the player leaves it; back( ) is what it said before
function View:Box(label, back, take)
    local box = AceGUI:Create("HekiliKitInput")
    box:SetOptions({ label = label, value = back(), cell = true, monospace = true })
    box:SetCallback("OnEnterPressed", function()
        box:ClearFocus()
    end)
    box:SetCallback("OnEscapePressed", function()
        box:SetValue(back())
    end)
    box:SetCallback("OnFocusLost", function(_, _, text)
        if self:Open() and text ~= back() then
            self:Edit(take, text)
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
            self:Edit(m.SetName, key)
        end,
    })
    return s
end

local COMPARE_ONE = { ["="] = true, ["!="] = true } -- what a setting's choice can be asked

-- the controls of the picked row by column, and the columns each covers
function View:Controls(row)
    local m, strings = self.m, self.m.input.strings
    if row.kind == "group" then
        local list = { { key = "&", text = self:Op("&").label }, { key = "|", text = self:Op("|").label } }
        local info = self:Op(row.any and "|" or "&").info
        return {
            category = self:Choice(self:Op("&").label, info, list, row.any and "|" or "&", function(_, id, key)
                return m:SetAny(id, key == "|")
            end),
        },
            GROUP
    end
    local function written(part) -- the box's text as the model has it now
        return function()
            local now = self:Row(row.id)
            return now and (now.draft and now.draft.text or now[part]) or ""
        end
    end
    if row.raw then
        return { category = self:Box(strings.value, written("raw"), m.SetRaw) }, WHOLE
    end
    local categories = m:Categories()
    local category = find(categories, row.category)
    local cells = {
        category = self:Choice(strings.category, category and category.info, categories, row.category, m.SetCategory),
    }
    if not (category and category.nameless) then
        cells.name = self:NameField(row)
    end
    local properties = m:Properties(row.id)
    if properties[1] or row.property then
        cells.property = self:Choice(strings.property, nil, properties, row.property, m.SetProperty)
    end
    local operators = m:Operators()
    if row.choices then
        operators = {}
        for _, o in ipairs(m:Operators()) do
            operators[#operators + 1] = COMPARE_ONE[o.key] and o or nil
        end
    end
    local op = row.op and self:Op(row.op)
    cells.op = self:Choice(strings.operator, op and op.info, operators, row.op or "", m.SetOperator)
    if row.op and row.choices then
        local list = {}
        for i, choice in ipairs(row.choices) do
            list[i] = { key = choice.write, text = choice.text }
        end
        cells.value = self:Choice(strings.value, nil, list, row.value, m.SetValue)
    elseif row.op then
        cells.value = self:Box(strings.value, written("value"), m.SetValue)
    end
    return cells
end

-- the picked row's second line: its Not, its tools, and what its category is about
function View:Tools(row)
    local m, strings = self.m, self.m.input.strings
    local line = AceGUI:Create("HekiliKitRow")
    line:SetStyle({ justify = "start", gap = "s" })
    local reverse = AceGUI:Create("HekiliKitToggle")
    reverse:SetLabel(self:Op("!").label)
    reverse:SetTooltip(self:Op("!").info)
    reverse:SetValue(row.negated)
    reverse:SetCallback("OnValueChanged", function(_, _, on)
        self:Edit(m.SetNot, on and true or false)
    end)
    line:AddChild(reverse)
    self.reverse = reverse
    local function button(text, on, act)
        local b = AceGUI:Create("HekiliKitButton")
        b:SetText(text)
        b:SetDisabled(not on)
        b:SetCallback("OnClick", act)
        line:AddChild(b)
    end
    local function move(where)
        return function()
            self:Edit(m.Move, where)
        end
    end
    button(strings.move_up, row.up, move("up"))
    button(strings.move_down, row.down, move("down"))
    button(strings.move_out, row.out, move("out"))
    button(strings.move_into_group, row.into, function()
        self:PickGroup()
    end)
    local own = row.depth > 0 -- the outermost group is the condition itself
    button(strings.duplicate, own, function()
        self:Edit(m.Duplicate)
    end)
    button(strings.delete, own, function()
        self:Delete()
    end)
    local category = row.category and find(m:Categories(), row.category)
    if category and category.info then
        local t = AceGUI:Create("HekiliKitText")
        t:SetColor("dim")
        t:SetText(category.info)
        line:AddChild(t)
    end
    return line
end

-- the group the picked row moves into, picked from the others as they are written
function View:PickGroup()
    local m, items = self.m, {}
    for i, id in ipairs(m:Targets(m.selected)) do
        local row = self:Row(id)
        local text = self:Op(row.any and "|" or "&").label .. "  " .. K.ColorCode("dim") .. plain(row.expr) .. "|r"
        items[i] = { key = id, text = text }
    end
    K.SearchDialog.Open({
        title = m.input.strings.move_into_group,
        placeholder = m.input.strings.search,
        items = items,
        words = self.words,
        parent = self.dlg,
        onAccept = function(pick)
            self:Edit(m.MoveInto, pick.key)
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

-- what a row is built from: with the same answer for each row the list keeps its controls, and only texts and values change
function View:Shape(row)
    local picked = row.id == self.m.selected
    local s = { row.id, row.depth, row.kind, row.category or "", row.name or "", row.op and "op" or "" }
    s[#s + 1] = row.choices and "choices" or ""
    s[#s + 1] = row.raw and (picked and "raw" or row.raw) or ""
    if picked then
        -- a drop-down's tooltip says what it shows: another answer builds it again
        s[#s + 1] = tostring(row.any) .. "\n" .. (row.property or "") .. "\n" .. (row.op or "")
        s[#s + 1] = row.choices and row.value or ""
        for _, flag in ipairs({ "up", "down", "out", "into" }) do
            s[#s + 1] = row[flag] and flag or "-"
        end
    end
    return table.concat(s, "\n")
end

function View:Build(rows)
    local out = {}
    self.controls = nil
    for i, row in ipairs(rows) do
        local cells, span = {}, nil
        if row.id == self.m.selected then
            cells, span = self:Controls(row)
            self.controls = {}
            for key, c in pairs(cells) do
                self.controls[key] = c
            end
        elseif row.kind == "group" then
            span = WHOLE
        elseif row.raw then
            local pack = self.m.input.pack
            cells.category, span = self:Linked(row.raw, pack.tokenize(row.raw), pack.colors), WHOLE
        else
            cells.name = self:Name(row)
        end
        out[i] = { key = row.id, indent = row.depth, cells = cells, span = span }
    end
    return out
end

-- the values of the picked row's controls, where only they moved
function View:Values(row)
    local c = self.controls
    self.reverse:SetValue(row.negated)
    if row.kind == "group" then
        c.category:SetValue(row.any and "|" or "&")
        return
    end
    local box = row.raw and c.category or not row.choices and c.value
    if box then
        box:SetValue(row.draft and row.draft.text or row.raw or row.value)
    elseif c.value then
        c.value:SetValue(row.value)
    end
    if c.property then
        c.property:SetValue(row.property)
    end
    if c.op then
        c.op:SetValue(row.op or "")
    end
end

function View:DrawRows()
    local m, list = self.m, self.list
    local rows, same = m:Rows(), {}
    for i, row in ipairs(rows) do
        same[i] = self:Shape(row)
    end
    local shape = table.concat(same, "\n\n")
    local build = shape ~= self.shape
    self.shape = shape
    if build then
        self.rows = self:Build(rows)
    end
    for i, row in ipairs(rows) do
        local shown = self.rows[i]
        self:Texts(row, shown.cells)
        shown.marker = row.marker
        local issue = row.issues[1]
        shown.tip = issue and m.Docs.IssueText(issue) or nil
        if not build and row.id == m.selected then
            self:Values(row)
        end
    end
    if build then
        list:SetRows(self.rows)
        if list.selected ~= m.selected then
            list:SetSelected(m.selected)
        end
    else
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
    K.SetHidden(self.add, not checks)
    K.SetHidden(self.code, checks)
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
    self.summary:Draw(m:Summary(), m:Total())
    self.dlg:SetButton("accept", { disabled = not m.accept, reason = m.reason })
end

-- Edits -----------------------------------------------------------------------------------------------------------------------

function View:Open()
    return self.dlg.status == "open"
end

--- One edit of the picked row, `f` a call of the model's (nothing for a row that is gone), and what comes of it.
function View:Edit(f, ...)
    f(self.m, self.m.selected, ...)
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

-- a new row goes behind the picked check, into the picked group, or at the condition's end
function View:Add(f)
    local m = self.m
    f(m, m.selected or m:Rows()[1].id)
    self:Did()
end

-- The window ------------------------------------------------------------------------------------------------------------------

-- the rows get what the others leave of `room`, so the window's parts stay where they are
function View:Fit(room)
    local inner = WIDTH - 2 * K.Space("l")
    local rest = 0
    for _, w in ipairs({ self.bar, self.issues.list, self.summary.card }) do
        rest = rest + w:CachedMeasure(inner) + K.Space("m")
    end
    local h = max(LEAST, room - rest)
    if h ~= self.height then
        self.height = h
        self.list:SetFixedHeight(h)
        local line = K.TextHeight(" ", "ChatFontNormal", inner) -- the code box's font
        local lines = max(2, floor((h - 2 * K.Theme.size.issue - K.Space("m")) / max(1, line)))
        self.code:SetLines({ lines, lines })
    end
end

function View:BuildBody(body)
    local m = self.m
    local input = m.input
    local strings = input.strings
    body:SetStyle({ gap = "m" })
    local bar = AceGUI:Create("HekiliKitRow")
    bar:SetStyle({ justify = "between" })
    body:AddChild(bar)
    local views = AceGUI:Create("HekiliSegmented")
    views:SetList({ { key = "checks", text = strings.checks }, { key = "text", text = strings.text } })
    views:SetCallback("OnValueChanged", function(_, _, view)
        if self:Open() then
            m:SetView(view)
            self:Did()
        end
    end)
    bar:AddChild(views)
    local add = AceGUI:Create("HekiliKitRow")
    add:SetStyle({ gap = "s" })
    bar:AddChild(add)
    for _, b in ipairs({ { strings.add_check, m.AddCheck }, { strings.add_group, m.AddGroup } }) do
        local w = AceGUI:Create("HekiliKitButton")
        w:SetText(b[1])
        w:SetCallback("OnClick", function()
            self:Add(b[2])
        end)
        add:AddChild(w)
    end
    local list = AceGUI:Create("HekiliKitList")
    body:AddChild(list)
    list:SetOptions({
        columns = COLUMNS,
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
    local code = AceGUI:Create("HekiliKitCode")
    body:AddChild(code)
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
    self.bar, self.views, self.add, self.list, self.code = bar, views, add, list, code
    local ctx = {
        input = input,
        dlg = self.dlg,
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
    self.issues = E.IssuesView(body, ctx)
    self.summary = E.SummaryView(body, ctx)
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
        buttons = {
            { key = "accept", text = strings.accept, accept = true },
            { key = "cancel", text = strings.cancel },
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
            if self:Open() and self.m:Evaluate() then
                self:Draw()
                if dlg.readOnly then -- the issues' buttons are new
                    dlg:SetReadOnly(true, dlg.readOnlyReason)
                end
            end
        end)
    end
    return dlg
end
