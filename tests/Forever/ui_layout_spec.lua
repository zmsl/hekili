-- tests/Forever/ui_layout_spec.lua (APL editor plan, lane H2; design §8.3, V30-V41, V43, V87, V90): the layout rules on
-- the kit's gallery page and dialogs (tests/Forever/helpers/layout_checks.lua), each check first shown red on a planted
-- fault. The resize sweeps are in ui_layout_sweep_spec.lua.
local L = require("Forever.helpers.layout_checks")
local gallery = require("Forever.helpers.layout_gallery")
local NAMES = dofile("tests/Forever/fixtures/spell_client_names.lua")

local function clean(bad, n, floor)
    assert.are.same({}, bad)
    assert.is_true(n > (floor or 0), "the check compared nothing")
end

-- moves `frame` by (dx, dy) through its own anchor; returns the undo
local function move(frame, dx, dy)
    local p, rel, rp, x, y = frame:GetPoint(1)
    frame:SetPoint(p, rel, rp, x + dx, y + dy)
    return function()
        frame:SetPoint(p, rel, rp, x, y)
    end
end

local function resize(frame, dw, dh)
    local w, h = frame:GetWidth(), frame:GetHeight()
    frame:SetSize(w + dw, h + dh)
    return function()
        frame:SetSize(w, h)
    end
end

local function form(G)
    return L.card(G.page, "Form")
end

-- the Form card's rows: choice, two inputs (the second with an action), slider (advanced), toggle
local function row(G, i)
    return form(G).children[i]
end

describe("the layout checks see a planted fault", function()
    local G
    setup(function()
        G = gallery.open({ width = 658 })
    end)

    -- check(C, G) is green, plant(G) makes it red with `want` in a line, and the undo makes it green again
    local function planted(what, check, plant, want)
        it(what, function()
            local function run()
                local C = L.new(G.W, G.K)
                check(C, G)
                return C.bad, C.n
            end
            clean(run())
            local undo = plant(G)
            local bad = run()
            undo()
            local said = table.concat(bad, "\n")
            assert.is_truthy(said:find(want, 1, true), "not reported: " .. want .. "\ngot: " .. said)
            clean(run())
        end)
    end

    local function on(check, title)
        return function(C, g)
            C[check](L.card(g.page, title))
        end
    end

    planted("V30 a child off its card's left inset", on("cardInsets", "Toggles"), function(g)
        return move(L.card(g.page, "Toggles").children[2].frame, -3, 0)
    end, "left inset")
    planted("V30 a child past its card's right inset", on("cardInsets", "Sliders"), function(g)
        return resize(L.card(g.page, "Sliders").children[5].frame, 3, 0)
    end, "right inset")
    planted("V30 a card's title off the padding", on("cardInsets", "Toggles"), function(g)
        local title = L.card(g.page, "Toggles").title
        return move(title, 4, 0)
    end, "title left inset")
    planted("V30 an action past its card's right inset", on("cardInsets", "Toggles"), function(g)
        return move(L.card(g.page, "Toggles").action.frame, 6, 0)
    end, "action right inset")
    planted("V30 an action on its card's bevel", on("cardInsets", "Toggles"), function(g)
        return move(L.card(g.page, "Toggles").action.frame, 0, 6)
    end, "action under the bevel")
    planted("V30 an action on its card's first row", on("cardInsets", "Toggles"), function(g)
        return move(L.card(g.page, "Toggles").action.frame, 0, -24)
    end, "action over the first row")
    planted("V30 a title away from the first row", on("cardInsets", "Icon grid"), function(g)
        return move(L.card(g.page, "Icon grid").title, 0, 3)
    end, "first row under the title")
    planted("V30 a footer off the padding", on("cardInsets", "Cut body"), function(g)
        return move(L.card(g.page, "Cut body").footer.frame, 3, 0)
    end, "footer left inset")
    planted("V30 an info icon past its edge", on("cardInsets", "Form"), function(g)
        return move(form(g).infoIcon.frame, 6, 0)
    end, "info icon right edge")
    planted("V32 a fold sign off the padding", on("header", "Form"), function(g)
        return move(form(g).chevron.frame, 3, 0)
    end, "fold sign left edge")
    planted("V32 a title away from its fold sign", on("header", "Form"), function(g)
        return move(form(g).title, 3, 0)
    end, "title left edge")

    local function toggleParts(C, g)
        C.parts(L.card(g.page, "Toggles").children[2])
    end
    planted("V41 a toggle's name over its box", toggleParts, function(g)
        return move(L.card(g.page, "Toggles").children[2].label, -14, 0)
    end, "its label overlaps its cb")
    planted("V41 a slider's bar short of its box", function(C, g)
        C.parts(row(g, 4))
    end, function(g)
        return resize(row(g, 4).slider, -3, 0)
    end, "gap before its box")
    planted("V41 a slider's bar over its box", function(C, g)
        C.parts(row(g, 4))
    end, function(g)
        return resize(row(g, 4).slider, 12, 0)
    end, "its slider overlaps its box")

    for _, f in ipairs({
        { "HekiliKitSlider", "a slider's value box", "box" },
        { "HekiliKitChoice", "a drop-down", "dd" },
    }) do
        local function loose(g)
            return L.find(g.page, function(w)
                return w.type == f[1] and not w.form and w.oneLine
            end)
        end
        planted("V41 " .. f[2] .. " off its field's right edge, outside a form", function(C, g)
            C.parts(loose(g))
        end, function(g)
            return resize(loose(g)[f[3]].frame, -4, 0)
        end, "control right edge")
    end

    planted("a loose field of a type nobody registered is named too, not a crash", function(C, g)
        C.parts(g.loose or L.find(g.page, function(w)
            return w.type == "HekiliKitSlider" and not w.form and w.oneLine
        end))
    end, function(g)
        g.loose = L.find(g.page, function(w)
            return w.type == "HekiliKitSlider" and not w.form and w.oneLine
        end)
        g.loose.type = "TestSelect"
        return function()
            g.loose.type, g.loose = "HekiliKitSlider", nil
        end
    end, "unknown field type TestSelect")

    planted("V87 a wider column gap", on("gaps", "Toggles"), function(g)
        return move(L.card(g.page, "Toggles").children[3].frame, 2, 0)
    end, "column gap")
    planted("V87 a card nearer the one above", function(C, g)
        C.gaps(g.page)
    end, function(g)
        return move(L.card(g.page, "Sliders").frame, 0, 3)
    end, "row gap")
    planted("V41 two siblings overlap", on("overlap", "Toggles"), function(g)
        return move(L.card(g.page, "Toggles").children[3].frame, -40, 0)
    end, "overlaps")
    planted("V41 a control out of its row", function(C, g)
        C.overflow(row(g, 2))
    end, function(g)
        return resize(row(g, 2).box, 80, 0)
    end, "box past the right edge")
    planted("V41 a row out of its card", function(C, g)
        C.overflow(row(g, 1), form(g))
    end, function(g)
        return move(row(g, 1).frame, -40, 0)
    end, "past the left edge")
    planted("V90 a cut label", function(C, g)
        C.truncation(row(g, 2))
    end, function(g)
        local label = row(g, 2).label
        local w = label:GetWidth()
        label:SetWidth(10)
        return function()
            label:SetWidth(w)
        end
    end, "label is cut")

    local function formRows(C, g)
        C.form(form(g))
    end
    planted("V31 one row off the rhythm (owner screenshot 2)", formRows, function(g)
        return move(row(g, 3).frame, 0, -6)
    end, "row pitch")
    planted("V31 a taller row", formRows, function(g)
        return resize(row(g, 3).frame, 0, 8)
    end, "row height")
    planted("V33 one control narrower (owner screenshot 2)", formRows, function(g)
        return resize(row(g, 1).dd.frame, -6, 0)
    end, "control right edge")
    planted("V34 a wider label column", formRows, function(g)
        return move(row(g, 2).box, 4, 0)
    end, "control left edge")
    planted("V34 a select field's … away from its drop-down", on("form", "Select and search"), function(g)
        return move(L.card(g.page, "Select and search").children[1].actionIcons[1].frame, 4, 0)
    end, "action")
    planted("V33 a select field narrower than its row", on("form", "Select and search"), function(g)
        return resize(L.card(g.page, "Select and search").children[2].dd.frame, -6, 0)
    end, "HekiliKitSelect Flat control right edge")
    planted("V34 a smaller action", formRows, function(g)
        return resize(row(g, 3).actionIcons[1].frame, -4, -4)
    end, "action width")
    planted("V35 a label stacked over its control (owner screenshot 1)", formRows, function(g)
        local label, box = move(row(g, 2).label, 0, 12), move(row(g, 2).box, -200, -20)
        return function()
            label()
            box()
        end
    end, "label beside its control")
    planted("V31 an issue line over its control", formRows, function(g)
        return move(row(g, 3).issueFs, 0, 12)
    end, "issue line under the control band")
    planted("V36 a label off the shared edge", formRows, function(g)
        return move(row(g, 3).label, 5, 0)
    end, "label left edge")
    planted("V36 a label off centre", formRows, function(g)
        return move(row(g, 5).label, 0, -5)
    end, "label centred")
    -- the code box of many lines: its row is as high as the box, the hint's line and the issue slot
    local function codeRow(g)
        return L.card(g.page, "Info and code").children[3]
    end
    planted("V31 a code box higher than its row was laid out for", on("form", "Info and code"), function(g)
        return resize(codeRow(g).box, 0, 14)
    end, "HekiliKitCode Many lines row height")
    planted("V41 a code box over the line of its hint", function(C, g)
        C.parts(codeRow(g))
    end, function(g)
        codeRow(g).hintFs:SetText("Up")
        local undo = move(codeRow(g).hintFs, 0, 10)
        return function()
            undo()
            codeRow(g).hintFs:SetText("")
        end
    end, "its box overlaps its hintFs")
    planted("V32 a lower header bar", on("header", "Form"), function(g)
        return resize(form(g).bar, 0, -4)
    end, "header bar height")
    planted("V30 a card padded less than its backdrop's inset", on("cardInsets", "Toggles"), function(g)
        local card = L.card(g.page, "Toggles")
        local style = card.style
        card.style = g.K.MergeStyle(style, { padding = 1 })
        return function()
            card.style = style
        end
    end, "under the backdrop's inset")
    planted("V32 a fold sign off centre", on("header", "Form"), function(g)
        return move(form(g).chevron.frame, 0, -4)
    end, "fold sign centred")
    planted("V90 a cut body without its fade", on("cut", "Cut body"), function(g)
        local fade = L.card(g.page, "Cut body").fade
        fade:Hide()
        return function()
            fade:Show()
        end
    end, "fade shown without a cut")
    planted("V90 a cut body higher than its lines", on("cut", "Cut body"), function(g)
        return resize(L.card(g.page, "Cut body").view, 0, 14)
    end, "cut body height")

    planted("a field type nobody registered is named, not a crash", function(C, g)
        C.all(form(g))
        C.snapshot(form(g))
    end, function(g)
        local field = row(g, 1)
        field.type = "TestSelect"
        return function()
            field.type = "HekiliKitChoice"
        end
    end, "unknown field type TestSelect")

    it("a caller registers its own field type", function()
        local field = row(G, 1)
        L.register("TestSelect", {
            parts = { "label", "issueFs", "dd" },
            control = function(W, w)
                return W.rect(w.dd.frame)
            end,
        })
        field.type = "TestSelect"
        local C = L.new(G.W, G.K)
        C.all(form(G))
        field.type = "HekiliKitChoice"
        L.register("TestSelect", nil)
        clean(C.bad, C.n)
    end)

    it("an input's preview square is part of its control", function()
        local field = row(G, 2)
        local function run()
            local C = L.new(G.W, G.K)
            C.all(form(G))
            return C.bad, C.n
        end
        field:SetPreview(function()
            return 134400
        end)
        G.K.RelayoutAll()
        G.settle()
        assert.is_true(field.previewTex:IsShown())
        clean(run())
        local undo = move(field.previewTex, 2, 0)
        local said = table.concat(run(), "\n")
        undo()
        field:SetPreview(nil)
        G.K.RelayoutAll()
        G.settle()
        assert.is_truthy(said:find("control left edge", 1, true), said)
        clean(run())
    end)

    it("V39 nothing moves when an issue shows, hides, or a tooltip is added", function()
        local C = L.new(G.W, G.K)
        local field = row(G, 2)
        local function diffAround(change)
            local before = C.snapshot(G.page)
            change()
            G.K.RelayoutAll()
            G.settle()
            return L.diff(before, C.snapshot(G.page))
        end
        assert.are.same(
            {},
            diffAround(function()
                field:SetIssue("A name is needed.")
            end)
        )
        assert.are.same(
            {},
            diffAround(function()
                field:SetIssue(nil)
                field:SetTooltip("Help.")
            end)
        )
        -- planted: a row that grows for its issue
        local height = field.FormHeight
        field.FormHeight = function(self)
            return height(self) + (self.issue and 16 or 0)
        end
        local moved = diffAround(function()
            field:SetIssue("A name is needed.")
        end)
        field.FormHeight = height
        assert.is_true(#moved > 0, "the planted jump was not seen")
        field:SetIssue(nil)
        -- planted: a box that shifts inside its row for an issue, the row staying put
        local place = field.LeafPlace
        field.LeafPlace = function(self, x, w, h)
            place(self, x + (self.issue and 2 or 0), w, h)
        end
        moved = diffAround(function()
            field:SetIssue("A name is needed.")
        end)
        field.LeafPlace = place
        assert.is_truthy(table.concat(moved, "\n"):find("control left", 1, true), "the shifted box was not seen")
    end)
end)

describe("V39 a fold moves only what is below it", function()
    local function folded(plant)
        local G = gallery.open({ width = 658 })
        local card = form(G)
        if plant then
            plant(G)
        end
        return L.fold(G.W, G.K, G.page, card, G.settle), G, card
    end

    it("the cards below move up by exactly what the card lost, and the header stays the theme's", function()
        local r = folded()
        assert.are.same({}, r.wrong)
        assert.are.same({}, r.bad)
        assert.are.same({}, r.reopened)
        assert.is_true(r.moved > 10)
    end)

    it("planted: an issue mark of the wrong size on the folded bar is seen", function()
        local _, G, card = folded()
        card:SetCollapsed(true)
        G.settle()
        card.mark:SetSize(8, 8)
        local C = L.new(G.W, G.K)
        C.header(card)
        assert.is_truthy(table.concat(C.bad, "\n"):find("issue mark size", 1, true))
    end)

    it("planted: a folded summary that ends away from the issue mark is seen", function()
        local _, G, card = folded()
        card:SetCollapsed(true)
        G.settle()
        local C = L.new(G.W, G.K)
        C.header(card)
        clean(C.bad, C.n)
        local undo = resize(card.summaryFs, 5, 0)
        C.header(card)
        undo()
        assert.is_truthy(table.concat(C.bad, "\n"):find("summary right edge", 1, true))
    end)

    it("planted: a title that moves only when folded is seen", function()
        local r = folded(function(G)
            local card = form(G)
            local was = card.ArrangeBar
            card.ArrangeBar = function(self, ...)
                was(self, ...)
                if self.collapsed then
                    move(self.title, 6, 0)
                end
            end
        end)
        assert.is_truthy(table.concat(r.bad, "\n"):find("title left edge", 1, true))
    end)

    it("planted: a card that does not open back to where it was is seen", function()
        local r = folded(function(G)
            local card = form(G)
            local was, folds = card.Arrange, 0
            card.Arrange = function(self, width, height)
                was(self, width, height)
                folds = folds + (self.collapsed and 1 or 0)
                if folds > 0 and not self.collapsed then
                    move(self.children[1].frame, 0, -2)
                end
            end
        end)
        assert.are.same({}, r.wrong) -- the fold itself is right
        assert.is_truthy(table.concat(r.reopened, "\n"):find("top", 1, true))
    end)

    it("planted: a fold that also shifts a card above is seen", function()
        local r = folded(function(G)
            local card = form(G)
            local set = card.SetCollapsed
            card.SetCollapsed = function(self, on)
                set(self, on)
                move(L.card(G.page, "Toggles").frame, 0, 2)
            end
        end)
        assert.is_true(#r.wrong > 0)
    end)
end)

describe("the gallery page keeps the layout rules", function()
    local variants = {
        ["at 658"] = { width = 658 },
        ["at 920"] = { width = 920 },
        ["at 1200"] = { width = 1200 },
        ["without advanced settings"] = { advanced = false, width = 658 },
    }
    for _, locale in ipairs(gallery.LOCALES) do
        for _, px in ipairs({ 1, 0.64 }) do
            variants[locale .. " px " .. px] = { locale = locale, px = px }
        end
    end
    for what, o in pairs(variants) do
        it(what, function()
            local G = gallery.open(o)
            clean(L.new(G.W, G.K).all(G.page))
        end)
    end

    it("catches a 2 px fault at px 0.64 too", function()
        local G = gallery.open({ px = 0.64, width = 658 })
        move(row(G, 2).box, 2, 0)
        local C = L.new(G.W, G.K)
        C.form(form(G))
        assert.is_truthy(table.concat(C.bad, "\n"):find("control left edge", 1, true))
    end)

    it("a toggle's image sits level with its check box, in a one-line and a two-line grid row", function()
        for _, long in ipairs({ false, true }) do
            local G = gallery.open({ long = long, width = 658 })
            local w = L.find(G.page, function(w)
                return w.type == "HekiliKitToggle" and w.imageTex:IsVisible()
            end)
            assert.are.equal(long, w.frame:GetHeight() > 24)
            local box, img = G.W.rect(w.cb.checkbg), G.W.rect(w.imageTex)
            assert.are.same({ box.top, box.bottom }, { img.top, img.bottom })
        end
    end)

    -- Kit fault (found by H2, not fixed: no src change): a form row is the control and the issue slot high whatever
    -- its name; a name of four lines or more runs over the row below. The gallery's "Long text" switch shows it.
    pending("long text: a form row's name stays inside its row (kit fault: the row does not grow past 48)")

    it("long text: everything but that fault", function()
        local G = gallery.open({ long = true, width = 658 })
        local bad = L.new(G.W, G.K).all(G.page)
        local rest, known = {}, 0
        for _, line in ipairs(bad) do
            if line:find("so it has to wrap label past the bottom edge", 1, true) then
                known = known + 1
            else
                rest[#rest + 1] = line
            end
        end
        assert.are.same({}, rest)
        assert.are.equal(13, known) -- the Form card's five rows, two code boxes, the Select card's six rows; 0 once the kit is fixed: drop the pending case then
    end)
end)

-- the numbers V40 compares across languages: each form row's control, from its card, and the row pitch
local function formNumbers(G, card)
    local C, out = L.new(G.W, G.K), {}
    local r = G.W.rect(card.frame)
    for i, w in ipairs(card.children) do
        if w.form then
            local c, rr = C.control(w), G.W.rect(w.frame)
            out[i] = ("%.2f %.2f %.2f %.2f"):format(c.left - r.left, c.right - r.left, rr.top - r.top, rr.height)
        end
    end
    return out
end

describe("V40 the same numbers in every language", function()
    for _, px in ipairs({ 1, 0.64 }) do
        it("form controls, rows and pitch at px " .. px, function()
            local gallery1, translated1, forms, spells = nil, nil, {}, 0
            for _, locale in ipairs(gallery.LOCALES) do
                local G = gallery.open({ locale = locale, px = px, width = 658 })
                local numbers = formNumbers(G, form(G))
                local page, card, names = gallery.translated(G)
                clean(L.new(G.W, G.K).all(page))
                local mine = formNumbers(G, card)
                gallery1, translated1 = gallery1 or numbers, translated1 or mine
                assert.are.same(gallery1, numbers, locale)
                assert.are.same(translated1, mine, locale)
                forms[#forms + 1] = names[1]
                -- the gallery's first spell differs by language (its order), and the fixture need not name it
                local toggle = L.card(G.page, "Toggles").children[4]
                local client = NAMES[tonumber(toggle.rawLabel:match("{spell:(%d+)}"))]
                if client then
                    assert.is_truthy(toggle.label:GetText():find(client[locale], 1, true), locale)
                    spells = spells + (client[locale] ~= client.enUS and 1 or 0)
                end
            end
            -- the languages do differ, in every setting name and in the client's spell names
            for i = 2, #forms do
                assert.are_not.equal(forms[1], forms[i])
            end
            assert.is_true(spells > 0)
        end)
    end
end)

describe("the kit's dialogs keep the layout rules", function()
    local function opened(o)
        local G = gallery.open(o)
        local dialogs = {}
        local open = G.K.Dialog.Open
        G.K.Dialog.Open = function(spec)
            local d = open(spec)
            dialogs[#dialogs + 1] = d
            return d
        end
        local function press(w, name) -- nothing to press: the last one opened
            if w then
                L.find(w, function(k)
                    return k.type == "HekiliKitButton" and k.raw == name
                end):Fire("OnClick")
                G.settle()
            end
            return dialogs[#dialogs]
        end
        return G, press
    end

    local function check(G, dlg)
        local C = L.new(G.W, G.K)
        C.dialog(dlg)
        C.all(dlg.head)
        C.all(dlg.body)
        C.all(dlg.foot)
        clean(C.bad, C.n)
    end

    -- the search pop-up from each field of the Select card: groups, flat rows, a grid of icons, a value it lacks; then with a
    -- row picked, and with no row left
    local SEARCHED = { "Grouped", "Flat", "Icons", "Unknown" }
    local function search(G, press, name)
        local field = L.find(G.page, function(w)
            return w.type == "HekiliKitSelect" and w.form and w.rawLabel:find("^" .. name)
        end)
        field.actionIcons[1]:Fire("OnClick")
        G.settle()
        return press(nil), field
    end
    for _, locale in ipairs(gallery.LOCALES) do
        for _, px in ipairs({ 1, 0.64 }) do
            it(("the search pop-up: %s px %s"):format(locale, px), function()
                local G, press = opened({ locale = locale, px = px })
                local size
                for _, name in ipairs(SEARCHED) do
                    local dlg, field = search(G, press, name)
                    assert.are.equal(field.picker, dlg)
                    local list = dlg.body.children[2]
                    local function look(what)
                        check(G, dlg) -- the list fills what the head and the foot leave: C.dialog's gaps
                        local r = G.W.rect(dlg.frame)
                        size = size or { r.width, r.height }
                        assert.are.same(size, { r.width, r.height }, name .. what)
                    end
                    look(" at first")
                    list:Step(1)
                    G.settle()
                    look(" picked")
                    local box = dlg.body.children[1].children[1]
                    box.edit:SetText("no such name")
                    box.edit:GetScript("OnTextChanged")(box.edit, true)
                    G.settle()
                    assert.are.equal(0, #list.rows, name)
                    look(" with no match")
                    dlg:Close()
                end
            end)
        end
    end

    it("a grid's name line may take two lines: the list gives them up, and takes them back", function()
        local G, press = opened({ long = true })
        local dlg = search(G, press, "Icons")
        local list, line = dlg.body.children[2], dlg.body.children[3]
        local box = dlg.body.children[1].children[1]
        local function look(query, lines)
            box.edit:SetText(query)
            box.edit:GetScript("OnTextChanged")(box.edit, true)
            if lines > 1 then
                list:Step(1)
            end
            G.settle()
            assert.are.equal(lines, line.fs:GetNumLines())
            check(G, dlg)
            return list.fixed
        end
        local high = look("no such name", 1)
        local low = look("", 2)
        assert.is_true(low < high)
        assert.are.equal(high, look("no such name", 1))
        dlg:Close()
    end)

    it("planted: a search pop-up's list a few pixels short is seen", function()
        local G, press = opened({})
        local dlg = search(G, press, "Flat")
        local list = dlg.body.children[2]
        list:SetFixedHeight(list.fixed - 6)
        G.settle()
        local C = L.new(G.W, G.K)
        C.dialog(dlg)
        assert.is_truthy(table.concat(C.bad, "\n"):find("gap above the foot", 1, true))
    end)

    for _, locale in ipairs(gallery.LOCALES) do
        for _, px in ipairs({ 1, 0.64 }) do
            it(("a dialog, one over it, a prompt: %s px %s"):format(locale, px), function()
                local G, press = opened({ locale = locale, px = px })
                local dlg = press(G.page, "Open a dialog")
                check(G, dlg)
                local nested = press(dlg.body, "Open another")
                assert.are_not.equal(dlg, nested)
                check(G, nested)
                nested:Close()
                dlg:Close()
                check(G, press(G.page, "Open a prompt"))
            end)
        end
    end

    it("planted: a part off its inset is seen", function()
        local G, press = opened({})
        local dlg = press(G.page, "Open a dialog")
        move(dlg.body.frame, 3, 0)
        local C = L.new(G.W, G.K)
        C.dialog(dlg)
        assert.is_truthy(table.concat(C.bad, "\n"):find("body left inset", 1, true))
    end)
end)

-- C.spacing is for the editors' windows and the Action Lists tab alone; their own specs hold them to it
describe("the rule of the space up and down sees a planted fault", function()
    local G, AceGUI, root, card, lines, list, fold, rows
    before_each(function()
        G = gallery.open({ width = 658 })
        local K, E = G.K, G.H.ns.AplEditor
        AceGUI = G.H.env.LibStub("AceGUI-3.0")
        local function make(type, parent, style)
            local w = AceGUI:Create(type)
            if style then
                w:SetStyle(style)
            end
            if parent then
                parent:AddChild(w)
            end
            return w
        end
        root = make("HekiliKitPage", nil, E.BLOCKS)
        root.frame:SetPoint("TOPLEFT", G.H.env.UIParent, "TOPLEFT", 0, 0)
        root.frame:Show()
        card = make("HekiliKitCard", root, E.CARD)
        card:SetTitle("Heading")
        lines = make("HekiliKitPage", card, E.LINES)
        for i = 1, 3 do
            make("HekiliKitText", lines):SetText("line " .. i)
        end
        fold = make("HekiliKitCard", root, E.FOLD)
        fold:SetCollapsible(true)
        fold:SetTitle("Folds")
        list = make("HekiliKitList", fold)
        rows = {
            { key = "h", text = "Group", header = true, bare = true },
            { key = "a", text = "A", note = "wrong" },
            { key = "b", text = "B" },
            { key = "c", text = "C" },
            { key = "d", bare = true },
        }
        list:SetOptions({ rows = rows, framed = true, detail = function() end })
        root:SetWidth(400)
        G.settle()
        clean(L.new(G.W, K).spacing(root))
    end)

    for what, o in pairs({
        ["a heading that touches its text"] = {
            function()
                card:SetStyle({ columns = 1, gap = "s" })
            end,
            "Heading heading to its content: 4.00, want 12.00",
        },
        ["lines that stand apart"] = {
            function()
                lines:SetStyle({ gap = "m" })
            end,
            "space over HekiliKitText: 8.00, want 4.00",
        },
        ["content on a card's lower edge"] = {
            function()
                fold:SetStyle({ columns = 1, gap = "m", padding = { "xs", "l", "xs", "l" } })
            end,
            "Folds content to the lower edge: 2.00, want 12.00",
        },
        ["cards that touch"] = {
            function()
                root:SetStyle({ gap = "xs" })
            end,
            "space over HekiliKitCard Folds: 2.00, want 8.00",
        },
        ["a number of a window's own"] = {
            function()
                card:SetStyle({ columns = 1, gap = 12 })
            end,
            "Heading has a number of its own up and down: 12",
        },
        ["room kept for an issue that is not there"] = {
            function()
                rows[2].note = "" -- and the list not told
            end,
            "gap over row 3: 20.00, want 4.00",
        },
    }) do
        it(what, function()
            o[1]()
            G.settle()
            local C = L.new(G.W, G.K)
            C.spacing(root)
            local said = table.concat(C.bad, "\n")
            assert.is_truthy(said:find(o[2], 1, true), said)
        end)
    end
end)
