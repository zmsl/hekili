-- Locales/zhCN.lua
-- Simplified Chinese (zhCN) translation of Hekili Forever (Hekili). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili", "zhCN")
if not L then
    return
end

-- Hekili/UI/MultilineEditor.lua
L["Values"] = "数值"
L["Usage: %s"] = "用法：%s"

-- Hekili/Engine/Sim/State.lua
L["%s placed on hold until end of combat."] = "%s已暂缓，直至战斗结束。"
L["%s placed on hold."] = "%s已暂缓。"
L["%s hold removed."] = "%s已解除暂缓。"

-- Hekili/Engine/Sim/Events.lua
L["%s does not have any Hekili Forever modules loaded (yet).\nWatch for updates."] =
    "%s尚未加载任何 Hekili Forever 模块。\n请留意后续更新。"
L["Hekili Forever is designed for level %s content.\nIt may not work as expected below level %s."] =
    "Hekili Forever 专为 %s 级内容设计。\n低于 %s 级时可能无法正常工作。"

-- Hekili/Engine/Schema/Spec/Abilities.lua
L["R%d"] = "%d级"
L["Interrupts"] = "打断"
L["Cooldowns"] = "爆发"
L["Defensives"] = "防御"

-- Hekili/Engine/Schema/Spec/Packs.lua
L["The %s priority was retired; a spec that used it now runs %s."] =
    "%s优先级已停用；使用它的专精现在将运行%s。"
L["The |cFFFFD100%s|r priority was updated."] = "|cFFFFD100%s|r优先级已更新。"
L["The |cFFFFD100%s|r and |cFFFFD100%s|r priorities were updated."] =
    "|cFFFFD100%s|r和|cFFFFD100%s|r优先级已更新。"
L["The %s, and |cFFFFD100%s|r priorities were updated."] = "%s和|cFFFFD100%s|r优先级已更新。"
L["The |cFFFFD100%s|r priority was reverted."] = "|cFFFFD100%s|r优先级已还原。"
L["The |cFFFFD100%s|r and |cFFFFD100%s|r priorities were reverted."] =
    "|cFFFFD100%s|r和|cFFFFD100%s|r优先级已还原。"
L["The %s, and |cFFFFD100%s|r priorities were reverted."] = "%s和|cFFFFD100%s|r优先级已还原。"
L["Default"] = "默认"
L["Enter a name."] = "请输入名称。"
L["That name is already taken."] = "该名称已被使用。"
L["No specialization."] = "没有专精。"
L["No such preset."] = "没有这个预设。"
L["This preset was made by a newer Hekili; update Hekili to import it."] =
    "该预设由更新版本的Hekili创建；请更新Hekili后再导入。"
L["This is not a preset."] = "这不是一个预设。"
L["This preset cannot be upgraded yet."] = "该预设暂时无法升级。"
L["Imported"] = "已导入"
L["A built-in preset is now named %s; your preset of that name is now %s."] =
    "内置预设现在名为%s；你的同名预设现在名为%s。"

-- Hekili/Engine/Schema/Spec/Activation.lua
L["%s: the |cFFFFD100%s|r priority, picked for you."] = "%s：为你选用|cFFFFD100%s|r优先级。"
L["%s, picked for you."] = "%s，为你选用。"

-- Hekili/Engine/Schema/Shared.lua
L["%s Threshold"] = "%s阈值"
L["%s Threshold (%s)"] = "%s阈值 (%s)"
L["Recommend %s in the Defensives display when your health falls below this percent while in %s."] =
    "当你的生命值低于此百分比时，在防御显示中推荐%s（%s时）。"
L["Recommend %s in the Defensives display when your health falls below this percent."] =
    "当你的生命值低于此百分比时，在防御显示中推荐%s。"
L["Hekili reads your health in whole percents, and only while the game shows it in combat."] =
    "Hekili 以整数百分比读取你的生命值，且仅在游戏于战斗中显示它时读取。"

-- Hekili/Engine/Schema/Threat.lua
L["Threat"] = "威胁"
L["Who your enemies attack, and how close you are to being attacked."] =
    "你的敌人在攻击谁，以及你离被攻击还有多远。"
L["Threat Level"] = "威胁等级"
L["How your threat stands on your target, from 0 to 3. At 3 it attacks you and will go on."] =
    "你对目标的威胁程度，从 0 到 3。为 3 时它在攻击你，并会继续攻击你。"
L["Target Attacks You"] = "目标正在攻击你"
L["Yes while your target attacks you."] = "目标攻击你时为是。"
L["Your target attacks you"] = "你的目标正在攻击你"
L["Your target does not attack you"] = "你的目标没有攻击你"
L["Target Attacks Someone Else"] = "目标正在攻击别人"
L["Yes while your target attacks someone else."] = "目标攻击别人时为是。"
L["Your target attacks someone else"] = "你的目标正在攻击别人"
L["Your target does not attack someone else"] = "你的目标没有攻击别人"
L["Enemies on Others"] = "攻击别人的敌人"
L["How many enemies attack someone else."] = "有多少敌人在攻击别人。"

-- Hekili/Engine/Schema/AplDocs.lua
L["%s is more than %s"] = "%s大于%s"
L["%s is at least %s"] = "%s至少为%s"
L["%s is less than %s"] = "%s小于%s"
L["%s is at most %s"] = "%s最多为%s"
L["%s is %s"] = "%s为%s"
L["%s is not %s"] = "%s不为%s"
L["%s is true"] = "%s为真"
L["%s is false"] = "%s为假"
L["%s: %s is more than %s"] = "%s：%s大于%s"
L["%s: %s is at least %s"] = "%s：%s至少为%s"
L["%s: %s is less than %s"] = "%s：%s小于%s"
L["%s: %s is at most %s"] = "%s：%s最多为%s"
L["%s: %s is %s"] = "%s：%s为%s"
L["%s: %s is not %s"] = "%s：%s不为%s"
L["%s is on"] = "%s：开启"
L["%s is off"] = "%s：关闭"
L["You have more than %2$s %1$s"] = "你有超过%2$s%1$s"
L["You have at least %2$s %1$s"] = "你有至少%2$s%1$s"
L["You have less than %2$s %1$s"] = "你有不到%2$s%1$s"
L["You have at most %2$s %1$s"] = "你有最多%2$s%1$s"
L["You have exactly %2$s %1$s"] = "你有正好%2$s%1$s"
L["You do not have exactly %2$s %1$s"] = "你的%1$s不是正好%2$s"
L["%s has more than %s |4stack:stacks;"] = "%s有超过%s|4层:层;"
L["%s has at least %s |4stack:stacks;"] = "%s有至少%s|4层:层;"
L["%s has less than %s |4stack:stacks;"] = "%s有不到%s|4层:层;"
L["%s has at most %s |4stack:stacks;"] = "%s有最多%s|4层:层;"
L["%s has exactly %s |4stack:stacks;"] = "%s有正好%s|4层:层;"
L["%s does not have exactly %s |4stack:stacks;"] = "%s不是正好%s|4层:层;"
L["%s has more than %s |4stack:stacks; on your target"] = "目标身上的%s有超过%s|4层:层;"
L["%s has at least %s |4stack:stacks; on your target"] = "目标身上的%s有至少%s|4层:层;"
L["%s has less than %s |4stack:stacks; on your target"] = "目标身上的%s有不到%s|4层:层;"
L["%s has at most %s |4stack:stacks; on your target"] = "目标身上的%s有最多%s|4层:层;"
L["%s has exactly %s |4stack:stacks; on your target"] = "目标身上的%s有正好%s|4层:层;"
L["%s does not have exactly %s |4stack:stacks; on your target"] = "目标身上的%s不是正好%s|4层:层;"
L["%s has more than %s left"] = "%s还剩超过%s"
L["%s has at least %s left"] = "%s还剩至少%s"
L["%s has less than %s left"] = "%s还剩不到%s"
L["%s has at most %s left"] = "%s还剩最多%s"
L["%s has exactly %s left"] = "%s还剩正好%s"
L["%s does not have exactly %s left"] = "%s的剩余时间不是正好%s"
L["%s has more than %s left on your target"] = "目标身上的%s还剩超过%s"
L["%s has at least %s left on your target"] = "目标身上的%s还剩至少%s"
L["%s has less than %s left on your target"] = "目标身上的%s还剩不到%s"
L["%s has at most %s left on your target"] = "目标身上的%s还剩最多%s"
L["%s has exactly %s left on your target"] = "目标身上的%s还剩正好%s"
L["%s does not have exactly %s left on your target"] = "目标身上的%s的剩余时间不是正好%s"
L["%s is ready in more than %s"] = "%s还需超过%s才能就绪"
L["%s is ready in %s or more"] = "%s还需至少%s才能就绪"
L["%s is ready in less than %s"] = "%s还需不到%s才能就绪"
L["%s is ready in %s or less"] = "%s还需最多%s才能就绪"
L["%s is ready in exactly %s"] = "%s还需正好%s才能就绪"
L["%s is not ready in exactly %s"] = "%s就绪所需的时间不是正好%s"
L["The cooldown of %s is longer than %s"] = "%s的冷却时间超过%s"
L["The cooldown of %s is %s or longer"] = "%s的冷却时间至少%s"
L["The cooldown of %s is shorter than %s"] = "%s的冷却时间不到%s"
L["The cooldown of %s is %s or shorter"] = "%s的冷却时间最多%s"
L["The cooldown of %s is exactly %s"] = "%s的冷却时间正好%s"
L["The cooldown of %s is not exactly %s"] = "%s的冷却时间不是正好%s"
L["%s takes more than %s to cast"] = "%s的施法时间超过%s"
L["%s takes at least %s to cast"] = "%s的施法时间至少%s"
L["%s takes less than %s to cast"] = "%s的施法时间不到%s"
L["%s takes at most %s to cast"] = "%s的施法时间最多%s"
L["%s takes exactly %s to cast"] = "%s的施法时间正好%s"
L["%s does not take exactly %s to cast"] = "%s的施法时间不是正好%s"
L["You last used %s more than %s ago"] = "上次使用%s是在超过%s前"
L["You last used %s at least %s ago"] = "上次使用%s是在至少%s前"
L["You last used %s less than %s ago"] = "上次使用%s是在不到%s前"
L["You last used %s at most %s ago"] = "上次使用%s是在最多%s前"
L["You last used %s exactly %s ago"] = "上次使用%s是在正好%s前"
L["You did not last use %s exactly %s ago"] = "上次使用%s不是在正好%s前"
L["The talent %s has more than %s |4rank:ranks;"] = "天赋%s有超过%s|4级:级;"
L["The talent %s has at least %s |4rank:ranks;"] = "天赋%s有至少%s|4级:级;"
L["The talent %s has less than %s |4rank:ranks;"] = "天赋%s有不到%s|4级:级;"
L["The talent %s has at most %s |4rank:ranks;"] = "天赋%s有最多%s|4级:级;"
L["The talent %s has exactly %s |4rank:ranks;"] = "天赋%s有正好%s|4级:级;"
L["The talent %s does not have exactly %s |4rank:ranks;"] = "天赋%s不是正好%s|4级:级;"
L["%s is on more than %s |4enemy:enemies;"] = "%s在超过%s|4个敌人:个敌人;身上"
L["%s is on at least %s |4enemy:enemies;"] = "%s在至少%s|4个敌人:个敌人;身上"
L["%s is on less than %s |4enemy:enemies;"] = "%s在不到%s|4个敌人:个敌人;身上"
L["%s is on at most %s |4enemy:enemies;"] = "%s在最多%s|4个敌人:个敌人;身上"
L["%s is on exactly %s |4enemy:enemies;"] = "%s在正好%s|4个敌人:个敌人;身上"
L["%s is not on exactly %s |4enemy:enemies;"] = "%s不是在正好%s|4个敌人:个敌人;身上"
L["You face more than %s |4enemy:enemies;"] = "你面对超过%s|4个敌人:个敌人;"
L["You face at least %s |4enemy:enemies;"] = "你面对至少%s|4个敌人:个敌人;"
L["You face less than %s |4enemy:enemies;"] = "你面对不到%s|4个敌人:个敌人;"
L["You face at most %s |4enemy:enemies;"] = "你面对最多%s|4个敌人:个敌人;"
L["You face exactly %s |4enemy:enemies;"] = "你面对正好%s|4个敌人:个敌人;"
L["You do not face exactly %s |4enemy:enemies;"] = "你面对的不是正好%s|4个敌人:个敌人;"
L["The fight ends in more than %s"] = "距离战斗结束超过%s"
L["The fight ends in %s or more"] = "距离战斗结束至少%s"
L["The fight ends in less than %s"] = "距离战斗结束不到%s"
L["The fight ends in %s or less"] = "距离战斗结束最多%s"
L["The fight ends in exactly %s"] = "距离战斗结束正好%s"
L["The fight does not end in exactly %s"] = "距离战斗结束不是正好%s"
L["You have been in combat for more than %s"] = "你已进入战斗超过%s"
L["You have been in combat for %s or more"] = "你已进入战斗至少%s"
L["You have been in combat for less than %s"] = "你已进入战斗不到%s"
L["You have been in combat for %s or less"] = "你已进入战斗最多%s"
L["You have been in combat for exactly %s"] = "你已进入战斗正好%s"
L["You have not been in combat for exactly %s"] = "你进入战斗的时间不是正好%s"
L["The global cooldown ends in more than %s"] = "距离公共冷却结束超过%s"
L["The global cooldown ends in %s or more"] = "距离公共冷却结束至少%s"
L["The global cooldown ends in less than %s"] = "距离公共冷却结束不到%s"
L["The global cooldown ends in %s or less"] = "距离公共冷却结束最多%s"
L["The global cooldown ends in exactly %s"] = "距离公共冷却结束正好%s"
L["The global cooldown does not end in exactly %s"] = "距离公共冷却结束不是正好%s"
L["Your target dies in more than %s"] = "距离你的目标死亡超过%s"
L["Your target dies in %s or more"] = "距离你的目标死亡至少%s"
L["Your target dies in less than %s"] = "距离你的目标死亡不到%s"
L["Your target dies in %s or less"] = "距离你的目标死亡最多%s"
L["Your target dies in exactly %s"] = "距离你的目标死亡正好%s"
L["Your target does not die in exactly %s"] = "距离你的目标死亡不是正好%s"
L["%s is up"] = "%s生效中"
L["%s is not up"] = "%s未生效"
L["%s is on your target"] = "你的目标身上有%s"
L["%s is not on your target"] = "你的目标身上没有%s"
L["%s is off cooldown"] = "%s不在冷却中"
L["%s is on cooldown"] = "%s正在冷却中"
L["You know %s"] = "你已学会%s"
L["You do not know %s"] = "你尚未学会%s"
L["You have %s"] = "你有%s"
L["You do not have %s"] = "你没有%s"
L["The window %s is closed"] = "窗口%s已关闭"
L["The window %s is open"] = "窗口%s已打开"
L["Your pet is out"] = "你的宠物在场"
L["Your pet is not out"] = "你的宠物不在场"
L["%s is out"] = "%s在场"
L["%s is not out"] = "%s不在场"
L["Stacks"] = "层数"
L["Its stacks now; 0 while it is not up."] = "当前的层数；未生效时为 0。"
L["Max Stacks"] = "最大层数"
L["The most stacks it can have."] = "最多能有多少层。"
L["Ticks Done"] = "已跳次数"
L["How many times it has ticked."] = "已经跳了多少次。"
L["Ticks Left"] = "剩余跳数"
L["How many ticks are still to come."] = "还会跳多少次。"
L["Tick Time"] = "每跳间隔"
L["The time between two ticks."] = "两跳之间的时间。"
L["Is Up"] = "生效"
L["Yes while it is up."] = "生效时为是。"
L["Is Not Up"] = "未生效"
L["Yes while it is not up."] = "未生效时为是。"
L["Ticking"] = "正在跳"
L["Yes while it is up, the same as Is Up."] = "生效时为是，与“生效”相同。"
L["Refreshable"] = "可刷新"
L["Yes when it is not up, or has less than 30 percent of its duration left."] =
    "未生效，或剩余时间不到持续时间的百分之三十时为是。"
L["%s can be refreshed"] = "可以刷新%s"
L["%s cannot be refreshed yet"] = "还不能刷新%s"
L["At Max Stacks"] = "已达最大层数"
L["Yes while it has the most stacks it can have."] = "达到最大层数时为是。"
L["%s has all its stacks"] = "%s已叠满"
L["%s does not have all its stacks"] = "%s未叠满"
L["Stack Percent"] = "层数百分比"
L["Its stacks as a share of the most it can have."] = "当前层数占最大层数的比例。"
L["Value"] = "值"
L["The number the effect carries; 0 while it is not up."] = "效果带有的数值；未生效时为 0。"
L["Value of All Stacks"] = "全部层数的值"
L["Its value times its stacks."] = "它的值乘以层数。"
L["Time Left"] = "剩余时间"
L["The time until it ends; 0 while it is not up."] = "距离结束的时间；未生效时为 0。"
L["Duration"] = "持续时间"
L["How long it lasts in full."] = "总共持续多久。"
L["Time to Refreshable"] = "距可刷新的时间"
L["The time until less than 30 percent of its duration is left."] =
    "距离剩余时间不到持续时间百分之三十还有多久。"
L["Time to Next Tick"] = "距下一跳的时间"
L["The time until it ticks again; 3600 while it is not up."] = "距离下次跳还有多久；未生效时为 3600。"
L["Yes while it is on your target."] = "在你的目标身上时为是。"
L["Yes while it is not on your target."] = "不在你的目标身上时为是。"
L["The time until it ticks again; 0 while it is not up."] = "距离下次跳还有多久；未生效时为 0。"
L["Full Duration"] = "完整持续时间"
L["How long a fresh one lasts."] = "新施加的效果持续多久。"
L["Damage Multiplier"] = "伤害倍率"
L["How much your bonuses raised its damage when you applied it; 0 while it is not up."] =
    "施加时你的加成把它的伤害提高了多少；未生效时为 0。"
L["Charges"] = "充能次数"
L["The charges you have now."] = "你当前的充能次数。"
L["Max Charges"] = "最大充能次数"
L["The most charges it can hold."] = "最多能存多少次充能。"
L["Recharge Time"] = "充能时间"
L["How long one charge takes to come back."] = "恢复一次充能需要多久。"
L["Time to Max Charges"] = "距充能全满的时间"
L["The time until every charge is back."] = "距离全部充能恢复还有多久。"
L["Charges with Progress"] = "带进度的充能次数"
L["The charges you have, plus how much of the next one is back, such as 1.5."] =
    "你的充能次数，加上下一次已恢复的部分，例如 1.5。"
L["Ready"] = "就绪"
L["Yes when it is off cooldown, or when you do not know it; no while it is switched off."] =
    "不在冷却中，或你尚未学会它时为是；它被关闭时为否。"
L["Expected Time Left"] = "预计剩余时间"
L["The time until it is ready, at the speed its cooldown has run so far."] =
    "按目前的冷却速度，距离就绪还有多久。"
L["Expected Length"] = "预计时长"
L["How long its cooldown lasts, at the speed it has run so far."] =
    "按目前的冷却速度，冷却总共需要多久。"
L["Cooldown Length"] = "冷却时长"
L["How long its cooldown lasts in full."] = "冷却总共需要多久。"
L["Known"] = "已学会"
L["Yes when you have learned it."] = "你已学会它时为是。"
L["Owned"] = "已拥有"
L["Yes when you have it and can use it."] = "你拥有它且可以使用时为是。"
L["Cast Time"] = "施法时间"
L["How long it takes to cast; 0 when it is instant."] = "施放需要多久；瞬发时为 0。"
L["%s is instant"] = "%s是瞬发的"
L["%s is not instant"] = "%s不是瞬发的"
L["Time to Die"] = "死亡时间"
L["The time until your target dies, as estimated; 3600 while nothing is known."] =
    "预计你的目标还有多久死亡；未知时为 3600。"
L["Yes when this is true of your target."] = "对你的目标成立时为是。"
L["Health"] = "生命值"
L["Its health from 0 to 100, as estimated."] = "它的预计生命值，从 0 到 100。"
L["Max Health"] = "最大生命值"
L["Always 100: the game hides the real number."] = "始终为 100：游戏隐藏了真实数值。"
L["Health Percent"] = "生命值百分比"
L["Its health as a percentage of its full health."] = "当前生命值占最大生命值的百分比。"
L["%s was your last cast"] = "%s是你上一次施放的技能"
L["%s was not your last cast"] = "%s不是你上一次施放的技能"
L["Out"] = "在场"
L["Yes while your pet is out."] = "你的宠物在场时为是。"
L["Length"] = "时长"
L["How long your global cooldown lasts now."] = "你现在的公共冷却有多长。"
L["One Pet Is Out"] = "某个宠物在场"
L["Yes while the pet of that name is out."] = "该名称的宠物在场时为是。"
L["Buff"] = "增益效果"
L["An effect on you."] = "你身上的效果。"
L["Cast by You"] = "由你施放"
L["Yes when you cast it."] = "由你施放时为是。"
L["%s was cast by you"] = "%s由你施放"
L["%s was not cast by you"] = "%s不是由你施放"
L["Can Trigger"] = "可以触发"
L["Yes when enough time has passed for it to trigger again."] =
    "距上次触发已经够久，可以再次触发时为是。"
L["%s can trigger again"] = "%s可以再次触发"
L["%s cannot trigger again yet"] = "%s还不能再次触发"
L["Time to Next Trigger"] = "距下次触发的时间"
L["The time until it can trigger again."] = "距离可以再次触发还有多久。"
L["Cooldown Left"] = "剩余冷却"
L["The time until the ability of the same name is ready."] = "距离同名技能就绪还有多久。"
L["Last Gained"] = "上次获得"
L["When you last gained it, counted from the start of combat."] =
    "你上次获得它的时间，从战斗开始算起。"
L["Last Ended"] = "上次结束"
L["When it last ended, counted from the start of combat."] = "它上次结束的时间，从战斗开始算起。"
L["Debuff"] = "减益效果"
L["An effect on your target."] = "你的目标身上的效果。"
L["Damage over Time"] = "持续伤害"
L["An effect on your target, the same as Debuff."] = "你的目标身上的效果，与“减益效果”相同。"
L["Enemies with Debuff"] = "带有减益效果的敌人"
L["How many enemies have your effect on them."] = "有多少敌人身上带有你的效果。"
L["Cooldown"] = "冷却"
L["When an ability is ready again."] = "技能何时再次就绪。"
L["The time until it is ready; 0 when it is."] = "距离就绪还有多久；已就绪时为 0。"
L["Ability"] = "技能"
L["One of your abilities: what it costs, how long it takes, and whether you can use it."] =
    "你的一个技能：消耗多少，需要多久，以及你能否使用。"
L["Switched Off"] = "已关闭"
L["Yes when it is switched off in the options or by a toggle."] = "在选项中或被开关关闭时为是。"
L["%s is switched off"] = "%s已关闭"
L["%s is not switched off"] = "%s未关闭"
L["Ready to Use"] = "可以使用"
L["Yes when you can use it now; one that costs energy or focus counts when it will be ready within the forecast."] =
    "你现在就能使用它时为是；消耗能量或集中值的技能，只要会在预测时间内就绪也算。"
L["%s is usable soon enough"] = "%s很快就能使用"
L["%s is not usable soon enough"] = "%s不能很快使用"
L["In Range"] = "在范围内"
L["Yes when your target is in its range, or it has none."] =
    "你的目标在它的范围内，或它没有范围限制时为是。"
L["Your target is in range of %s"] = "你的目标在%s的范围内"
L["Your target is out of range of %s"] = "你的目标在%s的范围外"
L["In Flight"] = "飞行中"
L["Yes while it is on its way to your target."] = "正飞向你的目标时为是。"
L["%s is on its way to your target"] = "%s正飞向你的目标"
L["%s is not on its way to your target"] = "%s没有飞向你的目标"
L["Being Used"] = "使用中"
L["Yes while you cast it, and until the global cooldown it started ends."] =
    "从你施放它开始，直到它触发的公共冷却结束，期间为是。"
L["You are using %s"] = "你正在使用%s"
L["You are not using %s"] = "你没有在使用%s"
L["Being Channeled"] = "引导中"
L["Yes while you channel it."] = "你引导它时为是。"
L["You are channeling %s"] = "你正在引导%s"
L["You are not channeling %s"] = "你没有在引导%s"
L["Cost"] = "消耗"
L["What it costs you now."] = "你现在使用它的消耗。"
L["Cost as a Negative"] = "以负数表示的消耗"
L["Its cost as a number below 0."] = "以小于 0 的数字表示它的消耗。"
L["Damage"] = "伤害"
L["The damage the class module gives it; 1 when it gives none."] =
    "职业模块给出的伤害；没有给出时为 1。"
L["Critical Strike Chance"] = "爆击几率"
L["The chance that it strikes critically."] = "它造成爆击的几率。"
L["Time to Use"] = "使用时间"
L["Its cast time or its global cooldown, whichever is longer."] = "施法时间和公共冷却中较长的一个。"
L["Time Until Used"] = "距使用完毕的时间"
L["The time until its cast and its global cooldown are over; 0 while you do not use it."] =
    "距离施放和公共冷却都结束还有多久；没有使用时为 0。"
L["Channel Time Left"] = "引导剩余时间"
L["The time until your channel of it ends; 0 while you do not channel it."] =
    "距离你的引导结束还有多久；没有引导时为 0。"
L["Travel Time"] = "飞行时间"
L["How long it flies to your target."] = "飞到你的目标需要多久。"
L["Time to Hit"] = "距命中的时间"
L["The time until it reaches your target; 0 while it is not in flight."] =
    "距离命中你的目标还有多久；不在飞行中时为 0。"
L["Effect Time Left"] = "效果剩余时间"
L["The time its effect has left on your target."] = "它的效果在你的目标身上还剩多久。"
L["Global Cooldown"] = "公共冷却"
L["The global cooldown it starts."] = "它触发的公共冷却。"
L["Time to Ready"] = "距可用的时间"
L["The time until you can use it, waiting for its cost too; 999 when you cannot."] =
    "距离你能使用它还有多久，包括等待资源；无法使用时为 999。"
L["The time until its cooldown ends."] = "距离冷却结束还有多久。"
L["Time Since Use"] = "距上次使用的时间"
L["The time since you last used it."] = "距离你上次使用它过了多久。"
L["Last Used"] = "上次使用"
L["When you last used it, counted from the start of combat."] = "你上次使用它的时间，从战斗开始算起。"
L["Talent"] = "天赋"
L["One of your talents."] = "你的一个天赋。"
L["Taken"] = "已选择"
L["Yes when you have at least one point in it."] = "至少投入一点时为是。"
L["You have the talent %s"] = "你有天赋%s"
L["You do not have the talent %s"] = "你没有天赋%s"
L["Rank"] = "等级"
L["Your points in it; 0 when you have none."] = "你投入的点数；没有投入时为 0。"
L["Setting"] = "设置"
L["An option of your specialization, as you set it."] = "你的专精的一个选项，取你设置的值。"
L["Variable"] = "变量"
L["A value this priority works out itself, in its Set Variable entries."] =
    "此优先级在“设置变量”条目中自行计算的值。"
L["Toggle"] = "开关"
L["One of the Hekili switches, such as Cooldowns."] = "Hekili 的一个开关，例如爆发。"
L["Rotation Window"] = "循环窗口"
L["A stretch of time the priority opens and closes itself, with steps in order."] =
    "由优先级自行打开和关闭的一段时间，其中的步骤按顺序进行。"
L["Open"] = "打开"
L["Yes while it is open."] = "打开时为是。"
L["Closed"] = "关闭"
L["Yes while it is closed."] = "关闭时为是。"
L["Finished"] = "已完成"
L["Yes when it is open and all its steps are done."] = "窗口打开且所有步骤都已完成时为是。"
L["The window %s is finished"] = "窗口%s已完成"
L["The window %s is not finished"] = "窗口%s未完成"
L["The time until it closes; 0 while it is closed."] = "距离关闭还有多久；关闭时为 0。"
L["Time Open"] = "已打开时间"
L["How long it has been open."] = "已经打开了多久。"
L["Step"] = "步骤"
L["The number of the step that comes next; 0 while it is closed."] = "下一步的编号；关闭时为 0。"
L["Next Step"] = "下一步"
L["Yes when this ability is the step that comes next."] = "此技能是下一步时为是。"
L["%2$s is next in the window %1$s"] = "%2$s是窗口%1$s的下一步"
L["%2$s is not next in the window %1$s"] = "%2$s不是窗口%1$s的下一步"
L["Last Ability"] = "上一个技能"
L["Yes when this was the last ability you used. With a number, so many uses back: 1 is the last."] =
    "这是你上一个使用的技能时为是。带数字时表示往前数第几个：1 为最近一个。"
L["Last on Global Cooldown"] = "上一个占用公共冷却的技能"
L["The same as Last Ability, counting only abilities on the global cooldown."] =
    "与“上一个技能”相同，但只计算占用公共冷却的技能。"
L["%s was your last cast on the global cooldown"] = "%s是你上一次施放的占用公共冷却的技能"
L["%s was not your last cast on the global cooldown"] = "%s不是你上一次施放的占用公共冷却的技能"
L["Last off Global Cooldown"] = "上一个不占公共冷却的技能"
L["The same as Last Ability, counting only abilities off the global cooldown."] =
    "与“上一个技能”相同，但只计算不占用公共冷却的技能。"
L["%s was your last cast off the global cooldown"] = "%s是你上一次施放的不占公共冷却的技能"
L["%s was not your last cast off the global cooldown"] = "%s不是你上一次施放的不占公共冷却的技能"
L["Target"] = "目标"
L["The enemy you have targeted."] = "你当前选中的敌人。"
L["Exists"] = "存在"
L["Yes when you have a target."] = "你有目标时为是。"
L["You have a target"] = "你有目标"
L["You have no target"] = "你没有目标"
L["Close By"] = "在附近"
L["Yes when your target is within about 8 yd, or when its distance is not known."] =
    "你的目标在大约 8 码以内，或距离未知时为是。"
L["Your target is close by"] = "你的目标在附近"
L["Your target is not close by"] = "你的目标不在附近"
L["Casting"] = "正在施法"
L["Yes while your target casts a spell you can interrupt."] =
    "你的目标正在施放可以打断的法术时为是。"
L["Your target is casting a spell you can interrupt"] = "你的目标正在施放可以打断的法术"
L["Your target is not casting a spell you can interrupt"] = "你的目标没有在施放可以打断的法术"
L["Moving"] = "移动中"
L["Yes while your target moves; no in combat, where the game hides it."] =
    "你的目标移动时为是；战斗中为否，因为游戏会隐藏它。"
L["Your target is moving"] = "你的目标正在移动"
L["Your target is not moving"] = "你的目标没有移动"
L["Time to Die Known"] = "死亡时间已知"
L["Yes when there is an estimate of when your target dies."] = "能预计你的目标何时死亡时为是。"
L["It is known when your target dies"] = "已知你的目标何时死亡"
L["It is not known when your target dies"] = "未知你的目标何时死亡"
L["Targets You"] = "以你为目标"
L["Yes while your target has you as its target."] = "你的目标以你为目标时为是。"
L["Your target is targeting you"] = "你的目标正以你为目标"
L["Your target is not targeting you"] = "你的目标没有以你为目标"
L["Is a Boss"] = "是首领"
L["Your target is a boss"] = "你的目标是首领"
L["Your target is not a boss"] = "你的目标不是首领"
L["Is Not a Boss"] = "不是首领"
L["Yes when your target is not a boss."] = "你的目标不是首领时为是。"
L["Is Dead"] = "已死亡"
L["Your target is dead"] = "你的目标已死亡"
L["Your target is not dead"] = "你的目标没有死亡"
L["Is a Training Dummy"] = "是训练假人"
L["Your target is a training dummy"] = "你的目标是训练假人"
L["Your target is not a training dummy"] = "你的目标不是训练假人"
L["Is a Player"] = "是玩家"
L["Your target is a player"] = "你的目标是玩家"
L["Your target is not a player"] = "你的目标不是玩家"
L["Is Friendly"] = "是友方"
L["Your target is friendly"] = "你的目标是友方"
L["Your target is not friendly"] = "你的目标不是友方"
L["Is in Your Party"] = "在你的队伍中"
L["Your target is in your party"] = "你的目标在你的队伍中"
L["Your target is not in your party"] = "你的目标不在你的队伍中"
L["Is in Your Raid"] = "在你的团队中"
L["Your target is in your raid"] = "你的目标在你的团队中"
L["Your target is not in your raid"] = "你的目标不在你的团队中"
L["Is a Demon"] = "是恶魔"
L["Your target is a demon"] = "你的目标是恶魔"
L["Your target is not a demon"] = "你的目标不是恶魔"
L["Is Undead"] = "是亡灵"
L["Your target is undead"] = "你的目标是亡灵"
L["Your target is not undead"] = "你的目标不是亡灵"
L["Creature Type"] = "生物类型"
L["What your target is, as a word such as 'beast'; 'unknown' while the game hides it."] =
    "你的目标属于哪一类，用 'beast' 这样的词表示；游戏隐藏它时为 'unknown'。"
L["Class"] = "职业"
L["The class of your target, when it is a player."] = "你的目标是玩家时的职业。"
L["Level"] = "等级"
L["The level of your target."] = "你的目标的等级。"
L["Other Enemies"] = "其他敌人"
L["How many enemies there are besides your target."] = "除你的目标外还有多少敌人。"
L["NPC ID"] = "NPC ID"
L["The number the game knows this kind of enemy by."] = "游戏用来识别这类敌人的编号。"
L["Distance"] = "距离"
L["About how many yards away your target is: the middle of the measured range."] =
    "你的目标大约在多少码外：取测得范围的中间值。"
L["Nearest Distance"] = "最近距离"
L["Your target is at least this many yards away."] = "你的目标至少在这么多码外。"
L["Farthest Distance"] = "最远距离"
L["Your target is at most this many yards away."] = "你的目标最多在这么多码外。"
L["Within %s"] = "%s以内"
L["Yes when your target is at most this many yards away, or when its distance is not known."] =
    "你的目标最多在这么多码外，或距离未知时为是。"
L["Your target is within %s yd"] = "你的目标在%s码以内"
L["Your target may be farther than %s yd"] = "你的目标可能超过%s码远"
L["Outside %s"] = "%s以外"
L["Yes when your target is at least this many yards away, or when its distance is not known."] =
    "你的目标至少在这么多码外，或距离未知时为是。"
L["Your target is %s yd away or more"] = "你的目标在%s码或更远处"
L["Your target may be closer than %s yd"] = "你的目标可能不到%s码远"
L["From %s to %s Away"] = "距离%s到%s"
L["Yes when your target is this many yards away, or when its distance is not known."] =
    "你的目标在这个码数范围，或距离未知时为是。"
L["Your target is %s to %s yd away"] = "你的目标在%s到%s码处"
L["Your target may be closer than %s yd or farther than %s yd"] = "你的目标可能不到%s码远，或超过%s码远"
L["Time to %s%% Health"] = "距%s%%生命值的时间"
L["The time until the health of your target falls this low, as estimated."] =
    "预计你的目标的生命值降到这么低还有多久。"
L["Effect on It"] = "目标身上的效果"
L["Pet"] = "宠物"
L["Your pet, or one of your pets by its name."] = "你的宠物，或按名称指定的一个宠物。"
L["Alive"] = "存活"
L["Yes while your pet is out and alive."] = "你的宠物在场且存活时为是。"
L["Your pet is alive"] = "你的宠物存活"
L["Your pet is not alive"] = "你的宠物没有存活"
L["Dead"] = "死亡"
L["Yes while your pet is dead."] = "你的宠物死亡时为是。"
L["Your pet is dead"] = "你的宠物已死亡"
L["Your pet is not dead"] = "你的宠物没有死亡"
L["Mana"] = "法力值"
L["The mana your pet has."] = "你的宠物的法力值。"
L["Rage"] = "怒气"
L["The rage your pet has."] = "你的宠物的怒气。"
L["Pet Focus"] = "宠物集中值"
L["The focus your pet has."] = "你的宠物的集中值。"
L["Energy"] = "能量"
L["The energy your pet has."] = "你的宠物的能量。"
L["One Pet Is Not Out"] = "某个宠物不在场"
L["Yes while the pet of that name is not out."] = "该名称的宠物不在场时为是。"
L["Time Left for One Pet"] = "某个宠物的剩余时间"
L["The time until the pet of that name leaves."] = "距离该名称的宠物离开还有多久。"
L["Count of One Pet"] = "某个宠物的数量"
L["How many pets of that name are out."] = "有多少个该名称的宠物在场。"
L["The short cooldown most abilities share."] = "大多数技能共用的短暂冷却。"
L["The time until your global cooldown ends; 0 when it is over."] =
    "距离你的公共冷却结束还有多久；已结束时为 0。"
L["The global cooldown is over"] = "公共冷却已结束"
L["The global cooldown is not over"] = "公共冷却尚未结束"
L["For This Entry"] = "对此条目"
L["How long the global cooldown of this entry's ability lasts."] = "此条目的技能的公共冷却有多长。"
L["Enemies"] = "敌人"
L["How many enemies you fight now. The modes for one target count 1; AoE counts at least 3, or your specialization's own number."] =
    "你正在与多少敌人战斗。单目标的模式按 1 计算；AOE 至少按 3 计算，或按你的专精自己的数量计算。"
L["Combat Time"] = "战斗时间"
L["The time since combat started; 0 out of combat."] = "战斗开始后经过的时间；不在战斗中时为 0。"
L["You are not in combat"] = "你不在战斗中"
L["You are in combat"] = "你在战斗中"
L["Fight Time Left"] = "战斗剩余时间"
L["The time until the fight ends, as estimated; a very high number while nothing is known."] =
    "预计距离战斗结束还有多久；未知时为一个很大的数。"
L["Fight Time Left Known"] = "战斗剩余时间已知"
L["Yes when there is an estimate of when the fight ends."] = "能预计战斗何时结束时为是。"
L["It is known when the fight ends"] = "已知战斗何时结束"
L["It is not known when the fight ends"] = "未知战斗何时结束"
L["You Are Moving"] = "你正在移动"
L["Yes while your character moves."] = "你的角色移动时为是。"
L["You are moving"] = "你正在移动"
L["You are standing still"] = "你站着不动"
L["Amount"] = "数值"
L["The best guess of what you have now. The game hides most resources."] =
    "对你当前数值的最佳估计。游戏会隐藏大多数资源。"
L["Percent"] = "百分比"
L["The best guess of what you have, as a percentage of your maximum."] =
    "对你当前数值的最佳估计，以占最大值的百分比表示。"
L["One of your resources. The game hides most of them, so there is a lowest, a highest and a best guess."] =
    "你的一种资源。游戏会隐藏大多数资源，所以有最低值、最高值和最佳估计。"
L["Lowest Amount"] = "最低数值"
L["The least you can have now. Test this one before you spend, so the ability never comes up short."] =
    "你现在可能拥有的最低值。消耗资源前请检测此值，这样就不会资源不足。"
L["Highest Amount"] = "最高数值"
L["The most you can have now. Test this one before you gain, so nothing goes to waste."] =
    "你现在可能拥有的最高值。获得资源前请检测此值，这样就不会浪费。"
L["Maximum"] = "最大值"
L["The most you can hold."] = "你最多能拥有多少。"
L["Missing"] = "缺少"
L["How much is missing to your maximum, by the best guess."] = "按最佳估计，距离最大值还差多少。"
L["Regeneration"] = "回复"
L["How much you regenerate per second."] = "你每秒回复多少。"
L["Lowest Percent"] = "最低百分比"
L["The least you can have now, as a percentage of your maximum."] =
    "你现在可能拥有的最低值，以占最大值的百分比表示。"
L["Highest Percent"] = "最高百分比"
L["The most you can have now, as a percentage of your maximum."] =
    "你现在可能拥有的最高值，以占最大值的百分比表示。"
L["Percent Missing"] = "缺少百分比"
L["How much is missing, as a percentage of your maximum."] = "还差多少，以占最大值的百分比表示。"
L["Is Known"] = "已知"
L["Yes while its value can be read. Health counts as full while it cannot."] =
    "能读取它的值时为是。无法读取时，生命值按满血计算。"
L["The value of %s is known"] = "%s的值已知"
L["The value of %s is not known"] = "%s的值未知"
L["Time to Maximum"] = "距最大值的时间"
L["The time until you are at your maximum."] = "距离达到最大值还有多久。"
L["Time to %s"] = "距%s的时间"
L["The time until you have this much."] = "距离你拥有这么多还有多久。"
L["Totems"] = "图腾"
L["Fire Totem"] = "火焰图腾"
L["Yes while your fire totem stands."] = "你的火焰图腾存在时为是。"
L["Your fire totem is up"] = "你的火焰图腾存在"
L["Your fire totem is not up"] = "你的火焰图腾不存在"
L["Fire Totem Time Left"] = "火焰图腾剩余时间"
L["The time until your fire totem is gone."] = "距离你的火焰图腾消失还有多久。"
L["Earth Totem"] = "大地图腾"
L["Yes while your earth totem stands."] = "你的大地图腾存在时为是。"
L["Your earth totem is up"] = "你的大地图腾存在"
L["Your earth totem is not up"] = "你的大地图腾不存在"
L["Earth Totem Time Left"] = "大地图腾剩余时间"
L["The time until your earth totem is gone."] = "距离你的大地图腾消失还有多久。"
L["Water Totem"] = "水图腾"
L["Yes while your water totem stands."] = "你的水图腾存在时为是。"
L["Your water totem is up"] = "你的水图腾存在"
L["Your water totem is not up"] = "你的水图腾不存在"
L["Water Totem Time Left"] = "水图腾剩余时间"
L["The time until your water totem is gone."] = "距离你的水图腾消失还有多久。"
L["Air Totem"] = "空气图腾"
L["Yes while your air totem stands."] = "你的空气图腾存在时为是。"
L["Your air totem is up"] = "你的空气图腾存在"
L["Your air totem is not up"] = "你的空气图腾不存在"
L["Air Totem Time Left"] = "空气图腾剩余时间"
L["The time until your air totem is gone."] = "距离你的空气图腾消失还有多久。"
L["Your totems, one of each element."] = "你的图腾，每种元素一个。"
L["Main Hand Speed"] = "主手速度"
L["The time between two swings of your main hand."] = "你的主手两次攻击之间的时间。"
L["Weapon Swings"] = "武器攻击"
L["Off Hand Speed"] = "副手速度"
L["The time between two swings of your off hand; 0 with no weapon there."] =
    "你的副手两次攻击之间的时间；没有副手武器时为 0。"
L["The time until your channel ends; 0 while you do not channel."] =
    "距离你的引导结束还有多久；没有引导时为 0。"
L["Own Effect Refreshable"] = "自身效果可刷新"
L["Yes when the effect of this entry's ability is not up, or has less than 30 percent of its duration left."] =
    "此条目技能的效果不存在，或剩余时间不足其持续时间的 30% 时为是。"
L["Own Effect Time Left"] = "自身效果剩余时间"
L["The time until the effect of this entry's ability ends; 0 while it is not up."] =
    "此条目技能的效果结束前的时间；效果不存在时为 0。"
L["Own Effect Is Up"] = "自身效果存在"
L["Yes while the effect of this entry's ability is up."] = "此条目技能的效果存在时为是。"
L["Yes in a boss fight, and while your target is a boss."] = "在首领战中，或你的目标是首领时为是。"
L["Combat"] = "战斗"
L["When combat started, on the game's clock; 0 out of combat."] =
    "战斗开始的时刻（游戏时钟）；不在战斗中时为 0。"
L["Your level."] = "你的等级。"
L["Any Of"] = "任意一项"
L["One of the checks is enough. Checks joined with & count as one."] =
    "只要有一项检测成立即可。用 & 连接的检测算作一项。"
L["All Of"] = "全部"
L["Every check must be true."] = "每项检测都必须为真。"
L["Not"] = "非"
L["Turns a check around: true when it is false. Put brackets after it when the check starts with one."] =
    "反转一项检测：检测为假时结果为真。如果检测以括号开头，请在它后面也加上括号。"
L["Only One Of"] = "仅其中一项"
L["True when exactly one of the two is true. Put brackets around both sides."] =
    "两项中正好有一项为真时为真。请给两边都加上括号。"
L["Equal To"] = "等于"
L["True when both sides are the same."] = "两边相同时为真。"
L["Both True or Both False"] = "同真或同假"
L["Compares yes with yes only, never two numbers. Use = to compare numbers."] =
    "只比较是与是，从不比较两个数字。比较数字请用 =。"
L["Not Equal To"] = "不等于"
L["True when the two sides differ."] = "两边不同时为真。"
L["Less Than"] = "小于"
L["True when the left side is smaller."] = "左边较小时为真。"
L["At Most"] = "最多"
L["True when the left side is smaller or the same."] = "左边较小或相同时为真。"
L["More Than"] = "大于"
L["True when the left side is larger."] = "左边较大时为真。"
L["At Least"] = "至少"
L["True when the left side is larger or the same."] = "左边较大或相同时为真。"
L["Plus"] = "加"
L["Adds the two."] = "将两者相加。"
L["Minus"] = "减"
L["Takes the right side away from the left."] = "从左边减去右边。"
L["Times"] = "乘"
L["Multiplies the two."] = "将两者相乘。"
L["Divided By"] = "除以"
L["Divides the left side by the right."] = "用左边除以右边。"
L["Remainder"] = "余数"
L["What is left after dividing the left side by the right. It is not a percentage."] =
    "左边除以右边后剩下的数。它不是百分比。"
L["Larger Of"] = "较大者"
L["Gives the larger of the two. On its left the whole calculation counts, on its right only the next value."] =
    "取两者中较大的一个。左边取整个算式，右边只取紧接着的一个值。"
L["Smaller Of"] = "较小者"
L["Gives the smaller of the two. On its left the whole calculation counts, on its right only the next value."] =
    "取两者中较小的一个。左边取整个算式，右边只取紧接着的一个值。"
L["Without Sign"] = "绝对值"
L["Makes a number below 0 count as one above it."] = "让小于 0 的数按大于 0 的数计算。"
L["Target Swaps"] = "目标切换"
L["Movement"] = "移动"
L["Timing"] = "时机"
L["Channeled Spells"] = "引导法术"
L["The operation decides what it can be."] = "由运算决定它可以是什么。"
L["Enabled"] = "启用"
L["When off, this entry is never recommended."] = "关闭时，永不推荐此条目。"
L["What this entry recommends."] = "此条目推荐的内容。"
L["Action List to Run"] = "要运行的动作列表"
L["The action list this entry runs."] = "此条目运行的动作列表。"
L["Test Conditions Immediately"] = "立即检测条件"
L["The conditions must hold now, not only later in the forecast."] =
    "条件必须现在就满足，而不只是在预测的稍后时间满足。"
L["Additional Immediate Criteria"] = "额外即时条件"
L["Tested first, and it must hold now. Only then are the conditions tested."] =
    "最先检测，且必须现在就满足。满足后才检测条件。"
L["Variable Name"] = "变量名称"
L["The name other entries read it by. Use lower case letters, digits and _."] =
    "其他条目用来读取它的名称。请使用小写字母、数字和 _。"
L["Operation"] = "运算"
L["What happens to the variable. It decides what Value can be."] =
    "对变量进行的操作。它决定“值”可以是什么。"
L["Set Value"] = "设置值"
L["Store the value."] = "存储该值。"
L["Set Value If..."] = "按条件设置值……"
L["Store the value when the conditions hold, else the other value."] =
    "满足条件时存储该值，否则存储另一个值。"
L["Reset to Default"] = "重置为默认"
L["Put the variable back to Value, or to Default when Value is empty."] =
    "将变量恢复为“值”；“值”为空时恢复为“默认”。"
L["Add Value"] = "加上值"
L["Add the value."] = "加上该值。"
L["Subtract Value"] = "减去值"
L["Take the value away."] = "减去该值。"
L["Multiply Value"] = "乘以值"
L["Multiply by the value."] = "乘以该值。"
L["Divide Value"] = "除以值"
L["Divide by the value."] = "除以该值。"
L["Modulo of Value"] = "值取模"
L["Keep the remainder after dividing by the value."] = "保留除以该值后的余数。"
L["Raise Value to X Power"] = "值的 X 次幂"
L["Raise to the power of the value."] = "以该值为指数求幂。"
L["Minimum of Values"] = "取最小值"
L["Keep the smaller of the two."] = "保留两者中较小的一个。"
L["Maximum of Values"] = "取最大值"
L["Keep the larger of the two."] = "保留两者中较大的一个。"
L["Floor of Value"] = "值向下取整"
L["Round down. Uses no value."] = "向下取整。不使用值。"
L["Ceiling of Value"] = "值向上取整"
L["Round up. Uses no value."] = "向上取整。不使用值。"
L["The value to store or to calculate with."] = "要存储或用于计算的值。"
L["Value when Conditions are Not Met"] = "不满足条件时的值"
L["Used instead of Value when the conditions do not hold."] = "不满足条件时代替“值”使用。"
L["Used when Value is empty."] = "“值”为空时使用。"
L["Pool for Next Entry"] = "为下一条目攒资源"
L["Wait until you can afford the next entry, instead of moving on to cheaper ones."] =
    "等到你用得起下一条目，而不是继续看更便宜的条目。"
L["Extra Pooling"] = "额外攒资源"
L["Save up this much more than the next entry costs."] = "在下一条目的消耗之外，再多攒这么多。"
L["Wait Time"] = "等待时间"
L["How long to wait, in seconds."] = "等待多久，以秒为单位。"
L["Potion"] = "药水"
L["The potion to use."] = "要使用的药水。"
L["Buff Name"] = "增益效果名称"
L["The buff to remove."] = "要移除的增益效果。"
L["Action Name"] = "动作名称"
L["The channel to stop."] = "要停止的引导。"
L["Window Name"] = "窗口名称"
L["The rotation window to open or close."] = "要打开或关闭的循环窗口。"
L["Conditions"] = "条件"
L["When this entry may be recommended. Empty means always."] = "何时可以推荐此条目。留空表示始终。"
L["The entry you can use soonest is recommended. When two are ready together, the upper one is."] =
    "推荐你能最早使用的条目。两个条目同时就绪时，推荐上方的那个。"
L["Cycle Targets"] = "切换目标"
L["Recommend a swap when your target has the ability's effect and another enemy does not."] =
    "你的目标身上有该技能的效果，而另一个敌人没有时，推荐切换目标。"
L["Max Cycle Targets"] = "最大切换目标数"
L["Stop swapping once this many enemies have the effect."] =
    "有这么多敌人带有该效果后，不再切换目标。"
L["Target Condition"] = "目标条件"
L["Which enemy this entry is for. If your current target meets this, the entry is for it. If not, but another enemy does, Hekili suggests a target swap. Otherwise the entry is skipped.\n\nVery little can be detected on enemies you are not targeting: health in steps of 5%, an estimated time to die, level, whether it is a boss, and the debuffs you gave an enemy while it was your target. Hekili cannot show which enemy it means, and it does not leave out enemies under crowd control."] =
    "此条目针对哪个敌人。如果你当前的目标满足此条件，条目就针对它。如果不满足，但另一个敌人满足，Hekili 会建议切换目标。否则跳过此条目。\n\n对于不是你目标的敌人，能检测到的信息非常少：以 5% 为一级的生命值、估算的死亡时间、等级、是否为首领，以及你在它是你的目标时施加的减益效果。Hekili 无法显示它指的是哪个敌人，也不会排除受到控制效果的敌人。"
L["Target swaps need Allow Target Swaps and enemy nameplates. Health and time to die are known for up to four other enemies, time to die only after 10 to 25 seconds. If this entry asks for one that is not known, it suggests no swap.\n\nHekili remembers your debuffs, it cannot see them on other enemies. It misses one from an area spell on an enemy you never targeted, and in dungeons it forgets an enemy whose nameplate disappears. It may then suggest a swap to an enemy that still has your debuff."] =
    "切换目标需要开启“允许切换目标”和敌方姓名板。最多能得知另外四个敌人的生命值和死亡时间，其中死亡时间要在 10 到 25 秒后才能得知。如果此条目需要的数值未知，就不会建议切换。\n\nHekili 会记住你的减益效果，但无法在其他敌人身上看到它们。如果范围法术把减益效果施加给从未成为你目标的敌人，Hekili 不会知道；在地下城中，姓名板消失的敌人会被遗忘。这时它可能会建议切换到仍带有你减益效果的敌人。"
L["Other Target Only"] = "仅限其他目标"
L["Recommend this only for another enemy, never for your current target."] =
    "只对其他敌人推荐，从不对你当前的目标推荐。"
L["Cycle Aura"] = "切换目标光环"
L["Swap to a target without this effect, instead of the ability's own."] =
    "切换到没有此效果的目标，而不是按技能自身的效果判断。"
L["Check Movement"] = "检查移动"
L["Recommend this only while your movement matches the setting below it."] =
    "只有你的移动状态与下方设置一致时才推荐。"
L["Whether you must move or stand still for this entry."] = "此条目要求你移动还是站着不动。"
L["Only while you move."] = "仅在你移动时。"
L["Stationary"] = "静止"
L["Only while you stand still."] = "仅在你站着不动时。"
L["Use Off GCD"] = "公共冷却期间可用"
L["Can be recommended while the global cooldown runs."] = "公共冷却期间也可以推荐。"
L["Use While Casting"] = "施法时可用"
L["Can be recommended while you cast."] = "施法时也可以推荐。"
L["Only an instant ability can. One with a cast time still waits for your cast to end."] =
    "只有瞬发技能可以。有施法时间的技能仍要等你施法结束。"
L["During Channel"] = "引导期间"
L["Only while you channel, and only for an ability that can be used during a channel."] =
    "仅在你引导时，且仅限可以在引导期间使用的技能。"
L["Entry Cooldown"] = "条目冷却"
L["After you use the ability in combat, wait this long before this entry recommends it again."] =
    "在战斗中使用该技能后，等待这么久，此条目才会再次推荐它。"
L["Sync With"] = "同步于"
L["Wait until this ability is ready too."] = "等到此技能也就绪。"
L["Max Energy"] = "最大能量"
L["Wait until you have enough energy for the ability's full bonus."] =
    "等到你有足够的能量获得该技能的全部加成。"
L["Focus Tier"] = "焦点等级"
L["Timeline"] = "时间轴"
L["Lets the entry take the Now circle of the Timeline style early. 1 goes first; 0 is off."] =
    "让此条目提前占据时间轴样式的当前圆圈。1 最优先；0 为关闭。"
L["Chain Channel"] = "连续引导"
L["Recommend it again once only its last tick is left, instead of after it ends."] =
    "只剩最后一跳时就再次推荐它，而不是等它结束之后。"
L["Early Chain Condition"] = "提前连续引导条件"
L["While this holds, the channel may start again at any tick, not only the last."] =
    "满足时，可以在任意一跳重新引导，而不只是最后一跳。"
L["Interrupt Channel"] = "打断引导"
L["Another entry may stop this channel at a tick."] = "其他条目可以在某一跳时停止此引导。"
L["Interrupt Condition"] = "打断条件"
L["Another entry may stop this channel at a tick, or when the global cooldown ends, while this holds."] =
    "满足时，其他条目可以在某一跳时或公共冷却结束时停止此引导。"
L["Interrupt at Once"] = "立即打断"
L["Stop the channel as soon as the condition holds, without waiting for a tick."] =
    "一旦满足条件就停止引导，不等下一跳。"
L["Any Entry Interrupts"] = "任意条目可打断"
L["Any entry above it in the whole priority may stop this channel at once. No effect beside Interrupt Condition, or while Interrupt Channel holds."] =
    "整个优先级中位于它上方的任意条目都可以立即停止此引导。与“打断条件”一起使用，或“打断引导”成立时无效。"
L["Label"] = "标签"
L["Text on the recommendation, while its condition holds."] = "满足其条件时，显示在推荐上的文字。"
L["Label Condition"] = "标签条件"
L["The label shows only while this is true. Empty means always."] =
    "仅在此条件为真时显示标签。留空表示始终。"
L["Icon"] = "图标"
L["Shown instead of the ability's own icon, while its condition holds: a texture file ID or a path."] =
    "满足其条件时，代替技能自身图标显示：材质文件 ID 或路径。"
L["Spell, spell:ID, item:ID or file ID"] = "法术、spell:ID、item:ID 或文件 ID"
L["Icon Condition"] = "图标条件"
L["The icon shows only while this is true. Empty means always."] =
    "仅在此条件为真时显示图标。留空表示始终。"
L["Caption"] = "说明文字"
L["A short text on the icon, up to 20 characters."] = "图标上的简短文字，最多 20 个字符。"
L["Description"] = "描述"
L["Shown when you pause and point at the icon."] = "暂停并指向图标时显示。"
L["Use Ability"] = "使用技能"
L["Recommends an ability or an item when its conditions hold."] = "满足条件时推荐一个技能或物品。"
L["Call Action List"] = "调用动作列表"
L["Goes through another action list, then goes on here, unless something in it can be used at once."] =
    "查看另一个动作列表，然后在这里继续，除非其中有立即可用的内容。"
L["Run Action List"] = "运行动作列表"
L["Goes through another action list and does not come back. The entries below are skipped."] =
    "查看另一个动作列表，不再回来。下方的条目会被跳过。"
L["Set Variable"] = "设置变量"
L["Works out a value that other entries can use in their conditions."] =
    "计算一个值，供其他条目在条件中使用。"
L["Pool Resource"] = "攒资源"
L["Holds back the entries below it to save up a resource, while its conditions hold."] =
    "满足条件时，暂缓下方的条目以积攒资源。"
L["Wait"] = "等待"
L["Recommends nothing for a moment, then goes on."] = "暂时不推荐任何内容，然后继续。"
L["Use Potion"] = "使用药水"
L["Recommends the potion you choose."] = "推荐你选择的药水。"
L["Cancel Buff"] = "取消增益效果"
L["Recommends that you remove one of your buffs."] = "推荐你移除自己的一个增益效果。"
L["Cancel Action"] = "取消动作"
L["Lets the entries below stop the channel you name."] = "允许下方的条目停止你指定的引导。"
L["Open Window"] = "打开窗口"
L["Opens a rotation window, so that entries can test whether it is open."] =
    "打开一个循环窗口，供条目检测它是否打开。"
L["Close Window"] = "关闭窗口"
L["Closes a rotation window before its time is up."] = "在时间结束前关闭一个循环窗口。"
L["Other"] = "其他"
L["A line such as a sequence. Only its conditions can be changed here. Change the rest in the text of the priority."] =
    "例如序列这样的行。此处只能修改其条件，其余部分请在优先级的文本中修改。"
L["Yes/No"] = "是/否"
L["Number"] = "数字"
L["Whole Number"] = "整数"
L["Seconds"] = "秒"
L["Text"] = "文本"
L["In seconds."] = "以秒为单位。"
L["Counts targets."] = "统计目标数。"
L["In points of the resource."] = "以资源点数为单位。"
L["All of these are true:"] = "以下全部为真："
L["Any of these is true:"] = "以下任意一项为真："
L["None of these is true:"] = "以下没有一项为真："
L["Not all of these are true:"] = "以下并非全部为真："
L["(automatic group)"] = "（自动分组）"
L["Always"] = "始终"
L["Must be a number."] = "必须是数字。"
L["Must be a whole number."] = "必须是整数。"
L["Must be a number of %s or more."] = "必须是不小于%s的数字。"
L["Must be a number over %s."] = "必须是大于%s的数字。"
L["Must be a number of %s or less."] = "必须是不大于%s的数字。"
L["Must be a number from %s to %s."] = "必须是从%s到%s的数字。"
L["Must be a whole number of %s or more."] = "必须是不小于%s的整数。"
L["Must be a whole number over %s."] = "必须是大于%s的整数。"
L["Must be a whole number of %s or less."] = "必须是不大于%s的整数。"
L["Must be a whole number from %s to %s."] = "必须是从%s到%s的整数。"
L["Now %s: must be a whole number to have an effect."] = "当前为%s：必须是整数才会生效。"
L["Now %s: must be %s or more to have an effect."] = "当前为%s：必须不小于%s才会生效。"
L["Now %s: must be over %s to have an effect."] = "当前为%s：必须大于%s才会生效。"
L["Now %s: must be %s or less to have an effect."] = "当前为%s：必须不大于%s才会生效。"
L["Now %s: must be from %s to %s to have an effect."] = "当前为%s：必须从%s到%s才会生效。"
L["A check is missing before %s."] = "%s前面缺少一项检测。"
L["A check is missing at the end."] = "末尾缺少一项检测。"
L["A number is missing."] = "缺少一个数字。"
L["A number is missing after %s."] = "%s后面缺少一个数字。"
L["A number is missing before %s."] = "%s前面缺少一个数字。"
L["Something is missing before %s. Join two checks with & or |."] =
    "%s前面缺少内容。请用 & 或 | 连接两项检测。"
L["This bracket is never closed. Add ) where it ends."] =
    "这个括号没有关闭。请在它结束的地方加上 )。"
L["This bracket closes nothing. Remove it, or add ( before it."] =
    "这个括号没有对应的开头。请删除它，或在它前面加上 (。"
L["Hekili cannot read %s here. Put the part it belongs to in brackets."] =
    "Hekili 无法在此处读取%s。请给它所属的部分加上括号。"
L["Hekili cannot read this 'not'. Write ! and put the check in brackets."] =
    "Hekili 无法读取这个 'not'。请写成 !，并给检测加上括号。"
L["Hekili cannot read %s. Remove it."] = "Hekili 无法读取%s。请删除它。"
L["Unknown name here: %s. Check its spelling."] = "此处有未知名称：%s。请检查拼写。"
L["The Not belongs to the bracket alone here. Put the whole check in brackets."] =
    "这里的“非”只作用于括号。请给整项检测加上括号。"
L["The Not belongs to the name alone here. Put the whole check in brackets."] =
    "这里的“非”只作用于名称。请给整项检测加上括号。"
L["== never compares two numbers. Use = instead."] = "== 从不比较两个数字。请改用 =。"
L["A yes/no never equals a number. Use the name alone, or ! before it."] =
    "是/否从不等于数字。请只写名称，或在它前面加上 !。"
L["This calculation is always true here, also when it is 0. Compare it with a number."] =
    "此算式在这里始终为真，即使结果为 0 也一样。请将它与数字比较。"
L["^ beside other operators is not read as it looks. Put each side in brackets."] =
    "^ 与其他运算符相邻时，实际读法与看上去不同。请给每一边加上括号。"
L["%s is not allowed here."] = "这里不允许使用%s。"
L["A bracket is never closed in this entry. Add ) where it ends."] =
    "此条目中有括号没有关闭。请在它结束的地方加上 )。"
L["Focus Tier must be a whole number of 0 or more, not %s."] =
    "焦点等级必须是不小于 0 的整数，不能是%s。"
L["There is no action list %s."] = "没有动作列表%s。"
L["No entry runs the action list %s."] = "没有条目运行动作列表%s。"
L["Import switches this entry off. Take these out of its text: %s."] =
    "导入会禁用此条目。请从其文本中删除：%s。"
L["A rotation window takes no conditions. With them it stops working when you press Accept."] =
    "循环窗口不能带有条件。加上条件后，点击“接受”它就会停止工作。"
L["Import switches this entry off: no entry sets up the rotation window %s."] =
    "导入会禁用此条目：没有条目设置循环窗口%s。"
L["Caption text should be 20 characters or less."] = "说明文字不应超过 20 个字符。"
L["Choose something for %s."] = "请为%s选择内容。"
L["This is no entry. Begin it with actions+=/ or actions.list+=/ and an ability."] =
    "这不是条目。请以actions+=/或actions.list+=/加技能开头。"
L["Hekili does not know this and skips it."] = "Hekili不认识此项，会跳过它。"
L["An ability is missing after the =."] = "=后面缺少技能。"
L["Too short"] = "太短"
L["Letters, digits and _ only"] = "只能使用字母、数字和 _"
L["Name already used"] = "名称已被使用"
L["Only one entry can set up the rotation window %s."] = "只能有一个条目设置循环窗口%s。"
L["No icon found. The ability's own icon is shown."] = "未找到图标。显示技能自己的图标。"
L["Hekili cannot read this Target Condition. The entry uses only its Conditions. If it has none, it is skipped."] =
    "Hekili 无法读取此目标条件。条目只使用其条件；若没有条件，则跳过该条目。"
L["This Target Condition has no effect: Hekili cannot compare enemies."] =
    "此目标条件无效：Hekili 无法比较敌人。"
L["This entry never suggests a target swap: Hekili cannot check %s for another enemy."] =
    "此条目从不建议切换目标：Hekili 无法检查另一个敌人的 %s。"
L["This entry never suggests a target swap: its ability is not aimed at one enemy, or Hekili cannot check whether it works on another enemy."] =
    "此条目从不建议切换目标：其技能并非针对单个敌人，或 Hekili 无法检查它对另一个敌人是否有效。"
L["Hekili knows another enemy's health only in steps of 5%. Use a multiple of 5."] =
    "Hekili 只能以 5% 为一级得知另一个敌人的生命值。请使用 5 的倍数。"
L["%s sec"] = "%s秒"
L["The value of %s"] = "%s的值"
L["A yes/no condition."] = "一项是/否条件。"
L["A number or a yes/no."] = "数字或是/否。"
L["Category"] = "分类"
L["Property"] = "属性"
L["Keyword"] = "关键字"
L["Operator"] = "运算符"
L["Option"] = "选项"
L["Entry Type"] = "条目类型"

-- Hekili/Engine/Sim/Targets.lua
L["Enemy nameplates are off, so in this instance Hekili Forever counts only your target. Turn on Show Enemy Nameplates and Show All Nameplates."] =
    "敌方姓名板已关闭，因此在此副本中 Hekili Forever 只统计你的目标。请开启“显示敌方姓名板”和“显示所有姓名板”。"

-- Hekili/Options/ChatCommands.lua
L["Invalid command. Type '/hekili help' to see the available commands."] =
    "无效的命令。输入“/hekili help”查看可用命令。"
L["Target Swap minimum time to die set to %d |4second:seconds;."] =
    "切换目标的最短存活时间已设为 %d |4秒:秒;。"
L["|cFF00FF00ON|r"] = "|cFF00FF00开|r"
L["|cFFFF0000OFF|r"] = "|cFFFF0000关|r"
L["Target Swap toggle set to %s."] = "切换目标开关已设为%s。"
L["Invalid input for 'cycle'. Use 'on', 'off', leave blank to toggle, or provide a whole number from 0 to 20 to set the minimum time to die."] =
    "“cycle”的输入无效。请使用“on”“off”，留空以切换开关，或输入 0 到 20 之间的整数来设置最短存活时间。"
L["Invalid spec setting specified."] = "指定的专精设置无效。"
L["Invalid explicit state; use 'on' or 'off'."] = "无效的状态值；请使用“on”或“off”。"
L["PAUSED."] = "已暂停。"
L["UNPAUSED."] = "已恢复。"
L["|cFFFFD100%s_%s|r is now %s."] = "|cFFFFD100%s_%s|r现在为%s。"
L["Invalid sub-toggle specified."] = "指定的子开关无效。"
L["|cFFFFD100%s|r is now %s."] = "|cFFFFD100%s|r现在为%s。"
L["Invalid toggle or setting specified."] = "指定的开关或设置无效。"
L["Your pack has been reset to default"] = "优先级包已重置为默认"
L["Your UI displays have been restored to default positions and visibility."] =
    "界面显示框已恢复为默认位置和可见性。"
L["All standard toggles have been fixed (enabled), except 'mode' (unchanged)."] =
    "所有标准开关均已修复（启用），“mode”除外（未更改）。"
L["Interrupt display has been restored, set to separate mode, and interrupt tuning values reset."] =
    "打断显示框已恢复并设为独立模式，打断调校数值已重置。"
L["%s matches several settings: %s."] = "%s 匹配多个设置：%s。"
L["%s was not saved: your specialization has no priority selected."] =
    "%s 未保存：你的专精没有选择优先级。"
L["%s set to %s."] = "%s已设为%s。"
L["%s set to |cFF00FF00ON|r."] = "%s已设为|cFF00FF00开|r。"
L["%s set to |cFFFF0000OFF|r."] = "%s已设为|cFFFF0000关|r。"
L["Invalid input. Use 'on', 'off', or leave blank to toggle for toggle settings."] =
    "输入无效。对于开关类设置，请使用“on”“off”，或留空以切换。"
L["%s set to |cFF00B4FF%.2f|r."] = "%s已设为|cFF00B4FF%.2f|r。"
L["Invalid value for %s. Must be between %.2f and %.2f."] = "%s的数值无效。必须介于 %.2f 和 %.2f 之间。"
L["%s set to |cFF00B4FF%s|r."] = "%s已设为|cFF00B4FF%s|r。"
L["Invalid value for %s. Use one of: %s."] = "%s的数值无效。请使用以下之一：%s。"
L["Your specialization has no presets."] = "你的专精没有预设。"
L["No preset named '%s'. Presets: %s."] = "没有名为“%s”的预设。预设：%s。"
L["Preset %s cannot be applied yet."] = "预设%s暂时无法应用。"
L["Preset set to |cFFFFD100%s|r; unsaved changes discarded."] =
    "预设已设为|cFFFFD100%s|r；未保存的更改已丢弃。"
L["Preset set to |cFFFFD100%s|r."] = "预设已设为|cFFFFD100%s|r。"
L["Use |cFFFFD100/hekili set|r to adjust toggles, display modes, and specialization settings via chat commands or macros.\n\n"] =
    "使用 |cFFFFD100/hekili set|r 可通过聊天命令或宏调整开关、显示模式和专精设置。\n\n"
L["Toggle Options:\n - |cFFFFD100cooldowns|r, |cFFFFD100potions|r, |cFFFFD100interrupts|r, |cFFFFD100movement|r, etc.\n - Example commands:\n   - Enable Cooldowns: |cFFFFD100/hek set cooldowns on|r\n   - Disable Interrupts: |cFFFFD100/hek set interrupts off|r\n   - Toggle Defensives: |cFFFFD100/hek set defensives|r\n\n"] =
    "开关选项：\n - |cFFFFD100cooldowns|r、|cFFFFD100potions|r、|cFFFFD100interrupts|r、|cFFFFD100movement|r 等\n - 命令示例：\n   - 启用爆发：|cFFFFD100/hek set cooldowns on|r\n   - 禁用打断：|cFFFFD100/hek set interrupts off|r\n   - 切换防御技能：|cFFFFD100/hek set defensives|r\n\n"
L["Display Mode Control (currently |cFFFFD100%s|r):\n"] = "显示模式控制（当前为 |cFFFFD100%s|r）：\n"
L["unknown"] = "未知"
L[" - Toggle Mode: |cFFFFD100/hek set mode|r\n - Set specific mode:\n   - |cFFFFD100/hek set mode automatic|r\n   - |cFFFFD100/hek set mode single|r\n   - |cFFFFD100/hek set mode aoe|r\n   - |cFFFFD100/hek set mode dual|r\n   - |cFFFFD100/hek set mode reactive|r\n\n"] =
    " - 切换模式：|cFFFFD100/hek set mode|r\n - 设为指定模式：\n   - |cFFFFD100/hek set mode automatic|r\n   - |cFFFFD100/hek set mode single|r\n   - |cFFFFD100/hek set mode aoe|r\n   - |cFFFFD100/hek set mode dual|r\n   - |cFFFFD100/hek set mode reactive|r\n\n"
L["Target Swap Setting:\n - Toggle Target Swap: |cFFFFD100/hek set cycle|r\n - Set minimum time to die for target swaps: |cFFFFD100/hek set cycle #|r (0-20)\n - Enable: |cFFFFD100/hek set cycle on|r\n - Disable: |cFFFFD100/hek set cycle off|r\n\n"] =
    "切换目标设置：\n - 切换“切换目标”开关：|cFFFFD100/hek set cycle|r\n - 设置切换目标的最短存活时间：|cFFFFD100/hek set cycle #|r（0-20）\n - 启用：|cFFFFD100/hek set cycle on|r\n - 禁用：|cFFFFD100/hek set cycle off|r\n\n"
L["Specialization Settings for %s:\n"] = "专精设置（%s）：\n"
L["your specialization"] = "当前专精"
L["|cFF00FF00ON"] = "|cFF00FF00开"
L["|cFFFF0000OFF"] = "|cFFFF0000关"
L[" - |cFFFFD100%s|r = |cFF00FF00%.2f|r, min: %.2f, max: %.2f\n"] =
    " - |cFFFFD100%s|r = |cFF00FF00%.2f|r，最小：%.2f，最大：%.2f\n"
L["N/A"] = "无"
L[" - |cFFFFD100%s|r = |cFF00B4FF%s|r, one of: %s\n"] = " - |cFFFFD100%s|r = |cFF00B4FF%s|r，可选：%s\n"
L["\nExample commands for toggling specialization settings:\n - Toggle On/Off: |cFFFFD100/hek set spec %s|r\n - Enable: |cFFFFD100/hek set spec %s on|r\n - Disable: |cFFFFD100/hek set spec %s off|r\n"] =
    "\n切换专精设置的命令示例：\n - 开/关切换：|cFFFFD100/hek set spec %s|r\n - 启用：|cFFFFD100/hek set spec %s on|r\n - 禁用：|cFFFFD100/hek set spec %s off|r\n"
L["\nExample command for setting numeric values:\n - Set to a value within range: |cFFFFD100/hek set spec %s #|r ( %d-%d)\n"] =
    "\n设置数值的命令示例：\n - 设为范围内的值：|cFFFFD100/hek set spec %s #|r ( %d-%d)\n"
L["\nExample command for setting numeric values:\n - Set to a value within range: |cFFFFD100/hek set spec %s #|r ( %.1f-%.1f)\n"] =
    "\n设置数值的命令示例：\n - 设为范围内的值：|cFFFFD100/hek set spec %s #|r ( %.1f-%.1f)\n"
L["Other available commands:\n - |cFFFFD100/hekili priority|r - View or change priority settings\n - |cFFFFD100/hekili profile|r - View or change profiles\n - |cFFFFD100/hekili move|r - Unlock or lock the UI for positioning\n - |cFFFFD100/hekili enable|r or |cFFFFD100/hekili disable|r - Enable or disable the addon\n"] =
    "其他可用命令：\n - |cFFFFD100/hekili priority|r - 查看或更改优先级设置\n - |cFFFFD100/hekili profile|r - 查看或切换配置文件\n - |cFFFFD100/hekili move|r - 解锁或锁定界面以调整位置\n - |cFFFFD100/hekili enable|r 或 |cFFFFD100/hekili disable|r - 启用或禁用插件\n"
L["Presets: |cFFFFD100/hek set preset name|r applies one of your specialization's presets (unsaved changes are discarded)."] =
    "预设：|cFFFFD100/hek set preset 名称|r 应用你专精的一个预设（未保存的更改会被丢弃）。"
L["Addon will now gather specialization information. Select all talents and use all abilities for best results."] =
    "插件现在将收集专精信息。请选择所有天赋并使用所有技能，以获得最佳效果。"
L["Use |cFFFFD100/hekili profile name|r to swap profiles. Valid profile names are:"] =
    "使用 |cFFFFD100/hekili profile 名称|r 切换配置文件。有效的配置文件名称："
L["|cFF00FF00(current)|r"] = "|cFF00FF00（当前）|r"
L["Invalid profile name. Please choose a valid profile."] =
    "无效的配置文件名称。请选择一个有效的配置文件。"
L["Set profile to |cFF00FF00%s|r."] = "配置文件已设为 |cFF00FF00%s|r。"
L["Addon enabled."] = "插件已启用。"
L["Addon disabled."] = "插件已禁用。"
L["Cannot unlock UI elements in combat."] = "无法在战斗中解锁界面元素。"
L["UI locked."] = "界面已锁定。"
L["UI unlocked for movement."] = "界面已解锁，可以移动。"
L["Default displays and action lists restored."] = "已恢复默认显示框和动作列表。"
L["Switched to the built-in default priority for your specialization: %s%s|r."] =
    "已切换为当前专精的内置默认优先级：%s%s|r。"
L["No built-in default priority available for this specialization."] =
    "此专精没有可用的内置默认优先级。"
L["Use |cFFFFD100/hekili priority name|r to change your current specialization's priority via command-line or macro."] =
    "使用 |cFFFFD100/hekili priority 名称|r 可通过命令行或宏更改当前专精的优先级。"
L["\n\n|cFFFF0000You must have multiple priorities for your specialization to use this feature.|r"] =
    "\n\n|cFFFF0000你的专精必须拥有多个优先级才能使用此功能。|r"
L["\nValid priority |cFFFFD100name|rs are:"] = "\n有效的优先级|cFFFFD100名称|r："
L["%s\n\nTo create a new priority, see |cFFFFD100/hekili|r > |cFFFFD100Priorities|r."] =
    "%s\n\n要创建新的优先级，请前往 |cFFFFD100/hekili|r > |cFFFFD100优先级|r。"
L["Priority set to %s%s|r."] = "优先级已设为%s%s|r。"
L["No match found for priority '%s'.\nValid options are:"] =
    "未找到与“%s”匹配的优先级。\n有效选项："
L["No specializations: your class has no Hekili Forever pack."] =
    "没有专精：你的职业没有 Hekili Forever 优先级包。"
L["Specialization set to |cFFFFD100%s|r."] = "专精已设为|cFFFFD100%s|r。"
L["No single specialization matches '%s'."] = "没有唯一匹配“%s”的专精。"
L["Use |cFFFFD100/hekili spec name|r to choose your specialization. They are:"] =
    "使用 |cFFFFD100/hekili spec 名称|r 选择专精。可选专精："
L[" |cFF00FF00(current)|r"] = " |cFF00FF00（当前）|r"
L[" (no priorities on Forever)"] = " （Forever 上暂无优先级）"

-- Hekili/Options/StyleOptions.lua
L["Primary"] = "主要"
L["Queued"] = "队列"
L["Now"] = "当前"
L["Next"] = "下一个"
L["Lane"] = "轨道"
L["primary"] = "主"
L["queued"] = "队列"
L["now"] = "当前"
L["next"] = "下一个"
L["lane"] = "轨道"
L["AOE"] = "AOE"
L["Class |A:WhiteCircle-RaidBlips:16:16:0:0:%d:%d:%d|a #%s"] =
    "职业 |A:WhiteCircle-RaidBlips:16:16:0:0:%d:%d:%d|a #%s"
L["%s Icon"] = "%s图标"
L["Width"] = "宽度"
L["Specify the width of the %s icon for each display."] = "设置每个显示框中%s图标的宽度。"
L["Specify the width of the %s icon for your %s Display."] = "设置%s图标在%s显示框中的宽度。"
L["Height"] = "高度"
L["Specify the height of the %s icon for each display."] = "设置每个显示框中%s图标的高度。"
L["Specify the height of the %s icon for your %s Display."] = "设置%s图标在%s显示框中的高度。"
L["Icon Zoom"] = "图标缩放"
L["Select the zoom percentage for the icon textures in this display. (Roughly 30% will trim off the default Blizzard borders.)"] =
    "设置此显示框中图标材质的缩放百分比。（约 30% 可裁掉暴雪默认的图标边框。）"
L["Position"] = "位置"
L["Anchor Point"] = "锚点"
L["X Offset"] = "X 偏移"
L["Y Offset"] = "Y 偏移"
L["Font and Style"] = "字体和样式"
L["Use Lowercase"] = "使用小写"
L["Enabled for Queued Icons"] = "对队列图标启用"
L["Use Different Settings for Queue"] = "队列使用不同设置"
L["%s Font and Style"] = "%s字体和样式"
L["Use Lowercase in Queue"] = "队列中使用小写"
L["Keybinds"] = "快捷键"
L["Options for keybinding text on displayed icons."] = "显示图标上快捷键文字的选项。"
L["Size"] = "尺寸"
L["The size of the controller button pictures, in pixels."] = "手柄按键图标的大小（像素）。"
L["Use %s Buttons"] = "使用 %s 按钮"
L["%s Button Zoom"] = "%s 按钮缩放"
L["The %s button textures generally have a significant amount of blank padding around them. Zooming in removes some of this padding to help the buttons fit on the icon.  The default is |cFFFFD1000.6|r."] =
    "%s 的按钮材质周围通常有大量空白边距。放大可去掉部分边距，使按钮更好地适配图标。默认值为 |cFFFFD1000.6|r。"
L["Gamepad"] = "手柄"
L["Options for the controller button pictures shown for the game's gamepad action bars."] =
    "游戏手柄动作条上所显示的手柄按键图标的选项。"
L["Border"] = "边框"
L["Enable/disable or set the color for icon borders.\n\nYou may want to disable this if you use Masque or other tools to skin your Hekili icons."] =
    "启用/禁用图标边框，或设置其颜色。\n\n如果你使用 Masque 或其他工具美化 Hekili 图标，可能需要禁用此项。"
L["If enabled, each icon in this display will have a thin border."] =
    "启用后，此显示框中的每个图标都会有一圈细边框。"
L["Border Thickness"] = "边框粗细"
L["Determines the thickness (width) of the border.  Default is 1."] =
    "决定边框的粗细（宽度）。默认值为 1。"
L["Coloring Mode"] = "着色模式"
L["Specify whether to use Class or Custom color borders.\n\nClass-colored borders will automatically change to match the class you are playing."] =
    "选择边框使用职业颜色还是自定义颜色。\n\n职业颜色边框会自动匹配你当前所玩的职业。"
L["Specify a Custom Color"] = "指定自定义颜色"
L["Custom Color"] = "自定义颜色"
L["When borders are enabled and the Coloring Mode is set to |cFFFFD100Custom Color|r, the border will use this color."] =
    "启用边框且着色模式设为 |cFFFFD100自定义颜色|r 时，边框将使用此颜色。"
L["Range"] = "距离"
L["Preferences for range-check warnings, if desired."] = "距离检查警告的偏好设置（如需要）。"
L["If enabled, the addon will provide a red warning highlight when you are not in range of your enemy."] =
    "启用后，当你超出对敌人的有效距离时，插件会以红色高亮发出警告。"
L["Range Checking"] = "距离检查"
L["Select the kind of range checking and range coloring to be used by this display.\n\n|cFFFFD100Ability|r - Each ability is highlighted in red if that ability is out of range.\n\n|cFFFFD100Melee|r - All abilities are highlighted in red if you are out of melee range.\n\n|cFFFFD100Exclude|r - If an ability is not in-range, it will not be recommended."] =
    "选择此显示框使用的距离检查与距离着色方式。\n\n|cFFFFD100逐个技能|r - 每个技能超出其自身距离时以红色高亮。\n\n|cFFFFD100近战范围|r - 你超出近战范围时，所有技能都以红色高亮。\n\n|cFFFFD100排除超出范围|r - 不在距离内的技能不会被推荐。"
L["Per Ability"] = "逐个技能"
L["Melee Range"] = "近战范围"
L["Exclude Out-of-Range"] = "排除超出范围"
L["Enable Overlay Glow"] = "启用高亮发光"
L["If enabled, when the ability for the first icon has an active glow (or overlay), it will also glow in this display."] =
    "启用后，若第一个图标的技能当前带有发光（或高亮）效果，在此显示框中也会发光。"
L["Glow Style"] = "发光样式"
L["Select the glow style for your display."] = "选择显示框的发光样式。"
L["Default Button Glow"] = "默认按钮发光"
L["AutoCast Shine"] = "自动施法闪光"
L["Pixel Glow"] = "像素发光"
L["Select the coloring mode for this glow effect.\n\nClass-colored borders will automatically change to match the class you are playing."] =
    "选择此发光效果的着色模式。\n\n职业颜色边框会自动匹配你当前所玩的职业。"
L["Use Default Color"] = "使用默认颜色"
L["Glow Color"] = "发光颜色"
L["Select the custom glow color for your display."] = "选择显示框的自定义发光颜色。"
L["Enable Action Highlight"] = "启用动作高亮"
L["If enabled, the addon will apply the default highlight when the first recommended item/ability is currently queued."] =
    "启用后，当第一个推荐的物品/技能已进入施法队列时，插件会为其加上默认高亮。"
L["If enabled, abilities that have active glows (or overlays) will also glow in your queue.\n\nThis may not be ideal, the glow may no longer be correct by that point in the future."] =
    "启用后，带有发光（或高亮）效果的技能在队列中也会发光。\n\n这未必理想，因为到了未来那个时间点，发光状态可能已不再准确。"
L["Glows"] = "发光"
L["Preferences for Blizzard action button glows."] = "暴雪动作条按钮发光的偏好设置。"
L["If enabled, when the first ability shown has a descriptive caption, the caption will be shown."] =
    "启用后，若显示的第一个技能带有说明文字，则会显示该说明文字。"
L["If enabled, descriptive captions will be shown for queued abilities, if appropriate."] =
    "启用后，队列中的技能也会在适当时显示说明文字。"
L["%s Position"] = "%s位置"
L["Top"] = "顶部"
L["Bottom"] = "底部"
L["Alignment"] = "对齐"
L["Left"] = "左"
L["Right"] = "右"
L["Center"] = "居中"
L["Captions"] = "说明文字"
L["Captions are brief descriptions sometimes (rarely) used in action lists to describe why the action is shown."] =
    "说明文字是动作列表中偶尔（很少）使用的简短描述，用于说明为何显示该动作。"
L["Targets"] = "目标数"
L["A target count indicator can be shown on the display's first recommendation."] =
    "可以在显示框的第一个推荐上显示目标数量指示器。"
L["If enabled, the addon will show the number of active (or virtual) targets for this display."] =
    "启用后，插件会显示此显示框的有效（或虚拟）目标数量。"
L["Anchor To"] = "锚定到"
L["Delays"] = "延迟"
L["When an ability is recommended some time in the future, a colored indicator or countdown timer can communicate that there is a delay."] =
    "当技能被推荐在未来某个时间使用时，可以用彩色指示器或倒计时来提示存在延迟。"
L["Fade as Unusable"] = "淡化为不可用"
L["Fade the primary icon when you should wait before using the ability, similar to when an ability is lacking required resources."] =
    "当你应等待一段时间再使用技能时淡化主图标，类似于技能缺少所需资源时的效果。"
L["%s Desaturate"] = "%s 去色"
L["Desaturate the primary icon when you should wait before using the ability."] =
    "当你应等待一段时间再使用技能时，将主图标去色。"
L["If enabled, small indicators for target-swapping, aura-cancellation, etc. may appear on your primary icon."] =
    "启用后，主图标上可能会出现切换目标、取消光环等小型指示器。"
L["If enabled, these indicators will appear on queued icons as well as the primary icon, when appropriate."] =
    "启用后，这些指示器在适当时也会出现在队列图标上，而不只是主图标。"
L["Appearance"] = "外观"
L["%s Appearance"] = "%s外观"
L["Specify the width of indicator icons."] = "设置指示器图标的宽度。"
L["Specify the height of indicator icons."] = "设置指示器图标的高度。"
L["Select the zoom percentage for indicator icon textures. (Roughly 30% will trim off the default Blizzard borders.)"] =
    "设置指示器图标材质的缩放百分比。（约 30% 可裁掉暴雪默认的图标边框。）"
L["Keep Aspect Ratio"] = "保持宽高比"
L["When enabled, indicator icons will maintain their original aspect ratio when resized."] =
    "启用后，指示器图标在调整大小时会保持原始宽高比。"
L["Indicators"] = "指示器"
L["Indicators are small icons that can indicate target-swapping or (rarely) cancelling auras."] =
    "指示器是一些小图标，用于提示切换目标或（很少）取消光环。"

-- Hekili/Options/Options.lua
L["Healthstone"] = "治疗石"
L["Null Cooldown"] = "空冷却"
L["Trinket #1"] = "饰品 #1"
L["Trinket #2"] = "饰品 #2"
L["Use Items"] = "使用物品"
L["Minor CDs"] = "次要爆发"
L["Potions"] = "药水"
L["Custom 1"] = "自定义 1"
L["Custom 2"] = "自定义 2"
L["Monochrome"] = "单色"
L["Monochrome, Outline"] = "单色，描边"
L["Monochrome, Thick Outline"] = "单色，粗描边"
L["None"] = "无"
L["Outline"] = "描边"
L["Thick Outline"] = "粗描边"
L["Font"] = "字体"
L["Style"] = "样式"
L["Color"] = "颜色"
L["Top Left"] = "左上"
L["Top Right"] = "右上"
L["Bottom Left"] = "左下"
L["Bottom Right"] = "右下"
L["Left Top"] = "左侧偏上"
L["Left Bottom"] = "左侧偏下"
L["Right Top"] = "右侧偏上"
L["Right Bottom"] = "右侧偏下"
L["|cFF00FF00Checked|r"] = "|cFF00FF00已勾选|r"
L["|cFFFF0000Unchecked|r"] = "|cFFFF0000未勾选|r"
L["Multiple"] = "多个显示框"
L["Allows editing of multiple displays at once.  Settings displayed are from the Primary display (other display settings are shown in the tooltip).\n\nCertain options are disabled when editing multiple displays."] =
    "可同时编辑多个显示框。显示的设置取自主显示框（其他显示框的设置显示在鼠标提示中）。\n\n编辑多个显示框时，部分选项不可用。"
L["|cFF00FF00Primary|r"] = "|cFF00FF00主要|r"
L["|cFFFF0000Primary|r"] = "|cFFFF0000主要|r"
L["Changes |cFF00FF00will|r be applied to the Primary display."] = "更改|cFF00FF00将会|r应用到主显示框。"
L["Changes |cFFFF0000will not|r be applied to the Primary display."] =
    "更改|cFFFF0000不会|r应用到主显示框。"
L["|cFF00FF00AOE|r"] = "|cFF00FF00AOE|r"
L["|cFFFF0000AOE|r"] = "|cFFFF0000AOE|r"
L["Changes |cFF00FF00will|r be applied to the AOE display."] = "更改|cFF00FF00将会|r应用到 AOE 显示框。"
L["Changes |cFFFF0000will not|r be applied to the AOE display."] = "更改|cFFFF0000不会|r应用到 AOE 显示框。"
L[" |cFF00FF00Cooldowns|r"] = " |cFF00FF00爆发|r"
L[" |cFFFF0000Cooldowns|r"] = " |cFFFF0000爆发|r"
L["Changes |cFF00FF00will|r be applied to the Cooldowns display."] =
    "更改|cFF00FF00将会|r应用到爆发显示框。"
L["Changes |cFFFF0000will not|r be applied to the Cooldowns display."] =
    "更改|cFFFF0000不会|r应用到爆发显示框。"
L[" |cFF00FF00Defensives|r"] = " |cFF00FF00防御|r"
L[" |cFFFF0000Defensives|r"] = " |cFFFF0000防御|r"
L["Changes |cFF00FF00will|r be applied to the Defensives display."] =
    "更改|cFF00FF00将会|r应用到防御显示框。"
L["Changes |cFFFF0000will not|r be applied to the Defensives display."] =
    "更改|cFFFF0000不会|r应用到防御显示框。"
L[" |cFF00FF00Interrupts|r"] = " |cFF00FF00打断|r"
L[" |cFFFF0000Interrupts|r"] = " |cFFFF0000打断|r"
L["Changes |cFF00FF00will|r be applied to the Interrupts display."] =
    "更改|cFF00FF00将会|r应用到打断显示框。"
L["Changes |cFFFF0000will not|r be applied to the Interrupts display."] =
    "更改|cFFFF0000不会|r应用到打断显示框。"
L["Icons"] = "图标"
L["Includes display position, icon size/shape, etc."] = "包括显示框位置、图标尺寸/形状等。"
L["If disabled, this display will not appear under any circumstances."] =
    "如果禁用，此显示框在任何情况下都不会出现。"
L["Select how this display draws its recommendations.  Each style has its own settings tabs."] =
    "选择此显示框绘制推荐的方式。每种样式都有各自的设置标签页。"
L["Apply ElvUI Cooldown Style to Primary Icon"] = "对主图标应用 ElvUI 冷却样式"
L["If ElvUI is installed, you can apply the ElvUI cooldown style to your queued icons.\n\nDisabling this setting requires you to reload your UI (|cFFFFD100/reload|r)."] =
    "如果安装了 ElvUI，可以为队列图标应用 ElvUI 冷却样式。\n\n禁用此设置后需要重载界面（|cFFFFD100/reload|r）。"
L["Sequences"] = "序列"
L["When on, this display runs the priority's sequence and strict_sequence lines. When off, it skips them as if they were not in the priority. Free-form windows work either way.\n\nOn by default for Primary and AOE."] =
    "开启时，此显示框会执行优先级中的 sequence 和 strict_sequence 行。关闭时会跳过这些行，就像优先级里没有它们一样。自由形式的循环窗口不受此影响。\n\n主显示框和 AOE 显示框默认开启。"
L["Icons Shown"] = "显示图标数"
L["Specify the number of recommendations to show.  Each icon shows an additional step forward in time."] =
    "设置显示的推荐数量。每多一个图标，就多向后预测一步。"
L["Forecast Period"] = "预测时长"
L["Specify the amount of time that the addon can look forward to generate a recommendation.  For example, in a Cooldowns display, if this is set to |cFFFFD10015|r (default), then a cooldown ability could start to appear when it has 15 seconds remaining on its cooldown and its usage conditions are met.\n\nIf set to a very short period of time, recommendations may be prevented due to having no abilities off cooldown with resource requirements and usage conditions met."] =
    "设置插件生成推荐时可以向后预测的时间长度。例如，在爆发显示框中，如果设为 |cFFFFD10015|r（默认），则爆发技能在冷却剩余 15 秒且满足使用条件时就可能开始出现。\n\n如果设得太短，可能会因为没有已冷却完毕、且满足资源需求和使用条件的技能而无法给出推荐。"
L["X"] = "X"
L["Set the horizontal position for this display's primary icon relative to the center of the screen.  Negative values will move the display left; positive values will move it to the right."] =
    "设置此显示框主图标相对于屏幕中心的水平位置。负值向左移动，正值向右移动。"
L["Y"] = "Y"
L["Set the vertical position for this display's primary icon relative to the center of the screen.  Negative values will move the display down; positive values will move it up."] =
    "设置此显示框主图标相对于屏幕中心的垂直位置。负值向下移动，正值向上移动。"
L["Display Frame Layer"] = "显示框层级"
L["Strata"] = "层级"
L["Frame Strata determines which graphical layer that this display is drawn on.\n\nThe default layer is |cFFFFD100MEDIUM|r."] =
    "框体层级决定此显示框绘制在哪个图形层上。\n\n默认层级为 |cFFFFD100MEDIUM|r。"
L["Modern"] = "现代"
L["The game's own truth painted over this display's icons, whatever its style."] =
    "无论显示框使用哪种样式，都在其图标上叠加游戏自身的实时状态。"
L["Experimental. Keeps this display's style and settings, and adds the game's own cooldown swipes, an immediate grey when the game says an ability cannot be used yet, and a gold glow on the next ability when the game lights its proc. Hekili still decides what to show."] =
    "实验性功能。保留此显示框的样式和设置，并加入游戏自身的冷却转圈、在游戏判定技能暂不可用时立即变灰，以及在游戏点亮技能的触发效果时为下一个技能加上金色发光。显示什么仍由 Hekili 决定。"
L["Modern (game truth)"] = "现代（游戏实况）"
L["Turn the Modern overlays on for this display. Turn it off to go back to the plain style."] =
    "为此显示框开启现代叠加效果。关闭则恢复为普通样式。"
L["Real Cooldown Swipes"] = "真实冷却转圈"
L["Show the game's own cooldown on an icon while it runs, instead of Hekili's estimate."] =
    "冷却期间在图标上显示游戏自身的冷却，而非 Hekili 的估算。"
L["Grey When Not Usable"] = "不可用时变灰"
L["Grey an icon as soon as the game says the ability cannot be used yet (short of resource, or its proc or condition is not up)."] =
    "一旦游戏判定技能暂不可用（资源不足，或其触发效果、条件未满足），立即将图标变灰。"
L["Proc Glow"] = "触发发光"
L["Glow the next ability (and the focus ability) when the game lights its proc. An alternative to the display style's own proc glow: never shown on a greyed icon, and only on the next and focus icons. Turn the style's own glow off when you use this."] =
    "当游戏点亮技能的触发效果时，为下一个技能（以及焦点技能）加上发光。可替代显示框样式自带的触发发光：变灰的图标上不会显示，且只出现在下一个和焦点图标上。使用此项时请关闭样式自带的发光。"
L["Visibility"] = "可见性"
L["Visibility and transparency settings in PvE / PvP."] = "PvE / PvP 中的可见性与透明度设置。"
L["Advanced"] = "高级"
L["If checked, options are provided to fine-tune display visibility and transparency."] =
    "勾选后，将提供用于微调显示框可见性与透明度的选项。"
L["PvE Alpha"] = "PvE 不透明度"
L["Set the transparency of the display when in PvE environments.  If set to 0, the display will not appear in PvE."] =
    "设置在 PvE 环境中显示框的不透明度。如果设为 0，显示框在 PvE 中不会出现。"
L["PvP Alpha"] = "PvP 不透明度"
L["Set the transparency of the display when in PvP environments.  If set to 0, the display will not appear in PvP."] =
    "设置在 PvP 环境中显示框的不透明度。如果设为 0，显示框在 PvP 中不会出现。"
L["PvE"] = "PvE"
L["If non-zero, this display is shown with the specified level of opacity by default."] =
    "如果不为零，此显示框默认以指定的不透明度显示。"
L["If non-zero, this display is shown with the specified level of opacity in PvE combat."] =
    "如果不为零，此显示框在 PvE 战斗中以指定的不透明度显示。"
L["If non-zero, this display is shown with the specified level of opacity when you have an attackable PvE target."] =
    "如果不为零，当你拥有可攻击的 PvE 目标时，此显示框以指定的不透明度显示。"
L["Combat w/ Target"] = "战斗中有目标"
L["If non-zero, this display is shown with the specified level of opacity when you are in combat and have an attackable PvE target."] =
    "如果不为零，当你处于战斗中且拥有可攻击的 PvE 目标时，此显示框以指定的不透明度显示。"
L["Hide When Mounted"] = "坐骑上隐藏"
L["If checked, the display will not be visible when you are mounted when out of combat."] =
    "勾选后，当你在非战斗状态下骑乘坐骑时，显示框将不可见。"
L["PvP"] = "PvP"
L["If non-zero, this display is shown with the specified level of opacity in PvP combat."] =
    "如果不为零，此显示框在 PvP 战斗中以指定的不透明度显示。"
L["If non-zero, this display is shown with the specified level of opacity when you have an attackable PvP target."] =
    "如果不为零，当你拥有可攻击的 PvP 目标时，此显示框以指定的不透明度显示。"
L["If non-zero, this display is shown with the specified level of opacity when you are in combat and have an attackable PvP target."] =
    "如果不为零，当你处于战斗中且拥有可攻击的 PvP 目标时，此显示框以指定的不透明度显示。"
L["If checked, the display will not be visible when you are mounted unless you are in combat."] =
    "勾选后，当你骑乘坐骑时显示框将不可见，除非你处于战斗中。"
L["Displays"] = "显示框"
L["Hekili Forever has up to five built-in displays (identified in blue) that can display different kinds of recommendations.  The addon's recommendations are based upon the Priorities that are generally (but not exclusively) based on SimulationCraft profiles so that you can compare your performance to the results of your simulations."] =
    "Hekili Forever 最多有五个内置显示框（以蓝色标识），可显示不同类型的推荐。插件的推荐基于优先级，这些优先级通常（但不完全）基于 SimulationCraft 配置文件，以便你将自己的表现与模拟结果进行比较。"
L["Notification Panel"] = "通知面板"
L["The Notification Panel provides brief updates when settings are changed or toggled while in combat."] =
    "在战斗中更改或切换设置时，通知面板会给出简短提示。"
L["|cFF1EFF00Notification Panel|r"] = "|cFF1EFF00通知面板|r"
L["Enter the horizontal position of the notification panel, relative to the center of the screen.  Negative values move the panel left; positive values move the panel right."] =
    "输入通知面板相对于屏幕中心的水平位置。负值使面板向左移动，正值使面板向右移动。"
L["Enter the vertical position of the notification panel, relative to the center of the screen.  Negative values move the panel down; positive values move the panel up."] =
    "输入通知面板相对于屏幕中心的垂直位置。负值使面板向下移动，正值使面板向上移动。"
L["Fonts"] = "字体"
L["Changing the font below will modify |cFFFF0000ALL|r text on all displays.\nTo modify one bit of text individually, select the Display (at left) and select the appropriate text."] =
    "更改下方字体将修改所有显示框上的|cFFFF0000全部|r文字。\n如需单独修改某一处文字，请在左侧选择该显示框，再选择相应的文字。"
L["Action Bar Glow"] = "动作条发光"
L["Preferences for the glow around your action bar buttons."] = "动作条按钮周围发光的偏好设置。"
L["|cFF1EFF00Action Bar Glow|r"] = "|cFF1EFF00动作条发光|r"
L["Glows the real buttons on your action bars that cast the first recommendation of a display, and the second recommendation's in another color. It works with the display itself hidden."] =
    "让你动作条上施放显示框第一个推荐的真实按钮发光，第二个推荐的按钮则以另一种颜色发光。隐藏显示框本身时也能使用。"
L["If enabled, the action buttons that cast the followed display's first recommendation glow."] =
    "启用后，施放所跟随显示框第一个推荐的动作按钮会发光。"
L["Follow Display"] = "跟随显示框"
L["The display whose recommendations the glow follows."] = "发光所跟随的显示框。"
L["In Combat Only"] = "仅战斗中"
L["If enabled, the buttons glow only while you are in combat."] = "启用后，按钮只在战斗中发光。"
L["Now Color"] = "当前颜色"
L["The glow on the buttons of the first recommendation."] = "第一个推荐所在按钮的发光颜色。"
L["Glow the next recommendation"] = "下一个推荐也发光"
L["If enabled, the buttons of the second recommendation glow too, in the next color."] =
    "启用后，第二个推荐的按钮也会以“下一个颜色”发光。"
L["Next Color"] = "下一个颜色"
L["The glow on the buttons of the second recommendation."] = "第二个推荐所在按钮的发光颜色。"
L["Sharing"] = "分享"
L["Share Styles"] = "分享样式"
L["Your display styles can be shared with other addon users with these export strings.\n\nYou can also import a shared export string here."] =
    "可以通过这些导出字符串将你的显示框样式分享给其他插件用户。\n\n也可以在此导入别人分享的导出字符串。"
L["|cFF1EFF00Share Styles|r"] = "|cFF1EFF00分享样式|r"
L["Your display options can be shared with other addon users with these export strings.\n\nYou can also import a shared export string here."] =
    "可以通过这些导出字符串将你的显示框选项分享给其他插件用户。\n\n也可以在此导入别人分享的导出字符串。"
L["Import"] = "导入"
L["Select a saved Style or paste an import string in the box provided."] =
    "选择一个已保存的样式，或在输入框中粘贴导入字符串。"
L["Import String"] = "导入字符串"
L["Select a Saved Style"] = "选择已保存的样式"
L["Import Style"] = "导入样式"
L["The Import String provided could not be decompressed.\n"] = "无法解压所提供的导入字符串。\n"
L["The imported style will create the following display(s):  "] = "导入的样式将创建以下显示框：  "
L["The imported style will overwrite the following display(s):  "] = "导入的样式将覆盖以下显示框：  "
L["Apply Changes"] = "应用改动"
L["Reset"] = "重置"
L["Imported settings were successfully applied!\n\nClick Reset to start over, if needed."] =
    "导入的设置已成功应用！\n\n如有需要，点击“重置”重新开始。"
L["Export"] = "导出"
L["Select the display style settings to export, then click Export Styles to generate an export string."] =
    "选择要导出的显示框样式设置，然后点击“导出样式”生成导出字符串。"
L["Export Style"] = "导出样式"
L["Style String"] = "样式字符串"
L["You can copy the above string to share your selected display style settings, or use the options below to store these settings (to be retrieved at a later date)."] =
    "你可以复制上方的字符串来分享所选的显示框样式设置，或使用下方选项保存这些设置（以便日后取用）。"
L["Save Style"] = "保存样式"
L["Style Name"] = "样式名称"
L["Store Export String"] = "保存导出字符串"
L["By storing your export string, you can save these display settings and retrieve them later if you make changes to your settings.\n\nThe stored style can be retrieved from any of your characters, even if you are using different profiles."] =
    "保存导出字符串后，即使之后更改了设置，也可以随时取回这些显示框设置。\n\n保存的样式可在你的任意角色上取用，即使使用的是不同的配置文件。"
L["There is already a style with the name '%s' -- overwrite it?"] = "已存在名为“%s”的样式，是否覆盖？"
L["Restart"] = "重新开始"
L["Paste your SimulationCraft action priority list or profile here."] =
    "在此粘贴你的 SimulationCraft 动作优先级列表或配置文件。"
L["The import for '%s' required some automated changes."] = "导入“%s”时需要进行一些自动修改。"
L["List '%s' line %d: %s: %s; entry disabled."] = "列表“%s”第 %d 行：%s：%s；该条目已禁用。"
L["This profile is missing support for generic trinkets.  It is recommended that every priority includes either:\n - [Use Items], which includes any trinkets not explicitly included in the priority; or\n - [Trinket 1] and [Trinket 2], which will recommend the trinket for the numbered slot."] =
    "此配置文件缺少对通用饰品的支持。建议每个优先级都包含以下任一项：\n - [使用物品]，包括优先级中未明确列出的所有饰品；或\n - [饰品 1] 和 [饰品 2]，将推荐对应编号栏位的饰品。"
L["No action lists were imported from this profile."] = "未从此配置文件导入任何动作列表。"
L["Imported %s action lists."] = "已导入 %s 个动作列表。"
L["Disable %s"] = "禁用%s"
L["If checked, this ability will |cffff0000NEVER|r be recommended by the addon.  This can cause issues for some specializations, if other abilities depend on you using |W%s|w."] =
    "勾选后，插件将|cffff0000永远不会|r推荐此技能。如果其他技能依赖于你使用|W%s|w，这可能会给某些专精带来问题。"
L["Boss Encounter Only"] = "仅限首领战"
L["If checked, the addon will not recommend |W%s|w unless you are in a boss fight (or encounter).  If left unchecked, |W%s|w can be recommended in any type of fight."] =
    "勾选后，除非你处于首领战（或战斗场景）中，否则插件不会推荐|W%s|w。如果不勾选，|W%s|w可以在任何类型的战斗中被推荐。"
L["Override Keybind Text"] = "覆盖快捷键文字"
L["If specified, the addon will show this text in place of the auto-detected keybind text when recommending this ability.  This can be helpful if your keybinds are detected incorrectly or is found on multiple action bars."] =
    "如果填写，插件推荐此技能时将显示此文字，以代替自动检测到的快捷键文字。当你的快捷键检测有误或位于多个动作条上时，这会很有帮助。"
L["%s\n|cFFFFD100%s|r detected on action page |cFFFFD100%d."] =
    "%s\n检测到 |cFFFFD100%s|r，位于动作条第 |cFFFFD100%d 页。"
L["\n|cFFFFD100No keybind detected for this ability.|r"] = "\n|cFFFFD100未检测到此技能的快捷键。|r"
L["Keybindings should be no longer than 20 characters in length."] = "快捷键文字不应超过 20 个字符。"
L["Require Toggle"] = "需要开关"
L["Specify a required toggle for this action to be used in the addon action list.  When toggled off, abilities are treated as unusable and the addon will pretend they are on cooldown (unless specified otherwise)."] =
    "指定此动作在插件动作列表中被使用所需的开关。开关关闭时，相关技能会被视为不可用，插件会假定它们处于冷却中（除非另有指定）。"
L["Default |cffffd100(%s)|r"] = "默认 |cffffd100（%s）|r"
L["Minimum Targets"] = "最少目标数"
L["If set above zero, the addon will only allow %s to be recommended, if there are at least this many detected enemies.  All other action list conditions must also be met.\nSet to zero to ignore."] =
    "如果设为大于零，只有在检测到至少这么多敌人时，插件才会允许推荐%s。同时还必须满足所有其他动作列表条件。\n设为零则忽略。"
L["Maximum Targets"] = "最多目标数"
L["If set above zero, the addon will only allow %s to be recommended if there are this many detected enemies (or fewer).  All other action list conditions must also be met.\nSet to zero to ignore."] =
    "如果设为大于零，只有在检测到的敌人数量不超过此数值时，插件才会允许推荐%s。同时还必须满足所有其他动作列表条件。\n设为零则忽略。"
L["Maximum Applications"] = "最多施加数"
L["If set above zero, this ability will not be recommended when it has been applied to this number of targets (or more). If the aura is refreshable on your current target, this limit is ignored.\n\nSet to zero to ignore this limit."] =
    "如果设为大于零，当此技能已施加于这么多（或更多）目标时，将不再推荐此技能。如果当前目标身上的光环可以刷新，则忽略此限制。\n\n设为零则忽略此限制。"
L["Clash"] = "冲突"
L["If set above zero, the addon will pretend %s has come off cooldown this much sooner than it actually has.  This can be helpful when an ability is very high priority and you want the addon to prefer it over abilities that are available sooner."] =
    "如果设为大于零，插件会假定%s比实际情况提前这么多时间冷却完毕。当某个技能优先级很高、而你希望插件优先推荐它而非更早可用的技能时，这会很有帮助。"
L["If checked, this ability will |cffff0000NEVER|r be recommended by the addon.  This can cause issues for some specializations, if other abilities depend on you using %s."] =
    "勾选后，插件将|cffff0000永远不会|r推荐此技能。如果其他技能依赖于你使用%s，这可能会给某些专精带来问题。"
L["If checked, the addon will not recommend %s unless you are in a boss fight (or encounter).  If left unchecked, %s can be recommended in any type of fight."] =
    "勾选后，除非你处于首领战（或战斗场景）中，否则插件不会推荐%s。如果不勾选，%s可以在任何类型的战斗中被推荐。"
L["|cFFFFD100(GLOBAL)|r When Cooldowns Shown Separately, Use Actual Cooldown"] =
    "|cFFFFD100（全局）|r爆发单独显示时，使用实际冷却"
L["If checked |cFFFFD100and|r Cooldowns are Shown Separately |cFFFFD100and|r Cooldowns are enabled, the addon will |cFFFF0000NOT|r pretend your cooldown abilities are fully on cooldown.\n\nThis may help resolve scenarios where abilities become desynchronized due to behavior differences between the Cooldowns display and your other displays.\n\nSee |cFFFFD100Toggles|r > |cFFFFD100Cooldowns|r for the |cFFFFD100Cooldown: Show Separately|r feature."] =
    "如果勾选|cFFFFD100且|r爆发单独显示|cFFFFD100且|r主要爆发已启用，插件将|cFFFF0000不会|r假定你的爆发技能处于完全冷却状态。\n\n当爆发显示框与其他显示框之间的行为差异导致技能不同步时，这可能会有所帮助。\n\n有关|cFFFFD100爆发：单独显示|r功能，请参见|cFFFFD100开关|r > |cFFFFD100主要爆发|r。"
L["%s\n|cFFFFD100No keybind detected for this ability.|r"] = "%s\n|cFFFFD100未检测到此技能的快捷键。|r"
L["Keybindings should be no longer than 6 characters in length."] = "快捷键文字不应超过 6 个字符。"
L["Icon Replacement"] = "替换图标"
L["If specified, the addon will attempt to load this texture instead of the default icon.  This can be a texture ID or a path to a texture file.\n\nLeave blank and press Enter to reset to the default icon."] =
    "如果填写，插件将尝试加载此材质来代替默认图标。可以是材质 ID 或材质文件路径。\n\n留空并按回车可重置为默认图标。"
L["If checked, the addon will not recommend %s via [Use Items] unless you are in a boss fight (or encounter).  If left unchecked, %s can be recommended in any type of fight."] =
    "勾选后，除非你处于首领战（或战斗场景）中，否则插件不会通过[使用物品]推荐%s。如果不勾选，%s可以在任何类型的战斗中被推荐。"
L["If specified, the addon will show this text in place of the auto-detected keybind text when recommending this ability.  This can be helpful if the addon incorrectly detects your keybindings."] =
    "如果填写，插件推荐此技能时将显示此文字，以代替自动检测到的快捷键文字。当插件检测到的快捷键有误时，这会很有帮助。"
L["Default |cffffd100(none)|r"] = "默认 |cffffd100（无）|r"
L["If set above zero, the addon will only allow %s to be recommended via [Use Items] if there are at least this many detected enemies.\nSet to zero to ignore."] =
    "如果设为大于零，只有在检测到至少这么多敌人时，插件才会允许通过[使用物品]推荐%s。\n设为零则忽略。"
L["If set above zero, the addon will only allow %s to be recommended via [Use Items] if there are this many detected enemies (or fewer).\nSet to zero to ignore."] =
    "如果设为大于零，只有在检测到的敌人数量不超过此数值时，插件才会允许通过[使用物品]推荐%s。\n设为零则忽略。"
L["The Cooldown Manager is not available: %s"] = "冷却管理器不可用：%s"
L["The Cooldown Manager is not available."] = "冷却管理器不可用。"
L["On a bar: Hekili reads when it is up, and its stacks from Tracked Buffs and Tracked Bars."] =
    "在状态栏上：Hekili 从“追踪的增益效果”和“追踪的状态栏”中读取它何时生效及其层数。"
L["Not on a bar: Hekili estimates it. Show it in the game's Cooldown Settings, or let Hekili arrange the Cooldown Manager."] =
    "不在状态栏上：Hekili 会估算它。请在游戏的冷却设置中显示它，或让 Hekili 来布置冷却管理器。"
L["The Hekili layout is written and your own layout is saved. Reload to switch to it."] =
    "Hekili 布局已写入，你自己的布局已保存。重载界面即可切换到该布局。"
L["Checking the Hekili layout after the reload."] = "重载后正在检查 Hekili 布局。"
L['Hekili arranges the Cooldown Manager: its layout "Hekili" is active and hidden. You can reorder it or add your own entries; keep the auras Hekili reads on Tracked Bars. Your own layout is saved.'] =
    "Hekili 正在布置冷却管理器：它的布局“Hekili”已启用并隐藏。你可以调整它的顺序或添加自己的条目；请把 Hekili 读取的光环保留在“追踪的状态栏”中。你自己的布局已保存。"
L["An aura Hekili reads is not in the Hekili layout yet: update it (a reload)."] =
    "Hekili 读取的某个光环还不在 Hekili 布局中：请更新布局（需要重载）。"
L["You switched to another Cooldown Manager layout, so Hekili reads that one. To use the Hekili layout again, open /hekili > Cooldown Manager."] =
    "你切换到了另一个冷却管理器布局，所以 Hekili 改为读取该布局。要再次使用 Hekili 布局，请打开 /hekili > 冷却管理器。"
L["Hekili stopped managing your Cooldown Manager because its layout was changed or removed in Cooldown Settings. To set it up again, open /hekili > Cooldown Manager."] =
    "Hekili 已停止管理你的冷却管理器，因为它的布局在冷却设置中被修改或删除。要重新设置，请打开 /hekili > 冷却管理器。"
L["Hekili stopped managing your Cooldown Manager because the Hekili layout no longer shows %s on a Tracked Bar. Put it back in Cooldown Settings, or open /hekili > Cooldown Manager and click Update or Restore."] =
    "Hekili 已停止管理你的冷却管理器，因为 Hekili 布局不再在“追踪的状态栏”中显示%s。请在冷却设置中把它放回去，或打开 /hekili > 冷却管理器 并点击“更新”或“恢复”。"
L["The Cooldown Manager is turned off, so Hekili has to estimate your auras. Turn it on in the game options for better recommendations."] =
    "冷却管理器已关闭，因此 Hekili 只能估算你的光环。请在游戏选项中开启它，以获得更好的推荐。"
L["The Hekili layout did not take after the reload, so your own layout is still in use. To try again, open /hekili > Cooldown Manager."] =
    "重载后 Hekili 布局未生效，因此仍在使用你自己的布局。要重试，请打开 /hekili > 冷却管理器。"
L["The restore did not take: the Hekili layout is back after the reload. To try again, open /hekili > Cooldown Manager and click Restore."] =
    "恢复未生效：重载后 Hekili 布局又回来了。要重试，请打开 /hekili > 冷却管理器 并点击“恢复”。"
L["Not in combat: try again after combat."] = "战斗中不可用：请在战斗结束后重试。"
L["No free layout slot (5 of 5 used): delete one in the game's Cooldown Settings, then try again."] =
    "没有空闲的布局栏位（已用 5/5）：请在游戏的冷却设置中删除一个，然后重试。"
L["Turn on the Cooldown Manager in the game options first."] = "请先在游戏选项中开启冷却管理器。"
L["The Cooldown Manager offers none of the auras Hekili reads for this priority: nothing to arrange."] =
    "冷却管理器没有提供 Hekili 为此优先级读取的任何光环：无需布置。"
L["The layout write did not read back as written. Hekili tried to put back what was there."] =
    "写入的布局读回时与写入的内容不符。Hekili 已尝试恢复原有内容。"
L["Nothing to restore."] = "没有可恢复的内容。"
L["This game client has no Cooldown Manager layout support: nothing was changed."] =
    "此游戏客户端不支持冷却管理器布局：未做任何更改。"
L["The Cooldown Manager's saved layouts cannot be read: nothing was changed."] =
    "无法读取冷却管理器已保存的布局：未做任何更改。"
L["Reload now to finish the Cooldown Manager layout."] = "立即重载以完成冷却管理器布局。"
L["Reload now"] = "立即重载"
L["Later"] = "稍后"
L["Your own layout is written back. Reload to finish."] = "你自己的布局已写回。重载即可完成。"
L["Update the Hekili layout"] = "更新 Hekili 布局"
L["Use the Hekili layout"] = "使用 Hekili 布局"
L["Let Hekili arrange the Cooldown Manager"] = "让 Hekili 布置冷却管理器"
L["Turn on the Cooldown Manager in the game options: it tells Hekili when your buffs and debuffs are up."] =
    "请在游戏选项中开启冷却管理器：Hekili 靠它得知你的增益和减益效果何时生效。"
L["Activate %s"] = "激活%s"
L["Recommend for %s from now on. The choice is kept for your current talent tree: a talent swap to another tree activates the specialization chosen for that one (also |cFFFFD100/hekili spec name|r)."] =
    "从现在起按%s进行推荐。此选择会保存在你当前的天赋树上：切换天赋到另一棵天赋树时，会激活为那棵天赋树选择的专精（也可使用 |cFFFFD100/hekili spec 名称|r）。"
L["|cFFFFD100Active|r"] = "|cFFFFD100使用中|r"
L["Specialization Settings"] = "专精设置"
L["Core features and specialization options for %s."] = "%s的核心功能和专精选项。"
L["No recommendations while this specialization is active."] = "此专精激活时不提供推荐。"
L["Priority"] = "优先级"
L["The addon will use the selected package when making its priority recommendations."] =
    "插件将使用所选的优先级包进行优先级推荐。"
L["(none)"] = "（无）"
L["Open and view this priority pack and its action lists."] = "打开并查看此优先级包及其动作列表。"
L["Unless otherwise specified in the priority, the selected potion will be recommended."] =
    "除非优先级中另有指定，否则将推荐所选的药水。"
L["Targeting"] = "目标选择"
L["Settings related to how enemies are identified and counted."] = "与如何识别和统计敌人相关的设置。"
L["These settings control how targets are counted when generating ability recommendations.\n\nBy default, the number of targets is shown on the bottom-right of the primary icon in the Primary and AOE displays, unless only one target is detected.\n\nYour true in-game target is always counted. \n\n|cFFFF0000WARNING:|r 'Soft' targets from the Action Targeting system are not presently supported.\n\n"] =
    "这些设置控制生成技能推荐时如何统计目标数。\n\n默认情况下，目标数显示在主显示框和 AOE 显示框主图标的右下角，仅检测到一个目标时不显示。\n\n你在游戏中的实际目标总会被计入。 \n\n|cFFFF0000警告：|r目前不支持动作目标选择系统中的“软”目标。\n\n"
L["Your Target"] = "你的目标"
L["Your actual target is always counted as an enemy, even if you do not have a target.\n\nThis setting cannot be disabled."] =
    "你的实际目标总会被计为一个敌人，即使你没有目标。\n\n此设置无法禁用。"
L["Count Damaged Enemies"] = "统计受伤敌人"
L["If checked, targets you've damaged will be counted as a valid enemy for several seconds, distinguishing them from other enemies that you have not attacked.\n\n%s Auto-enabled when nameplates are disabled\n\n%s Recommended for |cffffd100ranged|r unable to use |cffffd100Pet-Based Target Detection|r"] =
    "勾选后，你造成过伤害的目标会在数秒内被计为有效敌人，以便与你未攻击过的其他敌人区分开来。\n\n%s 姓名板禁用时自动启用\n\n%s 推荐无法使用|cffffd100基于宠物的目标检测|r的|cffffd100远程|r专精使用"
L["Damage Detection"] = "伤害检测"
L["Include Enemies Damaged by Your Pets and Minions"] = "包括被你的宠物和仆从伤害的敌人"
L["If checked, the addon will count enemies that your pets or minions have hit (or hit you) within the past several seconds.  This may give misleading target counts if your pet/minions are spread out over the battlefield."] =
    "勾选后，插件会统计过去数秒内被你的宠物或仆从击中（或击中过你）的敌人。如果宠物/仆从分散在战场各处，统计出的目标数可能会有误导性。"
L["Timeout"] = "超时"
L["Enemies will be counted until they have been ignored/undamaged for this period of time (or they die).\n\nIdeally, this period should reflect enough time that to continue to do AOE/cleave damage to enemies in this period, but not so long that enemies could have wandered out of range."] =
    "敌人会一直被统计，直到它们在这段时间内未被理会/未受伤害（或死亡）。\n\n理想情况下，这段时间应足以让你继续对这些敌人造成 AOE/顺劈伤害，但又不能过长，以免敌人已经离开范围。"
L["Include Enemies With Your DOTs / Debuffs"] = "包括带有你的 DOT/减益效果的敌人"
L["When checked, enemies that have your debuffs or damage-over-time effects will be counted as targets, regardless of their location on the battlefield.\n\nThis may not be ideal for melee specializations, as enemies may wander away after you've applied your dots/bleeds.  If |cFFFFD100Count Nameplates|r is enabled, enemies that are no longer in range will be filtered.\n\nRecommended for ranged specializations that will DoT multiple enemies and do not rely on the enemy being stacked for AOE damage."] =
    "勾选后，带有你的减益效果或持续伤害效果的敌人都会被计为目标，无论它们在战场上的位置如何。\n\n这可能不太适合近战专精，因为在你施加 DOT/流血效果后敌人可能会走开。如果启用了|cFFFFD100统计你附近的姓名板|r，不在范围内的敌人会被过滤掉。\n\n推荐会对多个敌人施加 DOT、且不依赖敌人聚在一起打 AOE 伤害的远程专精使用。"
L["Filter Off-Screen (Nameplate-less) Enemies"] = "过滤屏幕外（无姓名板）的敌人"
L["If checked, the damage-based target system will only count enemies that are on screen.  If unchecked, offscreen targets can be included in target counts.\n\n"] =
    "勾选后，基于伤害的目标系统只会统计屏幕上的敌人。如果不勾选，屏幕外的目标也可能被计入目标数。\n\n"
L["|cFFFF0000Requires Enemy Nameplates|r"] = "|cFFFF0000需要敌方姓名板|r"
L["|cFF00FF00Requires Enemy Nameplates|r"] = "|cFF00FF00需要敌方姓名板|r"
L["Count Nameplates Near You"] = "统计你附近的姓名板"
L["If checked, enemy nameplates within the specified radius of your character will be counted as enemy targets.\n\n%s Recommended for melee specializations using a range of 10 yds or fewer\n\n%s Ranged specializations count enemies in combat out to the radius; target swaps need it."] =
    "勾选后，你角色周围指定半径内的敌方姓名板会被计为敌方目标。\n\n%s 推荐攻击范围在 10 码以内的近战专精使用\n\n%s 远程专精会统计半径内处于战斗中的敌人；切换目标需要此项。"
L["Count Targets Near Your Pet"] = "统计宠物附近的目标"
L["If checked and properly configured, the addon will count targets near your pet as valid targets, when your target is also within range of your pet."] =
    "勾选并正确配置后，当你的目标也在宠物的范围内时，插件会将宠物附近的目标计为有效目标。"
L["%s|w|r is on your action bar and will be used for all your %s pets."] =
    "%s|w|r已在你的动作条上，将用于你所有的%s宠物。"
L["\n\n|cFFFF0000Requires pet ability on one of your action bars.|r"] =
    "\n\n|cFFFF0000需要将宠物技能放到你的某个动作条上。|r"
L["\n\nEnemy nameplates are |cFF00FF00enabled|r and will be used to detect targets near your pet."] =
    "\n\n敌方姓名板已|cFF00FF00启用|r，将用于检测宠物附近的目标。"
L["\n\n|cFFFF0000Requires enemy nameplates.|r"] = "\n\n|cFFFF0000需要敌方姓名板。|r"
L["For pet-based detection to work, you must take an ability from your |cFF00FF00pet's spellbook|r and place it on one of |cFF00FF00your|r action bars.\n\n"] =
    "要使基于宠物的检测生效，你必须从|cFF00FF00宠物的法术书|r中取出一个技能，放到|cFF00FF00你自己|r的某个动作条上。\n\n"
L["For %s, %s is recommended due to its range.  It will work for all your pets."] =
    "对于%s，由于%s的范围合适，推荐使用它。它适用于你所有的宠物。"
L["\nAlternative(s): "] = "\n备选： "
L["and %s."] = "和%s。"
L["|cFFFF0000WARNING!|r  Pet-based target detection requires |cFFFFD100enemy nameplates|r to be enabled."] =
    "|cFFFF0000警告！|r基于宠物的目标检测需要启用|cFFFFD100敌方姓名板|r。"
L["\n\n|cFFFF0000WARNING!|r  Pet-based target detection requires |cFFFFD100enemy nameplates|r to be enabled."] =
    "\n\n|cFFFF0000警告！|r基于宠物的目标检测需要启用|cFFFFD100敌方姓名板|r。"
L["Nameplate Detection"] = "姓名板检测"
L["This feature requires that |cFFFFD100Show Enemy Nameplates|r and |cFFFFD100Show All Nameplates|r are both enabled."] =
    "此功能需要同时启用|cFFFFD100显示敌方姓名板|r和|cFFFFD100显示所有姓名板|r。"
L["Show Enemy Nameplates"] = "显示敌方姓名板"
L["If checked, enemy nameplates will be displayed and can be used to count enemy targets."] =
    "勾选后，将显示敌方姓名板，并可用于统计敌方目标数。"
L["Show All Nameplates"] = "显示所有姓名板"
L["If checked, all enemy nameplates (rather than just your target) will be displayed and can be used to count enemy targets."] =
    "勾选后，将显示所有敌方姓名板（而不仅是你的目标），并可用于统计敌方目标数。"
L["Enemy Range Radius"] = "敌人范围半径"
L["If |cFFFFD100Count Nameplates|r is enabled, enemies within this range will be included in target counts. Beyond 10 yards, only enemies in combat are counted.\n\nThis setting is only available if |cFFFFD100Show Enemy Nameplates|r and |cFFFFD100Show All Nameplates|r are both enabled."] =
    "如果启用了|cFFFFD100统计你附近的姓名板|r，此范围内的敌人将被计入目标数。超过 10 码时，只统计处于战斗中的敌人。\n\n仅在同时启用|cFFFFD100显示敌方姓名板|r和|cFFFFD100显示所有姓名板|r时，此设置才可用。"
L["Allow Target Swaps |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t"] =
    "允许切换目标 |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t"
L["When target swapping is enabled, an icon (|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t) may be shown when you should use an ability on a different target.\n\nThis works well for some specs that simply want to apply a debuff to another target, but can be less-effective for specializations that are concerned with maintaining dots/debuffs based on their durations.\n\nThis feature is targeted for improvement in a future update."] =
    "启用切换目标后，当你应该对另一个目标使用技能时，可能会显示一个图标（|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t）。\n\n这对只需给另一个目标施加减益效果的专精效果很好，但对于需要根据持续时间维持 DOT/减益效果的专精，效果可能较差。\n\n此功能计划在未来的更新中改进。"
L["Secondary Targets"] = "副目标"
L["Filter by Time-to-Die"] = "按存活时间过滤"
L["When |cffffd100Recommend Target Swaps|r is checked, this value determines which targets are counted for target swapping purposes.  If set to 5, target swapping will not be recommended if no other target will live 5 seconds or longer.  This can be beneficial to avoid applying damage-over-time effects to a target that will die too quickly to be damaged by them.\n\nSet to 0 to count all detected targets."] =
    "勾选|cffffd100允许切换目标|r后，此数值决定哪些目标会被计入切换目标的考量。如果设为 5，当没有其他目标能存活 5 秒或更久时，将不会推荐切换目标。这有助于避免对很快就会死亡、来不及受到伤害的目标施加持续伤害效果。\n\n设为 0 则统计所有检测到的目标。"
L["Minimum Targets for Dedicated AOE Recommendations"] = "专用 AOE 推荐的最少目标数"
L['When the AOE display is shown (or AOE mode is active), its recommendations will assume that there are at least this many targets available. \n\nThis can be useful with the Dual display mode to guarantee your AOE priority is shown if it doesn\'t normally change until, for example, 5 targets. \n\nUsing a setting of 5 would make sure the right priority is followed for "AOE" mode. Different values may be optimal different specializations and builds.'] =
    "当 AOE 显示框显示（或 AOE 模式激活）时，其推荐会假定至少有这么多目标。 \n\n配合双显示框模式使用时，如果你的 AOE 优先级通常要到例如 5 个目标时才会改变，这可以确保显示 AOE 优先级。 \n\n设为 5 可确保“AOE”模式遵循正确的优先级。不同专精和天赋配置的最佳数值可能不同。"
L["Performance"] = "性能"
L["Frame Budget"] = "帧预算"
L["This setting determines how much time can be used to calculate recommendations."] =
    "此设置决定可以用多少时间来计算推荐。"
L["\nThis setting determines how much time can be used to generate recommendations.\n\n|cFFFFD100• Higher values|r allow recommendations to |cFF00FF00update more quickly|r but may risk lowering your frame rate, especially when other addons are working at the same time.\n|cFFFFD100• Lower values|r mean recommendations may update more slowly but may |cFF00FF00preserve your frame rate|r.\n\nAdjust this budget to balance |cFF00FF00smooth gameplay|r and |cFF00FF00responsive recommendations|r. Use the highest value that feels smooth on your system without your screen freezing or stuttering.\n\n|cFF00B4FFDefault (recommended)|r: |cFFFFD10070%|r\n\n"] =
    "\n此设置决定可以用多少时间来生成推荐。\n\n|cFFFFD100• 较高的数值|r可以让推荐|cFF00FF00更新得更快|r，但可能会降低你的帧率，尤其是在其他插件同时运行时。\n|cFFFFD100• 较低的数值|r意味着推荐更新可能较慢，但可以|cFF00FF00保持你的帧率|r。\n\n调整此预算以平衡|cFF00FF00流畅的游戏体验|r和|cFF00FF00灵敏的推荐|r。在你的系统上不出现画面卡顿或冻结的前提下，使用感觉流畅的最高数值。\n\n|cFF00B4FF默认（推荐）|r：|cFFFFD10070%|r\n\n"
L["At |cFFFFD700%.1f FPS|r, a budget of |cFFFFD700%s%%|r allows up to |cFFFFD700%.2f ms|r of frame time per update. Recommendations that take longer to calculate will be delayed by at least 1 frame."] =
    "在 |cFFFFD700%.1f FPS|r 下，|cFFFFD700%s%%|r 的预算允许每次更新最多使用 |cFFFFD700%.2f 毫秒|r的帧时间。计算时间更长的推荐将至少延迟 1 帧。"
L["Forecast"] = "预测"
L["Forecast window (s)"] = "预测窗口（秒）"
L["How far ahead the recommendations look for the next affordable action. A resource paid by swings can take longer to arrive than one that regenerates steadily; raise it if the queue sits empty while that resource builds."] =
    "推荐向后预测多远来寻找下一个资源足够的动作。靠自动攻击获得的资源可能比稳定回复的资源积攒得更慢；如果在积攒该资源时队列一直是空的，请调高此值。"
L["\nThis setting determines how far ahead the Primary and AOE recommendations look for the next affordable action, and how far the resource forecast runs.\n\n|cFFFFD100• Higher values|r show the next action while a resource paid by swings is still building, so the queue |cFF00FF00stays filled at the pull|r, at a small cost per recommendation that grows with the window.\n|cFFFFD100• Lower values|r |cFF00FF00cost less|r and suit a resource that regenerates steadily.\n\nThe other displays (Cooldowns, Defensives, Interrupts) keep their own |cFFFFD100Forecast Period|r in their display settings.\n\n|cFF00B4FFDefault|r: |cFFFFD10015 s|r\n\n"] =
    "\n此设置决定主显示框和 AOE 显示框的推荐向后预测多远来寻找下一个资源足够的动作，以及资源预测的时长。\n\n|cFFFFD100• 较高的数值|r会在靠自动攻击获得的资源仍在积攒时就显示下一个动作，使队列|cFF00FF00在开怪时保持填满|r，每次推荐都会有少量开销，且随窗口增大而增加。\n|cFFFFD100• 较低的数值|r|cFF00FF00开销更小|r，适合稳定回复的资源。\n\n其他显示框（爆发、防御、打断）在各自的显示框设置中有独立的|cFFFFD100预测时长|r。\n\n|cFF00B4FF默认|r：|cFFFFD10015 秒|r\n\n"
L["A separate Cooldowns, Defensives or Interrupts display with a longer Forecast Period makes the resource forecast run that far."] =
    "如果单独的爆发、防御或打断显示框设置了更长的预测时长，资源预测也会延长到那么远。"
L["Current window: |cFF00FF00%s s|r"] = "当前窗口：|cFF00FF00%s 秒|r"
L["%s Preferences"] = "%s偏好设置"
L["No priorities on Forever for %s: Hekili Forever recommends nothing while this specialization is active."] =
    "Forever 上没有%s的优先级：此专精激活时，Hekili Forever 不会给出任何推荐。"
L["Priorities"] = "优先级"
L["Priorities (or action packs) are bundles of action lists used to make recommendations for each specialization."] =
    "优先级（或称优先级包）是动作列表的集合，用于为各个专精生成推荐。"
L["Priorities (or action packs) are bundles of action lists used to make recommendations for each specialization.  They can be customized and shared.  |cFFFF0000Imported SimulationCraft priorities often require some translation before they will work with this addon.  No support is offered for customized or imported priorities.|r"] =
    "优先级（或称优先级包）是动作列表的集合，用于为各个专精生成推荐。它们可以自定义和分享。|cFFFF0000导入的 SimulationCraft 优先级通常需要进行一些转换才能在本插件中使用。自定义或导入的优先级不提供任何支持。|r"
L["Create a New Priority"] = "创建新优先级"
L["Priority Name"] = "优先级名称"
L["Enter a new, unique name for this package.  Only alphanumeric characters, spaces, underscores, and apostrophes are allowed."] =
    "为此优先级包输入一个唯一的新名称。仅允许使用字母、数字、空格、下划线和撇号。"
L["Please specify a unique pack name."] = "请指定一个唯一的优先级包名称。"
L["UseItems is a reserved name."] = "UseItems 是保留名称。"
L["Don't get smart, missy."] = "别耍小聪明哦。"
L["Only alphanumeric characters, spaces, underscores, and apostrophes are allowed in pack names."] =
    "优先级包名称中仅允许使用字母、数字、空格、下划线和撇号。"
L["Specialization"] = "专精"
L["Create New Pack"] = "创建新优先级包"
L["Import / Export"] = "导入/导出"
L["Priorities can be Imported or Exported using encoded strings."] =
    "优先级可以通过编码字符串导入或导出。"
L["|cFF1EFF00Import / Export|r"] = "|cFF1EFF00导入/导出|r"
L["|cFFFF0000No support is offered for custom or imported priorities from elsewhere.|r\n\n|cFF00CCFFThe default priorities included within the addon are kept up to date, are compatible with your character, and do not require additional changes.|r\n\nPaste a Priority import string in the box below to begin."] =
    "|cFFFF0000对来自其他地方的自定义或导入优先级不提供任何支持。|r\n\n|cFF00CCFF插件内置的默认优先级会保持更新，与你的角色兼容，无需额外修改。|r\n\n在下方输入框中粘贴优先级导入字符串即可开始。"
L["Import Priority"] = "导入优先级"
L["Pack Name"] = "优先级包名称"
L["Pack Date"] = "优先级包日期"
L["Pack Specialization"] = "优先级包专精"
L["No Specialization Set"] = "未设置专精"
L["The imported Priority has no lists included."] = "导入的优先级不包含任何列表。"
L["The imported Priority has one action list:  %s."] = "导入的优先级包含一个动作列表：%s。"
L["The imported Priority has two action lists:  %s and %s."] = "导入的优先级包含两个动作列表：%s和%s。"
L["The imported Priority has the following lists included:  "] = "导入的优先级包含以下列表：  "
L["%s, and %s."] = "%s和%s。"
L['You already have a "%s" Priority.\nOverwrite it?'] =
    "你已经有一个名为“%s”的优先级。\n是否覆盖？"
L['Create a new Priority named "%s" from the imported data?'] =
    "是否用导入的数据创建一个名为“%s”的新优先级？"
L["Select a Priority pack to export."] = "选择要导出的优先级包。"
L["Priority Export String"] = "优先级导出字符串"
L["Press CTRL+A to select, then CTRL+C to copy."] = "按 CTRL+A 全选，然后按 CTRL+C 复制。"
L["Summary"] = "总览"
L["This is a default priority package.  It will be automatically updated when the addon is updated.  If you want to customize this priority, make a copy by clicking |TInterface\\Addons\\Hekili\\Textures\\WhiteCopy:0|t.|r"] =
    "这是一个默认优先级包，会在插件更新时自动更新。如果你想自定义此优先级，请点击 |TInterface\\Addons\\Hekili\\Textures\\WhiteCopy:0|t 创建副本。|r"
L["Active"] = "使用中"
L["If checked, the addon's recommendations for this specialization are based on this priority package."] =
    "勾选后，插件对此专精的推荐将基于此优先级包。"
L["Only alphanumeric characters, spaces, parentheses, underscores, and apostrophes are allowed in pack names."] =
    "优先级包名称中仅允许使用字母、数字、空格、括号、下划线和撇号。"
L["Copy Priority"] = "复制优先级"
L["Create a copy of this priority pack?"] = "是否创建此优先级包的副本？"
L["Reload Priority"] = "重新载入优先级"
L["Reload this priority pack from defaults?"] = "是否从默认设置重新载入此优先级包？"
L["Delete Priority"] = "删除优先级"
L["Delete this priority package?"] = "是否删除此优先级包？"
L["Source"] = "来源"
L["If this Priority was generated with a SimulationCraft profile, the profile can be stored or retrieved here.  The profile can also be re-imported or overwritten with a newer profile."] =
    "如果此优先级是由 SimulationCraft 配置文件生成的，可在此处保存或获取该配置文件。也可以重新导入该配置文件，或用更新的配置文件覆盖它。"
L["If the Priority is based on a SimulationCraft profile or a popular guide, it is a good idea to provide a link to the source (especially before sharing)."] =
    "如果此优先级基于 SimulationCraft 配置文件或某篇热门攻略，建议提供其来源链接（尤其是在分享之前）。"
L["Author"] = "作者"
L["The author field is automatically filled out when creating a new Priority.  You can update it here."] =
    "创建新优先级时会自动填写作者栏。你可以在此处修改。"
L["Last Updated"] = "最后更新"
L["This date is automatically updated when any changes are made to the action lists for this Priority."] =
    "此优先级的动作列表发生任何更改时，该日期都会自动更新。"
L["Priority (SimulationCraft Action Priority List)"] = "优先级（SimulationCraft 动作优先级列表）"
L["If this pack's action lists were imported from a SimulationCraft profile, the profile is included here."] =
    "如果此优先级包的动作列表是从 SimulationCraft 配置文件导入的，该配置文件会包含在此处。"
L["Changes will not be applied until Import is clicked."] = "点击“导入”后更改才会生效。"
L["|cFFFF0000You do not need to import a SimulationCraft profile to use this addon. No support is offered for custom or imported priorities from elsewhere.|r\n\n|cFF00CCFFThe default priorities included within the addon are kept up to date, are compatible with your character, and do not require additional changes.|r\n\n"] =
    "|cFFFF0000使用本插件无需导入 SimulationCraft 配置文件。对于自定义优先级或从其他来源导入的优先级，不提供任何支持。|r\n\n|cFF00CCFF插件内置的默认优先级会保持更新，与你的角色兼容，无需额外修改。|r\n\n"
L["%sImport"] = "%s导入"
L["Clear existing action list(s) and load the priority above."] =
    "清除现有动作列表，并载入上方的优先级。"
L["You must be in the |T%d:0|t |cFFFFD100%s|r specialization to import this priority."] =
    "你必须处于 |T%d:0|t |cFFFFD100%s|r 专精才能导入此优先级。"
L["\n|cFF00CCFFBefore trying to import a profile, please consider the following:|r\n\n |cFFFFD100•|r SimulationCraft action lists tend not to change significantly for individual characters.  The profiles are written to include conditions that work for all gear, talent, and other factors combined.\n\n |cFFFFD100•|r Most SimulationCraft action lists require some additional customization to work with the addon.  For example, |cFFFFD100target_if|r works, but very little can be detected on enemies you are not targeting; with |cFFFFD100min:|r or |cFFFFD100max:|r it has no effect, because Hekili cannot compare enemies.\n\n |cFFFFD100•|r Some SimulationCraft action profiles are revised for the addon to be more efficient and use less processing time.\n\n |cFFFFD100•|r This feature has been left in for tinkerers and advanced users.\n\n"] =
    "\n|cFF00CCFF在尝试导入配置文件之前，请考虑以下几点：|r\n\n |cFFFFD100•|r SimulationCraft 动作列表通常不会因角色不同而有明显变化。这些配置文件中的条件已综合考虑了所有装备、天赋及其他因素。\n\n |cFFFFD100•|r 大多数 SimulationCraft 动作列表需要额外调整才能在本插件中使用。例如，|cFFFFD100target_if|r 可以使用，但对于不是你目标的敌人，能检测到的信息非常少；带有 |cFFFFD100min:|r 或 |cFFFFD100max:|r 时无效，因为 Hekili 无法比较敌人。\n\n |cFFFFD100•|r 部分 SimulationCraft 动作配置文件已针对本插件进行修改，以提高效率、减少处理时间。\n\n |cFFFFD100•|r 保留此功能是为了方便喜欢折腾的玩家和高级用户。\n\n"
L["Import Log"] = "导入日志"
L["Action Lists"] = "动作列表"
L["Action Lists are used to determine which abilities should be used at what time."] =
    "动作列表用于决定在什么时候使用哪些技能。"
L["Action List"] = "动作列表"
L["Select the action list to view or modify."] = "选择要查看或修改的动作列表。"
L["Create a New Action List"] = "创建新动作列表"
L["Delete this Action List"] = "删除此动作列表"
L["Delete this action list?"] = "删除此动作列表？"
L["Entry"] = "条目"
L["Select the entry to modify in this action list.\n\nEntries in red are disabled, have no action set, have a conditional error, or use actions that are disabled/toggled off."] =
    "选择此动作列表中要修改的条目。\n\n红色条目表示已禁用、未设置动作、条件有错误，或使用了已禁用/开关已关闭的动作。"
L["Unassigned"] = "未分配"
L["reset |cff00ccff%s|r"] = "重置 |cff00ccff%s|r"
L["unassigned"] = "未分配"
L["|cff00ccff%s|r default = |cffffd100%s|r"] = "|cff00ccff%s|r 默认值 = |cffffd100%s|r"
L["set |cff00ccff%s|r = |cffffd100%s|r"] = "设置 |cff00ccff%s|r = |cffffd100%s|r"
L["nothing"] = "无"
L["%s, if |cffffd100%s|r"] = "%s，如果 |cffffd100%s|r"
L["|cff00ccff(not set)|r"] = "|cff00ccff（未设置）|r"
L["|cff00ccff(not found)|r"] = "|cff00ccff（未找到）|r"
L["Delete this entry?"] = "删除此条目？"
L["If disabled, this entry will not be shown even if its criteria are met."] =
    "如果禁用，即使满足条件，此条目也不会显示。"
L["Action"] = "动作"
L["Select the action that will be recommended when this entry's criteria are met."] =
    "选择满足此条目条件时要推荐的动作。"
L["Specify the buff to remove."] = "指定要移除的增益效果。"
L["Specify the rotation window to open or close."] = "指定要打开或关闭的循环窗口。"
L["Specify the action to cancel; the result is that the addon will allow the channel to be removed immediately."] =
    "指定要取消的动作；这样插件会允许立即中断该引导。"
L["When checked, this entry waits until the player has enough energy for the ability's full bonus from extra energy."] =
    "勾选后，此条目会等待玩家拥有足够的能量，以获得该技能消耗额外能量的全额加成。"
L["Captions are |cFFFF0000very|r short descriptions that can appear on the icon of a recommended ability.\n\nThis can be useful for understanding why an ability was recommended at a particular time.\n\nRequires Captions to be enabled on each display."] =
    "说明文字是可以显示在推荐技能图标上的|cFFFF0000非常|r简短的描述。\n\n这有助于理解某个技能为何在特定时间被推荐。\n\n需要在每个显示框上启用说明文字。"
L["Text shown on the recommendation while the Label Condition (if any) holds, e.g. a downranking note."] =
    "在标签条件（如有）成立时显示在推荐上的文字，例如降级技能的提示。"
L["If entered, the Label shows only while this is true."] = "填写后，仅在此条件为真时显示标签。"
L["A texture file ID or path to show on the recommendation in place of the ability's icon while the Icon Condition (if any) holds. A path is resolved when the list loads; a bare file ID is not checked."] =
    "在图标条件（如有）成立时，在推荐上代替技能图标显示的材质文件 ID 或路径。路径会在列表加载时解析；单独的文件 ID 不做检查。"
L["Not a texture file; this line's icon is not overridden."] = "不是材质文件；此行的图标不会被替换。"
L["If entered, the Icon shows only while this is true."] = "填写后，仅在此条件为真时显示图标。"
L["Condition"] = "条件"
L["This allows you to provide text that explains this entry, which will show when you Pause and mouseover the ability to see why this entry was recommended."] =
    "你可以在此提供解释此条目的文字；当你暂停并将鼠标悬停在技能上查看此条目的推荐原因时，会显示这些文字。"
L["Specify a name for this variable.  Variables must be lowercase with no spaces or symbols aside from the underscore."] =
    "为此变量指定名称。变量名必须为小写，不能包含空格，除下划线外不能包含任何符号。"
L["Variables must be at least 3 characters in length."] = "变量名至少需要 3 个字符。"
L["Invalid characters entered.  Try again."] = "输入了无效字符。请重试。"
L["Set Default Value"] = "设置默认值"
L["Not Set"] = "未设置"
L["Pool for Next Entry (%s)"] = "为下一条目攒资源（%s）"
L["If checked, the addon will pool resources until the next entry has enough resources to use."] =
    "勾选后，插件会攒资源，直到下一条目有足够的资源可以使用。"
L["Pooling Time"] = "攒资源时间"
L["Kept with the line and in exports, but it has no effect here: the entries below this one wait while its conditions are true, and are shown from the time they stop being true."] =
    "会随此行保留并包含在导出中，但在这里不起作用：此条目下方的条目会在其条件为真时等待，并从条件不再为真时开始显示。"
L["Specify the amount of extra resources to pool in addition to what is needed for the next entry."] =
    "指定在下一条目所需资源之外，还要额外攒多少资源。"
L["Specify Conditions that must be met for this action to be recommended or used in generating recommendations."] =
    "指定此动作被推荐或用于生成推荐时必须满足的条件。"
L["Provide the value to store (or calculate) when this variable is invoked.\n\nIf Conditions are provided, this value is set when Conditions are met."] =
    "提供调用此变量时要存储（或计算）的值。\n\n如果提供了条件，则在满足条件时设置此值。"
L["Provide the value to store (or calculate) if Conditions are not met."] =
    "提供不满足条件时要存储（或计算）的值。"
L["Display"] = "显示"
L["Show Unused Modifiers (if applicable)"] = "显示未使用的修饰符（如适用）"
L["If checked, additional modifiers that are not currently used by this entry."] =
    "勾选后，将显示此条目当前未使用的其他修饰符。"
L["If checked, the addon will check each available target and show whether to switch targets."] =
    "勾选后，插件会检查每个可用目标，并提示是否应切换目标。"
L["If cycle targets is checked, the addon will check up to the specified number of targets."] =
    "如果勾选了切换目标，插件最多会检查指定数量的目标。"
L["If checked, this entry can only be recommended when your character movement matches the setting."] =
    "勾选后，只有当你的角色移动状态与设置相符时，才会推荐此条目。"
L["If set, this entry can only be recommended when your movement matches the setting."] =
    "设置后，只有当你的移动状态与设置相符时，才会推荐此条目。"
L["If checked, this entry can be checked even if the global cooldown (GCD) is active."] =
    "勾选后，即使公共冷却（GCD）正在进行，也会检查此条目。"
L["If checked, this entry can be checked even if you are already casting or channeling."] =
    "勾选后，即使你正在施法或引导，也会检查此条目。"
L["If checked, this entry can only be used if you are channeling another spell."] =
    "勾选后，只有当你正在引导另一个法术时，才能使用此条目。"
L["Timeline style: 0 is off; a tier (1 highest) makes this entry a focus candidate. When it is predicted within the focus horizon it takes the Now circle; the lowest tier wins, then the soonest."] =
    "时间轴样式：0 为关闭；设置等级（1 为最高）会使此条目成为焦点候选。当它被预测在焦点时间范围内出现时，会占据“当前”圆圈；等级数字最小者优先，其次是最早出现者。"
L["If set, this entry cannot be recommended unless this time has passed since the last time the ability was used."] =
    "设置后，距上次使用该技能必须已过去这段时间，才会推荐此条目。"
L["If checked, the Conditions (above) must be met immediately for this action to be recommended or used."] =
    "勾选后，必须立即满足上述条件，此动作才会被推荐或使用。"
L["If entered, these Immediate Criteria must be met before the Conditions above will be tested."] =
    "如果填写，则必须先满足这些即时条件，才会检测上述条件。"
L["List Name"] = "列表名称"
L["Action list names should be at least 2 characters in length."] = "动作列表名称至少需要 2 个字符。"
L["There is already an action list by that name."] = "已存在同名的动作列表。"
L["Only alphanumeric characters and underscores can be used in list names."] =
    "列表名称只能使用字母、数字和下划线。"
L["Add List"] = "添加列表"
L["Cancel"] = "取消"
L["Create New Entry"] = "创建新条目"
L["|cff777777<No message provided>|r"] = "|cff777777<未提供消息>|r"
L["|cffa0a0ffAutomatic Stress Test:|r "] = "|cffa0a0ff自动压力测试：|r "
L["|cffff0000WARNING:|r There are unresolved Warnings related to this priority. Please review before exporting."] =
    "|cffff0000警告：|r存在与此优先级相关的未解决警告。导出前请先检查。"
L["|cffffff00NOTICE:|r There are unresolved Warnings since reloading the UI. These may not be related to this priority."] =
    "|cffffff00注意：|r自重载界面以来存在未解决的警告。这些警告可能与此优先级无关。"
L["|cff00ff00No warnings or errors detected!|r\n"] = "|cff00ff00未检测到警告或错误！|r\n"
L["Stress Test Results"] = "压力测试结果"
L["Toggles"] = "开关"
L["Toggles are keybindings that can be used to control which abilities may be recommended and where they are displayed."] =
    "开关是一组按键绑定，用于控制可以推荐哪些技能以及它们显示在哪里。"
L["Damage Cooldowns"] = "伤害爆发"
L["Toggle Major and Minor Cooldowns to ensure they are recommended at ideal times."] =
    "切换主要爆发和次要爆发，确保它们在理想时机被推荐。"
L["Major Cooldowns"] = "主要爆发"
L["Set a key to toggle recommendations of Major Cooldowns on or off."] =
    "设置一个按键，用于开启或关闭主要爆发的推荐。"
L["Enable Major Cooldowns"] = "启用主要爆发"
L["If checked, abilities and items that require the |cFFFFD100Major Cooldowns|r toggle can be recommended.\n\nThis toggle generally applies to major damage abilities with cooldowns of 60 seconds or greater.\n\nAbilities may be added/removed from this toggle in |cFFFFD100Abilities|r and/or |cFFFFD100Gear and Items|r sections."] =
    "勾选后，可以推荐需要|cFFFFD100主要爆发|r开关的技能和物品。\n\n此开关通常适用于冷却时间为 60 秒或更长的主要伤害技能。\n\n可以在|cFFFFD100技能|r和/或|cFFFFD100装备和物品|r部分中将技能加入此开关或从中移除。"
L["Show in Separate %s Cooldowns Display"] = "在单独的 %s 爆发显示框中显示"
L["If checked, abilities controlled by this toggle will be shown separately in your |W%s |cFFFFD100Major Cooldowns|r|w display when the toggle is enabled.\n\nThis is an experimental feature and may not work well for some specializations."] =
    "勾选后，此开关启用时，受其控制的技能会单独显示在你的|W%s |cFFFFD100主要爆发|r|w显示框中。\n\n这是一项实验性功能，对某些专精可能效果不佳。"
L["Active During %s"] = "%s 期间生效"
L["If checked, when any %s effect is active, the |cFFFFD100Major Cooldowns|r toggle will be treated as enabled, even if unchecked."] =
    "勾选后，当任何 %s 效果生效时，即使|cFFFFD100主要爆发|r开关未勾选，也会视为已启用。"
L["If checked, when %s is active, the |cFFFFD100Major Cooldowns|r toggle will be treated as enabled, even if unchecked."] =
    "勾选后，当 %s 生效时，即使|cFFFFD100主要爆发|r开关未勾选，也会视为已启用。"
L["Minor Cooldowns"] = "次要爆发"
L["Set a key to toggle recommendations of Minor Cooldowns on or off."] =
    "设置一个按键，用于开启或关闭次要爆发的推荐。"
L["Enable Minor Cooldowns"] = "启用次要爆发"
L["If checked, abilities that require the |cFFFFD100Minor Cooldowns|r toggle can be recommended.\n\nThis toggle generally applies to damage-boosting abilities with a cooldown of 30 to 60 seconds, or abilities that you may want to control separately from your major cooldowns.\n\nAbilities may be added/removed from this toggle in |cFFFFD100Abilities|r and/or |cFFFFD100Gear and Items|r sections."] =
    "勾选后，可以推荐需要|cFFFFD100次要爆发|r开关的技能。\n\n此开关通常适用于冷却时间为 30 到 60 秒的伤害增强技能，或你希望与主要爆发分开控制的技能。\n\n可以在|cFFFFD100技能|r和/或|cFFFFD100装备和物品|r部分中将技能加入此开关或从中移除。"
L["Auto-Enable when |cFFFFD100Major Cooldowns|r Active"] = "|cFFFFD100主要爆发|r生效时自动启用"
L["If checked, when |cFFFFD100Major Cooldowns|r are enabled (or auto-enabled), your |cFFFFD100Minor Cooldowns|r may be recommended even if the toggle itself is not checked."] =
    "勾选后，当|cFFFFD100主要爆发|r已启用（或自动启用）时，即使|cFFFFD100次要爆发|r开关本身未勾选，也可能推荐次要爆发。"
L["Set a key to toggle recommendations of Potions on or off."] =
    "设置一个按键，用于开启或关闭药水的推荐。"
L["Enable Potions"] = "启用药水"
L["If checked, abilities that require the |cFFFFD100Potions|r toggle can be recommended."] =
    "勾选后，可以推荐需要|cFFFFD100药水|r开关的技能。"
L["If checked, when |cFFFFD100Major Cooldowns|r are enabled (or auto-enabled), your |cFFFFD100Potions|r may be recommended even if the toggle itself is not checked."] =
    "勾选后，当|cFFFFD100主要爆发|r已启用（或自动启用）时，即使|cFFFFD100药水|r开关本身未勾选，也可能推荐药水。"
L["Toggle whether priorities that move to reach the next ability show it out of range."] =
    "切换：需要移动才能施放下一个技能的优先级，超出距离时是否仍显示该技能。"
L["Set a key to toggle Movement on or off."] = "设置一个按键来开启或关闭移动。"
L["Enable Movement"] = "启用移动"
L["If checked, a priority that moves to reach its next ability shows that ability while you are out of range, tinted as out of range. If unchecked, the ability is hidden until you are in range."] =
    "勾选后，需要移动才能施放下一个技能的优先级会在你超出距离时仍显示该技能，并按超出距离着色。不勾选时，该技能会隐藏，直到你进入距离。"
L["Interrupts and Defensives"] = "打断和防御技能"
L["Toggle Interrupts (and other utility) and Defensives as needed."] =
    "根据需要切换打断（及其他功能性技能）和防御技能。"
L["Set a key to toggle recommendations of Interrupts (or utility abilities) on or off."] =
    "设置一个按键，用于开启或关闭打断（或功能性技能）的推荐。"
L["Enable Interrupts"] = "启用打断"
L["If checked, abilities that require the |cFFFFD100Interrupts|r toggle can be recommended"] =
    "勾选后，可以推荐需要|cFFFFD100打断|r开关的技能。"
L["Show in Separate %s Interrupts Display"] = "在单独的 %s 打断显示框中显示"
L["If checked, abilities that require the |cFFFFD100Interrupts|r toggle will be shown separately in your %s Interrupts display."] =
    "勾选后，需要|cFFFFD100打断|r开关的技能会单独显示在你的 %s 打断显示框中。"
L["Interrupt Timing"] = "打断时机"
L["By default, interrupts are recommended when an enemy's cast has 0.25 seconds (or less) remaining.\n\nIf set to 2, an interrupt could be recommended when the cast has less than 2 seconds remaining.\n\nAn interrupt that triggers the global cooldown is recommended earlier, once your usual global cooldown plus this time remain."] =
    "默认情况下，当敌人的施法剩余 0.25 秒（或更少）时推荐打断。\n\n如果设置为 2，则在施法剩余不到 2 秒时就可能推荐打断。\n\n会触发公共冷却的打断会更早推荐：施法剩余时间只剩你通常的公共冷却时间加上此时间时即推荐。"
L["Set a key to toggle recommendations of Defensives on or off.\n\nThis toggle applies primarily to Tank specializations."] =
    "设置一个按键，用于开启或关闭防御技能的推荐。\n\n此开关主要适用于坦克专精。"
L["Enable Defensives"] = "启用防御技能"
L["If checked, abilities that require the |cFFFFD100Defensives|r toggle can be recommended.\n\nThis toggle applies primarily to Tank specializations."] =
    "勾选后，可以推荐需要|cFFFFD100防御技能|r开关的技能。\n\n此开关主要适用于坦克专精。"
L["Show in Separate %s Defensives Display"] = "在单独的 %s 防御显示框中显示"
L["If checked, defensive/mitigation abilities will be shown separately in your |W%s |cFFFFD100Defensives|r|w display.\n\nThis toggle applies primarily to Tank specializations."] =
    "勾选后，防御/减伤技能会单独显示在你的|W%s |cFFFFD100防御|r|w显示框中。\n\n此开关主要适用于坦克专精。"
L["Display Control"] = "显示控制"
L["Cycle through your preferred Display Modes using the keybinding you select."] =
    "使用你选择的按键绑定，在你偏好的显示模式之间循环切换。"
L["Display Mode"] = "显示模式"
L["Pressing this binding will cycle your Display Mode through the options checked below."] =
    "按下此按键绑定，会在下方勾选的选项之间循环切换显示模式。"
L["Select Display Mode"] = "选择显示模式"
L["Select your Display Mode."] = "选择你的显示模式。"
L["Automatic"] = "自动"
L["Single-Target"] = "单体"
L["AOE (Multi-Target)"] = "AOE（多目标）"
L["Fixed Dual Display"] = "固定双显示框"
L["Reactive Dual Display"] = "响应式双显示框"
L["Select the |cFFFFD100Display Modes|r that you wish to use.  Each time you press your |cFFFFD100Display Mode|r keybinding, the addon will switch to the next checked mode."] =
    "选择你想使用的|cFFFFD100显示模式|r。每次按下|cFFFFD100显示模式|r按键绑定时，插件都会切换到下一个已勾选的模式。"
L["(Default)"] = "（默认）"
L["If checked, the Display Mode toggle can select Automatic mode.\n\nThe Primary display shows recommendations based upon the detected number of enemies (based on your specialization's options)."] =
    "勾选后，显示模式开关可以选择自动模式。\n\n主显示框会根据检测到的敌人数量（取决于你的专精选项）显示推荐。"
L["%s Uses Primary Display\n%s Recommendations based on Targets Detected"] =
    "%s 使用主显示框\n%s 根据检测到的目标数量推荐"
L["If checked, the Display Mode toggle can select Single-Target mode.\n\nThe Primary display shows recommendations as though you have one target (even if more targets are detected)."] =
    "勾选后，显示模式开关可以选择单体模式。\n\n主显示框会按只有一个目标的情况显示推荐（即使检测到更多目标）。"
L["%s Uses Primary Display\n%s Recommendations based on 1 Target\n%s Useful when Focusing Damage on a High-Priority Enemy"] =
    "%s 使用主显示框\n%s 按 1 个目标推荐\n%s 适合集中伤害攻击高优先级敌人时使用"
L["If checked, the Display Mode toggle can select AOE mode.\n\nThe Primary display shows recommendations as though you have at least |cFFFFD100%d|r targets (even if fewer are detected).\n\nThe number of targets is set in your specialization's options."] =
    "勾选后，显示模式开关可以选择 AOE 模式。\n\n主显示框会按至少有 |cFFFFD100%d|r 个目标的情况显示推荐（即使检测到的目标更少）。\n\n目标数量在你的专精选项中设置。"
L["%s Uses Primary Display\n%s Recommendations based on at least |cFFFFD100%d|r Targets\n"] =
    "%s 使用主显示框\n%s 按至少 |cFFFFD100%d|r 个目标推荐\n"
L["Dual"] = "双显示框"
L["If checked, the Display Mode toggle can select Dual mode.\n\nThe Primary display shows single-target recommendations and the AOE display shows recommendations for |cFFFFD100%d|r or more targets (even if fewer are detected).\n\nThe number of AOE targets is set in your specialization's options."] =
    "勾选后，显示模式开关可以选择双显示框模式。\n\n主显示框显示单体推荐，AOE 显示框显示 |cFFFFD100%d|r 个或更多目标的推荐（即使检测到的目标更少）。\n\nAOE 目标数量在你的专精选项中设置。"
L["%s Uses Two Displays: Primary and AOE\n%s Primary Display's Recommendations based on 1 Target\n%s AOE Display's Recommendations based on at least |cFFFFD100%d|r Targets\n%s Useful for Ranged Specializations using Damage-Based Target Detection\n"] =
    "%s 使用两个显示框：主显示框和 AOE 显示框\n%s 主显示框按 1 个目标推荐\n%s AOE 显示框按至少 |cFFFFD100%d|r 个目标推荐\n%s 适合使用基于伤害的目标检测的远程专精\n"
L["If checked, the Display Mode toggle can select Reactive mode.\n\nThe Primary display shows single-target recommendations, while the AOE display remains hidden until/unless |cFFFFD100%d|r or more targets are detected."] =
    "勾选后，显示模式开关可以选择响应式模式。\n\n主显示框显示单体推荐，而 AOE 显示框保持隐藏，直到检测到 |cFFFFD100%d|r 个或更多目标时才显示。"
L["%s Uses Two Displays: Primary and AOE\n%s Primary Display's Recommendations based on 1 Target\n%s AOE Display Shown when |cFFFFD100%d|r+ Targets Detected"] =
    "%s 使用两个显示框：主显示框和 AOE 显示框\n%s 主显示框按 1 个目标推荐\n%s 检测到 |cFFFFD100%d|r 个或更多目标时显示 AOE 显示框"
L["Troubleshooting"] = "故障排除"
L["These keybindings help provide critical information when troubleshooting or reporting issues."] =
    "这些按键绑定可在排除故障或报告问题时提供关键信息。"
L["Unpause"] = "取消暂停"
L["Pause"] = "暂停"
L["Set a key to pause processing of your action lists. Your current display(s) will freeze, and you can mouseover each icon to see information about the displayed action.\n\nThis will also create a Snapshot that can be used for troubleshooting and error reporting."] =
    "设置一个按键，用于暂停处理你的动作列表。当前的显示框会冻结，你可以将鼠标悬停在每个图标上，查看所显示动作的相关信息。\n\n这还会创建一个快照，可用于故障排除和错误报告。"
L["Snapshot"] = "快照"
L["Set a key to make a snapshot (without pausing) that can be viewed on the Snapshots tab.  This can be useful information for testing and debugging."] =
    "设置一个按键，用于创建快照（不暂停），快照可在“快照”标签页中查看。这对测试和调试很有帮助。"
L["Custom Toggles"] = "自定义开关"
L["These toggles allow for the creation of custom keybindings to control specific abilities."] =
    "这些开关可用于创建自定义按键绑定，以控制特定技能。"
L["Custom #1"] = "自定义 #1"
L["Set a key to toggle your first custom set."] = "设置一个按键，用于切换你的第一组自定义技能。"
L["Enable Custom #1"] = "启用自定义 #1"
L["If checked, abilities linked to Custom #1 can be recommended."] =
    "勾选后，可以推荐关联到自定义 #1 的技能。"
L["Custom #1 Name"] = "自定义 #1 名称"
L["Specify a descriptive name for this custom toggle."] = "为此自定义开关指定一个描述性名称。"
L["Custom #2"] = "自定义 #2"
L["Set a key to toggle your second custom set."] = "设置一个按键，用于切换你的第二组自定义技能。"
L["Enable Custom #2"] = "启用自定义 #2"
L["If checked, abilities linked to Custom #2 can be recommended."] =
    "勾选后，可以推荐关联到自定义 #2 的技能。"
L["Custom #2 Name"] = "自定义 #2 名称"
L["Skeleton"] = "骨架"
L["A rough skeleton of your current spec, for development purposes only."] =
    "当前专精的粗略骨架，仅供开发使用。"
L["Generate Skeleton"] = "生成骨架"
L["Warnings"] = "警告"
L["Warning Identifier"] = "警告标识"
L["Warning Information"] = "警告信息"
L["General"] = "常规"
L["Welcome to Hekili Forever; includes general information and essential links."] =
    "欢迎使用 Hekili Forever；包含基本信息和重要链接。"
L["Enables or disables the addon."] = "启用或禁用本插件。"
L["Hide Minimap Icon"] = "隐藏小地图图标"
L["If checked, the minimap icon will be hidden."] = "勾选后，将隐藏小地图图标。"
L["Monitor Performance"] = "监控性能"
L["If checked, the addon will track processing time and volume of events."] =
    "勾选后，插件会记录处理时间和事件数量。"
L["|cFF00CCFFHekili Forever|r is a fork of the original |cFFFFD100Hekili|r project, made with the explicit permission of its original author. It is based on the original work by Hekili and its maintainers, modified for WoW Forever by defzach from October 2026, and it is |cffff0000not|r the original project: please report problems on the Hekili Forever GitHub page below, never to the original Hekili authors.\n\nHekili Forever is free software under the GNU General Public License version 3 or (at your option) any later version; the full text is in the LICENSE file in the addon folder.\n\nSee the |cFFFFD100Snapshots (Troubleshooting)|r section for how to report a bug.\n\n"] =
    "|cFF00CCFFHekili Forever|r 是原版 |cFFFFD100Hekili|r 项目的分支，已获得原作者的明确许可。它基于 Hekili 及其维护者的原始作品，自 2026 年 10 月起由 defzach 针对 WoW Forever 修改，由财高八抖汉化，|cffff0000并非|r原版项目：请在下方的 Hekili Forever GitHub 页面报告问题，切勿向原版 Hekili 的作者报告。\n\nHekili Forever 是自由软件，依据 GNU 通用公共许可证第 3 版或（由你选择）任何更高版本发布；完整文本见插件文件夹中的 LICENSE 文件。\n\n有关如何报告错误，请参阅|cFFFFD100快照（故障排除）|r部分。\n\n"
L["Find Hekili Forever updates on GitHub."] = "在 GitHub 上获取 Hekili Forever 更新。"
L["Find Hekili Forever updates on CurseForge."] = "在 CurseForge 上获取 Hekili Forever 更新。"
L["Report Issue"] = "报告问题"
L["APL Reference"] = "APL 参考"
L["Getting Started"] = "入门"
L["This section serves as a quick tutorial and explanation of the addon."] =
    "本部分是插件的快速教程和说明。"
L["Welcome to Hekili Forever\n"] = "欢迎使用 Hekili Forever\n"
L["This section is a quick overview of the addon basics. At the end, you will also find answers to a few of the most common questions we get on GitHub. \n\n|cFF00CCFFTaking a couple minutes to read it is highly encouraged to improve your experience!|r\n\n"] =
    "本部分简要介绍插件的基础知识。在最后，你还会看到我们在 GitHub 上最常收到的几个问题的解答。\n\n|cFF00CCFF强烈建议花几分钟阅读，以改善你的使用体验！|r\n\n"
L["How To Use Toggles"] = "如何使用开关"
L["The addon has several |cFFFFD100Toggles|r available that help you control the type of recommendations you receive while in combat, which can be toggled via hotkeys.  See the |cFFFFD100Toggles|r section for specifics.\n\n|cFFFFD100Damage Cooldowns|r:  Your major DPS cooldowns are assigned to the |cFF00CCFFCooldowns|r toggle.  This allows you to enable/disable these abilities in combat by using a keybind, which can prevent the addon from recommending your important cooldowns in some undesireable scenarios such as: \n• At the end of a dungeon pack\n• During a raid boss invulnerability phase, or right before a bonus damage phase\n\nYou can add/remove abilities from these toggles in the |cFFFFD100Abilities|r or |cFFFFD100Gear and Items|r sections. \n\n|cFF00CCFFLearning to use the Cooldowns toggle while playing can greatly increase your dps!|r\n\n"] =
    "本插件提供多个|cFFFFD100开关|r，帮助你控制战斗中收到的推荐类型，可通过快捷键切换。详见|cFFFFD100开关|r部分。\n\n|cFFFFD100伤害爆发|r：你的主要 DPS 爆发技能被分配到|cFF00CCFF主要爆发|r开关。这样你就可以在战斗中用按键启用/禁用这些技能，从而避免插件在某些不合适的场景中推荐你的重要爆发技能，例如：\n• 地下城一波怪快打完时\n• 团队副本首领的无敌阶段期间，或伤害加成阶段即将开始之前\n\n你可以在|cFFFFD100技能|r或|cFFFFD100装备和物品|r部分中将技能加入这些开关或从中移除。\n\n|cFF00CCFF学会在游戏中使用主要爆发开关，可以大幅提升你的 DPS！|r\n\n"
L["Setting up your displays"] = "设置显示框"
L["|cFFFFD100Displays|r are where Hekili Forever shows you the recommended spells and items to cast, with the |cFF00CCFFPrimary|r display being your DPS priority. When this options window is open, all displays are visible.\n\n|cFFFFD100Displays|r can be moved by:\n• Clicking and Dragging them\n  - You can move this window out of the way by clicking the |cFFFFD100Hekili Forever %s |rtitle at the very top and dragging it out of the way.\n  - Or, you can type |cFFFFD100/hek move|r to allow displays to be moved, but without opening the options. Type it again to lock the displays.\n• Setting precise X/Y positioning in the |cFFFFD100Displays|r section, on each display's |cFFFFD100Icon|r tab.\n\nBy default, the addon uses |cFFFFD100Automatic|r Mode, which decides whether to do a |cFF00CCFFSingle-Target|r or |cFF00CCFFAoE (Multi-Target)|r rotation based on the number of targets detected. You can enable other types of displays in the |cFFFFD100Toggles|r > |cFFFFD100Display Control|r section. There are also other types of displays you can use, with options to display them separately from your |cFF00CCFFPrimary|r display.\n\nAdditional Displays:\n• |cFF00CCFFCooldowns|r\n• |cFF00CCFFInterrupts|r\n• |cFF00CCFFDefensives|r\n\n"] =
    "|cFFFFD100显示框|r是 Hekili Forever 向你展示推荐施放的法术和物品的地方，其中|cFF00CCFF主显示框|r显示你的 DPS 优先级。打开此选项窗口时，所有显示框都可见。\n\n|cFFFFD100显示框|r可通过以下方式移动：\n• 点击并拖动\n  - 你可以点击最顶部的|cFFFFD100Hekili Forever %s |r标题并拖动，把此窗口挪开。\n  - 或者，输入 |cFFFFD100/hek move|r，即可在不打开选项的情况下移动显示框。再次输入即可锁定显示框。\n• 在|cFFFFD100显示框|r部分中，于每个显示框的|cFFFFD100图标|r标签页设置精确的 X/Y 位置。\n\n默认情况下，插件使用|cFFFFD100自动|r模式，根据检测到的目标数量决定使用|cFF00CCFF单体|r还是|cFF00CCFFAOE（多目标）|r循环。你可以在|cFFFFD100开关|r > |cFFFFD100显示控制|r部分启用其他类型的显示框。还有其他类型的显示框可供使用，并可选择与|cFF00CCFF主显示框|r分开显示。\n\n额外显示框：\n• |cFF00CCFF爆发|r\n• |cFF00CCFF打断|r\n• |cFF00CCFF防御|r\n\n"
L["Common questions and problems"] = "常见问题"
L["Top 3 questions/problems\n\n1. My keybinds aren't showing up right\n- |cFF00CCFFThis can happen with macros or stealth bars sometimes. You can manually tell the addon what keybind to use in the|r |cFFFFD100Abilities|r |cFF00CCFFsection. Find the spell from the dropdown and use the|r |cFFFFD100Override Keybind|r |cFF00CCFFbox. Same can be done with trinkets under|r |cFFFFD100Gear and Items|r.\n\n2. I don't recognize this spell! What is it?\n- |cFF00CCFFIt's probably a trinket. You can press |cFFFFD100alt-shift-p|r to pause the addon and hover over the icon to see what it is!|r\n\n3. How do I disable a certain ability or trinket?\n- |cFF00CCFFHead over to |cFFFFD100Abilities|r or |cFFFFD100Gear and Items|r, find it in the dropdown list, and disable it.\n\n|r\nI made it to the bottom but I still have an issue!\n- |cFF00CCFFHead on over to|r |cFFFFD100Snapshots (Troubleshooting)|r |cFF00CCFFfor more detailed instructions."] =
    "三大常见问题\n\n1. 我的快捷键显示不正确\n- |cFF00CCFF使用宏或潜行动作条时有时会出现这种情况。你可以在|r|cFFFFD100技能|r|cFF00CCFF部分手动指定插件使用的快捷键。在下拉菜单中找到该法术，然后使用|r|cFFFFD100覆盖快捷键文字|r|cFF00CCFF输入框。饰品也可以在|r|cFFFFD100装备和物品|r中进行同样的设置。\n\n2. 我不认识这个法术！它是什么？\n- |cFF00CCFF它很可能是饰品。你可以按 |cFFFFD100alt-shift-p|r 暂停插件，然后将鼠标悬停在图标上查看它是什么！|r\n\n3. 如何禁用某个技能或饰品？\n- |cFF00CCFF前往|cFFFFD100技能|r或|cFFFFD100装备和物品|r，在下拉列表中找到它并禁用。\n\n|r\n我已经看到最底部了，但问题仍然存在！\n- |cFF00CCFF请前往|r|cFFFFD100快照（故障排除）|r|cFF00CCFF查看更详细的说明。"
L["Abilities"] = "技能"
L["Edit specific abilities, such as disabling, assigning to a toggle, overriding the keybind text or icon and more."] =
    "编辑特定技能，例如禁用、分配到开关、覆盖快捷键文字或图标等。"
L["These options apply to your selected specialization."] = "这些选项适用于你当前选择的专精。"
L["Gear and Items"] = "装备和物品"
L["Edit specific items, such as disabling, assigning to a toggle, overriding the keybind text and more."] =
    "编辑特定物品，例如禁用、分配到开关、覆盖快捷键文字等。"
L["Disable Gear and Items"] = "禁用装备和物品"
L["If checked, no equipped trinkets, weapons, or armor with |cFF00FF00Use:|r effects will be recommended for |cFFFFD100%s|r, regardless of any other options selected below."] =
    "勾选后，无论下方选择了任何其他选项，都不会为|cFFFFD100%s|r推荐任何带有|cFF00FF00使用：|r效果的已装备饰品、武器或护甲。"
L["this specialization"] = "此专精"
L["Cooldown Manager"] = "冷却管理器"
L["Hekili reads the Cooldown Manager to see when your buffs and debuffs are up. Turn a switch off and Hekili ignores that aura's items there. |cffffd100Gold|r: on a bar. |cff808080Grey|r: not on a bar; its switch applies when you add it."] =
    "Hekili 通过读取冷却管理器来得知你的增益和减益效果何时生效。关闭某个开关后，Hekili 会忽略冷却管理器中该光环的项目。|cffffd100金色|r：已在条上。|cff808080灰色|r：不在条上；添加到条上后开关生效。"
L["Hekili tracks your buffs, debuffs and their stacks through the Cooldown Manager. Let Hekili set it up for you for more accurate recommendations; allowing Hekili to manage your cooldown manager will hide its icons, and you can switch back any time."] =
    "Hekili 通过冷却管理器追踪你的增益、减益效果及其层数。让 Hekili 为你设置它，可以获得更准确的推荐；允许 Hekili 管理你的冷却管理器会隐藏它的图标，你也可以随时切换回来。"
L['Adds a layout "Hekili" that shows every aura Hekili reads, and hides the Cooldown Manager\'s icons and bars. Your own layout is saved first.'] =
    "添加一个名为“Hekili”的布局，显示 Hekili 读取的每个光环，并隐藏冷却管理器的图标和状态栏。会先保存你自己的布局。"
L['Let Hekili arrange the Cooldown Manager?\n\nA new layout "Hekili" (1 of your 5 layout slots) shows every aura Hekili reads. The Cooldown Manager\'s icons and bars become invisible. Your current layout is saved first: Restore puts it back exactly. A reload is needed to finish. Not available in combat.'] =
    "让 Hekili 布置冷却管理器？\n\n新布局“Hekili”（占用你 5 个布局栏位中的 1 个）会显示 Hekili 读取的每个光环。冷却管理器的图标和状态栏将变为不可见。会先保存你当前的布局：“恢复”可以将其原样恢复。需要重载才能完成。战斗中不可用。"
L["Undo"] = "撤销"
L["Restore my Cooldown Manager"] = "恢复我的冷却管理器"
L["Puts your own Cooldown Manager layout back: exactly as it was when nothing else changed, else only the Hekili layout is removed."] =
    "恢复你自己的冷却管理器布局：如果没有其他更改，则完全恢复原样；否则只移除 Hekili 布局。"
L["Changes apply after combat."] = "更改将在战斗结束后生效。"
L["Snapshots (Troubleshooting)"] = "快照（故障排除）"
L["Learn how to report an issue with the addon, such as incorrect recommendations or bugs."] =
    "了解如何报告插件问题，例如推荐错误或程序错误。"
L["Snapshots"] = "快照"
L["Select a Snapshot"] = "选择快照"
L["Select a Snapshot to export."] = "选择要导出的快照。"
L["No snapshots have been generated."] = "尚未生成任何快照。"
L["Take Screenshot"] = "截图"
L["If checked, the addon will take a screenshot when you manually create a snapshot.\n\nSubmitting both with your issue tickets will provide useful information for investigation purposes."] =
    "勾选后，手动创建快照时插件会同时截图。\n\n在问题报告中同时提交两者，可为调查提供有用的信息。"
L["What is a snapshot?"] = "什么是快照？"
L["Snapshots are logs of the addon's decision-making process for a set of recommendations.  If you have questions about -- or disagree with -- the addon's recommendations, reviewing a snapshot can help identify what factors led to the specific recommendations that you saw.\n\nSnapshots only capture a specific point in time, and explain the current recommendation as well as all future recommendations based on icons shown. So if you show 3 icons in the addon, the snapshot will explain the current recommendation and the next 2.\n\nYou can also freeze the addon's recommendations using the |cffffd100Pause|r binding ( |cffffd100%s|r ).  Doing so will freeze the addon's recommendations, allowing you to mouseover the display and see which conditions were met to display those recommendations.  Press Pause again to unfreeze the addon.\n\n"] =
    "快照是插件针对一组推荐的决策过程记录。如果你对插件的推荐有疑问或不认同，查看快照可以帮助找出导致你看到这些推荐的具体因素。\n\n快照只记录某一特定时间点，会解释当前推荐以及根据所显示图标得出的所有后续推荐。因此，如果你在插件中显示 3 个图标，快照会解释当前推荐和接下来的 2 个推荐。\n\n你也可以使用|cffffd100暂停|r按键绑定（|cffffd100%s|r）冻结插件的推荐。这样会冻结插件的推荐，让你可以将鼠标悬停在显示框上，查看满足了哪些条件才显示这些推荐。再次按下暂停即可解除冻结。\n\n"
L["NOT BOUND"] = "未绑定"
L["How do I get one?"] = "如何获取快照？"
L["|cFFFFD100When should I do it|r\nYou should generate the snapshot when the issue is actively happening. If you look at the recommendations and think \"this seems wrong\", that's when you should do it. Most of the time, issues can be recreated on an enemy in the open world.\n\nFor example, if the issue usually happens 20 seconds into your rotation, then an out-of-combat prepull snapshot isn't going to help the Dev or other community members diagnose and fix the issue.\n\n|cFFFFD100How do I do it|r\nYou can generate a snapshot one of 2 ways:\n• Pressing the snapshot keybind: |cffffd100%s|r\n• Pressing the pause keybind: |cffffd100%s|r\n\n|cFFFFD100Okay I made one, where is it?|r\nThe snapshot can be retrieved by picking it from dropdown list near the top of this window, then copying it from the textbox that appears. Be sure to press |cFFFFD100Ctrl + A|r before copying it so that you get the entire thing. It should be very, very long."] =
    "|cFFFFD100什么时候创建|r\n应在问题正在发生时创建快照。如果你看着推荐觉得“这好像不对”，那就是该创建的时候。大多数情况下，问题都可以在野外的敌人身上重现。\n\n例如，如果问题通常在你的循环开始 20 秒后出现，那么脱战时的开怪前快照并不能帮助开发者或其他社区成员诊断和修复问题。\n\n|cFFFFD100如何创建|r\n你可以通过以下 2 种方式之一创建快照：\n• 按下快照快捷键：|cffffd100%s|r\n• 按下暂停快捷键：|cffffd100%s|r\n\n|cFFFFD100好了，我创建了一个，它在哪里？|r\n在此窗口顶部附近的下拉列表中选择该快照，然后从出现的文本框中复制即可。复制前请务必按 |cFFFFD100Ctrl + A|r，以确保复制全部内容。它应该非常非常长。"
L["How to Submit"] = "如何提交"
L["With the Snapshot Data copied to your clipboard, navigate to Pastebin."] =
    "将快照数据复制到剪贴板后，前往 Pastebin。"
L["Paste the Snapshot Data in the large textbox ( |cFFFFD100CTRL+V|r ), then click |cFFFFD100Create New Paste|r.\n\nCopy the link address from your browser and provide it in a GitHub issue report on the Hekili Forever page."] =
    "将快照数据粘贴到大文本框中（|cFFFFD100CTRL+V|r），然后点击 |cFFFFD100Create New Paste|r。\n\n从浏览器复制链接地址，并在 Hekili Forever 页面上的 GitHub 问题报告中提供该链接。"
L["GitHub Issues"] = "GitHub 问题页"
L["Snapshot Data"] = "快照数据"
L["Click here and press CTRL+A, CTRL+C to copy the snapshot.\n\nPaste in a text editor to review or upload to Pastebin to support an issue ticket."] =
    "点击此处并按 CTRL+A、CTRL+C 复制快照。\n\n可粘贴到文本编辑器中查看，或上传到 Pastebin 附在问题报告中。"
L["|cFF00CCFFClick the textbox above and press |cFFFFD100CTRL+A|r to select ALL text and |cFFFFD100CTRL+C|r to copy it to the clipboard.\n\nWhen pasted to a text file or Pastebin.org, the snapshot should be hundreds or thousands of lines long."] =
    "|cFF00CCFF点击上方文本框，按 |cFFFFD100CTRL+A|r 选择全部文本，再按 |cFFFFD100CTRL+C|r 复制到剪贴板。\n\n粘贴到文本文件或 Pastebin.org 后，快照应有成百上千行。"
L["Unable to decode."] = "无法解码。"
L["Unable to decompress decoded string."] = "无法解压已解码的字符串。"
L["Unable to deserialized decompressed string: %s"] = "无法反序列化已解压的字符串：%s"
L["Unable to restore Priority from the provided string."] = "无法从提供的字符串还原优先级。"
L["This preset is for another specialization."] = "该预设属于另一个专精。"
L["Attempted to serialize an invalid display (%s)"] = "尝试序列化无效的显示框（%s）"
L["No displays selected to export."] = "未选择要导出的显示框。"
L["Unable to restore Style from the provided string."] = "无法从提供的字符串恢复样式。"
L["Line %s: Converted '%s' to '%s' (%sx)."] = "第 %s 行：已将“%s”转换为“%s”（%sx）。"
L["Line %s: Converted '%s' to '%s'."] = "第 %s 行：已将“%s”转换为“%s”。"
L["Line %s: Converted operations in '%s' to '%s'."] = "第 %s 行：已将“%s”中的运算转换为“%s”。"
L["Line %s: Unclosed '(' in '%s'; split at every comma."] =
    "第 %s 行：“%s”中有未闭合的“(”；已在每个逗号处拆分。"
L["Line %s: Unsupported action '%s'."] = "第 %s 行：不支持的动作“%s”。"
L["Line %s: Unknown window '%s'; entry disabled."] = "第 %s 行：未知窗口“%s”；该条目已禁用。"
L["Line %s: focus=%s is not a tier (a whole number, 1 highest); ignored."] =
    "第 %s 行：focus=%s 不是有效等级（应为整数，1 为最高）；已忽略。"
L["Line %s: Hekili cannot compare enemies, so an entry with this target_if is for your current target: %s"] =
    "第 %s 行：Hekili 无法比较敌人，因此带有此 target_if 的条目针对你当前的目标：%s"
L["Line %s: Unsupported use_item action [ %s]; entry disabled."] =
    "第 %s 行：不支持的 use_item 动作 [ %s]；条目已禁用。"
L["Line %s: Unable to convert wait_for_cooldown,name=X to wait,sec=cooldown.X.remains; entry disabled."] =
    "第 %s 行：无法将 wait_for_cooldown,name=X 转换为 wait,sec=cooldown.X.remains；条目已禁用。"
L["Line %s: Removed unnecessary expel_harm cooldown check from action entry for jab (%sx)."] =
    "第 %s 行：已从 jab 的动作条目中移除不必要的 expel_harm 冷却检查（%sx）。"
L["Line %s: Removed unnecessary energy cap check from action entry for fists_of_fury (%sx)."] =
    "第 %s 行：已从 fists_of_fury 的动作条目中移除不必要的能量上限检查（%sx）。"
L["Line %s: sequence member '%s' is not an ability; entry disabled."] =
    "第 %s 行：序列成员“%s”不是技能；该条目已禁用。"
L["Line %s: a sequence needs at least one member; entry disabled."] =
    "第 %s 行：序列至少需要一个成员；该条目已禁用。"
L["The following auras were used in the action list but were not found in the addon database:"] =
    "以下光环在动作列表中被使用，但未在插件数据库中找到："
L["UNPAUSED"] = "已恢复"
L["PAUSED"] = "已暂停"
L["Fixed Dual"] = "固定双显"
L["Reactive Dual"] = "响应式双显"
L["SetMode failed:  '%s' is not a valid mode.\nTry |cFFFFD100automatic|r, |cFFFFD100single|r, |cFFFFD100aoe|r, |cFFFFD100dual|r, or |cFFFFD100reactive|r."] =
    "SetMode 失败：“%s”不是有效模式。\n请尝试 |cFFFFD100automatic|r、|cFFFFD100single|r、|cFFFFD100aoe|r、|cFFFFD100dual|r 或 |cFFFFD100reactive|r。"
L["Mode: %s"] = "模式：%s"
L["%s mode activated."] = "%s模式已激活。"
L["Invalid state specified. Use 'on' or 'off'."] = "指定的状态无效。请使用“on”或“off”。"
L["ON"] = "开"
L["OFF"] = "关"
L["%s |cFF00FF00ENABLED|r."] = "%s |cFF00FF00已启用|r。"
L["%s |cFFFF0000DISABLED|r."] = "%s |cFFFF0000已禁用|r。"

-- Hekili/Engine/Content.lua
L["could not load %s (%s)"] = "无法加载 %s（%s）"
L["could not read your class at load; /reload"] = "加载时无法读取你的职业；请 /reload"
L["no Forever pack for %s; install %s"] = "没有适用于 %s 的 Forever 优先级包；请安装 %s"
L["%s is for content API %s, this Hekili Forever for %s; update the older one"] =
    "%s 适用于内容 API %s，而此 Hekili Forever 适用于 %s；请更新较旧的一方"
L["a content load check failed, so that content may be incomplete: %s"] =
    "内容加载检查失败，该内容可能不完整：%s"
L["the condition editor's help for a name was left out: %s"] =
    "条件编辑器中某个名称的说明已被略去：%s"

-- Hekili/UI/UI.lua
L["Notifications"] = "通知"
L["Hekili: Notifications"] = "Hekili：通知"
L["Left-click and hold to move."] = "按住左键拖动以移动。"
L["Right-click to open Notification panel settings."] = "右键点击打开通知面板设置。"
L["Hekili: %s"] = "Hekili：%s"
L["Right-click to open %s display settings."] = "右键点击打开%s显示框设置。"
L["This display is not currently active."] = "此显示框当前未激活。"
L["Enable"] = "启用"
L["Auto"] = "自动"
L["Single"] = "单体"
L["Reactive"] = "响应式"
L["|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t Recommend Target Swaps"] =
    "|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t 推荐切换目标"
L["If checked, the |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t indicator may be displayed which means you should use the ability on a different target."] =
    "勾选后，可能会显示 |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t 指示器，表示你应该对另一个目标使用该技能。"
L["Recommend Target Swaps: %s"] = "推荐切换目标：%s"
L[" |cFF00FF00ENABLED|r."] = " |cFF00FF00已启用|r。"
L[" |cFFFF0000DISABLED|r."] = " |cFFFF0000已禁用|r。"
L["|T967533:0|t Preferred Potion"] = "|T967533:0|t 首选药水"
L["Select the potion you would like to use when the |cFFFFD100Potions|r toggle is enabled."] =
    "选择启用|cFFFFD100药水|r开关时你想使用的药水。"
L["|c%s%s|r %sCD|r %sInt|r %sDef|r"] = "|c%s%s|r %s爆发|r %s打断|r %s防御|r"
L["ST"] = "单体"
L["React"] = "响应"
L["|c%s%s|r %sCD|r %smCD|r %sInt|r"] = "|c%s%s|r %s爆发|r %s次爆|r %s打断|r"
L["|cFFFFFFFFLeft-click to make quick adjustments.|r"] = "|cFFFFFFFF左键点击进行快速调整。|r"
L["|cFFFFFFFFRight-click to open the options interface.|r"] = "|cFFFFFFFF右键点击打开选项界面。|r"
L["Display %s: unknown style '%s', drawn as classic."] =
    "显示框 %s：未知样式“%s”，已按经典样式绘制。"
L["Hook Criteria"] = "挂钩条件"
L["Time Script"] = "时间脚本"
L["Action Criteria"] = "动作条件"

-- Hekili/UI/Styles.lua
L["Display style '%s' targets style API %s, this Hekili Forever has %d; not registered."] =
    "显示样式“%s”面向样式 API %s，而此 Hekili Forever 为 %d；未注册。"
L["Display style '%s' not registered: the name is a core display setting."] =
    "显示样式“%s”未注册：该名称是核心显示设置。"

-- Hekili/Integrations/Buttons.lua
L["Button provider '%s' targets button API %s, this Hekili Forever has %d; not registered."] =
    "按钮提供者“%s”面向按钮 API %s，而此 Hekili Forever 为 %d；未注册。"
L["Button provider '%s' not registered: another provider has that name."] =
    "按钮提供者“%s”未注册：已有其他提供者使用该名称。"

-- Hekili/UI/Styles/Classic.lua
L["Classic"] = "经典"
L["If your primary or queued icons are not square, checking this option will prevent the icon textures from being stretched and distorted, trimming some of the texture instead."] =
    "如果你的主图标或队列图标不是正方形，勾选此项可防止图标材质被拉伸变形，改为裁掉部分材质。"
L["Border Inside"] = "内边框"
L["If enabled, when borders are enabled, the button's border will fit inside the button (instead of around it)."] =
    "启用后，若已启用边框，按钮的边框将位于按钮内部（而不是环绕在外）。"
L["Extend Spiral"] = "延长冷却转圈"
L["If checked, the primary icon's cooldown spiral will continue until the ability should be used."] =
    "勾选后，主图标的冷却转圈会一直持续到应使用该技能时。"
L["Indicator"] = "指示器"
L["Specify the type of indicator to use when you should wait before casting the ability."] =
    "设置在你应等待一段时间再施放技能时所用的指示器类型。"
L["No Indicator"] = "无指示器"
L["Show Icon (Color)"] = "显示图标（颜色）"
L["Show Text (Countdown)"] = "显示文字（倒计时）"
L["Icon size, shape and the queue's layout."] = "图标大小、形状及队列布局。"
L["Apply ElvUI Cooldown Style to Queued Icons"] = "对队列图标应用 ElvUI 冷却样式"
L["Queued Icon Size"] = "队列图标大小"
L["Select the width of the queued icons."] = "选择队列图标的宽度。"
L["Select the height of the queued icons."] = "选择队列图标的高度。"
L["Queued Icon Positioning"] = "队列图标位置"
L["Select the point on the primary icon to which the queued icons will attach."] =
    "选择队列图标附着于主图标上的哪个点。"
L["Grow Direction"] = "延伸方向"
L["Select the direction for the icon queue.\n\nThis option generally matches Anchor To selection, but you can specify another direction to make a creative layout."] =
    "选择图标队列的方向。\n\n此选项通常与“锚定到”的选择一致，但你也可以指定其他方向，打造有创意的布局。"
L["Up"] = "向上"
L["Down"] = "向下"
L["Specify the horizontal offset (in pixels) for the queue, in relation to the anchor point on the primary icon for this display.\n\nPositive numbers move the queue to the right, negative numbers move it to the left."] =
    "设置队列相对于此显示框主图标锚点的水平偏移（像素）。\n\n正数使队列右移，负数使其左移。"
L["Specify the vertical offset (in pixels) for the queue, in relation to the anchor point on the primary icon for this display.\n\nPositive numbers move the queue up, negative numbers move it down."] =
    "设置队列相对于此显示框主图标锚点的垂直偏移（像素）。\n\n正数使队列上移，负数使其下移。"
L["Icon Spacing"] = "图标间距"
L["Select the number of pixels between icons in the queue."] = "选择队列中图标之间的像素间距。"

-- Hekili/UI/Styles/Timeline.lua
L["Show ETA"] = "显示倒计时"
L["Show the seconds until the now and next picks should be used."] =
    "显示距离应使用当前和下一个推荐还有多少秒。"
L["Format"] = "格式"
L["Tenths of a second, or whole seconds."] = "精确到十分之一秒，或整秒。"
L["0.1 s"] = "0.1 秒"
L["Whole seconds"] = "整秒"
L["The diameter of the now circle (a focus ability coming up)."] =
    "当前圆圈的直径（即将到来的焦点技能）。"
L["Without Focus"] = "无焦点时"
L["Empty: the now circle holds only focus abilities (gold once ready to press) and the next box what to press. First Recommendation: the earlier layout, what to press in the now circle unless a focus ability is coming up."] =
    "留空：当前圆圈只显示焦点技能（可按时变为金色），下一个方框显示该按什么。首个推荐：旧版布局，除非有焦点技能即将到来，否则当前圆圈显示该按什么。"
L["Empty"] = "留空"
L["First Recommendation"] = "首个推荐"
L["Pending Ring Color"] = "等待环颜色"
L["The now circle's ring while a focus ability counts down (the Timeline tab's Ring Color once it is ready)."] =
    "焦点技能倒计时期间当前圆圈的环颜色（就绪后使用时间轴标签页中的环颜色）。"
L["Ready Look"] = "就绪样式"
L["How the now circle shows a focus ability that is ready to press: the ring in the Timeline tab's Ring Color, or a glow in it, or the Gold Ring art (full colour when ready, grey and half faded while pending; fixed-colour art, so the ring colours do not apply to it)."] =
    "当前圆圈如何显示可以按下的焦点技能：以时间轴标签页的环颜色显示环，或以该颜色发光，或使用金环美术图（就绪时全彩，等待时灰色并半透明；该美术图颜色固定，环颜色设置对其无效）。"
L["Ring"] = "环"
L["Glow"] = "发光"
L["Gold Ring"] = "金环"
L["ETA"] = "倒计时"
L["Sweep"] = "转圈"
L["Cooldown Sweep"] = "冷却转圈"
L["Extend: the sweep runs until the pick should be used. Cooldown: the ability's own cooldown. Off: none."] =
    "延长：转圈持续到应使用该推荐时。冷却：显示技能自身的冷却。关闭：不显示。"
L["Extend"] = "延长"
L["Off"] = "关闭"
L["The size of the next box (what to press now)."] = "下一个方框的大小（现在该按什么）。"
L["Frame"] = "外框"
L["None: the colour border (the Border options). Gold Frame: the gold frame art over the icon, in place of the border."] =
    "无：使用颜色边框（见边框选项）。金色外框：在图标上覆盖金色外框美术图，取代边框。"
L["Gold Frame"] = "金色外框"
L["Gap"] = "间隙"
L["The space between the now circle and the next box, and between the next box and the lane."] =
    "当前圆圈与下一个方框之间、以及下一个方框与轨道之间的距离。"
L["Alternatives"] = "备选"
L["Show Alternatives"] = "显示备选"
L["Show what the rotation would pick instead if the gating resource came in lower or higher than expected."] =
    "显示当限制资源比预期更少或更多时，循环会改为推荐什么。"
L["Show On"] = "显示于"
L["Which cells show their alternatives: the now circle (a focus ability, or the first recommendation when Without Focus is that), the next box, or both."] =
    "哪些格子显示备选：当前圆圈（焦点技能，或在“无焦点时”设为首个推荐时的首个推荐）、下一个方框，或两者。"
L["Both"] = "两者"
L["Count"] = "数量"
L["How many alternatives each cell shows."] = "每个格子显示多少个备选。"
L["The alternatives' icon size."] = "备选图标的大小。"
L["Spacing"] = "间距"
L["The gap between the cell and its alternatives, and between them."] =
    "格子与其备选之间、以及各备选之间的间距。"
L["Icon Size"] = "图标尺寸"
L["The size of the picks on the lane."] = "轨道上推荐图标的大小。"
L["Show the seconds under each pick on the lane."] = "在轨道上每个推荐下方显示剩余秒数。"
L["The lane ETA's font size."] = "轨道倒计时的字体大小。"
L["Resource Gate"] = "资源门槛"
L["Mark"] = "标记"
L["How a pick short of its resource is marked."] = "推荐技能资源不足时的标记方式。"
L["Veil"] = "遮罩"
L["Fade"] = "淡化"
L["Corner Mark"] = "角标"
L["Horizon"] = "时间范围"
L["Seconds the lane shows; later picks are hidden."] = "轨道显示的秒数；更晚的推荐将被隐藏。"
L["Pixels per Second"] = "每秒像素"
L["How far apart picks one second apart sit."] = "相隔一秒的两个推荐之间相距多远。"
L["Direction"] = "方向"
L["Which way time runs."] = "时间流动的方向。"
L["Left to Right"] = "从左到右"
L["Right to Left"] = "从右到左"
L["Rows"] = "行数"
L["With two rows, a pick close to the one before it hangs on the second row."] =
    "使用两行时，与前一个推荐过近的推荐会挂到第二行。"
L["Row Gap"] = "换行距离"
L["Picks closer than this many pixels to the one before them take the second row."] =
    "与前一个推荐的距离小于此像素数的推荐会移到第二行。"
L["The lane's height."] = "轨道的高度。"
L["Opacity"] = "不透明度"
L["The opacity of the picks on the lane."] = "轨道上推荐图标的不透明度。"
L["Dimmed Opacity"] = "变暗不透明度"
L["The opacity of the picks after one short of its resource (they may slip)."] =
    "资源不足的推荐之后各推荐的不透明度（它们可能会推迟）。"
L["Glide"] = "平滑移动"
L["Seconds a lane pick takes to settle on a new predicted time (0: jump)."] =
    "轨道上的推荐移到新的预测时间所需的秒数（0：直接跳过去）。"
L["Pin out of Combat"] = "脱战时固定"
L["Out of combat the lane and the countdowns hold still between updates, timed from the first recommendation; in combat they follow the clock."] =
    "脱战时，轨道和倒计时在两次更新之间保持不动，以首个推荐为计时起点；战斗中则跟随时钟走动。"
L["Timers Out of Combat"] = "脱战计时"
L["Show the cooldown sweeps and the countdown numbers out of combat. Off: the now circle, the next box and the lane show no sweep and no numbers until combat starts."] =
    "脱战时也显示冷却转圈和倒计时数字。关闭：在战斗开始前，当前圆圈、下一个方框和轨道都不显示转圈和数字。"
L["Ruler"] = "标尺"
L["Ruler: a baseline and a tick each second. Dots or Lines: a dot or a short line each second. Center: one line through the lane."] =
    "标尺：一条基线加每秒一个刻度。圆点或短线：每秒一个圆点或一条短线。居中：一条贯穿轨道的线。"
L["Dots"] = "圆点"
L["Lines"] = "短线"
L["The ruler's color."] = "标尺的颜色。"
L["Opacity in Combat"] = "战斗中不透明度"
L["The ruler's opacity in combat."] = "标尺在战斗中的不透明度。"
L["Opacity out of Combat"] = "脱战不透明度"
L["The ruler's opacity out of combat."] = "标尺在脱战时的不透明度。"
L["Ticks"] = "刻度"
L["A mark each second along the lane (not with the Center style)."] =
    "沿轨道每秒一个标记（居中样式下无效）。"
L["Major Tick Every"] = "主刻度间隔"
L["Seconds between the taller ticks (the Ruler style)."] = "较高刻度之间的秒数（标尺样式）。"
L["Focus"] = "焦点"
L["Focus Abilities"] = "焦点技能"
L["An ability marked focus=N in the priority (a tier, 1 highest) takes the now circle with a countdown when it comes up within the focus horizon; the lowest tier wins, then the soonest."] =
    "优先级中标记为 focus=N 的技能（N 为等级，1 最高）在焦点时间范围内即将到来时，会带着倒计时占据当前圆圈；等级数字最小者优先，其次是最早到来者。"
L["Focus Horizon"] = "焦点时间范围"
L["Seconds ahead a focus ability takes the now circle (never past the lane's horizon)."] =
    "焦点技能提前多少秒占据当前圆圈（不会超过轨道的时间范围）。"
L["Ring Color"] = "环颜色"
L["The now circle's ring when the focus ability is ready to press."] =
    "焦点技能可以按下时当前圆圈的环颜色。"
L["The now circle: a focus ability coming up."] = "当前圆圈：即将到来的焦点技能。"
L["The next box and the alternatives."] = "下一个方框及备选。"
L["The picks on the lane."] = "轨道上的推荐。"
L["The lane's time axis, the ruler and the focus zone."] = "轨道的时间轴、标尺和焦点区域。"

-- Hekili/Options/SettingsPage.lua
L["Entered in seconds."] = "单位：秒。"
L["%s |4second:seconds;"] = "%s|4秒:秒;"
L["Entered in percent."] = "单位：百分比。"
L["%s%%"] = "%s%%"
L["Entered in combo points."] = "单位：连击点。"
L["%s |4combo point:combo points;"] = "%s|4连击点:连击点;"
L["Entered in %s."] = "单位：%s。"
L["%s %s"] = "%s%s"
L["Hekili uses this priority now."] = "Hekili 当前使用此优先级。"
L["Show and change this priority's settings. The Priority drop-down above picks the one Hekili uses."] =
    "显示并更改此优先级的设置。上方的优先级下拉菜单决定 Hekili 使用哪一个。"
L["Consumables"] = "消耗品"
L["on"] = "开"
L["off"] = "关"
L["In APL: %s"] = "APL 中：%s"
L["|cffffd100Default:|r %s"] = "|cffffd100默认：|r%s"
L["Select a priority to change this setting."] = "选择一个优先级以更改此设置。"
L["%s (changed)"] = "%s（已更改）"
L["Preset"] = "预设"
L["A saved set of this specialization's settings. Pick one to use its values; Save keeps your changes in it."] =
    "该专精设置的一组已保存值。选择一个即使用其数值；保存会把你的更改存入其中。"
L["Save"] = "保存"
L["Save your changes as a new preset."] = "将你的更改保存为新预设。"
L["Save your changes in this preset."] = "将你的更改保存到此预设。"
L["Revert"] = "还原"
L["Undo your changes: back to this preset's values."] = "撤销你的更改：恢复为此预设的数值。"
L["More preset actions"] = "更多预设操作"
L["Save as New Preset..."] = "另存为新预设..."
L["Rename..."] = "重命名..."
L["Delete"] = "删除"
L["Import..."] = "导入..."
L["The priority Hekili uses for this specialization's recommendations."] =
    "Hekili 为此专精推荐时使用的优先级。"
L["Show advanced settings"] = "显示高级设置"
L["Show each card's advanced settings in orange, below its other settings."] =
    "以橙色在每张卡片的其他设置下方显示高级设置。"
L["This specialization has no advanced settings yet."] = "该专精尚无高级设置。"
L["To switch, tick Active on another specialization's page."] =
    "要切换，请在另一个专精的页面勾选“使用中”。"
L["Disable"] = "禁用"
L["Open this priority and its action lists."] = "打开此优先级及其动作列表。"
L["Settings"] = "设置"
L["Reset %s to defaults"] = "将%s重置为默认值"
L["This priority has no settings of its own."] = "此优先级没有自己的设置。"
L["Priority Preferences"] = "优先级偏好设置"

-- Hekili/Options/SettingsPageView.lua
L["Discard your unsaved changes and use %s?"] = "丢弃未保存的更改并使用%s？"
L["Name the new preset:"] = "新预设的名称："
L["Rename %s to:"] = "将%s重命名为："
L["Delete the preset %s? Your current settings stay."] = "删除预设%s？你当前的设置会保留。"
L["Copy this text to share the preset (Ctrl+C):"] = "复制此文本以分享预设（Ctrl+C）："
L["Paste a preset's text (Ctrl+V):"] = "粘贴预设的文本（Ctrl+V）："
L["Imported the preset %s; dropped values of unknown settings or of the wrong type: %d."] =
    "已导入预设%s；已丢弃未知设置或类型错误的数值：%d。"
L["Imported the preset %s."] = "已导入预设%s。"

-- Hekili/Options/AplInput.lua
L["Use Defensive Items"] = "使用防御物品"
L["Items"] = "物品"
L["Auras"] = "光环"
L["Set in the action list %s, entry %d."] = "在动作列表 %s 的第 %d 个条目中设置。"
L["Racial"] = "种族"
L["Edit Priority"] = "编辑优先级"
L["Edit Entry"] = "编辑条目"
L["Edit Conditions"] = "编辑条件"
L["Edit Conditions…"] = "编辑条件…"
L["Accept"] = "接受"
L["Read-only in combat."] = "战斗中只读。"
L["Fix %d |4error:errors; to accept."] = "修正 %d |4个错误:个错误;后才能接受。"
L["%d |4Error:Errors;"] = "%d |4个错误:个错误;"
L["%d |4Warning:Warnings;"] = "%d |4个警告:个警告;"
L["Valid"] = "有效"
L["Changed"] = "已更改"
L["Checks"] = "检查项"
L["Issues"] = "问题"
L["No issues"] = "没有问题"
L["Modifiers"] = "修饰项"
L["Name"] = "名称"
L["Add Check"] = "添加检查项"
L["Add Group"] = "添加组"
L["Move Up"] = "上移"
L["Move Down"] = "下移"
L["Move out of Group"] = "移出组"
L["Move into Group"] = "移入组"
L["Reverse This Group"] = "反转此组"
L["automatic group"] = "自动分组"
L["Duplicate"] = "复制"
L["Fix"] = "修正"
L["Value Only"] = "仅值"
L["Result"] = "结果"
L["Resource"] = "资源"
L["The whole condition"] = "整个条件"
L["This check is true."] = "此检查项为真。"
L["This check is false."] = "此检查项为假。"
L["This group is true."] = "此组为真。"
L["This group is false."] = "此组为假。"
L["The whole condition is true."] = "整个条件为真。"
L["The whole condition is false."] = "整个条件为假。"
L["%s: %s."] = "“%s”当前为%s。"
L["Your %s: %s."] = "你的%s当前为%s。"
L["It must be more than %s."] = "必须大于%s。"
L["It must be at least %s."] = "必须至少为%s。"
L["It must be less than %s."] = "必须小于%s。"
L["It must be at most %s."] = "必须至多为%s。"
L["It must be %s."] = "必须为%s。"
L["It must not be %s."] = "不能为%s。"
L["Not is on: it turns the answer around."] = "“非”已启用：它会反转结果。"
L["All of its checks are true."] = "其所有检查项均为真。"
L["None of its checks is true."] = "其检查项无一为真。"
L["These are true:"] = "以下为真："
L["These are false:"] = "以下为假："
L["These are not known:"] = "以下未知："
L["Group %d"] = "组 %d"
L["Unknown: %s"] = "未知：%s"
L["the text has an error"] = "文本有错误"
L["a check has an error"] = "有一项检查出错"
L["no value right now"] = "目前没有数值"
L["sec"] = "秒"
L["It is the first in its group."] = "它已是组内第一项。"
L["It is the last in its group."] = "它已是组内最后一项。"
L["It is in the outermost group."] = "它位于最外层的组中。"
L["There is no other group."] = "没有其他组。"
L["There is no check yet."] = "还没有任何检查项。"
L["Yes"] = "是"
L["No"] = "否"
L["Search"] = "搜索"
L["No matches"] = "无匹配结果"
L["Nothing to search."] = "没有可搜索的内容。"
L["Not in the list: %s. Kept as written."] = "不在列表中：%s。保持原样。"
L["Pick one first."] = "请先选择一项。"
L["Back"] = "返回"
L["See also"] = "另请参阅"
L["Select"] = "选择"
L["Click to select. Drag to move."] = "点击选择。拖动可移动。"
L["Not kept: %s"] = "未保留：%s"
L["Move to Action List"] = "移动到动作列表"
L["New Action List…"] = "新建动作列表…"
L["never runs"] = "从不运行"
L["The entry may still be shown for another enemy, as a target swap."] =
    "该条目仍可能针对另一个敌人显示，作为切换目标的建议。"
L["Action Result"] = "动作结果"
L["Label Result"] = "标签结果"
L["Icon Result"] = "图标结果"
L["Add Modifier"] = "添加修饰项"
L["All"] = "全部"
L["Remove"] = "移除"
L["Not set"] = "未设置"
L["Click for more."] = "点击查看更多。"
L["Remove. Also clears %s."] = "移除。同时清除：%s。"
L["Entries"] = "条目列表"
L["Entry Summary"] = "条目总览"
L["Add Entry Below"] = "在下方添加条目"
L["Duplicate Entry"] = "复制条目"
L["Delete Entry"] = "删除条目"
L["Enable or Disable"] = "启用或禁用"
L["(empty list)"] = "（空列表）"
L["New Action List"] = "新建动作列表"
L["Line %d"] = "第%d行"
L["Create and Move"] = "创建并移动"
L["Restart Sequence"] = "重新开始序列"
L["Sequence"] = "序列"
L["Add Call in %s"] = "在%s中添加调用"
L["Remove Action List %s?"] = "移除动作列表%s？"
L["Remove Action List"] = "移除动作列表"
L["The action lists default and precombat cannot be removed."] = "动作列表default和precombat无法移除。"
L["Removing this action list deletes its entries (%d)."] = "移除此动作列表会删除其中的条目（%d）。"
L["Called from %s."] = "调用自：%s。"
L["Deleting its last entry removes this action list. Called from %s."] =
    "删除最后一个条目会移除此动作列表。调用自：%s。"
L["Moving its last entry removes this action list. Called from %s."] =
    "移走最后一个条目会移除此动作列表。调用自：%s。"
L["Call Instead"] = "改为调用"
L["Change Calls"] = "更改调用"
L["Delete Calls"] = "删除调用"
L["Delete Calls also removes: %s."] = "“删除调用”还会移除：%s。"
L["Accept removes the comment in %s."] = "接受后会移除%s中的注释。"
L["The comment in %s is gone."] = "%s中的注释已丢失。"
L["The comment in line %d is gone."] = "第%d行中的注释已丢失。"
L["No ability"] = "无技能"
L["and %d more"] = "以及另外%d个"
L["The action list %s has no entries, so the text leaves it out."] =
    "动作列表%s没有条目，因此文本中不包含它。"
L["Built-in priority. Updates replace your changes; copy it to keep them."] =
    "内置优先级。更新会替换你的更改；复制一份即可保留。"
L["No description for this name yet."] = "此名称暂无说明。"
L["For %s, write target.health.pct<=%d, not <%d: when it becomes usable, Hekili can read exactly %d."] =
    "对于 %s，请写 target.health.pct<=%d，而不是 <%d：该技能变为可用时，Hekili 读到的数值可能正好是 %d。"
L["Used in %d |4entry:entries;."] = "用于 %d |4个条目:个条目;。"
L["Not used yet."] = "尚未使用。"

-- Hekili/Options/EntryTab.lua
L["This entry gave an error in play: %s"] = "此条目在游戏中出错：%s"
L["This entry is no longer in the priority. Nothing was changed."] =
    "此条目已不在该优先级中。未作任何更改。"

-- Hekili/Options/PriorityTab.lua
L["Changes not imported yet. Press Import to use them."] = "更改尚未导入。点击“导入”以使用。"
L["This text differs from your action lists. Import replaces them."] =
    "此文本与你的动作列表不同。“导入”会替换它们。"
L["Editing your action lists, not the Source text."] = "正在编辑你的动作列表，而不是来源文本。"
L["Edit Source Text Instead"] = "改为编辑来源文本"
L["Your changes in this window will be lost."] = "你在此窗口中的更改将会丢失。"
L["Discard Changes"] = "放弃更改"
L["Replace the Source text?"] = "替换来源文本？"
L["The Source text has changes that are not in your action lists. They will be lost."] =
    "来源文本中有你的动作列表里没有的更改。这些更改将会丢失。"
L["Replace"] = "替换"
L["This priority is not the one you opened any more. Nothing was changed."] =
    "此优先级已不是你打开的那个。未做任何更改。"
L["Edit this priority's action lists. Accept puts them into the Source text; Import puts that to use."] =
    "编辑此优先级的动作列表。“接受”将其写入来源文本；“导入”使其生效。"

-- Hekili/Options/CdmPanelView.lua
L["In combat"] = "战斗中"
L["Checking layout"] = "正在检查布局"
L["Reload pending"] = "等待重载"
L["Managed by Hekili"] = "由Hekili管理"
L["Your layout"] = "你的布局"
L["On a bar"] = "在状态栏上"
L["Not on a bar"] = "不在状态栏上"
L["Layout"] = "布局"
L["Auras Hekili reads"] = "Hekili读取的光环"
L["Turn one off and Hekili ignores it."] = "关闭某项后Hekili将忽略它。"
L["Search auras"] = "搜索光环"
L["%d of %d read by Hekili"] = "Hekili读取 %d / %d"
L["|cffffd100Gold|r: on a bar   |cffa19d92Grey|r: not on a bar"] =
    "|cffffd100金色|r：在状态栏上   |cffa19d92灰色|r：不在状态栏上"
L["No aura matches."] = "没有匹配的光环。"

-- Hekili/Integrations/Recommendations.lua
L["A recommendation listener for the %s display was not registered: %d listeners with a display are registered already."] =
    "未注册 %s 显示的推荐监听器：已注册 %d 个指定显示的监听器。"

-- Hekili/Engine/Sim/Scripts.lua
L["an entry in the priority %s (%s, entry %d) has a condition that gives an error. It is skipped while it does. Open the entry to see the error."] =
    "优先级 %s 中的一个条目（%s，条目 %d）的条件出错。出错期间会跳过该条目。打开该条目即可查看错误。"
L["This priority compares %s with %d exact values; Hekili can watch %d. Those conditions use the nearest 1%% instead."] =
    "此优先级将%s与 %d 个精确数值作比较，而 Hekili 只能监视 %d 个。这些条件会改用最接近的 1%%。"
L["Priority '%s' list '%s' line %d reads the window '%s', which this priority does not declare, so that window reads as closed and the line may never fire, or fire differently. If this is a copy of a built-in priority, copy it again."] =
    "优先级“%s”的列表“%s”第 %d 行读取了窗口“%s”，但此优先级没有声明该窗口，因此该窗口视为关闭，此行可能永远不会触发，或以不同方式触发。如果这是内置优先级的副本，请重新复制。"
L["Priority %s, list %s, line %d reads your health without health.known first. While Hekili cannot read your health it counts as full, so this line can show when it should not: start its condition with health.known&."] =
    "优先级“%s”，列表“%s”第 %d 行读取了你的生命值，但没有先检查 health.known。Hekili 无法读取你的生命值时会将其视为满值，因此此行可能会在不该显示时显示：请在它的条件开头加上 health.known&。"

-- Hekili/Engine/Sim/Core.lua
L["|cFFFF0000WARNING|r: This version of Hekili Forever is for a newer WoW Forever client; you should reinstall for %s."] =
    "|cFFFF0000警告|r：此版本的 Hekili Forever 适用于更新的 WoW Forever 客户端；你应重新安装适用于 %s 的版本。"

-- No longer used (the English changed or went away): reuse or delete
L["Now: %s"] = "当前：%s"
L["%s: once health is under (%%)"] = "%s：生命值低于此值时（%%）"
L["The priority shows %s in the Defensives display once your health is under this percentage (Hekili reads it in 1%% steps), and only while Hekili can read your health in combat."] =
    "优先级会在防御显示框中显示%s：当你的生命值低于此百分比时（Hekili 以 1%% 为步长读取），且仅在 Hekili 能在战斗中读取你的生命值时。"
L["Specify the time, in seconds, as a number or as an expression that evaluates to a number.\nDefault is |cFFFFD1000.5|r.  An example expression would be |cFFFFD100energy.time_to_max|r."] =
    "指定时间（秒），可以是数字，也可以是计算结果为数字的表达式。\n默认为 |cFFFFD1000.5|r。表达式示例：|cFFFFD100energy.time_to_max|r。"
L[" and "] = " 和 "
L["The %s priority was retired; a spec that used it now runs its default priority."] =
    "%s优先级已停用；使用它的专精现在将运行其默认优先级。"
L["The %s priorities were retired; a spec that used one now runs its default priority."] =
    "%s优先级已停用；使用其中之一的专精现在将运行其默认优先级。"
L["SimC Wiki"] = "SimC Wiki"
L["If enabled, the addon can highlight abilities on your action bars when they are recommended for use."] =
    "启用后，当技能被推荐使用时，插件可以在你的动作条上高亮该技能。"
L["This feature requires the SpellFlashCore addon or library to function properly."] =
    "此功能需要 SpellFlashCore 插件或库才能正常工作。"
L["These settings are unavailable because the SpellFlashCore addon / library is not installed or is disabled."] =
    "这些设置不可用，因为 SpellFlashCore 插件/库未安装或已禁用。"
L["If enabled, the addon will place a colorful glow on the first recommended ability for this display."] =
    "启用后，插件会在此显示框推荐的第一个技能上加上彩色发光。"
L["Specify a glow color for the SpellFlash highlight."] = "设置 SpellFlash 高亮的发光颜色。"
L["Texture"] = "材质"
L["Your selection will override the SpellFlash texture for all displays' flashes."] =
    "你的选择将覆盖所有显示框闪光所用的 SpellFlash 材质。"
L["Monochrome Circle Thin"] = "单色细圆环"
L["Monochrome Circle Thick"] = "单色粗圆环"
L["Circle"] = "圆环"
L["Star (Default)"] = "星形（默认）"
L["Starburst"] = "星爆"
L["Filled Circle"] = "实心圆"
L["Filled Square"] = "实心方形"
L["Filled Octagon"] = "实心八边形"
L["Octagon Outline"] = "八边形轮廓"
L["Octagon Thick"] = "粗八边形"
L["Speed"] = "速度"
L["Specify how frequently the flash should restart.  The default is |cFFFFD1000.4s|r."] =
    "设置闪光重新开始的频率。默认值为 |cFFFFD1000.4s|r。"
L["Flash Size"] = "闪光大小"
L["Specify the size of the SpellFlash glow.  The default size is |cFFFFD100240|r."] =
    "设置 SpellFlash 发光的大小。默认大小为 |cFFFFD100240|r。"
L["Fixed Size"] = "固定大小"
L["If checked, the SpellFlash pulse (grow and shrink) animation will be suppressed."] =
    "勾选后，将禁用 SpellFlash 的脉动（放大缩小）动画。"
L["Flash Brightness"] = "闪光亮度"
L["Specify the brightness of the SpellFlash glow.  The default brightness is |cFFFFD100100|r."] =
    "设置 SpellFlash 发光的亮度。默认亮度为 |cFFFFD100100|r。"
L["Fixed Brightness"] = "固定亮度"
L["If checked, the SpellFlash glow will not dim/brighten."] = "勾选后，SpellFlash 发光将不会变暗/变亮。"
L["Combat Only"] = "仅战斗中"
L["If checked, the addon will only create flashes when you are in combat."] =
    "勾选后，插件只会在战斗中产生闪光。"
L["Hide Display"] = "隐藏显示框"
L["If checked, the addon will not show this display and will make recommendations via SpellFlash only."] =
    "勾选后，插件将不显示此显示框，只通过 SpellFlash 给出推荐。"
L["Button Blink"] = "按钮闪烁"
L["If enabled, the whole action button will fade in and out.  The default is |cFFFF0000disabled|r."] =
    "启用后，整个动作按钮会淡入淡出。默认为 |cFFFF0000禁用|r。"
L["Open Hekili Forever Options"] = "打开 Hekili Forever 选项"
L["Auto Snapshot"] = "自动快照"
L["If checked, the addon will automatically create a snapshot whenever it failed to generate a recommendation.\n\nThis automatic snapshot can only occur once per episode of combat."] =
    "勾选后，每当插件未能生成推荐时，都会自动创建快照。\n\n每场战斗只会自动创建一次快照。"
L["Unable to decompress decoded string: %s"] = "无法解压已解码的字符串：%s"
