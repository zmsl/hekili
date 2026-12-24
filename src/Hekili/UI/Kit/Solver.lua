local _, ns = ...
-- UI/Kit/Solver.lua (UI kit core, lane B; review 2.2): the kit's layout solver. Pure Lua, no frames: a container's
-- style, its width and its children (each with a measure function: "how tall at this width", and a natural width)
-- in; one rectangle per child out, relative to the container's top-left, y downwards, every edge on the pixel grid
-- `px` (UI units per screen pixel; nil or <= 0: no snapping). The applier (Kit.lua) turns the rectangles into
-- SetPoint/SetSize. Widths go top-down, then each child is measured at the width it got, then positions: so a
-- wrapped label's height is always the one at its real width (review L3).
-- Every division is guarded (the client raises on x/0): width 0, columns 0, `between` with one child, grow total 0,
-- px 0. A child's rectangle table is reused across calls (a resize drag allocates nothing once warm).

local K = ns.UIKit or {}
ns.UIKit = K

local type, tonumber, floor, ceil, max, min, abs, format =
    type, tonumber, math.floor, math.ceil, math.max, math.min, math.abs, string.format

--- v on the pixel grid (nearest; half way goes up, whatever the last digits of the sum that gave v).
function K.Snap(v, px)
    if not px or px <= 0 then
        return v
    end
    return floor(v / px + 0.5 + 1e-6) * px
end
local Snap = K.Snap

--- v rounded up to the pixel grid: a measured height is never clipped.
function K.SnapUp(v, px)
    if not px or px <= 0 then
        return v
    end
    return ceil(v / px - 1e-6) * px
end
local SnapUp = K.SnapUp

--- How far `all` goes over the room it has, 0 for less than a pixel: both are sums, which differ in their last digits at most scales, and
--- that is nothing to scroll.
function K.Over(all, room, px)
    local over = all - room
    return over >= (px or 0) - 1e-6 and max(0, over) or 0
end

local SPACE = K.Theme.space
local function space(v)
    if type(v) == "number" then
        return v
    end
    return v and SPACE[v] or 0
end

-- top, right, bottom, left of a padding or margin value
local function edges(v)
    if type(v) == "table" then
        return space(v[1]), space(v[2]), space(v[3]), space(v[4])
    end
    local n = space(v)
    return n, n, n, n
end

local function rectOf(out, i)
    local r = out[i]
    if not r then
        r = {}
        out[i] = r
    end
    return r
end

-- The cross-axis placement of one line (a grid row or a row stack's line) of out[a..b], at y, `lineH` tall.
local function alignLine(kids, out, a, b, y, lineH, align, px)
    for i = a, b do
        local r, ks = out[i], kids[i].style
        local mt, _, mb = edges(ks and ks.margin)
        if align == "stretch" then
            r.y = Snap(y + mt, px)
            r.h = max(r.h, Snap(y + lineH - mb, px) - r.y)
        elseif align == "center" then
            r.y = Snap(y + mt + (lineH - mt - mb - r.h) / 2, px)
        elseif align == "end" then
            r.y = Snap(y + lineH - mb - r.h, px)
        else
            r.y = Snap(y + mt, px)
        end
    end
end

local SIZE = K.Theme.size
local function size(v)
    return type(v) == "number" and v or SIZE[v] or error("unknown size token '" .. tostring(v) .. "' in columns")
end

--- The left edge and width of each column of a row `width` wide, `gap` between them: out[i] = { x, w } (reused; the rest
--- of `out` is left alone), every edge on the pixel grid; returns out. A column of `spec` is a number, a theme size name
--- or "fill" (what is left, shared equally on top of their minimums), or { width = one of these, min = its smallest
--- width }. Too narrow: the last column with a minimum shrinks first, down to it, then the one before it, and so on;
--- then the same ones again, down to nothing. One without a minimum never gives way.
function K.Columns(spec, width, gap, out, px)
    local n, fills, free = #spec, 0, width - gap * (#spec - 1)
    for i = 1, n do
        local c, least = spec[i], 0
        if type(c) == "table" then
            c, least = c.width, size(c.min or 0)
        end
        fills = fills + (c == "fill" and 1 or 0)
        local r = rectOf(out, i)
        r.w = max(c == "fill" and 0 or size(c), least)
        free = free - r.w
    end
    for pass = 1, 2 do
        for i = n, 1, -1 do
            local c, r = spec[i], out[i]
            if free < 0 and type(c) == "table" and c.min then
                local cut = min(-free, r.w - min(r.w, pass == 1 and size(c.min) or 0))
                r.w, free = r.w - cut, free + cut
            end
        end
    end
    local x = 0
    for i = 1, n do
        local c, r = spec[i], out[i]
        local w = r.w
        if free > 0 and (c == "fill" or type(c) == "table" and c.width == "fill") then
            w = w + free / fills
        end
        r.x = Snap(x, px)
        r.w = Snap(x + w, px) - r.x
        x = x + w + gap
    end
    return out
end

-- The grid: `columns` equal columns (or as many { minWidth } fit), or a list of them (K.Columns); rows placed in order,
-- a span clamped to the grid.
local function grid(style, kids, out, px, left, top, inner, gapR, gapC)
    local n, cols, list = #kids, style.columns, nil
    if type(cols) == "table" and cols[1] then
        list = K.Columns(cols, inner, gapC, out.columns or {})
        out.columns, cols = list, #cols
    elseif type(cols) == "table" then
        local mw = tonumber(cols.minWidth) or 0
        cols = mw > 0 and floor((inner + gapC) / (mw + gapC)) or 1
    end
    cols = max(1, floor(tonumber(cols) or 1))
    -- a column never narrower than a child's fit width (kid.fit: what it needs without truncating): fewer columns
    local fit = 0
    for i = 1, n do
        local ks = kids[i].style
        if not (ks and ks.span == "full") then
            fit = max(fit, kids[i].fit or 0)
        end
    end
    while not list and cols > 1 and (inner - gapC * (cols - 1)) / cols < fit do
        cols = cols - 1
    end
    out.cols = cols
    local colW = max(0, (inner - gapC * (cols - 1)) / cols)
    local align = style.align or "stretch"
    local y, col, rowStart, rowH = Snap(top, px), 0, 1, 0
    for i = 1, n do
        local kid = kids[i]
        local ks = kid.style
        local span = ks and ks.span
        span = span == "full" and cols or min(cols, max(1, floor(tonumber(span) or 1)))
        if col > 0 and col + span > cols then
            alignLine(kids, out, rowStart, i - 1, y, rowH, align, px)
            y = Snap(y + rowH + gapR, px)
            col, rowH, rowStart = 0, 0, i
        end
        local mt, mr, mb, ml = edges(ks and ks.margin)
        local cx = left + col * (colW + gapC)
        local cw = colW * span + gapC * (span - 1)
        if list then
            local first, last = list[col + 1], list[col + span]
            cx, cw = left + first.x, last.x + last.w - first.x
        end
        local r = rectOf(out, i)
        r.x = Snap(cx + ml, px)
        r.w = max(0, Snap(cx + cw - mr, px) - r.x)
        r.h = SnapUp(kid.measure(r.w) or 0, px)
        rowH = max(rowH, mt + r.h + mb)
        col = col + span
    end
    if n > 0 then
        alignLine(kids, out, rowStart, n, y, rowH, align, px)
        y = y + rowH
    end
    return y - top
end

-- A column stack: children top to bottom with the row gap; `align` places each across at its natural width.
local function column(style, kids, out, px, left, top, inner, gapR)
    local align = style.align or "stretch"
    local y = Snap(top, px)
    for i = 1, #kids do
        local kid = kids[i]
        local ks = kid.style
        local mt, mr, mb, ml = edges(ks and ks.margin)
        local avail = max(0, inner - ml - mr)
        local w, off = avail, 0
        if align ~= "stretch" then
            w = min(kid.width or 0, avail)
            off = align == "center" and (avail - w) / 2 or align == "end" and (avail - w) or 0
        end
        local r = rectOf(out, i)
        r.x = Snap(left + ml + off, px)
        r.w = max(0, Snap(left + ml + off + w, px) - r.x)
        r.y = Snap(y + mt, px)
        r.h = SnapUp(kid.measure(r.w) or 0, px)
        y = r.y + r.h + mb
        if i < #kids then
            y = Snap(y + gapR, px)
        end
    end
    return y - top
end

-- One line of a row stack, out[a..b]: grow into free space, shrink by natural width when over, then justify.
local function rowLine(style, kids, out, px, a, b, left, y, inner, gapC)
    local count, sumBase, growTotal, sumNat = b - a + 1, 0, 0, 0
    for i = a, b do
        local ks = kids[i].style
        local _, mr, _, ml = edges(ks and ks.margin)
        local nat = max(0, kids[i].width or 0)
        sumBase, sumNat = sumBase + nat + ml + mr, sumNat + nat
        growTotal = growTotal + (ks and ks.grow or 0)
        rectOf(out, i).w = nat
    end
    local free = inner - sumBase - gapC * (count - 1)
    if free > 0 and growTotal > 0 then
        for i = a, b do
            local ks = kids[i].style
            out[i].w = out[i].w + free * (ks and ks.grow or 0) / growTotal
        end
        free = 0
    elseif free < 0 and sumNat > 0 then
        local over = free
        for i = a, b do
            out[i].w = max(0, out[i].w + over * out[i].w / sumNat)
        end
        free = 0
    end
    free = max(0, free)
    local justify, x, extra = style.justify or "start", left, 0
    if justify == "center" then
        x = left + free / 2
    elseif justify == "end" then
        x = left + free
    elseif justify == "between" and count > 1 then
        extra = free / (count - 1)
    end
    local lineH = 0
    for i = a, b do
        local kid, r = kids[i], out[i]
        local mt, mr, mb, ml = edges(kid.style and kid.style.margin)
        local w = r.w
        r.x = Snap(x + ml, px)
        r.w = max(0, Snap(x + ml + w, px) - r.x)
        r.h = SnapUp(kid.measure(r.w) or 0, px)
        lineH = max(lineH, mt + r.h + mb)
        x = x + ml + w + mr + gapC + extra
    end
    alignLine(kids, out, a, b, y, lineH, style.align or "stretch", px)
    return lineH
end

-- A row stack: children left to right; `wrap` starts a new line when the next child's natural width does not fit.
local function row(style, kids, out, px, left, top, inner, gapR, gapC)
    local n = #kids
    local y, a = Snap(top, px), 1
    while a <= n do
        local b = n
        if style.wrap then
            local used = 0
            for i = a, n do
                local ks = kids[i].style
                local _, mr, _, ml = edges(ks and ks.margin)
                local base = max(0, kids[i].width or 0) + ml + mr
                if i > a and used + gapC + base > inner then
                    b = i - 1
                    break
                end
                used = used + (i > a and gapC or 0) + base
            end
        end
        local lineH = rowLine(style, kids, out, px, a, b, left, y, inner, gapC)
        y = y + lineH
        if b < n then
            y = Snap(y + gapR, px)
        end
        a = b + 1
    end
    return y - top
end

--- The layout of one container: fills out[i] = { x, y, w, h } for each child and returns out, the container's outer
--- height and the width it used (`maxWidth` caps it). `style` is a merged style (UIKit.MergeStyle); `kids[i]` is
--- { style = the child's style or nil, measure = function(w) return height end, width = natural width, fit = the
--- narrowest width it shows whole at (nil: 0) }. A grid's `columns` as a number is a most: it uses fewer while a column
--- would be narrower than a child's fit (out.cols: the count used); a list of columns keeps them all.
function K.Solve(style, width, kids, out, px)
    if px and px <= 0 then
        px = nil
    end
    local outerW = max(0, tonumber(width) or 0)
    if style.maxWidth and outerW > style.maxWidth then
        outerW = style.maxWidth
    end
    local border = style.border
    local bw = border and (border.size or 0) * (px or 1) or 0 -- a border's size is in pixels (review L6)
    local pt, pr, pb, pl = edges(style.padding)
    local left, top = bw + pl, bw + pt
    local inner = max(0, outerW - 2 * bw - pl - pr)
    local gap = style.gap
    local gapR, gapC
    if type(gap) == "table" then
        gapR, gapC = space(gap.row), space(gap.column)
    else
        gapR = space(gap)
        gapC = gapR
    end
    local h
    if style.layout == "grid" then
        h = grid(style, kids, out, px, left, top, inner, gapR, gapC)
    elseif style.direction == "row" then
        h = row(style, kids, out, px, left, top, inner, gapR, gapC)
    else
        h = column(style, kids, out, px, left, top, inner, gapR)
    end
    return out, SnapUp(top + h + pb + bw, px), outerW
end

-- the decimals a step needs (nil: no step)
local function decimals(step)
    if not step or step <= 0 then
        return nil
    end
    local d = 0
    while d < 6 do
        local s = step * 10 ^ d
        if abs(s - floor(s + 0.5)) < 1e-9 then
            break
        end
        d = d + 1
    end
    return d
end

--- A slider value clamped to [min, max] and snapped to `step` counted from min (step 0 or nil: clamp only).
function K.SnapValue(v, lo, hi, step)
    lo = tonumber(lo) or 0
    hi = max(lo, tonumber(hi) or lo)
    v = tonumber(v) or lo
    local d = decimals(step)
    if d then
        v = lo + floor((v - lo) / step + 0.5) * step
        v = tonumber(format("%." .. d .. "f", v))
    end
    return min(hi, max(lo, v))
end

--- A slider value as text: the step's decimals, the number only (owner 11-30: the unit is the tooltip's line).
function K.FormatValue(v, step)
    local d = decimals(step)
    return d and format("%." .. d .. "f", v) or format("%g", v)
end
