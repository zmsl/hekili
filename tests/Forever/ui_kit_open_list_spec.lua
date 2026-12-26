-- tests/Forever/ui_kit_open_list_spec.lua (1.3.0 lane LIST-WIDTH, owner 12-25: "drop down text can get truncated and there is no way to
-- read it"): the open list of every drop-down of the kit shows each entry whole, or in its tooltip where the window is not as wide.
local contract = require("Forever.helpers.kit_contract")
local input = require("vendor.wowui-harness.input")
local stock = require("Forever.helpers.stock_look")

describe("the open list of the kit's", function()
    local C, W, K, host, window
    before_each(function()
        C = contract.new()
        W, K = C.W, C.K
        window = C.env.CreateFrame("Frame", nil, C.env.UIParent)
        window:SetPoint("TOPLEFT", C.env.UIParent, "TOPLEFT", 40, -30)
        window:SetSize(700, 500)
        window:Show()
        host = C.env.CreateFrame("Frame", nil, window) -- a row deep in a window
        host:SetPoint("TOPLEFT", window, "TOPLEFT", 10, -10)
        host:SetSize(600, 400)
        host:Show()
    end)
    after_each(function()
        assert.are.same({}, C.H.errors)
    end)

    local function words(list)
        local texts, order, items = {}, {}, {}
        for i, text in ipairs(list) do
            texts[i], order[i], items[i] = text, i, { key = i, text = text }
        end
        return texts, order, items
    end
    -- a narrow box with these entries, opened
    local MAKE = {
        HekiliKitChoice = function(w, list)
            local texts, order = words(list)
            w:SetList(texts, order)
            w:SetBare(true)
            w:SetLook("quiet")
            w:SetValue(1)
        end,
        several = function(w, list)
            w:SetMultiselect(true)
            local texts, order = words(list)
            w:SetList(texts, order)
            w:SetBare(true)
        end,
        HekiliKitSelect = function(w, list)
            w:SetOptions({ label = "Pick", value = 1, items = select(3, words(list)) })
        end,
    }
    local function open(kind, list, width)
        local w = C.AceGUI:Create(kind == "several" and "HekiliKitChoice" or kind)
        w.frame:SetParent(host)
        w.frame:SetPoint("TOPLEFT")
        w.frame:Show()
        MAKE[kind](w, list)
        w:SetWidth(width or 90)
        W.settle()
        input.Click(w.dd.button_cover)
        W.settle()
        return w, w.dd.pullout
    end
    -- the entries whose words are wider than their place
    local function cut(pull)
        pull:FixScroll() -- the client does as the list gets its size
        local out = {}
        for _, it in ipairs(pull.items) do
            if K.TextWidth(it.text:GetText(), "GameFontNormalSmall") > W.rect(it.text).width then
                out[#out + 1] = it.text:GetText()
            end
        end
        return out
    end

    for _, kind in ipairs({ "HekiliKitChoice", "several", "HekiliKitSelect" }) do
        it("shows every entry whole, an icon counted, a scroll bar beside them: " .. kind, function()
            local w, pull = open(kind, { "Amount", "Highest Percent of All", "|T1:0|t Time to Maximum of It" })
            assert.are.same({}, cut(pull))
            assert.is_false(pull.slider:IsShown())
            local short = pull.frame:GetWidth()
            input.Click(w.dd.button_cover)
            local many = {}
            for i = 1, 60 do
                many[i] = "Highest Percent of All " .. i
            end
            C.AceGUI:Release(w)
            w, pull = open(kind, many)
            assert.are.same({}, cut(pull))
            assert.is_true(pull.slider:IsShown())
            assert.is_true(pull.frame:GetWidth() > short)
            -- another use of it: measured anew, and never narrower than its box
            C.AceGUI:Release(w)
            w, pull = open(kind, { "One", "Two" }, 260)
            assert.are.equal(w.dd.frame:GetWidth(), pull.frame:GetWidth())
        end)

        it("is no wider than the window; such an entry is whole in its tooltip: " .. kind, function()
            local long = ("a condition of many words "):rep(9)
            local w, pull = open(kind, { "Amount", long })
            assert.are.equal(700, pull.frame:GetWidth())
            assert.are.equal(window:GetLeft() + 10, pull.frame:GetLeft()) -- where the box is; the client keeps it on the screen (AceGUI: SetClampedToScreen)
            input.Fire(pull.items[2].frame, "OnEnter")
            assert.are.equal(long, W.tooltip().lines[1].text or W.tooltip().lines[1])
            input.Fire(pull.items[2].frame, "OnLeave")
            assert.is_falsy(W.tooltip().shown)
            input.Fire(pull.items[1].frame, "OnEnter")
            assert.is_falsy(W.tooltip().shown)
            C.AceGUI:Release(w)
        end)
    end

    it(
        "the tooltip of a cut entry goes with the list, whatever takes it; and an entry that fits by now has none",
        function()
            local list = { "Amount", ("a condition of many words "):rep(9) }
            local w, pull = open("HekiliKitChoice", list)
            local function point()
                input.Fire(pull.items[2].frame, "OnEnter")
                return W.tooltip().shown and true or false
            end
            for how, go in pairs({
                click = function()
                    input.Click(pull.items[2].frame)
                end,
                rebuilt = function() -- as a name that comes late does
                    w:SetList((words(list)))
                end,
                released = function()
                    C.AceGUI:Release(w)
                end,
            }) do
                assert.is_true(point(), how)
                go()
                assert.is_falsy(W.tooltip().shown, how)
                C.AceGUI:ClearFocus()
                if how ~= "released" then
                    C.AceGUI:Release(w)
                end
                w, pull = open("HekiliKitChoice", list)
            end
            input.Click(w.dd.button_cover)
            window:SetSize(3000, 500)
            W.settle()
            input.Click(w.dd.button_cover)
            W.settle()
            assert.are.same({}, cut(pull))
            assert.is_false(point())
            C.AceGUI:Release(w)
        end
    )

    it("measures again when a name comes late, and still shows its entries", function()
        local name
        C.H.ns.Facade.C_Spell.GetSpellInfo = function()
            return name and { name = name, iconID = 1 } or nil
        end
        local w, pull = open("HekiliKitChoice", { "One", "{spell:6603}" })
        name = "Bite"
        C.H.Fire("SPELL_DATA_LOAD_RESULT", 6603, true)
        C.H.RunTimers(C.env.GetTime() + 1)
        W.settle()
        assert.is_true(w.dd.open)
        assert.are.equal("<spell 6603>", pull.items[2].text:GetText())
        assert.is_true(pull.items[2].frame:IsVisible())
        assert.are.same({}, cut(pull))
    end)

    it("a preset picker's menu: as wide as its longest item, never under the stock width", function()
        local long = "Als neue Voreinstellung speichern und weitergeben..."
        local w = C.AceGUI:Create("HekiliPresetPicker")
        w.frame:SetParent(host)
        w.frame:SetPoint("TOPLEFT")
        w:SetMenu({ { key = "a", text = long }, { divider = true }, { key = "b", text = "B" } })
        w.frame:Show()
        w:SetWidth(500)
        W.settle()
        w.menu:Fire("OnClick")
        assert.are.same({}, cut(w.pullout))
        assert.is_true(w.pullout.frame:GetWidth() > 200)
        w.menu:Fire("OnClick")
        w:SetMenu({ { key = "b", text = "B" } })
        w.menu:Fire("OnClick")
        assert.are.equal(200, w.pullout.frame:GetWidth())
        C.AceGUI:Release(w)
    end)

    it("lets nothing under it through, up to its border; the pool gets it as it was", function()
        -- what is opaque in the list's frame: { from left, top, right, bottom } of each fill
        local function grounds(pull)
            local out, f = {}, W.rect(pull.frame)
            for _, t in ipairs(W.host.frames) do
                if rawget(t, "__parent") == pull.frame and rawget(t, "__stub") == "Texture" and t:IsShown() then
                    local r, c = W.rect(t), W.PF.LastCall(t, "SetColorTexture")
                    out[#out + 1] =
                        { r.left - f.left, r.top - f.top, f.right - r.right, f.bottom - r.bottom, unpack(c) }
                end
            end
            return out
        end
        local a, first = open("HekiliKitChoice", { "One", "Two" })
        assert.are.same({ { 8, 8, 8, 8, 0, 0, 0, 1 } }, grounds(first))
        local _, second = open("HekiliKitSelect", { "One", "Two" }) -- it closes the first
        assert.is_falsy(a.dd.open)
        assert.are.same({ {}, { { 8, 8, 8, 8, 0, 0, 0, 1 } } }, { grounds(first), grounds(second) })
        C.AceGUI:ClearFocus()
        assert.are.same({}, grounds(second))
    end)

    -- the tooltip's lines
    local function said()
        local out = {}
        for i, l in ipairs(W.tooltip().shown and W.tooltip().lines or {}) do
            out[i] = type(l) == "table" and (l.text or l[1]) or l
        end
        return out
    end

    for _, look in ipairs({ "metal", "quiet" }) do
        it("a closed box that cuts its value says it whole, before the help; else only the help: " .. look, function()
            W.set("IsTruncated", function(fs) -- one line; the harness cuts words alone
                return fs:GetUnboundedStringWidth() > W.rect(fs).width
            end)
            local w = C.AceGUI:Create("HekiliKitChoice")
            w.frame:SetParent(host)
            w.frame:SetPoint("TOPLEFT")
            w.frame:Show()
            w:SetLook(look)
            w:SetBare(true)
            w:SetLabel("Property")
            w:SetTooltip("What it looks at.")
            w:SetList({ a = "Amount", b = "Highest Percent of All" })
            w:SetValue("b")
            w:SetWidth(90)
            W.settle()
            for _, over in ipairs({ w.frame, w.dd.button_cover }) do
                input.Fire(over, "OnEnter")
                assert.are.same({ "Property", "Highest Percent of All", "What it looks at." }, said())
                input.Fire(over, "OnLeave")
                assert.are.same({}, said())
            end
            w:SetTooltip(nil)
            input.Fire(w.frame, "OnEnter")
            assert.are.same({ "Property", "Highest Percent of All" }, said())
            input.Fire(w.frame, "OnLeave")
            w:SetValue("a")
            W.settle()
            input.Fire(w.frame, "OnEnter")
            assert.are.same({}, said())
            w:SetTooltip("What it looks at.")
            input.Fire(w.frame, "OnEnter")
            assert.are.same({ "Property", "What it looks at." }, said())
        end)
    end

    -- LIST-HEAD (owner 12-25: "display the categories in the list as category headers better")
    local GROUPS = {
        { label = "General", items = { { key = 1, text = "Combat Time" }, { key = 2, text = "|T1:0|t Enemies" } } },
        { label = "Pets", items = { { key = 3, text = "Your Pet Is Out" } } },
        { label = "The Longest Text of This List", items = { { key = 4, text = "Off Hand Speed" } } },
    }
    local function grouped(groups)
        local w = C.AceGUI:Create("HekiliKitSelect")
        w.frame:SetParent(host)
        w.frame:SetPoint("TOPLEFT")
        w.frame:Show()
        w:SetOptions({
            label = "Pick",
            value = 3,
            getGroups = function()
                return groups
            end,
        })
        w:SetWidth(90)
        W.settle()
        input.Click(w.dd.button_cover)
        W.settle()
        return w, w.dd.pullout
    end
    -- the gold behind or beside a heading, and nothing else of ours in the list
    local function gold(f)
        local out = {}
        for _, t in ipairs(W.host.frames) do
            if rawget(t, "__parent") == f and rawget(t, "__stub") == "Texture" and t:IsVisible() then
                out[#out + 1] = rawget(t, "fades") and t
            end
        end
        return out
    end

    for _, look in ipairs({ "plain", "line", "band" }) do
        it("a heading stands before its entries, in gold, with room over it: " .. look, function()
            W.set("SetGradient", function(t, ...)
                rawset(t, "fades", { ... })
            end)
            K.Theme.heading.look = look
            local H = K.Theme.heading
            local room = K.Space(H[look].room)
            assert.are.equal(look ~= "plain", room > 0)
            local w, pull = grouped(GROUPS)
            input.Fire(w.dd.button_cover, "OnLeave")
            assert.are.same({}, cut(pull))
            local list, down = W.rect(pull.frame), nil
            for i, it in ipairs(pull.items) do
                local r, text = W.rect(it.frame), W.rect(it.text)
                local head = i == 1 or i == 4 or i == 6
                -- an entry is where it is in a list without headings, its tick before it; the heading starts over the tick
                assert.are.equal(6 + 18 - (head and H.step or 0), text.left - list.left, i)
                assert.are.equal(16 + (head and i > 1 and room or 0), down and r.top - down or 16, i)
                down = r.top
                local marks = gold(it.frame)
                assert.are.equal(head and look ~= "plain" and 1 or 0, #marks, i)
                if head then
                    local c = K.Color("gold")
                    assert.are.same({ c[1], c[2], c[3], 1 }, W.PF.TextColor(it.text))
                    input.Fire(it.frame, "OnEnter")
                    assert.is_false(it.highlight:IsShown())
                    assert.is_nil(next(W.tooltip().lines or {}))
                    input.Fire(it.frame, "OnLeave")
                    input.Click(it.frame)
                    assert.is_true(w.dd.open)
                end
                if marks[1] then
                    local m = W.rect(marks[1])
                    if look == "band" then
                        assert.is_true(m.left < text.left and m.top >= r.top and m.bottom <= r.bottom)
                    else
                        assert.is_true(m.left > text.left + it.text:GetUnboundedStringWidth())
                    end
                    assert.are.equal(r.right, m.right)
                    local g = rawget(marks[1], "fades")
                    assert.are.same({ "HORIZONTAL", H[look].alpha, 0 }, { g[1], g[2].a, g[3].a }) -- it fades out
                end
            end
            -- as high as its entries and the room: nothing scrolls
            assert.are.equal(7 * 16 + 2 * room + 34, list.height)
            assert.are.equal(7 * 16 + 2 * room + 8, pull.itemFrame:GetHeight())
            assert.is_true(pull.items[5].check:IsShown())
            input.Click(pull.items[7].frame)
            assert.are.equal(4, w.value)
            C.AceGUI:Release(w)
        end)

        it("the pool gets a heading back as it was, whatever takes the list away: " .. look, function()
            W.set("SetAlpha", function() end)
            W.set("GetAlpha", function()
                return 1
            end)
            K.Theme.heading.look = look
            local function headers() -- of the pool, or new
                local out, looks = {}, {}
                for i = 1, 3 do
                    out[i] = C.AceGUI:Create("Dropdown-Item-Header")
                    out[i].frame:SetParent(host)
                    looks[i] = stock.look(out[i], stock.tree(W.host.frames), W.PF.LastCall)
                end
                for _, it in ipairs(out) do
                    C.AceGUI:Release(it)
                end
                return looks
            end
            local was = headers()
            local w, pull
            for _, go in ipairs({
                function()
                    input.Click(w.dd.button_cover)
                end,
                function() -- a name that comes late: filled again while it is open
                    w:OnTokenData()
                    C.H.RunTimers(C.env.GetTime() + 1)
                    W.settle()
                    assert.is_true(w.dd.open)
                    assert.are.equal(7, #pull.items)
                    input.Click(pull.items[2].frame)
                end,
                function() end,
            }) do
                w, pull = grouped(GROUPS)
                go()
                C.AceGUI:Release(w)
                for i, now in ipairs(headers()) do
                    assert.are.same({}, stock.differ(was[i], now))
                end
            end
        end)
    end

    -- AceGUI's scrolling divides by the entries' height less their view's, and the client raises on x / 0
    for _, case in ipairs({ { 35, 3 }, { 34, 7 } }) do
        it(("%d rows, %d of them headings, as high as the view: not equal to it"):format(case[1], case[2]), function()
            local n, groups = case[1] - case[2], {}
            for i = 1, n do
                local g = (i - 1) % case[2] + 1
                groups[g] = groups[g] or { label = "Group " .. g, items = {} }
                table.insert(groups[g].items, { key = i, text = "Name " .. i })
            end
            local room = K.HeadingRoom()
            for _, off in ipairs({ 0, 0.0001, -0.0001, 0.3, -0.3 }) do -- a UI scale's heights are not whole
                K.HeadingRoom = function()
                    return room + off / (case[2] - 1)
                end
                local w, pull = grouped(groups)
                local s = pull.scrollStatus
                local function fine()
                    assert.is_true(math.abs(pull.scrollFrame:GetHeight() - pull.itemFrame:GetHeight()) > 0.9, off)
                    assert.is_true(s.offset == s.offset and s.scrollvalue == s.scrollvalue, off) -- no 0 / 0
                end
                pull:FixScroll()
                fine()
                for _, turn in ipairs({ -1, 1 }) do
                    input.Fire(pull.scrollFrame, "OnMouseWheel", turn)
                    fine()
                end
                assert.is_true(W.rect(pull.items[#pull.items].frame).bottom <= W.rect(pull.scrollFrame).bottom)
                C.AceGUI:Release(w)
            end
        end)
    end

    it("the pool gets a heading back as it was, also when something raises on the way", function()
        local function header()
            local it = C.AceGUI:Create("Dropdown-Item-Header")
            it.frame:SetParent(host)
            local look = stock.look(it, stock.tree(W.host.frames), W.PF.LastCall)
            C.AceGUI:Release(it)
            return look
        end
        W.set("SetAlpha", function() end)
        W.set("GetAlpha", function()
            return 1
        end)
        local was = header()
        for _, name in ipairs({ "LayHeading", "HideTip" }) do
            local fn = K[name]
            local dd = C.AceGUI:Create("Dropdown")
            K[name] = function()
                error("here", 0)
            end
            pcall(K.Parts.addHeading, dd, "a", "Group")
            pcall(C.AceGUI.Release, C.AceGUI, dd)
            K[name] = fn
            for i = #C.H.errors, 1, -1 do -- AceGUI reports what a callback raises
                assert.is_truthy(table.remove(C.H.errors, i):find("here", 1, true))
            end
            assert.are.same({}, stock.differ(was, header()), name)
        end
    end)

    it("a long list with headings: as high as any, all of it to scroll to; without headings it is as before", function()
        local a, b, flat = {}, {}, {}
        for i = 1, 30 do
            a[i], b[i] = { key = "a" .. i, text = "One " .. i }, { key = "b" .. i, text = "Two " .. i }
            flat[i], flat[i + 30] = a[i], b[i]
        end
        local w, pull = grouped({ { label = "A", items = a }, { label = "B", items = b } })
        assert.are.equal(600, pull.frame:GetHeight())
        assert.are.equal(62 * 16 + 8 + K.Space(K.Theme.heading.band.room), pull.itemFrame:GetHeight())
        assert.are.same({}, cut(pull))
        assert.is_true(pull.slider:IsShown())
        C.AceGUI:Release(w)
        w, pull = grouped({ { items = flat } })
        assert.are.equal(60 * 16 + 8, pull.itemFrame:GetHeight())
        for i, it in ipairs(pull.items) do
            assert.are.equal(2 + (i - 1) * 16, W.rect(it.frame).top - W.rect(pull.itemFrame).top)
            assert.are.same({}, gold(it.frame))
        end
        C.AceGUI:Release(w)
    end)
end)
