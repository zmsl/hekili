-- tests/Forever/apl_fields_spec.lua (L2433, code design 2.3, 3.4, 3.6, research 7.1): the contract's columns the editors
-- draw a field from (section, control, pick, choices, when, restrict), the functions over them (TypeOf, FieldsFor,
-- RestrictFor), and Normalize's flags. The table below is research 7.1's, with Revision 11's Display (its six fields on
-- every Entry Type but the two window lines, which take a Caption and a Description alone); a row the contract gains without a field, or a changed one, fails here.
local ns = {}
assert(loadfile("src/Hekili/Engine/Schema/Apl.lua"))("Hekili", ns)
local Apl = ns.Apl

-- key = { section, control, pick, when }
local FIELDS = {
    enabled = { "action", "toggle" },
    action = { "action", "select", "ability" },
    list_name = { "action", "select", "list" },
    strict = { "action", "toggle" },
    strict_if = { "action", "cond" },
    var_name = { "action", "input" },
    op = { "action", "choice" },
    value = { "action", "expr" },
    value_else = { "action", "expr" },
    default = { "action", "expr" },
    for_next = { "action", "toggle" },
    extra_amount = { "action", "expr" },
    sec = { "action", "expr" },
    potion = { "action", "select", "potion" },
    buff_name = { "action", "select", "aura" },
    action_name = { "action", "select", "ability" },
    window_name = { "action", "select", "window" },
    criteria = { "conditions", "cond" },
    cycle_targets = { "modifiers", "toggle" },
    max_cycle_targets = { "modifiers", "expr" },
    target_if = { "modifiers", "cond" },
    other_target = { "modifiers", "toggle" },
    cycle_aura = { "modifiers", "select", "aura" },
    enable_moving = { "modifiers", "toggle" },
    moving = { "modifiers", "choice" },
    use_off_gcd = { "modifiers", "toggle" },
    use_while_casting = { "modifiers", "toggle" },
    only_cwc = { "modifiers", "toggle" },
    chain = { "modifiers", "toggle" },
    early_chain_if = { "modifiers", "cond" },
    interrupt = { "modifiers", "toggle" },
    interrupt_if = { "modifiers", "cond" },
    interrupt_immediate = { "modifiers", "toggle" },
    interrupt_global = { "modifiers", "toggle" },
    line_cd = { "modifiers", "expr" },
    sync = { "modifiers", "select", "ability" },
    max_energy = { "modifiers", "toggle", nil, "excess_cap" },
    focus = { "modifiers", "slider" },
    caption = { "display", "input" },
    description = { "display", "input" },
    label = { "display", "input" },
    label_if = { "display", "cond" },
    icon = { "display", "icon" },
    icon_if = { "display", "cond" },
}
-- the Action section of each type but Other, besides `enabled`
local OWN = {
    use = "action",
    call_action_list = "list_name strict strict_if",
    run_action_list = "list_name strict strict_if",
    variable = "default op value value_else var_name",
    pool_resource = "extra_amount for_next", -- no `wait`: R-HIDDEN-KEYS
    wait = "sec",
    potion = "potion",
    cancel_buff = "buff_name",
    cancel_action = "action_name",
    open_window = "window_name",
    close_window = "window_name",
}
local USE_MODIFIERS = "chain cycle_aura cycle_targets early_chain_if focus interrupt interrupt_global interrupt_if "
    .. "interrupt_immediate max_cycle_targets max_energy only_cwc other_target sync target_if use_off_gcd "
    .. "use_while_casting"

local function words(s)
    local out = {}
    for w in s:gmatch("[%w_]+") do
        out[#out + 1] = w
    end
    table.sort(out)
    return out
end

local function body(vm)
    it("has research 7.1's field for every key, and no field for any other key" .. vm, function()
        local got = {}
        for k, row in pairs(Apl.KEYS) do
            if row.section or row.control or row.pick or row.when or row.choices or row.restrict then
                got[k] = { row.section, row.control, row.pick, row.when }
            end
        end
        assert.are.same(FIELDS, got)
        assert.are.same({
            "set",
            "setif",
            "reset",
            "add",
            "sub",
            "mul",
            "div",
            "mod",
            "pow",
            "min",
            "max",
            "floor",
            "ceil",
        }, Apl.KEYS.op.choices)
        assert.are.same({ 1, 0 }, Apl.KEYS.moving.choices)
        -- an expr field is restricted, and the one cond field that is, criteria, only on a window: that takes no if=
        for k, row in pairs(Apl.KEYS) do
            assert.are.equal(row.control == "expr" or k == "criteria", row.restrict ~= nil, k)
        end
        for _, t in ipairs(Apl.TYPES) do
            local r = Apl.RestrictFor("criteria", { action = t.key == "use" and "slam" or t.key })
            assert.is_nil(r, t.key)
        end
        for _, action in ipairs({ "sequence", "strict_sequence", "restart_sequence" }) do
            assert.is_nil(Apl.RestrictFor("criteria", { action = action }), action)
        end
        assert.is_table(Apl.RestrictFor("criteria", { action = "window", window_name = "w" }))
    end)

    it("FieldsFor: each type's rows, by section then key, the hidden and the fieldless left out" .. vm, function()
        for t, own in pairs(OWN) do
            local want, section = {}, { action = 1, conditions = 2, modifiers = 3, display = 4 }
            local windows = t == "open_window" or t == "close_window"
            local parts = { own .. " enabled", "criteria" }
            parts[3] = windows and "" or "enable_moving line_cd moving" .. (t == "use" and " " .. USE_MODIFIERS or "")
            parts[4] = "caption description" .. (windows and "" or " icon icon_if label label_if")
            for _, p in ipairs(parts) do
                for _, k in ipairs(words(p)) do
                    want[#want + 1] = k
                end
            end
            local got = Apl.FieldsFor(t)
            assert.are.same(want, got, t)
            for i = 2, #got do
                assert.is_true(section[Apl.KEYS[got[i - 1]].section] <= section[Apl.KEYS[got[i]].section])
            end
        end
        -- Other is read-only but for Enabled (code design P4); an unknown type is Other
        assert.are.same({ "criteria", "enabled" }, Apl.FieldsFor("other"))
        assert.are.same({ "criteria", "enabled" }, Apl.FieldsFor("nothing"))
        -- a fresh list each time: the caller may sort it by its labels
        local a = Apl.FieldsFor("wait")
        a[1] = "x"
        assert.are_not.equal("x", Apl.FieldsFor("wait")[1])
    end)

    it("TypeOf: the action word's type, Use Ability for any other, Other for the lines no type edits" .. vm, function()
        for _, t in ipairs(Apl.TYPES) do
            if t.key ~= "use" and t.key ~= "other" then
                assert.are.equal(t.key, Apl.TypeOf({ action = t.key }))
            end
        end
        assert.are.equal("use", Apl.TypeOf({ action = "some_ability" }))
        assert.are.equal("use", Apl.TypeOf({ {} })) -- the "+" button's new line: a number key and no action
        assert.are.equal("use", Apl.TypeOf({ enabled = false, name = "x" })) -- a use_item the importer could not place
        for _, a in ipairs({ "window", "sequence", "strict_sequence", "restart_sequence" }) do
            assert.are.equal("other", Apl.TypeOf({ action = a }))
        end
        -- words that name a row but are actions like any other
        assert.are.equal("use", Apl.TypeOf({ action = "use" }))
        assert.are.equal("other", Apl.TypeOf({ action = "other" }))
    end)

    it("Declares: a variable's or a window's name, of the entries that make one" .. vm, function()
        assert.are.same({ "variable", "v" }, { Apl.Declares({ action = "variable", var_name = "v" }) })
        for _, a in ipairs({ "window", "sequence", "strict_sequence" }) do
            assert.are.same({ "window", "w" }, { Apl.Declares({ action = a, window_name = "w" }) })
        end
        for _, e in ipairs({
            {},
            { action = "slam", window_name = "w", var_name = "v" },
            { action = "restart_sequence", window_name = "w" },
            { action = "open_window", window_name = "w" },
            { action = "call_action_list", list_name = "l" },
            { action = "sequence" },
            { action = "variable", var_name = "" },
        }) do
            assert.are.same({}, { Apl.Declares(e) })
        end
    end)

    it("RestrictFor: 7.1's restrictions, Set Variable's by its Operation, nil for a yes/no condition" .. vm, function()
        local e = { action = "variable" }
        assert.are.same(
            { resultType = "integer", min = 1, unit = "targets" },
            Apl.RestrictFor("max_cycle_targets", { {} })
        )
        assert.are.same({ resultType = "number", min = 0, unit = "seconds" }, Apl.RestrictFor("line_cd", e))
        assert.are.same({ resultType = "number", min = 0, minOpen = true, unit = "seconds" }, Apl.RestrictFor("sec", e))
        assert.are.same(
            { resultType = "number", min = 0, unit = "resource amount" },
            Apl.RestrictFor("extra_amount", e)
        )
        for _, k in ipairs({ "criteria", "strict_if", "target_if", "early_chain_if", "interrupt_if", "label_if" }) do
            assert.is_nil(Apl.RestrictFor(k, e), k)
        end
        assert.is_nil(Apl.RestrictFor("zz_unknown", e))
        local function types(op)
            e.op = op
            return Apl.RestrictFor("value", e).resultType
                .. " "
                .. Apl.RestrictFor("value_else", e).resultType
                .. " "
                .. Apl.RestrictFor("default", e).resultType
        end
        for _, op in ipairs({ "set", "setif", "reset" }) do
            assert.are.equal("value value value", types(op), op)
        end
        assert.are.equal("value value value", types(nil)) -- no op= is set (State.lua)
        for _, op in ipairs({ "add", "sub", "mul", "div", "mod", "pow", "min", "max" }) do
            assert.are.equal("number number number", types(op), op)
        end
        -- they read no Value (State.lua), so a leftover one is never an error; the number they round may be the default
        for _, op in ipairs({ "floor", "ceil" }) do
            assert.are.equal("value value number", types(op), op)
        end
    end)

    -- Off is what today's setter stores (Options.lua SetActionOption: toggleToNumber, review_options): 0 for these three,
    -- nothing for the rest. A 0 is yes to the engine where it reads the value as Lua does (State.lua: only_cwc).
    local OFF_IS_0 = { cycle_targets = true, for_next = true, max_energy = true }
    it("Normalize stores a toggle's true / false as today's setter does" .. vm, function()
        local n = 0
        for k, row in pairs(Apl.KEYS) do
            if row.control == "toggle" and k ~= "enabled" and k ~= "enable_moving" then
                n = n + 1
                local e = { action = "x", [k] = true }
                Apl.Normalize(e)
                assert.are.same({ action = "x", [k] = 1 }, e)
                Apl.Normalize(e) -- twice is once
                assert.are.same({ action = "x", [k] = 1 }, e)
                e[k] = false
                Apl.Normalize(e)
                assert.are.same({ action = "x", [k] = OFF_IS_0[k] and 0 or nil }, e)
            end
        end
        assert.are.equal(12, n)
        -- these two are stored as true / false (they are no toggleToNumber key); Check Movement off keeps its Movement
        for _, on in ipairs({ true, false }) do
            local m = { action = "x", enabled = on, enable_moving = on, moving = 1 }
            Apl.Normalize(m)
            assert.are.same({ action = "x", enabled = on, enable_moving = on, moving = 1 }, m)
        end
        -- and the "+" button's line goes through
        local plus = { {} }
        Apl.Normalize(plus)
        assert.are.same({ {} }, plus)
    end)

    it(
        "every toggle, on and off, through Normalize, LoadScripts and GetModifiers: on reads on, off reads off" .. vm,
        function()
            local H = require("Forever.helpers.apl_golden").boot("ROGUE")
            local S, st, list = H.Hekili.Scripts, H.Hekili.State, H.Hekili.DB.profile.packs[H.PACK].lists.default
            local function scripts()
                local n = 0
                for _ in pairs(S.DB) do
                    n = n + 1
                end
                return n
            end
            -- the engine's own ways to read them: `== 1`, or as Lua or safebool does
            local IS_1 = { cycle_targets = true, for_next = true, other_target = true }
            local before, kept = scripts(), list[1]
            assert.is_true(before > 50, before)
            for k, row in pairs(Apl.KEYS) do
                for _, on in ipairs(row.control == "toggle" and { true, false } or {}) do
                    local e = { action = kept.action, enabled = true, criteria = kept.criteria }
                    e[k] = on
                    if k == "enable_moving" then
                        e.moving = 1
                    end
                    Apl.Normalize(e)
                    list[1] = e
                    local ok, err = pcall(H.Hekili.LoadScripts, H.Hekili)
                    assert.is_true(ok, k .. " " .. tostring(on) .. " " .. tostring(err))
                    assert.are.equal(before, scripts(), k)
                    if row.compile then
                        local got = S:GetModifiers(H.PACK .. ":default:1")[k]
                        local reads = got
                        if IS_1[k] then
                            reads = got == 1
                        elseif k == "max_energy" or k == "interrupt_global" or k:find("^use_") then
                            reads = st.safebool(got)
                        end
                        assert.are.equal(on, reads and true or false, k .. "=" .. tostring(got))
                    end
                end
            end
            list[1] = kept
        end
    )
end

describe("the APL contract's fields", function()
    body("")
end)
describe("the APL contract's fields", function()
    body(" #puc")
end)
