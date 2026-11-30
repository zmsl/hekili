-- Locales/esES.lua
-- Spanish (esES, esMX) translation of Hekili Forever (Hekili_Warrior). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local Locale = LibStub("AceLocale-3.0")
local L = Locale:NewLocale("Hekili_Warrior", "esES") or Locale:NewLocale("Hekili_Warrior", "esMX")
if not L then
    return
end

-- Hekili_Warrior/Warrior.lua
L["Arms"] = "Armas"
L["Fury"] = "Furia"
L["Protection"] = "Protección"
L["Rotation"] = "Rotación"
L["Which abilities the priority recommends."] = "Qué habilidades recomienda la prioridad."
L["Sunder Armor"] = "Hender armadura"
L["None: never uses Sunder Armor. Help: stacks Sunder Armor to 5 on a single target. Maintain: also refreshes it before it runs out."] = "Ninguno: nunca usa Hender armadura. Ayudar: acumula Hender armadura hasta 5 en un solo objetivo. Mantener: además lo renueva antes de que expire."
L["None"] = "Ninguno"
L["Help"] = "Ayudar"
L["Maintain"] = "Mantener"
L["Overpower Weaving"] = "Intercalar Abrumar"
L["Swaps to Battle Stance for Overpower when it becomes usable, then back to Berserker Stance."] = "Cambia a Actitud de batalla para Abrumar cuando se puede usar y luego vuelve a Actitud rabiosa."
L["Use Recklessness"] = "Usar Temeridad"
L["Recommends Recklessness when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it. Only with Stance Dance on."] = "Recomienda Temeridad cuando aún cabe otro uso en el combate o el combate está a punto de terminar, y alinea con ella tus reutilizaciones raciales y de abalorios. Solo con el baile de actitudes activado."
L["Stance Dance"] = "Baile de actitudes"
L["Fights from Berserker Stance and swaps to Battle Stance for Overpower and Rend. Off: stays in Battle Stance and swaps to Berserker Stance only for Whirlwind on two or more targets."] = "Combate en Actitud rabiosa y cambia a Actitud de batalla para Abrumar y Desgarrar. Desactivado: se queda en Actitud de batalla y cambia a Actitud rabiosa solo para Torbellino con dos o más objetivos."
L["Recommends Recklessness when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it."] = "Recomienda Temeridad cuando aún cabe otro uso en el combate o el combate está a punto de terminar, y alinea con ella tus reutilizaciones raciales y de abalorios."
L["Rend Weave"] = "Intercalar Desgarrar"
L["Swaps to Battle Stance to keep Rend on a single target outside execute range, then back to Berserker Stance."] = "Cambia a Actitud de batalla para mantener Desgarrar en un solo objetivo fuera del rango de ejecución y vuelve a Actitud rabiosa."
L["Maintain Demoralizing Shout"] = "Mantener Grito desmoralizador"
L["Keep Demoralizing Shout on the target, as a raid tank does. Off: the priority never shows it."] = "Mantén Grito desmoralizador en el objetivo, como hace un tanque de banda. Desactivado: la prioridad nunca lo muestra."
L["Maintain Thunder Clap"] = "Mantener Trueno"
L["Keep Thunder Clap's slow on the target, recasting it only when it is missing (that includes the levels before Mortal Strike). Off: the priority never shows Thunder Clap."] = "Mantén la ralentización de Trueno en el objetivo y vuelve a lanzarlo solo cuando falte (también en los niveles anteriores a Golpe mortal). Desactivado: la prioridad nunca muestra Trueno."
L["Protection (wowsims.com)"] = "Protección (wowsims.com)"
L["Fury (wowsims.com)"] = "Furia (wowsims.com)"
L["Arms (wowsims.com)"] = "Armas (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Recommends Recklessness when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it. Arms uses it only with Stance Dance on."] = "Recomienda Temeridad cuando aún cabe otro uso en el combate o el combate está a punto de terminar, y alinea con ella tus reutilizaciones raciales y de abalorios. Armas solo la usa con Baile de actitudes activado."
