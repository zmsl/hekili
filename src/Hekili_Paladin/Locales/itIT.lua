-- Locales/itIT.lua
-- Italian (itIT) translation of Hekili Forever (Hekili_Paladin). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Paladin", "itIT")
if not L then
    return
end

-- Hekili_Paladin/Paladin.lua
-- L["Holy"] = ""
-- L["Protection"] = ""
-- L["Retribution"] = ""
L["Rotation"] = "Rotazione"
L["When the priority recommends its cooldowns."] = "Quando la priorità raccomanda i suoi recuperi."
L["Delay major cooldowns"] = "Ritarda i recuperi maggiori"
L["Holds your major cooldowns until this many seconds into the fight."] = "Trattiene i tuoi recuperi maggiori fino a questi secondi di combattimento."
L["seconds"] = "secondi"
-- L["Retribution (wowsims.com)"] = ""
-- L["Protection (wowsims.com)"] = ""
-- L["Holy Shock (wowsims.com)"] = ""
