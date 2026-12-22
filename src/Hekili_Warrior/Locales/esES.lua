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
L["Change Stance"] = "Cambiar de actitud"
L["Changes your stance in the forecast. Class modules use it, not priorities."] = "Cambia tu actitud en la previsión. Lo usan los módulos de clase, no las prioridades."
L["Stances"] = "Actitudes"
L["Rage Kept on Stance Change"] = "Ira tras cambiar de actitud"
L["The rage you would still have if you changed stance now."] = "La ira que te quedaría si cambiaras de actitud ahora."
L["{spell:5308} Phase"] = "Fase de {spell:5308}"
L["Yes while the health of your target is low enough for this ability: {spell:5308}."] = "Sí mientras la salud de tu objetivo sea lo bastante baja para esta habilidad: {spell:5308}."
L["Target"] = "Objetivo"
L["Your target is low enough for this ability: {spell:5308}"] = "La salud de tu objetivo es lo bastante baja para esta habilidad: {spell:5308}"
L["Your target is not low enough for this ability: {spell:5308}"] = "La salud de tu objetivo no es lo bastante baja para esta habilidad: {spell:5308}"
L["Time to Main Hand Swing"] = "Tiempo hasta golpe de mano principal"
L["The time until your main hand swings again."] = "El tiempo hasta el próximo golpe de tu mano principal."
L["Weapon Swings"] = "Golpes de arma"
L["Time to Off Hand Swing"] = "Tiempo hasta golpe de mano secundaria"
L["The time until your off hand swings again; 3600 with no weapon there."] = "El tiempo hasta el próximo golpe de tu mano secundaria; 3600 si no llevas un arma en ella."
L["Rage"] = "Ira"
L["The rage at which {spell:78} and {spell:845} are queued."] = "La ira a partir de la cual {spell:78} y {spell:845} se ponen en cola."
L["Rotation"] = "Rotación"
L["Which abilities the priority recommends."] = "Qué habilidades recomienda la prioridad."
L["None: never uses {spell:7386}. Help: stacks {spell:7386} to 5 on a single target. Maintain: also refreshes it before it runs out."] = "Ninguno: nunca usa {spell:7386}. Ayudar: acumula {spell:7386} hasta 5 en un solo objetivo. Mantener: además lo renueva antes de que expire."
L["None"] = "Ninguno"
L["Help"] = "Ayudar"
L["Maintain"] = "Mantener"
L["{spell:7384} Weaving"] = "Intercalar {spell:7384}"
L["Swaps to {spell:2457} for {spell:7384} when it becomes usable, then back to {spell:2458}."] = "Cambia a {spell:2457} para {spell:7384} cuando se puede usar y luego vuelve a {spell:2458}."
L["{spell:78} Threshold"] = "Umbral de {spell:78}"
L["{spell:78} is queued once your rage is at or above this."] = "{spell:78} se pone en cola cuando tu ira llega a este valor o lo supera."
L["{spell:78} Threshold (Cooldowns Away)"] = "Umbral de {spell:78} (reutilizándose)"
L["While neither {spell:23881} nor {spell:1680} is ready within one GCD, {spell:78} is queued once your rage is above this."] = "Mientras las habilidades {spell:23881} y {spell:1680} no estén listas dentro de un tiempo de reutilización global, {spell:78} se pone en cola cuando tu ira supera este valor."
L["{spell:845} Threshold"] = "Umbral de {spell:845}"
L["With more than one enemy, {spell:845} is queued once your rage is at or above this."] = "Con más de un enemigo, {spell:845} se pone en cola cuando tu ira llega a este valor o lo supera."
L["Use {spell:1719}"] = "Usar {spell:1719}"
L["Recommends {spell:1719} when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it. Only with Stance Dance on."] = "Recomienda {spell:1719} cuando aún cabe otro uso en el combate o el combate está a punto de terminar, y alinea con ella tus reutilizaciones raciales y de abalorios. Solo con el baile de actitudes activado."
L["Stance Dance"] = "Baile de actitudes"
L["Fights from {spell:2457}. On: leaves {spell:2458} at once for {spell:7384} or {spell:772}, and lets {spell:1719} swap to {spell:2458}. Off: goes back to {spell:2457} only when nothing else is ready."] = "Combate en {spell:2457}. Activado: deja {spell:2458} al instante para {spell:7384} o {spell:772}, y permite que {spell:1719} cambie a {spell:2458}. Desactivado: vuelve a {spell:2457} solo cuando no hay nada más listo."
L["Recommends {spell:1719} when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it."] = "Recomienda {spell:1719} cuando aún cabe otro uso en el combate o el combate está a punto de terminar, y alinea con ella tus reutilizaciones raciales y de abalorios."
L["{spell:5308} Swap"] = "Cambio para {spell:5308}"
L["Below 20% target health, swaps to {spell:2458} for {spell:5308}. Off: stays in {spell:71}."] = "Con el objetivo por debajo del 20 %, cambia a {spell:2458} para {spell:5308}. Desactivado: se queda en {spell:71}."
L["Recommends {spell:1719} below 20% target health, in {spell:2458} (turn on {spell:5308} Swap)."] = "Recomienda {spell:1719} con el objetivo por debajo del 20 %, en {spell:2458} (activa Cambio para {spell:5308})."
L["{spell:772} Weave"] = "Intercalar {spell:772}"
L["Swaps to {spell:2457} to keep {spell:772} on a single target outside {spell:5308} range, then back to {spell:2458}."] = "Cambia a {spell:2457} para mantener {spell:772} en un solo objetivo fuera del rango de {spell:5308} y vuelve a {spell:2458}."
L["Maintain {spell:1160}"] = "Mantener {spell:1160}"
L["Keep {spell:1160} on the target, as a raid tank does. Off: the priority never shows it."] = "Mantén {spell:1160} en el objetivo, como hace un tanque de banda. Desactivado: la prioridad nunca lo muestra."
L["Maintain {spell:6343}"] = "Mantener {spell:6343}"
L["Keep {spell:6343}'s slow on the target, recasting it only when it is missing (that includes the levels before {spell:12294}). Off: the priority never shows {spell:6343}."] = "Mantén la ralentización de {spell:6343} en el objetivo y vuelve a lanzarlo solo cuando falte (también en los niveles anteriores a {spell:12294}). Desactivado: la prioridad nunca muestra {spell:6343}."
L["Protection (wowsims.com)"] = "Protección (wowsims.com)"
L["Fury (wowsims.com)"] = "Furia (wowsims.com)"
L["Arms (wowsims.com)"] = "Armas (wowsims.com)"
L["Fury 2H (wowsims.com)"] = "Furia a dos manos (wowsims.com)"
