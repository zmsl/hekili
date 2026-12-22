-- tests/Forever/ui_kit_fields_spec.lua (APL editor plan, lane K0; design §2.5, V2, V3, V8, V31, V33, V34): the Input
-- field and the form row every field can take: one height, the theme's columns, the issue slot kept.
local contract = require("Forever.helpers.kit_contract")
local input = require("vendor.wowui-harness.input")

describe("the UI kit Input", function()
    local C, W, K, AceGUI, S
    before_each(function()
        C = contract.new()
        W, K, AceGUI = C.W, C.K, C.AceGUI
        S = K.Theme.size
    end)
    after_each(function()
        assert.are.same({}, C.H.errors)
    end)

    local function form(width, ...)
        local page = AceGUI:Create("HekiliKitPage")
        page:SetStyle({ gap = 0 })
        page.frame:SetPoint("TOPLEFT", C.env.UIParent, "TOPLEFT", 0, 0)
        page.frame:Show()
        for _, f in ipairs({ ... }) do
            page:AddChild(f)
        end
        page:SetWidth(width)
        return page
    end

    local function rel(region, field) -- { left, top, width, height } from the field's top left
        local r, f = W.rect(region), W.rect(field.frame)
        return { r.left - f.left, r.top - f.top, r.width, r.height }
    end

    it("typing updates value, valid and message, then tells the caller; it writes nothing else (sealed)", function()
        local seen, got = {}, {}
        C.sealed(function()
            local f = AceGUI:Create("HekiliKitInput")
            f:SetOptions({
                label = "Max {spell:6603}",
                tip = "How many.",
                value = "4",
                placeholder = "any",
                unit = "sec",
                monospace = true,
                validate = function(text)
                    return text ~= "45", text == "45" and "Too many." or text == "456" and "A lot." or nil
                end,
                onChange = function(text)
                    seen[#seen + 1] = { text, f.value, f.valid, f.message }
                end,
            })
            form(600, f)
            assert.are.same({ "4", true }, { f.value, f.valid })
            assert.are.equal(f.value, f:GetValue())
            f:SetValue("4") -- the caller's own set: no callback
            f:Focus()
            assert.are.equal(f.edit, W.focus())
            W.type("5")
            got.slot = f.issueFs:GetText()
            input.Fire(f.edit, "OnEnter")
            got.tip = W.tooltip().lines
            W.type("6")
            W.key("ESCAPE")
            assert.is_nil(W.focus())
            AceGUI:Release(f.parent)
            assert.are.same({}, { f.value, f.valid, f.message }) -- valid until the release
        end)
        assert.are.same({ { "45", "45", false, "Too many." }, { "456", "456", true, "A lot." } }, seen)
        assert.are.equal("Too many.", got.slot)
        assert.are.same({ "Max <spell 6603>", "How many.", "Too many." }, got.tip)
    end)

    it("the sealed run refuses a write put off to a timer or the next frame (the helper's own check)", function()
        for _, defer in ipairs({
            function(fn)
                C.env.C_Timer.After(0, fn)
            end,
            function(fn)
                local f = C.env.CreateFrame("Frame", nil, C.env.UIParent)
                f:SetScript("OnUpdate", fn)
                f:Show()
            end,
        }) do
            local ok, err = pcall(C.sealed, function()
                defer(function()
                    C.env.Planted = true
                end)
            end)
            assert.is_false(ok)
            assert.is_truthy(tostring(err):find("Planted", 1, true), err)
        end
        C.H.errors = {}
    end)

    it(
        "the sealed run fails on a timer left over, whatever its delay; a cancelled one is none (its own check)",
        function()
            local plant = function()
                C.env.Planted = true
            end
            for _, start in ipairs({
                function()
                    C.env.C_Timer.After(5, plant)
                end,
                function()
                    C.env.C_Timer.NewTimer(3600, plant)
                end,
                function()
                    C.env.C_Timer.NewTicker(0.5, function() end)
                end,
            }) do
                local ok, err = pcall(C.sealed, start)
                assert.is_false(ok)
                assert.is_truthy(tostring(err):find("left over", 1, true), err)
            end
            C.sealed(function()
                C.env.C_Timer.NewTimer(5, plant):Cancel()
            end)
        end
    )

    it(
        "the sealed run refuses a write to the caller's tables, or one level below ns or the addon (its own check)",
        function()
            local mine = { rows = { { key = "a" } } }
            for want, write in pairs({
                ["mine.rows[1].key (a -> b)"] = function()
                    mine.rows[1].key = "b"
                end,
                ["ns.SettingsPage.planted (nil -> true)"] = function()
                    C.H.ns.SettingsPage.planted = true
                end,
                ["addon.State.planted (nil -> true)"] = function()
                    rawset(C.H.Hekili.State, "planted", true)
                end,
            }) do
                local ok, err = pcall(C.sealed, write, nil, { mine = mine })
                assert.is_false(ok, want)
                assert.is_truthy(tostring(err):find(want, 1, true), err)
            end
        end
    )

    it("Enter and Tab in the focused box are the owner's to answer; a disabled box takes no text", function()
        local f = AceGUI:Create("HekiliKitInput")
        local keys = {}
        for _, e in ipairs({ "OnEnterPressed", "OnTabPressed" }) do
            f:SetCallback(e, function(_, event, text)
                keys[#keys + 1] = event .. "=" .. text
            end)
        end
        form(600, f)
        f:SetValue("x")
        f:Focus()
        W.key("ENTER")
        W.key("TAB")
        assert.are.same({ "OnEnterPressed=x", "OnTabPressed=x" }, keys)
        local enabled
        f.edit.SetEnabled = function(_, on) -- the stub client answers no IsEnabled
            enabled = on
        end
        f:SetDisabled(true)
        assert.is_nil(W.focus())
        assert.is_false(enabled)
    end)

    it("an action hands the caller the text; the tip shows while it is off, and an off one hands nothing", function()
        local seen = {}
        local f = AceGUI:Create("HekiliKitInput")
        local function act(name)
            return function(text)
                seen[#seen + 1] = name .. "=" .. text
            end
        end
        f:SetOptions({
            label = "Value",
            value = "a&b",
            actions = {
                { text = "{ }", tip = "Open it", onClick = act("open") },
                { icon = "UI-RefreshButton", tip = "Not now", disabled = true, onClick = act("reset") },
            },
        })
        form(700, f)
        input.Click(f.actionButtons[1])
        f.actionButtons[2]:GetScript("OnClick")(f.actionButtons[2])
        assert.are.same({ "open=a&b" }, seen)
        input.Fire(f.actionButtons[2], "OnEnter")
        assert.are.same({ "Not now" }, W.tooltip().lines)
        f:SetDisabled(true)
        f.actionButtons[1]:GetScript("OnClick")(f.actionButtons[1])
        assert.are.equal(1, #seen)
    end)

    it(
        "lays out on the form's columns: label, field, icon action; the slot is there with or without an issue",
        function()
            local f = AceGUI:Create("HekiliKitInput")
            f:SetOptions({ label = "Value", actions = { { text = "{ }" } } })
            local gap = K.Metrics.GAP
            form(S.label + gap + S.field + gap + S.action, f)
            assert.are.equal(S.control + S.issue, W.rect(f.frame).height)
            local box, act = rel(f.box, f), rel(f.actionButtons[1], f)
            assert.are.same({ S.label + gap, 0, S.field, S.control }, box)
            assert.are.same({ S.label + gap + S.field + gap, (S.control - S.action) / 2, S.action, S.action }, act)
            f:SetIssue("Not a number.")
            assert.are.equal(S.control + S.issue, W.rect(f.frame).height)
            assert.are.same(box, rel(f.box, f))
            local slot = rel(f.issueFs, f)
            assert.is_true(slot[2] >= S.control and slot[2] + slot[4] <= S.control + S.issue)
            -- a preview takes its square from the field's left; the field column stays
            f:SetPreview(function()
                return 134400
            end)
            box = rel(f.box, f)
            assert.are.equal(S.label + gap + S.field, box[1] + box[3])
            assert.are.same({ S.label + gap, 0, S.control, S.control }, rel(f.previewTex, f))
            f:SetBare(true) -- no label (a dialog's one box): the whole width
            assert.are.equal(0, rel(f.previewTex, f)[1])
        end
    )

    it("SetValidate(nil) takes its issue away; the caller's own issue stays", function()
        local f = AceGUI:Create("HekiliKitInput")
        form(600, f)
        f:SetValidate(function()
            return false, "Empty."
        end)
        assert.are.same({ false, "Empty.", "Empty." }, { f.valid, f.message, f.issueFs:GetText() })
        f:SetValidate(nil)
        assert.are.same({ true, "" }, { f.valid, f.issueFs:GetText() })
        assert.is_nil(f.issue)
        f:SetIssue("Mine.")
        f:SetValidate(nil)
        f:SetValue("x")
        assert.are.equal("Mine.", f.issueFs:GetText())
    end)

    it("a preview that finds nothing draws the question mark and its message, until it finds one", function()
        local f = AceGUI:Create("HekiliKitInput")
        local tex
        f.previewTex.SetTexture = function(_, t)
            tex = t
        end
        f:SetOptions({
            preview = function(text)
                if text == "bad" then
                    return nil, false, "No icon found."
                end
                return 132120
            end,
        })
        form(600, f)
        assert.are.same({ 132120, "" }, { tex, f.issueFs:GetText() })
        f:SetValue("bad")
        assert.are.same({ 134400, "No icon found." }, { tex, f.issueFs:GetText() })
        assert.are.same({ true, "No icon found.", "warning" }, { f.valid, f.message, f.issueTone }) -- validate alone judges
        f:SetValidate(function()
            return false, "Too long."
        end)
        assert.are.same({ "Too long.", "error" }, { f.message, f.issueTone }) -- its message goes first
        f:SetValidate(nil)
        assert.are.equal("No icon found.", f.issueFs:GetText())
        f:SetValue("good")
        assert.are.same({ 132120, "" }, { tex, f.issueFs:GetText() })
        assert.is_nil(f.message)
        f:SetValue("bad")
        f:SetPreview(nil)
        assert.are.equal("", f.issueFs:GetText())
    end)

    it("a choice, a toggle and an input in a form share the pitch and the field column, at every width", function()
        local a, b, c =
            AceGUI:Create("HekiliKitInput"), AceGUI:Create("HekiliKitChoice"), AceGUI:Create("HekiliKitToggle")
        a:SetLabel("Name")
        b:SetLabel("Entry Type")
        b:SetList({ x = "Use Ability" }, { "x" })
        b:SetForm(true)
        c:SetLabel("Enabled")
        c:SetForm(true)
        local page = form(900, a, b, c)
        for _, width in ipairs({ 900, 566, 500, 420 }) do
            page:SetWidth(width)
            local x = rel(a.box, a)
            assert.are.same({ x[1], x[3] }, { rel(b.dd.frame, b)[1], rel(b.dd.frame, b)[3] }, "width " .. width)
            assert.are.equal(x[1], rel(c.cb.frame, c)[1])
            assert.is_true(x[1] + x[3] <= width)
            for i, f in ipairs({ a, b, c }) do
                assert.are.equal((i - 1) * (S.control + S.issue), W.rect(f.frame).top - W.rect(page.frame).top)
                assert.are.equal(0, rel(f.label, f)[1]) -- beside, never stacked
                assert.is_true(rel(f.label, f)[2] < S.control)
            end
        end
        assert.are.equal(
            S.field,
            (function()
                page:SetWidth(900)
                return rel(b.dd.frame, b)[3]
            end)()
        )
    end)

    it("comes back clean from the pool, as do the choice and the toggle after a form", function()
        local fresh, again = C.recycles("HekiliKitInput", function(f)
            f:SetOptions({
                label = "L",
                tip = "T",
                value = "v",
                placeholder = "p",
                unit = "u",
                monospace = true,
                disabled = true,
                preview = function() end,
                actions = { { text = "x" } },
                validate = function()
                    return false, "no"
                end,
                onChange = error,
            })
            f:SetBare(true)
            f:SetAdvanced(true)
            f:SetForm(false)
            f:SetWidth(600)
        end)
        assert.are.same(fresh, again)
        for _, t in ipairs({ "HekiliKitChoice", "HekiliKitToggle" }) do
            fresh, again = C.recycles(t, function(f)
                f:SetLabel("L")
                f:SetForm(true)
                f:SetIssue("no", "warning")
                f:SetWidth(600)
            end)
            assert.are.same(fresh.issueFs, again.issueFs)
            assert.are.same({ fresh.form, fresh.issue, fresh.label }, { again.form, again.issue, again.label })
        end
    end)
end)
