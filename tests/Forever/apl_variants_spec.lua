-- tests/Forever/apl_variants_spec.lua (APL editor lane T0, code design section 5; owner rule apl-core-change-testing):
-- about 2,000 seeded variant lines through today's import and compile paths, byte-identical to the goldens in
-- tests/Forever/fixtures/apl_golden/variants_<group>.txt. The groups (helpers/apl_golden.lua M.groups): changed copies
-- of every class's real lines; every option key (newModifiers, the importer's and make_pack's, code design P4, and an
-- unknown one) with conditions, numbers, empty values, `;` `,` `|` `||` and texture escapes (P5); the operator and
-- precedence cases (& | ! brackets, the `!(x)>y` quirk, <? >?, %, ^, @) in three spacings; "# Caption::Description"
-- comments and sequence and window lines. Each variant is imported (ImportSimcAPL) and loaded as the only priority
-- (LoadScripts: MarkPure, CheckWindows, LoadSequences run); the golden holds its stored lists, warnings, compiled
-- scripts, script IDs, the errors and prints it caused, and a raise if one escaped.
-- The generator is seeded and VM-independent (no math.random): the same lines on LuaJIT and PUC.
-- Regenerate: see tests/Forever/apl_golden_spec.lua. A larger run for old-vs-new (the runner tier): APL_VARIANTS_SCALE=100
-- APL_VARIANTS_OUT=<dir> writes the dumps to <dir> instead of comparing; run it on both trees and `diff -r` the two.
local G = require("Forever.helpers.apl_golden")

local SCALE = tonumber(os.getenv("APL_VARIANTS_SCALE") or "") or 1
local OUT = os.getenv("APL_VARIANTS_OUT")

local booted = {}
local function boot(class)
    booted[class] = booted[class] or G.boot(class)
    return booted[class]
end

describe("the APL variants", function()
    it("cover every newModifiers key (the frozen key list lacks none) #pin", function()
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
        it(g.name .. ": " .. #g.variants .. " variants import and compile as the golden #pin", function()
            local H = boot(g.class)
            local out = {}
            for i, v in ipairs(g.variants) do
                for _, l in ipairs(G.variantDump(H, v, i)) do
                    out[#out + 1] = l
                end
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
end)
