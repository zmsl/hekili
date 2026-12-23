-- tests/Forever/apl_edit_conditions_drag_spec.lua (lane LIST-DRAG, L2507): checks and groups dragged by their handle in the Edit
-- Conditions window, with the mouse as the client tells of it (helpers/mouse.lua). What comes out is judged twice: against the
-- model's own buttons, and against the rows on the screen taken as lines of text, one of them moved by hand (`moved`).
local editor = require("Forever.helpers.condition_editor")
local newMouse = require("Forever.helpers.mouse").new
local input = require("vendor.wowui-harness.input")

local P, mouse, D, INDENT
-- the window, tall enough for every row unless `size`
local function client(o)
    P = editor.client(o or { size = { 1160, 1500 } })
    mouse = newMouse(P.H.env, P.W)
    mouse.root = P.host
    D, INDENT = P.K.ListDrag, P.K.Theme.size.indent
    P.W.set("SetAlpha", function(f, a)
        rawset(f, "__alpha", a)
    end)
end

local function n(i)
    return "active_enemies>" .. i
end
-- 1 & ( 2 | ( 3 & ( 4 | 5 ) ) ) & 6 & ( 7 | 8 ): checks at the depths 1 to 4
local DEEP = ("1&(2|(3&(4|5)))&6&(7|8)"):gsub("%d", n)

-- The rows as lines -------------------------------------------------------------------------------------------------------

-- { id, depth, say (a check without its Not), any, neg } for each row but the outermost group's
local function lines(m)
    local out = {}
    for i, row in ipairs(m:Rows()) do
        if i > 1 then
            out[#out + 1] = {
                id = row.id,
                depth = row.depth,
                say = row.kind == "check" and row.expr:gsub("^!", "") or nil,
                any = row.any,
                neg = row.negated,
            }
        end
    end
    return out
end

-- the lines as one text with a bracket round each group that needs one: what the condition means, in its order
local function meaning(all, any, neg)
    local at = 0
    local function group(depth, own, isNeg) -- what it says, whether it is turned round, and the type of the group it is, if one
        local parts = {}
        while all[at + 1] and all[at + 1].depth == depth do
            at = at + 1
            local l, p = all[at], nil
            if l.say then
                p = { say = l.say, neg = l.neg }
            else
                p = group(depth + 1, l.any, l.neg)
            end
            parts[#parts + 1] = p
        end
        if #parts == 1 then
            parts[1].neg = (parts[1].neg or false) ~= isNeg
            return parts[1]
        elseif parts[2] then
            for k, p in ipairs(parts) do
                local same = p.any == own and not p.neg -- a group in one of its own type is no group
                parts[k] = same and p.say:sub(2, -2) or (p.neg and "!" or "") .. p.say
            end
            return { say = "(" .. table.concat(parts, own and " or " or " and ") .. ")", neg = isNeg, any = own }
        end
    end
    local all_ = group(1, any, neg)
    return (all_.neg and "!" or "") .. all_.say
end

local function whole(m)
    local top = m:Rows()[1]
    return meaning(lines(m), top.any, top.negated)
end

-- the lines with the one of `id`, and all in it, taken out and put under the line `under` (nil: at the top) at `depth`
local function moved(all, id, under, depth)
    local out, block, i = {}, {}, 1
    while all[i] do
        if all[i].id == id then
            local from = all[i].depth
            repeat
                block[#block + 1] = all[i]
                i = i + 1
            until not all[i] or all[i].depth <= from
        else
            out[#out + 1] = all[i]
            i = i + 1
        end
    end
    local at = 0
    for k, l in ipairs(out) do
        at = l.id == under and k or at
    end
    local by = depth - block[1].depth
    for k, l in ipairs(block) do
        l.depth = l.depth + by
        table.insert(out, at + k, l)
    end
    return out
end

-- The mouse on the rows ---------------------------------------------------------------------------------------------------

local function frameOf(key)
    for _, f in ipairs(P.v.list.frames) do
        if f:IsShown() and f.row and f.row.key == key then
            return f
        end
    end
    error("no row " .. tostring(key))
end
local function take(id)
    mouse.press(frameOf(id).grip, 8)
end
-- over the row `key` ("+id": a group's Add row), at the depth `depth`
local function over(key, half, depth)
    local r, v = P.W.rect(frameOf(key)), P.W.rect(P.v.list.view)
    mouse.at(v.left + depth * INDENT + 8, r.top + (half == "above" and 0.2 or 0.8) * r.height)
end
local function idOf(expr)
    return expr == "top" and P.v.m:Rows()[1].id or select(2, P.row(expr)).id
end
local function let()
    mouse.up()
    P.W.settle()
    P.fine()
end
local function drag(expr, on, half, depth)
    take(idOf(expr))
    over(type(on) == "string" and on:sub(1, 1) == "+" and "+" .. idOf(on:sub(2)) or idOf(on), half, depth)
    let()
end

-- where the line is, read off the screen: the depth, and the condition's row that is above it (not the dragged one or one in it)
local function shown()
    if not (D.list and D.line:IsShown()) then
        return nil
    end
    local r, v, under = P.W.rect(D.line), P.W.rect(P.v.list.view), nil
    for i, row in ipairs(P.v.list.rows) do
        if not row.bare and (i < D.first or i > D.last) and P.v.list.tops[i] - P.v.list.scroll < r.top - v.top - 1 then
            under = row.key
        end
    end
    return (r.left - v.left) / INDENT, under
end

-- a model of its own on the tree of another
local function modelOf(tree)
    local m = P.E.ConditionModel.New(P.v.m.input)
    m.tree, m.text, m.order, m.kept = tree, m.C.Render(tree), nil, {}
    m:Read()
    return m
end

-- What the buttons make of the same move in the tree `tree`: MoveInto, or Move Up / Move Down as often as it takes.
local function byButtons(tree, id, under, depth)
    local m = modelOf(tree)
    local up, _, own, at = under, m:Find(id)
    while m:Row(up).depth > depth do -- the row at the line's depth, or its group's own
        up = select(2, m:Find(up)).id
    end
    local node, group, index = m:Find(up)
    if m:Row(up).depth < depth then
        group, index = node, 0
    end
    if group ~= own then
        m:MoveInto(id, group.id, index + 1)
    else
        index = index + (index < at and 1 or 0)
        for _ = 1, math.abs(index - at) do
            m:Move(id, index < at and "up" or "down")
        end
    end
    return m.text
end

-- One drag of the row `at` to the pointer's (key, half, depth): whether it may land there; every landing judged twice. Not
-- `real`: what the list would tell goes to a model of its own, and a right click ends the drag (a drawing of the window takes half
-- a second here).
local function judged(at, key, half, depth, real)
    local m = P.v.m
    local rows = m:Rows()
    local id, tree, text, before = rows[at].id, m.tree, m.text, lines(m)
    local top = rows[1]
    take(id)
    mouse.at(mouse.x + 5, mouse.y)
    over(key, half, depth)
    local d, under = shown()
    local where, on = D.place.where, D.place.key
    mouse.held.RightButton = not real
    let()
    mouse.held.RightButton = nil
    if not real then
        assert.are.equal(tree, m.tree)
        m = modelOf(tree)
        assert.are.equal(d ~= nil, d ~= nil and m:Drop(id, where, on))
    end
    local name = ("%s: row %d to %s %s %d"):format(text, at, half, tostring(key), depth)
    if not d then
        assert.are.equal(tree, m.tree, name)
        return false
    end
    assert.are_not.equal(tree, m.tree, name)
    assert.are.equal(byButtons(tree, id, under, d), m.text, name)
    assert.are.equal(meaning(moved(before, id, under, d), top.any, top.negated), whole(m), name)
    assert.is_truthy(m.selected, name)
    return true
end

describe("Edit Conditions: dragging", function()
    before_each(function()
        client()
    end)

    it(
        "a check within its group, into another, out behind its group, and a whole group; the moved row is picked",
        function()
            P.open(DEEP)
            for _, step in ipairs({
                { n(1), n(6), "below", 1, "(2|(3&(4|5)))&6&1&(7|8)" },
                { n(1), n(7), "above", 2, "(2|(3&(4|5)))&6&(1|7|8)" },
                { n(4), n(6), "above", 1, "(2|(3&5))&4&6&(1|7|8)" },
                { n(5), "+" .. ("(2|(3&5))"):gsub("%d", n), "below", 1, "(2|3)&5&4&6&(1|7|8)" },
                { ("(2|3)"):gsub("%d", n), n(7), "below", 2, "5&4&6&(1|7|(2|3)|8)" },
            }) do
                drag(step[1], step[2], step[3], step[4])
                assert.are.equal((step[5]:gsub("%d", n)), P.v.m.text)
                local _, row = P.row("picked")
                assert.are.equal(step[1], row.expr)
                assert.are.equal(row.id, P.v.list.selected)
            end
            P.press("accept")
            assert.are.equal((("5&4&6&(1|7|(2|3)|8)"):gsub("%d", n)), P.done[1].text)
            assert.are.equal(1, #P.done)
        end
    )

    it(
        "every check and group to every border at the depths 1 to 4: as the buttons do it, and as the rows on the screen say #slow",
        function()
            P.open(DEEP)
            local rows, landed, refused = P.v.m:Rows(), 0, 0
            assert.are.equal(13, #rows)
            for at = 2, #rows do
                for r = 1, #P.v.list.rows do
                    for depth = 1, 4 do
                        local row = P.v.list.rows[r]
                        -- the borders under a row, at each depth there is one, and the one over the first check
                        if depth <= row.indent + 1 and (r > 1 or depth == 1) then
                            if judged(at, row.key, "below", depth, false) then
                                landed = landed + 1
                            else
                                refused = refused + 1
                            end
                        end
                    end
                end
            end
            assert.is_true(landed > 250 and refused > 50, landed .. " landed, " .. refused .. " not")
        end
    )

    it("300 random drags in random conditions #slow", function()
        math.randomseed(20261222)
        local k = 0
        local function some(depth, any)
            local out = {}
            for i = 1, math.random(2, 3) do
                k = k + 1
                local not_ = math.random() < 0.2 and "!" or ""
                if depth < 4 and k < 9 and math.random() < 0.4 then
                    out[i] = not_ .. "(" .. some(depth + 1, not any) .. ")"
                else
                    out[i] = not_ == "" and n(k) or "!(" .. n(k) .. ")"
                end
            end
            return table.concat(out, any and "|" or "&")
        end
        local landed, tries = 0, 0
        for _ = 1, 15 do
            k = 0
            P.open(some(1, math.random() < 0.5))
            for i = 1, 20 do
                local list = P.v.list
                local rows = P.v.m:Rows()
                local row = list.rows[math.random(#list.rows)]
                tries = tries + 1
                if
                    #rows > 2
                    and judged(
                        math.random(2, #rows),
                        row.key,
                        math.random() < 0.5 and "above" or "below",
                        math.random(0, 5),
                        i % 5 == 0
                    )
                then
                    landed = landed + 1
                end
            end
        end
        assert.are.equal(300, tries)
        assert.is_true(landed > 150, landed .. " landed")
    end)

    it(
        "the outermost group is not dragged, nor a group into itself; nothing lands beside the outermost group",
        function()
            P.open(DEEP)
            take(idOf("top"))
            over(idOf(n(6)), "below", 1)
            assert.is_nil(D.list)
            let()
            take(idOf(("(3&(4|5))"):gsub("%d", n)))
            for _, i in ipairs({ 3, 4, 5 }) do
                over(idOf(n(i)), "below", 4)
                assert.is_nil((shown()))
            end
            local group = idOf(("(3&(4|5))"):gsub("%d", n)) -- the model alone, for a caller that does not look first
            assert.is_nil(P.v.m:Landing(group, "last", group))
            assert.is_nil(P.v.m:Landing(group, "after", idOf(n(4))))
            assert.is_nil(P.v.m:Landing(idOf("top"), "last", group))
            assert.is_nil(P.v.m:Landing(idOf(n(6)), "after", idOf(n(6)))) -- where it is
            assert.is_nil(P.v.m:Landing(idOf(n(8)), "last", idOf(("(7|8)"):gsub("%d", n))))
            over(idOf("top"), "above", 0)
            assert.is_nil((shown()))
            over("+" .. idOf("top"), "below", 0) -- the end of the condition: in it, never behind it
            assert.are.equal(1, (shown()))
            let()
            assert.are.equal((("1&2&6&(7|8)&(3&(4|5))"):gsub("%d", n)), P.v.m.text)
        end
    )

    it("a value half typed is kept first, one with an error stays on its row; one drop is one edit", function()
        P.open(DEEP)
        P.type(n(1), "value", "45", "stay")
        local reads, read = 0, P.v.m.Read
        P.v.m.Read = function(...)
            reads = reads + 1
            return read(...)
        end
        take(idOf(n(1)))
        over(idOf(n(6)), "below", 1)
        assert.are.equal(1, reads) -- the value
        let()
        assert.are.equal(2, reads)
        assert.are.equal((("(2|(3&(4|5)))&6&45&(7|8)"):gsub("%d+", n)), P.v.m.text)
        P.type(n(7), "value", "3+", "stay")
        drag(n(7), n(6), "above", 1)
        assert.are.equal((("(2|(3&(4|5)))&7&6&45&8"):gsub("%d+", n)), P.v.m.text)
        assert.are.equal("3+", P.controls(n(7)).value.edit:GetText())
    end)

    it("a value that ticks meanwhile changes nothing of it", function()
        local now = 0
        P.open(DEEP, {
            evaluate = function()
                now = now + 1
                return { active_enemies = now, [n(1)] = now > 1, [n(6)] = now > 6 }
            end,
        })
        take(idOf(n(1)))
        over(idOf(n(6)), "below", 1)
        local f, asked = frameOf(idOf(n(1))), now
        for _ = 1, 4 do
            P.wait(0.5)
            mouse.frame()
        end
        assert.is_true(now > asked)
        assert.is_true(rawget(f, "__alpha") < 1)
        assert.are.equal(1, (shown()))
        asked = now
        let()
        assert.is_true(now > asked) -- the condition as it is now, at once
        assert.are.equal((("(2|(3&(4|5)))&6&1&(7|8)"):gsub("%d", n)), P.v.m.text)
        assert.are.equal(1, rawget(f, "__alpha"))
    end)

    it("the handle says so: not the outermost group's, and not while nothing can be changed", function()
        P.open(DEEP)
        local function tip(expr)
            local g = frameOf(idOf(expr)).grip
            input.Fire(g, "OnEnter")
            local out = P.W.tooltip().lines[1]
            input.Fire(g, "OnLeave")
            return out
        end
        assert.are.equal("Click to select. Drag to move.", tip(n(1)))
        assert.are.equal(P.words.select, tip("top"))
        P.dlg:SetReadOnly(true, P.words.read_only_combat)
        assert.are.equal(P.words.select, tip(n(1)))
        P.dlg:SetReadOnly(false)
        assert.are.equal("Click to select. Drag to move.", tip(n(1)))
    end)

    it(
        "the copy at the pointer speaks as the Summary does: a check's sentence, a group's name and its first one",
        function()
            P.open(
                "buff.battle_shout.up&!cooldown.mortal_strike.ready&(moving|rage.current>30)&!((moving|combat)&rage.current<90)"
            )
            local function copy(expr)
                take(type(expr) == "string" and idOf(expr) or expr)
                mouse.at(mouse.x + 5, mouse.y)
                local text = D.words:GetText()
                mouse.held.RightButton = true
                let()
                mouse.held.RightButton = nil
                return text
            end
            assert.are.equal(P.K.Resolve("{spell:6673} is up"), copy("buff.battle_shout.up"))
            assert.are.equal(P.K.Resolve("{spell:12294} is on cooldown"), copy("!cooldown.mortal_strike.ready"))
            assert.are.equal("Group 1: You are moving, ...", copy("(moving|rage.current>30)"))
            assert.are.equal("Group 2: You are moving, ...", copy("!((moving|combat)&rage.current<90)")) -- its first check is in Group 3
            P.open("moving&(a|b)*3>1")
            assert.are.equal("(a||b)*3>1 is true", (copy("(a|b)*3>1"):gsub("^.-%(", "("))) -- a "|" is no code
            P.add("top", "add_group")
            local new = P.v.m:Rows()
            assert.are.equal(P.words.group:format(1) .. ": You face at least 1 enemy", copy(new[#new - 1].id)) -- all it has
        end
    )

    it("Escape, combat, the window closing: no edit, and Escape leaves the window open", function()
        P.open(DEEP)
        local function begun()
            take(idOf(n(1)))
            over(idOf(n(6)), "below", 1)
            assert.is_truthy((shown()))
        end
        local function over_()
            assert.is_nil(D.list)
            assert.is_false(D.over:IsShown())
            let()
            assert.are.equal(DEEP, P.v.m.text)
            assert.is_nil(P.v.m.selected)
        end
        begun()
        P.W.key("ESCAPE")
        P.wait(0.1)
        over_()
        assert.are.equal("open", P.dlg.status)
        begun()
        P.dlg:SetReadOnly(true, P.words.read_only_combat) -- as AplInput.Watch does when a fight starts
        over_()
        take(idOf(n(1)))
        over(idOf(n(6)), "below", 1)
        assert.is_nil(D.list)
        let()
        P.dlg:SetReadOnly(false)
        begun()
        P.dlg:Close()
        over_()
        assert.are.equal(1, #P.done)
        P.open(DEEP) -- the same list from the pool
        drag(n(1), n(6), "below", 1)
        assert.are.equal((("(2|(3&(4|5)))&6&1&(7|8)"):gsub("%d", n)), P.v.m.text)
    end)

    it("the last check dragged out of a group: the group goes, as with Move into Group", function()
        P.open((("1&(2|(3&4))"):gsub("%d", n)))
        drag(n(2), n(1), "above", 1)
        assert.are.equal((("2&1&(3&4)"):gsub("%d", n)), P.v.m.text)
    end)
end)
