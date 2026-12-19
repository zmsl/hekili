local _, ns = ...
-- Engine/Settings.lua: the profile port (restructure plan, Task 6). The engine reads its configuration only through
-- Engine.settings; Options owns the AceDB profile and calls Engine.Configure(profile) at load, on every AceDB profile
-- change, and after any setter that writes one of the copied scalars. Subtables are assigned by reference (an edit
-- inside profile.specs[id] or profile.toggles is live with no call); scalars are copied (a scalar edit needs a call).

local Engine = Hekili.Engine

local settings = {
    version = 0,
    -- by reference
    specs = false,
    packs = false,
    toggles = false,
    displays = false,
    performance = false,
    notifications = false,
    specChoice = false,
    specMigrated = false,
    -- copied
    enabled = false,
    screenshot = false,
}
Engine.settings = settings
-- The settings store (1.0.0 settings, lane A). A spec's saved values (profile.specs[id], `sp` below): a common setting's
-- (entry.common: the shared content's, and every health threshold, ns.HealthOption) in sp.settings[key], every other
-- setting's per priority in sp.packSettings[<priority id>][key] (ns.PackID: a priority's stable id, never its display
-- name). An unset value is the default: nothing seeds defaults into the profile, so a changed default reaches every
-- player who never set the value. No setting reads both layers.

--- The default of setting `entry` (Spec.lua RegisterSetting's { name, default, defaults, common, ... }) under
--- priority `pack`: the registration's per-priority default for it, else its `default`.
function Engine.SettingDefault(entry, pack)
    local d = entry.defaults
    local v = d and pack and d[pack]
    if v ~= nil then
        return v
    end
    return entry.default
end

local NO_PACK = { ["(none)"] = true }

-- The table holding `entry`'s saved value in spec profile `sp` under priority `pack` (nil: none yet, or no priority).
local function layer(sp, entry, pack)
    if not sp then
        return nil
    end
    if entry.common then
        return rawget(sp, "settings")
    end
    local ps = rawget(sp, "packSettings")
    return ps and pack and ps[pack]
end

--- The value of setting `entry` for spec profile `sp` under priority `pack` (the spec's selected one, sp.package,
--- unless a caller names another): the saved value of its layer, else its default for that priority.
function Engine.SettingValue(sp, entry, pack)
    local t = layer(sp, entry, pack)
    local v = t and t[entry.name]
    if v ~= nil then
        return v
    end
    return Engine.SettingDefault(entry, pack)
end

--- Saves `value` as setting `entry`'s value in spec profile `sp` under priority `pack` (nil: unset, back to the
--- default). False when there is no profile, or no priority for a per-priority setting. The caller refreshes
--- (Hekili:SettingsChanged).
function Engine.SetSetting(sp, entry, pack, value)
    if not sp then
        return false
    end
    if entry.common then
        sp.settings = sp.settings or {}
        sp.settings[entry.name] = value
        return true
    end
    if not pack or NO_PACK[pack] then
        return false
    end
    local ps = rawget(sp, "packSettings")
    if not ps then
        ps = {}
        sp.packSettings = ps
    end
    local t = ps[pack]
    if not t then
        if value == nil then
            return true
        end
        t = {}
        ps[pack] = t
    end
    t[entry.name] = value
    return true
end

local function plain(v)
    local ty = type(v)
    return ty ~= "table" and ty ~= "function"
end

--- Fills `dst` (wiped first) with the effective values of spec profile `sp` under priority `pack`: the plain values
--- saved in sp.settings (a key no registration names passes through, as the profile read did), overlaid by every
--- registered setting's resolved value (`entries`). Returns `dst`. Allocation-free once `dst` holds the keys.
function Engine.FillSettings(dst, sp, entries, pack)
    for k in pairs(dst) do
        dst[k] = nil
    end
    local saved = sp and rawget(sp, "settings")
    if saved then
        for k, v in pairs(saved) do
            if plain(v) then
                dst[k] = v
            end
        end
    end
    for i = 1, entries and #entries or 0 do
        local e = entries[i]
        local v = Engine.SettingValue(sp, e, pack)
        if plain(v) then -- an `if`: v may be false
            dst[e.name] = v
        else
            dst[e.name] = nil
        end
    end
    return dst
end

--- A priority's saved values in spec profile `sp` follow it: to priority `to` (a rename), copied there (`copy`: a
--- priority copied), or dropped (`to` nil: a priority deleted).
function Engine.MovePackSettings(sp, from, to, copy)
    local ps = sp and rawget(sp, "packSettings")
    local t = ps and ps[from]
    if not t then
        return
    end
    if to then
        local dst = {}
        for k, v in pairs(t) do
            dst[k] = v
        end
        ps[to] = dst
    end
    if not copy then
        ps[from] = nil
    end
end

-- (1.2.0 presets, L2328) spec profile `sp`'s saved presets (sp.presets.list), nil when it has none
local function presetList(sp)
    local pr = rawget(sp, "presets")
    return type(pr) == "table" and type(pr.list) == "table" and pr.list or nil
end

local function mergeInto(ps, from, names)
    local t = type(ps) == "table" and ps[from]
    if type(t) ~= "table" then
        return
    end
    local took = false
    for _, to in ipairs(names) do
        if to ~= from and not NO_PACK[to] then
            took = true
            local dst = ps[to] or {}
            ps[to] = dst
            for k, v in pairs(t) do
                if dst[k] == nil then
                    dst[k] = v
                end
            end
        end
    end
    if took then
        ps[from] = nil
    end
end

--- A retired priority's saved values in spec profile `sp` fill each priority of `names` (its successor, or the spec's
--- remaining ones) for every key that one has no value of its own, then the retired entry goes (kept when no priority
--- took it): no value the player set is dropped, none set on the destination is overwritten. Each saved preset's
--- values go the same way (L2328: no value lost).
function Engine.MergePackSettings(sp, from, names)
    if not sp then
        return
    end
    mergeInto(rawget(sp, "packSettings"), from, names)
    for _, p in pairs(presetList(sp) or {}) do
        if type(p) == "table" then
            mergeInto(p.packSettings, from, names)
        end
    end
end

--- The active spec's effective values (Engine.FillSettings), rebuilt by Hekili:SettingsChanged: the simulation's
--- `settings.<key>` and the belief's plain copy read this one table. Its identity never changes.
Engine.effective = {}

--- Store step 1: the values saved before the store (every default was seeded into sp.settings) moved into its shape,
--- under the priority names `packNames` (step 2 moves them onto the ids). A value equal to the setting's registered
--- default is cleared (seeded and chosen cannot be told apart; unset shows the same and lets a later default change
--- through); a common setting's other value stays; a per-priority setting's other value is copied into each priority
--- that has none of its own and differs from that priority's default (`idOf(name)`: the id its `defaults` use), then
--- removed from sp.settings. Unregistered keys are left alone. With no priority yet nothing moves (false).
function Engine.MigrateSettings(sp, entries, packNames, idOf)
    if not sp or #packNames == 0 then
        return false
    end
    local saved = rawget(sp, "settings")
    for _, e in ipairs(saved and entries or {}) do
        local v = saved[e.name]
        if v ~= nil and v ~= e.default and not e.common then
            for _, p in ipairs(packNames) do
                local own = layer(sp, e, p)
                local pid = idOf and idOf(p) or p
                if (not own or own[e.name] == nil) and v ~= Engine.SettingDefault(e, pid) then
                    Engine.SetSetting(sp, e, p, v)
                end
            end
        end
        if v ~= nil and (v == e.default or not e.common) then
            saved[e.name] = nil -- step 1 deletes the original (owner 2026-11-29: no unread copies kept)
        end
    end
    return true
end

--- Store step 2 (owner 2026-11-29): the values saved per priority name move onto the priority's stable id
--- (`idOf(name)`, nil: no such priority; that key stays as it is). Copied first, fill-missing, sorted by name.
function Engine.MigrateIDs(sp, idOf)
    local ps = rawget(sp, "packSettings")
    local names = {}
    for k in pairs(ps or {}) do
        names[#names + 1] = k
    end
    table.sort(names)
    for _, name in ipairs(names) do
        local id = idOf(name)
        if id and id ~= name then
            local dst = ps[id] or {}
            ps[id] = dst
            for k, v in pairs(ps[name]) do
                if dst[k] == nil then
                    dst[k] = v
                end
            end
            ps[name] = nil -- step 2 deletes the original (owner 2026-11-29: no unread copies kept)
        end
    end
    return true
end

--- The store's migration steps, in order: step n runs once on a spec profile whose marker (`sp.settingsStore`, 0 when
--- unset) is below n, then sets the marker to n. A step that cannot run yet (false) stops the walk; the next call
--- resumes there. `ctx`: { entries = the spec's registrations, names = its priority names, idOf = name -> id }.
--- Adding a step (owner 2026-11-29: settings upgrade through versioning): append it as the next number; never edit or
--- reorder a shipped step (a saved profile's marker counts them); move the value, then delete the original; give it
--- its own spec from every older version (tests/Forever/settings_store_spec.lua "the store's migration steps", and
--- tests/Forever/settings_migration_spec.lua for a profile end to end).
Engine.STORE_STEPS = {
    function(sp, ctx)
        return Engine.MigrateSettings(sp, ctx.entries, ctx.names, ctx.idOf)
    end,
    function(sp, ctx)
        return Engine.MigrateIDs(sp, ctx.idOf)
    end,
}

-- A saved copy `p` ({ settings, packSettings, store }) through the store steps above its own marker, as a spec profile
-- would go (ns.MigrateSpecSettings gates on the lowest marker, Engine.StoreMarker). True when current.
local function migrateCopy(p, ctx)
    local view = { settings = p.settings, packSettings = p.packSettings, settingsStore = p.store }
    local ok = Engine.MigrateStore(view, ctx)
    p.settings, p.packSettings, p.store = view.settings, view.packSettings, view.settingsStore or 0
    return ok
end

--- Runs every store step above spec profile `sp`'s marker, in order (Engine.STORE_STEPS), on its live values and on
--- each saved preset from that preset's own marker (L2328: a renamed or moved key moves inside every saved copy too).
--- True when the live values are current.
function Engine.MigrateStore(sp, ctx)
    for _, p in pairs(presetList(sp) or {}) do
        if type(p) == "table" then
            migrateCopy(p, ctx)
        end
    end
    for n = (rawget(sp, "settingsStore") or 0) + 1, #Engine.STORE_STEPS do
        if not Engine.STORE_STEPS[n](sp, ctx) then
            return false
        end
        sp.settingsStore = n
    end
    return true
end

--- The lowest store marker of spec profile `sp`: its live values' and each saved preset's (0 when unset).
function Engine.StoreMarker(sp)
    local low = rawget(sp, "settingsStore") or 0
    for _, p in pairs(presetList(sp) or {}) do
        if type(p) == "table" and (p.store or 0) < low then
            low = p.store or 0
        end
    end
    return low
end

-- Presets (1.2.0, L2328, presets-owner-page.md) ---------------------------------------------------------------------
-- A preset is { settings = { [key] = value }, packSettings = { [priority id] = { [key] = value } }, potion = key,
-- store = marker }: the two layers above and the spec's potion choice (sp.potion, L2328 decision 1), only values set
-- (unset = the default). Saved ones live in sp.presets.list[name]; the built-in
-- ones come from the code each version and are never saved (no `store`: current). sp.presets.selected names the one
-- the live values came from (nil: none yet, read as the built-in Default). Options only, never per update.

-- a copy of layer `t` (nil when it holds no value): an empty priority table is no value
local function copyLayer(t, depth)
    if type(t) ~= "table" then
        return nil
    end
    local out
    for k, v in pairs(t) do
        if type(v) == "table" then
            v = depth > 1 and copyLayer(v, depth - 1) or nil
        end
        if v ~= nil then
            out = out or {}
            out[k] = v
        end
    end
    return out
end

-- whether layers `a` and `b` hold the same values (nil and an empty table alike)
local function sameLayer(a, b, depth)
    a, b = copyLayer(a, depth) or {}, copyLayer(b, depth) or {}
    for k, v in pairs(a) do
        if depth > 1 and type(v) == "table" then
            if not sameLayer(v, b[k], depth - 1) then
                return false
            end
        elseif b[k] ~= v then
            return false
        end
    end
    for k in pairs(b) do
        if a[k] == nil then
            return false
        end
    end
    return true
end

local function presetsOf(sp)
    local pr = rawget(sp, "presets")
    if type(pr) ~= "table" then
        pr = {}
        sp.presets = pr
    end
    if type(pr.list) ~= "table" then
        pr.list = {}
    end
    return pr
end

--- Saves spec profile `sp`'s live values as preset `name` (replacing one of that name), with the live store marker,
--- and selects it. Returns the preset.
function Engine.SavePreset(sp, name)
    local pr = presetsOf(sp)
    local p = {
        settings = copyLayer(rawget(sp, "settings"), 1),
        packSettings = copyLayer(rawget(sp, "packSettings"), 2),
        potion = rawget(sp, "potion"),
        store = rawget(sp, "settingsStore") or 0,
    }
    pr.list[name] = p
    pr.selected = name
    return p
end

--- Applies `preset` (a saved one or a built-in) as preset `name` to spec profile `sp`: a scratch copy runs the store
--- steps above its marker (`ctx` as MigrateStore's), then the live layers are cleared (the settings table wiped in
--- place: AceDB's default) and the copy's values put in, and `name` is selected. False, with nothing changed, when a
--- step cannot run yet.
function Engine.ApplyPreset(sp, name, preset, ctx)
    local scratch = {
        settings = copyLayer(preset.settings, 1),
        packSettings = copyLayer(preset.packSettings, 2),
        settingsStore = preset.store or #Engine.STORE_STEPS,
    }
    if not Engine.MigrateStore(scratch, ctx) then
        return false
    end
    local live = rawget(sp, "settings")
    if type(live) == "table" then
        for k in pairs(live) do
            live[k] = nil
        end
        for k, v in pairs(scratch.settings or {}) do
            live[k] = v
        end
    else
        sp.settings = scratch.settings
    end
    sp.packSettings = scratch.packSettings
    sp.settingsStore = scratch.settingsStore
    sp.potion = preset.potion -- nil: the spec's default
    presetsOf(sp).selected = name
    return true
end

-- layer `t` (a copy) without the values equal to their registration's current default (`byName`): `pack` the priority
-- id whose defaults count (depth 1), or each priority's own (depth 2); an unregistered key stays
local function setOnly(t, depth, byName, pack)
    t = copyLayer(t, depth)
    for k, v in pairs(t or {}) do
        if depth > 1 then
            t[k] = setOnly(v, 1, byName, k)
        elseif byName[k] and v == Engine.SettingDefault(byName[k], pack) then
            t[k] = nil
        end
    end
    return t
end

-- the potion as saved, nil when it is the default (`d`: the spec's; "default": the page's entry for it)
local function potionOf(v, d)
    if v == "default" or v == d then
        return nil
    end
    return v
end

--- Whether spec profile `sp`'s live values differ from `preset`'s. With `ctx` ({ entries = the spec's registrations,
--- pack = the selected priority's id, potion = the spec's default potion }), a value equal to its current default
--- counts as unset on either side (L2328: the setter saves a default picked again; the compare alone ignores it).
function Engine.PresetDiffers(sp, preset, ctx)
    local a, b = rawget(sp, "settings"), preset.settings
    local pa, pb = rawget(sp, "packSettings"), preset.packSettings
    local d = ctx and ctx.potion
    if ctx then
        local byName = {}
        for _, e in ipairs(ctx.entries or {}) do
            byName[e.name] = e
        end
        a, b = setOnly(a, 1, byName, ctx.pack), setOnly(b, 1, byName, ctx.pack)
        pa, pb = setOnly(pa, 2, byName), setOnly(pb, 2, byName)
    end
    return not (
        sameLayer(a, b, 1)
        and sameLayer(pa, pb, 2)
        and potionOf(rawget(sp, "potion"), d) == potionOf(preset.potion, d)
    )
end

--- Preset `from` renamed `to` (false: no such preset, or `to` taken); the selection follows.
function Engine.RenamePreset(sp, from, to)
    local list = presetList(sp)
    if not list or not list[from] or list[to] then
        return false
    end
    list[to], list[from] = list[from], nil
    if sp.presets.selected == from then
        sp.presets.selected = to
    end
    return true
end

--- Preset `name` deleted (false: none); when it was the selected one, none is (the live values stay).
function Engine.DeletePreset(sp, name)
    local list = presetList(sp)
    if not list or not list[name] then
        return false
    end
    list[name] = nil
    if sp.presets.selected == name then
        sp.presets.selected = nil
    end
    return true
end

local function plainLayer(t, depth)
    if t == nil then
        return true
    end
    if type(t) ~= "table" then
        return false
    end
    for k, v in pairs(t) do
        if type(k) ~= "string" and type(k) ~= "number" then
            return false
        end
        if depth > 1 then
            if type(v) ~= "table" or not plainLayer(v, depth - 1) then
                return false
            end
        elseif not plain(v) then
            return false
        end
    end
    return true
end

--- Whether `p` has a preset's shape (an import's trust check): the two layers as tables of plain values, and a store
--- marker this version knows.
function Engine.ValidPreset(p)
    return type(p) == "table"
        and type(p.store) == "number"
        and p.store >= 0
        and p.store <= #Engine.STORE_STEPS
        and p.store == math.floor(p.store)
        and (p.potion == nil or type(p.potion) == "string")
        and plainLayer(p.settings, 1)
        and plainLayer(p.packSettings, 2)
end

--- Point the engine at `profile`: its subtables by reference, its scalars copied; bumps `settings.version`.
function Engine.Configure(profile)
    settings.specs = profile.specs
    settings.packs = profile.packs
    settings.toggles = profile.toggles
    settings.displays = profile.displays
    settings.performance = profile.performance
    settings.notifications = profile.notifications
    settings.specChoice = profile.specChoice
    settings.specMigrated = profile.specMigrated
    settings.enabled = profile.enabled
    settings.screenshot = profile.screenshot
    settings.version = settings.version + 1
end

--- The settings group `group` (range, keybindings: what the engine and the shared resolve act on) of the style
--- `display` (a display's config) draws with: `display[ style ][ group ]`, or classic's when that style offers none.
function Engine.StyleGroup(display, group)
    local own = display[display.style or "classic"]
    local g = type(own) == "table" and own[group]
    if type(g) == "table" then
        return g
    end
    return display.classic[group]
end
