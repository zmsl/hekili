-- tests/Forever/ui_layout_sweep_spec.lua (lane H2; design §8.3, V88-V90): the kit's gallery page and a dialog resized
-- in 1 px steps from 658 to 1200 and back. At every width the layout checks hold; between two widths with the same
-- columns and line counts nothing moves by more than the step, and nothing moves up or down; a widget that does not
-- get narrower never reflows back; in one drag no widget's columns or name-beside-control return to a value they left
-- (but the known fault L2476); the way down is the way up. The normal run sweeps the page at every width in enUS
-- at px 1, coarser at px 0.64 and for the dialog; with KIT_SWEEP_FULL=1 it also sweeps every width in every language.
local L = require("Forever.helpers.layout_checks")
local gallery = require("Forever.helpers.layout_gallery")

local LO, HI = L.LO, L.HI

-- "who what direction" of each widget that went back (L.sweep's fourth result), sorted
local function went(returns)
    local out = {}
    for i, r in ipairs(returns) do
        out[i] = ("%s %s %s"):format(r.who, r.what, r.dir)
    end
    table.sort(out)
    return out
end

-- Known kit fault L2476 (no src change in H2): a choice tells the grid it fits at CHOICE_MIN but goes beside its name
-- only when its longest entry fits, so in one drag these two names go beside, above, and beside again. They are the
-- only ones let off; a fix turns the enUS cases red: then drop this list and the pending case.
local KNOWN = { ["HekiliKitChoice Advanced choice"] = true, ["HekiliKitChoice Changed choice"] = true }
local L2476 = {
    "HekiliKitChoice Advanced choice beside down",
    "HekiliKitChoice Advanced choice beside up",
    "HekiliKitChoice Changed choice beside down",
    "HekiliKitChoice Changed choice beside up",
}

local function sweepPage(o, step, plant, lo, hi)
    local G = gallery.open(o)
    if plant then
        plant(G)
    end
    return L.sweep(G.W, G.K, step, function(width)
        G.resize(width)
        return G.page
    end, nil, lo, hi)
end

-- a dialog as the editors open one: a form card with each kind of row, a notice and two buttons
local function sweepDialog(o, step)
    local G = gallery.open(o)
    local host = G.H.env.CreateFrame("Frame", nil, G.H.env.UIParent)
    host:SetPoint("TOPLEFT", G.H.env.UIParent, "TOPLEFT", 0, 0)
    host:SetSize(1400, 20000)
    host:Show()
    local dlg
    local function build(body)
        local card = G.AceGUI:Create("HekiliKitCard")
        card:SetStyle({ columns = 1, gap = 0 })
        body:AddChild(card)
        local input = G.AceGUI:Create("HekiliKitInput")
        input:SetOptions({ label = "Name", value = "burst", actions = { { text = "{ }", tip = "Edit" } } })
        card:AddChild(input)
        for _, t in ipairs({ "HekiliKitChoice", "HekiliKitSlider", "HekiliKitToggle" }) do
            local f = G.AceGUI:Create(t)
            f:SetLabel("Entry Type")
            if t == "HekiliKitChoice" then
                f:SetList({ a = "Use Ability" }, { "a" })
            elseif t == "HekiliKitSlider" then
                f:SetSliderValues(0, 10, 1)
            end
            f:SetForm(true)
            card:AddChild(f)
        end
    end
    -- the dialog's parts as one tree, under its frame
    local function tree()
        return { frame = dlg.frame, type = "Dialog", children = { dlg.head, dlg.body, dlg.foot } }
    end
    return L.sweep(G.W, G.K, step, function(width)
        if dlg then
            dlg:Close()
        end
        dlg = G.K.Dialog.Open({
            title = "A dialog",
            subtitle = "It covers its own window only.",
            notice = "A notice line.",
            parent = host,
            width = width,
            build = build,
            buttons = { { key = "ok", text = "Accept", accept = true }, { key = "no", text = "Cancel" } },
        })
        G.settle()
        return tree()
    end, function(C)
        C.dialog(dlg)
        C.all(dlg.head)
        C.all(dlg.body)
        C.all(dlg.foot)
    end)
end

describe("V88-V90 resizing the kit", function()
    for _, case in ipairs({ { px = 1, page = 1, dialog = 7 }, { px = 0.64, page = 5, dialog = 17 } }) do
        it("the gallery page at px " .. case.px, function()
            local bad, widths, reflows, returns = sweepPage({ px = case.px }, case.page)
            assert.are.same({}, bad)
            assert.are.same(L2476, went(returns))
            assert.are.equal(math.floor((HI - LO) / case.page) + 1, widths)
            print(("px %s: %d of %d steps reflowed"):format(case.px, reflows, widths - 1))
            assert.is_true(reflows > 0 and reflows < widths / 3)
        end)

        it("a dialog at px " .. case.px, function()
            local bad, widths, _, returns = sweepDialog({ px = case.px }, case.dialog)
            assert.are.same({}, bad)
            assert.are.same({}, went(returns))
            assert.are.equal(math.floor((HI - LO) / case.dialog) + 1, widths)
        end)
    end
end)

pending("L2476: a choice's name does not go above and back beside in one drag (kit fault, pinned above)")

describe("the sweep sees a planted fault", function()
    -- the Toggles card's Arrange, then `after(card, width)`
    local function arrange(after)
        return function(G)
            local card = L.card(G.page, "Toggles")
            local was = card.Arrange
            card.Arrange = function(self, width, height)
                was(self, width, height)
                after(self, width)
            end
        end
    end
    local function nudge(card, dx)
        local f = card.children[2].frame
        local p, rel, rp, x, y = f:GetPoint(1)
        f:SetPoint(p, rel, rp, x + dx, y)
    end
    local function said(plant, want, hi)
        local bad, _, _, returns = sweepPage({}, 1, plant, 790, hi or 860) -- around the planted widths
        assert.is_truthy(table.concat(bad, "\n"):find(want, 1, true), "not reported: " .. want)
        return went(returns)
    end

    it("V89 a part that jitters", function()
        said(
            arrange(function(card, width)
                nudge(card, width % 2 == 0 and 3 or 0)
            end),
            "left jumps"
        )
    end)

    it("V89 a part that jumps at the width where another card reflows", function()
        local bad = sweepPage({}, 1, function(G)
            local card = L.card(G.page, "Toggles")
            local was = card.Arrange
            card.Arrange = function(self, width, height)
                was(self, width, height)
                if G.page.frame:GetWidth() >= 684 then -- the Choices card goes to two columns there
                    nudge(self, 3)
                end
            end
        end, 678, 690)
        assert.is_truthy(table.concat(bad, "\n"):find("at 684: HekiliKitToggle Plain toggle left jumps", 1, true))
    end)

    it("V89 a layout that depends on which way it was resized", function()
        local last = 0
        said(
            arrange(function(card, width)
                nudge(card, width < last and 0.5 or 0)
                last = width
            end),
            "going down"
        )
    end)

    it("V89 a reflow that flips back", function()
        local back = said(function(G)
            local card = L.card(G.page, "Toggles")
            local was = card.Measure
            card.Measure = function(self, width)
                self.style = G.K.MergeStyle(self.baseStyle, { columns = (width > 800 and width < 850) and 1 or 2 })
                return was(self, width)
            end
        end, "columns goes back", 875) -- the card is narrower than the page: past its 850, short of L2476's 880
        assert.are.same({
            "HekiliKitCard Toggles columns down",
            "HekiliKitCard Toggles columns up",
        }, back)
    end)

    it("V89 a name that goes above and back beside, on a field that is not let off", function()
        local _, _, _, returns = sweepPage({}, 1, function(G)
            local field = L.card(G.page, "Choices").children[1]
            local was = field.Arrange
            field.Arrange = function(self, width, height)
                was(self, width, height)
                local at = G.page.frame:GetWidth()
                if at > 800 and at < 850 then
                    self.oneLine = false
                end
            end
        end, 790, 860)
        assert.are.same({ "HekiliKitChoice Choice beside down", "HekiliKitChoice Choice beside up" }, went(returns))
    end)
end)

if os.getenv("KIT_SWEEP_FULL") then -- 14 min (24 cases) on a shared PC: no make target runs it
    describe("V88-V90 resizing the kit, every width", function()
        for _, locale in ipairs(gallery.LOCALES) do
            for _, px in ipairs({ 1, 0.64 }) do
                it(("the gallery page: %s px %s"):format(locale, px), function()
                    local bad, _, _, returns = sweepPage({ locale = locale, px = px }, 1)
                    local others = {}
                    for _, line in ipairs(went(returns)) do
                        if not KNOWN[line:match("^(.-) %a+ %a+$")] then
                            others[#others + 1] = line
                        end
                    end
                    assert.are.same({}, bad)
                    assert.are.same({}, others)
                    if locale == "enUS" then
                        assert.are.same(L2476, went(returns))
                    end
                end)
                it(("a dialog: %s px %s"):format(locale, px), function()
                    local bad, _, _, returns = sweepDialog({ locale = locale, px = px }, 1)
                    assert.are.same({}, bad)
                    assert.are.same({}, went(returns))
                end)
            end
        end
    end)
end
