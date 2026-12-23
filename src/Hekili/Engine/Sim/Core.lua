-- Hekili.lua
-- April 2014

local addon, ns = ...
local L = ns.L
local Facade = ns.Facade
local GetFrameCPUUsage, GetTime = Facade.GetFrameCPUUsage, Facade.GetTime
local GetItemInfoInstant, GetSpellTexture = Facade.C_Item.GetItemInfoInstant, Facade.C_Spell.GetSpellTexture
local UnitPower = Facade.UnitPower
local Hekili = _G[ addon ]

local class = Hekili.Class
local state = Hekili.State
local scripts = Hekili.Scripts
local Output = ns.Output
local Displays = Hekili.Engine.Output -- the display table itself: the hot path skips ns.Output's __index

local callHook = ns.callHook
local clashOffset = ns.clashOffset
local formatKey = ns.formatKey
local getSpecializationID = ns.getSpecializationID
local getResourceName = ns.getResourceName
local orderedPairs = ns.orderedPairs
local tableCopy = ns.tableCopy
local timeToReady = ns.timeToReady

local GetItemInfo = ns.CachedGetItemInfo

local trim = string.trim


local tcopy = ns.tableCopy
local tinsert, tremove, twipe = table.insert, table.remove, table.wipe

-- Forever (gap BD round 2): the walk's early exit, a hair over 0.2 s (gap BJ's 1e-6 pad) so float noise on a wait of
-- exactly 0.2 (a DoT falling 0.2 s after a channel's end, a harness tick-grid case) gives the same pick at every poll
local EARLY_EXIT = 0.2 + 1e-6
ns.EARLY_EXIT = EARLY_EXIT -- shared with tests/Forever/loop_priest_spec.lua

-- L2363: wowsims's MaxSpellQueueWindow (400 ms; a constant, not the player's CVar), padded as EARLY_EXIT
local QUEUE_WINDOW = 0.4 + 1e-6

-- L2363: how long before its wait `at` a pick can be queued (wowsims spell_queueing.go CanQueue): the last 0.4 s of the
-- GCD, its cooldown or a cast, once everything else (its cost, its own ready rules) is met, `from`; none for one it
-- never queues (State.lua neverQueued). It then stands before every entry below it, on or off the GCD: one of them
-- displaces it only if it comes ready before that.
local function queueLead( at, from )
    return max( 0, min( at - from, QUEUE_WINDOW ) )
end

-- Whether `action`, ready now, is the icon the display already shows ready: the player has not pressed it yet. wowsims
-- casts it at once, so it says nothing of such an entry; the pick's lead does not take it away.
local function stillShown( dispName, action, wait )
    if state.index ~= 1 or state.offset + wait > ns.READY then return false end
    local out = Displays[ dispName ]
    local rec = out and out.count > 0 and out.recs[ 1 ]
    return rec and rec.actionName == action and rec.time <= ns.READY
end

-- Whether the walk goes on below a pick due inside EARLY_EXIT: one that waits for its cost alone (`held`), as wowsims
-- passes over an entry it cannot pay and casts the ready one below. Not when the near-cost hold covers every entry
-- below from now on (`near`, the pick's nearPre): nothing there could displace it.
local function unpaid( held, near )
    return held and not ( near and near <= 0.05 )
end


-- OnInitialize()
-- Addon has been loaded by the WoW client (1x).
function Hekili:OnInitialize()
    ns.LoadContent() -- Engine/Content.lua: the class pack first, so the profile's defaults see its spec
    self:InitializeProfile() -- Options/Profile.lua: the AceDB profile, handed to the engine by Engine.Configure

    self:RegisterChatCommand( "hekili", "CmdLine" )
    self:RegisterChatCommand( "hek", "CmdLine" )

    self:CreateLaunchers() -- UI.lua: the compartment entry, the LDB data object and the minimap button

    -- No RestoreDefaults here: class.packs fills in SpecializationChanged, so PLAYER_ENTERING_WORLD's is the one that decodes.
    self:RunOneTimeFixes()

    ns.primeTooltipColors()

    self.PendingSpecializationChange = true
    callHook( "onInitialize" )
end


-- Hekili:ReInitialize() moved to Options/Profile.lua (it writes the profile).


function Hekili:OnEnable()
    ns.StartEventHandler()
    self:TotalRefresh( true )
    ns.ContentNotice() -- Engine/Content.lua: the class pack's notice, if any; after the UI, which shows it

    ns.ReadKeybindings()

    self.PendingSpecializationChange = true
    self:ForceUpdate( "ADDON_ENABLED" )

    if self.BuiltFor > self.CurrentBuild then
        self:Notify( string.format( L["|cFFFF0000WARNING|r: This version of Hekili Forever is for a newer WoW Forever client; you should reinstall for %s."], self.GameBuild ) )
    end
end


Hekili:ProfileCPU( "StartEventHandler", ns.StartEventHandler )
Hekili:ProfileCPU( "BuildUI", Hekili.BuildUI )
Hekili:ProfileCPU( "SpecializationChanged", Hekili.SpecializationChanged )
Hekili:ProfileCPU( "OverrideBinds", Hekili.OverrideBinds )
Hekili:ProfileCPU( "TotalRefresh", Hekili.TotalRefresh )


function Hekili:OnDisable()
    self:UpdateDisplayVisibility()
    self:BuildUI()
    self:ExpireTTDs( true ) -- Forever: releases the time-to-die library's track too (Targets.lua)

    ns.StopEventHandler()
    ns.EngineFrame.activeThread = nil -- a paused update never goes on while Hekili is off; drop it (as MakeSnapshot does)
end


-- Hekili:Toggle() moved to Options/Profile.lua (it writes the profile).


local z_PVP = {
    arena = true,
    pvp = true
}


local listCache = {}    -- listCache is a table of return values for a given scriptID at various times.
local listValue = {}    -- listValue shows the cached values from the listCache.

local lcPool = {}
local lvPool = {}

local Stack = {}
local Block = {}
local InUse = {}

local StackPool = {}


function Hekili:AddToStack( script, list, parent, run )
    local entry = tremove( StackPool ) or {}

    entry.script   = script
    entry.list     = list
    entry.parent   = parent
    entry.run      = run
    entry.priorMin = nil

    tinsert( Stack, entry )

    if self.ActiveDebug then
        local path = "+"

        for n, entry in ipairs( Stack ) do
            if entry.run then
                path = format( "%s%s [%s]", path, ( n > 1 and "," or "" ), entry.list )
            else
                path = format( "%s%s %s", path,( n > 1 and "," or "" ), entry.list )
            end
        end

        self:Debug( path )
    end

    InUse[ list ] = true
end


local blockValues = {}
local inTable = {}

local function blockHelper( ... )
    local n = select( "#", ... )
    twipe( inTable )

    for i = 1, n do
        local val = select( i, ... )

        if type( val ) == "number" and val > 0 and val >= state.delayMin and not inTable[ val ] then
            blockValues[ #blockValues + 1 ] = val
            inTable[ val ] = true
        end
    end

    table.sort( blockValues )
end


-- A blocking script (a run_action_list's, a plain pool line's) at the current delay: when it holds there, delayMin
-- moves to the first time it no longer does (its recheck times, then halving towards it). Returns that time, or nil
-- (it does not hold now, or no time ends it). The delay is left as found.
local function tuneMin( scriptID )
    local priorMin, actualDelay, firstFail = state.delayMin, state.delay, nil

    -- If the script would block at the present time, find when it wouldn't block.
    if scripts:CheckScript( scriptID ) then
        local script = scripts:GetScript( scriptID )

        if script.Recheck then
            if #blockValues > 0 then twipe( blockValues ) end
            blockHelper( scripts:RecheckTimes( script, script.Recheck ) )

            if Hekili.ActiveDebug then Hekili:Debug( " - blocking script did not immediately block; will attempt to tune it." ) end
            for i, check in ipairs( blockValues ) do
                state.delay = actualDelay + check

                if not scripts:CheckScript( scriptID ) then
                    firstFail = check
                    break
                end
            end

            if firstFail and firstFail > 0 then
                state.delayMin = actualDelay + firstFail

                local subFail

                -- May want to try to tune even better?
                for i = 1, 10 do
                    if subFail then subFail = firstFail - ( firstFail - subFail ) / 2
                    else subFail = firstFail / 2 end

                    state.delay = actualDelay + subFail
                    if not scripts:CheckScript( scriptID ) then
                        firstFail = subFail
                        subFail = nil
                    end
                end

                state.delayMin = actualDelay + firstFail
                if Hekili.ActiveDebug then Hekili:Debug( " - setting delayMin to " .. state.delayMin .. " based on recheck and brute force." ) end
            else
                firstFail = nil
                state.delayMin = priorMin
                -- Leave it alone.
                if Hekili.ActiveDebug then Hekili:Debug( " - leaving delayMin at " .. state.delayMin .. "." ) end
            end
        end
    end

    state.delay = actualDelay
    return firstFail
end


-- (fable-eng3-decision.md Q2, reading D; L893) A plain pool_resource line (no for_next): a run_action_list's block with
-- no list to run. The lines below it, in its list and in every caller that reached it (no parent: kept for the walk),
-- fail CheckStack at each time its condition holds; held at the earliest time a line below could be offered, delayMin
-- moves to its condition's first false time, so they count down to it. Returns true when it holds there with no end
-- in sight (the walk stops here and in its callers). `wait=` has no effect: every update is a fresh walk.
local function poolLine( scriptID, listName )
    local b = tremove( StackPool ) or {}
    b.script, b.list, b.parent, b.run, b.priorMin = scriptID, listName, false, nil, nil
    tinsert( Block, b )

    local actualDelay = state.delay
    state.delay = state.delayMin
    local held = scripts:CheckScript( scriptID )
    local ends = held and tuneMin( scriptID )
    state.delay = actualDelay
    return held and not ends
end


function Hekili:PopStack()
    local x = tremove( Stack, #Stack )
    if not x then return end

    if self.ActiveDebug then
        if x.run then
            self:Debug( "- [%s]", x.list )
        else
            self:Debug( "- %s", x.list )
        end
    end

    if x.priorMin then
        if self.ActiveDebug then Hekili:Debug( "Resetting delayMin to %.2f from %.2f.", x.priorMin, state.delayMin ) end
        state.delayMin = x.priorMin
    end

    for i = #Block, 1, -1 do
        if Block[ i ].parent == x.script then
            if self.ActiveDebug then self:Debug( "Removed " .. Block[ i ].list .. " from blocklist as " .. x.list .. " was its parent." ) end
            tinsert( StackPool, tremove( Block, i ) )
        end
    end

    if x.run then
        -- This was called via Run Action List; we have to make sure it DOESN'T PASS until we exit this list.
        if self.ActiveDebug then self:Debug( "Added " .. x.list .. " to blocklist as it was called via RAL." ) end
        state:PurgeListVariables( x.list )
        tinsert( Block, x )

        -- Set up new delayMin.
        x.priorMin = state.delayMin
        tuneMin( x.script )
    end

    InUse[ x.list ] = nil
    if not x.run then tinsert( StackPool, x ) end
end


function Hekili:CheckStack()
    local t = state.query_time

    for i, b in ipairs( Block ) do
        listCache[ b.script ] = listCache[ b.script ] or tremove( lcPool ) or {}
        local cache = listCache[ b.script ]

        if cache[ t ] == nil then cache[ t ] = scripts:CheckScript( b.script ) end

        if self.ActiveDebug then
            listValue[ b.script ] = listValue[ b.script ] or tremove( lvPool ) or {}
            local values = listValue[ b.script ]

            values[ t ] = values[ t ] or scripts:GetConditionsAndValues( b.script )
            self:Debug( "Blocking list ( %s ) called from ( %s ) would %s at %.2f.", b.list, b.script, cache[ t ] and "BLOCK" or "NOT BLOCK", state.delay )
            self:Debug( values[ t ] )
        end

        if cache[ t ] then
            return false
        end
    end


    for i, s in ipairs( Stack ) do
        listCache[ s.script ] = listCache[ s.script ] or tremove( lcPool ) or {}
        local cache = listCache[ s.script ]

        if cache[ t ] == nil then cache[ t ] = scripts:CheckScript( s.script ) end

        if self.ActiveDebug then
            listValue[ s.script ] = listValue[ s.script ] or tremove( lvPool ) or {}
            local values = listValue[ s.script ]

            values[ t ] = values[ t ] or scripts:GetConditionsAndValues( s.script )
            self:Debug( "List ( %s ) called from ( %s ) would %s at %.2f.", s.list, s.script, cache[ t ] and "PASS" or "FAIL", state.delay )
            self:Debug( values[ t ]:gsub( "%%", "%%%%" ) )
        end

        if not cache[ t ] then
            return false
        end
    end

    return true
end



local function return_false() return false end

-- The GCD `action` triggers now (state.gcd's per-ability length reads this_action): a pick's busy time and the GCD the
-- queue starts for it.
local function gcdLength( action )
    local prev = state.this_action
    state.this_action = action
    local length = state.gcd.execute
    state.this_action = prev
    return length
end

-- An entry's label= and icon= on the pick it made (Scripts.lua's 'text' modifiers), each only while its label_if /
-- icon_if holds (absent: holds); an error in any of them gives nil. Both are set on every pick: the slot is reused.
local function modValue( f )
    local ok, v = pcall( f )
    return ok and v or nil
end

local function markPick( slot, mods )
    local label, icon
    if mods then
        if mods.label and ( not mods.label_if or modValue( mods.label_if ) ) then label = modValue( mods.label ) end
        if mods.icon and ( not mods.icon_if or modValue( mods.icon_if ) ) then
            icon = modValue( mods.icon ) -- a texture file ID (Scripts.lua resolved a path at load)
        end
    end
    slot.label, slot.iconOverride = label, icon
end

local default_modifiers = {
    early_chain_if = return_false,
    chain = return_false,
    interrupt_if = return_false,
    interrupt = return_false
}

-- A channel's interrupt_if is read where wowsims reads its interruptIf (owner L1755 "c+hold"; sim/core dot.go
-- periodicTick, apl.go DoNextAction): at each tick but its last, with the GCD ready or more than the spell queue window
-- from ready, and at the GCD's end, while ticks remain. Once due at the real now it stays due until the channel ends (a
-- press ends it), so the next action keeps its ready state between updates. The real channel is the one slot 1 of an
-- update sees at its now, keyed by its start; an update settles each of its passed points once: on the point itself,
-- else from the last update's forecast of it, else read now. Primary and AOE keep their own (review I-A: their target
-- counts differ in dual and reactive modes); only their event loop reads it. A target change is a new fact (owner L1767):
-- it releases a hold, and the condition is read again at once for the new target.
local CUT_EPS = 0.01
-- per main display: the real channel's start, point read, verdict, GCD end and the update it was settled in (`at`, its
-- now), the target's GUID at the last real read; the forecast's first point read after the real now this update (`fcAt`)
-- and its verdict
local cutPrimary = { applied = nil, point = 0, due = false, gcd = 0, at = nil, target = nil, fcAt = nil, fcDue = false }
local cutAOE = { applied = nil, point = 0, due = false, gcd = 0, at = nil, target = nil, fcAt = nil, fcDue = false }
local gcdStop = 0 -- seconds from the instant read to a GCD end inside the channel, for the event loop's stop

local function channelCut( modifiers, tick_time )
    local c = state.display == "AOE" and cutAOE or cutPrimary
    local casting = state.buff.casting
    local applied, ends = casting.applied, casting.expires
    local q = state.query_time
    local gEnd = state.cooldown.global_cooldown.expires
    local real = state.index == 1 and state.offset == 0 and state.delay == 0

    if real and applied ~= c.applied then
        c.applied, c.point, c.due, c.gcd, c.fcAt = applied, applied, false, 0, nil
    end
    local mine = applied == c.applied
    local tgt = real and state.UnitGUID( "target" ) -- nil: none, or secret (no change seen then)
    local retarget = real and mine and c.due and tgt ~= c.target
    if real then c.target = tgt end
    if mine and c.due and not retarget then return true end
    if real and gEnd > q then
        c.gcd = gEnd
    elseif mine and gEnd <= applied then
        gEnd = c.gcd -- a GCD over reads 0 at the real now: its end as last seen running
    end

    -- the latest point at or before the instant: a tick before the last, or the GCD's end inside the channel
    local k = math.floor( ( q - applied + CUT_EPS ) / tick_time )
    local p = k >= 1 and applied + k * tick_time or nil
    if p and p >= ends - CUT_EPS then p = nil end
    local atGcd = gEnd > applied + CUT_EPS and gEnd < ends - CUT_EPS and gEnd <= q + CUT_EPS and ( not p or gEnd > p )
    if atGcd then p = gEnd end
    if retarget and p then p, atGcd = q, false end -- read now; none once the ticks are done

    local due = false
    if p and ( retarget or not mine or p > c.point + CUT_EPS ) and ( real or q - p <= CUT_EPS ) then
        local fcAt = c.fcAt
        if real and q - p > CUT_EPS and fcAt and math.abs( fcAt - p ) <= CUT_EPS then
            due = c.fcDue
        else
            local left = atGcd and 0 or math.max( 0, gEnd - p )
            due = ( left == 0 or left > ns.SpellQueueWindow() ) and modifiers.interrupt_if() and true or false
        end
        if real then
            c.point, c.due, c.at = p, due, state.now
        elseif mine and state.index == 1 then
            if not fcAt then
                c.fcAt, c.fcDue = p, due
            elseif math.abs( fcAt - p ) <= CUT_EPS then
                due = c.fcDue -- withdrawn by channelRecast
            end
        end
    end
    if real then c.fcAt = nil end

    if not due and gEnd > q + CUT_EPS and gEnd < ends - CUT_EPS then gcdStop = gEnd - q end
    return due
end

-- (review m1) wowsims cuts at a point only if the first action, the channel ended, is not the channel itself. Slot 1's
-- walk reaching the channel's own line ready at a point this update settled due (or forecast due) is that case: the
-- point's verdict is withdrawn, so no hold is set there, and `cutRecast` has the event loop drop the walk's pick and
-- read that instant again (CheckChannel then false). True when withdrawn.
local cutRecast = false
local function channelRecast()
    if state.display ~= "Primary" and state.display ~= "AOE" then return false end -- the others never settle a point
    local c = state.display == "AOE" and cutAOE or cutPrimary
    if state.index ~= 1 or state.delay > CUT_EPS or state.buff.casting.applied ~= c.applied then return false end
    if state.offset == 0 then
        if not ( c.due and c.at == state.now ) then return false end
        c.due = false
    elseif c.fcAt and c.fcDue and math.abs( c.fcAt - state.query_time ) <= CUT_EPS then -- no forecast under a hold
        c.fcDue = false
    else
        return false
    end
    cutRecast = true
    return true
end

function Hekili:CheckChannel( ability, prio )
    if not state.channeling then
        if self.ActiveDebug then self:Debug( "CC: We aren't channeling; CheckChannel is false." ) end
        return false
    end

    local channel = state.buff.casting.up and ( state.buff.casting.v3 == 1 ) and state.buff.casting.v1 or nil

    if not channel then
        if self.ActiveDebug then self:Debug( "CC: We are not channeling per buff.casting.v3; CheckChannel is false." ) end
        return false
    end

    local a = class.abilities[ channel ]

    if not a then
        if self.ActiveDebug then self:Debug( "CC: We don't recognize the channeled spell; CheckChannel is false." ) end
        return false
    end

    channel = a.key
    local aura = class.auras[ a.aura or channel ]

    if a.break_any and channel ~= ability then
        if self.ActiveDebug then self:Debug( "CC: %s.break_any is true; break it.", channel ) end
        return true
    end

    local modifiers = scripts.Channels[ state.system.packName ]
    modifiers = modifiers and modifiers[ channel ] or default_modifiers

    -- interrupt_global=1 on the channel's line: any line above it in the whole priority (the walk stops at the channel's
    -- own line) may break the channel, at once (Hekili 09cfecf33's meaning). SimC's flag widens interrupt / interrupt_if
    -- to the whole priority, which Hekili's already are: beside an interrupt_if (any) or an interrupt that holds, it
    -- defers to their checks below; alone or beside interrupt=0 it breaks the channel itself.
    if channel ~= ability and modifiers.interrupt_global then
        local act = state.this_action
        state.this_action = channel
        local val = state.safebool( modifiers.interrupt_global() ) and not modifiers.interrupt_if
        if val and modifiers.interrupt then
            local holds, raised = modifiers.interrupt()
            val = not ( raised or state.safebool( holds ) ) -- one that raises never breaks the channel
        end
        state.this_action = act
        if val then
            if self.ActiveDebug then self:Debug( "CC: %s's interrupt_global is true; break it.", channel ) end
            return true
        end
    end

    local tick_time = a.tick_time or aura and aura.tick_time
    if not tick_time or tick_time <= 0 then -- a divisor below (the client raises on x/0)
        if self.ActiveDebug then self:Debug( "CC: No aura / no aura.tick_time to forecast channel breaktimes; don't break it." ) end
        return false
    end
    local remains = state.channel_remains

    local act = state.this_action
    state.this_action = channel

    local gcd = state.cooldown.global_cooldown.ready

    local last_tick = state.buff.casting.duration % tick_time
    if last_tick == 0 then last_tick = tick_time end
    last_tick = remains <= last_tick

    if ability == nil or channel == ability then

        if modifiers.early_chain_if and modifiers.early_chain_if() then
            local timing = last_tick or ( state.query_time - state.buff.casting.applied ) % tick_time < 0.25

            if self.ActiveDebug then self:Debug( "CC: Early Chain - GCD: %s, Timing: %s", tostringall( gcd, timing ) ) end
            if gcd and timing then
                state.this_action = act
                return true
            end
        end

        if modifiers.chain and modifiers.chain() then
            local timing = last_tick
            if self.ActiveDebug then self:Debug( "CC: Chain - GCD: %s, Timing: %s", tostringall( gcd, timing ) ) end
            if gcd and timing then
                state.this_action = act
                return true
            end
        end
    end

    if channel ~= ability then
        -- We are concerned with chain and early_chain_if.

        -- FIXME
        -- Why are some conditions not correctly making it to/through here? Example: "!talent.entropic_rift" on shadowpriest void_torrent cancel
        if modifiers.interrupt_if then
            local imm = modifiers.interrupt_immediate and modifiers.interrupt_immediate() and modifiers.interrupt_if()
            local due = imm or channelCut( modifiers, tick_time )
            if self.ActiveDebug then self:Debug( "CC: Interrupt_If - Imm: %s, Due: %s.", tostringall( imm, due ) ) end
            if due then
                state.this_action = act
                return true
            end
        end

        if modifiers.interrupt and modifiers.interrupt() then
            local timing = last_tick or ( state.query_time - state.buff.casting.applied ) % tick_time < 0.25
            if self.ActiveDebug then self:Debug( "CC: Interrupt - GCD: %s, Timing: %s.", tostringall( gcd, timing ) ) end
            if gcd and timing then
                state.this_action = act
                return true
            end
        end
    end

    if self.ActiveDebug then self:Debug( "CC: No conditions met to chain/interrupt channel." ) end
    state.this_action = act
    return false
end


do
    local caches = ns.SpellCaches -- State.lua's per-prediction memos of IsKnown and IsDisabled

    function Hekili:IsSpellKnown( spell )
        return state:IsKnown( spell )
    end


    function Hekili:IsSpellEnabled( spell )
        local ability = class.abilities[ spell ]
        if not ability then return false, "ability not in class table" end

        if ability.id > -100 and ability.id < 0 then
            return true, "internal function"
        end

        local disabled, reason = state:IsDisabled( spell )
        return not disabled, reason
    end


    function Hekili:ResetSpellCaches()
        twipe( caches.known )
        twipe( caches.knownReason )
        twipe( caches.disabled )
        twipe( caches.disabledReason )
        twipe( caches.disabledStrict )
        twipe( caches.disabledStrictReason )
    end
end


local Timer = {
    start = 0,
    n = {},
    v = {},

    Reset = function( self )
        if not Hekili.ActiveDebug then return end

        twipe( self.n )
        twipe( self.v )

        self.start = debugprofilestop()
        self.n[1] = "Start"
        self.v[1] = self.start
    end,

    Track = function( self, key )
        if not Hekili.ActiveDebug then return end
        tinsert( self.n, key )
        tinsert( self.v, debugprofilestop() )
    end,

    Output = function( self )
        if not Hekili.ActiveDebug then return "" end

        local o = ""

        for i = 2, #self.n do
            o = string.format( "%s:%s(%.2f)", o, self.n[i], ( self.v[i] - self.v[i-1] ) )
        end

        return o
    end,

    Total = function( self )
        if not Hekili.ActiveDebug then return "" end
        return string.format("%.2f", self.v[#self.v] - self.start )
    end,
}


do
    local function DoYield( self, msg, time, force )
        if not coroutine.running() then return end
        time = time or debugprofilestop()

        if self.maxFrameTime > 0 and time - self.activeFrameStart > self.maxFrameTime then
            coroutine.yield()
        end
    end

    local function FirstYield( self, msg, time )
        if Hekili.PLAYER_ENTERING_WORLD and not Hekili.LoadingScripts then
            self.Yield = DoYield
        end
    end

    Hekili.Yield = FirstYield
end


local invalidActionWarnings = {}
-- The item list an item verb walks (Events.lua buildUseItemsList: the worn, unscripted items): `use_items`'s, or, for an
-- engine verb declaring its own toggle, the list of the items on that toggle (TRK-3, L2193: the Defensives toggle's,
-- whose pack line carries the health threshold); nil for any other action.
local function itemList( action, ability )
    if action == "use_items" then return "items" end
    local own = ability and ability.id > -100 and ability.id < 0 and rawget( ability, "toggle" )
    return own and class.itemPack.lists[ own ] and own or nil
end

-- Forever: "in precombat" is a property of the walk, not of a list's name: true while the precombat list and every
-- list it calls (at any depth) is walked, so a called list ("Pre-pull: Move" as `pre_pull_move`) is filtered in combat
-- like precombat itself. Saved and restored around each list's walk. Pre-pull lines keep no schedule: each is a plain
-- line out of combat, its guard against recasting written into the line (tools/wowsims/apl.lua rule 1).
local inPrecombat = false

-- (windows design v6 §4.3) A window line changed the copy: every list's walk unwinds (like `stop`) and
-- GetNextPrediction walks again from the top with time unchanged. `slotRestarts`: the restarts in the current slot.
local walkRestart, slotRestarts = false, 0

-- (windows design v6 §4) An `open_window`/`close_window` line, in list order like `variable` (no icon): a command on the
-- pass's copy of the window (State.lua). A true open line opens a closed window, or restarts an open one by its
-- declared refresh rule; a true close line closes an open one. An open line whose condition fails now is rechecked
-- like any entry (its BuildRecheck times), so "true in t" opens the window at t and a later line reading it waits for
-- t (State.lua state.WindowRecheck). A line that changed the copy takes the slot's mark (it does nothing more in this
-- slot, State.lua WindowSlot) and returns true: the walk restarts from the top (GetNextPrediction). A change made at now
-- (offset and delay 0, not a recheck) in slot 1 of a display pass goes to the belief under the display's key (§5.1: an
-- APL window only; a Lua window follows its evaluator). Task 8b: R6 (the `>`/`>=` wrap branch of a decreasing clock,
-- Scripts.lua) is what times the weave's open; here the `<`/`<=` direction.
local OP_OPEN, OP_CLOSE = 1, 2 -- VS.WindowOp's codes (Game/State/Families/Windows.lua)

-- (L1205) pack -> window name -> true: the flapping-pair warning already given this session
local flapWarned = {}

-- (L1205, Fable L1286) Lines both closed and opened window `name` in one slot (a close_window line against an
-- open_window line, a strict sequence's chosen OPEN or a plain sequence's open line): warned once per pack and window,
-- the text by the window's kind; the message is built only then.
local function flapWarn( packName, name )
    local w = flapWarned[ packName ]
    if w and w[ name ] then return end
    if not w then
        w = {}
        flapWarned[ packName ] = w
    end
    w[ name ] = true
    local d = scripts.appliedWindows.byName[ name ]
    if d and d.seq and #d.steps == 0 then -- (L2445) sequenceLine: it never opens, so it never flaps
        Hekili:Error( "Priority '%s': sequence '%s' has no ability your class can use; its line is skipped.", tostring( packName ), tostring( name ) )
    elseif d and d.seq then
        Hekili:Error( "Priority '%s': sequence '%s' was closed by a close_window line and started again in the same recommendation; "
            .. "while both stay true it starts over in every recommendation and each one walks the priority again (windows restart). "
            .. "Add the opposite of the close_window condition to the sequence line's if=.", tostring( packName ), tostring( name ) )
    else
        Hekili:Error( "Priority '%s': window '%s' was opened and closed by lines in the same recommendation; every such "
            .. "recommendation walks the priority again (windows restart). Check the open_window and close_window conditions.",
            tostring( packName ), tostring( name ) )
    end
end

-- (windows design v6 §15) the snapshot's two rolling numbers per key: the operations and the opens sent in the last
-- 10 s, in one-second buckets, built for every key where the keys are applied (Scripts.lua ApplyWindows).
local OP_NAME = { "OPEN", "CLOSE", "STEP" }
local winCount = scripts.winCount

local function count10( key )
    local c = key and winCount[ key ]
    if not c then return 0, 0 end
    local now, ops, opens = math.floor( state.now ), 0, 0
    for b = 1, 10 do
        if c.sec[ b ] > now - 10 then ops, opens = ops + c.ops[ b ], opens + c.opens[ b ] end
    end
    return ops, opens
end

-- Every operation the core sends: to the belief under `key`, counted, and named in the debug log with the line that
-- sent it (`lineID`, the entry's "pack:list:n"; window `name`, never the key).
local function winSend( key, code, arg, name, lineID )
    ns.VirtualState.WindowOp( key, code, arg )
    local c = winCount[ key ] -- every sent key is an applied record's (State.lua WindowSendKey)
    if c then
        local sec = math.floor( state.now )
        local b = sec % 10 + 1
        if c.sec[ b ] ~= sec then c.sec[ b ], c.ops[ b ], c.opens[ b ] = sec, 0, 0 end
        c.ops[ b ] = c.ops[ b ] + 1
        if code == OP_OPEN then c.opens[ b ] = c.opens[ b ] + 1 end
    end
    if Hekili.ActiveDebug then
        Hekili:Debug( "Windows: sent %s %s%s (line %s).", OP_NAME[ code ], tostring( name ), arg and ( " " .. arg ) or "", tostring( lineID ) )
    end
end

-- (§15) The snapshot's Windows section of display `dispName` (debug only): its Sequences setting, then each window it
-- has, as seeded from the belief: up or closed, the step, an open sequence's effective options (mode=wait: the member
-- waited on) and the two rolling numbers.
local function windowsSection( dispName )
    local cw = scripts.appliedWindows
    Hekili:Debug( "Windows (%s): Sequences %s.", dispName, scripts.SequencesOn( dispName ) and "on" or "off" )
    for w = 1, state.WindowCount() do
        local name, present, up, step, nSteps = state.WindowRow( w )
        if present then
            local d = cw.byName[ name ]
            local ops, opens = count10( d and d.keys[ dispName ] )
            local opt = ""
            if up and d and d.seq then
                if d.strict then
                    opt = format( "; strict%s%s%s, step timeout %s", d.start_on_first and ", start_on_first" or "", d.allow_skip and ", allow_skip" or "",
                        d.hold_off_gcd and ", hold_off_gcd" or "", tostring( d.step_timeout or 4 ) )
                else
                    opt = format( "; mode=%s%s", tostring( d.mode ), d.mode == "wait" and d.steps[ step ] and ( ", waiting on " .. d.steps[ step ] ) or "" )
                end
            end
            Hekili:Debug( "  %s: %s%s%s; %d operations / 10 s, %d opens / 10 s.", name, up and "up" or "closed",
                up and nSteps > 0 and format( ", step %d of %d", step, nSteps ) or "", opt, ops, opens )
        end
    end
end

local function windowLine( self, scriptID, script, isOpen, debug, rWait, cap, packName )
    local name = state.args.window_name
    local verb = isOpen and "open_window" or "close_window"
    if state.WindowFired( scriptID ) then
        if debug then self:Debug( " - %s %s: already fired this slot.", verb, tostring( name ) ) end
        return false
    end
    local base = state.delay
    local pass = self:CheckStack() and scripts:CheckScript( scriptID )
    local atNow = pass and base == 0 and state.offset == 0

    if isOpen and not pass and script.Recheck then
        state.recheck( "open_window", script, Stack, Block )
        local times = state.recheckTimes
        for i = 1, #times do
            -- the same caps as a call_action_list's recheck: the forecast cap, the wait so far, the max delay
            if ( cap > 0 and times[ i ] > cap ) or times[ i ] > rWait or times[ i ] > state.delayMax then break end
            state.delay = base + times[ i ]
            if self:CheckStack() and scripts:CheckScript( scriptID ) then
                pass = true
                break
            end
        end
    end

    local changed = false
    if pass then
        if isOpen then changed = state.openWindow( name ) else changed = state.closeWindow( name ) end
    end
    local key = changed and atNow and state.WindowSendKey( name )
    if key then winSend( key, isOpen and OP_OPEN or OP_CLOSE, nil, name, scriptID ) end
    if changed then
        state.WindowFired( scriptID, true )
        -- (L1205) opened and closed by lines within one slot: the author's flapping pair, warned once per pack and window
        if state.WindowFlap( name, isOpen ) then flapWarn( packName, name ) end
    end

    if debug then
        self:Debug( " - %s %s: %s at +%.2f%s.", verb, tostring( name ), pass and "PASS" or "FAIL", state.delay,
            not pass and "" or not changed and ( isOpen and ", already open" or ", already closed" )
            or ( isOpen and ", opened" or ", closed" ) .. ( key and ", sent" or ", forecast only" ) .. ", restart" )
    end

    state.delay = base
    return changed
end

-- (windows design v6 §6) Sequences: their lines are engine work, not abilities. `seqStartStep`: the member a strict
-- start line walks (its `seqstart:` list, 0 otherwise); `holdOffOnly`: a strict hold walks the normal lists for the
-- lines in `holdPass` (window lines abort or start sequences, ruling 23) and, 1 (the default, ruling 29), use_off_gcd=1
-- off-GCD lines; 2 (hold_off_gcd=1) nothing else; 0 no hold.
local seqAction = { sequence = true, strict_sequence = true, restart_sequence = true }
local holdPass = { call_action_list = true, run_action_list = true, variable = true, open_window = true, close_window = true }
local seqStartStep, holdOffOnly = 0, 0
-- a mode=wait sequence ended its list's walk: cleared before each called list, read after it (§6: nothing below the line)
local seqHalt = false
local HOLD_LISTS = { "precombat", "default" }
local OP_STEP = 3

-- (§3.3, ruling 28) Member k of sequence d can be cast at the moment the player can next act (the GCD's end for an
-- on-GCD member, now for an off-GCD one): enabled, known, ready by then, usable and its own if= true then. The walk's
-- current entry (this_action, delay, scriptID, the near-cost marks) is kept.
-- `start` (ruling 36, §3.6): a strict start test without start_on_first; for a member after the first its ability's
-- `sequence_ignore` gates are skipped and its `sequence_ready`, when present, replaces the readiness (the time to
-- ready and the usable test), with `ready()` the gate-skipped normal test during the call. Enabled, known and the
-- member's own if= stay outside either.
local seqAt = 0 -- the moment readiness is judged for, read by ready()
local gateSet = { form = false, noform = false, buff = false, nobuff = false }

local function ready()
    state.delay = 0
    if state:TimeToReady() > seqAt + 0.01 then return false end
    state.delay = seqAt
    return state:IsUsable() and true or false
end

local function castable( self, d, k, start )
    local key = d.steps[ k ]
    local ability = key and class.abilities[ key ]
    if not ability then return false end
    local pa, pd, pid, pnc, pnp = state.this_action, state.delay, state.scriptID, state.nearCost, state.nearPre
    state.this_action, state.scriptID, state.delay = key, d.memberIDs[ k ], 0
    local ok = self:IsSpellEnabled( key ) and self:IsSpellKnown( key )
    if ok then
        seqAt = ability.gcd ~= "off" and state.cooldown.global_cooldown.remains or 0
        local later = start and k > 1
        local ig = later and ability.sequence_ignore
        if ig then
            gateSet.form, gateSet.noform, gateSet.buff, gateSet.nobuff = false, false, false, false
            for i = 1, #ig do gateSet[ ig[ i ] ] = true end
            state.gateSkip = gateSet
        end
        local custom = later and ability.sequence_ready
        if custom then
            state.ready = ready
            ok = custom() and true or false
            state.ready = false
        else -- ready()'s body inline: its one extra frame (depth 9 in the Update thread) grows that thread's call stack
            -- once, 640 B, the same total at 45 and 135 Updates; driver_alloc_spec would read it as bytes per Update
            state.delay = 0
            ok = state:TimeToReady() <= seqAt + 0.01
            if ok then
                state.delay = seqAt
                ok = state:IsUsable() and true or false
            end
        end
        state.gateSkip = false
        if ok then
            state.delay = seqAt
            ok = scripts:CheckScript( d.memberIDs[ k ] )
        end
    end
    state.this_action, state.delay, state.scriptID, state.nearCost, state.nearPre = pa, pd, pid, pnc, pnp
    return ok and true or false
end

-- A change to sequence d's copy at now goes to the belief under this display's key (slot 1 only, §5.1).
local function seqSend( d, code, arg, lineID )
    local key = state.offset == 0 and ( state.delay or 0 ) == 0 and state.WindowSendKey( d.name )
    if key then winSend( key, code, arg, d.name, lineID ) end
end

-- (§6) One sequence line at its list position. Returns the pick, and true when the walk must end below it (mode=wait
-- with a member due). A change to the copy takes the line's per-slot mark and restarts the walk (walkRestart).
local function sequenceLine( self, dispName, packName, entry, scriptID, slot, rAction, rWait, rDepth, caller, debug )
    local cw = scripts.appliedWindows
    state.delay = 0

    if entry.action == "restart_sequence" then
        local name = entry.window_name
        if name == nil or name == "" then name = "default" end
        local d = cw.byName[ name ]
        if not ( d and d.keys[ dispName ] ) or state.WindowFired( scriptID ) then return rAction, rWait, rDepth end
        local win = state.window[ name ]
        if win.up and win.step ~= 1 and self:CheckStack() and scripts:CheckScript( scriptID ) and state.WindowStep( name, 1 ) then
            seqSend( d, OP_STEP, 1, scriptID )
            state.WindowFired( scriptID, true )
            walkRestart = true
            if debug then self:Debug( " - restart_sequence %s: step 1, restart.", name ) end
        end
        return rAction, rWait, rDepth
    end

    local d = cw.seqByID[ scriptID ]
    if not d or not d.keys[ dispName ] then -- Sequences off in this display: the line does not exist here (§7)
        return rAction, rWait, rDepth
    end
    local name, win = d.name, state.window[ d.name ]
    if #d.steps == 0 then -- (L2445) a plain one would send a step and restart the walk in every update
        flapWarn( packName, name )
        return rAction, rWait, rDepth
    end

    if d.strict then
        if win.up then return rAction, rWait, rDepth end -- open: the hold walks it at the top of the slot
        if not ( self:CheckStack() and scripts:CheckScript( scriptID ) ) then return rAction, rWait, rDepth end
        -- the start test (§6, rulings 27, 28): every member (allow_skip: any member) can be cast; start_on_first tests the
        -- first only, its time within the queue window judged when the pick is final (Hekili.Update)
        local first, n, failed = 0, #d.steps, 0
        -- (§7, ruling 25) the start line skips the "toggle shown separately" test (sequences run in Primary and AOE only)
        state.seqBypass = 1
        if d.start_on_first then first = 1
        elseif d.allow_skip then -- the first shown is the first castable by normal readiness; else by the fields (ruling 36)
            for k = 1, n do
                if castable( self, d, k ) then first = k break end
            end
            if first == 0 then
                for k = 2, n do
                    if castable( self, d, k, true ) then first = k break end
                end
            end
        else
            first = 1
            for k = 1, n do
                if not castable( self, d, k, true ) then first, failed = 0, k break end
            end
        end
        if first == 0 then
            state.seqBypass = 0
            if debug then -- (§15 risk 18) the member the default test stopped at; allow_skip: none of them
                if failed > 0 then self:Debug( " - strict_sequence %s: the start test fails at step %d (%s).", name, failed, d.steps[ failed ] )
                else self:Debug( " - strict_sequence %s: the start test fails: no member can be cast.", name ) end
            end
            return rAction, rWait, rDepth
        end
        self:AddToStack( scriptID, d.startList, caller )
        seqStartStep = first
        rAction, rWait, rDepth = self:GetPredictionFromAPL( dispName, packName, d.startList, slot, rAction, rWait, rDepth, scriptID )
        seqStartStep, state.seqBypass = 0, 0
        self:PopStack()
        return rAction, rWait, rDepth
    end

    -- plain: an inactive line (if= false) shows and skips nothing (ruling 28)
    if not ( self:CheckStack() and scripts:CheckScript( scriptID ) ) then return rAction, rWait, rDepth end
    if not win.up then
        if not state.WindowFired( scriptID ) and state.openWindow( name ) then -- the generated open line (ruling 12)
            if state.WindowFlap( name, true ) then flapWarn( packName, name ) end
            seqSend( d, OP_OPEN, nil, scriptID )
            state.WindowFired( scriptID, true )
            walkRestart = true
            if debug then self:Debug( " - sequence %s: opened, restart.", name ) end
        end
        return rAction, rWait, rDepth
    end
    if win.done then return rAction, rWait, rDepth end -- parked (ruling 15)

    state.seqBypass = 1 -- (§7, ruling 9) up: its generated lines skip the separate test
    if d.mode == "skip" and not state.WindowFired( d.skipID ) then -- the generated skip line (ruling 28, SimC)
        local due, n = win.step, #d.steps
        if not castable( self, d, due ) then
            local to = n + 1
            for k = due + 1, n do
                if castable( self, d, k ) then to = k break end
            end
            if state.WindowStep( name, to ) then
                state.seqBypass = 0
                seqSend( d, OP_STEP, to, d.skipID )
                state.WindowFired( d.skipID, true )
                walkRestart = true
                if debug then self:Debug( " - sequence %s: step %d (%s) cannot be cast, step %d, restart.", name, due, d.steps[ due ], to ) end
                return rAction, rWait, rDepth
            end
        end
    end

    -- the member lines, under this line's condition (the stack)
    self:AddToStack( scriptID, d.hidden, caller )
    rAction, rWait, rDepth = self:GetPredictionFromAPL( dispName, packName, d.hidden, slot, rAction, rWait, rDepth, scriptID )
    state.seqBypass = 0
    self:PopStack()
    return rAction, rWait, rDepth, d.mode == "wait" -- SimC wait_on_ready: nothing below the line
end

-- (§6) The give-up of strict sequence d held in this display (its due member cannot be cast with the GCD ready:
-- CLOSE, which restarts the walk unheld, or with allow_skip a STEP to the next member that can), once per slot. Run
-- after the hold's walk of the normal lists, so a member's if= reads the variables those lines define.
local function giveUp( self, d )
    local name = d.name
    local win = state.window[ name ]
    state.delay = 0
    state.seqBypass = 1 -- the running steps' readiness through the bypass (§7): an off toggle still gives up
    if not state.WindowFired( d.giveID ) and state.cooldown.global_cooldown.remains == 0 and not castable( self, d, win.step ) then
        local to = 0
        if d.allow_skip then
            for k = win.step + 1, #d.steps do
                if castable( self, d, k ) then to = k break end
            end
        end
        state.WindowFired( d.giveID, true )
        local due = win.step
        if to > 0 then
            if state.WindowStep( name, to ) then -- a STEP restarts the walk like the CLOSE (§4.3): outside lines see it
                seqSend( d, OP_STEP, to, d.giveID )
                walkRestart = true
                if self.ActiveDebug then self:Debug( "strict_sequence %s: step %d (%s) cannot be cast; step %d, restart.", name, due, d.steps[ due ], to ) end
            end
        elseif state.closeWindow( name ) then
            seqSend( d, OP_CLOSE, nil, d.giveID )
            walkRestart = true
            if self.ActiveDebug then self:Debug( "strict_sequence %s: step %d (%s) cannot be cast; closed, restart.", name, due, d.steps[ due ] ) end
        end
    end
    state.seqBypass = 0
end

function Hekili:GetPredictionFromAPL( dispName, packName, listName, slot, action, wait, depth, caller )
    local specID = state.spec.id
    local spec = rawget( Hekili.Engine.settings.specs, specID )
    local module = class.specs[ specID ]

    packName = packName or spec and spec.package

    if not packName then return end

    local pack
    if ( packName == "UseItems" ) then pack = class.itemPack
    else pack = Hekili.Engine.settings.packs[ packName ] end

    local packInfo = scripts.PackInfo[ spec.package ]
    -- (windows design v6 §6) a sequence's generated list: never saved, always active (Scripts.lua HiddenLists)
    local hidden = scripts.HiddenLists[ packName ]
    hidden = hidden and hidden[ listName ]
    local list = hidden or pack.lists[ listName ]
    local scriptIDs = list and scripts.IDs[ list ] -- the entries' "pack:list:n" (Scripts.lua), built as the scripts loaded

    local debug = self.ActiveDebug

    local wasPrecombat = inPrecombat
    if listName == "precombat" then inPrecombat = true end
    local precombatFilter = inPrecombat and state.time > 0

    local rAction = action
    local rWait = wait or state.delayMax
    local rDepth = depth or 0

    local strict = false -- disabled for now.
    local force_channel = false
    local stop = false

    if debug then self:Debug( "Current recommendation was %s at +%.2fs.", action or "NO ACTION", wait or state.delayMax ) end

    if hidden or self:IsListActive( packName, listName ) then
        local actID = 1

        while actID <= #list do
            self:Yield( debug and ( "GetPrediction... " .. dispName .. "-" .. packName .. ":" .. actID ) or nil )

            if rWait < state.delayMax then state.delayMax = rWait end

            --[[ Watch this section, may impact usage of off-GCD abilities.
            if rWait <= state.cooldown.global_cooldown.remains and not state.spec.can_dual_cast then
                if debug then self:Debug( "The recommended action (%s) would be ready before the next GCD (%.2f < %.2f); exiting list (%s).", rAction, rWait, state.cooldown.global_cooldown.remains, listName ) end
                break

            else ]]
            if walkRestart then
                break

            elseif rWait <= EARLY_EXIT and not state.pickUnpaid then -- Forever: 0.2 s and a hair (EARLY_EXIT)
                if debug then self:Debug( "The recommended action (%s) is ready in less than 0.2s; exiting list (%s).", rAction, listName ) end
                break

            elseif state.delayMin > state.delayMax then
                if debug then self:Debug( "The current minimum delay (%.2f) is greater than the current maximum delay (%.2f). Exiting list (%s).", state.delayMin, state.delayMax, listName ) end
                break

            elseif rAction and not packInfo.hasOffGCD and rWait <= state.cooldown.global_cooldown.remains then -- and state.settings.gcdSync then
                if debug then self:Debug( "The recommended action (%s) is ready within the active GCD; exiting list (%s).", rAction, listName ) end
                break

            elseif stop then
                if debug then self:Debug( "The action list reached a stopping point; exiting list (%s).", listName ) end
                break

            end

            Timer:Reset()

            local entry = list[ actID ]

            if hidden and seqStartStep > 0 and actID ~= seqStartStep then -- luacheck: ignore 542 (a start list walks its one start member)
            elseif hidden or self:IsActionActive( packName, listName, actID ) then
                -- Check for commands before checking actual actions.
                local scriptID = scriptIDs and scriptIDs[ actID ] or ( packName .. ":" .. listName .. ":" .. actID )
                local action = entry.action

                state.this_action = action
                state.this_list = listName
                state.this_id = scriptID

                state.delay = nil

                local ability = class.abilities[ action ]

                if seqAction[ action ] then
                    -- (windows design v6 §6) a sequence line: its window's generated lines, run by the engine; nothing
                    -- while a strict sequence holds the walk (its members and window lines only)
                    if holdOffOnly == 0 then
                        local halt
                        rAction, rWait, rDepth, halt = sequenceLine( self, dispName, packName, entry, scriptID, slot, rAction, rWait, rDepth, caller, debug )
                        if halt then stop, seqHalt = true, true end
                    end

                elseif holdOffOnly > 0 and ability and not holdPass[ action ]
                    and not ( holdOffOnly == 1 and ( entry.use_off_gcd == 1 or state.itemsOffGCD ) and ability.gcd == "off" ) then
                    -- a strict hold (rulings 23, 29): outside the sequence only window lines and, by default, use_off_gcd=1 off-GCD lines
                    if debug then self:Debug( "[---] %s ( %s - %d ) held by a strict sequence; skipping...", action, listName, actID ) end

                elseif not ability then
                    if not invalidActionWarnings[ scriptID ] then
                        Hekili:Error( "Priority '%s' uses action '%s' ( %s - %d ) that is not found in the abilities table.", packName, action or "unknown", listName, actID )
                        invalidActionWarnings[ scriptID ] = true
                    end

                elseif state.whitelist and not state.whitelist[ action ] and ( ability.id < -99 or ability.id > 0 ) then
                    if debug then self:Debug( "[---] %s ( %s - %d) not castable while casting a spell; skipping...", action, listName, actID ) end

                elseif rWait <= state.cooldown.global_cooldown.remains and not state.spec.can_dual_cast and ability.gcd ~= "off" then
                    if debug then self:Debug( "Only off-GCD abilities would be usable before the currently selected ability; skipping..." ) end

                else
                    local entryReplaced = false

                    if action == "trinket1" then
                        if state.trinket.t1.usable and state.trinket.t1.ability then -- and not Hekili:IsItemScripted( state.trinket.t1.ability, true ) then
                            action = state.trinket.t1.ability
                            ability = class.abilities[ action ]
                            state.this_action = action
                            state.this_list = listName
                            entryReplaced = true
                        else
                            if debug then
                                self:Debug( "\nBypassing 'trinket1' action because %s.", state.trinket.t1.usable and state.trinket.t1.ability and ( state.trinket.t1.ability .. " is used elsewhere in this priority" ) or "the equipped trinket #1 is not usable" )
                            end
                            ability = nil
                        end
                    elseif action == "trinket2" then
                        if state.trinket.t2.usable and state.trinket.t2.ability then -- and not Hekili:IsItemScripted( state.trinket.t2.ability, true ) then
                            action = state.trinket.t2.ability
                            ability = class.abilities[ action ]
                            state.this_action = action
                            state.this_list = listName
                            entryReplaced = true
                        else
                            if debug then
                                self:Debug( "\nBypassing 'trinket2' action because %s.", state.trinket.t2.usable and state.trinket.t2.ability and ( state.trinket.t2.ability .. " is used elsewhere in this priority" ) or "the equipped trinket #2 is not usable" )
                            end
                            ability = nil
                        end
                    elseif action == "main_hand" and class.abilities[ action ].key ~= action and not Hekili:IsItemScripted( action, true ) then
                        action = class.abilities[ action ].key
                        ability = class.abilities[ action ]
                        state.this_action = action
                        state.this_list = listName
                        entryReplaced = true
                    elseif action == "potion" then
                        local usePotion = entry.potion or spec.potion
                        if not usePotion or not class.abilities[ usePotion ] then usePotion = class.specs[ specID ].options.potion end

                        if not usePotion or not class.abilities[ usePotion ] then
                            action = nil
                            ability = nil
                            state.this_action = "wait"
                            state.this_list = listName
                        else
                            action = class.abilities[ usePotion ].key
                            ability = class.abilities[ action ]
                            state.this_action = action
                            state.this_list = listName
                            entryReplaced = true
                        end
                    end

                    rDepth = rDepth + 1

                    local wait_time = state.delayMax or 15
                    local clash = 0
                    local near = false -- TimeToReady's near-cost mark for this entry (mana-regen plan, Task 4a)
                    local costHeld, queueFrom = false, 0 -- TimeToReady's: this entry's cost sets its wait; from when it can be queued
                    local pad = 0.05 -- how much sooner than the pick this entry must be ready to displace it

                    local enabled, enReason = self:IsSpellEnabled( action )
                    local known, reason

                    if enabled then
                        known, reason = self:IsSpellKnown( action )
                    end

                    local scriptID = scriptIDs and scriptIDs[ actID ] or ( packName .. ":" .. listName .. ":" .. actID )
                    state.scriptID = scriptID

                    if debug then
                        local d = ""
                        if entryReplaced then d = format( "\nSubstituting %s for %s action; it is otherwise not included in the priority.", action, entry.action ) end

                        if action == "call_action_list" or action == "run_action_list" then
                            d = d .. format( "\n%-4s %s ( %s - %d )", rDepth .. ".", ( action .. ":" .. ( state.args.list_name or "unknown" ) ), listName, actID )
                        elseif action == "cancel_buff" then
                            d = d .. format( "\n%-4s %s ( %s - %d )", rDepth .. ".", ( action .. ":" .. ( state.args.buff_name or "unknown" ) ), listName, actID )
                        elseif action == "cancel_action" then
                            d = d .. format( "\n%-4s %s ( %s - %d )", rDepth .. ".", ( action .. ":" .. ( state.args.action_name or "unknown" ) ), listName, actID )
                        else
                            d = d .. format( "\n%-4s %s ( %s - %d )", rDepth .. ".", action, listName, actID )
                        end

                        if not enabled then d = d .. " - ability disabled ( " .. ( enReason or "unknown" ) .. " )"
                        elseif not known then d = d .. " - " .. ( reason or "ability unknown" ) end

                        self:Debug( d )
                    end

                    Timer:Track( "Ability Known, Enabled" )

                    if ability and known and enabled then
                        local script = scripts:GetScript( scriptID )

                        wait_time = state:TimeToReady()
                        near = state.nearCost and state.nearPre
                        costHeld, queueFrom = state.costHeld, state.queueFrom
                        clash = state:ClashOffset( action ) -- the method form: a dot call passed no action and read 0

                        -- L2363: a spell, an item or a wait line (no other engine verb: a list, a variable or a window line below
                        -- is still read) must come ready before the pick can be queued
                        if rAction and state.pickLead > pad and ( ability.id > 0 or ability.id <= -100 or action == "wait" )
                            and not stillShown( dispName, action, wait_time ) then
                            pad = state.pickLead
                        end

                        state.delay = wait_time

                        if not script then
                            if debug then self:Debug( "There is no script ( " .. scriptID .. " ).  Skipping." ) end
                        elseif script.Error then
                            if debug then self:Debug( "The conditions for this entry contain an error.  Skipping." ) end
                        elseif wait_time > state.delayMax then
                            if debug then self:Debug( "The action is not ready ( %.2f ) before our maximum delay window ( %.2f ) for this query.", wait_time, state.delayMax ) end
                        elseif rAction and state.nearAction == rAction and wait_time >= state.nearHoldFrom - 0.05 then
                            -- Forever (mana-regen plan, Task 4a): the pick waits on its resource alone, and the belief's estimate
                            -- reaches its cost within EARLY_EXIT (State.lua TimeToReady, nearCost); a later entry does not displace
                            -- it for being ready sooner (the pick's wait stays the floor's: a countdown, never ready early). The
                            -- APL's order wins inside the belief's error. The window opens at the end of a running GCD (nearPre,
                            -- L628), so the hold covers only entries ready no sooner than the GCD's end.
                            if debug then self:Debug( "The current pick (%s at %.2f) is near its cost (the estimate reaches it within %.2f s); not displaced by %s at %.2f.", rAction, rWait, EARLY_EXIT, action, wait_time ) end
                        elseif rAction and ( rWait - state:ClashOffset( rAction ) ) - ( wait_time - clash ) <= pad then
                            if debug then self:Debug( "The action is not ready in time ( %.2f vs. %.2f [%s] ) [ Clash: %.2f vs. %.2f ] - padded by %.2fs.", wait_time, rWait, rAction or "NONE", clash, state:ClashOffset( rAction ), pad ) end
                        else
                            -- APL checks.
                            if precombatFilter and not ability.essential then
                                if debug then self:Debug( "We are already in-combat and this pre-combat action is not essential.  Skipping." ) end
                            else
                                Timer:Track("Post-TTR and Essential")
                                local items = itemList( action, ability )
                                if action == "call_action_list" or action == "run_action_list" or items then
                                    -- We handle these here to avoid early forking between starkly different APLs.
                                    -- L1902 caveat (b): a cycle an unusable swap line left set is not this line's (its
                                    -- target.time_to_die and debuff reads are the target's)
                                    state.ClearCycle()
                                    local aScriptPass = true
                                    local strict_if = false

                                    if scripts:CheckScript( scriptID, action, "strict_if" ) == false then
                                        aScriptPass = false
                                        strict_if = true
                                        strict = true
                                    end

                                    local ts = not strict and entry.strict ~= 1 and scripts:IsTimeSensitive( scriptID )

                                    if strict_if then
                                        if debug then self:Debug( "Strict Conditions [%s] for %s were not met.", entry.strict_if, action == "use_items" and "Use Items" or state.args.list_name or "this action list" ) end

                                    elseif not entry.criteria or entry.criteria == "" then
                                        if debug then self:Debug( "There is no criteria for %s.", action == "use_items" and "Use Items" or state.args.list_name or "this action list" ) end

                                    else
                                        aScriptPass = scripts:CheckScript( scriptID ) -- and self:CheckStack() -- we'll check the stack with the list's entries.

                                        if not aScriptPass and ts then
                                            -- Time-sensitive criteria, let's see if we have rechecks that would pass.
                                            state.recheck( action, script, Stack, Block )

                                            local cap_sec = spec.throttleForecastingTime or 0

                                            if #state.recheckTimes == 0 then
                                                if debug then self:Debug( "Time-sensitive Criteria FAIL at +%.2f with no valid rechecks - %s", state.offset, scripts:GetConditionsAndValues( scriptID ) ) end
                                                ts = false
                                            elseif cap_sec > 0 and state.recheckTimes[ 1 ] > cap_sec then
                                                if debug then self:Debug( "Time-sensitive Criteria FAIL at +%.2f with first rechecks exceeding preferred Maximum Forecasting Time ( %.2f > %.2f ) - %s", state.offset, state.recheckTimes[ 1 ], cap_sec, scripts:GetConditionsAndValues( scriptID ) ) end
                                                ts = false
                                            elseif state.recheckTimes[ 1 ] > rWait then
                                                if debug then self:Debug( "Time-sensitive Criteria FAIL at +%.2f with rechecks greater than wait time ( %.2f > %.2f ) - %s", state.offset, state.recheckTimes[ 1 ], rWait, scripts:GetConditionsAndValues( scriptID ) ) end
                                                ts = false
                                            elseif state.delayMax and state.recheckTimes[ 1 ] > state.delayMax then
                                                if debug then self:Debug( "Time-sensitive Criteria FAIL at +%.2f with rechecks outside of max delay ( %.2f > %.2f ) - %s", state.offset, state.recheckTimes[ 1 ], state.delayMax, scripts:GetConditionsAndValues( scriptID ) ) end
                                                ts = false
                                            end
                                        else
                                            if debug then
                                                self:Debug( "%sCriteria for %s %s at +%.2f - %s", ts and "Time-sensitive " or "", state.args.list_name or "???", ts and "deferred" or ( aScriptPass and "PASS" or "FAIL" ), state.offset, scripts:GetConditionsAndValues( scriptID ) )
                                            end
                                        end

                                        aScriptPass = ts or aScriptPass
                                    end

                                    if aScriptPass then
                                        if items then
                                            self:AddToStack( scriptID, items, caller )
                                            state.itemsOffGCD = entry.use_off_gcd == 1 -- the line's flag holds for the items it walks (L1960)
                                            rAction, rWait, rDepth = self:GetPredictionFromAPL( dispName, "UseItems", items, slot, rAction, rWait, rDepth, scriptID )
                                            state.itemsOffGCD = false
                                            if debug then self:Debug( "Returned from Use Items; current recommendation is %s (+%.2f).", rAction or "NO ACTION", rWait ) end
                                            self:PopStack()
                                        else
                                            local name = state.args.list_name

                                            if InUse[ name ] then
                                                if debug then self:Debug( "Action list (%s) was found, but would cause a loop.", name ) end

                                            elseif name and pack.lists[ name ] then
                                                if debug then self:Debug( "Action list (%s) was found.", name ) end
                                                self:AddToStack( scriptID, name, caller, not ts and action == "run_action_list" )

                                                seqHalt = false
                                                rAction, rWait, rDepth = self:GetPredictionFromAPL( dispName, packName, name, slot, rAction, rWait, rDepth, scriptID )
                                                if debug then self:Debug( "Returned from list (%s), current recommendation is %s (+%.2f).", name, rAction or "NO ACTION", rWait ) end
                                                -- (§6, SimC: the waiting line is every caller's pick) a mode=wait sequence in it stops this list too
                                                if seqHalt then stop = true end

                                                self:PopStack()

                                                -- REVISIT THIS:  IF A RUN_ACTION_LIST CALLER IS NOT TIME SENSITIVE, DON'T BOTHER LOOPING THROUGH IT IF ITS CONDITIONS DON'T PASS.
                                                -- if action == "run_action_list" and not ts then
                                                --    if debug then self:Debug( "This entry was not time-sensitive; exiting loop." ) end
                                                --    break
                                                -- end

                                            else
                                                if debug then self:Debug( "Action list (%s) not found.  Skipping.", name or "no name" ) end

                                            end
                                        end
                                    end

                                elseif action == "variable" then
                                    local name = state.args.var_name

                                    if class.variables[ name ] then
                                        if debug then self:Debug( " - variable.%s references a hardcoded variable and this entry will be ignored.", name ) end
                                    elseif packInfo and packInfo.pure and packInfo.pure[ name ] then
                                        -- CN25: a pure variable is read in place (State.lua), never registered
                                    elseif name ~= nil then
                                        state:RegisterVariable( name, scriptID, listName, Stack )
                                        if debug then self:Debug( " - variable.%s[%s] will check this script entry ( %s )", name, tostring( state.variable[ name ] ), scriptID ) end
                                    else
                                        if debug then self:Debug( " - variable name not provided, skipping." ) end
                                    end

                                elseif action == "open_window" or action == "close_window" then
                                    walkRestart = windowLine( self, scriptID, script, action == "open_window", debug, rWait, spec.throttleForecastingTime or 0, packName )

                                else
                                    -- Target Cycling.
                                    -- We have to determine *here* whether the ability would be used on the current target or a different target.
                                    -- other_target=1: another target only (a forced cycle, option D), never the current one.
                                    local other = state.args.other_target == 1
                                    if script.TargetIf then
                                        ns.TargetIf.Choose( script, other )
                                        if debug and state.cycleInfo.swap then self:Debug( " - another enemy meets the target condition; the current target %s.", other and "is not asked" or "does not" ) end
                                    elseif ( state.args.cycle_targets == 1 or other ) and state.settings.cycle and state.active_enemies > 1 then
                                        -- cycle_aura=X keys the swap on X; a keyed other_target line swaps only while the
                                        -- current target holds X (SetupCycle's unforced rule), never on the current one
                                        local key = state.args.cycle_aura
                                        state.SetupCycle( ability, nil, other and not key, key )

                                        if state.cycle_enemies == 1 then
                                            if debug then Hekili:Debug( "There is only 1 valid enemy for target cycling; canceling cycle." ) end
                                            state.ClearCycle()
                                        end
                                    else
                                        state.ClearCycle()
                                    end

                                    Timer:Track("Post Cycle")

                                    local usable, why = state:IsUsable()
                                    if other and not state.IsCycling( nil, true ) then usable, why = false, "another target only" end

                                    Timer:Track("Post Usable")

                                    if debug then
                                        if usable then
                                            local cost = state.action[ action ].cost
                                            local costType = state.action[ action ].cost_type

                                            if cost and cost > 0 then
                                                self:Debug( "The action (%s) is usable at (%.2f + %.2f) with cost of %d %s (have %d).", action, state.offset, state.delay, cost or 0, costType or "unknown", costType and state[ costType ] and state[ costType ].current or -1 )
                                            else
                                                self:Debug( "The action (%s) is usable at (%.2f + %.2f).", action, state.offset, state.delay )
                                            end
                                        else
                                            self:Debug( "The action (%s) is unusable at (%.2f + %.2f) because %s.", action, state.offset, state.delay, why or "IsUsable returned false" )
                                        end
                                    end


                                    if usable then
                                        local waitValue = max( 0, rWait - state:ClashOffset( rAction ) - ( pad - 0.05 ) ) -- the rechecks below stop here too (L2363)
                                        local readyFirst = state.delay - clash < waitValue

                                        if debug then self:Debug( " - the action is %sready before the current recommendation (at +%.2f vs. +%.2f).", readyFirst and "" or "NOT ", state.delay, waitValue ) end

                                        if readyFirst then
                                            local hasResources = true

                                            Timer:Track("Post Ready/Clash")

                                            if hasResources then
                                                local channelPass = not state.channeling or ( action ~= state.channel ) or self:CheckChannel( action, rWait )
                                                local aScriptPass = channelPass and self:CheckStack()

                                                Timer:Track("Post Stack")

                                                if not channelPass then
                                                    if debug then self:Debug( " - this entry cannot break the channeled spell." ) end
                                                    if action == state.channel then
                                                        stop = scripts:CheckScript( scriptID )
                                                        if stop then channelRecast() end
                                                    end

                                                elseif not aScriptPass then
                                                    if debug then self:Debug( " - this entry would not be reached at the current time via the current action list path (%.2f).", state.delay ) end

                                                else
                                                    if ( not entry.criteria or entry.criteria == '' ) and not script.TargetIf then
                                                        if debug then
                                                            self:Debug( " - this entry has no criteria to test." )
                                                            if not channelPass then self:Debug( "   - however, criteria not met to break current channeled spell." )  end
                                                        end
                                                    else
                                                        Timer:Track("Pre-Script")
                                                        aScriptPass = scripts:CheckScript( scriptID )
                                                        Timer:Track("Post-Script")

                                                        if debug then
                                                            self:Debug( " - this entry's criteria %s: %s", aScriptPass and "PASSES" or "FAILS", scripts:GetConditionsAndValues( scriptID ) )
                                                        end
                                                    end
                                                end

                                                if not aScriptPass then
                                                    Timer:Track( "Pre-Recheck" )
                                                    state.recheck( action, script, Stack, Block )
                                                    Timer:Track( "Post-Recheck Times" )

                                                    local cap_sec = spec.throttleForecastingTime or 0

                                                    if #state.recheckTimes == 0 then
                                                        if debug then self:Debug( "There were no recheck events to check." ) end
                                                    elseif cap_sec > 0 and #state.recheckTimes > 0 and state.recheckTimes[ 1 ] > cap_sec then
                                                        if debug then self:Debug( "Recheck timing ( %.2f ) exceeds preferred Maximum Forecasting Time ( %.2f )", state.recheckTimes[ 1 ], cap_sec ) end
                                                    else
                                                        local base_delay = state.delay
                                                        local cap_n = spec.throttleForecastingCount or 0

                                                        if debug then
                                                            self:Debug( "There are " .. #state.recheckTimes .. " recheck events." )
                                                            if cap_n > 0 and cap_n < #state.recheckTimes then self:Debug( " - the number of rechecks will be limited to preferred Maximum Forecasting Count ( %d > %d ).", #state.recheckTimes, cap_n ) end
                                                            self:Debug( "Times: " .. table.concat( state.recheckTimes, ", " ) )
                                                        end


                                                        local first_rechannel = 0

                                                        Timer:Track( "Pre-Recheck Loop" )

                                                        for i, step in pairs( state.recheckTimes ) do
                                                            Timer:Track( "Recheck Loop Start" )
                                                            local new_wait = base_delay + step

                                                            if cap_n > 0 and cap_n < i then
                                                                if debug then self:Debug( "Rechecking stopped at step #%d.  The number of rechecks exceeds the preferred Maximum Forecasting Count ( %d > %d ).", i - 1, #state.recheckTimes, cap_n ) end
                                                                break
                                                            elseif cap_sec > 0 and new_wait > cap_sec then
                                                                if debug then self:Debug( "Rechecking stopped at step #%d.  The recheck time ( %.2f ) exceeds the preferred Maximum Forecasting Time ( %.2f ).", i, new_wait, cap_sec ) end
                                                                break
                                                            elseif ( action ~= state.channel ) and waitValue <= base_delay + step + 0.05 then
                                                                if debug then self:Debug( "Rechecking stopped at step #%d.  The previously chosen ability is ready before this recheck would occur ( %.2f <= %.2f + 0.05 ).", i, waitValue, new_wait ) end
                                                                break
                                                            end

                                                            state.delay = new_wait

                                                            local usable, why = state:IsUsable()
                                                            if debug then
                                                                if not usable then
                                                                    self:Debug( "The action (%s) is no longer usable at (%.2f + %.2f) because %s.", action, state.offset, state.delay, why or "IsUsable returned false" )
                                                                    state.delay = base_delay
                                                                    break
                                                                end
                                                            end

                                                            Timer:Track("Recheck Post-Usable")

                                                            if self:CheckStack() then
                                                                Timer:Track("Recheck Post-Stack")

                                                                aScriptPass = scripts:CheckScript( scriptID )

                                                                Timer:Track("Recheck Post-Script")

                                                                channelPass = not state.channeling or ( action ~= state.channel ) or self:CheckChannel( action, rWait )

                                                                Timer:Track("Recheck Post-Channel")

                                                                if debug then
                                                                    self:Debug( "Recheck #%d ( +%.2f ) %s: %s", i, state.delay, aScriptPass and "MET" or "NOT MET", scripts:GetConditionsAndValues( scriptID ) )
                                                                    if not channelPass then self:Debug( " - however, criteria not met to break current channeled spell." ) end
                                                                end

                                                                aScriptPass = aScriptPass and channelPass
                                                            else
                                                                if debug then self:Debug( "Unable to recheck #%d at %.2f, as APL conditions would not pass.", i, state.delay ) end
                                                            end

                                                            Timer:Track("Recheck Loop End")

                                                            if aScriptPass then
                                                                if first_rechannel == 0 and state.channel and action == state.channel then
                                                                    first_rechannel = state.delay
                                                                    if debug then self:Debug( "This is the currently channeled spell; it would be rechanneled at this time, will check end of channel.  " .. state.channel_remains ) end
                                                                elseif first_rechannel > 0 and ( not state.channel or state.channel_remains < 0.05 ) then
                                                                    if debug then self:Debug( "Appears that the ability would be cast again at the end of the channel, stepping back to first rechannel point.  " .. state.channel_remains ) end
                                                                    state.delay = first_rechannel
                                                                    waitValue = first_rechannel
                                                                    break
                                                                else break end
                                                            else state.delay = base_delay end
                                                        end
                                                        Timer:Track("Post Recheck Loop")
                                                    end
                                                end

                                                Timer:Track("Post Recheck")

                                                if aScriptPass then
                                                    if action == "wait" then
                                                        local sec = state.args.sec or 0.5

                                                        if sec <= 0 then
                                                            if debug then self:Debug( "Invalid wait value ( %.2f ); skipping...", sec ) end
                                                        else
                                                            slot.scriptType = "simc"
                                                            slot.script = scriptID
                                                            slot.hook = caller

                                                            slot.display = dispName
                                                            slot.pack = packName
                                                            slot.list = listName
                                                            slot.listName = listName
                                                            slot.action = actID
                                                            slot.actionName = state.this_action
                                                            slot.actionID = ability.id

                                                            slot.caption = ability.caption or entry.caption
                                                            slot.texture = ability.texture
                                                            slot.indicator = ability.indicator
                                                            slot.focus = entry.focus
                                                            markPick( slot, script.Modifiers )

                                                            if ability.interrupt and state.buff.casting.up then
                                                                slot.interrupt = true
                                                                slot.castStart = state.buff.casting.applied
                                                            else
                                                                slot.interrupt = nil
                                                                slot.castStart = nil
                                                            end

                                                            slot.wait = state.delay
                                                            slot.waitSec = sec

                                                            slot.resource = state.GetResourceType( rAction )

                                                            rAction = state.this_action
                                                            rWait = state.delay
                                                            state.nearAction = ( near and state.delay <= wait_time ) and rAction or false -- a recheck that delayed it past its resource wait: not near
                                                            state.nearHoldFrom = near or 0 -- the hold covers later entries ready no sooner than the GCD's end (TimeToReady nearPre)
                                                            state.pickUnpaid = unpaid( costHeld and state.delay <= wait_time, near )
                                                            state.pickLead = state.delay <= wait_time and queueLead( rWait, queueFrom ) or 0 -- none for a pick its condition holds

                                                            state.selection_time = state.delay
                                                            state.selected_action = rAction

                                                            if debug then
                                                                self:Debug( "Action chosen:  %s at %.2f!", rAction, state.delay )
                                                            end
                                                        end

                                                    elseif action == "cancel_action" then
                                                        if state.args.action_name and state:IsChanneling( state.args.action_name ) then state.channel_breakable = true end

                                                    elseif action == "pool_resource" then
                                                        if state.args.for_next == 1 then
                                                            -- Pooling for the next entry in the list.
                                                            local next_entry  = list[ actID + 1 ]
                                                            local next_action = next_entry and next_entry.action
                                                            local next_id     = next_action and class.abilities[ next_action ] and class.abilities[ next_action ].id

                                                            local extra_amt   = state.args.extra_amount or 0

                                                            local next_known  = next_action and state:IsKnown( next_action )
                                                            local next_usable, next_why = next_action and state:IsUsable( next_action )
                                                            local next_cost   = next_action and state.action[ next_action ] and state.action[ next_action ].cost or 0
                                                            local next_res    = next_action and state.GetResourceType( next_action ) or class.primaryResource

                                                            if not next_entry then
                                                                if debug then self:Debug( "Attempted to Pool Resources for non-existent next entry in the APL.  Skipping." ) end
                                                            elseif not next_action or not next_id or next_id < 0 then
                                                                if debug then self:Debug( "Attempted to Pool Resources for invalid next entry in the APL.  Skipping." ) end
                                                            elseif not next_known then
                                                                if debug then self:Debug( "Attempted to Pool Resources for Next Entry ( %s ), but the next entry is not known.  Skipping.", next_action ) end
                                                            elseif not next_usable then
                                                                if debug then self:Debug( "Attempted to Pool Resources for Next Entry ( %s ), but the next entry is not usable because %s.  Skipping.", next_action, next_why or "of an unknown reason" ) end
                                                            elseif state.cooldown[ next_action ].remains > 0 then
                                                                if debug then self:Debug( "Attempted to Pool Resources for Next Entry ( %s ), but the next entry is on cooldown.  Skipping.", next_action ) end
                                                            elseif state[ next_res ].lo >= next_cost + extra_amt then -- the press gate: the believed floor (border batch 2)
                                                                if debug then self:Debug( "Attempted to Pool Resources for Next Entry ( %s ), but we already have all the resources needed ( %.2f > %.2f + %.2f ).  Skipping.", next_action, state[ next_res ].current, next_cost, extra_amt ) end
                                                            else
                                                                -- Oops.  We only want to wait if
                                                                local next_wait = state[ next_res ].timeToLo( next_cost + extra_amt )

                                                                if next_wait <= 0 then
                                                                    if debug then self:Debug( "Attempted to Pool Resources for Next Entry ( %s ), but there is no need to wait.  Skipping.", next_action ) end
                                                                elseif next_wait >= rWait then
                                                                    if debug then self:Debug( "The currently chosen action ( %s ) is ready at or before the next action ( %.2fs <= %.2fs ).  Skipping.", ( rAction or "???" ), rWait, next_wait ) end
                                                                elseif state.delayMax and next_wait >= state.delayMax then
                                                                    if debug then self:Debug( "Attempted to Pool Resources for Next Entry ( %s ), but we would exceed our time ceiling in %.2fs.  Skipping.", next_action, next_wait ) end
                                                                else
                                                                    -- Pad the wait value slightly, to make sure the resource is actually generated.
                                                                    next_wait = next_wait + 0.01
                                                                    state.offset = state.offset + next_wait

                                                                    state.this_action = next_action
                                                                    local nextID = packName .. ':' .. listName .. ':' .. ( actID + 1 )
                                                                    aScriptPass = ( not next_entry.criteria or next_entry.criteria == '' ) and not scripts:GetScript( nextID ).TargetIf or scripts:CheckScript( nextID )
                                                                    state.this_action = "pool_resource"

                                                                    if not aScriptPass then
                                                                        if debug then self:Debug( "Attempted to Pool Resources for Next Entry ( %s ), but its conditions would not be met.  Skipping.", next_action ) end
                                                                        state.offset = state.offset - next_wait
                                                                    else
                                                                        if debug then self:Debug( "Pooling Resources for Next Entry ( %s ), delaying by %.2f ( extra %d ).", next_action, next_wait, extra_amt ) end
                                                                        state.offset = state.offset - next_wait
                                                                        state.advance( next_wait )
                                                                    end
                                                                end
                                                            end

                                                        else
                                                            -- (reading D) the lines below wait while the condition holds
                                                            if poolLine( scriptID, listName ) then stop, seqHalt = true, true end
                                                            if debug then self:Debug( "Pooling: the lines below wait while this condition holds (from +%.2f%s).", state.delayMin, stop and "; held through the window, the walk stops here" or "" ) end
                                                        end

                                                    else
                                                        slot.scriptType = "simc"
                                                        slot.script = scriptID
                                                        slot.hook = caller

                                                        slot.display = dispName
                                                        slot.pack = packName
                                                        slot.list = listName
                                                        slot.listName = listName
                                                        slot.action = actID
                                                        slot.actionName = ability.key
                                                        slot.actionID = ability.id

                                                        slot.caption = ability.caption or entry.caption
                                                        slot.texture = ability.texture
                                                        slot.indicator = ability.indicator
                                                        slot.focus = entry.focus
                                                        markPick( slot, script.Modifiers )

                                                        if ability.interrupt and state.buff.casting.up then
                                                            slot.interrupt = true
                                                            slot.castStart = state.buff.casting.applied
                                                        else
                                                            slot.interrupt = nil
                                                            slot.castStart = nil
                                                        end

                                                        slot.wait = state.delay
                                                        slot.waitSec = nil

                                                        slot.resource = state.GetResourceType( rAction )

                                                        rAction = state.this_action
                                                        rWait = state.delay
                                                        state.nearAction = ( near and state.delay <= wait_time ) and rAction or false -- a recheck that delayed it past its resource wait: not near
                                                        state.nearHoldFrom = near or 0 -- the hold covers later entries ready no sooner than the GCD's end (TimeToReady nearPre)
                                                        state.pickUnpaid = unpaid( costHeld and state.delay <= wait_time, near )
                                                        state.pickLead = state.delay <= wait_time and queueLead( rWait, queueFrom ) or 0 -- none for a pick its condition holds

                                                        state.selection_time = state.delay
                                                        state.selected_action = rAction

                                                        if debug then
                                                            self:Debug( "Action chosen:  %s at %.2f!", rAction, state.delay )
                                                            self:Debug( "Texture shown:  %s", slot.texture )
                                                        end

                                                        if state.IsCycling( nil, true ) then
                                                            slot.indicator = "cycle"
                                                        elseif module and module.cycle then
                                                            slot.indicator = module.cycle()
                                                        end
                                                        Timer:Track( "Action Stored" )
                                                    end
                                                end

                                                state.ClearCycle()
                                            end
                                        end
                                    end

                                    if rWait == 0 or force_channel then break end
                                end
                            end
                        end
                    end

                    if debug and action ~= "call_action_list" and action ~= "run_action_list" and not itemList( action, ability ) then
                        self:Debug( "Time spent on this action:  %.2fms\nTimeData:%s-%s-%d:%s:x%d:%.2f%s", Timer:Total(), packName, listName, actID, action, #state.recheckTimes, Timer:Total(), Timer:Output() )
                    end
                end
            else
                if debug then self:Debug( "\nEntry #%d in list ( %s ) is not set or not enabled.  Skipping.", actID, listName ) end
            end

            actID = actID + 1

        end

        action = rAction
        wait = rWait
        depth = rDepth

    else
        if debug then self:Debug( "ListActive: N (%s-%s)", packName, listName ) end
    end

    if debug then self:Debug( "Exiting %s with recommendation of %s at +%.2fs.", listName or "UNKNOWN", action or "NO ACTION", wait or state.delayMax ) end


    inPrecombat = wasPrecombat
    return rAction, rWait, rDepth
end

Hekili:ProfileCPU( "GetPredictionFromAPL", Hekili.GetPredictionFromAPL )


-- One walk of the priority (precombat, then default) from a clean slate: GetNextPrediction below repeats it.
local function nextPrediction( self, dispName, packName, slot )
    local debug = self.ActiveDebug
    state.nearAction = false -- no pick yet (mana-regen plan, Task 4a)
    state.nearHoldFrom = 0
    state.pickUnpaid = false
    state.pickLead = 0

    -- This is the entry point for the prediction engine.
    -- Any cache-wiping should happen here.
    for i = #Stack, 1, -1 do tinsert( StackPool, tremove( Stack, i ) ) end
    for i = #Block, 1, -1 do tinsert( StackPool, tremove( Block, i ) ) end
    twipe( InUse )
    inPrecombat = false -- in case a walk was interrupted
    -- the sequence walk's flags too (a dropped thread, a raising sequence_ready handler)
    holdOffOnly, seqStartStep, state.seqBypass, state.gateSkip, state.itemsOffGCD = 0, 0, 0, false, false
    state.ready = false

    for k, v in pairs( listCache ) do tinsert( lcPool, v ); twipe( v ); listCache[ k ] = nil end
    for k, v in pairs( listValue ) do tinsert( lvPool, v ); twipe( v ); listValue[ k ] = nil end

    self:ResetSpellCaches()
    state:ResetVariables()

    local display = rawget( Hekili.Engine.settings.displays, dispName )
    local pack = rawget( Hekili.Engine.settings.packs, packName )

    if not pack then return end

    -- Forever: the forecast window, as GetPredictionFromAPL starts, so a pack with no (or an inactive) precombat list
    -- still runs its default list.
    local action, wait, depth = nil, state.delayMax, 0

    state.this_action = nil
    state.this_list = nil

    state.selection_time = nil
    state.selected_action = nil

    if self.ActiveDebug then
        self:Debug( "Checking if I'm casting ( %s ) and if it is a channel ( %s ).", state.buff.casting.up and "Yes" or "No", state.buff.casting.v3 == 1 and "Yes" or "No" )
        if state.buff.casting.up then
            if state.buff.casting.v3 == 1 then self:Debug( " - Is criteria met to break channel?  %s.", state.channel_breakable and "Yes" or "No" ) end
            self:Debug( " - Can I cast while casting/channeling?  %s.", state.spec.can_dual_cast and "Yes" or "No" )
        end
    end

    -- shortcut: the dual_cast whitelist also hides use_while_casting lines in a spec that declares dual_cast abilities
    -- (no Forever spec does); skip the whitelist for a pack whose PackInfo.hasWhileCasting is set when one appears
    if not state.channel_breakable and state.buff.casting.up and state.spec.can_dual_cast then
        self:Debug( "Whitelist of castable-while-casting spells applied [ %d, %.2f ]", state.buff.casting.v1, state.buff.casting.remains )
        state:SetWhitelist( state.spec.dual_cast )
    else
        self:Debug( "No whitelist." )
        state:SetWhitelist( nil )
    end

    -- (windows design v6 §6) a strict sequence up in this display holds the walk: the normal lists for window lines
    -- (ruling 23: a close line aborts it) and, by default, use_off_gcd=1 off-GCD lines (ruling 29); then its members
    local holdName = scripts.appliedWindows.nStrict > 0 and state.WindowHold()
    if holdName then
        local hold = scripts.appliedWindows.byName[ holdName ]
        if hold then
            -- the outside lines first (a ready off-GCD one is weaved ahead of the member), the give-up, then the members
            holdOffOnly = hold.hold_off_gcd and 2 or 1
            -- hold_off_gcd=1 takes window and variable lines only: none in the priority, nothing to walk (L1270)
            if holdOffOnly == 1 or scripts.appliedWindows.holdWalk then
                for _, listName in ipairs( HOLD_LISTS ) do
                    if pack.lists[ listName ] and wait > 0 and not walkRestart then
                        action, wait, depth = self:GetPredictionFromAPL( dispName, packName, listName, slot, action, wait, depth )
                    end
                end
            elseif debug then
                self:Debug( "strict_sequence %s: no window or variable line in the priority; the normal lists are not walked.", holdName )
            end
            holdOffOnly = 0
            if not walkRestart then giveUp( self, hold ) end
            if wait > 0 and not walkRestart then
                state.seqBypass = 1 -- the hidden list's lines skip the separate test while up (§7, ruling 9)
                action, wait, depth = self:GetPredictionFromAPL( dispName, packName, hold.hidden, slot, action, wait, depth )
                state.seqBypass = 0
            end
            state:SetWhitelist( nil )
            return action, wait, depth
        end
    end

    if pack.lists.precombat then
        local listName = "precombat"

        if debug then self:Debug( 1, "\nProcessing precombat action list [ %s - %s ].", packName, listName ); self:Debug( 2, "" ) end
        action, wait, depth = self:GetPredictionFromAPL( dispName, packName, "precombat", slot, action, wait, depth )
        if debug then self:Debug( 1, "\nCompleted precombat action list [ %s - %s ].", packName, listName ) end
    else
        if debug then
            if state.time > 0 then
                self:Debug( "Precombat APL not processed because combat time is %.2f.", state.time )
            end
        end
    end

    if pack.lists.default and wait > 0 then
        local listName = "default"

        if debug then self:Debug( 1, "\nProcessing default action list [ %s - %s ].", packName, listName ); self:Debug( 2, "" ) end
        action, wait, depth = self:GetPredictionFromAPL( dispName, packName, "default", slot, action, wait, depth )
        if debug then self:Debug( 1, "\nCompleted default action list [ %s - %s ].", packName, listName ) end
    end

    state:SetWhitelist( nil )
    if debug then self:Debug( "Recommendation is %s at %.2f + %.2f.", action or "NO ACTION", state.offset, wait ) end

    return action, wait, depth
end

-- (windows design v6 §4.3) After a window line changed the copy the walk starts again from the top, time unchanged:
-- the partial pick, the delay and its bounds, the stacks and the near-cost hold are dropped (nextPrediction's own
-- reset). No cap: every restart follows a line taking its per-slot mark, so a slot restarts at most once per window
-- line. Allocates nothing.
function Hekili:GetNextPrediction( dispName, packName, slot )
    local dMin, dMax, delay = state.delayMin, state.delayMax, state.delay
    walkRestart = false
    local action, wait, depth = nextPrediction( self, dispName, packName, slot )
    while walkRestart do
        walkRestart = false
        slotRestarts = slotRestarts + 1
        if self.ActiveDebug then self:Debug( "Window restart %d in this slot: walking again from the top.", slotRestarts ) end
        state.delayMin, state.delayMax, state.delay = dMin, dMax, delay
        action, wait, depth = nextPrediction( self, dispName, packName, slot )
    end
    return action, wait, depth
end

Hekili:ProfileCPU( "GetNextPrediction", Hekili.GetNextPrediction )


local pvpZones = {
    arena = true,
    pvp = true
}


function Hekili:GetDisplayByName( name )
    return rawget( Hekili.Engine.settings.displays, name ) and name or nil
end


local aoeDisplayRule = function( p )
    local spec = rawget( p.specs, state.spec.id )
    if not spec or not class.specs[ state.spec.id ] then return false end

    local mode = Hekili:GetToggleState( "mode" )

    if mode == "dual" then return true end
    if mode == "reactive" and ns.getNumberTargets() < ( spec.aoe or 3 ) then
        return false
    end

    return true
end

local displayRules = {
    Interrupts = { function( p ) return p.toggles.interrupts.value and p.toggles.interrupts.separate end, "Defensives" },
    Defensives = { function( p ) return p.toggles.defensives.value and p.toggles.defensives.separate end, "Cooldowns"  },
    Cooldowns  = { function( p ) return p.toggles.cooldowns.value  and p.toggles.cooldowns.separate  end, "Primary"    },
    Primary    = { function(   ) return true                                                         end, "AOE"        },
    AOE        = { aoeDisplayRule                                                                       , "Interrupts" },
}
local separateDisplays = { "Interrupts", "Defensives", "Cooldowns" } -- the displays that walk their own Forecast Period
local displayFilter = { Interrupts = "interrupts", Defensives = "defensives", Cooldowns = "cooldowns" } -- state.filter

-- (L1808, def-2 part 2 item 4) Whether the active pack has a line separate display `dispName` could show: an entry
-- whose ability's toggle (the player's per-ability choice first, as state:IsDisabled reads it) is the display's
-- filter, or that names the filter itself. An engine verb (an internal ability: the trinkets' verb picks its items at
-- run time) counts for Cooldowns, where those picks go by default, and for any toggle a player gave an item. A display
-- with none is not walked (Defensives and Interrupts are separate by default: each walk is a reset and a forecast).
-- Read every update, no cache: an options edit or a new priority counts at once. No allocation.
-- (def-2 review, CPU) A line `health.known` guards whole (Scripts.lua's NeedsHealth, the guard detector's sense) does
-- not count while the health is unread (its own term, state.health.known): no reading, no Defensives walk.
-- (INT-1, CPU) Likewise a line `target.casting` guards whole (NeedsCast) while the target casts nothing the client said
-- can be interrupted (the facade's answer, the one debuff.casting reads): no such cast, no Interrupts walk.
local UnitCastingInfo, UnitChannelInfo = Facade.UnitCastingInfo, Facade.UnitChannelInfo
local function kickable()
    local name, _, _, _, _, _, _, notInterruptible = UnitCastingInfo( "target" )
    if name then return not notInterruptible end
    name, _, _, _, _, _, notInterruptible = UnitChannelInfo( "target" )
    return name ~= nil and not notInterruptible
end

local function canPass( list, i )
    local ids = scripts.IDs[ list ]
    local script = ids and scripts.DB[ ids[ i ] ]
    if not script then return true end
    return ( not script.NeedsHealth or state.health.known ) and ( not script.NeedsCast or kickable() )
end

local function packHasLine( dispName, pack, spec, settings )
    local filter = displayFilter[ dispName ]
    if not filter then return true end
    local abilities, items = spec.abilities, spec.items
    for _, list in pairs( pack.lists ) do
        for i = 1, #list do
            local entry = list[ i ]
            local action = entry.enabled ~= false and entry.action -- (def-2 review Minor 7) a line switched off: none
            local ability = action and class.abilities[ action ]
            if ability and ability.id > -100 and ability.id < 0 then -- an engine verb (IsDisabled's "internal function")
                -- a verb's own toggle (TRK-3: use_defensive_items's Defensives) counts for that display alone, its
                -- health guard included; any other verb for Cooldowns
                local own = rawget( ability, "toggle" )
                if filter == ( own or "cooldowns" ) and ( not own or canPass( list, i ) ) then return true end
                for _, o in pairs( items ) do
                    if o.toggle == filter then return true end
                end
            elseif ability then
                -- an item ability by its declaration, not its `item` value (a best-in-bags function: bag reads)
                local funcs = rawget( ability, "funcs" )
                local isItem = rawget( ability, "item" ) or funcs and funcs.item
                local option = isItem and items[ ability.key ] or abilities[ ability.key ]
                local toggle = option and option.toggle
                if not toggle or toggle == "default" then toggle = ability.toggle end
                local tt = ( toggle == "potion" or toggle == "minor_cooldowns" ) and settings.toggles[ toggle ]
                if tt and tt.separate and not tt.value then toggle = "cooldowns" end
                if ( toggle == filter or ability[ filter ] ) and not ( option and option.disabled ) -- the player's disable
                    and canPass( list, i ) then return true end
            end
        end
    end
    return false
end

-- Alternatives under resource uncertainty (display styles plan, Task 3c), for a display a subscriber asked them of
-- (needs.alts): after the slot loop, so the main records never depend on them, records 1 and 2 each get the picks the
-- APL makes on a fresh reset with the record's gating resource pinned at the belief's low, then high bound, advanced
-- to the record's time. A pick other than the record's own goes into rec.alts (preallocated in Output.lua), sorted by
-- APL entry. Skipped when the band does not straddle the record's cost. shortcut: record 2's pass does not replay
-- record 1's cast first, so an alternative of record 2 can repeat record 1; replay it if the Timeline needs it.
local altProbe = {} -- GetNextPrediction's slot for a bound pass: one table, its fields overwritten by every pick
local altMax = { 0, 0 } -- the main loop's forecast window (defaultMax) at records 1 and 2

-- A pick's icon: an item's, else the spec's per-ability override, else the APL's, the ability's or the spell's.
local function pickTexture( action, ability, texture, abilityOpts )
    if ability.item then
        return texture or ability.texture or ( select( 5, GetItemInfoInstant( ability.item ) ) )
    end
    local override = abilityOpts and rawget( abilityOpts, action )
    return override and override.icon or texture or ability.texture or GetSpellTexture( ability.id )
end

local function altPick( dispName, packName, rec, i, bound, value, maxTime, abilityOpts )
    state.reset( dispName )
    local rt = rec.resource_type
    local res = state[ rt ]
    local keep, keepLo, keepHi = res.actual, res.actual_lo, res.actual_hi
    res.actual, res.actual_lo, res.actual_hi = value, value, value -- the band's streams pinned too: the pass is at the bound
    state.forecastResources( rt )
    -- the reset may already have advanced (to the end of a cast in progress): only the rest of the way
    local dt = rec.time - state.offset
    if dt > 0 then state.advance( dt ) end

    altProbe.index, state.index = i, i
    state.WindowSlot( false ) -- the probe's lines act on its copy only: nothing sent (windows design v6 §5.1)
    state.delay = 0
    state:SetConstraint( 0, maxTime )
    local action = Hekili:GetNextPrediction( dispName, packName, altProbe )

    -- unpinned: a following display's partial reset (no offset) keeps the resource it finds
    res.actual, res.actual_lo, res.actual_hi = keep, keepLo, keepHi
    state.forecastResources( rt )

    if not action or action == "wait" or action == rec.actionName then return end
    local alts = rec.alts
    if alts.n > 0 and alts[ alts.n ].actionName == action then return end -- hi picked what lo did: one entry
    local n = alts.n + 1
    local e = alts[ n ]
    e.actionName, e.actionID, e.action, e.list, e.bound = action, altProbe.actionID, altProbe.action, altProbe.list, bound
    e.texture = pickTexture( action, class.abilities[ action ], altProbe.texture, abilityOpts )
    alts.n = n
end

-- Returns true when a pass ran (the sim state is then the last pass's, not the main loop's).
local function altPasses( dispName, packName, Queue, numFilled, abilityOpts )
    local ran = false
    for i = 1, numFilled < 2 and numFilled or 2 do
        local rec = Queue[ i ]
        local rt, cost = rec.resource_type, rec.cost
        local resource = rt and class.resources[ rt ]
        if resource and cost > 0 then
            -- the band as the facade answers it (border batch 2): slots 2-3, the floor the press gates read and the ceiling
            local _, lo, hi = UnitPower( "player", resource.type )
            if lo and hi and lo < cost and hi >= cost then
                ran = true
                altPick( dispName, packName, rec, i, "lo", lo, altMax[ i ], abilityOpts )
                altPick( dispName, packName, rec, i, "hi", hi, altMax[ i ], abilityOpts )
                local alts = rec.alts
                if alts.n == 2 and alts[ 1 ].action > alts[ 2 ].action then
                    alts[ 1 ], alts[ 2 ] = alts[ 2 ], alts[ 1 ]
                end
            end
        end
    end
    return ran
end

local lastSnapshot = {}

function Hekili.Update()
    if not Hekili:ScriptsLoaded() then
        Hekili:LoadScripts()
        return
    end

    if not Hekili:IsValidSpec() then
        return
    end

    local settings = Hekili.Engine.settings

    local specID = state.spec.id
    if not specID then return end

    local spec = rawget( settings.specs, specID )
    if not spec then return end

    local packName = spec.package
    if not packName then return end

    local pack = rawget( settings.packs, packName )
    if not pack then return end

    -- (windows design v6 §9) the active pack (or its scripts) changed: its APL windows go to the belief (a new
    -- generation, applied out of combat) and the core's copy. A table identity test per update: no allocation.
    if ( scripts.Windows[ packName ] or scripts.NoWindows ) ~= scripts.appliedWindows then
        scripts:ApplyWindows( packName )
        state:BuildWindows()
    end
    -- (bands integration design 3.3) and its harvested thresholds: a string compare per update
    if packName ~= scripts.appliedBands then scripts:ApplyBands( packName ) end

    -- VirtualState: fold what was observed since the last cycle and apply our casts through the spec, after the guards
    -- above and before any reset (docs/superpowers/specs/2026-10-14-hekili-virtualstate-design.md §5.1).
    ns.VirtualState.Drain( GetTime() )
    -- (BEAR-HEALTH-112) this update's first reset is full: a separate display walked before Primary, or with Primary
    -- hidden, reads the health and pools just drained, not the last full reset's.
    state.fullNext = true

    local debug = Hekili.ActiveDebug

    local numTargets = Hekili:GetNumTargets( true )

    if ns.TargetIf.on then ns.TargetIf.Update() end -- the other enemies' facts, for a priority that asks

    -- The engine's status record: published only when one of its fields changed.
    local status = Displays.status
    local combat = state.combat > 0
    if status.combatStart ~= state.combat or status.numTargets ~= numTargets or status.specID ~= specID or status.packName ~= packName or status.specKey ~= state.spec.key then
        status.combat, status.combatStart, status.numTargets, status.specID, status.specKey, status.packName = combat, state.combat, numTargets, specID, state.spec.key, packName
        status.specName = state.spec.name
        Output.Publish( "status", 1 )
    end

    -- E-D6: the resource forecast's horizon, the longest window a display in use walks: the global forecast window
    -- (Primary, AOE), or a separate display's Forecast Period (it reuses this update's first reset's forecast). No allocation.
    local horizon = settings.performance.forecastWindow or 15
    for i = 1, #separateDisplays do
        local name = separateDisplays[ i ]
        local d = rawget( settings.displays, name )
        if d and Output.Wanted( name ) and displayRules[ name ][ 1 ]( settings ) and packHasLine( name, pack, spec, settings ) then
            local p = d.forecastPeriod or 15
            if p > horizon then horizon = p end
        end
    end
    state.forecastHorizon = horizon

    local snaps

    local dispName = "Interrupts"
    state.display = dispName

    for round = 1, 5 do
        local rule, nextDisplay = unpack( displayRules[ dispName ] )
        local display = rawget( settings.displays, dispName )

        if debug and lastSnapshot[ dispName ] and GetTime() - lastSnapshot[ dispName ] < 0.5 then
            -- Disable snapshotting to prevent loops with errors.
            Hekili.ActiveDebug = false
            debug = false
        end

        if debug then
            Hekili:SetupDebug( dispName )
            lastSnapshot[ dispName ] = GetTime()
            Hekili:Debug( "*** START OF NEW DISPLAY: %s ***", dispName )
        end

        local wanted = Output.Wanted( dispName )
        local out = Displays[ dispName ]

        if wanted and rule( settings ) and packHasLine( dispName, pack, spec, settings ) then
            -- Only the scratch set is written until Publish: every yield below leaves out.recs the last complete set.
            local Queue = Output.Begin( dispName )
            local numFilled = 0

            for i = #Stack, 1, -1 do tinsert( StackPool, tremove( Stack, i ) ) end
            for i = #Block, 1, -1 do tinsert( StackPool, tremove( Block, i ) ) end

            state.system.packName = packName -- before the reset: it reads the pack's info (use_while_casting)
            state.reset( dispName )

            -- Clear the stack in case we interrupted ourselves.
            wipe( InUse )

            state.system.specID   = specID
            state.system.specInfo = spec
            state.system.packInfo = pack
            state.system.display  = dispName
            state.system.dispInfo = display

            local actualStartTime = debugprofilestop()

            local numRecs = display.numIcons or 3
            -- Fix 34: off-GCD picks at 0.00 can fill every icon and hide the on-GCD plan, so records continue past
            -- numIcons (at most 2 more) until they hold two on-GCD picks (the one after an on-GCD record 1 too, as in
            -- the owner's Fury snapshot); a one-icon display (Interrupts, Defensives) asks for one pick.
            local maxRecs, onGcd = numRecs > 1 and numRecs + 2 or numRecs, 0
            local abilityOpts = Hekili:GetActiveSpecOption( "abilities" )

            if debug then Hekili:Debug( "Combat Timer: %.2f", state.time ); windowsSection( dispName ) end

            for i = 1, maxRecs do
                local chosen_depth = 0

                local slot = Queue[ i ]
                slot.index = i
                state.index = i
                state.WindowSlot( i == 1 ) -- the per-slot marks cleared; slot 1 sends its changes at now (windows design v6 §4.3, §5.1)
                slotRestarts = 0

                if debug then Hekili:Debug( 0, "\nRECOMMENDATION #%d ( Offset: %.2f, GCD: %.2f, %s: %.2f ).\n", i, state.offset, state.cooldown.global_cooldown.remains, ( state.buff.casting.v3 == 1 and "Channeling" or "Casting" ), state.buff.casting.remains ) end

                local action, wait, depth
                local isMain = ( dispName == "Primary" or dispName == "AOE" )
                -- Forever E9: Primary and AOE use the global forecast window (Options, Performance); other displays their Forecast Period.
                local defaultMax = state.ForecastWindow( isMain and ( Hekili.Engine.settings.performance.forecastWindow or 15 ) or ( display.forecastPeriod or 15 ) )
                if i <= 2 then altMax[ i ] = defaultMax end

                state.delay = 0
                state:SetConstraint( 0, defaultMax )

                local hadProj = false

                local events = state:GetQueue()

                if debug and not isMain and #events > 0 then
                    Hekili:Debug( 1, "Ignoring %d events for [ %s ] display.", #events, dispName )
                end

                if isMain and #events > 0 then
                    if debug then Hekili:Debug( 1, "There are %d queued events to review.", #events ) end

                    local event = events[ 1 ]
                    local n = 1
                    local lastEvent = nil

                    while( event ) do
                        local eStart

                        if event == lastEvent then
                            lastEvent = event
                            -- We failed to process an event via advance; let's remove it.
                        end

                        if debug then
                            eStart = debugprofilestop()

                            local resources

                            for k in orderedPairs( class.resources ) do
                                resources = ( resources and ( resources .. ", " ) or "" ) .. string.format( "%s[ %.2f / %.2f ]", k, state[ k ].current, state[ k ].max )
                            end
                            Hekili:Debug( 1, "Resources: %s\n", resources )

                            if state.channeling then
                                Hekili:Debug( 1, "Currently channeling ( %s ) until ( %.2f ).\n", state.channel, state.channel_remains )
                            end
                        end

                        ns.callHook( "step" )

                        local t = event.time - state.now - state.offset

                        if t < 0 then
                            -- overdue: handled at its own time, as state.advance does (upstream's `- t` ran it |t| in the future)
                            state.offset = state.offset + t
                            if debug then Hekili:Debug( 1, "Finishing queued event #%d ( %s of %s ) due at %.2f because the event should've already occurred.\n", n, event.type, event.action, t ) end
                            state:HandleEvent( event )
                            state.offset = state.offset - t
                            event = events[ 1 ]
                        else
                            --[[
                                Okay, new paradigm.  We're checking whether we should break channeled spells before we worry about casting while casting.
                                Are we channeling?
                                    a.  If yes, check whether conditions are met to break the channel.
                                        i.  If yes, allow the channel to be broken by anything but the channeled spell itself.
                                            If we get a condition-pass for the channeled spell, stop seeking recommendations and move on.
                                        ii. If no, move on to checking whether we can cast while casting (old code).
                                    b.  If no, move on to checking whether we can cast while casting (old code).
                                ]]

                            local channeling, shouldBreak = state:IsChanneling(), false
                            cutRecast = false -- set by this iteration's walk only (one left by a walk outside the loop is stale)

                            if channeling then
                                if debug then Hekili:Debug( "We are channeling, checking if we should break the channel..." ) end
                                gcdStop = 0
                                shouldBreak = Hekili:CheckChannel( nil, 0 )
                                state.channel_breakable = shouldBreak
                            else
                                state.channel_breakable = false
                            end

                            local casting, shouldCheck = state:IsCasting(), false

                            if ( casting or ( channeling and not shouldBreak ) ) and state.spec.can_dual_cast then
                                shouldCheck = false

                                for spell in pairs( state.spec.dual_cast ) do
                                    if debug then Hekili:Debug( "CWC: %s | %s | %s | %s | %.2f | %s | %.2f | %.2f", spell, tostring( state:IsKnown( spell ) ), tostring( state:IsUsable( spell ) ), tostring( class.abilities[ spell ].dual_cast ), state:TimeToReady( spell ), tostring( state:TimeToReady( spell ) <= t ), state.offset, state.delay ) end
                                    if class.abilities[ spell ].dual_cast and state:IsKnown( spell ) and state:IsUsable( spell ) and state:TimeToReady( spell ) <= t then
                                        shouldCheck = true
                                        break
                                    end
                                end
                            end

                            -- use_while_casting lines may go during the cast: walk before the event (the others wait it out)
                            if ( casting or ( channeling and not shouldBreak ) ) and not shouldCheck then
                                local info = scripts.PackInfo[ packName ]
                                shouldCheck = info and info.hasWhileCasting or false
                            end


                            local overrideIndex, overrideAction, overrideType, overrideTime

                            if channeling and ( shouldBreak or shouldCheck ) and event.type == "CHANNEL_TICK" then

                                local eventAbility = class.abilities[ event.action ]
                                if eventAbility and not eventAbility.tick then
                                    -- The ability doesn't actually do anything at any tick times, so let's use the time of the next non-channel tick event instead.
                                    for i = 1, #events do
                                        local e = events[ i ]

                                        if e.type ~= "CHANNEL_TICK" then
                                            overrideIndex = i
                                            overrideAction = e.action
                                            overrideType = e.type
                                            overrideTime = e.time - state.now - state.offset
                                            if debug then Hekili:Debug( "As %s's channel has no tick function, we will check between now and %s's %s event in %.2f seconds.", event.action, overrideAction, overrideType, overrideTime ) end
                                            break
                                        end
                                    end
                                end
                            end

                            if ( casting or channeling ) and not shouldBreak and not shouldCheck then
                                if debug then Hekili:Debug( 1, "Finishing queued event #%d ( %s of %s ) due at %.2f as player is casting and castable spells are not ready.\nCasting: %s, Channeling: %s, Break: %s, Check: %s", n, event.type, event.action, t, casting and "Yes" or "No", channeling and "Yes" or "No", shouldBreak and "Yes" or "No", shouldCheck and "Yes" or "No" ) end
                                if t >= 0 then
                                    -- a channel cut is read at the GCD's end too (channelCut): stop there first
                                    state.advance( channeling and gcdStop > 0 and gcdStop < t and gcdStop or t )

                                    if debug then -- the one resources line built with debug off (gap CD: 150-200 B per update on mana packs)
                                        local resources

                                        for k in orderedPairs( class.resources ) do
                                            resources = ( resources and ( resources .. ", " ) or "" ) .. string.format( "%s[ %.2f / %.2f ]", k, state[ k ].current, state[ k ].max )
                                        end
                                        Hekili:Debug( 1, "Resources: %s\n", resources )
                                    end
                                end
                                event = events[ 1 ]
                            else
                                state:SetConstraint( 0, ( overrideTime or t ) - 0.01 )

                                hadProj = true

                                if debug then Hekili:Debug( 1, "Queued event #%d (%s %s) due at %.2f; checking pre-event recommendations.\n", overrideIndex or n, overrideAction or event.action, overrideType or event.type, overrideTime or t ) end

                                if casting or channeling then
                                    state:ApplyCastingAuraFromQueue()
                                    if debug then Hekili:Debug( 2, "Player is casting for %.2f seconds.  %s.", state.buff.casting.remains, shouldBreak and "We can break the channel" or "Only spells castable while casting will be used" ) end
                                else
                                    state.removeBuff( "casting" )
                                end

                                local waitLoop = 0

                                repeat
                                    action, wait, depth = Hekili:GetNextPrediction( dispName, packName, slot )

                                    if action == "wait" then
                                        if debug then Hekili:Debug( "EXECUTING WAIT ( %.2f ) EVENT AT ( +%.2f ) AND RECHECKING RECOMMENDATIONS...", slot.waitSec, wait ) end
                                        state.advance( wait + slot.waitSec )

                                        slot.action = nil
                                        slot.actionName = nil
                                        slot.actionID = nil

                                        state.delay = 0
                                        state:SetConstraint( 0, defaultMax )

                                        action, wait = nil, 10
                                        action, wait, depth = Hekili:GetNextPrediction( dispName, packName, slot )
                                    end

                                    waitLoop = waitLoop + 1

                                    if waitLoop > 2 then
                                        if debug then Hekili:Debug( "BREAKING WAIT LOOP!" ) end
                                        slot.action = nil
                                        slot.actionName = nil
                                        slot.actionID = nil

                                        state.delay = 0
                                        state:SetConstraint( 0, defaultMax )

                                        action, wait = nil, 10
                                        break
                                    end
                                until action ~= "wait"

                                if action == "wait" then
                                    action, wait = nil, 10
                                end

                                if cutRecast then
                                    -- (review m1) the walk withdrew the cut at this instant: its pick dropped, read again
                                    if debug then Hekili:Debug( 1, "The channel's own line is first at this point; no cut, read again." ) end
                                    cutRecast = false
                                    action, wait = nil, 10
                                    slot.action = nil
                                    slot.actionName = nil
                                    slot.actionID = nil
                                    state.delay = 0
                                    state:SetConstraint( 0, defaultMax )
                                elseif not action then
                                    if debug then Hekili:Debug( "Time spent on event #%d PREADVANCE: %.2fms...", n, debugprofilestop() - eStart ) end
                                    if debug then Hekili:Debug( 1, "No recommendation found before event #%d (%s %s) at %.2f; triggering event and continuing ( %.2f ).\n", n, event.action or "NO ACTION", event.type or "NO TYPE", t, state.offset + state.delay ) end

                                    local step = overrideTime or t
                                    state.advance( channeling and gcdStop > 0 and gcdStop < step and gcdStop or step )
                                    if debug then Hekili:Debug( "Time spent on event #%d POSTADVANCE: %.2fms...", n, debugprofilestop() - eStart ) end

                                    event = events[ 1 ]
                                else
                                    break
                                end
                            end
                        end

                        n = n + 1

                        if n > 10 then
                            if debug then Hekili:Debug( "WARNING:  Attempted to process 10+ events; breaking to avoid CPU wastage." ) end
                            break
                        end

                        if debug then Hekili.ThreadStatus = "Processed event #" .. n .. " for " .. dispName .. "." end
                    end
                end

                if not action then
                    state.delay = 0
                    state:SetConstraint( 0, defaultMax ) -- the slot's window (state.ForecastWindow), its fill stretch included

                    if hadProj and debug then Hekili:Debug( "[ ** ] No recommendation before queued event(s), checking recommendations after %.2f.", state.offset ) end

                    if debug then
                        local resources

                        for k in orderedPairs( class.resources ) do
                            resources = ( resources and ( resources .. ", " ) or "" ) .. string.format( "%s[ %.2f / %.2f ]", k, state[ k ].current, state[ k ].max )
                        end
                        Hekili:Debug( 1, "Resources: %s", resources or "none" )
                        ns.callHook( "step" )

                        if state.channeling then
                            Hekili:Debug( " - Channeling ( %s ) until ( %.2f ).", state.channel, state.channel_remains )
                        end
                    end

                    local waitLoop = 0

                    repeat
                        action, wait, depth = Hekili:GetNextPrediction( dispName, packName, slot )

                        if action == "wait" then
                            if debug then Hekili:Debug( "EXECUTING WAIT ( %.2f ) EVENT AT ( +%.2f ) AND RECHECKING RECOMMENDATIONS...", slot.waitSec, wait ) end
                            state.advance( wait + slot.waitSec )

                            slot.action = nil
                            slot.actionName = nil
                            slot.actionID = nil

                            state.delay = 0
                            state:SetConstraint( 0, defaultMax )

                            action, wait = nil, 10
                            action, wait, depth = Hekili:GetNextPrediction( dispName, packName, slot )
                        end

                        waitLoop = waitLoop + 1

                        if waitLoop > 2 then
                            if debug then Hekili:Debug( "BREAKING WAIT LOOP!" ) end

                            slot.action = nil
                            slot.actionName = nil
                            slot.actionID = nil

                            state.delay = 0
                            state:SetConstraint( 0, defaultMax )

                            action, wait = nil, 10
                            break
                        end
                    until action ~= "wait"

                    if action == "wait" then
                        action, wait = nil, 10
                    end
                end

                state.delay = wait
                slot.restarts = slotRestarts -- the window restarts of this slot (windows design v6 §15, ruling 24)

                if debug then
                    Hekili:Debug( "Recommendation #%d is %s at %.2fs (%.2fs); window restarts: %d.", i, action or "NO ACTION", wait or state.delayMax, state.offset + state.delay, slotRestarts )
                end

                if action then
                    numFilled = i
                    slot.time = state.offset + wait
                    slot.exact_time = state.now + state.offset + wait

                    -- (windows design v6 §6, rulings 4, 27) a strict sequence's start line is the final pick: due now (delay
                    -- 0; start_on_first=1: within the spell queue window, NOW_TOL) it opens. Slot 1 at now sends OPEN (and the
                    -- STEP of an allow_skip start past member 1); the copy opens in every slot, so later slots show the next
                    -- members as the forecast casts this one (State.lua WindowCast). No restart: the pick stands.
                    local sd = scripts.appliedWindows.startByID[ slot.script ]
                    if sd and not state.window[ sd.name ].up and wait <= ( sd.start_on_first and ns.SpellQueueWindow() or 0 ) + 0.001 then
                        local k = 1
                        for j = 1, #sd.startIDs do
                            if sd.startIDs[ j ] == slot.script then k = j end
                        end
                        local dl = state.delay
                        state.delay = 0
                        if state.openWindow( sd.name ) then
                            if state.WindowFlap( sd.name, true ) then flapWarn( packName, sd.name ) end
                            local key = state.offset == 0 and state.WindowSendKey( sd.name )
                            if key then winSend( key, OP_OPEN, nil, sd.name, sd.id ) end
                            if k > 1 and state.WindowStep( sd.name, k ) and key then winSend( key, OP_STEP, k, sd.name, sd.id ) end
                            if debug then Hekili:Debug( "strict_sequence %s chosen at +%.2f: opened%s.", sd.name, wait, key and ", sent" or ", forecast only" ) end
                        end
                        state.delay = dl
                    end
                    slot.delay = i > 1 and wait or ( state.offset + wait )
                    slot.since = i > 1 and slot.time - Queue[ i - 1 ].time or 0
                    slot.resources = slot.resources or {}
                    slot.floors = slot.floors or {}
                    slot.depth = chosen_depth

                    state.scriptID = slot.script

                    local ability = class.abilities[ action ]

                    -- What the UI shows, resolved once per record: the icon (the spec's per-ability override first),
                    -- the item id (truthy for items), off-GCD and the name.
                    if ability.item then slot.item = ability.item end
                    slot.texture = pickTexture( action, ability, slot.texture, abilityOpts )
                    slot.offGCD = ability.gcd == "off"
                    slot.name = ability.name

                    local cast_target = i == 1 and state.cast_target ~= "nobody" and state.cast_target or state.target.unit

                    local cycled = slot.indicator == "cycle" or nil -- its events are flagged (QueueEvent's cycle)
                    local swap = cycled and scripts:GetScript( slot.script )
                    if swap and swap.TargetIf then
                        state.SetupSwap( swap )
                        if i == 1 then ns.TargetIf.Shown( swap ) end
                    elseif cycled then
                        local key = state.args.cycle_aura
                        state.SetupCycle( ability, nil, state.args.other_target == 1 and not key, key )
                    end

                    if debug then scripts:ImplantDebugData( slot ) end

                    slot.keybind, slot.keybindFrom = Hekili:GetBindingForAction( action, display, i )

                    slot.resource_type = state.GetResourceType( action )

                    -- For a timeline: the pick's spend of resource_type now (as ns.spendResources reads it) and how long
                    -- it keeps the player busy (its GCD, or its cast or channel when longer).
                    local cost = state.SpendOf( ability ) or 0
                    if slot.resource_type then cost = ns.SpendPoints( cost, state[ slot.resource_type ], ability ) end
                    slot.cost = cost
                    slot.busy = max( ability.gcd ~= "off" and gcdLength( action ) or 0, ability.cast or 0 )

                    for k,v in pairs( class.resources ) do
                        slot.resources[ k ] = state[ k ].current -- the estimate: the tooltip's number
                        slot.floors[ k ] = state[ k ].lo -- the believed floor: the Timeline's gate veil (border batch 2)
                    end

                    if not slot.offGCD then onGcd = onGcd + 1 end
                    local more = i < numRecs or i < maxRecs and onGcd < 2

                    if more or i < display.numIcons then
                        -- Advance through the wait time.
                        state.this_action = action
                        state.this_list = listName

                        if state.delay > 0 then state.advance( state.delay ) end

                        local cast = ability.cast or 0

                        if ability.gcd ~= "off" and state.cooldown.global_cooldown.remains == 0 then
                            state.setCooldown( "global_cooldown", gcdLength( action ) )
                        end

                        -- use_while_casting keeps the player's cast going only for an instant; a cast time ends it
                        if state.buff.casting.up and not ability.dual_cast and not ( cast == 0 and state.safebool( state.args.use_while_casting ) ) then
                            state.stopChanneling( false, action )
                            state.removeBuff( "casting" )
                        end

                        if cast > 0 then
                            if not ability.channeled then
                                if debug then Hekili:Debug( "Queueing %s cast finish at %.2f [+%.2f] on %s.", action, state.query_time + cast, state.offset + cast, cast_target ) end

                                state.applyBuff( "casting", ability.cast, nil, ability.id, nil, false )
                                state:QueueEvent( action, state.query_time, state.query_time + cast, "CAST_FINISH", cast_target, nil, cycled )
                            else
                                if ability.charges and ability.charges > 1 and ability.recharge > 0 then
                                    state.spendCharges( action, 1 )

                                elseif action ~= "global_cooldown" and ability.cooldown > 0 then
                                    state.setCooldown( action, ability.cooldown )

                                end

                                if debug then Hekili:Debug( "Queueing %s channel finish at %.2f [%.2f+%.2f].", action, state.query_time + cast, state.offset, cast, cast_target ) end
                                state:QueueEvent( action, state.query_time, state.query_time + cast, "CHANNEL_FINISH", cast_target, nil, cycled )

                                -- Queue ticks because we may not have an ability.tick function, but may have resources tied to an aura.
                                if ability.tick_time and ability.tick_time > 0 then -- a divisor (the client raises on x/0)
                                    local ticks = floor( cast / ability.tick_time )
                                    for i = 1, ticks do
                                        state:QueueEvent( action, state.query_time, state.query_time + ( i * ability.tick_time ), "CHANNEL_TICK", cast_target, nil, cycled )
                                    end
                                    if debug then Hekili:Debug( "Queued %d ticks of channel %s.", ticks, action ) end
                                end

                                if Hekili.Scripts.Channels and Hekili.Scripts.Channels[ packName ] and Hekili.Scripts.Channels[ packName ][ action ] then
                                    state:QueueEvent( action, state.query_time, state.cooldown.global_cooldown.expires, "GCD_FINISH", cast_target, nil, cycled )
                                end

                                state.cycle = slot.indicator == "cycle" or nil -- on another target: its debuffs count, the target's stand
                                state:RunHandler( action )
                                state.cycle = nil
                                ns.spendResources( action )
                            end
                        else
                            -- Instants.
                            if ability.charges and ability.charges > 1 and ability.recharge > 0 then
                                state.spendCharges( action, 1 )

                            elseif action ~= "global_cooldown" and ability.cooldown > 0 then
                                state.setCooldown( action, ability.cooldown )

                            end

                            ns.spendResources( action )
                            state.cycle = slot.indicator == "cycle" or nil -- on another target: its debuffs count, the target's stand
                            state:RunHandler( action )
                            state.cycle = nil
                        end

                        -- Projectile spells have two handlers, effectively.  A handler (run on cast/channel finish), and then an impact handler.
                        if ability.isProjectile then
                            state:QueueEvent( action, state.query_time + cast, nil, "PROJECTILE_IMPACT", cast_target, nil, cycled )
                        end

                        if state.trinket.t1.is[ action ] and state.trinket.t2.has_cooldown then
                            local t2 = state.trinket.t2.cooldown.key
                            local duration = ability.cooldown / 6
                            if state.cooldown[ t2 ].remains < duration then
                                state.setCooldown( t2, duration )
                            end
                        elseif state.trinket.t2.is[ action ] and state.trinket.t1.has_cooldown then
                            local t1 = state.trinket.t1.cooldown.key
                            local duration = ability.cooldown / 6
                            if state.cooldown[ t1 ].remains < duration then
                                state.setCooldown( t1, duration )
                            end
                        end
                    end

                    if not more then break end

                else
                    for s = i, numRecs do
                        slot[s] = nil
                    end

                    state.delay = 0

                    if debug then
                        local resInfo

                        for k in orderedPairs( class.resources ) do
                            local res = rawget( state, k )

                            if res then
                                local forecast = res.forecast and res.fcount and res.forecast[ res.fcount ]
                                local final = "N/A"

                                if forecast then
                                    final = string.format( "%.2f @ [%d - %s] %.2f", forecast.v, res.fcount, forecast.e or "none", forecast.t - state.now - state.offset )
                                end

                                resInfo = ( resInfo and ( resInfo .. ", " ) or "" ) .. string.format( "%s[ %.2f / %.2f || %s ]", k, res.current, res.max, final )
                            end

                            if resInfo then resInfo = "Resources: " .. resInfo end
                        end

                        if resInfo then
                            Hekili:Debug( resInfo )
                        end
                    end
                    break
                end
            end

            state.WindowSlot( false ) -- nothing after the slot loop sends (a one-icon display's slot 1 included)

            -- After passes, the next reset must be full: a full reset rebuilds the state whatever the passes left, as
            -- it would from the main loop's end (offset > 0). shortcut: skipped when the main loop ends at offset 0 (the
            -- next reset is partial and keeps that end state, which the passes would replace); no timeline queue does.
            if out.needAlts > 0 and numFilled > 0 and state.offset > 0 then
                if altPasses( dispName, packName, Queue, numFilled, abilityOpts ) then state.fullNext = true end
            end

            Output.Publish( dispName, numFilled )

            if debug then
                Hekili:Debug( "Time spent generating recommendations:  %.2fms",  debugprofilestop() - actualStartTime )
                Hekili:Yield( "Yield before saving the snapshot for " .. dispName .. "." )

                if Hekili:SaveDebugSnapshot( dispName ) then
                    if snaps then
                        snaps = snaps .. ", " .. dispName
                    else
                        snaps = dispName
                    end

                    if Hekili.Config then LibStub( "AceConfigDialog-3.0" ):SelectGroup( "Hekili", "snapshots" ) end
                end
            end

            if round < 5 then Hekili:Yield( debug and ( "Recommendations finished for " .. dispName .. "." ) or nil, nil, true ) end

            dispName = nextDisplay
            state.display = dispName

        else
            -- Subscribed but its rule is off, or its priority has no line for it: publish an empty set (once). Unsubscribed: skipped untouched.
            if wanted and out.count > 0 then
                Output.Begin( dispName )
                Output.Publish( dispName, 0 )
            end

            dispName = nextDisplay
            state.display = dispName
        end
    end

    if snaps then
        Hekili:Print( "Snapshots saved:  " .. snaps .. "." ) -- l10n: verbatim
    end
end
Hekili:ProfileCPU( "ThreadedUpdate", Hekili.Update )


local usedCPU = {}

function Hekili:DumpFrameInfo()
    wipe( usedCPU )
    for k, v in orderedPairs( ns.frameProfile ) do
        local usage, calls = GetFrameCPUUsage( v, true )

        if usage and calls > 0 then
            local db = {}

            db.name  = k or v:GetName()
            db.calls = calls
            db.usage = usage
            db.average = usage / calls

            db.peak = v.peakUsage

            table.insert( usedCPU, db )
        end
    end

    table.sort( usedCPU, function( a, b ) return a.usage < b.usage end )

    print( "Frame CPU Usage Data" )
    for i, v in ipairs( usedCPU ) do
        if v.peak and type( v.peak ) == "number" then
            print( format( "%-40s %6.2fms (%6d calls, %6.2fms average, %6.2fms peak)", v.name, v.usage, v.calls, v.average, v.peak ) )
        else
            print( format( "%-40s %6.2fms (%6d calls, %6.2fms average)", v.name, v.usage, v.calls, v.average ) )
            if v.peak then
                for k, info in pairs( v.peak ) do
                    print( " - " .. k .. ": " .. info )
                end
            end
        end
    end
end

function Hekili:DumpCPUInfo()
    local total = 0

    for k, v in orderedPairs( ns.cpuProfile ) do
        total = total + v
    end

    print( "CPU Usage Data" )
    for k, v in orderedPairs( ns.cpuProfile ) do
        print( format( "%-40s %6.2fms (%.2f%%)", k, v, v / total * 100 ) )
    end
end
