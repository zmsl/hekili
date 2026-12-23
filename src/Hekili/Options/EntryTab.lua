local addon, ns = ...
-- Options/EntryTab.lua (L2409 lane E2V; research 5.1, V84): the entry on a priority's Action Lists tab. Edit Entry is the one
-- place to change it: Open hands the window a copy in text form, and what the player accepts goes back through
-- Hekili:WriteEntry, the changed options alone. On the tab stands what the entry says, to read (HekiliEntryPage).
-- The old fields stay in the options table (the wiki, the locale walker and the tests read them), hidden for one release:
-- Hekili.entryTabOff (a session-only debug switch, never documented) shows them again.

local I, E, K = ns.AplInput, ns.AplEditor, ns.UIKit
local AceGUI = LibStub("AceGUI-3.0")
local Hekili = _G[addon]
local L = ns.L

local pairs, ipairs, next, type, rawget, format, min, insert =
    pairs, ipairs, next, type, rawget, string.format, math.min, table.insert

local T = {}
ns.EntryTab = T

-- The entry -------------------------------------------------------------------------------------------------------------------

-- rawget: the profile's packs make a priority of any name that is only read
local function savedList(pack, list)
    local p = rawget(Hekili.DB.profile.packs, pack)
    return p and rawget(p.lists, list)
end

local function toText(entry)
    local out = {}
    for key, v in pairs(entry) do
        out[key] = ns.Apl.ToText(key, v)
    end
    if entry.steps then
        out.steps = {}
        for i, member in ipairs(entry.steps) do
            out.steps[i] = toText(member)
        end
    end
    return out
end

-- the entry as the editor gets it. One that does not say whether it is on is off in play (Hekili:ReviewPacks) and in the list.
local function shown(entry)
    local out = toText(entry)
    if out.enabled == nil and ns.Apl.TypeOf(out) ~= "other" then
        out.enabled = false
    end
    return out
end

-- what the player must know before an edit: the entry failed in play; an update will replace a built-in priority
local function notice(pack, list, index)
    local script = Hekili.Scripts.DB[pack .. ":" .. list .. ":" .. index]
    local fault = script and (script.ConditionFault or script.Fault)
    local lines = fault and format(L["This entry gave an error in play: %s"], (fault:gsub("|", "||")))
    if rawget(Hekili.DB.profile.packs, pack).builtIn then
        lines = (lines and lines .. "\n" or "")
            .. L["Built-in priority. Updates replace your changes; copy it to keep them."]
    end
    return lines
end

-- the values now, of the conditions and of each other option: one reader each, kept
local function values(pack, list, index)
    local readers = {}
    return function(texts, key)
        key = key or "criteria"
        readers[key] = readers[key] or I.Evaluate(pack, list, index, key ~= "criteria" and key or nil)
        return readers[key](texts)
    end
end

--- Opens Edit Entry on the entry `index` of a priority's `list`; o.new: on a new entry, which goes in below that one once
--- it is accepted. done( index ): after something was written.
function T.Open(pack, list, index, o)
    local entries = savedList(pack, list)
    local entry = entries and not o.new and entries[index] or nil
    if not entries or not (entry or o.new) then
        return nil
    end
    local p, strings = rawget(Hekili.DB.profile.packs, pack), I.Strings()
    local names = I.Names(p.spec, p.lists)
    local window = LibStub("AceConfigDialog-3.0").OpenFrames[addon]
    local dlg = E.EditEntry.Open({
        title = o.new and strings.add_entry or strings.edit_entry,
        notice = notice(pack, list, o.new and "" or index),
        parent = window,
        entry = entry and shown(entry) or { enabled = true },
        contract = ns.Apl,
        names = names,
        strings = strings,
        pack = I.CodePack(ns.Apl, names),
        info = I.Info(ns.Apl, names),
        evaluate = entry and values(pack, list, index) or nil,
        onAccept = function(result)
            local keys, now, at = entry and result.changed or result.entry, savedList(pack, list), nil
            if not next(keys) then
                return
            end
            -- the entry the window was opened on, wherever it stands now; the priority may be another one meanwhile
            for i, e in ipairs(now or {}) do
                at = at or e == entry and i
            end
            if o.new and now == entries then
                at = min(index, #now) + 1
                insert(now, at, {})
            elseif not at then
                Hekili:Print(L["This entry is no longer in the priority. Nothing was changed."])
                return
            end
            local stored = {}
            for key in pairs(keys) do
                stored[key] = ns.Apl.ToStored(key, result.entry[key])
            end
            Hekili:WriteEntry(pack, list, at, stored, keys)
            if o.new then
                Hekili:ReviewPacks() -- the entries behind it moved
            end
            o.done(at)
        end,
        onCancel = function() end,
    })
    if dlg then
        I.Watch(dlg)
    end
    return dlg
end
