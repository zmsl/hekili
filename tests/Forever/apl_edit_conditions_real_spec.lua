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
local ROUNDS = 1200 * SCALE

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
        -- a number is wanted: nothing to compare with is added
        m = open("buff.a.up", { resultType = "number" })
        assert.is_true(m:SetProperty(at(m, "buff.a.up"), "stack"))
        assert.are.equal("buff.a.stack", m.text)
    end)

    it("offers every category, name and property, in a fixed order" .. vm, function()
        local m = open("buff.a.up")
        local seen = {}
        for _, c in ipairs(m:Categories()) do
            seen[c.key] = c.text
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
    end)

    it("keeps a value with an error as the row's own draft, and Accept waits for it" .. vm, function()
        local m = open("time>2&moving")
        local id = at(m, "time>2")
        assert.is_false(m:SetValue(id, "2+"))
        assert.are.equal("time>2&moving", m.text)
        assert.are.same({ "2+", "value" }, { row(m, id).draft.text, row(m, id).draft.part })
        assert.is_false(m.accept)
        assert.are.equal("A check is missing at the end.", m.reason)
        assert.are.equal("error", row(m, id).marker)
        assert.is_true(m:SetNot(at(m, "moving"), true)) -- another row's edit leaves it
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
        assert.is_true(m:SetText("moving&moving"))
        assert.is_nil(m.selected)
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

describe("Edit Conditions over the contract", function()
    examples("")
end)
describe("Edit Conditions over the contract", function()
    examples(" #puc")
end)
