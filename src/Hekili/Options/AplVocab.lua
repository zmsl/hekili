local _, ns = ...
-- Options/AplVocab.lua (L2409, APL editor code design 2.4, 3.3; lane A1): what a condition or an entry can name here, as
-- the lists the editors offer and the lookup the contract reads. Pure (busted loads this file alone): plain rows in
-- (Options/AplInput.lua's Context reads them from the game), items out; it reads no registry, client, frame or contract.
--
-- ctx = { [kind] = { row, ... }, alias = { [kind] = { [other word] = key } } }; the kinds: ability, aura, talent, setting,
-- variable, list, window, potion, resource, toggle, scalar (a state name), table (a state name with fields).
-- Row, and Item (a row's own copy, with its kind and text):
--   key       the APL word; the only thing ever written into a text
--   label     its name from the client or a pack, `{spell:id}` / `{item:id}` tokens in it; nil: nobody names it
--   text      what a list shows: the label, else the key; two things of one name show their key too. The contract's words read `label`, the kit's lists `text`.
--   name      the label as plain text, for sorting and searching (a token is not readable); nil: the text
--   origin    "class" | "racial" | "general" (nil: the kind has no such split); category, the heading it is listed under in their place
--   type      "bool" | "number" | "seconds" | "count" | "percent" | "text" | "unknown"
--   doc, say  its words (Fields.lua "state", or a setting's tooltip); choices = { { key, text, write }, ... } of a setting:
--             `text` is plain, `write` goes into the condition (settings.x='help': the quotes are part of it);
--   fields    { [name] = { type, label, doc, say } } of a table; id, item (the client's), flags, used (entries)
--   hidden    known, so a text that names it is right, but in no list
-- Every item is the caller's to read, never to write.

local V = {}
ns.AplVocab = V

local pairs, ipairs, type, min, sort = pairs, ipairs, type, math.min, table.sort

local ORIGIN = { class = 1, racial = 2, general = 3 } -- the categories come behind them, by name

-- by the shown name, then by the word, so the order is the same on every open
local function byName(a, b)
    local x, y = a.sortKey, b.sortKey
    if x ~= y then
        return x < y
    end
    return a.key < b.key
end

local function lower(s)
    return s:lower()
end

-- one kind's rows as { items = { [key] = item }, list = the offered ones in shown order }
local function index(kind, rows, fold)
    local items, list, same, texts = {}, {}, {}, {}
    for _, row in ipairs(rows or {}) do
        if not items[row.key] then -- the first row of a word wins, as in the registries' merge
            local item = {}
            for k, v in pairs(row) do
                item[k] = v
            end
            item.kind, item.text = kind, row.label or row.key
            item.sortKey = fold(row.name or item.text)
            items[row.key] = item
            if not row.hidden then
                list[#list + 1] = item
                same[item.sortKey] = (same[item.sortKey] or 0) + 1
                texts[item.text] = (texts[item.text] or 0) + 1 -- one item the client has not loaded: its rows' names differ
            end
        end
    end
    for _, item in ipairs(list) do
        if same[item.sortKey] > 1 or texts[item.text] > 1 then
            item.text = item.text .. " (" .. item.key .. ")"
        end
    end
    sort(list, byName)
    return { items = items, list = list }
end

local function same(s)
    return s
end

--- The vocabulary of `ctx` (above). `fold(s)`: a text as it sorts (the kit's K.SortKey; nil: small letters); `plain(s)`: a heading
--- without its tokens (nil: it has none).
function V.Build(ctx, fold, plain)
    local vocab = {
        kinds = {},
        alias = ctx.alias or {},
        origins = ctx.origins or {},
        fold = fold or lower,
        plain = plain or same,
    }
    for kind, rows in pairs(ctx) do
        if kind ~= "alias" and kind ~= "origins" then
            vocab.kinds[kind] = index(kind, rows, vocab.fold)
        end
    end
    return vocab
end

local function byGroup(a, b)
    if a.rank ~= b.rank then
        return a.rank < b.rank
    end
    return a.name < b.name
end

--- The lookup the editors and the contract use (code design 3.3):
---   get( kind, key ) -> item or nil. Another word for a thing (an ability's copy) gives the thing's item: item.key is the
---     word the lists hold.
---   groups( kind, accept, first ) -> { { label, items = { item, ... } }, ... }: the offered items accept( item ) takes (nil:
---     all), of one kind or of several ({ kind, ... }), behind the caller's own items `first`: each heading once, the class's, the
---     race's and the general ones, then the categories by name; in a group by shown name. An item with neither is a general
---     one, and so is a category's one item of the same name; where all are, their group has no label. New on each call.
--- `extra`: { [kind] = { row, ... } } in place of the vocabulary's own (Edit Priority's own lists and variables).
function V.Names(vocab, extra)
    local kinds, alias = {}, vocab.alias
    for kind, k in pairs(vocab.kinds) do
        kinds[kind] = k
    end
    for kind, rows in pairs(extra or {}) do
        kinds[kind] = index(kind, rows, vocab.fold)
    end
    local names = {}

    function names.get(kind, key)
        local k = kinds[kind]
        if not k then
            return nil
        end
        return k.items[key] or alias[kind] and k.items[alias[kind][key]] or nil
    end

    function names.groups(kind, accept, first)
        local all, alone = {}, {} -- alone[category]: its one item has its name, so the heading would say nothing
        local function take(item)
            local c = item.category
            all[#all + 1] = item
            if c then
                alone[c] = alone[c] == nil and (item.label or item.text) == c -- `text` may have the word beside it
            end
        end
        for _, item in ipairs(first or {}) do
            take(item)
        end
        for _, one in ipairs(type(kind) == "table" and kind or { kind }) do
            for _, item in ipairs(kinds[one] and kinds[one].list or {}) do
                if not accept or accept(item) then
                    take(item)
                end
            end
        end
        local out, at, headed = {}, {}, false
        for _, item in ipairs(all) do
            local category = not alone[item.category or ""] and item.category or nil
            local known = ORIGIN[item.origin] and item.origin or nil
            local origin = known or "general"
            local label = category or vocab.origins[origin]
            local g = at[label or ""]
            if not g then
                g = { label = label, rank = 4, name = vocab.fold(vocab.plain(label or "")), items = {} }
                at[label or ""], out[#out + 1] = g, g
            end
            g.rank = min(g.rank, category and 4 or ORIGIN[origin])
            g.items[#g.items + 1] = item
            headed = headed or (category or known) ~= nil
        end
        sort(out, byGroup)
        for i, g in ipairs(out) do
            out[i] = { label = headed and g.label or nil, items = g.items }
        end
        return out
    end

    return names
end

-- the entries of `lists` in the lists' order: fn( entry, list name, place ), a sequence's members under its own place
local function each(lists, fn)
    local order = {}
    for name in pairs(lists or {}) do
        order[#order + 1] = name
    end
    sort(order)
    for _, name in ipairs(order) do
        for i, entry in ipairs(lists[name]) do
            fn(entry, name, i)
            for _, member in ipairs(entry.steps or {}) do
                fn(member, name, i)
            end
        end
    end
    return order
end

--- What a priority's own lists name: { list, variable, window } as rows. `where( list name, place )`: a variable's doc
--- (nil: none). A variable's or window's word belongs to the first entry that sets it.
--- What sets one is Apl.Declares' rule too (Engine/Schema/Apl.lua): change both.
function V.Own(lists, where)
    local own = { list = {}, variable = {}, window = {} }
    local seen = { variable = {}, window = {} }
    local function add(kind, key, doc)
        if key and key ~= "" and not seen[kind][key] then
            seen[kind][key] = true
            own[kind][#own[kind] + 1] = { key = key, doc = doc }
        end
    end
    local order = each(lists, function(entry, name, i)
        if entry.action == "variable" then
            add("variable", entry.var_name, where and where(name, i))
        elseif entry.action == "window" or entry.action == "sequence" or entry.action == "strict_sequence" then
            add("window", entry.window_name)
        end
    end)
    for _, name in ipairs(order) do
        own.list[#own.list + 1] = { key = name, hidden = name == "windows" or nil } -- its lines only declare windows
    end
    return own
end

--- V.Own's walk for the adapter's own count (AplInput.Context).
V.Each = each
