-- tests/Forever/ui_kit_controls_spec.lua (UI kit core, lane B; review 3.1, 3.2, L4): a headless build and release of
-- every kit control on the harness's frames (their sizes are stubs, so geometry is the solver spec's; this proves the
-- controls build, lay out, recycle and release without errors), the recycling hygiene (OnAcquire resets every field),
-- the host contract through the real AceConfigDialog (width in, height out; the arg reaches the page; a later height
-- change asks the host to lay out again), late spell and item data, and the gallery's build and soak.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")
local fake = require("Game.State.helpers.fake_api")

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
                    f:SetUnit("%")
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
        s:SetUnit(" s")
        s:SetValue(15)
        AceGUI:Release(s)
        s = AceGUI:Create("HekiliKitSlider")
        assert.are.same({ 0, 100, 1 }, { s.lo, s.hi, s.step })
        assert.is_nil(s.unit)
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

    it("commits a slider on release and Enter only, clamped and snapped, firing once per change", function()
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
