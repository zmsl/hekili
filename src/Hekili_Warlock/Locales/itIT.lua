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
L["Assigned Curse"] = "Maledizione assegnata"
L["The curse the wowsims.com priority keeps on the target (wowsims's Curses option). No Curse: none."] = "La maledizione che la priorità wowsims.com tiene sul bersaglio (l'opzione Curses di wowsims). Nessuna maledizione: nessuna."
L["Curse of the Elements"] = "Maledizione degli Elementi"
L["Curse of Recklessness"] = "Maledizione dell'Avventatezza"
L["Curse of Weakness"] = "Maledizione della Debolezza"
L["No Curse"] = "Nessuna maledizione"
L["Rotation"] = "Rotazione"
L["When the priority recommends its spells."] = "Quando la priorità raccomanda i suoi incantesimi."
L["Bane of Doom Minimum Time to Die"] = "Bane of Doom tempo minimo alla morte"
L["Bane of Doom is cast only on a target with at least this long left to live."] = "Bane of Doom si lancia solo su un bersaglio che abbia ancora almeno questo da vivere."
L["seconds"] = "secondi"
L["Affliction (wowsims.com)"] = "Afflizione (wowsims.com)"
L["Demonology (wowsims.com)"] = "Demonologia (wowsims.com)"
L["Destruction (wowsims.com)"] = "Distruzione (wowsims.com)"
L["SM Ruin (wowsims.com)"] = "SM Ruin (wowsims.com)"
L["Shadow Brand (wowsims.com)"] = "Shadow Brand (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Bane of Doom minimum time to die"] = "Bane of Doom: tempo minimo alla morte"
