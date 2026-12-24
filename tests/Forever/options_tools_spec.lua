-- tests/Forever/options_tools_spec.lua (1.3.0 lane TAB-ICONS, owner 12-24): the icon-only buttons of the options pages are the kit's one
-- boxed icon button, as the tools under a row in Edit Priority; and the question before one of them deletes something.
local priorities = require("Forever.helpers.priority_editor")
local input = require("vendor.wowui-harness.input")

local PACK = "Arms (wowsims.com)"

local function widgets(w, out)
    out = out or {}
    out[#out + 1] = w
    for _, c in ipairs(w.children or {}) do
        widgets(c, out)
    end
    return out
end

describe("the icon buttons of the options pages", function()
    local P, H, ACD, L, p, tips
    local function settle()
        P.wait(0.1)
        local update = ACD.frame:GetScript("OnUpdate") -- a NotifyChange draws the window again one frame later
        if update then
            update(ACD.frame, 0)
        end
        P.W.settle()
        P.fine()
    end
    local function window()
        return ACD.OpenFrames.Hekili
    end
    -- the option `key` of the page, as it stands there now
    local function on(key)
        for _, w in ipairs(widgets(window())) do
            local path = w.userdata and w.userdata.path
            if path and path[#path] == key and w.frame:IsVisible() then
                return w
            end
        end
    end
    local function click(key)
        input.Click(assert(on(key), key).tool.frame)
        settle()
    end
    local function tab(key)
        H.Hekili:SelectPack(PACK)
        settle()
        for _, w in ipairs(widgets(window())) do
            if w.type == "TabGroup" then
                w:SelectTab(key)
                break
            end
        end
        settle()
    end
    before_each(function()
        P = priorities.client({ size = { 800, 608 }, picture = true, locale = "enUS" })
        H = P.H
        L = H.ns.L
        P.W.set("GetTextWidth", function(f) -- AceGUI's own tabs ask; the harness knows no button's text
            return f.GetText and #(f:GetText() or "") * 7 or 0
        end)
        -- a newer copy of the library than ours, as another addon may bring one: it makes the question's frame again
        local stub, name = H.env.LibStub, "AceConfigDialog-3.0"
        stub.minors[name] = 80
        setfenv(assert(loadfile("src/Hekili/Libs/AceConfig-3.0/" .. name .. "/" .. name .. ".lua")), H.env)()
        stub.minors[name] = 1093
        ACD = stub(name)
        p = H.Hekili.DB.profile.packs[PACK]
        H.Hekili.Engine.Output.status.specID = p.spec
        H.Hekili:EmbedPackOptions()
        ACD:SetDefaultSize("Hekili", 800, 608)
        H.Hekili:WrapOptionsDialog() -- as the game's open does
        ACD:Open("Hekili")
        tips = {}
        P.K.ShowTip = function(_, entry, reason)
            entry = type(entry) == "function" and entry() or entry
            tips[#tips + 1] = { type(entry) == "table" and entry.title or entry, reason }
        end
    end)
    after_each(function()
        ACD:Close("Hekili")
    end)

    -- how a boxed button looks: its size, its sign and that one's size, its box, how it is under the pointer and off
    local function look(w)
        local r, s = P.W.rect(w.frame), P.W.rect(w.tex)
        w:SetDisabled(true)
        local off = { w.tex:GetAlpha(), w.tex:IsDesaturated() }
        w:SetDisabled(false)
        return {
            sign = w.atlas,
            box = { r.right - r.left, r.bottom - r.top, w.boxed, w.bg:IsShown(), #w.edges },
            size = { s.right - s.left, s.bottom - s.top },
            hover = { w.hl:GetAllPoints() },
            off = off,
        }
    end

    it("every one of them, on whatever page, is that control, with a sign of the theme and a tooltip", function()
        local n, seen = 0, {}
        local function walk(t, path)
            if type(t) ~= "table" or seen[t] then
                return
            end
            seen[t] = true
            for key, o in pairs(t) do
                if type(o) == "table" then
                    local at = path .. "." .. tostring(key)
                    if rawget(o, "type") == "execute" and o.image then
                        n = n + 1
                        assert.are.equal("HekiliKitTool", o.dialogControl, at)
                        assert.is_table(P.K.Theme.signs[o.image], at)
                        assert.is_true(type(o.desc) == "string" and o.desc ~= "", at)
                    end
                    walk(rawget(o, "args"), at)
                    walk(rawget(o, "plugins"), at)
                    if rawget(o, "type") == nil then
                        walk(o, at)
                    end
                end
            end
        end
        walk(H.Hekili.Options.args, "")
        assert.is_true(n > 10, n)
    end)

    it("the Action Lists tab's look as Edit Priority's tools: box, gap, sign, off", function()
        tab("lists")
        local mine, boxes = {}, {}
        for i, key in ipairs({ "moveUpBtn", "moveDownBtn", "newActionBtn", "delActionBtn", "editEntryBtn" }) do
            local w = assert(on(key), key)
            assert.are.equal("HekiliKitTool", w.type)
            boxes[i] = P.W.rect(w.tool.frame)
            mine[w.tool.atlas] = look(w.tool)
        end
        local function gap(a, b)
            assert.are.equal(a.top, b.top)
            return math.floor((b.left - a.right) * 100 + 0.5) / 100
        end
        P.dlg = H.ns.PriorityTab.Open(PACK, {})
        P.v = P.dlg.view
        P.choose(2)
        local theirs, last = {}, nil
        for _, w in ipairs(widgets(P.dlg.body)) do
            if w.type == "HekiliKitIcon" and w.boxed and not w.label and w.atlas and mine[w.atlas] then
                theirs[w.atlas] = theirs[w.atlas] or look(w)
                if w.atlas == "editmode-up-arrow" then
                    last = P.W.rect(w.frame)
                elseif w.atlas == "editmode-down-arrow" then
                    local g = gap(last, P.W.rect(w.frame))
                    for i = 2, #boxes do
                        assert.are.equal(g, gap(boxes[i - 1], boxes[i]))
                    end
                    last = nil
                end
            end
        end
        for _, sign in ipairs({ "editmode-up-arrow", "editmode-down-arrow", "common-icon-redx" }) do
            assert.are.same(assert(theirs[sign], sign), assert(mine[sign], sign))
        end
        assert.are.same(mine["Pencil-Icon"].box, mine["editmode-up-arrow"].box)
        P.dlg:Close()
    end)

    it("the row stands centred beside the box of the Entry drop-down", function()
        tab("lists")
        local entry = P.W.rect(on("actionID").button_cover)
        local r = P.W.rect(on("moveUpBtn").tool.frame)
        assert.is_true(math.abs((entry.top + entry.bottom) / 2 - (r.top + r.bottom) / 2) <= 1)
    end)

    it("each says its name, and off why", function()
        local function hover(key)
            local w = assert(on(key), key).tool
            w.frame:GetScript("OnEnter")(w.frame)
            return tips[#tips]
        end
        tab("lists")
        assert.are.same({ L["Move Up"], L["It is the first in its group."] }, hover("moveUpBtn"))
        assert.are.same({ L["Move Down"] }, hover("moveDownBtn"))
        assert.are.same({ L["Add Entry Below"] }, hover("newActionBtn"))
        assert.are.same({ L["Delete Entry"] }, hover("delActionBtn"))
        assert.are.same({ L["Edit Entry"] }, hover("editEntryBtn"))
        assert.is_nil(on("newListBtn")) -- Edit Priority makes and removes a list; the old buttons wait behind the switch
        H.Hekili.entryTabOff = true
        tab("lists")
        assert.are.same({ L["Create a New Action List"] }, hover("newListBtn"))
        assert.are.same(
            { L["Delete this Action List"], L["The action lists default and precombat cannot be removed."] },
            hover("delListBtn")
        )
        H.Hekili.entryTabOff = nil
        p.lists.default = { p.lists.default[1] }
        tab("lists")
        assert.are.same({ L["Delete Entry"], L["An action list needs at least one entry."] }, hover("delActionBtn"))
        assert.are.same({ L["Move Down"], L["It is the last in its group."] }, hover("moveDownBtn"))
        tab("pack")
        assert.are.same({ L["Copy Priority"] }, hover("copyPack"))
        assert.are.same({ L["Reload Priority"] }, hover("reloadPack"))
    end)

    describe("the question before the X deletes an entry", function()
        -- the question as it stands over the window: its text, its buttons
        local dlg
        local function question()
            assert.is_false(ACD.popup:IsShown(), "AceConfigDialog's own popup")
            assert.is_true(dlg and dlg.status == "open", "a question")
            local out = {}
            for _, w in ipairs(widgets(dlg.head)) do
                out.title = out.title or w.type == "HekiliKitText" and w.fs:GetText() or nil
            end
            for _, w in ipairs(widgets(dlg.body)) do
                out.text = out.text or w.type == "HekiliKitText" and w.fs:GetText() or nil
            end
            for _, b in ipairs(dlg.buttons) do
                out[b.widget.button.text:GetText()] = b
            end
            return out
        end
        local function press(word)
            local b = assert(question()[word], word)
            assert.is_falsy(b.disabled)
            input.Click(b.widget.button.frame or b.widget.frame)
            settle()
        end
        local function gone()
            assert.is_false(ACD.popup:IsShown(), "AceConfigDialog's own popup")
            assert.is_true(not dlg or dlg.status ~= "open")
        end
        local function actions(list)
            local out = {}
            for i, entry in ipairs(rawget(p.lists, list or "default") or {}) do
                out[i] = entry.action
            end
            return table.concat(out, " ")
        end
        local function given(text)
            p.profile = text
            H.ns.PriorityTab.Import(p)
            H.Hekili:LoadScripts()
            tab("lists")
            on("actionID"):Fire("OnValueChanged", "0001")
            settle()
        end
        local THREE = "# one\nactions=rend\n# two\nactions+=/overpower\nactions+=/slam"
        local said
        before_each(function()
            local open = P.K.Prompt.Open
            dlg, said = nil, {}
            P.K.Prompt.Open = function(o)
                dlg = open(o)
                return dlg
            end
            H.Hekili.Print = function(_, s)
                said[#said + 1] = s
            end
            given(THREE)
        end)

        it("stands in the middle of the window and covers it; Cancel keeps the entry, Delete deletes it", function()
            click("delActionBtn")
            local q = question()
            assert.are.equal("Delete Entry", q.title)
            assert.are.equal("Delete this entry?\n\nIts comment in the Source text will be deleted too: one", q.text)
            local w, f = P.W.rect(window().frame), P.W.rect(dlg.frame)
            assert.is_true(math.abs((w.left + w.right) - (f.left + f.right)) < 2)
            assert.are.same(w, P.W.rect(dlg.overlay))
            assert.is_true(dlg.overlay:IsMouseEnabled())
            press("Cancel")
            gone()
            assert.are.equal("rend overpower slam", actions())
            assert.are.equal(THREE, p.profile)
            click("delActionBtn")
            press("Delete")
            gone()
            assert.are.equal("overpower slam", actions())
            assert.are.equal("# two\nactions=overpower\nactions+=/slam", p.profile)
            assert.is_nil(H.ns.PriorityTab.State(PACK))
            assert.are.equal("0001", on("actionID").value) -- the next one is picked, and the page shows it
            on("actionID"):Fire("OnValueChanged", "0002")
            settle()
            click("delActionBtn")
            press("Delete")
            assert.are.equal("overpower", actions())
            assert.are.equal("0001", on("actionID").value) -- it was the last one
            assert.are.same({}, said)
        end)

        it("is plain while text and lists do not say the same", function()
            p.lists.default[2].criteria = "moving"
            click("delActionBtn")
            assert.are.equal("Delete this entry?", question().text)
            press("Cancel")
        end)

        it("Escape and the corner button cancel", function()
            click("delActionBtn")
            question()
            P.W.key("ESCAPE")
            settle()
            gone()
            assert.is_not_nil(window()) -- the options stay
            click("delActionBtn")
            question()
            input.Click(dlg.shell.x)
            settle()
            gone()
            assert.are.equal("rend overpower slam", actions())
        end)

        it("deletes the entry it asked about when another one is picked meanwhile; that pick stays", function()
            click("delActionBtn")
            on("actionID"):Fire("OnValueChanged", "0002")
            settle()
            press("Delete")
            assert.are.equal("overpower slam", actions())
            assert.are.equal("0001", on("actionID").value) -- Overpower, now the first
        end)

        it("deletes the entry it asked about wherever it went, also by an import", function()
            click("delActionBtn")
            on("moveDownBtn").userdata.option.func()
            assert.are.equal("overpower rend slam", actions())
            press("Delete")
            assert.are.equal("overpower slam", actions())
            assert.are.equal("# two\nactions=overpower\nactions+=/slam", p.profile)
            given(THREE)
            click("delActionBtn")
            p.profile = "actions=execute\n# two\nactions+=/overpower\n# one\nactions+=/rend"
            H.ns.PriorityTab.Import(p)
            press("Delete")
            assert.are.equal("execute overpower", actions())
        end)

        it("deletes nothing when the entry is gone or is the list's last one by then", function()
            click("delActionBtn")
            table.remove(p.lists.default, 1)
            press("Delete")
            assert.are.equal("overpower slam", actions())
            assert.are.same({ L["This entry is no longer in the priority. Nothing was changed."] }, said)
            given(THREE)
            click("delActionBtn")
            p.lists.default[2], p.lists.default[3] = nil, nil
            press("Delete")
            assert.are.equal("rend", actions())
            assert.are.equal(L["An action list needs at least one entry."], said[2])
        end)

        it("goes with the options window, with nothing deleted", function()
            click("delActionBtn")
            question()
            ACD:Close("Hekili")
            settle()
            gone()
            assert.are.equal("rend overpower slam", actions())
        end)

        it("goes when another profile comes, with nothing deleted in either", function()
            local DB = H.Hekili.DB
            for _, change in ipairs({ "SetProfile", "ResetProfile" }) do
                H.Hekili:SelectPack(PACK)
                tab("lists")
                click("delActionBtn")
                question()
                DB[change](DB, change == "SetProfile" and "Other" or nil)
                settle()
                gone()
                assert.are.equal("rend overpower slam", actions(), change)
                p = rawget(DB.profile.packs, PACK) or p
                if change == "SetProfile" then
                    p.lists.default = { { action = "rend" }, { action = "overpower" }, { action = "slam" } }
                end
            end
            -- the same name in another profile is another priority, also without the word of a change
            DB:SetProfile("Default")
            p = rawget(DB.profile.packs, PACK)
            given(THREE)
            click("delActionBtn")
            local other = { spec = p.spec, profile = p.profile, lists = { default = { p.lists.default[1], {} } } }
            rawset(DB.profile.packs, PACK, other)
            press("Delete")
            assert.are.equal("rend overpower slam", actions())
            assert.are.equal(2, #other.lists.default)
        end)

        it("goes when a fight begins; in a fight it can only be read", function()
            click("delActionBtn")
            question()
            H.ctl.combat = true
            H.Fire("PLAYER_REGEN_DISABLED")
            settle()
            gone()
            click("delActionBtn")
            assert.is_not_nil(question().Delete.disabled or dlg.readOnly or nil)
            input.Click(question().Delete.widget.button.frame or question().Delete.widget.frame)
            settle()
            assert.are.equal("rend overpower slam", actions())
            H.ctl.combat = false
            H.Fire("PLAYER_REGEN_ENABLED")
            press("Delete")
            assert.are.equal("overpower slam", actions())
        end)

        it("goes when another specialization comes", function()
            click("delActionBtn")
            question()
            H.Hekili:SetSpecChoice("fury")
            H.Hekili:SpecializationChanged()
            settle()
            gone()
            assert.are.equal("rend overpower slam", actions())
        end)

        it("without a question that can be read nothing is deleted", function()
            local ask = H.ns.PriorityTab.DeleteQuestion
            for _, f in ipairs({
                function()
                    error("no text")
                end,
                function() end,
            }) do
                H.ns.PriorityTab.DeleteQuestion = f
                pcall(click, "delActionBtn") -- the error is told
                H.errors[1] = nil
                gone()
                assert.are.equal("rend overpower slam", actions())
            end
            H.ns.PriorityTab.DeleteQuestion = ask
            -- the window has a dialog over it already
            local first = P.K.Dialog.Open({ title = "x", parent = window() })
            click("delActionBtn")
            gone()
            assert.are.equal("rend overpower slam", actions())
            first:Close()
        end)

        it("a whole list, where its old button shows: the same", function()
            H.Hekili.entryTabOff = true
            given("# first\nactions=call_action_list,name=b\n# one\nactions.b=rend\nactions.c=slam")
            local function pick(name)
                on("listName"):Fire("OnValueChanged", name)
                settle()
            end
            pick("b")
            click("delListBtn")
            local q = question()
            assert.are.equal("Delete this Action List", q.title)
            assert.are.equal(
                "Delete this action list?\n\nIts comment in the Source text will be deleted too: one",
                q.text
            )
            press("Cancel")
            assert.are.equal("rend", actions("b"))
            click("delListBtn")
            pick("c")
            press("Delete")
            assert.are.equal("", actions("b"))
            assert.are.equal("slam", actions("c"))
            assert.are.equal("c", on("listName").value)
            assert.are.equal("# first\nactions=call_action_list,name=b\nactions.c=slam", p.profile)
            click("delListBtn")
            p.lists.c = { { action = "rend" } }
            press("Delete")
            assert.are.equal("rend", actions("c")) -- another list by that name
            click("delListBtn")
            press("Delete")
            assert.are.equal("", actions("c"))
            assert.are.equal("default", on("listName").value)
            H.Hekili.entryTabOff = nil
        end)
    end)
end)
