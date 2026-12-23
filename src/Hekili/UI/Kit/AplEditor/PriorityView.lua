local _, ns = ...
-- UI/Kit/AplEditor/PriorityView.lua (L2409 lane E3V, APL editor code design 2.6): the Edit Priority window: the action lists as
-- tabs, the shown one's entries, what the picked entry's conditions say now, the issues, and the whole priority as text. It draws
-- what PriorityModel.lua says and hands the player's clicks to it.
--   dlg = E.EditPriority.Open( input )   PriorityModel.New's input; the kit's dialog, or nil when it could not open.
--     onAccept( { text, issues, changed, notes } ) or onCancel( how ), once; dlg:SetReadOnly( flag, notice ) while the player fights.
-- For the mouse, as Edit Conditions: a row is picked by a click and has its tools under it, a double click opens Edit Entry, the
-- handle drags it within its list, or onto the tab of another one (to its end). A row holds texts alone, no control: a priority
-- has a hundred entries.

local K, E = ns.UIKit, ns.AplEditor
local AceGUI = LibStub("AceGUI-3.0")
local ipairs, max, floor, concat = ipairs, math.max, math.floor, table.concat
local pcall, error, unpack = pcall, error, unpack

local WIDE = 1120 -- as Edit Conditions: from here on the panes stand side by side
local LEFT = 7 / 10
local BELOW = 3 / 5
local LEAST = 4 * K.Theme.size.control
local PAD, GAP = K.Space("l"), K.Space("m")
local TOOL = 14
local NEW = "\n" -- "New Action List" among the lists: no name has a line break

local COLUMNS = {
    { key = "index", width = 20, align = "end" },
    { key = "text", width = 236 },
    { key = "line", width = "fill" },
    { key = "marker", width = 14 },
}
local SIGN =
    { error = "|TInterface\\COMMON\\Indicator-Red:12|t", warning = "|TInterface\\COMMON\\Indicator-Yellow:12|t" }

local View = {}
local meta = { __index = View }
E.EditPriority = {}

-- `text` as it is written, coloured by `spans`; without the first `cut` bytes
local function colored(text, spans, colors, cut)
    local rest = {}
    for _, s in ipairs(spans) do
        if s.from > cut then
            rest[#rest + 1] = { from = s.from - cut, to = s.to - cut, kind = s.kind }
        end
    end
    return K.ColorSpans(text:sub(cut + 1), rest, colors, { escape = true })
end

-- the language pack of the whole text: each line's head, then the entry as `pack.line` reads it; a line is read once
local function textPack(pack)
    local read = {}
    local function entry(line)
        read[line] = read[line] or pack.line.tokenize(line)
        return read[line]
    end
    return {
        colors = pack.line.colors,
        tokenize = function(text)
            local spans, at = {}, 1
            while at <= #text do
                local stop = text:find("\n", at, true) or #text + 1
                local eq = text:sub(at, at) ~= "#" and text:find("=", at, true) -- a comment's line has no colour
                if eq and eq < stop then
                    local first = text:sub(eq + 1, eq + 1) == "/" and eq + 2 or eq + 1
                    spans[#spans + 1] = { from = at, to = first - 1, kind = "namespace" }
                    for _, s in ipairs(entry(text:sub(first, stop - 1))) do
                        spans[#spans + 1] =
                            { from = s.from + first - 1, to = s.to + first - 1, kind = s.kind, key = s.key }
                    end
                end
                at = stop + 1
            end
            return spans
        end,
    }
end

-- Words -----------------------------------------------------------------------------------------------------------------------

-- What the entry of `row` does: the text, the icon, and the option its text names (nil: none), which its line need not repeat.
function View:Does(row)
    local m, entry = self.m, row.entry
    local function ability(key)
        local item = m.names.get("ability", key)
        local own = key and K.ColorSpans(key, {}, nil, { escape = true }) or m.input.strings.no_ability
        return item and item.text or K.ColorCode("dim") .. own .. "|r", item and item.icon
    end
    if row.type == "use" then
        return ability(entry.action)
    elseif entry.steps then -- a sequence: what it uses, in turn
        local names = {}
        for i, step in ipairs(entry.steps) do
            local text, icon = ability(step.action)
            names[i] = (icon and "|T" .. icon .. ":16|t " or "") .. K.ColorCode("text") .. text .. "|r"
        end
        return concat(names, ", ")
    end
    local words = m.Apl.Docs.TYPE[row.type].label
    if entry.action == "restart_sequence" then
        words = m.input.strings.restart_sequence
    elseif row.type == "other" and entry.window_name then
        words = m.Apl.Docs.NS.window.label
    end
    local name = entry.list_name or entry.var_name or entry.window_name or entry.buff_name or entry.potion
    return name and words .. ": " .. K.ColorCode("text") .. K.ColorSpans(name, {}, nil, { escape = true }) .. "|r"
        or words,
        nil,
        name
end

-- The rest of its line, coloured: what it takes beside what Does says. A line is read once.
function View:Rest(row, name)
    local colors, text = self.m.input.pack.line, row.text
    local known = self.read[text]
    if not known then
        local cut = text:find(",", 1, true) or #text
        local named = name and "name=" .. name
        if named and text:sub(cut + 1, cut + #named) == named then
            cut = cut + #named + 1
        end
        known = { on = colored(text, colors.tokenize(text), colors.colors, cut), off = colored(text, {}, nil, cut) }
        self.read[text] = known
    end
    return row.enabled and known.on or known.off
end

-- where an issue is: the list, and the entry in it
function View:Where(issue)
    if issue.line then
        return self.m.input.strings.text_line:format(issue.line) .. ": "
    end
    return issue.list and issue.index and issue.list .. " " .. issue.index .. ": " or ""
end

-- Drawing ---------------------------------------------------------------------------------------------------------------------

function View:Tools(id)
    local m, strings = self.m, self.m.input.strings
    local row
    for _, r in ipairs(m:Rows()) do
        row = r.id == id and r or row
    end
    if not row then
        return nil
    end
    local tools = AceGUI:Create("HekiliKitRow")
    tools:SetStyle({ wrap = false, justify = "start", gap = "xs" })
    local fixed = m:Targets(id) == nil -- the Wait of an empty list, and the declared windows
    tools:AddChild(E.Button({ text = K.ColorCode("text") .. strings.edit_entry .. "|r" }, function()
        self:OpenEntry(id)
    end))
    if m.list ~= "windows" then
        tools:AddChild(E.Button({ icon = "itemupgrade_greenplusicon", size = 12, label = strings.add_entry }, function()
            self:OpenEntry()
        end))
    end
    local function tool(icon, text, on, reason, act)
        tools:AddChild(E.Button({ icon = icon, size = TOOL, tip = text, disabled = not on, reason = reason }, act))
    end
    tool("editmode-up-arrow", strings.move_up, row.up, strings.is_first, function()
        self:Edit("Move", id, "up")
    end)
    tool("editmode-down-arrow", strings.move_down, row.down, strings.is_last, function()
        self:Edit("Move", id, "down")
    end)
    tool("common-icon-forwardarrow", strings.move_to_list, not fixed, nil, function()
        self:PickList(id)
    end)
    -- Import takes one window of a name
    local kind, made = m.Apl.Declares(row.entry)
    local twice = not fixed and kind == "window" and { code = "window_twice", args = { name = made } } or nil
    local why = twice and m.Apl.Docs.IssueText(twice)
    tool("friends-icon-battlenet-copy", strings.duplicate_entry, not fixed and not twice, why, function()
        self:Edit("Duplicate", id)
    end)
    tool("common-icon-redx", strings.delete_entry, row.delete, nil, function()
        self:Leave("Delete", strings.deleting_last, id)
    end)
    local on = AceGUI:Create("HekiliKitToggle")
    on:SetLabel(m.Apl.Docs.KEY.enabled.label)
    on:SetValue(row.enabled)
    on:SetCallback("OnValueChanged", function(_, _, value)
        self:Edit("SetEnabled", id, value)
    end)
    tools:AddChild(on)
    return tools
end

function View:DrawTabs()
    local tabs, same = {}, {}
    for i, l in ipairs(self.m:Lists()) do
        self.keys[i] = l.key
        local sign = l.marker and " " .. SIGN[l.marker] or ""
        tabs[i] =
            { label = l.key .. "  " .. K.ColorCode("dim") .. l.count .. "|r" .. sign, selected = l.key == self.m.list }
        same[i] = tabs[i].label .. (tabs[i].selected and "*" or "")
    end
    local shape = concat(same, "\n")
    if shape ~= self.shape then
        self.shape = shape
        self.tabs:SetTabs(tabs)
        local shown
        for _, l in ipairs(self.m:Lists()) do
            shown = l.key == self.m.list and l or shown
        end
        self.remove:SetDisabled(shown.root, shown.root and self.m.input.strings.root_list or nil)
    end
end

function View:DrawRows()
    local m, rows = self.m, {}
    for i, row in ipairs(m:Rows()) do
        local text, icon, name = self:Does(row)
        local first = row.issues[1]
        rows[i] = {
            key = row.id,
            text = row.enabled and row.type ~= "use" and K.ColorCode("dim") .. text or text,
            icon = icon,
            marker = row.marker or not row.enabled and "off" or nil,
            note = first and m.Apl.Docs.IssueText(first) or nil,
            under = "text",
            cells = {
                index = K.ColorCode("dim") .. row.index .. "|r",
                line = row.placeholder and m.input.strings.empty_list or self:Rest(row, name),
            },
        }
    end
    self.list:SetRows(rows, self.shown ~= m.list)
    self.shown = m.list
end

--- Everything as the model says it is now, in one layout; `still`: the entries are what they were.
function View:Draw(still)
    local body = self.dlg.body
    body:PauseLayout()
    local ok, err = pcall(self.DrawParts, self, still)
    body:ResumeLayout()
    K.RequestLayout(body)
    self.live.Lock()
    if not ok then
        error(err, 0)
    end
end

function View:DrawParts(still)
    local m, strings = self.m, self.m.input.strings
    local entries = self.view == "entries"
    self.views:SetValue(self.view)
    K.SetHidden(self.pane, not entries)
    K.SetHidden(self.code, entries)
    self:DrawTabs()
    local unused
    for _, issue in ipairs(m.issues) do
        unused = unused or issue.code == "unused_list" and issue.list == m.list and issue
    end
    K.SetHidden(self.notice, not unused)
    if unused and unused ~= self.unused then
        self.notice:SetOptions({
            text = m.Apl.Docs.IssueText(unused),
            tone = "warning",
            action = {
                text = strings.add_call:format(unused.into),
                onClick = function()
                    self:Edit("AddCall", unused.list)
                end,
            },
        })
    end
    self.unused = unused
    if not entries then
        E.Write(self.code, m.typed or m.text)
    elseif not still then
        self:DrawRows()
    end
    if entries and (not still or self.list.selected ~= m.selected) then
        self.list:SetSelected(m.selected)
    end
    local notes = {}
    for _, note in ipairs(m.notes) do
        if note.code == "empty_list" then
            notes[#notes + 1] = strings.note_empty_list:format(note.list)
        elseif note.gone then
            local where = note.key and m.Apl.Docs.KEY[note.key].label
                or note.line and strings.text_line:format(note.line)
                or note.list .. " " .. note.index
            notes[#notes + 1] = strings.note_comment_gone:format(where)
        end
    end
    self.issues:Draw(m.issues, notes)
    local c = m:Conditions()
    local _, value = c:Total()
    self.summary:Draw(c:Summary(), strings.action_result, value)
    local text, icon = self:Does({ entry = m:Find(m.selected).entry, type = m.Apl.TypeOf(m:Find(m.selected).entry) })
    local about = (icon and "|T" .. icon .. ":16|t " or "") .. K.ColorCode("text") .. text .. "|r"
    self.summary.card:SetTitle(strings.summary .. "  " .. about)
    self.pill:SetText(
        m.errors > 0 and strings.errors:format(m.errors)
            or m.warnings > 0 and strings.warnings:format(m.warnings)
            or strings.valid
    )
    self.pill:SetColor(m.errors > 0 and "bad" or m.warnings > 0 and "advanced" or "good")
    self.dlg:SetButton("accept", { disabled = not m.accept, reason = m.reason })
    self:Fit()
end

-- Edits -----------------------------------------------------------------------------------------------------------------------

--- One edit, a call of the model's by its name; what it returned.
function View:Edit(call, ...)
    if self.live.Locked() then
        return nil
    end
    local done, ask = self.m[call](self.m, ...)
    E.Ask(self.m:Conditions())
    self:Draw()
    return done, ask
end

--- Another text in place of the one there is; one that does not read stays before the player.
function View:Type(text)
    self:Edit("SetText", text)
    if self.m.typed then
        self.view = "text"
        self:Draw()
    end
end

--- Takes the entry `id` out of its list by the model's `call`, or the list `id` with all its entries. Would that empty a list others
--- call, the player says first what becomes of the calls; `says`: what is about to happen, with the callers in it (or the entries).
function View:Leave(call, says, id, ...)
    local m, strings = self.m, self.m.input.strings
    local done, ask = self:Edit(call, id, ...)
    if done ~= false or not (ask and ask.calls) then
        return
    end
    local whole = call == "DeleteList"
    local calls, args = {}, { ... }
    for i, c in ipairs(ask.calls) do
        calls[i] = c.list .. " " .. c.index
    end
    local text = says:format(whole and ask.count or concat(calls, ", "))
    if whole and calls[1] then
        text = text .. " " .. strings.called_from:format(concat(calls, ", "))
    end
    if ask.gone[1] then
        text = text .. " " .. strings.deletes_lists:format(concat(ask.gone, ", "))
    end
    local function answer(with)
        args[#args + 1] = with
        self:Edit(call, id, unpack(args))
    end
    local choices = {
        { key = "cancel", text = strings.cancel, accept = false },
        { key = "delete", text = calls[1] and strings.delete_calls or strings.remove_action_list },
    }
    local instead
    if calls[1] and ask.instead[1] then
        choices[3] = { key = "change", text = strings.change_calls }
        instead = { label = strings.call_instead, items = ask.instead }
    end
    K.Prompt.Open({
        title = strings.remove_list:format(m.list),
        text = text,
        parent = self.dlg,
        pick = instead,
        choices = choices,
        onAccept = function(r)
            answer(r.choice == "delete" and "delete" or r.pick)
        end,
        onCancel = function() end,
    })
end

--- One of the action lists `names`, picked in a search; `more`: another item under them.
function View:Search(title, names, act, more)
    local strings, items = self.m.input.strings, {}
    for i, name in ipairs(names) do
        items[i] = { key = name, text = name }
    end
    items[#items + 1] = more
    K.SearchDialog.Open({
        title = title,
        placeholder = strings.search,
        items = items,
        words = {
            accept = strings.accept,
            cancel = strings.cancel,
            none = strings.no_matches,
            pick = strings.pick_first,
        },
        parent = self.dlg,
        onAccept = function(pick)
            act(pick.key)
        end,
        onCancel = function() end,
    })
end

--- What the pointer is over with the entry `id` in the hand (nil: none): the tab of a list it may go to is lit, and is its place.
function View:OnTab(id)
    local i = id and self.tabs:Under()
    if i ~= self.lit then
        self.lit, self.onTab = i, nil
        for _, name in ipairs(i and self.m:Targets(id) or {}) do
            if name == self.keys[i] then
                self.onTab = { list = name }
            end
        end
        self.tabs:Light(self.onTab and i)
    end
    return self.onTab
end

function View:PickList(id)
    local strings = self.m.input.strings
    self:Search(strings.move_to_list, self.m:Targets(id), function(key)
        if key == NEW then
            self:NameList(id)
        else
            self:Leave("MoveTo", strings.moving_last, id, key)
        end
    end, { key = NEW, text = strings.new_list })
end

--- A new action list, which the entry `id` begins: a list is there only while it has an entry.
function View:NameList(id)
    local m, strings = self.m, self.m.input.strings
    K.Prompt.Open({
        title = strings.name_new_list,
        parent = self.dlg,
        input = {
            placeholder = strings.list_name,
            validate = function(name)
                local fault = m:NameFault(name)
                if name == "" then
                    return false -- nothing typed yet is no fault
                end
                return fault == nil, fault and m.Apl.Docs.IssueText({ code = fault })
            end,
        },
        choices = {
            { key = "cancel", text = strings.cancel, accept = false },
            { key = "create", text = strings.create_and_move },
        },
        onAccept = function(r)
            self:Leave("MoveToNew", strings.moving_last, id, r.text)
        end,
        onCancel = function() end,
    })
end

--- Edit Entry over the window, on the entry `id`; nil: on a new one, below the picked one.
function View:OpenEntry(id)
    if self.live.Locked() then
        return
    end
    local input = self.m:EntryInput(id)
    input.title = id and self.m.input.strings.edit_entry or self.m.input.strings.add_entry
    input.parent = self.dlg
    input.onAccept = function(result)
        if id then
            self:Edit("Replace", id, result)
        else
            self:Edit("Add", result)
        end
    end
    input.onCancel = function() end
    E.EditEntry.Open(input)
end

function View:Show(list)
    self.m:ShowList(list)
    E.Ask(self.m:Conditions())
    self:Draw()
end

-- The window ------------------------------------------------------------------------------------------------------------------

function View:Fit(room)
    self.room = room or self.room
    local inner = self.dlg.width - 2 * PAD
    local wide = inner >= WIDE
    local left = wide and floor((inner - GAP) * LEFT) or inner
    local right = wide and inner - GAP - left or inner
    if self.inner ~= inner then
        self.inner = inner
        self.body:SetStyle({ layout = "grid", columns = wide and { left, right } or { inner }, gap = "m" })
        local summary = floor((right - GAP) * BELOW)
        self.right:SetStyle({
            layout = "grid",
            columns = wide and { right } or { summary, right - GAP - summary },
            gap = "m",
        })
    end
    if not self.room then
        return
    end
    local h = self.room
    if wide then
        self.summary:SetHeight(h - GAP - self.issues.card:CachedMeasure(right), right)
    else
        self.summary:SetHeight(nil, floor((inner - GAP) * BELOW))
        h = h - self.right:CachedMeasure(inner) - GAP
    end
    if self.view == "text" then
        local lineH = K.TextHeight(" ", "ChatFontNormal", inner) -- the code box's font
        local around = self.code:CachedMeasure(left) - self.codeLines * lineH
        local lines = max(2, (h - around) / max(1, lineH))
        if lines ~= self.codeLines then
            self.codeLines = lines
            self.code:SetLines({ lines, lines })
        end
        return
    end
    h = h - 2 * PAD - self.top:CachedMeasure(left - 2 * PAD) - GAP
    if self.unused then
        h = h - self.notice:CachedMeasure(left - 2 * PAD) - GAP
    end
    h = max(LEAST, floor(h))
    if h ~= self.height then
        self.height = h
        self.list:SetFixedHeight(h)
    end
end

function View:BuildTools(row)
    local m, strings = self.m, self.m.input.strings
    self.pill = AceGUI:Create("HekiliStatus")
    row:AddChild(self.pill)
    local views = AceGUI:Create("HekiliSegmented")
    views:SetList({ { key = "entries", text = strings.entries }, { key = "text", text = strings.text } })
    views:SetCallback("OnValueChanged", function(_, _, view)
        AceGUI:ClearFocus() -- the text counts when its box is left
        self.view = m.typed and "text" or view -- one that does not read stays before the player
        self:Draw()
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
    local left = AceGUI:Create("HekiliKitPage")
    body:AddChild(left)
    left:AddChild(pane)
    self.pane = pane
    self.right = AceGUI:Create("HekiliKitPage")
    body:AddChild(self.right)

    self.tabs = AceGUI:Create("HekiliKitTabs")
    self.tabs:SetCallback("OnTabSelected", function(_, _, i)
        self:Show(self.keys[i])
    end)
    -- the tool for the whole list stands at the tabs' end, away from the entry's own
    self.remove = E.Button({ icon = "common-icon-redx", size = TOOL, tip = strings.remove_action_list }, function()
        self:Leave("DeleteList", strings.deleting_list, m.list)
    end)
    self.top = AceGUI:Create("HekiliKitPage")
    self.top:SetStyle({ layout = "grid", columns = { "fill", 24 }, gap = "xs", align = "start" })
    self.top:AddChild(self.tabs)
    self.top:AddChild(self.remove)
    pane:AddChild(self.top)
    self.notice = AceGUI:Create("HekiliKitNotice")
    pane:AddChild(self.notice)
    local list = AceGUI:Create("HekiliKitList")
    pane:AddChild(list)
    list:SetOptions({
        columns = COLUMNS,
        framed = true,
        handle = strings.select,
        drag = {
            handle = strings.select_drag,
            canDrop = function()
                return true -- any place in its own list
            end,
            beside = function(row)
                return self:OnTab(row and row.key)
            end,
            onDrop = function(row, place)
                if place.list then
                    self:Leave("MoveTo", strings.moving_last, row.key, place.list)
                else
                    self:Edit("Place", row.key, place.where, place.key)
                end
            end,
        },
        height = LEAST,
        detail = function(row)
            return self:Tools(row.key)
        end,
        onSelect = function(id)
            m:Select(id)
            E.Ask(m:Conditions())
            self:Draw(true)
        end,
        onActivate = function(id)
            self:OpenEntry(id)
        end,
    })
    local code = AceGUI:Create("HekiliKitCode")
    self.codeLines = 2
    left:AddChild(code)
    code:SetOptions({
        text = "",
        pack = textPack(input.pack),
        lines = { 2, 2 },
        cell = true, -- no room under it: it ends where the cards beside it do
        tip = input.info,
        onChange = function(text)
            if m.typed then -- it could not be read: Accept is on again with the letter that mends it
                self:Edit("SetText", text)
            end
        end,
        onOpen = function(topic)
            E.Explain(input, self.dlg, topic)
        end,
    })
    code:SetCallback("OnFocusLost", function(_, _, text)
        if self.view == "text" and text ~= (m.typed or m.text) then
            self:Edit("SetText", text)
        end
    end)
    self.list, self.code = list, code

    local ctx = {
        input = input,
        dlg = self.dlg,
        pass = function(pass)
            if self.live.Dark() then
                return nil
            end
            return pass
        end,
        tell = function(id)
            return E.Tell(m:Conditions(), id, self.live.Dark())
        end,
        where = function(issue)
            return self:Where(issue)
        end,
        pick = function(issue)
            self.view = issue.line and "text" or "entries"
            if issue.line then
                self.code:Focus(issue.line)
            elseif issue.index then
                m:ShowList(issue.list)
                m:Select(m.lists[issue.list][issue.index].id)
                E.Ask(m:Conditions())
                self:Draw()
            elseif issue.list then
                self:Show(issue.list)
            end
        end,
        button = function() end, -- a list nobody calls has its button over its entries, where the click leads
        words = {},
    }
    self.summary = E.SummaryView(self.right, ctx)
    self.issues = E.IssuesView(self.right, ctx)
end

function E.EditPriority.Open(input)
    local self = setmetatable({ m = E.PriorityModel.New(input), view = "entries", keys = {}, read = {} }, meta)
    local strings = input.strings
    local function stop()
        if self.live then
            self.live.Stop()
        end
    end
    local dlg = K.Dialog.Open({
        title = input.title,
        subtitle = input.subtitle,
        notice = input.noticeActions and { text = input.notice, actions = input.noticeActions } or input.notice,
        confirm = input.confirm,
        parent = input.parent,
        width = 780, -- with no window to fill
        height = 584,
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
            self.live = E.Live(input, dlg, {
                ask = function()
                    return E.Ask(self.m:Conditions())
                end,
                draw = function()
                    self:Draw(true)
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
