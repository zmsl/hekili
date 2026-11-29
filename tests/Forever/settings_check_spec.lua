-- tests/Forever/settings_check_spec.lua (1.0.0 settings, lane A; ui-kit-review 4.4): the default-equality check, with no
-- harness value in shipped code. For every built-in priority and each `# Setting <key> (...), default <v>[ in game,
-- <h> in the harness | in game and in the harness].` header line of its .simc: the settings store's default of that
-- setting for that priority (Engine.SettingDefault: the registration's `defaults[<priority>]`, else its `default`)
-- equals <v>; a harness value <h> other than <v> is the harness setup's (tests/Forever/helpers/harness_settings.lua) for that
-- spec; the setup sets only keys a header gives a harness value, registered on the spec. Every `defaults` key names a
-- built-in priority of the setting's spec.

local loop = require("Game.harness.loop") -- loop.SETTINGS: Forever/helpers/harness_settings.lua

local CLASSES = { "druid", "hunter", "mage", "paladin", "priest", "rogue", "shaman", "warlock", "warrior" }

-- the store's default rule, from the shipped Settings.lua
local Engine = (function()
    local env = setmetatable({ Hekili = { Engine = {} } }, { __index = _G })
    local f = assert(loadfile("src/Hekili/Engine/Settings.lua"))
    setfenv(f, env)
    f("Hekili", {})
    return env.Hekili.Engine
end)()

local function word(v)
    if v == "on" or v == "true" then
        return true
    elseif v == "off" or v == "false" then
        return false
    end
    return tonumber(v) or v
end

-- { key, default, harness (nil: the same as the default) } of each `# Setting` header line of `simc`
local function headers(simc)
    local out = {}
    for line in simc:gmatch("[^\n]+") do
        local key, rest = line:match("^# Setting ([%w_]+) %b(), default (.-)%.$")
        if key then
            local v, h = rest:match("^(%S+) in game, (%S+) in the harness$")
            if not v then
                v = rest:match("^(%S+) in game and in the harness$") or rest
            end
            out[#out + 1] = { key, word(v), h and word(h) }
        end
    end
    return out
end

-- (owner 2026-11-29) a class file's priority ids: { [pack name] = id }, from its hand-written RegisterPackIDs
local function packIDs(class)
    local C = class:sub(1, 1):upper() .. class:sub(2)
    local f = assert(io.open("src/Hekili_" .. C .. "/" .. C .. ".lua"))
    local src = f:read("*a")
    f:close()
    local out = {}
    for n, id in
        assert(src:match("spec:RegisterPackIDs%(%{(.-)%}%)"), C .. ": no RegisterPackIDs"):gmatch(
            '%["([^"]+)"%] = "([^"]+)"'
        )
    do
        out[n] = id
    end
    return out
end

local function load(class)
    if class == "warrior" then
        return require("Forever.helpers.load_warrior").load()
    end
    local C = class:sub(1, 1):upper() .. class:sub(2)
    return require("Forever.helpers.load_druid").load(nil, "src/Hekili_" .. C .. "/" .. C .. ".lua", class:upper())
end

-- the shared content's settings (every spec): { [key] = default }
local function shared()
    local out = {}
    local p = io.popen("cat src/Hekili_Shared/Shared/*.lua src/Hekili_Shared/Races/*.lua")
    for key, v in p:read("*a"):gmatch('shared:RegisterSetting%(%s*"([%w_]+)",%s*([^,%s]+)') do
        out[key] = word(v)
    end
    p:close()
    return out
end

-- the registration entry of `key` on spec `specKey` from the class's RegisterSetting calls (one naming the spec wins
-- over one for every spec), or the shared content's
local function entryOf(calls, common, key, specKey)
    local any
    for _, c in ipairs(calls) do
        if c[1] == key then
            local option = c[3] or {}
            local e = { name = key, default = c[2], defaults = option.defaults }
            if c[4] == nil then
                any = any or e
            else
                for i = 4, #c do
                    if c[i] == specKey then
                        return e
                    end
                end
            end
        end
    end
    if any then
        return any
    end
    if common[key] ~= nil then
        return { name = key, default = common[key], common = true }
    end
end

describe("the settings default check", function()
    local common = shared()
    for _, class in ipairs(CLASSES) do
        it("holds every registered default to its priority's header line (" .. class .. ")", function()
            local w = load(class)
            local token = class:upper()
            local setup = loop.SETTINGS[token] or {}
            local hits, checked = {}, 0
            local named = {} -- [key] = the harness value a header line of the class names
            local packsOf = {} -- [specKey] = { [priority id] = true }
            local ids = packIDs(class)
            for _, p in ipairs(assert(loadfile("tools/make_pack.lua"))("lists", class)) do
                local specKey = type(p.spec) == "string" and p.spec:match(":(.+)$")
                if specKey then
                    packsOf[specKey] = packsOf[specKey] or {}
                    packsOf[specKey][ids[p.name] or p.name] = true
                    local C = class:sub(1, 1):upper() .. class:sub(2)
                    local f = assert(io.open("src/Hekili_" .. C .. "/APLs/" .. p.name .. ".simc"))
                    local simc = f:read("*a") -- the header comments (the records' text has none)
                    f:close()
                    for _, h in ipairs(headers(simc)) do
                        local key, v, harness = h[1], h[2], h[3]
                        local e = entryOf(w.settingCalls, common, key, specKey)
                        checked = checked + 1
                        if not e then
                            hits[#hits + 1] = p.name .. ": " .. key .. " is not registered on " .. specKey
                        elseif Engine.SettingDefault(e, ids[p.name]) ~= v then
                            hits[#hits + 1] = p.name
                                .. ": "
                                .. key
                                .. " default "
                                .. tostring(Engine.SettingDefault(e, ids[p.name]))
                                .. ", header "
                                .. tostring(v)
                        end
                        local set = setup[specKey] and setup[specKey][key]
                        if harness ~= nil and harness ~= v then
                            named[key] = harness
                            if set ~= harness then
                                hits[#hits + 1] = p.name
                                    .. ": "
                                    .. key
                                    .. " harness "
                                    .. tostring(set)
                                    .. ", header "
                                    .. tostring(harness)
                            end
                        elseif set ~= nil then
                            hits[#hits + 1] = p.name
                                .. ": "
                                .. key
                                .. " the harness sets "
                                .. tostring(set)
                                .. ", header none"
                        end
                    end
                end
            end
            -- the setup sets only a key a header of the class gives a harness value, to that value, on a spec it is
            -- registered on (Feral's: the Guardian lines it imports read Guardian's maintenance setting)
            for specKey, values in pairs(setup) do
                for key, v in pairs(values) do
                    local where = "loop.SETTINGS " .. token .. "." .. specKey .. "." .. key
                    if named[key] ~= v then
                        hits[#hits + 1] = where .. ": no header names the harness value " .. tostring(v)
                    elseif not entryOf(w.settingCalls, common, key, specKey) then
                        hits[#hits + 1] = where .. ": not registered on " .. specKey
                    end
                end
            end
            -- every per-priority default names a built-in priority of a spec the setting is registered on
            for _, c in ipairs(w.settingCalls) do
                for pack in pairs(c[3] and c[3].defaults or {}) do
                    local ok = false
                    for i = 4, math.max(#c, 4) do
                        local specs = c[i] and { [c[i]] = packsOf[c[i]] } or packsOf
                        for _, names in pairs(specs) do
                            ok = ok or (names or {})[pack] == true
                        end
                    end
                    if not ok then
                        hits[#hits + 1] = c[1] .. ": defaults names " .. pack .. ", no built-in priority of its spec"
                    end
                end
            end
            table.sort(hits)
            assert.are.same({}, hits)
            assert.is_true(checked > 0)
        end)
    end

    -- (owner 2026-11-29) every built-in priority of every class has a hand-written id: a lowercase slug outside
    -- custom-, unique across the classes
    it("finds an id for every built-in priority, each a unique slug", function()
        local seen, hits = {}, {}
        for _, class in ipairs(CLASSES) do
            local ids = packIDs(class)
            for _, p in ipairs(assert(loadfile("tools/make_pack.lua"))("lists", class)) do
                local id = ids[p.name]
                if not id then
                    hits[#hits + 1] = class .. ": " .. p.name .. " has no id"
                elseif not id:match("^[a-z0-9][a-z0-9%-]*$") or id:match("^custom%-") then
                    hits[#hits + 1] = class .. ": " .. id .. " is not a slug outside custom-"
                elseif seen[id] then
                    hits[#hits + 1] = class .. ": " .. id .. " is also " .. seen[id] .. "'s"
                end
                seen[id or ""] = p.name
            end
        end
        assert.are.same({}, hits)
        assert.is_truthy(next(seen))
    end)

    it("reads the header forms the translator writes", function()
        assert.are.same(
            {
                { "a", 25 },
                { "b", false, true },
                { "c", "elements" },
                { "d", false },
            },
            headers(table.concat({
                "# Setting a (player health threshold, percent), default 25.",
                "# Setting b (maintenance debuff: x), default off in game, on in the harness.",
                "# Setting c (choice of o: elements, nocurse), default elements in game and in the harness.",
                "# Setting d (wowsims ON/OFF group), default false.",
                "actions=x",
            }, "\n"))
        )
    end)
end)
