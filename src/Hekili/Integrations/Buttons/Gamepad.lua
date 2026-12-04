local _, ns = ...
-- Integrations/Buttons/Gamepad.lua: Forever's native gamepad bars (Blizzard_GamepadActionBars) as a button provider:
-- each button under GamepadMainActionBarFrame.PageUnit (bars, then buttons, three levels down) glows by the action it
-- holds now. shortcut: glow only; their keys are still read in Engine/Sim/Events.lua (Pad.Read) until lane EXT-2
-- moves them here.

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

Hekili:RegisterButtonProvider("Gamepad", {
    api = 1,
    priority = 0,
    Scan = function(add)
        local pad = rawget(_G, "GamepadMainActionBarFrame")
        local unit = pad and pad.PageUnit
        if unit and unit.GetChildren then
            walk(add, 3, unit:GetChildren())
        end
    end,
})

local function changed()
    Hekili:ButtonsChanged()
end
for _, event in ipairs({ "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR" }) do
    ns.RegisterEvent(event, changed)
end
