-- Locales/frFR.lua
-- French (frFR) translation of Hekili Forever (Hekili_Priest). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Priest", "frFR")
if not L then
    return
end

-- Hekili_Priest/Priest.lua
L["Discipline"] = "Discipline"
L["Holy"] = "Sacré"
L["Shadow"] = "Ombre"
L["Prefer {spell:10797}"] = "Préférer {spell:10797}"
L["Shadow only, and only when you know {spell:10797} (the Night Elf racial). When enabled, the priority shows {spell:10797} before {spell:15407} whenever {spell:8092} is 4 seconds or more from ready. Off: the priority never shows {spell:10797}."] = "Ombre uniquement, et seulement si vous connaissez {spell:10797} (le racial des elfes de la nuit). Si activé, la priorité montre {spell:10797} avant {spell:15407} chaque fois que le sort {spell:8092} est à 4 secondes ou plus d’être prêt. Désactivé : la priorité ne montre jamais {spell:10797}."
L["Rotation"] = "Rotation"
L["Which abilities the priority recommends."] = "Les techniques que la priorité recommande."
L["Use {spell:15286}"] = "Utiliser {spell:15286}"
L["Recommends {spell:15286} in the rotation."] = "Recommande {spell:15286} dans la rotation."
L["{spell:14751} on {spell:10797}"] = "{spell:14751} {spell:10797}"
L["Shadow only, and only when you know {spell:10797} (the Night Elf racial) and {spell:14751}. When enabled, the priority recommends {spell:14751} when {spell:10797} is ready and then {spell:10797}, instead of {spell:14751} with {spell:15407}. Off: {spell:14751} goes with {spell:15407}."] = "Ombre uniquement, et seulement si vous connaissez {spell:10797} (le racial des elfes de la nuit) et {spell:14751}. Si activé, la priorité recommande {spell:14751} quand {spell:10797} est prêt, puis {spell:10797}, au lieu de {spell:14751} avec {spell:15407}. Désactivé : {spell:14751} va avec {spell:15407}."
L["Shadow (wowsims.com)"] = "Ombre (wowsims.com)"
