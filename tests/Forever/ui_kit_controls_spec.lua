-- tests/Forever/ui_kit_controls_spec.lua (UI kit core, lane B; review 3.1, 3.2, L4): a headless build and release of
-- every kit control on the harness's frames (their sizes are stubs, so geometry is the solver spec's; this proves the
-- controls build, lay out, recycle and release without errors), the recycling hygiene (OnAcquire resets every field),
-- the host contract through the real AceConfigDialog (width in, height out; the arg reaches the page; a later height
-- change asks the host to lay out again), late spell and item data, and the gallery's build and soak.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")
local fake = require("Game.State.helpers.fake_api")
local focus = require("Forever.helpers.editbox_focus")

local UNKNOWN = 999999 -- the fake client knows no spell by this id (below)
local LATE_ITEM = 424242 -- an item the client has not cached yet

local fakeNew = fake.new
local function boot()
    fake.new = function(...)
        local api, ctl = fakeNew(...)
        local get = api.C_Spell.GetSpellInfo
        api.C_Spell.GetSpellInfo = function(id)
            if id == UNKNOWN then
                return nil
            end
            return get(id)
        end
        ctl.items[LATE_ITEM] = { "Late Item", "INVTYPE_NON_EQUIP", 0, 0, uncached = true }
        return api, ctl
    end
    local ok, H = pcall(headless.new, { character = ww.character(), pack = ww.PACK })
    fake.new = fakeNew
    assert(ok, H)
    assert.are.same({}, H.loadErrors)
    return H
end

local TYPES = {
    "HekiliKitPage",
    "HekiliKitCard",
    "HekiliKitRow",
    "HekiliKitText",
    "HekiliKitDivider",
    "HekiliKitButton",
    "HekiliKitToggle",
    "HekiliKitSlider",
    "HekiliKitChoice",
    "HekiliStatus",
    "HekiliSegmented",
    "HekiliCheckGrid",
    "HekiliKitIcon",
    "HekiliSpecHeader",
    "HekiliPresetPicker",
}

describe("the UI kit controls, headless", function()
    local H, K, AceGUI
    before_each(function()
        H = boot()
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

    -- one of each control in every state, on a page
    local function fill(page)
        local row = AceGUI:Create("HekiliKitRow")
        page:AddChild(row)
        local card = AceGUI:Create("HekiliKitCard")
        card:SetTitle("Card {spell:6603}")
        card:SetBlurb("A blurb")
        local reset = AceGUI:Create("HekiliKitButton")
        reset:SetText("Reset")
        card:SetAction(reset)
        page:AddChild(card)
        for _, t in ipairs({ "HekiliKitToggle", "HekiliKitSlider", "HekiliKitChoice" }) do
            for _, st in ipairs({ "plain", "changed", "advanced", "disabled" }) do
                local f = AceGUI:Create(t)
                f:SetLabel(t .. " " .. st .. " {spell:6603}")
                f:SetTooltip("tip", "Default: x")
                if t == "HekiliKitSlider" then
                    f:SetSliderValues(0, 100, 1)
                    f:SetValue(40)
                elseif t == "HekiliKitChoice" then
                    f:SetList({ a = "{spell:6603} A", b = "B" }, { "a", "b" })
                    f:SetValue("a")
                else
                    f:SetValue(true)
                end
                f:SetChanged(st == "changed" and "default 1" or nil)
                f:SetAdvanced(st == "advanced")
                f:SetDisabled(st == "disabled")
                card:AddChild(f)
            end
        end
        local text = AceGUI:Create("HekiliKitText")
        text:SetText("Text {spell:6603}")
        text:SetColor("dim")
        card:AddChild(text)
        local d = AceGUI:Create("HekiliKitDivider")
        d:SetStyle({ span = "full" })
        card:AddChild(d)
        local b = AceGUI:Create("HekiliKitButton")
        b:SetText("Button")
        row:AddChild(b)
        return card
    end

    it("registers every kit type with AceGUI", function()
        for _, t in ipairs(TYPES) do
            assert.are.equal(1, AceGUI:GetWidgetVersion(t), t)
        end
    end)

    it("builds every control in every state, lays it out at a width, and releases all of it", function()
        local before = live()
        local page = AceGUI:Create("HekiliKitPage")
        page:PauseLayout()
        fill(page)
        page:ResumeLayout()
        page:SetWidth(600)
        assert.is_true(type(page.frame.height) == "number" and page.frame.height > 0)
        page:SetWidth(240) -- narrow: labels above, one more layout, nothing rebuilt
        page:SetWidth(0) -- the first layout before frames have a size
        assert.are.same({}, H.errors)
        assert.is_true(live() > before + 10)
        AceGUI:Release(page)
        assert.are.equal(before, live())
        assert.are.same({}, H.errors)
    end)

    it(
        "shows a disabled toggle's or choice's tooltip over its box and drop-down too, and clears that on release",
        function()
            local lines = {}
            rawset(H.env.GameTooltip, "AddLine", function(_, t)
                lines[#lines + 1] = t
            end)
            -- the client: a disabled Button fires no OnEnter unless SetMotionScriptsWhileDisabled(true) (S9F M1)
            local function track(b)
                local st = { enabled = true, motion = false }
                rawset(b, "Disable", function()
                    st.enabled = false
                end)
                rawset(b, "Enable", function()
                    st.enabled = true
                end)
                rawset(b, "SetMotionScriptsWhileDisabled", function(_, v)
                    st.motion = v and true or false
                end)
                st.enter = function()
                    if st.enabled or st.motion then
                        b:GetScript("OnEnter")(b)
                    end
                end
                return st
            end
            for _, kind in ipairs({ "HekiliKitToggle", "HekiliKitChoice" }) do
                local f = AceGUI:Create(kind)
                local sts = {}
                for _, b in ipairs(kind == "HekiliKitToggle" and { f.cb.frame } or { f.dd.button, f.dd.button_cover }) do
                    sts[#sts + 1] = track(b)
                end
                f:SetLabel("x")
                f:SetTooltip(nil, "Select a priority to change this setting.")
                f:SetDisabled(true)
                for _, st in ipairs(sts) do
                    lines = {}
                    st.enter()
                    assert.are.same({ "Select a priority to change this setting." }, lines)
                end
                AceGUI:Release(f)
                for _, st in ipairs(sts) do
                    assert.is_false(st.motion) -- pooled: AceConfigDialog's own disabled widget stays stock
                end
            end
            assert.are.same({}, H.errors)
            rawset(H.env.GameTooltip, "AddLine", nil)
        end
    )

    it("resets every field when a control comes back from the pool", function()
        local f = AceGUI:Create("HekiliKitToggle")
        f:SetLabel("x")
        f:SetTooltip("t", "d")
        f:SetAdvanced(true)
        f:SetChanged("c")
        f:SetDisabled(true)
        f:SetValue(true)
        f:SetStyle({ span = "full" })
        local cb = f.cb
        AceGUI:Release(f)
        local g = AceGUI:Create("HekiliKitToggle")
        assert.are.equal(f, g) -- the pool's object
        assert.is_false(g.advanced or g.disabled)
        assert.is_nil(g.changedText or g.tipText or g.tipFooter or g.rawLabel)
        assert.is_false(g:GetValue())
        assert.are.equal(g.baseStyle, g.style)
        assert.is_truthy(g.cb) -- a stock checkbox acquired again for this use
        assert.is_true(g.cb ~= cb or not cb.isQueuedForRelease)

        local s = AceGUI:Create("HekiliKitSlider")
        s:SetSliderValues(5, 20, 5)
        s:SetValue(15)
        AceGUI:Release(s)
        s = AceGUI:Create("HekiliKitSlider")
        assert.are.same({ 0, 100, 1 }, { s.lo, s.hi, s.step })
        assert.are.equal(0, s:GetValue())

        local c = AceGUI:Create("HekiliKitCard")
        c:SetTitle("t")
        c:SetAction(AceGUI:Create("HekiliKitButton"))
        AceGUI:Release(c)
        c = AceGUI:Create("HekiliKitCard")
        assert.is_nil(c.action or c.rawTitle)

        local page = AceGUI:Create("HekiliKitPage")
        local g2 = AceGUI:Create("HekiliKitToggle")
        page:AddChild(g2)
        assert.are.equal(page, g2.parent)
        AceGUI:Release(page)
        local g3 = AceGUI:Create("HekiliKitToggle")
        assert.are.equal(g2, g3)
        assert.is_nil(g3.parent) -- a pooled control never reads its old tree
    end)

    it("marks the kit ancestors dirty when a paused inner container changes", function()
        local page = AceGUI:Create("HekiliKitPage")
        local card = AceGUI:Create("HekiliKitCard")
        page:AddChild(card)
        page:SetWidth(600)
        local h0 = page.frame.height
        local n0 = K.passes
        card:PauseLayout()
        card:AddChild(AceGUI:Create("HekiliKitToggle"))
        card:AddChild(AceGUI:Create("HekiliKitToggle"))
        card:ResumeLayout()
        page:DoLayout()
        assert.are.equal(1, K.passes - n0)
        assert.is_true(page.frame.height > h0)
        AceGUI:Release(page)
    end)

    -- (owner 11-30, in-game "60secon"): the box holds the number alone; a typed number, with or without a unit, commits
    it("reports a fit width at which every labelled field's name is beside its control (L2476)", function()
        H.FontMetrics(7, 14) -- real text widths: the long entry has to be wider than the minimum
        local page = AceGUI:Create("HekiliKitPage")
        for _, t in ipairs({ "HekiliKitToggle", "HekiliKitSlider", "HekiliKitChoice", "HekiliKitInput" }) do
            for _, st in ipairs({ "plain", "changed", "advanced" }) do
                local f = AceGUI:Create(t)
                f:SetLabel("A setting")
                if t == "HekiliKitChoice" then -- an entry longer than the drop-down's minimum
                    f:SetList({ a = ("a long entry "):rep(4) }, { "a" })
                elseif t == "HekiliKitSlider" then
                    f:SetSliderValues(0, 10, 1)
                end
                f:SetChanged(st == "changed" and "default 1" or nil)
                f:SetAdvanced(st == "advanced")
                page:AddChild(f)
                local fit = f:FitWidth() - (K.px or 1) -- the grid asks at its own width; the field may get a pixel less
                f:Arrange(fit, f:Measure(fit))
                assert.are_not.equal(false, f.oneLine, t .. " " .. st)
            end
        end
        AceGUI:Release(page)
    end)

    it("shows a slider's value as the bare number and parses a typed one", function()
        local s = AceGUI:Create("HekiliKitSlider")
        assert.is_nil(s.SetUnit) -- the unit is the tooltip's line (SettingsPage), not the box's
        local boxText
        local set = s.box.SetText
        s.box.SetText = function(b, t)
            boxText = t
            return set(b, t)
        end
        s:SetSliderValues(0, 120, 1)
        s:SetValue(60)
        assert.are.equal("60", boxText)
        s:SetSliderValues(0, 5, 0.1)
        s:SetValue(1.5)
        assert.are.equal("1.5", boxText)
        for _, typed in ipairs({ "2.5", "2.5 seconds", "2,5" }) do
            s:SetValue(0)
            s:CommitText(typed)
            assert.are.equal(2.5, s:GetValue(), typed)
            assert.are.equal("2.5", boxText, typed)
        end
        s.box.SetText = set -- AceGUI copies its methods onto the widget: put the pooled box's own back
        AceGUI:Release(s)
    end)

    it("commits a slider's number clamped and snapped, firing once per change", function()
        local s = AceGUI:Create("HekiliKitSlider")
        s:SetSliderValues(0, 10, 0.5)
        local fired = {}
        s:SetCallback("OnValueChanged", function(_, _, v)
            fired[#fired + 1] = v
        end)
        s:CommitText("0,5")
        s:CommitText(".5")
        assert.are.same({ 0.5 }, fired) -- the second equals the first: no change, no second fire
        fired = {}
        s:Commit(3.3)
        s:Commit(3.5) -- the same value after snapping: nothing fires
        s:CommitText("99 s")
        s:CommitText("nonsense")
        assert.are.same({ 3.5, 10 }, fired)
        assert.are.equal(10, s:GetValue())
        AceGUI:Release(s)
    end)

    -- (L2457) the value box: leaving it commits what was typed, exactly once
    describe("a slider's value box losing focus", function()
        local s, f, fired, ups
        before_each(function()
            s = AceGUI:Create("HekiliKitSlider")
            s:SetSliderValues(0, 100, 1)
            f = focus(s.box)
            s:SetValue(30)
            fired, ups = {}, {}
            s:SetCallback("OnValueChanged", function(_, _, v)
                fired[#fired + 1] = v
            end)
            s:SetCallback("OnMouseUp", function(_, _, v)
                ups[#ups + 1] = v
            end)
        end)

        local function nothing(shown)
            assert.are.same({ {}, {} }, { fired, ups })
            assert.are.equal(shown, f.eb:GetText())
            assert.are.same({}, H.errors)
        end

        it("commits the typed number", function()
            f.type("40")
            f.leave()
            assert.are.same({ { 40 }, { 40 } }, { fired, ups })
            assert.are.equal(40, s:GetValue())
        end)

        it("commits once for Enter then leaving", function()
            f.type("40")
            f.enter()
            f.leave()
            assert.are.same({ { 40 }, { 40 } }, { fired, ups })
        end)

        it("commits nothing when the text did not change", function()
            f.type("30")
            f.leave()
            nothing("30")
        end)

        it("puts the old number back on Escape", function()
            f.type("40")
            f.escape()
            nothing("30")
            assert.are.equal(30, s:GetValue())
            assert.is_false(f.focused)
        end)

        it("puts the old number back for text that is no number", function()
            f.type("lots")
            f.leave()
            assert.are.same({}, fired)
            assert.are.equal("30", f.eb:GetText())
        end)

        it("commits nothing when disabling takes the focus", function()
            f.type("40")
            s:SetDisabled(true)
            assert.is_false(f.focused)
            nothing("30")
        end)

        -- the client drops focus on the press, before the click that closes the window (EventImplementation.lua)
        it("commits once when a press takes the focus and the click then hides the box", function()
            f.type("40")
            f.leave()
            f.visible = false
            AceGUI:Release(s)
            assert.are.same({ { 40 }, { 40 } }, { fired, ups })
            assert.are.same({}, H.errors)
        end)

        it("commits nothing on a hide the player did not click for", function()
            f.type("40")
            f.visible = false
            f.leave()
            nothing("30")
        end)

        it("commits nothing when the slider or its page is released", function()
            local page = AceGUI:Create("HekiliKitPage")
            local card = AceGUI:Create("HekiliKitCard")
            page:AddChild(card)
            card:AddChild(s)
            f.type("40")
            -- the client drops focus as the released page's frame hides, before any child's release
            page.frame.Hide = f.leave
            AceGUI:Release(page)
            page.frame.Hide = nil
            assert.is_false(f.focused)
            assert.are.same({ {}, {} }, { fired, ups })
            assert.are.same({}, H.errors)
        end)

        it("commits the dragged value, never the old text over it", function()
            local drag, up = s.slider:GetScript("OnValueChanged"), s.slider:GetScript("OnMouseUp")
            s.slider.GetValue = function()
                return 70
            end
            f.type("40")
            drag(s.slider, 70)
            f.leave() -- before the mouse is up
            nothing("70")
            up(s.slider)
            f.leave()
            assert.are.same({ { 70 }, { 70 } }, { fired, ups })
            assert.are.equal(70, s:GetValue())
        end)

        it("hooks a pooled edit box once, however often a slider takes it", function()
            AceGUI.objPools.EditBox = {} -- the next box is a new one, and the only one pooled
            local b = AceGUI:Create("EditBox")
            local eb, hooks = b.editbox, 0
            local hook = eb.HookScript
            eb.HookScript = function(...)
                hooks = hooks + 1
                return hook(...)
            end
            AceGUI:Release(b)
            for _ = 1, 2 do
                local x = AceGUI:Create("HekiliKitSlider")
                assert.are.equal(b, x.box)
                AceGUI:Release(x)
            end
            assert.are.equal(1, hooks)
        end)

        it("leaves nothing on the pooled edit box", function()
            local box, escape = s.box, nil
            f.type("40")
            AceGUI:Release(s) -- the box's own release clears its focus
            assert.is_false(f.focused)
            nothing(f.eb:GetText())
            local b = AceGUI:Create("EditBox")
            assert.are.equal(box, b)
            escape = f.eb:GetScript("OnEscapePressed")
            f.type("55")
            f.leave()
            assert.are.same({}, fired)
            assert.are.equal("55", f.eb:GetText())
            AceGUI:Release(b)
            s = AceGUI:Create("HekiliKitSlider") -- and the next slider to take it works as the first did
            assert.are.equal(box, s.box)
            assert.are_not.equal(escape, f.eb:GetScript("OnEscapePressed"))
            AceGUI:Release(s)
            assert.are.equal(escape, f.eb:GetScript("OnEscapePressed"))
            assert.are.same({}, H.errors)
        end)
    end)

    it("fires a toggle's and a choice's values through their own callbacks", function()
        local t = AceGUI:Create("HekiliKitToggle")
        local got
        t:SetCallback("OnValueChanged", function(_, _, v)
            got = v
        end)
        t.cb:Fire("OnValueChanged", true)
        assert.is_true(got)
        assert.is_true(t:GetValue())
        local c = AceGUI:Create("HekiliKitChoice")
        c:SetList({ a = "{spell:6603} A" }, { "a" })
        c:SetCallback("OnValueChanged", function(_, _, v)
            got = v
        end)
        c.dd:Fire("OnValueChanged", "a")
        assert.are.equal("a", got)
        assert.is_truthy(c.dd.list.a:find("Spell 6603", 1, true)) -- the entry's token became the client's name
        AceGUI:Release(t)
        AceGUI:Release(c)
    end)

    it("re-resolves a late item and stops asking for a spell the client does not know", function()
        local page = AceGUI:Create("HekiliKitPage")
        local t = AceGUI:Create("HekiliKitText")
        t:SetText("Item {item:" .. LATE_ITEM .. "}, spell {spell:" .. UNKNOWN .. "}")
        page:AddChild(t)
        page:SetWidth(300)
        assert.are.equal("Item " .. LATE_ITEM .. ", spell " .. UNKNOWN, t.shown)
        assert.is_true(K.Waiting())
        H.ctl.items[LATE_ITEM].uncached = false
        H.Fire("GET_ITEM_INFO_RECEIVED", LATE_ITEM, true)
        assert.is_truthy(t.shown:find("Late Item", 1, true))
        H.Fire("SPELL_DATA_LOAD_RESULT", UNKNOWN, false)
        assert.are.equal(tostring(UNKNOWN), t.shown:match("spell (%d+)$"))
        assert.is_false(K.Waiting()) -- a failed id is shown as the id and never asked for again
        AceGUI:Release(page)
        assert.are.same({}, H.errors)
    end)

    it(
        "is hosted by AceConfig as one description leaf: width in, height out, a later height change re-lays the host",
        function()
            local reg = H.env.LibStub("AceConfigRegistry-3.0")
            local ACD = H.env.LibStub("AceConfigDialog-3.0")
            reg:RegisterOptionsTable("HekiliKitHostTest", {
                type = "group",
                args = {
                    page = {
                        type = "description",
                        name = "",
                        dialogControl = "HekiliKitPage",
                        arg = "spec-x",
                        order = 1,
                    },
                },
            })
            ACD:Open("HekiliKitHostTest")
            local page
            local function find(w)
                if w.type == "HekiliKitPage" then
                    page = w
                end
                for _, c in ipairs(w.children or {}) do
                    find(c)
                end
            end
            find(ACD.OpenFrames.HekiliKitHostTest)
            assert.is_truthy(page)
            assert.are.equal("spec-x", page:GetCustomData())
            assert.are.equal("fill", page.width)
            local h0 = page.frame.height
            assert.are.equal("number", type(h0)) -- the host read a height in the same pass
            local host, relaid = page.parent, 0
            local doLayout = host.DoLayout
            host.DoLayout = function(...)
                relaid = relaid + 1
                return doLayout(...)
            end
            page:PauseLayout()
            fill(page)
            page:ResumeLayout()
            page:DoLayout()
            assert.is_true(page.frame.height > h0)
            assert.is_true(relaid >= 1)
            ACD:Close("HekiliKitHostTest")
            assert.are.same({}, H.errors)
        end
    )

    it(
        "lays out once when the host calls DoLayout right after SetWidth, and again only when something changed",
        function()
            local page = AceGUI:Create("HekiliKitPage")
            local card = AceGUI:Create("HekiliKitCard")
            page:AddChild(card)
            local n0 = K.passes
            page:SetWidth(600)
            page:DoLayout() -- AceConfig's Flow does this right after SetWidth
            assert.are.equal(1, K.passes - n0)
            n0 = K.passes
            page:DoLayout() -- nothing changed
            assert.are.equal(0, K.passes - n0)
            page:AddChild(AceGUI:Create("HekiliKitDivider"))
            assert.are.equal(1, K.passes - n0) -- a new child is a change
            n0 = K.passes
            page:ReleaseChildren()
            page:DoLayout()
            assert.are.equal(1, K.passes - n0) -- released children are a change
            AceGUI:Release(page)
            assert.are.same({}, H.errors)
        end
    )

    it("works as a dialogControl on real AceConfig toggle, range, select and multiselect options", function()
        local reg = H.env.LibStub("AceConfigRegistry-3.0")
        local ACD = H.env.LibStub("AceConfigDialog-3.0")
        local db = { t = true, r = 0.25, s = "b", m = { x = true, y = false } }
        local function get(info)
            local v = db[info[#info]]
            return v
        end
        reg:RegisterOptionsTable("HekiliKitFieldTest", {
            type = "group",
            get = get,
            set = function(info, v)
                db[info[#info]] = v
            end,
            args = {
                t = {
                    type = "toggle",
                    name = "T",
                    desc = "inline words",
                    descStyle = "inline",
                    tristate = true,
                    image = "Interface\\Icons\\INV_Misc_QuestionMark",
                    dialogControl = "HekiliKitToggle",
                    order = 1,
                },
                r = {
                    type = "range",
                    name = "R",
                    min = 0,
                    max = 1,
                    step = 0.05,
                    isPercent = true,
                    dialogControl = "HekiliKitSlider",
                    order = 2,
                },
                s = {
                    type = "select",
                    name = "S",
                    values = { a = "A", b = "B" },
                    dialogControl = "HekiliKitChoice",
                    order = 3,
                },
                m = {
                    type = "multiselect",
                    name = "M",
                    values = { x = "X", y = "Y" },
                    get = function(_, key)
                        return db.m[key]
                    end,
                    set = function(_, key, v)
                        db.m[key] = v
                    end,
                    dialogControl = "HekiliKitChoice",
                    order = 4,
                },
            },
        })
        ACD:Open("HekiliKitFieldTest")
        local found = {}
        local function find(w)
            if w.type and w.type:find("^HekiliKit") then
                found[w.type] = w
            end
            for _, c in ipairs(w.children or {}) do
                find(c)
            end
        end
        find(ACD.OpenFrames.HekiliKitFieldTest)
        local tog, sl, ch = found.HekiliKitToggle, found.HekiliKitSlider, found.HekiliKitChoice
        assert.is_truthy(tog and sl and ch)
        assert.is_true(tog.tri)
        assert.are.equal("inline words", tog.desc)
        assert.are.equal("0.25", tostring(sl:GetValue()))
        assert.are.equal("25%", sl:Display(0.25))
        for _, w in ipairs({ tog, sl, ch }) do
            w:Fire("OnEnter")
            w:Fire("OnLeave")
        end
        tog:Fire("OnValueChanged", false)
        assert.is_false(db.t)
        local opens, open = 0, ACD.Open
        ACD.Open = function(...)
            opens = opens + 1
            return open(...)
        end
        local bar, entered = sl.slider, 0
        sl:SetCallback("OnEnter", function()
            entered = entered + 1
        end)
        bar:GetScript("OnEnter")(bar)
        assert.are.equal(1, entered) -- the bar's hover fires OnEnter too, so ACD's tooltip stays
        sl:Commit(0.5)
        ACD.Open = open
        assert.are.equal(0.5, db.r)
        assert.is_true(opens >= 1) -- OnMouseUp: AceConfigDialog refreshed the page
        local fin
        local hook = function(_, w, h)
            fin = { w, h }
        end
        tog.LayoutFinished = hook
        tog:KitPlace(300, 24)
        assert.are.same({ 300, 24 }, fin)
        local t2 = AceGUI:Create("HekiliKitToggle")
        t2.LayoutFinished = hook
        AceGUI:Release(t2)
        assert.is_nil(AceGUI:Create("HekiliKitToggle").LayoutFinished) -- pool hygiene
        ACD:Close("HekiliKitFieldTest")
        assert.are.same({}, H.errors)
    end)

    it("keeps multiselect checkmarks when the list is rebuilt for late token data", function()
        local c = AceGUI:Create("HekiliKitChoice")
        c:SetMultiselect(true)
        c:SetList({ a = "A", b = "{spell:1}" })
        c:SetItemValue("a", true)
        local set = {}
        local dd = c.dd
        local orig = dd.SetItemValue
        dd.SetItemValue = function(self, k, v)
            set[#set + 1] = k .. tostring(v)
            return orig(self, k, v)
        end
        c:RefreshList()
        assert.are.same({ "atrue" }, set)
        AceGUI:Release(c)
        assert.are.same({}, H.errors)
    end)

    it("draws a status pill in a colour token, and resets it from the pool", function()
        local p = AceGUI:Create("HekiliStatus")
        p:SetText("Managed")
        p:SetColor("good")
        assert.are.equal("good", p.color)
        p:SetColor("no such token") -- an unknown token falls back to dim
        assert.are.equal("dim", p.color)
        assert.is_true(p:MinWidth() > 10)
        local page = AceGUI:Create("HekiliKitPage")
        page:AddChild(p)
        page:SetWidth(300)
        page:SetWidth(0)
        assert.is_true(p:Measure(300) > 0)
        AceGUI:Release(page)
        local q = AceGUI:Create("HekiliStatus")
        assert.are.equal(p, q)
        assert.are.equal("dim", q.color)
        assert.are.equal("", q.text)
        AceGUI:Release(q)
        assert.are.same({}, H.errors)
    end)

    it("picks one segment of a segmented control; a click fires once, the picked one and a disabled one not", function()
        local s = AceGUI:Create("HekiliSegmented")
        s:SetList({ { key = "all", text = "All" }, { key = "bar", text = "On a bar" }, { key = "off", text = "Off" } })
        s:SetValue("all")
        local fired = {}
        s:SetCallback("OnValueChanged", function(_, _, v)
            fired[#fired + 1] = v
        end)
        local function click(i)
            local b = s.buttons[i]
            b:GetScript("OnClick")(b)
        end
        click(2)
        assert.are.equal("bar", s:GetValue())
        click(2) -- already picked
        s:SetDisabled(true)
        click(3)
        s:SetDisabled(false)
        click(3)
        assert.are.same({ "bar", "off" }, fired)
        assert.is_true(s:MinWidth() > 0)
        local page = AceGUI:Create("HekiliKitPage")
        page:AddChild(s)
        page:SetWidth(500)
        page:SetWidth(5) -- narrower than the segments: they shrink, nothing raises
        page:SetWidth(0)
        AceGUI:Release(page)
        local right = {} -- each button's right edge (the stub frames record nothing)
        for i = 1, 3 do
            local b, x = s.buttons[i], 0
            rawset(b, "SetPoint", function(_, _, _, _, px)
                x = px
            end)
            rawset(b, "SetSize", function(_, bw)
                right[i] = x + bw
            end)
        end
        local half = math.floor(s:MinWidth() / 2)
        s:Arrange(half, 20) -- under its minimum: the last button still ends within the width
        assert.is_true(right[3] <= half, right[3] .. " > " .. half)
        assert.is_true(right[1] < right[2] and right[2] < right[3])
        for i = 1, 3 do
            rawset(s.buttons[i], "SetPoint", nil)
            rawset(s.buttons[i], "SetSize", nil)
        end
        local t = AceGUI:Create("HekiliSegmented") -- the pool's object: no list, no value, its buttons hidden
        assert.are.equal(s, t)
        assert.is_nil(t:GetValue())
        assert.are.equal(0, t:MinWidth())
        t:SetList({ { key = "a", text = "A" } })
        assert.are.equal(1, t.count)
        AceGUI:Release(t)
        assert.are.same({}, H.errors)
    end)

    describe("the check-box grid", function()
        local ITEMS = {
            { key = "rake", text = "Rake", icon = 132122, value = true, group = "bar", tooltip = "t" },
            { key = "rip", text = "Rip", icon = 132152, value = true, group = "bar" },
            { key = "prowl", text = "Prowl (Cat)", value = false, group = "off", color = "dim" },
            { key = "thorns", text = "Thorns", value = true, group = "off" },
        }
        local SEGMENTS = {
            { key = "all", text = "All" },
            {
                key = "bar",
                text = "On a bar",
                match = function(item)
                    return item.group == "bar"
                end,
            },
            {
                key = "off",
                text = "Not on a bar",
                match = function(item)
                    return item.group == "off"
                end,
            },
        }
        local function grid()
            local page = AceGUI:Create("HekiliKitPage")
            local g = AceGUI:Create("HekiliCheckGrid")
            g:SetSearch("Search")
            g:SetSegments(SEGMENTS, "all")
            g:SetCountFormat("%d of %d on")
            g:SetNote("note")
            g:SetEmptyText("Nothing")
            g:SetItems(ITEMS)
            page:AddChild(g)
            page:SetWidth(700)
            return page, g
        end

        it("filters as you type (plain, any case) and by segment, with one layout per change", function()
            local page, g = grid()
            assert.are.same({ "rake", "rip", "prowl", "thorns" }, g:Shown())
            assert.are.equal("3 of 4 on", g.countText)
            local n0 = K.passes
            g.search:Fire("OnTextChanged", "rI")
            assert.are.equal(1, K.passes - n0)
            assert.are.same({ "rip" }, g:Shown()) -- any case
            g.search:Fire("OnTextChanged", "(cat")
            assert.are.same({ "prowl" }, g:Shown()) -- a pattern character is plain text
            g.search:Fire("OnTextChanged", "")
            n0 = K.passes
            g.segmented.buttons[2]:GetScript("OnClick")(g.segmented.buttons[2])
            assert.are.equal(1, K.passes - n0)
            assert.are.same({ "rake", "rip" }, g:Shown())
            g.search:Fire("OnTextChanged", "zz")
            assert.are.same({}, g:Shown())
            assert.is_true(g.emptyShown)
            assert.are.same({ "zz", "bar" }, { g:GetFilter() })
            g:SetFilter("", "off")
            assert.are.same({ "prowl", "thorns" }, g:Shown())
            assert.is_false(g.emptyShown)
            AceGUI:Release(page)
            assert.are.same({}, H.errors)
        end)

        it("finds accented names in any case (the translated clients' capitals)", function()
            local page, g = grid()
            g:SetItems({
                { key = "eclipse", text = "Éclipse lunaire", value = true },
                { key = "ecran", text = "écran", value = true },
                { key = "mult", text = "x×y", value = true },
                { key = "rip", text = "Rip", value = true },
            })
            g.search:Fire("OnTextChanged", "é")
            assert.are.same({ "eclipse", "ecran" }, g:Shown())
            g.search:Fire("OnTextChanged", "ÉCL")
            assert.are.same({ "eclipse" }, g:Shown())
            g.search:Fire("OnTextChanged", "÷") -- the multiplication sign is no capital: not folded to the division sign
            assert.are.same({}, g:Shown())
            AceGUI:Release(page)
            assert.are.same({}, H.errors)
        end)

        it("fires a cell's change with its key, keeps the count, and takes values in place", function()
            local page, g = grid()
            local fired = {}
            g:SetCallback("OnValueChanged", function(_, _, key, v)
                fired[#fired + 1] = key .. tostring(v)
            end)
            g.cells[1]:Fire("OnValueChanged", false) -- the stock check box's path ends in the cell's own callback
            assert.are.same({ "rakefalse" }, fired)
            assert.are.equal("2 of 4 on", g.countText)
            local cell = g.cells[3]
            g:SetItemValue("prowl", true)
            assert.are.equal(cell, g.cells[3]) -- the same widget
            assert.is_true(cell:GetValue())
            assert.are.equal("3 of 4 on", g.countText)
            AceGUI:Release(page)
        end)

        it("lays out at any width (0 too), columns fixed by its style; pooled cells come back clean", function()
            local page, g = grid()
            g:SetStyle({ columns = 3 })
            page:SetWidth(240)
            page:SetWidth(0)
            page:SetWidth(1)
            g:SetStyle({ columns = 1 })
            page:SetWidth(700)
            assert.is_true(page.frame.height > 0)
            local live0 = live()
            g:SetItems({ ITEMS[1] }) -- fewer items: the extra cells go back to the pool
            assert.are.equal(live0 - 3, live())
            g:SetItems(ITEMS)
            assert.are.equal(live0, live())
            AceGUI:Release(page)
            for cell in pairs(AceGUI.objPools.HekiliKitToggle) do
                assert.is_nil(cell.item or cell.shown) -- the grid's own keys on them, and the caller's data
            end
            local g2 = AceGUI:Create("HekiliCheckGrid")
            assert.are.equal(g, g2)
            assert.are.same({}, g2:Shown())
            assert.are.same({ "" }, { g2:GetFilter() })
            assert.is_nil(g2.segmented or g2.countFormat or g2.search)
            AceGUI:Release(g2)
            assert.are.same({}, H.errors)
        end)
    end)

    -- (1.2.0 presets, L2328) the preset picker: data in, callbacks out; a line between the entry groups; the menu
    -- is a stock pull-out made on open and released on close, firing the picked item once
    describe("the preset picker", function()
        local function picker()
            local w = AceGUI:Create("HekiliPresetPicker")
            w:SetTexts({ label = "Preset", tooltip = "t", save = "Save", revert = "Revert", menuTip = "m" })
            w:SetPresets({ d = "Default", a = "Mine" }, { "d", K.DIVIDER, "a" }, "a")
            w:SetState(true, false)
            w:SetMenu({
                { key = "one", text = "One" },
                { divider = true },
                { key = "off", text = "Off", disabled = true },
            })
            return w
        end

        it("its list opens past the line: the entry after it is marked too", function()
            local w = picker()
            local dd = w.choice.dd
            local toggle = dd.button_cover:GetScript("OnClick")
            toggle(dd.button_cover)
            assert.are.same({}, H.errors)
            assert.is_true(dd.pullout.items[3]:GetValue())
            toggle(dd.button_cover)
        end)

        it("shows the entries with a line between the groups, and says what Save and Revert do", function()
            local w = picker()
            local dd = w.choice.dd
            local types = {}
            for i, item in ipairs(dd.pullout.items) do
                types[i] = item.type
            end
            assert.are.same({ "Dropdown-Item-Toggle", "Dropdown-Item-Separator", "Dropdown-Item-Toggle" }, types)
            assert.is_true(dd.pullout.items[2].disabled)
            assert.are.equal("a", w:GetValue())
            assert.is_false(w.save.button.disabled or false)
            assert.is_true(w.revert.button.disabled)
            local fired = {}
            for _, ev in ipairs({ "OnValueChanged", "OnSave", "OnRevert" }) do
                w:SetCallback(ev, function(_, name, v)
                    fired[#fired + 1] = name .. (v and (":" .. v) or "")
                end)
            end
            dd:Fire("OnValueChanged", "d")
            w.save:Fire("OnClick")
            w.revert:Fire("OnClick")
            assert.are.same({ "OnValueChanged:d", "OnSave", "OnRevert" }, fired)
            AceGUI:Release(w)
            assert.are.same({}, H.errors)
        end)

        it("opens its menu as a pull-out, fires the picked item once after it closes, and releases it", function()
            local before = live()
            local w = picker()
            assert.are.same({ true, 24 }, { w.menu.boxed, w.menu.hit }) -- the addon's one icon button
            local picked = {}
            w:SetCallback("OnMenu", function(_, _, key)
                picked[#picked + 1] = key
            end)
            w.menu:Fire("OnClick")
            local p = w.pullout
            assert.is_truthy(p)
            assert.are.same(3, #p.items)
            assert.is_true(p.items[3].disabled)
            p.items[1].frame:GetScript("OnClick")(p.items[1].frame)
            assert.are.same({ "one" }, picked)
            assert.is_nil(w.pullout)
            w.menu:Fire("OnClick") -- open, then a second click closes it with nothing picked
            w.menu:Fire("OnClick")
            assert.is_nil(w.pullout)
            local click = w.menu.frame:GetScript("OnClick")
            for _, open in ipairs({ true, false, true, false }) do -- the icon's click takes the focus from the menu first
                click(w.menu.frame)
                assert.are.equal(open, w.pullout ~= nil)
            end
            assert.are.same({ "one" }, picked)
            w.menu:Fire("OnClick") -- open when released: closed and released with it
            AceGUI:Release(w)
            assert.are.equal(before, live())
            assert.are.same({}, H.errors)
        end)

        -- (review M1) as the stock drop-down: closed when another control takes the focus (AceGUI:SetFocus) or its
        -- window hides (Escape); and on a mouse press anywhere but the menu or its icon (GLOBAL_MOUSE_DOWN)
        it("closes its menu on another control's focus, a press outside it, and when hidden", function()
            local before = live()
            local w = picker()
            local picked = {}
            w:SetCallback("OnMenu", function(_, _, key)
                picked[#picked + 1] = key
            end)
            w.menu:Fire("OnClick")
            assert.are.equal(w, AceGUI.FocusedWidget)
            AceGUI:ClearFocus() -- another control took the focus
            assert.is_nil(w.pullout)
            w.menu:Fire("OnClick")
            local p = w.pullout
            local press = w.watch:GetScript("OnEvent")
            rawset(p.frame, "IsMouseOver", function()
                return true
            end)
            press(w.watch, "GLOBAL_MOUSE_DOWN", "LeftButton") -- on the menu: an item's click follows
            assert.are.equal(p, w.pullout)
            rawset(p.frame, "IsMouseOver", nil)
            press(w.watch, "GLOBAL_MOUSE_DOWN", "LeftButton") -- anywhere else
            assert.is_nil(w.pullout)
            assert.is_nil(AceGUI.FocusedWidget)
            press(w.watch, "GLOBAL_MOUSE_DOWN", "LeftButton") -- closed: nothing
            w.menu:Fire("OnClick")
            w.frame:GetScript("OnHide")(w.frame) -- the window closed (Escape)
            assert.is_nil(w.pullout)
            assert.are.same({}, picked)
            AceGUI:Release(w)
            assert.are.equal(before, live())
            assert.are.same({}, H.errors)
        end)

        -- (review M11) a disabled Button fires no OnEnter unless SetMotionScriptsWhileDisabled(true)
        it("shows Save's and Revert's tooltips while they are disabled", function()
            local w = picker()
            w:SetTexts({ label = "Preset", save = "Save", revert = "Revert", saveTip = "S tip", revertTip = "R tip" })
            local shown
            rawset(H.env.GameTooltip, "SetText", function(_, t)
                shown = t
            end)
            local sts = {}
            for _, b in ipairs({ w.save.button.frame, w.revert.button.frame }) do
                local st = { enabled = true, motion = false }
                rawset(b, "Disable", function()
                    st.enabled = false
                end)
                rawset(b, "Enable", function()
                    st.enabled = true
                end)
                rawset(b, "SetMotionScriptsWhileDisabled", function(_, v)
                    st.motion = v and true or false
                end)
                st.enter = function()
                    if st.enabled or st.motion then
                        b:GetScript("OnEnter")(b)
                    end
                end
                sts[#sts + 1] = st
            end
            w:SetState(false, false)
            sts[1].enter()
            assert.are.equal("S tip", shown)
            sts[2].enter()
            assert.are.equal("R tip", shown)
            AceGUI:Release(w)
            for _, st in ipairs(sts) do
                assert.is_false(st.motion) -- pooled: AceConfigDialog's own button stays stock
            end
            rawset(H.env.GameTooltip, "SetText", nil)
            assert.are.same({}, H.errors)
        end)

        it("sizes its menu to the widest item, every item whole", function()
            H.FontMetrics(7, 14)
            local w = picker()
            local long = "Als neue Voreinstellung speichern..."
            w:SetMenu({ { key = "a", text = long }, { key = "b", text = "B" } })
            w.menu:Fire("OnClick")
            local text = w.pullout.items[1].text
            assert.are.equal(long, text:GetText())
            assert.is_true(w.pullout.frame.width >= K.TextWidth(long, "GameFontNormalSmall") + 26)
            w.menu:Fire("OnClick")
            w:SetMenu({ { key = "b", text = "B" } })
            w.menu:Fire("OnClick")
            assert.are.equal(200, w.pullout.frame.width) -- never under the stock width
            AceGUI:Release(w)
            assert.are.same({}, H.errors)
        end)

        it("lays out at any width: wraps to its widest control, never narrower", function()
            local page = AceGUI:Create("HekiliKitPage")
            local w = picker()
            page:AddChild(w)
            for _, width in ipairs({ 900, 300, 0 }) do
                page:SetWidth(width)
            end
            assert.is_true(w:FitWidth() > 0 and w:FitWidth() <= w:MinWidth())
            AceGUI:Release(page)
            assert.are.same({}, H.errors)
        end)
    end)

    it("builds the gallery, soaks it without growing the pools, and releases everything on close", function()
        local before = live()
        K.OpenGallery()
        assert.are.same({}, H.errors)
        assert.is_true(live() > before + 20)
        local made = 0
        for _, v in pairs(K.created) do
            made = made + v
        end
        K.GallerySoak(6)
        local after = 0
        for _, v in pairs(K.created) do
            after = after + v
        end
        assert.are.equal(made, after) -- every build after the first takes its controls from the pools
        K.outlines = true
        K.RelayoutAll()
        K.outlines = false
        K.GalleryClose()
        assert.are.equal(before, live())
        assert.are.same({}, H.errors)
    end)

    it("its Border list, over the page, changes the border of every window until the next /reload", function()
        local info = {
            file = 1,
            width = 46,
            height = 45,
            leftTexCoord = 0,
            rightTexCoord = 1,
            topTexCoord = 0,
            bottomTexCoord = 1,
        }
        H.ns.Facade.C_Texture.GetAtlasInfo = function()
            return info
        end
        local lone = K.NewBorder(H.env.CreateFrame("Frame"))
        K.DrawBorder(lone, 40, 24, "line")
        local soft = lone.art
        local seen = {}
        for _ = 1, 2 do -- it opens on the style there is
            K.OpenGallery()
            local list
            for _, w in ipairs(K.GalleryPage().parent.parent.children) do
                list = w.type == "Dropdown" and w or list
            end
            seen[#seen + 1] = list:GetValue()
            list:SetValue("pencil")
            list:Fire("OnValueChanged", "pencil")
            K.GalleryClose()
        end
        assert.are.same({ "soft", "pencil" }, seen)
        assert.are_not.equal(soft, lone.art)
        assert.are.same({}, H.errors)
    end)

    it("is reachable as /hekili uikit, an unlisted command", function()
        assert.is_function(H.ns.ChatCommands.handlers.uikit)
        H.Hekili.IsDev = true
        H.Hekili:CmdLine("uikit")
        assert.are.same({}, H.errors)
        assert.is_true(H.ns.UIKit.GalleryOpen())
        H.ns.UIKit.GalleryClose()
    end)

    it("builds no gallery in a release build (IsDev false), while the controls stay available", function()
        H.Hekili.IsDev = false
        local before = live()
        H.Hekili:CmdLine("uikit")
        H.ns.UIKit.OpenGallery()
        assert.is_false(H.ns.UIKit.GalleryOpen())
        assert.are.equal(before, live())
        assert.is_truthy(AceGUI:Create("HekiliKitPage"))
        assert.are.same({}, H.errors)
    end)
end)
