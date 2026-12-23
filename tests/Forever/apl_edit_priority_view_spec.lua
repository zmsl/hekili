-- tests/Forever/apl_edit_priority_view_spec.lua (L2409 lane E3V, step 1): the real Edit Priority window on a priority as it ships
-- (helpers/priority_editor.lua): a list's rows in view alone, a pick, a drag, the lists, the text.
local priorities = require("Forever.helpers.priority_editor")
local newMouse = require("Forever.helpers.mouse").new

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

    it("opens Edit Entry on an entry and below it, and takes what it accepts; Cancel leaves everything", function()
        P.priority(ARMS)
        P.choose(17)
        local count = #lines()
        P.v.list:Fire("OnActivate", P.v.m.selected) -- a double click
        P.W.settle()
        local over = P.dlg.children[1]
        assert.are.equal("overpower", over.view.m.entry.action)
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
end)
