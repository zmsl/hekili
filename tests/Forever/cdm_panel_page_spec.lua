-- tests/Forever/cdm_panel_page_spec.lua (lane SET-F): the Cooldown Manager panel on the UI kit, headless, drawn by the
-- real AceConfigDialog. The page is one description leaf on the `cdm` group; its grid is built from the same switches
-- as today's panel (every old switch maps to a grid item, same saved key profile.specs[id].cdm[key]); a switch,
-- the search, the filter and Reset change the page in place (no window rebuild); the layout buttons come from the old
-- entries (the arrange confirm, nothing written before accept); combat shows on the pill and disables the buttons
-- without an error; the hidden kill switch Hekili.cdmPanelOff draws today's panel.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

-- every AceGUI widget under `w`, depth first
local function widgets(w, out)
    out = out or {}
    out[#out + 1] = w
    for _, c in ipairs(w.children or {}) do
        widgets(c, out)
    end
    return out
end

describe("the Cooldown Manager panel page", function()
    local H, ctl, ACD, picked

    -- the pack's first n auras by sorted key (distinct spell ids)
    local function auras(n)
        local all, keys = H.Hekili.Engine.Registry.Auras(), {}
        for k, a in pairs(all) do
            if a.key == k and type(a.id) == "number" and a.id > 0 then
                keys[#keys + 1] = k
            end
        end
        table.sort(keys)
        local seen, r = {}, {}
        for _, k in ipairs(keys) do
            local id = all[k].id
            if not seen[id] and #r < n then
                seen[id] = true
                r[#r + 1] = { key = k, id = id }
            end
        end
        return r
    end

    -- n auras get an entry in the Cooldown Manager's pool; the first `items` are on a bar
    local function layout(n, items)
        picked = auras(n)
        for i, a in ipairs(picked) do
            local cd = 900 + i
            local set = ctl.viewer.sets[0]
            set[#set + 1] = cd
            ctl.viewer.infos[cd] = { spellID = a.id }
            if i <= items then
                ctl.ViewerAura(ctl.ViewerItem("BuffIconCooldownViewer", i, cd), "player", a.id)
            end
        end
    end

    local function spec()
        return H.Hekili.DB.profile.specs[H.Hekili.State.spec.id]
    end

    local function nextFrame() -- the window's next frame: a queued rebuild runs, then clears itself
        local u = ACD.frame and ACD.frame:GetScript("OnUpdate")
        if u then
            u(ACD.frame, 0)
        end
        return u
    end

    local function find(t)
        for _, w in ipairs(widgets(ACD.OpenFrames.Hekili)) do
            if w.type == t then
                return w
            end
        end
    end

    local function count(t)
        local n = 0
        for _, w in ipairs(widgets(ACD.OpenFrames.Hekili)) do
            if w.type == t then
                n = n + 1
            end
        end
        return n
    end

    local function open()
        H.Hekili:EmbedCdmOptions() -- as the game's open does (UI.lua)
        ACD:SelectGroup("Hekili", "cdm")
        ACD:Open("Hekili")
        nextFrame()
        return find("HekiliCdmPanel")
    end

    local function texts(page)
        local out = {}
        for _, w in ipairs(widgets(page)) do
            if w.type == "HekiliKitText" then
                out[#out + 1] = w.shown
            elseif w.type == "HekiliKitButton" then
                out[#out + 1] = "[" .. w.raw .. "]"
            elseif w.type == "HekiliStatus" then
                out[#out + 1] = "(" .. w.text .. ")"
            end
        end
        return table.concat(out, " | ")
    end

    before_each(function()
        H = headless.new({ character = ww.character(), pack = ww.PACK })
        ctl = H.ctl
        ACD = H.env.LibStub("AceConfigDialog-3.0")
        H.Hekili:WrapOptionsDialog()
    end)

    after_each(function()
        ACD:Close("Hekili")
        H.Hekili.cdmPanelOff = nil
    end)

    it("fills the width, titles every card, resets with the icon, and truncates nothing when narrow", function()
        H.FontMetrics(7, 14)
        layout(6, 2)
        local page = open()
        assert.is_nil(page.style.maxWidth)
        assert.is_false(page.style.background) -- the content pane's own backdrop shows; the cards are the grey
        local reset = page.resetButton
        assert.are.same({ "HekiliKitIcon", "UI-RefreshButton" }, { reset.type, reset.atlas })
        assert.are.same({ true, 24 }, { reset.boxed, reset.hit }) -- the addon's one icon button
        local said
        rawset(H.env.GameTooltip, "SetText", function(_, t)
            said = t
        end)
        reset:Fire("OnEnter")
        assert.are.equal("Reset Auras Hekili reads to defaults", said)
        for _, width in ipairs({ 300, 560, 1100 }) do
            page:SetWidth(width)
            for _, w in ipairs(widgets(page)) do
                if w.type == "HekiliKitCard" then
                    assert.is_true((w.rawTitle or "") ~= "", "an untitled card")
                    assert.are.equal("panel", w.style.backdrop)
                elseif w.type == "HekiliKitButton" then -- whole, or on two lines when even its row is narrower
                    assert.is_false(w.button.text:IsTruncated(), w.raw)
                    assert.is_true(w.frame.width >= w.tw or w.frame.height > 24, w.raw)
                elseif w.type == "HekiliKitToggle" and w.label then
                    assert.is_false(w.label:IsTruncated(), w.label:GetText())
                end
            end
        end
        assert.are.same({}, H.errors)
    end)

    it("names the layout's state on the pill for every mode, combat first", function()
        local C = H.ns.CdmPage
        local cases = {
            { "player", nil, "Your layout", "dim" },
            { "player", "check-failed", "Your layout", "dim" },
            { "player", "restore-failed", "Your layout", "dim" },
            { "pending", "reload", "Reload pending", "advanced" },
            { "pending", "checking", "Checking layout", "advanced" },
            { "managed", nil, "Managed by Hekili", "good" },
            { "managed", "update", "Managed by Hekili", "good" },
            { "drift", "switched", "Your layout", "dim" },
            { "drift", "deleted", "Your layout", "dim" },
            { "drift", "missing", "Your layout", "dim" },
            { "drift", "cdm-off", "Your layout", "dim" },
        }
        for _, c in ipairs(cases) do
            assert.are.same({ c[3], c[4] }, { C.Status(c[1], c[2], false) }, c[1] .. ":" .. tostring(c[2]))
            assert.are.same({ "In combat", "advanced" }, { C.Status(c[1], c[2], true) })
        end
    end)

    it("draws one page whose grid holds every old switch, by the same key and value", function()
        layout(4, 2)
        local page = open()
        assert.is_table(page)
        assert.are.equal(1, count("HekiliCdmPanel"))
        assert.are.equal(0, count("CheckBox") - count("HekiliKitToggle")) -- no stock switch of the old panel
        local old = H.Hekili.Options.args.cdm.args.items.args
        local grid = find("HekiliCheckGrid")
        local keys, want = grid:Shown(), {}
        for k in pairs(old) do
            want[#want + 1] = k
        end
        table.sort(keys)
        table.sort(want)
        assert.are.equal(4, #want)
        assert.are.same(want, keys) -- every old switch is a grid item
        for _, item in ipairs(grid.items) do
            assert.are.equal(old[item.key].get({ "cdm", "items", item.key }), item.value)
            assert.are.equal(item.key == picked[1].key or item.key == picked[2].key, item.onBar)
        end
        assert.are.equal("4 of 4 read by Hekili", grid.countText)
        assert.truthy(texts(page):find("(Your layout)", 1, true))
        assert.truthy(texts(page):find("[Let Hekili arrange the Cooldown Manager]", 1, true))
        assert.are.same({}, H.errors)
    end)

    it("writes a switch and Reset in place: same saved key, no window rebuild", function()
        layout(3, 1)
        local page = open()
        local grid = find("HekiliCheckGrid")
        local reset = find("HekiliKitCard") and page.resetButton
        assert.is_true(reset.disabled) -- nothing saved
        local k = picked[3].key
        for _, cell in ipairs(grid.cells) do
            if cell.item.key == k then
                cell:Fire("OnValueChanged", false)
            end
        end
        assert.is_nil(nextFrame()) -- no rebuild queued
        assert.are.equal(page, find("HekiliCdmPanel"))
        assert.are.equal(false, spec().cdm[k])
        assert.are.equal("2 of 3 read by Hekili", grid.countText)
        assert.is_false(reset.disabled)
        local cell3
        for _, cell in ipairs(grid.cells) do
            if cell.item.key == k then
                cell3 = cell
            end
        end
        cell3:Fire("OnValueChanged", true) -- back to its default: saved, nothing to reset
        assert.are.equal(true, spec().cdm[k])
        assert.is_true(reset.disabled)
        cell3:Fire("OnValueChanged", false)
        assert.is_false(reset.disabled)
        reset:Fire("OnClick")
        assert.is_nil(spec().cdm)
        assert.are.equal("3 of 3 read by Hekili", grid.countText)
        assert.is_true(reset.disabled)
        assert.is_nil(nextFrame())
        assert.are.same({}, H.errors)
    end)

    it("keeps the search and the filter across a window rebuild", function()
        layout(3, 1)
        open()
        local grid = find("HekiliCheckGrid")
        grid.segmented.buttons[2]:GetScript("OnClick")(grid.segmented.buttons[2]) -- On a bar
        assert.are.same({ picked[1].key }, grid:Shown())
        grid.search:Fire("OnTextChanged", "zzz")
        assert.are.same({}, grid:Shown())
        H.env.LibStub("AceConfigRegistry-3.0"):NotifyChange("Hekili")
        assert.is_function(nextFrame())
        grid = find("HekiliCheckGrid")
        assert.are.same({ "zzz", "bar" }, { grid:GetFilter() })
        assert.are.same({}, grid:Shown())
        grid.search:Fire("OnTextChanged", "")
        assert.are.same({ picked[1].key }, grid:Shown())
        assert.are.same({}, H.errors)
    end)

    it("asks before it arranges, writes nothing before accept, and shows the refusal in place", function()
        layout(2, 2)
        local shown = {}
        H.env.StaticPopup_Show = function(which, text)
            shown[#shown + 1] = { which, text }
        end
        local page = open()
        local arrange
        for _, w in ipairs(widgets(page)) do
            if w.type == "HekiliKitButton" and w.raw == "Let Hekili arrange the Cooldown Manager" then
                arrange = w
            end
        end
        arrange:Fire("OnClick")
        assert.are.equal(1, #shown)
        local dialog = {} -- over the options window (FULLSCREEN_DIALOG, SetToplevel): TOOLTIP, as AceConfigDialog's popup
        function dialog:SetFrameStrata(s)
            self.strata = s
        end
        function dialog:SetFrameLevel(n)
            self.level = n
        end
        H.env.StaticPopupDialogs[shown[1][1]].OnShow(dialog)
        assert.are.same({ "TOOLTIP", 3000 }, { dialog.strata, dialog.level })
        assert.truthy(shown[1][2]:find("Let Hekili arrange the Cooldown Manager?", 1, true))
        assert.is_nil(H.env.HekiliCDMLayout) -- nothing written yet
        H.env.StaticPopupDialogs[shown[1][1]].OnAccept()
        assert.is_table(H.env.HekiliCDMLayout) -- the click's own table (the harness client then refuses)
        assert.truthy(
            texts(page):find("This game client has no Cooldown Manager layout support: nothing was changed.", 1, true)
        )
        assert.are.same({}, H.errors)
    end)

    it("explains the panel and the managed layout on the pill's tooltip, in every mode", function()
        layout(2, 1)
        local page = open()
        local lines = {}
        rawset(H.env.GameTooltip, "SetText", function(_, t)
            lines[#lines + 1] = t
        end)
        rawset(H.env.GameTooltip, "AddLine", function(_, t)
            lines[#lines + 1] = t
        end)
        local pill = find("HekiliStatus")
        pill.frame:GetScript("OnEnter")(pill.frame)
        local all = table.concat(lines, "\n")
        assert.truthy(all:find("Hekili reads the Cooldown Manager to see when your buffs and debuffs are up.", 1, true))
        assert.truthy(all:find("|cffa19d92Grey|r: not on a bar", 1, true)) -- the dim token, as the grid's legend
        assert.truthy(all:find("Let Hekili set it up for you for more accurate recommendations", 1, true))
        assert.are.same({}, H.errors)
        rawset(H.env.GameTooltip, "SetText", nil)
        rawset(H.env.GameTooltip, "AddLine", nil)
    end)

    it("redraws on a combat edge only while a page is on screen", function()
        layout(2, 1)
        local function timers(event)
            local n = #H.timers
            H.Fire(event)
            return #H.timers - n
        end
        local open0 = timers("PLAYER_REGEN_DISABLED")
        open()
        local open1 = timers("PLAYER_REGEN_DISABLED")
        assert.are.equal(1, open1 - open0)
        local win = ACD.OpenFrames.Hekili.frame
        ACD:Close("Hekili")
        nextFrame() -- the close runs on the window's next frame: it hides the window, whose OnHide releases it
        win:GetScript("OnHide")(win)
        assert.is_nil(ACD.OpenFrames.Hekili)
        assert.are.equal(open0, timers("PLAYER_REGEN_DISABLED"))
    end)

    it("shows combat on the pill and in the layout card, buttons disabled, without an error", function()
        layout(2, 1)
        local page = open()
        -- the client's order: the event first, the lockdown from the next frame
        H.Fire("PLAYER_REGEN_DISABLED")
        ctl.combat = true
        assert.falsy(texts(page):find("(In combat)", 1, true)) -- not drawn inside the event
        ctl.now = ctl.now + 0.01
        H.RunTimers(ctl.now)
        local t = texts(page)
        assert.truthy(t:find("(In combat)", 1, true))
        assert.truthy(t:find("Changes apply after combat.", 1, true))
        for _, w in ipairs(widgets(page)) do
            if w.type == "HekiliKitButton" and w ~= page.resetButton then
                assert.is_true(w.button.disabled, w.raw)
            end
        end
        local grid = find("HekiliCheckGrid")
        grid.cells[1]:Fire("OnValueChanged", false) -- a switch in combat: saved, applied at combat end
        assert.are.equal(false, spec().cdm[grid.cells[1].item.key])
        ctl.combat = false
        H.Fire("PLAYER_REGEN_ENABLED")
        ctl.now = ctl.now + 0.01
        H.RunTimers(ctl.now)
        nextFrame()
        page = find("HekiliCdmPanel")
        assert.falsy(texts(page):find("(In combat)", 1, true))
        assert.are.same({}, H.errors)
    end)

    it("says when the Cooldown Manager is off or not available", function()
        layout(2, 1)
        ctl.cvars.cooldownViewerEnabled = "0"
        local page = open()
        assert.truthy(texts(page):find("Turn on the Cooldown Manager in the game options", 1, true))
        assert.is_table(find("HekiliCheckGrid")) -- the switches stay usable
        ACD:Close("Hekili")
        ctl.cvars.cooldownViewerEnabled = "1"
        ctl.viewer.available, ctl.viewer.failureReason = false, "Requires level 10"
        page = open()
        assert.truthy(texts(page):find("Requires level 10", 1, true))
        assert.is_nil(find("HekiliCheckGrid")) -- nothing to switch
        assert.are.same({}, H.errors)
    end)

    it("draws today's panel with the hidden kill switch on", function()
        layout(3, 1)
        H.Hekili.cdmPanelOff = true
        open()
        assert.is_nil(find("HekiliCdmPanel"))
        assert.are.equal(3, count("CheckBox")) -- the old switches
        ACD:Close("Hekili")
        H.Hekili.cdmPanelOff = nil
        open()
        assert.is_table(find("HekiliCdmPanel"))
        assert.are.same({}, H.errors)
    end)
end)
