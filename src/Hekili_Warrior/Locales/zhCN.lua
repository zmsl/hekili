-- Locales/zhCN.lua
-- Simplified Chinese (zhCN) translation of Hekili Forever (Hekili_Warrior). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Warrior", "zhCN")
if not L then
    return
end

-- Hekili_Warrior/Warrior.lua
L["Arms"] = "武器"
L["Fury"] = "狂怒"
L["Protection"] = "防护"
L["Use Recklessness"] = "使用鲁莽"
L["Recommends Recklessness when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it. Only with Stance Dance on."] = "当战斗中还能再用一次或战斗即将结束时推荐鲁莽，并让你的种族技能和饰品冷却与之对齐。仅在开启姿态切换时。"
L["Stance Dance"] = "姿态切换"
L["Fights from Berserker Stance and swaps to Battle Stance for Overpower and Rend. Off: stays in Battle Stance and swaps to Berserker Stance only for Whirlwind on two or more targets."] = "以狂暴姿态战斗，并切换到战斗姿态使用压制和撕裂。关闭时：保持战斗姿态，仅在两个或更多目标时切换到狂暴姿态使用旋风斩。"
L["Recommends Recklessness when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it."] = "当战斗中还能再用一次或战斗即将结束时推荐鲁莽，并让你的种族技能和饰品冷却与之对齐。"
L["Rend Weave"] = "穿插撕裂"
L["Swaps to Battle Stance to keep Rend on a single target outside execute range, then back to Berserker Stance."] = "切换到战斗姿态，在斩杀阶段之外为单个目标保持撕裂，然后切回狂暴姿态。"
L["Rotation"] = "循环"
L["Which abilities the priority recommends."] = "优先级推荐哪些技能。"
L["Sunder Armor"] = "破甲攻击"
L["None: never uses Sunder Armor. Help: stacks Sunder Armor to 5 on a single target. Maintain: also refreshes it before it runs out."] = "无：从不使用破甲攻击。协助：在单个目标上将破甲攻击叠到5层。维持：还会在其结束前刷新。"
L["None"] = "无"
L["Help"] = "协助"
L["Maintain"] = "维持"
L["Overpower Weaving"] = "穿插压制"
L["Swaps to Battle Stance for Overpower when it becomes usable, then back to Berserker Stance."] = "压制可用时切换到战斗姿态使用压制，然后切回狂暴姿态。"
L["Maintain Demoralizing Shout"] = "保持挫志怒吼"
L["Keep Demoralizing Shout on the target, as a raid tank does. Off: the priority never shows it."] = "像团队坦克那样在目标身上保持挫志怒吼。关闭时：优先级永不显示它。"
L["Maintain Thunder Clap"] = "保持雷霆一击"
L["Keep Thunder Clap's slow on the target, recasting it only when it is missing (that includes the levels before Mortal Strike). Off: the priority never shows Thunder Clap."] = "在目标身上保持雷霆一击的减速效果，仅在其消失时重新施放（包括学会致死打击之前的等级）。关闭时：优先级永不显示雷霆一击。"
L["Protection (wowsims.com)"] = "防护（wowsims）"
L["Fury (wowsims.com)"] = "狂怒（wowsims）"
L["Arms (wowsims.com)"] = "武器（wowsims）"

-- No longer used (the English changed or went away): reuse or delete
L["Recommends Recklessness when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it. Arms uses it only with Stance Dance on."] = "当战斗中还能再用一次或战斗即将结束时推荐鲁莽，并让你的种族技能和饰品冷却与之对齐。武器专精仅在开启姿态切换时使用。"
