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
        local function popup()
            local f = ACD.popup
            assert.is_true(f:IsVisible())
            -- over the options window and all that is in it: a strata above, whatever the levels
            assert.are.same({ "FULLSCREEN_DIALOG", "TOOLTIP" }, { window().frame:GetFrameStrata(), f:GetFrameStrata() })
            return f, f.text:GetText()
        end
        it("is shown over the window; Cancel keeps the entry, Accept deletes it", function()
            tab("lists")
            local n, first = #p.lists.default, p.lists.default[1]
            assert.is_false(ACD.popup:IsShown())
            click("delActionBtn")
            local f, text = popup()
            assert.are.equal("Delete this entry?", text:match("^[^\n]+"))
            input.Click(f.cancel)
            settle()
            assert.is_false(f:IsShown())
            assert.are.same({ n, first }, { #p.lists.default, p.lists.default[1] })
            click("delActionBtn")
            input.Click(popup().accept)
            settle()
            assert.is_false(f:IsShown())
            assert.are.equal(n - 1, #p.lists.default)
            assert.are_not.equal(first, p.lists.default[1])
        end)

        it("has the entry's comment while text and lists say the same, and is plain when they do not", function()
            p.profile = "# Opener first\nactions=rend\nactions+=/overpower"
            H.ns.PriorityTab.Import(p)
            H.Hekili:LoadScripts()
            tab("lists")
            click("delActionBtn")
            local f, text = popup()
            assert.are.equal(
                "Delete this entry?\n\nIts comment in the Source text will be deleted too: Opener first",
                text
            )
            input.Click(f.cancel)
            settle()
            p.lists.default[2].criteria = "moving"
            click("delActionBtn")
            f, text = popup()
            assert.are.equal("Delete this entry?", text)
            input.Click(f.cancel)
        end)
    end)
end)
