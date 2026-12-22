-- Locales/deDE.lua
-- German (deDE) translation of Hekili Forever (Hekili_Warlock). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Warlock", "deDE")
if not L then
    return
end

-- Hekili_Warlock/Warlock.lua
L["Affliction"] = "Gebrechen"
L["Demonology"] = "Dämonologie"
L["Destruction"] = "Zerstörung"
L["{item:6265} Count"] = "Anzahl: {item:6265}"
L["How many you have in your bags: {item:6265}."] = "Wie viele du in deinen Taschen hast: {item:6265}."
L["Items"] = "Gegenstände"
L["Assigned Curse"] = "Zugewiesener Fluch"
L["The curse the wowsims.com priority keeps on the target (wowsims's Curses option). No Curse: none."] = "Der Fluch, den die Priorität von wowsims.com auf dem Ziel hält (die Option „Curses“ von wowsims). Kein Fluch: keiner."
L["No Curse"] = "Kein Fluch"
L["Rotation"] = "Rotation"
L["When the priority recommends its spells."] = "Wann die Priorität ihre Zauber empfiehlt."
L["{spell:603} Minimum Time to Die"] = "{spell:603} Mindestlebenszeit"
L["{spell:603} is cast only on a target with at least this long left to live."] = "{spell:603} wird nur auf ein Ziel gewirkt, das mindestens noch so lange lebt."
L["Affliction (wowsims.com)"] = "Gebrechen (wowsims.com)"
L["Demonology (wowsims.com)"] = "Dämonologie (wowsims.com)"
L["Destruction (wowsims.com)"] = "Zerstörung (wowsims.com)"
L["SM Ruin (wowsims.com)"] = "SM Ruin (wowsims.com)"
L["Shadow Brand (wowsims.com)"] = "Shadow Brand (wowsims.com)"
