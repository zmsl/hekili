-- Locales/frFR.lua
-- French (frFR) translation of Hekili Forever (Hekili_Hunter). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Hunter", "frFR")
if not L then
    return
end

-- Hekili_Hunter/Hunter.lua
L["Beast Mastery"] = "Maîtrise des bêtes"
L["Marksmanship"] = "Précision"
L["Survival"] = "Survie"
L["Your Pet Is Out"] = "Votre familier est là"
L["Yes while your pet is out and alive."] = "Oui tant que votre familier est là et en vie."
L["Pets"] = "Familiers"
L["Your pet is out"] = "Votre familier est là"
L["Your pet is not out"] = "Votre familier n’est pas là"
L["Rank Being Cast"] = "Rang lancé"
L["The spell ID of the cast whose cost is being worked out; 0 in the forecast. Class modules use it, not priorities."] = "L’ID du sort dont le coût est calculé ; 0 dans la prévision. Pour les modules de classe, pas pour les priorités."
L["Casting"] = "Incante"
L["Time to Main Hand Swing"] = "Temps avant le coup de main droite"
L["The time until your main hand swings again."] = "Le temps avant le prochain coup de votre main droite."
L["Weapon Swings"] = "Coups d’arme"
L["Ranged Weapon Speed"] = "Vitesse de l’arme à distance"
L["The time between two automatic shots."] = "Le temps entre deux tirs automatiques."
L["Time to Next Shot"] = "Temps avant le prochain tir"
L["The time until your next automatic shot; 0 while none has been seen."] = "Le temps avant votre prochain tir automatique ; 0 tant qu’aucun n’a été vu."
L["Opener"] = "Ouverture"
L["How the priority starts the fight."] = "Comment la priorité commence le combat."
L["Rotation"] = "Rotation"
L["Which shots the priority recommends."] = "Les tirs que la priorité recommande."
L["Use {spell:2643}"] = "Utiliser {spell:2643}"
L["Recommends {spell:2643} in the rotation."] = "Recommande {spell:2643} dans la rotation."
L["Use {spell:19434}"] = "Utiliser {spell:19434}"
L["Recommends {spell:19434} in the rotation."] = "Recommande {spell:19434} dans la rotation."
L["Use {spell:1310687}"] = "Utiliser {spell:1310687}"
L["Recommends {spell:1310687} before the pull and in the rotation."] = "Recommande {spell:1310687} avant le pull et dans la rotation."
L["Use {spell:1293241}"] = "Utiliser {spell:1293241}"
L["Recommends {spell:1293241} in the rotation."] = "Recommande {spell:1293241} dans la rotation."
L["Use {spell:3044}"] = "Utiliser {spell:3044}"
L["Recommends {spell:3044} in the rotation."] = "Recommande {spell:3044} dans la rotation."
L["{spell:3045} at the Pull"] = "{spell:3045} au pull"
L["Opens the fight with {spell:3045}; off, {spell:3045} waits 5 seconds into the fight."] = "Ouvre le combat avec {spell:3045} ; désactivé, {spell:3045} attend 5 secondes de combat."
L["Survival (wowsims.com)"] = "Survie (wowsims.com)"
L["Beast Mastery Turret (wowsims.com)"] = "Maîtrise des bêtes en tourelle (wowsims.com)"
L["Marksmanship Turret (wowsims.com)"] = "Précision en tourelle (wowsims.com)"
L["Survival Turret (wowsims.com)"] = "Survie en tourelle (wowsims.com)"
L["Survival Melee (wowsims.com)"] = "Survie en mêlée (wowsims.com)"
