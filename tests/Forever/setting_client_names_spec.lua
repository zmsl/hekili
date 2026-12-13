-- tests/Forever/setting_client_names_spec.lua (SET-D3 M6; SET-G 2B): a setting label that names an ability (its
-- `spell`, a choice value's `spells` entry) names it through the kit's token {spell:<its id>}, the client draws its icon
-- and name in the player's language: the English label and every translation carry the token, none types a name
-- (tests/Forever/fixtures/spell_client_names.lua: the client's names, per locale).
local NAMES = dofile("tests/Forever/fixtures/spell_client_names.lua")
local LOCALES = { "deDE", "esES", "frFR", "itIT", "zhCN" }

local function slurp(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

local function translation(lf, key)
    local _, e = lf:find('\nL["' .. key .. '"] = "', 1, true)
    return e and lf:match('^(.-)"\n', e + 1) or nil
end

-- { { label key, ability key } } of class file text `src`
local function pairsOf(src)
    local out = {}
    for body in src:gmatch("spec:RegisterSetting%((.-)\n}") do
        local label, spell = body:match('\n    name = L%["(.-)"%],'), body:match('\n    spell = "([%w_]+)"')
        if label and spell then
            out[#out + 1] = { label, spell }
        end
        local values, spells = body:match("\n    values = (%b{})"), body:match("\n    spells = (%b{})")
        for v, key in (spells or ""):gmatch('([%w_]+) = "([%w_]+)"') do
            local l = values
                and (
                    values:match("[{,%s]" .. v .. ' = L%["(.-)"%]')
                    or values:match("[{,%s]" .. v .. ' = "({spell:%d+})"')
                )
            out[#out + 1] = l and { l, key } or nil
        end
    end
    return out
end

describe("setting labels that name an ability", function()
    for _, C in ipairs({ "Druid", "Hunter", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior" }) do
        it("carry the client's name of it in every locale (" .. C .. ")", function()
            local abilities = require("Forever.helpers.engine").abilitySet(C:upper()).abilities
            local list = pairsOf(slurp("src/Hekili_" .. C .. "/" .. C .. ".lua"))
            assert.is_true(#list > 0, "no label names an ability")
            local hits = {}
            for _, p in ipairs(list) do
                local label, key = p[1], p[2]
                local id = assert(abilities[key], key .. ": no ability").id
                local names = assert(NAMES[id], key .. ": no client names for " .. tostring(id))
                local token = "{spell:" .. id .. "}"
                if not label:find(token, 1, true) then
                    hits[#hits + 1] = ("enUS: %q lacks %s"):format(label, token)
                end
                for _, loc in ipairs(LOCALES) do
                    local got = translation(slurp("src/Hekili_" .. C .. "/Locales/" .. loc .. ".lua"), label) or label
                    if not got:find(token, 1, true) or got:find(names[loc], 1, true) then
                        hits[#hits + 1] = ("%s: %q -> %q types the name or lacks %s"):format(loc, label, got, token)
                    end
                end
            end
            table.sort(hits)
            assert.are.same({}, hits)
        end)
    end
end)
