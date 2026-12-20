-- Locales/deDE.lua
-- German (deDE) translation of Hekili Forever (Hekili_Mage). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Mage", "deDE")
if not L then
    return
end

-- Hekili_Mage/Mage.lua
L["Arcane"] = "Arkan"
L["Fire"] = "Feuer"
L["Frost"] = "Frost"
L["Only while you have 40% mana or more. {spell:1463} absorbs physical damage only."] = "Nur solange du mindestens 40 % Mana hast. Die Fähigkeit {spell:1463} absorbiert nur körperlichen Schaden."
L["Arcane (wowsims.com)"] = "Arkan (wowsims.com)"
L["Arcane Fire (wowsims.com)"] = "Arkan-Feuer (wowsims.com)"
L["Fire (wowsims.com)"] = "Feuer (wowsims.com)"
L["Frostfire (wowsims.com)"] = "Frostfeuer (wowsims.com)"
L["Frost (wowsims.com)"] = "Frost (wowsims.com)"
