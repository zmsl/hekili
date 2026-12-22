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
L["Your Pet Is Out"] = "你的宠物在场"
L["Yes while your pet is out and alive."] = "你的宠物在场且存活时为是。"
L["Pets"] = "宠物"
L["Your pet is out"] = "你的宠物在场"
L["Your pet is not out"] = "你的宠物不在场"
L["Rank Being Cast"] = "正在施放的等级"
L["The spell ID of the cast whose cost is being worked out; 0 in the forecast. Class modules use it, not priorities."] = "正在计算消耗的法术的 ID；在预测中为 0。供职业模块使用，不用于优先级。"
L["Casting"] = "正在施法"
L["Time to Main Hand Swing"] = "距主手攻击的时间"
L["The time until your main hand swings again."] = "距离你的主手下次攻击还有多久。"
L["Weapon Swings"] = "武器攻击"
L["Ranged Weapon Speed"] = "远程武器速度"
L["The time between two automatic shots."] = "两次自动射击之间的时间。"
L["Time to Next Shot"] = "距下次射击的时间"
L["The time until your next automatic shot; 0 while none has been seen."] = "距离你下次自动射击还有多久；还没有观察到射击时为 0。"
L["Opener"] = "开场"
L["How the priority starts the fight."] = "优先级如何开始战斗。"
L["Rotation"] = "输出循环"
L["Which shots the priority recommends."] = "优先级推荐哪些射击。"
L["Use {spell:2643}"] = "使用{spell:2643}"
L["Recommends {spell:2643} in the rotation."] = "在循环中推荐{spell:2643}。"
L["Use {spell:19434}"] = "使用{spell:19434}"
L["Recommends {spell:19434} in the rotation."] = "在循环中推荐{spell:19434}。"
L["Use {spell:1310687}"] = "使用{spell:1310687}"
L["Recommends {spell:1310687} before the pull and in the rotation."] = "在开怪前和循环中推荐{spell:1310687}。"
L["Use {spell:1293241}"] = "使用{spell:1293241}"
L["Recommends {spell:1293241} in the rotation."] = "在循环中推荐{spell:1293241}。"
L["Use {spell:3044}"] = "使用{spell:3044}"
L["Recommends {spell:3044} in the rotation."] = "在循环中推荐{spell:3044}。"
L["{spell:3045} at the Pull"] = "开怪时{spell:3045}"
L["Opens the fight with {spell:3045}; off, {spell:3045} waits 5 seconds into the fight."] = "以{spell:3045}开场；关闭时，{spell:3045}在战斗开始5秒后使用。"
L["Survival (wowsims.com)"] = "生存（wowsims）"
L["Beast Mastery Turret (wowsims.com)"] = "野兽控制站桩（wowsims）"
L["Marksmanship Turret (wowsims.com)"] = "射击站桩（wowsims）"
L["Survival Turret (wowsims.com)"] = "生存站桩（wowsims）"
L["Survival Melee (wowsims.com)"] = "生存近战（wowsims）"

-- No longer used (the English changed or went away): reuse or delete
L["Beast Mastery (wowsims.com)"] = "野兽控制（wowsims）"
L["Marksmanship (wowsims.com)"] = "射击（wowsims）"
