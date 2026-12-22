-- Locales/esES.lua
-- Spanish (esES, esMX) translation of Hekili Forever (Hekili_Rogue). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local Locale = LibStub("AceLocale-3.0")
local L = Locale:NewLocale("Hekili_Rogue", "esES") or Locale:NewLocale("Hekili_Rogue", "esMX")
if not L then
    return
end

-- Hekili_Rogue/Rogue.lua
L["Assassination"] = "Asesinato"
L["Combat"] = "Combate"
L["Subtlety"] = "Sutileza"
L["You Are Stealthed"] = "Estás en sigilo"
L["Yes while you are stealthed."] = "Sí mientras estés en sigilo."
L["You are stealthed"] = "Estás en sigilo"
L["You are not stealthed"] = "No estás en sigilo"
L["Stealth Time Left"] = "Tiempo restante en sigilo"
L["The time until you are no longer stealthed; 0 while you are not."] = "El tiempo hasta que dejes de estar en sigilo; 0 mientras no lo estés."
L["Stealthed"] = "En sigilo"
L["Whether you are hidden by one of these: {spell:1784}, {spell:1856}."] = "Si te oculta uno de estos efectos: {spell:1784}, {spell:1856}."
L["Rotation"] = "Rotación"
L["Which abilities the priority recommends."] = "Qué habilidades recomienda la prioridad."
L["Use {spell:53}"] = "Usar {spell:53}"
L["Builds combo points with {spell:53}, keeps {spell:16511} on the target and spends 4 combo points on {spell:2098}, for a dagger in your main hand."] = "Genera puntos de combo con {spell:53}, mantiene {spell:16511} en el objetivo y gasta 4 puntos de combo en {spell:2098}, para una daga en tu mano principal."
L["Use {spell:8647}"] = "Usar {spell:8647}"
L["Keeps {spell:8647} on the target and holds your other finishers while it needs refreshing, for when your raid assigns it to you."] = "Mantiene {spell:8647} en el objetivo y retiene tus otros remates mientras necesite renovarse, para cuando tu banda te lo asigne."
L["Start in {spell:1784}"] = "Empezar en {spell:1784}"
L["Recommends {spell:1784} before the pull."] = "Recomienda {spell:1784} antes del pull."
L["Use {spell:8676} Opener"] = "Abrir con {spell:8676}"
L["Opens the fight with {spell:8676} when you start in {spell:1784}. While on, {spell:703} is suggested only if Use {spell:1856} for Damage is on too."] = "Abre el combate con {spell:8676} cuando empiezas en {spell:1784}. Mientras está activado, {spell:703} solo se recomienda si «Usar {spell:1856} para daño» también está activado."
L["Use {spell:1856} for Damage"] = "Usar {spell:1856} para daño"
L["Recommends {spell:1856} during the fight, then {spell:703} from the {spell:1784} it gives, while {spell:703}'s effect is not on the target. Even when off, {spell:1856} follows a missed {spell:14278} if you have it."] = "Recomienda {spell:1856} durante el combate y después {spell:703} desde el {spell:1784} que concede, mientras el efecto de {spell:703} no esté activo en el objetivo. Aunque esté desactivado, {spell:1856} sigue a un {spell:14278} fallido si lo tienes."
L["Prioritise {spell:5171}"] = "Priorizar {spell:5171}"
L["Refreshes {spell:5171} before your damage finishers."] = "Renueva {spell:5171} antes de tus remates de daño."
L["{spell:5171} Minimum Energy"] = "Energía mínima para {spell:5171}"
L["With {spell:1316709}, waits for this much energy before {spell:5171}. Helps on long fights, costs on short ones. The default matches the simulated rotation."] = "Con {spell:1316709}, espera a tener esta energía antes de {spell:5171}. Ayuda en combates largos y cuesta en los cortos. El valor por defecto coincide con la rotación simulada."
L["{spell:5171} Combo Point Cap"] = "Tope de combo de {spell:5171}"
L["With {spell:1316709}, casts {spell:5171} at up to this many combo points. The default matches the simulated rotation."] = "Con {spell:1316709}, lanza {spell:5171} con como máximo estos puntos de combo. El valor por defecto coincide con la rotación simulada."
L["{spell:5171} Only With Bleeds"] = "{spell:5171} solo con sangrados"
L["With {spell:1316709}, casts {spell:5171} only while {spell:703}, {spell:1316709} and {spell:1943} are all on the target. The default matches the simulated rotation."] = "Con {spell:1316709}, lanza {spell:5171} solo mientras {spell:703}, {spell:1316709} y {spell:1943} estén todos en el objetivo. El valor por defecto coincide con la rotación simulada."
L["{item:7676} During {spell:1316709}"] = "{item:7676} durante {spell:1316709}"
L["With {spell:1316709}, uses {item:7676} at 25 energy or less while {spell:1316709} is on the target and you have fewer than 3 combo points, in place of its usual timing. The default matches the simulated rotation."] = "Con {spell:1316709}, usa {item:7676} con 25 de energía o menos mientras {spell:1316709} esté en el objetivo y tengas menos de 3 puntos de combo, en lugar de su momento habitual. El valor por defecto coincide con la rotación simulada."
L["{item:7676} Only During {spell:1259812}"] = "{item:7676} solo durante {spell:1259812}"
L["With {spell:1259812}, uses {item:7676} only while {spell:1259812} is active. The default matches the simulated rotation."] = "Con {spell:1259812}, usa {item:7676} solo mientras {spell:1259812} esté activo. El valor por defecto coincide con la rotación simulada."
L["{spell:1329283} Energy Cap"] = "Tope de energía de {spell:1329283}"
L["Uses {spell:1329283} only at or below this much energy. 110 removes the cap. The default matches the simulated rotation."] = "Usa {spell:1329283} solo con esta energía o menos. 110 quita el tope. El valor por defecto coincide con la rotación simulada."
L["No Wait for {spell:5171} or {spell:1316709}"] = "Reutilizaciones sin esperar" -- tokens: label only
L["Uses your trinkets, racial abilities and the other cooldowns the priority saves for {spell:5171} or {spell:1316709} as soon as they are ready. The default matches the simulated rotation."] = "Usa tus abalorios, habilidades raciales y las demás reutilizaciones que la prioridad guarda para {spell:5171} o {spell:1316709} en cuanto estén listas. El valor por defecto coincide con la rotación simulada."
L["{spell:14185} Energy Cap"] = "Tope de energía de {spell:14185}"
L["Uses {spell:14185} only at or below this much energy. The default matches the simulated rotation."] = "Usa {spell:14185} solo con esta energía o menos. El valor por defecto coincide con la rotación simulada."
L["{spell:14185} After {spell:1856}"] = "{spell:14185} tras {spell:1856}"
L["Also waits for {spell:1856} to be on cooldown before {spell:14185}. The default matches the simulated rotation."] = "Espera además a que {spell:1856} esté en reutilización antes de {spell:14185}. El valor por defecto coincide con la rotación simulada."
L["{spell:5171} waits for full energy. For long boss fights; costs on short ones."] = "{spell:5171} espera a tener la energía al máximo. Para combates largos contra jefes; sale peor en los cortos."
L["Combat (wowsims.com)"] = "Combate (wowsims.com)"
L["Assassination (wowsims.com)"] = "Asesinato (wowsims.com)"
L["Subtlety (wowsims.com)"] = "Sutileza (wowsims.com)"
L["Long boss fights"] = "Combates largos contra jefes"
