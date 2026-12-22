-- Engine/Schema/Threat.lua: the `threat` state table on the `all` pseudo-spec (moved from Engine/Schema/Spec.lua).

local addon, ns = ...
local Facade = ns.Facade
local UnitCanAttack, UnitExists, UnitIsUnit = Facade.UnitCanAttack, Facade.UnitExists, Facade.UnitIsUnit
local UnitThreatSituation, issecretvalue = Facade.UnitThreatSituation, Facade.issecretvalue
local Hekili = _G[addon]
local L = ns.L

local all = Hekili.Class.specs[0]

-- Threat (tank design §2), read on demand through the facade's plain rows, a secret answer as 0 or false:
-- `situation` UnitThreatSituation( "player", "target" ) (0-3); `on_me` the hostile target attacks us; `lost` the
-- hostile target attacks someone else (a friendly or secret UnitCanAttack: neither); `loose` the hostiles attacking
-- someone else (UnitThreatSituation's second value, border batch 2). No caching, no allocation. Every name is
-- upvalued: Register's setfenv( __index, state ) leaves upvalues alone.

local function plain(v)
    if issecretvalue(v) then
        return nil
    end
    return v
end

all:RegisterStateTable(
    "threat",
    setmetatable({}, {
        __index = function(t, k)
            if k == "situation" then
                return plain(UnitThreatSituation("player", "target")) or 0
            elseif k == "on_me" then
                return plain(UnitCanAttack("player", "target")) == true
                    and plain(UnitIsUnit("targettarget", "player")) == true
            elseif k == "lost" then
                return plain(UnitCanAttack("player", "target")) == true
                    and plain(UnitExists("targettarget")) == true
                    and plain(UnitIsUnit("targettarget", "player")) == false
            elseif k == "loose" then
                return (select(2, UnitThreatSituation("player", "target"))) or 0
            end
        end,
    }),
    {
        label = L["Threat"],
        doc = L["Who your enemies attack, and how close you are to being attacked."],
        category = L["Threat"],
        fields = {
            situation = {
                label = L["Threat Level"],
                doc = L["How your threat stands on your target, from 0 to 3. At 3 it attacks you and will go on."],
                type = "number",
            },
            on_me = {
                label = L["Target Attacks You"],
                doc = L["Yes while your target attacks you."],
                type = "bool",
                say = { yes = L["Your target attacks you"], no = L["Your target does not attack you"] },
            },
            lost = {
                label = L["Target Attacks Someone Else"],
                doc = L["Yes while your target attacks someone else."],
                type = "bool",
                say = {
                    yes = L["Your target attacks someone else"],
                    no = L["Your target does not attack someone else"],
                },
            },
            loose = {
                label = L["Enemies on Others"],
                doc = L["How many enemies attack someone else."],
                type = "count",
            },
        },
    }
)
