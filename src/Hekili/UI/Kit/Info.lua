local _, ns = ...
-- UI/Kit/Info.lua (APL editor plan, lane K2): what a word means, wherever it stands. The caller describes a topic once, as an
-- info entry; here are its lines (K.InfoLines) for the tooltip, the caret hint and the info window, what makes the words
-- of a text answer the pointer (K.Zones), and the window itself (K.Info.Open). None of them knows what a topic is.
-- An info entry: { title, kind, summary, details, example, see = { keys }, type, value, unit, spell | item, issue, warning,
-- footer }, all optional; `example` is plain text, `title` too but for its tokens, the others may hold tokens and markup.

local K = ns.UIKit
local AceGUI = LibStub("AceGUI-3.0")
local CreateFrame = ns.Facade.CreateFrame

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

local function titleOf(entry) -- as markup
    return entry.title and K.ColorSpans(entry.title, nil, nil, { escape = true })
end

--- An info entry as K.ShowTip takes it; a tooltip entry (it has a `text` or `full`) or a text goes through as it is.
function K.InfoTip(entry)
    if type(entry) ~= "table" or entry.text or entry.full then
        return entry
    end
    return {
        spell = entry.spell,
        item = entry.item,
        title = titleOf(entry),
        text = coloured(entry, {}, "\n"),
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
    return coloured(entry, { entry.title and K.ColorCode("gold") .. titleOf(entry) .. "|r" }, "  ") or ""
end

-- Words that answer the pointer ----------------------------------------------------------------------------------------
-- A text's links (K.ColorSpans' `links`) are heard by a frame above them, and a font string says whose it is (`zoned`: a
-- widget with `spans`, and `tip` and `onOpen` when it wants them). One pointer, so one word under it at a time.

local over -- that word: { of = the widget, frame = the one that heard it, key, onOpen }
-- the word the button went down on; `picked` once its row was, `done` once it is opened: the click may take its text away
local press
-- the tooltip's owner, at the word's own place; it takes no mouse, so the pointer still reaches the word
local hover = CreateFrame("Frame", nil, UIParent)
hover:EnableMouse(false)

local function word(frame, link, region)
    local w = region and region.zoned
    local s = w and w.spans and w.spans[tonumber(link:match("^kitspan:(%d+)$"))]
    return s and { of = w, frame = frame, key = s.key, onOpen = w.onOpen }
end

--- The words of `o`, a widget or the frame that hears it, may go: the tooltip of the one under the pointer closes.
function K.LeaveZone(o)
    if over and (over.of == o or over.frame == o) then
        over = nil
        K.HideTip(hover)
    end
end

--- The word a click on `frame` lands on, or nil: asked before the click changes anything, for K.OpenZone after it. `picked`:
--- the link's own event came first, and this press has picked the row already.
function K.PressedZone(frame)
    return press and press.frame == frame and (press == over or press.picked) and press or nil
end

--- Opens `zone`, once a press: the client tells of a click on a link in a row twice, by the row's click and the link's.
function K.OpenZone(zone)
    if zone and zone.onOpen and not zone.done then
        zone.done = true
        K.LeaveZone(zone.frame)
        zone.onOpen(zone.key)
    end
end

local function entered(frame, link, _, region, left, bottom, width, height)
    K.LeaveZone(frame)
    over = word(frame, link, region)
    local entry = over and over.of.tip and over.of.tip(over.key)
    if entry then
        hover:SetParent(frame)
        hover:ClearAllPoints()
        hover:SetPoint("BOTTOMLEFT", region, "BOTTOMLEFT", left, bottom)
        hover:SetSize(width, height)
        K.Info.Tooltip(hover, entry)
    end
end

local function left(frame)
    K.LeaveZone(frame)
    if frame.leftZone then
        frame.leftZone()
    end
end

local function pressed(frame)
    press = over and over.frame == frame and over or nil
end

local function clicked(frame, link, _, button, region)
    if button == "LeftButton" then
        -- the pressed word, though the row's click may have taken it away since; not when the pointer went on to another
        local its = press and press.frame == frame and (press.done or not over or press == over)
        local zone = its and press or word(frame, link, region)
        if zone and frame.pickZone then
            frame.pickZone(zone)
        end
        K.OpenZone(zone)
    end
end

--- Makes `frame` hear the links of the texts on it; leave() is called when the pointer leaves one, pick(zone) for a click on
--- one, before it opens: the client may tell of the link's click alone, or of the frame's own too, in either order.
function K.Zones(frame, leave, pick)
    frame.hearsZones, frame.leftZone, frame.pickZone = true, leave, pick
    frame:SetHyperlinksEnabled(true)
    frame:SetScript("OnHyperlinkEnter", entered)
    frame:SetScript("OnHyperlinkLeave", left)
    frame:SetScript("OnMouseDown", pressed)
    frame:SetScript("OnHyperlinkClick", clicked)
end

--- Who hears text `w`'s links, now that it has some (`linked`) or none: its own frame, which takes the mouse for them; or
--- a frame above it that hears links, a list's row: the text would take the row's click and tooltip, so its mouse is off
--- and the links go up to there. (Not by SetPropagateMouseClicks: protected.)
function K.LinkText(w)
    local f, row = w.frame, nil
    if w.linked then
        w.fs.zoned = w
        row = f:GetParent()
        while row and not row.hearsZones do
            row = row:GetParent()
        end
        local up = f:GetParent()
        while row and up ~= row do
            up:SetHyperlinkPropagateToParent(true)
            up = up:GetParent()
        end
    end
    local alone = w.linked and not row
    if alone and not f.hearsZones then
        K.Zones(f)
    end
    f:EnableMouse(alone)
    f:SetHyperlinksEnabled(alone)
    f:SetHyperlinkPropagateToParent(row ~= nil)
end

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
--- when the first topic has no entry (then it does not open). A press on the dimmed area closes it: it holds no edits.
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
        local t = add(row, "HekiliKitText")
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
            add(body, "HekiliKitText"):SetOptions({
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
        dismiss = true,
        build = function(page)
            body = add(page, "HekiliKitCard") -- for its scroll
            body:SetStyle({ columns = 1, gap = "m", padding = 0, backdrop = false })
            body:SetMaxLines(MAX_LINES)
            visit(first)
        end,
        onCancel = o.onCancel,
    })
end
