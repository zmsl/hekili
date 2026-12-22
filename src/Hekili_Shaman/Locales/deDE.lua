-- Locales/deDE.lua
-- German (deDE) translation of Hekili Forever (Hekili_Shaman). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Shaman", "deDE")
if not L then
    return
end

-- Hekili_Shaman/Shaman.lua
L["Elemental"] = "Elementar"
L["Enhancement"] = "Verstärkung"
L["Restoration"] = "Wiederherstellung"
L["Rank Being Cast"] = "Gewirkter Rang"
L["The spell ID of the cast whose cost is being worked out; 0 in the forecast. Class modules use it, not priorities."] = "Die Zauber-ID des Zaubers, dessen Kosten berechnet werden; 0 in der Vorausschau. Für Klassenmodule, nicht für Prioritäten."
L["Casting"] = "Wirkt"
L["Time to Main Hand Swing"] = "Zeit bis zum Waffenhandschlag"
L["The time until your main hand swings again."] = "Die Zeit bis zum nächsten Schlag deiner Waffenhand."
L["Weapon Swings"] = "Waffenschläge"
L["Time to Off Hand Swing"] = "Zeit bis zum Schildhandschlag"
L["The time until your off hand swings again; 3600 with no weapon there."] = "Die Zeit bis zum nächsten Schlag deiner Schildhand; 3600 ohne Waffe darin."
L["Rotation"] = "Rotation"
L["Which abilities the priority recommends."] = "Welche Fähigkeiten die Priorität empfiehlt."
L["Shield"] = "Schild"
L["The shield you put up before the pull. {spell:324} is also kept up in combat; {spell:408510} only with {spell:408510} Refresh. {spell:408510} falls back to {spell:324} while it is not known. None: the priority never recommends a shield."] = "Der Schild, den du vor dem Pull wirkst. {spell:324} wird auch im Kampf aufrechterhalten, {spell:408510} nur mit {spell:408510}-Erneuerung. Solange du {spell:408510} nicht kennst, empfiehlt die Priorität stattdessen {spell:324}. Keine: Die Priorität empfiehlt nie einen Schild."
L["None"] = "Keine"
L["{spell:408510} Refresh"] = "{spell:408510}-Erneuerung"
L["Recasts {spell:408510} in combat once it is gone, while your mana is under {spell:408510} Refresh Threshold. Off: only before the pull."] = "Wirkt {spell:408510} im Kampf erneut, sobald er verbraucht ist, solange dein Mana unter der {spell:408510}-Erneuerungsschwelle liegt. Aus: nur vor dem Pull."
L["{spell:408510} Refresh Threshold"] = "{spell:408510}-Erneuerungsschwelle"
L["With {spell:408510} Refresh on, {spell:408510} is recast in combat while your mana is under this share of your maximum."] = "Mit aktiver {spell:408510}-Erneuerung wird {spell:408510} im Kampf erneut gewirkt, solange dein Mana unter diesem Anteil deines Maximums liegt."
L["Elemental (wowsims.com)"] = "Elementar (wowsims.com)"
L["Enhancement (wowsims.com)"] = "Verstärkung (wowsims.com)"
