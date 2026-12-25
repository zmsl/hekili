-- tests/Forever/apl_entry_tab_view_spec.lua (L2409 lane E2V; matrix V84): a priority's Action Lists tab in the options window,
-- worked by the mouse: the picked entry to read, the Edit icon, the plus, Edit Conditions. The writing itself is
-- apl_entry_tab_spec.lua's.
local entries = require("Forever.helpers.entry_editor")
local picture = require("Forever.helpers.picture")
local checks = require("Forever.helpers.layout_checks")
local border = require("Forever.helpers.border")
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

describe("the Action Lists tab", function()
    local P, H, ACD, list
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
        P.dlg = P.K.Dialog.Top and P.K.Dialog.Top() or P.dlg
        P.fine()
    end
    -- what stands on the tab's page, without colours
    local function page()
        local out = {}
        for _, w in ipairs(widgets(window())) do
            if w.type == "HekiliEntryPage" and w.frame:IsVisible() then
                for _, c in ipairs(widgets(w)) do
                    if c.type == "HekiliKitText" then
                        out[#out + 1] = P.plain(c.shown)
                    elseif c.type == "HekiliKitCard" then
                        out[#out + 1] = "[" .. P.plain(c.title:GetText()) .. "]"
                    elseif c.type == "HekiliKitCode" then
                        out[#out + 1] = "<" .. c.value .. ">"
                    end
                end
            end
        end
        return (table.concat(out, " / "):gsub("|T.-|t ", ""):gsub("|[Ww]", ""):gsub("||", "|"))
    end
    local function icon(desc)
        for _, w in ipairs(widgets(window())) do
            local option = w.userdata and w.userdata.option
            if option and option.desc == desc and w.frame:IsVisible() then
                return w
            end
        end
    end
    local function press(w)
        P.dlg = nil
        local was = {}
        for _, name in ipairs({ "EditEntry", "EditConditions" }) do
            local open = P.E[name].Open
            was[name] = open
            P.E[name].Open = function(given)
                P.dlg = open(given)
                P.v = P.dlg and P.dlg.view
                return P.dlg
            end
        end
        input.Click((w.tool or w).frame)
        for name, open in pairs(was) do
            P.E[name].Open = open
        end
        P.W.settle()
        return P.dlg
    end
    local function pressConditions()
        for _, w in ipairs(widgets(window())) do
            if w.type == "HekiliKitIcon" and P.plain(w.fs:GetText() or ""):find("Edit Conditions…", 1, true) then
                return press(w)
            end
        end
    end
    local function show(entry)
        if entry then
            list[1] = entry
            H.Hekili:LoadScripts()
        end
        ACD:Open("Hekili")
        H.Hekili:SelectPack(PACK)
        settle()
        for _, w in ipairs(widgets(window())) do
            if w.type == "TabGroup" then
                w:SelectTab("lists")
                break
            end
        end
        settle()
    end
    -- the page alone: the renderer has no drawing of AceGUI's own tabs and buttons round it
    local function shot(name)
        for _, w in ipairs(OUT and widgets(window()) or {}) do
            if w.type == "HekiliEntryPage" then
                local html, width, h = picture.html(P.G, w.frame)
                local file = assert(io.open(("%s/tab_%s_enUS_%dx%d.html"):format(OUT, name, width, h), "w"))
                file:write(html)
                file:close()
            end
        end
    end

    local function client(locale)
        local named = locale == "enUS" or locale == "deDE" -- the picture's spells have no other names
        P = entries.client({ size = { 800, 608 }, picture = named and (OUT or true), locale = locale })
        P.window:Hide() -- the real one comes instead
        H = P.H
        P.W.set("GetTextWidth", function(f) -- AceGUI's own tabs ask; the harness knows no button's text
            return f.GetText and #(f:GetText() or "") * 7 or 0
        end)
        ACD = H.env.LibStub("AceConfigDialog-3.0")
        H.Hekili:EmbedPackOptions()
        ACD:SetDefaultSize("Hekili", 800, 608)
        H.Hekili:WrapOptionsDialog() -- as the game's open does
        list = H.Hekili.DB.profile.packs[PACK].lists.default
    end
    before_each(function()
        client("enUS")
    end)
    after_each(function()
        ACD:Close("Hekili")
        H.Hekili.entryTabOff = nil
    end)

    it("has every control where a click hits it, on the tab and in the window over it", function()
        local function fine(root)
            local n, missed = mouse.missed(P.W, root)
            assert.is_true(n > 10)
            assert.are.same({}, missed)
        end
        show({ action = "overpower", enabled = true, criteria = "rage.current>5" })
        fine(window().frame)
        local dlg = press(icon("Edit Entry"))
        assert.are.same({}, mouse.framed(P.W, window(), dlg.frame))
        fine(dlg.frame)
        assert.is_true(dlg.notice.frame:IsVisible()) -- the priority is a built-in one
        assert.are.equal(P.words.built_in, dlg.notice.raw)
    end)

    it("the icon for Edit Entry is the game's pencil, or the old note where the client has none", function()
        show({ action = "overpower", enabled = true })
        local function drawn()
            local w, got = icon("Edit Entry"), nil
            local draw = w.tool.Draw
            function w.tool.Draw(self, o)
                got = o
                return draw(self, o)
            end
            w:SetImage(w.userdata.option.image) -- as AceConfigDialog does
            w.tool.Draw = draw
            return got.icon or got.texture
        end
        assert.are.equal("Pencil-Icon", drawn())
        P.pencil(false)
        assert.are.equal("Interface\\Buttons\\UI-GuildButton-PublicNote-Up", drawn())
        P.pencil(true)
    end)

    it("a click into Caption leaves the keys there, while the window goes on drawing (owner 12-23)", function()
        show({ action = "overpower", enabled = true, criteria = "rage.current>5" })
        local dlg = press(icon("Edit Entry"))
        local v = P.v
        local function click(f)
            local r = P.W.solved(f)
            P.at(r.left + r.width / 2, r.top + r.height / 2)
        end
        v.form:ScrollLines(1000)
        P.W.settle()
        v.form:ScrollTo(v.display.built.caption.field.w.frame)
        P.W.settle()
        local edit = v.display.built.caption.field.w.edit
        local r = P.W.solved(edit)
        assert.is_true(edit == mouse.hit(P.W, r.left + r.width / 2, r.top + r.height / 2))
        edit:SetFocus() -- as the client does for a click on a box
        P.W.type("Go")
        P.wait(2) -- the marks ask again
        v:Draw()
        H.env.LibStub("AceConfigRegistry-3.0"):NotifyChange("Hekili")
        settle()
        assert.is_true(edit == P.W.focus())
        assert.are.equal("Go", edit:GetText())
        assert.are.equal("open", dlg.status)
    end)

    it("says what the entry does, sets and asks, and shows no old field", function()
        show({
            action = "overpower",
            enabled = false,
            cycle_targets = 1,
            max_cycle_targets = "3",
            focus = 2,
            caption = "a|b",
            criteria = "rage.current>30||moving",
        })
        assert.are.equal(
            "[Overpower] / Off / Cycle Targets / Max Cycle Targets: 3 / Focus Tier: 2 / Caption: a|b / Conditions: / "
                .. "<rage.current>30|moving>",
            page()
        )
        assert.is_nil(icon("If disabled, this entry will not be shown even if its criteria are met."))
        shot("entry")
    end)

    for tag, locales in pairs({ [""] = { "enUS", "deDE" }, [" #slow"] = { "esES", "frFR", "itIT", "zhCN" } }) do
        it("the page keeps the layout rules in " .. table.concat(locales, ", ") .. tag, function()
            for _, locale in ipairs(locales) do
                if locale ~= "enUS" then
                    client(locale)
                end
                show({
                    action = "overpower",
                    cycle_targets = 1,
                    max_cycle_targets = "3",
                    target_if = "target.time_to_die>5",
                    line_cd = "3",
                    focus = 2,
                    caption = "Now",
                    description = ("many words "):rep(20),
                    criteria = ("rage.current>30|"):rep(30) .. "moving",
                })
                local script = H.Hekili.Scripts.DB[PACK .. ":default:1"]
                script.ConditionFault = "1: a | b"
                H.env.LibStub("AceConfigRegistry-3.0"):NotifyChange("Hekili")
                for _, width in ipairs({ 800, 1160 }) do
                    window():SetWidth(width)
                    window():DoLayout()
                    settle()
                    local seen
                    for _, w in ipairs(widgets(window())) do
                        if w.type == "HekiliEntryPage" and w.frame:IsVisible() then
                            local C = checks.new(P.W, P.K)
                            C.all(w)
                            C.spacing(w)
                            assert.are.same({}, (P.broken(C, w)), locale .. " " .. width)
                            assert.is_true(C.n > 20)
                            seen = w.children[1].type == "HekiliKitNotice"
                        end
                    end
                    assert.is_true(seen)
                end
                ACD:Close("Hekili")
            end
        end)
    end

    it("the Edit icon opens Edit Entry on it; accepted, the tab shows what is there now", function()
        show({ action = "overpower", enabled = true, criteria = "rage.current>30||moving" })
        local dlg = press(icon("Edit Entry"))
        assert.are.equal("Edit Entry", dlg.o.title)
        P.v:Edit("Add", "cycle_targets")
        P.v:Edit("Set", "caption", "Now")
        P.press("accept", dlg)
        settle()
        assert.are.same({
            action = "overpower",
            enabled = true,
            criteria = "rage.current>30||moving",
            cycle_targets = 1,
            caption = "Now",
        }, list[1])
        assert.truthy(page():find("Cycle Targets / Caption: Now", 1, true), page())
        assert.is_nil(ACD.OpenFrames.Hekili.frame.dialog)
    end)

    -- the player leaves the box of `key` with `typed` in it, which the client hands over with each | as ||
    local function typeIn(key, typed)
        local box
        for _, rec in ipairs(P.v.lists) do
            if rec.built[key] then
                rec.card:SetCollapsed(false)
                P.W.settle()
                box = rec.built[key].field.w
            end
        end
        box.edit:SetFocus()
        box.edit:SetText((typed:gsub("|", "||")))
        box.edit:GetScript("OnTextChanged")(box.edit, true)
        box.edit:ClearFocus()
        P.W.settle()
        return box
    end

    it(
        "a | typed in any box is stored as the old field stored it, shown as typed, and stays when it is opened again",
        function()
            local spell = { action = "overpower", enabled = true, line_cd = "1" }
            local variable =
                { action = "variable", enabled = true, var_name = "abc", op = "setif", value = "1", value_else = "2" }
            show(spell)
            for _, c in ipairs({
                { spell, "caption", "|T132155:0|t" },
                { spell, "caption", "a||b" },
                { spell, "description", "one | two" },
                { spell, "description", "a||b|c" },
                { spell, "label", "|cffff0000R1|r" },
                { spell, "label", "a||b" },
                { spell, "label", "a|||b" },
                { spell, "label", "||||" },
                { spell, "description", "|||" },
                { spell, "description", "a|||||b||||||c|||||||||" },
                { spell, "label_if", "moving|rage.current>5" },
                { variable, "value", "moving|rage.current>5" },
                { variable, "value_else", "moving|rage.current>5" },
            }) do
                local entry, key, typed = c[1], c[2], c[3]
                local client_ = typed:gsub("|", "||")
                local function fresh()
                    local out = {}
                    for k, v in pairs(entry) do
                        out[k] = v
                    end
                    return out
                end
                list[1] = fresh()
                H.Hekili:SetActionOption({ "packs", PACK, "lists", "group", key }, client_)
                local old = list[1][key]
                list[1] = fresh()
                local dlg = press(icon("Edit Entry"))
                assert.are.equal(typed, typeIn(key, typed).value, key)
                P.press("accept", dlg)
                settle()
                assert.are.equal(old, list[1][key], key .. " " .. typed)
                dlg = press(icon("Edit Entry"))
                assert.are.equal(client_, (typeIn(key, typed).edit:GetText()), key) -- the same text: no edit
                assert.is_false(P.v.m.changed, key)
                P.press("accept", dlg)
                settle()
                assert.are.equal(old, list[1][key], key)
            end
        end
    )

    it(
        "a Caption typed here has at most 20 characters, its icons not counted; one that was longer closes nothing",
        function()
            show({ action = "overpower", enabled = true })
            local dlg = press(icon("Edit Entry"))
            typeIn("caption", "|T132155:0|t12345678901234567890")
            assert.is_true(P.v.m.accept)
            typeIn("caption", "123456789012345678901")
            assert.is_true(dlg.buttons[2].widget.disabled)
            assert.are.equal("Caption: Caption text should be 20 characters or less.", P.issues()[1].text)
            typeIn("caption", "short")
            assert.is_true(P.v.m.accept)
            P.press("cancel", dlg)
            list[1] = { action = "overpower", enabled = true, caption = "imported, and longer than that" }
            dlg = press(icon("Edit Entry"))
            P.v:Edit("Set", "description", "x")
            P.press("accept", dlg)
            settle()
            assert.are.equal("x", list[1].description)
        end
    )

    it(
        "Edit Conditions on the tab opens it alone; one Accept writes the conditions, and a lost comment is told",
        function()
            show({ action = "overpower", enabled = true, criteria = "moving -- walking", caption = "a|b" })
            local said, chat = nil, H.Hekili.Print
            H.Hekili.Print = function(_, text)
                said = text
            end
            local dlg = pressConditions()
            assert.are.equal("Edit Conditions", dlg.o.title)
            assert.are.equal("{spell:7384}", dlg.o.subtitle:match("{.-}")) -- Overpower
            assert.are.equal(0, #dlg.children)
            assert.truthy(P.plain(P.v.summary.total.fs:GetText()):find("^Action Result"))
            P.press("accept", dlg) -- nothing changed: nothing is written, the comment is there
            assert.are.equal("moving -- walking", list[1].criteria)
            assert.is_nil(said)
            dlg = pressConditions()
            dlg.view.m:SetText("rage.current>5|moving")
            dlg.view:Draw()
            P.press("accept", dlg)
            settle()
            H.Hekili.Print = chat
            assert.are.same(
                { action = "overpower", enabled = true, criteria = "rage.current>5||moving", caption = "a|b" },
                list[1]
            )
            assert.are.equal("The comment in Conditions is gone.", said)
            assert.truthy(page():find("<rage.current>5|moving>", 1, true), page())
        end
    )

    -- lines whose type no editor changes: their conditions could be written in the old fields too
    local STEPS = { { action = "rend", criteria = "a||b" }, { action = "overpower" } }
    for name, c in pairs({
        sequence = {
            { action = "sequence", enabled = true, window_name = "one", criteria = "moving", steps = STEPS },
            "[Sequence: Rend, Overpower] / Conditions: / <moving>",
        },
        restart_sequence = {
            { action = "restart_sequence", enabled = true, window_name = "one", criteria = "moving" },
            "[Restart Sequence: one] / Conditions: / <moving>",
            "Window Name: Unknown name here: one. Check its spelling.",
        },
        window = {
            { action = "window", window_name = "two", duration = "6" },
            "[Rotation Window: two] / Conditions: Not set",
            "Conditions: A rotation window takes no conditions. With them it stops working when you press Accept.",
        },
    }) do
        it("the conditions of a line only read here are written, by both windows: " .. name, function()
            local entry, says, warned = c[1], c[2], c[3]
            H.Hekili.LoadScripts = function() end -- one line alone is no priority the engine takes
            show(entry)
            local steps = entry.steps
            local n = 0
            for key in pairs(entry) do
                n = n + 1
            end
            assert.are.equal(says, page())
            shot(name)
            local dlg = pressConditions()
            dlg.view.m:SetText("rage.current>5|moving")
            dlg.view:Draw()
            local told = dlg.view.m.issues[1] -- a window's stops it: said before Accept here too
            assert.are.equal(
                name == "window" and "Conditions: " .. H.ns.Apl.Docs.IssueText(told) or nil,
                name == "window" and warned or told
            )
            P.press("accept", dlg)
            settle()
            assert.are.equal("rage.current>5||moving", list[1].criteria)
            dlg = press(icon("Edit Entry"))
            assert.are.equal(warned, P.issues()[1] and P.issues()[1].text)
            assert.is_true(P.v.action.built.type.field.w.disabled)
            P.v:Edit("Set", "criteria", "moving&")
            assert.is_true(dlg.buttons[2].widget.disabled) -- an error in them is told, as elsewhere
            P.v:Edit("Set", "criteria", "rage.current>6")
            P.press("accept", dlg)
            settle()
            assert.are.equal("rage.current>6", list[1].criteria)
            assert.are.equal(steps, list[1].steps)
            assert.are.same({ { action = "rend", criteria = "a||b" }, { action = "overpower" } }, STEPS)
            for key in pairs(list[1]) do
                n = n - 1
            end
            assert.are.equal(name == "window" and -1 or 0, n) -- its conditions are new; nothing else came or went
        end)
    end

    it("the plus opens a new entry; cancelled there is none, accepted it is the picked one", function()
        show()
        local n = #list
        P.dlg = nil
        local dlg = press(icon("Add Entry Below"))
        assert.are.equal("Add Entry Below", dlg.o.title)
        P.press("cancel", dlg)
        assert.are.equal(n, #list)
        press(icon("Add Entry Below"))
        P.v:Edit("Set", "action", "rend")
        P.press("accept", P.dlg)
        settle()
        assert.are.equal(n + 1, #list)
        assert.are.same({ action = "rend", enabled = true }, list[2])
        assert.truthy(page():find("[Rend] / Conditions: Not set", 1, true), page())
    end)

    it("the conditions stand in a box as the others: its dark under its own line, no square behind it", function()
        local alpha = {}
        P.W.set("SetAlpha", function(o, a)
            alpha[o] = a
        end)
        show({ action = "overpower", enabled = true, criteria = "rage.current>30" })
        for _, w in ipairs(widgets(window())) do
            if w.type == "HekiliKitCode" and w.frame:IsVisible() then
                assert.is_nil(border.square(P.W, w.edges))
                assert.are.equal(1, alpha[w.fill])
                assert.are.equal("card", w.ground) -- what its text fades into
                return
            end
        end
        error("no box")
    end)

    it("a name that an accepted entry makes is known on the page at once", function()
        local function unknown()
            for _, w in ipairs(widgets(window())) do
                if w.type == "HekiliKitCode" and w.frame:IsVisible() then
                    for _, span in ipairs(w.spans) do
                        if span.kind == "unknown" then
                            return true
                        end
                    end
                    return false
                end
            end
        end
        show({ action = "overpower", enabled = true, criteria = "variable.fresh>1" })
        assert.is_true(unknown())
        list[2] = { action = "variable", enabled = true, var_name = "other", value = "2" }
        local dlg = P.ns.EntryTab.Open(PACK, "default", 2, { done = function() end })
        dlg.view:Edit("Set", "var_name", "fresh")
        P.press("accept", dlg)
        settle()
        assert.is_false(unknown())
    end)

    it("in a fight the window opens to read, and changes nothing", function()
        show({ action = "overpower", enabled = true })
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        local dlg = press(icon("Edit Entry"))
        assert.is_true(dlg.readOnly)
        assert.is_not_nil(P.button("accept", dlg).disabled)
        dlg:Close()
        dlg = pressConditions()
        assert.are.equal("Edit Conditions", dlg.o.title)
        assert.is_true(dlg.readOnly)
        assert.is_not_nil(P.button("accept", dlg).disabled)
        H.ctl.combat = false
        H.Fire("PLAYER_REGEN_ENABLED") -- it is watched on its own
        assert.is_falsy(dlg.readOnly)
        dlg:Close()
        assert.are.same({ action = "overpower", enabled = true }, list[1])
    end)

    it("the options window closing takes the window with it, unaccepted", function()
        show({ action = "overpower", enabled = true })
        local dlg = press(icon("Edit Entry"))
        P.v:Edit("Set", "caption", "Now")
        ACD:Close("Hekili")
        settle()
        assert.are_not.equal("open", dlg.status)
        assert.are.same({ action = "overpower", enabled = true }, list[1])
    end)

    local LISTS = { "Create a New Action List", "Delete this Action List" }
    it("adds and deletes no whole list any more: Edit Priority does", function()
        show({ action = "overpower", enabled = true })
        for _, desc in ipairs(LISTS) do
            assert.is_nil(icon(desc))
        end
    end)

    it("the old fields are back with the debug switch", function()
        H.Hekili.entryTabOff = true
        show({ action = "overpower", enabled = true })
        assert.are.equal("", page())
        assert.is_nil(icon("Edit Entry"))
        assert.is_not_nil(icon("If disabled, this entry will not be shown even if its criteria are met."))
        for _, desc in ipairs(LISTS) do
            assert.is_not_nil(icon(desc))
        end
    end)
end)
