-- Locales/deDE.lua
-- German (deDE) translation of Hekili Forever (Hekili_Priest). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Priest", "deDE")
if not L then
    return
end

-- Hekili_Priest/Priest.lua
L["Discipline"] = "Disziplin"
L["Holy"] = "Heilig"
L["Shadow"] = "Schatten"
L["Rotation"] = "Rotation"
L["Which abilities the priority recommends."] = "Welche Fähigkeiten die Priorität empfiehlt."
L["Prefer {spell:10797}"] = "{spell:10797} bevorzugen"
L["Shadow only, and only when you know {spell:10797} (the Night Elf racial). When enabled, the priority shows {spell:10797} before {spell:15407} whenever {spell:8092} is 4 seconds or more from ready. Off: the priority never shows {spell:10797}."] = "Nur Schatten, und nur wenn du {spell:10797} kennst (die Volksfähigkeit der Nachtelfen). Wenn aktiviert, zeigt die Priorität {spell:10797} vor {spell:15407}, sobald {spell:8092} noch 4 Sekunden oder länger braucht. Aus: Die Priorität zeigt {spell:10797} nie."
L["Use {spell:15286}"] = "{spell:15286} in der Rotation"
L["Recommends {spell:15286} in the rotation."] = "{spell:15286} wird in der Rotation empfohlen."
L["{spell:14751} on {spell:10797}"] = "{spell:14751} mit {spell:10797}"
L["Shadow only, and only when you know {spell:10797} (the Night Elf racial) and {spell:14751}. When enabled, the priority recommends {spell:14751} when {spell:10797} is ready and then {spell:10797}, instead of {spell:14751} with {spell:15407}. Off: {spell:14751} goes with {spell:15407}."] = "Nur Schatten, und nur wenn du {spell:10797} (die Volksfähigkeit der Nachtelfen) und {spell:14751} kennst. Wenn aktiviert, empfiehlt die Priorität {spell:14751}, wenn {spell:10797} bereit ist, und danach {spell:10797} statt {spell:14751} mit {spell:15407}. Aus: {spell:14751} geht mit {spell:15407}."
L["Shadow (wowsims.com)"] = "Schatten (wowsims.com)"
