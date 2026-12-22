-- Locales/zhCN.lua
-- Simplified Chinese (zhCN) translation of Hekili Forever (Hekili_Shared). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Shared", "zhCN")
if not L then
    return
end

-- Hekili_Shared/Shared/Auras.lua
L["%s Locked Out"] = "%s系法术被锁定"
L["Yes while an interrupt keeps you from casting spells of this school; no when the game hides it in combat."] = "因打断而无法施放该系法术时为是；战斗中游戏隐藏它时为否。"
L["Interrupted"] = "被打断"
L["Your spells of this school are locked out: %s"] = "你的该系法术被锁定：%s"
L["Your spells of this school are not locked out: %s"] = "你的该系法术未被锁定：%s"

-- Hekili_Shared/Shared/Consumables.lua
L["Class Has Mana"] = "职业有法力值"
L["Yes when your class uses mana."] = "你的职业使用法力值时为是。"
L["Resources"] = "资源"
L["Your class uses mana"] = "你的职业使用法力值"
L["Your class does not use mana"] = "你的职业不使用法力值"
L["Healthstone"] = "治疗石"
L["Healing Potion"] = "治疗药水"

-- Hekili_Shared/Shared/Items.lua
L["Defensive Item Threshold"] = "防御物品阈值"
L["Recommend a defensive on-use item you wear (a trinket or other gear) in the Defensives display when your health falls below this percent. Hekili reads your health in whole percents, and only while the game shows it in combat."] = "当你的生命值低于此百分比时，在防御显示中推荐你装备的防御性使用效果物品（饰品或其他装备）。Hekili 以整数百分比读取你的生命值，且仅在游戏于战斗中显示它时读取。"
