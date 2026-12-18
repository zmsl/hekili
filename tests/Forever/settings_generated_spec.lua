-- tests/Forever/settings_generated_spec.lua (lane SET-D): the wowsims settings generator's checks, beside the default
-- check (settings_check_spec: each header's default equals the registered one). For every class with a declaration
-- (tools/wowsims/settings/<class>.lua): its class file's generated block is the generator's output (no hand edit, no
-- stale block); every declared setting is read by an emitted line (a pack header names it); a range's every default
-- sits in [min, max] on a step, and a range that reaches 0 is never a divisor in a line (the client raises on x/0); the
-- player text never names packs, gates, the harness, wowsims, re-pins or lines; `spell` names an ability of the class
-- or the shared content.
local G = require("tools.wowsims.settings")

local CLASSES = {}
for _, class in ipairs({ "druid", "hunter", "mage", "paladin", "priest", "rogue", "shaman", "warlock", "warrior" }) do
    if G.declaration(class) then
        CLASSES[#CLASSES + 1] = class
    end
end

local function slurp(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

local ST = require("Forever.helpers.spell_tokens")

local M = {}

--- The translation of English key `key` (its literal text as written) in locale file text `lf`, nil when untranslated.
function M.translation(lf, key)
    local _, e = lf:find('\nL["' .. key .. '"] = "', 1, true)
    local line = e and lf:match("^[^\n]*", e + 1)
    return line and (line:match('^(.-)"%s*%-%-.*$') or line:match('^(.-)"%s*$')) or nil
end

--- A registration body's `field = L[...]` key as the locale files write it (literals joined with `..` are one key).
function M.key(body, field)
    local k = body:match("\n    " .. field .. ' = L%[(".-")%],\n')
    return k and k:gsub('"%s*%.%.%s*"', ""):sub(2, -2) or nil
end

--- A UTF-8 string's characters (continuation bytes not counted).
function M.chars(s)
    return #s:gsub("[\128-\191]", "")
end

local WORDS = { "pack", "packs", "gate", "gates", "harness", "wowsims", "re%-pin", "line", "lines" }

local function badWords(s)
    local out = {}
    for _, w in ipairs(WORDS) do
        if s:lower():find("%f[%w%-]" .. w .. "%f[^%w%-]") then
            out[#out + 1] = w
        end
    end
    return out
end

describe("the wowsims settings generator", function()
    it("has a declaration to check", function()
        assert.is_true(#CLASSES > 0)
    end)

    for _, class in ipairs(CLASSES) do
        local C = class:sub(1, 1):upper() .. class:sub(2)
        local d = G.declaration(class)

        it("matches the class file's generated block (" .. class .. ")", function()
            local src = slurp("src/Hekili_" .. C .. "/" .. C .. ".lua")
            local s = assert(src:find(G.BEGIN:format(class), 1, true), "no generated block")
            local _, e = assert(src:find(G.END, s, true))
            assert.are.equal(G.block(class), src:sub(s, e))
        end)

        it("declares only settings an emitted line reads, each default in range (" .. class .. ")", function()
            local packs = G.packs(class)
            for _, p in ipairs(packs) do
                p.text = slurp("src/Hekili_" .. C .. "/APLs/" .. p.name .. ".simc")
            end
            local hits = {}
            for _, st in ipairs(d.settings) do
                local read = false
                for _, p in ipairs(packs) do
                    local v = p.headers[st.key]
                    if v ~= nil then
                        read = true
                        if type(v) == "number" then
                            if not (st.min and st.max and st.step) then
                                hits[#hits + 1] = st.key .. ": a number with no min, max or step"
                            elseif st.min <= 0 and p.text:find("/settings." .. st.key, 1, true) then
                                hits[#hits + 1] = st.key .. ": min " .. st.min .. ", and a line divides by it"
                            elseif v < st.min or v > st.max or math.abs((v - st.min) / st.step % 1) > 1e-9 then
                                hits[#hits + 1] = p.name .. ": " .. st.key .. " default " .. v .. " off its range"
                            end
                        end
                    end
                end
                if not read then
                    hits[#hits + 1] = st.key .. ": no priority reads it"
                end
            end
            assert.are.same({}, hits)
        end)

        it("writes player text only, and names real abilities (" .. class .. ")", function()
            local src = slurp("src/Hekili_" .. C .. "/" .. C .. ".lua")
            -- (SET-D review M6) the abilities the engine merges (the class kit, the shared content, the racials): a
            -- talent table's key is no ability
            local abilities = require("Forever.helpers.engine").abilitySet(class:upper()).abilities
            local hits = {}
            local function ability(where, key)
                if not abilities[key] then
                    hits[#hits + 1] = where .. ": spell " .. key .. " is no ability of the class"
                end
            end
            -- every `spell` field of the class file, the hand-written registrations' too (Warrior's switches)
            for key in src:gmatch('\n%s+spell = "([%w_]+)"') do
                ability(C .. ".lua", key)
            end
            local function text(where, s)
                for _, w in ipairs(badWords(s or "")) do
                    hits[#hits + 1] = where .. ": says " .. w
                end
            end
            for id, sec in pairs(d.sections or {}) do
                text("section " .. id, sec.name)
                text("section " .. id, sec.desc)
            end
            for _, st in ipairs(d.settings) do
                text(st.key, st.name)
                text(st.key, st.desc)
                -- (owner 2026-11-30) a label is a short noun phrase (no sentence, no colon); the tooltip says what it does
                local name = ST.shown(st.name or "") -- a {spell:id} token as the client's name
                if #name == 0 or #name > 40 or name:find(":", 1, true) or name:find("%.$") then
                    hits[#hits + 1] = st.key .. ": label " .. tostring(st.name) .. " is not a short name"
                end
                if #(st.desc or "") < 10 then
                    hits[#hits + 1] = st.key .. ": no tooltip"
                end
                -- (owner 2026-11-30) every card has a title: each setting sits in a declared, titled section
                local sec = st.section and (d.sections or {})[st.section]
                if not (sec and sec.name and sec.name ~= "") then
                    hits[#hits + 1] = st.key .. ": no titled section"
                end
                text(st.key, st.unit)
                if st.spell then
                    ability(st.key, st.spell)
                end
                for v, key in pairs(st.spells or {}) do
                    ability(st.key .. "." .. v, key)
                end
                for _, v in pairs(st.labels or {}) do
                    text(st.key, v)
                end
            end
            -- each section title is translated in every locale the class ships
            for _, loc in ipairs({ "deDE", "esES", "frFR", "itIT", "zhCN" }) do
                local lf = slurp("src/Hekili_" .. C .. "/Locales/" .. loc .. ".lua")
                for id, sec in pairs(d.sections or {}) do
                    -- (a title that is only a {spell:id} token is the client's own name: nothing to translate)
                    local token = sec.name:match("^{spell:%d+}$")
                    if not token and not lf:find('\nL%["' .. sec.name:gsub("%p", "%%%0") .. '"%] = "') then
                        hits[#hits + 1] = loc .. ": section " .. id .. " title not translated"
                    end
                end
            end
            table.sort(hits)
            assert.are.same({}, hits)
        end)
    end

    -- (SET-D3 M6) the translations of every registration's text, generated or hand-written: a translated label is a
    -- short name too (40 characters, no colon), and each tooltip is translated in every locale
    for _, class in ipairs(CLASSES) do
        local C = class:sub(1, 1):upper() .. class:sub(2)
        it("translates every label short and every tooltip (" .. class .. ")", function()
            local src = slurp("src/Hekili_" .. C .. "/" .. C .. ".lua")
            local hits = {}
            for _, loc in ipairs({ "deDE", "esES", "frFR", "itIT", "zhCN" }) do
                local lf = slurp("src/Hekili_" .. C .. "/Locales/" .. loc .. ".lua")
                for body in src:gmatch("spec:RegisterSetting%((.-)\n}") do
                    local label, desc = M.key(body, "name"), M.key(body, "desc")
                    local tl = label and M.translation(lf, label)
                    local shown = tl and ST.shown(tl, loc)
                    if shown and (M.chars(shown) > 40 or shown:find(":", 1, true) or shown:find("：", 1, true)) then
                        hits[#hits + 1] = loc .. ": label " .. label .. " -> " .. tl .. " is not a short name"
                    end
                    if desc and not M.translation(lf, desc) then
                        hits[#hits + 1] = loc .. ": tooltip of " .. tostring(label) .. " not translated"
                    end
                end
            end
            table.sort(hits)
            assert.are.same({}, hits)
        end)
    end

    it("finds the forbidden words as words", function()
        assert.are.same({ "pack", "harness" }, badWords("A Pack for the harness"))
        assert.are.same({}, badWords("Backpack, packed, outlines, gateway"))
    end)
end)
