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
L["None: never uses {spell:7386}. Help: stacks {spell:7386} to 5 on a single target. Maintain: also refreshes it before it runs out."] = "Ninguno: nunca usa {spell:7386}. Ayudar: acumula {spell:7386} hasta 5 en un solo objetivo. Mantener: además lo renueva antes de que expire."
L["None"] = "Ninguno"
L["Help"] = "Ayudar"
L["Maintain"] = "Mantener"
L["{spell:7384} Weaving"] = "Intercalar {spell:7384}"
L["Swaps to {spell:2457} for {spell:7384} when it becomes usable, then back to {spell:2458}."] = "Cambia a {spell:2457} para {spell:7384} cuando se puede usar y luego vuelve a {spell:2458}."
L["Use {spell:1719}"] = "Usar {spell:1719}"
L["Recommends {spell:1719} when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it. Only with Stance Dance on."] = "Recomienda {spell:1719} cuando aún cabe otro uso en el combate o el combate está a punto de terminar, y alinea con ella tus reutilizaciones raciales y de abalorios. Solo con el baile de actitudes activado."
L["Stance Dance"] = "Baile de actitudes"
L["Fights from {spell:2458} and swaps to {spell:2457} for {spell:7384} and {spell:772}. Off: stays in {spell:2457} and swaps to {spell:2458} only for {spell:1680} on two or more targets."] = "Combate en {spell:2458} y cambia a {spell:2457} para {spell:7384} y {spell:772}. Desactivado: se queda en {spell:2457} y cambia a {spell:2458} solo para {spell:1680} con dos o más objetivos."
L["Recommends {spell:1719} when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it."] = "Recomienda {spell:1719} cuando aún cabe otro uso en el combate o el combate está a punto de terminar, y alinea con ella tus reutilizaciones raciales y de abalorios."
L["{spell:772} Weave"] = "Intercalar {spell:772}"
L["Swaps to {spell:2457} to keep {spell:772} on a single target outside {spell:5308} range, then back to {spell:2458}."] = "Cambia a {spell:2457} para mantener {spell:772} en un solo objetivo fuera del rango de {spell:5308} y vuelve a {spell:2458}."
L["Maintain {spell:1160}"] = "Mantener {spell:1160}"
L["Keep {spell:1160} on the target, as a raid tank does. Off: the priority never shows it."] = "Mantén {spell:1160} en el objetivo, como hace un tanque de banda. Desactivado: la prioridad nunca lo muestra."
L["Maintain {spell:6343}"] = "Mantener {spell:6343}"
L["Keep {spell:6343}'s slow on the target, recasting it only when it is missing (that includes the levels before {spell:12294}). Off: the priority never shows {spell:6343}."] = "Mantén la ralentización de {spell:6343} en el objetivo y vuelve a lanzarlo solo cuando falte (también en los niveles anteriores a {spell:12294}). Desactivado: la prioridad nunca muestra {spell:6343}."
L["Protection (wowsims.com)"] = "Protección (wowsims.com)"
L["Fury (wowsims.com)"] = "Furia (wowsims.com)"
L["Arms (wowsims.com)"] = "Armas (wowsims.com)"
