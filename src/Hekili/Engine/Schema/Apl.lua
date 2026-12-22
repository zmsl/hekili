-- Engine/Schema/Apl.lua: the APL contract (L2409, code design 2.3 and 3.6; lane C1). Grammar data and the syntax step,
-- pure: it names nothing (no addon object, registry, state, locale or frame) and is read by the importer
-- (Options/Options.lua: its syntax steps, its name key, its toggles), the compiler (Engine/Sim/Scripts.lua: the
-- `compile` column, once at file load) and, later, the editors through their adapter. No player strings here.
--
-- A value has three forms (code design P5). Stored: what the saved lists hold; the importer doubles every `|` (a lone `|`
-- starts a WoW escape in an edit box), except `caption`, which keeps single `|` and real commas, and `description`
-- keeps `||` and real commas. Text: what an editor holds (single `|`, real commas); `ToText` / `ToStored` convert per
-- key. Line: what `.simc` and the Source text hold (single `|`; a `,` in a caption or description written `;`, else the
-- line splits there); `LineText` writes it from the stored form, `ParseLine` reads it back.

local _, ns = ...

local insert, sort, concat = table.insert, table.sort, table.concat

local Apl = {}
ns.Apl = Apl

-- Entry types by the applies-to sets of the key rows (code design 3.6, research 7.1)
local ALL = "all"
local USE = { use = true }
local LIST = { call_action_list = true, run_action_list = true }
local VAR = { variable = true }
local POOL = { pool_resource = true }
local WINDOW = { open_window = true, close_window = true, other = true } -- other: `window` and the sequence lines
local OTHER = { other = true }

-- Set Variable's operations, in drop-down order (State.lua's variable reads: no op= is set). set, setif and reset store
-- a number or a yes/no as it is; floor and ceil read no Value; the others calculate with a number.
local OPS = { "set", "setif", "reset", "add", "sub", "mul", "div", "mod", "pow", "min", "max", "floor", "ceil" }
local ANY_VALUE, NUMBER = { resultType = "value" }, { resultType = "number" }
local STORES = { set = true, setif = true, reset = true }
local function defaultType(e)
    return STORES[e.op or "set"] and ANY_VALUE or NUMBER
end
local function valueType(e)
    return (e.op == "floor" or e.op == "ceil") and ANY_VALUE or defaultType(e)
end

-- One row per option key. Columns (code design 3.6; the words are AplDocs.lua's, lane C3):
--   text     its word in line text when it differs from the key ("if" for criteria)
--   alias    other words the importer reads as this key, as it splits the line
--   form     "condition": the importer runs Sanitize and SpaceOut on it; "caption" / "description": P5's forms; nil plain
--   store    "number": the importer stores tonumber( value ) (Normalize)
--   flag     the options' toggle stores it as 1 / 0 (Options.lua toggleToNumber)
--   off      what a toggle stores when off, as the options' setter does (review_options); nil: the key is removed.
--            The engine reads some of them as Lua does, where 0 is yes.
--   compile  how ConvertScript compiles it (Scripts.lua newModifiers): "bool" is baby-proofed, "raw" is not (not
--            necessarily a number), "string" is quoted, "text" is the value verbatim; nil: not compiled as a modifier
--   order    its place in LineText (make_pack's order for the keys it knows); none: after those, by name
--   types    the entry types it applies to ("all" or a set), parent  the key it nests under, hidden  no field (R-HIDDEN-KEYS)
--   section  the editor's section its field sits in: "action", "conditions", "modifiers", "display"; nil: no field
--   control  that field: "toggle", "choice" (of `choices`), "select" (a name of kind `pick`: "ability", "aura", "list",
--            "window", "potion"), "input", "cond" (a yes/no condition), "expr", "slider", "icon"
--   restrict an expr's allowed result (code design 3.4), or a function of the entry returning it (RestrictFor):
--            { resultType = "number" | "integer" | "boolean" | "value", min, max, minOpen, unit, names, operators }
--   when     a flag the entry's ability must carry for the field to show
Apl.KEYS = {
    action = { types = USE, section = "action", control = "select", pick = "ability" }, -- the entry's first word, never `action=`
    enabled = { order = 5, types = ALL, section = "action", control = "toggle" },
    criteria = {
        text = "if", -- l10n: verbatim
        alias = { "condition" },
        form = "condition",
        order = 1000,
        types = ALL,
        section = "conditions",
        control = "cond",
    },
    name = { types = OTHER }, -- name= of an action with no name key (use_item, potion): the importer keeps it as `name`

    -- the entry types' name keys (TYPES `name`; written as name= for their type)
    list_name = { compile = "string", order = 11, types = LIST, section = "action", control = "select", pick = "list" },
    var_name = { compile = "string", order = 12, types = VAR, section = "action", control = "input" },
    window_name = {
        compile = "string",
        order = 13,
        types = WINDOW,
        section = "action",
        control = "select",
        pick = "window",
    },
    action_name = {
        compile = "string",
        order = 14,
        types = { cancel_action = true },
        section = "action",
        control = "select",
        pick = "ability",
    },
    buff_name = {
        compile = "string",
        order = 50,
        types = { cancel_buff = true },
        section = "action",
        control = "select",
        pick = "aura",
    },

    -- Set Variable
    op = { compile = "string", types = VAR, section = "action", control = "choice", choices = OPS },
    value = {
        form = "condition",
        compile = "raw",
        order = 170,
        types = VAR,
        section = "action",
        control = "expr",
        restrict = valueType,
    },
    value_else = {
        form = "condition",
        compile = "raw",
        types = VAR,
        section = "action",
        control = "expr",
        restrict = valueType,
    },
    default = { compile = "raw", types = VAR, section = "action", control = "expr", restrict = defaultType },
    pure = { order = 160, types = VAR }, -- read in place (CN25, Scripts.lua MarkPure)

    -- Call / Run Action List
    strict = { store = "number", flag = true, compile = "bool", types = LIST, section = "action", control = "toggle" },
    strict_if = { form = "condition", compile = "raw", types = LIST, section = "action", control = "cond" },

    -- Pool Resource, Wait, Use Potion
    for_next = {
        store = "number",
        flag = true,
        off = 0,
        compile = "raw",
        types = POOL,
        section = "action",
        control = "toggle",
    },
    wait = { form = "condition", compile = "bool", types = POOL, hidden = true }, -- no effect in this engine
    extra_amount = {
        compile = "raw",
        types = POOL,
        section = "action",
        control = "expr",
        restrict = { resultType = "number", min = 0, unit = "resource amount" },
    },
    sec = {
        form = "condition",
        compile = "raw",
        types = { wait = true },
        section = "action",
        control = "expr",
        restrict = { resultType = "number", min = 0, minOpen = true, unit = "seconds" },
    },
    potion = { types = { potion = true }, section = "action", control = "select", pick = "potion" },

    -- target swaps (Recommend Target Swaps)
    cycle_targets = {
        store = "number",
        flag = true,
        off = 0,
        compile = "raw",
        order = 70,
        types = USE,
        section = "modifiers",
        control = "toggle",
    },
    max_cycle_targets = {
        compile = "raw",
        order = 80,
        types = USE,
        parent = "cycle_targets",
        section = "modifiers",
        control = "expr",
        restrict = { resultType = "integer", min = 1, unit = "targets" },
    },
    target_if = {
        form = "condition",
        compile = "bool",
        types = USE,
        section = "modifiers",
        control = "cond",
        hidden = true, -- never tested in this engine
    },
    other_target = {
        store = "number",
        compile = "raw",
        order = 90,
        types = USE,
        section = "modifiers",
        control = "toggle",
    }, -- 1: another target only (option D)
    -- a swap line's key aura, not its ability's own (lane FMT; State.SetupCycle)
    -- shortcut: a queued cast's resolve keys SetupCycle on the ability's own aura, not the line's cycle_aura; upgrade when a cycle_aura line uses an ability that carries its own aura
    cycle_aura = {
        compile = "string",
        order = 100,
        types = USE,
        section = "modifiers",
        control = "select",
        pick = "aura",
    },

    -- movement, timing, casting
    enable_moving = { types = ALL, section = "modifiers", control = "toggle" }, -- set by the importer from moving=
    moving = {
        compile = "bool",
        types = ALL,
        parent = "enable_moving",
        section = "modifiers",
        control = "choice",
        choices = { 1, 0 },
    },
    use_off_gcd = {
        store = "number",
        flag = true,
        compile = "bool",
        order = 60,
        types = USE,
        section = "modifiers",
        control = "toggle",
    },
    use_while_casting = {
        store = "number",
        flag = true,
        compile = "bool",
        types = USE,
        section = "modifiers",
        control = "toggle",
    },
    only_cwc = { flag = true, compile = "bool", types = USE, section = "modifiers", control = "toggle" }, -- the importer keeps its text (no tonumber)
    line_cd = {
        compile = "raw",
        types = ALL,
        section = "modifiers",
        control = "expr",
        restrict = { resultType = "number", min = 0, unit = "seconds" },
    },
    sync = { compile = "string", types = USE, section = "modifiers", control = "select", pick = "ability" }, -- should be an ability's name
    max_energy = {
        store = "number",
        flag = true,
        off = 0,
        compile = "bool",
        types = USE,
        section = "modifiers",
        control = "toggle",
        when = "excess_cap",
    },
    focus = { order = 110, types = USE, section = "modifiers", control = "slider" }, -- a tier, 1 highest (Normalize)

    -- channels
    chain = { compile = "bool", types = USE, section = "modifiers", control = "toggle" },
    early_chain_if = { compile = "bool", types = USE, parent = "chain", section = "modifiers", control = "cond" },
    interrupt = { compile = "bool", types = USE, section = "modifiers", control = "toggle" },
    interrupt_if = { compile = "bool", order = 180, types = USE, section = "modifiers", control = "cond" },
    interrupt_immediate = {
        compile = "bool",
        types = USE,
        parent = "interrupt_if",
        section = "modifiers",
        control = "toggle",
    },
    interrupt_global = { store = "number", compile = "bool", types = USE, section = "modifiers", control = "toggle" },
    cancel_if = { types = USE }, -- read as interrupt_if when that is unset (Normalize)

    -- shown with the pick (Core's markPick): text on its icon, and an icon a display may draw instead, each only while
    -- its _if holds. 'text' is the line's value verbatim: no SimC translation, so a texture path keeps its backslashes.
    label = { compile = "text", order = 120, types = ALL, section = "display", control = "input" }, -- a modifier type, not player text -- l10n: verbatim
    label_if = { form = "condition", compile = "bool", order = 130, types = ALL, section = "display", control = "cond" },
    icon = { compile = "text", order = 140, types = ALL, section = "display", control = "icon" },
    icon_if = { form = "condition", compile = "bool", order = 150, types = ALL, section = "display", control = "cond" },
    caption = { form = "caption", types = ALL, section = "display", control = "input" },
    description = { form = "description", types = ALL, section = "display", control = "input" },

    -- use_item and use_items lines (the importer turns them into the item's ability)
    effect_name = { types = OTHER },
    slot = { types = OTHER },
    slots = { types = OTHER },

    -- sequence lines (windows design v6 §3.3; Scripts.lua PLAIN_OPTS / STRICT_OPTS)
    mode = { order = 20, types = OTHER },
    start_on_first = { order = 30, types = OTHER },
    hold_off_gcd = { order = 40, types = OTHER },
    allow_skip = { types = OTHER },
    step_timeout = { types = OTHER },
    wait_on_ready = { types = OTHER },
    reset_on_target_change = { types = OTHER },

    -- the `windows` list's window lines (windows design v6 §3.1; Scripts.lua WINDOW_OPTS)
    duration = { types = OTHER },
    refresh = { types = OTHER },
    max_duration = { types = OTHER },
    max_refresh = { types = OTHER },
}

-- The entry types, in drop-down order (code design 3.6): `name` is the key its name= fills
Apl.TYPES = {
    { key = "use" }, -- Use Ability: the action is an ability or item key
    { key = "call_action_list", name = "list_name" }, -- l10n: verbatim
    { key = "run_action_list", name = "list_name" }, -- l10n: verbatim
    { key = "variable", name = "var_name" }, -- l10n: verbatim
    { key = "pool_resource" },
    { key = "wait" },
    { key = "potion" },
    { key = "cancel_buff", name = "buff_name" }, -- l10n: verbatim
    { key = "cancel_action", name = "action_name" }, -- l10n: verbatim
    { key = "open_window", name = "window_name" }, -- l10n: verbatim
    { key = "close_window", name = "window_name" }, -- l10n: verbatim
    { key = "other", readOnly = true }, -- window, the sequence lines, anything else (code design P4)
}

-- An action's name key: the types' `name` column, and the action words that open as Other but still take name=
Apl.NAMES = {
    window = "window_name", -- the `windows` list's declarations (windows design v6 §3.1)
    sequence = "window_name", -- a sequence names its own window (windows design v6 §3.3)
    strict_sequence = "window_name",
    restart_sequence = "window_name",
    op = "op", -- kept from the importer's map: an `op` action's name= is its op
}
for _, t in ipairs(Apl.TYPES) do
    if t.name then
        Apl.NAMES[t.key] = t.name
    end
end

-- the words read as another key as the line splits (`text` and `alias`), the keys Normalize makes numbers, and the
-- toggles it stores as the options do (enabled and enable_moving are stored as true / false)
local READ_AS, NUMBERS, TOGGLES = {}, {}, {}
for key, row in pairs(Apl.KEYS) do
    if row.text then
        READ_AS[row.text] = key
    end
    for _, a in ipairs(row.alias or {}) do
        READ_AS[a] = key
    end
    if row.store == "number" then
        insert(NUMBERS, key)
    end
    if row.control == "toggle" and key ~= "enabled" and key ~= "enable_moving" then
        insert(TOGGLES, key)
    end
end
sort(NUMBERS)

-- Line form to stored form for a whole text: double every `|` (the importer does this to the whole list at once)
function Apl.Pipe(s)
    return (s:gsub("(|)([^|])", "%1|%2"):gsub("|||", "||"))
end

-- A line's options: split at the commas outside parentheses, so min(a,b) and max(a,b) stay in their condition.
-- Quotes are not counted: conditions have no string literals, and an apostrophe in label= text must not swallow
-- the commas after it. A `(` still open at the line's end (in label= or caption text) would swallow the options
-- after it, if= included: then every comma splits, and the second return is true so the caller warns.
function Apl.SplitOptions(str)
    local result, from, depth = {}, 1, 0

    for pos, c in str:gmatch("()([(),])") do
        if c == "(" then
            depth = depth + 1
        elseif c == ")" then
            if depth > 0 then
                depth = depth - 1
            end
        elseif depth == 0 then
            insert(result, str:sub(from, pos - 1))
            from = pos + 1
        end
    end

    if depth > 0 then
        result, from = {}, 1
        for pos in str:gmatch("(),") do
            insert(result, str:sub(from, pos - 1))
            from = pos + 1
        end
        insert(result, str:sub(from))
        return result, true
    end

    insert(result, str:sub(from))
    return result
end

-- One option's text into its key and value (nil when it has no `=`), the key read through its aliases
function Apl.ReadOption(str)
    local key, value = str:match("^(.-)=(.-)$")
    -- TODO:  Automerge multiple criteria.
    if key and READ_AS[key] then
        key = READ_AS[key]
    end
    return key, value
end

-- A read value (its `|` already doubled, and Sanitize / SpaceOut run on a condition) as the entry stores it
function Apl.StoreValue(key, value)
    -- an empty value is no option: label= would draw nothing, icon= would name no file, and an
    -- empty label_if= or icon_if= would compile `return ` (Scripts.lua)
    if value == "" and (key == "label" or key == "label_if" or key == "icon" or key == "icon_if") then
        value = nil
    end

    if key == "caption" then
        value = value:gsub("||", "|"):gsub(";", ",")
    end

    if key == "description" then
        value = value:gsub(";", ",")
    end

    return value
end

-- The type's name= into its name key (call_action_list's name= is its list_name, ...)
function Apl.MapName(result)
    if Apl.NAMES[result.action] then
        result[Apl.NAMES[result.action]] = result.name
        result.name = nil
    end
end

-- The entry type an entry opens as: its action word's, "other" for the lines no type edits (window, the sequence lines),
-- "use" for anything else, a new entry with no action yet included. Whether an ability exists is the caller's to look up.
local TYPE = {}
for _, t in ipairs(Apl.TYPES) do
    TYPE[t.key] = t
end
function Apl.TypeOf(entry)
    local action = entry.action
    return TYPE[action] and action or Apl.NAMES[action] and "other" or "use"
end

-- An entry type's fields: the keys with a section that apply to it, by section, then by key (a caller that shows labels
-- sorts by them: the words are AplDocs.lua's). A read-only type has only its Enabled. A new list on each call.
local SECTION = { action = 1, conditions = 2, modifiers = 3, display = 4 }
function Apl.FieldsFor(typeKey)
    local t = TYPE[typeKey] or TYPE.other
    if t.readOnly then
        return { "enabled" }
    end
    local out = {}
    for key, row in pairs(Apl.KEYS) do
        if row.section and not row.hidden and (row.types == ALL or row.types[t.key]) then
            insert(out, key)
        end
    end
    sort(out, function(a, b)
        local sa, sb = SECTION[Apl.KEYS[a].section], SECTION[Apl.KEYS[b].section]
        if sa ~= sb then
            return sa < sb
        end
        return a < b
    end)
    return out
end

-- The restriction on an entry's `key` value (a shared table: read it, do not change it); nil: a yes/no condition, or
-- no expression at all
function Apl.RestrictFor(key, entry)
    local r = Apl.KEYS[key] and Apl.KEYS[key].restrict
    if type(r) == "function" then
        return r(entry)
    end
    return r
end

-- The values' clean-up after the split: SimC's min:/max: off target_if, numbers, the focus tier, movement, target_if
-- alone as the criteria, cancel_if as interrupt_if. Returns a note `{ code = "focus", value = <text> }` for a focus
-- that is no tier (the importer words it), else nil. An editor's toggles may be true / false: they become what the
-- options store (1, or the row's `off`), and Check Movement stays off when off (an import holds strings only, so neither
-- meets one). The compiler takes no Lua boolean.
function Apl.Normalize(result)
    local note

    if result.target_if then
        result.target_if = result.target_if:gsub("min:", ""):gsub("max:", "")
    end

    for _, key in ipairs(TOGGLES) do
        if result[key] == true then
            result[key] = 1
        elseif result[key] == false then
            result[key] = Apl.KEYS[key].off
        end
    end
    for _, key in ipairs(NUMBERS) do
        if result[key] then
            result[key] = tonumber(result[key])
        end
    end

    if result.focus then
        local tier = tonumber(result.focus)
        if not tier or tier < 0 or tier % 1 ~= 0 then
            note = { code = "focus", value = result.focus }
            tier = nil
        elseif tier == 0 then
            tier = nil -- focus=0 is off
        end
        result.focus = tier
    end
    if result.moving then
        result.enable_moving = result.enable_moving ~= false
        result.moving = tonumber(result.moving)
    end

    if result.target_if and not result.criteria then
        result.criteria = result.target_if
        result.target_if = nil
    end

    if result.cancel_if and not result.interrupt_if then
        result.interrupt_if = result.cancel_if
        result.cancel_if = nil
    end

    return note
end

-- (windows design v6 §3.3) `sequence` / `strict_sequence` take their options in the first colon-separated token
-- and one member per further token, each with its own options after a comma (SimC's syntax). Colons inside
-- parentheses stay. Returns nil for any other line.
local SEQ_ACTION = { sequence = true, strict_sequence = true }
Apl.SEQUENCE = SEQ_ACTION
function Apl.SplitSequence(i)
    local head = i:match("^%s*([%w_]+)")
    if not SEQ_ACTION[head] then
        return nil
    end
    local out, depth, from = {}, 0, 1
    for k = 1, #i do
        local c = i:sub(k, k)
        if c == "(" then
            depth = depth + 1
        elseif c == ")" then
            depth = depth - 1
        elseif c == ":" and depth == 0 then
            insert(out, i:sub(from, k - 1))
            from = k + 1
        end
    end
    insert(out, i:sub(from))
    return out
end

-- one entry's text (stored form) through the syntax steps, the importer's order without its registry and SimC parts
local function parseOne(i, notes)
    local components, unclosed = Apl.SplitOptions(i)
    local result = {}

    if unclosed then
        insert(notes, { code = "unclosed", text = i })
    end

    for a, str in ipairs(components) do
        if a == 1 then
            result.action = str:trim()
        else
            local key, value = Apl.ReadOption(str)
            if key and value then
                result[key] = Apl.StoreValue(key, value)
            end
        end
    end

    Apl.MapName(result)
    local note = Apl.Normalize(result)
    if note then
        insert(notes, note)
    end
    return result
end

-- One line's text (after `actions...=/`, line form) into its entry (stored form) and notes (`{ code, ... }`, never
-- sentences): the importer's syntax step (code design P1). No Sanitize or SpaceOut, no registry, no SimC rewrites
-- (use_item, wait_for_cooldown, use_items, a variable's default op), no `enabled` defaults: those stay the importer's.
function Apl.ParseLine(text)
    local notes = {}
    text = Apl.Pipe(text .. "\n"):sub(1, -2) -- the importer doubles the whole list, a `|` before the line end included
    local parts = Apl.SplitSequence(text)
    local result = parseOne(parts and parts[1] or text, notes)
    if parts then
        result.steps = {}
        for k = 2, #parts do
            insert(result.steps, parseOne(parts[k], notes))
        end
    end
    return result, notes
end

-- Stored form to text form and back (P5): a caption is the same in both; any other string has `||` for `|` stored.
-- ToStored doubles as the importer does, a `|` at the value's end included (the importer sees the `,` or line end after
-- it). Not a string: unchanged.
function Apl.ToText(key, v)
    if type(v) ~= "string" or (Apl.KEYS[key] and Apl.KEYS[key].form == "caption") then
        return v
    end
    -- Pipe turns a run of 1 or 2 `|` into 2 and keeps a longer run, so a stored run of 2 reads as 1, a longer one as is
    return (v:gsub("|+", function(run)
        return #run == 2 and "|" or run
    end))
end

function Apl.ToStored(key, v)
    if type(v) ~= "string" or (Apl.KEYS[key] and Apl.KEYS[key].form == "caption") then
        return v
    end
    return (Apl.Pipe(v .. "\n"):sub(1, -2))
end

-- a value in line form: text form, a line break (the condition fields are multi-line) as one space, with a caption's or
-- description's commas as `;`; true / false as 1 / 0
local function lineValue(key, v)
    if v == true then
        return "1"
    elseif v == false then
        return "0"
    end
    v = tostring(Apl.ToText(key, v)):gsub("\r?\n", " ")
    local row = Apl.KEYS[key]
    if row and (row.form == "caption" or row.form == "description") then
        v = v:gsub(",", ";")
    end
    return v
end

local function keyOrder(a, b)
    local ra, rb = Apl.KEYS[a], Apl.KEYS[b]
    local oa = ra and (ra.order or 500) or 900 -- known keys with no order, then keys with no row, each by name
    local ob = rb and (rb.order or 500) or 900
    if oa ~= ob then
        return oa < ob
    end
    return a < b
end

-- One entry (stored form) as its line text: the action, the type's name key as name=, the other keys in KEYS order
-- (unknown keys kept, after the known ones), if= last; a sequence's members after it, each after a `:`. `enabled` is
-- written unless true (false as enabled=0); enable_moving not at all (the importer sets it from moving=), nor a number key
-- (the "+" button's new line is { {} }, Options.lua newActionBtn).
function Apl.LineText(e)
    local nameKey = Apl.NAMES[e.action]
    local s = tostring(e.action or "")
    if nameKey and e[nameKey] ~= nil then
        s = s .. ",name=" .. lineValue(nameKey, e[nameKey])
    end

    local keys = {}
    for k, v in pairs(e) do
        if
            type(k) == "string"
            and k ~= "action"
            and k ~= "steps"
            and k ~= nameKey
            and k ~= "enable_moving"
            and type(v) ~= "table"
            and not (k == "enabled" and v == true)
        then
            insert(keys, k)
        end
    end
    sort(keys, keyOrder)
    for _, k in ipairs(keys) do
        s = s .. "," .. (Apl.KEYS[k] and Apl.KEYS[k].text or k) .. "=" .. lineValue(k, e[k])
    end

    for _, m in ipairs(e.steps or {}) do
        s = s .. ":" .. Apl.LineText(m)
    end
    return s
end

-- Action lists as their text: `order` names the lists in order, else default first and the others by name; each
-- list's first line `actions[.list]=`, the rest `+=/`.
function Apl.Unparse(lists, order)
    local names, out = order, {}
    if not names then
        names = {}
        for name in pairs(lists) do
            if name ~= "default" then
                insert(names, name)
            end
        end
        sort(names)
        if lists.default then
            insert(names, 1, "default")
        end
    end
    for _, name in ipairs(names) do
        local head = name == "default" and "actions" or "actions." .. name
        for i, e in ipairs(lists[name] or {}) do
            insert(out, head .. (i == 1 and "=" or "+=/") .. Apl.LineText(e))
        end
    end
    return concat(out, "\n") .. "\n"
end
