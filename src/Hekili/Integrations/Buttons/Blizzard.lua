local _, ns = ...
-- Integrations/Buttons/Blizzard.lua: Blizzard's eight keyboard bars as a button provider, written as any addon would
-- write one (the public call; game reads through ns.Facade). Two kinds of entry, as the inherited readers had: each
-- bar frame glows by the action it holds now, and each action slot 1-180 takes the key of its bar's binding command on
-- its page (slots 73-144: the form and stance pages 7-12, pressed through ACTIONBUTTON1-12).

local Facade = ns.Facade
local GetBindingKey = Facade.GetBindingKey

-- The action slot a button holds now: a LibActionButton bar's state action, else Blizzard's `action`.
local function slotOf(b)
    local s = b._state_action
    if type(s) ~= "number" then
        s = b.action
    end
    return s
end

local FRAMES = {}
for _, prefix in ipairs({
    "ActionButton",
    "MultiBarBottomLeftButton",
    "MultiBarBottomRightButton",
    "MultiBarRightButton",
    "MultiBarLeftButton",
    "MultiBar5Button",
    "MultiBar6Button",
    "MultiBar7Button",
}) do
    for i = 1, 12 do
        FRAMES[#FRAMES + 1] = prefix .. i
    end
end

-- page -> its binding command's prefix; slot = ( page - 1 ) * 12 + button
local PAGE_COMMAND = {
    "ACTIONBUTTON",
    "ACTIONBUTTON",
    "MULTIACTIONBAR3BUTTON",
    "MULTIACTIONBAR4BUTTON",
    "MULTIACTIONBAR2BUTTON",
    "MULTIACTIONBAR1BUTTON",
    "ACTIONBUTTON",
    "ACTIONBUTTON",
    "ACTIONBUTTON",
    "ACTIONBUTTON",
    "ACTIONBUTTON",
    "ACTIONBUTTON",
    "MULTIACTIONBAR5BUTTON",
    "MULTIACTIONBAR6BUTTON",
    "MULTIACTIONBAR7BUTTON",
}
local COMMAND, PAGE = {}, {}
for page, prefix in ipairs(PAGE_COMMAND) do
    for b = 1, 12 do
        COMMAND[(page - 1) * 12 + b] = prefix .. b
        PAGE[(page - 1) * 12 + b] = page
    end
end

Hekili:RegisterButtonProvider("Blizzard", {
    api = 1,
    priority = 0, -- under every bar addon: a slot an addon bar binds keeps Blizzard's key out
    Scan = function(add)
        for i = 1, #FRAMES do
            local b = rawget(_G, FRAMES[i])
            if b then
                add(b, "action", slotOf(b))
            end
        end
        for slot = 1, 180 do
            local key = GetBindingKey(COMMAND[slot])
            if key then
                add(nil, "action", slot, key, PAGE[slot])
            end
        end
    end,
})

local function changed()
    Hekili:ButtonsChanged()
end
for _, event in ipairs({
    "ACTIONBAR_SLOT_CHANGED",
    "ACTIONBAR_PAGE_CHANGED",
    "ACTIONBAR_SHOWGRID",
    "ACTIONBAR_HIDEGRID",
    "UPDATE_BONUS_ACTIONBAR",
    "UPDATE_OVERRIDE_ACTIONBAR",
    "UPDATE_VEHICLE_ACTIONBAR",
    "UPDATE_SHAPESHIFT_FORM",
    "UPDATE_MACROS",
    "UPDATE_BINDINGS",
}) do
    ns.RegisterEvent(event, changed)
end
