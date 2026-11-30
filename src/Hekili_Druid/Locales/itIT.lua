-- Locales/itIT.lua
-- Italian (itIT) translation of Hekili Forever (Hekili_Druid). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Druid", "itIT")
if not L then
    return
end

-- Hekili_Druid/Druid.lua
L["Balance"] = "Equilibrio"
L["Feral"] = "Aggressore Ferino"
L["Guardian"] = "Guardiano Ferino"
L["Restoration"] = "Rigenerazione"
L["Always Behind"] = "Sempre alle spalle"
L["Hekili assumes you are always behind the target. Below 2 ranks of Shredding Attacks, Claw is still preferred unless Clearcasting makes Shred free."] = "Hekili presume che tu sia sempre alle spalle del bersaglio. Sotto i 2 gradi di Attacchi laceranti, Artiglio resta preferito, a meno che Lancio Istintivo renda gratuita Artigliata."
L["Maintain Demoralizing Roar"] = "Mantieni Ruggito Demoralizzante"
L["Keep Demoralizing Roar on the target, as a raid tank does, and recast it only when it is missing (that includes the levels before Lacerate). Off: the priority never shows it, and Berserk no longer waits for it."] = "Tieni Ruggito Demoralizzante sul bersaglio, come fa un tank da incursione, e rilancialo solo quando manca (anche ai livelli prima di Lacerazione). Disattivato: la priorità non lo mostra mai, e Berserk non lo aspetta più."
L["Bear Form (Guardian)"] = "Forma d'Orso (Guardiano Ferino)"
L["These settings come from the Guardian priority. They apply only while you are in Bear Form."] = "Queste impostazioni vengono dalla priorità Guardiano Ferino. Valgono solo mentre sei in Forma d'Orso."
L["Cat Form (Feral)"] = "Forma Felina (Aggressore Ferino)"
L["These settings come from the Feral priority. They apply only while you are in Cat Form."] = "Queste impostazioni vengono dalla priorità Aggressore Ferino. Valgono solo mentre sei in Forma Felina."
L["Feral (wowsims.com)"] = "Aggressore Ferino (wowsims.com)"
L["Balance (wowsims.com)"] = "Equilibrio (wowsims.com)"
L["Guardian (wowsims.com)"] = "Guardiano Ferino (wowsims.com)"
