local _, ns = ...
-- Integrations/Buttons/ConsolePort.lua: the ConsolePort addon's controller bindings as a button provider: "console"
-- bindings, ConsolePort's own button textures, which Hekili draws as given (sized by the display's zoom) while the
-- player keeps "Use ConsolePort Buttons" on. Two sources: the action slots 1-180, each through ConsolePort's binding
-- for it, and ConsolePort's own gamepad bars (Camelot; slots 185+). Registered always; a Scan without ConsolePort
-- loaded adds nothing.

local Facade = ns.Facade
local GetActionInfo = Facade.GetActionInfo
local ceil = math.ceil

local cp, add -- this scan's ConsolePort and add

-- ConsolePort's current bindings, read once per scan: binding id -> button and modifier (what GetCurrentBindingOwner
-- rebuilds on every call).
local cpKey, cpMod = {}, {}

local function readBindings()
    wipe(cpKey)
    wipe(cpMod)
    for key, set in pairs(cp:GetCurrentBindings()) do
        for mod, binding in pairs(set) do
            cpKey[binding], cpMod[binding] = key, mod
        end
    end
end

local function store(page, binding, slot)
    local key = cpKey[binding]
    if key then
        add(nil, "action", slot, cp:GetFormattedButtonCombination(key, cpMod[binding]), page, "console")
    end
end

-- The player's error handler hears the first failure of a guarded ConsolePort call; later ones stay quiet.
local reported = false

local function guard(fn)
    local ok, err = pcall(fn)
    if not ok and not reported then
        reported = true
        geterrorhandler()(err)
    end
    return ok
end

-- ConsolePort on Camelot keeps its own gamepad bars (slots 185+, bindings "CLICK ConsolePortGamepadBar<n>Slot<i>"). The
-- constants and paging come from its data (ConsolePort:GetData().Actionbar, Model/Game/Actionbar.lua), so a change there
-- follows.
local cpAb, cpGp, cpPaged, cpPage

local function model()
    cpAb = cp:GetData().Actionbar
    cpGp = cpAb and cpAb.Gamepad
    return cpGp ~= nil
end

local function readSlot(slot)
    local action, id = GetActionInfo(slot)
    if action and id then
        local barID, index = cpAb:GetFormattedIDs(slot)
        -- the shown page presses through the paged widget; the paged bar's own slots are on screen only while no other page replaces them
        local widget = barID == cpPage and cpPaged or barID
        if barID ~= cpPaged or cpPage == cpPaged then
            store(1, cpGp.Format:format(widget - cpGp.BarOffset, index), slot)
        end
    end
end

local function readGamepad()
    local first = cpGp.First
    cpPaged, cpPage = cpAb:GetGamepadPagedBar(), cpAb:GetGamepadPage()

    -- later keys replace earlier ones: the other bars last-to-first (the earlier bar wins), then the page the player sees
    -- now, last-to-first, so it wins over every other bar
    for slot = first + cpGp.Width * cpGp.Bars - 1, first, -1 do
        if cpAb:GetFormattedIDs(slot) ~= cpPage then
            readSlot(slot)
        end
    end

    local shown = first + (cpPage - cpGp.BarOffset - 1) * cpGp.Width
    for slot = shown + cpGp.Width - 1, shown, -1 do
        readSlot(slot)
    end
end

local function readSlots()
    for i = 1, 180 do
        local action, id = GetActionInfo(i)
        if action and id then
            store(ceil(i / 12), cp:GetActionBinding(i), i)
        end
    end
end

Hekili:RegisterButtonProvider("ConsolePort", {
    api = 1,
    priority = 0,
    Scan = function(a)
        cp = rawget(_G, "ConsolePort")
        if not cp then
            return
        end
        add = a
        local gamepad = guard(model) and cpGp ~= nil
        if guard(readBindings) then
            guard(readSlots)
            if gamepad then
                guard(readGamepad)
            end
        end
        cp, add = nil, nil
    end,
})

local function changed()
    Hekili:ButtonsChanged()
end
for _, event in ipairs({
    "UPDATE_BINDINGS",
    "UPDATE_OVERRIDE_ACTIONBAR", -- the pages ConsolePort's paged widget follows
    "UPDATE_BONUS_ACTIONBAR",
    "ACTIONBAR_SLOT_CHANGED",
    "ACTIONBAR_PAGE_CHANGED",
}) do
    ns.RegisterEvent(event, changed)
end
