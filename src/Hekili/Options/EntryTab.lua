local addon, ns = ...
-- Options/EntryTab.lua (L2409 lane E2V; research 5.1, V84): the entry on a priority's Action Lists tab. Edit Entry is the one
-- place to change it, and Edit Conditions for its conditions alone: each gets a copy in text form, and what the player accepts goes back
-- through Hekili:WriteEntry, the changed options alone. On the tab stands what the entry says, to read (HekiliEntryPage).
-- The old fields stay in the options table (the wiki, the locale walker and the tests read them), hidden for one release:
-- Hekili.entryTabOff (a session-only debug switch, never documented) shows them again.

local I, E, K = ns.AplInput, ns.AplEditor, ns.UIKit
local AceGUI = LibStub("AceGUI-3.0")
local Hekili = _G[addon]
local L = ns.L

local pairs, ipairs, next, type, rawget, format, min, insert =
    pairs, ipairs, next, type, rawget, string.format, math.min, table.insert

local function noop() end

local T = {}
ns.EntryTab = T

local vocab = {} -- the page's last names lookup: it is drawn again after each click on the tab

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

--- Whether the engine takes the saved entry `entry` for switched on. One that does not say so is no line of a list in play
--- (Hekili:ReviewPacks); a `window` is a declaration, which stands unless it is switched off (Scripts.lua, CheckWindows).
function T.On(entry)
    if entry.enabled == nil then
        return entry.action == "window"
    end
    return entry.enabled and true or false
end

--- The saved entry `entry` as an editor gets it: a copy in text form, and switched off when the engine takes it so.
function T.Shown(entry)
    local out = toText(entry)
    if out.enabled == nil and not T.On(entry) then
        out.enabled = false
    end
    return out
end

local function plain(s)
    return (tostring(s):gsub("|", "||"))
end

-- the error the entry gave in play, or nil
local function failed(pack, list, index)
    local script = Hekili.Scripts.DB[pack .. ":" .. list .. ":" .. index]
    local fault = script and (script.ConditionFault or script.Fault)
    return fault and format(L["This entry gave an error in play: %s"], plain(fault))
end

-- what the player must know before an edit: that, and that an update replaces a built-in priority
local function notice(pack, list, index)
    local lines = failed(pack, list, index)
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

--- What an editor over the options window gets for the entry `index` of a priority's `list` (EntryModel.New's input), nil when that is
--- gone; o.new: for a new entry, which goes in below that one once it is accepted. done( index ): after something was written.
local function given(pack, list, index, o)
    local entries = savedList(pack, list)
    local entry = entries and not o.new and entries[index] or nil
    if not entries or not (entry or o.new) then
        return nil
    end
    local p, strings = rawget(Hekili.DB.profile.packs, pack), I.Strings()
    local names = I.Names(p.spec, p.lists)
    return {
        title = o.new and strings.add_entry or strings.edit_entry,
        notice = notice(pack, list, o.new and "" or index),
        parent = LibStub("AceConfigDialog-3.0").OpenFrames[addon],
        entry = entry and T.Shown(entry) or { enabled = true },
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
            vocab.lists = nil -- an entry may have made or taken a name
            o.done(at)
            LibStub("AceConfigRegistry-3.0"):NotifyChange(addon)
            return true -- it is written
        end,
        onCancel = noop,
    }
end

local function open(editor, input)
    local dlg = editor.Open(input)
    if dlg then
        I.Watch(dlg)
    end
    return dlg
end

--- Opens Edit Entry; the arguments are given()'s.
function T.Open(pack, list, index, o)
    local input = given(pack, list, index, o)
    return input and open(E.EditEntry, input)
end

--- Opens Edit Conditions on the entry's conditions, without Edit Entry; what it accepts is written as that window's would be.
function T.OpenConditions(pack, list, index, o)
    local input = given(pack, list, index, o)
    if not input then
        return nil
    end
    local m = E.EntryModel.New(input)
    local inner = m:Open("criteria")
    inner.subtitle, inner.notice, inner.parent, inner.onCancel = E.About(m), input.notice, input.parent, noop
    inner.onAccept = function(result)
        if result.changed and m:Set("criteria", result.text) and input.onAccept(m:Result()) then
            for _, text in ipairs(m:Gone()) do
                Hekili:Print(text) -- there is no window left to say it
            end
        end
    end
    return open(E.EditConditions, inner)
end

-- What the tab shows ------------------------------------------------------------------------------------------------------------

local function namesOf(p)
    if vocab.lists ~= p.lists then
        vocab.lists, vocab.names = p.lists, I.Names(p.spec, p.lists)
    end
    return vocab.names
end

-- what a field that is set says behind its name; nil: the name alone, a modifier that is on
local function said(f)
    if f.control == "toggle" then
        return f.raw and plain(f.raw)
    end
    for _, choice in ipairs(f.choices or {}) do
        if choice.key == f.value then
            return choice.text
        end
    end
    return f.item and f.item.text or plain(f.value)
end

local function text(page, s, color)
    local w = AceGUI:Create("HekiliKitText")
    w:SetText(s)
    w:SetColor(color or "text")
    page:AddChild(w)
    return w
end

local function child(parent, style)
    local w = AceGUI:Create("HekiliKitPage")
    w:SetStyle(style)
    parent:AddChild(w)
    return w
end

--- The entry the tab has picked, to read: what it does, what is set, its conditions. `o`: see Host.
local function render(page, o)
    local pack, strings = o.pack, I.Strings()
    local list, index = o.at()
    page:PauseLayout()
    page:ReleaseChildren()
    local entries = list and savedList(pack, list)
    local entry = entries and entries[index]
    if entry then
        local names = namesOf(rawget(Hekili.DB.profile.packs, pack))
        local m = E.EntryModel.New({
            title = "",
            entry = T.Shown(entry),
            contract = ns.Apl,
            names = names,
            strings = strings,
            pack = {},
            onAccept = noop,
            onCancel = noop,
        })
        local why = failed(pack, list, index)
        if why then
            local w = AceGUI:Create("HekiliKitNotice")
            w:SetOptions({ text = why, tone = "error" })
            page:AddChild(w)
        end
        local card = AceGUI:Create("HekiliKitCard")
        card:SetStyle(E.CARD)
        card:SetTitle(E.About(m))
        page:AddChild(card)
        local blocks = child(card, E.BLOCKS)
        local lines = child(blocks, E.LINES)
        if not m:Field("enabled").value then
            text(lines, L["Off"], "advanced")
        end
        local fields = m:Fields("action")
        for _, group in ipairs(m:Modifiers()) do
            for _, f in ipairs(group.items) do
                fields[#fields + 1] = f
                for _, child in ipairs(f.children or {}) do
                    fields[#fields + 1] = child
                end
            end
        end
        for _, f in ipairs(m:Fields("display")) do
            fields[#fields + 1] = f
        end
        for _, f in ipairs(fields) do
            if f.set and f.key ~= "action" and f.key ~= "enabled" and not (f.control == "toggle" and not f.value) then
                local value = said(f)
                text(lines, K.ColorCode("dim") .. f.text .. (value and ":|r " .. value or "|r"))
            end
        end
        local criteria = m:TextOf("criteria")
        K.SetHidden(lines, not lines.children[1])
        local asked = child(blocks, E.LINES)
        text(asked, strings.conditions .. (criteria == "" and ": " .. strings.not_set or ":"), "dim")
        if criteria ~= "" then
            local code = AceGUI:Create("HekiliKitCode")
            code:SetOptions({
                text = criteria,
                pack = I.CodePack(ns.Apl, names),
                lines = { 1, 8 },
                readOnly = true,
                cell = true,
                tip = I.Info(ns.Apl, names),
            })
            child(asked, { background = "well" }):AddChild(code) -- as Edit Entry shows it
        end
        local foot = AceGUI:Create("HekiliKitRow")
        foot:SetStyle({ wrap = false, justify = "start" })
        blocks:AddChild(foot)
        foot:AddChild(E.Button({ text = K.ColorCode("text") .. strings.edit_conditions_more .. "|r" }, function()
            T.OpenConditions(pack, list, index, o)
        end))
    end
    page:ResumeLayout()
    K.RequestLayout(page)
end

AceGUI:RegisterWidgetType("HekiliEntryPage", function()
    return K.NewContainer("HekiliEntryPage", "container", { layout = "stack", gap = "m", background = false }, {
        OnAcquire = function(self)
            self:KitAcquire()
        end,
        OnRelease = function(self)
            self:KitRelease()
        end,
        SetText = function() end, -- the description leaf's text: the page draws its own
        SetFontObject = function() end,
        SetCustomData = render,
    })
end, 1)

-- The host --------------------------------------------------------------------------------------------------------------------

local function off()
    return Hekili.entryTabOff == true
end

-- the tab's options that are no field of an entry
local TOOLS = {
    listName = true,
    lineBreak = true,
    actionID = true,
    moveUpBtn = true,
    moveDownBtn = true,
    newActionBtn = true,
    delActionBtn = true,
    newActionGroup = true,
}

--- Puts the entry's page and the Edit icon on the Action Lists tab `args` of the priority `pack`; the old fields are hidden while
--- the page shows. at(): the picked list and entry; done( index ): that entry was written, and is the picked one now.
function T.Host(args, pack, at, done)
    local o = { pack = pack, at = at, done = done }
    for key, option in pairs(args) do
        if not TOOLS[key] then
            local h = option.hidden
            option.hidden = function(...)
                if not off() then
                    return true
                end
                if type(h) == "function" then
                    return h(...)
                end
                return h
            end
        end
    end
    args.newActionBtn.desc = L["Add Entry Below"]
    local add, busy = args.newActionBtn.func, args.newActionBtn.hidden
    args.newActionBtn.func = function(...)
        if off() then
            return add(...)
        end
        local list, index = at()
        T.Open(pack, list, index or 0, { new = true, done = done })
    end
    local function hidden()
        return off() or busy() or nil
    end
    local pencil = ns.GetAtlasCoords("Pencil-Icon") -- nil: this client has none
    args.editEntryBtn = {
        type = "execute",
        name = "",
        desc = L["Edit Entry"],
        order = 2.5,
        width = 0.15,
        image = pencil and ns.GetAtlasFile("Pencil-Icon") or "Interface\\Buttons\\UI-GuildButton-PublicNote-Up",
        imageCoords = pencil,
        imageHeight = 20,
        imageWidth = 20,
        hidden = hidden,
        func = function()
            local list, index = at()
            T.Open(pack, list, index, o)
        end,
    }
    args.entryPage = {
        type = "description",
        name = "",
        order = 3,
        width = "full",
        dialogControl = "HekiliEntryPage",
        arg = o,
        hidden = hidden,
    }
end
