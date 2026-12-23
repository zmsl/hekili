-- tests/Forever/apl_edit_priority_spec.lua (L2409 lane E3M, code design 2.6; matrix V1, V66): Edit Priority's model
-- (src/Hekili/UI/Kit/AplEditor/PriorityModel.lua), loaded alone: no addon, no client, a contract that only writes down what it is
-- given. The rules on real lists: apl_edit_priority_real_spec.lua. Both VMs (#puc).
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

local function load()
    local ns = {}
    for _, file in ipairs({ "Common.lua", "ConditionModel.lua", "EntryModel.lua", "PriorityModel.lua" }) do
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
    return ns.AplEditor
end

-- "ew" / "we": an error and a warning, in that order
local MIXED = {
    ew = {
        { severity = "error", code = "e", from = 1, to = 1 },
        { severity = "warning", code = "w", from = 2, to = 2 },
    },
    we = {
        { severity = "warning", code = "w", from = 1, to = 1 },
        { severity = "error", code = "e", from = 2, to = 2 },
    },
}

local function noop() end

local function open(lists, more)
    local E, C = load(), {}
    for _, f in ipairs({ "Tokenize", "Parse", "Render", "Apply", "Fold" }) do
        C[f] = noop
    end
    function C.Check(text)
        return MIXED[text]
            or (text == "bad" or text == "worse") and { { severity = "error", code = "e", from = 1, to = 3 } }
            or {}
    end
    local strings = {}
    for _, key in ipairs(E.STRINGS) do
        strings[key] = "<" .. key .. ">"
    end
    local input = {
        title = "T",
        lists = lists,
        contract = {
            Condition = C,
            Docs = {
                KEY = {},
                Describe = noop,
                IssueText = function(i)
                    return "<" .. i.code .. " " .. i.list .. " " .. tostring(i.index) .. ">"
                end,
            },
            KEYS = { list_name = { types = { call = true } }, when = { control = "cond" } },
            TYPES = { { key = "call" }, { key = "act" } },
            TypeOf = function(e)
                return e.action == "call" and "call" or "act"
            end,
            FieldsFor = function()
                return { "when" }
            end,
            RestrictFor = noop,
            Normalize = noop,
            ToStored = function(_, v)
                return v
            end,
            Declares = noop,
            NAMES = {},
            NameFault = noop,
            ConditionOf = noop,
            CaptionLong = noop,
            ToBox = function(_, v)
                return v
            end,
            FromBox = function(_, s)
                return s
            end,
            TargetIssues = noop,
            Uncomment = function(v)
                return v
            end,
            Packed = function(v)
                return v
            end,
            LineText = function(e)
                return e.action .. (e.enabled == false and ",enabled=0" or "")
            end,
            Unparse = function(l, order)
                local out = {}
                for _, name in ipairs(order) do
                    for _, e in ipairs(l[name]) do
                        out[#out + 1] = name .. ":" .. e.action
                    end
                end
                return table.concat(out, " ")
            end,
        },
        names = { get = noop, groups = noop },
        strings = strings,
        pack = {},
        onAccept = noop,
        onCancel = noop,
    }
    for k, v in pairs(more or {}) do
        input[k] = v
    end
    return E.PriorityModel.New(input), input, E
end

local function body(vm)
    it("opens on a copy; the text is the contract's, in the caller's order (V1, V66)" .. vm, function()
        local a, b, c = { action = "x" }, { action = "y", when = "bad" }, { action = "z" }
        local lists =
            { default = { a, b }, zed = { c }, precombat = { { action = "p" } }, alone = { { action = "q" } } }
        local m =
            open(lists, { order = { "zed", "nothing", "zed", "precombat" }, select = { list = "default", index = 2 } })
        assert.are.equal("zed:z precombat:p default:x default:y alone:q", m.text) -- none left out, none twice
        assert.are.same({ "default", false, true }, { m.list, m.changed, m.accept }) -- the error was there: a warning
        assert.are.equal("warning", m:Rows()[2].marker)
        assert.is_true(
            m:Replace(m.selected, { entry = { action = "y", when = "worse" }, changed = { when = true }, notes = {} })
        )
        assert.is_false(m.accept)
        assert.are.equal("<e default 2>", m.reason)
        assert.are.equal("error", m:Rows()[2].marker)
        assert.are.equal(m.selected, m:Rows()[2].id)
        assert.is_true(m:SetEnabled(m.selected, false))
        assert.is_true(m:Move(m.selected, "up"))
        assert.are.equal("<e default 1>", m.reason)
        assert.is_true(m:Delete(m.selected))
        assert.is_true(m.accept)
        assert.are.same({ action = "y", when = "bad" }, b)
        assert.are.equal(b, lists.default[2])
        assert.are.equal("default:x alone:q precombat:p zed:z", open(lists):Result().text:gsub(" default:y", ""), nil)
    end)

    it("a delete picks what takes the entry's place; the ends of a list say where an entry can move" .. vm, function()
        local m = open({ default = { { action = "x" }, { action = "y" }, { action = "z" }, { action = "w" } } })
        local function rows()
            local out = {}
            for i, r in ipairs(m:Rows()) do
                out[i] = r.text
                    .. (r.up and " up" or "")
                    .. (r.down and " down" or "")
                    .. (r.id == m.selected and "*" or "")
            end
            return table.concat(out, ", ")
        end
        assert.are.equal("x down*, y up down, z up down, w up", rows())
        assert.is_true(m:Delete(m:Rows()[2].id))
        assert.are.equal("x down, z up down*, w up", rows())
        assert.is_true(m:Delete(m:Rows()[3].id))
        assert.are.equal("x down, z up*", rows())
        assert.is_true(m:Delete(m.selected))
        assert.are.equal("x*", rows())
    end)

    it("a warning beside an error hides it nowhere; a comment lost once stays told" .. vm, function()
        local m = open({ default = { { action = "x" }, { action = "y" } } })
        local id = m:Rows()[2].id
        local function put(when, gone)
            local notes = { gone and { code = "comment", key = gone, gone = true } or nil }
            m:Replace(id, { entry = { action = "y", when = when }, changed = { when = true }, notes = notes })
        end
        for when in pairs(MIXED) do
            put(when)
            assert.are.equal("error", m:Rows()[2].marker, when)
            assert.are.equal("error", m:Lists()[1].marker, when)
            assert.are.equal(2, #m:Rows()[2].issues)
            assert.is_nil(m:Rows()[1].marker)
        end
        put("a", "when")
        put("b", "other")
        put("c")
        assert.are.same({
            { code = "comment", list = "default", index = 2, key = "when", gone = true },
            { code = "comment", list = "default", index = 2, key = "other", gone = true },
        }, m.notes)
    end)

    it("an old error is one of its option, code and value; a list that comes in empty is told once" .. vm, function()
        local lists = { default = { { action = "x", when = "bad" } }, none = {} }
        local m, input = open(lists, {
            parseText = function()
                return lists
            end,
        })
        assert.is_true(m.accept)
        assert.is_true(m:SetText("a"))
        assert.are.same({ { code = "empty_list", list = "none" } }, m.notes)
        input.contract.Condition.Check = function()
            return { { severity = "error", code = "other", from = 1, to = 1 } }
        end
        assert.is_true(m:SetText("b"))
        assert.is_false(m.accept)
    end)

    it("the values now of an entry are asked where it stood when the priority was opened" .. vm, function()
        local asked = {}
        local m = open({ default = { { action = "x" }, { action = "y" } } }, {
            evaluate = function(texts, key, list, index)
                asked[#asked + 1] = { texts, key, list, index }
                return {}
            end,
        })
        local id = m:Rows()[2].id
        assert.is_true(m:Move(id, "up"))
        m:EntryInput(id).evaluate("t", "k")
        assert.are.same({ { "t", "k", "default", 2 } }, asked)
        assert.is_true(m:Duplicate(id)) -- the same text, until it is edited
        m:EntryInput(m.selected).evaluate("t")
        assert.are.same({ "t", nil, "default", 2 }, asked[2])
        assert.is_nil(m:EntryInput().evaluate)
        -- another ability: the saved entry's values are not its own
        assert.is_true(m:Replace(id, { entry = { action = "z" }, changed = { action = true }, notes = {} }))
        assert.is_nil(m:EntryInput(id).evaluate)
        assert.is_true(m:Replace(id, { entry = { action = "y" }, changed = { action = true }, notes = {} }))
        assert.is_function(m:EntryInput(id).evaluate)
        assert.is_nil(m:EntryInput(id).onAccept)
        assert.are.same({ enabled = true }, m:EntryInput().entry)
    end)

    it("names what the input lacks" .. vm, function()
        local _, input, E = open({})
        input.contract.Unparse = nil
        local ok, err = pcall(E.PriorityModel.New, input)
        assert.are.same({ false, "APL editor input: contract.Unparse must be a function, not nil" }, { ok, err })
    end)
end

describe("Edit Priority, alone", function()
    body("")
end)
describe("Edit Priority, alone", function()
    body(" #puc")
end)
