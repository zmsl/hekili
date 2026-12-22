-- Locales/enUS.lua
-- The English string table of Hekili_Warrior (AceLocale-3.0, silent): every L[...] key its code uses, each its own text.
-- Written by tools/locales.py: do not edit. It loads first, so its NewLocale is the app's first (the one whose
-- `silent` counts): a key no table holds answers itself.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili_Warrior", "enUS", true, true)

-- Hekili_Warrior/Warrior.lua
L["Arms"] = true
L["Fury"] = true
L["Protection"] = true
L["Change Stance"] = true
L["Changes your stance in the forecast. Class modules use it, not priorities."] = true
L["Stances"] = true
L["Rage Kept on Stance Change"] = true
L["The rage you would still have if you changed stance now."] = true
L["{spell:5308} Phase"] = true
L["Yes while the health of your target is low enough for this ability: {spell:5308}."] = true
L["Target"] = true
L["Your target is low enough for this ability: {spell:5308}"] = true
L["Your target is not low enough for this ability: {spell:5308}"] = true
L["Time to Main Hand Swing"] = true
L["The time until your main hand swings again."] = true
L["Weapon Swings"] = true
L["Time to Off Hand Swing"] = true
L["The time until your off hand swings again; 3600 with no weapon there."] = true
L["Rage"] = true
L["The rage at which {spell:78} and {spell:845} are queued."] = true
L["Rotation"] = true
L["Which abilities the priority recommends."] = true
L["None: never uses {spell:7386}. Help: stacks {spell:7386} to 5 on a single target. Maintain: also refreshes it before it runs out."] = true
L["None"] = true
L["Help"] = true
L["Maintain"] = true
L["{spell:7384} Weaving"] = true
L["Swaps to {spell:2457} for {spell:7384} when it becomes usable, then back to {spell:2458}."] = true
L["{spell:78} Threshold"] = true
L["{spell:78} is queued once your rage is at or above this."] = true
L["{spell:78} Threshold (Cooldowns Away)"] = true
L["While neither {spell:23881} nor {spell:1680} is ready within one GCD, {spell:78} is queued once your rage is above this."] = true
L["{spell:845} Threshold"] = true
L["With more than one enemy, {spell:845} is queued once your rage is at or above this."] = true
L["Use {spell:1719}"] = true
L["Recommends {spell:1719} when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it. Only with Stance Dance on."] = true
L["Stance Dance"] = true
L["Fights from {spell:2457}. On: leaves {spell:2458} at once for {spell:7384} or {spell:772}, and lets {spell:1719} swap to {spell:2458}. Off: goes back to {spell:2457} only when nothing else is ready."] = true
L["Recommends {spell:1719} when another use still fits in the fight or the fight is about to end, and lines your racial and trinket cooldowns up with it."] = true
L["{spell:5308} Swap"] = true
L["Below 20% target health, swaps to {spell:2458} for {spell:5308}. Off: stays in {spell:71}."] = true
L["Recommends {spell:1719} below 20% target health, in {spell:2458} (turn on {spell:5308} Swap)."] = true
L["{spell:772} Weave"] = true
L["Swaps to {spell:2457} to keep {spell:772} on a single target outside {spell:5308} range, then back to {spell:2458}."] = true
L["Maintain {spell:1160}"] = true
L["Keep {spell:1160} on the target, as a raid tank does. Off: the priority never shows it."] = true
L["Maintain {spell:6343}"] = true
L["Keep {spell:6343}'s slow on the target, recasting it only when it is missing (that includes the levels before {spell:12294}). Off: the priority never shows {spell:6343}."] = true
L["Protection (wowsims.com)"] = true
L["Fury (wowsims.com)"] = true
L["Arms (wowsims.com)"] = true
L["Fury 2H (wowsims.com)"] = true
