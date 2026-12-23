-- tests/Forever/helpers/apl_golden.lua (APL editor lane T0, code design section 5): the dumps the APL goldens hold,
-- on today's code, so the contract extraction (lane C1) must leave every one byte-identical.
-- `M.classes()`: every shipped priority, enumerated from the pack manifests (src/Hekili_*/APLs/packs.lua).
-- `M.boot(class)`: a headless instance with that class's packs loaded and compiled (LoadScripts).
-- `M.importDump(H, pack)`: Options.lua's import path (ImportSimcAPL) on the pack's Source tab text: every stored field.
-- `M.compileDump(H, pack)`: Scripts.lua's output per script of the pack (conditions, modifiers, rechecks as Lua
-- source) and the script IDs.
-- `M.variants(seed, n)` / `M.variantDump(H, lines)`: the seeded variant lines (real lines changed, every modifier key,
-- operators, spacing, stored forms) and their parse and compiled output.
-- Every dump is canonical text: keys sorted, functions shown as "<function>", strings escaped the same on LuaJIT and
-- PUC, and the two compiled fields built in `pairs` order (SpecialMods, Variables: code design P6) in sorted form.
local headless = require("Game.harness.headless")

local M = {}

M.DIR = "tests/Forever/fixtures/apl_golden/"

-- a character per class: the world helper's content for one of its packs (every pack of the class loads with it)
M.WORLDS = {
    DRUID = { "Forever.helpers.druid_loop_world", "Feral" },
    HUNTER = { "Forever.helpers.hunter_world", "Survival" },
    MAGE = { "Forever.helpers.mage_world", "Arcane" },
    PALADIN = { "Forever.helpers.paladin_world", "Retribution" },
    PRIEST = { "Forever.helpers.priest_world", "Shadow" },
    ROGUE = { "Forever.helpers.rogue_world", "Combat" },
    SHAMAN = { "Forever.helpers.shaman_world", "Enhancement" },
    WARLOCK = { "Forever.helpers.warlock_world", "Affliction" },
    WARRIOR = { "Forever.helpers.warrior_world" },
}

-- { { class = "DRUID", dir = "src/Hekili_Druid/APLs/", packs = { "Feral (wowsims.com)", ... } }, ... } in class
-- order, packs in manifest order
function M.classes()
    local out = {}
    local pipe = assert(io.popen("ls src/Hekili_*/APLs/packs.lua"))
    for file in pipe:lines() do
        local def = dofile(file)
        out[#out + 1] = { class = def.class, dir = file:gsub("packs%.lua$", ""), packs = def.packs }
    end
    pipe:close()
    table.sort(out, function(a, b)
        return a.class < b.class
    end)
    return out
end

function M.boot(class, divZero)
    local w = assert(M.WORLDS[class], "no world boots class " .. tostring(class))
    local W = require(w[1])
    local C = w[2] and W[w[2]] or W
    local H = headless.new({ character = C.character(), pack = C.PACK, divZero = divZero })
    assert(#H.loadErrors == 0, table.concat(H.loadErrors, "; "))
    H.Hekili:LoadScripts()
    H.PACK = C.PACK
    return H
end

-- An entry `e` as the frozen parser (helpers/apl_parser_t0.lua) read `text`, with the faults of that reading that the
-- importer no longer has (lane IMPORT-FIX, L2426, L2462), each counted in `fixed`: a moving= with no number switched Check
-- Movement on; no action was the action ""; `only_cwc=1` was the text "1", which the options show as off; a space after
-- target_if=min: led the condition, so a second import moved it. With `Apl` (its syntax step alone, no Sanitize): SimC's
-- `%` and `%%` stood as they were, though the engine reads `%` as modulo, and `| |` was two ors. And what lane TIF-E
-- changed on purpose: an ability's target_if stays one, alone too, and keeps its min: or max:.
local OTHER_TYPES = {} -- the action words that name no ability: there a lone target_if is still the condition
for w in
    (
        "variable wait potion pool_resource call_action_list run_action_list cancel_buff cancel_action open_window "
        .. "close_window window sequence strict_sequence restart_sequence"
    ):gmatch("%S+")
do
    OTHER_TYPES[w] = true
end
function M.importFixes(e, text, fixed, Apl)
    local function hit(k)
        fixed[k] = (fixed[k] or 0) + 1
    end
    local prefix = text:match(".*[^%w_]target_if=%s*(m?%l*:?)")
    if prefix and not OTHER_TYPES[e.action] then
        prefix = (prefix == "min:" or prefix == "max:") and prefix or ""
        if not e.target_if then
            e.target_if, e.criteria = e.criteria, nil
            hit("target_if")
        elseif prefix ~= "" then
            hit("target_if")
        end
        e.target_if = prefix .. e.target_if
    end
    if e.enable_moving and e.moving == nil then
        e.enable_moving = nil
        hit("moving")
    end
    if e.action == "" then
        e.action = nil
        hit("action")
    end
    if e.only_cwc == "1" or e.only_cwc == "0" then
        e.only_cwc = e.only_cwc == "1" and 1 or nil
        hit("only_cwc")
    end
    for _, k in ipairs({ "criteria", "target_if" }) do
        if e[k] and e[k]:find("^ ") and text:find("m%a%a:") then
            e[k] = e[k]:gsub("^ +", "")
            hit("space")
        end
    end
    for k, v in pairs(e) do
        if Apl and Apl.KEYS[k] and Apl.KEYS[k].form == "condition" and Apl.JoinPipes(v) ~= v then
            v = Apl.JoinPipes(v)
            e[k] = v
            hit("pipes")
        end
        if Apl and Apl.KEYS[k] and Apl.KEYS[k].form == "condition" and v:find("%%") then
            e[k] = v:gsub("%% +%%", "%%%%"):gsub("%%+", function(run)
                return ("%"):rep(math.floor(#run / 2)) .. (#run % 2 == 1 and "/" or "")
            end)
            hit("percent")
        end
    end
    for _, m in ipairs(e.steps or {}) do
        M.importFixes(m, text, fixed, Apl)
    end
end

-- presses the Action Lists "+" button (Options.lua newActionBtn) for `pack`'s list `list`; the new entry, selected
function M.pressPlus(H, pack, list)
    local Hk, seen = H.Hekili, {}
    Hk:EmbedPackOptions()
    local function find(t, name) -- the first table under the key `name`
        if type(t) ~= "table" or seen[t] then
            return
        end
        seen[t] = true
        if type(t[name]) == "table" then
            return t[name]
        end
        for _, v in pairs(t) do
            local r = find(v, name)
            if r then
                return r
            end
        end
    end
    local node = assert(find(Hk.Options.args.packs, pack), "no options for " .. pack)
    seen = {}
    local button = assert(find(node, "newActionBtn"), "no + button")
    Hk:SetPackOption({ "packs", pack, "listName" }, list)
    local lines = Hk.DB.profile.packs[pack].lists[list]
    local n = #lines
    local was = Hk.entryTabOff
    Hk.entryTabOff = true -- the old fields' own +: an empty entry at the end (Options/EntryTab.lua)
    button.func()
    Hk.entryTabOff = was
    assert(#lines == n + 1, "+ added no line")
    return lines[n + 1], n + 1
end

-- a string as a quoted literal, the same bytes on every VM (string.format's %q differs between LuaJIT and PUC)
local function quote(s)
    return '"'
        .. s:gsub('[%c"\\\128-\255]', function(c)
            if c == '"' or c == "\\" then
                return "\\" .. c
            end
            return ("\\%03d"):format(c:byte())
        end)
        .. '"'
end
M.quote = quote

local function keyText(k)
    if type(k) == "string" and k:match("^[%a_][%w_]*$") then
        return "." .. k
    end
    return "[" .. (type(k) == "string" and quote(k) or tostring(k)) .. "]"
end

local function sortedKeys(t)
    local keys = {}
    for k in pairs(t) do
        keys[#keys + 1] = k
    end
    table.sort(keys, function(a, b)
        local ta, tb = type(a), type(b)
        if ta ~= tb then
            return ta < tb
        end
        return a < b
    end)
    return keys
end

-- one line per leaf: `path = value`, in sorted key order
local function emit(out, path, v, seen)
    local t = type(v)
    if t == "table" then
        assert(not seen[v], "a cycle at " .. path)
        seen[v] = true
        local keys = sortedKeys(v)
        if #keys == 0 then
            out[#out + 1] = path .. " = {}"
        end
        for _, k in ipairs(keys) do
            emit(out, path .. keyText(k), v[k], seen)
        end
        seen[v] = nil
    elseif t == "string" then
        out[#out + 1] = path .. " = " .. quote(v)
    elseif t == "function" then
        out[#out + 1] = path .. " = <function>"
    else
        out[#out + 1] = path .. " = " .. tostring(v)
    end
end

function M.serialize(path, v)
    local out = {}
    emit(out, path, v, {})
    return out
end

-- the modifier keys ConvertScript walks (Scripts.lua newModifiers), read from the upvalue of the compiler it guards: a today-only check (the
-- variants' key coverage, P6). Lane C1 points the coverage check at the contract's key rows and may retire P6; the
-- dumps never read it (SpecialMods splits on the frozen M.KEYS).
function M.newModifiers(H)
    return (M.upvalue(M.compiler(H), "newModifiers"))
end

-- the compiler ConvertScript guards (Scripts.lua compileEntry)
function M.compiler(H)
    return (M.upvalue(H.Hekili.Scripts.ConvertScript, "compileEntry"))
end

-- function `f`'s upvalue `want`, and its index
function M.upvalue(f, want)
    local i, name, v = 0, nil, nil
    repeat
        i = i + 1
        name, v = debug.getupvalue(f, i)
    until not name or name == want
    return assert(v, "no upvalue " .. want), i
end

-- SpecialMods (" - <key> : <source>" per modifier, in the walk's pairs order) as its segments sorted by key, split at
-- the frozen key list (a superset of newModifiers), so a rebuilt modifier table changes no comparator
local function specialMods(s)
    if s == "" then
        return s
    end
    local starts = {}
    for _, m in ipairs(M.KEYS) do
        local from = 1
        while true do
            local a = s:find(" - " .. m .. " : ", from, true)
            if not a then
                break
            end
            starts[#starts + 1] = a
            from = a + 1
        end
    end
    table.sort(starts)
    local segs = {}
    for i, a in ipairs(starts) do
        segs[#segs + 1] = s:sub(a, (starts[i + 1] or #s + 1) - 1)
    end
    assert(table.concat(segs) == s or #starts == 0, "SpecialMods does not split: " .. s)
    table.sort(segs)
    return table.concat(segs)
end

-- a raised or reported error's text without its stack traceback (it names the caller's lines), a source file's line
-- number (moving code changes no golden), a chunk's name or a syntax error's words (LuaJIT and PUC shorten chunk
-- names and word syntax errors differently)
local function stripLines(s)
    s = tostring(s)
        :gsub("%s*stack traceback:.*$", "")
        :gsub('%[string ".-"%]', "[string]")
        :gsub("[^\n:]*near '[^']*'", " <syntax error>")
    return (s:gsub("[%w_/%.%-]+%.lua:%d+:", "<src>:"))
end
M.stripLines = stripLines

-- a compiled script as a plain table: order-dependent fields (P6) sorted, error texts as stripLines leaves them
function M.canonScript(s)
    local c = {}
    for k, v in pairs(s) do
        c[k] = v
    end
    if type(c.SpecialMods) == "string" then
        c.SpecialMods = specialMods(c.SpecialMods)
    end
    for _, k in ipairs({ "Error", "RecheckError" }) do
        if type(c[k]) == "string" then
            c[k] = stripLines(c[k])
        end
    end
    if type(c.Modifiers) == "table" then
        local m = {}
        for k, v in pairs(c.Modifiers) do
            m[k] = type(k) == "string" and k:sub(1, 6) == "error:" and stripLines(v) or v
        end
        c.Modifiers = m
    end
    if type(c.Variables) == "table" then
        local vars = {}
        for i, v in ipairs(c.Variables) do
            vars[i] = v
        end
        table.sort(vars)
        c.Variables = vars
    end
    return c
end

-- Options.lua's warnings text (one block per list, in pairs order over the list names) with its blocks sorted
-- (and the fixed "no generic trinkets" paragraph as a short token: it is most variants' only warning)
local function canonWarnings(w)
    if not w or w == "" then
        return w
    end
    w = w:gsub(
        "This profile is missing support for generic trinkets%..-for the numbered slot%.",
        "<no generic trinkets>"
    )
    local blocks = {}
    for b in (w .. "\n\n"):gmatch("(.-)\n\n") do
        blocks[#blocks + 1] = b
    end
    table.sort(blocks)
    return table.concat(blocks, "\n\n")
end

function M.importDump(H, pack)
    local p = assert(H.Hekili.DB.profile.packs[pack], "no pack " .. pack)
    -- the Source tab's text is the pack's `profile`
    local lists, warnings = H.Hekili:ImportSimcAPL(nil, nil, p.profile)
    local out = M.serialize("import", lists)
    for _, l in ipairs(M.serialize("warnings", canonWarnings(warnings))) do
        out[#out + 1] = l
    end
    return out
end

local function append(out, lines)
    for _, l in ipairs(lines) do
        out[#out + 1] = l
    end
    return out
end

-- every script of the pack (its lists' lines, a sequence's members and generated lists), each under a header line,
-- and the script IDs its lists and its sequences' generated lists map to
function M.compileDump(H, pack)
    local scripts = H.Hekili.Scripts
    local prefix = pack .. ":"
    local ids, out = {}, {}
    for id in pairs(scripts.DB) do
        if id:sub(1, #prefix) == prefix then
            ids[#ids + 1] = id
        end
    end
    table.sort(ids)
    for _, id in ipairs(ids) do
        out[#out + 1] = "[script " .. quote(id) .. "]"
        append(out, M.serialize("", M.canonScript(scripts.DB[id])))
    end
    local p = H.Hekili.DB.profile.packs[pack] or { lists = {} } -- the item pack has no profile entry
    for _, list in ipairs(sortedKeys(p.lists)) do
        append(out, M.serialize("ids[" .. quote(list) .. "]", scripts.IDs[p.lists[list]] or {}))
    end
    local hidden = scripts.HiddenLists[pack] or {}
    for _, list in ipairs(sortedKeys(hidden)) do
        append(out, M.serialize("hidden_ids[" .. quote(list) .. "]", scripts.IDs[hidden[list]] or {}))
    end
    return out
end

-- a Channels "_<modifier>" text: every line's ModEmulates joined as "( <old> ) or ( <new> )" in the lists' pairs order
-- (Scripts.lua LoadScript), so its parts, sorted
local function orParts(s)
    local parts = {}
    while s:sub(1, 2) == "( " and s:sub(-2) == " )" do
        local depth, close = 0, nil
        for i = 1, #s do
            local c = s:sub(i, i)
            if c == "(" then
                depth = depth + 1
            elseif c == ")" then
                depth = depth - 1
                if depth == 0 then
                    close = i
                    break
                end
            end
        end
        if not close or s:sub(close + 1, close + 6) ~= " or ( " then
            break
        end
        parts[#parts + 1] = s:sub(close + 7, -3)
        s = s:sub(3, close - 2)
    end
    parts[#parts + 1] = s
    table.sort(parts)
    return parts
end

-- the aggregates LoadScripts builds beside a pack's scripts (T0 review minor 8; pinned before lane C1 moves code):
-- PackInfo, the CheckWindows result and Channels (its joined texts as sorted parts)
function M.packDump(H, pack)
    local s = H.Hekili.Scripts
    local out = M.serialize("packinfo", s.PackInfo[pack] or {})
    append(out, M.serialize("windows", s.Windows[pack] or {}))
    local ch = {}
    for action, c in pairs(s.Channels[pack] or {}) do
        ch[action] = {}
        for k, v in pairs(c) do
            ch[action][k] = (type(v) == "string" and k:sub(1, 1) == "_") and orParts(v) or v
        end
    end
    return append(out, M.serialize("channels", ch))
end

---------------------------------------------------------------------------------------------------------------------
-- The variants (code design P4, P5, P5b, P6; T0): seeded, the same lines on every VM (a Park-Miller generator, not
-- math.random), printable text only (textSource's %q differs between VMs on control characters).

local function rng(seed)
    local x = seed % 2147483646 + 1
    return function(n)
        x = x * 16807 % 2147483647
        return x % n + 1
    end
end

local function seedOf(s)
    local h = 7
    for i = 1, #s do
        h = (h * 31 + s:byte(i)) % 2147483647
    end
    return h
end

local function pick(r, t)
    return t[r(#t)]
end

-- options split at commas outside parentheses (as Options.lua splitOptions, for building variants only)
local function splitTop(body)
    local out, depth, from = {}, 0, 1
    for i = 1, #body do
        local c = body:sub(i, i)
        if c == "(" then
            depth = depth + 1
        elseif c == ")" then
            depth = depth > 0 and depth - 1 or 0
        elseif c == "," and depth == 0 then
            out[#out + 1] = body:sub(from, i - 1)
            from = i + 1
        end
    end
    out[#out + 1] = body:sub(from)
    return out
end

-- every action line of a priority's text (sequence lines included), as written
function M.realLines(text)
    local out = {}
    for l in (text .. "\n"):gmatch("([^\n]*)\n") do
        if l:match("^actions") then
            out[#out + 1] = (l:gsub('"', ""))
        end
    end
    return out
end

-- the dotted state reads and the abilities a priority's lines name, sorted: the variants' vocabulary
function M.vocab(lines)
    local atoms, actions, sa, sb = {}, {}, {}, {}
    for _, l in ipairs(lines) do
        local body = l:match("=/(.*)$") or ""
        local a = body:match("^([%w_]+)")
        if a and not sb[a] and not a:match("sequence") and not a:match("window") then
            sb[a] = true
            actions[#actions + 1] = a
        end
        for w in body:gmatch("[%a_][%w_]*%.[%w_%.]+") do
            if not sa[w] then
                sa[w] = true
                atoms[#atoms + 1] = w
            end
        end
    end
    table.sort(atoms)
    table.sort(actions)
    if #atoms == 0 then
        atoms[1] = "buff.x.up"
    end
    return { atoms = atoms, actions = actions }
end

local BIN = { "&", "|", "^", "+", "-", "*", "%", "/", "<?", ">?", ">", "<", ">=", "<=", "=", "!=" }

local function expr(r, V, depth)
    local k = r(depth > 0 and 7 or 3)
    if k == 1 then
        return pick(r, V.atoms)
    elseif k == 2 then
        return tostring(r(100) - 1) .. (r(4) == 1 and ".5" or "")
    elseif k == 3 then
        return pick(r, { "rage", "time", "active_enemies", "gcd.max", "target.health.pct" })
    elseif k == 4 then
        return "(" .. expr(r, V, depth - 1) .. ")"
    elseif k == 5 then
        return pick(r, { "!", "@", "!!" }) .. expr(r, V, depth - 1)
    elseif k == 6 then
        return "!(" .. expr(r, V, depth - 1) .. ")" .. pick(r, { ">", "<", "=", "&", "|" }) .. expr(r, V, 0)
    end
    return expr(r, V, depth - 1) .. pick(r, BIN) .. expr(r, V, depth - 1)
end

-- the spacings the variants try: none, SpaceOut's, and random spaces next to operators and brackets
local function respace(r, s, how)
    if how == 1 then
        return (s:gsub(" ", ""))
    elseif how == 2 then
        s = s:gsub("([!<>=|&()*%-%+/%%^@][?]?)", " %1 "):gsub("%s+", " ")
        return (s:gsub("^ ", ""):gsub(" $", ""))
    end
    return (
        s:gsub("([!<>=|&()*%-%+/%%^@])", function(c)
            local n = r(4)
            return (n == 1 and " " or "") .. c .. (n == 2 and " " or n == 3 and "  " or "")
        end)
    )
end

-- one changed copy of a real line
local MUTATIONS = {
    function(r, opts) -- flip a logical operator
        for i = 2, #opts do
            local o = opts[i]
            if o:match("^if=") and o:find("[&|]") then
                local n = 0
                for _ in o:gmatch("[&|]") do
                    n = n + 1
                end
                local want, seen = r(n), 0
                opts[i] = o:gsub("[&|]", function(c)
                    seen = seen + 1
                    if seen == want then
                        return c == "&" and "|" or "&"
                    end
                end)
                return "flip"
            end
        end
    end,
    function(r, opts) -- negate or bracket the condition
        for i = 2, #opts do
            local k, v = opts[i]:match("^(if)=(.*)$")
            if k then
                opts[i] = "if="
                    .. pick(r, { "!(" .. v .. ")", "(" .. v .. ")", "!" .. v, "(" .. v .. ")&" .. "time>0" })
                return "negate"
            end
        end
    end,
    function(r, opts) -- change one number
        for i = 2, #opts do
            if opts[i]:find("%d") then
                local n, seen = 0, 0
                for _ in opts[i]:gmatch("%f[%w%.]%d+%.?%d*") do
                    n = n + 1
                end
                if n > 0 then
                    local want = r(n)
                    opts[i] = opts[i]:gsub("%f[%w%.]%d+%.?%d*", function(d)
                        seen = seen + 1
                        if seen == want then
                            return pick(r, { "0", "1", d .. "0", d .. ".5", "-" .. d })
                        end
                    end)
                    return "number"
                end
            end
        end
    end,
    function(r, opts) -- the stored || form
        for i = 2, #opts do
            if opts[i]:find("|", 1, true) then
                opts[i] = opts[i]:gsub("|+", "||")
                return "pipes"
            end
        end
    end,
    function(r, opts) -- drop one option
        if #opts > 1 then
            table.remove(opts, r(#opts - 1) + 1)
            return "drop"
        end
    end,
    function(r, opts) -- duplicate one option (the later one wins)
        if #opts > 1 then
            opts[#opts + 1] = opts[r(#opts - 1) + 1]
            return "dup"
        end
    end,
    function(r, opts) -- change a comparison
        for i = 2, #opts do
            if opts[i]:find("[<>=]") then
                local from = pick(r, { ">=", "<=", ">", "<", "=" })
                local to = pick(r, { ">", "<", "=", "!=", ">=", "<=" })
                local s, n = opts[i]:gsub(from, to, 1)
                if n > 0 then
                    opts[i] = s
                    return "compare"
                end
            end
        end
    end,
    function(r, opts) -- the importer's other condition keys
        for i = 2, #opts do
            local v = opts[i]:match("^if=(.*)$")
            if v then
                opts[i] = pick(r, { "condition=", "target_if=min:", "target_if=max:", "target_if=" }) .. v
                return "alias"
            end
        end
    end,
    function(r, opts, V) -- re-space a condition
        for i = 2, #opts do
            local k, v = opts[i]:match("^([%w_]+)=(.*)$")
            if k == "if" or k == "value" then
                opts[i] = k .. "=" .. respace(r, v, r(3))
                return "space"
            end
        end
    end,
    function(r, opts, V) -- one more modifier
        opts[#opts + 1] = pick(r, {
            "use_off_gcd=1",
            "use_while_casting=1",
            "focus=2",
            "moving=0",
            "line_cd=5",
            "cycle_targets=1",
            "max_cycle_targets=3",
            "strict=1",
            "for_next=1",
            "interrupt_if=" .. pick(r, V.atoms),
            "label=" .. pick(r, V.actions),
            "label_if=" .. pick(r, V.atoms),
            "enabled=0",
            "chain=1",
        })
        return "add"
    end,
}

local function mutate(r, line, V)
    local head, body = line:match("^(.-=/?)(.*)$")
    local opts = splitTop(body)
    local done = {}
    for _ = 1, r(3) do
        local m = MUTATIONS[r(#MUTATIONS)]
        local name = m(r, opts, V)
        if name then
            done[#done + 1] = name
        end
    end
    return head .. table.concat(opts, ","), "real " .. (#done > 0 and table.concat(done, "+") or "as-is")
end

-- `n` changed copies of `lines` (one class's real lines), each { text, kind }
function M.realVariants(seed, lines, n)
    local r, V, out = rng(seed), M.vocab(lines), {}
    for i = 1, n do
        local text, kind = mutate(r, pick(r, lines), V)
        out[i] = { text = text, kind = kind }
    end
    return out
end

-- every option key the variants try: Scripts.lua newModifiers as of T0 (the spec fails when it gains a key this list
-- lacks), then the keys only the importer or make_pack reads (code design P4), and one nobody does. Frozen here, so a
-- change to newModifiers cannot change the variant set.
M.KEYS = {
    "chain",
    "early_chain_if",
    "interrupt",
    "interrupt_global",
    "interrupt_if",
    "interrupt_immediate",
    "max_energy",
    "moving",
    "only_cwc",
    "strict",
    "target_if",
    "use_off_gcd",
    "use_while_casting",
    "wait",
    "cycle_targets",
    "default",
    "for_next",
    "extra_amount",
    "line_cd",
    "max_cycle_targets",
    "other_target",
    "sec",
    "value",
    "value_else",
    "strict_if",
    "sync",
    "cycle_aura",
    "action_name",
    "buff_name",
    "list_name",
    "op",
    "var_name",
    "window_name",
    "label",
    "label_if",
    "icon",
    "icon_if",
    "if",
    "condition",
    "caption",
    "description",
    "enabled",
    "name",
    "effect_name",
    "slot",
    "slots",
    "cancel_if",
    "pure",
    "mode",
    "start_on_first",
    "hold_off_gcd",
    "allow_skip",
    "step_timeout",
    "wait_on_ready",
    "reset_on_target_change",
    "duration",
    "refresh",
    "max_duration",
    "max_refresh",
    "focus",
    "zz_unknown",
}

-- the line a key's value is tried on: the action that reads it
local function keyLine(key, v, ability, cond)
    if key == "value" or key == "value_else" or key == "op" or key == "pure" or key == "var_name" then
        return "actions+=/variable,name=v_t0," .. key .. "=" .. v .. ",if=" .. cond
    elseif key == "mode" or key == "wait_on_ready" then
        return "actions+=/sequence,name=s_t0," .. key .. "=" .. v .. ":" .. ability .. ":" .. ability .. ",if=" .. cond
    elseif key == "start_on_first" or key == "hold_off_gcd" or key == "allow_skip" or key == "step_timeout" then
        return "actions+=/strict_sequence,name=s_t0,"
            .. key
            .. "="
            .. v
            .. ",if="
            .. cond
            .. ":"
            .. ability
            .. ":"
            .. ability
    elseif
        key == "duration"
        or key == "refresh"
        or key == "max_duration"
        or key == "max_refresh"
        or key == "reset_on_target_change"
    then
        return "actions.windows+=/window,name=w_t0,"
            .. key
            .. "="
            .. v
            .. "\nactions+=/open_window,name=w_t0,if="
            .. cond
            .. "\nactions+=/"
            .. ability
            .. ",if=window.w_t0.up"
    elseif key == "list_name" or key == "name" then
        return "actions+=/call_action_list," .. key .. "=" .. v .. ",if=" .. cond
    elseif key == "window_name" then
        return "actions+=/open_window," .. key .. "=" .. v .. ",if=" .. cond
    elseif key == "action_name" then
        return "actions+=/cancel_action," .. key .. "=" .. v .. ",if=" .. cond
    elseif key == "buff_name" then
        return "actions+=/cancel_buff," .. key .. "=" .. v .. ",if=" .. cond
    elseif key == "if" or key == "condition" then
        return "actions+=/" .. ability .. "," .. key .. "=" .. v
    end
    return "actions+=/" .. ability .. "," .. key .. "=" .. v .. ",if=" .. cond
end

-- each key with each value form: conditions, numbers, empty, text with ; , | || and a texture escape, a name
function M.keyVariants(seed, V)
    local r, out = rng(seed), {}
    for _, key in ipairs(M.KEYS) do
        local forms = {
            expr(r, V, 2),
            "1",
            "0",
            "",
            "2.5",
            "Burst; now",
            "a,b",
            "x||y",
            "x|y",
            "|T136006:0|t",
            pick(r, V.actions),
            "min:" .. pick(r, V.atoms),
        }
        for f, v in ipairs(forms) do
            out[#out + 1] =
                { text = keyLine(key, v, pick(r, V.actions), expr(r, V, 1)), kind = "key " .. key .. " form " .. f }
        end
    end
    return out
end

-- the operator and precedence cases (the `!(x)>y` quirk, <? >?, %, ^, @, brackets), each in three spacings, and
-- `n` random expressions in a random spacing
M.OPERATOR_CASES = {
    "!(a)>b",
    "!a>b",
    "!(a>b)",
    "!!a",
    "!(a&!(b|c))",
    "a<?b",
    "a>?b",
    "a<?b>c",
    "(a>?b)<c",
    "a%b",
    "a%%b",
    "a//b",
    "a^b",
    "a^b&c",
    "@a<1",
    "@(a-b)<1",
    "a!=b",
    "a==b",
    "a=b",
    "a>=b&b<=c",
    "a&b|c",
    "a|b&c",
    "(a|b)&c",
    "a&(b|c)&!c",
    "((a))",
    "min(a,b)>max(b,c)",
    "a+b*c-a/b",
    "a-b-c",
    "-a<b",
    "a*-1>b",
    "a||b",
    "a|||b",
    "a&&b",
    "!a=b",
    "!(a)=b&c",
    "!a&!b|!c",
    "a>b>c",
    "(a)(b)",
    "a<?b<?c",
    "!(a<?b)",
}

function M.operatorVariants(seed, n, V)
    local r, out = rng(seed), {}
    for i, c in ipairs(M.OPERATOR_CASES) do
        local a, b, cc = pick(r, V.atoms), pick(r, V.atoms), pick(r, V.atoms)
        local e = c:gsub("%f[%w_]a%f[^%w_]", a):gsub("%f[%w_]b%f[^%w_]", b):gsub("%f[%w_]c%f[^%w_]", cc)
        for how = 1, 3 do
            out[#out + 1] = {
                text = "actions+=/" .. pick(r, V.actions) .. ",if=" .. respace(r, e, how),
                kind = "operator case " .. i .. " spacing " .. how,
            }
        end
    end
    for i = 1, n do
        local key = pick(r, { "if", "if", "if", "value", "target_if" })
        local action = key == "value" and "variable,name=v_t0" or pick(r, V.actions)
        out[#out + 1] = {
            text = "actions+=/" .. action .. "," .. key .. "=" .. respace(r, expr(r, V, 3), r(3)),
            kind = "operator random " .. i,
        }
    end
    return out
end

-- "# Caption::Description" comments (ImportSimcAPL turns them into caption= and description=) and sequence shapes
function M.textVariants(seed, V)
    local r, out = rng(seed), {}
    local comments = {
        "Burst::the opener",
        "Burst, big::with, commas",
        "Cap; semi::desc; semi",
        "[136006] Icon::d",
        "[h:Arrow] Tex::d",
        "[Atlas:16:16] At::d",
        "Pipe | one::two || x",
        "no separator, comma",
        "  spaced  ::  d  ",
        "Paren (open::x",
        "a::b::c",
        "::empty caption",
        "empty desc::",
    }
    for i, c in ipairs(comments) do
        local ab = pick(r, V.actions)
        out[#out + 1] = { text = "# " .. c .. "\nactions+=/" .. ab .. ",if=" .. expr(r, V, 1), kind = "comment " .. i }
        out[#out + 1] =
            { text = "# " .. c .. "\nactions+=/sequence,name=s_t0:" .. ab .. ":" .. ab, kind = "comment seq " .. i }
    end
    local seqs = {
        "sequence,name=s_t0:%s:%s",
        "sequence,name=s_t0,mode=wait:%s:%s,if=%c",
        "strict_sequence,name=s_t0,if=%c:%s:%s",
        "strict_sequence,name=s_t0,start_on_first=1,hold_off_gcd=1:%s,use_off_gcd=1:%s,focus=1,if=%c",
        "restart_sequence,name=s_t0,if=%c",
        "sequence,name=s_t0",
        "sequence,name=s_t0:wait:%s",
        "sequence,name=s_t0:%s,if=min(%c,1):%s",
        "open_window,name=w_t0,if=%c",
        "close_window,name=w_t0,if=%c",
        "close_window,name=nope_t0",
    }
    for i, s in ipairs(seqs) do
        for k = 1, 3 do
            local t = s:gsub("%%s", function()
                return pick(r, V.actions)
            end):gsub("%%c", function()
                return expr(r, V, 1)
            end)
            out[#out + 1] = { text = "actions+=/" .. t, kind = "sequence " .. i .. "." .. k }
        end
    end
    return out
end

-- The importer's syntax paths lane C1 moves (code design P1) and malformed lines (review item 3): name= on the
-- name-mapped actions and on a plain ability, spaces around a key or after a comma, an extra `)`, empty bodies,
-- trailing commas, CRLF line ends, `actions=` against `+=/`, use_item and use_items, wait_for_cooldown. `%s`: an
-- ability, `%c`: a condition. Each template three times. The `direct` ones go to Hekili:ParseActionList alone (whole
-- unset: its window-name check runs, which ImportSimcAPL never reaches).
M.SYNTAX_CASES = {
    "actions+=/cancel_action,name=%s,if=%c",
    "actions+=/cancel_buff,name=%s,if=%c",
    "actions+=/%s,name=%s,if=%c",
    "actions+=/run_action_list,name=%s",
    "actions+=/variable,name=v_t0,value=%c,op=max",
    "actions+=/%s, if=%c",
    "actions+=/%s,if =%c",
    "actions+=/%s ,if=%c",
    "actions+=/%s,if= %c",
    "actions+=/ %s,if=%c",
    "actions+=/%s,use_off_gcd = 1,if=%c",
    "actions+=/%s,if=(%c))",
    "actions+=/%s,if=%c),use_off_gcd=1",
    "actions+=/%s,if=)%c(",
    "actions+=/",
    "actions+=/,if=%c",
    "actions+=/%s,",
    "actions+=/%s,if=%c,",
    "actions+=/%s,,if=%c",
    "actions+=/%s,if=",
    "actions+=/%s,if",
    "actions+=/%s,=1",
    "actions+=/%s,if=%c\r\nactions+=/%s\r\n",
    "actions=%s,if=%c",
    "actions.t0=%s,if=%c\nactions.t0+=/%s",
    "actions.t0+=%s,if=%c",
    "actions+=/call_action_list,name=t0,if=%c\nactions.t0=%s",
    "actions+=/use_item,name=%s,if=%c",
    "actions+=/use_item,effect_name=%s",
    "actions+=/use_item,slot=trinket1",
    "actions+=/use_item,slots=trinket2,if=%c",
    "actions+=/use_item",
    "actions+=/use_item,name=nothing_t0",
    "actions+=/use_items,slot=trinket1,if=%c",
    "actions+=/use_items,if=%c",
    "actions+=/wait_for_cooldown,name=%s",
    "actions+=/wait_for_cooldown",
    "actions+=/wait,sec=%c,if=%c",
    "actions+=/%s,cancel_if=%c",
    "actions+=/%s,cancel_if=%c,interrupt_if=%c",
    "actions+=/%s,target_if=max:%c",
    "actions+=/%s,target_if=min:%c,if=%c",
    "actions+=/%s,moving=1,for_next=1,max_energy=1,interrupt_global=1,strict=1,use_while_casting=1",
    "actions+=/%s,focus=-1",
    "actions+=/%s,focus=1.5",
    "actions+=/%s,focus=x",
    "actions+=/%s,enabled=false",
    "actions+=/heroism",
    "actions+=/bloodlust,if=%c",
    "actions+=/snapshot_stats",
    "actions+=/not_an_ability_t0,if=%c",
    "actions+=/jab,if=cooldown.expel_harm.remains>=gcd&%c",
    "actions+=/fists_of_fury,if=energy.time_to_max>cast_time&%c",
}
M.DIRECT_CASES = {
    "actions+=/open_window,name=overpower,if=%c",
    "actions+=/close_window,name=revenge",
    "actions+=/open_window,name=nope_t0,if=%c",
    "actions+=/close_window",
    "actions+=/%s,if=buff.nope_t0.up&active_dot.nope_t1>0",
    "actions+=/sequence,name=s_t0:%s:%s",
    "actions+=/%s,if=%c|%c",
}

function M.syntaxVariants(seed, V)
    local r, out = rng(seed), {}
    local function fill(t)
        return (
            t:gsub("%%s", function()
                return pick(r, V.actions)
            end):gsub("%%c", function()
                return expr(r, V, 1)
            end)
        )
    end
    for i, t in ipairs(M.SYNTAX_CASES) do
        for k = 1, 3 do
            out[#out + 1] = { text = fill(t), kind = "syntax " .. i .. "." .. k }
        end
    end
    for i, t in ipairs(M.DIRECT_CASES) do
        for k = 1, 3 do
            out[#out + 1] = { text = fill(t), kind = "direct " .. i .. "." .. k, direct = true }
        end
    end
    return out
end

M.REAL_PER_CLASS = 100
M.RANDOM_OPERATORS = 200
M.SYNTH_CLASS = "WARRIOR" -- the world the synthetic groups (keys, operators, text) run in

-- the variant groups, each { name, class, variants }, in a fixed order (real lines: M.classLines).
-- `scale` (APL_VARIANTS_SCALE) multiplies the random counts for a larger run (the runner tier); 1 is the fast tier.
function M.groups(scale)
    local linesOf = M.classLines
    scale = scale or 1
    local out = {}
    for _, c in ipairs(M.classes()) do
        local lines = linesOf(c.class)
        out[#out + 1] = {
            name = "real_" .. c.class:lower(),
            class = c.class,
            variants = M.realVariants(seedOf("real " .. c.class), lines, M.REAL_PER_CLASS * scale),
        }
    end
    local V = M.vocab(linesOf(M.SYNTH_CLASS))
    out[#out + 1] = { name = "keys", class = M.SYNTH_CLASS, variants = M.keyVariants(seedOf("keys"), V) }
    out[#out + 1] = {
        name = "operators",
        class = M.SYNTH_CLASS,
        variants = M.operatorVariants(seedOf("operators"), M.RANDOM_OPERATORS * scale, V),
    }
    out[#out + 1] = { name = "text", class = M.SYNTH_CLASS, variants = M.textVariants(seedOf("text"), V) }
    out[#out + 1] = { name = "syntax", class = M.SYNTH_CLASS, variants = M.syntaxVariants(seedOf("syntax"), V) }
    return out
end

-- The variants' inputs, frozen (review item 5): every class's real lines as its .simc files held them when the file was
-- written, so a shipped APL edit reshuffles no variant. Rewritten only on purpose: APL_VARIANT_INPUTS=update (`make
-- apl-variant-inputs`), on a commit with no parser or compiler change, then the variant goldens with it.
M.INPUTS = M.DIR .. "variant_inputs.lua"

-- a class's real lines today: every action line of its packs' .simc text, in manifest order
local function liveLines(class)
    local lines = {}
    for _, c in ipairs(M.classes()) do
        if c.class == class then
            for _, p in ipairs(c.packs) do
                local f = assert(io.open(c.dir .. p .. ".simc", "rb"))
                append(lines, M.realLines(f:read("*a")))
                f:close()
            end
        end
    end
    return lines
end

function M.writeInputs()
    local out = {
        "-- written by APL_VARIANT_INPUTS=update (tests/Forever/helpers/apl_golden.lua): the variants' frozen inputs",
        "return {",
    }
    for _, c in ipairs(M.classes()) do
        out[#out + 1] = "    " .. c.class .. " = {"
        for _, l in ipairs(liveLines(c.class)) do
            out[#out + 1] = "        " .. quote(l) .. ","
        end
        out[#out + 1] = "    },"
    end
    out[#out + 1] = "}"
    local f = assert(io.open(M.INPUTS, "wb"))
    f:write(table.concat(out, "\n") .. "\n")
    f:close()
end

local frozen
-- a class's real lines as the frozen input file holds them
function M.classLines(class)
    if os.getenv("APL_VARIANT_INPUTS") == "update" and not frozen then
        M.writeInputs()
    end
    frozen = frozen or dofile(M.INPUTS)
    return assert(frozen[class], "no frozen lines for " .. class .. ": APL_VARIANT_INPUTS=update")
end

-- `lines` against the golden at `path`, byte for byte; APL_GOLDEN=update rewrites the golden first. Raises with every
-- differing line (capped) when they differ.
function M.check(path, lines)
    local text = table.concat(lines, "\n") .. "\n"
    if os.getenv("APL_GOLDEN") == "update" then
        local f = assert(io.open(path, "wb"))
        f:write(text)
        f:close()
    end
    local f = assert(io.open(path, "rb"), "no golden " .. path .. ": write it with APL_GOLDEN=update (see the spec)")
    local want = f:read("*a")
    f:close()
    if want == text then
        return
    end
    os.execute("mkdir -p build/apl_golden")
    local now = "build/apl_golden/" .. path:match("[^/]+$")
    local nf = io.open(now, "wb")
    if nf then
        nf:write(text)
        nf:close()
    end
    local a, diff = {}, {}
    for l in want:gmatch("([^\n]*)\n") do
        a[#a + 1] = l
    end
    local section = "?"
    for i = 1, math.max(#a, #lines) do
        if (lines[i] or ""):match("^%[") then
            section = lines[i]
        end
        if a[i] ~= lines[i] and #diff < 20 then
            diff[#diff + 1] = ("line %d in %s\n  golden: %s\n  now:    %s"):format(
                i,
                section,
                tostring(a[i]),
                tostring(lines[i])
            )
        end
    end
    error(
        ("%s differs from the golden (`diff %s %s` for every hunk; the first %d differing lines below; a moved row needs a named cause, then APL_GOLDEN=update):\n%s"):format(
            path,
            path,
            now,
            #diff,
            table.concat(diff, "\n")
        ),
        2
    )
end

---------------------------------------------------------------------------------------------------------------------
-- A variant through the real paths: ImportSimcAPL on its text, then LoadScripts with that one priority as the only
-- pack (spec: the booted character's), so MarkPure, CheckWindows and LoadSequences run as for a player's import.

function M.variantDump(H, v, i, group)
    local Hk = H.Hekili
    local packs = Hk.DB.profile.packs
    local spec = packs[H.PACK or ""] and packs[H.PACK].spec
    local out = { ("[variant %d] %s"):format(i, v.kind) }
    append(out, M.serialize("text", v.text))
    local e0, p0 = #H.errors, #H.prints
    if v.direct then -- Hekili:ParseActionList on its own (whole unset: the window-name check runs), as an addon may call it
        local ok, got, warnings = pcall(Hk.ParseActionList, Hk, v.text)
        if not ok then
            append(out, M.serialize("parse_raised", stripLines(got)))
        else
            append(out, M.serialize("parse", got))
            append(out, M.serialize("warnings", warnings))
        end
        return out
    end
    local ok, lists, warnings = pcall(Hk.ImportSimcAPL, Hk, nil, nil, v.text)
    if not ok then
        append(out, M.serialize("import_raised", stripLines(lists)))
        return out
    end
    append(out, M.serialize("import", lists))
    append(out, M.serialize("warnings", canonWarnings(warnings)))
    -- one pack name per variant: the engine reports some errors once per script ID a session (State.lua's
    -- logged_state_errors, Scripts.lua's reported* tables), so a shared name would make a variant's errors depend on
    -- the variants and groups before it
    local name = ("T0 %s %d"):format(group or "variant", i)
    local saved = {}
    for k, p in pairs(packs) do
        saved[k] = p
        packs[k] = nil
    end
    packs[name] = { spec = spec, lists = lists, builtIn = false, profile = v.text }
    local okl, err = pcall(Hk.LoadScripts, Hk)
    if okl then
        append(out, M.compileDump(H, name))
    else
        -- which lines compiled before the raise follows the pairs order over the lists: only the raise is kept
        append(out, M.serialize("load_raised", stripLines(err)))
    end
    packs[name] = nil
    for k, p in pairs(saved) do
        packs[k] = p
    end
    if not okl then
        return out
    end
    local errs = {}
    for k = e0 + 1, #H.errors do
        errs[#errs + 1] = stripLines(H.errors[k])
    end
    table.sort(errs)
    append(out, M.serialize("errors", errs))
    local prints = {}
    for k = p0 + 1, #H.prints do
        prints[#prints + 1] = stripLines(H.prints[k])
    end
    table.sort(prints)
    append(out, M.serialize("prints", prints))
    return out
end

return M
