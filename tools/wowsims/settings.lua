-- tools/wowsims/settings.lua (lane SET-D): the wowsims settings generator. A class's declaration
-- (tools/wowsims/settings/<class>.lua: { sections = { [id] = { name, desc } }, settings = { { key, var, name, desc,
-- section, spell, advanced, unit, min, max, step, threshold }, ... } }) plus its packs' `# Setting` headers (the translator's,
-- rules 26 and 30: the pin's value of each wowsims constant an emitted line reads) give the class file's registrations,
-- written between the markers below in src/Hekili_<Class>/<Class>.lua: outside the RegisterPack blocks, so writing
-- them bumps no pack version. Per setting one RegisterSetting per group of specs with the same defaults: `default` is
-- the spec's default priority's header value (its `package`; when that priority does not read it, the first that
-- does in the manifest's order), `defaults = { [priority id] = value }` each other built-in priority's that differs.
-- A spec none of whose priorities reads a setting does not register it.
--   lua5.1 tools/wowsims/settings.lua write <class>     rewrites the class file's block (`make wowsims-settings`)
-- Loaded with require, it returns the module (the translator reads M.variables; the check spec M.block).

local M = {}

M.BEGIN = "-- BEGIN generated settings: `make wowsims-settings` writes these lines from tools/wowsims/settings/%s.lua"
M.END = "-- END generated settings"

local function Class(class)
    return class:sub(1, 1):upper() .. class:sub(2):lower()
end

local function slurp(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

--- Class `class`'s declaration (any case), or nil when it has none.
function M.declaration(class)
    local f = loadfile("tools/wowsims/settings/" .. class:lower() .. ".lua")
    return f and f()
end

--- { [wowsims variable name] = setting key } of class `class`'s declaration (the translator's rule 26).
function M.variables(class)
    local out = {}
    for _, s in ipairs((M.declaration(class) or {}).settings or {}) do
        if s.var then
            out[s.var] = s.key
        end
    end
    return out
end

--- { ["<action> <read><op>"] = setting key } of class `class`'s declaration (the translator's rule 30): each entry's
--- `threshold = { action, read, op }`, the number that read is compared with in that action's line.
function M.thresholds(class)
    local out = {}
    for _, s in ipairs((M.declaration(class) or {}).settings or {}) do
        local t = s.threshold
        if t then
            out[t.action .. " " .. t.read .. t.op] = s.key
        end
    end
    return out
end

--- The rule 27 choice settings of class `class`'s declaration (the translator's): each entry with `values`, `shows`,
--- `reads` or `casts` (tools/wowsims/apl.lua's `choice`).
function M.choices(class)
    local out = {}
    for _, s in ipairs((M.declaration(class) or {}).settings or {}) do
        if s.values or s.shows or s.reads or s.casts then
            out[#out + 1] = s
        end
    end
    return out
end

--- The class's built-in priorities in manifest order: { { name, spec, id, headers = { [key] = default } } }.
function M.packs(class)
    local C = Class(class)
    local manifest = dofile("src/Hekili_" .. C .. "/APLs/packs.lua")
    local src = slurp("src/Hekili_" .. C .. "/" .. C .. ".lua")
    local ids = {}
    for n, id in (src:match("spec:RegisterPackIDs%(%{(.-)%}%)") or ""):gmatch('%["([^"]+)"%] = "([^"]+)"') do
        ids[n] = id
    end
    local out = {}
    for _, name in ipairs(manifest.packs) do
        local h = {}
        for line in slurp("src/Hekili_" .. C .. "/APLs/" .. name .. ".simc"):gmatch("[^\n]+") do
            local key, v = line:match("^# Setting ([%w_]+) %b(), default (.-)%.$")
            if key then
                v = v:match("^(%S+) in game") or v -- the game's value (the harness's may follow)
                h[key] = v == "true" or (v ~= "false" and (tonumber(v) or v))
            end
        end
        local own = {}
        for k in pairs(h) do
            own[k] = true
        end
        out[#out + 1] = {
            name = name,
            spec = manifest.specs[name],
            id = assert(ids[name], name .. ": no id"),
            headers = h,
            own = own, -- the keys its own lines read (not through an import)
        }
    end
    -- an importing priority (the manifest's `imports`) reads its source's settings too: its lines are merged in
    for _, p in ipairs(out) do
        local from = (manifest.imports or {})[p.name]
        for _, q in ipairs(from and out or {}) do
            if q.name == from.from then
                p.importsFrom = q.spec
                for k, v in pairs(q.headers) do
                    if p.headers[k] == nil then
                        p.headers[k] = v
                    end
                end
            end
        end
    end
    return out, src
end

--- { [spec key] = its default priority's name } from the class file's spec table (`key = "<spec>"`, then `package`).
local function defaultPacks(src)
    local out = {}
    for key, body in src:gmatch('key = "([%w_]+)",(.-)\n        }') do
        out[key] = body:match('package = "([^"]+)"')
    end
    return out
end

local function lit(v)
    if type(v) == "string" then
        return ("%q"):format(v)
    end
    return tostring(v)
end

-- `o` gains field `name` = a table of `entries`, on one line when it fits stylua's column width
local function table_(o, name, entries)
    local one = "    " .. name .. " = { " .. table.concat(entries, ", ") .. " },"
    if #one <= 120 then
        o[#o + 1] = one
        return
    end
    o[#o + 1] = "    " .. name .. " = {"
    for _, x in ipairs(entries) do
        o[#o + 1] = "        " .. x .. ","
    end
    o[#o + 1] = "    },"
end

-- a string that is only a kit token ({spell:id}) is the client's own name: no L[], no translation
local function L(s)
    if s:match("^{%a+:%d+}$") then
        return ("%q"):format(s)
    end
    return "L[" .. ("%q"):format(s) .. "]"
end

--- The generated block of class `class` (the lines between and including the markers), or nil with no declaration.
function M.block(class)
    local d = M.declaration(class)
    if not d then
        return nil
    end
    local packs, src = M.packs(class)
    local defaultOf = defaultPacks(src)
    local out = {
        M.BEGIN:format(class:lower()),
        "-- (edit that file, not these lines; tests/Forever/settings_generated_spec.lua)",
    }
    local ids = {}
    for id in pairs(d.sections or {}) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    if #ids > 0 then
        out[#out + 1] = "local SETTINGS_SECTIONS = {"
        for _, id in ipairs(ids) do
            local s = d.sections[id]
            local one = ("    %s = { name = %s, desc = %s },"):format(id, L(s.name), L(s.desc))
            if #one <= 120 then -- stylua's column width: a table that fits stays on one line
                out[#out + 1] = one
            else
                out[#out + 1] = "    " .. id .. " = {"
                out[#out + 1] = "        name = " .. L(s.name) .. ","
                out[#out + 1] = "        desc = " .. L(s.desc) .. ","
                out[#out + 1] = "    },"
            end
        end
        out[#out + 1] = "}"
    end
    local late = {}
    for _, s in ipairs(d.settings) do
        -- per spec: its priorities that read the key, the spec's default priority first
        local specs, order, ownOf, fromOf = {}, {}, {}, {}
        for _, p in ipairs(packs) do
            local v = p.headers[s.key]
            if v ~= nil then
                ownOf[p.spec] = ownOf[p.spec] or p.own[s.key]
                fromOf[p.spec] = fromOf[p.spec] or p.importsFrom
                if not specs[p.spec] then
                    specs[p.spec] = {}
                    order[#order + 1] = p.spec
                end
                local list = specs[p.spec]
                if p.name == defaultOf[p.spec] then
                    table.insert(list, 1, { id = p.id, v = v })
                else
                    list[#list + 1] = { id = p.id, v = v }
                end
            end
        end
        -- group the specs by their default and per-priority defaults
        local groups, byText = {}, {}
        for _, spec in ipairs(order) do
            local list = specs[spec]
            local default, extra = list[1].v, {}
            for i = 2, #list do
                if list[i].v ~= default then
                    extra[#extra + 1] = ("[%q] = %s"):format(list[i].id, lit(list[i].v))
                end
            end
            table.sort(extra)
            -- a spec that reads it only through an import (APLs/packs.lua `imports`) shows it in the import's card
            -- (the declaration's `imports`: { [source spec] = section id }), after its own settings' cards
            local section = s.section
            local via = not ownOf[spec] and fromOf[spec] and (d.imports or {})[fromOf[spec]]
            section = via or section
            local text = lit(default) .. "\0" .. table.concat(extra, ", ") .. "\0" .. tostring(section)
            if not byText[text] then
                byText[text] =
                    { default = default, extra = extra, specs = {}, section = section, imported = via and true }
                groups[#groups + 1] = byText[text]
            end
            table.insert(byText[text].specs, ("%q"):format(spec))
        end
        for _, g in ipairs(groups) do
            local o, target = {}, g.imported and late or out
            local kind = s.values and "select" or type(g.default) == "boolean" and "toggle" or "range"
            o[#o + 1] = ('    type = "%s",'):format(kind)
            -- `importName`: the label in an import's card, whose title does not name the setting's own card
            o[#o + 1] = "    name = " .. L(g.imported and s.importName or s.name) .. ","
            o[#o + 1] = "    desc = " .. L(s.desc) .. ","
            if kind == "select" then -- a choice: its labels, their order, and the ability each value casts (its icon)
                local labels, order, spells = {}, {}, {}
                for _, v in ipairs(s.values) do
                    labels[#labels + 1] = ("%s = %s"):format(
                        v,
                        L(assert(s.labels and s.labels[v], s.key .. ": no label " .. v))
                    )
                    order[#order + 1] = ("%q"):format(v)
                    if s.spells and s.spells[v] then
                        spells[#spells + 1] = ("%s = %q"):format(v, s.spells[v])
                    end
                end
                table_(o, "values", labels)
                table_(o, "sorting", order)
                if #spells > 0 then
                    table_(o, "spells", spells)
                end
            end
            if kind == "range" then
                o[#o + 1] = ("    min = %s,"):format(lit(assert(s.min, s.key .. ": no min")))
                o[#o + 1] = ("    max = %s,"):format(lit(assert(s.max, s.key .. ": no max")))
                o[#o + 1] = ("    step = %s,"):format(lit(assert(s.step, s.key .. ": no step")))
            end
            o[#o + 1] = '    width = "full",'
            if g.section then
                o[#o + 1] = "    section = SETTINGS_SECTIONS." .. g.section .. ","
            end
            if s.spell then
                o[#o + 1] = ("    spell = %q,"):format(s.spell)
            end
            if s.advanced then
                o[#o + 1] = "    advanced = true,"
            end
            if s.unit then
                o[#o + 1] = ("    unit = %q,"):format(s.unit) -- a kind (Spec.lua RegisterSetting), never a translated word
            end
            if #g.extra > 0 then
                local one = "    defaults = { " .. table.concat(g.extra, ", ") .. " },"
                if #one <= 120 then
                    o[#o + 1] = one
                else
                    o[#o + 1] = "    defaults = {"
                    for _, x in ipairs(g.extra) do
                        o[#o + 1] = "        " .. x .. ","
                    end
                    o[#o + 1] = "    },"
                end
            end
            target[#target + 1] = ("spec:RegisterSetting(%q, %s, {"):format(s.key, lit(g.default))
            for _, line in ipairs(o) do
                target[#target + 1] = line
            end
            target[#target + 1] = "}, " .. table.concat(g.specs, ", ") .. ")"
        end
    end
    for _, line in ipairs(late) do -- the import-only registrations last: a spec's own cards come first
        out[#out + 1] = line
    end
    out[#out + 1] = M.END
    return table.concat(out, "\n")
end

--- Rewrites class `class`'s generated block in its class file (the markers must be there).
function M.write(class)
    local C = Class(class)
    local path = "src/Hekili_" .. C .. "/" .. C .. ".lua"
    local src = slurp(path)
    local b = M.BEGIN:format(class:lower())
    local s = src:find(b, 1, true) or error(path .. ": no generated settings block (add the two marker lines)")
    local _, e = src:find(M.END, s, true)
    local text = src:sub(1, s - 1) .. M.block(class) .. src:sub(e + 1)
    local f = assert(io.open(path, "wb"))
    f:write(text)
    f:close()
    print(path .. ": settings written")
end

local mode, arg = ...
if mode == "write" then
    M.write(assert(arg, "usage: write <class>"))
end
return M
