local _, ns = ...
-- UI/Kit/Tokens.lua (UI kit core, lane B): text tokens. `{spell:id}` and `{item:id}` in an already translated string
-- become icon + name, drawn by the resolver's own helpers (GetSpellLinkWithTexture, ZoomedTextureWithText). The kit
-- never looks the resolver up: the page that uses the kit hands it in once (K.UseResolver).
-- The resolver itself is pure (lookups passed in, busted tests it alone); the game lookups below report data the
-- client has not loaded yet, request it once, and tell each waiting control when it arrives, so a label measured
-- with the bare id is re-resolved and laid out again (review L4). A failed load stops asking (an invalid id).

local K = ns.UIKit or {}
ns.UIKit = K

local tonumber, tostring, next, pairs, ipairs, select =
    tonumber, tostring, next, pairs, ipairs, select

local host -- the token resolver (K.UseResolver); nil: every text shows as written

--- `text` with its tokens resolved by `lookup.spell(id)` / `lookup.item(id)` (markup, or nil when the client has not
--- loaded that id: the id is shown and `missing` is true). Malformed tokens, other kinds and id 0 stay as written.
--- A thin numeric adapter over the core resolver (Engine/Tokens.lua), kept for the kit's specs.
function K.ResolveText(text, lookup)
    local set = {}
    for kind, fn in pairs(lookup) do
        set[kind] = function(arg)
            local id = tonumber(arg)
            if not id or id == 0 then
                return false
            end
            return fn(id)
        end
    end
    return host:ResolveTokensWith(set, text)
end

-- The game lookups ------------------------------------------------------------------------------------------------

local requested, failed = { spell = {}, item = {} }, { spell = {}, item = {} }
local waiting = setmetatable({}, { __mode = "k" }) -- control -> true: re-resolve when data arrives
local events -- the data-load event frame, made on the first request

local function onData(kind, id, success)
    if not requested[kind][id] then
        return
    end
    requested[kind][id] = nil
    if success == false then
        failed[kind][id] = true -- an id the client does not know: shown as the id, never asked for again
    end
    local list = {}
    for control in pairs(waiting) do
        list[#list + 1] = control
    end
    for _, control in ipairs(list) do
        waiting[control] = nil
        if control.OnTokenData then
            control:OnTokenData()
        end
    end
end

local function listen()
    if events then
        return
    end
    local F = ns.Facade
    events = F.CreateFrame("Frame")
    events:RegisterEvent("SPELL_DATA_LOAD_RESULT")
    events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    events:SetScript("OnEvent", function(_, event, id, success)
        onData(event == "SPELL_DATA_LOAD_RESULT" and "spell" or "item", id, success)
    end)
end

local function request(kind, id)
    if requested[kind][id] or failed[kind][id] then
        return
    end
    requested[kind][id] = true
    listen()
    if kind == "spell" then
        ns.Facade.C_Spell.RequestLoadSpellData(id)
    end -- an item's GetItemInfo call already asked the server (GET_ITEM_INFO_RECEIVED answers)
end

-- A numeric kind: the argument is read here, a non-number or 0 stays as written.
local function numeric(fn)
    return function(arg)
        local id = tonumber(arg)
        if not id or id == 0 then
            return false
        end
        return fn(id)
    end
end

local game = {
    spell = function(id)
        if failed.spell[id] then
            return tostring(id)
        end
        local info = ns.Facade.C_Spell.GetSpellInfo(id)
        if info and info.name and info.iconID then
            return host:GetSpellLinkWithTexture(id)
        end
        request("spell", id)
    end,
    item = function(id)
        if failed.item[id] then
            return tostring(id)
        end
        local C_Item = ns.Facade.C_Item
        local name, _, _, _, _, _, _, _, _, icon = C_Item.GetItemInfo(id)
        if name then
            icon = icon or select(5, C_Item.GetItemInfoInstant(id))
            -- as a spell's token (owner 11-30): icon + name in the link colour, one unbroken piece
            return icon and host:ZoomedTextureWithText(icon, "|cff71d5ff" .. name .. "|r") or name
        end
        request("item", id)
    end,
}
K.gameLookup = game

-- plain: the client's name alone, for text that cannot draw an icon (chat, the old options page); an id the client has
-- not loaded stays the number, nothing waits.
local plain = {
    spell = function(id)
        local info = ns.Facade.C_Spell.GetSpellInfo(id)
        return info and info.name
    end,
    item = function(id)
        return (ns.Facade.C_Item.GetItemInfo(id))
    end,
}

--- The caller's token resolver, handed in once before the first control shows a text: an object with ResolveTokens,
--- ResolveTokensWith, RegisterToken, GetSpellLinkWithTexture and ZoomedTextureWithText (Engine/Tokens.lua's methods).
--- The kit's `spell` and `item` become its first two kinds.
function K.UseResolver(resolver)
    host = resolver
    for kind, fn in pairs(game) do
        host:RegisterToken(kind, numeric(fn), numeric(plain[kind]))
    end
end

--- `text` resolved with the game's data; when some is missing and `control` is given, control:OnTokenData() runs
--- once the client has it.
function K.Resolve(text, control)
    if not host then
        return text or "", false
    end
    local s, missing = host:ResolveTokens(text)
    if control and missing then
        waiting[control] = true -- cleared when the data arrives (a control may resolve several texts)
    end
    return s, missing
end

--- `text` as a search reads it: the names alone, no icons and no colours. The rest is K.Resolve's: what the client has not
--- loaded is asked for, and `control` told.
function K.ResolvePlain(text, control)
    if not host then
        return text or "", false
    end
    local s, missing = host:ResolveTokens(text, "plain")
    if missing then
        K.Resolve(text, control)
    end
    return s, missing
end

--- Stops waiting for data on `control`'s behalf (its release).
function K.Unwait(control)
    waiting[control] = nil
end

--- Whether anything is still waiting (tests, the gallery readout).
function K.Waiting()
    return next(waiting) ~= nil
end
