-- tests/Forever/ui_clicks_spec.lua (lane EDITORS-OWNER1): what lies over a control takes its click. The other specs press a frame
-- directly; here every control the player can use must be what a click on its own middle hits, by the client's rules for levels
-- (helpers/mouse.lua): the three editors, the Action Lists tab's page and the gallery, their cards open, folded and open again.
local mouse = require("Forever.helpers.mouse")
local gallery = require("Forever.helpers.layout_gallery")
local entries = require("Forever.helpers.entry_editor")
local priorities = require("Forever.helpers.priority_editor")

local ENTRY = {
    action = "rend",
    criteria = "rage.current>=10&!moving&(target.time_to_die>6|debuff.rend.down)",
    chain = "moving",
    cycle_targets = 1,
}

local function cards(w, out)
    for _, c in ipairs(w.children or {}) do
        if c.type == "HekiliKitCard" and c.collapsible then
            out[#out + 1] = c
        end
        cards(c, out)
    end
    return out
end

--- No control under `root` whose click goes elsewhere; `body`: the widget whose cards the player folds; `turn`: scrolls it on, and tells
--- whether there was more; `few`: more than so many controls (10).
local function sweep(W, root, body, turn, few)
    local bad, asked, seen = {}, 0, {}
    local function look(state)
        repeat
            W.settle()
            local n, missed = mouse.missed(W, root)
            asked = asked + n
            for _, line in ipairs(missed) do
                if not seen[line] then
                    seen[line] = true
                    bad[#bad + 1] = state .. ": " .. line
                end
            end
        until not (turn and turn())
    end
    look("as it opens")
    for _, state in ipairs({ "folded", "open again" }) do
        for _, card in ipairs(body and cards(body, {}) or {}) do
            card:SetCollapsed(state == "folded")
        end
        if turn then
            turn(true)
        end
        look(state)
    end
    assert.is_true(asked > (few or 10), "hardly a control was asked")
    assert.are.same({}, bad)
end

describe("a click on a control's middle hits it", function()
    local function form(P) -- the wheel over Edit Entry's form
        return function(top)
            local f = P.v.form
            local was = f.scroll
            f:ScrollLines(top and -1000 or 8)
            return not top and f.scroll > was
        end
    end

    for _, size in ipairs({ { 640, 500 }, { 800, 608 }, { 1250, 700 } }) do
        local wide = " at " .. size[1]

        it("in Edit Entry" .. wide, function()
            local P = entries.client({ size = size })
            P.entry(ENTRY)
            sweep(P.W, P.dlg.frame, P.dlg.body, form(P))
        end)

        it("in Edit Conditions" .. wide, function()
            local P = entries.client({ size = size })
            P.open(ENTRY.criteria)
            sweep(P.W, P.dlg.frame, P.dlg.body)
            P.view("text")
            sweep(P.W, P.dlg.frame, P.dlg.body)
        end)

        it("in Edit Priority" .. wide, function()
            local P = priorities.client({ size = size })
            P.priority("Arms (wowsims.com)")
            P.choose(3)
            sweep(P.W, P.dlg.frame, P.dlg.body)
            local wheel = P.v.list.view
            for _ = 1, 40 do -- its longest list, turned to the end
                wheel:GetScript("OnMouseWheel")(wheel, -1)
                sweep(P.W, P.dlg.frame)
            end
            assert.is_true(P.v.list.scroll > 0)
            P.v.views:Fire("OnValueChanged", "text")
            sweep(P.W, P.dlg.frame, P.dlg.body)
        end)

        it("in the dialogs over it" .. wide, function()
            local P = priorities.client({ size = size })
            P.priority("Arms (wowsims.com)")
            P.choose(3)
            local id = P.v.m.selected
            local function over(few)
                P.W.settle()
                local dlg = P.dlg.children[1]
                sweep(P.W, dlg.frame, dlg.body, nil, few)
                dlg:Close()
            end
            P.v:PickList(id) -- a search
            over()
            P.v:NameList(id) -- a question with a box
            P.W.settle()
            local ask, r = P.dlg.children[1], P.W.rect(P.host) -- it covers the dialog; outside of that the window is itself
            assert.are.equal(ask.overlay, (mouse.hit(P.W, r.right - 14, r.bottom - 14)))
            assert.are.equal(P.window.sizer_se, (mouse.hit(P.W, r.right - 3, r.bottom - 3)))
            over(3)
            P.v:OpenEntry(id)
            over()
        end)
    end

    it("a cover with OnEnter alone is seen: that takes the click too", function()
        local P = entries.client({ size = { 800, 608 } })
        P.entry(ENTRY)
        local n, before = mouse.missed(P.W, P.dlg.frame)
        assert.are.same({}, before)
        local box = P.v.form
        local cover = P.H.env.CreateFrame("Frame", nil, P.dlg.frame)
        cover:SetAllPoints(box.frame)
        cover:SetFrameLevel(5000)
        P.W.settle()
        assert.are.same({}, select(2, mouse.missed(P.W, P.dlg.frame)))
        cover:SetScript("OnEnter", function() end)
        assert.is_true(n > 10 and #select(2, mouse.missed(P.W, P.dlg.frame)) > 5)
        cover:EnableMouse(false)
        assert.are.same({}, select(2, mouse.missed(P.W, P.dlg.frame)))
    end)

    for _, width in ipairs({ 640, 800, 1250 }) do
        it("in the gallery at " .. width, function()
            local G = gallery.open({ width = width })
            sweep(G.W, G.page.frame, G.page)
        end)
    end

    -- the owner, 2026-12-23: the Caption box took no click, an hour later it did. A state would show here: whatever was done before,
    -- each control is hit, and each box that is on has its mouse and lies over its own field.
    local function boxes(w, visit)
        for _, c in ipairs(w.children or {}) do
            if c.edit and c.frame:IsVisible() then
                visit(c)
            end
            boxes(c, visit)
        end
    end
    for seed = 1, 2 do
        it("after any clicks before it, #" .. seed, function()
            local state = seed * 7919
            local function any(n) -- 1..n; the same on LuaJIT and PUC
                state = (state * 1103 + 12345) % 1000003
                return state % n + 1
            end
            local P = entries.client({ size = ({ { 640, 500 }, { 800, 608 }, { 1250, 700 } })[seed % 3 + 1] })
            local parts = { ENTRY, { action = "rend" }, { action = "rend", caption = "a", icon_if = "nope.nope" } }
            local done = {}
            local ACTS = {
                fold = function()
                    local all = cards(P.dlg.body, {})
                    local card = all[any(#all)]
                    if card.frame:IsVisible() then
                        card.chevron:Fire("OnClick")
                    end
                end,
                turn = function()
                    P.v.form:ScrollLines(any(40) - 20)
                end,
                ability = function()
                    P.v:Edit("Set", "action", ({ "overpower", "rend", "execute" })[any(3)])
                end,
                write = function()
                    P.v:Edit("Set", "caption", ({ "", "Go" })[any(2)])
                end,
                conditions = function()
                    P.v:OpenConditions("criteria")
                    P.W.settle()
                    P.dlg.children[1]:Close()
                end,
                search = function()
                    P.v:AddModifier()
                    P.W.settle()
                    P.dlg.children[1]:Close("escape")
                end,
                fight = function() -- it turns read only, and back
                    P.dlg:SetReadOnly(true, "fight")
                    P.W.settle()
                    P.dlg:SetReadOnly(false)
                end,
                focus = function()
                    boxes(P.dlg.body, function(w)
                        if any(3) == 1 then
                            w.edit:SetFocus()
                        end
                    end)
                end,
                wait = function()
                    P.wait(1)
                end,
                again = function()
                    P.entry(parts[any(#parts)])
                end,
            }
            local names = {
                "fold",
                "fold",
                "turn",
                "turn",
                "ability",
                "write",
                "conditions",
                "search",
                "fight",
                "focus",
                "wait",
                "again",
            }
            P.entry(ENTRY)
            for _ = 1, 30 do
                local name = names[any(#names)]
                done[#done + 1] = name
                ACTS[name]()
                P.W.settle()
                P.fine()
                local _, bad = mouse.missed(P.W, P.dlg.frame)
                boxes(P.dlg.body, function(w)
                    local on = not (w.disabled or w.readOnly)
                    local over = w.edit:GetFrameLevel() > w.frame:GetFrameLevel()
                    if on and not (mouse.takes(w.edit) and over and w.edit:GetWidth() > 20) then
                        bad[#bad + 1] = (w.rawLabel or w.type)
                            .. ": its box takes no mouse, lies under its field, or has no width"
                    end
                end)
                assert.are.same({}, bad, table.concat(done, " "))
            end
        end)
    end
end)
