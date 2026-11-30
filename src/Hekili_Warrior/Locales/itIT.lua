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
L["Arms"] = "Armi"
L["Fury"] = "Furia"
L["Protection"] = "Protezione"
L["Rotation"] = "Rotazione"
L["Which abilities the priority recommends."] = "Quali abilità raccomanda la priorità."
-- L["Sunder Armor"] = ""
L["None: never uses Sunder Armor. Help: stacks Sunder Armor to 5 on a single target. Maintain: also refreshes it before it runs out."] = "Nessuno: non usa mai Sunder Armor. Aiuta: accumula Sunder Armor fino a 5 su un solo bersaglio. Mantieni: lo rinnova anche prima che scada."
L["None"] = "Nessuno"
L["Help"] = "Aiuta"
L["Maintain"] = "Mantieni"
L["Overpower Weaving"] = "Intercala Overpower"
L["Swaps to Battle Stance for Overpower when it becomes usable, then back to Berserker Stance."] = "Passa alla Battle Stance per Overpower quando diventa utilizzabile, poi torna alla Berserker Stance."
L["Use Recklessness"] = "Usa Recklessness"
L["Recommends Recklessness when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it. Only with Stance Dance on."] = "Raccomanda Recklessness quando un altro uso entra ancora nel combattimento o il combattimento sta per finire, e vi allinea i tuoi tempi di recupero razziali e dei monili. Solo con il cambio di postura attivo."
L["Stance Dance"] = "Cambio di postura"
L["Fights from Berserker Stance and swaps to Battle Stance for Overpower and Rend. Off: stays in Battle Stance and swaps to Berserker Stance only for Whirlwind on two or more targets."] = "Combatte in Berserker Stance e passa alla Battle Stance per Sopraffazione e Rend. Disattivato: resta in Battle Stance e passa alla Berserker Stance solo per Turbine su due o più bersagli."
L["Recommends Recklessness when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it."] = "Raccomanda Recklessness quando un altro uso entra ancora nel combattimento o il combattimento sta per finire, e vi allinea i tuoi tempi di recupero razziali e dei monili."
L["Rend Weave"] = "Intercala Rend"
L["Swaps to Battle Stance to keep Rend on a single target outside execute range, then back to Berserker Stance."] = "Passa alla Battle Stance per mantenere Rend su un solo bersaglio fuori dalla fase di esecuzione, poi torna alla Berserker Stance."
L["Maintain Demoralizing Shout"] = "Mantieni Urlo Demoralizzante"
L["Keep Demoralizing Shout on the target, as a raid tank does. Off: the priority never shows it."] = "Tieni Urlo Demoralizzante sul bersaglio, come fa un tank da incursione. Disattivato: la priorità non lo mostra mai."
L["Maintain Thunder Clap"] = "Mantieni Schianto del Tuono"
L["Keep Thunder Clap's slow on the target, recasting it only when it is missing (that includes the levels before Mortal Strike). Off: the priority never shows Thunder Clap."] = "Tieni il rallentamento di Schianto del Tuono sul bersaglio, rilanciandolo solo quando manca (anche ai livelli prima di Assalto Mortale). Disattivato: la priorità non mostra mai Schianto del Tuono."
L["Protection (wowsims.com)"] = "Protezione (wowsims.com)"
L["Fury (wowsims.com)"] = "Furia (wowsims.com)"
L["Arms (wowsims.com)"] = "Armi (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Recommends Recklessness when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it. Arms uses it only with Stance Dance on."] = "Raccomanda Recklessness quando un altro uso entra ancora nel combattimento o il combattimento sta per finire, e vi allinea i tuoi tempi di recupero razziali e dei monili. Armi la usa solo con il cambio di postura attivo."
L["Recklessness (wowsims.com)"] = "Avventatezza (wowsims.com)"
L["The wowsims.com priority's Recklessness ON/OFF switch (its default in wowsims's own APL)."] = "L'interruttore Avventatezza ON/OFF della priorità wowsims.com (il suo valore predefinito nell'APL di wowsims)."
L["Stance Dance (wowsims.com)"] = "Danza delle posizioni (wowsims.com)"
L["The wowsims.com priority's Stance Dance ON/OFF switch (its default in wowsims's own APL)."] = "L'interruttore Danza delle posizioni ON/OFF della priorità wowsims.com (il suo valore predefinito nell'APL di wowsims)."
L["Rend Weave (wowsims.com)"] = "Alternanza Squartamento (wowsims.com)"
L["The wowsims.com priority's Rend Weave ON/OFF switch (its default in wowsims's own APL)."] = "L'interruttore Alternanza Squartamento ON/OFF della priorità wowsims.com (il suo valore predefinito nell'APL di wowsims)."
