-- Locales/itIT.lua
-- Italian (itIT) translation of Hekili Forever (Hekili_Hunter). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Hunter", "itIT")
if not L then
    return
end

-- Hekili_Hunter/Hunter.lua
L["Beast Mastery"] = "Affinità Animale"
L["Marksmanship"] = "Precisione di Tiro"
L["Survival"] = "Sopravvivenza"
L["Your Pet Is Out"] = "Il tuo pet è con te"
L["Yes while your pet is out and alive."] = "Sì finché il tuo pet è con te e vivo."
L["Pets"] = "Pet"
L["Your pet is out"] = "Il tuo pet è con te"
L["Your pet is not out"] = "Il tuo pet non è con te"
L["Rank Being Cast"] = "Grado in lancio"
L["The spell ID of the cast whose cost is being worked out; 0 in the forecast. Class modules use it, not priorities."] = "L'ID dell'incantesimo di cui si calcola il costo; 0 nella previsione. Lo usano i moduli di classe, non le priorità."
L["Casting"] = "In lancio"
L["Time to Main Hand Swing"] = "Tempo al colpo della mano primaria"
L["The time until your main hand swings again."] = "Il tempo che manca al prossimo colpo della tua mano primaria."
L["Weapon Swings"] = "Colpi dell'arma"
L["Ranged Weapon Speed"] = "Velocità dell'arma a distanza"
L["The time between two automatic shots."] = "Il tempo tra due tiri automatici."
L["Time to Next Shot"] = "Tempo al prossimo tiro"
L["The time until your next automatic shot; 0 while none has been seen."] = "Il tempo che manca al tuo prossimo tiro automatico; 0 finché non se ne è visto nessuno."
L["Opener"] = "Apertura"
L["How the priority starts the fight."] = "Come la priorità inizia il combattimento."
L["Rotation"] = "Rotazione"
L["Which shots the priority recommends."] = "Quali tiri raccomanda la priorità."
L["Use {spell:2643}"] = "Usa {spell:2643}"
L["Recommends {spell:2643} in the rotation."] = "Raccomanda {spell:2643} nella rotazione."
L["Use {spell:19434}"] = "Usa {spell:19434}"
L["Recommends {spell:19434} in the rotation."] = "Raccomanda {spell:19434} nella rotazione."
L["Use {spell:1310687}"] = "Usa {spell:1310687}"
L["Recommends {spell:1310687} before the pull and in the rotation."] = "Raccomanda {spell:1310687} prima del pull e nella rotazione."
L["Use {spell:1293241}"] = "Usa {spell:1293241}"
L["Recommends {spell:1293241} in the rotation."] = "Raccomanda {spell:1293241} nella rotazione."
L["Use {spell:3044}"] = "Usa {spell:3044}"
L["Recommends {spell:3044} in the rotation."] = "Raccomanda {spell:3044} nella rotazione."
L["{spell:3045} at the Pull"] = "{spell:3045} all'inizio"
L["Opens the fight with {spell:3045}; off, {spell:3045} waits 5 seconds into the fight."] = "Apre il combattimento con {spell:3045}; disattivato, {spell:3045} attende 5 secondi di combattimento."
L["Survival (wowsims.com)"] = "Sopravvivenza (wowsims.com)"
L["Beast Mastery Turret (wowsims.com)"] = "Affinità Animale in torretta (wowsims.com)"
L["Marksmanship Turret (wowsims.com)"] = "Precisione di Tiro in torretta (wowsims.com)"
L["Survival Turret (wowsims.com)"] = "Sopravvivenza in torretta (wowsims.com)"
L["Survival Melee (wowsims.com)"] = "Sopravvivenza in mischia (wowsims.com)"
