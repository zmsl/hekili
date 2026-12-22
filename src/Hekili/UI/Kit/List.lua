local _, ns = ...
-- UI/Kit/List.lua (APL editor plan, lane K1): the kit's list. Rows from the caller's data on shared columns (K.Columns),
-- in the one scroller the kit has: only the rows in view are built, and a row that stays in view keeps its frame. For the
-- mouse: it takes no key of its own (owner 2026-12-21); a text box that searches it calls Step. No player string of its own.
-- A row: { key, text, icon (a texture), tip (a tooltip entry), marker ("error", "warning", "off"), disabled, reason }, and
-- for a list alone: indent (0, 1, ...), header (true: a group's name, with `sub` behind it), cells = { [column key] = text },
-- span = { [column key] = how many columns the cell covers }. The list keeps the rows and never writes to them.

-- Results: `selected` (the picked row's key, read only for the caller, until the release), OnSelect(key) for each pick the
-- player makes, OnActivate(key) for a double click on it.

local K = ns.UIKit
local AceGUI = LibStub("AceGUI-3.0")
local CreateFrame = ns.Facade.CreateFrame
local Parts = K.Parts
local at, tint, fontString, textHeight = Parts.at, Parts.tint, Parts.fontString, Parts.textHeight
local Snap, SnapUp = K.Snap, K.SnapUp

local type, pairs, ipairs, tostring, error, ceil, max, min =
    type, pairs, ipairs, tostring, error, math.ceil, math.max, math.min

local SIZE, LOOK = K.Theme.size, K.Theme.look
local PAD = K.Space("s") -- a row's inset left and right, and between an icon or a sign and the text
local ICON, SIGN = 18, 14
local WHEEL = 3 -- rows a turn of the wheel
local SIGNS = {
    error = "Interface\\COMMON\\Indicator-Red",
    warning = "Interface\\COMMON\\Indicator-Yellow",
    off = "Interface\\COMMON\\Indicator-Gray",
}
local JUSTIFY = { start = "LEFT", center = "CENTER", ["end"] = "RIGHT" }

-- Columns --------------------------------------------------------------------------------------------------------------

--- A list's own copy of `columns` ({ { key, width, min, align = "start" | "center" | "end" }, ... }; width and min as
--- K.Columns takes them); a wrong one raises. The column "text" holds a row's text (after its icon) unless its cells
--- say otherwise, "marker" its sign; with no "marker" column the sign ends the text.
function K.ListColumns(columns)
    local out, seen = {}, {}
    for i, c in ipairs(columns) do
        if type(c.key) ~= "string" then
            error("UI kit list: column " .. i .. " needs a key", 2)
        elseif seen[c.key] then
            error("UI kit list: column key '" .. c.key .. "' is used twice", 2)
        elseif c.align and not JUSTIFY[c.align] then
            error("UI kit list: align must be start, center or end, not " .. tostring(c.align), 2)
        end
        seen[c.key] = true
        out[i] = { width = c.width, min = c.min }
    end
    if not out[1] then
        error("UI kit list: at least one column", 2)
    end
    local ok, err = K.ValidateStyle({ columns = out })
    if not ok then
        error("UI kit list: " .. err, 2)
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

local function find(self, key)
    for i = 1, key ~= nil and self.count or 0 do
        if rowAt(self, i).key == key then
            return i
        end
    end
end

-- whether the player can pick `row`
local function open(self, row)
    return row and row.key ~= nil and not (row.header or row.disabled or self.disabled)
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

local pick -- below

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
    if full then
        tip = copy(type(tip) == "table" and tip or { title = tip })
        tip.full = full
    end
    K.ShowTip(f, tip, row.disabled and row.reason or self.reason)
end

local function newRow(self)
    local f = CreateFrame("Button", nil, self.view)
    f.cells = {} -- a font string per column
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints(f)
    local c = K.Color(LOOK.picked.fill)
    f.bg:SetColorTexture(c[1], c[2], c[3], 1)
    f.hover = f:CreateTexture(nil, "HIGHLIGHT")
    f.hover:SetAllPoints(f)
    c = K.Color(LOOK.hover.fill)
    f.hover:SetColorTexture(c[1], c[2], c[3], LOOK.hover.alpha)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.mark = f:CreateTexture(nil, "OVERLAY")
    f.sub = fontString(f, "GameFontHighlightSmall")
    f.sub:SetWordWrap(false)
    tint(f.sub, "dim")
    f:SetScript("OnEnter", function()
        showTip(self, f)
    end)
    f:SetScript("OnLeave", function()
        K.HideTip(f)
    end)
    f:SetScript("OnClick", function()
        pick(self, f)
    end)
    f:SetScript("OnDoubleClick", function() -- the client calls this in place of the second OnClick
        if f.row.key ~= self.selected then
            pick(self, f)
        elseif open(self, f.row) then
            self:Fire("OnActivate", self.selected)
        end
    end)
    self.frames[#self.frames + 1] = f
    return f
end

-- a region in the middle of the row's line, at `x`
local function middle(region, f, x, h)
    region:ClearAllPoints()
    region:SetPoint("LEFT", f, "TOPLEFT", x, -h / 2)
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

local function bindLine(self, f, row, h)
    local cols, spec = columnsAt(self, row.indent or 0), self.columns
    local pad, px = Snap(PAD, K.px), K.px
    local n, c = #spec, 1
    local off = row.disabled or row.marker == "off" or self.disabled
    local picked = row.key ~= nil and row.key == self.selected
    local color = row.header and "gold" or off and LOOK.off.text or picked and LOOK.picked.text or "text"
    f.bg:SetShown(picked)
    f.icon:Hide()
    f.sub:Hide()
    local sign = SIGNS[row.marker]
    f.mark:SetShown(sign ~= nil)
    if sign then
        f.mark:SetTexture(sign)
        f.mark:SetSize(SIGN, SIGN)
    end
    for i = 1, max(n, #f.cells) do
        cellText(f, i):Hide()
    end
    while c <= n do
        local key = spec[c].key
        local last = row.header and n or min(n, c + (row.span and row.span[key] or 1) - 1)
        local x, w = pad + cols[c].x, cols[last].x + cols[last].w - cols[c].x
        local text = row.cells and row.cells[key]
        if row.header or key == "text" then
            text = text or row.text
            if not row.header and self.icons then -- every row keeps the icons' room: the texts start on one line
                if row.icon then
                    f.icon:SetTexture(row.icon)
                    f.icon:SetSize(ICON, ICON)
                    f.icon:SetDesaturated(off and true or false)
                    middle(f.icon, f, x, h)
                    f.icon:Show()
                end
                local room = Snap(ICON + PAD, px)
                x, w = x + room, w - room
            end
            if sign and not self.signs then
                w = w - Snap(SIGN + PAD, px)
                middle(f.mark, f, x + w + pad, h)
            end
        elseif key == "marker" then
            middle(f.mark, f, x, h)
        end
        if text then
            local fs = cellText(f, c)
            fs:SetText(resolved(self, text))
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

local function bind(self, f, i)
    local row = rowAt(self, i)
    if f.row ~= row then -- the pointer may still be on it (a turn of the wheel)
        K.HideTip(f)
    end
    f.row, f.index, f.stamp = row, i, self.stamp
    f.hover:SetShown(open(self, row) or false)
    bindLine(self, f, row, self.rowH)
end

-- The scroller ---------------------------------------------------------------------------------------------------------
-- Why not the game's scroll list (WowScrollBoxList): the rows here have one height, and the headless specs have no model of
-- it. Come back to it when the owner wants drag, or a long list needs mixed heights (ui-kit-comparison.md 4).

-- where each row starts, and how high they are together
local function place(self)
    local y, tops, h = 0, self.tops, SnapUp(SIZE.row, K.px)
    self.rowH = h
    for i = 1, self.count do
        tops[i] = y
        y = y + h
    end
    self.total = y
end

-- the last row that starts at or above `y`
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
    return lo
end

-- the rows in view, each on its frame
local function draw(self)
    local tops, scroll = self.tops, self.scroll
    local first, last = 1, 0
    if self.count > 0 then
        first = rowOver(self, scroll)
        last = first
        while last < self.count and tops[last + 1] < scroll + self.viewH do
            last = last + 1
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
        local _, x = columnsAt(self, f.row.indent or 0)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", self.view, "TOPLEFT", x, scroll - tops[i])
        f:SetSize(max(1, self.inner - x), self.rowH)
        f:Show()
    end
    for k = 1, free do
        local f = spare[k]
        if f.index then
            K.HideTip(f)
            f.index, f.row = nil, nil
            f:Hide()
        end
    end
end

local function scrollTo(self, y)
    y = Snap(max(0, min(self.scrollMax, y)), K.px)
    if y ~= self.scroll and self.viewH then
        self.scroll = y
        self.bar:SetValue(y) -- it tells OnValueChanged: the same place, so nothing more
        draw(self)
    end
end

-- brings row `i` into view, with its group's name when that is right above it
local function reveal(self, i)
    local top, bottom = self.tops[i], self.tops[i] + self.rowH
    if i > 1 and rowAt(self, i - 1).header then
        top = self.tops[i - 1]
    end
    if top < self.scroll or bottom - top > self.viewH then
        scrollTo(self, top)
    elseif bottom > self.scroll + self.viewH then
        scrollTo(self, bottom - self.viewH)
    end
end

-- `key` is the picked row now (nil: none); `show`: scrolled into view
local function choose(self, key, show)
    self.selected = key
    self.show = show and key ~= nil -- in the next layout, unless there is one already
    self.stamp = self.stamp + 1
    if self.viewH and not self.dirty then
        if self.show then
            reveal(self, find(self, key))
            self.show = false
        end
        draw(self)
    end
end

function pick(self, f)
    local key = f.row.key
    AceGUI:ClearFocus() -- as every kit button; a text box may commit now, and the list get other rows
    if f.row and f.row.key == key and open(self, f.row) and key ~= self.selected then
        choose(self, key)
        self:Fire("OnSelect", key)
    end
end

-- The control ----------------------------------------------------------------------------------------------------------

Parts.register("HekiliKitList", function()
    local w = K.NewContainer("HekiliKitList", "widget", { gap = "m" }, {
        OnAcquire = function(self)
            self:KitAcquire()
            self.scroll, self.scrollMax, self.viewH, self.stamp, self.show = 0, 0, nil, 0, false
            self.inner, self.rowH, self.total = nil, nil, nil
            self.bar:Hide()
            self.emptyFs:Hide()
            self.disabled, self.selected = false, nil
            self:SetOptions({})
        end,
        OnRelease = function(self)
            self:KitRelease()
            for _, f in ipairs(self.frames) do
                f.index, f.row = nil, nil
                f:Hide()
            end
            self.rows, self.at, self.columns, self.count, self.selected = nil, nil, nil, 0, nil
            for text in pairs(self.texts) do
                self.texts[text] = nil
            end
        end,
        --- Everything in one table, each time (what is left out goes back to nothing): rows (SetRows); columns
        --- (K.ListColumns; none: the row's text); height (nil: as high as its rows; else they scroll in it, and the bar's
        --- room is kept when there is nothing to scroll); empty, the line shown with no rows; selected (a key);
        --- onSelect(key), onActivate(key). The style's `gap` is the space between columns.
        SetOptions = function(self, o)
            self.columns = K.ListColumns(o.columns or TEXT)
            self.signs = false
            for _, c in ipairs(self.columns) do
                self.signs = self.signs or c.key == "marker"
            end
            self.fixed = o.height
            self.emptyFs:SetText(o.empty and (K.Resolve(o.empty)) or "")
            self:SetCallback("OnSelect", o.onSelect and function(_, _, key)
                o.onSelect(key)
            end)
            self:SetCallback("OnActivate", o.onActivate and function(_, _, key)
                o.onActivate(key)
            end)
            self.selected, self.show = o.selected, true
            self:SetRows(o.rows)
        end,
        --- The rows: an array, or for long data { count, at = function(i) -> row }, asked only for the rows in view. The
        --- list stays where it is scrolled to, as far as the new rows reach; the picked row stays picked while it is there.
        SetRows = function(self, rows)
            rows = rows or {}
            self.rows, self.at, self.count = rows, rows.at, rows.at and rows.count or #rows
            self.icons = false
            for i = 1, self.at and min(1, self.count) or self.count do -- a source: its first row tells
                self.icons = self.icons or rowAt(self, i).icon ~= nil
            end
            if not find(self, self.selected) then
                self.selected = nil
            end
            K.RequestLayout(self)
        end,
        --- The picked row, by its key (nil or an unknown one: none), scrolled into view. No callback.
        SetSelected = function(self, key)
            choose(self, find(self, key) and key or nil, true)
        end,
        --- Moves the pick by one row, down (1) or up (-1), over headers and rows that are off, into view, and tells OnSelect:
        --- for the Up and Down keys of the text box that searches the list; the caller wires it. Returns the picked key.
        Step = function(self, by)
            by = by > 0 and 1 or -1
            local i = find(self, self.selected) or (by > 0 and 0 or self.count + 1)
            repeat
                i = i + by
            until i < 1 or i > self.count or open(self, rowAt(self, i))
            if i >= 1 and i <= self.count then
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
            row.tip = type(row.tip) == "table" and copy(row.tip) or row.tip
            return row
        end,
        --- The whole list off: no row can be picked, each looks off and says why. The caller's own controls are its own.
        SetDisabled = function(self, disabled, reason)
            K.SetReason(self, disabled, reason)
            for _, f in ipairs(self.frames) do
                K.HideTip(f)
            end
            self.disabled = disabled and true or false
            choose(self, self.selected)
        end,
        OnTokenData = function(self)
            for text in pairs(self.texts) do
                self.texts[text] = nil
            end
            K.RequestLayout(self)
        end,
        MinWidth = function() -- it takes the width it is given
            return 0
        end,
        Measure = function(self, width)
            self.inner = max(1, width - (self.fixed and K.SCROLLBAR or 0))
            self.stamp = self.stamp + 1
            place(self)
            if self.count == 0 then
                self.total = max(self.rowH, textHeight(self.emptyFs, self.inner - 2 * PAD) + 2 * PAD)
            end
            return self.fixed or self.total
        end,
        Arrange = function(self, width, height)
            self:CachedMeasure(width)
            local view, bar = self.view, self.bar
            view:SetSize(max(1, self.inner), max(1, height))
            self.viewH = height
            self.emptyFs:SetShown(self.count == 0)
            at(self.emptyFs, view, PAD, PAD)
            local most = max(0, self.total - height)
            self.scrollMax = most
            self.scroll = Snap(min(self.scroll, most), K.px)
            view:EnableMouseWheel(most > 0) -- nothing to scroll: the page scrolls
            bar:SetShown(most > 0)
            bar:SetMinMaxValues(0, most)
            bar:SetValue(self.scroll)
            bar.scrollStep = WHEEL * self.rowH -- the template's arrows
            local i = self.show and find(self, self.selected)
            self.show = false
            if i then
                reveal(self, i)
            end
            draw(self)
        end,
    })
    w.frames, w.slots, w.spare = {}, {}, {} -- the row frames; draw's own lists
    w.tops, w.depths, w.texts = {}, {}, {}
    local view = CreateFrame("Frame", nil, w.frame)
    view:SetPoint("TOPLEFT", w.frame, "TOPLEFT", 0, 0)
    view:SetClipsChildren(true)
    view:SetScript("OnMouseWheel", function(_, delta)
        scrollTo(w, w.scroll - delta * WHEEL * w.rowH)
    end)
    w.view, w.content, view.obj = view, view, w
    w.emptyFs = fontString(view, "GameFontHighlight")
    tint(w.emptyFs, "dim")
    -- the bar AceGUI's own scroll frame has
    local bar = CreateFrame("Slider", nil, w.frame, "UIPanelScrollBarTemplate")
    bar:SetScript("OnValueChanged", function(_, value) -- the template's own asks a scroll frame
        scrollTo(w, value)
    end)
    bar:SetPoint("TOPLEFT", view, "TOPRIGHT", K.SCROLLBAR - 16, -16)
    bar:SetPoint("BOTTOMLEFT", view, "BOTTOMRIGHT", K.SCROLLBAR - 16, 16)
    bar:SetWidth(16)
    bar:SetValueStep(1)
    bar:Hide()
    w.bar = bar
    return w
end)
