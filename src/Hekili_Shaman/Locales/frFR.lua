-- Locales/frFR.lua
-- French (frFR) translation of Hekili Forever (Hekili_Shaman). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Shaman", "frFR")
if not L then
    return
end

-- Hekili_Shaman/Shaman.lua
L["Elemental"] = "Élémentaire"
L["Enhancement"] = "Amélioration"
L["Restoration"] = "Restauration"
L["Rotation"] = "Rotation"
L["Which abilities the priority recommends."] = "Les techniques que la priorité recommande."
L["Shield"] = "Bouclier"
L["The shield you keep up, before the pull and in combat. {spell:408510} falls back to {spell:324} while it is not known. None: the priority never recommends a shield."] = "Le bouclier que vous maintenez avant le pull et en combat. Tant que vous ne connaissez pas {spell:408510}, la priorité recommande {spell:324} à la place. Aucun : la priorité ne recommande jamais de bouclier."
L["None"] = "Aucun"
L["Elemental (wowsims.com)"] = "Élémentaire (wowsims.com)"
L["Enhancement (wowsims.com)"] = "Amélioration (wowsims.com)"
