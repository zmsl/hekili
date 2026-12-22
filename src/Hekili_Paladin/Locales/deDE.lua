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
L["Any Seal Is Up"] = "Ein Siegel ist aktiv"
L["Yes while one of your seals is up."] = "Ja, solange eines deiner Siegel aktiv ist."
L["Seals"] = "Siegel"
L["One of your seals is up"] = "Eines deiner Siegel ist aktiv"
L["None of your seals is up"] = "Keines deiner Siegel ist aktiv"
L["Time to Main Hand Swing"] = "Zeit bis zum Waffenhandschlag"
L["The time until your main hand swings again."] = "Die Zeit bis zum nächsten Schlag deiner Waffenhand."
L["Weapon Swings"] = "Waffenschläge"
L["Before the pull"] = "Vor dem Pull"
L["What the priority casts before the fight starts."] = "Was die Priorität vor Kampfbeginn wirkt."
L["Rotation"] = "Rotation"
L["When the priority recommends its cooldowns."] = "Wann die Priorität ihre Abklingzeiten empfiehlt."
L["Which seals the priority keeps up."] = "Welche Siegel die Priorität aufrechterhält."
L["Delay Major Cooldowns"] = "Große Abklingzeiten verzögern"
L["Holds your major cooldowns until this many seconds into the fight."] = "Hält deine großen Abklingzeiten zurück, bis so viele Sekunden des Kampfes vergangen sind."
L["Assigned {spell:20271}"] = "{spell:20271}-Zuweisung"
L["The {spell:20271} your raid assigned you: its seal is cast before the pull and judged on your way in, then you switch to your own seals. None: you open with your own seal."] = "Der Zauber {spell:20271}, den dir dein Schlachtzug zugewiesen hat: Sein Siegel wird vor dem Pull gewirkt und auf dem Weg zum Ziel verurteilt, danach wechselst du zu deinen eigenen Siegeln. Keines: Du eröffnest mit deinem eigenen Siegel."
L["None"] = "Keines"
L["Assigned Aura"] = "Zugewiesene Aura"
L["The aura you turn on before the pull."] = "Die Aura, die du vor dem Pull einschaltest."
L["Seal"] = "Siegel"
L["Which seal you keep up. Both: as your talents favour, twisted with {spell:1310735}, otherwise {spell:20375} ({spell:1311606} keeps {spell:20154}). With {spell:1310735}, Retribution twists both whichever you pick."] = "Welches Siegel du aufrechterhältst. Beide: wie deine Talente es vorgeben, mit dem Talent {spell:1310735} gewechselt, sonst {spell:20375} ({spell:1311606} behält {spell:20154}). Mit dem Talent {spell:1310735} wechselt Vergeltung beide, egal welches du wählst."
L["Both"] = "Beide"
L["Retribution (wowsims.com)"] = "Vergeltung (wowsims.com)"
L["Protection (wowsims.com)"] = "Schutz (wowsims.com)"
L["Holy Shock (wowsims.com)"] = "{spell:1311606} (wowsims.com)"
L["Retribution Seal of Fury (wowsims.com)"] = "Vergeltung {spell:1311649} (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Delay major cooldowns"] = "Große Abklingzeiten verzögern"
L["Assigned judgement"] = "Zugewiesenes Richturteil"
L["Aura"] = "Aura"
