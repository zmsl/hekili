-- Locales/itIT.lua
-- Italian (itIT) translation of Hekili Forever (Hekili_Hunter). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Hunter", "itIT")
if not L then
    return
end

-- Hekili_Hunter/Hunter.lua
L["Beast Mastery"] = "Affinità Animale"
L["Marksmanship"] = "Precisione di Tiro"
L["Survival"] = "Sopravvivenza"
L["Opener"] = "Apertura"
L["How the priority starts the fight."] = "Come la priorità inizia il combattimento."
L["Rotation"] = "Rotazione"
L["Which shots the priority recommends."] = "Quali tiri raccomanda la priorità."
L["Use Multi-Shot"] = "Usa Multi-Shot"
L["Recommends Multi-Shot in the rotation."] = "Raccomanda Multi-Shot nella rotazione."
L["Use Aimed Shot"] = "Usa Aimed Shot"
L["Recommends Aimed Shot in the rotation."] = "Raccomanda Aimed Shot nella rotazione."
L["Use Sniper Shot"] = "Usa Sniper Shot"
L["Recommends Sniper Shot before the pull and in the rotation."] = "Raccomanda Sniper Shot prima del pull e nella rotazione."
L["Use Summon Hawk"] = "Usa Summon Hawk"
L["Recommends Summon Hawk in the rotation."] = "Raccomanda Summon Hawk nella rotazione."
L["Use Arcane Shot"] = "Usa Arcane Shot"
L["Recommends Arcane Shot in the rotation."] = "Raccomanda Arcane Shot nella rotazione."
L["Rapid Fire at the Pull"] = "Rapid Fire all'inizio"
L["Opens the fight with Rapid Fire; off, Rapid Fire waits 5 seconds into the fight."] = "Apre il combattimento con Rapid Fire; disattivato, Rapid Fire attende 5 secondi di combattimento."
L["Survival (wowsims.com)"] = "Sopravvivenza (wowsims.com)"
L["Beast Mastery Turret (wowsims.com)"] = "Affinità Animale in torretta (wowsims.com)"
L["Marksmanship Turret (wowsims.com)"] = "Precisione di Tiro in torretta (wowsims.com)"
L["Survival Turret (wowsims.com)"] = "Sopravvivenza in torretta (wowsims.com)"
L["Survival Melee (wowsims.com)"] = "Sopravvivenza in mischia (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Rapid Fire at the pull"] = "Rapid Fire all'inizio"
