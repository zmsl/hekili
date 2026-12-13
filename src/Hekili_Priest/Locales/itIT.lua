-- Locales/itIT.lua
-- Italian (itIT) translation of Hekili Forever (Hekili_Priest). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Priest", "itIT")
if not L then
    return
end

-- Hekili_Priest/Priest.lua
L["Discipline"] = "Disciplina"
L["Holy"] = "Sacro"
L["Shadow"] = "Ombra"
L["Rotation"] = "Rotazione"
L["Which abilities the priority recommends."] = "Quali abilità raccomanda la priorità."
L["Prefer {spell:10797}"] = "Preferisci {spell:10797}"
L["Shadow only, and only when you know {spell:10797} (the Night Elf racial). When enabled, the priority shows {spell:10797} before {spell:15407} whenever {spell:8092} is 4 seconds or more from ready. Off: the priority never shows {spell:10797}."] = "Solo Ombra, e solo se conosci {spell:10797} (il razziale degli elfi della notte). Se attivo, la priorità mostra {spell:10797} prima di {spell:15407} quando a {spell:8092} mancano 4 secondi o più. Disattivato: la priorità non mostra mai {spell:10797}."
L["Use {spell:15286}"] = "Usa {spell:15286}"
L["Recommends {spell:15286} in the rotation."] = "Raccomanda {spell:15286} nella rotazione."
L["{spell:14751} on {spell:10797}"] = "{spell:14751} con {spell:10797}"
L["Shadow only, and only when you know {spell:10797} (the Night Elf racial) and {spell:14751}. When enabled, the priority recommends {spell:14751} when {spell:10797} is ready and then {spell:10797}, instead of {spell:14751} with {spell:15407}. Off: {spell:14751} goes with {spell:15407}."] = "Solo Ombra, e solo se conosci {spell:10797} (il razziale degli elfi della notte) e {spell:14751}. Se attivo, la priorità raccomanda {spell:14751} quando {spell:10797} è pronto e poi {spell:10797}, invece di {spell:14751} con {spell:15407}. Disattivato: {spell:14751} va con {spell:15407}."
L["Shadow (wowsims.com)"] = "Ombra (wowsims.com)"
