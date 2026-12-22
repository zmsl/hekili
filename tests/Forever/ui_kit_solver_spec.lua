-- tests/Forever/ui_kit_solver_spec.lua (UI kit core, lane B; review 2.2): the kit's layout solver is pure Lua, so the
-- owner's complaint (widths and placement) is tested here as rectangles: style + width + measured children in, one
-- { x, y, w, h } per child out (y downwards, relative to the container's top-left), every edge on the pixel grid.
-- Includes the client's division-by-zero cases (width 0, columns 0, `between` with one child, grow total 0, px 0).
local function kit()
    local ns = {}
    assert(loadfile("src/Hekili/UI/Kit/Style.lua"))("Hekili", ns)
    assert(loadfile("src/Hekili/UI/Kit/Solver.lua"))("Hekili", ns)
    return ns.UIKit
end

local K = kit()

-- a fixed-height child (natural width `w`)
local function box(h, w, style)
    return {
        measure = function()
            return h
        end,
        width = w or 0,
        style = style,
    }
end

-- a wrapping label: `chars` characters at 7 units each, 14 units a line (one line at any width it fits)
local function label(chars, style)
    return {
        measure = function(w)
            if w <= 0 then
                return 14 * chars -- one character a line: still finite, never a division
            end
            return 14 * math.ceil(chars * 7 / w)
        end,
        width = chars * 7,
        style = style,
    }
end

local function solve(style, width, kids, px)
    local out = {}
    local _, h = K.Solve(K.MergeStyle(nil, style), width, kids, out, px)
    return out, h
end

local function rect(r)
    return { r.x, r.y, r.w, r.h }
end

describe("the UI kit solver: grid", function()
    it("lays one child into the first cell", function()
        local out, h = solve({ layout = "grid", columns = 2, gap = 8 }, 200, { box(20) })
        assert.are.same({ 0, 0, 96, 20 }, rect(out[1]))
        assert.are.equal(20, h)
    end)

    it("keeps the cell width when there are more columns than children", function()
        local out = solve({ layout = "grid", columns = 3 }, 300, { box(10), box(10) })
        assert.are.same({ 0, 0, 100, 10 }, rect(out[1]))
        assert.are.same({ 100, 0, 100, 10 }, rect(out[2]))
    end)

    it("clamps a span wider than the grid to the full row, and a full span takes a row of its own", function()
        local out, h = solve(
            { layout = "grid", columns = 2, gap = 10 },
            210,
            { box(10), box(10, 0, { span = 5 }), box(10, 0, { span = "full" }), box(10) }
        )
        assert.are.same({ 0, 0, 100, 10 }, rect(out[1]))
        assert.are.same({ 0, 20, 210, 10 }, rect(out[2])) -- does not fit after out[1]: next row, clamped to 2
        assert.are.same({ 0, 40, 210, 10 }, rect(out[3]))
        assert.are.same({ 0, 60, 100, 10 }, rect(out[4]))
        assert.are.equal(70, h)
    end)

    it("measures a long label at its cell width and stretches the row's neighbours to it", function()
        local out, h = solve({ layout = "grid", columns = 2 }, 200, { label(60), box(14) })
        -- 60 chars * 7 = 420 units in a 100-unit cell: 5 lines of 14
        assert.are.same({ 0, 0, 100, 70 }, rect(out[1]))
        assert.are.same({ 100, 0, 100, 70 }, rect(out[2])) -- align stretch (the default)
        assert.are.equal(70, h)
        out = solve({ layout = "grid", columns = 2, align = "start" }, 200, { label(60), box(14) })
        assert.are.same({ 100, 0, 100, 14 }, rect(out[2]))
        out = solve({ layout = "grid", columns = 2, align = "end" }, 200, { label(60), box(14) })
        assert.are.same({ 100, 56, 100, 14 }, rect(out[2]))
        out = solve({ layout = "grid", columns = 2, align = "center" }, 200, { label(60), box(14) })
        assert.are.same({ 100, 28, 100, 14 }, rect(out[2]))
    end)

    it("insets by border and padding, and a child's margin inside its cell", function()
        local out, h = solve(
            { layout = "grid", columns = 1, padding = "m", border = { size = 1, color = "line" } },
            200,
            { box(20, 0, { margin = 4 }) }
        )
        assert.are.same({ 13, 13, 174, 20 }, rect(out[1]))
        assert.are.equal(1 + 8 + 4 + 20 + 4 + 8 + 1, h)
        out = solve(
            { layout = "grid", columns = 1, padding = { 1, 2, 3, 4 } },
            100,
            { box(10, 0, { margin = { 5, 6, 7, 8 } }) }
        )
        assert.are.same({ 12, 6, 80, 10 }, rect(out[1]))
    end)

    it("fits as many columns as { minWidth } allows, at least one", function()
        local out = solve(
            { layout = "grid", columns = { minWidth = 140 }, gap = 10 },
            300,
            { box(10), box(10), box(10) }
        )
        assert.are.same({ 0, 0, 145, 10 }, rect(out[1]))
        assert.are.same({ 155, 0, 145, 10 }, rect(out[2]))
        assert.are.same({ 0, 20, 145, 10 }, rect(out[3]))
        out = solve({ layout = "grid", columns = { minWidth = 140 } }, 100, { box(10), box(10) })
        assert.are.same({ 0, 0, 100, 10 }, rect(out[1]))
        assert.are.same({ 0, 10, 100, 10 }, rect(out[2]))
    end)

    it("survives width 0 and columns 0 without a division", function()
        local out, h = solve({ layout = "grid", columns = 2, gap = 8, padding = 4 }, 0, { label(10), box(10) })
        assert.are.equal(0, out[1].w)
        assert.are.equal(0, out[2].w)
        assert.is_true(h >= 8 and h < math.huge)
        local s = K.MergeStyle(nil, { layout = "grid" })
        s.columns = 0 -- the validator refuses it; the solver still never divides by it
        local o = {}
        local _, h2 = K.Solve(s, 100, { box(10), box(10) }, o)
        assert.are.same({ 0, 0, 100, 10 }, rect(o[1]))
        assert.are.equal(20, h2)
    end)

    it("caps the content at maxWidth", function()
        local out = {}
        local _, _, used = K.Solve(
            K.MergeStyle(nil, { layout = "grid", columns = 2, maxWidth = 600 }),
            1000,
            { box(10), box(10) },
            out
        )
        assert.are.equal(600, used)
        assert.are.same({ 300, 0, 300, 10 }, rect(out[2]))
    end)
end)

describe("the UI kit solver: stack", function()
    it("stacks a column with a gap; children fill the width (stretch)", function()
        local out, h = solve({ layout = "stack", gap = 4 }, 100, { box(10), box(20), box(30) })
        assert.are.same({ 0, 0, 100, 10 }, rect(out[1]))
        assert.are.same({ 0, 14, 100, 20 }, rect(out[2]))
        assert.are.same({ 0, 38, 100, 30 }, rect(out[3]))
        assert.are.equal(68, h)
    end)

    it("aligns a column's children at their natural width", function()
        local out = solve({ layout = "stack", align = "start" }, 100, { box(10, 40) })
        assert.are.same({ 0, 0, 40, 10 }, rect(out[1]))
        out = solve({ layout = "stack", align = "center" }, 100, { box(10, 40) })
        assert.are.same({ 30, 0, 40, 10 }, rect(out[1]))
        out = solve({ layout = "stack", align = "end" }, 100, { box(10, 40) })
        assert.are.same({ 60, 0, 40, 10 }, rect(out[1]))
        out = solve({ layout = "stack", align = "end" }, 100, { box(10, 400) }) -- never wider than the column
        assert.are.same({ 0, 0, 100, 10 }, rect(out[1]))
    end)

    it("justifies a row: start, center, end, between (one child: start, no division)", function()
        local kids = { box(10, 40), box(10, 60) }
        local out = solve({ layout = "stack", direction = "row", gap = 10 }, 200, kids)
        assert.are.same({ 0, 50 }, { out[1].x, out[2].x })
        out = solve({ layout = "stack", direction = "row", gap = 10, justify = "center" }, 200, kids)
        assert.are.same({ 45, 95 }, { out[1].x, out[2].x })
        out = solve({ layout = "stack", direction = "row", gap = 10, justify = "end" }, 200, kids)
        assert.are.same({ 90, 140 }, { out[1].x, out[2].x })
        out = solve({ layout = "stack", direction = "row", gap = 10, justify = "between" }, 200, kids)
        assert.are.same({ 0, 140 }, { out[1].x, out[2].x })
        out = solve({ layout = "stack", direction = "row", justify = "between" }, 200, { box(10, 40) })
        assert.are.same({ 0, 0, 40, 10 }, rect(out[1]))
    end)

    it("grows a row's children by their grow share; a grow total of 0 grows nothing", function()
        local out = solve(
            { layout = "stack", direction = "row" },
            300,
            { box(10, 50, { grow = 1 }), box(10, 50, { grow = 3 }) }
        )
        assert.are.same({ 0, 0, 100, 10 }, rect(out[1]))
        assert.are.same({ 100, 0, 200, 10 }, rect(out[2]))
        out = solve({ layout = "stack", direction = "row" }, 300, { box(10, 50, { grow = 0 }), box(10, 50) })
        assert.are.same({ 50, 50 }, { out[1].w, out[2].w })
        assert.are.same({ 0, 50 }, { out[1].x, out[2].x })
    end)

    it("shrinks an overflowing row by natural width, and aligns across the line height", function()
        local out, h = solve({ layout = "stack", direction = "row" }, 300, { box(10, 200), box(30, 400) })
        assert.are.same({ 0, 0, 100, 30 }, rect(out[1])) -- stretch: the line's height
        assert.are.same({ 100, 0, 200, 30 }, rect(out[2]))
        assert.are.equal(30, h)
        out = solve({ layout = "stack", direction = "row", align = "center" }, 300, { box(10, 100), box(30, 100) })
        assert.are.same({ 0, 10, 100, 10 }, rect(out[1]))
        out = solve({ layout = "stack", direction = "row", align = "end" }, 300, { box(10, 100), box(30, 100) })
        assert.are.same({ 0, 20, 100, 10 }, rect(out[1]))
    end)

    it("wraps a row onto new lines, each justified on its own", function()
        local out, h = solve(
            { layout = "stack", direction = "row", wrap = true, gap = 10, align = "start" },
            300,
            { box(10, 120), box(20, 120), box(10, 120) }
        )
        assert.are.same({ 0, 0, 120, 10 }, rect(out[1]))
        assert.are.same({ 130, 0, 120, 20 }, rect(out[2]))
        assert.are.same({ 0, 30, 120, 10 }, rect(out[3]))
        assert.are.equal(40, h)
    end)

    it("measures a long label in a row at the width it gets", function()
        local out, h = solve(
            { layout = "stack", direction = "row", gap = 10 },
            210,
            { label(100, { grow = 1 }), box(20, 100) }
        )
        assert.are.same({ 0, 0 }, { out[1].x, out[1].y })
        assert.is_true(out[1].w < 210 and out[1].w > 0)
        assert.are.equal(h, out[1].h)
        assert.is_true(h > 14)
    end)

    it("survives width 0", function()
        local out, h = solve(
            { layout = "stack", direction = "row", justify = "between", gap = 4 },
            0,
            { box(10, 40), box(10) }
        )
        assert.are.equal(0, out[1].w)
        assert.are.equal(10, h)
    end)
end)

describe("the UI kit solver: pixel rounding", function()
    local function onGrid(v, px)
        local k = v / px
        return math.abs(k - math.floor(k + 0.5)) < 1e-6
    end

    it("puts every edge on the pixel grid and keeps neighbours flush", function()
        local px = 0.7111 -- a 1080p screen at UI scale 1.0: 768 / 1080
        local out, h = solve(
            { layout = "grid", columns = 3, gap = 5, padding = 3 },
            101,
            { box(10.3), box(9), box(9), box(9) },
            px
        )
        for i = 1, 4 do
            local r = out[i]
            assert.is_true(onGrid(r.x, px) and onGrid(r.y, px) and onGrid(r.x + r.w, px) and onGrid(r.y + r.h, px), i)
        end
        assert.is_true(onGrid(h, px))
        assert.is_true(out[1].h >= 10.3) -- heights round up: a line is never clipped
        assert.are.equal(out[4].y, K.Snap(out[1].y + out[1].h + 5, px)) -- the next row starts one gap below
    end)

    it("snaps nothing without a pixel size, and never divides by a zero one", function()
        assert.are.equal(10.3, K.Snap(10.3))
        assert.are.equal(10.3, K.Snap(10.3, 0))
        assert.are.equal(10.3, K.SnapUp(10.3, -1))
        assert.are.equal(1.5, K.Snap(1.4, 0.5))
        assert.are.equal(1.5, K.SnapUp(1.01, 0.5))
        assert.are.equal(1, K.SnapUp(1, 0.5))
    end)

    it("a value half way between two pixels goes up, however it was worked out", function()
        for _, px in ipairs({ 768 / 1440, 768 / 1080, 0.64, 1 }) do
            for n = 1, 400 do
                local half = (n + 0.5) * px
                for k = 1, 90, 11 do -- the same place, k pixels taken off first and put back
                    local d = K.Snap(half - k * px, px) + k * px - K.Snap(half, px)
                    assert.is_true(math.abs(d) < 1e-6, ("px %s, pixel %d.5, %d off: %s"):format(px, n, k, d))
                end
            end
        end
    end)
end)

describe("the UI kit slider values", function()
    it("clamps and snaps to the step, guarding step 0 and max below min", function()
        assert.are.equal(10, K.SnapValue(9.6, 0, 100, 1))
        assert.are.equal(100, K.SnapValue(140, 0, 100, 1))
        assert.are.equal(0, K.SnapValue(-3, 0, 100, 1))
        assert.are.equal(0.3, K.SnapValue(0.29, 0, 1, 0.1))
        assert.are.equal(5, K.SnapValue(6, 5, 20, 5)) -- steps count from the minimum
        assert.are.equal(7.25, K.SnapValue(7.25, 0, 10, 0))
        assert.are.equal(5, K.SnapValue(9, 5, 3, 1))
        assert.are.equal(0, K.SnapValue(0 / 1, 0, 10, 1))
    end)

    -- (owner 11-30) the number only: the unit is the tooltip's line ("Entered in seconds."), never in the box
    it("formats with the step's decimals, the number only", function()
        assert.are.equal("12", K.FormatValue(12, 1))
        assert.are.equal("12.5", K.FormatValue(12.5, 0.5, "%"))
        assert.are.equal("0.05", K.FormatValue(0.05, 0.05, " s"))
        assert.are.equal("3", K.FormatValue(3, 0))
    end)
end)

-- (K0b) one rule for unequal columns: the form row, a grid's list of columns, a list's columns
describe("the UI kit column rule", function()
    local S = K.Theme.size
    local FORM = { { width = "label", min = 1 }, { width = "field", min = 120 }, "action" }

    -- { left, width } per column
    local function columns(spec, width, gap, px)
        local out, t = K.Columns(spec, width, gap, {}, px), {}
        for i = 1, #spec do
            t[i] = { out[i].x, out[i].w }
        end
        return t
    end

    it(
        "takes numbers and theme sizes, a fill takes what is left, more than one share it on top of their minimums",
        function()
            assert.are.same({ { 0, 22 }, { 30, S.label } }, columns({ 22, "label" }, 900, 8))
            assert.are.same({ { 0, 22 }, { 30, 142 }, { 180, 20 } }, columns({ 22, "fill", 20 }, 200, 8))
            assert.are.same({ { 0, 150 }, { 150, 50 } }, columns({ { width = "fill", min = 100 }, "fill" }, 200, 0))
            assert.are.same({ { 0, 40 } }, columns({ { width = 30, min = 40 } }, 200, 0)) -- the minimum wins
        end
    )

    it(
        "short: the last column with a minimum gives way first, down to it, then the one before; a fixed one never",
        function()
            local need = S.label + 8 + S.field + 8 + S.action
            local function widths(w)
                local c = columns(FORM, w, 8)
                assert.are.equal(w, c[3][1] + c[3][2]) -- no more and no less than the width
                return { c[1][2], c[2][2], c[3][2] }
            end
            assert.are.same({ S.label, S.field, S.action }, widths(need))
            assert.are.same({ S.label, S.field - 50, S.action }, widths(need - 50))
            assert.are.same({ S.label, 120, S.action }, widths(need - (S.field - 120)))
            assert.are.same({ S.label - 30, 120, S.action }, widths(need - (S.field - 120) - 30))
            -- under every minimum: the same order again, down to nothing
            assert.are.same({ 1, 60, S.action }, widths(1 + 8 + 60 + 8 + S.action))
            assert.are.same({ 0, 0, S.action }, widths(16 + S.action))
            -- a fill has given all it had before any other gives way
            assert.are.same(
                { { 0, 40 }, { 40, 0 }, { 40, 60 } },
                columns({ { width = 80, min = 20 }, "fill", 60 }, 100, 0)
            )
            assert.are.same({ { 0, 80 }, { 80, 0 }, { 80, 60 } }, columns({ 80, "fill", 60 }, 0, 0)) -- nothing may: it overflows
        end
    )

    it("puts every edge on the pixel grid, the gaps too, and allocates nothing once warm", function()
        local px = 0.7
        for i, c in ipairs(columns({ "fill", 33.3, "fill" }, 301, 7, px)) do
            for _, e in ipairs({ c[1], c[1] + c[2] }) do
                assert.is_true(math.abs(e / px - math.floor(e / px + 0.5)) < 1e-6, i .. ": " .. e)
            end
        end
        for w = 200, 574 do -- the row's end is the row's edge, whatever is off the grid: the width, a gap, a column
            local c = K.Columns({ 40, "fill", 25 }, w, 8, {}, px)
            assert.is_true(math.abs(c[3].x + c[3].w - K.Snap(w, px)) < 1e-6, w)
        end
        local out = K.Columns(FORM, 500, 8, {}, px)
        collectgarbage()
        collectgarbage("stop")
        local before = collectgarbage("count")
        for w = 100, 900 do
            K.Columns(FORM, w, 8, out, px)
        end
        local after = collectgarbage("count")
        collectgarbage("restart")
        assert.are.equal(before, after)
    end)

    it("a misspelt size name raises, as the style's check does", function()
        for _, spec in ipairs({ { "lable" }, { { width = "lable" } }, { { width = "fill", min = "lable" } } }) do
            local ok, err = pcall(columns, spec, 200, 8)
            assert.is_false(ok)
            assert.is_truthy(err:find("lable", 1, true), err)
        end
    end)

    it("a grid takes the same list: cells on its columns, a span over several, rows as before", function()
        local style = { layout = "grid", columns = { 40, { width = 100, min = 20 }, "action" }, gap = 8, padding = 10 }
        local out = solve(style, 20 + 40 + 8 + 100 + 8 + S.action, {
            box(10),
            label(20), -- 140 wide in a 100 column: two lines
            box(10),
            box(12, 0, { span = 2 }),
            box(5),
            box(7, 0, { span = "full" }),
        })
        assert.are.equal(3, out.cols)
        assert.are.same({ x = 10, y = 10, w = 40, h = 28 }, out[1])
        assert.are.same({ x = 58, y = 10, w = 100, h = 28 }, out[2])
        assert.are.same({ x = 166, y = 10, w = S.action, h = 28 }, out[3])
        assert.are.same({ x = 10, y = 46, w = 148, h = 12 }, out[4])
        assert.are.same({ x = 166, y = 46, w = S.action, h = 12 }, out[5])
        assert.are.same({ x = 10, y = 66, w = 156 + S.action, h = 7 }, out[6])
        out = solve(style, 20 + 40 + 8 + 50 + 8 + S.action, { box(1), box(1), box(1) })
        assert.are.equal(50, out[2].w) -- short: the one with a minimum
    end)
end)
