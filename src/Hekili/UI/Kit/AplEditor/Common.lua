local _, ns = ...
-- UI/Kit/AplEditor/Common.lua (L2409 lane E1M, APL editor code design 2.6): what the condition, entry and priority editors
-- share. Pure. An editor knows its input and nothing else: no saved data, registry, state, locale or client; its contract
-- (the grammar, its checks and its words), its names lookup, its own words and the values now all come in the open call.
--
-- The input every editor takes (CheckInput); an editor adds its own fields:
--   title, subtitle, notice (texts, translated), readOnly, parent (the dialog or window it opens over)
--   contract   the APL contract: Condition and Docs are used here
--   names      { get( kind, key ) -> item, groups( kind, accept ) -> { { label, sub, items }, ... } } (Options/AplVocab.lua);
--              may have icon( text ) -> the icon it names (nil: none), what an entry stores for it; icons() -> the ones to offer, as
--              groups do, each item's key what icon( ) takes; and
--              swap( entry, lists ) -> what bars its target swap (contract TargetIssues); lists: nil, the caller's
--   strings    the editors' own words, by the keys in STRINGS
--   pack       the language pack for the kit's code box
--   evaluate   fn( texts ) -> { [text] = a value now }, or nil
--   info       fn( topic ) -> an info entry, or nil
--   onAccept, onCancel   exactly one of them is called, once

local pairs, ipairs, type, error, tostring = pairs, ipairs, type, error, tostring
local setmetatable = setmetatable
local sort, insert = table.sort, table.insert

local E = ns.AplEditor or {}
ns.AplEditor = E

-- the words the editors ask their caller for (Options/AplInput.lua Strings); the contract has the others
E.STRINGS = {
    "edit_conditions",
    "accept",
    "cancel",
    "read_only_combat",
    "fix_errors",
    "errors",
    "warnings",
    "valid",
    "changed",
    "checks",
    "text",
    "summary",
    "issues",
    "no_issues",
    "category",
    "name",
    "property",
    "operator",
    "value",
    "add_check",
    "add_group",
    "move_up",
    "move_down",
    "move_out",
    "move_into_group",
    "implied_group",
    "duplicate",
    "delete",
    "fix",
    "value_only",
    "result",
    "resource", -- the category of the resources
    "other", -- the category of the names that stand alone
    "whole", -- the outermost group where it is named; the others by number
    "check_yes", -- what a block says on hover, and why
    "check_no",
    "group_yes",
    "group_no",
    "whole_yes",
    "whole_no",
    "value_is",
    "yours_is",
    "must_more",
    "must_least",
    "must_less",
    "must_most",
    "must_be",
    "must_not",
    "not_on",
    "all_yes",
    "none_yes",
    "these_yes",
    "these_no",
    "these_unknown",
    "group",
    "unknown_result", -- the result nobody knows, and why
    "text_error",
    "check_error",
    "no_value",
    "seconds", -- the unit behind a value
    "is_first", -- why a tool is off
    "is_last",
    "is_outermost",
    "no_group",
    "no_checks", -- why an empty condition has no Not
    "yes",
    "no",
    "search",
    "no_matches",
    "no_search",
    "unknown",
    "pick_first",
    "back",
    "see_also",
    "select",
    "select_drag",
    "not_kept",
    "action", -- Edit Entry's
    "conditions",
    "modifiers",
    "display",
    "entry_type",
    "edit_conditions_more",
    "action_result",
    "label_result",
    "icon_result",
    "add_modifier",
    "all",
    "remove",
    "remove_children",
    "more",
    "not_set",
    "note_comment_gone",
    "note_line_gone",
    "sequence",
    "other_enemy",
    "icons",
    "edit_entry", -- Edit Priority's
    "entries",
    "add_entry",
    "duplicate_entry",
    "delete_entry",
    "move_to_list",
    "new_list",
    "name_new_list",
    "list_name",
    "text_line",
    "create_and_move",
    "restart_sequence",
    "add_call",
    "remove_list",
    "remove_action_list",
    "root_list", -- why it is off
    "deleting_list",
    "called_from",
    "deleting_last",
    "moving_last",
    "call_instead",
    "change_calls",
    "delete_calls",
    "deletes_lists",
    "note_empty_list",
    "no_ability",
    "more_issues",
}

local SHARED = {
    title = "string",
    subtitle = "string?",
    notice = "string?",
    readOnly = "boolean?",
    parent = "table?",
    contract = "table",
    names = "table",
    strings = "table",
    pack = "table",
    evaluate = "function?",
    info = "function?",
    onAccept = "function",
    onCancel = "function",
}
local CONDITION = { "Tokenize", "Parse", "Render", "Apply", "Check", "Fold" }

local function need(value, want, field)
    local optional = want:sub(-1) == "?"
    want = optional and want:sub(1, -2) or want
    if type(value) ~= want and not (optional and value == nil) then
        error("APL editor input: " .. field .. " must be a " .. want .. ", not " .. type(value), 0)
    end
end

--- Raises when `input` is not what an editor needs: a field that is missing, of another type, or that no editor has.
--- `own`: the editor's own fields, { [name] = type }, with a "?" when it may be missing; `uses`: what it reads of the
--- contract beside Condition and Docs, { [name] = type } (nil: nothing).
function E.CheckInput(input, own, uses)
    for name in pairs(input) do
        if not (SHARED[name] or own[name]) then
            error("APL editor input: there is no " .. tostring(name), 0)
        end
    end
    for _, fields in ipairs({ SHARED, own }) do
        for name, want in pairs(fields) do
            need(input[name], want, name)
        end
    end
    local contract = input.contract
    need(contract.Condition, "table", "contract.Condition")
    need(contract.Docs, "table", "contract.Docs")
    for _, f in ipairs(CONDITION) do
        need(contract.Condition[f], "function", "contract.Condition." .. f)
    end
    for _, f in ipairs({ "Describe", "IssueText" }) do
        need(contract.Docs[f], "function", "contract.Docs." .. f)
    end
    for name, want in pairs(uses or {}) do
        need(contract[name], want, "contract." .. name)
    end
    for _, f in ipairs({ "get", "groups" }) do
        need(input.names[f], "function", "names." .. f)
    end
    for _, key in ipairs(E.STRINGS) do
        need(input.strings[key], "string", "strings." .. key)
    end
end

local function byText(a, b)
    if a.text ~= b.text then
        return a.text < b.text
    end
    return a.key < b.key
end

--- `names` with the kinds in `extra` ({ [kind] = { item, ... } }, at least a key each) in place of its own: a priority's own
--- lists and variables while it is edited. Its items are copied; `hidden` ones are known and not offered. `but`: { [kind] = { [key]
--- = true } }: that kind keeps the caller's own items beside them, without these.
function E.Overlay(names, extra, but)
    local kinds = {}
    for kind, rows in pairs(extra) do
        local k = { items = {}, list = {}, but = but and but[kind] }
        for _, row in ipairs(rows) do
            local item = {}
            for field, v in pairs(row) do
                item[field] = v
            end
            item.kind, item.text = kind, row.text or row.label or row.key
            k.items[row.key] = item
            if not row.hidden then
                k.list[#k.list + 1] = item
            end
        end
        sort(k.list, byText)
        kinds[kind] = k
    end
    return {
        icon = names.icon,
        icons = names.icons,
        get = function(kind, key)
            local k = kinds[kind]
            if k and (k.items[key] or not k.but or k.but[key]) then
                return k.items[key]
            end
            return names.get(kind, key)
        end,
        groups = function(kind, accept)
            if not kinds[kind] then
                return names.groups(kind, accept)
            end
            local k, items = kinds[kind], {}
            for _, item in ipairs(k.list) do
                if not accept or accept(item) then
                    items[#items + 1] = item
                end
            end
            local out = k.but
                    and names.groups(kind, function(item)
                        return not (k.but[item.key] or k.items[item.key]) and (not accept or accept(item))
                    end)
                or {}
            if items[1] then
                insert(out, 1, { items = items })
            end
            return out
        end,
    }
end

-- What Edit Entry and Edit Priority share (lane E2M + E3M) ------------------------------------------------------------------------

local GIVEN = { "contract", "names", "strings", "pack", "evaluate", "info", "readOnly" }

--- An input for an editor opened from another one: what that one was given, and `more` on top. The title, the parent and the
--- two callbacks are never taken over: they are the opener's own.
function E.Inner(input, more)
    local out = {}
    for _, name in ipairs(GIVEN) do
        out[name] = input[name]
    end
    for name, v in pairs(more) do
        out[name] = v
    end
    return out
end

local function noop() end

-- An entry's Target Condition and its Conditions, a ConditionModel each, read as the one thing the engine tests of the current
-- target: Evaluate, Forget, Total and Summary as a ConditionModel has them; E.Tell knows it by `parts`.
local Both = {}
local both = { __index = Both }
-- the two as one All of: Fold's rule for a group is theirs too
local BOTH = {
    root = {
        id = "both",
        kind = "group",
        any = false,
        items = { { id = "target", kind = "check" }, { id = "own", kind = "check" } },
    },
}

function Both:Evaluate()
    local moved = self.target:Evaluate()
    return self.own:Evaluate() or moved
end

function Both:Forget()
    self.target:Forget()
    self.own:Forget()
end

function Both:Total()
    local label, own = self.own:Total()
    local _, target = self.target:Total()
    return label, self.input.contract.Condition.Fold(BOTH, { target = target, own = own }).both
end

--- The Target Condition under its own name, one step in, then the Conditions. The rows are the parts' own but for their place, and
--- those of the Target Condition have other ids: `at` has the part's.
function Both:Summary()
    local target, own = self.target:Summary(), self.own:Summary()
    if self.told ~= target or self.said ~= own then
        self.told, self.said, self.at = target, own, {}
        self.rows = { { id = "target", text = self.parts[1].text, depth = 0 } }
        for _, row in ipairs(target) do
            local id = "target " .. row.id
            self.at[id] = row.id
            self.rows[#self.rows + 1] = setmetatable({ id = id, depth = row.depth + 1 }, { __index = row })
        end
        for _, row in ipairs(own) do
            self.rows[#self.rows + 1] = row
        end
    end
    local _, pass = self.target:Total()
    self.rows[1].pass = pass
    return self.rows
end

--- What the engine tests of `entry`, to read (Edit Conditions' Summary, Total and Evaluate; the player opens his own): its
--- conditions, with its Target Condition when the engine reads one.
function E.Conditions(input, entry)
    local contract, names, evaluate = input.contract, input.names, input.evaluate
    local function model(key, text) -- key: none for the conditions, as `evaluate` is asked
        return E.ConditionModel.New(E.Inner(input, {
            title = "",
            text = text,
            evaluate = evaluate and function(texts)
                return evaluate(texts, key)
            end,
            onAccept = noop,
            onCancel = noop,
        }))
    end
    local own = contract.Uncomment(entry.criteria or "")
    local tested, target
    if entry.target_if then
        tested, target = contract.ConditionOf(entry)
    end
    local barred = target and names.swap and names.swap(entry)
    -- true: the engine does not read it, and goes by the Conditions; without any it skips the entry
    if not target or barred == true and tested ~= target then
        return model(nil, own)
    end
    local words, parts = contract.Docs.KEY, {}
    parts[1] = { text = words.target_if.label, model = model("target_if", target) }
    parts[2] = { text = words.criteria.label, model = model(nil, own) }
    return setmetatable({
        input = input,
        parts = parts,
        target = parts[1].model,
        own = parts[2].model,
        swaps = names.swap and barred == nil, -- it may be shown for another enemy
    }, both)
end

--- A copy of an entry, a sequence's members copied too.
function E.Copy(entry)
    local out = {}
    for key, v in pairs(entry) do
        out[key] = v
    end
    if entry.steps then
        out.steps = {}
        for i, member in ipairs(entry.steps) do
            out.steps[i] = E.Copy(member)
        end
    end
    return out
end

--- An entry (text form) as the contract's line writer reads it (stored form), copied; and the options with a comment that
--- the line will not have, in order: a line holds none.
function E.Stored(contract, entry)
    local out, lost = E.Copy(entry), {}
    for key, v in pairs(entry) do
        if type(v) == "string" then
            out[key] = contract.ToStored(key, v)
            local bare = contract.Uncomment(v)
            if bare ~= v and contract.LineText({ [key] = v }) == contract.LineText({ [key] = bare }) then
                lost[#lost + 1] = key -- a text for the player (a label) keeps its `--`
            end
        end
    end
    sort(lost)
    for i, member in ipairs(entry.steps or {}) do
        local more
        out.steps[i], more = E.Stored(contract, member)
        for _, key in ipairs(more) do
            lost[#lost + 1] = key
        end
    end
    return out, lost
end

--- Accept's state on `model` from its issues: errors, warnings, accept, reason (the first error's own line).
function E.Judge(model, issues, Docs)
    local errors, first = 0, nil
    for _, i in ipairs(issues) do
        if i.severity == "error" then
            errors, first = errors + 1, first or i
        end
    end
    model.issues, model.errors, model.warnings = issues, errors, #issues - errors
    model.accept, model.reason = errors == 0, first and Docs.IssueText(first) or nil
end
