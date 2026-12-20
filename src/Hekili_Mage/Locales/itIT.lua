-- Locales/itIT.lua
-- Italian (itIT) translation of Hekili Forever (Hekili_Mage). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Mage", "itIT")
if not L then
    return
end

-- Hekili_Mage/Mage.lua
L["Arcane"] = "Arcano"
L["Fire"] = "Fuoco"
L["Frost"] = "Gelo"
L["Only while you have 40% mana or more. {spell:1463} absorbs physical damage only."] = "Solo finché il tuo mana non scende sotto il 40%. {spell:1463} assorbe solo danni fisici."
L["Arcane (wowsims.com)"] = "Arcano (wowsims.com)"
L["Arcane Fire (wowsims.com)"] = "Arcano-Fuoco (wowsims.com)"
L["Fire (wowsims.com)"] = "Fuoco (wowsims.com)"
L["Frostfire (wowsims.com)"] = "Fuocogelo (wowsims.com)"
L["Frost (wowsims.com)"] = "Gelo (wowsims.com)"
