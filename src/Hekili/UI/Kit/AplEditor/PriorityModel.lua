local _, ns = ...
-- UI/Kit/AplEditor/PriorityModel.lua (L2409 lane E3M, APL editor code design 2.6; research 5.2, rules 1a to 1e): what Edit
-- Priority holds while it is open, without a frame: a copy of the action lists, the picked entry, the issues, whether Accept
-- may be pressed, and the edits. The text, the issues and the words are the contract's; one entry is Edit Entry's (EntryModel.lua).
--
-- A list exists exactly while an entry belongs to it (1c, 1e). Import writes a switched-off Wait into an empty `default` or
-- `precombat` and drops any other empty list; so does this model, at once, and says so: what the player sees is what he gets.
--
-- New( input ): Common.lua's input with lists ({ [name] = { entry, ... } }, text form; copied), order (their names; nil: default first,
-- then by name; a list it leaves out comes last), select = { list, index }, parseText = fn( text ) -> lists (text form; nil: not
-- readable), order, issues, comments; the view's: noticeActions = { { text, onClick }, ... }, buttons beside `notice`. `evaluate` gets (texts, key, list, index): the option asked about (nil: the conditions) and where the
-- entry stood in the lists that came in; it is not asked about a new one. To read, never to write:
-- comments: the player's own lines over the entries, which no entry holds: { lists = { [list] = { [index] = { text, says, rest } } }, foot (those
-- under the last entry) }. `says` = { [key] = value }: options the
-- entry has from those lines; they stand there and not in its own line, until the player gives one another value: then `rest`
-- (nil: nothing) is what stays. They go where their entry goes.
-- source, write (nil: the contract writes the text): the text the lists were read from (nil: none), and fn( text, lists, from ) -> the same
-- text saying what `lists` say (stored form), its other lines as they are; from[ list ][ index ] = { list, index }: that entry's place in
-- `text`, nil for a new one. Asked first with the lists as they were read; nil: the contract writes it.
--   list, selected   the action list shown, and the picked entry's id (nil: none): an id is one entry's, wherever it moves
--   text             the priority as `write` or the contract writes it
--   notes            { { code = "comment", list, index, key }, ... }: a comment the text leaves out (gone = true: lost when the entry was
--                    edited, or the text replaced: then list and index are where it stood before; without a key: one of `comments`);
--                    { code = "empty_list",
--                    list }: a list that came in without an entry, and is not in the text
--   issues, errors, warnings, accept, reason   as in ConditionModel.lua; an issue has its list, and its entry's index and key;
--                    "unused_list" also has into, the list AddCall( list ) would put the call in. An error that was there at
--                    open is a warning here, wherever its entry goes and through SetText: only the player's own close Accept
--   changed          the text is not the one it was opened with
-- A list (Lists): { key, count, unused (nothing enabled runs it), fixed (its entries only declare: no new ones, none leaves it),
--   root (always there: DeleteList does not take it), marker, issues }. A row (Rows, the shown list's): { id, index, text (its line), type, entry, enabled, placeholder (the Wait of an empty
--   list), calls (the list it runs), issues, marker, up, down (whether it can move there), delete }.
--   typed            the text SetText could not read (nil: none): it is kept, `issues` then are its faults, each with its line, and
--                    Accept is closed until a text reads
-- An edit returns true when it changed something. One that would take the last entry of a list others run returns false and a
-- question { list, calls = { { list, index, id }, ... }, instead = { name, ... }, gone = { name, ... } } (1b): call it again with one of
-- `instead` (every call runs that list) or "delete" (the calls go, and the lists in `gone`, which held nothing else). DeleteList asks
-- it each time, also with no calls; `count` is how many entries go with the list.

local pairs, ipairs, tostring = pairs, ipairs, tostring
local sort, insert, remove = table.sort, table.insert, table.remove

local E = ns.AplEditor
local Model = {}
local meta = { __index = Model }
E.PriorityModel = {}

local OWN = {
    lists = "table",
    order = "table?",
    select = "table?",
    parseText = "function?",
    source = "string?",
    write = "function?",
    noticeActions = "table?",
    comments = "table?",
} -- l10n: verbatim
local USES = { Unparse = "function", Packed = "function" }
for name, want in pairs(E.EntryModel.USES) do
    USES[name] = want
end

-- the lists every update starts from: they are always there (1a)
local ROOT = { "default", "precombat" }
local ROOTS = { default = true, precombat = true }
local DECLARES = "windows" -- its entries declare rotation windows; no entry runs it

local function has(list, name)
    for _, v in ipairs(list or {}) do
        if v == name then
            return true
        end
    end
    return false
end

function E.PriorityModel.New(input)
    E.CheckInput(input, OWN, USES)
    local self = setmetatable({
        input = input,
        Apl = input.contract,
        nextId = 1,
        given = {}, -- [a window the saved priority makes] = true: the caller's lookup has it beside the class's own (Read)
        source = input.source,
        dropped = {}, -- the names of the lists that came in empty
        lost = {}, -- the notes on comments that SetText, a deletion or another description took away
        old = {}, -- [an error that was there at open] = true (Read)
        spots = {}, -- [a new list] = { list, after }: where its first entry came from (AddCall)
    }, meta)
    self:Load(input.lists, input.order, input.select, input.comments, true)
    self.opened = self.text
    self.changed = false
    return self
end

-- The lists -------------------------------------------------------------------------------------------------------------------

function Model:Row(entry, from)
    self.nextId = self.nextId + 1
    return { id = self.nextId - 1, entry = E.Copy(entry), from = from }
end

local function byRoot(a, b)
    if (a == "default") ~= (b == "default") then
        return a == "default"
    end
    return a < b
end

-- takes the caller's lists in place of what it holds; `saved`: they are the ones that stand in the saved priority
function Model:Load(lists, order, select, comments, saved)
    local names, seen, more = {}, {}, {}
    comments = comments or { lists = {} }
    self.above, self.foot = {}, comments.foot
    for _, name in ipairs(order or {}) do
        if lists[name] and not seen[name] then
            names[#names + 1], seen[name] = name, true
        end
    end
    for name in pairs(lists) do
        if not seen[name] then
            more[#more + 1] = name
        end
    end
    sort(more, byRoot)
    for _, name in ipairs(more) do
        names[#names + 1] = name
    end
    self.lists, self.order = {}, {}
    for _, name in ipairs(names) do
        if lists[name][1] then
            local rows = {}
            for i, entry in ipairs(lists[name]) do
                rows[i] = self:Row(entry, saved and { list = name, index = i, action = entry.action } or nil)
                rows[i].at = { list = name, index = i }
                rows[i].above = comments.lists[name] and comments.lists[name][i]
                if rows[i].above then
                    self.above[#self.above + 1] = { row = rows[i], what = rows[i].above, list = name, index = i }
                end
                local kind, made = self.Apl.Declares(entry)
                if saved and kind == "window" then
                    self.given[made] = true
                end
            end
            self.lists[name], self.order[#self.order + 1] = rows, name
        elseif not (ROOTS[name] or has(self.dropped, name)) then
            self.dropped[#self.dropped + 1] = name
        end
    end
    self:Settle()
    local there = select and self.lists[select.list]
    self.list = there and select.list or self.order[1]
    local row = there and there[select.index] or self.lists[self.list][1]
    self.selected = row.id
    self:Read(saved)
end

-- the rules of an empty list, on the working copy: 1a a Wait for a root, else the list is gone
function Model:Settle()
    for _, name in ipairs(ROOT) do
        if not self.lists[name] then
            self.lists[name] = {}
            self.order[#self.order + 1] = name
        end
        if not self.lists[name][1] then
            self.lists[name][1] = self:Row({ action = "wait", enabled = false }) -- what the importer writes there
        end
    end
    for i = #self.order, 1, -1 do
        local name = self.order[i]
        if not self.lists[name][1] then
            self.lists[name] = nil
            remove(self.order, i)
        end
    end
end

-- a row, its list, its place in it
function Model:Find(id)
    for _, name in ipairs(self.order) do
        for i, row in ipairs(self.lists[name]) do
            if row.id == id then
                return row, name, i
            end
        end
    end
end

-- the list an entry runs, or nil
function Model:Runs(entry)
    return self.Apl.KEYS.list_name.types[self.Apl.TypeOf(entry)] and entry.list_name or nil
end

function Model:Placeholder(name, row)
    local entry = row.entry
    return ROOTS[name] and #self.lists[name] == 1 and entry.enabled == false and self:Look(row).line == "wait,enabled=0"
        or false
end

-- What a row says of itself, kept until it or the names change: { line, stored, lost, issues }. A Target Condition's is not
-- kept: what a variable elsewhere is set to decides whether its entry may swap.
function Model:Look(row)
    if not row.look or row.look.names ~= self.names or row.entry.target_if then
        local stored, lost = E.Stored(self.Apl, row.entry)
        row.look = {
            names = self.names,
            stored = stored,
            lost = lost,
            line = self.Apl.LineText(stored),
            issues = self.names and E.EntryModel.Issues(self.Apl, self.names, row.entry),
        }
    end
    return row.look
end

-- the comments that are not over their entry any more, told
function Model:Miss()
    local still = {}
    for _, c in ipairs(self.above) do
        if self:Find(c.row.id) and c.row.above == c.what then
            still[#still + 1] = c
        elseif c.what.says or not self.input.write then -- `write` keeps the lines that say nothing of the entry
            self.lost[#self.lost + 1] = { code = "comment", list = c.list, index = c.index, gone = true }
        end
    end
    self.above = still
end

-- the entry's line without what stands over it
local function bare(stored, entry, says)
    local out = E.Copy(stored)
    for key, v in pairs(says) do
        if entry[key] == v then
            out[key] = nil
        end
    end
    return out
end

-- the state after an edit; `opening`: its errors are the ones that were there
function Model:Read(opening)
    -- the priority's own lists, variables and windows, in place of the caller's: another lookup only when they are others.
    -- A switched-off entry sets up no window: Import says so.
    local words, seen, list, own_ = "", {}, {}, { variable = {}, window = {} }
    for _, name in ipairs(self.order) do
        words = words .. name .. "\n"
        list[#list + 1] = { key = name, hidden = name == DECLARES }
        for _, row in ipairs(self.lists[name]) do
            local kind, made = self.Apl.Declares(row.entry)
            local word = kind and kind .. " " .. made
            if kind and not seen[word] and not (kind == "window" and row.entry.enabled == false) then
                seen[word], own_[kind][#own_[kind] + 1] = true, { key = made }
                words = words .. "." .. word
            end
        end
    end
    if words ~= self.words then
        self.words = words
        own_.list = list
        self.names = E.Overlay(self.input.names, own_, { window = self.given })
        local swap = self.input.names.swap
        self.names.swap = swap
            and function(entry)
                local now = {}
                for name, rows in pairs(self.lists) do
                    now[name] = {}
                    for i, row in ipairs(rows) do
                        now[name][i] = row.entry
                    end
                end
                return swap(entry, now)
            end
    end

    local lists, issues, called, above, whole, from = {}, {}, {}, {}, {}, {}
    self:Miss()
    self.notes = {}
    for _, name in ipairs(self.dropped) do
        if not self.lists[name] then
            self.notes[#self.notes + 1] = { code = "empty_list", list = name }
        end
    end
    for _, note in ipairs(self.lost) do
        self.notes[#self.notes + 1] = note
    end
    for _, name in ipairs(self.order) do
        lists[name], whole[name], from[name] = {}, {}, {}
        for index, row in ipairs(self.lists[name]) do
            local look, runs = self:Look(row), self:Runs(row.entry)
            local over = row.above
            local e = over and over.says and bare(look.stored, row.entry, over.says) or look.stored
            lists[name][index], above[e] = e, over and over.text
            whole[name][index], from[name][index] = look.stored, row.at
            if runs and runs ~= name and row.entry.enabled ~= false then
                called[runs] = true
            end
            for _, i in ipairs(look.issues) do
                local own = {}
                for k, v in pairs(i) do
                    own[k] = v
                end
                own.id = nil -- a part of the condition: here an issue is an entry's
                if i.key == "action" and (i.code == "unknown_name" or i.code == "missing_value") then
                    -- the player's own word stays, and Import writes it so
                    own.severity, own.code = "warning", i.code == "unknown_name" and "skipped" or "no_action"
                elseif i.code == "window_if" then -- Accept writes a text here: Import is what stops it
                    own.code, own.args = "not_taken", { names = self.Apl.Docs.KEY.criteria.label }
                elseif i.code == "unknown_name" and i.key == "window_name" and row.entry.enabled ~= false then
                    own.code = "no_window"
                end
                if own.severity == "error" then
                    -- by its option, code and value, not its entry: that one moves, and has another id after SetText
                    local value = row.entry[i.key]
                    local old = i.key .. " " .. i.code .. " " .. self.Apl.Packed(value == nil and "" or tostring(value))
                    self.old[old] = self.old[old] or opening
                    own.severity = self.old[old] and "warning" or "error"
                end
                own.list, own.index = name, index
                issues[#issues + 1] = own
            end
            for _, key in ipairs(look.lost) do
                self.notes[#self.notes + 1] = { code = "comment", list = name, index = index, key = key }
            end
            for _, key in ipairs(row.gone or {}) do
                self.notes[#self.notes + 1] = { code = "comment", list = name, index = index, key = key, gone = true }
            end
        end
    end
    self.unused = {}
    for _, name in ipairs(self.order) do
        if not (ROOTS[name] or name == DECLARES or called[name]) then
            self.unused[name] = true
            issues[#issues + 1] = {
                severity = "warning",
                code = "unused_list",
                args = { name = name },
                list = name,
                into = (self:Spot(name)),
            }
        end
    end
    self.text = self.source and self.input.write and self.input.write(self.source, whole, from)
        or self.Apl.Unparse(lists, self.order, above) .. (self.foot and self.foot .. "\n" or "")
    self.changed = self.text ~= self.opened
    E.Judge(self, self.faults or issues, self.Apl.Docs)
    self.accept = self.accept and not self.typed
end

-- What the view draws -----------------------------------------------------------------------------------------------------------

local function marked(row, i)
    row.issues[#row.issues + 1] = i
    row.marker = row.marker == "error" and row.marker or i.severity
end

--- The action lists, in their order: the tabs.
function Model:Lists()
    local out, by = {}, {}
    for i, name in ipairs(self.order) do
        out[i] = {
            key = name,
            count = #self.lists[name],
            unused = self.unused[name] or false,
            fixed = name == DECLARES,
            root = ROOTS[name] or false,
            issues = {},
        }
        by[name] = out[i]
    end
    for _, i in ipairs(self.issues) do
        if by[i.list] then
            marked(by[i.list], i)
        end
    end
    return out
end

--- The entries of the shown list, top to bottom.
function Model:Rows()
    local out, rows = {}, self.lists[self.list]
    for index, row in ipairs(rows) do
        local placeholder = self:Placeholder(self.list, row)
        out[index] = {
            id = row.id,
            index = index,
            text = self:Look(row).line,
            type = self.Apl.TypeOf(row.entry),
            entry = row.entry,
            enabled = row.entry.enabled ~= false,
            placeholder = placeholder,
            calls = self:Runs(row.entry),
            up = index > 1,
            down = index < #rows,
            delete = not placeholder,
            issues = {},
        }
    end
    for _, i in ipairs(self.issues) do
        if i.list == self.list and out[i.index] then
            marked(out[i.index], i)
        end
    end
    return out
end

--- Shows the action list `name`, its first entry picked.
function Model:ShowList(name)
    if not self.lists[name] or name == self.list then
        return false
    end
    self.list, self.selected = name, self.lists[name][1].id
    return true
end

--- Picks an entry; its list is shown.
function Model:Select(id)
    local row, name = self:Find(id)
    if not row then
        return false
    end
    self.list, self.selected = name, id
    return true
end

-- One entry -------------------------------------------------------------------------------------------------------------------

--- An input for Edit Entry on the entry `id` (nil: a new one), but for the title, the parent and the callbacks. Its onAccept hands
--- the result to Replace( id, result ), or to Add( result ) for a new one: one that was cancelled never was in the list (1d).
function Model:EntryInput(id)
    local row = self:Find(id)
    local from, evaluate = row and row.from, self.input.evaluate
    local out = E.Inner(self.input, { names = self.names, entry = row and E.Copy(row.entry) or { enabled = true } })
    out.evaluate = from
            and evaluate
            and from.action == row.entry.action -- else they are the values of the saved one's ability
            and function(texts, key)
                return evaluate(texts, key, from.list, from.index)
            end
        or nil
    return out
end

--- Edit Conditions' model of the picked entry's conditions, to read: Summary, Total, Evaluate; another one after an edit of it.
--- Nil without a picked entry.
function Model:Conditions()
    local row = self:Find(self.selected)
    if not row then
        return nil
    elseif
        not self.shown
        or self.shown.row ~= row
        or self.shown.entry ~= row.entry
        or self.shown.names ~= self.names
    then
        local input = self:EntryInput(row.id)
        input.entry = nil
        self.shown = { row = row, entry = row.entry, names = self.names, model = E.Conditions(input, row.entry) }
    end
    return self.shown.model
end

-- the comments an edit in Edit Entry lost
local function gone(result, was)
    local out = {}
    for _, key in ipairs(was or {}) do
        out[#out + 1] = key
    end
    for _, note in ipairs(result.notes) do
        if note.gone then
            out[#out + 1] = note.key
        end
    end
    return out
end

--- What Edit Entry accepted for the entry `id`.
function Model:Replace(id, result)
    local row = self:Find(id)
    local changed = false
    for _ in pairs(row and result.changed or {}) do
        changed = true
    end
    if changed then
        row.entry, row.look, row.gone = E.Copy(result.entry), nil, gone(result, row.gone)
        for key in pairs(row.above and row.above.says or {}) do
            if result.changed[key] then
                row.above = row.above.rest and { text = row.above.rest } or nil
                break
            end
        end
        self:Read()
    end
    return changed
end

--- What Edit Entry accepted for a new entry: below the picked one of the shown list, and picked.
function Model:Add(result)
    if self.list == DECLARES then
        return false
    end
    local _, _, at = self:Find(self.selected)
    local rows = self.lists[self.list]
    local row = self:Row(result.entry)
    insert(rows, (at or #rows) + 1, row)
    self.selected = row.id
    self:Read()
    return true
end

--- A second one right below it, picked. False and an issue for an entry that sets up a window: Import takes one of a name.
function Model:Duplicate(id)
    local row, name, at = self:Find(id)
    if not row or name == DECLARES or self:Placeholder(name, row) then
        return false
    end
    local kind, made = self.Apl.Declares(row.entry)
    if kind == "window" then
        return false, { severity = "error", code = "window_twice", args = { name = made } }
    end
    local new = self:Row(row.entry, row.from)
    insert(self.lists[name], at + 1, new)
    self.list, self.selected = name, new.id
    self:Read()
    return true
end

function Model:SetEnabled(id, enabled)
    local row = self:Find(id)
    if not row or (row.entry.enabled ~= false) == enabled then
        return false
    end
    row.entry.enabled, row.look = enabled, nil
    self:Read()
    return true
end

--- "up" or "down" in its list.
function Model:Move(id, where)
    local row, name, at = self:Find(id)
    local to = row and at + (where == "up" and -1 or 1)
    if not row or not self.lists[name][to] then
        return false
    end
    remove(self.lists[name], at)
    insert(self.lists[name], to, row)
    self:Read()
    return true
end

--- Puts an entry "before" or "after" the entry `key` of the same list (a drag's place).
function Model:Place(id, where, key)
    local row, name, from = self:Find(id)
    local _, there, to = self:Find(key)
    if not row or there ~= name or id == key then
        return false
    end
    to = to + (where == "after" and 1 or 0) - (from < to and 1 or 0)
    if to == from then
        return false
    end
    remove(self.lists[name], from)
    insert(self.lists[name], to, row)
    self:Read()
    return true
end

-- Which list an entry is in -------------------------------------------------------------------------------------------------------

--- The lists the entry `id` can move to, in order; a new one is always possible beside them ( MoveToNew ) when there is a table.
function Model:Targets(id)
    local row, name = self:Find(id)
    if not row or name == DECLARES or self:Placeholder(name, row) then
        return nil
    end
    local out = {}
    for _, other in ipairs(self.order) do
        if other ~= name and other ~= DECLARES then
            out[#out + 1] = other
        end
    end
    return out
end

-- each entry that runs a list in `names`, by list and place: fn( row, list, index )
function Model:EachCall(names, fn)
    for _, name in ipairs(self.order) do
        for i, row in ipairs(self.lists[name]) do
            if names[self:Runs(row.entry)] then
                fn(row, name, i)
            end
        end
    end
end

-- the question of 1b for the list `name`, now empty; `to`: where its last entry went
function Model:Question(name, to)
    local ask = { list = name, calls = {}, instead = {}, gone = {} }
    self:EachCall({ [name] = true }, function(row, list, index)
        ask.calls[#ask.calls + 1] = { list = list, index = index, id = row.id }
    end)
    -- a list that reaches this one would run itself through the call: its callers, and theirs
    local above, gone_, again = { [name] = true }, { [name] = true }, true
    while again do
        again = false
        self:EachCall(above, function(_, list)
            again, above[list] = again or not above[list], true
        end)
        for _, list in ipairs(self.order) do
            local left = ROOTS[list] or list == DECLARES or gone_[list]
            for _, row in ipairs(self.lists[list]) do
                left = left or not gone_[self:Runs(row.entry)]
            end
            if not left then
                again, gone_[list], ask.gone[#ask.gone + 1] = true, true, list
            end
        end
    end
    for _, list in ipairs(self.order) do
        if not above[list] and list ~= DECLARES then
            insert(ask.instead, list == to and 1 or #ask.instead + 1, list)
        end
    end
    return ask, gone_
end

-- Takes the entry `id` out of its list, into the list `to` (nil: away); `answer`: the question's (above). `whole`: the list `whole`
-- goes, with all its entries, in place of one.
function Model:Leave(id, to, answer, whole)
    local row, name, at = nil, whole, 1
    if not whole then
        row, name, at = self:Find(id)
    end
    local before, order = {}, {}
    for i, list in ipairs(self.order) do
        before[list], order[i] = {}, list
        for k, r in ipairs(self.lists[list]) do
            before[list][k] = r
        end
    end
    if whole then
        self.lists[name] = {}
    else
        remove(self.lists[name], at)
    end
    if to then
        if not self.lists[to] then
            self.lists[to] = {}
            insert(self.order, to)
        end
        insert(self.lists[to], row)
    end
    if not self.lists[name][1] and not ROOTS[name] and (whole or name ~= DECLARES) then
        local ask, gone_ = self:Question(name, to)
        ask.count = #before[name]
        if whole and not answer then
            self.lists, self.order = before, order
            return false, ask
        elseif ask.calls[1] and answer == "delete" then
            for _, list in ipairs(self.order) do
                for i = #self.lists[list], 1, -1 do
                    if gone_[self:Runs(self.lists[list][i].entry)] then
                        remove(self.lists[list], i)
                    end
                end
            end
        elseif ask.calls[1] and has(ask.instead, answer) then
            self:EachCall({ [name] = true }, function(r)
                r.entry.list_name, r.look = answer, nil
            end)
        elseif ask.calls[1] then
            self.lists, self.order = before, order
            return false, ask
        end
    end
    self:Settle()
    if to then
        self.list, self.selected = to, id
    elseif self.lists[name] then
        local rows = self.lists[name]
        self.selected = (rows[at] or rows[#rows]).id
    else
        self.list = self.order[1]
        self.selected = self.lists[self.list][1].id
    end
    if not self:Find(self.selected) then -- it was a call, and went with the others
        self.list = self.order[1]
        self.selected = self.lists[self.list][1].id
    end
    self:Read()
    return true
end

--- Deletes an entry; the one that takes its place is picked.
function Model:Delete(id, answer)
    local row, name = self:Find(id)
    if not row or self:Placeholder(name, row) then
        return false
    end
    self.list = name
    return self:Leave(id, nil, answer)
end

--- Deletes the action list `name` with its entries. Never the two the engine starts from; else false and the question at first.
function Model:DeleteList(name, answer)
    if not self.lists[name] or ROOTS[name] then
        return false
    end
    return self:Leave(nil, nil, answer, name)
end

--- Moves an entry to the end of the action list `to`, one of Targets, and shows it there.
function Model:MoveTo(id, to, answer)
    if not has(self:Targets(id), to) then
        return false
    end
    return self:Leave(id, to, answer)
end

--- Why `name` cannot name a new action list (1c): "short" | "characters" | "taken"; nil: it can.
function Model:NameFault(name)
    return self.Apl.NameFault(name) or (self.lists[name] or ROOTS[name] or name == DECLARES) and "taken" or nil
end

--- Moves an entry into a new action list. Nothing runs that one yet: an "unused_list" issue says so, and AddCall mends it.
function Model:MoveToNew(id, name, answer)
    if not self:Targets(id) or self:NameFault(name) then
        return false
    end
    local _, list, at = self:Find(id)
    local above = self.lists[list][at - 1]
    self.spots[name] = { list = list, after = above and above.id }
    return self:Leave(id, name, answer)
end

-- where the call of the list `name` goes: below where its first entry stood, else at the end of `default`
function Model:Spot(name)
    local spot = self.spots[name]
    local rows = spot and self.lists[spot.list]
    if not rows then
        return "default", #self.lists.default + 1
    elseif not spot.after then
        return spot.list, 1
    end
    for i, row in ipairs(rows) do
        if row.id == spot.after then
            return spot.list, i + 1
        end
    end
    return spot.list, #rows + 1
end

--- Adds an entry that runs the action list `name`, where its first entry came from, and picks it.
function Model:AddCall(name)
    if not self.unused[name] then
        return false
    end
    local list, at = self:Spot(name)
    local row = self:Row({ action = "call_action_list", list_name = name, enabled = true })
    insert(self.lists[list], at, row)
    self.list, self.selected = list, row.id
    self:Read()
    return true
end

-- The whole text ----------------------------------------------------------------------------------------------------------------

--- The whole priority as typed or pasted, read by the caller's parseText; its issues are the second return, for the view to show
--- once: the model's own are of the lists that were read. False when there are none.
function Model:SetText(text)
    if not self.input.parseText or text == (self.typed or self.text) then
        return false
    end
    local lists, order, issues, comments
    if text ~= self.text then
        lists, order, issues, comments = self.input.parseText(text)
    end
    if not lists then
        self.typed, self.faults = text ~= self.text and text or nil, issues
        self:Read()
        return self.typed == nil, issues
    end
    self.typed, self.faults, self.source = nil, nil, text
    self.lost = {}
    for _, note in ipairs(self.notes) do
        if note.code == "comment" then
            note = E.Copy(note)
            note.gone, self.lost[#self.lost + 1] = true, note
        end
    end
    self:Load(lists, order, { list = self.list }, comments)
    return true, issues
end

--- What Accept hands back: { text, issues, changed, notes }.
function Model:Result()
    return { text = self.text, issues = self.issues, changed = self.changed, notes = self.notes }
end
