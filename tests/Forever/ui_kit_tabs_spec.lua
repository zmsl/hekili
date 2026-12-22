-- tests/Forever/ui_kit_tabs_spec.lua (lane SET-E, set-e-design.md): HekiliKitTabs on its own, headless with
-- measuring font strings (H.FontMetrics): a strip of tabs from data (label, selected, marked, tooltip), a line along
-- its bottom, the tabs wrapping onto more rows where the page is narrow (labels whole, nothing truncates), a click
-- firing OnTabSelected with the tab's index, release giving every pooled widget back; the code names no class or
-- spec; the gallery shows it.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

local CW, LH = 7, 14
local NARROW, WIDE = 300, 900

describe("HekiliKitTabs", function()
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

    local TABS = {
        { label = "First Priority (example.com)", selected = true, marked = true, tooltip = "one" },
        { label = "Second Priority (example.com)", tooltip = "two" },
        { label = "Third Priority (example.com)", tooltip = "three" },
    }

    local function onPage(width)
        local page = AceGUI:Create("HekiliKitPage")
        local t = AceGUI:Create("HekiliKitTabs")
        t:SetTabs(TABS)
        page:AddChild(t)
        page:SetWidth(width)
        return page, t
    end

    it("is registered", function()
        assert.are.equal(1, AceGUI:GetWidgetVersion("HekiliKitTabs"))
    end)

    it(
        "draws one tab per entry in one row where it fits, the selected one in the card colour, a bottom line",
        function()
            local page, t = onPage(WIDE)
            assert.are.equal(3, #t.tabs)
            local y = t.rects[1].y
            for i, tab in ipairs(t.tabs) do
                assert.are.equal(y, t.rects[i].y, i) -- one row
                assert.is_false(tab.label:IsTruncated(), i)
            end
            assert.is_true(t.tabs[1].selected)
            assert.is_false(t.tabs[2].selected)
            assert.are.equal("box", t.tabs[1].fill)
            assert.are.equal("band", t.tabs[2].fill)
            -- the running priority's marker: the gold dot before its label, on that tab only
            assert.is_truthy(t.tabs[1].label:GetText():find("Indicator-Yellow", 1, true))
            assert.is_falsy(t.tabs[2].label:GetText():find("Indicator-Yellow", 1, true))
            assert.are.equal(WIDE, t.bottomEdge.w)
            assert.are.equal(K.px or 1, t.bottomEdge.h)
            assert.are.equal(t.frame.height - t.bottomEdge.h, t.bottomEdge.y)
            assert.are.same({}, H.errors)
            AceGUI:Release(page)
        end
    )

    it("wraps onto more rows at the narrowest width, every label whole", function()
        local page, t = onPage(NARROW)
        assert.is_true(t.rects[3].y > t.rects[1].y) -- a second row
        for i, tab in ipairs(t.tabs) do
            assert.is_false(tab.label:IsTruncated(), i)
            assert.is_true(tab.frame.width >= tab:MinWidth(), i)
            assert.is_true(tab.frame.width <= NARROW, i)
        end
        assert.are.same({}, H.errors)
        AceGUI:Release(page)
    end)

    it("fires OnTabSelected with the tab's index on a click, and shows the tab's tooltip", function()
        local page, t = onPage(WIDE)
        local got
        t:SetCallback("OnTabSelected", function(_, _, i)
            got = i
        end)
        t.tabs[2].frame:GetScript("OnClick")(t.tabs[2].frame)
        assert.are.equal(2, got)
        local shown
        rawset(H.env.GameTooltip, "SetText", function(_, text)
            shown = text
        end)
        t.tabs[3].frame:GetScript("OnEnter")(t.tabs[3].frame)
        rawset(H.env.GameTooltip, "SetText", nil)
        assert.are.equal("three", shown)
        assert.are.same({}, H.errors)
        AceGUI:Release(page)
    end)

    it("releases its tabs, and a recycled strip starts clean", function()
        local before = live()
        local page, t = onPage(WIDE)
        assert.is_true(live() > before + 3)
        AceGUI:Release(page)
        assert.are.equal(before, live())
        local again = AceGUI:Create("HekiliKitTabs")
        assert.are.equal(t, again)
        assert.are.equal(0, #again.tabs)
        AceGUI:Release(again)
    end)

    it("names no class or spec in its code, and the gallery shows it", function()
        local src = io.open("src/Hekili/UI/Kit/Controls.lua"):read("*a")
        local body = src:match("%-%- Tabs:.-\nend%)\n.-\nend%)\n")
        assert.is_string(body)
        for _, w in ipairs({ "Survival", "Retribution", "Warlock", "Hunter", "Paladin", "Druid", "Feral" }) do
            assert.is_nil(body:find(w, 1, true), w)
        end
        local gallery = io.open("src/Hekili/UI/Kit/Gallery.lua"):read("*a")
        assert.is_truthy(gallery:find('AceGUI:Create("HekiliKitTabs")', 1, true))
    end)
end)
