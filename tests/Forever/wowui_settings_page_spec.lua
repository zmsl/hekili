-- tests/Forever/wowui_settings_page_spec.lua (H0, the shared UI harness): Feral's real settings page, measured and
-- driven through the vendored wowui harness (tests/vendor/wowui-harness): live geometry during layout, a click by
-- screen point through the client's topmost rule, the layout checks red first, and spacing against the kit's tokens.
local headless = require("Game.harness.headless")
local dlw = require("Forever.helpers.druid_loop_world")
local input = require("vendor.wowui-harness.input")
local layout = require("vendor.wowui-harness.layout")
local R = require("vendor.wowui-harness.render")

local FERAL = 100112

local function feral()
    local H = headless.new({ character = dlw.Feral.character(), pack = "Feral (wowsims.com)" })
    assert.are.same({}, H.loadErrors)
    H.Hekili:EmbedSpecOptions()
    H.Hekili:EmbedPackOptions()
    return H
end

local function widgets(w, out)
    out = out or {}
    out[#out + 1] = w
    for _, c in ipairs(w.children or {}) do
        widgets(c, out)
    end
    return out
end

local function field(page, key)
    for _, f in ipairs(page.fields) do
        if f.node.key == key then
            return f.widget
        end
    end
end

-- every kit widget's own computed size, in tree order
local function kitSizes(page)
    local t = {}
    for i, w in ipairs(widgets(page)) do
        t[i] = ("%s %s x %s"):format(w.type, tostring(w.frame.width), tostring(w.frame.height))
    end
    return t
end

-- the page as settings_page_feral_spec builds it; `geometry` turns the harness's frames area on
local function build(H, geometry)
    H.FontMetrics(7, 14)
    local reads = {}
    local W = geometry
        and H.WowUI({
            onRead = function(name)
                reads[#reads + 1] = name
            end,
        })
    local page = H.env.LibStub("AceGUI-3.0"):Create("HekiliSettingsPage")
    page.frame:SetPoint("TOPLEFT", H.env.UIParent, "TOPLEFT", 0, 0) -- the options window's job in game
    page.frame:Show() -- AceGUI's AddChild shows it in the host
    page:SetCustomData(FERAL)
    page:SetWidth(700)
    return page, W, reads
end

local function shownCards(page)
    local cards = {}
    for _, c in ipairs(page.children) do
        if c.type == "HekiliKitCard" and not c.kitHidden then
            cards[#cards + 1] = c
        end
    end
    return cards
end

local PREFERENCES = { "use_defensive_items_health", "behind", "bleed_immune", "barkskin_cat_health" }

describe("the wowui harness on Feral's settings page", function()
    it(
        "live geometry answers reads during layout; the kit lays out the same; the solver agrees with the kit",
        function()
            local base = kitSizes((build(feral(), false)))
            local H = feral()
            local page, W, reads = build(H, true)
            assert.are.same(base, kitSizes(page))
            assert.are.same({}, H.errors)
            assert.is_true(#reads > 0) -- the page read geometry back while it laid out
            -- every shown kit widget's solved size is the kit's own
            local n, bad = 0, {}
            for _, w in ipairs(widgets(page)) do
                local f = w.frame
                if f.width and f.height and f:IsVisible() then
                    local r = W.rect(f)
                    n = n + 1
                    if math.abs(r.width - f.width) > 0.01 or math.abs(r.height - f.height) > 0.01 then
                        bad[#bad + 1] = ("%s kit %sx%s solver %sx%s"):format(
                            w.type,
                            f.width,
                            f.height,
                            r.width,
                            r.height
                        )
                    end
                end
            end
            assert.is_true(n > 40)
            assert.are.same({}, bad)
            -- positions: in every kit container, each shown child's offset from its first sibling equals the kit's rects
            local m = 0
            for _, w in ipairs(widgets(page)) do
                local kids, rs = w.kidWidgets, w.rects
                if kids and rs and #kids > 1 then
                    local a0 = W.solved(kids[1].frame)
                    for i = 2, #kids do
                        if kids[i].frame:IsVisible() and rs[i] then
                            local a = W.solved(kids[i].frame)
                            m = m + 1
                            local dx, dy = a.left - a0.left, a.top - a0.top
                            local kx, ky = rs[i].x - rs[1].x, rs[i].y - rs[1].y
                            if math.abs(dx - kx) > 0.01 or math.abs(dy - ky) > 0.01 then
                                bad[#bad + 1] = ("%s kid %d solver %+.1f,%+.1f kit %+.1f,%+.1f"):format(
                                    w.type,
                                    i,
                                    dx,
                                    dy,
                                    kx,
                                    ky
                                )
                            end
                        end
                    end
                end
            end
            assert.is_true(m > 10)
            assert.are.same({}, bad)
            assert.are.equal(700, page.frame:GetWidth())
            assert.are.equal(page.frame.height, page.frame:GetHeight())
        end
    )

    it("a click at the Always Behind toggle's screen point toggles it (hit test, not its handler)", function()
        local H = feral()
        local page, W = build(H, true)
        local behind = field(page, "behind")
        local r = W.rect(behind.frame)
        local winner = input.ClickAt(H.frames, W.solved, r.left + 20, r.top + r.height / 2) -- the box end of the row
        assert.are.equal(behind.cb.frame, winner) -- the row's AceGUI checkbox, topmost under the point
        local sp = H.Hekili.DB.profile.specs[FERAL]
        assert.is_true(sp.packSettings[H.ns.PackID(sp.package)].behind)
        assert.is_true(behind:GetValue())
        assert.is_nil(input.ClickAt(H.frames, W.solved, 1000, 760)) -- off the page: nothing gets it
        assert.are.same({}, H.errors)
    end)

    it("Preferences card: a grid with level rows and one pitch; red on a row moved 6 px, green moved back", function()
        local H = feral()
        local page, W = build(H, true)
        local function rects()
            local t = {}
            for i, k in ipairs(PREFERENCES) do
                t[i] = W.rect(field(page, k).frame)
            end
            return t
        end
        assert.is_true(layout.GridAligned(rects()))
        local f = field(page, "bleed_immune").frame
        local top = W.rect(f).top -- its row's top, level with column 2's
        local p, rel, rp, px, py = f:GetPoint(1)
        f:SetPoint(p, rel, rp, px, py - 6) -- through its real anchor: the scene drops on SetPoint
        local ok, why = layout.GridAligned(rects())
        assert.is_false(ok)
        assert.are.equal(("column 2 row 2 top %.1f, column 1 row 2 top %.1f"):format(top, top + 6), why)
        f:SetPoint(p, rel, rp, px, py)
        assert.is_true(layout.GridAligned(rects()))
    end)

    it(
        "the page's shown cards: one gap and one right edge; red on a card moved down, red on a narrower card",
        function()
            local H = feral()
            local page, W = build(H, true)
            local cards = shownCards(page)
            assert.are.equal(3, #cards)
            local function rects()
                local t = {}
                for i, c in ipairs(cards) do
                    t[i] = W.rect(c.frame)
                end
                return t
            end
            assert.is_true(layout.RowsAligned(rects()))
            local gap, right = H.ns.UIKit.Space(page.style.gap), rects()[1].right -- the page's own token and edge
            local f = cards[2].frame
            local p, rel, rp, px, py = f:GetPoint(1)
            f:SetPoint(p, rel, rp, px, py - 6)
            local ok, why = layout.RowsAligned(rects())
            assert.is_false(ok)
            assert.are.equal(("gap above row 3 is %.1f, above row 2 %.1f"):format(gap - 6, gap + 6), why)
            f:SetPoint(p, rel, rp, px, py)
            local w0 = f:GetWidth()
            f:SetWidth(w0 - 6)
            ok, why = layout.RowsAligned(rects())
            assert.is_false(ok)
            assert.are.equal(("row 2 right edge %.1f, row 1 %.1f"):format(right - 6, right), why)
            f:SetWidth(w0)
            assert.is_true(layout.RowsAligned(rects()))
        end
    )

    it("spacing equals the kit's own tokens: card gap, card padding, the grid's row and column gaps", function()
        local H = feral()
        local page, W = build(H, true)
        local K = H.ns.UIKit
        local cards = shownCards(page)
        for i = 2, #cards do
            assert.are.equal(K.Space(page.style.gap), W.gap(cards[i - 1].frame, cards[i].frame))
        end
        local card = field(page, "behind").parent
        assert.are.equal("HekiliKitCard", card.type)
        local pad = K.Edges(card.style.padding) -- { top, right, bottom, left }
        local a, b, c =
            field(page, PREFERENCES[1]).frame, field(page, PREFERENCES[2]).frame, field(page, PREFERENCES[3]).frame
        assert.are.equal(pad[4], W.inset(a, card.frame).left)
        assert.are.equal(K.Space(card.style.gap.column), W.gap(a, b, "x"))
        assert.are.equal(K.Space(card.style.gap.row), W.gap(a, c))
        assert.are.equal(K.Space("l"), pad[4]) -- the card's padding is the kit's "l" token, not a typed number
    end)

    it("renders the solved page to an HTML snapshot", function()
        local H = feral()
        local page, W = build(H, true)
        local scene = R.Solve({
            Frames = function()
                return H.frames
            end,
        }, W.PF, { root = H.env.UIParent, lookup = H.env, rootWidth = 1024, rootHeight = 768 })
        local html, report =
            R.Render(scene, { root = page.frame, width = 700, height = page.frame.height, strict = true })
        assert.is_true(report.fontStrings > 20)
        assert.is_truthy(html:find('<meta charset="utf-8">', 1, true))
    end)
end)
