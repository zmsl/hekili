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

--- A retired priority's saved values in spec profile `sp` fill each priority of `names` (its successor, or the spec's
--- remaining ones) for every key that one has no value of its own, then the retired entry goes (kept when no priority
--- took it): no value the player set is dropped, none set on the destination is overwritten.
function Engine.MergePackSettings(sp, from, names)
    local ps = sp and rawget(sp, "packSettings")
    local t = ps and ps[from]
    if not t then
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

--- Runs every store step above spec profile `sp`'s marker, in order (Engine.STORE_STEPS). True when it is current.
function Engine.MigrateStore(sp, ctx)
    for n = (rawget(sp, "settingsStore") or 0) + 1, #Engine.STORE_STEPS do
        if not Engine.STORE_STEPS[n](sp, ctx) then
            return false
        end
        sp.settingsStore = n
    end
    return true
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
