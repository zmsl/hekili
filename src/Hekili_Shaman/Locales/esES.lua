-- Locales/esES.lua
-- Spanish (esES, esMX) translation of Hekili Forever (Hekili_Shaman). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local Locale = LibStub("AceLocale-3.0")
local L = Locale:NewLocale("Hekili_Shaman", "esES") or Locale:NewLocale("Hekili_Shaman", "esMX")
if not L then
    return
end

-- Hekili_Shaman/Shaman.lua
L["Elemental"] = "Elemental"
L["Enhancement"] = "Mejora"
L["Restoration"] = "Recuperación"
L["Rank Being Cast"] = "Rango que se lanza"
L["The spell ID of the cast whose cost is being worked out; 0 in the forecast. Class modules use it, not priorities."] = "El ID del hechizo cuyo coste se calcula; 0 en la previsión. Lo usan los módulos de clase, no las prioridades."
L["Casting"] = "Lanzando"
L["Time to Main Hand Swing"] = "Tiempo hasta golpe de mano principal"
L["The time until your main hand swings again."] = "El tiempo hasta el próximo golpe de tu mano principal."
L["Weapon Swings"] = "Golpes de arma"
L["Time to Off Hand Swing"] = "Tiempo hasta golpe de mano secundaria"
L["The time until your off hand swings again; 3600 with no weapon there."] = "El tiempo hasta el próximo golpe de tu mano secundaria; 3600 si no llevas un arma en ella."
L["Rotation"] = "Rotación"
L["Which abilities the priority recommends."] = "Qué habilidades recomienda la prioridad."
L["Shield"] = "Escudo"
L["The shield you put up before the pull. {spell:324} is also kept up in combat; {spell:408510} only with {spell:408510} Refresh. {spell:408510} falls back to {spell:324} while it is not known. None: the priority never recommends a shield."] = "El escudo que activas antes del combate. {spell:324} también se mantiene durante el combate; {spell:408510}, solo con Renovar {spell:408510}. Mientras no conozcas {spell:408510}, la prioridad recomienda {spell:324} en su lugar. Ninguno: la prioridad nunca recomienda un escudo."
L["None"] = "Ninguno"
L["{spell:408510} Refresh"] = "Renovar {spell:408510}"
L["Recasts {spell:408510} in combat once it is gone, while your mana is under {spell:408510} Refresh Threshold. Off: only before the pull."] = "Vuelve a lanzar {spell:408510} en combate cuando se agota, mientras tu maná esté por debajo del Umbral de renovación de {spell:408510}. Desactivado: solo antes del combate."
L["{spell:408510} Refresh Threshold"] = "Umbral de renovación de {spell:408510}"
L["With {spell:408510} Refresh on, {spell:408510} is recast in combat while your mana is under this share of your maximum."] = "Con Renovar {spell:408510} activado, {spell:408510} se vuelve a lanzar en combate mientras tu maná esté por debajo de este porcentaje de tu máximo."
L["Elemental (wowsims.com)"] = "Elemental (wowsims.com)"
L["Enhancement (wowsims.com)"] = "Mejora (wowsims.com)"
