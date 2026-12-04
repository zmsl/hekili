local _, ns = ...
-- Integrations/Buttons/Dominos.lua: Dominos' bars (DominosFrame1-14, some may not exist) as a button provider. Each
-- button glows by its action; with Dominos loaded, a button's key is its slot's Blizzard binding command where Dominos
-- shares it, else the button's own click binding, on the Dominos bar's page.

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

-- action slot -> the Blizzard command Dominos binds it through; a slot not listed uses the button's own HOTKEY click
local SHARED = {}
for _, r in ipairs({
    { 1, "ACTIONBUTTON" },
    { 25, "MULTIACTIONBAR3BUTTON" },
    { 37, "MULTIACTIONBAR4BUTTON" },
    { 49, "MULTIACTIONBAR2BUTTON" },
    { 61, "MULTIACTIONBAR1BUTTON" },
    { 133, "MULTIACTIONBAR5BUTTON" },
    { 145, "MULTIACTIONBAR6BUTTON" },
    { 157, "MULTIACTIONBAR7BUTTON" },
}) do
    for b = 1, 12 do
        SHARED[r[1] + b - 1] = r[2] .. b
    end
end
local FRAMES = {}
for i = 1, 14 do
    FRAMES[i] = "DominosFrame" .. i
end
local click = setmetatable({}, { __mode = "k" }) -- button -> its click command, built once

local function command(btn, action)
    if action > 168 then
        return
    end -- no binding Dominos reads
    local c = SHARED[action] or click[btn]
    if not c then
        c = "CLICK " .. btn:GetName() .. ":HOTKEY"
        click[btn] = c
    end
    return c
end

Hekili:RegisterButtonProvider("Dominos", {
    api = 1,
    Scan = function(add)
        local loaded = Facade.C_AddOns.IsAddOnLoaded("Dominos")
        for i = 1, 14 do
            local bar = rawget(_G, FRAMES[i])
            local buttons = bar and bar.buttons
            if buttons then
                for b = 1, 12 do
                    local btn = buttons[b]
                    if btn then
                        add(btn, "action", slotOf(btn))
                        local action = btn.action
                        local cmd = loaded and action and command(btn, action)
                        local key = cmd and GetBindingKey(cmd)
                        if key then
                            add(nil, "action", action, key, i)
                        end
                    end
                end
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
