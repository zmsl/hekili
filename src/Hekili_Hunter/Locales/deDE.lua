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
L["Opener"] = "Eröffnung"
L["How the priority starts the fight."] = "Wie die Priorität den Kampf beginnt."
L["Rotation"] = "Rotation"
L["Which shots the priority recommends."] = "Welche Schüsse die Priorität empfiehlt."
L["Use Multi-Shot"] = "Mehrfachschuss verwenden"
L["Recommends Multi-Shot in the rotation."] = "Empfiehlt Mehrfachschuss in der Rotation."
L["Use Aimed Shot"] = "Gezielter Schuss: verwenden"
L["Recommends Aimed Shot in the rotation."] = "Empfiehlt Gezielten Schuss in der Rotation."
L["Use Sniper Shot"] = "Heckenschützenschuss verwenden"
L["Recommends Sniper Shot before the pull and in the rotation."] = "Empfiehlt Heckenschützenschuss vor dem Pull und in der Rotation."
L["Use Summon Hawk"] = "Falke beschwören verwenden"
L["Recommends Summon Hawk in the rotation."] = "Empfiehlt Falke beschwören in der Rotation."
L["Use Arcane Shot"] = "Arkaner Schuss: verwenden"
L["Recommends Arcane Shot in the rotation."] = "Empfiehlt Arkanen Schuss in der Rotation."
L["Rapid Fire at the Pull"] = "Schnellfeuer beim Pull"
L["Opens the fight with Rapid Fire; off, Rapid Fire waits 5 seconds into the fight."] = "Eröffnet den Kampf mit Schnellfeuer; aus: Schnellfeuer wartet 5 Sekunden in den Kampf."
L["Survival (wowsims.com)"] = "Überleben (wowsims.com)"
L["Beast Mastery Turret (wowsims.com)"] = "Tierherrschaft-Turret (wowsims.com)"
L["Marksmanship Turret (wowsims.com)"] = "Treffsicherheit-Turret (wowsims.com)"
L["Survival Turret (wowsims.com)"] = "Überleben-Turret (wowsims.com)"
L["Survival Melee (wowsims.com)"] = "Überleben-Nahkampf (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Rapid Fire at the pull"] = "Schnellfeuer beim Pull"
