-- Locales/frFR.lua
-- French (frFR) translation of Hekili Forever (Hekili_Paladin). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Paladin", "frFR")
if not L then
    return
end

-- Hekili_Paladin/Paladin.lua
L["Holy"] = "Sacré"
L["Protection"] = "Protection"
L["Retribution"] = "Vindicte"
L["Before the pull"] = "Avant le pull"
L["What the priority casts before the fight starts."] = "Ce que la priorité lance avant le début du combat."
L["Rotation"] = "Rotation"
L["When the priority recommends its cooldowns."] = "Quand la priorité recommande ses temps de recharge."
L["Seals"] = "Sceaux"
L["Which seals the priority keeps up."] = "Les sceaux que la priorité maintient."
L["Delay Major Cooldowns"] = "Retarder les gros temps de recharge"
L["Holds your major cooldowns until this many seconds into the fight."] = "Retient tes gros temps de recharge jusqu'à ce nombre de secondes de combat."
L["seconds"] = "secondes"
L["Assigned Judgement"] = "Jugement assigné"
L["The judgement your raid assigned you: its seal is cast before the pull and judged on your way in, then you switch to your own seals. None: you open with your own seal."] = "Le jugement que ton raid t'a assigné : son sceau est lancé avant le pull et jugé en approchant, puis tu passes à tes propres sceaux. Aucun : tu ouvres avec ton propre sceau."
L["None"] = "Aucun"
L["Seal of the Crusader"] = "Sceau du Croisé"
L["Seal of Light"] = "Sceau de lumière"
L["Seal of Wisdom"] = "Sceau de sagesse"
L["Assigned Aura"] = "Aura assignée"
L["The aura you turn on before the pull."] = "L'aura que tu actives avant le pull."
L["Retribution Aura"] = "Aura de vindicte"
L["Devotion Aura"] = "Aura de dévotion"
L["Concentration Aura"] = "Aura de concentration"
L["Fire Resistance Aura"] = "Aura de résistance au Feu"
L["Frost Resistance Aura"] = "Aura de résistance au Givre"
L["Shadow Resistance Aura"] = "Aura de résistance à l'Ombre"
L["Seal"] = "Sceau"
L["Which seal you keep up. Both: as your talents favour, twisted with Unsealed Wrath, otherwise Seal of Command (Holy Shock keeps Seal of Righteousness). With Unsealed Wrath, Retribution twists both whichever you pick."] = "Le sceau que tu maintiens. Les deux : selon tes talents, alternés avec Courroux descellé, sinon Sceau d'autorité (Horion sacré garde Sceau de piété). Avec Courroux descellé, Vindicte alterne les deux quel que soit ton choix."
L["Seal of Command"] = "Sceau d'autorité"
L["Seal of Righteousness"] = "Sceau de piété"
L["Both"] = "Les deux"
L["Retribution (wowsims.com)"] = "Vindicte (wowsims.com)"
L["Protection (wowsims.com)"] = "Protection (wowsims.com)"
L["Holy Shock (wowsims.com)"] = "Horion sacré (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Delay major cooldowns"] = "Retarder les gros temps de recharge"
L["Assigned judgement"] = "Jugement assigné"
L["Aura"] = "Aura"
