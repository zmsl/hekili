-- Locales/deDE.lua
-- German (deDE) translation of Hekili Forever (Hekili_Shaman). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Shaman", "deDE")
if not L then
    return
end

-- Hekili_Shaman/Shaman.lua
L["Elemental"] = "Elementar"
L["Enhancement"] = "Verstärkung"
L["Restoration"] = "Wiederherstellung"
L["Rotation"] = "Rotation"
L["Which abilities the priority recommends."] = "Welche Fähigkeiten die Priorität empfiehlt."
L["Shield"] = "Schild"
L["The shield you keep up, before the pull and in combat. {spell:408510} falls back to {spell:324} while it is not known. None: the priority never recommends a shield."] = "Der Schild, den du vor dem Pull und im Kampf aufrechthältst. Solange du {spell:408510} nicht kennst, empfiehlt die Priorität stattdessen {spell:324}. Keine: Die Priorität empfiehlt nie einen Schild."
L["None"] = "Keine"
L["Elemental (wowsims.com)"] = "Elementar (wowsims.com)"
L["Enhancement (wowsims.com)"] = "Verstärkung (wowsims.com)"
