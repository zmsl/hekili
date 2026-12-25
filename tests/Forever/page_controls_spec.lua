-- tests/Forever/page_controls_spec.lua (1.3.0 lane LOOK-PAGES, owner 12-24: "a throughline of consistent styling"): the options pages'
-- text boxes have the look of our own windows, by widget types of our own; their buttons and key bindings are AceGUI's, red as the game's
-- own (LOOK-RED, owner 12-25). AceGUI's own widgets and the options every addon shares stay as they are.
local art = require("Forever.helpers.stock_art")
local border = require("Forever.helpers.border")
local priorities = require("Forever.helpers.priority_editor")
local entries = require("Forever.helpers.entry_editor")
local stock = require("Forever.helpers.stock_look")
local input = require("vendor.wowui-harness.input")

local PACK = "Arms (wowsims.com)"
local STOCK = { "EditBox", "MultiLineEditBox", "Slider", "Dropdown", "LSM30_Font" }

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
    -- those of our controls that wait in their pools are used no more (AceGUI drops one of an older version)
    local function anew()
        for _, name in ipairs({ "input", "multiline", "range" }) do
            local versions = AceGUI.WidgetVersions
            versions[K.PageControls[name]] = versions[K.PageControls[name]] + 1
        end
    end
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
        anew() -- the gallery's, made before this client could say all of the above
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

    -- the client's red button, all of it: its own picture for the state, its own light, nothing of ours on it
    local function red(f, state)
        assert.is_nil(box(f))
        for _, k in ipairs({ "Left", "Middle", "Right" }) do
            assert.is_true(f[k]:IsShown() and f[k]:GetAlpha() == 1, k)
            assert.are.equal("Interface\\Buttons\\UI-Panel-Button-" .. state, PF.LastCall(f[k], "SetTexture")[1], k)
        end
        assert.is_nil(PF.LastCall(f.light, "SetColorTexture"))
    end

    it("every text box of a page is ours, every button and key binding AceGUI's, on whatever page", function()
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
        ACD:SelectGroup("Hekili", "displays", "Primary", "classic", "captions")
        settle()
        count()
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
        assert.is_true(n.Button > 0 and n.Keybinding > 0)
    end)

    -- the entries of the open list `items` whose words are wider than their place
    local function cut(items)
        local out = {}
        for _, it in ipairs(items) do
            if it.text:GetUnboundedStringWidth() > W.rect(it.text).width then
                out[#out + 1] = it.text:GetText()
            end
        end
        return out
    end

    it(
        "a page's drop-down: its open list has every entry whole, or as wide as the window and in its tooltip",
        function()
            open("Hekili", "packs")
            H.Hekili:SelectPack(PACK)
            settle()
            for _, w in ipairs(widgets(ACD.OpenFrames.Hekili)) do
                if w.type == "TabGroup" then
                    w:SelectTab("lists")
                    break
                end
            end
            settle()
            local lists, entry = on("Hekili").listName, on("Hekili").actionID
            input.Click(lists.button_cover)
            W.settle()
            assert.are.same({}, cut(lists.pullout.items))
            input.Click(entry.button_cover) -- it holds whole conditions
            W.settle()
            assert.is_falsy(lists.open)
            assert.are.equal(800, entry.pullout.frame:GetWidth())
            entry.pullout:FixScroll() -- the client does as the list gets its size
            local long, n = cut(entry.pullout.items), 0
            for _, it in ipairs(entry.pullout.items) do
                input.Fire(it.frame, "OnEnter")
                local tip = W.tooltip()
                local said = tip.owner == it.frame and (tip.lines[1].text or tip.lines[1]) or nil
                if long[n + 1] == it.text:GetText() then
                    n = n + 1
                    assert.are.equal(long[n], said)
                elseif it.text:GetUnboundedStringWidth() < 700 then
                    assert.is_nil(said)
                end
                input.Fire(it.frame, "OnLeave")
            end
            assert.is_true(n > 0 and n == #long, n)
            input.Click(entry.button_cover)
        end
    )

    it("the drop-down over a page's groups too, until another addon may get it", function()
        H.Hekili:EmbedAbilityOptions()
        open("Hekili", "abilities")
        local group
        for _, w in ipairs(widgets(ACD.OpenFrames.Hekili)) do
            group = w.type == "DropdownGroup" and w or group
        end
        local dd = group.dropdown
        dd:AddItem("long", "An ability with a name far longer than the box it stands in")
        input.Click(dd.button_cover)
        W.settle()
        dd.pullout:FixScroll()
        assert.are.same({}, cut(dd.pullout.items))
        local pull = dd.pullout
        ACD:Close("Hekili")
        settle()
        assert.are.same({ false, nil, nil }, { dd.open or false, dd.events.OnOpened, dd.events.OnClosed })
        for _, t in ipairs(H.frames) do
            assert.is_false(rawget(t, "__parent") == pull.frame and rawget(t, "__stub") == "Texture")
        end
        assert.is_nil(group.userdata.appName) -- AceConfigDialog's own answer to the release ran too
    end)

    it("a page's font list is as wide as its longest name, and goes back as it was", function()
        local long = "Expressway Condensed Extra Bold Oblique Nerd Font Mono"
        LibStub("LibSharedMedia-3.0"):Register("font", long, "Fonts\\FRIZQT__.TTF")
        open("Hekili", "toggles", "cooldowns")
        local w = make("font")
        w:SetWidth(200)
        w:SetList()
        w:SetValue(long)
        W.settle()
        local function lines()
            return w.dropdown.contentRepo
        end
        input.Click(w.frame.dropButton)
        W.settle()
        assert.are.same({}, cut(lines()))
        local list = w.dropdown
        assert.are.equal(W.rect(w.frame).left, W.rect(list).left)
        input.Click(w.frame.dropButton)
        assert.is_nil(w.dropdown)
        AceGUI:Release(w)
        w = AceGUI:Create("LSM30_Font") -- another addon's
        w.frame:SetPoint("TOPLEFT", H.env.UIParent, "TOPLEFT", 100, -100)
        w:SetWidth(200)
        w:SetList()
        input.Click(w.frame.dropButton)
        W.settle()
        assert.are.same({ list, 200 }, { w.dropdown, W.rect(list).width })
        input.Click(w.frame.dropButton)
    end)

    it("the tooltip over several displays says a choice's words, also after the page of one was open", function()
        open("Hekili", "displays", "Primary", "classic")
        local plugins, path = H.Hekili.Options.args.displays.plugins, { "captions", "textStyle", "fontStyle" }
        local one, all = plugins.Primary.Primary.args.classic, plugins.Multi.Multi.args.classic
        for _, key in ipairs(path) do
            one, all = one.args[key], all.args[key]
        end
        ACD:SelectGroup("Hekili", "displays", "Primary", "classic", "captions")
        settle()
        assert.are.equal(K.PageControls.select, one.dialogControl)
        local said = all.desc({ "displays", "Multi", "classic", unpack(path) })
        assert.is_truthy(said:find("Primary:|r |cFFFFD100Outline|r", 1, true), said)
    end)

    it("a page's button and key binding: the client's red one, grey metal while off", function()
        open("Hekili", "toggles", "cooldowns")
        local key = on("Hekili").key
        red(key.button, "Up")
        key:SetDisabled(true)
        red(key.button, "Disabled")
        key:SetDisabled(false)
        H.Hekili:SelectPack(PACK)
        settle()
        for _, w in ipairs(widgets(ACD.OpenFrames.Hekili)) do
            if w.type == "TabGroup" then
                w:SelectTab("profile")
                break
            end
        end
        settle()
        local n = 0
        each("Hekili", function(w)
            if w.type == "Button" then
                n = n + 1
                red(w.frame, w.disabled and "Disabled" or "Up")
                assert.is_nil(rawget(w.frame, "__words")) -- gold, as the template has them
            end
        end)
        assert.is_true(n > 1, n)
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
        local function stockOne(name)
            local w = AceGUI:Create(name)
            if name == "LSM30_Font" then
                w:SetList() -- it cannot be released without
            end
            return w
        end
        before_each(function()
            before = {}
            for _, name in ipairs(STOCK) do
                local w = stockOne(name)
                AceGUI:Release(w)
                w = stockOne(name)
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
            assert.are.equal("Button", on("Hekili").reset.type)
            assert.are.equal(K.PageControls.input, on("Hekili").new.type)
            ACD:Close("Hekili")
            settle()
            for _, name in ipairs(STOCK) do
                local w = stockOne(name)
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

    -- What tells each widget waiting in the pool of `name` from a new one, into `wrong`; returns how many there were.
    local function waiting(name, wrong)
        local make, new = AceGUI.WidgetRegistry[name], nil
        AceGUI.WidgetRegistry[name] = function()
            new = make()
            return new
        end
        local got = {}
        while not new do
            got[#got + 1] = AceGUI:Create(name) -- the last one is not from the pool
        end
        AceGUI.WidgetRegistry[name] = make
        new:SetDisabled(true) -- as one comes back that only AceGUI's own calls have touched
        AceGUI:Release(new)
        assert.is_true(new == AceGUI:Create(name))
        local kids = stock.tree(H.frames)
        local own = stock.look(new, kids, PF.LastCall)
        for i, w in ipairs(got) do
            for _, line in ipairs(stock.differ(own, stock.look(w, kids, PF.LastCall))) do
                wrong[#wrong + 1] = ("%s %d of %d: %s"):format(name, i, #got - 1, line)
            end
            AceGUI:Release(w)
        end
        return #got - 1
    end

    describe("the kit's own", function()
        local page
        local function kit(kind)
            page = page or AceGUI:Create("HekiliKitPage")
            page.frame:SetPoint("TOPLEFT", H.env.UIParent, "TOPLEFT", 40, -40)
            page:SetWidth(500)
            page.frame:Show()
            local w = AceGUI:Create(kind)
            page:AddChild(w)
            return w
        end
        after_each(function()
            if page then
                AceGUI:Release(page)
                page = nil
            end
        end)

        it("button is the client's red one: up, down, off, two lines high; the next page gets it clean", function()
            local b = kit("HekiliKitButton")
            b:SetText("Save")
            W.settle()
            local f = b.button.frame
            assert.are.equal("Button", b.button.type)
            red(f, "Up")
            f:GetScript("OnMouseDown")(f, "LeftButton")
            red(f, "Down")
            f:GetScript("OnMouseUp")(f, "LeftButton")
            b:SetDisabled(true, "why")
            red(f, "Disabled")
            b:SetText(("a word "):rep(12))
            page:SetWidth(90)
            W.settle()
            assert.is_true(near(W.rect(b.frame).bottom, W.rect(f.Middle).bottom))
            assert.is_true(f:GetHeight() > 24)
            AceGUI:Release(page)
            page = nil
            local wrong = {}
            assert.is_true(waiting("Button", wrong) >= 1)
            assert.are.same({}, wrong)
        end)

        it("window has the client's red Accept and Cancel, gold round Accept", function()
            P.priority(PACK)
            for _, b in ipairs(P.dlg.buttons) do
                local f = b.widget.button.frame
                assert.are.equal("Button", b.widget.button.type)
                assert.are.equal(1, f.Left:GetAlpha())
                local line = box(f)
                assert.are.equal(b.accept or false, line ~= nil)
                if line then
                    assert.is_nil(line.fill)
                    assert.are.same({ unpack(K.Color("gold"), 1, 3) }, line.line.color)
                end
            end
            P.dlg:Close()
        end)

        it("text box in a slider and over a check grid is one of ours too: the border on its frame", function()
            local slider, grid = kit("HekiliKitSlider"), kit("HekiliCheckGrid")
            slider:SetLabel("Much")
            grid:SetSearch("Search")
            W.settle()
            for w, field in pairs({ [slider.box] = slider, [grid.search] = grid }) do
                assert.are_not.equal("EditBox", w.type)
                gone(w.editbox)
                local r, b = W.rect(w.frame), box(w.frame)
                stands(b, r.left, r.top, r.right, r.bottom)
                assert.are.same(INSIDE, b.fill.color)
                assert.is_nil(box(field.frame))
            end
            assert.are.same(
                { K.Metrics.VALUE_W, K.Metrics.ROW_H },
                { slider.box.frame:GetWidth(), slider.box.frame:GetHeight() }
            )
            slider:SetDisabled(true)
            assert.are.same(plain(true), box(slider.box.frame).line.color)
            -- another scale of the client: the next layout draws the border again, on whole pixels
            K.PixelSize = function()
                return 0.9
            end
            K.RelayoutAll()
            local corner = border.on(W, slider.box.frame)[1]
            assert.is_true(near(9.9, corner:GetWidth()), corner:GetWidth())
        end)
    end)

    it("after our pages and windows, all that waits in AceGUI's pools is as AceGUI makes it", function()
        H.ns.GetAtlasCoords = function()
            return { 0, 1, 0, 1 }
        end
        H.ns.GetAtlasFile = function(atlas)
            return atlas
        end
        H.Hekili:EmbedSpecOptions()
        H.Hekili:EmbedCdmOptions()
        local seen = {}
        for _, page in ipairs({
            { "toggles", "cooldowns" },
            { "displays", "Primary", "main" },
            { "displays", "Primary", "classic" },
            { "packs", "arms", "core" },
            { "packs", "sharePacks", "import" },
            { "cdm" },
            { "snapshots" },
            { "profiles" },
        }) do
            open("Hekili", unpack(page))
            for _, w in ipairs(widgets(ACD.OpenFrames.Hekili)) do
                seen[w.type] = true
            end
        end
        assert.is_true(seen.HekiliSettingsPage and seen.HekiliCdmPanel)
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
        end
        ACD:Close("Hekili")
        settle()
        P.priority(PACK)
        P.open("rage.current>=30&(cooldown.mortal_strike.remains<=1.5|target.health.pct<20)")
        entries.on(P).entry({ action = "overpower", enabled = true, criteria = "rage.current>=30", caption = "Go" })
        P.dlg:Close()
        local ask = K.Prompt.Open({
            title = "Copy",
            text = "To another list.",
            parent = P.host,
            input = { value = "", placeholder = "Name" },
            choices = { { key = "ok", text = "Accept" }, { key = "no", text = "Cancel", accept = false } },
            onAccept = function() end,
            onCancel = function() end,
        })
        W.settle()
        ask:Close()
        settle()

        local wrong, n = {}, {}
        for _, name in ipairs({ "Button", "EditBox", "MultiLineEditBox", "Slider", "Keybinding", "Dropdown" }) do
            n[name] = waiting(name, wrong)
        end
        assert.are.same({}, wrong)
        assert.is_true(n.Button > 0 and n.Dropdown > 0) -- ours take these two; of the others there are only this file's own, or none
    end)

    it(
        "taken again while it stands nowhere, and so has no size: the box keeps its last size until it has one",
        function()
            for kind, part in pairs({
                input = "editbox",
                range = "editbox",
                multiline = "scrollBG",
            }) do
                local w = make(kind)
                W.settle()
                local f, was = w[part], box(w[part])
                f.GetSize = function()
                    return 0, 0
                end
                w:SetWidth(200)
                w:SetDisabled(true)
                f.GetSize = nil
                local now = box(f)
                assert.are.same(plain(true), now.line.color, kind)
                was.line.color, now.line.color = nil, nil
                assert.are.same(was, now, kind)
                AceGUI:Release(w)
            end
        end
    )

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
        anew()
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

    it("a client whose text box has no such parts: the game's look, and it works", function()
        without()
        local w = make("input")
        W.settle()
        assert.is_nil(box(w.editbox))
        w:SetDisabled(true)
        w:SetDisabled(false)
        AceGUI:Release(w)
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
