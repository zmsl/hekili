-- tests/Forever/apl_make_pack_spec.lua (L2409 lane C1, owner decision D7, code design section 4 "copies kept on purpose";
-- matrix V56, V71): tools/make_pack.lua keeps its own parser and writer (D7: it is not moved onto the contract), so this
-- holds the two equal on every line make_pack builds into a shipped priority, on the syntax path (no Sanitize, no
-- SpaceOut: P5b). Apl.ParseLine equals make_pack's entry, Apl.LineText its text, Apl.Unparse its unparse, and every line
-- the wowsims translator wrote (the .simc files) and make_pack writes back parses with no note and no key without a row.
-- The differences that exist are named below, each counted, so a new one fails.
local mpLoad = function(...)
    return assert(loadfile("tools/make_pack.lua"))(...)
end
local mp = mpLoad("lib")
local G = require("Forever.helpers.apl_golden")

local Apl
do
    local ns = {}
    assert(loadfile("src/Hekili/Engine/Schema/Apl.lua"))("Hekili", ns)
    Apl = ns.Apl
end

-- every shipped pack's records (make_pack's own load: its simc after imports, its lists)
local PACKS = {}
for _, c in ipairs(G.classes()) do
    for _, p in ipairs(mpLoad("lists", c.class:lower())) do
        PACKS[#PACKS + 1] = p
    end
end

-- the named differences (counted by the spec):
-- N1 enabled: make_pack's line entry holds enabled = true; the importer's syntax step sets none (ImportSimcAPL does).
-- N2 numbers: make_pack makes a number of every option it does not keep verbatim; the importer only of store=number keys
--    (max_cycle_targets, pure, start_on_first, hold_off_gcd stay text: T0's P5b finding).
-- N3 pipes: make_pack doubles `|` in criteria, value and interrupt_if only; the importer in every value. Compared in text
--    form (ToText), where both are single.
-- N4 make_pack's text and unparse drop interrupt_if (tools/make_pack.lua text(): no clause for it), so a pack built
--    through an import (its simc = unparse(lists)) would lose the key from its Source text (none does today: only the
--    Druid manifest imports, and no Druid line has interrupt_if). A make_pack defect, not fixed here (D7: make_pack is
--    not this lane's); LineText writes it.
local function canon(e, dropEnabled)
    local out = {}
    for k, v in pairs(e) do
        if k == "steps" then
            out.steps = {}
            for i, m in ipairs(v) do
                out.steps[i] = canon(m, dropEnabled)
            end
        elseif not (dropEnabled and k == "enabled") then
            out[k] = tostring(Apl.ToText(k, v)) -- N2, N3
        end
    end
    return out
end

local function bodyOf(line)
    return line:match("^actions%.?[%w_]*%+?=/?(.+)$")
end

local function withoutInterruptIf(e)
    local c = {}
    for k, v in pairs(e) do
        c[k] = v
    end
    c.interrupt_if = nil
    if e.steps then
        c.steps = {}
        for i, m in ipairs(e.steps) do
            c.steps[i] = withoutInterruptIf(m)
        end
    end
    return c
end

local function body(vm)
    describe("make_pack and the APL contract agree (D7)" .. vm, function()
        it("ParseLine equals make_pack's entry on every shipped line (N1-N3 named)" .. vm, function()
            local differ, n, n1 = {}, 0, 0
            for _, p in ipairs(PACKS) do
                for line in p.simc:gmatch("[^\n]+") do
                    local b = bodyOf(line)
                    if b then
                        n = n + 1
                        local lists = mp.parse(line .. "\n")
                        local _, entries = next(lists)
                        local want = entries[1]
                        n1 = n1 + (want.enabled == true and 1 or 0)
                        local got = Apl.ParseLine(b)
                        local a = table.concat(G.serialize("e", canon(got)), "\n")
                        local w = table.concat(G.serialize("e", canon(want, true)), "\n")
                        if a ~= w and #differ < 5 then
                            differ[#differ + 1] = p.name
                                .. ": "
                                .. G.quote(line)
                                .. "\n  ParseLine: "
                                .. a
                                .. "\n  make_pack: "
                                .. w
                        end
                    end
                end
            end
            assert.is_true(n > 1200, n)
            assert.are.equal(n, n1) -- N1 on every line
            assert.are.same({}, differ)
        end)

        it(
            "LineText equals make_pack's text, and Unparse its unparse, on every shipped pack (N4 named)" .. vm,
            function()
                local differ, lines, n4 = {}, 0, 0
                for _, p in ipairs(PACKS) do
                    local cut = {}
                    for name, entries in pairs(p.lists) do
                        cut[name] = {}
                        for i, e in ipairs(entries) do
                            lines = lines + 1
                            cut[name][i] = withoutInterruptIf(e)
                            local mine = Apl.LineText(e)
                            local theirs = mp.unparse({ default = { e } }):match("^actions=(.*)\n$")
                            if e.interrupt_if then -- N4: make_pack's text has no interrupt_if; the rest is the same
                                n4 = n4 + 1
                                assert.are_not.equal(theirs, mine)
                                mine = Apl.LineText(cut[name][i])
                            end
                            if mine ~= theirs and #differ < 5 then
                                differ[#differ + 1] = p.name .. "\n  LineText:  " .. mine .. "\n  make_pack: " .. theirs
                            end
                        end
                    end
                    if Apl.Unparse(cut) ~= mp.unparse(p.lists) and #differ < 5 then
                        differ[#differ + 1] = p.name .. ": Unparse differs from make_pack's unparse"
                    end
                end
                assert.is_true(lines > 1200, lines)
                assert.are.equal(11, n4) -- the shipped interrupt_if= lines (Mage x8, Shadow, Affliction, ...)
                assert.are.same({}, differ)
            end
        )

        it(
            "every line the translator wrote and make_pack writes back parses with no note and no unknown key" .. vm,
            function()
                local bad, n = {}, 0
                local function check(where, b)
                    n = n + 1
                    local e, notes = Apl.ParseLine(b)
                    local unknown = {}
                    local function keys(x)
                        for k in pairs(x) do
                            if k ~= "steps" and not Apl.KEYS[k] then
                                unknown[#unknown + 1] = k
                            end
                        end
                        for _, m in ipairs(x.steps or {}) do
                            keys(m)
                        end
                    end
                    keys(e)
                    if (#notes > 0 or #unknown > 0) and #bad < 5 then
                        bad[#bad + 1] = where
                            .. ": "
                            .. G.quote(b)
                            .. " notes "
                            .. #notes
                            .. " unknown "
                            .. table.concat(unknown, ",")
                    end
                end
                for _, p in ipairs(PACKS) do
                    for line in p.simc:gmatch("[^\n]+") do
                        if bodyOf(line) then
                            check(p.name, bodyOf(line))
                        end
                    end
                    for line in mp.unparse(p.lists):gmatch("[^\n]+") do
                        check(p.name .. " (unparse)", bodyOf(line))
                    end
                end
                assert.is_true(n > 2400, n)
                assert.are.same({}, bad)
            end
        )
    end)
end

-- once per VM: make test's LuaJIT pass runs the first, its PUC pass (`--tags=puc`) the second
body(" #puc")
body("")
