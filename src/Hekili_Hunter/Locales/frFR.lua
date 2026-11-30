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
L["Opener"] = "Ouverture"
L["How the priority starts the fight."] = "Comment la priorité commence le combat."
L["Rotation"] = "Rotation"
L["Which shots the priority recommends."] = "Les tirs que la priorité recommande."
L["Use Multi-Shot"] = "Utiliser Flèches multiples"
L["Recommends Multi-Shot in the rotation."] = "Recommande Flèches multiples dans la rotation."
L["Use Aimed Shot"] = "Utiliser Visée"
L["Recommends Aimed Shot in the rotation."] = "Recommande Visée dans la rotation."
L["Use Sniper Shot"] = "Utiliser Tir de précision"
L["Recommends Sniper Shot before the pull and in the rotation."] = "Recommande Tir de précision avant le pull et dans la rotation."
L["Use Summon Hawk"] = "Utiliser Invocation de faucon"
L["Recommends Summon Hawk in the rotation."] = "Recommande Invocation de faucon dans la rotation."
L["Use Arcane Shot"] = "Utiliser Tir des arcanes"
L["Recommends Arcane Shot in the rotation."] = "Recommande Tir des arcanes dans la rotation."
L["Rapid Fire at the Pull"] = "Tir rapide au pull"
L["Opens the fight with Rapid Fire; off, Rapid Fire waits 5 seconds into the fight."] = "Ouvre le combat avec Tir rapide ; désactivé, Tir rapide attend 5 secondes de combat."
L["Survival (wowsims.com)"] = "Survie (wowsims.com)"
L["Beast Mastery Turret (wowsims.com)"] = "Maîtrise des bêtes en tourelle (wowsims.com)"
L["Marksmanship Turret (wowsims.com)"] = "Précision en tourelle (wowsims.com)"
L["Survival Turret (wowsims.com)"] = "Survie en tourelle (wowsims.com)"
L["Survival Melee (wowsims.com)"] = "Survie en mêlée (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Rapid Fire at the pull"] = "Tir rapide au pull"
