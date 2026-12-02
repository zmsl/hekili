-- Locales/deDE.lua
-- German (deDE) translation of Hekili Forever (Hekili_Druid). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Druid", "deDE")
if not L then
    return
end

-- Hekili_Druid/Druid.lua
L["Balance"] = "Gleichgewicht"
L["Feral"] = "Wildheit"
L["Guardian"] = "Wächter"
L["Restoration"] = "Wiederherstellung"
L["Always Behind"] = "Immer hinter dem Ziel"
L["Hekili assumes you are always behind the target. Below 2 ranks of {spell:16966}, {spell:1082} is still preferred unless {spell:16870} makes {spell:5221} free."] = "Hekili geht davon aus, dass du immer hinter dem Ziel stehst. Unter 2 Rängen des Talents {spell:16966} wird weiter {spell:1082} bevorzugt, außer {spell:16870} macht {spell:5221} kostenlos."
L["Target"] = "Ziel"
L["What the game does not tell Hekili about your target."] = "Was das Spiel Hekili über dein Ziel nicht mitteilt."
L["Bleed-Immune Target"] = "Blutungsimmunes Ziel"
L["Hekili treats your target as immune to bleeds: no {spell:1079}, {spell:1822} or {spell:1328617}, and {spell:1328618} or {spell:779} instead. The game does not tell Hekili; turn it on for such a target, or in a macro: /hek set spec bleed_immune on."] = "Hekili behandelt dein Ziel als immun gegen Blutungen: Die Fähigkeiten {spell:1079}, {spell:1822} und {spell:1328617} entfallen, stattdessen kommt {spell:1328618} oder {spell:779}. Das Spiel teilt das Hekili nicht mit; schalte es für ein solches Ziel ein, oder per Makro: /hek set spec bleed_immune on."
L["Maintain {spell:99}"] = "{spell:99} halten"
L["Keep {spell:99} on the target, as a raid tank does, and recast it only when it is missing (that includes the levels before {spell:1328617}). Off: the priority never shows it, and {spell:417141} no longer waits for it."] = "Hält {spell:99} auf dem Ziel, wie es ein Raid-Tank tut, und wirkt es nur neu, wenn es fehlt (auch auf den Stufen vor {spell:1328617}). Aus: Die Priorität zeigt es nie, und {spell:417141} wartet nicht mehr darauf."
L["{spell:5487} (Guardian)"] = "{spell:5487} (Wächter)"
L["These settings come from the Guardian priority. They apply only while you are in {spell:5487}."] = "Diese Einstellungen stammen aus der Priorität „Wächter“. Sie gelten nur, solange du in {spell:5487} bist."
L["{spell:1328618} Energy"] = "{spell:1328618} Energie"
L["Energy pooled before a {spell:1328618}."] = "Energie, die gesammelt wird, bevor {spell:1328618} eingesetzt wird."
L["{spell:1328618} Timing"] = "{spell:1328618} Zeitpunkt"
L["The combo points and {spell:1079} time a {spell:1328618} needs."] = "Die Combopunkte und die {spell:1079}-Dauer, die {spell:1328618} braucht."
L["Builders and pooling"] = "Aufbauer und Sammeln"
L["When a builder that costs energy is used or energy is pooled."] = "Wann ein Aufbauangriff, der Energie kostet, genutzt oder Energie gesammelt wird."
L["{spell:768} (Feral)"] = "{spell:768} (Wildheit)"
L["These settings come from the Feral priority. They apply only while you are in {spell:768}."] = "Diese Einstellungen stammen aus der Priorität „Wildheit“. Sie gelten nur, solange du in {spell:768} bist."
L["Energy cooldowns"] = "Energie-Abklingzeiten"
L["The energy below which {spell:1322605} is used."] = "Die Energie, unter der {spell:1322605} genutzt wird."
L["Rage"] = "Wut"
L["Rage kept before a rage spender."] = "Wut, die vor einer Wutfähigkeit behalten wird."
L["When {spell:1079} is applied and refreshed."] = "Wann {spell:1079} angewendet und erneuert wird."
L["Short fights"] = "Kurze Kämpfe"
L["The {spell:1082} and {spell:1328618} window for fights that end soon."] = "Das Fenster für die Fähigkeiten {spell:1082} und {spell:1328618} in Kämpfen, die bald enden."
L["{spell:1079} Combo Points"] = "{spell:1079} Combopunkte"
L["The combo points {spell:1079} is applied with."] = "Die Combopunkte, mit denen {spell:1079} angewendet wird."
L["Preferred {spell:1079} Combo Points"] = "Bevorzugte {spell:1079}-Combopunkte"
L["The combo points {spell:1079} waits for while one more builder still leaves energy for it, unless you have 2 points in {spell:16958} without {spell:1322605}."] = "Die Combopunkte, auf die {spell:1079} wartet, solange ein weiterer Aufbauer noch Energie dafür übrig lässt, außer mit 2 Punkten in {spell:16958} ohne {spell:1322605}."
L["{spell:1079} Minimum Time to Die"] = "{spell:1079} Mindestlebenszeit"
L["No new {spell:1079} once the target has less than this left to live; below it, the fight-end {spell:1328618} is used instead."] = "{spell:1079} wird nicht mehr neu angewendet, sobald das Ziel weniger als so lange zu leben hat; darunter wird stattdessen {spell:1328618} zum Kampfende genutzt."
L["{spell:1328618} Minimum Combo Points"] = "{spell:1328618} Mindest-Combopunkte"
L["The combo points {spell:1328618} needs without {spell:16958}."] = "Die Combopunkte, die {spell:1328618} ohne {spell:16958} braucht."
L["{spell:1328618} Combo Points (Frenzy)"] = "{spell:1328618} Combopunkte (Raserei)"
L["The combo points {spell:1328618} needs with {spell:16958}."] = "Die Combopunkte, die {spell:1328618} mit {spell:16958} braucht."
L["{spell:1328618} Minimum {spell:1079} Time"] = "{spell:1328618} Mindestzeit {spell:1079}"
L["The time {spell:1079} must have left on the target before a {spell:1328618}, without {spell:16958}."] = "Die Zeit, die {spell:1079} auf dem Ziel noch haben muss, bevor {spell:1328618} eingesetzt wird, ohne {spell:16958}."
L["{spell:1328618} {spell:1079} Time (Frenzy)"] = "{spell:1328618} Zeit {spell:1079} (Raserei)"
L["The time {spell:1079} must have left on the target before a {spell:1328618}, with {spell:16958}."] = "Die Zeit, die {spell:1079} auf dem Ziel noch haben muss, bevor {spell:1328618} eingesetzt wird, mit {spell:16958}."
L["{spell:1328618} Fight-End Combo Points"] = "{spell:1328618} Combopunkte bei Kampfende"
L["The combo points of the last {spell:1328618} before the target dies."] = "Die Combopunkte für den letzten Einsatz der Fähigkeit {spell:1328618}, bevor das Ziel stirbt."
L["The energy pooled before a {spell:1328618}."] = "Die Energie, die gesammelt wird, bevor {spell:1328618} eingesetzt wird."
L["{spell:1328618} Reduced Energy"] = "{spell:1328618} reduzierte Energie"
L["The lower energy pooled before a {spell:1328618} at 5 combo points."] = "Die geringere Energie, die bei 5 Combopunkten gesammelt wird, bevor {spell:1328618} eingesetzt wird."
L["{spell:1328618} {spell:16870} Energy"] = "{spell:1328618} Energie mit {spell:16870}"
L["The energy pooled before a {spell:1328618} while {spell:16870} is up."] = "Die Energie, die gesammelt wird, bevor {spell:1328618} eingesetzt wird, während {spell:16870} aktiv ist."
L["Builder Energy"] = "Aufbauer-Energie"
L["The energy at which a builder that costs energy is used once combo points are pooled."] = "Die Energie, ab der ein Aufbauer, der Energie kostet, genutzt wird, sobald Combopunkte gesammelt werden."
L["Pooling Combo Points"] = "Sammel-Combopunkte"
L["Below these combo points a builder is used whatever your energy; from them on it waits for the builder energy."] = "Unter diesen Combopunkten wird ein Aufbauer unabhängig von deiner Energie genutzt; ab ihnen wartet er auf die Aufbauer-Energie."
L["Minimum {spell:1079} Time"] = "Mindestzeit {spell:1079}"
L["In a short fight with {spell:1082}, the time {spell:1079} must have left on the target before a {spell:1328618}."] = "In einem kurzen Kampf mit {spell:1082} die Zeit, die {spell:1079} auf dem Ziel noch haben muss, bevor {spell:1328618} eingesetzt wird."
L["Length Limit"] = "Längengrenze"
L["A fight this long or shorter counts as a short fight."] = "Ein Kampf dieser Länge oder kürzer gilt als kurzer Kampf."
L["{spell:1322605} Energy"] = "{spell:1322605} Energie"
L["{spell:1322605} is used at or below this energy."] = "{spell:1322605} wird bei dieser Energie oder darunter genutzt."
L["Short Fight {spell:1079} Time"] = "{spell:1079}-Zeit (kurzer Kampf)"
L["Short Fight Length"] = "Länge eines kurzen Kampfes"
L["Feral (wowsims.com)"] = "Wildheit (wowsims.com)"
L["Balance (wowsims.com)"] = "Gleichgewicht (wowsims.com)"
L["Guardian (wowsims.com)"] = "Wächter (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Builder energy"] = "Aufbauer-Energie"
L["Pooling combo points"] = "Sammel-Combopunkte"
L["Pooling combo points with 2 points in {spell:16958}"] = "Sammel-Combopunkte mit 2 Punkten in {spell:16958}"
L["Short fight length"] = "Länge eines kurzen Kampfs"
L["When a paid builder is used or energy is pooled."] = "Wann ein Aufbauer, der Energie kostet, genutzt oder Energie gesammelt wird."
