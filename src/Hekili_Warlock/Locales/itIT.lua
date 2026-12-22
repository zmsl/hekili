-- Locales/itIT.lua
-- Italian (itIT) translation of Hekili Forever (Hekili_Warlock). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Warlock", "itIT")
if not L then
    return
end

-- Hekili_Warlock/Warlock.lua
L["Affliction"] = "Afflizione"
L["Demonology"] = "Demonologia"
L["Destruction"] = "Distruzione"
L["{item:6265} Count"] = "Numero di {item:6265}"
L["How many you have in your bags: {item:6265}."] = "Quanti ne hai nelle borse: {item:6265}."
L["Items"] = "Oggetti"
L["Assigned Curse"] = "Maledizione assegnata"
L["The curse the wowsims.com priority keeps on the target (wowsims's Curses option). No Curse: none."] = "La maledizione che la priorità wowsims.com tiene sul bersaglio (l'opzione Curses di wowsims). Nessuna maledizione: nessuna."
L["No Curse"] = "Nessuna maledizione"
L["Rotation"] = "Rotazione"
L["When the priority recommends its spells."] = "Quando la priorità raccomanda i suoi incantesimi."
L["{spell:603} Minimum Time to Die"] = "{spell:603} tempo minimo alla morte"
L["{spell:603} is cast only on a target with at least this long left to live."] = "{spell:603} si lancia solo su un bersaglio che abbia ancora almeno questo da vivere."
L["Affliction (wowsims.com)"] = "Afflizione (wowsims.com)"
L["Demonology (wowsims.com)"] = "Demonologia (wowsims.com)"
L["Destruction (wowsims.com)"] = "Distruzione (wowsims.com)"
L["SM Ruin (wowsims.com)"] = "SM Ruin (wowsims.com)"
L["Shadow Brand (wowsims.com)"] = "Shadow Brand (wowsims.com)"
