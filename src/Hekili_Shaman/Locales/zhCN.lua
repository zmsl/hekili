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
L["Rotation"] = "循环"
L["Which abilities the priority recommends."] = "优先级推荐哪些技能。"
L["Shield"] = "护盾"
L["The shield you keep up, before the pull and in combat. {spell:408510} falls back to {spell:324} while it is not known. None: the priority never recommends a shield."] = "你在开怪前和战斗中保持的护盾。在你学会{spell:408510}之前，优先级改为推荐{spell:324}。无：优先级从不推荐护盾。"
L["None"] = "无"
L["Elemental (wowsims.com)"] = "元素（wowsims）"
L["Enhancement (wowsims.com)"] = "增强（wowsims）"
