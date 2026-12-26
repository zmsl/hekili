local _, ns = ...
-- UI/Kit/Kit.lua (UI kit core, lane B): the applier and the machinery every kit control shares. Kit containers are
-- bare frames (review L2: never InlineGroup/SimpleGroup/TabGroup, whose hidden spacing no style can reach), registered
-- with AceGUI through its public surface only (RegisterAsContainer/RegisterAsWidget, RegisterLayout). One layout owner:
-- only the root kit control (the top one, whose parent is not a kit control) solves and applies the whole tree, in one
-- synchronous pass: widths top-down, heights measured at the width each control got (Measure), then positions; an inner
-- container's own layout calls only ask the root. The root reports its height to its AceGUI parent (width in, height
-- out: the host contract, review 3.1) and asks that parent to lay out again when its height changes later.
-- Plain frames only (review 3.3): no secure template, no protected call, so the kit works with the options open in
-- combat. Nothing here reads game state but the pixel size (PixelUtil) and the UI scale event.

local K = ns.UIKit
local AceGUI = LibStub("AceGUI-3.0")
local Facade = ns.Facade
local CreateFrame = Facade.CreateFrame
local CreateColor = CreateColor
local PixelUtil, UIParent = PixelUtil, UIParent

local type, pairs, ipairs, next, select, unpack = type, pairs, ipairs, next, select, unpack
local max, min, floor = math.max, math.min, math.floor
local geterrorhandler = geterrorhandler
local Solve = K.Solve

K.outlines = false -- the gallery's outlines switch (developer only)
K.px = nil -- UI units per screen pixel during the current layout pass
local roots = setmetatable({}, { __mode = "k" }) -- the live roots: re-laid on a UI scale change
K.passes = 0 -- layout passes run (the spec counts them)
K.created, K.live = {}, {} -- per kit type: frames built, and widgets acquired and not released (the gallery's soak)

--- UI units per screen pixel at `frame`'s scale (nil when the client gives no usable number).
function K.PixelSize(frame)
    local f = PixelUtil and PixelUtil.GetPixelToUIUnitFactor and PixelUtil.GetPixelToUIUnitFactor()
    local s = frame and frame:GetEffectiveScale()
    if type(f) == "number" and type(s) == "number" and f > 0 and s > 0 then
        return f / s
    end
end

--- Marks `w` and its kit ancestors stale (no layout); returns the root.
function K.MarkUp(w)
    w.dirty = true
    local root = w
    while root.parent and root.parent.kit do
        root = root.parent
        root.dirty = true
    end
    return root
end

--- Marks `w` and its kit ancestors stale and lays the tree out again from its root, unless the root is paused, already
--- laying out, or has no width yet (it lays out when the host gives it one).
function K.RequestLayout(w)
    local root = K.MarkUp(w)
    if root.LayoutPaused or root.inLayout or not root.layoutWidth then
        return
    end
    root:Relayout(true)
end

--- Marks every kit control under `w` stale (an outlines switch, a UI scale change, the long-text switch).
function K.MarkAll(w)
    w.dirty = true
    for _, c in ipairs(w.children or {}) do
        if c.kit then
            K.MarkAll(c)
        end
    end
    if w.action then
        K.MarkAll(w.action)
    end
end

--- Lays every live root out again (after K.MarkAll).
function K.RelayoutAll()
    for root in pairs(roots) do
        K.MarkAll(root)
        root:Relayout(true)
    end
end

AceGUI:RegisterLayout("HekiliKit", function(content)
    local w = content.obj
    if w and w.kit and w.dirty then -- AddChild, ReleaseChildren and style changes mark it; the host's repeat call is a no-op
        K.RequestLayout(w)
    end
end)

-- Textures --------------------------------------------------------------------------------------------------------

local function colorTexture(frame, layer, sub)
    local t = frame:CreateTexture(nil, layer, nil, sub)
    t:Hide()
    return t
end

local function setColor(t, token, alpha)
    local c = K.Color(token) or K.Color("text")
    t:SetColorTexture(c[1], c[2], c[3], alpha or 1)
end

-- Four edge textures `size` units thick around (0, 0, w, h) of the frame (review L6: exact pixels, no backdrop).
local function drawEdges(frame, edges, w, h, size, color, alpha, inset)
    inset = inset or 0
    for i = 1, 4 do
        local t = edges[i]
        if not t then
            t = colorTexture(frame, "BORDER")
            edges[i] = t
        end
        setColor(t, color, alpha)
        t:ClearAllPoints()
        t:Show()
    end
    local l, r, top, b = inset, w - inset, inset, h - inset
    edges[1]:SetPoint("TOPLEFT", frame, "TOPLEFT", l, -top) -- top
    edges[1]:SetSize(max(0, r - l), size)
    edges[2]:SetPoint("TOPLEFT", frame, "TOPLEFT", l, -(b - size)) -- bottom
    edges[2]:SetSize(max(0, r - l), size)
    edges[3]:SetPoint("TOPLEFT", frame, "TOPLEFT", l, -top) -- left
    edges[3]:SetSize(size, max(0, b - top))
    edges[4]:SetPoint("TOPLEFT", frame, "TOPLEFT", r - size, -top) -- right
    edges[4]:SetSize(size, max(0, b - top))
end

-- The border of a box ----------------------------------------------------------------------------------------------

-- each piece's place in the file (SetTexCoord's eight numbers), as Blizzard_SharedXML/Backdrop.lua has it: a bit off each of its eight tiles'
-- sides; the corners (from the top left), top and bottom, which lie on their side, left, right
local PIECES = {}
for i, tile in ipairs({ 4, 5, 6, 7, 2, 3, 0, 1 }) do
    local l, r, t, b = tile / 8 + 1 / 128, tile / 8 + 15 / 128, 1 / 16, 15 / 16
    PIECES[i] = (i == 5 or i == 6) and { l, b, r, b, l, t, r, t } or { l, t, l, b, r, t, r, b }
end

--- A border for a box on `frame`; it has no texture until it is drawn.
function K.NewBorder(frame)
    return { frame = frame }
end

--- Draws it round (x, y, w, h) of its frame, or hides it (no `color`): a colour token for a state, "line" for none, "quiet" for one that
--- is off. Nothing to do when nothing changed.
function K.DrawBorder(p, w, h, color, x, y)
    local art = K.Theme.border
    local same = p.w == w and p.h == h and p.x == x and p.y == y and p.px == K.px
    if p.color == color and (same or not color) then
        return
    end
    p.w, p.h, p.color, p.x, p.y, p.px = w, h, color, x, y, K.px
    if not color then
        for i = 1, #p do
            p[i]:Hide()
        end
        return
    end
    local plain = art.plain * (color == "quiet" and art.quiet or 1)
    local r, g, b = plain, plain, plain
    if color ~= "line" and color ~= "quiet" then
        local c = K.Color(color)
        r, g, b = c[1], c[2], c[3]
    end
    local px = K.px or 1
    local s = floor(min(art.size, w / 2, h / 2) / px + 1e-6) * px -- down: two corners never pass a low box's height
    for i = 1, 8 do
        local t = p[i]
        if not t then
            t = colorTexture(p.frame, "BORDER")
            t:SetTexture(art.file)
            t:SetTexCoord(unpack(PIECES[i]))
            t:SetDesaturated(true) -- the colour is ours
            p[i] = t
        end
        t:SetVertexColor(r, g, b)
        local right, low = i == 2 or i == 4 or i == 8, i == 3 or i == 4 or i == 6
        local wide, high = (i == 5 or i == 6) and w - 2 * s or s, i > 6 and h - 2 * s or s
        t:ClearAllPoints()
        t:SetPoint(
            "TOPLEFT",
            p.frame,
            "TOPLEFT",
            (x or 0) + (right and w - s or (i == 5 or i == 6) and s or 0),
            -(y or 0) - (low and h - s or i > 6 and s or 0)
        )
        t:SetSize(max(wide, 0.01), max(high, 0.01))
        t:SetShown(wide > 0 and high > 0)
    end
end

--- The colour of a box's border by its state, the first that holds: off (or only to read), wrong, the player's keys are in it.
function K.BorderColor(off, wrong, keys)
    local look = K.Theme.look
    return off and look.off.edge or wrong and "bad" or keys and look.keyboard.edge or "line"
end

--- The border goes to another frame (the accent round a stock button, which has its own pool); drawn again at its next draw.
function K.MoveBorder(p, frame)
    if p.frame ~= frame then
        p.frame = frame
        for i = 1, #p do
            p[i]:ClearAllPoints()
            p[i]:SetParent(frame)
        end
        K.DrawBorder(p)
    end
end

--- A box's fill (or what lights it) on `frame`, under the border's line.
function K.FillBox(fill, frame)
    local i = K.Theme.border.inset
    fill:ClearAllPoints()
    fill:SetPoint("TOPLEFT", frame, "TOPLEFT", i, -i)
    fill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -i, i)
end

--- The inside of a box: black over its ground, as much as the theme's `inside` has for `kind` ("text", "quiet"), under the line of the
--- border on `frame` (nil: the caller places it).
function K.LayInside(fill, kind, frame)
    if frame then
        K.FillBox(fill, frame)
    end
    fill:SetColorTexture(0, 0, 0, K.Theme.inside[kind])
end

--- The colour such an inside comes to on the ground `token` (no `kind`: the ground's own).
function K.InsideColor(token, kind)
    local c, k = K.Color(token), 1 - (kind and K.Theme.inside[kind] or 0)
    return c[1] * k, c[2] * k, c[3] * k
end

--- What the look of a heading (K.Theme.heading) has beside its name, a texture on `frame`; K.LayHeading shows and places it.
function K.NewHeading(frame)
    local t, c = frame:CreateTexture(nil, "BACKGROUND"), K.Color(K.Theme.heading.ink)
    local alpha = K.Theme.heading[K.Theme.heading.look].alpha or 0
    t:SetColorTexture(1, 1, 1, 1)
    t:SetGradient("HORIZONTAL", CreateColor(c[1], c[2], c[3], alpha), CreateColor(c[1], c[2], c[3], 0))
    return t
end

--- `t` for the heading in the frame `f` whose name, the text `fs`, begins at `x`: its line is `h` high, with its middle `down` under `f`'s.
function K.LayHeading(t, f, fs, x, h, down)
    local look = K.Theme.heading[K.Theme.heading.look]
    t:SetShown(look.alpha ~= nil)
    local from = look.high and x + fs:GetUnboundedStringWidth() + K.Space(look.gap) or x - (look.out or 0)
    t:SetPoint("LEFT", f, "LEFT", from, -down)
    t:SetPoint("RIGHT", f, "RIGHT", 0, -down)
    t:SetHeight(look.high or h)
end

--- The room over a heading that is not the first.
function K.HeadingRoom()
    return K.Space(K.Theme.heading[K.Theme.heading.look].room)
end

--- A heading's resolved text: a spell's name in it has the heading's colour, not its own.
function K.HeadingText(text)
    return text:find("|c", 1, true) and text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or text
end

--- The sign that text goes on below: a fade over its last line, made once and shown by its owner. It takes no mouse.
function K.NewFade(frame)
    local fade = CreateFrame("Frame", nil, frame)
    fade.shade = fade:CreateTexture(nil, "ARTWORK")
    fade.shade:SetAllPoints(fade)
    fade.shade:SetColorTexture(1, 1, 1, 1)
    fade:Hide()
    return fade
end

--- Over the lowest `h` of `view`, above all that is in it, into what is behind: the ground `token`, in a box of the inside `kind`.
function K.PlaceFade(fade, view, w, h, token, kind)
    fade:ClearAllPoints()
    fade:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 0, 0)
    fade:SetSize(w, h)
    fade:SetFrameLevel((view:GetFrameLevel() or 1) + 20)
    if fade.token ~= token or fade.kind ~= kind then
        fade.token, fade.kind = token, kind
        local r, g, b = K.InsideColor(token, kind)
        fade.shade:SetGradient("VERTICAL", CreateColor(r, g, b, 1), CreateColor(r, g, b, 0))
    end
end

local function hideEdges(edges)
    for i = 1, 4 do
        if edges[i] then
            edges[i]:Hide()
        end
    end
end

-- The base every kit control shares -------------------------------------------------------------------------------

local Base = {}
K.Base = Base

--- A new style from the control type's defaults and `override` (validated: a bad key raises).
function Base:SetStyle(override)
    self.style = override and K.MergeStyle(self.defaultStyle, override) or self.baseStyle
    K.RequestLayout(self)
end

-- AceGUI:Create resets every container to its "List" layout; a kit control keeps the kit's.
function Base:SetLayout()
    self.LayoutFunc = AceGUI:GetLayout("HekiliKit")
end

--- The control's height at `w`, cached until it is marked stale or asked at another width.
function Base:CachedMeasure(w)
    if self.dirty or self.mw ~= w then
        self.mh = self:Measure(w)
        self.mw, self.dirty = w, false
    end
    return self.mh
end

function Base:Measure()
    return 0
end

function Base:MinWidth()
    return 0
end

--- The narrowest width the control shows whole at (no truncation, a field's label in at most two lines): a grid
--- uses fewer columns rather than give it less (Solver.lua).
function Base:FitWidth()
    return 0
end

--- Sizes the frame to (w, h) and lays out what is inside it. The one place that sets a control's level, over what it sits in:
--- one from the pool may keep a level it was given in another window (nobody says a new parent takes it away), and under its
--- row it would take no click. Who wants it higher (a search box's x) raises it after this.
function Base:KitPlace(w, h)
    local f = self.frame
    local parent = f:GetParent()
    local level = parent and (parent:GetFrameLevel() or 0) + 1
    if level and f:GetFrameLevel() ~= level then
        f:SetFrameLevel(level)
    end
    f:SetSize(w, h)
    f.width, f.height = w, h
    self:Arrange(w, h)
    self:DrawOutline(w, h)
    self:Finished(w, h)
end

function Base:Arrange() end

--- AceGUI's LayoutFinished(width, height), as the stock layouts call it on a container once it is laid out.
function Base:Finished(w, h)
    if self.LayoutFinished then
        self:LayoutFinished(w, h)
    end
end

local OUTLINE = { container = "link", field = "advanced", widget = "gold" }

--- The gallery's outlines: each control's box, its padding box, and its type name.
function Base:DrawOutline(w, h)
    local o = self.outline
    if not K.outlines then
        if o then
            hideEdges(o.box)
            hideEdges(o.pad)
            o.name:Hide()
        end
        return
    end
    if not o then
        o = { box = {}, pad = {}, name = self.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall") }
        self.outline = o
    end
    local px = K.px or 1
    drawEdges(self.frame, o.box, w, h, px, OUTLINE[self.kitKind] or "gold", 0.9)
    local s = self.style
    local pt = s and s.padding and K.Edges(s.padding)
    if pt and (pt[1] > 0 or pt[2] > 0) then
        drawEdges(self.frame, o.pad, w, h, px, "dim", 0.6, K.Space(pt[1]))
    else
        hideEdges(o.pad)
    end
    o.name:SetText(self.type)
    o.name:SetTextColor(1, 1, 1, 0.8)
    o.name:ClearAllPoints()
    o.name:SetPoint("BOTTOMRIGHT", self.frame, "BOTTOMRIGHT", -1, 1)
    o.name:Show()
end

--- The root's whole pass: measure at the host's width, place, then report the height.
local function layoutPass(self)
    local w = self.layoutWidth
    K.passes = K.passes + 1
    K.px = K.PixelSize(self.frame)
    local h = self:CachedMeasure(w)
    self:Arrange(w, h)
    self:DrawOutline(w, h)
    self:Finished(w, h)
    return h
end

function Base:Relayout(notify)
    if self.inLayout or not self.layoutWidth then
        return
    end
    self.inLayout = true
    local ok, h = pcall(layoutPass, self)
    self.inLayout = false
    if not ok then
        geterrorhandler()(h)
        return
    end
    if h ~= self.lastH then
        self.lastH = h
        self.frame:SetHeight(h)
        self.frame.height = h
        local p = self.parent
        if notify and p and not p.kit and p.DoLayout then
            p:DoLayout() -- the host's own layout reads the new height (review 3.1 consequence 2)
        end
    end
end

K.SCROLLBAR = 20 -- AceGUI's ScrollFrame gives its content 20 units less while its bar shows (FixScroll, OnWidthSet)
K.DIVIDER = "\001divider" -- in a choice's order: a line there (HekiliKitChoice); no typed name can be it

--- AceGUI's SetWidth hook: a root lays its tree out at once (in one pass, before the host reads its height);
--- a control inside a kit container ignores it (its root placed it). In AceGUI's ScrollFrame the root always lays out
--- as if the bar showed (review L1): the bar coming or going at the scroll threshold never changes the layout width.
function Base:OnWidthSet(width)
    local p = self.parent
    if p and p.kit then
        return
    end
    if p and p.type == "ScrollFrame" and not p.scrollBarShown and not self.fixed then -- `fixed`: its width is its own
        width = width - K.SCROLLBAR
    end
    roots[self] = true
    if width ~= self.layoutWidth or self.dirty then
        self.layoutWidth = width
        self:Relayout(false)
    end
end

function Base:OnHeightSet() end

--- The reset every kit control runs on acquire (AceGUI's Release clears only userdata, callbacks and sizes: review 3.2).
function Base:KitAcquire()
    K.live[self.type] = (K.live[self.type] or 0) + 1
    self.style = self.baseStyle
    self.LayoutFinished = nil -- a caller-set hook (AceGUI containers take it per instance)
    self.parent = nil -- AceGUI's Release keeps it; RequestLayout and OnWidthSet read it before the next AddChild
    self.dirty, self.mw, self.mh = true, nil, nil
    self.layoutWidth, self.lastH, self.inLayout, self.solvedW, self.kitHidden = nil, nil, false, nil, nil
    self.LayoutPaused, self.reason, self.formColumns = nil, nil, nil
    if self.outline then
        hideEdges(self.outline.box)
        hideEdges(self.outline.pad)
        self.outline.name:Hide()
    end
    self.frame:SetAlpha(1)
end

function Base:KitRelease()
    K.live[self.type] = (K.live[self.type] or 0) - 1
    roots[self] = nil
    K.Unwait(self)
    K.HideTip(self.frame)
end

-- Containers ------------------------------------------------------------------------------------------------------

local Container = {}
K.Container = Container

-- The solver's view of a child: a kit control measures itself; a stock AceGUI widget is an adapter (its frame's height,
-- its own width as the natural width).
local function kidEntry(c)
    local e = c.kitEntry
    if not e then
        e = {}
        e.measure = function(w)
            if c.kit then
                return c:CachedMeasure(w)
            end
            return c.frame.height or c.frame:GetHeight() or 0
        end
        c.kitEntry = e
    end
    e.style = c.kit and c.style or nil
    e.width = c.kit and c:MinWidth() or (type(c.width) == "number" and c.width or c.frame.width or 0)
    e.fit = c.kit and c:FitWidth() or 0
    return e
end

K.KidEntry = kidEntry -- a container that picks its own laid-out children (the check-box grid's shown cells)

--- The children the solver lays out (a card's action slot is drawn by the card itself).
function Container:LayoutKids()
    local kids, n = self.kids, 0
    if self.formColumns then
        self.formColumns.width = nil -- worked out again (Field:FormColumns)
    end
    for _, c in ipairs(self.children) do
        if c ~= self.action and c ~= self.footer and not c.kitHidden then
            n = n + 1
            kids[n] = kidEntry(c)
            self.kidWidgets[n] = c
        end
    end
    for i = n + 1, #kids do
        kids[i], self.kidWidgets[i] = nil, nil
    end
    return kids
end

function Container:AddChild(...)
    K.MarkUp(self) -- the ancestors too: a paused inner container's change still shows when only the page is laid out
    return AceGUI.WidgetContainerBase.AddChild(self, ...)
end

function Container:AddChildren(...)
    K.MarkUp(self) -- the ancestors too: a paused inner container's change still shows when only the page is laid out
    return AceGUI.WidgetContainerBase.AddChildren(self, ...)
end

function Container:ReleaseChildren()
    K.MarkUp(self) -- the ancestors too: a paused inner container's change still shows when only the page is laid out
    return AceGUI.WidgetContainerBase.ReleaseChildren(self)
end

function Container:Measure(w)
    local _, h = Solve(self.style, w, self:LayoutKids(), self.rects, K.px)
    self.solvedW, self.columnsUsed = w, self.rects.cols
    return h
end

--- Hides (or shows again) a child of a kit container in place: it takes no room; one layout, nothing rebuilt.
function K.SetHidden(w, hidden)
    hidden = hidden and true or nil
    if w.kitHidden == hidden then
        return
    end
    w.kitHidden = hidden
    if hidden then
        w.frame:Hide()
    else
        w.frame:Show()
    end
    if w.parent and w.parent.kit then
        K.RequestLayout(w.parent)
    end
end

--- The natural width: a row's children side by side, a column's or a grid's widest child, plus padding and border.
function Container:MinWidth()
    local s, kids = self.style, self:LayoutKids()
    local pt = K.Edges(s.padding, self.edgeScratch)
    local bw = s.border and s.border.size * (K.px or 1) or 0 -- pixels, as the solver counts them
    local gap = type(s.gap) == "table" and K.Space(s.gap.column) or K.Space(s.gap)
    local sum, widest = 0, 0
    for i, e in ipairs(kids) do
        sum = sum + e.width + (i > 1 and gap or 0)
        widest = max(widest, e.width)
    end
    local inner = (s.layout ~= "grid" and s.direction == "row") and sum or widest
    return inner + pt[2] + pt[4] + 2 * bw
end

--- Places each child on its rectangle (shifted down by `dy`, a card's header) and draws the box.
function Container:ArrangeKids(w, h, dy)
    if self.solvedW ~= w or self.dirty then
        self:Measure(w)
    end
    local content = self.content
    for i, c in ipairs(self.kidWidgets) do
        local r = self.rects[i]
        local f = c.frame
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", content, "TOPLEFT", r.x, -(r.y + (dy or 0)))
        if c.kit then
            c:KitPlace(r.w, r.h)
        else
            c:SetWidth(r.w)
        end
    end
    self:DrawBox(w, h)
end

function Container:Arrange(w, h)
    self:ArrangeKids(w, h, 0)
end

--- The style's background and border (four textures, `size` pixels, at least one pixel).
function Container:DrawBox(w, h)
    local s = self.style
    if s.background then
        local bg = self.bg
        if not bg then
            bg = colorTexture(self.frame, "BACKGROUND")
            self.bg = bg
        end
        setColor(bg, s.background)
        bg:ClearAllPoints()
        bg:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 0, 0)
        bg:SetSize(w, h)
        bg:Show()
    elseif self.bg then
        self.bg:Hide()
    end
    local bd = s.backdrop and K.Theme.backdrop[s.backdrop]
    -- The client draws it on the frame itself, under its texts and all in it, as the panes have theirs. A child frame one level under the
    -- frame would not stay there: AceGUI takes a pooled card off every parent, which is level 0, and the client makes 10000, its highest,
    -- of a child that would go below that; every window over that card then stood there too, with nothing over anything.
    local f = self.frame
    f:SetBackdrop(bd and bd.backdrop or nil)
    if bd then
        f:SetBackdropColor(bd.color[1], bd.color[2], bd.color[3], bd.color[4])
        f:SetBackdropBorderColor(bd.border[1], bd.border[2], bd.border[3], bd.border[4])
    end
    local b = s.border
    if b and b.size > 0 then
        local px = K.px or 1
        drawEdges(self.frame, self.edges, w, h, max(px, b.size * px), b.color, 1)
    else
        hideEdges(self.edges)
    end
end

function Container:PauseLayout()
    self.LayoutPaused = true
end

function Container:ResumeLayout()
    self.LayoutPaused = nil
end

-- Construction ----------------------------------------------------------------------------------------------------

local function mixin(widget, ...)
    for i = 1, select("#", ...) do
        for k, v in pairs((select(i, ...))) do
            widget[k] = v
        end
    end
end

--- A kit container on a bare frame: `kind` "container" or "field", `defaultStyle` its type's style, `methods` its own.
function K.NewContainer(typeName, kind, defaultStyle, methods)
    K.created[typeName] = (K.created[typeName] or 0) + 1
    local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    frame:Hide()
    local widget = {
        type = typeName,
        kit = true,
        kitKind = kind,
        frame = frame,
        content = frame,
        defaultStyle = defaultStyle,
        baseStyle = K.MergeStyle(nil, defaultStyle), -- validates the defaults
        rects = {},
        kids = {},
        kidWidgets = {},
        edges = {},
        edgeScratch = {},
    }
    mixin(widget, Base, Container, methods)
    AceGUI:RegisterAsContainer(widget)
    return widget
end

--- A kit leaf widget (text, divider) on a bare frame, or one of `frameType` and the client's `template` (the icon button's).
function K.NewWidget(typeName, defaultStyle, methods, frameType, template)
    K.created[typeName] = (K.created[typeName] or 0) + 1
    local frame = CreateFrame(frameType or "Frame", nil, UIParent, template)
    frame:Hide()
    local widget = {
        type = typeName,
        kit = true,
        kitKind = "widget",
        frame = frame,
        defaultStyle = defaultStyle,
        baseStyle = K.MergeStyle(nil, defaultStyle), -- validates the defaults
    }
    mixin(widget, Base, methods)
    AceGUI:RegisterAsWidget(widget)
    return widget
end

-- A hidden font string for natural widths (a button's text) -------------------------------------------------------

local measurer
local function measure(text, font)
    if not measurer then
        local f = CreateFrame("Frame", nil, UIParent)
        f:Hide()
        measurer = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        measurer:SetWordWrap(true)
        measurer:SetPoint("TOPLEFT") -- one anchor: its SetWidth holds (an unanchored string may not measure)
    end
    measurer:SetFontObject(font or "GameFontNormal")
    measurer:SetText(text or "")
    return measurer
end

--- The width `text` takes in `font` (one line, unbounded).
function K.TextWidth(text, font)
    return measure(text, font):GetUnboundedStringWidth()
end

--- The height `text` takes in `font` wrapped at width `w` (0 when empty). The measurer has one anchor, so SetWidth
--- holds: a font string anchored on two sides (the stock Button's) keeps its anchored width instead (review m1).
--- `anywhere`: a word longer than the line goes on in the next (a font string with SetNonSpaceWrap), else it is cut there.
function K.TextHeight(text, font, w, anywhere)
    if (text or "") == "" then
        return 0
    end
    local fs = measure(text, font)
    fs:SetNonSpaceWrap(anywhere and true or false)
    fs:SetWidth(max(1, w))
    return fs:GetStringHeight()
end

--- The widest piece of `text` that cannot wrap, in `font`: a word, or a |W..|w group (an icon and its name, as
--- Hekili:GetSpellLinkWithTexture draws them) with the word glued to it. A label narrower than this truncates.
function K.WidestUnit(text, font)
    local s = (text or ""):gsub("|W(.-)|w", function(inner)
        return "|W" .. inner:gsub(" ", "\1") .. "|w"
    end)
    local widest = 0
    for unit in s:gmatch("%S+") do
        widest = max(widest, K.TextWidth((unit:gsub("\1", " ")), font))
    end
    return widest
end

-- UI scale: re-lay every live root (review L6) ----------------------------------------------------------------------

local scale = CreateFrame("Frame")
scale:RegisterEvent("UI_SCALE_CHANGED")
scale:RegisterEvent("DISPLAY_SIZE_CHANGED") -- the pixel factor follows the physical height too
scale:SetScript("OnEvent", function()
    if next(roots) then
        K.RelayoutAll()
    end
end)
