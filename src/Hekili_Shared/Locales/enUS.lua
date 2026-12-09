-- Locales/enUS.lua
-- The English string table of Hekili_Shared (AceLocale-3.0, silent): every L[...] key its code uses, each its own text.
-- Written by tools/locales.py: do not edit. It loads first, so its NewLocale is the app's first (the one whose
-- `silent` counts): a key no table holds answers itself.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Shared", "enUS", true, true)

-- Hekili_Shared/Shared/Consumables.lua
L["Healthstone"] = true
L["Healing Potion"] = true

-- Hekili_Shared/Shared/Items.lua
L["Defensive Item Threshold"] = true
L["Recommend a defensive on-use item you wear (a trinket or other gear) in the Defensives display when your health falls below this percent. Hekili reads your health in whole percents, and only while the game shows it in combat."] = true
