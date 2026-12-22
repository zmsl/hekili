-- Locales/zhCN.lua
-- Simplified Chinese (zhCN) translation of Hekili Forever (Hekili_Warlock). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Warlock", "zhCN")
if not L then
    return
end

-- Hekili_Warlock/Warlock.lua
L["Affliction"] = "痛苦"
L["Demonology"] = "恶魔学识"
L["Destruction"] = "毁灭"
L["{item:6265} Count"] = "{item:6265}数量"
L["How many you have in your bags: {item:6265}."] = "你的背包中有多少：{item:6265}。"
L["Items"] = "物品"
L["Assigned Curse"] = "指定诅咒"
L["The curse the wowsims.com priority keeps on the target (wowsims's Curses option). No Curse: none."] = "wowsims 优先级在目标身上保持的诅咒（即 wowsims 的“指定诅咒”选项）。无诅咒：不施放。"
L["No Curse"] = "无诅咒"
L["Rotation"] = "循环"
L["When the priority recommends its spells."] = "优先级何时推荐其法术。"
L["{spell:603} Minimum Time to Die"] = "{spell:603}最短存活时间"
L["{spell:603} is cast only on a target with at least this long left to live."] = "仅对剩余存活时间不少于此值的目标施放{spell:603}。"
L["Affliction (wowsims.com)"] = "痛苦（wowsims）"
L["Demonology (wowsims.com)"] = "恶魔学识（wowsims）"
L["Destruction (wowsims.com)"] = "毁灭（wowsims）"
L["SM Ruin (wowsims.com)"] = "暗影掌握/毁灭（wowsims）"
L["Shadow Brand (wowsims.com)"] = "暗影烙印（wowsims）"
