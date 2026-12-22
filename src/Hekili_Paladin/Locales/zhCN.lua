-- Locales/zhCN.lua
-- Simplified Chinese (zhCN) translation of Hekili Forever (Hekili_Paladin). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Paladin", "zhCN")
if not L then
    return
end

-- Hekili_Paladin/Paladin.lua
L["Holy"] = "神圣"
L["Protection"] = "防护"
L["Retribution"] = "惩戒"
L["Any Seal Is Up"] = "有圣印生效"
L["Yes while one of your seals is up."] = "你的一个圣印生效时为是。"
L["Seals"] = "圣印"
L["One of your seals is up"] = "你有一个圣印生效"
L["None of your seals is up"] = "你没有圣印生效"
L["Time to Main Hand Swing"] = "距主手攻击的时间"
L["The time until your main hand swings again."] = "距离你的主手下次攻击还有多久。"
L["Weapon Swings"] = "武器攻击"
L["Before the pull"] = "开怪前"
L["What the priority casts before the fight starts."] = "战斗开始前优先级施放的技能。"
L["Rotation"] = "循环"
L["When the priority recommends its cooldowns."] = "优先级何时推荐其冷却技能。"
L["Which seals the priority keeps up."] = "优先级保持哪些圣印。"
L["Delay Major Cooldowns"] = "延迟主要冷却"
L["Holds your major cooldowns until this many seconds into the fight."] = "在战斗进行到此秒数前保留主要冷却技能。"
L["Assigned {spell:20271}"] = "指定{spell:20271}"
L["The {spell:20271} your raid assigned you: its seal is cast before the pull and judged on your way in, then you switch to your own seals. None: you open with your own seal."] = "团队分配给你的{spell:20271}：开怪前施放其圣印，在接近目标时进行审判，然后换回你自己的圣印。无：用你自己的圣印开场。"
L["None"] = "无"
L["Assigned Aura"] = "指定光环"
L["The aura you turn on before the pull."] = "开怪前开启的光环。"
L["Seal"] = "圣印"
L["Which seal you keep up. Both: as your talents favour, twisted with {spell:1310735}, otherwise {spell:20375} ({spell:1311606} keeps {spell:20154}). With {spell:1310735}, Retribution twists both whichever you pick."] = "你保持的圣印。两者：依天赋而定，有{spell:1310735}时轮换，否则为{spell:20375}（{spell:1311606}保持{spell:20154}）。有{spell:1310735}时，无论选哪个，惩戒都会轮换两者。"
L["Both"] = "两者"
L["Retribution (wowsims.com)"] = "惩戒（wowsims）"
L["Protection (wowsims.com)"] = "防护（wowsims）"
L["Holy Shock (wowsims.com)"] = "{spell:1311606}（wowsims）"
L["Retribution Seal of Fury (wowsims.com)"] = "惩戒 {spell:1311649}（wowsims）"

-- No longer used (the English changed or went away): reuse or delete
L["Delay major cooldowns"] = "延迟主要冷却技能"
L["Assigned judgement"] = "指定审判"
L["Aura"] = "光环"
