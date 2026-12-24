-- tests/Forever/apl_priority_tab_view_spec.lua (L2409 lane E3V, step 3): a priority's Source tab in the options window, worked by the
-- mouse: Edit Priority, its Accept, the marked Import. The writing itself is apl_priority_tab_spec.lua's.
local priorities = require("Forever.helpers.priority_editor")
local picture = require("Forever.helpers.picture")
local input = require("vendor.wowui-harness.input")
local mouse = require("Forever.helpers.mouse")

local OUT = os.getenv("KIT_PAGES")
local PACK = "Arms (wowsims.com)"

local function widgets(w, out)
    out = out or {}
    out[#out + 1] = w
    for _, c in ipairs(w.children or {}) do
        widgets(c, out)
    end
    return out
end

describe("the Source tab", function()
    local P, H, ACD, p
    local function window()
        return ACD.OpenFrames.Hekili
    end
    local function settle()
        P.wait(0.1)
        local update = ACD.frame:GetScript("OnUpdate") -- a NotifyChange draws the window again one frame later
        if update then
            update(ACD.frame, 0)
        end
        P.W.settle()
        P.fine()
    end
    -- the tab's option `key`, as it stands there now (nil: hidden, or without a word)
    local function on(key)
        for _, w in ipairs(widgets(window())) do
            local path = w.userdata and w.userdata.path
            local said = key ~= "sourceState" or w.label and (w.label:GetText() or "") ~= "" -- its line is there, empty, in step
            if path and path[#path] == key and w.frame:IsVisible() and said then
                return w
            end
        end
    end
    local function click(key)
        P.dlg = nil
        input.Click(assert(on(key), key).frame)
        settle()
    end
    local function start(size, locale)
        P = priorities.client({ size = size, picture = OUT or true, locale = locale })
        P.window:Hide() -- the real one comes instead
        H = P.H
        P.W.set("GetTextWidth", function(f) -- AceGUI's own tabs ask; the harness knows no button's text
            return f.GetText and #(f:GetText() or "") * 7 or 0
        end)
        local open = P.E.EditPriority.Open
        P.E.EditPriority.Open = function(given)
            P.dlg = open(given)
            P.v = P.dlg.view
            return P.dlg
        end
        ACD = H.env.LibStub("AceConfigDialog-3.0")
        H.Hekili:EmbedPackOptions()
        ACD:SetDefaultSize("Hekili", size[1], size[2])
        H.Hekili:WrapOptionsDialog() -- as the game's open does
        p = H.Hekili.DB.profile.packs[PACK]
        ACD:Open("Hekili")
        H.Hekili:SelectPack(PACK)
        settle()
        for _, w in ipairs(widgets(window())) do
            if w.type == "TabGroup" then
                w:SelectTab("profile")
                break
            end
        end
        settle()
    end
    local function shot(name, dlg)
        if OUT then
            local html, width, h = picture.html(P.G, dlg and dlg.frame or on("reimport").parent.content)
            local file = assert(io.open(("%s/source_%s_%dx%d.html"):format(OUT, name, width, h), "w"))
            file:write(html)
            file:close()
        end
    end
    after_each(function()
        ACD:Close("Hekili")
    end)

    it("opens the window; accepted, the text is there and Import is marked; imported, it runs", function()
        start({ 800, 608 })
        local first, second = p.lists.default[1], p.lists.default[2]
        assert.is_nil(on("sourceState"))
        click("editPriority")
        assert.are.equal("Edit Priority", P.dlg.o.title)
        assert.are.equal(window(), P.dlg.o.parent)
        P.v:Edit("Delete", P.v.m:Rows()[1].id)
        P.press("accept", P.dlg)
        settle()
        assert.are.equal(first, p.lists.default[1])
        assert.is_truthy(on("sourceState"))
        assert.is_truthy(on("reimport").text:GetText():find("Indicator%-Yellow:0|t Import$"))
        local a, b = P.W.rect(on("reimport").frame), P.W.rect(on("sourceState").frame)
        local seen = P.W.rect(on("reimport").parent.scrollframe)
        assert.is_true(
            b.bottom <= seen.bottom and a.bottom <= seen.bottom,
            "out of view: the player must scroll to Import"
        )
        assert.is_true(b.top >= a.top - 6 and b.top <= a.bottom + 12, "the line is not by Import")
        shot("waiting")
        click("reimport")
        assert.are.equal(second, p.lists.default[1])
        assert.is_nil(on("sourceState"))
        assert.are.equal("Import", on("reimport").text:GetText())
    end)

    -- the notice's button that says `word`, clicked
    local function notice(word)
        for _, w in ipairs(widgets(P.dlg.notice)) do
            if w.type == "HekiliKitIcon" and P.plain(w.fs:GetText() or "") == word then
                input.Click(w.frame)
                return settle()
            end
        end
        error("no button " .. word)
    end
    -- `text` in the Text view's box, the caret still in it
    local function type_(text)
        P.v.views:Fire("OnValueChanged", "text")
        P.W.settle()
        P.v.code:Focus()
        P.v.code.edit:SetText(text)
    end

    it("the Text view has the player's own text; looked at, with the caret in it, it is no change", function()
        start({ 800, 608 })
        local own = '\n\ttalents=1\n# a | b\n"actions=slam,if=a||b"\n\n\nactions+=/rend,label=x  y\n\n'
        p.profile = own
        click("editPriority")
        P.v.views:Fire("OnValueChanged", "text")
        P.W.settle()
        P.v.code:Focus()
        P.v.views:Fire("OnValueChanged", "entries")
        settle()
        assert.are.equal((own:gsub("||", "|")), P.v.m.text)
        assert.is_false(P.v.m.changed)
        P.v:Edit("SetEnabled", P.v.m:Rows()[2].id, false)
        P.press("accept", P.dlg)
        settle()
        assert.are.equal((own:gsub("rend,", "rend,enabled=0,")), p.profile)
    end)

    it("accepted twice before Import: the second goes on from the first, and says what waits", function()
        start({ 800, 608 })
        click("editPriority")
        local first = P.v.m:Rows()[1].text
        P.v:Edit("Delete", P.v.m:Rows()[1].id)
        P.press("accept", P.dlg)
        settle()
        click("editPriority")
        assert.is_truthy(P.dlg.o.notice.text:find("Changes not imported yet. Press Import to use them.", 1, true))
        assert.are_not.equal(first, P.v.m:Rows()[1].text)
        assert.is_false(P.v.m.changed)
        P.v:Edit("Delete", P.v.m:Rows()[1].id)
        P.press("accept", P.dlg)
        settle()
        assert.are.equal(0, #P.dlg.children) -- nothing of the player's is replaced: no question
        assert.are_not.equal("open", P.dlg.status)
        local third = p.lists.default[3]
        click("reimport")
        assert.are.equal(third, p.lists.default[1])
    end)

    it("the values of an accepted text are those of the entries that are in play", function()
        start({ 800, 608 })
        local asked
        P.ns.AplInput.Evaluate = function(_, list, index)
            asked = list .. " " .. index
            return function()
                return {}
            end
        end
        click("editPriority")
        P.v:Edit("Delete", P.v.m:Rows()[1].id)
        P.press("accept", P.dlg)
        settle()
        click("editPriority")
        P.v.m:Select(P.v.m:Rows()[2].id)
        P.v:Draw()
        P.wait(1)
        assert.are.equal("default 3", asked)
    end)

    it("a Source text that is not what runs: the window is on it; a button puts the action lists there", function()
        start({ 800, 608 })
        local own = "talents=1\nactions=slam\nactions+=/flask,type=x"
        p.profile = own
        H.env.LibStub("AceConfigRegistry-3.0"):NotifyChange("Hekili")
        settle()
        assert.are.equal("Import", on("reimport").text:GetText()) -- no accepted text waits
        click("editPriority")
        assert.are.equal(own, P.v.m.text)
        assert.is_truthy(
            P.dlg.notice.raw:find("This text differs from your action lists. Import replaces them.", 1, true)
        )
        P.v:Edit("Delete", P.v.m:Rows()[2].id)
        local mine, old = P.v.m.text, P.dlg
        notice("Start from My Action Lists")
        assert.are.equal(old, P.dlg) -- it asks: there was an edit
        P.press("cancel", old.children[1])
        assert.are.equal(mine, P.v.m.text)
        notice("Start from My Action Lists")
        old.children[1]:Press("go")
        settle()
        assert.are_not.equal(old, P.dlg)
        assert.are.equal(#p.lists.default, #P.v.m.lists.default)
        assert.is_truthy(P.v.m.text:find("^talents=1\n"))
        assert.are.equal(own, p.profile)
        P.press("accept", P.dlg)
        settle()
        assert.are_not.equal("open", P.dlg.status) -- no question
        assert.is_nil(P.ns.PriorityTab.State(PACK))
        assert.is_nil(on("sourceState"))
        -- accepted, and an edit of the lists before Import: they differ again
        click("editPriority")
        P.v:Edit("Delete", P.v.m:Rows()[1].id)
        P.press("accept", P.dlg)
        settle()
        click("editPriority")
        assert.is_falsy(P.dlg.o.notice.text:find("differs", 1, true))
        assert.are.equal(1, #P.dlg.o.notice.actions) -- Copy Priority
        P.press("cancel", P.dlg)
        H.Hekili:WriteEntry(PACK, "default", 2, { criteria = "moving" }, { criteria = true })
        click("editPriority")
        assert.are.equal(2, #P.dlg.o.notice.actions)
    end)

    it("accepted on a text that differs: the line still says so, and the button is still there", function()
        start({ 800, 608 })
        H.Hekili:WriteEntry(PACK, "default", 2, { criteria = "moving" }, { criteria = true })
        p.profile = "actions=slam\nactions+=/rend" -- as one of an earlier version, whose lists went on without it
        H.env.LibStub("AceConfigRegistry-3.0"):NotifyChange("Hekili")
        settle()
        local says = "This text differs from your action lists. Import replaces them."
        for _ = 1, 2 do -- each time it is opened
            click("editPriority")
            assert.is_truthy(P.dlg.notice.raw:find(says, 1, true))
            assert.are.equal("Start from My Action Lists", P.dlg.o.notice.actions[2].text)
            assert.is_truthy(
                P.dlg.o.notice.actions[2].tip:find("Comments over entries you no longer have go too.", 1, true)
            )
            P.v:Edit("SetEnabled", P.v.m:Rows()[1].id, not P.v.m:Rows()[1].enabled)
            P.press("accept", P.dlg)
            settle()
            assert.are.equal(says, P.plain(on("sourceState").label:GetText()))
            assert.are.equal("Import", on("reimport").text:GetText())
        end
        click("editPriority")
        notice("Start from My Action Lists")
        P.press("accept", P.dlg)
        settle()
        assert.is_nil(P.ns.PriorityTab.State(PACK))
        assert.are.equal("moving", p.lists.default[2].criteria)
    end)

    -- `text` in the Source box, the caret still in it
    local function typed(text)
        local box = on("profile")
        box:SetFocus()
        box.editBox:SetText(text)
        assert.is_true(box.editBox:HasFocus())
        assert.is_false(box.button:IsShown())
    end
    local function tab(name)
        for _, w in ipairs(widgets(window())) do
            if w.type == "TabGroup" then
                w:SelectTab(name)
                break
            end
        end
        settle()
    end

    it("a Source box or text without an entry loses nothing: Import refuses it and says so", function()
        start({ 800, 608 })
        local NONE = "Nothing was imported: the Source text has no entry."
        local function all(v)
            local out = v
            if type(v) == "table" then
                out = {}
                for k, x in pairs(v) do
                    out[k] = all(x)
                end
            end
            return out
        end
        -- a used priority: its own changes, a note under the last line, a date
        p.lists.default[2].enabled = false
        p.lists.default[3].cancel_if = "moving"
        p.profile = H.ns.Apl.Unparse(p.lists)
        P.ns.PriorityTab.Import(p)
        p.profile, p.date, p.warnings = P.ns.Apl.Unparse(p.lists) .. "# my note", 20250102.030405, "old"
        local was = all(H.Hekili.DB.profile)
        local old = was.packs[PACK]
        for _, c in ipairs({
            { "" },
            { " \n\t\n " },
            { "foo", true },
            { "# only a note", true },
            { "talents=1\n\tactions+=/slam", true },
            { "actions=\nactions+=/ ", true },
        }) do
            for _, key in ipairs({ "reimport", "editPriority", "author", "date" }) do
                local name = ("%q %s"):format(c[1], key)
                p.profile, p.warnings = old.profile, "old"
                ACD:Open("Hekili")
                settle()
                typed(c[1])
                if key == "author" or key == "date" then
                    on(key).editbox:SetFocus()
                    on(key):Fire("OnEnterPressed", old.author or "")
                    settle()
                else
                    click(key)
                    if key == "editPriority" then
                        P.press("cancel", P.dlg)
                        settle()
                    end
                end
                local now, want = all(H.Hekili.DB.profile), c[2] and c[1]:gsub("%s+$", "") or old.profile
                local mine = now.packs[PACK]
                assert.are.equal(want, mine.profile, name)
                assert.are.equal(want, on("profile"):GetText(), name)
                if key == "reimport" then
                    assert.are.equal(c[2] ~= nil, mine.warnings == NONE, name)
                    assert.is_truthy(on("warnings"):GetText():find(c[2] and NONE or "Imported", 1, true), name)
                else
                    assert.are.equal("old", mine.warnings, name)
                end
                assert.are.equal(c[2], on("sourceState") and true, name)
                if c[2] then -- it does not say that Import replaces the lists
                    assert.is_truthy(on("sourceState").label:GetText():find(NONE, 1, true), name)
                end
                mine.profile, mine.warnings, mine.author = old.profile, old.warnings, old.author
                assert.are.same(was, now, name)
            end
        end
        -- no text at all is no news until Import is pressed; a text with an entry goes on as before
        for _, text in ipairs({ "", false }) do
            p.profile, p.warnings = text or nil, "old"
            ACD:Open("Hekili")
            settle()
            assert.is_nil(on("sourceState"))
            click("reimport")
            assert.is_truthy(on("sourceState").label:GetText():find(NONE, 1, true))
            assert.are.same(old.lists, all(p.lists))
        end
        typed("actions=slam")
        click("reimport")
        assert.are.equal("slam", p.lists.default[1].action)
        assert.is_nil(on("sourceState"))
    end)

    it("what is typed in the Source box is the Source text once the box loses the keys", function()
        start({ 800, 608 })
        local first = p.profile
        local ways = {
            escape = function()
                P.W.key("ESCAPE")
                assert.is_truthy(window())
            end,
            ["a click on the window"] = function()
                window().frame:GetScript("OnMouseDown")(window().frame)
            end,
            ["another box"] = function()
                local box = on("author").editbox
                box:SetFocus()
                P.wait(0.1)
                settle()
                assert.is_true(box:HasFocus(), "the page was drawn again under the caret")
                box:ClearFocus()
            end,
            ["a button"] = function()
                click("editPriority")
                assert.is_truthy(P.v.m.text:find("actions=slam", 1, true))
                P.press("cancel", P.dlg)
            end,
            ["another tab"] = function()
                tab("lists")
                tab("profile")
            end,
            ["another priority"] = function()
                H.Hekili:SelectPack("Fury (wowsims.com)")
                settle()
                H.Hekili:SelectPack(PACK)
                settle()
                tab("profile")
            end,
            ["the options closed"] = function()
                ACD:Close("Hekili")
                ACD:Open("Hekili")
            end,
            ["the page drawn again"] = function()
                ACD:Open("Hekili")
            end,
        }
        local n = 0
        for name, leave in pairs(ways) do
            n = n + 1
            local text = "\tactions+=/skipped\nactions=slam\n# " .. n
            typed(text .. "\n")
            assert.are_not.equal(text, p.profile)
            leave()
            settle()
            assert.are.equal(text, p.profile, name)
            ACD:Open("Hekili")
            settle()
            assert.are.equal(text, on("profile"):GetText(), name)
            assert.is_truthy(on("sourceState"), name)
            typed("  \n")
            leave = ways.escape()
            settle()
            assert.are.equal(text, p.profile, name)
            assert.are.equal(text, on("profile"):GetText(), name)
        end
        -- the line comes by itself
        p.profile = first
        ACD:Open("Hekili")
        settle()
        assert.is_nil(on("sourceState"))
        typed("actions=slam,label=Now")
        P.W.key("ESCAPE")
        P.wait(0.1)
        settle()
        assert.is_truthy(on("sourceState"))
        -- also when the player goes on into another box, which keeps the caret and what is in it; and it goes again
        for _, c in ipairs({ { first, nil }, { "actions=slam,label=Now", true }, { "foo", true } }) do
            typed(c[1])
            local box = on("author").editbox
            box:SetFocus()
            box:SetText("Me")
            settle()
            assert.are.equal(c[2], on("sourceState") and true)
            assert.are.equal(box, on("author").editbox)
            assert.is_true(box:HasFocus())
            assert.are.equal("Me", box:GetText())
            local below, line = P.W.rect(on("profile").frame), on("sourceState")
            assert.is_true(not line or P.W.rect(line.frame).bottom <= below.top, "over the Source box")
            box:SetText("")
            box:ClearFocus()
        end
        p.profile = "actions=slam,label=Now"
        ACD:Open("Hekili")
        settle()
        -- one click on Import takes what is typed
        typed("actions=slam,label=Then\n")
        click("reimport")
        assert.are.equal("Then", p.lists.default[1].label)
        assert.are.equal("actions=slam,label=Then", p.profile)
        assert.is_nil(on("sourceState"))
        -- nothing typed: the text stays to the letter
        p.profile = first .. "\n"
        ACD:Open("Hekili")
        settle()
        on("profile"):SetFocus()
        click("reimport")
        assert.are.equal(first .. "\n", p.profile)
    end)

    it("the Source box writes into the priority it showed, also when another profile is there by then", function()
        start({ 800, 608 })
        local DB, mine = H.Hekili.DB, p
        local first = mine.profile
        typed("actions=slam")
        DB:SetProfile("Other")
        local other = rawget(DB.profile.packs, PACK)
        assert.are_not.equal(mine, other)
        window().frame:GetScript("OnMouseDown")(window().frame)
        settle()
        assert.are.equal("actions=slam", mine.profile)
        assert.are.equal(first, other.profile)
        -- a priority the other profile has none of
        DB:SetProfile("Default")
        local copy = "Mine alone"
        DB.profile.packs[copy] = nil
        rawset(
            DB.profile.packs,
            copy,
            { spec = p.spec, builtIn = false, profile = "actions=slam", lists = { default = {}, precombat = {} } }
        )
        local own = rawget(DB.profile.packs, copy)
        H.Hekili:EmbedPackOptions()
        ACD:Open("Hekili")
        H.Hekili:SelectPack(copy)
        settle()
        tab("profile")
        typed("actions=rend")
        DB:SetProfile("Other")
        window().frame:GetScript("OnMouseDown")(window().frame)
        settle()
        assert.are.equal("actions=rend", own.profile)
        assert.is_nil(rawget(DB.profile.packs, copy))
    end)

    it("what is typed is kept at a reload or logout with the caret still in the box", function()
        start({ 800, 608 })
        typed("actions=slam")
        H.Fire("PLAYER_LOGOUT")
        assert.are.equal("actions=slam", H.env.HekiliDB.profiles.Default.packs[PACK].profile) -- what the client writes to disk
        local box = on("profile")
        box:ClearFocus()
        assert.is_false(box.editBox:IsEventRegistered("PLAYER_LOGOUT"), "it listens only while it has the keys")
    end)

    it("a click on a control's middle hits it, as in ui_clicks_spec.lua", function()
        for _, size in ipairs({ { 640, 500 }, { 800, 608 }, { 1250, 700 } }) do
            start(size)
            local mouse = require("Forever.helpers.mouse")
            local n, bad = mouse.missed(P.W, on("profile").parent.frame)
            assert.are.same({}, bad)
            assert.is_true(n > 5, n)
            p.profile = "actions=slam" -- the line beside Import too
            ACD:Open("Hekili")
            settle()
            assert.is_truthy(on("sourceState"))
            assert.are.same({}, select(2, mouse.missed(P.W, on("profile").parent.frame)))
            ACD:Close("Hekili")
        end
    end)

    it("Copy Priority takes along what is typed, one that does not read as well, also with the caret in it", function()
        start({ 800, 608 })
        for _, text in ipairs({ "actions=slam\nactoins+=/rend", "actions=slam\nactions+=/rend" }) do
            H.Hekili:SelectPack(PACK)
            settle()
            tab("profile")
            click("editPriority")
            type_(text)
            local old = P.dlg
            notice("Copy Priority")
            assert.are_not.equal(old, P.dlg)
            assert.are_not.equal(PACK, P.dlg.o.subtitle)
            local shown = P.v.m.typed or P.v.m.text
            assert.are.equal(text, shown:sub(1, #text))
            assert.are.equal(P.v.m.typed and "text" or "entries", P.v.view)
            if P.v.m.typed then
                assert.are.equal(text, P.v.code.value)
            end
            P.dlg:Close()
            settle()
        end
    end)

    it("in a fight the window opens to read, and goes with the options window", function()
        start({ 800, 608 })
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        click("editPriority")
        local dlg = P.dlg
        assert.is_true(dlg.readOnly)
        assert.is_true(P.button("accept", dlg).disabled)
        H.ctl.combat = false
        H.Fire("PLAYER_REGEN_ENABLED")
        assert.is_falsy(dlg.readOnly)
        local was = p.profile
        P.v:Edit("Delete", P.v.m:Rows()[1].id)
        ACD:Close("Hekili")
        settle()
        assert.are_not.equal("open", dlg.status)
        assert.are.equal(was, p.profile)
    end)

    it("the options window gets its corner and edges back when a dialog over it fails to open", function()
        start({ 800, 608 })
        local host, Open = window(), P.K.Dialog.Open
        local function own() -- how high they lie in it
            local out = {}
            for _, name in ipairs({ "sizer_se", "sizer_s", "sizer_e" }) do
                out[name] = host[name] and host[name]:GetFrameLevel() - host.frame:GetFrameLevel()
            end
            return out
        end
        local levels = own()
        for _, part in ipairs({ "tools", "onRoom", "build" }) do
            pcall(Open, {
                title = "x",
                parent = host,
                fill = true,
                [part] = function()
                    error("boom")
                end,
            })
            assert.are.same(levels, own(), part)
            H.errors = {}
        end
        local function whole()
            local dlg = Open({ title = "y", parent = host, fill = true })
            assert.is_true(host.sizer_se:GetFrameLevel() > dlg.frame:GetFrameLevel())
            assert.are.same({}, host.sizer_e and mouse.framed(P.W, host, dlg.frame) or {})
            dlg:Close()
        end
        whole()
        assert.are.same(levels, own())
        local edge = host.sizer_e
        host.sizer_e, levels.sizer_e = nil, nil -- another copy of AceGUI may lack one
        whole()
        assert.are.same(levels, own())
        host.sizer_e = edge
    end)

    -- the two lines of its own corner: UI-Tooltip-Border by its number, as only AceGUI's Frame names it
    it("one corner is drawn, the options window's own, whatever lies over it", function()
        start({ 800, 608 })
        local host = window()
        local function corners()
            local own, others = 0, 0
            for _, o in ipairs(H.frames) do
                local call = P.W.PF.LastCall(o, "SetTexture")
                if call and call[1] == 137057 and o:IsVisible() then
                    own, others = own + 1, others + (rawget(o, "__parent") == host.sizer_se and 0 or 1)
                end
            end
            return { own, others }
        end
        assert.are.same({ 2, 0 }, corners())
        click("editPriority")
        settle()
        local id = P.v.m:Rows()[1].id
        assert.are.same({ 2, 0 }, corners())
        for _, over in ipairs({ "OpenEntry", "PickList", "NameList" }) do
            P.v[over](P.v, id)
            settle()
            assert.are.same({ 2, 0 }, corners(), over)
            P.dlg.children[1]:Close()
        end
    end)

    it("the options window is sized and moved under its dialogs, by its own corner and title", function()
        start({ 800, 608 })
        local host = window()
        local frame, did, size, corner, mover = host.frame, {}, { 800, 608 }, host.sizer_se, host.titletext:GetParent()
        local function own() -- how high its own parts lie in it
            local out = {}
            for _, name in ipairs({ "sizer_se", "sizer_s", "sizer_e" }) do
                out[name] = host[name]:GetFrameLevel() - frame:GetFrameLevel()
            end
            return out
        end
        local levels = own()
        -- what the client does for a window: only it sizes one
        function frame:StartSizing(point)
            did[#did + 1] = "size " .. point
        end
        function frame:StartMoving()
            did[#did + 1] = "move"
        end
        function frame:StopMovingOrSizing()
            did[#did + 1] = "stop"
        end
        local function drag(w, h)
            frame:SetSize(w, h)
            P.W.settle()
        end
        click("editPriority")
        P.v:OpenEntry(P.v.m:Rows()[1].id)
        settle()
        local outer, inner = P.dlg, P.dlg.children[1]
        local covered, room = 0, outer.o.onRoom -- the window under the other: laid out once that one is gone
        outer.o.onRoom = function(...)
            covered = covered + 1
            return room(...)
        end
        for _, dlg in ipairs({ inner, outer }) do
            did = {}
            assert.are.same({}, mouse.framed(P.W, host, dlg.frame))
            local function free() -- the whole corner, the buttons as far from the window's edge as its own Close
                local own, last = P.W.rect(host.frame), P.W.rect(dlg.buttons[#dlg.buttons].widget.frame)
                assert.is_true(math.abs(own.right - last.right - 27) < 1, own.right - last.right)
                assert.is_true(math.abs(own.bottom - last.bottom - 17) < 1, own.bottom - last.bottom)
                assert.is_true(last.right <= P.W.rect(corner).left)
            end
            free()
            corner:GetScript("OnMouseDown")(corner)
            local drawn, own = 0, dlg.o.onRoom
            dlg.o.onRoom = function(...)
                drawn = drawn + 1
                return own(...)
            end
            for n = 1, 20 do -- as many frames in no time
                drag(size[1] + 5 * n, size[2] + 5 * n)
                assert.are.equal(frame:GetWidth() - 24, outer.frame:GetWidth())
                assert.are.equal(frame:GetWidth() - 24, dlg.frame:GetWidth())
            end
            size = { size[1] + 100, size[2] + 100 }
            local first = drawn
            P.wait(0.2)
            settle()
            assert.is_true(first <= 5 and drawn > first and drawn <= 2 * first, first .. " then " .. drawn)
            dlg.o.onRoom = own
            assert.are.equal(size[1] - 24, dlg.width)
            assert.are.same({}, mouse.framed(P.W, host, dlg.frame))
            free()
            corner:GetScript("OnMouseUp")(corner)
            mover:GetScript("OnMouseDown")(mover)
            mover:GetScript("OnMouseUp")(mover)
            assert.are.same({ "size BOTTOMRIGHT", "stop", "move", "stop" }, did)
            assert.are.equal(size[1], (host.status or host.localstatus).width) -- kept, as the window's own
            if dlg == inner then
                assert.are.equal(0, covered)
                P.press("cancel", dlg)
                assert.is_true(covered > 0)
                assert.are.equal(size[1] - 24, outer.width)
                settle()
            end
        end
        -- a fight, and the window closed, in the middle of a drag; what was edited stays until then
        P.v:Edit("Delete", P.v.m:Rows()[1].id)
        local text = P.v.m.text
        did = {}
        corner:GetScript("OnMouseDown")(corner)
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        drag(800, 120) -- the least the options may be
        P.wait(0.2)
        assert.are.equal(120 - 27 - 11, outer.frame:GetHeight())
        H.ctl.combat = false
        H.Fire("PLAYER_REGEN_ENABLED")
        drag(900, 700)
        P.wait(0.2)
        assert.are.equal(text, P.v.m.text)
        type_(text .. "actions.c=slam\n")
        corner:GetScript("OnMouseUp")(corner)
        corner:GetScript("OnMouseDown")(corner) -- it takes the keys, as each click on the window does
        assert.is_truthy(P.v.m.text:find("actions.c=slam", 1, true))
        did = {}
        outer:Close()
        corner:GetScript("OnMouseUp")(corner)
        assert.are.same({ "stop" }, did)
        assert.are.same(levels, own())
        -- a question fills nothing: it lies over the whole window, its corner too, and has its own border
        local ask =
            P.ns.UIKit.Prompt.Open({ title = "x", parent = window(), choices = { { key = "go", text = "go" } } })
        settle()
        local r = P.W.rect(corner)
        assert.are.equal(ask.overlay, (mouse.hit(P.W, r.left + 12, r.top + 12)))
        assert.is_truthy(P.W.PF.Backdrop(ask.frame).edgeFile)
        ask:Close()
    end)

    for _, size in ipairs(OUT and { { 800, 608 }, { 1160, 820 } } or {}) do
        for _, locale in ipairs({ "enUS", "deDE", "zhCN" }) do
            it("pictures of the notices " .. size[1] .. " " .. locale, function()
                start(size, locale)
                local own = p.profile
                p.profile = "talents=1\n# Opener\nactions=slam\nactions+=/flask,type=x\nactions+=/snapshot_stats\nactions+=/slma\n"
                    .. "actions+=/\nactions+=/rend"
                click("editPriority")
                shot("open_differs_" .. locale, P.dlg)
                P.v:Edit("Delete", P.v.m:Rows()[1].id)
                notice(H.ns.L["Start from My Action Lists"])
                shot("discard_question_" .. locale, P.dlg)
                P.dlg.children[1]:Press("go")
                settle()
                shot("open_lists_" .. locale, P.dlg)
                P.v:Type(("slam\n"):rep(300))
                settle()
                shot("many_issues_" .. locale, P.dlg)
                P.dlg:Close()
                p.profile = own
                click("editPriority")
                P.v:Edit("Delete", P.v.m:Rows()[1].id)
                P.press("accept", P.dlg)
                settle()
                click("editPriority")
                shot("open_waiting_" .. locale, P.dlg)
                P.dlg:Close()
            end)
        end
    end

    for _, c in
        ipairs(OUT and {
            { { 1160, 820 } },
            { { 800, 608 }, "deDE" },
            { { 1160, 820 }, "deDE" },
            { { 800, 608 }, "zhCN" },
            { { 1160, 820 }, "zhCN" },
        } or {})
    do
        it("picture " .. c[1][1] .. " " .. (c[2] or "enUS"), function()
            start(c[1], c[2])
            p.profile = p.profile .. "\nactions+=/slam"
            H.env.LibStub("AceConfigRegistry-3.0"):NotifyChange("Hekili")
            settle()
            shot("differs_" .. (c[2] or "enUS"))
        end)
    end
end)
