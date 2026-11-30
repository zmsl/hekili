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
L["Prefer Starshards"] = "Preferisci Frammenti Stellari"
L["Shadow only, and only when you know Starshards (the Night Elf racial). When enabled, the priority shows Starshards before Mind Flay whenever Mind Blast is 4 seconds or more from ready. Off: the priority never shows Starshards."] = "Solo Ombra, e solo se conosci Frammenti Stellari (il razziale degli elfi della notte). Se attivo, la priorità mostra Frammenti Stellari prima di Flagello Mentale quando a Detonazione Mentale mancano 4 secondi o più. Disattivato: la priorità non mostra mai Frammenti Stellari."
L["Shadow (wowsims.com)"] = "Ombra (wowsims.com)"
L["Smite (wowsims.com)"] = "Punizione (wowsims.com)"
