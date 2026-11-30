-- Locales/itIT.lua
-- Italian (itIT) translation of Hekili Forever (Hekili_Warrior). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Warrior", "itIT")
if not L then
    return
end

-- Hekili_Warrior/Warrior.lua
-- L["Arms"] = ""
-- L["Fury"] = ""
-- L["Protection"] = ""
L["Use Recklessness"] = "Usa Temerarietà"
L["Recommends Recklessness when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it. Arms uses it only with Stance Dance on."] = "Raccomanda Temerarietà quando un altro uso entra ancora nel combattimento o il combattimento sta per finire, e vi allinea i tuoi tempi di recupero razziali e dei monili. Armi la usa solo con il cambio di postura attivo."
L["Stance Dance"] = "Cambio di postura"
L["Fights from Berserker Stance and swaps to Battle Stance for Overpower and Rend. Off: stays in Battle Stance and swaps to Berserker Stance only for Whirlwind on two or more targets."] = "Combatte in Postura del Berserker e passa alla Postura da Battaglia per Sopraffazione e Squartamento. Disattivato: resta in Postura da Battaglia e passa alla Postura del Berserker solo per Turbine su due o più bersagli."
L["Recommends Recklessness when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it."] = "Raccomanda Temerarietà quando un altro uso entra ancora nel combattimento o il combattimento sta per finire, e vi allinea i tuoi tempi di recupero razziali e dei monili."
L["Rend Weave"] = "Intercala Squartamento"
L["Swaps to Battle Stance to keep Rend on a single target outside execute range, then back to Berserker Stance."] = "Passa alla Postura da Battaglia per mantenere Squartamento su un solo bersaglio fuori dalla fase di esecuzione, poi torna alla Postura del Berserker."
L["Sunder Armor"] = "Spezza Armatura"
L["None: never uses Sunder Armor. Help: stacks Sunder Armor to 5 on a single target. Maintain: also refreshes it before it runs out."] = "Nessuno: non usa mai Spezza Armatura. Aiuta: accumula Spezza Armatura fino a 5 su un solo bersaglio. Mantieni: lo rinnova anche prima che scada."
L["None"] = "Nessuno"
L["Help"] = "Aiuta"
L["Maintain"] = "Mantieni"
L["Overpower Weaving"] = "Intercala Sopraffazione"
L["Swaps to Battle Stance for Overpower when it becomes usable, then back to Berserker Stance."] = "Passa alla Postura da Battaglia per Sopraffazione quando diventa utilizzabile, poi torna alla Postura del Berserker."
-- L["Maintain Demoralizing Shout"] = ""
-- L["Keep Demoralizing Shout on the target, as a raid tank does. Off: the priority never shows it."] = ""
-- L["Maintain Thunder Clap"] = ""
-- L["Keep Thunder Clap's slow on the target, recasting it only when it is missing (that includes the levels before Mortal Strike). Off: the priority never shows Thunder Clap."] = ""
-- L["Protection (wowsims.com)"] = ""
-- L["Fury (wowsims.com)"] = ""
-- L["Arms (wowsims.com)"] = ""
