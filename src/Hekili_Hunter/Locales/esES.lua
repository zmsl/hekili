-- Locales/esES.lua
-- Spanish (esES, esMX) translation of Hekili Forever (Hekili_Hunter). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local Locale = LibStub("AceLocale-3.0")
local L = Locale:NewLocale("Hekili_Hunter", "esES") or Locale:NewLocale("Hekili_Hunter", "esMX")
if not L then
    return
end

-- Hekili_Hunter/Hunter.lua
L["Beast Mastery"] = "Dominio de bestias"
L["Marksmanship"] = "Puntería"
L["Survival"] = "Supervivencia"
L["Opener"] = "Apertura"
L["How the priority starts the fight."] = "Cómo empieza el combate la prioridad."
L["Rotation"] = "Rotación"
L["Which shots the priority recommends."] = "Qué disparos recomienda la prioridad."
L["Use Multi-Shot"] = "Usar Multidisparo"
L["Recommends Multi-Shot in the rotation."] = "Recomienda Multidisparo en la rotación."
L["Use Aimed Shot"] = "Usar Tiro de puntería"
L["Recommends Aimed Shot in the rotation."] = "Recomienda Tiro de puntería en la rotación."
L["Use Sniper Shot"] = "Usar Disparo de francotirador"
L["Recommends Sniper Shot before the pull and in the rotation."] = "Recomienda Disparo de francotirador antes del pull y en la rotación."
L["Use Summon Hawk"] = "Usar Invocar halcón"
L["Recommends Summon Hawk in the rotation."] = "Recomienda Invocar halcón en la rotación."
L["Use Arcane Shot"] = "Usar Tiro Arcano"
L["Recommends Arcane Shot in the rotation."] = "Recomienda Tiro Arcano en la rotación."
L["Rapid Fire at the Pull"] = "Fuego rápido al empezar"
L["Opens the fight with Rapid Fire; off, Rapid Fire waits 5 seconds into the fight."] = "Abre el combate con Fuego rápido; desactivado, Fuego rápido espera 5 segundos de combate."
L["Survival (wowsims.com)"] = "Supervivencia (wowsims.com)"
L["Beast Mastery Turret (wowsims.com)"] = "Dominio de bestias en torreta (wowsims.com)"
L["Marksmanship Turret (wowsims.com)"] = "Puntería en torreta (wowsims.com)"
L["Survival Turret (wowsims.com)"] = "Supervivencia en torreta (wowsims.com)"
L["Survival Melee (wowsims.com)"] = "Supervivencia cuerpo a cuerpo (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Rapid Fire at the pull"] = "Fuego rápido al empezar"
