-- Locales/itIT.lua
-- Italian (itIT) translation of Hekili Forever (Hekili_Rogue). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Rogue", "itIT")
if not L then
    return
end

-- Hekili_Rogue/Rogue.lua
L["Assassination"] = "Assassinio"
L["Combat"] = "Combattimento"
L["Subtlety"] = "Scaltrezza"
L["Rotation"] = "Rotazione"
L["Which abilities the priority recommends."] = "Quali abilità raccomanda la priorità."
L["Use {spell:53}"] = "Usa {spell:53}"
L["Builds combo points with {spell:53}, keeps {spell:16511} on the target and spends 4 combo points on {spell:2098}, for a dagger in your main hand."] = "Accumula punti combo con {spell:53}, mantiene {spell:16511} sul bersaglio e spende 4 punti combo in {spell:2098}, per un pugnale nella mano primaria."
L["Use {spell:8647}"] = "Usa {spell:8647}"
L["Keeps {spell:8647} on the target and holds your other finishers while it needs refreshing, for when your raid assigns it to you."] = "Mantiene {spell:8647} sul bersaglio e trattiene le altre mosse finali finché va rinnovata, per quando la tua incursione te la assegna."
L["Start in {spell:1784}"] = "Inizia in {spell:1784}"
L["Recommends {spell:1784} before the pull."] = "Raccomanda {spell:1784} prima del pull."
L["Use {spell:8676} Opener"] = "Apri con {spell:8676}"
L["Opens the fight with {spell:8676} when you start in {spell:1784}. While on, {spell:703} is suggested only if Use {spell:1856} for Damage is on too."] = "Apre il combattimento con {spell:8676} quando inizi in {spell:1784}. Se attivo, {spell:703} viene raccomandato solo se è attivo anche «Usa {spell:1856} per i danni»."
L["Use {spell:1856} for Damage"] = "Usa {spell:1856} per i danni"
L["Recommends {spell:1856} during the fight, then {spell:703} from the {spell:1784} it gives, while {spell:703}'s effect is not on the target. Even when off, {spell:1856} follows a missed {spell:14278} if you have it."] = "Raccomanda {spell:1856} durante il combattimento, poi {spell:703} dalla {spell:1784} che concede, finché l'effetto di {spell:703} non è attivo sul bersaglio. Anche se disattivato, {spell:1856} segue un {spell:14278} mancato, se lo hai."
L["Prioritise {spell:5171}"] = "Dai priorità a {spell:5171}"
L["Refreshes {spell:5171} before your damage finishers."] = "Rinnova {spell:5171} prima delle mosse finali di danno."
L["Combat (wowsims.com)"] = "Combattimento (wowsims.com)"
L["Assassination (wowsims.com)"] = "Assassinio (wowsims.com)"
L["Subtlety (wowsims.com)"] = "Scaltrezza (wowsims.com)"
