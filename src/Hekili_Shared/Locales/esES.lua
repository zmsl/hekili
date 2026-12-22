-- Locales/esES.lua
-- Spanish (esES, esMX) translation of Hekili Forever (Hekili_Shared). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local Locale = LibStub("AceLocale-3.0")
local L = Locale:NewLocale("Hekili_Shared", "esES") or Locale:NewLocale("Hekili_Shared", "esMX")
if not L then
    return
end

-- Hekili_Shared/Shared/Auras.lua
L["%s Locked Out"] = "Bloqueo: %s"
L["Yes while an interrupt keeps you from casting spells of this school; no when the game hides it in combat."] = "Sí mientras una interrupción te impida lanzar hechizos de esta escuela; no cuando el juego lo oculta en combate."
L["Interrupted"] = "Interrumpido"
L["Your spells of this school are locked out: %s"] = "Tus hechizos de esta escuela están bloqueados: %s"
L["Your spells of this school are not locked out: %s"] = "Tus hechizos de esta escuela no están bloqueados: %s"

-- Hekili_Shared/Shared/Consumables.lua
L["Class Has Mana"] = "La clase tiene maná"
L["Yes when your class uses mana."] = "Sí cuando tu clase usa maná."
L["Resources"] = "Recursos"
L["Your class uses mana"] = "Tu clase usa maná"
L["Your class does not use mana"] = "Tu clase no usa maná"
L["Healthstone"] = "Piedra de salud"
L["Healing Potion"] = "Poción de sanación"

-- Hekili_Shared/Shared/Items.lua
L["Defensive Item Threshold"] = "Umbral de objetos defensivos"
L["Recommend a defensive on-use item you wear (a trinket or other gear) in the Defensives display when your health falls below this percent. Hekili reads your health in whole percents, and only while the game shows it in combat."] = "Recomienda un objeto defensivo con efecto de uso que lleves equipado (un abalorio u otra pieza de equipo) en la pantalla Defensivas cuando tu salud baja de este porcentaje. Hekili lee tu salud en porcentajes enteros, y solo mientras el juego la muestra en combate."
