local addon, ns = ...
-- Options/PriorityTab.lua (L2409 lane E3V; D1): a whole priority from its Source tab. The Source text is what the player edits, in its
-- box or in Edit Priority; the Import button puts it to use: Import here is the one writer of a priority's lists from its text, and an
-- entry whose line is the same stays the entry it was. An edit on the Action Lists tab goes the other way (Follow).

local I, E = ns.AplInput, ns.AplEditor
local Hekili = _G[addon]
local AceGUI = LibStub("AceGUI-3.0")
local L = ns.L

local pairs, ipairs, next, type, rawget, tonumber, insert, remove, sort, concat =
    pairs, ipairs, next, type, rawget, tonumber, table.insert, table.remove, table.sort, table.concat

local T = {}
ns.PriorityTab = T

-- rawget: a plain read makes a priority of a name there is none of
local function saved(pack)
    return rawget(Hekili.DB.profile.packs, pack)
end

-- Text and lists ----------------------------------------------------------------------------------------------------------------

-- the lists as the window gets them
local function shown(lists)
    local out = {}
    for name, entries in pairs(lists) do
        out[name] = {}
        for i, entry in ipairs(entries) do
            out[name][i] = ns.EntryTab.Shown(entry)
        end
    end
    return out
end

-- quotes round a whole line, or round all after its `=`; the importer drops those round an option's value, and quotes inside a
-- condition or a label stay
local function clean(text)
    text = ("\n" .. text)
        :gsub('(\n[ +"]*actions[^\n=]*=/?)([^\n]*)', function(head, rest)
            local open = head:find('"', 1, true) or rest:find('^"') and not rest:find('^"[^",:]*"')
            if open then
                rest = rest:gsub('^"', ""):gsub('"([^"]*)$', "%1")
            end
            return head:gsub('"', "") .. rest
        end)
        :gsub('(\n)"(#[^\n]*)"', "%1%2")
    return text:sub(2)
end

-- Import's reading of `text`: the lists as they would be saved, and its log. The Import page's own log stays.
local function read(text)
    local log = Hekili.ImporterData.warnings
    local lists, warnings = Hekili:ImportSimcAPL(nil, nil, clean(text))
    Hekili.ImporterData.warnings = log
    return lists, warnings
end

-- What Import makes of each line of `text`: the lines it would pass over, as issues, but for those in `known`, which are kept as a # line
-- is; the lists in the order they come in; and each entry's place, `lines` = { { list, index, line, does = the entry's own text, head = what is before that,
-- above = the lines over it that are no entry }, ..., foot = those under the last one }
local function check(text, known)
    local faults, order, seen, n = {}, {}, {}, 0
    local lines, above = {}, {}
    for line in (clean(text) .. "\n"):gmatch("([^\n]*)\n") do
        n = n + 1
        local name, does = line:match("^[ +]?actions%.(%S-)%+?=/?(.*)$") -- as Import finds them: any name without a blank
        if not name then
            name, does = "default", line:match("^[ +]?actions%+?=/?(.*)$")
        end
        if does then
            if not seen[name] then
                order[#order + 1], seen[name] = name, 0
            end
            seen[name] = seen[name] + 1
            lines[#lines + 1] = {
                list = name,
                index = seen[name],
                line = n,
                head = line:sub(1, #line - #does),
                does = does,
                above = above,
            }
            above = {}
        elseif line:find("^#") or known and known[line] then
            above[#above + 1] = line
        elseif line:find("%S") then
            faults[#faults + 1] = { severity = "error", code = "no_entry", line = n, text = line }
        end
    end
    if not (order[1] or faults[1]) then
        faults[1] = { severity = "error", code = "no_entry", line = 1 }
    end
    lines.foot = above[1] and concat(above, "\n")
    return faults, order, lines
end

-- What the model gets of the lines of a text that are no entry ( check's `lines` ), which reads as `lists`: PriorityModel's `comments`,
-- each at its entry's place in the text.
local function comments(lines, lists)
    local out = { lists = {}, foot = lines.foot }
    for _, l in ipairs(lines) do
        if l.above[1] then
            local rest, words, says = {}, nil, nil
            for _, line in ipairs(l.above) do
                local said = line:match("^# (.+)")
                if said then
                    words = words and words .. " " .. said or said
                else
                    rest[#rest + 1] = line
                end
            end
            if words then -- Import makes the entry's description of these, and of what is before a `::` its caption
                local entry = ns.EntryTab.Shown(lists[l.list][l.index])
                says = { description = entry.description, caption = words:find(".::") and entry.caption or nil }
            end
            out.lists[l.list] = out.lists[l.list] or {}
            out.lists[l.list][l.index] = {
                text = concat(l.above, "\n"),
                says = says,
                rest = says and rest[1] and concat(rest, "\n") or nil,
                line = l.line,
            }
        end
    end
    return out
end

-- Import drops the word of a line it does not know (flask, a use_item of no item here): the window's `entry` gets it from the line.
local function named(entry, line)
    local said = ns.Apl.ParseLine(line)
    entry.action = entry.action or said.action
    for i, step in ipairs(entry.steps or {}) do
        step.action = step.action or said.steps and said.steps[i] and said.steps[i].action
    end
end

-- Import switches off an entry that opens a window which is not in the text; `out`, the window's lists, have it as its line says: the
-- window may come in a line the player has yet to type. Issues says what Import does.
local function unmade(out, lines)
    local made = {}
    for _, entries in pairs(out) do
        for _, entry in ipairs(entries) do
            local kind, name = ns.Apl.Declares(entry)
            if kind == "window" and entry.enabled ~= false then
                made[name] = true
            end
        end
    end
    for _, l in ipairs(lines) do
        local entry = out[l.list][l.index]
        local name = not ns.Apl.Declares(entry) and entry.window_name
        if name and not made[name] and entry.enabled == false and ns.Apl.ParseLine(l.does).enabled == nil then
            entry.enabled = true
        end
    end
end

--- The window's parseText: the lists of `text` and their order; nil, nil and the issues, each with its line, when Import would lose
--- a part of it that is not in `known` ( { [a line] = true } ). The fourth: its lines that are no entry.
function T.Parse(text, known)
    local faults, order, lines = check(text, known)
    if faults[1] then
        return nil, nil, faults
    end
    local lists = read(text)
    local out = shown(lists)
    for _, l in ipairs(lines) do
        named(out[l.list][l.index], l.does)
    end
    unmade(out, lines)
    return out, order, nil, comments(lines, lists)
end

-- What a text comes to once it is imported: { lists, text = the same as one text }. Two that only differ in spaces, comments or quotes
-- have the same. To read, never to write: it is kept.
local reads, count = {}, 0
local function reading(text)
    if not reads[text] then
        if count > 7 then
            wipe(reads)
            count = 0
        end
        local lists = read(text)
        reads[text], count = { lists = lists, text = ns.Apl.Unparse(lists) }, count + 1
    end
    return reads[text]
end

-- whether a text comes to the lists `lists` (text form)
local function means(text, lists)
    return reading(text).text == reading(ns.Apl.Unparse(lists)).text
end

-- Import: the one writer of the lists ------------------------------------------------------------------------------------------

-- the options whose value is the player's own words, or a name
local WORDS, OWN = {}, { input = true, icon = true, select = true }
for key, row in pairs(ns.Apl.KEYS) do
    WORDS[#WORDS + 1] = OWN[row.control] and key or nil
end

-- the words of `entry` and of a sequence's members, as Import writes them
local function wordsOf(entry)
    local out = {}
    for i, key in ipairs(WORDS) do
        out[i] = entry[key] ~= nil and ns.Apl.LineText({ [key] = entry[key] }) or ""
    end
    for _, step in ipairs(entry.steps or {}) do
        out[#out + 1] = wordsOf(step)
    end
    return concat(out, "\n")
end

-- an entry's line but for its spelling, as the engine takes it: that is blanks beside a sign, or a run of |, in a condition; in the
-- player's words there is none
local function said(entry)
    entry = ns.EntryTab.Shown(entry)
    if entry.action == "variable" then
        entry.op = entry.op or "set" -- as Import writes it
    end
    local line = ns.Apl.LineText(entry):gsub("%s+", " "):gsub(" ?([^%w_%. ]) ?", "%1"):gsub("|+", "|")
    return line .. "\n" .. wordsOf(entry)
end

-- Which entries of the lists `old` are those of `new`: { [list] = { [index] = { list, index } in `old` } }, by what says( entry ) makes
-- of each. One in its own list comes before one that moved.
local function match(old, new, says)
    local left = {} -- [list .. line] = the entries that are still to be found; [line] = the same of every list
    local function put(key, place)
        left[key] = left[key] or {}
        left[key][#left[key] + 1] = place
    end
    for name, entries in pairs(old) do
        for i, entry in ipairs(entries) do
            local line, place = says(entry), { list = name, index = i }
            put(name .. "\n" .. line, place)
            put(line, place)
        end
    end
    local found, taken = {}, {}
    local function look(own)
        for name, entries in pairs(new) do
            found[name] = found[name] or {}
            for i, entry in ipairs(entries) do
                local from = not found[name][i] and left[(own and name .. "\n" or "") .. says(entry)]
                while from and from[1] and not found[name][i] do
                    local place = remove(from, 1)
                    if not taken[place] then
                        taken[place], found[name][i] = true, place
                    end
                end
            end
        end
    end
    look(true)
    look(false)
    return found
end

-- Puts the entries of `old` in place of those in `new` with the same line: they keep their spelling, and what a line does not
-- say. One that Import corrects, or switches off, is the new one. True: the lists are not the same as before.
local function keep(old, new)
    local changed = false
    for name, places in pairs(match(old, new, said)) do
        changed = changed or not old[name] or #old[name] ~= #new[name]
        for i in ipairs(new[name]) do
            local at = places[i]
            new[name][i] = at and old[at.list][at.index] or new[name][i]
            changed = changed or new[name][i] ~= old[name][i]
        end
    end
    for name in pairs(old) do
        changed = changed or not new[name]
    end
    return changed
end

-- an entry's line without the options its # lines may give it
local function unnamed(entry)
    local caption, description = entry.caption, entry.description
    entry.caption, entry.description = nil, nil
    local line = ns.Apl.LineText(entry)
    entry.caption, entry.description = caption, description
    return line
end

local NONE = L["Nothing was imported: the Source text has no entry."]

-- no line of the priority's Source text is an entry with something in it
local function bare(p)
    local _, _, lines = check(p.profile or "")
    for _, l in ipairs(lines) do
        if l.does:find("%S") then
            return false
        end
    end
    return true
end

--- Imports the Source text of the saved priority `p` into its action lists. True when they are not what they were: only then it
--- has a new date. A text without an entry is refused: it would clear them.
function T.Import(p)
    if bare(p) then
        p.warnings = NONE
        return false
    end
    local lists, warnings = read(p.profile)
    local changed = keep(p.lists, lists)
    if changed then
        wipe(p.lists)
        for name, entries in pairs(lists) do
            p.lists[name] = entries
        end
        p.date = tonumber(date("%Y%m%d.%H%M%S"))
    end
    p.warnings = warnings
    return changed
end

-- The other way: the Source text says what the lists say -------------------------------------------------------------------------

-- `over` without the lines Import makes a caption or a description of
local function wordless(over)
    local out = {}
    for _, line in ipairs(over) do
        if not line:find('^"?# .') then
            out[#out + 1] = line
        end
    end
    return out
end

-- a list's entries are few: a plain search
local function indexOf(seq, item)
    for n, x in ipairs(seq) do
        if x == item then
            return n
        end
    end
end

-- `text`, made to say what the saved lists `now` say. `lines`: check's of it, each with was = said( its entry ); from[ list ][ index ]: the
-- line that entry of `now` had, nil for a new one. An entry that is what its line says keeps the line to the letter, and its # lines
-- go where it goes; every other line of the text stays where it is. again[ list ][ index ]: that entry's line is written anew.
local function rewrite(text, lines, now, from, again)
    local raw, seq, items, first, stays = {}, {}, {}, {}, {}
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        raw[#raw + 1] = line
    end
    local over, last = comments(lines, reading(text).lists).lists, 0
    for _, l in ipairs(lines) do
        local item = { list = l.list, line = l, over = {}, head = l.head, text = raw[l.line] }
        for n = last + 1, l.line - 1 do
            if item.over[1] or raw[n]:find('^"?#') then
                insert(item.over, raw[n])
            else
                insert(seq, { text = raw[n] })
            end
        end
        insert(seq, item)
        items[l], first[l.list], last = item, first[l.list] or item, l.line
    end

    local names, rows = {}, {}
    for name, entries in pairs(now) do
        names[#names + 1], rows[name] = name, {}
        for i, saved_ in ipairs(entries) do
            local l, entry = from[name] and from[name][i], ns.EntryTab.Shown(saved_)
            local item = l and items[l] or { over = {} }
            if l and l.list ~= name then -- its line is one of another list now
                item, item.over = { over = item.over }, {}
            end
            if not item.line or l.was ~= said(saved_) or again and again[name] and again[name][i] then
                if l then
                    named(entry, l.does)
                end
                local line = ns.Apl.LineText(entry)
                local above = l and over[l.list] and over[l.list][l.index]
                local says, other = above and above.says or {}, false
                for key, v in pairs(says) do
                    other = other or entry[key] ~= v
                end
                if other then
                    item.over = wordless(item.over)
                else
                    for key in pairs(says) do
                        entry[key] = nil
                    end
                    line = ns.Apl.LineText(entry)
                end
                item.text, item.does = nil, line
            else
                item.does = l.does
            end
            -- Import writes a switched-off Wait into an empty one of these
            local empty = not l and #entries == 1 and item.does == "wait,enabled=0"
            if not (empty and (name == "default" or name == "precombat")) then
                insert(rows[name], item)
                stays[item] = true
            end
        end
    end
    if rows.default and not next(stays) then -- Import refuses a text without an entry
        rows.default = { { over = {}, does = "wait,enabled=0" } }
    end
    for n = #seq, 1, -1 do
        if seq[n].line and not stays[seq[n]] then
            local kept = wordless(remove(seq, n).over)
            for i = #kept, 1, -1 do
                insert(seq, n, { text = kept[i] })
            end
        end
    end
    sort(names)
    for _, name in ipairs(names) do
        -- the lines that were there share their places out; a new one stands under the entry before it
        local stay, n = {}, 0
        for _, item in ipairs(rows[name]) do
            stay[#stay + 1] = item.line and item or nil
        end
        for at, item in ipairs(seq) do
            if item.list == name then
                n = n + 1
                seq[at] = stay[n]
            end
        end
        for i, item in ipairs(rows[name]) do
            if not item.line then
                local under, over_ = indexOf(seq, rows[name][i - 1]), indexOf(seq, stay[1])
                insert(seq, under and under + 1 or over_ or #seq + 1, item)
            end
        end
        local own = name == "default" and "actions" or "actions." .. name
        for i, item in ipairs(rows[name]) do
            local head = item.head or own .. "+=/"
            if i == 1 and item ~= first[name] then
                head = first[name] and first[name].line.head or own .. "="
            elseif i > 1 and item == first[name] and not head:find("+=", 1, true) then
                head = own .. "+=/"
            end
            if not item.text or head ~= item.head then
                item.text = head .. item.does
            end
        end
    end

    local out = {}
    for _, item in ipairs(seq) do
        for _, line in ipairs(item.over or {}) do
            out[#out + 1] = line
        end
        out[#out + 1] = item.text
    end
    for n = last + 1, #raw do
        out[#out + 1] = raw[n]
    end
    return concat(out, "\n")
end

-- The Source text `text` as rewrite makes it of the lists `now`, or nil when Import would not make those of it.
local function told(text, lines, now, from)
    local want, again, more = shown(now), {}, true
    local new = rewrite(text, lines, now, from)
    while not means(new, want) do
        if not more then
            return nil
        end
        more = false
        -- Import takes an entry otherwise than its line says it: a window it needs came or went, or the first of two sequences with one
        -- name. Said in one line, that may make it so for the next.
        local is, should = reading(new).lists, reading(ns.Apl.Unparse(want)).lists
        for name, entries in pairs(should) do
            again[name] = again[name] or {}
            for i, entry in ipairs(entries) do
                local got = is[name] and is[name][i]
                if not again[name][i] and (not got or said(got) ~= said(entry)) then
                    again[name][i], more = true, true
                end
            end
        end
        new = rewrite(text, lines, now, from, again)
    end
    return new
end

-- the lines of the Source text of `p` by their entry, when that is what its lists say; else nil
local function inStep(p)
    local text = p.profile
    if type(text) ~= "string" or not text:find("%S") or not means(text, shown(p.lists)) then
        return nil
    end
    local _, _, lines = check(text)
    local own = {}
    for _, l in ipairs(lines) do
        local entry = (rawget(p.lists, l.list) or {})[l.index]
        if entry then
            -- of a word it has no ability for Import tells nothing: another word is another text
            local got = reading(text).lists[l.list][l.index]
            if entry.action and not got.action and ns.Apl.ParseLine(l.does).action ~= entry.action then
                return nil
            end
            l.was, own[entry] = said(entry), l
        end
    end
    return lines, own
end

--- Runs `edit`, an edit of the action lists of the priority `pack` on their tab. Where its Source text said what the lists say, it does so after
--- it as well; where not, the edit is in the lists alone.
function T.Follow(pack, edit)
    local p = saved(pack)
    local text, lines, own = p and p.profile, nil, nil
    if p then
        lines, own = inStep(p)
    end
    edit()
    if not lines then
        return
    end
    local from = {}
    for name, entries in pairs(p.lists) do
        from[name] = {}
        for i, entry in ipairs(entries) do
            from[name][i] = own[entry]
        end
    end
    p.profile = told(text, lines, p.lists, from) or text
end

local WORDS_SHOWN = 80 -- bytes of a comment that a question shows

--- What the Action Lists tab asks before it deletes the entry at `list`, `index`, or the whole `list` (index nil): with the words over what goes
--- that go from the Source text too (wordless).
function T.DeleteQuestion(pack, list, index)
    local p, words = saved(pack), {}
    local ask = index and L["Delete this entry?"] or L["Delete this action list?"]
    for _, l in ipairs(p and inStep(p) or words) do
        for _, line in ipairs(l.list == list and (not index or l.index == index) and l.above or {}) do
            words[#words + 1] = line:match("^# (.+)")
        end
    end
    if not words[1] then
        return ask
    end
    local text = concat(words, " "):gsub("%s+", " "):gsub("||", "|") -- the box saves a | as two
    if #text > WORDS_SHOWN then
        text = text:sub(1, WORDS_SHOWN):gsub("[\192-\255]?[\128-\191]*$", "") .. "..." -- no half letter
    end
    return ask .. "\n\n" .. L["Its comment in the Source text will be deleted too: %s"]:format((text:gsub("|", "||")))
end

-- Edit Priority's `write`: an edit there goes into the text it is on as one on the Action Lists tab does
local function writer(known)
    local base, lines, by
    return function(text, lists, places)
        if text ~= base then -- just read: each entry is what its line says
            base, by, lines = text, {}, select(3, check(text, known))
            for _, l in ipairs(lines) do
                by[l.list] = by[l.list] or {}
                by[l.list][l.index], l.was = l, said(lists[l.list][l.index])
            end
            return text
        end
        local from = {}
        for name, entries in pairs(lists) do
            from[name] = {}
            for i in ipairs(entries) do
                local at = places[name][i]
                from[name][i] = at and by[at.list] and by[at.list][at.index] -- Import's own Wait has no line
            end
        end
        return told(text, lines, lists, from)
    end
end

-- What the action lists of `p` say, as a text; the lines of its Source text that say the same stay as they are.
local function ofLists(p)
    local plain, text = ns.Apl.Unparse(shown(p.lists)), p.profile
    if type(text) ~= "string" or not text:find("%S") then
        return plain
    end
    local _, _, lines = check(text)
    local lists, by, from = reading(text).lists, {}, {}
    for _, l in ipairs(lines) do
        by[l.list] = by[l.list] or {}
        by[l.list][l.index], l.was = l, said(lists[l.list][l.index])
    end
    for name, places in pairs(match(lists, reading(plain).lists, unnamed)) do
        from[name] = {}
        for i, at in pairs(places) do
            from[name][i] = by[at.list] and by[at.list][at.index]
        end
    end
    return told(text, lines, p.lists, from) or plain
end

-- The caller -------------------------------------------------------------------------------------------------------------------

local waiting = setmetatable({}, { __mode = "k" }) -- [a saved priority] = { the text accepted in this session, the lists it was made of }

--- How the Source text and the action lists of a priority stand: "waiting" (accepted, not imported), "differs", or nil: the same.
function T.State(pack)
    local p = saved(pack)
    if
        not p
        or type(p.profile) ~= "string"
        or not p.profile:find("%S")
        or p.spec ~= Hekili.Engine.Output.status.specID
    then
        return nil
    end
    local lists, w = shown(p.lists), waiting[p]
    if means(p.profile, lists) then
        return nil
    end
    return w and w.text == p.profile and w.lists == ns.Apl.Unparse(lists) and "waiting" or "differs"
end

-- the line beside Import, and whether there is none to show. A blank text is told of once Import refused it: a new priority has none
local function line(pack)
    local p, state = saved(pack), T.State(pack)
    if state == "waiting" then
        return L["Changes not imported yet. Press Import to use them."]
    elseif p and p.spec == Hekili.Engine.Output.status.specID and (state or p.warnings == NONE) and bare(p) then
        return NONE
    end
    return L["This text differs from your action lists. Import replaces them."], state == nil
end

-- the values now of the entry at list, index: one reader for each option, kept. `places` (nil: it stands there): match's, where it does
local function values(pack, places)
    local readers = {}
    return function(texts, key, list, index)
        if places then
            local place = places[list] and places[list][index]
            if not place then
                return {} -- it is not in play
            end
            list, index = place.list, place.index
        end
        local at = list .. "\n" .. index .. "\n" .. (key or "")
        readers[at] = readers[at] or I.Evaluate(pack, list, index, key ~= "criteria" and key or nil)
        return readers[at](texts)
    end
end

local function ask(parent, title, text, yes, go)
    return ns.UIKit.Prompt.Open({
        title = title,
        text = text,
        parent = parent,
        choices = {
            { key = "cancel", text = I.Strings().cancel, accept = false },
            { key = "go", text = yes },
        },
        onAccept = go,
        onCancel = function() end,
    })
end

--- Opens Edit Priority on the Source text of the priority `pack`, or on `start` in its place; without a text, on what its action lists say.
--- o.copy = fn() -> the name of a copy of it, just saved.
function T.Open(pack, o, start)
    local p = saved(pack)
    if not p then
        return nil
    end
    local strings, names, text = I.Strings(), I.Names(p.spec, p.lists), p.profile
    local blank = not (type(text) == "string" and text:find("%S"))
    local typed, was = start or blank and ofLists(p) or text, ns.Apl.Unparse(shown(p.lists))
    -- a | typed in the Source box is || in its text; the window has it as the player reads it, and a line that comes back gets its own again
    local own = {}
    typed = typed:gsub("[^\n]+", function(s)
        local plain = s:gsub("||", "|")
        own[plain] = s
        return plain
    end)
    local known = {} -- the lines Import passes over that stand in it already
    for _, fault in ipairs((check(typed))) do
        known[fault.text or ""] = true
    end
    local lists, order, _, over = T.Parse(typed, known)
    local places = lists and match(p.lists, read(typed), said)
    local unread = not lists -- the player looks at it as it is, in the Text view
    lists = lists or shown(p.lists)
    local dlg
    local state, actions = not start and T.State(pack), {}
    local notice = state and line(pack) or nil
    -- what the player has in the window: accepted before, edited, or typed and not readable
    local function edited()
        local m = dlg.view.m
        return m.typed or (m.changed or start) and m.text or nil
    end
    -- the window again, on the priority `name`, from `from`, with `more` in it
    local function again(how, name, from, more)
        dlg:Close(how)
        local new = T.Open(name, o, from)
        if new and more then
            new.view:Type(more)
        end
    end
    if p.builtIn then
        notice = strings.built_in .. (notice and "\n" .. notice or "")
        actions[1] = {
            text = L["Copy Priority"],
            onClick = function()
                if not dlg.readOnly then
                    -- the copy is of what is saved; what was edited here goes on in it
                    local more, name = edited(), o.copy()
                    waiting[saved(name)] = waiting[p]
                    again("copy", name, nil, more)
                end
            end,
        }
    end
    if state == "differs" then
        actions[#actions + 1] = {
            text = L["Start from My Action Lists"],
            tip = L["Fills this window with what your action lists say. Comments over entries you no longer have go too."],
            onClick = function()
                if dlg.readOnly then
                    return
                end
                local function go()
                    again("lists", pack, ofLists(p))
                end
                if not edited() then
                    return go()
                end
                ask(
                    dlg,
                    L["Start from My Action Lists"],
                    L["Your changes in this window will be lost."],
                    L["Discard Changes"],
                    go
                )
            end,
        }
    end
    dlg = E.EditPriority.Open({
        title = strings.edit_priority,
        subtitle = pack,
        notice = notice,
        noticeActions = actions[1] and actions or nil,
        parent = LibStub("AceConfigDialog-3.0").OpenFrames[addon],
        lists = lists,
        order = order and order[1] and order or nil,
        comments = over,
        select = { list = "default", index = 1 },
        parseText = function(s)
            return T.Parse(s, known)
        end,
        source = not unread and typed or nil,
        write = writer(known),
        contract = ns.Apl,
        names = names,
        strings = strings,
        pack = I.CodePack(ns.Apl, names),
        info = I.Info(ns.Apl, names),
        evaluate = values(pack, places),
        onAccept = function(result)
            if not (result.changed or start) then
                return
            end
            -- the priority the window was opened on, whatever its name is now; another profile has others
            local there = false
            for _, q in pairs(Hekili.DB.profile.packs) do
                there = there or q == p
            end
            if not there or p.profile ~= text or ns.Apl.Unparse(shown(p.lists)) ~= was then
                Hekili:Print(L["This priority is not the one you opened any more. Nothing was changed."])
                return
            end
            p.profile = result.text:gsub("[^\n]+", own)
            if state ~= "differs" then -- else Import still takes away what the text never said
                waiting[p] = { text = p.profile, lists = was }
            end
            LibStub("AceConfigRegistry-3.0"):NotifyChange(addon)
        end,
        onCancel = function() end,
    })
    if dlg then
        I.Watch(dlg)
        if unread then
            dlg.view:Type(typed)
        end
    end
    return dlg
end

local question -- the last one asked before a delete

--- Another profile, another specialization, a fight: the question goes, and nothing is deleted.
function T.DropQuestion()
    if question then
        question:Close()
        question = nil
    end
end
ns.RegisterEvent("PLAYER_REGEN_DISABLED", T.DropQuestion)

--- Asks over the options window, and on Delete takes the entry at `list`, `index` of the priority `pack` away, or the whole `list` (index nil).
--- It is the one that was asked about, wherever it stands by then; no question, no delete. done( its place, how many are left ).
function T.AskDelete(pack, list, index, done)
    local p, window = saved(pack), LibStub("AceConfigDialog-3.0").OpenFrames[addon]
    local entries = p and rawget(p.lists, list)
    local asked = entries and (not index and entries or entries[index])
    local text = window and asked and T.DeleteQuestion(pack, list, index)
    if not text then
        return
    end
    local function go()
        local now, at = saved(pack) == p and rawget(p.lists, list) or {}, nil
        for i, entry in ipairs(now) do
            at = at or entry == asked and i
        end
        if not index and now ~= asked then
            Hekili:Print(L["This priority is not the one you opened any more. Nothing was changed."])
            return
        elseif index and not at then
            Hekili:Print(L["This entry is no longer in the priority. Nothing was changed."])
            return
        elseif index and #now < 2 then
            Hekili:Print(L["An action list needs at least one entry."])
            return
        end
        T.Follow(pack, function()
            if index then
                remove(now, at)
            else
                p.lists[list] = nil
            end
            done(at, #now)
            Hekili:LoadScripts()
            Hekili:ReviewPacks() -- the new lists and entries active now, not when the options close
        end)
        LibStub("AceConfigRegistry-3.0"):NotifyChange(addon)
    end
    local title = index and L["Delete Entry"] or L["Delete this Action List"]
    local dlg = ask(window, title, text, I.Strings().delete, go)
    if dlg then -- else another dialog is over the window
        question = dlg
        I.Watch(dlg) -- asked in a fight: to read, until it ends
    end
end

local STANDS = { sourceState = true, reimport = true } -- the options of the Source tab that say how the text stands

-- The Source box: the pages' large text box without its Accept. What was typed goes to the option's `set` once the box loses the keys, or goes with its
-- page; `set` returns the text to show. Never by AceConfig's own way: that draws the page again within the click, under the clicked button.
AceGUI:RegisterWidgetType("HekiliSourceBox", function()
    local w = AceGUI.WidgetRegistry[ns.UIKit.PageControls.multiline]()
    local acquire, release, setText = w.OnAcquire, w.OnRelease, w.SetText
    local given -- the text the box was given: what is there now is the player's when it is another one
    local function leave()
        local option, text = w:GetUserData("option"), w:GetText()
        if option and text ~= given then
            given = text
            w:SetText(option.set(nil, text))
            C_Timer.After(0, function() -- the line and the mark in place: a page drawn again takes the keys from the box the player went to
                local page = w.parent
                for _, c in ipairs(page and page.children or {}) do
                    local option, path = c:GetUserData("option"), c:GetUserData("path")
                    if path and STANDS[path[#path]] then
                        c:SetText(option.name())
                    end
                end
                if page then
                    page:DoLayout()
                end
            end)
        end
    end
    w.type = "HekiliSourceBox"
    w.OnAcquire = function(self)
        acquire(self)
        self:DisableButton(true)
        given = self:GetText()
    end
    w.OnRelease = function(self)
        leave()
        release(self)
    end
    w.SetText = function(self, text)
        setText(self, text)
        given = self:GetText()
    end
    w.editBox:HookScript("OnEditFocusLost", function(box)
        box:UnregisterEvent("PLAYER_LOGOUT")
        leave()
    end)
    w.editBox:HookScript("OnEditFocusGained", function(box) -- a reload or logout takes no keys from it first
        box:RegisterEvent("PLAYER_LOGOUT")
    end)
    w.editBox:SetScript("OnEvent", leave)
    return w
end, 1)

local MARK = "|TInterface\\COMMON\\Indicator-Yellow:0|t " -- the kit's mark of a changed setting

--- Puts the Edit button on the Source tab `args` of the priority `pack`, and, while the text is not what runs, a line beside its Import
--- button, which has the mark when an accepted text waits; `copy`: o.copy above. The buttons of its Action Lists tab `tab` that change a list
--- take the Source text along (the two that delete ask first: AskDelete).
function T.Host(args, pack, copy, tab)
    for _, button in ipairs({
        tab.moveUpBtn,
        tab.moveDownBtn,
        tab.newActionBtn,
        tab.newListGroup.args.createList,
        tab.newActionGroup.args.createEntry,
    }) do
        local func = button.func
        button.func = function()
            T.Follow(pack, func)
        end
    end
    args.editPriority = {
        type = "execute",
        name = L["Edit Priority"],
        desc = L["Edit this priority's Source text. Import puts it to use."],
        order = 3.5,
        width = 1,
        disabled = args.reimport.disabled,
        func = function()
            T.Open(pack, { copy = copy })
        end,
    }
    args.profile.dialogControl = "HekiliSourceBox"
    local p -- the priority whose text the box has: under the caret the specialization may bring another profile, with one of that name
    args.profile.get = function()
        p = saved(pack)
        return p and p.profile
    end
    args.profile.set = function(_, text) -- an emptied box says nothing
        if p and text:find("%S") then
            p.profile = (text:gsub("%s+$", "")) -- its start stays: an indented line is one Import skips
        end
        return p and p.profile or ""
    end
    -- Import stands beside it: under the text and its long notes it was out of view
    args.reimport.order, args.importWarningSpace.order, args.importWarning.order = 3.6, 3.61, 3.62
    local name = args.reimport.name
    args.reimport.name = function(...)
        if not saved(pack) then
            return L["Import"] -- the profile that is there now has none of that name
        end
        return (T.State(pack) == "waiting" and MARK or "") .. name(...)
    end
    args.sourceState = {
        type = "description",
        name = function() -- nothing in step, never hidden: the box writes it without drawing the page again
            local text, none = line(pack)
            return none and "" or (T.State(pack) == "waiting" and MARK or "") .. "|cffffd100" .. text .. "|r"
        end,
        order = 3.62, -- the place of importWarning, which stands there for another spec alone
        width = 2.2,
        fontSize = "medium",
    }
end
