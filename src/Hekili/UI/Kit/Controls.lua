local _, ns = ...
-- UI/Kit/Controls.lua (UI kit core, lane B): the controls the first settings page needs (review 5, lane B): page,
-- card, row, text, divider, button, and the toggle, slider and choice fields with their shared field mixin. Each is an
-- AceGUI widget type; stock AceGUI pieces (CheckBox, Dropdown, EditBox, Button) are used only as leaves inside a
-- kit field, through their public methods, acquired in the field's OnAcquire and released with it (review 3.2). The
-- kit owns no player strings: every label, tooltip, title and blurb comes in translated; `{spell:id}` / `{item:id}`
-- tokens are resolved here (Tokens.lua). Value changes fire AceGUI callbacks only, never NotifyChange (review L8).

local K = ns.UIKit
local AceGUI = LibStub("AceGUI-3.0")
local CreateFrame, C_Texture = ns.Facade.CreateFrame, ns.Facade.C_Texture

local type, tostring, tonumber, pairs, ipairs, max, min, floor =
    type, tostring, tonumber, pairs, ipairs, math.max, math.min, math.floor
local abs, ceil, tremove = math.abs, math.ceil, table.remove
local Snap, SnapUp, Resolve = K.Snap, K.SnapUp, K.Resolve
local format = string.format

local VERSION = 1
local GAP = 8 -- between a field's label and its control
local LABEL_SHARE = 0.45 -- a label beside its control takes this share of the row (controls line up), or what it needs
local SLIDER_MIN, VALUE_W, CHOICE_MIN = 60, 56, 120
local ITEM_FONT, DD_CHROME = "GameFontHighlightSmall", 44 -- the stock drop-down's entry font
local SLIDER_CTRL = SLIDER_MIN + GAP + VALUE_W -- the slider and its value box at their minimum
local BUTTON_INSET, BUTTON_MIN = 30, 80 -- AceGUI's Button insets its text 15 each side; the narrowest button
local ROW_H = 26 -- the stock EditBox and Dropdown without a label
local BOX = 24 -- the stock CheckBox's box
local EDGE = 8 -- an advanced field's edge: 2 pixels, then the rest as space
-- the control sizes above, for tests to read instead of retyping them (read-only exposure: the code uses the locals)
K.Metrics = {
    GAP = GAP,
    LABEL_SHARE = LABEL_SHARE,
    SLIDER_MIN = SLIDER_MIN,
    VALUE_W = VALUE_W,
    CHOICE_MIN = CHOICE_MIN,
    DD_CHROME = DD_CHROME,
    SLIDER_CTRL = SLIDER_CTRL,
    BUTTON_INSET = BUTTON_INSET,
    BUTTON_MIN = BUTTON_MIN,
    ROW_H = ROW_H,
    BOX = BOX,
    EDGE = EDGE,
}
local COG = "|TInterface\\Buttons\\UI-OptionsButton:0|t "
local DOT = "  |TInterface\\COMMON\\Indicator-Yellow:0|t |cffffd100"

local function at(region, parent, x, y)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", parent, "TOPLEFT", Snap(x, K.px), -Snap(y, K.px))
end

local function tint(region, token)
    local c = K.Color(token)
    region:SetTextColor(c[1], c[2], c[3])
end

local function fontString(frame, font)
    local fs = frame:CreateFontString(nil, "OVERLAY", font)
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    fs:SetWordWrap(true)
    return fs
end

-- the height of `fs`'s text at width `w` (0 when empty)
local function textHeight(fs, w)
    if (fs:GetText() or "") == "" then
        return 0
    end
    fs:SetWidth(max(1, w))
    return fs:GetStringHeight()
end

local function register(name, constructor)
    AceGUI:RegisterWidgetType(name, constructor, VERSION)
end

-- `fn(value)` as an options table's callback for `event`; left out, the old one goes (AceGUI's SetCallback keeps it)
local function listen(self, event, fn)
    self.events[event] = fn and function(_, _, value)
        fn(value)
    end or nil
end

-- the helpers above, for the kit's other control files
K.Parts =
    { at = at, tint = tint, fontString = fontString, textHeight = textHeight, register = register, listen = listen }

-- Page: the host leaf -------------------------------------------------------------------------------------------
-- One AceConfig `description` leaf whose dialogControl is HekiliKitPage (review 3.1): AceConfig gives the width
-- (SetWidth), the page lays out its whole tree and sets its height before returning; a later height change asks the
-- host to lay out again. Not a scroll frame: the host scrolls. Page state lives with the caller, not here (L8).

register("HekiliKitPage", function()
    return K.NewContainer("HekiliKitPage", "container", { layout = "stack", gap = "l", background = false }, {
        OnAcquire = function(self)
            self:KitAcquire()
            self.customData = nil
        end,
        OnRelease = function(self)
            self:KitRelease()
            self.customData = nil
        end,
        SetText = function() end, -- the description leaf's text: the page draws its own content
        SetFontObject = function() end,
        SetCustomData = function(self, arg)
            self.customData = arg
        end,
        GetCustomData = function(self)
            return self.customData
        end,
    })
end)

-- Row: children left to right; two children sit in the left and right slots ---------------------------------------

register("HekiliKitRow", function()
    return K.NewContainer(
        "HekiliKitRow",
        "container",
        { layout = "stack", direction = "row", justify = "between", align = "center", gap = "m", wrap = true },
        {
            OnAcquire = function(self)
                self:KitAcquire()
            end,
            OnRelease = function(self)
                self:KitRelease()
            end,
        }
    )
end)

-- Card: a titled box (title, an action slot on the title row, a blurb), then its children on a grid ---------------
-- Options, each off until set: an "i" (SetInfo), a header bar that folds the card (SetCollapsible, 12b), a body of at
-- most n lines that scrolls in place (SetMaxLines), a row under it that never scrolls (SetFooter). A card is open when
-- acquired and remembers nothing.

local PAGE_WHEEL = 4 -- lines a turn of the wheel moves a body with a bar
local MARK_TEX = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew" -- a folded card holds an issue
-- the "i" and the fold sign, as icon options
local INFO = { texture = "Interface\\common\\help-i", size = 20 }
local FOLDED = { texture = "Interface\\Buttons\\UI-PlusButton-Up", size = 14 }
local OPEN = { texture = "Interface\\Buttons\\UI-MinusButton-Up", size = 14 }

local function clickInfo(card)
    card.info()
end

local function toggle(card)
    card:SetCollapsed(not card.collapsed)
    card:Fire("OnToggle", card.collapsed)
end

-- a child given back before its container is: out of the children, released
local function dropChild(self, w)
    for i, c in ipairs(self.children) do
        if c == w then
            table.remove(self.children, i)
            AceGUI:Release(w)
            return
        end
    end
end
K.Parts.dropChild = dropChild

register("HekiliKitCard", function()
    local w = K.NewContainer("HekiliKitCard", "container", {
        layout = "grid",
        columns = 2,
        gap = { row = "m", column = "column" },
        padding = "l", -- at least the backdrop's inset: content never sits on the bevel
        backdrop = "panel",
    }, {
        OnAcquire = function(self)
            self:KitAcquire()
            self.rawTitle, self.rawBlurb, self.action = nil, nil, nil
            self.info, self.collapsible, self.collapsed, self.summary, self.issue = nil, false, false, nil, false
            self.maxLines, self.fullLines, self.footer, self.scroll, self.scrollMax = nil, nil, nil, 0, 0
            self.barred = nil
            self.content, self.wasFolded = self.frame, false
            self.title:SetText("")
            self.summaryFs:SetText("")
            self.blurb:Show()
            self.blurb:SetText("")
            for name, click in pairs({ infoIcon = clickInfo, chevron = toggle }) do -- its own parts, not its children
                local icon = AceGUI:Create("HekiliKitIcon")
                icon.frame:SetParent(self.frame)
                icon.frame:Hide()
                icon:SetCallback("OnClick", function()
                    click(self)
                end)
                self[name] = icon
            end
            self.infoIcon:SetOptions(INFO)
        end,
        OnRelease = function(self)
            self:KitRelease()
            self.rawTitle, self.rawBlurb, self.action, self.footer = nil, nil, nil, nil
            self.info, self.summary, self.collapsed = nil, nil, nil
            AceGUI:Release(self.infoIcon)
            AceGUI:Release(self.chevron)
            self.infoIcon, self.chevron = nil, nil
            for _, name in ipairs({ "bar", "mark", "summaryFs", "view", "fade", "slider" }) do
                if self[name] then
                    self[name]:Hide()
                end
            end
        end,
        SetTitle = function(self, text)
            self.rawTitle = text
            self.title:SetText((Resolve(text, self)))
            K.RequestLayout(self)
        end,
        SetBlurb = function(self, text)
            self.rawBlurb = text
            self.blurb:SetText((Resolve(text, self)))
            K.RequestLayout(self)
        end,
        --- A widget on the title row's right (a "Reset to defaults" button); released with the card.
        SetAction = function(self, widget)
            dropChild(self, self.action)
            self.action = widget
            if widget then
                self:AddChild(widget) -- AddChild asks for a layout
                widget.frame:SetParent(self.frame) -- not in a cut body's scroll
            else
                K.RequestLayout(self)
            end
        end,
        --- `fn` runs when the player clicks the "i" at the title row's end; nil takes the "i" away.
        SetInfo = function(self, fn)
            self.info = fn
            K.RequestLayout(self)
        end,
        --- The title row becomes a bar of the theme's header height, open or folded; a click folds or opens the card.
        SetCollapsible = function(self, on)
            self.collapsible = on and true or false
            self:SetCollapsed(self.collapsed and self.collapsible)
        end,
        --- Folds a collapsible card to its bar, or opens it. `collapsed` tells which; a player's click also fires
        --- OnToggle(collapsed).
        SetCollapsed = function(self, on)
            self.collapsed = on and self.collapsible or false
            K.RequestLayout(self)
        end,
        --- One line on the folded card's bar.
        SetSummary = function(self, text)
            self.summary = text
            self.summaryFs:SetText(text and (Resolve(text, self)) or "")
        end,
        --- Whether something in the card has an issue: its mark shows on the bar while the card is folded.
        SetIssue = function(self, on)
            self.issue = on and true or false
            K.RequestLayout(self)
        end,
        --- A body higher than `n` lines of text is cut there and scrolls in place. Set it before the first child. `always`: the
        --- room of n lines, also with fewer in it; `bar`: the game's scroll bar at its right end, for which the card's own
        --- padding keeps K.SCROLLBAR (a page of a window; a wheel's turn is then a few lines).
        SetMaxLines = function(self, n, always, bar)
            self.maxLines, self.fullLines, self.barred = n, always, n and bar or nil
            if self.barred and not self.slider then
                local name = ("HekiliKitCard%dScrollBar"):format(AceGUI:GetNextWidgetNum("HekiliKitCardScrollBar"))
                local slider = CreateFrame("Slider", name, self.frame, "UIPanelScrollBarTemplate") -- its arrows' names need one
                slider:SetScript("OnValueChanged", function(_, value) -- the template's own asks a scroll frame
                    if self.barred and self.lineH then
                        self:ScrollLines((value - self.scroll) / self.lineH)
                    end
                end)
                slider:SetWidth(16)
                slider:Hide()
                self.slider = slider
            end
            if n and not self.view then
                local v = CreateFrame("ScrollFrame", nil, self.frame)
                local sheet = CreateFrame("Frame", nil, v)
                v:SetScrollChild(sheet)
                sheet.obj = self -- the content's owner, as AceGUI marks one: AddChild asks it for a layout
                v:SetScript("OnMouseWheel", function(_, delta)
                    self:ScrollLines(-delta * (self.barred and PAGE_WHEEL or 1))
                end)
                self.fade = K.NewFade(self.frame) -- over the content's own frames
                self.view, self.sheet = v, sheet
            end
            self.content = n and self.sheet or self.frame
            for _, c in ipairs(self.children) do
                if c ~= self.action and c ~= self.footer then
                    c.frame:SetParent(self.content)
                end
            end
            K.RequestLayout(self)
        end,
        --- Scrolls the cut body by `n` lines, down when positive.
        ScrollLines = function(self, n)
            if not self.lineH then
                return -- not laid out yet
            end
            self.scroll = min(self.scrollMax, max(0, self.scroll + n * self.lineH))
            if self.view then
                self.view:SetVerticalScroll(self.scroll)
                self.fade:SetShown(self.scroll < self.scrollMax)
                if self.barred then
                    self.slider:SetValue(self.scroll) -- it tells OnValueChanged: the same place, so nothing more
                end
            end
        end,
        --- Scrolls the cut body no further than it takes to see `frame`, something in it, and `room` under it.
        ScrollTo = function(self, frame, room)
            local top, bottom = frame:GetTop(), frame:GetBottom()
            if self.lineH and top and self.view:GetTop() then
                local over = top - self.view:GetTop()
                local under = self.view:GetBottom() - bottom + (room or 0)
                self:ScrollLines((over > 0 and -over or max(0, min(under, -over))) / self.lineH)
            end
        end,
        --- A widget under the body, outside its scroll; released with the card.
        SetFooter = function(self, widget)
            dropChild(self, self.footer)
            self.footer = widget
            if widget then
                self:AddChild(widget)
                widget.frame:SetParent(self.frame)
            else
                K.RequestLayout(self)
            end
        end,
        OnTokenData = function(self)
            self:SetSummary(self.summary)
            self.title:SetText((Resolve(self.rawTitle, self)))
            self.blurb:SetText((Resolve(self.rawBlurb, self)))
            K.RequestLayout(self)
        end,
        --- Where a mark of this height begins, from the title's top (no header bar).
        MarkY = function(self, height)
            return max(-self.over, (self.line - height) / 2)
        end,
        Measure = function(self, width)
            local s, px = self.style, K.px
            local bar = K.Theme.size.header
            if self.collapsed then
                self.solvedW = width
                return bar
            end
            local bw = s.border and s.border.size * (px or 1) or 0
            local pad = K.Edges(s.padding, self.edgeScratch)
            local inner = max(0, width - 2 * bw - pad[2] - pad[4])
            local iw = self.info and INFO.size + GAP or 0 -- the "i" takes its room from the title row's right end
            local a = self.action
            local aw = a and a:MinWidth() or 0
            local ah = a and a:CachedMeasure(aw) or 0
            local tw = inner - iw - (aw > 0 and aw + GAP or 0)
            local th = textHeight(self.title, tw)
            -- the marks (the action, the "i") stand on the middle of the title's first line and reach into the space over and under
            -- it, up to the bevel: title and content stand where they do without them, unless a mark needs more
            local mark, clear = max(ah, self.info and INFO.size or 0), K.Space("xs")
            local head = th > 0 and th or mark
            self.line = th > 0 and min(th, K.TextHeight("0", "GameFontNormal", 100)) or mark
            self.over = max(0, pad[1] - (s.backdrop and K.Theme.backdrop[s.backdrop].inset or 0))
            local low = self:MarkY(mark) + mark
            local beside = not self.collapsible and low + clear > head + K.Space("s")
            self.blurbW = beside and tw or inner -- ends before a mark that reaches its first line
            local bh = textHeight(self.blurb, self.blurbW)
            local hdr = head + (bh > 0 and (head > 0 and K.Space("s") or 0) + bh or 0)
            local kids = self:LayoutKids()
            local gap = type(s.gap) == "table" and K.Space(s.gap.row) or K.Space(s.gap)
            hdr = max(hdr, #kids > 0 and low + clear - gap or low)
            if hdr > 0 and #kids > 0 then
                hdr = hdr + gap
            end
            if self.collapsible then -- the bar, then the blurb inside the padding
                hdr = bar + (bh > 0 and bh + gap or 0)
            end
            self.hdr, self.head, self.aw, self.ah, self.inner = SnapUp(hdr, px), head, aw, ah, inner
            local _, h = K.Solve(s, width, kids, self.rects, px)
            self.solvedW, self.columnsUsed = width, self.rects.cols
            local body = h - pad[1] - pad[3] - 2 * bw
            self.lineH = max(1, K.TextHeight("0", "GameFontHighlight", 100)) -- divided by, and the client raises on a division by 0
            local shown = self.maxLines and min(self.fullLines and math.huge or body, self.maxLines * self.lineH)
                or body
            local f = self.footer
            self.footH = f and f:CachedMeasure(inner) or 0
            self.bodyH, self.bodyShown = body, shown
            return h + self.hdr - (body - shown) + (f and self.footH + gap or 0)
        end,
        Arrange = function(self, width, height)
            local s, px = self.style, K.px
            local bw = s.border and s.border.size * (px or 1) or 0
            local pad = K.Edges(s.padding, self.edgeScratch)
            local left, top = bw + pad[4], bw + pad[1]
            local folded = self.collapsed
            -- every pass while folded: AddChild, SetFooter and K.SetHidden show theirs; a card that never folds leaves them alone
            if folded or self.wasFolded then
                self.wasFolded = folded
                for _, c in ipairs(self.children) do
                    c.frame:SetShown(not folded and not c.kitHidden)
                end
            end
            self.blurb:SetShown(not folded)
            local right = width - bw - pad[2]
            if folded then
                self:DrawBox(width, height)
            else
                self:ArrangeKids(width, height, self.maxLines and -top or self.hdr)
                self.blurb:SetWidth(max(1, self.blurbW))
                local a = self.action
                if a then
                    local y = self.collapsible and max(0, (K.Theme.size.header - self.ah) / 2)
                        or top + self:MarkY(self.ah)
                    self:PlaceOver(a, self.aw, self.ah, right - self.aw, y)
                    right = right - self.aw - GAP
                end
            end
            local iw = self.info and not folded and INFO.size + GAP or 0
            self.infoIcon.frame:SetShown(iw > 0)
            if iw > 0 then
                local y = self.collapsible and (K.Theme.size.header - INFO.size) / 2 or top + self:MarkY(INFO.size)
                self:PlaceOver(self.infoIcon, INFO.size, INFO.size, right - INFO.size, y)
            end
            if self.collapsible then
                self:ArrangeBar(width, left, right - iw)
                at(self.blurb, self.frame, left, K.Theme.size.header)
            else
                at(self.title, self.frame, left, top)
                self.title:SetWidth(max(1, self.inner - iw - (self.aw > 0 and self.aw + GAP or 0)))
                at(self.blurb, self.frame, left, top + self.head + (self.head > 0 and K.Space("s") or 0))
            end
            self:ArrangeBody(left, top, folded)
        end,
        PlaceOver = function(self, w, width, height, x, y)
            at(w.frame, self.frame, x, y)
            w:KitPlace(width, height)
            w.frame:SetFrameLevel(self.bar:GetFrameLevel() + 1) -- over the bar, with all in it: its click is its own
        end,
        --- The header bar: the fold sign, the title, then on a folded card its summary and the issue mark.
        ArrangeBar = function(self, width, left, right)
            local bar, folded = K.Theme.size.header, self.collapsed
            at(self.bar, self.frame, 0, 0)
            self.bar:SetSize(width, bar)
            self.bar:Show()
            self.chevron:Draw(folded and FOLDED or OPEN) -- not SetOptions: every layout comes here
            self:PlaceOver(self.chevron, OPEN.size, OPEN.size, left, (bar - OPEN.size) / 2)
            self.chevron.frame:Show()
            local marked = folded and self.issue
            self.mark:SetShown(marked)
            if marked then
                right = right - K.Theme.size.issue
                at(self.mark, self.frame, right, (bar - K.Theme.size.issue) / 2)
                right = right - GAP
            end
            local x = left + OPEN.size + K.Space("s")
            local tw = min(self.title:GetUnboundedStringWidth() + 1, max(1, right - x))
            at(self.title, self.frame, x, (bar - textHeight(self.title, tw)) / 2)
            self.title:SetWidth(tw)
            local sw = right - x - tw - GAP
            local summary = folded and self.summary and sw > 0
            self.summaryFs:SetShown(summary and true or false)
            if summary then
                self.summaryFs:SetWidth(sw)
                at(self.summaryFs, self.frame, x + tw + GAP, (bar - self.summaryFs:GetStringHeight()) / 2)
            end
        end,
        --- The cut body's window and its fade, and the footer under the body.
        ArrangeBody = function(self, left, top, folded)
            local y = (self.hdr or 0) + top
            if self.view then
                self.view:SetShown(self.maxLines ~= nil and not folded)
            end
            if self.maxLines and not folded then
                at(self.view, self.frame, 0, y) -- as wide as the card: the children keep their places
                self.view:SetSize(self.frame.width, max(1, self.bodyShown))
                self.sheet:SetSize(self.frame.width, max(1, self.bodyH))
                K.PlaceFade(self.fade, self.view, self.frame.width, self.lineH, "bg")
                self.scrollMax = K.Over(self.bodyH, self.bodyShown, K.px)
                self.view:EnableMouseWheel(self.scrollMax > 0) -- nothing cut: the page scrolls
                if self.barred then
                    local slider = self.slider
                    slider:SetShown(self.scrollMax > 0)
                    slider:SetMinMaxValues(0, self.scrollMax)
                    slider.scrollStep = PAGE_WHEEL * self.lineH -- the template's arrows read it
                    slider:ClearAllPoints()
                    slider:SetPoint("TOPRIGHT", self.view, "TOPRIGHT", 0, -16)
                    slider:SetPoint("BOTTOMRIGHT", self.view, "BOTTOMRIGHT", 0, 16)
                    slider:SetFrameLevel(self.view:GetFrameLevel() + 2)
                end
                self:ScrollLines(0) -- a body that shrank scrolls back into view
            end
            if self.footer and not folded then
                local gap = type(self.style.gap) == "table" and K.Space(self.style.gap.row) or K.Space(self.style.gap)
                at(self.footer.frame, self.frame, left, y + self.bodyShown + gap)
                self.footer:KitPlace(self.inner, self.footH)
            end
        end,
    })
    w.title = fontString(w.frame, "GameFontNormal")
    tint(w.title, "gold")
    w.blurb = fontString(w.frame, "GameFontHighlightSmall")
    tint(w.blurb, "dim")
    w.bar = CreateFrame("Button", nil, w.frame)
    w.bar:Hide()
    w.bar:SetScript("OnClick", function()
        AceGUI:ClearFocus() -- as the icons and the stock buttons
        toggle(w)
    end)
    w.mark = w.frame:CreateTexture(nil, "ARTWORK")
    w.mark:SetSize(K.Theme.size.issue, K.Theme.size.issue)
    w.mark:SetTexture(MARK_TEX)
    w.summaryFs = fontString(w.frame, "GameFontHighlightSmall")
    w.summaryFs:SetWordWrap(false)
    tint(w.summaryFs, "dim")
    w.mark:Hide()
    w.summaryFs:Hide()
    return w
end)

-- Text: rich text with tokens, wrapping; words of it may answer the pointer --------------------------------------------
-- One rule for a |: what SetOptions takes is plain, with spans or without, so its | is drawn (the control escapes it);
-- what SetText takes is markup, whose | starts a code and is written || to be drawn.

-- draws the text as it was given; its links answer from here on (Info.lua, K.Zones)
local function drawText(self)
    K.LeaveZone(self) -- the word under the pointer may go
    local text, linked = self.raw, false
    if self.plain then
        for _, s in ipairs((self.tip or self.onOpen) and self.spans or {}) do
            linked = linked or s.key ~= nil
        end
        -- the spans' places are the text's before its tokens turn into names, so the names go into the markup
        text = K.ColorSpans(tostring(text or ""), self.spans, self.colors, { escape = true, links = linked })
    end
    self.shown = (Resolve(text, self))
    self.fs:SetText(self.shown)
    if linked or self.linked then
        self.linked = linked
        K.LinkText(self)
    end
    K.RequestLayout(self)
end

local function setText(self, text, plain, o)
    self.raw, self.plain, self.shown = text, plain, nil
    self.spans, self.colors, self.tip, self.onOpen = o.spans, o.colors, o.tip, o.onOpen
end
local MARKUP = {}

register("HekiliKitText", function()
    local w = K.NewWidget("HekiliKitText", {}, {
        OnAcquire = function(self)
            self:KitAcquire()
            setText(self, nil, false, MARKUP)
            self.linked, self.color = false, "text"
            self.fs:SetFontObject("GameFontHighlight")
            self.fs:SetNonSpaceWrap(false)
            self.fs:SetText("")
            tint(self.fs, "text")
        end,
        OnRelease = function(self)
            self:KitRelease()
            K.LeaveZone(self)
            if self.tipped then
                self:SetTip(nil)
            end
            setText(self, nil, false, MARKUP)
            if self.linked then
                self.linked = false
                K.LinkText(self)
            end
        end,
        --- Markup, tokens in it.
        SetText = function(self, text)
            setText(self, text, false, MARKUP)
            drawText(self)
        end,
        --- A plain text (tokens become names) in one table, each time: text, spans (K.ColorSpans', their places those of the text
        --- as given), colors = { [kind] = theme token }, tip, onOpen. A span with a key is a link when one of these two is there:
        --- hovered it shows tip(key), an info entry or a tooltip's; a left click calls onOpen(key). anywhere = true: a word longer
        --- than the line goes on in the next one (a calculation has no spaces), else the client cuts it.
        SetOptions = function(self, o)
            setText(self, o.text, true, o)
            self.fs:SetNonSpaceWrap(o.anywhere and true or false)
            drawText(self)
        end,
        --- The tooltip of the whole text (K.Tip's entry; nil: none).
        SetTip = function(self, tip)
            self.tipped = tip ~= nil
            K.Tip(self, tip)
            self.frame:EnableMouse(tip ~= nil)
            self.frame:SetScript("OnEnter", tip and function()
                self:Fire("OnEnter")
            end or nil)
            self.frame:SetScript("OnLeave", tip and function()
                self:Fire("OnLeave")
            end or nil)
        end,
        --- A colour token from the theme (default "text").
        SetColor = function(self, token)
            self.color = K.Color(token) and token or "text"
            tint(self.fs, self.color)
        end,
        SetFontObject = function(self, font)
            self.fs:SetFontObject(font or "GameFontHighlight")
            K.RequestLayout(self)
        end,
        OnTokenData = function(self)
            drawText(self)
        end,
        Measure = function(self, width)
            return textHeight(self.fs, width)
        end,
        MinWidth = function(self)
            local w = self.fs:GetUnboundedStringWidth()
            return w > 0 and ceil(w) + 1 or 0 -- the grid may take almost a pixel from its edges, and the last word would wrap
        end,
        Arrange = function(self, width)
            self.fs:SetWidth(max(1, width))
            if self.linked then -- it may stand in a list's row now, or no more
                K.LinkText(self)
            end
        end,
    })
    w.fs = fontString(w.frame, "GameFontHighlight")
    w.fs:SetPoint("TOPLEFT")
    return w
end)

-- Divider: a one-pixel line ----------------------------------------------------------------------------------------

register("HekiliKitDivider", function()
    local w = K.NewWidget("HekiliKitDivider", {}, {
        OnAcquire = function(self)
            self:KitAcquire()
        end,
        OnRelease = function(self)
            self:KitRelease()
        end,
        Measure = function()
            return K.px or 1
        end,
    })
    local t = w.frame:CreateTexture(nil, "ARTWORK")
    t:SetAllPoints(w.frame)
    local c = K.Color("line")
    t:SetColorTexture(c[1], c[2], c[3], 1)
    w.line = t
    return w
end)

-- Button: AceGUI's own inside, the client's red one ----------------------------------------------------------------

register("HekiliKitButton", function()
    local w = K.NewContainer("HekiliKitButton", "widget", {}, {
        OnAcquire = function(self)
            self:KitAcquire()
            self.raw, self.tw, self.disabled, self.accent = nil, nil, false, nil
            self:PauseLayout()
            local b = AceGUI:Create("Button")
            b:SetCallback("OnClick", function()
                self:Fire("OnClick")
            end)
            b:SetCallback("OnEnter", function()
                self:Fire("OnEnter")
            end)
            b:SetCallback("OnLeave", function()
                self:Fire("OnLeave")
            end)
            self.wrapWas = b.text:CanWordWrap() -- the pooled button's, given back on release
            b.text:SetWordWrap(true) -- narrower than its text (the narrowest window): two lines, never "..."
            self:AddChild(b)
            self.button = b
            self:ResumeLayout()
            K.Tip(self) -- why it is off, until the caller gives a tooltip
        end,
        OnRelease = function(self)
            self:KitRelease()
            self.button.text:SetWordWrap(self.wrapWas and true or false) -- pooled: a page's or another addon's next
            self.button.frame:SetMotionScriptsWhileDisabled(false)
            self.button, self.raw, self.tw, self.accent = nil, nil, nil, nil -- the button went back to its pool
            self:DrawAccent() -- its border comes home: that button's next user is another one
        end,
        SetText = function(self, text)
            self.raw = text
            local shown = Resolve(text, self)
            self.button:SetText(shown)
            -- its own font string's width (the template's font), measured once, not on every pass
            self.tw = max(BUTTON_MIN, self.button.text:GetUnboundedStringWidth() + BUTTON_INSET + 2)
            K.RequestLayout(self)
        end,
        --- The one button of a window that ends the work well: a gold border round it while it is on.
        SetAccent = function(self, on)
            self.accent = on and true or nil
            K.RequestLayout(self)
        end,
        DrawAccent = function(self)
            local w = self.frame.width
            K.MoveBorder(self.accentBorder, self.button and self.button.frame or self.frame)
            K.DrawBorder(
                self.accentBorder,
                w,
                self.frame.height,
                w and self.accent and not self.disabled and "gold" or nil
            )
        end,
        SetDisabled = function(self, disabled, reason)
            K.SetReason(self, disabled, reason)
            self.disabled = disabled and true or false
            self:DrawAccent()
            self.button:SetDisabled(disabled)
            self.button.frame:SetMotionScriptsWhileDisabled(disabled and true or false) -- its tooltip still shows (M11)
        end,
        OnTokenData = function(self)
            self:SetText(self.raw)
        end,
        Measure = function(self, width)
            if not self.tw or width >= self.tw then
                return 24
            end
            -- on the kit's measurer: the stock text's two anchors override SetWidth (review m1)
            local t = self.button.text
            return max(24, K.TextHeight(t:GetText(), t:GetFontObject(), width - BUTTON_INSET) + 10)
        end,
        MinWidth = function(self)
            return self.tw or BUTTON_MIN
        end,
        FitWidth = function(self)
            return self.tw or BUTTON_MIN
        end,
        Arrange = function(self, width, height)
            local f = self.button.frame
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 0, 0)
            self.button:SetHeight(height)
            self.button:SetWidth(width)
            self:DrawAccent()
        end,
    })
    w.accentBorder = K.NewBorder(w.frame)
    return w
end)

-- Icon: the one square icon button (an atlas, a texture file or a short text). Boxed it is the client's red button, whose template
-- gives it the pictures for up, down and off by itself; one that holds a state has our flat box. OnEnter/OnLeave and its tip work while it
-- is disabled too. A click takes the focus from a text box first, as a stock button's (the box may commit), then fires
-- OnClick(the widget that had the focus) ------------------------------------------------------------------------------

local ICON = 24
local BOX_PAD, BOX_FONT = 8, "GameFontHighlightSmall" -- a boxed one's
local CAP, CAP_H, FILE_W = 12, 22, 128 -- the red button's ends, its height, and its file's width (UIPanelButtonTemplate, SecureUIPanelTemplates.xml:39)
K.Metrics.ICON = ICON

--- The pencil, as options for a HekiliKitIcon: { icon, crop }, or { texture }, an old note, where the client has no such atlas.
function K.Pencil()
    local edit = K.Theme.signs.edit
    if C_Texture.GetAtlasInfo(edit.icon) then
        return { icon = edit.icon, crop = edit.crop }
    end
    return { texture = edit.texture }
end

--- The sign `name` (K.Theme.signs) on a button of the theme's size, as options for a HekiliKitIcon.
function K.Sign(name)
    local sign, tool = K.Theme.signs[name], K.Theme.tool
    local o = name == "edit" and K.Pencil() or { icon = sign.icon }
    o.size, o.hit, o.boxed = sign.size or tool.sign, tool.box, true
    return o
end

register("HekiliKitIcon", function()
    local w = K.NewWidget("HekiliKitIcon", {}, {
        OnAcquire = function(self)
            self:KitAcquire()
            self.boxW, self.over = nil, false
            self.frame:Show() -- its last user may have hidden it (an empty box's x)
            self:SetOptions({ size = ICON })
        end,
        OnRelease = function(self)
            self:KitRelease()
        end,
        --- `atlas` an atlas name (check it exists on the client: a wrong name draws nothing), `size` its square side.
        SetIcon = function(self, atlas, size)
            self:Draw({ icon = atlas, size = size })
        end,
        --- Everything in one table: icon (an atlas; crop: the part of each side left out), texture (a file) or text; size, the drawing's square side; hit, the
        --- button's own (nil: the drawing's); tip; disabled, and its reason; boxed: the client's red button round it, as wide as a
        --- `text` or a `label` behind the picture needs; on (boxed): it holds a state, true or false, and has a flat box, gold
        --- while it is on; fill: a colour token the whole box has, its picture dark on it, its text light.
        SetOptions = function(self, o)
            self:Draw(o)
            self:Box(o.boxed, o.on, o.label, o.fill)
            self:SetDisabled(o.disabled, o.reason)
            K.Tip(self, o.tip)
        end,
        Draw = function(self, o)
            self.atlas, self.size = o.icon, o.size or ICON
            self.hit = o.hit or self.size
            local a, cut = o.crop and C_Texture.GetAtlasInfo(o.icon), o.crop
            if a then -- its file: one place in it, whatever SetAtlas would do with ours
                local x, y = (a.rightTexCoord - a.leftTexCoord) * cut, (a.bottomTexCoord - a.topTexCoord) * cut
                self.tex:SetTexture(a.file or a.filename)
                self.tex:SetTexCoord(a.leftTexCoord + x, a.rightTexCoord - x, a.topTexCoord + y, a.bottomTexCoord - y)
            elseif o.icon then
                self.tex:SetAtlas(o.icon, false, nil, true) -- whole: a file before it left its own coordinates
            elseif o.texture then
                self.tex:SetTexture(o.texture)
                self.tex:SetTexCoord(0, 1, 0, 1) -- an atlas before it left its own
            end
            self.tex:SetShown(o.text == nil)
            self.fs:SetText(o.text or "")
            K.RequestLayout(self)
        end,
        Box = function(self, boxed, on, label, fill)
            self.boxed, self.on, self.label, self.fill = boxed or false, on or false, label, fill
            self.red = self.boxed and on == nil and not fill
            self.labelFs:SetText(label or "")
            self.bg:SetShown(self.boxed and not self.red)
            for _, piece in ipairs(self.plate) do
                piece:SetShown(self.red)
            end
            self.frame:GetHighlightTexture():SetAlpha(self.red and 1 or 0)
            self.hl:SetShown(not self.red)
            if fill then -- a coloured block, no button: whole and without a border
                self.bg:SetAllPoints(self.frame)
            else
                K.FillBox(self.bg, self.frame)
            end
            self.hl:SetAllPoints(self.boxed and self.bg or self.hit ~= self.size and self.frame or self.tex)
            self:DrawRim()
            local c = K.Color(fill or self.on and "gold" or "box")
            self.bg:SetColorTexture(c[1], c[2], c[3], self.on and 0.18 or 1)
            self.fs:SetFontObject(boxed and not fill and BOX_FONT or "GameFontNormal")
            self:DrawWords()
            local ink = fill and 0 or 1
            self.tex:SetVertexColor(ink, ink, ink)
            local words = (self.label or boxed and self.fs:GetText() ~= "" and self.fs:GetText()) or nil
            self.wide = boxed
                and not fill
                and words
                and ceil(K.TextWidth(words, BOX_FONT)) + 1 + 2 * BOX_PAD + (label and self.size + GAP or 0)
            self.tex:ClearAllPoints()
            self:Press(false)
        end,
        DrawWords = function(self)
            local red = self.red and (self.disabled and "grey" or self.over and "lit" or "gold")
            tint(self.fs, red or self.fill and "text" or (self.on or not self.boxed) and "gold" or "dim")
            tint(self.labelFs, red or "text")
            local alpha = self.disabled and not red and 0.5 or 1
            self.fs:SetAlpha(alpha)
            self.labelFs:SetAlpha(alpha)
        end,
        -- the plate goes down by itself; the sign and the words go as far as the client moves a button's own text
        Press = function(self, down)
            local x, y = 0, 0
            if down and self.red and not self.disabled then
                x, y = self.frame:GetPushedTextOffset()
            end
            if self.label then
                self.tex:SetPoint("LEFT", self.frame, "LEFT", BOX_PAD + x, y)
            else
                self.tex:SetPoint("CENTER", self.frame, "CENTER", x, y)
            end
            self.fs:SetPoint("CENTER", x, y)
        end,
        SetDisabled = function(self, disabled, reason)
            K.SetReason(self, disabled, reason)
            self.disabled = disabled and true or false
            self.frame:SetEnabled(not self.disabled)
            self:DrawRim()
            self:DrawWords()
            self:Press(false)
            self.tex:SetDesaturated(self.disabled)
            self.tex:SetAlpha(self.disabled and 0.5 or 1)
        end,
        DrawRim = function(self)
            local color = self.on and "gold" or self.disabled and K.Theme.look.off.edge or "line"
            local flat = self.boxW and self.boxed and not self.red and not self.fill
            K.DrawBorder(self.edges, self.boxW, self.boxH, flat and color or nil)
        end,
        Measure = function(self)
            return self.hit
        end,
        MinWidth = function(self)
            return self.wide or self.hit
        end,
        FitWidth = function(self)
            return self.wide or self.hit
        end,
        Arrange = function(self, width, height)
            local side = max(1, min(width, height) - self.hit + self.size)
            self.tex:SetSize(side, side)
            self.boxW, self.boxH = width, height
            self:DrawRim()
            -- The ends as much wider as the button is higher (the client's UIPanelButtonHeightScaledMixin); what two of them have no room
            -- for goes from their inner sides: the corners stay whole.
            local scale = max(height, 1) / CAP_H -- the client raises on a division by 0
            local wide = min(CAP * scale, width / 2)
            local part = wide / scale / FILE_W
            for i, piece in ipairs(self.plate) do
                if i < 3 then
                    piece:SetWidth(wide)
                    piece:SetTexCoord(i == 1 and 0 or 0.625 - part, i == 1 and part or 0.625, 0, 0.6875)
                end
            end
        end,
    }, "Button", "UIPanelButtonTemplate")
    local f = w.frame
    w.plate = { f.Left, f.Right, f.Middle } -- none on a client whose template is another one
    f:SetMotionScriptsWhileDisabled(true) -- the tooltip says why it is greyed
    w.edges, w.bg = K.NewBorder(f), f:CreateTexture(nil, "BACKGROUND")
    w.tex = f:CreateTexture(nil, "ARTWORK")
    w.tex:SetPoint("CENTER", f, "CENTER", 0, 0)
    w.labelFs = fontString(f, BOX_FONT)
    w.labelFs:SetPoint("LEFT", w.tex, "RIGHT", GAP, 0)
    w.fs = fontString(f, "GameFontNormal")
    w.fs:SetPoint("CENTER")
    w.hl = f:CreateTexture(nil, "HIGHLIGHT")
    w.hl:SetColorTexture(1, 1, 1, 0.15)
    f:SetScript("OnClick", function()
        if not w.disabled then
            local focused, act = AceGUI.FocusedWidget, w.events.OnClick
            AceGUI:ClearFocus()
            if not w.disabled and w.events.OnClick == act then -- the commit may turn it off, or rebuild its row
                w:Fire("OnClick", focused)
            end
        end
    end)
    f:SetScript("OnEnter", function()
        w.over = true
        w:DrawWords()
        w:Fire("OnEnter")
    end)
    f:SetScript("OnLeave", function()
        w.over = false
        w:DrawWords()
        w:Fire("OnLeave")
    end)
    f:HookScript("OnMouseDown", function()
        w:Press(true)
    end)
    for _, up in ipairs({ "OnMouseUp", "OnShow" }) do -- the template's own go on: it, too, comes back up when it is shown again
        f:HookScript(up, function()
            w:Press(false)
        end)
    end
    return w
end)

-- Tool: that button as an AceConfig `execute` with an image, by its dialogControl. The option's `image` is a sign (K.Theme.signs), its
-- `desc` the tooltip, its `arg` why it is off. AceConfig puts one control right behind another and has the option's own idea of a width
-- and a picture's size: the frame is the theme's box and gap, whatever it says ----------------------------------------

local function nop() end

register("HekiliKitTool", function()
    return K.NewContainer(
        "HekiliKitTool",
        "container",
        { layout = "stack", direction = "row", justify = "start", wrap = false },
        {
            fixed = true,
            alignoffset = K.Theme.tool.box / 2 - 1, -- a drop-down's and a text box's box stands 1 under the line AceGUI gives them
            OnAcquire = function(self)
                self:KitAcquire()
                local tool = AceGUI:Create("HekiliKitIcon")
                tool:SetCallback("OnClick", function()
                    self:Fire("OnClick")
                end)
                self.tool = tool
                self:AddChild(tool)
            end,
            OnRelease = function(self)
                self:KitRelease()
                self.tool = nil
            end,
            SetImage = function(self, sign)
                local o = K.Sign(sign)
                function o.tip()
                    return self:GetUserData("option").desc
                end
                self.tool:SetOptions(o)
            end,
            SetImageSize = nop,
            SetLabel = nop,
            SetWidth = function(self)
                AceGUI.WidgetBase.SetWidth(self, K.Theme.tool.box + K.Space(K.Theme.tool.gap))
            end,
            SetDisabled = function(self, disabled)
                self.tool:SetDisabled(disabled)
            end,
            SetCustomData = function(self, why) -- after SetDisabled
                self.tool:SetDisabled(self.tool.disabled, why)
            end,
        }
    )
end)

-- Notice: the one banner style: lines, each with a sign in the tone's colour, and optional actions -------------------

local TONE = { -- tone -> its sign, its colour token
    info = { "|TInterface\\COMMON\\Indicator-Gray:0|t ", "text" },
    warning = { "|TInterface\\COMMON\\Indicator-Yellow:0|t ", "advanced" },
    error = { "|TInterface\\COMMON\\Indicator-Red:0|t ", "bad" },
}

register("HekiliKitNotice", function()
    return K.NewContainer(
        "HekiliKitNotice",
        "container",
        { layout = "grid", columns = 1, align = "center", gap = "m" },
        {
            OnAcquire = function(self)
                self:KitAcquire()
                self.raw, self.tone = nil, nil
                self.lines = AceGUI:Create("HekiliKitPage")
                self.lines:SetStyle({ gap = 0 })
                self:AddChild(self.lines)
            end,
            OnRelease = function(self)
                self:KitRelease()
                self.raw, self.tone, self.lines = nil, nil, nil
            end,
            --- `o`: text, tone ("info", "warning", "error"), action = { icon (an atlas) | text, tip, onClick }, or actions, a list of them.
            SetOptions = function(self, o)
                self.raw, self.tone = o.text, TONE[o.tone] and o.tone or "info"
                local rows, n = self.lines.children, 0
                for s in ((o.text or "") .. "\n"):gmatch("([^\n]*)\n") do
                    n = n + 1
                    if not rows[n] then
                        self.lines:AddChild(AceGUI:Create("HekiliKitText"))
                    end
                    rows[n]:SetText(TONE[self.tone][1] .. s)
                    rows[n]:SetColor(TONE[self.tone][2])
                end
                while rows[n + 1] do
                    AceGUI:Release(table.remove(rows))
                    K.RequestLayout(self.lines)
                end
                while self.children[2] do
                    AceGUI:Release(table.remove(self.children))
                end
                local columns = { "fill" } -- the text wraps, a button's word does not
                for i, a in ipairs(o.actions or { o.action }) do
                    local w = AceGUI:Create("HekiliKitIcon")
                    if a.icon then
                        w:SetIcon(a.icon, 16)
                    else
                        w:SetOptions({
                            text = a.text,
                            boxed = true,
                            hit = K.Theme.size.row,
                        })
                    end
                    w:SetCallback("OnClick", function()
                        a.onClick()
                    end)
                    K.Tip(w, a.tip)
                    self:AddChild(w)
                    columns[i + 1] = w:FitWidth()
                end
                self:SetStyle({ layout = "grid", columns = columns, align = "center", gap = "m" })
                K.RequestLayout(self)
            end,
        }
    )
end)

-- The field mixin: label, tooltip, advanced colour + cog + edge, changed marker, disabled ---------------------------

local Field = {}
K.Field = Field

function Field:FieldAcquire()
    self.rawLabel, self.tipText, self.tipFooter, self.changedText = nil, nil, nil, nil
    self.advanced, self.disabled, self.resolvedLabel, self.noLabelRoom = false, false, "", nil
    self.form, self.issue, self.issueTone = nil, nil, nil
    self.actions, self.actionIcons, self.actionCount = nil, {}, 0
    self.label:SetText("")
    self.label:Show()
    tint(self.label, "text")
    self.issueFs:SetText("")
    self.issueFs:Hide()
    self.edge:Hide()
end

-- A form row (12b): the label in its own column, the control in the field column, icon actions right of it, and the
-- issue slot kept under it, all at the theme's sizes, so every row of a form has the same height and columns whatever
-- its control. A control takes part by placing itself in a rectangle (LeafPlace).

--- Lays the field out as a form row; to be set once, before the first layout: off again leaves its actions and issue drawn.
function Field:SetForm(on)
    self.form = on and true or nil
    K.RequestLayout(self)
end

--- Icon buttons right of the control, in a form row only: { icon (an atlas) or text, tip, disabled, reason,
--- onClick = function(value) } each. A disabled field's are off too.
function Field:SetActions(list)
    for i, icon in ipairs(self.actionIcons) do
        dropChild(self, icon)
        self.actionIcons[i] = nil
    end
    self.actions, self.actionCount = list, list and #list or 0
    local hit = K.Theme.size.action
    for i, a in ipairs(list or {}) do
        local icon = AceGUI:Create("HekiliKitIcon")
        icon:SetOptions({ icon = a.icon, text = a.text, size = hit - 8, hit = hit, tip = a.tip })
        icon:SetCallback("OnClick", function()
            if a.onClick then
                a.onClick(self.value)
            end
        end)
        self:AddChild(icon)
        self.actionIcons[i] = icon
    end
    self:GateActions()
    K.RequestLayout(self)
end

function Field:GateActions()
    for i, icon in ipairs(self.actionIcons) do
        local a = self.actions[i]
        icon:SetDisabled(self.disabled or a.disabled, a.disabled and a.reason or self.reason)
    end
end

--- One line in the issue slot, "error" (default) or "warning"; nil clears it. The row keeps its height either way.
function Field:SetIssue(text, tone)
    self.issue, self.issueTone = text, text and (tone or "error") or nil
    self.issueFs:SetText(text and (Resolve(text, self)) or "")
    tint(self.issueFs, tone == "warning" and "advanced" or "bad")
end

-- a narrow form takes from the box first, down to its minimum, then from the name, never from the actions
local LABELLED = { { width = "label", min = 1 }, { width = "field", min = CHOICE_MIN } }
local UNLABELLED = { "fill" }

--- The label's and the field's columns, { x, w } each, of the form this row is in: the kit container it sits in. They are
--- the form's, the same for all its rows: one row's actions take their room from every row, and only a form with no name
--- at all has no label column (nil). The first row of a layout works them out (LayoutKids drops them), the others read.
function Field:FormColumns(width)
    local form = self.parent and self.parent.kit and self.parent or self -- a row on its own is its own form
    local cols = form.formColumns or {}
    if cols.width ~= width or form == self then
        local actions, labelled = self.actionCount, not self:Bare()
        for _, c in ipairs(form.children) do
            if c.form and not c.kitHidden then
                actions = max(actions, c.actionCount)
                labelled = labelled or not c:Bare()
            end
        end
        local spec = labelled and LABELLED or UNLABELLED
        spec[labelled and 3 or 2] = actions > 0 and actions * (K.Theme.size.action + GAP) - GAP or nil
        K.Columns(spec, width, GAP, cols, K.px)
        cols.width, cols.labelled, form.formColumns = width, labelled, cols
    end
    return cols.labelled and cols[1] or nil, cols[cols.labelled and 2 or 1]
end

function Field:FormHeight()
    return K.Theme.size.control + K.Theme.size.issue
end

function Field:FormWidth(label, field)
    return (self:Bare() and 0 or label + GAP) + field + self.actionCount * (K.Theme.size.action + GAP)
end

function Field:FormMinWidth()
    return self:FormWidth(K.Theme.size.label, K.Theme.size.field)
end

function Field:FormFitWidth()
    return self:FormWidth(self:EdgeOffset() + self:LabelMin(), CHOICE_MIN)
end

function Field:FormArrange(width, height)
    local S, off = K.Theme.size, self:EdgeOffset()
    local label, field = self:FormColumns(width)
    local x, right = field.x, field.x + field.w
    if self:Bare() then
        self.label:Hide()
        x = off
    else -- the edge takes its room from the name: the box stays in its column
        local lw = max(1, label.w - off)
        self.label:Show()
        self.label:SetWidth(lw)
        at(self.label, self.frame, off, max(0, (S.control - textHeight(self.label, lw)) / 2))
    end
    local w = max(1, right - x)
    self:LeafPlace(x, w, S.control)
    for i, icon in ipairs(self.actionIcons) do
        at(icon.frame, self.frame, right + GAP + (i - 1) * (S.action + GAP), (S.control - S.action) / 2)
        icon:KitPlace(S.action, S.action)
    end
    self.issueFs:Show()
    at(self.issueFs, self.frame, x, S.control + 1)
    self.issueFs:SetWidth(w)
    self:DrawEdge(height)
end

--- A field that takes no room for its label (the label still titles the tooltip): a header row names it. A field
--- with no label at all takes none either.
function Field:Bare()
    return self.noLabelRoom or self.resolvedLabel == ""
end

function Field:SetBare(on)
    self.noLabelRoom = on and true or nil
    K.RequestLayout(self)
end

--- The field's name (tokens allowed); it wraps.
function Field:SetLabel(text)
    self.rawLabel = text
    self:RefreshLabel()
end

function Field:RefreshLabel()
    self.resolvedLabel = (Resolve(self.rawLabel, self))
    local s = (self.advanced and COG or "") .. self.resolvedLabel
    if self.changedText then
        s = s .. DOT .. (Resolve(self.changedText, self)) .. "|r"
    end
    self.label:SetText(s)
    tint(self.label, self.disabled and "dim" or self.advanced and "advanced" or "text")
    K.RequestLayout(self)
end

--- The tooltip's text under the name, and a dim last line (the caller's "Default: x").
function Field:SetTooltip(text, footer)
    self.tipText, self.tipFooter = text, footer
end

--- Advanced: orange name, a cog before it, an orange edge on the left.
function Field:SetAdvanced(on)
    self.advanced = on and true or false
    self:RefreshLabel()
end

--- Changed from its default: a gold dot after the name, then `text` (the caller's "default 40%"); nil hides it.
function Field:SetChanged(text)
    self.changedText = text or nil
    self:RefreshLabel()
end

--- Off (or on again); `reason` says why in the tooltip while it is off.
function Field:SetDisabled(disabled, reason)
    K.SetReason(self, disabled, reason)
    self.disabled = disabled and true or false
    self:LeafDisabled(self.disabled)
    self:GateActions()
    self:RefreshLabel()
end

function Field:OnTokenData()
    self:RefreshLabel()
end

--- The tooltip: the name, the value where the control cuts it (`value`: { full, spell, item }, or nil), then what SetTooltip gave, the
--- issue whole (the slot may cut it) and the dim last line.
function Field:ShowTooltip(value)
    if value or self.tipText or self.tipFooter or self.issue or self.reason then
        value = value or {}
        K.ShowTip(self.frame, {
            spell = value.spell,
            item = value.item,
            title = self.rawLabel ~= "" and self.rawLabel or nil, -- none: no empty first line
            full = value.full,
            text = self.tipText,
            issue = self.issue,
            warning = self.issueTone == "warning",
            footer = self.tipFooter,
        }, self.reason)
    end
end

--- The kit's tooltip, then AceGUI's OnEnter/OnLeave (AceConfigDialog shows its own tooltip from them).
function Field:HoverIn()
    self:ShowTooltip()
    self:Fire("OnEnter")
end

function Field:HoverOut()
    K.HideTip(self.frame)
    self:Fire("OnLeave")
end

function Field:EdgeOffset()
    return self.advanced and EDGE or 0
end

function Field:DrawEdge(height)
    if self.advanced then
        local px = K.px or 1
        local c = K.Color("advanced")
        self.edge:SetColorTexture(c[1], c[2], c[3], 1)
        self.edge:ClearAllPoints()
        self.edge:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 0, 0)
        self.edge:SetSize(2 * px, height)
        self.edge:Show()
    else
        self.edge:Hide()
    end
end

--- The narrowest the label goes beside its control: whole (no unit wider than it: review L5) and in at most two
--- lines. Measured with the label's own font string, cached per text.
function Field:LabelMin()
    local fs = self.label
    local text = fs:GetText() or ""
    if self.lmText == text then
        return self.lm
    end
    local nat = fs:GetUnboundedStringWidth()
    local widest = K.WidestUnit(text, fs:GetFontObject())
    local lo, hi = max(widest, nat / 2), max(widest, nat / 2 + widest) -- greedy wrap fits two lines at hi
    local one = textHeight(fs, nat + 1)
    if one > 0 and textHeight(fs, lo) > 2 * one + 0.5 then
        for _ = 1, 8 do
            local mid = (lo + hi) / 2
            if textHeight(fs, mid) > 2 * one + 0.5 then
                lo = mid
            else
                hi = mid
            end
        end
        lo = hi
    end
    self.lmText, self.lm = text, floor(min(nat, lo)) + 1
    return self.lm
end

--- The label's width beside a control of minimum width `ctrl`: the row's share when the label fits in it, more when
--- it needs more (never under LabelMin), never so much the control falls under its minimum.
function Field:LabelWidth(avail, ctrl)
    return min(max(floor(avail * LABEL_SHARE), self:LabelMin()), avail - GAP - ctrl)
end

--- Label beside a control of minimum width `ctrl` (else the label goes above it).
function Field:FitsOneLine(avail, ctrl)
    return avail >= self:LabelMin() + GAP + ctrl
end

-- Hooks a stock leaf's hover to the field's tooltip.
local function hover(self, leaf)
    leaf:SetCallback("OnEnter", function()
        self:HoverIn()
    end)
    leaf:SetCallback("OnLeave", function()
        self:HoverOut()
    end)
end

-- what a form row answers in place of the control's own
local FORM = { Measure = "FormHeight", Arrange = "FormArrange", MinWidth = "FormMinWidth", FitWidth = "FormFitWidth" }

--- A field control on a bare frame: `methods` its own (LeafPlace(x, w, h), its control in a rectangle at the row's top;
--- LeafDisabled(on); Measure, Arrange... for outside a form), over the field mixin.
local function newField(typeName, methods)
    local w = K.NewContainer(typeName, "field", {}, methods)
    for name, inForm in pairs(FORM) do
        local own = w[name]
        w[name] = function(self, a, b)
            if self.form then
                return self[inForm](self, a, b)
            end
            return own(self, a, b)
        end
    end
    for k, v in pairs(Field) do
        if w[k] == nil then
            w[k] = v
        end
    end
    w.label = fontString(w.frame, "GameFontHighlight")
    w.issueFs = fontString(w.frame, "GameFontHighlightSmall")
    w.issueFs:SetWordWrap(false) -- one line: the slot is one line high
    w.edge = w.frame:CreateTexture(nil, "ARTWORK")
    w.edge:Hide()
    w.frame:EnableMouse(true)
    w.frame:SetScript("OnEnter", function()
        w:HoverIn()
    end)
    w.frame:SetScript("OnLeave", function()
        w:HoverOut()
    end)
    return w
end
K.NewField = newField

-- Toggle: the stock CheckBox (no label of its own) and the kit's wrapping label --------------------------------------

register("HekiliKitToggle", function()
    local w = newField("HekiliKitToggle", {
        OnAcquire = function(self)
            self:KitAcquire()
            self:FieldAcquire()
            self.value, self.tri, self.desc, self.image = false, false, nil, nil
            self.descFs:SetText("")
            self.descFs:Show()
            self.imageTex:Hide()
            self:PauseLayout()
            local cb = AceGUI:Create("CheckBox")
            cb:SetLabel("")
            cb:SetCallback("OnValueChanged", function(_, _, v)
                self.value = self:Coerce(v)
                self:Fire("OnValueChanged", self.value)
            end)
            hover(self, cb)
            self:AddChild(cb)
            self.cb = cb
            self:ResumeLayout()
        end,
        OnRelease = function(self)
            self:KitRelease()
            self.cb.frame:SetMotionScriptsWhileDisabled(false) -- pooled: AceConfigDialog's own checkbox stays stock
            self.cb = nil
            self.item, self.shown = nil, nil -- a check-box grid's, on its cells
        end,
        --- A tri-state toggle keeps nil as its third value.
        Coerce = function(self, v)
            if self.tri and v == nil then
                return nil
            end
            return v and true or false
        end,
        SetValue = function(self, v)
            self.value = self:Coerce(v)
            self.cb:SetValue(self.value)
        end,
        SetTriState = function(self, tri)
            self.tri = tri and true or false
            self.cb:SetTriState(tri)
        end,
        SetType = function(self, kind) -- "checkbox" or "radio"
            self.cb:SetType(kind)
        end,
        --- The inline description under the label (an option's descStyle = "inline").
        SetDescription = function(self, text)
            self.desc = text
            self.descFs:SetText(text or "")
            K.RequestLayout(self)
        end,
        --- A small icon before the label.
        SetImage = function(self, image, ...)
            self.image = image
            if image then
                self.imageTex:SetTexture(image)
                if select("#", ...) >= 4 then
                    self.imageTex:SetTexCoord(...)
                else
                    self.imageTex:SetTexCoord(0, 1, 0, 1)
                end
                self.imageTex:Show()
            else
                self.imageTex:Hide()
            end
            K.RequestLayout(self)
        end,
        GetValue = function(self)
            return self.value
        end,
        LeafDisabled = function(self, disabled)
            self.cb:SetDisabled(disabled)
            self.cb.frame:SetMotionScriptsWhileDisabled(disabled) -- a disabled Button fires no OnEnter: the tooltip
        end,
        --- In a form row the box alone, in the field column (no image, no inline description: help is the tooltip's).
        LeafPlace = function(self, x, w, h)
            self.descFs:Hide()
            self.imageTex:Hide()
            at(self.cb.frame, self.frame, x, 0)
            self.cb:SetWidth(w)
            self.cb:SetHeight(h)
        end,
        LabelX = function(self)
            return self:EdgeOffset() + BOX + K.Space("s") + (self.image and BOX + K.Space("s") or 0)
        end,
        DescHeight = function(self, width)
            return self.desc and self.desc ~= "" and textHeight(self.descFs, width - self:LabelX()) or 0
        end,
        Measure = function(self, width)
            local x = self:LabelX()
            local d = self:DescHeight(width)
            return max(BOX, textHeight(self.label, width - x) + 10 + (d > 0 and d + 2 or 0))
        end,
        MinWidth = function(self)
            return self:LabelX() + self.label:GetUnboundedStringWidth()
        end,
        FitWidth = function(self)
            return self:LabelX() + self:LabelMin()
        end,
        Arrange = function(self, width, height)
            local off = self:EdgeOffset()
            local x = self:LabelX()
            local f = self.cb.frame
            at(f, self.frame, off, 0)
            self.cb:SetWidth(width - off) -- the whole row toggles
            self.cb:SetHeight(height)
            at(self.label, self.frame, x, 5)
            self.label:SetWidth(max(1, width - x))
            if self.image then
                at(self.imageTex, self.frame, off + BOX + K.Space("s"), 0) -- level with the box, at the row's top
                self.imageTex:SetSize(BOX, BOX)
            end
            if self.desc and self.desc ~= "" then
                at(self.descFs, self.frame, x, 5 + textHeight(self.label, width - x) + 2)
                self.descFs:SetWidth(max(1, width - x))
            end
            self:DrawEdge(height)
        end,
    })
    w.descFs = fontString(w.frame, "GameFontHighlightSmall")
    tint(w.descFs, "dim")
    w.imageTex = w.frame:CreateTexture(nil, "ARTWORK")
    return w
end)

-- Slider: the compact one-line row (label, slider, value box); the label goes above when the row is too narrow -------

local SliderBackdrop = { -- AceGUI's own slider art (AceGUIWidget-Slider.lua)
    bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
    edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
    tile = true,
    tileSize = 8,
    edgeSize = 8,
    insets = { left = 3, right = 3, top = 6, bottom = 6 },
}

-- The value box: leaving it commits what was typed, as Enter does (L2457); the stock EditBox has no focus-lost callback.
local function boxLeft(editbox)
    local w = editbox.hekiliSlider
    if not w or editbox:GetText() == w.shown then
        return
    end
    -- a disable, a hide or a release that takes the focus is not the player leaving: the old number back
    if w.disabled or not editbox:IsVisible() or AceGUI:IsReleasing(w) then
        editbox:SetText(w.shown)
    else
        w:CommitText(editbox:GetText())
    end
end

-- Escape puts the old number back, before the stock handler drops the focus (L2466): the number is not taken before the
-- player leaves the box. A text box's text (Input, Code) is taken with each key, so there Escape only leaves the box.
local function boxEscape(editbox)
    editbox:SetText(editbox.hekiliSlider.shown)
    editbox.hekiliEscape(editbox)
end

register("HekiliKitSlider", function()
    local w = newField("HekiliKitSlider", {
        OnAcquire = function(self)
            self:KitAcquire()
            self:FieldAcquire()
            self.lo, self.hi, self.step, self.value, self.percent = 0, 100, 1, 0, false
            local s = self.slider
            s:SetMinMaxValues(0, 100)
            s:SetValueStep(1)
            s:SetObeyStepOnDrag(true)
            s:EnableMouseWheel(false) -- the wheel scrolls the page (review 2.3)
            s:EnableMouse(true)
            s:SetAlpha(1)
            self:PauseLayout()
            local box = AceGUI:Create("HekiliKitBox")
            box:SetLabel("")
            box:DisableButton(true)
            box:SetCallback("OnEnterPressed", function(_, _, text)
                self:CommitText(text)
            end)
            hover(self, box)
            self:AddChild(box)
            self.box = box
            self:ResumeLayout()
            local eb = box.editbox
            if not eb.hekiliHooked then -- a hook cannot be removed
                eb:HookScript("OnEditFocusLost", boxLeft)
                eb.hekiliHooked = true
            end
            eb.hekiliSlider, eb.hekiliEscape = self, eb:GetScript("OnEscapePressed")
            eb:SetScript("OnEscapePressed", boxEscape)
            self:SetValue(0)
        end,
        OnRelease = function(self)
            self:KitRelease()
            local eb = self.box.editbox -- already back in its pool, which a grid's search has too: put its scripts back
            eb:SetScript("OnEscapePressed", eb.hekiliEscape)
            eb.hekiliSlider = nil
            self.box = nil
        end,
        --- The range and step (a step of 0: any value).
        SetSliderValues = function(self, lo, hi, step)
            self.lo, self.hi, self.step = lo or 0, max(lo or 0, hi or 0), step
            self.slider:SetMinMaxValues(self.lo, self.hi)
            local any = not (step and step > 0) -- a step of 0 or nil: any value, dragging snaps to nothing
            self.slider:SetValueStep(any and 0.01 or step)
            self.slider:SetObeyStepOnDrag(not any)
            self:SetValue(self.value)
        end,
        SetValue = function(self, v)
            v = K.SnapValue(v, self.lo, self.hi, self.step)
            self.value = v
            self.setting = true
            self.slider:SetValue(v)
            self.setting = false
            self:ShowNumber(v)
        end,
        --- Writes `v` in the box: the text a leave compares against.
        ShowNumber = function(self, v)
            self.shown = self:Display(v)
            self.box:SetText(self.shown)
        end,
        Display = function(self, v)
            if self.percent then -- the range is a fraction; the box shows a percentage
                return format("%s%%", floor(v * 10000 + 0.5) / 100)
            end
            return K.FormatValue(v, self.step) -- the number only (owner 11-30); the tooltip says the unit
        end,
        --- AceConfig's isPercent: the value is a fraction shown (and typed) as a percentage.
        SetIsPercent = function(self, percent)
            self.percent = percent and true or false
            self:SetValue(self.value)
        end,
        GetValue = function(self)
            return self.value
        end,
        --- Commits `v` (clamped, snapped): fires OnValueChanged when it differs from the value.
        Commit = function(self, v)
            v = K.SnapValue(v, self.lo, self.hi, self.step)
            local changed = v ~= self.value
            self:SetValue(v)
            if changed then
                self:Fire("OnValueChanged", v)
            end
            self:Fire("OnMouseUp", v) -- AceConfigDialog refreshes a range only on this
        end,
        CommitText = function(self, text)
            local n = tonumber(((text or ""):gsub(",", ".")):match("%-?%d*%.?%d+")) -- ".5" and "0,5" read as 0.5
            if n then
                self:Commit(self.percent and n / 100 or n)
            else
                self:SetValue(self.value)
            end
        end,
        LeafDisabled = function(self, disabled)
            self.slider:EnableMouse(not disabled)
            self.slider:SetAlpha(disabled and 0.5 or 1)
            self.box:SetDisabled(disabled)
        end,
        --- In a form row: the bar and its value box fill the field column.
        LeafPlace = function(self, x, w, h)
            at(self.slider, self.frame, x, (h - 15) / 2)
            self.slider:SetWidth(max(1, w - GAP - VALUE_W))
            at(self.box.frame, self.frame, x + w - VALUE_W, (h - ROW_H) / 2)
            self.box:SetWidth(VALUE_W)
        end,
        Measure = function(self, width)
            if self:Bare() then -- the bar and its box alone, as in a list's column
                return ROW_H
            end
            local avail = width - self:EdgeOffset()
            if self:FitsOneLine(avail, SLIDER_CTRL) then
                return max(ROW_H, textHeight(self.label, self:LabelWidth(avail, SLIDER_CTRL)) + 12)
            end
            return textHeight(self.label, avail) + K.Space("s") + ROW_H
        end,
        MinWidth = function(self)
            return self:EdgeOffset() + self.label:GetUnboundedStringWidth() + GAP + SLIDER_CTRL
        end,
        FitWidth = function(self) -- a pixel for rounding, as the drop-down's
            return self:EdgeOffset() + self:LabelMin() + GAP + SLIDER_CTRL + (K.px or 1)
        end,
        Arrange = function(self, width, height)
            self.label:SetShown(not self:Bare())
            if self:Bare() then
                return self:LeafPlace(0, width, height)
            end
            local off = self:EdgeOffset()
            local avail = width - off
            local y, x, lw
            self.oneLine = self:FitsOneLine(avail, SLIDER_CTRL)
            if self.oneLine then
                lw = self:LabelWidth(avail, SLIDER_CTRL)
                at(self.label, self.frame, off, 6)
                self.label:SetWidth(max(1, lw))
                x, y = off + lw + GAP, 0
            else
                at(self.label, self.frame, off, 0)
                self.label:SetWidth(max(1, avail))
                x, y = off, textHeight(self.label, avail) + K.Space("s")
            end
            at(self.slider, self.frame, x, y + (ROW_H - 15) / 2)
            self.slider:SetWidth(max(1, width - x - GAP - VALUE_W))
            at(self.box.frame, self.frame, width - VALUE_W, y)
            self.box:SetWidth(VALUE_W)
            self:DrawEdge(height)
        end,
    })
    local s = CreateFrame("Slider", nil, w.frame, "BackdropTemplate")
    s:SetOrientation("HORIZONTAL")
    s:SetHeight(15)
    s:SetHitRectInsets(0, 0, -10, 0)
    s:SetBackdrop(SliderBackdrop)
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    s:SetScript("OnValueChanged", function(_, v) -- a drag: the box follows, nothing is committed yet
        if not w.setting and w.box then
            w:ShowNumber(K.SnapValue(v, w.lo, w.hi, w.step))
        end
    end)
    s:SetScript("OnMouseUp", function() -- commit on release (review 2.3)
        if not w.disabled then
            w:Commit(s:GetValue())
        end
    end)
    s:SetScript("OnEnter", function()
        w:HoverIn()
    end)
    s:SetScript("OnLeave", function()
        w:HoverOut()
    end)
    w.slider = s
    return w
end)

-- Choice: the stock Dropdown (no label of its own); entries may carry tokens (icon + name) ---------------------------

-- adds an entry nobody can pick. As it opens, the stock drop-down sets a value on every entry it has, which these lack:
-- it would raise there, and mark no entry after it.
local function addLine(dd, key, text, itemType)
    dd:AddItem(key, text, itemType)
    local line = dd.pullout.items[#dd.pullout.items]
    line.SetValue = nop
    return line
end
K.Parts.addLine = addLine

-- AceGUI's open list is as wide as its box and cuts what is longer; and through the seam between its ground and its border shines what
-- it lies on. So while it is open it gets its width here, and a ground of ours under both.
local LIST_FRAME, LIST_BAR, LIST_GROUND = 24, 12, 8 -- the list's frame over and under its entries; its scroll bar; to its border's middle
local ENTRY_X, PITCH = 18, 16 -- where the stock entry's text begins, and from one entry to the next
local HEADING = K.Theme.heading
local ground, home
local spare = {} -- the bands headings had, for the next ones

-- where a texture of ours is while no list has it
local function homeFrame()
    home = home or CreateFrame("Frame")
    return home
end

local function entryTip(it)
    if it.userdata.cut then -- the window may be wider by now
        K.ShowTip(it.frame, { full = it.text:GetText() })
    end
end

local function entryTipOff(it)
    K.HideTip(it.frame)
end

local function headingOff(it)
    it.text:SetPoint("TOPLEFT", it.frame, "TOPLEFT", ENTRY_X, 0) -- its colour is set anew by the stock release
    local art = it.userdata.heading
    art:Hide()
    art:ClearAllPoints()
    art:SetParent(home)
    spare[#spare + 1] = art
    entryTipOff(it)
end

--- Adds a group's name to the list: over the entries' ticks, in the theme's gold on its band, until its release.
function K.Parts.addHeading(dd, key, text)
    local it = addLine(dd, key, text, "Dropdown-Item-Header")
    local art = tremove(spare) or K.NewHeading(homeFrame())
    it.userdata.heading = art
    it:SetCallback("OnRelease", headingOff) -- before anything of the pool's changes
    it:SetCallback("OnEnter", entryTip)
    it:SetCallback("OnLeave", entryTipOff)
    local x = ENTRY_X - HEADING.step
    it.text:SetPoint("TOPLEFT", it.frame, "TOPLEFT", x, 0)
    tint(it.text, HEADING.ink)
    art:SetParent(it.frame)
    K.LayHeading(art, it.frame, x, PITCH, 0)
end

-- the room over the headings: the stock list has placed its entries one under the other
local function makeRoom(pull)
    local more = 0
    for i, it in ipairs(pull.items) do
        more = more + (i > 1 and it.userdata.heading and K.HeadingRoom() or 0)
        if more > 0 then
            it:SetPoint("TOP", pull.itemFrame, "TOP", 0, -2 - (i - 1) * PITCH - more)
        end
    end
    if more > 0 then
        local all, high = pull.itemFrame:GetHeight() + more, min(pull.frame:GetHeight() + more, pull.maxHeight)
        local view = high - LIST_FRAME
        pull.frame:SetHeight(high)
        -- the stock list divides by the difference of the two, and the client raises on x / 0: a list that just fits is a unit lower
        -- than its view, out of the free room under its last entry
        local fits = abs(all - view) < 1
        pull.itemFrame:SetHeight(fits and view - 1 or all)
        if fits then -- as high as a list that scrolls, so no size change takes that one's bar and place away
            pull:SetScroll(0)
            pull:FixScroll()
        end
    end
end

local function windowOf(frame)
    local up = frame:GetParent()
    while up and up ~= UIParent do
        frame, up = up, up:GetParent()
    end
    return frame
end

--- The stock pull-out `pull` of the control's frame `box` has opened: as wide as its longest entry, at least `least` (nil: the box) and at
--- most the window; an entry that is longer still is whole in its tooltip (`userdata.cut`, for one with a tooltip of its own). The
--- client keeps it on the screen. listClosed when it closes: the pool gets it as it was.
local function listOpened(pull, box, least)
    least = least or box:GetWidth()
    makeRoom(pull)
    local chrome = DD_CHROME + (pull.itemFrame:GetHeight() + LIST_FRAME >= pull.frame:GetHeight() and LIST_BAR or 0)
    local most = max(least, windowOf(box):GetWidth())
    local width = least
    for _, it in ipairs(pull.items) do
        local need = ceil(it.text:GetUnboundedStringWidth()) + chrome - (it.userdata.heading and HEADING.step or 0)
        width = max(width, need)
        it.userdata.cut = need > most
        if it.userdata.cut and not it.events.OnEnter then
            it:SetCallback("OnEnter", entryTip)
            it:SetCallback("OnLeave", entryTipOff)
            it:SetCallback("OnRelease", entryTipOff) -- a rebuilt list lets its entries go while it is open
        end
    end
    pull:SetWidth(min(width, most))
    if not ground then
        ground = homeFrame():CreateTexture(nil, "BACKGROUND", nil, -8)
        ground:SetColorTexture(0, 0, 0, 1) -- as the list's own
    end
    ground:SetParent(pull.frame)
    ground:SetPoint("TOPLEFT", pull.frame, "TOPLEFT", LIST_GROUND, -LIST_GROUND)
    ground:SetPoint("BOTTOMRIGHT", pull.frame, "BOTTOMRIGHT", -LIST_GROUND, LIST_GROUND)
    ground:Show()
end
K.Parts.listOpened = listOpened

local function listClosed(pull)
    for _, it in ipairs(pull.items) do
        entryTipOff(it) -- a click takes the list away under the pointer
    end
    if ground and ground:GetParent() == pull.frame then -- else another has opened since
        ground:Hide()
        ground:ClearAllPoints()
        ground:SetParent(home)
    end
end
K.Parts.listClosed = listClosed

-- The two looks of a drop-down (owner 12-24), both with a text of ours, as large and on the side as in a text box:
-- metal, the client's own art, which shows by itself what the pointer does and that it is off; quiet, for rows full of them: that art
-- see-through, a box of ours with a small arrow under it. The stock frame keeps the mouse and is as it was before the pool gets it.
-- `right`: what the look has at the right of its text.
local PAD, ARROW, TEXT_GAP = 7, 10, 4
local RIGHT = { metal = 23 + TEXT_GAP, quiet = PAD + ARROW + TEXT_GAP }
K.Metrics.QUIET = 1 + PAD + RIGHT.quiet -- a quiet one is that much wider than its text
-- the art begins 3 in and 2 down in AceGUI's frame: moved out by that, it ends where the box beside it does
local ART_X, ART_Y = -15, 0
local OUT_X, OUT_Y = 3, 2

local function faceText(self)
    if not self.faceFs then
        self.faceFs = fontString(self.frame, "GameFontHighlight")
        self.faceFs:SetWordWrap(false)
    end
    return self.faceFs
end

local function newBox(self)
    local box = { edges = K.NewBorder(self.frame), bg = self.frame:CreateTexture(nil, "BACKGROUND") }
    K.LayInside(box.bg, "quiet")
    box.arrow = self.frame:CreateTexture(nil, "ARTWORK")
    box.arrow:SetAtlas("dropdown-hover-arrow")
    box.arrow:SetSize(ARROW, 6)
    return box
end

local function tintArt(dropdown, r, g, b)
    dropdown.Left:SetVertexColor(r, g, b)
    dropdown.Middle:SetVertexColor(r, g, b)
    dropdown.Right:SetVertexColor(r, g, b)
end

-- what it says and its state
local function drawFace(self)
    if not self.look then
        return -- not in use
    end
    local fs, wrong = self.faceFs, self.issue and not self.disabled
    fs:SetText(self.dd.text:GetText() or "")
    tint(fs, self.disabled and "dim" or wrong and "bad" or "text")
    if self.look == "metal" then
        if self.reddened ~= (wrong and true or false) then -- the client has no picture for it
            self.reddened = not self.reddened
            local c = K.Color("bad")
            tintArt(self.dd.dropdown, wrong and c[1] or 1, wrong and c[2] or 1, wrong and c[3] or 1)
        end
        return
    end
    local box = self.under
    box.arrow:SetDesaturated(self.disabled)
    box.arrow:SetAlpha(self.disabled and K.Theme.look.off.alpha or 1)
    local p = box.edges
    if p.w then -- once it is laid out
        K.DrawBorder(p, p.w, p.h, K.BorderColor(self.disabled, wrong), p.x, p.y)
    end
end

local function placeFace(self, x, y, w)
    at(self.dd.frame, self.frame, x, y)
    self.dd:SetWidth(w)
    local fs = self.faceFs
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", self.dd.frame, "LEFT", PAD, 0)
    fs:SetWidth(max(1, w - PAD - RIGHT[self.look]))
    if self.look == "quiet" then
        local box, i = self.under, K.Theme.border.inset
        at(box.bg, self.frame, x + i, y + i)
        box.bg:SetSize(max(1, w - 2 * i), ROW_H - 2 * i)
        K.DrawBorder(box.edges, w, ROW_H, K.BorderColor(self.disabled, self.issue), x, y)
        box.arrow:ClearAllPoints()
        box.arrow:SetPoint("RIGHT", box.bg, "RIGHT", i - PAD, 0)
    end
end

-- the width it shows `text` whole at
local function valueWidth(self, text)
    return ceil(K.TextWidth(text, "GameFontHighlight")) + 1 + PAD + RIGHT[self.look]
end

-- the look on the stock frame; nil: as AceGUI has it, for the pool
local function wear(self, look)
    local dd, fs = self.dd, faceText(self)
    local metal, quiet = look == "metal", look == "quiet"
    self.look = look
    dd.dropdown:SetAlpha(quiet and 0 or 1)
    dd.dropdown:SetPoint("TOPLEFT", dd.frame, "TOPLEFT", ART_X - (metal and OUT_X or 0), ART_Y + (metal and OUT_Y or 0))
    dd.text:SetAlpha(look and 0 or 1)
    fs:SetParent(metal and dd.dropdown or self.frame) -- over the art
    fs:SetShown(look ~= nil)
    if quiet and not self.under then
        self.under = newBox(self)
    end
    if self.under then
        self.under.bg:SetShown(quiet)
        self.under.arrow:SetShown(quiet)
        if not quiet then -- else it is drawn with the layout
            K.DrawBorder(self.under.edges)
        end
    end
    if self.reddened and not metal then
        self.reddened = false
        tintArt(dd.dropdown, 1, 1, 1)
    end
end

local function newChoice(typeName)
    return newField(typeName, {
        OnAcquire = function(self)
            self:KitAcquire()
            self:FieldAcquire()
            self.rawList, self.order, self.value, self.multi, self.itemType = nil, nil, nil, false, nil
            self.shownList, self.itemW = nil, nil -- a pooled widget's last list sizes nothing (review M1)
            self.items = {}
            self.reddened = false
            self:PauseLayout()
            local dd = AceGUI:Create("Dropdown")
            dd:SetLabel()
            dd:SetCallback("OnValueChanged", function(_, _, v, ...)
                if self.multi then
                    self.items[v] = (...) -- kept for a list rebuild
                else
                    self.value = v
                end
                drawFace(self)
                self:Fire("OnValueChanged", v, ...) -- multiselect: (key, checked)
            end)
            dd:SetCallback("OnOpened", function()
                listOpened(dd.pullout, dd.frame)
            end)
            dd:SetCallback("OnClosed", function()
                listClosed(dd.pullout)
                drawFace(self) -- several picked: the stock one writes them after it has told
                self:Fire("OnClosed")
            end)
            hover(self, dd)
            self:AddChild(dd)
            self.dd = dd
            wear(self, "metal")
            self:ResumeLayout()
        end,
        --- "metal", the client's own (as it comes), or "quiet", a dark box with a small arrow: where a row has many of them.
        SetLook = function(self, look)
            self.itemW = nil
            wear(self, look)
            drawFace(self)
            K.RequestLayout(self)
        end,
        --- The width it shows its value whole at.
        ValueWidth = function(self)
            return valueWidth(self, self.shownList and self.shownList[self.value] or "")
        end,
        ShowTooltip = function(self)
            local fs = self.faceFs
            Field.ShowTooltip(self, fs:IsTruncated() and { full = fs:GetText() } or nil)
        end,
        SetIssue = function(self, ...)
            Field.SetIssue(self, ...)
            drawFace(self)
        end,
        OnRelease = function(self)
            wear(self)
            self:KitRelease()
            self:LeafMotion(false) -- pooled: AceConfigDialog's own drop-down stays stock
            self.dd, self.rawList, self.order, self.itemType = nil, nil, nil, nil
            self.shownList, self.itemW = nil, nil
        end,
        --- `list` { [value] = text } (tokens allowed), `order` the values in order (nil: sorted by the dropdown); a
        --- K.DIVIDER in `order` draws a line there.
        SetList = function(self, list, order, itemType)
            self.rawList, self.order, self.itemType = list, order, itemType
            self:RefreshList()
        end,
        RefreshList = function(self)
            local shown = {}
            for k, v in pairs(self.rawList or {}) do
                shown[k] = (Resolve(v, self))
            end
            local was = self.itemW -- measured by a layout: entries of another width lay it out again (review M1)
            self.shownList, self.itemW = shown, nil
            local divided = false
            for _, k in ipairs(self.order or {}) do
                divided = divided or k == K.DIVIDER
            end
            if divided then -- (presets) a line between groups of entries: the stock item list, one entry at a time
                self.dd:SetList({}, {}, self.itemType)
                for _, k in ipairs(self.order) do
                    if k == K.DIVIDER then
                        addLine(self.dd, k, "", "Dropdown-Item-Separator"):SetDisabled(true)
                    else
                        self.dd:AddItem(k, shown[k], self.itemType)
                    end
                end
            else
                self.dd:SetList(shown, self.order, self.itemType)
            end
            if was and self:ItemWidth() ~= was then
                K.RequestLayout(self)
            end
            if self.multi then
                for k, v in pairs(self.items) do -- the rebuilt pull-out has lost its checkmarks
                    self.dd:SetItemValue(k, v)
                end
            else
                self.dd:SetValue(self.value)
            end
            drawFace(self)
        end,
        --- A multiselect drop-down: SetItemValue(key, checked) per entry, OnValueChanged(key, checked).
        SetMultiselect = function(self, multi)
            self.multi = multi and true or false
            self.dd:SetMultiselect(multi)
            drawFace(self)
        end,
        SetItemValue = function(self, key, value)
            self.items[key] = value
            self.dd:SetItemValue(key, value)
            drawFace(self)
        end,
        SetValue = function(self, v)
            self.value = v
            self.dd:SetValue(v)
            drawFace(self)
        end,
        GetValue = function(self)
            return self.value
        end,
        OnTokenData = function(self)
            self:RefreshLabel()
            self:RefreshList()
            local dd = self.dd
            if dd.open then -- it places its entries, which are new, only as it opens
                dd.pullout:Open("TOPLEFT", dd.frame, "BOTTOMLEFT", 0, 0)
            end
        end,
        LeafDisabled = function(self, disabled)
            self.dd:SetDisabled(disabled)
            drawFace(self)
            self:LeafMotion(disabled)
        end,
        --- A disabled Button fires no OnEnter unless told to: the tooltip over the drop-down too.
        LeafMotion = function(self, on)
            self.dd.button:SetMotionScriptsWhileDisabled(on)
            self.dd.button_cover:SetMotionScriptsWhileDisabled(on)
        end,
        LeafPlace = function(self, x, w, h)
            placeFace(self, x, (h - ROW_H) / 2, w)
        end,
        --- The widest entry's text plus the open list's own chrome, and the width the box shows each of them whole at.
        ItemWidth = function(self)
            if not self.itemW then
                local widest, whole = 0, 0
                for _, text in pairs(self.shownList or {}) do
                    widest, whole = max(widest, K.TextWidth(text, ITEM_FONT)), max(whole, valueWidth(self, text))
                end
                self.itemW, self.wholeW = widest + DD_CHROME, whole
            end
            return self.itemW, self.wholeW
        end,
        --- The drop-down's width beside its label: its longest entry whole, at least CHOICE_MIN; when that does not fit
        --- beside the label, the label goes above (SET-G).
        --- FitWidth is the width at which it goes beside, plus a pixel for rounding, so the grid drops a column first
        --- (L2476).
        Ctrl = function(self)
            local _, whole = self:ItemWidth()
            return max(CHOICE_MIN, whole)
        end,
        Measure = function(self, width)
            local avail = width - self:EdgeOffset()
            if self:Bare() then
                return ROW_H
            end
            if self:FitsOneLine(avail, self:Ctrl()) then
                return max(ROW_H, textHeight(self.label, self:LabelWidth(avail, self:Ctrl())) + 12)
            end
            return textHeight(self.label, avail) + K.Space("s") + ROW_H
        end,
        MinWidth = function(self)
            if self:Bare() then
                return self:EdgeOffset() + max(CHOICE_MIN, self:ItemWidth()) -- the open list's, and its own
            end
            return self:EdgeOffset() + max(self.label:GetUnboundedStringWidth() + GAP + CHOICE_MIN, self:Ctrl())
        end,
        FitWidth = function(self)
            if self:Bare() then
                return self:EdgeOffset() + CHOICE_MIN
            end
            return self:EdgeOffset() + self:LabelMin() + GAP + self:Ctrl() + (K.px or 1)
        end,
        Arrange = function(self, width, height)
            local off = self:EdgeOffset()
            local avail = width - off
            local x, y
            self.oneLine = self:FitsOneLine(avail, self:Ctrl())
            if self:Bare() then -- no label room (a header row names it): the drop-down takes the whole width
                self.label:Hide()
                x, y = off, 0
            elseif self.oneLine then
                self.label:Show()
                local lw = self:LabelWidth(avail, self:Ctrl())
                at(self.label, self.frame, off, 6)
                self.label:SetWidth(max(1, lw))
                x, y = off + lw + GAP, 0
            else
                self.label:Show()
                at(self.label, self.frame, off, 0)
                self.label:SetWidth(max(1, avail))
                x, y = off, textHeight(self.label, avail) + K.Space("s")
            end
            placeFace(self, x, y, max(1, width - x))
            self:DrawEdge(height)
        end,
    })
end
K.Parts.placeFace = placeFace
K.Parts.newChoice = newChoice -- SelectField is one too (Fields.lua)

register("HekiliKitChoice", function()
    return newChoice("HekiliKitChoice")
end)

-- Status: a coloured pill (its border and its text in the same colour token) ----------------------------------------------

local PILL_H, PILL_PAD, PILL_FONT = 18, 8, "GameFontHighlightSmall"

register("HekiliStatus", function()
    local w = K.NewWidget("HekiliStatus", {}, {
        OnAcquire = function(self)
            self:KitAcquire()
            self.text, self.tw, self.color = "", 0, "dim"
            self.fs:SetText("")
            tint(self.fs, "dim")
        end,
        OnRelease = function(self)
            self:KitRelease()
        end,
        SetText = function(self, text)
            self.text = text or ""
            self.fs:SetText(self.text)
            self.tw = K.TextWidth(self.text, PILL_FONT)
            K.RequestLayout(self)
        end,
        --- A colour token (unknown: dim): the border and the text.
        SetColor = function(self, token)
            self.color = K.Color(token) and token or "dim"
            tint(self.fs, self.color)
            K.RequestLayout(self)
        end,
        Measure = function()
            return PILL_H
        end,
        MinWidth = function(self)
            return self.tw + 2 * PILL_PAD
        end,
        Arrange = function(self, width, height)
            K.DrawBorder(self.edges, width, height, self.color)
            self.fs:SetWidth(max(1, width))
        end,
    })
    w.edges = K.NewBorder(w.frame)
    w.fs = w.frame:CreateFontString(nil, "OVERLAY", PILL_FONT)
    w.fs:SetPoint("CENTER", w.frame, "CENTER", 0, 0)
    w.fs:SetJustifyH("CENTER")
    w.frame:EnableMouse(true) -- the owner's tooltip: OnEnter / OnLeave
    w.frame:SetScript("OnEnter", function()
        w:Fire("OnEnter")
    end)
    w.frame:SetScript("OnLeave", function()
        w:Fire("OnLeave")
    end)
    return w
end)

-- Segmented: joined buttons, one of them picked; plain Button frames (the stock button cannot show "picked") ----------

local SEG_H, SEG_PAD, SEG_FONT = 22, 10, "GameFontHighlightSmall"

local function paintSegments(self)
    for i = 1, self.count do
        local b = self.buttons[i]
        local on = b.key == self.value
        local c = K.Color(on and "line" or "box")
        b.bg:SetColorTexture(c[1], c[2], c[3], 1)
        tint(b.text, self.disabled and "dim" or on and "gold" or "text")
    end
    if self.rimW then
        K.DrawBorder(self.edges, self.rimW, self.rimH, self.disabled and K.Theme.look.off.edge or "line")
    end
end

local function newSegment(self, i)
    local b = CreateFrame("Button", nil, self.frame)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.text = b:CreateFontString(nil, "OVERLAY", SEG_FONT)
    b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
    b:SetScript("OnEnter", function()
        self:Fire("OnEnter")
    end)
    b:SetScript("OnLeave", function()
        self:Fire("OnLeave")
    end)
    b:SetScript("OnClick", function(btn)
        if self.disabled or btn.key == self.value then
            return
        end
        self.value = btn.key
        paintSegments(self)
        self:Fire("OnValueChanged", btn.key)
    end)
    self.buttons[i] = b
    return b
end

register("HekiliSegmented", function()
    local w = K.NewWidget("HekiliSegmented", {}, {
        OnAcquire = function(self)
            self:KitAcquire()
            self.value, self.disabled, self.count, self.rimW = nil, false, 0, nil
            K.Tip(self)
            for _, b in ipairs(self.buttons) do
                b:Hide()
            end
        end,
        OnRelease = function(self)
            self:KitRelease()
        end,
        --- `list` { { key = k, text = shown }, ... } in order.
        SetList = function(self, list)
            self.count = #(list or {})
            for i = 1, self.count do
                local b = self.buttons[i] or newSegment(self, i)
                b.key = list[i].key
                b.text:SetText(list[i].text)
                b.tw = K.TextWidth(list[i].text, SEG_FONT) + 2 * SEG_PAD
                b:Show()
            end
            for i = self.count + 1, #self.buttons do
                self.buttons[i]:Hide()
            end
            paintSegments(self)
            K.RequestLayout(self)
        end,
        SetValue = function(self, key)
            self.value = key
            paintSegments(self)
        end,
        GetValue = function(self)
            return self.value
        end,
        SetDisabled = function(self, disabled, reason)
            K.SetReason(self, disabled, reason)
            self.disabled = disabled and true or false
            paintSegments(self)
        end,
        Measure = function()
            return SEG_H
        end,
        MinWidth = function(self)
            local n = 0
            for i = 1, self.count do
                n = n + self.buttons[i].tw
            end
            return n
        end,
        Arrange = function(self, width, height)
            local nat = self:MinWidth()
            local scale = (nat > width and nat > 0) and width / nat or 1 -- too narrow: every segment shrinks alike
            local x, inset = 0, K.Theme.border.inset
            for i = 1, self.count do
                local b = self.buttons[i]
                local x1 = x + b.tw * scale
                b.bg:SetPoint("TOPLEFT", b, "TOPLEFT", i == 1 and inset or 0, -inset) -- as K.FillBox does for them all
                b.bg:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", i == self.count and -inset or 0, inset)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", self.frame, "TOPLEFT", Snap(x, K.px), 0)
                b:SetSize(max(1, Snap(x1, K.px) - Snap(x, K.px)), height)
                x = x1
            end
            self.rim:SetFrameLevel((self.frame:GetFrameLevel() or 0) + 2)
            self.rimW, self.rimH = min(nat, width), height
            paintSegments(self)
        end,
    })
    w.rim = CreateFrame("Frame", nil, w.frame) -- over the buttons, whose fills would hide it
    w.rim:SetAllPoints(w.frame)
    w.buttons, w.edges = {}, K.NewBorder(w.rim)
    return w
end)

-- Check-box grid: the owner's items (icon + name + on/off) as check boxes on a fixed number of columns (style
-- `columns`), a search box that filters as you type, an optional segmented filter, a note and a count under it. Knows
-- nothing about what an item is: the owner passes items { key, text (plain: the search reads it), icon, value,
-- tooltip, color (a token) } and segments { key, text, match = function(item) (nil: every item) }. A filter change
-- hides cells and lays out once; nothing is rebuilt. Fires OnValueChanged(key, value), OnFilterChanged(query, segment).

local TOOL_H, SEARCH_W, SEARCH_MIN, GRID_FONT = 26, 220, 120, "GameFontHighlightSmall"

local function matches(self, item)
    if not K.Match(self.query, item.text) then
        return false
    end
    for _, s in ipairs(self.segments or {}) do
        if s.key == self.segment and s.match then
            return s.match(item) and true or false
        end
    end
    return true
end

local function countLine(self)
    local on = 0
    for _, item in ipairs(self.items) do
        if item.value then
            on = on + 1
        end
    end
    self.countText = self.countFormat and format(self.countFormat, on, #self.items) or nil
    self.countFs:SetText(self.countText or "")
    local cw = self.countText and self.countFs:GetUnboundedStringWidth() or 0
    if cw ~= self.cw then -- 9 -> 10: the note's room changes
        K.RequestLayout(self)
    end
end

-- shows the cells the filter keeps, then one layout
local function applyFilter(self)
    local n = 0
    for _, cell in ipairs(self.cells) do
        cell.shown = matches(self, cell.item)
        if cell.shown then
            n = n + 1
            cell.frame:Show()
        else
            cell.frame:Hide()
        end
    end
    self.emptyShown = n == 0
    self.emptyFs:SetText(self.emptyShown and self.emptyText or "")
    if self.search and self.query == "" then
        self.placeholder:Show()
    else
        self.placeholder:Hide()
    end
    K.RequestLayout(self)
end

local function newCell(self)
    local cell = AceGUI:Create("HekiliKitToggle")
    cell:SetCallback("OnValueChanged", function(_, _, v)
        cell.item.value = v
        countLine(self)
        self:Fire("OnValueChanged", cell.item.key, v)
    end)
    return cell
end

register("HekiliCheckGrid", function()
    local w = K.NewContainer(
        "HekiliCheckGrid",
        "container",
        { layout = "grid", columns = 3, gap = { row = "xs", column = "column" } },
        {
            OnAcquire = function(self)
                self:KitAcquire()
                self.items, self.cells = {}, {}
                self.query, self.segment, self.segments = "", nil, nil
                self.search, self.segmented, self.countFormat, self.countText = nil, nil, nil, nil
                self.emptyText, self.emptyShown, self.toolsH, self.cellsH, self.footH, self.cw = nil, false, 0, 0, 0, 0
                self.countFs:SetText("")
                self.noteFs:SetText("")
                self.emptyFs:SetText("")
                self.placeholder:SetText("")
                self.placeholder:Hide()
            end,
            OnRelease = function(self)
                self:KitRelease()
                self.items, self.cells, self.search, self.segmented, self.segments = nil, nil, nil, nil, nil
            end,
            --- The search box, `placeholder` shown in it while it is empty.
            SetSearch = function(self, placeholder)
                if not self.search then
                    local box = AceGUI:Create("HekiliKitBox")
                    box:SetLabel("")
                    box:DisableButton(true)
                    box:SetCallback("OnTextChanged", function(_, _, text)
                        self.query = text or ""
                        applyFilter(self)
                        self:Fire("OnFilterChanged", self.query, self.segment)
                    end)
                    self.search = box
                    self:AddChild(box)
                end
                self.placeholder:SetText(placeholder or "")
                applyFilter(self)
            end,
            --- The segmented filter: `segments` { { key, text, match }, ... }, `selected` a key.
            SetSegments = function(self, segments, selected)
                self.segments, self.segment = segments, selected
                if not self.segmented then
                    local s = AceGUI:Create("HekiliSegmented")
                    s:SetCallback("OnValueChanged", function(_, _, key)
                        self.segment = key
                        applyFilter(self)
                        self:Fire("OnFilterChanged", self.query, self.segment)
                    end)
                    self.segmented = s
                    self:AddChild(s)
                end
                self.segmented:SetList(segments)
                self.segmented:SetValue(selected)
                applyFilter(self)
            end,
            --- The filter the owner kept (a page built again): the search text and the segment.
            SetFilter = function(self, query, segment)
                self.query, self.segment = query or "", segment
                if self.search then
                    self.search:SetText(self.query)
                end
                if self.segmented then
                    self.segmented:SetValue(segment)
                end
                applyFilter(self)
            end,
            GetFilter = function(self)
                return self.query, self.segment
            end,
            --- format(fmt, items on, items) under the grid, on the right.
            SetCountFormat = function(self, fmt)
                self.countFormat = fmt
                countLine(self)
                K.RequestLayout(self)
            end,
            --- A line under the grid, on the left (a legend).
            SetNote = function(self, text)
                self.noteFs:SetText(text or "")
                K.RequestLayout(self)
            end,
            --- Shown when the filter keeps no item.
            SetEmptyText = function(self, text)
                self.emptyText = text
                applyFilter(self)
            end,
            --- The items, one cell each (cells are reused; extra ones go back to the pool).
            SetItems = function(self, items)
                self.items = items or {}
                local cells = self.cells
                for i = #cells, #self.items + 1, -1 do
                    dropChild(self, table.remove(cells, i))
                end
                local paused = self.LayoutPaused
                self.LayoutPaused = true -- AddChild lays out once at the end, not per cell
                for i, item in ipairs(self.items) do
                    local cell = cells[i]
                    if not cell then
                        cell = newCell(self)
                        cells[i] = cell
                        self:AddChild(cell)
                    end
                    cell.item = item
                    local hex = K.ColorCode(item.color)
                    cell:SetLabel(hex and (hex .. (item.text or "") .. "|r") or item.text or "")
                    cell:SetImage(item.icon)
                    cell:SetTooltip(item.tooltip)
                    cell:SetValue(item.value)
                end
                self.LayoutPaused = paused
                countLine(self)
                applyFilter(self)
            end,
            --- One item's value from the owner, in place.
            SetItemValue = function(self, key, value)
                for _, cell in ipairs(self.cells) do
                    if cell.item.key == key then
                        cell.item.value = value
                        cell:SetValue(value)
                    end
                end
                countLine(self)
            end,
            --- The keys of the cells the filter shows, in order.
            Shown = function(self)
                local out = {}
                for _, cell in ipairs(self.cells or {}) do
                    if cell.shown then
                        out[#out + 1] = cell.item.key
                    end
                end
                return out
            end,
            LayoutKids = function(self)
                local kids, kw, n = self.kids, self.kidWidgets, 0
                for _, cell in ipairs(self.cells) do
                    if cell.shown then
                        n = n + 1
                        kids[n], kw[n] = K.KidEntry(cell), cell
                    end
                end
                for i = n + 1, max(#kids, #kw) do
                    kids[i], kw[i] = nil, nil
                end
                return kids
            end,
            Measure = function(self, width)
                local px, gap = K.px, K.Space("m")
                -- the filter goes under the search when both do not fit on one line at their minimums
                local sw = self.segmented and self.segmented:MinWidth() or 0
                self.toolsStacked = (self.search and sw > 0 and width < SEARCH_MIN + GAP + sw) and true or false
                self.toolsH = (self.search or self.segmented) and (self.toolsStacked and 2 or 1) * TOOL_H + gap or 0
                local _, h = K.Solve(self.style, width, self:LayoutKids(), self.rects, px)
                self.solvedW, self.columnsUsed = width, self.rects.cols
                if self.emptyShown then
                    h = textHeight(self.emptyFs, width)
                end
                self.cellsH = h
                local cw = self.countText and self.countFs:GetUnboundedStringWidth() or 0
                local foot = max(textHeight(self.noteFs, width - (cw > 0 and cw + GAP or 0)), cw > 0 and 12 or 0)
                self.cw, self.footH = cw, foot > 0 and gap + foot or 0
                return SnapUp(self.toolsH + h + self.footH, px)
            end,
            Arrange = function(self, width, height)
                self:ArrangeKids(width, height, self.toolsH)
                local sw = self.segmented and min(self.segmented:MinWidth(), width) or 0
                local stacked = self.toolsStacked
                if self.search then
                    local bw = max(1, min(SEARCH_W, width - ((sw > 0 and not stacked) and sw + GAP or 0)))
                    at(self.search.frame, self.frame, 0, 0)
                    self.search:SetHeight(TOOL_H)
                    self.search:SetWidth(bw)
                    self.phFrame:SetFrameLevel((self.search.frame:GetFrameLevel() or 1) + 5)
                    at(self.phFrame, self.frame, 8, 0)
                    self.phFrame:SetSize(max(1, bw - 8), TOOL_H)
                end
                if self.segmented then
                    at(
                        self.segmented.frame,
                        self.frame,
                        stacked and 0 or width - sw,
                        (stacked and TOOL_H or 0) + (TOOL_H - SEG_H) / 2
                    )
                    self.segmented:KitPlace(sw, SEG_H)
                end
                at(self.emptyFs, self.frame, 0, self.toolsH)
                self.emptyFs:SetWidth(max(1, width))
                local y = self.toolsH + self.cellsH + (self.footH > 0 and K.Space("m") or 0)
                at(self.noteFs, self.frame, 0, y)
                self.noteFs:SetWidth(max(1, width - (self.cw > 0 and self.cw + GAP or 0)))
                self.countFs:ClearAllPoints() -- by its right edge: a wider count never runs off the grid
                self.countFs:SetPoint("TOPRIGHT", self.frame, "TOPLEFT", Snap(width, K.px), -Snap(y, K.px))
            end,
        }
    )
    w.countFs = fontString(w.frame, GRID_FONT)
    tint(w.countFs, "dim")
    w.noteFs = fontString(w.frame, GRID_FONT)
    tint(w.noteFs, "dim")
    w.emptyFs = fontString(w.frame, GRID_FONT)
    tint(w.emptyFs, "dim")
    w.phFrame = CreateFrame("Frame", nil, w.frame) -- over the search box; takes no mouse, so the box gets the click
    w.phFrame:EnableMouse(false)
    w.placeholder = w.phFrame:CreateFontString(nil, "OVERLAY", GRID_FONT)
    w.placeholder:SetPoint("LEFT", w.phFrame, "LEFT", 0, 0)
    tint(w.placeholder, "dim")
    return w
end)

-- Preset picker: a bare drop-down of named presets (the caller's entries; a K.DIVIDER in the order draws a line),
-- Save and Revert buttons and a menu icon (the caller's items), wrapping where the row is narrow. It holds no logic and
-- no strings: the caller gives the entries, the texts, what is enabled, and acts on OnValueChanged(name), OnSave,
-- OnRevert and OnMenu(key). The menu is the stock drop-down pull-out, released when it closes.

local MENU_W = 200 -- the stock pull-out's width

local function closeMenu(self)
    local p = self.pullout
    if p then
        p:Close() -- its OnClose releases it
    end
end

-- (review M1) a mouse press anywhere but the open menu or its icon closes it (the client's own drop-downs close on
-- GLOBAL_MOUSE_DOWN the same way); an item's click follows its press, so a press on the menu leaves it open
local function onPress(watch)
    local self = watch.obj
    local p = self.pullout
    if p and not p.frame:IsMouseOver() and not self.menu.frame:IsMouseOver() then
        closeMenu(self)
    end
end

local function openMenu(self)
    if self.pullout then
        return closeMenu(self)
    end
    local p = AceGUI:Create("Dropdown-Pullout")
    for _, it in ipairs(self.menuItems or {}) do
        local item
        if it.divider then
            item = AceGUI:Create("Dropdown-Item-Separator")
            item:SetDisabled(true)
        else
            item = AceGUI:Create("Dropdown-Item-Execute")
            item:SetText(it.text)
            item:SetDisabled(it.disabled)
            item:SetCallback("OnClick", function()
                self.picked = it.key -- fired once the pull-out has closed (the item closes it after this)
            end)
        end
        p:AddItem(item)
    end
    p:SetCallback("OnClose", function()
        listClosed(p)
        if self.pullout ~= p then
            return
        end
        self.pullout, self.open = nil, nil
        self.watch:UnregisterEvent("GLOBAL_MOUSE_DOWN")
        if AceGUI.FocusedWidget == self then
            AceGUI:ClearFocus() -- its ClearFocus finds the menu gone
        end
        local key = self.picked
        self.picked = nil
        AceGUI:Release(p)
        if key ~= nil then
            self:Fire("OnMenu", key)
        end
    end)
    self.pullout, self.open = p, true -- open: as the stock drop-down says it (Dialog's Escape)
    p:Open("TOPLEFT", self.menu.frame, "BOTTOMLEFT", 0, 0)
    listOpened(p, self.menu.frame, MENU_W)
    self.watch:RegisterEvent("GLOBAL_MOUSE_DOWN")
    AceGUI:SetFocus(self) -- another control taking the focus closes it (ClearFocus), as the stock drop-down's
end

register("HekiliPresetPicker", function()
    local w = K.NewContainer(
        "HekiliPresetPicker",
        "container",
        { layout = "stack", direction = "row", justify = "start", align = "center", gap = "m", wrap = true },
        {
            OnAcquire = function(self)
                self:KitAcquire()
                self.menuItems, self.pullout, self.picked = nil, nil, nil
                self:PauseLayout()
                local choice = AceGUI:Create("HekiliKitChoice")
                choice:SetBare(true)
                choice:SetCallback("OnValueChanged", function(_, _, v)
                    self:Fire("OnValueChanged", v)
                end)
                local save, revert = AceGUI:Create("HekiliKitButton"), AceGUI:Create("HekiliKitButton")
                save:SetCallback("OnClick", function()
                    self:Fire("OnSave")
                end)
                revert:SetCallback("OnClick", function()
                    self:Fire("OnRevert")
                end)
                local menu = AceGUI:Create("HekiliKitIcon")
                menu:SetOptions(K.Sign("menu"))
                menu:SetCallback("OnClick", function(_, _, focused)
                    if focused ~= self then -- else its menu was open, and losing the focus has closed it
                        openMenu(self)
                    end
                end)
                self:AddChild(choice)
                self:AddChild(save)
                self:AddChild(revert)
                self:AddChild(menu)
                self.choice, self.save, self.revert, self.menu = choice, save, revert, menu
                self:ResumeLayout()
            end,
            OnRelease = function(self)
                closeMenu(self)
                self:KitRelease()
                self.choice, self.save, self.revert, self.menu, self.menuItems = nil, nil, nil, nil, nil
            end,
            --- The texts: { label (the drop-down's tooltip title), tooltip, save, saveTip, revert, revertTip, menuTip }.
            SetTexts = function(self, t)
                self.choice:SetLabel(t.label)
                self.choice:SetTooltip(t.tooltip)
                self.save:SetText(t.save)
                self.revert:SetText(t.revert)
                K.Tip(self.save, t.saveTip)
                K.Tip(self.revert, t.revertTip)
                K.Tip(self.menu, t.menuTip)
            end,
            --- The entries ({ [name] = text }, `order` with K.DIVIDER where a line goes) and the selected one.
            SetPresets = function(self, list, order, value)
                self.choice:SetList(list, order)
                self.choice:SetValue(value)
            end,
            --- Whether Save and Revert act.
            SetState = function(self, canSave, canRevert)
                self.save:SetDisabled(not canSave)
                self.revert:SetDisabled(not canRevert)
            end,
            --- The menu: { key, text, disabled } each, or { divider = true }.
            SetMenu = function(self, items)
                self.menuItems = items
            end,
            GetValue = function(self)
                return self.choice:GetValue()
            end,
            SetValue = function(self, v)
                self.choice:SetValue(v)
            end,
            ClearFocus = closeMenu, -- AceGUI:SetFocus / ClearFocus (review M1)
            --- It wraps: as narrow as its widest control.
            FitWidth = function(self)
                local n = 0
                for _, c in ipairs(self.children) do
                    n = max(n, c:FitWidth() > 0 and c:FitWidth() or c:MinWidth())
                end
                return n
            end,
        }
    )
    w.frame:HookScript("OnHide", function()
        closeMenu(w) -- its window closed (Escape): as the stock drop-down's OnHide
    end)
    w.watch = CreateFrame("Frame", nil, w.frame)
    w.watch.obj = w
    w.watch:SetScript("OnEvent", onPress)
    return w
end)

-- Spec header: a full-width band; its left column (an icon, a title, then child controls) and a thin divider, then a
-- right column of labelled rows (a gold label, then its controls). The caller gives the content as data
-- (SetContent) and keeps all logic: the header only lays it out. Its fill is the theme's `band`, a darker one than the
-- cards under it, and its one border is a line along the bottom edge. Where the right column would not fit beside the
-- left one it goes under it (nothing truncates).

local HEAD_LEFT, HEAD_ICON, HEAD_FONT = 170, 36, "GameFontNormalLarge"
local HEAD_COLUMN = K.MergeStyle(nil, { layout = "stack", direction = "column", align = "stretch", gap = "s" })
local HEAD_ROW = K.MergeStyle(
    nil,
    { layout = "stack", direction = "row", align = "center", justify = "start", gap = "m", wrap = true }
)

-- a kit control's solver entries for `kids`, in `entries`
local function entriesOf(entries, kids)
    for i, c in ipairs(kids) do
        entries[i] = K.KidEntry(c)
    end
    for i = #kids + 1, #entries do -- a pooled header's earlier, longer list
        entries[i] = nil
    end
    return entries
end

-- The narrowest a row of controls shows whole: each at its fit width (its natural one when it has no fit), one gap between.
local function rowNeed(entries, gap)
    local sum = 0
    for i, e in ipairs(entries) do
        sum = sum + (e.fit > 0 and e.fit or e.width) + (i > 1 and gap or 0)
    end
    return sum
end

-- A row's controls take their natural width; when that is over `avail`, each one wider than its fit gives up the
-- excess (down to its fit): a long drop-down narrows before the spyglass beside it does.
local function squeeze(entries, gap, avail)
    local excess = -avail
    for i, e in ipairs(entries) do
        excess = excess + e.width + (i > 1 and gap or 0)
    end
    for _, e in ipairs(entries) do
        if excess <= 0 then
            return
        end
        if e.fit > 0 and e.width > e.fit then
            local cut = min(excess, e.width - e.fit)
            e.width, excess = e.width - cut, excess - cut
        end
    end
end

-- The left column's width: HEAD_LEFT, or what the icon and the title's widest word need.
local function leftNeed(self)
    return max(HEAD_LEFT, HEAD_ICON + GAP + (self.titleUnit or 0) + 1)
end

-- The widest right-column need: the widest label, one gap, the widest row at its fit widths.
local function rightNeed(self)
    local labelW, rowW = 0, 0
    for i, row in ipairs(self.rows) do
        labelW = max(labelW, self.rowLabels[i]:GetUnboundedStringWidth())
        rowW = max(rowW, rowNeed(entriesOf(row.entries, row.children), K.Space("m")))
    end
    return labelW, labelW + GAP + rowW
end

-- A line `w` by `h` at (x, y) of `frame`, in `token`'s colour; its numbers kept on `rec`.
local function line(t, frame, rec, x, y, w, h, token)
    local c = K.Color(token)
    t:SetColorTexture(c[1], c[2], c[3], 1)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
    t:SetSize(max(0, w), h)
    t:Show()
    rec.x, rec.y, rec.w, rec.h = x, y, w, h
end

-- The geometry at `width`, in the header's own coordinates (kept on self.geometry); returns the band's height.
local function headerMeasure(self, width)
    local s, px = self.style, K.px
    local pad = K.Edges(s.padding, self.edgeScratch)
    local gap, small, rowGap = K.Space(s.gap), K.Space("s"), K.Space("m")
    local inner = max(0, width - pad[2] - pad[4])
    local g = self.geometry or { leftY = {}, rowY = {} }
    self.geometry = g
    -- the left column: the icon and the title, then its controls under them
    local leftW = min(leftNeed(self), inner)
    local titleW = max(1, leftW - HEAD_ICON - GAP)
    local titleH = textHeight(self.titleFs, titleW)
    local head = max(HEAD_ICON, titleH)
    local _, listH = K.Solve(HEAD_COLUMN, leftW, entriesOf(self.leftEntries, self.left), self.rects, px)
    local leftH = head + (#self.left > 0 and small + listH or 0)
    -- the right column: the widest label, each row's controls beside it
    local labelW, need = rightNeed(self)
    local thick = px or 1
    local side = leftW + 2 * gap + thick
    local stacked = inner - side < need
    local rightW = stacked and inner or (inner - side)
    local controlsW = max(0, rightW - labelW - GAP)
    local y = 0
    for i, row in ipairs(self.rows) do
        squeeze(entriesOf(row.entries, row.children), rowGap, controlsW)
        local _, rh = K.Solve(HEAD_ROW, controlsW, row.entries, row.rects, px)
        row.labelH = textHeight(self.rowLabels[i], labelW + 1)
        row.h, row.y = max(rh, row.labelH), y
        y = y + row.h + (i < #self.rows and rowGap or 0)
    end
    local rightH = y
    local body = stacked and (leftH + (rightH > 0 and gap + rightH or 0)) or max(leftH, rightH)
    g.stacked, g.leftW, g.titleW, g.titleH, g.labelW = stacked, leftW, titleW, titleH, labelW
    g.iconX, g.iconY, g.titleX = pad[4], pad[1], pad[4] + HEAD_ICON + GAP
    g.headH, g.leftBottom = pad[1] + head, pad[1] + leftH
    g.dividerX = pad[4] + leftW + gap
    g.rightX = stacked and pad[4] or (g.dividerX + thick + gap)
    g.rightY = stacked and (g.leftBottom + gap) or pad[1]
    g.controlX = g.rightX + labelW + GAP
    g.dividerY = pad[1]
    local h = SnapUp(pad[1] + body + pad[3], px)
    g.dividerH = max(0, h - pad[1] - pad[3])
    self.solvedW = width
    return h
end

register("HekiliSpecHeader", function()
    local w = K.NewContainer("HekiliSpecHeader", "container", {
        layout = "stack",
        gap = "l",
        padding = "l",
        background = "band",
        border = false, -- the one border is the bottom line (Arrange)
    }, {
        OnAcquire = function(self)
            self:KitAcquire()
            self.geometry, self.titleUnit, self.leftEntries = nil, nil, {}
            self.titleFs:SetText("")
            self.icon:Hide()
            self.bottom:Hide()
            self.divider:Hide()
            self.borderSides = nil
            for _, fs in ipairs(self.rowLabels) do
                fs:SetText("")
                fs:Hide()
            end
        end,
        OnRelease = function(self)
            self:KitRelease()
        end,
        ReleaseChildren = function(self)
            self.left, self.rows, self.leftEntries = {}, {}, {}
            self.geometry = nil
            return K.Container.ReleaseChildren(self)
        end,
        --- The header's content: { icon = texture, title = text, left = { control, ... }, rows = { { label = text,
        --- children = { control, ... } }, ... } }. The controls are the caller's, made with AceGUI:Create; they are
        --- released with the header. Giving content again replaces the old.
        SetContent = function(self, content)
            self:ReleaseChildren()
            self.titleFs:SetText(content.title or "")
            self.titleUnit = K.WidestUnit(content.title or "", HEAD_FONT)
            if content.icon then
                self.icon:SetTexture(content.icon)
                self.icon:Show()
            else
                self.icon:Hide()
            end
            for i, c in ipairs(content.left or {}) do
                self:AddChild(c)
                self.left[i] = c
            end
            for i, r in ipairs(content.rows or {}) do
                local fs = self.rowLabels[i]
                if not fs then
                    fs = fontString(self.frame, "GameFontNormal")
                    fs:SetWordWrap(false)
                    tint(fs, "gold")
                    self.rowLabels[i] = fs
                end
                fs:SetText(r.label or "")
                fs:Show()
                local row = { children = {}, entries = {}, rects = {} }
                for j, c in ipairs(r.children or {}) do
                    self:AddChild(c)
                    row.children[j] = c
                end
                self.rows[i] = row
            end
            for i = #self.rows + 1, #self.rowLabels do
                self.rowLabels[i]:SetText("")
                self.rowLabels[i]:Hide()
            end
            K.RequestLayout(self)
        end,
        Measure = headerMeasure,
        MinWidth = function(self)
            local pad = K.Edges(self.style.padding, self.edgeScratch)
            local _, need = rightNeed(self) -- stacked: the right column is the wider need
            return max(leftNeed(self), need) + pad[2] + pad[4]
        end,
        FitWidth = function(self)
            return self:MinWidth()
        end,
        Arrange = function(self, width, height)
            if self.solvedW ~= width or self.dirty then
                self:Measure(width)
                self.solvedW = width
            end
            local g, px = self.geometry, K.px
            local f = self.frame
            at(self.icon, f, g.iconX, g.iconY)
            self.icon:SetSize(HEAD_ICON, HEAD_ICON)
            at(self.titleFs, f, g.titleX, g.iconY + (g.headH - g.iconY - g.titleH) / 2)
            self.titleFs:SetWidth(g.titleW)
            for i, c in ipairs(self.left) do
                local r = self.rects[i]
                g.leftY[i] = g.headH + K.Space("s") + r.y
                at(c.frame, f, g.iconX + r.x, g.leftY[i])
                c:KitPlace(r.w, r.h)
            end
            for i, row in ipairs(self.rows) do
                g.rowY[i] = g.rightY + row.y
                local label = self.rowLabels[i]
                at(label, f, g.rightX, g.rowY[i] + (row.h - row.labelH) / 2)
                label:SetWidth(g.labelW + 1)
                for j, c in ipairs(row.children) do
                    local r = row.rects[j]
                    at(c.frame, f, g.controlX + r.x, g.rowY[i] + r.y)
                    c:KitPlace(r.w, r.h)
                end
            end
            self:DrawBox(width, height) -- the band's fill (no border: style.border is false)
            local thick = px or 1
            line(self.bottom, f, self.bottomEdge, 0, height - thick, width, thick, "line")
            self.borderSides = "bottom"
            if g.stacked then
                self.divider:Hide()
                self.dividerEdge.w = thick
            else
                line(self.divider, f, self.dividerEdge, g.dividerX, g.dividerY, thick, g.dividerH, "line")
            end
        end,
    })
    w.left, w.rows, w.leftEntries, w.rowLabels = {}, {}, {}, {}
    w.bottomEdge, w.dividerEdge = {}, {}
    w.icon = w.frame:CreateTexture(nil, "ARTWORK")
    w.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) -- the spec icons' own margin
    w.bottom = w.frame:CreateTexture(nil, "BORDER")
    w.divider = w.frame:CreateTexture(nil, "BORDER")
    w.titleFs = fontString(w.frame, HEAD_FONT)
    w.titleFs:SetWordWrap(true)
    tint(w.titleFs, "gold")
    return w
end)

-- Tabs: a strip of tabs from data (SetTabs: { label, selected, marked, tooltip } each), left to right, wrapping onto
-- more rows where they do not fit (every label whole, never "..."); the selected tab in the cards' colour, the others
-- in the band's; a marked one (the caller says what it means) has a gold dot before its label; one line along the
-- strip's bottom. A click fires OnTabSelected(index): the caller keeps the state and rebuilds (review L8).

local TAB_X, TAB_Y = 10, 4
local MARK = "|TInterface\\COMMON\\Indicator-Yellow:0|t "

register("HekiliKitTab", function()
    local w = K.NewWidget("HekiliKitTab", {}, {
        OnAcquire = function(self)
            self:KitAcquire()
            self.selected, self.fill = false, nil
            self.label:SetText("")
            self.lit:Hide()
        end,
        OnRelease = function(self)
            self:KitRelease()
        end,
        SetTab = function(self, t)
            self.selected = t.selected and true or false
            self.label:SetFontObject(self.selected and "GameFontNormal" or "GameFontHighlight")
            self.label:SetText((t.marked and MARK or "") .. (t.label or ""))
            tint(self.label, self.selected and "gold" or "dim")
            self.fill = self.selected and "box" or "band"
            local c = K.Color(self.fill)
            self.bg:SetColorTexture(c[1], c[2], c[3], 1)
            K.RequestLayout(self)
        end,
        Measure = function(self, width)
            return SnapUp(textHeight(self.label, width - 2 * TAB_X) + 2 * TAB_Y, K.px)
        end,
        MinWidth = function(self) -- the label whole on one line
            return self.label:GetUnboundedStringWidth() + 2 * TAB_X + 1
        end,
        Arrange = function(self, width)
            at(self.label, self.frame, TAB_X, TAB_Y)
            self.label:SetWidth(max(1, width - 2 * TAB_X))
        end,
    }, "Button")
    local f = w.frame
    w.bg = f:CreateTexture(nil, "BACKGROUND")
    w.bg:SetAllPoints(f)
    local hl = f:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(f)
    hl:SetColorTexture(1, 1, 1, 0.08)
    w.lit = f:CreateTexture(nil, "BORDER")
    w.lit:SetAllPoints(f)
    local gold = K.Color("gold")
    w.lit:SetColorTexture(gold[1], gold[2], gold[3], 0.35)
    w.label = fontString(f, "GameFontHighlight")
    f:SetScript("OnClick", function()
        w:Fire("OnClick")
    end)
    f:SetScript("OnEnter", function()
        w:Fire("OnEnter")
    end)
    f:SetScript("OnLeave", function()
        w:Fire("OnLeave")
    end)
    return w
end)

register("HekiliKitTabs", function()
    local w = K.NewContainer(
        "HekiliKitTabs",
        "container",
        { layout = "stack", direction = "row", justify = "start", gap = "xs", wrap = true },
        {
            OnAcquire = function(self)
                self:KitAcquire()
                self.tabs = {}
                self.bottom:Hide()
            end,
            OnRelease = function(self)
                self:KitRelease()
                self.tabs = {}
            end,
            --- The tabs, as data: { { label = text, selected = bool, marked = bool, tooltip = text }, ... }. Giving
            --- them again replaces the old ones.
            SetTabs = function(self, list)
                self:ReleaseChildren()
                self.tabs = {}
                for i, t in ipairs(list) do
                    local tab = AceGUI:Create("HekiliKitTab")
                    tab:SetTab(t)
                    tab:SetCallback("OnClick", function()
                        self:Fire("OnTabSelected", i)
                    end)
                    K.Tip(tab, t.tooltip)
                    self:AddChild(tab)
                    self.tabs[i] = tab
                end
                K.RequestLayout(self)
            end,
            --- The tab the pointer is over, by its place; nil: none.
            Under = function(self)
                for i, tab in ipairs(self.tabs) do
                    if tab.frame:IsMouseOver() then
                        return i
                    end
                end
            end,
            --- Lights the tab `i` alone, as what a drag would land on; nil: none.
            Light = function(self, i)
                for n, tab in ipairs(self.tabs) do
                    tab.lit:SetShown(n == i)
                end
            end,
            Measure = function(self, width) -- the tabs' rows, then the bottom line
                return K.Container.Measure(self, width) + (K.px or 1)
            end,
            MinWidth = function(self) -- the widest tab: the others wrap
                local m = 0
                for _, t in ipairs(self.tabs) do
                    m = max(m, t:MinWidth())
                end
                return m
            end,
            Arrange = function(self, width, height)
                self:ArrangeKids(width, height, 0)
                local px = K.px or 1
                line(self.bottom, self.frame, self.bottomEdge, 0, height - px, width, px, "line")
            end,
        }
    )
    w.bottom = w.frame:CreateTexture(nil, "ARTWORK")
    w.bottomEdge = {}
    w.tabs = {}
    return w
end)
