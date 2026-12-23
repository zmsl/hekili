-- tests/Forever/apl_priority_texts_spec.lua (L2409 lane E3V, fix 1): what a player wrote in a Source text, kept or told. Random texts, the
-- same ones on each Lua: Import, Edit Priority's opening, its own text read again; then the kinds one by one.
local G = require("Forever.helpers.apl_golden")

local ARMS = "Arms (wowsims.com)"

local LINES = {
    "slam",
    "slam",
    "rend,if=rage>5",
    "rend,if=rage>=5&moving",
    "overpower,caption=own",
    "execute,description=mine,if=moving",
    "sequence,name=q%d:slam:rend",
    "strict_sequence,name=w%d,if=moving:slam",
    "sequence,name=x%d:slam:flask",
    "open_window,name=nobody",
    "window,name=burst,sec=5",
    "call_action_list,name=b",
    "run_action_list,name=c",
    "variable,name=v,value=1",
    "wait,sec=1",
    "bloodrage,enabled=0",
    'whirlwind,label="a, b"',
    "cleave,if=rage>5&(rage<9|moving)",
    "slam,if=cooldown>5",
    "slam,if=talent.anticipation",
    "slam,if=position_back|moving",
    "slam,if=rage//2>5",
    "slam,if=target.1.time_to_die>5",
    "heroism",
    "slam,moving=1",
    "pool_resource,for_next=1",
    "slam,interrupt_if=moving",
    "slam,target_if=max:debuff.rend.remains",
    "use_items,slots=trinket1",
    "wait_for_cooldown,name=slam",
    -- what Import has no ability for
    "flask,type=x",
    "food",
    "snapshot_stats",
    "augmentation",
    "use_item,name=nope",
    "use_item,effect_name=nope,if=moving",
    "slma,if=moving",
    "",
}
local DROPPED = { flask = true, food = true, snapshot_stats = true, augmentation = true, use_item = true, slma = true }
local OVER = {
    "# words",
    "# only words | pipe",
    "# cap::desc",
    "#nospace",
    "#",
    "# a, b; c",
    "# [123]::x",
    "# (open",
    "# x: y",
    "#actions+=/slam",
    "# a::b::c",
    "# --dash",
    "talents=1",
    "\tactions+=/overpower",
    "  actions+=/execute",
}
-- list names Import takes
local NAMES = { "default", "default", "b", "c", "precombat", "foot", "lost", "id", "1", "a.b", "a-b", "a+b", "lists" }

describe("a Source text the player wrote", function()
    local H, T, p, dlg, input
    local seed
    local function R(n)
        seed = (seed * 16807) % 2147483647
        return seed % n + 1
    end
    local function text()
        local out, seen = {}, {}
        for i = 1, 2 + R(10) do
            for _ = 1, R(3) - 1 do
                out[#out + 1] = R(2) == 1 and OVER[R(#OVER)] or nil
            end
            local name = NAMES[R(#NAMES)]
            out[#out + 1] = "actions"
                .. (name == "default" and "" or "." .. name)
                .. (seen[name] and "+=/" or "=")
                .. LINES[R(#LINES)]:format(i)
            seen[name] = true
        end
        if R(2) == 1 then
            out[#out + 1] = OVER[R(#OVER)]
        end
        return table.concat(out, "\n")
    end
    local function open()
        dlg = nil
        T.Open(ARMS, {})
        return dlg.view.m
    end
    -- every entry's line as Import would write it, and whether the engine takes it
    local function flat(lists)
        local out = {}
        for name, entries in pairs(lists) do
            for i, entry in ipairs(entries) do
                local shown = H.ns.EntryTab.Shown(entry)
                local line = H.ns.Apl.LineText(shown):gsub("%s", ""):gsub("|+", "|")
                -- the player's own words as they are: a blank or a = more is another word
                for _, key in ipairs({
                    "caption",
                    "description",
                    "label",
                    "icon",
                    "var_name",
                    "list_name",
                    "window_name",
                }) do
                    line = line .. "\n" .. (shown[key] and H.ns.Apl.LineText({ [key] = shown[key] }) or "")
                end
                out[#out + 1] = name .. " " .. i .. " " .. line
            end
        end
        table.sort(out)
        return table.concat(out, "\n")
    end
    local function plain(s)
        return flat((H.Hekili:ImportSimcAPL(nil, nil, s)))
    end
    -- the lines of `s` that are no entry
    local function others(s)
        local out = {}
        for line in s:gmatch("[^\n]+") do
            if not line:find("^[ +]?actions") then
                out[#out + 1] = line
            end
        end
        table.sort(out)
        return table.concat(out, "\n")
    end

    setup(function()
        H = G.boot("WARRIOR")
        T, p = H.ns.PriorityTab, rawget(H.Hekili.DB.profile.packs, ARMS)
        H.Hekili.Engine.Output.status.specID = p.spec
        H.ns.AplEditor.EditPriority.Open = function(i)
            input = i
            dlg = { view = { m = H.ns.AplEditor.PriorityModel.New(i) }, readOnly = false }
            function dlg.SetReadOnly() end
            return dlg
        end
    end)

    for _, c in ipairs({ { 60, "" }, { 1500, " #slow" } }) do
        local count = c[1]
        it("Import into a used priority is Import into an empty one: " .. count .. " texts" .. c[2], function()
            seed = 11
            for _ = 1, count do
                -- what was there: a text of its own, or the same with a few lines others, as a player types them
                local before, now = text(), text()
                before = R(3) == 1 and before
                    or (
                        now:gsub("rage", "rage.current", 1)
                            :gsub("slam", "rend", 1)
                            :gsub("words", "wo rds")
                            :gsub("a, b", "a,b")
                    )
                p.profile = before
                T.Import(p)
                for _, entries in pairs(p.lists) do
                    local e = entries[R(#entries)]
                    if e.enabled == false then
                        e.enabled = ({ true, false })[R(2)] -- the third: it does not say
                    elseif R(4) == 1 then
                        e.criteria = "talent.anticipation||cooldown>5"
                    end
                end
                p.profile = now
                T.Import(p)
                assert.are.equal(plain(now), flat(p.lists), before .. "\n-- then\n" .. now)
                assert.is_false(T.Import(p), now)
                assert.is_nil(T.State(ARMS), now)
            end
        end)

        it(
            "opens with every line in it, reads its own text, and nothing is told: " .. count .. " texts" .. c[2],
            function()
                seed = 7
                for _ = 1, count do
                    local s = text()
                    p.profile = s
                    T.Import(p)
                    local m = open()
                    assert.are.same({}, m.notes, s)
                    assert.is_true(m.accept, s .. "\n" .. tostring(m.reason))
                    assert.are.equal(others(s), others(m.text), s)
                    assert.are.equal(plain(s), plain(m.text), s)
                    -- the words Import drops too
                    for word in s:gmatch("actions[^\n=]*=/?(%l[%l_]+)") do
                        if DROPPED[word] then
                            assert.is_truthy(m.text:find("=/?" .. word), word .. " is gone from\n" .. s)
                        end
                    end
                    local own = m.text
                    assert.is_true((m:SetText(own .. "actions.zz=slam\n")), s)
                    assert.is_nil(m.typed)
                    assert.are.equal(others(own), others(m.text), s)
                    assert.is_true(m.accept)
                end
            end
        )
    end

    it("Import puts right what a saved entry says otherwise, and switches off what its log calls disabled", function()
        p.profile = "actions=slam\nactions+=/rend"
        T.Import(p)
        local d = p.lists.default
        d[1].criteria = "talent.anticipation"
        d[2] = { action = "open_window", window_name = "nobody", enabled = true }
        p.profile = "actions=slam,if=talent.anticipation\nactions+=/open_window,name=nobody"
        assert.is_true(T.Import(p))
        assert.are.equal("talent.anticipation.enabled", p.lists.default[1].criteria)
        assert.is_false(p.lists.default[2].enabled)
        assert.is_truthy(p.warnings:find("entry disabled", 1, true))
        assert.is_false(T.Import(p))
    end)

    it("Import takes a change of blanks or of = in what the player wrote; a condition's spelling is none", function()
        local function twice(before, now)
            p.profile = before
            T.Import(p)
            local was = p.lists.default[1]
            p.profile = now
            local changed = T.Import(p)
            assert.are.equal(H.ns.Apl.Unparse((H.Hekili:ImportSimcAPL(nil, nil, now))), H.ns.Apl.Unparse(p.lists), now)
            assert.is_nil(T.State(ARMS), now)
            assert.is_false(T.Import(p), now)
            return changed, was == p.lists.default[1]
        end
        for _, c in ipairs({
            { "actions=slam,caption=BigHit", "actions=slam,caption=Big Hit" },
            { "actions=slam,label=Rank1", "actions=slam,label=Rank 1" },
            { 'actions=slam,label="a,b"', 'actions=slam,label="a, b"' },
            { "actions=slam,description=nowhere", "actions=slam,description=now here" },
            { "# use nowhere\nactions=slam", "# use now here\nactions=slam" },
            { "# a == b\nactions=slam", "# a = b\nactions=slam" },
            { "# a::b c\nactions=slam", "# a::bc\nactions=slam" },
            { "actions=slam,icon=Interface\\Icons\\ab", "actions=slam,icon=Interface\\Icons\\a b" },
            { "actions=variable,name=ab,value=1", "actions=variable,name=a b,value=1" },
            { "actions=call_action_list,name=a-b", "actions=call_action_list,name=a - b" },
            { "actions=variable,name=x,value=1 0", "actions=variable,name=x,value=10" }, -- a blank between two words is no spelling
            { "actions=sequence,name=q:slam,label=a-b:rend", "actions=sequence,name=q:slam,label=a - b:rend" },
        }) do
            local changed, same = twice(c[1], c[2])
            assert.is_true(changed, c[2])
            assert.is_false(same, c[2])
        end
        local changed, same = twice("actions=slam,if=rage>5&moving", "actions=slam,if= rage  > 5 &moving")
        assert.is_false(changed)
        assert.is_true(same)
        p.lists.default[1].criteria = "rage==5" -- never compares two numbers; the text says what does
        p.profile = "actions=slam,if=rage=5"
        assert.is_true(T.Import(p))
        assert.are.equal("rage = 5", p.lists.default[1].criteria)
    end)

    it("Accept leaves an indented first line what it is: a line Import skips", function()
        p.profile = "actions=slam\n\tactions+=/overpower\nactions+=/rend"
        T.Import(p)
        local m = open()
        assert.is_true(m:Delete(m:Rows()[1].id))
        input.onAccept(m:Result())
        T.Import(p)
        assert.are.equal("rend", p.lists.default[1].action)
        assert.is_nil(p.lists.default[2])
        assert.are.equal("\tactions+=/overpower\nactions=rend", p.profile:match("^(.-rend)"))
    end)

    it("keeps an entry's own caption under words that give it none", function()
        p.profile = "# only words\nactions=slam,caption=MINE\nactions+=/rend"
        T.Import(p)
        local m = open()
        assert.is_true(m:Delete(m:Rows()[2].id))
        assert.is_truthy(m.text:find("# only words\nactions=slam,caption=MINE\n", 1, true))
        input.onAccept(m:Result())
        T.Import(p)
        assert.are.equal("MINE", p.lists.default[1].caption)
        assert.are.equal("only words", p.lists.default[1].description)
    end)

    it("keeps the word Import has no ability for, says that it is skipped, and imports what it did", function()
        local s =
            "actions.precombat=flask,type=x\nactions.precombat+=/food\nactions=use_item,name=nope\nactions+=/slma\nactions+=/slam"
        p.profile = s
        T.Import(p)
        assert.are.same((H.Hekili:ImportSimcAPL(nil, nil, s)), p.lists)
        assert.is_nil(p.lists.precombat[1].action)
        local m = open()
        local function line(n)
            local row = m:Rows()[n]
            return row.text .. " " .. (row.issues[1] and row.marker .. " " .. row.issues[1].code or "")
        end
        assert.are.equal("use_item,enabled=0,name=nope warning skipped", line(1))
        assert.are.equal("slma warning skipped", line(2))
        assert.are.equal("slam ", line(3))
        m:ShowList("precombat")
        assert.are.equal("flask,type=x warning skipped", line(1))
        assert.are.equal("food warning skipped", line(2))
        assert.are.equal(4, m.warnings)
        m:ShowList("default")
        m:Delete(m:Rows()[3].id)
        input.onAccept(m:Result())
        assert.is_truthy(p.profile:find("actions.precombat=flask,type=x\nactions.precombat+=/food", 1, true))
        T.Import(p)
        assert.is_nil(p.lists.precombat[1].action)
        assert.are.equal("x", p.lists.precombat[1].type)
        -- the word went out of the text too: it is an entry without an ability, and still reads
        p.profile = "actions.precombat=,type=x\nactions=slam\nactions+=/"
        T.Import(p)
        m = open()
        assert.are.equal("slam ", line(1))
        assert.are.equal(" warning no_action", line(2))
        assert.is_true((m:SetText(m.text .. "actions+=/rend\n")))
        assert.is_true(m.accept)
    end)

    it("keeps the lines Import passes over; a new one is a fault", function()
        p.profile = 'warrior="x"\ntalents=1\nactions=slam\n\tactions+=/overpower\nactions+=/rend\nhead=foo,id=1'
        T.Import(p)
        local m = open()
        assert.are.same({}, m.notes)
        m:Move(m:Rows()[2].id, "up")
        assert.are.equal(
            '\tactions+=/overpower\nactions=rend\nwarrior="x"\ntalents=1\nactions+=/slam\nactions.precombat=wait,enabled=0\nhead=foo,id=1\n',
            m.text
        )
        m:SetText(m.text .. "actoins+=/slam\n")
        assert.is_false(m.accept)
        assert.are.equal("no_entry 8", m.issues[1].code .. " " .. m.issues[1].line)
        m:SetText(m.typed:gsub("actoins", "actions"))
        assert.is_true(m.accept)
        m:Delete(m:Rows()[2].id)
        assert.are.equal("comment default 2", m.notes[1].code .. " " .. m.notes[1].list .. " " .. m.notes[1].index)
    end)

    it(
        "an entry that opens a window typed before the window's own line stays on, and Issues says what Import would do",
        function()
            p.profile = "actions=slam"
            T.Import(p)
            local m = open()
            local function issues()
                local out = {}
                for i, issue in ipairs(m.issues) do
                    out[i] = issue.list .. " " .. issue.index .. " " .. H.ns.Apl.Docs.IssueText(issue)
                end
                return table.concat(out, "\n")
            end
            local OFF = "Import switches this entry off"
            assert.is_true((m:SetText("actions=open_window,name=burst\nactions+=/close_window,name=burst,enabled=0\n")))
            assert.is_truthy(
                m.text:find("actions=open_window,name=burst\nactions+=/close_window,name=burst,enabled=0\n", 1, true),
                m.text
            )
            assert.are.equal(
                "default 1 "
                    .. OFF
                    .. ": no entry sets up the rotation window burst.\ndefault 2 Unknown name here: burst. Check its spelling.",
                issues()
            )
            -- the window with conditions is none: Import switches it off, and what opens it with it
            local WINDOW = "actions.windows=window,name=burst,duration=5"
            assert.is_true((m:SetText(m.text .. WINDOW .. ",if=moving\n")))
            assert.is_truthy(
                issues():find("windows 1 " .. OFF .. ". Take these out of its text: Conditions.", 1, true),
                issues()
            )
            assert.is_true((m:SetText((m.text:gsub("actions%.windows.*$", "")) .. WINDOW .. "\n")))
            assert.are.equal("", issues())
            assert.is_nil(m.text:find("open_window,name=burst,enabled=0", 1, true))
            input.onAccept(m:Result())
            T.Import(p)
            assert.is_true(p.lists.default[1].enabled)
            assert.is_false(p.lists.default[2].enabled)
        end
    )

    it("an action list may have any name Import takes", function()
        for _, name in ipairs(NAMES) do
            p.profile = ("actions=call_action_list,name=%s\n# over\nactions.%s+=/slam\n#x\nactions.%s+=/rend"):format(
                name,
                name,
                name
            )
            T.Import(p)
            local m = open()
            assert.are.same({}, m.notes, name)
            assert.is_true(m:ShowList(name) or name == "default", name)
            assert.is_truthy(m.text:find("# over\nactions", 1, true), name)
            local rows = m:Rows()
            m:Move(rows[#rows].id, "up")
            assert.is_true(m:Duplicate(rows[#rows].id))
            assert.is_true((m:SetText(m.text .. "actions+=/overpower\n")), name)
        end
    end)

    it("a list nobody calls that was removed stays gone after Import", function()
        p.profile = "actions=slam\nactions.spare=rend"
        T.Import(p)
        local m = open()
        assert.is_true(m:DeleteList("spare", "delete"))
        input.onAccept(m:Result())
        assert.is_true(T.Import(p))
        assert.is_nil(rawget(p.lists, "spare"))
    end)

    it("the same entry in two lists: each list keeps its own", function()
        for _, other in ipairs({ "default", "b", "c" }) do -- whichever Lua takes first
            p.profile = "actions.default=slam\nactions.b=slam\nactions.c=slam"
            T.Import(p)
            local was = { default = p.lists.default[1], b = p.lists.b[1], c = p.lists.c[1] }
            p.profile = p.profile:gsub(other .. "=slam", other .. "=rend")
            T.Import(p)
            for name, entry in pairs(was) do
                assert.are.equal(name ~= other, entry == p.lists[name][1], name)
            end
        end
    end)
end)
