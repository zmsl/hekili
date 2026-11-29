-- Engine/Schema/Spec/Packs.lua
-- The built-in packs into the profile: a spec's DefaultPackage, RestoreDefaults (decode, retire, notify) and
-- RestoreDefault. Loads after Spec/All.lua: nothing here runs at load.

local addon, ns = ...
local L = ns.L
local Hekili = _G[ addon ]
local class = Hekili.Class
local insert = table.insert

--- A spec's default priority: the package its NewClass entry names (nil for none); load order never changes it.
function ns.DefaultPackage( specID )
    local s = class.specs[ specID ]
    return s and s.options.package
end


--- The settings store's one-time migration (Engine.MigrateSettings) of each of the class's specs whose built-in
--- priorities are in the profile (its default one decoded and bound to it: a value moves into every priority of the spec,
--- built-in or custom). Login and profile changes (RestoreDefaults, after the decode), and after a legacy tree merge.
function ns.MigrateSpecSettings()
    local p = Hekili.Engine.settings
    if not p.specs or not p.packs then return end
    local names = {}
    for id, spec in pairs( class.specs ) do
        local sp = id > 0 and rawget( p.specs, id )
        local def = id > 0 and ns.DefaultPackage( id )
        local defPack = def and rawget( p.packs, def )
        -- the default decoded for this spec: one still bound to a legacy pseudo-spec id is not yet one of its priorities
        if type( sp ) == "table" and ( rawget( sp, "settingsStore" ) or 0 ) < 2 and ( not def or type( defPack ) == "table" and defPack.spec == id ) then
            for i = #names, 1, -1 do names[ i ] = nil end
            for name, pack in pairs( p.packs ) do
                if type( pack ) == "table" and pack.spec == id then insert( names, name ) end
            end
            table.sort( names )
            Hekili.Engine.MigrateSettings( sp, spec.settings, names, def )
        end
    end
end


function Hekili:RestoreDefaults()
    local p = Hekili.Engine.settings
    local reverted = {}
    local changed = {}
    local retired = {}
    local moved = {} -- retired pack -> the default a spec that had chosen it now runs
    local decoded = {} -- specID -> a built-in decoded for it this call
    local handOver = {} -- retired pack -> its spec, whose priorities take the values the player set on it

    -- A retired built-in pack (kit:RetirePacks) leaves the profile; a spec that chose it falls back to its default.
    for k, v in pairs( p.packs ) do
        if class.retiredPacks[ k ] and v.builtIn then
            p.packs[ k ] = nil
            handOver[ k ] = v.spec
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
    for k, id in pairs( handOver ) do
        local sp = id and rawget( p.specs, id )
        if type( sp ) == "table" and rawget( sp, "packSettings" ) then
            local to, names = ns.DefaultPackage( id ), {}
            local toPack = to and rawget( p.packs, to )
            if to ~= k and type( toPack ) == "table" and toPack.spec == id then
                names[ 1 ] = to
            else
                for name, pk in pairs( p.packs ) do
                    if type( pk ) == "table" and pk.spec == id then insert( names, name ) end
                end
            end
            Hekili.Engine.MergePackSettings( sp, k, names )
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
