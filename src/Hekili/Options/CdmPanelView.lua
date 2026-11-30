local addon, ns = ...
-- Options/CdmPanelView.lua (lane SET-F): the Cooldown Manager panel drawn with the UI kit. A header with the layout's
-- state on a status pill, a Layout card (the mode's words, the arrange / reload / restore buttons, the combat line),
-- and a card with every aura switch as a check-box grid with a search and an On a bar filter. It is driven by today's
-- `cdm` option entries (Options.lua): the switches are the list Hekili:EmbedCdmOptions builds (ns.CdmPanel.Items),
-- written through the same CdmGet/CdmSet (profile.specs[id].cdm[key]), and the buttons are the old entries' own name,
-- desc, hidden, disabled, confirm and func, so the saved keys and the combat rules are the same. Hosted as one
-- AceConfig description leaf (dialogControl HekiliCdmPanel, review 3.1); every old entry stays in the table, hidden
-- while the page shows. Hekili.cdmPanelOff (a session-only debug switch, never documented) shows the old panel again.
-- A switch, the search, the filter and Reset change the page in place; a button or a combat edge draws the page again
-- in place; a mode change rebuilds the window (CdmRefresh's NotifyChange). Plain frames only: nothing protected.

local K = ns.UIKit
local AceGUI = LibStub("AceGUI-3.0")
local Hekili = _G[addon]
local L = ns.L
local InCombatLockdown = ns.Facade.InCombatLockdown
local GameTooltip = GameTooltip

local pairs, ipairs, type, next, pcall, format = pairs, ipairs, type, next, pcall, string.format

local C = {}
ns.CdmPage = C

local filter = { query = "", segment = "all" } -- the grid's filter, kept across the window's rebuilds
local live = setmetatable({}, { __mode = "k" }) -- the pages on screen

--- The status pill's text and colour token for the managed layout's mode and reason (CdmLayout.Mode) and combat.
function C.Status(mode, why, combat)
    if combat then
        return L["In combat"], "advanced"
    elseif mode == "pending" then
        return why == "checking" and L["Checking layout"] or L["Reload pending"], "advanced"
    elseif mode == "managed" then
        return L["Managed by Hekili"], "good"
    end
    return L["Your layout"], "dim"
end

local function val(v)
    if type(v) == "function" then
        return v()
    end
    return v
end

local function tip(w, title, text)
    w:SetCallback("OnEnter", function()
        GameTooltip:SetOwner(w.frame, "ANCHOR_TOPRIGHT")
        GameTooltip:SetText(title, 1, 1, 1, 1, true)
        GameTooltip:AddLine(text, 1, 0.82, 0, true)
        GameTooltip:Show()
    end)
    w:SetCallback("OnLeave", function()
        if GameTooltip:GetOwner() == w.frame then
            GameTooltip:Hide()
        end
    end)
end

local function report(ok, err)
    if not ok then
        geterrorhandler()(err)
    end
end

local function run(page, old)
    report(pcall(old.func))
    if live[page] then
        C.Render(page) -- a refusal changes no mode, so no rebuild comes: the card's words follow here
    end
end

-- over the options window (FULLSCREEN_DIALOG, SetToplevel: a click raises it): TOOLTIP, as AceConfigDialog's own popup;
-- StaticPopup_Show puts DIALOG back on each show
local function overOptions(dialog)
    dialog:SetFrameStrata("TOOLTIP")
    dialog:SetFrameLevel(3000)
end

-- an old execute entry's click: its confirm first (AceConfigDialog asked the same), nothing written before accept
local function click(page, old)
    local ask = val(old.confirm)
    if type(ask) == "string" and StaticPopup_Show then
        StaticPopupDialogs.HEKILI_CDM_CONFIRM = StaticPopupDialogs.HEKILI_CDM_CONFIRM
            or {
                text = "%s",
                timeout = 0,
                whileDead = true,
                hideOnEscape = true,
                preferredIndex = 3,
                OnShow = overOptions,
            }
        local d = StaticPopupDialogs.HEKILI_CDM_CONFIRM
        d.button1, d.button2 = ACCEPT, CANCEL
        d.OnAccept = function()
            run(page, old)
        end
        StaticPopup_Show("HEKILI_CDM_CONFIRM", ask)
        return
    end
    run(page, old)
end

local function text(parent, s, color)
    local t = AceGUI:Create("HekiliKitText")
    t:SetText(s)
    if color then
        t:SetColor(color)
    end
    parent:AddChild(t)
    return t
end

local SEGMENTS -- built once the locale is in (first render)

local function segments()
    SEGMENTS = SEGMENTS
        or {
            { key = "all", text = L["All"] },
            {
                key = "bar",
                text = L["On a bar"],
                match = function(item)
                    return item.onBar
                end,
            },
            {
                key = "off",
                text = L["Not on a bar"],
                match = function(item)
                    return not item.onBar
                end,
            },
        }
    return SEGMENTS
end

-- any saved switch away from its default (Reset has something to do)
local function changed()
    local spec = Hekili.Engine.Output.status.specID
    local sp = spec and Hekili.DB.profile.specs[spec]
    if type(sp) ~= "table" or type(sp.cdm) ~= "table" then
        return false
    end
    for k, v in pairs(sp.cdm) do
        if v ~= ns.CdmPanel.Default(k) then
            return true
        end
    end
    return false
end

local function layoutCard(page, panel, combat)
    local P, m = ns.CdmPanel, panel.args.managed.args
    local card = AceGUI:Create("HekiliKitCard")
    card:SetTitle(L["Layout"])
    card:SetStyle({ columns = 1 })
    local mode = P.ModeText()
    if mode ~= "" then
        text(card, mode)
    end
    if combat then
        text(card, L["Changes apply after combat."], "advanced")
    end
    local row = AceGUI:Create("HekiliKitRow")
    row:SetStyle({ justify = "start", wrap = true })
    for _, key in ipairs({ "arrange", "reload", "restore" }) do
        local old = m[key]
        if not val(old.hidden) then
            local b = AceGUI:Create("HekiliKitButton")
            local name = val(old.name)
            b:SetText(name)
            b:SetDisabled(val(old.disabled) and true or false)
            local desc = key == "arrange" and (m.about.name .. "\n\n" .. old.desc) or old.desc -- the explanation
            if desc then
                tip(b, name, desc)
            end
            b:SetCallback("OnClick", function()
                click(page, old)
            end)
            row:AddChild(b)
        end
    end
    if #row.children > 0 then
        card:AddChild(row)
    else
        AceGUI:Release(row)
    end
    return card
end

local function aurasCard(page, panel)
    local P = ns.CdmPanel
    local card = AceGUI:Create("HekiliKitCard")
    card:SetTitle(L["Auras Hekili reads"])
    card:SetBlurb(L["Turn one off and Hekili ignores it."])
    card:SetStyle({ columns = 1 })
    local reset = AceGUI:Create("HekiliKitIcon") -- the settings cards' reset icon (the old pages' reload icon)
    reset:SetIcon("UI-RefreshButton", 16)
    reset:SetDisabled(not changed())
    local title = L["Auras Hekili reads"]
    tip(reset, format(L["Reset %s to defaults"], title), L["Turn one off and Hekili ignores it."])
    page.resetButton = reset
    card:SetAction(reset)

    local items = {}
    for i, it in ipairs(P.Items()) do
        items[i] = {
            key = it.key,
            text = it.text,
            icon = it.icon,
            onBar = it.onBar,
            tooltip = it.tooltip,
            color = it.onBar and "gold" or "dim",
            value = P.Get(it.key) and true or false,
        }
    end
    local grid = AceGUI:Create("HekiliCheckGrid")
    grid:SetSearch(L["Search auras"])
    grid:SetSegments(segments(), filter.segment)
    grid:SetCountFormat(L["%d of %d read by Hekili"])
    grid:SetNote(L["|cffffd100Gold|r: on a bar   |cffa19d92Grey|r: not on a bar"])
    grid:SetEmptyText(L["No aura matches."])
    grid:SetItems(items)
    grid:SetFilter(filter.query, filter.segment)
    grid:SetCallback("OnFilterChanged", function(_, _, query, segment)
        filter.query, filter.segment = query, segment
    end)
    grid:SetCallback("OnValueChanged", function(_, _, key, v)
        report(pcall(P.Set, key, v))
        grid:SetItemValue(key, P.Get(key) and true or false)
        reset:SetDisabled(not changed())
    end)
    reset:SetCallback("OnClick", function()
        report(pcall(panel.args.reset.func))
        for _, item in ipairs(items) do
            grid:SetItemValue(item.key, P.Get(item.key) and true or false)
        end
        reset:SetDisabled(not changed())
    end)
    card:AddChild(grid)
    return card
end

--- Draws the panel on `page` (a HekiliCdmPanel) from the options group C.panel; one layout.
function C.Render(page)
    local panel = C.panel
    if not panel then
        return
    end
    local combat = InCombatLockdown() and true or false
    page:PauseLayout()
    page:ReleaseChildren()
    page.resetButton = nil

    local head = AceGUI:Create("HekiliKitRow")
    local title = text(head, L["Cooldown Manager"], "gold")
    title:SetFontObject("GameFontNormalLarge")
    local pill = AceGUI:Create("HekiliStatus")
    local mode, why = ns.CdmLayout.Mode()
    local status, color = C.Status(mode, why, combat)
    pill:SetText(status)
    pill:SetColor(color)
    -- what the panel and the managed layout are about (the intro's grey in the dim token, as the grid's legend)
    local intro = panel.args.intro.name:gsub("|cff808080", "|cffa19d92")
    tip(pill, status, intro .. "\n\n" .. panel.args.managed.args.about.name)
    head:AddChild(pill)
    page:AddChild(head)

    local state = panel.args.state.name -- off, or not available (Hekili:EmbedCdmOptions)
    if type(state) == "string" and state ~= "" then
        text(page, state, "advanced")
    end
    page:AddChild(layoutCard(page, panel, combat))
    if #ns.CdmPanel.Items() > 0 then
        page:AddChild(aurasCard(page, panel))
    end
    page:ResumeLayout()
    K.RequestLayout(page)
    live[page] = true
end

AceGUI:RegisterWidgetType("HekiliCdmPanel", function()
    return K.NewContainer("HekiliCdmPanel", "container", { layout = "stack", gap = "l", background = false }, {
        OnAcquire = function(self)
            self:KitAcquire()
            self.resetButton = nil
        end,
        OnRelease = function(self)
            self:KitRelease()
            live[self] = nil
            self.resetButton = nil
        end,
        SetText = function() end, -- the description leaf's text: the page draws its own
        SetFontObject = function() end,
        SetCustomData = function(self)
            C.Render(self)
        end,
    })
end, 1)

-- Combat edges while the window is open: the pill, the combat line and the buttons follow (no protected call).
local function redraw()
    for page in pairs(live) do
        C.Render(page)
    end
end
-- One frame later: the client's lockdown starts after PLAYER_REGEN_DISABLED is delivered, so InCombatLockdown (the
-- pill, the buttons' `disabled`) reads true only from the next frame.
local function redrawSoon()
    if next(live) then
        C_Timer.After(0, redraw)
    end
end
ns.RegisterEvent("PLAYER_REGEN_DISABLED", redrawSoon)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", redrawSoon)

-- The host ---------------------------------------------------------------------------------------------------------

local function off()
    return Hekili.cdmPanelOff == true
end

local wrapped = setmetatable({}, { __mode = "k" })

--- Puts the page on the Cooldown Manager group `panel` (Hekili:EmbedCdmOptions, each open): one description leaf;
--- every old entry hidden while the page shows (`hidden` is inherited: a wrapped group's children follow it).
function C.Host(panel)
    C.panel = panel
    if panel.args.page then
        return
    end
    for _, o in pairs(panel.args) do
        if not wrapped[o] then
            wrapped[o] = true
            local h = o.hidden -- nil or a function reading info.option (items, state): `...` passes through
            o.hidden = function(...)
                if not off() then
                    return true
                end
                if type(h) == "function" then
                    return h(...)
                end
                return h
            end
        end
    end
    panel.args.page = {
        type = "description",
        name = "",
        order = 0,
        width = "full",
        dialogControl = "HekiliCdmPanel",
        arg = "cdm",
        hidden = off,
    }
end
