local addon, ns = ...
-- Options/PriorityTab.lua (L2409 lane E3V; D1): a whole priority from its Source tab. Open hands Edit Priority a copy of the action
-- lists; what the player accepts is a text, and it goes into the Source text alone. The Import button is the second click: Import
-- here is the one writer of a priority's lists from its text, and an entry whose line is the same stays the entry it was.

local I, E = ns.AplInput, ns.AplEditor
local Hekili = _G[addon]
local L = ns.L

local pairs, ipairs, type, rawget, tonumber, remove, concat =
    pairs, ipairs, type, rawget, tonumber, table.remove, table.concat

local T = {}
ns.PriorityTab = T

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
-- is; the lists in the order they come in; and each entry's place, `lines` = { { list, index, line, does = the entry's own text, above = the
-- lines over it that are no entry }, ..., foot = those under the last one }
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
            lines[#lines + 1] = { list = name, index = seen[name], line = n, does = does, above = above }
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
    local out = { lists = {}, foot = lines.foot, lost = {} }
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

-- What a text comes to once it is imported, as one text: two that only differ in spaces, comments or quotes are the same.
local reads, count = {}, 0
local function meaning(text)
    if not reads[text] then
        if count > 7 then
            wipe(reads)
            count = 0
        end
        reads[text], count = ns.Apl.Unparse((read(text))), count + 1
    end
    return reads[text]
end

-- The one writer ----------------------------------------------------------------------------------------------------------------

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

-- The lines of a Source text that are no entry, over the entries of the saved lists `old`; it need not be the text they came from.
-- `out`, those lists as the window gets them, has the words from it that Import dropped.
local function placed(lines, lists, old, out)
    local from = comments(lines, lists)
    local over = { lists = {}, foot = from.foot, lost = {} }
    local at = match(read(ns.Apl.Unparse(shown(old))), lists, unnamed) -- as Import writes it: nothing is replaced here
    for _, l in ipairs(lines) do
        local place, c = at[l.list][l.index], (from.lists[l.list] or {})[l.index]
        local entry = place and out[place.list][place.index]
        if entry then
            named(entry, l.does)
        end
        for key, v in pairs(c and c.says or {}) do
            if entry and entry[key] ~= nil and entry[key] ~= v then
                entry = nil -- it says something else by now, and Import would put these words in its place
            end
        end
        if c and entry then
            over.lists[place.list] = over.lists[place.list] or {}
            over.lists[place.list][place.index] = c
        elseif c then
            over.lost[#over.lost + 1] = l.line
        end
    end
    return over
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

-- The caller -------------------------------------------------------------------------------------------------------------------

local waiting = setmetatable({}, { __mode = "k" }) -- [a saved priority] = { the text accepted in this session, the lists it was made of }

-- rawget: a plain read makes a priority of a name there is none of
local function saved(pack)
    return rawget(Hekili.DB.profile.packs, pack)
end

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
    local running, w = ns.Apl.Unparse(shown(p.lists)), waiting[p]
    if meaning(p.profile) == meaning(running) then
        return nil
    end
    return w and w.text == p.profile and w.lists == running and "waiting" or "differs"
end

-- the line beside Import, and whether it is to be hidden. A blank text is told of once Import refused it: a new priority has none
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

local function ask(dlg, title, text, yes, go)
    ns.UIKit.Prompt.Open({
        title = title,
        text = text,
        parent = dlg,
        choices = {
            { key = "cancel", text = I.Strings().cancel, accept = false },
            { key = "go", text = yes },
        },
        onAccept = go,
        onCancel = function() end,
    })
    return true
end

--- Opens Edit Priority on the priority `pack`: on its action lists, or while an accepted text waits for Import, on that text;
--- o.copy = fn() -> the name of a copy of it, just saved. `source`: on the Source text, whatever runs.
function T.Open(pack, o, source)
    local p = saved(pack)
    if not p then
        return nil
    end
    local strings, names, state = I.Strings(), I.Names(p.spec, p.lists), T.State(pack)
    local text, lists = p.profile, shown(p.lists)
    local was = ns.Apl.Unparse(lists)
    local typed = type(text) == "string" and text or ""
    local known = {} -- the lines Import passes over that stand in it already
    for _, fault in ipairs((check(typed))) do
        known[fault.text or ""] = true
    end
    local _, order, lines = check(typed, known)
    local imported, over, places = read(typed), nil, nil
    source = source or state == "waiting"
    if source then
        lists, order, _, over = T.Parse(typed, known)
        places = lists and match(p.lists, imported, said)
    else
        over = placed(lines, imported, p.lists, lists)
    end
    local unread = not lists -- the player looks at it as it is, in the Text view
    lists = lists or shown(p.lists)
    local dlg
    local notice, actions = nil, {}
    if state then
        notice = source and line(pack) or L["Editing your action lists, not the Source text."]
    end
    -- what the player has in the window: accepted before, edited, or typed and not readable
    local function edited()
        local m = dlg.view.m
        return m.typed or m.changed and m.text or nil
    end
    -- the window again, on the priority `name`, with `more` in it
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
                    again("copy", name, source, more)
                end
            end,
        }
    end
    if state and not source then
        actions[#actions + 1] = {
            text = L["Edit Source Text Instead"],
            onClick = function()
                if dlg.readOnly then
                    return
                end
                local function go()
                    again("source", pack, true)
                end
                if not edited() then
                    return go()
                end
                ask(
                    dlg,
                    L["Edit Source Text Instead"],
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
        contract = ns.Apl,
        names = names,
        strings = strings,
        pack = I.CodePack(ns.Apl, names),
        info = I.Info(ns.Apl, names),
        evaluate = values(pack, places),
        confirm = state and not source and function(go) -- the Source text is the player's own, and not in the window
            return edited()
                and ask(
                    dlg,
                    L["Replace the Source text?"],
                    L["The Source text has changes that are not in your action lists. They will be lost."],
                    L["Replace"],
                    go
                )
        end or nil,
        onAccept = function(result)
            if not result.changed then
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
            p.profile = (result.text:gsub("%s+$", "")) -- its start stays: an indented line is one Import skips
            waiting[p] = { text = p.profile, lists = was }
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

-- the text in the Source box of `pack` when its own Accept is lit: the player typed it and has not accepted it
local function unaccepted(w, pack)
    local path = w.type == "MultiLineEditBox" and w:GetUserData("path")
    if path and path[#path] == "profile" and path[#path - 2] == pack and w.button:IsEnabled() then
        return w:GetText()
    end
    for _, child in ipairs(w.children or {}) do
        local text = unaccepted(child, pack)
        if text then
            return text
        end
    end
end

--- What stands in the Source box counts as accepted: for each button that draws the page of the priority `pack` again. An emptied
--- box says nothing: the saved text comes back.
function T.Take(pack)
    local w, p = LibStub("AceConfigDialog-3.0").OpenFrames[addon], saved(pack)
    local text = w and p and unaccepted(w, pack)
    if text and text:find("%S") then
        p.profile = (text:gsub("%s+$", ""))
    end
end

local MARK = "|TInterface\\COMMON\\Indicator-Yellow:0|t " -- the kit's mark of a changed setting

--- Puts the Edit button on the Source tab `args` of the priority `pack`, and, while the text is not what runs, a line beside its Import
--- button, which has the mark when an accepted text waits; `copy`: o.copy above.
function T.Host(args, pack, copy)
    args.editPriority = {
        type = "execute",
        name = L["Edit Priority"],
        desc = L["Edit this priority's action lists. Accept puts them into the Source text; Import puts that to use."],
        order = 3.5,
        width = 1,
        disabled = args.reimport.disabled,
        func = function()
            T.Take(pack)
            T.Open(pack, { copy = copy })
        end,
    }
    local import = args.reimport.func
    args.reimport.func = function(...)
        T.Take(pack)
        return import(...)
    end
    args.signature.args.date.set = function() -- it takes nothing, but its Accept draws the page again
        T.Take(pack)
    end
    -- Import stands beside it: under the text and its long notes it was out of view when Accept asks for it
    args.reimport.order, args.importWarningSpace.order, args.importWarning.order = 3.6, 3.61, 3.62
    local name = args.reimport.name
    args.reimport.name = function(...)
        return (T.State(pack) == "waiting" and MARK or "") .. name(...)
    end
    args.sourceState = {
        type = "description",
        name = function()
            return (T.State(pack) == "waiting" and MARK or "") .. "|cffffd100" .. line(pack) .. "|r"
        end,
        order = 3.62, -- the place of importWarning, which stands there for another spec alone
        width = 2.2,
        fontSize = "medium",
        hidden = function()
            local _, hidden = line(pack)
            return hidden == true
        end,
    }
end
