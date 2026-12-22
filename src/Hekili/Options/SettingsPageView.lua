local addon, ns = ...
-- Options/SettingsPageView.lua (settings lane C): the spec settings page in the options window. The value store over
-- the settings store (P.Store), the controllers' context from the game (P.Context), the renderer (view tree ->
-- UI kit controls), the host leaf (one AceConfig `description` whose dialogControl is HekiliSettingsPage: review 3.1),
-- and the refresh on Hekili:SettingsChanged. Only the specs whose class pack declares `settingsPage` (Hekili:NewClass)
-- get the page; every other spec keeps its AceConfig page. The page replaces the whole Specialization Settings tab; the old entries stay in the options table
-- (the wiki, the locale walker and the tests read them), hidden while the page shows. Hekili.settingsPageOff (a
-- session-only debug switch, never documented) shows the old page again.
-- A value change updates its field in place and never calls NotifyChange (review L8); a structure change rebuilds the
-- window: the page's own priority pick asks for it (NotifyChange), the spec activated gets it from UI.lua's.

local P, K = ns.SettingsPage, ns.UIKit
local AceGUI = LibStub("AceGUI-3.0")
local ACR = LibStub("AceConfigRegistry-3.0")
local Hekili = _G[addon]
K.UseResolver(Hekili) -- the kit's text tokens: the kit itself names no core
local L = ns.L
local GameTooltip = GameTooltip

local pairs, ipairs, type, format, sort, rawget = pairs, ipairs, type, string.format, table.sort, rawget

local function Registry()
    return Hekili.Engine.Registry
end

-- (lane SET-E, E4) [spec id] = { tab, running } the priority tab picked on its page this session and the running
-- priority it was picked under: kept through the window's rebuilds (review L8: page state outside the controls), used
-- only while the running priority is still that one (a change made with the page closed too); never saved
P.picked = {}

local function treeOf(id)
    for _, t in ipairs(Registry().Kit().trees) do
        if t.id == id then
            return t
        end
    end
end

--- The page's value store for spec `id` over the settings store (review 2.2.3, Engine/Settings.lua): get(key),
--- set(key, value), default(key) (nil: not a setting), reset(keys). Keys: the spec's registered settings, and the spec
--- options "potion", "package" (the priority) and "disabled" (the inverse of the stored `enabled`), which go through the
--- options' own getter and setter (Hekili:SetSpecOption: the priority's activation and the potion's side effects).
--- `tabOf` (lane SET-E, optional): a function giving the priority name a per-priority setting is read, saved and
--- defaulted under (the shown tab's); nil, or the running priority, keeps the options' own path.
function P.Store(id, tabOf)
    local spec = Registry().Specs()[id]
    local specKey = treeOf(id).key
    local byKey = {}
    for _, e in ipairs(spec.settings) do
        byKey[e.name] = e
    end
    local function saved()
        return Hekili.DB.profile.specs[id]
    end
    local function info(option) -- the info path Hekili:SetSpecOption reads: { "packs", <spec>, ..., <option> }
        return { "packs", specKey, "core", option }
    end
    -- the other priority a per-priority setting `e` is bound to (a tab not the running one's), else nil
    local function other(e)
        local tab = tabOf and tabOf()
        if e.common or not tab or tab == saved().package then
            return nil
        end
        return tab
    end
    local store = {}
    function store.get(key)
        local e = byKey[key]
        local tab = e and other(e)
        if tab then
            return Hekili.Engine.SettingValue(saved(), e, ns.PackID(tab))
        elseif e then
            return e.info.get({ key }) -- the option getter: the store's value under the selected priority
        elseif key == "potion" then
            local p = saved().potion or spec.options.potion or "default"
            return Registry().PotionList()[p] and p or "default"
        elseif key == "disabled" then
            return saved().enabled == false
        end
        return saved()[key]
    end
    function store.set(key, value)
        local e = byKey[key]
        local tab = e and other(e)
        if tab then
            return ns.SetSpecSetting(id, key, value, tab)
        elseif e then
            return e.info.set({ key }, value) -- calls Hekili:SettingsChanged (the belief's copy)
        elseif key == "disabled" then
            return Hekili:SetSpecOption(info("enabled"), not value)
        end
        return Hekili:SetSpecOption(info(key), value)
    end
    function store.default(key)
        local e = byKey[key]
        if e then -- `defaults` is keyed by priority id
            return Hekili.Engine.SettingDefault(e, ns.PackID(other(e) or saved().package))
        elseif key == "potion" then
            return spec.options.potion or "default"
        end
    end
    function store.reset(keys)
        for _, k in ipairs(keys) do
            store.set(k, nil) -- unset means default: a later change of the default reaches this player
        end
    end
    return store
end

--- The controllers' context for spec `id` from the game: the spec, its registrations, the locale, the class
--- abilities, the Consumables keys (the shared content's settings), the priorities and potions for the drop-downs.
function P.Context(id)
    local R = Registry()
    local tree, prof = treeOf(id), Hekili.DB.profile
    local sp = prof.specs[id]
    local priorities, order = {}, {}
    for name, pkg in pairs(prof.packs) do
        if pkg.spec == id then
            local label = R.PackLabel(name)
            priorities[name] =
                Hekili:ZoomedTextureWithText(tree.texture, pkg.builtIn and ("|cFF00B4FF" .. label .. "|r") or label)
            order[#order + 1] = name
        end
    end
    sort(order)
    priorities["(none)"] = L["(none)"]
    order[#order + 1] = "(none)"
    local potions, porder = {}, {}
    for k, v in pairs(R.PotionList()) do
        local p = k ~= "default" and R.Potions()[k]
        potions[k] = (p and type(p.item) == "number") and format("{item:%d}", p.item) or v -- icon + name (kit token)
        porder[#porder + 1] = k
    end
    sort(porder, function(a, b)
        if (a == "default") ~= (b == "default") then
            return a == "default"
        end
        return a < b
    end)
    local entries = {} -- the settings the old page shows (P.OwnHidden)
    for _, e in ipairs(R.Specs()[id].settings) do
        if not P.OwnHidden(e.info, { "packs", tree.key, "core", e.name }) then
            entries[#entries + 1] = e
        end
    end
    local common = {}
    for _, s in ipairs(ns.sharedSettings or {}) do
        common[s.key] = not s.own or nil -- the consumables (P.Collect); an `own` one is common through its entry
    end
    local keys = {}
    for _, e in ipairs(entries) do
        keys[e.name] = true
    end
    local tabs = {} -- (lane SET-E) every priority of the spec, the drop-down's order: its plain label, what its text reads
    for _, name in ipairs(order) do
        if name ~= "(none)" then
            tabs[#tabs + 1] = { name = name, label = R.PackLabel(name), reads = P.Reads(prof.packs[name], keys) }
        end
    end
    return {
        tabs = tabs,
        pick = P.picked[id] and P.picked[id].running == sp.package and P.picked[id].tab or nil, -- (P.Tabs: gone, falls back)
        id = id,
        key = tree.key,
        name = tree.name,
        icon = tree.texture,
        entries = entries,
        abilities = R.Abilities(),
        -- a power unit's name (P.Unit): the client's power token string (ENERGY: "Energy", "Energie"), nil without one
        powerName = function(kind)
            local s = _G[kind:upper()]
            return type(s) == "string" and s or nil
        end,
        common = common,
        priority = sp.package,
        priorities = priorities,
        priorityOrder = order,
        packExists = rawget(prof.packs, sp.package) ~= nil,
        potion = { list = potions, order = porder },
        active = Hekili.Engine.Output.status.specKey == tree.key,
        advanced = prof.settingsAdvanced == true, -- the Advanced switch, saved per profile (every spec's page)
        presets = P.Presets(id),
    }
end

--- (1.2.0 presets, L2328) Spec `id`'s presets for the header's picker (P.PresetNode): the built-ins with their labels,
--- the player's names, the selected one, whether it is built in, whether the values differ from it.
function P.Presets(id)
    local builtIns = {}
    for i, b in ipairs(ns.BuiltinPresets(id)) do
        builtIns[i] = { name = b.name, label = ns.PresetLabel(b.name) }
    end
    local selected = ns.SelectedPreset(id)
    local _, builtIn = ns.FindPreset(id, selected)
    return {
        builtIns = builtIns,
        mine = ns.PresetNames(id),
        selected = selected,
        desc = builtIn and ns.PresetDesc(id, selected) or nil,
        builtIn = builtIn,
        changed = ns.PresetChanged(id),
    }
end

-- The renderer -----------------------------------------------------------------------------------------------------

local FIELDS = { toggle = "HekiliKitToggle", slider = "HekiliKitSlider", choice = "HekiliKitChoice" }

-- a bound field's value, tooltip, changed marker and disabled state on its widget
local function show(w, f)
    w:SetValue(f.value)
    w:SetTooltip(f.tooltip, f.footer)
    w:SetChanged(f.changed)
    w:SetDisabled(f.disabled)
end

local function tip(w, text)
    w:SetCallback("OnEnter", function()
        GameTooltip:SetOwner(w.frame, "ANCHOR_TOPRIGHT")
        GameTooltip:SetText(text, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    w:SetCallback("OnLeave", function()
        if GameTooltip:GetOwner() == w.frame then
            GameTooltip:Hide()
        end
    end)
end

-- shows the advanced fields, their dividers and the cards of advanced fields only, or hides them: one layout
local function showAdvanced(page)
    page:PauseLayout()
    for _, w in ipairs(page.adv) do
        K.SetHidden(w, not page.ctx.advanced)
    end
    for _, w in ipairs(page.noAdv) do
        K.SetHidden(w, page.ctx.advanced)
    end
    page:Refresh() -- each card's reset follows what shows; it lays out once
end

-- a field the card's reset takes: changed, and shown (an advanced one only with the switch on)
local function resettable(page, f)
    return f.changed ~= nil and (page.ctx.advanced or not f.advanced)
end

local ACTIONS = {
    open = function(page)
        Hekili:SelectPack(page.store.get("package"))
    end,
    -- checked: this specialization is recommended for, the box greyed (owner 11-30); there is no "none": ticking
    -- another one's empty box switches
    activate = function(page, on, w)
        if on then
            if not Hekili:SetSpecChoice(page.ctx.key) then -- refused (no spec profile): not active
                w:SetValue(false)
            else
                w:SetDisabled(true)
                w:SetTooltip(L["To switch, tick Active on another specialization's page."])
            end
        else
            w:SetValue(true)
        end
    end,
    advanced = function(page, on)
        Hekili.DB.profile.settingsAdvanced = on and true or nil
        page.ctx.advanced = on and true or false
        showAdvanced(page)
    end,
}

-- the page's own write: the SettingsChanged hook skips the page, which refreshes once after (n keys: one layout); a
-- write that raises still clears the skip and refreshes, then reports the error
local function write(page, fn, ...)
    page.writing = true
    local ok, err = pcall(fn, ...)
    page.writing = nil
    page:Refresh()
    if not ok then
        geterrorhandler()(err)
    end
end

-- (1.2.0 presets) The page's questions: `kind` "confirm" (text; Accept runs `fn()`), "name" (text, `default` in the
-- box; Accept runs `fn(typed)`), "show" (text, `default` in the box selected to copy) and "paste" (Accept runs
-- `fn(pasted)`). Over the options window, as the Cooldown Manager page's (CdmPanelView.lua). Tests replace it.
local function overOptions(dialog)
    dialog:SetFrameStrata("TOOLTIP")
    dialog:SetFrameLevel(3000)
end

local function editBoxOf(dialog)
    return dialog.GetEditBox and dialog:GetEditBox() or dialog.editBox
end

function P.Ask(kind, text, default, fn)
    if not StaticPopup_Show then
        return
    end
    local key = kind == "confirm" and "HEKILI_PRESET_CONFIRM" or "HEKILI_PRESET_INPUT"
    local d = StaticPopupDialogs[key] or { text = "%s", timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3 }
    StaticPopupDialogs[key] = d
    d.hasEditBox, d.editBoxWidth, d.maxLetters, d.maxBytes = kind ~= "confirm", 350, 0, 0
    d.enterClicksFirstButton = true
    d.button1, d.button2 = kind == "show" and CLOSE or ACCEPT, kind ~= "show" and CANCEL or nil
    d.OnShow = function(dialog)
        overOptions(dialog)
        local box = editBoxOf(dialog)
        if box then
            box:SetText(default or "")
            box:HighlightText()
            box:SetFocus()
        end
    end
    d.OnAccept = function(dialog)
        if kind == "confirm" then
            fn()
        elseif kind ~= "show" then
            local box = editBoxOf(dialog)
            fn(box and box:GetText() or "")
        end
    end
    d.EditBoxOnEnterPressed = function(box)
        local dialog = box:GetParent()
        if d.OnAccept then
            d.OnAccept(dialog)
        end
        dialog:Hide()
    end
    d.EditBoxOnEscapePressed = function(box)
        box:GetParent():Hide()
    end
    StaticPopup_Show(key, text)
end

-- a preset action's outcome: the page again (its picker's entries, the fields' values), or why it did not happen
local function presetDone(ok, why)
    if not ok and why then
        Hekili:Print(why)
    end
    ACR:NotifyChange("Hekili")
end

local function presetLabel(id, name)
    local _, builtIn = ns.FindPreset(id, name)
    return builtIn and ns.PresetLabel(name) or name
end

local PRESET = {
    -- a pick over unsaved changes asks first (owner 12-18); a cancel shows the selected one again
    pick = function(page, name)
        local id = page.ctx.id
        local function apply()
            presetDone(ns.ApplySpecPreset(id, name), format(L["Preset %s cannot be applied yet."], presetLabel(id, name)))
        end
        if name == ns.SelectedPreset(id) and not ns.PresetChanged(id) then
            return
        end
        if ns.PresetChanged(id) then
            P.Ask("confirm", format(L["Discard your unsaved changes and use %s?"], presetLabel(id, name)), nil, apply)
            page.picker:SetValue(page.presetNode.value) -- the selected one until the question is answered
        else
            apply()
        end
    end,
    save = function(page)
        local id = page.ctx.id
        local _, builtIn = ns.FindPreset(id, ns.SelectedPreset(id))
        if builtIn then
            return P.Ask("name", L["Name the new preset:"], "", function(name)
                presetDone(ns.SaveSpecPreset(id, name))
            end)
        end
        presetDone(ns.SaveSpecPreset(id))
    end,
    -- (review I1, no-loss) Revert acts only over unsaved changes (after the upgrade: every older value): it asks first
    revert = function(page)
        local id = page.ctx.id
        local name = ns.SelectedPreset(id)
        P.Ask("confirm", format(L["Discard your unsaved changes and use %s?"], presetLabel(id, name)), nil, function()
            presetDone(ns.ApplySpecPreset(id, name), format(L["Preset %s cannot be applied yet."], presetLabel(id, name)))
        end)
    end,
    saveas = function(page)
        P.Ask("name", L["Name the new preset:"], "", function(name)
            presetDone(ns.SaveSpecPreset(page.ctx.id, name))
        end)
    end,
    rename = function(page)
        local id, from = page.ctx.id, ns.SelectedPreset(page.ctx.id)
        P.Ask("name", format(L["Rename %s to:"], from), from, function(name)
            presetDone(ns.RenameSpecPreset(id, from, name))
        end)
    end,
    delete = function(page)
        local id, name = page.ctx.id, ns.SelectedPreset(page.ctx.id)
        P.Ask("confirm", format(L["Delete the preset %s? Your current settings stay."], name), nil, function()
            presetDone(ns.DeleteSpecPreset(id, name))
        end)
    end,
    export = function(page)
        local id, name = page.ctx.id, ns.SelectedPreset(page.ctx.id)
        P.Ask("show", L["Copy this text to share the preset (Ctrl+C):"], Hekili.SerializePreset(id, name))
    end,
    import = function(page)
        local id = page.ctx.id
        P.Ask("paste", L["Paste a preset's text (Ctrl+V):"], "", function(text)
            local name, payload = Hekili.DeserializePreset(text, id)
            if not name then
                return presetDone(false, payload)
            end
            local saved, why, dropped = ns.ImportSpecPreset(id, name, payload)
            if saved and dropped > 0 then
                Hekili:Print(format(L["Imported the preset %s; dropped values of unknown settings or of the wrong type: %d."], saved, dropped))
            elseif saved then
                Hekili:Print(format(L["Imported the preset %s."], saved))
            end
            presetDone(saved, why)
        end)
    end,
}
P.PRESET = PRESET -- the specs drive the actions

-- the picker's entries, selection and Save / Revert from the store (a value edited on the page or elsewhere)
local function showPresets(page)
    if not page.picker then
        return
    end
    page.ctx.presets = P.Presets(page.ctx.id)
    local n = P.PresetNode(page.ctx)
    page.presetNode = n
    page.picker:SetTexts(n.texts)
    page.picker:SetPresets(n.list, n.order, n.value)
    page.picker:SetState(n.canSave, n.canRevert)
    page.picker:SetMenu(n.menu)
end

local build
local BUILD = {
    row = function(page, n)
        local w = AceGUI:Create("HekiliKitRow")
        if n.style then
            w:SetStyle(n.style)
        end
        for _, c in ipairs(n.children) do
            w:AddChild(build(page, c))
        end
        return w
    end,
    -- the header band: the controller's columns built as controls, the kit's HekiliSpecHeader lays them out
    header = function(page, n)
        local w = AceGUI:Create("HekiliSpecHeader")
        local left, rows = {}, {}
        for i, c in ipairs(n.left) do
            left[i] = build(page, c)
        end
        for i, r in ipairs(n.rows) do
            local kids = {}
            for j, c in ipairs(r.children) do
                kids[j] = build(page, c)
            end
            rows[i] = { label = r.label, children = kids }
        end
        w:SetContent({ icon = n.icon, title = n.title, left = left, rows = rows })
        return w
    end,
    card = function(page, n)
        local w = AceGUI:Create("HekiliKitCard")
        w:SetTitle(n.title)
        w:SetBlurb(n.blurb)
        w:SetStyle(n.style)
        local reset = AceGUI:Create("HekiliKitIcon")
        reset:SetIcon("UI-RefreshButton", 16) -- the old pages' reload icon (Options.lua reloadPack)
        reset:SetDisabled(not n.changed)
        tip(reset, n.reset)
        reset:SetCallback("OnClick", function()
            local keys = {} -- the changed fields only: an untouched one keeps its unset value
            for _, f in ipairs(n.children) do
                if resettable(page, f) then
                    keys[#keys + 1] = f.key
                end
            end
            write(page, page.store.reset, keys)
        end)
        w:SetAction(reset)
        page.cards[#page.cards + 1] = { node = n, reset = reset, tip = n.reset }
        if n.advancedOnly then
            page.adv[#page.adv + 1] = w
        end
        for _, c in ipairs(n.children) do
            w:AddChild(build(page, c))
        end
        return w
    end,
    divider = function(page, n)
        local w = AceGUI:Create("HekiliKitDivider")
        w:SetStyle(n.style)
        page.adv[#page.adv + 1] = w
        return w
    end,
    icon = function(page, n)
        local w = AceGUI:Create("HekiliKitIcon")
        w:SetIcon(n.icon, 24)
        w:SetDisabled(n.disabled)
        w:SetCallback("OnClick", function()
            ACTIONS[n.action](page)
        end)
        tip(w, n.tooltip)
        if n.action == "open" then
            page.open = w -- follows the priority (refresh)
        end
        return w
    end,
    -- a header check box that acts (Advanced, Active): not a setting, no default
    switch = function(page, n)
        local w = AceGUI:Create("HekiliKitToggle")
        w:SetLabel(n.label)
        w:SetValue(n.value)
        w:SetTooltip(n.tooltip)
        w:SetDisabled(n.disabled)
        w:SetCallback("OnValueChanged", function(_, _, v)
            ACTIONS[n.action](page, v, w)
        end)
        return w
    end,
    text = function(page, n)
        local w = AceGUI:Create("HekiliKitText")
        w:SetText(n.text)
        if n.hideAdvanced then -- shown only while its card of advanced settings is not
            page.noAdv[#page.noAdv + 1] = w
        end
        return w
    end,
    -- (lane SET-E) the priority tabs: a pick is a structure change, the window builds the page again on that tab
    tabs = function(page, n)
        local w = AceGUI:Create("HekiliKitTabs")
        w:SetTabs(n.tabs)
        w:SetCallback("OnTabSelected", function(_, _, i)
            local t = n.tabs[i]
            if t and not t.selected then
                P.picked[page.ctx.id] = { tab = t.name, running = page.ctx.priority }
                ACR:NotifyChange("Hekili")
            end
        end)
        return w
    end,
    -- (1.2.0 presets) the header's preset picker: each action asks first where it must, then rebuilds the page
    presets = function(page, n)
        local w = AceGUI:Create("HekiliPresetPicker")
        page.picker, page.presetNode = w, n
        w:SetTexts(n.texts)
        w:SetPresets(n.list, n.order, n.value)
        w:SetState(n.canSave, n.canRevert)
        w:SetMenu(n.menu)
        w:SetCallback("OnValueChanged", function(_, _, v)
            PRESET.pick(page, v)
        end)
        w:SetCallback("OnSave", function()
            PRESET.save(page)
        end)
        w:SetCallback("OnRevert", function()
            PRESET.revert(page)
        end)
        w:SetCallback("OnMenu", function(_, _, key)
            PRESET[key](page)
        end)
        return w
    end,
    button = function(page, n)
        local w = AceGUI:Create("HekiliKitButton")
        w:SetText(n.text)
        w:SetDisabled(n.disabled)
        w:SetCallback("OnClick", function()
            ACTIONS[n.action](page)
        end)
        tip(w, n.tooltip)
        if n.action == "open" then
            page.open = w -- follows the priority (refresh)
        end
        return w
    end,
}

function build(page, n)
    if BUILD[n.type] then
        return BUILD[n.type](page, n)
    end
    local w = AceGUI:Create(FIELDS[n.type])
    w:SetLabel(n.label)
    if n.type == "slider" then
        w:SetSliderValues(n.min, n.max, n.step)
    elseif n.type == "choice" then
        w:SetList(n.list, n.order)
        w:SetBare(n.bare)
    end
    w:SetAdvanced(n.advanced)
    if n.advanced then
        page.adv[#page.adv + 1] = w
    end
    show(w, n)
    w:SetCallback("OnValueChanged", function(_, _, v)
        if n.key == "package" then -- a structure change: the tree's ready check and the page's context follow
            P.picked[page.ctx.id] = nil -- (E4) the page opens on the new running priority's tab
            page.store.set(n.key, v)
            ACR:NotifyChange("Hekili")
            return
        end
        write(page, page.store.set, n.key, v)
    end)
    page.fields[#page.fields + 1] = { node = n, widget = w }
    return w
end

local live = setmetatable({}, { __mode = "k" }) -- the pages on screen: refreshed on Hekili:SettingsChanged

--- Builds the page of spec `id` on `page` (a HekiliSettingsPage): the controllers' tree, rendered once; the host's
--- SetWidth lays it out.
function P.Render(page, id)
    page.ctx, page.fields, page.cards, page.open, page.picker = P.Context(id), {}, {}, nil, nil
    page.store = P.Store(id, function() -- the shown tab's priority (P.Tabs sets ctx.tab; nil without a strip)
        return page.ctx and page.ctx.tab
    end)
    page.adv, page.noAdv = {}, {}
    local tree = P.View(page.ctx, page.store)
    page:PauseLayout() -- one layout for the whole tree (review 3.1 consequence 4)
    page:ReleaseChildren()
    page:SetStyle(tree.style)
    for _, n in ipairs(tree.children) do
        page:AddChild(build(page, n))
    end
    for _, w in ipairs(page.adv) do -- after AddChild, which shows every frame
        K.SetHidden(w, not page.ctx.advanced)
    end
    for _, w in ipairs(page.noAdv) do
        K.SetHidden(w, page.ctx.advanced)
    end
    page:ResumeLayout()
    page.tree = tree
    live[page] = true
end

--- Every field's value, default line and changed marker again, and each card's Reset, in place (no rebuild).
local function refresh(page)
    if not page.store then
        return
    end
    -- the priority may have changed elsewhere (the minimap menu, a delete): the per-priority fields follow (P.BindField)
    local running = page.store.get("package")
    if page.tree and page.tree.tabs and running ~= page.ctx.priority then
        P.picked[page.ctx.id] = nil -- (E4) the strip's marker and the shown tab follow: a structure change
        ACR:NotifyChange("Hekili")
        return
    end
    page.ctx.packExists = rawget(Hekili.DB.profile.packs, running) ~= nil
    page:PauseLayout() -- one layout for the whole page, not one per field
    for _, f in ipairs(page.fields) do
        show(f.widget, P.BindField(f.node, page.store, page.ctx))
    end
    for _, c in ipairs(page.cards) do
        local changed = false
        for _, f in ipairs(c.node.children) do -- a divider is never changed
            changed = changed or resettable(page, f)
        end
        c.node.changed = changed
        c.reset:SetDisabled(not changed)
    end
    if page.open then -- no priority ("(none)", or a deleted one): nothing to open
        page.open:SetDisabled(not page.ctx.packExists)
    end
    showPresets(page) -- a value edited: the preset's changed mark, Save and Revert follow
    page:ResumeLayout()
    K.RequestLayout(page)
end

AceGUI:RegisterWidgetType("HekiliSettingsPage", function()
    return K.NewContainer("HekiliSettingsPage", "container", { layout = "stack", gap = "l", background = false }, {
        OnAcquire = function(self)
            self:KitAcquire()
            self.ctx, self.store, self.fields, self.cards, self.tree, self.open, self.adv =
                nil, nil, nil, nil, nil, nil, nil
            self.picker, self.presetNode = nil, nil
            self.writing = nil
        end,
        OnRelease = function(self)
            self:KitRelease()
            live[self] = nil
            self.writing = nil
            self.ctx, self.store, self.fields, self.cards, self.tree, self.open, self.adv =
                nil, nil, nil, nil, nil, nil, nil
            self.picker, self.presetNode = nil, nil
        end,
        SetText = function() end, -- the description leaf's text: the page draws its own
        SetFontObject = function() end,
        SetCustomData = function(self, id) -- the leaf's `arg`: the spec id
            P.Render(self, id)
        end,
        Refresh = refresh,
    })
end, 1)

-- `/hekili set spec`, the minimap menu: a change made elsewhere shows on an open page (a profile switch comes another
-- way: ProfileChanged -> TotalRefresh -> RefreshOptions and the window's rebuild render the page again)
hooksecurefunc(Hekili, "SettingsChanged", function()
    for page in pairs(live) do
        if not page.writing then
            page:Refresh()
        end
    end
end)

-- The host --------------------------------------------------------------------------------------------------------

local function off()
    return Hekili.settingsPageOff == true
end

-- [option] = its own `hidden` (false: none): the registered settings' options are reused by every build, wrapped once
local wrapped = setmetatable({}, { __mode = "k" })

--- Whether option `o` hides itself (its own `hidden`, not the page's wrapper): the page leaves out what the old page
--- does not show (a setting for one race).
function P.OwnHidden(o, info)
    local h = wrapped[o]
    if h == nil then
        h = o.hidden
    end
    if type(h) == "function" then
        return h(info) and true or false
    end
    return h == true
end

--- Puts the page on spec `id`'s Specialization Settings group `core` (Options.lua EmbedSpecOptions): one
--- description leaf; every old entry is hidden while the page shows (Hekili.settingsPageOff shows them instead).
function P.Host(core, id)
    local function hide(o)
        if wrapped[o] ~= nil then
            return
        end
        local h = o.hidden
        wrapped[o] = h
        if h == nil then
            wrapped[o] = false
        end -- nil, a boolean or a function: none of this tab's entries names a handler method
        o.hidden = function(...)
            if not off() then
                return true
            end
            if type(h) == "function" then
                return h(...)
            end
            return h
        end
    end
    for _, o in pairs(core.args) do
        hide(o)
    end
    for _, o in pairs(core.plugins and core.plugins.settings or {}) do
        hide(o)
    end
    core.args.settingsPage = {
        type = "description",
        name = "",
        order = 0,
        width = "full",
        dialogControl = "HekiliSettingsPage",
        arg = id,
        hidden = off,
    }
end
