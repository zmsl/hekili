-- tests/Forever/apl_edit_conditions_spec.lua (L2409 lane E1M, code design 2.6, 3; matrix V1, V2, V13, V15, V16, V66): the
-- editors' shared part (src/Hekili/UI/Kit/AplEditor/Common.lua) and Edit Conditions' model (ConditionModel.lua), loaded
-- alone: no addon, no client, a contract that only records what it is asked and answers what the test says. What the model
-- makes of real conditions: apl_edit_conditions_real_spec.lua. Both VMs (#puc).
local DIR = "src/Hekili/UI/Kit/AplEditor/"
local SAFE = { pairs = pairs, ipairs = ipairs, type = type, error = error, table = table, tostring = tostring }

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

local function body(vm)
    common(vm)
end

describe("Edit Conditions, alone", function()
    body("")
end)
describe("Edit Conditions, alone", function()
    body(" #puc")
end)
