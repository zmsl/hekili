local _, ns = ...
-- UI/Kit/Info.lua (APL editor plan, lane K2): what a word means, wherever it stands. The caller describes a topic once, as an
-- info entry; here are its lines (K.InfoLines) for the tooltip, the caret hint and the info window, the text whose words
-- answer the pointer (HekiliKitSpanText), and the window itself (K.Info.Open). None of them knows what a topic is.
-- An info entry: { title, kind, summary, details, example, see = { keys }, type, value, unit, spell | item, issue, warning,
-- footer }, all optional; `example` is plain text, the others may hold tokens and markup.
-- Text: "HekiliKitSpanText" is the kit's Text plus SetOptions({ text, spans, colors, tip, onOpen }). Its text is plain (a |
-- in it is drawn, tokens become names), its spans are K.ColorSpans' own, their positions those of the text as given. A
-- span with a key is a zone: hovered it shows tip(key), an info or a tooltip entry; a left click calls onOpen(key).

local K = ns.UIKit
local AceGUI = LibStub("AceGUI-3.0")
local CreateFrame = ns.Facade.CreateFrame
local Resolve = K.Resolve

local type, ipairs, tonumber, concat = type, ipairs, tonumber, table.concat

K.Info = {}

-- An entry's lines ---------------------------------------------------------------------------------------------------

local LINES = { -- role, colour token, only where there is room (the window), font there
    { "kind", "dim" },
    { "summary", "text" },
    { "details", "text", true },
    { "example", "link", true, "ChatFontNormal" },
    { "type", "dim" },
    { "value", "good" },
}

--- The lines of an info entry under its title, in order: { role, text, color (a theme token), font }. `brief`: without the
--- details and the example, as the tooltip and the caret hint show them.
function K.InfoLines(entry, brief)
    local out = {}
    for _, l in ipairs(LINES) do
        local text = entry[l[1]]
        if text ~= nil and not (brief and l[3]) then
            if l[1] == "example" then
                text = K.ColorSpans(text, nil, nil, { escape = true })
            elseif l[1] == "value" then
                text = entry.unit and text .. " " .. entry.unit or "" .. text
            end
            out[#out + 1] = { role = l[1], text = text, color = l[2], font = l[4] }
        end
    end
    return out
end

local function coloured(entry, out, sep)
    for _, l in ipairs(K.InfoLines(entry, true)) do
        out[#out + 1] = K.ColorCode(l.color) .. l.text .. "|r"
    end
    return out[1] and concat(out, sep)
end

--- An info entry as K.ShowTip takes it; a tooltip entry or a text goes through as it is.
function K.InfoTip(entry)
    local text = type(entry) == "table" and coloured(entry, {}, "\n")
    if not text then
        return entry
    end
    return {
        spell = entry.spell,
        item = entry.item,
        title = entry.title,
        text = text,
        issue = entry.issue,
        warning = entry.warning,
        footer = entry.footer,
    }
end

--- The kit's one tooltip call for an info entry (K.HideTip hides it).
function K.Info.Tooltip(owner, entry, reason)
    K.ShowTip(owner, K.InfoTip(entry), reason)
end

--- An info entry on one line, its title first.
function K.InfoHint(entry)
    return coloured(entry, { entry.title and K.ColorCode("gold") .. entry.title .. "|r" }, "  ") or ""
end

-- Words that answer the pointer ----------------------------------------------------------------------------------------

--- Makes `frame` answer for the zones of the texts on it: `w` has the `spans`, and `tip` and `onOpen` when it wants them.
--- Returns the function that closes a zone's tooltip: for when the words under the pointer go.
function K.Zones(frame, w)
    -- the tooltip's owner, at the zone's own place; it takes no mouse, so the pointer still reaches the zone
    local hover = CreateFrame("Frame", nil, frame)
    hover:EnableMouse(false)
    local function hide()
        K.HideTip(hover)
    end
    local function span(link)
        return w.spans and w.spans[tonumber(link:match("^kitspan:(%d+)$"))]
    end
    frame:EnableMouse(true)
    frame:SetHyperlinksEnabled(true)
    frame:SetScript("OnHyperlinkEnter", function(_, link, _, region, left, bottom, width, height)
        local s = span(link)
        local entry = s and w.tip and w.tip(s.key)
        hide()
        if entry then
            hover:ClearAllPoints()
            hover:SetPoint("BOTTOMLEFT", region, "BOTTOMLEFT", left, bottom)
            hover:SetSize(width, height)
            K.Info.Tooltip(hover, entry)
        end
    end)
    frame:SetScript("OnHyperlinkLeave", hide)
    frame:SetScript("OnHyperlinkClick", function(_, link, _, button)
        local s = button == "LeftButton" and span(link)
        if s and w.onOpen then
            hide()
            w.onOpen(s.key)
        end
    end)
    return hide
end

local newText = AceGUI.WidgetRegistry["HekiliKitText"] -- the kit's Text: the spans come on top of it

K.Parts.register("HekiliKitSpanText", function()
    local w = newText()
    w.type = "HekiliKitSpanText"
    local release = w.OnRelease
    local hide = K.Zones(w.frame, w)
    function w:OnRelease()
        hide()
        self.spans, self.colors, self.tip, self.onOpen = nil, nil, nil, nil
        release(self)
    end
    --- All of it in one call: text, spans, colors = { [kind] = theme token }, tip, onOpen. What is left out is off.
    function w:SetOptions(o)
        self.spans, self.colors, self.tip, self.onOpen = o.spans, o.colors, o.tip, o.onOpen
        self:SetText(o.text)
    end
    function w:SetText(text)
        hide()
        self.raw = text
        -- the spans' places are the text's before its tokens turn into names, so the names go into the markup
        local links = self.tip ~= nil or self.onOpen ~= nil
        local markup = K.ColorSpans(text or "", self.spans, self.colors, { escape = true, links = links })
        self.fs:SetText((Resolve(markup, self)))
        K.RequestLayout(self)
    end
    return w
end)

-- The info window ------------------------------------------------------------------------------------------------------

local BACK = { texture = "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up", size = 24 }
local MAX_LINES = 24 -- a longer topic scrolls in the window

local function add(box, typeName)
    local w = AceGUI:Create(typeName)
    box:AddChild(w)
    return w
end

--- Opens the window on topic `o.key` over `o.parent` (K.Dialog's rules) and returns its dialog. info = function(key) returns
--- an entry or nil; words = { back, see }, the way back's tooltip and the line over the links; width. A link to a topic with
--- no entry is not drawn. It changes nothing and only ever ends in onCancel(how), once: K.Dialog's own, or "unknown"
--- when the first topic has no entry (then it does not open).
function K.Info.Open(o)
    local first = o.info(o.key)
    if not first then
        if o.onCancel then
            o.onCancel("unknown")
        end
        return
    end
    local stack = {} -- the pages walked through, the one on show last
    local words, body, draw = o.words or {}, nil, nil

    -- an entry, its lines and those it links to, fetched before anything changes: the caller's `info` may raise
    local function visit(e)
        local page = { entry = e, lines = K.InfoLines(e), links = {} }
        for _, key in ipairs(e.see or {}) do
            local to = o.info(key)
            if to and to.title then
                page.links[#page.links + 1] = { key = key, entry = to }
            end
        end
        stack[#stack + 1] = page
        draw()
    end

    local function title(e)
        local row = add(body, "HekiliKitRow")
        row:SetStyle({ justify = "start", wrap = false })
        if #stack > 1 then
            local back = add(row, "HekiliKitIcon")
            back:SetOptions({ texture = BACK.texture, size = BACK.size, tip = words.back })
            back:SetCallback("OnClick", function()
                stack[#stack] = nil
                draw()
            end)
        end
        local t = add(row, "HekiliKitSpanText")
        t:SetStyle({ grow = 1 })
        t:SetFontObject("GameFontNormalLarge")
        t:SetColor("gold")
        local game = (e.spell or e.item) and e.title -- the game describes it: its tooltip on the name
        t:SetOptions({
            text = e.title,
            spans = game and { { from = 1, to = #game, key = true } },
            tip = game and function()
                return e
            end or nil,
        })
    end

    local function links(list)
        if words.see and list[1] then
            local t = add(body, "HekiliKitText")
            t:SetColor("gold")
            t:SetText(words.see)
        end
        for _, l in ipairs(list) do
            local text = l.entry.title
            add(body, "HekiliKitSpanText"):SetOptions({
                text = text,
                spans = { { from = 1, to = #text, kind = "link", key = l.key } },
                colors = { link = "link" },
                tip = o.info,
                onOpen = function()
                    visit(l.entry)
                end,
            })
        end
    end

    function draw()
        local page = stack[#stack]
        body.parent:PauseLayout()
        body:ReleaseChildren()
        title(page.entry)
        for _, l in ipairs(page.lines) do
            local t = add(body, "HekiliKitText")
            t:SetFontObject(l.font)
            t:SetColor(l.color)
            t:SetText(l.text)
        end
        links(page.links)
        body:ScrollLines(-math.huge) -- to its top
        body.parent:ResumeLayout()
        K.RequestLayout(body)
    end

    return K.Dialog.Open({
        parent = o.parent,
        width = o.width,
        build = function(page)
            body = add(page, "HekiliKitCard") -- for its scroll
            body:SetStyle({ columns = 1, gap = "m", padding = 0, backdrop = false })
            body:SetMaxLines(MAX_LINES)
            visit(first)
        end,
        onCancel = o.onCancel,
    })
end
