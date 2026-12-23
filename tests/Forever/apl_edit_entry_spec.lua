-- tests/Forever/apl_edit_entry_spec.lua (L2409 lane E2M, code design 2.6, 3; matrix V1, V20, V66): Edit Entry's model
-- (src/Hekili/UI/Kit/AplEditor/EntryModel.lua) and what it shares with Edit Priority (Common.lua), loaded alone: no addon, no client,
-- a contract of a few made-up options that records what it is asked. Real entries: apl_edit_entry_real_spec.lua. Both VMs (#puc).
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
-- the client has it; the contract calls it too
string.trim = string.trim -- luacheck: ignore 122
    or function(s)
        return (s:gsub("^%s*(.-)%s*$", "%1"))
    end

local function load()
    local ns = {}
    for _, file in ipairs({ "Common.lua", "ConditionModel.lua", "EntryModel.lua" }) do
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

-- a grammar of its own: the types "use", "say" (named by `who`) and "locked"; the text is the keys in order
local function contract(log)
    local C = {}
    for _, f in ipairs({ "Tokenize", "Parse", "Render", "Apply", "Fold" }) do
        C[f] = noop
    end
    function C.Check(text, restrict, names)
        log.checked[#log.checked + 1] = { text, restrict, names }
        return MIXED[text] or text == "bad" and { { severity = "error", code = "e", from = 1, to = 3 } } or {}, "bool"
    end
    local KEYS = {
        action = { types = { use = true }, section = "action", control = "select", pick = "ability" },
        who = { types = { say = true }, section = "action", control = "select", pick = "aura", compile = "raw" },
        enabled = { types = "all", section = "action", control = "toggle" },
        when = { types = "all", section = "conditions", control = "cond", compile = "bool" },
        loud = { types = { use = true }, section = "modifiers", control = "toggle", compile = "raw", off = 0 },
        limit = { types = { use = true }, section = "modifiers", control = "expr", parent = "loud", compile = "raw" },
    }
    local Docs = { KEY = {}, TYPE = {}, Describe = noop }
    for key in pairs(KEYS) do
        Docs.KEY[key] = { label = "<" .. key .. ">", tip = key .. "?", category = "<c>" }
    end
    for _, t in ipairs({ "use", "say", "locked" }) do
        Docs.TYPE[t] = { label = "<" .. t .. ">", info = t .. "?" }
    end
    function Docs.IssueText(i)
        return "<" .. i.code .. " " .. i.key .. ">"
    end
    return {
        Condition = C,
        Docs = Docs,
        KEYS = KEYS,
        TYPES = { { key = "use" }, { key = "say", name = "who" }, { key = "locked", readOnly = true } },
        TypeOf = function(e)
            return (e.action == "say" or e.action == "locked") and e.action or "use"
        end,
        FieldsFor = function(t)
            local out = {}
            for _, key in ipairs({ "action", "enabled", "who", "when", "limit", "loud" }) do
                local types = KEYS[key].types
                if key == "enabled" or t ~= "locked" and (types == "all" or types[t]) then
                    out[#out + 1] = key
                end
            end
            return out
        end,
        RestrictFor = function(key, e)
            return key == "limit" and { of = e } or nil
        end,
        Normalize = function(e)
            log.normalized[#log.normalized + 1] = next(e)
            if e.loud == true then
                e.loud = 1
            end
        end,
        ToStored = function(_, v)
            return "s:" .. v
        end,
        LineText = function(e)
            local keys, out = {}, {}
            for k in pairs(e) do
                keys[#keys + 1] = k
            end
            table.sort(keys)
            for _, k in ipairs(keys) do
                out[#out + 1] = k .. "=" .. tostring(e[k])
            end
            return table.concat(out, ",")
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
        Uncomment = function(s)
            return s
        end,
    }
end

local function open(entry, more)
    local E, log = load(), { checked = {}, normalized = {} }
    local strings = {}
    for _, key in ipairs(E.STRINGS) do
        strings[key] = "<" .. key .. ">"
    end
    local input = {
        title = "T",
        entry = entry,
        contract = contract(log),
        names = {
            get = function(kind, key)
                return key ~= "nobody" and { kind = kind, key = key } or nil
            end,
            groups = noop,
        },
        strings = strings,
        pack = {},
        onAccept = noop,
        onCancel = noop,
    }
    for k, v in pairs(more or {}) do
        input[k] = v
    end
    return E.EntryModel.New(input), log, input, E
end

local function body(vm)
    it("opens on a copy, and hands back what it was given (V1)" .. vm, function()
        local entry = { action = "slam", when = "x", odd = 5 }
        local m, log, input = open(entry)
        assert.are.equal("use", m.type)
        assert.are.equal("action=s:slam,odd=5,when=s:x", m.text) -- the stored form, as the line writer reads it
        local r = m:Result()
        assert.are.same({ {}, m.text, {}, {} }, { r.changed, r.text, r.issues, r.notes })
        assert.are.same(entry, r.entry)
        assert.are_not.equal(entry, r.entry)
        assert.are.same({}, log.normalized) -- what nobody edits is not touched
        assert.is_false(m.changed)
        assert.is_true(m.accept)
        r.entry.action = "mine"
        assert.are.equal("slam", m:Result().entry.action)
        assert.is_true(m:Set("when", "y"))
        assert.are.equal("x", input.entry.when)
        assert.are.equal("x", entry.when)
    end)

    it("names what the input or the contract lacks" .. vm, function()
        local _, _, input, E = open({})
        for want, change in pairs({
            ["entry must be a table, not nil"] = function(i)
                i.entry = nil
            end,
            ["there is no text"] = function(i)
                i.text = "a"
            end,
            ["contract.LineText must be a function, not nil"] = function(i)
                i.contract.LineText = nil
            end,
        }) do
            local i = {}
            for k, v in pairs(input) do
                i[k] = v
            end
            i.contract = contract({ checked = {}, normalized = {} })
            change(i)
            local ok, err = pcall(E.EntryModel.New, i)
            assert.are.same({ false, "APL editor input: " .. want }, { ok, err })
        end
    end)

    it("the issues are the contract's, each with its option; the first error closes Accept" .. vm, function()
        local m, log, input = open({ action = "slam", when = "bad", limit = "5", loud = 1 })
        assert.are.same(
            { "bad", "5" },
            { log.checked[1][1], log.checked[2][1] } -- in the contract's order of the fields
        )
        assert.is_nil(log.checked[1][2])
        assert.are.equal("5", log.checked[2][2].of.limit)
        assert.are.equal(input.names, log.checked[1][3])
        assert.are.same({ false, "<e when>", 1, 0 }, { m.accept, m.reason, m.errors, m.warnings })
        assert.are.equal("error", m:Fields("conditions")[1].marker)
        for when in pairs(MIXED) do -- a warning beside an error does not hide it
            assert.is_true(m:Set("when", when))
            assert.are.equal("error", m:Fields("conditions")[1].marker, when)
        end
        assert.is_true(m:Set("when", "good"))
        assert.are.same({ true, 0 }, { m.accept, m.errors })
        assert.is_true(m:Set("action", "nobody"))
        assert.are.same({ true, 0, 1 }, { m.accept, m.errors, m.warnings })
        assert.are.same({ name = "nobody" }, m.issues[1].args)
        assert.is_true(m:Set("action", ""))
        assert.are.same({ false, "<missing_value action>" }, { m.accept, m.reason })
    end)

    it("the fields and types are the contract's rows" .. vm, function()
        local m = open({ action = "slam", loud = 1 })
        local types = m:Types()
        assert.are.same({ { key = "use", text = "<use>", info = "use?" }, "say" }, { types[1], types[2].key })
        assert.is_nil(types[3]) -- nothing becomes a type nobody can edit
        local f = m:Fields("action")
        assert.are.same({ "action", "enabled" }, { f[1].key, f[2].key })
        assert.are.same({ "slam", "ability", "slam" }, { f[1].value, f[1].pick, f[1].item.key })
        local g = m:Modifiers()
        assert.are.same({ "<c>", "loud", true }, { g[1].label, g[1].items[1].key, g[1].items[1].value })
        assert.are.equal("limit", g[1].items[1].children[1].key)
        assert.is_false(m:Set("who", "x")) -- not this type's
        assert.is_true(m:SetType("say"))
        assert.are.equal("who", m:Fields("action")[1].key)
        assert.is_false(m:SetType("locked"))
        assert.is_false(m:SetType("say"))
    end)
end

describe("Edit Entry, alone", function()
    body("")
end)
describe("Edit Entry, alone", function()
    body(" #puc")
end)
