local _, ns = ...
-- Integrations/Buttons/Gamepad.lua: Forever's native gamepad bars (Blizzard_GamepadActionBars) as a button provider.
-- Each button under GamepadMainActionBarFrame.PageUnit (bars, then buttons, three levels down) glows by the action it
-- holds now, and each storage slot of the three standard pages (181 up) takes its button's key and its bar's modifiers
-- as a "pad" binding: the key names, which Hekili draws as the controller's pictures.

local Facade = ns.Facade
local GetBindingKey, GetCVar = Facade.GetBindingKey, Facade.GetCVar
local C_ActionBar, C_GamepadUI = Facade.C_ActionBar, Facade.C_GamepadUI
local floor = math.floor

-- A page holds 28 storage slots: offsets 0-3 the top bar's d-pad, 4-11 the left bar, 12-19 the right, 20-27 the
-- bottom; positions 1-8 are GAMEPADACTIONBUTTON1-8.
local PAGE_SIZE, PAGES = 28, 3
local BARS = { Top = 1, Left = 2, Right = 3, Bottom = 4 }

-- Frames holding a numeric `action` under `...`, down `depth` levels.
local function walk(add, depth, ...)
    for i = 1, select("#", ...) do
        local f = select(i, ...)
        if type(f.action) == "number" then
            add(f, "action", f.action)
        elseif depth > 0 and f.GetChildren then
            walk(add, depth - 1, f:GetChildren())
        end
    end
end

-- Gamepad mode binds its buttons as override bindings: a plain read can answer nil (owner, in game 2026-11-10); read
-- them as Blizzard does (Blizzard_GamepadActionBars/ActionBarEditFrame.lua:101), the plain binding as a fallback.
local function padKey(command)
    return GetBindingKey(command, 1) or GetBindingKey(command)
end

-- The bar the active form bar replaces (page, bar), or nil for None / an unknown value.
local function stanceOverride()
    local E = Enum and Enum.GamepadStanceBarOverride
    local v = tonumber(GetCVar("GamepadStanceBarOverride"))
    if not E or not v then
        return
    end
    for name, n in pairs(E) do
        if n == v then
            local page, bar = name:match("^Page(%d)(%a+)Bar$")
            bar = bar and BARS[bar]
            if bar then
                return tonumber(page), bar
            end
        end
    end
end

-- ConsolePort's gamepad model reuses slots 185+ with its own layout: these keys would name the wrong buttons there.
local function consolePortBars(cp)
    local ab = cp:GetData().Actionbar
    return ab and ab.Gamepad
end

local mods, buttons = {}, {} -- by bar: the modifiers' key names, each followed by a space; by position: the key

local function keys(add)
    local first = C_GamepadUI.GetFirstGamepadActionStorageSlotIndex()
    if not first then
        return
    end
    local cp = rawget(_G, "ConsolePort")
    if cp then
        local ok, bars = pcall(consolePortBars, cp)
        if ok and bars ~= nil then
            return
        end
    end

    -- the modifiers' keys are read now, never named here
    local left, right = padKey("GAMEPADLEFTMOD"), padKey("GAMEPADRIGHTMOD")
    mods[1] = ""
    mods[2] = left and left .. " "
    mods[3] = right and right .. " "
    mods[4] = left and right and left .. " " .. right .. " "
    for pos = 1, 8 do
        buttons[pos] = padKey("GAMEPADACTIONBUTTON" .. pos)
    end

    -- the form bar replaces one bar while it shows: its 8 slots take that bar's modifiers, the bar's own are not offered
    local formBase, fpage, fbar
    if C_ActionBar.HasBonusActionBar() then
        formBase = C_GamepadUI.GetFirstGamepadActionBarStorageSlotIndexForActiveStance()
        if formBase then
            fpage, fbar = stanceOverride()
            if not fpage then
                formBase = nil
            end
        end
    end

    for page = 1, PAGES do
        for off = 0, PAGE_SIZE - 1 do
            local bar, pos
            if off < 4 then
                bar, pos = 1, off + 1
            else
                bar, pos = 2 + floor((off - 4) / 8), (off - 4) % 8 + 1
            end
            if not (formBase and page == fpage and bar == fbar) and mods[bar] and buttons[pos] then
                add(nil, "action", first + (page - 1) * PAGE_SIZE + off, mods[bar] .. buttons[pos], page, "pad")
            end
        end
    end

    if formBase then
        for pos = 1, 8 do
            if mods[fbar] and buttons[pos] then
                add(nil, "action", formBase + pos - 1, mods[fbar] .. buttons[pos], fpage, "pad")
            end
        end
    end
end

Hekili:RegisterButtonProvider("Gamepad", {
    api = 1,
    priority = 0,
    Scan = function(add)
        local pad = rawget(_G, "GamepadMainActionBarFrame")
        local unit = pad and pad.PageUnit
        if unit and unit.GetChildren then
            walk(add, 3, unit:GetChildren())
        end
        keys(add)
    end,
})

local function changed()
    Hekili:ButtonsChanged()
end
for _, event in ipairs({
    "ACTIONBAR_SLOT_CHANGED",
    "ACTIONBAR_PAGE_CHANGED",
    "UPDATE_BONUS_ACTIONBAR", -- a form change swaps the form bar
    "UPDATE_BINDINGS", -- the buttons' and modifiers' keys
}) do
    ns.RegisterEvent(event, changed)
end
