-- Locales/zhCN.lua
-- Simplified Chinese (zhCN) translation of Hekili Forever (Hekili_Shaman). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Shaman", "zhCN")
if not L then
    return
end

-- Hekili_Shaman/Shaman.lua
L["Elemental"] = "元素"
L["Enhancement"] = "增强"
L["Restoration"] = "恢复"
L["Rank Being Cast"] = "正在施放的等级"
L["The spell ID of the cast whose cost is being worked out; 0 in the forecast. Class modules use it, not priorities."] = "正在计算消耗的法术的 ID；在预测中为 0。供职业模块使用，不用于优先级。"
L["Casting"] = "正在施法"
L["Time to Main Hand Swing"] = "距主手攻击的时间"
L["The time until your main hand swings again."] = "距离你的主手下次攻击还有多久。"
L["Weapon Swings"] = "武器攻击"
L["Time to Off Hand Swing"] = "距副手攻击的时间"
L["The time until your off hand swings again; 3600 with no weapon there."] = "距离你的副手下次攻击还有多久；没有副手武器时为 3600。"
L["Rotation"] = "循环"
L["Which abilities the priority recommends."] = "优先级推荐哪些技能。"
L["Shield"] = "护盾"
L["The shield you put up before the pull. {spell:324} is also kept up in combat; {spell:408510} only with {spell:408510} Refresh. {spell:408510} falls back to {spell:324} while it is not known. None: the priority never recommends a shield."] = "你在开怪前施放的护盾。{spell:324}在战斗中也会保持；{spell:408510}仅在开启{spell:408510}刷新时保持。在你学会{spell:408510}之前，优先级改为推荐{spell:324}。无：优先级从不推荐护盾。"
L["None"] = "无"
L["{spell:408510} Refresh"] = "{spell:408510}刷新"
L["Recasts {spell:408510} in combat once it is gone, while your mana is under {spell:408510} Refresh Threshold. Off: only before the pull."] = "在战斗中{spell:408510}消失后重新施放，前提是你的法力值低于{spell:408510}刷新阈值。关闭时：仅在开怪前施放。"
L["{spell:408510} Refresh Threshold"] = "{spell:408510}刷新阈值"
L["With {spell:408510} Refresh on, {spell:408510} is recast in combat while your mana is under this share of your maximum."] = "开启{spell:408510}刷新时，当你的法力值低于最大值的这一比例时，在战斗中重新施放{spell:408510}。"
L["Elemental (wowsims.com)"] = "元素（wowsims）"
L["Enhancement (wowsims.com)"] = "增强（wowsims）"
