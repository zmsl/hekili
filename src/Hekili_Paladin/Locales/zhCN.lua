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
L["Before the pull"] = "开怪前"
L["What the priority casts before the fight starts."] = "战斗开始前优先级施放的技能。"
L["Rotation"] = "循环"
L["When the priority recommends its cooldowns."] = "优先级何时推荐其冷却技能。"
L["Seals"] = "圣印"
L["Which seals the priority keeps up."] = "优先级保持哪些圣印。"
L["Delay Major Cooldowns"] = "延迟主要冷却"
L["Holds your major cooldowns until this many seconds into the fight."] = "在战斗进行到此秒数前保留主要冷却技能。"
L["seconds"] = "秒"
L["Assigned Judgement"] = "指定审判"
L["The judgement your raid assigned you: its seal is cast before the pull and judged on your way in, then you switch to your own seals. None: you open with your own seal."] = "团队分配给你的审判：开怪前施放其圣印，在接近目标时审判，然后换回你自己的圣印。无：用你自己的圣印开场。"
L["None"] = "无"
L["Seal of the Crusader"] = "十字军圣印"
L["Seal of Light"] = "光明圣印"
L["Seal of Wisdom"] = "智慧圣印"
L["Assigned Aura"] = "指定光环"
L["The aura you turn on before the pull."] = "开怪前开启的光环。"
L["Retribution Aura"] = "惩罚光环"
L["Devotion Aura"] = "虔诚光环"
L["Concentration Aura"] = "专注光环"
L["Fire Resistance Aura"] = "火焰抗性光环"
L["Frost Resistance Aura"] = "冰霜抗性光环"
L["Shadow Resistance Aura"] = "暗影抗性光环"
L["Seal"] = "圣印"
L["Which seal you keep up. Both: as your talents favour, twisted with Unsealed Wrath, otherwise Seal of Command (Holy Shock keeps Seal of Righteousness). With Unsealed Wrath, Retribution twists both whichever you pick."] = "你保持的圣印。两者：依天赋而定，有解封之怒时轮换，否则为命令圣印（神圣震击保持正义圣印）。有解封之怒时，无论选哪个，惩戒都会轮换两者。"
L["Seal of Command"] = "命令圣印"
L["Seal of Righteousness"] = "正义圣印"
L["Both"] = "两者"
L["Retribution (wowsims.com)"] = "惩戒（wowsims）"
L["Protection (wowsims.com)"] = "防护（wowsims）"
L["Holy Shock (wowsims.com)"] = "神圣震击（wowsims）"

-- No longer used (the English changed or went away): reuse or delete
L["Delay major cooldowns"] = "延迟主要冷却技能"
L["Assigned judgement"] = "指定审判"
L["Aura"] = "光环"
