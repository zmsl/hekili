-- tests/Forever/apl_compiler_raise_spec.lua (lane FINAL-FIX, the 1.3.0 review's I2): a text that raises inside the
-- compiler costs its own entry only. Before, EmulateSyntax's counters (its depth, the calculations it is in) stayed where
-- the raise left them, and every line compiled after it was read wrongly until a reload: comments stayed in, `<?` made
-- its sides a yes/no.
-- 1. The one text that raised by itself: a condition, or a bracket in one, that begins with `=`, `!=` or `~=`.
-- 2. Whatever raises: a planted raise at every place where the compiler loads a piece of the bad text, by every way in.
-- 3. The variants of helpers/apl_golden.lua for every class and made-up conditions, each after such a raise: compiled
--    byte for byte as without one.
local G = require("Forever.helpers.apl_golden")
local Apl = {}
assert(loadfile("src/Hekili/Engine/Schema/Apl.lua"))("Hekili", Apl)
Apl = Apl.Apl

local BAD = "moving&(rage>((12345+rage)*2)|moving)" -- the plant raises on a piece with the 12345, some brackets deep
local COMMENT = "rage>5 -- why\n&moving"
local GOOD = { -- what reads the counters
    { action = "wait", criteria = COMMENT },
    { action = "wait", criteria = "rage<?5>2" },
    { action = "wait", criteria = "((moving&rage))|@(moving)>2", sec = "rage<?(moving&40|5) -- why" },
    { action = "wait", criteria = "rage>=(moving&40|5)", strict_if = "rage|moving" },
    {
        action = "variable",
        var_name = "a",
        op = "setif",
        criteria = "max(moving-1,2)>1",
        value = "rage|5",
        value_else = "(rage>?moving)",
    },
    { action = "rend", target_if = COMMENT, criteria = "!(rage)>1" },
    { action = "rend", target_if = "rage<?5>2" },
}

local function body(vm)
    local H, Hk, S
    local plant = {}

    local function boot(class)
        H = G.boot(class)
        H.faultsExpected = true
        Hk, S = H.Hekili, H.Hekili.Scripts
        local load = Hk.Loadstring
        Hk.Loadstring = function(self, text)
            if plant.at and text:find("12345", 1, true) then
                plant.at = plant.at - 1
                if plant.at == 0 then
                    plant.at, plant.fired = nil, true
                    error("planted")
                end
            end
            return load(self, text)
        end
    end

    local function compiled(entry)
        return table.concat(G.serialize("", G.canonScript(S.ConvertScript(entry, true, "raise:default:1"))), "\n")
    end
    local function all()
        local out = {}
        for i, entry in ipairs(GOOD) do
            out[i] = compiled(entry)
        end
        return out
    end
    -- runs `bad` with a raise at the `at`-th piece; its answer, and whether it came to that
    local function raise(bad, at)
        plant.at, plant.fired = at, false
        local got = bad()
        plant.at = nil
        return got, plant.fired
    end

    local function entry(e)
        return function()
            return S.ConvertScript(e, true, "raise:default:2").Error
        end
    end
    -- the ways into the compiler. `goes`: the entry goes on without its Target Condition, so it has no error
    local WAYS = {
        { "a condition", entry({ action = "wait", criteria = BAD }) },
        { "a side of <?", entry({ action = "wait", criteria = "rage<?(" .. BAD .. ")>2" }) },
        { "an argument", entry({ action = "wait", criteria = "max(" .. BAD .. ",2)>1" }) },
        { "a number option", entry({ action = "wait", criteria = "moving", sec = BAD }) },
        { "a yes/no option", entry({ action = "wait", criteria = "moving", strict_if = BAD }) },
        { "a variable", entry({ action = "variable", var_name = "a", value = BAD }) },
        { "a Target Condition", entry({ action = "rend", target_if = BAD }) },
        {
            "a Target Condition beside Conditions",
            entry({ action = "rend", target_if = BAD, criteria = "moving" }),
            goes = true,
        },
        {
            "the editors' own check",
            function()
                -- its last look at the whole text is outside its net: only the plant raises there, a Loadstring never does
                local _, err = pcall(S.TargetError, S, { action = "rend", target_if = BAD })
                return err
            end,
        },
    }

    describe("for a Warrior", function()
        lazy_setup(function()
            boot("WARRIOR")
        end)

        it("a condition that begins with = has its own error, and the next lines none" .. vm, function()
            local want = all()
            for i = 1, 2 do
                assert.is_nil(S.ConvertScript(GOOD[i], true, "raise:default:1").Error)
            end
            for _, bad in ipairs({
                "=(rage+1)",
                "!=(rage+1)",
                "~=(rage+1)",
                "moving&(=(rage+1))",
                "(!=(rage*2))|moving",
                "rage>(=(moving&5))",
                "max(=(rage+1),2)>1",
                "rage<?(=(rage+1))>2",
            }) do
                local s = S.ConvertScript({ action = "wait", criteria = bad, sec = bad }, true, "raise:default:2")
                assert(s.Error, bad)
                assert(not s.Error:find("attempt to", 1, true) and not s.Error:find("Scripts.lua", 1, true), s.Error)
                assert(s.Emulated and s.Modifiers["error:sec"], bad) -- it was read to its end
                assert.are.same(want, all(), bad)
                assert(S:TargetError({ action = "rend", target_if = bad }), bad)
                assert.are.same(want, all(), bad)
            end
        end)

        it("a raise anywhere in the compiler, by any way in, leaves nothing behind" .. vm, function()
            local want, id = all(), Hk.State.scriptID
            for _, way in ipairs(WAYS) do
                local at, fired = 0, true
                while fired do
                    at = at + 1
                    local got
                    got, fired = raise(way[2], at)
                    if fired and not way.goes then
                        assert(got and got:find("planted", 1, true), way[1])
                    end
                    assert.are.same(want, all(), way[1] .. ", piece " .. at)
                    assert.are.equal(id, Hk.State.scriptID)
                    assert.is_falsy(Hk.LoadingScripts)
                end
                assert(at > 3, way[1] .. ": " .. at)
            end
        end)

        it("and the same entry goes on well after its Target Condition raised" .. vm, function()
            local bare = S.ConvertScript({ action = "rend", criteria = COMMENT }, true, "raise:default:1")
            local with
            local _, fired = raise(function()
                with =
                    S.ConvertScript({ action = "rend", criteria = COMMENT, target_if = BAD }, true, "raise:default:1")
            end, 1)
            assert.is_true(fired)
            assert.is_nil(bare.Error)
            assert.is_nil(with.Error)
            assert.are.equal(bare.Emulated, with.Emulated)
            assert.are.equal(bare.RecheckScript, with.RecheckScript)
        end)

        it("an imported priority loses the one line, at every load" .. vm, function()
            local text = "actions=wait,sec=1,if=%s\nactions+=/wait,sec=2,if=rage<?5>2\n"
                .. "actions+=/variable,name=a,value=rage|5\nactions+=/rend,if=(moving&rage)|rage>?2>1\n"
            local function load(bad, at)
                plant.at, plant.fired = nil, false
                local lists = Hk:ImportSimcAPL(nil, nil, text:format(bad))
                table.insert(lists.default, 2, { action = "wait", criteria = COMMENT, enabled = true })
                Hk.DB.profile.packs.raise =
                    { spec = Hk.DB.profile.packs[H.PACK].spec, lists = lists, builtIn = false, profile = text }
                local out = {}
                for i = 1, 2 do
                    plant.at = at
                    Hk:LoadScripts()
                    plant.at = nil
                    out[i] = {}
                    for n = 2, #lists.default do
                        out[i][n] = table.concat(G.serialize("", G.canonScript(S.DB["raise:default:" .. n])), "\n")
                    end
                end
                local err = S.DB["raise:default:1"].Error
                Hk.DB.profile.packs.raise = nil
                return out, err
            end
            local want = load("moving")
            assert.are.same(want[1], want[2])
            local got, err = load("=(rage+1)")
            assert(err)
            assert.are.same(want, got)
            got, err = load(BAD, 2)
            assert(err:find("planted", 1, true))
            assert.are.same(want, got)
            Hk:LoadScripts()
        end)
    end)

    it("every variant line compiles after a raise as it does alone" .. vm, function()
        local lists, seed = {}, 20261225
        local function r(n)
            seed = seed * 16807 % 2147483647
            return seed % n + 1
        end
        for _, g in ipairs(G.groups(1)) do
            local list = lists[g.class] or {}
            lists[g.class] = list
            for _, v in ipairs(g.variants) do
                for l in v.text:gmatch("[^\r\n]+") do
                    if l:match("^actions") then
                        for k, value in pairs(Apl.ParseLine((l:gsub("^[%w_%.]+%+?=/?", "", 1)))) do
                            local row = Apl.KEYS[k]
                            if
                                row
                                and (row.control == "cond" or row.control == "expr")
                                and type(value) == "string"
                                and value ~= ""
                            then
                                list[Apl.ToText(k, value)] = true
                            end
                        end
                    end
                end
            end
        end
        local TERMS =
            { "rage", "5", "moving", "time", "variable.a", "(moving&40|5)", "(rage+1)", "floor(rage/30)", "=(rage+1)" }
        local SIGNS =
            { "&", "|", ">", "<=", "=", "!=", "+", "-", "*", "/", "^", "<?", ">?", " and ", " -- why\n&", "&!", ">@" }
        for _ = 1, 3000 do
            local text = TERMS[r(#TERMS)]
            for _ = 1, r(4) do
                text = text .. SIGNS[r(#SIGNS)] .. TERMS[r(#TERMS)]
                text = r(4) == 1 and "(" .. text .. ")" or text
            end
            lists.WARRIOR[text] = true
        end

        local texts, raised = 0, 0
        for _, c in ipairs(G.classes()) do
            boot(c.class)
            local sorted, alone = {}, {}
            for text in pairs(lists[c.class] or {}) do
                sorted[#sorted + 1] = text
            end
            table.sort(sorted)
            local function read(text)
                return compiled({ action = "wait", criteria = text, sec = text, strict_if = text })
            end
            for i, text in ipairs(sorted) do -- first all of them alone, so that no raise is behind them
                alone[i] = read(text)
                assert(alone[i]:find("\n.EmuPreSim = ", 1, true), text) -- else the compiler itself raised on it
            end
            for i, text in ipairs(sorted) do
                local way = WAYS[r(#WAYS)]
                local _, fired = raise(way[2], r(4))
                assert(fired, way[1])
                raised = raised + 1
                local got = read(text)
                if got ~= alone[i] then
                    assert.are.equal(alone[i], got, text)
                end
            end
            texts = texts + #sorted
        end
        print(("apl_compiler_raise%s: %d texts, each after one of %d raises"):format(vm, texts, raised))
        assert.is_true(texts > 3500)
    end)
end

describe("a text that raises in the compiler", function()
    body("")
end)
describe("a text that raises in the compiler", function()
    body(" #puc")
end)
