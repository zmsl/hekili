-- tests/Forever/apl_edit_entry_real_spec.lua (L2409 lane E2M, code design 2.6, 8; matrix V11, V18, V19, V20, V24, V48, V61): Edit
-- Entry's model (src/Hekili/UI/Kit/AplEditor/EntryModel.lua) over the real contract.
--   * each edit, on names made here: what the entry then holds, what its line says, what the form shows;
--   * every entry of every shipped priority, as the game opens it (Options/AplInput.lua): accepted unedited it is the same entry
--     and the same line;
--   * seeded random edits: the line reads back (Apl.ParseLine) as the entry the model hands out, and `changed` names each
--     option that differs, no other; the game's importer reads it twice as the same.
-- APL_VARIANTS_SCALE multiplies the seeded count for the runner tier. Both VMs (#puc), the shipped entries on LuaJIT alone.
local G = require("Forever.helpers.apl_golden")

local SCALE = tonumber(os.getenv("APL_VARIANTS_SCALE") or "") or 1
local ROUNDS = 400 * SCALE

-- the contract, the editors and the kit's row builder alone, the words as `word( english )`
local function load(word)
    local words = setmetatable({}, {
        __index = function(_, k)
            return word and word(k) or k
        end,
    })
    local ns = { L = words }
    for _, f in ipairs({
        "Engine/Schema/Apl.lua",
        "Engine/Schema/AplCondition.lua",
        "Engine/Schema/AplDocs.lua",
        "UI/Kit/AplEditor/Common.lua",
        "UI/Kit/AplEditor/ConditionModel.lua",
        "UI/Kit/AplEditor/EntryModel.lua",
        "UI/Kit/Search.lua",
    }) do
        assert(loadfile("src/Hekili/" .. f))("Hekili", ns)
    end
    return ns.Apl, ns.AplEditor, ns.UIKit
end
local Apl, E, K = load()

local ITEMS = {
    aura = { { key = "a" }, { key = "b" } },
    ability = { { key = "slam" }, { key = "cleave" }, { key = "bite", flags = { excess_cap = true } } },
    list = { { key = "default" }, { key = "aoe" } },
    window = { { key = "w" } },
    potion = { { key = "default" }, { key = "speed" } },
    resource = { { key = "rage" } },
}
local NAMES = {
    get = function(kind, key)
        for _, item in ipairs(ITEMS[kind] or {}) do
            if item.key == key then
                return item
            end
        end
    end,
    groups = function(kind)
        return ITEMS[kind] and { { items = ITEMS[kind] } } or {}
    end,
}
local STRINGS = setmetatable({}, {
    __index = function(_, k)
        return k
    end,
})
local function noop() end

local function open(entry, more, editors)
    local input = {
        title = "T",
        entry = entry,
        contract = Apl,
        names = NAMES,
        strings = STRINGS,
        pack = {},
        onAccept = noop,
        onCancel = noop,
    }
    for k, v in pairs(more or {}) do
        input[k] = v
    end
    return (editors or E).EntryModel.New(input)
end

local function copy(t)
    local out = {}
    for k, v in pairs(t) do
        out[k] = type(v) == "table" and copy(v) or v
    end
    return out
end
-- an entry between the saved form and the editors' (the adapter's part, code design 3.2)
local function convert(e, how)
    local out = {}
    for k, v in pairs(e) do
        if k == "steps" then
            out.steps = {}
            for i, member in ipairs(v) do
                out.steps[i] = convert(member, how)
            end
        else
            out[k] = how(k, v)
        end
    end
    return out
end
local function keys(list)
    local out = {}
    for _, f in ipairs(list) do
        out[#out + 1] = f.key
    end
    return table.concat(out, " ")
end
-- groups as "Category: key key(child) / ..."
local function shown(groups)
    local out = {}
    for _, row in ipairs(K.GroupRows(groups, { groupSort = "label", itemSort = "label" })) do
        if row.header then
            out[#out + 1] = row.text .. ":"
        else
            out[#out + 1] = row.key .. (row.children and "(" .. keys(row.children) .. ")" or "")
        end
    end
    return table.concat(out, " ")
end
local function field(m, key)
    return m:Field(key)
end
local function changed(m)
    local out = {}
    for key in pairs(m:Result().changed) do
        out[#out + 1] = key
    end
    table.sort(out)
    return table.concat(out, " ")
end

-- the entries no import made: the options' button and setters, a pack written by hand
local ODD = {
    {},
    { action = "slam" },
    { action = "slam", target_if = "rage>1", enabled = true }, -- a lone one stays one (TIF-E 6)
    { action = "slam", cancel_if = "rage>1" },
    { action = "slam", moving = 1 },
    { action = "slam", enable_moving = true },
    { action = "slam", enable_moving = false, moving = 0 },
    { action = "slam", focus = 0, use_off_gcd = 0, chain = "1", interrupt = "rage>5" },
    { action = "slam", max_cycle_targets = "3", interrupt_immediate = 1, early_chain_if = "moving" },
    { action = "slam", list_name = "aoe", unheard_of = "x y", line_cd = 2.5 },
    { action = "slam", criteria = "rage > 30\n  & rage < 90 -- not at the cap" },
    { action = "slam", criteria = "rage>1||rage<5", description = "a||b, c", caption = "x|y" },
    { action = "variable", var_name = "v", op = "floor", value_else = "1" },
    { action = "pool_resource", for_next = 1, wait = "2", extra_amount = "rage" },
    { action = "sequence", window_name = "w", steps = { { action = "slam", criteria = "rage>1" }, {} } },
}

local function examples(vm)
    it("an entry nobody edited comes back as it was, whoever wrote it (V61, V11)" .. vm, function()
        for i, stored in ipairs(ODD) do
            local text = convert(stored, Apl.ToText)
            local before = copy(text)
            local m = open(text)
            m:Fields("action")
            m:Modifiers()
            m:Addable()
            local r = m:Result()
            assert.are.same(before, text, i)
            assert.are.same(before, r.entry, i)
            assert.are.same(stored, convert(r.entry, Apl.ToStored), i)
            assert.are.equal(Apl.LineText(stored), r.text, i)
            assert.are.same({}, r.changed)
            assert.is_false(m.changed)
        end
    end)

    it("a Target Condition says what it cannot do for another enemy, once it has a field (TIF-E 6)" .. vm, function()
        local bars -- what the caller's lookup says bars a swap: a name, false (the ability), nil
        local names = {
            get = function(kind, key)
                return (key == "health" or kind == "scalar" and key == "remains") and { key = key }
                    or NAMES.get(kind, key)
            end,
            groups = NAMES.groups,
            swap = function()
                return bars
            end,
        }
        local function told(target, own, more)
            local entry = { action = "slam", target_if = target, criteria = own }
            for k, v in pairs(more or {}) do
                entry[k] = v
            end
            local m, out = open(entry, { names = names }), {}
            assert.is_true(m.accept)
            for _, i in ipairs(m.issues) do
                local at = i.from and " " .. entry[i.key]:sub(i.from, i.to) or ""
                out[#out + 1] = i.key .. at .. ": " .. Apl.Docs.IssueText(i)
            end
            return table.concat(out, " / ")
        end
        do
            local NEVER = "This entry never suggests a target swap: Hekili cannot check "
            local ALONE = "This Target Condition has no effect: Hekili cannot compare enemies."
            local STEP = "Hekili knows another enemy's health only in steps of 5%. Use a multiple of 5."
            assert.are.equal("", told("target.health.pct<=20&rage>33", "target.health.pct>5"))
            assert.are.equal("", told(nil, "target.health.pct<22"))
            assert.are.equal("target_if 22: " .. STEP, told("target.health.pct<22", "rage>5"))
            assert.are.equal("criteria 33: " .. STEP, told("debuff.a.down", "rage>5 -- 1\n&33>=target.health_percent"))
            assert.are.equal("", told("target.health.pct+3<20&health.pct<22"))
            for _, t in ipairs({ "min:debuff.a.remains", " max:target.time_to_die", "debuff.a.remains", "remains" }) do
                assert.are.equal("target_if: " .. ALONE, told(t, "target.health.pct<22"), t)
            end
            bars = "target.casting"
            assert.are.equal("target_if: " .. NEVER .. bars .. " for another enemy.", told("!target.casting"))
            assert.are.equal(
                "criteria: " .. NEVER .. bars .. " for another enemy.",
                told("target.health.pct<22", "!target.casting")
            )
            bars = "remains"
            assert.are.equal(
                "criteria: " .. NEVER .. "remains for another enemy.",
                told("debuff.a.remains<5", "remains>1")
            )
            bars = false
            assert.are.equal(
                "action: This entry never suggests a target swap: its ability is not aimed at one enemy, or Hekili cannot check whether it works on another enemy.",
                told("debuff.a.down")
            )
            bars = "debuff.zzz.up" -- one word is enough: the name is not known at all
            assert.are.equal("target_if zzz: Unknown name here: zzz. Check its spelling.", told("debuff.zzz.up"))
            -- one the engine does not read: said by the caller, or by the contract's own reading; beside a fault of its text too
            local UNREAD =
                "target_if: Hekili cannot read this Target Condition. The entry uses only its Conditions. If it has none, it is skipped."
            bars = true
            assert.are.equal(UNREAD, told("target.casting", "target.health.pct<22"))
            assert.are.equal(
                "target_if zzz: Unknown name here: zzz. Check its spelling. / " .. UNREAD,
                told("debuff.zzz.up")
            )
            bars = nil
            local read = Apl.Condition.TargetText
            Apl.Condition.TargetText = function()
                return nil, "unread"
            end
            local done, got = pcall(told, "debuff.a.up", "target.health.pct<22")
            Apl.Condition.TargetText = read
            assert.is_true(done, got)
            assert.are.equal(UNREAD, got)
            names.swap = nil -- a caller that cannot say
            assert.are.equal("", told("!target.casting"))
            assert.are.equal("target_if 22: " .. STEP, told("target.health.pct<22"))
            assert.are.equal("target_if 22: " .. STEP, told("first: target.health.pct<22")) -- SimC's word for the same
        end
    end)

    it("a Target Condition's field takes every text: min:, max: and first: close no Accept (L2510)" .. vm, function()
        local m = open({ action = "slam" })
        assert.is_true(m:Add("target_if") or field(m, "target_if") ~= nil)
        assert.is_true(m:Set("target_if", "min:debuff.a.remains"))
        assert.are.equal("min:debuff.a.remains", field(m, "target_if").value)
        assert.is_true(m.accept)
        assert.are.equal("no_compare", m.issues[1].code)
        -- Edit Conditions reads no such text and could not hand it back: the field says why
        assert.are.equal("no_compare", field(m, "target_if").closed.code)
        assert.is_true(m:Set("target_if", "debuff.a.remains"))
        assert.is_nil(field(m, "target_if").closed) -- a number: an operator behind it mends it
        assert.is_true(m:Set("target_if", "first:debuff.a.up"))
        assert.are.same({}, m.issues)
        assert.are.equal("debuff.a.up", m:Result().entry.target_if)
        assert.are.equal("slam,target_if=debuff.a.up", m.text)
        m = open({ action = "slam", target_if = "first: debuff.a.up", criteria = "debuff.a.down" })
        assert.are.same({}, m.issues)
        assert.are.equal("debuff.a.up", m:Open("target_if").text)
    end)

    it("a new entry waits for what it is about" .. vm, function()
        local m = open({})
        assert.are.equal("use", m.type)
        assert.are.same({ false, "Choose something for Ability." }, { m.accept, m.reason })
        assert.is_true(m:Set("action", "slam"))
        assert.is_true(m.accept)
        for key, label in pairs({ call_action_list = "Action List to Run", variable = "Variable Name" }) do
            assert.is_true(m:SetType(key))
            assert.are.equal("Choose something for " .. label .. ".", m.reason)
        end
        assert.is_false(m:SetType("nothing"))
        assert.is_true(m:SetType("wait"))
        assert.is_true(m.accept)
    end)

    it("each type shows its own fields; a type and back is no edit (V48)" .. vm, function()
        local whole = { action = "slam", enabled = false, criteria = "rage>1", unheard_of = "x", caption = "c" }
        for key, row in pairs(Apl.KEYS) do -- everything an ability can have, set
            if row.section == "modifiers" then
                whole[key] = row.control == "toggle" and 1 or row.control == "choice" and row.choices[1] or "a"
            end
        end
        whole.enable_moving, whole.focus = true, 2
        for _, from in ipairs(Apl.TYPES) do
            for _, to in ipairs(Apl.TYPES) do
                if not (from.readOnly or to.readOnly) and from ~= to then
                    local e = copy(whole)
                    if from.key ~= "use" then
                        local m = open(e)
                        assert.is_true(m:SetType(from.key))
                        if from.name then
                            m:Set(from.name, "w")
                        end
                        e = m:Result().entry
                        assert.are.equal(from.key, e.action)
                    end
                    local m = open(e)
                    assert.is_true(m:SetType(to.key), from.key .. " " .. to.key)
                    assert.are.equal(to.key, m.type)
                    for key, v in pairs(m:Result().entry) do
                        local row = Apl.KEYS[key]
                        assert.is_true(key == "action" or not row or row.types == "all" or row.types[to.key], key)
                        assert.are.equal(key == "action" and m.entry.action or e[key], v)
                    end
                    for key, v in pairs(e) do
                        local row = Apl.KEYS[key]
                        if not row or row.types == "all" or key ~= "action" and row.types[to.key] then
                            assert.are.equal(v, m.entry[key], key)
                        end
                    end
                    local got = keys(m:Fields("action")) .. " " .. keys(m:Fields("conditions"))
                    for _, key in ipairs(Apl.FieldsFor(to.key)) do
                        local section = Apl.KEYS[key].section
                        assert.are.equal(
                            section == "action" or section == "conditions",
                            (" " .. got .. " "):find(" " .. key .. " ", 1, true) ~= nil,
                            key
                        )
                    end
                    assert.is_true(m.changed)
                    assert.is_true(m:SetType(from.key))
                    assert.are.same(e, m:Result().entry)
                    assert.are.equal("", changed(m))
                end
            end
        end
        assert.are.equal("caption description icon icon_if label label_if", keys(open({}):Fields("display")))
        assert.are.equal(
            "call_action_list run_action_list",
            (function()
                local out = {}
                for _, t in
                    ipairs(
                        open({ action = "run_action_list" }, { allow = { types = { call_action_list = true } } }):Types()
                    )
                do
                    out[#out + 1] = t.key
                end
                return table.concat(out, " ")
            end)()
        )
    end)

    it("a type and back is no edit, also with what another type left in the entry" .. vm, function()
        local n = 0
        for _, from in ipairs(Apl.TYPES) do
            for _, to in ipairs(Apl.TYPES) do
                if not (from.readOnly or to.readOnly) and from ~= to then
                    local whole = { action = from.key ~= "use" and from.key or "slam" }
                    for key, row in pairs(Apl.KEYS) do -- every option there is, whoever it belongs to
                        if key ~= "action" and key ~= "enabled" then
                            whole[key] = row.control == "toggle" and 1 or "left"
                        end
                    end
                    local m = open(copy(whole))
                    assert.is_true(m:SetType(to.key))
                    for key in pairs(m.entry) do -- the new type starts without the old one's leavings
                        local types = Apl.KEYS[key].types
                        assert.is_true(key == "action" or types == "all" or types[to.key] and types[from.key], key)
                    end
                    assert.is_true(m:SetType(from.key))
                    assert.are.same(whole, m:Result().entry, from.key .. " " .. to.key)
                    assert.are.equal("", changed(m))
                    n = n + 1
                end
            end
        end
        assert.are.equal(110, n)
        -- what the other type was given comes back there, and what was left here comes back here
        local m = open({ action = "slam", name = "x", list_name = "aoe" })
        assert.is_true(m:SetType("call_action_list"))
        assert.are.equal("", field(m, "list_name").value)
        assert.is_true(m:Set("list_name", "default"))
        assert.is_true(m:SetType("use"))
        assert.are.same({ action = "slam", name = "x", list_name = "aoe" }, m:Result().entry)
        assert.is_true(m:SetType("run_action_list"))
        assert.are.equal("default", m.entry.list_name)
        assert.is_nil(m.entry.name)
    end)

    it("true and false are no unknown names" .. vm, function()
        for _, word in ipairs({ "true", "false", "!true", "moving|true" }) do
            local m = open({ action = "slam", target_if = word, criteria = word })
            assert.are.equal(0, m.errors, word)
            for _, i in ipairs(m.issues) do
                assert.are_not.equal("unknown_name", i.code, word)
            end
        end
    end)

    it("a type no editor changes: only Enabled and its conditions (V24)" .. vm, function()
        local entry = { action = "sequence", window_name = "w", criteria = "rage>1", steps = { { action = "slam" } } }
        local m = open(entry)
        assert.are.same({ "other", true, true }, { m.type, m.readOnly, m.accept })
        assert.are.equal("enabled", keys(m:Fields("action")))
        assert.are.equal("criteria", keys(m:Fields("conditions")) .. keys(m:Fields("display")) .. shown(m:Addable()))
        assert.is_false(m:Set("window_name", "x"))
        assert.is_true(m:Set("criteria", "rage>"))
        assert.is_false(m.accept)
        assert.is_true(m:Set("criteria", "rage>1"))
        assert.is_false(m:SetType("use"))
        assert.are.equal(1, #m:Types())
        assert.is_false(m:Add("focus"))
        assert.is_true(m:Set("enabled", false))
        assert.are.equal("sequence,name=w,enabled=0,if=rage>1:slam", m.text)
        assert.are.equal("enabled", changed(m))
        assert.is_true(m:Set("enabled", true))
        entry.enabled = true -- the entry did not say; now it does
        assert.are.same(entry, m:Result().entry)
    end)

    it("toggles store what the options store" .. vm, function()
        local m = open({ action = "bite" })
        for key, off in pairs({
            use_off_gcd = false,
            use_while_casting = false,
            only_cwc = false,
            chain = false,
            interrupt = false,
            cycle_targets = 0,
            max_energy = 0,
        }) do
            assert.is_true(m:Add(key), key)
            assert.are.equal(1, m.entry[key], key)
            assert.is_false(m:Set(key, true))
            assert.is_true(m:Set(key, false), key)
            assert.are.equal(off or nil, m.entry[key], key)
            assert.is_false(field(m, key).value)
            assert.is_not_nil(shown(m:Modifiers()):find(key, 1, true)) -- off, it stays while the form is open
            assert.is_true(m:Remove(key) or not off)
            assert.is_nil(shown(m:Modifiers()):find(key, 1, true))
        end
        assert.are.equal("", changed(m))
        m = open({ action = "slam", interrupt = "rage>5", chain = "1", only_cwc = 0 })
        assert.are.same({ true, "rage>5" }, { field(m, "interrupt").value, field(m, "interrupt").raw })
        assert.are.same({ true, false }, { field(m, "chain").value, field(m, "only_cwc").value })
        assert.is_false(m:Set("chain", true))
        assert.is_false(m:Set("interrupt", true)) -- it is on
        assert.is_true(m:Set("interrupt", false))
        assert.is_nil(m.entry.interrupt)
        assert.is_true(m:Set("interrupt", true)) -- its condition is there again
        assert.are.same({ "rage>5", "rage>5" }, { m.entry.interrupt, field(m, "interrupt").raw })
        assert.are.equal("", changed(m))
        assert.is_true(m:Set("interrupt", false))
        assert.is_true(m:SetType("wait"))
        assert.is_true(m:SetType("use"))
        assert.is_nil(m.entry.interrupt) -- it was off
        assert.is_false(m:Remove("interrupt"))
        assert.is_true(m:Add("interrupt")) -- taken away and added, it is a plain one
        assert.are.equal(1, m.entry.interrupt)
        assert.is_nil(field(m, "interrupt").raw)
        m = open({ action = "call_action_list", list_name = "aoe" })
        assert.is_true(m:Set("strict", true))
        assert.is_true(m:Set("strict", false))
        assert.is_nil(m.entry.strict)
    end)

    it("only the modifiers it has, by category and label; the others to add (V18)" .. vm, function()
        local m = open({ action = "slam", use_off_gcd = 1, line_cd = "5", focus = 2, cycle_aura = "a" })
        assert.are.equal("Target Swaps: cycle_aura Timeline: focus Timing: line_cd use_off_gcd", shown(m:Modifiers()))
        assert.are.equal(
            "Channeled Spells: interrupt_global chain only_cwc early_chain_if interrupt interrupt_if "
                .. "Movement: enable_moving "
                .. "Target Swaps: cycle_targets other_target target_if Timing: sync use_while_casting",
            shown(m:Addable())
        )
        assert.is_nil(shown(m:Addable()):find("max_energy", 1, true))
        assert.is_not_nil(shown(open({ action = "bite" }):Addable()):find("max_energy", 1, true))
        assert.is_false(m:Add("sync")) -- a name to choose: listed, nothing in the entry yet
        assert.is_not_nil(shown(m:Modifiers()):find("sync", 1, true))
        assert.is_nil(shown(m:Addable()):find("sync", 1, true))
        assert.is_false(m.changed)
        assert.is_true(m:SetType("wait"))
        assert.is_true(m:SetType("use"))
        assert.is_nil(shown(m:Modifiers()):find("sync", 1, true))
        assert.is_true(m:Set("use_off_gcd", false)) -- off, it has no value, and stays to be switched on again
        assert.is_false(field(m, "use_off_gcd").set)
        assert.is_not_nil(shown(m:Modifiers()):find("use_off_gcd", 1, true))
        assert.is_true(m:Set("use_off_gcd", true))
        assert.is_false(m.changed)
        assert.is_true(m:Set("sync", "cleave"))
        assert.are.equal("cleave", field(m, "sync").item.key)
        assert.are.equal(
            "Channeled Spells: chain early_chain_if",
            shown(open({}, { allow = { modifiers = { chain = true, early_chain_if = true } } }):Addable())
        )
        -- in another language the order is that language's: here every word is spelled backwards
        local backwards, e2, k2 = load(string.reverse)
        local i = m.input
        local m2 = e2.EntryModel.New({
            title = "T",
            entry = { action = "slam", use_off_gcd = 1, line_cd = "5", focus = 2, cycle_aura = "a" },
            contract = backwards,
            names = i.names,
            strings = i.strings,
            pack = {},
            onAccept = noop,
            onCancel = noop,
        })
        local got = {}
        for _, row in ipairs(k2.GroupRows(m2:Modifiers(), { groupSort = "label", itemSort = "label" })) do
            got[#got + 1] = row.key or row.text:reverse()
        end
        assert.are.equal("Timeline focus Timing use_off_gcd line_cd Target Swaps cycle_aura", table.concat(got, " "))
    end)

    it("a child stands in its parent's row while that is on, and goes with it (V19)" .. vm, function()
        for _, p in ipairs({
            { "cycle_targets", "max_cycle_targets", true, false, "3" },
            { "interrupt_if", "interrupt_immediate", "rage>5", "", true },
        }) do
            local parent, child, on, off, value = p[1], p[2], p[3], p[4], p[5]
            local m = open({ action = "slam" })
            assert.is_nil(shown(m:Addable()):find(child, 1, true))
            m:Add(parent)
            m:Set(parent, on)
            assert.are.equal(child, keys(field(m, parent).children))
            assert.is_not_nil(shown(m:Addable()):find(child, 1, true))
            assert.is_true(m:Set(child, value))
            assert.is_nil(shown(m:Addable()):find(child, 1, true))
            local kept = m.entry[child]
            assert.is_true(m:Set(parent, off))
            assert.is_nil(field(m, parent).children)
            assert.are.equal(kept, m.entry[child]) -- switched off, it keeps its child's value
            assert.is_not_nil(shown(m:Modifiers()):find(parent, 1, true))
            assert.is_true(m:Set(parent, on))
            assert.are.equal(tostring(kept == 1 or kept), tostring(field(m, parent).children[1].value))
            assert.is_true(m:Remove(parent))
            assert.are.same({ action = "slam" }, m:Result().entry)
            assert.are.equal("", changed(m))
        end
        -- Early Chain Condition stands alone: the engine reads it without Chain Channel (Core.lua CheckChannel)
        local m = open({ action = "slam", early_chain_if = "moving" })
        assert.are.equal("Channeled Spells: early_chain_if", shown(m:Modifiers()))
        assert.is_true(m:Add("chain"))
        assert.is_nil(field(m, "chain").children)
        assert.is_true(m:Set("chain", false))
        assert.is_true(m:Set("early_chain_if", ""))
        assert.are.equal("slam", m.text)
        -- a child without its parent: the parent's row says so, and its errors with it
        m = open({ action = "slam", max_cycle_targets = "0" })
        assert.are.equal("Target Swaps: cycle_targets", shown(m:Modifiers()))
        assert.are.same({ false, "error" }, { field(m, "cycle_targets").value, field(m, "cycle_targets").marker })
        assert.is_false(m.accept)
        assert.is_true(m:Set("cycle_targets", true))
        assert.is_nil(field(m, "cycle_targets").marker)
        assert.are.equal("error", field(m, "cycle_targets").children[1].marker)
    end)

    it("Check Movement: the engine and the line read Movement alone, so off takes it out" .. vm, function()
        local m = open({ action = "slam", moving = 0 }) -- the options' toggle off, its value left: still tested
        assert.is_true(field(m, "enable_moving").value)
        assert.is_true(m:Set("enable_moving", false))
        assert.are.equal("slam", m.text)
        assert.are.equal("moving", changed(m))
        assert.is_true(m:Set("enable_moving", true))
        assert.are.equal("slam,moving=0", m.text)
        assert.is_true(m:Set("moving", 1))
        assert.are.equal("Moving", field(m, "enable_moving").children[1].choices[1].text)
        assert.are.equal(1, field(m, "enable_moving").children[1].value)
        m = open({ action = "slam" })
        assert.is_true(m:Add("enable_moving"))
        assert.are.equal("slam,moving=1", m.text) -- on, it says something at once
        assert.is_true(m:Set("moving", 0))
        assert.is_true(m:Set("enable_moving", false))
        m:Remove("enable_moving")
        assert.is_false(m.changed)
        assert.is_true(m:Add("enable_moving"))
        assert.are.equal("slam,moving=1", m.text) -- taken away, its child's value is gone with it
        m = open({ action = "slam", enable_moving = true }) -- made with the options: nothing is tested yet
        assert.is_nil(field(m, "enable_moving").children[1].value)
    end)

    it("the operation decides what the values may be, at once" .. vm, function()
        local m = open({ action = "variable", var_name = "v", value = "moving", value_else = "1", default = "moving" })
        assert.are.equal("set", field(m, "op").value)
        assert.is_false(m:Set("op", "set"))
        assert.is_true(m.accept)
        assert.is_true(m:Set("op", "add"))
        assert.are.same({ false, 2 }, { m.accept, m.errors })
        assert.are.equal("number", field(m, "value").restrict.resultType)
        assert.is_true(m:Set("op", "reset"))
        assert.is_true(m.accept)
        for _, name in ipairs({ "a b", "a,b", "2a", "a.b", "ä" }) do
            assert.is_true(m:Set("var_name", name))
            assert.is_false(m.accept, name)
        end
        assert.is_true(m:Set("var_name", "Pool_2"))
        assert.is_true(m.accept)
        assert.are.equal("var_name op value value_else default enabled", keys(m:Fields("action")))
    end)

    it("the contract's rule for a name: a list's, and a variable's is what a condition can read" .. vm, function()
        local PARTS = { "", "a", "Z", "0", "9", "_", "-", " ", ".", "\195\164" }
        for _, a in ipairs(PARTS) do
            for _, b in ipairs(PARTS) do
                for _, c in ipairs(PARTS) do
                    local name = a .. b .. c
                    local word = name:find("[^a-zA-Z0-9_]") == nil
                    assert.are.equal(
                        #name < 2 and "short" or not word and "characters" or nil,
                        Apl.NameFault(name),
                        name
                    )
                    local t = Apl.Condition.Tokenize("variable." .. name)[1]
                    -- the reader of a name with a digit first does not compile: Lua takes the `.2` for a number
                    local read = t.kind == "name" and t.to == #name + 9 and not name:find("^%d")
                    assert.are.equal(
                        name == "" and "short" or not (word and read) and "characters" or nil,
                        Apl.NameFault(name, "variable"),
                        name
                    )
                end
            end
        end
    end)

    it("Set Variable's fields stand in the contract's order, in every language (P4)" .. vm, function()
        local entry = { action = "variable", var_name = "v", value = "1" }
        local want = "var_name op value value_else default enabled"
        assert.are.equal(want, keys(open(entry):Fields("action")))
        local backwards, e2 = load(string.reverse)
        assert.are.equal(want, keys(open(entry, { contract = backwards }, e2):Fields("action")))
        for _, t in ipairs(Apl.TYPES) do -- an order names each field of its type, once
            local fields = {}
            for _, key in ipairs(Apl.FieldsFor(t.key)) do
                fields[#fields + 1] = Apl.KEYS[key].section == "action" and key or nil
            end
            local order = { unpack(t.order or fields) }
            table.sort(order)
            assert.are.same(fields, order, t.key)
        end
    end)

    it("a window line: Import keeps what the form sets, the model names what it refuses" .. vm, function()
        local H = G.boot("WARRIOR")
        local function import(line)
            local text = "actions=" .. line .. "\nactions.windows=window,name=w,duration=5"
            return H.Hekili:ImportSimcAPL(nil, nil, text).default[1]
        end
        local SET = { enabled = true, window_name = "w", criteria = "rage>30", caption = "Go", description = "Now" }
        for _, action in ipairs({ "open_window", "close_window" }) do
            local all, offered = open({ action = action, window_name = "w", enabled = false }), {}
            for _, key in ipairs(Apl.FieldsFor(action)) do
                local m = open({ action = action, window_name = "w", enabled = key ~= "enabled" })
                SET[key] = SET[key] or 1
                assert.is_true(m:Set(key, SET[key]) or key == "window_name", key)
                all:Set(key, SET[key])
                offered[key] = true
                for _, each in ipairs({ m, all }) do
                    local e = import(each.text)
                    assert.are.equal(each.entry.enabled, e.enabled, each.text)
                    assert.are.equal(tostring(SET[key]), (tostring(Apl.ToText(key, e[key])):gsub(" ", "")), each.text)
                    assert.are.equal(0, #each.issues)
                end
            end
            -- a line that has another option all the same: it stays, and is told (a lone target_if is read as if=)
            offered.target_if, offered.action, offered.name = true, true, true
            for key in pairs(Apl.KEYS) do
                if not offered[key] and key ~= "enable_moving" then
                    local line = action .. ",name=w," .. (Apl.KEYS[key].text or key) .. "=1"
                    local e = import(line)
                    assert.is_false(e.enabled, line)
                    e.enabled = true
                    local m = open(convert(e, Apl.ToText))
                    assert.are.same(import(line), import(m.text), line)
                    assert.are.same({ true, 1, 1 }, { m.accept, m.warnings, #m.issues }, line)
                    assert.are.equal("not_taken", m.issues[1].code)
                    assert.is_false(m.changed)
                end
            end
        end
        local m = open({ action = "open_window", window_name = "w", label = "Hi", moving = 1, unheard_of = "x" })
        assert.are.equal(
            "Import switches this entry off. Take these out of its text: Label, Movement, unheard_of.",
            Apl.Docs.IssueText(m.issues[1])
        )
        assert.is_true(m:SetType("use")) -- the compiler minds them on a window line alone
        assert.are.equal(0, m.warnings)
    end)

    it("the line follows the form after each edit (V20)" .. vm, function()
        local m = open({ action = "slam", enabled = true })
        for _, step in ipairs({
            { "criteria", " rage>30|moving ", "slam,if=rage>30|moving" },
            { "label", "Now, go", 'slam,label="Now, go",if=rage>30|moving' },
            { "caption", "a, b", 'slam,label="Now, go",caption=a; b,if=rage>30|moving' },
            { "criteria", "", 'slam,label="Now, go",caption=a; b' },
            { "label", "  ", "slam,caption=a; b" },
            { "enabled", false, "slam,enabled=0,caption=a; b" },
            { "focus", 3, "slam,enabled=0,focus=3,caption=a; b" },
            { "focus", 0, "slam,enabled=0,caption=a; b" },
            { "line_cd", "2.5", "slam,enabled=0,caption=a; b,line_cd=2.5" },
        }) do
            assert.is_true(m:Set(step[1], step[2]))
            assert.are.equal(step[3], m.text)
            assert.are.equal(step[3], m:Result().text)
            assert.is_false(m:Set(step[1], m:Field(step[1]).value))
        end
        assert.are.equal("caption enabled line_cd", changed(m))
        assert.are.equal(2.5, tonumber(m.entry.line_cd))
        -- a hidden option stays, and is not made the conditions when those are emptied
        m = open({ action = "slam", criteria = "rage>1", target_if = "rage>2" })
        assert.is_true(m:Set("criteria", ""))
        assert.are.equal("rage>2", m:Result().entry.target_if)
        assert.is_nil(m:Result().entry.criteria)
        assert.is_nil(Apl.ParseLine(m.text).criteria == "rage>2" or nil)
    end)

    it("a comment is no error; whoever loses it is told" .. vm, function()
        local text = "rage > 30\n  & rage < 90 -- not at the cap"
        local m = open({ action = "slam", criteria = text, label = "a -- b", strict_if = "rage>1 -- x" })
        assert.is_true(m.accept)
        assert.are.same({ { code = "comment", key = "criteria" }, { code = "comment", key = "strict_if" } }, m.notes)
        assert.are.equal(text, m:Result().entry.criteria)
        assert.are.equal(text, field(m, "criteria").value)
        local given = m:Open("criteria")
        assert.are.equal("edit_conditions", given.title)
        assert.is_nil(given.onAccept) -- the priority's or the entry's own must never answer for it
        given.title, given.onAccept, given.onCancel = "T", noop, noop
        local c = E.ConditionModel.New(given)
        assert.are.equal("checks", c.view)
        assert.are.equal(3, #m:Conditions():Summary())
        assert.is_true(m:Set("criteria", c.text))
        assert.are.same({ code = "comment", key = "criteria", gone = true }, m.notes[2])
        assert.is_true(m:Set("criteria", "rage>5 -- still"))
        assert.is_nil(m.notes[3])
        assert.is_nil(m.notes[1].gone)
        assert.is_true(m:Set("criteria", "")) -- deleted, not lost
        assert.are.same({ { code = "comment", key = "strict_if" } }, m.notes)
        assert.is_true(m:Set("criteria", text))
        assert.are.equal(2, #m.notes)
    end)

    it("an issue's places are in the text the player sees, also after a comment" .. vm, function()
        for text, want in pairs({
            ["rage>5 -- not (moving\n & $ moving"] = "$",
            ["rage>5 -- a\n -- b\n & moving $ -- c"] = "$",
            ["rage>5 -- (\n & (moving -- open"] = "(",
            ["rage> -- '"] = ">", -- something is missing where the code ends, not the comment
            ["rage>5 $"] = "$",
        }) do
            local m = open({ action = "slam", criteria = text })
            local i = m.issues[1]
            assert.are.equal(want, m:TextOf("criteria"):sub(i.from, i.to), text)
            assert.are.equal("error", i.severity)
        end
    end)

    it("the values now: the conditions', and each option's own" .. vm, function()
        local asked = {}
        local m = open({ action = "slam", criteria = "rage>30", line_cd = "rage" }, {
            evaluate = function(texts, key)
                asked[#asked + 1] = key or "conditions"
                return { rage = 40, ["rage>30"] = true }
            end,
        })
        assert.is_true(m:Conditions():Evaluate())
        assert.is_true(m:Conditions():Summary()[1].pass)
        assert.are.equal(40, m:Open("line_cd").evaluate({ "rage" }).rage)
        assert.are.same({ "conditions", "line_cd" }, asked)
        assert.are.equal(0, m:Open("line_cd").restrict.min)
        local c = m:Conditions()
        assert.is_true(m:Set("line_cd", "1"))
        assert.are.equal(c, m:Conditions())
        assert.is_true(m:Set("criteria", "rage>31"))
        assert.are_not.equal(c, m:Conditions())
    end)
end

-- The shipped entries ----------------------------------------------------------------------------------------------------------

local function shipped()
    it("every shipped entry: accepted unedited it is the same, with no error and no unknown name (V61)", function()
        local n, other, hits = 0, 0, {}
        for _, c in ipairs(G.classes()) do
            local H = G.boot(c.class)
            local A, I, Ed = H.ns.Apl, H.ns.AplInput, H.ns.AplEditor
            for _, p in ipairs(c.packs) do
                local pack = H.Hekili.DB.profile.packs[p]
                local names = I.Names(pack.spec, pack.lists)
                for list, entries in pairs(pack.lists) do
                    for i, stored in ipairs(entries) do
                        local m = Ed.EntryModel.New({
                            title = "T",
                            entry = convert(stored, A.ToText),
                            contract = A,
                            names = names,
                            strings = I.Strings(),
                            pack = I.CodePack(A, names),
                            onAccept = noop,
                            onCancel = noop,
                        })
                        local r = m:Result()
                        local same = pcall(assert.are.same, stored, convert(r.entry, A.ToStored))
                        n, other = n + 1, other + (m.type == "other" and 1 or 0)
                        if
                            not same
                            or r.text ~= A.LineText(stored)
                            or m.changed
                            or next(r.changed)
                            or not m.accept
                            or #r.issues + #r.notes > 0
                        then
                            hits[#hits + 1] = p .. " " .. list .. " " .. i .. ": " .. r.text
                        end
                    end
                end
            end
        end
        assert.are.same({}, hits)
        assert.is_true(n > 1200, n)
        assert.is_true(other <= 17, other .. " entries no editor changes: it may only shrink (V24)")
    end)
end

-- Random edits ------------------------------------------------------------------------------------------------------------------

local function rng(seed) -- Park and Miller: the same numbers on both VMs
    return function(n)
        seed = seed * 16807 % 2147483647
        return seed % n + 1
    end
end

local CONDITIONS =
    { "rage>30", "moving", "rage > 5 & moving", "rage>1|!moving", "", "rage>30 -- c", "min(rage,3)>1", "rage%7=1" }
local NUMBERS = { "1", "3", "rage", "rage%2", "rage-1", "" }
local TEXTS = { "Now, go", "a:b", 'say "x"', "x|y", "a -- b", "c; d", "", "(" }

local function random(vm)
    it("random edits: the line reads back as the entry, and `changed` is what differs" .. vm, function()
        local r = rng(20261222)
        local H = G.boot("WARRIOR")
        local function import(text)
            return (H.Hekili:ImportSimcAPL(nil, nil, text))
        end
        local function dump(lists)
            return table.concat(G.serialize("l", lists), "\n")
        end
        local function any(t)
            return t[r(#t)]
        end
        local hit, edits, imported = {}, 0, 0
        for round = 1, ROUNDS do
            local start = {}
            repeat
                start = any(ODD)
            until start.action ~= "sequence"
            local opened = convert(start, Apl.ToText)
            local m, trail = open(opened), {}
            for _ = 1, r(8) do
                local what = r(10)
                local list = Apl.FieldsFor(m.type)
                local key = any(list)
                local row = Apl.KEYS[key]
                local done, value
                if what == 1 then
                    value = any(Apl.TYPES).key
                    done = m:SetType(value)
                    key = "type"
                elseif what == 2 then
                    for _, k in ipairs(list) do -- one it has, when it has one
                        key = Apl.KEYS[k].section == "modifiers" and m.entry[k] ~= nil and k or key
                    end
                    done, value = m:Remove(key), "remove"
                elseif what == 3 then
                    done, value = m:Add(key), "add"
                else
                    if row.control == "toggle" then
                        value = r(2) == 1
                    elseif row.control == "choice" then
                        value = any(row.choices)
                    elseif row.control == "slider" then
                        value = r(4) - 1
                    elseif row.control == "select" then
                        value = any(ITEMS[row.pick]).key
                    elseif row.control == "cond" then
                        value = any(CONDITIONS)
                    elseif row.control == "expr" then
                        value = any(NUMBERS)
                    else
                        value = key == "var_name" and any({ "v", "w2" }) or any(TEXTS)
                    end
                    done = m:Set(key, value)
                end
                trail[#trail + 1] = key .. "=" .. tostring(value)
                edits = edits + (done and 1 or 0)
                hit[what < 4 and what or 4] = (hit[what < 4 and what or 4] or 0) + (done and 1 or 0)
            end
            local out = m:Result()
            local where = round .. ": " .. table.concat(trail, "; ") .. "\n" .. out.text
            local stored = convert(out.entry, Apl.ToStored)
            assert.are.equal(Apl.LineText(stored), out.text, where)
            local want = {}
            for key, v in pairs(out.entry) do
                want[key] = v ~= opened[key] or nil
            end
            for key in pairs(opened) do
                want[key] = out.entry[key] == nil or want[key]
            end
            assert.are.same(want, out.changed, where)
            -- the line, read back by the contract, is the entry: what no line says is left out on both sides
            local function plain(e)
                local bare = {}
                for key, v in pairs(e) do
                    bare[key] = Apl.Uncomment(tostring(v)):gsub("%s", "")
                end
                bare.enable_moving, bare.cancel_if = nil, e.interrupt_if and bare.cancel_if
                bare.enabled = (e.enabled == false or e.enabled == "0") and "off" or nil
                bare.criteria = bare.criteria ~= "" and bare.criteria or nil
                for _, key in ipairs({ "chain", "interrupt", "interrupt_immediate", "focus", "use_off_gcd" }) do
                    bare[key] = bare[key] ~= "0" and bare[key] or nil
                end
                return bare
            end
            assert.are.same(plain(stored), plain((Apl.ParseLine(out.text))), where)
            assert.are.same(out.entry, open(out.entry):Result().entry, where)
            -- through the game's own importer, twice; the player's texts to the letter
            if stored.action then
                local first = import(H.ns.Apl.Unparse({ default = { stored } }))
                assert.are.equal(dump(first), dump(import(H.ns.Apl.Unparse(first))), where)
                local got = first.default[1]
                assert.are.equal(stored.action, got.action, where)
                for _, key in ipairs({ "label", "icon", "caption", "description" }) do
                    assert.are.equal(stored[key], got[key], where)
                end
                imported = imported + 1
            end
        end
        for what = 1, 4 do
            assert.is_true((hit[what] or 0) >= 20, "edit " .. what .. ": " .. tostring(hit[what]))
        end
        assert.is_true(edits > ROUNDS)
        assert.is_true(imported > ROUNDS / 2, imported)
    end)
end

describe("Edit Entry on the real contract", function()
    examples("")
    random("")
    shipped()
end)
describe("Edit Entry on the real contract", function()
    examples(" #puc")
    random(" #puc")
end)
