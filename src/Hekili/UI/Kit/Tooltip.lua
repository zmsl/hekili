local _, ns = ...
-- UI/Kit/Tooltip.lua (K0b item 4, owner 2026-12-21): the kit's one tooltip, in the game's GameTooltip: for the game's own
-- spells and items, for help text, and for both together. K.ShowTip shows it, K.HideTip hides it, K.Tip wires both to a
-- kit control's hover; nothing else in the kit touches GameTooltip.
-- An entry is a text, or { spell | item (an id from our own data, never one the client answered with), title, full (a text
-- the control cut), text, issue, warning (true: the issue is only one), footer }, all optional, its texts with tokens.

local K = ns.UIKit
local Resolve, Facade = K.Resolve, ns.Facade
local GameTooltip = GameTooltip
local type, pairs = type, pairs

local open = {} -- the tooltip we showed last: frame, entry, reason, game (asked for a spell or an item)
local events -- hears the game's data arrive; made for the first spell or item
local filled -- it has a line already

-- The tooltip line given the small font (the "Default (x)" footer, owner 11-30): the shared GameTooltip keeps a
-- line's font, so it goes back to the tooltip's own when the tooltip hides or is shown again.
local smallLine, hooked
local function restoreLine()
    if smallLine then
        smallLine:SetFontObject(GameTooltipText)
        smallLine = nil
    end
end

local function shrinkLast()
    local n = GameTooltip:NumLines()
    local fs = not Facade.issecretvalue(n) and _G[(GameTooltip:GetName() or "GameTooltip") .. "TextLeft" .. n]
    if fs and GameTooltipTextSmall then
        fs:SetFontObject(GameTooltipTextSmall)
        smallLine = fs
        if not hooked then
            hooked = true
            GameTooltip:HookScript("OnHide", restoreLine)
        end
    end
end

--- Data came late, a name of ours or the game's own: the same entry again, while its owner still has the tooltip.
function open.OnTokenData()
    if open.frame and GameTooltip:GetOwner() == open.frame and GameTooltip:IsShown() then
        K.ShowTip(open.frame, open.entry, open.reason)
    end
end

local function line(text, r, g, b)
    if not text then
        return
    end
    text = (Resolve(text, open)) -- a name still on its way: open:OnTokenData
    if filled then
        GameTooltip:AddLine(text, r, g, b, true)
    else
        GameTooltip:SetText(text, r, g, b, 1, true)
        filled = true
    end
end

local function tinted(text, token)
    local c = K.Color(token)
    line(text, c[1], c[2], c[3])
end

-- When a spell's or item's data arrives the game rebuilds its tooltip from that data alone, which would drop our lines;
-- an owner with an UpdateTooltip gets that called instead (Blizzard's GameTooltip_OnUpdate). So ours does nothing, and
-- the event shows the whole entry again.
local function keep() end

local function forget()
    if open.game then
        open.frame.UpdateTooltip = nil
        events:UnregisterEvent("TOOLTIP_DATA_UPDATE")
    end
    K.Unwait(open)
    open.frame, open.entry, open.reason, open.game = nil, nil, nil, nil
end

-- the game's own lines; whether there are any (it hides the tooltip for an id the client does not know)
local function game(frame, e)
    if not (e.spell or e.item) or (e.item and not Facade.C_Item.GetItemInfoInstant(e.item)) then
        return
    end
    if not events then
        events = Facade.CreateFrame("Frame")
        events:SetScript("OnEvent", open.OnTokenData)
    end
    events:RegisterEvent("TOOLTIP_DATA_UPDATE")
    frame.UpdateTooltip, open.game = keep, true
    if e.spell then
        GameTooltip:SetSpellByID(e.spell)
    else
        GameTooltip:SetItemByID(e.item)
    end
    if GameTooltip:IsShown() then
        return true
    end
    GameTooltip:SetOwner(frame, "ANCHOR_TOPRIGHT") -- hidden, it has lost its owner
end

--- The tooltip open on `frame` asks its entry again (a function), when what it tells may be another.
function K.RefreshTip(frame)
    if open.frame == frame then
        open.OnTokenData()
    end
end

--- Shows `entry` (a function: what it returns) as the tooltip of `frame`: the game's lines for its spell or item, then our help under them; the title
--- only where the game gave no lines. `reason`: why the control is off. Nothing to say: no tooltip.
function K.ShowTip(frame, entry, reason)
    if not (entry or reason) then
        return
    end
    forget()
    restoreLine()
    local e = entry
    if type(e) == "function" then
        e = e()
    end
    e = type(e) == "table" and e or { title = e }
    GameTooltip:SetOwner(frame, "ANCHOR_TOPRIGHT")
    open.frame, open.entry, open.reason = frame, entry, reason
    filled = game(frame, e)
    if not filled then
        line(e.title, 1, 1, 1)
    end
    line(e.full, 1, 1, 1)
    line(e.text, 1, 0.82, 0)
    tinted(e.issue, e.warning and "advanced" or "bad")
    tinted(reason, "bad")
    if e.footer then
        local under = filled
        tinted(e.footer, "dim")
        if under then -- the first line has a font of its own
            shrinkLast()
        end
    end
    if filled then
        GameTooltip:Show()
    else
        K.HideTip(frame)
    end
end

--- The entry `tip` (a table, a text or nil; it stays the caller's) with `full`, a text its control cut.
function K.CutTip(tip, full)
    local e = { full = full }
    for k, v in pairs(type(tip) == "table" and tip or { text = tip }) do
        e[k] = v
    end
    return e
end

--- Hides the tooltip if it is `frame`'s.
function K.HideTip(frame)
    if open.frame == frame then
        forget()
    end
    if GameTooltip:GetOwner() == frame then
        GameTooltip:Hide()
    end
end

--- Keeps why kit control `w` is off, for its tooltip (each SetDisabled(on, reason) calls it): on, or off with no reason
--- given, it forgets the old one. A tooltip open on `w` would go on saying it, so that one closes.
function K.SetReason(w, disabled, reason)
    reason = disabled and reason or nil
    if w.reason ~= reason then
        w.reason = reason
        K.HideTip(w.frame)
    end
end

--- The tooltip of a kit control: the entry `tip` (nil: nothing); under it, or alone, why the control is off.
function K.Tip(w, tip)
    w:SetCallback("OnEnter", function()
        K.ShowTip(w.frame, tip, w.reason)
    end)
    w:SetCallback("OnLeave", function()
        K.HideTip(w.frame)
    end)
end
