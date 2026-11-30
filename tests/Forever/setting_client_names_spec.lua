-- tests/Forever/setting_client_names_spec.lua (SET-D3 M6; was a one-off checker in the SET-D2 lane): a setting label
-- that names an ability (its `spell`, a choice value's `spells` entry) carries the Forever client's own name of that
-- ability in every locale (tests/Forever/fixtures/spell_client_names.lua), so the label reads as the spell the player
-- sees in game. An untranslated label shows the English one, which must then carry the client's name.
local NAMES = dofile("tests/Forever/fixtures/spell_client_names.lua")
local LOCALES = { "deDE", "esES", "frFR", "itIT", "zhCN" }
-- German declines the name inside a phrase ("Gezielten Schuss verwenden"): the declined forms that count as the name
local DECLINED = { deDE = { ["Gezielter Schuss"] = "Gezielten Schuss", ["Arkaner Schuss"] = "Arkanen Schuss" } }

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
            local l = values and (values:match("[{,%s]" .. v .. ' = L%["(.-)"%]') or values:match("[{,%s]" .. v .. ' = "({spell:%d+})"'))
            out[#out + 1] = l and { l, key } or nil
        end
    end
    return out
end

describe("setting labels that name an ability", function()
    for _, C in ipairs({ "Druid", "Hunter", "Paladin", "Priest", "Rogue", "Warlock", "Warrior" }) do
        it("carry the client's name of it in every locale (" .. C .. ")", function()
            local abilities = require("Forever.helpers.engine").abilitySet(C:upper()).abilities
            local list = pairsOf(slurp("src/Hekili_" .. C .. "/" .. C .. ".lua"))
            assert.is_true(#list > 0, "no label names an ability")
            local hits = {}
            for _, p in ipairs(list) do
                local label, key = p[1], p[2]
                local id = assert(abilities[key], key .. ": no ability").id
                local names = assert(NAMES[id], key .. ": no client names for " .. tostring(id))
                -- "Maintain {spell:6343}": the client's name and icon through the kit's token (SET-G 2B): every
                -- translation keeps the token, none types the name
                local token = "{spell:" .. id .. "}"
                local filled = label:find(token, 1, true)
                if not filled and not label:find(names.enUS, 1, true) then
                    hits[#hits + 1] = ("enUS: %q lacks %q"):format(label, names.enUS)
                end
                for _, loc in ipairs(LOCALES) do
                    local got = translation(slurp("src/Hekili_" .. C .. "/Locales/" .. loc .. ".lua"), label) or label
                    local want = names[loc]
                    local declined = (DECLINED[loc] or {})[want]
                    if filled then
                        if not got:find(token, 1, true) or got:find(want, 1, true) then
                            hits[#hits + 1] = ("%s: %q -> %q types the name"):format(loc, label, got)
                        end
                    elseif not (got:find(want, 1, true) or (declined and got:find(declined, 1, true))) then
                        hits[#hits + 1] = ("%s: %q -> %q lacks %q"):format(loc, label, got, want)
                    end
                end
            end
            table.sort(hits)
            assert.are.same({}, hits)
        end)
    end
end)
