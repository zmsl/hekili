-- tests/Forever/page_controls_spec.lua (1.3.0 lane LOOK-PAGES, owner 12-24: "a throughline of consistent styling"): the options pages'
-- buttons, key bindings and text boxes have the look of our own windows, by widget types of our own; AceGUI's own widgets and the options
-- every addon shares stay as they are.
local art = require("Forever.helpers.stock_art")
local priorities = require("Forever.helpers.priority_editor")
local input = require("vendor.wowui-harness.input")

local PACK = "Arms (wowsims.com)"
local STOCK = { "Button", "Keybinding", "EditBox", "MultiLineEditBox", "Slider" }

local function widgets(w, out)
    out = out or {}
    out[#out + 1] = w
    for _, c in ipairs(w.children or {}) do
        widgets(c, out)
    end
    return out
end

describe("the controls of the options pages", function()
    local P, H, W, PF, K, ACD, AceGUI, LibStub
    before_each(function()
        P = priorities.client({ size = { 800, 608 }, picture = true, locale = "enUS" })
        H, W, K, PF = P.H, P.W, P.K, P.W.PF
        art.install(W)
        W.set("SetNormalFontObject", function(f, font)
            rawset(f, "__words", font)
        end)
        W.set("GetAlpha", function(f)
            return rawget(f, "__alpha") or 1
        end)
        W.set("GetTextWidth", function(f) -- AceGUI's own tabs ask; the harness knows no button's text
            return f.GetText and #(f:GetText() or "") * 7 or 0
        end)
        H.env.RED_FONT_COLOR = { -- LibDualSpec says why a character has no specialization
            WrapTextInColorCode = function(_, text)
                return text
            end,
        }
        LibStub = H.env.LibStub
        ACD, AceGUI = LibStub("AceConfigDialog-3.0"), LibStub("AceGUI-3.0")
        H.Hekili.Engine.Output.status.specID = H.Hekili.DB.profile.packs[PACK].spec
        H.Hekili:EmbedDisplayOptions()
        H.Hekili:EmbedPackOptions()
        ACD:SetDefaultSize("Hekili", 800, 608)
        H.Hekili:WrapOptionsDialog()
    end)
    after_each(function()
        for app in pairs(ACD.OpenFrames) do
            ACD:Close(app)
        end
    end)
    local function settle()
        P.wait(0.1)
        local update = ACD.frame:GetScript("OnUpdate")
        if update then
            update(ACD.frame, 0)
        end
        W.settle()
    end
    local function open(app, ...)
        ACD:Open(app)
        ACD:SelectGroup(app, ...)
        settle()
    end
    -- the options on the page that is open, by their path's last key
    local function on(app)
        local out = {}
        for _, w in ipairs(widgets(ACD.OpenFrames[app])) do
            local path = w.userdata and w.userdata.path
            if path and #path > 0 then
                out[path[#path]] = w
            end
        end
        return out
    end
    local function each(app, f)
        for _, w in ipairs(widgets(ACD.OpenFrames[app])) do
            if not (w.parent and w.parent.kit) then
                f(w)
            end
        end
    end

    --- What a player sees of a box on `f`: the fill's colour and place, the border's colour and place; nil: no border of ours.
    local function box(f)
        local fill, line, n = nil, nil, 0
        for _, t in ipairs(H.frames) do
            if rawget(t, "__parent") == f and rawget(t, "__stub") == "Texture" and t:IsShown() and t:GetAlpha() > 0 then
                local file = PF.LastCall(t, "SetTexture")
                local color = PF.LastCall(t, "SetColorTexture")
                if file and file[1] == K.Theme.border.file then
                    local r = W.rect(t)
                    n = n + 1
                    line = line or { left = r.left, top = r.top, right = r.right, bottom = r.bottom }
                    line.left, line.top = math.min(line.left, r.left), math.min(line.top, r.top)
                    line.right, line.bottom = math.max(line.right, r.right), math.max(line.bottom, r.bottom)
                    line.color = { unpack(PF.LastCall(t, "SetVertexColor"), 1, 3) }
                elseif color and t ~= rawget(f, "light") then
                    fill = { rect = W.rect(t), color = { unpack(color, 1, 4) } }
                end
            end
        end
        assert(n == 0 or n == 8 or n == 6, n) -- a box as low as two corners has no sides
        return line and { fill = fill, line = line }
    end
    local function near(a, b)
        return math.abs(a - b) < 0.01
    end
    --- The box is at left, top, right, bottom of the rect `r`, its fill under the border's line.
    local function stands(b, left, top, right, bottom)
        local i, l, f = K.Theme.border.inset, b.line, b.fill.rect
        assert.is_true(near(l.left, left) and near(l.top, top) and near(l.right, right) and near(l.bottom, bottom))
        assert.is_true(near(f.left, left + i) and near(f.top, top + i))
        assert.is_true(near(f.right, right - i) and near(f.bottom, bottom - i))
    end
    local function plain(quiet)
        local v = K.Theme.border.plain * (quiet and K.Theme.border.quiet or 1)
        return { v, v, v }
    end
    local INSIDE = { 0, 0, 0, 0.5 }
    local function gone(f)
        for _, k in ipairs({ "Left", "Middle", "Right" }) do
            assert.are.equal(0, f[k]:GetAlpha(), k)
        end
    end
    local function make(kind)
        local w = AceGUI:Create(K.PageControls[kind])
        w.frame:ClearAllPoints()
        w.frame:SetPoint("TOPLEFT", H.env.UIParent, "TOPLEFT", 100, -100)
        w.frame:Show()
        return w
    end

    it("every button, key binding and text box of a page is ours, on whatever page", function()
        local n, stock = {}, {}
        for _, s in ipairs(STOCK) do
            stock[s] = true
        end
        local function count()
            each("Hekili", function(w)
                local path = table.concat(w.userdata and w.userdata.path or {}, ".")
                assert.is_nil(stock[w.type], path .. " is AceGUI's " .. w.type)
                n[w.type] = (n[w.type] or 0) + 1
            end)
        end
        open("Hekili", "toggles", "cooldowns")
        count()
        for _, tab in ipairs({ "main", "classic" }) do
            open("Hekili", "displays", "Primary", tab)
            count()
        end
        open("Hekili", "snapshots")
        count()
        open("Hekili", "profiles")
        count()
        H.Hekili:SelectPack(PACK)
        settle()
        for _, tab in ipairs({ "pack", "profile", "lists", "export" }) do
            for _, w in ipairs(widgets(ACD.OpenFrames.Hekili)) do
                if w.type == "TabGroup" then
                    w:SelectTab(tab)
                    break
                end
            end
            settle()
            count()
        end
        for kind, name in pairs(K.PageControls) do
            assert.is_true((n[name] or 0) > 0, kind .. ": none seen")
        end
        assert.is_true(n.HekiliSourceBox > 0)
    end)

    it("a button: our dark box, the pointer's light, off", function()
        local w = make("execute")
        w:SetText("Import")
        W.settle()
        local r, b = W.rect(w.frame), box(w.frame)
        gone(w.frame)
        stands(b, r.left, r.top, r.right, r.bottom)
        assert.are.same({ unpack(K.Color("box")) }, { unpack(b.fill.color, 1, 3) })
        assert.are.same(plain(), b.line.color)
        assert.are.equal("GameFontHighlight", rawget(w.frame, "__words"))
        assert.are.same({ 1, 1, 1, 0.15 }, { unpack(PF.LastCall(w.frame.light, "SetColorTexture")) })
        assert.are.equal(r.left + K.Theme.border.inset, W.rect(w.frame.light).left)
        w:SetDisabled(true)
        assert.are.same(plain(true), box(w.frame).line.color)
        w:SetWidth(90)
        W.settle()
        assert.is_true(near(W.rect(w.frame).left + 90, box(w.frame).line.right)) -- it goes with the size
    end)

    it("a key binding: the same box, on its button", function()
        local w = make("keybinding")
        w:SetLabel("Key")
        W.settle()
        local r = W.rect(w.button)
        gone(w.button)
        stands(box(w.button), r.left, r.top, r.right, r.bottom)
        assert.are.same({ unpack(K.Color("box")) }, { unpack(box(w.button).fill.color, 1, 3) })
        w:SetDisabled(true)
        assert.are.same(plain(true), box(w.button).line.color)
    end)

    it(
        "a text box: black laid over the page, the soft border where the game's stood; the keys, an error, off",
        function()
            local w = make("input")
            w:SetLabel("Author")
            W.settle()
            local e = w.editbox
            local r, b = W.rect(e), box(e)
            local middle = (r.top + r.bottom) / 2
            gone(e)
            stands(b, r.left - 5, middle - 10, r.right, middle + 10)
            assert.are.same(INSIDE, b.fill.color)
            assert.are.same(plain(), b.line.color)
            e:SetFocus()
            assert.are.same(K.Color("link"), box(e).line.color)
            local refuse = true
            w:SetCallback("OnEnterPressed", function()
                return refuse -- as AceConfigDialog says of a text its option does not take
            end)
            e:SetText("wrong")
            input.Fire(e, "OnEnterPressed")
            assert.are.same(K.Color("bad"), box(e).line.color)
            e:SetText("better")
            assert.are.same(K.Color("link"), box(e).line.color)
            refuse = nil
            input.Fire(e, "OnEnterPressed")
            e:ClearFocus()
            assert.are.same(plain(), box(e).line.color)
            w:SetDisabled(true)
            assert.are.same(plain(true), box(e).line.color)
        end
    )

    it("the number under a slider: the same box, also when the pointer was over it", function()
        local w = make("range")
        W.settle()
        local e = w.editbox
        local r, b = W.rect(e), box(e)
        assert.is_nil(PF.LastCall(e, "SetBackdrop")[1])
        stands(b, r.left, r.top, r.right, r.bottom)
        assert.are.same(INSIDE, b.fill.color)
        input.Fire(e, "OnEnter")
        input.Fire(e, "OnLeave")
        assert.are.same(plain(), box(e).line.color)
        e:SetFocus()
        assert.are.same(K.Color("link"), box(e).line.color)
        assert.is_truthy(PF.LastCall(w.slider, "SetBackdrop")[1]) -- its track is the game's
    end)

    it("a large text: the same box; its Accept stays the game's", function()
        for _, name in ipairs({ K.PageControls.multiline, "HekiliSourceBox", "HekiliCustomEditor" }) do
            local w = AceGUI:Create(name)
            w.frame:SetPoint("TOPLEFT", H.env.UIParent, "TOPLEFT", 100, -100)
            w.frame:Show()
            w:SetLabel("Source")
            W.settle()
            local e, bg = w.editBox, w.scrollBG
            assert.is_nil(PF.LastCall(bg, "SetBackdrop")[1], name)
            assert.are.same(INSIDE, box(bg).fill.color)
            local r = W.rect(bg)
            stands(box(bg), r.left, r.top, r.right, r.bottom)
            e:SetFocus()
            assert.are.same(K.Color("link"), box(bg).line.color, name)
            e:ClearFocus()
            assert.are.same(plain(), box(bg).line.color)
            w:SetDisabled(true)
            assert.are.same(plain(true), box(bg).line.color)
            assert.is_nil(box(w.button))
            assert.are_not.equal(0, w.button.Left:GetAlpha())
            AceGUI:Release(w)
        end
    end)

    it("what a player does on a page does what it did", function()
        open("Hekili", "toggles", "cooldowns")
        local key = on("Hekili").key
        input.Fire(key.button, "OnClick", "LeftButton")
        input.Fire(key.button, "OnKeyDown", "F7")
        settle()
        assert.are.equal("F7", on("Hekili").key.button:GetText())
        H.Hekili:SelectPack(PACK)
        settle()
        for _, w in ipairs(widgets(ACD.OpenFrames.Hekili)) do
            if w.type == "TabGroup" then
                w:SelectTab("profile")
                break
            end
        end
        settle()
        local opened
        H.ns.PriorityTab.Open = function(pack)
            opened = pack
        end
        input.Click(on("Hekili").editPriority.frame)
        assert.are.equal(PACK, opened)
        local author = on("Hekili").author
        author.editbox:SetFocus()
        author.editbox:SetText("Somebody")
        assert.is_true(author.button:IsShown())
        input.Fire(author.editbox, "OnEnterPressed")
        settle()
        assert.are.equal("Somebody", H.Hekili.DB.profile.packs[PACK].author)
        open("Hekili", "displays", "Primary", "main")
        local many = on("Hekili").numIcons
        assert.are.equal(K.PageControls.range, many.type)
        many.editbox:SetText("4")
        input.Fire(many.editbox, "OnEnterPressed")
        settle()
        assert.are.equal(4, H.Hekili.DB.profile.displays.Primary.numIcons)
        open("Hekili", "packs", "sharePacks", "import")
        local text = on("Hekili").importString
        assert.are.equal(K.PageControls.multiline, text.type)
        text.editBox:SetText("Hekili:x")
        text.button:Enable()
        input.Click(text.button) -- Accept
        settle()
        assert.are.equal("Hekili:x", on("Hekili").importString:GetText())
    end)

    -- every frame and texture under the widget with all that was last asked of it
    local function look(w)
        local out, index = {}, {}
        for _, f in ipairs(H.frames) do
            local up = f
            while up and up ~= w.frame do
                up = rawget(up, "__parent")
            end
            if up then
                index[#index + 1] = f
                local last = {}
                for _, c in ipairs(rawget(f, "__calls") or {}) do
                    if c.method:find("Color") or c.method:find("Backdrop") or c.method:find("Texture") then
                        last[c.method] = c.method
                            .. " "
                            .. tostring(c[1])
                            .. " "
                            .. tostring(c[2])
                            .. " "
                            .. tostring(c[3])
                    end
                end
                local all = { rawget(f, "__stub"), f:GetAlpha(), tostring(f == w.frame or f:IsShown()) }
                for _, line in pairs(last) do
                    all[#all + 1] = line
                end
                table.sort(all, function(a, b)
                    return tostring(a) < tostring(b)
                end)
                out[#out + 1] = table.concat(all, " | ")
            end
        end
        return out
    end

    describe("another addon's page", function()
        local before
        before_each(function()
            before = {}
            for _, name in ipairs(STOCK) do
                local w = AceGUI:Create(name)
                AceGUI:Release(w)
                w = AceGUI:Create(name)
                before[name] = { w, look(w) }
                AceGUI:Release(w)
            end
            local db = LibStub("AceDB-3.0"):New("OtherDB", {}, true)
            local options = { type = "group", name = "Other", args = {} }
            options.args.page = {
                type = "group",
                name = "Page",
                order = 1,
                args = {
                    press = { type = "execute", name = "Press", func = function() end },
                    word = {
                        type = "input",
                        name = "Word",
                        get = function()
                            return "w"
                        end,
                        set = function() end,
                    },
                    text = {
                        type = "input",
                        multiline = true,
                        name = "Text",
                        get = function()
                            return "t"
                        end,
                        set = function() end,
                    },
                    much = {
                        type = "range",
                        name = "Much",
                        min = 0,
                        max = 9,
                        get = function()
                            return 3
                        end,
                        set = function() end,
                    },
                    key = {
                        type = "keybinding",
                        name = "Key",
                        get = function()
                            return "F1"
                        end,
                        set = function() end,
                    },
                },
            }
            options.args.profiles = LibStub("AceDBOptions-3.0"):GetOptionsTable(db)
            LibStub("LibDualSpec-1.0"):EnhanceDatabase(db, "Other")
            LibStub("LibDualSpec-1.0"):EnhanceOptions(options.args.profiles, db)
            LibStub("AceConfig-3.0"):RegisterOptionsTable("Other", options)
        end)

        it("has AceGUI's own controls as before, after ours; the shared options are unmarked", function()
            open("Hekili", "toggles", "cooldowns")
            open("Hekili", "displays", "Primary", "main")
            open("Hekili", "snapshots")
            open("Hekili", "profiles")
            assert.are.equal(K.PageControls.execute, on("Hekili").reset.type)
            assert.are.equal(K.PageControls.input, on("Hekili").new.type)
            ACD:Close("Hekili")
            settle()
            for _, name in ipairs(STOCK) do
                local w = AceGUI:Create(name)
                assert.are.equal(name, w.type)
                assert.is_true(w == before[name][1], name .. ": another one came from the pool")
                assert.are.same(before[name][2], look(w))
                AceGUI:Release(w)
            end
            open("Other", "page")
            local c = on("Other")
            assert.are.same(
                { "Button", "EditBox", "MultiLineEditBox", "Slider", "Keybinding" },
                { c.press.type, c.word.type, c.text.type, c.much.type, c.key.type }
            )
            open("Other", "profiles")
            assert.are.same({ "Button", "EditBox" }, { on("Other").reset.type, on("Other").new.type })
            for _, shared in ipairs({
                LibStub("AceDBOptions-3.0").optionTables[H.Hekili.DB].args,
                LibStub("LibDualSpec-1.0").options,
            }) do
                assert.is_table(shared.new)
                for key, o in pairs(shared) do
                    assert.is_nil(o.dialogControl, key)
                end
            end
        end)
    end)

    it("our Profiles page works on our profiles", function()
        open("Hekili", "profiles")
        local new = on("Hekili").new
        new.editbox:SetText("Raid")
        input.Fire(new.editbox, "OnEnterPressed")
        settle()
        assert.are.equal("Raid", H.Hekili.DB:GetCurrentProfile())
    end)

    -- until the case ends, the two templates give their frames no parts
    local function without()
        local own = {}
        for _, name in ipairs({ "UIPanelButtonTemplate", "InputBoxTemplate" }) do
            own[name], art.TEMPLATES[name] = art.TEMPLATES[name], { parts = {} }
        end
        finally(function()
            for name, t in pairs(own) do
                art.TEMPLATES[name] = t
            end
        end)
    end

    it("a client or an AceGUI without the parts we touch: the game's look, and it works", function()
        without()
        W.set("SetBackdrop", false)
        for _, kind in ipairs({ "execute", "keybinding", "input", "multiline", "range" }) do
            local w = make(kind)
            W.settle()
            for _, f in ipairs({ w.frame, w.button, w.editbox, w.scrollBG }) do
                assert.is_nil(box(f), kind)
            end
            assert.is_nil(rawget(w.frame, "__words"))
            w:SetDisabled(true)
            w:SetDisabled(false)
            AceGUI:Release(w)
        end
    end)

    it("such a client: the kit's own windows open too", function()
        without()
        local bare = priorities.client({ size = { 800, 608 }, picture = true, locale = "enUS" }) -- it opens the gallery: every part
        assert.is_table(bare.priority(PACK))
        bare.dlg:Close()
    end)

    it("a newer AceConfigDialog that goes round our wrapper: the pages open and work", function()
        local stub, name = LibStub, "AceConfigDialog-3.0"
        stub.minors[name] = 80
        setfenv(assert(loadfile("src/Hekili/Libs/AceConfig-3.0/" .. name .. "/" .. name .. ".lua")), H.env)()
        stub.minors[name] = 1093
        open("Hekili", "toggles", "cooldowns")
        assert.are.equal("Keybinding", on("Hekili").key.type)
        input.Fire(on("Hekili").key.button, "OnClick", "LeftButton")
        input.Fire(on("Hekili").key.button, "OnKeyDown", "F7")
        settle()
        assert.are.equal("F7", on("Hekili").key.button:GetText())
    end)
end)
