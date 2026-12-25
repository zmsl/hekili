-- tests/Forever/ui_kit_stock_spec.lua (lane EDITORS-OWNER1; owner 2026-12-23: a gold edge stood round half of Import): a kit part
-- borrows AceGUI's own widgets, and the options page gets them next. What a part puts on one or changes in it is gone once it is
-- given back: every frame, texture and text of it is as it was before the part had it.
local contract = require("Forever.helpers.kit_contract")
local stock = require("Forever.helpers.stock_look")

describe("a stock widget comes back from the kit as it was", function()
    local C, W, AceGUI
    before_each(function()
        C = contract.new()
        W, AceGUI = C.W, C.AceGUI
        W.set("SetAlpha", function(f, a)
            rawset(f, "__alpha", a)
        end)
        W.set("GetAlpha", function(f)
            return rawget(f, "__alpha") or 1
        end)
    end)

    local function look(w)
        return stock.look(w, stock.tree(W.host.frames), W.PF.LastCall)
    end

    local LONG = ("a word "):rep(12)
    local function field(w)
        w:SetLabel("Label")
        w:SetTooltip("tip", "footer")
        w:SetAdvanced(true)
        w:SetChanged("default 1")
        w:SetIssue("wrong")
    end
    -- what each part takes, all of it; `again` in a form row too
    local PARTS = {
        {
            "Button",
            "HekiliKitButton",
            function(w)
                w:SetText(LONG)
                w:SetAccent(true)
            end,
        },
        {
            "CheckBox",
            "HekiliKitToggle",
            function(w)
                field(w)
                w:SetTriState(true)
                w:SetType("radio")
                w:SetImage(136243, 0.1, 0.9, 0.1, 0.9)
                w:SetDescription(LONG)
                w:SetValue(true)
            end,
        },
        {
            "EditBox",
            "HekiliKitSlider",
            function(w)
                field(w)
                w:SetSliderValues(0, 1, 0.1)
                w:SetIsPercent(true)
                w:SetValue(0.5)
            end,
        },
        {
            "Dropdown",
            "HekiliKitChoice",
            function(w)
                field(w)
                w:SetBare(true)
                w:SetLook("quiet")
                w:SetMultiselect(true)
                w:SetList({ a = "A", b = LONG }, { "a", C.K.DIVIDER, "b" })
                w:SetItemValue("b", true)
            end,
        },
        {
            "Dropdown",
            "HekiliKitSelect",
            function(w)
                w:SetOptions({ label = "Label", items = { { key = "a", text = "A" } }, value = "gone", unknown = "%s?" })
            end,
        },
        {
            "EditBox",
            "HekiliCheckGrid",
            function(w)
                w:SetSearch("Search")
                w:SetFilter("a")
            end,
        },
    }
    for _, part in ipairs(PARTS) do
        local kind, kit, use = unpack(part)
        for _, how in ipairs({ "on its own", "in a form", "off" }) do
            it(kind .. " from " .. kit .. ", " .. how, function()
                local own = AceGUI:Create(kind)
                AceGUI:Release(own)
                assert.is_true(own == AceGUI:Create(kind)) -- as its own second user gets it
                local before = look(own)
                AceGUI:Release(own)
                local page = AceGUI:Create("HekiliKitPage")
                page.frame:SetPoint("TOPLEFT", C.env.UIParent, "TOPLEFT", 0, 0)
                page.frame:Show()
                local w = AceGUI:Create(kit)
                page:AddChild(w)
                use(w)
                if w.SetForm and how == "in a form" then
                    w:SetForm(true)
                end
                for _, width in ipairs({ 600, 90 }) do
                    page:SetWidth(width)
                    W.settle()
                end
                if w.SetDisabled and how == "off" then
                    w:SetDisabled(true, "why")
                end
                AceGUI:Release(page)
                local again = AceGUI:Create(kind)
                assert.is_true(again == own, "another one came from the pool")
                assert.are.same({}, stock.differ(before, look(again)))
            end)
        end
    end
end)
