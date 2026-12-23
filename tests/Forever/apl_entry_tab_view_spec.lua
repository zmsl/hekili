-- tests/Forever/apl_entry_tab_view_spec.lua (L2409 lane E2V; matrix V84): a priority's Action Lists tab in the options window,
-- worked by the mouse: the picked entry to read, the Edit icon, the plus, Edit Conditions. The writing itself is
-- apl_entry_tab_spec.lua's.
local entries = require("Forever.helpers.entry_editor")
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
        input.Click(w.frame)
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

    before_each(function()
        P = entries.client({ size = { 800, 608 }, picture = OUT or true })
        H = P.H
        P.W.set("GetTextWidth", function(f) -- AceGUI's own tabs ask; the harness knows no button's text
            return f.GetText and #(f:GetText() or "") * 7 or 0
        end)
        ACD = H.env.LibStub("AceConfigDialog-3.0")
        H.Hekili:EmbedPackOptions()
        ACD:SetDefaultSize("Hekili", 800, 608)
        H.Hekili:WrapOptionsDialog() -- as the game's open does
        list = H.Hekili.DB.profile.packs[PACK].lists.default
    end)
    after_each(function()
        ACD:Close("Hekili")
        H.Hekili.entryTabOff = nil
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

    it("the old fields are back with the debug switch", function()
        H.Hekili.entryTabOff = true
        show({ action = "overpower", enabled = true })
        assert.are.equal("", page())
        assert.is_nil(icon("Edit Entry"))
        assert.is_not_nil(icon("If disabled, this entry will not be shown even if its criteria are met."))
    end)
end)
