local _, ns = ...
-- Integrations/Recommendations.lua: each recommendation update for other addons. One passive subscriber per display,
-- in Hekili's own engine slots, copies the published records into a payload and hands it to the WeakAuras event
-- HEKILI_RECOMMENDATION_UPDATE (when WeakAuras was loaded as the player entered the world) and to the listeners of Hekili:RegisterRecommendationListener.
-- Passive, as stock: neither makes the engine compute a hidden display; a listener registered for one display
-- (Hekili:RegisterRecommendationListener( fn, display )) makes that display's subscription active, at most 8 such.

local L = ns.L

local NAMES = { "Interrupts", "Defensives", "Cooldowns", "Primary", "AOE" }
local MAX = 16 -- listener slots
local MAX_ACTIVE = 8 -- display listeners: each keeps its display computed while hidden (the player's CPU)
local refusedNotice = false -- the player hears of a refused display listener once a session
-- Each display's name as the options show it (literal keys: tools/locales.py reads only those); a key is one of the five.
local SHOWN = {
    Interrupts = L["Interrupts"],
    Defensives = L["Defensives"],
    Cooldowns = L["Cooldowns"],
    Primary = L["Primary"],
    AOE = L["AOE"],
}

-- The listeners, `false` past `n` (sized once for 16; inside a callback a register after an unregister may append
-- past 16 until the compaction). One unregistered mid-call is blanked and the list compacted after the loop, so no
-- later listener is skipped.
local listeners = { n = 0 }
local filter = {} -- per listener slot: the display it hears, false for all five
for i = 1, MAX do
    listeners[i], filter[i] = false, false
end
local all = 0 -- listeners for every display
local wanted = {} -- display -> listeners for it alone; nil at none
local calling = false
-- listener -> true once its first error went to the error handler; weak, and cleared on unregister
local reported = setmetatable({}, { __mode = "k" })
local wa = false -- WeakAuras was loaded when the player entered the world, as stock
local subscribed = false

-- Per display, the payload's record tables, held strongly here: the stock payload is weak ("kv"), and these are
-- allocated once, not again after a collection.
local held = {}

local function compact()
    local n, j = listeners.n, 0
    for i = 1, n do
        if listeners[i] then
            j = j + 1
            listeners[j], filter[j] = listeners[i], filter[i]
        end
    end
    for i = j + 1, n do
        listeners[i], filter[i] = false, false
    end
    listeners.n = j
end

local function OnPublish(name, version, out)
    -- the copy only for a display someone hears (a publish of the others costs nothing)
    if not wa and all == 0 and not wanted[name] then
        return
    end

    local payload, tables = out.payload, held[name]
    if not payload then
        tables = {}
        for i = 1, #out.recs do
            tables[i] = {}
        end
        held[name] = tables
        payload = { tables[1] }
        setmetatable(payload, { __index = payload[1], __mode = "kv" })
        out.payload = payload
    end

    local recs = out.recs
    for i = 1, #recs do
        if i <= out.count then
            local p = tables[i]
            wipe(p)
            for k, v in pairs(recs[i]) do
                p[k] = v
            end
            payload[i] = p
        else
            -- blank past count (stock copied numRecs records, the extras blank); at 0, payload's __index reads blank
            local p = tables[i]
            wipe(p)
            payload[i] = p
        end
    end

    -- Also fires on Core's rule-off Publish(name, 0), unlike stock (which left the aura on a stale recommendation).
    -- nil holds a retired argument slot
    if wa then
        WeakAuras.ScanEvents("HEKILI_RECOMMENDATION_UPDATE", name, recs[1].actionID, recs[1].indicator, nil, payload)
    end

    calling = true
    for i = 1, listeners.n do
        local fn, f = listeners[i], filter[i]
        if fn and (not f or f == name) then
            local ok, err = pcall(fn, name, payload)
            if not ok and not reported[fn] then
                reported[fn] = true -- the first error only: a listener raising on every update would flood the handler
                geterrorhandler()(err)
            end
        end
    end
    calling = false
    compact()
end

-- Subscribed once, on the first need (WeakAuras at PLAYER_ENTERING_WORLD, or the first listener), in Hekili's own slots.
local function subscribe()
    if subscribed then
        return
    end
    subscribed = true
    for i = 1, #NAMES do
        ns.Output.Subscribe(NAMES[i], OnPublish, true)
    end
end

ns.RecommendationsOnPublish = OnPublish -- for specs: the one subscriber every listener rides on

-- One more (d = 1) or one fewer (-1) listener hearing `f` (a display, or false for all); a display's first makes its
-- subscription active, its last passive again.
local function count(f, d)
    if not f then
        all = all + d
        return
    end
    local n = (wanted[f] or 0) + d
    wanted[f] = n > 0 and n or nil
    if d == 1 and n == 1 then
        ns.Output.Subscribe(f, OnPublish, false)
    elseif n == 0 then
        ns.Output.Subscribe(f, OnPublish, true)
    end
end

ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
    if WeakAuras and WeakAuras.ScanEvents then
        wa = true
        subscribe()
    end
end)

--- Registers `fn(display, payload)`, called after every update of the five displays (Interrupts, Defensives,
--- Cooldowns, Primary, AOE) with the display's name and the HEKILI_RECOMMENDATION_UPDATE event's payload. With
--- `display` (one of the five), fn hears that display only and keeps it computed while the player hides it; at most 8
--- such listeners (a refusal tells the player once a session). Called inside pcall: a listener's first error goes to
--- the error handler, later ones are dropped, and it stays registered. Registering a registered fn again moves it to
--- `display`. Returns true when registered, false when the 16 slots (or the 8 display slots) are full.
---@param fn fun(display: string, payload: table)
---@param display? string
---@return boolean
function Hekili:RegisterRecommendationListener(fn, display)
    assert(type(fn) == "function", "RegisterRecommendationListener: fn must be a function")
    assert(display == nil or SHOWN[display], "RegisterRecommendationListener: display must be one of the five displays")
    local f = display or false
    local n, live, active, at = listeners.n, 0, 0, nil
    for i = 1, n do
        local l = listeners[i]
        if l == fn then
            at = i
        elseif l then
            live = live + 1
            if filter[i] then
                active = active + 1
            end
        end
    end
    if f and active == MAX_ACTIVE then
        if not refusedNotice then
            refusedNotice = true
            self:Notify(
                L["A recommendation listener for the %s display was not registered: %d listeners with a display are registered already."]:format(
                    SHOWN[display],
                    MAX_ACTIVE
                )
            )
        end
        return false
    end
    subscribe()
    if at then
        if filter[at] ~= f then
            count(filter[at], -1)
            filter[at] = f
            count(f, 1)
        end
        return true
    end
    if live == MAX then
        return false
    end
    -- Appended even past MAX inside a callback (a blank there is compacted after the loop), so it is first called on
    -- the next publish.
    listeners[n + 1], filter[n + 1], listeners.n = fn, f, n + 1
    count(f, 1)
    return true
end

--- Removes a listener added by RegisterRecommendationListener; an unknown `fn` is ignored. Safe inside a listener.
function Hekili:UnregisterRecommendationListener(fn)
    for i = 1, listeners.n do
        if listeners[i] == fn then
            count(filter[i], -1)
            listeners[i] = false
            reported[fn] = nil
            if not calling then
                compact()
            end
            return
        end
    end
end
