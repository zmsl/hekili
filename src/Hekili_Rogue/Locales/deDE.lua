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
L["You Are Stealthed"] = "Du bist getarnt"
L["Yes while you are stealthed."] = "Ja, solange du getarnt bist."
L["You are stealthed"] = "Du bist getarnt"
L["You are not stealthed"] = "Du bist nicht getarnt"
L["Stealth Time Left"] = "Restzeit der Tarnung"
L["The time until you are no longer stealthed; 0 while you are not."] = "Die Zeit, bis du nicht mehr getarnt bist; 0, solange du es nicht bist."
L["Stealthed"] = "Getarnt"
L["Whether you are hidden by one of these: {spell:1784}, {spell:1856}."] = "Ob dich einer dieser Effekte verbirgt: {spell:1784}, {spell:1856}."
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
L["{spell:5171} Minimum Energy"] = "Mindestenergie für {spell:5171}"
L["With {spell:1316709}, waits for this much energy before {spell:5171}. Helps on long fights, costs on short ones. The default matches the simulated rotation."] = "Mit {spell:1316709} wartet {spell:5171} auf so viel Energie. Hilft bei langen Kämpfen, kostet bei kurzen. Der Standard entspricht der simulierten Rotation."
L["{spell:5171} Combo Point Cap"] = "Combopunkt-Obergrenze für {spell:5171}"
L["With {spell:1316709}, casts {spell:5171} at up to this many combo points. The default matches the simulated rotation."] = "Mit {spell:1316709} wird {spell:5171} bei höchstens so vielen Combopunkten gewirkt. Der Standard entspricht der simulierten Rotation."
L["{spell:5171} Only With Bleeds"] = "{spell:5171} nur mit Blutungen"
L["With {spell:1316709}, casts {spell:5171} only while {spell:703}, {spell:1316709} and {spell:1943} are all on the target. The default matches the simulated rotation."] = "Mit {spell:1316709} wird {spell:5171} nur gewirkt, solange {spell:703}, {spell:1316709} und {spell:1943} alle auf dem Ziel sind. Der Standard entspricht der simulierten Rotation."
L["{item:7676} During {spell:1316709}"] = "{item:7676} während {spell:1316709}"
L["With {spell:1316709}, uses {item:7676} at 25 energy or less while {spell:1316709} is on the target and you have fewer than 3 combo points, in place of its usual timing. The default matches the simulated rotation."] = "Mit {spell:1316709} wird {item:7676} bei höchstens 25 Energie verwendet, solange {spell:1316709} auf dem Ziel ist und du weniger als 3 Combopunkte hast, statt zum üblichen Zeitpunkt. Der Standard entspricht der simulierten Rotation."
L["{item:7676} Only During {spell:1259812}"] = "{item:7676} nur während {spell:1259812}"
L["With {spell:1259812}, uses {item:7676} only while {spell:1259812} is active. The default matches the simulated rotation."] = "Mit {spell:1259812} wird {item:7676} nur verwendet, solange {spell:1259812} aktiv ist. Der Standard entspricht der simulierten Rotation."
L["{spell:1329283} Energy Cap"] = "{spell:1329283} Energiegrenze"
L["Uses {spell:1329283} only at or below this much energy. 110 removes the cap. The default matches the simulated rotation."] = "Verwendet {spell:1329283} nur bei höchstens so viel Energie. 110 hebt die Grenze auf. Der Standard entspricht der simulierten Rotation."
L["No Wait for {spell:5171} or {spell:1316709}"] = "{spell:5171}/{spell:1316709} nicht abwarten"
L["Uses your trinkets, racial abilities and the other cooldowns the priority saves for {spell:5171} or {spell:1316709} as soon as they are ready. The default matches the simulated rotation."] = "Verwendet deine Schmuckstücke, Volksfähigkeiten und die anderen Abklingzeiten, die die Priorität für {spell:5171} oder {spell:1316709} aufspart, sobald sie bereit sind. Der Standard entspricht der simulierten Rotation."
L["{spell:14185} Energy Cap"] = "{spell:14185} Energiegrenze"
L["Uses {spell:14185} only at or below this much energy. The default matches the simulated rotation."] = "Verwendet {spell:14185} nur bei höchstens so viel Energie. Der Standard entspricht der simulierten Rotation."
L["{spell:14185} After {spell:1856}"] = "{spell:14185} nach {spell:1856}"
L["Also waits for {spell:1856} to be on cooldown before {spell:14185}. The default matches the simulated rotation."] = "Wartet vor {spell:14185} zusätzlich, bis {spell:1856} Abklingzeit hat. Der Standard entspricht der simulierten Rotation."
L["{spell:5171} waits for full energy. For long boss fights; costs on short ones."] = "{spell:5171} wartet auf volle Energie. Für lange Bosskämpfe; kostet bei kurzen."
L["Combat (wowsims.com)"] = "Kampf (wowsims.com)"
L["Assassination (wowsims.com)"] = "Meucheln (wowsims.com)"
L["Subtlety (wowsims.com)"] = "Täuschung (wowsims.com)"
L["Long boss fights"] = "Lange Bosskämpfe"
