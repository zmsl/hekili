-- Locales/itIT.lua
-- Italian (itIT) translation of Hekili Forever (Hekili_Shaman). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Shaman", "itIT")
if not L then
    return
end

-- Hekili_Shaman/Shaman.lua
L["Elemental"] = "Elementale"
L["Enhancement"] = "Potenziamento"
L["Restoration"] = "Rigenerazione"
L["Rank Being Cast"] = "Grado in lancio"
L["The spell ID of the cast whose cost is being worked out; 0 in the forecast. Class modules use it, not priorities."] = "L'ID dell'incantesimo di cui si calcola il costo; 0 nella previsione. Lo usano i moduli di classe, non le priorità."
L["Casting"] = "In lancio"
L["Time to Main Hand Swing"] = "Tempo al colpo della mano primaria"
L["The time until your main hand swings again."] = "Il tempo che manca al prossimo colpo della tua mano primaria."
L["Weapon Swings"] = "Colpi dell'arma"
L["Time to Off Hand Swing"] = "Tempo al colpo della mano secondaria"
L["The time until your off hand swings again; 3600 with no weapon there."] = "Il tempo che manca al prossimo colpo della tua mano secondaria; 3600 senza un'arma in quella mano."
L["Rotation"] = "Rotazione"
L["Which abilities the priority recommends."] = "Quali abilità raccomanda la priorità."
L["Shield"] = "Scudo"
L["The shield you put up before the pull. {spell:324} is also kept up in combat; {spell:408510} only with {spell:408510} Refresh. {spell:408510} falls back to {spell:324} while it is not known. None: the priority never recommends a shield."] = "Lo scudo che attivi prima del pull. {spell:324} viene mantenuto anche in combattimento; {spell:408510} solo con Rinnovo di {spell:408510}. Finché non conosci {spell:408510}, la priorità raccomanda invece {spell:324}. Nessuno: la priorità non raccomanda mai uno scudo."
L["None"] = "Nessuno"
L["{spell:408510} Refresh"] = "Rinnovo di {spell:408510}"
L["Recasts {spell:408510} in combat once it is gone, while your mana is under {spell:408510} Refresh Threshold. Off: only before the pull."] = "Rilancia {spell:408510} in combattimento quando svanisce, finché il tuo mana è sotto la Soglia di rinnovo di {spell:408510}. Disattivato: solo prima del pull."
L["{spell:408510} Refresh Threshold"] = "Soglia di rinnovo di {spell:408510}"
L["With {spell:408510} Refresh on, {spell:408510} is recast in combat while your mana is under this share of your maximum."] = "Con Rinnovo di {spell:408510} attivo, {spell:408510} viene rilanciato in combattimento finché il tuo mana è sotto questa quota del massimo."
L["Elemental (wowsims.com)"] = "Elementale (wowsims.com)"
L["Enhancement (wowsims.com)"] = "Potenziamento (wowsims.com)"
