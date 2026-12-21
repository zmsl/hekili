-- Engine/Schema/Spec/Packs.lua
-- The built-in packs into the profile: a spec's DefaultPackage, RestoreDefaults (decode, retire, notify) and
-- RestoreDefault. Loads after Spec/All.lua: nothing here runs at load.

local addon, ns = ...
local L = ns.L
local Hekili = _G[ addon ]
local class = Hekili.Class
local insert = table.insert
local format = string.format

--- A spec's default priority: the package its NewClass entry names (nil for none); load order never changes it.
function ns.DefaultPackage( specID )
    local s = class.specs[ specID ]
    return s and s.options.package
end


-- A priority name as an id's slug: lowercase letters and digits, runs of anything else one dash.
local function slugOf( name )
    local s = tostring( name ):lower():gsub( "[^%w]+", "-" ):gsub( "^%-+", "" ):gsub( "%-+$", "" )
    return s ~= "" and s or "priority"
end

--- A new custom priority id for a priority named `name`: `custom-<slug>`, with a numeric suffix while any priority,
--- any registered built-in or any saved values (a spec's packSettings key) already holds it.
local function takenIDs( p )
    local taken = {}
    for _, pk in pairs( p.packs ) do
        if type( pk ) == "table" and pk.id then taken[ pk.id ] = true end
    end
    for _, v in pairs( class.packs ) do
        if v.id then taken[ v.id ] = true end
    end
    for _, sp in pairs( p.specs ) do
        local ps = type( sp ) == "table" and rawget( sp, "packSettings" )
        for k in pairs( ps or {} ) do taken[ k ] = true end
        -- (1.2.0 presets) a saved preset's values too: an id they hold is never given to a new priority
        local pr = type( sp ) == "table" and rawget( sp, "presets" )
        for _, preset in pairs( type( pr ) == "table" and type( pr.list ) == "table" and pr.list or {} ) do
            for k in pairs( type( preset ) == "table" and type( preset.packSettings ) == "table" and preset.packSettings or {} ) do
                taken[ k ] = true
            end
        end
    end
    return taken
end

function ns.NewPackID( name )
    local taken = takenIDs( Hekili.Engine.settings )
    local base = "custom-" .. slugOf( name )
    local id, n = base, 1
    while taken[ id ] do
        n = n + 1
        id = base .. "-" .. n
    end
    return id
end

--- (1.0.0 settings, owner 2026-11-29) Priority `name`'s stable id, the key of its saved setting values (never its
--- display name): a built-in's from its registration (RegisterPackIDs), a custom one's generated once and saved in its
--- table (a rename keeps it). Nil for no priority, "(none)", and another class's built-in until that class loads.
function ns.PackID( name )
    local p = Hekili.Engine.settings
    local pk = name and p.packs and rawget( p.packs, name )
    if type( pk ) ~= "table" then
        local reg = name and class.packs[ name ] -- a built-in not decoded yet: its registration names it
        return reg and reg.id
    end
    if pk.builtIn then
        local reg = class.packs[ name ]
        if reg and reg.id then
            pk.id = reg.id
            return pk.id
        end
        if not class.retiredPacks[ name ] then return pk.id end
    end
    if not pk.id then pk.id = ns.NewPackID( name ) end
    return pk.id
end

--- An imported priority `payload` saved as `name`: it keeps the id it carries (a custom one's) unless another
--- priority, a built-in or saved values hold it, else it gets a new one. A priority it replaces under that name keeps
--- its values when the import carries its id (the same priority again) or none (an export from before ids: the same
--- priority, S9-2); a built-in's stay under its id and return with it; otherwise they go with it, as a delete.
function ns.ImportPack( name, payload )
    local p = Hekili.Engine.settings
    local old = rawget( p.packs, name )
    local oldID = type( old ) == "table" and ns.PackID( name ) or nil
    local carried = payload.id
    if carried == nil then carried = oldID end -- a built-in's id still fails the `custom-` pattern below
    payload.id = nil
    p.packs[ name ] = payload
    if type( carried ) == "string" and carried:match( "^custom%-[a-z0-9%-]+$" )
        and ( carried == oldID or not takenIDs( p )[ carried ] ) then
        payload.id = carried
    end
    ns.PackID( name )
    -- A built-in's values stay under its id: it decodes again at the next RestoreDefaults (never drop a value set).
    if oldID and oldID ~= payload.id and not old.builtIn then
        Hekili.Engine.MovePackSettings( rawget( p.specs, old.spec ), oldID, nil )
    end
end

--- Priority `from` renamed `to`: its table moves, its id (so its setting values) with it; a spec that chose it follows.
function ns.RenamePack( from, to )
    local p = Hekili.Engine.settings
    local pk = rawget( p.packs, from )
    p.packs[ from ] = nil
    p.packs[ to ] = pk
    for _, sp in pairs( p.specs ) do
        if type( sp ) == "table" and sp.package == from then sp.package = to end
    end
end

--- `newPack` (a copy of priority `from`'s table) saved as custom priority `to`: a new id, a copy of `from`'s values.
function ns.CopyPack( from, to, newPack )
    local p = Hekili.Engine.settings
    newPack.builtIn, newPack.id = false, nil
    p.packs[ to ] = newPack
    Hekili.Engine.MovePackSettings( rawget( p.specs, newPack.spec ), ns.PackID( from ), ns.PackID( to ), true )
end

--- Priority `name` deleted: its setting values go with it.
function ns.DeletePack( name )
    local p = Hekili.Engine.settings
    local pk = rawget( p.packs, name )
    local id = ns.PackID( name )
    p.packs[ name ] = nil
    if type( pk ) == "table" then Hekili.Engine.MovePackSettings( rawget( p.specs, pk.spec ), id, nil ) end
end

--- The settings store's migration steps (Engine.MigrateStore) for each of the class's specs. Step 1 waits until the
--- spec's built-in priorities are in the profile (its default decoded and bound to it: a value moves into every
--- priority of the spec, built-in or custom); `early` (RestoreDefaults before the decode) runs only the later steps of
--- a spec past step 1. Login and profile changes (RestoreDefaults), and after a legacy tree merge.
function ns.MigrateSpecSettings( early )
    local p = Hekili.Engine.settings
    if not p.specs or not p.packs then return end
    for id in pairs( class.specs ) do
        local sp = id > 0 and rawget( p.specs, id )
        local def = id > 0 and ns.DefaultPackage( id )
        local defPack = def and rawget( p.packs, def )
        -- the lowest marker: the live values' or a saved preset's (L2328: each copy runs the steps from its own)
        local done = type( sp ) == "table" and Hekili.Engine.StoreMarker( sp ) or 0
        -- the default decoded for this spec: one still bound to a legacy pseudo-spec id is not yet one of its priorities
        if type( sp ) == "table" and done < #Hekili.Engine.STORE_STEPS and ( early and done >= 1
            or not early and ( not def or type( defPack ) == "table" and defPack.spec == id ) ) then
            Hekili.Engine.MigrateStore( sp, ns.StoreContext( id ) )
        end
    end
end

--- The store steps' context for spec `id` (Engine.MigrateStore): its registrations, its priorities' names (sorted)
--- and the name -> id map.
function ns.StoreContext( id )
    local p, names = Hekili.Engine.settings, {}
    for name, pack in pairs( p.packs or {} ) do
        if type( pack ) == "table" and pack.spec == id then insert( names, name ) end
    end
    table.sort( names )
    local spec = class.specs[ id ]
    return { entries = spec and spec.settings or {}, names = names, idOf = ns.PackID }
end


function Hekili:RestoreDefaults()
    local p = Hekili.Engine.settings
    local reverted = {}
    local changed = {}
    local retired = {}
    local moved = {} -- retired pack -> the default a spec that had chosen it now runs
    local decoded = {} -- specID -> a built-in decoded for it this call
    local handOver = {} -- retired pack -> { its spec, its id }: the spec's priorities take the values set on it

    -- every built-in has an id (RegisterPackIDs): the store keys a priority's values by it
    for k, v in next, class.packs do
        if not v.id then error( "RestoreDefaults: the built-in priority " .. k .. " has no id (RegisterPackIDs)" ) end
    end
    -- a spec saved by an older store moves onto the ids first (its retired priorities' values among them)
    ns.MigrateSpecSettings( true )

    -- A retired built-in pack (kit:RetirePacks) leaves the profile; a spec that chose it falls back to its default.
    for k, v in pairs( p.packs ) do
        if class.retiredPacks[ k ] and v.builtIn then
            handOver[ k ] = { v.spec, ns.PackID( k ) }
            p.packs[ k ] = nil
            for id, sp in pairs( p.specs ) do
                -- AceDB copies a scalar default in (no __index), so nil would stay nil until the next login.
                if type( sp ) == "table" and rawget( sp, "package" ) == k then
                    sp.package, sp.packManual, sp.packAuto = ns.DefaultPackage( id ), nil, nil
                    moved[ k ] = sp.package or moved[ k ]
                end
            end
            insert( retired, k )
        end
    end

    for k, v in pairs( class.packs ) do
        local existing = rawget( p.packs, k )

        -- A built-in bound to a spec this session lacks (a pseudo-spec id from before specs per tree) decodes again.
        if not existing or not existing.version or existing.version ~= v.version
            or ( existing.builtIn and not class.specs[ existing.spec ] ) then
            local data = self.DeserializeActionPack( v.import )

            if data and type( data ) == "table" then
                p.packs[ k ] = data.payload
                data.payload.version = v.version
                data.payload.date = v.version
                data.payload.builtIn = true
                data.payload.id = v.id

                if not existing or not existing.version or existing.version <= v.version then
                    insert( changed, k )
                else
                    insert( reverted, k )
                end

                -- The least name, so a spec whose NewClass names no package gets the same one in any load order.
                local specID = data.payload.spec
                if specID and ( not decoded[ specID ] or k < decoded[ specID ] ) then decoded[ specID ] = k end
            end
        end
    end

    -- The values the player set on a retired priority go to its successor (the spec's default, when it is one of the
    -- spec's priorities), else to each of the spec's priorities left (decoded above), where that one has none of its own.
    for k, h in pairs( handOver ) do
        local id = h[ 1 ]
        local sp = id and rawget( p.specs, id )
        if type( sp ) == "table" and h[ 2 ] then -- the live values or a saved preset's (Engine.MergePackSettings)
            local to, ids = ns.DefaultPackage( id ), {}
            local toPack = to and rawget( p.packs, to )
            if to ~= k and type( toPack ) == "table" and toPack.spec == id then
                ids[ 1 ] = ns.PackID( to )
            else
                for name, pk in pairs( p.packs ) do
                    if type( pk ) == "table" and pk.spec == id then insert( ids, ns.PackID( name ) ) end
                end
            end
            Hekili.Engine.MergePackSettings( sp, h[ 2 ], ids )
        end
    end

    -- After every built-in has decoded (packs decode in pairs() order): a spec whose choice is missing or bound to
    -- another spec gets its default, the package its NewClass entry names; a valid saved choice wins.
    for specID, k in pairs( decoded ) do
        local spec = rawget( p.specs, specID )
        if spec then
            local currPack = spec.package and p.packs[ spec.package ]
            if not currPack or currPack.spec ~= specID then
                local def = ns.DefaultPackage( specID )
                local defPack = def and rawget( p.packs, def )
                spec.package = defPack and defPack.spec == specID and def or k
                spec.packManual, spec.packAuto = nil, nil
            end
        end
    end

    -- the selectors' pack (Selectors.lua): at login the settle ran before the built-ins above existed
    ns.SelectPackForPick()
    -- the saved setting values of the class's specs into the settings store's shape (once a spec), now that the
    -- built-in priorities exist; then the effective values follow the priorities chosen above
    ns.MigrateSpecSettings()
    local presetLines = ns.RenameShadowedPresets()
    if #presetLines > 0 then
        C_Timer.After( 5, function()
            for i = 1, #presetLines do Hekili:Print( presetLines[ i ] ) end
        end )
    end
    self:SettingsChanged()

    if #changed > 0 or #reverted > 0 or #retired > 0 then
        self:LoadScripts()
    end

    -- A retired list is gone: tell a profile that had chosen it where its spec went (a profile that never did, nothing).
    if next( moved ) then
        table.sort( retired )
        local label = Hekili.Engine.Registry.PackLabel
        local msgs = {}
        for i = 1, #retired do
            local to = moved[ retired[i] ]
            if to then
                insert( msgs, string.format( L["The %s priority was retired; a spec that used it now runs %s."], "|cFFFFD100" .. label( retired[i] ) .. "|r", "|cFFFFD100" .. label( to ) .. "|r" ) )
            end
        end
        C_Timer.After( 5, function()
            Hekili:ReviewPacks() -- the active-list cache drops the retired pack's lists
            for i = 1, #msgs do
                if Hekili.Engine.settings.notifications.enabled then Hekili:Notify( msgs[i], 6 ) end
                Hekili:Print( msgs[i] )
            end
        end )
    elseif #retired > 0 then
        C_Timer.After( 5, function() Hekili:ReviewPacks() end )
    end

    if #changed > 0 then
        local msg
        local label = Hekili.Engine.Registry.PackLabel
        table.sort( changed ) -- pairs() order differs per client/VM (L1939)
        for i = 1, #changed do changed[ i ] = label( changed[ i ] ) end

        if #changed == 1 then
            msg = string.format( L["The |cFFFFD100%s|r priority was updated."], changed[1] )
        elseif #changed == 2 then
            msg = string.format( L["The |cFFFFD100%s|r and |cFFFFD100%s|r priorities were updated."], changed[1], changed[2] )
        else
            msg = "|cFFFFD100" .. changed[1] .. "|r"

            for i = 2, #changed - 1 do
                msg = msg .. ", |cFFFFD100" .. changed[i] .. "|r"
            end

            msg = string.format( L["The %s, and |cFFFFD100%s|r priorities were updated."], msg, changed[ #changed ] )
        end

        if msg then
            C_Timer.After( 5, function()
                Hekili:ReviewPacks()
                if Hekili.Engine.settings.notifications.enabled then Hekili:Notify( msg, 6 ) end
                Hekili:Print( msg )
            end )
        end
    end

    if #reverted > 0 then
        local msg
        local label = Hekili.Engine.Registry.PackLabel
        table.sort( reverted )
        for i = 1, #reverted do reverted[ i ] = label( reverted[ i ] ) end

        if #reverted == 1 then
            msg = string.format( L["The |cFFFFD100%s|r priority was reverted."], reverted[1] )
        elseif #reverted == 2 then
            msg = string.format( L["The |cFFFFD100%s|r and |cFFFFD100%s|r priorities were reverted."], reverted[1], reverted[2] )
        else
            msg = "|cFFFFD100" .. reverted[1] .. "|r"

            for i = 2, #reverted - 1 do
                msg = msg .. ", |cFFFFD100" .. reverted[i] .. "|r"
            end

            msg = string.format( L["The %s, and |cFFFFD100%s|r priorities were reverted."], msg, reverted[ #reverted ] )
        end

        if msg then
            C_Timer.After( 6, function()
                Hekili:ReviewPacks()
                if Hekili.Engine.settings.notifications.enabled then Hekili:Notify( msg, 6 ) end
                Hekili:Print( msg )
            end )
        end
    end
end


function Hekili:RestoreDefault( name )
    local p = Hekili.Engine.settings

    local default = class.packs[ name ]

    if default then
        local data = self.DeserializeActionPack( default.import )

        if data and type( data ) == "table" then
            p.packs[ name ] = data.payload
            data.payload.version = default.version
            data.payload.date = default.version
            data.payload.builtIn = true
            data.payload.id = default.id

            Hekili:ReviewPacks()
        end
    end
end


ns.restoreDefaults = function( category )
end


ns.isDefault = function( name, category )
    if not name or not category then
        return false
    end

    for i, default in ipairs( class.defaults ) do
        if default.type == category and default.name == name then
            return true, i
        end
    end

    return false
end


-- Presets (1.2.0, L2328, presets-owner-page.md) ----------------------------------------------------------------------
-- A spec's named sets of its setting values (Engine/Settings.lua holds the store's side). Built-in ones come from the
-- code: the core's Default (everything unset), then the pack's (spec:RegisterPreset); the player's are saved in
-- profile.specs[id].presets. Names are unique without regard to case, across both. Options and chat only.

ns.PRESET_DEFAULT = "Default"
local DEFAULT_PRESET = { name = ns.PRESET_DEFAULT }

--- Spec `id`'s built-in presets in order: Default, then its pack's. Each { name, settings, packSettings }.
function ns.BuiltinPresets( id )
    local out = { DEFAULT_PRESET }
    local s = class.specs[ id ]
    for _, p in ipairs( s and rawget( s, "presets" ) or {} ) do out[ #out + 1 ] = p end
    return out
end

--- Built-in preset `name`'s label in the player's language: the core's Default, a pack's from its string table.
function ns.PresetLabel( name )
    if name == ns.PRESET_DEFAULT then return L["Default"] end
    local PL = ns.PackAddon and LibStub( "AceLocale-3.0" ):GetLocale( ns.PackAddon, true )
    return Hekili.Engine.Registry.ResolveLabel( PL and rawget( PL, name ), name ) -- spell tokens as a priority's (M4)
end

--- Spec `id`'s built-in preset `name`'s one-line description (already in the player's language), or nil.
function ns.PresetDesc( id, name )
    local p, builtIn = ns.FindPreset( id, name )
    return builtIn and p.desc and Hekili.Engine.Registry.ResolveLabel( p.desc, nil ) or nil -- tokens resolved; nil until the client has the names
end

-- a preset name as typed or imported: no control characters or `|` (an escape sequence: colours, textures, the kit's
-- divider), no surrounding spaces
local function trim( s )
    return type( s ) == "string" and s:gsub( "[%c|]", "" ):match( "^%s*(.-)%s*$" ) or ""
end

--- Spec `id`'s preset of `name` (exact): the preset and whether it is built in; nil when there is none.
function ns.FindPreset( id, name )
    for _, p in ipairs( ns.BuiltinPresets( id ) ) do
        if p.name == name then return p, true end
    end
    local sp = rawget( Hekili.Engine.settings.specs, id )
    local pr = type( sp ) == "table" and rawget( sp, "presets" )
    local p = name and type( pr ) == "table" and type( pr.list ) == "table" and pr.list[ name ]
    if type( p ) == "table" then return p, false end
end

--- The preset name `text` means on spec `id`, without regard to case or surrounding spaces: a built-in by its English
--- name or its label, else one of the player's. Nil when none.
function ns.MatchPreset( id, text )
    local want = trim( text ):lower()
    if want == "" then return end
    for _, p in ipairs( ns.BuiltinPresets( id ) ) do
        if p.name:lower() == want or ns.PresetLabel( p.name ):lower() == want then return p.name end
    end
    for _, name in ipairs( ns.PresetNames( id ) ) do
        if name:lower() == want then return name end
    end
end

--- The player's preset names of spec `id`, sorted.
function ns.PresetNames( id )
    local out = {}
    local sp = rawget( Hekili.Engine.settings.specs, id )
    local pr = type( sp ) == "table" and rawget( sp, "presets" )
    for name, p in pairs( type( pr ) == "table" and type( pr.list ) == "table" and pr.list or {} ) do
        if type( name ) == "string" and type( p ) == "table" then out[ #out + 1 ] = name end
    end
    table.sort( out )
    return out
end

--- Why `name` (trimmed) cannot name a new preset of spec `id` (nil: it can): empty, or taken by a built-in (its
--- English name or label) or another preset (`except`: the one being renamed).
function ns.PresetNameError( id, name, except )
    name = trim( name )
    if name == "" then return L["Enter a name."] end
    local taken = ns.MatchPreset( id, name )
    if taken and taken ~= except then return L["That name is already taken."] end
end

--- Spec `id`'s selected preset: the one its values came from, Default when none or when that one is gone.
function ns.SelectedPreset( id )
    local sp = rawget( Hekili.Engine.settings.specs, id )
    local pr = type( sp ) == "table" and rawget( sp, "presets" )
    local name = type( pr ) == "table" and pr.selected
    if name and ns.FindPreset( id, name ) then return name end
    return ns.PRESET_DEFAULT
end

--- Whether spec `id`'s values differ from its selected preset (unsaved changes); a value equal to its current default
--- counts as unset (L2328 decision 9).
function ns.PresetChanged( id )
    local sp = rawget( Hekili.Engine.settings.specs, id )
    if type( sp ) ~= "table" then return false end
    local spec = class.specs[ id ]
    local ctx = { entries = spec and spec.settings, pack = sp.package and ns.PackID( sp.package ), potion = spec and spec.options.potion }
    return Hekili.Engine.PresetDiffers( sp, ( ns.FindPreset( id, ns.SelectedPreset( id ) ) ), ctx )
end

--- Applies spec `id`'s preset `name` (its values and potion replace the spec's; the priority and Disable stay) and
--- refreshes. True when applied; false when there is no such preset or its values cannot be upgraded yet.
function ns.ApplySpecPreset( id, name )
    local sp = rawget( Hekili.Engine.settings.specs, id )
    local preset = type( sp ) == "table" and ns.FindPreset( id, name )
    if not preset or not Hekili.Engine.ApplyPreset( sp, name, preset, ns.StoreContext( id ) ) then return false end
    Hekili:SettingsChanged()
    return true
end

--- Saves spec `id`'s values as its preset `name` (trimmed, a new name; nil: over the selected one, which must be the
--- player's) and selects it. Returns the name saved, or nil and why not.
function ns.SaveSpecPreset( id, name )
    local sp = rawget( Hekili.Engine.settings.specs, id )
    if type( sp ) ~= "table" then return nil, L["No specialization."] end
    if name == nil then
        name = ns.SelectedPreset( id )
        local _, builtIn = ns.FindPreset( id, name )
        if builtIn then return nil, L["Enter a name."] end
    else
        name = trim( name )
        local err = ns.PresetNameError( id, name )
        if err then return nil, err end
    end
    Hekili.Engine.SavePreset( sp, name )
    return name
end

--- Spec `id`'s preset `from` renamed `to` (trimmed). Returns the new name, or nil and why not.
function ns.RenameSpecPreset( id, from, to )
    local sp = rawget( Hekili.Engine.settings.specs, id )
    to = trim( to )
    local err = ns.PresetNameError( id, to, from )
    if err then return nil, err end
    if type( sp ) ~= "table" or not Hekili.Engine.RenamePreset( sp, from, to ) then return nil, L["No such preset."] end
    return to
end

--- Spec `id`'s preset `name` deleted (a built-in cannot be). True when it was.
function ns.DeleteSpecPreset( id, name )
    local sp = rawget( Hekili.Engine.settings.specs, id )
    return type( sp ) == "table" and Hekili.Engine.DeletePreset( sp, name ) or false
end

-- `base`, or `base (n)` with the first n from 2 whose name is free on spec `id`
local function freeName( id, base )
    local out, n = base, 1
    while ns.PresetNameError( id, out ) do
        n = n + 1
        out = format( "%s (%d)", base, n )
    end
    return out
end

-- (review M2) the values of `t` (a layer of an imported copy) whose key no registration of `spec` names, or whose type
-- differs from the registration's default (`pack`: the priority id its defaults use), removed; returns how many
local function dropForeign( t, spec, pack )
    local n = 0
    for k, v in pairs( t or {} ) do
        local e = ns.SettingEntry( nil, k, spec )
        local d = e and Hekili.Engine.SettingDefault( e, pack )
        if not e or d ~= nil and type( v ) ~= type( d ) then
            t[ k ] = nil
            n = n + 1
        end
    end
    return n
end

--- An imported preset `payload` ({ settings, packSettings, potion, store }, checked: Engine.ValidPreset) saved on spec
--- `id` under `name`, or that name with a number while it is taken; the store steps above its marker run on it first,
--- then a value of an unknown setting or of the wrong type is dropped. Not applied, not selected. Returns the name
--- saved, nil and how many values were dropped; or nil and why not.
function ns.ImportSpecPreset( id, name, payload )
    local sp = rawget( Hekili.Engine.settings.specs, id )
    if type( payload ) == "table" and type( payload.store ) == "number" and payload.store > #Hekili.Engine.STORE_STEPS then
        return nil, L["This preset was made by a newer Hekili; update Hekili to import it."]
    end
    if type( sp ) ~= "table" or not Hekili.Engine.ValidPreset( payload ) then return nil, L["This is not a preset."] end
    local copy = { settings = payload.settings, packSettings = payload.packSettings, potion = payload.potion, store = payload.store }
    local view = { presets = { list = { copy = copy } } }
    Hekili.Engine.MigrateStore( view, ns.StoreContext( id ) )
    if copy.store < #Hekili.Engine.STORE_STEPS then return nil, L["This preset cannot be upgraded yet."] end
    local spec = class.specs[ id ]
    local dropped = dropForeign( copy.settings, spec, sp.package and ns.PackID( sp.package ) )
    for pid, t in pairs( copy.packSettings or {} ) do dropped = dropped + dropForeign( t, spec, pid ) end
    local base = trim( name )
    local out = freeName( id, base == "" and L["Imported"] or base )
    local pr = sp.presets or {}
    sp.presets = pr
    pr.list = type( pr.list ) == "table" and pr.list or {}
    pr.list[ out ] = copy
    return out, nil, dropped
end

--- (L2328 decision 8) Each of the class's specs: a saved preset a built-in now names (its English name or label, any
--- case) is renamed once to the next free "<name> (n)"; its values stay, the selection follows. Returns one chat line
--- per rename.
function ns.RenameShadowedPresets()
    local out = {}
    for id in pairs( class.specs ) do
        local sp = id > 0 and rawget( Hekili.Engine.settings.specs, id )
        if type( sp ) == "table" then
            for _, name in ipairs( ns.PresetNames( id ) ) do -- a sorted copy: renamed outside the list's walk
                local match = ns.MatchPreset( id, name )
                local _, builtIn = ns.FindPreset( id, match )
                if builtIn then
                    local to = freeName( id, name )
                    Hekili.Engine.RenamePreset( sp, name, to )
                    insert( out, format( L["A built-in preset is now named %s; your preset of that name is now %s."],
                        "|cFFFFD100" .. ns.PresetLabel( match ) .. "|r", "|cFFFFD100" .. to .. "|r" ) )
                end
            end
        end
    end
    return out
end
