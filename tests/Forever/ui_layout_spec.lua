-- tests/Forever/ui_layout_spec.lua (APL editor plan, lane H2; design §8.3, V30-V41, V43, V87, V90): the layout rules on
-- the kit's gallery page and dialogs (tests/Forever/helpers/layout_checks.lua), each check first shown red on a planted
-- fault. The resize sweeps are in ui_layout_sweep_spec.lua.
local L = require("Forever.helpers.layout_checks")
local gallery = require("Forever.helpers.layout_gallery")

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
    planted("V36 a label off the shared edge", formRows, function(g)
        return move(row(g, 3).label, 5, 0)
    end, "label left edge")
    planted("V36 a label off centre", formRows, function(g)
        return move(row(g, 5).label, 0, -5)
    end, "label centred")
    planted("V32 a lower header bar", on("header", "Form"), function(g)
        return resize(form(g).bar, 0, -4)
    end, "header bar height")
    planted("V90 a cut body higher than its lines", on("cut", "Cut body"), function(g)
        return resize(L.card(g.page, "Cut body").view, 0, 14)
    end, "cut body height")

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
    end)
end)

describe("V39 a fold moves only what is below it", function()
    local function folded(plant)
        local G = gallery.open({ width = 658 })
        local C = L.new(G.W, G.K)
        local card = form(G)
        if plant then
            plant(G)
        end
        local before = C.snapshot(G.page)
        local top, height = G.W.rect(card.frame).top - G.W.rect(G.page.frame).top, card.frame:GetHeight()
        card:SetCollapsed(true)
        G.settle()
        local after = C.snapshot(G.page)
        local delta = height - G.K.Theme.size.header
        local inCard, wrong, moved = {}, {}, 0
        L.walk(card, function(w)
            inCard[w] = true
        end)
        local byWidget = {}
        for _, e in ipairs(after) do
            byWidget[e.w] = e
        end
        for _, a in ipairs(before) do
            local b = byWidget[a.w]
            if not inCard[a.w] and a.w ~= G.page then
                local shift = a.top > top and delta or 0
                moved = moved + (shift > 0 and 1 or 0)
                if not b or math.abs(a.top - shift - b.top) > 0.01 or a.left ~= b.left or a.width ~= b.width then
                    wrong[#wrong + 1] = a.what
                end
            end
        end
        C.header(card)
        return wrong, moved, C.bad, G
    end

    it("the cards below move up by exactly what the card lost, and the header stays the theme's", function()
        local wrong, moved, bad = folded()
        assert.are.same({}, wrong)
        assert.are.same({}, bad)
        assert.is_true(moved > 10)
    end)

    it("planted: a fold that also shifts a card above is seen", function()
        local wrong = folded(function(G)
            local card = form(G)
            local set = card.SetCollapsed
            card.SetCollapsed = function(self, on)
                set(self, on)
                move(L.card(G.page, "Toggles").frame, 0, 2)
            end
        end)
        assert.is_true(#wrong > 0)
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
        assert.are.equal(5, known) -- the Form card's five rows; 0 once the kit is fixed: drop the pending case then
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

-- the four longest one-line labels the language has, at most 40 characters (memory settings-label-style)
local function longest(H)
    local list, seen = {}, {}
    for key, v in pairs(H.env.LibStub("AceLocale-3.0"):GetLocale("Hekili")) do
        v = v == true and key or v
        if type(v) == "string" and not v:find("[\n%%|{]") and not seen[v] then
            local chars = select(2, v:gsub("[^\128-\191]", ""))
            if chars <= 40 then
                seen[v] = chars
                list[#list + 1] = v
            end
        end
    end
    table.sort(list, function(a, b)
        if seen[a] ~= seen[b] then
            return seen[a] > seen[b]
        end
        return a < b
    end)
    return { list[1], list[2], list[3], list[4] }
end

-- a form as the editors will build one, its names in the client's language
local function translated(G)
    local names = longest(G.H)
    local host = G.H.env.CreateFrame("Frame", nil, G.H.env.UIParent)
    host:SetPoint("TOPLEFT", G.H.env.UIParent, "TOPLEFT", 0, 0)
    host:SetSize(1400, 20000)
    host:Show()
    local page = G.AceGUI:Create("HekiliKitPage")
    page.frame:SetParent(host)
    page.frame:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
    page.frame:Show()
    local card = G.AceGUI:Create("HekiliKitCard")
    card:SetStyle({ columns = 1, gap = 0 })
    page:AddChild(card)
    local input = G.AceGUI:Create("HekiliKitInput")
    input:SetOptions({ label = names[1], value = "1", actions = { { text = "{ }", tip = "Edit" } } })
    card:AddChild(input)
    for i, t in ipairs({ "HekiliKitChoice", "HekiliKitSlider", "HekiliKitToggle" }) do
        local f = G.AceGUI:Create(t)
        f:SetLabel(names[i + 1])
        if t == "HekiliKitChoice" then
            f:SetList({ a = names[1] }, { "a" })
        elseif t == "HekiliKitSlider" then
            f:SetSliderValues(0, 10, 1)
        end
        f:SetForm(true)
        card:AddChild(f)
    end
    page:SetWidth(658)
    G.settle()
    return page, card, names
end

describe("V40 the same numbers in every language", function()
    for _, px in ipairs({ 1, 0.64 }) do
        it("form controls, rows and pitch at px " .. px, function()
            local gallery1, translated1, texts = nil, nil, {}
            for _, locale in ipairs(gallery.LOCALES) do
                local G = gallery.open({ locale = locale, px = px, width = 658 })
                local numbers = formNumbers(G, form(G))
                local page, card, names = translated(G)
                clean(L.new(G.W, G.K).all(page))
                local mine = formNumbers(G, card)
                gallery1, translated1 = gallery1 or numbers, translated1 or mine
                assert.are.same(gallery1, numbers, locale)
                assert.are.same(translated1, mine, locale)
                -- the languages do differ: their names, and the client's spell name on a gallery toggle
                texts[#texts + 1] = names[1] .. "/" .. L.card(G.page, "Toggles").children[4].label:GetText()
            end
            for i = 2, #texts do
                assert.are_not.equal(texts[1], texts[i])
            end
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
        local function press(w, name)
            L.find(w, function(k)
                return k.type == "HekiliKitButton" and k.raw == name
            end):Fire("OnClick")
            G.settle()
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
