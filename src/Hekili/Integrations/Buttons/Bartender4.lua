local _, ns = ...
-- Integrations/Buttons/Bartender4.lua: Bartender4's bars as a button provider. Each BT4Button glows by its state
-- action; with Bartender4 loaded, BT4Button<i>'s click binding is slot i's key on page ceil(i/12).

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

local FRAMES, COMMAND = {}, {}
for i = 1, 180 do
    FRAMES[i] = "BT4Button" .. i
    COMMAND[i] = "CLICK BT4Button" .. i .. ":Keybind"
end

Hekili:RegisterButtonProvider("Bartender4", {
    api = 1,
    Scan = function(add)
        for i = 1, 180 do
            local b = rawget(_G, FRAMES[i])
            if b then
                add(b, "action", slotOf(b))
            end
        end
        if not rawget(_G, "Bartender4") then
            return
        end
        for i = 1, 180 do
            local key = GetBindingKey(COMMAND[i])
            if key then
                add(nil, "action", i, key, math.ceil(i / 12))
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
    "UPDATE_BONUS_ACTIONBAR",
    "UPDATE_BINDINGS",
}) do
    ns.RegisterEvent(event, changed)
end
