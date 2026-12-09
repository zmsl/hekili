-- Locales/deDE.lua
-- German (deDE) translation of Hekili Forever (Hekili_Rogue). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Rogue", "deDE")
if not L then
    return
end

-- Hekili_Rogue/Rogue.lua
L["Assassination"] = "Meucheln"
L["Combat"] = "Kampf"
L["Subtlety"] = "Täuschung"
L["Rotation"] = "Rotation"
L["Which abilities the priority recommends."] = "Welche Fähigkeiten die Priorität empfiehlt."
L["Use {spell:53}"] = "{spell:53} verwenden"
L["Builds combo points with {spell:53}, keeps {spell:16511} on the target and spends 4 combo points on {spell:2098}, for a dagger in your main hand."] = "Baut Combopunkte mit {spell:53} auf, hält {spell:16511} auf dem Ziel und gibt 4 Combopunkte für {spell:2098} aus, für einen Dolch in deiner Waffenhand."
L["Use {spell:8647}"] = "{spell:8647} verwenden"
L["Keeps {spell:8647} on the target and holds your other finishers while it needs refreshing, for when your raid assigns it to you."] = "Hält {spell:8647} auf dem Ziel und hält deine anderen Finishing Moves zurück, solange es erneuert werden muss, für den Fall, dass dein Schlachtzug es dir zuweist."
L["Start in {spell:1784}"] = "In {spell:1784} beginnen"
L["Recommends {spell:1784} before the pull."] = "Empfiehlt {spell:1784} vor dem Pull."
L["Use {spell:8676} Opener"] = "{spell:8676} als Eröffnung"
L["Opens the fight with {spell:8676} when you start in {spell:1784}. While on, {spell:703} is suggested only if Use {spell:1856} for Damage is on too."] = "Eröffnet den Kampf mit {spell:8676}, wenn du in {spell:1784} beginnst. Solange aktiv, wird {spell:703} nur empfohlen, wenn auch „{spell:1856} für Schaden verwenden“ aktiv ist."
L["Use {spell:1856} for Damage"] = "{spell:1856} für Schaden verwenden"
L["Recommends {spell:1856} during the fight, then {spell:703} from the {spell:1784} it gives, while {spell:703}'s effect is not on the target. Even when off, {spell:1856} follows a missed {spell:14278} if you have it."] = "Empfiehlt {spell:1856} im Kampf, danach {spell:703} aus dem Zustand {spell:1784}, den es dir verschafft, solange der Effekt von {spell:703} nicht auf dem Ziel aktiv ist. Auch wenn deaktiviert, folgt {spell:1856} auf einen Fehlschlag der Fähigkeit {spell:14278}, sofern du sie hast."
L["Prioritise {spell:5171}"] = "{spell:5171} bevorzugen"
L["Refreshes {spell:5171} before your damage finishers."] = "Erneuert {spell:5171} vor deinen Schadens-Finishing-Moves."
L["Combat (wowsims.com)"] = "Kampf (wowsims.com)"
L["Assassination (wowsims.com)"] = "Meucheln (wowsims.com)"
L["Subtlety (wowsims.com)"] = "Täuschung (wowsims.com)"
