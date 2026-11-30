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
L["Rotation"] = "循环"
L["When the priority recommends its cooldowns."] = "优先级何时推荐其冷却技能。"
L["Delay major cooldowns"] = "延迟主要冷却技能"
L["Holds your major cooldowns until this many seconds into the fight."] = "在战斗进行到此秒数前保留主要冷却技能。"
L["seconds"] = "秒"
L["Retribution (wowsims.com)"] = "惩戒（wowsims）"
L["Protection (wowsims.com)"] = "防护（wowsims）"
L["Holy Shock (wowsims.com)"] = "神圣震击（wowsims）"
