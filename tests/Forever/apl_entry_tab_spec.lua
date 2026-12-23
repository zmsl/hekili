-- tests/Forever/apl_entry_tab_spec.lua (L2409 lane E2V; matrix V84): Edit Entry on a priority's Action Lists tab, over the
-- real options and priorities (src/Hekili/Options/EntryTab.lua). A player's saved priority is at stake, so:
--   * every option of every type: what Accept writes is byte for byte what the tab's old field writes, and the same scripts
--     are loaded again;
--   * every entry of every shipped priority: opened and accepted unchanged, nothing in the priority is another value, and
--     nothing is loaded again;
--   * the entry, its list or its priority gone, moved or replaced under the open window: nothing else is written.
local G = require("Forever.helpers.apl_golden")

local function copy(t)
    local out = {}
    for k, v in pairs(t) do
        out[k] = type(v) == "table" and copy(v) or v
    end
    return out
end

-- a client of `class` whose Edit Entry has no window: open( pack, list, index, o ) gives its model, and accept()
local function client(class)
    local H = G.boot(class)
    local C = { H = H, ns = H.ns, Hekili = H.Hekili, loads = {}, said = {}, done = {} }
    C.packs = C.Hekili.DB.profile.packs
    local EntryModel = C.ns.AplEditor.EntryModel
    C.ns.AplEditor.EditEntry.Open = function(input)
        C.input = input
    end
    C.ns.AplEditor.EditConditions.Open = C.ns.AplEditor.EditEntry.Open
    for _, name in ipairs({ "LoadScript", "LoadScripts", "UpdateDisplayVisibility", "ReviewPacks", "Print" }) do
        local was = C.Hekili[name]
        C.Hekili[name] = function(self, ...)
            local to = name == "Print" and C.said or C.loads
            to[#to + 1] = name == "Print" and (...) or name
            if was and name ~= "Print" and not C.quiet then
                return was(self, ...)
            end
        end
    end
    function C.open(pack, list, index, o)
        C.input = nil
        o = o or {}
        o.done = function(at)
            C.done[#C.done + 1] = at
        end
        C.ns.EntryTab.Open(pack, list, index, o)
        C.m = C.input and EntryModel.New(C.input)
        return C.m
    end
    -- Edit Conditions on the tab, its text set to `text` and accepted after change()
    function C.conditions(pack, list, index, text, change)
        C.input = nil
        C.ns.EntryTab.OpenConditions(pack, list, index, {
            done = function(at)
                C.done[#C.done + 1] = at
            end,
        })
        local m = C.ns.AplEditor.ConditionModel.New(C.input)
        m:SetText(text)
        if change then
            change()
        end
        C.input.onAccept(m:Result())
    end
    function C.accept()
        assert.is_true(C.m.accept, C.m.reason)
        C.input.onAccept(C.m:Result())
    end
    return C
end

describe("Edit Entry on the Action Lists tab", function()
    local function drain(t)
        local s = table.concat(t, " ")
        for i in ipairs(t) do
            t[i] = nil
        end
        return s
    end

    -- { [control] = the values to put in }; a text as the player reads it, one `|`
    local TEXTS = { "rage.current>30|moving", " rage.current>5 & moving ", "12", "a, b|c", "" }
    local SOME = {
        toggle = { true, false },
        slider = { 1, 3, 0 },
        cond = TEXTS,
        expr = { "rage.current-5", " 12 ", "1.50", "" },
        icon = { "132155", " Interface\\Icons\\X ", "" },
        input = { "a, b", " x|y ", "|cffff0000red|r", "a -- b", "" },
    }

    -- toggles the tab never had a field for: stored as the importer stores them
    local NEW =
        { chain = true, interrupt = true, interrupt_global = true, interrupt_immediate = true, other_target = true }

    it("each option of each type: Accept writes what the old field writes, and loads the same", function()
        local c = client("WARRIOR")
        local A, pack = c.ns.Apl, "Arms (wowsims.com)"
        c.quiet = true -- which of them is called is the point here; 400 loads are not
        local list = c.packs[pack].lists.default
        local n, bad, seen = 0, {}, {}
        local function old(key, value)
            local info = { "packs", pack, "lists", "group", key }
            c.Hekili:SetActionOption(info, type(value) == "string" and value:gsub("|", "||") or value)
        end
        for _, t in ipairs(A.TYPES) do
            local names = c.ns.AplInput.Names(c.packs[pack].spec, c.packs[pack].lists)
            for _, key in ipairs(t.readOnly and {} or A.FieldsFor(t.key)) do
                local row = A.KEYS[key]
                local base = { enabled = true, action = t.key == "use" and "overpower" or t.key }
                if t.name then
                    base[t.name] = "spare"
                end
                local some = SOME[row.control] or row.choices
                if row.pick then
                    some = {}
                    for _, group in ipairs(names.groups(row.pick)) do
                        some[#some + 1] = group.items[1].key
                    end
                elseif key == "var_name" then
                    some = { "abc", " abc_2 " }
                elseif row.control == "input" and row.form == nil and key ~= "label" then
                    some = { "12", " a_b ", "" }
                end
                assert.is_table(some, key .. " has no values here: " .. tostring(row.control))
                if row.parent then
                    base[row.parent] = 1
                end
                if t.name ~= key and key ~= "action" and key ~= "enabled" then
                    -- from a value to none, too
                    for _, value in ipairs(some) do
                        if type(value) == "string" and value ~= "" then
                            some = copy(some)
                            some[#some + 1] = "|then none"
                            break
                        end
                    end
                end
                for _, value in ipairs(some) do
                    local start = copy(base)
                    if value == "|then none" then
                        start[key], value = A.ToStored(key, some[1]), ""
                    elseif value == false and key ~= "enabled" then
                        start[key] = 1
                    end
                    list[1] = copy(start)
                    local m = c.open(pack, "default", 1)
                    if m:Set(key, value) and key ~= "enable_moving" then
                        assert.is_not_nil(m)
                        c.input.onAccept(m:Result())
                        local new, loaded = copy(list[1]), drain(c.loads)
                        list[1] = copy(start)
                        if NEW[key] then
                            value = value and 1 or nil
                        end
                        old(key, value)
                        local oldLoaded = drain(c.loads)
                        n, seen[key] = n + 1, true
                        if not pcall(assert.are.same, list[1], new) or oldLoaded ~= loaded then
                            bad[#bad + 1] = ("%s %s=%s: %s (%s), was %s (%s)"):format(
                                t.key,
                                key,
                                tostring(value),
                                tostring(new[key]) .. ":" .. type(new[key]),
                                loaded,
                                tostring(list[1][key]) .. ":" .. type(list[1][key]),
                                oldLoaded
                            )
                        end
                    elseif key == "enable_moving" then
                        seen[key] = true
                    end
                end
            end
        end
        assert.are.equal("", table.concat(bad, "\n"))
        for key, row in pairs(A.KEYS) do
            assert.is_true(not row.control or seen[key], key .. " was not tried")
        end
        assert.is_true(n > 300, n)
    end)

    -- entries as an old version, another tool or a hand left them
    local ODD = {
        { {} }, -- the old + button
        { action = "overpower" },
        {
            action = "overpower",
            enabled = true,
            only_cwc = "buff.x.up||moving",
            criteria = "a||||b|c",
            cycle_targets = 0,
        },
        {
            action = "overpower",
            enabled = false,
            criteria = "rage.current > 30\n  & moving -- not yet",
            caption = " x||y ",
        },
        {
            action = "overpower",
            enabled = true,
            list_name = "aoe",
            unheard_of = "x | y",
            line_cd = 2.5,
            focus = 0,
            label = "",
        },
        { action = "overpower", enabled = true, enable_moving = 1, target_if = "min:rage.current" },
        { action = "variable", enabled = true, value = "||", var_name = "V 1" },
        { action = "sequence", window_name = "w", steps = { { action = "overpower", criteria = "a||b" }, {} } },
    }

    it("one edit changes that option alone, whatever else the entry holds", function()
        local c = client("WARRIOR")
        c.quiet = true
        local pack = "Arms (wowsims.com)"
        local entries = c.packs[pack].lists.default
        for i, odd in ipairs(ODD) do
            for _, edit in ipairs({ { "caption", "Now" }, { "enabled", odd.enabled ~= true }, { "criteria", "moving" } }) do
                entries[1] = copy(odd)
                local before, table1 = copy(c.packs[pack]), entries[1]
                local m = c.open(pack, "default", 1)
                c.input.onAccept(m:Result())
                assert.are.same(before, copy(c.packs[pack]), "unchanged " .. i)
                assert.are.equal("", drain(c.loads))
                if m:Set(edit[1], edit[2]) then
                    c.input.onAccept(m:Result())
                    before.lists.default[1][edit[1]] = edit[2]
                    assert.are.same(before, copy(c.packs[pack]), edit[1] .. " " .. i)
                    assert.are.equal(table1, entries[1])
                    assert.are_not.equal("", drain(c.loads))
                else
                    assert.are.equal("other", m.type)
                end
            end
        end
    end)

    -- Where Accept writes otherwise than the old fields, on purpose; everything else is the case above.
    it("another type takes its predecessor's options out, Check Movement off takes Movement out", function()
        local c = client("WARRIOR")
        c.quiet = true
        local pack = "Arms (wowsims.com)"
        local entries = c.packs[pack].lists.default
        local use =
            { action = "overpower", enabled = true, cycle_targets = 1, criteria = "a||b", caption = "x", other = "y" }
        entries[1] = copy(use)
        c.open(pack, "default", 1):SetType("variable")
        c.m:Set("var_name", "spare")
        c.accept()
        local became = { action = "variable", enabled = true, criteria = "a||b", other = "y", var_name = "spare" }
        became.caption = c.ns.Apl.KEYS.caption.types == "all" and "x" or nil
        assert.are.same(became, entries[1])
        c.Hekili:SetActionOption({ "packs", pack, "lists", "group", "action" }, "overpower")
        assert.are.equal("spare", entries[1].var_name) -- the old field leaves what the type before had

        entries[1] = { action = "overpower", enabled = true }
        c.open(pack, "default", 1):Set("enable_moving", true)
        c.accept()
        assert.are.same({ action = "overpower", enabled = true, enable_moving = true, moving = 1 }, entries[1])
        -- the old box writes its own option the same way, and no Movement: then the engine tests nothing
        entries[1] = { action = "overpower", enabled = true }
        c.Hekili:SetActionOption({ "packs", pack, "lists", "group", "enable_moving" }, true)
        assert.are.same({ action = "overpower", enabled = true, enable_moving = true }, entries[1])
        entries[1].moving = 1
        c.open(pack, "default", 1):Set("enable_moving", false)
        c.accept()
        assert.are.same({ action = "overpower", enabled = true }, entries[1]) -- the engine reads Movement alone
    end)

    it("a modifier taken out is gone, a condition a toggle holds stays one", function()
        local c = client("WARRIOR")
        c.quiet = true
        local pack = "Arms (wowsims.com)"
        local entries = c.packs[pack].lists.default
        entries[1] =
            { action = "overpower", enabled = true, cycle_targets = 1, max_cycle_targets = "3", only_cwc = "a||b" }
        c.open(pack, "default", 1):Remove("cycle_targets")
        c.m:Set("only_cwc", false)
        c.m:Set("only_cwc", true)
        c.accept()
        assert.are.same({ action = "overpower", enabled = true, only_cwc = "a||b" }, entries[1])
        c.open(pack, "default", 1):Set("only_cwc", false)
        c.accept()
        assert.are.same({ action = "overpower", enabled = true }, entries[1])
    end)

    -- whether an entry without `enabled` is on is the engine's to say, so it is asked here
    it("an entry that never said it is on: the window and the tab's list say what the engine does", function()
        local c = client("WARRIOR")
        c.quiet = true
        local pack = "Arms (wowsims.com)"
        local lists = c.packs[pack].lists
        lists.default[1] = { action = "overpower" }
        lists.default[2] = { action = "restart_sequence", window_name = "a" }
        lists.default[3] = { action = "overpower", enabled = true }
        lists.windows = { { action = "window", window_name = "a", duration = "5" } }
        c.Hekili:EmbedPackOptions()
        local function says(list, i, on)
            c.Hekili:SetPackOption({ "packs", pack, "listName" }, list)
            local args = c.Hekili.Options.args.packs.plugins.packages[pack].args.lists.args
            local text = args.actionID.values()[("%04d"):format(i)]
            assert.are.equal(on, not text:find("^|cFF808080"), text) -- grey: off
            assert.are.equal(on, c.open(pack, list, i):Field("enabled").value, text)
        end
        c.quiet = false
        c.Hekili:ReviewPacks()
        for i, on in ipairs({ false, false, true }) do
            assert.are.equal(on, c.Hekili:IsActionActive(pack, "default", i), i)
            says("default", i, on)
        end
        local declared = c.Hekili.Scripts.CheckWindows({ windows = lists.windows }, pack).decls
        assert.are.equal("a", declared[1] and declared[1].name) -- a window is declared unless it is off
        says("windows", 1, true)
        c.quiet = true
        c.open(pack, "default", 1):Set("enabled", true)
        c.accept()
        assert.are.same({ action = "overpower", enabled = true }, lists.default[1])
    end)

    it("the entry, its list or its priority gone or moved under the window", function()
        local c = client("WARRIOR")
        c.quiet = true
        local pack = "Arms (wowsims.com)"
        local first = copy(c.packs[pack])
        local cases = {
            moved = function(p)
                table.insert(p.lists.default, 1, table.remove(p.lists.default, 3))
            end,
            deleted = function(p)
                table.remove(p.lists.default, 3)
            end,
            replaced = function(p)
                p.lists = copy(first.lists)
            end,
            ["list gone"] = function(p)
                p.lists.default = nil
            end,
            ["priority gone"] = function()
                c.packs[pack] = nil
            end,
            ["another profile"] = function()
                c.Hekili.DB:SetProfile("Another")
            end,
        }
        for name, change in pairs(cases) do
            for _, new in ipairs({ false, true }) do
                local label = name .. (new and " (new)" or "")
                c.Hekili.DB:SetProfile("Default")
                c.packs = c.Hekili.DB.profile.packs
                c.packs[pack] = copy(first)
                local m = c.open(pack, "default", 3, { new = new })
                m:Set("action", "overpower")
                m:Set("caption", "Here")
                change(c.packs[pack])
                drain(c.said)
                local now = c.Hekili.DB.profile.packs
                local before = copy(now)
                drain(c.loads)
                c.accept()
                if name == "moved" and not new then
                    before[pack].lists.default[1].caption, before[pack].lists.default[1].action = "Here", "overpower"
                elseif new and (name == "moved" or name == "deleted") then
                    table.insert(
                        before[pack].lists.default,
                        4,
                        { action = "overpower", enabled = true, caption = "Here" }
                    )
                else
                    assert.truthy(drain(c.said):find("no longer in the priority", 1, true), label)
                    assert.are.equal("", drain(c.loads), label)
                end
                assert.are.same(before, copy(now), label)
                assert.is_true(name ~= "priority gone" or rawget(now, pack) == nil, "made again: " .. label)
            end
            -- the same for the conditions alone
            c.Hekili.DB:SetProfile("Default")
            c.packs = c.Hekili.DB.profile.packs
            c.packs[pack] = copy(first)
            c.packs[pack].lists.default[3].criteria = "moving -- on foot"
            local before
            c.conditions(pack, "default", 3, "moving|rage.current>1", function()
                change(c.packs[pack])
                before = copy(c.Hekili.DB.profile.packs)
                drain(c.said)
                drain(c.loads)
            end)
            if name == "moved" then
                before[pack].lists.default[1].criteria = "moving||rage.current>1"
                assert.are.equal("LoadScript", drain(c.loads))
                assert.are.equal("The comment in Conditions is gone.", drain(c.said))
            else
                assert.are.equal(1, #c.said, name) -- of the comment not a word: it is still where it was
                assert.truthy(drain(c.said):find("no longer in the priority", 1, true), name)
                assert.are.equal("", drain(c.loads), name)
            end
            assert.are.same(before, copy(c.Hekili.DB.profile.packs), name)
        end
    end)

    it("a new entry goes in below the picked one once it is accepted; cancelled there is none", function()
        local c = client("WARRIOR")
        c.quiet = true
        local pack = "Arms (wowsims.com)"
        local before = copy(c.packs[pack])
        c.open(pack, "default", 2, { new = true })
        assert.is_false(c.m.accept) -- it has no ability yet
        c.input.onCancel("cancel")
        assert.are.same(before, copy(c.packs[pack]))
        c.open(pack, "default", 2, { new = true }):Set("action", "overpower")
        c.m:Set("criteria", "moving|rage.current>30")
        c.accept()
        table.insert(
            before.lists.default,
            3,
            { action = "overpower", enabled = true, criteria = "moving||rage.current>30" }
        )
        -- the Source text has its line, below the one of the picked entry
        local text, line = c.packs[pack].profile, "actions+=/overpower,if=moving|rage.current>30\n"
        local from, to = text:find(line, 1, true)
        assert.are.equal(before.profile, text:sub(1, from - 1) .. text:sub(to + 1))
        assert.are.equal(1, select(2, text:sub(1, from - 1):gsub("\nactions%+=/", "")))
        before.profile = text
        assert.are.same(before, copy(c.packs[pack]))
        assert.are.same({ 3 }, c.done)
        assert.are.equal("LoadScripts UpdateDisplayVisibility", drain(c.loads)) -- what is on is marked once
    end)

    -- whether the window has the option `key`, in the entry or to be added
    local function offers(m, key)
        for _, groups in ipairs({ m:Modifiers(), m:Addable() }) do
            for _, group in ipairs(groups) do
                for _, item in ipairs(group.items) do
                    if item.key == key then
                        return true
                    end
                end
            end
        end
        return false
    end

    it("Max Energy is there where the entry's ability declares excess_cap, not by its name", function()
        local c = client("DRUID")
        local pack = "Feral (wowsims.com)"
        local list, bite = c.packs[pack].lists.default, c.Hekili.Class.abilities.ferocious_bite
        local function on(action, value)
            list[1] = { action = action, enabled = true, max_energy = value }
            return offers(c.open(pack, "default", 1), "max_energy")
        end
        assert.is_true(on("ferocious_bite"))
        assert.is_true(on("ferocious_bite", 1))
        assert.is_false(on("rake"))
        local m = c.open(pack, "default", 1) -- the ability picked in the window counts, not the one it was opened on
        m:Set("action", "ferocious_bite")
        assert.is_true(offers(m, "max_energy"))
        assert.is_true(m:Set("max_energy", true))
        c.input.onAccept(m:Result())
        assert.are.same({ action = "ferocious_bite", enabled = true, max_energy = 1 }, list[1])
        bite.funcs.excess_cap = nil -- the same name without the field
        assert.is_false(on("ferocious_bite"))
    end)

    it("the window's name: the spec's windows to pick, for the two lines that take one; written as name=", function()
        local c = client("WARRIOR")
        c.Hekili.Class.kit:RegisterWindow("w", { duration = 6 })
        c.Hekili:SpecializationChanged()
        local pack = "Arms (wowsims.com)"
        local list = c.packs[pack].lists.default
        local function field(action)
            list[1] = { action = action, enabled = true }
            for _, f in ipairs(c.open(pack, "default", 1):Fields("action")) do
                if f.key == "window_name" then
                    return f
                end
            end
        end
        assert.is_nil(field("bloodrage"))
        assert.is_nil(field("call_action_list"))
        for _, action in ipairs({ "open_window", "close_window" }) do
            local f = field(action)
            assert.are.same({ "select", "window" }, { f.control, f.pick }, action)
            local names = {}
            for _, group in ipairs(c.input.names.groups(f.pick)) do
                for _, item in ipairs(group.items) do
                    names[item.key] = true
                end
            end
            assert.is_true(names.w, action)
            assert.is_true(c.m:Set("window_name", "w"))
            c.accept()
            assert.are.same({ action = action, enabled = true, window_name = "w" }, list[1])
            assert.is_truthy(c.ns.Apl.LineText(list[1]):find("^" .. action .. ",name=w"), c.ns.Apl.LineText(list[1]))
        end
    end)

    it("the notice: a built-in priority, and an entry that gave an error in play", function()
        local c = client("WARRIOR")
        local pack = "Arms (wowsims.com)"
        c.open(pack, "default", 1)
        assert.truthy(c.input.notice:find("^Built%-in priority%."))
        c.packs[pack].builtIn = false
        c.open(pack, "default", 1)
        assert.is_nil(c.input.notice)
        c.Hekili.Scripts.DB[pack .. ":default:1"].ConditionFault = "1: a | b"
        c.open(pack, "default", 1)
        assert.are.equal("This entry gave an error in play: 1: a || b", c.input.notice)
        c.open(pack, "default", 1, { new = true })
        assert.is_nil(c.input.notice)
        local script = c.Hekili.Scripts.DB[pack .. ":default:1"]
        script.ConditionFault, script.Fault = nil, "2: its value" -- an option's, not its conditions'
        c.open(pack, "default", 1)
        assert.are.equal("This entry gave an error in play: 2: its value", c.input.notice)
    end)

    it("every shipped priority: each entry opened and accepted unchanged, and nothing is another value", function()
        local n = 0
        for _, class in ipairs(G.classes()) do
            local c = client(class.class)
            for _, pack in ipairs(class.packs) do
                local before = copy(c.packs[pack])
                for list, entries in pairs(c.packs[pack].lists) do
                    for i in ipairs(entries) do
                        c.open(pack, list, i)
                        c.accept()
                        assert.is_false(c.m.changed)
                        n = n + 1
                    end
                end
                assert.are.same(before, copy(c.packs[pack]), pack)
            end
            assert.are.equal("", drain(c.loads) .. drain(c.said))
            assert.are.same({}, c.done)
        end
        assert.is_true(n > 1200, n)
    end)
end)
