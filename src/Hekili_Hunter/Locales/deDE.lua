-- Locales/deDE.lua
-- German (deDE) translation of Hekili Forever (Hekili_Hunter). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Hunter", "deDE")
if not L then
    return
end

-- Hekili_Hunter/Hunter.lua
L["Beast Mastery"] = "Tierherrschaft"
L["Marksmanship"] = "Treffsicherheit"
L["Survival"] = "Überleben"
L["Your Pet Is Out"] = "Dein Begleiter ist da"
L["Yes while your pet is out and alive."] = "Ja, solange dein Begleiter da und am Leben ist."
L["Pets"] = "Begleiter"
L["Your pet is out"] = "Dein Begleiter ist da"
L["Your pet is not out"] = "Dein Begleiter ist nicht da"
L["Rank Being Cast"] = "Gewirkter Rang"
L["The spell ID of the cast whose cost is being worked out; 0 in the forecast. Class modules use it, not priorities."] = "Die Zauber-ID des Zaubers, dessen Kosten berechnet werden; 0 in der Vorausschau. Für Klassenmodule, nicht für Prioritäten."
L["Casting"] = "Wirkt"
L["Time to Main Hand Swing"] = "Zeit bis zum Waffenhandschlag"
L["The time until your main hand swings again."] = "Die Zeit bis zum nächsten Schlag deiner Waffenhand."
L["Weapon Swings"] = "Waffenschläge"
L["Ranged Weapon Speed"] = "Tempo der Distanzwaffe"
L["The time between two automatic shots."] = "Die Zeit zwischen zwei automatischen Schüssen."
L["Time to Next Shot"] = "Zeit bis zum nächsten Schuss"
L["The time until your next automatic shot; 0 while none has been seen."] = "Die Zeit bis zum nächsten automatischen Schuss; 0, solange noch keiner gesehen wurde."
L["Opener"] = "Eröffnung"
L["How the priority starts the fight."] = "Wie die Priorität den Kampf beginnt."
L["Rotation"] = "Rotation"
L["Which shots the priority recommends."] = "Welche Schüsse die Priorität empfiehlt."
L["Use {spell:2643}"] = "{spell:2643} in der Rotation"
L["Recommends {spell:2643} in the rotation."] = "Empfiehlt {spell:2643} in der Rotation."
L["Use {spell:19434}"] = "{spell:19434} in der Rotation"
L["Recommends {spell:19434} in the rotation."] = "{spell:19434} wird in der Rotation empfohlen."
L["Use {spell:1310687}"] = "{spell:1310687} in der Rotation"
L["Recommends {spell:1310687} before the pull and in the rotation."] = "Empfiehlt {spell:1310687} vor dem Pull und in der Rotation."
L["Use {spell:1293241}"] = "{spell:1293241} in der Rotation"
L["Recommends {spell:1293241} in the rotation."] = "Empfiehlt {spell:1293241} in der Rotation."
L["Use {spell:3044}"] = "{spell:3044} in der Rotation"
L["Recommends {spell:3044} in the rotation."] = "{spell:3044} wird in der Rotation empfohlen."
L["{spell:3045} at the Pull"] = "{spell:3045} beim Pull"
L["Opens the fight with {spell:3045}; off, {spell:3045} waits 5 seconds into the fight."] = "Eröffnet den Kampf mit {spell:3045}; aus: {spell:3045} wartet 5 Sekunden in den Kampf."
L["Survival (wowsims.com)"] = "Überleben (wowsims.com)"
L["Beast Mastery Turret (wowsims.com)"] = "Tierherrschaft-Turret (wowsims.com)"
L["Marksmanship Turret (wowsims.com)"] = "Treffsicherheit-Turret (wowsims.com)"
L["Survival Turret (wowsims.com)"] = "Überleben-Turret (wowsims.com)"
L["Survival Melee (wowsims.com)"] = "Überleben-Nahkampf (wowsims.com)"
