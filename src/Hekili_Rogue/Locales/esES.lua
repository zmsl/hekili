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
L["Combat (wowsims.com)"] = "Combate (wowsims.com)"
L["Assassination (wowsims.com)"] = "Asesinato (wowsims.com)"
L["Subtlety (wowsims.com)"] = "Sutileza (wowsims.com)"
