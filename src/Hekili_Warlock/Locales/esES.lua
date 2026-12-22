-- Locales/esES.lua
-- Spanish (esES, esMX) translation of Hekili Forever (Hekili_Warlock). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local Locale = LibStub("AceLocale-3.0")
local L = Locale:NewLocale("Hekili_Warlock", "esES") or Locale:NewLocale("Hekili_Warlock", "esMX")
if not L then
    return
end

-- Hekili_Warlock/Warlock.lua
L["Affliction"] = "Aflicción"
L["Demonology"] = "Demonología"
L["Destruction"] = "Destrucción"
L["{item:6265} Count"] = "Cantidad de {item:6265}"
L["How many you have in your bags: {item:6265}."] = "Cuántos llevas en tus bolsas: {item:6265}."
L["Items"] = "Objetos"
L["Assigned Curse"] = "Maldición asignada"
L["The curse the wowsims.com priority keeps on the target (wowsims's Curses option). No Curse: none."] = "La maldición que la prioridad de wowsims.com mantiene en el objetivo (la opción Curses de wowsims). Sin maldición: ninguna."
L["No Curse"] = "Sin maldición"
L["Rotation"] = "Rotación"
L["When the priority recommends its spells."] = "Cuándo recomienda la prioridad sus hechizos."
L["{spell:603} Minimum Time to Die"] = "{spell:603} vida mínima"
L["{spell:603} is cast only on a target with at least this long left to live."] = "{spell:603} solo se lanza sobre un objetivo al que le quede al menos esto de vida."
L["Affliction (wowsims.com)"] = "Aflicción (wowsims.com)"
L["Demonology (wowsims.com)"] = "Demonología (wowsims.com)"
L["Destruction (wowsims.com)"] = "Destrucción (wowsims.com)"
L["SM Ruin (wowsims.com)"] = "SM Ruin (wowsims.com)"
L["Shadow Brand (wowsims.com)"] = "Shadow Brand (wowsims.com)"
