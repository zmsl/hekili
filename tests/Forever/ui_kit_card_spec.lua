-- tests/Forever/ui_kit_card_spec.lua (APL editor plan, lane K0; design V12, V13, V17, V8): the card's options (the "i",
-- the folding header bar, the cut body, the footer) and the Notice banner.
local contract = require("Forever.helpers.kit_contract")
local input = require("vendor.wowui-harness.input")
local mouse = require("Forever.helpers.mouse")

describe("the UI kit Card options", function()
    local C, W, K, S, page
    before_each(function()
        C = contract.new()
        W, K = C.W, C.K
        S = K.Theme.size
    end)
    after_each(function()
        assert.are.same({}, C.H.errors)
    end)

    local function text(s)
        local t = C.AceGUI:Create("HekiliKitText")
        t:SetText(s)
        return t
    end

    local function card(n, setup)
        page = page or C.AceGUI:Create("HekiliKitPage")
        page.frame:SetPoint("TOPLEFT", C.env.UIParent, "TOPLEFT", 0, 0)
        page.frame:Show()
        local c = C.AceGUI:Create("HekiliKitCard")
        c:SetStyle({ columns = 1, gap = 0 })
        c:SetTitle("Action")
        if setup then
            setup(c)
        end
        for i = 1, n do
            c:AddChild(text("row " .. i))
        end
        page:AddChild(c)
        page:SetWidth(600)
        return c
    end
    before_each(function()
        page = nil
    end)

    local function height(c)
        return W.rect(c.frame).height
    end

    it("folds to one header bar with its issue mark, opens again, and tells the caller of a click (sealed)", function()
        local seen = {}
        C.sealed(function()
            local c = card(3, function(c)
                c:SetCollapsible(true)
                c:SetBlurb("What it does.")
                c:SetSummary("3 rows")
                c:SetInfo(function()
                    seen[#seen + 1] = "info"
                end)
                c:SetCallback("OnToggle", function(_, _, folded)
                    seen[#seen + 1] = folded
                end)
            end)
            local below = text("below")
            page:AddChild(below)
            assert.is_false(c.collapsed) -- open on every open
            local open, y = height(c), W.rect(below.frame).top
            assert.are.equal(S.header, W.rect(c.bar).height)
            local title = W.rect(c.title)
            input.Click(c.infoIcon.frame)
            c:SetIssue(true)
            assert.is_false(c.mark:IsVisible()) -- the open card shows its issues itself
            input.Click(c.bar)
            assert.is_true(c.collapsed)
            assert.are.equal(S.header, height(c))
            assert.are.equal(y - (open - S.header), W.rect(below.frame).top)
            assert.are.same({ title.left, title.top }, { W.rect(c.title).left, W.rect(c.title).top })
            for _, r in ipairs({ c.mark, c.summaryFs, c.title, c.chevron.frame }) do
                assert.is_true(r:IsVisible())
                local b = W.rect(r)
                assert.is_true(b.top >= W.rect(c.frame).top and b.bottom <= W.rect(c.frame).bottom)
            end
            for _, r in ipairs({ c.infoIcon.frame, c.blurb, c.children[1].frame }) do
                assert.is_false(r:IsVisible())
            end
            c:SetIssue(false)
            assert.is_false(c.mark:IsVisible())
            input.Click(c.bar)
            assert.are.equal(open, height(c))
            assert.is_true(c.children[1].frame:IsVisible())
            input.Click(c.chevron.frame) -- the sign folds too
            for _, icon in ipairs({ c.infoIcon, c.chevron }) do -- over the bar: their click is their own
                assert.is_true(icon.frame:GetFrameLevel() > c.bar:GetFrameLevel())
            end
        end)
        assert.are.same({ "info", true, false, true }, seen)
    end)

    describe("a folded card keeps all but its bar hidden, and unfolds to what should show:", function()
        local late
        for what, change in pairs({
            ["a child added"] = function(c)
                c:AddChild(late)
            end,
            ["a child shown by K.SetHidden"] = function(c)
                late = c.children[1]
                K.SetHidden(late, true)
                K.SetHidden(late, false)
            end,
            ["a footer set"] = function(c)
                c:SetFooter(late)
            end,
            ["an action set"] = function(c)
                c:SetAction(late)
            end,
            ["the body cut (its window)"] = function(c)
                late = c.children[1]
                c:SetMaxLines(1)
            end,
            ["a layout with nothing changed"] = function(c)
                late = c.children[1]
                late.frame:Show()
                K.RequestLayout(c)
            end,
        }) do
            it(what, function()
                late = text("late")
                local c = card(3, function(c)
                    c:SetCollapsible(true)
                    c:SetBlurb("What it does.")
                    c:SetSummary("3 rows")
                end)
                local gone = c.children[2]
                K.SetHidden(gone, true)
                c:SetCollapsed(true)
                change(c)
                c:SetBlurb("What it does now.")
                assert.are.equal(S.header, height(c))
                for _, w in ipairs(c.children) do
                    assert.is_false(w.frame:IsVisible())
                end
                assert.is_false(c.blurb:IsVisible())
                assert.is_falsy(c.view and c.view:IsVisible())
                assert.is_true(c.summaryFs:IsVisible()) -- the summary is the folded bar's own line
                c:SetCollapsed(false)
                assert.is_true(late.frame:IsVisible())
                for _, w in ipairs(c.children) do
                    assert.are.equal(w ~= gone, w.frame:IsVisible())
                end
                assert.is_true(c.blurb:IsVisible())
                assert.is_false(c.summaryFs:IsVisible())
            end)
        end
    end)

    it("the fold sign follows the fold; a layout builds its tooltip no more than once", function()
        local c = card(1, function(c)
            c:SetCollapsible(true)
        end)
        local hover, drawn = c.chevron.events.OnEnter, nil
        c.chevron.tex.SetTexture = function(_, file)
            drawn = file
        end
        page:SetWidth(500)
        local open = drawn
        assert.is_string(open)
        assert.are.equal(hover, c.chevron.events.OnEnter)
        input.Click(c.bar)
        assert.is_true(c.collapsed)
        assert.are_not.equal(open, drawn)
        input.Click(c.bar)
        assert.are.equal(open, drawn)
    end)

    it("what stands on the header bar takes its own click: the action, all in it, the fold sign and the i", function()
        local button = C.AceGUI:Create("HekiliKitIcon")
        button:SetOptions({ text = "Edit Conditions", boxed = true, hit = 24 })
        local c = card(1, function(c)
            c:SetCollapsible(true)
            c:SetInfo(function() end)
            c:SetAction(button)
        end)
        page:SetWidth(400)
        for _ = 1, 2 do
            for _, w in ipairs({ c.chevron, c.infoIcon, c.action }) do
                local r = W.rect(w.frame)
                for _, share in ipairs({ 0.05, 0.5, 0.95 }) do
                    local f, tie = mouse.hit(W, r.left + r.width * share, r.top + r.height / 2)
                    assert.is_nil(tie)
                    while f and f ~= w.frame do
                        f = f:GetParent()
                    end
                    assert.is_true(w.frame == f)
                end
            end
            c:SetCollapsed(true)
            c:SetCollapsed(false)
        end
    end)

    describe("a card's title and content stand where they stand without a mark beside the title:", function()
        local LONG = ("One long word after another, more than a line of this card has room for. "):rep(3)

        -- the card `setup` makes, with what `mark` puts beside its title and without: where its parts stand in it
        local function pair(setup, mark)
            local out = {}
            for i = 1, 2 do
                out[i] = card(2, function(c)
                    c:SetStyle({ columns = 1 })
                    setup(c)
                    if i == 1 then
                        mark(c)
                    end
                end)
            end
            W.settle()
            for i, c in ipairs(out) do
                local r = W.rect(c.frame)
                out[i] = {
                    card = c,
                    title = W.rect(c.title).top - r.top,
                    blurb = c.blurb:GetText() ~= "" and W.rect(c.blurb).top - r.top or nil,
                    row = W.rect(c.children[#c.children - 1].frame).top - r.top,
                    height = r.height,
                }
            end
            return out[1], out[2]
        end

        local function tool(o)
            return function(c)
                local w = C.AceGUI:Create("HekiliKitIcon")
                w:SetOptions(o or K.Sign("reload"))
                c:SetAction(w)
            end
        end
        local function info(c)
            c:SetInfo(function() end)
        end

        -- on the middle of the title's first line, inside the bevel, clear of the blurb and the first row
        local function stands(at, w)
            local c, m = at.card, W.rect(w.frame)
            local r, blurb = W.rect(c.frame), at.blurb and W.rect(c.blurb)
            local line = K.TextHeight("0", "GameFontNormal", 100)
            assert.are.near(W.rect(c.title).top + line / 2, (m.top + m.bottom) / 2, 0.51)
            assert.is_true(m.top >= r.top + K.Theme.backdrop.panel.inset)
            assert.is_true(m.bottom + K.Space("xs") <= r.top + at.row)
            assert.is_true(not blurb or m.bottom + K.Space("xs") <= blurb.top or blurb.right <= m.left)
        end

        for what, mark in pairs({
            ["the boxed icon button"] = tool(),
            ["the i"] = info,
            ["both"] = function(c)
                tool()(c)
                info(c)
            end,
        }) do
            for name, blurb in pairs({ ["no blurb"] = "", ["a blurb"] = "What it does." }) do
                it(what .. ", " .. name, function()
                    local with, without = pair(function(c)
                        c:SetBlurb(blurb)
                    end, mark)
                    assert.are.equal(K.Space("l"), with.title)
                    for _, k in ipairs({ "title", "blurb", "row", "height" }) do
                        assert.are.equal(without[k], with[k], k)
                    end
                    if with.card.action then
                        stands(with, with.card.action)
                    end
                    if with.card.info then
                        stands(with, with.card.infoIcon)
                    end
                end)
            end
        end

        it("a blurb of more than a line ends before the button", function()
            local with, without = pair(function(c)
                c:SetBlurb(LONG)
            end, tool())
            assert.are.same({ without.title, without.blurb }, { with.title, with.blurb })
            stands(with, with.card.action)
        end)

        it("a wrapped title makes the header higher by its lines alone, the button stays on the first", function()
            local with = pair(function(c)
                c:SetTitle(LONG)
            end, tool())
            local title = W.rect(with.card.title)
            assert.is_true(title.height > 1.5 * K.TextHeight("0", "GameFontNormal", 100))
            assert.are.equal(K.Space("l"), with.title)
            assert.are.equal(with.title + title.height + K.Space("m"), with.row)
            stands(with, with.card.action)
        end)

        it("an action too high for the title's line makes the header higher, the title stays", function()
            local with = pair(function() end, tool({ text = "Tall", boxed = true, hit = 48 }))
            local r, m = W.rect(with.card.frame), W.rect(with.card.action.frame)
            assert.are.equal(48, m.height)
            assert.are.equal(K.Space("l"), with.title)
            assert.are.equal(r.top + K.Theme.backdrop.panel.inset, m.top)
            assert.are.equal(m.bottom + K.Space("xs"), r.top + with.row)
        end)
    end)

    it("a click on the header bar takes the focus from a text box first", function()
        local log = {}
        local c = card(1, function(c)
            c:SetCollapsible(true)
            c:SetCallback("OnToggle", function()
                log[#log + 1] = "toggle"
            end)
        end)
        C.AceGUI:SetFocus({
            ClearFocus = function()
                log[#log + 1] = "commits"
            end,
        })
        input.Click(c.bar)
        assert.are.same({ "commits", "toggle" }, log)
    end)

    it("a card not told to fold never does", function()
        local c = card(1)
        c:SetCollapsed(true)
        assert.is_false(c.collapsed)
        assert.is_false(c.bar:IsVisible())
    end)

    it("a body over maxLines shows that many lines and scrolls in place; the footer stays below it", function()
        local foot = text("Result: True")
        local c = card(7, function(c)
            c:SetMaxLines(5)
            c:SetFooter(foot)
        end)
        local line = K.TextHeight("0", "GameFontHighlight", 100)
        assert.are.equal(5 * line, W.rect(c.view).height)
        local before, h = W.rect(foot.frame).top, height(c)
        assert.is_true(before >= W.rect(c.view).bottom)
        assert.is_true(c.fade:IsVisible())
        assert.is_nil(W.visibleRect(c.children[#c.children].frame)) -- row 7 is under the fold
        c.view:GetScript("OnMouseWheel")(c.view, -1)
        c.view:GetScript("OnMouseWheel")(c.view, -1)
        c.view:GetScript("OnMouseWheel")(c.view, -1)
        assert.are.equal(2 * line, c.scroll) -- the end
        assert.is_false(c.fade:IsVisible())
        assert.is_not_nil(W.visibleRect(c.children[#c.children].frame))
        assert.are.same({ before, h }, { W.rect(foot.frame).top, height(c) })
        c:ScrollLines(-9)
        assert.are.equal(0, c.scroll)
        page = nil
        local short = card(2, function(s)
            s:SetMaxLines(5)
        end)
        assert.are.equal(2 * line, W.rect(short.view).height) -- no empty lines
        assert.is_false(short.fade:IsVisible())
    end)

    it("takes the wheel only while its body is cut, so the page scrolls over a short one", function()
        local wheel = {}
        W.set("EnableMouseWheel", function(f, on)
            wheel[f] = on
        end)
        local c = card(5, function(c)
            c:SetMaxLines(5)
        end)
        assert.is_false(wheel[c.view])
        local more = text("row 6")
        c:AddChild(more) -- laid out at once: the cut body's own content frame knows its card
        assert.is_true(wheel[c.view])
        K.SetHidden(more, true)
        assert.is_false(wheel[c.view])
    end)

    it("ScrollLines before the first layout does nothing", function()
        local c = C.AceGUI:Create("HekiliKitCard")
        c:SetMaxLines(1)
        c:ScrollLines(2)
        assert.are.equal(0, c.scroll)
    end)

    it("comes back clean from the pool: open, whole, no slots", function()
        local _, _, laid = C.recycles("HekiliKitCard", function(c)
            c:SetWidth(400) -- its backdrop frame is made at the first layout and kept
        end)
        C.AceGUI:Release(laid)
        local fresh, again, c = C.recycles("HekiliKitCard", function(c)
            c:SetCollapsible(true)
            c:SetCollapsed(true)
            c:SetSummary("s")
            c:SetIssue(true)
            c:SetInfo(error)
            c:SetFooter(text("f"))
            c:SetWidth(400)
        end)
        assert.are.same(fresh, again)
        C.AceGUI:Release(c)
        C.recycles("HekiliKitCard", function(x)
            x:SetMaxLines(1)
            x:AddChild(text("a"))
            x:AddChild(text("b"))
            x:SetWidth(400)
        end)
        assert.are.equal(c.frame, c.content)
        assert.is_false(c.view:IsShown())
    end)
end)

describe("the UI kit Notice", function()
    it("shows its line in the tone's colour with an optional action, and comes back clean", function()
        local C = contract.new()
        local seen = 0
        C.sealed(function()
            local n = C.AceGUI:Create("HekiliKitNotice")
            n:SetOptions({
                text = "Not imported {spell:6603}.",
                tone = "warning",
                action = {
                    text = "Import",
                    tip = "Now",
                    onClick = function()
                        seen = seen + 1
                    end,
                },
            })
            n.frame:SetPoint("TOPLEFT", C.env.UIParent, "TOPLEFT", 0, 0)
            n.frame:Show()
            n:SetWidth(400)
            assert.are.equal("advanced", n.children[1].children[1].color)
            assert.is_truthy(n.children[1].children[1].shown:find("Not imported <spell 6603>.", 1, true))
            assert.is_true(n.children[2].boxed) -- the small grey button: a banner is not the main thing
            input.Click(n.children[2].frame)
            n:SetOptions({ text = "Fine.\nBetter.", action = { text = "Go", onClick = print } })
            local rows = n.children[1].children
            assert.are.equal(2, #rows)
            for _, row in ipairs(rows) do -- each line its own sign
                assert.are.equal("|TInterface\\COMMON\\Indicator-Gray:0|t ", row.shown:match("^|T.-|t "))
            end
            n:SetOptions({ text = "Fine." })
            assert.are.same({ "info", "text", 1 }, { n.tone, n.children[1].children[1].color, #n.children })
            local low = n.frame:GetHeight()
            n:SetOptions({ text = "Fine.\nBetter.\nBest." })
            assert.is_true(n.frame:GetHeight() > low)
            n:SetOptions({ text = "Fine." }) -- its first line is the same: it must still shrink
            assert.are.same({ 1, low }, { #rows, n.frame:GetHeight() })
        end)
        assert.are.equal(1, seen)
        local fresh, again = C.recycles("HekiliKitNotice", function(n)
            n:SetOptions({ text = "x", tone = "error" })
        end)
        assert.are.same(fresh, again)
        assert.are.same({}, C.H.errors)
    end)
end)
