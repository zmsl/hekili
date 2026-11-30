-- Locales/zhCN.lua
-- Simplified Chinese (zhCN) translation of Hekili Forever (Hekili_Rogue). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Rogue", "zhCN")
if not L then
    return
end

-- Hekili_Rogue/Rogue.lua
L["Assassination"] = "刺杀"
L["Combat"] = "战斗"
L["Subtlety"] = "敏锐"
L["Rotation"] = "循环"
L["Which abilities the priority recommends."] = "优先级推荐哪些技能。"
L["Use Backstab"] = "使用背刺"
L["Builds combo points with Backstab, keeps Hemorrhage on the target and spends 4 combo points on Eviscerate, for a dagger in your main hand."] = "用背刺积攒连击点，在目标身上保持出血，并以4个连击点施放剔骨，适用于主手持匕首。"
L["Use Expose Armor"] = "使用破甲"
L["Keeps Expose Armor on the target and holds your other finishers while it needs refreshing, for when your raid assigns it to you."] = "在目标身上保持破甲，需要刷新时暂缓其他终结技，适用于团队分配给你破甲时。"
L["Start in Stealth"] = "以潜行开始"
L["Recommends Stealth before the pull."] = "开怪前推荐潜行。"
L["Use Ambush Opener"] = "以伏击开场"
L["Opens the fight with Ambush from Stealth, and uses Vanish to set up another Ambush. Does nothing with Use Vanish for Damage off."] = "从潜行中以伏击开场，并用消失准备下一次伏击。关闭“为伤害使用消失”时无效。"
L["Use Vanish for Damage"] = "为伤害使用消失"
L["Recommends Vanish during the fight for its damage, then Garrote from the stealth it gives. Off: neither."] = "在战斗中为伤害推荐消失，然后利用其带来的潜行使用绞喉。关闭：两者都不用。"
L["Prioritise Slice and Dice"] = "优先切割"
L["Refreshes Slice and Dice before your damage finishers."] = "在伤害终结技之前刷新切割。"
L["Combat (wowsims.com)"] = "战斗（wowsims）"
L["Assassination (wowsims.com)"] = "刺杀（wowsims）"
L["Subtlety (wowsims.com)"] = "敏锐（wowsims）"

-- No longer used (the English changed or went away): reuse or delete
L["Opens the fight with Ambush from Stealth, and uses Vanish to set up another Ambush."] = "从潜行中以伏击开场，并用消失再次准备伏击。"
L["Recommends Vanish during the fight for its damage."] = "战斗中为其伤害推荐消失。"
