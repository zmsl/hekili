-- tests/Forever/ui_kit_fields_spec.lua (APL editor plan, lane K0; design §2.5, V2, V3, V8, V31, V33, V34): the Input
-- field and the form row every field can take: one height, the theme's columns, the issue slot kept.
local contract = require("Forever.helpers.kit_contract")
local input = require("vendor.wowui-harness.input")
local mouse = require("Forever.helpers.mouse")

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

    it(
        "its box takes a click up to its edges, in a list's cell too; a search box's own signs stay beside the text",
        function()
            for _, o in ipairs({
                { label = "a" },
                { label = "a", unit = "s" },
                { cell = true },
                { label = "a", search = true },
            }) do
                local i = AceGUI:Create("HekiliKitInput")
                i:SetOptions(o)
                local page = form(400, i)
                local r = W.rect(i.box)
                for _, dx in ipairs(o.search and { r.width / 2 } or { 2, r.width / 2, r.width - 2 }) do
                    assert.is_true(i.edit == mouse.hit(W, r.left + dx, r.top + r.height / 2))
                end
                AceGUI:Release(page)
            end
        end
    )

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

    it("a flat drop-down shows what is picked in it, and gives the stock one back as it was", function()
        local c = AceGUI:Create("HekiliKitChoice")
        local dd, alpha = c.dd, nil
        rawset(dd.dropdown, "SetAlpha", function(_, a)
            alpha = a
        end)
        c:SetList({ a = "One", b = "Two" }, { "a", "b" })
        c:SetValue("a")
        c:SetFlat(true)
        local face = c.face
        assert.are.same({ 0, "One", true }, { alpha, face.fs:GetText(), face.fs:IsShown() })
        c:SetValue("b")
        assert.are.equal("Two", face.fs:GetText())
        AceGUI:Release(c)
        assert.are.same({ 1, false }, { alpha, face.fs:IsShown() })
        rawset(dd.dropdown, "SetAlpha", nil)
    end)

    it("takes and gives a | as one, which the client writes as || in the box", function()
        local f, told = AceGUI:Create("HekiliKitInput"), nil
        f:SetOptions({
            value = "a|b",
            onChange = function(text)
                told = text
            end,
        })
        form(100, f)
        assert.are.same({ "a|b", "a||b" }, { f.value, f.edit:GetText() })
        f.edit:SetText("||T132155:0||t")
        f.edit:GetScript("OnTextChanged")(f.edit, true)
        assert.are.same({ "|T132155:0|t", "|T132155:0|t" }, { f.value, told })
        f.parent:ReleaseChildren()
    end)

    it(
        "tells when the player leaves the box, Escape before that; a cell is the box alone, until it is released",
        function()
            local f = AceGUI:Create("HekiliKitInput")
            f:SetOptions({ label = "Value", value = "4", cell = true })
            form(100, f)
            W.settle()
            assert.are.equal(K.Metrics.ROW_H, W.rect(f.frame).height) -- as high as the drop-downs beside it
            assert.are.equal(0, rel(f.edit, f)[2]) -- no name over it
            local said = {}
            f:SetCallback("OnFocusLost", function(_, _, text)
                said[#said + 1] = "left with " .. text
            end)
            f:SetCallback("OnEscapePressed", function()
                said[#said + 1] = "escape"
                f:SetValue("4")
            end)
            f:Focus()
            W.type("5")
            assert.are.same({}, said) -- not per letter
            f.edit:ClearFocus()
            f:Focus()
            W.type("6")
            W.key("ESCAPE")
            assert.are.same({ "left with 45", "escape", "left with 4" }, said)
            f.parent:ReleaseChildren()
            local again = AceGUI:Create("HekiliKitInput")
            assert.is_false(again.cell)
            assert.is_true(again:FormHeight() > S.control)
        end
    )

    it("the box that has the keyboard looks so, until it leaves the box; a wrong value's edge wins", function()
        local f = AceGUI:Create("HekiliKitInput")
        f:SetOptions({
            validate = function(text)
                return text ~= "bad"
            end,
        })
        form(400, f)
        local function edge()
            local c = W.PF.ColorTexture(f.edges[1])
            for token, rgb in pairs(K.Theme.color) do
                if rgb[1] == c[1] and rgb[2] == c[2] and rgb[3] == c[3] then
                    return token
                end
            end
        end
        assert.are.equal("line", edge())
        f:Focus()
        assert.are.equal(K.Theme.look.keyboard.edge, edge())
        assert.are_not.equal("line", edge())
        f.edit:SetText("bad")
        f:SetValue("bad")
        assert.are.equal("bad", edge())
        f:SetValue("good")
        assert.are.equal(K.Theme.look.keyboard.edge, edge())
        W.key("ESCAPE")
        assert.are.equal("line", edge())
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
        input.Click(f.actionIcons[1].frame)
        f.actionIcons[2].frame:GetScript("OnClick")(f.actionIcons[2].frame)
        assert.are.same({ "open=a&b" }, seen)
        input.Fire(f.actionIcons[2].frame, "OnEnter")
        assert.are.same({ "Not now" }, W.tooltip().lines)
        f:SetDisabled(true)
        f.actionIcons[1].frame:GetScript("OnClick")(f.actionIcons[1].frame)
        assert.are.equal(1, #seen)
    end)

    it("an action's click takes the focus from any box first, its own too, and may give it back (K0 R2)", function()
        local log = {}
        local function boxed(name)
            return {
                ClearFocus = function()
                    log[#log + 1] = name .. " commits"
                end,
            }
        end
        local f = AceGUI:Create("HekiliKitInput")
        f:SetOptions({
            label = "Value",
            value = "ab",
            actions = {
                {
                    text = "x",
                    onClick = function(text)
                        log[#log + 1] = "clear " .. text
                        f:SetValue("")
                        f:Focus()
                    end,
                },
            },
        })
        form(700, f)
        AceGUI:SetFocus(boxed("slider"))
        input.Click(f.actionIcons[1].frame)
        assert.are.same({ "slider commits", "clear ab" }, log)
        assert.are.equal(f.edit, W.focus())
        W.type("c")
        input.Click(f.actionIcons[1].frame)
        assert.are.equal("clear c", log[3])
        W.type("d")
        assert.are.equal("d", f.value)
    end)

    it("a click whose commit turned the action off, or gave its icon another action, does nothing", function()
        local log = {}
        local f = AceGUI:Create("HekiliKitInput")
        local function actions(name, disabled)
            f:SetActions({
                {
                    text = "x",
                    disabled = disabled,
                    onClick = function()
                        log[#log + 1] = name
                    end,
                },
            })
        end
        actions("up")
        form(700, f)
        for _, commit in ipairs({
            function()
                f:SetDisabled(true)
            end,
            function()
                actions("delete") -- the pool hands the same icon out again
            end,
        }) do
            f:SetDisabled(false)
            local icon = f.actionIcons[1]
            AceGUI:SetFocus({ ClearFocus = commit })
            input.Click(icon.frame)
            assert.are.equal(icon, f.actionIcons[1])
            assert.are.same({}, log)
        end
        input.Click(f.actionIcons[1].frame)
        assert.are.same({ "delete" }, log)
    end)

    it("an icon looks off while it is off, whatever it draws", function()
        local w = AceGUI:Create("HekiliKitIcon")
        local look = {}
        w.tex.SetDesaturated = function(_, on)
            look[1] = on
        end
        w.tex.SetAlpha = function(_, a)
            look[2] = a
        end
        w.fs.SetAlpha = function(_, a)
            look[3] = a
        end
        w:SetOptions({ icon = "UI-RefreshButton", disabled = true })
        assert.is_true(look[1])
        assert.is_true(look[2] < 1 and look[3] < 1)
        w:SetDisabled(false)
        assert.are.same({ false, 1, 1 }, look)
    end)

    it(
        "the icon button: an atlas, a texture file or a short text, in a hit square of its own; a tip while off",
        function()
            local w = AceGUI:Create("HekiliKitIcon")
            w.frame:SetPoint("TOPLEFT", C.env.UIParent, "TOPLEFT", 0, 0)
            w.frame:Show()
            local drawn = {}
            w.tex.SetAtlas = function(_, a)
                drawn[#drawn + 1] = "atlas " .. a
            end
            w.tex.SetTexture = function(_, t)
                drawn[#drawn + 1] = "file " .. tostring(t)
            end
            w:SetOptions({ icon = "UI-RefreshButton", size = 16, hit = 28, tip = "Reset {spell:6603}", disabled = true })
            assert.are.equal(28, w:MinWidth())
            w:KitPlace(28, 28)
            assert.are.equal(16, W.rect(w.tex).width)
            input.Fire(w.frame, "OnEnter")
            assert.are.same({ "Reset <spell 6603>" }, W.tooltip().lines)
            w:SetOptions({ texture = "Interface\\common\\help-i", size = 20 })
            assert.are.equal(20, w:MinWidth())
            assert.is_false(w.disabled)
            w:SetOptions({ text = "{ }", hit = 28 })
            assert.is_false(w.tex:IsShown())
            assert.are.equal("{ }", w.fs:GetText())
            w:SetIcon("UI-RefreshButton", 16) -- as every caller before it: the hit square is the icon's
            assert.are.equal(16, w:MinWidth())
            assert.is_true(w.tex:IsShown())
            assert.are.same(
                { "atlas UI-RefreshButton", "file Interface\\common\\help-i", "atlas UI-RefreshButton" },
                drawn
            )
            local fresh, again = C.recycles("HekiliKitIcon", function(i)
                i:SetOptions({ text = "x", hit = 40, tip = "t", disabled = true })
            end)
            assert.are.same(fresh, again)
        end
    )

    it("a choice, a toggle and a slider in a form take actions too, handed their value; off with the field", function()
        local seen = {}
        local s = AceGUI:Create("HekiliKitSlider")
        s:SetForm(true)
        s:SetValue(30)
        s:SetActions({
            {
                text = "x",
                onClick = function(v)
                    seen[#seen + 1] = v
                end,
            },
            { text = "y", disabled = true },
        })
        form(700, s)
        input.Click(s.actionIcons[1].frame)
        s:SetDisabled(true)
        input.Click(s.actionIcons[1].frame)
        s:SetDisabled(false)
        assert.is_true(s.actionIcons[2].disabled)
        assert.is_false(s.actionIcons[1].disabled)
        assert.are.same({ 30 }, seen)
        local icon = K.live.HekiliKitIcon
        s:SetActions(nil)
        assert.are.equal(icon - 2, K.live.HekiliKitIcon)
    end)

    it(
        "lays out on the form's columns: label, field, icon action; the slot is there with or without an issue",
        function()
            local f = AceGUI:Create("HekiliKitInput")
            f:SetOptions({ label = "Value", actions = { { text = "{ }" } } })
            local gap = K.Metrics.GAP
            form(S.label + gap + S.field + gap + S.action, f)
            assert.are.equal(S.control + S.issue, W.rect(f.frame).height)
            local box, act = rel(f.box, f), rel(f.actionIcons[1].frame, f)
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

    it("two actions stand side by side at the row's end; the name is centred on its control", function()
        local gap = K.Metrics.GAP
        for _, kind in ipairs({ "HekiliKitInput", "HekiliKitChoice", "HekiliKitToggle", "HekiliKitSlider" }) do
            local f = AceGUI:Create(kind)
            f:SetLabel("Value")
            f:SetForm(true)
            f:SetActions({ { text = "a" }, { text = "b" } })
            form(700, f)
            local a, b = rel(f.actionIcons[1].frame, f), rel(f.actionIcons[2].frame, f)
            assert.are.equal(a[1] + S.action + gap, b[1], kind)
            assert.are.same({ S.action, S.action, a[2] }, { a[3], b[3], b[2] }, kind)
            assert.is_true(b[1] + b[3] <= 700, kind)
            local label = rel(f.label, f)
            assert.is_true(label[4] > 0 and math.abs(label[2] + label[4] / 2 - S.control / 2) <= 1, kind)
        end
    end)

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
        f.previewTex.SetColorTexture = function()
            tex = "empty"
        end
        f:SetOptions({
            preview = function(text)
                if text == "bad" then
                    return nil, false, "No icon found."
                elseif text == "none" then
                    return nil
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
        f:SetValue("none") -- no icon given: its square stays, with the box's own ground, so that the field still begins there
        assert.are.same({ "empty", "" }, { tex, f.issueFs:GetText() })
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

    -- (K0b) the columns are the form's: one row's action, edge or missing label moves no other row's box
    describe("the form's columns", function()
        local RED = "%s wide: left %s, right %s"
        local function input_(o)
            local f = AceGUI:Create("HekiliKitInput")
            f:SetOptions(o)
            return f
        end
        local function edges(f, region) -- the box's left and right in the form
            local r = rel(region or f.box, f)
            return r[1], r[1] + r[3]
        end
        local function same(a, b, width, ra, rb)
            local al, ar = edges(a, ra)
            local bl, br = edges(b, rb)
            assert.are.equal(RED:format(width, al, ar), RED:format(width, bl, br))
        end

        it("a row with an action and a row without share both edges at every width", function()
            local a = input_({ label = "Value", actions = { { text = "{ }" } } })
            local b = input_({ label = "Name" })
            local page = form(900, a, b)
            for _, width in ipairs({ 900, 574, 560, 394, 380, 200 }) do
                page:SetWidth(width)
                same(a, b, width)
                assert.is_true(rel(a.actionIcons[1].frame, a)[1] + S.action <= width)
            end
        end)

        it("an advanced row's box starts where the others' do", function()
            local a, b = input_({ label = "Value" }), input_({ label = "Name" })
            a:SetAdvanced(true)
            local page = form(900, a, b)
            for _, width in ipairs({ 900, 420, 300 }) do
                page:SetWidth(width)
                same(a, b, width)
                local l, n = rel(a.label, a), rel(b.label, b)
                assert.are.equal(l[1] + l[3], n[1] + n[3]) -- the edge takes its room from the name
                assert.are.equal(K.Metrics.EDGE, l[1])
            end
        end)

        it(
            "a slider takes the same row: its bar and value box fill the field column, its issue has the slot",
            function()
                local s = AceGUI:Create("HekiliKitSlider")
                s:SetLabel("Max Targets")
                s:SetForm(true)
                local b = input_({ label = "Name", actions = { { text = "{ }" } } })
                local page = form(900, s, b)
                for _, width in ipairs({ 900, 420, 300 }) do
                    page:SetWidth(width)
                    local l, r = edges(b)
                    local bar, box = rel(s.slider, s), rel(s.box.frame, s)
                    assert.are.same({ l, r }, { bar[1], box[1] + box[3] })
                    assert.are.equal(K.Metrics.VALUE_W, box[3])
                    assert.are.equal(K.Metrics.GAP, box[1] - bar[1] - bar[3])
                    for _, x in ipairs({ bar, box }) do
                        assert.is_true(math.abs(S.control / 2 - x[2] - x[4] / 2) < 1) -- centred on the control band
                    end
                    assert.are.equal(S.control + S.issue, W.rect(s.frame).height)
                end
                s:SetIssue("Too many.")
                assert.are.equal((edges(b)), rel(s.issueFs, s)[1])
            end
        )

        it("a row without a label spans the label and the field; alone, the whole width", function()
            local a, b = input_({ label = "Value", actions = { { text = "{ }" } } }), input_({})
            local page = form(900, a, b)
            local _, right = edges(a)
            assert.are.same({ 0, right }, { edges(b) })
            AceGUI:Release(page)
            b = input_({})
            form(700, b)
            assert.are.same({ 0, 700 }, { edges(b) })
        end)

        it("narrower: the box shrinks to its minimum, then the name", function()
            local a = input_({ label = "Value" })
            local page = form(S.label + 8 + 200, a)
            assert.are.same({ S.label, 200 }, { rel(a.label, a)[3], rel(a.box, a)[3] })
            page:SetWidth(180 + 8 + K.Metrics.CHOICE_MIN)
            assert.are.same({ 180, K.Metrics.CHOICE_MIN }, { rel(a.label, a)[3], rel(a.box, a)[3] })
        end)

        it("are worked out once a layout, on the form, and follow a row's new action or a hidden one", function()
            local rows = {}
            for i = 1, 5 do
                rows[i] = input_({ label = "Row " .. i })
            end
            local calls, own = 0, K.Columns
            K.Columns = function(...)
                calls = calls + 1
                return own(...)
            end
            local page = form(500, unpack(rows))
            calls = 0
            page:SetWidth(480)
            assert.are.equal(1, calls)
            local _, wide = edges(rows[1])
            rows[5]:SetActions({ { text = "{ }" } })
            local _, narrow = edges(rows[1])
            assert.are.equal(S.action + K.Metrics.GAP, wide - narrow)
            K.SetHidden(rows[5], true)
            assert.are.equal(wide, (select(2, edges(rows[1]))))
        end)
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

-- one meaning for every control that takes an options table: it says all of it, and what is left out goes back to what a
-- new control has. What is to stay is changed by its own setter.
describe("the UI kit's SetOptions", function()
    local FULL = {
        HekiliKitInput = {
            label = "Name",
            tip = "Help",
            value = "x",
            placeholder = "p",
            unit = "sec",
            monospace = true,
            validate = function()
                return false, "No."
            end,
            preview = function()
                return 1
            end,
            actions = { { text = "+" } },
            search = true,
            disabled = true,
            reason = "Off.",
            onChange = print,
        },
        HekiliKitSelect = {
            label = "Name",
            tip = "Help",
            value = "x",
            items = { { key = "a", text = "A" } },
            search = {},
            unknown = "%s?",
            disabled = true,
            reason = "Off.",
            onChange = print,
        },
        HekiliKitCode = {
            label = "Code",
            help = "Help",
            text = "a|b",
            lines = { 2, 4 },
            pack = {
                colors = {},
                tokenize = function()
                    return {}
                end,
            },
            readOnly = true,
            tip = print,
            onOpen = print,
            hint = true,
            actions = { { text = "+" } },
            disabled = true,
            reason = "Off.",
            onChange = print,
        },
        HekiliKitText = {
            text = "ab",
            spans = { { from = 1, to = 1, key = 1 } },
            colors = {},
            tip = print,
            onOpen = print,
        },
        HekiliKitList = {
            rows = { { key = "a", text = "A", icon = 1 } },
            selected = "a",
            empty = "Nothing",
            onSelect = print,
            onActivate = print,
            height = 90,
            columns = { { key = "marker", width = 20 }, { key = "text", width = "fill" } },
            handle = true,
            tip = print,
            detail = function() end,
            detailMode = "always",
            children = function() end,
        },
        HekiliKitIcon = { text = "x", size = 10, hit = 30, tip = "t", disabled = true, reason = "Off." },
        HekiliKitNotice = { text = "x", tone = "error", action = { text = "Go", onClick = print } },
    }
    for typeName, full in pairs(FULL) do
        it(typeName .. " keeps nothing it is not given again", function()
            local C = contract.new()
            local host = C.host(400, 300)
            local function used(...)
                local w = C.AceGUI:Create(typeName)
                w.frame:SetParent(host)
                w.frame:SetPoint("TOPLEFT")
                w.frame:Show()
                w:SetWidth(300)
                for _, o in ipairs({ ... }) do
                    w:SetOptions(o)
                end
                local state = contract.state(w)
                for _, v in pairs(state) do
                    if type(v) == "table" and not v.shown then
                        v.text = nil -- nobody sees it
                    end
                end
                for _, k in ipairs({ "stamp", "spot", "knownN", "knownW", "knownPx", "knownFont", "knownSize" }) do
                    state[k] = nil -- the list's counters, the code box's table of heights
                end
                state.controls = #(w.children or {})
                for _, k in ipairs({
                    "tip",
                    "onOpen",
                    "pack",
                    "spans",
                    "colors",
                    "detail",
                    "tipOf",
                    "childrenOf",
                    "validate",
                    "preview",
                }) do
                    state["has " .. k] = w[k] ~= nil and w[k] ~= false
                end
                for _, e in ipairs({ "OnValueChanged", "OnSelect", "OnActivate" }) do
                    state["hears " .. e] = w.events[e] ~= nil
                end
                return state
            end
            assert.are.same(used({}), used(full, {}))
            assert.are.same({}, C.H.errors)
        end)
    end
end)
