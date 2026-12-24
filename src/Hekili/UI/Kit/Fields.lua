local _, ns = ...
-- UI/Kit/Fields.lua (APL editor plan, lane K0): the kit's text field. Input is one line of text on the shared field
-- mixin (Controls.lua), laid out as a form row: label column, field column, icon actions, and the issue slot always
-- kept under the box. It does not know what the text means: the caller's `validate` judges it, its `preview` draws it,
-- its `actions` take the text. No player string of its own.
-- Results: `value`, `valid` and `message` (read only for the caller, until the release), and OnValueChanged(text) for
-- each change the player makes, after they are up to date.

local K = ns.UIKit
local AceGUI = LibStub("AceGUI-3.0")
local CreateFrame = ns.Facade.CreateFrame
local Parts = K.Parts
local at, tint, fontString = Parts.at, Parts.tint, Parts.fontString

local C_Timer = C_Timer
local type, tostring, pairs, ipairs, max = type, tostring, pairs, ipairs, math.max
local pcall, error = pcall, error

local INSET = 8 -- the text's inset from the box's sides
-- a search box's own: the game's two signs, the magnifier's side, the x and what a click on it may miss it by
local LENS, CLEAR = "common-search-magnifyingglass", "common-search-clearbutton"
local LENS_SIZE, CLEAR_SIZE, CLEAR_HIT = 14, 12, 24

local UNKNOWN = 134400 -- INV_Misc_QuestionMark: the preview found no icon

-- `value` is plain, as in Code.lua: the client writes a | in a text box as ||, and that stays in here
local function escape(text)
    return (tostring(text):gsub("|", "||"))
end

local function paint(self)
    if self.box.w then -- once it is laid out
        local color = (not self.valid and (self.value ~= "" or self.message) or self.cell and self.issue) and "bad"
            or self.keys and K.Theme.look.keyboard.edge
            or "line"
        K.DrawEdges(
            self.box,
            self.edges,
            self.box.w,
            self.cell and K.Metrics.ROW_H or K.Theme.size.control,
            K.px or 1,
            color,
            1
        )
    end
end

-- the text changed (by the player or the caller): value, valid and message, the preview, the placeholder, the slot
local function accept(self, text)
    self.value = text
    local ok, message = true, nil
    if self.validate then
        ok, message = self.validate(text)
    end
    if self.preview then
        local icon, found, why = self.preview(text)
        if found == false then
            icon, message = UNKNOWN, message or why
        end
        if icon then
            self.previewTex:SetTexture(icon)
        else -- an empty square, not a hole before the box
            local c = K.Color(self.cell and "well" or "box")
            self.previewTex:SetColorTexture(c[1], c[2], c[3], 1)
        end
    end
    local judged = self.validate ~= nil or message ~= nil
    if judged or self.judged then -- else the slot is the caller's own
        self:SetIssue(message, ok and "warning" or "error") -- a good value may still carry a warning
    end
    self.judged = judged
    self.valid, self.message = ok and true or false, message
    if text == "" then
        self.placeFs:Show()
    else
        self.placeFs:Hide()
    end
    if self.clear then
        self.clear.frame:SetShown(text ~= "")
    end
    paint(self)
end

local OPTIONS = { -- SetOptions' keys, each with its setter
    { "label", "SetLabel" },
    { "tip", "SetTooltip" },
    { "placeholder", "SetPlaceholder" },
    { "unit", "SetUnit" },
    { "monospace", "SetMonospace" },
    { "preview", "SetPreview" },
    { "actions", "SetActions" },
    { "search", "SetSearch" },
    { "cell", "SetCell" },
    { "validate", "SetValidate" },
    { "value", "SetValue" },
    { "disabled", "SetDisabled", "reason" },
}

Parts.register("HekiliKitInput", function()
    local w = K.NewField("HekiliKitInput", {
        OnAcquire = function(self)
            self:KitAcquire()
            self:FieldAcquire()
            self.form = true
            self.validate, self.preview, self.judged, self.keys = nil, nil, false, false
            self:SetSearch(false)
            self:SetCell(false)
            self.placeFs:SetText("")
            self.unitFs:SetText("")
            self.edit:SetFontObject("GameFontHighlight")
            self:LeafDisabled(false)
            self.previewTex:Hide()
            self:SetValue("")
        end,
        OnRelease = function(self)
            self:ClearFocus()
            if AceGUI.FocusedWidget == self then
                AceGUI:ClearFocus()
            end
            self:KitRelease()
            self.value, self.valid, self.message = nil, nil, nil
            self.validate, self.preview, self.actions, self.clear = nil, nil, nil, nil
        end,
        --- Everything in one table, each time (what is left out goes back to nothing, the text too; one thing alone has its own
        --- setter): label, tip, value, placeholder, unit, monospace, disabled, reason, validate = function(text)
        --- -> ok, message; preview = function(text) -> texture, ok, message (ok false: the question mark, and the message in the slot
        --- unless validate gave one); search, a search box: a magnifier, an x that empties it, no issue slot, and narrow beside its
        --- chips in one row (which keeps the player's keys when clicked); actions = { { icon (an atlas) | text, tip, disabled, reason,
        --- onClick = function(text) } }; onChange = function(text) (the OnValueChanged callback); cell: the box alone, for a
        --- list's column: no room for a name or an issue. OnFocusLost(text) tells that the player left the box, for a value that
        --- counts only then; OnEscapePressed comes before it.
        SetOptions = function(self, o)
            for _, opt in ipairs(OPTIONS) do
                self[opt[2]](self, o[opt[1]], o[opt[3]])
            end
            Parts.listen(self, "OnValueChanged", o.onChange)
        end,
        --- The text, from the caller: no callback.
        SetValue = function(self, text)
            text = text or ""
            self.edit:SetText(escape(text))
            self.edit:SetCursorPosition(0)
            accept(self, text)
        end,
        GetValue = function(self)
            return self.value
        end,
        SetValidate = function(self, fn)
            self.validate = fn
            accept(self, self.value)
        end,
        SetPreview = function(self, fn)
            self.preview = fn
            self.previewTex:SetShown(fn ~= nil)
            accept(self, self.value)
            K.RequestLayout(self)
        end,
        SetPlaceholder = function(self, text)
            self.placeFs:SetText(text or "")
        end,
        SetSearch = function(self, on)
            self.search = on and true or false
            self.lens:SetShown(self.search)
            if self.search and not self.clear then
                local x = AceGUI:Create("HekiliKitIcon")
                x:SetOptions({ icon = CLEAR, size = CLEAR_SIZE, hit = CLEAR_HIT })
                x:SetCallback("OnClick", function(_, _, focused)
                    self:SetValue("")
                    if focused == self then -- the click took the keys from it
                        self.edit:SetFocus()
                    end
                    self:Fire("OnValueChanged", "")
                end)
                self.clear = x -- before AddChild: it may lay out at once
                self:AddChild(x)
                x.frame:SetShown((self.value or "") ~= "")
            elseif self.clear and not self.search then
                Parts.dropChild(self, self.clear)
                self.clear = nil
            end
            K.RequestLayout(self)
        end,
        FormHeight = function(self)
            if self.cell then
                return K.Metrics.ROW_H
            end
            return self.search and K.Theme.size.control or K.Field.FormHeight(self)
        end,
        FormMinWidth = function(self)
            return self.search and self:FormFitWidth() or K.Field.FormMinWidth(self)
        end,
        SetCell = function(self, on)
            self.cell = on and true or false
            local c = K.Color(on and "well" or "box")
            self.bg:SetColorTexture(c[1], c[2], c[3], 1)
            self:SetBare(on)
        end,
        --- A dim word at the box's right end.
        SetUnit = function(self, text)
            self.unitFs:SetText(text or "")
            K.RequestLayout(self)
        end,
        SetMonospace = function(self, on) -- shortcut: the code editor's font; the client has no fixed-width one
            self.edit:SetFontObject(on and "ChatFontNormal" or "GameFontHighlight")
        end,
        --- Puts the cursor in the box, its text selected.
        Focus = function(self)
            self.edit:SetFocus()
            self.edit:HighlightText()
        end,
        ClearFocus = function(self) -- AceGUI:SetFocus / ClearFocus, as the stock boxes have
            self.edit:ClearFocus()
        end,
        LeafDisabled = function(self, disabled)
            self.edit:SetEnabled(not disabled)
            self.edit:EnableMouse(not disabled) -- off, the row under it takes the pointer: its tooltip says why
            local c = K.Color(disabled and "dim" or "text")
            self.edit:SetTextColor(c[1], c[2], c[3])
            if self.clear then
                self.clear:SetDisabled(disabled)
            end
            if disabled then
                self.edit:ClearFocus()
            end
        end,
        SetForm = function() end, -- it always is a form row
        SetIssue = function(self, ...)
            K.Field.SetIssue(self, ...)
            if self.cell then -- no slot to say it in: the box alone shows it
                self.issueFs:SetText("")
                paint(self)
            end
        end,
        LeafPlace = function(self, x, width, h)
            h = self.cell and K.Metrics.ROW_H or h
            local lead = 0
            if self.preview then
                lead = h + K.Space("s")
                at(self.previewTex, self.frame, x, 0)
                self.previewTex:SetSize(h, h)
            end
            local bw = max(1, width - lead)
            at(self.box, self.frame, x + lead, 0)
            self.box:SetSize(bw, h)
            self.box.w = bw
            local uw = self.unitFs:GetUnboundedStringWidth()
            local left, right = INSET, INSET + (uw > 0 and uw + INSET or 0)
            if self.search then
                at(self.lens, self.box, left, (h - LENS_SIZE) / 2)
                left, right = left + LENS_SIZE + K.Space("s"), CLEAR_HIT + K.Space("s")
                at(self.clear.frame, self.box, bw - right, (h - CLEAR_HIT) / 2)
                self.clear:KitPlace(CLEAR_HIT, CLEAR_HIT)
                self.clear.frame:SetFrameLevel((self.edit:GetFrameLevel() or 1) + 1)
            end
            self.placeFs:SetPoint("LEFT", self.box, "LEFT", left, 0)
            -- the whole box takes the click, its edges too; a search box's magnifier and x are beside the text
            local from, to = self.search and left or 0, self.search and right or 0
            self.edit:SetPoint("LEFT", self.box, "LEFT", from, 0)
            self.edit:SetSize(max(1, bw - from - to), h)
            self.edit:SetTextInsets(left - from, right - to, 0, 0)
            paint(self)
        end,
    })
    w.edges = {}
    local box = CreateFrame("Frame", nil, w.frame)
    local bg = box:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(box)
    local c = K.Color("box")
    bg:SetColorTexture(c[1], c[2], c[3], 1)
    w.box, w.bg = box, bg
    w.previewTex = w.frame:CreateTexture(nil, "ARTWORK")
    w.lens = box:CreateTexture(nil, "ARTWORK")
    w.lens:SetAtlas(LENS)
    w.lens:SetSize(LENS_SIZE, LENS_SIZE)
    w.unitFs = fontString(box, "GameFontHighlightSmall")
    w.unitFs:SetPoint("RIGHT", box, "RIGHT", -INSET, 0)
    tint(w.unitFs, "dim")
    local e = CreateFrame("EditBox", nil, box)
    e:SetPoint("LEFT", box, "LEFT", INSET, 0)
    e:SetAutoFocus(false)
    e:SetFontObject("GameFontHighlight")
    -- a click elsewhere takes the keys from a box, unless this says no (live source, 12-22: ClearCurrentKeyboardFocus)
    function e.HasStickyFocus()
        return w.search and w.frame:GetParent():IsMouseOver() or false
    end
    w.edit = e
    w.placeFs = fontString(box, "GameFontHighlight")
    w.placeFs:SetPoint("LEFT", box, "LEFT", INSET, 0)
    tint(w.placeFs, "dim")
    e:SetScript("OnTextChanged", function(_, user)
        if user then -- the client also tells a program's SetText, a frame later: SetValue has done that already
            accept(w, (e:GetText():gsub("||", "|")))
            w:Fire("OnValueChanged", w.value)
        end
    end)
    -- a focused box takes every key itself (live 2026-12-21): Escape leaves the box, the next one reaches the dialog
    e:SetScript("OnEscapePressed", function()
        w:Fire("OnEscapePressed")
        e:ClearFocus()
    end)
    e:SetScript("OnEnterPressed", function()
        w:Fire("OnEnterPressed", w.value)
    end)
    e:SetScript("OnTabPressed", function()
        w:Fire("OnTabPressed", w.value)
    end)
    e:SetScript("OnArrowPressed", function(_, key) -- "UP", "DOWN", ...: for the list the box searches
        w:Fire("OnArrowPressed", key)
    end)
    e:SetScript("OnEditFocusGained", function()
        AceGUI:SetFocus(w)
        w.keys = true
        paint(w)
    end)
    e:SetScript("OnEditFocusLost", function()
        e:HighlightText(0, 0)
        w.keys = false
        if AceGUI.FocusedWidget == w then -- else a click later on would take it for the box that had the keys
            AceGUI.FocusedWidget = nil
        end
        paint(w)
        w:Fire("OnFocusLost", w.value)
    end)
    e:SetScript("OnEnter", function()
        w:HoverIn()
    end)
    e:SetScript("OnLeave", function()
        w:HoverOut()
    end)
    return w
end)

-- Select: a Choice for one thing of many, and a "…" that opens the search pop-up on the same things ------------------------
-- The stock drop-down makes a widget for each entry it is given, so it holds the value's own until it opens: a form of
-- twenty such fields, each with some hundred names, would be thousands of widgets.

local ITEM_FONT = "GameFontHighlightSmall" -- the stock drop-down's entries
local SIGN = "|TInterface\\COMMON\\Indicator-Yellow:0|t "
local SIDE = K.Metrics.ROW_H -- the "…" in a cell is as high as the drop-down

local function entry(item) -- as the drop-down shows it
    return (item.icon and "|T" .. item.icon .. ":0|t " or "") .. item.text
end

local function lookup(o, key)
    if o.get then
        return o.get(key)
    end
    for _, g in ipairs(K.SearchDialog.Groups(o)) do
        for _, item in ipairs(g.items) do
            if item.key == key then
                return item
            end
        end
    end
end

local function entryTip(it)
    local row, o = it.userdata.row, it.userdata.data
    local tip = row.tip or o.itemTip and K.InfoTip(o.itemTip(row))
    K.ShowTip(it.frame, tip, row.disabled and row.reason or nil)
end

local function entryTipOff(it)
    K.HideTip(it.frame)
end

local function none() end

-- `rows` in the open list
local function putEntries(self, rows, texts)
    local dd, pull = self.dd, self.dd.pullout
    for i, row in ipairs(rows) do
        if row.header or row.key == nil then -- without a key there is nothing to pick
            Parts.addLine(dd, K.DIVIDER .. i, texts[i], "Dropdown-Item-Header")
        else
            dd:AddItem(row.key, texts[i])
            local it = pull.items[i]
            it:SetDisabled(row.disabled)
            it.userdata.row, it.userdata.data = row, self.data
            it:SetCallback("OnEnter", entryTip)
            it:SetCallback("OnLeave", entryTipOff)
            it:SetCallback("OnRelease", entryTipOff)
        end
    end
end

-- the entries, each time it opens: the caller's data may have changed since
local function fill(self)
    local dd, rows = self.dd, K.GroupRows((K.SearchDialog.Data(self.data, self)))
    local pull, texts, widest = dd.pullout, {}, 0
    for i, row in ipairs(rows) do
        local text = (K.Resolve(row.header and row.text or entry(row), self))
        if row.header and row.sub then
            text = text .. "  " .. K.ColorCode("dim") .. (K.Resolve(row.sub, self)) .. "|r"
        end
        texts[i] = text
        widest = max(widest, K.TextWidth(text, ITEM_FONT))
    end
    dd:SetList({}, {})
    -- the stock pull-out levels all its entries for each one it is given: here it sees none, and they are levelled once below
    pull.itemFrame.GetChildren = none
    local ok, err = pcall(putEntries, self, rows, texts)
    pull.itemFrame.GetChildren = nil -- whatever happened: other addons get this frame from the pool
    if not ok then
        error(err, 0)
    end
    local level = pull.itemFrame:GetFrameLevel() + 1
    for _, it in ipairs(pull.items) do
        it.frame:SetFrameLevel(level)
    end
    dd:SetValue(self.item and self.item.key or self.value) -- the mark; the value may be another word for it
    local shown = self.rawList[self.value]
    dd:SetText(shown and (K.Resolve(shown, self)))
    pull:SetWidth(max(dd.frame:GetWidth(), widest + K.Metrics.DD_CHROME))
    self.filling = true
    pull:Open("TOPLEFT", dd.frame, "BOTTOMLEFT", 0, 0) -- again, with its entries: it places them here
    self.filling = nil
end

-- the search and the open list are of the data and the state the field had
local function shut(self)
    if self.picker then
        self.picker:Close("host_closed")
    end
    self.dd:ClearFocus()
end

local function take(self, key) -- the player's pick
    self:SetValue(key)
    self:Fire("OnValueChanged", key)
end

local function search(self)
    if self.picker then -- with no window over the field, its "…" is still there to click
        return
    end
    local o = {}
    for k, v in pairs(self.data) do
        o[k] = v
    end
    o.search = nil -- the caller's own search function is among the pop-up's options
    for k, v in pairs(self.data.search) do
        o[k] = v
    end
    o.selected = self.item and self.item.key or self.value
    function o.onAccept(pick)
        self.picker = nil
        take(self, pick.key)
    end
    function o.onCancel()
        self.picker = nil
    end
    self.picker = K.SearchDialog.Open(o)
end

local CELL = { -- outside a form: no name, no issue line, the drop-down and the "…"
    Measure = function()
        return SIDE
    end,
    MinWidth = function(self)
        return (self.flat and self:FlatWidth() or K.Metrics.CHOICE_MIN) + K.Space("xs") + SIDE
    end,
    Arrange = function(self, width)
        self.label:Hide()
        Parts.placeFace(self, 0, 0, max(1, width - K.Space("xs") - SIDE))
        at(self.dd.frame, self.frame, 0, 0)
        self.dd:SetWidth(max(1, width - K.Space("xs") - SIDE))
        local more = self.actionIcons[1]
        if more then -- not while SetOptions changes it
            at(more.frame, self.frame, width - SIDE, 0)
            more:KitPlace(SIDE, SIDE)
        end
    end,
}
CELL.FitWidth = CELL.MinWidth

Parts.register("HekiliKitSelect", function()
    local w = Parts.newChoice("HekiliKitSelect")
    local acquire, release, tokens, disable = w.OnAcquire, w.OnRelease, w.OnTokenData, w.SetDisabled
    for name, cell in pairs(CELL) do
        local form = w[name]
        w[name] = function(self, a, b)
            return (self.form and form or cell)(self, a, b)
        end
    end

    function w:OnAcquire()
        acquire(self)
        self.flagged = false
        self.dd:SetCallback("OnValueChanged", function(_, _, key)
            take(self, key)
        end)
        self.dd:SetCallback("OnOpened", function()
            if not self.filling then
                fill(self)
            end
        end)
        self.dd:SetCallback("OnClosed", function() -- its entries go back to the pool
            self:RefreshList()
            self:Fire("OnClosed")
        end)
        self:SetOptions({})
    end

    function w:OnRelease()
        if self.picker then
            self.picker:Close("host_closed")
        end
        release(self)
        self.data, self.item, self.value, self.late = nil, nil, nil, nil
    end

    --- Everything in one table, each time (what is left out goes back to nothing): label, tip, value (a key), disabled, reason;
    --- the things to pick from, as K.SearchDialog.Data takes them (items, getItems or getGroups; sort, groupSort, itemSort;
    --- filter), asked for when the drop-down or the pop-up opens; get = function(key) -> its item or nil, for the value's
    --- name (else they are all gone through); itemTip = function(item) -> a tooltip or info entry; search, the other
    --- options of K.SearchDialog.Open (title, words, parent, chips, ...; nil: the "…" is off, and `noSearch` says why);
    --- unknown, the warning for a value that is none of them, its %s the key: it stays as written, with a sign;
    --- onChange = function(key) (the OnValueChanged callback). In a form (SetForm) a row of it; else a cell: no name shown.
    --- An open list or search closes. Results: `value`, and `item`, the caller's item the field shows (nil: none), its name in
    --- item.text; item.key may differ from `value`, where `get` knows a thing by another word too.
    function w:SetOptions(o)
        shut(self)
        self.data = o
        self:SetLabel(o.label)
        self:SetTooltip(o.tip)
        local more = o.search
        self:SetActions({
            {
                text = "…",
                tip = more and more.title,
                disabled = not more,
                reason = o.noSearch,
                onClick = function()
                    search(self)
                end,
            },
        })
        self:SetValue(o.value)
        self:SetDisabled(o.disabled, o.reason)
        Parts.listen(self, "OnValueChanged", o.onChange)
    end

    --- The value, a key, from the caller: no callback.
    function w:SetValue(key)
        local item = key ~= nil and lookup(self.data, key) or nil
        local wrong = key ~= nil and not item
        self.value, self.item = key, item
        self:SetList(key ~= nil and { [key] = item and entry(item) or SIGN .. escape(key) } or {}, {})
        if wrong or self.flagged then -- else the slot is the caller's own
            self:SetIssue(wrong and self.data.unknown and self.data.unknown:format(escape(key)) or nil, "warning")
        end
        self.flagged = wrong
    end

    --- Off, an open list or search closes: its pick would still be taken.
    function w:SetDisabled(disabled, reason)
        if disabled then
            shut(self)
        end
        disable(self, disabled, reason)
    end

    function w:OnTokenData()
        if not self.dd.open then
            return tokens(self)
        end
        self:RefreshLabel()
        if not self.late then -- names come one by one, each fill is the whole list: once a frame is enough
            local mine = {}
            self.late = mine
            C_Timer.After(0, function()
                if self.late == mine then -- else it was released, and may be another caller's by now
                    self.late = nil
                    if self.dd.open then
                        fill(self)
                    end
                end
            end)
        end
    end

    --- The field's tooltip; a name the drop-down cuts is whole there, with the game's tooltip or the caller's words on it.
    function w:ShowTooltip()
        local shown = self.flat and self.face.fs or self.dd.text
        local cut, item, tip = shown:IsTruncated(), self.item, nil
        if cut and item then
            tip = item.tip or self.data.itemTip and K.InfoTip(self.data.itemTip(item))
        end
        tip = type(tip) == "table" and tip or { text = tip }
        if cut or self.tipText or self.issue or self.reason then
            K.ShowTip(self.frame, {
                spell = tip.spell,
                item = tip.item,
                title = self.rawLabel ~= "" and self.rawLabel or nil,
                text = self.tipText,
                full = cut and shown:GetText() .. (tip.text and "\n" .. tip.text or "") or nil,
                issue = self.issue,
                warning = self.issueTone == "warning",
            }, self.reason)
        end
    end
    return w
end)
