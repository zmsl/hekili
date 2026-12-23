-- Options.lua
-- Everything related to building/configuring options.

local addon, ns = ...
local Facade = ns.Facade
local CreateFrame = Facade.CreateFrame
local C_ClassColor, C_SpecializationInfo, C_Spell = Facade.C_ClassColor, Facade.C_SpecializationInfo, Facade.C_Spell
local GetBindingKey, GetCVar, GetFramerate, GetRealmName =
    Facade.GetBindingKey, Facade.GetCVar, Facade.GetFramerate, Facade.GetRealmName
local GetSpecializationInfoByID, InCombatLockdown, UnitClass, UnitEffectiveLevel =
    Facade.GetSpecializationInfoByID, Facade.InCombatLockdown, Facade.UnitClass, Facade.UnitEffectiveLevel
local C_VideoOptions, UnitLevel, UnitName = Facade.C_VideoOptions, Facade.UnitLevel, Facade.UnitName
local Hekili = _G[addon]
local L = ns.L

local Registry = Hekili.Engine.Registry
local scripts = Hekili.Scripts
local Status = Hekili.Engine.Output.status

local format, lower, match = string.format, string.lower, string.match
local insert, remove, sort, wipe = table.insert, table.remove, table.sort, table.wipe
local UnitBuff, UnitDebuff, SkeletonHandler = ns.UnitBuff, ns.UnitDebuff, ns.SkeletonHandler
local callHook = ns.callHook
local SpaceOut = ns.SpaceOut
local formatKey, orderedPairs, tableCopy, GetItemInfo, RangeType =
    ns.formatKey, ns.orderedPairs, ns.tableCopy, ns.CachedGetItemInfo, ns.RangeType

-- Atlas/Textures
local AtlasToString, GetAtlasFile, GetAtlasCoords = ns.AtlasToString, ns.GetAtlasFile, ns.GetAtlasCoords

-- Options Functions
local TableToString, StringToTable, SerializeActionPack, DeserializeActionPack, SerializeStyle, DeserializeStyle

local ACD = LibStub("AceConfigDialog-3.0")
local LDBIcon = LibStub("LibDBIcon-1.0", true)
local LSM = LibStub("LibSharedMedia-3.0")

local NewFeature = "|TInterface\\OptionsFrame\\UI-OptionsFrame-NewFeatureIcon:0|t"
local GreenPlus = "Interface\\AddOns\\Hekili\\Textures\\GreenPlus"
local RedX = "Interface\\AddOns\\Hekili\\Textures\\RedX"
local BlizzBlue = "|cFF00B4FF"
local Bullet = AtlasToString("characterupdate_arrow-bullet-point")

-- A resource key's name as the client shows it: its power token's global string ("RAGE": "Rage", "COMBO_POINTS"), a
-- plain localized constant; the key itself when the client has none.
local function PowerName(key)
    local s = _G[key:upper()]
    return type(s) == "string" and s or key
end
local ClassColor = C_ClassColor.GetClassColor(Registry.ClassFile())

local GetSpellDescription = C_Spell.GetSpellDescription

-- The built-in actions and item slots are registered with English bracketed names (Engine/Schema/Spec.lua's
-- `[Wait]`, Hekili_Shared's `[Trinket #1]`); the options translate the bracketed word where they show one.
local actionWords = {
    ["Call Action List"] = L["Call Action List"],
    ["Cancel Action"] = L["Cancel Action"],
    ["Cancel Buff"] = L["Cancel Buff"],
    ["Healthstone"] = L["Healthstone"],
    ["Null Cooldown"] = L["Null Cooldown"],
    ["Pool Resource"] = L["Pool Resource"],
    ["Potion"] = L["Potion"],
    ["Run Action List"] = L["Run Action List"],
    ["Trinket #1"] = L["Trinket #1"],
    ["Trinket #2"] = L["Trinket #2"],
    ["Use Items"] = L["Use Items"],
    ["Variable"] = L["Variable"],
    ["Wait"] = L["Wait"],
}

local function actionLabel(text)
    if type(text) ~= "string" then
        return text
    end
    return (
        text:gsub("%[([^%]|]+)%]", function(word)
            local shown = actionWords[word]
            if shown then
                return "[" .. shown .. "]"
            end
        end)
    )
end

-- Registry.AbilityList() as the options show it: the same keys, the bracketed names translated.
local function AbilityList()
    local shown = {}
    for k, v in pairs(Registry.AbilityList()) do
        shown[k] = actionLabel(v)
    end
    return shown
end

-- One entry of AbilityList(), without copying the whole list (the options look entries up once per ability).
local function AbilityLabel(key)
    return actionLabel(Registry.AbilityList()[key])
end

-- The player-facing name of an ability's toggle, as the Require Toggle dropdown lists it (the raw key when unknown).
local toggleLabels = {
    cooldowns = L["Cooldowns"],
    minor_cooldowns = L["Minor CDs"],
    defensives = L["Defensives"],
    interrupts = L["Interrupts"],
    potions = L["Potions"],
    custom1 = L["Custom 1"],
    custom2 = L["Custom 2"],
}
-- A pack setting for the old options page: its name, description and drop-down entries carry the kit's {spell:id} /
-- {item:id} tokens (the settings page draws icon + name), which this page shows as the client's plain names, read when
-- the page draws. A copy: the settings page reads the registration's own table.
local function PlainTokens(info)
    local function tokened(v) -- text with a token, or a function (read when drawn: its text may have one)
        if type(v) == "function" then
            return true
        end
        if type(v) == "string" then
            return v:find("{%a+:[^}]*}") ~= nil
        end
        if type(v) == "table" then
            for _, text in pairs(v) do
                if tokened(text) then
                    return true
                end
            end
        end
        return false
    end
    local function plain(v)
        if type(v) == "function" then
            return function(...)
                return plain(v(...))
            end
        end
        if type(v) == "string" then
            return (Hekili:ResolveTokens(v, "plain"))
        end
        if type(v) == "table" then
            local t = {}
            for key, text in pairs(v) do
                t[key] = plain(text)
            end
            return t
        end
        return v
    end
    local out
    for _, field in ipairs({ "name", "desc", "values" }) do
        if tokened(info[field]) then
            if not out then
                out = {}
                for k, v in pairs(info) do
                    out[k] = v
                end
            end
            out[field] = plain(info[field])
        end
    end
    return out or info
end

local function toggleLabel(key)
    return toggleLabels[key] or key
end

local GetSpecialization = C_SpecializationInfo.GetSpecialization
local GetSpecializationInfo = C_SpecializationInfo.GetSpecializationInfo

-- Classic's settings, flat on the display table before every style had its own subtable (display styles plan, Task 2b).
local legacyClassic = {
    "primaryWidth",
    "primaryHeight",
    "zoom",
    "keepAspectRatio",
    "queue",
    "border",
    "range",
    "glow",
    "captions",
    "indicators",
    "targets",
    "delays",
    "keybindings",
}

local function mergeKey(into, k, v)
    if type(v) == "table" and type(into[k]) == "table" then
        for k2, v2 in pairs(v) do
            mergeKey(into[k], k2, v2)
        end
    else
        into[k] = v
    end
end

-- Moves a display's flat classic fields under `classic`. AceDB has already filled `classic` from the defaults, so a
-- flat field is the sign of an older profile; its values win over the defaults (a saved table holds only changes).
local function migrateDisplay(conf)
    for _, k in ipairs(legacyClassic) do
        local v = rawget(conf, k)
        if v ~= nil then
            conf.classic = conf.classic or {}
            mergeKey(conf.classic, k, v)
            conf[k] = nil
        end
    end
    -- the timeline's nextOffset (the next box's x) became the gap after the now circle (timeline focus plan, Task 2b)
    local tl = rawget(conf, "timeline")
    if type(tl) == "table" and rawget(tl, "nextOffset") ~= nil then
        tl.gap = tl.nextOffset - (tl.nowSize or ns.UI.Styles.timeline.defaults.nowSize)
        tl.nextOffset = nil
    end
end

-- The Minor Cooldowns toggle was saved as `essences` (upstream's name). Its presence marks an older profile, since the
-- defaults no longer have it; its saved fields win over the defaults AceDB put in `minor_cooldowns`.
local function migrateToggles(profile)
    local toggles = profile.toggles
    local old = rawget(toggles, "essences")
    if type(old) == "table" then
        local new = toggles.minor_cooldowns
        for _, k in ipairs({ "key", "value", "separate", "override" }) do
            if old[k] ~= nil then
                new[k] = old[k]
            end
        end
        toggles.essences = nil
    end
    for _, spec in pairs(profile.specs) do
        for _, kind in ipairs({ "abilities", "items" }) do
            for _, option in pairs(type(spec) == "table" and rawget(spec, kind) or {}) do
                if type(option) == "table" and option.toggle == "essences" then
                    option.toggle = "minor_cooldowns"
                end
            end
        end
    end
end

function Hekili:RunOneTimeFixes()
    local profile = Hekili.DB.profile
    if not profile then
        return
    end

    -- not a runOnce fix either: an imported or copied older profile can bring `essences` back
    migrateToggles(profile)

    -- not a runOnce fix: an imported or copied older display can bring flat fields back
    for _, conf in pairs(profile.displays) do
        if type(conf) == "table" then
            migrateDisplay(conf)
        end
    end
end

local displayTemplate = {
    enabled = true,
    style = "classic", -- the renderer that draws the display (UI/Styles.lua); GetDefaults adds each style's subtable

    numIcons = 4,
    forecastPeriod = 15,

    frameStrata = "LOW",
    frameLevel = 10,

    elvuiCooldown = false,
    hideOmniCC = false,

    visibility = {
        advanced = false,

        mode = {
            aoe = true,
            automatic = true,
            dual = true,
            single = true,
            reactive = true,
        },

        pve = {
            alpha = 1,
            always = 1,
            target = 1,
            combat = 1,
            combatTarget = 1,
            hideMounted = false,
        },

        pvp = {
            alpha = 1,
            always = 1,
            target = 1,
            combat = 1,
            combatTarget = 1,
            hideMounted = false,
        },
    },

    truth = { enabled = false, swipes = true, edge = true, confirm = false }, -- the Modern layer (UI/Truth.lua): core's, on every style (Modern display spec §5.1, §7)
}

-- A style's defaults subtable and option tab are keyed by its name, so a style may not take a core display field
-- (displayTemplate's, or one the built-in displays set) or a core option tab.
local coreDisplayKeys = {
    builtIn = true,
    name = true,
    desc = true,
    order = true,
    filter = true,
    relativeTo = true,
    displayPoint = true,
    anchorPoint = true,
    x = true,
    y = true,
    main = true,
    visibility = true,
    shareDisplays = true,
}

function ns.UI.StyleNameTaken(name)
    if type(name) ~= "string" then
        return true
    end
    if ns.UI.Styles[name] then
        return false
    end -- re-registration replaces the style
    for _, k in ipairs(legacyClassic) do -- RunOneTimeFixes would move a style's subtable of this name into classic
        if k == name then
            return true
        end
    end
    return coreDisplayKeys[name] or displayTemplate[name] ~= nil or name:match("^MultiMod") ~= nil
end

local actionTemplate = {
    enabled = true,
    criteria = "",
    caption = "",
    description = "",

    -- Shared Modifiers
    early_chain_if = "", -- NYI

    cycle_targets = 0,
    max_cycle_targets = 3,
    max_energy = 0,

    interrupt = 0, --NYI
    interrupt_if = "", --NYI
    interrupt_immediate = 0, -- NYI

    travel_speed = nil,

    enable_moving = false,
    moving = nil,
    sync = "",

    use_while_casting = 0,
    use_off_gcd = 0,
    only_cwc = 0,

    wait_on_ready = 0, -- NYI

    -- Call/Run Action List
    list_name = nil,
    strict = nil,
    strict_if = "",

    -- Pool Resource
    wait = "0.5",
    for_next = 0,
    extra_amount = "0",

    -- Variable
    op = "set",
    condition = "",
    default = "",
    value = "",
    value_else = "",
    var_name = "unnamed",

    -- Wait
    sec = "1",
}

local packTemplate = {
    spec = 0,
    builtIn = false,

    author = UnitName("player"),
    desc = "This is a package of action lists for Hekili Forever.", -- l10n: verbatim
    source = "",
    date = tonumber(date("%Y%M%D.%H%M")),
    warnings = "",

    hidden = false,

    lists = {
        precombat = {
            {
                enabled = false,
                action = "wait",
            },
        },
        default = {
            {
                enabled = false,
                action = "wait",
            },
        },
    },
}

local specTemplate = ns.specTemplate

do
    local defaults

    -- Default Table
    function Hekili:GetDefaults()
        defaults = defaults
            or {
                global = {
                    styles = {},
                },

                profile = {
                    enabled = true,
                    minimapIcon = false,
                    screenshot = true,

                    -- the action bar glow (UI/BarGlow.lua): one global setting, off until the player turns it on
                    barGlow = {
                        enabled = false,
                        follow = "Primary",
                        colorNow = { 1, 0.82, 0, 1 }, -- gold, like a proc
                        glowNext = true,
                        colorNext = { 0.3, 0.6, 1, 1 },
                        combatOnly = true,
                    },

                    performance = {
                        frameBudget = 0.7,
                        forecastWindow = 15, -- Forever E9
                    },
                    toggles = {
                        pause = {
                            key = "ALT-SHIFT-P",
                        },

                        snapshot = {
                            key = "ALT-SHIFT-[",
                        },

                        mode = {
                            key = "ALT-SHIFT-N",
                            value = "automatic",
                            automatic = true,
                            single = true,
                            reactive = "false",
                            dual = "false",
                            aoe = "false",
                        },

                        cooldowns = {
                            key = "ALT-SHIFT-R",
                            value = true,
                            infusion = false,
                            override = false,
                            separate = false,
                        },

                        defensives = { -- separate by default (owner L1808): a defensive never lands in the rotation's display
                            key = "ALT-SHIFT-T",
                            value = true,
                            separate = true,
                        },

                        potions = {
                            key = "",
                            value = false,
                            override = false,
                        },

                        movement = { -- a spec opts in (NewClass `movement`); ON: moves toward an out-of-range ability are shown
                            key = "",
                            value = true,
                        },

                        interrupts = { -- separate by default (owner L1808), as Defensives
                            key = "ALT-SHIFT-I",
                            value = true,
                            separate = true,
                            castRemainingThreshold = 0.25,
                        },

                        minor_cooldowns = {
                            key = "ALT-SHIFT-G",
                            value = true,
                            override = true,
                        },

                        custom1 = {
                            key = "",
                            value = false,
                            name = "Custom #1", -- l10n: verbatim
                        },

                        custom2 = {
                            key = "",
                            value = false,
                            name = "Custom #2", -- l10n: verbatim
                        },
                    },

                    specs = {
                        -- ['**'] = specTemplate
                    },
                    specChoice = {}, -- [ "Name-Realm" ] = spec key: each character's active spec (per-spec plan)
                    specMigrated = {}, -- [ class token ] = true: the legacy pseudo-spec profile was copied to the specs

                    packs = {
                        ["**"] = packTemplate,
                    },

                    notifications = {
                        enabled = true,

                        x = 0,
                        y = 0,

                        font = ElvUI and "Expressway" or "Arial Narrow",
                        fontSize = 20,
                        fontStyle = "OUTLINE",
                        color = { 1, 1, 1, 1 },

                        width = 600,
                        height = 40,
                    },

                    displays = {
                        Primary = {
                            enabled = true,
                            builtIn = true,

                            name = "Primary", -- l10n: verbatim

                            relativeTo = "SCREEN",
                            displayPoint = "TOP",
                            anchorPoint = "BOTTOM",

                            x = 0,
                            y = -225,

                            numIcons = 3,
                            order = 1,

                            classic = {

                                glow = {
                                    enabled = true,
                                    mode = "autocast",
                                },
                            },
                        },

                        AOE = {
                            enabled = true,
                            builtIn = true,

                            name = "AOE", -- l10n: verbatim

                            x = 0,
                            y = -170,

                            numIcons = 3,
                            order = 2,

                            classic = {

                                glow = {
                                    enabled = true,
                                    mode = "autocast",
                                },
                            },
                        },

                        Cooldowns = {
                            enabled = true,
                            builtIn = true,

                            name = "Cooldowns", -- l10n: verbatim
                            filter = "cooldowns",

                            x = 0,
                            y = -280,

                            numIcons = 1,
                            order = 3,

                            classic = {

                                glow = {
                                    enabled = true,
                                    mode = "autocast",
                                },
                            },
                        },

                        Defensives = {
                            enabled = true,
                            builtIn = true,

                            name = "Defensives", -- l10n: verbatim
                            filter = "defensives",

                            x = -110,
                            y = -225,

                            numIcons = 1,
                            order = 4,

                            classic = {

                                glow = {
                                    enabled = true,
                                    mode = "autocast",
                                },
                            },
                        },

                        Interrupts = {
                            enabled = true,
                            builtIn = true,

                            name = "Interrupts", -- l10n: verbatim
                            filter = "interrupts",

                            x = -55,
                            y = -225,

                            numIcons = 1,
                            order = 5,

                            classic = {

                                glow = {
                                    enabled = true,
                                    mode = "autocast",
                                },
                            },
                        },

                        ["**"] = displayTemplate,
                    },

                    -- STILL NEED TO REVISE.
                    Clash = 0,
                    -- (above)

                    runOnce = {},

                    clashes = {},
                    trinkets = {
                        ["**"] = {
                            disabled = false,
                            minimum = 0,
                            maximum = 0,
                        },
                    },

                    interrupts = {
                        pvp = {},
                        encounters = {},
                    },

                    castRemainingThreshold = 0.25,

                    iconStore = {
                        hide = false,
                    },
                },
            }

        for id, spec in pairs(Registry.Specs()) do
            if id > 0 then
                defaults.profile.specs[id] = defaults.profile.specs[id] or tableCopy(specTemplate)
                for k, v in pairs(spec.options) do
                    defaults.profile.specs[id][k] = v
                end
            end
        end

        -- every display gets each style's own subtable (UI/Styles/*.lua load before the DB is created)
        for styleName, style in pairs(ns.UI.Styles) do
            if style.defaults then
                displayTemplate[styleName] = style.defaults
            end
        end

        return defaults
    end

    -- A style registered once the DB exists (a dependent addon loads after OnInitialize) missed the defaults: register
    -- them again with its subtable (AceDB strips and re-copies them, which may replace profile subtables, so the engine
    -- is repointed) and rebuild the options tabs on the next open.
    function ns.UI.LateStyleDefaults()
        Hekili.DB:RegisterDefaults(Hekili:GetDefaults())
        Hekili.Engine.Configure(Hekili.DB.profile)
        Hekili.OptionsReady = false
    end
end

do
    local shareDB = {
        displays = {},
        styleName = "",
        export = "",
        exportStage = 0,

        import = "",
        imported = {},
        importStage = 0,
    }

    function Hekili:GetDisplayShareOption(info)
        local n = #info
        local option = info[n]

        if shareDB[option] then
            return shareDB[option]
        end
        return shareDB.displays[option]
    end

    function Hekili:SetDisplayShareOption(info, val, v2, v3, v4)
        local n = #info
        local option = info[n]

        if type(val) == "string" then
            val = val:trim()
        end
        if shareDB[option] then
            shareDB[option] = val
            return
        end

        shareDB.displays[option] = val
        shareDB.export = ""
    end

    local multiDisplays = {
        Primary = true,
        AOE = true,
        Cooldowns = false,
        Defensives = false,
        Interrupts = false,
    }

    -- Built-in display names are saved keys (profile.displays, multiDisplays, dispCycle); translate only where shown.
    local displayNames = {
        Primary = L["Primary"],
        AOE = L["AOE"],
        Cooldowns = L["Cooldowns"],
        Defensives = L["Defensives"],
        Interrupts = L["Interrupts"],
    }

    local frameStratas = ns.FrameStratas

    -- The table an option lives in. A core tab is display → tab key → option; a style's group walks the full path
    -- (display → style → group → option), descending only into keys its config has, so inline sections are
    -- presentational and must use keys the config does not (e.g. sec_now).
    local function optionConf(conf, info)
        local n, category = #info, info[3]
        local at = info.arg -- an option stored in another group of its style: its `arg` names it (StyleOptions: ConsolePort)
        if
            at
            and ns.UI.Styles[category]
            and type(conf[category]) == "table"
            and type(conf[category][at]) == "table"
        then
            conf = conf[category][at]
        elseif ns.UI.Styles[category] then
            for i = 3, n - 1 do
                local sub = conf[info[i]]
                if type(sub) == "table" then
                    conf = sub
                end
            end
        elseif category ~= info[n] and category ~= "main" then
            conf = conf[category]
        end
        return conf
    end

    -- Display Config.
    function Hekili:GetDisplayOption(info)
        local n = #info
        local display, category, option = info[2], info[3], info[n]

        if category == "shareDisplays" then
            return self:GetDisplayShareOption(info)
        end

        local conf = optionConf(self.DB.profile.displays[display], info)

        if option == "color" or option == "queuedColor" then
            return unpack(conf.color)
        end
        if info.type == "color" then
            return unpack(conf[option])
        end -- a later zone's colour (StyleOptions: nextColor)
        if option == "frameStrata" then
            return frameStratas[conf.frameStrata] or 3
        end
        if option == "name" then
            return display
        end

        return conf[option]
    end

    local multiSet = false
    local timer

    local function QueueRebuildUI()
        if timer and not timer:IsCancelled() then
            timer:Cancel()
        end
        timer = C_Timer.NewTimer(0.5, function()
            Hekili:BuildUI()
        end)
    end
    ns.UI.QueueRebuildUI = QueueRebuildUI

    function Hekili:SetDisplayOption(info, val, v2, v3, v4)
        local n = #info
        local display, category, option = info[2], info[3], info[n]
        local set = false

        if category == "shareDisplays" then
            self:SetDisplayShareOption(info, val, v2, v3, v4)
            return
        end

        local conf = optionConf(self.DB.profile.displays[display], info)

        if option == "color" or option == "queuedColor" or info.type == "color" then
            conf[option] = { val, v2, v3, v4 }
            set = true
        elseif option == "frameStrata" then
            conf.frameStrata = frameStratas[val] or "LOW"
            set = true
        end

        if not set then
            val = type(val) == "string" and val:trim() or val
            conf[option] = val
        end

        if not multiSet then
            QueueRebuildUI()
        end
    end

    function Hekili:GetMultiDisplayOption(info)
        info[2] = "Primary"
        local val, v2, v3, v4 = self:GetDisplayOption(info)
        info[2] = "Multi"
        return val, v2, v3, v4
    end

    function Hekili:SetMultiDisplayOption(info, val, v2, v3, v4)
        multiSet = true

        local orig = info[2]

        for display, active in pairs(multiDisplays) do
            if active then
                info[2] = display
                self:SetDisplayOption(info, val, v2, v3, v4)
            end
        end
        QueueRebuildUI()
        info[2] = orig

        multiSet = false
    end

    local function GetNotifOption(info)
        local n = #info
        local option = info[n]

        local conf = Hekili.DB.profile.notifications
        local val = conf[option]

        if option == "color" then
            if type(val) == "table" and #val == 4 then
                return unpack(val)
            else
                local defaults = Hekili:GetDefaults()
                return unpack(defaults.profile.notifications.color)
            end
        end
        return val
    end

    local function SetNotifOption(info, ...)
        local n = #info
        local option = info[n]

        local conf = Hekili.DB.profile.notifications
        local val = option == "color" and { ... } or select(1, ...)

        conf[option] = val
        QueueRebuildUI()
    end

    local fontStyles = {
        ["MONOCHROME"] = L["Monochrome"],
        ["MONOCHROME,OUTLINE"] = L["Monochrome, Outline"],
        ["MONOCHROME,THICKOUTLINE"] = L["Monochrome, Thick Outline"],
        ["NONE"] = L["None"],
        ["OUTLINE"] = L["Outline"],
        ["THICKOUTLINE"] = L["Thick Outline"],
    }

    local fontElements = {
        font = {
            type = "select",
            name = L["Font"],
            order = 1,
            width = 1.49,
            dialogControl = "LSM30_Font",
            values = LSM:HashTable("font"),
        },

        fontStyle = {
            type = "select",
            name = L["Style"],
            order = 2,
            values = fontStyles,
            width = 1.49,
        },

        break01 = {
            type = "description",
            name = " ",
            order = 2.1,
            width = "full",
        },

        fontSize = {
            type = "range",
            name = L["Size"],
            order = 3,
            min = 8,
            max = 64,
            step = 1,
            width = 1.49,
        },

        color = {
            type = "color",
            name = L["Color"],
            order = 4,
            width = 1.49,
        },
    }

    local anchorPositions = {
        TOP = L["Top"],
        TOPLEFT = L["Top Left"],
        TOPRIGHT = L["Top Right"],
        BOTTOM = L["Bottom"],
        BOTTOMLEFT = L["Bottom Left"],
        BOTTOMRIGHT = L["Bottom Right"],
        LEFT = L["Left"],
        LEFTTOP = L["Left Top"],
        LEFTBOTTOM = L["Left Bottom"],
        RIGHT = L["Right"],
        RIGHTTOP = L["Right Top"],
        RIGHTBOTTOM = L["Right Bottom"],
    }

    local realAnchorPositions = {
        TOP = L["Top"],
        TOPLEFT = L["Top Left"],
        TOPRIGHT = L["Top Right"],
        BOTTOM = L["Bottom"],
        BOTTOMLEFT = L["Bottom Left"],
        BOTTOMRIGHT = L["Bottom Right"],
        CENTER = L["Center"],
        LEFT = L["Left"],
        RIGHT = L["Right"],
    }

    local function getOptionTable(info, notif)
        local disp = info[2]
        local tab = Hekili.Options.args.displays

        if notif then
            tab = tab.args.nPanel
        else
            tab = tab.plugins[disp][disp]
        end

        for i = 3, #info do
            tab = tab.args[info[i]]
        end

        return tab
    end

    local function rangeXY(info, notif)
        local tab = getOptionTable(info, notif)

        local resolution = GetCVar("gxWindowedResolution") or "1280x720"
        local width, height = resolution:match("(%d+)x(%d+)")

        width = tonumber(width)
        height = tonumber(height)

        -- Forever's gxWindowedResolution is not a WxH string; use the window size, then 1280x720.
        if not width or not height then
            local size = C_VideoOptions.GetCurrentGameWindowSize and C_VideoOptions.GetCurrentGameWindowSize()
            width = size and tonumber(size.x) or 1280
            height = size and tonumber(size.y) or 720
        end

        tab.args.x.min = -1 * width
        tab.args.x.max = width
        tab.args.x.softMin = -1 * width * 0.5
        tab.args.x.softMax = width * 0.5

        tab.args.y.min = -1 * height
        tab.args.y.max = height
        tab.args.y.softMin = -1 * height * 0.5
        tab.args.y.softMax = height * 0.5
    end

    local function rangeIcon(info)
        local tab = getOptionTable(info)

        local display = info[2]
        display = display == "Multi" and "Primary" or display

        local data = display and Hekili.DB.profile.displays[display].classic

        if data then
            tab.args.x.min = -1 * max(data.primaryWidth, data.queue.width)
            tab.args.x.max = max(data.primaryWidth, data.queue.width)

            tab.args.y.min = -1 * max(data.primaryHeight, data.queue.height)
            tab.args.y.max = max(data.primaryHeight, data.queue.height)

            return
        end

        tab.args.x.min = -50
        tab.args.x.max = 50

        tab.args.y.min = -50
        tab.args.y.max = 50
    end

    local dispCycle = { "Primary", "AOE", "Cooldowns", "Defensives", "Interrupts" }

    local MakeMultiDisplayOption
    local modified = {}

    local function GetOptionData(db, info)
        local display = info[2]
        local option = db[display][display]
        local desc, set, get = nil, option.set, option.get

        for i = 3, #info do
            local category = info[i]

            if not option then
                break
            elseif option.args then
                if not option.args[category] then
                    break
                end
                option = option.args[category]
            else
                break
            end

            get = option and option.get or get
            set = option and option.set or set
            desc = option and option.desc or desc
        end

        return option, get, set, desc
    end

    local function WrapSetter(db, data)
        local _, _, setfunc = GetOptionData(db, data)
        if setfunc and modified[setfunc] then
            return setfunc
        end

        local newFunc = function(info, val, v2, v3, v4)
            multiSet = true

            for display, active in pairs(multiDisplays) do
                if active then
                    info[2] = display

                    _, _, setfunc = GetOptionData(db, info)

                    if type(setfunc) == "string" then
                        Hekili[setfunc](Hekili, info, val, v2, v3, v4)
                    elseif type(setfunc) == "function" then
                        setfunc(info, val, v2, v3, v4)
                    end
                end
            end

            multiSet = false

            info[2] = "Multi"
            QueueRebuildUI()
        end

        modified[newFunc] = true
        return newFunc
    end

    local function WrapDesc(db, data)
        local option, getfunc, _, descfunc = GetOptionData(db, data)
        if descfunc and modified[descfunc] then
            return descfunc
        end

        local newFunc = function(info)
            local output

            for _, display in ipairs(dispCycle) do
                info[2] = display
                option, getfunc, _, descfunc = GetOptionData(db, info)

                if not output then
                    output = option and type(option.desc) == "function" and (option.desc(info) or "")
                        or (option.desc or "")
                    if output:len() > 0 then
                        output = output .. "\n"
                    end
                end

                local val, v2, v3, v4

                if not getfunc then
                    val, v2, v3, v4 = Hekili:GetDisplayOption(info)
                elseif type(getfunc) == "function" then
                    val, v2, v3, v4 = getfunc(info)
                elseif type(getfunc) == "string" then
                    val, v2, v3, v4 = Hekili[getfunc](Hekili, info)
                end

                if val == nil then
                    Hekili:Error("Unable to get a value for %s in WrapDesc.", table.concat(info, ":"))
                    info[2] = "Multi"
                    return output
                end

                -- Sanitize/format values.
                if type(val) == "boolean" then
                    val = val and L["|cFF00FF00Checked|r"] or L["|cFFFF0000Unchecked|r"]
                elseif option.type == "color" then
                    val = string.format(
                        "|A:WhiteCircle-RaidBlips:16:16:0:0:%d:%d:%d|a |cFFFFD100#%02x%02x%02x|r",
                        val * 255,
                        v2 * 255,
                        v3 * 255,
                        val * 255,
                        v2 * 255,
                        v3 * 255
                    )
                elseif option.type == "select" and option.values and not option.dialogControl then
                    if type(option.values) == "function" then
                        val = option.values(data)[val] or val
                    else
                        val = option.values[val] or val
                    end

                    if type(val) == "number" then
                        if val % 1 == 0 then
                            val = format("|cFFFFD100%d|r", val)
                        else
                            val = format("|cFFFFD100%.2f|r", val)
                        end
                    else
                        val = format("|cFFFFD100%s|r", tostring(val))
                    end
                elseif type(val) == "number" then
                    if val % 1 == 0 then
                        val = format("|cFFFFD100%d|r", val)
                    else
                        val = format("|cFFFFD100%.2f|r", val)
                    end
                else
                    if val == nil then
                        Hekili:Error("Value not found for %s, defaulting to '???'.", table.concat(data, ":"))
                        val = "|cFFFF0000???|r"
                    else
                        val = "|cFFFFD100" .. val .. "|r"
                    end
                end

                output = format(
                    "%s%s%s%s:|r %s",
                    output,
                    output:len() > 0 and "\n" or "",
                    BlizzBlue,
                    displayNames[display] or display,
                    val
                )
            end

            info[2] = "Multi"
            return output
        end

        modified[newFunc] = true
        return newFunc
    end

    local function GetDeepestSetter(db, info)
        local position = db.Multi.Multi
        local setter

        for i = 3, #info - 1 do
            local key = info[i]
            position = position.args[key]

            local setfunc = rawget(position, "set")

            if setfunc and type(setfunc) == "function" then
                setter = setfunc
            end
        end

        return setter
    end

    MakeMultiDisplayOption = function(db, t, inf)
        local info = {}

        if not inf or #inf == 0 then
            info[1] = "displays"
            info[2] = "Multi"

            for k, v in pairs(t) do
                -- Only load groups in the first level (bypasses selection for which display to edit).
                if v.type == "group" then
                    info[3] = k
                    MakeMultiDisplayOption(db, v.args, info)
                    info[3] = nil
                end
            end

            return
        else
            for i, v in ipairs(inf) do
                info[i] = v
            end
        end

        for k, v in pairs(t) do
            if k:match("^MultiMod") then
                -- do nothing.
            elseif v.type == "group" then
                info[#info + 1] = k
                MakeMultiDisplayOption(db, v.args, info)
                info[#info] = nil
            elseif inf and v.type ~= "description" then
                info[#info + 1] = k
                v.desc = WrapDesc(db, info)

                if rawget(v, "set") then
                    v.set = WrapSetter(db, info)
                else
                    local setfunc = GetDeepestSetter(db, info)
                    if setfunc then
                        v.set = WrapSetter(db, info)
                    end
                end

                info[#info] = nil
            end
        end
    end

    -- What classic's option tabs (UI/Styles/Classic.lua, Classic.Options) used from this file when they lived here.
    ns.UI.DisplayOptionParts = {
        ClassColor = ClassColor,
        NewFeature = NewFeature,
        fontElements = fontElements,
        fontStyles = fontStyles,
        anchorPositions = anchorPositions,
        realAnchorPositions = realAnchorPositions,
        rangeIcon = rangeIcon,
    }

    -- The style a display draws with: UI.lua's CreateDisplay binds an unknown name as classic.
    local function styleOf(display)
        local style = Hekili.DB.profile.displays[display].style
        return ns.UI.Styles[style] and style or "classic"
    end

    local function newDisplayOption(db, name, data, pos)
        name = tostring(name)

        -- `hidden` for a style's options: shown while this display (on Multi, every selected display) uses the style.
        local function notStyle(style)
            return function()
                if name ~= "Multi" then
                    return styleOf(name) ~= style
                end
                for display, active in pairs(multiDisplays) do
                    if active and styleOf(display) ~= style then
                        return true
                    end
                end
                return false
            end
        end
        local notClassic = notStyle("classic")

        -- The Modern tab's sub-options while its toggle is off (on Multi: Primary's, as the Multi getters read).
        local function truthOff()
            return not Hekili.DB.profile.displays[name == "Multi" and "Primary" or name].truth.enabled
        end

        local fancyName

        if name == "Multi" then
            fancyName = AtlasToString("auctionhouse-icon-favorite") .. " " .. L["Multiple"]
        elseif name == "Defensives" then
            fancyName = AtlasToString("nameplates-InterruptShield") .. " " .. L["Defensives"]
        elseif name == "Interrupts" then
            fancyName = AtlasToString("voicechat-icon-speaker-mute") .. " " .. L["Interrupts"]
        elseif name == "Cooldowns" then
            fancyName = AtlasToString("chromietime-32x32") .. " " .. L["Cooldowns"]
        else
            fancyName = displayNames[name] or name
        end

        local option = {
            ["btn" .. name] = {
                type = "execute",
                name = fancyName,
                desc = data.desc,
                order = 10 + pos,
                func = function()
                    ACD:SelectGroup("Hekili", "displays", name)
                end,
            },

            [name] = {
                type = "group",
                name = function()
                    if name == "Multi" then
                        return "|cFF00FF00" .. fancyName .. "|r"
                    elseif data.builtIn then
                        return "|cFF00B4FF" .. fancyName .. "|r"
                    end
                    return fancyName
                end,
                desc = function()
                    if name == "Multi" then
                        return L["Allows editing of multiple displays at once.  Settings displayed are from the Primary display (other display settings are shown in the tooltip).\n\nCertain options are disabled when editing multiple displays."]
                    end
                    return data.desc
                end,
                set = name == "Multi" and "SetMultiDisplayOption" or "SetDisplayOption",
                get = name == "Multi" and "GetMultiDisplayOption" or "GetDisplayOption",
                childGroups = "tab",
                order = 100 + pos,

                args = {
                    MultiModPrimary = {
                        type = "toggle",
                        name = function()
                            return multiDisplays.Primary and L["|cFF00FF00Primary|r"] or L["|cFFFF0000Primary|r"]
                        end,
                        desc = function()
                            if multiDisplays.Primary then
                                return L["Changes |cFF00FF00will|r be applied to the Primary display."]
                            end
                            return L["Changes |cFFFF0000will not|r be applied to the Primary display."]
                        end,
                        order = 0.01,
                        width = 0.65,
                        get = function()
                            return multiDisplays.Primary
                        end,
                        set = function()
                            multiDisplays.Primary = not multiDisplays.Primary
                        end,
                        hidden = function()
                            return name ~= "Multi"
                        end,
                    },
                    MultiModAOE = {
                        type = "toggle",
                        name = function()
                            return multiDisplays.AOE and L["|cFF00FF00AOE|r"] or L["|cFFFF0000AOE|r"]
                        end,
                        desc = function()
                            if multiDisplays.AOE then
                                return L["Changes |cFF00FF00will|r be applied to the AOE display."]
                            end
                            return L["Changes |cFFFF0000will not|r be applied to the AOE display."]
                        end,
                        order = 0.02,
                        width = 0.65,
                        get = function()
                            return multiDisplays.AOE
                        end,
                        set = function()
                            multiDisplays.AOE = not multiDisplays.AOE
                        end,
                        hidden = function()
                            return name ~= "Multi"
                        end,
                    },
                    MultiModCooldowns = {
                        type = "toggle",
                        name = function()
                            return AtlasToString("chromietime-32x32")
                                .. (
                                    multiDisplays.Cooldowns and L[" |cFF00FF00Cooldowns|r"]
                                    or L[" |cFFFF0000Cooldowns|r"]
                                )
                        end,
                        desc = function()
                            if multiDisplays.Cooldowns then
                                return L["Changes |cFF00FF00will|r be applied to the Cooldowns display."]
                            end
                            return L["Changes |cFFFF0000will not|r be applied to the Cooldowns display."]
                        end,
                        order = 0.03,
                        width = 0.65,
                        get = function()
                            return multiDisplays.Cooldowns
                        end,
                        set = function()
                            multiDisplays.Cooldowns = not multiDisplays.Cooldowns
                        end,
                        hidden = function()
                            return name ~= "Multi"
                        end,
                    },
                    MultiModDefensives = {
                        type = "toggle",
                        name = function()
                            return AtlasToString("nameplates-InterruptShield")
                                .. (
                                    multiDisplays.Defensives and L[" |cFF00FF00Defensives|r"]
                                    or L[" |cFFFF0000Defensives|r"]
                                )
                        end,
                        desc = function()
                            if multiDisplays.Defensives then
                                return L["Changes |cFF00FF00will|r be applied to the Defensives display."]
                            end
                            return L["Changes |cFFFF0000will not|r be applied to the Defensives display."]
                        end,
                        order = 0.04,
                        width = 0.65,
                        get = function()
                            return multiDisplays.Defensives
                        end,
                        set = function()
                            multiDisplays.Defensives = not multiDisplays.Defensives
                        end,
                        hidden = function()
                            return name ~= "Multi"
                        end,
                    },
                    MultiModInterrupts = {
                        type = "toggle",
                        name = function()
                            return AtlasToString("voicechat-icon-speaker-mute")
                                .. (
                                    multiDisplays.Interrupts and L[" |cFF00FF00Interrupts|r"]
                                    or L[" |cFFFF0000Interrupts|r"]
                                )
                        end,
                        desc = function()
                            if multiDisplays.Interrupts then
                                return L["Changes |cFF00FF00will|r be applied to the Interrupts display."]
                            end
                            return L["Changes |cFFFF0000will not|r be applied to the Interrupts display."]
                        end,
                        order = 0.05,
                        width = 0.65,
                        get = function()
                            return multiDisplays.Interrupts
                        end,
                        set = function()
                            multiDisplays.Interrupts = not multiDisplays.Interrupts
                        end,
                        hidden = function()
                            return name ~= "Multi"
                        end,
                    },
                    main = {
                        type = "group",
                        name = L["Icons"],
                        desc = L["Includes display position, icon size/shape, etc."],
                        order = 1,

                        args = {
                            enabled = {
                                type = "toggle",
                                name = L["Enabled"],
                                desc = L["If disabled, this display will not appear under any circumstances."],
                                order = 0.5,
                                hidden = function()
                                    return data.name == "Primary"
                                        or data.name == "AOE"
                                        or data.name == "Cooldowns"
                                        or data.name == "Defensives"
                                        or data.name == "Interrupts"
                                end,
                            },

                            style = {
                                type = "select",
                                name = L["Style"],
                                desc = L["Select how this display draws its recommendations.  Each style has its own settings tabs."],
                                order = 0.6,
                                width = "full",
                                values = function()
                                    local values = {}
                                    for styleName, style in pairs(ns.UI.Styles) do
                                        values[styleName] = style.label
                                    end
                                    return values
                                end,
                                sorting = function()
                                    local names = {}
                                    for styleName in pairs(ns.UI.Styles) do
                                        names[#names + 1] = styleName
                                    end
                                    sort(names)
                                    return names
                                end,
                            },

                            elvuiCooldown = {
                                type = "toggle",
                                name = L["Apply ElvUI Cooldown Style to Primary Icon"],
                                desc = L["If ElvUI is installed, you can apply the ElvUI cooldown style to your queued icons.\n\nDisabling this setting requires you to reload your UI (|cFFFFD100/reload|r)."],
                                width = "full",
                                order = 16,
                                hidden = function()
                                    return _G["ElvUI"] == nil or notClassic()
                                end,
                            },

                            -- (windows design v6 §7, rulings 10, 19; L1315) Primary and AOE only (no entry elsewhere):
                            -- sequences exist only in a display with this on; a change reloads the scripts (new keys,
                            -- applied as a priority edit is)
                            sequences = (name == "Primary" or name == "AOE")
                                    and {
                                        type = "toggle",
                                        name = L["Sequences"],
                                        desc = L["When on, this display runs the priority's sequence and strict_sequence lines. When off, it skips them as if they were not in the priority. Free-form windows work either way.\n\nOn by default for Primary and AOE."],
                                        width = "full",
                                        order = 1.5,
                                        get = function()
                                            return Hekili.Scripts.SequencesOn(name)
                                        end,
                                        set = function(_, val)
                                            Hekili.DB.profile.displays[name].sequences = val
                                            Hekili:LoadScripts()
                                        end,
                                    }
                                or nil,

                            numIcons = {
                                type = "range",
                                name = L["Icons Shown"],
                                desc = L["Specify the number of recommendations to show.  Each icon shows an additional step forward in time."],
                                min = 1,
                                max = 10,
                                step = 1,
                                bigStep = 1,
                                width = "full",
                                order = 1,
                                disabled = function()
                                    return name == "Multi"
                                end,
                                hidden = function(info, val)
                                    local n = #info
                                    local display = info[2]

                                    if display == "Defensives" or display == "Interrupts" then
                                        return true
                                    end

                                    return false
                                end,
                            },

                            forecastPeriod = {
                                type = "range",
                                name = L["Forecast Period"],
                                desc = L["Specify the amount of time that the addon can look forward to generate a recommendation.  For example, in a Cooldowns display, if this is set to |cFFFFD10015|r (default), then " .. "a cooldown ability could start to appear when it has 15 seconds remaining on its cooldown and its usage conditions are met.\n\n" .. "If set to a very short period of time, recommendations may be prevented due to having no abilities off cooldown with resource requirements and usage conditions met."],
                                softMin = 1.5,
                                min = 0,
                                softMax = 15,
                                max = 30,
                                step = 0.1,
                                width = "full",
                                order = 2,
                                disabled = function()
                                    return name == "Multi"
                                end,
                                hidden = function(info, val)
                                    local n = #info
                                    local display = info[2]

                                    if display == "Primary" or display == "AOE" then
                                        return true
                                    end

                                    return false
                                end,
                            },

                            pos = {
                                type = "group",
                                inline = true,
                                name = function(info)
                                    rangeXY(info)
                                    return L["Position"]
                                end,
                                order = 10,

                                args = {
                                    x = {
                                        type = "range",
                                        name = L["X"],
                                        desc = L["Set the horizontal position for this display's primary icon relative to the center of the screen.  Negative " .. "values will move the display left; positive values will move it to the right."],
                                        min = -512,
                                        max = 512,
                                        step = 1,

                                        order = 98,
                                        width = 1.49,

                                        disabled = function()
                                            return name == "Multi"
                                        end,
                                    },

                                    y = {
                                        type = "range",
                                        name = L["Y"],
                                        desc = L["Set the vertical position for this display's primary icon relative to the center of the screen.  Negative " .. "values will move the display down; positive values will move it up."],
                                        min = -384,
                                        max = 384,
                                        step = 1,

                                        order = 99,
                                        width = 1.49,

                                        disabled = function()
                                            return name == "Multi"
                                        end,
                                    },
                                },
                            },

                            advancedFrame = {
                                type = "group",
                                name = L["Display Frame Layer"],
                                inline = true,
                                order = 99,
                                args = {
                                    frameStrata = {
                                        type = "select",
                                        name = L["Strata"],
                                        desc = L["Frame Strata determines which graphical layer that this display is drawn on.\n\n" .. "The default layer is |cFFFFD100MEDIUM|r."],
                                        values = {
                                            "BACKGROUND", -- l10n: verbatim
                                            "LOW", -- l10n: verbatim
                                            "MEDIUM", -- l10n: verbatim
                                            "HIGH", -- l10n: verbatim
                                            "DIALOG", -- l10n: verbatim
                                            "FULLSCREEN", -- l10n: verbatim
                                            "FULLSCREEN_DIALOG", -- l10n: verbatim
                                            "TOOLTIP", -- l10n: verbatim
                                        },
                                        width = "full",
                                        order = 1,
                                    },
                                },
                            },
                        },
                    },

                    truth = {
                        type = "group",
                        name = L["Modern"],
                        desc = L["The game's own truth painted over this display's icons, whatever its style."],
                        order = 2.5,

                        args = {
                            info = {
                                type = "description",
                                name = L["Experimental. Keeps this display's style and settings, and adds the game's own cooldown swipes, an immediate grey when the game says an ability cannot be used yet, and a gold glow on the next ability when the game lights its proc. Hekili still decides what to show."],
                                fontSize = "medium",
                                order = 0,
                            },
                            enabled = {
                                type = "toggle",
                                name = L["Modern (game truth)"],
                                desc = L["Turn the Modern overlays on for this display. Turn it off to go back to the plain style."],
                                width = "full",
                                order = 1,
                            },
                            swipes = {
                                type = "toggle",
                                name = L["Real Cooldown Swipes"],
                                desc = L["Show the game's own cooldown on an icon while it runs, instead of Hekili's estimate."],
                                disabled = truthOff,
                                order = 2,
                            },
                            edge = {
                                type = "toggle",
                                name = L["Grey When Not Usable"],
                                desc = L["Grey an icon as soon as the game says the ability cannot be used yet (short of resource, or its proc or condition is not up)."],
                                disabled = truthOff,
                                order = 3,
                            },
                            confirm = {
                                type = "toggle",
                                name = L["Proc Glow"],
                                desc = L["Glow the next ability (and the focus ability) when the game lights its proc. An alternative to the display style's own proc glow: never shown on a greyed icon, and only on the next and focus icons. Turn the style's own glow off when you use this."],
                                disabled = truthOff,
                                order = 4,
                            },
                        },
                    },

                    visibility = {
                        type = "group",
                        name = L["Visibility"],
                        desc = L["Visibility and transparency settings in PvE / PvP."],
                        order = 3,

                        args = {

                            advanced = {
                                type = "toggle",
                                name = L["Advanced"],
                                desc = L["If checked, options are provided to fine-tune display visibility and transparency."],
                                width = "full",
                                order = 1,
                            },

                            simple = {
                                type = "group",
                                inline = true,
                                name = "",
                                hidden = function()
                                    return data.visibility.advanced
                                end,
                                get = function(info)
                                    local option = info[#info]

                                    if option == "pveAlpha" then
                                        return data.visibility.pve.alpha
                                    elseif option == "pvpAlpha" then
                                        return data.visibility.pvp.alpha
                                    end
                                end,
                                set = function(info, val)
                                    local option = info[#info]

                                    if option == "pveAlpha" then
                                        data.visibility.pve.alpha = val
                                    elseif option == "pvpAlpha" then
                                        data.visibility.pvp.alpha = val
                                    end

                                    QueueRebuildUI()
                                end,
                                order = 2,
                                args = {
                                    pveAlpha = {
                                        type = "range",
                                        name = L["PvE Alpha"],
                                        desc = L["Set the transparency of the display when in PvE environments.  If set to 0, the display will not appear in PvE."],
                                        min = 0,
                                        max = 1,
                                        step = 0.01,
                                        order = 1,
                                        width = 1.49,
                                    },
                                    pvpAlpha = {
                                        type = "range",
                                        name = L["PvP Alpha"],
                                        desc = L["Set the transparency of the display when in PvP environments.  If set to 0, the display will not appear in PvP."],
                                        min = 0,
                                        max = 1,
                                        step = 0.01,
                                        order = 1,
                                        width = 1.49,
                                    },
                                },
                            },

                            pveComplex = {
                                type = "group",
                                inline = true,
                                name = L["PvE"],
                                get = function(info)
                                    local option = info[#info]

                                    return data.visibility.pve[option]
                                end,
                                set = function(info, val)
                                    local option = info[#info]

                                    data.visibility.pve[option] = val
                                    QueueRebuildUI()
                                end,
                                hidden = function()
                                    return not data.visibility.advanced
                                end,
                                order = 2,
                                args = {
                                    always = {
                                        type = "range",
                                        name = L["Default"],
                                        desc = L["If non-zero, this display is shown with the specified level of opacity by default."],
                                        min = 0,
                                        max = 1,
                                        step = 0.01,
                                        width = 1.49,
                                        order = 1,
                                    },

                                    combat = {
                                        type = "range",
                                        name = L["Combat"],
                                        desc = L["If non-zero, this display is shown with the specified level of opacity in PvE combat."],
                                        min = 0,
                                        max = 1,
                                        step = 0.01,
                                        width = 1.49,
                                        order = 3,
                                    },

                                    break01 = {
                                        type = "description",
                                        name = " ",
                                        width = "full",
                                        order = 2.1,
                                    },

                                    target = {
                                        type = "range",
                                        name = L["Target"],
                                        desc = L["If non-zero, this display is shown with the specified level of opacity when you have an attackable PvE target."],
                                        min = 0,
                                        max = 1,
                                        step = 0.01,
                                        width = 1.49,
                                        order = 2,
                                    },

                                    combatTarget = {
                                        type = "range",
                                        name = L["Combat w/ Target"],
                                        desc = L["If non-zero, this display is shown with the specified level of opacity when you are in combat and have an attackable PvE target."],
                                        min = 0,
                                        max = 1,
                                        step = 0.01,
                                        width = 1.49,
                                        order = 4,
                                    },

                                    hideMounted = {
                                        type = "toggle",
                                        name = L["Hide When Mounted"],
                                        desc = L["If checked, the display will not be visible when you are mounted when out of combat."],
                                        width = "full",
                                        order = 0.5,
                                    },
                                },
                            },

                            pvpComplex = {
                                type = "group",
                                inline = true,
                                name = L["PvP"],
                                get = function(info)
                                    local option = info[#info]

                                    return data.visibility.pvp[option]
                                end,
                                set = function(info, val)
                                    local option = info[#info]

                                    data.visibility.pvp[option] = val
                                    QueueRebuildUI()
                                    Hekili:UpdateDisplayVisibility()
                                end,
                                hidden = function()
                                    return not data.visibility.advanced
                                end,
                                order = 2,
                                args = {
                                    always = {
                                        type = "range",
                                        name = L["Default"],
                                        desc = L["If non-zero, this display is shown with the specified level of opacity by default."],
                                        min = 0,
                                        max = 1,
                                        step = 0.01,
                                        width = 1.49,
                                        order = 1,
                                    },

                                    combat = {
                                        type = "range",
                                        name = L["Combat"],
                                        desc = L["If non-zero, this display is shown with the specified level of opacity in PvP combat."],
                                        min = 0,
                                        max = 1,
                                        step = 0.01,
                                        width = 1.49,
                                        order = 3,
                                    },

                                    break01 = {
                                        type = "description",
                                        name = " ",
                                        width = "full",
                                        order = 2.1,
                                    },

                                    target = {
                                        type = "range",
                                        name = L["Target"],
                                        desc = L["If non-zero, this display is shown with the specified level of opacity when you have an attackable PvP target."],
                                        min = 0,
                                        max = 1,
                                        step = 0.01,
                                        width = 1.49,
                                        order = 2,
                                    },

                                    combatTarget = {
                                        type = "range",
                                        name = L["Combat w/ Target"],
                                        desc = L["If non-zero, this display is shown with the specified level of opacity when you are in combat and have an attackable PvP target."],
                                        min = 0,
                                        max = 1,
                                        step = 0.01,
                                        width = 1.49,
                                        order = 4,
                                    },

                                    hideMounted = {
                                        type = "toggle",
                                        name = L["Hide When Mounted"],
                                        desc = L["If checked, the display will not be visible when you are mounted unless you are in combat."],
                                        width = "full",
                                        order = 0.5,
                                    },
                                },
                            },
                        },
                    },
                },
            },
        }

        -- each style's tabs in one group keyed by the style's name (its config subtable), shown only while the display
        -- uses that style
        local args = option[name].args
        for styleName, style in pairs(ns.UI.Styles) do
            local tabs = style.Options(name, data)
            if tabs then
                args[styleName] = {
                    type = "group",
                    name = L["Style"],
                    childGroups = "tab",
                    order = 2,
                    hidden = notStyle(styleName),
                    args = tabs,
                }
            end
        end

        return option
    end

    function Hekili:EmbedDisplayOptions(db)
        db = db or self.Options
        if not db then
            return
        end

        local section = db.args.displays
            or {
                type = "group",
                name = L["Displays"],
                childGroups = "tree",
                cmdHidden = true,
                get = "GetDisplayOption",
                set = "SetDisplayOption",
                order = 30,

                args = {
                    header = {
                        type = "description",
                        name = L["Hekili Forever has up to five built-in displays (identified in blue) that can display " .. "different kinds of recommendations.  The addon's recommendations are based upon the " .. "Priorities that are generally (but not exclusively) based on SimulationCraft profiles " .. "so that you can compare your performance to the results of your simulations."],
                        fontSize = "medium",
                        width = "full",
                        order = 1,
                    },

                    displays = {
                        type = "header",
                        name = L["Displays"],
                        order = 10,
                    },

                    nPanelHeader = {
                        type = "header",
                        name = L["Notification Panel"],
                        order = 950,
                    },

                    nPanelBtn = {
                        type = "execute",
                        name = L["Notification Panel"],
                        desc = L["The Notification Panel provides brief updates when settings are changed or " .. "toggled while in combat."],
                        func = function()
                            ACD:SelectGroup("Hekili", "displays", "nPanel")
                        end,
                        order = 951,
                    },

                    nPanel = {
                        type = "group",
                        name = L["|cFF1EFF00Notification Panel|r"],
                        desc = L["The Notification Panel provides brief updates when settings are changed or " .. "toggled while in combat."],
                        order = 952,
                        get = GetNotifOption,
                        set = SetNotifOption,
                        args = {
                            enabled = {
                                type = "toggle",
                                name = L["Enabled"],
                                order = 1,
                                width = "full",
                            },

                            posRow = {
                                type = "group",
                                name = function(info)
                                    rangeXY(info, true)
                                    return L["Position"]
                                end,
                                inline = true,
                                order = 2,
                                args = {
                                    x = {
                                        type = "range",
                                        name = L["X"],
                                        desc = L["Enter the horizontal position of the notification panel, " .. "relative to the center of the screen.  Negative values move the " .. "panel left; positive values move the panel right."],
                                        min = -512,
                                        max = 512,
                                        step = 1,

                                        width = 1.49,
                                        order = 1,
                                    },

                                    y = {
                                        type = "range",
                                        name = L["Y"],
                                        desc = L["Enter the vertical position of the notification panel, " .. "relative to the center of the screen.  Negative values move the " .. "panel down; positive values move the panel up."],
                                        min = -384,
                                        max = 384,
                                        step = 1,

                                        width = 1.49,
                                        order = 2,
                                    },
                                },
                            },

                            sizeRow = {
                                type = "group",
                                name = L["Size"],
                                inline = true,
                                order = 3,
                                args = {
                                    width = {
                                        type = "range",
                                        name = L["Width"],
                                        min = 50,
                                        max = 1000,
                                        step = 1,

                                        width = "full",
                                        order = 1,
                                    },

                                    height = {
                                        type = "range",
                                        name = L["Height"],
                                        min = 20,
                                        max = 600,
                                        step = 1,

                                        width = "full",
                                        order = 2,
                                    },
                                },
                            },

                            fontGroup = {
                                type = "group",
                                inline = true,
                                name = L["Text"],

                                order = 5,
                                args = tableCopy(fontElements),
                            },
                        },
                    },

                    fontHeader = {
                        type = "header",
                        name = L["Fonts"],
                        order = 960,
                    },

                    fontWarn = {
                        type = "description",
                        name = L["Changing the font below will modify |cFFFF0000ALL|r text on all displays.\n" .. "To modify one bit of text individually, select the Display (at left) and select the appropriate text."],
                        order = 960.01,
                    },

                    font = {
                        type = "select",
                        name = L["Font"],
                        order = 960.1,
                        width = 1.5,
                        dialogControl = "LSM30_Font",
                        values = LSM:HashTable("font"),
                        get = function(info)
                            -- Display the information from Primary, Keybinds.
                            return Hekili.DB.profile.displays.Primary.classic.keybindings.font
                        end,
                        set = function(info, val)
                            -- Set all fonts in all displays.
                            for _, display in pairs(Hekili.DB.profile.displays) do
                                for _, data in pairs(display.classic) do
                                    if type(data) == "table" and data.font then
                                        data.font = val
                                    end
                                end
                            end
                            QueueRebuildUI()
                        end,
                    },

                    fontSize = {
                        type = "range",
                        name = L["Size"],
                        order = 960.2,
                        min = 8,
                        max = 64,
                        step = 1,
                        get = function(info)
                            -- Display the information from Primary, Keybinds.
                            return Hekili.DB.profile.displays.Primary.classic.keybindings.fontSize
                        end,
                        set = function(info, val)
                            -- Set all fonts in all displays.
                            for _, display in pairs(Hekili.DB.profile.displays) do
                                for _, data in pairs(display.classic) do
                                    if type(data) == "table" and data.fontSize then
                                        data.fontSize = val
                                    end
                                end
                            end
                            QueueRebuildUI()
                        end,
                        width = 1.5,
                    },

                    fontStyle = {
                        type = "select",
                        name = L["Style"],
                        order = 960.3,
                        values = {
                            ["MONOCHROME"] = L["Monochrome"],
                            ["MONOCHROME,OUTLINE"] = L["Monochrome, Outline"],
                            ["MONOCHROME,THICKOUTLINE"] = L["Monochrome, Thick Outline"],
                            ["NONE"] = L["None"],
                            ["OUTLINE"] = L["Outline"],
                            ["THICKOUTLINE"] = L["Thick Outline"],
                        },
                        get = function(info)
                            -- Display the information from Primary, Keybinds.
                            return Hekili.DB.profile.displays.Primary.classic.keybindings.fontStyle
                        end,
                        set = function(info, val)
                            -- Set all fonts in all displays.
                            for _, display in pairs(Hekili.DB.profile.displays) do
                                for _, data in pairs(display.classic) do
                                    if type(data) == "table" and data.fontStyle then
                                        data.fontStyle = val
                                    end
                                end
                            end
                            QueueRebuildUI()
                        end,
                        width = 1.5,
                    },

                    color = {
                        type = "color",
                        name = L["Color"],
                        order = 960.4,
                        get = function(info)
                            return unpack(Hekili.DB.profile.displays.Primary.classic.keybindings.color)
                        end,
                        set = function(info, ...)
                            for name, display in pairs(Hekili.DB.profile.displays) do
                                for _, data in pairs(display.classic) do
                                    if type(data) == "table" and data.color then
                                        data.color = { ... }
                                    end
                                end
                            end
                            QueueRebuildUI()
                        end,
                        width = 1.5,
                    },

                    barGlowHeader = {
                        type = "header",
                        name = L["Action Bar Glow"],
                        order = 960,
                    },

                    barGlowBtn = {
                        type = "execute",
                        name = L["Action Bar Glow"],
                        desc = L["Preferences for the glow around your action bar buttons."],
                        func = function()
                            ACD:SelectGroup("Hekili", "displays", "barGlow")
                        end,
                        order = 961,
                    },

                    barGlow = {
                        type = "group",
                        name = L["|cFF1EFF00Action Bar Glow|r"],
                        desc = L["Preferences for the glow around your action bar buttons."],
                        order = 962,
                        get = function(info)
                            local v = Hekili.DB.profile.barGlow[info[#info]]
                            if info.type == "color" then
                                return unpack(v)
                            end
                            return v
                        end,
                        set = function(info, val, ...)
                            local c = Hekili.DB.profile.barGlow
                            local k = info[#info]
                            if info.type == "color" then
                                c[k] = { val, ... }
                            else
                                c[k] = val
                            end
                            ns.UI.BarGlow.Apply()
                        end,
                        args = {
                            intro = {
                                type = "description",
                                name = L["Glows the real buttons on your action bars that cast the first recommendation of a display, and the second recommendation's in another color. It works with the display itself hidden."],
                                fontSize = "medium",
                                order = 1,
                                width = "full",
                            },
                            enabled = {
                                type = "toggle",
                                name = L["Enabled"],
                                desc = L["If enabled, the action buttons that cast the followed display's first recommendation glow."],
                                order = 2,
                                width = "full",
                            },
                            follow = {
                                type = "select",
                                name = L["Follow Display"],
                                desc = L["The display whose recommendations the glow follows."],
                                order = 3,
                                width = 1.49,
                                values = function()
                                    local t = {}
                                    for id in pairs(Hekili.DB.profile.displays) do
                                        t[id] = id
                                    end
                                    return t
                                end,
                            },
                            combatOnly = {
                                type = "toggle",
                                name = L["In Combat Only"],
                                desc = L["If enabled, the buttons glow only while you are in combat."],
                                order = 4,
                                width = 1.49,
                            },
                            colorNow = {
                                type = "color",
                                name = L["Now Color"],
                                desc = L["The glow on the buttons of the first recommendation."],
                                order = 5,
                                width = 1.49,
                            },
                            glowNext = {
                                type = "toggle",
                                name = L["Glow the next recommendation"],
                                desc = L["If enabled, the buttons of the second recommendation glow too, in the next color."],
                                order = 6,
                                width = 1.49,
                            },
                            colorNext = {
                                type = "color",
                                name = L["Next Color"],
                                desc = L["The glow on the buttons of the second recommendation."],
                                order = 7,
                                width = 1.49,
                                disabled = function()
                                    return Hekili.DB.profile.barGlow.glowNext == false
                                end,
                            },
                        },
                    },

                    shareHeader = {
                        type = "header",
                        name = L["Sharing"],
                        order = 996,
                    },

                    shareBtn = {
                        type = "execute",
                        name = L["Share Styles"],
                        desc = L["Your display styles can be shared with other addon users with these export strings.\n\n" .. "You can also import a shared export string here."],
                        func = function()
                            ACD:SelectGroup("Hekili", "displays", "shareDisplays")
                        end,
                        order = 998,
                    },

                    shareDisplays = {
                        type = "group",
                        name = L["|cFF1EFF00Share Styles|r"],
                        desc = L["Your display options can be shared with other addon users with these export strings.\n\n" .. "You can also import a shared export string here."],
                        childGroups = "tab",
                        get = "GetDisplayShareOption",
                        set = "SetDisplayShareOption",
                        order = 999,
                        args = {
                            import = {
                                type = "group",
                                name = L["Import"],
                                order = 1,
                                args = {
                                    stage0 = {
                                        type = "group",
                                        name = "",
                                        inline = true,
                                        order = 1,
                                        args = {
                                            guide = {
                                                type = "description",
                                                name = L["Select a saved Style or paste an import string in the box provided."],
                                                order = 1,
                                                width = "full",
                                                fontSize = "medium",
                                            },

                                            separator = {
                                                type = "header",
                                                name = L["Import String"],
                                                order = 1.5,
                                            },

                                            selectExisting = {
                                                type = "select",
                                                name = L["Select a Saved Style"],
                                                order = 2,
                                                width = "full",
                                                get = function()
                                                    return "0000000000"
                                                end,
                                                set = function(info, val)
                                                    local style = self.DB.global.styles[val]

                                                    if style then
                                                        shareDB.import = style.payload
                                                    end
                                                end,
                                                values = function()
                                                    local db = self.DB.global.styles
                                                    local values = {
                                                        ["0000000000"] = L["Select a Saved Style"],
                                                    }

                                                    for k, v in pairs(db) do
                                                        values[k] = k .. " (|cFF00FF00" .. v.date .. "|r)"
                                                    end

                                                    return values
                                                end,
                                            },

                                            importString = {
                                                type = "input",
                                                name = L["Import String"],
                                                get = function()
                                                    return shareDB.import
                                                end,
                                                set = function(info, val)
                                                    val = val:trim()
                                                    shareDB.import = val
                                                end,
                                                order = 3,
                                                multiline = 5,
                                                width = "full",
                                            },

                                            btnSeparator = {
                                                type = "header",
                                                name = L["Import"],
                                                order = 4,
                                            },

                                            importBtn = {
                                                type = "execute",
                                                name = L["Import Style"],
                                                order = 5,
                                                func = function()
                                                    shareDB.imported, shareDB.error = DeserializeStyle(shareDB.import)

                                                    if shareDB.error then
                                                        shareDB.import = L["The Import String provided could not be decompressed.\n"]
                                                            .. shareDB.error
                                                        shareDB.error = nil
                                                        shareDB.imported = {}
                                                    else
                                                        shareDB.importStage = 1
                                                    end
                                                end,
                                                disabled = function()
                                                    return shareDB.import == ""
                                                end,
                                            },
                                        },
                                        hidden = function()
                                            return shareDB.importStage ~= 0
                                        end,
                                    },

                                    stage1 = {
                                        type = "group",
                                        inline = true,
                                        name = "",
                                        order = 1,
                                        args = {
                                            guide = {
                                                type = "description",
                                                name = function()
                                                    local creates, replaces = {}, {}

                                                    for k, v in pairs(shareDB.imported) do
                                                        if rawget(self.DB.profile.displays, k) then
                                                            insert(replaces, k)
                                                        else
                                                            insert(creates, k)
                                                        end
                                                    end

                                                    local o = ""

                                                    if #creates > 0 then
                                                        o = o
                                                            .. L["The imported style will create the following display(s):  "]
                                                        for i, display in orderedPairs(creates) do
                                                            if i == 1 then
                                                                o = o .. (displayNames[display] or display)
                                                            else
                                                                o = o .. ", " .. (displayNames[display] or display)
                                                            end
                                                        end
                                                        o = o .. ".\n"
                                                    end

                                                    if #replaces > 0 then
                                                        o = o
                                                            .. L["The imported style will overwrite the following display(s):  "]
                                                        for i, display in orderedPairs(replaces) do
                                                            if i == 1 then
                                                                o = o .. (displayNames[display] or display)
                                                            else
                                                                o = o .. ", " .. (displayNames[display] or display)
                                                            end
                                                        end
                                                        o = o .. "."
                                                    end

                                                    return o
                                                end,
                                                order = 1,
                                                width = "full",
                                                fontSize = "medium",
                                            },

                                            separator = {
                                                type = "header",
                                                name = L["Apply Changes"],
                                                order = 2,
                                            },

                                            apply = {
                                                type = "execute",
                                                name = L["Apply Changes"],
                                                order = 3,
                                                confirm = true,
                                                func = function()
                                                    for k, v in pairs(shareDB.imported) do
                                                        if type(v) == "table" then
                                                            migrateDisplay(v)
                                                            self.DB.profile.displays[k] = v
                                                        end
                                                    end
                                                    -- raw tables miss AceDB's `**` defaults: an older export lacks subtables
                                                    ns.UI.LateStyleDefaults()

                                                    shareDB.import = ""
                                                    shareDB.imported = {}
                                                    shareDB.importStage = 2

                                                    self:EmbedDisplayOptions()
                                                    QueueRebuildUI()
                                                end,
                                            },

                                            reset = {
                                                type = "execute",
                                                name = L["Reset"],
                                                order = 4,
                                                func = function()
                                                    shareDB.import = ""
                                                    shareDB.imported = {}
                                                    shareDB.importStage = 0
                                                end,
                                            },
                                        },
                                        hidden = function()
                                            return shareDB.importStage ~= 1
                                        end,
                                    },

                                    stage2 = {
                                        type = "group",
                                        inline = true,
                                        name = "",
                                        order = 3,
                                        args = {
                                            note = {
                                                type = "description",
                                                name = L["Imported settings were successfully applied!\n\nClick Reset to start over, if needed."],
                                                order = 1,
                                                fontSize = "medium",
                                                width = "full",
                                            },

                                            reset = {
                                                type = "execute",
                                                name = L["Reset"],
                                                order = 2,
                                                func = function()
                                                    shareDB.import = ""
                                                    shareDB.imported = {}
                                                    shareDB.importStage = 0
                                                end,
                                            },
                                        },
                                        hidden = function()
                                            return shareDB.importStage ~= 2
                                        end,
                                    },
                                },
                                plugins = {},
                            },

                            export = {
                                type = "group",
                                name = L["Export"],
                                order = 2,
                                args = {
                                    stage0 = {
                                        type = "group",
                                        name = "",
                                        inline = true,
                                        order = 1,
                                        args = {
                                            guide = {
                                                type = "description",
                                                name = L["Select the display style settings to export, then click Export Styles to generate an export string."],
                                                order = 1,
                                                fontSize = "medium",
                                                width = "full",
                                            },

                                            displays = {
                                                type = "header",
                                                name = L["Displays"],
                                                order = 2,
                                            },

                                            exportHeader = {
                                                type = "header",
                                                name = L["Export"],
                                                order = 1000,
                                            },

                                            exportBtn = {
                                                type = "execute",
                                                name = L["Export Style"],
                                                order = 1001,
                                                func = function()
                                                    local disps = {}
                                                    for key, share in pairs(shareDB.displays) do
                                                        if share then
                                                            insert(disps, key)
                                                        end
                                                    end

                                                    shareDB.export = SerializeStyle(unpack(disps))
                                                    shareDB.exportStage = 1
                                                end,
                                                disabled = function()
                                                    local hasDisplay = false

                                                    for key, value in pairs(shareDB.displays) do
                                                        if value then
                                                            hasDisplay = true
                                                            break
                                                        end
                                                    end

                                                    return not hasDisplay
                                                end,
                                            },
                                        },
                                        plugins = {
                                            displays = {},
                                        },
                                        hidden = function()
                                            local plugins =
                                                self.Options.args.displays.args.shareDisplays.args.export.args.stage0.plugins.displays
                                            wipe(plugins)

                                            local i = 1
                                            for dispName, display in pairs(self.DB.profile.displays) do
                                                local pos = 20 + (display.builtIn and display.order or i)
                                                plugins[dispName] = {
                                                    type = "toggle",
                                                    name = function()
                                                        if display.builtIn then
                                                            return "|cFF00B4FF"
                                                                .. (displayNames[dispName] or dispName)
                                                                .. "|r"
                                                        end
                                                        return dispName
                                                    end,
                                                    order = pos,
                                                    width = "full",
                                                }
                                                i = i + 1
                                            end

                                            return shareDB.exportStage ~= 0
                                        end,
                                    },

                                    stage1 = {
                                        type = "group",
                                        name = "",
                                        inline = true,
                                        order = 1,
                                        args = {
                                            exportString = {
                                                type = "input",
                                                name = L["Style String"],
                                                order = 1,
                                                multiline = 8,
                                                get = function()
                                                    return shareDB.export
                                                end,
                                                set = function() end,
                                                width = "full",
                                                hidden = function()
                                                    return shareDB.export == ""
                                                end,
                                            },

                                            instructions = {
                                                type = "description",
                                                name = L["You can copy the above string to share your selected display style settings, or " .. "use the options below to store these settings (to be retrieved at a later date)."],
                                                order = 2,
                                                width = "full",
                                                fontSize = "medium",
                                            },

                                            store = {
                                                type = "group",
                                                inline = true,
                                                name = "",
                                                order = 3,
                                                hidden = function()
                                                    return shareDB.export == ""
                                                end,
                                                args = {
                                                    separator = {
                                                        type = "header",
                                                        name = L["Save Style"],
                                                        order = 1,
                                                    },

                                                    exportName = {
                                                        type = "input",
                                                        name = L["Style Name"],
                                                        get = function()
                                                            return shareDB.styleName
                                                        end,
                                                        set = function(info, val)
                                                            val = val:trim()
                                                            shareDB.styleName = val
                                                        end,
                                                        order = 2,
                                                        width = "double",
                                                    },

                                                    storeStyle = {
                                                        type = "execute",
                                                        name = L["Store Export String"],
                                                        desc = L["By storing your export string, you can save these display settings and retrieve them later if you make changes to your settings.\n\n" .. "The stored style can be retrieved from any of your characters, even if you are using different profiles."],
                                                        order = 3,
                                                        confirm = function()
                                                            if
                                                                shareDB.styleName
                                                                and self.DB.global.styles[shareDB.styleName]
                                                                    ~= nil
                                                            then
                                                                return format(
                                                                    L["There is already a style with the name '%s' -- overwrite it?"],
                                                                    shareDB.styleName
                                                                )
                                                            end
                                                            return false
                                                        end,
                                                        func = function()
                                                            local db = self.DB.global.styles
                                                            db[shareDB.styleName] = {
                                                                date = tonumber(date("%Y%m%d.%H%M%S")),
                                                                payload = shareDB.export,
                                                            }
                                                            shareDB.styleName = ""
                                                        end,
                                                        disabled = function()
                                                            return shareDB.export == "" or shareDB.styleName == ""
                                                        end,
                                                    },
                                                },
                                            },

                                            restart = {
                                                type = "execute",
                                                name = L["Restart"],
                                                order = 4,
                                                func = function()
                                                    shareDB.styleName = ""
                                                    shareDB.export = ""
                                                    wipe(shareDB.displays)
                                                    shareDB.exportStage = 0
                                                end,
                                            },
                                        },
                                        hidden = function()
                                            return shareDB.exportStage ~= 1
                                        end,
                                    },
                                },
                                plugins = {
                                    displays = {},
                                },
                            },
                        },
                    },
                },
                plugins = {},
            }
        db.args.displays = section
        wipe(section.plugins)

        local i = 1

        for name, data in pairs(self.DB.profile.displays) do
            local pos = data.builtIn and data.order or i
            section.plugins[name] = newDisplayOption(db, name, data, pos)
            if not data.builtIn then
                i = i + 1
            end
        end

        section.plugins["Multi"] = newDisplayOption(db, "Multi", self.DB.profile.displays["Primary"], 0)
        MakeMultiDisplayOption(section.plugins, section.plugins.Multi.Multi.args)
    end
end

do
    local impControl = {
        name = "",
        source = (UnitName("player") or "?") .. " @ " .. GetRealmName(),
        apl = L["Paste your SimulationCraft action priority list or profile here."],

        lists = {},
        warnings = "",
    }

    Hekili.ImporterData = impControl

    local function AddWarning(s)
        if impControl.warnings then
            impControl.warnings = impControl.warnings .. s .. "\n"
            return
        end

        impControl.warnings = s .. "\n"
    end

    function Hekili:GetImporterOption(info)
        return impControl[info[#info]]
    end

    function Hekili:SetImporterOption(info, value)
        if type(value) == "string" then
            value = value:trim()
        end
        impControl[info[#info]] = value
        impControl.warnings = nil
    end

    local SEQ_TEXT = { [":"] = ";", ["("] = "[", [")"] = "]" } -- a comment's text on a sequence line's own options

    function Hekili:ImportSimcAPL(name, source, apl, pack)
        name = name or impControl.name
        source = source or impControl.source
        apl = apl or impControl.apl

        impControl.warnings = ""

        local lists = {
            precombat = "",
            default = "",
        }

        local count = 0

        -- Rename the default action list to 'default'
        apl = "\n" .. apl
        apl = apl:gsub("(\n[ +]?actions)(%+?)=", "%1.default%2=")

        local comment

        for line in apl:gmatch("\n([^\n]*)") do
            local newComment = line:match("^# (.+)")
            if newComment then
                if comment then
                    comment = comment .. " " .. newComment
                else
                    comment = newComment
                end
            end

            local list, action = line:match("^[ +]?actions%.(%S-)%+?=/?([^\n]*)")

            if list and action then
                lists[list] = lists[list] or ""

                if action:sub(1, 16) == "call_action_list" or action:sub(1, 15) == "run_action_list" then
                    local name = action:match(",name=(.-),") or action:match(",name=(.-)$")
                    if name then
                        action:gsub(",name=" .. name, ',name="' .. name .. '"')
                    end
                end

                if comment then
                    -- Comments can have the form 'Caption::Description'.
                    -- Any whitespace around the '::' is truncated.
                    local caption, description = comment:match("(.+)::(.*)")
                    if caption and description then
                        -- Truncate whitespace and change commas to semicolons.
                        caption = caption:gsub("%s+$", ""):gsub(",", ";")
                        description = description:gsub("^%s+", ""):gsub(",", ";")
                        -- Replace "[<texture-id>]" in the caption with the escape sequence for the texture.
                        caption = caption:gsub("%[(%d+)%]", "|T%1:0|t")
                        -- Replace "[h:<text>]" in the caption with the escape sequence for the texture string.
                        caption = caption:gsub("%[h:(.-)%]", "|TInterface\\AddOns\\Hekili\\Textures\\%1:0|t")
                        -- Replace "[<text>:<height>:<width>]" in the caption with the escape sequence for the atlas.
                        caption = caption:gsub("%[(.-):(%d+):(%d+)%]", "|A:%1:%2:%3|a")
                        comment = ",caption=" .. caption .. ",description=" .. description
                    else
                        -- Change commas to semicolons.
                        comment = ",description=" .. comment:gsub(",", ";")
                    end
                    local head = action:match("^([%w_]+)")
                    local at = (head == "sequence" or head == "strict_sequence") and action:find(":", 1, true)
                    if at then
                        -- (windows design §3.3) a sequence's own options sit before its first colon; a colon splits
                        -- members and an unclosed ( hides the colons after it, so the text carries neither.
                        -- shortcut: a caption's texture or atlas escape loses its colons here; keep them if sequence
                        -- captions with icons are wanted.
                        action = action:sub(1, at - 1) .. comment:gsub("[:()]", SEQ_TEXT) .. action:sub(at)
                    else
                        action = action .. comment
                    end
                    comment = nil
                end

                lists[list] = lists[list] .. "actions+=/" .. action .. "\n"
            end
        end

        if lists.precombat:len() == 0 then
            lists.precombat = "actions+=/wait,enabled=0"
        end
        if lists.default:len() == 0 then
            lists.default = "actions+=/wait,enabled=0"
        end

        local count = 0
        local output = {}

        for name, list in pairs(lists) do
            local import, warnings = self:ParseActionList(list, true)

            if warnings then
                AddWarning(format(L["The import for '%s' required some automated changes."], name))

                for i, warning in ipairs(warnings) do
                    AddWarning(warning)
                end

                AddWarning("")
            end

            if import then
                output[name] = import

                for i, entry in ipairs(import) do
                    if entry.enabled == nil then
                        entry.enabled = not (entry.action == "heroism" or entry.action == "bloodlust")
                    elseif entry.enabled == "0" or entry.enabled == "false" then
                        entry.enabled = false
                    elseif entry.enabled == "1" or entry.enabled == "true" then
                        entry.enabled = true
                    end
                end

                count = count + 1
            end
        end

        -- (windows design v6 §3.4) the whole priority's windows: each error disables its line, with a warning
        for _, e in ipairs(self.Scripts.CheckWindows(output, name).errors) do
            e.entry.enabled = false
            AddWarning(format(L["List '%s' line %d: %s: %s; entry disabled."], e.list, e.line, e.code, e.text))
        end

        local use_items_found = false
        local trinket1_found = false
        local trinket2_found = false

        for _, list in pairs(output) do
            for i, entry in ipairs(list) do
                if entry.action == "use_items" then
                    use_items_found = true
                elseif entry.action == "trinket1" then
                    trinket1_found = true
                elseif entry.action == "trinket2" then
                    trinket2_found = true
                end
            end
        end

        if not use_items_found and not (trinket1_found and trinket2_found) then
            AddWarning(
                L["This profile is missing support for generic trinkets.  It is recommended that every priority includes either:\n" .. " - [Use Items], which includes any trinkets not explicitly included in the priority; or\n" .. " - [Trinket 1] and [Trinket 2], which will recommend the trinket for the numbered slot."]
            )
        end

        if not output.default then
            output.default = {}
        end
        if not output.precombat then
            output.precombat = {}
        end

        if count == 0 then
            AddWarning(L["No action lists were imported from this profile."])
        else
            AddWarning(format(L["Imported %s action lists."], count))
        end

        return output, impControl.warnings
    end
end

local snapshots = {
    snaps = {},
    empty = {},

    selected = 0,
}

local config = {
    qsDisplay = 99999,

    qsShowTypeGroup = false,
    qsDisplayType = 99999,
    qsTargetsAOE = 3,

    displays = {}, -- auto-populated and recycled.
    displayTypes = {
        [1] = "Primary",
        [2] = "AOE",
        [3] = "Automatic",
        [99999] = " ",
    },

    expanded = {
        cooldowns = true,
    },
    adding = {},
}

local specs = {}
local activeSpec

local function GetCurrentSpec()
    activeSpec = activeSpec or Status.specID
    return activeSpec
end

local function SetCurrentSpec(_, val)
    activeSpec = val
end

local function GetCurrentSpecList()
    return specs
end

-- (spec tree) A spec's node (a child of Priorities) has tabs (Specialization Settings, Targeting, Performance) and, in
-- the options tree, its priorities as children. AceConfigDialog builds the tree from groups whose childGroups is "tree"
-- and a page's tabs from all of its child groups, so a spec node answers by what the dialog is feeding (FeedGroup's
-- path length): the tree (0) sees "tree" and only the priorities; the spec's page (2: packs, spec) sees "tab" and only
-- the tabs. If another AceConfigDialog replaces FeedGroup, feedDepth stays nil and the priorities show as further tabs
-- of their spec.
local ACTIVE_MARK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t " -- before the active priority's name in the tree
local feedDepth
local specNodeMeta = {
    __index = function(_, k)
        if k == "childGroups" then
            return feedDepth == 0 and "tree" or "tab"
        end
    end,
}
local function SpecTabHidden()
    return feedDepth == 0
end
local function SpecPackHidden()
    return feedDepth == 2
end

-- The active spec's row in the options tree: a gold rounded rectangle behind it (Textures/ActiveSpec.tga, made by
-- tools/make_active_spec_texture.py), one texture per tree button made on first use, re-placed after every refresh.
local function MarkActiveSpec(tree)
    local ours = tree:GetUserData("appName") == "Hekili"
    local key = ours and Status.specKey and ("packs\001" .. Status.specKey) -- the spec's row under Priorities
    for _, button in ipairs(tree.buttons) do
        -- AceGUI anchors every row's label 2 px above centre; keep ours level with the icon (re-set each refresh)
        local text = ours and button:IsShown() and button.text
        if text and text.GetPoint then
            local point, rel, relPoint, x = text:GetPoint(1)
            if point then
                text:SetPoint(point, rel, relPoint, x, 0)
            end
        end
        local mark = button.hekiliActive
        if key and button:IsShown() and button.uniquevalue == key then
            if not mark then
                mark = button:CreateTexture(nil, "BACKGROUND")
                mark:SetTexture("Interface\\AddOns\\Hekili\\Textures\\ActiveSpec")
                -- the row's height, but the tree panel's full width (the row itself stops short of the expand toggle)
                mark:SetPoint("TOP", button, "TOP", 0, 0)
                mark:SetPoint("BOTTOM", button, "BOTTOM", 0, 0)
                mark:SetPoint("LEFT", tree.treeframe, "LEFT", 1, 0)
                mark:SetPoint("RIGHT", tree.treeframe, "RIGHT", -1, 0)
                button.hekiliActive = mark
            end
            mark:Show()
        elseif mark then
            mark:Hide()
        end
    end
end

local feed -- AceConfigDialog's own FeedGroup, under the wrapper
local function FeedGroup(dialog, appName, options, container, rootframe, path, isRoot)
    if appName ~= "Hekili" then
        return feed(dialog, appName, options, container, rootframe, path, isRoot)
    end
    if #path == 0 then -- Priorities starts expanded: the specs show under it (the dialog keeps the state per session)
        local status = dialog:GetStatusTable(appName)
        status.groups = status.groups or {}
        status.groups.groups = status.groups.groups or {}
        if status.groups.groups.packs == nil then
            status.groups.groups.packs = true
        end
        -- the current spec's row opens too (set once: a later manual collapse stays)
        local key = Status.specKey and ("packs\001" .. Status.specKey)
        if key and status.groups.groups[key] == nil then
            status.groups.groups[key] = true
        end
    end
    local outer = feedDepth
    feedDepth = #path
    local ok, err = pcall(feed, dialog, appName, options, container, rootframe, path, isRoot)
    feedDepth = outer -- also after an error (a priority's option function can throw)
    if not ok then
        error(err, 0)
    end
    if #path > 0 then
        return
    end
    for _, child in ipairs(container.children) do -- the root's tree, hooked once
        -- AceGUI pools widgets: another addon may get this tree back, hook included; MarkActiveSpec then only hides
        -- our marks (its appName is not Hekili)
        if child.type == "TreeGroup" and not child.hekiliMarks then
            child.hekiliMarks = true
            hooksecurefunc(child, "RefreshTree", MarkActiveSpec)
            MarkActiveSpec(child)
        end
    end
end

--- Wraps AceConfigDialog's FeedGroup (above); again on every open of the options, as an addon loaded later may bring
--- a newer AceConfigDialog whose FeedGroup replaces the wrapper. Another addon's hook on top of ours (same library
--- version) is left alone: we are in its chain, and wrapping it again would loop. A no-op without AceConfigDialog.
local wrappedMinor = false
function Hekili:WrapOptionsDialog()
    if not (ACD and ACD.FeedGroup) or ACD.FeedGroup == FeedGroup then
        return
    end
    local _, minor = LibStub:GetLibrary("AceConfigDialog-3.0", true)
    if minor == wrappedMinor then
        return
    end
    wrappedMinor = minor
    feed = ACD.FeedGroup
    ACD.FeedGroup = FeedGroup
end
Hekili:WrapOptionsDialog()

do
    local packs = {}

    local specNameByID = {}
    local specIDByName = {}
    local packNodes = {} -- [ spec id ] = its priorities' nodes, the spec node's `plugins.packs` (spec tree)
    local specNodes = {} -- [ spec key ] = its node, Priorities' `plugins.specializations` (spec tree)

    -- Where a priority's key sits in an option's path: { "packs", spec, pack, ... } under its spec's node, else
    -- { "packs", pack, ... }. shortcut: a priority stored directly under Priorities and named exactly like a spec key
    -- would read at 3; AceConfig keys would clash there anyway, and on Forever every priority's spec has a node.
    local function PackAt(info)
        return specIDByName[info[2]] and 3 or 2
    end

    -- Selects a priority's node: under its spec's node, or under Priorities when its spec has none.
    local function SelectPack(pack)
        local data = rawget(Hekili.DB.profile.packs, pack)
        local owner = data and packNodes[data.spec] and packNodes[data.spec][pack] and specNameByID[data.spec]
        if not owner then
            return ACD:SelectGroup("Hekili", "packs", pack)
        end
        local outer = feedDepth
        feedDepth = 0 -- SelectGroup reads the spec node's childGroups: the tree's view
        ACD:SelectGroup("Hekili", "packs", owner, pack)
        feedDepth = outer
    end
    function Hekili:SelectPack(pack)
        return SelectPack(pack)
    end

    local shareDB = {
        actionPack = "",
        packName = "",
        export = "",

        import = "",
        imported = {},
        importStage = 0,
    }

    function Hekili:GetPackShareOption(info)
        local n = #info
        local option = info[n]

        return shareDB[option]
    end

    function Hekili:SetPackShareOption(info, val, v2, v3, v4)
        local n = #info
        local option = info[n]

        if type(val) == "string" then
            val = val:trim()
        end

        shareDB[option] = val

        if option == "actionPack" and rawget(self.DB.profile.packs, shareDB.actionPack) then
            shareDB.export = SerializeActionPack(shareDB.actionPack)
        else
            shareDB.export = ""
        end
    end

    function Hekili:SetSpecOption(info, val)
        local n = #info
        local spec, option = info[2], info[n] -- { "packs", spec, ... }

        spec = specIDByName[spec]
        if not spec then
            return
        end

        if type(val) == "string" then
            val = val:trim()
        end

        self.DB.profile.specs[spec] = self.DB.profile.specs[spec] or {}
        self.DB.profile.specs[spec][option] = val

        -- the player's pick: a selector never replaces it, and it activates its spec (Hekili:ActivatePack); "(none)"
        -- only marks it, activating nothing (as a pack's Active toggle switched off)
        if option == "package" then
            if val == "(none)" then
                self:SwitchPriority(self.DB.profile.specs[spec], "(none)", true)
            else
                self:ActivatePack(spec)
            end
        end

        if option == "package" then
            self:UpdateUseItems()
            self:ForceUpdate("SPEC_PACKAGE_CHANGED")
        elseif option == "enabled" then
            ns.StartConfiguration()
        end

        if WeakAuras and WeakAuras.ScanEvents then
            WeakAuras.ScanEvents("HEKILI_SPEC_OPTION_CHANGED", option, val)
        end

        Hekili:UpdateDamageDetectionForCLEU()
    end

    function Hekili:GetSpecOption(info)
        local n = #info
        local spec, option = info[2], info[n] -- { "packs", spec, ... }

        if type(spec) == "string" then
            spec = specIDByName[spec]
        end
        if not spec then
            return
        end

        self.DB.profile.specs[spec] = self.DB.profile.specs[spec] or {}

        if option == "potion" then
            local p = self.DB.profile.specs[spec].potion

            if not Registry.PotionList()[p] then
                return Registry.Potions()[p] and Registry.Potions()[p].key or p
            end
        end

        return self.DB.profile.specs[spec][option]
    end

    function Hekili:SetSpecPref(info, val) end

    function Hekili:GetSpecPref(info) end

    function Hekili:SetAbilityOption(info, val)
        local n = #info
        local ability, option = info[2], info[n]

        local spec = GetCurrentSpec()

        self.DB.profile.specs[spec].abilities[ability][option] = val
        self:ResetSpellCaches() -- a suspended prediction re-reads the preference
        if option == "toggle" then
            Hekili:EmbedAbilityOption(nil, ability)
        end
    end

    function Hekili:GetAbilityOption(info)
        local n = #info
        local ability, option = info[2], info[n]

        local spec = GetCurrentSpec()

        return self.DB.profile.specs[spec].abilities[ability][option]
    end

    function Hekili:SetItemOption(info, val)
        local n = #info
        local item, option = info[2], info[n]

        local spec = GetCurrentSpec()

        self.DB.profile.specs[spec].items[item][option] = val
        self:ResetSpellCaches() -- a suspended prediction re-reads the preference
        if option == "toggle" then
            Hekili:EmbedItemOption(nil, item)
        end
    end

    function Hekili:GetItemOption(info)
        local n = #info
        local item, option = info[2], info[n]

        local spec = GetCurrentSpec()

        return self.DB.profile.specs[spec].items[item][option]
    end

    function Hekili:EmbedAbilityOption(db, key)
        db = db or self.Options
        if not db or not key then
            return
        end

        local ability = Registry.Abilities()[key]
        if not ability then
            return
        end

        local toggles = {}

        local k = AbilityLabel(ability.key)
        local v = ability.key

        if not k or not v then
            return
        end

        local useName = AbilityLabel(v) and AbilityLabel(v):match("|t (.+)$") or ability.name

        if not useName then
            Hekili:Error(
                "No name available for %s (id:%d) in EmbedAbilityOption.",
                ability.key or "no_id",
                ability.id or 0
            )
            useName = ability.key or ability.id or "???"
        end

        local option = db.args.abilities.plugins.actions[v] or {}

        option.type = "group"
        option.name = function()
            return useName .. (Registry.IsDisabled(v, true) and "|cFFFF0000*|r" or "")
        end
        option.order = 1
        option.set = "SetAbilityOption"
        option.get = "GetAbilityOption"
        option.args = {
            disabled = {
                type = "toggle",
                name = function()
                    return format(L["Disable %s"], (ability.item and ability.link or k))
                end,
                desc = function()
                    return format(
                        L["If checked, this ability will |cffff0000NEVER|r be recommended by the addon.  This can cause " .. "issues for some specializations, if other abilities depend on you using |W%s|w."],
                        (ability.item and ability.link or k)
                    )
                end,
                width = 2,
                order = 1,
            },

            boss = {
                type = "toggle",
                name = L["Boss Encounter Only"],
                desc = format(
                    L["If checked, the addon will not recommend |W%s|w unless you are in a boss fight (or encounter).  If left unchecked, |W%s|w can be recommended in any type of fight."],
                    k,
                    k
                ),
                width = 2,
                order = 1.1,
            },

            keybind = {
                type = "input",
                name = L["Override Keybind Text"],
                desc = function()
                    local output =
                        L["If specified, the addon will show this text in place of the auto-detected keybind text when recommending this ability.  " .. "This can be helpful if your keybinds are detected incorrectly or is found on multiple action bars."]

                    local detected = Hekili.KeybindInfo and Hekili.KeybindInfo[ability.key]
                    if detected then
                        output = output .. "\n"

                        for page, text in pairs(detected.upper) do
                            output = format(
                                L["%s\n|cFFFFD100%s|r detected on action page |cFFFFD100%d."],
                                output,
                                text,
                                page
                            )
                        end
                    else
                        output = output .. L["\n|cFFFFD100No keybind detected for this ability.|r"]
                    end

                    return output
                end,
                validate = function(info, val)
                    val = val:trim()
                    if val:len() > 20 then
                        return L["Keybindings should be no longer than 20 characters in length."]
                    end
                    return true
                end,
                width = 2,
                order = 3,
            },

            toggle = {
                type = "select",
                name = L["Require Toggle"],
                desc = L["Specify a required toggle for this action to be used in the addon action list.  When toggled off, abilities are treated " .. "as unusable and the addon will pretend they are on cooldown (unless specified otherwise)."],
                width = 1.5,
                order = 2,
                values = function()
                    table.wipe(toggles)

                    local t = Registry.Abilities()[v].toggle or "none"
                    t = toggleLabel(t)

                    toggles.none = L["None"]
                    toggles.default = format(L["Default |cffffd100(%s)|r"], t)
                    toggles.cooldowns = L["Cooldowns"]
                    toggles.minor_cooldowns = L["Minor CDs"]
                    toggles.defensives = L["Defensives"]
                    toggles.interrupts = L["Interrupts"]
                    toggles.potions = L["Potions"]
                    toggles.custom1 = L["Custom 1"]
                    toggles.custom2 = L["Custom 2"]

                    return toggles
                end,
            },

            targetMin = {
                type = "range",
                name = L["Minimum Targets"],
                desc = format(
                    L["If set above zero, the addon will only allow %s to be recommended, if there are at least this many detected enemies.  All other action list conditions must also be met.\nSet to zero to ignore."],
                    k
                ),
                width = 1.5,
                min = 0,
                softMax = 15,
                max = 100,
                step = 1,
                order = 3.1,
            },

            targetMax = {
                type = "range",
                name = L["Maximum Targets"],
                desc = format(
                    L["If set above zero, the addon will only allow %s to be recommended if there are this many detected enemies (or fewer).  All other action list conditions must also be met.\nSet to zero to ignore."],
                    k
                ),
                width = 1.5,
                min = 0,
                max = 15,
                step = 1,
                order = 3.2,
            },

            dotCap = {
                type = "range",
                name = L["Maximum Applications"],
                desc = L["If set above zero, this ability will not be recommended when it has been applied to this number of targets (or more). If the aura is refreshable on your current target, this limit is ignored.\n\n" .. "Set to zero to ignore this limit."],
                width = 1.5,
                min = 0,
                max = 100,
                step = 1,
                order = 3.25,
            },

            clash = {
                type = "range",
                name = L["Clash"],
                desc = format(
                    L["If set above zero, the addon will pretend %s has come off cooldown this much sooner than it actually has.  " .. "This can be helpful when an ability is very high priority and you want the addon to prefer it over abilities that are available sooner."],
                    k
                ),
                width = 3,
                min = -1.5,
                max = 1.5,
                step = 0.05,
                order = 4,
            },
        }

        db.args.abilities.plugins.actions[v] = option
    end

    local testFrame = CreateFrame("Frame")
    testFrame.Texture = testFrame:CreateTexture()

    function Hekili:EmbedAbilityOptions(db)
        db = db or self.Options
        if not db then
            return
        end

        local abilities = {}
        local toggles = {}

        for k, v in pairs(AbilityList()) do
            local a = Registry.Abilities()[k]
            if a and a.id and (a.id > 0 or a.id < -100) and a.id ~= Registry.GCD_SPELL and not a.item then
                abilities[v] = k
            end
        end

        for k, v in orderedPairs(abilities) do
            local ability = Registry.Abilities()[v]
            local useName = AbilityLabel(v) and AbilityLabel(v):match("|t (.+)$") or ability.name

            if not useName then
                Hekili:Error(
                    "No name available for %s (id:%d) in EmbedAbilityOptions.",
                    ability.key or "no_id",
                    ability.id or 0
                )
                useName = ability.key or ability.id or "???"
            end

            local option = {
                type = "group",
                name = function()
                    return useName .. (Registry.IsDisabled(v, true) and "|cFFFF0000*|r" or "")
                end,
                order = 1,
                set = "SetAbilityOption",
                get = "GetAbilityOption",
                args = {
                    disabled = {
                        type = "toggle",
                        name = function()
                            return format(L["Disable %s"], (ability.item and ability.link or k))
                        end,
                        desc = function()
                            return format(
                                L["If checked, this ability will |cffff0000NEVER|r be recommended by the addon.  This can cause " .. "issues for some specializations, if other abilities depend on you using %s."],
                                (ability.item and ability.link or k)
                            )
                        end,
                        width = 1.5,
                        order = 1,
                    },

                    boss = {
                        type = "toggle",
                        name = L["Boss Encounter Only"],
                        desc = format(
                            L["If checked, the addon will not recommend %s unless you are in a boss fight (or encounter).  If left unchecked, %s can be recommended in any type of fight."],
                            k,
                            k
                        ),
                        width = 1.5,
                        order = 1.1,
                    },

                    lineBreak1 = {
                        type = "description",
                        name = " ",
                        width = "full",
                        order = 1.9,
                    },

                    toggle = {
                        type = "select",
                        name = L["Require Toggle"],
                        desc = L["Specify a required toggle for this action to be used in the addon action list.  When toggled off, abilities are treated " .. "as unusable and the addon will pretend they are on cooldown (unless specified otherwise)."],
                        width = 1.5,
                        order = 1.2,
                        values = function()
                            table.wipe(toggles)

                            local t = Registry.Abilities()[v].toggle or "none"
                            t = toggleLabel(t)

                            toggles.none = L["None"]
                            toggles.default = format(L["Default |cffffd100(%s)|r"], t)
                            toggles.cooldowns = L["Cooldowns"]
                            toggles.minor_cooldowns = L["Minor CDs"]
                            toggles.defensives = L["Defensives"]
                            toggles.interrupts = L["Interrupts"]
                            toggles.potions = L["Potions"]
                            toggles.custom1 = L["Custom 1"]
                            toggles.custom2 = L["Custom 2"]

                            return toggles
                        end,
                    },

                    lineBreak5 = {
                        type = "description",
                        name = "",
                        width = "full",
                        order = 1.29,
                    },

                    -- Test Option for Separate Cooldowns
                    noFeignedCooldown = {
                        type = "toggle",
                        name = L["|cFFFFD100(GLOBAL)|r When Cooldowns Shown Separately, Use Actual Cooldown"],
                        desc = L["If checked |cFFFFD100and|r Cooldowns are Shown Separately |cFFFFD100and|r Cooldowns are enabled, the addon will |cFFFF0000NOT|r pretend your " .. "cooldown abilities are fully on cooldown.\n\nThis may help resolve scenarios where abilities become desynchronized due to behavior differences " .. "between the Cooldowns display and your other displays.\n\n" .. "See |cFFFFD100Toggles|r > |cFFFFD100Cooldowns|r for the |cFFFFD100Cooldown: Show Separately|r feature."],
                        set = function()
                            self.DB.profile.specs[Status.specID].noFeignedCooldown =
                                not self.DB.profile.specs[Status.specID].noFeignedCooldown
                        end,
                        get = function()
                            return self.DB.profile.specs[Status.specID].noFeignedCooldown
                        end,
                        order = 1.3,
                        width = 3,
                    },

                    lineBreak4 = {
                        type = "description",
                        name = "",
                        width = "full",
                        order = 1.9,
                    },

                    targetMin = {
                        type = "range",
                        name = L["Minimum Targets"],
                        desc = format(
                            L["If set above zero, the addon will only allow %s to be recommended, if there are at least this many detected enemies.  All other action list conditions must also be met.\nSet to zero to ignore."],
                            k
                        ),
                        width = 1.5,
                        min = 0,
                        max = 15,
                        step = 1,
                        order = 2,
                    },

                    targetMax = {
                        type = "range",
                        name = L["Maximum Targets"],
                        desc = format(
                            L["If set above zero, the addon will only allow %s to be recommended if there are this many detected enemies (or fewer).  All other action list conditions must also be met.\nSet to zero to ignore."],
                            k
                        ),
                        width = 1.5,
                        min = 0,
                        max = 15,
                        step = 1,
                        order = 2.1,
                    },

                    lineBreak2 = {
                        type = "description",
                        name = "",
                        width = "full",
                        order = 2.11,
                    },

                    dotCap = {
                        type = "range",
                        name = L["Maximum Applications"],
                        desc = L["If set above zero, this ability will not be recommended when it has been applied to this number of targets (or more). If the aura is refreshable on your current target, this limit is ignored.\n\n" .. "Set to zero to ignore this limit."],
                        width = 1.5,
                        min = 0,
                        max = 100,
                        step = 1,
                        order = 2.19,
                    },

                    clash = {
                        type = "range",
                        name = L["Clash"],
                        desc = format(
                            L["If set above zero, the addon will pretend %s has come off cooldown this much sooner than it actually has.  " .. "This can be helpful when an ability is very high priority and you want the addon to prefer it over abilities that are available sooner."],
                            k
                        ),
                        width = 1.5,
                        min = -1.5,
                        max = 1.5,
                        step = 0.05,
                        order = 2.2,
                    },

                    lineBreak3 = {
                        type = "description",
                        name = "",
                        width = "full",
                        order = 2.3,
                    },

                    keybind = {
                        type = "input",
                        name = L["Override Keybind Text"],
                        desc = function()
                            local output =
                                L["If specified, the addon will show this text in place of the auto-detected keybind text when recommending this ability.  " .. "This can be helpful if your keybinds are detected incorrectly or is found on multiple action bars."]

                            local detected = Hekili.KeybindInfo and Hekili.KeybindInfo[ability.key]
                            local found = false

                            if detected then
                                for page, text in pairs(detected.upper) do
                                    if found == false then
                                        output = output .. "\n"
                                        found = true
                                    end
                                    output = format(
                                        L["%s\n|cFFFFD100%s|r detected on action page |cFFFFD100%d."],
                                        output,
                                        text,
                                        page
                                    )
                                end
                            end

                            if not found then
                                output = format(L["%s\n|cFFFFD100No keybind detected for this ability.|r"], output)
                            end

                            return output
                        end,
                        validate = function(info, val)
                            val = val:trim()
                            if val:len() > 6 then
                                return L["Keybindings should be no longer than 6 characters in length."]
                            end
                            return true
                        end,
                        width = 1.5,
                        order = 3,
                    },

                    noIcon = {
                        type = "input",
                        name = L["Icon Replacement"],
                        desc = L["If specified, the addon will attempt to load this texture instead of the default icon.  This can be a texture ID or a path to a texture file.\n\n" .. "Leave blank and press Enter to reset to the default icon."],
                        icon = function()
                            local options = Hekili:GetActiveSpecOption("abilities")
                            return options and options[v] and options[v].icon or nil
                        end,
                        validate = function(info, val)
                            val = val:trim()
                            testFrame.Texture:SetTexture("?")
                            testFrame.Texture:SetTexture(val)
                            return testFrame.Texture:GetTexture() ~= "?"
                        end,
                        set = function(info, val)
                            val = val:trim()
                            if val:len() == 0 then
                                val = nil
                            end

                            local options = Hekili:GetActiveSpecOption("abilities")
                            options[v].icon = val
                        end,
                        hidden = function()
                            local options = Hekili:GetActiveSpecOption("abilities")
                            return (options and rawget(options, v) and options[v].icon)
                        end,
                        width = 1.5,
                        order = 3.1,
                    },

                    hasIcon = {
                        type = "input",
                        name = L["Icon Replacement"],
                        desc = L["If specified, the addon will attempt to load this texture instead of the default icon.  This can be a texture ID or a path to a texture file.\n\n" .. "Leave blank and press Enter to reset to the default icon."],
                        icon = function()
                            local options = Hekili:GetActiveSpecOption("abilities")
                            return options and options[v] and options[v].icon or nil
                        end,
                        validate = function(info, val)
                            val = val:trim()
                            testFrame.Texture:SetTexture("?")
                            testFrame.Texture:SetTexture(val)
                            return testFrame.Texture:GetTexture() ~= "?"
                        end,
                        get = function()
                            local options = Hekili:GetActiveSpecOption("abilities")
                            return options and rawget(options, v) and options[v].icon
                        end,
                        set = function(info, val)
                            val = val:trim()
                            if val:len() == 0 then
                                val = nil
                            end

                            local options = Hekili:GetActiveSpecOption("abilities")
                            options[v].icon = val
                        end,
                        hidden = function()
                            local options = Hekili:GetActiveSpecOption("abilities")
                            return not (options and rawget(options, v) and options[v].icon)
                        end,
                        width = 1.3,
                        order = 3.2,
                    },

                    showIcon = {
                        type = "description",
                        name = "",
                        image = function()
                            local options = Hekili:GetActiveSpecOption("abilities")
                            return options and rawget(options, v) and options[v].icon
                        end,
                        width = 0.2,
                        order = 3.3,
                    },
                },
            }

            db.args.abilities.plugins.actions[v] = option
        end
    end

    function Hekili:EmbedItemOption(db, item)
        db = db or self.Options
        if not db then
            return
        end

        local ability = Registry.Abilities()[item]
        local toggles = {}

        local k = Registry.ItemList()[ability.item] or ability.name
        local v = ability.itemKey or ability.key

        if not item or not ability.item or not k then
            Hekili:Error(
                "Unable to find %s / %s / %s in the itemlist.",
                item or "unknown",
                ability.item or "unknown",
                k or "unknown"
            )
            return
        end

        local option = db.args.items.plugins.equipment[v] or {}

        option.type = "group"
        option.name = function()
            return ability.name .. (Registry.IsDisabled(v, true) and "|cFFFF0000*|r" or "")
        end
        option.order = 1
        option.set = "SetItemOption"
        option.get = "GetItemOption"
        option.args = {
            disabled = {
                type = "toggle",
                name = function()
                    return format(L["Disable %s"], (ability.item and ability.link or k))
                end,
                desc = function()
                    return format(
                        L["If checked, this ability will |cffff0000NEVER|r be recommended by the addon.  This can cause " .. "issues for some specializations, if other abilities depend on you using %s."],
                        (ability.item and ability.link or k)
                    )
                end,
                width = 1.5,
                order = 1,
            },

            boss = {
                type = "toggle",
                name = L["Boss Encounter Only"],
                desc = format(
                    L["If checked, the addon will not recommend %s via [Use Items] unless you are in a boss fight (or encounter).  If left unchecked, %s can be recommended in any type of fight."],
                    k,
                    k
                ),
                width = 1.5,
                order = 1.1,
            },

            keybind = {
                type = "input",
                name = L["Override Keybind Text"],
                desc = L["If specified, the addon will show this text in place of the auto-detected keybind text when recommending this ability.  " .. "This can be helpful if the addon incorrectly detects your keybindings."],
                validate = function(info, val)
                    val = val:trim()
                    if val:len() > 6 then
                        return L["Keybindings should be no longer than 6 characters in length."]
                    end
                    return true
                end,
                width = 1.5,
                order = 2,
            },

            toggle = {
                type = "select",
                name = L["Require Toggle"],
                desc = L["Specify a required toggle for this action to be used in the addon action list.  When toggled off, abilities are treated " .. "as unusable and the addon will pretend they are on cooldown (unless specified otherwise)."],
                width = 1.5,
                order = 3,
                values = function()
                    table.wipe(toggles)

                    toggles.none = L["None"]
                    toggles.default = (
                        Registry.Abilities()[v].toggle
                            and format(L["Default |cffffd100(%s)|r"], toggleLabel(Registry.Abilities()[v].toggle))
                        or L["Default |cffffd100(none)|r"]
                    )
                    toggles.cooldowns = L["Cooldowns"]
                    toggles.minor_cooldowns = L["Minor CDs"]
                    toggles.defensives = L["Defensives"]
                    toggles.interrupts = L["Interrupts"]
                    toggles.potions = L["Potions"]
                    toggles.custom1 = L["Custom 1"]
                    toggles.custom2 = L["Custom 2"]

                    return toggles
                end,
            },

            targetMin = {
                type = "range",
                name = L["Minimum Targets"],
                desc = format(
                    L["If set above zero, the addon will only allow %s to be recommended via [Use Items] if there are at least this many detected enemies.\nSet to zero to ignore."],
                    k
                ),
                width = 1.5,
                min = 0,
                max = 15,
                step = 1,
                order = 5,
            },

            targetMax = {
                type = "range",
                name = L["Maximum Targets"],
                desc = format(
                    L["If set above zero, the addon will only allow %s to be recommended via [Use Items] if there are this many detected enemies (or fewer).\nSet to zero to ignore."],
                    k
                ),
                width = 1.5,
                min = 0,
                max = 15,
                step = 1,
                order = 6,
            },

            clash = {
                type = "range",
                name = L["Clash"],
                desc = format(
                    L["If set above zero, the addon will pretend %s has come off cooldown this much sooner than it actually has.  " .. "This can be helpful when an ability is very high priority and you want the addon to prefer it over abilities that are available sooner."],
                    k
                ),
                width = 1.5,
                min = -1.5,
                max = 1.5,
                step = 0.05,
                order = 7,
            },
        }

        db.args.items.plugins.equipment[v] = option
    end

    function Hekili:EmbedItemOptions(db)
        db = db or self.Options
        if not db then
            return
        end

        local abilities = {}
        local toggles = {}

        for k, v in pairs(Registry.Abilities()) do
            if k == "potion" or v.item and not abilities[v.itemKey or v.key] then
                -- (TRK-3) an item's variant is its own entry, by its list label (its toggle named), not its item's
                local name = rawget(v, "variantOf") and Registry.AbilityList()[v.key]
                    or Registry.ItemList()[v.item]
                    or v.name
                if name then
                    abilities[name] = v.itemKey or v.key
                end
            end
        end

        for k, v in orderedPairs(abilities) do
            local ability = Registry.Abilities()[v]
            local option = {
                type = "group",
                name = function()
                    return ability.name .. (Registry.IsDisabled(v, true) and "|cFFFF0000*|r" or "")
                end,
                order = 1,
                set = "SetItemOption",
                get = "GetItemOption",
                args = {
                    disabled = {
                        type = "toggle",
                        name = function()
                            return format(L["Disable %s"], (ability.item and ability.link or k))
                        end,
                        desc = function()
                            return format(
                                L["If checked, this ability will |cffff0000NEVER|r be recommended by the addon.  This can cause " .. "issues for some specializations, if other abilities depend on you using %s."],
                                (ability.item and ability.link or k)
                            )
                        end,
                        width = 1.5,
                        order = 1.05,
                    },

                    boss = {
                        type = "toggle",
                        name = L["Boss Encounter Only"],
                        desc = format(
                            L["If checked, the addon will not recommend %s via [Use Items] unless you are in a boss fight (or encounter).  If left unchecked, %s can be recommended in any type of fight."],
                            (ability.item and ability.link or k),
                            (ability.item and ability.link or k)
                        ),
                        width = 1.5,
                        order = 1.1,
                    },

                    keybind = {
                        type = "input",
                        name = L["Override Keybind Text"],
                        desc = L["If specified, the addon will show this text in place of the auto-detected keybind text when recommending this ability.  " .. "This can be helpful if the addon incorrectly detects your keybindings."],
                        validate = function(info, val)
                            val = val:trim()
                            if val:len() > 6 then
                                return L["Keybindings should be no longer than 6 characters in length."]
                            end
                            return true
                        end,
                        width = 1.5,
                        order = 2,
                    },

                    toggle = {
                        type = "select",
                        name = L["Require Toggle"],
                        desc = L["Specify a required toggle for this action to be used in the addon action list.  When toggled off, abilities are treated " .. "as unusable and the addon will pretend they are on cooldown (unless specified otherwise)."],
                        width = 1.5,
                        order = 3,
                        values = function()
                            table.wipe(toggles)

                            toggles.none = L["None"]
                            toggles.default = (
                                Registry.Abilities()[v].toggle
                                    and format(
                                        L["Default |cffffd100(%s)|r"],
                                        toggleLabel(Registry.Abilities()[v].toggle)
                                    )
                                or L["Default |cffffd100(none)|r"]
                            )
                            toggles.cooldowns = L["Cooldowns"]
                            toggles.minor_cooldowns = L["Minor CDs"]
                            toggles.defensives = L["Defensives"]
                            toggles.interrupts = L["Interrupts"]
                            toggles.potions = L["Potions"]
                            toggles.custom1 = L["Custom 1"]
                            toggles.custom2 = L["Custom 2"]

                            return toggles
                        end,
                    },

                    targetMin = {
                        type = "range",
                        name = L["Minimum Targets"],
                        desc = format(
                            L["If set above zero, the addon will only allow %s to be recommended via [Use Items] if there are at least this many detected enemies.\nSet to zero to ignore."],
                            (ability.item and ability.link or k)
                        ),
                        width = 1.5,
                        min = 0,
                        max = 15,
                        step = 1,
                        order = 5,
                    },

                    targetMax = {
                        type = "range",
                        name = L["Maximum Targets"],
                        desc = format(
                            L["If set above zero, the addon will only allow %s to be recommended via [Use Items] if there are this many detected enemies (or fewer).\nSet to zero to ignore."],
                            (ability.item and ability.link or k)
                        ),
                        width = 1.5,
                        min = 0,
                        max = 15,
                        step = 1,
                        order = 6,
                    },

                    clash = {
                        type = "range",
                        name = L["Clash"],
                        desc = format(
                            L["If set above zero, the addon will pretend %s has come off cooldown this much sooner than it actually has.  " .. "This can be helpful when an ability is very high priority and you want the addon to prefer it over abilities that are available sooner."],
                            (ability.item and ability.link or k)
                        ),
                        width = 1.5,
                        min = -1.5,
                        max = 1.5,
                        step = 0.05,
                        order = 7,
                    },
                },
            }

            db.args.items.plugins.equipment[v] = option
        end

        self.NewItemInfo = false
    end

    local ToggleCount = {}
    local tAbilities = {}
    local tItems = {}

    -- The Cooldown Manager panel's walk: which item names which of the active spec's auras, by the belief's own match
    -- (§3.1, Presence/CooldownViewer.lua: an entry's linkedSpellIDs, else its spell, override and tooltip spells, each
    -- also through GetOverrideSpell; an entry that also names another aura, an untracked or a secret spell maps
    -- nothing), and which items are on a bar. Read from the client out of combat, never from the belief. Allocates: on
    -- draw only. (The Performance tab's coverage line was removed 2026-11-10, owner: the panel shows the same.)
    local CDM_VIEWERS =
        { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer" }

    local function CdmPlain(v)
        if not Facade.issecretvalue(v) then
            return v
        end
    end

    local function CdmNote(byId, keys, x)
        if Facade.issecretvalue(x) then
            keys[0] = true
        elseif x ~= nil then
            keys[byId[x] or 0] = true
        end
    end

    local function CdmNoteOver(byId, keys, x)
        CdmNote(byId, keys, x)
        x = CdmPlain(x)
        local over = C_Spell and C_Spell.GetOverrideSpell
        if x ~= nil and over then
            local ok, o = pcall(over, x)
            if ok then
                CdmNote(byId, keys, o)
            end
        end
    end

    -- The walk: out of combat, from the client. nil and the reason when it cannot read (in combat: "combat"; not
    -- available: the game's reason, or the plain text). Else { auras, toKey (cooldownID -> aura key, or false: names
    -- several), onBar (cooldownID -> true), pool (cooldownIDs in category order), info (cooldownID -> its info), cat
    -- (cooldownID -> its default category), off (the player turned the Cooldown Manager off) }. Allocates: on draw, and
    -- once a second while the managed layout's check waits.
    local function CdmWalk()
        if InCombatLockdown() then
            return nil, "combat"
        end
        local CV = Facade.C_CooldownViewer
        local ok, avail, reason = false, nil, nil
        if CV and CV.IsCooldownViewerAvailable then
            ok, avail, reason = pcall(CV.IsCooldownViewerAvailable)
        end
        if not ok or CdmPlain(avail) ~= true then -- not available to this player: the game's reason, no advice
            reason = ok and CdmPlain(reason)
            if type(reason) == "string" and reason ~= "" then
                return nil, format(L["The Cooldown Manager is not available: %s"], reason)
            end
            return nil, L["The Cooldown Manager is not available."]
        end

        local byId, auras = {}, Registry.Auras()
        for k, a in orderedPairs(auras) do -- the belief's order (Tracked.lua: sorted keys, the later key wins an ID)
            if a.key == k then
                if type(a.id) == "number" and a.id > 0 then
                    byId[a.id] = k
                end
                local copy = a.copy
                if type(copy) == "number" and copy > 0 then
                    byId[copy] = k
                elseif type(copy) == "table" then
                    for _, v in ipairs(copy) do
                        if type(v) == "number" and v > 0 then
                            byId[v] = k
                        end
                    end
                end
            end
        end

        local toKey, pool, infos, cats = {}, {}, {}, {} -- cooldownID -> aura key, or false (names more than one)
        for c = 0, 8 do
            local okS, set = pcall(CV.GetCooldownViewerCategorySet, c, true)
            set = okS and CdmPlain(set)
            if type(set) == "table" then
                for n = 1, #set do
                    local id = CdmPlain(set[n])
                    local okI, info = pcall(CV.GetCooldownViewerCooldownInfo, id)
                    info = okI and CdmPlain(info)
                    if id ~= nil and type(info) == "table" and toKey[id] == nil then
                        local keys = {}
                        local links = CdmPlain(info.linkedSpellIDs)
                        if type(links) == "table" and #links > 0 then
                            for i = 1, #links do
                                CdmNote(byId, keys, links[i])
                            end
                        else
                            CdmNoteOver(byId, keys, info.spellID)
                            CdmNoteOver(byId, keys, info.overrideSpellID)
                            CdmNoteOver(byId, keys, info.overrideTooltipSpellID)
                        end
                        local one, many = nil, false
                        for k in pairs(keys) do
                            if k ~= 0 then
                                many = many or one ~= nil
                                one = one or k
                            end
                        end
                        if one then
                            toKey[id] = not (many or keys[0]) and one
                            pool[#pool + 1], infos[id], cats[id] = id, info, c
                        end
                    end
                end
            end
        end

        local onBar = {}
        for _, name in ipairs(CDM_VIEWERS) do
            local f = CdmPlain(_G[name])
            local n = type(f) == "table" and f.GetNumChildren and CdmPlain(f:GetNumChildren())
            if type(n) == "number" and n > 0 then
                local kids = { f:GetChildren() }
                for i = 1, n do
                    local c = CdmPlain(kids[i])
                    if type(c) == "table" then
                        local id = CdmPlain(rawget(c, "cooldownID"))
                        if id ~= nil and CdmPlain(rawget(c, "layoutIndex")) ~= nil then
                            onBar[id] = true
                        end
                    end
                end
            end
        end

        return {
            auras = auras,
            toKey = toKey,
            onBar = onBar,
            pool = pool,
            info = infos,
            cat = cats,
            off = CdmPlain(GetCVar("cooldownViewerEnabled")) ~= "1",
        }
    end

    -- (cdm-panel, owner 2026-11-09) The Cooldown Manager panel: one switch per pack aura that an item of the class's
    -- Cooldown Manager pool names alone (the coverage walk's toKey), stored per aura key and per spec in the profile
    -- (profile.specs[ id ].cdm[ key ]; unset: the pack's `cdm`, else on) whether or not the item is on a bar. Gold: an
    -- item of the aura on a bar; grey: in the pool only. One grid, as the game's own Cooldown Settings shows them (owner
    -- 2026-11-09: the client's selfAura flag is no buff/debuff split). A change reaches the belief through
    -- Hekili:CdmSwitchChanged (Tracked.lua): the leaf's map is rebuilt out of combat, at combat end otherwise.
    -- Rebuilt when the options open (ns.StartConfiguration), out of combat; in combat the last cards stay.
    local CDM_GOLD, CDM_GREY = "|cffffd100", "|cff808080"
    local CDM_ON_BAR = L["On a bar: Hekili reads when it is up, and its stacks from Tracked Buffs and Tracked Bars."]
    local CDM_OFF_BAR =
        L["Not on a bar: Hekili estimates it. Show it in the game's Cooldown Settings, or let Hekili arrange the Cooldown Manager."]

    local function CdmSpec()
        local spec = Status.specID
        local specs = Hekili.DB.profile.specs
        return spec and type(specs[spec]) == "table" and specs[spec]
    end

    -- A switch's value with nothing saved: on, unless the class addon sets the aura's cdm off.
    local function CdmDefault(key)
        local aura = Registry.Auras()[key]
        return not (aura and rawget(aura, "cdm") == false)
    end

    local function CdmGet(info)
        local key = type(info) == "table" and info[#info] or info
        local cdm = CdmSpec()
        cdm = cdm and cdm.cdm
        if type(cdm) == "table" and type(cdm[key]) == "boolean" then
            return cdm[key]
        end
        return CdmDefault(key)
    end

    local function CdmSet(info, val)
        local sp = CdmSpec()
        if not sp then
            return
        end
        sp.cdm = sp.cdm or {}
        sp.cdm[info[#info]] = val == true
        Hekili:CdmSwitchChanged()
    end

    -- (lane C5, L1631-L1634) The managed layout's glue: Options/CooldownManagerLayout.lua (ns.CdmLayout) does the work,
    -- this file holds the words, the buttons and when it runs. Nothing is written until the player clicks "Let Hekili
    -- arrange the Cooldown Manager"; the saved table (HekiliCDMLayout, per character) is made at that click. With no
    -- saved table every handler below returns at its first line (no read, no write, no alpha: the harness never opts
    -- in). Runs at PLAYER_ENTERING_WORLD, PLAYER_REGEN_ENABLED, CVAR_UPDATE, the options opening, the Cooldown Manager
    -- settings' OnDataChanged (a flag and a timer, never work inside the client's callback), and once a second while
    -- the post-reload check waits.
    local CdmLayout = ns.CdmLayout
    local cdmStore, cdmTold, cdmErr, cdmTicking, cdmDataQueued, cdmHooked, cdmMissing

    local CDM_MODE = {
        ["pending:reload"] = L["The Hekili layout is written and your own layout is saved. Reload to switch to it."],
        ["pending:checking"] = L["Checking the Hekili layout after the reload."],
        ["managed:"] = L['Hekili arranges the Cooldown Manager: its layout "Hekili" is active and hidden. You can reorder it or add your own entries; keep the auras Hekili reads on Tracked Bars. Your own layout is saved.'],
        ["managed:update"] = L["An aura Hekili reads is not in the Hekili layout yet: update it (a reload)."],
        ["drift:switched"] = L["You switched to another Cooldown Manager layout, so Hekili reads that one. To use the Hekili layout again, open /hekili > Cooldown Manager."],
        ["drift:deleted"] = L["Hekili stopped managing your Cooldown Manager because its layout was changed or removed in Cooldown Settings. To set it up again, open /hekili > Cooldown Manager."],
        ["drift:missing"] = L["Hekili stopped managing your Cooldown Manager because the Hekili layout no longer shows %s on a Tracked Bar. Put it back in Cooldown Settings, or open /hekili > Cooldown Manager and click Update or Restore."],
        ["drift:cdm-off"] = L["The Cooldown Manager is turned off, so Hekili has to estimate your auras. Turn it on in the game options for better recommendations."],
        ["player:check-failed"] = L["The Hekili layout did not take after the reload, so your own layout is still in use. To try again, open /hekili > Cooldown Manager."],
        ["player:restore-failed"] = L["The restore did not take: the Hekili layout is back after the reload. To try again, open /hekili > Cooldown Manager and click Restore."],
    }
    -- One chat line, only when a load or an event makes it worse, never twice for the same mode.
    local CDM_WORSE = {
        ["drift:switched"] = true,
        ["drift:deleted"] = true,
        ["drift:missing"] = true,
        ["drift:cdm-off"] = true,
        ["player:check-failed"] = true,
        ["player:restore-failed"] = true,
    }
    local CDM_ERR = {
        ["cdm-combat"] = L["Not in combat: try again after combat."],
        ["cdm-slots-full"] = L["No free layout slot (5 of 5 used): delete one in the game's Cooldown Settings, then try again."],
        ["cdm-off"] = L["Turn on the Cooldown Manager in the game options first."],
        ["cdm-nothing"] = L["The Cooldown Manager offers none of the auras Hekili reads for this priority: nothing to arrange."],
        ["cdm-write-failed"] = L["The layout write did not read back as written. Hekili tried to put back what was there."],
        ["cdm-not-managed"] = L["Nothing to restore."],
        ["cdm-api"] = L["This game client has no Cooldown Manager layout support: nothing was changed."],
    }

    local function CdmKey()
        local mode, why = CdmLayout.Mode()
        return mode .. ":" .. (why or "")
    end

    -- The mode's words; drift "missing" names the auras (cdmMissing: from the last walk, kept through combat).
    local function CdmLine(key)
        local line = CDM_MODE[key]
        if key == "drift:missing" and line then
            return format(line, cdmMissing or "")
        end
        return line
    end

    -- The names of cooldownIDs, as the cards name them: the entry's spell, else the aura's name.
    local function CdmNames(W, cds)
        local out, getName = {}, C_Spell and C_Spell.GetSpellName
        for _, cd in ipairs(cds) do
            local info, key = W and W.info[cd], W and W.toKey[cd]
            local sid = info and (CdmPlain(info.overrideSpellID) or CdmPlain(info.spellID))
            local name = type(sid) == "number" and getName and CdmPlain(getName(sid))
            if type(name) ~= "string" or name == "" then
                local aura = key and W.auras[key]
                name = aura and type(aura.name) == "string" and aura.name or tostring(cd)
            end
            out[#out + 1] = name
        end
        return table.concat(out, ", ")
    end

    -- The module's ctx from a walk: each card's aura (one the pool names alone) whose switch is on, its cooldownIDs.
    local function CdmContext(W)
        local want, slot = {}, {}
        for _, id in ipairs(W and W.pool or {}) do
            local key = W.toKey[id]
            if key and CdmGet(key) then
                if not slot[key] then
                    slot[key] = {}
                    want[#want + 1] = slot[key]
                end
                insert(slot[key], id)
            end
        end
        return { want = want, catOf = W and W.cat or {}, items = W and W.onBar or {}, hide = Hekili.cdmOff ~= true }
    end

    local CdmRefresh

    local function CdmTick()
        cdmTicking = false
        CdmRefresh(InCombatLockdown() and 0 or 1)
    end

    local function CdmOnData()
        if not cdmDataQueued then
            cdmDataQueued = true
            C_Timer.After(1, function()
                cdmDataQueued = false
                CdmRefresh(0)
            end)
        end
    end

    -- The mode again (out of combat with a fresh walk; in combat the module keeps its last answer).
    function CdmRefresh(elapsed)
        if not CdmLayout.Holds(cdmStore) then
            return
        end
        if not cdmHooked and type(EventRegistry) == "table" and EventRegistry.RegisterCallback then
            cdmHooked = true
            pcall(
                EventRegistry.RegisterCallback,
                EventRegistry,
                "CooldownViewerSettings.OnDataChanged",
                CdmOnData,
                CdmLayout
            )
        end
        local before, ctx, W = CdmKey(), nil, nil
        if not InCombatLockdown() then
            W = CdmWalk()
            ctx = CdmContext(W)
            ctx.elapsed = elapsed
        end
        CdmLayout.Update(cdmStore, ctx)
        local key = CdmKey()
        if ctx and key == "drift:missing" then
            cdmMissing = CdmNames(W, CdmLayout.Missing())
        end
        if key ~= before then
            if CDM_WORSE[key] and key ~= cdmTold then
                Hekili:Print(CdmLine(key))
            end
            cdmTold = key
            LibStub("AceConfigRegistry-3.0"):NotifyChange("Hekili")
        end
        if CdmLayout.Checking() and not cdmTicking then
            cdmTicking = true
            C_Timer.After(1, CdmTick)
        end
    end

    ns.RegisterEvent("PLAYER_ENTERING_WORLD", function()
        if cdmStore == nil then
            cdmStore = _G.HekiliCDMLayout or false
        end -- read once: the saved variables are in
        CdmRefresh(0)
    end)
    ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
        CdmRefresh(0)
    end)
    ns.RegisterEvent("CVAR_UPDATE", function(_, cvar)
        if cvar == "cooldownViewerEnabled" then
            CdmRefresh(0)
        end
    end)

    local function CdmAct(call)
        cdmErr = nil
        if not cdmStore then
            cdmStore = {}
            _G.HekiliCDMLayout = cdmStore -- made at the player's click, never before
        end
        local W = CdmWalk()
        local ok, code = CdmLayout[call](cdmStore, CdmContext(W))
        if not ok then
            cdmErr = CDM_ERR[code] or L["The Cooldown Manager's saved layouts cannot be read: nothing was changed."]
        elseif CdmLayout.Pending() and not InCombatLockdown() and StaticPopup_Show then
            -- ReloadUI straight from the popup's accept (a timer-deferred call is blocked, L1608)
            StaticPopupDialogs.HEKILI_CDM_RELOAD = StaticPopupDialogs.HEKILI_CDM_RELOAD
                or {
                    text = L["Reload now to finish the Cooldown Manager layout."],
                    button1 = L["Reload now"],
                    button2 = L["Later"],
                    OnAccept = function()
                        ReloadUI()
                    end,
                    -- over the options window (FULLSCREEN_DIALOG, SetToplevel: a click raises it): TOOLTIP, as AceConfigDialog's
                    -- own popup; StaticPopup_Show puts DIALOG back on each show
                    OnShow = function(dialog)
                        dialog:SetFrameStrata("TOOLTIP")
                        dialog:SetFrameLevel(3000)
                    end,
                    timeout = 0,
                    whileDead = true,
                    hideOnEscape = true,
                    preferredIndex = 3,
                }
            StaticPopup_Show("HEKILI_CDM_RELOAD")
        end
        CdmRefresh(0)
    end

    -- The panel's mode line: the last refusal, else the mode's words, else nothing.
    local function CdmModeText()
        local key = CdmKey()
        if key == "pending:reload" and select(2, CdmLayout.Pending()) == "restore" then
            return L["Your own layout is written back. Reload to finish."]
        end
        return cdmErr or CdmLine(key) or ""
    end

    local function CdmArrangeName()
        local key = CdmKey()
        if key == "managed:update" or key == "drift:missing" then
            return L["Update the Hekili layout"]
        end
        if key == "drift:switched" or key == "drift:deleted" or key == "player:check-failed" then
            return L["Use the Hekili layout"]
        end
        return L["Let Hekili arrange the Cooldown Manager"]
    end

    local function CdmArrangeHidden()
        local mode, why = CdmLayout.Mode()
        return mode == "pending" or mode == "managed" and why ~= "update" or why == "cdm-off"
    end

    -- Exposed for the panel table below and its spec.
    -- The switches as a plain list for the kit panel (Options/CdmPanelView.lua), by name: { key, text, icon, onBar,
    -- tooltip }; rebuilt with the cards, kept through combat like them.
    local cdmItems = {}

    ns.CdmPanel = {
        Act = CdmAct,
        ModeText = CdmModeText,
        ArrangeName = CdmArrangeName,
        ArrangeHidden = CdmArrangeHidden,
        Refresh = function(e)
            CdmRefresh(e or 0)
        end,
        Store = function()
            return cdmStore
        end,
        Items = function()
            return cdmItems
        end,
        Get = CdmGet,
        Set = function(key, val)
            CdmSet({ key }, val)
        end,
        Default = CdmDefault,
    }

    function Hekili:EmbedCdmOptions(db)
        db = db or self.Options
        if not db then
            return
        end
        local panel = db.args.cdm
        if ns.CdmPage then
            ns.CdmPage.Host(panel)
        end -- the kit page over the entries below (Hekili.cdmPanelOff: these)
        CdmRefresh(0) -- the managed layout's mode as the page opens (nothing without a saved table)
        local W, why = CdmWalk()
        panel.args.state.name = W
                and W.off
                and L["Turn on the Cooldown Manager in the game options: it tells Hekili when your buffs and debuffs are up."]
            or why ~= "combat" and why
            or ""
        if why == "combat" then
            return
        end -- keep the last cards

        local args = panel.args.items.args
        wipe(args)
        cdmItems = {}
        if not W then
            return
        end
        local auras, getName, getIcon = W.auras, C_Spell.GetSpellName, C_Spell.GetSpellTexture
        for _, id in ipairs(W.pool) do
            local key, info = W.toKey[id], W.info[id]
            local aura = key and auras[key]
            if aura then
                local card = args[key]
                if card then -- one card per aura: gold when any of its items is on a bar
                    if W.onBar[id] then
                        card.name, card.desc = CDM_GOLD .. card.label .. "|r", CDM_ON_BAR
                    end
                else
                    local sid = CdmPlain(info.overrideSpellID) or CdmPlain(info.spellID)
                    local name = type(sid) == "number" and getName and CdmPlain(getName(sid))
                    if type(name) ~= "string" or name == "" then
                        name = type(aura.name) == "string" and aura.name or key
                    end
                    local icon = type(sid) == "number" and getIcon and CdmPlain(getIcon(sid))
                    if not icon and type(aura.id) == "number" and aura.id > 0 and getIcon then
                        icon = CdmPlain(getIcon(aura.id))
                    end
                    args[key] = {
                        type = "toggle",
                        name = (W.onBar[id] and CDM_GOLD or CDM_GREY) .. name .. "|r",
                        label = name,
                        desc = W.onBar[id] and CDM_ON_BAR or CDM_OFF_BAR, -- the card's badge: what Hekili sees, the fix
                        image = icon or nil, -- AceConfig validates a toggle's keys: image yes, imageWidth/Height no; never false
                        width = 1,
                        get = CdmGet,
                        set = CdmSet,
                    }
                end
            end
        end
        local keys = {} -- by name
        for k in pairs(args) do
            keys[#keys + 1] = k
        end
        sort(keys, function(a, b)
            return args[a].label < args[b].label
        end)
        for i, k in ipairs(keys) do
            local o = args[k]
            cdmItems[i] = { key = k, text = o.label, icon = o.image, onBar = o.desc == CDM_ON_BAR, tooltip = o.desc }
            o.order, o.label = i, nil
        end
    end

    -- (spec tree) The right half of a spec page's top row: "Activate <Spec>" while another spec is active (as
    -- /hekili spec: it activates the spec's pack in place, the player's from then on, kept for the current talent tree:
    -- Hekili:ActivatePack), else the gold "Active" marker.
    local function AddActivateOptions(args, key, name, texture)
        args.activate = {
            type = "execute",
            name = format(L["Activate %s"], name),
            desc = format(
                L["Recommend for %s from now on. The choice is kept for your current talent tree: " .. "a talent swap to another tree activates the specialization chosen for that one (also " .. "|cFFFFD100/hekili spec name|r)."],
                name
            ),
            order = 1.2,
            width = 1.5,
            func = function()
                Hekili:SetSpecChoice(key)
            end,
            hidden = function()
                return Status.specKey == key
            end,
        }
        args.activeMarker = {
            type = "description",
            name = L["|cFFFFD100Active|r"],
            image = texture,
            imageCoords = { 0.15, 0.85, 0.15, 0.85 },
            imageWidth = 20,
            imageHeight = 20,
            fontSize = "medium",
            order = 1.3,
            width = 1.5,
            hidden = function()
                return Status.specKey ~= key
            end,
        }
    end

    -- Options table constructors.
    function Hekili:EmbedSpecOptions(db)
        db = db or self.Options
        if not db then
            return
        end

        local kit = Registry.Kit()
        local trees = kit and kit.trees
        local i = 1

        while true do
            local id, name, description, texture, role
            local tree = trees and trees[i]
            if trees then
                if not tree then
                    break
                end
                id, name, texture, role = tree.id, tree.name, tree.texture, tree.role
            else
                id, name, description, texture, role = GetSpecializationInfo(i)
                if not id or id == 0 then
                    break
                end
            end
            if description then
                description = description:match("^(.-)\n")
            end

            local spec = Registry.Specs()[id]

            if spec then
                local sName = tree and tree.key or lower(name)
                specNameByID[id] = sName
                specIDByName[sName] = id

                specs[id] = Hekili:ZoomedTextureWithText(
                    texture or (Registry.Specs()[id] and Registry.Specs()[id].texture),
                    name
                )

                local slot = i -- this spec's slot for the order function (`i` moves on)
                local options = {
                    type = "group",
                    -- the active spec in gold when the tree's mark cannot be placed (the FeedGroup wrapper not live)
                    name = function()
                        return feedDepth == nil and Status.specID == id and ("|cFFFFD100" .. name .. "|r") or name
                    end,
                    icon = texture,
                    iconCoords = { 0.15, 0.85, 0.15, 0.85 },
                    desc = description,
                    -- the active spec first, then the others in talent-tab order
                    order = function()
                        return Status.specID == id and 50 or 50 + slot
                    end,
                    get = "GetSpecOption",
                    set = "SetSpecOption",

                    args = {
                        core = {
                            type = "group",
                            name = L["Specialization Settings"],
                            desc = format(L["Core features and specialization options for %s."], specs[id]),
                            order = 1,
                            hidden = SpecTabHidden,
                            args = {
                                disableSpacer = {
                                    type = "description",
                                    name = " ",
                                    order = 9999,
                                    width = "full",
                                },

                                -- the stored flag is `enabled`; the toggle shows its inverse
                                enabled = {
                                    type = "toggle",
                                    name = format(L["Disable %s"], name),
                                    desc = L["No recommendations while this specialization is active."],
                                    descStyle = "inline",
                                    order = 10000,
                                    width = "full",
                                    get = function(info)
                                        return Hekili:GetSpecOption(info) == false
                                    end,
                                    set = function(info, val)
                                        Hekili:SetSpecOption(info, not val)
                                    end,
                                },

                                package = {
                                    type = "select",
                                    name = L["Priority"],
                                    desc = L["The addon will use the selected package when making its priority recommendations."],
                                    order = 1,
                                    width = 1.35,
                                    values = function(info, val)
                                        wipe(packs)

                                        for key, pkg in pairs(self.DB.profile.packs) do
                                            local label = Registry.PackLabel(key)
                                            local pname = pkg.builtIn and "|cFF00B4FF" .. label .. "|r" or label
                                            if pkg.spec == id then
                                                packs[key] = Hekili:ZoomedTextureWithText(
                                                    texture or (Registry.Specs()[id] and Registry.Specs()[id].texture),
                                                    pname
                                                )
                                            end
                                        end

                                        packs["(none)"] = L["(none)"]

                                        return packs
                                    end,
                                },

                                openPackage = {
                                    type = "execute",
                                    name = "",
                                    desc = L["Open and view this priority pack and its action lists."],
                                    image = GetAtlasFile("communities-icon-searchmagnifyingglass"),
                                    imageCoords = GetAtlasCoords("communities-icon-searchmagnifyingglass"),
                                    imageHeight = 24,
                                    imageWidth = 24,
                                    disabled = function(info, val)
                                        local pack = self.DB.profile.specs[id].package
                                        return rawget(self.DB.profile.packs, pack) == nil
                                    end,
                                    func = function()
                                        SelectPack(self.DB.profile.specs[id].package)
                                    end,
                                    order = 1.1,
                                    width = 0.15,
                                },

                                potion = {
                                    type = "select",
                                    name = L["Potion"],
                                    desc = L["Unless otherwise specified in the priority, the selected potion will be recommended."],
                                    order = 3,
                                    width = 1.5,
                                    values = Registry.PotionList(),
                                    get = function()
                                        local p = self.DB.profile.specs[id].potion
                                            or Registry.Specs()[id].options.potion
                                            or "default"
                                        if not Registry.PotionList()[p] then
                                            p = "default"
                                        end
                                        return p
                                    end,
                                },

                                blankLine1 = {
                                    type = "description",
                                    name = "",
                                    order = 2,
                                    width = "full",
                                },
                            },
                            plugins = {
                                settings = {},
                            },
                        },

                        targets = {
                            type = "group",
                            name = L["Targeting"],
                            desc = L["Settings related to how enemies are identified and counted."],
                            order = 3,
                            hidden = SpecTabHidden,
                            args = {
                                targetsHeader = {
                                    type = "description",
                                    name = L["These settings control how targets are counted when generating ability recommendations.\n\nBy default, the number of " .. "targets is shown on the bottom-right of the primary icon in the Primary and AOE displays, unless only one target is " .. "detected.\n\n" .. "Your true in-game target is always counted. \n\n|cFFFF0000WARNING:|r 'Soft' targets from the Action Targeting system are not presently supported.\n\n"],
                                    width = "full",
                                    fontSize = "medium",
                                    order = 0.01,
                                },
                                yourTarget = {
                                    type = "toggle",
                                    name = L["Your Target"],
                                    desc = L["Your actual target is always counted as an enemy, even if you do not have a target.\n\n" .. "This setting cannot be disabled."],
                                    width = "full",
                                    get = function()
                                        return true
                                    end,
                                    set = function() end,
                                    order = 0.02,
                                },

                                -- Damage Detection Quasi-Group
                                damage = {
                                    type = "toggle",
                                    name = L["Count Damaged Enemies"],
                                    desc = format(
                                        L["If checked, targets you've damaged will be counted as a valid enemy for several seconds, distinguishing them from other enemies " .. "that you have not attacked.\n\n" .. "%s Auto-enabled when nameplates are disabled\n\n" .. "%s Recommended for |cffffd100ranged|r unable to use |cffffd100Pet-Based Target Detection|r"],
                                        CreateAtlasMarkup("services-checkmark"),
                                        CreateAtlasMarkup("services-checkmark")
                                    ),
                                    width = "full",
                                    order = 0.3,
                                },

                                dmgGroup = {
                                    type = "group",
                                    inline = true,
                                    name = L["Damage Detection"],
                                    order = 0.4,
                                    hidden = function()
                                        return self.DB.profile.specs[id].damage == false
                                    end,
                                    args = {
                                        damagePets = {
                                            type = "toggle",
                                            name = L["Include Enemies Damaged by Your Pets and Minions"],
                                            desc = L["If checked, the addon will count enemies that your pets or minions have hit (or hit you) within the past several seconds.  " .. "This may give misleading target counts if your pet/minions are spread out over the battlefield."],
                                            order = 2,
                                            width = "full",
                                        },

                                        damageExpiration = {
                                            type = "range",
                                            name = L["Timeout"],
                                            desc = L["Enemies will be counted until they have been ignored/undamaged for this period of time (or they die).\n\n" .. "Ideally, this period should reflect enough time that to continue to do AOE/cleave damage to enemies in this period, but not so long that enemies " .. "could have wandered out of range."],
                                            softMin = 3,
                                            min = 1,
                                            max = 10,
                                            step = 0.1,
                                            order = 1,
                                            width = 1.5,
                                        },

                                        damageDots = {
                                            type = "toggle",
                                            name = L["Include Enemies With Your DOTs / Debuffs"],
                                            desc = L["When checked, enemies that have your debuffs or damage-over-time effects will be counted as targets, regardless of their location on the battlefield.\n\n" .. "This may not be ideal for melee specializations, as enemies may wander away after you've applied your dots/bleeds.  If |cFFFFD100Count Nameplates|r is " .. "enabled, enemies that are no longer in range will be filtered.\n\n" .. "Recommended for ranged specializations that will DoT multiple enemies and do not rely on the enemy being stacked for AOE damage."],
                                            width = "full",
                                            order = 3,
                                        },

                                        damageOnScreen = {
                                            type = "toggle",
                                            name = L["Filter Off-Screen (Nameplate-less) Enemies"],
                                            desc = function()
                                                return L["If checked, the damage-based target system will only count enemies that are on screen.  If unchecked, offscreen targets can be included in target counts.\n\n"]
                                                    .. (
                                                        GetCVar("nameplateShowEnemies") == "0"
                                                            and L["|cFFFF0000Requires Enemy Nameplates|r"]
                                                        or L["|cFF00FF00Requires Enemy Nameplates|r"]
                                                    )
                                            end,
                                            width = "full",
                                            order = 4,
                                        },
                                    },
                                },
                                nameplates = {
                                    type = "toggle",
                                    name = L["Count Nameplates Near You"],
                                    desc = format(
                                        L["If checked, enemy nameplates within the specified radius of your character will be counted as enemy targets.\n\n" .. "%s Recommended for melee specializations using a range of 10 yds or fewer\n\n" .. "%s Ranged specializations count enemies in combat out to the radius; target swaps need it."],
                                        AtlasToString("common-icon-checkmark"),
                                        AtlasToString("common-icon-checkmark")
                                    ),
                                    width = "full",
                                    order = 0.1,
                                },

                                petbased = {
                                    type = "toggle",
                                    name = L["Count Targets Near Your Pet"],
                                    desc = function()
                                        local msg =
                                            L["If checked and properly configured, the addon will count targets near your pet as valid targets, when your target is also within range of your pet."]

                                        if Hekili:HasPetBasedTargetSpell() then
                                            local spell = Hekili:GetPetBasedTargetSpell()
                                            local link = Hekili:GetSpellLinkWithTexture(spell)

                                            msg = msg
                                                .. "\n\n"
                                                .. format(
                                                    L["%s|w|r is on your action bar and will be used for all your %s pets."],
                                                    link,
                                                    (UnitClass("player"))
                                                )
                                        else
                                            msg = msg
                                                .. L["\n\n|cFFFF0000Requires pet ability on one of your action bars.|r"]
                                        end

                                        if GetCVar("nameplateShowEnemies") == "1" then
                                            msg = msg
                                                .. L["\n\nEnemy nameplates are |cFF00FF00enabled|r and will be used to detect targets near your pet."]
                                        else
                                            msg = msg .. L["\n\n|cFFFF0000Requires enemy nameplates.|r"]
                                        end

                                        return msg
                                    end,
                                    width = "full",
                                    hidden = function()
                                        return Hekili:GetPetBasedTargetSpells() == nil
                                    end,
                                    order = 0.2,
                                },

                                petbasedGuidance = {
                                    type = "description",
                                    name = function()
                                        local out

                                        if not self:HasPetBasedTargetSpell() then
                                            out =
                                                L["For pet-based detection to work, you must take an ability from your |cFF00FF00pet's spellbook|r and place it on one of |cFF00FF00your|r action bars.\n\n"]
                                            local spells = Hekili:GetPetBasedTargetSpells()

                                            if not spells then
                                                return " "
                                            end

                                            out = out
                                                .. L["For %s, %s is recommended due to its range.  It will work for all your pets."]

                                            if spells.count > 1 then
                                                out = out .. L["\nAlternative(s): "]
                                            end

                                            local n = 1

                                            local link = Hekili:GetSpellLinkWithTexture(spells.best)
                                            out = format(out, UnitClass("player"), link)
                                            -- sorted: pairs() order differs per client/VM, and the list is shown to the player (L1939)
                                            local alts = {}
                                            for spell in pairs(spells) do
                                                if type(spell) == "number" and spell ~= spells.best then
                                                    alts[#alts + 1] = spell
                                                end
                                            end
                                            table.sort(alts)

                                            for _, spell in ipairs(alts) do
                                                n = n + 1

                                                link = Hekili:GetSpellLinkWithTexture(spell)

                                                if n == 2 and spells.count == 2 then
                                                    out = out .. link .. "."
                                                elseif n ~= spells.count then
                                                    out = out .. link .. ", "
                                                else
                                                    out = out .. format(L["and %s."], link)
                                                end
                                            end
                                        end

                                        if GetCVar("nameplateShowEnemies") ~= "1" then
                                            if not out then
                                                out =
                                                    L["|cFFFF0000WARNING!|r  Pet-based target detection requires |cFFFFD100enemy nameplates|r to be enabled."]
                                            else
                                                out = out
                                                    .. L["\n\n|cFFFF0000WARNING!|r  Pet-based target detection requires |cFFFFD100enemy nameplates|r to be enabled."]
                                            end
                                        end

                                        return out
                                    end,
                                    fontSize = "medium",
                                    width = "full",
                                    disabled = function(info, val)
                                        if Hekili:GetPetBasedTargetSpells() == nil then
                                            return true
                                        end
                                        if self.DB.profile.specs[id].petbased == false then
                                            return true
                                        end
                                        if self:HasPetBasedTargetSpell() and GetCVar("nameplateShowEnemies") == "1" then
                                            return true
                                        end

                                        return false
                                    end,
                                    order = 0.21,
                                    hidden = function()
                                        return not self.DB.profile.specs[id].petbased
                                    end,
                                },

                                npGroup = {
                                    type = "group",
                                    inline = true,
                                    name = L["Nameplate Detection"],
                                    order = 0.11,
                                    hidden = function()
                                        return not self.DB.profile.specs[id].nameplates
                                    end,
                                    args = {
                                        nameplateRequirements = {
                                            type = "description",
                                            name = L["This feature requires that |cFFFFD100Show Enemy Nameplates|r and |cFFFFD100Show All Nameplates|r are both enabled."],
                                            width = "full",
                                            hidden = function()
                                                return GetCVar("nameplateShowEnemies") == "1"
                                                    and GetCVar("nameplateShowAll") == "1"
                                            end,
                                            order = 1,
                                        },

                                        nameplateShowEnemies = {
                                            type = "toggle",
                                            name = L["Show Enemy Nameplates"],
                                            desc = L["If checked, enemy nameplates will be displayed and can be used to count enemy targets."],
                                            width = 1.4,
                                            get = function()
                                                return GetCVar("nameplateShowEnemies") == "1"
                                            end,
                                            set = function(info, val)
                                                if InCombatLockdown() then
                                                    return
                                                end
                                                SetCVar("nameplateShowEnemies", val and "1" or "0")
                                            end,
                                            hidden = function()
                                                return GetCVar("nameplateShowEnemies") == "1"
                                                    and GetCVar("nameplateShowAll") == "1"
                                            end,
                                            order = 1.2,
                                        },

                                        nameplateShowAll = {
                                            type = "toggle",
                                            name = L["Show All Nameplates"],
                                            desc = L["If checked, all enemy nameplates (rather than just your target) will be displayed and can be used to count enemy targets."],
                                            width = 1.4,
                                            get = function()
                                                return GetCVar("nameplateShowAll") == "1"
                                            end,
                                            set = function(info, val)
                                                if InCombatLockdown() then
                                                    return
                                                end
                                                SetCVar("nameplateShowAll", val and "1" or "0")
                                            end,
                                            hidden = function()
                                                return GetCVar("nameplateShowEnemies") == "1"
                                                    and GetCVar("nameplateShowAll") == "1"
                                            end,
                                            order = 1.3,
                                        },

                                        nameplateRange = {
                                            type = "range",
                                            name = L["Enemy Range Radius"],
                                            desc = L["If |cFFFFD100Count Nameplates|r is enabled, enemies within this range will be included in target counts. " .. "Beyond 10 yards, only enemies in combat are counted.\n\n" .. "This setting is only available if |cFFFFD100Show Enemy Nameplates|r and |cFFFFD100Show All Nameplates|r are both enabled."],
                                            width = "full",
                                            order = 0.1,
                                            min = 0,
                                            max = 100,
                                            step = 1,
                                            hidden = function()
                                                return not (
                                                    GetCVar("nameplateShowEnemies") == "1"
                                                    and GetCVar("nameplateShowAll") == "1"
                                                )
                                            end,
                                        },
                                    },
                                },

                                cycle = {
                                    type = "toggle",
                                    name = L["Allow Target Swaps |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t"],
                                    desc = L["When target swapping is enabled, an icon (|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t) may be shown when you should use an ability on a different target.\n\n" .. "This works well for some specs that simply want to apply a debuff to another target, but can be less-effective for specializations that are concerned with " .. "maintaining dots/debuffs based on their durations.\n\nThis feature is targeted for improvement in a future update."],
                                    width = "full",
                                    order = 6,
                                },

                                cycleGroup = {
                                    type = "group",
                                    name = L["Secondary Targets"],
                                    inline = true,
                                    -- hidden (option D, owner decision 3): the swaps use its default 6 s on the joined estimates (X5 H-MT3)
                                    hidden = function()
                                        return true
                                    end,
                                    order = 7,
                                    args = {
                                        cycle_min = {
                                            type = "range",
                                            name = L["Filter by Time-to-Die"],
                                            desc = L["When |cffffd100Recommend Target Swaps|r is checked, this value determines which targets are counted for target swapping purposes.  If set to 5, target swapping will " .. "not be recommended if no other target will live 5 seconds or longer.  This can be beneficial to avoid applying damage-over-time effects to a target that will die " .. "too quickly to be damaged by them.\n\nSet to 0 to count all detected targets."],
                                            width = "full",
                                            min = 0,
                                            max = 15,
                                            step = 1,
                                            order = 1,
                                        },
                                    },
                                },

                                aoe = {
                                    type = "range",
                                    name = L["Minimum Targets for Dedicated AOE Recommendations"],
                                    desc = L['When the AOE display is shown (or AOE mode is active), its recommendations will assume that there are at least this many targets available. \n\nThis can be useful with the Dual display mode to guarantee your AOE priority is shown if it doesn\'t normally change until, for example, 5 targets. \n\nUsing a setting of 5 would make sure the right priority is followed for "AOE" mode. Different values may be optimal different specializations and builds.'],
                                    width = "full",
                                    min = 2,
                                    max = 10,
                                    step = 1,
                                    order = 10,
                                },
                            },
                        },

                        performance = {
                            type = "group",
                            name = L["Performance"],
                            order = 10,
                            hidden = SpecTabHidden,
                            args = {
                                frameBudget = {
                                    type = "range",
                                    name = L["Frame Budget"],
                                    desc = L["This setting determines how much time can be used to calculate recommendations."],
                                    min = 0.1,
                                    softMin = 0.2,
                                    softMax = 0.9,
                                    max = 1,
                                    step = 0.05,
                                    isPercent = true,
                                    get = function(_)
                                        return Hekili.DB.profile.performance.frameBudget or 0.7
                                    end,
                                    set = function(_, v)
                                        Hekili.DB.profile.performance.frameBudget = v
                                    end,
                                    order = 1,
                                    width = "full",
                                },
                                frameBudgetInfo = {
                                    type = "description",
                                    name = function()
                                        -- Use smoothed FPS from UI.lua to avoid menu-induced frame drops
                                        local smoothedFPS = Hekili.GetSmoothedFPS and Hekili.GetSmoothedFPS() or nil
                                        local rawFPS = GetFramerate()
                                        local fps = smoothedFPS or 60

                                        -- Safeguard: ensure FPS is reasonable (between 10 and 300)
                                        if fps < 10 then
                                            fps = 60
                                        end

                                        local budget = Hekili.DB.profile.performance.frameBudget or 0.7
                                        local frameBudgetMs = (1000 / fps) * budget

                                        return L["\nThis setting determines how much time can be used to generate recommendations.\n\n" .. "|cFFFFD100• Higher values|r allow recommendations to |cFF00FF00update more quickly|r but may risk lowering your frame rate, " .. "especially when other addons are working at the same time.\n" .. "|cFFFFD100• Lower values|r mean recommendations may update more slowly but may |cFF00FF00preserve your frame rate|r.\n\n" .. 
"Adjust this budget to balance |cFF00FF00smooth gameplay|r and |cFF00FF00responsive recommendations|r. " .. "Use the highest value that feels smooth on your system without your screen freezing or stuttering.\n\n" .. 
"|cFF00B4FFDefault (recommended)|r: |cFFFFD10070%|r\n\n"] .. 
format(
                                            L["At |cFFFFD700%.1f FPS|r, a budget of |cFFFFD700%s%%|r " .. "allows up to |cFFFFD700%.2f ms|r of frame time per update. Recommendations that take longer " .. "to calculate will be delayed by at least 1 frame."],
                                            fps,
                                            budget * 100,
                                            frameBudgetMs
                                        )
                                    end,
                                    fontSize = "medium",
                                    order = 2,
                                    width = "full",
                                },
                                -- Forever E9: the forecast window, global across classes.
                                forecastHeader = {
                                    type = "header",
                                    name = L["Forecast"],
                                    order = 10,
                                },
                                forecastWindow = {
                                    type = "range",
                                    name = L["Forecast window (s)"],
                                    desc = L["How far ahead the recommendations look for the next affordable action. A resource paid by swings can take longer to arrive than one that regenerates steadily; raise it if the queue sits empty while that resource builds."],
                                    min = 5,
                                    max = 30,
                                    step = 1,
                                    get = function(_)
                                        return Hekili.DB.profile.performance.forecastWindow or 15
                                    end,
                                    set = function(_, v)
                                        Hekili.DB.profile.performance.forecastWindow = v
                                    end,
                                    order = 11,
                                    width = "full",
                                },
                                forecastWindowInfo = {
                                    type = "description",
                                    name = function()
                                        local window = Hekili.DB.profile.performance.forecastWindow or 15

                                        return L["\nThis setting determines how far ahead the Primary and AOE recommendations look for the next affordable action, " .. "and how far the resource forecast runs.\n\n" .. "|cFFFFD100• Higher values|r show the next action while a resource paid by swings is still building, so the queue " .. "|cFF00FF00stays filled at the pull|r, at a small cost per recommendation that grows with the window.\n" .. "|cFFFFD100• Lower values|r |cFF00FF00cost less|r and suit a resource that regenerates steadily.\n\n" .. 
"The other displays (Cooldowns, Defensives, Interrupts) keep their own |cFFFFD100Forecast Period|r in their display settings.\n\n" .. 
"|cFF00B4FFDefault|r: |cFFFFD10015 s|r\n\n"] .. 
L["A separate Cooldowns, Defensives or Interrupts display with a longer Forecast Period makes the resource forecast run that far."] .. "\n\n" .. 
format(
                                            L["Current window: |cFF00FF00%s s|r"],
                                            window
                                        )
                                    end,
                                    fontSize = "medium",
                                    order = 12,
                                    width = "full",
                                },
                            },
                        },
                    },
                }

                local specCfg = Registry.Specs()[id] and Registry.Specs()[id].settings
                local specProf = self.DB.profile.specs[id]

                if #specCfg > 0 then
                    options.args.core.plugins.settings.prefSpacer = {
                        type = "description",
                        name = " ",
                        order = 100,
                        width = "full",
                    }

                    options.args.core.plugins.settings.prefHeader = {
                        type = "header",
                        name = format(L["%s Preferences"], specs[id]),
                        order = 100.1,
                    }

                    for i, option in ipairs(specCfg) do
                        if i > 1 and i % 2 == 1 then
                            -- Insert line break.
                            options.args.core.plugins.settings[sName .. "LB" .. i] = {
                                type = "description",
                                name = "",
                                width = "full",
                                order = option.info.order - 0.01,
                            }
                        end

                        local section = option.section -- RegisterSetting's: a header and its text before it
                        if section and section ~= (specCfg[i - 1] or {}).section then
                            options.args.core.plugins.settings[sName .. "Section" .. i] = {
                                type = "header",
                                name = function()
                                    return (Hekili:ResolveTokens(section.name, "plain"))
                                end,
                                order = option.info.order - 0.04,
                            }
                            options.args.core.plugins.settings[sName .. "SectionText" .. i] = {
                                type = "description",
                                name = function()
                                    return (Hekili:ResolveTokens(section.desc, "plain"))
                                end,
                                fontSize = "medium",
                                width = "full",
                                order = option.info.order - 0.03,
                            }
                        end

                        options.args.core.plugins.settings[option.name] = PlainTokens(option.info) -- unset: the default (settings store)
                    end
                end

                setmetatable(options, specNodeMeta) -- childGroups: the tree's view or the page's (above)
                packNodes[id] = packNodes[id] or {}
                options.plugins = { packs = packNodes[id] } -- its priorities (EmbedPackOptions)

                if tree then
                    AddActivateOptions(options.args.core.args, sName, name, texture)
                    -- the spec settings page on the UI kit (Options/SettingsPageView.lua): the specs whose pack declares it
                    if not tree.unsupported and tree.settingsPage then
                        ns.SettingsPage.Host(options.args.core, id)
                    end
                    if tree.unsupported then -- no priorities on Forever: the page says why nothing shows
                        specs[id] = nil -- and no priority can be made for it (the spec lists of the Priorities)
                        options.args = {
                            core = {
                                type = "group",
                                name = L["Specialization Settings"],
                                order = 1,
                                hidden = SpecTabHidden,
                                args = {
                                    notice = {
                                        type = "description",
                                        name = format(
                                            L["No priorities on Forever for %s: Hekili Forever recommends " .. "nothing while this specialization is active."],
                                            name
                                        ),
                                        fontSize = "medium",
                                        order = 0,
                                        width = "full",
                                    },
                                },
                            },
                        }
                        AddActivateOptions(options.args.core.args, sName, name, texture)
                    end
                end

                specNodes[sName] = options
            end

            i = i + 1
        end
    end

    local packControl = {
        listName = "default",
        actionID = "0001",

        makingNew = false,
        newListName = nil,

        showModifiers = false,

        newPackName = "",
        newPackSpec = "",
    }

    local windowLine = {
        window = true,
        open_window = true,
        close_window = true,
        sequence = true,
        strict_sequence = true,
        call_action_list = true,
        run_action_list = true,
        restart_sequence = true,
    }

    local nameMap = ns.Apl.NAMES -- an entry type's name key (Engine/Schema/Apl.lua)

    local defaultNames = {
        list_name = "default",
        var_name = "unnamed_var",
    }

    -- the toggles stored as 1 / 0 (the contract's `flag` column, Engine/Schema/Apl.lua)
    local toggleToNumber = {}
    for key, row in pairs(ns.Apl.KEYS) do
        if row.flag then
            toggleToNumber[key] = true
        end
    end

    -- the file ID an icon= value names (a bare number as given, a path resolved), nil if the client has none
    local function iconFileID(v)
        local id = tonumber(v) or ns.Facade.GetFileIDFromPath(tostring(v))
        if ns.Facade.issecretvalue(id) then
            return nil
        end
        return id
    end

    local GetListEntry

    -- the label and icon fields sit with the caption, hidden where it is (a pseudo-ability has no icon to mark)
    local function hideNoAbility(pack)
        local e = GetListEntry(pack)
        local ability = e.action and Registry.Abilities()[e.action]
        return not ability or (ability.id < 0 and ability.id > -10)
    end

    function GetListEntry(pack)
        local entry = rawget(Hekili.DB.profile.packs, pack)

        if rawget(entry.lists, packControl.listName) == nil then
            packControl.listName = "default"
        end

        if entry then
            entry = entry.lists[packControl.listName]
        else
            return
        end

        if rawget(entry, tonumber(packControl.actionID)) == nil then
            packControl.actionID = "0001"
        end

        local listPos = tonumber(packControl.actionID)
        if entry and listPos > 0 then
            entry = entry[listPos]
        else
            return
        end

        return entry
    end

    function Hekili:GetActionOption(info)
        local n = #info
        local pack, option = info[PackAt(info)], info[n]

        if rawget(self.DB.profile.packs[pack].lists, packControl.listName) == nil then
            packControl.listName = "default"
        end

        local actionID = tonumber(packControl.actionID)
        local data = self.DB.profile.packs[pack].lists[packControl.listName]

        if option == "position" then
            return actionID
        elseif option == "newListName" then
            return packControl.newListName
        end

        if not data then
            return
        end

        if not data[actionID] then
            actionID = 1
            packControl.actionID = "0001"
        end
        data = data[actionID]

        if option == "inputName" or option == "selectName" then
            option = nameMap[data.action]
            if not data[option] then
                data[option] = defaultNames[option]
            end
        end

        if option == "op" and not data.op then
            return "set"
        end

        if option == "potion" then
            if not data.potion then
                return "default"
            end
            if not Registry.PotionList()[data.potion] then
                return Registry.Potions()[data.potion] and Registry.Potions()[data.potion].key or data.potion
            end
        end

        if toggleToNumber[option] then
            return data[option] == 1
        end
        if option == "focus" then
            return data.focus or 0
        end
        return data[option]
    end

    -- Options to nil if val is false.
    local review_options = {
        enable_moving = 1,
        line_cd = 1,
        only_cwc = 1,
        strict = 1,
        strict_if = 1,
        use_off_gcd = 1,
        use_while_casting = 1,
    }

    function Hekili:SetActionOption(info, val)
        local n = #info
        local pack, option = info[PackAt(info)], info[n]

        local actionID = tonumber(packControl.actionID)
        local data = self.DB.profile.packs[pack].lists[packControl.listName]

        if option == "newListName" then
            packControl.newListName = val:trim()
            return
        end

        if not data then
            return
        end
        data = data[actionID]

        if option == "inputName" or option == "selectName" then
            option = nameMap[data.action]
        end

        if toggleToNumber[option] then
            if review_options[option] and not val then
                val = nil
            else
                val = val and 1 or 0
            end
        end
        if option == "caption" and val then
            val = val:trim():gsub("||", "|")
        end

        self:WriteEntry(pack, packControl.listName, actionID, { [option] = val }, { [option] = true })
    end

    --- The one writer of an entry's options, for the fields here and for Edit Entry: each option named in `keys` gets its
    --- value in `values`, in the stored form (none: the option goes); then the entry's script is loaded again. No other
    --- option of the entry is touched.
    function Hekili:WriteEntry(pack, listName, index, values, keys)
        local entry = self.DB.profile.packs[pack].lists[listName][index]

        for option in pairs(keys) do
            local val = values[option]
            if type(val) == "string" then
                val = val:trim()
                if val:len() == 0 then
                    val = nil
                end
            end
            if option == "focus" and val == 0 then
                val = nil
            end -- tier 0 is off
            entry[option] = val
        end

        -- a window or sequence line, or the `windows` list, changes what the priority declares: a full load checks the
        -- windows again (Scripts.lua CheckWindows)
        if keys.action or windowLine[entry.action] or listName == "windows" then
            self:LoadScripts()
        else
            self:LoadScript(pack, listName, index)
        end

        if keys.enabled then
            self:UpdateDisplayVisibility()
        end
    end

    function Hekili:GetPackOption(info)
        local n = #info
        local at = PackAt(info)
        local category, subcat, option = info[at], info[at + 1], info[n]

        if
            rawget(self.DB.profile.packs, category)
            and rawget(self.DB.profile.packs[category].lists, packControl.listName) == nil
        then
            packControl.listName = "default"
        end

        if option == "newPackSpec" and packControl[option] == "" then
            local id = GetCurrentSpec()
            if not specs[id] then -- not listed (an idle healing spec): the first listed spec, in tree order
                id = nil
                for k in pairs(specs) do
                    if not id or k < id then
                        id = k
                    end
                end
            end
            packControl[option] = id or ""
        end

        if packControl[option] ~= nil then
            return packControl[option]
        end

        if subcat == "lists" then
            return self:GetActionOption(info)
        end

        local data = rawget(self.DB.profile.packs, category)
        if not data then
            return
        end

        if option == "date" then
            return tostring(data.date)
        end

        return data[option]
    end

    function Hekili:SetPackOption(info, val)
        local n = #info
        local at = PackAt(info)
        local category, subcat, option = info[at], info[at + 1], info[n]

        if packControl[option] ~= nil then
            packControl[option] = val
            if option == "listName" then
                packControl.actionID = "0001"
            end
            return
        end

        if subcat == "lists" then
            return self:SetActionOption(info, val)
        end

        local data = rawget(self.DB.profile.packs, category)
        if not data then
            return
        end

        if subcat == "profile" and option == "profile" then
            val = val:gsub("%s+$", "") -- an indented first line is one Import skips
        elseif type(val) == "string" then
            val = val:trim()
        end

        if subcat == "profile" and option ~= "profile" then
            ns.PriorityTab.Take(category)
        end

        if option == "desc" then
            -- Auto-strip comments prefix
            val = val:gsub("^#+ ", "")
            val = val:gsub("\n#+ ", "\n")
        end

        data[option] = val

        if option == "spec" then -- the priority's node moves under its new spec
            self:EmbedPackOptions()
            SelectPack(category)
        end
    end

    function Hekili:EmbedPackOptions(db)
        db = db or self.Options
        if not db then
            return
        end

        local packs = db.args.packs
            or {
                type = "group",
                name = L["Priorities"],
                desc = L["Priorities (or action packs) are bundles of action lists used to make recommendations for each specialization."],
                get = "GetPackOption",
                set = "SetPackOption",
                order = 65,
                childGroups = "tree",
                args = {
                    packDesc = {
                        type = "description",
                        name = L["Priorities (or action packs) are bundles of action lists used to make recommendations for each specialization.  " .. "They can be customized and shared.  |cFFFF0000Imported SimulationCraft priorities often require some translation before " .. "they will work with this addon.  No support is offered for customized or imported priorities.|r"],
                        order = 1,
                        fontSize = "medium",
                    },

                    newPackHeader = {
                        type = "header",
                        name = L["Create a New Priority"],
                        order = 200,
                    },

                    newPackName = {
                        type = "input",
                        name = L["Priority Name"],
                        desc = L["Enter a new, unique name for this package.  Only alphanumeric characters, spaces, underscores, and apostrophes are allowed."],
                        order = 201,
                        width = "full",
                        validate = function(info, val)
                            val = val:trim()
                            if rawget(Hekili.DB.profile.packs, val) then
                                return L["Please specify a unique pack name."]
                            elseif val == "UseItems" then
                                return L["UseItems is a reserved name."]
                            elseif val == "(none)" then
                                return L["Don't get smart, missy."]
                            elseif val:find("[^a-zA-Z0-9 _']") then
                                return L["Only alphanumeric characters, spaces, underscores, and apostrophes are allowed in pack names."]
                            end
                            return true
                        end,
                    },

                    newPackSpec = {
                        type = "select",
                        name = L["Specialization"],
                        order = 202,
                        width = "full",
                        values = specs,
                    },

                    createNewPack = {
                        type = "execute",
                        name = L["Create New Pack"],
                        order = 203,
                        disabled = function()
                            return packControl.newPackName == "" or packControl.newPackSpec == ""
                        end,
                        func = function()
                            Hekili.DB.profile.packs[packControl.newPackName].spec = packControl.newPackSpec
                            ns.PackID(packControl.newPackName) -- its stable id, the key of its setting values
                            Hekili:EmbedPackOptions()
                            SelectPack(packControl.newPackName)
                            packControl.newPackName = ""
                            packControl.newPackSpec = ""
                        end,
                    },

                    shareHeader = {
                        type = "header",
                        name = L["Sharing"],
                        order = 100,
                    },

                    shareBtn = {
                        type = "execute",
                        name = L["Import / Export"],
                        desc = L["Priorities can be Imported or Exported using encoded strings."],
                        func = function()
                            ACD:SelectGroup("Hekili", "packs", "sharePacks")
                        end,
                        order = 101,
                    },

                    sharePacks = {
                        type = "group",
                        name = L["|cFF1EFF00Import / Export|r"],
                        desc = L["Priorities can be Imported or Exported using encoded strings."],
                        childGroups = "tab",
                        get = "GetPackShareOption",
                        set = "SetPackShareOption",
                        order = 1001,
                        args = {
                            import = {
                                type = "group",
                                name = L["Import"],
                                order = 1,
                                args = {
                                    stage0 = {
                                        type = "group",
                                        name = "",
                                        inline = true,
                                        order = 1,
                                        args = {
                                            guide = {
                                                type = "description",
                                                name = L["|cFFFF0000No support is offered for custom or imported priorities from elsewhere.|r\n\n" .. "|cFF00CCFFThe default priorities included within the addon are kept up to date, are compatible with your character, and do not require additional changes.|r\n\n" .. "Paste a Priority import string in the box below to begin."],
                                                order = 1,
                                                width = "full",
                                                fontSize = "medium",
                                            },

                                            separator = {
                                                type = "header",
                                                name = L["Import String"],
                                                order = 1.5,
                                            },

                                            importString = {
                                                type = "input",
                                                name = L["Import String"],
                                                get = function()
                                                    return shareDB.import
                                                end,
                                                set = function(info, val)
                                                    val = val:trim()
                                                    shareDB.import = val
                                                end,
                                                order = 3,
                                                multiline = 5,
                                                width = "full",
                                            },

                                            btnSeparator = {
                                                type = "header",
                                                name = L["Import"],
                                                order = 4,
                                            },

                                            importBtn = {
                                                type = "execute",
                                                name = L["Import Priority"],
                                                order = 5,
                                                func = function()
                                                    shareDB.imported, shareDB.error =
                                                        DeserializeActionPack(shareDB.import)

                                                    if shareDB.error then
                                                        shareDB.import = L["The Import String provided could not be decompressed.\n"]
                                                            .. shareDB.error
                                                        shareDB.error = nil
                                                        shareDB.imported = {}
                                                    else
                                                        shareDB.importStage = 1
                                                    end
                                                end,
                                                disabled = function()
                                                    return shareDB.import == ""
                                                end,
                                            },
                                        },
                                        hidden = function()
                                            return shareDB.importStage ~= 0
                                        end,
                                    },

                                    stage1 = {
                                        type = "group",
                                        inline = true,
                                        name = "",
                                        order = 1,
                                        args = {
                                            packName = {
                                                type = "input",
                                                order = 1,
                                                name = L["Pack Name"],
                                                get = function()
                                                    return shareDB.imported.name
                                                end,
                                                set = function(info, val)
                                                    shareDB.imported.name = val:trim()
                                                end,
                                                width = "full",
                                            },

                                            packDate = {
                                                type = "input",
                                                order = 2,
                                                name = L["Pack Date"],
                                                get = function()
                                                    return tostring(shareDB.imported.date)
                                                end,
                                                set = function() end,
                                                width = "full",
                                                disabled = true,
                                            },

                                            packSpec = {
                                                type = "input",
                                                order = 3,
                                                name = L["Pack Specialization"],
                                                get = function()
                                                    local v = shareDB.imported.payload.spec
                                                    local s = Registry.Specs()[v or 0]
                                                    if s then
                                                        return s.name
                                                    end
                                                    -- another class's share key ("PALADIN:retribution"): shown as is
                                                    return type(v) == "string" and v or L["No Specialization Set"]
                                                end,
                                                set = function() end,
                                                width = "full",
                                                disabled = true,
                                            },

                                            guide = {
                                                type = "description",
                                                name = function()
                                                    local listNames = {}

                                                    for k, v in pairs(shareDB.imported.payload.lists) do
                                                        insert(listNames, k)
                                                    end

                                                    table.sort(listNames)

                                                    local o

                                                    if #listNames == 0 then
                                                        o = L["The imported Priority has no lists included."]
                                                    elseif #listNames == 1 then
                                                        o = format(
                                                            L["The imported Priority has one action list:  %s."],
                                                            listNames[1]
                                                        )
                                                    elseif #listNames == 2 then
                                                        o = format(
                                                            L["The imported Priority has two action lists:  %s and %s."],
                                                            listNames[1],
                                                            listNames[2]
                                                        )
                                                    else
                                                        o =
                                                            L["The imported Priority has the following lists included:  "]
                                                        for i, name in ipairs(listNames) do
                                                            if i == 1 then
                                                                o = o .. name
                                                            elseif i == #listNames then
                                                                o = format(L["%s, and %s."], o, name)
                                                            else
                                                                o = o .. ", " .. name
                                                            end
                                                        end
                                                    end

                                                    return o
                                                end,
                                                order = 4,
                                                width = "full",
                                                fontSize = "medium",
                                            },

                                            separator = {
                                                type = "header",
                                                name = L["Apply Changes"],
                                                order = 10,
                                            },

                                            apply = {
                                                type = "execute",
                                                name = L["Apply Changes"],
                                                order = 11,
                                                confirm = function()
                                                    if rawget(self.DB.profile.packs, shareDB.imported.name) then
                                                        return format(
                                                            L['You already have a "%s" Priority.\nOverwrite it?'],
                                                            shareDB.imported.name
                                                        )
                                                    end
                                                    return format(
                                                        L['Create a new Priority named "%s" from the imported data?'],
                                                        shareDB.imported.name
                                                    )
                                                end,
                                                func = function()
                                                    ns.ImportPack(shareDB.imported.name, shareDB.imported.payload) -- its id
                                                    shareDB.imported.payload.date = shareDB.imported.date
                                                    shareDB.imported.payload.version = shareDB.imported.date

                                                    shareDB.import = ""
                                                    shareDB.imported = {}
                                                    shareDB.importStage = 2

                                                    self:LoadScripts()
                                                    self:ReviewPacks() -- the new lists and entries active now, not when the options close
                                                    self:EmbedPackOptions()
                                                end,
                                            },

                                            reset = {
                                                type = "execute",
                                                name = L["Reset"],
                                                order = 12,
                                                func = function()
                                                    shareDB.import = ""
                                                    shareDB.imported = {}
                                                    shareDB.importStage = 0
                                                end,
                                            },
                                        },
                                        hidden = function()
                                            return shareDB.importStage ~= 1
                                        end,
                                    },

                                    stage2 = {
                                        type = "group",
                                        inline = true,
                                        name = "",
                                        order = 3,
                                        args = {
                                            note = {
                                                type = "description",
                                                name = L["Imported settings were successfully applied!\n\nClick Reset to start over, if needed."],
                                                order = 1,
                                                fontSize = "medium",
                                                width = "full",
                                            },

                                            reset = {
                                                type = "execute",
                                                name = L["Reset"],
                                                order = 2,
                                                func = function()
                                                    shareDB.import = ""
                                                    shareDB.imported = {}
                                                    shareDB.importStage = 0
                                                end,
                                            },
                                        },
                                        hidden = function()
                                            return shareDB.importStage ~= 2
                                        end,
                                    },
                                },
                                plugins = {},
                            },

                            export = {
                                type = "group",
                                name = L["Export"],
                                order = 2,
                                args = {
                                    guide = {
                                        type = "description",
                                        name = L["Select a Priority pack to export."],
                                        order = 1,
                                        fontSize = "medium",
                                        width = "full",
                                    },

                                    actionPack = {
                                        type = "select",
                                        name = L["Priorities"],
                                        order = 2,
                                        values = function()
                                            local v = {}

                                            for k, pack in pairs(Hekili.DB.profile.packs) do
                                                if pack.spec and Registry.Specs()[pack.spec] then
                                                    v[k] = Registry.PackLabel(k)
                                                end
                                            end

                                            return v
                                        end,
                                        width = "full",
                                    },

                                    exportString = {
                                        type = "input",
                                        name = L["Priority Export String"],
                                        desc = L["Press CTRL+A to select, then CTRL+C to copy."],
                                        order = 3,
                                        get = function()
                                            if rawget(Hekili.DB.profile.packs, shareDB.actionPack) then
                                                shareDB.export = SerializeActionPack(shareDB.actionPack)
                                            else
                                                shareDB.export = ""
                                            end
                                            return shareDB.export
                                        end,
                                        set = function() end,
                                        width = "full",
                                        hidden = function()
                                            return shareDB.export == ""
                                        end,
                                    },
                                },
                            },
                        },
                    },
                },
                plugins = {
                    packages = {},
                    specializations = specNodes, -- before the priorities without a spec node (order) and Import / Export
                },
            }

        wipe(packs.plugins.packages)
        for _, nodes in pairs(packNodes) do
            wipe(nodes)
        end

        local count = 0

        -- by spec (its slot in the class), then by name (per-spec plan)
        local ordered = {}
        for pack, data in pairs(self.DB.profile.packs) do
            if data.spec and Registry.Specs()[data.spec] and not data.hidden then
                ordered[#ordered + 1] = pack
            end
        end
        table.sort(ordered, function(a, b)
            local sa = Registry.Specs()[self.DB.profile.packs[a].spec].slot or 0
            local sb = Registry.Specs()[self.DB.profile.packs[b].spec].slot or 0
            if sa ~= sb then
                return sa < sb
            end
            return a < b
        end)

        for _, pack in ipairs(ordered) do
            local data = self.DB.profile.packs[pack]
            if data.spec and Registry.Specs()[data.spec] and not data.hidden then
                -- under its spec's node (EmbedSpecOptions runs first), else under Priorities
                local under = specNameByID[data.spec] and packNodes[data.spec]

                local opts = {
                    type = "group",
                    get = "GetPackOption", -- not the spec node's handlers
                    set = "SetPackOption",
                    hidden = under and SpecPackHidden or nil,
                    name = function()
                        local p = rawget(Hekili.DB.profile.packs, pack)
                        local sp = Hekili.DB.profile.specs[p.spec]
                        -- the current spec's active priority wears a ready check
                        local on = sp and sp.package == pack and Status.specID == p.spec and ACTIVE_MARK or ""
                        if p.builtIn then
                            return on .. "|cFF00B4FF" .. Registry.PackLabel(pack) .. "|r"
                        end
                        return on .. pack
                    end,
                    icon = function()
                        return Registry.Specs()[data.spec].texture
                    end,
                    iconCoords = { 0.15, 0.85, 0.15, 0.85 },
                    childGroups = "tab",
                    order = 100 + count,
                    args = {
                        pack = {
                            type = "group",
                            name = data.builtIn and (BlizzBlue .. L["Summary"] .. "|r") or L["Summary"],
                            order = 1,
                            args = {
                                isBuiltIn = {
                                    type = "description",
                                    name = function()
                                        return BlizzBlue
                                            .. L["This is a default priority package.  It will be automatically updated when the addon is updated.  If you want to customize this priority, " .. "make a copy by clicking |TInterface\\Addons\\Hekili\\Textures\\WhiteCopy:0|t.|r"]
                                    end,
                                    fontSize = "medium",
                                    width = 3,
                                    order = 0.1,
                                    hidden = not data.builtIn,
                                },

                                lb01 = {
                                    type = "description",
                                    name = "",
                                    order = 0.11,
                                    hidden = not data.builtIn,
                                },

                                toggleActive = {
                                    type = "toggle",
                                    name = function()
                                        local p = rawget(Hekili.DB.profile.packs, pack)
                                        if p and p.builtIn then
                                            return BlizzBlue .. L["Active"] .. "|r"
                                        end
                                        return L["Active"]
                                    end,
                                    desc = L["If checked, the addon's recommendations for this specialization are based on this priority package."],
                                    order = 0.2,
                                    width = 3,
                                    get = function()
                                        local p = rawget(Hekili.DB.profile.packs, pack)
                                        return Hekili.DB.profile.specs[p.spec].package == pack
                                    end,
                                    set = function()
                                        local p = rawget(Hekili.DB.profile.packs, pack)
                                        local sp = Hekili.DB.profile.specs[p.spec]
                                        -- a pick (and "(none)") is the player's, a pick activating its spec
                                        -- (Hekili:ActivatePack); back to the default hands the pack to the selectors
                                        -- again (Engine/Schema/Selectors.lua)
                                        if sp.package == pack then
                                            if p.builtIn then
                                                Hekili:SwitchPriority(sp, "(none)", true)
                                            else
                                                local def = ns.DefaultPackage(p.spec)
                                                if def and rawget(Hekili.DB.profile.packs, def) then
                                                    Hekili:SwitchPriority(sp, def)
                                                end
                                            end
                                        else
                                            Hekili:ActivatePack(p.spec, pack)
                                        end
                                    end,
                                },

                                lb04 = {
                                    type = "description",
                                    name = "",
                                    order = 0.21,
                                    width = "full",
                                },

                                packName = {
                                    type = "input",
                                    name = L["Priority Name"],
                                    order = 0.25,
                                    width = 2.7,
                                    validate = function(info, val)
                                        val = val:trim()
                                        if rawget(Hekili.DB.profile.packs, val) then
                                            return L["Please specify a unique pack name."]
                                        elseif val == "UseItems" then
                                            return L["UseItems is a reserved name."]
                                        elseif val == "(none)" then
                                            return L["Don't get smart, missy."]
                                        elseif val:find("[^a-zA-Z0-9 _'()]") then
                                            return L["Only alphanumeric characters, spaces, parentheses, underscores, and apostrophes are allowed in pack names."]
                                        end
                                        return true
                                    end,
                                    get = function()
                                        return pack
                                    end,
                                    set = function(info, val)
                                        local profile = Hekili.DB.profile

                                        val = val:trim()
                                        ns.RenamePack(pack, val) -- its id, so its setting values, go with it
                                        Hekili:SettingsChanged()

                                        Hekili:EmbedPackOptions()
                                        Hekili:LoadScripts()
                                        Hekili:ReviewPacks() -- the new lists and entries active now, not when the options close
                                        SelectPack(val)
                                    end,
                                    disabled = data.builtIn,
                                },

                                copyPack = {
                                    type = "execute",
                                    name = "",
                                    desc = L["Copy Priority"],
                                    order = 0.26,
                                    width = 0.15,
                                    image = "Interface\\Addons\\Hekili\\Textures\\WhiteCopy",
                                    imageHeight = 20,
                                    imageWidth = 20,
                                    confirm = function()
                                        return L["Create a copy of this priority pack?"]
                                    end,
                                    func = function()
                                        local p = rawget(Hekili.DB.profile.packs, pack)

                                        local newPack = tableCopy(p)
                                        newPack.builtIn = false
                                        newPack.basedOn = pack

                                        local newPackName, num = pack:match("^(.+) %((%d+)%)$")

                                        if not num then
                                            newPackName = pack
                                            num = 1
                                        end

                                        num = num + 1
                                        while rawget(Hekili.DB.profile.packs, newPackName .. " (" .. num .. ")") do
                                            num = num + 1
                                        end
                                        newPackName = newPackName .. " (" .. num .. ")"

                                        ns.CopyPack(pack, newPackName, newPack) -- a new id, a copy of its setting values
                                        Hekili:EmbedPackOptions()
                                        Hekili:LoadScripts()
                                        Hekili:ReviewPacks() -- the new lists and entries active now, not when the options close
                                        SelectPack(newPackName)
                                        return newPackName
                                    end,
                                },

                                reloadPack = {
                                    type = "execute",
                                    name = "",
                                    desc = L["Reload Priority"],
                                    order = 0.27,
                                    width = 0.15,
                                    image = GetAtlasFile("UI-RefreshButton"),
                                    imageCoords = GetAtlasCoords("UI-RefreshButton"),
                                    imageWidth = 25,
                                    imageHeight = 24,
                                    confirm = function()
                                        return L["Reload this priority pack from defaults?"]
                                    end,
                                    hidden = not data.builtIn,
                                    func = function()
                                        Hekili.DB.profile.packs[pack] = nil
                                        Hekili:RestoreDefault(pack)
                                        Hekili:EmbedPackOptions()
                                        Hekili:LoadScripts()
                                        Hekili:ReviewPacks() -- the new lists and entries active now, not when the options close
                                        SelectPack(pack)
                                    end,
                                },

                                deletePack = {
                                    type = "execute",
                                    name = "",
                                    desc = L["Delete Priority"],
                                    order = 0.27,
                                    width = 0.15,
                                    image = GetAtlasFile("common-icon-redx"),
                                    imageCoords = GetAtlasCoords("common-icon-redx"),
                                    imageHeight = 24,
                                    imageWidth = 24,
                                    confirm = function()
                                        return L["Delete this priority package?"]
                                    end,
                                    func = function()
                                        local specId = data.spec
                                        local spec = specId and Hekili.DB.profile.specs[specId]

                                        ns.DeletePack(pack) -- its setting values go with it

                                        if spec and spec.package == pack then
                                            -- after the delete: deleting the default must not point back at it
                                            local def = ns.DefaultPackage(specId)
                                            spec.package = def and rawget(Hekili.DB.profile.packs, def) and def
                                                or "(none)"
                                            spec.packManual, spec.packAuto = nil, nil
                                        end
                                        Hekili:SettingsChanged()
                                        Hekili.Options.args.packs.plugins.packages[pack] = nil
                                        for _, nodes in pairs(packNodes) do
                                            nodes[pack] = nil
                                        end

                                        ACD:SelectGroup("Hekili", "packs")
                                    end,
                                    hidden = function()
                                        return data.builtIn and Hekili.Version:sub(1, 3) ~= "Dev"
                                    end,
                                },

                                lb02 = {
                                    type = "description",
                                    name = "",
                                    order = 0.3,
                                    width = "full",
                                },

                                spec = {
                                    type = "select",
                                    name = L["Specialization"],
                                    order = 1,
                                    width = 3,
                                    values = specs,
                                    disabled = data.builtIn and Hekili.Version:sub(1, 3) ~= "Dev",
                                },

                                lb03 = {
                                    type = "description",
                                    name = "",
                                    order = 1.01,
                                    width = "full",
                                    hidden = data.builtIn,
                                },

                                desc = {
                                    type = "input",
                                    name = L["Description"],
                                    multiline = 15,
                                    order = 2,
                                    width = "full",
                                },
                            },
                        },

                        profile = {
                            type = "group",
                            name = L["Source"],
                            desc = L["If this Priority was generated with a SimulationCraft profile, the profile can be stored " .. "or retrieved here.  The profile can also be re-imported or overwritten with a newer profile."],
                            order = 2,
                            args = {
                                signature = {
                                    type = "group",
                                    inline = true,
                                    name = "",
                                    order = 3,
                                    args = {
                                        source = {
                                            type = "input",
                                            name = L["Source"],
                                            desc = L["If the Priority is based on a SimulationCraft profile or a popular guide, it is a " .. "good idea to provide a link to the source (especially before sharing)."],
                                            order = 1,
                                            width = 3,
                                        },

                                        break1 = {
                                            type = "description",
                                            name = "",
                                            width = "full",
                                            order = 1.1,
                                        },

                                        author = {
                                            type = "input",
                                            name = L["Author"],
                                            desc = L["The author field is automatically filled out when creating a new Priority.  " .. "You can update it here."],
                                            order = 2,
                                            width = 2,
                                        },

                                        date = {
                                            type = "input",
                                            name = L["Last Updated"],
                                            desc = L["This date is automatically updated when any changes are made to the action lists for this Priority."],
                                            width = 1,
                                            order = 3,
                                            set = function() end,
                                            get = function()
                                                local d = data.date or 0

                                                if type(d) == "string" then
                                                    return d
                                                end
                                                return format("%.4f", d)
                                            end,
                                        },
                                    },
                                },

                                profile = {
                                    type = "input",
                                    name = L["Priority (SimulationCraft Action Priority List)"],
                                    desc = L["If this pack's action lists were imported from a SimulationCraft profile, the profile is included here."],
                                    order = 4,
                                    multiline = 10,
                                    confirm = true,
                                    confirmText = L["Changes will not be applied until Import is clicked."],
                                    width = "full",
                                },

                                profilewarning = {
                                    type = "description",
                                    name = L["|cFFFF0000You do not need to import a SimulationCraft profile to use this addon. No support is offered for custom or imported priorities from elsewhere.|r\n\n" .. "|cFF00CCFFThe default priorities included within the addon are kept up to date, are compatible with your character, and do not require additional changes.|r\n\n"],
                                    order = 2.1,
                                    fontSize = "medium",
                                    width = "full",
                                },

                                reimport = {
                                    type = "execute",
                                    name = function()
                                        local p = rawget(Hekili.DB.profile.packs, pack)
                                        if p.spec ~= Status.specID then
                                            return "|A:UI-LFG-DeclineMark:16:16|a " .. L["Import"]
                                        end
                                        return format(
                                            L["%sImport"],
                                            p.spec ~= Status.specID and "|A:UI-LFG-DeclineMark:16:16|a" or ""
                                        )
                                    end,
                                    desc = L["Clear existing action list(s) and load the priority above."],
                                    order = 5.1,
                                    width = 0.7,
                                    func = function()
                                        local p = rawget(Hekili.DB.profile.packs, pack)
                                        ns.PriorityTab.Import(p) -- an entry whose line is the same stays as it is

                                        if not p.lists[packControl.listName] then
                                            packControl.listName = "default"
                                        end

                                        local id = tonumber(packControl.actionID)
                                        if not p.lists[packControl.listName][id] then
                                            packControl.actionID = "zzzzzzzzzz"
                                        end

                                        self:LoadScripts()
                                        self:ReviewPacks() -- the new lists and entries active now, not when the options close
                                    end,
                                    disabled = function()
                                        local p = rawget(Hekili.DB.profile.packs, pack)
                                        return p.spec ~= Status.specID
                                    end,
                                },
                                importWarningSpace = {
                                    type = "description",
                                    name = " ",
                                    width = 0.1,
                                    order = 5.11,
                                },
                                importWarning = {
                                    type = "description",
                                    name = function()
                                        local p = rawget(Hekili.DB.profile.packs, pack)
                                        return format(
                                            L["You must be in the |T%d:0|t |cFFFFD100%s|r specialization to import this priority."],
                                            Registry.Specs()[p.spec].texture,
                                            Registry.Specs()[p.spec].name
                                        )
                                    end,
                                    image = GetAtlasFile("Ping_Chat_Warning"),
                                    imageCoords = GetAtlasCoords("Ping_Chat_Warning"),
                                    fontSize = "medium",
                                    width = 2.2,
                                    order = 5.12,
                                    hidden = function()
                                        local p = rawget(Hekili.DB.profile.packs, pack)
                                        return p.spec == Status.specID
                                    end,
                                },
                                -- (bands integration design 3.4) over the band library's point cap
                                bandWarning = {
                                    type = "description",
                                    name = function()
                                        return scripts:BandWarning(pack, PowerName) or ""
                                    end,
                                    image = GetAtlasFile("Ping_Chat_Warning"),
                                    imageCoords = GetAtlasCoords("Ping_Chat_Warning"),
                                    fontSize = "medium",
                                    width = "full",
                                    order = 5.13,
                                    hidden = function()
                                        return scripts:BandWarning(pack) == nil
                                    end,
                                },
                                profileConsiderations = {
                                    type = "description",
                                    name = L["\n|cFF00CCFFBefore trying to import a profile, please consider the following:|r\n\n" .. " |cFFFFD100•|r SimulationCraft action lists tend not to change significantly for individual characters.  The profiles are written to include conditions that work for all gear, talent, and other factors combined.\n\n" .. " |cFFFFD100•|r Most SimulationCraft action lists require some additional customization to work with the addon.  For example, |cFFFFD100target_if|r works, but very little can be detected on enemies you are not targeting; with |cFFFFD100min:|r or |cFFFFD100max:|r it has no effect, because Hekili cannot compare enemies.\n\n" .. " |cFFFFD100•|r Some SimulationCraft action profiles are revised for the addon to be more efficient and use less processing time.\n\n" .. " |cFFFFD100•|r This feature has been left in for tinkerers and advanced users.\n\n"],
                                    order = 5,
                                    fontSize = "medium",
                                    width = "full",
                                },
                                warnings = {
                                    type = "input",
                                    name = L["Import Log"],
                                    order = 5.3,
                                    width = "full",
                                    multiline = 20,
                                    hidden = function()
                                        local p = rawget(Hekili.DB.profile.packs, pack)
                                        return not p.warnings or p.warnings == ""
                                    end,
                                },
                            },
                        },

                        lists = {
                            type = "group",
                            childGroups = "select",
                            name = L["Action Lists"],
                            desc = L["Action Lists are used to determine which abilities should be used at what time."],
                            order = 3,
                            args = {
                                listName = {
                                    type = "select",
                                    name = L["Action List"],
                                    desc = L["Select the action list to view or modify."],
                                    order = 1,
                                    width = 2.7,
                                    values = function()
                                        local v = {
                                            -- ["zzzzzzzzzz"] = "|cFF00FF00Add New Action List|r"
                                        }

                                        local p = rawget(Hekili.DB.profile.packs, pack)

                                        for k in pairs(p.lists) do
                                            local err = false

                                            if Hekili.Scripts and Hekili.Scripts.DB then
                                                local scriptHead = pack .. ":" .. k .. ":" -- plain text: a built-in name has brackets
                                                for k, v in pairs(Hekili.Scripts.DB) do
                                                    if k:sub(1, #scriptHead) == scriptHead and (v.Error or v.Fault) then
                                                        err = true
                                                        break
                                                    end
                                                end
                                            end

                                            if err then
                                                v[k] = "|cFFFF0000" .. k .. "|r"
                                            elseif k == "precombat" or k == "default" then
                                                v[k] = "|cFF00B4FF" .. k .. "|r"
                                            else
                                                v[k] = k
                                            end
                                        end

                                        return v
                                    end,
                                },

                                newListBtn = {
                                    type = "execute",
                                    name = "",
                                    desc = L["Create a New Action List"],
                                    order = 1.1,
                                    width = 0.15,
                                    image = "Interface\\AddOns\\Hekili\\Textures\\GreenPlus",
                                    imageHeight = 20,
                                    imageWidth = 20,
                                    func = function()
                                        packControl.makingNew = true
                                    end,
                                },

                                delListBtn = {
                                    type = "execute",
                                    name = "",
                                    desc = L["Delete this Action List"],
                                    order = 1.2,
                                    width = 0.15,
                                    image = RedX,
                                    imageHeight = 20,
                                    imageWidth = 20,
                                    confirm = function()
                                        return L["Delete this action list?"]
                                    end,
                                    disabled = function()
                                        return packControl.listName == "default" or packControl.listName == "precombat"
                                    end,
                                    func = function()
                                        local p = rawget(Hekili.DB.profile.packs, pack)
                                        p.lists[packControl.listName] = nil
                                        Hekili:LoadScripts()
                                        Hekili:ReviewPacks() -- the new lists and entries active now, not when the options close
                                        packControl.listName = "default"
                                    end,
                                },

                                lineBreak = {
                                    type = "description",
                                    name = "",
                                    width = "full",
                                    order = 1.9,
                                },

                                actionID = {
                                    type = "select",
                                    name = L["Entry"],
                                    desc = L["Select the entry to modify in this action list.\n\n" .. "Entries in red are disabled, have no action set, have a conditional error, or use actions that are disabled/toggled off."],
                                    order = 2,
                                    width = 2.25,
                                    values = function()
                                        local v = {}

                                        local data = rawget(Hekili.DB.profile.packs, pack)
                                        local list = rawget(data.lists, packControl.listName)

                                        if list then
                                            local last = 0

                                            for i, entry in ipairs(list) do
                                                local key = format("%04d", i)
                                                local action = entry.action
                                                local desc

                                                local warning, color = false

                                                if not action then
                                                    action = L["Unassigned"]
                                                    warning = true
                                                else
                                                    if not Registry.Abilities()[action] then
                                                        warning = true
                                                    else
                                                        if
                                                            action == "trinket1"
                                                            or action == "trinket2"
                                                            or action == "main_hand"
                                                        then
                                                            local passthru = "actual_" .. action
                                                            if Registry.IsDisabled(passthru, true) then
                                                                warning = true
                                                            end
                                                            action = AbilityLabel(passthru)
                                                                or Registry.Abilities()[passthru] and Registry.Abilities()[passthru].name
                                                                or action
                                                        else
                                                            if Registry.IsDisabled(action, true) then
                                                                warning = true
                                                            end
                                                            action = AbilityLabel(action)
                                                                    and AbilityLabel(action):match("|t (.+)$")
                                                                or Registry.Abilities()[action] and Registry.Abilities()[action].name
                                                                or action
                                                        end
                                                    end
                                                end

                                                local scriptID = pack .. ":" .. packControl.listName .. ":" .. i
                                                local script = Hekili.Scripts.DB[scriptID]

                                                if script and (script.Error or script.Fault) then
                                                    warning = true
                                                end -- Fault: it raised in play

                                                local cLen = entry.criteria and entry.criteria:len()

                                                if entry.caption and entry.caption:len() > 0 then
                                                    desc = entry.caption
                                                elseif entry.action == "variable" then
                                                    if entry.op == "reset" then
                                                        desc = format(
                                                            L["reset |cff00ccff%s|r"],
                                                            entry.var_name or L["unassigned"]
                                                        )
                                                    elseif entry.op == "default" then
                                                        desc = format(
                                                            L["|cff00ccff%s|r default = |cffffd100%s|r"],
                                                            entry.var_name or L["unassigned"],
                                                            entry.value or "0"
                                                        )
                                                    elseif entry.op == "set" or entry.op == "setif" then
                                                        desc = format(
                                                            L["set |cff00ccff%s|r = |cffffd100%s|r"],
                                                            entry.var_name or L["unassigned"],
                                                            entry.value or L["nothing"]
                                                        )
                                                    else
                                                        desc = format(
                                                            "%s |cff00ccff%s|r (|cffffd100%s|r)",
                                                            entry.op or "set",
                                                            entry.var_name or L["unassigned"],
                                                            entry.value or L["nothing"]
                                                        )
                                                    end

                                                    if cLen and cLen > 0 then
                                                        desc = format(L["%s, if |cffffd100%s|r"], desc, entry.criteria)
                                                    end
                                                elseif
                                                    entry.action == "call_action_list"
                                                    or entry.action == "run_action_list"
                                                then
                                                    if
                                                        not entry.list_name or not rawget(data.lists, entry.list_name)
                                                    then
                                                        desc = L["|cff00ccff(not set)|r"]
                                                        warning = true
                                                    else
                                                        desc = "|cff00ccff" .. entry.list_name .. "|r"
                                                    end

                                                    if cLen and cLen > 0 then
                                                        desc = format(L["%s, if |cffffd100%s|r"], desc, entry.criteria)
                                                    end
                                                elseif entry.action == "cancel_buff" then
                                                    if not entry.buff_name then
                                                        desc = L["|cff00ccff(not set)|r"]
                                                        warning = true
                                                    else
                                                        local a = Registry.Auras()[entry.buff_name]

                                                        if a then
                                                            desc = "|cff00ccff" .. a.name .. "|r"
                                                        else
                                                            desc = L["|cff00ccff(not found)|r"]
                                                            warning = true
                                                        end
                                                    end

                                                    if cLen and cLen > 0 then
                                                        desc = format(L["%s, if |cffffd100%s|r"], desc, entry.criteria)
                                                    end
                                                elseif entry.action == "cancel_action" then
                                                    if not entry.action_name then
                                                        desc = L["|cff00ccff(not set)|r"]
                                                        warning = true
                                                    else
                                                        local a = Registry.Abilities()[entry.action_name]

                                                        if a then
                                                            desc = "|cff00ccff" .. a.name .. "|r"
                                                        else
                                                            desc = L["|cff00ccff(not found)|r"]
                                                            warning = true
                                                        end
                                                    end

                                                    if cLen and cLen > 0 then
                                                        desc = format(L["%s, if |cffffd100%s|r"], desc, entry.criteria)
                                                    end
                                                elseif cLen and cLen > 0 then
                                                    desc = "|cffffd100" .. entry.criteria .. "|r"
                                                end

                                                if not ns.EntryTab.On(entry) then
                                                    warning = true
                                                    color = "|cFF808080"
                                                end

                                                if desc then
                                                    desc = desc:gsub("[\r\n]", "")
                                                end

                                                if not color then
                                                    color = warning and "|cFFFF0000" or "|cFFFFD100"
                                                end

                                                if desc then
                                                    v[key] = color
                                                        .. i
                                                        .. ".|r "
                                                        .. action
                                                        .. " - "
                                                        .. "|cFFFFD100"
                                                        .. desc
                                                        .. "|r"
                                                else
                                                    v[key] = color .. i .. ".|r " .. action
                                                end

                                                last = i + 1
                                            end
                                        end

                                        return v
                                    end,
                                    hidden = function()
                                        return packControl.makingNew == true
                                    end,
                                },

                                moveUpBtn = {
                                    type = "execute",
                                    name = "",
                                    image = "Interface\\AddOns\\Hekili\\Textures\\WhiteUp",
                                    imageHeight = 20,
                                    imageWidth = 20,
                                    width = 0.15,
                                    order = 2.1,
                                    func = function(info)
                                        local p = rawget(Hekili.DB.profile.packs, pack)
                                        local data = p.lists[packControl.listName]
                                        local actionID = tonumber(packControl.actionID)

                                        local a = remove(data, actionID)
                                        insert(data, actionID - 1, a)
                                        packControl.actionID = format("%04d", actionID - 1)

                                        local listName = format("%s:%s:", pack, packControl.listName)
                                        scripts:SwapScripts(listName .. actionID, listName .. (actionID - 1))
                                    end,
                                    disabled = function()
                                        return tonumber(packControl.actionID) == 1
                                    end,
                                    hidden = function()
                                        return packControl.makingNew
                                    end,
                                },

                                moveDownBtn = {
                                    type = "execute",
                                    name = "",
                                    image = "Interface\\AddOns\\Hekili\\Textures\\WhiteDown",
                                    imageHeight = 20,
                                    imageWidth = 20,
                                    width = 0.15,
                                    order = 2.2,
                                    func = function()
                                        local p = rawget(Hekili.DB.profile.packs, pack)
                                        local data = p.lists[packControl.listName]
                                        local actionID = tonumber(packControl.actionID)

                                        local a = remove(data, actionID)
                                        insert(data, actionID + 1, a)
                                        packControl.actionID = format("%04d", actionID + 1)

                                        local listName = format("%s:%s:", pack, packControl.listName)
                                        scripts:SwapScripts(listName .. actionID, listName .. (actionID + 1))
                                    end,
                                    disabled = function()
                                        local p = rawget(Hekili.DB.profile.packs, pack)
                                        return not p.lists[packControl.listName]
                                            or tonumber(packControl.actionID) == #p.lists[packControl.listName]
                                    end,
                                    hidden = function()
                                        return packControl.makingNew
                                    end,
                                },

                                newActionBtn = {
                                    type = "execute",
                                    name = "",
                                    image = "Interface\\AddOns\\Hekili\\Textures\\GreenPlus",
                                    imageHeight = 20,
                                    imageWidth = 20,
                                    width = 0.15,
                                    order = 2.3,
                                    func = function()
                                        local data = rawget(self.DB.profile.packs, pack)
                                        if data then
                                            insert(data.lists[packControl.listName], { {} })
                                            packControl.actionID = format("%04d", #data.lists[packControl.listName])
                                        else
                                            packControl.actionID = "0001"
                                        end
                                    end,
                                    hidden = function()
                                        return packControl.makingNew
                                    end,
                                },

                                delActionBtn = {
                                    type = "execute",
                                    name = "",
                                    image = RedX,
                                    imageHeight = 20,
                                    imageWidth = 20,
                                    width = 0.15,
                                    order = 2.4,
                                    confirm = function()
                                        return L["Delete this entry?"]
                                    end,
                                    func = function()
                                        local id = tonumber(packControl.actionID)
                                        local p = rawget(Hekili.DB.profile.packs, pack)

                                        remove(p.lists[packControl.listName], id)

                                        if not p.lists[packControl.listName][id] then
                                            id = id - 1
                                            packControl.actionID = format("%04d", id)
                                        end
                                        if not p.lists[packControl.listName][id] then
                                            packControl.actionID = "zzzzzzzzzz"
                                        end

                                        self:LoadScripts()
                                        self:ReviewPacks() -- the new lists and entries active now, not when the options close
                                    end,
                                    disabled = function()
                                        local p = rawget(Hekili.DB.profile.packs, pack)
                                        return not p.lists[packControl.listName] or #p.lists[packControl.listName] < 2
                                    end,
                                    hidden = function()
                                        return packControl.makingNew
                                    end,
                                },

                                enabled = {
                                    type = "toggle",
                                    name = L["Enabled"],
                                    desc = L["If disabled, this entry will not be shown even if its criteria are met."],
                                    order = 3.0,
                                    width = "full",
                                },

                                action = {
                                    type = "select",
                                    name = L["Action"],
                                    desc = L["Select the action that will be recommended when this entry's criteria are met."],
                                    values = function()
                                        local list = {}
                                        local bypass = {
                                            trinket1 = actual_trinket1,
                                            trinket2 = actual_trinket2,
                                            main_hand = actual_main_hand,
                                        }

                                        for k, v in pairs(AbilityList()) do
                                            list[k] = bypass[k] or v
                                        end

                                        return list
                                    end,
                                    sorting = function(a, b)
                                        local list = {}

                                        for k in pairs(AbilityList()) do
                                            insert(list, k)
                                        end

                                        sort(list, function(a, b)
                                            local bypass = {
                                                trinket1 = actual_trinket1,
                                                trinket2 = actual_trinket2,
                                                main_hand = actual_main_hand,
                                            }
                                            local aName = bypass[a] or Registry.Abilities()[a].name
                                            local bName = bypass[b] or Registry.Abilities()[b].name
                                            if aName ~= nil and type(aName.name) == "string" then
                                                aName = aName.name
                                            end
                                            if bName ~= nil and type(bName.name) == "string" then
                                                bName = bName.name
                                            end
                                            return aName < bName
                                        end)

                                        return list
                                    end,
                                    order = 3.1,
                                    width = 1.5,
                                },

                                list_name = {
                                    type = "select",
                                    name = L["Action List"],
                                    values = function()
                                        local e = GetListEntry(pack)
                                        local v = {}

                                        local p = rawget(Hekili.DB.profile.packs, pack)

                                        for k in pairs(p.lists) do
                                            if k ~= packControl.listName then
                                                if k == "precombat" or k == "default" then
                                                    v[k] = "|cFF00B4FF" .. k .. "|r"
                                                else
                                                    v[k] = k
                                                end
                                            end
                                        end

                                        return v
                                    end,
                                    order = 3.2,
                                    width = 1.5,
                                    hidden = function()
                                        local e = GetListEntry(pack)
                                        return not (e.action == "call_action_list" or e.action == "run_action_list")
                                    end,
                                },

                                buff_name = {
                                    type = "select",
                                    name = L["Buff Name"],
                                    order = 3.2,
                                    width = 1.5,
                                    desc = L["Specify the buff to remove."],
                                    values = Registry.AuraList(),
                                    hidden = function()
                                        local e = GetListEntry(pack)
                                        return e.action ~= "cancel_buff"
                                    end,
                                },

                                window_name = {
                                    type = "select",
                                    name = L["Window Name"],
                                    order = 3.2,
                                    width = 1.5,
                                    desc = L["Specify the rotation window to open or close."],
                                    values = function()
                                        local v = {}
                                        for k, w in pairs(Registry.Windows()) do
                                            if not w.unlisted then
                                                v[k] = k
                                            end -- unlisted: the class's own bookkeeping
                                        end
                                        return v
                                    end,
                                    hidden = function()
                                        local e = GetListEntry(pack)
                                        return e.action ~= "open_window" and e.action ~= "close_window"
                                    end,
                                },

                                action_name = {
                                    type = "select",
                                    name = L["Action Name"],
                                    order = 3.2,
                                    width = 1.5,
                                    desc = L["Specify the action to cancel; the result is that the addon will allow the channel to be removed immediately."],
                                    values = AbilityList(),
                                    hidden = function()
                                        local e = GetListEntry(pack)
                                        return e.action ~= "cancel_action"
                                    end,
                                },

                                potion = {
                                    type = "select",
                                    name = L["Potion"],
                                    order = 3.2,
                                    values = Registry.PotionList(),
                                    hidden = function()
                                        local e = GetListEntry(pack)
                                        return e.action ~= "potion"
                                    end,
                                    width = 1.5,
                                },

                                sec = {
                                    type = "input",
                                    name = L["Seconds"],
                                    order = 3.2,
                                    width = 1.5,
                                    hidden = function()
                                        local e = GetListEntry(pack)
                                        return e.action ~= "wait"
                                    end,
                                },

                                max_energy = {
                                    type = "toggle",
                                    name = L["Max Energy"],
                                    order = 3.2,
                                    width = 1.5,
                                    desc = L["When checked, this entry waits until the player has enough energy for the ability's full bonus from extra energy."],
                                    hidden = function()
                                        -- shown where the entry's ability declares the extra it converts (pack data)
                                        local a = Registry.Abilities()[GetListEntry(pack).action]
                                        return not (
                                            a and (rawget(a, "excess_cap") ~= nil or a.funcs and a.funcs.excess_cap)
                                        )
                                    end,
                                },

                                lb00 = {
                                    type = "description",
                                    name = "",
                                    order = 3.201,
                                    width = "full",
                                },

                                caption = {
                                    type = "input",
                                    name = L["Caption"],
                                    desc = L["Captions are |cFFFF0000very|r short descriptions that can appear on the icon of a recommended ability.\n\n" .. "This can be useful for understanding why an ability was recommended at a particular time.\n\n" .. "Requires Captions to be enabled on each display."],
                                    order = 3.71,
                                    width = 1.5,
                                    validate = function(info, val)
                                        val = val:trim()
                                        val = val:gsub("||", "|"):gsub("|T.-:0|t", "") -- Don't count icons.
                                        if val:len() > 20 then
                                            return L["Caption text should be 20 characters or less."]
                                        end
                                        return true
                                    end,
                                    hidden = function()
                                        local e = GetListEntry(pack)
                                        local ability = e.action and Registry.Abilities()[e.action]

                                        return not ability or (ability.id < 0 and ability.id > -10)
                                    end,
                                },

                                label = {
                                    type = "input",
                                    name = L["Label"],
                                    desc = L["Text shown on the recommendation while the Label Condition (if any) holds, e.g. a downranking note."],
                                    order = 3.72,
                                    width = 1.5,
                                    hidden = function()
                                        return hideNoAbility(pack)
                                    end,
                                },

                                label_if = {
                                    type = "input",
                                    name = L["Label Condition"],
                                    desc = L["If entered, the Label shows only while this is true."],
                                    order = 3.73,
                                    width = "full",
                                    multiline = 2,
                                    dialogControl = "HekiliCustomEditor",
                                    arg = function(info)
                                        return Hekili.Engine.Evaluate(
                                            pack,
                                            packControl.listName,
                                            tonumber(packControl.actionID),
                                            "label_if",
                                            {}
                                        )
                                    end,
                                    hidden = function()
                                        return hideNoAbility(pack)
                                    end,
                                },

                                icon = {
                                    type = "input",
                                    name = L["Icon"],
                                    desc = L["A texture file ID or path to show on the recommendation in place of the ability's icon while the Icon Condition (if any) holds. A path is resolved when the list loads; a bare file ID is not checked."],
                                    order = 3.74,
                                    width = 1.5,
                                    hidden = function()
                                        return hideNoAbility(pack)
                                    end,
                                },

                                iconPreview = {
                                    type = "description",
                                    name = function()
                                        local e = GetListEntry(pack)
                                        local v = e and e.icon -- a list without an entry: names are asked before what is hidden
                                        if v and not iconFileID(v) then
                                            return L["Not a texture file; this line's icon is not overridden."]
                                        end
                                        return ""
                                    end,
                                    image = function()
                                        local e = GetListEntry(pack)
                                        local v = e and e.icon
                                        return v and iconFileID(v) or nil
                                    end,
                                    imageWidth = 24,
                                    imageHeight = 24,
                                    order = 3.75,
                                    width = 1.5,
                                    hidden = function()
                                        return hideNoAbility(pack) or not GetListEntry(pack).icon
                                    end,
                                },

                                icon_if = {
                                    type = "input",
                                    name = L["Icon Condition"],
                                    desc = L["If entered, the Icon shows only while this is true."],
                                    order = 3.76,
                                    width = "full",
                                    multiline = 2,
                                    dialogControl = "HekiliCustomEditor",
                                    arg = function(info)
                                        return Hekili.Engine.Evaluate(
                                            pack,
                                            packControl.listName,
                                            tonumber(packControl.actionID),
                                            "icon_if",
                                            {}
                                        )
                                    end,
                                    hidden = function()
                                        return hideNoAbility(pack)
                                    end,
                                },

                                condHeader = {
                                    type = "header",
                                    name = L["Condition"],
                                    order = 3.204,
                                },

                                description = {
                                    type = "input",
                                    name = L["Description"],
                                    desc = L["This allows you to provide text that explains this entry, which will show when you Pause and mouseover the ability to see " .. "why this entry was recommended."],
                                    order = 3.205,
                                    width = "full",
                                },

                                lb01 = {
                                    type = "description",
                                    name = "",
                                    order = 3.21,
                                    width = "full",
                                },

                                var_name = {
                                    type = "input",
                                    name = L["Variable Name"],
                                    order = 3.3,
                                    width = 1.5,
                                    desc = L["Specify a name for this variable.  Variables must be lowercase with no spaces or symbols aside from the underscore."],
                                    validate = function(info, val)
                                        if val:len() < 3 then
                                            return L["Variables must be at least 3 characters in length."]
                                        end

                                        local check = formatKey(val)
                                        if check ~= val then
                                            return L["Invalid characters entered.  Try again."]
                                        end

                                        return true
                                    end,
                                    hidden = function()
                                        local e = GetListEntry(pack)
                                        return e.action ~= "variable"
                                    end,
                                },

                                op = {
                                    type = "select",
                                    name = L["Operation"],
                                    values = {
                                        add = L["Add Value"],
                                        ceil = L["Ceiling of Value"],
                                        default = L["Set Default Value"],
                                        div = L["Divide Value"],
                                        floor = L["Floor of Value"],
                                        max = L["Maximum of Values"],
                                        min = L["Minimum of Values"],
                                        mod = L["Modulo of Value"],
                                        mul = L["Multiply Value"],
                                        pow = L["Raise Value to X Power"],
                                        reset = L["Reset to Default"],
                                        set = L["Set Value"],
                                        setif = L["Set Value If..."],
                                        sub = L["Subtract Value"],
                                    },
                                    order = 3.31,
                                    width = 1.5,
                                    hidden = function()
                                        local e = GetListEntry(pack)
                                        return e.action ~= "variable"
                                    end,
                                },

                                modPooling = {
                                    type = "group",
                                    inline = true,
                                    name = "",
                                    order = 3.5,
                                    args = {
                                        for_next = {
                                            type = "toggle",
                                            name = function()
                                                local n = packControl.actionID
                                                n = tonumber(n) + 1
                                                local e = Hekili.DB.profile.packs[pack].lists[packControl.listName][n]

                                                local ability = e and e.action and Registry.Abilities()[e.action]
                                                ability = ability and ability.name or L["Not Set"]

                                                return format(L["Pool for Next Entry (%s)"], ability)
                                            end,
                                            desc = L["If checked, the addon will pool resources until the next entry has enough resources to use."],
                                            order = 5,
                                            width = 1.5,
                                            hidden = function()
                                                local e = GetListEntry(pack)
                                                return e.action ~= "pool_resource"
                                            end,
                                        },

                                        wait = {
                                            type = "input",
                                            name = L["Pooling Time"],
                                            -- (fable-eng3-decision.md Q2, reading D) parsed and kept, no effect: every update is a fresh walk
                                            desc = L["Kept with the line and in exports, but it has no effect here: the entries below this one wait while its conditions are true, " .. "and are shown from the time they stop being true."],
                                            order = 6,
                                            width = 1.5,
                                            multiline = 3,
                                            hidden = function()
                                                local e = GetListEntry(pack)
                                                return e.action ~= "pool_resource" or e.for_next == 1
                                            end,
                                        },

                                        extra_amount = {
                                            type = "input",
                                            name = L["Extra Pooling"],
                                            desc = L["Specify the amount of extra resources to pool in addition to what is needed for the next entry."],
                                            order = 6,
                                            width = 1.5,
                                            hidden = function()
                                                local e = GetListEntry(pack)
                                                return e.action ~= "pool_resource" or e.for_next ~= 1
                                            end,
                                        },
                                    },
                                    hidden = function()
                                        local e = GetListEntry(pack)
                                        return e.action ~= "pool_resource"
                                    end,
                                },

                                criteria = {
                                    type = "input",
                                    name = L["Conditions"],
                                    desc = L["Specify Conditions that must be met for this action to be recommended or used in generating recommendations."],
                                    order = 3.6,
                                    width = "full",
                                    multiline = 6,
                                    dialogControl = "HekiliCustomEditor",
                                    arg = function(info)
                                        return Hekili.Engine.Evaluate(
                                            pack,
                                            packControl.listName,
                                            tonumber(packControl.actionID),
                                            nil,
                                            {}
                                        )
                                    end,
                                },

                                value = {
                                    type = "input",
                                    name = L["Value"],
                                    desc = L["Provide the value to store (or calculate) when this variable is invoked.\n\n" .. "If Conditions are provided, this value is set when Conditions are met."],
                                    order = 3.61,
                                    width = "full",
                                    multiline = 3,
                                    dialogControl = "HekiliCustomEditor",
                                    arg = function(info)
                                        return Hekili.Engine.Evaluate(
                                            pack,
                                            packControl.listName,
                                            tonumber(packControl.actionID),
                                            "value",
                                            {}
                                        )
                                    end,
                                    hidden = function()
                                        local e = GetListEntry(pack)
                                        return e.action ~= "variable"
                                            or e.op == "reset"
                                            or e.op == "ceil"
                                            or e.op == "floor"
                                    end,
                                },

                                value_else = {
                                    type = "input",
                                    name = L["Value when Conditions are Not Met"],
                                    desc = L["Provide the value to store (or calculate) if Conditions are not met."],
                                    order = 3.62,
                                    width = "full",
                                    multiline = 3,
                                    dialogControl = "HekiliCustomEditor",
                                    arg = function(info)
                                        return Hekili.Engine.Evaluate(
                                            pack,
                                            packControl.listName,
                                            tonumber(packControl.actionID),
                                            "value_else",
                                            {}
                                        )
                                    end,
                                    hidden = function()
                                        local e = GetListEntry(pack)
                                        return e.action ~= "variable"
                                            or e.op == "reset"
                                            or e.op == "ceil"
                                            or e.op == "floor"
                                    end,
                                },

                                displayHeader = {
                                    type = "header",
                                    name = L["Display"],
                                    order = 3.7,
                                    hidden = function()
                                        return hideNoAbility(pack)
                                    end,
                                },

                                showModifiers = {
                                    type = "toggle",
                                    name = L["Show Unused Modifiers (if applicable)"],
                                    desc = L["If checked, additional modifiers that are not currently used by this entry."],
                                    order = 999,
                                    width = "full",
                                    hidden = function()
                                        local e = GetListEntry(pack)
                                        local ability = e.action and Registry.Abilities()[e.action]

                                        return not ability -- or ( ability.id < 0 and ability.id > -100 )
                                    end,
                                },

                                modCycle = {
                                    type = "group",
                                    inline = true,
                                    name = "",
                                    order = 21,
                                    args = {
                                        cycle_targets = {
                                            type = "toggle",
                                            name = L["Cycle Targets"],
                                            desc = L["If checked, the addon will check each available target and show whether to switch targets."],
                                            order = 1,
                                            width = "single",
                                        },

                                        max_cycle_targets = {
                                            type = "input",
                                            name = L["Max Cycle Targets"],
                                            desc = L["If cycle targets is checked, the addon will check up to the specified number of targets."],
                                            order = 2,
                                            width = "double",
                                            disabled = function(info)
                                                local e = GetListEntry(pack)
                                                return e.cycle_targets ~= 1
                                            end,
                                        },
                                    },
                                    hidden = function()
                                        local e = GetListEntry(pack)
                                        local ability = e.action and Registry.Abilities()[e.action]

                                        return not e.cycle_targets
                                                and not e.max_cycle_targets
                                                and not packControl.showModifiers
                                            or (not ability or (ability.id < 0 and ability.id > -100))
                                    end,
                                },

                                modMoving = {
                                    type = "group",
                                    inline = true,
                                    name = "",
                                    order = 22,
                                    args = {
                                        enable_moving = {
                                            type = "toggle",
                                            name = L["Check Movement"],
                                            desc = L["If checked, this entry can only be recommended when your character movement matches the setting."],
                                            order = 1,
                                        },

                                        moving = {
                                            type = "select",
                                            name = L["Movement"],
                                            desc = L["If set, this entry can only be recommended when your movement matches the setting."],
                                            order = 2,
                                            width = "double",
                                            values = {
                                                [0] = L["Stationary"],
                                                [1] = L["Moving"],
                                            },
                                            disabled = function(info)
                                                local e = GetListEntry(pack)
                                                return not e.enable_moving
                                            end,
                                        },
                                    },
                                    hidden = function()
                                        local e = GetListEntry(pack)
                                        local ability = e.action and Registry.Abilities()[e.action]

                                        return not e.enable_moving and not packControl.showModifiers
                                            or (not ability or (ability.id < 0 and ability.id > -100))
                                    end,
                                },

                                modAsyncUsage = {
                                    type = "group",
                                    inline = true,
                                    name = "",
                                    order = 22.1,
                                    args = {
                                        use_off_gcd = {
                                            type = "toggle",
                                            name = L["Use Off GCD"],
                                            desc = L["If checked, this entry can be checked even if the global cooldown (GCD) is active."],
                                            order = 1,
                                            width = 0.99,
                                        },
                                        use_while_casting = {
                                            type = "toggle",
                                            name = L["Use While Casting"],
                                            desc = L["If checked, this entry can be checked even if you are already casting or channeling."],
                                            order = 2,
                                            width = 0.99,
                                        },
                                        only_cwc = {
                                            type = "toggle",
                                            name = L["During Channel"],
                                            desc = L["If checked, this entry can only be used if you are channeling another spell."],
                                            order = 3,
                                            width = 0.99,
                                        },
                                        focus = {
                                            type = "range",
                                            name = L["Focus Tier"],
                                            desc = L["Timeline style: 0 is off; a tier (1 highest) makes this entry a focus candidate. When it is predicted within the focus horizon it takes the Now circle; the lowest tier wins, then the soonest."],
                                            order = 4,
                                            width = 0.99,
                                            min = 0,
                                            softMax = 5,
                                            max = 99,
                                            step = 1,
                                        },
                                    },
                                    hidden = function()
                                        local e = GetListEntry(pack)
                                        local ability = e.action and Registry.Abilities()[e.action]

                                        return not e.use_off_gcd
                                                and not e.use_while_casting
                                                and not e.only_cwc
                                                and not e.focus
                                                and not packControl.showModifiers
                                            or (not ability or (ability.id < 0 and ability.id > -100))
                                    end,
                                },

                                modCooldown = {
                                    type = "group",
                                    inline = true,
                                    name = "",
                                    order = 23,
                                    args = {

                                        line_cd = {
                                            type = "input",
                                            name = L["Entry Cooldown"],
                                            desc = L["If set, this entry cannot be recommended unless this time has passed since the last time the ability was used."],
                                            order = 1,
                                            width = "full",
                                        },
                                    },
                                    hidden = function()
                                        local e = GetListEntry(pack)
                                        local ability = e.action and Registry.Abilities()[e.action]

                                        return not e.line_cd and not packControl.showModifiers
                                            or (not ability or (ability.id < 0 and ability.id > -100))
                                    end,
                                },

                                modAPL = {
                                    type = "group",
                                    inline = true,
                                    name = "",
                                    order = 24,
                                    args = {
                                        strict = {
                                            type = "toggle",
                                            name = L["Test Conditions Immediately"],
                                            desc = L["If checked, the Conditions (above) must be met immediately for this action to be recommended or used."],
                                            order = 1,
                                            width = "full",
                                        },
                                        strict_if = {
                                            type = "input",
                                            name = L["Additional Immediate Criteria"],
                                            desc = L["If entered, these Immediate Criteria must be met before the Conditions above will be tested."],
                                            multiline = 3,
                                            dialogControl = "HekiliCustomEditor",
                                            arg = function(info)
                                                return Hekili.Engine.Evaluate(
                                                    pack,
                                                    packControl.listName,
                                                    tonumber(packControl.actionID),
                                                    "strict_if",
                                                    {}
                                                )
                                            end,
                                            order = 2,
                                            width = "full",
                                        },
                                    },
                                    hidden = function()
                                        local e = GetListEntry(pack)
                                        local ability = e.action and Registry.Abilities()[e.action]

                                        return not e.strict and not e.strict_if and not packControl.showModifiers
                                            or (
                                                not ability
                                                or not (
                                                    ability.key == "call_action_list"
                                                    or ability.key == "run_action_list"
                                                )
                                            )
                                    end,
                                },

                                newListGroup = {
                                    type = "group",
                                    inline = true,
                                    name = "",
                                    order = 2,
                                    hidden = function()
                                        return not packControl.makingNew
                                    end,
                                    args = {
                                        newListName = {
                                            type = "input",
                                            name = L["List Name"],
                                            order = 1,
                                            validate = function(info, val)
                                                local p = rawget(Hekili.DB.profile.packs, pack)

                                                if val:len() < 2 then
                                                    return L["Action list names should be at least 2 characters in length."]
                                                elseif rawget(p.lists, val) then
                                                    return L["There is already an action list by that name."]
                                                elseif val:find("[^a-zA-Z0-9_]") then
                                                    return L["Only alphanumeric characters and underscores can be used in list names."]
                                                end
                                                return true
                                            end,
                                            width = 3,
                                        },

                                        lineBreak = {
                                            type = "description",
                                            name = "",
                                            order = 1.1,
                                            width = "full",
                                        },

                                        createList = {
                                            type = "execute",
                                            name = L["Add List"],
                                            disabled = function()
                                                return packControl.newListName == nil
                                            end,
                                            func = function()
                                                local p = rawget(Hekili.DB.profile.packs, pack)
                                                p.lists[packControl.newListName] = { {} }
                                                packControl.listName = packControl.newListName
                                                packControl.makingNew = false

                                                packControl.actionID = "0001"
                                                packControl.newListName = nil

                                                Hekili:LoadScript(pack, packControl.listName, 1)
                                            end,
                                            width = 1,
                                            order = 2,
                                        },

                                        cancel = {
                                            type = "execute",
                                            name = L["Cancel"],
                                            func = function()
                                                packControl.makingNew = false
                                            end,
                                        },
                                    },
                                },

                                newActionGroup = {
                                    type = "group",
                                    inline = true,
                                    name = "",
                                    order = 3,
                                    hidden = function()
                                        return packControl.makingNew or packControl.actionID ~= "zzzzzzzzzz"
                                    end,
                                    args = {
                                        createEntry = {
                                            type = "execute",
                                            name = L["Create New Entry"],
                                            order = 1,
                                            func = function()
                                                local p = rawget(Hekili.DB.profile.packs, pack)
                                                insert(p.lists[packControl.listName], {})
                                                packControl.actionID = format("%04d", #p.lists[packControl.listName])
                                            end,
                                        },
                                    },
                                },
                            },
                            plugins = {},
                        },

                        export = {
                            type = "group",
                            name = L["Export"],
                            order = 4,
                            args = {
                                exportString = {
                                    type = "input",
                                    name = L["Priority Export String"],
                                    desc = L["Press CTRL+A to select, then CTRL+C to copy."],
                                    get = function(info)
                                        Hekili.PackExports = Hekili.PackExports or {}

                                        -- Wipe previous output for this pack.
                                        local exportData = {
                                            export = "",
                                            stress = "",
                                            linked = false,
                                            unrelated = false,
                                        }
                                        Hekili.PackExports[pack] = exportData

                                        local export = SerializeActionPack(pack)
                                        exportData.export = export

                                        wipe(Hekili.ErrorDB)
                                        wipe(Hekili.ErrorKeys)

                                        Hekili.Scripts:LoadScripts()
                                        local stressTestResults = Hekili:RunStressTest()

                                        local function ColorizeAPLIdentifier(key)
                                            local spec, list, entry, context =
                                                key:match("^([^:]+):([^:]+):(%d+)%s+(%a+):")
                                            if not spec then
                                                return key
                                            end

                                            return string.format(
                                                "|cff00ccff%s|r:|cffffd100%s|r:%s |cff888888%s|r:",
                                                spec,
                                                list,
                                                entry,
                                                context
                                            )
                                        end

                                        local output, finalOutput = {}, {}
                                        local lowerPack = pack:lower()
                                        local shadowKey = "error in " .. lowerPack .. ":"
                                        local shadowLabel = "priority '" .. lowerPack .. "'"

                                        for _, key in ipairs(Hekili.ErrorKeys) do
                                            local entry = Hekili.ErrorDB[key]
                                            if entry then
                                                local body = entry.text or L["|cff777777<No message provided>|r"]
                                                local coloredKey = ColorizeAPLIdentifier(key)

                                                table.insert(
                                                    output,
                                                    format(
                                                        "|cff888888[%s (%dx)]|r %s\n%s",
                                                        entry.last or "??",
                                                        entry.n or 1,
                                                        coloredKey,
                                                        body
                                                    )
                                                )

                                                local k = key:lower()
                                                if k:find(shadowKey, 1, true) or k:find(shadowLabel, 1, true) then
                                                    exportData.linked = true
                                                else
                                                    exportData.unrelated = true
                                                end
                                            end
                                        end

                                        -- 1. Stress Test
                                        if type(stressTestResults) == "string" and stressTestResults ~= "" then
                                            table.insert(
                                                finalOutput,
                                                L["|cffa0a0ffAutomatic Stress Test:|r "] .. stressTestResults
                                            )
                                        end
                                        -- 2. Header
                                        if exportData.linked then
                                            table.insert(
                                                finalOutput,
                                                L["|cffff0000WARNING:|r There are unresolved Warnings related to this priority. Please review before exporting."]
                                            )
                                        elseif exportData.unrelated then
                                            table.insert(
                                                finalOutput,
                                                L["|cffffff00NOTICE:|r There are unresolved Warnings since reloading the UI. These may not be related to this priority."]
                                            )
                                        end
                                        -- 3. Error entries
                                        for _, line in ipairs(output) do
                                            table.insert(finalOutput, line)
                                        end
                                        if not exportData.linked and not exportData.unrelated and #output == 0 then
                                            table.insert(
                                                finalOutput,
                                                L["|cff00ff00No warnings or errors detected!|r\n"]
                                            )
                                        end

                                        exportData.stress = table.concat(finalOutput, "\n\n")
                                        return export
                                    end,
                                    set = function() end,
                                    order = 1,
                                    width = "full",
                                },
                                stressResults = {
                                    type = "input",
                                    multiline = 20,
                                    name = L["Stress Test Results"],
                                    get = function()
                                        local info = Hekili.PackExports and Hekili.PackExports[pack]
                                        return info and info.stress or ""
                                    end,
                                    set = function() end,
                                    order = 2,
                                    width = "full",
                                    hidden = function()
                                        local info = Hekili.PackExports and Hekili.PackExports[pack]
                                        return not (info and info.stress and info.stress ~= "")
                                    end,
                                },
                            },
                            hidden = function()
                                if Hekili.PackExports then
                                    Hekili.PackExports[pack] = nil
                                end
                                return false
                            end,
                        },
                    },
                }

                (under or packs.plugins.packages)[pack] = opts
                ns.PriorityTab.Host(opts.args.profile.args, pack, opts.args.pack.args.copyPack.func)
                -- the picked entry to read, and Edit Entry, in place of the fields (Options/EntryTab.lua)
                ns.EntryTab.Host(opts.args.lists.args, pack, function()
                    GetListEntry(pack) -- a list or an entry that is gone: the first one
                    return packControl.listName, tonumber(packControl.actionID)
                end, function(index)
                    packControl.actionID = format("%04d", index)
                end)
                count = count + 1
            end
        end

        collectgarbage()
        db.args.packs = packs
    end
end

do
    local completed = false
    local SetOverrideBinds

    SetOverrideBinds = function()
        if InCombatLockdown() then
            C_Timer.After(5, SetOverrideBinds)
            return
        end

        if completed then
            ClearOverrideBindings(Hekili_Keyhandler)
            completed = false
        end

        for name, toggle in pairs(Hekili.DB.profile.toggles) do
            if toggle.key and toggle.key ~= "" then
                SetOverrideBindingClick(Hekili_Keyhandler, true, toggle.key, "Hekili_Keyhandler", name)
                completed = true
            end
        end
    end

    function Hekili:OverrideBinds()
        SetOverrideBinds()
    end

    local function SetToggle(info, val)
        local self = Hekili
        local p = self.DB.profile
        local n = #info
        local bind, option = info[n - 1], info[n]

        local toggle = p.toggles[bind]
        if not toggle then
            return
        end

        if option == "value" then
            if bind == "pause" then
                self:TogglePause()
            elseif bind == "mode" then
                toggle.value = val
                if WeakAuras and WeakAuras.ScanEvents then
                    WeakAuras.ScanEvents("HEKILI_TOGGLE", "mode", val)
                end
            else
                self:FireToggle(bind)
            end
        elseif option == "type" then
            toggle.type = val
            local was = toggle.value

            if val == "AutoSingle" and not (toggle.value == "automatic" or toggle.value == "single") then
                toggle.value = "automatic"
            end
            if val == "AutoDual" and not (toggle.value == "automatic" or toggle.value == "dual") then
                toggle.value = "automatic"
            end
            if val == "SingleAOE" and not (toggle.value == "single" or toggle.value == "aoe") then
                toggle.value = "single"
            end
            if val == "ReactiveDual" and toggle.value ~= "reactive" then
                toggle.value = "reactive"
            end
            if toggle.value ~= was and WeakAuras and WeakAuras.ScanEvents then
                WeakAuras.ScanEvents("HEKILI_TOGGLE", bind, toggle.value)
            end
        elseif option == "key" then
            for t, data in pairs(p.toggles) do
                if data.key == val then
                    data.key = ""
                end
            end

            toggle.key = val
            self:OverrideBinds()
        elseif option == "override" then
            toggle[option] = val
            ns.UI.Minimap:RefreshDataText()
        else
            toggle[option] = val
            if option == "castRemainingThreshold" then
                self:ProvidersChanged()
            end -- the cast band's edge (L2110)
        end

        self:ResetSpellCaches() -- override, infusion, separate: IsDisabled's cached toggle inputs
    end

    local function GetToggle(info)
        local self = Hekili
        local p = Hekili.DB.profile
        local n = #info
        local bind, option = info[n - 1], info[n]

        local toggle = bind and p.toggles[bind]
        if not toggle then
            return
        end

        if bind == "pause" and option == "value" then
            return self.Pause
        end
        return toggle[option]
    end

    -- Bindings.
    function Hekili:EmbedToggleOptions(db)
        db = db or self.Options
        if not db then
            return
        end

        db.args.toggles = db.args.toggles
            or {
                type = "group",
                name = L["Toggles"],
                desc = L["Toggles are keybindings that can be used to control which abilities may be recommended and where they are displayed."],
                order = 20,
                childGroups = "tab",
                get = GetToggle,
                set = SetToggle,
                args = {
                    cooldowns = {
                        type = "group",
                        name = L["Damage Cooldowns"],
                        desc = L["Toggle Major and Minor Cooldowns to ensure they are recommended at ideal times."],
                        order = 2,
                        args = {
                            key = {
                                type = "keybinding",
                                name = L["Major Cooldowns"],
                                desc = L["Set a key to toggle recommendations of Major Cooldowns on or off."],
                                order = 1,
                            },

                            value = {
                                type = "toggle",
                                name = L["Enable Major Cooldowns"],
                                desc = L["If checked, abilities and items that require the |cFFFFD100Major Cooldowns|r toggle can be recommended.\n\n" .. "This toggle generally applies to major damage abilities with cooldowns of 60 seconds or greater.\n\n" .. "Abilities may be added/removed from this toggle in |cFFFFD100Abilities|r and/or |cFFFFD100Gear and Items|r sections."],
                                order = 2,
                                width = 2,
                            },

                            cdLineBreak1 = {
                                type = "description",
                                name = "",
                                width = "full",
                                order = 2.1,
                            },

                            cdIndent1 = {
                                type = "description",
                                name = "",
                                width = 1,
                                order = 2.2,
                            },

                            separate = {
                                type = "toggle",
                                name = format(
                                    L["Show in Separate %s Cooldowns Display"],
                                    AtlasToString("chromietime-32x32")
                                ),
                                desc = format(
                                    L["If checked, abilities controlled by this toggle will be shown separately in your |W%s |cFFFFD100Major Cooldowns|r|w display " .. "when the toggle is enabled.\n\n" .. "This is an experimental feature and may not work well for some specializations."],
                                    AtlasToString("chromietime-32x32")
                                ),
                                width = 2,
                                order = 3,
                            },

                            cdLineBreak2 = {
                                type = "description",
                                name = "",
                                width = "full",
                                order = 3.1,
                            },

                            cdIndent2 = {
                                type = "description",
                                name = "",
                                width = 1,
                                order = 3.2,
                            },

                            override = {
                                type = "toggle",
                                name = format(L["Active During %s"], Hekili:GetSpellLinkWithTexture(2825)),
                                desc = format(
                                    L["If checked, when any %s effect is active, the |cFFFFD100Major Cooldowns|r toggle will be treated as enabled, even if unchecked."],
                                    Hekili:GetSpellLinkWithTexture(2825)
                                ),
                                width = 2,
                                order = 4,
                            },

                            cdLineBreak3 = {
                                type = "description",
                                name = "",
                                width = "full",
                                order = 4.1,
                            },

                            cdIndent3 = {
                                type = "description",
                                name = "",
                                width = 1,
                                order = 4.2,
                            },

                            infusion = {
                                type = "toggle",
                                name = format(L["Active During %s"], Hekili:GetSpellLinkWithTexture(10060)),
                                desc = format(
                                    L["If checked, when %s is active, the |cFFFFD100Major Cooldowns|r toggle will be treated as enabled, even if unchecked."],
                                    Hekili:GetSpellLinkWithTexture(10060)
                                ),
                                width = 2,
                                order = 5,
                            },

                            minor_cooldowns = {
                                type = "group",
                                name = "",
                                inline = true,
                                order = 6,
                                args = {
                                    key = {
                                        type = "keybinding",
                                        name = L["Minor Cooldowns"],
                                        desc = L["Set a key to toggle recommendations of Minor Cooldowns on or off."],
                                        width = 1,
                                        order = 1,
                                    },

                                    value = {
                                        type = "toggle",
                                        name = L["Enable Minor Cooldowns"],
                                        desc = L["If checked, abilities that require the |cFFFFD100Minor Cooldowns|r toggle can be recommended.\n\n" .. "This toggle generally applies to damage-boosting abilities with a cooldown of 30 to 60 seconds, or abilities that you may " .. "want to control separately from your major cooldowns.\n\n" .. "Abilities may be added/removed from this toggle in |cFFFFD100Abilities|r and/or |cFFFFD100Gear and Items|r sections."],
                                        width = 2,
                                        order = 2,
                                    },

                                    essLineBreak2 = {
                                        type = "description",
                                        name = "",
                                        width = "full",
                                        order = 3.1,
                                    },

                                    essIndent2 = {
                                        type = "description",
                                        name = "",
                                        width = 1,
                                        order = 3.2,
                                    },

                                    override = {
                                        type = "toggle",
                                        name = L["Auto-Enable when |cFFFFD100Major Cooldowns|r Active"],
                                        desc = L["If checked, when |cFFFFD100Major Cooldowns|r are enabled (or auto-enabled), your |cFFFFD100Minor Cooldowns|r may be recommended even if the toggle itself is not checked."],
                                        width = 2,
                                        order = 4,
                                    },
                                },
                            },

                            potions = {
                                type = "group",
                                name = "",
                                inline = true,
                                order = 7,
                                args = {
                                    key = {
                                        type = "keybinding",
                                        name = L["Potions"],
                                        desc = L["Set a key to toggle recommendations of Potions on or off."],
                                        order = 1,
                                    },

                                    value = {
                                        type = "toggle",
                                        name = L["Enable Potions"],
                                        desc = L["If checked, abilities that require the |cFFFFD100Potions|r toggle can be recommended."],
                                        width = 2,
                                        order = 2,
                                    },

                                    potLineBreak2 = {
                                        type = "description",
                                        name = "",
                                        width = "full",
                                        order = 3.1,
                                    },

                                    potIndent3 = {
                                        type = "description",
                                        name = "",
                                        width = 1,
                                        order = 3.2,
                                    },

                                    override = {
                                        type = "toggle",
                                        name = L["Auto-Enable when |cFFFFD100Major Cooldowns|r Active"],
                                        desc = L["If checked, when |cFFFFD100Major Cooldowns|r are enabled (or auto-enabled), your |cFFFFD100Potions|r may be recommended even if the toggle itself is not checked."],
                                        width = 2,
                                        order = 4,
                                    },
                                },
                            },
                        },
                    },

                    movement = {
                        type = "group",
                        name = L["Movement"],
                        desc = L["Toggle whether priorities that move to reach the next ability show it out of range."],
                        order = 5,
                        hidden = function()
                            return not Registry.MovementSpec(Status.specID)
                        end,
                        args = {
                            key = {
                                type = "keybinding",
                                name = L["Movement"],
                                desc = L["Set a key to toggle Movement on or off."],
                                order = 1,
                            },

                            value = {
                                type = "toggle",
                                name = L["Enable Movement"],
                                desc = L["If checked, a priority that moves to reach its next ability shows that ability while you are out of range, " .. "tinted as out of range. If unchecked, the ability is hidden until you are in range."],
                                width = 2,
                                order = 2,
                            },
                        },
                    },

                    interrupts = {
                        type = "group",
                        name = L["Interrupts and Defensives"],
                        desc = L["Toggle Interrupts (and other utility) and Defensives as needed."],
                        order = 4,
                        args = {
                            key = {
                                type = "keybinding",
                                name = L["Interrupts"],
                                desc = L["Set a key to toggle recommendations of Interrupts (or utility abilities) on or off."],
                                order = 1,
                            },

                            value = {
                                type = "toggle",
                                name = L["Enable Interrupts"],
                                desc = L["If checked, abilities that require the |cFFFFD100Interrupts|r toggle can be recommended"],
                                order = 2,
                            },

                            lb1 = {
                                type = "description",
                                name = "",
                                width = "full",
                                order = 2.1,
                            },

                            indent1 = {
                                type = "description",
                                name = "",
                                width = 1,
                                order = 2.2,
                            },

                            separate = {
                                type = "toggle",
                                name = format(
                                    L["Show in Separate %s Interrupts Display"],
                                    AtlasToString("voicechat-icon-speaker-mute")
                                ),
                                desc = format(
                                    L["If checked, abilities that require the |cFFFFD100Interrupts|r toggle will be shown separately in your %s Interrupts display."],
                                    AtlasToString("voicechat-icon-speaker-mute")
                                ),
                                width = 2,
                                order = 3,
                            },

                            lb2 = {
                                type = "description",
                                name = "",
                                width = "full",
                                order = 3.1,
                            },

                            indent2 = {
                                type = "description",
                                name = "",
                                width = 1,
                                order = 3.2,
                            },

                            castRemainingThreshold = {
                                type = "range",
                                name = L["Interrupt Timing"],
                                desc = L["By default, interrupts are recommended when an enemy's cast has 0.25 seconds (or less) remaining.\n\n" .. "If set to 2, an interrupt could be recommended when the cast has less than 2 seconds remaining.\n\n" .. "An interrupt that triggers the global cooldown is recommended earlier, once your usual global cooldown plus this time remain."],
                                min = 0.25,
                                max = 3,
                                step = 0.25,
                                width = 2,
                                order = 4.3,
                            },

                            defensives = {
                                type = "group",
                                name = "",
                                inline = true,
                                order = 5,
                                args = {
                                    key = {
                                        type = "keybinding",
                                        name = L["Defensives"],
                                        desc = L["Set a key to toggle recommendations of Defensives on or off.\n\n" .. "This toggle applies primarily to Tank specializations."],
                                        order = 1,
                                    },

                                    value = {
                                        type = "toggle",
                                        name = L["Enable Defensives"],
                                        desc = L["If checked, abilities that require the |cFFFFD100Defensives|r toggle can be recommended.\n\n" .. "This toggle applies primarily to Tank specializations."],
                                        order = 2,
                                    },

                                    lb1 = {
                                        type = "description",
                                        name = "",
                                        width = "full",
                                        order = 2.1,
                                    },

                                    indent1 = {
                                        type = "description",
                                        name = "",
                                        width = 1,
                                        order = 2.2,
                                    },

                                    separate = {
                                        type = "toggle",
                                        name = format(
                                            L["Show in Separate %s Defensives Display"],
                                            AtlasToString("nameplates-InterruptShield")
                                        ),
                                        desc = format(
                                            L["If checked, defensive/mitigation abilities will be shown separately in your |W%s |cFFFFD100Defensives|r|w display.\n\n" .. "This toggle applies primarily to Tank specializations."],
                                            AtlasToString("nameplates-InterruptShield")
                                        ),
                                        width = 2,
                                        order = 3,
                                    },
                                },
                            },
                        },
                    },

                    displayModes = {
                        type = "group",
                        name = L["Display Control"],
                        desc = L["Cycle through your preferred Display Modes using the keybinding you select."],
                        order = 10,
                        args = {
                            mode = {
                                type = "group",
                                inline = true,
                                name = "",
                                order = 10.1,
                                args = {
                                    key = {
                                        type = "keybinding",
                                        name = L["Display Mode"],
                                        desc = L["Pressing this binding will cycle your Display Mode through the options checked below."],
                                        order = 1,
                                        width = 1,
                                    },

                                    value = {
                                        type = "select",
                                        name = L["Select Display Mode"],
                                        desc = L["Select your Display Mode."],
                                        values = {
                                            automatic = L["Automatic"],
                                            single = L["Single-Target"],
                                            aoe = L["AOE (Multi-Target)"],
                                            dual = L["Fixed Dual Display"],
                                            reactive = L["Reactive Dual Display"],
                                        },
                                        width = 1,
                                        order = 1.02,
                                    },

                                    modeLB2 = {
                                        type = "description",
                                        name = L["Select the |cFFFFD100Display Modes|r that you wish to use.  Each time you press your |cFFFFD100Display Mode|r keybinding, the addon will switch to the next checked mode."],
                                        fontSize = "medium",
                                        width = "full",
                                        order = 2,
                                    },

                                    automatic = {
                                        type = "toggle",
                                        name = L["Automatic"] .. " " .. BlizzBlue .. L["(Default)"] .. "|r",
                                        desc = L["If checked, the Display Mode toggle can select Automatic mode.\n\nThe Primary display shows recommendations based upon the detected number of enemies (based on your specialization's options)."],
                                        width = "full",
                                        order = 3,
                                    },

                                    autoIndent = {
                                        type = "description",
                                        name = "",
                                        width = 0.15,
                                        order = 3.1,
                                    },

                                    autoDesc = {
                                        type = "description",
                                        name = format(
                                            L["%s Uses Primary Display\n" .. "%s Recommendations based on Targets Detected"],
                                            Bullet,
                                            Bullet
                                        ),
                                        fontSize = "medium",
                                        width = 2.85,
                                        order = 3.2,
                                    },

                                    single = {
                                        type = "toggle",
                                        name = L["Single-Target"],
                                        desc = L["If checked, the Display Mode toggle can select Single-Target mode.\n\nThe Primary display shows recommendations as though you have one target (even if more targets are detected)."],
                                        width = "full",
                                        order = 4,
                                    },

                                    singleIndent = {
                                        type = "description",
                                        name = "",
                                        width = 0.15,
                                        order = 4.1,
                                    },

                                    singleDesc = {
                                        type = "description",
                                        name = format(
                                            L["%s Uses Primary Display\n" .. "%s Recommendations based on 1 Target\n" .. "%s Useful when Focusing Damage on a High-Priority Enemy"],
                                            Bullet,
                                            Bullet,
                                            Bullet
                                        ),
                                        fontSize = "medium",
                                        width = 2.85,
                                        order = 4.2,
                                    },

                                    aoe = {
                                        type = "toggle",
                                        name = L["AOE (Multi-Target)"],
                                        desc = function()
                                            return format(
                                                L["If checked, the Display Mode toggle can select AOE mode.\n\nThe Primary display shows recommendations as though you have at least |cFFFFD100%d|r targets (even if fewer are detected).\n\n" .. "The number of targets is set in your specialization's options."],
                                                self.DB.profile.specs[Status.specID].aoe or 3
                                            )
                                        end,
                                        width = "full",
                                        order = 5,
                                    },

                                    aoeIndent = {
                                        type = "description",
                                        name = "",
                                        width = 0.15,
                                        order = 5.1,
                                    },

                                    aoeDesc = {
                                        type = "description",
                                        name = function()
                                            return format(
                                                L["%s Uses Primary Display\n" .. "%s Recommendations based on at least |cFFFFD100%d|r Targets\n"],
                                                Bullet,
                                                Bullet,
                                                self.DB.profile.specs[Status.specID].aoe or 3
                                            )
                                        end,
                                        fontSize = "medium",
                                        width = 2.85,
                                        order = 5.2,
                                    },

                                    dual = {
                                        type = "toggle",
                                        name = L["Dual"],
                                        desc = function()
                                            return format(
                                                L["If checked, the Display Mode toggle can select Dual mode.\n\nThe Primary display shows single-target recommendations and the AOE display shows recommendations for |cFFFFD100%d|r or more targets (even if fewer are detected).\n\n" .. "The number of AOE targets is set in your specialization's options."],
                                                self.DB.profile.specs[Status.specID].aoe or 3
                                            )
                                        end,
                                        width = "full",
                                        order = 6,
                                    },

                                    dualIndent = {
                                        type = "description",
                                        name = "",
                                        width = 0.15,
                                        order = 6.1,
                                    },

                                    dualDesc = {
                                        type = "description",
                                        name = function()
                                            return format(
                                                L["%s Uses Two Displays: Primary and AOE\n" .. "%s Primary Display's Recommendations based on 1 Target\n" .. "%s AOE Display's Recommendations based on at least |cFFFFD100%d|r Targets\n" .. "%s Useful for Ranged Specializations using Damage-Based Target Detection\n"],
                                                Bullet,
                                                Bullet,
                                                Bullet,
                                                self.DB.profile.specs[Status.specID].aoe or 3,
                                                Bullet
                                            )
                                        end,
                                        fontSize = "medium",
                                        width = 2.85,
                                        order = 6.2,
                                    },

                                    reactive = {
                                        type = "toggle",
                                        name = L["Reactive Dual Display"],
                                        desc = function()
                                            return format(
                                                L["If checked, the Display Mode toggle can select Reactive mode.\n\nThe Primary display shows single-target recommendations, while the AOE display remains hidden until/unless |cFFFFD100%d|r or more targets are detected."],
                                                self.DB.profile.specs[Status.specID].aoe or 3
                                            )
                                        end,
                                        width = "full",
                                        order = 7,
                                    },

                                    reactiveIndent = {
                                        type = "description",
                                        name = "",
                                        width = 0.15,
                                        order = 7.1,
                                    },

                                    reactiveDesc = {
                                        type = "description",
                                        name = function()
                                            return format(
                                                L["%s Uses Two Displays: Primary and AOE\n" .. "%s Primary Display's Recommendations based on 1 Target\n" .. "%s AOE Display Shown when |cFFFFD100%d|r+ Targets Detected"],
                                                Bullet,
                                                Bullet,
                                                Bullet,
                                                self.DB.profile.specs[Status.specID].aoe or 3
                                            )
                                        end,
                                        fontSize = "medium",
                                        width = 2.85,
                                        order = 7.2,
                                    },
                                },
                            },
                        },
                    },

                    troubleshooting = {
                        type = "group",
                        name = L["Troubleshooting"],
                        desc = L["These keybindings help provide critical information when troubleshooting or reporting issues."],
                        order = 20,
                        args = {
                            pause = {
                                type = "group",
                                name = "",
                                inline = true,
                                order = 1,
                                args = {
                                    key = {
                                        type = "keybinding",
                                        name = function()
                                            return Hekili.Pause and L["Unpause"] or L["Pause"]
                                        end,
                                        desc = L["Set a key to pause processing of your action lists. Your current display(s) will freeze, " .. "and you can mouseover each icon to see information about the displayed action.\n\n" .. "This will also create a Snapshot that can be used for troubleshooting and error reporting."],
                                        order = 1,
                                    },
                                    value = {
                                        type = "toggle",
                                        name = L["Pause"],
                                        order = 2,
                                    },
                                },
                            },

                            snapshot = {
                                type = "group",
                                name = "",
                                inline = true,
                                order = 2,
                                args = {
                                    key = {
                                        type = "keybinding",
                                        name = L["Snapshot"],
                                        desc = L["Set a key to make a snapshot (without pausing) that can be viewed on the Snapshots tab.  This can be useful information for testing and debugging."],
                                        order = 1,
                                    },
                                },
                            },
                        },
                    },

                    custom = {
                        type = "group",
                        name = L["Custom Toggles"],
                        desc = L["These toggles allow for the creation of custom keybindings to control specific abilities."],
                        order = 30,
                        args = {
                            custom1 = {
                                type = "group",
                                name = "",
                                inline = true,
                                order = 1,
                                args = {
                                    key = {
                                        type = "keybinding",
                                        name = L["Custom #1"],
                                        desc = L["Set a key to toggle your first custom set."],
                                        width = 1,
                                        order = 1,
                                    },

                                    value = {
                                        type = "toggle",
                                        name = L["Enable Custom #1"],
                                        desc = L["If checked, abilities linked to Custom #1 can be recommended."],
                                        width = 2,
                                        order = 2,
                                    },

                                    lb1 = {
                                        type = "description",
                                        name = "",
                                        width = "full",
                                        order = 2.1,
                                    },

                                    indent1 = {
                                        type = "description",
                                        name = "",
                                        width = 1,
                                        order = 2.2,
                                    },

                                    name = {
                                        type = "input",
                                        name = L["Custom #1 Name"],
                                        desc = L["Specify a descriptive name for this custom toggle."],
                                        width = 2,
                                        order = 3,
                                    },
                                },
                            },

                            custom2 = {
                                type = "group",
                                name = "",
                                inline = true,
                                order = 30.2,
                                args = {
                                    key = {
                                        type = "keybinding",
                                        name = L["Custom #2"],
                                        desc = L["Set a key to toggle your second custom set."],
                                        width = 1,
                                        order = 1,
                                    },

                                    value = {
                                        type = "toggle",
                                        name = L["Enable Custom #2"],
                                        desc = L["If checked, abilities linked to Custom #2 can be recommended."],
                                        width = 2,
                                        order = 2,
                                    },

                                    lb1 = {
                                        type = "description",
                                        name = "",
                                        width = "full",
                                        order = 2.1,
                                    },

                                    indent1 = {
                                        type = "description",
                                        name = "",
                                        width = 1,
                                        order = 2.2,
                                    },

                                    name = {
                                        type = "input",
                                        name = L["Custom #2 Name"],
                                        desc = L["Specify a descriptive name for this custom toggle."],
                                        width = 2,
                                        order = 3,
                                    },
                                },
                            },
                        },
                    },
                },
            }
    end
end

function Hekili:EmbedSkeletonOptions(db)
    db = db or self.Options
    if not db then
        return
    end

    db.args.skeleton = {
        type = "group",
        name = L["Skeleton"],
        order = 100,
        hidden = function()
            return not Hekili.Skeleton -- hide whole group until chat command sets this
        end,
        args = {
            spooky = {
                type = "input",
                name = L["Skeleton"],
                desc = L["A rough skeleton of your current spec, for development purposes only."],
                order = 1,
                get = function()
                    return Hekili.Skeleton or ""
                end,
                multiline = 25,
                width = "full",
            },
            regen = {
                type = "execute",
                name = L["Generate Skeleton"],
                order = 2,
                func = function()
                    Hekili:StopSkeletonListener()

                    local result = ns.SkeletonGen:Generate()
                    Hekili.Skeleton = result or "-- Failed to generate skeleton."

                    C_Timer.After(0.1, function()
                        LibStub("AceConfigRegistry-3.0"):NotifyChange("Hekili")
                    end)
                end,
            },
        },
    }
end

do
    local selectedError = nil
    local errList = {}

    function Hekili:EmbedErrorOptions(db)
        db = db or self.Options
        if not db then
            return
        end

        db.args.errors = {
            type = "group",
            name = L["Warnings"],
            order = 99,
            args = {
                errName = {
                    type = "select",
                    name = L["Warning Identifier"],
                    width = "full",
                    order = 1,

                    values = function()
                        wipe(errList)

                        for i, err in ipairs(self.ErrorKeys) do
                            local eInfo = self.ErrorDB[err]

                            errList[i] = "[" .. eInfo.last .. " (" .. eInfo.n .. "x)] " .. err
                        end

                        return errList
                    end,

                    get = function()
                        return selectedError
                    end,
                    set = function(info, val)
                        selectedError = val
                    end,
                },

                errorInfo = {
                    type = "input",
                    name = L["Warning Information"],
                    width = "full",
                    multiline = 10,
                    order = 2,

                    get = function()
                        if selectedError == nil then
                            return ""
                        end
                        return Hekili.ErrorKeys[selectedError]
                    end,

                    dialogControl = "HekiliCustomEditor",
                },
            },
            disabled = function()
                return #self.ErrorKeys == 0
            end,
        }
    end
end

do
    local Options = {
        name = "Hekili Forever " .. Hekili.Version, -- l10n: verbatim
        type = "group",
        handler = Hekili,
        get = "GetOption",
        set = "SetOption",
        childGroups = "tree",
        args = {
            general = {
                type = "group",
                name = L["General"],
                desc = L["Welcome to Hekili Forever; includes general information and essential links."],
                order = 10,
                childGroups = "tab",
                args = {
                    enabled = {
                        type = "toggle",
                        name = L["Enabled"],
                        desc = L["Enables or disables the addon."],
                        order = 1,
                    },

                    minimapIcon = {
                        type = "toggle",
                        name = L["Hide Minimap Icon"],
                        desc = L["If checked, the minimap icon will be hidden."],
                        order = 2,
                    },

                    monitorPerformance = {
                        type = "toggle",
                        name = BlizzBlue .. L["Monitor Performance"] .. "|r",
                        desc = L["If checked, the addon will track processing time and volume of events."],
                        order = 3,
                        hidden = true,
                    },

                    welcome = {
                        type = "description",
                        name = "",
                        fontSize = "medium",
                        image = "Interface\\AddOns\\Hekili\\Textures\\HekiliForever",
                        imageWidth = 96,
                        imageHeight = 96,
                        order = 5,
                        width = "full",
                    },

                    forkNotice = {
                        type = "description",
                        name = L["|cFF00CCFFHekili Forever|r is a fork of the original |cFFFFD100Hekili|r project, made with the " .. "explicit permission of its original author. It is based on the original work by Hekili and its " .. "maintainers, modified for WoW Forever by defzach from October 2026, and it is |cffff0000not|r " .. "the original project: please report problems on the Hekili Forever GitHub page below, never " .. "to the original Hekili authors.\n\n" .. "Hekili Forever is free software under the GNU General Public License version 3 or (at your " .. "option) any later version; the full text is in the LICENSE file in the addon folder.\n\n" .. "See the |cFFFFD100Snapshots (Troubleshooting)|r section for how to report a bug.\n\n"],
                        fontSize = "medium",
                        order = 6,
                        width = "full",
                    },

                    github = {
                        type = "input",
                        name = "GitHub", -- l10n: verbatim
                        desc = L["Find Hekili Forever updates on GitHub."],
                        order = 10,
                        get = function()
                            return "https://github.com/zmsl/hekili/releases"
                        end,
                        set = function() end,
                        width = "full",
                        dialogControl = "SFX-Info-URL",
                    },
                    curse = {
                        type = "input",
                        name = "CurseForge", -- l10n: verbatim
                        desc = L["Find Hekili Forever updates on CurseForge."],
                        order = 11,
                        get = function()
                            return "https://www.curseforge.com/wow/addons/hekili-forever"
                        end,
                        set = function() end,
                        width = "full",
                        dialogControl = "SFX-Info-URL",
                    },
                    updaterSpace = {
                        type = "description",
                        name = " ",
                        order = 14,
                        width = "full",
                    },

                    link = {
                        type = "input",
                        name = L["Report Issue"],
                        order = 20,
                        width = "full",
                        get = function()
                            return "https://github.com/zmsl/hekili/issues"
                        end,
                        set = function() end,
                        dialogControl = "SFX-Info-URL",
                    },
                    simulationcraft = {
                        type = "input",
                        name = L["APL Reference"],
                        order = 22,
                        get = function()
                            return "https://github.com/zmsl/hekili/wiki/APL-Expression-Reference"
                        end,
                        set = function() end,
                        width = "full",
                        dialogControl = "SFX-Info-URL",
                    },
                },
            },

            gettingStarted = {
                type = "group",
                name = L["Getting Started"],
                desc = L["This section serves as a quick tutorial and explanation of the addon."],
                order = 11,
                childGroups = "tab",
                args = {
                    gettingStarted_welcome_header = {
                        type = "header",
                        name = L["Welcome to Hekili Forever\n"],
                        order = 1,
                        width = "full",
                    },
                    gettingStarted_welcome_info = {
                        type = "description",
                        name = L["This section is a quick overview of the addon basics. At the end, you will also find answers to a few of the most common questions we get on GitHub. \n\n" .. "|cFF00CCFFTaking a couple minutes to read it is highly encouraged to improve your experience!|r\n\n"],
                        order = 1.1,
                        fontSize = "medium",
                        width = "full",
                    },
                    gettingStarted_toggles = {
                        type = "group",
                        name = L["How To Use Toggles"],
                        order = 2,
                        width = "full",
                        args = {
                            gettingStarted_toggles_info = {
                                type = "description",
                                name = L["The addon has several |cFFFFD100Toggles|r available that help you control the type of recommendations you receive while in combat, which can be toggled via hotkeys.  See the |cFFFFD100Toggles|r section for specifics.\n\n" .. "|cFFFFD100Damage Cooldowns|r:  Your major DPS cooldowns are assigned to the |cFF00CCFFCooldowns|r toggle.  This allows you to enable/disable these abilities in combat by using a keybind, which can prevent the addon from recommending your important cooldowns in some undesireable scenarios such as: \n" .. "• At the end of a dungeon pack\n" .. "• During a raid boss invulnerability phase, or right before a bonus damage phase\n\n" .. "You can add/remove abilities from " .. "these toggles in the |cFFFFD100Abilities|r or |cFFFFD100Gear and Items|r sections. \n\n|cFF00CCFFLearning to use the Cooldowns toggle while playing can greatly increase your dps!|r\n\n"],
                                order = 2.1,
                                fontSize = "medium",
                                width = "full",
                            },
                        },
                    },
                    gettingStarted_displays = {
                        type = "group",
                        name = L["Setting up your displays"],
                        order = 3,
                        args = {
                            gettingStarted_displays_info = {
                                type = "description",
                                name = format(
                                    L["|cFFFFD100Displays|r are where Hekili Forever shows you the recommended spells and items to cast, with the |cFF00CCFFPrimary|r display being your DPS priority. When this options window is open, all displays are visible.\n" .. "\n|cFFFFD100Displays|r can be moved by:\n" .. "• Clicking and Dragging them\n" .. "  - You can move this window out of the way by clicking the |cFFFFD100Hekili Forever %s |rtitle at the very top and dragging it out of the way.\n" .. "  - Or, you can type |cFFFFD100/hek move|r to allow displays to be moved, but without opening the options. Type it again to lock the displays.\n" .. "• Setting precise X/Y positioning in the |cFFFFD100Displays|r section, on each display's |cFFFFD100Icon|r tab.\n\n" .. "By default, the addon uses |cFFFFD100Automatic|r Mode, which decides whether to do a |cFF00CCFFSingle-Target|r or |cFF00CCFFAoE (Multi-Target)|r rotation based on the number of targets detected. You can enable other types of displays in the |cFFFFD100Toggles|r > |cFFFFD100Display Control|r section." .. " There are also other types of displays you can use, with options to display them separately from your |cFF00CCFFPrimary|r display.\n" .. "\nAdditional Displays:\n• |cFF00CCFFCooldowns|r\n" .. "• |cFF00CCFFInterrupts|r\n" .. "• |cFF00CCFFDefensives|r\n\n"],
                                    Hekili.Version
                                ),
                                order = 3.1,
                                fontSize = "medium",
                                width = "full",
                            },
                        },
                    },
                    gettingStarted_faqs = {
                        type = "group",
                        name = L["Common questions and problems"],
                        order = 4,
                        width = "full",
                        args = {
                            gettingStarted_toggles_info = {
                                type = "description",
                                name = L["Top 3 questions/problems\n\n" .. "1. My keybinds aren't showing up right\n- |cFF00CCFFThis can happen with macros or stealth bars sometimes. You can manually tell the addon what keybind to use in the|r |cFFFFD100Abilities|r |cFF00CCFFsection. Find the spell from the dropdown and use the|r |cFFFFD100Override Keybind|r |cFF00CCFFbox. Same can be done with trinkets under|r |cFFFFD100Gear and Items|r.\n\n" .. "2. I don't recognize this spell! What is it?\n- |cFF00CCFFIt's probably a trinket. You can press |cFFFFD100alt-shift-p|r to pause the addon and hover over the icon to see what it is!|r\n\n" .. "3. How do I disable a certain ability or trinket?\n- |cFF00CCFFHead over to |cFFFFD100Abilities|r or |cFFFFD100Gear and Items|r, find it in the dropdown list, and disable it.\n\n|r" .. "\nI made it to the bottom but I still have an issue!\n- |cFF00CCFFHead on over to|r |cFFFFD100Snapshots (Troubleshooting)|r |cFF00CCFFfor more detailed instructions."],
                                order = 4.1,
                                fontSize = "medium",
                                width = "full",
                            },
                        },
                    },
                },
            },

            abilities = {
                type = "group",
                name = L["Abilities"],
                desc = L["Edit specific abilities, such as disabling, assigning to a toggle, overriding the keybind text or icon and more."],
                order = 80,
                childGroups = "select",
                args = {
                    spec = {
                        type = "select",
                        name = L["Specialization"],
                        desc = L["These options apply to your selected specialization."],
                        order = 0.1,
                        width = "full",
                        set = SetCurrentSpec,
                        get = GetCurrentSpec,
                        values = GetCurrentSpecList,
                    },
                },
                plugins = {
                    actions = {},
                },
            },

            items = {
                type = "group",
                name = L["Gear and Items"],
                desc = L["Edit specific items, such as disabling, assigning to a toggle, overriding the keybind text and more."],
                order = 81,
                childGroups = "select",
                args = {
                    spec = {
                        type = "select",
                        name = L["Specialization"],
                        desc = L["These options apply to your selected specialization."],
                        order = 0.1,
                        width = 1.49,
                        set = SetCurrentSpec,
                        get = GetCurrentSpec,
                        values = GetCurrentSpecList,
                    },
                    disable_items = {
                        type = "toggle",
                        name = L["Disable Gear and Items"],
                        desc = function()
                            return format(
                                L["If checked, no equipped trinkets, weapons, or armor with |cFF00FF00Use:|r effects will be recommended for |cFFFFD100%s|r, " .. "regardless of any other options selected below."],
                                (
                                    GetCurrentSpec() and GetCurrentSpecList()[GetCurrentSpec()]
                                    or L["this specialization"]
                                )
                            )
                        end,
                        order = 0.2,
                        width = 1.49,
                        get = function()
                            local spec = GetCurrentSpec()
                            return Hekili.DB.profile.specs[spec].disable_items or false
                        end,
                        set = function(info, val)
                            local spec = GetCurrentSpec()
                            Hekili.DB.profile.specs[spec].disable_items = val
                        end,
                    },
                },
                plugins = {
                    equipment = {},
                },
            },

            -- (cdm-panel) The Cooldown Manager panel: the cards come from Hekili:EmbedCdmOptions
            cdm = {
                type = "group",
                name = L["Cooldown Manager"],
                order = 82,
                args = {
                    intro = {
                        type = "description",
                        name = L["Hekili reads the Cooldown Manager to see when your buffs and debuffs are up. Turn a switch off and Hekili ignores that aura's items there. |cffffd100Gold|r: on a bar. |cff808080Grey|r: not on a bar; its switch applies when you add it."],
                        fontSize = "medium",
                        order = 1,
                        width = "full",
                    },
                    state = { -- not available, or turned off (Hekili:EmbedCdmOptions)
                        type = "description",
                        name = "",
                        fontSize = "medium",
                        order = 2,
                        width = "full",
                        hidden = function(info)
                            return info.option.name == ""
                        end,
                    },
                    managed = { -- the managed layout's controls, boxed together (no title)
                        type = "group",
                        inline = true,
                        name = "",
                        order = 2.5,
                        args = {
                            about = {
                                type = "description",
                                name = L["Hekili tracks your buffs, debuffs and their stacks through the Cooldown Manager. Let Hekili set it up for you for more accurate recommendations; allowing Hekili to manage your cooldown manager will hide its icons, and you can switch back any time."],
                                fontSize = "medium",
                                order = 1,
                                width = "full",
                            },
                            layout = { -- (lane C5) the managed layout's mode, or the last refusal
                                type = "description",
                                name = function()
                                    return ns.CdmPanel.ModeText()
                                end,
                                fontSize = "medium",
                                order = 2,
                                width = "full",
                                hidden = function()
                                    return ns.CdmPanel.ModeText() == ""
                                end,
                            },
                            arrange = {
                                type = "execute",
                                name = function()
                                    return ns.CdmPanel.ArrangeName()
                                end,
                                desc = L['Adds a layout "Hekili" that shows every aura Hekili reads, and hides the Cooldown Manager\'s icons and bars. Your own layout is saved first.'],
                                order = 3,
                                width = "full",
                                confirm = function()
                                    if ns.CdmLayout.Holds(ns.CdmPanel.Store()) then
                                        return false
                                    end
                                    return L['Let Hekili arrange the Cooldown Manager?\n\nA new layout "Hekili" (1 of your 5 layout slots) shows every aura Hekili reads. The Cooldown Manager\'s icons and bars become invisible. Your current layout is saved first: Restore puts it back exactly. A reload is needed to finish. Not available in combat.']
                                end,
                                func = function()
                                    ns.CdmPanel.Act("Manage")
                                end,
                                hidden = function()
                                    return ns.CdmPanel.ArrangeHidden()
                                end,
                                disabled = function()
                                    return InCombatLockdown()
                                end,
                            },
                            reload = { -- ReloadUI straight from the click (proven, L1608); a delayed one is blocked
                                type = "execute",
                                name = L["Reload now"],
                                order = 4,
                                width = "full",
                                func = function()
                                    ReloadUI()
                                end,
                                hidden = function()
                                    return not ns.CdmLayout.Pending()
                                end,
                                disabled = function()
                                    return InCombatLockdown()
                                end,
                            },
                            restore = {
                                type = "execute",
                                name = function()
                                    local _, what = ns.CdmLayout.Pending()
                                    return what == "manage" and L["Undo"] or L["Restore my Cooldown Manager"]
                                end,
                                desc = L["Puts your own Cooldown Manager layout back: exactly as it was when nothing else changed, else only the Hekili layout is removed."],
                                order = 5,
                                width = "full",
                                func = function()
                                    ns.CdmPanel.Act("Restore")
                                end,
                                hidden = function()
                                    local st = ns.CdmPanel.Store()
                                    return not (type(st) == "table" and st.orig ~= nil)
                                end,
                                disabled = function()
                                    return InCombatLockdown()
                                end,
                            },
                        },
                    },
                    combat = {
                        type = "description",
                        name = L["Changes apply after combat."],
                        fontSize = "medium",
                        order = 3,
                        width = "full",
                        hidden = function()
                            return not InCombatLockdown()
                        end,
                    },
                    reset = {
                        type = "execute",
                        name = L["Reset"],
                        order = 4,
                        width = 0.8,
                        func = function()
                            local spec = Status.specID and Hekili.DB.profile.specs[Status.specID]
                            if type(spec) == "table" then
                                spec.cdm = nil
                            end
                            Hekili:CdmSwitchChanged()
                        end,
                    },
                    items = { -- one grid, no heading (the game's Cooldown Settings groups them in one place)
                        type = "group",
                        inline = true,
                        name = "",
                        order = 10,
                        args = {},
                        -- `hidden` is inherited: it also runs for each card (info.option = the card, no args)
                        hidden = function(info)
                            local a = info.option.args
                            return a ~= nil and next(a) == nil
                        end,
                    },
                },
            },

            snapshots = {
                type = "group",
                name = L["Snapshots (Troubleshooting)"],
                desc = L["Learn how to report an issue with the addon, such as incorrect recommendations or bugs."],
                order = 86,
                childGroups = "tab",
                args = {
                    prefHeader = {
                        type = "header",
                        name = L["Snapshots"],
                        order = 1,
                        width = "full",
                    },
                    SnapID = {
                        type = "select",
                        name = L["Select a Snapshot"],
                        desc = L["Select a Snapshot to export."],
                        values = function(info)
                            if #ns.snapshots == 0 then
                                snapshots.snaps[0] = L["No snapshots have been generated."]
                            else
                                snapshots.snaps[0] = nil
                                for i, snapshot in ipairs(ns.snapshots) do
                                    snapshots.snaps[i] = "|cFFFFD100" .. i .. ".|r " .. snapshot.header
                                end
                            end

                            return snapshots.snaps
                        end,
                        set = function(info, val)
                            snapshots.selected = val
                        end,
                        get = function(info)
                            return snapshots.selected
                        end,
                        order = 3,
                        width = "full",
                        disabled = function()
                            return #ns.snapshots == 0
                        end,
                    },
                    screenshot = {
                        type = "toggle",
                        name = L["Take Screenshot"],
                        desc = L["If checked, the addon will take a screenshot when you manually create a snapshot.\n\n" .. "Submitting both with your issue tickets will provide useful information for investigation purposes."],
                        order = 2.1,
                        width = "normal",
                    },
                    issueReporting_snapshot = {
                        type = "group",
                        name = L["What is a snapshot?"],
                        order = 4,
                        args = {
                            issueReporting_snapshot_what = {
                                type = "description",
                                name = function()
                                    return format(
                                        L["Snapshots are logs of the addon's decision-making process for a set of recommendations.  If you have questions about -- or disagree with -- the addon's recommendations, " .. "reviewing a snapshot can help identify what factors led to the specific recommendations that you saw.\n\n" .. "Snapshots only capture a specific point in time, and explain the current recommendation as well as all future recommendations based on icons shown. So if you show 3 icons in the addon, the snapshot will explain the current recommendation and the next 2." .. "\n\nYou can also freeze the addon's recommendations using the |cffffd100Pause|r binding ( |cffffd100%s|r ).  Doing so will freeze the addon's recommendations, allowing you to mouseover the display " .. "and see which conditions were met to display those recommendations.  Press Pause again to unfreeze the addon.\n\n"],
                                        (Hekili.DB.profile.toggles.pause.key or L["NOT BOUND"])
                                    )
                                end,
                                order = 4,
                                width = "full",
                                fontSize = "medium",
                            },
                        },
                    },

                    issueReporting_snapshot_how = {
                        type = "group",
                        name = L["How do I get one?"],
                        order = 5,
                        args = {
                            issueReporting_snapshot_how_info = {
                                type = "description",
                                name = function()
                                    return format(
                                        L["|cFFFFD100When should I do it|r\n" .. 'You should generate the snapshot when the issue is actively happening. If you look at the recommendations and think "this seems wrong", that\'s when you should do it. Most of the time, issues can be recreated on an enemy in the open world.' .. "\n\nFor example, if the issue usually happens 20 seconds into your rotation, then an out-of-combat prepull snapshot isn't going to help the Dev or other community members diagnose and fix the issue." .. "\n\n|cFFFFD100How do I do it|r\n" .. "You can generate a snapshot one of 2 ways:\n" .. "• Pressing the snapshot keybind: |cffffd100%s|r" .. "\n• Pressing the pause keybind: |cffffd100%s|r" .. "\n\n|cFFFFD100Okay I made one, where is it?|r\n" .. "The snapshot can be retrieved by picking it from dropdown list near the top of this window, then copying it from the textbox that appears. Be sure to press |cFFFFD100Ctrl + A|r before copying it so that you get the entire thing. It should be very, very long."],
                                        (Hekili.DB.profile.toggles.snapshot.key or L["NOT BOUND"]),
                                        (Hekili.DB.profile.toggles.pause.key or L["NOT BOUND"])
                                    )
                                end,
                                order = 4.1,
                                fontSize = "medium",
                                width = "full",
                            },
                        },
                    },
                    issueReporting_snapshot_next = {
                        type = "group",
                        name = L["How to Submit"],
                        order = 6,
                        args = {
                            issueReporting_snapshot_next_info = {
                                type = "description",
                                name = L["With the Snapshot Data copied to your clipboard, navigate to Pastebin."],
                                fontSize = "medium",
                                order = 1,
                                width = "full",
                            },
                            issueReporting_snapshot_next_info_2 = {
                                type = "input",
                                name = "Pastebin", -- l10n: verbatim
                                dialogControl = "SFX-Info-URL",
                                get = function()
                                    return "https://pastebin.org/"
                                end,
                                set = function() end,
                                order = 2,
                                width = "full",
                            },
                            issueReporting_snapshot_next_info_3 = {
                                type = "description",
                                name = L["Paste the Snapshot Data in the large textbox ( |cFFFFD100CTRL+V|r ), then click |cFFFFD100Create New Paste|r.\n\n" .. "Copy the link address from your browser and provide it in a GitHub issue report on the Hekili Forever page."],
                                fontSize = "medium",
                                order = 3,
                                width = "full",
                            },
                            issueReporting_snapshot_next_info_5 = {
                                type = "input",
                                name = L["GitHub Issues"],
                                dialogControl = "SFX-Info-URL",
                                get = function()
                                    return "https://github.com/zmsl/hekili/issues"
                                end,
                                set = function() end,
                                order = 2,
                                width = "full",
                            },
                        },
                    },
                    Snapshot = {
                        type = "input",
                        name = L["Snapshot Data"],
                        desc = L["Click here and press CTRL+A, CTRL+C to copy the snapshot.\n\nPaste in a text editor to review or upload to Pastebin to support an issue ticket."],
                        order = 20,
                        get = function(info)
                            if snapshots.selected == 0 then
                                return ""
                            end
                            return ns.snapshots[snapshots.selected].log
                        end,
                        set = function() end,
                        width = "full",
                        hidden = function()
                            return snapshots.selected == 0 or #ns.snapshots == 0
                        end,
                    },

                    SnapshotInstructions = {
                        type = "description",
                        name = L["|cFF00CCFFClick the textbox above and press |cFFFFD100CTRL+A|r to select ALL text and |cFFFFD100CTRL+C|r to copy it to the clipboard.\n\n" .. "When pasted to a text file or Pastebin.org, the snapshot should be hundreds or thousands of lines long."],
                        order = 30,
                        width = "full",
                        fontSize = "medium",
                        hidden = function()
                            return snapshots.selected == 0 or #ns.snapshots == 0
                        end,
                    },
                },
            },
        },
    }

    function Hekili:GetOptions()
        self:EmbedToggleOptions(Options)

        self:EmbedSkeletonOptions(Options)

        self:EmbedErrorOptions(Options)

        Hekili.OptionsReady = false

        return Options
    end
end

function Hekili:TotalRefresh(noOptions)
    if Hekili.PLAYER_ENTERING_WORLD then
        self:SpecializationChanged()
        self:RestoreDefaults()
    end

    callHook("onInitialize")

    for specID, spec in pairs(Registry.Specs()) do
        if specID > 0 then
            local options = self.DB.profile.specs[specID]

            for k, v in pairs(spec.options) do
                if rawget(options, k) == nil then
                    options[k] = v
                end
            end
        end
    end

    self:RunOneTimeFixes()

    if Hekili.OptionsReady then
        if Hekili.Config then
            self:RefreshOptions()
            ACD:SelectGroup("Hekili", "profiles")
        else
            Hekili.OptionsReady = false
        end
    end

    self:BuildUI()
    self:OverrideBinds()

    if WeakAuras and WeakAuras.ScanEvents then
        for name in pairs(Hekili.DB.profile.toggles) do
            local value = self:GetToggleState(name) -- snapshot (a keybinding, no state) has none: not sent
            if value ~= nil then
                WeakAuras.ScanEvents("HEKILI_TOGGLE", name, value)
            end
        end
    end

    if ns.UI.Minimap then
        ns.UI.Minimap:RefreshDataText()
    end
end

function Hekili:RefreshOptions()
    if not self.Options then
        return
    end

    self:EmbedDisplayOptions()
    self:EmbedSpecOptions() -- first: the priorities' nodes go under the spec nodes
    self:EmbedPackOptions()
    self:EmbedAbilityOptions()
    self:EmbedItemOptions()

    Hekili.OptionsReady = true

    -- Until I feel like making this better at managing memory.
    collectgarbage()
end

function Hekili:GetOption(info, input)
    local category, depth, option = info[1], #info, info[#info]
    local profile = Hekili.DB.profile

    if category == "general" then
        return profile[option]
    elseif category == "bindings" then
        if option:match("TOGGLE") or option == "HEKILI_SNAPSHOT" then
            return select(1, GetBindingKey(option))
        elseif option == "Pause" then
            return self.Pause
        else
            return profile[option]
        end
    elseif category == "displays" then
        -- This is a generic display option/function.
        if depth == 2 then
            return nil

            -- This is a display (or a hook).
        else
            local dispKey, dispID = info[2], tonumber(match(info[2], "^D(%d+)"))
            local hookKey, hookID = info[3], tonumber(match(info[3] or "", "^P(%d+)"))
            local display = profile.displays[dispID]

            -- This is a specific display's settings.
            if depth == 3 or not hookID then
                if option == "x" or option == "y" then
                    return tostring(display[option])
                elseif option == "spellFlashColor" or option == "iconBorderColor" then
                    if type(display[option]) ~= "table" then
                        display[option] = { r = 1, g = 1, b = 1, a = 1 }
                    end
                    return display[option].r, display[option].g, display[option].b, display[option].a
                elseif option == "Copy To" or option == "Import" then
                    return nil
                else
                    return display[option]
                end

                -- This is a priority hook.
            else
                local hook = display.Queues[hookID]

                if option == "Move" then
                    return hookID
                else
                    return hook[option]
                end
            end
        end
    elseif category == "actionLists" then
        -- This is a general action list option.
        if depth == 2 then
            return nil
        else
            local listKey, listID = info[2], tonumber(match(info[2], "^L(%d+)"))
            local actKey, actID = info[3], tonumber(match(info[3], "^A(%d+)"))
            local list = listID and profile.actionLists[listID]

            -- This is a specific action list.
            if depth == 3 or not actID then
                return list[option]

                -- This is a specific action.
            elseif listID and actID then
                local action = list.Actions[actID]

                if option == "ConsumableArgs" then
                    option = "Args"
                end

                if option == "Move" then
                    return actID
                else
                    return action[option]
                end
            end
        end
    elseif category == "snapshots" then
        return profile[option]
    end

    ns.Error("GetOption() - should never see.")
end

function Hekili:SetOption(info, input, ...)
    local category, depth, option = info[1], #info, info[#info]
    local Rebuild, RebuildUI, RebuildScripts, RebuildOptions, RebuildCache, Select
    local profile = Hekili.DB.profile

    if category == "general" then
        -- We'll preset the option here; works for most options.
        profile[option] = input
        Hekili.Engine.Configure(profile) -- the engine copies its scalars (enabled)

        if option == "enabled" then
            if input then
                self:Enable()
                ACD:SelectGroup("Hekili", "general")
            else
                self:Disable()
            end

            self:UpdateDisplayVisibility()

            return
        elseif option == "minimapIcon" then
            profile.iconStore.hide = input
            if input then
                LDBIcon:Hide("Hekili")
            else
                LDBIcon:Show("Hekili")
            end
        end

        -- General options do not need add'l handling.
        return
    elseif category == "snapshots" then
        profile[option] = input
        Hekili.Engine.Configure(profile) -- the engine copies its scalars (enabled, screenshot)
    end

    if Rebuild then
        ns.refreshOptions()
        ns.loadScripts()
        QueueRebuildUI()
    else
        if RebuildOptions then
            ns.refreshOptions()
        end
        if RebuildScripts then
            ns.loadScripts()
        end
        if RebuildCache and not RebuildUI then
            self:UpdateDisplayVisibility()
        end
        if RebuildUI then
            QueueRebuildUI()
        end
    end

    if ns.UI.Minimap then
        ns.UI.Minimap:RefreshDataText()
    end

    if Select then
        ACD:SelectGroup("Hekili", category, info[2], Select)
    end
end

-- Import/Export Strings
local LibDeflate = LibStub:GetLibrary("LibDeflate")
local ldConfig = { level = 5 }

local Serializer = LibStub:GetLibrary("AceSerializer-3.0")

TableToString = function(inTable, forChat)
    local serialized = Serializer:Serialize(inTable)
    local compressed = LibDeflate:CompressDeflate(serialized, ldConfig)

    return format(
        "Hekili:%s",
        forChat and (LibDeflate:EncodeForPrint(compressed)) or (LibDeflate:EncodeForWoWAddonChannel(compressed))
    )
end

StringToTable = function(inString, fromChat)
    -- the pre-2019 unprefixed (LibCompress) format is no longer read
    if inString:sub(1, 7) ~= "Hekili:" then
        return L["Unable to decode."]
    end
    inString = inString:sub(8)

    local decoded = fromChat and LibDeflate:DecodeForPrint(inString) or LibDeflate:DecodeForWoWAddonChannel(inString)
    if not decoded then
        return L["Unable to decode."]
    end

    local decompressed = LibDeflate:DecompressDeflate(decoded)
    if not decompressed then
        return L["Unable to decompress decoded string."]
    end

    local success, deserialized = Serializer:Deserialize(decompressed)
    if not success then
        return format(L["Unable to deserialized decompressed string: %s"], deserialized)
    end

    return deserialized
end

SerializeActionPack = function(name)
    local pack = rawget(Hekili.DB.profile.packs, name)
    if not pack then
        return
    end

    local serial = {
        type = "package",
        name = name,
        date = tonumber(date("%Y%m%d.%H%M%S")),
        payload = tableCopy(pack),
    }

    serial.payload.builtIn = false
    serial.payload.spec = Registry.SpecShareKey(pack.spec) or pack.spec

    return TableToString(serial, true)
end
Hekili.SerializeActionPack = SerializeActionPack

DeserializeActionPack = function(str)
    local serial = StringToTable(str, true)

    if type(serial) ~= "table" or serial.type ~= "package" or type(serial.payload) ~= "table" then
        -- StringToTable's failure is its message
        return nil, type(serial) == "string" and serial or L["Unable to restore Priority from the provided string."]
    end

    serial.payload.builtIn = false
    serial.payload.spec = Registry.SpecFromShare(serial.payload.spec)

    return serial
end
Hekili.DeserializeActionPack = DeserializeActionPack

-- (1.2.0 presets, L2328) Spec `id`'s preset `name` as a string (the priorities' encoding); nil when there is none.
function Hekili.SerializePreset(id, name)
    local p = ns.FindPreset(id, name)
    if not p then
        return
    end
    return TableToString({
        type = "preset",
        name = name,
        spec = Registry.SpecShareKey(id) or id,
        payload = {
            settings = tableCopy(p.settings or {}),
            packSettings = tableCopy(p.packSettings or {}),
            potion = p.potion,
            store = p.store or #Hekili.Engine.STORE_STEPS,
        },
    }, true)
end

--- A preset string for spec `id`: its name and payload, or nil and why not (not a preset, another spec's).
function Hekili.DeserializePreset(str, id)
    local serial = StringToTable(type(str) == "string" and str or "", true)
    if type(serial) ~= "table" or serial.type ~= "preset" or type(serial.payload) ~= "table" then
        return nil, type(serial) == "string" and serial or L["This is not a preset."]
    end
    -- the share key as written (no legacy-id mapping: a preset belongs to exactly one specialization)
    if serial.spec ~= (Registry.SpecShareKey(id) or id) then
        return nil, L["This preset is for another specialization."]
    end
    return type(serial.name) == "string" and serial.name or "", serial.payload
end

SerializeStyle = function(...)
    local serial = {
        type = "style",
        date = tonumber(date("%Y%m%d.%H%M%S")),
        payload = {},
    }

    local hasPayload = false

    for i = 1, select("#", ...) do
        local dispName = select(i, ...)
        local display = rawget(Hekili.DB.profile.displays, dispName)

        if not display then
            return format(L["Attempted to serialize an invalid display (%s)"], dispName)
        end

        serial.payload[dispName] = tableCopy(display)
        hasPayload = true
    end

    if not hasPayload then
        return L["No displays selected to export."]
    end
    return TableToString(serial, true)
end

DeserializeStyle = function(str)
    local serial = StringToTable(str, true)

    if type(serial) ~= "table" or serial.type ~= "style" or type(serial.payload) ~= "table" then
        return nil, type(serial) == "string" and serial or L["Unable to restore Style from the provided string."]
    end

    return serial.payload
end

-- End Import/Export Strings

local Sanitize

-- Begin APL Parsing
do
    local ignore_actions = {
        snapshot_stats = 1,
        flask = 1,
        food = 1,
        augmentation = 1,
    }

    local expressions = {
        { "stealthed", "stealthed.rogue" },
        { "rtb_buffs%.normal", "rtb_buffs_normal" },
        { "rtb_buffs%.min_remains", "rtb_buffs_min_remains" },
        { "rtb_buffs%.max_remains", "rtb_buffs_max_remains" },
        { "rtb_buffs%.shorter", "rtb_buffs_shorter" },
        { "rtb_buffs%.longer", "rtb_buffs_longer" },
        { "rtb_buffs%.will_lose%.([%w_]+)", "rtb_buffs_will_lose_buff.%1" },
        { "rtb_buffs%.will_lose", "rtb_buffs_will_lose" },
        { "rtb_buffs%.total", "rtb_buffs" },
        { "buff.supercharge_(%d).up", "supercharge_%1" },
        { "hyperthread_wristwraps%.([%w_]+)%.first_remains", "hyperthread_wristwraps.first_remains.%1" },
        { "hyperthread_wristwraps%.([%w_]+)%.count", "hyperthread_wristwraps.%1" },
        { "cooldown", "action_cooldown" },
        { "toggle%.essences", "toggle.minor_cooldowns" },
        { "talent%.([%w_]+)", "talent.%1.enabled", true },
        { "rune_word%.([%w_]+)", "buff.rune_word_%1.up" },
        { "rune_word%.([%w_]+)%.enabled", "buff.rune_word_%1.up" },
        { "soul_shard%.deficit", "soul_shard_deficit" },
        { "pet.[%w_]+%.([%w_]+)%.([%w%._]+)", "%1.%2" },
        { "target%.1%.time_to_die", "time_to_die" },
        { "time_to_pct_(%d+)%.remains", "time_to_pct_%1" },
        { "trinket%.(%d)%.([%w%._]+)", "trinket.t%1.%2" },
        { "trinket%.([%w_]+)%.cooldown", "trinket.%1.cooldown.duration" },
        { "trinket%.([%w_]+)%.buff%.a?n?y?%.?duration", "trinket.%1.buff_duration" },
        { "trinket%.([%w_]+)%.has_buff%.([%w_]+)", "trinket.%1.has_use_buff" },
        { "trinket%.([%w_]+)%.has_use_buff%.([%w_]+)", "trinket.%1.has_use_buff" },
        { "min:([%w_]+)", "%1" },
        { "position_back", "true" },
        { "max:(%w_]+)", "%1" },
        { "incanters_flow_time_to%.(%d+)", "incanters_flow_time_to_%.%1.any" },
        { "exsanguinated%.([%w_]+)", "debuff.%1.exsanguinated" },
        { "time_to_sht%.(%d+)%.plus", "time_to_sht_plus.%1" },
        { "target", "target.unit" },
        { "player", "player.unit" },
        { "gcd", "gcd.max" },
        { "howl_summon%.([%w_]+)%.([%w_]+)", "howl_summon.%1_%2" },

        {
            "equipped%.(%d+)",
            nil,
            function(item)
                item = tonumber(item)

                if not item then
                    return "equipped.none"
                end

                if Registry.Abilities()[item] then
                    return "equipped." .. (Registry.Abilities()[item].key or "none")
                end

                return "equipped[" .. item .. "]"
            end,
        },

        {
            "trinket%.([%w_]+)%.cooldown%.([%w_]+)",
            nil,
            function(trinket, token)
                if Registry.Abilities()[trinket] then
                    return "cooldown." .. trinket .. "." .. token
                end

                return "trinket." .. trinket .. ".cooldown." .. token
            end,
        },
    }

    local operations = {
        { "==+", "=" }, -- a longer run too, as the compiler reads it (`!===` is `!=`)
        { "%%", "/" },
        { "//", "%%" },
    }

    function Hekili:AddSanitizeExpr(from, to, func)
        insert(expressions, { from, to, func })
    end

    function Hekili:AddSanitizeOper(from, to)
        insert(operations, { from, to })
    end

    Sanitize = function(segment, i, line, warnings)
        if i == nil then
            return
        end

        local times, pre = 0, nil

        -- A space beside an operator or a bracket goes (SpaceOut sets its own); one between two words stays (`a and b`).
        i = ns.Apl.JoinPipes(i)
        i = i:gsub("() +()", function(from, to)
            return i:find("^[%w%._]", from - 1) and i:find("^[%w%._]", to) and " " or ""
        end)

        -- Every name and number through the SimC names; what stands between them stays.
        local output = i:gsub("[%w%._]+", function(token)
            pre = token
            for _, subs in ipairs(expressions) do
                local ignore = type(subs[3]) == "boolean" and subs[3]
                if subs[2] then
                    times = 0
                    local s1, s2, s3, s4, s5 = token:match("^" .. subs[1] .. "$")
                    if s1 then
                        token = subs[2]
                        token, times = token:gsub("%%1", s1)

                        if s2 then
                            token = token:gsub("%%2", s2)
                        end
                        if s3 then
                            token = token:gsub("%%3", s3)
                        end
                        if s4 then
                            token = token:gsub("%%4", s4)
                        end
                        if s5 then
                            token = token:gsub("%%5", s5)
                        end

                        if times > 0 and not ignore then
                            insert(
                                warnings,
                                format(L["Line %s: Converted '%s' to '%s' (%sx)."], line, pre, token, times)
                            )
                        end
                    end
                elseif subs[3] and type(subs[3]) == "function" then
                    local val, v2, v3, v4, v5 = token:match("^" .. subs[1] .. "$")
                    if val ~= nil then
                        token = subs[3](val, v2, v3, v4, v5)
                        insert(warnings, format(L["Line %s: Converted '%s' to '%s'."], line, pre, token))
                    end
                end
            end
            return token
        end)

        local ops_swapped = false
        pre = output

        -- Replace operators after its been stitched back together.
        for _, subs in ipairs(operations) do
            output, times = output:gsub(subs[1], subs[2])
            if times > 0 then
                ops_swapped = true
            end
        end

        if ops_swapped then
            insert(warnings, format(L["Line %s: Converted operations in '%s' to '%s'."], line, pre, output))
        end

        return output
    end

    -- the syntax steps are the APL contract's (Engine/Schema/Apl.lua, L2409 lane C1); this file keeps the registry,
    -- Sanitize / SpaceOut, the warnings and the SimC rewrites
    local Apl = ns.Apl

    local parseData = {
        warnings = {},
        missing = {},
    }

    -- (windows design v6 §3.3) the sequence entries: not abilities, handled by the walk (Engine/Sim/Core.lua)
    local SEQ_LINE = { sequence = true, strict_sequence = true, restart_sequence = true }

    -- (re-pin design §3a) a window line's name: one any spec of the loaded class registered (RegisterWindow), not unlisted
    local function knownWindow(name)
        for _, s in pairs(Registry.Specs()) do
            local w = rawget(s, "windows")
            if w and name and w[name] then
                return not w[name].unlisted
            end
        end
        return false
    end

    -- One entry's text (after `actions...=/`) into its table; `line`: its line number for the warnings.
    local function parseEntry(i, line, warnings, whole)
        local components, unclosed = Apl.SplitOptions(i)
        local result = {}

        if unclosed then
            insert(warnings, format(L["Line %s: Unclosed '(' in '%s'; split at every comma."], line, i))
        end

        for a, str in ipairs(components) do
            -- First element is the action, if supported.
            if a == 1 then
                local ability = str:gsub('"', ""):trim()

                if ability == "" then
                    ability = nil
                end -- the options' new line: no action yet

                if
                    ability
                    and (
                        ability == "use_item"
                        or ability == "window"
                        or SEQ_LINE[ability]
                        or Registry.Abilities()[ability]
                    )
                then
                    result.action = ability
                elseif not (ability and ignore_actions[ability]) then
                    insert(warnings, format(L["Line %s: Unsupported action '%s'."], line, ability or ""))
                    result.action = ability
                end
            else
                local key, value = Apl.ReadOption(str)

                if key and value then
                    if Apl.KEYS[key] and Apl.KEYS[key].form == "condition" and not value:find("^%s*%-%-") then
                        -- (nothing but a comment: kept as it is, an error the player sees; without it the line would always pass)
                        value = Apl.OutsideQuotes(value, function(v)
                            return SpaceOut(Sanitize("c", v, line, warnings))
                        end)
                    end

                    result[key] = Apl.StoreValue(key, value)
                end
            end
        end

        Apl.MapName(result)

        if
            not whole
            and (result.action == "open_window" or result.action == "close_window")
            and not knownWindow(result.window_name)
        then
            insert(
                warnings,
                format(L["Line %s: Unknown window '%s'; entry disabled."], line, tostring(result.window_name))
            )
            result.enabled = false
        end

        local note = Apl.Normalize(result)
        if note then
            insert(
                warnings,
                format(L["Line %s: focus=%s is not a tier (a whole number, 1 highest); ignored."], line, note.value)
            )
        end

        -- once per list: SimC picks the enemy with the lowest or highest value there
        if
            result.target_if
            and not warnings.compares
            and Apl.TypeOf(result) == "use"
            and select(2, Apl.Condition.TargetText(Apl.Uncomment(result.target_if)))
        then
            warnings.compares = true
            insert(
                warnings,
                format(
                    L["Line %s: Hekili cannot compare enemies, so an entry with this target_if is for your current target: %s"],
                    line,
                    result.target_if
                )
            )
        end

        if result.action == "use_item" then
            if result.effect_name and Registry.Abilities()[result.effect_name] then
                result.action = Registry.Abilities()[result.effect_name].key
            elseif result.name and Registry.Abilities()[result.name] then
                result.action = result.name
            elseif (result.slot or result.slots) and Registry.Abilities()[result.slot or result.slots] then
                result.action = result.slot or result.slots
            end

            if result.action == "use_item" then
                insert(
                    warnings,
                    format(
                        L["Line %s: Unsupported use_item action [ %s]; entry disabled."],
                        line,
                        (result.effect_name or result.name or L["unknown"])
                    )
                )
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
                insert(
                    warnings,
                    format(
                        L["Line %s: Unable to convert wait_for_cooldown,name=X to wait,sec=cooldown.X.remains; entry disabled."],
                        line
                    )
                )
                result.action = "wait"
                result.enabled = false
            end
        end

        if result.action == "use_items" and (result.slot or result.slots) then
            result.action = result.slot or result.slots
        end

        if result.action == "variable" and not result.op then
            result.op = "set"
        end

        return result
    end

    local SEQ_ACTION = Apl.SEQUENCE

    -- `whole`: the caller checks the whole priority's windows afterwards (Scripts.lua CheckWindows: a name the
    -- `windows` list declares is known there), so a window line's name is not checked against the class here.
    function Hekili:ParseActionList(list, whole)
        local line, times = 0, 0
        local output, warnings, missing = {}, parseData.warnings, parseData.missing

        wipe(warnings)
        wipe(missing)

        list = Apl.Pipe(list)

        local n = 0
        for aura in list:gmatch("buff%.([a-zA-Z0-9_]+)") do
            if not Registry.Auras()[aura] then
                missing[aura] = true
                n = n + 1
            end
        end

        for aura in list:gmatch("active_dot%.([a-zA-Z0-9_]+)") do
            if not Registry.Auras()[aura] then
                missing[aura] = true
                n = n + 1
            end
        end

        -- TODO: Revise to start from beginning of string.
        for i in list:gmatch("action.-=/?([^\n]*)") do
            line = line + 1
            i = Apl.CutComments(Apl.HideQuoted(i))

            if i:sub(1, 3) == "jab" then
                for token in i:gmatch("cooldown%.expel_harm%.remains>=gcd") do
                    local times = 0
                    while i:find(token) do
                        local strpos, strend = i:find(token)

                        local pre = strpos > 1 and i:sub(strpos - 1, strpos - 1) or ""
                        local post = strend < i:len() and i:sub(strend + 1, strend + 1) or ""
                        local repl = ((strend < i:len() and pre) and pre or post) or ""

                        local start = strpos > 2 and i:sub(1, strpos - 2) or ""
                        local finish = strend < i:len() - 1 and i:sub(strend + 2) or ""

                        i = start .. repl .. finish
                        times = times + 1
                    end
                    insert(
                        warnings,
                        format(
                            L["Line %s: Removed unnecessary expel_harm cooldown check from action entry for jab (%sx)."],
                            line,
                            times
                        )
                    )
                end
            end

            if i:sub(1, 13) == "fists_of_fury" then
                for token in i:gmatch("energy.time_to_max>cast_time") do
                    local times = 0
                    while i:find(token) do
                        local strpos, strend = i:find(token)

                        local pre = strpos > 1 and i:sub(strpos - 1, strpos - 1) or ""
                        local post = strend < i:len() and i:sub(strend + 1, strend + 1) or ""
                        local repl = ((strend < i:len() and pre) and pre or post) or ""

                        local start = strpos > 2 and i:sub(1, strpos - 2) or ""
                        local finish = strend < i:len() - 1 and i:sub(strend + 2) or ""

                        i = start .. repl .. finish
                        times = times + 1
                    end
                    insert(
                        warnings,
                        format(
                            L["Line %s: Removed unnecessary energy cap check from action entry for fists_of_fury (%sx)."],
                            line,
                            times
                        )
                    )
                end
            end

            local tokens = Apl.SplitSequence(i)
            local result = parseEntry(tokens and tokens[1] or i, line, warnings, whole)
            if tokens then
                -- the members: abilities only (an item, a potion, a trinket slot or `wait` is no step, §9)
                result.steps = {}
                for k = 2, #tokens do
                    local m = parseEntry(tokens[k], line, warnings, whole)
                    local ab = m.action and Registry.Abilities()[m.action]
                    if
                        not ab
                        or ab.item
                        or m.action == "potion"
                        or m.action == "wait"
                        or m.action == "trinket1"
                        or m.action == "trinket2"
                        or SEQ_ACTION[m.action]
                    then
                        insert(
                            warnings,
                            format(
                                L["Line %s: sequence member '%s' is not an ability; entry disabled."],
                                line,
                                tostring(m.action)
                            )
                        )
                        result.enabled = false
                    end
                    insert(result.steps, m)
                end
                if #result.steps == 0 then
                    insert(warnings, format(L["Line %s: a sequence needs at least one member; entry disabled."], line))
                    result.enabled = false
                end
            end

            insert(output, result)
        end

        if n > 0 then
            insert(
                warnings,
                L["The following auras were used in the action list but were not found in the addon database:"]
            )
            for k in orderedPairs(missing) do
                insert(warnings, " - " .. k)
            end
        end

        return #output > 0 and output or nil, #warnings > 0 and warnings or nil
    end
end

-- End APL Parsing

local warnOnce = false

-- Begin Toggles
function Hekili:TogglePause(...)
    Hekili.btns = ns.UI.Buttons

    if not self.Pause then
        self:MakeSnapshot()
        self.Pause = true
    else
        self.Pause = false
        self.ActiveDebug = false

        -- Discard the active update thread so we'll definitely start fresh at next update.
        Hekili:ForceUpdate("TOGGLE_PAUSE", true)
    end

    local MouseInteract = self.Pause or self.Config

    for _, group in pairs(ns.UI.Buttons) do
        for _, button in pairs(group) do
            if button:IsShown() then
                button:EnableMouse(MouseInteract)
            end
        end
    end

    self:Print(not self.Pause and L["UNPAUSED."] or L["PAUSED."])
    if Hekili.DB.profile.notifications.enabled then
        self:Notify(not self.Pause and L["UNPAUSED"] or L["PAUSED"])
    end
    if WeakAuras and WeakAuras.ScanEvents then
        WeakAuras.ScanEvents("HEKILI_TOGGLE", "pause", self.Pause)
    end
end

-- Key Bindings
function Hekili:MakeSnapshot(isAuto)
    return Hekili.Engine.Snapshot(isAuto)
end

function Hekili:Notify(str, duration)
    if not self.DB.profile.notifications.enabled then
        self:Print(str)
        return
    end

    HekiliNotificationText:SetText(str)
    HekiliNotificationText:SetTextColor(1, 0.8, 0, 1)
    UIFrameFadeOut(HekiliNotificationText, duration or 3, 1, 0)
end

do
    local modes = {
        "automatic",
        "single",
        "aoe",
        "dual",
        "reactive",
    }

    local modeIndex = {
        automatic = { 1, L["Automatic"] },
        single = { 2, L["Single-Target"] },
        aoe = { 3, L["AOE (Multi-Target)"] },
        dual = { 4, L["Fixed Dual"] },
        reactive = { 5, L["Reactive Dual"] },
    }

    local toggleNames = {
        potions = L["Potions"],
        movement = L["Movement"],
        interrupts = L["Interrupts"],
        defensives = L["Defensives"],
    }

    -- The custom toggles' default names are saved data (the player can rename them); translate them only when shown.
    local customDefaults = {
        ["Custom #1"] = L["Custom #1"],
        ["Custom #2"] = L["Custom #2"],
    }

    local toggles = setmetatable({}, {
        __index = function(t, k)
            local name = toggleNames[k] or k:gsub("^(.)", strupper)
            local toggle = Hekili.DB.profile.toggles[k]
            if k == "custom1" or k == "custom2" then
                name = toggle and toggle.name or name
                name = customDefaults[name] or name
            elseif k == "minor_cooldowns" then
                name = L["Minor Cooldowns"]
                t[k] = name
            elseif k == "cooldowns" then
                name = L["Major Cooldowns"]
                t[k] = name
            end

            return name
        end,
    })

    --- Sets the display mode; returns true when `mode` is a mode (else prints why and changes nothing).
    function Hekili:SetMode(mode)
        mode = lower(mode:trim())

        if not modeIndex[mode] then
            Hekili:Print(
                L["SetMode failed:  '%s' is not a valid mode.\nTry |cFFFFD100automatic|r, |cFFFFD100single|r, |cFFFFD100aoe|r, |cFFFFD100dual|r, or |cFFFFD100reactive|r."]
            )
            return false
        end

        self.DB.profile.toggles.mode.value = mode

        if self.DB.profile.notifications.enabled then
            self:Notify(format(L["Mode: %s"], modeIndex[mode][2]))
        else
            self:Print(format(L["%s mode activated."], modeIndex[mode][2]))
        end
        return true
    end

    function Hekili:FireToggle(name, explicitState)
        if name == "essences" then
            name = "minor_cooldowns"
        end -- the old key, for macros and WeakAuras
        local toggle = name and self.DB.profile.toggles[name]
        if not toggle then
            return
        end

        -- Handle mode toggle with explicitState if provided
        if name == "mode" then
            if explicitState then
                if not self:SetMode(explicitState) then
                    return
                end -- rejected: no event, nothing changed
            else
                -- If no explicit state, cycle through available modes
                local current = toggle.value
                local c_index = modeIndex[current][1]
                local i = c_index + 1

                while true do
                    if i > #modes then
                        i = i % #modes
                    end
                    if i == c_index then
                        break
                    end

                    local newMode = modes[i]
                    if toggle[newMode] then
                        toggle.value = newMode
                        break
                    end
                    i = i + 1
                end
                if self.DB.profile.notifications.enabled then
                    self:Notify(format(L["Mode: %s"], modeIndex[toggle.value][2]))
                else
                    self:Print(format(L["%s mode activated."], modeIndex[toggle.value][2]))
                end
            end
        elseif name == "pause" then
            self:TogglePause()
            return
        elseif name == "snapshot" then
            self:MakeSnapshot()
            return
        else
            -- Handle other toggles with explicit state if provided
            if explicitState == "on" then
                toggle.value = true
            elseif explicitState == "off" then
                toggle.value = false
            elseif explicitState == nil then
                -- Toggle the value if no explicit state is provided
                toggle.value = not toggle.value
            else
                -- If an invalid explicitState is provided, print an error
                self:Print(L["Invalid state specified. Use 'on' or 'off'."])
                return
            end

            if toggle.name then
                toggles[name] = customDefaults[toggle.name] or toggle.name
            end

            if self.DB.profile.notifications.enabled then
                self:Notify(toggles[name] .. ": " .. (toggle.value and L["ON"] or L["OFF"]))
            else
                self:Print(
                    format(
                        toggle.value and L["%s |cFF00FF00ENABLED|r."] or L["%s |cFFFF0000DISABLED|r."],
                        toggles[name]
                    )
                )
            end
        end

        if WeakAuras and WeakAuras.ScanEvents then
            WeakAuras.ScanEvents("HEKILI_TOGGLE", name, toggle.value)
        end
        if ns.UI.Minimap then
            ns.UI.Minimap:RefreshDataText()
        end
        self:UpdateDisplayVisibility()
        self:ResetSpellCaches() -- the rest of a suspended prediction sees the new toggle too
        self:ForceUpdate("HEKILI_TOGGLE", true)
    end

    --- A toggle's value: the mode's name for `mode`, true while paused for `pause`, else the toggle's on/off (nil for
    --- `snapshot` and unknown names). Public, read-only; HEKILI_TOGGLE sends the same value.
    function Hekili:GetToggleState(name, class)
        if name == "pause" then
            return self.Pause and true or false
        end
        local t = name and self.DB.profile.toggles[name]

        return t and t.value
    end
end
