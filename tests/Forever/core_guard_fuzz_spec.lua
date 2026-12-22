-- tests/Forever/core_guard_fuzz_spec.lua (L2465): the guarded condition and recheck against the bare compiled function,
-- over T0's variants (helpers/apl_golden.lua) and a grammar of terms that go bad: `variable.odd` is a number at the load
-- and then nothing, a yes, a no or a table, `variable.zero` 0, and x/0 raises as in the game (harness/div_zero.lua).
-- Where the bare call answers, the guarded one gives the same answer and the same times and counts nothing; where it
-- raises, the answer is false (no times), one fault is counted, and nothing gets out. Seeded.
-- And what a line means does not depend on when it was loaded: each text loaded with its divisor at 0, at 5 and at
-- -0.5 compiles to the same and answers the same.
-- CORE_GUARD_SCALE=20 multiplies the texts.
local Apl = {}
assert(loadfile("src/Hekili/Engine/Schema/Apl.lua"))("Hekili", Apl)
Apl = Apl.Apl
local G = require("Forever.helpers.apl_golden")
local SCALE = tonumber(os.getenv("CORE_GUARD_SCALE") or "") or 1
local ID = "fuzz:default:1"

local function rng(seed)
    local x = seed
    return function(n)
        x = x * 16807 % 2147483647
        return x % n + 1
    end
end

-- every condition and number option of an entry and of a sequence's steps
local function conditions(entry, out)
    for k, v in pairs(entry) do
        local row = Apl.KEYS[k]
        if row and (row.control == "cond" or row.control == "expr") and type(v) == "string" then
            out[#out + 1] = Apl.ToText(k, v)
        end
    end
    for _, m in ipairs(entry.steps or {}) do
        conditions(m, out)
    end
end

local YES = { "buff.battle_shout.up", "buff.battle_shout.down", "moving", "variable.odd", "settings.nothing" }
local NUM = {
    "rage",
    "rage.deficit",
    "time",
    "cooldown.bloodrage.remains",
    "buff.battle_shout.remains",
    "active_enemies",
    "variable.odd",
    "variable.odd",
    "variable.zero",
    "settings.nothing",
}
local function own(r, depth)
    local num, yes
    local function pick(t)
        return t[r(#t)]
    end
    num = function(d)
        local k = r(d > 0 and (depth and 10 or 8) or 4)
        if k == 1 then
            return tostring(r(60))
        elseif k <= 4 then
            return pick(NUM)
        elseif k == 5 then
            return pick({ "floor", "ceil", "abs" }) .. "(" .. num(d - 1) .. ")"
        elseif k == 6 then
            return num(depth and d - 1 or 0) .. pick({ "<?", ">?" }) .. num(0)
        elseif k == 9 then
            return "(" .. num(d - 1) .. ")"
        elseif k == 10 then
            return num(d - 1) .. pick({ "/", "%", "*" }) .. pick({ "variable.zero", "(variable.zero*2)", num(0) })
        end
        return num(0) .. pick({ "+", "-", "*", "/", "/" }) .. num(d - 1)
    end
    yes = function(d)
        local k = r(d > 0 and 9 or 3)
        if k == 1 then
            return pick(YES)
        elseif k <= 4 then
            return num(depth or 1) .. pick({ ">", ">=", "<", "<=", "=", "!=" }) .. num(1)
        elseif k == 5 then
            return "!" .. yes(0)
        elseif k == 6 then
            return pick({ "", "!" }) .. "(" .. yes(d - 1) .. ")"
        end
        return yes(d - 1) .. pick({ "&", "|" }) .. yes(d - 1)
    end
    return yes(2)
end

local ODD = { 5, false, true, "table", "nil", 0 }
local function same(a, b)
    return rawequal(a, b) or a ~= a and b ~= b
end
local function pack(...)
    return { n = select("#", ...), ... }
end

local function body(vm)
    it("answers what the bare call answers, and false where that raises" .. vm, function()
        local lists = {}
        for _, g in ipairs(G.groups(SCALE)) do
            local list = lists[g.class] or {}
            lists[g.class] = list
            for _, v in ipairs(g.variants) do
                for l in v.text:gmatch("[^\r\n]+") do
                    if l:match("^actions") then
                        conditions(Apl.ParseLine((l:gsub("^[%w_%.]+%+?=/?", "", 1))), list)
                    end
                end
            end
        end
        local r = rng(20261222)
        for _ = 1, 3000 * SCALE do
            table.insert(lists.WARRIOR, own(r))
        end

        local texts, answered, raised, timed, untimed = 0, 0, 0, 0, 0
        for _, c in ipairs(G.classes()) do
            local H = G.boot(c.class, true)
            H.faultsExpected = true
            local S, st, vars, seen = H.Hekili.Scripts, H.Hekili.State, H.Hekili.Class.variables, {}
            local odd, zero = 5, 5
            vars.odd = function()
                return odd
            end
            vars.zero = function()
                return zero
            end
            for _, text in ipairs(lists[c.class] or {}) do
                if text ~= "" and not seen[text] then
                    seen[text], texts = true, texts + 1
                    odd, zero = 5, 5
                    S.DB[ID] = nil
                    local s = S.ConvertScript({ action = "wait", criteria = text }, true, ID)
                    S.DB[ID] = s
                    for i = 1, s.Error and 0 or #ODD do
                        odd, zero = ODD[i], i % 2
                        if odd == "table" then
                            odd = {}
                        elseif odd == "nil" then
                            odd = nil
                        end
                        st.offset = i * 3
                        local n = S.Faults
                        local bare = pack(pcall(s.Conditions))
                        local ok, got = pcall(S.CheckScript, S, ID)
                        assert(ok, text)
                        if bare[1] then
                            answered = answered + 1
                            assert(same(bare[2], got) and S.Faults == n, text)
                        else
                            raised = raised + 1
                            assert(got == false and S.Faults == n + 1 and s.Fault, text)
                        end
                        if s.Recheck then
                            n = S.Faults
                            bare = pack(pcall(s.Recheck))
                            local times = pack(pcall(S.RecheckTimes, S, s, s.Recheck))
                            assert(times[1], text)
                            if bare[1] then
                                timed = timed + 1
                                assert(bare.n == times.n and S.Faults == n, text)
                                for k = 2, bare.n do
                                    assert(same(bare[k], times[k]), text)
                                end
                            else
                                untimed = untimed + 1
                                assert(times.n == 1 and S.Faults == n + 1, text)
                            end
                        end
                    end
                end
            end
            st.offset = 0
        end
        print(
            ("core_guard_fuzz%s: %d texts; conditions %d answered, %d raised; rechecks %d gave times, %d raised"):format(
                vm,
                texts,
                answered,
                raised,
                timed,
                untimed
            )
        )
        assert.is_true(texts > 3500 and answered > 15000 and raised > 700 and timed > 10000 and untimed > 700)
    end)
end

local function loads(vm)
    it("compiles and answers the same whatever its divisor was while it loaded" .. vm, function()
        local H = G.boot("WARRIOR", true)
        H.faultsExpected = true
        local S, st, vars = H.Hekili.Scripts, H.Hekili.State, H.Hekili.Class.variables
        local zero
        vars.zero = function()
            return zero
        end
        vars.odd = function()
            return 7
        end
        local r, seen, texts, raised, other = rng(5011), {}, 0, 0, 0
        local function logged()
            local n = 0
            for _, k in ipairs(H.Hekili.ErrorKeys) do
                n = n + (k:find("Unable to compile", 1, true) and H.Hekili.ErrorDB[k].n or 0)
            end
            return n
        end
        for _ = 1, 3000 * SCALE do
            local text = own(r, 3)
            if not seen[text] then
                seen[text], texts = true, texts + 1
                local first, want, err
                for i, at in ipairs({ 5, 0, -0.5 }) do
                    local id = "fuzz:default:" .. i
                    zero = at
                    S.DB[id] = nil
                    local n = logged()
                    local s = S.ConvertScript({ action = "wait", criteria = text, sec = text }, true, id)
                    S.DB[id] = s
                    local got = {
                        s.Emulated or "",
                        s.RecheckScript or "",
                        s.ModEmulates.sec or "",
                        tostring(logged() - n),
                    }
                    for k in pairs(s.Elements or {}) do
                        got[#got + 1] = k
                    end
                    table.sort(got)
                    first = first or got
                    if table.concat(got, "|") ~= table.concat(first, "|") then
                        assert.are.same(first, got, text)
                    end
                    -- a type error the load's own values step over (`variable.zero<0|broken`) is an Error for some
                    -- values only, with or without a division: not compared, but never a division's
                    assert.is_nil((s.Error or ""):find("by zero", 1, true), text)
                    err = i == 1 and tostring(s.Error) or err
                    if err ~= tostring(s.Error) then
                        other = other + 1
                        assert(s.Error or err ~= "nil", text)
                        break
                    end
                    if i == 2 and not s.Error then
                        raised = raised + (pcall(s.Conditions) and 0 or 1)
                    end
                    got = {}
                    for _, now in ipairs({ 3, 0, 60 }) do
                        zero, st.offset = now, now
                        got[#got + 1] = S:CheckScript(id)
                        local times = s.Recheck and pack(S:RecheckTimes(s, s.Recheck)) or { n = 0 }
                        for k = 1, times.n do
                            got[#got + 1] = tostring(times[k])
                        end
                    end
                    st.offset = 0
                    want = want or got
                    assert(#want == #got, text)
                    for k = 1, #got do
                        assert(same(want[k], got[k]), text)
                    end
                end
            end
        end
        print(
            ("core_guard_fuzz%s: %d texts loaded at 5, 0 and -0.5; %d raise at 0, %d an Error for some values"):format(
                vm,
                texts,
                raised,
                other
            )
        )
        assert.is_true(texts > 2500 and raised > 300 and other < texts / 20)
    end)
end

describe("the guard against the bare call", function()
    body("")
    loads("")
end)
describe("the guard against the bare call", function()
    body(" #puc")
    loads(" #puc")
end)
