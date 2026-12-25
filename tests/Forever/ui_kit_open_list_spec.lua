-- tests/Forever/ui_kit_open_list_spec.lua (1.3.0 lane LIST-WIDTH, owner 12-25: "drop down text can get truncated and there is no way to
-- read it"): the open list of every drop-down of the kit shows each entry whole, or in its tooltip where the window is not as wide.
local contract = require("Forever.helpers.kit_contract")
local input = require("vendor.wowui-harness.input")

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
end)
