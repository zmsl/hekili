-- tests/Forever/apl_edit_priority_view_spec.lua (L2409 lane E3V, step 1): the real Edit Priority window on a priority as it ships
-- (helpers/priority_editor.lua): a list's rows in view alone, a pick, a drag, the lists, the text.
local priorities = require("Forever.helpers.priority_editor")
local newMouse = require("Forever.helpers.mouse").new
local L = require("Forever.helpers.layout_checks")
local golden = require("Forever.helpers.apl_golden")

local ARMS = "Arms (wowsims.com)"

describe("Edit Priority's window", function()
    local P, mouse = priorities.client({ size = { 800, 608 } }), nil
    mouse = newMouse(P.H.env, P.W)
    mouse.root = P.host

    local function lines()
        local out = {}
        for i, row in ipairs(P.v.m:Rows()) do
            out[i] = row.text
        end
        return out
    end
    local function closed(how)
        P.dlg:Close(how)
        assert.are.equal(1, #P.done)
    end

    it("draws only the rows in view, the picked one's tools with it, and changes nothing by itself", function()
        P.priority(ARMS)
        local list = P.v.list
        assert.are.equal(38, #P.v.m:Rows())
        local shown = 0
        for _, f in ipairs(list.frames) do
            shown = shown + (f:IsShown() and 1 or 0)
        end
        assert.is_true(shown > 3 and shown < 12, shown .. " rows drawn")
        local tools = list.details[P.v.m.selected]
        assert.is_true(tools.frame:IsVisible())
        for _ = 1, 9 do
            list.view:GetScript("OnMouseWheel")(list.view, -1)
        end
        P.W.settle()
        assert.is_false(tools.frame:IsVisible()) -- its row is out of view, whose frame has another now
        P.choose(17)
        assert.is_true(P.entryRow(17):IsVisible())
        assert.is_true(list.details[P.v.m.selected].frame:IsVisible())
        assert.is_false(P.v.m.changed)
        closed()
    end)

    it("drags an entry to where the line is, in its own list", function()
        P.priority(ARMS)
        P.tab("cd_racials")
        local was = lines()
        mouse.press(P.entryRow(4).grip, 8)
        local r = P.W.rect(P.entryRow(2))
        mouse.at(r.left + 60, r.top + 4)
        mouse.up()
        P.W.settle()
        assert.are.same({ was[1], was[4], was[2], was[3], was[5] }, lines())
        assert.is_true(P.v.m.changed)
        closed()
    end)

    -- a tool under the picked row, by the word its tooltip has
    local function tool(key)
        P.press(key, P.dlg)
    end
    -- the pick in the search that is open, and its Accept
    local function pick(key)
        local search = P.dlg.children[#P.dlg.children]
        local list = P.searchList(search)
        list:SetSelected(key)
        list:Fire("OnSelect", key)
        search:Press("accept")
        P.W.settle()
        P.fine()
    end
    local function drop(n, tab)
        mouse.press(P.entryRow(n).grip, 8)
        local r
        for i, key in ipairs(P.v.keys) do
            r = key == tab and P.W.rect(P.v.tabs.tabs[i].frame) or r
        end
        mouse.at(r.left + 5, r.top + 5)
        return function()
            mouse.up()
            P.W.settle()
            P.fine()
        end
    end

    it("the pencil under an entry is the old note where the client has no such picture, as on the tab", function()
        P.priority(ARMS)
        local function drawn()
            local button, first = P.E.Button, nil
            function P.E.Button(o, act)
                first = first or o
                return button(o, act)
            end
            P.v:Tools(P.v.m.selected)
            P.E.Button = button
            return first.icon or first.texture
        end
        P.choose(1)
        assert.are.equal("Pencil-Icon", drawn())
        P.pencil(false)
        assert.are.equal("Interface\\Buttons\\UI-GuildButton-PublicNote-Up", drawn())
        P.pencil(true)
        closed()
    end)

    it("moves an entry up and down, copies it and switches it off, by the tools under it", function()
        P.priority(ARMS)
        P.tab("cd_racials")
        local was = lines()
        P.choose(2)
        tool("move_up")
        assert.are.same({ was[2], was[1], was[3] }, { unpack(lines(), 1, 3) })
        tool("move_down")
        assert.are.same(was, lines())
        assert.is_false(P.v.m.changed)
        tool("duplicate_entry")
        assert.are.same({ was[1], was[2], was[2], was[3] }, { unpack(lines(), 1, 4) })
        local on = P.v.list.details[P.v.m.selected].children
        on = on[#on]
        on:SetValue(false)
        on:Fire("OnValueChanged", false)
        P.W.settle()
        assert.is_false(P.v.m:Rows()[3].enabled)
        assert.is_true(P.v.m:Rows()[2].enabled)
        closed()
    end)

    it("says why an entry that sets up a rotation window has no copy", function()
        P.priority(ARMS, {
            lists = {
                default = {
                    { action = "sequence", window_name = "burst", steps = { { action = "slam" } }, enabled = true },
                },
            },
        })
        local b = P.button("duplicate_entry", P.dlg)
        assert.is_true(b.disabled)
        assert.are.equal("Only one entry can set up the rotation window burst.", b.reason)
        closed()
    end)

    it("moves an entry to another list, picked in the search", function()
        P.priority(ARMS)
        P.tab("cd_racials")
        local first, count = lines()[1], #P.v.m.lists.default
        P.choose(1)
        tool("move_to_list")
        pick("default")
        assert.are.equal("default", P.v.m.list)
        assert.are.equal(first, lines()[count + 1])
        assert.are.equal(count + 1, #lines())
        closed()
    end)

    it(
        "drops an entry on a list's tab: it lights, and the entry goes to that list's end; its own tab takes nothing",
        function()
            P.priority(ARMS)
            P.tab("cd_racials")
            local was, count = lines(), #P.v.m.lists.default
            local up = drop(2, "default")
            assert.is_true(P.v.tabs.tabs[1].lit:IsShown())
            assert.is_false(P.v.m.changed)
            up()
            assert.are.equal("default", P.v.m.list)
            assert.are.equal(was[2], lines()[count + 1])
            P.choose(3)
            up = drop(3, "default")
            for _, tab in ipairs(P.v.tabs.tabs) do
                assert.is_false(tab.lit:IsShown())
            end
            local now = lines()
            up()
            assert.are.same(now, lines())
            P.tab("cd_racials") -- a right click while the tab is lit: nothing moved, nothing lit
            up = drop(1, "default")
            mouse.held.RightButton = true
            mouse.frame()
            mouse.held.RightButton = nil
            up()
            assert.is_false(P.v.tabs.tabs[1].lit:IsShown())
            assert.are.equal("cd_racials", P.v.m.list)
            closed()
        end
    )

    it("asks when the last entry of a called list is dropped on a tab, and calls another list instead", function()
        P.priority(ARMS)
        P.tab("sunder_armor")
        drop(1, "default")()
        assert.are.equal("sunder_armor", P.v.m.list)
        assert.is_false(P.v.m.changed)
        local prompt = P.dlg.children[1]
        local instead = prompt.body.children[2].children[2] -- the board's: the list is picked in the question itself
        assert.are.same({ "Call Instead", "cd_racials" }, { instead.resolvedLabel, instead.value })
        instead:SetValue("cd_trinkets")
        instead:Fire("OnValueChanged", "cd_trinkets")
        P.press("change_calls", prompt)
        assert.is_truthy(P.v.m.text:find("name=cd_trinkets.-name=cd_trinkets"))
        assert.is_nil(P.v.m.lists.sunder_armor)
        assert.is_nil(P.v.m.text:find("name=sunder_armor,", 1, true))
        assert.are.equal("default", P.v.m.list)
        closed()
    end)

    it("leads from an issue to its entry, in another list too", function()
        P.priority(ARMS)
        P.tab("cd_racials")
        P.choose(2)
        local id = P.v.m.selected
        P.v:Edit("Replace", id, {
            entry = { action = "slam", criteria = "rage.current>", enabled = true },
            changed = { criteria = true },
            notes = {},
        })
        P.tab("default")
        local list = P.v.issues.list
        list:Fire("OnSelect", list.rows[1].key)
        P.W.settle()
        P.fine()
        assert.are.equal("cd_racials", P.v.m.list)
        assert.are.equal(id, P.v.m.selected)
        assert.is_true(P.entryRow(2):IsVisible())
        closed()
    end)

    it(
        "leads from every kind of issue to the entry it names, whatever numbers the parts of a condition have",
        function()
            local on = { default = {}, a = {}, b = { { action = "slam", enabled = true } } }
            for i = 1, 9 do
                on.default[i] = { action = "slam", enabled = true }
            end
            local function entry(o)
                o.enabled = true
                return o
            end
            on.default[7] = entry({ action = "slam", criteria = "moving&(rage.current>30|nobody.knows)" }) -- a name, by its part's number
            on.a[1] = entry({ action = "slam", criteria = "(moving" }) -- a bracket
            on.a[2] = entry({ action = "slma" }) -- what Import has no ability for
            on.a[3] = entry({ caption = "none" }) -- no ability
            on.a[4] = entry({ action = "call_action_list", list_name = "nolist" })
            on.a[5] = entry({ action = "variable", var_name = "v", value = "rage.current>" })
            on.a[6] = entry({ action = "slam", target_if = "max:rage.current" })
            on.a[7] = entry({ action = "call_action_list", list_name = "a" })
            P.priority(ARMS, { lists = on })
            local list, seen = P.v.issues.list, {}
            for i, issue in ipairs(P.v.m.issues) do
                P.tab("precombat")
                list:Fire("OnSelect", list.rows[i].key)
                P.W.settle()
                P.fine()
                local _, name, index = P.v.m:Find(P.v.m.selected)
                assert.are.equal(issue.list .. " " .. (issue.index or 1), name .. " " .. index, issue.code)
                assert.are.equal(name, P.v.m.list)
                seen[issue.list .. " " .. (issue.index or "")] = true
            end
            for _, at in ipairs({ "default 7", "a 1", "a 2", "a 3", "a 4", "a 5", "a 6", "a ", "b " }) do
                assert.is_true(seen[at], "no issue at " .. at)
            end
            closed()
        end
    )

    it("greys the word of an entry Import has no ability for, and says so of one that has none", function()
        P.priority(ARMS, {
            lists = { default = { { action = "flask", type = "x", enabled = true }, { type = "y", enabled = true } } },
        })
        local dim = P.ns.UIKit.ColorCode("dim")
        local rows = P.v.list.rows
        assert.are.same({ dim .. "flask|r", dim .. "No ability|r" }, { rows[1].text, rows[2].text })
        assert.are.equal("Hekili does not know this and skips it.", rows[1].note)
        assert.are.same({ "warning", "warning" }, { rows[1].marker, rows[2].marker })
        assert.is_falsy(P.button("accept", P.dlg).disabled)
        closed()
    end)

    it("asks for the picked entry's values where it stood when the window opened, twice a second", function()
        local asked = {}
        P.priority(ARMS, {
            evaluate = function(texts, _, list, index)
                asked[#asked + 1] = list .. " " .. index
                local out = {}
                for _, text in ipairs(texts) do
                    out[text] = true
                end
                return out
            end,
        })
        P.tab("cd_racials")
        P.choose(2)
        tool("move_up")
        asked = {}
        P.wait(0.5)
        assert.are.same({ "cd_racials 2" }, asked)
        closed()
        asked = {}
        P.wait(2)
        assert.are.same({}, asked)
    end)

    it("says that nobody calls a new list, and adds the call", function()
        P.priority(ARMS)
        P.tab("cd_racials")
        P.v:Leave("MoveToNew", P.words.moving_last, P.v.m.selected, "opener")
        P.W.settle()
        assert.are.equal("opener", P.v.m.list)
        assert.is_true(P.v.notice.frame:IsVisible())
        P.press(P.words.add_call:format("cd_racials"), P.dlg)
        assert.are.equal("cd_racials", P.v.m.list)
        assert.are.equal("call_action_list,name=opener", lines()[1])
        assert.is_false(P.v.notice.frame:IsVisible())
        closed()
    end)

    it("asks before a list goes that others call", function()
        P.priority(ARMS)
        P.tab("sunder_armor")
        P.v:Leave("Delete", P.words.deleting_last, P.v.m.selected)
        P.W.settle()
        assert.are.equal("sunder_armor", P.v.m.list)
        P.press("delete_calls")
        assert.is_nil(P.v.m.lists.sunder_armor)
        assert.is_nil(P.v.m.text:find("name=sunder_armor,", 1, true))
        closed()
    end)

    it("removes a whole list by the tool beside the tabs, says what goes with it, and asks first", function()
        P.priority(ARMS)
        local function said()
            return P.dlg.children[1].body.children[1].fs:GetText()
        end
        local b = P.button("remove_action_list", P.dlg)
        assert.are.same({ true, P.words.root_list }, { b.disabled, b.reason }) -- default
        P.tab("precombat")
        assert.is_true(P.button("remove_action_list", P.dlg).disabled)
        P.tab("cd_trinkets")
        local was = P.v.m.text
        tool("remove_action_list")
        assert.is_truthy(
            P.plain(said()):find("^Removing this action list deletes its entries %(9%)%. Called from default ")
        )
        P.press("cancel")
        assert.are.equal(was, P.v.m.text)
        tool("remove_action_list")
        P.press("delete_calls")
        P.W.settle()
        assert.is_nil(P.v.m.lists.cd_trinkets)
        assert.is_nil(P.v.m.text:find("name=cd_trinkets", 1, true))
        assert.are.equal("default", P.v.m.list)
        P.fine()
        closed()
    end)

    it("a list nobody calls is asked about too, with one button for it", function()
        P.priority(ARMS)
        P.tab("cd_racials")
        P.v:Leave("MoveToNew", P.words.moving_last, P.v.m.selected, "opener")
        P.W.settle()
        tool("remove_action_list")
        local prompt = P.dlg.children[1]
        assert.are.equal(1, #prompt.body.children)
        assert.is_nil(P.button("delete_calls", prompt))
        P.press("remove_action_list", prompt)
        assert.is_nil(P.v.m.lists.opener)
        closed()
    end)

    it("takes the text when its box is left", function()
        P.priority(ARMS)
        P.v.views:Fire("OnValueChanged", "text")
        P.W.settle()
        P.v.code:Fire("OnFocusLost", "actions=slam\nactions+=/overpower,if=rage.current>30")
        P.W.settle()
        P.v.views:Fire("OnValueChanged", "entries")
        P.W.settle()
        assert.are.same({ "slam", "overpower,if=rage.current > 30" }, lines()) -- as Import writes it
        closed()
    end)

    -- types `text` in the box of the Text view and stays in it
    local function type_(text)
        local e = P.v.code.edit
        e:SetFocus()
        e:HighlightText()
        e:SetText("")
        P.W.type(text)
        P.W.settle()
        return e
    end

    it("lists the first 50 issues of a text of broken lines, and how many more there are", function()
        P.priority(ARMS)
        local t = os.clock()
        P.v:Type(("slam\n"):rep(300))
        P.W.settle()
        if os.getenv("TIMING") then
            print(("300 broken lines: %.2f s"):format(os.clock() - t))
        end
        local rows = P.v.issues.list.rows
        assert.are.equal(51, #rows)
        assert.are.equal("and 250 more", rows[51].text)
        assert.are.equal(300, P.v.m.errors)
        P.v.issues.list:Fire("OnSelect", rows[51].key)
        P.fine()
        -- an error behind more warnings than there is room for keeps Accept off: it is in the list, before them
        P.v:Type(("actions+=/slam,if=nobody\n"):rep(60) .. "actions+=/slam,if=moving&\n")
        P.W.settle()
        assert.are.same({ 1, 60 }, { P.v.m.errors, P.v.m.warnings })
        rows = P.v.issues.list.rows
        assert.are.equal("and 11 more", rows[51].text)
        assert.are.same({ "error", "warning", "warning" }, { rows[1].marker, rows[2].marker, rows[50].marker })
        closed()
    end)

    it("keeps a text that cannot be read, says the line and why, and has Accept off until it reads", function()
        P.priority(ARMS)
        local before = P.v.m.text
        P.v.views:Fire("OnValueChanged", "text")
        P.W.settle()
        local bad = "actions=slam\n# a comment\nactoins+=/overpower\nslam"
        type_(bad):ClearFocus()
        P.W.settle()
        local issues = P.v.issues.list.rows
        assert.are.equal(2, #issues)
        assert.are.equal(
            "Line 3: This is no entry. Begin it with actions+=/ or actions.list+=/ and an ability.",
            issues[1].text
        )
        assert.are.equal("Line 4: ", issues[2].text:sub(1, 8))
        local line = P.ns.UIKit.TextHeight("x", "GameFontHighlight", 100)
        assert.is_true(P.v.issues.list.tops[2] >= 2 * line, "the long issue is cut")
        assert.are.equal(bad, P.v.code.value)
        assert.is_false(P.v.m.accept)
        P.dlg:Press("accept")
        assert.are.equal("open", P.dlg.status)
        P.v.views:Fire("OnValueChanged", "entries") -- the text is the player's: it stays before him
        P.W.settle()
        assert.are.equal("text", P.v.view)
        assert.are.equal(bad, P.v.code.value)
        local caret
        rawset(P.v.code.edit, "SetCursorPosition", function(_, at)
            caret = at
        end)
        P.v.issues.list:Fire("OnSelect", issues[1].key)
        P.fine()
        assert.are.equal(#"actions=slam\n# a comment\n", caret)
        rawset(P.v.code.edit, "SetCursorPosition", nil)
        type_("actions=slam\nactions+=/overpower"):ClearFocus()
        P.W.settle()
        P.fine()
        assert.is_true(P.v.m.accept)
        assert.are.same({ "slam", "overpower" }, lines())
        type_(bad):ClearFocus()
        type_(P.v.m.text):ClearFocus() -- back to what it was
        P.W.settle()
        assert.is_true(P.v.m.accept)
        assert.are_not.equal(before, P.v.m.text)
        closed()
    end)

    it("takes what is typed when Accept is pressed with the caret in the box; not a text that does not read", function()
        P.priority(ARMS)
        P.v.views:Fire("OnValueChanged", "text")
        P.W.settle()
        type_("actions=slam\nslam")
        P.dlg:Press("accept")
        assert.are.equal("open", P.dlg.status)
        type_("actions=slam")
        assert.is_true(P.v.code.keys) -- the caret is still in the box
        assert.is_true(P.v.m.accept)
        P.dlg:Press("accept")
        assert.are.equal("actions=slam\nactions.precombat=wait,enabled=0\n", P.done[1].text)
    end)

    it("opens Edit Entry on an entry and below it, and takes what it accepts; Cancel leaves everything", function()
        P.priority(ARMS)
        P.choose(17)
        local count = #lines()
        P.v.list:Fire("OnActivate", P.v.m.selected) -- a double click
        P.W.settle()
        local over = P.dlg.children[1]
        assert.are.equal("overpower", over.view.m.entry.action)
        over.view:OpenConditions("criteria")
        for _, dlg in ipairs({ over, over.children[1] }) do -- each covers the one with the notice
            assert.is_true(dlg.notice.frame:IsVisible())
            assert.are.equal(P.words.built_in, dlg.notice.raw)
        end
        over.children[1]:Close()
        over.view:Edit("Set", "criteria", "rage.current>30")
        over:Press("accept")
        P.W.settle()
        P.fine()
        assert.are.equal("overpower,focus=1,if=rage.current>30", lines()[17])
        P.press("add_entry", P.dlg)
        over = P.dlg.children[1]
        over:Close()
        assert.are.equal(count, #lines())
        P.press("add_entry", P.dlg)
        over = P.dlg.children[1]
        over.view:Edit("Set", "action", "slam")
        over:Press("accept")
        P.W.settle()
        P.fine()
        assert.are.equal(count + 1, #lines())
        assert.are.equal("slam", lines()[18])
        closed()
    end)

    local function fight(on)
        P.H.ctl.combat = on
        P.H.Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
        P.wait(1)
        P.fine()
    end
    -- the picked row's tools a player could use now, by what the pointer reads
    local function usable()
        local out = {}
        for i, w in ipairs(P.v.list.details[P.v.m.selected].children) do
            if not w.disabled then
                out[#out + 1] = i
            end
        end
        return out
    end
    local function yes(texts)
        local out = {}
        for _, text in ipairs(texts) do
            out[text] = true
        end
        return out
    end

    it("the Summary has an entry's Target Condition as its own part, and the result is of both", function()
        local lists = {
            default = {
                { action = "rend", enabled = true, target_if = "target.health.pct<=20", criteria = "rage.current>=0" },
            },
        }
        local function evaluate(texts, key)
            local out = {}
            for _, text in ipairs(texts) do
                out[text] = key ~= "target_if"
            end
            return out
        end
        P.priority(ARMS, { lists = lists, evaluate = evaluate })
        assert.are.equal("Target Condition\nTarget: Health Percent is at most 20%\nYou have at least 0 Rage", P.said())
        assert.are.equal("no", P.v.summary.lines[1].block.state)
        assert.are.equal("yes", P.v.summary.lines[3].block.state)
        assert.are.equal("no", P.v.summary.result.state)
    end)

    it("in a fight only the lists can be looked at, the values are grey; after it all is as it was", function()
        P.priority(ARMS, { evaluate = yes, noticeActions = { { text = "Copy", onClick = function() end } } })
        P.ns.AplInput.Watch(P.dlg)
        P.tab("cd_racials")
        P.choose(2)
        local was, tools = lines(), usable()
        assert.are.same({ 1, 2, 3, 4, 5, 6, 7, 8 }, tools)
        assert.are.equal("yes", P.v.summary.result.state)
        tool("move_to_list")
        assert.are.equal(1, #P.dlg.children)
        fight(true)
        assert.are.equal(0, #P.dlg.children)
        assert.are.same({}, usable())
        assert.are.equal("unknown", P.v.summary.result.state)
        assert.is_true(P.button("accept", P.dlg).disabled)
        mouse.press(P.entryRow(3).grip, 8)
        mouse.at(5, 5)
        mouse.up()
        P.v.list:Fire("OnActivate", P.v.m.selected)
        P.v:Edit("Move", P.v.m.selected, "up")
        assert.are.equal(0, #P.dlg.children)
        assert.are.same(was, lines())
        P.tab("default") -- another list, to read: its tools are off too
        assert.are.equal("default", P.v.m.list)
        assert.are.same({}, usable())
        P.tab("cd_racials")
        local remove = P.button("remove_action_list", P.dlg)
        assert.is_true(remove.disabled)
        fight(false)
        assert.is_falsy(remove.disabled)
        P.choose(2)
        assert.are.same(tools, usable())
        assert.are.equal("yes", P.v.summary.result.state)
        assert.is_falsy(P.button("accept", P.dlg).disabled)
        assert.is_true(P.dlg.notice.frame:IsVisible())
        assert.is_false(P.v.m.changed)
        closed()
    end)

    it("after a fight the tools are those of the list shown by then", function()
        P.priority(ARMS)
        P.ns.AplInput.Watch(P.dlg)
        local function remove()
            local w = P.button("remove_action_list", P.dlg)
            return { w.disabled, w.reason }
        end
        local off = remove()
        assert.is_true(off[1])
        P.tab("cd_racials")
        local on = remove()
        for _, c in ipairs({ { "default", off }, { "cd_racials", on } }) do
            fight(true)
            P.tab(c[1])
            fight(false)
            assert.are.same(c[2], remove(), c[1])
        end
        closed()
    end)

    it("keeps what was typed in the text when a fight starts, one that does not read as well", function()
        P.priority(ARMS)
        P.ns.AplInput.Watch(P.dlg)
        P.v.views:Fire("OnValueChanged", "text")
        P.W.settle()
        type_("actions=slam")
        fight(true)
        assert.are.equal("actions=slam\nactions.precombat=wait,enabled=0\n", P.v.m.text)
        assert.is_true(P.v.code.disabled)
        fight(false)
        assert.is_falsy(P.v.code.disabled)
        type_("actions=slam\nslam")
        fight(true)
        fight(false)
        assert.are.equal("actions=slam\nslam", P.v.code.value)
        assert.is_false(P.v.m.accept)
        closed()
    end)

    it("a window its caller opened read-only stays so after a fight", function()
        P.priority(ARMS, { readOnly = true, notice = "Mine." })
        P.ns.AplInput.Watch(P.dlg)
        fight(true)
        fight(false)
        assert.is_true(P.dlg.readOnly)
        P.tab("cd_racials")
        assert.are.same({}, usable())
        closed()
    end)

    it(
        "Edit Entry and Edit Conditions over it follow it in and out of a fight; each Accept goes to the one below",
        function()
            P.priority(ARMS, { evaluate = yes })
            P.ns.AplInput.Watch(P.dlg)
            P.choose(17)
            P.v.list:Fire("OnActivate", P.v.m.selected)
            local entry = P.dlg.children[1]
            entry.view:Edit("Set", "caption", "typed")
            P.press_(entry.view.conditions.action.frame)
            local conditions = entry.children[1]
            assert.are.equal("yes", conditions.view.summary.result.state)
            fight(true)
            assert.are.same({ true, true, true, "unknown" }, {
                P.dlg.readOnly,
                entry.readOnly,
                conditions.readOnly,
                conditions.view.summary.result.state,
            })
            conditions:Press("accept")
            assert.are.equal("open", conditions.status)
            fight(false)
            assert.are.same({ false, false, false }, { P.dlg.readOnly, entry.readOnly, conditions.readOnly })
            conditions.view.m:SetText("rage.current>30")
            conditions.view:Draw()
            conditions:Press("accept")
            assert.is_false(P.v.m.changed)
            entry:Press("accept")
            P.W.settle()
            assert.are.equal("overpower,focus=1,caption=typed,if=rage.current>30", lines()[17])
            assert.are.equal(0, #P.done)
            P.dlg:Press("accept")
            assert.are.equal(1, #P.done)
            assert.is_true(P.done[1].changed)
        end
    )

    it(
        "says in Issues which of the player's # lines are gone, before Accept; they have no colour in the text",
        function()
            P.priority(ARMS, { comments = { lists = { default = { { text = "# a=b,if=slam" } } } } })
            local function said()
                local out = {}
                for i, row in ipairs(P.v.issues.list.rows) do
                    out[i] = P.plain(row.text)
                end
                return out
            end
            assert.are.same({}, said())
            P.v.views:Fire("OnValueChanged", "text")
            P.W.settle()
            assert.is_truthy(P.v.code.value:find("^# a=b,if=slam\nactions="))
            assert.are.equal(#"# a=b,if=slam\n" + 1, P.v.code.pack.tokenize(P.v.code.value)[1].from)
            P.v.views:Fire("OnValueChanged", "entries")
            P.v:Edit("Delete", P.v.m:Rows()[1].id)
            assert.are.same({ "The comment in default 1 is gone." }, said())
            assert.is_true(P.v.m.accept)
            closed()
        end
    )

    it("names an ability as the client does, an item once its name is there, and restart_sequence in words", function()
        local item, known = P.ns.Facade.C_Item.GetItemInfo, false
        local id
        P.ns.Facade.C_Item.GetItemInfo = function(i)
            id = i
            if known then
                return "Late Potion", nil, nil, nil, nil, nil, nil, nil, nil, 134400
            end
        end
        P.priority(ARMS, {
            lists = {
                default = {
                    { action = "rend" },
                    { action = "restart_sequence", window_name = "burst" },
                    { action = "healthstone" },
                    { action = "window", window_name = "burst" },
                },
            },
        })
        local function row(n)
            for _, fs in pairs(P.entryRow(n).cells) do
                local text = P.plain(fs:GetText() or "")
                if fs:IsVisible() and text:find("%a") and not text:find("^,") then
                    return text
                end
            end
        end
        assert.are.equal(
            P.plain(P.ns.Facade.C_Spell.GetSpellInfo(772).name),
            (row(1):gsub("^.*|t ", ""):gsub("|w", ""))
        )
        assert.are.equal("Restart Sequence: burst", row(2))
        assert.are.equal("Rotation Window: burst", row(4))
        assert.is_nil(row(3)) -- its number, until then
        known = true
        P.H.Fire("GET_ITEM_INFO_RECEIVED", id, true)
        P.W.settle()
        assert.is_truthy((row(3) or ""):find("Late Potion", 1, true))
        P.ns.Facade.C_Item.GetItemInfo = item
        closed()
    end)

    it("the text's box ends with the cards beside it", function()
        local size = { P.host:GetSize() }
        P.host:SetSize(1160, 820)
        P.priority(ARMS)
        P.v.views:Fire("OnValueChanged", "text")
        P.W.settle()
        P.fine()
        local box, cards = P.W.rect(P.v.code.box), P.W.rect(P.v.issues.card.frame)
        assert.is_true(math.abs(box.bottom - cards.bottom) <= 1, box.bottom .. " " .. cards.bottom)
        assert.is_true(P.v.code.frame:GetHeight() <= box.height + 1)
        closed()
        P.host:SetSize(size[1], size[2])
    end)

    -- the layout rules on the window as it stands; how many cut names there are
    local function rules(what)
        P.W.settle()
        local C = L.new(P.W, P.K)
        C.dialog(P.dlg)
        C.all(P.dlg.body)
        C.spacing(P.dlg.body)
        assert.are.same({}, (P.broken(C)), what)
        assert.is_true(C.n > 20)
    end
    local LONG = "a_list_with_a_long_name_"
    local STATES = {
        ["as it ships"] = function()
            P.priority(ARMS)
        end,
        ["in the middle of a long list"] = function()
            P.priority(ARMS)
            P.choose(20)
        end,
        ["ten lists, an error, one nobody calls, a sequence"] = function()
            local lists = {
                default = {
                    {
                        action = "slam",
                        criteria = "moving&" .. ("rage.current>30&"):rep(20) .. "moving",
                        enabled = true,
                    },
                    {
                        action = "sequence",
                        window_name = "b",
                        enabled = true,
                        steps = { { action = "rend" }, { action = "slam" } },
                    },
                },
            }
            for i = 1, 9 do
                lists[LONG .. i] = { { action = "rend", enabled = i % 2 == 0 } }
            end
            P.priority(ARMS, { lists = lists })
            P.v:Edit("Replace", P.v.m.selected, {
                entry = { action = "nobody", criteria = "moving&", enabled = true },
                changed = { criteria = true },
                notes = {},
            })
        end,
        ["a list nobody calls, its last entry"] = function()
            P.priority(
                ARMS,
                { lists = { default = { { action = "slam", enabled = true } }, opener = { { action = "rend" } } } }
            )
            P.tab("opener")
        end,
        ["the empty list"] = function()
            P.priority(ARMS, { lists = {} })
        end,
        ["the text"] = function()
            P.priority(ARMS)
            P.v.views:Fire("OnValueChanged", "text")
        end,
        ["a fight, with the Copy button"] = function()
            P.priority(ARMS, { noticeActions = { { text = "Copy Priority", onClick = function() end } } })
            P.dlg:SetReadOnly(true, P.words.read_only_combat)
        end,
    }
    for tag, locales in pairs({ [""] = { "enUS", "deDE" }, [" #slow"] = { "esES", "frFR", "itIT", "zhCN" } }) do
        it("the layout rules hold in " .. table.concat(locales, ", ") .. tag, function()
            local was = P
            finally(function()
                P = was
            end)
            for _, locale in ipairs(locales) do
                P = priorities.client({ size = { 800, 608 }, locale = locale })
                for _, size in ipairs({ { 800, 608 }, { 960, 700 }, { 1160, 820 } }) do
                    P.host:SetSize(size[1], size[2])
                    for state, set in pairs(STATES) do
                        set()
                        rules(("%s %d, %s"):format(locale, size[1], state))
                    end
                    P.priority(ARMS) -- the question before a whole list goes, over the window
                    P.tab("cd_trinkets")
                    P.press("remove_action_list", P.dlg)
                    local C, prompt = L.new(P.W, P.K), P.dlg.children[1]
                    C.dialog(prompt)
                    C.all(prompt.body)
                    assert.are.same({}, (P.broken(C)), locale .. " " .. size[1] .. ", the question")
                    P.dlg:Close()
                end
                P.host:SetSize(640, 500) -- narrower than the options go: beside the corner the buttons still have one line
                P.priority(ARMS)
                local C, one, two = L.new(P.W, P.K), P.dlg.buttons[1].widget, P.dlg.buttons[2].widget
                C.all(P.dlg.foot)
                assert.are.same({}, C.bad, locale .. " 640")
                one, two = P.W.rect(one.frame), P.W.rect(two.frame)
                assert.are.equal(one.top, two.top)
                assert.is_true(one.left > 0 and one.right < two.left and two.right <= P.W.rect(P.dlg.shell.corner).left)
                P.dlg:Close()
            end
        end)
    end

    it("dragged wider and back, nothing jumps: with the panes one under the other, and side by side", function()
        STATES["in the middle of a long list"]()
        for _, range in ipairs({ { 800, 1120, 9, 1 }, { 1160, 1280, 4, 0 } }) do -- the lists' tabs fit one row once
            local bad, widths, reflows, returns = L.sweep(P.W, P.K, 40, function(width)
                P.host:SetSize(width, 700)
                P.W.settle()
                P.wait(0.1) -- a dialog draws at most ten times a second while its window is dragged
                return P.dlg.body
            end, function(C, root)
                C.all(root)
                C.spacing(root)
                C.bad[#C.bad + 1] = P.broken(C)[1]
            end, range[1], range[2])
            assert.are.same({}, bad)
            assert.are.same({}, returns)
            assert.are.same({ range[3], range[4] }, { widths, reflows })
        end
        P.host:SetSize(800, 608)
    end)

    it("the longest priority we ship opens and is edited fast (TIMING=1 prints it)", function()
        -- a plain client, as in Edit Entry's case, and the window as the Source tab opens it
        local PACK = "Survival (wowsims.com)"
        local H = golden.boot("HUNTER")
        H.FontMetrics(7, 14)
        H.env.PixelUtil.GetPixelToUIUnitFactor = function()
            return 1
        end
        local host = H.env.CreateFrame("Frame", nil, H.env.UIParent)
        host.IsVisible = function()
            return true
        end
        host.GetSize = function()
            return 1160, 820
        end
        H.env.LibStub("AceConfigDialog-3.0").OpenFrames.Hekili = { frame = host }
        local function ms(what, most, n, fn)
            collectgarbage()
            collectgarbage("stop")
            local kb, t = collectgarbage("count"), os.clock()
            for i = 1, n do
                fn(i)
            end
            t, kb = (os.clock() - t) * 1000 / n, (collectgarbage("count") - kb) / n
            collectgarbage("restart")
            if os.getenv("TIMING") then
                print(("%s: %.1f ms, %.0f KB"):format(what, t, kb))
            end
            assert.is_true(t < most, what .. " took " .. t)
        end
        H.Hekili.Engine.Output.status.packName = PACK -- the values now are the running priority's
        local v
        local function open()
            v = H.ns.PriorityTab.Open(PACK, {}).view
        end
        ms("open", 200, 1, open)
        ms("cancel", 100, 1, function()
            v.dlg:Close()
        end)
        ms("open again", 200, 1, open)
        local rows = v.m:Rows()
        assert.is_true(#rows > 60)
        ms("pick", 40, 20, function(i)
            v.list:SetSelected(rows[i * 3].id)
            v.list:Fire("OnSelect", rows[i * 3].id)
        end)
        ms("edit", 40, 20, function(i)
            v:Edit("SetEnabled", v.m.selected, i % 2 == 0)
        end)
        for _, row in ipairs(rows) do -- one with conditions
            if row.enabled and #(row.entry.criteria or "") > 60 then
                v.m:Select(row.id)
                break
            end
        end
        v:Draw(true)
        assert.is_true(#(v.m:Find(v.m.selected).entry.criteria or "") > 60)
        ms("values asked, none moved", 20, 20, function()
            v.m:Conditions():Evaluate()
        end)
        ms("values moved", 20, 20, function()
            v.m:Conditions():Evaluate()
            v:Draw(true)
        end)
        ms("text view", 200, 1, function()
            v.views:Fire("OnValueChanged", "text")
        end)
        local text = v.m.text
        ms("a letter typed", 100, 10, function(i)
            v.code.edit:SetText((text .. ("x"):rep(i)):gsub("|", "||") .. "")
            v.code.edit:GetScript("OnTextChanged")(v.code.edit, true)
        end)
        assert.are.equal(text .. ("x"):rep(10), v.code.value)
        ms("the whole text coloured", 200, 1, function() -- what the box does a moment after the last letter
            v.code:SetText(text)
        end)
        ms("the text read", 200, 1, function()
            v:Edit("SetText", text .. "actions+=/wait,sec=1\n")
        end)
        assert.is_nil(v.m.typed)
        assert.are.equal(#rows + 1, #v.m:Rows())
        assert.are.same({}, H.errors)
    end)

    it("the gallery's card: every button opens the window, and says what came back", function()
        local G = priorities.client({ size = { 800, 608 }, gallery = true })
        local Open, last = G.E.EditPriority.Open, nil
        G.E.EditPriority.Open = function(input)
            last = Open(input)
            return last
        end
        local card
        for _, c in ipairs(G.G.page.children) do
            card = c.title and c.title:GetText() == "Edit Priority" and c or card
        end
        local seen = {}
        for i, b in ipairs(card.children[1].children) do
            last = nil
            b:Fire("OnClick")
            G.W.settle()
            G.wait(1)
            assert.are.equal("open", last and last.status, b.raw)
            seen[i] = { #last.view.m:Rows(), last.view.m.warnings }
            last:Press(i == 1 and "accept" or "cancel")
            G.W.settle()
            G.fine()
            local said = card.children[2].fs:GetText()
            assert.truthy(said:find(i == 1 and "Accepted: " or "Cancelled: cancel", 1, true), b.raw .. ": " .. said)
        end
        assert.are.same({ { 3, 0 }, { 1, 1 }, { 2, 2 }, { 200, 0 }, { 1, 0 }, { 1, 0 } }, seen)
        G.E.EditPriority.Open = Open
    end)
end)
