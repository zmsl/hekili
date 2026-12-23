-- Locales/frFR.lua
-- French (frFR) translation of Hekili Forever (Hekili). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili", "frFR")
if not L then
    return
end

-- Hekili/UI/MultilineEditor.lua
L["Values"] = "Valeurs"
L["Usage: %s"] = "Utilisation : %s"

-- Hekili/Engine/Sim/State.lua
L["%s placed on hold until end of combat."] = "%s mis en attente jusqu’à la fin du combat."
L["%s placed on hold."] = "%s mis en attente."
L["%s hold removed."] = "%s n’est plus en attente."

-- Hekili/Engine/Sim/Events.lua
L["%s does not have any Hekili Forever modules loaded (yet).\nWatch for updates."] =
    "%s n’a (encore) aucun module Hekili Forever chargé.\nGardez un œil sur les mises à jour."
L["Hekili Forever is designed for level %s content.\nIt may not work as expected below level %s."] =
    "Hekili Forever est conçu pour le contenu de niveau %s.\nEn dessous du niveau %s, il peut ne pas fonctionner comme prévu."

-- Hekili/Engine/Schema/Spec/Abilities.lua
-- L["R%d"] = ""
L["Interrupts"] = "Interruptions"
L["Cooldowns"] = "Temps de recharge"
L["Defensives"] = "Défensifs"

-- Hekili/Engine/Schema/Spec/Packs.lua
L["The %s priority was retired; a spec that used it now runs %s."] =
    "La priorité %s a été retirée ; une spécialisation qui l’utilisait exécute maintenant %s."
L["The |cFFFFD100%s|r priority was updated."] = "La priorité |cFFFFD100%s|r a été mise à jour."
L["The |cFFFFD100%s|r and |cFFFFD100%s|r priorities were updated."] =
    "Les priorités |cFFFFD100%s|r et |cFFFFD100%s|r ont été mises à jour."
L["The %s, and |cFFFFD100%s|r priorities were updated."] =
    "Les priorités %s et |cFFFFD100%s|r ont été mises à jour."
L["The |cFFFFD100%s|r priority was reverted."] = "La priorité |cFFFFD100%s|r a été rétablie."
L["The |cFFFFD100%s|r and |cFFFFD100%s|r priorities were reverted."] =
    "Les priorités |cFFFFD100%s|r et |cFFFFD100%s|r ont été rétablies."
L["The %s, and |cFFFFD100%s|r priorities were reverted."] = "Les priorités %s et |cFFFFD100%s|r ont été rétablies."
L["Default"] = "Par défaut"
L["Enter a name."] = "Saisissez un nom."
L["That name is already taken."] = "Ce nom est déjà pris."
L["No specialization."] = "Aucune spécialisation."
L["No such preset."] = "Ce préréglage n’existe pas."
L["This preset was made by a newer Hekili; update Hekili to import it."] =
    "Ce préréglage a été créé par une version plus récente de Hekili ; mettez Hekili à jour pour l’importer."
L["This is not a preset."] = "Ce n’est pas un préréglage."
L["This preset cannot be upgraded yet."] = "Ce préréglage ne peut pas encore être mis à jour."
L["Imported"] = "Importé"
L["A built-in preset is now named %s; your preset of that name is now %s."] =
    "Un préréglage intégré s’appelle désormais %s ; votre préréglage de ce nom s’appelle désormais %s."

-- Hekili/Engine/Schema/Spec/Activation.lua
L["%s: the |cFFFFD100%s|r priority, picked for you."] = "%s : la priorité |cFFFFD100%s|r, choisie pour vous."
L["%s, picked for you."] = "%s, choisie pour vous."

-- Hekili/Engine/Schema/Shared.lua
L["%s Threshold"] = "Seuil de %s"
L["%s Threshold (%s)"] = "Seuil de %s (%s)"
L["Recommend %s in the Defensives display when your health falls below this percent while in %s."] =
    "Recommande %s dans l'affichage Défensifs quand votre santé passe sous ce pourcentage en %s."
L["Recommend %s in the Defensives display when your health falls below this percent."] =
    "Recommande %s dans l'affichage Défensifs quand votre santé passe sous ce pourcentage."
L["Hekili reads your health in whole percents, and only while the game shows it in combat."] =
    "Hekili lit votre santé en pourcentages entiers, et seulement tant que le jeu l'affiche en combat."

-- Hekili/Engine/Schema/Threat.lua
L["Threat"] = "Menace"
L["Who your enemies attack, and how close you are to being attacked."] =
    "Qui vos ennemis attaquent, et à quel point vous risquez d’être attaqué."
L["Threat Level"] = "Niveau de menace"
L["How your threat stands on your target, from 0 to 3. At 3 it attacks you and will go on."] =
    "Votre menace sur votre cible, de 0 à 3. À 3, elle vous attaque et continuera."
L["Target Attacks You"] = "La cible vous attaque"
L["Yes while your target attacks you."] = "Oui tant que votre cible vous attaque."
L["Your target attacks you"] = "Votre cible vous attaque"
L["Your target does not attack you"] = "Votre cible ne vous attaque pas"
L["Target Attacks Someone Else"] = "La cible attaque quelqu’un d’autre"
L["Yes while your target attacks someone else."] = "Oui tant que votre cible attaque quelqu’un d’autre."
L["Your target attacks someone else"] = "Votre cible attaque quelqu’un d’autre"
L["Your target does not attack someone else"] = "Votre cible n’attaque pas quelqu’un d’autre"
L["Enemies on Others"] = "Ennemis sur d’autres joueurs"
L["How many enemies attack someone else."] = "Le nombre d’ennemis qui attaquent quelqu’un d’autre."

-- Hekili/Engine/Schema/AplDocs.lua
L["%s is more than %s"] = "%s vaut plus de %s"
L["%s is at least %s"] = "%s vaut au moins %s"
L["%s is less than %s"] = "%s vaut moins de %s"
L["%s is at most %s"] = "%s vaut au plus %s"
L["%s is %s"] = "%s vaut %s"
L["%s is not %s"] = "%s ne vaut pas %s"
L["%s is true"] = "%s est vrai"
L["%s is false"] = "%s est faux"
L["%s: %s is more than %s"] = "%s : %s vaut plus de %s"
L["%s: %s is at least %s"] = "%s : %s vaut au moins %s"
L["%s: %s is less than %s"] = "%s : %s vaut moins de %s"
L["%s: %s is at most %s"] = "%s : %s vaut au plus %s"
L["%s: %s is %s"] = "%s : %s vaut %s"
L["%s: %s is not %s"] = "%s : %s ne vaut pas %s"
L["%s is on"] = "%s : activé"
L["%s is off"] = "%s : désactivé"
L["You have more than %2$s %1$s"] = "%1$s : vous en avez plus de %2$s"
L["You have at least %2$s %1$s"] = "%1$s : vous en avez au moins %2$s"
L["You have less than %2$s %1$s"] = "%1$s : vous en avez moins de %2$s"
L["You have at most %2$s %1$s"] = "%1$s : vous en avez au plus %2$s"
L["You have exactly %2$s %1$s"] = "%1$s : vous en avez exactement %2$s"
L["You do not have exactly %2$s %1$s"] = "%1$s : vous n’en avez pas exactement %2$s"
L["%s has more than %s |4stack:stacks;"] = "%s a plus de %s |4cumul:cumuls;"
L["%s has at least %s |4stack:stacks;"] = "%s a au moins %s |4cumul:cumuls;"
L["%s has less than %s |4stack:stacks;"] = "%s a moins de %s |4cumul:cumuls;"
L["%s has at most %s |4stack:stacks;"] = "%s a au plus %s |4cumul:cumuls;"
L["%s has exactly %s |4stack:stacks;"] = "%s a exactement %s |4cumul:cumuls;"
L["%s does not have exactly %s |4stack:stacks;"] = "%s n’a pas exactement %s |4cumul:cumuls;"
L["%s has more than %s |4stack:stacks; on your target"] = "%s a plus de %s |4cumul:cumuls; sur votre cible"
L["%s has at least %s |4stack:stacks; on your target"] = "%s a au moins %s |4cumul:cumuls; sur votre cible"
L["%s has less than %s |4stack:stacks; on your target"] = "%s a moins de %s |4cumul:cumuls; sur votre cible"
L["%s has at most %s |4stack:stacks; on your target"] = "%s a au plus %s |4cumul:cumuls; sur votre cible"
L["%s has exactly %s |4stack:stacks; on your target"] = "%s a exactement %s |4cumul:cumuls; sur votre cible"
L["%s does not have exactly %s |4stack:stacks; on your target"] =
    "%s n’a pas exactement %s |4cumul:cumuls; sur votre cible"
L["%s has more than %s left"] = "%s : il reste plus de %s"
L["%s has at least %s left"] = "%s : il reste au moins %s"
L["%s has less than %s left"] = "%s : il reste moins de %s"
L["%s has at most %s left"] = "%s : il reste au plus %s"
L["%s has exactly %s left"] = "%s : il reste exactement %s"
L["%s does not have exactly %s left"] = "%s : il ne reste pas exactement %s"
L["%s has more than %s left on your target"] = "%s sur votre cible : il reste plus de %s"
L["%s has at least %s left on your target"] = "%s sur votre cible : il reste au moins %s"
L["%s has less than %s left on your target"] = "%s sur votre cible : il reste moins de %s"
L["%s has at most %s left on your target"] = "%s sur votre cible : il reste au plus %s"
L["%s has exactly %s left on your target"] = "%s sur votre cible : il reste exactement %s"
L["%s does not have exactly %s left on your target"] = "%s sur votre cible : il ne reste pas exactement %s"
L["%s is ready in more than %s"] = "%s : disponible dans plus de %s"
L["%s is ready in %s or more"] = "%s : disponible dans au moins %s"
L["%s is ready in less than %s"] = "%s : disponible dans moins de %s"
L["%s is ready in %s or less"] = "%s : disponible dans au plus %s"
L["%s is ready in exactly %s"] = "%s : disponible dans exactement %s"
L["%s is not ready in exactly %s"] = "%s : pas disponible dans exactement %s"
L["The cooldown of %s is longer than %s"] = "%s : le temps de recharge dure plus de %s"
L["The cooldown of %s is %s or longer"] = "%s : le temps de recharge dure au moins %s"
L["The cooldown of %s is shorter than %s"] = "%s : le temps de recharge dure moins de %s"
L["The cooldown of %s is %s or shorter"] = "%s : le temps de recharge dure au plus %s"
L["The cooldown of %s is exactly %s"] = "%s : le temps de recharge dure exactement %s"
L["The cooldown of %s is not exactly %s"] = "%s : le temps de recharge ne dure pas exactement %s"
L["%s takes more than %s to cast"] = "%s : l’incantation dure plus de %s"
L["%s takes at least %s to cast"] = "%s : l’incantation dure au moins %s"
L["%s takes less than %s to cast"] = "%s : l’incantation dure moins de %s"
L["%s takes at most %s to cast"] = "%s : l’incantation dure au plus %s"
L["%s takes exactly %s to cast"] = "%s : l’incantation dure exactement %s"
L["%s does not take exactly %s to cast"] = "%s : l’incantation ne dure pas exactement %s"
L["You last used %s more than %s ago"] = "%s : dernière utilisation il y a plus de %s"
L["You last used %s at least %s ago"] = "%s : dernière utilisation il y a au moins %s"
L["You last used %s less than %s ago"] = "%s : dernière utilisation il y a moins de %s"
L["You last used %s at most %s ago"] = "%s : dernière utilisation il y a au plus %s"
L["You last used %s exactly %s ago"] = "%s : dernière utilisation il y a exactement %s"
L["You did not last use %s exactly %s ago"] = "%s : la dernière utilisation ne remonte pas à exactement %s"
L["The talent %s has more than %s |4rank:ranks;"] = "Le talent %s a plus de %s |4rang:rangs;"
L["The talent %s has at least %s |4rank:ranks;"] = "Le talent %s a au moins %s |4rang:rangs;"
L["The talent %s has less than %s |4rank:ranks;"] = "Le talent %s a moins de %s |4rang:rangs;"
L["The talent %s has at most %s |4rank:ranks;"] = "Le talent %s a au plus %s |4rang:rangs;"
L["The talent %s has exactly %s |4rank:ranks;"] = "Le talent %s a exactement %s |4rang:rangs;"
L["The talent %s does not have exactly %s |4rank:ranks;"] = "Le talent %s n’a pas exactement %s |4rang:rangs;"
L["%s is on more than %s |4enemy:enemies;"] = "%s est sur plus de %s |4ennemi:ennemis;"
L["%s is on at least %s |4enemy:enemies;"] = "%s est sur au moins %s |4ennemi:ennemis;"
L["%s is on less than %s |4enemy:enemies;"] = "%s est sur moins de %s |4ennemi:ennemis;"
L["%s is on at most %s |4enemy:enemies;"] = "%s est sur au plus %s |4ennemi:ennemis;"
L["%s is on exactly %s |4enemy:enemies;"] = "%s est sur exactement %s |4ennemi:ennemis;"
L["%s is not on exactly %s |4enemy:enemies;"] = "%s n’est pas sur exactement %s |4ennemi:ennemis;"
L["You face more than %s |4enemy:enemies;"] = "Vous affrontez plus de %s |4ennemi:ennemis;"
L["You face at least %s |4enemy:enemies;"] = "Vous affrontez au moins %s |4ennemi:ennemis;"
L["You face less than %s |4enemy:enemies;"] = "Vous affrontez moins de %s |4ennemi:ennemis;"
L["You face at most %s |4enemy:enemies;"] = "Vous affrontez au plus %s |4ennemi:ennemis;"
L["You face exactly %s |4enemy:enemies;"] = "Vous affrontez exactement %s |4ennemi:ennemis;"
L["You do not face exactly %s |4enemy:enemies;"] = "Vous n’affrontez pas exactement %s |4ennemi:ennemis;"
L["The fight ends in more than %s"] = "Le combat se termine dans plus de %s"
L["The fight ends in %s or more"] = "Le combat se termine dans au moins %s"
L["The fight ends in less than %s"] = "Le combat se termine dans moins de %s"
L["The fight ends in %s or less"] = "Le combat se termine dans au plus %s"
L["The fight ends in exactly %s"] = "Le combat se termine dans exactement %s"
L["The fight does not end in exactly %s"] = "Le combat ne se termine pas dans exactement %s"
L["You have been in combat for more than %s"] = "Vous êtes en combat depuis plus de %s"
L["You have been in combat for %s or more"] = "Vous êtes en combat depuis au moins %s"
L["You have been in combat for less than %s"] = "Vous êtes en combat depuis moins de %s"
L["You have been in combat for %s or less"] = "Vous êtes en combat depuis au plus %s"
L["You have been in combat for exactly %s"] = "Vous êtes en combat depuis exactement %s"
L["You have not been in combat for exactly %s"] = "Vous n’êtes pas en combat depuis exactement %s"
L["The global cooldown ends in more than %s"] = "Le temps de recharge global se termine dans plus de %s"
L["The global cooldown ends in %s or more"] = "Le temps de recharge global se termine dans au moins %s"
L["The global cooldown ends in less than %s"] = "Le temps de recharge global se termine dans moins de %s"
L["The global cooldown ends in %s or less"] = "Le temps de recharge global se termine dans au plus %s"
L["The global cooldown ends in exactly %s"] = "Le temps de recharge global se termine dans exactement %s"
L["The global cooldown does not end in exactly %s"] = "Le temps de recharge global ne se termine pas dans exactement %s"
L["Your target dies in more than %s"] = "Votre cible meurt dans plus de %s"
L["Your target dies in %s or more"] = "Votre cible meurt dans au moins %s"
L["Your target dies in less than %s"] = "Votre cible meurt dans moins de %s"
L["Your target dies in %s or less"] = "Votre cible meurt dans au plus %s"
L["Your target dies in exactly %s"] = "Votre cible meurt dans exactement %s"
L["Your target does not die in exactly %s"] = "Votre cible ne meurt pas dans exactement %s"
L["%s is up"] = "Vous avez %s"
L["%s is not up"] = "Vous n’avez pas %s"
L["%s is on your target"] = "Votre cible a %s"
L["%s is not on your target"] = "Votre cible n’a pas %s"
L["%s is off cooldown"] = "%s n’est pas en recharge"
L["%s is on cooldown"] = "%s est en recharge"
L["You know %s"] = "Vous connaissez %s"
L["You do not know %s"] = "Vous ne connaissez pas %s"
L["You have %s"] = "Vous avez %s"
L["You do not have %s"] = "Vous n’avez pas %s"
L["The window %s is closed"] = "La fenêtre %s est fermée"
L["The window %s is open"] = "La fenêtre %s est ouverte"
L["Your pet is out"] = "Votre familier est là"
L["Your pet is not out"] = "Votre familier n’est pas là"
L["%s is out"] = "%s est là"
L["%s is not out"] = "%s n’est pas là"
L["Stacks"] = "Cumuls"
L["Its stacks now; 0 while it is not up."] = "Ses cumuls maintenant ; 0 tant que l’effet n’est pas actif."
L["Max Stacks"] = "Cumuls max"
L["The most stacks it can have."] = "Le nombre de cumuls maximal."
L["Ticks Done"] = "Tics effectués"
L["How many times it has ticked."] = "Le nombre de tics déjà effectués."
L["Ticks Left"] = "Tics restants"
L["How many ticks are still to come."] = "Le nombre de tics encore à venir."
L["Tick Time"] = "Durée d’un tic"
L["The time between two ticks."] = "Le temps entre deux tics."
L["Is Up"] = "Actif"
L["Yes while it is up."] = "Oui tant que l’effet est actif."
L["Is Not Up"] = "Pas actif"
L["Yes while it is not up."] = "Oui tant que l’effet n’est pas actif."
L["Ticking"] = "Fait des tics"
L["Yes while it is up, the same as Is Up."] = "Oui tant que l’effet est actif, comme Actif."
L["Refreshable"] = "Renouvelable"
L["Yes when it is not up, or has less than 30 percent of its duration left."] =
    "Oui quand l’effet n’est pas actif, ou qu’il lui reste moins de 30 pour cent de sa durée."
L["%s can be refreshed"] = "Vous pouvez renouveler %s"
L["%s cannot be refreshed yet"] = "Vous ne pouvez pas encore renouveler %s"
L["At Max Stacks"] = "Cumuls au maximum"
L["Yes while it has the most stacks it can have."] = "Oui tant que l’effet a tous ses cumuls possibles."
L["%s has all its stacks"] = "%s a tous ses cumuls"
L["%s does not have all its stacks"] = "%s n’a pas tous ses cumuls"
L["Stack Percent"] = "Pourcentage de cumuls"
L["Its stacks as a share of the most it can have."] = "Ses cumuls en proportion du maximum possible."
L["Value"] = "Valeur"
L["The number the effect carries; 0 while it is not up."] =
    "Le nombre que porte l’effet ; 0 tant qu’il n’est pas actif."
L["Value of All Stacks"] = "Valeur de tous les cumuls"
L["Its value times its stacks."] = "Sa valeur multipliée par ses cumuls."
L["Time Left"] = "Temps restant"
L["The time until it ends; 0 while it is not up."] = "Le temps avant la fin ; 0 tant que l’effet n’est pas actif."
L["Duration"] = "Durée"
L["How long it lasts in full."] = "La durée totale de l’effet."
L["Time to Refreshable"] = "Temps avant renouvelable"
L["The time until less than 30 percent of its duration is left."] =
    "Le temps avant qu’il reste moins de 30 pour cent de la durée."
L["Time to Next Tick"] = "Temps avant le prochain tic"
L["The time until it ticks again; 3600 while it is not up."] =
    "Le temps avant le tic suivant ; 3600 tant que l’effet n’est pas actif."
L["Yes while it is on your target."] = "Oui tant que l’effet est sur votre cible."
L["Yes while it is not on your target."] = "Oui tant que l’effet n’est pas sur votre cible."
L["The time until it ticks again; 0 while it is not up."] =
    "Le temps avant le tic suivant ; 0 tant que l’effet n’est pas actif."
L["Full Duration"] = "Durée complète"
L["How long a fresh one lasts."] = "La durée d’un effet tout juste appliqué."
L["Damage Multiplier"] = "Multiplicateur de dégâts"
L["How much your bonuses raised its damage when you applied it; 0 while it is not up."] =
    "À quel point vos bonus ont augmenté ses dégâts à l’application ; 0 tant que l’effet n’est pas actif."
L["Charges"] = "Charges"
L["The charges you have now."] = "Les charges que vous avez maintenant."
L["Max Charges"] = "Charges max"
L["The most charges it can hold."] = "Le nombre de charges maximal."
L["Recharge Time"] = "Temps de recharge d’une charge"
L["How long one charge takes to come back."] = "Le temps qu’il faut pour récupérer une charge."
L["Time to Max Charges"] = "Temps avant charges max"
L["The time until every charge is back."] = "Le temps avant que toutes les charges soient revenues."
L["Charges with Progress"] = "Charges avec progression"
L["The charges you have, plus how much of the next one is back, such as 1.5."] =
    "Vos charges, plus la part déjà revenue de la suivante, par exemple 1.5."
L["Ready"] = "Disponible"
L["Yes when it is off cooldown, or when you do not know it; no while it is switched off."] =
    "Oui quand la technique n’est pas en recharge ou que vous ne la connaissez pas ; non tant qu’elle est désactivée."
L["Expected Time Left"] = "Temps restant prévu"
L["The time until it is ready, at the speed its cooldown has run so far."] =
    "Le temps avant qu’elle soit disponible, au rythme actuel de sa recharge."
L["Expected Length"] = "Durée prévue"
L["How long its cooldown lasts, at the speed it has run so far."] =
    "La durée de son temps de recharge, au rythme suivi jusqu’ici."
L["Cooldown Length"] = "Durée de recharge"
L["How long its cooldown lasts in full."] = "La durée totale de son temps de recharge."
L["Known"] = "Connue"
L["Yes when you have learned it."] = "Oui quand vous l’avez apprise."
L["Owned"] = "Possédé"
L["Yes when you have it and can use it."] = "Oui quand vous avez l’objet et pouvez l’utiliser."
L["Cast Time"] = "Temps d’incantation"
L["How long it takes to cast; 0 when it is instant."] = "La durée de l’incantation ; 0 si elle est instantanée."
L["%s is instant"] = "%s : incantation instantanée"
L["%s is not instant"] = "%s : incantation non instantanée"
L["Time to Die"] = "Temps avant la mort"
L["The time until your target dies, as estimated; 3600 while nothing is known."] =
    "Le temps estimé avant que votre cible meure ; 3600 tant que rien n’est connu."
L["Yes when this is true of your target."] = "Oui quand ceci est vrai pour votre cible."
L["Health"] = "Vie"
L["Its health from 0 to 100, as estimated."] = "Sa vie estimée, de 0 à 100."
L["Max Health"] = "Vie max"
L["Always 100: the game hides the real number."] = "Toujours 100 : le jeu cache le vrai nombre."
L["Health Percent"] = "Pourcentage de vie"
L["Its health as a percentage of its full health."] = "Sa vie en pourcentage de sa vie maximale."
L["%s was your last cast"] = "Votre dernière incantation est %s"
L["%s was not your last cast"] = "Votre dernière incantation n’est pas %s"
L["Out"] = "Présent"
L["Yes while your pet is out."] = "Oui tant que votre familier est là."
L["Length"] = "Durée"
L["How long your global cooldown lasts now."] = "La durée actuelle de votre temps de recharge global."
L["One Pet Is Out"] = "Un familier est là"
L["Yes while the pet of that name is out."] = "Oui tant que le familier de ce nom est là."
L["Buff"] = "Amélioration"
L["An effect on you."] = "Un effet sur vous."
L["Cast by You"] = "Lancé par vous"
L["Yes when you cast it."] = "Oui quand c’est vous qui l’avez lancé."
L["%s was cast by you"] = "%s vient de vous"
L["%s was not cast by you"] = "%s ne vient pas de vous"
L["Can Trigger"] = "Peut se déclencher"
L["Yes when enough time has passed for it to trigger again."] =
    "Oui quand assez de temps est passé pour un nouveau déclenchement."
L["%s can trigger again"] = "%s peut se déclencher à nouveau"
L["%s cannot trigger again yet"] = "%s ne peut pas encore se déclencher à nouveau"
L["Time to Next Trigger"] = "Temps avant déclenchement"
L["The time until it can trigger again."] = "Le temps avant que l’effet puisse se déclencher à nouveau."
L["Cooldown Left"] = "Recharge restante"
L["The time until the ability of the same name is ready."] =
    "Le temps avant que la technique du même nom soit disponible."
L["Last Gained"] = "Dernier gain"
L["When you last gained it, counted from the start of combat."] =
    "Quand vous l’avez obtenu pour la dernière fois, compté depuis le début du combat."
L["Last Ended"] = "Dernière fin"
L["When it last ended, counted from the start of combat."] =
    "Quand l’effet s’est terminé pour la dernière fois, compté depuis le début du combat."
L["Debuff"] = "Affaiblissement"
L["An effect on your target."] = "Un effet sur votre cible."
L["Damage over Time"] = "Dégâts sur la durée"
L["An effect on your target, the same as Debuff."] = "Un effet sur votre cible, comme Affaiblissement."
L["Enemies with Debuff"] = "Ennemis affaiblis"
L["How many enemies have your effect on them."] = "Le nombre d’ennemis qui portent votre effet."
L["Cooldown"] = "Recharge"
L["When an ability is ready again."] = "Quand une technique est à nouveau disponible."
L["The time until it is ready; 0 when it is."] = "Le temps avant qu’elle soit disponible ; 0 quand elle l’est."
L["Ability"] = "Technique"
L["One of your abilities: what it costs, how long it takes, and whether you can use it."] =
    "Une de vos techniques : ce qu’elle coûte, combien de temps elle prend et si vous pouvez l’utiliser."
L["Switched Off"] = "Désactivée"
L["Yes when it is switched off in the options or by a toggle."] =
    "Oui quand elle est désactivée dans les options ou par une bascule."
L["%s is switched off"] = "La technique %s est désactivée"
L["%s is not switched off"] = "La technique %s n’est pas désactivée"
L["Ready to Use"] = "Utilisable"
L["Yes when you can use it now; one that costs energy or focus counts when it will be ready within the forecast."] =
    "Oui quand vous pouvez l’utiliser maintenant ; si elle coûte de l’énergie ou de la focalisation, aussi quand elle sera disponible dans la prévision."
L["%s is usable soon enough"] = "%s : utilisable assez tôt"
L["%s is not usable soon enough"] = "%s : pas utilisable assez tôt"
L["In Range"] = "À portée"
L["Yes when your target is in its range, or it has none."] =
    "Oui quand votre cible est à portée, ou que la technique n’a pas de portée."
L["Your target is in range of %s"] = "Votre cible est à portée : %s"
L["Your target is out of range of %s"] = "Votre cible est hors de portée : %s"
L["In Flight"] = "En vol"
L["Yes while it is on its way to your target."] = "Oui tant qu’elle est en route vers votre cible."
L["%s is on its way to your target"] = "%s est en route vers votre cible"
L["%s is not on its way to your target"] = "%s n’est pas en route vers votre cible"
L["Being Used"] = "En cours d’utilisation"
L["Yes while you cast it, and until the global cooldown it started ends."] =
    "Oui pendant que vous la lancez, et jusqu’à la fin du temps de recharge global qu’elle déclenche."
L["You are using %s"] = "Vous utilisez %s"
L["You are not using %s"] = "Vous n’utilisez pas %s"
L["Being Channeled"] = "En canalisation"
L["Yes while you channel it."] = "Oui pendant que vous la canalisez."
L["You are channeling %s"] = "Vous canalisez %s"
L["You are not channeling %s"] = "Vous ne canalisez pas %s"
L["Cost"] = "Coût"
L["What it costs you now."] = "Ce qu’elle vous coûte maintenant."
L["Cost as a Negative"] = "Coût en négatif"
L["Its cost as a number below 0."] = "Son coût sous forme de nombre inférieur à 0."
L["Damage"] = "Dégâts"
L["The damage the class module gives it; 1 when it gives none."] =
    "Les dégâts que lui donne le module de classe ; 1 s’il n’en donne pas."
L["Critical Strike Chance"] = "Chances de coup critique"
L["The chance that it strikes critically."] = "Les chances qu’elle inflige un coup critique."
L["Time to Use"] = "Temps d’utilisation"
L["Its cast time or its global cooldown, whichever is longer."] =
    "Son temps d’incantation ou son temps de recharge global, selon le plus long."
L["Time Until Used"] = "Temps avant la fin d’utilisation"
L["The time until its cast and its global cooldown are over; 0 while you do not use it."] =
    "Le temps avant la fin de l’incantation et du temps de recharge global ; 0 tant que vous ne l’utilisez pas."
L["Channel Time Left"] = "Canalisation restante"
L["The time until your channel of it ends; 0 while you do not channel it."] =
    "Le temps avant la fin de votre canalisation ; 0 tant que vous ne la canalisez pas."
L["Travel Time"] = "Temps de trajet"
L["How long it flies to your target."] = "Le temps qu’elle met à atteindre votre cible."
L["Time to Hit"] = "Temps avant l’impact"
L["The time until it reaches your target; 0 while it is not in flight."] =
    "Le temps avant qu’elle atteigne votre cible ; 0 tant qu’elle n’est pas en vol."
L["Effect Time Left"] = "Temps restant de l’effet"
L["The time its effect has left on your target."] = "Le temps qu’il reste à son effet sur votre cible."
L["Global Cooldown"] = "Temps de recharge global"
L["The global cooldown it starts."] = "Le temps de recharge global qu’elle déclenche."
L["Time to Ready"] = "Temps avant utilisation"
L["The time until you can use it, waiting for its cost too; 999 when you cannot."] =
    "Le temps avant de pouvoir l’utiliser, son coût compris ; 999 quand c’est impossible."
L["The time until its cooldown ends."] = "Le temps avant la fin de son temps de recharge."
L["Time Since Use"] = "Temps depuis l’utilisation"
L["The time since you last used it."] = "Le temps depuis votre dernière utilisation."
L["Last Used"] = "Dernière utilisation"
L["When you last used it, counted from the start of combat."] =
    "Quand vous l’avez utilisée pour la dernière fois, compté depuis le début du combat."
L["Talent"] = "Talent"
L["One of your talents."] = "Un de vos talents."
L["Taken"] = "Choisi"
L["Yes when you have at least one point in it."] = "Oui quand vous y avez mis au moins un point."
L["You have the talent %s"] = "Vous avez le talent %s"
L["You do not have the talent %s"] = "Vous n’avez pas le talent %s"
L["Rank"] = "Rang"
L["Your points in it; 0 when you have none."] = "Vos points dans ce talent ; 0 quand vous n’en avez pas."
L["Setting"] = "Réglage"
L["An option of your specialization, as you set it."] =
    "Une option de votre spécialisation, telle que vous l’avez réglée."
L["Variable"] = "Variable"
L["A value this priority works out itself, in its Set Variable entries."] =
    "Une valeur que cette priorité calcule elle-même, dans ses entrées Définir une variable."
L["Toggle"] = "Bascule"
L["One of the Hekili switches, such as Cooldowns."] = "Une des bascules de Hekili, par exemple Temps de recharge."
L["Rotation Window"] = "Fenêtre de rotation"
L["A stretch of time the priority opens and closes itself, with steps in order."] =
    "Une période que la priorité ouvre et ferme elle-même, avec des étapes dans l’ordre."
L["Open"] = "Ouverte"
L["Yes while it is open."] = "Oui tant qu’elle est ouverte."
L["Closed"] = "Fermée"
L["Yes while it is closed."] = "Oui tant qu’elle est fermée."
L["Finished"] = "Terminée"
L["Yes when it is open and all its steps are done."] =
    "Oui quand elle est ouverte et que toutes ses étapes sont faites."
L["The window %s is finished"] = "La fenêtre %s est terminée"
L["The window %s is not finished"] = "La fenêtre %s n’est pas terminée"
L["The time until it closes; 0 while it is closed."] = "Le temps avant sa fermeture ; 0 tant qu’elle est fermée."
L["Time Open"] = "Ouverte depuis"
L["How long it has been open."] = "Depuis combien de temps elle est ouverte."
L["Step"] = "Étape"
L["The number of the step that comes next; 0 while it is closed."] =
    "Le numéro de l’étape suivante ; 0 tant qu’elle est fermée."
L["Next Step"] = "Étape suivante"
L["Yes when this ability is the step that comes next."] = "Oui quand cette technique est l’étape suivante."
L["%2$s is next in the window %1$s"] = "%2$s est l’étape suivante de la fenêtre %1$s"
L["%2$s is not next in the window %1$s"] = "%2$s n’est pas l’étape suivante de la fenêtre %1$s"
L["Last Ability"] = "Dernière technique"
L["Yes when this was the last ability you used. With a number, so many uses back: 1 is the last."] =
    "Oui quand c’est la dernière technique que vous avez utilisée. Avec un nombre, autant d’utilisations en arrière : 1 est la dernière."
L["Last on Global Cooldown"] = "Dernière avec GCD"
L["The same as Last Ability, counting only abilities on the global cooldown."] =
    "Comme Dernière technique, mais ne compte que les techniques avec temps de recharge global."
L["%s was your last cast on the global cooldown"] = "Votre dernière incantation avec temps de recharge global est %s"
L["%s was not your last cast on the global cooldown"] =
    "Votre dernière incantation avec temps de recharge global n’est pas %s"
L["Last off Global Cooldown"] = "Dernière hors GCD"
L["The same as Last Ability, counting only abilities off the global cooldown."] =
    "Comme Dernière technique, mais ne compte que les techniques sans temps de recharge global."
L["%s was your last cast off the global cooldown"] = "Votre dernière incantation sans temps de recharge global est %s"
L["%s was not your last cast off the global cooldown"] =
    "Votre dernière incantation sans temps de recharge global n’est pas %s"
L["Target"] = "Cible"
L["The enemy you have targeted."] = "L’ennemi que vous avez pour cible."
L["Exists"] = "Existe"
L["Yes when you have a target."] = "Oui quand vous avez une cible."
L["You have a target"] = "Vous avez une cible"
L["You have no target"] = "Vous n’avez pas de cible"
L["Close By"] = "À proximité"
L["Yes when your target is within about 8 yd, or when its distance is not known."] =
    "Oui quand votre cible est à 8 m ou moins, environ, ou que sa distance n’est pas connue."
L["Your target is close by"] = "Votre cible est à proximité"
L["Your target is not close by"] = "Votre cible n’est pas à proximité"
L["Casting"] = "Incante"
L["Yes while your target casts a spell you can interrupt."] =
    "Oui pendant que votre cible incante un sort que vous pouvez interrompre."
L["Your target is casting a spell you can interrupt"] = "Votre cible incante un sort que vous pouvez interrompre"
L["Your target is not casting a spell you can interrupt"] =
    "Votre cible n’incante pas de sort que vous pouvez interrompre"
L["Moving"] = "En mouvement"
L["Yes while your target moves; no in combat, where the game hides it."] =
    "Oui tant que votre cible se déplace ; non en combat, car le jeu le cache."
L["Your target is moving"] = "Votre cible se déplace"
L["Your target is not moving"] = "Votre cible ne se déplace pas"
L["Time to Die Known"] = "Temps avant la mort connu"
L["Yes when there is an estimate of when your target dies."] =
    "Oui quand il existe une estimation du moment où votre cible meurt."
L["It is known when your target dies"] = "On sait quand votre cible meurt"
L["It is not known when your target dies"] = "On ne sait pas quand votre cible meurt"
L["Targets You"] = "Vous prend pour cible"
L["Yes while your target has you as its target."] = "Oui tant que votre cible vous a pour cible."
L["Your target is targeting you"] = "Votre cible vous prend pour cible"
L["Your target is not targeting you"] = "Votre cible ne vous prend pas pour cible"
L["Is a Boss"] = "Est un boss"
L["Your target is a boss"] = "Votre cible est un boss"
L["Your target is not a boss"] = "Votre cible n’est pas un boss"
L["Is Not a Boss"] = "N’est pas un boss"
L["Yes when your target is not a boss."] = "Oui quand votre cible n’est pas un boss."
L["Is Dead"] = "Est morte"
L["Your target is dead"] = "Votre cible est morte"
L["Your target is not dead"] = "Votre cible n’est pas morte"
L["Is a Training Dummy"] = "Est un mannequin d’entraînement"
L["Your target is a training dummy"] = "Votre cible est un mannequin d’entraînement"
L["Your target is not a training dummy"] = "Votre cible n’est pas un mannequin d’entraînement"
L["Is a Player"] = "Est un joueur"
L["Your target is a player"] = "Votre cible est un joueur"
L["Your target is not a player"] = "Votre cible n’est pas un joueur"
L["Is Friendly"] = "Est amicale"
L["Your target is friendly"] = "Votre cible est amicale"
L["Your target is not friendly"] = "Votre cible n’est pas amicale"
L["Is in Your Party"] = "Est dans votre groupe"
L["Your target is in your party"] = "Votre cible est dans votre groupe"
L["Your target is not in your party"] = "Votre cible n’est pas dans votre groupe"
L["Is in Your Raid"] = "Est dans votre raid"
L["Your target is in your raid"] = "Votre cible est dans votre raid"
L["Your target is not in your raid"] = "Votre cible n’est pas dans votre raid"
L["Is a Demon"] = "Est un démon"
L["Your target is a demon"] = "Votre cible est un démon"
L["Your target is not a demon"] = "Votre cible n’est pas un démon"
L["Is Undead"] = "Est un mort-vivant"
L["Your target is undead"] = "Votre cible est un mort-vivant"
L["Your target is not undead"] = "Votre cible n’est pas un mort-vivant"
L["Creature Type"] = "Type de créature"
L["What your target is, as a word such as 'beast'; 'unknown' while the game hides it."] =
    "Ce qu’est votre cible, avec un mot comme 'beast' ; 'unknown' tant que le jeu le cache."
L["Class"] = "Classe"
L["The class of your target, when it is a player."] = "La classe de votre cible, quand c’est un joueur."
L["Level"] = "Niveau"
L["The level of your target."] = "Le niveau de votre cible."
L["Other Enemies"] = "Autres ennemis"
L["How many enemies there are besides your target."] = "Le nombre d’ennemis en plus de votre cible."
L["NPC ID"] = "ID de PNJ"
L["The number the game knows this kind of enemy by."] = "Le numéro sous lequel le jeu connaît ce type d’ennemi."
L["Distance"] = "Distance"
L["About how many yards away your target is: the middle of the measured range."] =
    "À combien de mètres se trouve environ votre cible : le milieu de l’intervalle mesuré."
L["Nearest Distance"] = "Distance minimale"
L["Your target is at least this many yards away."] = "Votre cible est au moins à ce nombre de mètres."
L["Farthest Distance"] = "Distance maximale"
L["Your target is at most this many yards away."] = "Votre cible est au plus à ce nombre de mètres."
L["Within %s"] = "À %s ou moins"
L["Yes when your target is at most this many yards away, or when its distance is not known."] =
    "Oui quand votre cible est au plus à ce nombre de mètres, ou que sa distance n’est pas connue."
L["Your target is within %s yd"] = "Votre cible est à %s m ou moins"
L["Your target may be farther than %s yd"] = "Votre cible est peut-être à plus de %s m"
L["Outside %s"] = "À %s ou plus"
L["Yes when your target is at least this many yards away, or when its distance is not known."] =
    "Oui quand votre cible est au moins à ce nombre de mètres, ou que sa distance n’est pas connue."
L["Your target is %s yd away or more"] = "Votre cible est à %s m ou plus"
L["Your target may be closer than %s yd"] = "Votre cible est peut-être à moins de %s m"
L["From %s to %s Away"] = "À une distance de %s à %s"
L["Yes when your target is this many yards away, or when its distance is not known."] =
    "Oui quand votre cible est à ce nombre de mètres, ou que sa distance n’est pas connue."
L["Your target is %s to %s yd away"] = "Votre cible est à une distance de %s à %s m"
L["Your target may be closer than %s yd or farther than %s yd"] =
    "Votre cible est peut-être à moins de %s m ou à plus de %s m"
L["Time to %s%% Health"] = "Temps avant %s%% de vie"
L["The time until the health of your target falls this low, as estimated."] =
    "Le temps estimé avant que la vie de votre cible descende aussi bas."
L["Effect on It"] = "Effet sur elle"
L["Pet"] = "Familier"
L["Your pet, or one of your pets by its name."] = "Votre familier, ou un de vos familiers par son nom."
L["Alive"] = "En vie"
L["Yes while your pet is out and alive."] = "Oui tant que votre familier est là et en vie."
L["Your pet is alive"] = "Votre familier est en vie"
L["Your pet is not alive"] = "Votre familier n’est pas en vie"
L["Dead"] = "Mort"
L["Yes while your pet is dead."] = "Oui tant que votre familier est mort."
L["Your pet is dead"] = "Votre familier est mort"
L["Your pet is not dead"] = "Votre familier n’est pas mort"
L["Mana"] = "Mana"
L["The mana your pet has."] = "Le mana de votre familier."
L["Rage"] = "Rage"
L["The rage your pet has."] = "La rage de votre familier."
L["Pet Focus"] = "Focalisation du familier"
L["The focus your pet has."] = "La focalisation de votre familier."
L["Energy"] = "Énergie"
L["The energy your pet has."] = "L’énergie de votre familier."
L["One Pet Is Not Out"] = "Un familier n’est pas là"
L["Yes while the pet of that name is not out."] = "Oui tant que le familier de ce nom n’est pas là."
L["Time Left for One Pet"] = "Temps restant d’un familier"
L["The time until the pet of that name leaves."] = "Le temps avant que le familier de ce nom parte."
L["Count of One Pet"] = "Nombre d’un familier"
L["How many pets of that name are out."] = "Le nombre de familiers de ce nom présents."
L["The short cooldown most abilities share."] = "Le court temps de recharge que partagent la plupart des techniques."
L["The time until your global cooldown ends; 0 when it is over."] =
    "Le temps avant la fin de votre temps de recharge global ; 0 quand il est terminé."
L["The global cooldown is over"] = "Le temps de recharge global est terminé"
L["The global cooldown is not over"] = "Le temps de recharge global n’est pas terminé"
L["For This Entry"] = "Pour cette entrée"
L["How long the global cooldown of this entry's ability lasts."] =
    "La durée du temps de recharge global de la technique de cette entrée."
L["Enemies"] = "Ennemis"
L["How many enemies you fight now. The modes for one target count 1; AoE counts at least 3, or your specialization's own number."] =
    "Le nombre d’ennemis que vous combattez maintenant. Les modes pour une seule cible comptent 1 ; AoE compte au moins 3, ou le nombre propre à votre spécialisation."
L["Combat Time"] = "Temps de combat"
L["The time since combat started; 0 out of combat."] = "Le temps depuis le début du combat ; 0 hors combat."
L["You are not in combat"] = "Vous n’êtes pas en combat"
L["You are in combat"] = "Vous êtes en combat"
L["Fight Time Left"] = "Temps restant du combat"
L["The time until the fight ends, as estimated; a very high number while nothing is known."] =
    "Le temps estimé avant la fin du combat ; un nombre très élevé tant que rien n’est connu."
L["Fight Time Left Known"] = "Temps restant du combat connu"
L["Yes when there is an estimate of when the fight ends."] = "Oui quand il existe une estimation de la fin du combat."
L["It is known when the fight ends"] = "On sait quand le combat se termine"
L["It is not known when the fight ends"] = "On ne sait pas quand le combat se termine"
L["You Are Moving"] = "Vous vous déplacez"
L["Yes while your character moves."] = "Oui tant que votre personnage se déplace."
L["You are moving"] = "Vous vous déplacez"
L["You are standing still"] = "Vous êtes immobile"
L["Amount"] = "Quantité"
L["The best guess of what you have now. The game hides most resources."] =
    "La meilleure estimation de ce que vous avez maintenant. Le jeu cache la plupart des ressources."
L["Percent"] = "Pourcentage"
L["The best guess of what you have, as a percentage of your maximum."] =
    "La meilleure estimation de ce que vous avez, en pourcentage de votre maximum."
L["One of your resources. The game hides most of them, so there is a lowest, a highest and a best guess."] =
    "Une de vos ressources. Le jeu cache la plupart d’entre elles : il y a donc une valeur minimale, une maximale et une meilleure estimation."
L["Lowest Amount"] = "Quantité minimale"
L["The least you can have now. Test this one before you spend, so the ability never comes up short."] =
    "Le minimum que vous pouvez avoir maintenant. Testez cette valeur avant de dépenser, pour ne jamais manquer de ressource."
L["Highest Amount"] = "Quantité maximale"
L["The most you can have now. Test this one before you gain, so nothing goes to waste."] =
    "Le maximum que vous pouvez avoir maintenant. Testez cette valeur avant de gagner, pour ne rien gaspiller."
L["Maximum"] = "Maximum"
L["The most you can hold."] = "Le plus que vous pouvez avoir."
L["Missing"] = "Manque"
L["How much is missing to your maximum, by the best guess."] =
    "Ce qu’il manque jusqu’à votre maximum, selon la meilleure estimation."
L["Regeneration"] = "Régénération"
L["How much you regenerate per second."] = "Ce que vous régénérez par seconde."
L["Lowest Percent"] = "Pourcentage minimal"
L["The least you can have now, as a percentage of your maximum."] =
    "Le minimum que vous pouvez avoir maintenant, en pourcentage de votre maximum."
L["Highest Percent"] = "Pourcentage maximal"
L["The most you can have now, as a percentage of your maximum."] =
    "Le maximum que vous pouvez avoir maintenant, en pourcentage de votre maximum."
L["Percent Missing"] = "Pourcentage manquant"
L["How much is missing, as a percentage of your maximum."] = "Ce qu’il manque, en pourcentage de votre maximum."
L["Is Known"] = "Est connue"
L["Yes while its value can be read. Health counts as full while it cannot."] =
    "Oui tant que sa valeur peut être lue. Sinon, la vie compte comme pleine."
L["The value of %s is known"] = "La valeur est connue : %s"
L["The value of %s is not known"] = "La valeur n’est pas connue : %s"
L["Time to Maximum"] = "Temps avant le maximum"
L["The time until you are at your maximum."] = "Le temps avant d’atteindre votre maximum."
L["Time to %s"] = "Temps avant %s"
L["The time until you have this much."] = "Le temps avant d’en avoir autant."
L["Totems"] = "Totems"
L["Fire Totem"] = "Totem de Feu"
L["Yes while your fire totem stands."] = "Oui tant que votre totem de Feu est en place."
L["Your fire totem is up"] = "Votre totem de Feu est en place"
L["Your fire totem is not up"] = "Votre totem de Feu n’est pas en place"
L["Fire Totem Time Left"] = "Temps restant du totem de Feu"
L["The time until your fire totem is gone."] = "Le temps avant que votre totem de Feu disparaisse."
L["Earth Totem"] = "Totem de Terre"
L["Yes while your earth totem stands."] = "Oui tant que votre totem de Terre est en place."
L["Your earth totem is up"] = "Votre totem de Terre est en place"
L["Your earth totem is not up"] = "Votre totem de Terre n’est pas en place"
L["Earth Totem Time Left"] = "Temps restant du totem de Terre"
L["The time until your earth totem is gone."] = "Le temps avant que votre totem de Terre disparaisse."
L["Water Totem"] = "Totem d’Eau"
L["Yes while your water totem stands."] = "Oui tant que votre totem d’Eau est en place."
L["Your water totem is up"] = "Votre totem d’Eau est en place"
L["Your water totem is not up"] = "Votre totem d’Eau n’est pas en place"
L["Water Totem Time Left"] = "Temps restant du totem d’Eau"
L["The time until your water totem is gone."] = "Le temps avant que votre totem d’Eau disparaisse."
L["Air Totem"] = "Totem d’Air"
L["Yes while your air totem stands."] = "Oui tant que votre totem d’Air est en place."
L["Your air totem is up"] = "Votre totem d’Air est en place"
L["Your air totem is not up"] = "Votre totem d’Air n’est pas en place"
L["Air Totem Time Left"] = "Temps restant du totem d’Air"
L["The time until your air totem is gone."] = "Le temps avant que votre totem d’Air disparaisse."
L["Your totems, one of each element."] = "Vos totems, un par élément."
L["Main Hand Speed"] = "Vitesse de la main droite"
L["The time between two swings of your main hand."] = "Le temps entre deux coups de votre main droite."
L["Weapon Swings"] = "Coups d’arme"
L["Off Hand Speed"] = "Vitesse de la main gauche"
L["The time between two swings of your off hand; 0 with no weapon there."] =
    "Le temps entre deux coups de votre main gauche ; 0 si elle ne tient pas d’arme."
L["The time until your channel ends; 0 while you do not channel."] =
    "Le temps avant la fin de votre canalisation ; 0 tant que vous ne canalisez pas."
L["Own Effect Refreshable"] = "Effet propre renouvelable"
L["Yes when the effect of this entry's ability is not up, or has less than 30 percent of its duration left."] =
    "Oui quand l’effet de la technique de cette entrée n’est pas actif, ou qu’il lui reste moins de 30 pour cent de sa durée."
L["Own Effect Time Left"] = "Temps restant de l’effet propre"
L["The time until the effect of this entry's ability ends; 0 while it is not up."] =
    "Le temps avant la fin de l’effet de la technique de cette entrée ; 0 tant qu’il n’est pas actif."
L["Own Effect Is Up"] = "Effet propre actif"
L["Yes while the effect of this entry's ability is up."] =
    "Oui tant que l’effet de la technique de cette entrée est actif."
L["Yes in a boss fight, and while your target is a boss."] =
    "Oui pendant un combat de boss et tant que votre cible est un boss."
L["Combat"] = "Combat"
L["When combat started, on the game's clock; 0 out of combat."] =
    "Le moment où le combat a commencé, selon l’horloge du jeu ; 0 hors combat."
L["Your level."] = "Votre niveau."
L["Any Of"] = "Au moins une de"
L["One of the checks is enough. Checks joined with & count as one."] =
    "Une seule des vérifications suffit. Celles reliées par & comptent pour une."
L["All Of"] = "Toutes"
L["Every check must be true."] = "Chaque vérification doit être vraie."
L["Not"] = "Non"
L["Turns a check around: true when it is false. Put brackets after it when the check starts with one."] =
    "Inverse une vérification : vrai quand elle est fausse. Ajoutez des parenthèses après si la vérification commence par l’une d’elles."
L["Only One Of"] = "Une seule de"
L["True when exactly one of the two is true. Put brackets around both sides."] =
    "Vrai quand une seule des deux est vraie. Mettez des parenthèses autour des deux côtés."
L["Equal To"] = "Égal à"
L["True when both sides are the same."] = "Vrai quand les deux côtés sont identiques."
L["Both True or Both False"] = "Toutes deux vraies ou fausses"
L["Compares yes with yes only, never two numbers. Use = to compare numbers."] =
    "Compare seulement oui avec oui, jamais deux nombres. Utilisez = pour comparer des nombres."
L["Not Equal To"] = "Différent de"
L["True when the two sides differ."] = "Vrai quand les deux côtés sont différents."
L["Less Than"] = "Moins de"
L["True when the left side is smaller."] = "Vrai quand le côté gauche est plus petit."
L["At Most"] = "Au plus"
L["True when the left side is smaller or the same."] = "Vrai quand le côté gauche est plus petit ou égal."
L["More Than"] = "Plus de"
L["True when the left side is larger."] = "Vrai quand le côté gauche est plus grand."
L["At Least"] = "Au moins"
L["True when the left side is larger or the same."] = "Vrai quand le côté gauche est plus grand ou égal."
L["Plus"] = "Plus"
L["Adds the two."] = "Additionne les deux."
L["Minus"] = "Moins"
L["Takes the right side away from the left."] = "Retire le côté droit du côté gauche."
L["Times"] = "Multiplié par"
L["Multiplies the two."] = "Multiplie les deux."
L["Divided By"] = "Divisé par"
L["Divides the left side by the right."] = "Divise le côté gauche par le droit."
L["Remainder"] = "Reste"
L["What is left after dividing the left side by the right. It is not a percentage."] =
    "Ce qui reste après la division du côté gauche par le droit. Ce n’est pas un pourcentage."
L["Larger Of"] = "Le plus grand de"
L["Gives the larger of the two. On its left the whole calculation counts, on its right only the next value."] =
    "Donne le plus grand des deux. À gauche, tout le calcul compte ; à droite, seulement la valeur suivante."
L["Smaller Of"] = "Le plus petit de"
L["Gives the smaller of the two. On its left the whole calculation counts, on its right only the next value."] =
    "Donne le plus petit des deux. À gauche, tout le calcul compte ; à droite, seulement la valeur suivante."
L["Without Sign"] = "Sans signe"
L["Makes a number below 0 count as one above it."] =
    "Compte un nombre inférieur à 0 comme s’il était supérieur à 0."
L["Target Swaps"] = "Changements de cible"
L["Movement"] = "Déplacement"
L["Timing"] = "Moment"
L["Channeled Spells"] = "Sorts canalisés"
L["The operation decides what it can be."] = "L’opération décide de ce que cela peut être."
L["Enabled"] = "Activé"
L["When off, this entry is never recommended."] = "Si désactivé, cette entrée n’est jamais recommandée."
L["What this entry recommends."] = "Ce que cette entrée recommande."
L["Action List to Run"] = "Liste d’actions à exécuter"
L["The action list this entry runs."] = "La liste d’actions que cette entrée exécute."
L["Test Conditions Immediately"] = "Tester les conditions immédiatement"
L["The conditions must hold now, not only later in the forecast."] =
    "Les conditions doivent être remplies maintenant, pas seulement plus tard dans la prévision."
L["Additional Immediate Criteria"] = "Critères immédiats supplémentaires"
L["Tested first, and it must hold now. Only then are the conditions tested."] =
    "Testé en premier, et doit être rempli maintenant. Les conditions ne sont testées qu’ensuite."
L["Variable Name"] = "Nom de la variable"
L["The name other entries read it by. Use lower case letters, digits and _."] =
    "Le nom sous lequel les autres entrées la lisent. Utilisez des lettres minuscules, des chiffres et _."
L["Operation"] = "Opération"
L["What happens to the variable. It decides what Value can be."] =
    "Ce qui arrive à la variable. Cela décide de ce que peut être Valeur."
L["Set Value"] = "Définir la valeur"
L["Store the value."] = "Enregistre la valeur."
L["Set Value If..."] = "Définir la valeur si..."
L["Store the value when the conditions hold, else the other value."] =
    "Enregistre la valeur quand les conditions sont remplies, sinon l’autre valeur."
L["Reset to Default"] = "Réinitialiser par défaut"
L["Put the variable back to Value, or to Default when Value is empty."] =
    "Remet la variable à Valeur, ou à Par défaut quand Valeur est vide."
L["Add Value"] = "Ajouter la valeur"
L["Add the value."] = "Ajoute la valeur."
L["Subtract Value"] = "Soustraire la valeur"
L["Take the value away."] = "Retire la valeur."
L["Multiply Value"] = "Multiplier la valeur"
L["Multiply by the value."] = "Multiplie par la valeur."
L["Divide Value"] = "Diviser la valeur"
L["Divide by the value."] = "Divise par la valeur."
L["Modulo of Value"] = "Modulo de la valeur"
L["Keep the remainder after dividing by the value."] = "Garde le reste de la division par la valeur."
L["Raise Value to X Power"] = "Élever la valeur à la puissance X"
L["Raise to the power of the value."] = "Élève à la puissance de la valeur."
L["Minimum of Values"] = "Minimum des valeurs"
L["Keep the smaller of the two."] = "Garde le plus petit des deux."
L["Maximum of Values"] = "Maximum des valeurs"
L["Keep the larger of the two."] = "Garde le plus grand des deux."
L["Floor of Value"] = "Arrondi inférieur"
L["Round down. Uses no value."] = "Arrondit vers le bas. N’utilise pas de valeur."
L["Ceiling of Value"] = "Arrondi supérieur"
L["Round up. Uses no value."] = "Arrondit vers le haut. N’utilise pas de valeur."
L["The value to store or to calculate with."] = "La valeur à enregistrer ou à utiliser dans le calcul."
L["Value when Conditions are Not Met"] = "Valeur si les conditions ne sont pas remplies"
L["Used instead of Value when the conditions do not hold."] =
    "Utilisée à la place de Valeur quand les conditions ne sont pas remplies."
L["Used when Value is empty."] = "Utilisée quand Valeur est vide."
L["Pool for Next Entry"] = "Accumuler pour l’entrée suivante"
L["Wait until you can afford the next entry, instead of moving on to cheaper ones."] =
    "Attend que vous puissiez payer l’entrée suivante, au lieu de passer à de moins chères."
L["Extra Pooling"] = "Accumulation en plus"
L["Save up this much more than the next entry costs."] =
    "Garde cette quantité en plus de ce que coûte l’entrée suivante."
L["Wait Time"] = "Temps d’attente"
L["How long to wait, in seconds."] = "Combien de temps attendre, en secondes."
L["Potion"] = "Potion"
L["The potion to use."] = "La potion à utiliser."
L["Buff Name"] = "Nom de l’amélioration"
L["The buff to remove."] = "L’amélioration à retirer."
L["Action Name"] = "Nom de l’action"
L["The channel to stop."] = "La canalisation à arrêter."
L["Window Name"] = "Nom de la fenêtre"
L["The rotation window to open or close."] = "La fenêtre de rotation à ouvrir ou à fermer."
L["Conditions"] = "Conditions"
L["When this entry may be recommended. Empty means always."] =
    "Quand cette entrée peut être recommandée. Vide veut dire toujours."
L["The entry you can use soonest is recommended. When two are ready together, the upper one is."] =
    "L’entrée que vous pouvez utiliser le plus tôt est recommandée. Si deux sont disponibles en même temps, c’est celle du haut."
L["Cycle Targets"] = "Parcourir les cibles"
L["Recommend a swap when your target has the ability's effect and another enemy does not."] =
    "Recommande de changer de cible quand votre cible a l’effet de la technique et qu’un autre ennemi ne l’a pas."
L["Max Cycle Targets"] = "Cibles parcourues max"
L["Stop swapping once this many enemies have the effect."] =
    "Ne change plus de cible dès que ce nombre d’ennemis a l’effet."
L["Target Condition"] = "Condition de cible"
L["Which enemy this entry is for. If your current target meets this, the entry is for it. If not, but another enemy does, Hekili suggests a target swap. Otherwise the entry is skipped.\n\nVery little can be detected on enemies you are not targeting: health in steps of 5%, an estimated time to die, level, whether it is a boss, and the debuffs you gave an enemy while it was your target. Hekili cannot show which enemy it means, and it does not leave out enemies under crowd control."] =
    "L’ennemi que vise cette entrée. Si votre cible actuelle remplit cette condition, l’entrée est pour elle. Sinon, si un autre ennemi la remplit, Hekili suggère de changer de cible. Autrement, l’entrée est ignorée.\n\nOn ne peut détecter que très peu de choses sur les ennemis que vous ne ciblez pas : la vie par paliers de 5%, un temps avant la mort estimé, le niveau, si c’est un boss, et les affaiblissements que vous avez appliqués à un ennemi pendant qu’il était votre cible. Hekili ne peut pas montrer de quel ennemi il s’agit et n’écarte pas les ennemis sous contrôle de foule."
L["Target swaps need Allow Target Swaps and enemy nameplates. Health and time to die are known for up to four other enemies, time to die only after 10 to 25 seconds. If this entry asks for one that is not known, it suggests no swap.\n\nHekili remembers your debuffs, it cannot see them on other enemies. It misses one from an area spell on an enemy you never targeted, and in dungeons it forgets an enemy whose nameplate disappears. It may then suggest a swap to an enemy that still has your debuff."] =
    "Les changements de cible exigent « Autoriser les changements de cible » et les barres d’info des adversaires. La vie et le temps avant la mort sont connus pour quatre autres ennemis au plus, le temps avant la mort seulement après 10 à 25 secondes. Si cette entrée demande une valeur qui n’est pas connue, elle ne suggère aucun changement.\n\nHekili se souvient de vos affaiblissements, il ne peut pas les voir sur les autres ennemis. Il manque celui qu’un sort de zone a appliqué à un ennemi que vous n’avez jamais ciblé et, dans les donjons, il oublie un ennemi dont la barre d’info disparaît. Il peut alors suggérer de passer à un ennemi qui a encore votre affaiblissement."
L["Other Target Only"] = "Autre cible uniquement"
L["Recommend this only for another enemy, never for your current target."] =
    "Recommande ceci seulement pour un autre ennemi, jamais pour votre cible actuelle."
L["Cycle Aura"] = "Aura pour changer de cible"
L["Swap to a target without this effect, instead of the ability's own."] =
    "Change pour une cible sans cet effet, au lieu de celui de la technique elle-même."
L["Check Movement"] = "Vérifier le déplacement"
L["Recommend this only while your movement matches the setting below it."] =
    "Recommande ceci seulement si votre déplacement correspond au réglage en dessous."
L["Whether you must move or stand still for this entry."] =
    "Si vous devez vous déplacer ou rester immobile pour cette entrée."
L["Only while you move."] = "Seulement pendant que vous vous déplacez."
L["Stationary"] = "Immobile"
L["Only while you stand still."] = "Seulement pendant que vous êtes immobile."
L["Use Off GCD"] = "Utiliser hors GCD"
L["Can be recommended while the global cooldown runs."] = "Peut être recommandée pendant le temps de recharge global."
L["Use While Casting"] = "Utiliser en incantant"
L["Can be recommended while you cast."] = "Peut être recommandée pendant que vous incantez."
L["Only an instant ability can. One with a cast time still waits for your cast to end."] =
    "Seule une technique instantanée le peut. Une autre attend toujours la fin de votre incantation."
L["During Channel"] = "En canalisant"
L["Only while you channel, and only for an ability that can be used during a channel."] =
    "Seulement pendant que vous canalisez, et seulement pour une technique utilisable pendant une canalisation."
L["Entry Cooldown"] = "Recharge de l’entrée"
L["After you use the ability in combat, wait this long before this entry recommends it again."] =
    "Après avoir utilisé la technique en combat, attend ce temps avant que cette entrée la recommande à nouveau."
L["Sync With"] = "Synchroniser avec"
L["Wait until this ability is ready too."] = "Attend que cette technique soit disponible aussi."
L["Max Energy"] = "Énergie max"
L["Wait until you have enough energy for the ability's full bonus."] =
    "Attend que vous ayez assez d’énergie pour tout le bonus de la technique."
L["Focus Tier"] = "Niveau de mise en avant"
L["Timeline"] = "Chronologie"
L["Lets the entry take the Now circle of the Timeline style early. 1 goes first; 0 is off."] =
    "Laisse l’entrée prendre plus tôt le cercle Maintenant du style Chronologie. 1 passe en premier ; 0 désactive."
L["Chain Channel"] = "Enchaîner la canalisation"
L["Recommend it again once only its last tick is left, instead of after it ends."] =
    "La recommande à nouveau dès qu’il ne reste que son dernier tic, au lieu d’attendre la fin."
L["Early Chain Condition"] = "Condition pour enchaîner plus tôt"
L["While this holds, the channel may start again at any tick, not only the last."] =
    "Tant qu’elle est remplie, la canalisation peut recommencer à n’importe quel tic, pas seulement au dernier."
L["Interrupt Channel"] = "Interrompre la canalisation"
L["Another entry may stop this channel at a tick."] = "Une autre entrée peut arrêter cette canalisation à un tic."
L["Interrupt Condition"] = "Condition d’interruption"
L["Another entry may stop this channel at a tick, or when the global cooldown ends, while this holds."] =
    "Une autre entrée peut arrêter cette canalisation à un tic, ou à la fin du temps de recharge global, tant que ceci est vrai."
L["Interrupt at Once"] = "Interrompre immédiatement"
L["Stop the channel as soon as the condition holds, without waiting for a tick."] =
    "Arrête la canalisation dès que la condition est remplie, sans attendre un tic."
L["Any Entry Interrupts"] = "Toute entrée interrompt"
L["Any entry above it in the whole priority may stop this channel at once. No effect beside Interrupt Condition, or while Interrupt Channel holds."] =
    "Toute entrée placée au-dessus dans la priorité entière peut arrêter cette canalisation immédiatement. Sans effet à côté de Condition d’interruption, ou tant qu’Interrompre la canalisation est vrai."
L["Label"] = "Étiquette"
L["Text on the recommendation, while its condition holds."] =
    "Texte sur la recommandation, tant que sa condition est remplie."
L["Label Condition"] = "Condition d’étiquette"
L["The label shows only while this is true. Empty means always."] =
    "L’étiquette ne s’affiche que tant que ceci est vrai. Vide veut dire toujours."
L["Icon"] = "Icône"
L["Shown instead of the ability's own icon, while its condition holds: a texture file ID or a path."] =
    "Remplace l’icône de la technique tant que sa condition est remplie : un ID de fichier de texture ou un chemin."
L["Spell, spell:ID, item:ID or file ID"] = "Sort, spell:ID, item:ID ou ID de fichier"
L["Icon Condition"] = "Condition d’icône"
L["The icon shows only while this is true. Empty means always."] =
    "L’icône ne s’affiche que tant que ceci est vrai. Vide veut dire toujours."
L["Caption"] = "Légende"
L["A short text on the icon, up to 20 characters."] = "Un court texte sur l’icône, 20 caractères au plus."
L["Description"] = "Description"
L["Shown when you pause and point at the icon."] = "S’affiche quand vous mettez en pause et pointez l’icône."
L["Use Ability"] = "Utiliser une technique"
L["Recommends an ability or an item when its conditions hold."] =
    "Recommande une technique ou un objet quand ses conditions sont remplies."
L["Call Action List"] = "Appeler une liste d’actions"
L["Goes through another action list, then goes on here, unless something in it can be used at once."] =
    "Parcourt une autre liste d’actions, puis continue ici, sauf si quelque chose y est utilisable immédiatement."
L["Run Action List"] = "Exécuter une liste d’actions"
L["Goes through another action list and does not come back. The entries below are skipped."] =
    "Parcourt une autre liste d’actions et ne revient pas. Les entrées en dessous sont ignorées."
L["Set Variable"] = "Définir une variable"
L["Works out a value that other entries can use in their conditions."] =
    "Calcule une valeur que d’autres entrées peuvent utiliser dans leurs conditions."
L["Pool Resource"] = "Accumuler une ressource"
L["Holds back the entries below it to save up a resource, while its conditions hold."] =
    "Retient les entrées en dessous pour accumuler une ressource, tant que ses conditions sont remplies."
L["Wait"] = "Attendre"
L["Recommends nothing for a moment, then goes on."] = "Ne recommande rien pendant un moment, puis continue."
L["Use Potion"] = "Utiliser une potion"
L["Recommends the potion you choose."] = "Recommande la potion que vous choisissez."
L["Cancel Buff"] = "Annuler une amélioration"
L["Recommends that you remove one of your buffs."] = "Recommande de retirer une de vos améliorations."
L["Cancel Action"] = "Annuler une action"
L["Lets the entries below stop the channel you name."] =
    "Permet aux entrées en dessous d’arrêter la canalisation que vous indiquez."
L["Open Window"] = "Ouvrir une fenêtre"
L["Opens a rotation window, so that entries can test whether it is open."] =
    "Ouvre une fenêtre de rotation, pour que des entrées puissent tester si elle est ouverte."
L["Close Window"] = "Fermer une fenêtre"
L["Closes a rotation window before its time is up."] = "Ferme une fenêtre de rotation avant la fin de sa durée."
L["Other"] = "Autre"
L["A line such as a sequence. Only its conditions can be changed here. Change the rest in the text of the priority."] =
    "Une ligne telle qu’une séquence. Seules ses conditions peuvent être modifiées ici. Modifiez le reste dans le texte de la priorité."
L["Yes/No"] = "Oui/Non"
L["Number"] = "Nombre"
L["Whole Number"] = "Nombre entier"
L["Seconds"] = "Secondes"
L["Text"] = "Texte"
L["In seconds."] = "En secondes."
L["Counts targets."] = "Compte des cibles."
L["In points of the resource."] = "En points de la ressource."
L["All of these are true:"] = "Tout ceci est vrai :"
L["Any of these is true:"] = "Au moins un de ces points est vrai :"
L["None of these is true:"] = "Rien de ceci n’est vrai :"
L["Not all of these are true:"] = "Tout ceci n’est pas vrai à la fois :"
L["(automatic group)"] = "(groupe automatique)"
L["Always"] = "Toujours"
L["Must be a number."] = "Doit être un nombre."
L["Must be a whole number."] = "Doit être un nombre entier."
L["Must be a number of %s or more."] = "Doit être un nombre de %s ou plus."
L["Must be a number over %s."] = "Doit être un nombre supérieur à %s."
L["Must be a number of %s or less."] = "Doit être un nombre de %s ou moins."
L["Must be a number from %s to %s."] = "Doit être un nombre de %s à %s."
L["Must be a whole number of %s or more."] = "Doit être un nombre entier de %s ou plus."
L["Must be a whole number over %s."] = "Doit être un nombre entier supérieur à %s."
L["Must be a whole number of %s or less."] = "Doit être un nombre entier de %s ou moins."
L["Must be a whole number from %s to %s."] = "Doit être un nombre entier de %s à %s."
L["Now %s: must be a whole number to have an effect."] =
    "Actuellement %s : doit être un nombre entier pour avoir un effet."
L["Now %s: must be %s or more to have an effect."] = "Actuellement %s : doit être de %s ou plus pour avoir un effet."
L["Now %s: must be over %s to have an effect."] = "Actuellement %s : doit être supérieur à %s pour avoir un effet."
L["Now %s: must be %s or less to have an effect."] = "Actuellement %s : doit être de %s ou moins pour avoir un effet."
L["Now %s: must be from %s to %s to have an effect."] = "Actuellement %s : doit être de %s à %s pour avoir un effet."
L["A check is missing before %s."] = "Il manque une vérification avant %s."
L["A check is missing at the end."] = "Il manque une vérification à la fin."
L["A number is missing."] = "Il manque un nombre."
L["A number is missing after %s."] = "Il manque un nombre après %s."
L["A number is missing before %s."] = "Il manque un nombre avant %s."
L["Something is missing before %s. Join two checks with & or |."] =
    "Il manque quelque chose avant %s. Reliez deux vérifications avec & ou |."
L["This bracket is never closed. Add ) where it ends."] =
    "Cette parenthèse n’est jamais fermée. Ajoutez ) là où elle se termine."
L["This bracket closes nothing. Remove it, or add ( before it."] =
    "Cette parenthèse ne ferme rien. Retirez-la, ou ajoutez ( avant."
L["Hekili cannot read %s here. Put the part it belongs to in brackets."] =
    "Hekili ne peut pas lire %s ici. Mettez entre parenthèses la partie à laquelle il appartient."
L["Hekili cannot read this 'not'. Write ! and put the check in brackets."] =
    "Hekili ne peut pas lire ce 'not'. Écrivez ! et mettez la vérification entre parenthèses."
L["Hekili cannot read %s. Remove it."] = "Hekili ne peut pas lire %s. Retirez-le."
L["Unknown name here: %s. Check its spelling."] = "Nom inconnu ici : %s. Vérifiez son orthographe."
L["The Not belongs to the bracket alone here. Put the whole check in brackets."] =
    "Ici, le Non ne porte que sur la parenthèse. Mettez toute la vérification entre parenthèses."
L["The Not belongs to the name alone here. Put the whole check in brackets."] =
    "Ici, le Non ne porte que sur le nom. Mettez toute la vérification entre parenthèses."
L["== never compares two numbers. Use = instead."] = "== ne compare jamais deux nombres. Utilisez = à la place."
L["A yes/no never equals a number. Use the name alone, or ! before it."] =
    "Un oui ou non n’est jamais égal à un nombre. Utilisez le nom seul, ou ! devant."
L["This calculation is always true here, also when it is 0. Compare it with a number."] =
    "Ce calcul est toujours vrai ici, même quand il vaut 0. Comparez-le avec un nombre."
L["^ beside other operators is not read as it looks. Put each side in brackets."] =
    "^ à côté d’autres opérateurs n’est pas lu comme il en a l’air. Mettez chaque côté entre parenthèses."
L["%s is not allowed here."] = "%s n’est pas autorisé ici."
L["A bracket is never closed in this entry. Add ) where it ends."] =
    "Une parenthèse n’est jamais fermée dans cette entrée. Ajoutez ) là où elle se termine."
L["Focus Tier must be a whole number of 0 or more, not %s."] =
    "Niveau de mise en avant doit être un nombre entier de 0 ou plus, pas %s."
L["There is no action list %s."] = "Il n’y a pas de liste d’actions %s."
L["No entry runs the action list %s."] = "Aucune entrée n’exécute la liste d’actions %s."
L["Import switches this entry off. Take these out of its text: %s."] =
    "L’import désactive cette entrée. Retirez ceci de son texte : %s."
L["A rotation window takes no conditions. With them it stops working when you press Accept."] =
    "Une fenêtre de rotation n’accepte pas de conditions. Avec elles, elle cesse de fonctionner dès que vous cliquez sur Accepter."
L["Import switches this entry off: no entry sets up the rotation window %s."] =
    "L’import désactive cette entrée : aucune entrée ne définit la fenêtre de rotation %s."
L["Caption text should be 20 characters or less."] = "Le texte de légende doit faire 20 caractères ou moins."
L["Choose something for %s."] = "Choisissez quelque chose pour %s."
L["This is no entry. Begin it with actions+=/ or actions.list+=/ and an ability."] =
    "Ce n’est pas une entrée. Commencez par actions+=/ ou actions.list+=/ et une technique."
L["Hekili does not know this and skips it."] = "Hekili ne connaît pas ceci et l’ignore."
L["An ability is missing after the =."] = "Il manque une technique après le =."
L["Too short"] = "Trop court"
L["Letters, digits and _ only"] = "Lettres, chiffres et _ uniquement"
L["Name already used"] = "Nom déjà utilisé"
L["Only one entry can set up the rotation window %s."] = "Une seule entrée peut définir la fenêtre de rotation %s."
L["No icon found. The ability's own icon is shown."] =
    "Aucune icône trouvée. L’icône de la technique elle-même est affichée."
L["Hekili cannot read this Target Condition. The entry uses only its Conditions. If it has none, it is skipped."] =
    "Hekili ne peut pas lire cette condition de cible. L’entrée n’utilise que ses conditions. Si elle n’en a pas, elle est ignorée."
L["This Target Condition has no effect: Hekili cannot compare enemies."] =
    "Cette condition de cible n’a aucun effet : Hekili ne peut pas comparer les ennemis."
L["This entry never suggests a target swap: Hekili cannot check %s for another enemy."] =
    "Cette entrée ne suggère jamais de changer de cible : Hekili ne peut pas vérifier %s pour un autre ennemi."
L["This entry never suggests a target swap: its ability is not aimed at one enemy, or Hekili cannot check whether it works on another enemy."] =
    "Cette entrée ne suggère jamais de changer de cible : sa technique ne vise pas un seul ennemi, ou Hekili ne peut pas vérifier si elle fonctionne sur un autre ennemi."
L["Hekili knows another enemy's health only in steps of 5%. Use a multiple of 5."] =
    "Hekili ne connaît la vie d’un autre ennemi que par paliers de 5%. Utilisez un multiple de 5."
L["%s sec"] = "%s s"
L["The value of %s"] = "La valeur de %s"
L["A yes/no condition."] = "Une condition par oui ou non."
L["A number or a yes/no."] = "Un nombre ou un oui ou non."
L["Category"] = "Catégorie"
L["Property"] = "Propriété"
L["Keyword"] = "Mot-clé"
L["Operator"] = "Opérateur"
L["Option"] = "Option"
L["Entry Type"] = "Type d’entrée"

-- Hekili/Engine/Sim/Targets.lua
L["Enemy nameplates are off, so in this instance Hekili Forever counts only your target. Turn on Show Enemy Nameplates and Show All Nameplates."] =
    "Les barres d’info des adversaires sont désactivées : dans cette instance, Hekili Forever ne compte que votre cible. Activez « Barres d’info des adversaires » et « Montrer toutes les barres d’info »."

-- Hekili/Options/ChatCommands.lua
L["Invalid command. Type '/hekili help' to see the available commands."] =
    "Commande invalide. Tapez « /hekili help » pour voir les commandes disponibles."
L["Target Swap minimum time to die set to %d |4second:seconds;."] =
    "Temps avant la mort minimum pour le changement de cible réglé sur %d |4seconde:secondes;."
L["|cFF00FF00ON|r"] = "|cFF00FF00ACTIVÉ|r"
L["|cFFFF0000OFF|r"] = "|cFFFF0000DÉSACTIVÉ|r"
L["Target Swap toggle set to %s."] = "Changement de cible réglé sur %s."
L["Invalid input for 'cycle'. Use 'on', 'off', leave blank to toggle, or provide a whole number from 0 to 20 to set the minimum time to die."] =
    "Valeur invalide pour 'cycle'. Utilisez 'on', 'off', rien pour basculer, ou un nombre entier de 0 à 20 pour régler le temps avant la mort minimum."
L["Invalid spec setting specified."] = "Réglage de spécialisation invalide."
L["Invalid explicit state; use 'on' or 'off'."] = "État invalide ; utilisez 'on' ou 'off'."
L["PAUSED."] = "EN PAUSE."
L["UNPAUSED."] = "REPRISE."
L["|cFFFFD100%s_%s|r is now %s."] = "|cFFFFD100%s_%s|r est maintenant %s."
L["Invalid sub-toggle specified."] = "Sous-bascule invalide."
L["|cFFFFD100%s|r is now %s."] = "|cFFFFD100%s|r est maintenant %s."
L["Invalid toggle or setting specified."] = "Bascule ou réglage invalide."
L["Your pack has been reset to default"] = "Votre pack a été réinitialisé par défaut"
L["Your UI displays have been restored to default positions and visibility."] =
    "Vos affichages ont retrouvé leur position et leur visibilité par défaut."
L["All standard toggles have been fixed (enabled), except 'mode' (unchanged)."] =
    "Toutes les bascules standard ont été réparées (activées), sauf 'mode' (inchangée)."
L["Interrupt display has been restored, set to separate mode, and interrupt tuning values reset."] =
    "L’affichage des interruptions est rétabli, en mode séparé, et ses réglages fins sont réinitialisés."
L["%s matches several settings: %s."] = "%s correspond à plusieurs réglages : %s."
L["%s was not saved: your specialization has no priority selected."] =
    "%s n'a pas été enregistré : aucune priorité n'est sélectionnée pour votre spécialisation."
L["%s set to %s."] = "%s réglé sur %s."
L["%s set to |cFF00FF00ON|r."] = "%s réglé sur |cFF00FF00ACTIVÉ|r."
L["%s set to |cFFFF0000OFF|r."] = "%s réglé sur |cFFFF0000DÉSACTIVÉ|r."
L["Invalid input. Use 'on', 'off', or leave blank to toggle for toggle settings."] =
    "Valeur invalide. Utilisez 'on', 'off', ou rien pour basculer un réglage on/off."
L["%s set to |cFF00B4FF%.2f|r."] = "%s réglé sur |cFF00B4FF%.2f|r."
L["Invalid value for %s. Must be between %.2f and %.2f."] =
    "Valeur invalide pour %s. Elle doit être comprise entre %.2f et %.2f."
L["%s set to |cFF00B4FF%s|r."] = "%s réglé sur |cFF00B4FF%s|r."
L["Invalid value for %s. Use one of: %s."] = "Valeur invalide pour %s. Utilisez l’une de : %s."
L["Your specialization has no presets."] = "Votre spécialisation n’a aucun préréglage."
L["No preset named '%s'. Presets: %s."] = "Aucun préréglage nommé '%s'. Préréglages : %s."
L["Preset %s cannot be applied yet."] = "Le préréglage %s ne peut pas encore être appliqué."
L["Preset set to |cFFFFD100%s|r; unsaved changes discarded."] =
    "Préréglage appliqué : |cFFFFD100%s|r ; modifications non enregistrées abandonnées."
L["Preset set to |cFFFFD100%s|r."] = "Préréglage appliqué : |cFFFFD100%s|r."
L["Use |cFFFFD100/hekili set|r to adjust toggles, display modes, and specialization settings via chat commands or macros.\n\n"] =
    "Utilisez |cFFFFD100/hekili set|r pour régler les bascules, les modes d’affichage et les réglages de spécialisation par commande de chat ou macro.\n\n"
L["Toggle Options:\n - |cFFFFD100cooldowns|r, |cFFFFD100potions|r, |cFFFFD100interrupts|r, |cFFFFD100movement|r, etc.\n - Example commands:\n   - Enable Cooldowns: |cFFFFD100/hek set cooldowns on|r\n   - Disable Interrupts: |cFFFFD100/hek set interrupts off|r\n   - Toggle Defensives: |cFFFFD100/hek set defensives|r\n\n"] =
    "Bascules :\n - |cFFFFD100cooldowns|r, |cFFFFD100potions|r, |cFFFFD100interrupts|r, |cFFFFD100movement|r, etc.\n - Exemples de commandes :\n   - Activer les temps de recharge : |cFFFFD100/hek set cooldowns on|r\n   - Désactiver les interruptions : |cFFFFD100/hek set interrupts off|r\n   - Basculer les défensifs : |cFFFFD100/hek set defensives|r\n\n"
L["Display Mode Control (currently |cFFFFD100%s|r):\n"] = "Mode d’affichage (actuel : |cFFFFD100%s|r) :\n"
L["unknown"] = "inconnu"
L[" - Toggle Mode: |cFFFFD100/hek set mode|r\n - Set specific mode:\n   - |cFFFFD100/hek set mode automatic|r\n   - |cFFFFD100/hek set mode single|r\n   - |cFFFFD100/hek set mode aoe|r\n   - |cFFFFD100/hek set mode dual|r\n   - |cFFFFD100/hek set mode reactive|r\n\n"] =
    " - Changer de mode : |cFFFFD100/hek set mode|r\n - Choisir un mode précis :\n   - |cFFFFD100/hek set mode automatic|r\n   - |cFFFFD100/hek set mode single|r\n   - |cFFFFD100/hek set mode aoe|r\n   - |cFFFFD100/hek set mode dual|r\n   - |cFFFFD100/hek set mode reactive|r\n\n"
L["Target Swap Setting:\n - Toggle Target Swap: |cFFFFD100/hek set cycle|r\n - Set minimum time to die for target swaps: |cFFFFD100/hek set cycle #|r (0-20)\n - Enable: |cFFFFD100/hek set cycle on|r\n - Disable: |cFFFFD100/hek set cycle off|r\n\n"] =
    "Changement de cible :\n - Basculer le changement de cible : |cFFFFD100/hek set cycle|r\n - Temps avant la mort minimum pour changer de cible : |cFFFFD100/hek set cycle #|r (0-20)\n - Activer : |cFFFFD100/hek set cycle on|r\n - Désactiver : |cFFFFD100/hek set cycle off|r\n\n"
L["Specialization Settings for %s:\n"] = "Réglages de spécialisation pour %s :\n"
L["your specialization"] = "votre spécialisation"
L["|cFF00FF00ON"] = "|cFF00FF00ACTIVÉ"
L["|cFFFF0000OFF"] = "|cFFFF0000DÉSACTIVÉ"
L[" - |cFFFFD100%s|r = |cFF00FF00%.2f|r, min: %.2f, max: %.2f\n"] =
    " - |cFFFFD100%s|r = |cFF00FF00%.2f|r, min : %.2f, max : %.2f\n"
L["N/A"] = "N/D"
L[" - |cFFFFD100%s|r = |cFF00B4FF%s|r, one of: %s\n"] = " - |cFFFFD100%s|r = |cFF00B4FF%s|r, au choix : %s\n"
L["\nExample commands for toggling specialization settings:\n - Toggle On/Off: |cFFFFD100/hek set spec %s|r\n - Enable: |cFFFFD100/hek set spec %s on|r\n - Disable: |cFFFFD100/hek set spec %s off|r\n"] =
    "\nExemples de commandes pour basculer un réglage de spécialisation :\n - Basculer : |cFFFFD100/hek set spec %s|r\n - Activer : |cFFFFD100/hek set spec %s on|r\n - Désactiver : |cFFFFD100/hek set spec %s off|r\n"
L["\nExample command for setting numeric values:\n - Set to a value within range: |cFFFFD100/hek set spec %s #|r ( %d-%d)\n"] =
    "\nExemple de commande pour une valeur numérique :\n - Choisir une valeur dans l’intervalle : |cFFFFD100/hek set spec %s #|r ( %d-%d)\n"
L["\nExample command for setting numeric values:\n - Set to a value within range: |cFFFFD100/hek set spec %s #|r ( %.1f-%.1f)\n"] =
    "\nExemple de commande pour une valeur numérique :\n - Choisir une valeur dans l’intervalle : |cFFFFD100/hek set spec %s #|r ( %.1f-%.1f)\n"
L["Other available commands:\n - |cFFFFD100/hekili priority|r - View or change priority settings\n - |cFFFFD100/hekili profile|r - View or change profiles\n - |cFFFFD100/hekili move|r - Unlock or lock the UI for positioning\n - |cFFFFD100/hekili enable|r or |cFFFFD100/hekili disable|r - Enable or disable the addon\n"] =
    "Autres commandes disponibles :\n - |cFFFFD100/hekili priority|r - Voir ou changer la priorité\n - |cFFFFD100/hekili profile|r - Voir ou changer de profil\n - |cFFFFD100/hekili move|r - Déverrouiller ou verrouiller l’interface pour la déplacer\n - |cFFFFD100/hekili enable|r ou |cFFFFD100/hekili disable|r - Activer ou désactiver l’addon\n"
L["Presets: |cFFFFD100/hek set preset name|r applies one of your specialization's presets (unsaved changes are discarded)."] =
    "Préréglages : |cFFFFD100/hek set preset nom|r applique un des préréglages de votre spécialisation (les modifications non enregistrées sont abandonnées)."
L["Addon will now gather specialization information. Select all talents and use all abilities for best results."] =
    "L’addon va maintenant collecter les infos de votre spécialisation. Choisissez tous les talents et utilisez toutes vos techniques pour de meilleurs résultats."
L["Use |cFFFFD100/hekili profile name|r to swap profiles. Valid profile names are:"] =
    "Utilisez |cFFFFD100/hekili profile nom|r pour changer de profil. Profils valides :"
L["|cFF00FF00(current)|r"] = "|cFF00FF00(actuel)|r"
L["Invalid profile name. Please choose a valid profile."] = "Nom de profil invalide. Choisissez un profil valide."
L["Set profile to |cFF00FF00%s|r."] = "Profil réglé sur |cFF00FF00%s|r."
L["Addon enabled."] = "Addon activé."
L["Addon disabled."] = "Addon désactivé."
L["Cannot unlock UI elements in combat."] = "Impossible de déverrouiller l’interface en combat."
L["UI locked."] = "Interface verrouillée."
L["UI unlocked for movement."] = "Interface déverrouillée pour le déplacement."
L["Default displays and action lists restored."] = "Affichages et listes d’actions par défaut rétablis."
L["Switched to the built-in default priority for your specialization: %s%s|r."] =
    "Passage à la priorité par défaut intégrée de votre spécialisation : %s%s|r."
L["No built-in default priority available for this specialization."] =
    "Aucune priorité par défaut intégrée pour cette spécialisation."
L["Use |cFFFFD100/hekili priority name|r to change your current specialization's priority via command-line or macro."] =
    "Utilisez |cFFFFD100/hekili priority nom|r pour changer la priorité de votre spécialisation actuelle en ligne de commande ou par macro."
L["\n\n|cFFFF0000You must have multiple priorities for your specialization to use this feature.|r"] =
    "\n\n|cFFFF0000Il vous faut plusieurs priorités pour votre spécialisation pour utiliser cette fonction.|r"
L["\nValid priority |cFFFFD100name|rs are:"] = "\n|cFFFFD100Noms|r de priorité valides :"
L["%s\n\nTo create a new priority, see |cFFFFD100/hekili|r > |cFFFFD100Priorities|r."] =
    "%s\n\nPour créer une nouvelle priorité, allez dans |cFFFFD100/hekili|r > |cFFFFD100Priorités|r."
L["Priority set to %s%s|r."] = "Priorité réglée sur %s%s|r."
L["No match found for priority '%s'.\nValid options are:"] = "Aucune priorité ne correspond à '%s'.\nChoix valides :"
L["No specializations: your class has no Hekili Forever pack."] =
    "Aucune spécialisation : votre classe n’a pas de pack Hekili Forever."
L["Specialization set to |cFFFFD100%s|r."] = "Spécialisation réglée sur |cFFFFD100%s|r."
L["No single specialization matches '%s'."] = "Aucune spécialisation unique ne correspond à '%s'."
L["Use |cFFFFD100/hekili spec name|r to choose your specialization. They are:"] =
    "Utilisez |cFFFFD100/hekili spec nom|r pour choisir votre spécialisation. Les voici :"
L[" |cFF00FF00(current)|r"] = " |cFF00FF00(actuelle)|r"
L[" (no priorities on Forever)"] = " (aucune priorité sur Forever)"

-- Hekili/Options/StyleOptions.lua
L["Primary"] = "Principal"
L["Queued"] = "En file"
L["Now"] = "Maintenant"
L["Next"] = "Suivant"
L["Lane"] = "Piste"
L["primary"] = "principale"
L["queued"] = "en file"
L["now"] = "maintenant"
L["next"] = "suivante"
L["lane"] = "piste"
L["AOE"] = "AoE"
L["Class |A:WhiteCircle-RaidBlips:16:16:0:0:%d:%d:%d|a #%s"] =
    "Classe |A:WhiteCircle-RaidBlips:16:16:0:0:%d:%d:%d|a #%s"
L["%s Icon"] = "Icône (%s)"
L["Width"] = "Largeur"
L["Specify the width of the %s icon for each display."] =
    "Règle la largeur de l’icône « %s » de chaque affichage."
L["Specify the width of the %s icon for your %s Display."] =
    "Règle la largeur de l’icône « %s » de votre affichage %s."
L["Height"] = "Hauteur"
L["Specify the height of the %s icon for each display."] =
    "Règle la hauteur de l’icône « %s » de chaque affichage."
L["Specify the height of the %s icon for your %s Display."] =
    "Règle la hauteur de l’icône « %s » de votre affichage %s."
L["Icon Zoom"] = "Zoom de l’icône"
L["Select the zoom percentage for the icon textures in this display. (Roughly 30% will trim off the default Blizzard borders.)"] =
    "Choisissez le pourcentage de zoom des textures d’icône de cet affichage. (Environ 30 % retire les bordures Blizzard par défaut.)"
L["Position"] = "Position"
L["Anchor Point"] = "Point d’ancrage"
L["X Offset"] = "Décalage X"
L["Y Offset"] = "Décalage Y"
L["Font and Style"] = "Police et style"
L["Use Lowercase"] = "En minuscules"
L["Enabled for Queued Icons"] = "Activé pour les icônes en file"
L["Use Different Settings for Queue"] = "Réglages distincts pour la file"
L["%s Font and Style"] = "Police et style (%s)"
L["Use Lowercase in Queue"] = "Minuscules dans la file"
L["Keybinds"] = "Raccourcis"
L["Options for keybinding text on displayed icons."] = "Options du texte des raccourcis sur les icônes affichées."
L["Size"] = "Taille"
L["The size of the controller button pictures, in pixels."] = "La taille des images de boutons de manette, en pixels."
L["Use %s Buttons"] = "Boutons %s"
L["%s Button Zoom"] = "Zoom des boutons %s"
L["The %s button textures generally have a significant amount of blank padding around them. Zooming in removes some of this padding to help the buttons fit on the icon.  The default is |cFFFFD1000.6|r."] =
    "Les textures de boutons %s ont en général beaucoup de marge vide autour. Zoomer retire une partie de cette marge pour que les boutons tiennent sur l’icône.  Par défaut : |cFFFFD1000.6|r."
L["Gamepad"] = "Manette"
L["Options for the controller button pictures shown for the game's gamepad action bars."] =
    "Options des images de boutons de manette affichées pour les barres d’actions manette du jeu."
L["Border"] = "Bordure"
L["Enable/disable or set the color for icon borders.\n\nYou may want to disable this if you use Masque or other tools to skin your Hekili icons."] =
    "Activez, désactivez ou choisissez la couleur des bordures d’icône.\n\nVous pouvez la désactiver si vous utilisez Masque ou un autre outil pour habiller vos icônes Hekili."
L["If enabled, each icon in this display will have a thin border."] =
    "Si activé, chaque icône de cet affichage a une fine bordure."
L["Border Thickness"] = "Épaisseur de la bordure"
L["Determines the thickness (width) of the border.  Default is 1."] =
    "Règle l’épaisseur (largeur) de la bordure.  Par défaut : 1."
L["Coloring Mode"] = "Mode de couleur"
L["Specify whether to use Class or Custom color borders.\n\nClass-colored borders will automatically change to match the class you are playing."] =
    "Choisissez des bordures de la couleur de classe ou d’une couleur personnalisée.\n\nLes bordures de couleur de classe suivent automatiquement la classe que vous jouez."
L["Specify a Custom Color"] = "Choisir une couleur"
L["Custom Color"] = "Couleur personnalisée"
L["When borders are enabled and the Coloring Mode is set to |cFFFFD100Custom Color|r, the border will use this color."] =
    "Quand les bordures sont activées et que le mode de couleur est |cFFFFD100Couleur personnalisée|r, la bordure utilise cette couleur."
L["Range"] = "Portée"
L["Preferences for range-check warnings, if desired."] = "Préférences des alertes de portée, si vous le souhaitez."
L["If enabled, the addon will provide a red warning highlight when you are not in range of your enemy."] =
    "Si activé, l’addon affiche une surbrillance rouge d’alerte quand votre ennemi est hors de portée."
L["Range Checking"] = "Vérification de portée"
L["Select the kind of range checking and range coloring to be used by this display.\n\n|cFFFFD100Ability|r - Each ability is highlighted in red if that ability is out of range.\n\n|cFFFFD100Melee|r - All abilities are highlighted in red if you are out of melee range.\n\n|cFFFFD100Exclude|r - If an ability is not in-range, it will not be recommended."] =
    "Choisissez le type de vérification de portée et de coloration utilisé par cet affichage.\n\n|cFFFFD100Par technique|r - Chaque technique est surlignée en rouge si elle est hors de portée.\n\n|cFFFFD100Allonge|r - Toutes les techniques sont surlignées en rouge si vous êtes hors de portée de mêlée.\n\n|cFFFFD100Exclure|r - Une technique hors de portée n’est pas recommandée."
L["Per Ability"] = "Par technique"
L["Melee Range"] = "Allonge"
L["Exclude Out-of-Range"] = "Exclure hors de portée"
L["Enable Overlay Glow"] = "Activer la lueur"
L["If enabled, when the ability for the first icon has an active glow (or overlay), it will also glow in this display."] =
    "Si activé, quand la technique de la première icône a une lueur active (ou un effet), elle brille aussi dans cet affichage."
L["Glow Style"] = "Style de lueur"
L["Select the glow style for your display."] = "Choisissez le style de lueur de votre affichage."
L["Default Button Glow"] = "Lueur de bouton par défaut"
L["AutoCast Shine"] = "Éclat d’incantation auto"
L["Pixel Glow"] = "Lueur pixel"
L["Select the coloring mode for this glow effect.\n\nClass-colored borders will automatically change to match the class you are playing."] =
    "Choisissez le mode de couleur de cet effet de lueur.\n\nLes bordures de couleur de classe suivent automatiquement la classe que vous jouez."
L["Use Default Color"] = "Couleur par défaut"
L["Glow Color"] = "Couleur de lueur"
L["Select the custom glow color for your display."] =
    "Choisissez la couleur de lueur personnalisée de votre affichage."
L["Enable Action Highlight"] = "Mise en évidence de l’action"
L["If enabled, the addon will apply the default highlight when the first recommended item/ability is currently queued."] =
    "Si activé, l’addon applique la mise en évidence par défaut quand le premier objet ou la première technique recommandée est dans la file de sorts."
L["If enabled, abilities that have active glows (or overlays) will also glow in your queue.\n\nThis may not be ideal, the glow may no longer be correct by that point in the future."] =
    "Si activé, les techniques avec une lueur (ou avec un effet) brillent aussi dans votre file.\n\nCe n’est pas forcément idéal : la lueur peut ne plus être juste à ce moment-là."
L["Glows"] = "Lueurs"
L["Preferences for Blizzard action button glows."] = "Préférences des lueurs des boutons d’action Blizzard."
L["If enabled, when the first ability shown has a descriptive caption, the caption will be shown."] =
    "Si activé, quand la première technique affichée a une légende, elle est affichée."
L["If enabled, descriptive captions will be shown for queued abilities, if appropriate."] =
    "Si activé, les légendes s’affichent aussi pour les techniques en file, le cas échéant."
L["%s Position"] = "Position (%s)"
L["Top"] = "Haut"
L["Bottom"] = "Bas"
L["Alignment"] = "Alignement"
L["Left"] = "Gauche"
L["Right"] = "Droite"
L["Center"] = "Centre"
L["Captions"] = "Légendes"
L["Captions are brief descriptions sometimes (rarely) used in action lists to describe why the action is shown."] =
    "Les légendes sont de courtes descriptions parfois (rarement) utilisées dans les listes d’actions pour expliquer pourquoi l’action est affichée."
L["Targets"] = "Cibles"
L["A target count indicator can be shown on the display's first recommendation."] =
    "Un indicateur du nombre de cibles peut s’afficher sur la première recommandation de l’affichage."
L["If enabled, the addon will show the number of active (or virtual) targets for this display."] =
    "Si activé, l’addon affiche le nombre de cibles actives (ou virtuelles) de cet affichage."
L["Anchor To"] = "Ancrer à"
L["Delays"] = "Délais"
L["When an ability is recommended some time in the future, a colored indicator or countdown timer can communicate that there is a delay."] =
    "Quand une technique est recommandée pour un peu plus tard, un indicateur coloré ou un compte à rebours peut signaler ce délai."
L["Fade as Unusable"] = "Estomper si inutilisable"
L["Fade the primary icon when you should wait before using the ability, similar to when an ability is lacking required resources."] =
    "Estompe l’icône principale quand vous devez attendre avant d’utiliser la technique, comme quand il manque les ressources nécessaires."
L["%s Desaturate"] = "%s Désaturer"
L["Desaturate the primary icon when you should wait before using the ability."] =
    "Désature l’icône principale quand vous devez attendre avant d’utiliser la technique."
L["If enabled, small indicators for target-swapping, aura-cancellation, etc. may appear on your primary icon."] =
    "Si activé, de petits indicateurs (changement de cible, annulation d’aura, etc.) peuvent apparaître sur votre icône principale."
L["If enabled, these indicators will appear on queued icons as well as the primary icon, when appropriate."] =
    "Si activé, ces indicateurs apparaissent aussi sur les icônes en file, en plus de l’icône principale, le cas échéant."
L["Appearance"] = "Apparence"
L["%s Appearance"] = "Apparence (%s)"
L["Specify the width of indicator icons."] = "Règle la largeur des icônes d’indicateur."
L["Specify the height of indicator icons."] = "Règle la hauteur des icônes d’indicateur."
L["Select the zoom percentage for indicator icon textures. (Roughly 30% will trim off the default Blizzard borders.)"] =
    "Choisissez le pourcentage de zoom des textures des icônes d’indicateur. (Environ 30 % retire les bordures Blizzard par défaut.)"
L["Keep Aspect Ratio"] = "Garder les proportions"
L["When enabled, indicator icons will maintain their original aspect ratio when resized."] =
    "Si activé, les icônes d’indicateur gardent leurs proportions d’origine quand elles sont redimensionnées."
L["Indicators"] = "Indicateurs"
L["Indicators are small icons that can indicate target-swapping or (rarely) cancelling auras."] =
    "Les indicateurs sont de petites icônes qui peuvent signaler un changement de cible ou (rarement) l’annulation d’une aura."

-- Hekili/Options/Options.lua
L["Healthstone"] = "Pierre de soins"
L["Null Cooldown"] = "Recharge nulle"
L["Trinket #1"] = "Bijou n°1"
L["Trinket #2"] = "Bijou n°2"
L["Use Items"] = "Utiliser des objets"
L["Minor CDs"] = "CD mineurs"
L["Potions"] = "Potions"
L["Custom 1"] = "Perso 1"
L["Custom 2"] = "Perso 2"
L["Monochrome"] = "Monochrome"
L["Monochrome, Outline"] = "Monochrome, contour"
L["Monochrome, Thick Outline"] = "Monochrome, contour épais"
L["None"] = "Aucun"
L["Outline"] = "Contour"
L["Thick Outline"] = "Contour épais"
L["Font"] = "Police"
L["Style"] = "Style"
L["Color"] = "Couleur"
L["Top Left"] = "Haut gauche"
L["Top Right"] = "Haut droite"
L["Bottom Left"] = "Bas gauche"
L["Bottom Right"] = "Bas droite"
L["Left Top"] = "Gauche haut"
L["Left Bottom"] = "Gauche bas"
L["Right Top"] = "Droite haut"
L["Right Bottom"] = "Droite bas"
L["|cFF00FF00Checked|r"] = "|cFF00FF00Coché|r"
L["|cFFFF0000Unchecked|r"] = "|cFFFF0000Décoché|r"
L["Multiple"] = "Plusieurs"
L["Allows editing of multiple displays at once.  Settings displayed are from the Primary display (other display settings are shown in the tooltip).\n\nCertain options are disabled when editing multiple displays."] =
    "Permet de modifier plusieurs affichages à la fois.  Les réglages affichés sont ceux de l’affichage Principal (ceux des autres affichages apparaissent dans l’infobulle).\n\nCertaines options sont désactivées quand vous modifiez plusieurs affichages."
L["|cFF00FF00Primary|r"] = "|cFF00FF00Principal|r"
L["|cFFFF0000Primary|r"] = "|cFFFF0000Principal|r"
L["Changes |cFF00FF00will|r be applied to the Primary display."] =
    "Les changements |cFF00FF00seront|r appliqués à l’affichage Principal."
L["Changes |cFFFF0000will not|r be applied to the Primary display."] =
    "Les changements |cFFFF0000ne seront pas|r appliqués à l’affichage Principal."
L["|cFF00FF00AOE|r"] = "|cFF00FF00AoE|r"
L["|cFFFF0000AOE|r"] = "|cFFFF0000AoE|r"
L["Changes |cFF00FF00will|r be applied to the AOE display."] =
    "Les changements |cFF00FF00seront|r appliqués à l’affichage AoE."
L["Changes |cFFFF0000will not|r be applied to the AOE display."] =
    "Les changements |cFFFF0000ne seront pas|r appliqués à l’affichage AoE."
L[" |cFF00FF00Cooldowns|r"] = " |cFF00FF00Temps de recharge|r"
L[" |cFFFF0000Cooldowns|r"] = " |cFFFF0000Temps de recharge|r"
L["Changes |cFF00FF00will|r be applied to the Cooldowns display."] =
    "Les changements |cFF00FF00seront|r appliqués à l’affichage Temps de recharge."
L["Changes |cFFFF0000will not|r be applied to the Cooldowns display."] =
    "Les changements |cFFFF0000ne seront pas|r appliqués à l’affichage Temps de recharge."
L[" |cFF00FF00Defensives|r"] = " |cFF00FF00Défensifs|r"
L[" |cFFFF0000Defensives|r"] = " |cFFFF0000Défensifs|r"
L["Changes |cFF00FF00will|r be applied to the Defensives display."] =
    "Les changements |cFF00FF00seront|r appliqués à l’affichage Défensifs."
L["Changes |cFFFF0000will not|r be applied to the Defensives display."] =
    "Les changements |cFFFF0000ne seront pas|r appliqués à l’affichage Défensifs."
L[" |cFF00FF00Interrupts|r"] = " |cFF00FF00Interruptions|r"
L[" |cFFFF0000Interrupts|r"] = " |cFFFF0000Interruptions|r"
L["Changes |cFF00FF00will|r be applied to the Interrupts display."] =
    "Les changements |cFF00FF00seront|r appliqués à l’affichage Interruptions."
L["Changes |cFFFF0000will not|r be applied to the Interrupts display."] =
    "Les changements |cFFFF0000ne seront pas|r appliqués à l’affichage Interruptions."
L["Icons"] = "Icônes"
L["Includes display position, icon size/shape, etc."] =
    "Inclut la position de l’affichage, la taille et la forme des icônes, etc."
L["If disabled, this display will not appear under any circumstances."] =
    "Si désactivé, cet affichage n’apparaît jamais."
L["Select how this display draws its recommendations.  Each style has its own settings tabs."] =
    "Choisissez comment cet affichage dessine ses recommandations.  Chaque style a ses propres onglets de réglages."
L["Apply ElvUI Cooldown Style to Primary Icon"] = "Style de recharge ElvUI sur l’icône principale"
L["If ElvUI is installed, you can apply the ElvUI cooldown style to your queued icons.\n\nDisabling this setting requires you to reload your UI (|cFFFFD100/reload|r)."] =
    "Si ElvUI est installé, vous pouvez appliquer le style de recharge d’ElvUI à vos icônes en file.\n\nDésactiver ce réglage demande de recharger l’interface (|cFFFFD100/reload|r)."
L["Sequences"] = "Séquences"
L["When on, this display runs the priority's sequence and strict_sequence lines. When off, it skips them as if they were not in the priority. Free-form windows work either way.\n\nOn by default for Primary and AOE."] =
    "Si activé, cet affichage exécute les lignes sequence et strict_sequence de la priorité. Si désactivé, il les ignore comme si elles n’étaient pas dans la priorité. Les fenêtres libres fonctionnent dans les deux cas.\n\nActivé par défaut pour Principal et AoE."
L["Icons Shown"] = "Icônes affichées"
L["Specify the number of recommendations to show.  Each icon shows an additional step forward in time."] =
    "Règle le nombre de recommandations affichées.  Chaque icône montre une étape de plus dans le futur."
L["Forecast Period"] = "Période de prévision"
L["Specify the amount of time that the addon can look forward to generate a recommendation.  For example, in a Cooldowns display, if this is set to |cFFFFD10015|r (default), then a cooldown ability could start to appear when it has 15 seconds remaining on its cooldown and its usage conditions are met.\n\nIf set to a very short period of time, recommendations may be prevented due to having no abilities off cooldown with resource requirements and usage conditions met."] =
    "Règle jusqu’où l’addon peut regarder dans le futur pour produire une recommandation.  Par exemple, dans un affichage Temps de recharge, avec |cFFFFD10015|r (par défaut), une technique à temps de recharge peut apparaître quand il lui reste 15 secondes de recharge et que ses conditions d’utilisation sont remplies.\n\nAvec une période très courte, il peut n’y avoir aucune recommandation, faute de technique disponible dont les ressources et les conditions d’utilisation sont réunies."
L["X"] = "X"
L["Set the horizontal position for this display's primary icon relative to the center of the screen.  Negative values will move the display left; positive values will move it to the right."] =
    "Règle la position horizontale de l’icône principale de cet affichage par rapport au centre de l’écran.  Une valeur négative déplace l’affichage vers la gauche, une valeur positive vers la droite."
L["Y"] = "Y"
L["Set the vertical position for this display's primary icon relative to the center of the screen.  Negative values will move the display down; positive values will move it up."] =
    "Règle la position verticale de l’icône principale de cet affichage par rapport au centre de l’écran.  Une valeur négative déplace l’affichage vers le bas, une valeur positive vers le haut."
L["Display Frame Layer"] = "Calque de l’affichage"
L["Strata"] = "Strate"
L["Frame Strata determines which graphical layer that this display is drawn on.\n\nThe default layer is |cFFFFD100MEDIUM|r."] =
    "La strate du cadre détermine sur quel calque graphique cet affichage est dessiné.\n\nLe calque par défaut est |cFFFFD100MEDIUM|r."
L["Modern"] = "Moderne"
L["The game's own truth painted over this display's icons, whatever its style."] =
    "Les infos du jeu lui-même peintes par-dessus les icônes de cet affichage, quel que soit son style."
L["Experimental. Keeps this display's style and settings, and adds the game's own cooldown swipes, an immediate grey when the game says an ability cannot be used yet, and a gold glow on the next ability when the game lights its proc. Hekili still decides what to show."] =
    "Expérimental. Garde le style et les réglages de cet affichage, et ajoute les balayages de recharge du jeu, un gris immédiat quand le jeu dit qu’une technique n’est pas encore utilisable, et une lueur dorée sur la technique suivante quand le jeu allume son proc. Hekili décide toujours de ce qui s’affiche."
L["Modern (game truth)"] = "Moderne (infos du jeu)"
L["Turn the Modern overlays on for this display. Turn it off to go back to the plain style."] =
    "Activez les surcouches Moderne pour cet affichage. Désactivez-les pour revenir au style simple."
L["Real Cooldown Swipes"] = "Recharges du jeu"
L["Show the game's own cooldown on an icon while it runs, instead of Hekili's estimate."] =
    "Affiche sur une icône le temps de recharge du jeu lui-même pendant qu’il tourne, au lieu de l’estimation d’Hekili."
L["Grey When Not Usable"] = "Gris si inutilisable"
L["Grey an icon as soon as the game says the ability cannot be used yet (short of resource, or its proc or condition is not up)."] =
    "Grise une icône dès que le jeu dit que la technique n’est pas encore utilisable (ressource insuffisante, ou proc ou condition absent)."
L["Proc Glow"] = "Lueur de proc"
L["Glow the next ability (and the focus ability) when the game lights its proc. An alternative to the display style's own proc glow: never shown on a greyed icon, and only on the next and focus icons. Turn the style's own glow off when you use this."] =
    "Fait briller la technique suivante (et la technique mise en avant) quand le jeu allume son proc. Une alternative à la lueur de proc du style d’affichage : jamais sur une icône grisée, et seulement sur les icônes Suivant et mise en avant. Désactivez la lueur du style quand vous utilisez celle-ci."
L["Visibility"] = "Visibilité"
L["Visibility and transparency settings in PvE / PvP."] = "Réglages de visibilité et de transparence en JcE / JcJ."
L["Advanced"] = "Avancé"
L["If checked, options are provided to fine-tune display visibility and transparency."] =
    "Si coché, des options permettent d’affiner la visibilité et la transparence de l’affichage."
L["PvE Alpha"] = "Opacité JcE"
L["Set the transparency of the display when in PvE environments.  If set to 0, the display will not appear in PvE."] =
    "Règle la transparence de l’affichage en JcE.  À 0, l’affichage n’apparaît pas en JcE."
L["PvP Alpha"] = "Opacité JcJ"
L["Set the transparency of the display when in PvP environments.  If set to 0, the display will not appear in PvP."] =
    "Règle la transparence de l’affichage en JcJ.  À 0, l’affichage n’apparaît pas en JcJ."
L["PvE"] = "JcE"
L["If non-zero, this display is shown with the specified level of opacity by default."] =
    "Si non nul, cet affichage est montré par défaut avec ce niveau d’opacité."
L["If non-zero, this display is shown with the specified level of opacity in PvE combat."] =
    "Si non nul, cet affichage est montré avec ce niveau d’opacité en combat JcE."
L["If non-zero, this display is shown with the specified level of opacity when you have an attackable PvE target."] =
    "Si non nul, cet affichage est montré avec ce niveau d’opacité quand vous avez une cible JcE attaquable."
L["Combat w/ Target"] = "Combat avec cible"
L["If non-zero, this display is shown with the specified level of opacity when you are in combat and have an attackable PvE target."] =
    "Si non nul, cet affichage est montré avec ce niveau d’opacité quand vous êtes en combat avec une cible JcE attaquable."
L["Hide When Mounted"] = "Cacher sur une monture"
L["If checked, the display will not be visible when you are mounted when out of combat."] =
    "Si coché, l’affichage n’est pas visible quand vous êtes sur une monture hors de combat."
L["PvP"] = "JcJ"
L["If non-zero, this display is shown with the specified level of opacity in PvP combat."] =
    "Si non nul, cet affichage est montré avec ce niveau d’opacité en combat JcJ."
L["If non-zero, this display is shown with the specified level of opacity when you have an attackable PvP target."] =
    "Si non nul, cet affichage est montré avec ce niveau d’opacité quand vous avez une cible JcJ attaquable."
L["If non-zero, this display is shown with the specified level of opacity when you are in combat and have an attackable PvP target."] =
    "Si non nul, cet affichage est montré avec ce niveau d’opacité quand vous êtes en combat avec une cible JcJ attaquable."
L["If checked, the display will not be visible when you are mounted unless you are in combat."] =
    "Si coché, l’affichage n’est pas visible quand vous êtes sur une monture, sauf en combat."
L["Displays"] = "Affichages"
L["Hekili Forever has up to five built-in displays (identified in blue) that can display different kinds of recommendations.  The addon's recommendations are based upon the Priorities that are generally (but not exclusively) based on SimulationCraft profiles so that you can compare your performance to the results of your simulations."] =
    "Hekili Forever a jusqu’à cinq affichages intégrés (en bleu) qui peuvent montrer différents types de recommandations.  Les recommandations de l’addon reposent sur les priorités, en général (mais pas uniquement) tirées de profils SimulationCraft, pour que vous puissiez comparer vos performances aux résultats de vos simulations."
L["Notification Panel"] = "Notifications"
L["The Notification Panel provides brief updates when settings are changed or toggled while in combat."] =
    "Le panneau de notifications affiche de courts messages quand des réglages sont changés ou basculés en combat."
L["|cFF1EFF00Notification Panel|r"] = "|cFF1EFF00Panneau de notifications|r"
L["Enter the horizontal position of the notification panel, relative to the center of the screen.  Negative values move the panel left; positive values move the panel right."] =
    "Saisissez la position horizontale du panneau de notifications par rapport au centre de l’écran.  Une valeur négative déplace le panneau vers la gauche, une valeur positive vers la droite."
L["Enter the vertical position of the notification panel, relative to the center of the screen.  Negative values move the panel down; positive values move the panel up."] =
    "Saisissez la position verticale du panneau de notifications par rapport au centre de l’écran.  Une valeur négative déplace le panneau vers le bas, une valeur positive vers le haut."
L["Fonts"] = "Polices"
L["Changing the font below will modify |cFFFF0000ALL|r text on all displays.\nTo modify one bit of text individually, select the Display (at left) and select the appropriate text."] =
    "Changer la police ci-dessous modifie |cFFFF0000TOUT|r le texte de tous les affichages.\nPour modifier un texte en particulier, choisissez l’affichage (à gauche) puis le texte voulu."
L["Action Bar Glow"] = "Lueur des barres"
L["Preferences for the glow around your action bar buttons."] =
    "Préférences de la lueur autour des boutons de vos barres d’actions."
L["|cFF1EFF00Action Bar Glow|r"] = "|cFF1EFF00Lueur des barres|r"
L["Glows the real buttons on your action bars that cast the first recommendation of a display, and the second recommendation's in another color. It works with the display itself hidden."] =
    "Fait briller les vrais boutons de vos barres d’actions qui lancent la première recommandation d’un affichage, et ceux de la deuxième dans une autre couleur. Fonctionne même si l’affichage lui-même est caché."
L["If enabled, the action buttons that cast the followed display's first recommendation glow."] =
    "Si activé, les boutons d’action qui lancent la première recommandation de l’affichage suivi brillent."
L["Follow Display"] = "Affichage suivi"
L["The display whose recommendations the glow follows."] = "L’affichage dont la lueur suit les recommandations."
L["In Combat Only"] = "En combat uniquement"
L["If enabled, the buttons glow only while you are in combat."] = "Si activé, les boutons ne brillent qu’en combat."
L["Now Color"] = "Couleur Maintenant"
L["The glow on the buttons of the first recommendation."] = "La lueur des boutons de la première recommandation."
L["Glow the next recommendation"] = "Faire briller la suivante"
L["If enabled, the buttons of the second recommendation glow too, in the next color."] =
    "Si activé, les boutons de la deuxième recommandation brillent aussi, dans la Couleur Suivant."
L["Next Color"] = "Couleur Suivant"
L["The glow on the buttons of the second recommendation."] = "La lueur des boutons de la deuxième recommandation."
L["Sharing"] = "Partage"
L["Share Styles"] = "Partager des styles"
L["Your display styles can be shared with other addon users with these export strings.\n\nYou can also import a shared export string here."] =
    "Vos styles d’affichage peuvent être partagés avec d’autres utilisateurs de l’addon grâce à ces chaînes d’export.\n\nVous pouvez aussi importer ici une chaîne d’export partagée."
L["|cFF1EFF00Share Styles|r"] = "|cFF1EFF00Partager des styles|r"
L["Your display options can be shared with other addon users with these export strings.\n\nYou can also import a shared export string here."] =
    "Vos options d’affichage peuvent être partagées avec d’autres utilisateurs de l’addon grâce à ces chaînes d’export.\n\nVous pouvez aussi importer ici une chaîne d’export partagée."
L["Import"] = "Importer"
L["Select a saved Style or paste an import string in the box provided."] =
    "Choisissez un style enregistré ou collez une chaîne d’import dans la zone prévue."
L["Import String"] = "Chaîne d’import"
L["Select a Saved Style"] = "Choisir un style enregistré"
L["Import Style"] = "Importer le style"
L["The Import String provided could not be decompressed.\n"] =
    "La chaîne d’import fournie n’a pas pu être décompressée.\n"
L["The imported style will create the following display(s):  "] =
    "Le style importé va créer le ou les affichages suivants :  "
L["The imported style will overwrite the following display(s):  "] =
    "Le style importé va écraser le ou les affichages suivants :  "
L["Apply Changes"] = "Appliquer"
L["Reset"] = "Réinitialiser"
L["Imported settings were successfully applied!\n\nClick Reset to start over, if needed."] =
    "Les réglages importés ont bien été appliqués !\n\nCliquez sur Réinitialiser pour recommencer, si besoin."
L["Export"] = "Exporter"
L["Select the display style settings to export, then click Export Styles to generate an export string."] =
    "Choisissez les réglages de style d’affichage à exporter, puis cliquez sur Exporter le style pour produire une chaîne d’export."
L["Export Style"] = "Exporter le style"
L["Style String"] = "Chaîne de style"
L["You can copy the above string to share your selected display style settings, or use the options below to store these settings (to be retrieved at a later date)."] =
    "Vous pouvez copier la chaîne ci-dessus pour partager les réglages de style choisis, ou utiliser les options ci-dessous pour les stocker (et les retrouver plus tard)."
L["Save Style"] = "Enregistrer le style"
L["Style Name"] = "Nom du style"
L["Store Export String"] = "Stocker la chaîne"
L["By storing your export string, you can save these display settings and retrieve them later if you make changes to your settings.\n\nThe stored style can be retrieved from any of your characters, even if you are using different profiles."] =
    "En stockant votre chaîne d’export, vous pouvez sauvegarder ces réglages d’affichage et les retrouver plus tard si vous changez vos réglages.\n\nLe style stocké est accessible depuis tous vos personnages, même avec des profils différents."
L["There is already a style with the name '%s' -- overwrite it?"] =
    "Il existe déjà un style nommé '%s' : l’écraser ?"
L["Restart"] = "Recommencer"
L["Paste your SimulationCraft action priority list or profile here."] =
    "Collez ici votre liste de priorités d’actions ou votre profil SimulationCraft."
L["The import for '%s' required some automated changes."] =
    "L’import de '%s' a nécessité des changements automatiques."
L["List '%s' line %d: %s: %s; entry disabled."] = "Liste '%s' ligne %d : %s : %s ; entrée désactivée."
L["This profile is missing support for generic trinkets.  It is recommended that every priority includes either:\n - [Use Items], which includes any trinkets not explicitly included in the priority; or\n - [Trinket 1] and [Trinket 2], which will recommend the trinket for the numbered slot."] =
    "Ce profil ne gère pas les bijoux génériques.  Chaque priorité devrait inclure soit :\n - [Utiliser des objets], qui inclut les bijoux non cités explicitement dans la priorité ; soit\n - [Bijou n°1] et [Bijou n°2], qui recommandent le bijou de l’emplacement correspondant."
L["No action lists were imported from this profile."] =
    "Aucune liste d’actions n’a été importée depuis ce profil."
L["Imported %s action lists."] = "%s listes d’actions importées."
L["Disable %s"] = "Désactiver %s"
L["If checked, this ability will |cffff0000NEVER|r be recommended by the addon.  This can cause issues for some specializations, if other abilities depend on you using |W%s|w."] =
    "Si coché, cette technique ne sera |cffff0000JAMAIS|r recommandée par l’addon.  Cela peut poser problème à certaines spécialisations si d’autres techniques dépendent de votre utilisation de |W%s|w."
L["Boss Encounter Only"] = "Boss uniquement"
L["If checked, the addon will not recommend |W%s|w unless you are in a boss fight (or encounter).  If left unchecked, |W%s|w can be recommended in any type of fight."] =
    "Si coché, l’addon ne recommande |W%s|w que dans un combat de boss (ou une rencontre).  Si décoché, |W%s|w peut être recommandé dans tout type de combat."
L["Override Keybind Text"] = "Raccourci personnalisé"
L["If specified, the addon will show this text in place of the auto-detected keybind text when recommending this ability.  This can be helpful if your keybinds are detected incorrectly or is found on multiple action bars."] =
    "Si renseigné, l’addon affiche ce texte à la place du raccourci détecté automatiquement quand il recommande cette technique.  Utile si vos raccourcis sont mal détectés ou se trouvent sur plusieurs barres d’actions."
L["%s\n|cFFFFD100%s|r detected on action page |cFFFFD100%d."] =
    "%s\n|cFFFFD100%s|r détecté sur la page d’actions |cFFFFD100%d."
L["\n|cFFFFD100No keybind detected for this ability.|r"] =
    "\n|cFFFFD100Aucun raccourci détecté pour cette technique.|r"
L["Keybindings should be no longer than 20 characters in length."] =
    "Un raccourci ne doit pas dépasser 20 caractères."
L["Require Toggle"] = "Bascule requise"
L["Specify a required toggle for this action to be used in the addon action list.  When toggled off, abilities are treated as unusable and the addon will pretend they are on cooldown (unless specified otherwise)."] =
    "Choisissez une bascule requise pour que cette action soit utilisée dans la liste d’actions de l’addon.  Quand la bascule est désactivée, les techniques sont traitées comme inutilisables et l’addon fait comme si elles étaient en recharge (sauf indication contraire)."
L["Default |cffffd100(%s)|r"] = "Par défaut |cffffd100(%s)|r"
L["Minimum Targets"] = "Cibles minimum"
L["If set above zero, the addon will only allow %s to be recommended, if there are at least this many detected enemies.  All other action list conditions must also be met.\nSet to zero to ignore."] =
    "Si supérieur à zéro, l’addon ne recommande %s que s’il y a au moins ce nombre d’ennemis détectés.  Toutes les autres conditions de la liste d’actions doivent aussi être remplies.\nMettez zéro pour ignorer."
L["Maximum Targets"] = "Cibles maximum"
L["If set above zero, the addon will only allow %s to be recommended if there are this many detected enemies (or fewer).  All other action list conditions must also be met.\nSet to zero to ignore."] =
    "Si supérieur à zéro, l’addon ne recommande %s que s’il y a ce nombre d’ennemis détectés (ou moins).  Toutes les autres conditions de la liste d’actions doivent aussi être remplies.\nMettez zéro pour ignorer."
L["Maximum Applications"] = "Applications maximum"
L["If set above zero, this ability will not be recommended when it has been applied to this number of targets (or more). If the aura is refreshable on your current target, this limit is ignored.\n\nSet to zero to ignore this limit."] =
    "Si supérieur à zéro, cette technique n’est pas recommandée quand elle est déjà appliquée sur ce nombre de cibles (ou plus). Si l’aura peut être rafraîchie sur votre cible actuelle, cette limite est ignorée.\n\nMettez zéro pour ignorer cette limite."
L["Clash"] = "Anticipation"
L["If set above zero, the addon will pretend %s has come off cooldown this much sooner than it actually has.  This can be helpful when an ability is very high priority and you want the addon to prefer it over abilities that are available sooner."] =
    "Si supérieur à zéro, l’addon fait comme si %s sortait de recharge plus tôt d’autant.  Utile quand une technique a une très haute priorité et que vous voulez que l’addon la préfère à des techniques disponibles plus tôt."
L["If checked, this ability will |cffff0000NEVER|r be recommended by the addon.  This can cause issues for some specializations, if other abilities depend on you using %s."] =
    "Si coché, cette technique ne sera |cffff0000JAMAIS|r recommandée par l’addon.  Cela peut poser problème à certaines spécialisations si d’autres techniques dépendent de votre utilisation de %s."
L["If checked, the addon will not recommend %s unless you are in a boss fight (or encounter).  If left unchecked, %s can be recommended in any type of fight."] =
    "Si coché, l’addon ne recommande %s que dans un combat de boss (ou une rencontre).  Si décoché, %s peut être recommandé dans tout type de combat."
L["|cFFFFD100(GLOBAL)|r When Cooldowns Shown Separately, Use Actual Cooldown"] =
    "|cFFFFD100(GLOBAL)|r Recharges affichées à part : utiliser la vraie recharge"
L["If checked |cFFFFD100and|r Cooldowns are Shown Separately |cFFFFD100and|r Cooldowns are enabled, the addon will |cFFFF0000NOT|r pretend your cooldown abilities are fully on cooldown.\n\nThis may help resolve scenarios where abilities become desynchronized due to behavior differences between the Cooldowns display and your other displays.\n\nSee |cFFFFD100Toggles|r > |cFFFFD100Cooldowns|r for the |cFFFFD100Cooldown: Show Separately|r feature."] =
    "Si coché |cFFFFD100et|r que les temps de recharge sont affichés à part |cFFFFD100et|r activés, l’addon ne fera |cFFFF0000PAS|r comme si vos techniques à temps de recharge étaient entièrement en recharge.\n\nCela peut résoudre des cas où les techniques se désynchronisent à cause de différences de comportement entre l’affichage Temps de recharge et vos autres affichages.\n\nVoir |cFFFFD100Bascules|r > |cFFFFD100Temps de recharge|r pour la fonction |cFFFFD100Afficher à part|r."
L["%s\n|cFFFFD100No keybind detected for this ability.|r"] =
    "%s\n|cFFFFD100Aucun raccourci détecté pour cette technique.|r"
L["Keybindings should be no longer than 6 characters in length."] = "Un raccourci ne doit pas dépasser 6 caractères."
L["Icon Replacement"] = "Icône de remplacement"
L["If specified, the addon will attempt to load this texture instead of the default icon.  This can be a texture ID or a path to a texture file.\n\nLeave blank and press Enter to reset to the default icon."] =
    "Si renseigné, l’addon essaie de charger cette texture à la place de l’icône par défaut.  Ce peut être un ID de texture ou le chemin d’un fichier de texture.\n\nLaissez vide et appuyez sur Entrée pour revenir à l’icône par défaut."
L["If checked, the addon will not recommend %s via [Use Items] unless you are in a boss fight (or encounter).  If left unchecked, %s can be recommended in any type of fight."] =
    "Si coché, l’addon ne recommande %s via [Utiliser des objets] que dans un combat de boss (ou une rencontre).  Si décoché, %s peut être recommandé dans tout type de combat."
L["If specified, the addon will show this text in place of the auto-detected keybind text when recommending this ability.  This can be helpful if the addon incorrectly detects your keybindings."] =
    "Si renseigné, l’addon affiche ce texte à la place du raccourci détecté automatiquement quand il recommande cette technique.  Utile si l’addon détecte mal vos raccourcis."
L["Default |cffffd100(none)|r"] = "Par défaut |cffffd100(aucune)|r"
L["If set above zero, the addon will only allow %s to be recommended via [Use Items] if there are at least this many detected enemies.\nSet to zero to ignore."] =
    "Si supérieur à zéro, l’addon ne recommande %s via [Utiliser des objets] que s’il y a au moins ce nombre d’ennemis détectés.\nMettez zéro pour ignorer."
L["If set above zero, the addon will only allow %s to be recommended via [Use Items] if there are this many detected enemies (or fewer).\nSet to zero to ignore."] =
    "Si supérieur à zéro, l’addon ne recommande %s via [Utiliser des objets] que s’il y a ce nombre d’ennemis détectés (ou moins).\nMettez zéro pour ignorer."
L["The Cooldown Manager is not available: %s"] = "Le gestionnaire de temps de recharge n’est pas disponible : %s"
L["The Cooldown Manager is not available."] = "Le gestionnaire de temps de recharge n’est pas disponible."
L["On a bar: Hekili reads when it is up, and its stacks from Tracked Buffs and Tracked Bars."] =
    "Sur une barre : Hekili lit quand elle est active, et ses cumuls, depuis Améliorations suivies et Barres suivies."
L["Not on a bar: Hekili estimates it. Show it in the game's Cooldown Settings, or let Hekili arrange the Cooldown Manager."] =
    "Hors barre : Hekili l’estime. Affichez-la dans les paramètres des temps de recharge du jeu, ou laissez Hekili organiser le gestionnaire de temps de recharge."
L["The Hekili layout is written and your own layout is saved. Reload to switch to it."] =
    "La disposition Hekili est écrite et votre propre disposition est sauvegardée. Rechargez pour y passer."
L["Checking the Hekili layout after the reload."] = "Vérification de la disposition Hekili après le rechargement."
L['Hekili arranges the Cooldown Manager: its layout "Hekili" is active and hidden. You can reorder it or add your own entries; keep the auras Hekili reads on Tracked Bars. Your own layout is saved.'] =
    "Hekili organise le gestionnaire de temps de recharge : sa disposition « Hekili » est active et masquée. Vous pouvez la réordonner ou y ajouter vos propres entrées ; gardez dans Barres suivies les auras que lit Hekili. Votre propre disposition est sauvegardée."
L["An aura Hekili reads is not in the Hekili layout yet: update it (a reload)."] =
    "Une aura que lit Hekili n’est pas encore dans la disposition Hekili : mettez-la à jour (un rechargement)."
L["You switched to another Cooldown Manager layout, so Hekili reads that one. To use the Hekili layout again, open /hekili > Cooldown Manager."] =
    "Vous avez choisi une autre disposition du gestionnaire de temps de recharge, donc Hekili lit celle-là. Pour réutiliser la disposition Hekili, ouvrez /hekili > Gestionnaire de temps de recharge."
L["Hekili stopped managing your Cooldown Manager because its layout was changed or removed in Cooldown Settings. To set it up again, open /hekili > Cooldown Manager."] =
    "Hekili ne gère plus votre gestionnaire de temps de recharge, car sa disposition a été modifiée ou supprimée dans les paramètres des temps de recharge. Pour le configurer à nouveau, ouvrez /hekili > Gestionnaire de temps de recharge."
L["Hekili stopped managing your Cooldown Manager because the Hekili layout no longer shows %s on a Tracked Bar. Put it back in Cooldown Settings, or open /hekili > Cooldown Manager and click Update or Restore."] =
    "Hekili ne gère plus votre gestionnaire de temps de recharge, car la disposition Hekili n’affiche plus %s dans Barres suivies. Remettez-la dans les paramètres des temps de recharge, ou ouvrez /hekili > Gestionnaire de temps de recharge et cliquez sur Mettre à jour ou Restaurer."
L["The Cooldown Manager is turned off, so Hekili has to estimate your auras. Turn it on in the game options for better recommendations."] =
    "Le gestionnaire de temps de recharge est désactivé, donc Hekili doit estimer vos auras. Activez-le dans les options du jeu pour de meilleures recommandations."
L["The Hekili layout did not take after the reload, so your own layout is still in use. To try again, open /hekili > Cooldown Manager."] =
    "La disposition Hekili n’a pas pris après le rechargement, donc votre propre disposition est toujours utilisée. Pour réessayer, ouvrez /hekili > Gestionnaire de temps de recharge."
L["The restore did not take: the Hekili layout is back after the reload. To try again, open /hekili > Cooldown Manager and click Restore."] =
    "La restauration n’a pas pris : la disposition Hekili est revenue après le rechargement. Pour réessayer, ouvrez /hekili > Gestionnaire de temps de recharge et cliquez sur Restaurer."
L["Not in combat: try again after combat."] = "Impossible en combat : réessayez après le combat."
L["No free layout slot (5 of 5 used): delete one in the game's Cooldown Settings, then try again."] =
    "Aucun emplacement de disposition libre (5 sur 5 utilisés) : supprimez-en un dans les paramètres des temps de recharge du jeu, puis réessayez."
L["Turn on the Cooldown Manager in the game options first."] =
    "Activez d’abord le gestionnaire de temps de recharge dans les options du jeu."
L["The Cooldown Manager offers none of the auras Hekili reads for this priority: nothing to arrange."] =
    "Le gestionnaire de temps de recharge ne propose aucune des auras que lit Hekili pour cette priorité : rien à organiser."
L["The layout write did not read back as written. Hekili tried to put back what was there."] =
    "La disposition écrite ne se relit pas telle qu’elle a été écrite. Hekili a tenté de remettre ce qui était là."
L["Nothing to restore."] = "Rien à restaurer."
L["This game client has no Cooldown Manager layout support: nothing was changed."] =
    "Ce client de jeu ne prend pas en charge les dispositions du gestionnaire de temps de recharge : rien n’a été modifié."
L["The Cooldown Manager's saved layouts cannot be read: nothing was changed."] =
    "Les dispositions sauvegardées du gestionnaire de temps de recharge sont illisibles : rien n’a été modifié."
L["Reload now to finish the Cooldown Manager layout."] =
    "Rechargez maintenant pour terminer la disposition du gestionnaire de temps de recharge."
L["Reload now"] = "Recharger"
L["Later"] = "Plus tard"
L["Your own layout is written back. Reload to finish."] =
    "Votre propre disposition est réécrite. Rechargez pour terminer."
L["Update the Hekili layout"] = "Mettre à jour la disposition Hekili"
L["Use the Hekili layout"] = "Utiliser la disposition Hekili"
L["Let Hekili arrange the Cooldown Manager"] = "Laisser Hekili organiser le gestionnaire de temps de recharge"
L["Turn on the Cooldown Manager in the game options: it tells Hekili when your buffs and debuffs are up."] =
    "Activez le gestionnaire de temps de recharge dans les options du jeu : il indique à Hekili quand vos améliorations et affaiblissements sont actifs."
L["Activate %s"] = "Activer %s"
L["Recommend for %s from now on. The choice is kept for your current talent tree: a talent swap to another tree activates the specialization chosen for that one (also |cFFFFD100/hekili spec name|r)."] =
    "Recommande désormais pour %s. Le choix est gardé pour votre arbre de talents actuel : passer à un autre arbre active la spécialisation choisie pour celui-ci (voir aussi |cFFFFD100/hekili spec nom|r)."
L["|cFFFFD100Active|r"] = "|cFFFFD100Active|r"
L["Specialization Settings"] = "Réglages de spécialisation"
L["Core features and specialization options for %s."] = "Fonctions de base et options de spécialisation pour %s."
L["No recommendations while this specialization is active."] =
    "Aucune recommandation tant que cette spécialisation est active."
L["Priority"] = "Priorité"
L["The addon will use the selected package when making its priority recommendations."] =
    "L’addon utilise le pack choisi pour ses recommandations de priorité."
L["(none)"] = "(aucune)"
L["Open and view this priority pack and its action lists."] =
    "Ouvre ce pack de priorité et ses listes d’actions pour les consulter."
L["Unless otherwise specified in the priority, the selected potion will be recommended."] =
    "Sauf indication contraire dans la priorité, la potion choisie est recommandée."
L["Targeting"] = "Ciblage"
L["Settings related to how enemies are identified and counted."] =
    "Réglages sur la façon dont les ennemis sont identifiés et comptés."
L["These settings control how targets are counted when generating ability recommendations.\n\nBy default, the number of targets is shown on the bottom-right of the primary icon in the Primary and AOE displays, unless only one target is detected.\n\nYour true in-game target is always counted. \n\n|cFFFF0000WARNING:|r 'Soft' targets from the Action Targeting system are not presently supported.\n\n"] =
    "Ces réglages contrôlent le comptage des cibles pour les recommandations de techniques.\n\nPar défaut, le nombre de cibles s’affiche en bas à droite de l’icône principale des affichages Principal et AoE, sauf si une seule cible est détectée.\n\nVotre vraie cible en jeu est toujours comptée. \n\n|cFFFF0000ATTENTION :|r les cibles « douces » du système de ciblage d’action ne sont pas gérées pour l’instant.\n\n"
L["Your Target"] = "Votre cible"
L["Your actual target is always counted as an enemy, even if you do not have a target.\n\nThis setting cannot be disabled."] =
    "Votre vraie cible est toujours comptée comme un ennemi, même si vous n’avez pas de cible.\n\nCe réglage ne peut pas être désactivé."
L["Count Damaged Enemies"] = "Compter les ennemis touchés"
L["If checked, targets you've damaged will be counted as a valid enemy for several seconds, distinguishing them from other enemies that you have not attacked.\n\n%s Auto-enabled when nameplates are disabled\n\n%s Recommended for |cffffd100ranged|r unable to use |cffffd100Pet-Based Target Detection|r"] =
    "Si coché, les cibles que vous avez touchées comptent comme ennemis valides pendant quelques secondes, ce qui les distingue des ennemis que vous n’avez pas attaqués.\n\n%s Activé automatiquement quand les barres d’info sont désactivées\n\n%s Recommandé pour les classes |cffffd100à distance|r qui ne peuvent pas utiliser la |cffffd100détection des cibles par le familier|r"
L["Damage Detection"] = "Détection par dégâts"
L["Include Enemies Damaged by Your Pets and Minions"] = "Inclure les ennemis touchés par vos familiers et serviteurs"
L["If checked, the addon will count enemies that your pets or minions have hit (or hit you) within the past several seconds.  This may give misleading target counts if your pet/minions are spread out over the battlefield."] =
    "Si coché, l’addon compte les ennemis que vos familiers ou serviteurs ont frappés (ou qui vous ont frappé) dans les dernières secondes.  Le compte peut être trompeur si vos familiers ou serviteurs sont dispersés sur le champ de bataille."
L["Timeout"] = "Délai d’expiration"
L["Enemies will be counted until they have been ignored/undamaged for this period of time (or they die).\n\nIdeally, this period should reflect enough time that to continue to do AOE/cleave damage to enemies in this period, but not so long that enemies could have wandered out of range."] =
    "Les ennemis sont comptés jusqu’à ce qu’ils soient ignorés ou épargnés pendant cette durée (ou qu’ils meurent).\n\nIdéalement, cette durée laisse le temps de continuer à faire des dégâts de zone ou d’enchaînement à ces ennemis, sans être si longue qu’ils aient pu sortir de portée."
L["Include Enemies With Your DOTs / Debuffs"] = "Inclure les ennemis avec vos DoT / affaiblissements"
L["When checked, enemies that have your debuffs or damage-over-time effects will be counted as targets, regardless of their location on the battlefield.\n\nThis may not be ideal for melee specializations, as enemies may wander away after you've applied your dots/bleeds.  If |cFFFFD100Count Nameplates|r is enabled, enemies that are no longer in range will be filtered.\n\nRecommended for ranged specializations that will DoT multiple enemies and do not rely on the enemy being stacked for AOE damage."] =
    "Si coché, les ennemis qui portent vos affaiblissements ou vos effets de dégâts sur la durée comptent comme cibles, où qu’ils soient sur le champ de bataille.\n\nPas forcément idéal pour les spécialisations de mêlée : les ennemis peuvent s’éloigner après que vous avez appliqué vos DoT ou saignements.  Si |cFFFFD100Compter les barres d’info|r est activé, les ennemis qui ne sont plus à portée sont filtrés.\n\nRecommandé pour les spécialisations à distance qui posent des DoT sur plusieurs ennemis et ne comptent pas sur des ennemis groupés pour les dégâts de zone."
L["Filter Off-Screen (Nameplate-less) Enemies"] = "Filtrer les ennemis hors écran (sans barre d’info)"
L["If checked, the damage-based target system will only count enemies that are on screen.  If unchecked, offscreen targets can be included in target counts.\n\n"] =
    "Si coché, le système de cibles basé sur les dégâts ne compte que les ennemis à l’écran.  Si décoché, les cibles hors écran peuvent entrer dans le compte.\n\n"
L["|cFFFF0000Requires Enemy Nameplates|r"] = "|cFFFF0000Nécessite les barres d’info des adversaires|r"
L["|cFF00FF00Requires Enemy Nameplates|r"] = "|cFF00FF00Nécessite les barres d’info des adversaires|r"
L["Count Nameplates Near You"] = "Compter les barres d’info proches"
L["If checked, enemy nameplates within the specified radius of your character will be counted as enemy targets.\n\n%s Recommended for melee specializations using a range of 10 yds or fewer\n\n%s Ranged specializations count enemies in combat out to the radius; target swaps need it."] =
    "Si coché, les barres d’info ennemies dans le rayon choisi autour de votre personnage comptent comme cibles ennemies.\n\n%s Recommandé pour les spécialisations de mêlée avec une portée de 10 mètres ou moins\n\n%s Les spécialisations à distance comptent les ennemis en combat jusqu’au rayon ; les changements de cible en ont besoin."
L["Count Targets Near Your Pet"] = "Compter les cibles proches du familier"
L["If checked and properly configured, the addon will count targets near your pet as valid targets, when your target is also within range of your pet."] =
    "Si coché et bien configuré, l’addon compte les cibles proches de votre familier comme cibles valides, quand votre cible est aussi à portée de votre familier."
L["%s|w|r is on your action bar and will be used for all your %s pets."] =
    "%s|w|r est sur votre barre d’actions et servira pour tous vos familiers %s."
L["\n\n|cFFFF0000Requires pet ability on one of your action bars.|r"] =
    "\n\n|cFFFF0000Nécessite une technique de familier sur l’une de vos barres d’actions.|r"
L["\n\nEnemy nameplates are |cFF00FF00enabled|r and will be used to detect targets near your pet."] =
    "\n\nLes barres d’info des adversaires sont |cFF00FF00activées|r et serviront à détecter les cibles proches de votre familier."
L["\n\n|cFFFF0000Requires enemy nameplates.|r"] = "\n\n|cFFFF0000Nécessite les barres d’info des adversaires.|r"
L["For pet-based detection to work, you must take an ability from your |cFF00FF00pet's spellbook|r and place it on one of |cFF00FF00your|r action bars.\n\n"] =
    "Pour que la détection par le familier fonctionne, prenez une technique dans le |cFF00FF00grimoire de votre familier|r et placez-la sur l’une de |cFF00FF00vos|r barres d’actions.\n\n"
L["For %s, %s is recommended due to its range.  It will work for all your pets."] =
    "Pour %s, %s est recommandé pour sa portée.  Il fonctionne pour tous vos familiers."
L["\nAlternative(s): "] = "\nAlternative(s) : "
L["and %s."] = "et %s."
L["|cFFFF0000WARNING!|r  Pet-based target detection requires |cFFFFD100enemy nameplates|r to be enabled."] =
    "|cFFFF0000ATTENTION !|r  La détection des cibles par le familier nécessite d’activer les |cFFFFD100barres d’info des adversaires|r."
L["\n\n|cFFFF0000WARNING!|r  Pet-based target detection requires |cFFFFD100enemy nameplates|r to be enabled."] =
    "\n\n|cFFFF0000ATTENTION !|r  La détection des cibles par le familier nécessite d’activer les |cFFFFD100barres d’info des adversaires|r."
L["Nameplate Detection"] = "Détection par barres d’info"
L["This feature requires that |cFFFFD100Show Enemy Nameplates|r and |cFFFFD100Show All Nameplates|r are both enabled."] =
    "Cette fonction nécessite que |cFFFFD100Barres d’info des adversaires|r et |cFFFFD100Montrer toutes les barres d’info|r soient tous deux activés."
L["Show Enemy Nameplates"] = "Barres d’info des adversaires"
L["If checked, enemy nameplates will be displayed and can be used to count enemy targets."] =
    "Si coché, les barres d’info ennemies sont affichées et peuvent servir à compter les cibles ennemies."
L["Show All Nameplates"] = "Montrer toutes les barres d’info"
L["If checked, all enemy nameplates (rather than just your target) will be displayed and can be used to count enemy targets."] =
    "Si coché, toutes les barres d’info ennemies (et pas seulement celle de votre cible) sont affichées et peuvent servir à compter les cibles ennemies."
L["Enemy Range Radius"] = "Rayon de détection"
L["If |cFFFFD100Count Nameplates|r is enabled, enemies within this range will be included in target counts. Beyond 10 yards, only enemies in combat are counted.\n\nThis setting is only available if |cFFFFD100Show Enemy Nameplates|r and |cFFFFD100Show All Nameplates|r are both enabled."] =
    "Si |cFFFFD100Compter les barres d’info|r est activé, les ennemis dans ce rayon entrent dans le compte des cibles. Au-delà de 10 mètres, seuls les ennemis en combat sont comptés.\n\nCe réglage n’est disponible que si |cFFFFD100Barres d’info des adversaires|r et |cFFFFD100Montrer toutes les barres d’info|r sont tous deux activés."
L["Allow Target Swaps |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t"] =
    "Autoriser les changements de cible |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t"
L["When target swapping is enabled, an icon (|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t) may be shown when you should use an ability on a different target.\n\nThis works well for some specs that simply want to apply a debuff to another target, but can be less-effective for specializations that are concerned with maintaining dots/debuffs based on their durations.\n\nThis feature is targeted for improvement in a future update."] =
    "Quand le changement de cible est activé, une icône (|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t) peut s’afficher quand vous devriez utiliser une technique sur une autre cible.\n\nCela marche bien pour les spés qui veulent juste poser un affaiblissement sur une autre cible, mais moins bien pour celles qui doivent entretenir des DoT ou affaiblissements selon leur durée.\n\nCette fonction devrait être améliorée dans une future mise à jour."
L["Secondary Targets"] = "Cibles secondaires"
L["Filter by Time-to-Die"] = "Filtrer par temps avant la mort"
L["When |cffffd100Recommend Target Swaps|r is checked, this value determines which targets are counted for target swapping purposes.  If set to 5, target swapping will not be recommended if no other target will live 5 seconds or longer.  This can be beneficial to avoid applying damage-over-time effects to a target that will die too quickly to be damaged by them.\n\nSet to 0 to count all detected targets."] =
    "Quand |cffffd100Autoriser les changements de cible|r est coché, cette valeur détermine quelles cibles comptent pour le changement de cible.  À 5, aucun changement de cible n’est recommandé si aucune autre cible ne vivra 5 secondes ou plus.  Utile pour éviter de poser des effets de dégâts sur la durée sur une cible qui mourra trop vite pour les subir.\n\nMettez 0 pour compter toutes les cibles détectées."
L["Minimum Targets for Dedicated AOE Recommendations"] = "Cibles minimum pour les recommandations AoE dédiées"
L['When the AOE display is shown (or AOE mode is active), its recommendations will assume that there are at least this many targets available. \n\nThis can be useful with the Dual display mode to guarantee your AOE priority is shown if it doesn\'t normally change until, for example, 5 targets. \n\nUsing a setting of 5 would make sure the right priority is followed for "AOE" mode. Different values may be optimal different specializations and builds.'] =
    "Quand l’affichage AoE est visible (ou que le mode AoE est actif), ses recommandations supposent au moins ce nombre de cibles. \n\nUtile avec le mode d’affichage Double pour garantir que votre priorité AoE s’affiche si elle ne change normalement qu’à partir de 5 cibles, par exemple. \n\nAvec 5, la bonne priorité est suivie en mode « AoE ». D’autres valeurs peuvent être optimales selon les spécialisations et les builds."
L["Performance"] = "Performances"
L["Frame Budget"] = "Budget par image"
L["This setting determines how much time can be used to calculate recommendations."] =
    "Ce réglage détermine combien de temps peut servir au calcul des recommandations."
L["\nThis setting determines how much time can be used to generate recommendations.\n\n|cFFFFD100• Higher values|r allow recommendations to |cFF00FF00update more quickly|r but may risk lowering your frame rate, especially when other addons are working at the same time.\n|cFFFFD100• Lower values|r mean recommendations may update more slowly but may |cFF00FF00preserve your frame rate|r.\n\nAdjust this budget to balance |cFF00FF00smooth gameplay|r and |cFF00FF00responsive recommendations|r. Use the highest value that feels smooth on your system without your screen freezing or stuttering.\n\n|cFF00B4FFDefault (recommended)|r: |cFFFFD10070%|r\n\n"] =
    "\nCe réglage détermine combien de temps peut servir à produire les recommandations.\n\n|cFFFFD100• Des valeurs plus hautes|r permettent aux recommandations de se |cFF00FF00mettre à jour plus vite|r mais risquent de faire baisser votre nombre d’images par seconde, surtout quand d’autres addons travaillent en même temps.\n|cFFFFD100• Des valeurs plus basses|r rendent les mises à jour plus lentes mais peuvent |cFF00FF00préserver vos images par seconde|r.\n\nAjustez ce budget pour équilibrer |cFF00FF00fluidité du jeu|r et |cFF00FF00réactivité des recommandations|r. Prenez la valeur la plus haute qui reste fluide sur votre machine, sans gel ni saccade de l’écran.\n\n|cFF00B4FFPar défaut (recommandé)|r : |cFFFFD10070 %|r\n\n"
L["At |cFFFFD700%.1f FPS|r, a budget of |cFFFFD700%s%%|r allows up to |cFFFFD700%.2f ms|r of frame time per update. Recommendations that take longer to calculate will be delayed by at least 1 frame."] =
    "À |cFFFFD700%.1f IPS|r, un budget de |cFFFFD700%s%%|r permet jusqu’à |cFFFFD700%.2f ms|r de temps d’image par mise à jour. Les recommandations plus longues à calculer sont retardées d’au moins 1 image."
L["Forecast"] = "Prévision"
L["Forecast window (s)"] = "Fenêtre de prévision (s)"
L["How far ahead the recommendations look for the next affordable action. A resource paid by swings can take longer to arrive than one that regenerates steadily; raise it if the queue sits empty while that resource builds."] =
    "Jusqu’où les recommandations regardent en avant pour trouver la prochaine action abordable. Une ressource gagnée par les coups en mêlée peut mettre plus de temps à venir qu’une ressource qui se régénère en continu ; augmentez-la si la file reste vide pendant que cette ressource monte."
L["\nThis setting determines how far ahead the Primary and AOE recommendations look for the next affordable action, and how far the resource forecast runs.\n\n|cFFFFD100• Higher values|r show the next action while a resource paid by swings is still building, so the queue |cFF00FF00stays filled at the pull|r, at a small cost per recommendation that grows with the window.\n|cFFFFD100• Lower values|r |cFF00FF00cost less|r and suit a resource that regenerates steadily.\n\nThe other displays (Cooldowns, Defensives, Interrupts) keep their own |cFFFFD100Forecast Period|r in their display settings.\n\n|cFF00B4FFDefault|r: |cFFFFD10015 s|r\n\n"] =
    "\nCe réglage détermine jusqu’où les recommandations Principal et AoE regardent en avant pour trouver la prochaine action abordable, et jusqu’où va la prévision des ressources.\n\n|cFFFFD100• Des valeurs plus hautes|r montrent l’action suivante pendant qu’une ressource gagnée par les coups monte encore, pour que la file |cFF00FF00reste remplie au pull|r, moyennant un petit coût par recommandation qui grandit avec la fenêtre.\n|cFFFFD100• Des valeurs plus basses|r |cFF00FF00coûtent moins|r et conviennent à une ressource qui se régénère en continu.\n\nLes autres affichages (Temps de recharge, Défensifs, Interruptions) gardent leur propre |cFFFFD100Période de prévision|r dans leurs réglages d’affichage.\n\n|cFF00B4FFPar défaut|r : |cFFFFD10015 s|r\n\n"
L["A separate Cooldowns, Defensives or Interrupts display with a longer Forecast Period makes the resource forecast run that far."] =
    "Un affichage séparé Temps de recharge, Défensifs ou Interruptions avec une période de prévision plus longue étend d’autant la prévision des ressources."
L["Current window: |cFF00FF00%s s|r"] = "Fenêtre actuelle : |cFF00FF00%s s|r"
L["%s Preferences"] = "Préférences (%s)"
L["No priorities on Forever for %s: Hekili Forever recommends nothing while this specialization is active."] =
    "Aucune priorité sur Forever pour %s : Hekili Forever ne recommande rien tant que cette spécialisation est active."
L["Priorities"] = "Priorités"
L["Priorities (or action packs) are bundles of action lists used to make recommendations for each specialization."] =
    "Les priorités (ou packs d’actions) sont des ensembles de listes d’actions qui servent aux recommandations de chaque spécialisation."
L["Priorities (or action packs) are bundles of action lists used to make recommendations for each specialization.  They can be customized and shared.  |cFFFF0000Imported SimulationCraft priorities often require some translation before they will work with this addon.  No support is offered for customized or imported priorities.|r"] =
    "Les priorités (ou packs d’actions) sont des ensembles de listes d’actions qui servent aux recommandations de chaque spécialisation.  Elles peuvent être personnalisées et partagées.  |cFFFF0000Les priorités SimulationCraft importées demandent souvent une adaptation avant de fonctionner avec cet addon.  Aucune assistance n’est fournie pour les priorités personnalisées ou importées.|r"
L["Create a New Priority"] = "Créer une priorité"
L["Priority Name"] = "Nom de la priorité"
L["Enter a new, unique name for this package.  Only alphanumeric characters, spaces, underscores, and apostrophes are allowed."] =
    "Saisissez un nom nouveau et unique pour ce pack.  Seuls les caractères alphanumériques, espaces, tirets bas et apostrophes sont autorisés."
L["Please specify a unique pack name."] = "Choisissez un nom de pack unique."
L["UseItems is a reserved name."] = "UseItems est un nom réservé."
L["Don't get smart, missy."] = "Ne faites pas le malin."
L["Only alphanumeric characters, spaces, underscores, and apostrophes are allowed in pack names."] =
    "Seuls les caractères alphanumériques, espaces, tirets bas et apostrophes sont autorisés dans les noms de pack."
L["Specialization"] = "Spécialisation"
L["Create New Pack"] = "Créer un pack"
L["Import / Export"] = "Importer / Exporter"
L["Priorities can be Imported or Exported using encoded strings."] =
    "Les priorités peuvent être importées ou exportées sous forme de chaînes encodées."
L["|cFF1EFF00Import / Export|r"] = "|cFF1EFF00Importer / Exporter|r"
L["|cFFFF0000No support is offered for custom or imported priorities from elsewhere.|r\n\n|cFF00CCFFThe default priorities included within the addon are kept up to date, are compatible with your character, and do not require additional changes.|r\n\nPaste a Priority import string in the box below to begin."] =
    "|cFFFF0000Aucune assistance n’est fournie pour les priorités personnalisées ou importées d’ailleurs.|r\n\n|cFF00CCFFLes priorités par défaut incluses dans l’addon sont tenues à jour, compatibles avec votre personnage et ne demandent aucun changement.|r\n\nCollez une chaîne d’import de priorité dans la zone ci-dessous pour commencer."
L["Import Priority"] = "Importer une priorité"
L["Pack Name"] = "Nom du pack"
L["Pack Date"] = "Date du pack"
L["Pack Specialization"] = "Spécialisation du pack"
L["No Specialization Set"] = "Aucune spécialisation définie"
L["The imported Priority has no lists included."] = "La priorité importée ne contient aucune liste."
L["The imported Priority has one action list:  %s."] = "La priorité importée contient une liste d’actions :  %s."
L["The imported Priority has two action lists:  %s and %s."] =
    "La priorité importée contient deux listes d’actions :  %s et %s."
L["The imported Priority has the following lists included:  "] =
    "La priorité importée contient les listes suivantes :  "
L["%s, and %s."] = "%s et %s."
L['You already have a "%s" Priority.\nOverwrite it?'] = "Vous avez déjà une priorité « %s ».\nL’écraser ?"
L['Create a new Priority named "%s" from the imported data?'] =
    "Créer une priorité nommée « %s » à partir des données importées ?"
L["Select a Priority pack to export."] = "Choisissez un pack de priorité à exporter."
L["Priority Export String"] = "Chaîne d’export de la priorité"
L["Press CTRL+A to select, then CTRL+C to copy."] =
    "Appuyez sur CTRL+A pour tout sélectionner, puis CTRL+C pour copier."
L["Summary"] = "Résumé"
L["This is a default priority package.  It will be automatically updated when the addon is updated.  If you want to customize this priority, make a copy by clicking |TInterface\\Addons\\Hekili\\Textures\\WhiteCopy:0|t.|r"] =
    "Ceci est un pack de priorité par défaut.  Il est mis à jour automatiquement avec l’addon.  Pour personnaliser cette priorité, faites-en une copie en cliquant sur |TInterface\\Addons\\Hekili\\Textures\\WhiteCopy:0|t.|r"
L["Active"] = "Active"
L["If checked, the addon's recommendations for this specialization are based on this priority package."] =
    "Si coché, les recommandations de l’addon pour cette spécialisation reposent sur ce pack de priorité."
L["Only alphanumeric characters, spaces, parentheses, underscores, and apostrophes are allowed in pack names."] =
    "Seuls les caractères alphanumériques, espaces, parenthèses, tirets bas et apostrophes sont autorisés dans les noms de pack."
L["Copy Priority"] = "Copier la priorité"
L["Create a copy of this priority pack?"] = "Créer une copie de ce pack de priorité ?"
L["Reload Priority"] = "Recharger la priorité"
L["Reload this priority pack from defaults?"] = "Recharger ce pack de priorité depuis les valeurs par défaut ?"
L["Delete Priority"] = "Supprimer la priorité"
L["Delete this priority package?"] = "Supprimer ce pack de priorité ?"
L["Source"] = "Source"
L["If this Priority was generated with a SimulationCraft profile, the profile can be stored or retrieved here.  The profile can also be re-imported or overwritten with a newer profile."] =
    "Si cette priorité a été produite à partir d’un profil SimulationCraft, le profil peut être stocké ou récupéré ici.  Le profil peut aussi être réimporté ou remplacé par un profil plus récent."
L["If the Priority is based on a SimulationCraft profile or a popular guide, it is a good idea to provide a link to the source (especially before sharing)."] =
    "Si la priorité repose sur un profil SimulationCraft ou un guide connu, c’est une bonne idée d’indiquer un lien vers la source (surtout avant de la partager)."
L["Author"] = "Auteur"
L["The author field is automatically filled out when creating a new Priority.  You can update it here."] =
    "Le champ auteur est rempli automatiquement à la création d’une priorité.  Vous pouvez le modifier ici."
L["Last Updated"] = "Dernière mise à jour"
L["This date is automatically updated when any changes are made to the action lists for this Priority."] =
    "Cette date est mise à jour automatiquement à chaque changement des listes d’actions de cette priorité."
L["Priority (SimulationCraft Action Priority List)"] = "Priorité (liste de priorités d’actions SimulationCraft)"
L["If this pack's action lists were imported from a SimulationCraft profile, the profile is included here."] =
    "Si les listes d’actions de ce pack ont été importées d’un profil SimulationCraft, le profil est inclus ici."
L["Changes will not be applied until Import is clicked."] =
    "Les changements ne seront appliqués qu’après un clic sur Importer."
L["|cFFFF0000You do not need to import a SimulationCraft profile to use this addon. No support is offered for custom or imported priorities from elsewhere.|r\n\n|cFF00CCFFThe default priorities included within the addon are kept up to date, are compatible with your character, and do not require additional changes.|r\n\n"] =
    "|cFFFF0000Vous n’avez pas besoin d’importer un profil SimulationCraft pour utiliser cet addon. Aucune assistance n’est fournie pour les priorités personnalisées ou importées d’ailleurs.|r\n\n|cFF00CCFFLes priorités par défaut incluses dans l’addon sont tenues à jour, compatibles avec votre personnage et ne demandent aucun changement.|r\n\n"
L["%sImport"] = "%sImporter"
L["Clear existing action list(s) and load the priority above."] =
    "Vide la ou les listes d’actions existantes et charge la priorité ci-dessus."
L["You must be in the |T%d:0|t |cFFFFD100%s|r specialization to import this priority."] =
    "Vous devez être en spécialisation |T%d:0|t |cFFFFD100%s|r pour importer cette priorité."
L["\n|cFF00CCFFBefore trying to import a profile, please consider the following:|r\n\n |cFFFFD100•|r SimulationCraft action lists tend not to change significantly for individual characters.  The profiles are written to include conditions that work for all gear, talent, and other factors combined.\n\n |cFFFFD100•|r Most SimulationCraft action lists require some additional customization to work with the addon.  For example, |cFFFFD100target_if|r works, but very little can be detected on enemies you are not targeting; with |cFFFFD100min:|r or |cFFFFD100max:|r it has no effect, because Hekili cannot compare enemies.\n\n |cFFFFD100•|r Some SimulationCraft action profiles are revised for the addon to be more efficient and use less processing time.\n\n |cFFFFD100•|r This feature has been left in for tinkerers and advanced users.\n\n"] =
    "\n|cFF00CCFFAvant d’essayer d’importer un profil, gardez ceci en tête :|r\n\n |cFFFFD100•|r Les listes d’actions SimulationCraft changent rarement beaucoup d’un personnage à l’autre.  Les profils sont écrits avec des conditions qui marchent pour tous les équipements, talents et autres facteurs réunis.\n\n |cFFFFD100•|r La plupart des listes d’actions SimulationCraft demandent quelques adaptations pour fonctionner avec l’addon.  Par exemple, |cFFFFD100target_if|r fonctionne, mais on ne peut détecter que très peu de choses sur les ennemis que vous ne ciblez pas ; avec |cFFFFD100min:|r ou |cFFFFD100max:|r, il n’a aucun effet, car Hekili ne peut pas comparer les ennemis.\n\n |cFFFFD100•|r Certains profils d’actions SimulationCraft sont retravaillés pour l’addon afin d’être plus efficaces et de prendre moins de temps de calcul.\n\n |cFFFFD100•|r Cette fonction est gardée pour les bricoleurs et les utilisateurs avancés.\n\n"
L["Import Log"] = "Journal d’import"
L["Action Lists"] = "Listes d’actions"
L["Action Lists are used to determine which abilities should be used at what time."] =
    "Les listes d’actions servent à déterminer quelles techniques utiliser et à quel moment."
L["Action List"] = "Liste d’actions"
L["Select the action list to view or modify."] = "Choisissez la liste d’actions à consulter ou modifier."
L["Create a New Action List"] = "Créer une liste d’actions"
L["Delete this Action List"] = "Supprimer cette liste d’actions"
L["Delete this action list?"] = "Supprimer cette liste d’actions ?"
L["Entry"] = "Entrée"
L["Select the entry to modify in this action list.\n\nEntries in red are disabled, have no action set, have a conditional error, or use actions that are disabled/toggled off."] =
    "Choisissez l’entrée à modifier dans cette liste d’actions.\n\nLes entrées en rouge sont désactivées, n’ont pas d’action, ont une erreur de condition ou utilisent des actions désactivées."
L["Unassigned"] = "Non attribuée"
L["reset |cff00ccff%s|r"] = "réinitialiser |cff00ccff%s|r"
L["unassigned"] = "non attribuée"
L["|cff00ccff%s|r default = |cffffd100%s|r"] = "|cff00ccff%s|r par défaut = |cffffd100%s|r"
L["set |cff00ccff%s|r = |cffffd100%s|r"] = "régler |cff00ccff%s|r = |cffffd100%s|r"
L["nothing"] = "rien"
L["%s, if |cffffd100%s|r"] = "%s, si |cffffd100%s|r"
L["|cff00ccff(not set)|r"] = "|cff00ccff(non défini)|r"
L["|cff00ccff(not found)|r"] = "|cff00ccff(introuvable)|r"
L["Delete this entry?"] = "Supprimer cette entrée ?"
L["If disabled, this entry will not be shown even if its criteria are met."] =
    "Si désactivée, cette entrée n’est jamais affichée, même si ses critères sont remplis."
L["Action"] = "Action"
L["Select the action that will be recommended when this entry's criteria are met."] =
    "Choisissez l’action recommandée quand les critères de cette entrée sont remplis."
L["Specify the buff to remove."] = "Indiquez l’amélioration à retirer."
L["Specify the rotation window to open or close."] = "Indiquez la fenêtre de rotation à ouvrir ou fermer."
L["Specify the action to cancel; the result is that the addon will allow the channel to be removed immediately."] =
    "Indiquez l’action à annuler : l’addon permet alors d’interrompre la canalisation immédiatement."
L["When checked, this entry waits until the player has enough energy for the ability's full bonus from extra energy."] =
    "Si coché, cette entrée attend que vous ayez assez d’énergie pour le bonus complet de la technique lié à l’énergie en plus."
L["Captions are |cFFFF0000very|r short descriptions that can appear on the icon of a recommended ability.\n\nThis can be useful for understanding why an ability was recommended at a particular time.\n\nRequires Captions to be enabled on each display."] =
    "Les légendes sont des descriptions |cFFFF0000très|r courtes qui peuvent s’afficher sur l’icône d’une technique recommandée.\n\nUtile pour comprendre pourquoi une technique a été recommandée à un moment donné.\n\nNécessite d’activer les légendes dans chaque affichage."
L["Text shown on the recommendation while the Label Condition (if any) holds, e.g. a downranking note."] =
    "Texte affiché sur la recommandation tant que la condition d’étiquette (s’il y en a une) est vraie, par ex. une note de rang inférieur."
L["If entered, the Label shows only while this is true."] =
    "Si renseignée, l’étiquette ne s’affiche que tant que ceci est vrai."
L["A texture file ID or path to show on the recommendation in place of the ability's icon while the Icon Condition (if any) holds. A path is resolved when the list loads; a bare file ID is not checked."] =
    "Un ID de fichier de texture ou un chemin à afficher sur la recommandation à la place de l’icône de la technique tant que la condition d’icône (s’il y en a une) est vraie. Un chemin est résolu au chargement de la liste ; un ID de fichier seul n’est pas vérifié."
L["Not a texture file; this line's icon is not overridden."] =
    "Pas un fichier de texture ; l’icône de cette ligne n’est pas remplacée."
L["If entered, the Icon shows only while this is true."] =
    "Si renseignée, l’icône ne s’affiche que tant que ceci est vrai."
L["Condition"] = "Condition"
L["This allows you to provide text that explains this entry, which will show when you Pause and mouseover the ability to see why this entry was recommended."] =
    "Vous permet d’ajouter un texte qui explique cette entrée ; il s’affiche quand vous mettez en pause et survolez la technique pour voir pourquoi cette entrée a été recommandée."
L["Specify a name for this variable.  Variables must be lowercase with no spaces or symbols aside from the underscore."] =
    "Indiquez un nom pour cette variable.  Les variables s’écrivent en minuscules, sans espace ni symbole à part le tiret bas."
L["Variables must be at least 3 characters in length."] = "Les variables doivent faire au moins 3 caractères."
L["Invalid characters entered.  Try again."] = "Caractères invalides.  Réessayez."
L["Set Default Value"] = "Valeur par défaut"
L["Not Set"] = "Non défini"
L["Pool for Next Entry (%s)"] = "Accumuler pour l’entrée suivante (%s)"
L["If checked, the addon will pool resources until the next entry has enough resources to use."] =
    "Si coché, l’addon accumule les ressources jusqu’à ce que l’entrée suivante en ait assez pour être utilisée."
L["Pooling Time"] = "Durée d’accumulation"
L["Kept with the line and in exports, but it has no effect here: the entries below this one wait while its conditions are true, and are shown from the time they stop being true."] =
    "Conservée avec la ligne et dans les exports, mais sans effet ici : les entrées sous celle-ci attendent tant que ses conditions sont vraies, et s’affichent à partir du moment où elles cessent de l’être."
L["Specify the amount of extra resources to pool in addition to what is needed for the next entry."] =
    "Indiquez la quantité de ressources à accumuler en plus de ce qu’il faut pour l’entrée suivante."
L["Specify Conditions that must be met for this action to be recommended or used in generating recommendations."] =
    "Indiquez les conditions à remplir pour que cette action soit recommandée ou utilisée dans le calcul des recommandations."
L["Provide the value to store (or calculate) when this variable is invoked.\n\nIf Conditions are provided, this value is set when Conditions are met."] =
    "Indiquez la valeur à stocker (ou calculer) quand cette variable est appelée.\n\nSi des conditions sont données, cette valeur est définie quand elles sont remplies."
L["Provide the value to store (or calculate) if Conditions are not met."] =
    "Indiquez la valeur à stocker (ou calculer) si les conditions ne sont pas remplies."
L["Display"] = "Affichage"
L["Show Unused Modifiers (if applicable)"] = "Afficher les modificateurs inutilisés (le cas échéant)"
L["If checked, additional modifiers that are not currently used by this entry."] =
    "Si coché, affiche les modificateurs supplémentaires que cette entrée n’utilise pas pour l’instant."
L["If checked, the addon will check each available target and show whether to switch targets."] =
    "Si coché, l’addon vérifie chaque cible disponible et indique s’il faut changer de cible."
L["If cycle targets is checked, the addon will check up to the specified number of targets."] =
    "Si « Parcourir les cibles » est coché, l’addon vérifie jusqu’à ce nombre de cibles."
L["If checked, this entry can only be recommended when your character movement matches the setting."] =
    "Si coché, cette entrée n’est recommandée que si le déplacement de votre personnage correspond au réglage."
L["If set, this entry can only be recommended when your movement matches the setting."] =
    "Si défini, cette entrée n’est recommandée que si votre déplacement correspond au réglage."
L["If checked, this entry can be checked even if the global cooldown (GCD) is active."] =
    "Si coché, cette entrée peut être vérifiée même pendant le temps de recharge global (GCD)."
L["If checked, this entry can be checked even if you are already casting or channeling."] =
    "Si coché, cette entrée peut être vérifiée même si vous incantez ou canalisez déjà."
L["If checked, this entry can only be used if you are channeling another spell."] =
    "Si coché, cette entrée ne peut être utilisée que si vous canalisez un autre sort."
L["Timeline style: 0 is off; a tier (1 highest) makes this entry a focus candidate. When it is predicted within the focus horizon it takes the Now circle; the lowest tier wins, then the soonest."] =
    "Style Chronologie : 0 = désactivé ; un niveau (1 le plus haut) fait de cette entrée une candidate à la mise en avant. Quand elle est prévue dans l’horizon de mise en avant, elle prend le cercle Maintenant ; le niveau le plus bas l’emporte, puis la plus proche."
L["If set, this entry cannot be recommended unless this time has passed since the last time the ability was used."] =
    "Si défini, cette entrée ne peut être recommandée que si ce délai s’est écoulé depuis la dernière utilisation de la technique."
L["If checked, the Conditions (above) must be met immediately for this action to be recommended or used."] =
    "Si coché, les conditions (ci-dessus) doivent être remplies immédiatement pour que cette action soit recommandée ou utilisée."
L["If entered, these Immediate Criteria must be met before the Conditions above will be tested."] =
    "Si renseignés, ces critères immédiats doivent être remplis avant que les conditions ci-dessus soient testées."
L["List Name"] = "Nom de la liste"
L["Action list names should be at least 2 characters in length."] =
    "Un nom de liste d’actions doit faire au moins 2 caractères."
L["There is already an action list by that name."] = "Une liste d’actions porte déjà ce nom."
L["Only alphanumeric characters and underscores can be used in list names."] =
    "Seuls les caractères alphanumériques et les tirets bas sont autorisés dans les noms de liste."
L["Add List"] = "Ajouter la liste"
L["Cancel"] = "Annuler"
L["Create New Entry"] = "Créer une entrée"
L["|cff777777<No message provided>|r"] = "|cff777777<Aucun message>|r"
L["|cffa0a0ffAutomatic Stress Test:|r "] = "|cffa0a0ffTest de charge automatique :|r "
L["|cffff0000WARNING:|r There are unresolved Warnings related to this priority. Please review before exporting."] =
    "|cffff0000ATTENTION :|r des avertissements non résolus concernent cette priorité. Vérifiez-les avant d’exporter."
L["|cffffff00NOTICE:|r There are unresolved Warnings since reloading the UI. These may not be related to this priority."] =
    "|cffffff00REMARQUE :|r des avertissements non résolus existent depuis le rechargement de l’interface. Ils ne concernent peut-être pas cette priorité."
L["|cff00ff00No warnings or errors detected!|r\n"] = "|cff00ff00Aucun avertissement ni erreur détecté !|r\n"
L["Stress Test Results"] = "Résultats du test de charge"
L["Toggles"] = "Bascules"
L["Toggles are keybindings that can be used to control which abilities may be recommended and where they are displayed."] =
    "Les bascules sont des raccourcis qui contrôlent quelles techniques peuvent être recommandées et où elles s’affichent."
L["Damage Cooldowns"] = "Temps de recharge offensifs"
L["Toggle Major and Minor Cooldowns to ensure they are recommended at ideal times."] =
    "Basculez les temps de recharge majeurs et mineurs pour qu’ils soient recommandés aux moments idéaux."
L["Major Cooldowns"] = "Temps de recharge majeurs"
L["Set a key to toggle recommendations of Major Cooldowns on or off."] =
    "Choisissez une touche pour activer ou désactiver les recommandations des temps de recharge majeurs."
L["Enable Major Cooldowns"] = "Activer les temps de recharge majeurs"
L["If checked, abilities and items that require the |cFFFFD100Major Cooldowns|r toggle can be recommended.\n\nThis toggle generally applies to major damage abilities with cooldowns of 60 seconds or greater.\n\nAbilities may be added/removed from this toggle in |cFFFFD100Abilities|r and/or |cFFFFD100Gear and Items|r sections."] =
    "Si coché, les techniques et objets qui requièrent la bascule |cFFFFD100Temps de recharge majeurs|r peuvent être recommandés.\n\nCette bascule concerne en général les grosses techniques de dégâts avec un temps de recharge de 60 secondes ou plus.\n\nVous pouvez ajouter ou retirer des techniques de cette bascule dans les sections |cFFFFD100Techniques|r et/ou |cFFFFD100Équipement et objets|r."
L["Show in Separate %s Cooldowns Display"] = "Afficher à part (%s Temps de recharge)"
L["If checked, abilities controlled by this toggle will be shown separately in your |W%s |cFFFFD100Major Cooldowns|r|w display when the toggle is enabled.\n\nThis is an experimental feature and may not work well for some specializations."] =
    "Si coché, les techniques contrôlées par cette bascule s’affichent à part dans votre affichage |W%s |cFFFFD100Temps de recharge majeurs|r|w quand la bascule est activée.\n\nFonction expérimentale, qui peut mal fonctionner pour certaines spécialisations."
L["Active During %s"] = "Actif pendant %s"
L["If checked, when any %s effect is active, the |cFFFFD100Major Cooldowns|r toggle will be treated as enabled, even if unchecked."] =
    "Si coché, quand un effet %s est actif, la bascule |cFFFFD100Temps de recharge majeurs|r est traitée comme activée, même si elle est décochée."
L["If checked, when %s is active, the |cFFFFD100Major Cooldowns|r toggle will be treated as enabled, even if unchecked."] =
    "Si coché, quand %s est actif, la bascule |cFFFFD100Temps de recharge majeurs|r est traitée comme activée, même si elle est décochée."
L["Minor Cooldowns"] = "Temps de recharge mineurs"
L["Set a key to toggle recommendations of Minor Cooldowns on or off."] =
    "Choisissez une touche pour activer ou désactiver les recommandations des temps de recharge mineurs."
L["Enable Minor Cooldowns"] = "Activer les temps de recharge mineurs"
L["If checked, abilities that require the |cFFFFD100Minor Cooldowns|r toggle can be recommended.\n\nThis toggle generally applies to damage-boosting abilities with a cooldown of 30 to 60 seconds, or abilities that you may want to control separately from your major cooldowns.\n\nAbilities may be added/removed from this toggle in |cFFFFD100Abilities|r and/or |cFFFFD100Gear and Items|r sections."] =
    "Si coché, les techniques qui requièrent la bascule |cFFFFD100Temps de recharge mineurs|r peuvent être recommandées.\n\nCette bascule concerne en général les techniques qui augmentent les dégâts avec un temps de recharge de 30 à 60 secondes, ou celles que vous voulez contrôler à part de vos temps de recharge majeurs.\n\nVous pouvez ajouter ou retirer des techniques de cette bascule dans les sections |cFFFFD100Techniques|r et/ou |cFFFFD100Équipement et objets|r."
L["Auto-Enable when |cFFFFD100Major Cooldowns|r Active"] =
    "Activer auto. avec les |cFFFFD100Temps de recharge majeurs|r"
L["If checked, when |cFFFFD100Major Cooldowns|r are enabled (or auto-enabled), your |cFFFFD100Minor Cooldowns|r may be recommended even if the toggle itself is not checked."] =
    "Si coché, quand les |cFFFFD100Temps de recharge majeurs|r sont activés (ou activés automatiquement), vos |cFFFFD100Temps de recharge mineurs|r peuvent être recommandés même si leur bascule n’est pas cochée."
L["Set a key to toggle recommendations of Potions on or off."] =
    "Choisissez une touche pour activer ou désactiver les recommandations de potions."
L["Enable Potions"] = "Activer les potions"
L["If checked, abilities that require the |cFFFFD100Potions|r toggle can be recommended."] =
    "Si coché, les techniques qui requièrent la bascule |cFFFFD100Potions|r peuvent être recommandées."
L["If checked, when |cFFFFD100Major Cooldowns|r are enabled (or auto-enabled), your |cFFFFD100Potions|r may be recommended even if the toggle itself is not checked."] =
    "Si coché, quand les |cFFFFD100Temps de recharge majeurs|r sont activés (ou activés automatiquement), vos |cFFFFD100Potions|r peuvent être recommandées même si leur bascule n’est pas cochée."
L["Toggle whether priorities that move to reach the next ability show it out of range."] =
    "Choisissez si les priorités qui se déplacent pour atteindre la technique suivante l’affichent hors de portée."
L["Set a key to toggle Movement on or off."] = "Choisissez une touche pour activer ou désactiver le déplacement."
L["Enable Movement"] = "Activer le déplacement"
L["If checked, a priority that moves to reach its next ability shows that ability while you are out of range, tinted as out of range. If unchecked, the ability is hidden until you are in range."] =
    "Si coché, une priorité qui se déplace pour atteindre sa technique suivante affiche cette technique pendant que vous êtes hors de portée, teintée comme hors de portée. Si décoché, la technique est cachée jusqu’à ce que vous soyez à portée."
L["Interrupts and Defensives"] = "Interruptions et défensifs"
L["Toggle Interrupts (and other utility) and Defensives as needed."] =
    "Basculez les interruptions (et autres utilitaires) et les défensifs selon vos besoins."
L["Set a key to toggle recommendations of Interrupts (or utility abilities) on or off."] =
    "Choisissez une touche pour activer ou désactiver les recommandations d’interruptions (ou de techniques utilitaires)."
L["Enable Interrupts"] = "Activer les interruptions"
L["If checked, abilities that require the |cFFFFD100Interrupts|r toggle can be recommended"] =
    "Si coché, les techniques qui requièrent la bascule |cFFFFD100Interruptions|r peuvent être recommandées"
L["Show in Separate %s Interrupts Display"] = "Afficher à part (%s Interruptions)"
L["If checked, abilities that require the |cFFFFD100Interrupts|r toggle will be shown separately in your %s Interrupts display."] =
    "Si coché, les techniques qui requièrent la bascule |cFFFFD100Interruptions|r s’affichent à part dans votre affichage %s Interruptions."
L["Interrupt Timing"] = "Moment de l’interruption"
L["By default, interrupts are recommended when an enemy's cast has 0.25 seconds (or less) remaining.\n\nIf set to 2, an interrupt could be recommended when the cast has less than 2 seconds remaining.\n\nAn interrupt that triggers the global cooldown is recommended earlier, once your usual global cooldown plus this time remain."] =
    "Par défaut, les interruptions sont recommandées quand il reste 0,25 seconde (ou moins) à l’incantation ennemie.\n\nÀ 2, une interruption peut être recommandée quand il reste moins de 2 secondes à l’incantation.\n\nUne interruption qui déclenche le temps de recharge global est recommandée plus tôt, dès qu’il ne reste que votre temps de recharge global habituel plus cette durée."
L["Set a key to toggle recommendations of Defensives on or off.\n\nThis toggle applies primarily to Tank specializations."] =
    "Choisissez une touche pour activer ou désactiver les recommandations de défensifs.\n\nCette bascule concerne surtout les spécialisations de tank."
L["Enable Defensives"] = "Activer les défensifs"
L["If checked, abilities that require the |cFFFFD100Defensives|r toggle can be recommended.\n\nThis toggle applies primarily to Tank specializations."] =
    "Si coché, les techniques qui requièrent la bascule |cFFFFD100Défensifs|r peuvent être recommandées.\n\nCette bascule concerne surtout les spécialisations de tank."
L["Show in Separate %s Defensives Display"] = "Afficher à part (%s Défensifs)"
L["If checked, defensive/mitigation abilities will be shown separately in your |W%s |cFFFFD100Defensives|r|w display.\n\nThis toggle applies primarily to Tank specializations."] =
    "Si coché, les techniques défensives et d’atténuation s’affichent à part dans votre affichage |W%s |cFFFFD100Défensifs|r|w.\n\nCette bascule concerne surtout les spécialisations de tank."
L["Display Control"] = "Contrôle de l’affichage"
L["Cycle through your preferred Display Modes using the keybinding you select."] =
    "Faites défiler vos modes d’affichage préférés avec le raccourci de votre choix."
L["Display Mode"] = "Mode d’affichage"
L["Pressing this binding will cycle your Display Mode through the options checked below."] =
    "Ce raccourci fait défiler votre mode d’affichage parmi les options cochées ci-dessous."
L["Select Display Mode"] = "Choisir le mode d’affichage"
L["Select your Display Mode."] = "Choisissez votre mode d’affichage."
L["Automatic"] = "Automatique"
L["Single-Target"] = "Mono-cible"
L["AOE (Multi-Target)"] = "AoE (multi-cible)"
L["Fixed Dual Display"] = "Double affichage fixe"
L["Reactive Dual Display"] = "Double affichage réactif"
L["Select the |cFFFFD100Display Modes|r that you wish to use.  Each time you press your |cFFFFD100Display Mode|r keybinding, the addon will switch to the next checked mode."] =
    "Choisissez les |cFFFFD100modes d’affichage|r que vous voulez utiliser.  À chaque appui sur votre raccourci |cFFFFD100Mode d’affichage|r, l’addon passe au mode coché suivant."
L["(Default)"] = "(Par défaut)"
L["If checked, the Display Mode toggle can select Automatic mode.\n\nThe Primary display shows recommendations based upon the detected number of enemies (based on your specialization's options)."] =
    "Si coché, la bascule de mode d’affichage peut choisir le mode Automatique.\n\nL’affichage Principal montre des recommandations selon le nombre d’ennemis détectés (d’après les options de votre spécialisation)."
L["%s Uses Primary Display\n%s Recommendations based on Targets Detected"] =
    "%s Utilise l’affichage Principal\n%s Recommandations selon les cibles détectées"
L["If checked, the Display Mode toggle can select Single-Target mode.\n\nThe Primary display shows recommendations as though you have one target (even if more targets are detected)."] =
    "Si coché, la bascule de mode d’affichage peut choisir le mode Mono-cible.\n\nL’affichage Principal montre des recommandations comme si vous n’aviez qu’une cible (même si plus de cibles sont détectées)."
L["%s Uses Primary Display\n%s Recommendations based on 1 Target\n%s Useful when Focusing Damage on a High-Priority Enemy"] =
    "%s Utilise l’affichage Principal\n%s Recommandations pour 1 cible\n%s Utile pour concentrer les dégâts sur un ennemi prioritaire"
L["If checked, the Display Mode toggle can select AOE mode.\n\nThe Primary display shows recommendations as though you have at least |cFFFFD100%d|r targets (even if fewer are detected).\n\nThe number of targets is set in your specialization's options."] =
    "Si coché, la bascule de mode d’affichage peut choisir le mode AoE.\n\nL’affichage Principal montre des recommandations comme si vous aviez au moins |cFFFFD100%d|r cibles (même si moins sont détectées).\n\nLe nombre de cibles se règle dans les options de votre spécialisation."
L["%s Uses Primary Display\n%s Recommendations based on at least |cFFFFD100%d|r Targets\n"] =
    "%s Utilise l’affichage Principal\n%s Recommandations pour au moins |cFFFFD100%d|r cibles\n"
L["Dual"] = "Double"
L["If checked, the Display Mode toggle can select Dual mode.\n\nThe Primary display shows single-target recommendations and the AOE display shows recommendations for |cFFFFD100%d|r or more targets (even if fewer are detected).\n\nThe number of AOE targets is set in your specialization's options."] =
    "Si coché, la bascule de mode d’affichage peut choisir le mode Double.\n\nL’affichage Principal montre les recommandations mono-cible et l’affichage AoE celles pour |cFFFFD100%d|r cibles ou plus (même si moins sont détectées).\n\nLe nombre de cibles AoE se règle dans les options de votre spécialisation."
L["%s Uses Two Displays: Primary and AOE\n%s Primary Display's Recommendations based on 1 Target\n%s AOE Display's Recommendations based on at least |cFFFFD100%d|r Targets\n%s Useful for Ranged Specializations using Damage-Based Target Detection\n"] =
    "%s Utilise deux affichages : Principal et AoE\n%s Recommandations de l’affichage Principal pour 1 cible\n%s Recommandations de l’affichage AoE pour au moins |cFFFFD100%d|r cibles\n%s Utile pour les spécialisations à distance qui détectent les cibles par les dégâts\n"
L["If checked, the Display Mode toggle can select Reactive mode.\n\nThe Primary display shows single-target recommendations, while the AOE display remains hidden until/unless |cFFFFD100%d|r or more targets are detected."] =
    "Si coché, la bascule de mode d’affichage peut choisir le mode Réactif.\n\nL’affichage Principal montre les recommandations mono-cible, et l’affichage AoE reste caché tant que moins de |cFFFFD100%d|r cibles sont détectées."
L["%s Uses Two Displays: Primary and AOE\n%s Primary Display's Recommendations based on 1 Target\n%s AOE Display Shown when |cFFFFD100%d|r+ Targets Detected"] =
    "%s Utilise deux affichages : Principal et AoE\n%s Recommandations de l’affichage Principal pour 1 cible\n%s Affichage AoE visible à partir de |cFFFFD100%d|r cibles détectées"
L["Troubleshooting"] = "Dépannage"
L["These keybindings help provide critical information when troubleshooting or reporting issues."] =
    "Ces raccourcis donnent des infos essentielles pour le dépannage ou le signalement de problèmes."
L["Unpause"] = "Reprendre"
L["Pause"] = "Pause"
L["Set a key to pause processing of your action lists. Your current display(s) will freeze, and you can mouseover each icon to see information about the displayed action.\n\nThis will also create a Snapshot that can be used for troubleshooting and error reporting."] =
    "Choisissez une touche pour mettre en pause le traitement de vos listes d’actions. Vos affichages se figent, et vous pouvez survoler chaque icône pour voir des infos sur l’action affichée.\n\nCela crée aussi un instantané utile pour le dépannage et le signalement d’erreurs."
L["Snapshot"] = "Instantané"
L["Set a key to make a snapshot (without pausing) that can be viewed on the Snapshots tab.  This can be useful information for testing and debugging."] =
    "Choisissez une touche pour créer un instantané (sans pause), consultable dans l’onglet Instantanés.  Utile pour les tests et le débogage."
L["Custom Toggles"] = "Bascules perso"
L["These toggles allow for the creation of custom keybindings to control specific abilities."] =
    "Ces bascules vous permettent de créer des raccourcis personnalisés pour contrôler des techniques précises."
L["Custom #1"] = "Perso n°1"
L["Set a key to toggle your first custom set."] =
    "Choisissez une touche pour basculer votre premier ensemble personnalisé."
L["Enable Custom #1"] = "Activer Perso n°1"
L["If checked, abilities linked to Custom #1 can be recommended."] =
    "Si coché, les techniques liées à Perso n°1 peuvent être recommandées."
L["Custom #1 Name"] = "Nom de Perso n°1"
L["Specify a descriptive name for this custom toggle."] = "Donnez un nom descriptif à cette bascule personnalisée."
L["Custom #2"] = "Perso n°2"
L["Set a key to toggle your second custom set."] =
    "Choisissez une touche pour basculer votre deuxième ensemble personnalisé."
L["Enable Custom #2"] = "Activer Perso n°2"
L["If checked, abilities linked to Custom #2 can be recommended."] =
    "Si coché, les techniques liées à Perso n°2 peuvent être recommandées."
L["Custom #2 Name"] = "Nom de Perso n°2"
L["Skeleton"] = "Squelette"
L["A rough skeleton of your current spec, for development purposes only."] =
    "Un squelette sommaire de votre spé actuelle, pour le développement uniquement."
L["Generate Skeleton"] = "Générer le squelette"
L["Warnings"] = "Avertissements"
L["Warning Identifier"] = "ID de l’avertissement"
L["Warning Information"] = "Détails de l’avertissement"
L["General"] = "Général"
L["Welcome to Hekili Forever; includes general information and essential links."] =
    "Bienvenue dans Hekili Forever ; infos générales et liens essentiels."
L["Enables or disables the addon."] = "Active ou désactive l’addon."
L["Hide Minimap Icon"] = "Cacher l’icône minicarte"
L["If checked, the minimap icon will be hidden."] = "Si coché, l’icône de la minicarte est cachée."
L["Monitor Performance"] = "Suivi des performances"
L["If checked, the addon will track processing time and volume of events."] =
    "Si coché, l’addon mesure le temps de traitement et le volume d’événements."
L["|cFF00CCFFHekili Forever|r is a fork of the original |cFFFFD100Hekili|r project, made with the explicit permission of its original author. It is based on the original work by Hekili and its maintainers, modified for WoW Forever by defzach from October 2026, and it is |cffff0000not|r the original project: please report problems on the Hekili Forever GitHub page below, never to the original Hekili authors.\n\nHekili Forever is free software under the GNU General Public License version 3 or (at your option) any later version; the full text is in the LICENSE file in the addon folder.\n\nSee the |cFFFFD100Snapshots (Troubleshooting)|r section for how to report a bug.\n\n"] =
    "|cFF00CCFFHekili Forever|r est un fork du projet original |cFFFFD100Hekili|r, réalisé avec l’autorisation explicite de son auteur original. Il repose sur le travail original d’Hekili et de ses mainteneurs, modifié pour WoW Forever par defzach depuis octobre 2026, et ce n’est |cffff0000pas|r le projet original : signalez les problèmes sur la page GitHub d’Hekili Forever ci-dessous, jamais aux auteurs originaux d’Hekili.\n\nHekili Forever est un logiciel libre sous licence GNU General Public License version 3 ou (à votre choix) toute version ultérieure ; le texte complet se trouve dans le fichier LICENSE du dossier de l’addon.\n\nVoir la section |cFFFFD100Instantanés (dépannage)|r pour savoir comment signaler un bug.\n\n"
L["Find Hekili Forever updates on GitHub."] = "Retrouvez les mises à jour d’Hekili Forever sur GitHub."
L["Find Hekili Forever updates on CurseForge."] = "Retrouvez les mises à jour d’Hekili Forever sur CurseForge."
L["Report Issue"] = "Signaler un problème"
L["APL Reference"] = "Référence APL"
L["Getting Started"] = "Premiers pas"
L["This section serves as a quick tutorial and explanation of the addon."] =
    "Cette section est un petit tutoriel qui explique l’addon."
L["Welcome to Hekili Forever\n"] = "Bienvenue dans Hekili Forever\n"
L["This section is a quick overview of the addon basics. At the end, you will also find answers to a few of the most common questions we get on GitHub. \n\n|cFF00CCFFTaking a couple minutes to read it is highly encouraged to improve your experience!|r\n\n"] =
    "Cette section donne un aperçu rapide des bases de l’addon. À la fin, vous trouverez aussi les réponses à quelques-unes des questions qu’on nous pose le plus sur GitHub. \n\n|cFF00CCFFPrenez deux minutes pour la lire, ça améliorera vraiment votre expérience !|r\n\n"
L["How To Use Toggles"] = "Utiliser les bascules"
L["The addon has several |cFFFFD100Toggles|r available that help you control the type of recommendations you receive while in combat, which can be toggled via hotkeys.  See the |cFFFFD100Toggles|r section for specifics.\n\n|cFFFFD100Damage Cooldowns|r:  Your major DPS cooldowns are assigned to the |cFF00CCFFCooldowns|r toggle.  This allows you to enable/disable these abilities in combat by using a keybind, which can prevent the addon from recommending your important cooldowns in some undesireable scenarios such as: \n• At the end of a dungeon pack\n• During a raid boss invulnerability phase, or right before a bonus damage phase\n\nYou can add/remove abilities from these toggles in the |cFFFFD100Abilities|r or |cFFFFD100Gear and Items|r sections. \n\n|cFF00CCFFLearning to use the Cooldowns toggle while playing can greatly increase your dps!|r\n\n"] =
    "L’addon propose plusieurs |cFFFFD100bascules|r qui vous aident à contrôler le type de recommandations reçues en combat, et qui se basculent par raccourci.  Voir la section |cFFFFD100Bascules|r pour les détails.\n\n|cFFFFD100Temps de recharge offensifs|r :  vos gros temps de recharge de DPS sont rattachés à la bascule |cFF00CCFFTemps de recharge|r.  Vous pouvez ainsi activer ou désactiver ces techniques en combat avec un raccourci, ce qui évite que l’addon recommande vos temps de recharge importants dans des situations malvenues, par exemple : \n• À la fin d’un pack en donjon\n• Pendant une phase d’invulnérabilité d’un boss de raid, ou juste avant une phase de dégâts bonus\n\nVous pouvez ajouter ou retirer des techniques de ces bascules dans les sections |cFFFFD100Techniques|r ou |cFFFFD100Équipement et objets|r. \n\n|cFF00CCFFApprendre à vous servir de la bascule Temps de recharge en jouant peut nettement augmenter votre DPS !|r\n\n"
L["Setting up your displays"] = "Configurer vos affichages"
L["|cFFFFD100Displays|r are where Hekili Forever shows you the recommended spells and items to cast, with the |cFF00CCFFPrimary|r display being your DPS priority. When this options window is open, all displays are visible.\n\n|cFFFFD100Displays|r can be moved by:\n• Clicking and Dragging them\n  - You can move this window out of the way by clicking the |cFFFFD100Hekili Forever %s |rtitle at the very top and dragging it out of the way.\n  - Or, you can type |cFFFFD100/hek move|r to allow displays to be moved, but without opening the options. Type it again to lock the displays.\n• Setting precise X/Y positioning in the |cFFFFD100Displays|r section, on each display's |cFFFFD100Icon|r tab.\n\nBy default, the addon uses |cFFFFD100Automatic|r Mode, which decides whether to do a |cFF00CCFFSingle-Target|r or |cFF00CCFFAoE (Multi-Target)|r rotation based on the number of targets detected. You can enable other types of displays in the |cFFFFD100Toggles|r > |cFFFFD100Display Control|r section. There are also other types of displays you can use, with options to display them separately from your |cFF00CCFFPrimary|r display.\n\nAdditional Displays:\n• |cFF00CCFFCooldowns|r\n• |cFF00CCFFInterrupts|r\n• |cFF00CCFFDefensives|r\n\n"] =
    "Les |cFFFFD100affichages|r sont l’endroit où Hekili Forever vous montre les sorts et objets recommandés, l’affichage |cFF00CCFFPrincipal|r étant votre priorité DPS. Quand cette fenêtre d’options est ouverte, tous les affichages sont visibles.\n\nPour déplacer les |cFFFFD100affichages|r :\n• Cliquez et faites-les glisser\n  - Vous pouvez écarter cette fenêtre en cliquant sur le titre |cFFFFD100Hekili Forever %s |rtout en haut et en la faisant glisser.\n  - Ou tapez |cFFFFD100/hek move|r pour pouvoir déplacer les affichages sans ouvrir les options. Retapez-le pour verrouiller les affichages.\n• Réglez une position X/Y précise dans la section |cFFFFD100Affichages|r, dans l’onglet |cFFFFD100Icône|r de chaque affichage.\n\nPar défaut, l’addon utilise le mode |cFFFFD100Automatique|r, qui choisit entre une rotation |cFF00CCFFMono-cible|r et |cFF00CCFFAoE (multi-cible)|r selon le nombre de cibles détectées. Vous pouvez activer d’autres types d’affichage dans la section |cFFFFD100Bascules|r > |cFFFFD100Contrôle de l’affichage|r. Il existe aussi d’autres types d’affichages, avec des options pour les montrer à part de votre affichage |cFF00CCFFPrincipal|r.\n\nAffichages supplémentaires :\n• |cFF00CCFFTemps de recharge|r\n• |cFF00CCFFInterruptions|r\n• |cFF00CCFFDéfensifs|r\n\n"
L["Common questions and problems"] = "Questions et problèmes fréquents"
L["Top 3 questions/problems\n\n1. My keybinds aren't showing up right\n- |cFF00CCFFThis can happen with macros or stealth bars sometimes. You can manually tell the addon what keybind to use in the|r |cFFFFD100Abilities|r |cFF00CCFFsection. Find the spell from the dropdown and use the|r |cFFFFD100Override Keybind|r |cFF00CCFFbox. Same can be done with trinkets under|r |cFFFFD100Gear and Items|r.\n\n2. I don't recognize this spell! What is it?\n- |cFF00CCFFIt's probably a trinket. You can press |cFFFFD100alt-shift-p|r to pause the addon and hover over the icon to see what it is!|r\n\n3. How do I disable a certain ability or trinket?\n- |cFF00CCFFHead over to |cFFFFD100Abilities|r or |cFFFFD100Gear and Items|r, find it in the dropdown list, and disable it.\n\n|r\nI made it to the bottom but I still have an issue!\n- |cFF00CCFFHead on over to|r |cFFFFD100Snapshots (Troubleshooting)|r |cFF00CCFFfor more detailed instructions."] =
    "Les 3 questions et problèmes les plus fréquents\n\n1. Mes raccourcis ne s’affichent pas correctement\n- |cFF00CCFFÇa arrive parfois avec des macros ou des barres de camouflage. Vous pouvez indiquer à la main le raccourci à utiliser dans la section|r |cFFFFD100Techniques|r|cFF00CCFF. Trouvez le sort dans la liste déroulante et utilisez le champ|r |cFFFFD100Raccourci personnalisé|r|cFF00CCFF. Pareil pour les bijoux dans|r |cFFFFD100Équipement et objets|r.\n\n2. Je ne connais pas ce sort ! C’est quoi ?\n- |cFF00CCFFC’est sûrement un bijou. Appuyez sur |cFFFFD100alt-shift-p|r pour mettre l’addon en pause et survolez l’icône pour voir ce que c’est !|r\n\n3. Comment désactiver une technique ou un bijou précis ?\n- |cFF00CCFFAllez dans |cFFFFD100Techniques|r ou |cFFFFD100Équipement et objets|r, trouvez-le dans la liste déroulante et désactivez-le.\n\n|r\nJ’ai tout lu mais j’ai encore un problème !\n- |cFF00CCFFAllez voir|r |cFFFFD100Instantanés (dépannage)|r |cFF00CCFFpour des instructions plus détaillées."
L["Abilities"] = "Techniques"
L["Edit specific abilities, such as disabling, assigning to a toggle, overriding the keybind text or icon and more."] =
    "Modifiez des techniques précises : les désactiver, les rattacher à une bascule, remplacer le texte du raccourci ou l’icône, etc."
L["These options apply to your selected specialization."] = "Ces options s’appliquent à la spécialisation choisie."
L["Gear and Items"] = "Équipement et objets"
L["Edit specific items, such as disabling, assigning to a toggle, overriding the keybind text and more."] =
    "Modifiez des objets précis : les désactiver, les rattacher à une bascule, remplacer le texte du raccourci, etc."
L["Disable Gear and Items"] = "Désactiver équipement et objets"
L["If checked, no equipped trinkets, weapons, or armor with |cFF00FF00Use:|r effects will be recommended for |cFFFFD100%s|r, regardless of any other options selected below."] =
    "Si coché, aucun bijou, arme ou armure équipé avec un effet |cFF00FF00Utiliser :|r n’est recommandé pour |cFFFFD100%s|r, quelles que soient les autres options choisies ci-dessous."
L["this specialization"] = "cette spécialisation"
L["Cooldown Manager"] = "Gestionnaire de temps de recharge"
L["Hekili reads the Cooldown Manager to see when your buffs and debuffs are up. Turn a switch off and Hekili ignores that aura's items there. |cffffd100Gold|r: on a bar. |cff808080Grey|r: not on a bar; its switch applies when you add it."] =
    "Hekili lit le gestionnaire de temps de recharge pour savoir quand vos améliorations et affaiblissements sont actifs. Désactivez un interrupteur et Hekili ignore les éléments de cette aura. |cffffd100Doré|r : sur une barre. |cff808080Gris|r : pas sur une barre ; son interrupteur s’applique quand vous l’ajoutez."
L["Hekili tracks your buffs, debuffs and their stacks through the Cooldown Manager. Let Hekili set it up for you for more accurate recommendations; allowing Hekili to manage your cooldown manager will hide its icons, and you can switch back any time."] =
    "Hekili suit vos améliorations, vos affaiblissements et leurs cumuls via le gestionnaire de temps de recharge. Laissez Hekili le configurer pour vous pour des recommandations plus précises ; si Hekili gère votre gestionnaire de temps de recharge, ses icônes sont masquées, et vous pouvez revenir en arrière à tout moment."
L['Adds a layout "Hekili" that shows every aura Hekili reads, and hides the Cooldown Manager\'s icons and bars. Your own layout is saved first.'] =
    "Ajoute une disposition « Hekili » qui affiche chaque aura que lit Hekili, et masque les icônes et barres du gestionnaire de temps de recharge. Votre propre disposition est d’abord sauvegardée."
L['Let Hekili arrange the Cooldown Manager?\n\nA new layout "Hekili" (1 of your 5 layout slots) shows every aura Hekili reads. The Cooldown Manager\'s icons and bars become invisible. Your current layout is saved first: Restore puts it back exactly. A reload is needed to finish. Not available in combat.'] =
    "Laisser Hekili organiser le gestionnaire de temps de recharge ?\n\nUne nouvelle disposition « Hekili » (1 de vos 5 emplacements de disposition) affiche chaque aura que lit Hekili. Les icônes et barres du gestionnaire de temps de recharge deviennent invisibles. Votre disposition actuelle est d’abord sauvegardée : Restaurer la remet exactement. Un rechargement est nécessaire pour terminer. Indisponible en combat."
L["Undo"] = "Annuler"
L["Restore my Cooldown Manager"] = "Restaurer mon gestionnaire de temps de recharge"
L["Puts your own Cooldown Manager layout back: exactly as it was when nothing else changed, else only the Hekili layout is removed."] =
    "Remet votre propre disposition du gestionnaire de temps de recharge : exactement comme elle était si rien d’autre n’a changé, sinon seule la disposition Hekili est retirée."
L["Changes apply after combat."] = "Les changements s’appliquent après le combat."
L["Snapshots (Troubleshooting)"] = "Instantanés (dépannage)"
L["Learn how to report an issue with the addon, such as incorrect recommendations or bugs."] =
    "Apprenez à signaler un problème avec l’addon, comme des recommandations fausses ou des bugs."
L["Snapshots"] = "Instantanés"
L["Select a Snapshot"] = "Choisir un instantané"
L["Select a Snapshot to export."] = "Choisissez un instantané à exporter."
L["No snapshots have been generated."] = "Aucun instantané n’a été créé."
L["Take Screenshot"] = "Capture d’écran"
L["If checked, the addon will take a screenshot when you manually create a snapshot.\n\nSubmitting both with your issue tickets will provide useful information for investigation purposes."] =
    "Si coché, l’addon prend une capture d’écran quand vous créez un instantané à la main.\n\nJoindre les deux à vos tickets apporte des infos utiles à l’enquête."
L["What is a snapshot?"] = "Qu’est-ce qu’un instantané ?"
L["Snapshots are logs of the addon's decision-making process for a set of recommendations.  If you have questions about -- or disagree with -- the addon's recommendations, reviewing a snapshot can help identify what factors led to the specific recommendations that you saw.\n\nSnapshots only capture a specific point in time, and explain the current recommendation as well as all future recommendations based on icons shown. So if you show 3 icons in the addon, the snapshot will explain the current recommendation and the next 2.\n\nYou can also freeze the addon's recommendations using the |cffffd100Pause|r binding ( |cffffd100%s|r ).  Doing so will freeze the addon's recommendations, allowing you to mouseover the display and see which conditions were met to display those recommendations.  Press Pause again to unfreeze the addon.\n\n"] =
    "Les instantanés sont des journaux du raisonnement de l’addon pour un ensemble de recommandations.  Si vous vous posez des questions sur les recommandations de l’addon (ou n’êtes pas d’accord avec elles), un instantané peut aider à voir quels facteurs ont mené aux recommandations que vous avez vues.\n\nUn instantané ne capture qu’un moment précis, et explique la recommandation actuelle ainsi que toutes les suivantes selon les icônes affichées. Si vous affichez 3 icônes, l’instantané explique la recommandation actuelle et les 2 suivantes.\n\nVous pouvez aussi figer les recommandations de l’addon avec le raccourci |cffffd100Pause|r ( |cffffd100%s|r ).  Les recommandations sont alors figées, et vous pouvez survoler l’affichage pour voir quelles conditions ont mené à ces recommandations.  Appuyez de nouveau sur Pause pour reprendre.\n\n"
L["NOT BOUND"] = "PAS D’ASSOCIATION"
L["How do I get one?"] = "Comment en obtenir un ?"
L["|cFFFFD100When should I do it|r\nYou should generate the snapshot when the issue is actively happening. If you look at the recommendations and think \"this seems wrong\", that's when you should do it. Most of the time, issues can be recreated on an enemy in the open world.\n\nFor example, if the issue usually happens 20 seconds into your rotation, then an out-of-combat prepull snapshot isn't going to help the Dev or other community members diagnose and fix the issue.\n\n|cFFFFD100How do I do it|r\nYou can generate a snapshot one of 2 ways:\n• Pressing the snapshot keybind: |cffffd100%s|r\n• Pressing the pause keybind: |cffffd100%s|r\n\n|cFFFFD100Okay I made one, where is it?|r\nThe snapshot can be retrieved by picking it from dropdown list near the top of this window, then copying it from the textbox that appears. Be sure to press |cFFFFD100Ctrl + A|r before copying it so that you get the entire thing. It should be very, very long."] =
    "|cFFFFD100Quand le faire|r\nCréez l’instantané pendant que le problème se produit. Si vous regardez les recommandations et vous dites « ça a l’air faux », c’est le moment. La plupart du temps, le problème peut être reproduit sur un ennemi dans le monde ouvert.\n\nPar exemple, si le problème arrive en général 20 secondes après le début de votre rotation, un instantané hors combat avant le pull n’aidera ni le développeur ni la communauté à diagnostiquer et corriger le problème.\n\n|cFFFFD100Comment le faire|r\nVous pouvez créer un instantané de 2 façons :\n• En appuyant sur le raccourci d’instantané : |cffffd100%s|r\n• En appuyant sur le raccourci de pause : |cffffd100%s|r\n\n|cFFFFD100J’en ai un, où est-il ?|r\nChoisissez l’instantané dans la liste déroulante en haut de cette fenêtre, puis copiez-le depuis la zone de texte qui apparaît. Appuyez bien sur |cFFFFD100Ctrl + A|r avant de copier pour tout prendre. Il doit être très, très long."
L["How to Submit"] = "Comment l’envoyer"
L["With the Snapshot Data copied to your clipboard, navigate to Pastebin."] =
    "Une fois les données de l’instantané copiées dans votre presse-papiers, allez sur Pastebin."
L["Paste the Snapshot Data in the large textbox ( |cFFFFD100CTRL+V|r ), then click |cFFFFD100Create New Paste|r.\n\nCopy the link address from your browser and provide it in a GitHub issue report on the Hekili Forever page."] =
    "Collez les données de l’instantané dans la grande zone de texte ( |cFFFFD100CTRL+V|r ), puis cliquez sur |cFFFFD100Create New Paste|r.\n\nCopiez l’adresse du lien depuis votre navigateur et donnez-la dans un ticket GitHub sur la page d’Hekili Forever."
L["GitHub Issues"] = "Tickets GitHub"
L["Snapshot Data"] = "Données de l’instantané"
L["Click here and press CTRL+A, CTRL+C to copy the snapshot.\n\nPaste in a text editor to review or upload to Pastebin to support an issue ticket."] =
    "Cliquez ici et appuyez sur CTRL+A, CTRL+C pour copier l’instantané.\n\nCollez-le dans un éditeur de texte pour le consulter, ou envoyez-le sur Pastebin pour appuyer un ticket."
L["|cFF00CCFFClick the textbox above and press |cFFFFD100CTRL+A|r to select ALL text and |cFFFFD100CTRL+C|r to copy it to the clipboard.\n\nWhen pasted to a text file or Pastebin.org, the snapshot should be hundreds or thousands of lines long."] =
    "|cFF00CCFFCliquez dans la zone de texte ci-dessus et appuyez sur |cFFFFD100CTRL+A|r pour sélectionner TOUT le texte, puis |cFFFFD100CTRL+C|r pour le copier dans le presse-papiers.\n\nCollé dans un fichier texte ou sur Pastebin.org, l’instantané doit faire des centaines ou des milliers de lignes."
L["Unable to decode."] = "Impossible de décoder."
L["Unable to decompress decoded string."] = "Impossible de décompresser la chaîne décodée."
L["Unable to deserialized decompressed string: %s"] = "Impossible de désérialiser la chaîne décompressée : %s"
L["Unable to restore Priority from the provided string."] =
    "Impossible de restaurer la priorité depuis la chaîne fournie."
L["This preset is for another specialization."] = "Ce préréglage est destiné à une autre spécialisation."
L["Attempted to serialize an invalid display (%s)"] = "Tentative de sérialisation d’un affichage invalide (%s)"
L["No displays selected to export."] = "Aucun affichage choisi pour l’export."
L["Unable to restore Style from the provided string."] = "Impossible de restaurer le style depuis la chaîne fournie."
L["Line %s: Converted '%s' to '%s' (%sx)."] = "Ligne %s : '%s' converti en '%s' (%sx)."
L["Line %s: Converted '%s' to '%s'."] = "Ligne %s : '%s' converti en '%s'."
L["Line %s: Converted operations in '%s' to '%s'."] = "Ligne %s : opérations de '%s' converties en '%s'."
L["Line %s: Unclosed '(' in '%s'; split at every comma."] =
    "Ligne %s : '(' non fermée dans '%s' ; coupé à chaque virgule."
L["Line %s: Unsupported action '%s'."] = "Ligne %s : action '%s' non gérée."
L["Line %s: Unknown window '%s'; entry disabled."] = "Ligne %s : fenêtre '%s' inconnue ; entrée désactivée."
L["Line %s: focus=%s is not a tier (a whole number, 1 highest); ignored."] =
    "Ligne %s : focus=%s n’est pas un niveau (un nombre entier, 1 le plus haut) ; ignoré."
L["Line %s: Hekili cannot compare enemies, so an entry with this target_if is for your current target: %s"] =
    "Ligne %s : Hekili ne peut pas comparer les ennemis, une entrée avec ce target_if est donc pour votre cible actuelle : %s"
L["Line %s: Unsupported use_item action [ %s]; entry disabled."] =
    "Ligne %s : action use_item non gérée [ %s] ; entrée désactivée."
L["Line %s: Unable to convert wait_for_cooldown,name=X to wait,sec=cooldown.X.remains; entry disabled."] =
    "Ligne %s : impossible de convertir wait_for_cooldown,name=X en wait,sec=cooldown.X.remains ; entrée désactivée."
L["Line %s: Removed unnecessary expel_harm cooldown check from action entry for jab (%sx)."] =
    "Ligne %s : vérification inutile de la recharge de expel_harm retirée de l’entrée de jab (%sx)."
L["Line %s: Removed unnecessary energy cap check from action entry for fists_of_fury (%sx)."] =
    "Ligne %s : vérification inutile du plafond d’énergie retirée de l’entrée de fists_of_fury (%sx)."
L["Line %s: sequence member '%s' is not an ability; entry disabled."] =
    "Ligne %s : le membre de séquence '%s' n’est pas une technique ; entrée désactivée."
L["Line %s: a sequence needs at least one member; entry disabled."] =
    "Ligne %s : une séquence demande au moins un membre ; entrée désactivée."
L["The following auras were used in the action list but were not found in the addon database:"] =
    "Les auras suivantes sont utilisées dans la liste d’actions mais introuvables dans la base de données de l’addon :"
L["UNPAUSED"] = "REPRISE"
L["PAUSED"] = "EN PAUSE"
L["Fixed Dual"] = "Double fixe"
L["Reactive Dual"] = "Double réactif"
L["SetMode failed:  '%s' is not a valid mode.\nTry |cFFFFD100automatic|r, |cFFFFD100single|r, |cFFFFD100aoe|r, |cFFFFD100dual|r, or |cFFFFD100reactive|r."] =
    "Échec de SetMode :  '%s' n’est pas un mode valide.\nEssayez |cFFFFD100automatic|r, |cFFFFD100single|r, |cFFFFD100aoe|r, |cFFFFD100dual|r ou |cFFFFD100reactive|r."
L["Mode: %s"] = "Mode : %s"
L["%s mode activated."] = "Mode %s activé."
L["Invalid state specified. Use 'on' or 'off'."] = "État invalide. Utilisez 'on' ou 'off'."
L["ON"] = "ACTIVÉ"
L["OFF"] = "DÉSACTIVÉ"
L["%s |cFF00FF00ENABLED|r."] = "%s |cFF00FF00ACTIVÉ|r."
L["%s |cFFFF0000DISABLED|r."] = "%s |cFFFF0000DÉSACTIVÉ|r."

-- Hekili/Engine/Content.lua
L["could not load %s (%s)"] = "impossible de charger %s (%s)"
L["could not read your class at load; /reload"] = "impossible de lire votre classe au chargement ; /reload"
L["no Forever pack for %s; install %s"] = "pas de pack Forever pour %s ; installez %s"
L["%s is for content API %s, this Hekili Forever for %s; update the older one"] =
    "%s est prévu pour l’API de contenu %s, cet Hekili Forever pour %s ; mettez à jour le plus ancien"
L["a content load check failed, so that content may be incomplete: %s"] =
    "une vérification du chargement du contenu a échoué, ce contenu est donc peut-être incomplet : %s"
L["the condition editor's help for a name was left out: %s"] =
    "l’aide de l’éditeur de conditions pour un nom a été omise : %s"

-- Hekili/UI/UI.lua
L["Notifications"] = "Notifications"
L["Hekili: Notifications"] = "Hekili : Notifications"
L["Left-click and hold to move."] = "Clic gauche maintenu pour déplacer."
L["Right-click to open Notification panel settings."] =
    "Clic droit pour ouvrir les réglages du panneau de notifications."
L["Hekili: %s"] = "Hekili : %s"
L["Right-click to open %s display settings."] = "Clic droit pour ouvrir les réglages de l’affichage %s."
L["This display is not currently active."] = "Cet affichage n’est pas actif pour l’instant."
L["Enable"] = "Activer"
L["Auto"] = "Auto"
L["Single"] = "Mono"
L["Reactive"] = "Réactif"
L["|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t Recommend Target Swaps"] =
    "|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t Recommander les changements de cible"
L["If checked, the |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t indicator may be displayed which means you should use the ability on a different target."] =
    "Si coché, l’indicateur |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t peut s’afficher : il signifie que vous devriez utiliser la technique sur une autre cible."
L["Recommend Target Swaps: %s"] = "Recommander les changements de cible : %s"
L[" |cFF00FF00ENABLED|r."] = " |cFF00FF00ACTIVÉ|r."
L[" |cFFFF0000DISABLED|r."] = " |cFFFF0000DÉSACTIVÉ|r."
L["|T967533:0|t Preferred Potion"] = "|T967533:0|t Potion préférée"
L["Select the potion you would like to use when the |cFFFFD100Potions|r toggle is enabled."] =
    "Choisissez la potion à utiliser quand la bascule |cFFFFD100Potions|r est activée."
L["|c%s%s|r %sCD|r %sInt|r %sDef|r"] = "|c%s%s|r %sCD|r %sInt|r %sDéf|r"
L["ST"] = "Mono"
L["React"] = "Réac"
L["|c%s%s|r %sCD|r %smCD|r %sInt|r"] = "|c%s%s|r %sCD|r %smCD|r %sInt|r"
L["|cFFFFFFFFLeft-click to make quick adjustments.|r"] = "|cFFFFFFFFClic gauche pour des réglages rapides.|r"
L["|cFFFFFFFFRight-click to open the options interface.|r"] = "|cFFFFFFFFClic droit pour ouvrir les options.|r"
L["Display %s: unknown style '%s', drawn as classic."] = "Affichage %s : style '%s' inconnu, dessiné en classique."
L["Hook Criteria"] = "Critères du hook"
L["Time Script"] = "Script de temps"
L["Action Criteria"] = "Critères de l’action"

-- Hekili/UI/Styles.lua
L["Display style '%s' targets style API %s, this Hekili Forever has %d; not registered."] =
    "Le style d’affichage '%s' vise l’API de style %s, cet Hekili Forever a la %d ; non enregistré."
L["Display style '%s' not registered: the name is a core display setting."] =
    "Style d’affichage '%s' non enregistré : ce nom est un réglage d’affichage de base."

-- Hekili/Integrations/Buttons.lua
L["Button provider '%s' targets button API %s, this Hekili Forever has %d; not registered."] =
    "Le fournisseur de boutons '%s' vise l’API de boutons %s, ce Hekili Forever a la %d ; non enregistré."
L["Button provider '%s' not registered: another provider has that name."] =
    "Fournisseur de boutons '%s' non enregistré : un autre fournisseur porte ce nom."

-- Hekili/UI/Styles/Classic.lua
L["Classic"] = "Classique"
L["If your primary or queued icons are not square, checking this option will prevent the icon textures from being stretched and distorted, trimming some of the texture instead."] =
    "Si vos icônes principale ou en file ne sont pas carrées, cocher cette option évite que les textures d’icône soient étirées et déformées, en rognant une partie de la texture à la place."
L["Border Inside"] = "Bordure intérieure"
L["If enabled, when borders are enabled, the button's border will fit inside the button (instead of around it)."] =
    "Si activé, quand les bordures sont activées, la bordure du bouton tient à l’intérieur du bouton (au lieu de l’entourer)."
L["Extend Spiral"] = "Prolonger la spirale"
L["If checked, the primary icon's cooldown spiral will continue until the ability should be used."] =
    "Si coché, la spirale de recharge de l’icône principale continue jusqu’au moment où il faut utiliser la technique."
L["Indicator"] = "Indicateur"
L["Specify the type of indicator to use when you should wait before casting the ability."] =
    "Choisissez le type d’indicateur à utiliser quand vous devez attendre avant de lancer la technique."
L["No Indicator"] = "Aucun indicateur"
L["Show Icon (Color)"] = "Icône (couleur)"
L["Show Text (Countdown)"] = "Texte (compte à rebours)"
L["Icon size, shape and the queue's layout."] = "Taille et forme des icônes, et disposition de la file."
L["Apply ElvUI Cooldown Style to Queued Icons"] = "Style de recharge ElvUI sur les icônes en file"
L["Queued Icon Size"] = "Taille des icônes en file"
L["Select the width of the queued icons."] = "Choisissez la largeur des icônes en file."
L["Select the height of the queued icons."] = "Choisissez la hauteur des icônes en file."
L["Queued Icon Positioning"] = "Position des icônes en file"
L["Select the point on the primary icon to which the queued icons will attach."] =
    "Choisissez le point de l’icône principale auquel s’attachent les icônes en file."
L["Grow Direction"] = "Sens d’extension"
L["Select the direction for the icon queue.\n\nThis option generally matches Anchor To selection, but you can specify another direction to make a creative layout."] =
    "Choisissez le sens de la file d’icônes.\n\nCette option suit en général le choix « Ancrer à », mais vous pouvez choisir un autre sens pour une disposition originale."
L["Up"] = "Haut"
L["Down"] = "Bas"
L["Specify the horizontal offset (in pixels) for the queue, in relation to the anchor point on the primary icon for this display.\n\nPositive numbers move the queue to the right, negative numbers move it to the left."] =
    "Règle le décalage horizontal (en pixels) de la file, par rapport au point d’ancrage sur l’icône principale de cet affichage.\n\nUn nombre positif déplace la file vers la droite, un nombre négatif vers la gauche."
L["Specify the vertical offset (in pixels) for the queue, in relation to the anchor point on the primary icon for this display.\n\nPositive numbers move the queue up, negative numbers move it down."] =
    "Règle le décalage vertical (en pixels) de la file, par rapport au point d’ancrage sur l’icône principale de cet affichage.\n\nUn nombre positif déplace la file vers le haut, un nombre négatif vers le bas."
L["Icon Spacing"] = "Espacement des icônes"
L["Select the number of pixels between icons in the queue."] =
    "Choisissez le nombre de pixels entre les icônes de la file."

-- Hekili/UI/Styles/Timeline.lua
L["Show ETA"] = "Afficher le délai"
L["Show the seconds until the now and next picks should be used."] =
    "Affiche les secondes avant le moment d’utiliser les choix Maintenant et Suivant."
L["Format"] = "Format"
L["Tenths of a second, or whole seconds."] = "Dixièmes de seconde, ou secondes entières."
L["0.1 s"] = "0,1 s"
L["Whole seconds"] = "Secondes entières"
L["The diameter of the now circle (a focus ability coming up)."] =
    "Le diamètre du cercle Maintenant (une technique mise en avant qui arrive)."
L["Without Focus"] = "Sans mise en avant"
L["Empty: the now circle holds only focus abilities (gold once ready to press) and the next box what to press. First Recommendation: the earlier layout, what to press in the now circle unless a focus ability is coming up."] =
    "Vide : le cercle Maintenant ne contient que les techniques mises en avant (dorées quand elles sont prêtes) et la case Suivant ce qu’il faut appuyer. Première recommandation : l’ancienne disposition, ce qu’il faut appuyer dans le cercle Maintenant, sauf si une technique mise en avant arrive."
L["Empty"] = "Vide"
L["First Recommendation"] = "Première recommandation"
L["Pending Ring Color"] = "Couleur en attente"
L["The now circle's ring while a focus ability counts down (the Timeline tab's Ring Color once it is ready)."] =
    "L’anneau du cercle Maintenant pendant le compte à rebours d’une technique mise en avant (la couleur d’anneau de l’onglet Chronologie une fois prête)."
L["Ready Look"] = "Aspect prêt"
L["How the now circle shows a focus ability that is ready to press: the ring in the Timeline tab's Ring Color, or a glow in it, or the Gold Ring art (full colour when ready, grey and half faded while pending; fixed-colour art, so the ring colours do not apply to it)."] =
    "Comment le cercle Maintenant montre une technique mise en avant prête : l’anneau dans la couleur d’anneau de l’onglet Chronologie, une lueur de cette couleur, ou l’anneau doré (en couleur quand elle est prête, gris et à moitié estompé en attente ; visuel à couleur fixe, les couleurs d’anneau ne s’y appliquent pas)."
L["Ring"] = "Anneau"
L["Glow"] = "Lueur"
L["Gold Ring"] = "Anneau doré"
L["ETA"] = "Délai"
L["Sweep"] = "Balayage"
L["Cooldown Sweep"] = "Balayage de recharge"
L["Extend: the sweep runs until the pick should be used. Cooldown: the ability's own cooldown. Off: none."] =
    "Prolonger : le balayage dure jusqu’au moment d’utiliser le choix. Recharge : la recharge propre à la technique. Désactivé : aucun."
L["Extend"] = "Prolonger"
L["Off"] = "Désactivé"
L["The size of the next box (what to press now)."] =
    "La taille de la case Suivant (ce qu’il faut appuyer maintenant)."
L["Frame"] = "Cadre"
L["None: the colour border (the Border options). Gold Frame: the gold frame art over the icon, in place of the border."] =
    "Aucun : la bordure de couleur (les options de bordure). Cadre doré : le visuel du cadre doré sur l’icône, à la place de la bordure."
L["Gold Frame"] = "Cadre doré"
L["Gap"] = "Écart"
L["The space between the now circle and the next box, and between the next box and the lane."] =
    "L’espace entre le cercle Maintenant et la case Suivant, et entre la case Suivant et la piste."
L["Alternatives"] = "Alternatives"
L["Show Alternatives"] = "Afficher les alternatives"
L["Show what the rotation would pick instead if the gating resource came in lower or higher than expected."] =
    "Montre ce que la rotation choisirait à la place si la ressource limitante arrivait plus bas ou plus haut que prévu."
L["Show On"] = "Afficher sur"
L["Which cells show their alternatives: the now circle (a focus ability, or the first recommendation when Without Focus is that), the next box, or both."] =
    "Quelles cases montrent leurs alternatives : le cercle Maintenant (une technique mise en avant, ou la première recommandation quand « Sans mise en avant » vaut cela), la case Suivant, ou les deux."
L["Both"] = "Les deux"
L["Count"] = "Nombre"
L["How many alternatives each cell shows."] = "Combien d’alternatives chaque case montre."
L["The alternatives' icon size."] = "La taille d’icône des alternatives."
L["Spacing"] = "Espacement"
L["The gap between the cell and its alternatives, and between them."] =
    "L’écart entre la case et ses alternatives, et entre elles."
L["Icon Size"] = "Taille d’icône"
L["The size of the picks on the lane."] = "La taille des choix sur la piste."
L["Show the seconds under each pick on the lane."] = "Affiche les secondes sous chaque choix de la piste."
L["The lane ETA's font size."] = "La taille de police du délai de la piste."
L["Resource Gate"] = "Limite de ressource"
L["Mark"] = "Marque"
L["How a pick short of its resource is marked."] = "Comment est marqué un choix à court de sa ressource."
L["Veil"] = "Voile"
L["Fade"] = "Fondu"
L["Corner Mark"] = "Marque de coin"
L["Horizon"] = "Horizon"
L["Seconds the lane shows; later picks are hidden."] =
    "Les secondes que montre la piste ; les choix plus lointains sont cachés."
L["Pixels per Second"] = "Pixels par seconde"
L["How far apart picks one second apart sit."] = "L’écart entre deux choix à une seconde l’un de l’autre."
L["Direction"] = "Sens"
L["Which way time runs."] = "Dans quel sens le temps s’écoule."
L["Left to Right"] = "De gauche à droite"
L["Right to Left"] = "De droite à gauche"
L["Rows"] = "Rangées"
L["With two rows, a pick close to the one before it hangs on the second row."] =
    "Avec deux rangées, un choix proche du précédent se place sur la deuxième rangée."
L["Row Gap"] = "Écart de rangée"
L["Picks closer than this many pixels to the one before them take the second row."] =
    "Les choix à moins de ce nombre de pixels du précédent passent sur la deuxième rangée."
L["The lane's height."] = "La hauteur de la piste."
L["Opacity"] = "Opacité"
L["The opacity of the picks on the lane."] = "L’opacité des choix sur la piste."
L["Dimmed Opacity"] = "Opacité atténuée"
L["The opacity of the picks after one short of its resource (they may slip)."] =
    "L’opacité des choix qui suivent un choix à court de sa ressource (ils peuvent glisser)."
L["Glide"] = "Glissement"
L["Seconds a lane pick takes to settle on a new predicted time (0: jump)."] =
    "Les secondes que met un choix de la piste à se caler sur un nouveau moment prévu (0 : saut direct)."
L["Pin out of Combat"] = "Figer hors de combat"
L["Out of combat the lane and the countdowns hold still between updates, timed from the first recommendation; in combat they follow the clock."] =
    "Hors de combat, la piste et les comptes à rebours restent immobiles entre deux mises à jour, calés sur la première recommandation ; en combat, ils suivent l’horloge."
L["Timers Out of Combat"] = "Minuteurs hors de combat"
L["Show the cooldown sweeps and the countdown numbers out of combat. Off: the now circle, the next box and the lane show no sweep and no numbers until combat starts."] =
    "Affiche les balayages de recharge et les comptes à rebours hors de combat. Désactivé : le cercle Maintenant, la case Suivant et la piste n’affichent ni balayage ni chiffres avant le début du combat."
L["Ruler"] = "Règle"
L["Ruler: a baseline and a tick each second. Dots or Lines: a dot or a short line each second. Center: one line through the lane."] =
    "Règle : une ligne de base et un trait par seconde. Points ou Lignes : un point ou une petite ligne par seconde. Centre : une ligne qui traverse la piste."
L["Dots"] = "Points"
L["Lines"] = "Lignes"
L["The ruler's color."] = "La couleur de la règle."
L["Opacity in Combat"] = "Opacité en combat"
L["The ruler's opacity in combat."] = "L’opacité de la règle en combat."
L["Opacity out of Combat"] = "Opacité hors de combat"
L["The ruler's opacity out of combat."] = "L’opacité de la règle hors de combat."
L["Ticks"] = "Graduations"
L["A mark each second along the lane (not with the Center style)."] =
    "Une marque par seconde le long de la piste (pas avec le style Centre)."
L["Major Tick Every"] = "Grande graduation (s)"
L["Seconds between the taller ticks (the Ruler style)."] = "Secondes entre les graduations plus hautes (style Règle)."
L["Focus"] = "Mise en avant"
L["Focus Abilities"] = "Techniques mises en avant"
L["An ability marked focus=N in the priority (a tier, 1 highest) takes the now circle with a countdown when it comes up within the focus horizon; the lowest tier wins, then the soonest."] =
    "Une technique marquée focus=N dans la priorité (un niveau, 1 le plus haut) prend le cercle Maintenant avec un compte à rebours quand elle arrive dans l’horizon de mise en avant ; le niveau le plus bas l’emporte, puis la plus proche."
L["Focus Horizon"] = "Horizon de mise en avant"
L["Seconds ahead a focus ability takes the now circle (never past the lane's horizon)."] =
    "Les secondes d’avance avec lesquelles une technique mise en avant prend le cercle Maintenant (jamais au-delà de l’horizon de la piste)."
L["Ring Color"] = "Couleur de l’anneau"
L["The now circle's ring when the focus ability is ready to press."] =
    "L’anneau du cercle Maintenant quand la technique mise en avant est prête."
L["The now circle: a focus ability coming up."] = "Le cercle Maintenant : une technique mise en avant qui arrive."
L["The next box and the alternatives."] = "La case Suivant et les alternatives."
L["The picks on the lane."] = "Les choix sur la piste."
L["The lane's time axis, the ruler and the focus zone."] =
    "L’axe du temps de la piste, la règle et la zone de mise en avant."

-- Hekili/Options/SettingsPage.lua
L["Entered in seconds."] = "Saisie en secondes."
L["%s |4second:seconds;"] = "%s |4seconde:secondes;"
L["Entered in percent."] = "Saisie en pourcentage."
L["%s%%"] = "%s %%"
L["Entered in combo points."] = "Saisie en points de combo."
L["%s |4combo point:combo points;"] = "%s |4point:points; de combo"
L["Entered in %s."] = "Saisie en %s."
L["%s %s"] = "%s %s"
L["Hekili uses this priority now."] = "Hekili utilise cette priorité en ce moment."
L["Show and change this priority's settings. The Priority drop-down above picks the one Hekili uses."] =
    "Affiche et modifie les réglages de cette priorité. Le menu Priorité ci-dessus choisit celle qu’Hekili utilise."
L["Consumables"] = "Consommables"
L["on"] = "activé"
L["off"] = "désactivé"
L["In APL: %s"] = "Dans l’APL : %s"
L["|cffffd100Default:|r %s"] = "|cffffd100Par défaut :|r %s"
L["Select a priority to change this setting."] = "Sélectionnez une priorité pour modifier ce réglage."
L["%s (changed)"] = "%s (modifié)"
L["Preset"] = "Préréglage"
L["A saved set of this specialization's settings. Pick one to use its values; Save keeps your changes in it."] =
    "Un ensemble enregistré des réglages de cette spécialisation. Choisissez-en un pour utiliser ses valeurs ; Enregistrer y conserve vos modifications."
L["Save"] = "Enregistrer"
L["Save your changes as a new preset."] = "Enregistrer vos modifications comme nouveau préréglage."
L["Save your changes in this preset."] = "Enregistrer vos modifications dans ce préréglage."
L["Revert"] = "Rétablir"
L["Undo your changes: back to this preset's values."] =
    "Annuler vos modifications : retour aux valeurs de ce préréglage."
L["More preset actions"] = "Autres actions de préréglage"
L["Save as New Preset..."] = "Enregistrer comme nouveau préréglage..."
L["Rename..."] = "Renommer..."
L["Delete"] = "Supprimer"
L["Import..."] = "Importer..."
L["The priority Hekili uses for this specialization's recommendations."] =
    "La priorité qu’Hekili utilise pour les recommandations de cette spécialisation."
L["Show advanced settings"] = "Afficher les réglages avancés"
L["Show each card's advanced settings in orange, below its other settings."] =
    "Affiche les réglages avancés de chaque carte en orange, sous ses autres réglages."
L["This specialization has no advanced settings yet."] = "Cette spécialisation n'a pas encore de réglages avancés."
L["To switch, tick Active on another specialization's page."] =
    "Pour changer, cochez Active sur la page d'une autre spécialisation."
L["Disable"] = "Désactiver"
L["Open this priority and its action lists."] = "Ouvre cette priorité et ses listes d’actions."
L["Settings"] = "Réglages"
L["Reset %s to defaults"] = "Réinitialiser %s aux valeurs par défaut"
L["This priority has no settings of its own."] = "Cette priorité n’a aucun réglage propre."
L["Priority Preferences"] = "Préférences de la priorité"

-- Hekili/Options/SettingsPageView.lua
L["Discard your unsaved changes and use %s?"] = "Abandonner vos modifications non enregistrées et utiliser %s ?"
L["Name the new preset:"] = "Nom du nouveau préréglage :"
L["Rename %s to:"] = "Renommer %s en :"
L["Delete the preset %s? Your current settings stay."] =
    "Supprimer le préréglage %s ? Vos réglages actuels sont conservés."
L["Copy this text to share the preset (Ctrl+C):"] = "Copiez ce texte pour partager le préréglage (Ctrl+C) :"
L["Paste a preset's text (Ctrl+V):"] = "Collez le texte d’un préréglage (Ctrl+V) :"
L["Imported the preset %s; dropped values of unknown settings or of the wrong type: %d."] =
    "Préréglage %s importé ; valeurs ignorées (réglages inconnus ou type incorrect) : %d."
L["Imported the preset %s."] = "Préréglage %s importé."

-- Hekili/Options/AplInput.lua
L["Use Defensive Items"] = "Utiliser les objets défensifs"
L["Items"] = "Objets"
L["Auras"] = "Auras"
L["Set in the action list %s, entry %d."] = "Définie dans la liste d’actions %s, entrée %d."
L["Racial"] = "Race"
L["Edit Priority"] = "Modifier la priorité"
L["Edit Entry"] = "Modifier l’entrée"
L["Edit Conditions"] = "Modifier les conditions"
L["Edit Conditions…"] = "Modifier les conditions…"
L["Accept"] = "Accepter"
L["Read-only in combat."] = "Lecture seule en combat."
L["Fix %d |4error:errors; to accept."] = "Corrigez %d |4erreur:erreurs; pour accepter."
L["%d |4Error:Errors;"] = "%d |4erreur:erreurs;"
L["%d |4Warning:Warnings;"] = "%d |4avertissement:avertissements;"
L["Valid"] = "Valide"
L["Changed"] = "Modifié"
L["Checks"] = "Vérifications"
L["Issues"] = "Problèmes"
L["No issues"] = "Aucun problème"
L["Modifiers"] = "Modificateurs"
L["Name"] = "Nom"
L["Add Check"] = "Ajouter une vérification"
L["Add Group"] = "Ajouter un groupe"
L["Move Up"] = "Monter"
L["Move Down"] = "Descendre"
L["Move out of Group"] = "Sortir du groupe"
L["Move into Group"] = "Déplacer dans un groupe"
L["Reverse This Group"] = "Inverser ce groupe"
L["automatic group"] = "groupe automatique"
L["Duplicate"] = "Dupliquer"
L["Fix"] = "Corriger"
L["Value Only"] = "Valeur seule"
L["Result"] = "Résultat"
L["Resource"] = "Ressource"
L["The whole condition"] = "La condition entière"
L["This check is true."] = "Cette vérification est vraie."
L["This check is false."] = "Cette vérification est fausse."
L["This group is true."] = "Ce groupe est vrai."
L["This group is false."] = "Ce groupe est faux."
L["The whole condition is true."] = "La condition entière est vraie."
L["The whole condition is false."] = "La condition entière est fausse."
L["%s: %s."] = "Valeur actuelle de « %s » : %s."
L["Your %s: %s."] = "Votre valeur de %s : %s."
L["It must be more than %s."] = "Il faut plus de %s."
L["It must be at least %s."] = "Il faut au moins %s."
L["It must be less than %s."] = "Il faut moins de %s."
L["It must be at most %s."] = "Il faut au plus %s."
L["It must be %s."] = "Il faut %s."
L["It must not be %s."] = "Il faut une autre valeur que %s."
L["Not is on: it turns the answer around."] = "« Non » est actif : il inverse le résultat."
L["All of its checks are true."] = "Toutes ses vérifications sont vraies."
L["None of its checks is true."] = "Aucune de ses vérifications n’est vraie."
L["These are true:"] = "Sont vraies :"
L["These are false:"] = "Sont fausses :"
L["These are not known:"] = "Ne sont pas connues :"
L["Group %d"] = "Groupe %d"
L["Unknown: %s"] = "Inconnu : %s"
L["the text has an error"] = "le texte contient une erreur"
L["a check has an error"] = "une vérification contient une erreur"
L["no value right now"] = "aucune valeur pour le moment"
L["sec"] = "s"
L["It is the first in its group."] = "C’est le premier de son groupe."
L["It is the last in its group."] = "C’est le dernier de son groupe."
L["It is in the outermost group."] = "Il est dans le groupe extérieur."
L["There is no other group."] = "Il n’y a pas d’autre groupe."
L["There is no check yet."] = "Il n’y a pas encore de vérification."
L["Yes"] = "Oui"
L["No"] = "Non"
L["Search"] = "Recherche"
L["No matches"] = "Aucun résultat"
L["Nothing to search."] = "Rien à rechercher."
L["Not in the list: %s. Kept as written."] = "Absent de la liste : %s. Laissé tel quel."
L["Pick one first."] = "Choisissez d’abord un élément."
L["Back"] = "Retour"
L["See also"] = "Voir aussi"
L["Select"] = "Sélectionner"
L["Click to select. Drag to move."] = "Cliquez pour sélectionner. Faites glisser pour déplacer."
L["Not kept: %s"] = "Non conservé : %s"
L["Move to Action List"] = "Déplacer vers une liste d’actions"
L["New Action List…"] = "Nouvelle liste d’actions…"
L["never runs"] = "n’est jamais exécutée"
L["The entry may still be shown for another enemy, as a target swap."] =
    "L’entrée peut quand même être affichée pour un autre ennemi, comme changement de cible."
L["Action Result"] = "Résultat de l’action"
L["Label Result"] = "Résultat de l’étiquette"
L["Icon Result"] = "Résultat de l’icône"
L["Add Modifier"] = "Ajouter un modificateur"
L["All"] = "Tous"
L["Remove"] = "Retirer"
L["Not set"] = "Non défini"
L["Click for more."] = "Cliquez pour en savoir plus."
L["Remove. Also clears %s."] = "Retirer. Efface aussi : %s."
L["Entries"] = "Entrées"
L["Entry Summary"] = "Résumé de l’entrée"
L["Add Entry Below"] = "Ajouter une entrée en dessous"
L["Duplicate Entry"] = "Dupliquer l’entrée"
L["Delete Entry"] = "Supprimer l’entrée"
L["Enable or Disable"] = "Activer ou désactiver"
L["(empty list)"] = "(liste vide)"
L["New Action List"] = "Nouvelle liste d’actions"
L["Line %d"] = "Ligne %d"
L["Create and Move"] = "Créer et déplacer"
L["Restart Sequence"] = "Relancer la séquence"
L["Sequence"] = "Séquence"
L["Add Call in %s"] = "Ajouter un appel dans %s"
L["Remove Action List %s?"] = "Retirer la liste d’actions %s ?"
L["Remove Action List"] = "Retirer la liste d’actions"
L["The action lists default and precombat cannot be removed."] =
    "Les listes d’actions default et precombat ne peuvent pas être retirées."
L["Removing this action list deletes its entries (%d)."] = "Retirer cette liste d’actions supprime ses entrées (%d)."
L["Called from %s."] = "Appelée depuis : %s."
L["Deleting its last entry removes this action list. Called from %s."] =
    "Supprimer sa dernière entrée retire cette liste d’actions. Appelée depuis : %s."
L["Moving its last entry removes this action list. Called from %s."] =
    "Déplacer sa dernière entrée retire cette liste d’actions. Appelée depuis : %s."
L["Call Instead"] = "Appeler à la place"
L["Change Calls"] = "Modifier les appels"
L["Delete Calls"] = "Supprimer les appels"
L["Delete Calls also removes: %s."] = "« Supprimer les appels » retire aussi : %s."
L["Accept removes the comment in %s."] = "Accepter retire le commentaire dans : %s."
L["The comment in %s is gone."] = "Le commentaire dans %s a disparu."
L["The comment in line %d is gone."] = "Le commentaire à la ligne %d a disparu."
L["No ability"] = "Aucune technique"
L["and %d more"] = "et %d de plus"
L["The action list %s has no entries, so the text leaves it out."] =
    "La liste d’actions %s n’a aucune entrée : le texte ne la contient pas."
L["Built-in priority. Updates replace your changes; copy it to keep them."] =
    "Priorité intégrée. Les mises à jour remplacent vos modifications ; copiez-la pour les conserver."
L["No description for this name yet."] = "Ce nom n’a pas encore de description."
L["For %s, write target.health.pct<=%d, not <%d: when it becomes usable, Hekili can read exactly %d."] =
    "Pour %s, écrivez target.health.pct<=%d, pas <%d : quand la technique devient utilisable, Hekili peut lire exactement %d."
L["Used in %d |4entry:entries;."] = "Utilisé dans %d |4entrée:entrées;."
L["Not used yet."] = "Pas encore utilisé."

-- Hekili/Options/EntryTab.lua
L["This entry gave an error in play: %s"] = "Cette entrée a provoqué une erreur en jeu : %s"
L["This entry is no longer in the priority. Nothing was changed."] =
    "Cette entrée n’est plus dans la priorité. Rien n’a été modifié."

-- Hekili/Options/PriorityTab.lua
L["Changes not imported yet. Press Import to use them."] =
    "Modifications pas encore importées. Cliquez sur Importer pour les appliquer."
L["This text differs from your action lists. Import replaces them."] =
    "Ce texte diffère de vos listes d’actions. Importer les remplace."
L["Editing your action lists, not the Source text."] = "Vous modifiez vos listes d’actions, pas le texte source."
L["Edit Source Text Instead"] = "Modifier plutôt le texte source"
L["Your changes in this window will be lost."] = "Vos modifications dans cette fenêtre seront perdues."
L["Discard Changes"] = "Abandonner les modifications"
L["Replace the Source text?"] = "Remplacer le texte source ?"
L["The Source text has changes that are not in your action lists. They will be lost."] =
    "Le texte source contient des modifications absentes de vos listes d’actions. Elles seront perdues."
L["Replace"] = "Remplacer"
L["This priority is not the one you opened any more. Nothing was changed."] =
    "Cette priorité n’est plus celle que vous avez ouverte. Rien n’a été modifié."
L["Edit this priority's action lists. Accept puts them into the Source text; Import puts that to use."] =
    "Modifiez les listes d’actions de cette priorité. Accepter les met dans le texte source ; Importer l’applique."

-- Hekili/Options/CdmPanelView.lua
L["In combat"] = "En combat"
L["Checking layout"] = "Vérification de la disposition"
L["Reload pending"] = "Rechargement en attente"
L["Managed by Hekili"] = "Géré par Hekili"
L["Your layout"] = "Votre disposition"
L["On a bar"] = "Sur une barre"
L["Not on a bar"] = "Hors barre"
L["Layout"] = "Disposition"
L["Auras Hekili reads"] = "Auras lues par Hekili"
L["Turn one off and Hekili ignores it."] = "Désactivez-en une et Hekili l’ignore."
L["Search auras"] = "Chercher des auras"
L["%d of %d read by Hekili"] = "%d sur %d lues par Hekili"
L["|cffffd100Gold|r: on a bar   |cffa19d92Grey|r: not on a bar"] =
    "|cffffd100Or|r : sur une barre   |cffa19d92Gris|r : hors barre"
L["No aura matches."] = "Aucune aura ne correspond."

-- Hekili/Integrations/Recommendations.lua
L["A recommendation listener for the %s display was not registered: %d listeners with a display are registered already."] =
    "Un écouteur de recommandations pour l’affichage %s n’a pas été enregistré : %d écouteurs avec un affichage sont déjà enregistrés."

-- Hekili/Engine/Sim/Scripts.lua
L["an entry in the priority %s (%s, entry %d) has a condition that gives an error. It is skipped while it does. Open the entry to see the error."] =
    "une entrée de la priorité %s (%s, entrée %d) a une condition qui donne une erreur. Tant que c’est le cas, elle est ignorée. Ouvrez l’entrée pour voir l’erreur."
L["This priority compares %s with %d exact values; Hekili can watch %d. Those conditions use the nearest 1%% instead."] =
    "Cette priorité compare %s à %d valeurs exactes ; Hekili peut en surveiller %d. Ces conditions utilisent plutôt le palier de 1 %% le plus proche."
L["Priority '%s' list '%s' line %d reads the window '%s', which this priority does not declare, so that window reads as closed and the line may never fire, or fire differently. If this is a copy of a built-in priority, copy it again."] =
    "La priorité '%s', liste '%s', ligne %d lit la fenêtre '%s', que cette priorité ne déclare pas : cette fenêtre compte donc comme fermée, et la ligne peut ne jamais se déclencher, ou se déclencher autrement. S’il s’agit d’une copie d’une priorité intégrée, copiez-la à nouveau."
L["Priority %s, list %s, line %d reads your health without health.known first. While Hekili cannot read your health it counts as full, so this line can show when it should not: start its condition with health.known&."] =
    "La priorité %s, liste %s, ligne %d lit votre vie sans health.known en tête. Tant que Hekili ne peut pas lire votre vie, elle compte comme pleine, donc cette ligne peut s’afficher à tort : commencez sa condition par health.known&."

-- Hekili/Engine/Sim/Core.lua
L["|cFFFF0000WARNING|r: This version of Hekili Forever is for a newer WoW Forever client; you should reinstall for %s."] =
    "|cFFFF0000ATTENTION|r : cette version d’Hekili Forever est prévue pour un client WoW Forever plus récent ; réinstallez-la pour %s."

-- No longer used (the English changed or went away): reuse or delete
L["Now: %s"] = "Maintenant : %s"
L["%s: once health is under (%%)"] = "%s : dès que la vie passe sous (%%)"
L["The priority shows %s in the Defensives display once your health is under this percentage (Hekili reads it in 1%% steps), and only while Hekili can read your health in combat."] =
    "La priorité affiche %s dans l’affichage Défensifs dès que votre vie passe sous ce pourcentage (Hekili la lit par paliers de 1 %%), et seulement tant que Hekili peut lire votre vie en combat."
L["Specify the time, in seconds, as a number or as an expression that evaluates to a number.\nDefault is |cFFFFD1000.5|r.  An example expression would be |cFFFFD100energy.time_to_max|r."] =
    "Indiquez la durée, en secondes, sous forme de nombre ou d’expression qui donne un nombre.\nPar défaut : |cFFFFD1000.5|r.  Exemple d’expression : |cFFFFD100energy.time_to_max|r."
