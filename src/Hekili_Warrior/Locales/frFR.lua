-- Locales/frFR.lua
-- French (frFR) translation of Hekili Forever (Hekili_Warrior). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Warrior", "frFR")
if not L then
    return
end

-- Hekili_Warrior/Warrior.lua
L["Arms"] = "Armes"
L["Fury"] = "Fureur"
L["Protection"] = "Protection"
L["Change Stance"] = "Changer de posture"
L["Changes your stance in the forecast. Class modules use it, not priorities."] = "Change votre posture dans la prévision. Pour les modules de classe, pas pour les priorités."
L["Stances"] = "Postures"
L["Rage Kept on Stance Change"] = "Rage après changement de posture"
L["The rage you would still have if you changed stance now."] = "La rage qu’il vous resterait si vous changiez de posture maintenant."
L["{spell:5308} Phase"] = "Phase : {spell:5308}"
L["Yes while the health of your target is low enough for this ability: {spell:5308}."] = "Oui tant que la vie de votre cible est assez basse pour cette technique : {spell:5308}."
L["Target"] = "Cible"
L["Your target is low enough for this ability: {spell:5308}"] = "La vie de votre cible est assez basse pour cette technique : {spell:5308}"
L["Your target is not low enough for this ability: {spell:5308}"] = "La vie de votre cible n’est pas assez basse pour cette technique : {spell:5308}"
L["Time to Main Hand Swing"] = "Temps avant le coup de main droite"
L["The time until your main hand swings again."] = "Le temps avant le prochain coup de votre main droite."
L["Weapon Swings"] = "Coups d’arme"
L["Time to Off Hand Swing"] = "Temps avant le coup de main gauche"
L["The time until your off hand swings again; 3600 with no weapon there."] = "Le temps avant le prochain coup de votre main gauche ; 3600 si elle ne tient pas d’arme."
L["Rage"] = "Rage"
L["The rage at which {spell:78} and {spell:845} are queued."] = "La rage à partir de laquelle les techniques {spell:78} et {spell:845} sont mises en attente."
L["Rotation"] = "Rotation"
L["Which abilities the priority recommends."] = "Les techniques que la priorité recommande."
L["None: never uses {spell:7386}. Help: stacks {spell:7386} to 5 on a single target. Maintain: also refreshes it before it runs out."] = "Aucun : n'utilise jamais {spell:7386}. Aider : cumule {spell:7386} jusqu'à 5 sur une seule cible. Maintenir : le renouvelle aussi avant qu'il n'expire."
L["None"] = "Aucun"
L["Help"] = "Aider"
L["Maintain"] = "Maintenir"
L["{spell:7384} Weaving"] = "Intercaler {spell:7384}"
L["Swaps to {spell:2457} for {spell:7384} when it becomes usable, then back to {spell:2458}."] = "Passe en {spell:2457} pour {spell:7384} dès qu'elle est utilisable, puis revient en {spell:2458}."
L["{spell:78} Threshold"] = "Seuil de {spell:78}"
L["{spell:78} is queued once your rage is at or above this."] = "La technique {spell:78} est mise en attente dès que votre rage atteint ou dépasse cette valeur."
L["{spell:78} Threshold (Cooldowns Away)"] = "Seuil de {spell:78} (recharges)"
L["While neither {spell:23881} nor {spell:1680} is ready within one GCD, {spell:78} is queued once your rage is above this."] = "Tant que les techniques {spell:23881} et {spell:1680} ne sont pas prêtes avant un temps de recharge global, la technique {spell:78} est mise en attente dès que votre rage dépasse cette valeur."
L["{spell:845} Threshold"] = "Seuil de {spell:845}"
L["With more than one enemy, {spell:845} is queued once your rage is at or above this."] = "Avec plus d'un ennemi, la technique {spell:845} est mise en attente dès que votre rage atteint ou dépasse cette valeur."
L["Use {spell:1719}"] = "Utiliser {spell:1719}"
L["Recommends {spell:1719} when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it. Only with Stance Dance on."] = "Recommande {spell:1719} quand une autre utilisation tient encore dans le combat ou que le combat va finir, et y aligne vos temps de recharge raciaux et de bijoux. Seulement avec la danse des postures activée."
L["Stance Dance"] = "Danse des postures"
L["Fights from {spell:2457}. On: leaves {spell:2458} at once for {spell:7384} or {spell:772}, and lets {spell:1719} swap to {spell:2458}. Off: goes back to {spell:2457} only when nothing else is ready."] = "Combat en {spell:2457}. Activé : quitte {spell:2458} aussitôt pour {spell:7384} ou {spell:772}, et laisse {spell:1719} passer en {spell:2458}. Désactivé : ne revient en {spell:2457} que lorsque rien d'autre n'est prêt."
L["Recommends {spell:1719} when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it."] = "Recommande {spell:1719} quand une autre utilisation tient encore dans le combat ou que le combat va finir, et y aligne vos temps de recharge raciaux et de bijoux."
L["{spell:5308} Swap"] = "Changement pour {spell:5308}"
L["Below 20% target health, swaps to {spell:2458} for {spell:5308}. Off: stays in {spell:71}."] = "Quand la cible passe sous 20 %, passe en {spell:2458} pour {spell:5308}. Désactivé : reste en {spell:71}."
L["Recommends {spell:1719} below 20% target health, in {spell:2458} (turn on {spell:5308} Swap)."] = "Recommande {spell:1719} quand la cible est sous 20 %, en {spell:2458} (activez Changement pour {spell:5308})."
L["{spell:772} Weave"] = "Intercaler {spell:772}"
L["Swaps to {spell:2457} to keep {spell:772} on a single target outside {spell:5308} range, then back to {spell:2458}."] = "Passe en {spell:2457} pour maintenir {spell:772} sur une seule cible hors de la phase {spell:5308}, puis revient en {spell:2458}."
L["Maintain {spell:1160}"] = "Maintenir {spell:1160}"
L["Keep {spell:1160} on the target, as a raid tank does. Off: the priority never shows it."] = "Maintient {spell:1160} sur la cible, comme un tank de raid. Désactivé : la priorité ne le montre jamais."
L["Maintain {spell:6343}"] = "Maintenir {spell:6343}"
L["Keep {spell:6343}'s slow on the target, recasting it only when it is missing (that includes the levels before {spell:12294}). Off: the priority never shows {spell:6343}."] = "Maintient le ralentissement de {spell:6343} sur la cible et ne le relance que quand il manque (y compris aux niveaux avant {spell:12294}). Désactivé : la priorité ne montre jamais {spell:6343}."
L["Protection (wowsims.com)"] = "Protection (wowsims.com)"
L["Fury (wowsims.com)"] = "Fureur (wowsims.com)"
L["Arms (wowsims.com)"] = "Armes (wowsims.com)"
L["Fury 2H (wowsims.com)"] = "Fureur deux mains (wowsims.com)"
