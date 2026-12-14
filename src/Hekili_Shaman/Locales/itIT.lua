-- Locales/itIT.lua
-- Italian (itIT) translation of Hekili Forever (Hekili_Shaman). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Shaman", "itIT")
if not L then
    return
end

-- Hekili_Shaman/Shaman.lua
L["Elemental"] = "Elementale"
L["Enhancement"] = "Potenziamento"
L["Restoration"] = "Rigenerazione"
L["Rotation"] = "Rotazione"
L["Which abilities the priority recommends."] = "Quali abilità raccomanda la priorità."
L["Shield"] = "Scudo"
L["The shield you keep up, before the pull and in combat. {spell:408510} falls back to {spell:324} while it is not known. None: the priority never recommends a shield."] = "Lo scudo che mantieni prima del pull e in combattimento. Finché non conosci {spell:408510}, la priorità raccomanda invece {spell:324}. Nessuno: la priorità non raccomanda mai uno scudo."
L["None"] = "Nessuno"
L["Elemental (wowsims.com)"] = "Elementale (wowsims.com)"
L["Enhancement (wowsims.com)"] = "Potenziamento (wowsims.com)"
