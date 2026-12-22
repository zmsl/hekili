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
L["You Are Stealthed"] = "Vous êtes camouflé"
L["Yes while you are stealthed."] = "Oui tant que vous êtes camouflé."
L["You are stealthed"] = "Vous êtes camouflé"
L["You are not stealthed"] = "Vous n’êtes pas camouflé"
L["Stealth Time Left"] = "Temps de camouflage restant"
L["The time until you are no longer stealthed; 0 while you are not."] = "Le temps avant que vous ne soyez plus camouflé ; 0 tant que vous ne l’êtes pas."
L["Stealthed"] = "Camouflé"
L["Whether you are hidden by one of these: {spell:1784}, {spell:1856}."] = "Si l’un de ces effets vous cache : {spell:1784}, {spell:1856}."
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
L["{spell:5171} Minimum Energy"] = "Énergie minimale pour {spell:5171}"
L["With {spell:1316709}, waits for this much energy before {spell:5171}. Helps on long fights, costs on short ones. The default matches the simulated rotation."] = "Avec {spell:1316709}, attend d’avoir autant d’énergie avant {spell:5171}. Utile sur les longs combats, coûteux sur les courts. La valeur par défaut correspond à la rotation simulée."
L["{spell:5171} Combo Point Cap"] = "Plafond de points de combo de {spell:5171}"
L["With {spell:1316709}, casts {spell:5171} at up to this many combo points. The default matches the simulated rotation."] = "Avec {spell:1316709}, lance {spell:5171} avec au plus ce nombre de points de combo. La valeur par défaut correspond à la rotation simulée."
L["{spell:5171} Only With Bleeds"] = "{spell:5171} avec saignements"
L["With {spell:1316709}, casts {spell:5171} only while {spell:703}, {spell:1316709} and {spell:1943} are all on the target. The default matches the simulated rotation."] = "Avec {spell:1316709}, lance {spell:5171} uniquement si {spell:703}, {spell:1316709} et {spell:1943} sont tous sur la cible. La valeur par défaut correspond à la rotation simulée."
L["{item:7676} During {spell:1316709}"] = "{item:7676} pendant {spell:1316709}"
L["With {spell:1316709}, uses {item:7676} at 25 energy or less while {spell:1316709} is on the target and you have fewer than 3 combo points, in place of its usual timing. The default matches the simulated rotation."] = "Avec {spell:1316709}, utilise {item:7676} à 25 points d’énergie ou moins quand {spell:1316709} est sur la cible et que vous avez moins de 3 points de combo, au lieu de son moment habituel. La valeur par défaut correspond à la rotation simulée."
L["{item:7676} Only During {spell:1259812}"] = "{item:7676} seulement sous {spell:1259812}"
L["With {spell:1259812}, uses {item:7676} only while {spell:1259812} is active. The default matches the simulated rotation."] = "Avec {spell:1259812}, n’utilise {item:7676} que pendant {spell:1259812}. La valeur par défaut correspond à la rotation simulée."
L["{spell:1329283} Energy Cap"] = "Plafond d’énergie de {spell:1329283}"
L["Uses {spell:1329283} only at or below this much energy. 110 removes the cap. The default matches the simulated rotation."] = "Utilise {spell:1329283} uniquement à cette énergie ou moins. 110 supprime le plafond. La valeur par défaut correspond à la rotation simulée."
L["No Wait for {spell:5171} or {spell:1316709}"] = "Sans attendre {spell:5171} ou {spell:1316709}"
L["Uses your trinkets, racial abilities and the other cooldowns the priority saves for {spell:5171} or {spell:1316709} as soon as they are ready. The default matches the simulated rotation."] = "Utilise vos bijoux, techniques raciales et les autres recharges que la priorité garde pour {spell:5171} ou {spell:1316709} dès qu’ils sont prêts. La valeur par défaut correspond à la rotation simulée."
L["{spell:14185} Energy Cap"] = "Plafond d’énergie de {spell:14185}"
L["Uses {spell:14185} only at or below this much energy. The default matches the simulated rotation."] = "Utilise {spell:14185} uniquement à cette énergie ou moins. La valeur par défaut correspond à la rotation simulée."
L["{spell:14185} After {spell:1856}"] = "{spell:14185} après {spell:1856}"
L["Also waits for {spell:1856} to be on cooldown before {spell:14185}. The default matches the simulated rotation."] = "Attend aussi que {spell:1856} soit en recharge avant {spell:14185}. La valeur par défaut correspond à la rotation simulée."
L["{spell:5171} waits for full energy. For long boss fights; costs on short ones."] = "{spell:5171} attend l'énergie maximale. Pour les longs combats de boss ; moins bon sur les courts."
L["Combat (wowsims.com)"] = "Combat (wowsims.com)"
L["Assassination (wowsims.com)"] = "Assassinat (wowsims.com)"
L["Subtlety (wowsims.com)"] = "Finesse (wowsims.com)"
L["Long boss fights"] = "Longs combats de boss"
