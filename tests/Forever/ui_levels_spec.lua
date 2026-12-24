-- tests/Forever/ui_levels_spec.lua (EDITORS-LEVELS, owner 2026-12-24: "it was black again"): the kit's windows stay whole whatever level
-- the options window is at and whatever the pool gives back. At the client's highest level nothing lies over anything: the black
-- Edit Conditions had the window at 100 and all of its own at 10000 (measured in the game).
local contract = require("Forever.helpers.kit_contract")
local priorities = require("Forever.helpers.priority_editor")
local mouse = require("Forever.helpers.mouse")

local RULES = { -- the client's, as they fit what was measured; and the other way
    { name = "under 0 is 10000", under = 10000, orphan = 0 },
    { name = "under 0 is 0", under = 0, orphan = 0 },
    { name = "a frame without a parent keeps its level", under = 10000 },
}

local function kids(f)
    return { f:GetChildren() }
end

-- the highest level in `f`; `seen`: of what the player sees, without the frame `but` and the options window's grips, which stand over a dialog's edge
local function top(f, seen, but)
    local l, w = f:GetFrameLevel(), seen and rawget(f, "obj") or {}
    for _, c in ipairs(kids(f)) do
        if not seen or c:IsVisible() and c ~= but and c ~= w.sizer_e and c ~= w.sizer_s and c ~= w.sizer_se then
            l = math.max(l, top(c, seen, but))
        end
    end
    return l
end

-- cards with a bevel, back in the pool
local function used(AceGUI, parent, settle)
    local page = AceGUI:Create("HekiliKitPage")
    page.frame:SetParent(parent)
    page.frame:Show()
    for _ = 1, 12 do
        page:AddChild(AceGUI:Create("HekiliKitCard"))
    end
    page:SetWidth(600)
    settle()
    AceGUI:Release(page)
end

describe("the levels of the kit's windows", function()
    local under, orphan = mouse.rules.under, mouse.rules.orphan
    after_each(function()
        mouse.rules.under, mouse.rules.orphan = under, orphan
    end)

    for _, rule in ipairs(RULES) do
        describe(rule.name, function()
            before_each(function()
                mouse.rules.under, mouse.rules.orphan = rule.under, rule.orphan
            end)

            it(
                "a card from the pool has nothing far over it or under it, laid out or not, with a bevel or without",
                function()
                    local C = contract.new()
                    local host = C.host(800, 600)
                    used(C.AceGUI, host, C.W.settle)
                    for _, backdrop in ipairs({ "panel", false }) do
                        local page = C.AceGUI:Create("HekiliKitPage")
                        page.frame:SetParent(host)
                        for _ = 1, 12 do
                            local card = C.AceGUI:Create("HekiliKitCard")
                            card:SetStyle({ backdrop = backdrop })
                            page:AddChild(card)
                        end
                        local function fine()
                            for _, card in ipairs(page.children) do
                                local at = card.frame:GetFrameLevel()
                                for _, f in ipairs(kids(card.frame)) do
                                    local up = f:GetFrameLevel() - at
                                    assert.is_true(up >= 0 and up < 30, "a part " .. up .. " over its card")
                                end
                            end
                        end
                        fine()
                        page:SetWidth(600)
                        C.W.settle()
                        fine()
                        C.AceGUI:Release(page)
                    end
                end
            )

            it("200 dialogs over each other leave the window as it was", function()
                local C = contract.new()
                local host = C.host(800, 600)
                local first
                for _ = 1, 200 do
                    local parent, open = host, {}
                    for n = 1, 3 do
                        open[n] = C.K.Dialog.Open({
                            title = "Title",
                            parent = parent,
                            fill = n < 3,
                            build = function(body)
                                local card = C.AceGUI:Create("HekiliKitCard")
                                card:SetStyle({ backdrop = n == 2 and "panel" or false })
                                body:AddChild(card)
                            end,
                        })
                        parent = open[n]
                    end
                    C.W.settle()
                    first = first or top(host)
                    assert.are.equal(first, top(host))
                    open[1]:Close()
                end
                assert.is_true(first < host:GetFrameLevel() + 100)
            end)
        end)
    end

    -- every dialog from the window up: all that is seen under it is below its overlay, and its parts are over it
    local function whole(window, dialogs)
        local below = window
        for n, dlg in ipairs(dialogs) do
            local next = dialogs[n + 1]
            local over = dlg.shell.overlay
            local high = top(below, true, over)
            assert.is_true(over:GetFrameLevel() > high, ("%d under a dialog at %d"):format(high, over:GetFrameLevel()))
            assert.are.equal(over:GetFrameLevel() + 1, dlg.frame:GetFrameLevel())
            for _, f in ipairs(kids(dlg.frame)) do
                if f ~= dlg.shell.x and f ~= (next and next.overlay) and f:IsVisible() then
                    assert.are.equal(dlg.frame:GetFrameLevel() + 1, f:GetFrameLevel())
                end
            end
            below = dlg.frame
        end
        assert.is_true(top(below, true) < 10000)
    end

    for _, level in ipairs({ 100, 9000, 9950, 10000 }) do
        it("Edit Priority, Edit Entry, Edit Conditions and a question are whole over a window at " .. level, function()
            local P = priorities.client({ size = { 800, 608 } })
            used(P.G.AceGUI, P.H.env.UIParent, P.W.settle)
            local ACD, open = P.H.env.LibStub("AceConfigDialog-3.0"), P.K.Prompt.Open
            for _ = 1, 2 do -- the second one with what the first left in the pool
                P.host:SetFrameLevel(level)
                local delete
                function P.K.Prompt.Open(o)
                    delete = open(o)
                    return delete
                end
                ACD.OpenFrames.Hekili = P.window
                P.ns.PriorityTab.AskDelete("Arms (wowsims.com)", "default", 1, function() end)
                P.K.Prompt.Open, ACD.OpenFrames.Hekili = open, nil
                P.W.settle()
                whole(P.host, { delete })
                delete:Close()
                P.priority("Arms (wowsims.com)")
                P.choose(3)
                P.v:OpenEntry(P.v.m.selected)
                P.W.settle()
                local entry = P.dlg.children[1]
                entry.view:OpenConditions("criteria")
                P.W.settle()
                local conditions = entry.children[1]
                local ask = P.K.Prompt.Open({
                    title = "Name",
                    input = { value = "a" },
                    choices = { { key = "ok", text = "OK" } },
                    parent = conditions,
                })
                P.W.settle()
                whole(P.host, { P.dlg, entry, conditions, ask })
                assert.is_true(P.host:GetFrameLevel() >= math.min(level, 9001)) -- over a neighbour at 9000 it stays
                ask:Close()
                local search = P.K.SearchDialog.Open({
                    title = "Search",
                    parent = conditions,
                    groups = {},
                    getGroups = function()
                        return {}
                    end,
                })
                P.W.settle()
                whole(P.host, { P.dlg, entry, conditions, search })
                P.dlg:Close()
            end
        end)
    end

    it("one frame far over the window does not lift the dialog", function()
        local C = contract.new()
        local host = C.host(800, 600)
        local odd = C.W.host.create("Frame", nil, host)
        odd:SetFrameLevel(10000)
        odd:Hide()
        local dlg = C.K.Dialog.Open({ title = "Title", parent = host })
        C.W.settle()
        whole(host, { dlg })
    end)
end)
