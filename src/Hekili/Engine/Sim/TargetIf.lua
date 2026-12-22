-- Engine/Sim/TargetIf.lua: the Target Condition (`target_if`) on enemies other than the current target (lane TIF-E;
-- target-if-design.md revision 3). The current target needs nothing from here: its entry is compiled as (T)&(C)
-- (Apl.ConditionOf). When it does not meet T, the entry may be for another enemy, as a target swap, if one surely meets
-- it: the same texts are compiled a second time in an environment where `target`, `debuff` and the line's own debuff
-- are one plate's facts and everything else is `state`. What is unknown of a plate leaves the plate out before anything is
-- evaluated: a condition knows only yes and no.
-- Facts: health (a 5% cell) and time to die from Targets.lua's four slots, level and class by plain reads, our debuffs
-- by the game's aura call, which the belief answers for a plate. Sampled once per update, after the drain.

local addon, ns = ...
local Facade = ns.Facade
local Hekili = _G[addon]
local class, state, scripts = Hekili.Class, Hekili.State, Hekili.Scripts

local C_Spell, C_UnitAuras, GetTime, UnitCanAttack = Facade.C_Spell, Facade.C_UnitAuras, Facade.GetTime, Facade.UnitCanAttack
local UnitClassification, UnitExists, UnitIsDead, UnitIsUnit = Facade.UnitClassification, Facade.UnitExists, Facade.UnitIsDead, Facade.UnitIsUnit
local UnitLevel, issecretvalue = Facade.UnitLevel, Facade.issecretvalue
local max = math.max

local TargetIf = {}
ns.TargetIf = TargetIf

local HOLD = 0.5 -- seconds a plate must have counted for a line (alive, in range) before it may draw a swap: no edge flap
local DYING = 2 -- seconds: an enemy known to die sooner draws no swap for an ability with no debuff (one with: cycle_min)
local LESS, MORE = 0.9, 1.1 -- an estimated time to die wobbles: a swap comes when its line passes at both, and goes when it fails at both
local PERMANENT = 3600 -- the time left of a debuff without an end

local PLATES = 40
local INDEX = {}
for i = 1, PLATES do INDEX[ "nameplate" .. i ] = i end

local function plain( v )
    if not issecretvalue( v ) then return v end
end

-- The active priority's lines that may swap, and what they ask for between them (Apply, at load).
local lines = {}
local wantHealth, wantTtd, wantExact = false, false, false
local wanted, wantedIDs = {}, {} -- debuff keys, and each one's ID
TargetIf.on = false -- whether the active priority has such a line: the only test an update without one makes

-- This update's plates 1..n, and what is known of each (nil or false: unknown).
local n, pass, sampledAt = 0, 0, 0
local token, lo, hi, ttd, level, boss = {}, {}, {}, {}, {}, {}
for i = 1, PLATES do token[ i ], lo[ i ], hi[ i ], ttd[ i ], level[ i ], boss[ i ] = false, false, false, false, false, false end
local ends, counts, spans = {}, {}, {} -- by debuff key, then by plate: its end (0: none), stacks and duration
local countKnown = {} -- by debuff key: false while the belief cannot tell who carries it, so "none" is not believed

local E, V, S = 0, 0, 1 -- the plate being asked about, the end of its health cell, and the time to die's scale

-- The second environment

local FACTS = {
    level = function() return level[ E ] end,
    is_boss = function() return boss[ E ] == 1 end,
    is_add = function() return boss[ E ] == 0 end,
    ttd_known = function() return true end,
    time_to_die = function() return max( 1, S * ( ttd[ E ] - ( state.query_time - sampledAt ) ) ) end,
    health_pct = function() return V end,
    health_percent = function() return V end,
}
local HEALTH = setmetatable( {}, { __index = function() return V end } )
local TARGET = setmetatable( { health = HEALTH }, { __index = function( _, k ) return FACTS[ k ]() end } )

local debuffs = setmetatable( {}, {
    __index = function( t, key ) -- at load only: Compile reads every key its line names
        local aura = class.auras[ key ]
        local at = aura.key
        t[ key ] = setmetatable( {}, {
            __index = function( _, k )
                local remains = max( 0, ends[ at ][ E ] - state.query_time )
                if k == "remains" then return remains end
                if k == "up" or k == "ticking" then return remains > 0 end
                if k == "down" then return remains == 0 end
                if k == "stack" then return remains > 0 and counts[ at ][ E ] or 0 end
                if k == "refreshable" then return remains < 0.3 * ( aura.duration or 30 ) end
                if k == "duration" then return remains > 0 and spans[ at ][ E ] or aura.duration or 30 end
            end
        } )
        return t[ key ]
    end
} )

local function environment( own )
    local mine = own and debuffs[ own ]
    return setmetatable( { target = TARGET, debuff = debuffs, dot = debuffs }, {
        __index = function( _, k )
            if mine and ( k == "remains" or k == "refreshable" or k == "ticking" ) then return mine[ k ] end
            return state[ k ]
        end
    } )
end

-- The current target with its time to die taken S times, for the Target Condition of a line that names one.
local MINE = setmetatable( {
    target = setmetatable( {}, { __index = function( _, k )
        local v = state.target[ k ]
        return k == "time_to_die" and v * S or v
    end } )
}, { __index = function( _, k ) return state[ k ] end } )

-- Load

-- Whether `key`'s debuff on another enemy can be told: one of our own with an ID and nothing worked out by a function.
local function foreign( key )
    local aura = key and class.auras[ key ]
    return not aura or aura.shared or aura.generate or rawget( aura, "meta" ) or not aura.id or aura.id <= 0
end

-- Whether a variable cannot be carried over: it reads any name of the target's, itself or through another, or no entry of
-- the priority sets it.
local function targetVariable( lists, name, seen )
    if seen[ name ] then return false end
    seen[ name ] = true
    local found, uses = false, {}
    local function bars( kind, key )
        if kind == "variable" then return targetVariable( lists, key, seen ) end
        return TargetIf.Bars( kind, key )
    end
    for _, list in pairs( lists ) do
        for _, e in ipairs( list ) do
            if e.action == "variable" and e.var_name == name then
                found = true
                for i = 1, 3 do
                    local text = i == 1 and e.value or i == 2 and e.value_else or i == 3 and e.criteria
                    if type( text ) == "string" and ( ns.Apl.Condition.OtherEnemy( ns.Apl.Uncomment( text ), uses, bars ) or next( uses ) ) then return true end
                end
            end
        end
    end
    return not found
end

--- Whether a name of a condition cannot be told of an enemy that is not the current target, for Condition.OtherEnemy.
function TargetIf.Bars( kind, key )
    if kind == "debuff" then return foreign( key ) end
    local resource = class.resources[ key ]
    return not resource or resource.state.meta.onTarget == true -- combo points are the current target's
end

--- What bars entry `e` of a priority with `lists` from a swap: a name in its Target Condition or Conditions that cannot
--- be told of another enemy; false: its ability works on some creature types or on a mob with a debuff only, or
--- its pack says `targetOnly`; nil: nothing. Second return: what it asks for (Condition.OtherEnemy's `uses`). The editor asks this too. Allocates.
function TargetIf.Barred( e, lists )
    local ability = class.abilities[ e.action ]
    local own = ability and ( ability.aura or ability.key )
    local uses = {}
    local function bars( kind, key )
        if kind == "variable" then return targetVariable( lists, key, {} ) end
        -- a bare name is the ability's own debuff on the current target, so it is on another
        if kind == "debuff" and not key then return e.cycle_aura and e.cycle_aura ~= own or foreign( own ) end
        return TargetIf.Bars( kind, key )
    end
    local name = ns.Apl.Condition.OtherEnemy( ( ns.Apl.ConditionOf( e ) ), uses, bars )
    if not name and ability and ( ability.funcs.usable_on or ability.usable_on or ability.funcs.debuff or ability.debuff or ability.targetOnly ) then name = false end
    return name, uses
end

local function compile( text, env )
    -- not Hekili:Loadstring: it keeps one function a text, and each line here has its own environment
    return setfenv( loadstring( "-- another enemy\nreturn safebool( " .. text .. " )" ), env )
end

--- The active priority's lines: at the end of a load, after one entry's, and when the active priority changes
--- (scripts:ApplyBands). A line whose script has `Other` may draw a swap.
function TargetIf.Apply( pack )
    wipe( lines )
    wipe( wanted )
    wantHealth, wantTtd, wantExact, n = false, false, false, 0
    local data = Hekili.Engine.settings.packs[ pack ]
    for name, list in pairs( data and data.lists or {} ) do
        for i, e in ipairs( list ) do
            local script = scripts.DB[ pack .. ":" .. name .. ":" .. i ]
            local ability = script and script.TargetIf and class.abilities[ e.action ]
            if script then script.Other = nil end
            if ability and e.enabled ~= false and not script.Error then
                local barred, uses = TargetIf.Barred( e, data.lists )
                if barred == nil then
                    local bare = ability.aura or ability.key
                    local own = e.cycle_aura or ability.cycle or bare
                    local env = environment( uses.own and bare )
                    local L = {
                        ability = ability,
                        own = class.auras[ own ] and class.auras[ own ].key or false,
                        health = uses.health or ability.healthGate ~= nil,
                        ttd = uses.ttd,
                        exact = uses.exact,
                        gate = ability.healthGate and 100 * ability.healthGate,
                        keys = {},
                        since = {},
                        seen = {},
                        kept = {}, -- by plate: the last update in which the first icon was this line's swap for it
                        pick = 1, -- the plate the last whole condition passed for
                        T = compile( script.ModEmulates.target_if, env ),
                        mine = uses.ttd and compile( script.ModEmulates.target_if, MINE ),
                        shown = 0, -- the last update in which its first icon was a swap
                        both = compile( script.Emulated, env ),
                    }
                    for p = 1, PLATES do L.since[ p ], L.seen[ p ], L.kept[ p ] = 0, 0, 0 end
                    uses.debuffs = uses.debuffs or {}
                    if uses.own then uses.debuffs[ bare ] = true end
                    for key in pairs( uses.debuffs ) do
                        local _, at = debuffs[ key ], class.auras[ key ].key
                        L.keys[ #L.keys + 1 ] = at
                        if not ends[ at ] then
                            ends[ at ], counts[ at ], spans[ at ] = {}, {}, {}
                            for p = 1, PLATES do ends[ at ][ p ], counts[ at ][ p ], spans[ at ][ p ] = 0, 0, 0 end
                        end
                        wanted[ at ] = true
                        wantedIDs[ at ] = class.auras[ key ].id
                    end
                    wantHealth, wantTtd, wantExact = wantHealth or L.health, wantTtd or L.ttd or false, wantExact or L.exact or false
                    script.Other = L
                    lines[ #lines + 1 ] = L
                end
            end
        end
    end
    TargetIf.on = lines[ 1 ] ~= nil
    if not wantHealth then ns.PlateHealthOff() end
end

-- Update

-- The debuffs of plate p by the index loop the target's scrape makes. The tables are the facade's shared ones: copied here.
local function readDebuffs( p, unit )
    for key in pairs( wanted ) do ends[ key ][ p ], counts[ key ][ p ] = 0, 0 end
    for i = 1, PLATES do
        local a = C_UnitAuras.GetDebuffDataByIndex( unit, i )
        if not a then return end
        local aura = class.auras[ a.spellId ]
        local key = aura and aura.key
        if key and wanted[ key ] then
            ends[ key ][ p ] = a.expirationTime > 0 and a.expirationTime or sampledAt + PERMANENT
            counts[ key ][ p ], spans[ key ][ p ] = max( 1, a.applications or 1 ), a.duration
        end
    end
end

local function readExact( p, unit )
    local lv, c = plain( UnitLevel( unit ) ), plain( UnitClassification( unit ) )
    level[ p ], boss[ p ] = lv or false, false
    if not lv or not c then return end
    boss[ p ] = ( c == "worldboss" or lv == -1 ) and 1 or 0
end

-- Whether `ability` may reach `unit` by plain answers. An on-next-swing strike is asked by the distance (the client's answer
-- is always yes); no answer for it nor for the current target: a self-centred spell, which is for no single enemy.
local function reaches( ability, unit )
    if ability.onNextSwing then return not ns.BeyondMelee( unit ) end
    local id = ability.rangeSpell or ability.id
    local r, secret = C_Spell.IsSpellInRange( id, unit )
    if r == nil and not secret then return C_Spell.IsSpellInRange( id, "target" ) ~= nil end
    return r ~= false
end

--- Once per update, after the drain and the enemy count, while the active priority has a line that may swap.
--- Allocates nothing but a plate's first watch.
function TargetIf.Update()
    n = 0
    pass = pass + 1
    sampledAt = GetTime()
    if not state.settings.cycle then
        ns.PlateHealthOff()
        return
    end
    local plates = ns.OtherPlates( sampledAt )
    for i = 1, plates.n do
        local unit = plates[ i ]
        local at = INDEX[ unit ]
        -- the count's members once more by plain answers: its held or undecided ones are left out
        if at and n < PLATES and plain( UnitExists( unit ) ) and plain( UnitCanAttack( "player", unit ) ) and plain( UnitIsDead( unit ) ) ~= true
            and plain( UnitIsUnit( "target", unit ) ) == false then
            n = n + 1
            token[ n ] = at
            if wantHealth or wantTtd then
                local est, l, h = ns.PlateFacts( unit, sampledAt, wantHealth )
                ttd[ n ], lo[ n ], hi[ n ] = est or false, l or false, h or false
            else
                local est = Hekili:GetTTD( unit )
                ttd[ n ] = est < PERMANENT and est or false
            end
            if wantExact then readExact( n, unit ) end
            if next( wanted ) then readDebuffs( n, unit ) end
            for j = 1, #lines do
                local L = lines[ j ]
                if reaches( L.ability, unit ) then
                    if L.seen[ at ] ~= pass - 1 then L.since[ at ] = sampledAt end
                    L.seen[ at ] = pass
                end
            end
        end
    end
    for key in pairs( wanted ) do countKnown[ key ] = Facade.DebuffCount( wantedIDs[ key ], sampledAt ) ~= nil end
end

-- The walk (Core.lua)

-- A compiled condition's answer; one that raises is no (told once, as any line's: Scripts.lua Fault).
local function ask( script, f )
    local action, id, delay, offset = state.this_action, state.scriptID, state.delay, state.offset
    local ok, result = pcall( f )
    if ok then return result and true or false end
    scripts.Failed( script, result, true, action, id, delay, offset )
    return false
end

-- Whether everything line L names is known of plate p, and it may draw a swap at all.
local function eligible( L, p )
    local at = token[ p ]
    if L.seen[ at ] ~= pass or sampledAt - L.since[ at ] < HOLD then return false end
    if L.health and not lo[ p ] or L.ttd and not ttd[ p ] or L.exact and not boss[ p ] then return false end
    if L.gate and hi[ p ] > L.gate then return false end
    if ttd[ p ] then
        local left = ttd[ p ] - ( state.query_time - sampledAt )
        if left * ( L.kept[ at ] >= pass - 1 and MORE or LESS ) <= ( L.own and state.settings.cycle_min or DYING ) then return false end
        if L.ability.max_ttd and left > L.ability.max_ttd then return false end
    end
    for i = 1, #L.keys do
        local key = L.keys[ i ]
        if not countKnown[ key ] and ends[ key ][ p ] == 0 then return false end
    end
    return true
end

-- `f` of plate p with its time to die taken `scale` times. A health cell [lo, hi) must pass at both its ends.
local function passes( script, f, L, p, scale )
    E, V, S = p, lo[ p ], scale
    local ok = ask( script, f )
    if ok and L.health and hi[ p ] > lo[ p ] then
        V = hi[ p ] - 0.001
        ok = ask( script, f )
    end
    return ok
end

local function meets( script, f, L, p )
    if not L.ttd then return passes( script, f, L, p, 1 ) end
    if L.kept[ token[ p ] ] >= pass - 1 then
        return passes( script, f, L, p, 1 ) or passes( script, f, L, p, LESS ) or passes( script, f, L, p, MORE )
    end
    return passes( script, f, L, p, LESS ) and passes( script, f, L, p, MORE ) and passes( script, f, L, p, 1 )
end

-- Whether another enemy surely meets `f`: more of them than swapped casts of this forecast have used up.
local function another( script, f )
    local L, used = script.Other, 0
    if L.own then
        used = state.swapped[ L.own ] or 0
        local cap = state.args.max_cycle_targets
        if type( cap ) == "number" and cap > 0 and state.active_dot[ L.own ] >= cap then return false end
    end
    for p = 1, n do
        if eligible( L, p ) and meets( script, f, L, p ) then
            used = used - 1
            if used < 0 then
                if f == L.both then L.pick = token[ p ] end
                return true
            end
        end
    end
    return false
end

-- Whether the current target, which meets the Target Condition, takes the entry back: at once, but for a time to die
-- that may only wobble over its number while the swap shows.
local function sure( script )
    local L = script.Other
    if not L.mine or L.shown < pass - 1 then return true end
    S = LESS
    local ok = ask( script, L.mine )
    S = MORE
    return ok and ask( script, L.mine )
end

--- Which enemy the entry of `script` is for now: the current target if it meets the Target Condition (unless
--- `otherOnly`: other_target=1), else another that surely does (the swap is armed), else neither: its own condition fails.
function TargetIf.Choose( script, otherOnly )
    state.ClearCycle()
    if not script.Other or n == 0 or not state.settings.cycle or state.active_enemies < 2 then return end
    if not otherOnly and ask( script, script.Modifiers.target_if ) and sure( script ) then return end
    if another( script, script.Other.T ) then
        state.SetupSwap( script )
    end
end

--- The first icon is the swap of `script` (Core.lua, at the pick: any time ahead, a running GCD or a wait too).
function TargetIf.Shown( script )
    local L = script.Other
    if L then L.shown, L.kept[ L.pick ] = pass, pass end
end

--- The condition of an entry whose swap is armed, at the walk's present time: on another enemy, both parts on the same
--- one; on the current target once that meets the Target Condition by then.
function TargetIf.Check( script )
    local own = state.args.other_target ~= 1 and ask( script, script.Modifiers.target_if )
    if not ( own and sure( script ) ) and another( script, script.Other.both ) then return true end
    if not own then return false end
    state.ClearCycle()
    return state:IsUsable() and ask( script, script.Conditions )
end
