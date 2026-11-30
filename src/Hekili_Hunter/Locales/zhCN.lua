-- Locales/zhCN.lua
-- Simplified Chinese (zhCN) translation of Hekili Forever (Hekili_Hunter). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Hunter", "zhCN")
if not L then
    return
end

-- Hekili_Hunter/Hunter.lua
L["Beast Mastery"] = "野兽控制"
L["Marksmanship"] = "射击"
L["Survival"] = "生存"
L["Opener"] = "开场"
L["How the priority starts the fight."] = "优先级如何开始战斗。"
L["Rotation"] = "输出循环"
L["Which shots the priority recommends."] = "优先级推荐哪些射击。"
L["Use Multi-Shot"] = "使用多重射击"
L["Recommends Multi-Shot in the rotation."] = "在循环中推荐多重射击。"
L["Use Aimed Shot"] = "使用瞄准射击"
L["Recommends Aimed Shot in the rotation."] = "在循环中推荐瞄准射击。"
L["Use Sniper Shot"] = "使用狙击射击"
L["Recommends Sniper Shot before the pull and in the rotation."] = "在开怪前和循环中推荐狙击射击。"
L["Use Summon Hawk"] = "使用召唤雄鹰"
L["Recommends Summon Hawk in the rotation."] = "在循环中推荐召唤雄鹰。"
L["Use Arcane Shot"] = "使用奥术射击"
L["Recommends Arcane Shot in the rotation."] = "在循环中推荐奥术射击。"
L["Rapid Fire at the Pull"] = "开怪时急速射击"
L["Opens the fight with Rapid Fire; off, Rapid Fire waits 5 seconds into the fight."] = "以急速射击开场；关闭时，急速射击在战斗开始5秒后使用。"
L["Survival (wowsims.com)"] = "生存（wowsims）"
L["Beast Mastery Turret (wowsims.com)"] = "野兽控制站桩（wowsims）"
L["Marksmanship Turret (wowsims.com)"] = "射击站桩（wowsims）"
L["Survival Turret (wowsims.com)"] = "生存站桩（wowsims）"
L["Survival Melee (wowsims.com)"] = "生存近战（wowsims）"

-- No longer used (the English changed or went away): reuse or delete
L["Rapid Fire at the pull"] = "开怪时急速射击"
L["Beast Mastery (wowsims.com)"] = "野兽控制（wowsims）"
L["Marksmanship (wowsims.com)"] = "射击（wowsims）"
