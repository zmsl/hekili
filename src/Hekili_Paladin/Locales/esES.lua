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
L["Before the pull"] = "Antes del pull"
L["What the priority casts before the fight starts."] = "Lo que la prioridad lanza antes de que empiece el combate."
L["Rotation"] = "Rotación"
L["When the priority recommends its cooldowns."] = "Cuándo recomienda la prioridad sus reutilizaciones."
L["Seals"] = "Sellos"
L["Which seals the priority keeps up."] = "Qué sellos mantiene activos la prioridad."
L["Delay Major Cooldowns"] = "Retrasar reutilizaciones mayores"
L["Holds your major cooldowns until this many seconds into the fight."] = "Retiene tus reutilizaciones mayores hasta estos segundos de combate."
L["seconds"] = "segundos"
L["Assigned Judgement"] = "Sentencia asignada"
L["The judgement your raid assigned you: its seal is cast before the pull and judged on your way in, then you switch to your own seals. None: you open with your own seal."] = "La sentencia que te asignó tu banda: su sello se lanza antes del pull y se juzga de camino al objetivo; después cambias a tus propios sellos. Ninguna: abres con tu propio sello."
L["None"] = "Ninguna"
L["Seal of the Crusader"] = "Sello del Cruzado"
L["Seal of Light"] = "Sello de luz"
L["Seal of Wisdom"] = "Sello de sabiduría"
L["Assigned Aura"] = "Aura asignada"
L["The aura you turn on before the pull."] = "El aura que activas antes del pull."
L["Retribution Aura"] = "Aura de castigo"
L["Devotion Aura"] = "Aura de devoción"
L["Concentration Aura"] = "Aura de concentración"
L["Fire Resistance Aura"] = "Aura de Resistencia al Fuego"
L["Frost Resistance Aura"] = "Aura de resistencia a la Escarcha"
L["Shadow Resistance Aura"] = "Aura de resistencia a las Sombras"
L["Seal"] = "Sello"
L["Which seal you keep up. Both: as your talents favour, twisted with Unsealed Wrath, otherwise Seal of Command (Holy Shock keeps Seal of Righteousness). With Unsealed Wrath, Retribution twists both whichever you pick."] = "Qué sello mantienes. Ambos: según tus talentos, alternados con Cólera desellada, si no Sello de orden (Choque Sagrado mantiene Sello de rectitud). Con Cólera desellada, Reprensión alterna ambos elijas el que elijas."
L["Seal of Command"] = "Sello de orden"
L["Seal of Righteousness"] = "Sello de rectitud"
L["Both"] = "Ambos"
L["Retribution (wowsims.com)"] = "Reprensión (wowsims.com)"
L["Protection (wowsims.com)"] = "Protección (wowsims.com)"
L["Holy Shock (wowsims.com)"] = "Choque Sagrado (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Delay major cooldowns"] = "Retrasar reutilizaciones mayores"
L["Assigned judgement"] = "Sentencia asignada"
L["Aura"] = "Aura"
