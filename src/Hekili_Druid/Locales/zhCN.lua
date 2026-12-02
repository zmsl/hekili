-- Locales/zhCN.lua
-- Simplified Chinese (zhCN) translation of Hekili Forever (Hekili_Druid). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Druid", "zhCN")
if not L then
    return
end

-- Hekili_Druid/Druid.lua
L["Balance"] = "平衡"
L["Feral"] = "野性"
L["Guardian"] = "守护"
L["Restoration"] = "恢复"
L["Always Behind"] = "始终在背后"
L["Hekili assumes you are always behind the target. Below 2 ranks of {spell:16966}, {spell:1082} is still preferred unless {spell:16870} makes {spell:5221} free."] = "启用后，视同你一直站在目标背后。但{spell:16966}不足2级时，除非{spell:16870}使{spell:5221}免费，否则仍优先{spell:1082}。"
L["Target"] = "目标"
L["What the game does not tell Hekili about your target."] = "游戏不会告知Hekili的目标信息。"
L["Bleed-Immune Target"] = "免疫流血的目标"
L["Hekili treats your target as immune to bleeds: no {spell:1079}, {spell:1822} or {spell:1328617}, and {spell:1328618} or {spell:779} instead. The game does not tell Hekili; turn it on for such a target, or in a macro: /hek set spec bleed_immune on."] = "将你的目标视为免疫流血：不使用{spell:1079}、{spell:1822}或{spell:1328617}，改用{spell:1328618}或{spell:779}。游戏不会告知Hekili，遇到此类目标时请手动开启，或在宏中使用：/hek set spec bleed_immune on。"
L["Maintain {spell:99}"] = "保持{spell:99}"
L["Keep {spell:99} on the target, as a raid tank does, and recast it only when it is missing (that includes the levels before {spell:1328617}). Off: the priority never shows it, and {spell:417141} no longer waits for it."] = "像团队坦克那样在目标身上保持{spell:99}，仅在其消失时重新施放（包括学会{spell:1328617}之前的等级）。关闭时：优先级永不显示它，{spell:417141}也不再等待它。"
L["{spell:5487} (Guardian)"] = "{spell:5487}（守护）"
L["These settings come from the Guardian priority. They apply only while you are in {spell:5487}."] = "这些设置来自守护优先级，仅在{spell:5487}下生效。"
L["{spell:1328618} Energy"] = "{spell:1328618}能量"
L["Energy pooled before a {spell:1328618}."] = "{spell:1328618}前积攒的能量。"
L["{spell:1328618} Timing"] = "{spell:1328618}时机"
L["The combo points and {spell:1079} time a {spell:1328618} needs."] = "{spell:1328618}所需的连击点和{spell:1079}剩余时间。"
L["Builders and pooling"] = "攒点技能与积攒"
L["When a builder that costs energy is used or energy is pooled."] = "何时使用消耗能量的攒点技能或积攒能量。"
L["{spell:768} (Feral)"] = "{spell:768}（野性）"
L["These settings come from the Feral priority. They apply only while you are in {spell:768}."] = "这些设置来自野性优先级，仅在{spell:768}下生效。"
L["Energy cooldowns"] = "能量冷却技能"
L["The energy below which {spell:1322605} is used."] = "低于此能量时使用{spell:1322605}。"
L["Rage"] = "怒气"
L["Rage kept before a rage spender."] = "使用耗怒技能前保留的怒气。"
L["When {spell:1079} is applied and refreshed."] = "何时施放和刷新{spell:1079}。"
L["Short fights"] = "短战斗"
L["The {spell:1082} and {spell:1328618} window for fights that end soon."] = "即将结束的战斗中{spell:1082}与{spell:1328618}的时机。"
L["{spell:1079} Combo Points"] = "{spell:1079}连击点"
L["The combo points {spell:1079} is applied with."] = "施放{spell:1079}时的连击点。"
L["Preferred {spell:1079} Combo Points"] = "{spell:1079}首选连击点"
L["The combo points {spell:1079} waits for while one more builder still leaves energy for it, unless you have 2 points in {spell:16958} without {spell:1322605}."] = "再用一次攒点技能后仍留有足够能量时，{spell:1079}等待的连击点；{spell:16958}2点且没有{spell:1322605}时除外。"
L["{spell:1079} Minimum Time to Die"] = "{spell:1079}最短存活时间"
L["No new {spell:1079} once the target has less than this left to live; below it, the fight-end {spell:1328618} is used instead."] = "目标剩余存活时间低于此值时不再施放新的{spell:1079}；低于此值时改用战斗结束时的{spell:1328618}。"
L["{spell:1328618} Minimum Combo Points"] = "{spell:1328618}最少连击点"
L["The combo points {spell:1328618} needs without {spell:16958}."] = "没有{spell:16958}时{spell:1328618}所需的连击点。"
L["{spell:1328618} Combo Points (Frenzy)"] = "{spell:1328618}连击点（狂暴）"
L["The combo points {spell:1328618} needs with {spell:16958}."] = "有{spell:16958}时{spell:1328618}所需的连击点。"
L["{spell:1328618} Minimum {spell:1079} Time"] = "{spell:1328618}最短{spell:1079}时间"
L["The time {spell:1079} must have left on the target before a {spell:1328618}, without {spell:16958}."] = "没有{spell:16958}时，{spell:1328618}前目标身上{spell:1079}必须剩余的时间。"
L["{spell:1328618} {spell:1079} Time (Frenzy)"] = "{spell:1328618}{spell:1079}时间（狂暴）"
L["The time {spell:1079} must have left on the target before a {spell:1328618}, with {spell:16958}."] = "有{spell:16958}时，{spell:1328618}前目标身上{spell:1079}必须剩余的时间。"
L["{spell:1328618} Fight-End Combo Points"] = "{spell:1328618}战斗结束连击点"
L["The combo points of the last {spell:1328618} before the target dies."] = "目标死亡前最后一次{spell:1328618}的连击点。"
L["The energy pooled before a {spell:1328618}."] = "{spell:1328618}前积攒的能量。"
L["{spell:1328618} Reduced Energy"] = "{spell:1328618}降低能量"
L["The lower energy pooled before a {spell:1328618} at 5 combo points."] = "5个连击点时{spell:1328618}前积攒的较低能量。"
L["{spell:1328618} {spell:16870} Energy"] = "{spell:1328618}{spell:16870}能量"
L["The energy pooled before a {spell:1328618} while {spell:16870} is up."] = "{spell:16870}生效时{spell:1328618}前积攒的能量。"
L["Builder Energy"] = "攒点技能能量"
L["The energy at which a builder that costs energy is used once combo points are pooled."] = "积攒连击点后，使用消耗能量的攒点技能所需的能量。"
L["Pooling Combo Points"] = "积攒连击点"
L["Below these combo points a builder is used whatever your energy; from them on it waits for the builder energy."] = "低于此连击点时无论能量多少都使用攒点技能；达到后则等待攒点技能能量。"
L["Minimum {spell:1079} Time"] = "最短{spell:1079}时间"
L["In a short fight with {spell:1082}, the time {spell:1079} must have left on the target before a {spell:1328618}."] = "在使用{spell:1082}的短战斗中，{spell:1328618}前目标身上{spell:1079}必须剩余的时间。"
L["Length Limit"] = "时长上限"
L["A fight this long or shorter counts as a short fight."] = "不长于此时长的战斗视为短战斗。"
L["{spell:1322605} Energy"] = "{spell:1322605}能量"
L["{spell:1322605} is used at or below this energy."] = "能量不高于此值时使用{spell:1322605}。"
L["Short Fight {spell:1079} Time"] = "{spell:1079}时间（短战斗）"
L["Short Fight Length"] = "短战斗时长"
L["Feral (wowsims.com)"] = "野性（wowsims）"
L["Balance (wowsims.com)"] = "平衡（wowsims）"
L["Guardian (wowsims.com)"] = "守护（wowsims）"

-- No longer used (the English changed or went away): reuse or delete
L["Builder energy"] = "攒点技能能量"
L["Pooling combo points"] = "积攒连击点"
L["Pooling combo points with 2 points in {spell:16958}"] = "{spell:16958}2点时的积攒连击点"
L["Short fight length"] = "短战斗时长"
L["When a paid builder is used or energy is pooled."] = "何时使用消耗能量的攒点技能或积攒能量。"
