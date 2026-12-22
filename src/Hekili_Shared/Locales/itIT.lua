-- Locales/itIT.lua
-- Italian (itIT) translation of Hekili Forever (Hekili_Shared). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Shared", "itIT")
if not L then
    return
end

-- Hekili_Shared/Shared/Auras.lua
L["%s Locked Out"] = "Incantesimi %s bloccati"
L["Yes while an interrupt keeps you from casting spells of this school; no when the game hides it in combat."] = "Sì finché un'interruzione ti impedisce di lanciare incantesimi di questa scuola; no quando il gioco lo nasconde in combattimento."
L["Interrupted"] = "Interrotto"
L["Your spells of this school are locked out: %s"] = "I tuoi incantesimi di questa scuola sono bloccati: %s"
L["Your spells of this school are not locked out: %s"] = "I tuoi incantesimi di questa scuola non sono bloccati: %s"

-- Hekili_Shared/Shared/Consumables.lua
L["Class Has Mana"] = "La classe ha il mana"
L["Yes when your class uses mana."] = "Sì quando la tua classe usa il mana."
L["Resources"] = "Risorse"
L["Your class uses mana"] = "La tua classe usa il mana"
L["Your class does not use mana"] = "La tua classe non usa il mana"
L["Healthstone"] = "Pietra della salute"
L["Healing Potion"] = "Pozione di Cura"

-- Hekili_Shared/Shared/Items.lua
L["Defensive Item Threshold"] = "Soglia degli oggetti difensivi"
L["Recommend a defensive on-use item you wear (a trinket or other gear) in the Defensives display when your health falls below this percent. Hekili reads your health in whole percents, and only while the game shows it in combat."] = "Consiglia un oggetto difensivo con effetto Usa che indossi (un monile o un altro pezzo d'equipaggiamento) nella visualizzazione Difese quando la tua salute scende sotto questa percentuale. Hekili legge la tua salute in percentuali intere, e solo finché il gioco la mostra in combattimento."
