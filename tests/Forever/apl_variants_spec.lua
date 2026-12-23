-- tests/Forever/apl_variants_spec.lua (APL editor lane T0, code design section 5; owner rule apl-core-change-testing):
-- about 2,300 seeded variant lines through today's import and compile paths, byte-identical to the goldens in
-- tests/Forever/fixtures/apl_golden/variants_<group>.txt. The groups (helpers/apl_golden.lua M.groups): changed copies
-- of every class's real lines; every option key (newModifiers, the importer's and make_pack's, code design P4, and an
-- unknown one) with conditions, numbers, empty values, `;` `,` `|` `||` and texture escapes (P5); the operator and
-- precedence cases (& | ! brackets, the `!(x)>y` quirk, <? >?, %, ^, @) in three spacings; "# Caption::Description"
-- comments and sequence and window lines; the importer's syntax paths (name= aliases, spaces around keys, malformed
-- lines, CRLF, use_item, wait_for_cooldown) and direct Hekili:ParseActionList calls. Each variant is imported
-- (ImportSimcAPL) and loaded as the only priority (LoadScripts: MarkPure, CheckWindows, LoadSequences run); the golden
-- holds its stored lists, warnings, compiled scripts, script IDs, the errors and prints it caused, and a raise if one
-- escaped. The generator is seeded and VM-independent (no math.random), and its inputs are frozen
-- (fixtures/apl_golden/variant_inputs.lua), so the same lines on LuaJIT and PUC, whatever the shipped APLs become.
-- Every parse the variants cause is also held equal to the frozen copy of today's parser (helpers/apl_parser_t0.lua).
-- What moved since T0, each a cure (lane MINMAX): `<?` and `>?` take the sides the condition tree reads; `strict_if=x|y` types
-- its names; and four texts with a comparison in a bracket or behind an `@` (`(rage>moving)` and kin), which was not read there:
-- two were errors and load, one setting got its safenum( ), one `@` lost a needless one. Number fields are as they were (L2496).
-- And a yes/no as an argument of min( ) or max( ) is typed as a number.
-- Both VMs: the `#puc` copy runs in make test's PUC pass. Regenerate: see tests/Forever/apl_golden_spec.lua.
-- The runner tier (old against new at about 200,000 variants): `make apl-variants-scaled` (APL_VARIANTS_SCALE,
-- APL_VARIANTS_OUT) writes the dumps instead of comparing, on each tree; `diff -r` the two directories.
local G = require("Forever.helpers.apl_golden")
local frozenParser = require("Forever.helpers.apl_parser_t0")

local SCALE = tonumber(os.getenv("APL_VARIANTS_SCALE") or "") or 1
local OUT = os.getenv("APL_VARIANTS_OUT")

-- one instance per class and per copy (VM tag): the engine reports some errors once per script ID an instance, so the
-- two copies run in one process (a run by path with no tags) must not share one
local booted = {}
local function boot(class, vm)
    local key = class .. (vm or "")
    booted[key] = booted[key] or G.boot(class)
    return booted[key]
end

-- an upvalue of `f` or of a function it closes over, by name (the frozen parser's dependencies)
local function upvalue(f, name, depth)
    for i = 1, 200 do
        local n, v = debug.getupvalue(f, i)
        if not n then
            break
        end
        if n == name then
            return v
        end
        if type(v) == "function" and depth > 0 then
            local got = upvalue(v, name, depth - 1)
            if got ~= nil then
                return got
            end
        end
    end
end

-- the frozen parser bound to the booted instance's registry, Sanitize, SpaceOut and locale
local parsers = {}
local function frozen(H)
    if not parsers[H] then
        local live = H.Hekili.ParseActionList
        local deps =
            { wipe = H.env.wipe or table.wipe, SpaceOut = H.ns.SpaceOut, L = H.ns.L, orderedPairs = H.ns.orderedPairs }
        deps.Registry = upvalue(live, "Registry", 2)
        deps.Sanitize = upvalue(live, "Sanitize", 2)
        deps.ignore_actions = upvalue(live, "ignore_actions", 2)
        for _, k in ipairs({ "Registry", "Sanitize", "ignore_actions", "wipe", "SpaceOut", "L", "orderedPairs" }) do
            assert(
                deps[k] ~= nil,
                "the frozen parser lacks " .. k .. ": point it at where the live parser keeps it now"
            )
        end
        parsers[H] = frozenParser(deps)
    end
    return parsers[H]
end

-- how often the frozen parser's faults that lane IMPORT-FIX ended show in each group, and the readings of target_if that
-- lane TIF-E changed on purpose (helpers/apl_golden.lua importFixes)
local FIXED = {
    keys = { moving = 9, only_cwc = 2, target_if = 1 },
    syntax = { action = 6, target_if = 6 },
    operators = { target_if = 45 },
    real_druid = { target_if = 8 },
    real_hunter = { space = 1, target_if = 13 },
    real_mage = { target_if = 10 },
    real_paladin = { target_if = 6 },
    real_priest = { target_if = 7 },
    real_rogue = { target_if = 13 },
    real_shaman = { target_if = 4 },
    real_warlock = { target_if = 17 },
    real_warrior = { target_if = 10 },
}

local function body(vm)
    it("cover every newModifiers key (the frozen key list lacks none) #pin" .. vm, function()
        -- a today-only check: lane C1 points it at the contract's key rows
        local have, missing = {}, {}
        for _, k in ipairs(G.KEYS) do
            have[k] = true
        end
        for k in pairs(G.newModifiers(boot(G.SYNTH_CLASS))) do
            if not have[k] then
                missing[#missing + 1] = k
            end
        end
        table.sort(missing)
        assert.are.same({}, missing)
    end)

    for _, g in ipairs(G.groups(SCALE)) do
        it(g.name .. ": " .. #g.variants .. " variants import and compile as the golden #pin" .. vm, function()
            local H = boot(g.class, vm)
            local Hk, P = H.Hekili, frozen(H)
            local live, calls, differ, fixed = Hk.ParseActionList, 0, {}, {}
            -- every parse a variant causes (ImportSimcAPL's per list, a direct call), against the frozen copy
            Hk.ParseActionList = function(self, list, whole)
                local out, warnings = live(self, list, whole)
                local told -- without the note on min: and max: (lane TIF-E)
                for _, w in ipairs(warnings or {}) do
                    if not w:find("cannot compare enemies", 1, true) then
                        told = told or {}
                        told[#told + 1] = w
                    end
                end
                local got = table.concat(G.serialize("out", out), "\n") .. table.concat(G.serialize("w", told), "\n")
                local fo, fw = P.ParseActionList(list, whole)
                for _, e in ipairs(fo or {}) do
                    G.importFixes(e, list, fixed) -- the named differences: that reading's own faults
                end
                local want = table.concat(G.serialize("out", fo), "\n") .. table.concat(G.serialize("w", fw), "\n")
                calls = calls + 1
                if got ~= want and #differ < 10 then
                    differ[#differ + 1] = G.quote(list) .. "\n  live:   " .. got .. "\n  frozen: " .. want
                end
                return out, warnings
            end
            local out = {}
            local ok, err = pcall(function()
                for i, v in ipairs(g.variants) do
                    for _, l in ipairs(G.variantDump(H, v, i, g.name)) do
                        out[#out + 1] = l
                    end
                end
            end)
            Hk.ParseActionList = live
            assert(ok, err)
            assert.is_true(calls >= #g.variants)
            assert.are.same({}, differ, "the live parser differs from the frozen copy of today's")
            if SCALE == 1 then
                assert.are.same(FIXED[g.name] or {}, fixed, "the frozen parser's named faults, counted")
            end
            if OUT then
                local f = assert(io.open(OUT .. "/variants_" .. g.name .. ".txt", "wb"))
                f:write(table.concat(out, "\n") .. "\n")
                f:close()
            else
                assert(SCALE == 1, "APL_VARIANTS_SCALE needs APL_VARIANTS_OUT: the goldens hold the fast tier only")
                G.check(G.DIR .. "variants_" .. g.name .. ".txt", out)
            end
        end)
    end
end

-- once per VM: make test's LuaJIT pass runs the first, its PUC pass (`--tags=puc`) the second
describe("the APL variants", function()
    body("")
end)
describe("the APL variants", function()
    body(" #puc")
end)
