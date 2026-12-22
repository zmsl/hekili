-- tests/Forever/apl_docs_spec.lua (L2409 lane C3, code design 2.3, 3.1, 3.5, 3.6; matrix V10, V27, V28, V45, V47, V51,
-- V69, V85): the contract's words (src/Hekili/Engine/Schema/AplDocs.lua) and the class packs' state names' words. Every key,
-- entry type, operator, name, field and issue code has its words, in all six languages; every check of every shipped
-- priority reads back as a sentence, with no name left as code; every topic a topic leads to exists. Both VMs (#puc).
local G = require("Forever.helpers.apl_golden")

local SCHEMA = "src/Hekili/Engine/Schema/"
local LOCALES = { "enUS", "deDE", "esES", "frFR", "itIT", "zhCN" }
local SAFE = { pairs = pairs, ipairs = ipairs, type = type, tonumber = tonumber, tostring = tostring, table = table }

-- a language file's table, through a stand-in LibStub; nil where the text is not translated
local function locale(app, name)
    local L = {}
    local chunk = assert(loadfile("src/" .. app .. "/Locales/" .. name .. ".lua"))
    setfenv(chunk, {
        LibStub = function()
            return {
                NewLocale = function()
                    return L
                end,
            }
        end,
    })
    chunk()
    return L
end

-- The contract with language `name`'s words, the texts it asks for that the language lacks, the globals it touches, and
-- the texts it got
local function load(name)
    local L, lacks, touched, used = locale("Hekili", name or "enUS"), {}, {}, {}
    local ns = {
        L = setmetatable({}, {
            __index = function(_, k)
                if L[k] == nil then
                    lacks[#lacks + 1] = k
                end
                used[#used + 1] = type(L[k]) == "string" and L[k] or k
                return used[#used]
            end,
        }),
    }
    for _, f in ipairs({ "Apl", "AplCondition" }) do
        assert(loadfile(SCHEMA .. f .. ".lua"))("Hekili", ns)
    end
    local chunk = assert(loadfile(SCHEMA .. "AplDocs.lua"))
    setfenv(
        chunk,
        setmetatable({}, {
            __index = function(_, k)
                if SAFE[k] == nil then
                    touched[#touched + 1] = tostring(k)
                end
                return SAFE[k]
            end,
            __newindex = function(_, k)
                touched[#touched + 1] = tostring(k)
            end,
        })
    )
    chunk("Hekili", ns)
    return ns.Apl, lacks, touched, used
end
local Apl = load()
local Docs, Condition = Apl.Docs, Apl.Condition

local function read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

local function text(v, what)
    assert.are.equal("string", type(v), what)
    assert.is_true(#v > 0, what)
end

-- a lookup over plain labels: [kind] = { [key] = item }
local function lookup(items)
    return {
        get = function(kind, key)
            return items[kind] and items[kind][key]
        end,
    }
end
local NAMES = lookup({
    aura = { a = { label = "{spell:1}" } },
    ability = { b = { label = "{spell:2}" }, m = { label = "{item:9}" } },
    talent = { t = { label = "{spell:3}" } },
    setting = {
        on = { label = "Use It", type = "bool" },
        s = { label = "Threshold", type = "percent" },
        w = { type = "text" },
    },
    window = { w = { label = "opener" } },
    resource = { energy = { label = "Energy" } },
    scalar = {
        left = { label = "Swing Time Left", doc = "The time to it.", type = "seconds" },
        out = {
            type = "bool",
            label = "Pet",
            doc = "Yes while it is out.",
            say = { yes = "Your pet is out", no = "Your pet is not out" },
        },
    },
    table = {
        tab = { label = "Tab", doc = "A table.", fields = { all = { doc = "x", type = "bool", label = "All" } } },
    },
})
local function say(condition, names, docs)
    local A = docs or Apl
    local tree, issues = A.Condition.Parse(condition)
    assert(tree, condition .. " " .. tostring(issues[1] and issues[1].code))
    return A.Docs.Describe(tree, names or NAMES)
end
local function one(condition)
    local rows = say(condition)
    assert.are.equal(1, #rows, condition)
    return rows[1].text, rows[1]
end

-- the lookup over a booted class: its registries and its state names' words, each object under a stand-in label
local worlds = {}
local function world(c)
    if not worlds[c] then
        local H = G.boot(c)
        local class = H.Hekili.Class
        local FROM = { ability = class.abilities, aura = class.auras, talent = class.talents }
        worlds[c] = {
            meta = class.stateMeta,
            class = class,
            names = {
                get = function(kind, key)
                    if kind == "scalar" or kind == "table" then
                        return class.stateMeta[key]
                    elseif kind == "resource" then
                        return (class.resources[key] or key == "health") and { label = "<" .. key .. ">" }
                    elseif FROM[kind] and not FROM[kind][key] then
                        return nil
                    end
                    return { label = "<" .. key .. ">" }
                end,
            },
        }
    end
    return worlds[c]
end

local function conditions(entry, out)
    for k, v in pairs(entry) do
        local row = Apl.KEYS[k]
        if row and (row.control == "cond" or row.control == "expr") and type(v) == "string" then
            out[Apl.ToText(k, v)] = true
        end
    end
    for _, m in ipairs(entry.steps or {}) do
        conditions(m, out)
    end
end
local function shipped(c)
    local out, list = {}, {}
    for _, p in ipairs(c.packs) do
        for _, l in ipairs(G.realLines(read(c.dir .. p .. ".simc"))) do
            conditions(Apl.ParseLine((l:gsub("^[%w_%.]+%+?=/?", "", 1))), out)
        end
    end
    for t in pairs(out) do
        list[#list + 1] = t
    end
    table.sort(list)
    return list
end

local function body(vm)
    it("names nothing but the contract and ns.L, and has every text in all six languages" .. vm, function()
        for _, l in ipairs(LOCALES) do
            local _, lacks, touched = load(l)
            assert.are.same({}, lacks, l)
            assert.are.same({}, touched, l)
        end
    end)

    it("has the words of every key, entry type, operator, name and field" .. vm, function()
        for key, row in pairs(Apl.KEYS) do
            local d = Docs.KEY[key]
            if row.section then
                text(d and d.label, key)
                text(d.tip, key)
                assert.are.equal(row.section == "modifiers", d.category ~= nil, key .. " category")
                for _, v in ipairs(row.choices or {}) do
                    text(d.choices[v] and d.choices[v].label, key .. " " .. v)
                    text(d.choices[v].tip, key .. " " .. v)
                end
                assert.is_truthy(Docs.Info("key:" .. key), key)
            end
        end
        for key in pairs(Docs.KEY) do
            assert.is_truthy(Apl.KEYS[key] and Apl.KEYS[key].section, key)
        end
        for _, t in ipairs(Apl.TYPES) do
            text(Docs.TYPE[t.key] and Docs.TYPE[t.key].label, t.key)
            text(Docs.TYPE[t.key].info, t.key)
        end
        for _, o in ipairs(Condition.OPERATORS) do
            text(Docs.OP[o.symbol] and Docs.OP[o.symbol].label, o.symbol)
            text(Docs.OP[o.symbol].info, o.symbol)
        end
        local function fields(who, row, d)
            for _, list in ipairs({ "fields", "more" }) do
                for f, t in pairs(row[list] or {}) do
                    local w = d[list] and d[list][f]
                    text(w and w.label, who .. " " .. f)
                    text(w.info, who .. " " .. f)
                    -- a yes/no field has its own two sentences, a number field may be built from its label
                    assert.is_true(t.type ~= "bool" or w.say ~= nil and w.say.yes ~= nil and w.say.no ~= nil, who .. f)
                end
                for f in pairs(d[list] or {}) do
                    assert.is_truthy(row[list] and row[list][f], who .. " has no field " .. f)
                end
            end
        end
        for ns, row in pairs(Condition.NAMES) do
            text(Docs.NS[ns] and Docs.NS[ns].label, ns)
            text(Docs.NS[ns].info, ns)
            fields(ns, row, Docs.NS[ns])
        end
        fields("resource", { fields = Condition.RESOURCE }, { fields = Docs.RESOURCE.fields })
        text(Docs.RESOURCE.info)
    end)

    it("has a line for every issue code the contract can give" .. vm, function()
        local codes, n = {}, 0
        local src = read(SCHEMA .. "AplCondition.lua")
        for c in src:gmatch('"error", "([%l_]+)"') do
            codes[c] = true
        end
        for c in src:gmatch('"warning", "([%l_]+)"') do
            codes[c] = true
        end
        for c in src:gmatch('return check, "([%l_]+)"') do
            codes[c] = true
        end
        for c in (src .. read(SCHEMA .. "Apl.lua")):gmatch('code = "([%l_]+)"') do
            codes[c] = true
        end
        for c in src:gmatch('"(not_[bc][%l_]+)"') do -- a check's quirk is its issue's code
            codes[c] = true
        end
        for c in pairs(codes) do
            n = n + 1
            local line =
                Docs.IssueText({ code = c, args = { min = 1, max = 5, value = 0, name = "n", op = "/", text = "x" } })
            text(line, c)
            assert.is_nil(line:find("%s", 1, true), c)
        end
        assert.is_true(n >= 20 and codes.not_bracket and codes.not_compare and codes.unclosed and codes.focus, n)
        -- a code from elsewhere shows itself, never an error
        assert.are.equal("no_such", Docs.IssueText({ code = "no_such" }))
    end)

    it("IssueText and RestrictText word each range, and name what is wrong" .. vm, function()
        local function first(t, restrict, now)
            return Docs.IssueText(Condition.Check(t, restrict, NAMES, now)[1])
        end
        local whole = { resultType = "integer", min = 1, unit = "targets" }
        assert.are.equal("Must be a whole number of 1 or more.", first("0", whole))
        assert.are.equal("Must be a whole number of 1 or more.", first("2.5", whole))
        assert.are.equal("Must be a number over 0.", first("0", { resultType = "number", min = 0, minOpen = true }))
        assert.are.equal("Must be a number from 1 to 5.", first("9", { resultType = "number", min = 1, max = 5 }))
        assert.are.equal("Must be a number of 5 or less.", first("9", { resultType = "number", max = 5 }))
        assert.are.equal("Must be a number.", first("buff.a.up", { resultType = "number" }))
        assert.are.equal(
            "Now 0: must be 1 or more to have an effect.",
            first("active_enemies-2", { resultType = "number", min = 1 }, 0)
        )
        assert.are.equal("Unknown name here: zzz. Check its spelling.", first("zzz"))
        assert.are.equal("Must be a whole number of 1 or more. Counts targets.", Docs.RestrictText(whole))
        assert.are.equal("A number or a yes/no.", Docs.RestrictText({ resultType = "value" }))
        assert.are.equal("A yes/no condition.", Docs.RestrictText(nil))
    end)

    it("labels are short, Title Case, with no colon, slash or bracket; no text has a dash for a pause" .. vm, function()
        local SMALL = {}
        for w in
            ("a an and are as at by for if in is its left of off on or over per since than the to until when while with"):gmatch(
                "%a+"
            )
        do
            SMALL[w] = true
        end
        local function label(s, max, what)
            what = what .. ": " .. s
            assert.is_true(#s <= max, what)
            assert.is_nil(s:gsub("Yes/No", ""):find("[:/%(%)%.,…]"), what)
            for w in s:gsub("%%s%%*", ""):gmatch("%a+") do
                assert.is_true(SMALL[w] or w:find("^%u") ~= nil, what)
            end
        end
        local n = 0
        local function each(list, max, what)
            for k, d in pairs(list) do
                n = n + 1
                label(d.label, max, what .. " " .. k)
            end
        end
        each(Docs.KEY, 40, "key")
        each(Docs.TYPE, 24, "type")
        each(Docs.OP, 24, "op")
        each(Docs.NS, 24, "ns")
        each(Docs.STATE, 40, "state")
        each(Docs.RESOURCE.fields, 40, "resource")
        for ns, d in pairs(Docs.NS) do
            each(d.fields or {}, 40, ns)
            each(d.more or {}, 40, ns)
        end
        for k, d in pairs(Docs.KEY) do
            if d.category then
                label(d.category, 24, k)
            end
        end
        assert.is_true(n > 200, n)
        for _, l in ipairs(LOCALES) do
            local _, _, _, used = load(l)
            for _, v in ipairs(used) do
                assert.is_nil(v:find("—", 1, true) or v:find("–", 1, true), v)
            end
        end
    end)

    it("reads a check as one sentence per property and polarity, a Not turned into the other sentence" .. vm, function()
        for condition, want in pairs({
            ["buff.a.up"] = "{spell:1} is up",
            ["!buff.a.up"] = "{spell:1} is not up",
            ["buff.a.down"] = "{spell:1} is not up",
            ["!buff.a.down"] = "{spell:1} is up",
            ["debuff.a.up"] = "{spell:1} is on your target",
            ["active_dot.a>=2"] = "{spell:1} is on at least 2 enemies",
            ["dot.a.remains<=3"] = "{spell:1} has at most 3 sec left on your target",
            ["buff.a.remains>1.5"] = "{spell:1} has more than 1.5 sec left",
            ["!(buff.a.remains>1.5)"] = "{spell:1} has at most 1.5 sec left",
            ["buff.a.stack>=1"] = "{spell:1} has at least 1 stack",
            ["buff.a.stack!=2"] = "{spell:1} does not have exactly 2 stacks",
            -- a right side that is no plain number: the property by its name
            ["cooldown.b.remains<gcd.max*2"] = "{spell:2}: Time Left is less than gcd.max*2",
            ["fight_remains<=settings.s"] = "Fight Time Left is at most Threshold",
            ["variable.x>=settings.s"] = "x is at least Threshold",
            ["action.b.known"] = "You know {spell:2}",
            ["action.m.known"] = "You have {item:9}",
            ["!action.m.enabled"] = "You do not have {item:9}",
            ["action.b.ready"] = "{spell:2} is usable soon enough",
            ["action.b.cast_time<1.5"] = "{spell:2} takes less than 1.5 sec to cast",
            ["action.b.time_since>5"] = "You last used {spell:2} more than 5 sec ago",
            ["cooldown.b.duration>60"] = "The cooldown of {spell:2} is longer than 60 sec",
            ["talent.t.rank>=2"] = "The talent {spell:3} has at least 2 ranks",
            ["!talent.t.enabled"] = "You do not have the talent {spell:3}",
            -- the lowest amount says "at least", the highest "at most"; asked the other way, neither is what you have
            ["energy.lo>=55"] = "You have at least 55 Energy",
            ["energy.lo<=55"] = "Energy: Lowest Amount is at most 55",
            ["!(energy.lo>=40)"] = "Energy: Lowest Amount is less than 40",
            ["energy.hi<55"] = "You have less than 55 Energy",
            ["energy.hi>=55"] = "Energy: Highest Amount is at least 55",
            ["energy.pct_lo>20"] = "You have more than 20% Energy",
            ["energy.pct_lo<20"] = "Energy: Lowest Percent is less than 20%",
            ["energy.pct_hi<=20"] = "You have at most 20% Energy",
            ["energy.pct_hi>20"] = "Energy: Highest Percent is more than 20%",
            ["energy.current<=55"] = "You have at most 55 Energy",
            -- no time left is the other state
            ["buff.a.remains<=0"] = "{spell:1} is not up",
            ["buff.a.remains>0"] = "{spell:1} is up",
            ["debuff.a.remains=0"] = "{spell:1} is not on your target",
            ["cooldown.b.remains=0"] = "{spell:2} is off cooldown",
            ["action.b.remains=0"] = "{spell:2} is not on your target",
            ["action.b.usable_in=0"] = "{spell:2} is off cooldown",
            ["pet.imp.remains=0"] = "imp is not out",
            ["window.w.remains=0"] = "The window opener is closed",
            ["gcd.remains<=0"] = "The global cooldown is over",
            ["!(gcd.remains<=0)"] = "The global cooldown is not over",
            ["time=0"] = "You are not in combat",
            ["time>0"] = "You are in combat",
            ["action.b.cast=0"] = "{spell:2} is instant",
            ["action.b.cast!=0"] = "{spell:2} is not instant",
            ["energy.time_to_40<2"] = "Energy: Time to 40 is less than 2 sec",
            ["settings.on"] = "Use It is on",
            ["!settings.on"] = "Use It is off",
            ["energy.pct<=settings.s"] = "Energy: Percent is at most Threshold",
            ["settings.s=40"] = "Threshold is 40%",
            ["settings.w!='none'"] = "settings.w is not 'none'",
            ["variable.x"] = "x is true",
            ["!variable.x"] = "x is false",
            ["variable.x>=2"] = "x is at least 2",
            ["target.within5"] = "Your target is within 5 yd",
            ["!target.within8"] = "Your target may be farther than 8 yd",
            ["!target.outside5"] = "Your target may be closer than 5 yd",
            ["!target.range8to25"] = "Your target may be closer than 8 yd or farther than 25 yd",
            ["target.distance<8"] = "Target: Distance is less than 8",
            ["window.w.next.b"] = "{spell:2} is next in the window opener",
            ["prev.1.b"] = "{spell:2} was your last cast",
            ["!prev.b"] = "{spell:2} was not your last cast",
            ["left<=1"] = "Swing Time Left is at most 1 sec",
            ["out"] = "Your pet is out",
            ["!out"] = "Your pet is not out",
            ["tab.all"] = "All is true",
            ["time>=5"] = "You have been in combat for 5 sec or more",
            ["fight_remains<20"] = "The fight ends in less than 20 sec",
            ["gcd.remains<0.5"] = "The global cooldown ends in less than 0.5 sec",
            ["target.time_to_die<10"] = "Your target dies in less than 10 sec",
            ["active_enemies>1"] = "You face more than 1 enemy",
            ["active_enemies>=3"] = "You face at least 3 enemies",
        }) do
            local got, row = one(condition)
            assert.are.equal(want, got, condition)
            assert.is_nil(row.fallback, condition)
        end
        -- a name nobody describes, and a check with no such shape, stand in the sentence as they are written
        for condition, want in pairs({
            ["zzz"] = "zzz is true",
            ["!zzz"] = "zzz is false",
            ["zzz>=2"] = "zzz is at least 2",
            ["prev.2.b"] = "prev.2.b is true",
            ["(energy.lo+10)>=40"] = "(energy.lo+10)>=40 is true",
            ["!((energy.lo+10)>=40)"] = "(energy.lo+10)>=40 is false",
            ["energy.lo-10"] = "The value of energy.lo-10",
            ["gcd.max"] = "The value of gcd.max",
            ["3"] = "3",
        }) do
            local got, row = one(condition)
            assert.are.equal(want, got, condition)
            assert.are.equal(condition:find("^gcd") == nil, row.fallback == true, condition)
        end
    end)

    it(
        "rows: a header per group, its checks under it, each with its own text and the zones in its sentence" .. vm,
        function()
            local cond = "!out&(buff.a.up|cooldown.b.remains>2&!talent.t.enabled)&!(buff.a.up|settings.on)"
            local rows, got = say(cond), {}
            for _, r in ipairs(rows) do
                got[#got + 1] = ("%d%s %s"):format(r.depth, r.group and (r.implied and "*" or "+") or "", r.text)
            end
            assert.are.same({
                "0+ All of these are true:",
                "1 Your pet is not out",
                "1+ Any of these is true:",
                "2 {spell:1} is up",
                "2* All of these are true:",
                "3 {spell:2} is ready in more than 2 sec",
                "3 You do not have the talent {spell:3}",
                "1+ None of these is true:",
                "2 {spell:1} is up",
                "2 Use It is on",
            }, got)
            assert.are.equal(cond, rows[1].expr)
            assert.are.equal("!out", rows[2].expr)
            assert.are.equal("!talent.t.enabled", rows[7].expr)
            assert.are.equal("Not all of these are true:", say("!(buff.a.up&out)")[1].text)
            for _, r in ipairs(rows) do
                for _, s in ipairs(r.spans or {}) do
                    assert.is_truthy(Docs.Info(s.key, NAMES), s.key)
                end
            end
            local s = rows[6].spans[1]
            assert.are.equal("{spell:2}", rows[6].text:sub(s.from, s.to))
            assert.are.equal("obj:cooldown.b.remains", s.key)
            -- nothing to check: always
            assert.are.equal("Always", say("")[1].text)
        end
    )

    it("Info: every topic resolves, and so does every topic it leads to" .. vm, function()
        local OBJECT =
            { aura = "a", ability = "b", talent = "t", setting = "s", variable = "v", toggle = "x", window = "w" }
        local topics, seen, n = {}, {}, 0
        local function add(t)
            if not seen[t] then
                seen[t], topics[#topics + 1] = true, t
            end
        end
        for ns, row in pairs(Condition.NAMES) do
            local head = ns .. (row.object and "." .. OBJECT[row.object] or "")
            add("ns:" .. head)
            for f in pairs(row.fields or {}) do
                add("field:" .. head .. "." .. f)
            end
        end
        for f in pairs(Condition.RESOURCE) do
            add("field:energy." .. f)
        end
        for _, o in ipairs(Condition.OPERATORS) do
            add("op:" .. o.symbol)
        end
        for _, t in ipairs(Apl.TYPES) do
            add("type:" .. t.key)
        end
        for _, t in ipairs({ "kw:out", "kw:left", "kw:active_enemies", "ns:tab.all", "field:tab.all", "ns:energy.lo" }) do
            add(t)
        end
        while topics[n + 1] do
            n = n + 1
            local e = Docs.Info(topics[n], NAMES)
            assert.is_truthy(e, topics[n])
            text(e.title, topics[n])
            text(e.kind, topics[n])
            if not topics[n]:find("^obj:") then
                text(e.summary, topics[n]) -- an object's text is the client's own tooltip
            end
            for _, s in ipairs(e.see or {}) do
                add(s)
            end
            if e.example then -- a real condition: the contract reads it with no fault
                assert.are.same({}, (select(2, Condition.Parse(e.example))), topics[n])
            end
        end
        assert.is_true(n > 200, n)
        assert.are.same(
            { title = "Time Left", kind = "Property", type = "Seconds" },
            (function(e)
                return { title = e.title, kind = e.kind, type = e.type }
            end)(Docs.Info("field:buff.a.remains", NAMES))
        )
        local spell = Docs.Info("obj:cooldown.b.ready", NAMES)
        assert.are.equal(2, spell.spell)
        assert.are.equal(9, Docs.Info("obj:cooldown.m.ready", NAMES).item)
        assert.are.equal("Owned", Docs.Info("field:action.m.known", NAMES).title)
        assert.are.equal("Known", Docs.Info("field:action.b.known", NAMES).title)
        assert.is_nil(Docs.Info("kw:zzz", NAMES))
        assert.is_nil(Docs.Info("nothing"))
    end)

    it("every check of every shipped priority reads back with no name left as code, in six languages" .. vm, function()
        local n, raw = 0, 0
        for _, l in ipairs(LOCALES) do
            local A = load(l)
            for _, c in ipairs(G.classes()) do
                local names = world(c.class).names
                for _, t in ipairs(shipped(c)) do
                    for _, r in ipairs(say(t, names, A)) do
                        assert.is_nil(r.text:find("%%%d?%$?s") or r.text:find("|4", 1, true), l .. " " .. t)
                        if r.fallback then
                            local tree = A.Condition.Parse(r.expr)
                            local node = tree.root
                            while node.items do
                                node = node.items[1]
                            end
                            assert.is_truthy(node.raw, l .. " " .. c.class .. " " .. r.text)
                            raw = raw + 1
                        end
                        n = n + 1
                    end
                end
            end
        end
        assert.is_true(n > 6000, n)
        assert.is_true(raw < n / 100, raw)
    end)

    it(
        "every comparator's sentence has its comparator's words, and every yes / no pair says yes and no" .. vm,
        function()
            local SAYS = {
                [">"] = { "more than", "longer than" },
                [">="] = { "at least", "or more", "or longer" },
                ["<"] = { "less than", "shorter than" },
                ["<="] = { "at most", "or less", "or shorter" },
                ["="] = { "exactly", "is" },
                ["!="] = { "not" },
            }
            local NO = { "not", "cannot", "no", "none", "false", "closed", "still", "out of range", "may be" } -- whole words
            local function no(s)
                s = " " .. s:lower():gsub("%p", " ") .. " "
                for _, w in ipairs(NO) do
                    if s:find(" " .. w .. " ", 1, true) then
                        return true
                    end
                end
                return s:find(" is off $") ~= nil or s:find("on cooldown $") ~= nil
            end
            -- fields that ask for the "not" themselves
            local ASKS_NOT = { ["window down"] = true, ["target is_add"] = true, ["pet ^[%w_]+%.down$"] = true }
            ASKS_NOT["buff down"], ASKS_NOT["debuff down"], ASKS_NOT["dot down"] = true, true, true
            local n = 0
            local function check(d, what)
                for op, s in pairs(type(d.say) == "table" and d.say or {}) do
                    local words = SAYS[op]
                    if words then
                        local got = false
                        for other, list in pairs(SAYS) do
                            for _, w in ipairs(list) do
                                local has = (" " .. s .. " "):find(" " .. w .. " ", 1, true) ~= nil
                                got = got or other == op and has
                                if other ~= op and other ~= "=" and other ~= "!=" then
                                    assert.is_false(has, what .. " " .. op .. ": " .. s)
                                end
                            end
                        end
                        assert.is_true(got, what .. " " .. op .. ": " .. s)
                        n = n + 1
                    end
                end
                if d.say and d.say.yes then
                    assert.are.equal(ASKS_NOT[what] == true, no(d.say.yes), what .. ": " .. d.say.yes)
                    assert.are.equal(ASKS_NOT[what] ~= true, no(d.say.no), what .. ": " .. d.say.no)
                    n = n + 1
                end
                for _, list in ipairs({ "fields", "more" }) do
                    for f, w in pairs(d[list] or {}) do
                        check(w, what .. " " .. f)
                    end
                end
            end
            for ns, d in pairs(Docs.NS) do
                check(d, ns)
            end
            check(Docs.RESOURCE, "resource")
            check({ fields = Docs.STATE }, "core")
            for _, c in ipairs(G.classes()) do
                check({ fields = world(c.class).meta }, c.class)
            end
            assert.is_true(n > 300, n)
        end
    )

    it("no two different properties, operators or options share a label" .. vm, function()
        local function each(what, ...)
            local seen = {}
            for _, list in ipairs({ ... }) do
                for k, d in pairs(list) do
                    assert.is_true(seen[d.label] == nil or seen[d.label] == d, what .. " " .. k .. ": " .. d.label)
                    seen[d.label] = d
                end
            end
        end
        for ns, d in pairs(Docs.NS) do
            each(ns, d.fields or {}, d.more or {})
        end
        each("resource", Docs.RESOURCE.fields)
        each("op", Docs.OP)
        each("key", Docs.KEY)
        each("type", Docs.TYPE)
        for op, word in pairs({ ["<?"] = "larger", [">?"] = "smaller" }) do -- SimC's max and min
            assert.is_truthy(Docs.OP[op].label:lower():find(word), op)
            assert.is_truthy(Docs.OP[op].info:find(word), op)
        end
    end)

    it("every state name a class pack registers has its words, in six languages" .. vm, function()
        -- a class module's own (its handlers' verbs, a cast's rank): no words, and the editor must not offer them
        local EXEMPT = { cast_id = true, swap_form = true, swap_stance = true }
        local said = 0
        for _, c in ipairs(G.classes()) do
            local w = world(c.class)
            for _, kind in ipairs({ "stateExprs", "stateFuncs", "stateTables" }) do
                for key in pairs(w.class[kind]) do
                    local m = w.meta[key]
                    assert.are.equal(EXEMPT[key] == nil, m ~= nil, c.class .. " " .. kind .. " " .. key)
                    if m then
                        text(m.label, key)
                        assert.is_true(#m.label <= 40 and not m.label:gsub("{%l+:%d+}", ""):find("[:/%.]"), m.label)
                        text(type(m.doc) == "table" and m.doc.summary or m.doc, key)
                        text(m.category, key)
                        assert.is_true(kind == "stateFuncs" or kind == "stateTables" or m.type ~= nil, key)
                        assert.are.equal(kind == "stateTables", m.fields ~= nil, key)
                        said = said + 1
                    end
                end
            end
        end
        assert.is_true(said > 20, said)
        -- every text of them, sentences and fields too, is in the language files of the addon that registers it
        local NOT_TEXT = { type = true, example = true, see = true }
        local tables = {}
        local function lang(app, l)
            local id = app .. l
            tables[id] = tables[id] or locale(app, l)
            return tables[id]
        end
        -- the key `s` comes from: itself, or the one whose %s it was made with
        local function keyOf(s, app)
            local used = lang(app, "enUS")
            if used[s] then
                return s
            end
            for k in pairs(used) do
                if k:find("%s", 1, true) then
                    local p = k:gsub("%p", "%%%0"):gsub("%%%%s", ".+")
                    if s:find("^" .. p .. "$") then
                        return k
                    end
                end
            end
        end
        local n = 0
        local function walk(m, apps)
            for k, v in pairs(m) do
                if type(v) == "table" and not NOT_TEXT[k] then
                    walk(v, apps)
                elseif type(v) == "string" and not NOT_TEXT[k] then
                    local app, key
                    for _, a in ipairs(apps) do
                        key = keyOf(v, a)
                        if key then
                            app = a
                            break
                        end
                    end
                    assert.is_truthy(app, "no language file has: " .. v)
                    for i = 2, #LOCALES do
                        assert.is_truthy(lang(app, LOCALES[i])[key], app .. " " .. LOCALES[i] .. ": " .. key)
                    end
                    n = n + 1
                end
            end
        end
        for _, c in ipairs(G.classes()) do
            for _, m in pairs(world(c.class).meta) do
                walk(m, { c.dir:match("src/([%w_]+)/"), "Hekili_Shared", "Hekili" })
            end
        end
        assert.is_true(n > 200, n)
    end)
end

describe("the condition editor's words", function()
    body("")
    body(" #puc")
end)
