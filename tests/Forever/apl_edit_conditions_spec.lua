-- tests/Forever/apl_edit_conditions_spec.lua (L2409 lane E1M, code design 2.6, 3; matrix V1, V2, V13, V15, V16, V66): the
-- editors' shared part (src/Hekili/UI/Kit/AplEditor/Common.lua) and Edit Conditions' model (ConditionModel.lua), loaded
-- alone: no addon, no client, a contract that only records what it is asked and answers what the test says. What the model
-- makes of real conditions: apl_edit_conditions_real_spec.lua. Both VMs (#puc).
local DIR = "src/Hekili/UI/Kit/AplEditor/"
local SAFE = {
    pairs = pairs,
    ipairs = ipairs,
    type = type,
    error = error,
    table = table,
    math = math,
    tostring = tostring,
    setmetatable = setmetatable,
}

-- the two files over a namespace of their own; a global outside SAFE raises
local function load()
    local ns = {}
    for _, file in ipairs({ "Common.lua", "ConditionModel.lua" }) do
        local f = assert(loadfile(DIR .. file))
        setfenv(
            f,
            setmetatable({}, {
                __index = function(_, k)
                    return SAFE[k] or error("reads the global " .. tostring(k), 2)
                end,
                __newindex = function(_, k)
                    error("writes the global " .. tostring(k), 2)
                end,
            })
        )
        f("Hekili", ns)
    end
    for k in pairs(ns) do
        assert(k == "AplEditor", k)
    end
    return ns.AplEditor
end

local function noop() end

-- a names lookup over { [kind] = { item, ... } }
local function lookup(kinds)
    return {
        get = function(kind, key)
            for _, item in ipairs(kinds[kind] or {}) do
                if item.key == key or item.copy == key then
                    return item
                end
            end
        end,
        groups = function(kind, accept)
            local items = {}
            for _, item in ipairs(kinds[kind] or {}) do
                if not accept or accept(item) then
                    items[#items + 1] = item
                end
            end
            return items[1] and { { label = "All", items = items } } or {}
        end,
    }
end

-- a valid input over `E`'s words; `more` wins
local function input(E, more)
    local strings = {}
    for _, key in ipairs(E.STRINGS) do
        strings[key] = "<" .. key .. ">"
    end
    local out = {
        title = "T",
        text = "a",
        contract = {
            Condition = { OPERATORS = {}, NAMES = {}, RESOURCE = {} },
            Docs = {},
        },
        names = lookup({}),
        strings = strings,
        pack = { tokenize = noop, colors = {} },
        onAccept = noop,
        onCancel = noop,
    }
    for _, f in ipairs({ "Tokenize", "Parse", "Render", "Apply", "Check", "Fold" }) do
        out.contract.Condition[f] = noop
    end
    for _, f in ipairs({ "Describe", "IssueText" }) do
        out.contract.Docs[f] = noop
    end
    for k, v in pairs(more or {}) do
        out[k] = v
    end
    return out
end

local function common(vm)
    it("takes a whole input, and names what is wrong with another" .. vm, function()
        local E = load()
        local function said(change)
            local i = input(E)
            change(i)
            local ok, err = pcall(E.CheckInput, i, { text = "string" })
            return ok and "ok" or (tostring(err):gsub("^.-: ", ""))
        end
        assert.are.equal("ok", said(noop))
        assert.are.equal(
            "ok",
            said(function(i)
                i.subtitle, i.notice, i.readOnly, i.parent = "s", "n", true, {}
                i.evaluate, i.info = noop, noop
            end)
        )
        for want, change in pairs({
            ["title must be a string, not nil"] = function(i)
                i.title = nil
            end,
            ["text must be a string, not number"] = function(i)
                i.text = 5
            end,
            ["evaluate must be a function, not table"] = function(i)
                i.evaluate = {}
            end,
            ["onCancel must be a function, not nil"] = function(i)
                i.onCancel = nil
            end,
            ["names.groups must be a function, not nil"] = function(i)
                i.names.groups = nil
            end,
            ["contract.Condition.Apply must be a function, not nil"] = function(i)
                i.contract.Condition.Apply = nil
            end,
            ["contract.Docs must be a table, not nil"] = function(i)
                i.contract.Docs = nil
            end,
            ["strings." .. E.STRINGS[1] .. " must be a string, not nil"] = function(i)
                i.strings[E.STRINGS[1]] = nil
            end,
            ["there is no restict"] = function(i) -- a typing error would drop the restriction unseen
                i.restict = {}
            end,
        }) do
            assert.are.equal("APL editor input: " .. want, "APL editor input: " .. said(change))
        end
    end)

    it("overlays a kind of the names with a priority's own, and leaves the others" .. vm, function()
        local E = load()
        local under = lookup({ variable = { { key = "old" } }, aura = { { key = "a" } } })
        local rows = { { key = "z" }, { key = "b", text = "B" }, { key = "c", hidden = true } }
        local names = E.Overlay(under, { variable = rows, list = {} })
        assert.is_nil(names.get("variable", "old"))
        assert.are.same({ kind = "variable", key = "z", text = "z" }, names.get("variable", "z"))
        assert.are.equal("a", names.get("aura", "a").key)
        assert.are.same({ { key = "z" }, { key = "b", text = "B" }, { key = "c", hidden = true } }, rows)
        local got = {}
        for _, g in ipairs(names.groups("variable")) do
            for _, item in ipairs(g.items) do
                got[#got + 1] = item.text
            end
        end
        assert.are.same({ "B", "z" }, got) -- by the shown name; a hidden one is known, not offered
        assert.are.same({}, names.groups("list"))
        assert.are.equal("a", names.groups("aura")[1].items[1].key)
        assert.are.same(
            {},
            names.groups("variable", function()
                return false
            end)
        )
    end)
end

-- a contract that knows no grammar: one tree of two checks and a group, a text for each state of it, and a log
local function recorder()
    local log = { ops = {}, checked = {}, issues = {} }
    local function check(id, key)
        return { id = id, kind = "check", negated = false, key = key, name = { namespace = key }, op = ">", value = "1" }
    end
    log.tree = {
        state = 0,
        nextId = 7,
        root = {
            id = 1,
            kind = "group",
            items = {
                check(2, "k"),
                {
                    id = 3,
                    kind = "group",
                    any = true,
                    items = { check(4, "k"), { id = 5, kind = "check", raw = "r" } },
                },
                check(6, "k"),
            },
        },
    }
    local C = {
        NAMES = { k = { type = "number" } },
        RESOURCE = {},
        OPERATORS = { { symbol = ">", compare = true }, { symbol = "!", prefix = true, result = "bool" } },
        Tokenize = function()
            return { { from = 1, to = 1 } }
        end,
        Parse = function(text)
            log.parsed = text
            return text ~= "broken" and log.tree or nil
        end,
        Render = function(tree, id)
            local own = { "", "k>1", "", "k>1", "r", "k>1" } -- a node's text holds its words
            return id and "<" .. id .. " " .. own[id] .. ">" or "<state " .. tree.state .. ">"
        end,
        Apply = function(tree, op)
            log.ops[#log.ops + 1] = op
            if log.refuse then
                return tree, log.refuse
            end
            return { state = tree.state + 1, nextId = tree.nextId, root = tree.root }
        end,
        Check = function(what, restrict, names, now)
            log.checked = { what, restrict, names, now }
            return log.issues, log.kind or "bool"
        end,
        Fold = function(_, values)
            log.folded = values
            return { [1] = values[2], [2] = values[2] }
        end,
    }
    log.contract = {
        Condition = C,
        Docs = {
            NS = {},
            OP = { [">"] = { label = "<more>" } },
            RESOURCE = {},
            Describe = function()
                return { { id = 1, depth = 0, group = true, text = "<all>" }, { id = 2, depth = 1, text = "<k>" } }
            end,
            IssueText = function(i)
                return "<" .. i.code .. ">"
            end,
        },
    }
    return log
end

local function model(vm)
    local function open(more)
        local E, log = load(), recorder()
        local i = input(E, { contract = log.contract, text = "typed" })
        for k, v in pairs(more or {}) do
            i[k] = v
        end
        return E.ConditionModel.New(i), log, i
    end

    it("opens by the contract's Parse and Check, and hands back the text it was given (V1, V66)" .. vm, function()
        local restrict = { resultType = "number" }
        local m, log, i = open({ restrict = restrict })
        assert.are.equal("typed", log.parsed)
        assert.are.equal(log.tree, log.checked[1])
        assert.are.equal(restrict, log.checked[2])
        assert.are.equal(i.names, log.checked[3])
        assert.are.same({ text = "typed", issues = {}, changed = false }, m:Result())
        assert.are.equal("typed", i.text)
        assert.is_false(pcall(function()
            i.contract = nil
            load().ConditionModel.New(i)
        end))
    end)

    it("each call is one edit of the contract's, and the text is what it renders" .. vm, function()
        for _, case in ipairs({
            { { kind = "delete", id = 2 }, "Delete", 2 },
            { { kind = "move_up", id = 6 }, "Move", 6, "up" },
            { { kind = "move_down", id = 2 }, "Move", 2, "down" },
            { { kind = "move_into", id = 4, into = 1, index = 3 }, "Move", 4, "out" },
            { { kind = "move_into", id = 2, into = 3 }, "MoveInto", 2, 3 },
            { { kind = "any", id = 3, any = false }, "SetAny", 3, false },
            { { kind = "not", id = 3, negated = true }, "SetNot", 3, true },
            { { kind = "add_check", id = 1, check = { key = "c" } }, "AddCheck", 1, { key = "c" } },
            { { kind = "add_check", id = 3, index = 2, check = { key = "c" } }, "AddCheck", 4, { key = "c" } },
            { { kind = "add_group", id = 1, index = 1, check = { key = "c" } }, "AddGroup", 1, { key = "c" }, 1 },
            { { kind = "add_check", id = 1, index = 3, check = { raw = "<3 >" } }, "Duplicate", 3 },
            { { kind = "edit", id = 2, check = { key = "k", op = ">", value = "9" } }, "SetValue", 2, "9" },
            { { kind = "edit", id = 2, check = { key = "k" } }, "SetOperator", 2, "" },
            { { kind = "edit", id = 5, check = { raw = "s" } }, "SetRaw", 5, "s" },
            { { kind = "mend", id = 2 }, "Fix", { code = "x", id = 2, fix = "mend" } },
        }) do
            local m, log = open()
            assert.is_true(m[case[2]](m, case[3], case[4], case[5]), case[2])
            assert.are.same({ case[1] }, log.ops)
            assert.are.equal("<state 1>", m.text)
            assert.is_true(m.changed)
            assert.are.equal(1, log.checked[1].state)
        end
        -- nothing to do, or no such row: no edit
        local m, log = open()
        assert.is_false(m:SetValue(2, "1"))
        assert.is_false(m:SetRaw(5, "r"))
        assert.is_false(m:SetOperator(2, ">"))
        assert.is_false(m:SetValue(5, "2"))
        assert.is_false(m:Move(2, "out"))
        assert.is_false(m:Fix({ code = "x", id = 2 }))
        for _, call in ipairs({
            "AddCheck",
            "AddGroup",
            "Delete",
            "Move",
            "SetAny",
            "SetNot",
            "Duplicate",
            "SetValue",
            "SetRaw",
            "SetOperator",
            "SetCategory",
            "SetName",
            "SetProperty",
        }) do
            assert.is_false(m[call](m, 99, "x"), call)
            assert.is_false(m[call](m, nil, "x"), call) -- nothing is picked: never the whole condition
        end
        assert.is_false(m:MoveInto(nil, 1))
        assert.is_false(m:MoveInto(2, nil))
        assert.are.same({}, log.ops)
        assert.are.equal("typed", m.text)
    end)

    it("Accept: any error closes it, with the first one's line; warnings do not (V16)" .. vm, function()
        local m, log = open()
        log.issues = { { severity = "warning", code = "w", id = 2 }, { severity = "error", code = "e", id = 2 } }
        m:SetNot(1, true)
        assert.are.same({ false, "<e>", 1, 1 }, { m.accept, m.reason, m.errors, m.warnings })
        assert.are.equal("error", m:Rows()[2].marker)
        log.issues = { { severity = "warning", code = "w", id = 2 } }
        m:SetNot(1, true)
        assert.are.same({ true, 0, 1 }, { m.accept, m.errors, m.warnings })
        assert.is_nil(m.reason)
        assert.are.equal("warning", m:Rows()[2].marker)
        log.issues = { { severity = "error", code = "e", id = 2 }, { severity = "warning", code = "w", id = 2 } }
        m:SetNot(1, true)
        assert.are.equal("error", m:Rows()[2].marker) -- in either order
        log.issues = {}
        m:SetNot(1, true)
        -- an edit the contract refuses changes nothing but its row's draft
        log.refuse = { { severity = "error", code = "half", from = 1, to = 1 } }
        local text = m.text
        assert.is_false(m:SetValue(2, "9+"))
        assert.are.same({ false, "<half>", text }, { m.accept, m.reason, m.text })
        assert.are.equal("9+", m:Rows()[2].draft.text)
        assert.are.same({ 1, 0 }, { m.errors, #m.issues }) -- a draft's issue is its row's
        log.refuse = { { severity = "warning", code = "w" }, { severity = "error", code = "half" } }
        assert.is_false(m:SetValue(2, "9+"))
        assert.are.same({ false, "<half>" }, { m.accept, m.reason }) -- the error's line, not a warning's before it
        assert.is_true(m:SetView("text")) -- the whole text, without the draft
        assert.is_true(m.accept)
        assert.is_true(m:SetView("checks"))
        assert.is_false(m.accept)
    end)

    it("the values now are the caller's, copied; without a caller there are none" .. vm, function()
        local given, asked = { ["<2 k>1>"] = true, k = 5, typed = 3 }, nil
        local m, log = open({
            restrict = { resultType = "number" },
            evaluate = function(texts)
                asked = texts
                return given
            end,
        })
        log.kind = "number"
        assert.is_nil(asked) -- only when it is told to
        assert.is_true(m:Evaluate())
        assert.are.same({ "typed", "<2 k>1>", "k", "<4 k>1>", "<5 r>", "r", "<6 k>1>" }, asked)
        assert.are.equal(3, log.checked[4]) -- the whole one's, for the range
        assert.are.same({ 5, true }, { m:Rows()[2].now, m:Rows()[2].pass })
        assert.are.same({ [2] = true }, log.folded)
        assert.are.same({ "<result>", 3 }, { m:Total() })
        for k in pairs(given) do
            given[k] = nil
        end
        assert.are.equal(5, m:Rows()[2].now)
        assert.is_true(m:Evaluate())
        assert.is_nil(m:Rows()[2].now)
        assert.is_nil(m:Rows()[2].pass)
        m = open({ evaluate = noop }) -- a caller without an answer
        assert.is_false(m:Evaluate())
        m = open()
        assert.is_false(m:Evaluate())
        assert.are.same({ "<result>" }, { m:Total() })
    end)

    it("asks for the sentences once for each condition, and then only for marks and values" .. vm, function()
        local given = { ["<2 k>1>"] = true, k = 5 }
        local m, log = open({
            evaluate = function()
                return given
            end,
        })
        local describe_, told = log.contract.Docs.Describe, 0
        log.contract.Docs.Describe = function(...)
            told = told + 1
            return describe_(...)
        end
        m:Evaluate()
        assert.are.same({ true, 5 }, { m:Summary()[2].pass, m:Summary()[2].now })
        given["<2 k>1>"], given.k = false, nil
        assert.is_true(m:Evaluate())
        assert.are.same({ false, nil }, { m:Summary()[2].pass, m:Summary()[2].now })
        assert.is_nil(m:Summary()[2].now)
        assert.are.equal(1, told)
        m:SetNot(1, true)
        m:Summary()
        assert.are.equal(2, told)
    end)

    it("a text with an error is only text" .. vm, function()
        local m, log = open({ text = "broken" })
        assert.are.equal("text", m.view)
        assert.are.equal("broken", log.checked[1])
        assert.are.same({ {}, {} }, { m:Rows(), m:Summary() })
        for _, call in ipairs({ "Delete", "Duplicate", "SetNot", "AddCheck" }) do
            assert.is_false(m[call](m, 1, true), call)
        end
        assert.is_false(m:SetView("checks"))
        assert.is_true(m:SetText("whole"))
        assert.is_true(m:SetView("checks"))
        assert.are.equal("whole", m:Result().text)
    end)
end

local function body(vm)
    common(vm)
    model(vm)
end

describe("Edit Conditions, alone", function()
    body("")
end)
describe("Edit Conditions, alone", function()
    body(" #puc")
end)
