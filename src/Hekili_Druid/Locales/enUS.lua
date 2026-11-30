-- Locales/enUS.lua
-- The English string table of Hekili_Druid (AceLocale-3.0, silent): every L[...] key its code uses, each its own text.
-- Written by tools/locales.py: do not edit. It loads first, so its NewLocale is the app's first (the one whose
-- `silent` counts): a key no table holds answers itself.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Druid", "enUS", true, true)

-- Hekili_Druid/Druid.lua
L["Balance"] = true
L["Feral"] = true
L["Guardian"] = true
L["Restoration"] = true
L["Always Behind"] = true
L["Hekili assumes you are always behind the target. Below 2 ranks of Shredding Attacks, Claw is still preferred unless Clearcasting makes Shred free."] = true
L["Maintain Demoralizing Roar"] = true
L["Keep Demoralizing Roar on the target, as a raid tank does, and recast it only when it is missing (that includes the levels before Lacerate). Off: the priority never shows it, and Berserk no longer waits for it."] = true
L["Bear Form (Guardian)"] = true
L["These settings come from the Guardian priority. They apply only while you are in Bear Form."] = true
L["Ferocious Bite Energy"] = true
L["Energy pooled before a Ferocious Bite."] = true
L["Ferocious Bite Timing"] = true
L["The combo points and Rip time a Ferocious Bite needs."] = true
L["Builders and pooling"] = true
L["When a builder that costs energy is used or energy is pooled."] = true
L["Cat Form (Feral)"] = true
L["These settings come from the Feral priority. They apply only while you are in Cat Form."] = true
L["Energy cooldowns"] = true
L["The energy below which Shifting Power is used."] = true
L["Rage"] = true
L["Rage kept before a rage spender."] = true
L["Rip"] = true
L["When Rip is applied and refreshed."] = true
L["Short fights"] = true
L["The Claw and Ferocious Bite window for fights that end soon."] = true
L["Rip Combo Points"] = true
L["The combo points Rip is applied with."] = true
L["combo points"] = true
L["Rip Combo Points (Blood Frenzy 0 or 2)"] = true
L["The combo points Rip waits for when Blood Frenzy has 0 or 2 points."] = true
L["Rip Minimum Time to Die"] = true
L["No new Rip once the target has less than this left to live; below it, the fight-end Ferocious Bite is used instead."] = true
L["seconds"] = true
L["Ferocious Bite Minimum Combo Points"] = true
L["The combo points Ferocious Bite needs without Blood Frenzy."] = true
L["Ferocious Bite Combo Points (Frenzy)"] = true
L["The combo points Ferocious Bite needs with Blood Frenzy."] = true
L["Ferocious Bite Minimum Rip Time"] = true
L["The time Rip must have left on the target before a Ferocious Bite, without Blood Frenzy."] = true
L["Ferocious Bite Rip Time (Frenzy)"] = true
L["The time Rip must have left on the target before a Ferocious Bite, with Blood Frenzy."] = true
L["Ferocious Bite Fight-End Combo Points"] = true
L["The combo points of the last Ferocious Bite before the target dies."] = true
L["The energy pooled before a Ferocious Bite."] = true
L["energy"] = true
L["Ferocious Bite Reduced Energy"] = true
L["The lower energy pooled before a Ferocious Bite at 5 combo points."] = true
L["Ferocious Bite Clearcasting Energy"] = true
L["The energy pooled before a Ferocious Bite while Clearcasting is up."] = true
L["Builder Energy"] = true
L["The energy at which a builder that costs energy is used once combo points are pooled."] = true
L["Pooling Combo Points"] = true
L["Below these combo points a builder is used whatever your energy; from them on it waits for the builder energy."] = true
L["Pooling Combo Points (Blood Frenzy)"] = true
L["The same with 2 points in Blood Frenzy."] = true
L["Minimum Rip Time"] = true
L["In a short fight with Claw, the time Rip must have left on the target before a Ferocious Bite."] = true
L["Length Limit"] = true
L["A fight this long or shorter counts as a short fight."] = true
L["Shifting Power Energy"] = true
L["Shifting Power is used at or below this energy."] = true
L["Maul Minimum Rage"] = true
L["Maul is used only with at least this much rage."] = true
L["rage"] = true
L["Short Fight Rip Time"] = true
L["Short Fight Length"] = true
L["Feral (wowsims.com)"] = true
L["Balance (wowsims.com)"] = true
L["Guardian (wowsims.com)"] = true
