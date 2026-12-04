local _, ns = ...
-- Integrations/Buttons/ElvUI.lua: ElvUI's action bars (ElvUI_Bar1-15, 12 buttons each) as a button provider. Each
-- button glows by its state action; with ElvUI loaded and its bars in use, a button's key (its bindstring, else its
-- keyBoundTarget, else its click binding; a disabled bar above 6 presses through ACTIONBUTTON<b>) is its state
-- action's key on the bar's page, and the slot is claimed even with no key.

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

local FRAMES, CLICK, BARS, PLAIN = {}, {}, {}, {}
for bar = 1, 15 do
    BARS[bar] = "ElvUI_Bar" .. bar
    FRAMES[bar], CLICK[bar] = {}, {}
    for b = 1, 12 do
        FRAMES[bar][b] = "ElvUI_Bar" .. bar .. "Button" .. b
        CLICK[bar][b] = "CLICK ElvUI_Bar" .. bar .. "Button" .. b .. ":LeftButton"
    end
end
for b = 1, 12 do
    PLAIN[b] = "ACTIONBUTTON" .. b
end

Hekili:RegisterButtonProvider("ElvUI", {
    api = 1,
    Scan = function(add)
        local keys = rawget(_G, "ElvUI") ~= nil and rawget(_G, "ElvUI_Bar1Button1") ~= nil
        for bar = 1, 15 do
            for b = 1, 12 do
                local btn = rawget(_G, FRAMES[bar][b])
                if btn then
                    add(btn, "action", slotOf(btn))
                    local slot = btn._state_action
                    if keys and type(slot) == "number" then
                        local binding = btn.bindstring or btn.keyBoundTarget or CLICK[bar][b]
                        if bar > 6 then
                            local frame = rawget(_G, BARS[bar])
                            if not frame or not frame.db.enabled then
                                binding = PLAIN[b]
                            end
                        end
                        add(nil, "action", slot, GetBindingKey(binding) or false, bar)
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
