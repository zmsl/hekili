-- tests/Forever/apl_golden_spec.lua (APL editor lane T0, code design section 5; owner rule apl-core-change-testing):
-- every shipped priority's APL, as today's code builds it, byte-identical to the goldens in
-- tests/Forever/fixtures/apl_golden/<class>.txt, so the contract extraction (lane C1) proves it changes nothing.
-- Per priority (every pack of every src/Hekili_*/APLs/packs.lua): the compiled scripts (Scripts.lua, every field,
-- conditions and modifiers as Lua source), the script IDs, then the import parse (Options.lua ImportSimcAPL on the
-- pack's Source text: every stored field and the warnings). The packs themselves are `make packs-check`'s.
-- Also pinned: the `pairs` walk over newModifiers changes no canonical output (P6), and what Import's re-spacing changes
-- (P5b). The tests are green on today's code by design (#pin: tools/red_first.sh).
-- Regenerate after an intended change (name its cause in the commit): `make apl-goldens` (APL_GOLDEN=update, LuaJIT),
-- then check them unchanged on PUC: `.lua/bin/busted --tags=puc <the two specs>`. The variants' frozen inputs change
-- only with `make apl-variant-inputs`, on a commit with no parser or compiler change.
local G = require("Forever.helpers.apl_golden")

local booted = {}
local function boot(class)
    booted[class] = booted[class] or G.boot(class)
    return booted[class]
end

local function append(out, lines)
    for _, l in ipairs(lines) do
        out[#out + 1] = l
    end
end

local function count(lists)
    local n = 0
    for _, entries in pairs(lists) do
        for _, e in ipairs(entries) do
            n = n + 1 + #(e.steps or {})
        end
    end
    return n
end

-- the shipped compile of a class: one canonical text per pack
local function compiled(H, c)
    local out = {}
    for _, p in ipairs(c.packs) do
        out[p] = table.concat(G.compileDump(H, p), "\n")
    end
    return out
end

local function goldens(vm)
    for _, c in ipairs(G.classes()) do
        it(
            c.class .. ": compiled scripts, script IDs and the import parse are byte-identical to the golden #pin" .. vm,
            function()
                local H = boot(c.class)
                local packs = H.Hekili.DB.profile.packs
                local out, entries, scripts = {}, 0, 0
                for _, p in ipairs(c.packs) do
                    assert(packs[p], c.class .. " has no pack " .. p)
                    entries = entries + count(packs[p].lists)
                    out[#out + 1] = "[[pack " .. G.quote(p) .. "]]"
                    local d = G.compileDump(H, p) -- before any import (the importer's CheckWindows touches no script)
                    for _, l in ipairs(d) do
                        if l:match("^%[script") then
                            scripts = scripts + 1
                        end
                    end
                    append(out, d)
                    append(out, G.packDump(H, p))
                    append(out, G.importDump(H, p))
                end
                -- the item pack's scripts (Scripts.lua LoadItemScripts: "UseItems:<list>:<i>") and its aggregates
                out[#out + 1] = "[[use items]]"
                append(out, G.compileDump(H, "UseItems"))
                append(out, G.packDump(H, "UseItems"))
                table.insert(
                    out,
                    1,
                    ("# %s: %d priorities, %d entries (sequence members included), %d scripts"):format(
                        c.class,
                        #c.packs,
                        entries,
                        scripts
                    )
                )
                G.check(G.DIR .. c.class:lower() .. ".txt", out)
            end
        )
    end
end

-- once per VM: make test's LuaJIT pass runs the first, its PUC pass (`--tags=puc`) the second. The two proofs below
-- (#slow: make test, not test-fast) run on LuaJIT only; their goldens are canonical, so the PUC copy of the class
-- goldens covers what they hold.
describe("every shipped priority's APL", function()
    goldens(" #puc")
end)

describe("every shipped priority's APL", function()
    goldens("")

    -- P6: ConvertScript walks newModifiers with `pairs`, so a rebuilt table (lane C1 fills it from the contract) may walk
    -- in another order. Two other walks: a copy inserted in reverse order into a pre-sized table (another hash part, as
    -- a rebuilt table would be), and the original walked backwards (ConvertScript's `pairs` swapped for that one table). Every class's canonical compile
    -- stays the same; the raw SpecialMods / Variables text follows the walk, which is why the golden holds them sorted
    -- (helpers/apl_golden.lua canonScript). A today-only proof: it reads ConvertScript's newModifiers upvalue; lane C1
    -- may retire it once the table comes from the contract.
    it(
        "compiles the same under any newModifiers walk order; only SpecialMods and Variables order follow it #pin #slow",
        function()
            local rawChanged, orders = 0, 0
            for _, c in ipairs(G.classes()) do
                local H = boot(c.class)
                local CS = H.Hekili.Scripts.ConvertScript
                local idx
                for i = 1, 200 do
                    local name = debug.getupvalue(CS, i)
                    if name == "newModifiers" or not name then
                        idx = name and i
                        break
                    end
                end
                assert(idx, "ConvertScript has no newModifiers upvalue")
                local _, orig = debug.getupvalue(CS, idx)
                local env = getfenv(CS)
                local keys = {}
                for k in pairs(orig) do
                    keys[#keys + 1] = k
                end
                table.sort(keys)
                local function walk(t)
                    local o = {}
                    for k in pairs(t) do
                        o[#o + 1] = k
                    end
                    return o
                end
                local function raw()
                    local o = {}
                    for id, s in pairs(H.Hekili.Scripts.DB) do
                        o[id] = s.SpecialMods .. "|" .. table.concat(s.Variables or {}, ",")
                    end
                    return o
                end
                local padded = {}
                for i = 1, 100 do
                    padded["zz" .. i] = true
                end
                for i = #keys, 1, -1 do
                    padded[keys[i]] = orig[keys[i]]
                end
                for i = 1, 100 do
                    padded["zz" .. i] = nil
                end
                local backwards = setmetatable({
                    pairs = function(t)
                        if t ~= orig then
                            return pairs(t)
                        end
                        local ks, i = walk(t), nil
                        i = #ks + 1
                        return function()
                            i = i - 1
                            if ks[i] ~= nil then
                                return ks[i], t[ks[i]]
                            end
                        end
                    end,
                }, { __index = env, __newindex = env })
                local base, raw0, order0 = compiled(H, c), raw(), table.concat(walk(orig), ",")
                for _, way in ipairs({ { copy = padded }, { copy = orig, env = backwards } }) do
                    if way.env or table.concat(walk(way.copy), ",") ~= order0 then
                        orders = orders + 1
                    end
                    debug.setupvalue(CS, idx, way.copy)
                    setfenv(CS, way.env or env)
                    local ok, err = pcall(H.Hekili.LoadScripts, H.Hekili)
                    debug.setupvalue(CS, idx, orig)
                    setfenv(CS, env)
                    assert(ok, err)
                    local now = compiled(H, c)
                    for _, p in ipairs(c.packs) do
                        assert.are.equal(base[p], now[p], c.class .. " " .. p .. ": the canonical compile moved")
                    end
                    for id, v in pairs(raw()) do
                        if raw0[id] ~= v then
                            rawChanged = rawChanged + 1
                        end
                    end
                end
                H.Hekili:LoadScripts()
            end
            assert.is_true(orders > 0, "no copy walked in another order: the test proves nothing")
            assert.is_true(rawChanged > 0, "no raw SpecialMods / Variables moved: the reorder did not bite")
        end
    )

    -- P5b: the importer runs SpaceOut on the nine condition keys, so Import of a built-in priority's text stores every
    -- condition re-spaced (exactly SpaceOut of the shipped value: its Sanitize changes no shipped line). Compiled from the
    -- imported lists, the scripts' text fields differ in their spaces only, except the differences pinned in
    -- fixtures/apl_golden/p5b_reimport.txt (a variable line gains op=set, a number option stays a string, EmulateSyntax
    -- wraps a spaced `variable.x` in safebool, a spaced `min (` becomes an element).
    it(
        "Import re-spaces every shipped condition; the compile moves only in spaces and the pinned rows #pin #slow",
        function()
            local KEYS =
                { "criteria", "target_if", "value", "value_else", "sec", "wait", "strict_if", "label_if", "icon_if" }
            local values, respaced, notSpaceOut, rows = 0, 0, {}, {}
            for _, c in ipairs(G.classes()) do
                local H = boot(c.class)
                local SpaceOut = H.ns.SpaceOut
                local packs = H.Hekili.DB.profile.packs
                local base, saved = {}, {}
                for _, p in ipairs(c.packs) do
                    base[p] = G.compileDump(H, p)
                end
                for _, p in ipairs(c.packs) do
                    local pk = packs[p]
                    local got = H.Hekili:ImportSimcAPL(nil, nil, (pk.profile:gsub('"', "")))
                    local function walk(a, b, where)
                        for _, k in ipairs(KEYS) do
                            if a[k] ~= nil then
                                values = values + 1
                                if b[k] ~= a[k] then
                                    respaced = respaced + 1
                                end
                                if b[k] ~= SpaceOut(a[k]) then
                                    notSpaceOut[#notSpaceOut + 1] = where .. "." .. k
                                end
                            end
                        end
                        for j, m in ipairs(a.steps or {}) do
                            walk(m, b.steps[j], where .. ".steps[" .. j .. "]")
                        end
                    end
                    for l, es in pairs(pk.lists) do
                        for i, e in ipairs(es) do
                            walk(e, got[l][i], p .. ":" .. l .. ":" .. i)
                        end
                    end
                    saved[p], pk.lists = pk.lists, got
                end
                H.Hekili:LoadScripts()
                for _, p in ipairs(c.packs) do
                    local was, header = {}, nil
                    for _, l in ipairs(base[p]) do
                        if l:match("^%[") then
                            header = l
                        else
                            was[header .. " " .. l:match("^([^=]*) =")] = l
                        end
                    end
                    for _, l in ipairs(G.compileDump(H, p)) do
                        if l:match("^%[") then
                            header = l
                        else
                            local key = header .. " " .. l:match("^([^=]*) =")
                            local w = was[key]
                            was[key] = nil
                            if w ~= l and (w or ""):gsub(" ", "") ~= l:gsub(" ", "") then
                                rows[#rows + 1] = header .. " " .. tostring(w) .. "  ->  " .. l
                            end
                        end
                    end
                    for key, w in pairs(was) do
                        rows[#rows + 1] = key:match("^(.-%]) ") .. " " .. w .. "  ->  (gone)"
                    end
                    packs[p].lists = saved[p]
                end
                H.Hekili:LoadScripts()
            end
            assert.are.same({}, notSpaceOut)
            assert.is_true(respaced > 0 and respaced <= values)
            table.sort(rows)
            table.insert(rows, 1, ("# %d shipped condition values, %d re-spaced by Import"):format(values, respaced))
            G.check(G.DIR .. "p5b_reimport.txt", rows)
        end
    )
end)
