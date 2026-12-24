-- tests/Forever/source_sync_spec.lua (1.3.0, lane EDITORS-SOURCE): an edit on the Action Lists tab shows in the Source text when the two said
-- the same before it, and only in the lines it is about; else it stays in the lists. By the tab's own buttons and the one writer of an entry.
local G = require("Forever.helpers.apl_golden")

local ARMS = "Arms (wowsims.com)"

-- as a player may write one: blanks, quotes, a list in two parts, lines that are no entry
local OWN = table.concat({
    "talents=1",
    "# Opener::Rend, then wait",
    "actions=rend,if=rage>5",
    "",
    "#actions+=/slam,if=moving",
    "actions+=/overpower,if=rage.current>30",
    "# one",
    "#mine",
    '"actions+=/slam,label=Now"',
    "actions.b=whirlwind,if=rage>25",
    "",
    "# back again",
    "actions+=/call_action_list,name=b",
    "actions+=/flask,type=x",
    " actions.b+=/slam,if=rage>=5",
    "# the end",
}, "\n")

for _, vm in ipairs({ "", " #puc" }) do
    describe("the Source text follows the Action Lists tab:" .. vm, function()
        local H, T, p, args
        local was

        local function copy(v)
            local out = v
            if type(v) == "table" then
                out = {}
                for k, x in pairs(v) do
                    out[k] = copy(x)
                end
            end
            return out
        end
        local function find(t, key, seen)
            if type(t) ~= "table" or seen[t] then
                return nil
            end
            seen[t] = true
            local o = rawget(t, key)
            if type(o) == "table" and o.args and o.args.lists then
                return o.args
            end
            for _, v in pairs(t) do
                local got = find(v, key, seen)
                if got then
                    return got
                end
            end
        end
        lazy_setup(function()
            H = G.boot("WARRIOR")
            p = rawget(H.Hekili.DB.profile.packs, ARMS)
            H.Hekili.Engine.Output.status.specID = p.spec
            T = H.ns.PriorityTab
            H.Hekili:EmbedPackOptions()
            args = assert(find(H.Hekili.Options.args.packs, ARMS, {})).lists.args
            -- the buttons that delete ask over the options window (options_tools_spec.lua clicks them): here the player says Delete at once
            H.env.LibStub("AceConfigDialog-3.0").OpenFrames.Hekili = {}
            H.ns.UIKit.Prompt.Open = function(o)
                o.onAccept({ choice = "go" })
            end
            was = copy(H.Hekili.DB.profile)
        end)
        local function pick(list, index)
            H.Hekili:SetPackOption({ "packs", ARMS, "lists", "listName" }, list)
            H.Hekili:SetPackOption({ "packs", ARMS, "lists", "actionID" }, ("%04d"):format(index))
        end
        local function press(button, list, index)
            pick(list, index)
            button.func()
        end
        local function given(text)
            p.profile = text or OWN
            T.Import(p)
            assert.is_nil(T.State(ARMS))
        end
        -- OWN with the lines `changes` = { [number] = text, or false }
        local function own(changes)
            local out, n = {}, 0
            for line in (OWN .. "\n"):gmatch("([^\n]*)\n") do
                n = n + 1
                if changes[n] ~= false then
                    out[#out + 1] = changes[n] or line
                end
            end
            return table.concat(out, "\n")
        end
        local function same(want)
            assert.are.equal(want, p.profile)
            assert.is_nil(T.State(ARMS))
            local lists = copy(p.lists)
            assert.is_false(T.Import(p)) -- there is nothing to import
            assert.are.same(lists, p.lists)
        end

        it("an entry's options: its line alone, what stands over it stays", function()
            given()
            H.Hekili:WriteEntry(ARMS, "default", 2, { criteria = "moving" }, { criteria = true })
            same(own({ [6] = "actions+=/overpower,if=moving" }))
            H.Hekili:WriteEntry(ARMS, "b", 2, { enabled = false }, { enabled = true })
            same(own({ [6] = "actions+=/overpower,if=moving", [15] = " actions.b+=/slam,enabled=0,if=rage >= 5" }))
        end)

        it(
            "an entry whose # line gives it a caption and a description keeps that line until one of them is another",
            function()
                given()
                H.Hekili:WriteEntry(ARMS, "default", 1, { criteria = "moving" }, { criteria = true })
                same(own({ [3] = "actions=rend,if=moving" }))
                H.Hekili:WriteEntry(ARMS, "default", 1, { caption = "First" }, { caption = true })
                same(own({ [2] = false, [3] = "actions=rend,caption=First,description=Rend; then wait,if=moving" }))
                H.Hekili:WriteEntry(ARMS, "default", 3, {}, { description = true })
                same(own({
                    [2] = false,
                    [3] = "actions=rend,caption=First,description=Rend; then wait,if=moving",
                    [7] = false,
                    [9] = "actions+=/slam,label=Now",
                }))
            end
        )

        it("the word of a line Hekili has no ability for stays in it", function()
            given()
            H.Hekili:WriteEntry(ARMS, "default", 5, { label = "x" }, { label = true })
            same(own({ [14] = "actions+=/flask,label=x,type=x" }))
        end)

        it("moved up and down: the entry goes with its # lines, also past a line of another list", function()
            given()
            press(args.moveUpBtn, "default", 2)
            same(table.concat({
                "talents=1",
                "#actions+=/slam,if=moving",
                "actions=overpower,if=rage.current>30",
                "",
                "# Opener::Rend, then wait",
                "actions+=/rend,if=rage>5",
                "# one",
                "#mine",
                '"actions+=/slam,label=Now"',
                "actions.b=whirlwind,if=rage>25",
                "",
                "# back again",
                "actions+=/call_action_list,name=b",
                "actions+=/flask,type=x",
                " actions.b+=/slam,if=rage>=5",
                "# the end",
            }, "\n"))
            given()
            press(args.moveDownBtn, "default", 3)
            same(own({
                [7] = "# back again",
                [8] = false,
                [9] = "actions+=/call_action_list,name=b",
                [12] = "# one\n#mine",
                [13] = '"actions+=/slam,label=Now"',
            }))
        end)

        it("deleted: its line and the words over it; a line Import passes over stays", function()
            given()
            press(args.delActionBtn, "default", 3)
            same(own({ [7] = false, [9] = false }))
            press(args.delActionBtn, "default", 1)
            same(own({
                [2] = false,
                [3] = false,
                [6] = "actions=overpower,if=rage.current>30",
                [7] = false,
                [9] = false,
            }))
        end)

        it("the delete question has the words that go from the Source text, and only then", function()
            local plain = "Delete this entry?"
            local more = plain .. "\n\nIts comment in the Source text will be deleted too: "
            local function asks(list, index)
                return T.DeleteQuestion(ARMS, list, index)
            end
            given()
            assert.are.equal(more .. "Opener::Rend, then wait", asks("default", 1))
            assert.are.equal(plain, asks("default", 2)) -- #actions+= stays
            assert.are.equal(more .. "one", asks("default", 3)) -- #mine stays
            assert.are.equal(more .. "back again", asks("default", 4))
            assert.are.equal(plain, asks("b", 1))
            -- a text that said something else keeps its lines
            H.Hekili:WriteEntry(ARMS, "default", 2, { criteria = "moving" }, { criteria = true })
            p.profile = OWN
            assert.are.equal(plain, asks("default", 1))
            p.profile = ""
            assert.are.equal(plain, asks("default", 1))
            -- the entry's own description is in its line
            given("actions=rend,description=mine\nactions+=/slam")
            assert.are.equal(plain, asks("default", 1))
            -- more than one line, a sign the client would read, and a long one: cut between two letters
            given("# a||cff\r\n\n# b |r\nactions=rend\n# " .. ("é"):rep(60) .. "\nactions+=/slam")
            assert.are.equal(more .. "a||cff b ||r", asks("default", 1))
            local cut = asks("default", 2):sub(#more + 1)
            assert.are.equal("...", (cut:gsub("é", "")))
            assert.is_true(#cut % 2 == 1 and #cut > 60 and #cut < 90)
            given()
        end)

        it("the question about a whole list has the comments of all its entries, and only then", function()
            local plain = "Delete this action list?"
            local function asks(list)
                return T.DeleteQuestion(ARMS, list)
            end
            given()
            assert.are.equal(plain, asks("b"))
            given(
                "# first\nactions=call_action_list,name=b\n# one\nactions.b=rend\n#mine\nactions.b+=/slam\n# two\nactions.b+=/execute"
            )
            assert.are.equal(plain .. "\n\nIts comment in the Source text will be deleted too: one two", asks("b"))
            press(args.delListBtn, "b", 1)
            assert.are.equal("# first\nactions=call_action_list,name=b\n#mine", p.profile)
            given()
        end)

        it("a new entry, a new list and a deleted one", function()
            given()
            H.Hekili:WriteEntry(
                ARMS,
                "default",
                3,
                { action = "execute", enabled = true },
                { action = true, enabled = true },
                true
            )
            assert.are.equal("slam", p.lists.default[4].action)
            same(own({ [6] = "actions+=/overpower,if=rage.current>30\nactions+=/execute" }))
            H.Hekili:WriteEntry(
                ARMS,
                "default",
                1,
                { action = "execute", enabled = true },
                { action = true, enabled = true },
                true
            )
            assert.are.equal("actions=execute", p.profile:match("talents=1\n([^\n]*)"))
            assert.is_nil(T.State(ARMS))
            given()
            H.Hekili:SetPackOption({ "packs", ARMS, "lists", "newListName" }, "c")
            args.newListGroup.args.createList.func()
            H.Hekili:WriteEntry(ARMS, "c", 1, { action = "slam", enabled = true }, { action = true, enabled = true })
            args.newActionGroup.args.createEntry.func()
            H.Hekili:WriteEntry(ARMS, "c", 2, { action = "rend", enabled = true }, { action = true, enabled = true })
            same(own({ [16] = "actions.c=slam\nactions.c+=/rend\n# the end" }))
            press(args.delListBtn, "b", 1)
            same(own({ [10] = false, [15] = false, [16] = "actions.c=slam\nactions.c+=/rend\n# the end" }))
        end)

        it("a priority of a specialization that is not played follows as well", function()
            given()
            local status = H.Hekili.Engine.Output.status
            local spec = status.specID
            status.specID = -1
            press(args.delActionBtn, "default", 5)
            status.specID = spec
            same(own({ [14] = false }))
        end)

        it("where the text said something else, the edit is in the lists alone", function()
            for _, text in ipairs({ OWN .. "\nactions+=/execute", OWN:gsub("flask", "food"), "foo", "", " \n" }) do
                given()
                -- in play, and in the text as typed, not imported
                p.lists.default[5].action = "flask" -- what an entry can keep that Import has no ability for
                p.profile = text
                H.Hekili:WriteEntry(ARMS, "default", 1, { criteria = "moving" }, { criteria = true })
                press(args.moveUpBtn, "default", 2)
                press(args.delActionBtn, "default", 3)
                assert.are.equal(text, p.profile)
                assert.are.equal("rend", p.lists.default[2].action)
                assert.are.equal("moving", p.lists.default[2].criteria)
            end
        end)

        it("an entry Import would switch off, or on again, is what the tab says", function()
            given("actions=slam\nactions+=/open_window,name=burst\nactions.windows=window,name=burst,duration=5")
            press(args.delListBtn, "windows", 1)
            assert.is_true(p.lists.default[2].enabled)
            assert.is_nil(T.State(ARMS))
            given("actions=slam\nactions+=/open_window,name=burst")
            assert.is_false(p.lists.default[2].enabled)
            H.Hekili:SetPackOption({ "packs", ARMS, "lists", "newListName" }, "windows")
            args.newListGroup.args.createList.func()
            local window = { action = "window", window_name = "burst", duration = "5", enabled = true }
            local keys = { action = true, window_name = true, duration = true, enabled = true }
            H.Hekili:WriteEntry(ARMS, "windows", 1, window, keys)
            assert.is_false(p.lists.default[2].enabled)
            same(
                "actions=slam\nactions+=/open_window,name=burst,enabled=0\nactions.windows=window,name=burst,duration=5"
            )
        end)

        it(
            "of three sequences with one name Import takes one; when that goes the others stay off, in the text too",
            function()
                given(
                    "actions=slam\nactions.a=sequence,name=q:slam\nactions.b=sequence,name=q:slam\nactions.c=sequence,name=q:slam"
                )
                local on
                for _, list in ipairs({ "a", "b", "c" }) do
                    on = p.lists[list][1].enabled and list or on
                end
                press(args.delListBtn, on, 1)
                assert.is_nil(T.State(ARMS))
                assert.are.equal(2, select(2, p.profile:gsub("sequence,name=q,enabled=0:slam", "")))
            end
        )

        it("nothing else of the profile changes", function()
            given()
            local before = copy(H.Hekili.DB.profile)
            press(args.moveUpBtn, "default", 2)
            press(args.moveDownBtn, "default", 1)
            local now = copy(H.Hekili.DB.profile)
            assert.are.equal(before.packs[ARMS].profile, now.packs[ARMS].profile)
            assert.are.same(before, now)
            for name in pairs(now.packs) do
                assert.is_truthy(was.packs[name], name)
            end
        end)

        local LINES = {
            "slam",
            "slam",
            "rend,if=rage>5",
            "overpower,caption=own",
            "execute,description=mine,if=moving",
            "sequence,name=q:slam:rend",
            "open_window,name=burst",
            "call_action_list,name=b",
            "bloodrage,enabled=0",
            'whirlwind,label="a, b"',
            "slam,if=rage//2>5",
            "slam,if=position_back|moving",
            "slam,target_if=max:debuff.rend.remains",
            "flask,type=x",
            "food",
            "slma,if=moving",
            "heroism",
            "",
        }
        local OVER = {
            "# words",
            "# cap::desc",
            "#nospace",
            "# a, b; c",
            "#actions+=/slam",
            "talents=1",
            "",
            '"# quoted"',
            "  actions+=/execute",
        }
        local NAMES = { "default", "default", "b", "precombat", "windows", "a.b" }

        for _, c in ipairs({ { 40, "" }, { 600, " #slow" } }) do
            it("tab edits, typed texts, Accept and Import in any order: " .. c[1] .. " rounds" .. c[2], function()
                local seed, dlg, input = 5, nil, nil
                local function R(n)
                    seed = (seed * 16807) % 2147483647
                    return seed % n + 1
                end
                H.ns.AplEditor.EditPriority.Open = function(i)
                    input, dlg = i, { view = { m = H.ns.AplEditor.PriorityModel.New(i) }, SetReadOnly = function() end }
                    function dlg.Close() end
                    function dlg.view:Type(text)
                        self.m:SetText(text)
                    end
                    return dlg
                end
                local function entry(name)
                    return (name == "windows" and "window,name=burst,duration=5" or LINES[R(#LINES)])
                end
                local function typed()
                    local out, seen = {}, {}
                    for _ = 1, 3 + R(8) do
                        for _ = 1, R(3) - 1 do
                            out[#out + 1] = OVER[R(#OVER)]
                        end
                        local name = NAMES[R(#NAMES)]
                        if not (name == "windows" and seen[name]) then
                            local head = name == "default" and "actions" or "actions." .. name
                            out[#out + 1] = head .. (seen[name] and "+=/" or "=") .. entry(name)
                            seen[name] = true
                        end
                    end
                    out[#out + 1] = R(2) == 1 and OVER[R(#OVER)] or nil
                    return table.concat(out, "\n")
                end
                -- the lines of `text` that are no entry and give none its words, each as often as it is there
                local function notes(text)
                    local out = {}
                    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
                        if not line:find("^[ +]?actions") and not line:find('^"?# ') then
                            out[#out + 1] = line
                        end
                    end
                    table.sort(out)
                    return table.concat(out, "\n")
                end
                local function all(text)
                    local out = {}
                    for line in text:gmatch("[^\n]+") do
                        out[line] = (out[line] or 0) + 1
                    end
                    return out
                end
                local function tab()
                    local names = {}
                    for name, entries in pairs(p.lists) do
                        names[#names + 1] = entries[1] and name or nil
                    end
                    table.sort(names)
                    local name = names[R(#names)]
                    local n, what = #p.lists[name], R(8)
                    local at = R(n)
                    if what == 1 and n > 1 and at > 1 then
                        press(args.moveUpBtn, name, at)
                    elseif what == 2 and at < n then
                        press(args.moveDownBtn, name, at)
                    elseif what == 3 and n > 1 then
                        press(args.delActionBtn, name, at)
                    elseif what == 4 and name ~= "default" and name ~= "precombat" then
                        press(args.delListBtn, name, 1)
                    elseif what == 5 and not rawget(p.lists, "new") then
                        H.Hekili:SetPackOption({ "packs", ARMS, "lists", "newListName" }, "new")
                        args.newListGroup.args.createList.func()
                    elseif what == 6 then
                        H.Hekili:WriteEntry(
                            ARMS,
                            name,
                            at,
                            { action = "slam", enabled = true },
                            { action = true, enabled = true },
                            true
                        )
                    else
                        local key = ({ "criteria", "caption", "description", "label", "enabled" })[R(5)]
                        local value = ({ "moving", "Other", "mine, too", false })[R(4)]
                        if key == "enabled" then
                            value = R(2) == 1
                        end
                        H.Hekili:WriteEntry(ARMS, name, at, { [key] = value or nil }, { [key] = true })
                    end
                    return what
                end
                for round = 1, c[1] do
                    given(typed())
                    for step = 1, 6 do
                        local text, where = p.profile, "round " .. round .. " step " .. step .. "\n" .. p.profile
                        local stood, what = T.State(ARMS), R(6)
                        if what < 5 then
                            local does = tab()
                            where = where .. "\n-- edit " .. does .. "\n" .. p.profile
                            if stood then
                                assert.are.equal(text, p.profile, where)
                            else
                                assert.is_nil(T.State(ARMS), where)
                                assert.are.equal(notes(text), notes(p.profile), where)
                                if does ~= 4 then -- one entry: two lines are others at most, and the words over it
                                    local before, now, gone = all(text), all(p.profile), 0
                                    for line, times in pairs(before) do
                                        if not line:find('^"?# ') then
                                            gone = gone + math.max(0, times - (now[line] or 0))
                                        end
                                    end
                                    assert.is_true(gone <= 2, where)
                                end
                            end
                        elseif what == 5 then
                            p.profile = R(2) == 1 and typed() or p.profile .. "\nactions+=/slam"
                        else
                            T.Open(ARMS, {})
                            local more = R(2) == 1 and dlg.view.m.input.noticeActions
                            if stood == "differs" and more then
                                more[#more].onClick() -- Start from My Action Lists
                                assert.is_nil(
                                    dlg.view.m.input.notice and dlg.view.m.input.notice:find("differs", 1, true),
                                    where
                                )
                                input.onAccept(dlg.view.m:Result())
                                assert.is_nil(T.State(ARMS), where .. "\n-- from the lists\n" .. p.profile)
                                assert.are.equal(notes(text), notes(p.profile), where)
                            else
                                -- in the window: as an edit on the tab, by the text it is on
                                local m = dlg.view.m
                                assert.are.equal(text, m.text, where)
                                local rows, does = m:Rows(), R(7)
                                local row = rows[R(#rows)]
                                if does == 1 then
                                    m:SetEnabled(row.id, not row.enabled)
                                elseif does == 2 then
                                    m:Place(row.id, "after", rows[R(#rows)].id)
                                elseif does == 3 then
                                    m:Delete(row.id, "delete")
                                elseif does == 4 then
                                    m:Duplicate(row.id)
                                elseif does == 5 then
                                    m:Add({ entry = { action = "slam", enabled = true } })
                                elseif does == 6 then
                                    m:MoveToNew(row.id, "fresh", "delete")
                                else
                                    m:SetText(m.text .. "\n\nactions+=/slam")
                                end
                                input.onAccept(m:Result())
                                where = where .. "\n-- window " .. does .. "\n" .. p.profile
                                if does == 7 then
                                    assert.are.equal(text .. "\n\nactions+=/slam", p.profile, where)
                                else
                                    assert.are.equal(notes(text), notes(p.profile), where)
                                end
                                -- the text reads as the window showed it, and each entry has its line
                                local again, got =
                                    T.Parse(
                                        m.text,
                                        setmetatable({}, {
                                            __index = function()
                                                return true
                                            end,
                                        })
                                    ), {}
                                for name, entries in pairs(m.lists) do
                                    for i, r in ipairs(entries) do
                                        local e = again[name] and again[name][i]
                                        got[#got + 1] = not (e and e.action == r.entry.action) and name .. i or nil
                                    end
                                end
                                assert.are.same({}, got, where)
                            end
                        end
                        if R(3) == 1 then
                            T.Import(p)
                            assert.is_nil(T.State(ARMS), where)
                        end
                    end
                end
            end)
        end
    end)
end
