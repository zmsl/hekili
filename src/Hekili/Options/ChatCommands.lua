-- Options/ChatCommands.lua
-- Handles /hekili CLI commands.

local addon, ns = ...
local Facade = ns.Facade
local L = ns.L
local InCombatLockdown = Facade.InCombatLockdown
local Hekili = _G[ addon ]

local Registry = Hekili.Engine.Registry
local scripts = Hekili.Scripts
local Status = Hekili.Engine.Output.status

local format, lower, match = string.format, string.lower, string.match
local insert, remove, sort, wipe = table.insert, table.remove, table.sort, table.wipe

local tableCopy =  ns.tableCopy

local ACD = LibStub( "AceConfigDialog-3.0" )

function Hekili:countPriorities()
    local priorities = {}
    local spec = Status.specID

    for priority, data in pairs( Hekili.DB.profile.packs ) do
        if data.spec == spec then
            table.insert( priorities, priority )
        end
    end

    table.sort( priorities )
    return priorities
end

-- Alias maps for argument substitutions
local arg1Aliases = {
    prio        = "priority",
    snap        = "snapshot"
}
local arg2Aliases = {
    cd          = "cooldowns",
    cds         = "cooldowns",
    pot         = "potions",
    display     = "mode",
    target_swap = "cycle",
    swap        = "cycle",
    apl         = "pack",
    rotation    = "pack",
    lost        = "lostmyui",

}
local arg3Aliases = {
    auto        = "automatic",
    pi          = "infusion",
}

-- Command handlers mapping, each called as handler( self, args, input )
local commandHandlers = {
    set      = function ( self, args, input ) self:HandleSetCommand( args, input ) end,
    profile  = function ( self, args ) self:HandleProfileCommand( args ) end,
    priority = function ( self, args ) self:HandlePriorityCommand( args ) end,
    spec     = function ( self, args ) self:HandleSpecCommand( args ) end,
    enable   = function ( self, args ) self:HandleEnableDisableCommand( args ) end,
    disable  = function ( self, args ) self:HandleEnableDisableCommand( args ) end,
    move     = function ( self, args ) self:HandleMoveCommand( args ) end,
    unlock   = function ( self, args ) self:HandleMoveCommand( args ) end,
    lock     = function ( self, args ) self:HandleMoveCommand( args ) end,
    stress   = function ( self ) self:RunStressTest() end,
    dotinfo  = function ( self, args ) self:DumpDotInfo( args[2] ) end,
    recover  = function ( self ) self:HandleRecoverCommand() end,
    fix      = function ( self, args ) self:HandleFixCommand( args ) end,
    snapshot = function ( self ) self:MakeSnapshot() end,
    skeleton = function ( self, args, input ) self:HandleSkeletonCommand( input ) end,
    uikit    = function () ns.UIKit.OpenGallery() end -- the UI kit's developer gallery (unlisted)
}

-- Readable by tools (the wiki's Slash-Commands table, tools/wiki/collect/commands.lua).
ns.ChatCommands = { handlers = commandHandlers, aliases = { arg1Aliases, arg2Aliases, arg3Aliases } }

function Hekili:CmdLine( input )
    -- Trim the input once and handle empty or 'skeleton' input
    input = input and input:trim() or ""

    -- open menu for `/hek` or `/hekili` without additional args
    if input == "" then
        ns.StartConfiguration()
        return
    end

    -- Parse arguments into a table
    local args = {}
    for arg in string.gmatch( input, "%S+" ) do
        table.insert( args, arg )
    end

    -- Apply aliases to arguments
    if args[1] and arg1Aliases[ args[1]:lower() ] then args[1] = arg1Aliases[ args[1]:lower() ] end
    if args[2] and arg2Aliases[ args[2]:lower() ] then args[2] = arg2Aliases[ args[2]:lower() ] end
    if args[3] and arg3Aliases[ args[3]:lower() ] then args[3] = arg3Aliases[ args[3]:lower() ] end

    local command = args[1]

    -- Execute the corresponding command handler or show error message
    if commandHandlers[ command ] then
        commandHandlers[ command ]( self, args, input )
        self:UpdateDisplayVisibility()
        return true
    elseif command == "help" then
        self:DisplayChatCommandList( "all" )
    else
        self:Print( L["Invalid command. Type '/hekili help' to see the available commands."] )
        return true
    end
end

function Hekili:HandleSetCommand( args, input )
    local profile = self.DB.profile
    local mainToggle = args[2] and args[2]:lower()  -- Convert to lowercase
    if mainToggle == "essences" then mainToggle = "minor_cooldowns" end -- the old key, for macros
    local subToggleOrState = args[3] and args[3]:lower()
    local explicitState = args[4]

    -- No Main Toggle Provided
    if not mainToggle then
        self:DisplayChatCommandList( "all" )
        return true
    end

    -- Special Case for cycle
    if mainToggle == "cycle" then
        -- Check for whole number minimum time to die (from 0 to 20 seconds)
        local cycleValue = tonumber( subToggleOrState )
        if cycleValue and cycleValue >= 0 and cycleValue <= 20 and floor( cycleValue ) == cycleValue then
            profile.specs[ Status.specID ].cycle_min = cycleValue
            self:Print( format( L["Target Swap minimum time to die set to %d |4second:seconds;."], cycleValue ) )
        elseif subToggleOrState == nil then
            -- Toggle cycle if no state is provided
            profile.specs[ Status.specID ].cycle = not profile.specs[ Status.specID ].cycle
            local toggleStateText = profile.specs[ Status.specID ].cycle and L["|cFF00FF00ON|r"] or L["|cFFFF0000OFF|r"]
            self:Print( format( L["Target Swap toggle set to %s."], toggleStateText ) )
        elseif subToggleOrState == "on" or subToggleOrState == "off" then
            -- Explicitly set cycle to on or off
            local toggleState = ( subToggleOrState == "on" )
            profile.specs[ Status.specID ].cycle = toggleState
            local toggleStateText = toggleState and L["|cFF00FF00ON|r"] or L["|cFFFF0000OFF|r"]
            self:Print( format( L["Target Swap toggle set to %s."], toggleStateText ) )
        else
            -- Invalid parameter handling
            self:Print( L["Invalid input for 'cycle'. Use 'on', 'off', leave blank to toggle, or provide a whole number from 0 to 20 to set the minimum time to die."] )
        end
        self:ForceUpdate( "CLI_TOGGLE" )
        return true
    end

    -- Handle display mode setting
    if mainToggle == "mode" then
        Hekili:FireToggle( "mode", subToggleOrState ) -- a rejected mode changes nothing and fires no HEKILI_TOGGLE
        return true
    end

    -- (1.2.0 presets, L2328) `set preset <name>`: the rest of the line, as typed (no alias, any spacing)
    if mainToggle == "preset" then
        self:HandlePresetCommand( ( input or "" ):match( "^%S+%s+%S+%s*(.-)%s*$" ) )
        return true
    end

    -- Handle specialization settings
    if mainToggle == "spec" then
        if self:HandleSpecSetting( subToggleOrState, explicitState) then
            return true
        else
            self:Print( L["Invalid spec setting specified."] )
            return true
        end
    end

    -- Main Toggle and Sub-Toggle Handling
    -- Explicit State Check for Main Toggle
    local toggleCategory = profile.toggles[ mainToggle ]
    if toggleCategory then
        if subToggleOrState == "value" then subToggleOrState, explicitState = explicitState, nil end -- `set X value on` is `set X on`

        if subToggleOrState == "on" or subToggleOrState == "off" then
            local on = subToggleOrState == "on"
            if mainToggle == "snapshot" then -- an action with no on or off; only a bare `set snapshot` takes one
                self:Print( L["Invalid explicit state; use 'on' or 'off'."] )
            elseif mainToggle ~= "pause" then
                self:FireToggle( mainToggle, subToggleOrState ) -- prints, sends HEKILI_TOGGLE, updates
            elseif on ~= ( self.Pause and true or false ) then
                self:TogglePause()
            else -- already so: nothing to pause or resume, sent like any toggle set to the value it has
                self:Print( on and L["PAUSED."] or L["UNPAUSED."] )
                if WeakAuras and WeakAuras.ScanEvents then WeakAuras.ScanEvents( "HEKILI_TOGGLE", "pause", on ) end
            end
            return true
        end

        -- Sub-Toggle Handling with Validation
        if subToggleOrState then
            -- Convert keys of toggleCategory to lowercase to handle case-insensitivity
            local lowerToggleCategory = {}
            for k, v in pairs( toggleCategory) do
                lowerToggleCategory[ k:lower() ] = v
            end

            -- Check if sub-toggle exists in main toggle
            if lowerToggleCategory[ subToggleOrState ] ~= nil then
                if explicitState == "on" or explicitState == "off" then
                    lowerToggleCategory[ subToggleOrState ] = ( explicitState == "on" )
                elseif explicitState == nil then
                    lowerToggleCategory[ subToggleOrState ] = not lowerToggleCategory[ subToggleOrState ]
                else
                    self:Print( L["Invalid explicit state; use 'on' or 'off'."] )
                    return true
                end

                toggleCategory[ subToggleOrState ] = lowerToggleCategory[ subToggleOrState ]  -- Update the original case-sensitive table
                local stateText = lowerToggleCategory[ subToggleOrState ] and L["|cFF00FF00ON|r"] or L["|cFFFF0000OFF|r"]
                self:Print( format( L["|cFFFFD100%s_%s|r is now %s."], mainToggle, subToggleOrState, stateText ) )
                self:ForceUpdate("CLI_TOGGLE" )
                return true
            else
                self:Print(L["Invalid sub-toggle specified."] )
                return true
            end
        end

        -- Default Toggle Behavior for Main Toggle (Toggle)
        self:FireToggle( mainToggle, explicitState )
        local mainToggleState = profile.toggles[ mainToggle ].value and L["|cFF00FF00ON|r"] or L["|cFFFF0000OFF|r"]
        self:Print( format( L["|cFFFFD100%s|r is now %s."], mainToggle, mainToggleState ) )
        self:ForceUpdate( "CLI_TOGGLE" )
        return true
    end
    -- Invalid Toggle or Setting
    self:Print( L["Invalid toggle or setting specified."] )
    return true
end

function Hekili:HandleFixCommand( args )

    local DB = Hekili.DB
    local profile = DB.profile
    local defaults = DB.defaults
    profile.enabled = true
    Hekili.Engine.Configure( profile )

    local fixType = args[2] and args[2]:lower()  -- Convert to lowercase

    if fixType == "pack" then
        local packName = Status.packName
        local pack = profile.packs[ packName ]

        if not pack or not pack.builtIn then
            return false
        end

        profile.packs[ packName ] = nil
        Hekili:RestoreDefault( packName )
        Hekili:EmbedPackOptions()
        Hekili:LoadScripts()
        Hekili:ReviewPacks() -- the restored lists active now
        Hekili:SelectPack( packName )
        if profile.notifications.enabled then
            Hekili:Notify( L["Your pack has been reset to default"], 6 )
        end

        return true
    end

    if fixType == "lostmyui" then
        local displays = profile.displays
        local displayDefaults = defaults.profile.displays

        for name, display in pairs( displays ) do
            if type( display ) == "table" then
                -- Pull defaults if they exist
                local def = displayDefaults[ name ]

                display.enabled = true
                display.frameStrata = "DIALOG"

                -- Reset anchor and position (use defaults if available)
                display.relativeTo = def and def.relativeTo or "SCREEN"
                display.anchorPoint = def and def.anchorPoint or "BOTTOM"
                display.displayPoint = def and def.displayPoint or "TOP"
                display.x = def and def.x or 0
                display.y = def and def.y or -200

                -- Ensure visibility is sane
                display.visibility = display.visibility or {}
                display.visibility.pve = display.visibility.pve or {}
                display.visibility.pvp = display.visibility.pvp or {}
                display.visibility.pve.alpha = 1
                display.visibility.pvp.alpha = 1
            end
        end

        -- Reset display mode to automatic.
        self:FireToggle( "mode", "automatic" )

        self:Print( L["Your UI displays have been restored to default positions and visibility."] )
        self:BuildUI()
        self:UpdateDisplayVisibility()
        self:ForceUpdate( "CLI_TOGGLE" )
        return true
    end

    if fixType == "toggles" then
        for name, toggle in pairs( profile.toggles ) do
            if type( toggle ) == "table" and toggle.value ~= nil then
                if name == "mode" or not defaults.profile.toggles[ name ] then
                    -- Skip mode toggle and keys a removed toggle left in an older profile.
                else
                    self:FireToggle( name, "on" )
                end
            end
        end

        self:Print( L["All standard toggles have been fixed (enabled), except 'mode' (unchanged)."] )
        return true
    end

    if fixType == "interrupts" then
        local interrupts = profile.toggles.interrupts
        self:FireToggle( "interrupts", "on" )

        if type( interrupts ) == "table" then
            interrupts.separate = true
        end

        interrupts.castRemainingThreshold = defaults.profile.castRemainingThreshold
        self:ProvidersChanged() -- the cast band's edge follows (L2110)

        self:Print( L["Interrupt display has been restored, set to separate mode, and interrupt tuning values reset."] )
        self:BuildUI()
        self:UpdateDisplayVisibility()
        self:ForceUpdate( "CLI_TOGGLE" )
        return true
    end

end

-- The settings store's value of `setting` (a RegisterSetting entry) for the current spec under its selected priority.
local function specValueOf( setting )
    local sp = rawget( Hekili.Engine.settings.specs, Status.specID )
    return Hekili.Engine.SettingValue( sp, setting, ns.PackID( sp and sp.package ) )
end

function Hekili:HandleSpecSetting( specSetting, specValue )
    local settings = Registry.Settings( Status.specID ) or {}
    if type( specSetting ) ~= "string" then return false end -- `/hek set spec` with no name

    -- the setting: the key itself, else the one key it begins; several: list them, change nothing
    local setting, hits = nil, {}
    for _, s in ipairs( settings ) do
        if s.name == specSetting then setting = s break end
        if s.name:sub( 1, #specSetting ) == specSetting then hits[ #hits + 1 ] = s end
    end
    if not setting and #hits > 1 then
        local names = {}
        for i, s in ipairs( hits ) do names[ i ] = s.name end
        self:Print( format( L["%s matches several settings: %s."], specSetting, table.concat( names, ", " ) ) )
        return true -- answered: the caller adds no "invalid" line
    end
    setting = setting or hits[ 1 ]

    if setting then
        -- false (said why) when the value has nowhere to go: a per-priority setting while the spec runs no priority
        local function save( v )
            if ns.SetSpecSetting( Status.specID, setting.name, v ) then return true end
            self:Print( format( L["%s was not saved: your specialization has no priority selected."], setting.name ) )
            return false
        end
        if setting.info.type == "toggle" then
            -- If specValue is nil, treat it as a toggle command
            if specValue == nil or specValue == "toggle" then
                local newValue = not specValueOf( setting ) -- an unset setting toggles from its default
                if save( newValue ) then
                    local stateText = newValue and L["|cFF00FF00ON|r"] or L["|cFFFF0000OFF|r"]
                    self:Print( format( L["%s set to %s."], setting.name, stateText ) )
                end
            elseif specValue == "on" then
                if save( true ) then self:Print( format( L["%s set to |cFF00FF00ON|r."], setting.name ) ) end
            elseif specValue == "off" then
                if save( false ) then self:Print( format( L["%s set to |cFFFF0000OFF|r."], setting.name ) ) end
            else
                self:Print( L["Invalid input. Use 'on', 'off', or leave blank to toggle for toggle settings."] )
            end
            return true

        elseif setting.info.type == "range" then
            -- Ensure specValue is a number within the allowed range
            local newValue = tonumber( specValue )
            if newValue and newValue >= ( setting.info.min or -math.huge ) and newValue <= ( setting.info.max or math.huge ) then
                if save( newValue ) then self:Print( format( L["%s set to |cFF00B4FF%.2f|r."], setting.name, newValue ) ) end
            else
                self:Print( format( L["Invalid value for %s. Must be between %.2f and %.2f."], setting.name, setting.info.min or 0, setting.info.max or 100 ) )
            end
            return true

        elseif setting.info.type == "select" then
            -- a choice: one of its candidates (the keys of `values`)
            local values = setting.info.values
            if type( values ) == "function" then values = values() end
            if specValue and values and values[ specValue ] ~= nil then
                if save( specValue ) then self:Print( format( L["%s set to |cFF00B4FF%s|r."], setting.name, ( Hekili:ResolveTokens( tostring( values[ specValue ] ), "plain" ) ) ) ) end
            else
                self:Print( format( L["Invalid value for %s. Use one of: %s."], setting.name, table.concat( setting.info.sorting or {}, ", " ) ) )
            end
            return true
        end
    end

    self:Print( L["Invalid spec setting specified."] )
    return false
end

-- (1.2.0 presets, L2328) `/hekili set preset <name>`: applies the active specialization's preset `name` (any case; a
-- built-in by its English name too), even over unsaved changes (one line says they were discarded); an unknown name
-- lists the presets. For macros: it works in combat, with no reload (Hekili:SettingsChanged refreshes the values).
function Hekili:HandlePresetCommand( text )
    local id = Status.specID
    if not id or id <= 0 or not rawget( Hekili.Engine.settings.specs, id ) then
        self:Print( L["Your specialization has no presets."] )
        return
    end
    local name = ns.MatchPreset( id, text )
    if not name then
        local names = {}
        for _, p in ipairs( ns.BuiltinPresets( id ) ) do names[ #names + 1 ] = ns.PresetLabel( p.name ) end
        for _, n in ipairs( ns.PresetNames( id ) ) do names[ #names + 1 ] = n end
        self:Print( format( L["No preset named '%s'. Presets: %s."], text or "", table.concat( names, ", " ) ) )
        return
    end
    local _, builtIn = ns.FindPreset( id, name )
    local label = builtIn and ns.PresetLabel( name ) or name
    local discarded = ns.PresetChanged( id )
    if not ns.ApplySpecPreset( id, name ) then
        self:Print( format( L["Preset %s cannot be applied yet."], label ) )
        return
    end
    self:Print( format( discarded and L["Preset set to |cFFFFD100%s|r; unsaved changes discarded."] or L["Preset set to |cFFFFD100%s|r."], label ) )
    self:ForceUpdate( "CLI_TOGGLE" )
end

function Hekili:DisplayChatCommandList( list )
    local profile = self.DB.profile

    -- Generate and print the "all" overview message.
    if list == "all" then
        self:Print( L["Use |cFFFFD100/hekili set|r to adjust toggles, display modes, and specialization settings via chat commands or macros.\n\n"] )
    end

    -- Toggle Options Section
    local function getTogglesChunk()
        return L["Toggle Options:\n" ..
            " - |cFFFFD100cooldowns|r, |cFFFFD100potions|r, |cFFFFD100interrupts|r, |cFFFFD100movement|r, etc.\n" ..
            " - Example commands:\n" ..
            "   - Enable Cooldowns: |cFFFFD100/hek set cooldowns on|r\n" ..
            "   - Disable Interrupts: |cFFFFD100/hek set interrupts off|r\n" ..
            "   - Toggle Defensives: |cFFFFD100/hek set defensives|r\n\n"]
    end

    -- Display Mode Control Section
    local function getModesChunk()
        return format( L["Display Mode Control (currently |cFFFFD100%s|r):\n"], profile.toggles.mode.value or L["unknown"] ) ..
            L[" - Toggle Mode: |cFFFFD100/hek set mode|r\n" ..
            " - Set specific mode:\n" ..
            "   - |cFFFFD100/hek set mode automatic|r\n" ..
            "   - |cFFFFD100/hek set mode single|r\n" ..
            "   - |cFFFFD100/hek set mode aoe|r\n" ..
            "   - |cFFFFD100/hek set mode dual|r\n" ..
            "   - |cFFFFD100/hek set mode reactive|r\n\n"]
    end

    -- Target Swap (Cycle) Setting Section
    local function getCycleChunk()
        return L["Target Swap Setting:\n" ..
            " - Toggle Target Swap: |cFFFFD100/hek set cycle|r\n" ..
            " - Set minimum time to die for target swaps: |cFFFFD100/hek set cycle #|r (0-20)\n" ..
            " - Enable: |cFFFFD100/hek set cycle on|r\n" ..
            " - Disable: |cFFFFD100/hek set cycle off|r\n\n"]
    end

    -- Specialization Settings Section
    local function getSpecializationChunk()
        local output = format( L["Specialization Settings for %s:\n"], Status.specName or L["your specialization"] )
        local hasToggle, hasNumber = false, false
        local exToggle, exNumber, exMin, exMax, exStep

        -- Loop through specialization settings if they exist
        local settings = Registry.Settings( Status.specID ) or {}
        for i, setting in ipairs( settings ) do
            -- as the settings page hides it (a race's racial, a slider outgrown): the option's own hidden, not the wrapper
            -- the kit page puts on every old entry while it shows
            local hidden = ns.SettingsPage.OwnHidden( setting.info, {} )
            if not hidden and ( not setting.info.arg or setting.info.arg() ) then
                if setting.info.type == "toggle" then
                    output = output .. format(
                        " - |cFFFFD100%s|r = %s|r (%s)\n",
                        setting.name,
                        specValueOf( setting ) and L["|cFF00FF00ON"] or L["|cFFFF0000OFF"],
                        ( Hekili:ResolveTokens( type( setting.info.name ) == "function" and setting.info.name() or setting.info.name, "plain" ) )
                    )
                    hasToggle = true
                    exToggle = setting.name
                elseif setting.info.type == "range" then
                    output = output .. format(
                        L[" - |cFFFFD100%s|r = |cFF00FF00%.2f|r, min: %.2f, max: %.2f\n"],
                        setting.name,
                        specValueOf( setting ),
                        setting.info.min and format( "%.2f", setting.info.min ) or L["N/A"],
                        setting.info.max and format( "%.2f", setting.info.max ) or L["N/A"]
                    )
                    hasNumber = true
                    exNumber = setting.name
                    exMin = setting.info.min
                    exMax = setting.info.max
                    exStep = setting.info.step
                elseif setting.info.type == "select" then
                    output = output .. format(
                        L[" - |cFFFFD100%s|r = |cFF00B4FF%s|r, one of: %s\n"],
                        setting.name,
                        tostring( specValueOf( setting ) ),
                        table.concat( setting.info.sorting or {}, ", " )
                    )
                end
            end
        end

        -- Example Commands for Specialization Settings
        if hasToggle then
            output = output .. format(
                L["\nExample commands for toggling specialization settings:\n" ..
                " - Toggle On/Off: |cFFFFD100/hek set spec %s|r\n" ..
                " - Enable: |cFFFFD100/hek set spec %s on|r\n" ..
                " - Disable: |cFFFFD100/hek set spec %s off|r\n"],
                exToggle, exToggle, exToggle
            )
        end

        if hasNumber then
            -- Adjust range display based on step size
            local numericExample = exStep and exStep >= 1
                and L["\nExample command for setting numeric values:\n" ..
                    " - Set to a value within range: |cFFFFD100/hek set spec %s #|r ( %d-%d)\n"]
                or L["\nExample command for setting numeric values:\n" ..
                    " - Set to a value within range: |cFFFFD100/hek set spec %s #|r ( %.1f-%.1f)\n"]
            output = output .. format(
                numericExample,
                exNumber, exMin or 0, exMax or 100
            )
        end

        return output .. "\n"
    end

    -- Other Commands Section (only included with "all")
    local function getOtherCommandsChunk()
        return L["Other available commands:\n" ..
            " - |cFFFFD100/hekili priority|r - View or change priority settings\n" ..
            " - |cFFFFD100/hekili profile|r - View or change profiles\n" ..
            " - |cFFFFD100/hekili move|r - Unlock or lock the UI for positioning\n" ..
            " - |cFFFFD100/hekili enable|r or |cFFFFD100/hekili disable|r - Enable or disable the addon\n"]
    end

    -- Determine which sections to print based on the input
    if list == "all" then
        self:Print( getTogglesChunk() )
        self:Print( getModesChunk() )
        self:Print( getCycleChunk() )
        self:Print( getSpecializationChunk() )
        self:Print( L["Presets: |cFFFFD100/hek set preset name|r applies one of your specialization's presets (unsaved changes are discarded)."] )
        self:Print( getOtherCommandsChunk() )
    elseif list == "toggles" then
        self:Print( getTogglesChunk() )
    elseif list == "modes" then
        self:Print( getModesChunk() )
    elseif list == "cycle" then
        self:Print( getCycleChunk() )
    elseif list == "specialization" then
        self:Print( getSpecializationChunk() )
    end
end

function Hekili:HandleSkeletonCommand( input )
    if input == "skeleton" then
        self.Skeleton = ""  -- must happen BEFORE NotifyChange!
        LibStub("AceConfigRegistry-3.0"):NotifyChange("Hekili")
        self:StartSkeletonListener()
        self:Print( L["Addon will now gather specialization information. Select all talents and use all abilities for best results."] )
    end
end

function Hekili:HandleProfileCommand( args )
    if not args[2] then
        local output = L["Use |cFFFFD100/hekili profile name|r to swap profiles. Valid profile names are:"]
        for name, prof in ns.orderedPairs( Hekili.DB.profiles ) do
            output = output .. format( "\n - |cFFFFD100%s|r %s", name, Hekili.DB.profile == prof and L["|cFF00FF00(current)|r"] or "" )
        end
        self:Print( output )
        return
    end

    local profileName = args[2]
    if not rawget( Hekili.DB.profiles, profileName ) then
        self:Print( L["Invalid profile name. Please choose a valid profile."] )
        return
    end

    self:Print( format( L["Set profile to |cFF00FF00%s|r."], profileName ) )
    self.DB:SetProfile( profileName )
    return
end

function Hekili:HandleEnableDisableCommand( args )
    local enable = args[1] == "enable"
    self.DB.profile.enabled = enable
    Hekili.Engine.Configure( self.DB.profile )

    if enable then
        self:Print( L["Addon enabled."] )
        self:Enable()
    else
        self:Print( L["Addon disabled."] )
        self:Disable()
    end
    return
end

function Hekili:HandleMoveCommand( args )
    if InCombatLockdown() then
        self:Print( L["Cannot unlock UI elements in combat."] )
        return
    end

    if args[1] == "lock" then
        ns.StopConfiguration()
        self:Print( L["UI locked."] )
    else
        ns.StartConfiguration()
        self:Print( L["UI unlocked for movement."] )
    end
    return
end

function Hekili:HandleRecoverCommand()
    local defaults = self:GetDefaults()
    for k, v in pairs( self.DB.profile.displays ) do
        local default = defaults.profile.displays[k]
        if default then
            for key, value in pairs( default ) do
                if key == "classic" then -- a style subtable: restore its groups, keep the rest
                    for group, gv in pairs( value ) do
                        v.classic[ group ] = ( type( gv ) == "table" ) and tableCopy( gv ) or gv
                    end
                else
                    v[ key ] = ( type( value) == "table" ) and tableCopy( value ) or value
                end
            end
        end
    end
    self:RestoreDefaults()
    self:RefreshOptions()
    self:BuildUI()
    self:Print( L["Default displays and action lists restored."] )
    return
end

function Hekili:HandlePriorityCommand( args )
    local priorities = self:countPriorities()
    local spec = Status.specID

    -- Check for "default" keyword as the second argument
    if args[2] == "default" then
        local defaultPriority = ns.DefaultPackage( spec )
        if defaultPriority and not rawget( Hekili.DB.profile.packs, defaultPriority ) then defaultPriority = nil end

        -- Set the default priority if found
        if defaultPriority then
            local sp = Hekili.DB.profile.specs[ spec ]
            self:SwitchPriority( sp, defaultPriority ) -- the selectors may pick again
            local output = format(L["Switched to the built-in default priority for your specialization: %s%s|r."], Hekili.DB.profile.packs[ defaultPriority ].builtIn and BlizzBlue or "|cFFFFD100", defaultPriority )
            self:Print( output )
            self:ForceUpdate( "CLI_TOGGLE" )
        else
            -- If no built-in default is found, display an error message
            self:Print( L["No built-in default priority available for this specialization."] )
        end
        return true
    end

    -- No additional argument provided, show available priorities
    if not args[2] then
        local output = L["Use |cFFFFD100/hekili priority name|r to change your current specialization's priority via command-line or macro."]

        if #priorities < 2 then
            output = output .. L["\n\n|cFFFF0000You must have multiple priorities for your specialization to use this feature.|r"]
        else
            output = output .. L["\nValid priority |cFFFFD100name|rs are:"]
            for _, priority in ipairs( priorities ) do
                local isCurrent = Hekili.DB.profile.specs[ spec ].package == priority
                output = format( "%s\n - %s%s|r %s", output, Hekili.DB.profile.packs[ priority ].builtIn and BlizzBlue or "|cFFFFD100", priority, isCurrent and L["|cFF00FF00(current)|r"] or "" )
            end
        end

        output = format( L["%s\n\nTo create a new priority, see |cFFFFD100/hekili|r > |cFFFFD100Priorities|r."], output )
        self:Print( output )
        return true
    end

    -- Combine args into full priority name (case-insensitive) if provided
    local rawName = table.concat( args, " ", 2 ):lower()
    local pattern = "^" .. rawName:gsub( "%%", "%%%%" ):gsub( "%^", "%%^" ):gsub( "%$", "%%$" ):gsub( "%(", "%%(" ):gsub( "%)", "%%)" ):gsub( "%.", "%%." ):gsub( "%[", "%%[" ):gsub( "%]", "%%]" ):gsub( "%*", "%%*" ):gsub( "%+", "%%+" ):gsub( "%-", "%%-" ):gsub( "%?", "%%?" )

    for _, priority in ipairs( priorities ) do
        if priority:lower():match( pattern ) then
            self:ActivatePack( spec, priority ) -- the player's: no selector replaces it
            local output = format( L["Priority set to %s%s|r."], Hekili.DB.profile.packs[ priority ].builtIn and BlizzBlue or "|cFFFFD100", priority )
            self:Print( output )
            self:ForceUpdate( "CLI_TOGGLE" )
            return true
        end
    end

    -- If no matching priority found, display valid options
    local output = format( L["No match found for priority '%s'.\nValid options are:"], rawName )
    for i, priority in ipairs( priorities ) do
        output = output .. format( " %s%s|r%s", Hekili.DB.profile.packs[ priority ].builtIn and BlizzBlue or "|cFFFFD100", priority, i == #priorities and "." or "," )
    end
    self:Print( output )
    return true
end

-- (per-spec plan) `/hekili spec [name]`: activates a specialization for the current talent tree (a key or a prefix of
-- a name), or lists them, the current one marked.
function Hekili:HandleSpecCommand( args )
    local kit = Registry.Kit()
    if not kit then
        self:Print( L["No specializations: your class has no Hekili Forever pack."] )
        return true
    end

    if args[2] then
        local name = table.concat( args, " ", 2 )
        local s = self:SetSpecChoice( name )
        if s then
            self:Print( format( L["Specialization set to |cFFFFD100%s|r."], s.name ) )
            return true
        end
        self:Print( format( L["No single specialization matches '%s'."], name ) )
    end

    local out = L["Use |cFFFFD100/hekili spec name|r to choose your specialization. They are:"]
    for _, s in ipairs( kit.trees ) do
        out = format( "%s\n - |cFFFFD100%s|r%s%s", out, s.key, s.id == Status.specID and L[" |cFF00FF00(current)|r"] or "",
            s.unsupported and L[" (no priorities on Forever)"] or "" )
    end
    self:Print( out )
    return true
end