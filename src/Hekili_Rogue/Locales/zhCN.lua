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
L["Use {spell:53}"] = "使用{spell:53}"
L["Builds combo points with {spell:53}, keeps {spell:16511} on the target and spends 4 combo points on {spell:2098}, for a dagger in your main hand."] = "用{spell:53}积攒连击点，在目标身上保持{spell:16511}，并以4个连击点施放{spell:2098}，适用于主手持匕首。"
L["Use {spell:8647}"] = "使用{spell:8647}"
L["Keeps {spell:8647} on the target and holds your other finishers while it needs refreshing, for when your raid assigns it to you."] = "在目标身上保持{spell:8647}，需要刷新时暂缓其他终结技，适用于团队分配给你时。"
L["Start in {spell:1784}"] = "以{spell:1784}开始"
L["Recommends {spell:1784} before the pull."] = "开怪前推荐{spell:1784}。"
L["Use {spell:8676} Opener"] = "以{spell:8676}开场"
L["Opens the fight with {spell:8676} when you start in {spell:1784}. While on, {spell:703} is suggested only if Use {spell:1856} for Damage is on too."] = "以{spell:1784}开始战斗时，以{spell:8676}开场。开启时，只有同时开启“为伤害使用{spell:1856}”才会推荐{spell:703}。"
L["Use {spell:1856} for Damage"] = "为伤害使用{spell:1856}"
L["Recommends {spell:1856} during the fight, then {spell:703} from the {spell:1784} it gives, while {spell:703}'s effect is not on the target. Even when off, {spell:1856} follows a missed {spell:14278} if you have it."] = "在战斗中推荐{spell:1856}，然后利用其带来的{spell:1784}使用{spell:703}，前提是目标身上尚无{spell:703}的效果。即使关闭，若你拥有{spell:14278}，在{spell:14278}未命中后仍会推荐{spell:1856}。"
L["Prioritise {spell:5171}"] = "优先{spell:5171}"
L["Refreshes {spell:5171} before your damage finishers."] = "在伤害终结技之前刷新{spell:5171}。"
L["Combat (wowsims.com)"] = "战斗（wowsims）"
L["Assassination (wowsims.com)"] = "刺杀（wowsims）"
L["Subtlety (wowsims.com)"] = "敏锐（wowsims）"
