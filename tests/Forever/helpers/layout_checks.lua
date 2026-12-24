-- tests/Forever/helpers/layout_checks.lua (APL editor plan, lane H2; design §8.3, V30-V41, V87-V90): layout checks for
-- the UI kit, measured on the harness's solved rects and compared with the kit's own theme, style and metric values
-- (never typed numbers). L.new(W, K) returns a checker: each check appends to `bad` and counts what it compared in
-- `n`, so a caller can tell a pass from a check that looked at nothing.
--
-- Tolerance: none at px 1; at another pixel size one pixel (K.px): the kit snaps positions and widths to pixels, so
-- an exact token is off by less than one (L2453 M7, V33).
--
-- L.sweep resizes a page both ways (V88-V90) and L.fold folds a card (V39); a view's own spec calls them with its page
-- and asserts every result empty. The kit's full sweep (every width, every language, px 1 and 0.64; about 15 minutes
-- or more) is opt-in, for a change under UI/Kit:
--   KIT_SWEEP_FULL=1 LJ_JIT=off scripts/busted_lj.sh --exclude-tags=puc tests/Forever/ui_layout_sweep_spec.lua
local L = {}

-- what the library knows of a widget type; a caller adds its own with L.register
local KINDS = {}

--- Tells the checks about a widget type (nil `def` forgets it): def.laid, a container whose children the solver places;
--- def.control(W, w), a form row's control as { left, right, top, bottom }; def.parts, what it draws itself (field
--- names of regions or widgets), none over another; def.drawn[part](rect, K.Metrics, W, w), the rect that part really paints
--- when its frame is larger; def.apart = { a, b }, two parts side by side K.Metrics.GAP apart; def.band(W, w,
--- K.Theme.size), the height of a form row's control and of what stands between it and the issue slot, for a type that
--- is not the theme's one control high. A field type that is not registered is reported, not measured.
function L.register(type, def)
    KINDS[type] = def
end

local function laidType(w)
    return KINDS[w.type] and KINDS[w.type].laid
end

local function union(a, b)
    return {
        left = math.min(a.left, b.left),
        right = math.max(a.right, b.right),
        top = math.min(a.top, b.top),
        bottom = math.max(a.bottom, b.bottom),
    }
end

for _, t in ipairs({ "HekiliKitPage", "HekiliKitRow", "HekiliKitCard", "HekiliKitNotice" }) do
    L.register(t, { laid = true })
end
L.register("HekiliKitInput", {
    parts = { "label", "issueFs", "box", "previewTex", "lens", "clear" },
    drawn = { -- the two signs of a search box stand in the box, beside its text
        box = function(r, _, W, w)
            return w.search and W.rect(w.edit) or r
        end,
    },
    band = function(_, w, S) -- a search box stands beside its chips: no issue slot
        return S.control, w.search and -S.issue or 0
    end,
    control = function(W, w) -- with a preview, its square starts the field column
        local box = W.rect(w.box)
        return w.preview and union(W.rect(w.previewTex), box) or box
    end,
})
L.register("HekiliKitChoice", {
    parts = { "label", "issueFs", "dd" },
    control = function(W, w)
        return W.rect(w.dd.frame)
    end,
})
L.register("HekiliKitSelect", {
    parts = { "label", "issueFs", "dd" },
    control = function(W, w)
        return W.rect(w.dd.frame)
    end,
})
L.register("HekiliKitSlider", {
    parts = { "label", "issueFs", "slider", "box" },
    apart = { "slider", "box" },
    control = function(W, w)
        return union(W.rect(w.slider), W.rect(w.box.frame))
    end,
})
L.register("HekiliKitToggle", {
    parts = { "label", "issueFs", "cb", "descFs", "imageTex" },
    drawn = {
        cb = function(r, M) -- the whole row toggles; the box is what shows
            return { left = r.left, right = r.left + M.BOX, top = r.top, bottom = r.top + M.BOX }
        end,
    },
    control = function(W, w)
        return W.rect(w.cb.frame)
    end,
})
L.register("HekiliKitText", { parts = { "fs" } })
L.register("HekiliKitCode", {
    parts = { "label", "issueFs", "box", "hintFs" },
    band = function(W, w, S) -- its box is as high as its text, the caret hint's line under it
        local r = W.rect(w.box)
        return r.bottom - r.top, w.cell and -S.issue or w.hint and S.issue or 0 -- a cell keeps no line for an issue
    end,
    control = function(W, w)
        return W.rect(w.box)
    end,
})

local function walk(w, fn, parent)
    fn(w, parent)
    for _, c in ipairs(w.children or {}) do
        walk(c, fn, w)
    end
end
L.walk = walk

--- The first widget under `root` (root included) that `want(w)` accepts.
function L.find(root, want)
    local found
    walk(root, function(w)
        found = found or (want(w) and w) or nil
    end)
    return assert(found, "layout_checks: no such widget")
end

function L.card(root, title)
    return L.find(root, function(w)
        return w.type == "HekiliKitCard" and w.rawTitle == title
    end)
end

function L.new(W, K)
    local C = { bad = {}, n = 0 }
    local S = K.Theme.size

    local function tol()
        return (K.px == nil or K.px == 1) and 0.01 or K.px + 1e-6
    end
    local function rect(o)
        return W.rect(o.frame or o)
    end
    local function near(got, want, what)
        C.n = C.n + 1
        if math.abs(got - want) > tol() then
            C.bad[#C.bad + 1] = ("%s: %.2f, want %.2f"):format(what, got, want)
        end
    end
    local function atLeast(got, want, what)
        C.n = C.n + 1
        if got < want - tol() then
            C.bad[#C.bad + 1] = ("%s: %.2f, want at least %.2f"):format(what, got, want)
        end
    end
    local function ok(cond, what)
        C.n = C.n + 1
        if not cond then
            C.bad[#C.bad + 1] = what
        end
    end

    local function name(w)
        return w.type .. (w.rawTitle and (" " .. w.rawTitle) or w.rawLabel and (" " .. w.rawLabel) or "")
    end

    -- shown, and not a container with nothing shown in it (it has no height, so no place either)
    local function there(w)
        if not w.frame:IsVisible() then
            return false
        end
        for _, k in ipairs(w.children or {}) do
            if k.frame:IsShown() then
                return true
            end
        end
        return not w.children or (w.frame:GetHeight() or 0) > 0
    end

    -- the widgets the container's solver placed, shown ones only
    local function laid(w)
        local out = {}
        for i, k in ipairs(w.kidWidgets or {}) do
            if w.kids[i] and there(k) then
                out[#out + 1] = k
            end
        end
        return out
    end

    local function gaps(w)
        local g = w.style.gap
        if type(g) == "table" then
            return K.Space(g.row), K.Space(g.column)
        end
        return K.Space(g), K.Space(g)
    end

    --- V30: a card's content sits inside its own padding (never on the backdrop's bevel); its title and blurb on the
    --- padding's left edge.
    function C.cardInsets(card)
        if card.collapsed then
            return
        end
        local s, r, what = card.style, rect(card), name(card)
        local bw = s.border and s.border.size * (K.px or 1) or 0
        local pad = K.Edges(s.padding)
        local bevel = s.backdrop and K.Theme.backdrop[s.backdrop].inset or 0
        for i = card.collapsible and 2 or 1, 4 do -- the bar of a card that folds stands between the bevel and the content
            atLeast(pad[i], bevel, what .. " padding under the backdrop's inset, side " .. i)
        end
        local kids = laid(card)
        if card.blurb:IsShown() and (card.blurb:GetText() or "") ~= "" then
            near(W.rect(card.blurb).left - r.left, pad[4] + bw, what .. " blurb left inset")
        end
        if not card.collapsible and (card.title:GetText() or "") ~= "" then
            near(W.rect(card.title).left - r.left, pad[4] + bw, what .. " title left inset")
            near(W.rect(card.title).top - r.top, pad[1] + bw, what .. " title top inset")
        end
        local edge = r.right - pad[2] - bw
        if card.action then
            near(rect(card.action).right, edge, what .. " action right inset")
        end
        if card.info and card.infoIcon.frame:IsShown() then -- at the title row's end, before the action
            local before = card.action and rect(card.action).left - K.Metrics.GAP or edge
            near(rect(card.infoIcon).right, before, what .. " info icon right edge")
        end
        if card.footer then
            local f = rect(card.footer)
            near(f.left - r.left, pad[4] + bw, what .. " footer left inset")
            near(f.right, edge, what .. " footer right inset")
        end
        if #kids == 0 then
            return
        end
        local left, right, bottom, top = math.huge, -math.huge, -math.huge, math.huge
        for _, k in ipairs(kids) do
            local kr = rect(k)
            left, right = math.min(left, kr.left), math.max(right, kr.right)
            top, bottom = math.min(top, kr.top), math.max(bottom, kr.bottom)
        end
        near(left - r.left, pad[4] + bw, what .. " left inset")
        if s.layout == "grid" or s.direction ~= "row" then
            near(r.right - right, pad[2] + bw, what .. " right inset")
        else
            atLeast(r.right - right, pad[2] + bw, what .. " right inset")
        end
        local blurb = card.blurb:IsShown() and (card.blurb:GetText() or "") ~= ""
        local gap = gaps(card)
        if card.collapsible then
            local head = S.header + (blurb and W.rect(card.blurb).height + gap or 0)
            near(top - r.top, head + pad[1] + bw, what .. " first row under the header bar")
        elseif blurb then
            near(top - W.rect(card.blurb).bottom, gap, what .. " first row under the blurb")
        elseif (card.title:GetText() or "") ~= "" then
            local under = W.rect(card.title).bottom
            local need = card.action and rect(card.action).bottom + K.Space("xs") - under or 0 -- a high action's
            near(top - under, math.max(gap, need), what .. " first row under the title")
        end
        if card.action and not card.collapsible then
            atLeast(rect(card.action).top - r.top, bevel + bw, what .. " action under the bevel")
            atLeast(top - rect(card.action).bottom, K.Space("xs"), what .. " action over the first row")
        end
        if card.footer then
            near(r.bottom - rect(card.footer).bottom, pad[3] + bw, what .. " footer bottom inset")
        elseif not card.maxLines then
            -- a card stretched to the one beside it, which ends at the same edge, has free height under its last row
            local stretched = false
            for _, k in
                ipairs(
                    card.frame:GetHeight() > card:CachedMeasure(card.frame:GetWidth()) + tol() and laid(card.parent)
                        or {}
                )
            do
                local kr = rect(k)
                local beside = kr.left > r.right or kr.right < r.left
                stretched = stretched or beside and math.abs(kr.bottom - r.bottom) <= tol()
            end
            local check = stretched and atLeast or near
            check(r.bottom - bottom, pad[3] + bw, what .. " bottom inset")
        end
    end

    --- V87: the space between neighbours in a line, and between lines, is the style's gap.
    function C.gaps(w)
        if w.collapsed then
            return
        end
        local gapR, gapC = gaps(w)
        local items = {}
        for i, k in ipairs(laid(w)) do
            items[i] = { r = rect(k), what = name(k) }
        end
        table.sort(items, function(a, b)
            if math.abs(a.r.top - b.r.top) > tol() then
                return a.r.top < b.r.top
            end
            return a.r.left < b.r.left
        end)
        local lines = {}
        for _, it in ipairs(items) do
            local line = lines[#lines]
            if line and it.r.top < line.bottom - tol() then
                line[#line + 1] = it
                line.bottom = math.max(line.bottom, it.r.bottom)
            else
                lines[#lines + 1] = { it, top = it.r.top, bottom = it.r.bottom }
            end
        end
        for i, line in ipairs(lines) do
            if i > 1 then
                near(line.top - lines[i - 1].bottom, gapR, name(w) .. " row gap above line " .. i)
            end
            table.sort(line, function(a, b)
                return a.r.left < b.r.left
            end)
            if w.style.justify ~= "between" then
                for j = 2, #line do
                    near(line[j].r.left - line[j - 1].r.right, gapC, name(w) .. " column gap before " .. line[j].what)
                end
            end
        end
    end

    -- `cut`: in a card's cut body, only what the scroll shows counts; elsewhere the page's own scroll must not clip,
    -- or a child past the page's edge would pass
    local function shownRect(o, cut)
        if not o:IsShown() or rawget(o, "__kind") == "FontString" and (o:GetText() or "") == "" then
            return nil -- an empty string has no height, so the client draws nothing
        end
        if cut then
            return W.visibleRect(o)
        end
        return W.rect(o)
    end

    local function apart(a, b)
        return a.right <= b.left + tol()
            or b.right <= a.left + tol()
            or a.bottom <= b.top + tol()
            or b.bottom <= a.top + tol()
    end

    --- V41: no two shown siblings of a container overlap.
    function C.overlap(w)
        local list = {}
        for _, k in ipairs(laid(w)) do
            list[#list + 1] = k
        end
        list[#list + 1] = w.action
        list[#list + 1] = w.footer
        for i = 1, #list do
            local a = shownRect(list[i].frame, w.maxLines)
            for j = i + 1, #list do
                local b = shownRect(list[j].frame, w.maxLines)
                if a and b then
                    ok(apart(a, b), ("%s: %s overlaps %s"):format(name(w), name(list[i]), name(list[j])))
                end
            end
        end
    end

    local function inside(child, parent, what, cut)
        local c = shownRect(child, cut)
        if not c then
            return
        end
        local p = W.rect(parent)
        atLeast(c.left, p.left, what .. " past the left edge")
        atLeast(p.right, c.right, what .. " past the right edge")
        atLeast(c.top, p.top, what .. " past the top edge")
        atLeast(p.bottom, c.bottom, what .. " past the bottom edge")
    end

    local function unknown(w)
        ok(false, ("unknown field type %s: register it with layout_checks.register"):format(w.type))
    end

    --- V41: every widget and every drawn part stays inside its parent.
    function C.overflow(w, parent)
        if parent then
            -- a list with controls draws all its rows: what is below its fold counts as a cut card's
            local scrolls = parent.type == "HekiliKitList" and (parent.scrollMax or 0) > 0
            inside(w.frame, parent.frame, name(w), parent.maxLines or scrolls)
        end
        if w.issueFs and not KINDS[w.type] then -- a field: its parts would go unchecked
            unknown(w)
        end
        local kind = KINDS[w.type] or {}
        for _, part in ipairs(kind.parts or {}) do
            local o = w[part]
            if o then
                inside(o.frame or o, w.frame, name(w) .. " " .. part)
            end
        end
    end

    --- V41: what a widget draws itself never overlaps; a slider's bar ends the kit's gap before its value box; outside a
    --- form, a control beside its name ends at the field's right edge.
    function C.parts(w)
        local kind, shown = KINDS[w.type] or {}, {}
        for _, part in ipairs(kind.parts or {}) do
            local o = w[part]
            local r = o and shownRect(o.frame or o)
            if r then
                local drawn = kind.drawn and kind.drawn[part]
                shown[part] = drawn and drawn(r, K.Metrics, W, w) or r
                for other, a in pairs(shown) do
                    if other ~= part then
                        ok(apart(a, shown[part]), ("%s: its %s overlaps its %s"):format(name(w), other, part))
                    end
                end
            end
        end
        local a, b = kind.apart and shown[kind.apart[1]], kind.apart and shown[kind.apart[2]]
        if a and b then
            near(b.left - a.right, K.Metrics.GAP, ("%s: gap before its %s"):format(name(w), kind.apart[2]))
        end
        local c = w.oneLine and not w.form and C.control(w)
        if c then
            near(c.right, rect(w).right, name(w) .. " control right edge")
        end
    end

    --- What stands in one cell of a list's row stands on one line, unless it has no room even with each as narrow as it is high.
    function C.oneLine(list)
        for _, f in ipairs(list.frames) do
            for key, cell in pairs(f:IsVisible() and f.row and f.row.cells or {}) do
                local kids = laid(cell) -- none: the cell is a control itself
                local gap = kids[2] and select(2, gaps(cell))
                if gap and #kids * (S.control + gap) - gap <= rect(cell).width then
                    for i = 2, #kids do
                        ok(
                            rect(kids[i]).top < rect(kids[1]).bottom,
                            ("%s in a row's %s is under the first"):format(name(kids[i]), key)
                        )
                    end
                end
            end
        end
    end

    --- V90: no label, title, blurb or text is cut. (The issue slot and a folded card's summary are one line by design.)
    function C.truncation(w)
        for _, part in ipairs({ "label", "title", "blurb", "fs" }) do
            local fs = w[part]
            if type(fs) == "table" and fs.IsTruncated and fs:IsShown() and (fs:GetText() or "") ~= "" then
                ok(not fs:IsTruncated(), ("%s: %s is cut"):format(name(w), part))
            end
        end
    end

    --- The control of a form row, as { left, right, top, bottom }; nil, and a violation, for a type not registered.
    function C.control(w)
        local kind = KINDS[w.type]
        if not (kind and kind.control) then
            return unknown(w)
        end
        return kind.control(W, w)
    end

    --- The label and field columns a form `width` wide with `actions` icon buttons must have (12b): the theme's sizes,
    --- and when narrower the box shrinks first (to K.Metrics.CHOICE_MIN), then the name; never the actions.
    function C.columns(width, actions, labelled)
        local M = K.Metrics
        local act = actions > 0 and M.GAP + actions * (S.action + M.GAP) - M.GAP or 0
        if not labelled then
            return 0, width - act
        end
        local short = math.max(0, S.label + M.GAP + S.field + act - width)
        local field = math.max(M.CHOICE_MIN, S.field - short)
        return math.max(1, S.label - (short - (S.field - field))), field
    end

    --- V31, V33, V34, V35, V36: one container's form rows: one pitch, one label edge, one field column, the label left of
    --- its control on the same row and centred on it, the actions at the theme's size right of the field.
    function C.form(w)
        local rows = {}
        for _, k in ipairs(laid(w)) do
            if k.form then
                rows[#rows + 1] = k
            end
        end
        if #rows == 0 or w.collapsed then
            return
        end
        local actions, labelled = 0, false
        for _, row in ipairs(rows) do
            actions = math.max(actions, row.actionCount)
            labelled = labelled or not row:Bare()
        end
        local M, gapR = K.Metrics, gaps(w)
        table.sort(rows, function(a, b)
            local ra, rb = rect(a), rect(b)
            if math.abs(ra.top - rb.top) > tol() then
                return ra.top < rb.top
            end
            return ra.left < rb.left
        end)
        local last
        for _, row in ipairs(rows) do
            local r, what = rect(row), name(row)
            local kind = KINDS[row.type]
            local band, extra = S.control, 0
            if kind and kind.band then
                band, extra = kind.band(W, row, S)
            end
            near(r.height, band + extra + S.issue, what .. " row height")
            if last and r.top > last.top + tol() then
                near(r.top - last.top, last.height + gapR, what .. " row pitch")
            end
            last = r
            local lw, fw = C.columns(r.width, actions, labelled)
            local off = row.advanced and M.EDGE or 0
            local c = C.control(row)
            local x = r.left + (row:Bare() and off or lw + M.GAP)
            local right = r.left + (labelled and lw + M.GAP or 0) + fw
            if (row.issueFs:GetText() or "") ~= "" then
                atLeast(W.rect(row.issueFs).top, r.top + band, what .. " issue line under the control band")
            end
            if c then
                near(c.left, x, what .. " control left edge")
                near(c.right, right, what .. " control right edge")
                atLeast(c.top, r.top, what .. " control above its row")
                atLeast(r.top + band, c.bottom, what .. " control under the control band")
            end
            if c and not row:Bare() then
                local lr = W.rect(row.label)
                near(lr.left - r.left, off, what .. " label left edge")
                atLeast(c.left - M.GAP, lr.right, what .. " label beside its control")
                -- a label taller than the band cannot be centred on it: it starts at the row's top
                local mid = r.top + math.max(S.control, lr.height) / 2
                near((lr.top + lr.bottom) / 2, mid, what .. " label centred on its control")
            end
            for i, icon in ipairs(row.actionIcons) do
                local ir = rect(icon)
                near(ir.width, S.action, what .. " action width")
                near(ir.height, S.action, what .. " action height")
                near(ir.left, right + M.GAP + (i - 1) * (S.action + M.GAP), what .. " action column")
            end
        end
    end

    --- V32: a collapsible card's header bar is the theme's height; the fold sign on the padding's left edge and the title
    --- after it; the issue mark inside the bar, a gap after the summary.
    function C.header(card)
        if not card.collapsible then
            return
        end
        local r, bar, what = rect(card), W.rect(card.bar), name(card)
        near(bar.height, S.header, what .. " header bar height")
        near(bar.top, r.top, what .. " header bar top")
        near(bar.width, r.width, what .. " header bar width")
        local sign = rect(card.chevron)
        near((sign.top + sign.bottom) / 2, bar.top + S.header / 2, what .. " fold sign centred")
        local bw = card.style.border and card.style.border.size * (K.px or 1) or 0
        near(sign.left - r.left, K.Edges(card.style.padding)[4] + bw, what .. " fold sign left edge")
        near(W.rect(card.title).left, sign.right + K.Space("s"), what .. " title left edge")
        if card.collapsed then
            near(r.height, S.header, what .. " folded height")
        end
        if card.mark:IsShown() then
            local m = W.rect(card.mark)
            near(m.width, S.issue, what .. " issue mark size")
            inside(card.mark, card.bar, what .. " issue mark")
            if card.summaryFs:IsShown() then
                near(W.rect(card.summaryFs).right, m.left - K.Metrics.GAP, what .. " summary right edge")
            end
        end
    end

    --- V90: a cut body shows at most its line count, the fade only while something is cut.
    function C.cut(card)
        if not card.maxLines or card.collapsed then
            return
        end
        local all = W.rect(card.sheet).height
        local room = card.maxLines * W.lineH -- fullLines: it keeps that room with fewer lines in it
        local want = card.fullLines and room or math.min(all, room)
        near(W.rect(card.view).height, want, name(card) .. " cut body height")
        local below = all - (card.scroll or 0) -- at the end of a scrolled page nothing is under the fade
        ok(card.fade:IsShown() == (below > want + tol()), name(card) .. " fade shown without a cut, or missing")
    end

    --- A dialog's three parts (head, body, foot) sit inside its frame on the kit's "l" spacing, "m" under the head, in a filled
    --- one under the line below it; no text of the head runs under the close button. Inside the options window they stand where
    --- that window's own parts do: 17 from its sides, the buttons 27 from the right and 17 up as its Close. Their sheet begins where
    --- the metal of that window's border ends: UI-DialogBox-Border's last opaque texel, 11 of a tile's 2 to 30, drawn over 32 units, is
    --- 11.43 in at the sides, 10.29 up at the foot.
    function C.dialog(dlg)
        local r, pad, m = W.rect(dlg.frame), K.Space("l"), K.Space("m")
        local top, low, right = pad, dlg.o.fill and m or pad, pad
        local head, body, foot = rect(dlg.head), rect(dlg.body), rect(dlg.foot)
        if dlg.inside then
            local h = W.rect(dlg.host.frame)
            for side, metal in pairs({ left = 11.43, right = 11.43, bottom = 10.29 }) do
                local gap = math.abs(h[side] - r[side])
                ok(
                    gap >= metal and gap < metal + 1,
                    ("dialog %s: %.2f in, the window's metal ends at %.2f"):format(side, gap, metal)
                )
            end
            near(r.top - h.top, 27, "dialog under the window's title plate")
            pad, low = 17 - (r.left - h.left), 17 - (h.bottom - r.bottom)
            top, right = 36 - 27, 27 - (h.right - r.right)
        end
        for part, p in pairs({ head = head, body = body, foot = foot }) do
            near(p.left - r.left, pad, "dialog " .. part .. " left inset")
            near(r.right - p.right, part == "foot" and right or pad, "dialog " .. part .. " right inset")
        end
        near(head.top - r.top, top, "dialog head top inset")
        near(body.top - head.bottom, m + (dlg.o.fill and K.Space("s") or 0), "dialog gap under the head")
        near(foot.top - body.bottom, dlg.o.fill and 2 * m or K.Space("l"), "dialog gap above the foot") -- a line in its middle
        near(r.bottom - foot.bottom, low, "dialog bottom inset")
        local x = W.rect(dlg.shell.x)
        for _, k in ipairs(laid(dlg.head)) do
            atLeast(x.left, rect(k).right, "dialog " .. name(k) .. " under the close button")
        end
    end

    --- Every check over the whole tree under `root`. Returns the violations and the number of comparisons.
    function C.all(root)
        walk(root, function(w, parent)
            if not there(w) then
                return
            end
            C.overflow(w, parent)
            C.parts(w)
            C.truncation(w)
            if w.type == "HekiliKitList" then
                C.oneLine(w)
            end
            if laidType(w) then
                C.gaps(w)
                C.overlap(w)
                C.form(w)
                if w.type == "HekiliKitCard" then
                    C.cardInsets(w)
                    C.header(w)
                    C.cut(w)
                end
            end
        end)
        return C.bad, C.n
    end

    -- what the player sees of `w`: a box with a fill or an edge is itself, one without is what stands in it
    local function seen(w)
        if w.type == "HekiliKitText" then
            return W.rect(w.fs)
        elseif w.type == "HekiliKitList" then
            return w.count == 0
                    and union(
                        W.rect(w.emptyFs),
                        { left = math.huge, right = 0, top = math.huge, bottom = rect(w).bottom }
                    )
                or rect(w)
        elseif not laidType(w) or w.type == "HekiliKitCard" or w.style.background then
            return rect(w)
        end
        local out
        for _, k in ipairs(laid(w)) do
            local r = seen(k)
            out = out and union(out, r) or r
        end
        return out or rect(w)
    end

    -- a line of text, alone or with what stands at its end
    local function isLine(w)
        local first = laidType(w) and w.columnsUsed and w.columnsUsed > 1 and laid(w)[1] or w
        return first.type == "HekiliKitText"
    end

    -- a framed list's rows: `s` apart; `m` beside a row without a box and over a group's name; an issue's line only where one is
    local function rows(list, what)
        local frames, xs = {}, K.Space("xs")
        for _, f in ipairs(list.frames) do
            if f:IsShown() and f.row then
                frames[#frames + 1] = f
            end
        end
        table.sort(frames, function(a, b)
            return a.index < b.index
        end)
        local last
        for i, f in ipairs(frames) do
            local row, r = f.row, W.rect(f)
            local bottom, high = r.top + list.high[f.index], 0
            for _, c in pairs(row.cells or {}) do
                high = type(c) == "table" and math.max(high, rect(c).height or c.frame:GetHeight()) or high
            end
            if high > 0 and not row.header then
                near(
                    bottom - r.top,
                    math.max(S.row, high + (row.bare and 0 or 2 * xs)),
                    what .. " height of row " .. f.index
                )
            end
            if f.below then
                bottom = W.rect(f.lower).bottom
            end
            if (row.note or "") ~= "" then
                bottom = bottom + S.issue
                atLeast(bottom, W.rect(f.noteFs).bottom, what .. " issue line in its room, row " .. f.index)
            end
            if last and last.index == f.index - 1 then
                local step = (row.bare or row.header or last.row.bare and not last.row.header) and "m" or "s"
                near(r.top - last.bottom, K.Space(step), what .. " gap over row " .. f.index)
            end
            last = { index = f.index, row = row, bottom = bottom }
            if i == #frames and f.index == list.count and not list.fixed then
                near(rect(list).bottom, bottom, what .. " ends with its last row")
            end
        end
    end

    --- The one rule of the space up and down for the editors' windows and the Action Lists tab (owner 2026-12-23), measured on what
    --- is seen, not on what a style says: `l` from a card's edge to what is in it, on all sides, and from its heading to that (a
    --- card that folds has its heading in the bar, `xs` over the content); `m` from block to block and from card to card; `s` from
    --- line to line and from a label to its text; the rows of a list as above. No number of a window's own.
    function C.spacing(root)
        local l, m, s = K.Space("l"), K.Space("m"), K.Space("s")
        walk(root, function(w)
            if not w.frame:IsVisible() or w.collapsed then
                return
            elseif w.type == "HekiliKitList" and w.framed then
                return rows(w, name(w))
            elseif not laidType(w) then
                return
            end
            local what, kids = name(w), laid(w)
            local gap, pad = w.style.gap, w.style.padding
            for _, v in ipairs({
                type(gap) == "table" and gap.row or gap,
                type(pad) == "table" and pad[1] or pad,
                type(pad) == "table" and pad[3] or 0,
            }) do
                ok(type(v) ~= "number" or v == 0, what .. " has a number of its own up and down: " .. tostring(v))
            end
            for i = 2, #kids do
                local a, b = seen(kids[i - 1]), seen(kids[i])
                if b.top >= a.bottom - tol() then
                    near(b.top - a.bottom, isLine(kids[i - 1]) and s or m, what .. " space over " .. name(kids[i]))
                end
            end
            if w.type ~= "HekiliKitCard" or not w.style.backdrop or not kids[1] then
                return
            end
            local r, first, last = rect(w), seen(kids[1]), seen(kids[#kids])
            local head = (w.title:GetText() or "") ~= ""
            if w.collapsible then
                near(first.top - r.top, S.header + K.Space("xs"), what .. " heading to its content")
            elseif head then
                near(first.top - W.rect(w.title).bottom, l, what .. " heading to its content")
                near(W.rect(w.title).top - r.top, l, what .. " heading under the edge")
            else
                near(first.top - r.top, l, what .. " content under the edge")
            end
            near(rect(kids[1]).left - r.left, l, what .. " content from the left edge")
            if w.footer then
                near(r.bottom - rect(w.footer).bottom, l, what .. " foot to the lower edge")
            else
                local free = rect(w).bottom - rect(w).top > w:CachedMeasure(w.frame:GetWidth()) + tol()
                local check = free and atLeast or near -- stretched to the one beside it
                check(r.bottom - last.bottom, l, what .. " content to the lower edge")
            end
        end)
        return C.bad, C.n
    end

    --- V39, V40, V88: every shown widget's rect under `root`, relative to it, in tree order; a form row's control and
    --- name too (they are no widgets: a shift inside the row must not pass).
    function C.snapshot(root)
        local out, o = {}, rect(root)
        local function add(w, what, r, part)
            out[#out + 1] = {
                w = w,
                part = part,
                what = what,
                left = r.left - o.left,
                top = r.top - o.top,
                width = r.right - r.left,
                height = r.bottom - r.top,
            }
        end
        walk(root, function(w)
            if w.frame:IsVisible() then
                add(w, name(w), rect(w))
                if w.form then
                    local c = C.control(w)
                    if c then
                        add(w, name(w) .. " control", c, true)
                    end
                    if not w:Bare() then
                        add(w, name(w) .. " label", W.rect(w.label), true)
                    end
                end
            end
        end)
        return out
    end

    return C
end

--- What differs between two snapshots: a list of lines (empty: nothing moved).
function L.diff(a, b)
    local out = {}
    if #a ~= #b then
        out[1] = ("%d widgets, then %d"):format(#a, #b)
    end
    for i = 1, math.min(#a, #b) do
        local x, y = a[i], b[i]
        for _, k in ipairs({ "left", "top", "width", "height" }) do
            if math.abs(x[k] - y[k]) > 0.01 then
                out[#out + 1] = ("%s %s: %.2f, then %.2f"):format(x.what, k, x[k], y[k])
            end
        end
    end
    return out
end

L.LO, L.HI = 658, 1200

-- what a reflow changes, per shown widget: its width, its column and row counts, whether its name is beside its
-- control, and each string's line count
local function signature(root)
    local out = {}
    local function add(w, path)
        if not w.frame:IsVisible() then
            return
        end
        local e = {
            w = w,
            key = path, -- its place in the tree: a dialog is rebuilt at each width
            who = w.type .. " " .. tostring(w.rawTitle or w.rawLabel or w.raw or ""),
            width = w.frame:GetWidth(),
            columns = w.columnsUsed,
            beside = w.oneLine,
        }
        for _, part in ipairs({ "label", "title", "blurb", "fs" }) do
            local fs = w[part]
            if type(fs) == "table" and fs.GetNumLines then
                e[part] = fs:GetNumLines()
            end
        end
        if w.rects and w.kidWidgets then
            local seen, wraps, line, x = {}, w.style.layout ~= "grid" and w.style.direction == "row", 1, nil
            e.rows, e.line = 0, {} -- line: of each child of a row that wraps
            for i = 1, #w.kidWidgets do
                local r = w.rects[i]
                if r and wraps then
                    line = line + (x and r.x <= x and 1 or 0)
                    e.line[w.kidWidgets[i]], x = line, r.x
                end
                if r and not seen[r.y] then
                    seen[r.y], e.rows = true, e.rows + 1
                end
            end
        end
        out[#out + 1] = e
    end
    local function visit(w, path)
        add(w, path)
        for i, c in ipairs(w.children or {}) do
            visit(c, path .. "." .. i)
        end
    end
    visit(root, "0")
    return out
end

-- V89, "a wrap or reflow happens once, at one threshold": in one drag a widget's `columns` and `beside` never return
-- to a value they left. Returns the function that takes each width's signature; offenders go to `returns` once each.
local function oneWay(dir, returns)
    local hist, seen = {}, {}
    return function(sig, width)
        for _, e in ipairs(sig) do
            for _, what in ipairs({ "columns", "beside" }) do
                local key, v = e.key .. " " .. what, tostring(e[what])
                local s = hist[key]
                if not s then
                    hist[key] = { now = v, left = {} }
                elseif s.now ~= v then
                    s.left[s.now], s.now = true, v
                    if s.left[v] and not seen[key] then
                        seen[key] = true
                        returns[#returns + 1] = { who = e.who, what = what, dir = dir, width = width }
                    end
                end
            end
        end
    end
end

-- true when something reflowed between two widths, and the set of widgets under a container that did (the card a field
-- is in, or the card itself); reports a reflow that goes the wrong way: a widget that did not get
-- narrower loses no column, gains no row, and keeps its name beside its control and its line counts (a name that just
-- went beside may wrap)
local function reflowed(a, b, say)
    local changed, inside, byKey = #a ~= #b, {}, {}
    for _, e in ipairs(b) do
        byKey[e.key] = e
    end
    local function mark(e)
        local c = laidType(e.w) and e or byKey[e.key:match("^(.*)%.%d+$") or e.key]
        L.walk(c.w, function(w)
            inside[w] = true
        end)
    end
    for i = 1, math.min(#a, #b) do
        local x, y = a[i], b[i]
        local wider = y.width >= x.width - 0.01
        for kid, line in pairs(y.line or {}) do -- one more fits on a line, and as many lines as before: it moved, nothing else did
            local was = x.line and x.line[kid]
            if was and was ~= line then
                mark(y)
                if wider and line > was then
                    say(("%s in %s goes down a line: %d, then %d"):format(kid.type, y.who, was, line), true)
                end
            end
        end
        local function back(what, bad)
            say(
                ("%s %s goes back: %s, then %s"):format(y.who, what, tostring(x[what]), tostring(y[what])),
                wider and bad
            )
        end
        for _, what in ipairs({ "columns", "beside", "rows", "label", "title", "blurb", "fs" }) do
            if x[what] ~= y[what] then
                changed = true
                mark(y)
                if what == "columns" then
                    back(what, (y.columns or 0) < (x.columns or 0))
                elseif what == "beside" then
                    back(what, x.beside == true)
                else
                    back(what, (y[what] or 0) > (x[what] or 0) and x.beside == y.beside)
                end
            end
        end
    end
    return changed, inside
end

--- V88-V90: sweeps lo..hi (nil: L.LO..L.HI) up and down in `step`s. `at(width)` lays the caller's page out at that
--- width and returns the root to check; `checks(C, root)` runs the checks (nil: C.all). Returns the violations, the
--- widths checked, how many steps reflowed and the returns: { who, what ("columns" or "beside"), dir ("up" or "down"),
--- width } for each widget that went back to a value it had left. A caller asserts them empty (or its known faults).
function L.sweep(W, K, step, at, checks, lo, hi)
    lo, hi = lo or L.LO, hi or L.HI
    checks = checks or function(C, root)
        C.all(root)
    end
    local bad, seen, up, reflows, widths = {}, {}, {}, 0, 0
    local function say(line)
        if not seen[line] and #bad < 40 then
            seen[line] = true
            bad[#bad + 1] = line
        end
    end
    local returns, last, lastSig, lastWidth = {}, nil, nil, nil
    local rising, falling = oneWay("up", returns), oneWay("down", returns)
    for width = lo, hi, step do
        local root = at(width)
        local C = L.new(W, K)
        checks(C, root)
        assert(C.n > 0, "the checks compared nothing")
        for _, line in ipairs(C.bad) do
            say(("at %d: %s"):format(width, line))
        end
        local snap, sig = C.snapshot(root), signature(root)
        up[width], widths = snap, widths + 1
        rising(sig, width)
        if last then
            local changed, inside = reflowed(lastSig, sig, function(line, bad)
                if bad then
                    say(("at %d: %s"):format(width, line))
                end
            end)
            if changed or #snap ~= #last then
                reflows = reflows + 1
            end
            if #snap == #last then -- else the widgets no longer pair up
                -- off px 1 each of the two positions is snapped within a pixel of exact
                local px = K.px == 1 and 0 or 2 * K.px
                for i, e in ipairs(snap) do
                    local p = last[i]
                    for _, k in ipairs({ "left", "width", "top", "height" }) do
                        -- across, at most the step; up and down, not at all. Inside a container that reflowed nothing is
                        -- held; after a reflow the rest may still move up or down, with the height that changed
                        local across = k == "left" or k == "width"
                        local most = across and width - lastWidth or 0
                        if not inside[e.w] and (across or not changed) and math.abs(e[k] - p[k]) > most + px + 0.01 then
                            say(("at %d: %s %s jumps %.2f, then %.2f"):format(width, e.what, k, p[k], e[k]))
                        end
                    end
                end
            end
        end
        last, lastSig, lastWidth = snap, sig, width
    end
    for width = lo + math.floor((hi - lo) / step) * step, lo, -step do
        local root = at(width)
        falling(signature(root), width)
        for _, line in ipairs(L.diff(up[width], L.new(W, K).snapshot(root))) do
            say(("at %d going down: %s"):format(width, line))
        end
    end
    return bad, widths, reflows, returns
end

--- V39: folds `card` on the caller's `page`, then opens it again; `settle()` lays out. Cards below move up by exactly
--- what the card lost and nothing else moves. Returns { wrong = names that moved, moved = how many rightly did,
--- bad = the folded header's violations, reopened = what differs from before the fold (L.diff) }.
function L.fold(W, K, page, card, settle)
    local C = L.new(W, K)
    local before = C.snapshot(page)
    local top, height = W.rect(card.frame).top - W.rect(page.frame).top, card.frame:GetHeight()
    card:SetCollapsed(true)
    settle()
    local after = C.snapshot(page)
    local delta = height - K.Theme.size.header
    local inCard, wrong, moved = {}, {}, 0
    L.walk(card, function(w)
        inCard[w] = true
    end)
    local byWidget = {}
    for _, e in ipairs(after) do
        if not e.part then
            byWidget[e.w] = e
        end
    end
    for _, a in ipairs(before) do
        local b = byWidget[a.w]
        if not a.part and not inCard[a.w] and a.w ~= page then
            local shift = a.top > top and delta or 0
            moved = moved + (shift > 0 and 1 or 0)
            if not b or math.abs(a.top - shift - b.top) > 0.01 or a.left ~= b.left or a.width ~= b.width then
                wrong[#wrong + 1] = a.what
            end
        end
    end
    C.header(card) -- on the folded bar
    card:SetCollapsed(false)
    settle()
    return { wrong = wrong, moved = moved, bad = C.bad, reopened = L.diff(before, C.snapshot(page)) }
end

return L
