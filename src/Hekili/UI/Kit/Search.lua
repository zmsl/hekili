local _, ns = ...
-- UI/Kit/Search.lua (APL editor plan, lane K0): the kit's search and grouping helpers, pure (busted loads it after
-- Style.lua alone). K.Fold / K.Match: the accent-folding substring match the check-box grid and the search dialogs
-- share. K.GroupRows: groups of items in, flat rows out (sorted, filtered, empty groups dropped). Items are the
-- caller's, in the one shape a list row has (List.lua): { key, text, icon, tip, marker, disabled, ... }; an item is its
-- row, passed through whole; nothing here writes to them.

local K = ns.UIKit or {}
ns.UIKit = K

local ipairs, tostring, sort = ipairs, tostring, table.sort

-- UTF-8 Latin-1 capitals A-grave..Thorn to their small letters (lower() is byte-wise): the translated clients' names;
-- the multiplication sign (\195\151) has no small letter
local FOLD = {}
for b = 128, 158 do
    if b ~= 151 then
        FOLD["\195" .. string.char(b)] = "\195" .. string.char(b + 32)
    end
end

--- `s` in small letters, the Latin-1 capitals too.
function K.Fold(s)
    return (s:lower():gsub("\195[\128-\158]", FOLD))
end
local fold = K.Fold

--- Whether `text` holds `query` (case folded, plain text); an empty query matches everything.
function K.Match(query, text)
    return not query or query == "" or fold(text or ""):find(fold(query), 1, true) ~= nil
end

-- A small accented letter's base letter(s), for sorting only: \195\160 (a-grave) up to \195\191 (y-diaeresis).
local BASE = {}
do
    local bases = { "a", "a", "a", "a", "a", "a", "ae", "c", "e", "e", "e", "e", "i", "i", "i", "i" }
    for _, b in ipairs({ "d", "n", "o", "o", "o", "o", "o", false, "o", "u", "u", "u", "u", "y", "th", "y" }) do
        bases[#bases + 1] = b
    end
    for i, b in ipairs(bases) do
        BASE["\195" .. string.char(159 + i)] = b or nil
    end
end

--- What a shown name sorts by: in small letters, without accents.
function K.SortKey(label)
    return (fold(tostring(label or "")):gsub("\195[\160-\191]", BASE))
end

-- A sorted copy of `list` (`by`: nil or "none" keeps the order, "label" by shown name (`names`, else its text, label or sub), or
-- function(a, b)); equals keep their order (table.sort alone is not stable).
local function sorted(list, by, names)
    if not by or by == "none" then
        return list
    end
    local recs, out = {}, {}
    for i, v in ipairs(list) do
        recs[i] = { v = v, i = i, k = by == "label" and K.SortKey(names and names[v] or v.text or v.label or v.sub) or nil }
    end
    sort(recs, function(a, b)
        if by == "label" then
            if a.k ~= b.k then
                return a.k < b.k
            end
        elseif by(a.v, b.v) then
            return true
        elseif by(b.v, a.v) then
            return false
        end
        return a.i < b.i
    end)
    for i, r in ipairs(recs) do
        out[i] = r.v
    end
    return out
end

--- `groups` (as GroupRows takes them) in order, new tables: `o`: groupSort and itemSort ("label": by the shown name; "none"
--- or function(a, b); nil: the caller's order), names = { [item] = K.Fold of its plain name }, for texts with tokens. A
--- long list searched again and again is sorted once, here.
function K.SortGroups(groups, o)
    local out = {}
    for i, g in ipairs(sorted(groups, o.groupSort)) do
        out[i] = { label = g.label, sub = g.sub, items = sorted(g.items, o.itemSort, o.names) }
    end
    return out
end

--- Flat rows from `groups` ({ { label, sub, items = { item, ... } }, ... }; flat data is one group with neither): a
--- header row { header = true, text, sub } before each group (a `sub` alone is its text), then its items themselves. `o`: query (K.Match on
--- the item's text), filter = function(item), chip = { match = function(item) } (no match: every item), and SortGroups' own.
--- A group with no item left has no header.
function K.GroupRows(groups, o)
    o = o or {}
    local chip, filter, names = o.chip and o.chip.match, o.filter, o.names
    local query = fold(o.query or "") -- once, not for every item
    local rows = {}
    for _, g in ipairs(K.SortGroups(groups, o)) do
        local headed = not (g.label or g.sub)
        for _, item in ipairs(g.items) do
            local name = names and names[item] or fold(item.text or "")
            if (query == "" or name:find(query, 1, true)) and (not filter or filter(item)) and (not chip or chip(item)) then
                if not headed then
                    headed = true
                    rows[#rows + 1] = { header = true, text = g.label or g.sub, sub = g.label and g.sub or nil }
                end
                rows[#rows + 1] = item
            end
        end
    end
    return rows
end
