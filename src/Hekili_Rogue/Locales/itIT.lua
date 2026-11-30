-- Locales/itIT.lua
-- Italian (itIT) translation of Hekili Forever (Hekili_Rogue). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Rogue", "itIT")
if not L then
    return
end

-- Hekili_Rogue/Rogue.lua
-- L["Assassination"] = ""
L["Combat"] = "Combattimento"
-- L["Subtlety"] = ""
L["Rotation"] = "Rotazione"
L["Which abilities the priority recommends."] = "Quali abilità raccomanda la priorità."
L["Use Backstab"] = "Usa Pugnalata alle Spalle"
L["Builds combo points with Backstab, keeps Hemorrhage on the target and spends 4 combo points on Eviscerate, for a dagger in your main hand."] = "Accumula punti combo con Pugnalata alle Spalle, mantiene Emorragia sul bersaglio e spende 4 punti combo in Sventramento, per un pugnale nella mano primaria."
L["Use Expose Armor"] = "Usa Esponi Armatura"
L["Keeps Expose Armor on the target and holds your other finishers while it needs refreshing, for when your raid assigns it to you."] = "Mantiene Esponi Armatura sul bersaglio e trattiene le altre mosse finali finché va rinnovata, per quando la tua incursione te la assegna."
L["Start in Stealth"] = "Inizia in Furtività"
L["Recommends Stealth before the pull."] = "Raccomanda Furtività prima del pull."
L["Use Ambush Opener"] = "Apri con Imboscata"
L["Opens the fight with Ambush from Stealth, and uses Vanish to set up another Ambush."] = "Apre il combattimento con Imboscata dalla Furtività e usa Sparizione per preparare un'altra Imboscata."
L["Use Vanish for Damage"] = "Usa Sparizione per i danni"
L["Recommends Vanish during the fight for its damage."] = "Raccomanda Sparizione durante il combattimento per i suoi danni."
L["Prioritise Slice and Dice"] = "Dai priorità a Taglia e Affetta"
L["Refreshes Slice and Dice before your damage finishers."] = "Rinnova Taglia e Affetta prima delle mosse finali di danno."
-- L["Combat (wowsims.com)"] = ""
-- L["Assassination (wowsims.com)"] = ""
-- L["Subtlety (wowsims.com)"] = ""
