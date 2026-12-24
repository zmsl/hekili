local _, ns = ...
-- UI/Kit/AplEditor/CommonView.lua (L2409 lane E1V, APL editor code design 2.6): the parts the editors' windows share, built
-- from the kit. Each takes what its model says and draws it; it holds no condition and reads none. The words are the caller's.
--   E.Explain( input, dlg, topic )    opens the explanation of a keyword over the window
--   E.Live( input, dlg, o )           what goes on while the window is open: the values now, and read-only
--   E.Ask( model )                    the values now, once; what the caller's `evaluate` raises is told once
--   E.Box( o, back, take )            the box of a typed value, which counts when the player leaves it
--   E.Write( c, value )               a new value into a control, never into a box the player types in
--   E.Mark( c, issues, key )          the places of an option's issues in its code box
--   E.Button( o, act )                a small flat button
--   E.Field( f, ctx )                 a field of an entry as the control of its kind, E.Kind( f, alone )
--   E.Block( tell, pick, numbers )    what something makes now: a green, red or grey block, or a number
--   E.Tell( model, id, dark )         what a block says on hover, from the model alone; E.GroupName( model, id ) names a group
--   E.InWords( model, id )            a row in one line, as the Summary says it
--   E.SummaryView( body, ctx )        the one Summary: a condition's sentences, five lines of them, and its total under them
--   E.IssuesView( body, ctx )         the issues, always the same height, so that one more or less moves nothing (V39)
-- ctx: { input, dlg } and what each names below.

local K, E = ns.UIKit, ns.AplEditor
local AceGUI = LibStub("AceGUI-3.0")
local C_Timer, geterrorhandler, pcall = C_Timer, geterrorhandler, pcall
local pairs, ipairs, next, type, tostring, tonumber, select = pairs, ipairs, next, type, tostring, tonumber, select
local floor, abs, max, min = math.floor, math.abs, math.max, math.min

local EVERY = 0.5 -- seconds between two looks at the values now

local STEP = 12 -- a depth of the Summary
local LINES = 5 -- the Summary's (owner, Revision 7)
local ISSUES = 2 -- the issues in view; the others scroll
local MOST = 50 -- the issues there are lines for: a text pasted by mistake has hundreds

-- One rule of the space up and down for the windows and the Action Lists tab (owner 2026-12-23): `l` from a card's edge and from
-- its heading to what is in it; `m` from block to block and from card to card; `s` from line to line and from a label to its text;
-- rows as the list sets them. helpers/layout_checks.lua (C.spacing) holds them to it.
E.CARD = { columns = 1, gap = "l" } -- a heading and one block; more blocks go into a page (E.BLOCKS)
E.FOLD = { columns = 1, gap = "m", padding = { "xs", "l", "l", "l" } } -- the bar of a card that folds has its own room round the heading
E.BLOCKS, E.LINES = { gap = "m" }, { gap = "s" } -- a page's

--- The explanation of `topic` (Info.lua's window) over `dlg`; nothing without the caller's `info`.
function E.Explain(input, dlg, topic)
    if input.info then
        local words = { back = input.strings.back, see = input.strings.see_also }
        K.Info.Open({ key = topic, info = input.info, parent = dlg, words = words })
    end
end

--- The values now for ConditionModel `model`; whether one is another than before. One that raises is not asked again until the
--- text changes, and the game's own error window has it once.
function E.Ask(model)
    local ok, changed = pcall(model.Evaluate, model)
    if not ok then
        model:Forget()
        geterrorhandler()(changed)
    end
    return changed and true or false
end

--- What goes on in the open window `dlg` of an editor. `o`: ask = fn() -> whether a value moved, asked twice a second when the caller
--- has values at all; draw = fn(), everything as it is now. The dialog's onReadOnly is Changed; the last thing `draw` does is Lock.
--- Returns { Locked() whether no edit may be made; Dark() whether nothing can be said about now: the player fights; Lock() what the
--- draw built goes off too while it is locked; Changed(), which an editor opened over the window follows, so a caller watches the
--- outermost alone (AplInput.Watch); Stop() when the window has closed }.
function E.Live(input, dlg, o)
    local live, dark, ticker = {}, false, nil
    local function open()
        return dlg.status == "open"
    end
    function live.Locked()
        return not open() or dlg.readOnly
    end
    function live.Dark()
        return dlg.readOnly and not input.readOnly or dlg:InCombat()
    end
    function live.Lock()
        dark = live.Dark()
        if dlg.readOnly then
            dlg:Lock()
        end
    end
    function live.Changed()
        for i = #dlg.children, 1, -1 do
            local child = dlg.children[i]
            if child and child.view then -- an editor over this one: as this one is
                child:SetReadOnly(dlg.readOnly, dlg.readOnlyReason)
            elseif child and dlg.readOnly then -- a search or an explanation
                child:Close("read_only")
            end
        end
        o.draw()
    end
    function live.Stop()
        if ticker then
            ticker:Cancel()
            ticker = nil
        end
    end
    ticker = input.evaluate
        and C_Timer.NewTicker(EVERY, function()
            if open() and (o.ask() or dark ~= live.Dark()) then
                o.draw()
            end
        end)
    return live
end

--- A box whose text counts when the player leaves it, by Enter or a click elsewhere; Escape puts the old one back. `o`: the kit
--- Input's options; back: fn() -> what the box said before; take: fn( text ), called with another text than that.
function E.Box(o, back, take)
    local box = AceGUI:Create("HekiliKitInput")
    o.value = back()
    box:SetOptions(o)
    box:SetCallback("OnEnterPressed", function()
        box:ClearFocus()
    end)
    box:SetCallback("OnEscapePressed", function()
        box:SetValue(back())
    end)
    box:SetCallback("OnFocusLost", function(_, _, text)
        if text ~= back() then
            take(text)
        end
    end)
    return box
end

--- Writes `value` into a control that shows another one (nil: no control), but not while the player types in it.
function E.Write(c, value)
    if c and not c.keys and c.value ~= value then
        if c.type == "HekiliKitCode" then
            c:SetText(value)
        else
            c:SetValue(value)
        end
    end
end

--- Colours the places of `issues` that are of the option `key` in the code box `c`, whose text is that option's.
function E.Mark(c, issues, key)
    if c.keys then
        return -- the places are in the text the model has
    end
    local places = {}
    for _, i in ipairs(issues) do
        places[#places + 1] = i.key == key and i.from and i or nil
    end
    c:SetIssues(places)
end

--- A small flat button; `o` as HekiliKitIcon's.
function E.Button(o, act)
    local b = AceGUI:Create("HekiliKitIcon")
    o.boxed, o.hit = true, o.hit or K.Theme.tool.box
    b:SetOptions(o)
    b:SetCallback("OnClick", act)
    return b
end

-- The controls of an entry's fields, by the contract's word for each: fn( f, ctx, now ) -> the widget; now() is what the model has
local function put(ctx, f)
    return function(_, _, value)
        ctx.set(f.key, value)
    end
end

local function hint(f, ctx)
    return f.hint or ctx.input.strings.not_set
end

local function box(f, ctx, now)
    return E.Box({ label = f.text, cell = true, placeholder = hint(f, ctx) }, now, function(text)
        ctx.set(f.key, text)
    end)
end

local function icon(f, ctx, now)
    local find = ctx.input.names.icon
    return E.Box(
        {
            label = f.text,
            cell = true,
            placeholder = hint(f, ctx),
            preview = find and function(text)
                local texture = text ~= "" and find(text) or nil
                return texture, text == "" or texture ~= nil
            end,
        },
        now,
        function(text)
            local _, value = nil, nil
            if find and text ~= "" then
                _, value = find(text)
            end
            ctx.set(f.key, value or text)
        end
    )
end

local function code(f, ctx, now)
    local w = AceGUI:Create("HekiliKitCode")
    w:SetOptions({
        label = f.text,
        text = now(),
        placeholder = hint(f, ctx),
        pack = ctx.input.pack,
        lines = { 1, 1 },
        cell = true,
        tip = ctx.input.info,
        onOpen = ctx.open,
    })
    w:SetCallback("OnEnterPressed", function()
        w:ClearFocus()
    end)
    w:SetCallback("OnEscapePressed", function()
        w:SetText(now())
    end)
    w:SetCallback("OnFocusLost", function(_, _, text)
        if text ~= now() then
            ctx.set(f.key, text)
        end
    end)
    return w
end

local FIELDS = {
    input = box,
    icon = icon,
    cond = code,
    expr = code,
    -- a toggle that holds a condition: to read
    raw = function(f, ctx, now)
        local w = code(f, ctx, now)
        w:SetReadOnly(true)
        return w
    end,
    toggle = function(f, ctx)
        local w = AceGUI:Create("HekiliKitToggle")
        w:SetCallback("OnValueChanged", put(ctx, f))
        return w
    end,
    slider = function(f, ctx)
        local w = AceGUI:Create("HekiliKitSlider")
        w:SetSliderValues(0, 99, 1) -- shortcut: Focus Tier's, the only slider; with a second one the contract's row must say it
        w:SetLabel(f.text)
        w:SetBare(true)
        w:SetCallback("OnValueChanged", put(ctx, f))
        return w
    end,
    choice = function(f, ctx)
        local w = AceGUI:Create("HekiliKitChoice")
        local texts, order = {}, {}
        for i, o in ipairs(f.choices) do
            texts[o.key], order[i] = o.text, o.key
        end
        w:SetList(texts, order)
        w:SetBare(true)
        w:SetFlat(true)
        w:SetLabel(f.text)
        w:SetCallback("OnValueChanged", put(ctx, f))
        return w
    end,
    select = function(f, ctx)
        local input, w = ctx.input, AceGUI:Create("HekiliKitSelect")
        local strings = input.strings
        w:SetOptions({
            label = f.text,
            getGroups = function()
                return input.names.groups(f.pick)
            end,
            itemSort = "label",
            get = function(key)
                if key == "" then -- nothing yet: it says what goes in, as an empty box does
                    return { key = "", text = K.ColorCode("dim") .. hint(f, ctx) .. "|r" }
                end
                return input.names.get(f.pick, key)
            end,
            unknown = strings.unknown,
            noSearch = strings.no_search,
            search = { title = f.text, placeholder = strings.search, parent = ctx.dlg, words = ctx.words },
            onChange = function(key)
                ctx.set(f.key, key)
            end,
        })
        w:SetFlat(true)
        return w
    end,
}

--- The control for the field `f`: the contract's word, or "raw"; `alone`: its row says it is on, so a toggle that is has none.
function E.Kind(f, alone)
    if f.raw then
        return "raw"
    end
    return not (alone and f.control == "toggle" and f.value) and f.control or nil
end

--- A field of EntryModel as the control of its kind, for a list's cell: { w = the widget, Set( f ) what it says now }.
--- ctx: input, dlg, words (a search's), open( topic ), set( key, value ), the player's edit.
function E.Field(f, ctx)
    local now = f
    local field = {
        Set = function(self, new)
            now = new
            local w, value = self.w, new.raw or new.value
            if value == nil or type(value) == "boolean" then
                w:SetValue(value)
            else
                E.Write(w, value)
            end
            if w.SetIssues then
                E.Mark(w, new.issues, new.key)
            end
        end,
    }
    field.w = FIELDS[E.Kind(f)](f, ctx, function()
        return now.raw or now.value
    end)
    return field
end

local TONES = { code = "gold", name = "link", implied = "dim" } -- l10n: verbatim

-- What something makes now, the one place that shows it: a small block, green (true), red (false) or grey (nobody knows), with
-- a mark in it, so that it does not rest on its colour alone.
local STATES = {
    yes = { icon = "common-icon-checkmark", fill = "good" },
    no = { icon = "common-icon-redx", fill = "bad" },
    unknown = { text = "?", fill = "unknown" },
}
for _, o in pairs(STATES) do
    o.size, o.hit = 10, 16
end

E.NUMBER = 56 -- the width of a place that shows a number (12345.6) or a block

--- What `entry` does, in the words of the model `m` (Edit Entry's or Edit Priority's): the text, the icon, and the option its
--- text names (nil: none), which its line need not repeat.
function E.Does(m, entry)
    local kind = m.Apl.TypeOf(entry)
    local function ability(key)
        local item = m.names.get("ability", key)
        local own = key and K.ColorSpans(key, {}, nil, { escape = true }) or m.input.strings.no_ability
        return item and item.text or K.ColorCode("dim") .. own .. "|r", item and item.icon
    end
    if kind == "use" then
        return ability(entry.action)
    elseif entry.steps then -- a sequence: what it uses, in turn
        local names = {}
        for i, step in ipairs(entry.steps) do
            local text, icon = ability(step.action)
            names[i] = (icon and "|T" .. icon .. ":16|t " or "") .. K.ColorCode("text") .. text .. "|r"
        end
        return table.concat(names, ", ")
    end
    local words = m.Apl.Docs.TYPE[kind].label
    if entry.action == "restart_sequence" then
        words = m.input.strings.restart_sequence
    elseif kind == "other" and entry.window_name then
        words = m.Apl.Docs.NS.window.label
    end
    local name = entry.list_name or entry.var_name or entry.window_name or entry.buff_name or entry.potion
    return name and words .. ": " .. K.ColorCode("text") .. K.ColorSpans(name, {}, nil, { escape = true }) .. "|r"
        or words,
        nil,
        name
end

--- What the entry of Edit Entry's model `m` does, for a title: its ability, a line only read here in full, else its type's name.
function E.About(m)
    local item = m.type == "use" and m:Field("action").item
    if item then
        return (item.icon and "|T" .. item.icon .. ":16|t " or "") .. item.text
    end
    if m.readOnly then
        return (m.entry.steps and m.input.strings.sequence .. ": " or "") .. E.Does(m, m.entry)
    end
    return m.Docs.TYPE[m.type].label
end

--- A block: { w = its widget, cell = what to place, Set( block, pass, number ) } with pass true, false or nil. `tell`: fn() -> its
--- tooltip's entry, asked when the pointer comes and while it stays; `pick`: fn(), a click on it, or nil. `numbers`: a number may
--- stand in its place (E.NUMBER wide, at the right end), with the same tooltip.
function E.Block(tell, pick, numbers)
    local w = AceGUI:Create("HekiliKitIcon")
    w:SetCallback("OnClick", pick)
    K.Tip(w, tell)
    local cell, text = w, nil
    if numbers then
        cell, text = AceGUI:Create("HekiliKitRow"), AceGUI:Create("HekiliKitText")
        cell:SetStyle({ wrap = false, justify = "end" })
        text:SetTip(tell)
        cell:AddChild(text)
        cell:AddChild(w)
        K.SetHidden(text, true)
    end
    return {
        w = w,
        cell = cell,
        number = text,
        Set = function(self, pass, number)
            local state = pass == true and "yes" or pass == false and "no" or "unknown"
            if self.state ~= state then
                self.state = state
                w:Draw(STATES[state])
                w:Box(true, false, nil, STATES[state].fill)
            end
            if text and self.shown ~= number then
                self.shown = number
                text:SetText(number and E.ValueText(nil, number) or "")
                K.SetHidden(text, not number)
                K.SetHidden(w, number ~= nil)
            end
            K.RefreshTip(w.frame)
            if text then
                K.RefreshTip(text.frame)
            end
        end,
    }
end

--- A value in a tooltip's sentence or as the Result: 4.2, Yes, or a word as it is.
function E.ValueText(strings, value)
    if type(value) == "boolean" then
        return value and strings.yes or strings.no
    elseif type(value) == "number" then
        return tostring(floor(value * 10 + 0.5) / 10)
    end
    return value
end

-- What a condition's blocks say -----------------------------------------------------------------------------------------------

local function plain(s) -- as it is written, a "|" in it no code
    return K.ColorSpans(s, {}, nil, { escape = true })
end

--- What a group of ConditionModel `m` is called: by number from top to bottom; the outermost is the condition itself.
function E.GroupName(m, id)
    local strings, n = m.input.strings, 0
    for _, row in ipairs(m:Rows()) do
        if row.id == id then
            return n == 0 and strings.whole or strings.group:format(n)
        end
        n = n + (row.kind == "group" and 1 or 0)
    end
end

--- The row `id` in one line of the Summary's words: a check's sentence; a group's name and the first sentence in it.
function E.InWords(m, id)
    local rows = m:Summary()
    for i, row in ipairs(rows) do
        if row.id == id and not row.group then
            return plain(row.text)
        elseif row.id == id then
            local first, depth = i + 1, row.depth
            while rows[first].group do
                first = first + 1
            end
            local more = rows[first + 1] and rows[first + 1].depth > depth
            return E.GroupName(m, id) .. ": " .. plain(rows[first].text) .. (more and ", ..." or "")
        end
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

-- a sentence that may end in an abbreviated unit with a stop of its own ("5 Sek."): one stop is enough
local function sentence(format, ...)
    local s = format:format(...)
    return s:sub(-2) == ".." and s:sub(1, -2) or s
end

-- "Your Rage: 42. It must be more than 30."
local function tellCheck(m, row)
    local strings = m.input.strings
    if row.now == nil or not row.op then
        return nil
    end
    local property
    for _, p in ipairs(m:Properties(row.id)) do
        property = p.key == row.property and p or property
    end
    local unit = property and property.type == "seconds" and " " .. strings.seconds or ""
    local name = row.item and row.item.text or row.name and plain(row.name)
    local is, said = strings.value_is, property and property.text
    if row.category == "resource" and row.property == "current" then
        is, said = strings.yours_is, name
    elseif name and said then
        said = name .. ": " .. said
    end
    said = sentence(is, said or name or plain(row.key), E.ValueText(strings, row.now) .. unit)
    local wanted = row.choice and row.choice.text or tonumber(row.value) and row.value .. unit or plain(row.value)
    return MUST[row.op] and said .. " " .. sentence(strings[MUST[row.op]], wanted) or said
end

-- which of its checks decide a group
local function tellGroup(m, row)
    local strings = m.input.strings
    local inner = row.pass -- without its Not
    if row.negated and inner ~= nil then
        inner = not inner
    end
    if inner ~= nil and inner ~= row.any then
        return inner and strings.all_yes or strings.none_yes
    end
    local told, lines =
        {}, { inner == nil and strings.these_unknown or inner and strings.these_yes or strings.these_no }
    for _, s in ipairs(m:Summary()) do
        told[s.id] = s.text
    end
    local deciding = {}
    if inner == nil then
        deciding = m:Unknown(row.id)
    else
        for _, item in ipairs(m:Find(row.id).items) do
            local r = m:Row(item.id)
            deciding[#deciding + 1] = r.pass == inner and r or nil
        end
    end
    for i = 1, min(#deciding, MANY) do
        local r = deciding[i]
        lines[i + 1] = r.kind == "group" and E.GroupName(m, r.id) or told[r.id] or plain(r.expr)
    end
    return table.concat(lines, "\n")
end

-- the block of the Target Condition's own line, and the total of it and the Conditions (E.Conditions)
local function tellBoth(m, id, dark)
    local strings = m.input.strings
    if id then
        local entry = E.Tell(m.target, nil, dark)
        if m.swaps then
            entry.text = (entry.text and entry.text .. "\n" or "") .. strings.other_enemy
        end
        return entry
    end
    local pass
    if not dark then
        pass = select(2, m:Total())
    end
    local why = pass == nil and strings.these_unknown or pass and strings.these_yes or strings.these_no
    local lines, broken = { why }, false
    for _, part in ipairs(m.parts) do
        local value = select(2, part.model:Total())
        broken = broken or not part.model.tree
        lines[#lines + 1] = value == pass and part.text or nil
    end
    local title = pass == nil and strings.unknown_result:format(broken and strings.text_error or strings.no_value)
        or pass and strings.whole_yes
        or strings.whole_no
    return {
        title = K.ColorCode(pass == nil and "dim" or pass and "good" or "bad") .. title .. "|r",
        text = not dark and table.concat(lines, "\n") or nil,
    }
end

--- The tooltip's entry of the block of the row `id` (nil: the Result's) of ConditionModel `m`, in either view: whether it is
--- true, or why nobody knows, and what that comes from. `dark` (Live's Dark): nothing can be said about now.
function E.Tell(m, id, dark)
    if m.parts and (not id or id == "target") then
        return tellBoth(m, id, dark)
    elseif m.parts then
        local of = m.at[id]
        return E.Tell(of and m.target or m.own, of or id, dark)
    end
    local strings = m.input.strings
    local row = id and m:Row(id) or m:Rows()[1]
    local pass
    if row and not dark then
        pass = row.pass
    end
    if pass == nil then
        local drafts = m.view == "checks" and m.drafts or {} -- the text has none
        local draft = row and (drafts[row.id] or row.kind == "group" and next(drafts) ~= nil)
        local why = not m.tree and strings.text_error or draft and strings.check_error or strings.no_value
        return {
            title = K.ColorCode("dim") .. strings.unknown_result:format(why) .. "|r",
            -- in combat the window is off: the tooltip says so itself
            text = row and row.kind == "group" and not draft and not dark and tellGroup(m, row) or nil,
        }
    end
    local what = (row.depth == 0 and "whole" or row.kind) .. (pass and "_yes" or "_no")
    local text = (row.kind == "group" and tellGroup or tellCheck)(m, row)
    if row.negated then
        text = (text and text .. "\n" or "") .. strings.not_on
    end
    return { title = K.ColorCode(pass and "good" or "bad") .. strings[what] .. "|r", text = text }
end

--- Draw( rows, label, value ): rows as the model's Summary gives them, the total's label and what it makes now.
function E.SummaryView(body, ctx)
    local input = ctx.input
    local strings = input.strings
    local card = AceGUI:Create("HekiliKitCard")
    card:SetStyle(E.CARD)
    card:SetTitle(strings.summary)
    local room = LINES * STATES.yes.hit + (LINES - 1) * K.Space(E.LINES.gap) -- each as high as its block
    local least = room / K.TextHeight("0", "GameFontHighlight", 100)
    local most = least
    card:SetMaxLines(most, true) -- always all of it: nothing beside it moves
    body:AddChild(card)
    local sheet = AceGUI:Create("HekiliKitPage")
    sheet:SetStyle(E.LINES)
    card:AddChild(sheet)
    local foot = AceGUI:Create("HekiliKitRow")
    foot:SetStyle({ wrap = false, align = "center", gap = "m" })
    local total = AceGUI:Create("HekiliKitText")
    total:SetStyle({ grow = 1 })
    total:SetColor("dim")
    total:SetTip(ctx.tell) -- a number stands there itself
    foot:AddChild(total)
    local result = E.Block(ctx.tell)
    foot:AddChild(result.w)
    card:SetFooter(foot)
    local tip = input.info
    local function open(topic)
        E.Explain(input, ctx.dlg, topic)
    end
    local lines = {} -- { row, text, now } each, kept for the next draw

    local function newLine()
        local row = AceGUI:Create("HekiliKitPage")
        local l = { row = row, said = AceGUI:Create("HekiliKitText") }
        row:AddChild(l.said)
        l.block = E.Block(function()
            return ctx.tell(l.id)
        end, nil, ctx.numbers)
        row:AddChild(l.block.cell)
        sheet:AddChild(row)
        return l
    end
    return {
        card = card,
        lines = lines,
        result = result,
        total = total,
        --- The card's height in a column of `width`; nil: its five lines'. Never less than those.
        SetHeight = function(_, height, width)
            local n, h = least, card:CachedMeasure(width)
            if height and card.lineH then
                n = max(n, (height - h + card.bodyShown) / card.lineH)
            end
            if abs(n - most) * (card.lineH or 1) > 0.5 then
                most = n
                card:SetMaxLines(n, true)
            end
        end,
        Draw = function(_, rows, label, value)
            for i = 1, max(#rows, #lines) do
                local l = lines[i] or newLine()
                lines[i] = l
                K.SetHidden(l.row, i > #rows)
                local row = rows[i]
                if row and l.of ~= row then -- the model gives the same rows until a sentence is another
                    l.of = row
                    local s, spans = row.text, row.spans
                    if row.implied then
                        spans = {}
                        for k, span in ipairs(row.spans or {}) do
                            spans[k] = span
                        end
                        spans[#spans + 1] = { from = #s + 1, to = #s + #strings.implied_group + 3, kind = "implied" }
                        s = s .. " (" .. strings.implied_group .. ")"
                    end
                    if l.depth ~= row.depth then
                        l.depth = row.depth
                        l.row:SetStyle({
                            layout = "grid",
                            columns = { "fill", ctx.numbers and E.NUMBER or STATES.yes.hit },
                            align = "start",
                            gap = "m",
                            padding = { 0, 0, 0, row.depth * STEP },
                        })
                    end
                    l.said:SetOptions({
                        text = s,
                        spans = spans,
                        colors = TONES,
                        tip = tip,
                        onOpen = tip and open,
                        anywhere = true,
                    })
                    l.id = row.id
                end
                if row then
                    l.block:Set(ctx.pass(row.pass), ctx.pass(row.number))
                end
            end
            local number = type(value) == "number" and ctx.pass(true) -- the field wants one: it is shown itself
            local line = number and label .. "  " .. K.ColorCode("text") .. E.ValueText(strings, value) .. "|r" or label
            total:SetText(line)
            K.SetHidden(result.w, number and true or false)
            if not number then
                result:Set(ctx.pass(value))
            end
        end,
    }
end

--- Draw( issues, notes ): the contract's issues, each on a line of its own with its button, after the `notes` (texts, or nil), which
--- are no fault. A line stays what it is, its button too, as long as its issue is there: a click may be on its way to it.
--- ctx.pick( issue ) picks what an issue is about; ctx.fix( issue ) is its button. The word on it is "Fix" where the issue has a
--- fix, or what ctx.button( issue ) says (nil: no button; ctx.words, all it may say, for the room); ctx.where( issue ), or nil: a
--- text before the line, for a window whose issues are not all of one condition.
function E.IssuesView(body, ctx)
    local input = ctx.input
    local strings, say = input.strings, input.contract.Docs.IssueText
    local card = AceGUI:Create("HekiliKitCard")
    card:SetStyle(E.CARD)
    card:SetTitle(strings.issues)
    body:AddChild(card)
    local list = AceGUI:Create("HekiliKitList")
    card:AddChild(list)
    local width = 0
    for _, word in ipairs(ctx.words or { strings.fix }) do
        width = max(width, K.TextWidth(word, "GameFontNormal") + 40) -- the stock button's own ends
    end
    local found, shown = {}, {} -- by key: the issue now, and the list's row
    local order = "" -- the rows there are, each with its button's word
    list:SetOptions({
        height = ISSUES * K.Theme.size.control,
        empty = K.ColorCode("good") .. strings.no_issues .. "|r",
        columns = {
            { key = "marker", width = 14 },
            { key = "text", width = "fill" },
            { key = "fix", width = width, align = "end" },
        },
        onSelect = function(key)
            list:SetSelected(nil) -- it leads somewhere, each time
            if found[key] then
                ctx.pick(found[key])
            end
        end,
    })
    local function button(key, word)
        local b = AceGUI:Create("HekiliKitButton")
        b:SetText(word)
        b:SetCallback("OnClick", function()
            ctx.fix(found[key])
        end)
        return b
    end
    return {
        card = card,
        list = list,
        Draw = function(_, issues, notes)
            local rows, was, keys, seen, moved = {}, shown, {}, {}, false
            found, shown = {}, {}
            local function put(key, text, marker, word)
                local id = key .. "\n" .. (word or "")
                local row = was[key]
                if not row or row.id ~= id then
                    row = { key = key, id = id, cells = { fix = word and button(key, word) or nil } }
                    row.cells.text = AceGUI:Create("HekiliKitText") -- it wraps: a cell's own text is cut
                end
                text = K.ColorSpans(text, {}, nil, { escape = true })
                if row.text ~= text then
                    row.cells.text:SetText(text)
                end
                moved = moved or row.text ~= text or row.marker ~= marker
                row.text, row.marker = text, marker
                rows[#rows + 1], keys[#keys + 1], shown[key] = row, id, row
            end
            for i, note in ipairs(notes or {}) do
                put("note " .. i, note, "warning")
            end
            local listed = issues
            if #issues > MOST then -- the errors first: they are what keeps Accept off
                listed = {}
                for _, errors in ipairs({ true, false }) do
                    for _, issue in ipairs(issues) do
                        if #listed < MOST and (issue.severity == "error") == errors then
                            listed[#listed + 1] = issue
                        end
                    end
                end
            end
            for _, issue in ipairs(listed) do
                local what = issue.code .. " " .. tostring(issue.id)
                seen[what] = (seen[what] or 0) + 1
                local key = what .. " " .. seen[what]
                found[key] = issue
                local word
                if ctx.button then
                    word = ctx.button(issue)
                else
                    word = issue.fix and strings.fix
                end
                put(key, (ctx.where and ctx.where(issue) or "") .. say(issue), issue.severity, word or nil)
            end
            if #issues > MOST then
                put("more", strings.more_issues:format(#issues - MOST), "warning")
            end
            local new = table.concat(keys, "\n\n")
            if moved or new ~= order then
                order = new
                list:SetRows(rows)
            end
        end,
    }
end
