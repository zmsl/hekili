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
L["Change Stance"] = "切换姿态"
L["Changes your stance in the forecast. Class modules use it, not priorities."] = "在预测中切换你的姿态。供职业模块使用，不用于优先级。"
L["Stances"] = "姿态"
L["Rage Kept on Stance Change"] = "切换姿态后保留的怒气"
L["The rage you would still have if you changed stance now."] = "如果你现在切换姿态，还会剩下的怒气。"
L["{spell:5308} Phase"] = "{spell:5308}阶段"
L["Yes while the health of your target is low enough for this ability: {spell:5308}."] = "你的目标的生命值低到可以使用此技能时为是：{spell:5308}。"
L["Target"] = "目标"
L["Your target is low enough for this ability: {spell:5308}"] = "你的目标的生命值低到可以使用此技能：{spell:5308}"
L["Your target is not low enough for this ability: {spell:5308}"] = "你的目标的生命值没有低到可以使用此技能：{spell:5308}"
L["Time to Main Hand Swing"] = "距主手攻击的时间"
L["The time until your main hand swings again."] = "距离你的主手下次攻击还有多久。"
L["Weapon Swings"] = "武器攻击"
L["Time to Off Hand Swing"] = "距副手攻击的时间"
L["The time until your off hand swings again; 3600 with no weapon there."] = "距离你的副手下次攻击还有多久；没有副手武器时为 3600。"
L["Rage"] = "怒气"
L["The rage at which {spell:78} and {spell:845} are queued."] = "将{spell:78}和{spell:845}排入下一次攻击所需的怒气。"
L["Rotation"] = "循环"
L["Which abilities the priority recommends."] = "优先级推荐哪些技能。"
L["None: never uses {spell:7386}. Help: stacks {spell:7386} to 5 on a single target. Maintain: also refreshes it before it runs out."] = "无：从不使用{spell:7386}。协助：在单个目标上将{spell:7386}叠到5层。维持：还会在其结束前刷新。"
L["None"] = "无"
L["Help"] = "协助"
L["Maintain"] = "维持"
L["{spell:7384} Weaving"] = "穿插{spell:7384}"
L["Swaps to {spell:2457} for {spell:7384} when it becomes usable, then back to {spell:2458}."] = "{spell:7384}可用时切换到{spell:2457}，然后切回{spell:2458}。"
L["{spell:78} Threshold"] = "{spell:78}阈值"
L["{spell:78} is queued once your rage is at or above this."] = "怒气达到或超过此值时，将{spell:78}排入下一次攻击。"
L["{spell:78} Threshold (Cooldowns Away)"] = "{spell:78}阈值（冷却中）"
L["While neither {spell:23881} nor {spell:1680} is ready within one GCD, {spell:78} is queued once your rage is above this."] = "当{spell:23881}和{spell:1680}在一个公共冷却内都无法就绪时，怒气超过此值时将{spell:78}排入下一次攻击。"
L["{spell:845} Threshold"] = "{spell:845}阈值"
L["With more than one enemy, {spell:845} is queued once your rage is at or above this."] = "敌人多于一个时，怒气达到或超过此值时将{spell:845}排入下一次攻击。"
L["Use {spell:1719}"] = "使用{spell:1719}"
L["Recommends {spell:1719} when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it. Only with Stance Dance on."] = "当战斗中还能再用一次或战斗即将结束时推荐{spell:1719}，并让你的种族技能和饰品冷却与之对齐。仅在开启姿态切换时。"
L["Stance Dance"] = "姿态切换"
L["Fights from {spell:2457}. On: leaves {spell:2458} at once for {spell:7384} or {spell:772}, and lets {spell:1719} swap to {spell:2458}. Off: goes back to {spell:2457} only when nothing else is ready."] = "以{spell:2457}战斗。开启时：在{spell:2458}中立即切回以使用{spell:7384}或{spell:772}，并允许{spell:1719}切换到{spell:2458}。关闭时：仅在没有其他技能就绪时才切回{spell:2457}。"
L["Recommends {spell:1719} when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it."] = "当战斗中还能再用一次或战斗即将结束时推荐{spell:1719}，并让你的种族技能和饰品冷却与之对齐。"
L["{spell:5308} Swap"] = "{spell:5308}切换"
L["Below 20% target health, swaps to {spell:2458} for {spell:5308}. Off: stays in {spell:71}."] = "目标生命值低于20%时，切换到{spell:2458}使用{spell:5308}。关闭时：保持{spell:71}。"
L["Recommends {spell:1719} below 20% target health, in {spell:2458} (turn on {spell:5308} Swap)."] = "目标生命值低于20%时推荐{spell:1719}，需处于{spell:2458}（请开启{spell:5308}切换）。"
L["{spell:772} Weave"] = "穿插{spell:772}"
L["Swaps to {spell:2457} to keep {spell:772} on a single target outside {spell:5308} range, then back to {spell:2458}."] = "切换到{spell:2457}，在{spell:5308}阶段之外为单个目标保持{spell:772}，然后切回{spell:2458}。"
L["Maintain {spell:1160}"] = "保持{spell:1160}"
L["Keep {spell:1160} on the target, as a raid tank does. Off: the priority never shows it."] = "像团队坦克那样在目标身上保持{spell:1160}。关闭时：优先级永不显示它。"
L["Maintain {spell:6343}"] = "保持{spell:6343}"
L["Keep {spell:6343}'s slow on the target, recasting it only when it is missing (that includes the levels before {spell:12294}). Off: the priority never shows {spell:6343}."] = "在目标身上保持{spell:6343}的减速效果，仅在其消失时重新施放（包括学会{spell:12294}之前的等级）。关闭时：优先级永不显示{spell:6343}。"
L["Protection (wowsims.com)"] = "防护（wowsims）"
L["Fury (wowsims.com)"] = "狂怒（wowsims）"
L["Arms (wowsims.com)"] = "武器（wowsims）"
L["Fury 2H (wowsims.com)"] = "狂怒双手（wowsims）"
