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
L["Your Pet Is Out"] = "Tu mascota está contigo"
L["Yes while your pet is out and alive."] = "Sí mientras tu mascota esté contigo y viva."
L["Pets"] = "Mascotas"
L["Your pet is out"] = "Tu mascota está contigo"
L["Your pet is not out"] = "Tu mascota no está contigo"
L["Rank Being Cast"] = "Rango que se lanza"
L["The spell ID of the cast whose cost is being worked out; 0 in the forecast. Class modules use it, not priorities."] = "El ID del hechizo cuyo coste se calcula; 0 en la previsión. Lo usan los módulos de clase, no las prioridades."
L["Casting"] = "Lanzando"
L["Time to Main Hand Swing"] = "Tiempo hasta golpe de mano principal"
L["The time until your main hand swings again."] = "El tiempo hasta el próximo golpe de tu mano principal."
L["Weapon Swings"] = "Golpes de arma"
L["Ranged Weapon Speed"] = "Velocidad del arma a distancia"
L["The time between two automatic shots."] = "El tiempo entre dos disparos automáticos."
L["Time to Next Shot"] = "Tiempo hasta el siguiente disparo"
L["The time until your next automatic shot; 0 while none has been seen."] = "El tiempo hasta tu próximo disparo automático; 0 mientras no se haya visto ninguno."
L["Opener"] = "Apertura"
L["How the priority starts the fight."] = "Cómo empieza el combate la prioridad."
L["Rotation"] = "Rotación"
L["Which shots the priority recommends."] = "Qué disparos recomienda la prioridad."
L["Use {spell:2643}"] = "Usar {spell:2643}"
L["Recommends {spell:2643} in the rotation."] = "Recomienda {spell:2643} en la rotación."
L["Use {spell:19434}"] = "Usar {spell:19434}"
L["Recommends {spell:19434} in the rotation."] = "Recomienda {spell:19434} en la rotación."
L["Use {spell:1310687}"] = "Usar {spell:1310687}"
L["Recommends {spell:1310687} before the pull and in the rotation."] = "Recomienda {spell:1310687} antes del pull y en la rotación."
L["Use {spell:1293241}"] = "Usar {spell:1293241}"
L["Recommends {spell:1293241} in the rotation."] = "Recomienda {spell:1293241} en la rotación."
L["Use {spell:3044}"] = "Usar {spell:3044}"
L["Recommends {spell:3044} in the rotation."] = "Recomienda {spell:3044} en la rotación."
L["{spell:3045} at the Pull"] = "{spell:3045} al empezar"
L["Opens the fight with {spell:3045}; off, {spell:3045} waits 5 seconds into the fight."] = "Abre el combate con {spell:3045}; desactivado, {spell:3045} espera 5 segundos de combate."
L["Survival (wowsims.com)"] = "Supervivencia (wowsims.com)"
L["Beast Mastery Turret (wowsims.com)"] = "Dominio de bestias en torreta (wowsims.com)"
L["Marksmanship Turret (wowsims.com)"] = "Puntería en torreta (wowsims.com)"
L["Survival Turret (wowsims.com)"] = "Supervivencia en torreta (wowsims.com)"
L["Survival Melee (wowsims.com)"] = "Supervivencia cuerpo a cuerpo (wowsims.com)"
