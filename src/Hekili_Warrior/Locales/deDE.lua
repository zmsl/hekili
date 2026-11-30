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
L["Rotation"] = "Rotation"
L["Which abilities the priority recommends."] = "Welche Fähigkeiten die Priorität empfiehlt."
L["Sunder Armor"] = "Rüstung zerreißen"
L["None: never uses Sunder Armor. Help: stacks Sunder Armor to 5 on a single target. Maintain: also refreshes it before it runs out."] = "Keine: nutzt Rüstung zerreißen nie. Helfen: stapelt Rüstung zerreißen auf einem einzelnen Ziel auf 5. Aufrechterhalten: erneuert es außerdem, bevor es ausläuft."
L["None"] = "Keine"
L["Help"] = "Helfen"
L["Maintain"] = "Aufrechterhalten"
L["Overpower Weaving"] = "Überwältigen einflechten"
L["Swaps to Battle Stance for Overpower when it becomes usable, then back to Berserker Stance."] = "Wechselt für Überwältigen in die Kampfhaltung, sobald es nutzbar wird, und danach zurück in die Berserkerhaltung."
L["Use Recklessness"] = "Tollkühnheit verwenden"
L["Recommends Recklessness when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it. Only with Stance Dance on."] = "Empfiehlt Tollkühnheit, wenn noch ein weiterer Einsatz in den Kampf passt oder der Kampf gleich endet, und legt deine Volks- und Schmuckstück-Abklingzeiten darauf. Nur mit Haltungstanz."
L["Stance Dance"] = "Haltungstanz"
L["Fights from Berserker Stance and swaps to Battle Stance for Overpower and Rend. Off: stays in Battle Stance and swaps to Berserker Stance only for Whirlwind on two or more targets."] = "Kämpft aus der Berserkerhaltung und wechselt für Überwältigen und Verwunden in die Kampfhaltung. Aus: bleibt in der Kampfhaltung und wechselt nur für Wirbelwind bei zwei oder mehr Zielen in die Berserkerhaltung."
L["Recommends Recklessness when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it."] = "Empfiehlt Tollkühnheit, wenn noch ein weiterer Einsatz in den Kampf passt oder der Kampf gleich endet, und legt deine Volks- und Schmuckstück-Abklingzeiten darauf."
L["Rend Weave"] = "Verwunden einflechten"
L["Swaps to Battle Stance to keep Rend on a single target outside execute range, then back to Berserker Stance."] = "Wechselt in die Kampfhaltung, um Verwunden auf einem einzelnen Ziel außerhalb des Hinrichtungsbereichs zu halten, dann zurück in die Berserkerhaltung."
L["Maintain Demoralizing Shout"] = "Demoralisierungsruf halten"
L["Keep Demoralizing Shout on the target, as a raid tank does. Off: the priority never shows it."] = "Hält Demoralisierungsruf auf dem Ziel, wie es ein Raid-Tank tut. Aus: Die Priorität zeigt ihn nie."
L["Maintain Thunder Clap"] = "Donnerknall halten"
L["Keep Thunder Clap's slow on the target, recasting it only when it is missing (that includes the levels before Mortal Strike). Off: the priority never shows Thunder Clap."] = "Hält die Verlangsamung von Donnerknall auf dem Ziel und wirkt ihn nur neu, wenn sie fehlt (auch auf den Stufen vor Tödlicher Stoß). Aus: Die Priorität zeigt Donnerknall nie."
L["Protection (wowsims.com)"] = "Schutz (wowsims.com)"
L["Fury (wowsims.com)"] = "Furor (wowsims.com)"
L["Arms (wowsims.com)"] = "Waffen (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Recommends Recklessness when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it. Arms uses it only with Stance Dance on."] = "Empfiehlt Tollkühnheit, wenn noch ein weiterer Einsatz in den Kampf passt oder der Kampf gleich endet, und legt deine Volks- und Schmuckstück-Abklingzeiten darauf. Waffen nutzt sie nur mit Haltungstanz."
