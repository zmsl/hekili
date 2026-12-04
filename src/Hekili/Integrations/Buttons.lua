local _, ns = ...
-- Integrations/Buttons.lua: the public button-provider registry (ext-api-design.md §4 B.1). Any addon that draws
-- action buttons registers a provider: Hekili:RegisterButtonProvider( name, { api = 1, Scan = function( add ) ... end } ).
-- One debounced scan calls each provider's Scan under pcall with one `add( button, kind, id, binding, page, class )`
-- and builds both halves Hekili needs from it: the action bar glow's map (ability key -> buttons, UI/BarGlow.lua) and
-- the keybind table (ns.hotkeys, read by Hekili:GetBindingForAction). Hekili's own bars (Integrations/Buttons/*.lua)
-- register through the same call: no addon name lives here. Nothing runs on the recommendation path.

local L = ns.L
local Facade = ns.Facade
local GetActionInfo = Facade.GetActionInfo
local Abilities = Hekili.Engine.Registry.Abilities

-- The version of the provider contract. An optional argument added to `add` (the 6th, `class`) keeps it: a provider
-- written without it works unchanged.
Hekili.ButtonProviderAPI = 1

local MAX = 16 -- provider slots, as the recommendation listeners'
local DEFAULT_PRIORITY = 50

local Buttons = {
    map = {}, -- ability key -> { n = count, button, ... }; lists reused, a stale tail cleared
    version = 0, -- bumped when a scan changed the map
    consoleBy = nil, -- the provider whose console keys the last keybind scan stored, or nil
    OnScan = nil, -- core's hook after a debounced scan (the glow repaints)
}
ns.Buttons = Buttons

local map, keys = Buttons.map, ns.hotkeys
local providers = { n = 0 } -- { name, impl, priority }, higher priority first, then registration order
local skipped = {} -- provider name -> true while a registered provider replaces it
local claimed = {} -- action slot -> priority of the provider whose key claimed it, this scan
local current -- the provider scanning now
local keybinds -- this scan writes keybinds (a valid spec)
local dirty -- this scan changed the glow map

local function rebuildSkipped()
    wipe(skipped)
    for i = 1, providers.n do
        local r = providers[i].impl.replaces
        if r then
            for _, name in ipairs(r) do
                skipped[name] = true
            end
        end
    end
end

-- A provider registered or removed during a scan (from a Scan) takes effect after it: the scan walks the list.
local scanning = false
local queued = { n = 0 } -- registrations made during the scan
local LISTS = { providers, queued }

local function insert(name, impl, priority)
    local at = providers.n + 1
    while at > 1 and providers[at - 1].priority < priority do
        providers[at] = providers[at - 1]
        at = at - 1
    end
    providers[at] = { name = name, impl = impl, priority = priority }
    providers.n = providers.n + 1
end

-- After a scan: drops the providers removed during it and adds the ones registered during it.
local function applyQueued()
    local changed = queued.n > 0
    for i = providers.n, 1, -1 do
        if providers[i].gone then
            table.remove(providers, i)
            providers.n = providers.n - 1
            changed = true
        end
    end
    for i = 1, queued.n do
        local q = queued[i]
        if not q.gone then
            insert(q.name, q.impl, q.priority)
        end
        queued[i] = nil
    end
    queued.n = 0
    if changed then
        rebuildSkipped()
    end
end

local function put(key, button)
    local list = map[key]
    if not list then
        list = { n = 0 }
        map[key] = list
    end
    local i = list.n + 1
    if list[i] ~= button then
        list[i] = button
        dirty = true
    end
    list.n = i
end

-- The ability key (and registry entry) behind (kind, id), and the (kind, id) the keybind store resolves the same way.
-- A macro slot on Forever answers its spell's id ("macro 778", in game 2026-11-11), so a slot's macro is looked up as
-- an ability first, then as a macro index; a provider's macro (an index or a name) is asked for its own spell, else
-- its item, never looked up as an ability that only shares the number or the name.
local function resolve(kind, id)
    local key, ability
    if kind == "action" then
        kind, id = GetActionInfo(id)
        if not kind or not id then
            return
        end
        key, ability = ns.ResolveAction(kind, id)
    elseif kind == "spell" or kind == "item" then
        key, ability = ns.ResolveAction(kind, id)
    elseif kind ~= "macro" then
        return
    end
    if not key and kind == "macro" then
        local spell = Facade.GetMacroSpell(id)
        if spell then
            kind, id = "spell", spell
        else
            local name, link = Facade.GetMacroItem(id)
            local item = (link or name) and Facade.C_Item.GetItemInfoInstant(link or name)
            if not item then
                return
            end
            kind, id = "item", item
        end
        key, ability = ns.ResolveAction(kind, id)
    end
    if key then
        return key, ability, kind, id
    end
end

-- The keybind table (ns.hotkeys, Hekili.KeybindInfo): ability key -> { upper, lower, console, pad }, each page -> text.
local function entry(key)
    local k = keys[key]
    if not k then
        k = { lower = {}, upper = {}, console = {}, pad = {} }
        keys[key] = k
    end
    return k
end

local function copyPage(from, to, page)
    to.lower[page], to.upper[page] = from.lower[page], from.upper[page]
    to.console[page], to.pad[page] = from.console[page], from.pad[page]
end

-- Stores binding `binding` of key class `class` for ability `key` on `page`, and the page of each of its `bind` aliases.
local function store(page, binding, class, key, ability)
    local k = entry(key)
    if class == "console" then
        k.console[page] = binding:gsub(":%d+:%d+:0:0", ":0:0:0:0")
    elseif class == "pad" then
        k.pad[page] = ns.Gamepad.Text(binding)
    else
        k.upper[page], k.lower[page] = ns.BindingText(binding)
    end
    local bind = ability and ability.bind
    if type(bind) == "table" then
        for _, b in ipairs(bind) do
            copyPage(k, entry(b), page)
        end
    elseif bind then
        copyPage(k, entry(bind), page)
    end
end

-- After every provider: each ability's keys again onto its `bind` aliases (a page an alias's own key took gets the
-- ability's back).
local function copyAliases()
    local abilities = Abilities()
    for key, v in pairs(keys) do
        local ability = abilities[key]
        local bind = ability and ability.bind
        if type(bind) == "table" then
            for _, b in ipairs(bind) do
                local t = entry(b)
                for page in pairs(v.lower) do
                    copyPage(v, t, page)
                end
            end
        elseif bind then
            local t = entry(bind)
            for page in pairs(v.lower) do
                copyPage(v, t, page)
            end
        end
    end
end

local CLASSES = { pad = true, console = true }

--- The one `add` every provider's Scan gets. button: the frame to glow, or nil (binding only); kind, id: "action"
--- and a slot, "spell", "item" or "macro" (other kinds are ignored); binding: the raw key (GetBindingKey's answer),
--- nil for glow only, false to claim the slot with no key; page: the bar page (1-15) for the class page order, nil
--- for 0, "on screen now"; class: nil for a keyboard key, "pad" for gamepad key names separated by spaces, modifiers
--- first ("PADLTRIGGER PAD1", drawn as the controller's pictures), "console" for text drawn as given (a controller
--- addon's button textures). Pad and console bindings neither claim a slot nor lose one to a claim; another class's
--- binding is ignored.
local function add(button, kind, id, binding, page, class)
    if not current then
        return -- kept and called after its Scan returned
    end
    if button ~= nil and type(button) ~= "table" then
        return
    end
    if class ~= nil and not CLASSES[class] then
        binding = nil
    end
    if kind == "action" then
        if type(id) ~= "number" then
            return
        end
        if binding ~= nil and keybinds and class == nil then
            local by = claimed[id]
            if by and by > current.priority then
                binding = nil -- a higher priority's key holds this slot
            else
                claimed[id] = current.priority
            end
        end
    end
    if not (button or (binding and keybinds)) then
        return
    end

    local key, ability = resolve(kind, id)
    if not key then
        return
    end

    if button then
        put(key, button)
        local bind = ability and ability.bind
        if type(bind) == "table" then
            for _, b in ipairs(bind) do
                put(b, button)
            end
        elseif bind then
            put(bind, button)
        end
    end

    if binding and keybinds then
        store(type(page) == "number" and page or 0, binding, class, key, ability)
        if class == "console" then
            Buttons.consoleBy = current.name
        end
    end
end

--- Scans every provider now: rebuilds the glow map (a change bumps Buttons.version) and, with a valid spec, the
--- keybind table. ns.ReadKeybindings and ns.UI.BarGlow.Rescan run it too.
function Buttons.Rescan()
    keybinds = Hekili:IsValidSpec()
    if keybinds then
        Buttons.consoleBy = nil
        for _, v in pairs(keys) do
            wipe(v.console)
            wipe(v.pad)
            wipe(v.upper)
            wipe(v.lower)
        end
    end
    for _, list in pairs(map) do
        list.n = 0
    end
    wipe(claimed)
    dirty = false

    scanning = true
    for i = 1, providers.n do
        local p = providers[i]
        if not skipped[p.name] and not p.gone then
            current = p
            local ok, err = pcall(p.impl.Scan, add)
            if not ok and not p.reported then
                p.reported = true -- the first error only: a provider raising on every scan would flood the handler
                geterrorhandler()(err)
            end
        end
    end
    current = nil
    scanning = false
    applyQueued()

    for _, list in pairs(map) do
        local i = list.n + 1
        while list[i] ~= nil do
            list[i] = nil
            dirty = true
            i = i + 1
        end
    end
    if dirty then
        Buttons.version = Buttons.version + 1
    end

    if not keybinds then
        return
    end
    copyAliases()
    Hekili:SetupPetBasedTargetDetection() -- also the right time for pet-based target detection, as ever
end

--- The registered providers' names, in scan order (a new table: for tests and diagnostics).
function Buttons.Providers()
    local out = {}
    for i = 1, providers.n do
        out[i] = providers[i].name
    end
    return out
end

local pending = false
local function deferred()
    pending = false
    Buttons.Rescan()
    if Buttons.OnScan then
        Buttons.OnScan()
    end
end

--- Public: "my buttons changed". One scan runs 0.2 s after the first call of a burst; any number of calls cost a flag.
function Hekili:ButtonsChanged()
    if pending then
        return
    end
    pending = true
    C_Timer.After(0.2, deferred)
end

--- Public: registers button provider `impl` as `name` (ext-api-design §4 B.1; wiki Integration-Button-Providers).
--- impl.api must be Hekili.ButtonProviderAPI and impl.Scan a function; impl.priority (default 50, higher scans first)
--- and impl.replaces (provider names skipped while this one is registered) are optional. Returns true (also when the
--- same impl already holds the name); false with one notice for another API version or a name another impl holds;
--- false when the 16 slots are full. Raises on a malformed impl. A rescan follows (debounced).
function Hekili:RegisterButtonProvider(name, impl)
    local api = type(impl) == "table" and impl.api or nil
    if api ~= Hekili.ButtonProviderAPI then
        self:Notify(
            L["Button provider '%s' targets button API %s, this Hekili Forever has %d; not registered."]:format(
                tostring(name),
                tostring(api),
                Hekili.ButtonProviderAPI
            )
        )
        return false
    end
    if type(name) ~= "string" then
        error("RegisterButtonProvider: name must be a string", 2)
    end
    if type(impl.Scan) ~= "function" then
        error(("button provider '%s': Scan must be a function"):format(name), 2)
    end
    local priority = impl.priority == nil and DEFAULT_PRIORITY or impl.priority
    if type(priority) ~= "number" then
        error(("button provider '%s': priority must be a number"):format(name), 2)
    end
    if impl.replaces ~= nil and type(impl.replaces) ~= "table" then
        error(("button provider '%s': replaces must be a table"):format(name), 2)
    end

    local live = 0
    for _, list in ipairs(LISTS) do
        for i = 1, list.n do
            local p = list[i]
            if not p.gone then
                live = live + 1
                if p.name == name then
                    if p.impl == impl then
                        return true
                    end
                    self:Notify(L["Button provider '%s' not registered: another provider has that name."]:format(name))
                    return false
                end
            end
        end
    end
    if live == MAX then
        return false
    end

    if scanning then
        queued.n = queued.n + 1
        queued[queued.n] = { name = name, impl = impl, priority = priority }
    else
        insert(name, impl, priority)
        rebuildSkipped()
    end
    self:ButtonsChanged()
    return true
end

--- Public: removes the provider registered as `name`; an unknown name is ignored. A rescan follows (debounced).
function Hekili:UnregisterButtonProvider(name)
    for _, list in ipairs(LISTS) do
        for i = 1, list.n do
            local p = list[i]
            if p.name == name and not p.gone then
                if scanning then
                    p.gone = true
                else
                    table.remove(list, i)
                    list.n = list.n - 1
                    rebuildSkipped()
                end
                self:ButtonsChanged()
                return
            end
        end
    end
end

-- The ability mapping changes with these; bar and binding events belong to the providers.
for _, event in ipairs({
    "PLAYER_ENTERING_WORLD",
    "SPELLS_CHANGED",
    "ACTIVE_PLAYER_SPECIALIZATION_CHANGED",
    "TRAIT_CONFIG_UPDATED",
}) do
    ns.RegisterEvent(event, function()
        Hekili:ButtonsChanged()
    end)
end
