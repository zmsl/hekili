local _, ns = ...
-- UI/Kit/AplEditor/EntryModel.lua (L2409 lane E2M, APL editor code design 2.6, 3.2, 3.6): what Edit Entry holds while it is
-- open, without a frame: one entry, its fields, its issues, whether Accept may be pressed, and the edits. Which types and
-- fields there are, what a value is stored as, the line's text, the issues and the words are all the contract's.
--
-- New( input ): Common.lua's input with entry (text form: a single `|`; copied, {}: a new one) and allow = { types, modifiers }, sets
-- of the keys to offer (nil: every one). `evaluate` gets the option it is asked about behind the texts (nil: the conditions).
-- To read, never to write:
--   type       the entry's type (Types); readOnly: a type no editor changes ("other"): it has only Enabled and its conditions
--   text       the entry as its line, as the contract writes it
--   notes      { { code = "comment", key }, ... }: what of the player's the text or an edit leaves out, never an error: `text`
--              holds no comment; `entry` keeps it until that option is edited without it (then the note has gone = true)
--   issues, errors, warnings, accept, reason   as in ConditionModel.lua; an issue's `key` is its option, from / to are places in
--              TextOf( key )
--   changed    the entry is not the one it was opened with
-- A field (Fields, Modifiers), a new list on each call: { key, text (its label), tip, hint (what an empty box says, or nil), control, issues, marker = "error" | "warning" |
--   nil, set (the entry has it), value: a toggle true / false, a slider's number, else the text ("": none) } and
--   a toggle that holds a condition instead   raw, its text: switched off and on it is there again, Remove forgets it
--   a choice   choices = { { key, text, tip }, ... }
--   a select   pick (the lookup's kind), item (what the lookup has for the value; nil: not known)
--   an expr    restrict (Edit Conditions' own; nil: a yes/no condition)
--   a cond     closed: the issue of a text Edit Conditions cannot read and need not (a Target Condition's `min:`): do not Open it
--   a modifier with children   children: their fields while it is on, else nil
-- An edit returns true when it changed something. Read-only (combat) is the dialog's: the model does not refuse edits then.

local pairs, ipairs, type, tostring = pairs, ipairs, type, tostring
local sort = table.sort

local E = ns.AplEditor
local Model = {}
local meta = { __index = Model }
E.EntryModel = {}

local OWN = { entry = "table", allow = "table?" } -- l10n: verbatim
local USES = { KEYS = "table", TYPES = "table", NAMES = "table" } -- l10n: verbatim
for _, name in ipairs({
    "TypeOf",
    "FieldsFor",
    "RestrictFor",
    "Normalize",
    "LineText",
    "ToStored",
    "ConditionOf",
    "CaptionLong",
    "ToBox",
    "FromBox",
    "Uncomment",
    "Declares",
    "NameFault",
    "TargetIssues",
}) do
    USES[name] = "function"
end
E.EntryModel.USES = USES

-- the total line's name for the conditions that decide what is shown; the others have the general one
local RESULTS = { criteria = "action_result", label_if = "label_result", icon_if = "icon_result" }

-- what a toggle holds when it is off, as the options, the importer and a typed line store it
local OFF = { [false] = true, [0] = true, ["0"] = true, ["false"] = true, [""] = true }
local ON = { [true] = true, [1] = true, ["1"] = true, ["true"] = true }

function E.EntryModel.New(input)
    E.CheckInput(input, OWN, USES)
    local self = setmetatable({
        input = input,
        Apl = input.contract,
        Docs = input.contract.Docs,
        names = input.names,
        allow = input.allow or {},
        entry = E.Copy(input.entry),
        listed = {}, -- [key] = true: a modifier picked or switched here: its row stays, also while it has no value
        parked = {}, -- [key] = the value a change of type, or of its parent, took away: it comes back with it
        left = {}, -- [type] = { [key] = value }: options of other types an entry of this one came with (an import leaves them)
        raw = {}, -- [a toggle] = the condition it held when it was switched off
    }, meta)
    self:Read()
    return self
end

-- the state after an edit
function Model:Read()
    local Apl, entry = self.Apl, self.entry
    self.type = Apl.TypeOf(entry)
    self.readOnly, self.place = false, {}
    self.name = "action" -- the option that says what the entry is about
    for _, t in ipairs(Apl.TYPES) do
        if t.key == self.type then
            self.readOnly, self.name = t.readOnly or false, t.name or t.key == "use" and "action" or nil
            for i, key in ipairs(t.order or {}) do
                self.place[key] = i
            end
        end
    end
    self.keys, self.has = Apl.FieldsFor(self.type), {}
    for _, key in ipairs(self.keys) do
        self.has[key] = true
    end
    local stored, lost = E.Stored(Apl, entry)
    self.text, self.notes = Apl.LineText(stored), {}
    for _, key in ipairs(lost) do
        self.notes[#self.notes + 1] = { code = "comment", key = key }
    end
    self.changes = {}
    for key, v in pairs(entry) do
        if key ~= "steps" and v ~= self.input.entry[key] then
            self.changes[key] = true
        end
    end
    for key in pairs(self.input.entry) do
        if entry[key] == nil then
            self.changes[key] = true
        end
    end
    local _, had = E.Stored(Apl, self.input.entry)
    for _, key in ipairs(had) do
        local v = entry[key]
        if v ~= nil and v ~= self.input.entry[key] and Apl.Uncomment(tostring(v)) == tostring(v) then
            self.notes[#self.notes + 1] = { code = "comment", key = key, gone = true }
        end
    end
    self.changed = false
    for _ in pairs(self.changes) do
        self.changed = true
    end
    local issues, caption = E.EntryModel.Issues(Apl, self.names, entry), self:TextOf("caption")
    -- only one typed here: Import takes a longer one, and nothing else of such an entry may be closed for it
    if entry.caption ~= self.input.entry.caption and Apl.CaptionLong(caption) then
        issues[#issues + 1] = { severity = "error", code = "caption_long", key = "caption" }
    end
    E.Judge(self, issues, self.Docs)
end

-- Issues ----------------------------------------------------------------------------------------------------------------------

local function missing(entry, key)
    return entry[key] == nil or entry[key] == ""
end

--- The issues of an entry (text form), by its fields in the contract's order: a name it must have, a name nobody knows, and
--- each condition's and expression's own. None for an option without a field: nobody could mend it here, but one warning, by
--- the first of them, for a type that takes no others (`only`). Of a type no editor changes its conditions' own, and warnings for what
--- Import switches the entry off for: a window it uses and nobody makes, conditions on a window. Edit Priority asks for each entry.
function E.EntryModel.Issues(contract, names, entry)
    local out, typeKey, only = {}, contract.TypeOf(entry), nil
    local function add(severity, code, key, args)
        out[#out + 1] = { severity = severity, code = code, key = key, args = args }
    end
    for _, t in ipairs(contract.TYPES) do
        local key = t.name or t.key == "use" and "action"
        only = only or t.key == typeKey and t.only
        if t.key == typeKey and not t.readOnly and key and missing(entry, key) then
            add("error", "missing_value", key, { name = contract.Docs.KEY[key].label })
        end
        if t.key == typeKey and t.readOnly then
            key = contract.NAMES[entry.action]
            local pick = key and contract.KEYS[key].pick
            if
                pick
                and not missing(entry, key)
                and not contract.Declares(entry)
                and not names.get(pick, entry[key])
            then
                add("warning", "unknown_name", key, { name = tostring(entry[key]) })
            end
            if entry.action == "window" and not missing(entry, "criteria") then -- the engine takes no if= on one (CheckWindows)
                add("warning", "not_taken", "criteria", { names = contract.Docs.KEY.criteria.label })
            end
        end
    end
    local takes, clean = { action = true }, true
    for _, key in ipairs(contract.FieldsFor(typeKey)) do
        takes[key] = true
        local row, v = contract.KEYS[key], entry[key]
        if
            missing(entry, key) -- nothing to look at
            or key == "target_if" and select(2, contract.Condition.TargetText(contract.Uncomment(v))) == "compare" -- min:, max:, a number: never read
        then -- luacheck: ignore 542
        elseif row.control == "cond" or row.control == "expr" then
            -- a comment is right in a condition, and the check has no word for it; the issue's places are in the text with it
            local text = contract.Uncomment(tostring(v), true)
            if key == "target_if" then
                text = contract.Condition.WithoutFirst(text, true)
            end
            for _, i in ipairs((contract.Condition.Check(text, contract.RestrictFor(key, entry), names))) do
                i.key = key
                out[#out + 1] = i
                clean = clean and i.severity ~= "error" and i.code ~= "unknown_name"
            end
        elseif row.pick and not names.get(row.pick, v) then
            add("warning", row.pick == "list" and "unknown_list" or "unknown_name", key, { name = tostring(v) })
        elseif row.control == "icon" and names.icon and not names.icon(tostring(v)) then
            add("warning", "no_icon", key)
        elseif key == "var_name" then
            if contract.NameFault(tostring(v), "variable") then
                add("error", "unknown_text", key, { text = tostring(v) })
            end
        end
    end
    if takes.target_if then
        for _, i in ipairs(contract.TargetIssues(entry, names.swap)) do
            -- one word is enough: a name nobody knows cannot be checked for another enemy either
            if clean or i.code == "target_unread" then
                out[#out + 1] = i
            end
        end
    end
    local others, labels = {}, nil
    for key in pairs(only and entry or {}) do
        if type(key) == "string" and not takes[key] then
            others[#others + 1] = key
        end
    end
    sort(others)
    for _, key in ipairs(others) do
        local doc = contract.Docs.KEY[key]
        labels = (labels and labels .. ", " or "") .. (doc and doc.label or key)
    end
    if labels then
        add("warning", "not_taken", others[1], { names = labels })
    end
    return out
end

-- The type --------------------------------------------------------------------------------------------------------------------

--- The entry types to offer, in the contract's order: { { key, text, info }, ... }; the entry's own always, alone when read-only.
function Model:Types()
    local out = {}
    for _, t in ipairs(self.Apl.TYPES) do
        if
            t.key == self.type
            or not self.readOnly and not t.readOnly and (not self.allow.types or self.allow.types[t.key])
        then
            local words = self.Docs.TYPE[t.key]
            out[#out + 1] = { key = t.key, text = words.label, info = words.info }
        end
    end
    return out
end

local function applies(row, typeKey)
    return row.types == "all" or row.types[typeKey] or false
end

--- Another entry type. What both take stays (the conditions, a caption, an option no contract row knows); the rest goes, and
--- comes back when the player goes back to a type that takes it, or to the type that had it without taking it.
function Model:SetType(typeKey)
    if typeKey == self.type or self.readOnly then
        return false
    end
    local known
    for _, t in ipairs(self:Types()) do
        known = known or t.key == typeKey
    end
    if not known then
        return false
    end
    local entry, parked = self.entry, self.parked
    if self.type == "use" then
        parked.action = entry.action
    end
    entry.action = typeKey ~= "use" and typeKey or parked.action
    local left, back = {}, self.left[typeKey] or {}
    self.left[self.type] = left
    for key, row in pairs(self.Apl.KEYS) do
        local had, takes = applies(row, self.type), applies(row, typeKey)
        if key ~= "action" and not (had and takes) then
            local aside = had and parked or left
            aside[key], entry[key] = entry[key], nil
            if takes then
                entry[key], parked[key] = parked[key], nil
            else
                entry[key], self.listed[key] = back[key], nil
            end
        end
    end
    self:Read()
    return true
end

-- The fields ------------------------------------------------------------------------------------------------------------------

-- the modifiers that stand in `key`'s row, by their labels
function Model:Children(key)
    local out = {}
    for _, k in ipairs(self.keys) do
        if self.Apl.KEYS[k].parent == key then
            out[#out + 1] = k
        end
    end
    sort(out, function(a, b)
        return self.Docs.KEY[a].label < self.Docs.KEY[b].label
    end)
    return out
end

function Model:HasChild(key)
    for _, child in ipairs(self:Children(key)) do
        if self.entry[child] ~= nil then
            return true
        end
    end
    return false
end

-- Whether a modifier is on: a toggle that is, else one with a value. One the engine never reads (no `compile`: Check Movement)
-- is on when its child has a value: the engine tests that alone, and so does the text.
function Model:On(key)
    local v = self.entry[key]
    return v ~= nil and not OFF[v] or not self.Apl.KEYS[key].compile and self:HasChild(key)
end

--- What a text field shows of `key`: "" without a value.
function Model:TextOf(key)
    local v = self.entry[key]
    return v == nil and "" or tostring(v)
end

function Model:Field(key)
    local row, words, v = self.Apl.KEYS[key], self.Docs.KEY[key], self.entry[key]
    local f = {
        key = key,
        text = words.label,
        tip = words.tip,
        hint = words.hint,
        control = row.control,
        set = v ~= nil,
        value = self:TextOf(key),
        issues = {},
    }
    if row.control == "input" then
        f.value = self.Apl.ToBox(key, f.value)
    elseif row.control == "toggle" then
        f.value = self:On(key)
        if key == "enabled" then
            f.value = v ~= false -- an entry that does not say is on
        elseif v ~= nil and not OFF[v] and not ON[v] then
            f.raw = tostring(v)
        end
    elseif row.control == "slider" then
        f.value = v or 0
    elseif row.control == "choice" then
        f.choices = {}
        for _, choice in ipairs(row.choices) do
            local w = words.choices[choice]
            f.choices[#f.choices + 1] = { key = choice, text = w.label, tip = w.tip }
        end
        f.value = v
        if v == nil and row.section == "action" then
            f.value = row.choices[1] -- an operation left out is the first one
        end
    elseif row.control == "select" then
        f.pick, f.item = row.pick, v ~= nil and self.names.get(row.pick, v) or nil
    elseif row.control == "expr" then
        f.restrict = self.Apl.RestrictFor(key, self.entry)
    end
    for _, i in ipairs(self.issues) do
        if i.key == key and i.code == "no_compare" and not self.Apl.Condition.Parse(self.Apl.Uncomment(f.value)) then
            f.closed = i
        end
    end
    local shown = { [key] = true }
    if row.section == "modifiers" then
        local on = self:On(key)
        for _, child in ipairs(self:Children(key)) do
            f.children = f.children or on and {} or nil
            if on then
                f.children[#f.children + 1] = self:Field(child)
            else
                shown[child] = true -- its frame is closed: its parent says so
            end
        end
    end
    for _, i in ipairs(self.issues) do
        if shown[i.key] then
            f.issues[#f.issues + 1] = i
            f.marker = f.marker == "error" and f.marker or i.severity
        end
    end
    return f
end

--- The fields of a section of the form ("action", "conditions", "display"), in the contract's order for the type; without one what
--- the entry is about first, then by label.
function Model:Fields(section)
    local out = {}
    for _, key in ipairs(self.keys) do
        if self.Apl.KEYS[key].section == section then
            out[#out + 1] = self:Field(key)
        end
    end
    local place = self.place
    sort(out, function(a, b)
        if place[a.key] and place[b.key] then
            return place[a.key] < place[b.key]
        elseif (a.key == self.name) ~= (b.key == self.name) then
            return a.key == self.name
        end
        return a.text < b.text
    end)
    return out
end

-- the fields `accept( key )` takes as K.GroupRows' groups, one per category
function Model:Grouped(accept)
    local out, at = {}, {}
    for _, key in ipairs(self.keys) do
        if self.Apl.KEYS[key].section == "modifiers" and accept(key) then
            local label = self.Docs.KEY[key].category
            if not at[label] then
                at[label] = { label = label, items = {} }
                out[#out + 1] = at[label]
            end
            local items = at[label].items
            items[#items + 1] = self:Field(key)
        end
    end
    return out
end

--- The modifiers the entry has, and those picked here, under their categories: groups for K.GroupRows (groupSort and itemSort
--- "label"). A child is in its parent's `children`, not here.
function Model:Modifiers()
    return self:Grouped(function(key)
        if self.Apl.KEYS[key].parent then
            return false
        end
        return self.listed[key] or self.entry[key] ~= nil or self:HasChild(key) -- a child alone: its parent stands there, off
    end)
end

--- The modifiers to add, grouped the same way: not the ones in Modifiers; a child only while its parent is on and it has no value;
--- one that needs a kind of ability only for such an ability.
function Model:Addable()
    return self:Grouped(function(key)
        local row = self.Apl.KEYS[key]
        if self.allow.modifiers and not self.allow.modifiers[key] or self.entry[key] ~= nil then
            return false
        elseif row.when then
            local ability = self.names.get("ability", self.entry.action)
            if not (ability and ability.flags and ability.flags[row.when]) then
                return false
            end
        end
        if row.parent then
            return self:On(row.parent)
        end
        return not self.listed[key] and not self:HasChild(key)
    end)
end

-- The edits -------------------------------------------------------------------------------------------------------------------

-- the stored value of `value` in the option `key`; nil: none
function Model:Normal(key, value)
    if type(value) == "string" then
        value = value:trim()
        if value == "" then
            return nil
        end
    end
    if value == false and key ~= "enabled" then
        return self.Apl.KEYS[key].off -- as the options store it
    end
    local one = { [key] = value }
    self.Apl.Normalize(one)
    return one[key]
end

-- puts `v` in; true when that is something else
function Model:Put(key, v)
    local was = self.entry[key]
    self.entry[key] = v
    return v ~= was
end

--- The value of a field: a toggle's true / false, a slider's number, a choice's or an item's key, else the text ("": none).
--- False for a field the entry has not.
function Model:Set(key, value)
    local row = self.Apl.KEYS[key]
    if not self.has[key] then
        return false
    elseif key == "action" and self.Apl.TypeOf({ action = value }) ~= "use" then
        return false -- another type: SetType
    end
    local toggle, now = row.control == "toggle", self:Field(key)
    if toggle and row.section == "modifiers" then
        self.listed[key] = true -- switched off, it has no value, and stays to be switched on again
    end
    if value == now.value then
        return false
    elseif row.control == "input" then
        value = self.Apl.FromBox(key, value)
    end
    if toggle then
        self.raw[key] = value and self.raw[key] or now.raw
    end
    local changed = self:Put(key, value and self.raw[key] or self:Normal(key, value))
    if toggle and not row.compile then
        for _, child in ipairs(self:Children(key)) do -- the engine reads only the child: without it the parent is off
            if value then
                local first = self.Apl.KEYS[child].choices
                changed = self:Put(child, self.parked[child] or first and first[1]) or changed
            else
                self.parked[child] = self.entry[child]
                changed = self:Put(child, nil) or changed
            end
        end
    end
    if changed then
        self:Read()
    end
    return changed
end

--- Lists a modifier that is not there yet (one of Addable): a toggle on, any other one without a value.
function Model:Add(key)
    if not self.has[key] or self.Apl.KEYS[key].section ~= "modifiers" then
        return false
    end
    self.listed[key] = true
    return self.Apl.KEYS[key].control == "toggle" and self:Set(key, true) or false
end

--- Takes a modifier away, its children with it.
function Model:Remove(key)
    if not self.has[key] or self.Apl.KEYS[key].section ~= "modifiers" then
        return false
    end
    local changed = self:Put(key, nil)
    self.listed[key], self.raw[key] = nil, nil
    for _, child in ipairs(self:Children(key)) do
        self.parked[child], self.listed[child] = nil, nil
        changed = self:Put(child, nil) or changed
    end
    if changed then
        self:Read()
    end
    return changed
end

-- What the view opens and hands back --------------------------------------------------------------------------------------------

--- The sentences on the comments an edit has taken, for the player. One that is only not in the line stays in the entry.
function Model:Gone()
    local out = {}
    for _, note in ipairs(self.notes) do
        if note.gone then
            out[#out + 1] = self.input.strings.note_comment_gone:format(self.Docs.KEY[note.key].label)
        end
    end
    return out
end

-- E.Inner of this entry's input; no values while its ability is not the one `evaluate` reads
function Model:Inner(more)
    local out = E.Inner(self.input, more)
    if self.entry.action ~= self.input.entry.action then
        out.evaluate = nil
    end
    return out
end

--- An input for Edit Conditions on the field `key`, but for the parent and the callbacks: its onAccept sets the field
--- ( Set( key, result.text ) ) when the result is changed. A comment is not in the text: an edit loses it, and Gone says so.
function Model:Open(key)
    local evaluate, text = self.input.evaluate, self.Apl.Uncomment(self:TextOf(key))
    local strings = self.input.strings
    return self:Inner({
        title = strings.edit_conditions,
        subtitle = self.Docs.KEY[key].label,
        resultLabel = RESULTS[key] and strings[RESULTS[key]],
        text = key == "target_if" and self.Apl.Condition.WithoutFirst(text) or text,
        restrict = self.Apl.RestrictFor(key, self.entry),
        evaluate = evaluate and function(texts)
            return evaluate(texts, key)
        end,
    })
end

--- What the engine tests of the entry, to read (E.Conditions): Summary, Total, Evaluate; another one after an edit of it.
function Model:Conditions()
    local of = self:TextOf("criteria") .. "\n\n" .. self:TextOf("target_if") .. "\n\n" .. self:TextOf("action")
    if self.shown ~= of then
        self.shown, self.conditions = of, E.Conditions(self:Inner({}), self.entry)
    end
    return self.conditions
end

--- What Accept hands back: { entry (text form; a copy), changed = { [key] = true } (empty: nothing), text, issues, notes }.
function Model:Result()
    local changed = {}
    for key in pairs(self.changes) do
        changed[key] = true
    end
    return { entry = E.Copy(self.entry), changed = changed, text = self.text, issues = self.issues, notes = self.notes }
end
