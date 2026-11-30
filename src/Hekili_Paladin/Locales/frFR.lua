-- Locales/frFR.lua
-- French (frFR) translation of Hekili Forever (Hekili_Paladin). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Paladin", "frFR")
if not L then
    return
end

-- Hekili_Paladin/Paladin.lua
L["Holy"] = "Sacré"
L["Protection"] = "Protection"
L["Retribution"] = "Vindicte"
L["Rotation"] = "Rotation"
L["When the priority recommends its cooldowns."] = "Quand la priorité recommande ses temps de recharge."
L["Delay major cooldowns"] = "Retarder les gros temps de recharge"
L["Holds your major cooldowns until this many seconds into the fight."] = "Retient tes gros temps de recharge jusqu'à ce nombre de secondes de combat."
L["seconds"] = "secondes"
L["Retribution (wowsims.com)"] = "Vindicte (wowsims.com)"
L["Protection (wowsims.com)"] = "Protection (wowsims.com)"
L["Holy Shock (wowsims.com)"] = "Horion sacré (wowsims.com)"
