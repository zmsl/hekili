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
L["Hekili assumes you are always behind the target. Below 2 ranks of {spell:16966}, {spell:1082} is still preferred unless {spell:16870} makes {spell:5221} free."] = true
L["Target"] = true
L["What the game does not tell Hekili about your target."] = true
L["Bleed-Immune Target"] = true
L["Hekili treats your target as immune to bleeds: no {spell:1079}, {spell:1822} or {spell:1328617}, and {spell:1328618} or {spell:779} instead. The game does not tell Hekili; turn it on for such a target, or in a macro: /hek set spec bleed_immune on."] = true
L["Maintain {spell:99}"] = true
L["Keep {spell:99} on the target, as a raid tank does, and recast it only when it is missing (that includes the levels before {spell:1328617}). Off: the priority never shows it, and {spell:417141} no longer waits for it."] = true
L["{spell:5487} (Guardian)"] = true
L["These settings come from the Guardian priority. They apply only while you are in {spell:5487}."] = true
L["{spell:1328618} Energy"] = true
L["Energy pooled before a {spell:1328618}."] = true
L["{spell:1328618} Timing"] = true
L["The combo points and {spell:1079} time a {spell:1328618} needs."] = true
L["Builders and pooling"] = true
L["When a builder that costs energy is used or energy is pooled."] = true
L["{spell:768} (Feral)"] = true
L["These settings come from the Feral priority. They apply only while you are in {spell:768}."] = true
L["Energy cooldowns"] = true
L["The energy below which {spell:1322605} is used."] = true
L["Rage"] = true
L["Rage kept before a rage spender."] = true
L["When {spell:1079} is applied and refreshed."] = true
L["Short fights"] = true
L["The {spell:1082} and {spell:1328618} window for fights that end soon."] = true
L["{spell:1079} Combo Points"] = true
L["The combo points {spell:1079} is applied with."] = true
L["Preferred {spell:1079} Combo Points"] = true
L["The combo points {spell:1079} waits for while one more builder still leaves energy for it, unless you have 2 points in {spell:16958} without {spell:1322605}."] = true
L["{spell:1079} Minimum Time to Die"] = true
L["No new {spell:1079} once the target has less than this left to live; below it, the fight-end {spell:1328618} is used instead."] = true
L["{spell:1328618} Minimum Combo Points"] = true
L["The combo points {spell:1328618} needs without {spell:16958}."] = true
L["{spell:1328618} Combo Points (Frenzy)"] = true
L["The combo points {spell:1328618} needs with {spell:16958}."] = true
L["{spell:1328618} Minimum {spell:1079} Time"] = true
L["The time {spell:1079} must have left on the target before a {spell:1328618}, without {spell:16958}."] = true
L["{spell:1328618} {spell:1079} Time (Frenzy)"] = true
L["The time {spell:1079} must have left on the target before a {spell:1328618}, with {spell:16958}."] = true
L["{spell:1328618} Fight-End Combo Points"] = true
L["The combo points of the last {spell:1328618} before the target dies."] = true
L["The energy pooled before a {spell:1328618}."] = true
L["{spell:1328618} Reduced Energy"] = true
L["The lower energy pooled before a {spell:1328618} at 5 combo points."] = true
L["{spell:1328618} {spell:16870} Energy"] = true
L["The energy pooled before a {spell:1328618} while {spell:16870} is up."] = true
L["Builder Energy"] = true
L["The energy at which a builder that costs energy is used once combo points are pooled."] = true
L["Pooling Combo Points"] = true
L["Below these combo points a builder is used whatever your energy; from them on it waits for the builder energy."] = true
L["Minimum {spell:1079} Time"] = true
L["In a short fight with {spell:1082}, the time {spell:1079} must have left on the target before a {spell:1328618}."] = true
L["Length Limit"] = true
L["A fight this long or shorter counts as a short fight."] = true
L["{spell:1322605} Energy"] = true
L["{spell:1322605} is used at or below this energy."] = true
L["Short Fight {spell:1079} Time"] = true
L["Short Fight Length"] = true
L["Feral (wowsims.com)"] = true
L["Balance (wowsims.com)"] = true
L["Guardian (wowsims.com)"] = true
