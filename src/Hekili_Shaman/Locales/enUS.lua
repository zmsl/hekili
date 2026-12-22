-- Locales/enUS.lua
-- The English string table of Hekili_Shaman (AceLocale-3.0, silent): every L[...] key its code uses, each its own text.
-- Written by tools/locales.py: do not edit. It loads first, so its NewLocale is the app's first (the one whose
-- `silent` counts): a key no table holds answers itself.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Shaman", "enUS", true, true)

-- Hekili_Shaman/Shaman.lua
L["Elemental"] = true
L["Enhancement"] = true
L["Restoration"] = true
L["Rank Being Cast"] = true
L["The spell ID of the cast whose cost is being worked out; 0 in the forecast. Class modules use it, not priorities."] = true
L["Casting"] = true
L["Time to Main Hand Swing"] = true
L["The time until your main hand swings again."] = true
L["Weapon Swings"] = true
L["Time to Off Hand Swing"] = true
L["The time until your off hand swings again; 3600 with no weapon there."] = true
L["Rotation"] = true
L["Which abilities the priority recommends."] = true
L["Shield"] = true
L["The shield you put up before the pull. {spell:324} is also kept up in combat; {spell:408510} only with {spell:408510} Refresh. {spell:408510} falls back to {spell:324} while it is not known. None: the priority never recommends a shield."] = true
L["None"] = true
L["{spell:408510} Refresh"] = true
L["Recasts {spell:408510} in combat once it is gone, while your mana is under {spell:408510} Refresh Threshold. Off: only before the pull."] = true
L["{spell:408510} Refresh Threshold"] = true
L["With {spell:408510} Refresh on, {spell:408510} is recast in combat while your mana is under this share of your maximum."] = true
L["Elemental (wowsims.com)"] = true
L["Enhancement (wowsims.com)"] = true
