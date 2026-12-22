-- Locales/deDE.lua
-- German (deDE) translation of Hekili Forever (Hekili_Shared). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Shared", "deDE")
if not L then
    return
end

-- Hekili_Shared/Shared/Auras.lua
L["%s Locked Out"] = "Gesperrt: %s"
L["Yes while an interrupt keeps you from casting spells of this school; no when the game hides it in combat."] = "Ja, solange dich eine Unterbrechung am Wirken von Zaubern dieser Schule hindert; nein, wenn das Spiel es im Kampf verbirgt."
L["Interrupted"] = "Unterbrochen"
L["Your spells of this school are locked out: %s"] = "Deine Zauber dieser Schule sind gesperrt: %s"
L["Your spells of this school are not locked out: %s"] = "Deine Zauber dieser Schule sind nicht gesperrt: %s"

-- Hekili_Shared/Shared/Consumables.lua
L["Class Has Mana"] = "Klasse hat Mana"
L["Yes when your class uses mana."] = "Ja, wenn deine Klasse Mana nutzt."
L["Resources"] = "Ressourcen"
L["Your class uses mana"] = "Deine Klasse nutzt Mana"
L["Your class does not use mana"] = "Deine Klasse nutzt kein Mana"
L["Healthstone"] = "Gesundheitsstein"
L["Healing Potion"] = "Heiltrank"

-- Hekili_Shared/Shared/Items.lua
L["Defensive Item Threshold"] = "Schwelle für Defensivgegenstände"
L["Recommend a defensive on-use item you wear (a trinket or other gear) in the Defensives display when your health falls below this percent. Hekili reads your health in whole percents, and only while the game shows it in combat."] = "Empfiehlt einen getragenen defensiven Gegenstand mit Benutzen-Effekt (Schmuck oder andere Ausrüstung) in der Defensive-Anzeige, wenn deine Gesundheit unter diesen Prozentwert fällt. Hekili liest deine Gesundheit in ganzen Prozent, und nur, solange das Spiel sie im Kampf zeigt."
