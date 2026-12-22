-- tests/Forever/ui_layout_sweep_spec.lua (lane H2; design §8.3, V88-V90): the kit's gallery page and a dialog resized
-- in 1 px steps from 658 to 1200 and back. At every width the layout checks hold; between two widths with the same
-- columns and line counts nothing moves by more than the step, and nothing moves up or down; a widget that does not
-- get narrower never reflows back; the way down is the way up. The normal run sweeps the page at every width in enUS
-- at px 1, coarser at px 0.64 and for the dialog; with KIT_SWEEP_FULL=1 it also sweeps every width in every language.
local L = require("Forever.helpers.layout_checks")
local gallery = require("Forever.helpers.layout_gallery")

local LO, HI = 658, 1200

-- what a reflow changes, per shown widget: its width, its column and row counts, whether its name is beside its
-- control, and each string's line count
local function signature(root)
    local out = {}
    L.walk(root, function(w)
        if not w.frame:IsVisible() then
            return
        end
        local e = {
            who = w.type .. " " .. tostring(w.rawTitle or w.rawLabel or w.raw or ""),
            width = w.frame:GetWidth(),
            columns = w.columnsUsed,
            beside = w.oneLine,
        }
        for _, part in ipairs({ "label", "title", "blurb", "fs" }) do
            local fs = w[part]
            if type(fs) == "table" and fs.GetNumLines then
                e[part] = fs:GetNumLines()
            end
        end
        if w.rects and w.kidWidgets then
            local seen = {}
            e.rows = 0
            for i = 1, #w.kidWidgets do
                local r = w.rects[i]
                if r and not seen[r.y] then
                    seen[r.y], e.rows = true, e.rows + 1
                end
            end
        end
        out[#out + 1] = e
    end)
    return out
end

-- true when something reflowed between two widths; reports a reflow that goes the wrong way: a widget that did not get
-- narrower loses no column, gains no row, and keeps its name beside its control and its line counts (a name that just
-- went beside may wrap)
local function reflowed(a, b, say)
    local changed = #a ~= #b
    for i = 1, math.min(#a, #b) do
        local x, y = a[i], b[i]
        local wider = y.width >= x.width - 0.01
        local function back(what, bad)
            say(
                ("%s %s goes back: %s, then %s"):format(y.who, what, tostring(x[what]), tostring(y[what])),
                wider and bad
            )
        end
        for _, what in ipairs({ "columns", "beside", "rows", "label", "title", "blurb", "fs" }) do
            if x[what] ~= y[what] then
                changed = true
                if what == "columns" then
                    back(what, (y.columns or 0) < (x.columns or 0))
                elseif what == "beside" then
                    back(what, x.beside == true)
                else
                    back(what, (y[what] or 0) > (x[what] or 0) and x.beside == y.beside)
                end
            end
        end
    end
    return changed
end

--- Sweeps LO..HI up and down. `at(width)` lays out at that width and returns the root to check; `checks(C, root)`.
--- Returns the violations, the widths checked and how many steps reflowed.
local function sweep(G, step, at, checks, lo, hi)
    lo, hi = lo or LO, hi or HI
    local bad, seen, up, reflows, widths = {}, {}, {}, 0, 0
    local function say(line)
        if not seen[line] and #bad < 40 then
            seen[line] = true
            bad[#bad + 1] = line
        end
    end
    local last, lastSig, lastWidth
    for width = lo, hi, step do
        local root = at(width)
        local C = L.new(G.W, G.K)
        checks(C, root)
        assert(C.n > 0, "the checks compared nothing")
        for _, line in ipairs(C.bad) do
            say(("at %d: %s"):format(width, line))
        end
        local snap, sig = C.snapshot(root), signature(root)
        up[width], widths = snap, widths + 1
        if last then
            local changed = reflowed(lastSig, sig, function(line, bad)
                if bad then
                    say(("at %d: %s"):format(width, line))
                end
            end) or #snap ~= #last
            if changed then
                reflows = reflows + 1
            else
                -- off px 1 each of the two positions is snapped within a pixel of exact
                local px = G.K.px == 1 and 0 or 2 * G.K.px
                for i, e in ipairs(snap) do
                    local p = last[i]
                    for _, k in ipairs({ "left", "width", "top", "height" }) do
                        -- across, at most the step; up and down, not at all
                        local most = (k == "left" or k == "width") and width - lastWidth or 0
                        if math.abs(e[k] - p[k]) > most + px + 0.01 then
                            say(("at %d: %s %s jumps %.2f, then %.2f"):format(width, e.what, k, p[k], e[k]))
                        end
                    end
                end
            end
        end
        last, lastSig, lastWidth = snap, sig, width
    end
    for width = lo + math.floor((hi - lo) / step) * step, lo, -step do
        local root = at(width)
        for _, line in ipairs(L.diff(up[width], L.new(G.W, G.K).snapshot(root))) do
            say(("at %d going down: %s"):format(width, line))
        end
    end
    return bad, widths, reflows
end

local function all(C, root)
    C.all(root)
end

local function sweepPage(o, step, plant, lo, hi)
    local G = gallery.open(o)
    if plant then
        plant(G)
    end
    return sweep(G, step, function(width)
        G.resize(width)
        return G.page
    end, all, lo, hi)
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
    return sweep(G, step, function(width)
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
            local bad, widths, reflows = sweepPage({ px = case.px }, case.page)
            assert.are.same({}, bad)
            assert.are.equal(math.floor((HI - LO) / case.page) + 1, widths)
            print(("px %s: %d of %d steps reflowed"):format(case.px, reflows, widths - 1))
            assert.is_true(reflows > 0 and reflows < widths / 3)
        end)

        it("a dialog at px " .. case.px, function()
            local bad, widths = sweepDialog({ px = case.px }, case.dialog)
            assert.are.same({}, bad)
            assert.are.equal(math.floor((HI - LO) / case.dialog) + 1, widths)
        end)
    end
end)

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
    local function said(plant, want)
        local bad = sweepPage({}, 1, plant, 790, 860) -- around the planted widths
        assert.is_truthy(table.concat(bad, "\n"):find(want, 1, true), "not reported: " .. want)
    end

    it("V89 a part that jitters", function()
        said(
            arrange(function(card, width)
                nudge(card, width % 2 == 0 and 3 or 0)
            end),
            "left jumps"
        )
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
        said(function(G)
            local card = L.card(G.page, "Toggles")
            local was = card.Measure
            card.Measure = function(self, width)
                self.style = G.K.MergeStyle(self.baseStyle, { columns = (width > 800 and width < 850) and 1 or 2 })
                return was(self, width)
            end
        end, "columns goes back")
    end)
end)

if os.getenv("KIT_SWEEP_FULL") then -- 14 min (24 cases) on a shared PC: no make target runs it
    describe("V88-V90 resizing the kit, every width", function()
        for _, locale in ipairs(gallery.LOCALES) do
            for _, px in ipairs({ 1, 0.64 }) do
                it(("the gallery page: %s px %s"):format(locale, px), function()
                    assert.are.same({}, (sweepPage({ locale = locale, px = px }, 1)))
                end)
                it(("a dialog: %s px %s"):format(locale, px), function()
                    assert.are.same({}, (sweepDialog({ locale = locale, px = px }, 1)))
                end)
            end
        end
    end)
end
