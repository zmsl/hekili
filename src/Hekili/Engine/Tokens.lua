local addon = ...
-- Engine/Tokens.lua: Hekili's string tokens. `{kind:argument}` in an already translated string is replaced by the markup
-- the kind's function returns (icon + name for a spell or item, whatever a later kind draws). Core names no kind: the
-- UI kit registers `spell` and `item` (UI/Kit/Tokens.lua), and a new kind is one RegisterToken call.
-- Malformed, unknown and declined tokens stay as written.

local Hekili = _G[addon]
local gsub, type = string.gsub, type

local richSet, plainSet = {}, {} -- kind -> fn(arg), for each mode

--- Registers `kind` (letters only). `fn(arg)` gets the text after the colon (any text without "}") and returns the
--- markup, nil while the client has not loaded what it needs (the argument is shown and the resolve reports loading),
--- or false to leave the token as written (an argument the kind cannot read). The optional `plainFn(arg)` is the same
--- for plain mode (no icon: chat, the old options page); without it `fn` serves both. Registering a kind twice errors.
function Hekili:RegisterToken(kind, fn, plainFn)
    if type(kind) ~= "string" or not kind:find("^%a+$") or type(fn) ~= "function" then
        error("RegisterToken: a kind of letters and a function", 2)
    end
    if richSet[kind] then
        error("RegisterToken: kind '" .. kind .. "' is already registered", 2)
    end
    richSet[kind], plainSet[kind] = fn, plainFn or fn
end

--- Pure form: `text` resolved against `set` (kind -> function, as one RegisterToken fn) instead of the registry.
function Hekili:ResolveTokensWith(set, text)
    if not text then
        return "", false
    end
    local loading = false
    local out = gsub(text, "{(%a+):([^}]*)}", function(kind, arg)
        local fn = set[kind]
        if not fn then
            return nil
        end
        local s = fn(arg)
        if s == false then
            return nil
        end
        if s then
            return s
        end
        loading = true
        return arg
    end)
    return out, loading
end

--- `text` with its registered tokens resolved; returns the text and whether any is still loading. `mode` "plain" asks
--- for names without icons.
function Hekili:ResolveTokens(text, mode)
    if not text then
        return "", false
    end
    return self:ResolveTokensWith(mode == "plain" and plainSet or richSet, text)
end
