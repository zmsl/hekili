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

local ipairs, max = ipairs, math.max

local INSET = 8 -- the text's inset from the box's sides

local UNKNOWN = 134400 -- INV_Misc_QuestionMark: the preview found no icon

local function paint(self)
    if self.box.w then -- once it is laid out
        local color = not self.valid and "bad" or self.keys and K.Theme.look.keyboard.edge or "line"
        K.DrawEdges(self.box, self.edges, self.box.w, K.Theme.size.control, K.px or 1, color, 1)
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
    { "disabled", "SetDisabled", "reason" },
}

Parts.register("HekiliKitInput", function()
    local w = K.NewField("HekiliKitInput", {
        OnAcquire = function(self)
            self:KitAcquire()
            self:FieldAcquire()
            self.form = true
            self.validate, self.preview, self.judged, self.keys = nil, nil, false, false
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
            self.validate, self.preview, self.actions = nil, nil, nil
        end,
        --- Everything in one table: label, tip, value, placeholder, unit, monospace, disabled, reason, validate = function(text)
        --- -> ok, message; preview = function(text) -> texture, ok, message (ok false: the question mark, and the message in the slot
        --- unless validate gave one); actions = { { icon (an atlas) | text, tip, disabled, reason,
        --- onClick = function(text) } }; onChange = function(text) (the OnValueChanged callback).
        SetOptions = function(self, o)
            for _, opt in ipairs(OPTIONS) do
                if o[opt[1]] ~= nil then
                    self[opt[2]](self, o[opt[1]], o[opt[3]])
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
            if disabled then
                self.edit:ClearFocus()
            end
        end,
        SetForm = function() end, -- it always is a form row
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
        end,
    })
    w.edges = {}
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
        paint(w)
    end)
    e:SetScript("OnEnter", function()
        w:HoverIn()
    end)
    e:SetScript("OnLeave", function()
        w:HoverOut()
    end)
    return w
end)
