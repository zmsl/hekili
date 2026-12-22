-- tests/Forever/apl_edit_conditions_real_spec.lua (L2409 lane E1M, code design 2.6, 8; matrix V7, V15, V16, V46, V58, V64):
-- Edit Conditions' model (src/Hekili/UI/Kit/AplEditor/ConditionModel.lua) over the real contract.
--   * each operation, on names made here: the text it writes, and what the row then says;
--   * every condition and expression of every shipped priority, with the names and words the game gives the editors
--     (Options/AplInput.lua): opened and accepted it is the same bytes, and each row's parts lie where the row says;
--   * seeded random edits through the model's own calls: the text loads in the shipped compiler (the judge), means there
--     what the tree says with every bracket written, and opens again as the same tree.
-- APL_VARIANTS_SCALE multiplies the seeded count for the runner tier. Both VMs (#puc), the shipped texts on LuaJIT alone.
local G = require("Forever.helpers.apl_golden")

local SCALE = tonumber(os.getenv("APL_VARIANTS_SCALE") or "") or 1
local ROUNDS = 400 * SCALE

-- the contract and the editors alone, the words as their own English
local function load()
    local words = setmetatable({}, {
        __index = function(_, k)
            return k
        end,
    })
    local ns = { L = words }
    for _, f in ipairs({
        "Engine/Schema/Apl.lua",
        "Engine/Schema/AplCondition.lua",
        "Engine/Schema/AplDocs.lua",
        "UI/Kit/AplEditor/Common.lua",
        "UI/Kit/AplEditor/ConditionModel.lua",
    }) do
        assert(loadfile("src/Hekili/" .. f))("Hekili", ns)
    end
    return ns.Apl, ns.AplEditor
end
local Apl, E = load()
local C, Docs = Apl.Condition, Apl.Docs

local CHOICES = { { key = "help", text = "Help", write = "'help'" }, { key = "none", text = "None", write = "'none'" } }
local ITEMS = {
    aura = { { key = "a" }, { key = "b" }, { key = "c", copy = "c_old" } },
    ability = { { key = "x" }, { key = "y" } },
    talent = { { key = "t" } },
    setting = {
        { key = "pick", type = "text", choices = CHOICES },
        { key = "on", type = "bool" },
        { key = "amount", type = "number" },
    },
    variable = { { key = "v", type = "number" }, { key = "yes", type = "bool" } },
    window = { { key = "w" } },
    toggle = { { key = "cds", type = "bool" } },
    resource = { { key = "energy" }, { key = "mana" } },
    scalar = { { key = "swing", type = "seconds" }, { key = "hidden_word", type = "bool", hidden = true } },
    table = { { key = "thing", fields = { on = { type = "bool", label = "On" }, left = { type = "seconds" } } } },
}
local NAMES = {
    get = function(kind, key)
        for _, item in ipairs(ITEMS[kind] or {}) do
            if item.key == key or item.copy == key then
                return item
            end
        end
    end,
    groups = function(kind)
        local items = {}
        for _, item in ipairs(ITEMS[kind] or {}) do
            if not item.hidden then
                items[#items + 1] = item
            end
        end
        return items[1] and { { items = items } } or {}
    end,
}
local STRINGS = setmetatable({}, {
    __index = function(_, k)
        return k
    end,
})
local function noop() end

local function open(text, restrict, more)
    local input = {
        title = "T",
        text = text,
        restrict = restrict,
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
    return E.ConditionModel.New(input)
end

-- the id of the row whose own text is `expr`
local function at(m, expr)
    for _, row in ipairs(m:Rows()) do
        if row.expr == expr and row.depth > 0 then
            return row.id
        end
    end
    error("no row " .. expr .. " in " .. m.text)
end
local function row(m, id)
    for _, r in ipairs(m:Rows()) do
        if r.id == id then
            return r
        end
    end
end
-- the rows as text: depth, a group's kind or a check's own text
local function outline(m)
    local out = {}
    for _, r in ipairs(m:Rows()) do
        out[#out + 1] = ("  "):rep(r.depth)
            .. (r.negated and "!" or "")
            .. (
                r.kind == "group" and (r.any and "any" or "all") .. (r.implied and "*" or "")
                or (r.raw or r.key .. (r.op or "") .. (r.value or ""))
            )
    end
    return table.concat(out, "\n")
end

local function each(n, fn, parent)
    fn(n, parent)
    for _, item in ipairs(n.items or {}) do
        each(item, fn, n)
    end
end
local function own(n)
    return n.raw or n.key .. (n.op or "") .. (n.value or "")
end
-- a node with every bracket written, by this spec's own hand
local function bracketed(n)
    local s
    if n.kind == "check" then
        s = own(n)
    else
        local out = {}
        for i, item in ipairs(n.items) do
            out[i] = bracketed(item)
        end
        s = table.concat(out, n.any and "|" or "&")
    end
    return (n.negated and "!" or "") .. "(" .. s .. ")"
end
-- a tree as a text can hold it: a group of one check is that check
local function shape(n, root)
    if n.kind == "check" then
        return (n.negated and "!" or "") .. "[" .. own(n) .. "]", n
    end
    local out = {}
    for i, item in ipairs(n.items) do
        out[i] = shape(item)
    end
    if #out == 1 then
        local s = out[1]
        if n.negated then
            s = s:sub(1, 1) == "!" and s:sub(2) or "!" .. s
        end
        return root and "all(" .. s .. ")" or s
    elseif #out == 0 then
        return "()"
    end
    return (n.negated and "!" or "")
        .. (n.any and "any" or "all")
        .. (n.implied and "*" or "")
        .. "("
        .. table.concat(out, ",")
        .. ")"
end

local function examples(vm)
    it("opens a condition as its rows, and Accept gives the same bytes" .. vm, function()
        local text = " !moving & (buff.a.up|cooldown.x.remains >2&!talent.t.enabled )"
        local m = open(text)
        assert.are.equal("checks", m.view)
        assert.are.equal(
            table.concat({
                "all",
                "  !moving",
                "  any",
                "    buff.a.up",
                "    all*",
                "      cooldown.x.remains>2",
                "      !talent.t.enabled",
            }, "\n"),
            outline(m)
        )
        assert.are.same({ text = text, issues = {}, changed = false }, m:Result())
        assert.is_true(m.accept)
        assert.is_nil(m.reason)
        assert.is_false(m.changed)
    end)

    it("a row has its parts, their places in its own text, and what the lookup knows of them" .. vm, function()
        local m = open(
            "cooldown.x.remains >2&energy.deficit<=30&time>5&thing.on&!buff.c_old.up&prev.2.y&settings.pick='help'&min(time,3)>2"
        )
        local got = {}
        for _, r in ipairs(m:Rows()) do
            if r.kind == "check" then
                local parts = {}
                for _, part in ipairs(r.parts) do
                    parts[#parts + 1] = part.role .. "=" .. r.expr:sub(part.from, part.to)
                end
                got[#got + 1] = table.concat(parts, " ")
                    .. " / "
                    .. tostring(r.category)
                    .. " "
                    .. tostring(r.name)
                    .. " "
                    .. tostring(r.property)
                    .. " "
                    .. tostring(r.item and r.item.key)
            end
        end
        assert.are.same({
            "namespace=cooldown object=x field=remains op=> value=2 / cooldown x remains x",
            "namespace=energy field=deficit op=<= value=30 / resource energy deficit energy",
            "namespace=time op=> value=5 / state time nil time",
            "namespace=thing field=on / state thing on thing",
            "namespace=buff object=c_old field=up / buff c_old up c",
            "namespace=prev object=y / prev y nil y",
            "namespace=settings object=pick op== value='help' / settings pick nil pick",
            "value=min(time,3)>2 / nil nil nil nil",
        }, got)
        local r = row(m, at(m, "settings.pick='help'"))
        assert.are.equal(CHOICES, r.choices)
        assert.are.equal(CHOICES[1], r.choice)
    end)

    it("adds a check and a group at a place, and picks what it added" .. vm, function()
        local m = open("buff.a.up&(buff.b.up|buff.c.up)")
        assert.is_true(m:AddCheck(at(m, "(buff.b.up|buff.c.up)"), { key = "moving" }))
        assert.are.equal("buff.a.up&(buff.b.up|buff.c.up|moving)", m.text)
        assert.are.equal(at(m, "moving"), m.selected)
        assert.is_true(m:AddCheck(at(m, "buff.b.up"), { key = "time", op = ">", value = "2" })) -- behind a check
        assert.are.equal("buff.a.up&(buff.b.up|time>2|buff.c.up|moving)", m.text)
        assert.is_true(m:AddGroup(at(m, "buff.a.up"), { key = "moving" }))
        assert.are.equal("any", ({ outline(m):gsub("^.-buff.a.up\n%s*(%a+).*$", "%1") })[1])
        assert.is_true(m.changed)
        assert.is_true(m.accept)
        -- without a check of the caller's: one that is no yes to anything the player did not choose, and that loads
        m = open("")
        assert.is_true(m:AddCheck(m:Rows()[1].id))
        assert.are.equal("active_enemies>=1", m.text)
        m = open("")
        assert.is_true(m:AddGroup(m:Rows()[1].id))
        assert.are.equal("active_enemies>=1", m.text)
        assert.are.equal("group", row(m, m.selected).kind)
    end)

    it("deletes and duplicates" .. vm, function()
        local m = open("buff.a.up & (buff.b.up|!moving)")
        assert.is_true(m:Duplicate(at(m, "!moving")))
        assert.are.equal("buff.a.up&(buff.b.up|!moving|!moving)", m.text)
        assert.are.equal("!moving", row(m, m.selected).expr)
        assert.is_true(m:Duplicate(at(m, "(buff.b.up|!moving|!moving)")))
        assert.are.equal("buff.a.up&(buff.b.up|!moving|!moving)&(buff.b.up|!moving|!moving)", m.text)
        assert.are.equal("group", row(m, m.selected).kind)
        assert.is_true(m:Delete(m.selected))
        assert.is_nil(m.selected)
        assert.is_true(m:Delete(at(m, "buff.a.up")))
        assert.are.equal("buff.b.up|!moving|!moving", m.text)
        assert.is_false(m:Delete(m:Rows()[1].id)) -- the outermost group stays
        assert.is_false(m:Duplicate(m:Rows()[1].id))
        m = open("moving")
        m:Delete(at(m, "moving"))
        assert.are.equal("", m.text)
        assert.is_true(m.accept)
        assert.are.equal("Always", m:Summary()[1].text)
    end)

    it("keeps every check when a place lies outside the group (the first or the last one is meant)" .. vm, function()
        for index, want in pairs({
            [-1] = { "moving&time>2&time>3&(time>4|time>5)", "time>3&(time>2|time>4|time>5)" },
            [0] = { "moving&time>2&time>3&(time>4|time>5)", "time>3&(time>2|time>4|time>5)" },
            [5] = { "time>2&time>3&(time>4|time>5)&moving", "time>3&(time>4|time>5|time>2)" },
            [99] = { "time>2&time>3&(time>4|time>5)&moving", "time>3&(time>4|time>5|time>2)" },
        }) do
            local m = open("time>2&time>3&(time>4|time>5)")
            local root = m:Rows()[1].id
            assert.is_true(m:AddCheck(root, { key = "moving" }, index))
            assert.are.equal(want[1], m.text, index)
            m = open("time>2&time>3&(time>4|time>5)")
            assert.is_true(m:MoveInto(at(m, "time>2"), at(m, "(time>4|time>5)"), index))
            assert.are.equal(want[2], m.text, index)
            m = open("time>2&time>3")
            assert.is_true(m:AddGroup(m:Rows()[1].id, nil, index))
            assert.are.equal(4 + 1, #m:Rows(), index)
        end
    end)

    it("moves up, down, into and out of a group; the pick follows" .. vm, function()
        local m = open("buff.a.up&(buff.b.up|buff.c.up)&moving")
        local a = at(m, "buff.a.up")
        m:Select(a)
        local r = row(m, a)
        assert.are.same({ false, true, false, true }, { r.up, r.down, r.out, r.into })
        assert.is_false(m:Move(a, "up"))
        assert.is_true(m:Move(a, "down"))
        assert.are.equal("(buff.b.up|buff.c.up)&buff.a.up&moving", m.text)
        assert.is_true(m:Move(a, "up"))
        assert.are.equal("buff.a.up&(buff.b.up|buff.c.up)&moving", m.text)
        local targets = m:Targets(a)
        assert.are.same({ at(m, "(buff.b.up|buff.c.up)") }, targets)
        assert.is_true(m:MoveInto(a, targets[1]))
        assert.are.equal("(buff.b.up|buff.c.up|buff.a.up)&moving", m.text)
        assert.are.equal(a, m.selected)
        local b = at(m, "buff.b.up")
        assert.is_true(row(m, b).out)
        assert.is_true(m:Move(b, "out"))
        assert.are.equal("(buff.c.up|buff.a.up)&buff.b.up&moving", m.text) -- behind the group it was in
        assert.is_false(m:Move(b, "out"))
        -- a group never goes into itself or what is inside it
        m = open("(buff.a.up|(buff.b.up&(buff.c.up|moving)))&time>1")
        assert.are.same({}, m:Targets(at(m, "(buff.a.up|(buff.b.up&(buff.c.up|moving)))")))
        assert.are.equal(2, #m:Targets(at(m, "(buff.c.up|moving)")))
    end)

    it("an empty condition has no Not left over from the one before" .. vm, function()
        local m = open("time>2")
        local root = m:Rows()[1].id
        assert.is_true(m:SetNot(root, true))
        assert.are.equal("!(time>2)", m.text)
        assert.is_true(m:Delete(at(m, "time>2")))
        assert.are.same({ "", false }, { m.text, m:Rows()[1].negated })
        assert.is_false(m:SetNot(root, true)) -- there is nothing to turn round
        assert.is_true(m:AddCheck(root))
        assert.are.equal("active_enemies>=1", m.text)
    end)

    it("turns All of into Any of and back, and puts Not on a check or a group" .. vm, function()
        local m = open("buff.a.up&(buff.b.up|moving)")
        local root, g = m:Rows()[1].id, at(m, "(buff.b.up|moving)")
        assert.is_true(m:SetNot(g, true))
        assert.are.equal("buff.a.up&!(buff.b.up|moving)", m.text)
        assert.are.equal("None of these is true:", m:Summary()[3].text)
        assert.is_true(m:SetNot(g, false))
        assert.is_true(m:SetNot(at(m, "buff.a.up"), true))
        assert.are.equal("!buff.a.up&(buff.b.up|moving)", m.text)
        assert.is_true(m:SetAny(root, true))
        assert.are.equal("!buff.a.up|(buff.b.up|moving)", m.text)
        assert.is_false(m:SetAny(root, true))
        assert.is_true(m:SetNot(root, true))
        assert.are.equal("!(!buff.a.up|(buff.b.up|moving))", m.text)
    end)

    it("changes the category, name and property; what still fits stays" .. vm, function()
        local m = open("buff.a.remains>3")
        local id = at(m, "buff.a.remains>3")
        local function now(want, ok)
            assert.is_true(ok)
            assert.are.equal(want, m.text)
            assert.are.equal(want, (outline(m):gsub("^all\n  ", ""))) -- one check, and the row says it
        end
        now("debuff.a.remains>3", m:SetCategory(id, "debuff"))
        now("debuff.b.remains>3", m:SetName(id, "b"))
        now("debuff.b.stack>3", m:SetProperty(id, "stack"))
        now("cooldown.x.up", m:SetCategory(id, "cooldown")) -- no stacks there: yes or no, so no comparison
        now("cooldown.x.remains>=1", m:SetProperty(id, "remains")) -- a number again: a comparison to fill in
        now("energy>=1", m:SetCategory(id, "resource"))
        now("energy.deficit>=1", m:SetProperty(id, "deficit"))
        now("mana.deficit>=1", m:SetName(id, "mana"))
        now("target.exists", m:SetCategory(id, "target"))
        now("target.time_to_die>=1", m:SetProperty(id, "time_to_die"))
        now("prev.1.x", m:SetCategory(id, "prev"))
        now("prev.1.y", m:SetName(id, "y"))
        now("prev_gcd.1.y", m:SetCategory(id, "prev_gcd"))
        now("settings.pick='help'", m:SetCategory(id, "settings"))
        now("settings.pick='none'", m:SetValue(id, CHOICES[2].write))
        now("settings.pick!='none'", m:SetOperator(id, "!="))
        now("settings.amount!=1", m:SetName(id, "amount"))
        now("settings.on", m:SetName(id, "on"))
        assert.is_true(m:SetCategory(id, "state"))
        now("thing.on", m:SetName(id, "thing"))
        now("thing.left>=1", m:SetProperty(id, "left"))
        now("time>=1", m:SetName(id, "time"))
        now("moving", m:SetName(id, "moving"))
        assert.is_true(m.accept)
        -- another word for the same thing stays the player's until he picks another thing
        m = open("buff.c_old.up")
        id = at(m, "buff.c_old.up")
        assert.is_false(m:SetName(id, "c"))
        now("buff.c_old.remains>=1", m:SetProperty(id, "remains"))
        now("buff.a.remains>=1", m:SetName(id, "a"))
        m = open("prev.2.x")
        id = at(m, "prev.2.x")
        now("prev.2.y", m:SetName(id, "y"))
        now("prev_gcd.2.y", m:SetCategory(id, "prev_gcd")) -- the second last stays the second last
        -- a number is wanted: nothing to compare with is added
        m = open("buff.a.up", { resultType = "number" })
        assert.is_true(m:SetProperty(at(m, "buff.a.up"), "stack"))
        assert.are.equal("buff.a.stack", m.text)
    end)

    it("offers every category, name and property, in a fixed order" .. vm, function()
        local m = open("buff.a.up")
        local seen, before = {}, nil
        for _, c in ipairs(m:Categories()) do
            seen[c.key] = c.text
            assert.is_true(not before or before <= c.text, c.text)
            before = c.text
            assert.are.equal(Docs.NS[c.key] and Docs.NS[c.key].info, c.info) -- "An effect on you.", beside Buff
            assert.are.equal(m:Names(c.key)[1] == nil, c.nameless == true, c.key)
            local groups = m:Names(c.key)
            for _, g in ipairs(groups[1] and groups or { { items = { {} } } }) do -- target, pet, gcd: no name to pick
                for _, item in ipairs(g.items) do
                    -- each name of each category makes a check that loads and that the lookup knows
                    local one = open("moving")
                    local id = at(one, "moving")
                    one:SetCategory(id, c.key)
                    if item.key then
                        one:SetName(id, item.key)
                    end
                    local r = row(one, id)
                    assert.are.equal(c.key, r.category, item.key)
                    assert.are.equal(item.key, r.name)
                    assert.are.same({}, one.issues, one.text)
                    for _, p in ipairs(one:Properties(id)) do
                        one:SetProperty(id, p.key)
                        assert.are.equal(p.key, row(one, id).property, one.text)
                        assert.are.same({}, one.issues, one.text)
                        assert.is_true(type(p.text) == "string" and p.text ~= "")
                    end
                end
            end
        end
        for space, words in pairs(Docs.NS) do
            if C.NAMES[space].object or C.NAMES[space].fields then
                assert.are.equal(words.label, seen[space])
            end
        end
        assert.are.equal("resource", seen.resource)
        assert.are.equal("other", seen.state)
        assert.is_string(Docs.NS.buff.info)
        assert.is_string(Docs.NS.debuff.info)
        -- a class without any of a kind is not offered it
        local none = { variable = true, window = true, resource = true }
        local few = open("buff.a.up", nil, {
            names = {
                get = NAMES.get,
                groups = function(kind)
                    return none[kind] and {} or NAMES.groups(kind)
                end,
            },
        })
        local got = {}
        for _, c in ipairs(few:Categories()) do
            got[c.key] = true
        end
        for key in pairs(seen) do
            assert.are.equal(not none[key], got[key] == true, key)
        end
        local last
        for _, p in ipairs(m:Properties(at(m, "buff.a.up"))) do
            assert.is_true(not last or last <= p.text, p.text)
            last = p.text
        end
    end)

    it("reaches every operator the compiler knows (V46)" .. vm, function()
        local offered = {}
        for _, op in ipairs(open("moving"):Operators()) do
            offered[op.key] = op.text
        end
        assert.are.equal("value_only", offered[""])
        local function text(how)
            local m = open("time>2&moving")
            how(m, at(m, "time>2"))
            assert.is_true(m.accept, m.text)
            return m.text
        end
        local by = {
            ["&"] = "time>2&moving",
            ["|"] = text(function(m)
                m:SetAny(m:Rows()[1].id, true)
            end),
            ["!"] = text(function(m, id)
                m:SetNot(id, true)
            end),
        }
        for _, op in ipairs({ "^", "==", "@" }) do -- as a check's own text
            by[op] = text(function(m, id)
                assert.is_true(m:SetRaw(id, op == "@" and "(@time)>2" or "time" .. op .. "moving"))
            end)
        end
        for _, o in ipairs(C.OPERATORS) do
            local s = by[o.symbol]
            if not s then
                assert.are.equal(Docs.OP[o.symbol].label, offered[o.symbol])
                s = text(function(m, id)
                    m:SetOperator(id, o.symbol)
                    assert.are.equal(o.symbol, row(m, id).op)
                end)
            end
            local found = false
            for _, t in ipairs(C.Tokenize(s)) do
                found = found or t.op == o.symbol
            end
            assert.is_true(found, o.symbol .. " in " .. s)
        end
        local m = open("time>2")
        local id = at(m, "time>2")
        assert.is_true(m:SetOperator(id, ""))
        assert.are.equal("time", m.text)
        assert.is_true(m:SetOperator(id, "<?"))
        assert.are.equal("time<?1", m.text)
        -- the value stays one value under a new operator
        m = open("time>energy-10")
        assert.is_true(m:SetOperator(at(m, "time>energy-10"), "-"))
        assert.are.equal("time-(energy-10)", m.text)
        -- and a value typed behind an operator, in either order
        local id_ = at(m, "time-(energy-10)")
        for _, case in ipairs({
            { "-", "mana-10", "time-(mana-10)" },
            { "*", "1+3", "time*(1+3)" },
            { "*", "energy", "time*energy" },
            { "+", "energy*2", "time+(energy*2)" }, -- else the row is only a text
            { "/", "(1+3)", "time/(1+3)" },
            { "-", "10-2", "time-(10-2)" },
            { "-", "10*2", "time-(10*2)" },
            { "-", "-2", "time-(-2)" }, -- the compiler reads no `--`
            { "<?", "energy-1", "time<?(energy-1)" },
            { ">?", "1+3", "time>?(1+3)" },
        }) do
            assert.is_true(m:SetOperator(id_, case[1]) or row(m, id_).op == case[1])
            assert.is_true(m:SetValue(id_, case[2]))
            assert.are.equal(case[3], m.text)
            assert.are.equal(case[1], row(m, id_).op)
        end
        assert.is_true(m:SetOperator(id_, ">"))
        assert.is_true(m:SetValue(id_, "energy-10")) -- behind a comparison it is one side as it is
        assert.are.equal("time>energy-10", m.text)
        assert.is_true(m:SetValue(id_, "-2"))
        assert.is_true(m:SetOperator(id_, "-"))
        assert.are.equal("time-(-2)", m.text)
        for _, case in ipairs({ -- a yes/no goes in as typed
            { "time-5", "10>50", "time-10>50" },
            { "time-5&moving", "10>50", "time-10>50&moving" },
            { "time-5", "3&moving", "time-3&moving" }, -- the new group is the whole condition, and the row is gone
            { "time-5&moving", "3&moving", "(time-3&moving)&moving" },
        }) do
            local one = open(case[1])
            assert.is_true(one:SetValue(at(one, "time-5"), case[2]))
            assert.are.equal(case[3], one.text)
        end
        assert.is_false(m:SetValue(id_, "")) -- nothing typed is no value, brackets or not
        assert.are.equal("A number is missing.", m.reason)
        assert.is_false(m:SetValue(id_, "1+")) -- an error stays the text as typed
        assert.are.equal("1+", row(m, id_).draft.text)
        -- a setting with choices alone gets one of them, not a number
        m = open("settings.pick")
        assert.is_true(m:SetOperator(at(m, "settings.pick"), "!="))
        assert.are.equal("settings.pick!='help'", m.text)
    end)

    it("keeps a value with an error as the row's own draft, and Accept waits for it" .. vm, function()
        local m = open("time>2&moving")
        local id = at(m, "time>2")
        assert.is_false(m:SetValue(id, "2+"))
        assert.are.equal("time>2&moving", m.text)
        assert.are.same({ "2+", "value" }, { row(m, id).draft.text, row(m, id).draft.part })
        assert.is_false(m.accept)
        assert.are.equal("A number is missing after +.", m.reason)
        assert.are.equal("error", row(m, id).marker)
        assert.is_true(m:SetNot(at(m, "moving"), true)) -- another row's edit leaves it
        assert.is_true(m:SetNot(id, true) and m:Move(id, "down") and m:Move(id, "up") and m:SetNot(id, false)) -- and its own buttons
        assert.are.equal("2+", row(m, id).draft.text)
        assert.is_false(m.accept)
        assert.is_true(m:SetValue(id, "2")) -- the old value again: no draft left
        assert.is_nil(row(m, id).draft)
        assert.is_true(m.accept)
        assert.are.equal("time>2&!moving", m.text)
        assert.is_false(m:SetValue(id, ""))
        assert.is_true(m:Delete(id)) -- it goes with its row
        assert.is_true(m.accept)
        assert.is_true(m:SetRaw(at(m, "!moving"), "min(time,2)>energy"))
        assert.are.equal("!(min(time,2)>energy)", m.text)
        assert.is_false(m:SetRaw(at(m, "!(min(time,2)>energy)"), "min(time"))
        assert.are.equal("raw", row(m, at(m, "!(min(time,2)>energy)")).draft.part)
        -- the reason is the error's line, not that of a warning before it
        m = open("moving")
        id = at(m, "moving")
        assert.is_false(m:SetRaw(id, "!(energy+1)>2&"))
        assert.are.equal("A check is missing at the end.", m.reason)
        assert.is_false(m:SetRaw(id, "2==3+"))
        assert.are.equal("A check is missing at the end.", m.reason)
        -- of several the first one from the top is the reason
        m = open("time>1&time>2&time>3&time>4&time>5")
        for i, bad in ipairs({ "2+", "time)", "", "a b", "(" }) do
            m:SetValue(at(m, "time>" .. i), bad)
        end
        assert.are.same({ 5, "A number is missing after +." }, { m.errors, m.reason })
    end)

    it("in a value's box a number is missing, not a check" .. vm, function()
        for text, want in pairs({
            ["3+"] = "A number is missing after +.",
            ["energy.current % "] = "A number is missing after %.",
            [""] = "A number is missing.",
            ["3+*2"] = "A number is missing before *.",
            ["3&"] = "A check is missing at the end.", -- a check of its own begins there
        }) do
            local m = open("swing>1&buff.a.up")
            assert.is_false(m:SetValue(m:Rows()[2].id, text), text)
            assert.are.equal(want, Docs.IssueText(m:Rows()[2].draft.issue), text)
            assert.are.equal(want, m.reason, text)
        end
    end)

    it("nobody knows what a check with a wrong value in its box makes, nor what rests on it" .. vm, function()
        local values = { ["swing"] = 2, ["swing>1"] = true, ["buff.a.up"] = true, ["swing>1&buff.a.up"] = true }
        local m = open("swing>1&buff.a.up", nil, {
            evaluate = function()
                return values
            end,
        })
        m:Evaluate()
        local function marks()
            local out = {}
            for i, r in ipairs(m:Rows()) do
                out[i] = tostring(r.pass)
            end
            return table.concat(out, " ") .. " " .. tostring(select(2, m:Total()))
        end
        assert.are.equal("true true true true", marks())
        m:SetValue(m:Rows()[2].id, "3+")
        assert.are.equal("nil nil true nil", marks())
        m:SetValue(m:Rows()[2].id, "1")
        assert.are.equal("true true true true", marks())
    end)

    it("a draft outlives another pick when its box is still there; else the model says it is gone" .. vm, function()
        local function drafted(text)
            local m = open("energy.deficit>2&moving")
            local id = at(m, "energy.deficit>2")
            assert.is_false(m:SetValue(id, text or "2+"))
            assert.is_nil(m.dropped)
            return m, id
        end
        for want, pick in pairs({
            ["energy.deficit<2&moving"] = { "SetOperator", "<" },
            ["mana.deficit>2&moving"] = { "SetName", "mana" },
            ["energy.pct>2&moving"] = { "SetProperty", "pct" },
            ["buff.a.stack>2&moving"] = { "SetCategory", "buff", "stack" },
        }) do
            local m, id = drafted()
            if pick[3] then -- its first property is a yes/no: from another one that is a number
                m = open("debuff.a.stack>2&moving")
                id = at(m, "debuff.a.stack>2")
                m:SetValue(id, "2+")
            end
            assert.is_true(m[pick[1]](m, id, pick[2]), want)
            assert.are.equal(want, m.text)
            assert.are.same({ "2+", "value" }, { row(m, id).draft.text, row(m, id).draft.part })
            assert.are.same({ false, "A number is missing after +." }, { m.accept, m.reason })
            assert.is_nil(m.dropped)
        end
        for want, pick in pairs({
            ["energy.deficit&moving"] = { "SetOperator", "" },
            ["energy.known&moving"] = { "SetProperty", "known" }, -- a yes/no has no value
            ["settings.pick='help'&moving"] = { "SetCategory", "settings" }, -- a choice is picked, not typed
        }) do
            local m, id = drafted()
            assert.is_true(m[pick[1]](m, id, pick[2]), want)
            assert.are.equal(want, m.text)
            assert.is_nil(row(m, id).draft)
            assert.is_true(m.accept)
            assert.are.same({ { id = id, part = "value", text = "2+" } }, m.dropped)
            assert.is_true(m:SetNot(id, true)) -- until the next edit
            assert.is_nil(m.dropped)
        end
        -- a whole check typed: a pick writes the check anew
        local m = open("energy>2")
        local id = at(m, "energy>2")
        m:SetRaw(id, "min(")
        assert.is_true(m:SetName(id, "mana"))
        assert.are.same({ { id = id, part = "raw", text = "min(" } }, m.dropped)
        assert.is_false(m:SetValue(id, "2+")) -- until the next draft too
        assert.is_nil(m.dropped)
        m:SetOperator(id, "")
        assert.is_table(m.dropped)
        assert.is_true(m:SetText("moving")) -- and until the next text
        assert.is_nil(m.dropped)
        -- a pick that changes nothing drops nothing
        m, id = drafted()
        assert.is_false(m:SetName(id, "energy"))
        assert.are.equal("2+", row(m, id).draft.text)
    end)

    it("the Text view: a text with an error stays text, Accept off with its reason" .. vm, function()
        local m = open("buff.a.up&(moving")
        assert.are.equal("text", m.view)
        assert.are.same({}, m:Rows())
        assert.are.same({}, m:Summary())
        assert.is_false(m.accept)
        assert.are.equal("This bracket is never closed. Add ) where it ends.", m.reason)
        assert.is_false(m:SetView("checks"))
        assert.are.same({ "buff.a.up&(moving", false }, { m:Result().text, m.changed })
        assert.is_true(m:SetText("buff.a.up & (moving)"))
        assert.is_true(m.accept)
        assert.is_true(m:SetView("checks"))
        assert.are.equal("all\n  buff.a.up\n  moving", outline(m))
        assert.is_true(m:SetView("text"))
        assert.are.equal("buff.a.up & (moving)", m.text) -- as typed
        local id = at(m, "(moving)")
        m:Select(id)
        assert.is_false(m:SetText(m.text)) -- the box's own echo is no edit
        assert.are.equal(id, m.selected)
        assert.is_true(m:SetView("checks"))
        assert.is_false(m:SetRaw(id, "min("))
        assert.is_true(m:SetText("moving&moving"))
        assert.is_nil(m.selected)
        assert.is_true(m.accept) -- the draft went with its row
        for _, r in ipairs(m:Rows()) do
            assert.is_nil(r.draft)
        end
    end)

    it("Fix rewrites a Not the compiler misreads, on a click only (V15)" .. vm, function()
        local text = "!(energy+10)>50 & moving"
        local m = open(text)
        assert.are.same({ text, true, false }, { m:Result().text, m.accept, m.changed })
        assert.are.equal(1, m.warnings)
        local r = row(m, at(m, "!(energy+10)>50"))
        assert.are.equal("warning", r.marker)
        assert.are.equal("fix_not_bracket", r.issues[1].fix)
        assert.is_true(m:Fix(r.issues[1]))
        assert.are.equal("!((energy+10)>50)&moving", m.text)
        assert.are.equal(0, m.warnings)
        assert.is_false(m:Fix(r.issues[1]))
    end)

    it("a restriction only decides about Accept: every tool works (V7, V16)" .. vm, function()
        local whole = { resultType = "integer", min = 1, unit = "targets" }
        local m = open("active_enemies-2", whole)
        assert.is_true(m.accept)
        local id = at(m, "active_enemies-2")
        assert.is_true(m:SetOperator(id, ">"))
        assert.are.same({ false, "Must be a number." }, { m.accept, m.reason })
        assert.is_true(m:SetNot(id, true) and m:SetAny(m:Rows()[1].id, true) and m:AddGroup(id) and m:Duplicate(id))
        assert.is_true(m:SetView("text") and m:SetText("0") and m:SetView("checks"))
        assert.are.same({ false, "Must be a whole number of 1 or more.", 1 }, { m.accept, m.reason, m.errors })
        assert.is_true(m:SetText("3"))
        assert.is_true(m.accept)
        m = open("moving") -- a yes/no field takes a number too
        assert.is_true(m:SetRaw(at(m, "moving"), "5"))
        assert.is_true(m.accept)
    end)

    it("the values now: marks for each row and group, the total, and a range warning" .. vm, function()
        local values = { ["buff.a.up"] = false, ["time>2"] = true, time = 7, moving = true, ["!moving"] = false }
        local asked
        local function evaluate(texts)
            asked = texts
            return values
        end
        local m = open("buff.a.up|time>2&!moving", nil, { evaluate = evaluate, resultLabel = "Label Result" })
        assert.is_nil(m:Rows()[1].pass)
        assert.is_true(m:Evaluate())
        assert.is_false(m:Evaluate()) -- nothing moved
        local got = {}
        for i, r in ipairs(m:Rows()) do
            got[i] = tostring(r.now) .. " " .. tostring(r.pass)
        end
        assert.are.same({ "nil false", "false false", "nil false", "7 true", "true false" }, got)
        assert.are.same({ "Label Result", false }, { m:Total() })
        assert.are.equal(false, m:Summary()[1].pass)
        values["!moving"] = true
        assert.is_false(m:Rows()[1].pass) -- a copy: the caller's table is used again
        assert.is_true(m:Evaluate())
        assert.is_true(m:Rows()[1].pass)
        -- an edited check has no value until it is asked again
        m:SetValue(at(m, "time>2"), "3")
        assert.is_nil(row(m, at(m, "time>3")).pass)
        assert.are.equal(7, row(m, at(m, "time>3")).now)
        -- a Not on the whole of one check: the summary's one line is about both
        m = open("moving", nil, { evaluate = evaluate })
        m:SetNot(m:Rows()[1].id, true)
        m:Evaluate()
        assert.are.same({ false, true }, { m:Summary()[1].pass, m:Summary()[1].now })
        assert.are.equal("!moving", m:Summary()[1].expr)
        assert.are.equal(at(m, "moving"), m:Summary()[1].id)
        -- a check the compiler misreads has no mark: what is asked is what it was meant to say
        values["!(time)>9"] = true
        m = open("!(time)>9", nil, { evaluate = evaluate })
        m:Evaluate()
        assert.is_nil(m:Rows()[2].pass)
        -- a number field: the value now, and a warning when it is out of range
        values["active_enemies-2"] = 0
        m = open("active_enemies-2", { resultType = "integer", min = 1 }, { evaluate = evaluate })
        assert.is_true(m:Evaluate())
        assert.are.same({ "range_now", true, 1 }, { m.issues[1].code, m.accept, m.warnings })
        assert.are.same({ "result", 0 }, { m:Total() })
        values["active_enemies-2"] = 2 -- in range again
        assert.is_true(m:Evaluate())
        assert.are.same({ 0, 0 }, { m.warnings, #m.issues })
        values["active_enemies-2"] = -1
        assert.is_true(m:Evaluate())
        assert.are.equal(1, m.warnings)
        assert.is_table(asked)
        m = open("moving") -- no evaluate: no values, no error
        assert.is_false(m:Evaluate())
    end)

    it("an unknown name warns and stays; a hidden one is known" .. vm, function()
        local m = open("buff.nope.up&hidden_word&(moving|other_word>2)")
        assert.are.same({ true, 2, 0 }, { m.accept, m.warnings, m.errors })
        assert.are.equal("warning", row(m, at(m, "buff.nope.up")).marker)
        assert.is_nil(row(m, at(m, "hidden_word")).marker)
        local r = row(m, at(m, "other_word>2"))
        assert.are.same({ "state", "other_word" }, { r.category, r.name })
        assert.is_true(m:SetValue(r.id, "3"))
        assert.are.equal("buff.nope.up&hidden_word&(moving|other_word>3)", m.text)
    end)
end

-- The shipped priorities ------------------------------------------------------------------------------------------------------

local worlds = {}
local function world(class)
    if not worlds[class] then
        local H = G.boot(class)
        worlds[class] = { H = H, ns = H.ns, Apl = H.ns.Apl, I = H.ns.AplInput, E = H.ns.AplEditor }
    end
    return worlds[class]
end

-- every condition and expression of `class`'s shipped priorities as its lists hold them: { text, key, entry, names, w }
local function shipped(class)
    local w, out = world(class), {}
    if w.texts then
        return w.texts
    end
    for _, c in ipairs(G.classes()) do
        for _, p in ipairs(c.class == class and c.packs or {}) do
            local pack = w.H.Hekili.DB.profile.packs[p]
            local names = w.I.Names(pack.spec, pack.lists)
            w.ns.AplVocab.Each(pack.lists, function(e)
                for key, value in pairs(e) do
                    local k = w.Apl.KEYS[key]
                    if k and (k.control == "cond" or k.control == "expr") and value ~= "" then
                        out[#out + 1] = { w.Apl.ToText(key, tostring(value)), key, e, names, w }
                    end
                end
            end)
        end
    end
    table.sort(out, function(a, b)
        return a[1] .. "\n" .. a[2] < b[1] .. "\n" .. b[2]
    end)
    w.texts = out
    return out
end
-- one of them opened as the game opens it
local function openShipped(item)
    local text, key, entry, names, w = item[1], item[2], item[3], item[4], item[5]
    return w.E.ConditionModel.New({
        title = "T",
        text = text,
        restrict = w.Apl.RestrictFor(key, entry),
        contract = w.Apl,
        names = names,
        strings = w.I.Strings(),
        pack = w.I.CodePack(w.Apl, names),
        onAccept = noop,
        onCancel = noop,
    })
end

-- what is wrong with a row: its parts do not lie where it says, or a button says what the edit does not do
local function rowFault(m, r)
    local function can(op)
        return m.C.Apply(m.tree, op) ~= m.tree
    end
    if r.expr ~= m.C.Render(m.tree, r.id) then
        return "expr"
    elseif r.up ~= can({ kind = "move_up", id = r.id }) or r.down ~= can({ kind = "move_down", id = r.id }) then
        return "up or down"
    end
    local targets = m:Targets(r.id)
    if r.into ~= (#targets > 0) then
        return "into"
    end
    for _, id in ipairs(targets) do
        if not can({ kind = "move_into", id = r.id, into = id }) then
            return "a target that takes nothing"
        end
    end
    if r.kind == "group" then
        return nil
    end
    local said = {}
    for _, p in ipairs(r.parts) do
        said[p.role] = r.expr:sub(p.from or 0, p.to or 0)
    end
    if not r.key then
        return said.value ~= r.raw and "raw" or nil
    end
    local name = said.namespace .. (said.field and "." .. said.field or "")
    if said.value ~= r.value or not r.key:find(said.namespace, 1, true) or (said.op ~= nil) ~= (r.op ~= nil) then
        return "parts of " .. name
    elseif not r.category or not r.name and not C.NAMES[r.category] then
        return "category"
    end
end

-- The judge: the shipped compiler, as ConvertScript runs it, on random values
local WORDS =
    { ["and"] = 1, ["or"] = 1, ["not"] = 1, safebool = 1, safenum = 1, floor = 1, ceil = 1, min = 1, max = 1, abs = 1 }
local ENV = {
    safenum = function(v)
        return type(v) == "number" and v or v == true and 1 or 0
    end,
    safebool = function(v)
        return v ~= nil and v ~= 0 and v ~= false
    end,
    floor = math.floor,
    ceil = math.ceil,
    min = math.min,
    max = math.max,
    abs = math.abs,
}
local function judge(w, text)
    local S = w.H.Hekili.Scripts
    local lua = S.SimToLua(S:EmulateSyntax(text)):gsub("%[(%d+)%]", ".%1")
    local out = {}
    for code, quoted in (lua .. "''"):gmatch("([^']*)('[^']*')") do
        out[#out + 1] = code:gsub("%f[%w_%.][%w_%.]+", function(word)
            return not WORDS[word] and word:find("^[%a_]") and 'V"' .. word .. '"' or nil
        end)
        out[#out + 1] = quoted
    end
    out[#out] = nil
    local f = loadstring("local V = ... return " .. table.concat(out))
    return f and setfenv(f, ENV), lua
end

local function rng(seed) -- Park and Miller: the same numbers on both VMs
    local x = seed % 2147483646 + 1
    return function(n)
        x = x * 16807 % 2147483647
        return x % n + 1
    end
end

-- texts the compiler reads otherwise than they say: each has its warning
local MISREAD =
    { not_bracket = 1, not_compare = 1, double_equals = 1, number_as_yes = 1, xor_mixed = 1, yes_no_equals = 1 }

local function corpus(vm, classes)
    it("every shipped condition and expression opens, and Accept gives the same bytes (V64)" .. vm, function()
        local bad, n, checks, longest = {}, 0, 0, ""
        for _, class in ipairs(classes) do
            for _, item in ipairs(shipped(class)) do
                local m = openShipped(item)
                local got = m:Result()
                n = n + 1
                longest = #item[1] > #longest and item[1] or longest
                local fault = got.text ~= item[1] and "bytes"
                    or m.changed and "changed"
                    or m.view ~= "checks" and "view"
                    or not m.accept and "accept: " .. m.reason
                    or m.warnings > 0 and "warns: " .. m.issues[1].code
                for _, r in ipairs(m:Rows()) do
                    checks = checks + (r.kind == "check" and 1 or 0)
                    fault = fault or rowFault(m, r)
                end
                local rows = m:Summary()
                fault = fault or #rows ~= #m:Rows() - (#m.tree.root.items <= 1 and 1 or 0) and "summary"
                if fault and #bad < 8 then
                    bad[#bad + 1] = class .. " " .. item[2] .. ": " .. fault .. ": " .. item[1]
                end
            end
        end
        assert.are.same({}, bad)
        assert.is_true(n > 100 * #classes and checks > n, n .. " " .. checks)
    end)

    it(
        ROUNDS
            .. " rounds of random edits: each text loads, means what its rows say and opens as the same rows (V58, V64)"
            .. vm,
        function()
            local r, bad, counts, compared, bare, kinds = rng(20261222), {}, {}, 0, 0, nil
            -- as a number field holds one; and a misread Not, for Fix
            local LONE = { "active_enemies-5", "time*2", "time-(-3)", "active_enemies>-2", "!(time+3)>9" }
            local VALUES = {
                "-2",
                "10>50",
                "3&moving",
                "mana-10",
                "1+3",
                "2",
                "0.5",
                "gcd.max*2",
                "(time-3)",
                "2+",
                "",
                "min(time,3)",
                "time)",
            }
            local RAWS = {
                "(time+3)>active_enemies",
                "moving|time>3&target.exists",
                "time^moving",
                "min(time,",
                "moving",
                "5",
                "a b",
            }
            for round = 1, ROUNDS do
                local list = shipped(classes[r(#classes)])
                local item = list[r(#list)]
                local lone = r(4) == 1
                if lone then
                    item = { LONE[r(#LONE)], item[2], item[3], item[4], item[5] }
                end
                local m = openShipped(item)
                local w, names = item[5], item[4]
                local function any(t)
                    return t[r(#t)]
                end
                local function pick(category)
                    local g = m:Names(category)
                    return g[1] and any(any(g).items).key
                end
                local EDITS = {
                    AddCheck = function(id)
                        return m:AddCheck(id)
                    end,
                    AddGroup = function(id)
                        return m:AddGroup(id)
                    end,
                    Delete = function(id)
                        return m:Delete(id)
                    end,
                    Duplicate = function(id)
                        return m:Duplicate(id)
                    end,
                    Move = function(id)
                        return m:Move(id, any({ "up", "down", "out" }))
                    end,
                    MoveInto = function(id)
                        local to = m:Targets(id)
                        return to[1] and m:MoveInto(id, any(to))
                    end,
                    SetAny = function(id)
                        return m:SetAny(id, r(2) == 1)
                    end,
                    SetNot = function(id)
                        return m:SetNot(id, r(2) == 1)
                    end,
                    SetCategory = function(id)
                        return m:SetCategory(id, any(m:Categories()).key)
                    end,
                    SetName = function(id)
                        local row = row(m, id)
                        local key = row.category and pick(row.category)
                        return key and m:SetName(id, key)
                    end,
                    SetProperty = function(id)
                        local list_ = m:Properties(id)
                        return list_[1] and m:SetProperty(id, any(list_).key)
                    end,
                    SetOperator = function(id)
                        return m:SetOperator(id, any(m:Operators()).key)
                    end,
                    SetValue = function(id)
                        return m:SetValue(id, any(VALUES))
                    end,
                    SetRaw = function(id)
                        return m:SetRaw(id, any(RAWS))
                    end,
                    Fix = function()
                        return m.issues[1] and m:Fix(any(m.issues))
                    end,
                    SetText = function()
                        local text = r(2) == 1 and any(list)[1] or "!(time+3)>9|moving"
                        return m:SetView("text") and m:SetText(text) and m:SetView("checks")
                    end,
                }
                kinds = {}
                for kind in pairs(EDITS) do
                    kinds[#kinds + 1] = kind
                end
                table.sort(kinds)
                for n = 1, r(8) do
                    local kind, before = lone and n == 1 and "SetValue" or any(kinds), m.text
                    local ok = EDITS[kind](any(m:Rows()).id)
                    counts[kind] = (counts[kind] or 0) + (ok and 1 or 0)
                    local fault = not ok and m.text ~= before and "an edit that says it did nothing" or nil
                    if m.accept ~= (m.reason == nil) or m.changed ~= (m.text ~= item[1]) then
                        fault = "accept or changed"
                    end
                    if fault and #bad < 8 then
                        bad[#bad + 1] = kind .. ": " .. fault .. ": " .. before .. " -> " .. m.text
                    end
                end
                for _, x in ipairs(m:Rows()) do
                    local fault = rowFault(m, x)
                    if fault and #bad < 8 then
                        bad[#bad + 1] = fault .. ": " .. m.text
                    end
                end
                -- the same rows again
                local again = openShipped({ m.text, item[2], item[3], names, w })
                local want = shape(m.tree.root, true)
                if not again.tree or shape(again.tree.root, true) ~= want then
                    bad[#bad + 1] = "opens as another tree: "
                        .. m.text
                        .. "\n  "
                        .. want
                        .. "\n  "
                        .. (again.tree and shape(again.tree.root, true) or "none")
                end
                -- the compiler on it, and on the same tree with every bracket
                local misread = false
                for _, i in ipairs(m.issues) do
                    misread = misread or MISREAD[i.code] ~= nil
                end
                -- a bare number as a yes/no: inside doubled brackets the compiler leaves its safebool out and 0 reads as yes, and
                -- the contract says nothing (reported: apl_condition_spec's numberAsYes)
                each(m.tree.root, function(n)
                    if n.kind == "check" and not n.op and select(2, m.C.Check(own(n), nil, names)) == "number" then
                        misread, bare = true, bare + 1
                    end
                end)
                if #m.tree.root.items > 0 and not misread then
                    local full = bracketed(m.tree.root)
                    local f, lua = judge(w, m.text)
                    local g = judge(w, full)
                    if not f or not g then
                        bad[#bad + 1] = "the compiler makes no Lua of " .. m.text .. " -> " .. lua
                    end
                    for state = 1, f and g and 6 or 0 do
                        local vr, kept = rng(round * 31 + state), {}
                        local function V(name)
                            name = name:gsub("%.current$", "")
                            if kept[name] == nil then
                                local _, kind = m.C.Check(name, nil, names)
                                -- a variable's kind is unknown to the contract; every shipped one sets a yes/no
                                if kind == "bool" or name:find("^variable%.") then
                                    kept[name] = vr(2) == 1
                                else
                                    kept[name] = ({ 0, 0, 1, 2, 5, 30 })[vr(6)]
                                end
                            end
                            return kept[name]
                        end
                        -- the one with the brackets first: every name gets its value in the same order
                        local ranB, b = pcall(g, V)
                        local ranA, a = pcall(f, V)
                        if ranA and ranB then
                            compared = compared + 1
                            if ENV.safebool(a) ~= ENV.safebool(b) and #bad < 8 then
                                bad[#bad + 1] = "means something else than its rows: " .. m.text .. " / " .. full
                            end
                        end
                    end
                end
            end
            assert.are.same({}, bad)
            assert.is_true(compared > ROUNDS * 3, compared)
            assert.is_true(bare < ROUNDS / 2, bare) -- what the judge leaves out stays the small part
            for _, kind in ipairs(kinds) do
                assert.is_true(
                    (counts[kind] or 0) > ROUNDS / (kind == "Fix" and 400 or 80),
                    kind .. " " .. tostring(counts[kind])
                )
            end
        end
    )
end

describe("Edit Conditions over the contract", function()
    examples("")
    local all = {}
    for _, c in ipairs(G.classes()) do
        all[#all + 1] = c.class
    end
    corpus("", all)
end)
describe("Edit Conditions over the contract", function()
    examples(" #puc")
    corpus(" #puc", { G.classes()[1].class })
end)
