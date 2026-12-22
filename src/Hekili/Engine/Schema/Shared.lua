-- Engine/Schema/Shared.lua
-- Shared content (shared-content spec §3). `Hekili:NewShared()` returns a registration object the content files
-- (Hekili_Shared/Shared/<File>.lua) use like a race pack's (Engine/Schema/Races.lua): RegisterAbility, RegisterAura,
-- RegisterResourceMod, RegisterCostMod, RegisterRegenMod, RegisterStateExpr and RegisterTtdLines. Always live, for
-- every class and race, into the shared `all` spec, whose entries the class's own win in the merge (Engine/Schema/Spec/Activation.lua) and a race pack's replace
-- (ns.applyRace).

local addon, ns = ...
local Hekili = _G[addon]
local L = ns.L -- top level: tools/locales.py reads a file's strings only with this line (the locales load first)

local function all()
    return Hekili.Class.specs[0]
end

-- [class token] = pct: Shared:RegisterTtdLines' table, read by the time-to-die hints (Engine/Sim/Targets.lua). Held
-- here, so content registers without the simulation loaded.
ns.ttdLines = {}

local Shared = {}
Shared.__index = Shared

function Shared:RegisterAbility(key, def)
    all():RegisterAbility(key, def)
end

function Shared:RegisterAura(key, def)
    all():RegisterAura(key, def)
end

function Shared:RegisterStateExpr(key, func, words)
    all():RegisterStateExpr(key, func, words)
end

--- { max = pct }: every resource the loaded class registered gets pct more maximum (the race object's signature).
function Shared:RegisterResourceMod(def)
    if type(def.max) == "number" then
        -- ns.raceMods comes from Engine\Races.lua, which Hekili.toc loads before this file (line 51 before 55).
        local m = ns.raceMods.maxMods
        m[#m + 1] = { pct = def.max }
    end
end

function Shared:RegisterCostMod(def)
    ns.RegisterCostMod(def)
end

--- A regen entry on resource `def.resource` while the player's aura `def.aura` is up, for every class that has the
--- resource (the race object's RegisterRegenMod signature: Races.lua, read by Tracked.lua).
function Shared:RegisterRegenMod(def)
    if type(def.resource) == "string" and type(def.aura) == "string" then
        local m = ns.raceMods.regenMods
        m[#m + 1] = def
    end
end

--- { [class token] = pct }: each class's default execute line, no talents (lane B8, owner L1658): the core hints the
--- highest line present in the group to the time-to-die library (Engine/Sim/Targets.lua). A later call adds or replaces.
function Shared:RegisterTtdLines(def)
    for token, pct in pairs(def) do
        if type(token) == "string" and type(pct) == "number" then
            ns.ttdLines[token] = pct
        end
    end
end

-- { key, default, option, own }: Shared:RegisterSetting's settings, registered on every spec of the class when its kit
-- is built (Spec/Kits.lua NewClass: the shared content loads before the class pack).
ns.sharedSettings = {}
-- [key] = true: a shared content setting, common to the spec's priorities (saved per spec, Engine/Settings.lua)
ns.commonSettings = {}
-- (owner 2026-11-29) the key ns.HealthOption marks its option with (its value: the ability key): a defensive health
-- threshold is common to the spec's priorities too (Spec.lua RegisterSetting: except a talent's off its tree). A table
-- key, private to the core (a pack cannot write it); a pack's copy of the option carries it.
ns.COMMON_OPTION = {}
-- [an option's name function] = function() return its settings card label end: shorter than the name (ns.HealthOption)
ns.shortNames = setmetatable({}, { __mode = "k" })

--- (L1808) A spec setting every pack may read (a line the translator emits in every pack: the Healthstone's): kept
--- here and registered on each of the class's specs, as the kit's own RegisterSetting with no spec list. The settings
--- page puts it on the Consumables card; `own` true (TRK-3: a threshold that is no consumable's) on the spec's own card.
function Shared:RegisterSetting(key, value, option, own)
    local s = ns.sharedSettings
    s[#s + 1] = { key = key, default = value, option = option, own = own }
    -- a threshold whose content gave it its own name (TRK-3): that name is the card's short label too
    if option and option[ns.COMMON_OPTION] and not ns.shortNames[option.name] then
        ns.shortNames[option.name] = option.name
    end
    ns.commonSettings[key] = true
end

--- (L1808, owner "Setting per line") A defensive line's player-health threshold setting's option (RegisterSetting's
--- `option`; spec:HealthOption and shared:HealthOption): a 1-100 slider, read by the line as `settings.<key>`; its
--- name and text name ability `ability` (the client's name, read when the options open; the key until it loads), and
--- `qualifier`, an ability key too, in parentheses after it when given (two sliders of one ability on a page: the
--- form each is for). A fresh table each call (load only). The registry is read when the options ask, not here.
--- The line fires once the health is under the setting: the reading comes in 1% steps, each read at its middle.
--- Common to the spec's priorities (saved per spec, owner 2026-11-29): ns.COMMON_OPTION marks it.
function ns.HealthOption(ability, qualifier)
    local function named(key)
        local a = Hekili.Class.abilities[key]
        return a and a.name or key
    end
    -- (owner 11-30) a short noun phrase; the tooltip says what and when. `name` keeps the form where one list can show
    -- two of them (the old AceConfig page, /hekili set); `shortName` is the settings card's, whose title says the form.
    local function short()
        return string.format(L["%s Threshold"], named(ability))
    end
    local option = {
        [ns.COMMON_OPTION] = true,
        spell = ability, -- the label's icon + name (RegisterSetting's `spell`)
        type = "range",
        min = 1,
        max = 100,
        step = 1,
        width = "full",
        name = function()
            if qualifier then
                return string.format(L["%s Threshold (%s)"], named(ability), named(qualifier))
            end
            return short()
        end,
        desc = function()
            local what = qualifier
                    and string.format(
                        L["Recommend %s in the Defensives display when your health falls below this percent while in %s."],
                        named(ability),
                        named(qualifier)
                    )
                or string.format(
                    L["Recommend %s in the Defensives display when your health falls below this percent."],
                    named(ability)
                )
            return what
                .. " "
                .. L["Hekili reads your health in whole percents, and only while the game shows it in combat."]
        end,
    }
    -- keyed by its name function, which every copy of the option shares (the kit's per-spec copies, a pack's section
    -- copy); not a key of the option: AceConfigRegistry refuses unknown ones
    ns.shortNames[option.name] = short
    return option
end

--- ns.HealthOption, for a shared line's setting.
function Shared:HealthOption(ability, qualifier)
    return ns.HealthOption(ability, qualifier)
end

function Hekili:NewShared()
    return setmetatable({}, Shared)
end
