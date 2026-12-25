-- Options/Profile.lua (restructure plan, Task 6): Options owns the AceDB profile and hands it to the engine through
-- Hekili.Engine.Configure. Moved from Engine/Sim/Core.lua (OnInitialize's DB block, ReInitialize, Toggle) so the
-- engine never names Hekili.DB.

local addon, ns = ...
local Hekili = _G[ addon ]

local Engine = Hekili.Engine

-- AceDB profile callbacks: the engine sees the new profile before the refresh.
function Hekili:ProfileChanged()
    ns.PriorityTab.DropQuestion()
    Engine.Configure( self.DB.profile )
    self:ProvidersChanged() -- the new profile's Interrupt Timing (the cast band's edge, L2110)
    self:TotalRefresh()
    ns.UI.BarGlow.Apply()
end


-- Called from OnInitialize (1x): the saved variables, LibDualSpec, the profile callbacks and the options table.
function Hekili:InitializeProfile()
    self.DB = LibStub( "AceDB-3.0" ):New( "HekiliDB", self:GetDefaults(), true )

    self.Options = self:GetOptions()
    local profiles = LibStub( "AceDBOptions-3.0" ):GetOptionsTable( self.DB )

    -- Reimplement LibDualSpec; some folks want different layouts w/ specs of the same class
    local LDS = LibStub( "LibDualSpec-1.0" )
    LDS:EnhanceDatabase( self.DB, "Hekili" )
    LDS:EnhanceOptions( profiles, self.DB )
    -- a copy: every addon has the libraries' own tables in its options, and the pages' look is written into ours
    self.Options.args.profiles = {
        type = "group",
        name = profiles.name,
        desc = profiles.desc,
        handler = profiles.handler,
        args = ns.tableCopy( profiles.args ),
        plugins = ns.tableCopy( profiles.plugins ),
    }

    -- After EnhanceDatabase: it may switch to the spec's profile before the callbacks below exist.
    Engine.Configure( self.DB.profile )

    -- (1.2.0 presets, L2328) a profile reset keeps every spec's saved presets; the live values go back to the defaults,
    -- so none is selected. A copy (it resets through the library's own function) takes the source's.
    local reset = self.DB.ResetProfile
    self.DB.ResetProfile = function( db, noChildren, noCallbacks )
        local kept = {}
        for id, sp in pairs( db.profile.specs or {} ) do
            local pr = type( sp ) == "table" and rawget( sp, "presets" )
            if type( pr ) == "table" and type( pr.list ) == "table" and next( pr.list ) then kept[ id ] = pr.list end
        end
        reset( db, noChildren, true )
        for id, list in pairs( kept ) do
            local sp = rawget( db.profile.specs, id ) or {} -- another class's spec has no defaults here
            db.profile.specs[ id ] = sp
            sp.presets = { list = list }
        end
        if not noCallbacks then db.callbacks:Fire( "OnProfileReset", db ) end
    end

    self.DB.RegisterCallback( self, "OnProfileChanged", "ProfileChanged" )
    self.DB.RegisterCallback( self, "OnProfileCopied", "ProfileChanged" )
    self.DB.RegisterCallback( self, "OnProfileReset", "ProfileChanged" )

    local AceConfig = LibStub( "AceConfig-3.0" )
    AceConfig:RegisterOptionsTable( "Hekili", self.Options )
end


function Hekili:ReInitialize()
    self:OverrideBinds()
    self:RestoreDefaults()

    self:RunOneTimeFixes()

    self.PendingSpecializationChange = true

    ns.callHook( "onInitialize" )

    if self.DB.profile.enabled == false and self.DB.profile.AutoDisabled then
        self.DB.profile.AutoDisabled = nil
        self.DB.profile.enabled = true
        Engine.Configure( self.DB.profile )
        self:Enable()
    end
end


function Hekili:Toggle()
    self.DB.profile.enabled = not self.DB.profile.enabled
    Engine.Configure( self.DB.profile )

    if self.DB.profile.enabled then
        self:Enable()
    else
        self:Disable()
    end

    self:UpdateDisplayVisibility()
end
