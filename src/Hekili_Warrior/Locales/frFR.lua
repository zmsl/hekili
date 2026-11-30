-- Locales/frFR.lua
-- French (frFR) translation of Hekili Forever (Hekili_Warrior). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Warrior", "frFR")
if not L then
    return
end

-- Hekili_Warrior/Warrior.lua
L["Arms"] = "Armes"
L["Fury"] = "Fureur"
L["Protection"] = "Protection"
L["Use Recklessness"] = "Utiliser Témérité"
L["Recommends Recklessness when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it. Only with Stance Dance on."] = "Recommande Témérité quand une autre utilisation tient encore dans le combat ou que le combat va finir, et y aligne vos temps de recharge raciaux et de bijoux. Seulement avec la danse des postures activée."
L["Stance Dance"] = "Danse des postures"
L["Fights from Berserker Stance and swaps to Battle Stance for Overpower and Rend. Off: stays in Battle Stance and swaps to Berserker Stance only for Whirlwind on two or more targets."] = "Combat en Posture berserker et passe en Posture de combat pour Fulgurance et Pourfendre. Désactivé : reste en Posture de combat et ne passe en Posture berserker que pour Tourbillon sur deux cibles ou plus."
L["Recommends Recklessness when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it."] = "Recommande Témérité quand une autre utilisation tient encore dans le combat ou que le combat va finir, et y aligne vos temps de recharge raciaux et de bijoux."
L["Rend Weave"] = "Intercaler Pourfendre"
L["Swaps to Battle Stance to keep Rend on a single target outside execute range, then back to Berserker Stance."] = "Passe en Posture de combat pour maintenir Pourfendre sur une seule cible hors de la phase d'exécution, puis revient en Posture berserker."
L["Rotation"] = "Rotation"
L["Which abilities the priority recommends."] = "Les techniques que la priorité recommande."
L["Sunder Armor"] = "Fracasser armure"
L["None: never uses Sunder Armor. Help: stacks Sunder Armor to 5 on a single target. Maintain: also refreshes it before it runs out."] = "Aucun : n'utilise jamais Fracasser armure. Aider : cumule Fracasser armure jusqu'à 5 sur une seule cible. Maintenir : le renouvelle aussi avant qu'il n'expire."
L["None"] = "Aucun"
L["Help"] = "Aider"
L["Maintain"] = "Maintenir"
L["Overpower Weaving"] = "Intercaler Fulgurance"
L["Swaps to Battle Stance for Overpower when it becomes usable, then back to Berserker Stance."] = "Passe en Posture de combat pour Fulgurance dès qu'elle est utilisable, puis revient en Posture berserker."
L["Maintain Demoralizing Shout"] = "Maintenir Cri démoralisant"
L["Keep Demoralizing Shout on the target, as a raid tank does. Off: the priority never shows it."] = "Garde Cri démoralisant sur la cible, comme un tank de raid. Désactivé : la priorité ne le montre jamais."
L["Maintain Thunder Clap"] = "Maintenir Coup de tonnerre"
L["Keep Thunder Clap's slow on the target, recasting it only when it is missing (that includes the levels before Mortal Strike). Off: the priority never shows Thunder Clap."] = "Garde le ralentissement de Coup de tonnerre sur la cible, et relance-le seulement quand il manque (y compris aux niveaux avant Frappe mortelle). Désactivé : la priorité ne montre jamais Coup de tonnerre."
L["Protection (wowsims.com)"] = "Protection (wowsims.com)"
L["Fury (wowsims.com)"] = "Fureur (wowsims.com)"
L["Arms (wowsims.com)"] = "Armes (wowsims.com)"

-- No longer used (the English changed or went away): reuse or delete
L["Recommends Recklessness when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it. Arms uses it only with Stance Dance on."] = "Recommande Témérité quand une autre utilisation tient encore dans le combat ou que le combat va finir, et y aligne vos temps de recharge raciaux et de bijoux. Armes ne l'utilise qu'avec la danse des postures."
