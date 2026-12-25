-- tests/Forever/ui_kit_fit_spec.lua (lane KIT-FIX, the owner's first in-game look): nothing a kit control shows is
-- truncated while it has room, at narrow, medium and wide widths. Headless, with font strings that measure
-- (H.FontMetrics: 7 units a character, 14 a line), so a label's width and line count are numbers: buttons size to their
-- text, field labels never truncate nor squeeze into three lines (a two-column card drops to one column, a field's
-- label goes above its control), the page fills the width and lays out against the scroll bar's width whether the bar
-- shows or not (review L1 without the maximum width), icons are real textures with a tooltip, and hidden children take
-- no room (the Advanced switch).
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

local CW, LH = 7, 14
local NARROW, MEDIUM, WIDE = 300, 560, 1100

-- a spell name as Hekili:GetSpellLinkWithTexture draws it: icon + name, never broken (|W..|w)
local function link(name)
    return "|W|T136097:0::::64:64:4:60:4:60|t |cff71d5ff" .. name .. "|r|w"
end

describe("the UI kit at narrow, medium and wide widths", function()
    local H, K, AceGUI
    local function client(cw)
        H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        H.FontMetrics(cw, LH)
        K = H.ns.UIKit
        AceGUI = H.env.LibStub("AceGUI-3.0")
    end
    before_each(function()
        client(CW)
    end)

    local function page(width, fill)
        local p = AceGUI:Create("HekiliKitPage")
        p:PauseLayout()
        fill(p)
        p:ResumeLayout()
        p:SetWidth(width)
        return p
    end

    -- a field's label is never truncated; beside its control it takes at most two lines
    local function assertLabel(f)
        assert.is_false(f.label:IsTruncated(), f.label:GetText())
        if f.oneLine then
            assert.is_true(f.label:GetStringHeight() <= 2 * LH, f.label:GetText())
        end
    end

    local LABELS = {
        link("Frenzied Regeneration") .. " Threshold",
        link("Barkskin") .. " Threshold",
        "Maintain " .. link("Demoralizing Roar"),
        "A much longer label a translation could produce here",
    }

    local function card(p)
        local c = AceGUI:Create("HekiliKitCard")
        c:SetTitle("Bear Form (Guardian)")
        c:SetStyle({ columns = 2 })
        for i, text in ipairs(LABELS) do
            local f = AceGUI:Create(i == 3 and "HekiliKitToggle" or "HekiliKitSlider")
            f:SetLabel(text)
            c:AddChild(f)
        end
        p:AddChild(c)
        return c
    end

    it("keeps two columns when wide, drops to one when a column is too narrow, stacks labels when narrower", function()
        local c
        local p = page(WIDE, function(p)
            c = card(p)
        end)
        assert.are.equal(2, c.columnsUsed)
        -- the gap between the columns is the theme's column token (owner 11-30: about twice the old 8 + label room)
        assert.are.equal(K.Theme.space.column, c.rects[2].x - (c.rects[1].x + c.rects[1].w))
        for _, f in ipairs(c.children) do
            if f.kit and f.label then
                assertLabel(f)
                if f.type == "HekiliKitSlider" then
                    assert.is_true(f.oneLine)
                end
            end
        end
        p:SetWidth(MEDIUM)
        assert.are.equal(1, c.columnsUsed) -- a column of a 2-column card at 560 is under label + slider minimums
        for _, f in ipairs(c.children) do
            if f.label then
                assertLabel(f)
                if f.type == "HekiliKitSlider" then
                    assert.is_true(f.oneLine)
                end
            end
        end
        p:SetWidth(NARROW)
        assert.are.equal(1, c.columnsUsed)
        local stacked = 0
        for _, f in ipairs(c.children) do
            if f.label then
                assertLabel(f)
                stacked = stacked + ((f.type == "HekiliKitSlider" and not f.oneLine) and 1 or 0)
            end
        end
        assert.is_true(stacked > 0) -- the long labels went above their sliders
        assert.are.same({}, H.errors)
    end)

    it("breakpoints come from measured widths: a short label keeps two columns where a long one cannot", function()
        local c
        page(MEDIUM, function(p)
            c = AceGUI:Create("HekiliKitCard")
            c:SetStyle({ columns = 2 })
            for _ = 1, 2 do
                local f = AceGUI:Create("HekiliKitSlider")
                f:SetLabel("Delay")
                c:AddChild(f)
            end
            p:AddChild(c)
        end)
        assert.are.equal(2, c.columnsUsed)
    end)

    it("sizes a button to its text (the stock button's 15-unit insets included), with a minimum width", function()
        local long, short, row
        page(360, function(p)
            row = AceGUI:Create("HekiliKitRow")
            row:SetStyle({ justify = "start" })
            long = AceGUI:Create("HekiliKitButton")
            long:SetText("Let Hekili arrange the Cooldown Manager")
            short = AceGUI:Create("HekiliKitButton")
            short:SetText("Undo")
            row:AddChild(long)
            row:AddChild(short)
            p:AddChild(row)
        end)
        local tw = #"Let Hekili arrange the Cooldown Manager" * CW
        assert.is_true(long.frame.width >= tw + 30, long.frame.width)
        assert.is_true(short.frame.width >= 80) -- the minimum
        assert.is_true(short.frame.width >= #"Undo" * CW + 30)
        -- at 360 both do not fit on one line: the row wraps instead of squeezing, the second button under the first
        assert.are.equal(0, row.rects[2].x)
        assert.is_true(row.rects[2].y > 0)
        assert.is_true(short.frame.width >= #"Undo" * CW + 30)
    end)

    it("measures a button's text on the kit's own measurer: shrunk below its text, it takes two lines", function()
        local b
        local p = page(WIDE, function(p)
            b = AceGUI:Create("HekiliKitButton")
            b:SetText("Let Hekili arrange the Cooldown Manager")
            p:AddChild(b)
        end)
        assert.are.equal(24, b.frame.height)
        -- in the client the stock text's two anchors (TOPLEFT, BOTTOMRIGHT) win over SetWidth (review m1)
        b.button.text.SetWidth = function() end
        p:SetWidth(200)
        assert.are.equal(2 * LH + 10, b.frame.height)
        assert.are.equal(2 * LH, K.TextHeight("Let Hekili arrange the Cooldown Manager", nil, 150))
    end)

    for kit, inner in pairs({ HekiliKitButton = "HekiliPageButton", HekiliKitAnswer = "Button" }) do
        it(kit .. " wraps the pooled button's text while it holds it and gives its wrap back on release", function()
            assert.is_nil(H.stub("FontString").GetWordWrap) -- not on Forever's FontString (CanWordWrap is): in-game crash
            local pooled = AceGUI:Create(inner)
            pooled.text:SetWordWrap(false) -- AceConfigDialog's own: one line
            AceGUI:Release(pooled)
            local b = AceGUI:Create(kit)
            assert.are.equal(pooled, b.button) -- the pool's
            assert.is_true(b.button.text:CanWordWrap())
            AceGUI:Release(b)
            assert.is_false(pooled.text:CanWordWrap())
        end)
    end

    it("gives a text in a line all the width it needs, whatever the pixel grid takes from its edges", function()
        for _, cw in ipairs({ 7.1, 7.3, 7.7 }) do
            client(cw)
            local row
            page(MEDIUM, function(p)
                row = AceGUI:Create("HekiliKitRow")
                row:SetStyle({ wrap = false, justify = "start", gap = "m" })
                for _, text in ipairs({ "Edit Entry", link("Rend"), "Two words", "" }) do
                    local t = AceGUI:Create("HekiliKitText")
                    t:SetText(text)
                    row:AddChild(t)
                end
                p:AddChild(row)
            end)
            for i, t in ipairs(row.children) do
                assert.is_true(t.frame.width >= t.fs:GetUnboundedStringWidth(), cw .. ", text " .. i)
            end
            assert.are.equal(0, row.children[4].frame.width) -- nothing to say, no room taken
        end
    end)

    it("draws an icon button from a real atlas, with its tooltip even while disabled", function()
        local icon
        page(MEDIUM, function(p)
            local row = AceGUI:Create("HekiliKitRow")
            row:SetStyle({ justify = "start" })
            icon = AceGUI:Create("HekiliKitIcon")
            icon:SetIcon("communities-icon-searchmagnifyingglass", 24)
            row:AddChild(icon)
            p:AddChild(row)
        end)
        assert.are.equal("communities-icon-searchmagnifyingglass", icon.atlas)
        assert.are.equal(24, icon.frame.width)
        local entered = 0
        icon:SetCallback("OnEnter", function()
            entered = entered + 1
        end)
        icon:SetDisabled(true)
        icon.frame:GetScript("OnEnter")(icon.frame)
        assert.are.equal(1, entered)
        local clicked = 0
        icon:SetCallback("OnClick", function()
            clicked = clicked + 1
        end)
        icon.frame:GetScript("OnClick")(icon.frame)
        assert.are.equal(0, clicked) -- disabled: no click
        icon:SetDisabled(false)
        icon.frame:GetScript("OnClick")(icon.frame)
        assert.are.equal(1, clicked)
    end)

    it("fills the full width (no maximum) and keeps one layout width across the scroll bar's threshold", function()
        local scroll = AceGUI:Create("ScrollFrame")
        scroll:SetLayout("Flow")
        local c
        local p = AceGUI:Create("HekiliKitPage")
        p:SetFullWidth(true)
        p:PauseLayout()
        c = card(p)
        p:ResumeLayout()
        local viewH, contentH = 400, 200
        rawset(scroll.scrollframe, "GetHeight", function()
            return viewH
        end)
        rawset(scroll.content, "GetHeight", function()
            return contentH
        end)
        scroll:SetWidth(WIDE)
        scroll:AddChild(p)
        scroll:DoLayout()
        local w0 = c.frame.width
        assert.are.equal(WIDE - 20, w0) -- the bar's 20 units reserved while it is hidden
        local passes = K.passes
        contentH = 900 -- taller than the view: the bar shows, the host gives 20 less
        scroll:FixScroll()
        assert.is_true(scroll.scrollBarShown)
        assert.are.equal(w0, c.frame.width)
        assert.are.equal(passes, K.passes) -- the same width: nothing laid out again
        contentH = 200
        scroll:FixScroll()
        assert.is_nil(scroll.scrollBarShown)
        assert.are.equal(w0, c.frame.width)
        assert.are.equal(passes, K.passes)
        AceGUI:Release(scroll)
        assert.are.same({}, H.errors)
    end)

    it("draws a card's edge with the options panes' own backdrop, its content inside the bevel", function()
        local c
        page(MEDIUM, function(p)
            c = card(p)
        end)
        local bd = K.Theme.backdrop[c.style.backdrop]
        assert.are.equal("Interface\\Tooltips\\UI-Tooltip-Border", bd.backdrop.edgeFile) -- AceGUI InlineGroup's
        local drawn
        function c.frame.SetBackdrop(_, backdrop) -- on the card itself: a frame of its own under it had no level to stand at
            drawn = backdrop
        end
        c:DrawBox(200, 100)
        assert.are.equal(bd.backdrop, drawn)
        local pad = K.Edges(c.style.padding)
        for i = 1, 4 do
            assert.is_true(pad[i] >= bd.inset)
        end
        assert.is_true(c.rects[1].x >= bd.inset and c.rects[1].y >= bd.inset)
    end)

    it("draws an item token as a spell token: icon + name in the link colour, unbroken, no brackets", function()
        H.ctl.items[777001] = { "Test Potion", "INVTYPE_NON_EQUIP", 0, 0 }
        local CI = H.ns.Facade.C_Item
        local instant = CI.GetItemInfoInstant
        CI.GetItemInfoInstant = function(id) -- the fake client has no item icons
            if id == 777001 then
                return id, nil, nil, "INVTYPE_NON_EQUIP", 134830
            end
            return instant(id)
        end
        local s = K.gameLookup.item(777001)
        CI.GetItemInfoInstant = instant
        assert.is_nil(s:find("[", 1, true))
        assert.is_truthy(s:find("|cff71d5ffTest Potion|r", 1, true))
        assert.are.equal("|W|T", s:sub(1, 4)) -- as Hekili:GetSpellLinkWithTexture: never wrapped apart
        assert.are.equal("|w", s:sub(-2))
    end)

    it("shows a field's Default line in the tooltip's small font, and gives the line its font back on hide", function()
        local line, fonts = H.stub("FontString"), {}
        rawset(line, "SetFontObject", function(_, f)
            fonts[#fonts + 1] = f
        end)
        H.env.GameTooltipTextLeft1 = line -- NumLines() is 1 in the harness: the footer's line
        H.env.GameTooltipText, H.env.GameTooltipTextSmall = "GameTooltipText", "GameTooltipTextSmall"
        local f = AceGUI:Create("HekiliKitSlider")
        f:SetLabel("Delay")
        f:SetTooltip("What it does.", "Default (25)")
        f:ShowTooltip()
        assert.are.same({ "GameTooltipTextSmall" }, fonts)
        local onHide = H.env.GameTooltip:GetScript("OnHide")
        assert.is_function(onHide)
        onHide(H.env.GameTooltip)
        assert.are.same({ "GameTooltipTextSmall", "GameTooltipText" }, fonts)
        AceGUI:Release(f)
    end)

    -- (SET-G L) the client's plural code |4singular:plural; (owner, in game 11-30: "1 point / 3 points"): the fake picks
    -- the form by the number before it (a colour code is not skipped: a number straight after "|cffffd100" reads as
    -- 1001), and measures the form it picks
    it("draws and measures the client's plural code by the number before it", function()
        local P = H.Plural
        assert.are.equal("|cffffd100Default:|r 1 combo point", P("|cffffd100Default:|r 1 |4combo point:combo points;"))
        assert.are.equal("|cffffd100Default:|r 5 combo points", P("|cffffd100Default:|r 5 |4combo point:combo points;"))
        assert.are.equal("|cffffd1001 combo points", P("|cffffd1001 |4combo point:combo points;")) -- the digits run
        assert.are.equal(
            "0 seconds, 1 second, 1.5 seconds",
            P("0 |4second:seconds;, 1 |4second:seconds;, 1.5 |4second:seconds;")
        )
        assert.are.equal("3 Combopunkte", P("3 Combo|4punkt:punkte;"))
        local font = H.env.GameFontHighlight
        assert.are.equal(K.TextWidth("1 combo point", font), K.TextWidth("1 |4combo point:combo points;", font))
        assert.are.equal(K.TextWidth("2 combo points", font), K.TextWidth("2 |4combo point:combo points;", font))
    end)

    it("hides a child in place: it takes no room, one layout, nothing rebuilt", function()
        local c, f
        local p = page(WIDE, function(p)
            c = AceGUI:Create("HekiliKitCard")
            c:SetStyle({ columns = 1 })
            for i = 1, 3 do
                local s = AceGUI:Create("HekiliKitSlider")
                s:SetLabel("Setting " .. i)
                c:AddChild(s)
            end
            p:AddChild(c)
        end)
        f = c.children[2]
        local h = c.frame.height
        local passes = K.passes
        K.SetHidden(f, true)
        assert.are.equal(passes + 1, K.passes)
        assert.is_true(c.frame.height < h)
        K.SetHidden(f, false)
        assert.are.equal(h, c.frame.height)
        assert.are.equal(p, c.parent)
    end)

    it("the check-box grid drops columns for long names and puts its filter under the search when narrow", function()
        local grid
        local items = {}
        for i = 1, 6 do
            items[i] = { key = "k" .. i, text = "Aura With A Rather Long Name " .. i, value = true }
        end
        local p = page(WIDE, function(p)
            grid = AceGUI:Create("HekiliCheckGrid")
            grid:SetSearch("Search auras")
            grid:SetSegments({
                { key = "all", text = "All" },
                { key = "bar", text = "On a bar" },
                { key = "off", text = "Not on a bar" },
            }, "all")
            grid:SetItems(items)
            p:AddChild(grid)
        end)
        assert.are.equal(3, grid.columnsUsed)
        assert.is_false(grid.toolsStacked)
        p:SetWidth(NARROW)
        assert.is_true(grid.columnsUsed < 3)
        assert.is_true(grid.toolsStacked)
        for _, cell in ipairs(grid.cells) do
            assertLabel(cell)
        end
        assert.are.same({}, H.errors)
    end)

    -- stage 14 review M1: every spec page reuses the pooled priority drop-down; a list from an earlier life, or a
    -- live bare choice whose entries change, must size as a fresh one does
    -- (set-g review m5: only the live re-list half can fail today. The pooled half passes without OnAcquire's itemW
    -- clear, because SetList resets itemW before any layout can read it; the clear is a guard for a pooled widget
    -- laid out before its first SetList, which no page does.)
    it("sizes a pooled or re-listed bare drop-down from its own entries", function()
        local LONG = { a = "A priority name long enough to widen the drop-down a lot", b = "B" }
        local SHORT = { c = "Short" }
        local function bare(list)
            local c
            local p = page(WIDE, function(p)
                local row = AceGUI:Create("HekiliKitRow")
                row:SetStyle({ justify = "start" })
                c = AceGUI:Create("HekiliKitChoice")
                c:SetBare(true)
                c:SetList(list)
                row:AddChild(c)
                p:AddChild(row)
            end)
            return p, c
        end
        local p0, fresh = bare(SHORT)
        local want = fresh.frame.width
        AceGUI:Release(p0)
        local p1 = bare(LONG)
        AceGUI:Release(p1) -- page A's long list, back to the pool
        local p2, c = bare(SHORT) -- page B's short list on the pooled widget
        assert.are.equal(want, c.frame.width)
        c:SetList(LONG) -- entries change on a live bare choice: laid out again
        assert.is_true(c.frame.width > want)
        c:SetList(SHORT)
        assert.are.equal(want, c.frame.width)
        AceGUI:Release(p2)
        assert.are.same({}, H.errors)
    end)
end)
