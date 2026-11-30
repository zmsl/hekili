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
L["Holy"] = "Sacro"
L["Protection"] = "Protezione"
L["Retribution"] = "Castigo"
L["Before the pull"] = "Prima del pull"
L["What the priority casts before the fight starts."] = "Cosa lancia la priorità prima che inizi il combattimento."
L["Rotation"] = "Rotazione"
L["When the priority recommends its cooldowns."] = "Quando la priorità raccomanda i suoi recuperi."
L["Seals"] = "Sigilli"
L["Which seals the priority keeps up."] = "Quali sigilli mantiene attivi la priorità."
L["Delay Major Cooldowns"] = "Ritarda i recuperi maggiori"
L["Holds your major cooldowns until this many seconds into the fight."] = "Trattiene i tuoi recuperi maggiori fino a questi secondi di combattimento."
L["seconds"] = "secondi"
L["Assigned Judgement"] = "Giudizio assegnato"
L["The judgement your raid assigned you: its seal is cast before the pull and judged on your way in, then you switch to your own seals. None: you open with your own seal."] = "Il giudizio che la tua incursione ti ha assegnato: il suo sigillo viene lanciato prima del pull e giudicato mentre ti avvicini, poi passi ai tuoi sigilli. Nessuno: apri con il tuo sigillo."
L["None"] = "Nessuno"
-- L["Seal of the Crusader"] = ""
-- L["Seal of Light"] = ""
-- L["Seal of Wisdom"] = ""
L["Assigned Aura"] = "Aura assegnata"
L["The aura you turn on before the pull."] = "L'aura che attivi prima del pull."
-- L["Retribution Aura"] = ""
-- L["Devotion Aura"] = ""
-- L["Concentration Aura"] = ""
-- L["Fire Resistance Aura"] = ""
-- L["Frost Resistance Aura"] = ""
-- L["Shadow Resistance Aura"] = ""
L["Seal"] = "Sigillo"
L["Which seal you keep up. Both: as your talents favour, twisted with Unsealed Wrath, otherwise Seal of Command (Holy Shock keeps Seal of Righteousness). With Unsealed Wrath, Retribution twists both whichever you pick."] = "Il sigillo che mantieni. Entrambi: secondo i tuoi talenti, alternati con Unsealed Wrath, altrimenti Seal of Command (Holy Shock mantiene Seal of Righteousness). Con Unsealed Wrath, Castigo alterna entrambi, qualunque scegli."
-- L["Seal of Command"] = ""
-- L["Seal of Righteousness"] = ""
L["Both"] = "Entrambi"
L["Retribution (wowsims.com)"] = "Castigo (wowsims.com)"
L["Protection (wowsims.com)"] = "Protezione (wowsims.com)"
L["Holy Shock (wowsims.com)"] = "Folgore Sacra (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Delay major cooldowns"] = "Ritarda i recuperi maggiori"
L["Assigned judgement"] = "Giudizio assegnato"
L["Aura"] = "Aura"
