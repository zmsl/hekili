-- Engine/Schema/Spec.lua
-- The spec engine (was Classes.lua): the spec mixin (ns.SpecMixin) and its small Register* methods. The rest of the spec
-- API is in Engine/Schema/Spec/: resources (Regen), auras and powers (Auras), abilities (Abilities), spec records (Kits),
-- the shared `all` spec and the keys core reads by name (All), the built-in packs (Packs) and SpecializationChanged's
-- merge (Activation). Game content shared by every class lives in Hekili_Shared/Shared/*.lua (registered through
-- Engine/Schema/Shared.lua) and the race packs.

local addon, ns = ...
local L = ns.L
local Facade = ns.Facade
local C_Item, C_SpecializationInfo, C_Spell = Facade.C_Item, Facade.C_SpecializationInfo, Facade.C_Spell
local GetSpecializationInfoByID, GetTime, InCombatLockdown, UnitAttackSpeed = Facade.GetSpecializationInfoByID, Facade.GetTime, Facade.InCombatLockdown, Facade.UnitAttackSpeed
local UnitCanAttack, UnitCastingInfo, UnitChannelInfo, UnitClassBase = Facade.UnitCanAttack, Facade.UnitCastingInfo, Facade.UnitChannelInfo, Facade.UnitClassBase
local UnitClass, UnitGUID, UnitLevel = Facade.UnitClass, Facade.UnitGUID, Facade.UnitLevel
local Hekili = _G[ addon ]

-- The client's spell schools by name (unit-registry spec §5.1): a game concept, not class content. Packs declare an
-- ability's `school` by name; Game/State/Families/Expect.lua compiles it to this mask at build.
ns.SCHOOL = { physical = 1, holy = 2, fire = 4, nature = 8, frost = 16, shadow = 32, arcane = 64 }
Hekili.SCHOOL = ns.SCHOOL

local class = Hekili.Class
local state = Hekili.State

local CommitKey = ns.commitKey
local FindUnitBuffByID, FindUnitDebuffByID = ns.FindUnitBuffByID, ns.FindUnitDebuffByID
local GetItemInfo = ns.CachedGetItemInfo
local GetResourceInfo, GetResourceKey = ns.GetResourceInfo, ns.GetResourceKey
local ResetDisabledGearAndSpells = ns.ResetDisabledGearAndSpells
local RegisterEvent = ns.RegisterEvent
local RegisterUnitEvent = ns.RegisterUnitEvent

local getSpecializationKey = ns.getSpecializationKey

local insert, wipe = table.insert, table.wipe
local floor = math.floor

local mt_resource = ns.metatables.mt_resource

local GetSpellDescription, GetSpellTexture = C_Spell.GetSpellDescription, C_Spell.GetSpellTexture
local GetSpecialization, GetSpecializationInfo = C_SpecializationInfo.GetSpecialization, C_SpecializationInfo.GetSpecializationInfo
local GetItemSpell = C_Item.GetItemSpell
local GetSpellInfo = C_Spell.GetSpellInfo
local GetRealmName, GetTalentInfoByID, UnitName = Facade.GetRealmName, Facade.GetTalentInfoByID, Facade.UnitName

local specTemplate = {
    enabled = true,

    aoe = 2,
    cycle = false,
    cycle_min = 6,
    gcdSync = true,

    nameplates = true,
    petbased = false,

    damage = true,
    damageExpiration = 8,
    damageDots = false,
    damageOnScreen = true,
    damageRange = 0,
    damagePets = false,

    -- Toggles
    custom1Name = "Custom 1",
    custom2Name = "Custom 2",
    noFeignedCooldown = false,
    disable_items = false,

    abilities = {
        ['**'] = {
            disabled = false,
            toggle = "default",
            clash = 0,
            targetMin = 0,
            targetMax = 0,
            dotCap = 0,
            boss = false
        }
    },
    items = {
        ['**'] = {
            disabled = false,
            toggle = "default",
            clash = 0,
            targetMin = 0,
            targetMax = 0,
            boss = false,
            criteria = nil
        }
    },

    placeboBar = 3,

    ranges = {},
    settings = {},
    phases = {},
    cooldowns = {},
    utility = {},
    defensives = {},
    custom1 = {},
    custom2 = {},
}
ns.specTemplate = specTemplate -- for options.


-- Forever (border batch 2, E11): the facade's totem slots handed to capped guardians so far (RegisterPets); the
-- client's are 1-5.
local guardianSlots = 0

-- A state name's words for the condition editor (APL editor code design 2.3), the optional last argument of the three
-- RegisterState* calls: { label, doc, category, type, fields, say }, each text the registering addon's own L["..."] (the
-- rows: Fields.lua, "state"). Kept as given; only the options read it. Help text never stops a load: wrong words are
-- dropped and reported on their own (Fields.badWords, the first, in ns.LoadContent's notice), and the name registers
-- without them. Fields.failed stays free for a failure that does leave content out.
local function describe( spec, key, words )
    if words ~= nil then
        local F = ns.Fields
        local failed = F.failed
        local ok, err = pcall( F.CheckEntry, "state", spec, key, words, "label" )
        if not ok then
            err = tostring( err )
            F.failed, F.badWords = failed, F.badWords or err
            Hekili:Error( err )
            words = nil
        end
        class.stateMeta[ key ] = words
    end
end

local HekiliSpecMixin = {
    RegisterTalents = function( self, talents )
        for talent, id in pairs( talents ) do
            self.talents[ talent ] = id
            CommitKey( talent )

            local hero = id[ 4 ]

            if hero then
                self.talents[ hero ] = id
                CommitKey( hero )
                id[ 4 ] = nil
            end
        end
    end,

    RegisterPvpTalents = function( self, pvp )
        for talent, spell in pairs( pvp ) do
            self.pvptalents[ talent ] = spell
            CommitKey( talent )
        end
    end,

    RegisterStateExpr = function( self, key, func, words )
        describe( self, key, words )
        setfenv( func, state )
        self.stateExprs[ key ] = func
        class.stateExprs[ key ] = func
        CommitKey( key )
    end,

    RegisterStateFunction = function( self, key, func, words )
        describe( self, key, words )
        setfenv( func, state )
        self.stateFuncs[ key ] = func
        class.stateFuncs[ key ] = func
        CommitKey( key )
    end,

    RegisterStateTable = function( self, key, data, words )
        describe( self, key, words )
        for _, f in pairs( data ) do
            if type( f ) == "function" then
                setfenv( f, state )
            end
        end

        local meta = getmetatable( data )

        if meta and meta.__index then
            setfenv( meta.__index, state )
        end

        self.stateTables[ key ] = data
        class.stateTables[ key ] = data
        CommitKey( key )
    end,

    -- Phases are for more durable variables that should be recalculated over the course of recommendations.
    -- The start/finish conditions are calculated on reset and that state is persistent between sets of recommendations.
    -- Within a set of recommendations, the phase conditions are recalculated when the clock advances and/or when ability handlers are fired.
    -- Notably, finish is only fired if we are currently in the phase.
    RegisterPhase = function( self, key, start, finish, ... )
        if start then start = setfenv( start, state ) end
        if finish then finish = setfenv( finish, state ) end

        self.phases[ key ] = {
            activate = start,
            deactivate = finish,
            virtual = {},
            real = {}
        }

        local phase = self.phases[ key ]
        local n = select( "#", ... )

        for i = 1, n do
            local hook = select( i, ... )

            if hook == "reset_precast" then
                self:RegisterHook( hook, function()
                    local d = display or "Primary"

                    if phase.real[ d ] == nil then
                        phase.real[ d ] = false
                    end

                    local original = phase.real[ d ]

                    if state.time == 0 and not InCombatLockdown() then
                        phase.real[ d ] = false
                    end

                    if not phase.real[ d ] and phase.activate() then
                        phase.real[ d ] = true
                    end

                    if phase.real[ d ] and phase.deactivate() then
                        phase.real[ d ] = false
                    end

                    phase.virtual[ d ] = phase.real[ d ]

                    if Hekili.ActiveDebug then Hekili:Debug( "[ %s ] Phase '%s' set to '%s' (%s).", self.key or "Unspecified", key, tostring( phase.virtual[ d ] ), hook ) end
                end )
            else
                self:RegisterHook( hook, function()
                    local d = display or "Primary"
                    local previous = phase.virtual[ d ]

                    if phase.virtual[ d ] ~= true and phase.activate() then
                        phase.virtual[ d ] = true
                    end

                    if phase.virtual[ d ] == true and phase.deactivate() then
                        phase.virtual[ d ] = false
                    end

                    if Hekili.ActiveDebug and phase.virtual[ d ] ~= previous then Hekili:Debug( "[ %s ] Phase '%s' set to '%s' (%s) - virtual.", self.key or "Unspecified", key, tostring( phase.virtual[ d ] ), hook ) end
                end )
            end
        end

        self:RegisterVariable( key, function()
            return self.phases[ key ].virtual[ display or "Primary" ]
        end )
    end,

    RegisterPhasedVariable = function( self, key, default, value, ... )
        value = setfenv( value, state )

        self.phases[ key ] = {
            update = value,
            virtual = {},
            real = {}
        }

        local phase = self.phases[ key ]
        local n = select( "#", ... )

        if type( default ) == "function" then
            phase.default = setfenv( default, state )
        else
            phase.default = setfenv( function() return default end, state )
        end

        for i = 1, n do
            local hook = select( i, ... )

            if hook == "reset_precast" then
                self:RegisterHook( hook, function()
                    local d = display or "Primary"

                    if phase.real[ d ] == nil or ( state.time == 0 and not InCombatLockdown() ) then
                        phase.real[ d ] = phase.default()
                    end

                    local original = phase.real[ d ] or "nil"

                    phase.real[ d ] = phase.update( phase.real[ d ], phase.default() )
                    phase.virtual[ d ] = phase.real[ d ]

                    if Hekili.ActiveDebug then
                        Hekili:Debug( "[ %s ] Phased variable '%s' set to '%s' (%s) - was '%s'.", self.key or "Unspecified", key, tostring( phase.virtual[ display or "Primary" ] ), hook, tostring( original ) )
                    end
                end )
            else
                self:RegisterHook( hook, function()
                    local d = display or "Primary"
                    local previous = phase.virtual[ d ]

                    phase.virtual[ d ] = phase.update( phase.virtual[ d ], phase.default() )

                    if Hekili.ActiveDebug and phase.virtual[ d ] ~= previous then Hekili:Debug( "[ %s ] Phased variable '%s' set to '%s' (%s) - virtual.", self.key or "Unspecified", key, tostring( phase.virtual[ display or "Primary" ] ), hook ) end
                end )
            end
        end

        self:RegisterVariable( key, function()
            return self.phases[ key ].virtual[ display or "Primary" ]
        end )
    end,

    RegisterGear = function( self, ... )
        local arg1 = select( 1, ... )
        if not arg1 then return end

        -- If the first arg is a table, it's registering multiple items/sets
        if type( arg1 ) == "table" then
            for set, data in pairs( arg1 ) do
                self:RegisterGear( set, data )
            end
            return
        end

        local arg2 = select( 2, ... )
        if not arg2 then return end

        -- If the first arg is a string, register it
        if type( arg1 ) == "string" then
            local gear = self.gear[ arg1 ] or {}
            local found = false

            -- If the second arg is a table, it's a tier set with auras
            if type( arg2 ) == "table" then
                if arg2.items then
                    for _, item in ipairs( arg2.items ) do
                        if not gear[ item ] then
                            table.insert( gear, item )
                            gear[ item ] = true
                            found = true
                        end
                    end
                end

                if arg2.auras then
                    -- Register auras (even if no items are found, can be useful for early patch testing).
                    self:RegisterAuras( arg2.auras )
                end
            end

            -- If the second arg is a number, this is a legacy registration with a single set/item
            if type( arg2 ) == "number" then
                local n = select( "#", ... )

                for i = 2, n do
                    local item = select( i, ... )

                    if not gear[ item ] then
                        table.insert( gear, item )
                        gear[ item ] = true
                        found = true
                    end
                end
            end

            if found then
                self.gear[ arg1 ] = gear
                CommitKey( arg1 )
            end

            return
        end
    end,


    -- Check for the set bonus based on hidden aura instead of counting the number of equipped items.
    -- This may be useful for tier set items that are crafted so their item ID doesn't match.
    -- The alternative is *probably* to treat sets based on bonusIDs.
    RegisterSetBonus = function( self, key, spellID )
        self.setBonuses[ key ] = spellID
        CommitKey( key )
    end,

    RegisterSetBonuses = function( self, ... )
        local n = select( "#", ... )

        for i = 1, n, 2 do
            self:RegisterSetBonus( select( i, ... ) )
        end
    end,

    RegisterPotion = function( self, potion, data )
        self.potions[ potion ] = data

        data.key = potion

        if data.items then
            if type( data.items ) == "table" then
                for _, key in ipairs( data.items ) do
                    self.potions[ key ] = data
                    CommitKey( key )
                end
            else
                self.potions[ data.items ] = data
                CommitKey( data.items )
            end
        end

        local potionItem = Item:CreateFromItemID( data.item )

        if not potionItem:IsItemEmpty() then
            potionItem:ContinueOnItemLoad( function()
                local name = potionItem:GetItemName() or data.name
                local link = potionItem:GetItemLink() or data.link

                data.name = name
                data.link = link

                class.potionList[ potion ] = link
                return true
            end )
        end

        CommitKey( potion )
    end,

    RegisterPotions = function( self, potions )
        for k, v in pairs( potions ) do
            self:RegisterPotion( k, v )
        end
    end,

    RegisterRecheck = function( self, func )
        self.recheck = func
    end,

    RegisterHook = function( self, hook, func, noState )
        if not ( noState == true or hook == "COMBAT_LOG_EVENT_UNFILTERED" and noState == nil ) then
            func = setfenv( func, state )
        end
        self.hooks[ hook ] = self.hooks[ hook ] or {}
        insert( self.hooks[ hook ], func )
    end,

    -- (re-pin design §3a, decision 11) A rotation window: a span the client shows no aura for (never where an aura fits).
    -- `evaluator` (optional) is a function of the belief's reads, run once per update in the `now` context
    -- (Game/State/Families/Windows.lua): its false->true edge opens the window. `duration` is an open's length:
    -- seconds, "combat" (no timer: only combat end, a close, close_on_false or its steps end it), or a function of the
    -- forecast's reads (run under state at each forecast open and counted refresh); a function needs `now_duration`,
    -- the belief's own (run in the `now` context at each belief open and counted refresh): one function can't serve
    -- both, as an ability's now() and handler(). A function's non-positive answer opens nothing. `refresh` lets a new
    -- edge restart an open one; `max_duration` (s, from the first open) and `max_refresh` cap that, either, both or
    -- neither. `close_on_false`: the true->false edge closes it. `reopen` (L138; a usability flip that can stay true past
    -- the span, a second trigger the client counts): a held-true evaluator opens it again once it is down (expiry,
    -- combat end, a target change), unless an `closeWindow` (our cast) closed it, until the evaluator reads false; and an
    -- `openWindow` stamped before the last `closeWindow` opens nothing. `steps` (ability keys, registered before the window),
    -- `loop`, `on_deviation` ("stay", "skip", "end"; default "stay") and `strict` (any other on-GCD cast ends it) make
    -- it a stepped window; steps need an `evaluator` (a cast never opens a window, L773). `reset_on_target_change`
    -- (default false): a target change closes it and forgets the evaluator's last value, so a still-true evaluator
    -- opens it again at step 1 in the same update. `unlisted` (default false; the ability field's meaning): the class's
    -- own bookkeeping, kept out of the options' window list and unknown to a priority's open_window / close_window lines.
    -- A plain record (Engine/Schema/Tracked.lua hands it to the belief).
    RegisterWindow = function( self, name, data )
        assert( type( name ) == "string" and type( data ) == "table", "RegisterWindow: needs a name and a table" )
        assert( self.windows[ name ] == nil, "RegisterWindow: " .. name .. " is already registered" )
        -- spec 0's windows merge beside every spec's (SpecializationChanged): one name in both would be lost
        for id, s in pairs( class.specs ) do
            assert( ( id == 0 ) == ( self.id == 0 ) or rawget( s, "windows" ) == nil or s.windows[ name ] == nil,
                "RegisterWindow: " .. name .. " is already registered in another spec" )
        end
        local ev, dur = data.evaluator, data.duration
        assert( ev == nil or type( ev ) == "function", "RegisterWindow: " .. name .. "'s evaluator is not a function" )
        local nowDur = data.now_duration
        assert( type( dur ) == "number" and dur > 0 or dur == "combat" or type( dur ) == "function",
            "RegisterWindow: " .. name .. " needs a positive duration, \"combat\" or a function" )
        assert( ( type( dur ) == "function" ) == ( type( nowDur ) == "function" )
            and ( nowDur == nil or type( nowDur ) == "function" ),
            "RegisterWindow: " .. name .. ": a function duration and a now_duration function go together" )
        if type( dur ) == "function" then setfenv( dur, state ) end
        local maxD, maxR = data.max_duration, data.max_refresh
        assert( maxD == nil or type( maxD ) == "number" and maxD > 0, "RegisterWindow: " .. name .. "'s max_duration" )
        assert( maxR == nil or type( maxR ) == "number" and maxR >= 0, "RegisterWindow: " .. name .. "'s max_refresh" )
        local dev = data.on_deviation or "stay"
        assert( dev == "stay" or dev == "skip" or dev == "end", "RegisterWindow: " .. name .. "'s on_deviation" )
        local rtc = data.reset_on_target_change
        assert( rtc == nil or type( rtc ) == "boolean", "RegisterWindow: " .. name .. "'s reset_on_target_change is not a boolean" )
        assert( data.reopen == nil or data.reopen == false or ev ~= nil and data.reopen == true,
            "RegisterWindow: " .. name .. "'s reopen is not a boolean, or has no evaluator" )
        assert( data.unlisted == nil or type( data.unlisted ) == "boolean", "RegisterWindow: " .. name .. "'s unlisted is not a boolean" )
        local steps
        if data.steps ~= nil then
            assert( type( data.steps ) == "table" and #data.steps > 0, "RegisterWindow: " .. name .. "'s steps" )
            -- L773: a press advances a sequence, never opens one; the evaluator is what opens a stepped window
            assert( ev ~= nil, "RegisterWindow: " .. name .. " has steps but no evaluator" )
            steps = {}
            for i, key in ipairs( data.steps ) do
                assert( self.abilities[ key ], "RegisterWindow: " .. name .. "'s step " .. tostring( key ) .. " is no registered ability" )
                steps[ i ] = key
            end
        end
        self.windows[ name ] = {
            key = name,
            evaluator = ev,
            duration = dur,
            now_duration = nowDur,
            refresh = data.refresh == true,
            max_duration = maxD,
            max_refresh = maxR,
            close_on_false = data.close_on_false == true,
            steps = steps,
            loop = data.loop == true,
            on_deviation = dev,
            strict = data.strict == true,
            reset_on_target_change = rtc == true,
            reopen = data.reopen == true,
            unlisted = data.unlisted == true,
        }
    end,

    -- (re-pin design §3a, decision 11; owner 2026-11-03) A reaction: a `now` function run by an observed outcome instead
    -- of a cast, so a window can open on a span only an outcome reveals (never where an aura or a usability flip fits).
    -- `who` "player" (a hit on us) or "target" (our cast or white swing); `outcome` "dodge", "parry", "block" (BLOCK and
    -- BLOCKED), "miss", "deflect", "evade" or "crit"; a spell of ours blocked fires nothing (Game/Events/Rows.lua stages
    -- DODGE, PARRY, MISS, DEFLECT and EVADE only; docs/dev/gaps.md). Outcome "swing" (who "target" only: a hit on us
    -- tells no white swing from a special) runs once per white swing of ours at its settled outcome, whatever it is;
    -- optional `hand` "main" or "off" (the hand the belief paired the swing to) filters it. Outcome "land" with who
    -- "player" (SHA-120 r3) runs at a hit that landed on us (a wound, a crit, a partly or fully blocked hit: wowsims's
    -- OutcomeLanded), at its row; no hand. Outcome "kill" (who
    -- "target" only) runs at our killing blow on a victim that yields XP (the client's grey line: a plain UnitIsTrivial
    -- false), never under the Map restriction (the GUIDs are secret); its `now` reads `victim_channel`, the key of our
    -- channel on the victim (our target) or false. Not an ability: no index,
    -- cast history, ticket, GCD or options row. The belief runs it in the `now` context at the settled outcome's time
    -- (Game/State/Families/Now.lua); the sim never sees it.
    RegisterReaction = function( self, name, data )
        assert( type( name ) == "string" and type( data ) == "table", "RegisterReaction: needs a name and a table" )
        assert( self.reactions[ name ] == nil, "RegisterReaction: " .. name .. " is already registered" )
        for id, s in pairs( class.specs ) do -- spec 0's reactions merge beside every spec's, as the windows
            assert( ( id == 0 ) == ( self.id == 0 ) or rawget( s, "reactions" ) == nil or s.reactions[ name ] == nil,
                "RegisterReaction: " .. name .. " is already registered in another spec" )
        end
        assert( data.who == "player" or data.who == "target", "RegisterReaction: " .. name .. "'s who" )
        local o = data.outcome
        assert( o == "dodge" or o == "parry" or o == "block" or o == "miss" or o == "deflect" or o == "evade" or o == "crit"
            or o == "land" or ( ( o == "swing" or o == "kill" ) and data.who == "target" ),
            "RegisterReaction: " .. name .. "'s outcome" )
        assert( data.hand == nil or data.who == "target" and ( o == "swing" or o == "land" )
            and ( data.hand == "main" or data.hand == "off" ),
            "RegisterReaction: " .. name .. "'s hand (a target swing's: main or off)" )
        assert( type( data.now ) == "function", "RegisterReaction: " .. name .. "'s now is not a function" )
        self.reactions[ name ] = { key = name, who = data.who, outcome = o, hand = data.hand, now = data.now }
    end,

    RegisterPack = function( self, name, version, import )
        self.packs[ name ] = {
            version = tonumber( version ),
            import = import:gsub("([^|])|([^|])", "%1||%2")
        }
    end,

    -- (1.0.0 settings, owner 2026-11-29) Each built-in priority's stable id, hand-written beside the generated
    -- RegisterPack blocks (a changed block would bump the pack's version): { [pack name] = "<slug>" }, lowercase,
    -- unique, never `custom-...` (custom priorities' ids), never changed. The store keys a priority's values by it.
    RegisterPackIDs = function( self, ids )
        for name, id in pairs( ids ) do
            local pack = self.packs[ name ]
            assert( pack, "RegisterPackIDs: " .. tostring( name ) .. " is not a registered pack" )
            assert( type( id ) == "string" and id:match( "^[a-z0-9][a-z0-9%-]*$" ) and not id:match( "^custom%-" ),
                "RegisterPackIDs: " .. name .. "'s id is not a lowercase slug outside custom-" )
            for other, p in pairs( class.packs ) do
                assert( other == name or p.id ~= id, "RegisterPackIDs: " .. id .. " is taken by " .. other )
            end
            for other, p in pairs( self.packs ) do
                assert( other == name or p.id ~= id, "RegisterPackIDs: " .. id .. " is taken by " .. other )
            end
            pack.id = id
        end
    end,

    -- (selectors) A kit's spec and pack chooser, after the Hekili classic branch's RegisterPackSelector: `target` is
    -- { spec = a spec key of this class, pack = a built-in priority of that spec }, `condition( tab1, tab2, tab3 )`
    -- the points per tree, run in Selectors.lua's environment (`talent.<name>.rank`, `level`, `max`, `min`) on
    -- login, a talent change and a spec change. Kept in registration order: put the specific before the general; the
    -- first that holds picks its spec (unless the player activated another for the tree) and its pack (unless the
    -- player picked one: ns.SelectPack).
    RegisterSelector = function( self, key, target, condition )
        assert( type( key ) == "string", "RegisterSelector: the key is not a string" )
        assert( type( target ) == "table" and self.specs and self.specs[ target.spec ],
            "RegisterSelector: " .. key .. "'s spec is not one of the class's" )
        assert( type( target.pack ) == "string", "RegisterSelector: " .. key .. "'s pack is not a string" )
        assert( type( condition ) == "function", "RegisterSelector: " .. key .. "'s condition is not a function" )
        self.selectors = self.selectors or {}
        insert( self.selectors, { key = key, spec = target.spec, pack = target.pack, condition = condition } )
    end,

    -- Built-in packs the class no longer ships (wowsims packs plan, Task 1): RestoreDefaults drops their saved copies
    -- and points a spec that chose one back at its default.
    RetirePacks = function( self, names )
        for _, name in ipairs( names ) do
            class.retiredPacks[ name ] = true
        end
    end,

    RegisterPriority = function( self, name, version, notes, priority )
    end,

    RegisterRanges = function( self, ... )
        if type( ... ) == "table" then
            self.ranges = ...
            return
        end

        for i = 1, select( "#", ... ) do
            insert( self.ranges, ( select( i, ... ) ) )
        end
    end,

    RegisterRangeFilter = function( self, name, func )
        self.filterName = name
        self.filter = func
    end,

    RegisterOptions = function( self, options )
        local trees = rawget( self, "trees" )
        if trees then -- the kit: every spec's options, but each spec keeps its own package (NewClass)
            for _, s in ipairs( trees ) do
                for k, v in pairs( options ) do
                    if k ~= "package" and s.options[ k ] == nil then s.options[ k ] = v end
                end
            end
            return
        end
        self.options = options
    end,

    -- A class's cost modifier (a proc that makes the next abilities cheaper, e.g. Clearcasting): the race object's
    -- RegisterCostMod signature, into the list both VirtualState's belief and the simulation read (Engine/Schema/Races.lua).
    RegisterCostMod = function( self, def )
        ns.RegisterCostMod( def )
    end,

    -- A class's GCD modifier (aura audit C12: an aura that shortens the GCD of some abilities, e.g. a 10% cut):
    -- { aura, pct, spells }, into the list both the belief and the simulation read (Engine/Schema/Races.lua).
    RegisterGcdMod = function( self, def )
        ns.RegisterGcdMod( def )
    end,

    RegisterEvent = function( self, event, func )
        RegisterEvent( event, function( ... )
            if state.spec.id == self.id or state.spec.kitID == self.id then func( ... ) end
        end )
    end,

    RegisterUnitEvent = function( self, event, unit1, unit2, func )
        RegisterUnitEvent( event, unit1, unit2, function( ... )
            if state.spec.id == self.id or state.spec.kitID == self.id then func( ... ) end
        end )
    end,

    RegisterCombatLogEvent = function( self, func )
        self:RegisterHook( "COMBAT_LOG_EVENT_UNFILTERED", func )
    end,

    RegisterCycle = function( self, func )
        self.cycle = setfenv( func, state )
    end,

    RegisterPet = function( self, token, id, spell, duration, ... )
        CommitKey( token )

        -- Prepare the main model
        local model = {
            id = type( id ) == "function" and setfenv( id, state ) or id,
            token = token,
            spell = spell,
            duration = type( duration ) == "function" and setfenv( duration, state ) or duration
        }

        -- Register the main pet token
        self.pets[ token ] = model

        -- Register copies, but avoid overwriting unrelated registrations
        local n = select( "#", ... )
        if n and n > 0 then
            for i = 1, n do
                local alias = select( i, ... )

                if self.pets[ alias ] and self.pets[ alias ] ~= model then
                    if Hekili.ActiveDebug then
                        Hekili:Debug( "RegisterPet: Alias '%s' already assigned to a different pet. Skipping for token '%s'.", tostring( alias ), tostring( token ) )
                    end
                else
                    self.pets[ alias ] = model
                end
            end
        end
    end,


    RegisterPets = function( self, pets )
        for token, data in pairs( pets ) do
            -- Forever (border batch 2, E11): a capped guardian's summons sit in the facade's totem slots past the client's
            -- five (one per summon from `slot`); mt_pet's count reads them with GetTotemInfo at the query time.
            -- Extract fields from the pet definition.
            local id = data.id
            local spell = data.spell
            local duration = data.duration
            local copy = data.copy

            -- Register the pet and handle the copy field if it exists.
            if copy then
                self:RegisterPet( token, id, spell, duration, type( copy ) == "string" and copy or unpack( copy ) )
            else
                self:RegisterPet( token, id, spell, duration )
            end
            -- Forever (content API 5): `cap` makes it a guardian the belief counts per summon (Game/State/Families/Pets.lua)
            self.pets[ token ].cap = data.cap
            if data.cap then
                self.pets[ token ].slot = 6 + guardianSlots
                guardianSlots = guardianSlots + data.cap
            end
        end
    end,

    RegisterTotem = function( self, token, id, ... )
        -- Register the primary totem.
        self.totems[ token ] = id
        self.totems[ id ] = token

        -- Handle copies if provided.
        local n = select( "#", ... )
        if n and n > 0 then
            for i = 1, n do
                local copy = select( i, ... )
                self.totems[ copy ] = id
                self.totems[ id ] = copy
            end
        end

        -- Commit the primary token.
        CommitKey( token )
    end,

    RegisterTotems = function( self, totems )
        for token, data in pairs( totems ) do
            local id = data.id
            local copy = data.copy

            -- Register the primary totem.
            self.totems[ token ] = id
            self.totems[ id ] = token

            -- Register any copies (aliases).
            if copy then
                if type( copy ) == "string" then
                    self.totems[ copy ] = id
                    self.totems[ id ] = copy
                elseif type( copy ) == "table" then
                    for _, alias in ipairs( copy ) do
                        self.totems[ alias ] = token
                    end
                end
            end

            CommitKey( token )
        end
    end,

    -- Forever (lane 6, L1827 row 5): the belief's `totem.<element>` and summonTotem's element names, each the client
    -- totem slot it fills, `{ [element] = { slot = n } }` (the registry's `totem` rows, Engine/Schema/Fields.lua).
    RegisterTotemSlots = function( self, slots )
        for element, data in pairs( slots ) do
            ns.Fields.CheckEntry( "totem", self, element, data, "slot" )
            self.totemSlots[ element ] = data.slot
        end
    end,

    -- The spec's setting `info[ #info ]` (an AceConfig path) through the settings store (Engine/Settings.lua): its
    -- value under the spec's selected priority, and a write there.
    GetSetting = function( self, info )
        local entry = ns.SettingEntry( self.id, info[ #info ] )
        local sp = rawget( Hekili.Engine.settings.specs, self.id )
        return entry and Hekili.Engine.SettingValue( sp, entry, ns.PackID( sp and sp.package ) )
    end,

    SetSetting = function( self, info, val )
        ns.SetSpecSetting( self.id, info[ #info ], val )
    end,

    -- option should be an AceOption table.
    -- Beside AceConfig's keys, `option` may carry (each taken out of it here, and checked: a bad one raises at load):
    --   section  { name, desc }: the card the setting sits in (the options page opens it before the setting)
    --   advanced true: an advanced setting (shown when the page shows advanced settings)
    --   defaults { [priority id] = value }: that priority's default instead of `value`; each value of `value`'s type
    --            (a choice's: one of its candidates); `value` itself is never a table
    --   unit     the unit KIND the value is in ("seconds", "percent", "combo_points", or a power: "energy",
    --            "rage", "mana", "focus", "runic_power"; Options/SettingsPage.lua P.UNITS), never a translated word:
    --            the settings page names it in the player's language (a power by the client's own name)
    --   item     an item id: the item the setting is for; the label draws it as that item's icon + name
    --   spell    an ability key: the label shows that ability's icon + name (a spell's, an item ability's list label);
    --            a name inside a phrase is written as the kit's token ("Maintain {spell:6343}"), never typed
    --   spells   a choice's { [value] = ability key }: that value's entry shows the ability's icon + name
    RegisterSetting = function( self, key, value, option, ... )
        local trees = rawget( self, "trees" )
        if trees then -- the kit: every supported spec (or the specs named after `option`), each with its own option table
            local only = select( "#", ... ) > 0 and { ... } or nil
            for _, k in ipairs( only or {} ) do
                if not self.specs[ k ] then error( "RegisterSetting " .. key .. ": no spec " .. tostring( k ), 2 ) end
            end
            for _, s in ipairs( trees ) do
                local wanted = not only and not s.unsupported
                for _, k in ipairs( only or {} ) do if k == s.key then wanted = true end end
                if wanted then
                    local o = {}
                    for k, v in pairs( option ) do o[ k ] = v end
                    s:RegisterSetting( key, value, o )
                end
            end
            return
        end

        CommitKey( key )

        local function bad( why ) error( "RegisterSetting " .. key .. ": " .. why, 3 ) end
        if type( value ) == "table" or type( value ) == "function" then bad( "the default is a " .. type( value ) .. " (per-priority defaults go in `defaults`)" ) end

        -- the store's and the page's fields, taken out: AceConfig rejects unknown keys
        local section, advanced, defaults, unit, spell, spells = option.section, option.advanced, option.defaults, option.unit, option.spell, option.spells
        option.section, option.advanced, option.defaults, option.unit, option.spell, option.spells = nil, nil, nil, nil, nil, nil
        local item = option.item -- (owner 11-30) the item the setting is for: the settings page draws it (icon + name)
        option.item = nil
        -- (owner 2026-11-29) a health threshold (ns.HealthOption) is common to the spec's priorities, a talent's too
        local healthCommon = ns.COMMON_OPTION and option[ ns.COMMON_OPTION ]
        if ns.COMMON_OPTION then option[ ns.COMMON_OPTION ] = nil end
        -- the page honours `hidden` (SettingsPageView P.OwnHidden) and the priority scope, never a setting's own `disabled`
        if option.disabled ~= nil then bad( "`disabled` is not honoured by the settings page (use `hidden`)" ) end
        if option.sim ~= nil then bad( "`sim` is gone: the harness sets its values on its own profile" ) end

        -- a choice (`select`): its default and each per-priority default must be candidates (keys of `values`)
        local values = option.type == "select" and type( option.values ) == "table" and option.values
        local function candidate( v )
            if values and values[ v ] == nil then bad( tostring( v ) .. " is not one of its values" ) end
        end
        candidate( value )

        if advanced ~= nil and type( advanced ) ~= "boolean" then bad( "advanced is not a boolean" ) end
        local units = ns.SettingsPage and ns.SettingsPage.UNITS
        if unit ~= nil and units and not units[ unit ] then bad( ( "unit %q is not a unit kind" ):format( tostring( unit ) ) ) end
        if item ~= nil and ( type( item ) ~= "number" or item < 1 or item % 1 ~= 0 ) then bad( "item is not an item id" ) end
        if spell ~= nil and ( type( spell ) ~= "string" or spell == "" ) then bad( "spell is not an ability key" ) end
        if spells ~= nil then
            if not values or type( spells ) ~= "table" then bad( "spells is not a choice's table" ) end
            for v, k in pairs( spells ) do
                candidate( v )
                if type( k ) ~= "string" or k == "" then bad( "spells[" .. tostring( v ) .. "] is not an ability key" ) end
            end
        end
        if defaults ~= nil then
            if type( defaults ) ~= "table" then bad( "defaults is not a table" ) end
            for p, v in pairs( defaults ) do
                if type( p ) ~= "string" then bad( "a defaults key is not a priority id" ) end
                if type( v ) ~= type( value ) then bad( "defaults[" .. p .. "] is not a " .. type( value ) ) end
                candidate( v )
            end
        end
        local entry = {
            name = key,
            default = value,
            defaults = defaults,
            -- saved per spec: the shared content's, and every health threshold (Engine/Schema/Shared.lua)
            common = ( ns.commonSettings and ns.commonSettings[ key ] or healthCommon ) and true or nil,
            advanced = advanced,
            unit = unit,
            item = item,
            section = section,
            spell = spell,
            spells = spells,
            info = option
        }
        table.insert( self.settings, entry )

        option.order = 100 + #self.settings

        option.get = option.get or function()
            local sp = rawget( Hekili.Engine.settings.specs, self.id )
            return Hekili.Engine.SettingValue( sp, entry, ns.PackID( sp and sp.package ) )
        end

        option.set = option.set or function( _, val )
            ns.SetSpecSetting( self.id, key, val )
        end
    end,

    -- (1.2.0 presets, L2328) A built-in preset of the spec: `name` (English, the key; the pack's string table labels
    -- it, as a priority's name) and `preset` { settings = { [key] = value }, packSettings = { [priority id] = { [key] =
    -- value } }, potion = key, desc = one line for the picker's tooltip (the pack's L[...]) }, the store's shape (Engine/Settings.lua). Never saved: the code declares it each version, under the
    -- core's Default (everything unset). On the kit: every supported spec, or the specs whose keys follow `preset`.
    RegisterPreset = function( self, name, preset, ... )
        local trees = rawget( self, "trees" )
        if trees then
            local only = select( "#", ... ) > 0 and { ... } or nil
            for _, s in ipairs( trees ) do
                local wanted = not only and not s.unsupported
                for _, k in ipairs( only or {} ) do if k == s.key then wanted = true end end
                -- the kit's own priorities carry their ids before class.packs is merged (a pack file's load)
                if wanted then rawset( s, "kitPacks", self.packs ); s:RegisterPreset( name, preset ) end
            end
            return
        end
        if type( name ) ~= "string" or name == "" or name:lower() == ns.PRESET_DEFAULT:lower() then
            error( "RegisterPreset: " .. tostring( name ) .. " is not a preset name", 2 )
        end
        if type( preset ) ~= "table" or ( Hekili.Engine and not Hekili.Engine.ValidPreset( { settings = preset.settings, packSettings = preset.packSettings, potion = preset.potion, store = 0 } ) ) then -- (the schema-only test loader has no Settings.lua)
            error( "RegisterPreset " .. name .. ": not { settings, packSettings, potion } of plain values", 2 )
        end
        -- (review M6) an author's mistake fails at load: a name taken (any case), a setting or priority not registered
        for _, p in ipairs( rawget( self, "presets" ) or {} ) do
            if p.name:lower() == name:lower() then error( "RegisterPreset: " .. name .. " is registered already", 2 ) end
        end
        local function known( t, depth )
            for k, v in pairs( t or {} ) do
                if depth > 1 then
                    local id = false
                    for _, pk in pairs( class.packs ) do id = id or pk.id == k end
                    for _, pk in pairs( rawget( self, "kitPacks" ) or {} ) do id = id or pk.id == k end
                    if not id then error( "RegisterPreset " .. name .. ": no priority has the id " .. tostring( k ), 3 ) end
                    known( v, 1 )
                elseif not ns.SettingEntry( nil, k, self ) then
                    error( "RegisterPreset " .. name .. ": " .. tostring( k ) .. " is not a registered setting", 3 )
                end
            end
        end
        known( preset.settings, 1 )
        known( preset.packSettings, 2 )
        local list = rawget( self, "presets" ) or {}
        rawset( self, "presets", list )
        list[ #list + 1 ] = { name = name, settings = preset.settings, packSettings = preset.packSettings, potion = preset.potion, desc = preset.desc }
    end,

    -- (L1808, owner "Setting per line") The option of a defensive line's player-health threshold, for RegisterSetting:
    -- a 1-100 slider the line reads as `settings.<key>` (`health.pct<=settings.<key>`); its text names `ability` by
    -- its name in the client (read when the options open), and `qualifier`'s (an ability key) after it when given.
    HealthOption = function( self, ability, qualifier )
        return ns.HealthOption( ability, qualifier )
    end,

    -- For faster variables.
    RegisterVariable = function( self, key, func )
        CommitKey( key )
        self.variables[ key ] = setfenv( func, state )
    end,
}

-- The mixin crosses files: Engine/Schema/Spec/*.lua add their methods to it (before All.lua builds spec 0).
ns.SpecMixin = HekiliSpecMixin

--- Spec `specID`'s registration of setting `key` (RegisterSetting's entry), or nil; `spec` the spec when the caller has
--- it. Options, chat commands and the store's writes only: never per update.
function ns.SettingEntry( specID, key, spec )
    spec = spec or class.specs[ specID ]
    for _, e in ipairs( spec and spec.settings or {} ) do
        if e.name == key then return e end
    end
end

--- Saves `value` (nil: back to the default) as spec `specID`'s setting `key` under priority `pack` (default: its
--- selected one; a common setting: on the spec) through the settings store, and refreshes the effective values and the
--- belief's copy. True when it was saved.
function ns.SetSpecSetting( specID, key, value, pack )
    local entry = ns.SettingEntry( specID, key )
    local sp = entry and rawget( Hekili.Engine.settings.specs, specID )
    if not entry or not Hekili.Engine.SetSetting( sp, entry, ns.PackID( pack or ( sp and sp.package ) ), value ) then return false end
    Hekili:SettingsChanged()
    return true
end


-- ns.addToggle and ns.addSetting (uncalled; they wrote "Toggle State: "/"Class Option: " keys onto the profile root)
-- removed with the profile port (Task 6): the engine no longer holds the AceDB table.


ns.addWhitespace = function( name, size )

    table.insert( class.settings, {
        name = name,
        option = {
            name = " ",
            type = "description",
            desc = " ",
            width = size
        }
    } )

end


ns.addHook = function( hook, func )
    insert( class.hooks[ hook ], func )
end


do
    local inProgress = {}
    local vars = {}

    local function load_args( ... )
        local count = select( "#", ... )
        if count == 0 then return end

        for i = 1, count do
            vars[ i ] = select( i, ... )
        end
    end

    ns.callHook = function( event, ... )
        if not class.hooks[ event ] or inProgress[ event ] then return ... end
        wipe( vars )
        load_args( ... )

        inProgress[ event ] = true
        for i, hook in ipairs( class.hooks[ event ] ) do
            load_args( hook( unpack( vars ) ) )
        end
        inProgress[ event ] = nil

        return unpack( vars )
    end
end


ns.registerCustomVariable = function( var, default )
    state[ var ] = default
end




ns.setClass = function( name )
    -- deprecated.
end


function ns.setRange( value )
    class.range = value
end


local function storeAbilityElements( key, values )

    local ability = class.abilities[ key ]

    if not ability then
        ns.Error( "storeAbilityElements( " .. key .. " ) - no such ability in abilities table." )
        return
    end

    for k, v in pairs( values ) do
        ability.elem[ k ] = type( v ) == "function" and setfenv( v, state ) or v
    end

end
ns.storeAbilityElements = storeAbilityElements


local function modifyElement( t, k, elem, value )

    local entry = class[ t ][ k ]

    if not entry then
        ns.Error( "modifyElement() - no such key '" .. k .. "' in '" .. t .. "' table." )
        return
    end

    if type( value ) == "function" then
        entry.mods[ elem ] = setfenv( value, Hekili.State )
    else
        entry.elem[ elem ] = value
    end

end
ns.modifyElement = modifyElement



function Hekili:GetAbilityInfo( index )

    local ability = class.abilities[ index ]

    if not ability then return end

    -- Decide if more details are needed later.
    return ability.id, ability.name, ability.key, ability.item
end

class.interrupts = {}


local function addPet( key, permanent )
    state.pet[ key ] = rawget( state.pet, key ) or {}
    state.pet[ key ].name = key
    state.pet[ key ].expires = 0

    ns.commitKey( key )
end
ns.addPet = addPet


local function addStance( key, spellID )
    class.stances[ key ] = spellID
    ns.commitKey( key )
end
ns.addStance = addStance


local function setRole( key )

    for k,v in pairs( state.role ) do
        state.role[ k ] = nil
    end

    state.role[ key ] = true

end
ns.setRole = setRole
