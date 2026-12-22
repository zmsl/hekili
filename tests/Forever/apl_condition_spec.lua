-- tests/Forever/apl_condition_spec.lua (L2409 lane C2, code design 2.3, 3.1, 3.4, 3.5; research 19; matrix V14-V16, V46,
-- V49, V57-V60, V69, V71): the condition tree (src/Hekili/Engine/Schema/AplCondition.lua) against the shipped compiler,
-- which is the judge: SimToLua alone, and as ConvertScript runs it (EmulateSyntax, then SimToLua), each with loadstring.
-- Every shipped condition and expression of every class, the T0 variants' conditions, and seeded typed ones:
--   * an untouched text renders byte for byte, and its nodes' slices cover it (only spaces, `&`, `|`, `!` and brackets lie
--     between them), so a wrong tree cannot hide behind its own slice;
--   * the tree means what the compiler makes of the text, on random values: each check compiled from its own parts, the
--     groups folded here; `!(x)>y`, which the compiler reads otherwise, must warn instead;
--   * the same tree written with nothing kept means the same;
--   * after random edits the text reads back as the edited tree, and means the same as it fully bracketed.
-- APL_VARIANTS_SCALE multiplies the seeded counts for the runner tier (1: the fast tier); both VMs (#puc).
local G = require("Forever.helpers.apl_golden")

local FILE = "src/Hekili/Engine/Schema/AplCondition.lua"
local SCALE = tonumber(os.getenv("APL_VARIANTS_SCALE") or "") or 1
local EDIT_ROUNDS, TYPED, STATES = 1500 * SCALE, 2000 * SCALE, 12

local SAFE = { pairs = pairs, ipairs = ipairs, type = type, tonumber = tonumber, table = table }
local function loadAlone()
    local touched = {}
    local env = setmetatable({}, {
        __index = function(_, k)
            if SAFE[k] == nil then
                touched[#touched + 1] = "read " .. tostring(k)
            end
            return SAFE[k]
        end,
        __newindex = function(_, k)
            touched[#touched + 1] = "write " .. tostring(k)
        end,
    })
    local f = assert(loadfile(FILE))
    setfenv(f, env)
    local ns = {}
    f("Hekili", ns)
    return ns, touched
end
local C = loadAlone().Apl.Condition
local contract = {}
assert(loadfile("src/Hekili/Engine/Schema/Apl.lua"))("Hekili", contract)
local Apl = contract.Apl

-- helpers/apl_golden.lua's generator (Park and Miller): the same numbers on both VMs
local function rng(seed)
    local x = seed % 2147483646 + 1
    return function(n)
        x = x * 16807 % 2147483647
        return x % n + 1
    end
end
local function seedOf(s)
    local h = 7
    for i = 1, #s do
        h = (h * 31 + s:byte(i)) % 2147483647
    end
    return h
end

-- a lookup that knows every object: only the names and fields no row declares are unknown
local function anything(kind)
    return kind ~= "resource" and {} or nil
end
local RESOURCES = { mana = true, rage = true, energy = true, focus = true, health = true, combo_points = true }
local LOOKUP = {
    get = function(kind, key)
        if kind == "resource" then
            return RESOURCES[key] and {} or nil
        elseif kind == "scalar" and key:find(".", 1, true) then
            return nil
        end
        return anything(kind)
    end,
}

-- The judge

-- the booted addon's Scripts of the class whose text is being compiled: the compiler tries each part in the state, and
-- its value there decides what it wraps
local world, booted, worldState, worldClass = G.SYNTH_CLASS, {}, {}, {}
local function scripts()
    if not booted[world] then
        local H = G.boot(world)
        H.ctl.level.target = 60
        booted[world], worldState[world], worldClass[world] = H.Hekili.Scripts, H.Hekili.State, H.Hekili.Class
    end
    return booted[world]
end
-- ConvertScript's ways (Scripts.lua): a condition; a "raw" key that is one too (strict_if); a number field, which keeps a
-- number beside `&` and `|` (L2496); and SimToLua alone
local COMPILE = {
    plain = function(t)
        return scripts().SimToLua(t)
    end,
    shipped = function(t)
        return scripts().SimToLua(scripts():EmulateSyntax(t))
    end,
    raw = function(t)
        return scripts().SimToLua(scripts():EmulateSyntax(t, true))
    end,
    field = function(t)
        return scripts().SimToLua(scripts():EmulateSyntax(t, true, nil, nil, true))
    end,
}
local function pathOf(key)
    local row = Apl.KEYS[key]
    return row.compile ~= "raw" and "shipped" or row.control == "cond" and "raw" or "field"
end
local WORDS = {
    ["and"] = true,
    ["or"] = true,
    ["not"] = true,
    safebool = true,
    safenum = true,
    floor = true,
    ceil = true,
    min = true,
    max = true,
    abs = true,
}
local ENV = {
    safenum = function(v)
        return type(v) == "number" and v or v == true and 1 or 0
    end,
    safebool = function(v)
        return v ~= nil and v ~= 0 and v ~= false
    end,
    floor = math.floor,
    ceil = math.ceil,
    min = math.min, -- raises for a yes/no; the engine's take one (Utils.lua): apl_compile_spec has those
    max = math.max,
    abs = math.abs,
}
-- the compiled text as a function of V, a name's value: each name read becomes V "name"
local compiled, held = {}, 0
local function judge(how, text)
    if how == "plain" and text:find("^%s*$") then
        return function()
            return true
        end
    end
    local id = world .. how .. text
    local got = compiled[id]
    if got == nil then
        if held > 20000 then -- the runner tier compiles millions
            compiled, held = {}, 0
        end
        local lua = COMPILE[how](text):gsub("%[(%d+)%]", ".%1")
        local out = {}
        for code, quoted in (lua .. "''"):gmatch("([^']*)('[^']*')") do
            out[#out + 1] = code:gsub("%f[%w_%.][%w_%.]+", function(w)
                return not WORDS[w] and w:find("^[%a_]") and 'V"' .. w .. '"' or nil
            end)
            out[#out + 1] = quoted
        end
        out[#out] = nil
        got = loadstring("local V = ... return " .. table.concat(out)) or false
        if got then
            setfenv(got, ENV)
        end
        compiled[id], held = got, held + 1
    end
    if not got then
        error("the compiler makes no Lua of " .. text .. " -> " .. COMPILE[how](text), 0)
    end
    return got
end

-- the names the shipped and frozen lines compare in order or calculate with
local numbers
local function usedAsNumber()
    if not numbers then
        numbers = {}
        for _, c in ipairs(G.classes()) do
            local text = { table.concat(G.classLines(c.class), "\n") }
            for _, p in ipairs(c.packs) do
                local f = assert(io.open(c.dir .. p .. ".simc", "rb"))
                text[#text + 1] = f:read("*a")
                f:close()
            end
            text = table.concat(text, "\n")
            for name in text:gmatch("([%a_][%w_%.]*)%)*[<>%+%-%*/]") do
                numbers[name] = true
            end
            for name in text:gmatch("[<>%+%-%*/]=?%(*([%a_][%w_%.]*)") do
                numbers[name] = true
            end
        end
    end
    return numbers
end

-- a name's value in one random state: a yes/no or a number as the contract types the name; one it leaves to the caller
-- (a setting) as the shipped lines use it; a variable a number.
local hashes, isYes = {}, {}
local function values(state)
    return function(name)
        name = name:gsub("%.current$", "")
        if not hashes[name] then
            hashes[name] = seedOf(name)
            local _, kind = C.Check(name, nil, LOOKUP)
            isYes[name] = kind == "bool"
                or kind == "unknown" and not name:find("^variable") and not usedAsNumber()[name]
        end
        local r = rng(hashes[name] + state * 7919)
        r(9)
        if isYes[name] then
            return r(2) == 1
        end
        return ({ 0, 0, 0, 1, 1, 2, 5, 30 })[r(8)]
    end
end
local function truth(v)
    return ENV.safebool(v)
end

local function checkText(n)
    return n.raw or n.key .. (n.op or "") .. (n.value or "")
end
-- the tree's own meaning: its checks through the judge, its groups here; and Fold agrees
local function meaning(how, tree, V)
    local marks = {}
    local function walk(n)
        local m
        if n.kind == "check" then
            m = truth(judge(how, checkText(n))(V))
        else
            m = not n.any
            for _, item in ipairs(n.items) do
                local v = walk(item)
                if n.any then
                    m = m or v
                else
                    m = m and v
                end
            end
            if #n.items == 0 then
                return true
            end
        end
        m = m ~= n.negated
        if n.kind == "check" then
            marks[n.id] = m
        end
        return m
    end
    local got = walk(tree.root)
    assert.are.equal(got, C.Fold(tree, marks)[tree.root.id])
    return got
end
-- the same tree with every bracket written, by this spec's own hand
local function bracketed(n)
    local s
    if n.kind == "check" then
        s = checkText(n)
    else
        local out = {}
        for i, item in ipairs(n.items) do
            out[i] = bracketed(item)
        end
        s = table.concat(out, n.any and "|" or "&")
    end
    return (n.negated and "!" or "") .. "(" .. s .. ")"
end

local function same(a, b)
    return a == b or a ~= a and b ~= b -- n % 0 is no number
end

-- an expression that is one check gives a value, not only a yes/no: that check's own (not `!!time`, a yes/no)
local function sameValue(how, tree, V, want)
    local only = #tree.root.items == 1 and not tree.root.negated and tree.root.items[1]
    only = only and not tree.text:find("^[%s%(]*!") and only
    if how ~= "shipped" and only and only.kind == "check" and not only.negated then
        return same(want, judge(how, checkText(only))(V))
    end
    return truth(want) == meaning(how, tree, V)
end

local function each(n, fn, parent)
    fn(n, parent)
    for _, item in ipairs(n.items or {}) do
        each(item, fn, n)
    end
end
-- a copy of the tree with nothing kept: Render writes every node again
local function allDirty(tree)
    local t = C.Apply(tree, { kind = "not", negated = not tree.root.negated })
    t = C.Apply(t, { kind = "not", negated = tree.root.negated })
    each(t.root, function(n)
        n.dirty = true
    end)
    return t
end
-- a tree as text can hold it: a group of one check is that check
local function shape(n, root)
    if n.kind == "check" then
        return { negated = n.negated, text = checkText(n) }
    end
    local items = {}
    for i, item in ipairs(n.items) do
        items[i] = shape(item)
    end
    if #items == 1 and items[1].text then
        items[1].negated = items[1].negated ~= n.negated
        return root and { any = false, negated = false, items = items } or items[1]
    end
    if #items == 0 then
        return { items = items }
    end
    return { any = n.any, negated = n.negated, implied = n.implied, items = items }
end

-- the texts the compiler can read otherwise than they say, each a warning
local MISREAD = {
    not_bracket = true,
    not_compare = true,
    double_equals = true,
    number_as_yes = true,
    xor_mixed = true,
}
local function warned(issues)
    for _, i in ipairs(issues) do
        if MISREAD[i.code] then
            return true
        end
    end
    return false
end

-- `a^b` compares its sides, so a number there is no yes/no (L2461 F10); and a variable in doubled brackets stays bare, so
-- its 0 reads as yes (Scripts.lua, EmulateSyntax); `@time&moving` is a calculation without its bracket, 0 is yes (F3)
local function numberAsYes(tree, how)
    local found = false
    -- in a number field a number that is not the whole text stays bare
    local bare = how == "field" and (#tree.root.items > 1 or tree.text:find("^[%s%(]*!"))
    each(tree.root, function(n)
        if n.kind == "check" then
            if bare then
                local _, kind = C.Check(checkText(n), nil, LOOKUP)
                found = found or kind == "number" or kind == "unknown" and (n.raw or usedAsNumber()[n.key]) and true
            end
            found = found or n.raw and n.raw:find("%^") and n.raw:find("[%+%-%*/%%<>]") and true
            found = found or n.raw and n.raw:find("^@") and true
            found = found or tree.text:find("%(%s*%(") and checkText(n):find("^variable%.[%w_]+$") and true
        end
    end)
    return found
end

-- each node's slice lies in its parent's, in order, with nothing but the group's own operator, spaces, `!` and brackets
-- outside its items; a check's parts are its slice without its `!` and brackets
local function covers(tree)
    local text, bad = tree.text, nil
    each(tree.root, function(n)
        if n.kind == "group" then
            local at, gaps = n.from, {}
            for _, item in ipairs(n.items) do
                gaps[#gaps + 1] = text:sub(at, item.from - 1)
                at = item.to + 1
            end
            gaps[#gaps + 1] = text:sub(at, n.to)
            for i, gap in ipairs(gaps) do
                local inner = i > 1 and i < #gaps
                local want = inner and (n.any and "^[%s|]+$" or "^%s*&%s*$") or "^[%s!%(%)]*$"
                if not gap:find(want) then
                    bad = bad or ("gap [" .. gap .. "]")
                end
            end
        else
            -- `<==` reads as `<=`, `~=` as `!=`
            local function plain(x)
                return (x:gsub("%s", ""):gsub("~=", "!="):gsub("([<>!])=+", "%1="))
            end
            local own, parts = plain(text:sub(n.from, n.to)), plain(checkText(n))
            local from = own:find(parts, 1, true)
            if not from or not (own:sub(1, from - 1) .. own:sub(from + #parts)):find("^[!%(%)]*$") then
                bad = bad or ("check [" .. own .. "] as [" .. parts .. "]")
            end
        end
    end)
    return bad
end

-- The texts

-- every condition and expression of one entry, in text form, with its key
local function conditions(entry, out)
    for k, v in pairs(entry) do
        local row = Apl.KEYS[k]
        local counts = k ~= "target_if" or type(v) ~= "string" or C.TargetText(Apl.Uncomment(v)) -- `min:` is no condition
        if row and counts and (row.control == "cond" or row.control == "expr") and type(v) == "string" then
            out[#out + 1] = { Apl.ToText(k, v), k, entry }
        end
    end
    for _, m in ipairs(entry.steps or {}) do
        conditions(m, out)
    end
end
local function sorted(list)
    table.sort(list, function(a, b)
        return a[1] .. "\n" .. a[2] < b[1] .. "\n" .. b[2]
    end)
    return list
end
local shippedByClass = {}
local function shipped(c)
    local out = shippedByClass[c.class]
    if not out then
        out = {}
        for _, p in ipairs(c.packs) do
            local f = assert(io.open(c.dir .. p .. ".simc", "rb"))
            for _, l in ipairs(G.realLines(f:read("*a"))) do
                conditions(Apl.ParseLine((l:gsub("^[%w_%.]+%+?=/?", "", 1))), out)
            end
            f:close()
        end
        shippedByClass[c.class] = sorted(out)
    end
    return out
end
-- a typed condition from the generator, with its spacing, brackets and `||`; quirks counts the `!(x)>y` it holds
local YES = { "buff.a.up", "buff.b.up", "debuff.c.up", "buff.d.up", "buff.e.up" }
local NUM = { "cooldown.a.remains", "buff.b.stack", "variable.c", "time", "active_enemies" }
local function typed(r)
    local quirks = 0
    local function gap()
        return ({ "", "", " ", "  " })[r(4)]
    end
    local number, yes
    number = function(depth)
        local k = r(depth > 0 and 7 or 3)
        if k == 1 then
            return tostring(r(9)) .. (r(5) == 1 and ".5" or "")
        elseif k <= 3 then
            return NUM[r(#NUM)]
        elseif k == 4 then
            return "(" .. gap() .. number(depth - 1) .. gap() .. ")"
        elseif k == 5 then
            return ({ "min", "max" })[r(2)] .. "(" .. number(depth - 1) .. "," .. gap() .. number(depth - 1) .. ")"
        elseif k == 6 then
            return NUM[r(#NUM)] .. ({ "<?", ">?" })[r(2)] .. NUM[r(#NUM)]
        end
        return number(0) .. gap() .. ({ "+", "-", "*", "/", "%" })[r(5)] .. gap() .. number(0)
    end
    yes = function(depth)
        local k = r(depth > 0 and 10 or 3)
        if k == 1 then
            return YES[r(#YES)]
        elseif k <= 3 then
            return number(1) .. gap() .. ({ ">", ">=", "<", "<=", "=", "!=" })[r(6)] .. gap() .. number(1)
        elseif k == 4 then
            return "(" .. gap() .. yes(depth - 1) .. gap() .. ")"
        elseif k == 5 then
            return "!" .. gap() .. "(" .. yes(depth - 1) .. ")"
        elseif k == 6 then
            local s = r(3) == 1 and yes(0) or YES[r(#YES)]
            return "!" .. (r(6) == 1 and "!" or "") .. gap() .. (s:find("^%(") and "(" .. s .. ")" or s)
        elseif k == 7 and r(4) == 1 then
            quirks = quirks + 1
            return "!(" .. number(1) .. ")" .. gap() .. ({ ">", "=", "<=", "+1>" })[r(4)] .. number(0)
        elseif k == 8 and r(3) == 1 then
            return YES[r(#YES)] .. gap() .. "^" .. gap() .. YES[r(#YES)]
        end
        local op = ({ "&", "&", "|", "|", "||" })[r(5)]
        return yes(depth - 1) .. gap() .. op .. gap() .. yes(depth - 1)
    end
    local s = gap() .. yes(4) .. gap()
    return s, quirks
end

-- a condition that knows its own meaning, no parser asked: its text, and a function of V. It is made by the operator order
-- as it goes (OPERATORS), with every kind of bracket; `ops`: the signs beside + and -. A calculation as a yes/no always has
-- its bracket (else a warning, number_as_yes), and a variable is none (it stays bare in doubled brackets, Scripts.lua).
-- `strict`: no number stands as a yes/no, and none beside `=` (a number field reads some of those as a yes/no, as ever).
local function meant(r, ops, strict)
    local function gap()
        return ({ "", "", "", " " })[r(4)]
    end
    local function name(list)
        local n = list[r(#list)]
        return n, function(V)
            return V(n)
        end
    end
    local sum, yes
    -- open sides of an `=`: a yes/no there is no number ("yes_no_equals"); and calls in a number field, which leaves it bare
    local calls = 0
    local inCall = strict and 1 or 0
    -- in a calculation `a&b` and `a|b` are Lua's, and a number comes through: only yes/no parts there (apl_compile_spec has the others)
    local inSum = 0
    local function round(s, f) -- in one to three pairs
        for _ = 1, r(3) do
            s = "(" .. gap() .. s .. gap() .. ")"
        end
        return s, f
    end
    local function number(v)
        return type(v) == "number" and v or v == true and 1 or 0
    end
    local function operand(depth)
        local k = r(depth > 0 and 9 or 4)
        k = k == 8 and calls > 0 and 9 or k
        if k <= 2 then
            return name({ "time", "active_enemies", "rage", "buff.battle_shout.remains", "rage.deficit" })
        elseif k <= 4 then
            local n = ({ 0, 1, 2.5, 5, 30 })[r(5)]
            return tostring(n), function()
                return n
            end
        elseif k == 5 then
            local s, f = operand(0)
            return "-" .. s, function(V)
                return -f(V)
            end
        elseif k == 6 then
            local call = ({ "min", "max" })[r(2)]
            calls = calls + inCall
            local a, fa = sum(depth - 1)
            local b, fb = sum(depth - 1)
            for _, sign in ipairs({ "[&|!=<>]", "moving", "%.up", "%.known" }) do -- no yes/no alone
                a = a:find(sign) and not a:find("%+0$") and a .. "+0" or a
                b = b:find(sign) and not b:find("%+0$") and b .. "+0" or b
            end
            calls = calls - inCall
            return call .. "(" .. a .. "," .. gap() .. b .. ")",
                function(V)
                    return math[call](fa(V), fb(V))
                end
        elseif k == 7 then
            local call = ({ "floor", "ceil", "abs" })[r(3)]
            local a, fa = sum(depth - 1)
            return call .. "(" .. a .. ")", function(V)
                return math[call](fa(V))
            end
        elseif k == 8 then
            inSum = inSum + 1
            local s, f = round(yes(depth - 1))
            inSum = inSum - 1
            return s, function(V)
                return number(f(V))
            end
        end
        return round(sum(depth - 1))
    end
    local function product(depth)
        local s, f = operand(depth)
        if r(4) == 1 then
            local op, n = ({ "*", "/", "%" })[r(3)], ({ 2, 3, 7 })[r(3)]
            local a = f
            s = s .. gap() .. op .. gap() .. n
            f = function(V)
                return op == "*" and a(V) * n or op == "/" and a(V) / n or op == "%" and a(V) % n
            end
        end
        return s, f
    end
    sum = function(depth)
        local s, f = product(depth)
        for _ = 2, r(3) do
            local op = ops[r(#ops)]
            local pick = op == "<?" and math.max or op == ">?" and math.min
            local b, fb = (pick and operand or product)(depth)
            local a = f
            -- `- -5` is a Lua comment
            s = s .. gap() .. op .. gap() .. (op == "-" and b:find("^%s*%-") and "(" .. b .. ")" or b)
            f = function(V)
                local x, y = a(V), fb(V)
                return pick and pick(x, y) or op == "+" and x + y or op == "-" and x - y
            end
        end
        return s, f
    end
    local function part(depth)
        local k = r(depth > 0 and 9 or 3)
        if k == 1 then
            return name({ "moving", "buff.battle_shout.up", "action.berserker_stance.known" })
        elseif k == 2 then -- a number as a yes/no
            return name((strict or inSum > 0) and { "moving" } or { "rage", "active_enemies", "time" })
        elseif k <= 5 then
            local op = ({ ">", ">=", "<", "<=", "=", "!=" })[r(strict and 4 or 6)]
            calls = calls + (op:find("^!?=") and 1 or 0)
            local a, fa = sum(depth)
            local b, fb = sum(depth)
            calls = calls - (op:find("^!?=") and 1 or 0)
            return a .. gap() .. op .. gap() .. b,
                function(V)
                    local x, y = fa(V), fb(V)
                    if op == ">" or op == ">=" then
                        return x > y or op == ">=" and x == y
                    elseif op == "<" or op == "<=" then
                        return x < y or op == "<=" and x == y
                    end
                    return (x == y) == (op == "=")
                end
        elseif k == 6 and not strict and inSum == 0 then
            return round(sum(depth - 1))
        elseif k == 7 then
            local s, f = round(yes(depth - 1))
            return "!" .. s, function(V)
                return not truth(f(V))
            end
        elseif k == 8 then
            local a, fa = round(yes(depth - 1))
            local b, fb = round(yes(depth - 1))
            -- `^` compares: a side that is one number or calculation is no yes/no there (L2461 F10)
            return "!(!" .. a .. ")&" .. "!" .. b,
                function(V)
                    return truth(fa(V)) and not truth(fb(V))
                end
        end
        return round(yes(depth - 1))
    end
    local function list(op, item)
        return function(depth)
            local s, f = item(depth)
            for _ = 2, r(3) - (depth > 1 and 0 or 1) do
                local b, fb = item(depth)
                local a = f
                s = s .. gap() .. op .. gap() .. b
                f = function(V)
                    if op == "&" then
                        return truth(a(V)) and truth(fb(V))
                    end
                    return truth(a(V)) or truth(fb(V))
                end
            end
            return s, f
        end
    end
    yes = list("|", list("&", part))
    return yes(3)
end

-- CF5 (L2461 F5, F10): `@` takes the comparison or the `^` after its operand into the abs( ). So an abs( )
-- has a comparison or a comma right inside it: one in a bracket of its own does not count, but the compiler's safenum( )
-- is none.
local function absFault(lua)
    local n
    repeat
        lua, n = lua:gsub("safenum(%b())", function(pair)
            return pair:sub(2, -2)
        end)
    until n == 0
    for name, at in lua:gmatch("(%l+)()%(") do -- each one, an abs( ) inside another too
        local inside = lua:match("^%b()", at):sub(2, -2):gsub("%b()", "")
        if name == "abs" and inside:find("[<>=,]") then
            return true
        end
    end
    return false
end
local add
-- one variant's condition: byte-exact; a tree exactly where the compiler's Lua loads; and what the compiler makes of it
local function variant(item, bad, n)
    local t, how = item[1], pathOf(item[2])
    local tree, issues = C.Parse(t)
    local lua = t:find("%S") and COMPILE[how](t) or "true"
    local loads = loadstring("return " .. lua) ~= nil
    n.texts = n.texts + 1
    if not tree then
        n.none = n.none + 1
        local last = issues[#issues]
        if loads and last.code == "missing_brackets" and t:sub(last.from, last.to) == "@" and absFault(lua) then
            n.faults.abs = (n.faults.abs or 0) + 1 -- CF5: it loads, and raises or means abs(b^c)
        elseif loads and last.code == "missing_brackets" and t:sub(last.from, last.to):find("^[<>]") then
            -- `a>b>c`: Lua reads it, and raises as it runs
            local ran = true
            for state = 1, 4 do
                ran = ran and pcall(judge(how, t), values(state))
            end
            n.faults.chain = (n.faults.chain or 0) + 1
            if ran and (lua:find(" or ", 1, true) or lua:find(" and ", 1, true)) then
                n.faults.unread = (n.faults.unread or 0) + 1 -- `30|a>b>c`: Lua never comes to the chain
            elseif ran then
                add(bad, "no tree for a chain that runs: " .. t .. " -> " .. lua)
            end
        elseif loads and not t:find("%)%s*%(") then -- Lua reads `(a)(b)` as a call
            add(bad, issues[#issues].code .. ": no tree for a text the compiler loads: " .. t .. " -> " .. lua)
        end
        return
    end
    n.trees = n.trees + 1
    if C.Render(tree) ~= t then
        add(bad, "changed: " .. t)
    end
    local gap = covers(tree)
    if gap then
        add(bad, gap .. " in " .. t)
    end
    if not loads then
        if t:find("%^%s*!") then -- some `^!` (reported)
            n.faults.load = (n.faults.load or 0) + 1
            n.example = n.example or t
        else
            add(bad, "a tree for a text the compiler cannot load: " .. t .. " -> " .. lua)
        end
    elseif #tree.root.items == 0 then
        n.compared = n.compared + 1
    elseif warned(issues) then
        n.warned = n.warned + 1
    elseif numberAsYes(tree, how) then
        n.numbers = n.numbers + 1
    else
        local answered = false
        for state = 1, 4 do
            local V = values(state)
            -- a random mix of types may raise as it runs, in both or in one that stops earlier: no answer
            local ran, want = pcall(judge(how, t), V)
            if ran then
                local told, agrees = pcall(sameValue, how, tree, V, want)
                if told then
                    answered = true
                    if not agrees then
                        add(bad, how .. ": the tree means something else: " .. t .. " -> " .. lua)
                    end
                elseif tostring(agrees):find("the compiler makes no Lua") then
                    add(bad, tostring(agrees) .. " in " .. t)
                end
            end
        end
        n.compared = n.compared + (answered and 1 or 0)
        if not answered then
            if lua:find("%-%s*safebool%(") or lua:find("safebool%b()%s*[%+%-%*/%%<>]") then
                add(bad, "a yes/no in a calculation (CF4): " .. t .. " -> " .. lua)
            end
            n.faults.types = (n.faults.types or 0) + 1
        end
    end
end

function add(list, text)
    if #list < 8 then
        list[#list + 1] = text
    end
end

local function body(vm)
    it(
        "is pure: it loads alone, touches nothing but its own table, and is in the TOC after Apl.lua (V69)" .. vm,
        function()
            local n, touched = loadAlone()
            assert.are.same({}, touched)
            local names = {}
            for k in pairs(n) do
                names[#names + 1] = k
            end
            assert.are.same({ "Apl" }, names)
            names = {}
            for k in pairs(n.Apl) do
                names[#names + 1] = k
            end
            assert.are.same({ "Condition" }, names)
            local src = assert(io.open(FILE)):read("*a"):gsub("%-%-[^\n]*", "")
            for _, bad in ipairs({
                "Hekili",
                "_G",
                "loadstring",
                "SimToLua",
                "KEYS",
                "%f[%w_]L%[",
                "Facade",
                "CreateFrame",
            }) do
                assert.is_nil(src:find(bad), FILE .. " names " .. bad)
            end
            local toc = assert(io.open("src/Hekili/Hekili.toc")):read("*a")
            assert.is_truthy(toc:find("Engine\\Schema\\Apl.lua\r?\nEngine\\Schema\\AplCondition.lua\r?\n"))
        end
    )

    it("reads every operator the compiler knows, and no other (V46)" .. vm, function()
        local ops
        for i = 1, 100 do
            local name, v = debug.getupvalue(scripts().EmulateSyntax, i)
            if not name then
                break
            end
            ops = name == "ops" and v or ops
        end
        assert.is_table(ops)
        -- its table holds single characters: `?` and `~` are parts of `<?` `>?` `~=`, the comma is no operator; SimToLua
        -- adds ^, and reads the two-character comparisons
        local want =
            { ["^"] = true, ["<="] = true, [">="] = true, ["<?"] = true, [">?"] = true, ["||"] = true, ["=="] = true }
        for k in pairs(ops) do
            if k ~= "?" and k ~= "~" and k ~= "," then
                want[k] = true
            end
        end
        local symbols = {}
        for _, row in ipairs(C.OPERATORS) do
            symbols[row.symbol] = true
            for _, a in ipairs(row.alias or {}) do
                symbols[a] = true
            end
        end
        for k in pairs(want) do
            assert.is_true(symbols[k], "no row for " .. k)
            local t = C.Tokenize(k)
            assert.are.same({ 1, "op" }, { #t, t[1].kind }, k)
        end
        for k in pairs(symbols) do
            assert.is_true(want[k] or k == "and" or k == "or" or k == "not", "the compiler does not know " .. k)
        end
        -- each parses, renders, changes and checks
        for _, row in ipairs(C.OPERATORS) do
            local text = row.prefix and row.symbol .. "(a)" or "a" .. row.symbol .. "b"
            local tree, issues = C.Parse(text)
            assert.are.equal(row.symbol == "==" and 1 or 0, #issues, text)
            assert.are.equal(text, C.Render(tree))
            local want2 = row.symbol == "!" and "!a" or text
            assert.are.equal(want2, C.Render(allDirty(tree)))
            local _, result = C.Check(text)
            assert.are.equal(row.result, result, text)
        end
    end)

    it("tokenizes: every byte in one token, names with their zones" .. vm, function()
        local function kinds(text)
            local out, at = {}, 1
            for _, t in ipairs(C.Tokenize(text)) do
                assert.are.equal(at, t.from, text)
                at = t.to + 1
                out[#out + 1] = t.kind .. ":" .. text:sub(t.from, t.to)
            end
            assert.are.equal(#text + 1, at, text)
            return table.concat(out, " ")
        end
        assert.are.equal("name:a op:>= number:3.5", kinds("a>=3.5"))
        assert.are.equal("op:! open:( name:a close:) op:|| op:! name:b", kinds("!(a)||!b"))
        assert.are.equal("name:settings.x op:= string:'no ne'", kinds("settings.x='no ne'"))
        assert.are.equal("name:min open:( name:a comma:, number:.5 close:)", kinds("min(a,.5)"))
        assert.are.equal("name:t.(a+b).remains op:< number:2", kinds("t.(a+b).remains<2"))
        assert.are.equal("name:prev[1].x", kinds("prev[1].x"))
        assert.are.equal("name:a op:<? name:b op:>? name:c", kinds("a<?b>?c"))
        assert.are.equal("space:-- note\n name:a", kinds("-- note\na"))
        for _, bad in ipairs({ "a..b", "a.", "a.0up", "1.2.3", "2h", "'", "--", "$", "?", "~", ";" }) do
            assert.are.equal("unknown:" .. bad, kinds(bad))
        end
        local function zones(text)
            local out = {}
            for _, p in ipairs(C.Tokenize(text)[1].parts or {}) do
                out[#out + 1] = p.role .. ":" .. text:sub(p.from, p.to)
            end
            return table.concat(out, " ")
        end
        assert.are.equal("namespace:buff object:x field:up", zones("buff.x.up"))
        assert.are.equal("namespace:variable object:x", zones("variable.x"))
        assert.are.equal("namespace:prev object:x", zones("prev.1.x"))
        assert.are.equal("namespace:target field:health.pct", zones("target.health.pct"))
        assert.are.equal("namespace:energy field:pct", zones("energy.pct"))
        assert.are.equal("", zones("time"))
    end)

    it("groups as the compiler's operator order does, and splits a check at its operator (19.3)" .. vm, function()
        local function read(n)
            if n.kind == "check" then
                local s = n.raw and "<" .. n.raw .. ">" or n.key .. (n.op and " " .. n.op .. " " .. n.value or "")
                return (n.negated and "not " or "") .. s .. (n.quirk and " ?!" or "")
            end
            local out = {}
            for i, item in ipairs(n.items) do
                out[i] = read(item)
            end
            return (n.negated and "not " or "")
                .. (n.implied and "implied " or "")
                .. (n.any and "any" or "all")
                .. "["
                .. table.concat(out, "; ")
                .. "]"
        end
        for text, want in pairs({
            [""] = "all[]",
            ["  "] = "all[]",
            ["a"] = "all[a]",
            ["a&b|c"] = "any[implied all[a; b]; c]",
            ["a|b&c"] = "any[a; implied all[b; c]]",
            ["a&(b|c)"] = "all[a; any[b; c]]",
            ["a&(b&c)"] = "all[a; all[b; c]]",
            ["(a|b)"] = "any[a; b]",
            ["((a|b))"] = "any[a; b]",
            ["!(a|b)"] = "not any[a; b]",
            ["!(!(a&b))"] = "all[a; b]",
            ["!a>2&b"] = "all[not a > 2 ?!; b]",
            ["!a=2&b"] = "all[not a = 2; b]",
            ["a> =b| |c"] = "any[a >= b; c]",
            ["!a^b&c"] = "all[not <a^b>; c]",
            ["!a^b>c"] = "all[not <a^b>c> ?!]",
            ["!!a"] = "all[a]",
            ["(a>2)"] = "all[a > 2]",
            ["a||b"] = "any[a; b]",
            ["a and b or c"] = "any[implied all[a; b]; c]",
            ["not a&b"] = "all[not a; b]",
            ["a==2"] = "all[<a==2>]",
            ["a~=2"] = "all[a != 2]",
            ["a > b + c"] = "all[a > b + c]",
            ["a-2"] = "all[a - 2]",
            ["a<?(b+c)"] = "all[a <? (b+c)]",
            ["a/max(b,2)"] = "all[a / max(b,2)]",
            ["a-b-c"] = "all[<a-b-c>]",
            ["a-b>c"] = "all[<a-b>c>]",
            ["(a+b)>c"] = "all[<(a+b)>c>]",
            ["a>b=c"] = "all[<a>b=c>]", -- (a>b)=c
            ["a^b&c"] = "all[<a^b>; c]",
            ["@(a-b)<1"] = "all[<@(a-b)<1>]",
            ["a=!b&c"] = "all[a = !b; c]",
            ["5"] = "all[<5>]",
            ["!(a+10)>50&b"] = "all[not <(a+10)>50> ?!; b]",
            ["!(a)&b"] = "all[not a; b]",
        }) do
            local tree = assert(C.Parse(text), text)
            assert.are.equal(want, read(tree.root), text)
            assert.are.equal(text, C.Render(tree))
        end
        local check = C.Parse("a&buff.x.remains<2").root.items[2]
        assert.are.same({ namespace = "buff", object = "x", field = "remains" }, check.name)
    end)

    it("says what is wrong and where, and gives no tree" .. vm, function()
        for text, want in pairs({
            ["(a|b"] = "missing_close 1-1",
            ["a|b)"] = "extra_close 4-4",
            ["a&&b"] = "missing_check 3-3",
            ["|a"] = "missing_check 1-1",
            ["a|||b"] = "missing_check 4-4",
            ["()"] = "missing_check 2-2",
            ["a&"] = "missing_end 2-2",
            ["a>"] = "missing_end 2-2",
            ["a b"] = "missing_operator 3-3",
            ["(a)(b)"] = "missing_operator 4-4",
            ["a!b"] = "missing_operator 2-2",
            ["a,b"] = "missing_operator 2-2",
            ["min(a,)"] = "missing_check 7-7",
            ["min(a b)"] = "missing_operator 7-7",
            ["a>$"] = "unknown_text 3-3",
            ["a≥2"] = "unknown_text 2-4", -- a run of other characters is one issue, never half a character
            ["a≥≤2"] = "unknown_text 2-7",
            ["a--1"] = "unknown_text 2-3",
            ["a%%b"] = "missing_check 3-3",
            ["a> >b"] = "missing_check 4-4",
            ["a- -1"] = "unknown_text 2-4", -- the compiler drops the space: a Lua comment
            ["not a>2"] = "word_not 1-3",
            ["min(!a,b)"] = "missing_brackets 5-5", -- the compiler takes the `,b` into the `!`
            ["min(@a>2,b)"] = "missing_brackets 5-5",
            -- the compiler's own faults: these never work, with brackets they do
            ["@a>2"] = "missing_brackets 1-1", -- abs(a>2)
            ["@a-b>2"] = "missing_brackets 1-1",
            ["a>b>c"] = "missing_brackets 4-4", -- a yes/no has no order in Lua
            ["1<=a&b<c <= 5"] = "missing_brackets 10-11",
            ["a=b>c"] = "missing_brackets 4-4",
            ["max(a,b>c<d)"] = "missing_brackets 10-10",
        }) do
            local tree, issues = C.Parse(text)
            assert.is_nil(tree, text)
            assert.are.equal(1, #issues, text)
            local i = issues[1]
            assert.are.equal(want, i.code .. " " .. i.from .. "-" .. i.to, text)
            assert.are.equal("error", i.severity)
            assert.are.same(issues, (C.Check(text)))
        end
    end)

    it("reads the bracketed ways to say those" .. vm, function()
        for _, t in ipairs({
            "@(a)>2",
            "@(a-b)>2",
            "@a-b",
            "a<?(b)!=c",
            "(a<?b)!=c",
            "a<?b=c",
            "a<?b!=c",
            "a<?time!=c",
            "a>?2~=c",
            "(min(a,b))>?c",
            "a<?b+1!=c",
            "1+min(a,b)>?c",
            "a<?b>?c<?d",
            "min(a,!b)",
            "max(1,(@a-b),(!!a)+1)",
            "max(@(a),!(b),1)",
        }) do
            local tree, issues = C.Parse(t)
            assert.are.equal(t, tree and C.Render(tree) or issues[1].code)
            assert.are.same({}, issues)
            assert.is_truthy(loadstring("return " .. COMPILE.shipped(t)), t)
        end
        assert.are.equal("xor_mixed", select(2, C.Parse("a<?2^c"))[1].code) -- (a<?2)^c, and a warning as beside any sign
        assert.is_truthy(loadstring("return " .. COMPILE.shipped("a<?2^c")))
        local function two()
            return 2
        end
        assert.is_false(pcall(judge("shipped", "@time>1"), two)) -- why it is an error: abs( a yes/no )
        assert.is_true(judge("shipped", "@(time)>1")(two))
        -- @( ) takes its bracket alone, @ the calculation after it
        assert.are.equal("bool", (select(2, C.Check("@(a-b)<1"))))
        assert.are.equal("number", (select(2, C.Check("@a-b"))))
    end)

    -- each operator's level (and `right`) against the compiler: a calculation worked out by the table alone, and compiled
    it("OPERATORS' order is the compiler's (V46)" .. vm, function()
        local WORK = {
            ["+"] = function(a, b)
                return a + b
            end,
            ["-"] = function(a, b)
                return a - b
            end,
            ["*"] = function(a, b)
                return a * b
            end,
            ["/"] = function(a, b)
                return a / b
            end,
            ["%"] = function(a, b)
                return a % b
            end,
            ["<?"] = math.max,
            [">?"] = math.min,
        }
        local rows = {}
        for _, row in ipairs(C.OPERATORS) do
            rows[row.symbol] = row
        end
        local symbols = { "+", "-", "*", "/", "%", "<?", ">?" }
        local VALUES =
            { time = 7, active_enemies = 3, fight_remains = 11, ["target.time_to_die"] = 2, ["target.health.pct"] = 5 }
        local NAMES = {}
        for name in pairs(VALUES) do
            NAMES[#NAMES + 1] = name
        end
        table.sort(NAMES)
        local function V(name)
            return VALUES[name]
        end
        local r, n = rng(seedOf("condition order")), 0
        for _ = 1, 600 do
            local names, ops, bounds = {}, {}, 0
            for i = 1, 2 + r(3) do
                names[i] = NAMES[r(#NAMES)]
                ops[i] = symbols[r(#symbols)]
                bounds = bounds + (ops[i]:find("?", 1, true) and 1 or 0)
            end
            local text, at = names[1], 1
            for i = 2, #names do
                text = text .. ops[i - 1] .. names[i]
            end
            local function climb(level)
                local v = VALUES[names[at]]
                while at < #names and rows[ops[at]].level >= level do
                    local row = rows[ops[at]]
                    at = at + 1
                    v = WORK[row.symbol](v, climb(row.right or row.level + 1))
                end
                return v
            end
            local want, got = climb(1), judge("raw", text)(V)
            assert.is_true(same(want, got) or math.abs(want - got) < 1e-9, text .. " " .. want .. " " .. got)
            n = n + bounds
        end
        assert.is_true(n > 100)
        -- the parser works its constants out in the same order (the range check)
        for text, want in pairs({
            ["10-4-3"] = 3,
            ["2+7%4"] = 5,
            ["7%4*2"] = 6,
            ["2*7%4"] = 2,
            ["8/4/2"] = 1,
            ["1-2*3"] = -5,
            ["-2+3"] = 1,
            ["(1-2)*3"] = -3,
        }) do
            assert.are.equal(want, C.Check(text, { resultType = "number", max = -100 })[1].args.value, text)
        end
    end)

    -- NAMES against the engine: every field of every row read in the state of each class, on the names its lines use
    it("every NAMES and RESOURCE row is a value the engine has, of that type (C2 review I2)" .. vm, function()
        local KIND = { bool = "boolean", text = "string" }
        local seen, bad = {}, {}
        -- a pattern's own names
        local EXAMPLE = {
            { "^%^within", "within5", "within40" },
            { "^%^outside", "outside5", "outside40" },
            { "^%^range", "range5to10" },
            { "^%^time_to_pct", "time_to_pct_20" },
            { "^%^debuff", "debuff.casting.react" },
            { "^%^%%l", "execute" },
        }
        -- the only rows the engine may raise on, and only on an ability without an aura
        local AURA_ONLY = { ["action.ticks"] = true, ["action.tick_time"] = true, ["action.ticks_remain"] = true }
        local PETS = { "nosuch", "main" }
        for _, c in ipairs(G.classes()) do
            world = c.class
            local H = scripts() and booted[world]
            local st, atoms = worldState[world], G.vocab(G.classLines(c.class)).atoms
            local used = {}
            for _, a in ipairs(atoms) do
                local space, object = a:match("^([%a_]+)%.([%a][%w_]*)")
                if space and space:find("^prev") == nil then
                    used[space] = used[space] or {}
                    used[space][object] = true
                end
            end
            used.dot, used.active_dot = used.debuff, used.debuff
            used.prev, used.prev_gcd, used.prev_off_gcd = used.action, used.action, used.action
            assert.is_truthy(H)
            local function read(id, name, f, noAura)
                local fn = assert(loadstring("return " .. H.SimToLua(name)), name)
                setfenv(fn, st)
                local ok, v = pcall(fn)
                local want = KIND[f.type] or "number"
                if not ok and noAura and AURA_ONLY[id] then
                    return
                elseif not ok then
                    add(bad, name .. " raises " .. tostring(v))
                elseif v ~= nil then
                    seen[id] = true
                    if f.type ~= "unknown" and type(v) ~= want then
                        add(bad, c.class .. " " .. name .. " is a " .. type(v) .. ", not " .. f.type)
                    elseif f.type == "count" and v % 1 ~= 0 or f.type == "percent" and (v < 0 or v > 100) then
                        add(bad, name .. " is no " .. f.type .. ": " .. v)
                    end
                end
            end
            local function fields(id, prefix, row, noAura)
                for field, f in pairs(row.fields or {}) do
                    seen[id .. "." .. field] = seen[id .. "." .. field] or false
                    read(id .. "." .. field, prefix .. "." .. field, f, noAura)
                end
                for pattern, f in pairs(type(row.more) == "table" and row.more or {}) do
                    local names = {}
                    for _, e in ipairs(EXAMPLE) do
                        for i = 2, pattern:find(e[1]) and #e or 0 do
                            names[#names + 1] = e[i]
                        end
                    end
                    if id == "pet" then
                        for _, pet in ipairs(PETS) do
                            names[#names + 1] = pet .. pattern:match("%%(%.[%a]+)%$")
                        end
                    elseif id == "window" then
                        for key in pairs(used.action) do
                            names[#names + 1] = "next." .. key
                        end
                    end
                    seen[id .. pattern] = seen[id .. pattern] or false
                    for _, name in ipairs(names) do
                        assert.is_truthy(name:find(pattern), name)
                        for other in pairs(row.more) do
                            assert.is_true(
                                other == pattern or not name:find(other),
                                name .. ": " .. pattern .. " " .. other
                            )
                        end
                        read(id .. pattern, prefix .. "." .. name, f)
                    end
                end
            end
            for space, row in pairs(C.NAMES) do
                if not row.object then
                    if row.type then
                        seen[space] = seen[space] or false
                        read(space, space, row)
                    end
                    fields(space, space, row)
                elseif row.type or row.fields then
                    for object in pairs(used[space] or {}) do
                        local prefix = space .. (row.index and ".1." or ".") .. object
                        if row.type then
                            seen[space] = seen[space] or false
                            read(space, prefix, row)
                        else
                            local class = worldClass[c.class]
                            local ability = class.abilities[object]
                            local aura = ability and ability.aura or object
                            fields(space, prefix, row, not class.auras[aura])
                        end
                    end
                end
            end
            for pool in pairs(RESOURCES) do
                if rawget(st, pool) then
                    for field, f in pairs(C.RESOURCE) do
                        seen["resource." .. field] = seen["resource." .. field] or false
                        read("resource." .. field, pool .. "." .. field, f)
                    end
                    read("resource.time_to_", pool .. ".time_to_40", { type = "seconds" })
                end
            end
        end
        world = G.SYNTH_CLASS
        assert.are.same({}, bad)
        local never, n = {}, 0
        seen["action.in_flight"] = true -- nil, not false, until a cast flies (State.lua: `false or nil`); it reads as no
        for id, was in pairs(seen) do
            n = n + 1
            if not was then
                never[#never + 1] = id
            end
        end
        table.sort(never)
        assert.are.same({}, never) -- nil in every class: the engine has no such name
        assert.is_true(n > 150, n)
    end)

    it("knows the engine's names of the units, and that others are none" .. vm, function()
        local function unknown(text)
            local out = {}
            for _, i in ipairs((C.Check(text, nil, LOOKUP))) do
                out[#out + 1] = i.code
            end
            return table.concat(out, " ")
        end
        for _, t in ipairs({
            "target.exists",
            "target.distance>8",
            "target.is_boss",
            "target.is_undead",
            "target.level>60",
            "target.within8",
            "target.outside5",
            "target.creature_type='beast'",
            "target.health.pct<20",
            "target.health_pct<20",
            "target.time_to_pct_20>5",
            "pet.dead",
            "pet.health_pct<30",
            "pet.x.up",
            "pet.x.remains>3",
            "energy.time_to_50<2",
            "action.x.travel_time<1",
            "buff.x.icd_ready",
            "target.debuff.casting.react",
            "gcd.execute<1.5",
            "action.x.ticks>1",
            "action.x.tick_time<1",
            "action.x.ticks_remain<2",
        }) do
            assert.are.equal("", unknown(t), t)
        end
        for _, t in ipairs({
            "target.up",
            "target.debuff.casting",
            "target.dead",
            "target.within",
            "target.foo5",
            "pet.casting",
            "pet.time_to_die>5",
            "pet.health.pct<30",
            "action.x.foo_time<1",
            "debuff.x.icd_ready",
            "cooldown.x.down",
        }) do
            assert.are.equal("unknown_name", unknown(t), t)
        end
        -- player has no such row: its health is `health`, its power the resource's name
        assert.is_nil(C.NAMES.player)
        -- react is a count: a number field takes it
        assert.are.same({}, (C.Check("buff.x.react", { resultType = "integer" }, LOOKUP)))
        assert.are.equal("not_whole", C.Check("energy.pct", { resultType = "integer" }, LOOKUP)[1].code)
        assert.are.equal("not_whole", C.Check("gcd", { resultType = "integer" }, LOOKUP)[1].code)
        assert.are.equal("number", (select(2, C.Check("gcd", nil, LOOKUP))))
    end)

    -- what the compiler reads otherwise than it looks, or never as yes: each a warning, and the shipped lines have none
    it(
        "warns of a number used as yes/no, a yes/no compared with a number, and `^` beside another operator" .. vm,
        function()
            for text, want in pairs({
                ["time-gcd&a.b"] = "number_as_yes 1-8", -- 0 reads as yes
                ["a.b|time*2"] = "number_as_yes 5-10",
                ["!time-gcd"] = "number_as_yes 2-9",
                ["-time&a.b"] = "number_as_yes 1-5",
                ["(time-gcd)&a.b"] = "", -- the compiler takes the bracket as a yes/no
                ["!(time-gcd)"] = "",
                ["time-gcd"] = "", -- alone it is a value
                ["time&a.b"] = "",
                ["time-gcd>2&a.b"] = "",
                ["talent.x.enabled=1"] = "yes_no_equals 17-17", -- true==1 is no
                ["1!=buff.x.up"] = "yes_no_equals 2-3",
                ["buff.x.up=buff.y.up"] = "",
                ["buff.x.stack=1"] = "",
                ["buff.x.up>0"] = "", -- order works: the compiler makes it a number
                ["variable.x=1"] = "",
                -- a text beside a number: never equal, and 0 in an order or a calculation; the place is the text's
                ["target.time_to_die='Undead'"] = "not_number 20-27",
                ["'Undead'!=buff.x.stack+1"] = "not_number 1-8",
                ["target.creature_type>=1"] = "not_number 1-20",
                ["a.b&(target.creature_type)+1>2"] = "not_number 5-26",
                ["target.creature_type<?3>2"] = "not_number 1-20",
                ["target.class>target.creature_type"] = "not_number 1-12 not_number 14-33",
                ["target.creature_type='Undead'"] = "",
                ["target.creature_type!=settings.x"] = "", -- a setting's type is its own
                ["settings.x='none'"] = "",
                ["time+1^moving"] = "xor_mixed 1-13",
                ["a.b&a.b^time>2"] = "xor_mixed 5-14",
                ["(time>2)^(gcd>1)"] = "",
                ["moving^!moving"] = "",
            }) do
                local out = {}
                for _, i in ipairs((C.Check(text, nil, LOOKUP))) do
                    assert.are.equal("warning", i.severity)
                    out[#out + 1] = i.code .. " " .. i.from .. "-" .. i.to
                end
                assert.are.equal(want, table.concat(out, " "), text)
            end
            -- the judge's own answers: what the warnings are about
            local function zero()
                return 0
            end
            local function yes()
                return true
            end
            assert.is_true(truth(judge("shipped", "active_enemies-time&2>1")(zero)))
            assert.is_false(truth(judge("shipped", "(active_enemies-time)&2>1")(zero)))
            assert.is_false(judge("shipped", "talent.x.enabled=1")(yes))
            assert.is_true(judge("shipped", "talent.x.enabled>0")(yes))
        end
    )

    for _, c in ipairs(G.classes()) do
        it(
            "shipped " .. c.class .. ": byte-exact, no issue, and the compiler's meaning (V57, V59, V60)" .. vm,
            function()
                local list, bad, texts, left = shipped(c), {}, 0, 0
                world = c.class
                assert.is_true(#list > 10, #list)
                local seen = {}
                local spaceOut = G.boot(G.SYNTH_CLASS).ns.SpaceOut
                for _, item in ipairs(list) do
                    -- as the pack holds it, and as the importer spaces it (code design P5b)
                    for _, t in ipairs({ item[1], spaceOut(item[1]) }) do
                        if not seen[t .. item[2]] then
                            seen[t .. item[2]] = true
                            local tree = C.Parse(t)
                            if not tree then
                                add(bad, "does not parse: " .. t)
                            else
                                if C.Render(tree) ~= t then
                                    add(bad, "changed: " .. t)
                                end
                                local gap = covers(tree)
                                if gap then
                                    add(bad, gap .. " in " .. t)
                                end
                                for _, i in ipairs(C.Check(t, Apl.RestrictFor(item[2], item[3]), LOOKUP)) do
                                    add(bad, i.code .. " " .. t:sub(i.from, i.to) .. " in " .. item[2] .. "=" .. t)
                                end
                                local again = C.Render(allDirty(tree))
                                local how = pathOf(item[2])
                                if #tree.root.items == 0 or how ~= "shipped" and numberAsYes(tree, how) then
                                    left = left + 1
                                else
                                    texts = texts + 1
                                    for state = 1, STATES do
                                        local V = values(state)
                                        local want = judge(how, t)(V)
                                        if not sameValue(how, tree, V, want) then
                                            add(bad, "the tree means something else: " .. t)
                                        end
                                        local written = judge(how, again)(V)
                                        if
                                            truth(want) ~= truth(written)
                                            or how ~= "shipped" and not same(want, written)
                                        then
                                            add(bad, "written again it means something else: " .. t .. " -> " .. again)
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
                assert.are.same({}, bad)
                world = G.SYNTH_CLASS
                assert.is_true(texts > 20, texts) -- every one is held to the compiler
                assert.are.equal(0, left)
            end
        )
    end

    it(
        "the T0 variants' conditions: byte-exact; no tree exactly where the compiler's Lua does not load" .. vm,
        function()
            local bad, n = {}, { texts = 0, trees = 0, none = 0, compared = 0, warned = 0, numbers = 0, faults = {} }
            for _, g in ipairs(G.groups(SCALE)) do
                world = g.class
                local list = {}
                for _, v in ipairs(g.variants) do
                    for l in v.text:gmatch("[^\r\n]+") do
                        if l:match("^actions") then
                            conditions(Apl.ParseLine((l:gsub("^[%w_%.]+%+?=/?", "", 1))), list)
                        end
                    end
                end
                for _, item in ipairs(list) do
                    variant(item, bad, n)
                end
            end
            world = G.SYNTH_CLASS
            assert.are.same({}, bad)
            local f = n.faults
            local said = (
                "%d texts: %d trees, %d none; compared %d, warned %d, numbers as yes/no %d; no answer: "
                .. "%d a mix of types; compiler faults: %d @ round a comparison (CF5), %d that do not load; %d chains"
            ):format(
                n.texts,
                n.trees,
                n.none,
                n.compared,
                n.warned,
                n.numbers,
                f.types or 0,
                f.abs or 0,
                f.load or 0,
                f.chain or 0
            ) .. (n.example and ": " .. n.example or "")
            print(said)
            assert.is_true(n.none > 20 and n.compared > n.trees / 2, said)
        end
    )

    -- the kinds the runner tier found in millions of texts (CORE-COND fix round 3), each made often enough for this one
    it("a tree exactly where it loads: brackets, `!=`, `^` and `@` beside `<?` and `>?`" .. vm, function()
        local WORDS_OF = {
            N = { "78", "16.5", "time", "rage", "gcd.max", "active_enemies", "settings.cleave_rage", "variable.x" },
            Y = { "moving", "buff.battle_shout.up", "action.berserker_stance.known", "settings.cleave_rage" },
            M = { "<?", ">?", " <? ", ">  ?" },
            O = { "+", " - ", "*", "%", " / " },
            C = { ">", "<=", "=", " != " },
        }
        local KINDS = {
            { "a ^ after it", "!(N M N^N)|Y", "(N)M N^!((N))<N", "!N M N^!!Y", "N>(N M N^Y)" },
            { "a != in its right bracket", "N M(N!=N)", "!(Y)=N M ( N  ! = N )&Y", "(N)M!!N!=!Y", "N M!(N!=N&Y)" },
            {
                "a bracket on its left",
                "(N)O N M N",
                "(N)O N O N M Y",
                "!(N)M N",
                "!!(N)M N|Y",
                "! ! (N) M ! (N)",
                "N O(N)O N M N",
            },
            {
                "an @ with a ^ or a comparison",
                "@N^N O(N)",
                "@N^N M N O(N)",
                "@N O N^(N)",
                "N M@N C N",
                "!(@N O N^N)=N",
            },
            { "a chain", "N M!!N M N", "N M N M N" },
        }
        local r, bad = rng(seedOf("beside max and min")), {}
        local n = { texts = 0, trees = 0, none = 0, compared = 0, warned = 0, numbers = 0, faults = {} }
        for _, kind in ipairs(KINDS) do
            for i = 1, 80 do
                local t = kind[i % (#kind - 1) + 2]:gsub("%f[%a]%u%f[%A]", function(c)
                    local list = assert(WORDS_OF[c], c)
                    return list[r(#list)]
                end)
                local before = #bad
                variant({ t, "criteria" }, bad, n)
                if #bad > before then
                    bad[#bad] = kind[1] .. ": " .. bad[#bad]
                end
            end
        end
        assert.are.same({}, bad)
        assert.is_true(n.trees > 200 and n.none > 50, n.trees .. " trees, " .. n.none .. " none")
    end)

    it(TYPED .. " seeded conditions mean what the compiler makes of them, or warn (V59, V60)" .. vm, function()
        local r, bad, quirky, no, all = rng(seedOf("condition typed")), {}, 0, 0, 0
        for _ = 1, TYPED do
            local t, quirks = typed(r)
            local tree, issues = C.Parse(t)
            if not tree then
                add(bad, "does not parse: " .. t .. " " .. issues[1].code)
            else
                if C.Render(tree) ~= t then
                    add(bad, "changed: " .. t)
                end
                if quirks > 0 and not warned(issues) then
                    add(bad, "no warning: " .. t)
                end
                local again = C.Render(allDirty(tree))
                -- written again (what Fix writes) no quirk is left, and it means what the tree says
                quirky = quirky + #issues
                if #select(2, C.Parse(again)) > 0 then
                    add(bad, "still warns: " .. again)
                end
                for how in pairs(COMPILE) do
                    for state = 1, STATES do
                        local V = values(state)
                        local tells = meaning(how, tree, V)
                        no, all = no + (tells and 0 or 1), all + 1
                        if #issues == 0 and truth(judge(how, t)(V)) ~= tells then
                            add(bad, how .. ": the tree means something else: " .. t)
                        end
                        if truth(judge(how, again)(V)) ~= tells then
                            add(bad, how .. ": written again it means something else: " .. t .. " -> " .. again)
                        end
                    end
                end
            end
        end
        assert.are.same({}, bad)
        assert.is_true(quirky > TYPED / 50, quirky)
        -- both answers are common, so agreement is no accident
        assert.is_true(no > all / 4 and no < all * 3 / 4, no .. " of " .. all)
    end)

    -- `ops`, `strict` as in meant( ); each text compiled in the `hows`, and read by the tree
    local function meansIt(title, ops, needs, hows, strict)
        local r, bad, n, no = rng(seedOf(title)), {}, 0, 0
        for _ = 1, TYPED do
            local t, f = meant(r, ops, strict)
            local tree, issues = C.Parse(t)
            if #t > 400 or not t:find(needs) then -- nothing of it here
            elseif not tree or #issues > 0 then
                add(bad, issues[1].code .. ": " .. t)
            else
                n = n + 1
                local wrong
                for state = 1, STATES do
                    local V = values(state)
                    local want = truth(f(V))
                    no = no + (want and 0 or 1)
                    for _, how in ipairs(hows) do
                        local ran, got = pcall(judge(how, t), V)
                        if not ran then
                            wrong = how .. " raises: " .. tostring(got)
                        elseif truth(got) ~= want then
                            wrong = how .. " means something else"
                        end
                    end
                end
                if wrong then
                    add(bad, wrong .. ": " .. t .. " -> " .. COMPILE.shipped(t))
                end
            end
        end
        assert.are.same({}, bad)
        assert.is_true(n > TYPED / 10, n) -- the others are too long, or have nothing of it
        assert.is_true(no > n * STATES / 4 and no < n * STATES * 3 / 4, no .. " of " .. n * STATES)
    end

    it("a number as a yes/no reads 0 as no at every bracket depth (E1M H5)" .. vm, function()
        local function zero()
            return 0
        end
        for text, want in pairs({
            ["((time>=0&energy.current))|moving"] = false, -- E1V's own
            ["((moving))|(((time)))"] = false,
            ["!((time>=0&rage))"] = true,
            ["!(!(rage))"] = false,
            ["!!((rage))"] = false,
            ["((time>=0&moving)+1)=1"] = true,
            ["((ceil(time-1)))=-1"] = true, -- beside `=` it stays a number
            ["(ceil(time-1))=-1"] = true,
            ["(time>=0)^((time>=0&rage))"] = true,
        }) do
            for _, how in ipairs({ "shipped", "raw" }) do
                assert.are.equal(want, truth(judge(how, text)(zero)), how .. " " .. text)
            end
        end
        meansIt("a number as a yes/no", { "+", "-" }, "%(%s*%(", { "shipped", "raw" })
    end)

    it(
        "a number field keeps a number beside `&`, `|` and `!`, and reads the rest as a condition does (L2496)" .. vm,
        function()
            meansIt("no number as a yes/no", { "+", "-" }, "%(", { "field" }, true)
            meansIt("no number as a yes/no, max and min", { "+", "<?", ">?" }, "[<>]%?", { "field" }, true)
        end
    )

    it("`<?` and `>?` mean what the tree reads, beside brackets, calls, signs and in chains (L2490)" .. vm, function()
        meansIt("max and min", { "+", "-", "<?", ">?", "<?", ">?" }, "[<>]%?", { "shipped", "raw" })
    end)

    it(EDIT_ROUNDS .. " rounds of random edits read back as the edited tree, and mean it (V58)" .. vm, function()
        local r, bad, counts = rng(seedOf("condition edits")), {}, {}
        local pool = {}
        for _, c in ipairs(G.classes()) do
            for _, item in ipairs(shipped(c)) do
                pool[#pool + 1] = { item[1], c.class }
            end
        end
        local CHECKS = {
            { key = "buff.n.up" },
            { key = "buff.n.up", negated = true },
            { key = "cooldown.n.remains", op = ">", value = "2" },
            { key = "variable.n", op = "<=", value = "(time - 3)" },
            { raw = "(time+3)>active_enemies" },
            { raw = "buff.n.up|buff.m.up&buff.o.up" },
            { key = "time", op = ">", value = "2&buff.m.up" },
        }
        for round = 1, EDIT_ROUNDS do
            local t
            world = G.SYNTH_CLASS
            if round % 3 == 0 then
                local item = pool[r(#pool)]
                t, world = item[1], item[2]
            else
                t = typed(r)
            end
            local tree = C.Parse(t)
            for _ = 1, r(6) do
                local ids, groups = {}, {}
                each(tree.root, function(n)
                    ids[#ids + 1] = n.id
                    groups[#groups + 1] = n.kind == "group" and n.id or nil
                end)
                local op = {
                    kind = ({
                        "any",
                        "not",
                        "edit",
                        "add_check",
                        "add_group",
                        "delete",
                        "move_up",
                        "move_down",
                        "move_into",
                        "fix_not_bracket",
                    })[r(10)],
                    id = ids[r(#ids)],
                    any = r(2) == 1,
                    negated = r(2) == 1,
                    into = groups[r(#groups)],
                    check = CHECKS[r(#CHECKS)],
                }
                local before = G.serialize("t", tree)
                local new, issues = C.Apply(tree, op)
                assert.are.same(before, G.serialize("t", tree)) -- the given tree is never changed
                assert.is_nil(issues)
                if new ~= tree then
                    counts[op.kind] = (counts[op.kind] or 0) + 1
                    local seen = {}
                    each(new.root, function(n, parent)
                        if seen[n.id] or n.id >= new.nextId then
                            add(bad, "id " .. n.id .. " twice after " .. op.kind .. ": " .. t)
                        end
                        seen[n.id] = true
                        if n.dirty and parent and not parent.dirty then
                            add(bad, "a clean parent after " .. op.kind .. ": " .. t)
                        end
                        -- what was not touched is still its own bytes
                        if not n.dirty and C.Render(new, n.id) ~= new.text:sub(n.from, n.to) then
                            add(bad, "an untouched node changed: " .. t)
                        end
                        if n.implied and (n.any or n.negated or not parent.any) then
                            add(bad, "an implied group that is not one: " .. t)
                        end
                    end)
                end
                tree = new
            end
            local s = C.Render(tree)
            local back = C.Parse(s)
            if not back then
                add(bad, "does not parse: " .. s)
            elseif G.serialize("t", shape(back.root, true))[1] ~= nil then
                local a = table.concat(G.serialize("t", shape(tree.root, true)), "\n")
                local b = table.concat(G.serialize("t", shape(back.root, true)), "\n")
                if a ~= b then
                    add(bad, "reads back as another tree: " .. s)
                end
            end
            if back and #tree.root.items > 0 then
                local quirk = warned((C.Check(tree)))
                local full = bracketed(tree.root)
                for state = 1, 6 do
                    local V = values(state)
                    local want = truth(judge("shipped", full)(V))
                    if not quirk and truth(judge("shipped", s)(V)) ~= want then
                        add(bad, "means something else than with all its brackets: " .. s .. " / " .. full)
                    end
                    if meaning("shipped", tree, V) ~= want then
                        add(bad, "the brackets mean something else than the tree: " .. full)
                    end
                end
            end
        end
        assert.are.same({}, bad)
        for _, kind in ipairs({ "any", "not", "edit", "add_check", "add_group", "delete", "move_up", "move_down" }) do
            assert.is_true((counts[kind] or 0) > EDIT_ROUNDS / 20, kind .. " " .. tostring(counts[kind]))
        end
        assert.is_true((counts.move_into or 0) > EDIT_ROUNDS / 40 and (counts.fix_not_bracket or 0) > 0)
    end)

    local function edit(text, ...)
        local tree = assert(C.Parse(text))
        for _, op in ipairs({ ... }) do
            local at = op.at
            if at then -- the node whose own text it is
                each(tree.root, function(n)
                    if C.Render(tree, n.id) == at and n.id ~= tree.root.id then
                        op.id = n.id
                    end
                    if op.into == C.Render(tree, n.id) then
                        op.into = n.id
                    end
                end)
                assert.is_truthy(op.id, "no node " .. at .. " in " .. C.Render(tree))
            end
            tree = C.Apply(tree, op)
        end
        return C.Render(tree), tree
    end

    it("keeps the groups the player made and writes none for the operator order (V14, O-R6-3)" .. vm, function()
        for _, t in ipairs({ "a&(b&c)", "a|(b&c)", "x&(a|b&c)" }) do
            assert.are.equal(
                t .. (t:find("^a|") and "|z" or "&z"),
                (edit(t, { kind = "add_check", check = { key = "z" } }))
            )
            assert.are.equal(t, C.Render(allDirty(C.Parse(t))))
        end
        assert.are.equal("a&b|c|z", (edit("a&b|c", { kind = "add_check", check = { key = "z" } })))
        assert.are.equal("a&b|z", (edit("a&b|c", { kind = "edit", at = "c", check = { key = "z" } })))
        assert.are.equal("a & b|z", (edit("a & b | c", { kind = "edit", at = "c", check = { key = "z" } })))
        -- touching an implied group makes it a real one
        assert.are.equal("(a|b)|c", (edit("a&b|c", { kind = "any", at = "a&b", any = true })))
        assert.are.equal("!(a&b)|c", (edit("a&b|c", { kind = "not", at = "a&b", negated = true })))
        -- under a parent of its own type it merges
        assert.are.equal("a&b&c", (edit("a&b|c", { kind = "any", any = false })))
        assert.are.equal("a|c", (edit("a&b|c", { kind = "delete", at = "b" })))
    end)

    it("edits: type, Not, add, delete, move, and the tidy-up (19.4)" .. vm, function()
        assert.are.equal("a|b", (edit("a&b", { kind = "any", any = true })))
        assert.are.equal("!(a&b)", (edit("a&b", { kind = "not", negated = true })))
        assert.are.equal("a&b", (edit("!(a&b)", { kind = "not", negated = false })))
        assert.are.equal("!a", (edit("a", { kind = "not", negated = true })))
        assert.are.equal("!((a+1)>2)", (edit("(a+1)>2", { kind = "not", at = "(a+1)>2", negated = true })))
        assert.are.equal("b&a&c", (edit("a&b&c", { kind = "move_up", at = "b" })))
        assert.are.equal("a&c&b", (edit("a&b&c", { kind = "move_down", at = "b" })))
        assert.are.equal("(b|c|a)", "(" .. edit("a&(b|c)", { kind = "move_into", at = "a", into = "(b|c)" }) .. ")")
        assert.are.equal("d&(b|c|a)", (edit("a&d&(b|c)", { kind = "move_into", at = "a", into = "(b|c)" })))
        assert.are.equal("a&b", (edit("a&(b|c)", { kind = "delete", at = "c" })))
        assert.are.equal("a", (edit("a&(b|c)", { kind = "delete", at = "(b|c)" })))
        assert.are.equal("a", (edit("a&(b)", { kind = "delete", at = "(b)" })))
        assert.are.equal("", (edit("a", { kind = "delete", at = "a" })))
        -- an index past either end is that end; Lua's insert would lose a check there
        for index, want in pairs({ [0] = "z&a&b", [-3] = "z&a&b", [4] = "a&b&z", [99] = "a&b&z" }) do
            assert.are.equal(want, (edit("a&b", { kind = "add_check", index = index, check = { key = "z" } })))
            assert.are.equal(want, (edit("a&b", { kind = "add_group", index = index, check = { key = "z" } })))
            local s = edit("z&(a&b)", { kind = "move_into", at = "z", into = "(a&b)", index = index })
            assert.are.equal(want, s)
        end
        -- where: `index` in the group, else at its end
        assert.are.equal("z&a&b", (edit("a&b", { kind = "add_check", index = 1, check = { key = "z" } })))
        assert.are.equal("a&z&b", (edit("a&b", { kind = "add_check", index = 2, check = { key = "z" } })))
        assert.are.equal("d&(b|a|c)", (edit("a&d&(b|c)", { kind = "move_into", at = "a", into = "(b|c)", index = 2 })))
        local _, first = edit("a&b", { kind = "add_group", index = 1, check = { key = "z" } })
        assert.are.equal("group", first.root.items[1].kind)
        -- a new group: of the other type, one check, and it stays a group while the player fills it
        local s, tree = edit("a&b", { kind = "add_group", check = { key = "c" } })
        assert.are.equal("a&b&c", s)
        local g = tree.root.items[3]
        assert.are.same({ "group", true, 1 }, { g.kind, g.any, #g.items })
        tree = C.Apply(tree, { kind = "add_check", id = g.id, check = { key = "d", op = ">", value = "2" } })
        assert.are.equal("a&b&(c|d>2)", C.Render(tree))
        -- a value with an operator in it is what the text says
        s, tree = edit("a&b", { kind = "edit", at = "b", check = { key = "c", op = ">", value = "2|d" } })
        assert.are.equal("a&(c>2|d)", s)
        assert.are.equal("group", tree.root.items[2].kind)
        -- spaces of an untouched neighbour stay, a changed check has none
        assert.are.equal(
            "a >  2&c<3",
            (edit(" a >  2 & b", { kind = "edit", at = "b", check = { key = "c", op = "<", value = "3" } }))
        )
        -- nothing to do, or not possible: the same tree
        tree = C.Parse("a&(b|c)")
        local group = tree.root.items[2]
        for _, op in ipairs({
            { kind = "any", any = false },
            { kind = "not", negated = false },
            { kind = "delete" },
            { kind = "move_up" },
            { kind = "move_up", id = tree.root.items[1].id },
            { kind = "move_down", id = group.id },
            { kind = "move_into", id = group.id, into = group.id },
            { kind = "move_into", id = tree.root.items[1].id, into = tree.root.id },
            { kind = "fix_not_bracket", id = group.id },
            { kind = "edit", id = group.id, check = { key = "z" } },
            { kind = "nothing" },
            { kind = "delete", id = 99 },
        }) do
            assert.are.equal(tree, (C.Apply(tree, op)), op.kind)
        end
        -- a check with an error changes nothing and says why
        for _, check in ipairs({ { key = "a", op = ">" }, { raw = "b)" }, { raw = "(b" }, {}, { raw = "" } }) do
            local new, issues = C.Apply(tree, { kind = "add_check", check = check })
            assert.are.equal(tree, new)
            assert.are.equal("error", issues[1].severity)
        end
    end)

    it("Fix rewrites a Not the compiler misreads, and only Fix does (V15, O-R6-2)" .. vm, function()
        for text, want in pairs({
            ["!(a+10)>50"] = "!((a+10)>50)",
            ["!(a+10)>50&b"] = "!((a+10)>50)&b",
            ["b | ! ( a ) = c"] = "b|!(( a ) = c)",
            ["!!(a)>b"] = "(a)>b",
            ["!a>2|b"] = "!(a>2)|b",
            ["!a - 2"] = "!(a-2)",
        }) do
            local tree, issues = C.Parse(text)
            assert.are.equal(text, C.Render(tree))
            assert.are.equal(1, #issues)
            local i = issues[1]
            assert.are.same({ "warning", "fix_not_bracket" }, { i.severity, i.fix })
            -- an edit elsewhere keeps the text and the warning
            local other = C.Apply(tree, { kind = "add_group", check = { key = "z" } })
            assert.is_truthy(C.Render(other):find(C.Render(tree, i.id), 1, true))
            assert.is_true(warned((C.Check(other))))
            local fixed = C.Apply(tree, { kind = i.fix, id = i.id })
            assert.are.equal(want, C.Render(fixed))
            assert.are.same({}, (C.Check(fixed)))
            assert.are.equal(bracketed(tree.root):gsub("%s", ""), (bracketed(C.Parse(want).root):gsub("%s", "")))
        end
        -- what the shipped compiler makes of the two, and of what Fix writes: a variable is 2, so `!(variable.x>1)` is no
        local function two()
            return 2
        end
        for text, want in pairs({ ["!variable.x>1"] = false, ["!(variable.x>1)"] = false }) do
            assert.are.equal(want, judge("shipped", text)(two), text)
        end
        assert.is_true(judge("shipped", "!variable.x<1")(two))
        assert.is_true(judge("shipped", "!variable.x>=0")(two)) -- (not 2)>=0: yes; not (2>=0) is no
        assert.is_false(judge("shipped", "!(variable.x>=0)")(two))
        -- inside a check's own text there is no node to fix: the warning alone, and the text stays
        local _, issues = C.Parse("a>min(!(b)>c)&!(d)&e")
        assert.are.equal(1, #issues)
        assert.is_nil(issues[1].fix)
    end)

    it("keeps `==` as written and warns: the compiler compares its sides as yes/no, not as numbers" .. vm, function()
        local V = function()
            return 3
        end
        assert.is_false(judge("shipped", "active_enemies=1")(V))
        assert.is_true(judge("shipped", "active_enemies==1")(V)) -- the judge's own answer: what the warning is about
        local tree, issues = C.Parse("active_enemies==1&buff.a.up")
        assert.are.same(
            { "warning", "double_equals", 15, 16 },
            { issues[1].severity, issues[1].code, issues[1].from, issues[1].to }
        )
        assert.are.equal("active_enemies==1&buff.a.up", C.Render(allDirty(tree)))
    end)

    it("7.1's restrictions, row by row: an error, or a warning by the Now value (V16, V49)" .. vm, function()
        local names = {
            get = function(kind, key)
                return kind == "resource" and key == "energy" and {}
                    or kind == "variable" and key == "yes" and { type = "bool" }
                    or kind ~= "resource" and kind ~= "scalar" and kind ~= "table" and {}
                    or nil
            end,
        }
        local function codes(key, entry, text, now)
            local out = {}
            for _, i in ipairs((C.Check(text, Apl.RestrictFor(key, entry), names, now))) do
                out[#out + 1] = (i.severity == "warning" and "~" or "") .. i.code
            end
            return table.concat(out, " ")
        end
        local E = { action = "x" }
        local function rows(key, entry, t)
            for text, want in pairs(t) do
                assert.are.equal(want, codes(key, entry, text), key .. "=" .. text)
            end
        end
        -- what no number field takes, whatever its range
        local YES_NO = {
            ["buff.x.up"] = "not_number",
            ["!buff.x.stack"] = "not_number",
            ["time>2"] = "not_number",
            ["time&2"] = "not_number",
            ["variable.yes"] = "not_number",
            ["variable.x"] = "",
            [""] = "",
        }
        for _, key in ipairs({ "max_cycle_targets", "line_cd", "sec", "extra_amount" }) do
            rows(key, E, YES_NO)
        end
        rows("max_cycle_targets", E, {
            ["1"] = "",
            ["2"] = "",
            ["0"] = "range",
            ["-1"] = "range",
            ["2.5"] = "range",
            ["3-3"] = "range",
            ["active_enemies-2"] = "",
            ["buff.x.stack"] = "",
            ["buff.x.remains"] = "not_whole",
            ["cooldown.x.charges_fractional+1"] = "not_whole",
            ["floor(buff.x.remains)"] = "",
            ["active_enemies/2"] = "operator_not_allowed",
            ["active_enemies%2"] = "operator_not_allowed",
        })
        rows("line_cd", E, { ["0"] = "", ["1.5"] = "", ["-0.5"] = "range", ["cooldown.x.remains/2"] = "" })
        rows("sec", E, { ["0"] = "range", ["0.1"] = "", ["-1"] = "range", ["cooldown.x.remains"] = "" })
        rows("extra_amount", E, { ["0"] = "", ["15"] = "", ["-5"] = "range", ["energy.max-20"] = "", ["energy"] = "" })
        -- Set Variable's Value, Value when Conditions are Not Met and Default, by the Operation
        for _, key in ipairs({ "value", "value_else", "default" }) do
            for _, op in ipairs({ "set", "setif", "reset" }) do
                rows(key, { op = op }, { ["5"] = "", ["-1.5"] = "", ["buff.x.up"] = "", ["time>2&buff.x.up"] = "" })
            end
            for _, op in ipairs({ "add", "sub", "mul", "div", "mod", "pow", "min", "max" }) do
                rows(
                    key,
                    { op = op },
                    { ["-1.5"] = "", ["variable.x"] = "", ["buff.x.up"] = "not_number", ["1>2"] = "not_number" }
                )
            end
        end
        -- a condition takes a number too: the engine reads 0 as no
        for _, key in ipairs({
            "criteria",
            "strict_if",
            "target_if",
            "early_chain_if",
            "interrupt_if",
            "label_if",
            "icon_if",
        }) do
            rows(key, E, { ["buff.x.up"] = "", ["buff.x.stack"] = "", ["1"] = "", ["time>2"] = "" })
        end
        -- the Now value: a warning only, and never beside an error
        assert.are.equal("~range_now", codes("max_cycle_targets", E, "active_enemies-2", 0))
        assert.are.equal("", codes("max_cycle_targets", E, "active_enemies-2", 1))
        assert.are.equal("~range_now", codes("max_cycle_targets", E, "variable.x", 1.5))
        assert.are.equal("~range_now", codes("sec", E, "variable.x", 0))
        assert.are.equal("", codes("line_cd", E, "variable.x", 0))
        assert.are.equal("range", codes("max_cycle_targets", E, "0", 0))
        assert.are.equal("not_number", codes("sec", E, "buff.x.up", 0))
        assert.are.equal("", codes("criteria", E, "variable.x", 0))
        -- the message's values
        local i = C.Check("0", Apl.RestrictFor("sec", E))[1]
        assert.are.same({ min = 0, minOpen = true, unit = "seconds", value = 0 }, i.args)
        i = C.Check("0", Apl.RestrictFor("max_cycle_targets", E))[1]
        assert.are.same({ min = 1, whole = true, unit = "targets", value = 0 }, i.args)
        assert.are.equal("buff.x.up", C.Check("buff.x.up", Apl.RestrictFor("sec", E))[1].args.name)
        -- a maximum, an allow-list of names, and allowed operators
        local r = { resultType = "number", max = 3, names = { "time" }, operators = { "+" } }
        assert.are.equal("range", C.Check("4", r)[1].code)
        assert.are.same({}, (C.Check("time+3", r)))
        i = C.Check("time*energy", r)
        assert.are.same({ "operator_not_allowed", "name_not_allowed" }, { i[1].code, i[2].code })
        -- what a text makes, for the Value field's "Number" / "Yes/No"
        for text, want in pairs({ ["time>2"] = "bool", ["5"] = "number", ["variable.x"] = "unknown", ["a&b"] = "bool" }) do
            assert.are.equal(want, (select(2, C.Check(text))), text)
        end
    end)

    it("warns of a name nobody knows, at its part and on its node; never an error (R7)" .. vm, function()
        local names = {
            get = function(kind, key)
                return kind == "aura" and key == "x" and {}
                    or kind == "table" and key == "thing" and { fields = { on = { type = "bool" } } }
                    or kind == "scalar" and key == "bare" and { type = "number" }
                    or nil
            end,
        }
        local function said(text)
            local out = {}
            for _, i in ipairs((C.Check(text, nil, names))) do
                assert.are.equal("warning", i.severity)
                out[#out + 1] = i.code .. ":" .. text:sub(i.from, i.to) .. ":" .. i.args.part
            end
            return table.concat(out, " ")
        end
        assert.are.equal("", said("buff.x.up&thing.on|bare>2&time>1&gcd.max>1"))
        assert.are.equal("unknown_name:y:object", said("buff.x.up&buff.y.up"))
        assert.are.equal("unknown_name:nope:field", said("buff.x.nope>2"))
        assert.are.equal("unknown_name:off:field", said("thing.off"))
        assert.are.equal("unknown_name:other:namespace", said("other.y"))
        assert.are.equal("unknown_name:other:namespace", said("other"))
        assert.are.same({}, (C.Check("other.y&buff.z.up"))) -- no lookup: nothing to say
        -- after an edit the places are the new text's, the id the edited tree's
        local tree = C.Apply(C.Parse("buff.x.up & (a|b)"), { kind = "move_down", id = 2 })
        local i = C.Check(tree, nil, names)[1]
        assert.are.equal("a", C.Render(tree):sub(i.from, i.to))
        assert.are.equal("a", C.Render(tree, i.id))
    end)

    it("folds the checks' values into each group's mark; an unknown one stays unknown" .. vm, function()
        local tree = C.Parse("a&!(b|c)&(d)")
        local a, g, d = tree.root.items[1].id, tree.root.items[2], tree.root.items[3].id
        local b, c = g.items[1].id, g.items[2].id
        local function fold(v)
            local m = C.Fold(tree, v)
            return tostring(m[g.id]) .. " " .. tostring(m[tree.root.id])
        end
        assert.are.equal("true true", fold({ [a] = true, [b] = false, [c] = 0, [d] = 3 }))
        assert.are.equal("false false", fold({ [a] = true, [b] = true, [d] = 3 }))
        assert.are.equal("nil nil", fold({ [a] = true, [b] = false, [d] = 3 }))
        assert.are.equal("nil false", fold({ [a] = 0, [b] = false, [d] = 3 }))
        assert.is_true(C.Fold(C.Parse(""), {})[1])
    end)
end

-- once per VM: make test's LuaJIT pass runs the first, its PUC pass (`--tags=puc`) the second
describe("the condition tree", function()
    body("")
end)
describe("the condition tree", function()
    body(" #puc")
end)
