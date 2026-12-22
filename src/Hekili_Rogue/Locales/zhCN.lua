-- Locales/zhCN.lua
-- Simplified Chinese (zhCN) translation of Hekili Forever (Hekili_Rogue). Written by tools/locales.py, which keeps the translations and adds
-- new text as it appears: only edit the L[...] lines, other changes here are lost.
--
-- To translate a line, remove the "-- " in front and type the translation between the empty quotes:
--     -- L["Reset"] = ""
-- becomes
--     L["Reset"] = "..."
-- The key in L["..."] is the English text: leave it exactly as it is. Untranslated lines show in English. Keep every
-- format code (%s, %d, %.1f...), colour (|cFFFFD100...|r), texture (|T...|t) and line break (\n) of the English text.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Rogue", "zhCN")
if not L then
    return
end

-- Hekili_Rogue/Rogue.lua
L["Assassination"] = "刺杀"
L["Combat"] = "战斗"
L["Subtlety"] = "敏锐"
L["You Are Stealthed"] = "你正在潜行"
L["Yes while you are stealthed."] = "你潜行时为是。"
L["You are stealthed"] = "你正在潜行"
L["You are not stealthed"] = "你没有潜行"
L["Stealth Time Left"] = "潜行剩余时间"
L["The time until you are no longer stealthed; 0 while you are not."] = "距离你不再潜行还有多久；没有潜行时为 0。"
L["Stealthed"] = "潜行中"
L["Whether you are hidden by one of these: {spell:1784}, {spell:1856}."] = "你是否因以下效果之一而隐藏：{spell:1784}、{spell:1856}。"
L["Rotation"] = "循环"
L["Which abilities the priority recommends."] = "优先级推荐哪些技能。"
L["Use {spell:53}"] = "使用{spell:53}"
L["Builds combo points with {spell:53}, keeps {spell:16511} on the target and spends 4 combo points on {spell:2098}, for a dagger in your main hand."] = "用{spell:53}积攒连击点，在目标身上保持{spell:16511}，并以4个连击点施放{spell:2098}，适用于主手持匕首。"
L["Use {spell:8647}"] = "使用{spell:8647}"
L["Keeps {spell:8647} on the target and holds your other finishers while it needs refreshing, for when your raid assigns it to you."] = "在目标身上保持{spell:8647}，需要刷新时暂缓其他终结技，适用于团队分配给你时。"
L["Start in {spell:1784}"] = "以{spell:1784}开始"
L["Recommends {spell:1784} before the pull."] = "开怪前推荐{spell:1784}。"
L["Use {spell:8676} Opener"] = "以{spell:8676}开场"
L["Opens the fight with {spell:8676} when you start in {spell:1784}. While on, {spell:703} is suggested only if Use {spell:1856} for Damage is on too."] = "以{spell:1784}开始战斗时，以{spell:8676}开场。开启时，只有同时开启“为伤害使用{spell:1856}”才会推荐{spell:703}。"
L["Use {spell:1856} for Damage"] = "为伤害使用{spell:1856}"
L["Recommends {spell:1856} during the fight, then {spell:703} from the {spell:1784} it gives, while {spell:703}'s effect is not on the target. Even when off, {spell:1856} follows a missed {spell:14278} if you have it."] = "在战斗中推荐{spell:1856}，然后利用其带来的{spell:1784}使用{spell:703}，前提是目标身上尚无{spell:703}的效果。即使关闭，若你拥有{spell:14278}，在其未命中后仍会推荐{spell:1856}。"
L["Prioritise {spell:5171}"] = "优先{spell:5171}"
L["Refreshes {spell:5171} before your damage finishers."] = "在伤害终结技之前刷新{spell:5171}。"
L["{spell:5171} Minimum Energy"] = "{spell:5171}最低能量"
L["With {spell:1316709}, waits for this much energy before {spell:5171}. Helps on long fights, costs on short ones. The default matches the simulated rotation."] = "有{spell:1316709}时，能量达到此值才使用{spell:5171}。长战斗有利，短战斗吃亏。默认值与模拟循环一致。"
L["{spell:5171} Combo Point Cap"] = "{spell:5171}连击点上限"
L["With {spell:1316709}, casts {spell:5171} at up to this many combo points. The default matches the simulated rotation."] = "有{spell:1316709}时，最多在这么多连击点时使用{spell:5171}。默认值与模拟循环一致。"
L["{spell:5171} Only With Bleeds"] = "{spell:5171}仅在流血时"
L["With {spell:1316709}, casts {spell:5171} only while {spell:703}, {spell:1316709} and {spell:1943} are all on the target. The default matches the simulated rotation."] = "有{spell:1316709}时，仅当{spell:703}、{spell:1316709}和{spell:1943}都在目标身上时使用{spell:5171}。默认值与模拟循环一致。"
L["{item:7676} During {spell:1316709}"] = "{spell:1316709}期间{item:7676}"
L["With {spell:1316709}, uses {item:7676} at 25 energy or less while {spell:1316709} is on the target and you have fewer than 3 combo points, in place of its usual timing. The default matches the simulated rotation."] = "有{spell:1316709}时，当{spell:1316709}在目标身上、能量不高于25且连击点少于3时使用{item:7676}，取代其通常时机。默认值与模拟循环一致。"
L["{item:7676} Only During {spell:1259812}"] = "仅在{spell:1259812}期间{item:7676}"
L["With {spell:1259812}, uses {item:7676} only while {spell:1259812} is active. The default matches the simulated rotation."] = "有{spell:1259812}时，仅在{spell:1259812}生效期间使用{item:7676}。默认值与模拟循环一致。"
L["{spell:1329283} Energy Cap"] = "{spell:1329283}能量上限"
L["Uses {spell:1329283} only at or below this much energy. 110 removes the cap. The default matches the simulated rotation."] = "仅在能量不高于此值时使用{spell:1329283}。110为不设上限。默认值与模拟循环一致。"
L["No Wait for {spell:5171} or {spell:1316709}"] = "不等待{spell:5171}或{spell:1316709}"
L["Uses your trinkets, racial abilities and the other cooldowns the priority saves for {spell:5171} or {spell:1316709} as soon as they are ready. The default matches the simulated rotation."] = "饰品、种族技能以及优先级为{spell:5171}或{spell:1316709}保留的其他冷却技能一旦就绪即使用。默认值与模拟循环一致。"
L["{spell:14185} Energy Cap"] = "{spell:14185}能量上限"
L["Uses {spell:14185} only at or below this much energy. The default matches the simulated rotation."] = "仅在能量不高于此值时使用{spell:14185}。默认值与模拟循环一致。"
L["{spell:14185} After {spell:1856}"] = "{spell:1856}后{spell:14185}"
L["Also waits for {spell:1856} to be on cooldown before {spell:14185}. The default matches the simulated rotation."] = "使用{spell:14185}前还需等待{spell:1856}进入冷却。默认值与模拟循环一致。"
L["{spell:5171} waits for full energy. For long boss fights; costs on short ones."] = "{spell:5171}会等待能量满值。适合持续时间长的首领战；短战斗中会有损失。"
L["Combat (wowsims.com)"] = "战斗（wowsims）"
L["Assassination (wowsims.com)"] = "刺杀（wowsims）"
L["Subtlety (wowsims.com)"] = "敏锐（wowsims）"
L["Long boss fights"] = "长时间首领战"
