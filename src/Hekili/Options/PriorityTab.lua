local addon, ns = ...
-- Options/PriorityTab.lua (L2409 lane E3V; D1): a whole priority from its Source tab. Open hands Edit Priority a copy of the action
-- lists; what the player accepts is a text, and it goes into the Source text alone. The Import button is the second click: Import
-- here is the one writer of a priority's lists from its text, and an entry whose line is the same stays the entry it was.

local I, E = ns.AplInput, ns.AplEditor
local Hekili = _G[addon]
local L = ns.L

local pairs, ipairs, type, rawget, select, tonumber, remove, sort, concat =
    pairs, ipairs, type, rawget, select, tonumber, table.remove, table.sort, table.concat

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

-- the lines Import would pass over without a word, as issues; the lists in the order they come in; and each entry's place, `lines` = {
-- { list, index, line, above = the # lines over it }, ..., foot = the # lines under the last one }
local function check(text)
    local faults, order, seen, n = {}, {}, {}, 0
    local lines, above = {}, {}
    for line in (clean(text) .. "\n"):gmatch("([^\n]*)\n") do
        n = n + 1
        local name, does = line:match("^[ +]?actions%.([^%s=+]+)%+?=/?(.*)$")
        if not name then
            name, does = "default", line:match("^[ +]?actions%+?=/?(.*)$")
        end
        if does then
            if not seen[name] then
                order[#order + 1], seen[name] = name, 0
            end
            seen[name] = seen[name] + 1
            lines[#lines + 1] = { list = name, index = seen[name], line = n, above = above }
            above = {}
            if not does:find("^[%w_]") then
                faults[#faults + 1] = { severity = "error", code = "no_action", line = n }
            end
        elseif line:find("^#") then
            above[#above + 1] = line
        elseif line:find("%S") then
            faults[#faults + 1] = { severity = "error", code = "no_entry", line = n }
        end
    end
    if not (order[1] or faults[1]) then
        faults[1] = { severity = "error", code = "no_entry", line = 1 }
    end
    lines.foot = above[1] and concat(above, "\n")
    return faults, order, lines
end

-- What the model gets of the # lines of a text ( check's `lines` ), which reads as `lists`: PriorityModel's `comments`, each at its
-- entry's place in the text.
local function comments(lines, lists)
    local out, last = { foot = lines.foot, lost = {} }, {}
    for _, l in ipairs(lines) do
        last[l.list] = l.index
    end
    for _, l in ipairs(lines) do
        local entries = lists[l.list]
        if l.above[1] and #(entries or {}) ~= last[l.list] then -- a line Import dropped: which one is not known
            out.lost[#out.lost + 1] = l.line
        elseif l.above[1] then
            local rest, says = {}, nil
            for _, line in ipairs(l.above) do
                if line:find("^# .") then -- Import makes the entry's caption and description of these
                    local entry = ns.EntryTab.Shown(entries[l.index])
                    says = { caption = entry.caption, description = entry.description }
                else
                    rest[#rest + 1] = line
                end
            end
            out[l.list] = out[l.list] or {}
            out[l.list][l.index] = {
                text = concat(l.above, "\n"),
                says = says,
                rest = says and rest[1] and concat(rest, "\n") or nil,
                line = l.line,
            }
        end
    end
    return out
end

--- The window's parseText: the lists of `text` and their order; nil, nil and the issues, each with its line, when Import would lose
--- a part of it. The fourth: its # lines.
function T.Parse(text)
    local faults, order, lines = check(text)
    if faults[1] then
        return nil, nil, faults
    end
    local lists = read(text)
    return shown(lists), order, nil, comments(lines, lists)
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

-- Which entries of the saved lists `old` are those of `new`, lists as Import reads them: { [list] = { [index] = { list, index } in
-- `old` } }, by what says( entry ) makes of each. One in its own list comes before one that moved.
local function match(old, new, says)
    local again = read(ns.Apl.Unparse(shown(old))) -- `old` as Import writes it: its lines compare with the new ones
    local left = {} -- [list .. line] = the entries that are still to be found; [line] = the same of every list
    local function put(key, place)
        left[key] = left[key] or {}
        left[key][#left[key] + 1] = place
    end
    for name, entries in pairs(old) do
        if again[name] and #again[name] == #entries then
            for i in ipairs(entries) do
                local line, place = says(again[name][i]), { list = name, index = i }
                put(name .. "\n" .. line, place)
                put(line, place)
            end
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
-- say. True: the lists are not the same as before.
local function keep(old, new)
    local changed = false
    for name, places in pairs(match(old, new, ns.Apl.LineText)) do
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

-- the # lines of a Source text over the entries of the saved lists `old`; it need not be the text they came from
local function placed(text, old)
    local _, _, lines = check(text)
    local lists = read(text)
    local from = comments(lines, lists)
    local out = { foot = from.foot, lost = from.lost }
    for name, places in pairs(match(old, lists, unnamed)) do
        for i, c in pairs(from[name] or {}) do
            local at = places[i]
            local entry = at and ns.EntryTab.Shown(old[at.list][at.index])
            for key, v in pairs(c.says or {}) do
                if entry and entry[key] ~= nil and entry[key] ~= v then
                    entry = nil -- it says something else by now, and Import would put these words in its place
                end
            end
            if entry then
                out[at.list] = out[at.list] or {}
                out[at.list][at.index] = c
            else
                out.lost[#out.lost + 1] = c.line
            end
        end
    end
    sort(out.lost)
    return out
end

--- Imports the Source text of the saved priority `p` into its action lists. True when they are not what they were: only then it
--- has a new date.
function T.Import(p)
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

local waiting = setmetatable({}, { __mode = "k" }) -- [a saved priority] = the text accepted in this session, not imported yet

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
    elseif meaning(p.profile) == meaning(ns.Apl.Unparse(shown(p.lists))) then
        return nil
    end
    return waiting[p] == p.profile and "waiting" or "differs"
end

-- the values now of the entry at list, index: one reader for each option, kept
local function values(pack)
    local readers = {}
    return function(texts, key, list, index)
        local at = list .. "\n" .. index .. "\n" .. (key or "")
        readers[at] = readers[at] or I.Evaluate(pack, list, index, key ~= "criteria" and key or nil)
        return readers[at](texts)
    end
end

--- Opens Edit Priority on the action lists of the priority `pack`; o.copy = fn() -> the name of a copy of it, just saved.
function T.Open(pack, o)
    local p = saved(pack)
    if not p then
        return nil
    end
    local strings, names, lists = I.Strings(), I.Names(p.spec, p.lists), shown(p.lists)
    local text, was = p.profile, ns.Apl.Unparse(lists)
    local source = type(text) == "string" and text or nil
    local dlg
    local notice = T.State(pack) and L["Editing your action lists, not the Source text."] or nil
    local copyIt
    if p.builtIn then
        notice = strings.built_in .. (notice and "\n" .. notice or "")
        copyIt = {
            text = L["Copy Priority"],
            onClick = function()
                if dlg.readOnly then
                    return
                end
                -- the copy is of what is saved; what was edited here goes on in it
                local edited = dlg.view.m.changed and dlg.view.m.text
                dlg:Close("copy")
                local new = T.Open(o.copy(), o)
                if new and edited then
                    new.view:Edit("SetText", edited)
                end
            end,
        }
    end
    dlg = E.EditPriority.Open({
        title = strings.edit_priority,
        subtitle = pack,
        notice = notice,
        noticeAction = copyIt,
        parent = LibStub("AceConfigDialog-3.0").OpenFrames[addon],
        lists = lists,
        order = source and select(2, check(source)) or nil,
        comments = source and placed(source, p.lists) or nil,
        select = { list = "default", index = 1 },
        parseText = T.Parse,
        contract = ns.Apl,
        names = names,
        strings = strings,
        pack = I.CodePack(ns.Apl, names),
        info = I.Info(ns.Apl, names),
        evaluate = values(pack),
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
            p.profile = result.text:trim()
            waiting[p] = p.profile
            LibStub("AceConfigRegistry-3.0"):NotifyChange(addon)
        end,
        onCancel = function() end,
    })
    if dlg then
        I.Watch(dlg)
    end
    return dlg
end

local MARK = "|TInterface\\COMMON\\Indicator-Yellow:0|t " -- the kit's mark of a changed setting

--- Puts the Edit button on the Source tab `args` of the priority `pack`, and, while the text is not what runs, the mark on its Import
--- button and a line beside that; `copy`: o.copy above.
function T.Host(args, pack, copy)
    args.editPriority = {
        type = "execute",
        name = L["Edit Priority"],
        desc = L["Edit this priority's action lists. Accept puts them into the Source text; Import puts that to use."],
        order = 3.5,
        width = 1,
        disabled = args.reimport.disabled,
        func = function()
            T.Open(pack, { copy = copy })
        end,
    }
    -- Import stands beside it: under the text and its long notes it was out of view when Accept asks for it
    args.reimport.order, args.importWarningSpace.order, args.importWarning.order = 3.6, 3.61, 3.62
    local name = args.reimport.name
    args.reimport.name = function(...)
        return (T.State(pack) and MARK or "") .. name(...)
    end
    args.sourceState = {
        type = "description",
        name = function()
            return MARK
                .. "|cffffd100"
                .. (T.State(pack) == "waiting" and L["Changes not imported yet. Press Import to use them."] or L["This text differs from your action lists. Import replaces them."])
                .. "|r"
        end,
        order = 3.62, -- the place of importWarning, which stands there for another spec alone
        width = 2.2,
        fontSize = "medium",
        hidden = function()
            return T.State(pack) == nil
        end,
    }
end
