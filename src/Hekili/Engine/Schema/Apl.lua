-- Engine/Schema/Apl.lua: the APL contract (L2409, code design 2.3 and 3.6; lane C1). Grammar data and the syntax step,
-- pure: it names nothing (no addon object, registry, state, locale or frame) and is read by the importer
-- (Options/Options.lua: its syntax steps, its name key, its toggles), the compiler (Engine/Sim/Scripts.lua: the
-- `compile` column, once at file load) and, later, the editors through their adapter. No player strings here.
--
-- A value has three forms (code design P5). Stored: what the saved lists hold; the importer doubles every `|` (a lone `|`
-- starts a WoW escape in an edit box), except `caption`, which keeps single `|` and real commas, and `description`
-- keeps `||` and real commas. Text: what an editor holds (single `|`, real commas); `ToText` / `ToStored` convert per
-- key. Line: what `.simc` and the Source text hold (single `|`; a `,` in a caption or description written `;`, else the
-- line splits there; `%` doubled in a condition: one is SimC's division, L2426); `LineText` writes it from the stored
-- form, `ParseLine` and the importer read it back. A text value that would still split its line is written in quotes.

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
local NO_WINDOW = { -- what the two window lines do not take (`only`, below)
    use = true,
    call_action_list = true,
    run_action_list = true,
    variable = true,
    pool_resource = true,
    wait = true,
    potion = true,
    cancel_buff = true,
    cancel_action = true,
    other = true,
}

-- Set Variable's operations, in drop-down order (State.lua's variable reads: no op= is set). set, setif and reset store
-- a number or a yes/no as it is; floor and ceil read no Value; the others calculate with a number.
local OPS = { "set", "setif", "reset", "add", "sub", "mul", "div", "mod", "pow", "min", "max", "floor", "ceil" }
local ANY_VALUE, NUMBER = { resultType = "value" }, { resultType = "number" }
local STORES = { set = true, setif = true, reset = true }
local REFUSED = { resultType = "boolean", refused = "window_if" }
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
--            { resultType = "number" | "integer" | "boolean" | "value", min, max, minOpen, unit, names, operators,
--            refused = the warning's code when there is one at all }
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
        restrict = function(entry) -- the engine takes no if= on a window (CheckWindows)
            return entry.action == "window" and REFUSED or nil
        end,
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
        order = 65,
        types = USE,
        section = "modifiers",
        control = "cond",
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
    enable_moving = { types = NO_WINDOW, section = "modifiers", control = "toggle" }, -- set by the importer from moving=
    moving = {
        compile = "bool",
        types = NO_WINDOW,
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
    only_cwc = { flag = true, compile = "bool", types = USE, section = "modifiers", control = "toggle" }, -- may hold a condition: Normalize makes 1 of its 1 or true only
    line_cd = {
        compile = "raw",
        types = NO_WINDOW,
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
    early_chain_if = { compile = "bool", types = USE, section = "modifiers", control = "cond" }, -- no parent: read without `chain`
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
    label = { compile = "text", order = 120, types = NO_WINDOW, section = "display", control = "input" }, -- a modifier type, not player text -- l10n: verbatim
    label_if = {
        form = "condition",
        compile = "bool",
        order = 130,
        types = NO_WINDOW,
        section = "display",
        control = "cond",
    },
    icon = { compile = "text", order = 140, types = NO_WINDOW, section = "display", control = "icon" },
    icon_if = {
        form = "condition",
        compile = "bool",
        order = 150,
        types = NO_WINDOW,
        section = "display",
        control = "cond",
    },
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

-- The entry types, in drop-down order (code design 3.6): `name` is the key its name= fills, `order` its action section's
-- fields as a form shows them (none: the name first, the others by label), `only`: the compiler refuses an entry with an
-- option that is no field of the type, and Import switches it off (Scripts.lua CheckWindows, E4)
Apl.TYPES = {
    { key = "use" }, -- Use Ability: the action is an ability or item key
    { key = "call_action_list", name = "list_name" }, -- l10n: verbatim
    { key = "run_action_list", name = "list_name" }, -- l10n: verbatim
    {
        key = "variable",
        name = "var_name", -- l10n: verbatim
        order = { "var_name", "op", "value", "value_else", "default", "enabled" }, -- l10n: verbatim
    },
    { key = "pool_resource" },
    { key = "wait" },
    { key = "potion" },
    { key = "cancel_buff", name = "buff_name" }, -- l10n: verbatim
    { key = "cancel_action", name = "action_name" }, -- l10n: verbatim
    { key = "open_window", name = "window_name", only = true }, -- l10n: verbatim
    { key = "close_window", name = "window_name", only = true }, -- l10n: verbatim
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

-- the words read as another key as the line splits (`text` and `alias`), the keys Normalize makes numbers, the
-- toggles it stores as the options do (enabled and enable_moving are stored as true / false), and the keys that hold
-- text for the player: a `--` in them is no comment
local READ_AS, NUMBERS, TOGGLES, TEXT = {}, {}, {}, {}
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
    TEXT[key] = row.compile == "text" or row.form == "caption" or row.form == "description" or nil
end
sort(NUMBERS)
-- the other options that take 0 or 1 (kept as the line wrote them): Normalize reads true / false as 1 / 0 there too
local ZERO_ONE = {
    "moving",
    "pure",
    "start_on_first",
    "hold_off_gcd",
    "allow_skip",
    "wait_on_ready",
    "reset_on_target_change",
    "refresh",
}

-- Line form to stored form for a whole text: double every `|` (the importer does this to the whole list at once)
function Apl.Pipe(s)
    return (s:gsub("(|)([^|])", "%1|%2"):gsub("|||", "||"))
end

-- `f` of a condition without its quoted parts (each stands as \1<n>\1 meanwhile), which come back as they were
function Apl.OutsideQuotes(s, f)
    if not s:find("['\"]") then
        return f(s)
    end
    local parts = {}
    s = s:gsub("(['\"])([^\r\n]-)%1", function(q, inner)
        insert(parts, q .. inner .. q)
        return "\1" .. #parts .. "\1"
    end)
    return (f(s):gsub("\1(%d+)\1", function(n)
        return parts[tonumber(n)]
    end))
end

-- An expression without its comments, by the compiler's rule (Scripts.lua uncomment; apl_import_spec holds the two
-- equal): `--` to the end of its line, but not in quotes, and not right after a name, a number or a bracket (`x--1` is
-- an error and stays one). An expression that is nothing but comments stays as it is, an error too.
-- `places`: with blanks for each comment, up to the last of the code: what is left stands where it stood in `str`.
function Apl.Uncomment(str, places)
    if not str:find("--", 1, true) then
        return str
    end
    local s = str:gsub("(['\"])([^\r\n]-)%1", function(q, quoted)
        return q .. quoted:gsub("%-", "\1") .. q
    end)
    s = ("\n" .. s):gsub("([^%w_%)'\"%-])(%-%-[^\r\n]*)", function(before, comment)
        return before .. (places and (" "):rep(#comment) or "")
    end)
    s = places and s:sub(2):gsub("%s+$", "") or s:sub(2)
    return s:find("%S") and (s:gsub("\1", "-")) or str
end

-- An expression's text as every way to write it has it, to compare two: no comments, no blanks, a run of `=` or `|` as one
-- (Import writes all of them anew). To read, never to store.
function Apl.Packed(str)
    return (Apl.Uncomment(str):gsub("%s", ""):gsub("=+", "="):gsub("|+", "|"))
end

local function sequence(line)
    return Apl.SEQUENCE[line:match("^%s*([%w_]+)")]
end

-- A line's text without its comments. A comment ends where its option does: at the next option of a known key (a
-- comment has commas and brackets of its own, and the importer adds a caption after it), on a sequence line at a colon
-- too. A comment after the action word goes as well; a text option (label, caption, ...) or an unknown one has none.
function Apl.CutComments(line)
    if not line:find("--", 1, true) then
        return line
    end
    local function cut(head, value)
        local kept = Apl.Uncomment(value)
        return head .. (kept == value and value or kept:gsub("%s+$", ""))
    end
    local function entry(text)
        local out, from, head, code = {}, 1, "", true
        for at, key, to in text:gmatch("(),([%w_]+)=()") do
            local k = READ_AS[key] or key
            if Apl.KEYS[k] then
                insert(out, code and cut(head, text:sub(from, at - 1)) or head .. text:sub(from, at - 1))
                from, head, code = to, text:sub(at, to - 1), not TEXT[k]
            end
        end
        insert(out, code and cut(head, text:sub(from)) or head .. text:sub(from))
        return concat(out)
    end
    return sequence(line) and (line:gsub("[^:]+", entry)) or entry(line)
end

-- Quoted text in a line: the characters that split it are hidden before the split, each as a control byte, and
-- ReadOption puts them back. That is an option's whole value (`label="Now, go"`, blanks round the quotes allowed), whose
-- quotes go, and a string a condition compares or indexes with (`settings["a,b"]`), whose quotes stay.
local HIDE = { [","] = "\2", [":"] = "\3", ["("] = "\4", [")"] = "\5", [";"] = "\6" }
local SHOW = {}
for c, byte in pairs(HIDE) do
    SHOW[byte] = c
end
-- the position of the quote that ends the value opened at `at`, and what it holds; nil: the value is not one quoted text
local function quoted(line, at, text)
    local close, value
    if text then
        -- a quote inside is written twice (LineText)
        close = line:find('"', at + 1, true)
        while close and line:sub(close + 1, close + 1) == '"' do
            close = line:find('"', close + 2, true)
        end
        value = close and line:sub(at + 1, close - 1):gsub('""', '"')
        -- quotes round a whole condition, which may hold strings of its own; `"aoe" = settings.mode` is not such a value
    else
        value = line:match('^"(.-)"[ \t]*%f[,:\r%z]', at)
        close = value and at + #value + 1
        local before = value and value:match('^([^"]*)"')
        if value and (value:find(",[%w_]+=") or before and not before:find("[%[=][ \t]*$")) then
            return
        end
    end
    if close and line:find("^[ \t]*%f[,:\r%z]", close + 1) then
        return close, value
    end
end
function Apl.HideQuoted(line)
    if not line:find("['\"]") then
        return line
    end
    local out, from, at = {}, 1, 1
    while true do
        local _, open, key = line:find(',([%w_]+)=[ \t]*"', at)
        if not open then
            break
        end
        local close, value = quoted(line, open, TEXT[READ_AS[key] or key])
        if close then
            insert(out, (line:sub(from, open - 1):gsub("[ \t]+$", "")))
            insert(out, (value:gsub("[,:();]", HIDE)))
            from = line:find("[^ \t]", close + 1) or #line + 1
        end
        at = close or open
    end
    insert(out, line:sub(from))
    -- (a \r stands before each option meanwhile, which ends a string: a lone quote in a text pairs with none after it)
    line = concat(out):gsub(",[%w_]+=", "\r%0"):gsub("[%[=][ \t]*(['\"])[^\r\n]-%1", "\1%0\1")
    line = line:gsub("\1([^\1]*)\1", function(literal)
        return (literal:gsub("[,:()]", HIDE))
    end)
    return (line:gsub("\r(,[%w_]+=)", "%1"))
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

-- A condition's quotes without a string in them: only an index (`settings["x"]`) is one, and a string that `=` or `!=`
-- compares with no plain number on either side (they are never equal: the line would pass always or never). Any other is
-- quoted text (`("rage>1")`), which as a string would always pass.
local function plainNumber(s)
    return s and s:find("^%s*%-?%d*%.?%d+%s*$") ~= nil
end
local function dropQuotes(value)
    local was
    repeat
        was = value
        value = was:gsub("()(['\"])([^\r\n]-)%2()", function(from, _, inner, to)
            local before = was:sub(1, from - 1)
            if before:find("%[%s*$") then
                return nil
            end
            local left = before:match("([%w_.]+)%s*!?[=%s]*=%s*$")
            local right = was:match("^%s*!?%s*=[=%s]*%-?%s*([%w_.]*)", to)
            local compared = before:find("=%s*$") and not before:find("[<>]%s*=%s*$") or right
            if compared and not (plainNumber(inner) or plainNumber(left) or plainNumber(right)) then
                return nil
            end
            return inner
        end)
    until value == was
    return value
end

-- One option's text into its key and value (nil when it has no `=`), the key read through its aliases
function Apl.ReadOption(str)
    local key, value = str:match("^(.-)=(.-)$")
    -- TODO:  Automerge multiple criteria.
    if key and READ_AS[key] then
        key = READ_AS[key]
    end
    if value and not TEXT[key] then
        local bare, n = value:gsub('"', "")
        value = n % 2 == 1 and bare or value -- a stray quote (text copied out of source code) opens no string
        value = Apl.KEYS[key] and dropQuotes(value) or value
    end
    -- a quoted value's own characters; a caption's or description's `;` after StoreValue's
    return key, value and (value:gsub(TEXT[key] and "[\2-\5]" or "[\2-\6]", SHOW))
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

    return value and (value:gsub("\6", ";"))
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

-- Why `name` cannot name a new action list, or with `kind` "variable" a variable: "short" | "characters"; nil: it can. A
-- condition reads a variable's name, so that one takes no digit first. That a list has it already is the caller's to see.
function Apl.NameFault(name, kind)
    local variable = kind == "variable"
    if #name < (variable and 1 or 2) then
        return "short"
    elseif name:find("[^a-zA-Z0-9_]") or variable and name:find("^%d") then
        return "characters"
    end
end

-- Whether a caption (text form) is longer than the 20 characters one may have when it is typed; its icons do not count.
function Apl.CaptionLong(s)
    return #s:gsub("|T.-:0|t", "") > 20
end

-- What an entry makes for others to name, as the `pick` kinds call it: "variable" or "window", and its name; nil: nothing.
-- The same rule stands in AplVocab.lua V.Own: change both.
local MAKES = { variable = "variable", window = "window", sequence = "window", strict_sequence = "window" }
function Apl.Declares(entry)
    local name = MAKES[entry.action] and entry[Apl.NAMES[entry.action]]
    if name and name ~= "" then
        return MAKES[entry.action], name
    end
end

-- An entry's condition as it is compiled: its Target Condition and its Conditions together, since both are about one
-- enemy; its Conditions alone without one that counts. Second return: the Target Condition's text, when it counts.
function Apl.ConditionOf(entry)
    local own, target = entry.criteria, entry.target_if
    target = target and Apl.KEYS.target_if.types[Apl.TypeOf(entry)] and Apl.Condition.TargetText(Apl.Uncomment(target))
    if not target then
        return own
    elseif not own or not own:find("%S") then
        return target, target
    end
    return "(" .. target .. ")&(" .. Apl.Uncomment(own) .. ")", target
end

-- `text`'s tokens with `test( word, token, i, tokens )`: the first that passes
local function find(text, test)
    local tokens = Apl.Condition.Tokenize(text)
    for i, t in ipairs(tokens) do
        if test(text:sub(t.from, t.to), t, i, tokens) then
            return t
        end
    end
end

local COMPARE = { ["<"] = true, ["<="] = true, [">"] = true, [">="] = true, ["="] = true, ["!="] = true }

-- What the editors say of an entry's Target Condition (text form) beyond the check of its text: that it does nothing, that
-- the engine does not read it, that the entry never swaps, or that a health number falls between two steps; {}: nothing.
-- `swap( entry )`: what bars a swap (a name; false: the ability itself; true: the engine does not read the Target
-- Condition, as Condition.TargetText's "unread"; nil: nothing), as TargetIf.Barred; nil: the caller cannot say.
function Apl.TargetIssues(entry, swap)
    local out, _, target = {}, Apl.ConditionOf(entry)
    local function add(code, key, args, at)
        out[#out + 1] =
            { severity = "warning", code = code, key = key, args = args, from = at and at.from, to = at and at.to }
    end
    if not target then
        local why = select(2, Apl.Condition.TargetText(Apl.Uncomment(entry.target_if or "")))
        if why then
            add(why == "unread" and "target_unread" or "no_compare", "target_if")
        end
        return out
    end
    local barred = swap and swap(entry)
    if barred == true then
        add("target_unread", "target_if")
    elseif barred == false then
        add("never_swaps", "action")
    elseif barred then
        local own = find(target, function(word)
            return word == barred
        end)
        add("never_swaps_for", own and "target_if" or "criteria", { name = barred })
    end
    if barred ~= nil then
        return out
    end
    local others = Apl.Condition.NAMES.target.others
    for _, key in ipairs({ "target_if", "criteria" }) do
        local text = Apl.Uncomment(entry[key] or "", true)
        local at = find(text, function(word, t, i, tokens)
            if t.kind ~= "number" or tonumber(word) % 5 == 0 then
                return false
            end
            for side = -1, 1, 2 do
                local op, name = tokens[i + side], tokens[i + 2 * side]
                if
                    name
                    and COMPARE[op.op]
                    and others[text:sub(name.from, name.to):match("^target%.(.+)$")] == "health"
                then
                    return true
                end
            end
        end)
        if at then
            add("health_step", key, nil, at)
        end
    end
    return out
end

-- An entry type's fields: the keys with a section that apply to it, by section, then by key (a caller that shows labels
-- sorts by them: the words are AplDocs.lua's). A read-only type has only its Enabled and its conditions. A new list on each call.
local SECTION = { action = 1, conditions = 2, modifiers = 3, display = 4 }
function Apl.FieldsFor(typeKey)
    local t = TYPE[typeKey] or TYPE.other
    if t.readOnly then
        return { "criteria", "enabled" }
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

-- Whether an entry's Target Condition stands for its Conditions on import: it has none, and names no ability, so there is
-- no enemy to pick.
local function lone(entry)
    return entry.target_if and not entry.criteria and not Apl.KEYS.target_if.types[Apl.TypeOf(entry)]
end

-- The values' clean-up after the split: SimC's first: off target_if (it means the same; min: and max: stay in the text),
-- numbers, the focus tier, movement, target_if as the criteria (lone), cancel_if as interrupt_if. Returns a note `{ code = "focus", value = <text> }` for a focus
-- that is no tier (the importer words it), else nil. An editor's toggles may be true / false: they become what the
-- options store (1, or the row's `off`), and Check Movement stays off when off. The compiler takes no Lua boolean. The
-- words true / false in a line's text mean the same (L2462). A moving= with no number is no option: no Check Movement.
local WORDS_01 = { ["true"] = "1", ["false"] = "0" }
local WORDS = { ["true"] = true, ["false"] = false }
-- a toggle kept as text (only_cwc, which may hold a condition): the options show it on for the number 1 only
local WORDS_FLAG = { ["true"] = true, ["false"] = false, ["1"] = true, ["0"] = false }
function Apl.Normalize(result)
    local note

    if result.target_if then
        result.target_if = result.target_if:gsub("^%s*first:%s*", "") -- Condition.WithoutFirst's: this file loads alone too
    end

    for _, key in ipairs(ZERO_ONE) do
        result[key] = WORDS_01[result[key]] or result[key]
    end
    for _, key in ipairs(TOGGLES) do
        local row = Apl.KEYS[key]
        local words = row.store == "number" and WORDS or row.flag and WORDS_FLAG
        if words and words[result[key]] ~= nil then
            result[key] = words[result[key]]
        end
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
        result.moving = tonumber(result.moving)
        if result.moving then
            result.enable_moving = result.enable_moving ~= false
        end
    end

    if lone(result) then
        result.criteria = result.target_if:gsub("min:%s*", ""):gsub("max:%s*", "")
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

-- `| |` in line text is one or, as the compiler joins it (read, each `|` is doubled: `|| ||`)
function Apl.JoinPipes(s)
    return (s:gsub("|[| ]*|", function(run)
        return run:find(" ", 1, true) and "||" or run
    end))
end

-- `| |` joined, and SimC's `%` (division) and `%%` (modulo) as the engine's `/` and `%`, as the importer's Sanitize has
-- them; the percent back again
local function readOperators(s)
    return (Apl.JoinPipes(s):gsub("%% *%%", "\7"):gsub("%%", "/"):gsub("\7", "%%"))
end
local function doublePercent(s)
    return (s:gsub("%%", "%%%%"))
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
            result.action = str:gsub('"', ""):trim()
            if result.action == "" then
                result.action = nil
            end
        else
            local key, value = Apl.ReadOption(str)
            if key and value then
                if Apl.KEYS[key] and Apl.KEYS[key].form == "condition" then
                    value = Apl.OutsideQuotes(value, readOperators)
                end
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
    text = Apl.CutComments(Apl.HideQuoted(text))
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
    -- Pipe adds one `|` to a run and makes 2 of each 3: a stored run reads as the shortest one that comes to it
    return (v:gsub("|+", function(run)
        return ("|"):rep(math.max(1, math.floor((3 * #run - 3) / 2)))
    end))
end

function Apl.ToStored(key, v)
    if type(v) ~= "string" or (Apl.KEYS[key] and Apl.KEYS[key].form == "caption") then
        return v
    end
    return (Apl.Pipe(v .. "\n"):sub(1, -2))
end

-- Text form to what a box of the player's own words shows, each `|` as it was typed, and back: text form has a typed `||` as
-- `||||` (ToText), so that it is stored as the options' own box stored it.
function Apl.ToBox(key, v)
    local stored = Apl.ToStored(key, v)
    return Apl.KEYS[key].form == "caption" and stored or (stored:gsub("||", "|"))
end

function Apl.FromBox(key, s)
    return Apl.KEYS[key].form == "caption" and s or Apl.ToText(key, (s:gsub("|", "||")))
end

-- a value in line form: text form without its comments (a line has no line breaks to end one), a line break (the
-- condition fields are multi-line) as one space, a condition's `%` doubled, a caption's or description's commas as `;`;
-- true / false as 1 / 0. A text value that would split the line (`seq`: a sequence line, which splits at a colon too)
-- or not read back is written in quotes.
local function lineValue(key, v, seq)
    if v == true then
        return "1"
    elseif v == false then
        return "0"
    end
    local row = Apl.KEYS[key]
    if not TEXT[key] and type(v) == "string" then
        v = v:gsub(
            "|[| ]*|",
            function(run) -- `| |` is one or, `|| ||` two (an error): the text says which without the space
                return (run:gsub(" ", ""))
            end
        )
    end
    v = tostring(Apl.ToText(key, v))
    if not TEXT[key] then
        v = Apl.Uncomment(v):gsub("\r?\n", " ")
        return row and row.form == "condition" and Apl.OutsideQuotes(v, doublePercent) or v
    end
    v = v:gsub("\r?\n", " ")
    local bare = v:gsub("%b()", "") -- a comma or colon in a closed pair splits nothing
    if
        bare:find("[()]")
        or v:find('^%s*"')
        or seq and v:find(":", 1, true) -- in brackets too: a comment's end is sought from colon to colon (CutComments)
        or row.form and v:find(";", 1, true)
        or not row.form and bare:find(",", 1, true)
    then
        return '"' .. v:gsub('"', '""') .. '"'
    end
    return row.form and v:gsub(",", ";") or v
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
-- (the "+" button's new line is { {} }, Options.lua newActionBtn), nor what a line of another action left behind when its
-- action was changed (members, a name= beside the action's own name key). `seq`: `e` is a sequence's member.
function Apl.LineText(e, seq)
    local nameKey = Apl.NAMES[e.action]
    local steps = Apl.SEQUENCE[e.action] and e.steps
    seq = seq or steps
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
            and not (nameKey and k == "name")
            and k ~= "enable_moving"
            and not (k == "cancel_if" and not e.interrupt_if) -- the engine reads none; Import would make it interrupt_if
            and type(v) ~= "table"
            and not (k == "enabled" and v == true)
        then
            insert(keys, k)
        end
    end
    sort(keys, keyOrder)
    for _, k in ipairs(keys) do
        s = s .. "," .. (Apl.KEYS[k] and Apl.KEYS[k].text or k) .. "=" .. lineValue(k, e[k], seq)
    end
    -- the importer would read this target_if as the condition: the empty one says it is not
    if lone(e) then
        s = s .. ",if="
    end

    for _, m in ipairs(steps or {}) do
        s = s .. ":" .. Apl.LineText(m, true)
    end
    return s
end

-- Action lists as their text: `order` names the lists in order, else default first and the others by name; each
-- list's first line `actions[.list]=`, the rest `+=/`. `above` (nil: none): { [an entry] = the lines that stand over its own }.
function Apl.Unparse(lists, order, above)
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
            if above and above[e] then
                insert(out, above[e])
            end
            insert(out, head .. (i == 1 and "=" or "+=/") .. Apl.LineText(e))
        end
    end
    return concat(out, "\n") .. "\n"
end
