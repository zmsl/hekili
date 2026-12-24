-- tests/Forever/apl_editor_scroll_spec.lua (lane EDITORS-FRAME): what scrolls in the three editors. The owner, 2026-12-24: the list in Edit
-- Entry's Display card had a scroll bar of its own and took the wheel from the page. At most UI scales a height that is a sum of rows
-- differs from the same height snapped in its last digits, and that is nothing to scroll.
local priorities = require("Forever.helpers.priority_editor")
local mouse = require("Forever.helpers.mouse")

local CHECKS =
    "buff.battle_shout.up&(rage.current>30|!cooldown.mortal_strike.ready|(moving&target.time_to_die<10))&!target.dead"

local function walk(w, visit)
    visit(w)
    for _, c in ipairs(w.children or {}) do
        walk(c, visit)
    end
end

--- Faults in the lists, cards and code boxes of `dlg`: a bar or the wheel for less than a pixel, a list without a height of its own that is
--- cut. `seen`: how many lists without one were looked at.
local function scrolls(P, dlg, px, state, bad, seen)
    P.W.settle()
    walk(dlg.body, function(w)
        if not w.frame:IsVisible() then
            return
        end
        local over, bar, view
        if w.type == "HekiliKitList" then
            over, bar, view = w.total - P.W.rect(w.view).height, w.bar:IsShown(), w.view
            if not w.fixed then
                seen = seen + 1
                if bar or over > 1e-6 or w.scrollMax ~= 0 then
                    bad[#bad + 1] = ("%s: a list of %d rows has a bar, cut by %g"):format(state, w.count, over)
                end
            end
        elseif w.type == "HekiliKitCard" and w.maxLines and not w.collapsed then
            over, bar, view = w.bodyH - w.bodyShown, w.barred and w.slider:IsShown(), w.view
        elseif w.type == "HekiliKitCode" then
            over, view = w.edit:GetHeight() - w.scroll:GetHeight(), w.scroll
        end
        if view and over < px - 1e-3 and (bar or rawget(view, "__wheel")) then
            bad[#bad + 1] = ("%s: %s scrolls by %g"):format(state, w.type, over)
        end
    end)
    return seen
end

describe("the editors scroll what is cut, and nothing else", function()
    for _, height in ipairs({ 1080, 1440, 2160 }) do
        for _, scale in ipairs({ 0.53, 0.64, 0.71, 0.9, 1 }) do
            it(("at UI scale %.2f on %d lines"):format(scale, height), function()
                local px = 768 / height / scale
                local P = priorities.client({ size = { 1040, 770 }, px = px })
                local bad, seen = {}, 0
                local function look(dlg, state)
                    seen = scrolls(P, dlg, px, state, bad, seen)
                end
                P.priority("Arms (wowsims.com)")
                look(P.dlg, "Edit Priority")
                P.v:OpenEntry(P.v.m:Rows()[1].id)
                local dlg = P.dlg.children[1]
                local display = dlg.view.display.card
                look(dlg, "Edit Entry")
                display:SetCollapsed(true)
                look(dlg, "folded")
                display:SetCollapsed(false)
                look(dlg, "open again")
                dlg.view:Edit("Set", "caption", "|T132155:0|t1234567890123456789012") -- an issue's line in the list
                assert.is_true(display.issue)
                for _, size in ipairs({ { 800, 608 }, { 903, 641 }, { 1250, 700 } }) do
                    P.host:SetSize(size[1], size[2])
                    P.wait(0.2)
                    look(dlg, "with an issue at " .. size[1])
                end
                dlg:Close()
                look(P.dlg, "Edit Priority at 1250")
                P.open(CHECKS)
                look(P.dlg, "Edit Conditions")
                P.view("text")
                look(P.dlg, "its text")
                assert.is_true(seen >= 10, seen)
                assert.are.same({}, bad)
            end)
        end
    end

    it("the wheel turns the page over every part that has nothing to scroll itself", function()
        local P = priorities.client({ size = { 800, 608 }, px = 768 / 1440 / 0.71 })
        local bad = {}
        local function turn(dlg, state, page)
            P.W.settle()
            local asked, own = mouse.turned(P.W, dlg.frame), {}
            walk(dlg.body, function(w) -- a list, a card or a text that is cut turns itself
                local view, over = w.view or type(w.scroll) == "table" and w.scroll, w.scrollMax or w.cut or 0
                if view and over >= 1 then
                    own[view] = true
                    own[w.bar or view] = true
                end
            end)
            for _, o in ipairs(asked) do
                if not own[o.wheel or 0] and o.wheel ~= page and not (o.wheel == dlg.overlay and dlg.page == page) then
                    bad[#bad + 1] = state .. ": " .. o.what
                end
            end
            assert.is_true(#asked > 20, #asked)
        end
        P.priority("Arms (wowsims.com)")
        P.choose(3)
        turn(P.dlg, "Edit Priority", P.v.list.view)
        P.v.views:Fire("OnValueChanged", "text")
        P.v.views:Fire("OnValueChanged", "entries")
        P.v.tabs.tabs[2].frame:GetScript("OnClick")(P.v.tabs.tabs[2].frame)
        P.W.settle()
        turn(P.dlg, "another list", P.v.list.view)
        P.v.tabs.tabs[1].frame:GetScript("OnClick")(P.v.tabs.tabs[1].frame)
        P.W.settle()
        P.v:OpenEntry(P.v.m:Rows()[3].id)
        local dlg = P.dlg.children[1]
        local form = dlg.view.form
        turn(dlg, "Edit Entry", form.view)
        local function wheel(by)
            dlg.overlay:GetScript("OnMouseWheel")(dlg.overlay, by)
        end
        wheel(-1) -- over the Summary
        assert.is_true(form.scroll > 0)
        form:ScrollLines(1000)
        turn(dlg, "Edit Entry's end", form.view)
        wheel(1)
        assert.is_true(form.scroll < form.scrollMax)
        dlg:Close()
        P.open(CHECKS)
        turn(P.dlg, "Edit Conditions", P.v.list.view)
        assert.are.same({}, bad)
    end)
end)
