-- Engine/Schema/AplCondition.lua: a condition's tokens and its tree (L2409, code design 2.3, 3.1, 3.4, 3.5; research
-- section 19; lane C2). Pure, like Apl.lua: it names nothing outside itself, reads no key row, state, locale or frame,
-- and never calls the compiler. The compiler (Engine/Sim/Scripts.lua) is the judge of what a text means; the specs hold
-- this file to it (tests/Forever/apl_condition_spec.lua). It asks this file one thing, as it loads a text with `<?` or `>?`:
-- Condition.WriteCalls, so those two have one reading.
--
-- Text here is text form (Apl.lua's header: a single `|`; the stored `||` reads the same). from / to are byte positions.
--   Token = { kind = "name" | "number" | "string" | "op" | "open" | "close" | "comma" | "space" | "unknown", from, to,
--             op,           an op's symbol as OPERATORS has it (`||` is "|", `and` is "&")
--             parts = { { from, to, role = "namespace" | "object" | "field" } } }     a dotted name only
--   Tree  = { text, root = Group, nextId }
--   Group = { id, kind = "group", any (true: Any of, `|`; false: All of, `&`), negated, implied (from operator order: it
--             writes no brackets), items, from, to, dirty }
--   Check = { id, kind = "check", negated, key, name = { namespace, object, field }, op, value, raw, quirk, from, to, dirty }
--     key         the left side when it is one name; op nil: that name alone (a yes/no check, or one value)
--     op, value   a comparison and its right side as text; or + - * / % <? >? with one operand on its right
--     raw         the text of a check with no such shape (^, @, ==, arithmetic on the left, a number); then no key, op, value
--     quirk       "not_bracket": `!(x)>y`, which the compiler reads as (not x)>y; "not_compare": `!x>y`, which it reads
--                 so when x is no number as the priority loads (a yes/no, a setting, a variable; not `!time>y`); negated is what
--                 the author meant, and a changed check is written `!(x>y)`, which the compiler reads as that
--   Issue = { severity = "error" | "warning", code, args, from, to, id (its node), fix (an Apply kind that repairs it) }
-- A node that is not dirty renders as its own slice of Tree.text, so an untouched condition comes back byte for byte.
-- Ids are never used twice in one tree and its edits. A tree is always valid text: Parse returns none for a text with an
-- error, and Apply refuses a check that has one.

local _, ns = ...

local insert, sort, concat = table.insert, table.sort, table.concat

local Condition = {}
ns.Apl = ns.Apl or {}
ns.Apl.Condition = Condition

-- Loosest first; a higher level binds tighter, and equal levels read left to right. result: what it makes. prefix: it
-- stands before its operand and takes everything up to the next `&` or `|` (but see a check's quirk).
-- compare: a check splits at it. alias: other spellings the compiler reads as it. right: the level its right side starts
-- at, when that is not the next one. `<?` and `>?` take the whole calculation on their left and one operand on their
-- right: a-b<?c+d is max(a-b,c)+d.
Condition.OPERATORS = {
    { symbol = "|", level = 1, result = "bool", alias = { "||", "or" } },
    { symbol = "&", level = 2, result = "bool", alias = { "and" } },
    { symbol = "!", level = 3, result = "bool", prefix = true, alias = { "not" } },
    { symbol = "^", level = 4, result = "bool" }, -- one of the two, not both
    { symbol = "=", level = 4, result = "bool", compare = true },
    { symbol = "==", level = 4, result = "bool" }, -- not `=`: the compiler reads both sides as yes/no ("double_equals")
    { symbol = "!=", level = 4, result = "bool", compare = true, alias = { "~=" } },
    { symbol = "<", level = 4, result = "bool", compare = true },
    { symbol = "<=", level = 4, result = "bool", compare = true },
    { symbol = ">", level = 4, result = "bool", compare = true },
    { symbol = ">=", level = 4, result = "bool", compare = true },
    { symbol = "+", level = 5, result = "number" },
    { symbol = "-", level = 5, result = "number" },
    { symbol = "*", level = 6, result = "number" },
    { symbol = "/", level = 6, result = "number" },
    { symbol = "%", level = 6, result = "number" }, -- the remainder
    { symbol = "<?", level = 5, right = 7, result = "number" }, -- the larger of the two
    { symbol = ">?", level = 5, right = 7, result = "number" }, -- the smaller of the two
    { symbol = "@", level = 3, result = "number", prefix = true }, -- the absolute value
}
local OP, SYMBOL = {}, {}
for _, row in ipairs(Condition.OPERATORS) do
    OP[row.symbol], SYMBOL[row.symbol] = row, row.symbol
    for _, a in ipairs(row.alias or {}) do
        SYMBOL[a] = row.symbol
    end
end

-- What a name can be, as the engine's state has it (Engine/Sim/State.lua; apl_condition_spec.lua reads every row in a
-- booted state). A row: object, the kind of thing its second part names (looked up through `names`); index, a number comes
-- before that; fields, what its last part can be, each with its type; more, { [pattern] = type } for fields beside those;
-- type, what the name is without a field. fraction: a number that is rarely whole. Shapes only: which abilities, auras or
-- resources exist is the caller's. The player has no row: his health is `health`, his power the resource's name.
local BOOL, NUMBER, COUNT = { type = "bool" }, { type = "number" }, { type = "count" }
local SECONDS, PERCENT, FRACTION = { type = "seconds" }, { type = "percent" }, { type = "number", fraction = true }
local TEXT = { type = "text" }
local function with(fields, more)
    local out = {}
    for _, t in ipairs({ fields, more }) do
        for k, v in pairs(t) do
            out[k] = v
        end
    end
    return out
end
local AURA = {
    up = BOOL,
    down = BOOL,
    ticking = BOOL,
    refreshable = BOOL,
    at_max_stacks = BOOL,
    react = COUNT,
    count = COUNT,
    stack = COUNT,
    stacks = COUNT,
    max_stack = COUNT,
    max_stacks = COUNT,
    stack_pct = PERCENT,
    value = NUMBER,
    stack_value = NUMBER,
    remains = SECONDS,
    duration = SECONDS,
    time_to_refresh = SECONDS,
    tick_time = SECONDS,
    tick_time_remains = SECONDS,
    ticks = FRACTION,
    ticks_remain = FRACTION,
}
local BUFF = with(AURA, {
    mine = BOOL,
    icd_ready = BOOL,
    icd_remains = SECONDS,
    cooldown_remains = SECONDS,
    last_trigger = SECONDS,
    last_expire = SECONDS,
})
local DEBUFF = with(AURA, { apply_duration = SECONDS, pmultiplier = FRACTION })
local COOLDOWN = {
    recharge_time = SECONDS,
    full_recharge_time = SECONDS,
    time_to_max_charges = SECONDS,
    charges = COUNT,
    max_charges = COUNT,
    charges_fractional = FRACTION,
}
Condition.NAMES = {
    buff = { object = "aura", fields = BUFF },
    debuff = { object = "aura", fields = DEBUFF },
    dot = { object = "aura", fields = DEBUFF },
    active_dot = { object = "aura", type = "count" },
    cooldown = {
        object = "ability",
        fields = with(COOLDOWN, {
            ready = BOOL,
            up = BOOL,
            remains = SECONDS,
            remains_expected = SECONDS,
            remains_guess = SECONDS,
            duration = SECONDS,
            duration_expected = SECONDS,
            duration_guess = SECONDS,
            recharge = SECONDS,
            charges_max = COUNT,
        }),
    },
    action = {
        object = "ability",
        fields = with(COOLDOWN, {
            enabled = BOOL,
            known = BOOL,
            disabled = BOOL,
            ready = BOOL,
            in_range = BOOL,
            in_flight = BOOL,
            executing = BOOL,
            channeling = BOOL,
            cooldown_react = BOOL,
            ticking = BOOL,
            cost = NUMBER,
            cast_regen = NUMBER,
            damage = NUMBER,
            crit_pct_current = PERCENT,
            cast = SECONDS,
            cast_time = SECONDS,
            execute_time = SECONDS,
            execute_remains = SECONDS,
            channel_remains = SECONDS,
            travel_time = SECONDS,
            in_flight_remains = SECONDS,
            remains = SECONDS,
            gcd = SECONDS,
            cooldown = SECONDS,
            ready_time = SECONDS,
            usable_in = SECONDS,
            time_since = SECONDS,
            last_used = SECONDS,
            -- these three raise where the ability has no aura (State.lua mt_default_action)
            ticks = FRACTION,
            ticks_remain = FRACTION,
            tick_time = SECONDS,
        }),
    },
    talent = { object = "talent", fields = { enabled = BOOL, rank = COUNT } },
    settings = { object = "setting" }, -- typed by the setting
    variable = { object = "variable" }, -- a number or a yes/no, as the priority sets it
    toggle = { object = "toggle", type = "bool" },
    window = {
        object = "window",
        fields = { up = BOOL, down = BOOL, done = BOOL, remains = SECONDS, elapsed = SECONDS, step = COUNT },
        more = { ["^next%.[%w_]+$"] = BOOL },
    },
    prev = { object = "ability", index = true, type = "bool" },
    prev_gcd = { object = "ability", index = true, type = "bool" },
    prev_off_gcd = { object = "ability", index = true, type = "bool" },
    target = {
        fields = {
            exists = BOOL,
            in_range = BOOL,
            casting = BOOL,
            moving = BOOL,
            ttd_known = BOOL,
            is_targeting_player = BOOL,
            is_boss = BOOL,
            is_add = BOOL,
            is_dead = BOOL,
            is_dummy = BOOL,
            is_player = BOOL,
            is_friendly = BOOL,
            is_in_party = BOOL,
            is_in_raid = BOOL,
            is_demon = BOOL,
            is_undead = BOOL,
            creature_type = TEXT,
            class = TEXT,
            level = COUNT,
            adds = COUNT,
            npcid = NUMBER,
            distance = FRACTION,
            minR = NUMBER,
            maxR = NUMBER,
            time_to_die = SECONDS,
            real_ttd = SECONDS,
            true_ttd = SECONDS,
            ["health.pct"] = PERCENT,
            ["health.percent"] = PERCENT,
            ["health.current"] = NUMBER,
            ["health.max"] = NUMBER,
            health_pct = PERCENT,
            health_percent = PERCENT,
            health_current = NUMBER,
            health_max = NUMBER,
        },
        more = {
            ["^within%d+$"] = BOOL,
            ["^outside%d+$"] = BOOL,
            ["^range%d+to%d+$"] = BOOL,
            ["^time_to_pct_%d+$"] = SECONDS,
            ["^debuff%.[%w_]+%.[%w_]+$"] = { type = "unknown" }, -- the target's auras, SimC's interrupt line
        },
    },
    pet = {
        fields = {
            up = BOOL,
            exists = BOOL,
            active = BOOL,
            alive = BOOL,
            dead = BOOL,
            health_pct = PERCENT,
            health_percent = PERCENT,
            mana = NUMBER,
            rage = NUMBER,
            focus = NUMBER,
            energy = NUMBER,
        },
        more = { -- one pet by its name
            ["^[%w_]+%.up$"] = BOOL,
            ["^[%w_]+%.active$"] = BOOL,
            ["^[%w_]+%.alive$"] = BOOL,
            ["^[%w_]+%.exists$"] = BOOL,
            ["^[%w_]+%.down$"] = BOOL,
            ["^[%w_]+%.remains$"] = SECONDS,
            ["^[%w_]+%.count$"] = COUNT,
        },
    },
    gcd = {
        type = "seconds", -- alone its max, as compiled
        fields = { max = SECONDS, duration = SECONDS, remains = SECONDS },
        more = { ["^%l+$"] = SECONDS }, -- one field shares an ability's name, which core never writes; a typo passes too
    },
    active_enemies = { type = "count" },
    time = { type = "seconds" },
    fight_remains = { type = "seconds" },
    fight_remains_known = { type = "bool" },
    moving = { type = "bool" },
}
-- a resource's fields (its name is the caller's: names.get( "resource", name ))
Condition.RESOURCE = {
    current = NUMBER,
    lo = NUMBER,
    hi = NUMBER,
    max = NUMBER,
    deficit = NUMBER,
    regen = FRACTION,
    pct = PERCENT,
    pct_lo = PERCENT,
    percent = PERCENT,
    deficit_pct = PERCENT,
    pct_hi = PERCENT,
    known = BOOL,
    time_to_max = SECONDS,
}
local TIME_TO = "^time_to_%d+$" -- a resource's field too: the seconds to that amount

-- Tokens

-- a dotted name's end from `pos`: words and dots, a `[...]`, a `(...)` after a dot
local function nameEnd(text, pos)
    local to = pos - 1
    while true do
        local _, e = text:find("^[%w_%.]+", to + 1)
        if not e then
            _, e = text:find("^%b[]", to + 1)
        end
        if not e and text:sub(to, to) == "." then
            _, e = text:find("^%b()", to + 1)
        end
        if not e then
            return to
        end
        to = e
    end
end

-- a dotted name's segments with their roles (the tooltip zones and the check's name)
local function nameParts(text, from, to)
    local s = text:sub(from, to)
    local dot = s:find(".", 1, true)
    if not dot then
        return nil
    end
    local parts = { { from = from, to = from + dot - 2, role = "namespace" } }
    local row = Condition.NAMES[s:sub(1, dot - 1)]
    local at = dot + 1
    if row and row.index then
        at = s:match("^%d+%.()", at) or at
    end
    if row and row.object then
        local stop = (s:find(".", at, true) or #s + 1) - 1
        insert(parts, { from = from + at - 1, to = from + stop - 1, role = "object" })
        at = stop + 2
    end
    if at <= #s then
        insert(parts, { from = from + at - 1, to = to, role = "field" })
    end
    return parts
end

function Condition.Tokenize(text)
    local out, pos = {}, 1
    -- the compiler drops a comment on the first line
    local _, comment = text:find("^%s*%-%-[^\n]*\n")
    if comment then
        out[1], pos = { kind = "space", from = 1, to = comment }, comment + 1
    end
    while pos <= #text do
        local c = text:sub(pos, pos)
        local token = { kind = "unknown", from = pos, to = pos }
        local _, e = text:find("^%s+", pos)
        if e then
            token.kind, token.to = "space", e
        elseif c:find("[%a_]") then
            token.to = nameEnd(text, pos)
            local s = text:sub(pos, token.to)
            if SYMBOL[s] then
                token.kind, token.op = "op", SYMBOL[s]
            elseif s:find("%.%.") or s:find("%.$") or s:find("%.%d+[%a_]") and not s:find("hand%.%d") then
                token.kind = "unknown" -- Lua has no such name; the compiler makes one only of a hand's `.2h`
            else
                token.kind, token.parts = "name", nameParts(text, pos, token.to)
            end
        elseif c:find("[%d%.]") then
            _, token.to = text:find("^[%w_%.]+", pos)
            if tonumber(text:sub(pos, token.to)) then
                token.kind = "number"
            end
        elseif c == "'" or c == '"' then
            _, e = text:find("^" .. c .. "[^" .. c .. "\n]*" .. c, pos)
            if e then
                token.kind, token.to = "string", e
            end
        elseif c == "(" or c == ")" or c == "," then
            token.kind = c == "(" and "open" or c == ")" and "close" or "comma"
        elseif text:find("^%-%s*%-", pos) then
            _, token.to = text:find("^%-%s*%-", pos) -- Lua reads a comment (the compiler drops the space)
        else
            -- as the compiler has them: `< =` is `<=`, `>==` is `>=`
            _, e = text:find("^[<>]%s*%?", pos)
            if not e then
                _, e = text:find("^[<>=!~][%s=]*=", pos)
            end
            if not e then
                _, e = text:find("^|%s*|", pos)
            end
            if not e then
                _, e = text:find("^[\128-\255]+", pos) -- never half a character
            end
            token.to = e or pos
            local s = text:sub(pos, token.to):gsub("%s", "")
            token.op = SYMBOL[s] or SYMBOL[(s:gsub("([<>!~])=+$", "%1="))]
            token.kind = token.op and "op" or "unknown"
        end
        insert(out, token)
        pos = token.to + 1
    end
    return out
end

-- Expressions: one walk over a run of tokens (no spaces) finds what stands where an operand or an operator should, and
-- what the run makes: { kind = "bool" | "number" | "unknown", whole (true, false or nil: not known), value (a constant),
-- name (its one name), text (true: it is a text) }.

local function issue(list, severity, code, from, to, args)
    local i = { severity = severity, code = code, from = from, to = to, args = args or {} }
    insert(list, i)
    return i
end

-- p: { text, tokens, match (each open bracket's close), at, last, issues, resolve, names, ops }. An error stops the walk.
local function missing(p)
    local t = p.tokens[p.at]
    if t then
        issue(p.issues, "error", "missing_check", t.from, t.to, { before = p.text:sub(t.from, t.to) })
    else
        issue(p.issues, "error", "missing_end", #p.text, #p.text)
    end
    p.failed = true
    return { kind = "unknown" }
end

local function calculate(op, a, b)
    if op == "+" then
        return a + b
    elseif op == "-" then
        return a - b
    elseif op == "*" then
        return a * b
    elseif op == "/" and b ~= 0 then
        return a / b
    elseif op == "%" and b ~= 0 then
        return a % b
    end
end

local function whole(op, a, b)
    if op == "/" or a.whole == nil or b.whole == nil then
        return nil
    end
    return a.whole and b.whole
end

local WHOLE_CALL = { floor = true, ceil = true }
local NUMBER_CALL = { floor = true, ceil = true, min = true, max = true, abs = true }

-- the last token of the operand at token k: a word, a call, a bracket, with a minus before it
local function operandEnd(p, k)
    while p.tokens[k] and p.tokens[k].op == "-" do
        k = k + 1
    end
    return p.match[k] or p.match[k + 1] and p.tokens[k].kind == "name" and p.match[k + 1] or k
end

-- a row's field: { type }, or nil
local function fieldOf(row, field)
    local f = row.fields and row.fields[field]
    for pattern, t in pairs(row.more or {}) do
        f = f or field:find(pattern) and t
    end
    return f or nil
end

-- a name's type through NAMES and the caller's lookup names.get( kind, key ) (nil: no lookup, and nothing is unknown)
local function resolver(names)
    return function(p, t)
        local s = p.text:sub(t.from, t.to)
        insert(p.names, { text = s, token = t })
        local got = { kind = "unknown", name = s }
        local function has(f)
            got.text = f and f.type == "text" or nil
            if f and f.type and f.type ~= "unknown" and not got.text then
                got.kind = f.type == "bool" and "bool" or "number"
                got.whole = f.type == "count" or nil
                if f.fraction or f.type == "seconds" or f.type == "percent" then
                    got.whole = false
                end
            end
            return got
        end
        local function unknown(part, kind)
            if names then
                issue(p.issues, "warning", "unknown_name", part.from, part.to, {
                    name = p.text:sub(part.from, part.to),
                    part = part.role or "namespace",
                    kind = kind,
                })
            end
            return got
        end
        if s == "true" or s == "false" then
            got.kind = "bool"
            return got
        end
        local part = {}
        for _, x in ipairs(t.parts or {}) do
            part[x.role] = x
        end
        local ns1 = s:match("^[%w_]+")
        local field = part.field and p.text:sub(part.field.from, part.field.to)
        local row = Condition.NAMES[ns1]
        if row and row.object then
            local object = part.object and p.text:sub(part.object.from, part.object.to)
            local item = names and object and names.get(row.object, object)
            if names and not item then
                return unknown(part.object or t, row.object)
            elseif not field then
                return has(row.type and row or item)
            end
            local f = fieldOf(row, field) or item and item.fields and item.fields[field]
            return f and has(f) or (row.fields or item) and unknown(part.field) or got
        elseif row then
            local f = not field and row or fieldOf(row, field)
            return f and has(f) or unknown(part.field)
        elseif not names then
            return got
        end
        if names.get("resource", ns1) then
            local f = Condition.RESOURCE[field or "current"] or field:find(TIME_TO) and SECONDS
            return f and has(f) or unknown(part.field)
        end
        local scalar = names.get("scalar", s)
        if scalar then
            return has(scalar)
        end
        local item = names.get("table", ns1)
        if not item then
            return unknown(part.namespace or t)
        elseif field and item.fields and not item.fields[field] then
            return unknown(part.field)
        end
        return has(field and item.fields and item.fields[field] or not field and item or nil)
    end
end

-- whether token k is a number as the priority loads, by the contract alone: the compiler wraps the others in safenum()
local function isNumber(p, k)
    local t = p.tokens[k]
    return t.kind == "number"
        or t.kind == "name" and resolver()({ text = p.text, names = {}, issues = {} }, t).kind == "number"
end

-- how the compiler misreads a `!` before token k, if it can: a bracket with any operator after it, or a word with a
-- calculation or an order comparison after it. It reads a word right that is a number when the priority loads; a yes/no,
-- a setting or a variable may not be.
local NO_ORDER = { ["="] = true, ["!="] = true, ["=="] = true }
local function notQuirk(p, k)
    local after = p.tokens[operandEnd(p, k) + 1]
    if not after or not OP[after.op] or OP[after.op].level <= 3 then
        return nil
    elseif p.match[k] then
        return "not_bracket"
    end
    if p.tokens[k].kind == "name" and after.op ~= "^" and p.match[k + 1] == nil and isNumber(p, k) then
        return nil
    end
    while after and after.op == "^" do -- a^b is one operand to the compiler
        k = operandEnd(p, k) + 2
        after = p.tokens[operandEnd(p, k) + 1]
    end
    return after and OP[after.op] and OP[after.op].level > 3 and not NO_ORDER[after.op] and "not_compare" or nil
end

local expression

local function operand(p)
    local t = p.tokens[p.at]
    if not t or t.kind == "close" or t.kind == "comma" then
        return missing(p)
    end
    local at = p.at
    p.at = at + 1
    if t.op == "!" or t.op == "@" then
        local close = p.match[at + 1]
        local word = p.text:sub(t.from, t.to)
        local quirk = word == "!" and notQuirk(p, at + 1)
        if quirk then
            issue(p.issues, "warning", quirk, t.from, p.tokens[operandEnd(p, at + 1)].to)
        end
        if word == "not" then
            -- Lua's `not` takes one operand, and `!` the whole comparison; the compiler reads `not` as either, by its
            -- spaces, so only a `not` where both mean the same is read
            operand(p)
            local x = p.tokens[p.at]
            if not p.failed and x and OP[x.op] and OP[x.op].level > 3 then
                issue(p.issues, "error", "word_not", t.from, t.to)
                p.failed = true
            end
        elseif t.op == "@" and close then
            operand(p) -- @( x ) takes the bracket alone
        else
            expression(p, t.op == "@" and 5 or 4)
            local x = p.tokens[p.at]
            if p.failed or not x then -- nothing after it
            elseif t.op == "@" and OP[x.op] and OP[x.op].level == 4 or not close and x.kind == "comma" then
                -- the compiler takes the comma of min( !a, b ) into the `!`, and all of @a>2 into the abs()
                issue(p.issues, "error", "missing_brackets", t.from, t.to, { text = word })
                p.failed = true
            end
        end
        return { kind = OP[t.op].result }
    elseif t.op == "-" then
        local v = operand(p)
        return { kind = "number", whole = v.whole, value = v.value and -v.value }
    elseif t.kind == "number" then
        local v = tonumber(p.text:sub(t.from, t.to))
        return { kind = "number", whole = v % 1 == 0, value = v }
    elseif t.kind == "string" then
        return { kind = "unknown", text = true }
    elseif t.kind == "open" then
        local v = expression(p, 1)
        if not p.failed and p.at ~= p.match[at] then
            local x = p.tokens[p.at]
            issue(p.issues, "error", "missing_operator", x.from, x.to, { text = p.text:sub(x.from, x.to) })
            p.failed = true
        end
        p.at = p.match[at] + 1
        return v
    elseif t.kind == "name" then
        local close = p.match[p.at]
        if not close then
            return p.resolve and p.resolve(p, t) or { kind = "unknown" }
        end
        p.at = p.at + 1
        while not p.failed and p.at < close do -- a call's arguments
            expression(p, 1)
            if not p.failed and p.at < close then
                local x = p.tokens[p.at]
                if x.kind ~= "comma" then
                    issue(p.issues, "error", "missing_operator", x.from, x.to, { text = p.text:sub(x.from, x.to) })
                    p.failed = true
                end
                p.at = p.at + 1
                if not p.failed and p.at == close then
                    missing(p)
                end
            end
        end
        p.at = close + 1
        local f = p.text:sub(t.from, t.to)
        return { kind = NUMBER_CALL[f] and "number" or "unknown", whole = WHOLE_CALL[f] }
    end
    p.at = at
    return missing(p)
end

expression = function(p, level)
    local from = p.at
    local compared -- the run has a comparison: Lua cannot put its yes/no in order (`a>b>c`)
    local a = operand(p)
    while not p.failed and p.at <= p.last do
        local t = p.tokens[p.at]
        if t.kind == "close" or t.kind == "comma" then
            break
        end
        local row = OP[t.op]
        if not row or row.prefix then
            issue(p.issues, "error", "missing_operator", t.from, t.to, { text = p.text:sub(t.from, t.to) })
            p.failed = true
            break
        elseif row.level < level then
            break
        end
        if row.symbol == "==" then
            issue(p.issues, "warning", "double_equals", t.from, t.to)
        end
        local order = row.compare and not NO_ORDER[row.symbol]
        if order and compared then
            issue(p.issues, "error", "missing_brackets", t.from, t.to, { text = p.text:sub(t.from, t.to) })
            p.failed = true
            break
        end
        compared = compared or row.level == 4 and row.symbol ~= "^"
        local at = p.at
        p.at = at + 1
        local b = expression(p, row.right or row.level + 1)
        -- a text is never equal to a number, and is 0 in an order or a calculation
        local needs = row.result == "number" or order
        if p.resolve and a.text and (needs or row.compare and b.kind == "number") then
            issue(p.issues, "warning", "not_number", p.tokens[from].from, p.tokens[at - 1].to)
        end
        if p.resolve and b.text and (needs or row.compare and a.kind == "number") then
            issue(p.issues, "warning", "not_number", p.tokens[at + 1].from, p.tokens[p.at - 1].to)
        end
        if row.right and p.calls then
            insert(p.calls, { from, at, p.at - 1 }) -- an inner one comes before the one it is in
        end
        if p.resolve and (row.symbol == "=" or row.symbol == "!=") then
            if a.kind == "bool" and b.kind == "number" or a.kind == "number" and b.kind == "bool" then
                issue(p.issues, "warning", "yes_no_equals", t.from, t.to) -- true==1 is no
            end
        end
        if row.result == "bool" then
            a = { kind = "bool" }
        else
            if p.ops then
                insert(p.ops, t)
            end
            a = {
                kind = "number",
                whole = whole(row.symbol, a, b),
                value = a.value and b.value and calculate(row.symbol, a.value, b.value),
            }
        end
    end
    return a
end

-- The tree

-- the tokens without the spaces and each open bracket's close; nil when one is unknown or a bracket has no partner
local function scan(text, issues)
    local tokens, match, open, errors = {}, {}, {}, 0
    for _, t in ipairs(Condition.Tokenize(text)) do
        if t.kind ~= "space" then
            insert(tokens, t)
            if t.kind == "unknown" then
                errors = errors + 1
                issue(issues, "error", "unknown_text", t.from, t.to, { text = text:sub(t.from, t.to) })
            elseif t.kind == "open" then
                insert(open, #tokens)
            elseif t.kind == "close" then
                if open[1] then
                    match[table.remove(open)] = #tokens
                else
                    errors = errors + 1
                    issue(issues, "error", "extra_close", t.from, t.to)
                end
            end
        end
    end
    for _, i in ipairs(open) do
        errors = errors + 1
        issue(issues, "error", "missing_close", tokens[i].from, tokens[i].to)
    end
    return errors == 0 and { text = text, tokens = tokens, match = match, at = 1, last = #tokens, issues = issues }
        or nil
end

-- a check from tokens i to j: one name, a name and a comparison or a single calculation, or its raw text
local function readCheck(p, i, j)
    local t, text = p.tokens, p.text
    local check = { kind = "check", negated = false }
    local first, at, compares, others, xors = nil, i, 0, t[i].op == "-" and 1 or 0, 0
    while at <= j do -- the operators outside brackets, up to a `!` or `@` that takes the rest
        local row = OP[t[at].op]
        if row and row.prefix then
            break
        elseif row and at > i then
            first = first or at
            xors = xors + (row.symbol == "^" and 1 or 0)
            if row.level == 4 then
                compares = compares + 1
            else
                others = others + 1
            end
        end
        at = (p.match[at] or at) + 1
    end
    local row = first and OP[t[first].op]
    local key = t[i].kind == "name" and (first or j + 1) == i + 1
    local right = (first or j) + 1 -- the right side is one operand: a word, a bracket or a call
    local one = right == j or p.match[right] == j or t[right] and t[right].kind == "name" and p.match[right + 1] == j
    if key and (not first or row.compare and compares == 1 or compares == 0 and others == 1 and one) then
        check.key = text:sub(t[i].from, t[i].to)
        check.name = {}
        for _, part in ipairs(t[i].parts or { { from = t[i].from, to = t[i].to, role = "namespace" } }) do
            check.name[part.role] = text:sub(part.from, part.to)
        end
        if first then
            check.op, check.value = row.symbol, text:sub(t[first + 1].from, t[j].to)
        end
    else
        check.raw = text:sub(t[i].from, t[j].to)
    end
    if xors > 0 and compares + others > xors then
        return check, "xor_mixed" -- by the brackets round them the compiler takes `^` before or after the others
    elseif others > 0 and compares == 0 and not (i == 1 and j == p.last) and p.match[i - 1] ~= j + 1 then
        return check, "number_as_yes" -- a calculation, not in a bracket of its own: 0 reads as yes
    end
    return check
end

-- tokens i to j split at `symbol` outside brackets, as { from, to } pairs
local function split(p, i, j, symbol)
    local out, from, at = {}, i, i
    while at <= j do
        if p.tokens[at].op == symbol then
            insert(out, { from, at - 1 })
            from = at + 1
        end
        at = (p.match[at] or at) + 1
    end
    insert(out, { from, j })
    return out
end

local level

-- one part of a level: `!` flips what follows it, a bracket pair alone is what it holds, anything else is a check
local function readPart(p, i, j)
    local t, node = p.tokens, nil
    if t[i].op == "!" then
        local quirk = t[i + 1].op ~= "!" and notQuirk(p, i + 1)
        if quirk then
            node = readCheck(p, i + 1, j)
            node.quirk = quirk
        else
            node = readPart(p, i + 1, j)
        end
        node.negated = not node.negated
    elseif p.match[i] == j then
        node = level(p, i + 1, j - 1)
    else
        local code
        node, code = readCheck(p, i, j)
        if code then
            issue(p.issues, "warning", code, t[i].from, t[j].to)
        end
    end
    node.from, node.to = t[i].from, t[j].to
    return node
end

local function group(p, any, i, j)
    return {
        kind = "group",
        any = any,
        negated = false,
        implied = false,
        items = {},
        from = p.tokens[i].from,
        to = p.tokens[j].to,
    }
end

level = function(p, i, j)
    local function all(from, to, implied)
        local parts = split(p, from, to, "&")
        if #parts == 1 then
            return readPart(p, from, to)
        end
        local g = group(p, false, from, to)
        g.implied = implied
        for _, part in ipairs(parts) do
            insert(g.items, readPart(p, part[1], part[2]))
        end
        return g
    end
    local parts = split(p, i, j, "|")
    if #parts == 1 then
        return all(i, j, false)
    end
    local g = group(p, true, i, j)
    for _, part in ipairs(parts) do
        insert(g.items, all(part[1], part[2], true))
    end
    return g
end

local function eachNode(node, fn, parent)
    fn(node, parent)
    for _, item in ipairs(node.items or {}) do
        eachNode(item, fn, node)
    end
end

local function number(tree, node)
    eachNode(node, function(n)
        n.id, tree.nextId = tree.nextId, tree.nextId + 1
    end)
end

-- each issue's node: the innermost one that holds its place. spans: each node's { from, to } in the text by id (nil: an
-- unchanged tree's own from and to)
local function place(issues, tree, spans)
    for _, i in ipairs(issues) do
        i.id = tree.root.id
        eachNode(tree.root, function(n) -- an outer node comes before the ones in it
            local from, to = n.from, n.to
            if spans then
                from, to = spans[n.id][1], spans[n.id][2]
            end
            if from <= i.from and i.to <= to then
                i.id = n.id
            end
        end)
    end
end

-- a quirk a node carries has a Fix; one inside a check's own text does not
local function offerFix(tree, issues)
    eachNode(tree.root, function(n)
        for _, i in ipairs(issues) do
            if n.quirk and not n.dirty and i.code == n.quirk and i.id == n.id then
                i.fix = "fix_not_bracket"
                break -- its own `!` comes first
            end
        end
    end)
end

-- the walk over a whole text: scan( )'s table, with the `calls` asked for, or nil when the text has an error
local function walk(text, issues, calls)
    local p = scan(text, issues)
    if p and p.last > 0 then
        p.calls = calls
        expression(p, 1)
        if not p.failed and p.at <= p.last then
            local x = p.tokens[p.at]
            issue(issues, "error", "missing_operator", x.from, x.to, { text = text:sub(x.from, x.to) })
            p.failed = true
        end
    end
    return p and not p.failed and p or nil
end

local CALL = { ["<?"] = "max", [">?"] = "min" }

-- `text` with each `a<?b` written max(a,b) and each `a>?b` min(a,b), innermost first: write( a ) gives a side's text. A text
-- with an error comes back as it is.
function Condition.WriteCalls(text, write)
    local calls = {}
    local p = walk(text, {}, calls)
    if not p then
        return text
    end
    local out = {} -- each token with the spaces after it
    for k, t in ipairs(p.tokens) do
        out[k] = text:sub(t.from, p.tokens[k + 1] and p.tokens[k + 1].from - 1 or #text)
    end
    for _, c in ipairs(calls) do
        local from, at, to = c[1], c[2], c[3]
        local a, b = concat(out, "", from, at - 1), concat(out, "", at + 1, to)
        out[from] = CALL[p.tokens[at].op] .. "(" .. write(a) .. "," .. write(b) .. ")" .. b:match("%s*$")
        for k = from + 1, to do
            out[k] = ""
        end
    end
    return concat(out)
end

-- A text's tree and its issues; no tree (nil) when the text has an error. The root is always a group: All of for one
-- check or none.
function Condition.Parse(text)
    local issues = {}
    local p = walk(text, issues)
    if not p then
        return nil, issues
    end
    local tree = { text = text, nextId = 1 }
    local root = p.last > 0 and level(p, 1, p.last)
    if not root or root.kind == "check" then
        root = { kind = "group", any = false, negated = false, implied = false, items = { root or nil } }
    end
    root.from, root.to = 1, #text
    tree.root = root
    number(tree, root)
    place(issues, tree)
    offerFix(tree, issues)
    return tree, issues
end

-- Writing

local function checkText(check)
    return check.raw or (check.key or "") .. (check.op or "") .. (check.value or "")
end

-- out: { n = the length so far, spans }. `flip`: a one-check group's Not folds into its check. `bare`: no brackets of its
-- own (the root).
local function write(tree, node, out, flip, bare)
    local from = out.n + 1
    local function put(s)
        insert(out, s)
        out.n = out.n + #s
    end
    local negated = node.negated ~= (flip or false)
    if not node.dirty and not flip then
        put(tree.text:sub(node.from, node.to))
        eachNode(node, function(n)
            out.spans[n.id] = { n.from - node.from + from, n.to - node.from + from }
        end)
        return
    elseif node.kind == "check" then
        local s = checkText(node)
        put(negated and ((node.raw or node.op) and "!(" .. s .. ")" or "!" .. s) or s)
    elseif #node.items == 1 and node.items[1].kind == "check" then
        write(tree, node.items[1], out, negated)
    elseif #node.items > 0 then
        local brackets = negated or not (bare or node.implied)
        put((negated and "!" or "") .. (brackets and "(" or ""))
        for i, item in ipairs(node.items) do
            if i > 1 then
                put(node.any and "|" or "&")
            end
            write(tree, item, out)
        end
        put(brackets and ")" or "")
    end
    out.spans[node.id] = { from, out.n }
end

local function render(tree, node)
    local out = { n = 0, spans = {} }
    write(tree, node, out, false, node == tree.root)
    return concat(out), out.spans
end

-- The tree's text, or one node's own text (with its Not) by its id. An untouched node is its own slice; a changed group
-- is written with the brackets the player made, an implied one with none.
function Condition.Render(tree, id)
    local node = tree.root
    if id then
        node = nil
        eachNode(tree.root, function(n)
            node = n.id == id and n or node
        end)
    end
    return node and (render(tree, node))
end

-- Edits

local function copy(v)
    if type(v) ~= "table" then
        return v
    end
    local out = {}
    for k, x in pairs(v) do
        out[k] = copy(x)
    end
    return out
end

-- After an edit: no empty group, no implied group inside one of its own type or round one item, and a group that holds a
-- single group is that group. Only changed groups can need it.
local function tidy(node, root)
    if node.kind ~= "group" or not node.dirty then
        return
    end
    local items = {}
    for _, item in ipairs(node.items) do
        tidy(item)
        if
            item.kind == "group" and (#item.items == 0 or item.implied and (item.any == node.any or #item.items == 1))
        then
            for _, inner in ipairs(item.items) do
                insert(items, inner)
            end
        else
            insert(items, item)
        end
    end
    node.items = items
    local only = #items == 1 and items[1].kind == "group" and items[1]
    if only then
        node.any, node.negated, node.items = only.any, node.negated ~= only.negated, only.items
        node.implied = not root and node.implied and only.implied
    end
end

-- An edit's check { key, op, value } or { raw } (its Not: `negated`) as a node: read as text, so a value that holds an
-- operator is what the compiler will make of it (several checks make a group). nil and the issues when it has an error.
local function newNode(tree, check)
    local read, issues = Condition.Parse(checkText(check))
    if not read then
        return nil, issues
    elseif #read.root.items == 0 then
        return nil, { { severity = "error", code = "missing_end", from = 1, to = 1, args = {} } }
    end
    local node = read.root
    if #node.items == 1 and node.items[1].kind == "check" then
        node = node.items[1]
    end
    node.negated = node.negated ~= (check.negated or false)
    eachNode(node, function(n)
        n.from, n.to, n.dirty, n.quirk = nil, nil, true, nil
    end)
    number(tree, node)
    return node
end

local function indexOf(parent, node)
    for i, item in ipairs(parent.items) do
        if item == node then
            return i
        end
    end
end

-- past either end is that end: Lua's own insert would leave a hole, and lose what is behind it
local function insertAt(items, index, node)
    local last = #items + 1
    insert(items, (not index or index > last) and last or index < 1 and 1 or index, node)
end

-- Each edit, on a copy of the tree: ( tree, op, node, parent, parents ) -> changed (false: nothing to do), issues. It
-- marks what it changed dirty; Apply does the parents and the tidy-up.
local EDITS = {}

-- { kind = "any", id, any }: All of / Any of
function EDITS.any(_, op, node)
    local any = op.any == true
    if node.kind ~= "group" or node.any == any then
        return false
    end
    node.any, node.implied = any, false
    return true
end

-- { kind = "not", id, negated }: Not on a group or a check
EDITS["not"] = function(_, op, node)
    local negated = op.negated == true
    if node.negated == negated then
        return false
    end
    node.negated = negated
    if node.kind == "group" then
        node.implied = false
    end
    return true
end

-- { kind = "edit", id, check }: a check's parts, all of them ({ key, op, value } or { raw }); its Not stays
function EDITS.edit(tree, op, node, parent)
    if node.kind ~= "check" then
        return false
    end
    local new, issues = newNode(tree, op.check)
    if not new then
        return false, issues
    end
    new.id, new.negated = node.id, new.negated ~= node.negated
    parent.items[indexOf(parent, node)] = new
    return true
end

-- { kind = "add_check", id = the group, index, check }
function EDITS.add_check(tree, op, node)
    if node.kind ~= "group" then
        return false
    end
    local new, issues = newNode(tree, op.check)
    if not new then
        return false, issues
    end
    insertAt(node.items, op.index, new)
    return true
end

-- { kind = "add_group", id = the group, index, check }: a group of the other type with one check
function EDITS.add_group(tree, op, node)
    if node.kind ~= "group" then
        return false
    end
    local new, issues = newNode(tree, op.check)
    if not new then
        return false, issues
    end
    local g = { kind = "group", any = not node.any, negated = false, implied = false, items = { new }, dirty = true }
    g.id, tree.nextId = tree.nextId, tree.nextId + 1
    insertAt(node.items, op.index, g)
    return true
end

-- { kind = "delete", id }
function EDITS.delete(_, _, node, parent)
    if not parent then
        return false
    end
    table.remove(parent.items, indexOf(parent, node))
    parent.dirty = true
    return true
end

local function move(by)
    return function(_, _, node, parent)
        local at = parent and indexOf(parent, node)
        local other = at and parent.items[at + by]
        if not other then
            return false
        end
        parent.items[at], parent.items[at + by] = other, node
        parent.dirty = true
        return true, nil, true
    end
end
-- { kind = "move_up", id }, { kind = "move_down", id }: within its group
EDITS.move_up, EDITS.move_down = move(-1), move(1)

-- { kind = "move_into", id, into = another group, index }: never into itself or a group inside it
function EDITS.move_into(tree, op, node, parent, parents)
    local into
    eachNode(tree.root, function(n)
        into = n.id == op.into and n or into
    end)
    if not parent or not into or into.kind ~= "group" or into == parent then
        return false
    end
    local up = into
    while up do
        if up == node then
            return false
        end
        up = parents[up]
    end
    table.remove(parent.items, indexOf(parent, node))
    insertAt(into.items, op.index, node)
    parent.dirty = true
    up = into
    while up do
        up.dirty = true
        up = parents[up]
    end
    return true, nil, true
end

-- { kind = "fix_not_bracket", id }: `!(x)>y` written as `!((x)>y)`, `!x>y` as `!(x>y)`
function EDITS.fix_not_bracket(_, _, node)
    return node.quirk ~= nil
end

-- One edit: a new tree, the given one unchanged; the given tree itself when there is nothing to do, or when the edit's
-- check has an error (then with its issues, their places in the check's own text). op.id defaults to the root.
function Condition.Apply(tree, op)
    local new = copy(tree)
    local node, parents = nil, {}
    eachNode(new.root, function(n, parent)
        parents[n] = parent
        if n.id == (op.id or new.root.id) then
            node = n
        end
    end)
    local edit = EDITS[op.kind]
    if not edit or not node then
        return tree
    end
    local changed, issues, untouched = edit(new, op, node, parents[node], parents)
    if not changed then
        return tree, issues
    end
    if not untouched then
        node.dirty, node.quirk = true, nil
    end
    local up = parents[node]
    while up do
        up.dirty = true
        up = parents[up]
    end
    tidy(new.root, true)
    return new
end

-- Checking

local function set(list)
    local out = {}
    for _, v in ipairs(list) do
        out[v] = true
    end
    return out
end
local WHOLE_OPERATORS = { "+", "-", "*" }

local function outside(v, r)
    return r.min and (v < r.min or r.minOpen and v == r.min)
        or r.max and v > r.max
        or r.resultType == "integer" and v % 1 ~= 0
end

-- A text's or a tree's issues, by their place in its text, and what it makes ("bool", "number", "unknown"; nil for an
-- empty text or one with an error): Parse's, the names `names` does not know (a warning), and the ways the result breaks
-- `restrict` (3.4; nil: a yes/no condition, where a number is also right: the engine reads 0 as no). `now`: the
-- expression's value now, a plain number the caller evaluated; out of range it is a warning only, since it can change.
function Condition.Check(what, restrict, names, now)
    local text, spans = what, nil
    if type(what) == "table" then
        text, spans = render(what, what.root)
    end
    local tree, issues = Condition.Parse(text)
    if tree then
        local p = scan(text, issues)
        p.issues, p.names, p.ops, p.resolve = {}, {}, {}, resolver(names)
        local got = p.last > 0 and expression(p, 1) or {}
        for _, i in ipairs(p.issues) do
            if i.code == "unknown_name" or i.code == "yes_no_equals" or i.code == "not_number" then -- Parse has the others
                insert(issues, i)
            end
        end
        local r = restrict or {}
        local number_ = r.resultType == "number" or r.resultType == "integer"
        local args = { min = r.min, max = r.max, minOpen = r.minOpen, unit = r.unit }
        args.whole = r.resultType == "integer" or nil
        args.name = got.name
        if number_ and got.kind == "bool" then
            issue(issues, "error", "not_number", 1, #text, args)
        elseif number_ and got.value then
            if outside(got.value, r) then
                args.value = got.value
                issue(issues, "error", "range", 1, #text, args)
            end
        elseif r.resultType == "integer" and got.whole == false then
            issue(issues, "error", "not_whole", 1, #text, args)
        elseif number_ and got.kind and type(now) == "number" and outside(now, r) then
            args.value = now
            issue(issues, "warning", "range_now", 1, #text, args)
        end
        local allowed = r.operators or r.resultType == "integer" and WHOLE_OPERATORS
        for _, t in ipairs(allowed and p.ops or {}) do
            if not set(allowed)[t.op] then
                issue(issues, "error", "operator_not_allowed", t.from, t.to, { op = t.op })
            end
        end
        for _, x in ipairs(r.names and p.names or {}) do
            if not set(r.names)[x.text] then
                issue(issues, "error", "name_not_allowed", x.token.from, x.token.to, { name = x.text })
            end
        end
        if r.refused and p.last > 0 then
            issue(issues, "warning", r.refused, 1, #text)
        end
        place(issues, spans and what or tree, spans)
        sort(issues, function(a, b)
            if a.from ~= b.from then
                return a.from < b.from
            end
            return a.code < b.code
        end)
        return issues, got.kind
    end
    return issues
end

-- Target Condition (`target_if`, target-if-design.md): which enemy an entry is for. One reading of the text for the
-- loader (Scripts.lua, TargetIf.lua) and the editor's messages.

-- What can be known of an enemy that is not the current target, by name and where it comes from: "health" a 5% cell,
-- "ttd" an estimate, "exact" a plain read, "debuff" the belief's memory of our own. A list of what is allowed: any
-- other name of the target's bars a swap on its line (Condition.OtherEnemy).
Condition.NAMES.target.others = {
    ["health.pct"] = "health",
    ["health.percent"] = "health",
    health_pct = "health",
    health_percent = "health",
    time_to_die = "ttd",
    ttd_known = "ttd",
    level = "exact",
    is_boss = "exact",
    is_add = "exact",
}
local OTHER_DEBUFF = { up = 1, down = 1, ticking = 1, remains = 1, stack = 1, refreshable = 1, duration = 1 }
-- the line's own debuff by a bare name
local OTHER_OWN = { remains = 1, ticking = 1, refreshable = 1 }
-- names that mean the same for every enemy: the player's, the fight's. A name in no list bars the swap.
local CARRIES = set({
    "buff",
    "cooldown",
    "talent",
    "settings",
    "toggle",
    "window",
    "prev",
    "prev_gcd",
    "prev_off_gcd",
    "pet",
    "gcd",
    "active_dot",
    "active_enemies",
    "time",
    "fight_remains",
    "fight_remains_known",
    "time_to_die",
    "moving",
    "health",
    "combat",
    "equipped",
    "set_bonus",
    "trinket",
    "stat",
    "swing",
    "race",
    "totem",
    "group",
    "raid",
    "charges",
    "charges_fractional",
    "cooldown_remains",
    "recharge_time",
    "full_recharge_time",
    "cast_time",
    "execute_time",
    "cost",
    "true",
    "false",
    "min",
    "max",
    "abs",
    "floor",
    "ceil",
})
-- an ability's fields that ask about the target
local ABOUT_TARGET = set({
    "in_range",
    "usable",
    "usable_in",
    "ready",
    "ready_time",
    "ticking",
    "remains",
    "ticks",
    "ticks_remain",
    "travel_time",
})

-- A Target Condition's text without SimC's `first:`, the word for what it means anyway; `keep`: blanks in its place, so
-- that places in the text stay what they are.
function Condition.WithoutFirst(text, keep)
    local from, to = text:find("^%s*first:%s*")
    if not from then
        return text
    end
    return (keep and (" "):rep(to) or "") .. text:sub(to + 1)
end

-- A Target Condition's text (no comments) as it is tested, SimC's `first:` off: it means the same; nil: none, and
-- "compare" when it asks for the lowest or highest (`min:`, `max:`) or makes a number: enemies are never compared.
function Condition.TargetText(text)
    if not text:find("%S") then
        return
    end
    text = Condition.WithoutFirst(text)
    if text:find("^%s*min:") or text:find("^%s*max:") then
        return nil, "compare"
    end
    local _, kind = Condition.Check(text)
    local bare = AURA[text:match("^[%s%(]*([%w_]+)[%s%)]*$")]
    if kind == "number" or bare and bare.type ~= "bool" then
        return nil, "compare"
    end
    return text
end

-- The first name in `text` that cannot be told of an enemy other than the current target, nil: none. `uses`, a table:
-- gets what the text asks of one: health, ttd, exact (true) and debuffs (by key; `own` for the line's own).
-- bars( kind, key ): whether the caller's "debuff" or "variable" `key` is one, or a bare name ("name") in no list here
-- (nil: a resource is the player's, unless it is bound to the target: combo points).
function Condition.OtherEnemy(text, uses, bars)
    for _, t in ipairs(Condition.Tokenize(text)) do
        if t.kind == "name" then
            local s = text:sub(t.from, t.to)
            local first, rest = s:match("^([%w_]+)%.?(.*)$")
            local barred
            if s:find("[%[%(]") and first ~= "settings" then
                barred = true -- an index or a call: no plain name
            elseif first == "target" then
                local from = Condition.NAMES.target.others[rest]
                barred = not from
                uses[from or "exact"] = true
            elseif first == "debuff" or first == "dot" then
                local key, field = rest:match("^([%w_]+)%.([%w_]+)$")
                barred = not OTHER_DEBUFF[field] or bars("debuff", key)
                uses.debuffs = uses.debuffs or {}
                uses.debuffs[key or ""] = true
            elseif OTHER_OWN[s] then
                barred = bars("debuff", nil)
                uses.own = true
            elseif first == "variable" then
                barred = bars("variable", rest)
            elseif first == "action" then
                barred = ABOUT_TARGET[rest:match("([%w_]+)$")]
            else
                barred = not CARRIES[first] and bars("name", first)
            end
            if barred then
                return s
            end
        end
    end
end

-- Each node's pass mark by id (true, false, or absent: not known) from the checks' values by id: what each check's own
-- text (Render( tree, id ), its Not included) is now. A number passes unless it is 0. The values must be plain: a caller
-- leaves a secret one out.
function Condition.Fold(tree, values)
    local marks = {}
    local function mark(node)
        local m
        if node.kind == "check" then
            m = values[node.id]
            if type(m) == "number" then
                m = m ~= 0
            end
        else
            local decided, known = false, true -- one yes decides Any of, one no decides All of
            for _, item in ipairs(node.items) do
                local v = mark(item)
                decided = decided or v == node.any
                known = known and v ~= nil
            end
            if #node.items == 0 then
                m = true -- no check always passes
            elseif decided or known then
                m = decided == node.any
                if node.negated then
                    m = not m
                end
            end
        end
        marks[node.id] = m
        return m
    end
    mark(tree.root)
    return marks
end
