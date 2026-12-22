-- Locales/frFR.lua
-- French (frFR) translation of Hekili Forever (Hekili_Paladin). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Paladin", "frFR")
if not L then
    return
end

-- Hekili_Paladin/Paladin.lua
L["Holy"] = "Sacré"
L["Protection"] = "Protection"
L["Retribution"] = "Vindicte"
L["Any Seal Is Up"] = "Un sceau est actif"
L["Yes while one of your seals is up."] = "Oui tant qu’un de vos sceaux est actif."
L["Seals"] = "Sceaux"
L["One of your seals is up"] = "Un de vos sceaux est actif"
L["None of your seals is up"] = "Aucun de vos sceaux n’est actif"
L["Time to Main Hand Swing"] = "Temps avant le coup de main droite"
L["The time until your main hand swings again."] = "Le temps avant le prochain coup de votre main droite."
L["Weapon Swings"] = "Coups d’arme"
L["Before the pull"] = "Avant le pull"
L["What the priority casts before the fight starts."] = "Ce que la priorité lance avant le début du combat."
L["Rotation"] = "Rotation"
L["When the priority recommends its cooldowns."] = "Quand la priorité recommande ses temps de recharge."
L["Which seals the priority keeps up."] = "Les sceaux que la priorité maintient."
L["Delay Major Cooldowns"] = "Retarder les gros temps de recharge"
L["Holds your major cooldowns until this many seconds into the fight."] = "Retient vos gros temps de recharge jusqu'à ce nombre de secondes de combat."
L["Assigned {spell:20271}"] = "{spell:20271} assigné"
L["The {spell:20271} your raid assigned you: its seal is cast before the pull and judged on your way in, then you switch to your own seals. None: you open with your own seal."] = "Le {spell:20271} que votre raid vous a assigné : son sceau est lancé avant le pull et jugé en approchant, puis vous passez à vos propres sceaux. Aucun : vous ouvrez avec votre propre sceau."
L["None"] = "Aucun"
L["Assigned Aura"] = "Aura assignée"
L["The aura you turn on before the pull."] = "L'aura que vous activez avant le pull."
L["Seal"] = "Sceau"
L["Which seal you keep up. Both: as your talents favour, twisted with {spell:1310735}, otherwise {spell:20375} ({spell:1311606} keeps {spell:20154}). With {spell:1310735}, Retribution twists both whichever you pick."] = "Le sceau que vous maintenez. Les deux : selon vos talents, alternés avec {spell:1310735}, sinon {spell:20375} ({spell:1311606} garde {spell:20154}). Avec {spell:1310735}, Vindicte alterne les deux quel que soit votre choix."
L["Both"] = "Les deux"
L["Retribution (wowsims.com)"] = "Vindicte (wowsims.com)"
L["Protection (wowsims.com)"] = "Protection (wowsims.com)"
L["Holy Shock (wowsims.com)"] = "{spell:1311606} (wowsims.com)"
L["Retribution Seal of Fury (wowsims.com)"] = "Vindicte {spell:1311649} (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Delay major cooldowns"] = "Retarder les gros temps de recharge"
L["Assigned judgement"] = "Jugement assigné"
L["Aura"] = "Aura"
