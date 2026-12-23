local addon, ns = ...
-- Options/PriorityTab.lua (L2409 lane E3V; D1): a whole priority from its Source tab. Open hands Edit Priority a copy of the action
-- lists; what the player accepts is a text, and it goes into the Source text alone. The Import button is the second click: Import
-- here is the one writer of a priority's lists from its text, and an entry whose line is the same stays the entry it was.

local I, E = ns.AplInput, ns.AplEditor
local Hekili = _G[addon]
local L = ns.L

local pairs, ipairs, type, rawget, select, tonumber, remove = pairs, ipairs, type, rawget, select, tonumber, table.remove

local T = {}
ns.PriorityTab = T

-- Text and lists ----------------------------------------------------------------------------------------------------------------

local function toText(entry)
    local out = {}
    for key, v in pairs(entry) do
        out[key] = ns.Apl.ToText(key, v)
    end
    for i, member in ipairs(type(entry.steps) == "table" and entry.steps or {}) do
        out.steps[i] = toText(member)
    end
    return out
end

-- the lists as the window gets them: text form. An entry that does not say whether it is on is off in play (Hekili:ReviewPacks).
local function shown(lists)
    local out = {}
    for name, entries in pairs(lists) do
        out[name] = {}
        for i, entry in ipairs(entries) do
            out[name][i] = toText(entry)
            out[name][i].enabled = entry.enabled or false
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

-- the lines Import would pass over without a word, as issues; and the lists in the order they come in
local function check(text)
    local faults, order, seen, n = {}, {}, {}, 0
    for line in (clean(text) .. "\n"):gmatch("([^\n]*)\n") do
        n = n + 1
        local name, does = line:match("^[ +]?actions%.([^%s=+]+)%+?=/?(.*)$")
        if not name then
            name, does = "default", line:match("^[ +]?actions%+?=/?(.*)$")
        end
        if does then
            if not seen[name] then
                order[#order + 1], seen[name] = name, true
            end
            if not does:find("^[%w_]") then
                faults[#faults + 1] = { severity = "error", code = "no_action", line = n }
            end
        elseif line:find("%S") and not line:find("^#") then
            faults[#faults + 1] = { severity = "error", code = "no_entry", line = n }
        end
    end
    if not (order[1] or faults[1]) then
        faults[1] = { severity = "error", code = "no_entry", line = 1 }
    end
    return faults, order
end

--- The window's parseText: the lists of `text` and their order; nil, nil and the issues, each with its line, when Import would lose
--- a part of it.
function T.Parse(text)
    local faults, order = check(text)
    if faults[1] then
        return nil, nil, faults
    end
    return shown((read(text))), order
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

-- Puts the entries of `old` in place of those in `new` with the same line: they keep their spelling, and what a line does not
-- say. One in its own list comes before one that moved. True: the lists are not the same as before.
local function keep(old, new)
    local again = read(ns.Apl.Unparse(shown(old))) -- `old` as Import writes it: its lines compare with the new ones
    local left = {} -- [list .. line] = the entries that are still to be found; [line] = the same of every list
    local function put(key, entry)
        left[key] = left[key] or {}
        left[key][#left[key] + 1] = entry
    end
    for name, entries in pairs(old) do
        if again[name] and #again[name] == #entries then
            for i, entry in ipairs(entries) do
                local line = ns.Apl.LineText(again[name][i])
                put(name .. "\n" .. line, entry)
                put(line, entry)
            end
        end
    end
    local taken, lines, changed = {}, {}, false
    local function take(entries, i, key)
        local from = left[key]
        while from and from[1] do
            local entry = remove(from, 1)
            if not taken[entry] then
                taken[entry], entries[i] = true, entry
                return true
            end
        end
    end
    for name, entries in pairs(new) do
        lines[name] = {}
        for i, entry in ipairs(entries) do
            local line = ns.Apl.LineText(entry)
            lines[name][i] = not take(entries, i, name .. "\n" .. line) and line or false
        end
    end
    for name, entries in pairs(new) do
        changed = changed or not old[name] or #old[name] ~= #entries
        for i in ipairs(entries) do
            if lines[name][i] then
                take(entries, i, lines[name][i])
            end
            changed = changed or entries[i] ~= old[name][i]
        end
    end
    for name in pairs(old) do
        changed = changed or not new[name]
    end
    return changed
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
    if not p or type(p.profile) ~= "string" or not p.profile:find("%S") or p.spec ~= Hekili.Engine.Output.status.specID then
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
        order = text and select(2, check(text)) or nil,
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

--- Puts the Edit button and the word on the text's state on the Source tab `args` of the priority `pack`; `copy`: o.copy above.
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
    args.sourceState = {
        type = "description",
        name = function()
            return T.State(pack) == "waiting" and L["Changes not imported yet. Press Import to use them."]
                or L["This text differs from your action lists. Import replaces them."]
        end,
        order = 3.6,
        width = 2,
        fontSize = "medium",
        hidden = function()
            return T.State(pack) == nil
        end,
    }
end
