-- tests/Forever/apl_edit_priority_real_spec.lua (L2409 lane E3M, code design 2.6, 8; research 5.2; matrix V25, V62): Edit Priority's
-- model (src/Hekili/UI/Kit/AplEditor/PriorityModel.lua) over the real contract and the real importer.
--   * rules 1a to 1e, on small lists made here;
--   * every shipped priority, as the game opens it: accepted unedited its text is the contract's own for those lists (which
--     apl_make_pack_spec holds equal to make_pack's), and importing it gives the same lists again and again;
--   * seeded random edits: the text imports to the lists the model shows, and a second import changes nothing.
-- APL_VARIANTS_SCALE multiplies the seeded count for the runner tier. Both VMs (#puc), the shipped priorities on LuaJIT alone.
local G = require("Forever.helpers.apl_golden")

local SCALE = tonumber(os.getenv("APL_VARIANTS_SCALE") or "") or 1
local ROUNDS = 60 * SCALE

local worlds = {}
local function world(class)
    worlds[class] = worlds[class] or G.boot(class)
    return worlds[class]
end
local function import(H, text)
    return (H.Hekili:ImportSimcAPL(nil, nil, text))
end
local function dump(lists)
    return table.concat(G.serialize("l", lists), "\n")
end
local function noop() end

-- lists between the saved form and the editors' (the adapter's part, code design 3.2)
local function convert(v, how, key)
    if type(v) ~= "table" then
        return how(key, v)
    end
    local out = {}
    for k, x in pairs(v) do
        out[k] = convert(x, how, k)
    end
    return out
end

local STRINGS = setmetatable({}, {
    __index = function(_, k)
        return k
    end,
})
local NAMES = {
    get = function(kind, key)
        return kind ~= "list" and kind ~= "variable" and key ~= "nobody" and { kind = kind, key = key } or nil
    end,
    groups = function()
        return {}
    end,
}

local function call(name, more)
    local e = { action = "call_action_list", list_name = name, enabled = true }
    for k, v in pairs(more or {}) do
        e[k] = v
    end
    return e
end
local function act(action, criteria)
    return { action = action, criteria = criteria, enabled = true }
end

local function open(lists, more)
    local H = world("WARRIOR")
    local input = {
        title = "T",
        lists = lists,
        contract = H.ns.Apl,
        names = NAMES,
        strings = STRINGS,
        pack = {},
        onAccept = noop,
        onCancel = noop,
    }
    for k, v in pairs(more or {}) do
        input[k] = v
    end
    return H.ns.AplEditor.PriorityModel.New(input), H
end
-- the lists as "name: line / line; ..."
local function outline(m)
    local out = {}
    for _, l in ipairs(m:Lists()) do
        local lines = {}
        m:ShowList(l.key)
        for _, r in ipairs(m:Rows()) do
            lines[#lines + 1] = r.text
        end
        out[#out + 1] = l.key .. ": " .. table.concat(lines, " / ")
    end
    return table.concat(out, "; ")
end
local function id(m, list, index)
    local shown, picked = m.list, m.selected
    m:ShowList(list)
    local row = m:Rows()[index]
    m.list, m.selected = shown, picked
    return row.id
end
-- the picked entry's place
local function place(m)
    return (select(3, m:Find(m.selected)))
end
local function told(m)
    local out = {}
    for _, i in ipairs(m.issues) do
        out[#out + 1] = m.Apl.Docs.IssueText(i)
    end
    return table.concat(out, " ")
end
local WAIT = "wait,enabled=0"
-- Edit Entry on the entry `row` (nil: a new one): fn edits, Accept, back into the priority; Edit Entry's model
local function edit(m, H, row, fn)
    local i = m:EntryInput(row)
    i.title, i.onAccept, i.onCancel = "T", noop, noop
    local e = H.ns.AplEditor.EntryModel.New(i)
    fn(e)
    local done = row and m:Replace(row, e:Result()) or not row and m:Add(e:Result())
    return e, done
end
-- the caller's importer as parseText
local function reader(H)
    return function(text)
        return convert(import(H, text), H.ns.Apl.ToText)
    end
end

local function examples(vm)
    it("1a: an empty default or precombat is a switched-off Wait, as Import makes it" .. vm, function()
        local m, H = open({ default = { act("slam"), act("cleave") }, precombat = {}, gone = {} })
        assert.are.equal("default: slam / cleave; precombat: " .. WAIT, outline(m))
        assert.are.same({ { code = "empty_list", list = "gone" } }, m.notes) -- Import has no list without an entry
        assert.is_false(m.changed)
        assert.are.equal(dump(import(H, "actions=slam\nactions+=/cleave")), dump(import(H, m.text)))
        m:ShowList("precombat")
        local wait = m:Rows()[1]
        assert.are.same({ true, false, false }, { wait.placeholder, wait.delete, wait.enabled })
        assert.is_false(m:Delete(wait.id))
        assert.is_false(m:Duplicate(wait.id))
        assert.is_false(m:MoveTo(wait.id, "default"))
        assert.is_nil(m:Targets(wait.id))
        assert.is_true(m:MoveTo(id(m, "default", 1), "precombat"))
        assert.are.equal("precombat", m.list)
        assert.is_false(m:Rows()[1].placeholder)
        assert.is_true(m:Delete(wait.id)) -- beside another entry it is only a Wait
        assert.is_true(m:Delete(id(m, "default", 1)))
        assert.are.equal("default: " .. WAIT .. "; precombat: slam", outline(m))
        assert.are.equal(dump(import(H, "actions.precombat=slam")), dump(import(H, m.text)))
        assert.are.equal("default: " .. WAIT .. "; precombat: " .. WAIT, outline((open({}))))
        assert.is_not_nil(m:Find(m.selected))
    end)

    it("opens on the picked entry; when its list is not there, on the first entry of the first list" .. vm, function()
        local lists = { default = { act("slam"), act("cleave") }, aoe = { act("execute"), act("whirlwind") } }
        local function picked(select)
            local m = open(lists, { select = select })
            return m.list .. " " .. place(m)
        end
        assert.are.equal("aoe 2", picked({ list = "aoe", index = 2 }))
        assert.are.equal("aoe 1", picked({ list = "aoe", index = 9 }))
        assert.are.equal("default 1", picked({ list = "gone", index = 2 }))
        assert.are.equal("default 1", picked(nil))
    end)

    it("a list nobody runs goes with its last entry; one of switched-off entries stays (1e)" .. vm, function()
        local m = open({ default = { act("slam") }, aoe = { act("cleave"), act("slam") } })
        assert.are.equal("No entry runs the action list aoe.", told(m))
        assert.is_true(m.accept)
        assert.is_true(m:SetEnabled(id(m, "aoe", 1), false))
        assert.is_true(m:SetEnabled(id(m, "aoe", 2), false))
        assert.is_false(m:SetEnabled(id(m, "aoe", 2), false))
        assert.is_not_nil(m.text:find("actions.aoe=cleave,enabled=0\nactions.aoe+=/slam,enabled=0\n", 1, true))
        assert.are.equal(2, m:Lists()[2].count)
        assert.is_true(m:Delete(id(m, "aoe", 1)))
        assert.is_true(m:MoveTo(id(m, "aoe", 1), "default"))
        assert.are.equal("default: slam / slam,enabled=0; precombat: " .. WAIT, outline(m))
        assert.are.equal("", told(m))
    end)

    it("1b: the last entry of a list others run is a question first" .. vm, function()
        local function lists()
            return {
                default = { act("slam"), call("mid", { criteria = "rage>5" }), call("solo") },
                precombat = { act("bloodrage") },
                mid = { act("cleave"), call("aoe") },
                only = { call("aoe", { enabled = false }) },
                aoe = { act("whirlwind") },
                solo = { act("execute") },
                windows = { { action = "window", window_name = "w", duration = "5", enabled = true } },
            }
        end
        local m, H = open(lists())
        local before, picked = m.text, m.selected
        local ok, ask = m:Delete(id(m, "aoe", 1))
        assert.is_false(ok)
        assert.are.equal("aoe", ask.list)
        assert.are.same({ "mid", 2, "only", 1 }, {
            ask.calls[1].list,
            ask.calls[1].index,
            ask.calls[2].list,
            ask.calls[2].index,
        })
        assert.are.same({ "precombat", "solo" }, ask.instead) -- not its callers, nor theirs, nor the window declarations
        assert.are.same({ "only" }, ask.gone)
        assert.are.same({ before, picked, false }, { m.text, m.selected, m.changed })
        assert.is_false((m:Delete(id(m, "aoe", 1), "mid")))
        assert.are.equal(before, m.text)
        -- the calls run another list
        assert.is_true(m:Delete(id(m, "aoe", 1), "solo"))
        assert.are.equal(
            "default: slam / call_action_list,name=mid,if=rage>5 / call_action_list,name=solo; mid: cleave / "
                .. "call_action_list,name=solo; only: call_action_list,name=solo,enabled=0; precombat: bloodrage; "
                .. "solo: execute; windows: window,name=w,duration=5",
            outline(m)
        )
        assert.are.equal("No entry runs the action list only.", told(m))
        -- the calls go, and what held nothing else with them
        m = open(lists())
        assert.is_true(m:Delete(id(m, "aoe", 1), "delete"))
        assert.are.equal(
            "default: slam / call_action_list,name=mid,if=rage>5 / call_action_list,name=solo; mid: cleave; "
                .. "precombat: bloodrage; solo: execute; windows: window,name=w,duration=5",
            outline(m)
        )
        assert.are.equal("", told(m))
        assert.is_true(m:Find(m.selected) ~= nil)
        -- moved: the list it went to is offered first, a new one too
        m = open(lists())
        ok, ask = m:MoveTo(id(m, "aoe", 1), "solo")
        assert.is_false(ok)
        assert.are.same({ "solo", "precombat" }, ask.instead)
        ok, ask = m:MoveToNew(id(m, "aoe", 1), "sweep")
        assert.is_false(ok)
        assert.are.equal("sweep", ask.instead[1])
        assert.are.equal(before, m.text)
        assert.is_true(m:MoveToNew(id(m, "aoe", 1), "sweep", "sweep"))
        assert.is_nil(m.text:find("aoe", 1, true))
        assert.is_nil(told(m):find("sweep", 1, true))
        assert.are.equal(dump(import(H, m.text)), dump(import(H, H.ns.Apl.Unparse(import(H, m.text)))))
        -- the caller is a root's only entry: that root is empty then
        m = open({ default = { call("aoe") }, aoe = { act("slam") } })
        ok, ask = m:Delete(id(m, "aoe", 1))
        assert.are.same({ false, {}, { "precombat" } }, { ok, ask.gone, ask.instead })
        assert.is_true(m:Delete(id(m, "aoe", 1), "delete"))
        assert.are.equal("default: " .. WAIT .. "; precombat: " .. WAIT, outline(m))
        -- a caller's caller, with nothing else going
        m = open({ default = { call("mid") }, mid = { act("slam"), call("aoe") }, aoe = { act("slam") } })
        ok, ask = m:Delete(id(m, "aoe", 1))
        assert.are.same({ false, {}, { "precombat" } }, { ok, ask.gone, ask.instead })
        -- the entry that moved is itself such a call: it goes too
        m = open({ default = { act("slam"), call("loop") }, loop = { call("loop") } })
        assert.is_false((m:MoveTo(id(m, "loop", 1), "precombat")))
        assert.is_true(m:MoveTo(id(m, "loop", 1), "precombat", "delete"))
        assert.is_not_nil(m:Find(m.selected))
        assert.are.equal("default: slam; precombat: " .. WAIT, outline(m))
        -- a list that ran only itself is gone without a question
        m = open({ default = { act("slam") }, loop = { call("loop") } })
        assert.are.equal("No entry runs the action list loop.", told(m))
        assert.is_true(m:Delete(id(m, "loop", 1)))
        assert.are.equal("default: slam; precombat: " .. WAIT, outline(m))
    end)

    it("a whole list goes at once: a question each time, and its calls go or run another" .. vm, function()
        local lists = {
            default = { act("slam"), call("burst"), call("only") },
            burst = { act("cleave"), act("rend"), call("burst") },
            only = { call("burst") },
            alone = { act("slam") },
            windows = { act("slam") },
        }
        local m = open(lists)
        for _, name in ipairs({ "default", "precombat", "nobody" }) do -- the engine starts from the first two
            assert.is_false(m:DeleteList(name, "delete"))
        end
        local was = m.text
        local ok, ask = m:DeleteList("burst")
        assert.is_false(ok)
        assert.are.equal(was, m.text)
        assert.are.equal(3, ask.count)
        assert.are.same({ "only" }, ask.gone)
        assert.are.same({ "default", "only" }, { ask.calls[1].list, ask.calls[2].list }) -- its own call is no caller
        assert.is_nil(ask.calls[3])
        assert.are.same(
            { "alone", "precombat" },
            (function()
                local out = { unpack(ask.instead) }
                table.sort(out)
                return out
            end)()
        )
        assert.is_true(m:DeleteList("burst", "alone"))
        assert.is_nil(m.lists.burst)
        assert.are.equal("alone", m.lists.only[1].entry.list_name)
        assert.are.equal("alone", m.lists.default[2].entry.list_name)

        m = open(lists)
        assert.is_true(m:DeleteList("burst", "delete"))
        assert.is_nil(m.lists.burst)
        assert.is_nil(m.lists.only) -- it held nothing but the call
        assert.are.equal(1, #m.lists.default)
        for _, name in ipairs({ "alone", "windows" }) do -- nobody runs it: asked all the same
            ok, ask = m:DeleteList(name)
            assert.are.same({ false, {}, 1 }, { ok, ask.calls, ask.count })
            assert.is_true(m:DeleteList(name, "delete"))
            assert.is_nil(m.lists[name])
        end
        assert.are.equal("default", m.list)
        assert.is_true(m.accept)
    end)

    it("1c: a new list has a name, a first entry, and a call when the player adds it" .. vm, function()
        local m =
            open({ default = { act("slam"), act("cleave"), act("execute") }, windows = { { action = "window" } } })
        for name, fault in pairs({
            [""] = "short",
            a = "short",
            ["a b"] = "characters",
            ["äöü"] = "characters",
            ["x-y"] = "characters",
            default = "taken",
            precombat = "taken",
            windows = "taken",
        }) do
            assert.are.equal(fault, m:NameFault(name), name)
            assert.is_false(m:MoveToNew(id(m, "default", 1), name))
        end
        assert.is_nil(m:NameFault("2h_Aoe"))
        assert.are.same({ "precombat" }, m:Targets(id(m, "default", 1)))
        local cleave = id(m, "default", 2)
        assert.is_true(m:MoveToNew(cleave, "aoe"))
        assert.are.same({ "aoe", cleave }, { m.list, m.selected })
        assert.are.equal("No entry runs the action list aoe.", told(m))
        assert.are.equal("default", m.issues[1].into)
        assert.is_true(m:Lists()[#m:Lists()].unused)
        assert.is_true(m:AddCall("aoe"))
        assert.are.equal("default", m.list)
        assert.are.equal("call_action_list,name=aoe", m:Rows()[2].text) -- where the entry stood
        assert.are.equal("aoe", m:Rows()[2].calls)
        assert.are.equal("", told(m))
        assert.is_false(m:AddCall("aoe"))
        assert.is_true(m:SetEnabled(m.selected, false)) -- a switched-off call runs nothing
        assert.are.equal("No entry runs the action list aoe.", told(m))
        -- its first entry stood on top; its list is gone meanwhile; nobody knows where it came from
        m = open({ default = { act("slam"), act("cleave") } })
        assert.is_true(m:MoveToNew(id(m, "default", 1), "aoe"))
        assert.is_true(m:AddCall("aoe"))
        assert.are.equal("call_action_list,name=aoe", m:Rows()[1].text)
        m = open({ default = { act("slam"), act("cleave"), act("execute") } })
        assert.is_true(m:MoveToNew(id(m, "default", 2), "aoe"))
        assert.is_true(m:Delete(id(m, "default", 1))) -- what stood above it is gone
        assert.is_true(m:AddCall("aoe"))
        assert.are.equal("call_action_list,name=aoe", m:Rows()[2].text)
        m = open({ default = { act("slam") }, old = { act("cleave") } })
        assert.is_true(m:MoveToNew(id(m, "old", 1), "new"))
        assert.is_true(m:AddCall("new"))
        assert.are.equal(
            "default: slam / call_action_list,name=new; precombat: " .. WAIT .. "; new: cleave",
            outline(m)
        )
    end)

    it(
        "1d: an entry is added below the pick once Edit Entry accepts it; edits, copies and moves keep their row" .. vm,
        function()
            local m, H = open({ default = { act("slam"), act("cleave") } })
            local Entry = H.ns.AplEditor.EntryModel
            local function edit(row, fn)
                local i = m:EntryInput(row)
                i.title, i.onAccept, i.onCancel = "T", noop, noop
                local e = Entry.New(i)
                fn(e)
                return e:Result()
            end
            local before = m.text
            edit(nil, noop) -- cancelled: nothing was in the list
            assert.are.equal(before, m.text)
            assert.is_true(m:Add(edit(nil, function(e)
                e:Set("action", "execute")
            end)))
            assert.are.equal("default: slam / execute / cleave; precombat: " .. WAIT, outline(m))
            local row = id(m, "default", 2)
            assert.is_false(m:Replace(row, edit(row, noop)))
            assert.is_true(m:Replace(
                row,
                edit(row, function(e)
                    e:SetType("variable")
                    e:Set("var_name", "burst")
                    e:Set("value", "rage>5")
                end)
            ))
            assert.is_true(m:Move(row, "up"))
            assert.is_false(m:Move(row, "up"))
            m:Select(row)
            assert.are.equal(1, m:Rows()[1].index)
            assert.are.equal(row, m:Rows()[1].id)
            assert.is_true(m:Duplicate(row))
            assert.are.equal(m:Rows()[2].id, m.selected)
            assert.is_true(m:Rows()[2].text == m:Rows()[1].text)
            -- the priority's own words are known at once, and forgotten with their last entry
            assert.is_true(m:Replace(
                id(m, "default", 3),
                edit(id(m, "default", 3), function(e)
                    e:Set("criteria", "variable.burst")
                end)
            ))
            assert.are.equal("", told(m))
            m:Delete(id(m, "default", 1))
            assert.are.equal("", told(m))
            m:Delete(id(m, "default", 1))
            assert.are.equal("Unknown name here: burst. Check its spelling.", told(m))
            assert.are.same({ "default", 1, "criteria" }, { m.issues[1].list, m.issues[1].index, m.issues[1].key })
            assert.are.equal("warning", m:Lists()[1].marker)
            assert.is_nil(m:Conditions():Evaluate() or nil)
            assert.is_true(#m:Conditions():Summary() >= 1)
        end
    )

    it("a call to a list that is not there is told; an error closes Accept" .. vm, function()
        local m = open({ default = { call("nowhere"), act("slam", "rage>") } })
        assert.are.equal("There is no action list nowhere. A check is missing at the end.", told(m))
        assert.are.same({ true, 0, 2 }, { m.accept, m.errors, m.warnings }) -- both were there before the player came
        m = open({ default = { act("slam") }, windows = { { action = "window", window_name = "w", enabled = true } } })
        assert.are.equal("", told(m)) -- the declarations are no list to run
        m:ShowList("windows")
        assert.is_true(m:Lists()[2].fixed)
        local offered = {}
        for _, item in ipairs(m:EntryInput(m.selected).names.groups("list")[1].items) do
            offered[#offered + 1] = item.key
        end
        assert.are.same({ "default", "precombat" }, offered)
        assert.is_false(m:Add({ entry = act("slam"), notes = {} }))
        assert.is_false(m:Duplicate(m.selected))
        assert.is_nil(m:Targets(m.selected))
        assert.is_true(m:Delete(m.selected))
        assert.is_nil(m.lists.windows)
    end)

    it("an error that was there at open is a warning; a new or changed one closes Accept" .. vm, function()
        local OLD = "rage>\n  & moving -- c"
        local function fresh()
            local H = world("WARRIOR")
            local m = open({
                default = { act("cleave"), act("slam", OLD), call("aoe") },
                aoe = { act("execute"), { action = "call_action_list", enabled = true } }, -- names no list
            }, { parseText = reader(H) })
            return m, H, id(m, "default", 2)
        end
        local m, H, old = fresh()
        assert.are.same({ true, 0, 2 }, { m.accept, m.errors, m.warnings })
        assert.are.equal("warning", m:Rows()[2].marker)
        -- another entry edited; the broken one moved, also to another list, switched off, copied; a broken call rewritten
        for what, fn in pairs({
            other = function()
                edit(m, H, id(m, "default", 1), function(e)
                    e:Set("criteria", "moving")
                end)
            end,
            up = function()
                return m:Move(old, "up")
            end,
            list = function()
                return m:MoveTo(old, "aoe")
            end,
            off = function()
                return m:SetEnabled(old, false)
            end,
            copy = function()
                return m:Duplicate(old)
            end,
            label = function() -- Edit Entry's own Accept stays closed on it: its view never gets here
                local e = edit(m, H, old, function(e)
                    e:Set("label", "x")
                end)
                assert.is_false(e.accept)
            end,
            text = function()
                return m:SetText((m.text:gsub("actions=cleave", "actions=cleave,if=moving")))
            end,
        }) do
            m, H, old = fresh()
            fn()
            assert.is_true(m.changed, what)
            assert.are.same({ true, 0 }, { m.accept, m.errors }, what)
            assert.is_true(m.warnings >= 2, what)
        end
        m = open({
            default = { act("cleave"), call("aoe", { criteria = "rage>" }), call("solo") },
            aoe = { act("slam") },
            solo = { act("execute") },
        })
        assert.is_true(m:Delete(id(m, "aoe", 1), "solo"))
        assert.is_true(m.accept)
        -- a new one: typed over the old one, in a new entry, in the text
        m, H, old = fresh()
        edit(m, H, old, function(e)
            e:Set("criteria", "rage> & rage<5")
        end)
        assert.are.same({ false, 1 }, { m.accept, m.errors })
        assert.are.equal("A check is missing before &.", m.reason)
        m, H = fresh()
        edit(m, H, nil, noop) -- an entry about nothing: Edit Entry accepts none; saved ones there are, and Import takes them
        assert.is_true(m.accept)
        assert.are.equal("no_action", m:Rows()[2].issues[1].code)
        m = fresh()
        assert.is_true(m:SetText((m.text:gsub("actions=cleave", "actions=cleave,if=moving&"))))
        assert.are.same({ false, 1 }, { m.accept, m.errors })
        assert.is_true(m:SetText((m.text:gsub("actions=cleave,if=moving &", "actions=cleave,if=moving")))) -- mended
        assert.is_true(m.accept)
    end)

    it("an old error stays one through the text, however Import writes it" .. vm, function()
        local H = world("WARRIOR")
        for _, broken in ipairs({
            "rage>",
            "rage> -- c",
            "(rage>5",
            "rage>5)",
            "rage>5 & | moving",
            "rage $ 5",
            "rage>5&&&",
            "rage||moving&",
            "rage==5&",
            "rage>5 moving",
            "not rage>5",
            "rage>5\n&\n(moving",
            "rage%",
        }) do
            local m = open({ default = { act("slam", broken), act("cleave") } }, { parseText = reader(H) })
            assert.are.same({ true, 0, true }, { m.accept, m.errors, m.warnings > 0 }, broken)
            assert.is_true(m:SetText((m.text:gsub("cleave", "execute"))))
            assert.are.same({ true, 0, true }, { m.accept, m.errors, m.warnings > 0 }, broken)
        end
    end)

    -- the caller's names: the class has the window `weave`; `saved`: the windows of the saved priority, which are in there too
    local function windows(saved)
        local items = { { key = "weave", kind = "window" }, { key = "hidden", kind = "window", hidden = true } }
        for _, name in ipairs(saved) do
            items[#items + 1] = { key = name, kind = "window" }
        end
        return {
            get = function(kind, key)
                for _, item in ipairs(kind == "window" and items or {}) do
                    if item.key == key then
                        return item
                    end
                end
                return kind ~= "window" and NAMES.get(kind, key) or nil
            end,
            groups = function(kind, accept)
                local out = {}
                for _, item in ipairs(kind == "window" and items or {}) do
                    if not item.hidden and (not accept or accept(item)) then
                        out[#out + 1] = item
                    end
                end
                return out[1] and { { items = out } } or {}
            end,
        }
    end
    local function offered(m)
        local out = {}
        for _, g in ipairs(m:EntryInput().names.groups("window")) do
            for _, item in ipairs(g.items) do
                out[#out + 1] = item.key
            end
        end
        return table.concat(out, " ")
    end

    it("windows are followed as lists and variables are: a sequence that goes takes its window along" .. vm, function()
        local function seq(name)
            return { action = "sequence", window_name = name, enabled = true, steps = { act("slam"), act("cleave") } }
        end
        local function use(action, name)
            return { action = action, window_name = name, enabled = true }
        end
        local function fresh()
            return open({
                default = {
                    seq("hha"),
                    seq(),
                    use("restart_sequence", "hha"),
                    use("close_window", "hha"),
                    act("slam", "window.hha.up"),
                    use("open_window", "weave"),
                    use("open_window", "hidden"),
                },
            }, { names = windows({ "hha" }), parseText = reader(world("WARRIOR")) })
        end
        local m = fresh()
        assert.are.equal("", told(m))
        assert.are.equal("hha weave", offered(m))
        assert.is_true(m:SetEnabled(id(m, "default", 1), false)) -- switched off it makes no window: Import says so too
        local unknown = "Unknown name here: hha. Check its spelling."
        local off = "Import switches this entry off: no entry sets up the rotation window hha."
        assert.are.equal(off .. " " .. off .. " " .. unknown, told(m))
        assert.is_true(m:SetEnabled(id(m, "default", 1), true))
        assert.are.equal("", told(m))
        -- a second one would be switched off by Import
        local done, why = m:Duplicate(id(m, "default", 1))
        assert.is_false(done)
        assert.are.equal("Only one entry can set up the rotation window hha.", m.Apl.Docs.IssueText(why))
        assert.is_true(m:Duplicate(id(m, "default", 2))) -- one without a name gets its own
        assert.is_true(m:Delete(id(m, "default", 1)))
        assert.are.equal(off .. " " .. off .. " " .. unknown, told(m))
        assert.are.same({ true, 3 }, { m.accept, m.warnings })
        assert.are.same({ "default", 3, "window_name" }, { m.issues[1].list, m.issues[1].index, m.issues[1].key })
        assert.are.equal("warning", m:Rows()[3].marker)
        assert.are.equal("weave", offered(m))
        -- pasted: the text's own windows, also declared ones, and not the saved priority's
        m = fresh()
        assert.is_true(m:SetText(table.concat({
            "actions=sequence,name=mine:slam:cleave",
            "actions+=/restart_sequence,name=mine",
            "actions+=/open_window,name=burst,if=!window.burst.up",
            "actions.windows=window,name=burst,duration=5",
        }, "\n")))
        assert.are.equal("", told(m))
        assert.are.equal("burst mine weave", offered(m))
        assert.is_nil(m.names.get("window", "hha"))
        local groups = m.names.groups("window", function(item)
            return item.key ~= "weave" and item.key ~= "mine"
        end)
        assert.are.same({ 1, "burst" }, { #groups, groups[1].items[1].key })
        -- a pasted one with the name of the class's own: offered once, and the class's again when it goes
        assert.is_true(m:SetText("actions=sequence,name=weave:slam:cleave\nactions+=/open_window,name=weave"))
        assert.are.equal("weave", offered(m))
        assert.is_true(m:Delete(id(m, "default", 1)))
        assert.are.same({ "weave", "" }, { offered(m), told(m) })
    end)

    it("what bars a target swap is asked of the lists as they are now" .. vm, function()
        local H = world("WARRIOR")
        local names = {
            get = NAMES.get,
            groups = NAMES.groups,
            swap = function(entry, lists) -- as the game's: a variable that reads the target's casts
                local v = lists.default[2]
                return entry.action == "slam"
                        and v.action == "variable"
                        and v.value == "target.casting"
                        and "variable.v"
                    or nil
            end,
        }
        local row = H.ns.Apl.KEYS.target_if
        local hidden = row.hidden
        row.hidden = nil
        local ok, why = pcall(function()
            local m = open({
                default = {
                    { action = "slam", target_if = "variable.v", enabled = true },
                    { action = "variable", var_name = "v", value = "rage", enabled = true },
                },
            }, { names = names })
            assert.are.equal("", told(m))
            local function value(text)
                edit(m, H, id(m, "default", 2), function(e)
                    assert.is_true(e:Set("value", text))
                end)
            end
            value("target.casting") -- the same names, another value: the entry above it is asked again
            assert.are.equal(
                "This entry never suggests a target swap: Hekili cannot check variable.v for another enemy.",
                told(m)
            )
            local input = m:EntryInput(id(m, "default", 1))
            assert.are.equal("variable.v", input.names.swap(input.entry)) -- Edit Entry gets the same
            value("rage")
            assert.are.equal("", told(m))
        end)
        row.hidden = hidden
        assert.is_true(ok, why)
    end)

    it("a comment the text leaves out is told, also one that an edit lost" .. vm, function()
        local m, H = open({ default = { act("cleave"), act("slam", "rage>5 -- enough") } })
        assert.are.same({ { code = "comment", list = "default", index = 2, key = "criteria" } }, m.notes)
        assert.are.equal("actions=cleave\nactions+=/slam,if=rage>5 \nactions.precombat=" .. WAIT .. "\n", m.text)
        local row = id(m, "default", 2)
        local i = m:EntryInput(row)
        i.title, i.onAccept, i.onCancel = "T", noop, noop
        local e = H.ns.AplEditor.EntryModel.New(i)
        e:Set("criteria", "rage>6")
        assert.is_true(m:Replace(row, e:Result()))
        assert.are.same({ { code = "comment", list = "default", index = 2, key = "criteria", gone = true } }, m.notes)
        assert.is_true(m:SetEnabled(row, false))
        assert.are.equal(1, #m:Result().notes)
    end)

    it("what the text leaves out stays told after the Text view and a paste" .. vm, function()
        local H = world("WARRIOR")
        local m = open({
            default = { act("cleave"), act("slam", "rage>5 -- enough"), act("execute", "rage>6 -- more") },
            spare = {},
        }, { parseText = reader(H) })
        edit(m, H, id(m, "default", 2), function(e)
            e:Set("criteria", "rage>7")
        end)
        local want = {
            { code = "empty_list", list = "spare" },
            { code = "comment", list = "default", index = 2, key = "criteria", gone = true },
            { code = "comment", list = "default", index = 3, key = "criteria", gone = true },
        }
        want[3].gone = nil
        assert.are.same({ want[1], want[2], want[3] }, m.notes)
        want[3].gone = true
        local handed = m:Result().notes
        assert.is_true(m:SetText((m.text:gsub("cleave", "bloodrage"))))
        assert.is_nil(handed[3].gone) -- a result stays as it was handed out
        assert.are.same(want, m.notes)
        assert.is_true(m:SetText("actions=slam")) -- again: each told once
        assert.are.same(want, m:Result().notes)
        assert.is_true(m:MoveToNew(id(m, "default", 1), "spare")) -- there is such a list now
        assert.are.same({ want[2], want[3] }, m.notes)
    end)

    it("the whole text in and out, by the caller's importer" .. vm, function()
        local H = world("WARRIOR")
        local m = open({ default = { act("slam") }, aoe = { act("cleave") } }, {
            parseText = function(text)
                if text == "" then
                    return nil, nil, { { severity = "error", code = "missing_end" } }
                end
                return convert(import(H, text), H.ns.Apl.ToText),
                    { "aoe", "default" },
                    { { severity = "error", code = "e" } }
            end,
            evaluate = function()
                return {}
            end,
        })
        assert.is_false(m:SetText(m.text))
        local ok, issues = m:SetText("")
        assert.are.same({ false, "missing_end" }, { ok, issues[1].code })
        m:ShowList("aoe")
        assert.is_not_nil(m:EntryInput(m.selected).evaluate)
        ok, issues = m:SetText("actions=slam,if=rage>5|moving\nactions.aoe=cleave\nactions.aoe+=/execute")
        assert.are.same({ true, "e" }, { ok, issues[1].code })
        assert.is_true(m.accept) -- the lists were read: what the importer said of the text cannot be mended in them
        assert.is_nil(m:EntryInput(m.selected).evaluate) -- the saved entry at that place is another one
        assert.are.equal("aoe", m.list)
        assert.are.equal("aoe: cleave / execute; default: slam,if=rage > 5 | moving; precombat: " .. WAIT, outline(m))
        assert.is_true(m.changed)
        assert.is_false((open({})):SetText("x"))
    end)
end

-- The shipped priorities ---------------------------------------------------------------------------------------------------------

local function openShipped(H, name, order)
    local I, pack = H.ns.AplInput, H.Hekili.DB.profile.packs[name]
    local names = I.Names(pack.spec, pack.lists)
    return H.ns.AplEditor.PriorityModel.New({
        title = "T",
        lists = convert(pack.lists, H.ns.Apl.ToText),
        order = order,
        contract = H.ns.Apl,
        names = names,
        strings = I.Strings(),
        pack = I.CodePack(H.ns.Apl, names),
        onAccept = noop,
        onCancel = noop,
    })
end

local function shipped()
    it(
        "every shipped priority: accepted unedited its text is its own, and imports the same again and again (V62)",
        function()
            local n, hits, slowest = 0, {}, 0
            for _, c in ipairs(G.classes()) do
                local H = world(c.class)
                local Apl = H.ns.Apl
                for _, name in ipairs(c.packs) do
                    local lists = H.Hekili.DB.profile.packs[name].lists
                    local from = os.clock()
                    local m = openShipped(H, name)
                    slowest = math.max(slowest, os.clock() - from)
                    local r, order = m:Result(), {}
                    n = n + 1
                    for list in pairs(lists) do
                        table.insert(order, 1, list)
                    end
                    local first = import(H, r.text)
                    if
                        r.text ~= Apl.Unparse(lists)
                        or openShipped(H, name, order).text ~= Apl.Unparse(lists, order)
                        or r.changed
                        or not m.accept
                        or #r.notes > 0
                        or #r.issues > 0
                        or dump(first) ~= dump(import(H, Apl.Unparse(first)))
                        or dump(first) ~= dump(import(H, Apl.Unparse(lists)))
                    then
                        hits[#hits + 1] = name .. " " .. #r.notes .. " " .. told(m)
                    end
                end
            end
            print(("\napl_edit_priority: %d priorities, the slowest opens in %.1f ms"):format(n, slowest * 1000))
            assert.are.same({}, hits)
            assert.is_true(n >= 20, n)
        end
    )
end

local function sequences()
    it("a shipped sequence taken away: whoever used its window is told, as Import tells it", function()
        local n = 0
        for _, c in ipairs(G.classes()) do
            local H = world(c.class)
            for _, pack in ipairs(c.packs) do
                local users, made = {}, {}
                for name, entries in pairs(H.Hekili.DB.profile.packs[pack].lists) do
                    for i, e in ipairs(entries) do
                        local w = e.window_name
                        if w and (e.action == "sequence" or e.action == "strict_sequence") then
                            made[#made + 1] = { name, i, w }
                        elseif w and e.action ~= "window" then
                            users[w] = (users[w] or 0) + 1
                        end
                    end
                end
                for _, at in ipairs(made) do
                    local m = openShipped(H, pack)
                    local done = m:Duplicate(id(m, at[1], at[2]))
                    assert.is_false(done, pack)
                    local row = id(m, at[1], at[2])
                    assert.is_true(m:Delete(row) or m:Delete(row, "delete"), pack)
                    local told_ = 0
                    for _, i in ipairs(m.issues) do
                        told_ = told_ + (i.key == "window_name" and i.args.name == at[3] and 1 or 0)
                    end
                    assert.are.equal(users[at[3]] or 0, told_, pack .. " " .. at[3])
                    n = n + told_
                end
            end
        end
        assert.is_true(n >= 4, n)
    end)
end

-- Random edits ------------------------------------------------------------------------------------------------------------------

local function rng(seed) -- Park and Miller: the same numbers on both VMs
    return function(n)
        seed = seed * 16807 % 2147483647
        return seed % n + 1
    end
end

local function random(vm)
    it("random edits: the text imports to the lists the model shows, and again" .. vm, function()
        local r = rng(20261223)
        local function any(t)
            return t[r(#t)]
        end
        local H = world("WARRIOR")
        local Apl, hit = H.ns.Apl, { Answer = 0 }
        local CONDITIONS = { "rage>30|moving", "rage>5 -- c", "rage%7=1", "variable.v>1", "" }
        for round = 1, ROUNDS do
            local m = open({
                default = { act("slam", "rage>30"), call("aoe"), call("solo") },
                precombat = { act("bloodrage") },
                aoe = { act("cleave"), call("solo"), act("whirlwind") },
                solo = { act("execute") },
            })
            local trail = {}
            for step = 1, 12 do
                m:ShowList(any(m.order))
                local row = any(m:Rows())
                m:Select(row.id)
                local what = any({
                    "Delete",
                    "MoveTo",
                    "MoveToNew",
                    "AddCall",
                    "Edit",
                    "Add",
                    "Duplicate",
                    "Move",
                    "SetEnabled",
                })
                local done, ask
                if what == "Delete" then
                    done, ask = m:Delete(row.id)
                    if ask then
                        done = m:Delete(row.id, r(2) == 1 and any(ask.instead) or "delete")
                        hit.Answer = (hit.Answer or 0) + (done and 1 or 0)
                    end
                elseif what == "MoveTo" or what == "MoveToNew" then
                    local to = what == "MoveToNew" and "new" .. step or any(m:Targets(row.id) or { "x" })
                    done, ask = m[what](m, row.id, to)
                    if ask then
                        done = m[what](m, row.id, to, r(2) == 1 and any(ask.instead) or "delete")
                        hit.Answer = (hit.Answer or 0) + (done and 1 or 0)
                    end
                elseif what == "AddCall" then
                    done = m:AddCall(any(m.order))
                elseif what == "Edit" or what == "Add" then
                    local i = m:EntryInput(what == "Edit" and row.id or nil)
                    i.title, i.onAccept, i.onCancel = "T", noop, noop
                    local e = H.ns.AplEditor.EntryModel.New(i)
                    if r(4) == 1 then
                        e:SetType("variable")
                        e:Set("var_name", "v")
                        e:Set("value", any({ "rage", "1" }))
                    else
                        e:SetType("use")
                        e:Set("action", any({ "slam", "cleave" }))
                    end
                    e:Set("criteria", any(CONDITIONS))
                    e:Set("description", any({ "a, b", "", 'say "x"' }))
                    if what == "Edit" then
                        done = m:Replace(row.id, e:Result())
                    else
                        done = m:Add(e:Result())
                    end
                elseif what == "Duplicate" then
                    done = m:Duplicate(row.id)
                elseif what == "Move" then
                    done = m:Move(row.id, r(2) == 1 and "up" or "down")
                else
                    done = m:SetEnabled(row.id, r(2) == 1)
                end
                hit[what] = (hit[what] or 0) + (done and 1 or 0)
                trail[#trail + 1] = what
                assert.is_not_nil(m:Find(m.selected))
                assert.are.equal(m.list, (select(2, m:Find(m.selected))))
            end
            local where = round .. " " .. table.concat(trail, " ") .. "\n" .. m.text
            assert.is_true(m.accept, where)
            local first = import(H, m.text)
            assert.are.equal(dump(first), dump(import(H, Apl.Unparse(first))), where)
            local want, got = {}, {}
            for _, name in ipairs(m.order) do
                for i, row in ipairs(m.lists[name]) do
                    want[#want + 1] = (name .. i .. Apl.LineText(convert(row.entry, Apl.ToStored))):gsub("%s", "")
                end
                for i, e in ipairs(first[name] or {}) do
                    got[#got + 1] = (name .. i .. Apl.LineText(e)):gsub("%s", ""):gsub(",op=set", "") -- Import writes it
                end
            end
            assert.are.same(want, got, where)
            local n = 0
            for name in pairs(first) do
                n = n + 1
                assert.is_not_nil(m.lists[name], where)
            end
            assert.are.equal(#m.order, n, where)
        end
        for what, count in pairs(hit) do
            assert.is_true(count >= 5, what .. " " .. count)
        end
    end)
end

local function words()
    it("the contract has a line for each fault a model finds, and the adapter each word the views need", function()
        local H = world("WARRIOR")
        for _, code in ipairs({
            "short",
            "characters",
            "taken",
            "window_twice",
            "not_taken",
            "no_window",
            "unused_list",
            "unknown_list",
        }) do
            assert.are_not.equal(code, H.ns.Apl.Docs.IssueText({ code = code, args = { name = "x" } }))
        end
        local strings, slots = H.ns.AplInput.Strings(), {}
        for key, n in pairs({
            entry_type = 0,
            entry_summary = 0,
            action_result = 0,
            label_result = 0,
            icon_result = 0,
            add_modifier = 0,
            remove = 0,
            remove_children = 1,
            entries = 0,
            add_entry = 0,
            duplicate_entry = 0,
            delete_entry = 0,
            enable_or_disable = 0,
            empty_list = 0,
            name_new_list = 0,
            list_name = 0,
            create_and_move = 0,
            add_call = 1,
            remove_list = 1,
            deleting_last = 1,
            moving_last = 1,
            call_instead = 0,
            change_calls = 0,
            delete_calls = 0,
            deletes_lists = 1,
            note_comment = 1,
            note_comment_gone = 1,
            note_empty_list = 1,
        }) do
            slots[key] = select(2, (strings[key] or "nil"):gsub("%%s", ""))
            assert.are.equal(n, strings[key] and slots[key], key)
        end
    end)
end

describe("Edit Priority on the real contract", function()
    words()
    examples("")
    random("")
    shipped()
    sequences()
end)
describe("Edit Priority on the real contract", function()
    examples(" #puc")
    random(" #puc")
end)
