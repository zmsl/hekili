local _, ns = ...
-- UI/Kit/AplEditor/ConditionModel.lua (L2409 lane E1M, APL editor code design 2.6, 3): what Edit Conditions holds while it
-- is open, without a frame: the condition's tree, the picked row, the view, the issues, whether Accept may be pressed, and
-- the edits. Every edit is the contract's Condition.Apply, every text its Render, every issue its Check, every word its Docs or
-- the caller's: this file reads no condition itself. A place is a node's id (List's row key), so the calls are the buttons'.
--
-- New( input ): Common.lua's input with text, restrict (code design 3.4; nil: a yes/no condition) and resultLabel (the total
-- line's; nil: "Result"). To read, never to write:
--   view       "checks" | "text"; a text with an error has only the text
--   text, kind the condition now, and what it makes: "bool" | "number" | "unknown" (nil: nothing, or an error)
--   issues     the contract's issues with the condition (from, to: places in `text`)
--   errors, warnings   how many: of those and, in the Checks view, the drafts' (each on its row: row.draft.issue, not in `issues`)
--   accept, reason             whether Accept may be pressed, and why not, in one line
--   changed    the text is not the one it was opened with, byte for byte
--   selected   the picked row's id, or nil: it follows a moved row, and goes with a deleted one
--   dropped    the drafts the last edit had no place for, { { id, part, text }, ... }, or nil (Dropped: also those the Text view
--              leaves out)
--   failed     true after Forget, until the text changes
-- A row (Rows, top to bottom; the outermost group is the first): { id, depth, kind = "group" | "check", negated, expr (its own
--   text), issues, marker = "error" | "warning" | nil, pass (true, false, nil: not known), number (what it makes now, where
--   the caller's field takes numbers and the condition makes one), now (its left side's value),
--   up, down, out, into (whether it can move there) } and
--   a group    any, implied
--   a check    parts = { { role = "namespace" | "object" | "field" | "op" | "value", from, to }, ... } in expr; raw (a check with no such
--              shape, its whole text), or key, op (nil: the value alone), value; category, name, property (the player's own words),
--              item (what the lookup has for the name: item.key is the picker's row), choices and choice (a setting's);
--              draft = { part = "value" | "raw", text, issue }: typed, with an error, not in the condition yet: Accept waits for it
--              (the issue's places count in the check as typed: key, operator and value)
-- An edit returns true when it changed something; false for an id that is no row (nil too).
--
-- An edit reads the whole condition again (the contract's Apply and Check work on all of it); a row's own part is read once and
-- kept until the row changes.

local pairs, ipairs, type = pairs, ipairs, type
local sort, max, min, abs = table.sort, math.max, math.min, math.abs

local E = ns.AplEditor
local Model = {}
local meta = { __index = Model }
E.ConditionModel = {}

-- what a new check says until the player picks: known to every class, and true in any fight
local NEW = { key = "active_enemies", op = ">=", value = "1" }
-- the property a name starts with, when it has one of these; else its first
local START = { "up", "exists", "enabled" }
local OWN = { text = "string", restrict = "table?", resultLabel = "string?" } -- l10n: verbatim

function E.ConditionModel.New(input)
    E.CheckInput(input, OWN)
    local self = setmetatable({
        input = input,
        C = input.contract.Condition,
        Docs = input.contract.Docs,
        names = input.names,
        restrict = input.restrict,
        text = input.text,
        values = {}, -- [a text] = its value when it was asked last
        drafts = {}, -- [id] = { part, text, issue }
        kept = {}, -- [id] = what an unchanged node says of itself (Of)
    }, meta)
    self.tree = self.C.Parse(self.text)
    self.view = self.tree and "checks" or "text"
    self:Read()
    return self
end

-- Reading the tree ------------------------------------------------------------------------------------------------------------

local function walk(node, fn, parent, index, depth)
    fn(node, parent, index, depth or 0)
    for i, item in ipairs(node.items or {}) do
        walk(item, fn, node, i, (depth or 0) + 1)
    end
end

-- the nodes from top to bottom; each one's group and place behind it (Find)
function Model:Order()
    if not self.order then
        local order, places = {}, {}
        if self.tree then
            walk(self.tree.root, function(n, parent, index)
                order[#order + 1], places[n.id] = n, { n, parent, index }
            end)
        end
        self.order, self.places = order, places
    end
    return self.order
end

-- node, its group, its place in it
function Model:Find(id)
    self:Order()
    local at = self.places[id]
    if at then
        return at[1], at[2], at[3]
    end
end

-- a node's own text, and for a check what it names and where its parts stand: { expr, parts, category, name, property, item }
function Model:Of(node)
    local of = self.kept[node.id]
    if not of then
        of = { expr = self.C.Render(self.tree, node.id) }
        if node.kind == "check" then
            of.parts = self:Parts(node, of.expr)
            if node.key then
                of.category, of.name, of.property, of.item = self:Resolve(node)
            end
        end
        self.kept[node.id] = of
    end
    return of
end

-- Accept's state: the issues' and, in the Checks view, the drafts' (the Text view shows the whole text without them)
function Model:Judge()
    local first
    self.errors, self.warnings = 0, 0
    for _, i in ipairs(self.issues) do
        if i.severity == "error" then
            self.errors, first = self.errors + 1, first or i
        else
            self.warnings = self.warnings + 1
        end
    end
    if self.view == "checks" then
        for _, node in ipairs(self:Order()) do
            local draft = self.drafts[node.id]
            if draft then
                self.errors, first = self.errors + 1, first or draft.issue
            end
        end
    end
    self.accept = self.errors == 0
    self.reason = first and self.Docs.IssueText(first) or nil
    self.rows, self.summary = nil, nil
end

-- the state after the tree or the text changed
function Model:Read()
    local now = self.values[self.text]
    self.issues, self.kind = self.C.Check(self.tree or self.text, self.restrict, self.names, now)
    self.changed = self.text ~= self.input.text
    self.asked, self.failed = nil, nil
    self:Judge()
end

-- One edit, `op.times` over (nil: once). `picked`: fn( new tree ) -> the id to pick. Without a change: false, and the issues of a
-- check with an error.
function Model:Apply(op, picked)
    if not self:Find(op.id) then -- the contract would take the whole condition for a missing id
        return false
    end
    local new, issues = self.C.Apply(self.tree, op)
    if new == self.tree then
        return false, issues
    end
    for _ = 2, op.times or 1 do -- a row dragged over several others of its group
        new = self.C.Apply(new, op)
    end
    if new.root.negated and not new.root.items[1] then -- the last check took its Not with it
        new = self.C.Apply(new, { kind = "not", id = new.root.id, negated = false })
    end
    self.dropped = nil
    self.tree, self.text, self.order = new, self.C.Render(new), nil
    walk(new.root, function(n)
        if n.dirty then -- a node Apply has not touched is the text it was opened with
            self.kept[n.id] = nil
        end
    end)
    if picked then
        self.selected = picked(new)
    end
    if self.selected and not self:Find(self.selected) then
        self.selected = picked and new.root.id or nil -- a group that is alone in its group is that group
    end
    for id in pairs(self.drafts) do
        if id == op.id and op.kind == "edit" or not self:Find(id) then
            self.drafts[id] = nil
        end
    end
    self:Read()
    return true
end

-- Places and shape ------------------------------------------------------------------------------------------------------------

--- Picks the row `id` (nil: none).
function Model:Select(id)
    self.selected = self:Find(id) and id or nil
end

-- `index` as a place in `group`: the nearest there is (nil: its end); the contract takes any number and loses the check
local function place(group, index)
    return index and max(1, min(index, #group.items + 1))
end

function Model:Add(kind, id, check, index)
    local node, parent, at = self:Find(id)
    if not node then
        return false
    end
    if node.kind == "check" then
        node, index = parent, index or at + 1
    end
    local first = self.tree.nextId
    return self:Apply({ kind = kind, id = node.id, index = place(node, index), check = check or NEW }, function(new)
        return kind == "add_group" and new.nextId - 1 or first -- Apply numbers a group after its check
    end)
end

--- Adds a check, `check` as Condition.Apply takes it (nil: one to start from), or a group with one: in the group `id` at `index`
--- (nil: its end), or right behind the check `id`.
function Model:AddCheck(id, check, index)
    return self:Add("add_check", id, check, index)
end
function Model:AddGroup(id, check, index)
    return self:Add("add_group", id, check, index)
end

function Model:Delete(id)
    return self:Apply({ kind = "delete", id = id })
end

--- A second one right behind it. A Not the compiler misreads is written as it was meant (as Fix does).
function Model:Duplicate(id)
    local _, parent, at = self:Find(id)
    return parent ~= nil and self:Add("add_check", parent.id, { raw = self:Of((self:Find(id))).expr }, at + 1)
end

--- Moves it `where`: "up" or "down" in its group, "out" of it (behind it).
function Model:Move(id, where)
    if where ~= "out" then
        return self:Apply({ kind = "move_" .. where, id = id })
    end
    local _, parent = self:Find(id)
    local _, above, at = self:Find(parent and parent.id)
    return above ~= nil and self:MoveInto(id, above.id, at + 1)
end

--- Moves it into the group `into` (one of Targets), at `index` (nil: its end).
function Model:MoveInto(id, into, index)
    local group = self:Find(into)
    return group ~= nil
        and group.kind == "group"
        and self:Apply({ kind = "move_into", id = id, into = into, index = place(group, index) })
end

--- Where `id` lands `where` the list says ("before" or "after" the row `key`, "first" or "last" in the group `key`): the group,
--- the place in it once `id` has left its own, and `id`'s own group and place. nil: nowhere, or where it is.
function Model:Landing(id, where, key)
    local node, own, from = self:Find(id)
    local at, group, index = self:Find(key)
    if where == "first" or where == "last" then
        group, index = at, where == "first" and 1 or at and at.items and #at.items + 1
    elseif group and where == "after" then
        index = index + 1
    end
    if not own or not group or group.kind ~= "group" then
        return nil
    end
    if group == own then
        index = index > from and index - 1 or index
        if index == from then
            return nil
        end
    end
    local up = group
    while up do -- never into itself
        if up == node then
            return nil
        end
        local _, above = self:Find(up.id)
        up = above
    end
    return group, index, own, from
end

--- The row dropped there: one edit, and it is the picked one; a group that is alone in its new group is that group.
function Model:Drop(id, where, key)
    local group, index, own, from = self:Landing(id, where, key)
    if not group then
        return false
    end
    local done
    if group == own then
        done = self:Apply({ kind = index < from and "move_up" or "move_down", id = id, times = abs(index - from) })
    else
        done = self:MoveInto(id, group.id, index)
    end
    self:Select(self:Find(id) and id or group.id)
    return done
end

--- The groups `id` can move into, as ids from top to bottom: not its own, not itself, none inside it.
function Model:Targets(id)
    local out, inside = {}, {}
    local node, own = self:Find(id)
    if own then
        walk(node, function(n)
            inside[n.id] = true
        end)
        walk(self.tree.root, function(n)
            if n.kind == "group" and n ~= own and not inside[n.id] then
                out[#out + 1] = n.id
            end
        end)
    end
    return out
end

--- Any of (true) or All of (false).
function Model:SetAny(id, any)
    return self:Apply({ kind = "any", id = id, any = any })
end
--- Not on a check or a group; an empty condition has nothing to turn round.
function Model:SetNot(id, negated)
    local node = self:Find(id)
    return node ~= nil
        and (node.kind == "check" or node.items[1] ~= nil)
        and self:Apply({ kind = "not", id = id, negated = negated })
end

--- The repair an issue offers (issue.fix), only ever by a click.
function Model:Fix(issue)
    return issue.fix ~= nil and self:Apply({ kind = issue.fix, id = issue.id })
end

-- What a check names ----------------------------------------------------------------------------------------------------------

local function byText(a, b)
    if a.text ~= b.text then
        return a.text < b.text
    end
    return a.key < b.key
end

-- the grammar's names that stand alone (time, moving), as items: { [key] = item, list = { item, ... } }
function Model:Alone()
    if not self.alone then
        local out = { list = {} }
        for key, row in pairs(self.C.NAMES) do
            if not row.object and not row.fields then
                local words = self.Docs.NS[key]
                local item = { kind = "scalar", key = key, text = words and words.label or key, type = row.type }
                out[key], out.list[#out.list + 1] = item, item
            end
        end
        sort(out.list, byText)
        self.alone = out
    end
    return self.alone
end

--- The categories, by their words: { { key, text, info (one line on it, or nil), nameless }, ... }. Each word before a dot that
--- takes a name or a property is one; then "resource", and "state" for the names that stand alone and what the class registered.
--- One that takes names and has none here is not listed; `nameless`: it takes only a property (the target).
function Model:Categories()
    if not self.categories then
        local out = {}
        for key, row in pairs(self.C.NAMES) do
            if row.object and self:Names(key)[1] or not row.object and row.fields then
                local words = self.Docs.NS[key]
                out[#out + 1] = {
                    key = key,
                    text = words and words.label or key,
                    info = words and words.info,
                    nameless = not row.object,
                }
            end
        end
        if self:Names("resource")[1] then
            out[#out + 1] = { key = "resource", text = self.input.strings.resource }
        end
        out[#out + 1] = { key = "state", text = self.input.strings.other }
        sort(out, byText)
        self.categories = out
    end
    return self.categories
end

--- The names to pick from in `category`, as the lookup's groups; none: it takes only a property (the target's).
function Model:Names(category)
    local row = self.C.NAMES[category]
    if row then
        return row.object and self.names.groups(row.object) or {}
    elseif category == "resource" then
        return self.names.groups("resource")
    end
    local out = { { items = self:Alone().list } }
    for _, kind in ipairs({ "scalar", "table" }) do
        for _, g in ipairs(self.names.groups(kind)) do
            out[#out + 1] = g
        end
    end
    return out
end

-- a check's category, name, property, and the lookup's item for the name
function Model:Resolve(check)
    local name = check.name
    local space = name.namespace
    local row = self.C.NAMES[space]
    if row and row.object then
        return space, name.object, name.field, name.object and self.names.get(row.object, name.object)
    elseif row and row.fields then
        return space, nil, name.field
    end
    local item = self:Alone()[space]
    if item then
        return "state", space, nil, item
    end
    item = self.names.get("resource", space)
    if item then
        return "resource", space, name.field or "current", item
    end
    item = self.names.get("scalar", check.key)
    if item then
        return "state", check.key, nil, item
    end
    return "state", space, name.field, self.names.get("table", space)
end

-- { [property] = its type and words } of a category, or of a table's item
function Model:Fields(category, item)
    local row = self.C.NAMES[category]
    if row then
        return row.fields, self.Docs.NS[category] and self.Docs.NS[category].fields
    elseif category == "resource" then
        return self.C.RESOURCE, self.Docs.RESOURCE.fields
    end
    return item and item.fields, item and item.fields
end

-- one entry for the names that share their words (AplDocs): `own`, the one the text has, else the first documented
local function listed(fields, words, own)
    local out, said = {}, {}
    for key, f in pairs(fields or {}) do
        local w = words and words[key]
        local o = w and said[w]
        if not o then
            o = { text = w and w.label or key }
            out[#out + 1], said[w or key] = o, o
        end
        local first, was = w and w.first, o.key
        if not was or key == own or was ~= own and (key == first or was ~= first and key < was) then
            o.key, o.type = key, f.type
        end
    end
    sort(out, byText)
    return out
end

--- The properties the check `id` can have, by their words: { { key, text, type }, ... }; of several names for one, the text's own.
function Model:Properties(id)
    local check = self:Find(id)
    if not check or not check.key then
        return {}
    end
    local category, _, field, item = self:Resolve(check)
    local fields, words = self:Fields(category, item)
    return listed(fields, words, field)
end

-- `field` when the category has it, else the one to start with (nil: it needs none)
function Model:Start(category, item, field)
    local fields, words = self:Fields(category, item)
    if not fields or field and fields[field] then
        return field and fields and field or nil
    end
    for _, key in ipairs(START) do
        if fields[key] then
            return key
        end
    end
    local first = category ~= "resource" and not (self.C.NAMES[category] or {}).type and listed(fields, words)[1]
    return first and first.key or nil
end

-- the choice a value stands for
local function choiceOf(item, value)
    for _, c in ipairs(item and item.choices or {}) do
        if c.write == value then
            return c
        end
    end
end

-- The row `id` as `check` after a pick. A value typed with an error stays in its box if there still is one, read again behind what
-- was picked; a choice is picked and not typed, and a whole check typed is written anew: then the draft is `dropped`.
function Model:Pick(id, check, choices)
    local draft = self.drafts[id]
    if not self:Apply({ kind = "edit", id = id, check = check }) then
        return false
    end
    if draft then
        local node = self:Find(id)
        if draft.part == "value" and node and node.op and not choices then
            self:SetValue(id, draft.text)
        else
            self.dropped = { { id = id, part = draft.part, text = draft.text } }
        end
    end
    return true
end

-- The check `id` with `key` on its left. What stood on its right stays when it still says something: a yes/no takes no
-- comparison, a setting with choices one of them, and a yes/no that became a number gets a comparison to fill in.
function Model:Rename(id, check, key, item)
    local _, _, _, old = self:Resolve(check)
    local _, was = self.C.Check(check.key, nil, self.names)
    local _, is = self.C.Check(key, nil, self.names)
    local op, value = check.op, check.value
    if item and item.choices then
        op = (op == "=" or op == "!=") and op or "="
        value = choiceOf(item, value) and value or item.choices[1].write
    elseif is == "bool" then
        op, value = nil, nil
    elseif op and choiceOf(old, value) then
        value = "1"
    elseif not op and was == "bool" and (not self.restrict or self.restrict.resultType == "boolean") then
        op, value = NEW.op, NEW.value
    end
    return self:Pick(id, { key = key, op = op, value = value }, item and item.choices)
end

-- a key's part by its role: its first and last place, or nil
function Model:Part(key, role)
    for _, part in ipairs(self.C.Tokenize(key)[1].parts or {}) do
        if part.role == role then
            return part.from, part.to
        end
    end
end

local function splice(key, from, to, word)
    return key:sub(1, from - 1) .. word .. key:sub(to + 1)
end

--- The category of a check. The name stays when the new one takes the same kind, else the first one offered; the property
--- stays when the new one has it.
function Model:SetCategory(id, category)
    local check = self:Find(id)
    if not check or not check.key then
        return false
    end
    local was, name, field, item = self:Resolve(check)
    if was == category then
        return false
    end
    local row, old = self.C.NAMES[category], self.C.NAMES[was]
    if row and not row.object then
        local start = self:Start(category, nil, field)
        return self:Rename(id, check, category .. (start and "." .. start or ""))
    elseif not (row and old and old.object == row.object and name) then
        local g = self:Names(category)[1]
        if not g then
            return false -- nothing of that kind here
        end
        item = g.items[1]
        name = item.key
    end
    if not row then
        return self:Rename(id, check, self:Whole(category, item, field), item)
    end
    local index = ""
    if row.index then
        local _, before = self:Part(check.key, "namespace")
        local from = old and old.index and self:Part(check.key, "object")
        index = from and check.key:sub(before + 2, from - 1) or "1."
    end
    local start = self:Start(category, item, field)
    return self:Rename(id, check, category .. "." .. index .. name .. (start and "." .. start or ""), item)
end

-- the key of a resource's or a state name's item, with `field` when it has it
function Model:Whole(category, item, field)
    local start = self:Start(category, item, field)
    return item.key .. (start and "." .. start or "")
end

--- The name of a check: an item's key. The word it has stays when it is another word for the same thing.
function Model:SetName(id, key)
    local check = self:Find(id)
    if not check or not check.key then
        return false
    end
    local category, name, field, old = self:Resolve(check)
    if key == name or old and old.key == key then
        return false
    end
    local row = self.C.NAMES[category]
    if row then
        local from, to = self:Part(check.key, "object")
        return from ~= nil and self:Rename(id, check, splice(check.key, from, to, key), self.names.get(row.object, key))
    end
    local item = category == "resource" and self.names.get("resource", key)
        or category == "state" and (self:Alone()[key] or self.names.get("scalar", key) or self.names.get("table", key))
        or { key = key }
    if category == "resource" and not check.name.field then
        field = nil -- the amount, written without its word
    end
    return self:Rename(id, check, self:Whole(category, item, field), item)
end

--- The property of a check.
function Model:SetProperty(id, field)
    local check = self:Find(id)
    if not check or not check.key then
        return false
    end
    local _, _, was, item = self:Resolve(check)
    if was == field then
        return false
    end
    local from, to = self:Part(check.key, "field")
    return self:Rename(id, check, from and splice(check.key, from, to, field) or check.key .. "." .. field, item)
end

--- The operators a check's row offers: { { key, text }, ... }: the comparisons and the calculations, then "" for the value alone.
--- The others are the group's (`&`, `|`), its Not's (`!`), or part of a check's own text (SetRaw).
function Model:Operators()
    if not self.operators then
        local out = {}
        for _, o in ipairs(self.C.OPERATORS) do
            if o.compare or o.result == "number" and not o.prefix then
                out[#out + 1] = { key = o.symbol, text = self.Docs.OP[o.symbol].label }
            end
        end
        out[#out + 1] = { key = "", text = self.input.strings.value_only }
        self.operators = out
    end
    return self.operators
end

function Model:Calculates(op)
    for _, o in ipairs(self.C.OPERATORS) do
        if o.symbol == op then
            return o.result == "number"
        end
    end
end

-- `check` with its value in brackets where the value is right alone and not behind the operator: a-b behind `-` falls apart, -2 there
-- is an error. A yes/no stays as typed: it ends the calculation (10>50) or makes a group.
function Model:Bracket(id, check)
    local _, makes = self.C.Check(check.value, nil, self.names) -- nil: nothing, or an error
    if not makes or makes == "bool" then
        return check
    end
    local new, issues = self.C.Apply(self.tree, { kind = "edit", id = id, check = check })
    local node -- gone when its group became the whole condition
    walk(new.root, function(n)
        node = n.id == id and n or node
    end)
    if new == self.tree and issues or not node or node.op ~= check.op then
        check.value = "(" .. check.value .. ")"
    end
    return check
end

--- The operator of a check, one of Operators; "": the value alone.
function Model:SetOperator(id, op)
    local check = self:Find(id)
    if not check or not check.key or op == (check.op or "") then
        return false
    elseif op == "" then
        return self:Pick(id, { key = check.key })
    end
    local _, _, _, item = self:Resolve(check)
    local value = check.value or item and item.choices and item.choices[1].write or NEW.value
    return self:Pick(id, self:Bracket(id, { key = check.key, op = op, value = value }), item and item.choices)
end

-- The contract's issue with a check as its value's box says it: there a number is missing, not a check, unless the value holds
-- checks of its own (3&).
function Model:InValue(issue, text)
    if issue.code ~= "missing_end" and issue.code ~= "missing_check" then
        return issue
    end
    local last
    for _, t in ipairs(self.C.Tokenize(text)) do
        last = t.kind ~= "space" and text:sub(t.from, t.to) or last
        if last == "&" or last == "|" or last == "!" then
            return issue
        end
    end
    local code = issue.code == "missing_check" and "number_before" or last and "number_after" or "number"
    return {
        severity = issue.severity,
        code = code,
        from = issue.from,
        to = issue.to,
        args = { before = issue.args.before, after = last },
    }
end

-- a check's text as typed: into the condition, or with an error a draft on its row
function Model:Type(id, part, text, was, check)
    local drafted = self.drafts[id] ~= nil
    if text == was then -- a box saying again what it was given is no edit
        self.drafts[id] = nil
        self:Judge()
        return drafted
    end
    local changed, issues = self:Apply({ kind = "edit", id = id, check = check })
    if issues then
        local issue
        for _, i in ipairs(issues) do -- a warning may stand before the error that refused it
            issue = issue or i.severity == "error" and i or nil
        end
        issue = part == "value" and self:InValue(issue, text) or issue
        self.drafts[id], self.dropped = { part = part, text = text, issue = issue }, nil
        self:Judge()
    end
    return changed
end

--- What a check compares or calculates with, as text (a choice: its `write`). False with an error in it: the row's draft.
function Model:SetValue(id, text)
    local check = self:Find(id)
    if not check or not check.op then
        return false
    end
    local typed = { key = check.key, op = check.op, value = text }
    if self:Calculates(check.op) then
        typed = self:Bracket(id, typed)
    end
    return self:Type(id, "value", text, check.value, typed)
end

--- A whole check as text, without its Not. False with an error in it: the row's draft.
function Model:SetRaw(id, text)
    local check = self:Find(id)
    if not check or check.kind ~= "check" then
        return false
    end
    return self:Type(id, "raw", text, check.raw, { raw = text })
end

-- The Text view ---------------------------------------------------------------------------------------------------------------

--- "checks" or "text"; false when it shows that already, or for the checks of a text with an error.
function Model:SetView(view)
    if view == self.view or view == "checks" and not self.tree then
        return false
    end
    self.view = view
    self:Judge()
    return true
end

-- the drafts there are, put behind `out`, as `dropped` has them
function Model:Drafts(out)
    for _, node in ipairs(self:Order()) do
        local draft = self.drafts[node.id]
        out[#out + 1] = draft and { id = node.id, part = draft.part, text = draft.text }
    end
    return out
end

--- What the player typed and the condition as it is shown has not: the drafts the last edit dropped, and those that wait in the
--- Checks view while the text is shown.
function Model:Dropped()
    local out = {}
    for i, draft in ipairs(self.dropped or {}) do
        out[i] = draft
    end
    return self.view == "text" and self:Drafts(out) or out
end

--- The whole condition as typed. With an error it stays as it is, in the Text view, until it has none.
function Model:SetText(text)
    if text == self.text then
        return false
    end
    local drafts = self:Drafts({})
    self.dropped = drafts[1] and drafts or nil
    self.tree, self.text = self.C.Parse(text), text
    self.order, self.kept = nil, {}
    self.selected, self.drafts = nil, {} -- the new tree numbers its rows from one again
    if not self.tree then
        self.view = "text"
    end
    self:Read()
    return true
end

-- The values now --------------------------------------------------------------------------------------------------------------

--- Asks the caller for the values now, a few times a second at most, and after an edit; true when one is another than before.
--- A text it has no answer for (hidden, not accepted yet, no target) has none, and what hangs on it no mark.
function Model:Evaluate()
    local evaluate = self.input.evaluate
    if not evaluate or not self.tree or self.failed then
        return false
    end
    local changed = false
    if not self.asked then
        local asked, seen = {}, {}
        local function ask(text)
            if text and not seen[text] then
                asked[#asked + 1], seen[text] = text, true
            end
        end
        ask(self.text)
        walk(self.tree.root, function(n)
            if n.kind == "check" then
                ask(self:Of(n).expr)
                ask(n.key or n.raw)
            end
        end)
        for text in pairs(self.values) do
            if not seen[text] then
                self.values[text] = nil
            end
        end
        self.asked = asked
    end
    local got = evaluate(self.asked) or {} -- the caller's own table, filled again by its next call
    local before = self.values[self.text]
    for _, text in ipairs(self.asked) do
        if self.values[text] ~= got[text] then
            self.values[text], changed = got[text], true
        end
    end
    if self.restrict and self.values[self.text] ~= before then
        local asked = self.asked
        self:Read() -- a value out of range is a warning
        self.asked = asked
    elseif changed then
        self.moved, self.summary = true, nil
    end
    return changed
end

--- `evaluate` raised (E.Ask): nothing is known, and it is not asked again until the text changes.
function Model:Forget()
    self.values = {}
    self:Read()
    self.failed = true
end

local SURE = { ["true"] = true, ["false"] = false } -- what needs no reader

-- each node's pass mark by id
function Model:Marks()
    local values = {}
    walk(self.tree.root, function(n)
        local draft = self.view == "checks" and self.drafts[n.id] -- its box says something else than the condition
        if n.kind == "check" and not draft and not (n.quirk and not n.dirty) then -- a misread one is not what its row says
            local known = self.values[self:Of(n).expr]
            if known == nil and not n.op and SURE[n.key] ~= nil then
                known = SURE[n.key] ~= n.negated
            end
            values[n.id] = known
        end
    end)
    return self.C.Fold(self.tree, values)
end

-- What the view draws ---------------------------------------------------------------------------------------------------------

-- what a text of the condition makes now, where that is a number for the caller's field; a yes/no field has no use for one
function Model:Number(text, id)
    local restrict, value = self.restrict, self.values[text]
    if not restrict or restrict.resultType == "boolean" or self.kind == "bool" or type(value) ~= "number" then
        return nil
    end
    for draft in pairs(self.view == "checks" and self.drafts or {}) do
        if not id or id == draft or self:Find(id).kind == "group" then
            return nil -- not the number of what the boxes say
        end
    end
    return value
end

-- how many groups `node` holds, itself for one; each node's onto `held` by id
local function countGroups(node, held)
    local n = node.kind == "group" and 1 or 0
    for _, item in ipairs(node.items or {}) do
        n = n + countGroups(item, held)
    end
    held[node.id] = n
    return n
end

-- where a check's parts stand in its own text
function Model:Parts(check, expr)
    local out = {}
    local from, to = expr:find(check.key or check.raw, 1, true)
    if not check.key then
        return { { role = "value", from = from, to = to } }
    end
    for _, part in ipairs(self.C.Tokenize(check.key)[1].parts or { { role = "namespace", from = 1, to = #check.key } }) do
        out[#out + 1] = { role = part.role, from = from + part.from - 1, to = from + part.to - 1 }
    end
    if check.op then
        for _, t in ipairs(self.C.Tokenize(expr)) do
            if t.from > to and t.kind == "op" then
                out[#out + 1] = { role = "op", from = t.from, to = t.to }
                from, to = expr:find(check.value, t.to + 1, true)
                out[#out + 1] = { role = "value", from = from, to = to }
                break
            end
        end
    end
    return out
end

-- what the rows make now
function Model:Now(rows)
    local marks = rows[1] and self:Marks()
    for _, r in ipairs(rows) do
        r.pass, r.number = marks[r.id], self:Number(r.expr, r.id)
        if r.kind == "check" then
            r.now = self.values[r.key or r.raw]
        end
    end
    self.moved = false
end

--- The Checks view's rows (above); a new list after each change, none for a text with an error. Values that moved are written
--- into the rows there are.
function Model:Rows()
    if self.rows then
        if self.moved then
            self:Now(self.rows)
        end
        return self.rows
    end
    local rows, by = {}, {}
    if self.tree then
        local held = {}
        local groups = countGroups(self.tree.root, held)
        walk(self.tree.root, function(n, parent, index, depth)
            local of = self:Of(n)
            local r = {
                id = n.id,
                depth = depth,
                kind = n.kind,
                negated = n.negated,
                expr = of.expr,
                issues = {},
                empty = n.kind == "group" and not n.items[1],
                up = parent ~= nil and index > 1,
                down = parent ~= nil and index < #parent.items,
                out = depth > 1,
                into = parent ~= nil and groups - held[n.id] > 1, -- Targets has one: its own group is none
            }
            if n.kind == "group" then
                r.any, r.implied = n.any, n.implied
            else
                r.raw, r.key, r.op, r.value = n.raw, n.key, n.op, n.value
                r.parts = of.parts
                r.category, r.name, r.property, r.item = of.category, of.name, of.property, of.item
                r.choices = r.item and r.item.choices
                r.choice = choiceOf(r.item, n.value)
                r.draft = self.drafts[n.id]
            end
            rows[#rows + 1], by[n.id] = r, r
        end)
        for _, i in ipairs(self.issues) do
            local r = by[i.id]
            r.issues[#r.issues + 1] = i
            r.marker = r.marker == "error" and r.marker or i.severity
        end
        for id, draft in pairs(self.drafts) do
            local r = by[id]
            r.issues[#r.issues + 1], r.marker = draft.issue, "error"
        end
        self:Now(rows)
    end
    self.rows = rows
    return rows
end

--- The row `id`, and its place among Rows; nil: there is none.
function Model:Row(id)
    for i, row in ipairs(self:Rows()) do
        if row.id == id then
            return row, i
        end
    end
end

--- The checks nobody knows the answer of now that the group `id` waits for, as rows from top to bottom.
function Model:Unknown(id)
    local out, by = {}, {}
    for _, row in ipairs(self:Rows()) do
        by[row.id] = row
    end
    local function look(node)
        for _, item in ipairs(node.items or {}) do
            if by[item.id].pass == nil then
                out[#out + 1] = item.kind == "check" and by[item.id] or nil
                look(item)
            end
        end
    end
    look(self:Find(id) or {})
    return out
end

--- The Summary's rows: the contract's sentences (Docs.Describe), each with `pass` and `now` as in Rows. The same rows until the
--- condition changes; a value that moved is written into them.
function Model:Summary()
    if not self.summary then
        local out = {}
        if self.tree then
            local marks = self:Marks()
            if self.told ~= self.tree then
                self.told, self.sentences = self.tree, self.Docs.Describe(self.tree, self.names)
            end
            out = self.sentences
            for _, row in ipairs(out) do
                local node = self:Find(row.id)
                row.pass, row.now = marks[row.id], self.values[node.key or node.raw]
                row.number = self:Number(self:Of(node).expr, node.id)
            end
            if not out[2] then
                out[1].pass, out[1].number = marks[self.tree.root.id], self:Number(self.text) -- its one line says the root's Not too
            end
        end
        self.summary = out
    end
    return self.summary
end

--- The line under the Summary: its label, and what the condition makes now: true, false, a number, or nil (not known).
function Model:Total()
    local value = self:Number(self.text)
    if value == nil then
        value = self.tree and self:Marks()[self.tree.root.id]
    end
    return self.input.resultLabel or self.input.strings.result, value
end

--- What Accept hands back: { text, issues, changed }.
function Model:Result()
    return { text = self.text, issues = self.issues, changed = self.changed }
end
