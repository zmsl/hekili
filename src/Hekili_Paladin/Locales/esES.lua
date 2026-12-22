-- Locales/esES.lua
-- Spanish (esES, esMX) translation of Hekili Forever (Hekili_Paladin). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local Locale = LibStub("AceLocale-3.0")
local L = Locale:NewLocale("Hekili_Paladin", "esES") or Locale:NewLocale("Hekili_Paladin", "esMX")
if not L then
    return
end

-- Hekili_Paladin/Paladin.lua
L["Holy"] = "Sagrado"
L["Protection"] = "Protección"
L["Retribution"] = "Reprensión"
L["Any Seal Is Up"] = "Algún sello activo"
L["Yes while one of your seals is up."] = "Sí mientras uno de tus sellos esté activo."
L["Seals"] = "Sellos"
L["One of your seals is up"] = "Uno de tus sellos está activo"
L["None of your seals is up"] = "Ninguno de tus sellos está activo"
L["Time to Main Hand Swing"] = "Tiempo hasta golpe de mano principal"
L["The time until your main hand swings again."] = "El tiempo hasta el próximo golpe de tu mano principal."
L["Weapon Swings"] = "Golpes de arma"
L["Before the pull"] = "Antes del pull"
L["What the priority casts before the fight starts."] = "Lo que la prioridad lanza antes de que empiece el combate."
L["Rotation"] = "Rotación"
L["When the priority recommends its cooldowns."] = "Cuándo recomienda la prioridad sus reutilizaciones."
L["Which seals the priority keeps up."] = "Qué sellos mantiene activos la prioridad."
L["Delay Major Cooldowns"] = "Retrasar reutilizaciones mayores"
L["Holds your major cooldowns until this many seconds into the fight."] = "Retiene tus reutilizaciones mayores hasta estos segundos de combate."
L["Assigned {spell:20271}"] = "{spell:20271} asignada"
L["The {spell:20271} your raid assigned you: its seal is cast before the pull and judged on your way in, then you switch to your own seals. None: you open with your own seal."] = "La {spell:20271} que te asignó tu banda: su sello se lanza antes del pull y se juzga de camino al objetivo; después cambias a tus propios sellos. Ninguna: abres con tu propio sello."
L["None"] = "Ninguna"
L["Assigned Aura"] = "Aura asignada"
L["The aura you turn on before the pull."] = "El aura que activas antes del pull."
L["Seal"] = "Sello"
L["Which seal you keep up. Both: as your talents favour, twisted with {spell:1310735}, otherwise {spell:20375} ({spell:1311606} keeps {spell:20154}). With {spell:1310735}, Retribution twists both whichever you pick."] = "Qué sello mantienes. Ambos: según tus talentos, alternados con {spell:1310735}, si no {spell:20375} ({spell:1311606} mantiene {spell:20154}). Con {spell:1310735}, Reprensión alterna ambos elijas el que elijas."
L["Both"] = "Ambos"
L["Retribution (wowsims.com)"] = "Reprensión (wowsims.com)"
L["Protection (wowsims.com)"] = "Protección (wowsims.com)"
L["Holy Shock (wowsims.com)"] = "{spell:1311606} (wowsims.com)"
L["Retribution Seal of Fury (wowsims.com)"] = "Reprensión {spell:1311649} (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Delay major cooldowns"] = "Retrasar reutilizaciones mayores"
L["Assigned judgement"] = "Sentencia asignada"
L["Aura"] = "Aura"
