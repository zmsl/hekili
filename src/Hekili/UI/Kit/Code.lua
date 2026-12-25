local _, ns = ...
-- UI/Kit/Code.lua (APL editor plan, lane K2): the kit's code box: a form row whose box holds one line of code or many. It
-- knows no language: a pack = { tokenize = function(text) -> spans (K.ColorSpans'), colors = { [kind] = theme token } }
-- does. The colouring itself (codes off, caret kept, colours on again after a pause in the typing) is the old editor's
-- library, ns.lib.Format, handed this box's formatter. No player string of its own.
-- Text comes in and goes out plain: the client writes a | in a text box as ||, and that stays in here.
-- Escape leaves the box and keeps what was typed, as the Input does; the slider's number box is the one that puts the old
-- value back (L2466): its text is not taken before the player leaves it, a text box's is with each key.
-- Results: `value` (the plain text, read only for the caller, until the release), GetSpans(), OnValueChanged(text) for each
-- change the player makes, OnEnterPressed(text) in a box of one line, OnTabPressed(text).

local K = ns.UIKit
local AceGUI = LibStub("AceGUI-3.0")
local CreateFrame = ns.Facade.CreateFrame
local Format = ns.lib.Format
local Parts = K.Parts
local at, tint, fontString = Parts.at, Parts.tint, Parts.fontString

local GetTime = ns.Facade.GetTime
local ipairs, pairs, max, min = ipairs, pairs, math.max, math.min

local FONT = "ChatFontNormal" -- the old editor's
local INSET, PAD = 8, 6 -- the text's inset from the box's sides, and from its top and bottom
local BAR = 24 -- a box of many lines keeps this for the game's scroll bar
local PAUSE = 0.2 -- the library colours a typed text this long after the last key (Formatting.lua, UPDATE_INTERVAL)
local MARK = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew"
local ERROR, WARNING = {}, {} -- the kinds of a marked stretch: no pack has them

local function escape(text)
    return (text:gsub("|", "||"))
end

local function plain(code)
    return (code:gsub("||", "|"))
end

-- The text's spans, and the same with the issues over them ---------------------------------------------------------------

local function spansOf(self)
    if self.spannedText ~= self.value then
        self.spannedText = self.value
        self.tokens = self.pack and self.pack.tokenize(self.value) or {}
    end
    return self.tokens
end

-- the spans to draw: an issue's bytes in its own colour, a marked name still a zone
local function painted(self)
    local spans, text = spansOf(self), self.value
    if not self.issues then
        return spans
    end
    local mark = {}
    for _, i in ipairs(self.issues) do
        for b = max(1, i.from), min(#text, i.to) do
            mark[b] = i.severity == "warning" and mark[b] ~= ERROR and WARNING or ERROR
        end
    end
    local out = {}
    local function cut(from, to, span)
        while from <= to do
            local last = from
            while last < to and mark[last + 1] == mark[from] do
                last = last + 1
            end
            local kind = mark[from] or span and span.kind
            if kind ~= nil then
                out[#out + 1] = { from = from, to = last, kind = kind, key = span and span.key }
            end
            from = last + 1
        end
    end
    local pos = 1
    for _, s in ipairs(spans) do
        if s.from >= pos and s.to >= s.from and s.to <= #text then -- the ones K.ColorSpans draws
            cut(pos, s.from - 1)
            cut(s.from, s.to, s)
            pos = s.to + 1
        end
    end
    cut(pos, #text)
    return out
end

local function draw(self)
    self.placeFs:SetShown(self.value == "")
    if self.readOnly then
        K.LeaveZone(self) -- the words under the pointer may go
        self.spans = painted(self)
        self.fs:SetText(
            (K.ColorSpans(self.value, self.spans, self.palette, { escape = true, links = not self.disabled }))
        )
    else
        self.spans = nil -- no zones
        Format.Enable(self.edit, nil, nil, true, self.format) -- its way to colour an unchanged text again
    end
end

local function paintEdge(self)
    if self.boxH then -- once it is laid out; one that is off is dimmed whole, and what is wrong is marked in the text
        K.DrawBorder(self.edges, self.fieldW, self.boxH, K.BorderColor(self.readOnly, nil, self.keys))
    end
end

-- What the player may do in the box, and how it looks for it: typing; read only, the names of its text; off, nothing
local function follow(self)
    local readOnly, off, look = self.readOnly, self.disabled, K.Theme.look
    self.edit:SetShown(not readOnly)
    self.fs:SetShown(readOnly)
    self.edit:SetEnabled(not off)
    self.edit:EnableMouse(not off)
    self.sheet:EnableMouse(readOnly and not off) -- else the box, or the row under it when it is off, takes the pointer
    self.box:SetAlpha(off and look.off.alpha or 1)
    self.fill:SetAlpha(readOnly and not self.filled and look.readOnly.alpha or 1)
    self:ShowFade()
    paintEdge(self)
end

-- What follows the text --------------------------------------------------------------------------------------------------

local function many(self)
    return self.lines[2] > 1
end

local function gutter(self)
    return many(self) and not self.readOnly and K.Theme.size.issue + K.Space("s") or 0
end

local function textWidth(self, width)
    return max(1, width - 2 * INSET - gutter(self) - (many(self) and BAR or 0))
end

local function forget(self)
    self.known, self.knownN, self.knownW, self.knownFont, self.knownSize, self.knownPx = {}, 0, nil, nil, nil, nil
end

-- the height and the number of the text's lines: an empty one counts too, the last as well. Measuring is what costs, on
-- every key, so each line's height is kept (`known`, by its text) while the width, the font and the pixels stay
local function textHeight(self, text, width)
    local font, size = self.edit:GetFont()
    if width ~= self.knownW or font ~= self.knownFont or size ~= self.knownSize or K.px ~= self.knownPx then
        forget(self)
        self.knownW, self.knownFont, self.knownSize, self.knownPx = width, font, size, K.px
    end
    local h, n = 0, 0
    for line in (text .. "\n"):gmatch("(.-)\n") do
        local lineH = self.known[line]
        if not lineH then
            lineH = K.TextHeight(line == "" and " " or escape(line), FONT, width, true)
            self.known[line], self.knownN = lineH, self.knownN + 1
        end
        h, n = h + lineH, n + 1
    end
    return h, n
end

-- the text's own height, and the box's at field width `width`: as high as the text, between its lines
local function heights(self, width)
    if not many(self) then
        local h = self.cell and K.Metrics.ROW_H or K.Theme.size.control -- in a cell as high as the controls beside it
        return h - 2 * PAD, h
    end
    local w = textWidth(self, width)
    local line = textHeight(self, "A", w)
    local h, n = textHeight(self, self.value, w)
    if self.knownN > 2 * n + 50 then -- mostly lines that were typed over
        forget(self)
    end
    return max(h, line), max(self.lines[1] * line, min(self.lines[2] * line, h)) + 2 * PAD
end

-- a sign beside the line each issue starts in
local function placeMarks(self)
    local n, size = 0, K.Theme.size.issue
    if self.issues and many(self) and self.fieldW then
        for _, i in ipairs(self.issues) do
            local start = self.value:sub(1, max(0, min(i.from, #self.value + 1) - 1)):match("^(.*)\n") -- the lines before
            n = n + 1
            local m = self.marks[n]
            if not m then
                m = self.sheet:CreateTexture(nil, "ARTWORK")
                m:SetSize(size, size)
                m:SetTexture(MARK)
                self.marks[n] = m
            end
            at(m, self.sheet, 0, start and textHeight(self, start, textWidth(self, self.fieldW)) or 0)
            m:SetDesaturated(i.severity == "warning")
            m:Show()
        end
    end
    for i = n + 1, #self.marks do
        self.marks[i]:Hide()
    end
end

-- the text changed: the row is laid out again when its box has another height now
local function followText(self)
    if self.fieldW then
        local text, h = heights(self, self.fieldW)
        if h ~= self.boxH then
            K.RequestLayout(self)
        elseif many(self) then
            self:PlaceSheet(text)
        end
    end
end

-- the caret hint: the entry of the span the caret stands on or right behind
local function caretHint(self)
    if not self.hint then
        return
    end
    local entry
    if self.tip and not self.readOnly then
        local caret = #plain(escape(self.value):sub(1, self.edit:GetCursorPosition()))
        for _, s in ipairs(spansOf(self)) do
            if s.key ~= nil and caret >= s.from - 1 and caret <= s.to then
                entry = self.tip(s.key)
                break
            end
        end
    end
    self.hintFs:SetText(entry and (K.Resolve(K.InfoHint(entry), self)) or "")
end

-- The control ------------------------------------------------------------------------------------------------------------

local OPTIONS = { -- SetOptions' keys, each with its setter
    { "label", "SetLabel" },
    { "help", "SetTooltip" },
    { "lines", "SetLines" },
    { "pack", "SetPack" },
    { "tip", "SetTip" },
    { "onOpen", "SetOnOpen" },
    { "hint", "SetHint" },
    { "filled", "SetFilled" },
    { "ground", "SetGround" },
    { "readOnly", "SetReadOnly" },
    { "cell", "SetCell" },
    { "placeholder", "SetPlaceholder" },
    { "actions", "SetActions" },
    { "text", "SetText" },
    { "disabled", "SetDisabled", "reason" },
}

Parts.register("HekiliKitCode", function()
    local w = K.NewField("HekiliKitCode", {
        OnAcquire = function(self)
            self:KitAcquire()
            self:FieldAcquire()
            self.form, self.cell = true, nil
            self.value, self.fieldW, self.boxH, self.keys, self.cut, self.above = "", nil, nil, false, 0, 0
            self:SetLines()
            self:SetPack()
            self:SetHint(false)
            self:SetPlaceholder()
            self:SetFilled(false)
            self:SetGround()
            self:SetReadOnly(false)
            self:SetText("")
        end,
        OnRelease = function(self)
            self:ClearFocus()
            if AceGUI.FocusedWidget == self then
                AceGUI:ClearFocus()
            end
            K.LeaveZone(self)
            self:KitRelease()
            self.pack, self.palette, self.tip, self.onOpen, self.actions = nil, nil, nil, nil, nil
            self.spans, self.tokens, self.spannedText, self.issues = nil, nil, nil, nil
            placeMarks(self)
            forget(self)
            self.value, self.held, self.late = nil, nil, nil
            self.edit:SetText("")
        end,
        --- Everything in one table, each time (what is left out goes back to nothing, the text too; one thing alone has its own
        --- setter): label, help (its tooltip), placeholder, text, lines = { min, max } (default one line), pack, readOnly, filled, ground,
        --- tip = function(key) -> entry (an info entry: Info.lua), onOpen = function(key), hint (true: a line under the box
        --- says what the caret stands on), actions (Field:SetActions'), disabled, reason, onChange = function(text).
        --- OnFocusLost(text) tells that the player left the box.
        SetOptions = function(self, o)
            for _, opt in ipairs(OPTIONS) do
                self[opt[2]](self, o[opt[1]], o[opt[3]])
            end
            Parts.listen(self, "OnValueChanged", o.onChange)
        end,
        --- The text, from the caller: no callback. The issues go: their places were the old text's.
        SetText = function(self, text)
            self.value, self.issues = text or "", nil
            self.held = nil -- this SetText's own event is no change of the player's
            self.edit:SetText(escape(self.value))
            self.held = plain(self.edit:GetText()) -- the client's form of it, should it change one: `value` stays the caller's
            draw(self)
            self.edit:SetCursorPosition(0)
            self.scroll:SetVerticalScroll(0)
            self.above = 0
            placeMarks(self)
            caretHint(self)
            followText(self)
        end,
        --- The box is as high as its text, between `lines[1]` and `lines[2]`, then it scrolls.
        SetLines = function(self, lines)
            self.lines = { lines and lines[1] or 1, lines and max(lines[1], lines[2]) or 1 }
            self.edit:SetMultiLine(many(self))
            -- with a handler of its own a box takes no line break
            self.edit:SetScript("OnEnterPressed", not many(self) and self.enter or nil)
            placeMarks(self)
            K.RequestLayout(self)
        end,
        --- What an empty box says.
        SetPlaceholder = function(self, text)
            self.placeFs:SetText(text or "")
        end,
        SetPack = function(self, pack)
            self.pack, self.spannedText = pack, nil
            local palette = { [ERROR] = "bad", [WARNING] = "advanced" }
            for kind, token in pairs(pack and pack.colors or {}) do
                palette[kind] = token
            end
            self.palette = palette
            draw(self)
        end,
        SetTip = function(self, fn)
            self.tip = fn
            caretHint(self)
        end,
        SetOnOpen = function(self, fn)
            self.onOpen = fn
        end,
        SetHint = function(self, on)
            self.hint = on and true or false
            self.hintFs:SetText("")
            self.hintFs:SetShown(self.hint)
            caretHint(self)
            K.RequestLayout(self)
        end,
        --- The box is as dark to read as to type in: a text that stands alone.
        SetFilled = function(self, on)
            self.filled = on
            follow(self)
        end,
        --- What a text to read stands on, a colour token ("card", "box" in a list's row; nil: the sheet): one that is cut fades into it.
        SetGround = function(self, token)
            self.ground = token or "bg"
            K.RequestLayout(self)
        end,
        --- No typing: the text with its names answering the pointer (`tip`, `onOpen`).
        SetReadOnly = function(self, on)
            self.readOnly = on and true or false
            K.LeaveZone(self)
            follow(self)
            draw(self)
            caretHint(self)
        end,
        --- Marks stretches of the text as it is now: { { from, to, severity = "error" | "warning" } }, or nil. Each is drawn in
        --- its colour; a box of many lines shows a sign beside its first line. They go with the next change of the text.
        --- Colour does not show on a space, nor on a place past the end, and a box of one line has no sign: the caller always
        --- says the issue in the issue slot too (Field:SetIssue).
        SetIssues = function(self, list)
            local had = self.issues
            self.issues = list and list[1] and list or nil
            -- right after a key the library colours the text itself, once the player pauses: not under his fingers
            if (had or self.issues) and not (self.typedAt and GetTime() - self.typedAt < PAUSE) then
                draw(self)
            end
            placeMarks(self)
        end,
        --- The pack's spans of the text (a copy).
        GetSpans = function(self)
            local out = {}
            for i, s in ipairs(spansOf(self)) do
                out[i] = { from = s.from, to = s.to, kind = s.kind, key = s.key }
            end
            return out
        end,
        --- Puts the caret in the box; `line`: at that line's beginning.
        Focus = function(self, line)
            if not (self.readOnly or self.disabled) then
                self.edit:SetFocus()
                local text, at = self.edit:GetText(), 0
                for _ = 2, line or 0 do
                    at = text:find("\n", at + 1, true) or at
                end
                if line then
                    self.edit:SetCursorPosition(at)
                end
            end
        end,
        ClearFocus = function(self) -- AceGUI:SetFocus / ClearFocus, as the stock boxes have
            self.edit:ClearFocus()
        end,
        LeafDisabled = function(self, disabled)
            follow(self)
            if self.readOnly then
                draw(self)
            end
            if disabled then
                self.edit:ClearFocus()
            end
        end,
        SetForm = function() end, -- it always is a form row
        -- a late name in the hint or the label
        OnTokenData = function(self)
            self:RefreshLabel()
            caretHint(self)
            K.RequestLayout(self)
        end,
        FormHeight = function(self, width)
            local _, field = self:FormColumns(width)
            local _, h = heights(self, self:FieldWidth(field))
            return self.cell and h or h + (self.hint and 2 or 1) * K.Theme.size.issue
        end,
        --- The box alone, for a list's column or a text to read: no issue slot, no name.
        SetCell = function(self, on)
            self.cell = on and true or nil
            self:SetBare(on)
        end,
        FieldWidth = function(self, field) -- as FormArrange gives it to LeafPlace
            return max(1, field.w + (self:Bare() and field.x - self:EdgeOffset() or 0))
        end,
        LeafPlace = function(self, x, width)
            self.fieldW = width
            local text, h = heights(self, width)
            self.boxH = h
            at(self.box, self.frame, x, 0)
            self.box:SetSize(width, h)
            follow(self)
            at(self.scroll, self.box, INSET, many(self) and PAD or 0)
            local bar = many(self) and BAR or 0
            self.scroll:SetSize(max(1, width - 2 * INSET - bar), many(self) and h - 2 * PAD or h)
            at(self.hintFs, self.frame, x, h + 1)
            self.hintFs:SetWidth(width)
            self:PlaceSheet(text)
        end,
        -- a text to read that goes on below its box says so
        ShowFade = function(self)
            self.fade:SetShown(self.readOnly and self.above < self.cut - 0.5)
        end,
        -- the text's size in its scroll frame
        PlaceSheet = function(self, text)
            local left, width = gutter(self), textWidth(self, self.fieldW)
            local view = self.scroll:GetHeight()
            self.sheet:SetSize(left + width, max(text, view))
            for _, region in ipairs({ self.edit, self.fs }) do
                region:ClearAllPoints()
                region:SetPoint("TOPLEFT", self.sheet, "TOPLEFT", left, 0)
                region:SetWidth(width)
            end
            self.edit:SetHeight(max(text, view)) -- a click under the last line is in the box too
            self.fs:SetHeight(max(text, view))
            self.fs:SetJustifyV(many(self) and "TOP" or "MIDDLE")
            self.fs:SetWordWrap(many(self))
            local over = K.Over(text, view, K.px)
            self.scroll:EnableMouseWheel(over > 0) -- nothing cut: the page scrolls
            self.cut = many(self) and over or 0
            if self.cut > 0 then
                local line, kind = textHeight(self, "A", width), self.filled and "text" or nil
                K.PlaceFade(self.fade, self.scroll, width, line, self.ground, kind)
            end
            self:ShowFade()
            placeMarks(self)
        end,
    })
    local arrange = w.FormArrange
    function w:FormArrange(width, height) -- the issue slot goes under the box, however high that is
        arrange(self, width, height)
        local _, field = self:FormColumns(width)
        at(self.issueFs, self.frame, field.x + field.w - self.fieldW, height - K.Theme.size.issue + 1)
    end
    forget(w)

    local box = CreateFrame("Frame", nil, w.frame)
    w.edges, w.marks = K.NewBorder(box), {}
    local fill = box:CreateTexture(nil, "BACKGROUND")
    K.LayInside(fill, "text", box)
    w.box, w.fill = box, fill
    w.hintFs = fontString(w.frame, "GameFontHighlightSmall")
    w.hintFs:SetWordWrap(false)
    -- the game's scroll frame: its bar, its wheel, the bar gone while nothing is cut
    local scroll = CreateFrame("ScrollFrame", nil, box, "UIPanelScrollFrameTemplate")
    scroll.scrollBarHideable = true
    for _, bar in ipairs({ scroll:GetChildren() }) do -- until the first text that is cut
        bar:Hide()
    end
    w.scroll = scroll
    w.fade = K.NewFade(box)
    scroll:HookScript("OnVerticalScroll", function(_, offset)
        w.above = offset -- what is scrolled out of view over the box
        w:ShowFade()
    end)
    local sheet = CreateFrame("Frame", nil, scroll)
    scroll:SetScrollChild(sheet)
    w.sheet = sheet
    w.fs = fontString(sheet, FONT)
    tint(w.fs, "text")
    w.fs:SetNonSpaceWrap(true) -- a condition may have no space at all: broken anywhere, as the box one types in does
    w.fs.zoned = w
    w.placeFs = fontString(box, "GameFontHighlight")
    w.placeFs:SetPoint("LEFT", box, "LEFT", INSET, 0)
    tint(w.placeFs, "dim")
    K.Zones(sheet)

    local e = CreateFrame("EditBox", nil, sheet)
    e:SetAutoFocus(false)
    e:SetFontObject(FONT)
    tint(e, "text")
    w.edit = e
    function w.enter()
        w.take()
        w:Fire("OnEnterPressed", w.value)
    end
    -- the library's: this box's text without colours, and the caret in it; both again with the colours
    function w.format(code, caret)
        w.typedAt = nil
        local text = plain(code)
        if text ~= w.value then -- not taken yet: a letter whose event is still to come
            w.late = true -- the library holds it for coloured now
            return code, caret
        end
        local at_ = caret and #plain(code:sub(1, caret))
        return K.ColorSpans(text, painted(w), w.palette, { escape = true, cursor = at_ })
    end
    -- Takes what the player typed. The client tells of a key after it, and of a program's SetText (ours, the library's
    -- colours) too; one between a key and its event takes the player's flag off that event, and Enter may come before it.
    -- So it goes by the text alone, against the one the box had (`held`; none while it is set, or given back)
    function w.take()
        -- the box's raw text: the library's own GetText answers the old one until the event
        local text = plain((Format.StripColors(e:GetText(true))))
        if w.held and text ~= w.held then
            w.value, w.held, w.issues, w.typedAt = text, text, nil, GetTime()
            w.placeFs:SetShown(text == "")
            if w.late or w.readOnly then
                w.late = nil
                draw(w)
            end
            placeMarks(w)
            caretHint(w)
            followText(w)
            w:Fire("OnValueChanged", w.value)
        end
    end
    e:SetScript("OnTextChanged", w.take) -- before Enable: the library calls the handlers it finds then
    e:SetScript("OnTabPressed", function()
        w.take()
        w:Fire("OnTabPressed", w.value)
    end)
    e:SetScript("OnEscapePressed", function()
        w:Fire("OnEscapePressed")
        e:ClearFocus()
    end)
    e:SetScript("OnCursorChanged", function(_, _, y, _, height) -- the caret's line stays in view
        local top, view = -y, scroll:GetHeight()
        local from = scroll:GetVerticalScroll()
        if many(w) and top < from then
            scroll:SetVerticalScroll(top)
        elseif many(w) and top + height > from + view then
            scroll:SetVerticalScroll(top + height - view)
        end
        caretHint(w)
    end)
    e:SetScript("OnEditFocusGained", function()
        AceGUI:SetFocus(w)
        w.keys = true
        paintEdge(w)
    end)
    e:SetScript("OnEditFocusLost", function()
        e:HighlightText(0, 0)
        w.keys = false
        paintEdge(w)
        w:Fire("OnFocusLost", w.value)
    end)
    for _, f in ipairs({ e, sheet }) do
        f:SetScript("OnEnter", function()
            w:HoverIn()
        end)
        f:SetScript("OnLeave", function()
            w:HoverOut()
        end)
    end
    return w
end)
