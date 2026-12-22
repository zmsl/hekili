-- Locales/deDE.lua
-- German (deDE) translation of Hekili Forever (Hekili_Warrior). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Warrior", "deDE")
if not L then
    return
end

-- Hekili_Warrior/Warrior.lua
L["Arms"] = "Waffen"
L["Fury"] = "Furor"
L["Protection"] = "Schutz"
L["Change Stance"] = "Haltung wechseln"
L["Changes your stance in the forecast. Class modules use it, not priorities."] = "Wechselt deine Haltung in der Vorschau. Für Klassenmodule, nicht für Prioritäten."
L["Stances"] = "Haltungen"
L["Rage Kept on Stance Change"] = "Wut nach Haltungswechsel"
L["The rage you would still have if you changed stance now."] = "Die Wut, die dir bliebe, wenn du jetzt die Haltung wechselst."
L["{spell:5308} Phase"] = "Phase: {spell:5308}"
L["Yes while the health of your target is low enough for this ability: {spell:5308}."] = "Ja, solange die Gesundheit deines Ziels für diese Fähigkeit niedrig genug ist: {spell:5308}."
L["Target"] = "Ziel"
L["Your target is low enough for this ability: {spell:5308}"] = "Die Gesundheit deines Ziels ist niedrig genug für diese Fähigkeit: {spell:5308}"
L["Your target is not low enough for this ability: {spell:5308}"] = "Die Gesundheit deines Ziels ist nicht niedrig genug für diese Fähigkeit: {spell:5308}"
L["Time to Main Hand Swing"] = "Zeit bis zum Waffenhandschlag"
L["The time until your main hand swings again."] = "Die Zeit bis zum nächsten Schlag deiner Waffenhand."
L["Weapon Swings"] = "Waffenschläge"
L["Time to Off Hand Swing"] = "Zeit bis zum Schildhandschlag"
L["The time until your off hand swings again; 3600 with no weapon there."] = "Die Zeit bis zum nächsten Schlag deiner Schildhand; 3600 ohne Waffe darin."
L["Rage"] = "Wut"
L["The rage at which {spell:78} and {spell:845} are queued."] = "Die Wut, ab der {spell:78} und {spell:845} für den nächsten Schlag vorgemerkt werden."
L["Rotation"] = "Rotation"
L["Which abilities the priority recommends."] = "Welche Fähigkeiten die Priorität empfiehlt."
L["None: never uses {spell:7386}. Help: stacks {spell:7386} to 5 on a single target. Maintain: also refreshes it before it runs out."] = "Keine: nutzt {spell:7386} nie. Helfen: stapelt {spell:7386} auf einem einzelnen Ziel auf 5. Aufrechterhalten: erneuert es außerdem, bevor es ausläuft."
L["None"] = "Keine"
L["Help"] = "Helfen"
L["Maintain"] = "Aufrechterhalten"
L["{spell:7384} Weaving"] = "{spell:7384} einflechten"
L["Swaps to {spell:2457} for {spell:7384} when it becomes usable, then back to {spell:2458}."] = "Wechselt für {spell:7384} in {spell:2457}, sobald es nutzbar wird, und danach zurück in {spell:2458}."
L["{spell:78} Threshold"] = "{spell:78}-Schwelle"
L["{spell:78} is queued once your rage is at or above this."] = "{spell:78} wird für den nächsten Schlag vorgemerkt, sobald deine Wut diesen Wert erreicht oder übersteigt."
L["{spell:78} Threshold (Cooldowns Away)"] = "{spell:78}-Schwelle (CDs laufen)"
L["While neither {spell:23881} nor {spell:1680} is ready within one GCD, {spell:78} is queued once your rage is above this."] = "Solange die Fähigkeiten {spell:23881} und {spell:1680} nicht innerhalb einer globalen Abklingzeit bereit sind, wird {spell:78} für den nächsten Schlag vorgemerkt, sobald deine Wut diesen Wert übersteigt."
L["{spell:845} Threshold"] = "{spell:845}-Schwelle"
L["With more than one enemy, {spell:845} is queued once your rage is at or above this."] = "Bei mehr als einem Gegner wird {spell:845} für den nächsten Schlag vorgemerkt, sobald deine Wut diesen Wert erreicht oder übersteigt."
L["Use {spell:1719}"] = "{spell:1719} verwenden"
L["Recommends {spell:1719} when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it. Only with Stance Dance on."] = "Empfiehlt {spell:1719}, wenn noch ein weiterer Einsatz in den Kampf passt oder der Kampf gleich endet, und legt deine Volks- und Schmuckstück-Abklingzeiten darauf. Nur mit Haltungstanz."
L["Stance Dance"] = "Haltungstanz"
L["Fights from {spell:2457}. On: leaves {spell:2458} at once for {spell:7384} or {spell:772}, and lets {spell:1719} swap to {spell:2458}. Off: goes back to {spell:2457} only when nothing else is ready."] = "Kämpft in {spell:2457}. An: verlässt {spell:2458} sofort für {spell:7384} oder {spell:772} und lässt {spell:1719} in {spell:2458} wechseln. Aus: wechselt erst zurück in {spell:2457}, wenn nichts anderes bereit ist."
L["Recommends {spell:1719} when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it."] = "Empfiehlt {spell:1719}, wenn noch ein weiterer Einsatz in den Kampf passt oder der Kampf gleich endet, und legt deine Volks- und Schmuckstück-Abklingzeiten darauf."
L["{spell:5308} Swap"] = "{spell:5308}-Wechsel"
L["Below 20% target health, swaps to {spell:2458} for {spell:5308}. Off: stays in {spell:71}."] = "Wechselt unter 20 % Zielgesundheit für {spell:5308} in {spell:2458}. Aus: bleibt in {spell:71}."
L["Recommends {spell:1719} below 20% target health, in {spell:2458} (turn on {spell:5308} Swap)."] = "Empfiehlt {spell:1719} unter 20 % Zielgesundheit, in {spell:2458} (schalte {spell:5308}-Wechsel ein)."
L["{spell:772} Weave"] = "{spell:772} einflechten"
L["Swaps to {spell:2457} to keep {spell:772} on a single target outside {spell:5308} range, then back to {spell:2458}."] = "Wechselt in {spell:2457}, um {spell:772} auf einem einzelnen Ziel außerhalb der {spell:5308}-Reichweite zu halten, dann zurück in {spell:2458}."
L["Maintain {spell:1160}"] = "{spell:1160} auf dem Ziel"
L["Keep {spell:1160} on the target, as a raid tank does. Off: the priority never shows it."] = "Hält den Effekt {spell:1160} auf dem Ziel, wie es ein Raid-Tank tut. Aus: Die Priorität zeigt ihn nie."
L["Maintain {spell:6343}"] = "{spell:6343} halten"
L["Keep {spell:6343}'s slow on the target, recasting it only when it is missing (that includes the levels before {spell:12294}). Off: the priority never shows {spell:6343}."] = "Hält die Verlangsamung von {spell:6343} auf dem Ziel und wirkt ihn nur neu, wenn sie fehlt (auch auf den Stufen, bevor {spell:12294} verfügbar ist). Aus: Die Priorität zeigt {spell:6343} nie."
L["Protection (wowsims.com)"] = "Schutz (wowsims.com)"
L["Fury (wowsims.com)"] = "Furor (wowsims.com)"
L["Arms (wowsims.com)"] = "Waffen (wowsims.com)"
L["Fury 2H (wowsims.com)"] = "Furor Zweihand (wowsims.com)"
