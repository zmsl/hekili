-- Locales/frFR.lua
-- French (frFR) translation of Hekili Forever (Hekili_Warlock). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Warlock", "frFR")
if not L then
    return
end

-- Hekili_Warlock/Warlock.lua
L["Affliction"] = "Affliction"
L["Demonology"] = "Démonologie"
L["Destruction"] = "Destruction"
L["{item:6265} Count"] = "Nombre : {item:6265}"
L["How many you have in your bags: {item:6265}."] = "Combien vous en avez dans vos sacs : {item:6265}."
L["Items"] = "Objets"
L["Assigned Curse"] = "Malédiction assignée"
L["The curse the wowsims.com priority keeps on the target (wowsims's Curses option). No Curse: none."] = "La malédiction que la priorité wowsims.com garde sur la cible (l’option Curses de wowsims). Aucune malédiction : aucune."
L["No Curse"] = "Aucune malédiction"
L["Rotation"] = "Rotation"
L["When the priority recommends its spells."] = "Quand la priorité recommande ses sorts."
L["{spell:603} Minimum Time to Die"] = "{spell:603} durée de vie minimale"
L["{spell:603} is cast only on a target with at least this long left to live."] = "{spell:603} n'est lancée que sur une cible à qui il reste au moins cela à vivre."
L["Affliction (wowsims.com)"] = "Affliction (wowsims.com)"
L["Demonology (wowsims.com)"] = "Démonologie (wowsims.com)"
L["Destruction (wowsims.com)"] = "Destruction (wowsims.com)"
L["SM Ruin (wowsims.com)"] = "SM Ruin (wowsims.com)"
L["Shadow Brand (wowsims.com)"] = "Shadow Brand (wowsims.com)"
