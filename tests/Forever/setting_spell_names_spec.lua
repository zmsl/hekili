-- tests/Forever/setting_spell_names_spec.lua (lane SET-G, owner 2026-11-30): every spell name inside our own text comes
-- from the client at runtime, in every language: a string names a spell through the kit's token ("Maintain {spell:6343}": the
-- client's icon and name of that id), never a name typed in a locale file. For each class, the spells its settings declare (`spell`, a choice's `spells`), named as each language's
-- client names them (tests/Forever/fixtures/spell_client_names.lua): no string of that class's locale files (the
-- English keys, each translation) types one. PENDING lists the strings that still do (the conversion is under way: the
-- lane's report, "Scope addition"); the list is exact, so a new typed name fails and a converted string must leave it.
local headless = require("Game.harness.headless")
local NAMES = dofile("tests/Forever/fixtures/spell_client_names.lua")
local PENDING = dofile("tests/Forever/fixtures/typed_spell_names_pending.lua")

local LOCALES = { "enUS", "deDE", "esES", "frFR", "itIT", "zhCN" }
local CLASSES = {
    WARRIOR = { 1, 1491 },
    PALADIN = { 2, 1486 },
    HUNTER = { 3, 1484 },
    ROGUE = { 4, 1488 },
    PRIEST = { 5, 1487 },
    SHAMAN = { 7, 1489 },
    MAGE = { 8, 1485 },
    WARLOCK = { 9, 1490 },
    DRUID = { 11, 1483 },
}

local function slurp(path)
    local f = io.open(path, "rb")
    if not f then
        return nil
    end
    local s = f:read("*a")
    f:close()
    return s
end

-- A spec's or a priority's own name is a name, not text that names a spell ("Assassination", "Smite (wowsims.com)"; the
-- two deDE ones that read as Backstab's German "Meucheln"): the check leaves them out.
local function isPackName(key, specNames)
    return specNames[key] or key:find(" (wowsims.com)", 1, true) ~= nil
end

-- `name` inside `text` as a whole word (a CJK name needs no boundary), plain
local function typesName(text, name)
    local from = 1
    while true do
        local a, b = text:find(name, from, true)
        if not a then
            return false
        end
        local before, after = text:sub(a - 1, a - 1), text:sub(b + 1, b + 1)
        local cjk = name:byte(1) >= 128 and name:byte(1) < 0xC0 or name:byte(1) >= 0xE0
        if cjk or (not before:find("[%w\128-\255]") and not after:find("[%w\128-\255]")) then
            return true
        end
        from = a + 1
    end
end

-- a spell key's words ("multi_shot") and a text's, lower case with every run of other characters one space, so
-- "Multi-Shot" and "Seal of the Crusader" read as the keys
local function words(s)
    s = s:gsub("{%a+:%d+}", " ") -- a token is not typed text
    return " " .. s:lower():gsub("[^%w]+", " "):gsub("^ ", ""):gsub(" $", "") .. " "
end

-- the ids of the abilities class `token`'s settings declare, the words of every ability and aura key the class
-- registers (a pack's own spells and the shared ones: the English name is the key's), and the class's spec names
local function declared(token)
    local c = CLASSES[token]
    local H = headless.new({ character = { class = token, classID = c[1], specID = c[2], level = 60 } })
    assert.are.same({}, H.loadErrors)
    local A, ids, specNames, registered = H.Hekili.Class.abilities, {}, {}, {}
    for _, set in ipairs({ H.Hekili.Class.abilities, H.Hekili.Class.auras or {} }) do
        for key, a in pairs(set) do
            if type(key) == "string" and #key >= 3 and type(a) == "table" and type(a.id) == "number" and a.id > 0 then
                registered[key] = words(key)
            end
        end
    end
    local function add(key)
        local a = A[key]
        if a and type(a.id) == "number" and a.id > 0 then
            ids[a.id] = key
        end
    end
    for _, spec in pairs(H.Hekili.Engine.Registry.Specs()) do
        if type(spec) == "table" and type(spec.name) == "string" then
            specNames[spec.name] = true
        end
        for _, e in ipairs(type(spec) == "table" and spec.settings or {}) do
            if e.spell then
                add(e.spell)
            end
            for _, k in pairs(e.spells or {}) do
                add(k)
            end
        end
    end
    return ids, specNames, registered
end

describe("our own text", function()
    for token in pairs(CLASSES) do
        local class = token:sub(1, 1) .. token:sub(2):lower()
        it("names a declared spell only through a placeholder (" .. class .. ")", function()
            local ids, specNames, registered = declared(token)
            local found, missing, english = {}, {}, {}
            for _, loc in ipairs(LOCALES) do -- enUS first
                local src = slurp("src/Hekili_" .. class .. "/Locales/" .. loc .. ".lua") or ""
                for key, rest in src:gmatch('\nL%["(.-)"%] = ([^\n]*)') do
                    local text = loc == "enUS" and key or rest:match('^"(.*)"$')
                    -- a translation of an English string that types a name types one too, whatever name it uses
                    -- (a retail Italian name, a declined German one, an accent the client lacks)
                    local typed = text ~= nil and loc ~= "enUS" and english[key]
                    local exempt = isPackName(key, specNames)
                    for id, akey in pairs(ids) do
                        local n = NAMES[id]
                        if not n then
                            missing[akey] = id
                        elseif text and typesName(text, n[loc]) then
                            typed = true
                        end
                    end
                    -- every registered spell, by its English name (the key's): an English string, and a translation
                    -- that keeps English names (itIT)
                    local w = text and words(text)
                    for akey, kw in pairs(registered) do
                        if w and w:find(kw, 1, true) then
                            typed = true
                        end
                    end
                    if typed and not exempt then
                        found[#found + 1] = loc .. ": " .. key
                        english[key] = english[key] or loc == "enUS"
                    end
                end
            end
            assert.are.same({}, missing) -- every declared spell has the client's names in the fixture
            table.sort(found)
            if os.getenv("SPELL_NAMES_PENDING") == "update" then -- rewrites the list (say why in the commit)
                PENDING[class] = #found > 0 and found or nil
                local out, classes =
                    { "-- tests/Forever/fixtures/typed_spell_names_pending.lua: the strings that still type a" }, {}
                out[2] =
                    "-- declared spell's name (setting_spell_names_spec.lua; SPELL_NAMES_PENDING=update rewrites it)."
                out[3] = "return {"
                for c in pairs(PENDING) do
                    classes[#classes + 1] = c
                end
                table.sort(classes)
                for _, c in ipairs(classes) do
                    out[#out + 1] = "    " .. c .. " = {"
                    for _, s in ipairs(PENDING[c]) do
                        out[#out + 1] = ("        %q,"):format(s)
                    end
                    out[#out + 1] = "    },"
                end
                out[#out + 1] = "}"
                local f = assert(io.open("tests/Forever/fixtures/typed_spell_names_pending.lua", "wb"))
                f:write(table.concat(out, "\n") .. "\n")
                f:close()
            end
            local want = PENDING[class] or {}
            table.sort(want)
            assert.are.same(want, found)
        end)
    end
end)
