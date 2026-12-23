-- tests/Forever/apl_contract_spec.lua (L2409 lane C1, code design 2.3, 3.6, P5; matrix V10, V11, V53, V69, V70): the APL
-- contract (src/Hekili/Engine/Schema/Apl.lua). It is pure (loads alone, names nothing); its key rows cover every key
-- the compiler, the importer and make_pack know, and hold today's literal tables (newModifiers, the importer's name
-- map, its Sanitize keys and numbers, the options' toggles); ParseLine is the importer's syntax step (against the
-- frozen copy of today's parser, every variant line); the three value forms convert without loss; LineText and
-- Unparse read back as they were written, through ParseLine and through the real importer; no update reads the rows.
local G = require("Forever.helpers.apl_golden")
local frozenParser = require("Forever.helpers.apl_parser_t0")
local headless = require("Game.harness.headless")

local APL = "src/Hekili/Engine/Schema/Apl.lua"

-- the contract loaded alone: a sealed environment with only Lua's own libraries; every other global read or write is
-- recorded
local SAFE = {
    pairs = pairs,
    ipairs = ipairs,
    type = type,
    tostring = tostring,
    tonumber = tonumber,
    table = table,
    string = string,
    math = math,
}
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
    local f = assert(loadfile(APL))
    setfenv(f, env)
    local ns = {}
    f("Hekili", ns)
    return ns, touched
end
local ns = loadAlone()
local Apl = ns.Apl

-- today's literal tables the contract replaced (498df7082): Scripts.lua newModifiers, Options.lua toggleToNumber, the
-- importer's Sanitize keys and its tonumber keys
local NEW_MODIFIERS = {
    chain = "bool",
    early_chain_if = "bool",
    interrupt = "bool",
    interrupt_global = "bool",
    interrupt_if = "bool",
    interrupt_immediate = "bool",
    max_energy = "bool",
    moving = "bool",
    only_cwc = "bool",
    strict = "bool",
    target_if = "bool",
    use_off_gcd = "bool",
    use_while_casting = "bool",
    wait = "bool",
    cycle_targets = "raw",
    default = "raw",
    for_next = "raw",
    extra_amount = "raw",
    line_cd = "raw",
    max_cycle_targets = "raw",
    other_target = "raw",
    sec = "raw",
    value = "raw",
    value_else = "raw",
    strict_if = "raw",
    sync = "string",
    cycle_aura = "string",
    action_name = "string",
    buff_name = "string",
    list_name = "string",
    op = "string",
    var_name = "string",
    window_name = "string",
    label = "text",
    label_if = "bool",
    icon = "text",
    icon_if = "bool",
}
local TOGGLES = { "cycle_targets", "for_next", "max_energy", "only_cwc", "strict", "use_off_gcd", "use_while_casting" }
local SANITIZED = { "criteria", "icon_if", "label_if", "sec", "strict_if", "target_if", "value", "value_else", "wait" }
local NUMBERS = {
    "cycle_targets",
    "for_next",
    "interrupt_global",
    "max_energy",
    "other_target",
    "strict",
    "use_off_gcd",
    "use_while_casting",
}

local function column(name, want)
    local out = {}
    for k, row in pairs(Apl.KEYS) do
        if row[name] == want or (want == nil and row[name] ~= nil) then
            out[#out + 1] = k
        end
    end
    table.sort(out)
    return out
end

-- the keys by the entry types they apply to (research 7.1's "Applies to" column, and the keys with no field: `other`)
local APPLIES = {
    ["all"] = "caption criteria description enabled",
    -- not on a window's lines: the compiler refuses them there (Scripts.lua CheckWindows, E4)
    ["call_action_list cancel_action cancel_buff other pool_resource potion run_action_list use variable wait"] = "enable_moving "
        .. "icon icon_if label label_if line_cd moving",
    ["call_action_list run_action_list"] = "list_name strict strict_if",
    ["cancel_action"] = "action_name",
    ["cancel_buff"] = "buff_name",
    ["close_window open_window other"] = "window_name",
    ["other"] = "allow_skip duration effect_name hold_off_gcd max_duration max_refresh mode name refresh "
        .. "reset_on_target_change slot slots start_on_first step_timeout wait_on_ready",
    ["pool_resource"] = "extra_amount for_next wait",
    ["potion"] = "potion",
    ["use"] = "action cancel_if chain cycle_aura cycle_targets early_chain_if focus interrupt "
        .. "interrupt_global interrupt_if interrupt_immediate max_cycle_targets max_energy only_cwc "
        .. "other_target sync target_if use_off_gcd use_while_casting",
    ["variable"] = "default op pure value value_else var_name",
    ["wait"] = "sec",
}

-- an upvalue of `f` or of a function it closes over, by name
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

-- the frozen copy of today's parser on the syntax path only: every action known (no warning, no ignored action), no
-- Sanitize, no SpaceOut, the locale's keys as its words
local KNOWN = setmetatable({}, {
    __index = function(_, k)
        return { key = k }
    end,
})
local syntaxOnly = frozenParser({
    Registry = {
        Abilities = function()
            return KNOWN
        end,
        Auras = function()
            return KNOWN
        end,
    },
    Sanitize = function(_, v)
        return v
    end,
    SpaceOut = function(v)
        return v
    end,
    L = setmetatable({}, {
        __index = function(_, k)
            return k
        end,
    }),
    ignore_actions = {},
    wipe = function(t)
        for k in pairs(t) do
            t[k] = nil
        end
    end,
    orderedPairs = function(t)
        local keys = {}
        for k in pairs(t) do
            keys[#keys + 1] = k
        end
        table.sort(keys)
        local i = 0
        return function()
            i = i + 1
            return keys[i], keys[i] and t[keys[i]]
        end
    end,
})

-- every line body the importer reads (ParseActionList's own pattern) of every variant, and of every class's real lines
local function bodies()
    local out = {}
    local function add(text)
        for b in text:gmatch("action.-=/?([^\n]*)") do
            out[#out + 1] = b
        end
    end
    for _, g in ipairs(G.groups(1)) do
        for _, v in ipairs(g.variants) do
            add(v.text)
        end
    end
    for _, c in ipairs(G.classes()) do
        add(table.concat(G.classLines(c.class), "\n"))
    end
    return out
end
local BODIES = bodies()

local function sorted(t)
    local out = {}
    for k in pairs(t) do
        out[#out + 1] = k
    end
    table.sort(out)
    return out
end

-- every value an entry holds, with its key (sequence members included)
local function eachValue(e, fn)
    for k, v in pairs(e) do
        if k == "steps" then
            for _, m in ipairs(v) do
                eachValue(m, fn)
            end
        else
            fn(k, v)
        end
    end
end

local function pure(vm)
    describe("the APL contract" .. vm, function()
        it("is pure: it loads alone and touches nothing but its own table (V69)", function()
            local n, touched = loadAlone()
            assert.are.same({}, touched)
            assert.are.same({ "Apl" }, sorted(n))
            -- and names nothing by its source: no addon object, no other namespace field, no locale, no frame
            local src = assert(io.open(APL)):read("*a"):gsub("%-%-[^\n]*", "")
            for _, bad in ipairs({ "Hekili", "_G", "%f[%w_]L%[", "Facade", "CreateFrame", "state%.", "class%." }) do
                assert.is_nil(src:find(bad), APL .. " names " .. bad)
            end
            for name in src:gmatch("%f[%w_]ns%.([%w_]+)") do
                assert.are.equal("Apl", name)
            end
        end)

        it("is the table the addon loads (Hekili.toc, before Options.lua and Scripts.lua)", function()
            local toc = assert(io.open("src/Hekili/Hekili.toc")):read("*a")
            local at = toc:find("Engine\\Schema\\Apl.lua", 1, true)
            assert.is_truthy(at)
            assert.is_true(at < toc:find("Options\\Options.lua", 1, true))
            assert.is_true(at < toc:find("Engine\\Sim\\Scripts.lua", 1, true))
        end)

        it("has a key row for every key the compiler, the importer and make_pack know (R-KEYS rows, V10)", function()
            local missing = {}
            local function need(k, from)
                if not Apl.KEYS[k] then
                    missing[#missing + 1] = k .. " (" .. from .. ")"
                end
            end
            for k in pairs(NEW_MODIFIERS) do
                need(k, "newModifiers")
            end
            -- the importer: every result.<key> and key == '<key>' in the frozen copy, and its name map's keys
            local src = assert(io.open("tests/Forever/helpers/apl_parser_t0.lua")):read("*a")
            for k in src:gmatch("result%.([%a_]+)") do
                if k ~= "steps" then
                    need(k, "importer")
                end
            end
            for k in src:gmatch("key == '([%a_]+)'") do
                if k ~= "if" and k ~= "condition" then
                    need(k, "importer")
                end
            end
            -- make_pack's OPTIONS (the keys its entries hold) and every T0 variant key
            local mp = assert(loadfile("tools/make_pack.lua"))("lib")
            local OPTIONS = assert(upvalue(mp.parse, "OPTIONS", 2), "make_pack has no OPTIONS")
            for word, k in pairs(OPTIONS) do
                need(k, "make_pack " .. word)
            end
            for _, k in ipairs(G.KEYS) do
                if k ~= "if" and k ~= "condition" and k ~= "zz_unknown" then
                    need(k, "T0 keys")
                end
            end
            table.sort(missing)
            assert.are.same({}, missing)
            -- the words read as another key
            assert.are.same({ "criteria", "x" }, { Apl.ReadOption("if=x") })
            assert.are.same({ "criteria", "x" }, { Apl.ReadOption("condition=x") })
            assert.are.same({ "zz_unknown", "x" }, { Apl.ReadOption("zz_unknown=x") })
        end)

        it(
            "holds today's tables: compile = newModifiers, the toggles, the Sanitize keys, the numbers, the name map",
            function()
                local compile = {}
                for k, row in pairs(Apl.KEYS) do
                    compile[k] = row.compile
                end
                assert.are.same(NEW_MODIFIERS, compile)
                assert.are.same(TOGGLES, column("flag", true))
                assert.are.same(SANITIZED, column("form", "condition"))
                assert.are.same(NUMBERS, column("store", "number"))
                local nameMap =
                    assert(upvalue(syntaxOnly.ParseActionList, "nameMap", 2), "the frozen parser has no nameMap")
                assert.are.same(nameMap, Apl.NAMES)
                assert.are.same(upvalue(syntaxOnly.ParseActionList, "SEQ_ACTION", 2), Apl.SEQUENCE)
            end
        )

        it("keeps its rows whole: parents exist and share their types, name keys are rows, types are known", function()
            local applies = {}
            for _, k in ipairs(sorted(Apl.KEYS)) do
                local t = Apl.KEYS[k].types
                t = type(t) == "table" and table.concat(sorted(t), " ") or t
                applies[t] = (applies[t] and applies[t] .. " " or "") .. k
            end
            assert.are.same(APPLIES, applies)
            local typeKeys = {}
            for _, t in ipairs(Apl.TYPES) do
                typeKeys[t.key] = true
                if t.name then
                    assert.is_truthy(Apl.KEYS[t.name], t.key .. " names " .. t.name)
                end
            end
            assert.are.equal(12, #Apl.TYPES)
            assert.is_true(Apl.TYPES[#Apl.TYPES].readOnly)
            for _, k in pairs(Apl.NAMES) do
                assert.is_truthy(Apl.KEYS[k], k)
            end
            for k, row in pairs(Apl.KEYS) do
                assert.is_truthy(row.types == "all" or type(row.types) == "table", k .. " has no types")
                if type(row.types) == "table" then
                    for t in pairs(row.types) do
                        assert.is_true(typeKeys[t], k .. ": unknown type " .. t)
                    end
                end
                if row.parent then
                    local p = assert(Apl.KEYS[row.parent], k .. ": no parent row " .. row.parent)
                    if p.types ~= "all" then
                        assert.are_not.equal("all", row.types, k)
                        for t in pairs(row.types) do
                            assert.is_true(p.types[t], k .. " applies to " .. t .. ", its parent does not")
                        end
                    end
                end
            end
            -- R-HIDDEN-KEYS (V11): Pool Resource's wait has no field and stays in the text
            assert.is_true(Apl.KEYS.wait.hidden)
            local e = Apl.ParseLine("pool_resource,wait=0.5,for_next=1")
            assert.are.equal("pool_resource,for_next=1,wait=0.5", Apl.LineText(e))
            -- Target Condition stands before the other target swaps in the line
            e = Apl.ParseLine("x,cycle_targets=1,target_if=b,use_off_gcd=1,if=a")
            assert.are.equal("x,use_off_gcd=1,target_if=b,cycle_targets=1,if=a", Apl.LineText(e))
        end)

        it("Target Condition stays one on an ability's line, alone too, with min: and max: (TIF-E 6)", function()
            for line, text in pairs({
                ["x,target_if=b,if=a"] = "x,target_if=b,if=a",
                ["x,if=a,target_if=b"] = "x,target_if=b,if=a", -- LineText writes if= last
                ["x,target_if=b"] = "x,target_if=b",
                ["use_item,target_if=b"] = "use_item,target_if=b",
                ["x,target_if=first: b,if=a"] = "x,target_if=b,if=a", -- the same without the word
                ["x,target_if=first:b"] = "x,target_if=b",
                ["x,target_if=min:b"] = "x,target_if=min:b",
                ["x,target_if=max:min:b,if=a"] = "x,target_if=max:min:b,if=a",
                -- no ability, so no enemy to pick: it is the condition it was
                ["call_action_list,name=y,target_if=b>1"] = "call_action_list,name=y,if=b>1",
                ["variable,name=y,target_if=first:b"] = "variable,name=y,if=b",
                ["variable,name=y,target_if=b,if=a"] = "variable,name=y,target_if=b,if=a",
                ["variable,name=y,target_if=max:b"] = "variable,name=y,if=b",
            }) do
                local e = Apl.ParseLine(line)
                assert.are.equal(text, Apl.LineText(e))
                assert.are.equal(text, Apl.LineText((Apl.ParseLine(text)))) -- and twice is once
            end
            -- no Conditions: the empty text says so where Import would make them of it
            assert.are.equal(
                "wait,target_if=b,sec=1,if=",
                Apl.LineText({ action = "wait", sec = "1", target_if = "b" })
            )
        end)

        it(
            "ParseLine is the importer's syntax step: the frozen parser on every variant and real line agrees (V53)",
            function()
                local fixed = {} -- where the frozen parser's reading was at fault (lane IMPORT-FIX)
                local differ, n = {}, 0
                for _, b in ipairs(BODIES) do
                    local head = b:match("^%s*([%w_]*)")
                    -- the importer's SimC rewrites stay its own: jab, fists_of_fury, use_item(s), wait_for_cooldown
                    if
                        head ~= "jab"
                        and head ~= "fists_of_fury"
                        and head ~= "use_item"
                        and head ~= "use_items"
                        and head ~= "wait_for_cooldown"
                    then
                        local fo, fw = syntaxOnly.ParseActionList("actions+=/" .. b .. "\n", true)
                        local want = fo and fo[1]
                        local got, notes = Apl.ParseLine(b)
                        if want then
                            G.importFixes(want, b, fixed, Apl)
                            -- a variable's default op, a sequence member that is no ability: the importer's, not syntax
                            if got.action == "variable" and got.op == nil and want.op == "set" then
                                want.op = nil
                            end
                            if Apl.SEQUENCE[got.action] and got.enabled == nil and want.enabled == false then
                                want.enabled = nil
                            end
                        end
                        local codes = {}
                        for _, w in ipairs(fw or {}) do
                            codes[#codes + 1] = w:find("Unclosed", 1, true) and "unclosed"
                                or w:find("is not a tier", 1, true) and "focus"
                                or nil
                        end
                        local gotCodes = {}
                        for _, note in ipairs(notes) do
                            gotCodes[#gotCodes + 1] = note.code
                        end
                        n = n + 1
                        local a = table.concat(G.serialize("e", got), "\n") .. table.concat(gotCodes, ",")
                        local w = table.concat(G.serialize("e", want), "\n") .. table.concat(codes, ",")
                        if a ~= w and #differ < 5 then
                            differ[#differ + 1] = G.quote(b) .. "\n  ParseLine: " .. a .. "\n  frozen:    " .. w
                        end
                    end
                end
                assert.is_true(n > 3000, n)
                assert.are.same({}, differ)
                assert.are.same(
                    { moving = 9, percent = 20, action = 6, only_cwc = 2, pipes = 5, target_if = 140 },
                    fixed
                )
            end
        )

        it("converts every stored value to text and back unchanged: ToStored(key, ToText(key, v)) == v (P5)", function()
            local bad, n = {}, 0
            local function check(k, v)
                n = n + 1
                if Apl.ToStored(k, Apl.ToText(k, v)) ~= v and #bad < 5 then
                    bad[#bad + 1] = k .. " = " .. G.quote(tostring(v))
                end
            end
            -- every value the shipped priorities hold (make_pack's lists, as the class files store them)
            for _, c in ipairs(G.classes()) do
                for _, p in ipairs(assert(loadfile("tools/make_pack.lua"))("lists", c.class:lower())) do
                    for _, entries in pairs(p.lists) do
                        for _, e in ipairs(entries) do
                            eachValue(e, check)
                        end
                    end
                end
            end
            -- every value the importer's syntax step gives any variant or real line
            for _, b in ipairs(BODIES) do
                eachValue((Apl.ParseLine(b)), check)
            end
            assert.is_true(n > 10000, n)
            assert.are.same({}, bad)
            -- the edges: a | at the end, a texture escape, a caption (single | stored)
            for n = 2, 12 do -- a run of | of any length
                check("label", ("|"):rep(n))
                check("label", "a" .. ("|"):rep(n) .. "b")
            end
            assert.are.same({}, bad)
            assert.are.equal("a||", Apl.ToStored("label", "a|"))
            assert.are.equal("|T136006:0|t", Apl.ToText("icon", "||T136006:0||t"))
            assert.are.equal("|cffff0000x|r", Apl.ToStored("caption", "|cffff0000x|r"))
            assert.are.equal(2.5, Apl.ToText("value", 2.5))
        end)

        it(
            "LineText reads back as it was written: ParseLine(LineText(e)) == e for every variant and real line",
            function()
                local differ, n = {}, 0
                for _, b in ipairs(BODIES) do
                    local e, notes = Apl.ParseLine(b)
                    -- named exception: an unclosed `(` splits at every comma, so its text is not one LineText writes
                    if #notes == 0 then
                        n = n + 1
                        local t = Apl.LineText(e)
                        local again = Apl.ParseLine(t)
                        local a, w =
                            table.concat(G.serialize("e", again), "\n"), table.concat(G.serialize("e", e), "\n")
                        if a ~= w and #differ < 5 then
                            differ[#differ + 1] = G.quote(b)
                                .. "\n  wrote "
                                .. G.quote(t)
                                .. "\n  read:  "
                                .. a
                                .. "\n  was:   "
                                .. w
                        end
                    end
                end
                assert.is_true(n > 3000, n)
                assert.are.same({}, differ)
                -- the order: name=, then make_pack's keys, then the others by name, unknown keys after them, if= last
                local e = Apl.ParseLine("call_action_list,zz=1,line_cd=2,if=a|b,focus=1,name=x,use_off_gcd=1")
                assert.are.equal("call_action_list,name=x,use_off_gcd=1,focus=1,line_cd=2,zz=1,if=a|b", Apl.LineText(e))
                assert.are.equal(
                    "actions=a\nactions+=/b\nactions.aoe=c\nactions.z=d\n",
                    Apl.Unparse({
                        z = { { action = "d" } },
                        default = { { action = "a" }, { action = "b" } },
                        aoe = { { action = "c" } },
                    })
                )
                assert.are.equal("actions.z=d\n", Apl.Unparse({ z = { { action = "d" } }, aoe = {} }, { "z" }))
            end
        )
    end)
end

local function body(vm)
    describe("the APL contract in a booted addon" .. vm, function()
        local H, Hk

        setup(function()
            H = G.boot(G.SYNTH_CLASS)
            Hk = H.Hekili
        end)

        -- one priority through the real importer, its text written back by Unparse, imported again: the same lists
        local function reimport(text)
            local lists = assert(select(2, assert(pcall(Hk.ImportSimcAPL, Hk, nil, nil, text))))
            local again = assert(select(2, assert(pcall(Hk.ImportSimcAPL, Hk, nil, nil, H.ns.Apl.Unparse(lists)))))
            return table.concat(G.serialize("l", again), "\n"), table.concat(G.serialize("l", lists), "\n")
        end

        it("caption, description, label, icon and enabled=0 survive LineText and a second Import (P5)" .. vm, function()
            local VALUES = {
                "plain",
                "a;b",
                "a|b",
                "a||b",
                "|T136006:0|t",
                "|cffff0000red|r",
                "x(y,z)",
                "it's",
                "",
                "end|",
            }
            local differ, n = {}, 0
            for _, key in ipairs({ "caption", "description", "label", "icon" }) do
                for _, v in ipairs(VALUES) do
                    for _, extra in ipairs({ "", ",enabled=0", ",use_off_gcd=1,enabled=0" }) do
                        local text = "actions+=/heroic_strike,"
                            .. key
                            .. "="
                            .. v
                            .. extra
                            .. ",if=rage>=30&!(buff.battle_stance.up|rage<5)\n"
                        local a, w = reimport(text)
                        n = n + 1
                        if a ~= w and #differ < 5 then
                            differ[#differ + 1] = G.quote(text) .. "\n  again: " .. a .. "\n  first: " .. w
                        end
                    end
                end
            end
            assert.are.equal(120, n)
            assert.are.same({}, differ)
            -- a stored caption with real commas (the Options field) writes them as `;`, read back as commas
            local e = { action = "heroic_strike", caption = "a,b", description = "c,d||e", enabled = false }
            assert.are.equal("heroic_strike,enabled=0,caption=a;b,description=c;d|e", H.ns.Apl.LineText(e))
            local back = H.ns.Apl.ParseLine(H.ns.Apl.LineText(e))
            assert.are.same({ action = "heroic_strike", caption = "a,b", description = "c,d||e", enabled = "0" }, back)
        end)

        it("a line break in a value is one space in the line text, and nothing after it is lost (I1)" .. vm, function()
            -- the condition and value fields are multi-line (Options.lua); a line of text ends at a line break
            local Contract = H.ns.Apl
            for _, br in ipairs({ "\n", "\r\n" }) do
                local e = {
                    action = "heroic_strike",
                    criteria = "rage>30" .. br .. "&buff.battle_stance.up" .. br .. "&rage<90",
                    label = "a" .. br .. "b",
                }
                local text = Contract.Unparse({ default = { e, { action = "bloodrage" } } })
                assert.are.equal(
                    "actions=heroic_strike,label=a b,if=rage>30 &buff.battle_stance.up &rage<90\nactions+=/bloodrage\n",
                    text
                )
                local ok, lists, warnings = pcall(Hk.ImportSimcAPL, Hk, nil, nil, text)
                assert(ok, lists)
                assert.is_nil(tostring(warnings):find("Line %d"), warnings) -- no line of it is complained of
                assert.are.equal("rage > 30 & buff.battle_stance.up & rage < 90", lists.default[1].criteria)
                assert.are.equal("a b", lists.default[1].label)
                assert.are.equal("bloodrage", lists.default[2].action)
            end
            -- a line made with "+" holds a number key (its { {} }): no option, never written
            assert.are.equal(
                "bloodrage,line_cd=2,if=x",
                Contract.LineText({ {}, "y", action = "bloodrage", line_cd = 2, criteria = "x" })
            )
        end)

        it("Apl.KEYS is not read during an update (V70)" .. vm, function()
            H.ctl.inRange.target, H.ctl.level.target = true, 60
            H.Fire("PLAYER_TARGET_CHANGED")
            H.Fire("PLAYER_REGEN_DISABLED")
            Hk.Engine.Subscribe("Primary", function() end)
            assert(headless.cycle(H, H.ctl.now + 0.2))
            local K, shadow, reads = H.ns.Apl.KEYS, {}, 0
            for k, v in pairs(K) do
                shadow[k] = v
            end
            for k in pairs(shadow) do
                K[k] = nil
            end
            setmetatable(K, {
                __index = function(_, k)
                    reads = reads + 1
                    return shadow[k]
                end,
            })
            local _ = K.criteria -- the trap counts
            assert.are.equal(1, reads)
            reads = 0
            local ok, err = true, nil
            for c = 2, 4 do
                if ok then
                    ok, err = headless.cycle(H, H.ctl.now + 0.2 * c)
                end
            end
            local rec = Hk.Engine.Output.Primary.recs[1]
            setmetatable(K, nil)
            for k, v in pairs(shadow) do
                K[k] = v
            end
            H.Fire("PLAYER_REGEN_ENABLED")
            assert(ok, err)
            assert.is_truthy(rec and rec.actionName, "the update recommended nothing")
            assert.are.equal(0, reads)
            -- by source: the engine names the contract five times, in Scripts.lua: the file-level build of newModifiers,
            -- the condition tree's reading of `<?` and `>?`, and an entry's condition with its Target Condition, as a text
            -- is compiled (three lines)
            local hits = {}
            for _, f in ipairs({ "Core", "State", "Targets", "Scripts", "Utils", "Events" }) do
                local path = "src/Hekili/Engine/Sim/" .. f .. ".lua"
                local n = 0
                for line in assert(io.open(path)):lines() do
                    n = n + 1
                    if not line:match("^%s*%-%-") and (line:find("ns%.Apl%f[^%w_]") or line:find("%f[%w_]Apl%.")) then
                        hits[#hits + 1] = path .. ":" .. n .. ": " .. line
                    end
                end
            end
            assert.are.equal(5, #hits, table.concat(hits, "\n"))
            assert.is_truthy(
                hits[1]:match("Scripts%.lua:%d+: .*ns%.Apl%.Condition%.WriteCalls%( str, write %)"),
                hits[1]
            )
            assert.is_truthy(hits[2]:match("Scripts%.lua:%d+: for key, row in pairs%( ns%.Apl%.KEYS %) do$"), hits[2])
        end)
    end)
end

-- once per VM: make test's LuaJIT pass runs the first, its PUC pass (`--tags=puc`) the second
pure(" #puc")
pure("")
body(" #puc")
body("")
