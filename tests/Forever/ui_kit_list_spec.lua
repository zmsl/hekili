-- tests/Forever/ui_kit_list_spec.lua (APL editor plan, lane K1; design §2.5, V2, V3, V8, V19, V76, V88, V89): the List:
-- rows from data on shared columns, only the ones in view built, one row picked by its key, by the mouse.
local contract = require("Forever.helpers.kit_contract")
local input = require("vendor.wowui-harness.input")
local alloc = require("Game.State.helpers.alloc")

local PX = { 1, 0.64, 768 / 1440, 768 / 1080, 0.9 }

describe("the UI kit List", function()
    local C, W, K, AceGUI, T
    before_each(function()
        C = contract.new()
        W, K, AceGUI, T = C.W, C.K, C.AceGUI, C.K.Theme
        contract.sliders(W)
    end)
    after_each(function()
        assert.are.same({}, C.H.errors)
    end)

    local function pixel(px)
        rawset(C.env.PixelUtil, "GetPixelToUIUnitFactor", function()
            return px
        end)
        K.RelayoutAll()
        assert.are.equal(px, K.px)
    end

    -- a list alone on a page `width` wide
    local function make(o, width)
        local page = AceGUI:Create("HekiliKitPage")
        page.frame:SetPoint("TOPLEFT", C.env.UIParent, "TOPLEFT", 0, 0)
        page.frame:Show()
        local l = AceGUI:Create("HekiliKitList")
        page:AddChild(l)
        l:SetOptions(o)
        page:SetWidth(width or 400)
        return l, page
    end

    local function rowsOf(n)
        local rows = {}
        for i = 1, n do
            rows[i] = { key = "k" .. i, text = "Row " .. i }
        end
        return rows
    end

    -- the row frames on screen, first to last
    local function drawn(l)
        local out = {}
        for _, f in ipairs(l.frames) do
            if f:IsShown() then
                out[#out + 1] = f
            end
        end
        table.sort(out, function(a, b)
            return a.index < b.index
        end)
        return out
    end

    local function frameOf(l, key)
        for _, f in ipairs(drawn(l)) do
            if f.row.key == key then
                return f
            end
        end
    end

    -- the texts a row frame shows, left to right
    local function texts(f)
        local out = {}
        for _, fs in ipairs(f.cells) do
            if fs:IsShown() and fs:GetText() ~= "" then
                out[#out + 1] = fs:GetText()
            end
        end
        return table.concat(out, " | ")
    end

    local function all(l)
        local out = {}
        for i, f in ipairs(drawn(l)) do
            out[i] = texts(f)
        end
        return table.concat(out, ", ")
    end

    -- { left, top, width, height } from the list's top left
    local function rel(region, l)
        local r, f = W.rect(region), W.rect(l.frame)
        return { r.left - f.left, r.top - f.top, r.width, r.height }
    end

    local function color(token)
        local c = K.Color(token)
        return { c[1], c[2], c[3], 1 }
    end
    local function inked(fs)
        return W.PF.TextColor(fs)
    end

    describe("rows", function()
        it("draws one line per row, top to bottom, and is as high as its rows", function()
            local l = make({ rows = rowsOf(3) })
            assert.are.equal("Row 1, Row 2, Row 3", all(l))
            local h = T.size.row
            for i, f in ipairs(drawn(l)) do
                assert.are.same({ 0, (i - 1) * h, 400, h }, rel(f, l))
            end
            assert.are.equal(3 * h, W.rect(l.frame).height)
            l:SetRows(rowsOf(2))
            assert.are.equal("Row 1, Row 2", all(l))
            assert.are.equal(2 * h, W.rect(l.frame).height)
        end)

        it("builds only the rows in view of 10,000, and asks a long source for no other", function()
            local rows, asked = rowsOf(10000), 0
            local source = {
                count = 10000,
                at = function(i)
                    asked = asked + 1
                    return rows[i]
                end,
            }
            local h = T.size.row
            for _, data in ipairs({ rows, source }) do
                local l = make({ rows = data, height = 10 * h })
                assert.are.equal(10 * h, W.rect(l.frame).height)
                assert.is_true(#l.frames <= 11, #l.frames .. " row frames")
                assert.are.equal("k1", drawn(l)[1].row.key)
                input.Fire(l.bar, "OnValueChanged", 1e9) -- dragged to the end
                assert.are.equal("k10000", drawn(l)[#drawn(l)].row.key)
                assert.are.same({ 0, 9 * h, 400 - K.SCROLLBAR, h }, rel(frameOf(l, "k10000"), l))
                input.Fire(l.view, "OnMouseWheel", 1)
                assert.are.same({ 0, 9 * h, 400 - K.SCROLLBAR, h }, rel(frameOf(l, "k9997"), l)) -- three rows back
                input.Fire(l.bar, "OnValueChanged", 100.4) -- between two pixels: on one
                assert.are.equal(100, l.scroll)
                input.Fire(l.view, "OnMouseWheel", 99)
                assert.are.equal(0, rel(frameOf(l, "k1"), l)[2])
                assert.is_true(#l.frames <= 12, #l.frames .. " row frames")
            end
            assert.is_true(asked < 200, asked .. " rows asked for")
        end)

        it("looks for a pick in a long source once; then moving it asks for the rows in view alone", function()
            local rows, asked = rowsOf(10000), 0
            local source = {
                count = 10000,
                at = function(i)
                    asked = asked + 1
                    return rows[i]
                end,
            }
            local l = make({ rows = source, height = 200, selected = "k5000" })
            assert.is_truthy(frameOf(l, "k5000"))
            assert.is_true(asked < 5200, asked .. " rows asked for")
            asked = 0
            for _ = 1, 5 do
                l:Step(1)
            end
            l:SetRows(source)
            assert.are.equal("k5005", l.selected)
            assert.is_true(asked < 400, asked .. " rows asked for")
        end)

        it("a long source with children or second lines raises in the caller's call", function()
            local source = {
                count = 1,
                at = function()
                    return { key = "a", text = "A" }
                end,
            }
            local l = make({})
            for _, k in ipairs({ "children", "detail" }) do
                local ok, err = pcall(l.SetOptions, l, { rows = source, [k] = function() end })
                assert.is_false(ok, k)
                assert.is_truthy(tostring(err):find("an array", 1, true), err)
            end
        end)

        it("allocates nothing while it scrolls, once warm", function()
            local rows = rowsOf(300)
            for i, r in ipairs(rows) do
                r.icon, r.tip, r.marker = i, "tip", i % 7 == 0 and "error" or nil
                r.text = i % 5 == 0 and "{spell:6603}" or r.text
                r.header, r.sub = i % 20 == 1, i % 20 == 1 and "sub" or nil
                r.text = r.header and "|cff71d5ffRip|r " .. i or r.text -- a spell's name in a heading
            end
            local l = make({ rows = rows, height = 200 })
            for y = 0, l.scrollMax, 10 do
                input.Fire(l.bar, "OnValueChanged", y)
            end
            local nothing = function() end -- the harness records each call in a table of its own
            for _, f in ipairs(C.H.frames) do
                for _, k in ipairs({
                    "SetPoint",
                    "ClearAllPoints",
                    "SetSize",
                    "SetWidth",
                    "SetHeight",
                    "SetText",
                    "SetTexture",
                    "Show",
                    "Hide",
                    "SetShown",
                    "SetTextColor",
                    "SetColorTexture",
                    "SetJustifyH",
                    "SetAlpha",
                    "SetDesaturated",
                    "SetValue",
                    "SetFrameLevel",
                    "SetParent",
                    "EnableMouse",
                }) do
                    rawset(f, k, nothing)
                end
                rawset(f, "GetUnboundedStringWidth", function()
                    return 30
                end)
            end
            local change = l.bar:GetScript("OnValueChanged")
            local before = drawn(l)[1].row
            local bytes = alloc.bytes(function(i)
                change(l.bar, (i * 37) % l.scrollMax)
            end, 500)
            assert.are_not.equal(before, l.frames[1].row)
            assert.are.equal(0, bytes)
        end)

        it("a row that stays in view keeps its frame; a frame given another row lets its tooltip go", function()
            local rows = rowsOf(50)
            for _, r in ipairs(rows) do
                r.tip = "About " .. r.key
            end
            local l = make({ rows = rows, height = 5 * T.size.row })
            local f3, f1 = frameOf(l, "k3"), frameOf(l, "k1")
            input.Fire(f3, "OnEnter")
            input.Fire(l.bar, "OnValueChanged", T.size.row * 2)
            assert.are.equal(f3, frameOf(l, "k3"))
            assert.are.equal("About k3", W.tooltip().lines[1])
            input.Fire(f3, "OnLeave")
            f1 = frameOf(l, "k4")
            input.Fire(f1, "OnEnter")
            assert.is_true(W.tooltip().shown)
            input.Fire(l.bar, "OnValueChanged", T.size.row * 30)
            assert.is_false(W.tooltip().shown)
            input.Fire(f1, "OnEnter")
            assert.is_true(W.tooltip().shown)
            l:SetRows({ { key = "other", text = "Other" } }) -- the list has other rows now
            assert.is_false(W.tooltip().shown)
        end)

        it("new rows let every tooltip go, also when the caller changed its own row table in place", function()
            local rows = rowsOf(2)
            rows[1].tip = "Old"
            local l = make({ rows = rows })
            input.Fire(frameOf(l, "k1"), "OnEnter")
            assert.are.same({ "Old" }, W.tooltip().lines)
            rows[1].tip = "New"
            l:SetRows(rows)
            assert.is_false(W.tooltip().shown)
        end)

        it("scrolls on its own pixels, whatever list was laid out last", function()
            local l, page = make({ rows = rowsOf(40), height = 200 })
            pixel(0.64)
            local px = K.px
            rawset(C.env.PixelUtil, "GetPixelToUIUnitFactor", function()
                return 1
            end)
            make({ rows = rowsOf(3) })
            assert.are.same({ 0.64, 1 }, { px, K.px })
            l.bar:SetValue(72)
            assert.is_true(math.abs(l.scroll / px - math.floor(l.scroll / px + 0.5)) < 1e-6, tostring(l.scroll))
            for _, f in ipairs(drawn(l)) do -- the rows that came into view too
                local x = rel(f.cells[1], l)[1]
                assert.is_true(math.abs(x / px - math.floor(x / px + 0.5)) < 1e-6, tostring(x))
            end
            AceGUI:Release(page)
        end)

        it("resized, it keeps its rows, scrolls back into view and leaves no row behind", function()
            local l, page = make({ rows = rowsOf(40), height = 6 * T.size.row }, 500)
            input.Fire(l.bar, "OnValueChanged", 1e9)
            local last = frameOf(l, "k40")
            input.Fire(last, "OnEnter")
            for w = 500, 420, -1 do
                page:SetWidth(w)
                assert.are.equal(last, frameOf(l, "k40"))
                assert.are.same({ 0, 5 * T.size.row, w - K.SCROLLBAR, T.size.row }, rel(last, l))
            end
            l:SetRows(rowsOf(3)) -- now nothing to scroll: the bar goes, its room stays
            assert.are.equal("Row 1, Row 2, Row 3", all(l))
            assert.is_false(l.bar:IsShown())
            assert.are.same({ 0, 0, 420 - K.SCROLLBAR, T.size.row }, rel(frameOf(l, "k1"), l))
            assert.are.equal(6 * T.size.row, W.rect(l.frame).height)
        end)

        it("a row half in view is cut at the list's edge; the wheel is the page's when nothing is cut", function()
            local wheel
            W.set("EnableMouseWheel", function(_, on)
                wheel = on
            end)
            local l = make({ rows = rowsOf(20), height = 100 })
            input.Fire(l.bar, "OnValueChanged", 10)
            local cut = W.visibleRect(frameOf(l, "k1"))
            assert.are.equal(T.size.row - 10, cut.height)
            assert.is_true(wheel)
            l:SetRows(rowsOf(2))
            assert.is_false(wheel)
        end)

        it("with no rows it shows the caller's line, inside the list", function()
            local l = make({ rows = {}, empty = "Nothing here." })
            assert.are.equal("", all(l))
            assert.is_true(l.emptyFs:IsVisible())
            assert.are.equal("Nothing here.", l.emptyFs:GetText())
            assert.is_true(W.rect(l.frame).height >= T.size.row)
            l:SetRows(rowsOf(1))
            assert.is_false(l.emptyFs:IsVisible())
        end)
    end)

    describe("the look of a row", function()
        it("header, second text, icon, marker, off: each in its place; texts start on one line", function()
            W.set("SetAlpha", function(self, a)
                rawset(self, "alpha", a)
            end)
            local l = make({
                rows = {
                    { header = true, text = "Group", sub = "more" },
                    { key = "a", text = "With", icon = 11, marker = "error" },
                    { key = "b", text = "Without", marker = "warning" },
                    { key = "c", text = "Off", marker = "off" },
                    { key = "d", text = "Locked", disabled = true, icon = 12 },
                },
            })
            local f = drawn(l)
            assert.are.equal("Group", texts(f[1]))
            assert.are.equal("more", f[1].sub:GetText())
            assert.is_true(rel(f[1].sub, l)[1] > rel(f[1].cells[1], l)[1] + 5 * 7)
            assert.are.same(color("gold"), inked(f[1].cells[1]))
            assert.is_false(f[2].sub:IsShown())
            local x = rel(f[2].cells[1], l)[1]
            for i = 3, 5 do
                assert.are.equal(x, rel(f[i].cells[1], l)[1])
            end
            assert.is_true(rel(f[1].cells[1], l)[1] < x) -- the group's name over the icons
            assert.are.same({ true, false, true }, { f[2].icon:IsShown(), f[3].icon:IsShown(), f[5].icon:IsShown() })
            assert.is_true(rel(f[2].icon, l)[1] + rel(f[2].icon, l)[3] <= x)
            assert.are.same({ 1, T.look.off.alpha }, { rawget(f[2].icon, "alpha"), rawget(f[5].icon, "alpha") })
            for i, on in pairs({ [1] = false, [2] = true, [3] = true, [4] = true, [5] = false }) do
                assert.are.equal(on, f[i].mark:IsShown(), i)
            end
            local text, mark = rel(f[2].cells[1], l), rel(f[2].mark, l)
            assert.is_true(text[1] + text[3] <= mark[1])
            assert.is_true(mark[1] + mark[3] <= 400)
            assert.are.same(color("text"), inked(f[2].cells[1]))
            assert.are.same(color(T.look.off.ink), inked(f[4].cells[1]))
            assert.are.same(color(T.look.off.ink), inked(f[5].cells[1]))
            assert.are.same({ false, true, true, true, false }, {
                f[1].hover:IsShown(),
                f[2].hover:IsShown(),
                f[3].hover:IsShown(),
                f[4].hover:IsShown(),
                f[5].hover:IsShown(),
            })
        end)

        -- LIST-HEAD (owner 12-25): as in an open drop-down list (ui_kit_open_list_spec)
        for _, look in ipairs({ "plain", "line", "band" }) do
            it("the entries stand behind their group's name, in its gold, with room over it: " .. look, function()
                T.heading.look = look
                local room = K.Space(T.heading[look].room)
                local function mark(f)
                    return f.heading and f.heading:IsVisible() and rel(f.heading, { frame = f }) or nil
                end
                local rows = {
                    { header = true, text = "|cff71d5ffRip|r and more" },
                    { key = "a", text = "One" },
                    { key = "b", text = "Two" },
                    { header = true, text = "Pets" },
                    { key = "c", text = "Three" },
                }
                local l = make({ rows = rows, selected = "a" })
                local row, y = T.size.row, 0
                for i, f in ipairs(drawn(l)) do
                    local head = f.row.header
                    local tall = row + (head and i > 1 and room or 0)
                    local r, text = rel(f, l), rel(f.cells[1], l)
                    assert.are.same({ head and 0 or T.heading.step, y, tall }, { r[1], r[2], r[4] }, i)
                    assert.are.equal(K.Space("s") + r[1], text[1])
                    local m = mark(f)
                    assert.are.equal(head and look ~= "plain" or false, m ~= nil, i)
                    if m then
                        assert.are.equal(400, m[1] + m[3])
                        assert.are.equal(tall - row / 2, m[2] + m[4] / 2) -- in the row's line, under the room
                        if look == "band" then
                            assert.are.same({ 0, row }, { m[1], m[4] })
                        else
                            assert.is_true(m[1] > K.Space("s") + f.cells[1]:GetUnboundedStringWidth())
                        end
                    end
                    y = y + tall
                end
                assert.are.equal(y, W.rect(l.frame).height)
                assert.are.equal("Rip and more", drawn(l)[1].cells[1]:GetText()) -- a name's own colour is not over the gold
                -- without a group it is as before, in the same frames
                l:SetRows(rowsOf(4))
                for i, f in ipairs(drawn(l)) do
                    assert.are.same({ 0, (i - 1) * row, 400, row }, rel(f, l))
                    assert.is_nil(mark(f))
                end
                assert.are.equal(4 * row, W.rect(l.frame).height)
            end)
        end

        it("the tooltip: the row's own, the whole text when it is cut, why it is off", function()
            local long = "Anameofonewordfartoolongforsonarrowalist" -- one word: all the harness calls cut
            local l = make({
                rows = {
                    { key = "a", text = "Short", tip = "Help" },
                    { key = "b", text = long, tip = { title = "T", text = "Help" } },
                    { key = "c", text = long },
                    { key = "d", text = "Short", disabled = true, reason = "Locked." },
                    { key = "e", text = "Short" },
                },
            }, 120)
            local want = { a = { "Help" }, b = { "T", long, "Help" }, c = { long }, d = { "Locked." } }
            for _, f in ipairs(drawn(l)) do
                input.Fire(f, "OnEnter")
                assert.are.same(want[f.row.key], W.tooltip().shown and W.tooltip().lines or nil, f.row.key)
                input.Fire(f, "OnLeave")
                assert.is_false(W.tooltip().shown)
            end
        end)

        it("a name still on its way is drawn again when the client has it", function()
            local core, name = C.H.Hekili, nil
            local r = contract.resolver(core)
            K.UseResolver(r)
            r:RegisterToken("late", function()
                return name
            end, function() end)
            local l = make({ rows = { { key = "a", text = "{late:1}" } } })
            local was = all(l)
            name = "Arrived"
            l:OnTokenData()
            assert.are_not.equal("Arrived", was)
            assert.are.equal("Arrived", all(l))
        end)
    end)

    describe("columns", function()
        local COLS = {
            { key = "text", width = "fill" },
            { key = "op", width = 40, align = "center" },
            { key = "n", width = 60, align = "end" },
        }
        local function row(key, indent)
            return { key = key, text = "Left " .. key, indent = indent, cells = { op = ">", n = "12" } }
        end

        it("puts each cell on the kit's shared columns, justified as asked", function()
            local l = make({ rows = { row("a") }, columns = COLS }, 300)
            local f = drawn(l)[1]
            assert.are.equal("Left a | > | 12", texts(f))
            local pad = K.Space("s")
            local c = K.Columns({ "fill", 40, 60 }, 300 - 2 * pad, K.Space("m"), {}, 1)
            for i = 1, 3 do
                local r = rel(f.cells[i], l)
                assert.are.same({ pad + c[i].x, c[i].w }, { r[1], r[3] }, i)
            end
        end)

        it("an indent comes out of the fill column: the others line up at every depth, width and pixel size", function()
            local l, page = make({ rows = { row("a"), row("b", 1), row("c", 2), row("d", 3) }, columns = COLS }, 300)
            for _, px in ipairs(PX) do
                pixel(px)
                for w = 300, 340 do
                    page:SetWidth(w)
                    local f = drawn(l)
                    local at = rel(f[1].cells[2], l)
                    for i = 2, 4 do
                        for c = 2, 3 do
                            local a, b = rel(f[1].cells[c], l), rel(f[i].cells[c], l)
                            assert.is_true(
                                math.abs(a[1] - b[1]) < 1e-6,
                                ("px %s width %d depth %d column %d: %s, %s"):format(px, w, i - 1, c, a[1], b[1])
                            )
                            assert.is_true(math.abs(a[3] - b[3]) < 1e-6)
                        end
                        local step = rel(f[i].cells[1], l)[1] - rel(f[i - 1].cells[1], l)[1]
                        assert.is_true(math.abs(step - T.size.indent) <= px)
                        assert.is_true(
                            math.abs(step / px - math.floor(step / px + 0.5)) < 1e-6,
                            "whole pixels: " .. px .. " " .. w .. " " .. step / px
                        )
                    end
                    assert.is_true(at[1] > 0)
                end
            end
        end)

        it(
            "framed: a dotted line of one pixel runs from under a row to the end of its tail, also after a scroll; another use of the row has none",
            function()
                local rows = {
                    { key = "g", text = "group", edge = "gold", tail = "end" },
                    { key = "a", text = "check", note = "", indent = 1 },
                    { key = "end", text = "add", bare = true, indent = 1 },
                    { key = "z", text = "after" },
                }
                local detail = function() end
                local l = make({ rows = rows, columns = COLS, framed = true, detail = detail, height = 60 }, 300)
                local f = drawn(l)
                local function line()
                    local r, last = rel(f[1].guide, l), rel(f[3], l)
                    assert.are.equal(rel(f[1], l)[2] + l.high[1], r[2])
                    assert.are.equal(K.px or 1, r[3])
                    assert.are.equal(last[2] + l.high[3], r[2] + r[4])
                    local cut = W.PF.LastCall(f[1].guide, "SetTexCoord") -- the file's eight texels: one a pixel
                    assert.are.same({ 0, 1, 0, r[4] / (8 * (K.px or 1)) }, { cut[1], cut[2], cut[3], cut[4] })
                end
                line()
                input.Fire(l.view, "OnMouseWheel", -1)
                line()
                l:SetOptions({ rows = { row("x") }, columns = COLS })
                W.settle()
                assert.is_false(f[1].guide:IsShown())
            end
        )

        it("a row without a box starts at the list's own edge, its other columns under those of the boxes", function()
            local function r(key, more)
                more.key, more.text, more.cells = key, key, { op = "op", n = "1" }
                return more
            end
            local rows = { r("box", {}), r("free", { bare = true }), { header = true, bare = true, text = "name" } }
            local l = make({ rows = rows, columns = COLS, framed = true, detail = function() end }, 300)
            local f = drawn(l)
            local box, free, name = rel(f[1].cells[1], l), rel(f[2].cells[1], l), rel(f[3].cells[1], l)
            assert.are.same({ 4, 0, 0 }, { box[1], free[1], name[1] })
            assert.are.equal(box[1] + box[3], free[1] + free[3])
            assert.are.equal(rel(f[1].cells[2], l)[1], rel(f[2].cells[2], l)[1])
        end)

        it("one cell may cover several columns", function()
            local r = { key = "a", text = "a whole condition", span = { text = 2 }, cells = { op = "never", n = "1" } }
            local l = make({ rows = { row("x"), r }, columns = COLS }, 300)
            local a, b = drawn(l)[1], drawn(l)[2]
            assert.are.equal("a whole condition | 1", texts(b))
            local op, whole = rel(a.cells[2], l), rel(b.cells[1], l)
            assert.are.equal(op[1] + op[3], whole[1] + whole[3])
        end)

        it("the marker has its own column when there is one", function()
            local l = make({
                rows = { { key = "a", text = "A", marker = "error" }, { key = "b", text = "B" } },
                columns = { { key = "marker", width = 20 }, { key = "text", width = "fill" } },
            }, 300)
            local f = drawn(l)
            assert.is_true(rel(f[1].mark, l)[1] < rel(f[1].cells[2], l)[1])
            assert.are.same(rel(f[1].cells[2], l)[3], rel(f[2].cells[2], l)[3])
        end)

        it("a sign its own column has no room for ends the text there; with neither column there is none", function()
            local function mark(row, columns)
                local l, page = make({ rows = { row }, columns = columns }, 300)
                local f = drawn(l)[1]
                local shown = f.mark:IsShown()
                local m, t = shown and rel(f.mark, l), rel(f.cells[1], l)
                AceGUI:Release(page)
                return shown, m, t
            end
            local cols = { { key = "text", width = "fill" }, { key = "marker", width = 20 }, { key = "n", width = 60 } }
            for what, row in pairs({
                header = { header = true, text = "Group", marker = "error" },
                span = { key = "a", text = "A", marker = "error", span = { text = 2 }, cells = { n = "1" } },
            }) do
                local shown, m, t = mark(row, cols)
                assert.is_true(shown, what)
                assert.is_true(t[1] + t[3] <= m[1] and m[1] + m[3] <= 300 and m[2] >= 0, what)
                assert.is_true(t[3] > 100, what)
            end
            assert.is_false(
                (mark({ key = "a", marker = "error", cells = { a = "1" } }, { { key = "a", width = "fill" } }))
            )
        end)

        it("icon, sign, bar and the rows' right edge stand on whole pixels", function()
            local l, page = make({ rows = rowsOf(30), height = 100 }, 300)
            for _, px in ipairs(PX) do
                pixel(px)
                for _, grid in ipairs({ false, true }) do
                    local rows = rowsOf(30)
                    for i, row in ipairs(rows) do
                        row.icon, row.marker = i, "error"
                    end
                    l:SetOptions({
                        rows = rows,
                        height = 100,
                        layout = grid and "grid" or nil,
                        cellSize = grid and 37 or nil,
                    })
                    local w = math.floor(300 / px) * px
                    page:SetWidth(w)
                    local f = drawn(l)[1]
                    local icon, mark, bar, row = rel(f.icon, l), rel(f.mark, l), rel(l.bar, l), rel(f, l)
                    for what, v in pairs({
                        iconLeft = icon[1],
                        iconTop = icon[2],
                        markLeft = mark[1],
                        markTop = mark[2],
                        bar = bar[1],
                        row = row[1] + row[3],
                    }) do
                        assert.is_true(
                            math.abs(v / px - math.floor(v / px + 0.5)) < 1e-6,
                            ("%s at px %s: %s"):format(what, px, v / px)
                        )
                    end
                    assert.is_true(bar[1] + bar[3] <= w + px / 2)
                end
            end
        end)

        it("a wrong column raises at once, in the caller's call", function()
            local l = make({ rows = {} })
            for want, columns in pairs({
                ["needs a key"] = { { width = "fill" } },
                ["twice"] = { { key = "a", width = 1 }, { key = "a", width = 2 } },
                ["align"] = { { key = "a", width = "fill", align = "middle" } },
                ["columns"] = { { key = "a", width = "wide" } },
                ["at least one"] = {},
            }) do
                local ok, err = pcall(l.SetOptions, l, { rows = {}, columns = columns })
                assert.is_false(ok, want)
                assert.is_truthy(tostring(err):find(want, 1, true), tostring(err))
            end
            local mine = { { key = "a", width = "fill", align = "end" } }
            l:SetOptions({ rows = {}, columns = mine })
            assert.are.same({ { key = "a", width = "fill", align = "end" } }, mine)
        end)
    end)

    describe("picking", function()
        local function click(f)
            f:GetScript("OnClick")(f, "LeftButton")
        end
        -- the list, its picks and activations as the caller hears them
        local function picker(o, width)
            local heard = {}
            o.onSelect = function(key)
                heard[#heard + 1] = "select " .. key
            end
            o.onActivate = function(key)
                heard[#heard + 1] = "activate " .. key
            end
            local l, page = make(o, width)
            return l, heard, page
        end
        local function marked(l) -- the keys of the rows that look picked
            local out = {}
            for _, f in ipairs(drawn(l)) do
                if f.bg:IsShown() then
                    out[#out + 1] = f.row.key
                end
            end
            return table.concat(out, " ")
        end

        it(
            "a click picks the row and tells its key; one row looks picked; the caller's own set tells nothing",
            function()
                local l, heard = picker({ rows = rowsOf(4) })
                assert.is_nil(l.selected)
                click(frameOf(l, "k2"))
                assert.are.same({ "k2", "k2", { "select k2" } }, { l.selected, marked(l), heard })
                click(frameOf(l, "k2")) -- it is the picked one already
                assert.are.same({ "select k2" }, heard)
                l:SetSelected("k4")
                assert.are.same({ "k4", "k4", { "select k2" } }, { l.selected, marked(l), heard })
                local f = frameOf(l, "k4")
                assert.are.same(color(T.look.picked.ink), inked(f.cells[1]))
                local fill = K.Color(T.look.picked.fill)
                assert.are.same({ fill[1], fill[2], fill[3], 1 }, W.PF.ColorTexture(f.bg))
                l:SetSelected(nil)
                assert.are.same({ nil, "" }, { l.selected, marked(l) })
                assert.are.same(color("text"), inked(f.cells[1]))
                l:SetSelected("nobody")
                assert.is_nil(l.selected)
            end
        )

        it("the pick is a key: it follows a moved row, and goes with a deleted one", function()
            local rows = rowsOf(4)
            local l, heard = picker({ rows = rows, selected = "k3" })
            assert.are.equal("k3", marked(l))
            l:SetRows({ rows[3], rows[1], rows[2], rows[4] })
            assert.are.same({ "k3", "k3" }, { l.selected, marked(l) })
            assert.are.equal("k3", drawn(l)[1].row.key)
            l:SetRows({ rows[1], rows[2] })
            assert.are.same({ nil, "", {} }, { l.selected, marked(l), heard })
        end)

        it("a double click on the picked row activates it", function()
            local l, heard = picker({ rows = rowsOf(3) })
            local f = frameOf(l, "k2")
            click(f)
            input.Fire(f, "OnDoubleClick", "LeftButton")
            input.Fire(frameOf(l, "k3"), "OnDoubleClick", "LeftButton") -- the first click was on another row
            assert.are.same({ "select k2", "activate k2", "select k3" }, heard)
        end)

        it("a header and an off row take no click; a list that is off takes none, and each row says why", function()
            local l, heard = picker({
                rows = {
                    { header = true, text = "G" },
                    { key = "a", text = "A", disabled = true, reason = "Row off." },
                    { key = "b", text = "B", tip = "Help" },
                },
                selected = "b",
            })
            local f = drawn(l)
            for _, x in ipairs(f) do
                click(x)
                input.Fire(x, "OnDoubleClick", "LeftButton")
            end
            assert.are.same({ "activate b" }, heard)
            input.Fire(f[3], "OnEnter")
            l:SetDisabled(true, "Read-only in combat.")
            assert.is_false(W.tooltip().shown) -- it said the wrong thing now
            heard[1] = nil
            for i, want in ipairs({ { "Read-only in combat." }, { "Row off." }, { "Help", "Read-only in combat." } }) do
                click(f[i])
                input.Fire(f[i], "OnDoubleClick", "LeftButton")
                input.Fire(f[i], "OnEnter")
                assert.are.same(want, W.tooltip().lines)
                assert.is_false(f[i].hover:IsShown())
            end
            l:Step(1)
            assert.are.same({}, heard)
            assert.are.same({ "b", "b" }, { l.selected, marked(l) }) -- still the picked one, greyed
            assert.are.same(color(T.look.off.ink), inked(f[3].cells[1]))
            l:SetDisabled(false)
            assert.is_true(f[3].hover:IsShown())
            assert.are.same(color(T.look.picked.ink), inked(f[3].cells[1]))
        end)

        it("a click takes the focus from a text box first; its commit may give the list other rows", function()
            local l, heard, page = picker({ rows = rowsOf(2) })
            local box = AceGUI:Create("HekiliKitInput")
            page:AddChild(box)
            box:Focus()
            click(frameOf(l, "k1"))
            assert.is_nil(W.focus())
            assert.are.same({ "select k1" }, heard)
            box:Focus()
            box.edit:SetScript("OnEditFocusLost", function()
                l:SetRows({ { key = "x", text = "X" }, { key = "y", text = "Y" } })
            end)
            click(frameOf(l, "k2"))
            assert.are.same({ "select k1" }, heard) -- the row under the pointer is another one now
        end)

        it(
            "Step moves the pick over headers and off rows, into view, and stops at the ends; no key is the list's",
            function()
                local rows = rowsOf(30)
                table.insert(rows, 1, { header = true, text = "First" })
                table.insert(rows, 4, { header = true, text = "Second" })
                rows[5].disabled = true
                local l, heard = picker({ rows = rows, height = 5 * T.size.row })
                assert.are.equal("k1", l:Step(1)) -- nothing picked: the first
                assert.are.equal("k2", l:Step(1))
                assert.are.equal("k4", l:Step(1))
                assert.are.same({ "select k1", "select k2", "select k4" }, heard)
                for _ = 1, 40 do
                    l:Step(1)
                    local r = rel(frameOf(l, l.selected), l)
                    assert.is_true(r[2] >= 0 and r[2] + r[4] <= 5 * T.size.row, l.selected)
                end
                assert.are.same({ "k30", 29 }, { l.selected, #heard }) -- at the end: no more calls
                for _ = 1, 40 do
                    l:Step(-1)
                end
                assert.are.equal("k1", l.selected)
                assert.are.equal("First", texts(drawn(l)[1])) -- its group's name came into view with it
                l:SetSelected(nil)
                assert.are.equal("k30", l:Step(-1)) -- nothing picked: the last
                for _, f in ipairs(C.H.frames) do
                    assert.is_falsy(f:IsKeyboardEnabled() and f:IsVisible())
                end
            end
        )

        it("works from a text box the caller wires: Up and Down there, nothing without its focus", function()
            local l, heard, page = picker({ rows = rowsOf(3) })
            local box = AceGUI:Create("HekiliKitInput")
            page:AddChild(box)
            box:SetCallback("OnArrowPressed", function(_, _, key)
                if key == "DOWN" or key == "UP" then
                    l:Step(key == "DOWN" and 1 or -1)
                end
            end)
            box:Focus()
            W.key("DOWN")
            W.key("DOWN")
            W.key("LEFT")
            W.key("UP")
            assert.are.same({ "select k1", "select k2", "select k1" }, heard)
            W.key("ESCAPE")
            assert.is_true(W.key("DOWN").game)
            assert.are.equal(3, #heard)
        end)

        it("a pick from the caller comes into view, before the first layout too", function()
            local l, _, page = picker({ rows = rowsOf(100), height = 5 * T.size.row, selected = "k50" })
            assert.is_truthy(frameOf(l, "k50"))
            input.Fire(l.bar, "OnValueChanged", 0)
            page:SetWidth(390)
            assert.is_nil(frameOf(l, "k50")) -- once: the player has scrolled away
            input.Fire(l.bar, "OnValueChanged", 1e9)
            l:SetSelected("k9")
            assert.are.equal(0, rel(frameOf(l, "k9"), l)[2])
            page:SetWidth(380) -- a resize does not go back to it
            input.Fire(l.bar, "OnValueChanged", 1e9)
            page:SetWidth(379)
            assert.is_nil(frameOf(l, "k9"))
        end)

        it("a list turned off before its first layout still opens at its pick", function()
            local l = AceGUI:Create("HekiliKitList")
            l:SetOptions({ rows = rowsOf(100), height = 5 * T.size.row, selected = "k60" })
            l:SetDisabled(true, "Read-only.")
            l.frame:SetPoint("TOPLEFT", C.env.UIParent, "TOPLEFT", 0, 0)
            l:SetWidth(300)
            assert.is_truthy(frameOf(l, "k60"))
        end)

        it("GetRow gives a copy; nothing the list does writes to the caller's data (sealed)", function()
            local rows = rowsOf(5)
            rows[2].cells, rows[2].tip, rows[2].span = { x = "1" }, { text = "Help" }, { text = 1 }
            local mine = { rows = rows, columns = { { key = "text", width = "fill" }, { key = "x", width = 30 } } }
            C.sealed(function()
                local l = AceGUI:Create("HekiliKitList")
                l:SetOptions({
                    rows = mine.rows,
                    columns = mine.columns,
                    height = 60,
                    empty = "None",
                    onSelect = function() end,
                })
                l.frame:SetPoint("TOPLEFT", C.env.UIParent, "TOPLEFT", 0, 0)
                l:SetWidth(200)
                l:Step(1)
                click(frameOf(l, "k2"))
                local r = l:GetRow("k2")
                assert.are.same(rows[2], r)
                r.text, r.cells.x, r.tip.text, r.span.text = "changed", "2", "changed", 2
                assert.are.equal("Row 2", l:GetRow("k2").text)
                assert.is_nil(l:GetRow("nobody"))
                AceGUI:Release(l)
                assert.are.same({}, { l.selected, l:GetRow("k2") }) -- valid until the release
            end, nil, { mine = mine })
        end)

        it("comes back clean from the pool", function()
            local fresh, again, w = C.recycles("HekiliKitList", function(l)
                l:SetOptions({
                    rows = rowsOf(50),
                    columns = { { key = "marker", width = 20 }, { key = "text", width = "fill" } },
                    height = 100,
                    empty = "None",
                    selected = "k40",
                    onSelect = function() end,
                })
                l.frame:SetPoint("TOPLEFT", C.env.UIParent, "TOPLEFT", 0, 0)
                l:SetWidth(200)
                l:SetDisabled(true, "Off.")
                l:SetOptions({
                    rows = rowsOf(3),
                    selected = "k2",
                    handle = "Select",
                    detailMode = "always",
                    detail = function()
                        return AceGUI:Create("HekiliKitIcon")
                    end,
                    children = function(row)
                        return row.key == "k1" and { { key = "kid", text = "Kid" } } or nil
                    end,
                })
                l:SetOptions({ rows = rowsOf(30), layout = "grid", cellSize = 30, selected = "k9" })
            end)
            assert.are.same(fresh, again)
            AceGUI:Release(w)
            local cols = { { key = "text", width = "fill" }, { key = "a", width = 9 } }
            local l, page = make({ rows = rowsOf(1) }) -- laid out once, as the next user's will be
            AceGUI:Release(page)
            assert.are.equal(l, (make({ rows = rowsOf(1), columns = cols })))
            assert.are.equal(400 - 2 * K.Space("s") - 9 - K.Space("m"), rel(drawn(l)[1].cells[1], l)[3])
        end)
    end)

    describe("a click that opens a second line", function()
        local pressed, heard, l, page
        -- five rows, each with its two buttons under it when picked
        local function open(o)
            pressed, heard = {}, {}
            o = o or {}
            o.rows = o.rows or rowsOf(5)
            o.detail = function(row)
                local line = AceGUI:Create("HekiliKitRow")
                for _, name in ipairs({ "Delete", "Move Up" }) do
                    local b = AceGUI:Create("HekiliKitButton")
                    b:SetText(name)
                    b:SetCallback("OnClick", function()
                        pressed[#pressed + 1] = name .. " " .. row.key
                    end)
                    line:AddChild(b)
                end
                return line
            end
            local onSelect = o.onSelect
            o.onSelect = function(key)
                heard[#heard + 1] = "select " .. key
                if onSelect then
                    onSelect(key)
                end
            end
            o.onActivate = function(key)
                heard[#heard + 1] = "activate " .. key
            end
            l, page = make(o, 400)
        end
        -- a click at (x, y) of the list, on what the client has there; `last` the frame the click before it hit
        local function press(x, y, last)
            for _, f in ipairs(C.H.frames) do
                if rawget(f, "__stub") == "Button" and rawget(f, "__mouse") == nil then
                    f:EnableMouse(true) -- as the client makes a Button
                end
            end
            local r = W.rect(l.frame)
            local f = input.Topmost(input.Under(C.H.frames, W.solved, r.left + x, r.top + y))
            if f and f == last and f:GetScript("OnDoubleClick") then
                input.Fire(f, "OnDoubleClick", "LeftButton")
            elseif f then
                input.Click(f)
            end
            return f
        end

        it("brings the row into view with its second line", function()
            open({ height = 120 })
            press(20, 110)
            local r = rel(frameOf(l, "k5"), l)
            assert.is_true(r[4] > 2 * T.size.row - 4)
            assert.are.equal(120, r[2] + r[4])
            local d = rel(l.details.k5.frame, l)
            assert.is_true(d[2] >= r[2] + T.size.row and d[2] + d[4] <= 120)
        end)

        it("moves a row at the top edge no further: its group's name stays out", function()
            local rows = rowsOf(9)
            table.insert(rows, 1, { header = true, text = "Group" })
            open({ rows = rows, height = 120 })
            l.bar:SetValue(T.size.row)
            press(20, 5)
            assert.are.equal("k1", l.selected)
            assert.are.equal(0, rel(frameOf(l, "k1"), l)[2])
        end)

        it(
            "is no press on what comes up under the pointer: the second click of a double click opens the row",
            function()
                local h = T.size.row
                for _, height in ipairs({ false, 120 }) do
                    open({ height = height or nil, selected = "k2" })
                    local second = rel(frameOf(l, "k2"), l)[4] - h
                    for y = 1, h - 1, 5 do
                        for x = 5, 375, 10 do
                            l:SetSelected("k2")
                            l.bar:SetValue(1e9)
                            heard = {}
                            local at = rel(frameOf(l, "k5"), l)[2] + y
                            press(x, at, press(x, at))
                            assert.are.same({ {}, { "select k5", "activate k5" } }, { pressed, heard }, x .. " " .. y)
                        end
                    end
                    assert.is_true(second > 20)
                    AceGUI:Release(page)
                end
            end
        )

        -- where the first button of `key`'s second line is
        local function button(key)
            local r = rel(l.details[key].children[1].frame, l)
            return r[1] + 4, r[2] + r[4] / 2
        end

        it("covers the new line for 0.4 s; the caller's own pick covers nothing", function()
            open()
            press(20, 5)
            W.tick(0.2)
            press(button("k1"))
            press(button("k1"))
            assert.are.same({ {}, { "select k1", "activate k1" } }, { pressed, heard }) -- a third click opens nothing more
            W.tick(0.21)
            press(button("k1"))
            assert.are.same({ "Delete k1" }, pressed)
            l:SetSelected("k3")
            press(button("k3"))
            assert.are.same({ "Delete k1", "Delete k3" }, pressed)
        end)

        it("the cover goes with new rows, another pick, and the list", function()
            open()
            press(20, 5)
            l:SetRows(rowsOf(5))
            press(button("k1"))
            assert.are.same({ "Delete k1" }, pressed)
            press(20, rel(frameOf(l, "k2"), l)[2] + 5)
            l:SetSelected("k3")
            press(button("k3"))
            assert.are.same({ "Delete k1", "Delete k3" }, pressed)
            press(20, 5)
            assert.is_true(l.cover:IsShown())
            AceGUI:Release(page)
            assert.is_false(l.cover:IsShown())
        end)

        it(
            "a caller that gives new rows for the pick has the new line covered; a list gone off opens nothing",
            function()
                open({
                    onSelect = function()
                        l:SetRows(rowsOf(5))
                    end,
                })
                press(20, 5)
                press(button("k1"))
                assert.are.same({ {}, { "select k1", "activate k1" } }, { pressed, heard })
                press(20, rel(frameOf(l, "k2"), l)[2] + 5)
                l:SetDisabled(true, "Off.")
                press(button("k2"))
                assert.are.same({ {}, { "select k1", "activate k1", "select k2" } }, { pressed, heard })
            end
        )
    end)

    it("a list from the pool starts at its top, wherever the last user had scrolled to", function()
        local l, page = make({ rows = rowsOf(1000), height = 200 })
        l.bar:SetValue(5000) -- the player drags the thumb
        assert.are.equal(5000, l.scroll)
        AceGUI:Release(page)
        local again = make({ rows = rowsOf(30), height = 200 })
        assert.are.equal(l, again)
        assert.are.same({ 0, "k1" }, { again.scroll, drawn(again)[1].row.key })
        local n = tonumber(l.bar:GetName():match("^HekiliKitList(%d+)ScrollBar$")) -- its template names its arrows after it
        assert.are.equal(AceGUI:GetWidgetCount("HekiliKitList"), n)
    end)

    -- (review 7) each region of the rows as the player sees it: hidden and never made are the same
    it("given plain rows, a full list draws what a fresh one does, before and after the pool", function()
        for name, field in pairs({
            SetTexture = "file",
            SetJustifyH = "justify",
            SetAlpha = "alpha",
            SetDesaturated = "grey",
        }) do
            local own = W.methods[name]
            W.set(name, function(self, v)
                rawset(self, field, v)
                return own and own(self, v)
            end)
        end
        local r, name = contract.resolver(C.H.Hekili), nil
        K.UseResolver(r)
        r:RegisterToken("late", function()
            return name
        end, function() end)
        local function look(l)
            local out = {}
            for i, f in ipairs(drawn(l)) do
                local parts = {}
                for _, k in ipairs({ "bg", "hover", "rule", "icon", "mark", "sub", "grip", "lower", "shade" }) do
                    parts[k] = f[k]
                end
                for k, fs in ipairs(f.cells) do
                    parts["cell " .. k] = fs
                end
                out[i] = { frame = rel(f, l) }
                for k, region in pairs(parts) do
                    if region:IsShown() then
                        local seen =
                            { rect = rel(region, l), text = region.GetText and region:GetText(), ink = inked(region) }
                        for _, field in ipairs({ "file", "justify", "alpha", "grey" }) do
                            seen[field] = rawget(region, field)
                        end
                        seen.fill = k == "bg" and W.PF.ColorTexture(region) or nil
                        out[i][k] = seen
                    end
                end
            end
            return out
        end
        local function control()
            local c = AceGUI:Create("HekiliKitInput")
            c:SetBare(true)
            return c
        end
        local function full()
            local rows = {}
            for i = 1, 4 do
                rows[i] = {
                    key = i,
                    text = "{late:1}",
                    icon = i,
                    marker = "error",
                    cells = { b = "b", c = "c", d = control() },
                }
            end
            rows[4].marker = "off"
            rows[5] = { header = true, text = "Group", sub = "more" }
            return {
                rows = rows,
                columns = {
                    { key = "text", width = "fill" },
                    { key = "b", width = 40, align = "center" },
                    { key = "c", width = 40, align = "end" },
                    { key = "d", width = 60 },
                    { key = "e", width = 20 },
                },
                handle = true,
                selected = 1,
                detail = control,
                children = function(row)
                    return row.key == 1 and { { key = "kid", text = "Kid", cells = { b = "b", c = "c", e = "e" } } }
                        or nil
                end,
            }
        end
        local function plain()
            local rows = {}
            for i = 1, 6 do
                rows[i] = { key = i, text = "{late:1}", marker = "warning", cells = { b = "b", c = "c", d = "d" } }
            end
            return {
                rows = rows,
                columns = {
                    { key = "text", width = "fill" },
                    { key = "b", width = 40 },
                    { key = "c", width = 40 },
                    { key = "d", width = 40 },
                },
            }
        end
        local l, page = make(full())
        assert.is_true(drawn(l)[1].lower:IsShown() and drawn(l)[2].rule:IsShown())
        l:SetOptions(plain())
        assert.are.same(look((make(plain()))), look(l))
        l:SetOptions(full())
        AceGUI:Release(page)
        name = "Arrived"
        local again = make(plain())
        assert.are.equal(l, again)
        local want = look((make(plain())))
        assert.are.equal("Arrived", want[1]["cell 1"].text)
        assert.are.same(want, look(again))
    end)

    describe("the icon grid", function()
        local CELL = 40
        local GAP
        before_each(function()
            GAP = K.Space("m")
        end)
        local function icons(n)
            local rows = {}
            for i = 1, n do
                rows[i] = { key = i, icon = 1000 + i, text = "Icon " .. i }
            end
            return rows
        end
        local function grid(o, width)
            o.layout, o.cellSize = "grid", CELL
            local l, page = make(o, width)
            return l, page
        end

        it("puts squares left to right, as many as fit, a group's name on a line of its own", function()
            W.set("SetTexture", function(self, file)
                rawset(self, "file", file)
            end)
            local rows = icons(7)
            table.insert(rows, 6, { header = true, text = "More" })
            local l = grid({ rows = rows }, 4 * CELL + 3 * GAP + 10)
            local step, h = CELL + GAP, T.size.row
            local want = {
                { 0, 0 },
                { step, 0 },
                { 2 * step, 0 },
                { 3 * step, 0 },
                { 0, step },
                { 0, 2 * step },
                { 0, 2 * step + h },
                { step, 2 * step + h },
            }
            for i, f in ipairs(drawn(l)) do
                local r = rel(f, l)
                assert.are.same(want[i], { r[1], r[2] }, i)
                if not f.row.header then
                    assert.are.same({ CELL, CELL }, { r[3], r[4] })
                    assert.are.equal("", texts(f)) -- the picture alone; its name is the tooltip
                    assert.are.equal(f.row.icon, rawget(f.icon, "file"))
                end
            end
            assert.are.equal("More", texts(drawn(l)[6]))
            assert.are.equal(2 * step + h + CELL, W.rect(l.frame).height)
            input.Fire(drawn(l)[2], "OnEnter")
            assert.are.same({ "Icon 2" }, W.tooltip().lines)
        end)

        it("builds only the squares in view of 27,000; the picked one has an edge in the picked colour", function()
            local picked = {}
            local l = grid({
                rows = icons(27000),
                height = 300,
                onSelect = function(key)
                    picked[#picked + 1] = key
                end,
            }, 460)
            local asked, rows = 0, icons(27000)
            grid({
                rows = {
                    count = 27000,
                    at = function(i)
                        asked = asked + 1
                        return rows[i]
                    end,
                },
                height = 300,
            }, 460)
            assert.is_true(asked < 200, asked .. " rows asked for")
            local cols = 9 -- 440 beside the bar
            assert.is_true(#l.frames <= cols * 8, #l.frames .. " squares")
            input.Fire(l.bar, "OnValueChanged", 1e9)
            local f = frameOf(l, 27000)
            assert.are.equal(300, rel(f, l)[2] + CELL)
            assert.is_true(#l.frames <= cols * 9, #l.frames .. " squares")
            f:GetScript("OnClick")(f)
            assert.are.same({ 27000 }, picked)
            local c = K.Color(T.look.picked.ink)
            assert.are.same({ c[1], c[2], c[3], 1 }, W.PF.ColorTexture(f.bg))
            assert.is_true(f.bg:IsShown())
            assert.is_true(rel(f.icon, l)[1] > rel(f, l)[1])
        end)

        it("Step goes one line down or up in the same column, past groups and off squares", function()
            local rows = icons(10) -- 4 a line: 1-4, 5-6, then the group: 7-10
            table.insert(rows, 7, { header = true, text = "More" })
            rows[9].disabled = true -- icon 8
            local l = grid({ rows = rows, selected = 3 }, 4 * CELL + 3 * GAP)
            assert.are.equal(6, l:Step(1)) -- a short line: its last
            l:SetSelected(2)
            assert.are.equal(6, l:Step(1))
            assert.are.equal(7, l:Step(1)) -- under 6 is an off one: the nearest before it
            assert.are.equal(7, l:Step(1)) -- the last line
            assert.are.equal(5, l:Step(-1))
            assert.are.equal(1, l:Step(-1))
            assert.are.equal(1, l:Step(-1))
            l:SetSelected(nil)
            assert.are.equal(1, l:Step(1))
        end)

        it("resized by a pixel at a time it keeps whole squares on whole pixels, one reflow per column", function()
            local l, page = grid({ rows = icons(30) }, 300)
            for _, px in ipairs(PX) do
                pixel(px)
                local before
                for w = 300, 230, -1 do
                    page:SetWidth(w)
                    local f, perLine = drawn(l), 0
                    for _, x in ipairs(f) do
                        local r = rel(x, l)
                        assert.is_true(r[1] + r[3] <= W.rect(l.frame).width + 1e-6)
                        assert.is_true(math.abs(r[1] / px - math.floor(r[1] / px + 0.5)) < 1e-6)
                        perLine = perLine + (r[2] < 1 and 1 or 0)
                    end
                    assert.is_true(not before or perLine == before or perLine == before - 1)
                    before = perLine
                end
            end
        end)

        it("an unknown layout or a grid without a cell size raises", function()
            local l = make({ rows = {} })
            assert.has_error(function()
                l:SetOptions({ rows = {}, layout = "table" })
            end)
            assert.has_error(function()
                l:SetOptions({ rows = {}, layout = "grid" })
            end)
        end)
    end)

    describe("the caller's controls", function()
        local CTL = {
            { key = "text", width = "fill" },
            { key = "op", width = 90 },
            { key = "del", width = 40, align = "end" },
        }
        local function choice()
            local f = AceGUI:Create("HekiliKitChoice")
            f:SetList({ a = "A", b = "B" }, { "a", "b" })
            f:SetBare(true)
            return f
        end
        local function icon(o)
            local f = AceGUI:Create("HekiliKitIcon")
            o = o or {}
            o.size = o.size or 16
            f:SetOptions(o)
            return f
        end
        local function ctl(key, indent)
            return { key = key, text = "Row " .. key, indent = indent, cells = { op = choice(), del = icon() } }
        end
        local function live(name)
            return K.live[name] or 0
        end
        local function button(text)
            local b = AceGUI:Create("HekiliKitButton")
            b:SetText(text)
            return b
        end

        it("sit on the columns, in the middle of a row as high as they need", function()
            local l = make({ rows = { ctl("a"), ctl("b", 2), { key = "c", text = "Plain" } }, columns = CTL }, 400)
            local pad, xs = K.Space("s"), K.Space("xs")
            local c = K.Columns({ "fill", 90, 40 }, 400 - 2 * pad, K.Space("m"), {}, 1)
            local top = 0
            for i, key in ipairs({ "a", "b" }) do
                local f = frameOf(l, key)
                local op, del = f.row.cells.op, f.row.cells.del
                local h = op:CachedMeasure(c[2].w) + 2 * xs
                assert.is_true(h > T.size.row)
                assert.are.same({ pad + c[2].x, top + xs, c[2].w, h - 2 * xs }, rel(op.frame, l), i)
                assert.are.same({ pad + c[3].x + 40 - 16, top + (h - 16) / 2, 16, 16 }, rel(del.frame, l)) -- its own size, at the end
                assert.are.equal(h, rel(f, l)[4])
                assert.are.equal(f, op.frame:GetParent())
                top = top + h
            end
            assert.are.equal(top + T.size.row, W.rect(l.frame).height)
        end)

        it("a control in the new rows too is kept, with its row; one no longer there is released", function()
            local rows = { ctl("a"), ctl("b"), ctl("c") }
            local l = make({ rows = rows, columns = CTL })
            local mine = rows[3].cells.op
            assert.are.equal(3, live("HekiliKitChoice"))
            l:SetRows({ rows[3], rows[1] })
            assert.are.equal(2, live("HekiliKitChoice"))
            assert.are.equal(mine, drawn(l)[1].row.cells.op)
            assert.are.equal(0 + K.Space("xs"), rel(mine.frame, l)[2])
            assert.are.equal(drawn(l)[1], mine.frame:GetParent())
            AceGUI:Release(l.parent)
            assert.are.same({ 0, 0 }, { live("HekiliKitChoice"), live("HekiliKitIcon") })
        end)

        it("what it cannot draw raises in the caller's call, and the list stays as it was", function()
            local l = make({ rows = { ctl("a") }, columns = CTL })
            local gone = l:GetRow("a").cells
            local function raises(want, row, o)
                local ok, err
                if o then
                    local other = make({})
                    ok, err = pcall(other.SetOptions, other, o)
                else
                    ok, err = pcall(l.SetRows, l, row)
                end
                assert.is_false(ok, want)
                assert.is_truthy(tostring(err):find(want, 1, true), tostring(err))
                assert.are.equal("Row a", all(l))
            end
            raises("no column", { { key = "b", text = "B", cells = { oq = icon() } } })
            raises("header", { { header = true, text = "B", cells = { op = icon() } } })
            raises("no column", { { key = "b", text = "B", span = { text = 2 }, cells = { op = icon() } } })
            raises("no column", nil, {
                layout = "grid",
                cellSize = 30,
                rows = { { key = "b", icon = 1, cells = { text = icon() } } },
            })
            raises("an array", nil, {
                columns = CTL,
                rows = {
                    count = 1,
                    at = function()
                        return { key = "b", text = "B", cells = { op = icon() } }
                    end,
                },
            })
            raises("key", { { key = "b", text = "B" }, { key = "c", text = "C" }, { key = "b", text = "B" } })
            raises("key", nil, {
                rows = { { key = "b", text = "B" } },
                children = function()
                    return { { key = "b", text = "B" } }
                end,
            })
            local late = make({
                columns = CTL,
                height = 100,
                rows = {
                    count = 40,
                    at = function(i)
                        return { key = i, text = "B", cells = i == 40 and { op = icon() } or nil }
                    end,
                },
            })
            local ok, err = pcall(late.bar.SetValue, late.bar, 1e9) -- a source's later row: when it comes into view
            assert.is_false(ok)
            assert.is_truthy(tostring(err):find("an array", 1, true), tostring(err))
            l:SetRows({ { key = "x", text = "Row a" } }) -- its controls are not in it: released
            raises("released", { { key = "a", text = "Row a", cells = gone } })
            local taken = icon()
            make({ rows = { { key = "a", text = "A", cells = { del = taken } } }, columns = CTL })
            raises("released", { { key = "a", text = "Row a", cells = { del = taken } } }) -- another list has it
        end)

        it("options it cannot take change nothing: columns, look, callbacks, pick, rows", function()
            local log = {}
            local o = {
                rows = { ctl("a"), ctl("b") },
                columns = CTL,
                selected = "b",
                height = 200,
                onSelect = function(key)
                    log[#log + 1] = key
                end,
            }
            local l, page = make(o)
            local function look()
                local out = { l.selected, W.rect(l.frame).height, all(l) }
                for _, f in ipairs(drawn(l)) do
                    out[#out + 1] = rel(f, l)
                    out[#out + 1] = rel(f.row.cells.op.frame, l)
                    out[#out + 1] = f.bg:IsShown()
                end
                return out
            end
            local was = look()
            for i, bad in ipairs({
                { rows = { { key = "x", text = "X" }, { key = "x", text = "Y" } } },
                { rows = {}, columns = { { key = "n" }, { key = "n" } } },
                { rows = {}, layout = "table" },
                { rows = { { key = "x", icon = 1, cells = { op = icon() } } } },
                { rows = { count = 0, at = print }, detail = print },
                { rows = { count = 0, at = print }, children = print },
                {
                    rows = { { key = "x", text = "X" } },
                    children = function()
                        error("the caller's own")
                    end,
                },
            }) do
                bad.selected, bad.handle, bad.height, bad.empty = "x", true, 90, "Nothing"
                bad.layout = bad.layout or i % 2 == 1 and "grid" or nil
                bad.cellSize, bad.detailMode = 30, "always"
                bad.onSelect = function()
                    log[#log + 1] = "bad"
                end
                assert.is_false(pcall(l.SetOptions, l, bad), i)
                page:SetWidth(390)
                page:SetWidth(400)
                assert.are.same(was, look(), i)
                assert.is_false(l.always, i)
            end
            input.Fire(frameOf(l, "a"), "OnClick", "LeftButton")
            assert.are.same({ "a" }, log)
            l:SetRows({ ctl("a") }) -- asks nobody for children or a second line
            assert.are.equal("Row a", all(l))
        end)

        it("a control twice in one call raises; so does one it cannot have back for a second line", function()
            local l = make({ rows = { ctl("a") }, columns = CTL })
            local one = icon()
            local function twice(rows)
                local ok, err = pcall(l.SetRows, l, rows)
                assert.is_false(ok)
                assert.is_truthy(tostring(err):find("twice", 1, true), tostring(err))
                assert.are.equal("Row a", all(l))
            end
            twice({ { key = "x", cells = { op = one, del = one } } })
            twice({ { key = "x", cells = { op = one } }, { key = "y", cells = { op = one } } })

            for _, mode in ipairs({ "picked", "always", "gone" }) do
                local kept, other = button("Kept"), make({ rows = {} })
                if mode == "gone" then
                    AceGUI:Release(kept)
                end
                local ok, err = pcall(function()
                    other:SetOptions({
                        rows = rowsOf(3),
                        detailMode = mode,
                        detail = function()
                            return kept
                        end,
                    })
                    other:SetSelected("k1")
                    other:SetSelected("k2")
                end)
                assert.is_false(ok, mode)
                assert.is_truthy(tostring(err):find("detail", 1, true), tostring(err))
                -- it goes on: the other rows are there, and a control of their own is taken
                other:SetOptions({
                    rows = rowsOf(3),
                    selected = "k3",
                    detail = function()
                        return button("Own")
                    end,
                })
                assert.are.equal("Row 1, Row 2, Row 3", all(other))
                assert.are.equal(1, live("HekiliKitButton"))
                AceGUI:Release(other.parent)
                assert.are.equal(0, live("HekiliKitButton"))
            end
        end)

        it("a raise in detail reaches the caller, and the list has its new rows whole", function()
            local bad = "k2"
            local function detail(row)
                if row.key == bad then
                    error("the caller's own")
                end
                return button("Line")
            end
            local l = make({ rows = rowsOf(2), height = 60, detail = detail })
            local function raises(fn, ...)
                local ok, err = pcall(fn, l, ...)
                assert.is_false(ok)
                assert.is_truthy(tostring(err):find("the caller's own", 1, true), tostring(err))
            end
            raises(l.SetSelected, "k2")
            assert.are.equal("k2", l.selected)
            raises(l.SetRows, rowsOf(10))
            assert.are.equal("Row 1, Row 2, Row 3", all(l)) -- those in view
            assert.are.equal(10, l.count)
            input.Fire(l.view, "OnMouseWheel", -1)
            input.Click(frameOf(l, "k4"))
            assert.are.equal("k4", l.selected)
            raises(l.SetOptions, { rows = rowsOf(3), selected = "k2", detail = detail })
            assert.are.equal("Row 1, Row 2, Row 3", all(l))
        end)

        it("a raise gives back the controls the children just made, and those alone", function()
            local l = make({ rows = { ctl("a") }, columns = CTL })
            local mine = ctl("b")
            for _, how in ipairs({ "key", "raise", "twice" }) do
                local ok = pcall(l.SetOptions, l, {
                    rows = { mine, ctl("c") },
                    columns = CTL,
                    children = function(row)
                        if row ~= mine and how == "raise" then
                            error("the caller's own")
                        end
                        local c = ctl(how == "key" and "same" or "child of " .. row.key)
                        if how == "twice" then
                            AceGUI:Release(c.cells.del)
                            c.cells.del = c.cells.op
                        end
                        return { c }
                    end,
                })
                assert.is_false(ok, how)
            end
            assert.is_nil(AceGUI.objPools["HekiliKitChoice"][mine.cells.op])
            -- children the caller keeps from call to call are in the list still
            local kept = ctl("kept")
            local two = make({
                rows = { ctl("p") },
                columns = CTL,
                children = function()
                    return { kept }
                end,
            })
            assert.is_false(pcall(two.SetRows, two, { ctl("p"), ctl("p") }))
            assert.is_nil(AceGUI.objPools["HekiliKitChoice"][kept.cells.op])
            AceGUI:Release(two.parent)
            AceGUI:Release(l.parent)
            assert.are.same({ 6, 6 }, { live("HekiliKitChoice"), live("HekiliKitIcon") }) -- the rows' own: 4 and 2
        end)

        it("a cell covers one column at least: a span of 0 is 1", function()
            local l = make({
                rows = {
                    { key = "a", text = "A", span = { text = 0, op = -1 }, cells = { op = ">", del = "x" } },
                    { key = "b", text = "B", span = { text = 0 }, cells = { op = choice() } },
                },
                columns = CTL,
            })
            assert.are.equal("A | > | x, B", all(l))
        end)

        -- a text whose word "up" (3 to 4) is a link, and what its caller hears
        describe("a linked word in a row", function()
            local log, up
            before_each(function()
                log, up = {}, setmetatable({}, { __mode = "k" })
                W.set("SetHyperlinkPropagateToParent", function(f, on)
                    up[f] = on
                end)
            end)

            local function linked(key)
                local t = AceGUI:Create("HekiliKitText")
                t:SetOptions({
                    text = "a up",
                    spans = { { from = 3, to = 4, kind = "name", key = key } },
                    colors = { name = "link" },
                    tip = function(k)
                        return { title = "About " .. k }
                    end,
                    onOpen = function(k)
                        log[#log + 1] = k
                    end,
                })
                return t
            end
            local function linkRow(key)
                return { key = key, tip = "Row " .. key, cells = { text = linked(key), op = choice() } }
            end
            local function said()
                local l = W.tooltip().shown and W.tooltip().lines[1]
                return l and (type(l) == "table" and (l.text or l[1]) or l) or nil
            end
            -- a click on link `i` of `fs` as the client tells row `f` of it: the button down, then the row's click and the
            -- link's, whichever comes first
            local function click(f, fs, linkFirst, alone)
                local l = W.links(fs)[1]
                input.Fire(f, "OnMouseDown", "LeftButton")
                local function link()
                    local fn = f:GetScript("OnHyperlinkClick")
                    fn(f, l.link, l.text, "LeftButton", fs, l.x, l.y, l.width, l.height)
                end
                if linkFirst then
                    link()
                end
                if not alone then
                    input.Fire(f, "OnClick", "LeftButton")
                end
                if not linkFirst then
                    link()
                end
            end

            -- (KIT-JOIN M1) Blizzard's own Button with links forwards their click to itself: the row may get none of its own
            it(
                "a click on a name picks its row, once, then opens it, though the client tells of the link alone",
                function()
                    local l
                    l = make({
                        rows = { linkRow("a"), linkRow("b") },
                        columns = CTL,
                        onSelect = function(key)
                            log[#log + 1] = "pick " .. key
                            l:SetRows({ linkRow("b"), linkRow("c") }) -- another row stands on that frame now
                        end,
                    })
                    local f = frameOf(l, "b")
                    local fs = f.row.cells.text.fs
                    W.hyperlink("Enter", fs, 1)
                    click(f, fs, true, true)
                    assert.are.same({ "pick b", "b" }, log)
                    assert.are.equal("b", l.selected)
                    -- the link first, then the row's own click, on the row that stands there now: no second pick
                    l:SetRows({ linkRow("a"), linkRow("b") })
                    l:SetSelected(nil)
                    log = {}
                    f = frameOf(l, "b")
                    fs = f.row.cells.text.fs
                    W.hyperlink("Enter", fs, 1)
                    click(f, fs, true)
                    assert.are.same({ "pick b", "b" }, log)
                    assert.are.equal("b", l.selected)
                    -- the same press told of as a double click: the row it just picked is not activated
                    log = {}
                    l = make({
                        rows = { linkRow("a"), linkRow("b") },
                        columns = CTL,
                        onActivate = function(key)
                            log[#log + 1] = "activate " .. key
                        end,
                    })
                    f = frameOf(l, "b")
                    fs = f.row.cells.text.fs
                    W.hyperlink("Enter", fs, 1)
                    click(f, fs, true, true)
                    input.Fire(f, "OnDoubleClick", "LeftButton")
                    assert.are.same({ "b", { "b" } }, { l.selected, log })
                    -- a name with a tooltip alone picks its row too, and opens nothing
                    log = {}
                    local t = AceGUI:Create("HekiliKitText")
                    t:SetOptions({ text = "up", spans = { { from = 1, to = 2, key = "t" } }, tip = function() end })
                    l = make({ rows = { { key = "x", cells = { text = t } } }, columns = CTL })
                    f = frameOf(l, "x")
                    W.hyperlink("Enter", t.fs, 1)
                    click(f, t.fs, true, true)
                    assert.are.same({ "x", {} }, { l.selected, log })
                end
            )

            it("a click told of after its row was taken away does nothing", function()
                local l
                local t = AceGUI:Create("HekiliKitText")
                t:SetOptions({
                    text = "up",
                    spans = { { from = 1, to = 2, key = "t" } },
                    onOpen = function()
                        l:SetRows({})
                    end,
                })
                l = make({ rows = { { key = "x", cells = { text = t } } }, columns = CTL })
                local f = frameOf(l, "x")
                W.hyperlink("Enter", t.fs, 1)
                click(f, t.fs, true)
                input.Fire(f, "OnMouseDown", "LeftButton")
                input.Fire(f, "OnClick", "LeftButton")
                input.Fire(f, "OnDoubleClick", "LeftButton")
                assert.are.equal(0, #l.rows)
            end)

            it("a name in a second line answers through the row; scripts are not set again at each pick", function()
                local t
                local l = make({
                    rows = { linkRow("a"), { key = "b", text = "B" } },
                    columns = CTL,
                    selected = "b",
                    detail = function(row)
                        t = linked("line of " .. row.key)
                        return t
                    end,
                })
                local f = frameOf(l, "b")
                assert.is_falsy(t.frame:IsMouseEnabled())
                assert.is_true(f:GetHyperlinksEnabled())
                W.hyperlink("Enter", t.fs, 1)
                click(f, t.fs, true)
                assert.are.same({ "line of b" }, log)
                local set, first = 0, frameOf(l, "a").row.cells.text.frame
                W.set("SetScript", function(o)
                    set = set + (o == first and 1 or 0)
                end)
                l:SetSelected("a")
                l:SetSelected("b")
                assert.are.equal(0, set)
            end)

            it("the row keeps its mouse and hears the link, from a container in the cell too", function()
                local b = button("Go")
                local inner, holder = linked("in"), AceGUI:Create("HekiliKitRow")
                holder:AddChild(inner)
                local plain = AceGUI:Create("HekiliKitText")
                plain:SetText("plain")
                local l = make({
                    rows = {
                        linkRow("a"),
                        { key = "b", cells = { text = holder, op = b } },
                        { key = "c", cells = { text = plain } },
                    },
                    columns = CTL,
                })
                local t = frameOf(l, "a").row.cells.text
                for _, f in ipairs({ t.frame, inner.frame }) do
                    assert.is_falsy(f:IsMouseEnabled())
                    assert.is_false(f:GetHyperlinksEnabled())
                    assert.is_true(up[f])
                end
                assert.is_true(up[holder.frame])
                assert.is_true(frameOf(l, "a"):GetHyperlinksEnabled())
                assert.is_nil(up[plain.frame])
                assert.is_true(b.button.frame:IsMouseEnabled())
                W.hyperlink("Enter", inner.fs, 1)
                assert.are.equal("About in", said())
                -- on its own again it answers itself
                AceGUI:Release(l.parent)
                local page = AceGUI:Create("HekiliKitPage")
                local again = linked("z")
                page:AddChild(again)
                page:SetWidth(200)
                assert.is_true(again.frame:IsMouseEnabled())
                assert.is_true(again.frame:GetHyperlinksEnabled())
                assert.is_false(up[again.frame])
            end)

            it("the row's own tooltip comes back when the link is left, not when the row is", function()
                local l = make({ rows = { linkRow("a") }, columns = CTL })
                local f = frameOf(l, "a")
                local fs = f.row.cells.text.fs
                input.Fire(f, "OnEnter")
                assert.are.equal("Row a", said())
                W.hyperlink("Enter", fs, 1)
                assert.are.equal("About a", said())
                assert.are_not.equal(f, W.tooltip().owner)
                W.hyperlink("Leave", fs, 1)
                assert.are.same({ "Row a", f }, { said(), W.tooltip().owner })
                for _, order in ipairs({ { "row", "link" }, { "link", "row" } }) do
                    W.hyperlink("Enter", fs, 1)
                    for _, what in ipairs(order) do
                        if what == "link" then
                            W.hyperlink("Leave", fs, 1)
                        else
                            input.Fire(f, "OnLeave")
                        end
                    end
                    assert.is_nil(said(), order[1])
                    input.Fire(f, "OnEnter")
                end
            end)

            it("a double click that picks and makes the rows anew opens the word too", function()
                local l
                l = make({
                    rows = { linkRow("a"), linkRow("b") },
                    columns = CTL,
                    onSelect = function()
                        l:SetRows({ linkRow("a"), linkRow("b") })
                    end,
                })
                local f = frameOf(l, "b")
                local fs = f.row.cells.text.fs
                local link = W.links(fs)[1]
                W.hyperlink("Enter", fs, 1)
                input.Fire(f, "OnMouseDown", "LeftButton")
                input.Fire(f, "OnDoubleClick", "LeftButton")
                f:GetScript("OnHyperlinkClick")(f, link.link, link.text, "LeftButton", fs)
                assert.are.same({ "b" }, log)
            end)

            it("a press that slid on to another word opens that one, if the client calls it a click", function()
                local a, b = linked("a"), linked("b")
                local l = make({ rows = { { key = "r", cells = { text = a, op = b } } }, columns = CTL })
                W.hyperlink("Enter", a.fs, 1)
                input.Fire(frameOf(l, "r"), "OnMouseDown", "LeftButton")
                W.hyperlink("Leave", a.fs, 1)
                W.hyperlink("Enter", b.fs, 1)
                W.hyperlink("Click", b.fs, 1)
                assert.are.same({ "b" }, log)
            end)

            it("new rows let the link's tooltip go", function()
                local l = make({ rows = { linkRow("a") }, columns = CTL })
                local f = frameOf(l, "a")
                local rows = { f.row }
                W.hyperlink("Enter", f.row.cells.text.fs, 1)
                l:SetRows(rows)
                assert.is_nil(said())
            end)

            for _, linkFirst in ipairs({ false, true }) do
                it(
                    "a click opens its topic once, though the pick makes the rows anew; link first: "
                        .. tostring(linkFirst),
                    function()
                        local l
                        l = make({
                            rows = { linkRow("a"), linkRow("b") },
                            columns = CTL,
                            onSelect = function(key)
                                log[#log + 1] = "pick " .. key
                                l:SetRows({ linkRow("c"), linkRow("b") }) -- the text clicked on is given back
                            end,
                        })
                        local f = frameOf(l, "b")
                        local fs = f.row.cells.text.fs
                        W.hyperlink("Enter", fs, 1)
                        click(f, fs, linkFirst)
                        assert.are.same({ "pick b", "b" }, log)
                        assert.are.equal("b", l.selected)
                        -- the same word again: picked already, so it only opens
                        log = {}
                        f = frameOf(l, "b")
                        fs = f.row.cells.text.fs
                        W.hyperlink("Enter", fs, 1)
                        click(f, fs, linkFirst)
                        click(f, fs, linkFirst)
                        assert.are.same({ "b", "b" }, log)
                    end
                )
            end

            it(
                "the row's click opens it should the client tell of no link; a press that slid off opens nothing",
                function()
                    local l = make({ rows = { linkRow("a"), linkRow("b") }, columns = CTL })
                    local f = frameOf(l, "b")
                    local fs = f.row.cells.text.fs
                    W.hyperlink("Enter", fs, 1)
                    input.Fire(f, "OnMouseDown", "LeftButton")
                    input.Fire(f, "OnClick", "LeftButton")
                    assert.are.same({ "b" }, log)
                    W.hyperlink("Enter", fs, 1) -- the word made anew under the pointer, then the link's word of the same click
                    W.hyperlink("Click", fs, 1)
                    assert.are.same({ "b" }, log)
                    W.hyperlink("Enter", fs, 1)
                    input.Fire(f, "OnMouseDown", "LeftButton")
                    W.hyperlink("Leave", fs, 1)
                    input.Fire(f, "OnClick", "LeftButton")
                    input.Fire(f, "OnMouseDown", "LeftButton") -- beside the word
                    input.Fire(f, "OnClick", "LeftButton")
                    assert.are.same({ "b" }, log)
                end
            )
        end)

        it("a row's own button may take its row away while it is pressed", function()
            local l, rows
            local function without(key)
                local out = {}
                for _, r in ipairs(rows) do
                    out[#out + 1] = r.key ~= key and r or nil
                end
                rows = out
                l:SetRows(rows)
            end
            rows = { ctl("a"), ctl("b"), ctl("c") }
            for _, r in ipairs(rows) do
                r.cells.del:SetCallback("OnClick", function()
                    without(r.key)
                end)
            end
            l = make({ rows = rows, columns = CTL, selected = "b" })
            input.Click(rows[1].cells.del.frame)
            assert.are.same({ "Row b, Row c", "b" }, { all(l), l.selected }) -- a press on a control picks no row
            input.Click(rows[1].cells.del.frame)
            assert.are.same({ "Row c", nil }, { all(l), l.selected })
        end)

        it("scroll with their rows, and every row stays built", function()
            local rows = {}
            for i = 1, 20 do
                rows[i] = ctl("k" .. i)
            end
            local l = make({ rows = rows, columns = CTL, height = 100 })
            assert.are.equal(20, #drawn(l))
            local was = rel(rows[2].cells.op.frame, l)[2]
            input.Fire(l.bar, "OnValueChanged", 30)
            assert.are.equal(was - 30, rel(rows[2].cells.op.frame, l)[2])
            l:SetSelected("k20")
            local r = rel(frameOf(l, "k20"), l)
            assert.are.equal(100, r[2] + r[4])
        end)

        it("the handle picks its row, at the row's own indent, with the caller's tooltip", function()
            local l = make({ rows = { ctl("a"), ctl("b", 1) }, columns = CTL, handle = "Select" }, 400)
            local a, b = frameOf(l, "a"), frameOf(l, "b")
            assert.are.equal(T.size.indent, rel(a.grip, l)[3])
            assert.are.equal(T.size.indent, rel(b.grip, l)[1] - rel(a.grip, l)[1])
            assert.is_true(rel(a.cells[2], l)[1] >= rel(a.grip, l)[1] + rel(a.grip, l)[3])
            assert.are.equal(rel(a.row.cells.op.frame, l)[1], rel(b.row.cells.op.frame, l)[1])
            input.Fire(b.grip, "OnEnter")
            assert.are.same({ "Select" }, W.tooltip().lines)
            local ink = K.Color("text")
            assert.are.same({ ink[1], ink[2], ink[3], 1 }, W.PF.ColorTexture(b.grip.dots[1]))
            b.grip:GetScript("OnClick")(b.grip)
            input.Fire(b.grip, "OnLeave")
            assert.are.equal("b", l.selected)
            ink = K.Color(T.look.picked.ink)
            assert.are.same({ ink[1], ink[2], ink[3], 1 }, W.PF.ColorTexture(b.grip.dots[1]))
            l:SetOptions({ rows = rowsOf(2) })
            assert.is_false(drawn(l)[1].grip:IsShown())
        end)

        it("the picked row alone has its second line; the columns stay, the rows under it move", function()
            local asked = {}
            local o = {
                rows = { ctl("a"), ctl("b", 1), ctl("c") },
                columns = CTL,
                detail = function(row)
                    asked[#asked + 1] = row.key
                    return row.key ~= "c" and button("Delete " .. row.key) or nil
                end,
            }
            local l, page = make(o, 400)
            local before = W.rect(l.frame).height
            local x = rel(o.rows[2].cells.op.frame, l)[1]
            assert.are.equal(0, live("HekiliKitButton"))
            l:SetSelected("b")
            assert.are.equal(1, live("HekiliKitButton"))
            local f, d = frameOf(l, "b"), l.details.b
            local r, at = rel(d.frame, l), rel(f, l)
            assert.is_true(r[1] > at[1] + T.size.indent) -- set back
            assert.is_true(r[2] >= rel(o.rows[2].cells.op.frame, l)[2] + rel(o.rows[2].cells.op.frame, l)[4]) -- under the line
            assert.is_true(r[1] + r[3] <= at[1] + at[3] and r[2] + r[4] <= at[2] + at[4])
            assert.are.equal(at[2] + at[4], rel(frameOf(l, "c"), l)[2])
            assert.are.equal(x, rel(o.rows[2].cells.op.frame, l)[1])
            l:SetDisabled(true, "Read-only in combat.") -- or picked again: its controls are left alone
            l:SetSelected("b")
            l:SetDisabled(false)
            assert.are.same({ "b" }, asked)
            local grown = W.rect(l.frame).height - before
            assert.is_true(grown > r[4])
            l:SetSelected("a")
            assert.are.same({ 1, before + grown }, { live("HekiliKitButton"), W.rect(l.frame).height })
            l:SetSelected("c") -- it has none
            assert.are.same({ 0, before }, { live("HekiliKitButton"), W.rect(l.frame).height })
            assert.are.same({ "b", "a", "c" }, asked)
            o.detailMode = "always"
            l:SetOptions(o)
            assert.are.same({ 2, before + 2 * grown }, { live("HekiliKitButton"), W.rect(l.frame).height })
            AceGUI:Release(page)
            assert.are.equal(0, live("HekiliKitButton"))
        end)

        it("a row's children sit under it, one step in, in a darker box; they are rows like any other", function()
            local kids = { { key = "k1", text = "Kid 1" }, { key = "k2", text = "Kid 2" } }
            local on, heard = true, {}
            local rows = { { key = "a", text = "Parent" }, { key = "b", text = "Next" } }
            local l = make({
                rows = rows,
                children = function(row)
                    return row.key == "a" and on and kids or nil
                end,
                onSelect = function(key)
                    heard[#heard + 1] = key
                end,
            })
            assert.are.equal("Parent, Kid 1, Kid 2, Next", all(l))
            local a, k1 = frameOf(l, "a"), frameOf(l, "k1")
            assert.are.equal(T.size.indent, rel(k1, l)[1] - rel(a, l)[1])
            local band = K.Color("band")
            assert.are.same({ band[1], band[2], band[3], 1 }, W.PF.ColorTexture(k1.bg))
            assert.are.same({ true, false }, { k1.rule:IsShown(), a.rule:IsShown() })
            for _ = 1, 4 do
                l:Step(1)
            end
            assert.are.same({ "a", "k1", "k2", "b" }, heard)
            assert.are.equal("Kid 1", l:GetRow("k1").text)
            l:SetSelected("k2")
            on = false
            l:SetRows(rows)
            assert.are.same({ "Parent, Next", nil }, { all(l), l.selected })
            assert.are.equal(2, #rows) -- the caller's array is as it was
        end)

        it("resized by a pixel at a time nothing overlaps, leaves its row or moves by more than the step", function()
            local rows = { ctl("a"), ctl("b", 1), ctl("c", 2) }
            local l, page = make({
                rows = rows,
                columns = CTL,
                handle = true,
                selected = "b",
                detail = function()
                    return button("Move Up")
                end,
            }, 420)
            for _, px in ipairs(PX) do
                pixel(px)
                local last
                for w = 420, 360, -1 do
                    page:SetWidth(w)
                    local now, under = {}, 0
                    for i, r in ipairs(rows) do
                        local f = frameOf(l, r.key)
                        local box = rel(f, l)
                        assert.is_true(math.abs(box[2] - under) < 1e-6)
                        under = box[2] + box[4]
                        local right = 0
                        for _, region in ipairs({ f.grip, f.cells[2], r.cells.op.frame, r.cells.del.frame }) do
                            local a = rel(region, l)
                            assert.is_true(a[1] >= right - 1e-6 and a[2] >= box[2] - 1e-6)
                            right = a[1] + a[3]
                            assert.is_true(right <= box[1] + box[3] + 1e-6 and a[2] + a[4] <= under + 1e-6)
                            now[#now + 1] = a[1]
                        end
                        now[#now + 1] = box[2]
                        assert.are.equal(3 * 5, i == 3 and #now or 15)
                    end
                    for k, v in ipairs(now) do
                        assert.is_true(not last or math.abs(v - last[k]) <= 1 + px + 1e-6)
                    end
                    last = now
                end
            end
        end)
    end)
end)
