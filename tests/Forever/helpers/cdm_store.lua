-- tests/Forever/helpers/cdm_store.lua: the client the managed Cooldown Manager layout (Options/CooldownManagerLayout.lua)
-- talks to, alone. Ported from the LibHiddenValues FakeClient's layout store model (removed in a1c5a45b9): the store
-- string (W.store, "" when the player never saved one), SetLayoutData (W.writes; W.badWrite: the client keeps other
-- bytes), GetLayoutData (W.secretStore: a secret), C_EncodingUtil stand-ins (sorted Lua text, reversed, hex; W.salt: not
-- canonical, each call's bytes differ), the catalogue (W.catalogue: cooldownID -> default category; W.hideDefault: cooldownID -> hidden by default; W.unlearned: no
-- item, left out of the learned set), the CVar (W.cvar), combat (W.combat), the four viewers' alpha (W.opacity: Edit
-- Mode's, applied at a load; F.touched: the viewer calls) and the reload: the module loads again (its locals start over),
-- the client places the items from the stored active layout (W.items, unless W.noItems), then the caller's load hook.
local F = {}
local PATH = "src/Hekili/Options/CooldownManagerLayout.lua"
local TAG = 111 -- class 11, spec 1
F.TAG = TAG
F.VIEWERS = { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer" }

local SECRET = setmetatable({}, { __mode = "k" })
local function secret(v)
    local s = { v = v }
    SECRET[s] = true
    return s
end
local function isSecret(v)
    return type(v) == "table" and SECRET[v] == true
end

local function ser(v)
    local t = type(v)
    if t == "number" then
        return string.format("%.17g", v)
    elseif t == "string" then
        return string.format("%q", v)
    elseif t == "boolean" then
        return tostring(v)
    end
    local keys = {}
    for k in pairs(v) do
        keys[#keys + 1] = k
    end
    table.sort(keys, function(a, b)
        if type(a) ~= type(b) then
            return type(a) < type(b)
        end
        return a < b
    end)
    local out = {}
    for i = 1, #keys do
        out[i] = "[" .. ser(keys[i]) .. "]=" .. ser(v[keys[i]])
    end
    return "{" .. table.concat(out, ",") .. "}"
end

local saved = {}
local GLOBALS = {
    "C_EncodingUtil",
    "Enum",
    "EssentialCooldownViewer",
    "UtilityCooldownViewer",
    "BuffIconCooldownViewer",
    "BuffBarCooldownViewer",
}

--- A fresh world and client; returns F (F.W the world, F.M the module once loaded).
function F.new()
    local W = {
        store = "",
        writes = 0,
        cvar = "1",
        combat = false,
        classID = 11,
        catalogue = {},
        unlearned = {},
        opacity = 1,
        items = {},
    }
    F.W, F.touched = W, {}
    for _, g in ipairs(GLOBALS) do
        saved[g] = saved[g] == nil and (rawget(_G, g) or false) or saved[g]
    end
    _G.Enum = {
        CooldownViewerCategory = { Essential = 0, Utility = 1, TrackedBuff = 2, TrackedBar = 3 },
        CompressionMethod = { Deflate = 1 },
    }
    _G.C_EncodingUtil = {
        SerializeCBOR = function(t)
            if W.salt then -- not canonical: each call's bytes differ (a Lua comment the decoder ignores)
                W.salt = W.salt + 1
                return "CBOR" .. ser(t) .. "--" .. W.salt
            end
            return "CBOR" .. ser(t)
        end,
        DeserializeCBOR = function(s)
            if type(s) ~= "string" or s:sub(1, 4) ~= "CBOR" then
                return nil
            end
            local fn = loadstring("return " .. s:sub(5))
            return fn and setfenv(fn, {})()
        end,
        CompressString = function(s, method)
            assert(method == 1, "deflate expected")
            return "D" .. s:reverse()
        end,
        DecompressString = function(s, method)
            assert(method == 1, "deflate expected")
            if type(s) ~= "string" or s:sub(1, 1) ~= "D" then
                return nil
            end
            return s:sub(2):reverse()
        end,
        EncodeBase64 = function(s)
            return (s:gsub(".", function(c)
                return string.format("%02x", c:byte())
            end))
        end,
        DecodeBase64 = function(s)
            if type(s) ~= "string" or s:find("[^0-9a-f]") or #s % 2 == 1 then
                return nil
            end
            return (s:gsub("..", function(h)
                return string.char(tonumber(h, 16))
            end))
        end,
    }
    for _, name in ipairs(F.VIEWERS) do
        _G[name] = {
            alpha = 1,
            GetAlpha = function(self)
                return self.alpha
            end,
            SetAlpha = function(self, a)
                F.touched[#F.touched + 1] = "SetAlpha"
                self.alpha = a
            end,
        }
    end
    F.client = {
        issecretvalue = isSecret,
        InCombatLockdown = function()
            return W.combat
        end,
        GetCVar = function(name)
            assert(name == "cooldownViewerEnabled")
            return W.cvar
        end,
        UnitClass = function()
            return "Class", "CLASS", W.classID
        end,
        C_SpecializationInfo = {
            GetSpecialization = function()
                return 1 -- Forever: one spec per class
            end,
        },
        C_CooldownViewer = {
            GetLayoutData = function()
                return W.secretStore and secret(W.store) or W.store
            end,
            SetLayoutData = function(data)
                if W.badWrite then -- the client keeps something else than what was written
                    data = data .. "x"
                end
                W.writes = W.writes + 1
                W.store = data
            end,
            IsCooldownViewerAvailable = function()
                return true
            end,
            GetCooldownViewerCategorySet = function(cat, allowUnlearned)
                local out = {}
                for cd, c in pairs(W.catalogue) do
                    if c == cat and (allowUnlearned or not W.unlearned[cd]) then
                        out[#out + 1] = cd
                    end
                end
                table.sort(out)
                return out
            end,
        },
    }
    return F
end

function F.restore()
    for g, v in pairs(saved) do
        _G[g] = v or nil
    end
    saved = {}
end

function F.encode(t)
    local E = _G.C_EncodingUtil
    return "1|" .. E.EncodeBase64(E.CompressString(E.SerializeCBOR(t), 1))
end

function F.decode(s)
    if s == nil or s == "" then
        return nil
    end
    local E = _G.C_EncodingUtil
    return E.DeserializeCBOR(E.DecompressString(E.DecodeBase64(s:sub(3)), 1))
end

--- The module, loaded again (a reload's fresh locals) against the fake client.
function F.load()
    local ns = { Facade = F.client }
    assert(loadfile(PATH))("Hekili", ns)
    F.M = ns.CdmLayout
    return F.M
end

--- What the client builds at a load from the stored active layout of the tag: an item for each learned entry in one of
--- the four categories (W.items), and the Tracked Bar ones in catalogue order (W.bar).
function F.place()
    local W = F.W
    local t = F.decode(W.store)
    local act = t and t[2] and t[2][TAG]
    local lay = act and act ~= 0 and t[3] and t[3][TAG] and t[3][TAG][act]
    local over = {}
    for cat, list in pairs(lay and lay[2] or {}) do
        for _, cd in ipairs(list) do
            over[cd] = cat
        end
    end
    local ids = {}
    for cd in pairs(W.catalogue) do
        ids[#ids + 1] = cd
    end
    table.sort(ids)
    W.items, W.bar = {}, {}
    for _, cd in ipairs(ids) do
        local cat = over[cd] or (W.hideDefault and W.hideDefault[cd] and -2) or W.catalogue[cd] -- HideByDefault: hidden
        if cat >= 0 and cat <= 3 and not W.unlearned[cd] then
            W.items[cd] = true
            if cat == 3 then
                W.bar[#W.bar + 1] = cd
            end
        end
    end
end

--- A UI reload: the viewers get Edit Mode's opacity, the client places the items, the module loads again, onLoad runs.
function F.reload()
    assert(not F.W.combat or F.W.reloadInCombat, "a reload in combat must be meant (W.reloadInCombat)")
    for _, name in ipairs(F.VIEWERS) do
        _G[name].alpha = F.W.opacity
    end
    if F.W.noItems then
        F.W.items, F.W.bar = {}, {}
    else
        F.place()
    end
    F.load()
    F.reloads = (F.reloads or 0) + 1
    if F.onLoad then
        F.onLoad()
    end
end

function F.alphas()
    local out = {}
    for i, name in ipairs(F.VIEWERS) do
        out[i] = _G[name].alpha
    end
    return out
end

return F
