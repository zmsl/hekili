-- tests/Forever/apl_priority_tab_view_spec.lua (L2409 lane E3V, step 3): a priority's Source tab in the options window, worked by the
-- mouse: Edit Priority, its Accept, the marked Import. The writing itself is apl_priority_tab_spec.lua's.
local priorities = require("Forever.helpers.priority_editor")
local picture = require("Forever.helpers.picture")
local input = require("vendor.wowui-harness.input")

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
    -- the tab's option `key`, as it stands there now (nil: hidden)
    local function on(key)
        for _, w in ipairs(widgets(window())) do
            local path = w.userdata and w.userdata.path
            if path and path[#path] == key and w.frame:IsVisible() then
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
    local function shot(name)
        if OUT then
            local html, width, h = picture.html(P.G, on("reimport").parent.content)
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

    for _, c in ipairs(OUT and { { { 1160, 820 } }, { { 800, 608 }, "deDE" }, { { 1160, 820 }, "deDE" } } or {}) do
        it("picture " .. c[1][1] .. " " .. (c[2] or "enUS"), function()
            start(c[1], c[2])
            p.profile = p.profile .. "\nactions+=/slam"
            H.env.LibStub("AceConfigRegistry-3.0"):NotifyChange("Hekili")
            settle()
            shot("differs_" .. (c[2] or "enUS"))
        end)
    end
end)
