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
--- whether there was more.
local function sweep(W, root, body, turn)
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
    assert.is_true(asked > 10, "hardly a control was asked")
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
        end)
    end

    for _, width in ipairs({ 640, 800, 1250 }) do
        it("in the gallery at " .. width, function()
            local G = gallery.open({ width = width })
            sweep(G.W, G.page.frame, G.page)
        end)
    end
end)
