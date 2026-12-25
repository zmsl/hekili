-- tests/Forever/ui_kit_stock_spec.lua (lane EDITORS-OWNER1; owner 2026-12-23: a gold edge stood round half of Import): a kit part
-- borrows AceGUI's own widgets, and the options page gets them next. What a part puts on one or changes in it is gone once it is
-- given back: every frame, texture and text of it is as it was before the part had it.
local contract = require("Forever.helpers.kit_contract")

local CALLS =
    { "SetTextColor", "SetVertexColor", "SetTextInsets", "SetFontObject", "SetScale", "SetJustifyH", "SetTexCoord" }

describe("a stock widget comes back from the kit as it was", function()
    local C, W, AceGUI
    before_each(function()
        C = contract.new()
        W, AceGUI = C.W, C.AceGUI
        W.set("SetMotionScriptsWhileDisabled", function(f, on)
            rawset(f, "__motion", on or nil)
        end)
        W.set("SetAlpha", function(f, a)
            rawset(f, "__alpha", a)
        end)
        W.set("GetAlpha", function(f)
            return rawget(f, "__alpha") or 1
        end)
    end)

    --- One line for each thing that tells `w`'s regions apart from another widget's, in the order they were made.
    local function look(w)
        local out, index = {}, {}
        for _, f in ipairs(W.host.frames) do
            local up = f
            while up and up ~= w.frame do
                up = rawget(up, "__parent")
            end
            if up then
                index[#index + 1], index[f] = f, #index + 1
            end
        end
        for i, f in ipairs(index) do
            local kind = rawget(f, "__stub")
            local function add(what, value)
                out[#out + 1] = ("%d %s %s = %s"):format(i, kind, what, tostring(value))
            end
            add("parent", index[rawget(f, "__parent")])
            add("shown", f == w.frame or f:IsShown() and true or false) -- the pool's own is hidden
            add("alpha", f:GetAlpha())
            add("mouse", rawget(f, "__mouse"))
            add("wheel", rawget(f, "__wheel"))
            add("motion", rawget(f, "__motion"))
            add("level", f:GetFrameLevel() - f:GetParent():GetFrameLevel())
            add("wrap", f:CanWordWrap() and true or false)
            for _, name in ipairs(CALLS) do
                local call = W.PF.LastCall(f, name)
                if name == "SetVertexColor" and call and call[1] == 1 and call[2] == 1 and call[3] == 1 then
                    call = nil -- as the client makes them
                end
                add(name, call and table.concat({ tostring(call[1]), tostring(call[2]), tostring(call[3]) }, " "))
            end
            for name, fn in pairs(rawget(f, "__scripts") or {}) do
                if f.hekiliSlider or f.hekiliOwner or not name:find("^OnEditFocus") then -- a hook stays; it does nothing now
                    add("script " .. name, fn)
                end
            end
            for n, p in ipairs(f ~= w.frame and rawget(f, "__points") or {}) do
                local places = {}
                for k = 1, 5 do
                    places[k] = type(p[k]) == "table" and "region " .. tostring(index[p[k]]) or tostring(p[k])
                end
                add("point " .. n, table.concat(places, " "))
            end
        end
        return out
    end
    -- the lines of only one of the two
    local function differ(before, after)
        local count, out = {}, {}
        for _, line in ipairs(before) do
            count[line] = (count[line] or 0) - 1
        end
        for _, line in ipairs(after) do
            count[line] = (count[line] or 0) + 1
        end
        for line, n in pairs(count) do
            if n ~= 0 then
                out[#out + 1] = (n > 0 and "now " or "was ") .. line
            end
        end
        table.sort(out)
        return out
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
        local stock, kit, use = unpack(part)
        for _, how in ipairs({ "on its own", "in a form", "off" }) do
            it(stock .. " from " .. kit .. ", " .. how, function()
                local own = AceGUI:Create(stock)
                AceGUI:Release(own)
                assert.is_true(own == AceGUI:Create(stock)) -- as its own second user gets it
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
                local again = AceGUI:Create(stock)
                assert.is_true(again == own, "another one came from the pool")
                assert.are.same({}, differ(before, look(again)))
            end)
        end
    end
end)
