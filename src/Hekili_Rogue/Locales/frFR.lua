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
L["Keeps {spell:8647} on the target and holds your other finishers while it needs refreshing, for when your raid assigns it to you."] = "Maintient {spell:8647} sur la cible et retient tes autres coups de grâce tant qu'il faut la renouveler, quand ton raid te l'attribue."
L["Start in {spell:1784}"] = "Commencer en {spell:1784}"
L["Recommends {spell:1784} before the pull."] = "Recommande {spell:1784} avant le pull."
L["Use {spell:8676} Opener"] = "Ouvrir avec {spell:8676}"
L["Opens the fight with {spell:8676} when you start in {spell:1784}. While on, {spell:1856} is not used for damage."] = "Ouvre le combat par une {spell:8676} quand vous commencez en {spell:1784}. Tant que c'est activé, {spell:1856} n'est pas utilisé pour les dégâts."
L["Use {spell:1856} for Damage"] = "Utiliser {spell:1856} pour les dégâts"
L["Recommends {spell:1856} during the fight for its damage, then {spell:8676} from the {spell:1784} it gives with {spell:14079}; without it, {spell:703} only if its effect is not already on the target. Off: neither."] = "Recommande {spell:1856} pendant le combat pour ses dégâts, puis, depuis le {spell:1784} qu'elle donne, {spell:8676} avec {spell:14079} ; sans lui, {spell:703} seulement si son effet n'est pas déjà actif sur la cible. Désactivé : ni l'un ni l'autre."
L["Prioritise {spell:5171}"] = "Prioriser {spell:5171}"
L["Refreshes {spell:5171} before your damage finishers."] = "Renouvelle {spell:5171} avant tes coups de grâce de dégâts."
L["Combat (wowsims.com)"] = "Combat (wowsims.com)"
L["Assassination (wowsims.com)"] = "Assassinat (wowsims.com)"
L["Subtlety (wowsims.com)"] = "Finesse (wowsims.com)"
