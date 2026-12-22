local _, ns = ...
-- UI/Kit/AplEditor/EntryView.lua (L2409 lane E2V, APL editor code design 2.6): the Edit Entry window. It draws what
-- EntryModel.lua says and hands the player's edits to it; it reads no entry itself.
--   dlg = E.EditEntry.Open( input )   EntryModel.New's input; the kit's dialog, or nil when it could not open.
--     onAccept( m:Result() ) or onCancel( how ), once.
-- The board's cards one under the other (Action, Conditions, Modifiers, Display), scrolling as one page, in the panes of Edit
-- Conditions: what the conditions say and what is wrong stand beside them where there is room, else below. Every field is a row of
-- a list, so names, controls and buttons stand in the same columns in every card; a row's own line under it says what is wrong.

local K, E = ns.UIKit, ns.AplEditor
local AceGUI = LibStub("AceGUI-3.0")
local ipairs, setmetatable, pcall, error = ipairs, setmetatable, pcall, error
local max, floor, concat = math.max, math.floor, table.concat

local WIDE = 1120 -- as Edit Conditions: the body's width from which the panes stand side by side, and their shares
local LEFT, BELOW = 7 / 10, 3 / 5
local LEAST = 4 * K.Theme.size.control
local PAD, GAP = K.Space("l"), K.Space("m")
local NOTE = 20 -- a row's own line under it
local EDIT, REMOVE = 28, 24 -- the "{ }" and the cross
local HEADED = { K.Space("s"), PAD, K.Space("s"), PAD } -- a card's inside: its bar and its last row's own line have room already

local View = {}
local meta = { __index = View }
E.EditEntry = {}

-- Rows ------------------------------------------------------------------------------------------------------------------------

-- a card with a list of fields; `framed`: each field in a box of its own
function View:List(title, framed)
    local card = AceGUI:Create("HekiliKitCard")
    card:SetStyle({ columns = 1, gap = "s", padding = HEADED })
    card:SetCollapsible(true)
    card:SetTitle(title)
    self.form:AddChild(card)
    local list = AceGUI:Create("HekiliKitList")
    card:AddChild(list)
    local rec = { card = card, list = list, framed = framed, rows = {}, built = {} }
    self.lists[#self.lists + 1] = rec
    return rec
end

-- the names' column pays for a child's depth, so the controls stand in one column
function View:Columns(rec)
    local inner = self.formWidth - 2 * PAD - 2 * K.Space("s")
    local value = inner - K.Theme.size.label - EDIT - REMOVE - 3 * GAP
    rec.list:SetOptions({
        columns = {
            { key = "text", width = "fill" },
            { key = "value", width = value },
            { key = "edit", width = EDIT, align = "center" },
            { key = "remove", width = REMOVE, align = "center" },
        },
        framed = true,
        detail = function() end, -- no second line: every tool is in its row
        onSelect = function(key)
            rec.list:SetSelected(nil)
            if self:Details(key) then
                self.ctx.open("key:" .. key)
            end
        end,
        rows = rec.rows,
    })
end

-- whether the explanation of the option `key` says more than its tooltip
function View:Details(key)
    local entry = self.m.input.info and self.m.input.info("key:" .. key)
    return entry and entry.details ~= nil
end

-- the controls of the field `f`: { shown = its row, field = its control }
function View:Row(f, framed)
    local strings = self.m.input.strings
    local field = E.Kind(f, framed) and E.Field(f, self.ctx)
    local cells = { value = field and field.w }
    if f.control == "cond" or f.control == "expr" then
        cells.edit = E.Button({ text = K.ColorCode("text") .. "{ }|r", hit = 26, tip = strings.edit_conditions .. ": " .. f.text }, function()
            self:OpenConditions(f.key, f.text)
        end)
    elseif f.control == "icon" then
        cells.edit = self.m.input.names.icons
            and E.Button({ text = "…", hit = 26, tip = strings.search .. ": " .. f.text }, function()
                self:PickIcon(f.key)
            end)
    end
    if framed then
        local names = {}
        for i, child in ipairs(f.children or {}) do
            names[i] = child.text
        end
        local tip = names[1] and strings.remove_children:format(concat(names, ", ")) or strings.remove
        cells.remove = E.Button({ icon = "common-icon-redx", size = 12, tip = tip }, function()
            self:Edit("Remove", f.key)
        end)
    end
    return { field = field, shown = { key = f.key, text = f.text, cells = cells, bare = not framed, under = "value" } }
end

-- `items`: fields, and header rows between them; a field's children come under it, one step in
function View:DrawList(rec, items)
    local flat, same = {}, {}
    local function add(f, depth)
        flat[#flat + 1] = f
        local kids = f.children or {}
        f.kind = f.control and E.Kind(f, rec.framed)
        same[#same + 1] = (f.key or f.text) .. "\n" .. (f.kind or "") .. depth .. #kids
        for _, child in ipairs(kids) do
            add(child, depth + 1)
        end
        f.depth, f.tail = depth, kids[1] and kids[#kids].key or nil
    end
    for _, f in ipairs(items) do
        f.bare = f.header -- a kind's name stands free over its boxes
        add(f, 0)
    end
    local shape = concat(same, "\n\n")
    local built, build = {}, shape ~= rec.shape
    if build then
        rec.shape, rec.rows = shape, {}
        for i, f in ipairs(flat) do
            if f.header then
                rec.rows[i] = f
            else
                local old = rec.built[f.key]
                local kids = f.children and #f.children or 0
                local b = old and old.kids == kids and old.kind == f.kind and old or self:Row(f, rec.framed)
                b.kids, b.kind, built[f.key], rec.rows[i] = kids, f.kind, b, b.shown
            end
        end
        rec.built = built
    end
    for _, f in ipairs(flat) do
        local b = not f.header and rec.built[f.key]
        if b then
            local shown, issue = b.shown, f.issues and f.issues[1]
            if b.field then
                b.field:Set(f)
            end
            shown.indent, shown.tail, shown.marker = f.depth, f.tail, f.marker
            shown.note = issue and K.ColorSpans(self.m.Docs.IssueText(issue), {}, nil, { escape = true }) or ""
            local more = rec.framed and self:Details(f.key) -- a bare row takes no click
            shown.tip = { title = f.text, text = f.tip, footer = more and self.m.input.strings.more or nil }
            local why = f.closed and self.m.Docs.IssueText(f.closed)
            if shown.cells.edit and f.kind ~= "icon" then
                shown.cells.edit:SetDisabled(why ~= nil, why)
            end
            if f.kind == "input" or f.kind == "icon" then
                b.field.w:SetIssue(shown.note ~= "" and shown.note or nil)
            end
        end
    end
    if build then
        rec.list:SetRows(rec.rows)
    end
    K.SetHidden(rec.list, not flat[1])
    -- what the folded card's bar says: what is set in it, and whether something is wrong there
    local said, bad, any = {}, false, false
    for _, f in ipairs(flat) do
        any = any or f.set
        said[#said + 1] = f.set and f.depth == 0 and f.text or nil
        bad = bad or f.marker ~= nil
    end
    rec.card:SetSummary(concat(said, ", "))
    rec.card:SetIssue(bad)
    return any, bad
end

-- Drawing ---------------------------------------------------------------------------------------------------------------------

--- Everything as the model says it is now, in one layout.
function View:Draw()
    local body = self.dlg.body
    body:PauseLayout()
    local ok, err = pcall(self.DrawParts, self)
    body:ResumeLayout()
    K.RequestLayout(body)
    self.live.Lock()
    if not ok then
        error(err, 0)
    end
end

function View:DrawParts()
    local m = self.m
    local strings = m.input.strings
    local fields = { { key = "type", text = strings.entry_type, control = "choice", choices = m:Types(), value = m.type } }
    for _, f in ipairs(m:Fields("action")) do
        if f.key == "enabled" then -- in the card's title line
            self.enabled:SetValue(f.value)
            self.enabled:SetLabel(f.text)
            self.enabled:SetTooltip(f.tip)
        else
            fields[#fields + 1] = f
        end
    end
    self:DrawList(self.action, fields)
    self:DrawList(self.modifiers, K.GroupRows(m:Modifiers(), { groupSort = "label", itemSort = "label" }))
    local display = m:Fields("display")
    local any, bad = self:DrawList(self.display, display)
    -- with nothing in it, it starts folded; a field that gets a value and an issue open it, the player's own fold holds else
    if not any then
        self.display.card:SetSummary(strings.not_set)
    end
    if self.display.any ~= any or bad and not self.display.bad then
        self.display.card:SetCollapsed(not any and not bad)
    end
    self.display.any, self.display.bad = any, bad
    K.SetHidden(self.display.card, not display[1])
    K.SetHidden(self.modifiers.card, m.readOnly)
    K.SetHidden(self.conditions, m.readOnly)
    E.Write(self.criteria, m:TextOf("criteria"))
    E.Mark(self.criteria, m.issues, "criteria")
    E.Write(self.strip, m.text)
    E.Write(self.line, m.text)
    K.SetHidden(self.well, not self.wide)
    K.SetHidden(self.last, self.wide)
    local gone = {} -- the comments an edit has taken; one that is only not in the line stays in the entry
    for _, note in ipairs(m.notes) do
        if note.gone then
            gone[#gone + 1] = strings.note_comment_gone:format(m.Docs.KEY[note.key].label)
        end
    end
    self.issues:Draw(m.issues, gone)
    local c = m:Conditions()
    local _, value = c:Total()
    self.summary:Draw(c:Summary(), strings.action_result, value)
    self.pill:SetText(
        m.errors > 0 and strings.errors:format(m.errors)
            or m.warnings > 0 and strings.warnings:format(m.warnings)
            or strings.valid
    )
    self.pill:SetColor(m.errors > 0 and "bad" or m.warnings > 0 and "advanced" or "good")
    self.dlg:SetSubtitle(self:About(fields))
    self.dlg:SetButton("accept", { disabled = not m.accept, reason = m.reason })
end

-- what the entry does, for the title line: its ability, else its type's name
function View:About(fields)
    local item = self.m.type == "use" and fields[2] and fields[2].item
    if item then
        return (item.icon and "|T" .. item.icon .. ":16|t " or "") .. item.text
    end
    for _, t in ipairs(fields[1].choices) do
        if t.key == self.m.type then
            return t.text
        end
    end
end

-- Edits -----------------------------------------------------------------------------------------------------------------------

--- One edit, a call of the model's by its name. It is drawn also when nothing changed: a modifier just listed has no value yet.
function View:Edit(call, ...)
    if not self.live.Locked() then
        self.m[call](self.m, ...)
        E.Ask(self.m:Conditions())
        self:Draw()
    end
end

--- To what the issue `i` is about: its card opens, its field scrolls into view and gets the keys. A modifier's own modifier is
--- not there while that one is off: then to that one. The conditions have no box here: to their card.
function View:GoTo(i)
    local card, b, frame
    if i.key == "criteria" then
        card, frame = self.conditions, self.criteria.frame
    end
    local row = self.m.Apl.KEYS[i.key]
    for _, rec in ipairs(self.lists) do
        local found = rec.built[i.key] or row and row.parent and rec.built[row.parent]
        if found then
            card, b = rec.card, found
            frame = found.field and found.field.w.frame or found.shown.cells.remove.frame
        end
    end
    if not card then
        return
    end
    card:SetCollapsed(false)
    self.form:ScrollTo(frame, NOTE)
    local w = b and b.field and b.field.w
    if w and w.Focus and not self.live.Locked() then
        w:Focus()
    end
end

function View:OpenConditions(key, label)
    local m = self.m
    local input = m:Open(key)
    input.title, input.subtitle, input.parent = m.input.strings.edit_conditions, label, self.dlg
    input.resultLabel = key == "criteria" and m.input.strings.action_result or nil
    input.onAccept = function(result)
        if result.changed then
            self:Edit("Set", key, result.text)
        end
    end
    input.onCancel = function() end
    E.EditConditions.Open(input)
end

-- a search's chips: everything, then each of the `groups`
function View:Chips(groups)
    local chips = { { key = "", text = self.m.input.strings.all } }
    for _, g in ipairs(groups) do
        local has = {}
        for _, item in ipairs(g.items) do
            has[item.key] = true
        end
        local name = g.sub or g.label
        chips[#chips + 1] = {
            key = name,
            text = name,
            match = function(item)
                return has[item.key]
            end,
        }
    end
    return chips
end

function View:PickIcon(key)
    local input = self.m.input
    local groups = input.names.icons()
    K.SearchDialog.Open({
        title = input.strings.icons,
        placeholder = input.strings.search,
        getGroups = function()
            return groups
        end,
        itemSort = "label",
        chips = self:Chips(groups),
        layout = "grid",
        cellSize = 40, -- the board's
        selected = self.m:TextOf(key),
        words = self.ctx.words,
        parent = self.dlg,
        onAccept = function(pick)
            self:Edit("Set", key, pick.key)
        end,
        onCancel = function() end,
    })
end

function View:AddModifier()
    local m, strings = self.m, self.m.input.strings
    K.SearchDialog.Open({
        title = strings.add_modifier,
        placeholder = strings.search,
        getGroups = function()
            return m:Addable()
        end,
        groupSort = "label",
        itemSort = "label",
        chips = self:Chips(K.SortGroups(m:Addable(), { groupSort = "label" })),
        words = self.ctx.words,
        parent = self.dlg,
        onAccept = function(pick)
            self:Edit("Add", pick.key)
        end,
        onCancel = function() end,
    })
end

-- The window ------------------------------------------------------------------------------------------------------------------

function View:Fit(room)
    self.room = room or self.room
    local inner = self.dlg.width - 2 * PAD
    local wide = inner >= WIDE
    local left = wide and floor((inner - GAP) * LEFT) or inner
    if self.inner ~= inner then
        self.wide, self.inner, self.formWidth = wide, inner, left - K.SCROLLBAR
        local right = wide and inner - GAP - left or inner
        self.body:SetStyle({ layout = "grid", columns = wide and { left, right } or { inner }, gap = "m" })
        local summary = floor((right - GAP) * BELOW)
        self.right:SetStyle({
            layout = "grid",
            columns = wide and { right } or { summary, right - GAP - summary },
            gap = "m",
        })
        for _, rec in ipairs(self.lists) do
            self:Columns(rec)
        end
        if self.action.shape then
            self:Draw()
        end
    end
    if not self.room then
        return
    end
    local h = self.room
    if wide then
        local right = inner - GAP - left
        self.summary:SetHeight(h - GAP - self.issues.card:CachedMeasure(right), right)
        h = h - self.well:CachedMeasure(left) - GAP
    else
        self.summary:SetHeight(nil, floor((inner - GAP) * BELOW))
        h = h - self.right:CachedMeasure(inner) - GAP
    end
    h = max(LEAST, floor(h))
    if h ~= self.height then
        self.height = h
        self.form:SetMaxLines(h / K.TextHeight("0", "GameFontHighlight", 100), true, true) -- a Card's own measure of a line
    end
end

-- a text to read, as Edit Conditions shows one
function View:Strip(parent, pack)
    local strip, well = AceGUI:Create("HekiliKitCode"), AceGUI:Create("HekiliKitPage")
    well:SetStyle({ background = "well" })
    parent:AddChild(well)
    well:AddChild(strip)
    strip:SetOptions({
        text = "",
        pack = pack or self.m.input.pack,
        lines = { 2, 2 },
        readOnly = true,
        cell = true,
        tip = self.m.input.info,
        onOpen = self.ctx.open,
    })
    return strip, well
end

function View:BuildBody(body)
    local m = self.m
    local strings = m.input.strings
    self.body, self.lists = body, {}
    local pane = AceGUI:Create("HekiliKitPage")
    pane:SetStyle({ gap = "m" })
    body:AddChild(pane)
    self.right = AceGUI:Create("HekiliKitPage")
    body:AddChild(self.right)
    local form = AceGUI:Create("HekiliKitCard") -- no box, no title: the part that scrolls
    form:SetStyle({ columns = 1, gap = "m", backdrop = false, padding = { 0, K.SCROLLBAR, 0, 0 } })
    form:SetMaxLines(1, true, true) -- Fit says how many
    pane:AddChild(form)
    self.form = form

    self.action = self:List(strings.action)
    self.enabled = AceGUI:Create("HekiliKitToggle")
    self.enabled:SetCallback("OnValueChanged", function(_, _, value)
        self:Edit("Set", "enabled", value)
    end)
    self.action.card:SetAction(self.enabled)

    local card = AceGUI:Create("HekiliKitCard")
    card:SetStyle({ columns = 1, gap = "s", padding = HEADED })
    card:SetCollapsible(true)
    card:SetTitle(strings.conditions)
    form:AddChild(card)
    card:SetAction(E.Button({ text = K.ColorCode("text") .. strings.edit_conditions_more .. "|r" }, function()
        self:OpenConditions("criteria", strings.conditions)
    end))
    self.conditions, self.criteria = card, self:Strip(card)

    self.modifiers = self:List(strings.modifiers, true)
    self.modifiers.card:SetStyle({ columns = 1, gap = "s", padding = { K.Space("s"), PAD, PAD, PAD } })
    local foot = AceGUI:Create("HekiliKitRow")
    foot:SetStyle({ wrap = false, justify = "start" })
    foot:AddChild(E.Button({ icon = "itemupgrade_greenplusicon", size = 12, label = strings.add_modifier }, function()
        self:AddModifier()
    end))
    self.modifiers.card:AddChild(foot)

    self.display = self:List(strings.display)
    self.last = AceGUI:Create("HekiliKitCard") -- the entry's line, where it has no place under the form
    self.last:SetStyle({ columns = 1, gap = "s", padding = HEADED })
    self.last:SetCollapsible(true)
    self.last:SetTitle(strings.text)
    form:AddChild(self.last)
    self.line = self:Strip(self.last, m.input.pack.line)
    self.strip, self.well = self:Strip(pane, m.input.pack.line)

    local ctx = {
        input = m.input,
        dlg = self.dlg,
        pass = function(pass)
            if self.live.Dark() then
                return nil
            end
            return pass
        end,
        tell = function(id)
            return E.Tell(self.m:Conditions(), id, self.live.Dark())
        end,
        pick = function(issue)
            self:GoTo(issue)
        end,
        where = function(issue)
            local words = m.Docs.KEY[issue.key]
            return words and words.label .. ": " or ""
        end,
        button = function() end,
        words = {},
    }
    self.summary = E.SummaryView(self.right, ctx)
    self.issues = E.IssuesView(self.right, ctx)
    self:Fit()
end

function E.EditEntry.Open(input)
    local self = setmetatable({ m = E.EntryModel.New(input) }, meta)
    local strings = input.strings
    self.ctx = {
        input = input,
        words = { accept = strings.accept, cancel = strings.cancel, none = strings.no_matches, pick = strings.pick_first },
        set = function(key, value)
            if key == "type" then
                self:Edit("SetType", value)
            else
                self:Edit("Set", key, value)
            end
        end,
    }
    local function stop()
        if self.live then
            self.live.Stop()
        end
    end
    local dlg = K.Dialog.Open({
        title = input.title,
        subtitle = " ",
        notice = input.notice,
        parent = input.parent,
        width = 780, -- with no window to fill
        height = 584,
        fill = true,
        tools = function(row)
            self.pill = AceGUI:Create("HekiliStatus")
            -- as high as the views of Edit Conditions beside it, and clear of the close button: the title lines are alike
            local around = AceGUI:Create("HekiliKitRow")
            around:SetStyle({ wrap = false, padding = { 2, GAP, 2, 0 } })
            around:AddChild(self.pill)
            row:AddChild(around)
        end,
        buttons = {
            { key = "cancel", text = strings.cancel },
            { key = "accept", text = strings.accept, accept = true },
        },
        build = function(body, dlg)
            self.dlg, self.ctx.dlg = dlg, dlg
            function self.ctx.open(topic)
                E.Explain(input, dlg, topic)
            end
            self.live = E.Live(input, dlg, {
                ask = function()
                    return E.Ask(self.m:Conditions())
                end,
                draw = function()
                    self:Draw()
                end,
            })
            self:BuildBody(body)
            E.Ask(self.m:Conditions())
            self:Draw()
        end,
        onRoom = function(room)
            self:Fit(room)
        end,
        onReadOnly = function()
            self.live.Changed()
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
    return dlg
end
