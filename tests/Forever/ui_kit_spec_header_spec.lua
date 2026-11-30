-- tests/Forever/ui_kit_spec_header_spec.lua (lane SET-H): HekiliSpecHeader on its own, headless with measuring font
-- strings (H.FontMetrics): a full-width band with a darker fill and a bottom border only, a left column (icon, title,
-- child controls) and a thin divider, then a right column of labelled rows, all from data; at the narrowest tested
-- width the right column goes under the left one and nothing truncates; release gives every pooled widget back; the
-- control's code names no class or spec; the gallery shows it.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

local CW, LH = 7, 14
local NARROW, WIDE = 300, 900

describe("HekiliSpecHeader", function()
    local H, K, AceGUI
    before_each(function()
        H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        H.FontMetrics(CW, LH)
        K = H.ns.UIKit
        AceGUI = H.env.LibStub("AceGUI-3.0")
    end)

    local function live()
        local n = 0
        for _, v in pairs(K.live) do
            n = n + v
        end
        return n
    end

    local function toggle(text)
        local t = AceGUI:Create("HekiliKitToggle")
        t:SetLabel(text)
        return t
    end

    local function header()
        local h = AceGUI:Create("HekiliSpecHeader")
        local content = {
            icon = 136097,
            title = "Sample Spec",
            left = { toggle("Active"), toggle("Disable") },
            rows = {
                {
                    label = "Priority",
                    children = { AceGUI:Create("HekiliKitChoice"), AceGUI:Create("HekiliKitIcon") },
                },
                { label = "Settings", children = { toggle("Show advanced settings") } },
            },
        }
        content.rows[1].children[2]:SetIcon("communities-icon-searchmagnifyingglass", 24)
        h:SetContent(content)
        return h, content
    end

    local function onPage(width)
        local page = AceGUI:Create("HekiliKitPage")
        local h, content = header()
        page:AddChild(h)
        page:SetWidth(width)
        return page, h, content
    end

    it("is registered", function()
        assert.are.equal(1, AceGUI:GetWidgetVersion("HekiliSpecHeader"))
    end)

    it("spans the page width, with a darker band fill and a bottom border only", function()
        local page, h = onPage(WIDE)
        assert.are.equal(WIDE, h.frame.width) -- a bare page: no scroll frame, so the whole width
        assert.is_false(h.style.border) -- no side or top border
        assert.are.equal("band", h.style.background)
        local band, box = K.Color("band"), K.Color("box")
        assert.is_true(band[1] + band[2] + band[3] < box[1] + box[2] + box[3]) -- darker than the card's side
        assert.are.equal("bottom", h.borderSides) -- the one border
        assert.are.equal(K.px or 1, h.bottomEdge.h)
        assert.are.equal(WIDE, h.bottomEdge.w)
        assert.are.equal(h.frame.height - h.bottomEdge.h, h.bottomEdge.y) -- on the band's bottom edge
        assert.are.same({}, H.errors)
        AceGUI:Release(page)
    end)

    it("lays the left column (icon, title, controls) left of a divider, and the labelled rows right of it", function()
        local page, h, c = onPage(WIDE)
        local g = h.geometry
        assert.is_false(g.stacked)
        local active, disable = c.left[1], c.left[2]
        local choice, spy, adv = c.rows[1].children[1], c.rows[1].children[2], c.rows[2].children[1]
        -- the left column: the title beside the icon, the controls under them, one under the other
        assert.is_true(g.titleX > g.iconX)
        assert.is_true(g.leftY[1] >= g.headH)
        assert.is_true(g.leftY[2] > g.leftY[1])
        assert.are.equal(g.leftW, active.frame.width) -- a fixed width column
        assert.are.equal(g.leftW, disable.frame.width)
        -- the divider sits right of the left column, the right column right of the divider
        assert.is_true(g.dividerX >= g.iconX + g.leftW)
        assert.is_true(g.rightX > g.dividerX)
        assert.are.equal(K.px or 1, h.dividerEdge.w) -- thin: one pixel wide
        -- the rows: the gold label first, its controls right of the widest label, the rows one under the other
        assert.are.equal(2, #g.rowY)
        assert.is_true(g.rowY[2] > g.rowY[1])
        assert.is_true(g.controlX > g.rightX)
        assert.are.equal("Priority", h.rowLabels[1]:GetText())
        assert.are.equal("Settings", h.rowLabels[2]:GetText())
        assert.are.equal("Sample Spec", h.titleFs:GetText())
        assert.is_true(choice.frame.width > 0 and spy.frame.width > 0 and adv.frame.width > 0)
        assert.are.same({}, H.errors)
        AceGUI:Release(page)
    end)

    it("at the narrowest width the right column goes under the left one, and nothing truncates", function()
        local page, h, c = onPage(NARROW)
        local g = h.geometry
        assert.is_true(g.stacked)
        assert.is_true(g.rightY >= g.leftBottom) -- under, not beside
        assert.are.equal(g.leftW, c.left[1].frame.width) -- the left column keeps its width
        for _, fs in ipairs({ h.titleFs, h.rowLabels[1], h.rowLabels[2] }) do
            assert.is_false(fs:IsTruncated(), fs:GetText())
        end
        for _, kid in ipairs({ c.left[1], c.left[2], c.rows[2].children[1] }) do
            assert.is_false(kid.label:IsTruncated(), kid.rawLabel)
            assert.is_true(kid.frame.width >= kid:MinWidth(), kid.rawLabel)
        end
        assert.is_true(h.frame.width <= NARROW)
        assert.are.same({}, H.errors)
        AceGUI:Release(page)
    end)

    it("releases every widget it was given and its pooled parts, and a recycled one starts clean", function()
        local before = live()
        local page, h = onPage(WIDE)
        assert.is_true(live() > before + 6)
        local first = h
        AceGUI:Release(page)
        assert.are.equal(before, live())
        local again = AceGUI:Create("HekiliSpecHeader")
        assert.are.equal(first, again) -- the pool gave it back
        assert.are.equal("", again.titleFs:GetText())
        assert.are.equal(0, #again.left)
        assert.are.equal(0, #again.rows)
        assert.is_nil(again.geometry)
        AceGUI:Release(again)
        assert.are.equal(before, live())
        assert.are.same({}, H.errors)
    end)

    -- fix round 1 (review I1, m1, m2, m3, m4, m5, m7)
    it("a pooled header measured with fewer left controls than before has a fresh header's height (I1)", function()
        local function build(count)
            local h = AceGUI:Create("HekiliSpecHeader")
            local left = {}
            for i = 1, count do
                left[i] = toggle("Box " .. i)
            end
            h:SetContent({ title = "Sample", left = left, rows = {} })
            local page = AceGUI:Create("HekiliKitPage")
            page:AddChild(h)
            page:SetWidth(WIDE)
            return page, h
        end
        local page, h = build(3)
        local tall = h.frame.height
        h:SetContent({ title = "Sample", left = { toggle("Only box") }, rows = {} })
        page:SetWidth(WIDE + 1)
        page:SetWidth(WIDE)
        local reused = h.frame.height
        local fresh, f = build(1)
        assert.is_true(tall > f.frame.height)
        assert.are.equal(f.frame.height, reused)
        AceGUI:Release(fresh)
        AceGUI:Release(page)
    end)

    it("the left column grows to the title's widest word, and the title does not truncate (m7)", function()
        local page = AceGUI:Create("HekiliKitPage")
        local h = AceGUI:Create("HekiliSpecHeader")
        h:SetContent({ title = "Wiederherstellungsbonuskategorie", left = { toggle("Active") }, rows = {} })
        page:AddChild(h)
        page:SetWidth(WIDE)
        local g = h.geometry
        assert.is_true(g.leftW > 170) -- 32 letters, 7 units each, the icon and the gap
        assert.is_false(h.titleFs:IsTruncated())
        local short = AceGUI:Create("HekiliSpecHeader")
        short:SetContent({ title = "Feral", left = { toggle("Active") }, rows = {} })
        page:AddChild(short)
        page:SetWidth(WIDE + 1)
        assert.are.equal(170, short.geometry.leftW) -- a short name keeps the fixed width
        AceGUI:Release(page)
    end)

    it("reports the width it needs when stacked, and decides to stack on a row's whole width (m1, m2)", function()
        local page, h = onPage(NARROW)
        local g = h.geometry
        -- stacked: the right column needs the widest label, a gap, and the widest row at its fit widths
        assert.is_true(h:MinWidth() >= g.labelW + 8 + 120 + 8 + 24) -- the drop-down, the gap, the spyglass
        assert.is_true(h:MinWidth() > 170 + 24)
        -- at a width where the widest single child fits beside the left column but not a whole row, it stacks
        local c = select(3, onPage(WIDE))
        local choice, spy = c.rows[1].children[1], c.rows[1].children[2]
        local row = choice:FitWidth() + 8 + spy:FitWidth() -- fit widths, not the natural ones
        page:SetWidth(24 + 170 + 16 + 1 + g.labelW + 8 + row - 1) -- one unit short of the row beside the column
        assert.is_true(h.geometry.stacked)
        AceGUI:Release(page)
    end)

    it("a measure at another width between two arranges at the same width does not leak its geometry (m5)", function()
        local page, h = onPage(WIDE)
        local wide = h.geometry.stacked
        h:Measure(NARROW) -- a parent probing a narrower width
        assert.are.equal(NARROW, h.solvedW)
        h:Arrange(WIDE, h.frame.height) -- the layout at the real width measures again
        assert.are.equal(wide, h.geometry.stacked)
        AceGUI:Release(page)
    end)

    it(
        "a bare drop-down is as wide as its longest entry, narrows to its row, and hides its label (I2, m3, m4)",
        function()
            local choice = AceGUI:Create("HekiliKitChoice")
            assert.are.equal(120, choice:MinWidth()) -- never labelled, no entries: bare, the drop-down's own minimum
            choice:SetList({ a = "A rather long priority name here", b = "B" }, { "a", "b" })
            choice:SetLabel("Priority")
            choice:SetBare(true)
            local longest = K.TextWidth("A rather long priority name here", "GameFontHighlightSmall")
            assert.is_true(longest > 120)
            assert.is_true(choice:MinWidth() >= longest) -- as wide as its longest entry (and the chrome)
            assert.are.equal(120, choice:FitWidth())
            assert.are.equal(26, choice:Measure(300))
            assert.are.equal("Priority", choice.resolvedLabel) -- the tooltip's title stays
            choice:SetAdvanced(true) -- a cog in the label: still no label room
            local hidden = 0
            rawset(choice.label, "Hide", function()
                hidden = hidden + 1
            end)
            local page = AceGUI:Create("HekiliKitPage")
            page:AddChild(choice)
            page:SetWidth(300)
            assert.is_true(hidden > 0)
            AceGUI:Release(page)
        end
    )

    it("squeezes a long drop-down before its spyglass when the row is short of room (I2)", function()
        local page, h, c = onPage(WIDE)
        local choice, spy = c.rows[1].children[1], c.rows[1].children[2]
        choice:SetLabel("Priority")
        choice:SetBare(true)
        choice:SetList({ a = string.rep("x", 100) }, { "a" }) -- 700 units of text: wider than the row
        page:SetWidth(WIDE + 1)
        page:SetWidth(WIDE)
        local g = h.geometry
        assert.is_true(choice.frame.width < choice:MinWidth()) -- narrowed to the row
        assert.is_true(choice.frame.width >= 120)
        assert.are.equal(spy:MinWidth(), spy.frame.width) -- the spyglass kept its size
        assert.is_true(g.controlX + choice.frame.width + 8 + spy.frame.width <= WIDE)
        AceGUI:Release(page)
    end)

    it("names no class or spec in its code", function()
        local f = assert(io.open("src/Hekili/UI/Kit/Controls.lua", "r"))
        local src = f:read("*a")
        f:close()
        local from = assert(src:find("HekiliSpecHeader", 1, true))
        local body = src:sub(from)
        for _, name in ipairs({
            "Feral",
            "Guardian",
            "Warrior",
            "Druid",
            "Arms",
            "Fury",
            "Rogue",
            "Mage",
            "Hunter",
            "Priest",
            "Paladin",
            "Shaman",
            "Warlock",
        }) do
            assert.is_nil(body:find(name, 1, true), name)
        end
    end)

    it("is in the /hek uikit gallery with sample data", function()
        H.ns.UIKit.OpenGallery()
        local found = false
        local function walk(w)
            if w.type == "HekiliSpecHeader" then
                found = true
                assert.is_true(#w.left > 0 and #w.rows > 0)
                local prio = w.rows[1].children[1] -- m6: the sample's drop-down is bare, its label kept for the tooltip
                assert.are.same({ "Priority", true }, { prio.rawLabel, prio.noLabelRoom })
            end
            for _, c in ipairs(w.children or {}) do
                walk(c)
            end
        end
        walk(H.ns.UIKit.GalleryPage())
        assert.is_true(found)
    end)
end)
