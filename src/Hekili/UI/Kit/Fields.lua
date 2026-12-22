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
local GameTooltip = GameTooltip
local Parts = K.Parts
local at, tint, fontString = Parts.at, Parts.tint, Parts.fontString

local ipairs, max = ipairs, math.max

local INSET, GAP = 8, K.Metrics.GAP -- the text's inset from the box's sides; between the box and each action

local UNKNOWN = 134400 -- INV_Misc_QuestionMark: the preview found no icon

local function paint(self)
    if self.box.w then -- once it is laid out
        K.DrawEdges(self.box, self.edges, self.box.w, K.Theme.size.control, K.px or 1, self.valid and "line" or "bad", 1)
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
        self.previewTex:SetTexture(icon)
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
    paint(self)
end

local function newAction(self, i)
    local b = CreateFrame("Button", nil, self.frame)
    local size = K.Theme.size.action
    b:SetSize(size, size)
    b:SetMotionScriptsWhileDisabled(true) -- the tooltip says why it is greyed
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetPoint("CENTER")
    b.tex:SetSize(size - 8, size - 8)
    b.fs = fontString(b, "GameFontNormal")
    b.fs:SetPoint("CENTER")
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(b)
    hl:SetColorTexture(1, 1, 1, 0.15)
    b:SetScript("OnClick", function()
        local a = self.actions and self.actions[i]
        if a and not a.disabled and not self.disabled and a.onClick then
            a.onClick(self.value)
        end
    end)
    b:SetScript("OnEnter", function()
        local a = self.actions and self.actions[i]
        if a and a.tip then
            GameTooltip:SetOwner(b, "ANCHOR_TOPRIGHT")
            GameTooltip:SetText((K.Resolve(a.tip)), 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function()
        if GameTooltip:GetOwner() == b then
            GameTooltip:Hide()
        end
    end)
    self.actionButtons[i] = b
    return b
end

local function refreshActions(self)
    for i, a in ipairs(self.actions or {}) do
        local b = self.actionButtons[i] or newAction(self, i)
        local off = a.disabled or self.disabled
        b.tex:SetShown(a.icon ~= nil)
        if a.icon then
            b.tex:SetAtlas(a.icon)
        end
        b.fs:SetText(a.text or "")
        b.tex:SetDesaturated(off and true or false)
        b:SetAlpha(off and 0.5 or 1)
        b:SetEnabled(not off)
        b:Show()
    end
    for i = (self.actionCount or 0) + 1, #self.actionButtons do
        self.actionButtons[i]:Hide()
    end
end

local OPTIONS = { -- SetOptions' keys, each with its setter
    { "label", "SetLabel" },
    { "tip", "SetTooltip" },
    { "placeholder", "SetPlaceholder" },
    { "unit", "SetUnit" },
    { "monospace", "SetMonospace" },
    { "preview", "SetPreview" },
    { "actions", "SetActions" },
    { "validate", "SetValidate" },
    { "value", "SetValue" },
    { "disabled", "SetDisabled" },
}

Parts.register("HekiliKitInput", function()
    local w = K.NewField("HekiliKitInput", {
        OnAcquire = function(self)
            self:KitAcquire()
            self:FieldAcquire()
            self.form = true
            self.validate, self.preview, self.actions, self.actionCount, self.judged = nil, nil, nil, 0, false
            self.placeFs:SetText("")
            self.unitFs:SetText("")
            self.edit:SetFontObject("GameFontHighlight")
            self:LeafDisabled(false)
            self.previewTex:Hide()
            self:SetValue("")
        end,
        OnRelease = function(self)
            self:HideTooltip()
            self:ClearFocus()
            if AceGUI.FocusedWidget == self then
                AceGUI:ClearFocus()
            end
            self:KitRelease()
            self.value, self.valid, self.message = nil, nil, nil
            self.validate, self.preview, self.actions, self.actionCount = nil, nil, nil, 0
        end,
        --- Everything in one table: label, tip, value, placeholder, unit, monospace, disabled, validate = function(text)
        --- -> ok, message; preview = function(text) -> texture, ok, message (ok false: the question mark, and the message in the slot
        --- unless validate gave one); actions = { { icon (an atlas) | text, tip, disabled,
        --- onClick = function(text) } }; onChange = function(text) (the OnValueChanged callback).
        SetOptions = function(self, o)
            for _, opt in ipairs(OPTIONS) do
                if o[opt[1]] ~= nil then
                    self[opt[2]](self, o[opt[1]])
                end
            end
            if o.onChange then
                self:SetCallback("OnValueChanged", function(_, _, text)
                    o.onChange(text)
                end)
            end
        end,
        --- The text, from the caller: no callback.
        SetValue = function(self, text)
            text = text or ""
            self.edit:SetText(text)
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
        --- A dim word at the box's right end.
        SetUnit = function(self, text)
            self.unitFs:SetText(text or "")
            K.RequestLayout(self)
        end,
        SetMonospace = function(self, on) -- shortcut: the code editor's font; the client has no fixed-width one
            self.edit:SetFontObject(on and "ChatFontNormal" or "GameFontHighlight")
        end,
        SetActions = function(self, list)
            self.actions, self.actionCount = list, list and #list or 0
            refreshActions(self)
            K.RequestLayout(self)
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
            local c = K.Color(disabled and "dim" or "text")
            self.edit:SetTextColor(c[1], c[2], c[3])
            if disabled then
                self.edit:ClearFocus()
            end
            refreshActions(self)
        end,
        SetForm = function() end, -- it always is a form row
        MinWidth = function(self)
            local S = K.Theme.size
            return (self:Bare() and 0 or S.label + GAP) + S.field + self.actionCount * (S.action + GAP)
        end,
        FitWidth = function(self)
            local label = self:Bare() and 0 or self:LabelMin() + GAP
            return label + K.Metrics.CHOICE_MIN + self.actionCount * (K.Theme.size.action + GAP)
        end,
        LeafPlace = function(self, x, width, h)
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
            self.edit:SetSize(max(1, bw - 2 * INSET - (uw > 0 and uw + INSET or 0)), h)
            paint(self)
            local size = K.Theme.size.action
            for i = 1, self.actionCount do
                at(self.actionButtons[i], self.frame, x + width + GAP + (i - 1) * (size + GAP), (h - size) / 2)
            end
        end,
    })
    w.edges, w.actionButtons = {}, {}
    local box = CreateFrame("Frame", nil, w.frame)
    local bg = box:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(box)
    local c = K.Color("box")
    bg:SetColorTexture(c[1], c[2], c[3], 1)
    w.box = box
    w.previewTex = w.frame:CreateTexture(nil, "ARTWORK")
    w.unitFs = fontString(box, "GameFontHighlightSmall")
    w.unitFs:SetPoint("RIGHT", box, "RIGHT", -INSET, 0)
    tint(w.unitFs, "dim")
    local e = CreateFrame("EditBox", nil, box)
    e:SetPoint("LEFT", box, "LEFT", INSET, 0)
    e:SetAutoFocus(false)
    e:SetFontObject("GameFontHighlight")
    w.edit = e
    w.placeFs = fontString(box, "GameFontHighlight")
    w.placeFs:SetPoint("LEFT", box, "LEFT", INSET, 0)
    tint(w.placeFs, "dim")
    e:SetScript("OnTextChanged", function(_, user)
        if user then -- the client also tells a program's SetText, a frame later: SetValue has done that already
            accept(w, e:GetText())
            w:Fire("OnValueChanged", w.value)
        end
    end)
    -- a focused box takes every key itself (live 2026-12-21): Escape leaves the box, the next one reaches the dialog
    e:SetScript("OnEscapePressed", function()
        e:ClearFocus()
    end)
    e:SetScript("OnEnterPressed", function()
        w:Fire("OnEnterPressed", w.value)
    end)
    e:SetScript("OnTabPressed", function()
        w:Fire("OnTabPressed", w.value)
    end)
    e:SetScript("OnEditFocusGained", function()
        AceGUI:SetFocus(w)
    end)
    e:SetScript("OnEditFocusLost", function()
        e:HighlightText(0, 0)
    end)
    e:SetScript("OnEnter", function()
        w:HoverIn()
    end)
    e:SetScript("OnLeave", function()
        w:HoverOut()
    end)
    return w
end)
