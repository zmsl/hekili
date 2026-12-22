-- Locales/frFR.lua
-- French (frFR) translation of Hekili Forever (Hekili_Shaman). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Shaman", "frFR")
if not L then
    return
end

-- Hekili_Shaman/Shaman.lua
L["Elemental"] = "Élémentaire"
L["Enhancement"] = "Amélioration"
L["Restoration"] = "Restauration"
L["Rank Being Cast"] = "Rang lancé"
L["The spell ID of the cast whose cost is being worked out; 0 in the forecast. Class modules use it, not priorities."] = "L’ID du sort dont le coût est calculé ; 0 dans la prévision. Pour les modules de classe, pas pour les priorités."
L["Casting"] = "Incante"
L["Time to Main Hand Swing"] = "Temps avant le coup de main droite"
L["The time until your main hand swings again."] = "Le temps avant le prochain coup de votre main droite."
L["Weapon Swings"] = "Coups d’arme"
L["Time to Off Hand Swing"] = "Temps avant le coup de main gauche"
L["The time until your off hand swings again; 3600 with no weapon there."] = "Le temps avant le prochain coup de votre main gauche ; 3600 si elle ne tient pas d’arme."
L["Rotation"] = "Rotation"
L["Which abilities the priority recommends."] = "Les techniques que la priorité recommande."
L["Shield"] = "Bouclier"
L["The shield you put up before the pull. {spell:324} is also kept up in combat; {spell:408510} only with {spell:408510} Refresh. {spell:408510} falls back to {spell:324} while it is not known. None: the priority never recommends a shield."] = "Le bouclier que vous posez avant le pull. {spell:324} est aussi maintenu en combat ; {spell:408510} seulement avec Relancer {spell:408510}. Tant que vous ne connaissez pas {spell:408510}, la priorité recommande {spell:324} à la place. Aucun : la priorité ne recommande jamais de bouclier."
L["None"] = "Aucun"
L["{spell:408510} Refresh"] = "Relancer {spell:408510}"
L["Recasts {spell:408510} in combat once it is gone, while your mana is under {spell:408510} Refresh Threshold. Off: only before the pull."] = "Relance {spell:408510} en combat dès qu'il a disparu, tant que votre mana est sous le Seuil de relance de {spell:408510}. Désactivé : seulement avant le pull."
L["{spell:408510} Refresh Threshold"] = "Seuil de relance de {spell:408510}"
L["With {spell:408510} Refresh on, {spell:408510} is recast in combat while your mana is under this share of your maximum."] = "Avec Relancer {spell:408510} activé, {spell:408510} est relancé en combat tant que votre mana est sous cette part de votre maximum."
L["Elemental (wowsims.com)"] = "Élémentaire (wowsims.com)"
L["Enhancement (wowsims.com)"] = "Amélioration (wowsims.com)"
