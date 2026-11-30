-- Locales/deDE.lua
-- German (deDE) translation of Hekili Forever (Hekili_Paladin). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Paladin", "deDE")
if not L then
    return
end

-- Hekili_Paladin/Paladin.lua
L["Holy"] = "Heilig"
L["Protection"] = "Schutz"
L["Retribution"] = "Vergeltung"
L["Before the pull"] = "Vor dem Pull"
L["What the priority casts before the fight starts."] = "Was die Priorität vor Kampfbeginn wirkt."
L["Rotation"] = "Rotation"
L["When the priority recommends its cooldowns."] = "Wann die Priorität ihre Abklingzeiten empfiehlt."
L["Seals"] = "Siegel"
L["Which seals the priority keeps up."] = "Welche Siegel die Priorität aufrechterhält."
L["Delay Major Cooldowns"] = "Große Abklingzeiten verzögern"
L["Holds your major cooldowns until this many seconds into the fight."] = "Hält deine großen Abklingzeiten zurück, bis so viele Sekunden des Kampfes vergangen sind."
L["seconds"] = "Sekunden"
L["Assigned Judgement"] = "Zugewiesenes Richturteil"
L["The judgement your raid assigned you: its seal is cast before the pull and judged on your way in, then you switch to your own seals. None: you open with your own seal."] = "Das Richturteil, das dir dein Schlachtzug zugewiesen hat: Sein Siegel wird vor dem Pull gewirkt und auf dem Weg zum Ziel verurteilt, danach wechselst du zu deinen eigenen Siegeln. Keines: Du eröffnest mit deinem eigenen Siegel."
L["None"] = "Keines"
L["Seal of the Crusader"] = "Siegel des Kreuzfahrers"
L["Seal of Light"] = "Siegel des Lichts"
L["Seal of Wisdom"] = "Siegel der Weisheit"
L["Assigned Aura"] = "Zugewiesene Aura"
L["The aura you turn on before the pull."] = "Die Aura, die du vor dem Pull einschaltest."
L["Retribution Aura"] = "Aura der Vergeltung"
L["Devotion Aura"] = "Aura der Hingabe"
L["Concentration Aura"] = "Aura der Konzentration"
L["Fire Resistance Aura"] = "Aura des Feuerwiderstands"
L["Frost Resistance Aura"] = "Aura des Frostwiderstands"
L["Shadow Resistance Aura"] = "Aura des Schattenwiderstands"
L["Seal"] = "Siegel"
L["Which seal you keep up. Both: as your talents favour, twisted with Unsealed Wrath, otherwise Seal of Command (Holy Shock keeps Seal of Righteousness). With Unsealed Wrath, Retribution twists both whichever you pick."] = "Welches Siegel du aufrechterhältst. Beide: wie deine Talente es vorgeben, mit Entfesseltem Zorn gewechselt, sonst Siegel des Befehls (Heiliger Schock behält Siegel der Rechtschaffenheit). Mit Entfesseltem Zorn wechselt Vergeltung beide, egal welches du wählst."
L["Seal of Command"] = "Siegel des Befehls"
L["Seal of Righteousness"] = "Siegel der Rechtschaffenheit"
L["Both"] = "Beide"
L["Retribution (wowsims.com)"] = "Vergeltung (wowsims.com)"
L["Protection (wowsims.com)"] = "Schutz (wowsims.com)"
L["Holy Shock (wowsims.com)"] = "Heiliger Schock (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Delay major cooldowns"] = "Große Abklingzeiten verzögern"
L["Assigned judgement"] = "Zugewiesenes Richturteil"
L["Aura"] = "Aura"
