-- Locales/enUS.lua
-- The English string table of Hekili_Rogue (AceLocale-3.0, silent): every L[...] key its code uses, each its own text.
-- Written by tools/locales.py: do not edit. It loads first, so its NewLocale is the app's first (the one whose
-- `silent` counts): a key no table holds answers itself.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Rogue", "enUS", true, true)

-- Hekili_Rogue/Rogue.lua
L["Assassination"] = true
L["Combat"] = true
L["Subtlety"] = true
L["You Are Stealthed"] = true
L["Yes while you are stealthed."] = true
L["You are stealthed"] = true
L["You are not stealthed"] = true
L["Stealth Time Left"] = true
L["The time until you are no longer stealthed; 0 while you are not."] = true
L["Stealthed"] = true
L["Whether you are hidden by one of these: {spell:1784}, {spell:1856}."] = true
L["Rotation"] = true
L["Which abilities the priority recommends."] = true
L["Use {spell:53}"] = true
L["Builds combo points with {spell:53}, keeps {spell:16511} on the target and spends 4 combo points on {spell:2098}, for a dagger in your main hand."] = true
L["Use {spell:8647}"] = true
L["Keeps {spell:8647} on the target and holds your other finishers while it needs refreshing, for when your raid assigns it to you."] = true
L["Start in {spell:1784}"] = true
L["Recommends {spell:1784} before the pull."] = true
L["Use {spell:8676} Opener"] = true
L["Opens the fight with {spell:8676} when you start in {spell:1784}. While on, {spell:703} is suggested only if Use {spell:1856} for Damage is on too."] = true
L["Use {spell:1856} for Damage"] = true
L["Recommends {spell:1856} during the fight, then {spell:703} from the {spell:1784} it gives, while {spell:703}'s effect is not on the target. Even when off, {spell:1856} follows a missed {spell:14278} if you have it."] = true
L["Prioritise {spell:5171}"] = true
L["Refreshes {spell:5171} before your damage finishers."] = true
L["{spell:5171} Minimum Energy"] = true
L["With {spell:1316709}, waits for this much energy before {spell:5171}. Helps on long fights, costs on short ones. The default matches the simulated rotation."] = true
L["{spell:5171} Combo Point Cap"] = true
L["With {spell:1316709}, casts {spell:5171} at up to this many combo points. The default matches the simulated rotation."] = true
L["{spell:5171} Only With Bleeds"] = true
L["With {spell:1316709}, casts {spell:5171} only while {spell:703}, {spell:1316709} and {spell:1943} are all on the target. The default matches the simulated rotation."] = true
L["{item:7676} During {spell:1316709}"] = true
L["With {spell:1316709}, uses {item:7676} at 25 energy or less while {spell:1316709} is on the target and you have fewer than 3 combo points, in place of its usual timing. The default matches the simulated rotation."] = true
L["{item:7676} Only During {spell:1259812}"] = true
L["With {spell:1259812}, uses {item:7676} only while {spell:1259812} is active. The default matches the simulated rotation."] = true
L["{spell:1329283} Energy Cap"] = true
L["Uses {spell:1329283} only at or below this much energy. 110 removes the cap. The default matches the simulated rotation."] = true
L["No Wait for {spell:5171} or {spell:1316709}"] = true
L["Uses your trinkets, racial abilities and the other cooldowns the priority saves for {spell:5171} or {spell:1316709} as soon as they are ready. The default matches the simulated rotation."] = true
L["{spell:14185} Energy Cap"] = true
L["Uses {spell:14185} only at or below this much energy. The default matches the simulated rotation."] = true
L["{spell:14185} After {spell:1856}"] = true
L["Also waits for {spell:1856} to be on cooldown before {spell:14185}. The default matches the simulated rotation."] = true
L["{spell:5171} waits for full energy. For long boss fights; costs on short ones."] = true
L["Combat (wowsims.com)"] = true
L["Assassination (wowsims.com)"] = true
L["Subtlety (wowsims.com)"] = true
L["Long boss fights"] = true
