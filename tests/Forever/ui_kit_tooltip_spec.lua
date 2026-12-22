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

    it("help alone: title, text, the cut text, the issue, why it is off, the dim last line, in this order", function()
        local f = C.host(10, 10)
        K.ShowTip(f, FULL, "Locked.")
        assert.are.same({ f, "ANCHOR_TOPRIGHT", true }, { C.m.owner, C.m.anchor, C.m.shown })
        assert.are.same({
            "Title <spell 6603>" .. WHITE,
            "Help" .. GOLD,
            "The whole name" .. WHITE,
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
            "Help" .. GOLD,
            "The whole name" .. WHITE,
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
    end)

    it("K.Tip shows an entry, or what a function gives at that moment, and the release takes it away", function()
        local b = AceGUI:Create("HekiliKitButton")
        local now = { spell = SPELL }
        K.Tip(b, function()
            return now
        end)
        input.Fire(b.button.frame, "OnEnter")
        assert.are.same({ b.frame, "game: Attack" }, { C.m.owner, C.m.lines[1] })
        input.Fire(b.button.frame, "OnLeave")
        assert.is_false(C.m.shown)
        now = nil
        input.Fire(b.button.frame, "OnEnter")
        assert.is_false(C.m.shown)
        K.Tip(b, { title = "T", text = "Help" })
        input.Fire(b.button.frame, "OnEnter")
        assert.are.same({ "T" .. WHITE, "Help" .. GOLD }, C.m.lines)
        AceGUI:Release(b)
        assert.is_false(C.m.shown)
    end)

    it("no other code of ours puts words in the game's tooltip (UI.lua's minimap aside)", function()
        for _, file in ipairs({
            "UI/Kit/Kit.lua",
            "UI/Kit/Controls.lua",
            "UI/Kit/Fields.lua",
            "UI/Kit/Dialog.lua",
            "UI/Kit/Gallery.lua",
            "Options/SettingsPageView.lua",
            "Options/CdmPanelView.lua",
        }) do
            local f = assert(io.open("src/Hekili/" .. file, "r"))
            assert.is_nil(f:read("*a"):find("GameTooltip", 1, true), file)
            f:close()
        end
    end)
end)
