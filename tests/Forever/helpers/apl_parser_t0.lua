-- tests/Forever/helpers/apl_parser_t0.lua (APL editor lane T0, review ruling 4a): a frozen copy of today's importer
-- syntax, Options.lua lines 8971-9293 at 5d6d77444 (splitOptions, nameMap, knownWindow, parseEntry, splitSequence,
-- ParseActionList), byte for byte but for this header, the dependency lines below and ParseActionList made a local.
-- tests/Forever/apl_variants_spec.lua holds it equal to the live Hekili:ParseActionList on every variant, so lane C1
-- can compare at the syntax step, not only end to end. Never edit the copy: it is the "before" side.
-- The code it reads but does not own is passed in, read from the booted instance (the live parser's upvalues): the
-- registry, Sanitize (with the packs' AddSanitizeExpr rows), SpaceOut, the locale, the ignored actions.
-- luacheck: ignore
return function(d)
    local Registry, Sanitize, SpaceOut, L, ignore_actions, orderedPairs =
        d.Registry, d.Sanitize, d.SpaceOut, d.L, d.ignore_actions, d.orderedPairs
    local format, insert, wipe = string.format, table.insert, d.wipe

    -- A line's options: split at the commas outside parentheses, so min(a,b) and max(a,b) stay in their condition.
    -- Quotes are not counted: conditions have no string literals, and an apostrophe in label= text must not swallow
    -- the commas after it. A `(` still open at the line's end (in label= or caption text) would swallow the options
    -- after it, if= included: then every comma splits, and the second return is true so the caller warns.
    local function splitOptions( str )
        local result, from, depth = {}, 1, 0

        for pos, c in str:gmatch( "()([(),])" ) do
            if c == "(" then
                depth = depth + 1
            elseif c == ")" then
                if depth > 0 then depth = depth - 1 end
            elseif depth == 0 then
                insert( result, str:sub( from, pos - 1 ) )
                from = pos + 1
            end
        end

        if depth > 0 then
            result, from = {}, 1
            for pos in str:gmatch( "()," ) do
                insert( result, str:sub( from, pos - 1 ) )
                from = pos + 1
            end
            insert( result, str:sub( from ) )
            return result, true
        end

        insert( result, str:sub( from ) )
        return result
    end

    local parseData = {
        warnings = {},
        missing = {},
    }

    local nameMap = {
        call_action_list = "list_name",
        run_action_list = "list_name",
        variable = "var_name",
        cancel_action = "action_name",
        cancel_buff = "buff_name",
        open_window = "window_name",
        close_window = "window_name",
        window = "window_name", -- the `windows` list's declarations (windows design v6 §3.1)
        sequence = "window_name", -- a sequence names its own window (windows design v6 §3.3)
        strict_sequence = "window_name",
        restart_sequence = "window_name",
        op = "op",
    }

    -- (windows design v6 §3.3) the sequence entries: not abilities, handled by the walk (Engine/Sim/Core.lua)
    local SEQ_LINE = { sequence = true, strict_sequence = true, restart_sequence = true }

    -- (re-pin design §3a) a window line's name: one any spec of the loaded class registered (RegisterWindow), not unlisted
    local function knownWindow( name )
        for _, s in pairs( Registry.Specs() ) do
            local w = rawget( s, "windows" )
            if w and name and w[ name ] then return not w[ name ].unlisted end
        end
        return false
    end

    -- One entry's text (after `actions...=/`) into its table; `line`: its line number for the warnings.
    local function parseEntry( i, line, warnings, whole )
        local components, unclosed = splitOptions( i )
        local result = {}

        if unclosed then
            insert( warnings, format( L["Line %s: Unclosed '(' in '%s'; split at every comma."], line, i ) )
        end

        for a, str in ipairs( components ) do
            -- First element is the action, if supported.
            if a == 1 then
                local ability = str:trim()

                if ability and ( ability == "use_item" or ability == "window" or SEQ_LINE[ ability ] or Registry.Abilities()[ ability ] ) then
                    result.action = ability
                elseif not ignore_actions[ ability ] then
                    insert( warnings, format( L["Line %s: Unsupported action '%s'."], line, ability ) )
                    result.action = ability
                end

            else
                local key, value = str:match( "^(.-)=(.-)$" )

                if key and value then
                    -- TODO:  Automerge multiple criteria.
                    if key == 'if' or key == 'condition' then key = 'criteria' end

                    if key == 'criteria' or key == 'target_if' or key == 'value' or key == 'value_else' or key == 'sec' or key == 'wait' or key == 'strict_if' or key == 'label_if' or key == 'icon_if' then
                        value = Sanitize( 'c', value, line, warnings )
                        value = SpaceOut( value )
                    end

                    -- an empty value is no option: label= would draw nothing, icon= would name no file, and an
                    -- empty label_if= or icon_if= would compile `return ` (Scripts.lua)
                    if value == "" and ( key == 'label' or key == 'label_if' or key == 'icon' or key == 'icon_if' ) then value = nil end

                    if key == 'caption' then
                        value = value:gsub( "||", "|" ):gsub( ";", "," )
                    end

                    if key == 'description' then
                        value = value:gsub( ";", "," )
                    end

                    result[ key ] = value
                end
            end
        end

        if nameMap[ result.action ] then
            result[ nameMap[ result.action ] ] = result.name
            result.name = nil
        end

        if not whole and ( result.action == "open_window" or result.action == "close_window" ) and not knownWindow( result.window_name ) then
            insert( warnings, format( L["Line %s: Unknown window '%s'; entry disabled."], line, tostring( result.window_name ) ) )
            result.enabled = false
        end

        if result.target_if then result.target_if = result.target_if:gsub( "min:", "" ):gsub( "max:", "" ) end

        if result.for_next then result.for_next = tonumber( result.for_next ) end
        if result.cycle_targets then result.cycle_targets = tonumber( result.cycle_targets ) end
        if result.other_target then result.other_target = tonumber( result.other_target ) end
        if result.max_energy then result.max_energy = tonumber( result.max_energy ) end
        if result.interrupt_global then result.interrupt_global = tonumber( result.interrupt_global ) end

        if result.use_off_gcd then result.use_off_gcd = tonumber( result.use_off_gcd ) end
        if result.focus then
            local tier = tonumber( result.focus )
            if not tier or tier < 0 or tier % 1 ~= 0 then
                insert( warnings, format( L["Line %s: focus=%s is not a tier (a whole number, 1 highest); ignored."], line, result.focus ) )
                tier = nil
            elseif tier == 0 then
                tier = nil -- focus=0 is off
            end
            result.focus = tier
        end
        if result.use_while_casting then result.use_while_casting = tonumber( result.use_while_casting ) end
        if result.strict then result.strict = tonumber( result.strict ) end
        if result.moving then
            result.enable_moving = true
            result.moving = tonumber( result.moving )
        end

        if result.target_if and not result.criteria then
            result.criteria = result.target_if
            result.target_if = nil
        end

        if result.action == "use_item" then
            if result.effect_name and Registry.Abilities()[ result.effect_name ] then
                result.action = Registry.Abilities()[ result.effect_name ].key
            elseif result.name and Registry.Abilities()[ result.name ] then
                result.action = result.name
            elseif ( result.slot or result.slots ) and Registry.Abilities()[ result.slot or result.slots ] then
                result.action = result.slot or result.slots
            end

            if result.action == "use_item" then
                insert( warnings, format( L["Line %s: Unsupported use_item action [ %s]; entry disabled."], line, ( result.effect_name or result.name or L["unknown"] ) ) )
                result.action = nil
                result.enabled = false
            end
        end

        if result.action == "wait_for_cooldown" then
            if result.name then
                result.action = "wait"
                result.sec = "cooldown." .. result.name .. ".remains"
                result.name = nil
            else
                insert( warnings, format( L["Line %s: Unable to convert wait_for_cooldown,name=X to wait,sec=cooldown.X.remains; entry disabled."], line ) )
                result.action = "wait"
                result.enabled = false
            end
        end

        if result.action == 'use_items' and ( result.slot or result.slots ) then
            result.action = result.slot or result.slots
        end

        if result.action == 'variable' and not result.op then
            result.op = 'set'
        end

        if result.cancel_if and not result.interrupt_if then
            result.interrupt_if = result.cancel_if
            result.cancel_if = nil
        end

        return result
    end

    -- (windows design v6 §3.3) `sequence` / `strict_sequence` take their options in the first colon-separated token
    -- and one member per further token, each with its own options after a comma (SimC's syntax). Colons inside
    -- parentheses stay. Returns nil for any other line.
    local SEQ_ACTION = { sequence = true, strict_sequence = true }
    local function splitSequence( i )
        local head = i:match( "^%s*([%w_]+)" )
        if not SEQ_ACTION[ head ] then return nil end
        local out, depth, from = {}, 0, 1
        for k = 1, #i do
            local c = i:sub( k, k )
            if c == "(" then depth = depth + 1
            elseif c == ")" then depth = depth - 1
            elseif c == ":" and depth == 0 then
                insert( out, i:sub( from, k - 1 ) )
                from = k + 1
            end
        end
        insert( out, i:sub( from ) )
        return out
    end

    -- `whole`: the caller checks the whole priority's windows afterwards (Scripts.lua CheckWindows: a name the
    -- `windows` list declares is known there), so a window line's name is not checked against the class here.
    local function ParseActionList( list, whole )
        local line, times = 0, 0
        local output, warnings, missing = {}, parseData.warnings, parseData.missing

        wipe( warnings )
        wipe( missing )

        list = list:gsub( "(|)([^|])", "%1|%2" ):gsub( "|||", "||" )

        local n = 0
        for aura in list:gmatch( "buff%.([a-zA-Z0-9_]+)" ) do
            if not Registry.Auras()[ aura ] then
                missing[ aura ] = true
                n = n + 1
            end
        end

        for aura in list:gmatch( "active_dot%.([a-zA-Z0-9_]+)" ) do
            if not Registry.Auras()[ aura ] then
                missing[ aura ] = true
                n = n + 1
            end
        end

        -- TODO: Revise to start from beginning of string.
        for i in list:gmatch( "action.-=/?([^\n]*)") do
            line = line + 1

            if i:sub(1, 3) == 'jab' then
                for token in i:gmatch( 'cooldown%.expel_harm%.remains>=gcd' ) do

                    local times = 0
                    while (i:find(token)) do
                        local strpos, strend = i:find(token)

                        local pre = strpos > 1 and i:sub( strpos - 1, strpos - 1 ) or ''
                        local post = strend < i:len() and i:sub( strend + 1, strend + 1 ) or ''
                        local repl = ( ( strend < i:len() and pre ) and pre or post ) or ""

                        local start = strpos > 2 and i:sub( 1, strpos - 2 ) or ''
                        local finish = strend < i:len() - 1 and i:sub( strend + 2 ) or ''

                        i = start .. repl .. finish
                        times = times + 1
                    end
                    insert( warnings, format( L["Line %s: Removed unnecessary expel_harm cooldown check from action entry for jab (%sx)."], line, times ) )
                end
            end

            if i:sub(1, 13) == 'fists_of_fury' then
                for token in i:gmatch( "energy.time_to_max>cast_time" ) do
                    local times = 0
                    while (i:find(token)) do
                        local strpos, strend = i:find(token)

                        local pre = strpos > 1 and i:sub( strpos - 1, strpos - 1 ) or ''
                        local post = strend < i:len() and i:sub( strend + 1, strend + 1 ) or ''
                        local repl = ( ( strend < i:len() and pre ) and pre or post ) or ""

                        local start = strpos > 2 and i:sub( 1, strpos - 2 ) or ''
                        local finish = strend < i:len() - 1 and i:sub( strend + 2 ) or ''

                        i = start .. repl .. finish
                        times = times + 1
                    end
                    insert( warnings, format( L["Line %s: Removed unnecessary energy cap check from action entry for fists_of_fury (%sx)."], line, times ) )
                end
            end

            local tokens = splitSequence( i )
            local result = parseEntry( tokens and tokens[ 1 ] or i, line, warnings, whole )
            if tokens then
                -- the members: abilities only (an item, a potion, a trinket slot or `wait` is no step, §9)
                result.steps = {}
                for k = 2, #tokens do
                    local m = parseEntry( tokens[ k ], line, warnings, whole )
                    local ab = m.action and Registry.Abilities()[ m.action ]
                    if not ab or ab.item or m.action == "potion" or m.action == "wait" or m.action == "trinket1" or m.action == "trinket2" or SEQ_ACTION[ m.action ] then
                        insert( warnings, format( L["Line %s: sequence member '%s' is not an ability; entry disabled."], line, tostring( m.action ) ) )
                        result.enabled = false
                    end
                    insert( result.steps, m )
                end
                if #result.steps == 0 then
                    insert( warnings, format( L["Line %s: a sequence needs at least one member; entry disabled."], line ) )
                    result.enabled = false
                end
            end

            insert( output, result )
        end

        if n > 0 then
            insert( warnings, L["The following auras were used in the action list but were not found in the addon database:"] )
            for k in orderedPairs( missing ) do
                insert( warnings, " - " .. k )
            end
        end

        return #output > 0 and output or nil, #warnings > 0 and warnings or nil
    end

    return { splitOptions = splitOptions, splitSequence = splitSequence, parseEntry = parseEntry, ParseActionList = ParseActionList }
end
