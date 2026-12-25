-- tests/Forever/ui_kit_tooltip_spec.lua (K0b item 4, owner 2026-12-21): the kit's one tooltip, for the game's own spells
-- and items, for our help, and for both together. GameTooltip here is a small model of the client's own (Blizzard_GameTooltip
-- and TooltipDataHandler.lua, build 1.60.1): an id it has no data for hides it, and its data arriving rebuilds it from that
-- data alone, unless the owner has an UpdateTooltip.
local contract = require("Forever.helpers.kit_contract")
local input = require("vendor.wowui-harness.input")

local SPELL, ITEM, UNKNOWN, LATE = 6603, 50, 999999, 777

describe("the UI kit tooltip", function()
    local C, K, AceGUI, tip, data
    before_each(function()
        C = contract.new()
        K, AceGUI = C.K, C.AceGUI
        data = { -- what the client has: the lines it draws
            spell = { [SPELL] = { "Attack", "Swings." } },
            item = { [ITEM] = { "Potion" }, [LATE] = { "Retrieving item information" } },
        }
        tip = C.env.GameTooltip
        local m = { lines = {} }
        local function set(name, fn)
            rawset(tip, name, fn)
        end
        local function hide()
            m.shown, m.owner, m.info = false, nil, nil
            local onHide = tip:GetScript("OnHide")
            if onHide then
                onHide(tip)
            end
        end
        local function fill()
            local lines = data[m.info[1]][m.info[2]]
            if not lines then
                return hide()
            end
            m.lines = {}
            for _, s in ipairs(lines) do
                m.lines[#m.lines + 1] = "game: " .. s
            end
            m.shown = true
        end
        set("SetOwner", function(_, owner, anchor)
            if m.shown then
                hide()
            end
            m.lines, m.owner, m.anchor = {}, owner, anchor
        end)
        set("GetOwner", function()
            return m.owner
        end)
        set("GetName", function()
            return "GameTooltip"
        end)
        set("NumLines", function()
            return #m.lines
        end)
        set("IsShown", function()
            return m.shown == true
        end)
        set("Show", function()
            m.shown = true
        end)
        set("Hide", hide)
        local function add(t, r, g, b, wrap)
            assert(wrap == true, "every line of ours wraps")
            m.lines[#m.lines + 1] = ("%s (%g %g %g)"):format(t, r, g, b)
        end
        set("AddLine", function(_, ...)
            add(...)
        end)
        set("SetText", function(_, t, r, g, b, _, wrap)
            m.lines = {}
            add(t, r, g, b, wrap)
        end)
        for name, kind in pairs({ SetSpellByID = "spell", SetItemByID = "item" }) do
            set(name, function(_, id)
                m.info = { kind, id }
                fill()
            end)
        end
        --- the client has new data: the event, then the tooltip's next OnUpdate
        m.arrives = function()
            C.H.Fire("TOOLTIP_DATA_UPDATE", 1)
            if m.owner and rawget(m.owner, "UpdateTooltip") then
                m.owner:UpdateTooltip()
            elseif m.info then
                fill()
            end
        end
        C.m = m
        local instant = C.H.ns.Facade.C_Item.GetItemInfoInstant
        C.H.ns.Facade.C_Item.GetItemInfoInstant = function(id)
            return data.item[id] and id or instant(id)
        end
    end)
    after_each(function()
        assert.are.same({}, C.H.errors)
    end)

    local WHITE, GOLD = " (1 1 1)", " (1 0.82 0)"
    local function colour(token)
        return (" (%g %g %g)"):format(unpack(K.Color(token)))
    end

    local FULL = {
        title = "Title {spell:6603}",
        text = "Help",
        full = "The whole name",
        issue = "Too many.",
        footer = "Default (5)",
    }

    it("help alone: title, the cut text, text, the issue, why it is off, the dim last line, in this order", function()
        local f = C.host(10, 10)
        K.ShowTip(f, FULL, "Locked.")
        assert.are.same({ f, "ANCHOR_TOPRIGHT", true }, { C.m.owner, C.m.anchor, C.m.shown })
        assert.are.same({
            "Title <spell 6603>" .. WHITE,
            "The whole name" .. WHITE,
            "Help" .. GOLD,
            "Too many." .. colour("bad"),
            "Locked." .. colour("bad"),
            "Default (5)" .. colour("dim"),
        }, C.m.lines)
        K.ShowTip(f, { title = "T", issue = "Odd.", warning = true })
        assert.are.same({ "T" .. WHITE, "Odd." .. colour("advanced") }, C.m.lines)
        K.ShowTip(f, "A text alone")
        assert.are.same({ "A text alone" .. WHITE }, C.m.lines)
    end)

    it("a spell or an item alone: the game's own lines, none of ours", function()
        local f = C.host(10, 10)
        K.ShowTip(f, { spell = SPELL })
        assert.are.same({ "game: Attack", "game: Swings." }, C.m.lines)
        K.ShowTip(f, { item = ITEM })
        assert.are.same({ "game: Potion" }, C.m.lines)
    end)

    it("both: the game's lines, then our help under them; its own title is there already", function()
        local f = C.host(10, 10)
        FULL.spell = SPELL
        K.ShowTip(f, FULL, "Locked.")
        FULL.spell = nil
        assert.are.same({
            "game: Attack",
            "game: Swings.",
            "The whole name" .. WHITE,
            "Help" .. GOLD,
            "Too many." .. colour("bad"),
            "Locked." .. colour("bad"),
            "Default (5)" .. colour("dim"),
        }, C.m.lines)
    end)

    it("an id the client does not know: title and text, on the same owner; with neither, no box", function()
        local f = C.host(10, 10)
        for _, kind in ipairs({ "spell", "item" }) do
            K.ShowTip(f, { [kind] = UNKNOWN, title = "T", text = "Help" })
            assert.are.same({ "T" .. WHITE, "Help" .. GOLD }, C.m.lines)
            assert.are.same({ f, true }, { C.m.owner, C.m.shown })
            K.ShowTip(f, { [kind] = UNKNOWN })
            assert.is_falsy(C.m.shown)
        end
        K.ShowTip(f, nil)
        K.ShowTip(f, {})
        assert.is_falsy(C.m.shown)
    end)

    it("the game's data arriving late refreshes its lines and keeps ours", function()
        local f = C.host(10, 10)
        K.ShowTip(f, { item = LATE, text = "Help" })
        assert.are.same({ "game: Retrieving item information", "Help" .. GOLD }, C.m.lines)
        data.item[LATE] = { "Late Potion", "Use: heals." }
        C.m.arrives()
        assert.are.same({ "game: Late Potion", "game: Use: heals.", "Help" .. GOLD }, C.m.lines)
        assert.are.same({ f, true }, { C.m.owner, C.m.shown })
        K.HideTip(f)
        assert.is_false(C.m.shown)
        assert.is_nil(rawget(f, "UpdateTooltip")) -- the frame is as it was
        C.m.arrives()
        assert.is_false(C.m.shown)
    end)

    it("a name in our own text arriving late refreshes the open tooltip", function()
        local item, name = C.H.ns.Facade.C_Item, nil
        item.GetItemInfo = function()
            return name
        end
        local f = C.host(10, 10)
        K.ShowTip(f, "Use {item:777}")
        assert.are.same({ "Use 777" .. WHITE }, C.m.lines)
        name = "Late Potion"
        C.H.Fire("GET_ITEM_INFO_RECEIVED", LATE, true)
        assert.are.same({ "Use Late Potion" .. WHITE }, C.m.lines)
    end)

    it("late data leaves a tooltip alone that has another owner by then, or none", function()
        local f, other = C.host(10, 10), C.host(10, 10)
        K.ShowTip(f, { item = LATE, text = "Help" })
        tip:SetOwner(other, "ANCHOR_RIGHT") -- the game's or another addon's, with no word to us
        tip:SetText("Theirs", 1, 1, 1, 1, true)
        tip:Show()
        C.m.arrives()
        assert.are.same({ other, "Theirs" .. WHITE }, { C.m.owner, C.m.lines[1] })
        K.HideTip(f) -- not ours to hide
        assert.is_true(C.m.shown)
        K.ShowTip(f, { item = LATE, text = "Help" })
        tip:Hide()
        rawset(tip, "GetOwner", function() -- should the client keep the owner of a hidden tooltip
            return f
        end)
        C.m.arrives()
        assert.is_false(C.m.shown)
    end)

    it("hiding another frame's tooltip does not forget the open one: its late data keeps our lines", function()
        local f, other = C.host(10, 10), C.host(10, 10)
        K.ShowTip(f, { item = LATE, text = "Help" })
        K.HideTip(other) -- the pointer leaves it after it entered ours
        data.item[LATE] = { "Late Potion" }
        C.m.arrives()
        assert.are.same({ "game: Late Potion", "Help" .. GOLD }, C.m.lines)
    end)

    it("only our last line is small, and its font goes back when the tooltip hides or shows again", function()
        local fonts = {}
        C.env.GameTooltipText, C.env.GameTooltipTextSmall = "normal", "small"
        for i = 1, 4 do
            C.env["GameTooltipTextLeft" .. i] = {
                SetFontObject = function(_, font)
                    fonts[i] = font
                end,
            }
        end
        local f = C.host(10, 10)
        K.ShowTip(f, { spell = SPELL, text = "Help", footer = "Default (5)" })
        assert.are.same({ [4] = "small" }, fonts)
        data.spell[SPELL] = { "Attack" } -- a line less: the footer moves up
        C.m.arrives()
        assert.are.same({ [3] = "small", [4] = "normal" }, fonts)
        K.HideTip(f)
        assert.are.same({ [3] = "normal", [4] = "normal" }, fonts)
        fonts[3], fonts[4] = nil, nil
        K.ShowTip(f, { footer = "Default (5)" }) -- the only line: the first one has a font of its own
        assert.are.same({}, fonts)
    end)

    it("K.Tip shows its entry, or nothing, and the release takes it away", function()
        local b = AceGUI:Create("HekiliKitButton")
        K.Tip(b, { spell = SPELL })
        input.Fire(b.button.frame, "OnEnter")
        assert.are.same({ b.frame, "game: Attack" }, { C.m.owner, C.m.lines[1] })
        input.Fire(b.button.frame, "OnLeave")
        assert.is_false(C.m.shown)
        K.Tip(b, nil)
        input.Fire(b.button.frame, "OnEnter")
        assert.is_false(C.m.shown)
        K.Tip(b, { title = "T", text = "Help" })
        input.Fire(b.button.frame, "OnEnter")
        assert.are.same({ "T" .. WHITE, "Help" .. GOLD }, C.m.lines)
        AceGUI:Release(b)
        assert.is_false(C.m.shown)
    end)

    -- the frame the client sends the pointer to, near the control's right end: the topmost one that takes the mouse (Button,
    -- EditBox and Slider do by default); a disabled Button fires no OnEnter unless told to
    local TAKES = { Button = true, CheckButton = true, EditBox = true, Slider = true }
    local function hover(w)
        for _, f in ipairs(C.W.host.frames) do
            if TAKES[rawget(f, "__stub")] and rawget(f, "__mouse") == nil then
                rawset(f, "__mouse", true)
            end
        end
        local r = C.W.rect(w.frame)
        local f = input.Topmost(input.Under(C.W.host.frames, C.W.solved, r.left + r.width * 0.75, r.top + 10))
        assert(f, "nothing takes the mouse there")
        if not rawget(f, "__off") or rawget(f, "__motion") then
            input.Fire(f, "OnEnter")
        end
        return function()
            input.Fire(f, "OnLeave")
        end
    end

    --- one control of every kind that can be off, on a page of its own
    local function each(fn)
        for name, off in pairs({ Enable = false, Disable = true }) do
            C.W.set(name, function(f)
                rawset(f, "__off", off)
            end)
        end
        C.W.set("SetEnabled", function(f, on)
            rawset(f, "__off", not on)
        end)
        C.W.set("SetMotionScriptsWhileDisabled", function(f, on)
            rawset(f, "__motion", on)
        end)
        for _, kind in ipairs({
            "HekiliKitButton",
            "HekiliKitIcon",
            "HekiliSegmented",
            "HekiliKitToggle",
            "HekiliKitSlider",
            "HekiliKitChoice",
            "HekiliKitInput",
        }) do
            local page = AceGUI:Create("HekiliKitPage")
            page.frame:SetPoint("TOPLEFT", C.env.UIParent, "TOPLEFT", 0, 0)
            page.frame:Show()
            local w = AceGUI:Create(kind)
            if kind == "HekiliSegmented" then
                w:SetList({ { key = "a", text = "A" }, { key = "b", text = "B" } })
            elseif w.SetLabel then
                w:SetLabel("Name")
            end
            page:AddChild(w)
            page:SetWidth(kind == "HekiliSegmented" and 40 or 300)
            fn(w, kind)
            AceGUI:Release(page)
        end
    end

    it("every control that is off says why under the pointer, and no more once it is on (item 5)", function()
        each(function(w, kind)
            w:SetDisabled(true, "Locked.")
            local leave = hover(w)
            assert.are.same({ w.frame, true }, { C.m.owner, C.m.shown }, kind)
            local want = w.SetLabel and { "Name" .. WHITE, "Locked." .. colour("bad") }
                or { "Locked." .. colour("bad") }
            assert.are.same(want, C.m.lines, kind)
            leave()
            assert.is_false(C.m.shown, kind)
            hover(w)
            w:SetDisabled(false) -- under the pointer: the open tooltip would go on saying it
            assert.is_false(C.m.shown, kind)
            hover(w)
            assert.is_false(C.m.shown, kind)
            w:SetDisabled(false, "Locked.") -- on: a reason handed with it is not kept
            hover(w)
            assert.is_false(C.m.shown, kind)
            w:SetDisabled(true, "Locked.")
            w:SetDisabled(true) -- one argument, as AceConfig calls it: off, no word why
            hover(w)
            assert.is_false(C.m.shown, kind)
        end)
    end)

    it("a control from the pool has forgotten why it was off", function()
        local seen = {}
        each(function(w)
            w:SetDisabled(true, "Locked.")
            seen[w] = true
        end)
        each(function(w, kind)
            assert.is_true(seen[w], kind)
            hover(w)
            assert.is_falsy(C.m.shown, kind)
        end)
    end)

    it("the reason goes under the control's own tooltip, a game's too; an action has its own or its field's", function()
        local page = AceGUI:Create("HekiliKitPage")
        local b, f = AceGUI:Create("HekiliKitButton"), AceGUI:Create("HekiliKitInput")
        page:AddChild(b)
        page:AddChild(f)
        page:SetWidth(300)
        local bad = colour("bad")
        K.Tip(b, { spell = SPELL, footer = "Dim" })
        b:SetDisabled(true, "Locked.")
        input.Fire(b.button.frame, "OnEnter")
        assert.are.same({ "game: Attack", "game: Swings.", "Locked." .. bad, "Dim" .. colour("dim") }, C.m.lines)
        f:SetOptions({
            label = "Name",
            tip = "Help",
            disabled = true,
            reason = "Locked.",
            actions = { { text = "a", tip = "Pick" }, { text = "b", disabled = true, reason = "Nothing to pick." } },
        })
        f:SetIssue("Too many.")
        input.Fire(f.frame, "OnEnter")
        assert.are.same({ "Name" .. WHITE, "Help" .. GOLD, "Too many." .. bad, "Locked." .. bad }, C.m.lines)
        input.Fire(f.actionIcons[1].frame, "OnEnter") -- off with its field
        assert.are.same({ "Pick" .. WHITE, "Locked." .. bad }, C.m.lines)
        input.Fire(f.actionIcons[2].frame, "OnEnter")
        assert.are.same({ "Nothing to pick." .. bad }, C.m.lines)
        f:SetDisabled(false)
        input.Fire(f.actionIcons[1].frame, "OnEnter")
        assert.are.same({ "Pick" .. WHITE }, C.m.lines)
        AceGUI:Release(page)
    end)

    it("a field's warning is orange in its tooltip, its error red", function()
        local f = AceGUI:Create("HekiliKitInput")
        f:SetLabel("Name")
        for tone, token in pairs({ warning = "advanced", error = "bad" }) do
            f:SetIssue("Odd.", tone)
            input.Fire(f.frame, "OnEnter")
            assert.are.same({ "Name" .. WHITE, "Odd." .. colour(token) }, C.m.lines, tone)
            input.Fire(f.frame, "OnLeave")
        end
        AceGUI:Release(f)
    end)

    it("a dialog's buttons say why: the caller's reason, else the read-only notice; a prompt's, its message", function()
        local host, bad = C.host(800, 600), colour("bad")
        local function lines(dlg, i)
            C.m.lines = {}
            input.Fire(dlg.buttons[i].widget.button.frame, "OnEnter")
            input.Fire(dlg.buttons[i].widget.button.frame, "OnLeave")
            return C.m.lines
        end
        local dlg = K.Dialog.Open({
            parent = host,
            buttons = {
                { key = "ok", text = "Accept", tip = "Keep it", accept = true, disabled = true, reason = "Name it." },
                { key = "cancel", text = "Cancel" },
            },
        })
        assert.are.same({ "Keep it" .. WHITE, "Name it." .. bad }, lines(dlg, 1))
        dlg:SetReadOnly(true, "In combat.")
        assert.are.same({ "Keep it" .. WHITE, "Name it." .. bad }, lines(dlg, 1))
        dlg:SetButton("ok", { disabled = false })
        assert.are.same({ "Keep it" .. WHITE, "In combat." .. bad }, lines(dlg, 1))
        assert.are.same({}, lines(dlg, 2)) -- it still cancels
        dlg:SetReadOnly(true, { text = "Busy.", tone = "warning" })
        assert.are.same({ "Keep it" .. WHITE, "Busy." .. bad }, lines(dlg, 1))
        dlg:SetReadOnly(false)
        assert.are.same({ "Keep it" .. WHITE }, lines(dlg, 1))
        dlg:SetButton("ok", { disabled = true, reason = "Name it." })
        dlg:SetButton("ok", { disabled = true }) -- as SetDisabled: no word, no old one
        assert.are.same({ "Keep it" .. WHITE }, lines(dlg, 1))
        dlg:SetButton("ok", { tip = "Save it" })
        dlg:SetButton("ok", { disabled = false }) -- a key left out stays
        assert.are.same({ "Save it" .. WHITE }, lines(dlg, 1))
        dlg:Close()
        dlg = K.Prompt.Open({
            title = "T",
            parent = host,
            input = {
                value = "",
                validate = function(text)
                    return text ~= "", text == "" and "Name it first." or nil
                end,
            },
            choices = { { key = "ok", text = "OK" } },
        })
        assert.are.same({ "Name it first." .. bad }, lines(dlg, 1))
        dlg:Close()
    end)

    it("a field without a name has no empty first line: a reason, an issue, a prompt's box", function()
        local f, bad = AceGUI:Create("HekiliKitInput"), colour("bad")
        local function lines(field)
            C.m.lines = {}
            input.Fire(field.frame, "OnEnter")
            input.Fire(field.frame, "OnLeave")
            return C.m.lines
        end
        f:SetDisabled(true, "Locked.")
        assert.are.same({ "Locked." .. bad }, lines(f))
        f:SetDisabled(false)
        f:SetIssue("Too many.")
        assert.are.same({ "Too many." .. bad }, lines(f))
        AceGUI:Release(f)
        local dlg = K.Prompt.Open({
            title = "T",
            parent = C.host(800, 600),
            input = {
                value = "",
                validate = function()
                    return false, "Name it first."
                end,
            },
            choices = { { key = "ok", text = "OK" } },
        })
        assert.are.same({ "Name it first." .. bad }, lines(dlg.body.children[1]))
        dlg:Close()
    end)

    it("no other code of ours puts words in the game's tooltip (UI.lua's minimap aside)", function()
        local files = { "Options/SettingsPageView.lua", "Options/CdmPanelView.lua" }
        local kit = assert(io.popen("find src/Hekili/UI/Kit -name '*.lua' ! -name Tooltip.lua"))
        for path in kit:lines() do
            files[#files + 1] = path:sub(#"src/Hekili/" + 1)
        end
        kit:close()
        assert.is_true(#files > 2)
        for _, file in ipairs(files) do
            local f = assert(io.open("src/Hekili/" .. file, "r"))
            assert.is_nil(f:read("*a"):find("GameTooltip", 1, true), file)
            f:close()
        end
    end)
end)
