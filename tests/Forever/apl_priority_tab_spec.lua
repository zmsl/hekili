-- tests/Forever/apl_priority_tab_spec.lua (L2409 lane E3V, step 2 c): Options/PriorityTab.lua, a saved priority into Edit Priority
-- and back: Accept writes the Source text alone, Import the lists, and only the entries that are others.
local G = require("Forever.helpers.apl_golden")

local ARMS = "Arms (wowsims.com)"

local function client(class)
    local H = G.boot(class)
    local C = { H = H, ns = H.ns, Hekili = H.Hekili, said = {} }
    C.packs = C.Hekili.DB.profile.packs
    C.ns.AplEditor.EditPriority.Open = function(input)
        C.input, C.dlg = input, nil
        local dlg = { view = { m = C.ns.AplEditor.PriorityModel.New(input) }, readOnly = false }
        function dlg.SetReadOnly() end
        function dlg.Close(_, how)
            dlg.how = how
        end
        function dlg.view:Edit(call, ...)
            return self.m[call](self.m, ...)
        end
        function dlg.view:Type(text)
            self.m:SetText(text)
        end
        C.dlg = dlg
        return dlg
    end
    C.Hekili.Print = function(_, s)
        C.said[#C.said + 1] = s
    end
    function C.open(pack, o)
        C.dlg = nil
        C.ns.PriorityTab.Open(pack, o or {})
        C.m = C.dlg and C.dlg.view.m
        return C.m
    end
    function C.accept()
        assert.is_true(C.m.accept, C.m.reason)
        C.input.onAccept(C.m:Result())
    end
    -- the options of a priority's Source tab
    function C.tab(pack)
        C.Hekili:EmbedPackOptions()
        local seen = {}
        local function find(t)
            if type(t) ~= "table" or seen[t] then
                return nil
            end
            seen[t] = true
            local o = rawget(t, pack)
            if type(o) == "table" and o.args and o.args.profile and o.args.profile.args.editPriority then
                return o.args.profile.args
            end
            for _, v in pairs(t) do
                local r = find(v)
                if r then
                    return r
                end
            end
        end
        return assert(find(C.Hekili.Options.args.packs), "no options for " .. pack)
    end
    return C
end

local function copy(v)
    if type(v) ~= "table" then
        return v
    end
    local out = {}
    for k, x in pairs(v) do
        out[k] = copy(x)
    end
    return out
end

local function names(packs)
    local out = {}
    for name in pairs(packs) do
        out[#out + 1] = name
    end
    table.sort(out)
    return out
end

local function split(text)
    local out = {}
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        out[#out + 1] = line
    end
    return out
end

-- which entry tables stand where
local function places(p)
    local out = {}
    for name, entries in pairs(p.lists) do
        for i, entry in ipairs(entries) do
            out[name .. " " .. i] = entry
        end
    end
    return out
end

describe("Edit Priority from the Source tab", function()
    for _, c in ipairs(G.classes()) do
        it("leaves every shipped priority as it was when nothing was edited: " .. c.class, function()
            local C = client(c.class)
            local T, before = C.ns.PriorityTab, names(C.packs)
            for _, pack in ipairs(c.packs) do
                local p = assert(rawget(C.packs, pack), pack)
                C.Hekili.Engine.Output.status.specID = p.spec
                assert.is_nil(T.State(pack), pack .. ": the Source text is not what runs")
                local own = p.profile
                p.profile = own .. "\nactions+=/wait,sec=9"
                assert.are.equal("differs", T.State(pack), pack)
                p.profile = own
                local first = p.lists.default[1]
                first.cancel_if, first.enable_moving = "moving", true -- what no line says
                local was, at = copy(p), places(p)
                C.open(pack)
                assert.are.equal(own, C.m.text, pack) -- to the letter
                C.accept()
                assert.are.same(was, p)
                local shown = {}
                for name, entries in pairs(p.lists) do
                    shown[name] = {}
                    for i, entry in ipairs(entries) do
                        shown[name][i] = C.ns.EntryTab.Shown(entry)
                    end
                end
                -- Import, of the shipped text and of the contract's own: not one entry is another one
                for _, text in ipairs({ p.profile, C.ns.Apl.Unparse(shown) }) do
                    p.profile = text
                    assert.is_false(T.Import(p), pack)
                    p.profile, p.warnings = was.profile, was.warnings
                    assert.are.same(was, p)
                    for place, entry in pairs(places(p)) do
                        assert.are.equal(at[place], entry, pack .. " " .. place)
                    end
                end
                -- one entry edited: its line alone is another one
                local row = C.m:Rows()[1]
                C.m:SetEnabled(row.id, not row.enabled)
                C.accept()
                local before, now, others = split(own), split(p.profile), 0
                assert.are.equal(#before, #now, pack)
                for i, line in ipairs(before) do
                    others = others + (line ~= now[i] and 1 or 0)
                end
                assert.are.equal(1, others, pack)
                p.profile = own
            end
            assert.are.same(before, names(C.packs))
        end)
    end

    describe("on Arms", function()
        local C = client("WARRIOR")
        local T, p, saved = C.ns.PriorityTab, rawget(C.packs, ARMS), nil
        saved = copy(p)
        before_each(function()
            for _, name in ipairs(names(C.packs)) do
                C.packs[name] = name ~= "x" and C.packs[name] or nil
            end
            p = copy(saved)
            C.packs[ARMS], C.said = p, {}
        end)

        it("puts an edit into the Source text alone; Import writes that entry, and says so in the date", function()
            local tab = C.tab(ARMS)
            assert.is_true(tab.sourceState.hidden())
            p.lists.default[2].cancel_if = "moving"
            local was, at = copy(p), places(p)
            tab.editPriority.func()
            C.m = C.dlg.view.m
            C.m:Replace(
                C.m:Rows()[3].id,
                { entry = { action = "slam", enabled = true }, changed = { action = true }, notes = {} }
            )
            C.accept()
            assert.are.same(was.lists, p.lists)
            assert.are.equal(was.date, p.date)
            assert.are.equal(C.m.text, p.profile)
            assert.is_false(tab.sourceState.hidden())
            assert.is_truthy(
                tab.sourceState.name():find("Changes not imported yet. Press Import to use them.", 1, true)
            )
            assert.is_truthy(tab.reimport.name():find("^|TInterface.COMMON.Indicator%-Yellow:0|t Import$"))
            tab.reimport.func()
            assert.is_true(tab.sourceState.hidden())
            assert.are.equal("Import", tab.reimport.name())
            assert.are_not.equal(was.date, p.date)
            for place, entry in pairs(places(p)) do
                if place == "default 3" then
                    assert.are.same({ action = "slam", enabled = true }, entry)
                else
                    assert.are.equal(at[place], entry, place)
                end
            end
            was.lists.default[3] = { action = "slam", enabled = true }
            assert.are.same(was.lists, p.lists)
        end)

        it("moves, copies and deletes the entries there are; a copy is an entry of its own", function()
            local d = p.lists.default
            local one, two, three = d[1], d[2], d[3]
            C.open(ARMS)
            C.m:Delete(C.m:Rows()[1].id)
            C.m:Duplicate(C.m:Rows()[1].id)
            C.m:MoveTo(C.m:Rows()[3].id, "cd_racials")
            C.accept()
            assert.is_true(T.Import(p))
            assert.are.equal(two, p.lists.default[1])
            assert.are_not.equal(two, p.lists.default[2])
            assert.are.equal(p.lists.default[2].action, two.action)
            assert.are.equal(three, p.lists.cd_racials[#p.lists.cd_racials])
            for place, entry in pairs(places(p)) do
                assert.are_not.equal(one, entry, place)
            end
        end)

        it("keeps the lists' order of the Source text", function()
            p.profile =
                "actions.precombat=wait,enabled=0\nactions.b=slam\nactions=call_action_list,name=b\nactions+=/call_action_list,name=a\nactions.a=slam"
            T.Import(p)
            C.open(ARMS)
            assert.are.same({ "precombat", "b", "default", "a" }, C.m.order)
        end)

        it("shows an entry that does not say it is on as off, and leaves it so", function()
            p.lists.default[1].enabled, p.profile = nil, nil -- no text: the window is on the lists
            C.open(ARMS)
            assert.is_false(C.m:Rows()[1].enabled)
            C.m:SetEnabled(C.m:Rows()[2].id, false)
            C.accept()
            T.Import(p)
            assert.is_nil(p.lists.default[1].enabled)
        end)

        it(
            "reads a window that does not say it is on as on, as the engine does, and writes nothing into a saved entry",
            function()
                local d, words = p.lists.default, "moving||combat"
                d[1] = { action = "window", window_name = "burst" }
                d[2] = { action = "sequence", enabled = true, steps = { { action = "slam", criteria = words } } }
                local member = d[2].steps[1]
                assert.is_nil(C.ns.EntryTab.Shown(d[1]).enabled)
                assert.are.equal("moving|combat", C.ns.EntryTab.Shown(d[2]).steps[1].criteria)
                assert.are.equal(member, d[2].steps[1])
                assert.are.equal(words, member.criteria)
            end
        )

        it("writes nothing when the priority is another one by then, and makes none", function()
            local function edited()
                C.open(ARMS)
                C.m:Delete(C.m:Rows()[1].id)
            end
            local function refused(what)
                local was = copy(rawget(C.packs, ARMS))
                C.accept()
                assert.are.same(
                    { "This priority is not the one you opened any more. Nothing was changed." },
                    C.said,
                    what
                )
                assert.are.same(was, rawget(C.packs, ARMS))
                C.said = {}
            end
            edited()
            C.packs[ARMS] = nil
            refused("deleted")
            assert.is_nil(rawget(C.packs, ARMS))
            C.packs[ARMS] = p
            edited()
            C.packs[ARMS] = copy(saved) -- imported over, or put back to the shipped one
            refused("another one of its name")
            C.packs[ARMS] = p
            edited()
            p.lists.default[2].criteria = "moving"
            refused("an entry edited")
            edited()
            p.profile = "actions=slam"
            refused("another Source text")
            edited()
            local profile = C.Hekili.DB.profile
            C.Hekili.DB.profile = { packs = { [ARMS] = copy(p) }, specs = profile.specs } -- another profile
            local other = C.Hekili.DB.profile.packs[ARMS]
            local was, own = copy(other), copy(p)
            C.accept()
            C.Hekili.DB.profile = profile
            assert.are.same(was, other)
            assert.are.same(own, p)
            C.said = {}
            C.open("no such priority")
            assert.is_nil(C.dlg)
            assert.is_nil(rawget(C.packs, "no such priority"))
        end)

        it("follows a priority that has another name by then", function()
            C.open(ARMS)
            C.m:Delete(C.m:Rows()[1].id)
            C.ns.RenamePack(ARMS, "x")
            C.accept()
            assert.are.same({}, C.said)
            assert.are.equal(C.m.text, rawget(C.packs, "x").profile)
            assert.is_nil(rawget(C.packs, ARMS))
        end)

        it(
            "has Copy Priority in a built-in one's notice: what was edited goes on in the copy, the built-in stays",
            function()
                local was = copy(p)
                C.tab(ARMS).editPriority.func()
                local first = C.dlg
                first.view.m:Delete(first.view.m:Rows()[1].id)
                assert.is_truthy(C.input.notice:find("Built-in priority.", 1, true))
                C.input.noticeActions[1].onClick()
                assert.are.equal("copy", first.how)
                assert.are_not.equal(first, C.dlg)
                assert.are.equal("Arms (wowsims.com) (2)", C.input.subtitle)
                assert.is_nil(C.input.notice)
                assert.is_true(C.dlg.view.m.changed) -- Import's spaces in it, the same entries
                assert.are.equal(#p.lists.default - 1, #C.dlg.view.m.lists.default)
                C.m = C.dlg.view.m
                C.accept()
                assert.are.equal(C.m.text, rawget(C.packs, "Arms (wowsims.com) (2)").profile)
                assert.are.same(was, rawget(C.packs, ARMS))
            end
        )

        it("an accepted text waits until the lists change under it; a copy of the priority waits too", function()
            local T = C.ns.PriorityTab
            local function edit()
                C.open(ARMS)
                C.m:Delete(C.m:Rows()[1].id)
                C.accept()
            end
            edit()
            assert.are.equal("waiting", T.State(ARMS))
            C.tab(ARMS).editPriority.func() -- built-in: its notice has Copy Priority
            C.input.noticeActions[1].onClick()
            local copied = C.input.subtitle
            assert.are_not.equal(ARMS, copied)
            assert.are.equal("waiting", T.State(copied))
            assert.are.equal("Changes not imported yet. Press Import to use them.", C.input.notice)
            -- an entry edited on the Action Lists tab: Import would take that away, so it no longer only waits
            C.Hekili:WriteEntry(ARMS, "default", 2, { criteria = "moving" }, { criteria = true })
            assert.are.equal("differs", T.State(ARMS))
            assert.are.equal("waiting", T.State(copied))
        end)

        it("says when the Source text is not what runs", function()
            p.profile = p.profile .. "\nactions+=/slam"
            local tab = C.tab(ARMS)
            assert.is_truthy(
                tab.sourceState.name():find("This text differs from your action lists. Import replaces them.", 1, true)
            )
            assert.is_false(tab.sourceState.hidden())
            tab.editPriority.func()
            assert.is_truthy(
                C.input.notice:find("This text differs from your action lists. Import replaces them.", 1, true)
            )
            local rows = C.dlg.view.m:Rows()
            assert.are.equal(#p.lists.default + 1, #rows)
            assert.are.equal("slam", rows[#rows].text)
        end)

        it("starts from the action lists where there is no Source text; an edit accepted writes one", function()
            for _, text in ipairs({ false, "", " \n " }) do
                p.profile, p.lists.default[1].criteria = text or nil, "moving"
                C.open(ARMS)
                assert.are.equal("moving", C.m:Rows()[1].entry.criteria)
                assert.is_nil(C.input.notice:find("differs", 1, true))
                C.accept() -- only looked at
                assert.are.equal(text or nil, p.profile)
                C.m:SetEnabled(C.m:Rows()[2].id, false)
                C.accept()
                assert.are.equal(C.m.text, p.profile)
                assert.are.equal("waiting", T.State(ARMS))
            end
            assert.are.same({}, C.said)
        end)

        -- the player's own # lines in a Source text. Import makes a caption and a description of `# words` over an entry.
        local COMMENTED = table.concat({
            "# Opener::Rend, then wait",
            "actions=rend",
            "#actions+=/slam,if=moving",
            "actions+=/overpower,if=rage.current>30",
            "# one, two",
            "#mine",
            "",
            "# three",
            "actions+=/slam",
            '"# quoted"',
            "actions+=/call_action_list,name=b",
            "# the other list",
            "actions.b=whirlwind",
            "actions.b+=/slam",
            "# the end",
            "#",
        }, "\n")
        local function commented()
            p.profile = COMMENTED
            T.Import(p)
            C.open(ARMS)
        end
        -- the lines beginning with # in `text`, but `but`
        local function marks(text, but)
            local out = {}
            for line in text:gmatch("[^\n]+") do
                line = line:gsub('^"(#.*)"$', "%1")
                if line:find("^#") and line ~= but then
                    out[#out + 1] = line
                end
            end
            table.sort(out)
            return out
        end
        local function gone()
            local out = {}
            for i, note in ipairs(C.m.notes) do
                out[i] = note.gone and (note.line and "line " .. note.line or note.list .. " " .. note.index)
            end
            return out
        end

        it("keeps the player's # lines over their entries, and what Import makes of them stays the same", function()
            commented()
            assert.are.same({}, C.m.notes)
            assert.are.equal("three", C.m:Rows()[3].entry.description:match("three"))
            local text = C.m.text
            assert.are.same(marks(COMMENTED), marks(text))
            assert.is_nil(text:find("description", 1, true)) -- its words stand over it, not in it too
            C.accept()
            assert.are.equal(COMMENTED, p.profile) -- unchanged: not one letter
            C.m:Move(C.m:Rows()[3].id, "up")
            C.m:MoveTo(C.m:Rows()[1].id, "b")
            C.accept()
            assert.are.equal(
                table.concat({
                    "# one, two",
                    "#mine",
                    "",
                    "# three",
                    "actions=slam",
                    "#actions+=/slam,if=moving",
                    "actions+=/overpower,if=rage.current>30",
                    '"# quoted"',
                    "actions+=/call_action_list,name=b",
                    "# the other list",
                    "actions.b=whirlwind",
                    "actions.b+=/slam",
                    "# Opener::Rend, then wait",
                    "actions.b+=/rend",
                    "# the end",
                    "#",
                }, "\n"),
                p.profile
            )
            local before = places(p)
            T.Import(p)
            assert.are.equal(before["default 1"], p.lists.b[3])
            assert.are.equal(before["default 3"], p.lists.default[1])
            assert.are.equal("Opener", p.lists.b[3].caption)
            assert.are.equal("Rend, then wait", p.lists.b[3].description)
            C.open(ARMS)
            assert.are.same({}, C.m.notes)
            assert.are.equal(p.profile, C.m.text)
        end)

        it("tells before Accept which # line goes: with its entry, or for words of the player's own", function()
            commented()
            C.m:Delete(C.m:Rows()[2].id)
            assert.are.same({}, gone()) -- what stands over it is no word of its own: that stays
            assert.is_truthy(C.m.text:find("actions=rend\n#actions+=/slam,if=moving\n# one, two\n", 1, true))
            local id = C.m:Rows()[2].id
            local entry = { action = "slam", enabled = true, description = "new" }
            C.m:Replace(id, { entry = entry, changed = { description = true }, notes = {} })
            assert.are.same({ "default 3" }, gone())
            assert.is_truthy(C.m.text:find("actions+=/slam,description=new", 1, true))
            C.m:Replace(C.m:Rows()[3].id, { entry = C.m:Rows()[3].entry, changed = { criteria = true }, notes = {} })
            assert.are.same({ "default 3" }, gone())
            assert.is_truthy(C.m.text:find("#mine\n\nactions+=/slam", 1, true)) -- Import passes over these
            C.m:Duplicate(C.m:Rows()[1].id)
            assert.are.equal(1, select(2, C.m.text:gsub("# Opener", "")))
            assert.is_truthy(C.m.text:find("actions+=/rend,caption=Opener,description=Rend; then wait", 1, true))
            C.m:Delete(C.m:Rows()[1].id)
            assert.are.same({ "default 3", "default 1" }, gone())
            assert.is_nil(C.m.text:find("# Opener", 1, true))
        end)

        it("an accepted edit leaves every other line to the letter; a text always keeps an entry", function()
            local own = table.concat({
                "",
                "talents=1",
                "actions=rend,if=rage>5",
                "",
                "",
                '"actions+=/slam,label=Now"',
                "\t",
                "actions+=/open_window,name=not_there",
                "actions+=/flask,type=x",
                " actions.b+=/slam,if=a>b||c",
                "",
                "actions.b+=/overpower",
            }, "\n")
            p.profile = own
            T.Import(p)
            C.open(ARMS)
            assert.are.equal(own, C.m.text)
            C.m:SetEnabled(C.m:Rows()[1].id, false)
            C.accept()
            assert.are.equal((own:gsub("rend,if=rage>5", "rend,enabled=0,if=rage > 5")), p.profile)
            p.profile = "# a::b\nactions=rend\n\n#c"
            T.Import(p)
            C.open(ARMS)
            C.m:Delete(C.m:Rows()[1].id)
            C.accept()
            assert.are.equal("actions=wait,enabled=0\n\n#c", p.profile)
            T.Import(p)
            assert.is_nil(T.State(ARMS))
            assert.are.equal("wait", p.lists.default[1].action)
        end)

        it("in the Text view the # lines are the player's: typed, moved or deleted there, nothing is told", function()
            commented()
            local text = C.m.text:gsub("#mine\n", ""):gsub("# the end", "# new::one\nactions+=/heroic_strike\n# end")
            C.m:SetText(text)
            assert.are.same({}, C.m.notes)
            assert.are.equal("one", C.m:Rows()[5].entry.description)
            assert.are.equal(text, C.m.text) -- to the letter, also with an edit after it
            C.m:SetEnabled(C.m:Rows()[2].id, false)
            assert.are.equal(
                (text:gsub("overpower,if=rage.current>30", "overpower,enabled=0,if=rage.current > 30")),
                C.m.text
            )
            C.accept()
            T.Import(p)
            assert.are.equal("new", p.lists.default[5].caption)
        end)

        it(
            "a priority whose lists were edited on their tab before 1.3.0: Start from My Action Lists has both",
            function()
                p.profile = COMMENTED
                T.Import(p)
                local d = p.lists.default
                d[1], d[2] = d[2], d[1]
                d[3].criteria = "moving"
                d[4].description = "mine"
                local lists = copy(p.lists)
                C.open(ARMS)
                assert.are.equal(COMMENTED:match("actions=(%l+)"), C.m:Rows()[1].entry.action) -- the Source text
                local last = #C.input.noticeActions
                assert.are.equal("Start from My Action Lists", C.input.noticeActions[last].text)
                C.input.noticeActions[last].onClick()
                C.m = C.dlg.view.m
                assert.is_nil(C.input.notice:find("differs", 1, true))
                assert.are.equal("overpower", C.m:Rows()[1].entry.action)
                assert.are.same({}, gone())
                C.accept() -- without an edit
                assert.are.equal(
                    table.concat({
                        "#actions+=/slam,if=moving",
                        "actions=overpower,if=rage.current>30",
                        "# Opener::Rend, then wait",
                        "actions+=/rend",
                        "actions+=/slam,description=one; two three,if=moving", -- its words, in its new line
                        "#mine",
                        "",
                        "actions+=/call_action_list,name=b,description=mine",
                        "# the other list",
                        "actions.b=whirlwind",
                        "actions.b+=/slam",
                        "# the end",
                        "#",
                    }, "\n"),
                    p.profile
                )
                assert.is_nil(T.State(ARMS))
                assert.are.same(lists, p.lists)
            end
        )
    end)
end)
