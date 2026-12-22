-- tests/Forever/ui_kit_search_dialog_spec.lua (APL editor plan, lane K3; design 2.5, 8.1 V2-V5, V91): the search pop-up
-- (K.SearchDialog) and its box. Data and callbacks in, one answer out; the box, the chips, the mouse and the keys; names
-- that arrive late; what the caller hands in is never written to. Its layout is ui_layout_spec's.
local contract = require("Forever.helpers.kit_contract")
local input = require("vendor.wowui-harness.input")

local C, W, K, host, log
local function fresh()
    C = contract.new()
    W, K = C.W, C.K
    host = C.host(900, 700, 40, 30)
    log = {}
end
local function done()
    assert.are.same({}, C.H.errors)
end

local function item(key, text, more)
    local t = more or {}
    t.key, t.text = key, text
    return t
end

local WORDS = { accept = "Accept", cancel = "Cancel", none = "No matches", pick = "Pick one." }

describe("the UI kit search dialog", function()
    local groups -- the caller's own tables
    before_each(function()
        fresh()
        groups = {
            {
                label = "Class",
                sub = "Pets",
                items = {
                    item("claw", "Claw"),
                    item("bite", "Bite", { marker = "warning" }),
                    item("ambush", "Ämbush"),
                },
            },
            {
                label = "Racial",
                items = { item("fury", "Blood Fury", { extra = { 1 } }), item("off", "Off", { disabled = true }) },
            },
        }
    end)
    after_each(done)

    -- its box, its list, its chips
    local function parts(dlg)
        local bar, list = dlg.body.children[1], dlg.body.children[2]
        return bar.children[1], list, bar.children[2]
    end

    local function open(more)
        local o = {
            title = "Abilities",
            placeholder = "Search",
            words = WORDS,
            parent = host,
            getGroups = function()
                return groups
            end,
            onAccept = function(r)
                log[#log + 1] = "accept " .. r.key .. " " .. r.item.text
            end,
            onCancel = function(how)
                log[#log + 1] = "cancel " .. how
            end,
        }
        for k, v in pairs(more or {}) do
            o[k] = v or nil
        end
        local dlg = K.SearchDialog.Open(o)
        W.settle()
        return dlg
    end

    -- the rows the list has, in order
    local function rows(dlg)
        local _, list = parts(dlg)
        local out = {}
        for i, r in ipairs(list.rows) do
            out[i] = r.header and "[" .. r.text .. "]" or r.key
        end
        return table.concat(out, " ")
    end

    local function frame(dlg, key)
        local _, list = parts(dlg)
        for _, f in ipairs(list.frames) do
            if f:IsVisible() and f.row.key == key then
                return f
            end
        end
        error("no row " .. tostring(key))
    end

    local function enter(dlg, text) -- types it in the box, the caret at its end
        local box = parts(dlg)
        box.edit:SetFocus()
        W.type(text)
        W.settle()
    end

    local function press(dlg, key)
        for _, b in ipairs(dlg.buttons) do
            if b.key == key then
                input.Click(b.widget.button.frame)
                return b.widget
            end
        end
    end

    it("hands back the key and the item, once; a row off, a header or nothing picked is no answer", function()
        C.sealed(function()
            local dlg = open()
            assert.are.equal("[Class] claw bite ambush [Racial] fury off", rows(dlg))
            press(dlg, "accept")
            assert.are.same({ "open", "" }, { dlg.status, dlg.query })
            assert.is_nil(dlg:GetResult())
            input.Click(frame(dlg, "off"))
            assert.is_nil(dlg.selected)
            input.Click(frame(dlg, "fury"))
            assert.are.equal("fury", dlg.selected)
            local r = dlg:GetResult()
            assert.are.same({ "fury", { 1 } }, { r.key, r.item.extra })
            r.item.extra[1] = "mine now" -- a copy
            assert.are.equal("Bite", dlg:GetItem("bite").text)
            press(dlg, "accept")
            assert.are.same({}, { dlg.status, dlg.selected, dlg.query, dlg.how, dlg:GetResult() })
        end, { host }, { groups = groups })
        assert.are.same({ "accept fury Blood Fury" }, log)
    end)

    it("tells why Accept is off while nothing is picked", function()
        local dlg = open()
        local b = press(dlg, "accept")
        assert.are.equal("Pick one.", b.reason)
        input.Click(frame(dlg, "claw"))
        assert.is_nil(b.reason)
        dlg:Close()
    end)

    it("ends in one cancel on every other way out; a press on the dimmed area is none", function()
        C.sealed(function()
            press(open(), "cancel")
            open()
            W.key("ESCAPE")
            local dlg = open()
            input.Fire(dlg.overlay, "OnMouseDown", "LeftButton")
            assert.are.equal("open", dlg.status)
            input.Click(dlg.shell.x)
            open():Close("mine")
        end, { host })
        assert.are.same({ "cancel cancel", "cancel escape", "cancel close", "cancel mine" }, log)
    end)

    it("covers its parent only (V91), and the player keeps the keys until the box is clicked", function()
        local outer = K.Dialog.Open({ title = "Under", parent = host, width = 700, height = 600 })
        local dlg = open({ parent = outer })
        local a, b = W.rect(dlg.overlay), W.rect(outer.frame)
        assert.are.same({ b.left, b.top, b.width, b.height }, { a.left, a.top, a.width, a.height })
        assert.is_nil(W.focus())
        assert.is_true(W.key("W").game)
        W.key("ESCAPE")
        assert.are.same({ "cancel escape" }, log)
        assert.are.equal("open", outer.status)
        open({ parent = outer })
        outer:Close()
        assert.are.same({ "cancel escape", "cancel host_closed" }, log)
    end)

    it("searches as you type, in its groups and their order; an empty group goes, nothing left says so", function()
        local dlg = open()
        enter(dlg, "B")
        assert.are.equal("[Class] bite ambush [Racial] fury", rows(dlg))
        assert.are.equal("B", dlg.query)
        enter(dlg, "lo")
        assert.are.equal("[Racial] fury", rows(dlg))
        enter(dlg, "x")
        local _, list = parts(dlg)
        assert.are.equal("", rows(dlg))
        assert.is_true(list.emptyFs:IsVisible())
        assert.are.equal("No matches", list.emptyFs:GetText())
        dlg:Close()
    end)

    it("flat: no headers; the caller's order, or by shown name, and a search keeps it", function()
        local items = { item("c", "Ca"), item("a", "Äa"), item("b", "Ba") }
        local dlg = open({ getGroups = false, items = items })
        assert.are.equal("c a b", rows(dlg))
        dlg:Close()
        dlg = open({
            getGroups = false,
            sort = "label",
            getItems = function()
                return items
            end,
        })
        assert.are.equal("a b c", rows(dlg))
        enter(dlg, "a")
        assert.are.equal("a b c", rows(dlg))
        dlg:Close()
    end)

    it("in groups: the groups sorted, then their items; the caller's filter", function()
        local dlg = open({
            groupSort = function(a, b)
                return a.label > b.label
            end,
            itemSort = "label",
            filter = function(i)
                return i.key ~= "claw"
            end,
        })
        assert.are.equal("[Racial] fury off [Class] ambush bite", rows(dlg))
        dlg:Close()
    end)

    it("the caller's own search answers in the shape of its data", function()
        local asked = {}
        local dlg = open({
            search = function(q)
                asked[#asked + 1] = q
                return { { label = "Found", items = { item("z", "Not like the query") } } }
            end,
        })
        enter(dlg, "q")
        assert.are.equal("[Found] z", rows(dlg))
        input.Click(parts(dlg).clear.frame)
        assert.are.equal("[Class] claw bite ambush [Racial] fury off", rows(dlg))
        assert.are.same({ "q" }, asked)
        dlg:Close()
    end)

    it("chips narrow the list beside the query", function()
        local function marked(i)
            return i.marker ~= nil
        end
        local dlg = open({
            chips = { { key = "all", text = "All" }, { key = "marked", text = "Marked", match = marked } },
        })
        local _, _, chips = parts(dlg)
        assert.are.equal("all", chips.value)
        input.Click(chips.buttons[2])
        assert.are.equal("[Class] bite", rows(dlg))
        enter(dlg, "cl")
        assert.are.equal("", rows(dlg))
        input.Click(chips.buttons[1])
        assert.are.equal("[Class] claw", rows(dlg))
        dlg:Close()
    end)

    it("Up and Down move the pick while the box has the keys, over headers and rows off; Enter takes it", function()
        local dlg = open({ selected = "ambush" })
        assert.is_true(W.key("DOWN").game) -- not in the box: the player's
        assert.are.equal("ambush", dlg.selected)
        parts(dlg).edit:SetFocus()
        W.key("DOWN")
        assert.are.equal("fury", dlg.selected)
        W.key("DOWN")
        assert.are.equal("fury", dlg.selected)
        W.key("UP")
        W.key("ENTER")
        assert.are.same({ "accept ambush Ämbush" }, log)
    end)

    it(
        "Enter with nothing picked changes nothing; a pick the search hides is no pick; Escape leaves the box first",
        function()
            local dlg = open()
            input.Click(frame(dlg, "claw"))
            enter(dlg, "bite")
            assert.is_nil(dlg.selected)
            W.key("ENTER")
            assert.are.equal("open", dlg.status)
            W.key("ESCAPE")
            assert.are.equal("open", dlg.status)
            W.key("ESCAPE")
            assert.are.same({ "cancel escape" }, log)
        end
    )

    it("a double click takes the row; not while the dialog is read only", function()
        local dlg = open({ selected = "bite" })
        dlg:SetReadOnly(true, "Read-only in combat.")
        input.Fire(frame(dlg, "bite"), "OnDoubleClick", "LeftButton")
        assert.are.equal("open", dlg.status)
        dlg:SetReadOnly(false)
        input.Fire(frame(dlg, "bite"), "OnDoubleClick", "LeftButton")
        assert.are.same({ "accept bite Bite" }, log)
    end)

    it("keeps its size: the list has what the rest leaves, less under a notice", function()
        local dlg = open({ selected = "bite" })
        local size = { dlg.frame:GetWidth(), dlg.frame:GetHeight() }
        local _, list = parts(dlg)
        local function gap()
            return W.rect(dlg.foot.frame).top - W.rect(list.frame).bottom
        end
        local before = list.frame:GetHeight()
        assert.are.equal(K.Space("l"), gap())
        dlg:SetNotice("One line more")
        W.settle()
        assert.are.equal(K.Space("l"), gap())
        assert.is_true(list.frame:GetHeight() < before)
        assert.are.same(size, { dlg.frame:GetWidth(), dlg.frame:GetHeight() })
        assert.are.equal("bite", dlg.selected)
        dlg:Close()
    end)

    it("draws the rows in view alone, from its first layout on", function()
        local items = {}
        for i = 1, 500 do
            items[i] = item(i, "Row " .. i)
        end
        local dlg = open({ getGroups = false, items = items })
        local _, list = parts(dlg)
        assert.is_true(#list.frames <= list.frame:GetHeight() / K.Theme.size.row + 2)
        dlg:Close()
    end)

    it("another text or chip starts at the top; a name that comes late leaves the list where it is", function()
        local items = {}
        for i = 1, 400 do
            items[i] = item(i, i == 400 and "{spell:9}" or "Row " .. i)
        end
        C.H.ns.Facade.C_Spell.GetSpellInfo = function() end
        local dlg = open({
            getGroups = false,
            items = items,
            selected = 399,
            chips = { { key = "all", text = "All" }, { key = "same", text = "Same" } },
        })
        local _, list, chips = parts(dlg)
        local low = list.scroll
        assert.is_true(low > 0)
        C.H.Fire("SPELL_DATA_LOAD_RESULT", 9, true)
        C.H.RunTimers(C.env.GetTime() + 1)
        assert.are.equal(low, list.scroll)
        enter(dlg, "9")
        W.settle()
        assert.are.same({ 0, 399 }, { list.scroll, dlg.selected }) -- picked still, but the first match shows
        enter(dlg, "")
        input.Fire(list.bar, "OnValueChanged", 100)
        input.Click(chips.buttons[2])
        W.settle()
        assert.are.equal(0, list.scroll)
        dlg:Close()
    end)

    it("closed, it has no item to give, and a late name's timer does nothing", function()
        C.H.ns.Facade.C_Spell.GetSpellInfo = function() end
        local asked = 0
        local dlg = open({
            getGroups = false,
            getItems = function()
                asked = asked + 1
                return { item("a", "{spell:3}") }
            end,
        })
        assert.are.equal("a", dlg:GetItem("a").key)
        C.H.Fire("SPELL_DATA_LOAD_RESULT", 3, true)
        dlg:Close()
        C.H.RunTimers(C.env.GetTime() + 1)
        assert.are.equal(1, asked)
        assert.is_nil(dlg:GetItem("a"))
        assert.are.same({}, C.H.errors)
    end)

    it("the grid shows squares, their help, and under them the name of the pick", function()
        local dlg = open({
            getGroups = false,
            layout = "grid",
            cellSize = 40,
            items = { item(1, "First", { icon = 11 }), item(2, "Second", { icon = 12, tip = "Its own" }) },
            itemTip = function(i)
                return { title = "Icon " .. i.key, kind = "Sample" } -- an info entry: its kind is a line too
            end,
        })
        for key, said in pairs({ "Icon 1", "Its own" }) do
            input.Fire(frame(dlg, key), "OnEnter")
            local line = W.tooltip().lines[1]
            assert.are.equal(said, type(line) == "table" and (line.text or line[1]) or line)
            assert.are.equal(key == 1 and 2 or 1, #W.tooltip().lines)
            input.Fire(frame(dlg, key), "OnLeave")
        end
        local _, list = parts(dlg)
        local high = list.frame:GetHeight()
        input.Click(frame(dlg, 2))
        W.settle()
        assert.are.equal("Second", dlg.body.children[3].fs:GetText())
        assert.are.equal(high, list.frame:GetHeight())
        dlg:Close()
    end)

    it("finds a spell by its name, and one whose name comes late once it is there", function()
        local known, asked, spell = { "Zeal" }, {}, C.H.ns.Facade.C_Spell
        spell.GetSpellInfo = function(id)
            return known[id] and { name = known[id], iconID = 1 } or nil
        end
        spell.RequestLoadSpellData = function(id)
            asked[#asked + 1] = id
        end
        local dlg = open({
            getGroups = false,
            items = { item("a", "{spell:1}"), item("b", "{spell:2} (b)") },
            sort = "label",
        })
        assert.are.same({ 2 }, asked)
        assert.are.equal("b a", rows(dlg)) -- its number comes first
        enter(dlg, "ze")
        assert.are.equal("a", rows(dlg))
        input.Click(parts(dlg).clear.frame)
        enter(dlg, "zy")
        assert.are.equal("", rows(dlg))
        known[2] = "Zygote"
        C.H.Fire("SPELL_DATA_LOAD_RESULT", 2, true)
        C.H.RunTimers(C.env.GetTime() + 1)
        assert.are.equal("b", rows(dlg))
        input.Click(parts(dlg).clear.frame)
        assert.are.equal("a b", rows(dlg))
        dlg:Close()
        for _, how in ipairs({ "accept", "cancel" }) do -- closed before a name came: it waits no more
            dlg = open({ getGroups = false, items = { item("c", "{spell:3}") } })
            assert.is_true(K.Waiting())
            enter(dlg, "")
            parts(dlg).edit:GetScript("OnArrowPressed")(parts(dlg).edit, "DOWN")
            dlg:Press(how)
            assert.is_false(K.Waiting(), how)
        end
    end)

    it("two items with one key are the caller's mistake: it ends once, as an error", function()
        assert.is_nil(open({ getGroups = false, items = { item("a", "A"), item("a", "B") } }))
        assert.are.same({ "cancel error" }, log)
        assert.is_truthy(tostring(C.H.errors[1]):find("two rows have the key a", 1, true))
        C.H.errors[1] = nil
        local dlg = open()
        assert.are.equal("open", dlg.status)
        dlg:Close()
    end)

    it("opened and closed again and again: nothing left out, no new frame", function()
        local function round()
            local dlg = open({ chips = { { key = "all", text = "All" } }, selected = "fury" })
            enter(dlg, "b")
            dlg:Close()
            C.H.RunTimers(C.env.GetTime() + 1)
        end
        round()
        local n, live = #W.host.frames, {}
        for k, v in pairs(K.live) do
            live[k] = v
        end
        for _ = 1, 20 do
            round()
        end
        assert.are.equal(n, #W.host.frames)
        assert.are.same(live, K.live)
    end)
end)

describe("the UI kit search box", function()
    before_each(fresh)
    after_each(done)

    local function box(o)
        local w = C.AceGUI:Create("HekiliKitInput")
        w.frame:SetParent(host)
        w.frame:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
        w.frame:Show()
        w:SetOptions(o)
        w:SetWidth(200)
        W.settle()
        return w
    end

    it("has a magnifier, no issue slot, and an x while it holds a text", function()
        local w = box({ search = true, placeholder = "Search" })
        assert.are.equal(K.Theme.size.control, w.frame:GetHeight())
        assert.is_true(w.lens:IsVisible())
        assert.is_false(w.clear.frame:IsVisible())
        local lens, edit = W.rect(w.lens), W.rect(w.edit)
        assert.is_true(lens.right < edit.left)
        assert.are.equal(edit.left, W.rect(w.placeFs).left)
        w.edit:SetFocus()
        W.type("ab")
        assert.is_true(w.clear.frame:IsVisible())
        assert.is_true(W.rect(w.edit).right <= W.rect(w.clear.frame).left)
        assert.is_true(W.rect(w.clear.frame).right <= W.rect(w.box).right)
    end)

    it("its x empties it, tells the caller once, and leaves the keys where they were", function()
        local told = {}
        local w = box({
            search = true,
            value = "ab",
            onChange = function(t)
                told[#told + 1] = t
            end,
        })
        w.edit:SetFocus()
        input.Click(w.clear.frame)
        assert.are.same({ "", { "" } }, { w.value, told })
        assert.are.equal(w.edit, W.focus())
        assert.is_false(w.clear.frame:IsVisible())
        w:SetValue("cd")
        w:ClearFocus()
        input.Click(w.clear.frame)
        assert.is_nil(W.focus())
        w:SetValue("cd")
        w:SetDisabled(true)
        input.Click(w.clear.frame)
        assert.are.equal("cd", w.value)
    end)

    it("keeps the keys for a click in its own bar alone (the client asks HasStickyFocus)", function()
        local w = box({ search = true })
        local over
        W.set("IsMouseOver", function(f)
            return f == over
        end)
        assert.is_falsy(w.edit:HasStickyFocus())
        over = host -- what the box stands in
        assert.is_true(w.edit:HasStickyFocus())
        w:SetOptions({})
        assert.is_falsy(w.edit:HasStickyFocus())
    end)
end)
