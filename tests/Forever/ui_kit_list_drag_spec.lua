-- tests/Forever/ui_kit_list_drag_spec.lua (lane LIST-DRAG, L2507): a list whose rows the player drags by their handle. The list
-- moves nothing: it asks the caller where a row may land and tells one drop. A list without `drag` has none of it.
local contract = require("Forever.helpers.kit_contract")
local input = require("vendor.wowui-harness.input")
local alloc = require("Game.State.helpers.alloc")
local newMouse = require("Forever.helpers.mouse").new

describe("the UI kit List's drag", function()
    local C, W, K, AceGUI, T, mouse
    before_each(function()
        C = contract.new()
        W, K, AceGUI, T = C.W, C.K, C.AceGUI, C.K.Theme
        contract.sliders(W)
        mouse = newMouse(C.env, W)
        W.set("SetAlpha", function(f, a)
            rawset(f, "__alpha", a)
        end)
    end)
    after_each(function()
        assert.are.same({}, C.H.errors)
    end)

    -- a list alone on a page 400 wide, 100 from the left and 200 from the top of the screen
    local function make(o)
        local page = AceGUI:Create("HekiliKitPage")
        page.frame:SetPoint("TOPLEFT", C.env.UIParent, "TOPLEFT", 100, -200)
        page.frame:Show()
        local l = AceGUI:Create("HekiliKitList")
        page:AddChild(l)
        l:SetOptions(o)
        page:SetWidth(400)
        W.settle()
        mouse.root = l.frame -- the addon's own frames stay out
        return l, page
    end

    -- The caller: rows from a tree of nodes { key, items (a group's), foot (its last row is a bare one) }, and the drops as its own
    -- moves in that tree. `depth`: the drawn row of each key.
    local function tree(root)
        local M = { drops = {}, asked = 0 }
        local function each(items, fn, parent)
            for i, n in ipairs(items) do
                if fn(n, items, i, parent) then
                    return true
                end
                if n.items and each(n.items, fn, n) then
                    return true
                end
            end
        end
        function M.find(key)
            local at
            each(root, function(n, items, i, parent)
                if n.key == key then
                    at = { node = n, items = items, i = i, parent = parent }
                end
                return at
            end)
            return at
        end
        function M.rows()
            local out = {}
            local function add(items, depth)
                for _, n in ipairs(items) do
                    out[#out + 1] =
                        { key = n.key, text = "Row " .. n.key, indent = depth, holds = n.items and true or nil }
                    out[#out].fixed = n.fixed
                    if n.items then
                        add(n.items, depth + 1)
                        if n.foot then
                            out[#out + 1] = { key = "+" .. n.key, bare = true, indent = depth + 1 }
                        end
                    end
                end
            end
            add(root, 0)
            return out
        end
        -- the tree as text: a(b c()) d
        function M.text()
            local function say(items)
                local out = {}
                for i, n in ipairs(items) do
                    out[i] = n.key .. (n.items and "(" .. say(n.items) .. ")" or "")
                end
                return table.concat(out, " ")
            end
            return say(root)
        end
        -- the array and the index that `place` names
        function M.where(place)
            local at = M.find(place.key)
            assert(at, "no row " .. tostring(place.key))
            if place.where == "first" or place.where == "last" then
                assert(at.node.items, "no group " .. place.key)
                return at.node.items, place.where == "first" and 1 or #at.node.items + 1, at.node
            end
            assert(place.where == "before" or place.where == "after", place.where)
            return at.items, at.i + (place.where == "after" and 1 or 0), at.parent
        end
        function M.canDrop(row, place)
            M.asked = M.asked + 1
            return not M.refuse or not M.refuse(row, place)
        end
        function M.onDrop(row, place)
            M.drops[#M.drops + 1] = row.key .. " " .. place.where .. " " .. place.key
            local from = M.find(row.key)
            local items, i = M.where(place)
            if items == from.items and i > from.i then
                i = i - 1
            end
            table.remove(from.items, from.i)
            table.insert(items, i, from.node)
            if M.after then
                M.after()
            end
        end
        M.drag = { handle = "Click to pick. Drag to move.", canDrop = M.canDrop, onDrop = M.onDrop }
        return M
    end
    local function leaf(key)
        return { key = key }
    end
    local function group(key, ...)
        return { key = key, items = { ... } }
    end

    -- a list on `t`, drawn anew after each drop
    local function listOf(t, o)
        o = o or {}
        o.rows, o.handle, o.drag = t.rows(), "Click to pick.", t.drag
        local l, page = make(o)
        t.after = function()
            l:SetRows(t.rows())
        end
        return l, page
    end
    local function frameOf(l, key)
        for _, f in ipairs(l.frames) do
            if f:IsShown() and f.row and f.row.key == key then
                return f
            end
        end
        error("no row " .. tostring(key))
    end
    -- the pointer in the list: `x` from its left, `y` from its top
    local function at(l, x, y)
        local r = W.rect(l.view)
        mouse.at(r.left + x, r.top + y)
    end
    -- the pointer over the upper ("above") or lower half ("below") of the row `key`, over the handle a row `depth` deep has there
    local function over(l, key, half, depth)
        local r, v = W.rect(frameOf(l, key)), W.rect(l.view)
        at(l, (depth or 0) * T.size.indent + 8, r.top - v.top + (half == "above" and 0.25 or 0.75) * r.height)
    end
    local function take(l, key)
        mouse.press(frameOf(l, key).grip, 8)
    end
    local function drop(l, key, on, half, depth)
        take(l, key)
        over(l, on, half, depth)
        mouse.up()
    end

    -- what the drag shows: the copy's text, the line and the lit edge as { left, top, width, height } from the list's corner
    local D
    before_each(function()
        D = K.ListDrag
    end)
    local function rel(region, l)
        local r, v = W.rect(region), W.rect(l.view)
        return { r.left - v.left, r.top - v.top, r.width, r.height }
    end
    local function line(l)
        return D.over and D.over:IsVisible() and D.line:IsShown() and rel(D.line, l) or nil
    end
    local function dragging()
        return D.list ~= nil
    end
    local function faded(l)
        local out = {}
        for _, f in ipairs(l.frames) do
            if f:IsShown() and (rawget(f, "__alpha") or 1) < 1 then
                out[#out + 1] = tostring(f.row.key)
            end
        end
        table.sort(out)
        return table.concat(out, " ")
    end
    -- nothing is left of a drag
    local function still(l)
        assert.is_false(dragging())
        assert.are.equal("", l.frames and faded(l) or "")
        assert.is_not_true(D.over and D.over:IsShown())
        assert.is_not_true(D.ghost and D.ghost:IsShown())
        assert.is_nil(l.open)
        assert.are_not.equal(l, AceGUI.FocusedWidget)
    end

    describe("off, unless the list was given it (0)", function()
        it("a list without it has no drag on its handles, and a press that moves is nothing", function()
            local rows = tree({ leaf("a"), leaf("b"), leaf("c") }).rows()
            local l = make({ rows = rows, handle = "Click to pick." })
            local made = #W.host.frames
            for _, f in ipairs(l.frames) do
                assert.is_nil(f.grip:GetScript("OnDragStart"))
                assert.is_nil(rawget(f.grip, "__drags"))
            end
            take(l, "a")
            over(l, "c", "below")
            assert.is_false(dragging())
            mouse.up()
            assert.is_nil(l.selected)
            assert.are.equal(made, #W.host.frames)
            input.Fire(frameOf(l, "a").grip, "OnEnter")
            assert.are.equal("Click to pick.", W.tooltip().lines[1])
        end)

        it("turned on, then taken from the pool without it: nothing left, no script, no words", function()
            local t = tree({ leaf("a"), leaf("b"), leaf("c") })
            local l, page = listOf(t)
            drop(l, "a", "c", "below")
            assert.are.same({ "a after c" }, t.drops)
            AceGUI:Release(page)
            local l2 = make({ rows = t.rows(), handle = "Click to pick." })
            assert.are.equal(l, l2)
            assert.is_true(#l2.frames >= 3)
            for _, f in ipairs(l2.frames) do
                assert.is_nil(f.grip:GetScript("OnDragStart"))
                assert.is_nil(rawget(f.grip, "__drags"))
            end
            input.Fire(frameOf(l2, "b").grip, "OnEnter")
            assert.are.equal("Click to pick.", W.tooltip().lines[1])
            take(l2, "b")
            over(l2, "a", "below")
            assert.is_false(dragging())
            mouse.up()
            assert.are.equal(1, #t.drops)
            assert.are.equal(C.env.UIParent, D.over:GetParent())
            for k, v in pairs(l2) do
                assert.are_not.equal(D.over, v, k)
            end
        end)

        it("SetOptions turns it off and on again on the same frames", function()
            local t = tree({ leaf("a"), leaf("b"), leaf("c") })
            local l = listOf(t)
            l:SetOptions({ rows = t.rows(), handle = true })
            take(l, "a")
            over(l, "c", "below")
            mouse.up()
            assert.are.same({}, t.drops)
            l:SetOptions({ rows = t.rows(), handle = true, drag = t.drag })
            drop(l, "a", "c", "below")
            assert.are.same({ "a after c" }, t.drops)
        end)

        it("raises for what it cannot do, and has changed nothing then", function()
            local t = tree({ leaf("a") })
            local l = listOf(t)
            for _, o in ipairs({
                { drag = t.drag },
                { handle = true, drag = { onDrop = t.onDrop } },
                { handle = true, drag = { canDrop = t.canDrop } },
                { handle = true, drag = t.drag, layout = "grid", cellSize = 20 },
            }) do
                local ok, err = pcall(l.SetOptions, l, o)
                assert.is_false(ok)
                assert.is_truthy(err:find("drag needs", 1, true), err)
            end
            assert.are.equal("a", l:GetRow("a").key)
            assert.are.equal(t.drag, l.drag)
        end)
    end)

    describe("a press on the handle (1)", function()
        it("that does not move picks, as ever; one that moves drags and picks nothing", function()
            local t, picks = tree({ leaf("a"), leaf("b"), leaf("c") }), {}
            local l = listOf(t, {
                onSelect = function(key)
                    picks[#picks + 1] = key
                end,
            })
            take(l, "b")
            mouse.at(mouse.x + 2, mouse.y + 2)
            assert.is_false(dragging())
            mouse.up()
            assert.are.same({ "b" }, picks)
            take(l, "a")
            over(l, "c", "below")
            assert.is_true(dragging())
            mouse.up()
            assert.are.same({ "b" }, picks)
            assert.are.equal("b", l.selected)
            assert.are.same({ "a after c" }, t.drops)
            still(l)
        end)

        it("drags no row that cannot be picked or is fixed, and its handle does not say so", function()
            local t = tree({ { key = "f", fixed = true }, leaf("a"), leaf("off"), leaf("b") })
            local l = listOf(t)
            local rows = t.rows()
            rows[3].disabled, rows[3].reason = true, "Why."
            l:SetRows(rows)
            for key, tip in pairs({ f = "Click to pick.", off = "Click to pick.", a = t.drag.handle }) do
                local g = frameOf(l, key).grip
                input.Fire(g, "OnEnter")
                assert.are.equal(tip, W.tooltip().lines[1])
                input.Fire(g, "OnLeave")
                take(l, key)
                over(l, "b", "below")
                assert.are.equal(key == "a", dragging(), key)
                mouse.held.RightButton = true
                mouse.frame()
                mouse.held.RightButton = nil
                mouse.up()
            end
            assert.are.same({}, t.drops)
        end)

        it("asks with the row and the place, and only when the place is another", function()
            local t = tree({ leaf("a"), leaf("b"), leaf("c") })
            local asked = {}
            t.drag.canDrop = function(row, place)
                asked[#asked + 1] = row.key .. " " .. place.where .. " " .. place.key
                return true
            end
            local l = listOf(t)
            take(l, "a")
            over(l, "c", "above")
            over(l, "c", "above")
            mouse.at(mouse.x + 1, mouse.y + 1)
            assert.are.same({ "a after b" }, asked)
            over(l, "c", "below")
            assert.are.same({ "a after b", "a after c" }, asked)
            mouse.up()
            assert.are.same({ "a after c" }, t.drops)
        end)
    end)

    describe("where a row lands (1, 2)", function()
        it("every row of a flat list to every border", function()
            for from = 1, 4 do
                for border = 0, 4 do
                    local t = tree({ leaf("a"), leaf("b"), leaf("c"), leaf("d") })
                    local l, page = listOf(t)
                    local keys = { "a", "b", "c", "d" }
                    local key = keys[from]
                    take(l, key)
                    over(l, keys[math.max(1, border)], border == 0 and "above" or "below")
                    local home = border == from or border == from - 1
                    assert.are.equal(home, line(l) == nil, key .. " to border " .. border)
                    if not home then
                        local y = border * T.size.row
                        local r = line(l)
                        assert.are.equal(0, r[1])
                        assert.are.equal(400, r[3])
                        assert.is_true(math.abs(r[2] + r[4] / 2 - y) <= 2, "the line is at the border")
                        table.remove(keys, from)
                        table.insert(keys, border < from and border + 1 or border, key)
                    end
                    mouse.up()
                    assert.are.equal(table.concat(keys, " "), t.text())
                    AceGUI:Release(page)
                end
            end
        end)

        it("between two groups the height decides, and the pointer's place the depth: in it or behind it", function()
            local function fresh()
                local t = tree({ leaf("a"), group("g", leaf("b"), group("h", leaf("c"))), group("i", leaf("d")) })
                return t, listOf(t)
            end
            for _, case in ipairs({
                { "g", "above", 0, "a", nil },
                { "g", "below", 1, "first g", "g(a b h(c)) i(d)" },
                { "c", "below", 2, "after c", "g(b h(c a)) i(d)" },
                { "c", "below", 1, "after h", "g(b h(c) a) i(d)" },
                { "c", "below", 0, "after g", "g(b h(c)) a i(d)" },
                { "i", "above", 2, "after c", "g(b h(c a)) i(d)" },
                { "i", "above", 0, "after g", "g(b h(c)) a i(d)" },
                { "d", "below", 1, "after d", "g(b h(c)) i(d a)" },
                { "d", "below", 0, "after i", "g(b h(c)) i(d) a" },
                { "h", "below", 9, "first h", "g(b h(a c)) i(d)" },
            }) do
                local t, l = fresh()
                take(l, "a")
                over(l, case[1], case[2], case[3])
                local r = line(l)
                mouse.up()
                local name = table.concat({ case[1], case[2], case[3] }, " ")
                if case[5] then
                    assert.are.equal(case[5], t.text(), name)
                    assert.are.equal("a " .. case[4], t.drops[1], name)
                    local depth = l.rows and l:GetRow("a").indent
                    assert.are.equal(
                        depth * T.size.indent,
                        r[1],
                        name .. ": the line is set in to the depth it lands at"
                    )
                    assert.are.equal(400 - depth * T.size.indent, r[3], name)
                else
                    assert.is_nil(r, name)
                    assert.are.same({}, t.drops, name)
                end
            end
        end)

        it("into an empty group, whose own last row nobody picks; and last in a group by that row", function()
            local g, h = group("g"), group("h", leaf("b"))
            g.foot, h.foot = true, true
            local t = tree({ leaf("a"), g, h })
            local l = listOf(t)
            drop(l, "a", "g", "below", 1)
            assert.are.equal("g(a) h(b)", t.text())
            assert.are.equal("a first g", t.drops[1])
            drop(l, "a", "+h", "below", 1)
            assert.are.equal("g() h(b a)", t.text())
            assert.are.equal("a last h", t.drops[2])
            drop(l, "b", "+g", "below", 1)
            assert.are.equal("b last g", t.drops[3])
            assert.are.equal("g(b) h(a)", t.text())
            drop(l, "a", "+g", "below", 0)
            assert.are.equal("a after g", t.drops[4])
            assert.are.equal("g(b) a h()", t.text())
        end)

        it("behind its own last row, or its group's, a row stays where it is: no line, no drop", function()
            local g = group("g", leaf("a"), leaf("b"))
            g.foot = true
            local t = tree({ g, leaf("c") })
            local l = listOf(t)
            for _, p in ipairs({ { "b", "above" }, { "b", "below" }, { "+g", "above" }, { "+g", "below" } }) do
                take(l, "b")
                over(l, p[1], p[2], 1)
                assert.is_nil(line(l), p[1])
                mouse.up()
            end
            assert.are.same({}, t.drops)
        end)

        it("never a group into itself; a group goes with all it holds", function()
            local t = tree({ group("g", leaf("b"), group("h", leaf("c"))), leaf("d") })
            local l = listOf(t)
            for _, key in ipairs({ "b", "h", "c" }) do
                for _, half in ipairs({ "above", "below" }) do
                    for depth = 1, 3 do
                        take(l, "g")
                        over(l, key, half, depth)
                        assert.is_nil(line(l), key .. half .. depth)
                        assert.are.equal("b c g h", faded(l))
                        mouse.up()
                    end
                end
            end
            assert.are.same({}, t.drops)
            drop(l, "h", "d", "below")
            assert.are.equal("g(b) d h(c)", t.text())
        end)

        it(
            "a place the caller refuses shows no line and tells nothing; the other depth there may be allowed",
            function()
                local t = tree({ leaf("a"), group("g", leaf("b")), leaf("c") })
                local l = listOf(t)
                t.refuse = function(_, place)
                    return place.key == "b"
                end
                take(l, "a")
                over(l, "b", "above", 1) -- first in g
                assert.is_truthy(line(l))
                over(l, "b", "below", 1) -- after b, or after g
                assert.are.equal(0, line(l)[1])
                t.refuse = function()
                    return true
                end
                over(l, "c", "below")
                assert.is_nil(line(l))
                mouse.up()
                assert.are.same({}, t.drops)
                assert.are.equal("a g(b) c", t.text())
                still(l)
            end
        )

        it("divides the pointer by the frames' scale", function()
            local t = tree({ leaf("a"), leaf("b"), leaf("c") })
            mouse.scale = 0.64
            local l = listOf(t)
            drop(l, "a", "b", "below")
            assert.are.equal("b a c", t.text())
        end)

        it("300 random drags of a random tree, each against the place its line showed", function()
            math.randomseed(20261222)
            local n = 0
            local function some(depth)
                local items = {}
                for i = 1, math.random(depth == 0 and 2 or 0, 4) do
                    n = n + 1
                    items[i] = depth < 4 and math.random() < 0.4 and { key = "g" .. n, items = some(depth + 1) }
                        or leaf("k" .. n)
                    items[i].foot = items[i].items and math.random() < 0.5
                end
                return items
            end
            local moved, seen = 0, 0
            for round = 1, 15 do
                local t = tree(some(0))
                local l, page = listOf(t, { height = round % 2 == 0 and 160 or nil })
                for _ = 1, 20 do
                    local keys = {}
                    for _, f in ipairs(l.frames) do
                        local r = f:IsShown() and W.rect(f)
                        local v = W.rect(l.view)
                        if
                            r
                            and f.row.key
                            and not f.row.bare
                            and r.top >= v.top
                            and r.top + r.height <= v.top + v.height
                        then
                            keys[#keys + 1] = f.row.key
                        end
                    end
                    table.sort(keys)
                    local key = keys[math.random(#keys)]
                    take(l, key)
                    mouse.at(mouse.x + 5, mouse.y)
                    at(l, math.random(0, 160), math.random(0, math.floor(l.viewH)))
                    local r, scroll = line(l), l.scroll
                    local before, drops = t.text(), #t.drops
                    local under = 0 -- the rows over the line, without those that go with it
                    local taken = {}
                    for i, row in ipairs(l.rows) do
                        taken[row.key] = i >= D.first and i <= D.last
                        if r and not taken[row.key] and l.tops[i] < r[2] + scroll - 1 then
                            under = under + 1
                        end
                    end
                    mouse.up()
                    if r then
                        moved = moved + 1
                        assert.are.equal(drops + 1, #t.drops)
                        local rows = t.rows()
                        local cut = r[2] <= 0 or r[2] >= l.viewH - 4 -- the border itself may be out of sight: the line is at the edge
                        seen = seen + (cut and 0 or 1)
                        assert.is_true(cut or key == rows[under + 1].key, before .. " / " .. t.drops[#t.drops])
                        assert.is_true(cut or r[1] == rows[under + 1].indent * T.size.indent)
                        assert.are_not.equal(before, t.text())
                    else
                        assert.are.equal(before, t.text())
                    end
                    still(l)
                end
                AceGUI:Release(page)
            end
            assert.is_true(moved > 150 and seen > 90, moved .. " moved, " .. seen .. " seen")
        end)
    end)

    describe("what the player sees (2)", function()
        it("the row stays, dimmed; a copy follows; the target group's left edge is lit; all gone at the end", function()
            local g = group("g", leaf("b"), leaf("c"))
            g.foot = true
            local t = tree({ leaf("a"), g })
            local l = listOf(t)
            local was = rel(frameOf(l, "a"), l)
            take(l, "a")
            over(l, "b", "below", 1)
            assert.are.equal("a", faded(l))
            assert.are.same(was, rel(frameOf(l, "a"), l))
            assert.are.equal("Row a", D.words:GetText())
            assert.is_true(D.ghost:IsShown())
            local r = W.rect(D.ghost)
            assert.is_true(r.left > mouse.x and r.left < mouse.x + 30 and r.top > mouse.y and r.top < mouse.y + 30)
            local x = r.left
            mouse.at(mouse.x + 7, mouse.y)
            assert.are.equal(x + 7, W.rect(D.ghost).left)
            local h = T.size.row
            assert.is_true(D.lit:IsShown())
            assert.are.same({ 0, h, D.lit:GetWidth(), 4 * h }, rel(D.lit, l))
            over(l, "a", "below", 0)
            assert.is_nil(line(l))
            assert.is_false(D.lit:IsShown())
            over(l, "+g", "below", 0) -- behind the group: in no group
            assert.is_truthy(line(l))
            assert.is_false(D.lit:IsShown())
            mouse.up()
            still(l)
        end)

        it("the copy says what the caller says, a spell by its name", function()
            local t = tree({ leaf("a"), leaf("b") })
            t.drag.text = function(row)
                return "This is {spell:6603} " .. row.key
            end
            local l = listOf(t)
            take(l, "b")
            over(l, "a", "above")
            assert.are.equal(K.Resolve("This is {spell:6603} b"), D.words:GetText())
            mouse.up()
        end)

        it("no row hears the pointer meanwhile, and its frames take no part when it is over", function()
            local t = tree({ leaf("a"), leaf("b") })
            local l = listOf(t)
            input.Fire(frameOf(l, "a").grip, "OnEnter")
            take(l, "a")
            over(l, "b", "below")
            assert.is_false(W.tooltip().shown)
            local top, all = W.rect(l.view), {}
            for _, f in ipairs(W.host.frames) do
                if f:IsVisible() and f:GetParent() and f:IsMouseEnabled() then
                    all[#all + 1] = f
                end
            end
            assert.is_true(top.height > 0)
            assert.are.equal(
                D.over,
                (input.Topmost({ D.over, frameOf(l, "a"), frameOf(l, "b"), frameOf(l, "b").grip }))
            )
            mouse.up()
            still(l)
        end)

        it("the caller's pick meanwhile, which draws the rows again, changes nothing of it", function()
            local t = tree({ leaf("a"), leaf("b"), leaf("c") })
            local l = listOf(t)
            take(l, "a")
            over(l, "c", "below")
            l:SetSelected("b")
            assert.are.equal("a", faded(l))
            assert.is_truthy(line(l))
            mouse.up()
            assert.are.equal("b c a", t.text())
        end)
    end)

    describe("near an edge the list scrolls by itself (3)", function()
        local function long(o)
            local items = {}
            for i = 1, 60 do
                items[i] = leaf("k" .. i)
            end
            local t = tree(items)
            o.height = 6 * T.size.row
            return t, listOf(t, o)
        end

        it("down and up, faster nearer the edge, to its ends; then the row lands where the line is", function()
            local t, l = long({})
            take(l, "k2")
            at(l, 8, l.viewH / 2)
            mouse.frame(1)
            assert.are.equal(0, l.scroll)
            at(l, 8, l.viewH - T.size.row + 6)
            mouse.frame(0.5)
            local slow = l.scroll
            assert.is_true(slow > 0)
            at(l, 8, l.viewH - 1)
            local from = l.scroll
            mouse.frame(0.5)
            assert.is_true(l.scroll - from > slow)
            assert.are.equal("", faded(l)) -- its frame has another row by now
            for _ = 1, 40 do
                mouse.frame(0.5)
            end
            assert.are.equal(l.scrollMax, l.scroll)
            assert.is_true(dragging())
            mouse.up()
            assert.are.equal("k2 after k60", t.drops[1])
            take(l, "k60")
            at(l, 8, -30) -- over the list's top: it scrolls, but nothing lands there
            for _ = 1, 40 do
                mouse.frame(0.5)
            end
            assert.are.equal(0, l.scroll)
            assert.is_nil(line(l))
            at(l, 8, 3)
            mouse.up()
            assert.are.equal("k60 before k1", t.drops[2])
        end)

        it(
            "not under a row picked up there and held; once the pointer has been away, or is past the edge, it does",
            function()
                for n = 1, 4 do
                    local edge, way = n % 2 == 0 and "top" or "bottom", n < 3 and "past" or "away"
                    local _, l = long({})
                    input.Fire(l.view, "OnMouseWheel", -5)
                    local from, rows = l.scroll, {}
                    for _, f in ipairs(l.frames) do
                        local r = f:IsShown() and W.visibleRect(f)
                        if r and r.height > T.size.row / 2 then
                            rows[#rows + 1] = f.row.key
                        end
                    end
                    table.sort(rows, function(a, b)
                        return tonumber(a:sub(2)) < tonumber(b:sub(2))
                    end)
                    local key, y = rows[edge == "top" and 1 or #rows], edge == "top" and 3 or l.viewH - 3
                    local function scrolls(x, to)
                        at(l, x, to)
                        local was = l.scroll
                        mouse.frame(0.1)
                        local by = l.scroll - was
                        return by ~= 0 and by < 0 == (edge == "top")
                    end
                    take(l, key)
                    mouse.at(mouse.x + 6, mouse.y)
                    assert.is_true(dragging())
                    mouse.frame(1)
                    assert.are.equal(from, l.scroll, edge)
                    assert.is_false(scrolls(12, y), edge) -- nearer the edge, still there since it began
                    if way == "past" then
                        assert.is_true(scrolls(12, edge == "top" and -2 or l.viewH + 2), edge)
                    else
                        assert.is_false(scrolls(12, l.viewH / 2), edge)
                    end
                    assert.is_true(scrolls(12, y), edge .. " " .. way)
                    mouse.held.RightButton = true
                    mouse.frame()
                    mouse.up()
                    mouse.held.RightButton = nil
                end
            end
        )

        it("also when a frame is too short for a whole pixel", function()
            local _, l = long({})
            take(l, "k2")
            at(l, 8, l.viewH - T.size.row + 2)
            for _ = 1, 500 do
                mouse.frame(0.001)
            end
            assert.is_true(l.scroll >= 5, l.scroll)
            mouse.up()
        end)

        it("the line and what is under it follow a turn of the wheel", function()
            local t, l = long({})
            take(l, "k2")
            at(l, 8, 3 * T.size.row + 2)
            input.Fire(l.view, "OnMouseWheel", -1)
            mouse.frame()
            mouse.up()
            assert.are.equal("k2 after k6", t.drops[1])
        end)

        it("the line and the lit edge stand where their rows are, also after a scroll of less than a row", function()
            local g = group("g", leaf("b"), leaf("c"))
            local items = { leaf("a"), g }
            for i = 1, 40 do
                items[#items + 1] = leaf("k" .. i)
            end
            local l = listOf(tree(items), { height = 8 * T.size.row })
            take(l, "k3")
            local function stands(by)
                l.view:GetScript("OnMouseWheel")(l.view, by)
                mouse.frame()
                local c, h, r = rel(frameOf(l, "c"), l), rel(frameOf(l, "g"), l), line(l)
                assert.is_true(math.abs(r[2] + r[4] / 2 - c[2]) <= 2, r[2] .. " / " .. c[2])
                assert.are.equal(h[2], rel(D.lit, l)[2])
            end
            over(l, "b", "below", 1)
            stands(0)
            local under = D.under
            stands(-4 / (3 * T.size.row)) -- four pixels
            assert.are.equal(4, l.scroll)
            assert.are.equal(under, D.under)
            mouse.up()
        end)
    end)

    describe("broken off: nothing is told and all is back (3)", function()
        local function begun(o)
            local t = tree({ leaf("a"), leaf("b"), leaf("c") })
            local l, page = listOf(t, o)
            take(l, "a")
            over(l, "c", "below")
            assert.is_truthy(line(l))
            return t, l, page
        end
        for name, stop in pairs({
            ["a right click"] = function()
                mouse.held.RightButton = true
                mouse.frame()
                mouse.held.RightButton = nil
            end,
            ["Escape: the dialog takes the focus from what is open"] = function(l)
                assert.are.equal(l, AceGUI.FocusedWidget)
                assert.is_true(l.open)
                AceGUI:ClearFocus()
            end,
            ["the list turned off (combat, read only)"] = function(l)
                l:SetDisabled(true, "Why.")
            end,
            ["other rows"] = function(l)
                l:SetRows({ { key = "z", text = "Z" } })
            end,
            ["the list without drag"] = function(l)
                l:SetOptions({ rows = { { key = "z", text = "Z" } }, handle = true })
            end,
            ["the window hidden"] = function(_, page)
                page.frame:Hide()
                page.frame:Show()
            end,
            ["the list released"] = function(_, page)
                AceGUI:Release(page)
            end,
        }) do
            it(name, function()
                local t, l, page = begun()
                stop(l, page)
                still(l)
                mouse.frame()
                mouse.up()
                assert.are.same({}, t.drops)
                assert.are.equal("a b c", t.text())
            end)
        end

        it("let go outside the list, on every side", function()
            for _, p in ipairs({ { 8, -5 }, { 8, 500 }, { -60, 60 }, { 500, 60 } }) do
                local t, l, page = begun()
                at(l, p[1], p[2])
                assert.is_nil(line(l))
                assert.is_true(dragging())
                mouse.up()
                assert.are.same({}, t.drops)
                still(l)
                AceGUI:Release(page)
            end
        end)

        it("after it the next drag is a new one", function()
            local t, l = begun()
            AceGUI:ClearFocus()
            mouse.up()
            drop(l, "b", "c", "below")
            assert.are.equal("a c b", t.text())
        end)
    end)

    it(
        "a box being typed in is left first: what it says counts, and the drag goes on with the rows as they are then",
        function()
            local t = tree({ leaf("a"), leaf("b"), leaf("c") })
            local l = listOf(t)
            local box = {
                ClearFocus = function()
                    l:SetRows(t.rows())
                end,
            }
            AceGUI:SetFocus(box)
            drop(l, "a", "c", "below")
            assert.are.equal("b c a", t.text())
            box.ClearFocus = function()
                l:SetRows({ { key = "b", text = "B" } }) -- the row is gone
            end
            AceGUI:SetFocus(box)
            take(l, "a")
            mouse.at(mouse.x, mouse.y + 20)
            still(l)
            mouse.up()
            assert.are.equal(1, #t.drops)
        end
    )

    it("what the caller's onDrop raises comes to the caller, with the drag over", function()
        local t = tree({ leaf("a"), leaf("b") })
        t.drag.onDrop = function()
            error("the caller's", 0)
        end
        local l = listOf(t)
        take(l, "a")
        over(l, "b", "below")
        local ok, err = pcall(mouse.up)
        assert.is_false(ok)
        assert.is_truthy(tostring(err):find("the caller's", 1, true))
        still(l)
    end)

    it("a frame of a drag allocates nothing, with a scroll and without (6)", function()
        local items = {}
        for i = 1, 60 do
            items[i] = leaf("k" .. i)
        end
        local t = tree(items)
        local l = listOf(t, { height = 6 * T.size.row })
        for y = 0, l.scrollMax, 10 do -- warm
            input.Fire(l.bar, "OnValueChanged", y)
        end
        input.Fire(l.bar, "OnValueChanged", 0)
        take(l, "k2")
        at(l, 8, 50)
        assert.is_true(dragging())
        local x, y = 0, 0
        C.env.GetCursorPosition = function()
            return x, y
        end
        local function nothing() end
        for _, f in ipairs(C.H.frames) do -- the harness records each call in a table of its own
            for k in
                (
                    "SetPoint ClearAllPoints SetSize SetWidth SetHeight SetText SetTexture Show Hide SetShown SetAlpha SetTextColor "
                    .. "SetVertexColor SetColorTexture SetJustifyH SetDesaturated SetValue"
                ):gmatch("%a+")
            do
                rawset(f, k, nothing)
            end
            rawset(f, "GetUnboundedStringWidth", function()
                return 30
            end)
        end
        rawset(l.view, "GetLeft", function()
            return 0
        end)
        rawset(l.view, "GetTop", function()
            return 0
        end)
        t.drag.canDrop = function()
            return true
        end
        local update = D.over:GetScript("OnUpdate")
        local bytes = alloc.bytes(function(i)
            x, y = i % 50, -((i * 7) % 140)
            update(D.over, 0.05)
        end, 500)
        assert.is_true(dragging())
        assert.are.equal(0, bytes)
    end)
end)
