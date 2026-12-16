-- Locales/frFR.lua
-- French (frFR) translation of Hekili Forever (Hekili_Rogue). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Rogue", "frFR")
if not L then
    return
end

-- Hekili_Rogue/Rogue.lua
L["Assassination"] = "Assassinat"
L["Combat"] = "Combat"
L["Subtlety"] = "Finesse"
L["Rotation"] = "Rotation"
L["Which abilities the priority recommends."] = "Les techniques que la priorité recommande."
L["Use {spell:53}"] = "Utiliser {spell:53}"
L["Builds combo points with {spell:53}, keeps {spell:16511} on the target and spends 4 combo points on {spell:2098}, for a dagger in your main hand."] = "Génère des points de combo avec {spell:53}, maintient {spell:16511} sur la cible et dépense 4 points de combo en {spell:2098}, pour une dague en main droite."
L["Use {spell:8647}"] = "Utiliser {spell:8647}"
L["Keeps {spell:8647} on the target and holds your other finishers while it needs refreshing, for when your raid assigns it to you."] = "Maintient {spell:8647} sur la cible et retient vos autres coups de grâce tant qu'il faut la renouveler, quand votre raid vous l'attribue."
L["Start in {spell:1784}"] = "Commencer en {spell:1784}"
L["Recommends {spell:1784} before the pull."] = "Recommande {spell:1784} avant le pull."
L["Use {spell:8676} Opener"] = "Ouvrir avec {spell:8676}"
L["Opens the fight with {spell:8676} when you start in {spell:1784}. While on, {spell:703} is suggested only if Use {spell:1856} for Damage is on too."] = "Ouvre le combat par une {spell:8676} quand vous commencez en {spell:1784}. Tant que c'est activé, {spell:703} n'est recommandé que si « Utiliser {spell:1856} pour les dégâts » est aussi activé."
L["Use {spell:1856} for Damage"] = "Utiliser {spell:1856} pour les dégâts"
L["Recommends {spell:1856} during the fight, then {spell:703} from the {spell:1784} it gives, while {spell:703}'s effect is not on the target. Even when off, {spell:1856} follows a missed {spell:14278} if you have it."] = "Recommande {spell:1856} pendant le combat, puis {spell:703} depuis le {spell:1784} qu'elle donne, tant que l'effet de {spell:703} n'est pas actif sur la cible. Même désactivé, {spell:1856} suit une {spell:14278} ratée si vous l'avez."
L["Prioritise {spell:5171}"] = "Prioriser {spell:5171}"
L["Refreshes {spell:5171} before your damage finishers."] = "Renouvelle {spell:5171} avant vos coups de grâce de dégâts."
L["Combat (wowsims.com)"] = "Combat (wowsims.com)"
L["Assassination (wowsims.com)"] = "Assassinat (wowsims.com)"
L["Subtlety (wowsims.com)"] = "Finesse (wowsims.com)"
