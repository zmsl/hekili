local _, ns = ...
-- UI/Kit/List.lua (APL editor plan, lane K1): the kit's list. Rows from the caller's data on shared columns (K.Columns),
-- in the one scroller the kit has: only the rows in view are built, and a row that stays in view keeps its frame. For the
-- mouse: it takes no key of its own (owner 2026-12-21); a text box that searches it calls Step. No player string of its own.
-- A row: { key (no other row's), text, icon (a texture), tip (a tooltip entry), marker ("error", "warning", "off"),
-- disabled, reason }, and for a list alone: indent (0, 1, ...), header (true: a group's name in the theme's look for one, with `sub` behind it),
-- cells = { [column key] = text or a kit control }, span = { [column key] = how many columns the cell covers }.
-- In a list with `framed` a row may also have: note, a line under it (a text in its sign's colour, nil or "": none, and no room
-- kept; under = a column's key: it begins there), edge, a coloured left edge for a group's own row (a colour token), and bare = true: its controls and nothing round
-- them, a row nobody picks.
-- In a list with `drag` a row may also have: holds = true, a group: the rows under it that are set in deeper are in it, and
-- others may be dropped into it, also when it has none; fixed = true, a row that is not dragged itself. A bare row as a
-- group's last is part of the group's frame: what lands behind it, as deep as it is, is the last in the group.
-- The list keeps the rows and never writes to them. A control handed over in a row is the list's: it is placed, and released
-- when new rows come without it, or with the list; after that it is gone, and the row needs a new one. A list with controls
-- in its cells builds every row, so it is for short ones. The links of a text among them (HekiliKitText) work: a click on one picks the
-- row, then opens the topic, and the row's tooltip comes back when the link is left.
-- Results: `selected` (the picked row's key, read only for the caller, until the release), OnSelect(key) for each pick the
-- player makes, OnActivate(key) for a double click on it.

local K = ns.UIKit
local AceGUI = LibStub("AceGUI-3.0")
local CreateFrame = ns.Facade.CreateFrame
local CreateColor, UIParent = CreateColor, UIParent
local Parts = K.Parts
local at, tint, fontString, textHeight = Parts.at, Parts.tint, Parts.fontString, Parts.textHeight
local Snap, SnapUp = K.Snap, K.SnapUp

local type, pairs, ipairs, tostring, tonumber, error = type, pairs, ipairs, tostring, tonumber, error
local tinsert, tremove, next = table.insert, table.remove, next
local ceil, floor, max, min, abs = math.ceil, math.floor, math.max, math.min, math.abs

local SIZE, LOOK = K.Theme.size, K.Theme.look
local PAD = K.Space("s") -- a row's inset left and right, and between an icon or a sign and the text
local ICON, SIGN, EDGE = 18, 14, 2 -- EDGE: round a square's picture, in the picked colour when it is picked
local STRIPE = 3 -- a framed group's left edge
local INSET = K.Space("xs") -- over and under a control in its row
local DOT, DOTS = 2, 5 -- the handle's three dots: their side, and from one to the next
local GUIDE, GUIDE_H = "Interface\\AddOns\\Hekili\\Textures\\Dots", 8 -- a framed group's line: the file and its height
local SHADE = 4 -- the shadow a row casts on its second line
local WHEEL = 3 -- rows a turn of the wheel
local FADED, LIGHT = 0.4, 0.85 -- a dragged row in its place, and its copy at the pointer
local LINE = 3 -- the line where it lands
local NEAR, SPEED = SIZE.row, 480 -- this near an edge a drag scrolls the list, and how fast right at it, a second
local COVERED = 0.4 -- seconds a second line the player just opened takes no press: a double click may take that long
local SIGNS = {
    error = "Interface\\COMMON\\Indicator-Red",
    warning = "Interface\\COMMON\\Indicator-Yellow",
    off = "Interface\\COMMON\\Indicator-Gray",
}
local JUSTIFY = { start = "LEFT", center = "CENTER", ["end"] = "RIGHT" }

-- Columns --------------------------------------------------------------------------------------------------------------

-- A list's own copy of `columns` ({ { key, width, min, align = "start" | "center" | "end" }, ... }; width and min as
-- K.Columns takes them); a wrong one raises. The column "text" holds a row's text (after its icon) unless its cells
-- say otherwise, "marker" its sign; with no "marker" column, or one under a group's name or a span, the sign ends the text.
local function listColumns(columns)
    local out, seen = {}, {}
    for i, c in ipairs(columns) do
        if type(c.key) ~= "string" then
            error("UI kit list: column " .. i .. " needs a key", 3)
        elseif seen[c.key] then
            error("UI kit list: column key '" .. c.key .. "' is used twice", 3)
        elseif c.align and not JUSTIFY[c.align] then
            error("UI kit list: align must be start, center or end, not " .. tostring(c.align), 3)
        end
        seen[c.key] = true
        out[i] = { width = c.width, min = c.min }
    end
    if not out[1] then
        error("UI kit list: at least one column", 3)
    end
    local ok, err = K.ValidateStyle({ columns = out })
    if not ok then
        error("UI kit list: " .. err, 3)
    end
    for i, c in ipairs(columns) do
        out[i].key, out[i].align = c.key, c.align
    end
    return out
end
local TEXT = { { key = "text", width = "fill" } }

-- Data -----------------------------------------------------------------------------------------------------------------

local function rowAt(self, i)
    if self.at then
        return self.at(i)
    end
    return self.rows[i]
end

-- where `key` is; the last answer is tried first, so a long source is not walked again and again
local function find(self, key)
    local k = self.spot
    if key ~= nil and k and k <= self.count and rowAt(self, k).key == key then
        return k
    end
    for i = 1, key ~= nil and self.count or 0 do
        if rowAt(self, i).key == key then
            self.spot = i
            return i
        end
    end
end

-- whether the player can pick `row`
local function open(self, row)
    return row and row.key ~= nil and not (row.header or row.bare or row.disabled or self.disabled)
end

local function copy(t)
    local out = {}
    for k, v in pairs(t) do
        out[k] = v
    end
    return out
end

-- `text` with its tokens resolved; each such text once (a scroll builds no string)
local function resolved(self, text)
    if type(text) ~= "string" or not text:find("{", 1, true) then
        return text or ""
    end
    local s = self.texts[text]
    if not s then
        s = K.Resolve(text, self)
        self.texts[text] = s
    end
    return s
end

-- the same for a group's name, without a colour of its own
local function headingOf(self, text)
    local s = self.heads[text]
    if not s then
        s = K.HeadingText(resolved(self, text))
        self.heads[text] = s
    end
    return s
end

-- the texts anew: other rows, or a name the client lacked is there
local function forget(self)
    for text in pairs(self.texts) do
        self.texts[text] = nil
    end
    for text in pairs(self.heads) do
        self.heads[text] = nil
    end
end

-- how deep row `i` is set in: a child is one step deeper than its parent
local function depthOf(self, i)
    local depth = self.under[i] and self.under[i] + 1 or rowAt(self, i).indent or 0
    return self.headed and not self.rows[i].header and depth + K.Theme.heading.step / SIZE.indent or depth
end

-- the room over row `i`, a group's name that is not the first (a framed list and a grid have their own)
local function roomOver(self, i)
    return self.headed and i > 1 and self.rows[i].header and Snap(K.HeadingRoom(), K.px) or 0
end

-- how many columns the cell of column `key` covers: one at least
local function spanOf(row, key)
    return max(1, row.span and row.span[key] or 1)
end

local pick, heightOf, startDrag, fade -- below

-- The drag there is (the player has one mouse): `list` (nil: none), its `row`, that one's `first` and `last` drawn row and its
-- `depth`; `place`, what the caller is asked about and told; and the frames all lists share, made at the first drag.
local D = { place = {} }
K.ListDrag = D -- for the specs

-- whether the player can drag `row`
local function drags(self, row)
    return self.drag and open(self, row) and not row.fixed
end

-- One row frame --------------------------------------------------------------------------------------------------------

-- the text of `f` the list had to cut
local function cutText(f)
    for _, fs in ipairs(f.cells) do
        if fs:IsShown() and fs:IsTruncated() then
            return fs:GetText()
        end
    end
end

local function showTip(self, f)
    local row = f.row
    local tip, full = row.tip, cutText(f)
    if not tip and self.tipOf and not row.header then
        tip = K.InfoTip(self.tipOf(row))
    end
    if self.cell and not row.header then
        tip = tip or row.text -- a square shows no name
    end
    if full then
        tip = K.CutTip(tip, full)
    end
    K.ShowTip(f, tip, row.disabled and row.reason or self.reason)
end

-- picks `f`'s row, once for a press on the linked word `zone` (nil: beside one)
local function pickOnce(self, f, zone)
    if zone and zone.picked then
        return
    elseif zone then
        zone.picked = true
    end
    pick(self, f)
end

local function newRow(self)
    local f = CreateFrame("Button", nil, self.view)
    f.cells = {} -- a font string per column
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints(f)
    f.hover = f:CreateTexture(nil, "HIGHLIGHT")
    f.hover:SetAllPoints(f)
    local c = K.Color(LOOK.hover.fill)
    f.hover:SetColorTexture(c[1], c[2], c[3], LOOK.hover.alpha)
    f.rule = f:CreateTexture(nil, "BORDER") -- a child row's left edge
    f.rule:SetPoint("TOPLEFT")
    f.rule:SetPoint("BOTTOMLEFT")
    c = K.Color("line")
    f.rule:SetColorTexture(c[1], c[2], c[3], 1)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.mark = f:CreateTexture(nil, "OVERLAY")
    f.heading = K.NewHeading(f)
    f.sub = fontString(f, "GameFontHighlightSmall")
    f.sub:SetWordWrap(false)
    tint(f.sub, "dim")
    f:SetScript("OnEnter", function()
        f.inside = true
        showTip(self, f)
    end)
    f:SetScript("OnLeave", function()
        f.inside = false
        K.HideTip(f)
    end)
    f:SetScript("OnClick", function()
        local zone = K.PressedZone(f) -- a linked word in a control: the pick may take its text away
        pickOnce(self, f, zone)
        K.OpenZone(zone)
    end)
    f:SetScript("OnDoubleClick", function() -- the client calls this in place of the second OnClick
        local zone = K.PressedZone(f)
        if not f.row or zone and zone.picked then
            return
        elseif f.row.key ~= self.selected then
            pickOnce(self, f, zone)
        elseif open(self, f.row) then
            self:Fire("OnActivate", self.selected)
        end
    end)
    self.frames[#self.frames + 1] = f
    return f
end

-- a frame a framed list had, as the others are
local function plainFrame(f)
    if f.edges then
        K.DrawBorder(f.edges)
    end
    if f.guide then
        f.guide:Hide()
    end
    f.bg:ClearAllPoints()
    f.bg:SetAllPoints(f)
    f.hover:ClearAllPoints()
    f.hover:SetAllPoints(f)
    f.rule:ClearAllPoints()
    f.rule:SetPoint("TOPLEFT")
    f.rule:SetPoint("BOTTOMLEFT")
    local c = K.Color("line")
    f.rule:SetColorTexture(c[1], c[2], c[3], 1)
end

local function hush(f)
    K.HideTip(f)
    K.LeaveZone(f)
    if f.grip then
        K.HideTip(f.grip)
    end
end

local function dye(f, token)
    local c = K.Color(token)
    for _, dot in ipairs(f.grip.dots) do
        dot:SetColorTexture(c[1], c[2], c[3], 1)
    end
end

-- makes the grip start a drag, or not any more: a list that never had `drag` leaves it alone
local function arm(self, g)
    if self.drag then
        g:RegisterForDrag("LeftButton")
        g:SetScript("OnDragStart", function()
            startDrag(self, g:GetParent())
        end)
    else
        g:RegisterForDrag()
        g:SetScript("OnDragStart", nil)
    end
end

-- the grip at the row's left end: a click there picks the row, past the controls on it
local function newGrip(self, f)
    local g = CreateFrame("Button", nil, f)
    g.dots = {}
    for i = 1, 3 do
        local dot = g:CreateTexture(nil, "ARTWORK")
        dot:SetPoint("CENTER", g, "CENTER", 0, (2 - i) * DOTS)
        dot:SetSize(DOT, DOT)
        g.dots[i] = dot
    end
    g:SetScript("OnClick", function()
        pick(self, f)
    end)
    g:SetScript("OnEnter", function()
        dye(f, g.ink == "dim" and open(self, f.row) and "text" or g.ink)
        local tip = drags(self, f.row) and self.drag.handle or self.handle
        K.ShowTip(g, tip ~= true and tip or nil, f.row.disabled and f.row.reason or self.reason)
    end)
    g:SetScript("OnLeave", function()
        dye(f, g.ink)
        K.HideTip(g)
    end)
    f.grip = g
    if self.drag then
        arm(self, g)
    end
    return g
end

-- a text in the middle of the row's line, at `x`
local function middle(fs, f, x, h)
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", f, "TOPLEFT", x, -h / 2)
end

-- the row's sign, shown where it has a place
local function putSign(f, x, y)
    at(f.mark, f, x, y)
    f.mark:Show()
end

local function cellText(f, c)
    local fs = f.cells[c]
    if not fs then
        fs = fontString(f, "GameFontHighlight")
        fs:SetWordWrap(false)
        f.cells[c] = fs
    end
    return fs
end

-- the row's depth in whole pixels, and its columns in what the depth leaves: the fill column pays for it
local function columnsAt(self, depth)
    local px = K.px
    local x = Snap(depth * SIZE.indent, px)
    local out = self.depths[depth]
    if not out then
        out = {}
        self.depths[depth] = out
    end
    if out.stamp ~= self.stamp then
        out.stamp = self.stamp
        K.Columns(self.columns, max(0, self.inner - x - 2 * Snap(PAD, px)), Snap(K.Space(self.style.gap), px), out, px)
    end
    return out, x
end

-- the width control `c` gets of a column `w` wide: all of it, or its own when the column places it
local function controlWidth(c, col, w)
    return col.align and min(w, c:MinWidth()) or w
end

-- puts control `c` in the row, which hears the links of the texts in it (K.LinkText) and keeps its click and its tooltip
local function seat(self, f, c)
    if c.frame:GetParent() ~= f then
        c.frame:SetParent(f)
    end
    if not f.hearsZones then
        K.Zones(f, function()
            if f.inside and f.row then
                showTip(self, f)
            end
        end, function(zone)
            pickOnce(self, f, zone)
        end)
    end
end

local function putControl(self, f, c, col, x, w, h)
    local cw = controlWidth(c, col, w)
    local ch = c:CachedMeasure(cw)
    seat(self, f, c)
    local free = w - cw
    at(c.frame, f, x + (col.align == "center" and free / 2 or col.align == "end" and free or 0), (h - ch) / 2)
    c:KitPlace(cw, ch)
end

local function setIcon(f, icon, x, size, h, off)
    f.icon:SetTexture(icon)
    f.icon:SetSize(size, size)
    f.icon:SetDesaturated(off)
    f.icon:SetAlpha(off and LOOK.off.alpha or 1)
    at(f.icon, f, x, (h - size) / 2)
    f.icon:Show()
end

local function bindLine(self, f, row, depth, h, off, picked)
    local cols, spec = columnsAt(self, depth), self.columns
    local pad, px = Snap(PAD, K.px), K.px
    local n, c, m = #spec, 1, self.signs
    local color = row.header and "gold" or off and LOOK.off.ink or picked and LOOK.picked.ink or "text"
    local sign = SIGNS[row.marker]
    while c <= n do
        local key = spec[c].key
        local last = row.header and n or min(n, c + spanOf(row, key) - 1)
        local x, w = pad + cols[c].x, cols[last].x + cols[last].w - cols[c].x
        local text = row.cells and row.cells[key]
        if row.bare and c == (spec[1].handle and 2 or 1) then -- no box and no handle: it begins where the boxes beside it do
            x, w = 0, w + x
        end
        if row.header or key == "text" then
            text = text or row.text
            if not row.header and self.icons then -- every row keeps the icons' room: the texts start on one line
                if row.icon then
                    setIcon(f, row.icon, x, ICON, h, off)
                end
                local room = Snap(ICON + PAD, px)
                x, w = x + room, w - room
            end
        elseif spec[c].handle and not row.bare then
            local g = f.grip or newGrip(self, f)
            g.ink = picked and LOOK.picked.ink or "dim"
            dye(f, g.ink)
            at(g, f, x, 0)
            g:SetSize(max(1, w), h)
            g:Show()
        end
        if sign and m == c and not row.header then
            putSign(f, x, (h - SIGN) / 2)
        elseif sign and (m and m >= c and m <= last or not m and (row.header or key == "text")) then
            w = w - Snap(SIGN + PAD, px)
            putSign(f, x + w + pad, (h - SIGN) / 2)
        end
        if type(text) == "table" then
            if self.at then
                error("UI kit list: a control needs an array of rows", 0) -- fault saw the first row alone
            end
            putControl(self, f, text, spec[c], x, w, h)
        elseif text then
            local fs = cellText(f, c)
            fs:SetText(row.header and headingOf(self, text) or resolved(self, text))
            fs:SetJustifyH(JUSTIFY[spec[c].align or "start"])
            fs:SetWidth(max(1, w))
            middle(fs, f, x, h)
            tint(fs, color)
            fs:Show()
            if row.header and row.sub then
                f.sub:SetText(resolved(self, row.sub))
                local tw = min(w, fs:GetUnboundedStringWidth()) + Snap(K.Space("m"), px)
                f.sub:SetWidth(max(1, w - tw))
                middle(f.sub, f, x + tw, h)
                f.sub:Show()
            end
        end
        c = last + 1
    end
end

-- a framed row's box, `h` high: its own fill and border, the picked one's in gold; a bare row has none
local function drawFrame(f, row, w, h, picked)
    local boxed = not row.bare and (picked or row.edge == nil)
    local i = boxed and K.Theme.border.inset or 0
    f.bg:ClearAllPoints()
    f.bg:SetPoint("TOPLEFT", i, -i)
    f.bg:SetSize(w - 2 * i, h - 2 * i)
    f.hover:ClearAllPoints()
    f.hover:SetPoint("TOPLEFT", i, -i)
    f.hover:SetSize(w - 2 * i, h - 2 * i)
    f.bg:SetShown(not row.bare)
    f.rule:SetShown(row.edge ~= nil)
    local c = K.Color(row.edge and "band" or "box")
    f.bg:SetColorTexture(c[1], c[2], c[3], 1)
    local px = K.px or 1
    if boxed then
        f.edges = f.edges or K.NewBorder(f)
        K.DrawBorder(f.edges, w, h, picked and LOOK.picked.ink or row.marker == "error" and "bad" or "line")
    elseif f.edges then
        K.DrawBorder(f.edges)
    end
    if row.edge then
        c = K.Color(row.edge)
        f.rule:SetColorTexture(c[1], c[2], c[3], 0.6)
        f.rule:ClearAllPoints()
        f.rule:SetPoint("TOPLEFT")
        f.rule:SetSize(Snap(STRIPE, px), h)
    end
end

-- the room between the framed row `i` and the next one: more beside a row without a box, and over a group's name
local function apart(self, i)
    local row, after = self.rows[i], self.rows[i + 1]
    local free = row.bare and not row.header or after and (after.bare or after.header)
    return Snap(K.Space(free and "m" or "s"), K.px)
end

-- the line under a framed row and its tools
local function putNote(self, f, row, w, y)
    local fs = f.noteFs
    if not fs then
        fs = fontString(f, "GameFontHighlightSmall")
        fs:SetWordWrap(false)
        f.noteFs = fs
    end
    local back = Snap(SIZE.indent + PAD, K.px)
    for c, col in ipairs(row.under and self.columns or {}) do -- under the control it is about
        back = col.key == row.under and Snap(PAD, K.px) + columnsAt(self, depthOf(self, f.index))[c].x or back
    end
    fs:SetText(resolved(self, row.note))
    fs:SetWidth(max(1, w - back))
    tint(fs, row.marker == "error" and "bad" or "advanced")
    at(fs, f, back, y + 1)
    fs:Show()
end

-- the row's second line: set back under the first, darker, in its shadow
local function bindDetail(self, f, c, x, h)
    local px = K.px
    local back = Snap(SIZE.indent + PAD, px)
    local w = max(1, self.inner - x - back)
    if not f.lower then
        f.lower = f:CreateTexture(nil, "BORDER")
        f.shade = f:CreateTexture(nil, "ARTWORK")
        f.shade:SetColorTexture(1, 1, 1, 1)
        f.shade:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, 0.6))
        local b = K.Color("band")
        f.lower:SetColorTexture(b[1], b[2], b[3], 1)
    end
    local cw = max(1, w - 2 * PAD)
    local ch = c:CachedMeasure(cw)
    at(f.lower, f, back, h)
    f.lower:SetSize(w, SnapUp(ch + 2 * INSET, px))
    at(f.shade, f, back, h)
    f.shade:SetSize(w, SHADE)
    f.lower:Show()
    f.shade:Show()
    seat(self, f, c)
    f.below = c
    c.frame:Show()
    at(c.frame, f, back + PAD, h + INSET)
    c:KitPlace(cw, ch)
end

local function bind(self, f, i)
    local row = rowAt(self, i)
    if f.row ~= row then -- the pointer may still be on it (a turn of the wheel)
        hush(f)
    end
    f.row, f.index, f.stamp = row, i, self.stamp
    f.hover:SetShown(open(self, row) or false)
    local square = self.cell and not row.header
    local off = (row.disabled or row.marker == "off" or self.disabled) and true or false
    local picked = row.key ~= nil and row.key == self.selected
    local child = self.under[i] ~= nil
    f.bg:SetShown(picked or child)
    if picked or child then
        local c = K.Color(not picked and "band" or square and LOOK.picked.ink or LOOK.picked.fill)
        f.bg:SetColorTexture(c[1], c[2], c[3], 1)
    end
    f.rule:SetShown(child)
    f.rule:SetWidth(K.px or 1)
    if f.grip then
        f.grip:Hide()
    end
    if f.lower then
        f.lower:Hide()
        f.shade:Hide()
    end
    local below = f.below
    f.below = nil
    if below and below.frame:GetParent() == f then -- the picked row's second line, and this frame may have another row now
        below.frame:Hide()
    end
    if f.noteFs then
        f.noteFs:Hide()
    end
    f.icon:Hide()
    f.sub:Hide()
    f.heading:Hide()
    for k = 1, max(#self.columns, #f.cells) do
        cellText(f, k):Hide()
    end
    local sign = SIGNS[row.marker]
    f.mark:Hide()
    if sign then
        f.mark:SetTexture(sign)
        f.mark:SetSize(SIGN, SIGN)
    end
    if square then
        local side, edge = self.side, Snap(EDGE, K.px)
        setIcon(f, row.icon, edge, side - 2 * edge, side, off)
        if sign then
            putSign(f, side - edge - SIGN, side - edge - SIGN) -- its lower right corner
        end
    else
        local h, depth = self.high[i] or self.rowH, depthOf(self, i)
        local room = roomOver(self, i)
        bindLine(self, f, row, depth, h + 2 * room, off, picked) -- its middle is the line's, under the room
        if row.header and not self.framed then
            K.LayHeading(f.heading, f, f.cells[1], Snap(PAD, K.px), h, room / 2)
        end
        if self.framed then
            local w = self.inner - Snap(depth * SIZE.indent, K.px)
            drawFrame(f, row, w, h, picked)
            if (row.note or "") ~= "" and self.noted[row.key] ~= false then
                putNote(self, f, row, w, heightOf(self, i) - (i < self.count and apart(self, i) or 0) - SIZE.issue)
            end
        end
        local c = row.key ~= nil and self.details[row.key]
        if c then
            local _, x = columnsAt(self, depth)
            bindDetail(self, f, c, x, h)
        end
    end
end

-- The scroller ---------------------------------------------------------------------------------------------------------
-- Why not the game's scroll list (WowScrollBoxList): the rows here have one height, and the headless specs have no model of
-- it. Come back to it when a long list needs mixed heights (ui-kit-comparison.md 4).

-- the first line of row `i`: as high as its highest control needs
local function lineHeight(self, i)
    local row, h, cols = self.rows[i], self.rowH, columnsAt(self, depthOf(self, i))
    for c, col in ipairs(self.columns) do
        local cell = row.cells and row.cells[col.key]
        if type(cell) == "table" then
            h = max(h, cell:CachedMeasure(controlWidth(cell, col, cols[c].w)) + (row.bare and 0 or 2 * INSET))
        end
    end
    return SnapUp(h, K.px)
end

local function released(frame)
    if not IsMouseButtonDown("LeftButton") then
        frame:SetScript("OnUpdate", nil)
        K.RequestLayout(frame.obj)
    end
end

-- Whether `row` has its note's line. A text counts when the player leaves its box, and that is the press on another control: as
-- long as the button is down each row keeps the room it had, so the release still finds that control under the pointer.
local function noted(self, row)
    local now = (row.note or "") ~= ""
    if row.key == nil then
        return now
    end
    local was = self.noted[row.key]
    if was ~= nil and was ~= now and IsMouseButtonDown("LeftButton") then
        self.frame:SetScript("OnUpdate", released)
        return was
    end
    self.noted[row.key] = now
    return now
end

-- where each row starts, and how high they are together; in a grid also each square's place in its line, from 0
local function place(self)
    local y, tops, h = 0, self.tops, SnapUp(SIZE.row, K.px)
    self.rowH = h
    if self.cell then
        local side, gap = SnapUp(self.cell, K.px), Snap(K.Space(self.style.gap), K.px)
        local most, n, lanes = max(1, floor((self.inner + gap) / (side + gap) + 1e-6)), 0, self.lanes
        self.side, self.pitch = side, side + gap
        for i = 1, self.count do
            local header = not self.at and self.rows[i].header -- a source has none: it is not asked for every row
            if n > 0 and (header or n == most) then -- the line is full, or ends before a group
                y, n = y + side + gap, 0
            end
            tops[i], lanes[i] = y, n
            if header then
                y = y + h
            else
                n = n + 1
            end
        end
        self.total = n > 0 and y + side or y
        return
    end
    for i = 1, self.count do
        tops[i] = y
        if self.whole then
            local d = self.rows[i].key ~= nil and self.details[self.rows[i].key]
            h = lineHeight(self, i)
            self.high[i] = h
            if d then
                local _, x = columnsAt(self, depthOf(self, i))
                local w = self.inner - x - Snap(SIZE.indent + PAD, K.px) - 2 * PAD
                h = h + SnapUp(d:CachedMeasure(max(1, w)) + 2 * INSET, K.px)
            end
        end
        y = y + h + (self.headed and self.rows[i].header and roomOver(self, i) or 0) -- no call for every row
        if self.framed then
            y = y
                + (noted(self, self.rows[i]) and Snap(SIZE.issue, K.px) or 0)
                + (i < self.count and apart(self, i) or 0)
        end
    end
    self.total = y
end

function heightOf(self, i)
    if self.cell and not rowAt(self, i).header then
        return self.side
    end
    return (i < self.count and self.tops[i + 1] or self.total) - self.tops[i]
end

-- the row at `y`; in a grid the first of its line
local function rowOver(self, y)
    local lo, hi, tops = 1, self.count, self.tops
    while lo < hi do
        local mid = ceil((lo + hi) / 2)
        if tops[mid] <= y then
            lo = mid
        else
            hi = mid - 1
        end
    end
    while lo > 1 and tops[lo - 1] == tops[lo] do
        lo = lo - 1
    end
    return lo
end

-- the rows in view, each on its frame
local function draw(self)
    K.px = self.px -- a scroll or a pick comes outside a layout: the last one may have been at another scale
    local tops, scroll = self.tops, self.scroll
    local first, last = 1, 0
    if self.count > 0 then
        first, last = 1, self.count
        if not self.all then
            first = rowOver(self, scroll)
            last = first
            while last < self.count and tops[last + 1] < scroll + self.viewH do
                last = last + 1
            end
        end
    end
    local slots, spare, free = self.slots, self.spare, 0
    for k = 1, max(#slots, last - first + 1) do
        slots[k] = false
    end
    for _, f in ipairs(self.frames) do
        local i = f.index
        if i and i >= first and i <= last then
            slots[i - first + 1] = f
        else
            free = free + 1
            spare[free] = f
        end
    end
    for i = first, last do
        local f = slots[i - first + 1]
        if not f then
            f = free > 0 and spare[free] or newRow(self)
            free = max(0, free - 1)
        end
        if f.index ~= i or f.stamp ~= self.stamp then
            bind(self, f, i)
        end
        f:ClearAllPoints()
        if self.cell and not f.row.header then
            f:SetPoint("TOPLEFT", self.view, "TOPLEFT", self.lanes[i] * self.pitch, scroll - tops[i])
            f:SetSize(self.side, self.side)
        else
            local _, x = columnsAt(self, depthOf(self, i))
            f:SetPoint("TOPLEFT", self.view, "TOPLEFT", x, scroll - tops[i])
            f:SetSize(max(1, self.inner - x), heightOf(self, i))
            local tail = self.framed and f.row.tail and find(self, f.row.tail)
            if tail then -- a dotted guide from under the row's edge to the end of the row `tail`
                if not f.guide then
                    f.guide = f:CreateTexture(nil, "BACKGROUND")
                    local c = K.Color("line")
                    f.guide:SetTexture(GUIDE, "CLAMP", "REPEAT", "NEAREST")
                    f.guide:SetVertexColor(c[1], c[2], c[3], 1)
                end
                local px, h = K.px or 1, self.high[i]
                at(f.guide, f, px, h)
                local long = max(px, tops[tail] + self.high[tail] - tops[i] - h)
                f.guide:SetSize(px, long)
                -- one texel a screen pixel, counted from the row itself: the dots move with it
                f.guide:SetTexCoord(0, 1, 0, long / (GUIDE_H * px))
            end
            if f.guide then
                f.guide:SetShown(tail ~= nil and tail ~= false)
            end
        end
        f:Show()
    end
    for k = 1, free do
        local f = spare[k]
        if f.index then
            hush(f)
            f.index, f.row = nil, nil
            f:Hide()
        end
    end
    if D.list == self then
        fade(self) -- its frames may have other rows now
    end
end

local function scrollTo(self, y)
    y = Snap(max(0, min(self.scrollMax, y)), self.px)
    if y ~= self.scroll and self.viewH then
        self.scroll = y
        self.bar:SetValue(y) -- it tells OnValueChanged: the same place, so nothing more
        draw(self)
    end
end

-- brings row `i` into view, with its group's name when that is right above it (not for show "row")
local function reveal(self, i, show)
    local top, bottom = self.tops[i], self.tops[i] + heightOf(self, i)
    if show ~= "row" and i > 1 and rowAt(self, i - 1).header then
        top = self.tops[i - 1]
    end
    if top < self.scroll or bottom - top > self.viewH then
        scrollTo(self, top)
    elseif bottom > self.scroll + self.viewH then
        scrollTo(self, bottom - self.viewH)
    end
end

-- Dragging a row -------------------------------------------------------------------------------------------------------
-- Only in a list with `drag` (owner 2026-12-22). The client starts it (RegisterForDrag: a few pixels with the button down, and no
-- click comes then); from there on it is watched a frame at a time, for the handle's own frame may have another row by then.
-- No row moves: the caller is told once, and gives the list its new rows.

function fade(self)
    for _, f in ipairs(self.frames) do
        local i = f.index
        f:SetAlpha(D.list == self and i and i >= D.first and i <= D.last and FADED or 1)
    end
end

-- Everything as it was; `land`: the row lands where the line is, if there is one. A second call is nothing.
local function endDrag(land)
    local self, row = D.list, D.row
    if not self then
        return
    end
    local placed = land and (D.beside or D.placed and D.place)
    D.list, D.row, D.placed, D.under, D.beside = nil, nil, nil, nil, nil
    fade(self)
    if self.drag and self.drag.beside then
        self.drag.beside()
    end
    D.ghost:Hide()
    D.over:Hide()
    D.over:SetParent(UIParent)
    self.open = nil
    if AceGUI.FocusedWidget == self then
        AceGUI:ClearFocus()
    end
    if placed then
        self.drag.onDrop(row, placed)
    end
end

-- the nearest row from `i` up that is less deep than `depth`
local function above(self, i, depth)
    while i > 0 and depthOf(self, i) >= depth do
        i = i - 1
    end
    return i > 0 and i or nil
end

-- The place under row `i` (0: over the first) at `depth`, written to D.place as the rows name it; its group's row, 0 for none.
-- nil: there is no such place.
local function placeUnder(self, i, depth)
    local p = D.place
    if i > 0 and depth > depthOf(self, i) then
        p.where, p.key = "first", rowAt(self, i).key
        return i
    end
    local j = above(self, i, depth + 1)
    if j and depthOf(self, j) < depth then
        return nil
    end
    local row, after = j and rowAt(self, j), i < self.count and rowAt(self, i + 1)
    local group = j and above(self, j, depth) or 0
    if row and row.bare then
        p.where, p.key = "last", group > 0 and rowAt(self, group).key or nil
    elseif row and row.key ~= nil and not row.header then
        p.where, p.key = "after", row.key
    else
        p.where, p.key = "before", after and not after.bare and depthOf(self, i + 1) == depth and after.key or nil
    end
    return p.key ~= nil and group or nil
end

-- whether the row dragged is at home under row `i` at `depth`
local function home(self, i, depth)
    local last = D.last
    return depth == D.depth and (i == D.first - 1 or i == last or i == last + 1 and rowAt(self, i).bare)
end

-- the line under row `i`, set in to `depth`, and the left edge of the row `group` (0: none) lit down to its last row
local function showPlace(self, i, depth, group)
    local px, scroll = K.px, self.scroll
    local x = Snap(depth * SIZE.indent, px)
    if D.place.where == "last" then -- over the bare row that ends the group
        i = i - 1
    end
    local y = i > 0
            and self.tops[i] + heightOf(self, i) - (LINE + (self.framed and i < self.count and apart(self, i) or 0)) / 2
        or 0
    local c = K.Color(group > 0 and rowAt(self, group).edge or LOOK.picked.ink)
    at(D.line, D.over, x, max(0, min(y - scroll, self.viewH - LINE)))
    D.line:SetSize(max(1, self.inner - x), LINE)
    D.line:SetColorTexture(c[1], c[2], c[3], 1)
    D.lit:SetShown(group > 0)
    if group > 0 then
        local deep, last = depthOf(self, group), group
        while last < self.count and depthOf(self, last + 1) > deep do
            last = last + 1
        end
        at(D.lit, D.over, Snap(deep * SIZE.indent, px), self.tops[group] - scroll)
        D.lit:SetSize(STRIPE, self.tops[last] + (self.high[last] or self.rowH) - self.tops[group])
        D.lit:SetColorTexture(c[1], c[2], c[3], 1)
    end
end

-- Where the row lands under row `i` when the pointer is over the depth `want`: of the depths there are, the nearest one that is
-- allowed. Under a group's last row it may go into the group, or behind it, or behind the group that one is the last of.
local function aim(self, i, want)
    local low = i < self.count and depthOf(self, i + 1) or 0
    local high = i > 0 and depthOf(self, i) + (rowAt(self, i).holds and 1 or 0) or low
    local best, near
    for depth = high, min(low, high), -1 do
        local n = abs(depth - want)
        local itself = depth > D.depth and i >= D.first and i <= D.last
        if not itself and (not near or n < near) then
            if home(self, i, depth) or placeUnder(self, i, depth) and self.drag.canDrop(D.row, D.place) then
                best, near = depth, n
            end
        end
    end
    D.placed = best ~= nil and not home(self, i, best)
    if D.placed then
        showPlace(self, i, best, placeUnder(self, i, best))
    end
    D.line:SetShown(D.placed)
    D.lit:SetShown(D.placed and D.lit:IsShown())
end

-- the pointer at (x, y) from the list's corner: the border between two rows nearest to it, asked about when it is another
local function follow(self, x, y)
    local under, want = nil, max(0, floor(x / SIZE.indent))
    if y >= 0 and y <= self.viewH and x >= -SIZE.indent and x <= self.inner + SIZE.indent then
        under = rowOver(self, y + self.scroll)
        if y + self.scroll < self.tops[under] + heightOf(self, under) / 2 then
            under = under - 1
        end
    end
    if under ~= D.under or want ~= D.want or self.scroll ~= D.scroll then
        D.under, D.want, D.scroll = under, want, self.scroll
        if under then
            aim(self, under, want)
        else
            D.placed = false
            D.line:Hide()
            D.lit:Hide()
        end
    end
end

-- how far `y` is into the stretch near an edge (up: negative), and which edge's: "upper", "lower" or nil
local function nearEdge(self, y)
    local past = y < NEAR and y - NEAR or max(0, y - self.viewH + NEAR)
    return past, past < 0 and "upper" or past > 0 and "lower" or nil
end

-- Scrolls while the pointer is near the upper or lower edge or past it, but not under a row picked up there: only once it has been
-- away from that edge or past it. What is less than a pixel waits for the next frame.
local function roll(self, y, elapsed)
    local past, edge = nearEdge(self, y)
    if edge ~= D.began or y < 0 or y > self.viewH then
        D.began = nil
    end
    if edge == D.began then
        past = 0
    end
    local to = self.scroll + D.rest + SPEED * max(-1, min(1, past / NEAR)) * elapsed
    scrollTo(self, to)
    D.rest = past ~= 0 and max(-1, min(1, to - self.scroll)) or 0
end

local function onUpdate(_, elapsed)
    local self = D.list
    if IsMouseButtonDown("RightButton") then
        return endDrag()
    elseif self.dirty then -- its rows have no places yet
        return
    end
    local view, held = self.view, IsMouseButtonDown("LeftButton")
    local scale, x, y = view:GetEffectiveScale(), GetCursorPosition() -- screen pixels, from below
    x, y = x / scale - view:GetLeft(), view:GetTop() - y / scale
    D.ghost:SetPoint("TOPLEFT", view, "TOPLEFT", x + 14, -y - 8)
    if self.drag.beside then
        local on = x < 0 or x > view:GetWidth() or y < 0 or y > self.viewH
        D.beside = self.drag.beside(on and D.row or nil)
    end
    if held and not D.beside then
        roll(self, y, elapsed)
    end
    follow(self, x, y)
    if not held then
        endDrag(true)
    end
end

local function newDragFrames()
    local over = CreateFrame("Frame", nil, UIParent) -- over the rows: none of them hears the pointer
    over:Hide()
    over:EnableMouse(true)
    over:SetScript("OnUpdate", onUpdate)
    over:SetScript("OnHide", function() -- with the window
        endDrag()
    end)
    D.lit, D.line = over:CreateTexture(nil, "ARTWORK"), over:CreateTexture(nil, "OVERLAY")
    local ghost = CreateFrame("Frame", nil, UIParent) -- on no list: it leaves them
    ghost:Hide()
    ghost:SetFrameStrata("TOOLTIP")
    ghost:SetAlpha(LIGHT)
    local bg, c = ghost:CreateTexture(nil, "BACKGROUND"), K.Color("line")
    K.FillBox(bg, ghost)
    bg:SetColorTexture(c[1], c[2], c[3], 1)
    D.words = fontString(ghost, "GameFontHighlight")
    D.words:SetWordWrap(false)
    D.words:SetPoint("LEFT", ghost, "LEFT", PAD, 0)
    D.over, D.ghost, D.edges = over, ghost, K.NewBorder(ghost)
end

function startDrag(self, f)
    local key = drags(self, f.row) and f.row.key
    if not key then
        return
    end
    local grip = f.grip
    local _, began = nearEdge(self, self.view:GetTop() - (grip:GetTop() + grip:GetBottom()) / 2)
    AceGUI:SetFocus(self) -- a text box may commit now, and the list get other rows; from now on Escape's: Dialog.lua
    local i = find(self, key)
    if not (i and drags(self, rowAt(self, i))) then
        AceGUI:ClearFocus()
        return
    end
    if not D.over then
        newDragFrames()
    end
    self.open = true
    local row, depth, last = rowAt(self, i), depthOf(self, i), i
    while last < self.count and depthOf(self, last + 1) > depth do
        last = last + 1
    end
    D.list, D.row, D.first, D.last, D.depth = self, row, i, last, depth
    D.placed, D.under, D.want, D.scroll, D.rest, D.began = false, nil, nil, nil, 0, began
    for _, frame in ipairs(self.frames) do
        hush(frame)
    end
    fade(self)
    local view, over, ghost = self.view, D.over, D.ghost
    over:SetParent(view)
    over:SetAllPoints(view)
    over:SetFrameLevel((view:GetFrameLevel() or 1) + 100) -- over the rows' controls
    D.line:Hide()
    D.lit:Hide()
    over:Show()
    D.words:SetWidth(0)
    D.words:SetText(resolved(self, self.drag.text and self.drag.text(row) or row.text))
    local w = min(D.words:GetUnboundedStringWidth(), self.inner - 2 * PAD)
    D.words:SetWidth(max(1, w))
    ghost:SetScale(view:GetEffectiveScale() / UIParent:GetEffectiveScale())
    ghost:SetSize(w + 2 * PAD, SIZE.row)
    K.DrawBorder(D.edges, w + 2 * PAD, SIZE.row, LOOK.picked.ink)
    ghost:Show()
    onUpdate(over, 0)
end

-- The caller's controls ------------------------------------------------------------------------------------------------

local function adopt(self, c)
    local paused = self.LayoutPaused
    self.LayoutPaused = true -- AddChild asks for a layout each time
    self:AddChild(c)
    self.LayoutPaused = paused
end

local function drop(self, i)
    local c = self.children[i]
    tremove(self.children, i)
    AceGUI:Release(c)
end

local NONE = {}

-- a control nobody can place here: given back to the pool, or in another container
local function foreign(self, c)
    local pool = AceGUI.objPools[c.type]
    return pool and pool[c] or c.parent and c.parent ~= self
end

-- whether a list of `o`'s columns and cell draws `row`'s cell of column `key`: a control in any other would be nowhere
local function draws(o, row, key)
    local c = (row.header or o.cell) and math.huge or 1
    while c <= #o.columns do
        local k = o.columns[c].key
        if k == key then
            return true
        end
        c = c + spanOf(row, k)
    end
    return false
end

local SEEN = {} -- fault's own: the keys and the controls

-- what a list as `o` says cannot take of `rows`, or nil (of a long source: its first row alone)
local function fault(self, o, rows)
    for key in pairs(SEEN) do
        SEEN[key] = nil
    end
    for i = 1, rows.at and min(1, rows.count) or #rows do
        local row = rows.at and rows.at(i) or rows[i]
        if row.key ~= nil then
            if SEEN[row.key] then
                return "two rows have the key " .. tostring(row.key)
            end
            SEEN[row.key] = true
        end
        for key, c in pairs(row.cells or NONE) do
            if type(c) == "table" then
                if rows.at then
                    return "a control needs an array of rows"
                elseif not draws(o, row, key) then
                    return "a control in a header or a grid, or with no column to be in: " .. tostring(key)
                elseif foreign(self, c) then
                    return "the control for column " .. key .. " is released, or another container's"
                elseif SEEN[c] then
                    return "the control for column " .. key .. " is there twice"
                end
                SEEN[c] = true
            end
        end
    end
end

-- puts the rows as they are drawn in `flat`: each with its children after it, whose parent's depth goes in `under`
local function flatten(o, rows, flat, under)
    local n = 0
    for _, row in ipairs(rows) do
        n = n + 1
        flat[n] = row
        for _, child in ipairs(o.childrenOf(row) or {}) do
            n = n + 1
            flat[n], under[n] = child, row.indent or 0
        end
    end
end

-- The rows as a list as `o` says (columns, cell, childrenOf, detail: the list itself, or the options it is to take) draws
-- them, and `under`. It raises for rows such a list cannot take, in the call of the caller's caller; nothing has changed then.
local function admit(self, o, rows)
    rows = rows or {}
    if rows.at and (o.childrenOf or o.detail) then
        error("UI kit list: children and detail need an array of rows", 3)
    end
    local flat, under, ok, err = rows, {}, true, nil
    if o.childrenOf then
        flat = {}
        ok, err = pcall(flatten, o, rows, flat, under)
    end
    local wrong = ok and fault(self, o, flat)
    if ok and not wrong then
        return flat, under
    end
    for i in pairs(under) do -- the controls the children just made are nobody's
        for _, c in pairs(flat[i].cells or NONE) do
            if type(c) == "table" and not (c.parent or foreign(self, c)) then
                AceGUI:Release(c)
            end
        end
    end
    error(wrong and "UI kit list: " .. wrong or err, wrong and 3 or 0)
end

-- takes in the rows' controls, releases those the rows no longer have, and tells whether there are any
local function takeControls(self)
    local kept = {}
    for i = 1, self.at and 0 or self.count do
        for _, cell in pairs(self.rows[i].cells or NONE) do
            if type(cell) == "table" then
                kept[cell] = true
            end
        end
    end
    for i = #self.children, 1, -1 do
        if not kept[self.children[i]] then
            drop(self, i)
        end
    end
    for c in pairs(kept) do
        if c.parent ~= self then
            adopt(self, c)
        end
    end
    return next(kept) ~= nil
end

local KEPT = "UI kit list: detail gave a control that is released, or in a container: each line needs a new one"

-- the second lines as they should be now; what went wrong, for the caller to raise once the list is whole: `detail`
-- raised, or gave a control it cannot have (KEPT)
local function openDetails(self)
    local wrong
    self.cover:Hide()
    for key, c in pairs(self.details) do
        self.details[key] = nil
        for i, child in ipairs(self.children) do
            if child == c then
                drop(self, i)
                break
            end
        end
    end
    for i = 1, self.detail and self.count or 0 do
        local row = rowAt(self, i)
        if row.key ~= nil and (self.always or row.key == self.selected) then
            local ok, c = pcall(self.detail, row)
            if not ok then
                wrong = wrong or c
            elseif c and (c.parent or foreign(self, c)) then -- most likely the last line's, released with it
                wrong = wrong or KEPT
            elseif c then
                adopt(self, c)
                self.details[row.key] = c
            end
        end
    end
    return wrong
end

-- `key` is the picked row now (nil: none); `show`: scrolled into view, "row" for a row the player sees some of already
local function choose(self, key, show)
    local moved = key ~= self.selected
    self.selected = key
    if moved or show then -- else a pick still waiting for its first layout goes on waiting
        self.show = key ~= nil and show
    end
    self.stamp = self.stamp + 1
    if self.detail and moved and not self.always then
        local wrong = openDetails(self)
        K.RequestLayout(self)
        if wrong then
            error(wrong, 0)
        end
    elseif self.viewH and not self.dirty then
        if self.show then
            reveal(self, find(self, key), self.show)
            self.show = false
        end
        draw(self)
    end
end

-- the row that Step goes to from row `i` (nil: from outside), or nil
local function nextRow(self, i, by)
    local tops, lanes = self.tops, self.lanes
    local lines = self.cell and i and self.inner and not self.dirty -- the places are those of the rows as they are now
    local from, best = i, nil
    i = i or (by > 0 and 0 or self.count + 1)
    repeat
        i = i + by
        if i < 1 or i > self.count or best and tops[i] ~= tops[best] then
            return best
        end
        if open(self, rowAt(self, i)) then
            if not lines then
                return i
            elseif tops[i] ~= tops[from] and lanes[i] <= lanes[from] then -- the nearest place not after its own
                best = by > 0 and i or best or i
            end
        end
    until false
end

-- The rows moved, so the second click of a double click may land on the new second line, whose frame is `line`: for a moment
-- it is that click and presses no button.
local function coverLine(self, line)
    local cover = self.cover
    cover:SetPoint("TOPLEFT", line, "TOPLEFT", -PAD, INSET)
    cover:SetPoint("BOTTOMRIGHT", line, "BOTTOMRIGHT", PAD, -INSET)
    cover:SetFrameLevel((line:GetFrameLevel() or 1) + 20) -- over all it holds
    cover.left, cover.waits = COVERED, true
    cover:Show()
end

local function newCover(self)
    local cover = CreateFrame("Button", nil, self.view)
    cover:Hide()
    cover:SetScript("OnUpdate", function(_, elapsed)
        cover.left = cover.left - elapsed
        if cover.left <= 0 then
            cover:Hide()
        end
    end)
    cover:SetScript("OnClick", function()
        if cover.waits and not self.disabled then
            cover.waits = false -- a third click is nothing
            self:Fire("OnActivate", self.selected)
        end
    end)
    return cover
end

function pick(self, f)
    local key = f.row and f.row.key -- none: the click's own link took the row away
    AceGUI:ClearFocus() -- as every kit button; a text box may commit now, and the list get other rows
    if f.row and f.row.key == key and open(self, f.row) and key ~= self.selected then
        choose(self, key, self.detail and not self.always and "row")
        self:Fire("OnSelect", key)
        if self.selected == key and not self.always and self.details[key] then -- the caller may have changed the list
            coverLine(self, self.details[key].frame)
        end
    end
end

-- a drag in this list ends, for its rows, its state or the list itself is another
local function breakOff(self)
    if D.list == self then
        endDrag()
    end
end

-- takes in what admit gave
local function takeRows(self, rows, under)
    breakOff(self)
    self.under = under
    for _, f in ipairs(self.frames) do -- a tooltip may be the old rows'
        hush(f)
    end
    self.rows, self.at, self.count = rows, rows.at, rows.at and rows.count or #rows
    self.icons = false
    local guides, headed = false, false
    for i = 1, self.at and min(1, self.count) or self.count do -- a source: its first row tells
        local row = self.at and rowAt(self, i) or rows[i] -- thousands of rows: no call for each
        guides, headed = guides or row.tail ~= nil, headed or row.header == true
        self.icons = self.icons or row.icon ~= nil
    end
    self.headed = headed and not (self.at or self.cell or self.framed) -- its entries stand behind the groups' names
    if not find(self, self.selected) then
        self.selected = nil
    end
    local controls = takeControls(self) -- the second lines go too
    local wrong = openDetails(self)
    self.whole = controls or self.detail ~= nil -- its rows may be of several heights
    self.all = controls or self.always or guides -- a control and a dotted line are on their row's frame: every row is drawn
    for i in pairs(self.high) do
        self.high[i] = nil
    end
    K.RequestLayout(self)
    if wrong then
        error(wrong, wrong == KEPT and 3 or 0)
    end
end

-- what a new `drag` means for the grips there are
local function setDrag(self, drag)
    local had = self.drag
    self.drag = drag
    for _, f in ipairs(self.frames) do
        if f.grip and (had == nil) ~= (drag == nil) then
            arm(self, f.grip)
        end
    end
end

-- The control ----------------------------------------------------------------------------------------------------------

Parts.register("HekiliKitList", function()
    local w = K.NewContainer("HekiliKitList", "widget", { gap = "m" }, {
        OnAcquire = function(self)
            self:KitAcquire()
            self.scroll, self.scrollMax, self.viewH, self.stamp, self.show = 0, 0, nil, 0, false
            self.px, self.inner, self.rowH, self.total, self.side, self.pitch = nil, nil, nil, nil, nil, nil
            self.bar:Hide()
            self.bar:SetMinMaxValues(0, 0) -- the last user's place: a new range would clamp it and tell it as the player's
            self.emptyFs:Hide()
            for _, out in pairs(self.depths) do -- the last user's columns
                out.stamp = nil
            end
            self.disabled, self.selected, self.spot = false, nil, nil
            self:SetOptions({})
        end,
        OnRelease = function(self)
            self:KitRelease()
            breakOff(self)
            setDrag(self, nil)
            self.cover:Hide()
            self.frame:SetScript("OnUpdate", nil)
            for key in pairs(self.noted) do
                self.noted[key] = nil
            end
            for _, f in ipairs(self.frames) do
                hush(f)
                f.index, f.row = nil, nil
                f:Hide()
            end
            for key in pairs(self.details) do
                self.details[key] = nil
            end
            self.detail, self.childrenOf, self.handle, self.tipOf = nil, nil, nil, nil
            self.rows, self.at, self.columns, self.count, self.selected = nil, nil, nil, 0, nil
            forget(self)
        end,
        --- Everything in one table, each time (what is left out goes back to nothing); it raises for what the list cannot take, and
        --- has changed nothing then (but for a raise from `detail`: the list has taken the rest):
        --- rows (SetRows); selected (a key); empty, the line shown with no rows; onSelect(key), onActivate(key);
        --- height (nil: as high as its rows; else they scroll in it, the bar's room kept when there is nothing to scroll);
        --- layout "list", or "grid" for squares of `cellSize` with a row's icon alone;
        --- columns { { key, width, min, align = "start" | "center" | "end" }, ... } (width and min as K.Columns takes them; key
        --- "text": the row's text, "marker": its sign; no columns: the row's text);
        --- tip = function(row) -> its tooltip (or an info entry), asked when the pointer comes to a row without a `tip`;
        --- handle, a grip before them that picks the row: true or its tooltip;
        --- drag (nil: no row can be dragged, and nothing of it is there) = { handle, the handle's tooltip on a row that can be;
        --- text = function(row) -> what its copy at the pointer says (nil: the row's text); canDrop = function(row, place) -> whether
        --- it may land there, asked for each new place; onDrop = function(row, place), told once: the list itself moves nothing }.
        --- place = { where, key }: "before" or "after" the row `key`, or "first" or "last" in the group `key`; good for the call.
        --- beside = function(row) -> a place of the caller's own outside the list, or nil: asked each frame while the pointer is off
        --- the list; onDrop gets it as it is. Asked without a row while it is over the list and when the drag ends: nothing is lit then.
        --- It ends with nothing told when the rows, the options or SetDisabled come, and by a right click, a release beside the list
        --- or ClearFocus (a dialog's Escape);
        --- detail = function(row) -> a new kit control for the row's second line, or nil (the list releases it when the pick or
        --- the rows change; one it has released, or that has a place already, raises), shown under the picked row, or under each with detailMode "always";
        --- children = function(row) -> rows drawn in a box under that row, or nil (asked at each SetRows; one level).
        --- framed: each row in a box of its own with room between them (needs detail; the rows' note, edge and bare);
        --- a row with a `tail`, a later row's key: a dotted line runs from it to the end of that one.
        --- detail and children need an array of rows. The style's `gap` is the space between columns, or squares.
        SetOptions = function(self, o)
            local grid = o.layout == "grid"
            if not (grid and (tonumber(o.cellSize) or 0) > 0 or not grid and (o.layout or "list") == "list") then
                error('UI kit list: layout must be "list", or "grid" with a cellSize', 2)
            end
            local new = {
                columns = listColumns(o.columns or TEXT),
                cell = grid and o.cellSize or nil,
                detail = o.detail,
                childrenOf = o.children,
            }
            if o.framed and (grid or not o.detail) then
                error("UI kit list: framed needs a list with detail", 2)
            end
            local drag = o.drag
            if drag and not (o.handle and not grid and drag.canDrop and drag.onDrop) then
                error("UI kit list: drag needs a list with a handle, canDrop and onDrop", 2)
            end
            if o.handle then
                tinsert(new.columns, 1, { width = SIZE.indent, handle = true })
            end
            local rows, under = admit(self, new, o.rows)
            -- they are good: from here on the list takes them
            self.columns, self.cell, self.detail, self.childrenOf = new.columns, new.cell, new.detail, new.childrenOf
            breakOff(self)
            self.handle, self.always = o.handle, o.detailMode == "always"
            setDrag(self, drag)
            if self.framed and not o.framed then
                for _, f in ipairs(self.frames) do
                    plainFrame(f)
                end
            end
            self.framed = o.framed and true or false
            self.signs = nil -- which column is the signs'
            for i, c in ipairs(self.columns) do
                self.signs = self.signs or c.key == "marker" and i or nil
            end
            self.fixed, self.tipOf = o.height, o.tip
            self.emptyFs:SetText(o.empty and (K.Resolve(o.empty)) or "")
            Parts.listen(self, "OnSelect", o.onSelect)
            Parts.listen(self, "OnActivate", o.onActivate)
            self.selected, self.show = o.selected, true
            takeRows(self, rows, under)
        end,
        --- The rows: an array, or for long data { count, at = function(i) -> row }, asked only for the rows in view and for a
        --- picked key's place (in a grid it has no headers). The list stays where it is scrolled to, as far as the new rows
        --- reach; the picked row stays picked while it is there. Two rows with one key raise (in a source nobody looks), as does
        --- a control the row has no column for, one there twice, or one that was released: a control left out of an earlier SetRows
        --- is gone. The list stays as it was then, and the controls `children` just made are released.
        --- A source's rows have icons when its first row has one.
        --- `top`: from the first row (another search); else it stays where it is.
        SetRows = function(self, rows, top)
            local new, under = admit(self, self, rows)
            self.scroll = top and 0 or self.scroll
            takeRows(self, new, under)
        end,
        --- The height its rows scroll in, alone (nil: as high as they are); it stays where it is scrolled to.
        SetFixedHeight = function(self, height)
            self.fixed = height
            K.RequestLayout(self)
        end,
        --- The picked row, by its key (nil or an unknown one: none), scrolled into view. No callback.
        SetSelected = function(self, key)
            choose(self, find(self, key) and key or nil, true)
        end,
        --- For a button in it that takes rows away: until a double click is over the list takes no press, for the second click
        --- lands on what has moved there.
        Cover = function(self)
            coverLine(self, self.view)
            self.cover.waits = false
        end,
        --- Moves the pick by one row (a grid: one line, in the same column), down (1) or up (-1), over headers and rows that
        --- are off, into view, and tells OnSelect:
        --- for the Up and Down keys of the text box that searches the list; the caller wires it. Returns the picked key.
        Step = function(self, by)
            local i = nextRow(self, find(self, self.selected), by > 0 and 1 or -1)
            if i then
                self.spot = i
                choose(self, rowAt(self, i).key, true)
                self:Fire("OnSelect", self.selected)
            end
            return self.selected
        end,
        --- A copy of the row with `key` (nil: there is none).
        GetRow = function(self, key)
            local i = find(self, key)
            if not i then
                return nil
            end
            local row = copy(rowAt(self, i))
            row.cells = row.cells and copy(row.cells)
            row.span = row.span and copy(row.span)
            row.tip = type(row.tip) == "table" and copy(row.tip) or row.tip
            return row
        end,
        --- The whole list off: no row can be picked, each looks off and says why. The caller's own controls are its own.
        SetDisabled = function(self, disabled, reason)
            K.SetReason(self, disabled, reason)
            if disabled then
                breakOff(self)
            end
            for _, f in ipairs(self.frames) do
                hush(f)
            end
            self.disabled = disabled and true or false
            choose(self, self.selected)
        end,
        ClearFocus = breakOff, -- a drag has the focus while it lasts
        OnTokenData = function(self)
            forget(self)
            K.RequestLayout(self)
        end,
        MinWidth = function() -- it takes the width it is given
            return 0
        end,
        Measure = function(self, width)
            self.inner = max(1, width - (self.fixed and SnapUp(K.SCROLLBAR, K.px) or 0))
            self.stamp = self.stamp + 1
            place(self)
            if self.count == 0 then
                self.total = max(self.rowH, textHeight(self.emptyFs, self.inner))
            end
            return self.fixed or self.total
        end,
        Arrange = function(self, width, height)
            self:CachedMeasure(width)
            self.px = K.px
            local view, bar = self.view, self.bar
            view:SetSize(max(1, self.inner), max(1, height))
            self.viewH = height
            self.emptyFs:SetShown(self.count == 0)
            at(self.emptyFs, view, 0, 0)
            local most = self.fixed and K.Over(self.total, height, K.px) or 0 -- else it is as high as its rows
            self.scrollMax = most
            self.scroll = Snap(min(self.scroll, most), K.px)
            view:EnableMouseWheel(most > 0) -- nothing to scroll: the page scrolls
            bar:SetShown(most > 0)
            bar:SetMinMaxValues(0, most)
            bar:SetValue(self.scroll)
            local x = Snap(K.SCROLLBAR - 16, K.px)
            bar:SetPoint("TOPLEFT", view, "TOPRIGHT", x, -16)
            bar:SetPoint("BOTTOMLEFT", view, "BOTTOMRIGHT", x, 16)
            bar.scrollStep = self.cell and self.pitch or WHEEL * self.rowH -- the template's arrows read it, and the wheel
            local i = self.show and find(self, self.selected)
            if i then
                reveal(self, i, self.show)
            end
            self.show = false
            draw(self)
        end,
    })
    w.frames, w.slots, w.spare = {}, {}, {} -- the row frames; draw's own lists
    w.tops, w.lanes, w.high, w.under, w.depths, w.texts, w.heads, w.details, w.noted = {}, {}, {}, {}, {}, {}, {}, {}, {}
    local view = CreateFrame("Frame", nil, w.frame)
    view:SetPoint("TOPLEFT", w.frame, "TOPLEFT", 0, 0)
    view:SetClipsChildren(true)
    view:SetScript("OnMouseWheel", function(_, delta)
        scrollTo(w, w.scroll - delta * w.bar.scrollStep)
    end)
    w.view, w.content, view.obj = view, view, w
    w.cover = newCover(w)
    w.emptyFs = fontString(view, "GameFontHighlight")
    tint(w.emptyFs, "dim")
    -- the bar AceGUI's own scroll frame has
    local name = ("HekiliKitList%dScrollBar"):format(AceGUI:GetNextWidgetNum("HekiliKitList")) -- its arrows' names need one
    local bar = CreateFrame("Slider", name, w.frame, "UIPanelScrollBarTemplate")
    bar:SetScript("OnValueChanged", function(_, value) -- the template's own asks a scroll frame
        scrollTo(w, value)
    end)
    bar:EnableMouseWheel(true)
    bar:SetScript("OnMouseWheel", view:GetScript("OnMouseWheel"))
    bar:SetWidth(16)
    bar:Hide()
    w.bar = bar
    return w
end)
