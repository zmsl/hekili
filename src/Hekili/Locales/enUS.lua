-- Locales/enUS.lua
-- The English string table of Hekili (AceLocale-3.0, silent): every L[...] key its code uses, each its own text.
-- Written by tools/locales.py: do not edit. It loads first, so its NewLocale is the app's first (the one whose
-- `silent` counts): a key no table holds answers itself.

local L = LibStub("AceLocale-3.0"):NewLocale("Hekili", "enUS", true, true)

-- Hekili/UI/MultilineEditor.lua
L["Values"] = true
L["Usage: %s"] = true

-- Hekili/Engine/Sim/State.lua
L["%s placed on hold until end of combat."] = true
L["%s placed on hold."] = true
L["%s hold removed."] = true

-- Hekili/Engine/Sim/Events.lua
L["%s does not have any Hekili Forever modules loaded (yet).\nWatch for updates."] = true
L["Hekili Forever is designed for level %s content.\nIt may not work as expected below level %s."] = true

-- Hekili/Engine/Schema/Spec/Abilities.lua
L["R%d"] = true
L["Interrupts"] = true
L["Cooldowns"] = true
L["Defensives"] = true

-- Hekili/Engine/Schema/Spec/Packs.lua
L["The %s priority was retired; a spec that used it now runs %s."] = true
L["The |cFFFFD100%s|r priority was updated."] = true
L["The |cFFFFD100%s|r and |cFFFFD100%s|r priorities were updated."] = true
L["The %s, and |cFFFFD100%s|r priorities were updated."] = true
L["The |cFFFFD100%s|r priority was reverted."] = true
L["The |cFFFFD100%s|r and |cFFFFD100%s|r priorities were reverted."] = true
L["The %s, and |cFFFFD100%s|r priorities were reverted."] = true
L["Default"] = true
L["Enter a name."] = true
L["That name is already taken."] = true
L["No specialization."] = true
L["No such preset."] = true
L["This preset was made by a newer Hekili; update Hekili to import it."] = true
L["This is not a preset."] = true
L["This preset cannot be upgraded yet."] = true
L["Imported"] = true
L["A built-in preset is now named %s; your preset of that name is now %s."] = true

-- Hekili/Engine/Schema/Spec/Activation.lua
L["%s: the |cFFFFD100%s|r priority, picked for you."] = true
L["%s, picked for you."] = true

-- Hekili/Engine/Schema/Shared.lua
L["%s Threshold"] = true
L["%s Threshold (%s)"] = true
L["Recommend %s in the Defensives display when your health falls below this percent while in %s."] = true
L["Recommend %s in the Defensives display when your health falls below this percent."] = true
L["Hekili reads your health in whole percents, and only while the game shows it in combat."] = true

-- Hekili/Engine/Schema/Threat.lua
L["Threat"] = true
L["Who your enemies attack, and how close you are to being attacked."] = true
L["Threat Level"] = true
L["How your threat stands on your target, from 0 to 3. At 3 it attacks you and will go on."] = true
L["Target Attacks You"] = true
L["Yes while your target attacks you."] = true
L["Your target attacks you"] = true
L["Your target does not attack you"] = true
L["Target Attacks Someone Else"] = true
L["Yes while your target attacks someone else."] = true
L["Your target attacks someone else"] = true
L["Your target does not attack someone else"] = true
L["Enemies on Others"] = true
L["How many enemies attack someone else."] = true

-- Hekili/Engine/Schema/AplDocs.lua
L["%s is more than %s"] = true
L["%s is at least %s"] = true
L["%s is less than %s"] = true
L["%s is at most %s"] = true
L["%s is %s"] = true
L["%s is not %s"] = true
L["%s is true"] = true
L["%s is false"] = true
L["%s: %s is more than %s"] = true
L["%s: %s is at least %s"] = true
L["%s: %s is less than %s"] = true
L["%s: %s is at most %s"] = true
L["%s: %s is %s"] = true
L["%s: %s is not %s"] = true
L["%s is on"] = true
L["%s is off"] = true
L["You have more than %2$s %1$s"] = true
L["You have at least %2$s %1$s"] = true
L["You have less than %2$s %1$s"] = true
L["You have at most %2$s %1$s"] = true
L["You have exactly %2$s %1$s"] = true
L["You do not have exactly %2$s %1$s"] = true
L["%s has more than %s |4stack:stacks;"] = true
L["%s has at least %s |4stack:stacks;"] = true
L["%s has less than %s |4stack:stacks;"] = true
L["%s has at most %s |4stack:stacks;"] = true
L["%s has exactly %s |4stack:stacks;"] = true
L["%s does not have exactly %s |4stack:stacks;"] = true
L["%s has more than %s |4stack:stacks; on your target"] = true
L["%s has at least %s |4stack:stacks; on your target"] = true
L["%s has less than %s |4stack:stacks; on your target"] = true
L["%s has at most %s |4stack:stacks; on your target"] = true
L["%s has exactly %s |4stack:stacks; on your target"] = true
L["%s does not have exactly %s |4stack:stacks; on your target"] = true
L["%s has more than %s left"] = true
L["%s has at least %s left"] = true
L["%s has less than %s left"] = true
L["%s has at most %s left"] = true
L["%s has exactly %s left"] = true
L["%s does not have exactly %s left"] = true
L["%s has more than %s left on your target"] = true
L["%s has at least %s left on your target"] = true
L["%s has less than %s left on your target"] = true
L["%s has at most %s left on your target"] = true
L["%s has exactly %s left on your target"] = true
L["%s does not have exactly %s left on your target"] = true
L["%s is ready in more than %s"] = true
L["%s is ready in %s or more"] = true
L["%s is ready in less than %s"] = true
L["%s is ready in %s or less"] = true
L["%s is ready in exactly %s"] = true
L["%s is not ready in exactly %s"] = true
L["The cooldown of %s is longer than %s"] = true
L["The cooldown of %s is %s or longer"] = true
L["The cooldown of %s is shorter than %s"] = true
L["The cooldown of %s is %s or shorter"] = true
L["The cooldown of %s is exactly %s"] = true
L["The cooldown of %s is not exactly %s"] = true
L["%s takes more than %s to cast"] = true
L["%s takes at least %s to cast"] = true
L["%s takes less than %s to cast"] = true
L["%s takes at most %s to cast"] = true
L["%s takes exactly %s to cast"] = true
L["%s does not take exactly %s to cast"] = true
L["You last used %s more than %s ago"] = true
L["You last used %s at least %s ago"] = true
L["You last used %s less than %s ago"] = true
L["You last used %s at most %s ago"] = true
L["You last used %s exactly %s ago"] = true
L["You did not last use %s exactly %s ago"] = true
L["The talent %s has more than %s |4rank:ranks;"] = true
L["The talent %s has at least %s |4rank:ranks;"] = true
L["The talent %s has less than %s |4rank:ranks;"] = true
L["The talent %s has at most %s |4rank:ranks;"] = true
L["The talent %s has exactly %s |4rank:ranks;"] = true
L["The talent %s does not have exactly %s |4rank:ranks;"] = true
L["%s is on more than %s |4enemy:enemies;"] = true
L["%s is on at least %s |4enemy:enemies;"] = true
L["%s is on less than %s |4enemy:enemies;"] = true
L["%s is on at most %s |4enemy:enemies;"] = true
L["%s is on exactly %s |4enemy:enemies;"] = true
L["%s is not on exactly %s |4enemy:enemies;"] = true
L["You face more than %s |4enemy:enemies;"] = true
L["You face at least %s |4enemy:enemies;"] = true
L["You face less than %s |4enemy:enemies;"] = true
L["You face at most %s |4enemy:enemies;"] = true
L["You face exactly %s |4enemy:enemies;"] = true
L["You do not face exactly %s |4enemy:enemies;"] = true
L["The fight ends in more than %s"] = true
L["The fight ends in %s or more"] = true
L["The fight ends in less than %s"] = true
L["The fight ends in %s or less"] = true
L["The fight ends in exactly %s"] = true
L["The fight does not end in exactly %s"] = true
L["You have been in combat for more than %s"] = true
L["You have been in combat for %s or more"] = true
L["You have been in combat for less than %s"] = true
L["You have been in combat for %s or less"] = true
L["You have been in combat for exactly %s"] = true
L["You have not been in combat for exactly %s"] = true
L["The global cooldown ends in more than %s"] = true
L["The global cooldown ends in %s or more"] = true
L["The global cooldown ends in less than %s"] = true
L["The global cooldown ends in %s or less"] = true
L["The global cooldown ends in exactly %s"] = true
L["The global cooldown does not end in exactly %s"] = true
L["Your target dies in more than %s"] = true
L["Your target dies in %s or more"] = true
L["Your target dies in less than %s"] = true
L["Your target dies in %s or less"] = true
L["Your target dies in exactly %s"] = true
L["Your target does not die in exactly %s"] = true
L["%s is up"] = true
L["%s is not up"] = true
L["%s is on your target"] = true
L["%s is not on your target"] = true
L["%s is off cooldown"] = true
L["%s is on cooldown"] = true
L["You know %s"] = true
L["You do not know %s"] = true
L["You have %s"] = true
L["You do not have %s"] = true
L["The window %s is closed"] = true
L["The window %s is open"] = true
L["Your pet is out"] = true
L["Your pet is not out"] = true
L["%s is out"] = true
L["%s is not out"] = true
L["Stacks"] = true
L["Its stacks now; 0 while it is not up."] = true
L["Max Stacks"] = true
L["The most stacks it can have."] = true
L["Ticks Done"] = true
L["How many times it has ticked."] = true
L["Ticks Left"] = true
L["How many ticks are still to come."] = true
L["Tick Time"] = true
L["The time between two ticks."] = true
L["Is Up"] = true
L["Yes while it is up."] = true
L["Is Not Up"] = true
L["Yes while it is not up."] = true
L["Ticking"] = true
L["Yes while it is up, the same as Is Up."] = true
L["Refreshable"] = true
L["Yes when it is not up, or has less than 30 percent of its duration left."] = true
L["%s can be refreshed"] = true
L["%s cannot be refreshed yet"] = true
L["At Max Stacks"] = true
L["Yes while it has the most stacks it can have."] = true
L["%s has all its stacks"] = true
L["%s does not have all its stacks"] = true
L["Stack Percent"] = true
L["Its stacks as a share of the most it can have."] = true
L["Value"] = true
L["The number the effect carries; 0 while it is not up."] = true
L["Value of All Stacks"] = true
L["Its value times its stacks."] = true
L["Time Left"] = true
L["The time until it ends; 0 while it is not up."] = true
L["Duration"] = true
L["How long it lasts in full."] = true
L["Time to Refreshable"] = true
L["The time until less than 30 percent of its duration is left."] = true
L["Time to Next Tick"] = true
L["The time until it ticks again; 3600 while it is not up."] = true
L["Yes while it is on your target."] = true
L["Yes while it is not on your target."] = true
L["The time until it ticks again; 0 while it is not up."] = true
L["Full Duration"] = true
L["How long a fresh one lasts."] = true
L["Damage Multiplier"] = true
L["How much your bonuses raised its damage when you applied it; 0 while it is not up."] = true
L["Charges"] = true
L["The charges you have now."] = true
L["Max Charges"] = true
L["The most charges it can hold."] = true
L["Recharge Time"] = true
L["How long one charge takes to come back."] = true
L["Time to Max Charges"] = true
L["The time until every charge is back."] = true
L["Charges with Progress"] = true
L["The charges you have, plus how much of the next one is back, such as 1.5."] = true
L["Ready"] = true
L["Yes when it is off cooldown, or when you do not know it; no while it is switched off."] = true
L["Expected Time Left"] = true
L["The time until it is ready, at the speed its cooldown has run so far."] = true
L["Expected Length"] = true
L["How long its cooldown lasts, at the speed it has run so far."] = true
L["Cooldown Length"] = true
L["How long its cooldown lasts in full."] = true
L["Known"] = true
L["Yes when you have learned it."] = true
L["Owned"] = true
L["Yes when you have it and can use it."] = true
L["Cast Time"] = true
L["How long it takes to cast; 0 when it is instant."] = true
L["%s is instant"] = true
L["%s is not instant"] = true
L["Time to Die"] = true
L["The time until your target dies, as estimated; 3600 while nothing is known."] = true
L["Yes when this is true of your target."] = true
L["Health"] = true
L["Its health from 0 to 100, as estimated."] = true
L["Max Health"] = true
L["Always 100: the game hides the real number."] = true
L["Health Percent"] = true
L["Its health as a percentage of its full health."] = true
L["%s was your last cast"] = true
L["%s was not your last cast"] = true
L["Out"] = true
L["Yes while your pet is out."] = true
L["Length"] = true
L["How long your global cooldown lasts now."] = true
L["One Pet Is Out"] = true
L["Yes while the pet of that name is out."] = true
L["Buff"] = true
L["An effect on you."] = true
L["Cast by You"] = true
L["Yes when you cast it."] = true
L["%s was cast by you"] = true
L["%s was not cast by you"] = true
L["Can Trigger"] = true
L["Yes when enough time has passed for it to trigger again."] = true
L["%s can trigger again"] = true
L["%s cannot trigger again yet"] = true
L["Time to Next Trigger"] = true
L["The time until it can trigger again."] = true
L["Cooldown Left"] = true
L["The time until the ability of the same name is ready."] = true
L["Last Gained"] = true
L["When you last gained it, counted from the start of combat."] = true
L["Last Ended"] = true
L["When it last ended, counted from the start of combat."] = true
L["Debuff"] = true
L["An effect on your target."] = true
L["Damage over Time"] = true
L["An effect on your target, the same as Debuff."] = true
L["Enemies with Debuff"] = true
L["How many enemies have your effect on them."] = true
L["Cooldown"] = true
L["When an ability is ready again."] = true
L["The time until it is ready; 0 when it is."] = true
L["Ability"] = true
L["One of your abilities: what it costs, how long it takes, and whether you can use it."] = true
L["Switched Off"] = true
L["Yes when it is switched off in the options or by a toggle."] = true
L["%s is switched off"] = true
L["%s is not switched off"] = true
L["Ready to Use"] = true
L["Yes when you can use it now; one that costs energy or focus counts when it will be ready within the forecast."] =
    true
L["%s is usable soon enough"] = true
L["%s is not usable soon enough"] = true
L["In Range"] = true
L["Yes when your target is in its range, or it has none."] = true
L["Your target is in range of %s"] = true
L["Your target is out of range of %s"] = true
L["In Flight"] = true
L["Yes while it is on its way to your target."] = true
L["%s is on its way to your target"] = true
L["%s is not on its way to your target"] = true
L["Being Used"] = true
L["Yes while you cast it, and until the global cooldown it started ends."] = true
L["You are using %s"] = true
L["You are not using %s"] = true
L["Being Channeled"] = true
L["Yes while you channel it."] = true
L["You are channeling %s"] = true
L["You are not channeling %s"] = true
L["Cost"] = true
L["What it costs you now."] = true
L["Cost as a Negative"] = true
L["Its cost as a number below 0."] = true
L["Damage"] = true
L["The damage the class module gives it; 1 when it gives none."] = true
L["Critical Strike Chance"] = true
L["The chance that it strikes critically."] = true
L["Time to Use"] = true
L["Its cast time or its global cooldown, whichever is longer."] = true
L["Time Until Used"] = true
L["The time until its cast and its global cooldown are over; 0 while you do not use it."] = true
L["Channel Time Left"] = true
L["The time until your channel of it ends; 0 while you do not channel it."] = true
L["Travel Time"] = true
L["How long it flies to your target."] = true
L["Time to Hit"] = true
L["The time until it reaches your target; 0 while it is not in flight."] = true
L["Effect Time Left"] = true
L["The time its effect has left on your target."] = true
L["Global Cooldown"] = true
L["The global cooldown it starts."] = true
L["Time to Ready"] = true
L["The time until you can use it, waiting for its cost too; 999 when you cannot."] = true
L["The time until its cooldown ends."] = true
L["Time Since Use"] = true
L["The time since you last used it."] = true
L["Last Used"] = true
L["When you last used it, counted from the start of combat."] = true
L["Talent"] = true
L["One of your talents."] = true
L["Taken"] = true
L["Yes when you have at least one point in it."] = true
L["You have the talent %s"] = true
L["You do not have the talent %s"] = true
L["Rank"] = true
L["Your points in it; 0 when you have none."] = true
L["Setting"] = true
L["An option of your specialization, as you set it."] = true
L["Variable"] = true
L["A value this priority works out itself, in its Set Variable entries."] = true
L["Toggle"] = true
L["One of the Hekili switches, such as Cooldowns."] = true
L["Rotation Window"] = true
L["A stretch of time the priority opens and closes itself, with steps in order."] = true
L["Open"] = true
L["Yes while it is open."] = true
L["Closed"] = true
L["Yes while it is closed."] = true
L["Finished"] = true
L["Yes when it is open and all its steps are done."] = true
L["The window %s is finished"] = true
L["The window %s is not finished"] = true
L["The time until it closes; 0 while it is closed."] = true
L["Time Open"] = true
L["How long it has been open."] = true
L["Step"] = true
L["The number of the step that comes next; 0 while it is closed."] = true
L["Next Step"] = true
L["Yes when this ability is the step that comes next."] = true
L["%2$s is next in the window %1$s"] = true
L["%2$s is not next in the window %1$s"] = true
L["Last Ability"] = true
L["Yes when this was the last ability you used. With a number, so many uses back: 1 is the last."] = true
L["Last on Global Cooldown"] = true
L["The same as Last Ability, counting only abilities on the global cooldown."] = true
L["%s was your last cast on the global cooldown"] = true
L["%s was not your last cast on the global cooldown"] = true
L["Last off Global Cooldown"] = true
L["The same as Last Ability, counting only abilities off the global cooldown."] = true
L["%s was your last cast off the global cooldown"] = true
L["%s was not your last cast off the global cooldown"] = true
L["Target"] = true
L["The enemy you have targeted."] = true
L["Exists"] = true
L["Yes when you have a target."] = true
L["You have a target"] = true
L["You have no target"] = true
L["Close By"] = true
L["Yes when your target is within about 8 yd, or when its distance is not known."] = true
L["Your target is close by"] = true
L["Your target is not close by"] = true
L["Casting"] = true
L["Yes while your target casts a spell you can interrupt."] = true
L["Your target is casting a spell you can interrupt"] = true
L["Your target is not casting a spell you can interrupt"] = true
L["Moving"] = true
L["Yes while your target moves; no in combat, where the game hides it."] = true
L["Your target is moving"] = true
L["Your target is not moving"] = true
L["Time to Die Known"] = true
L["Yes when there is an estimate of when your target dies."] = true
L["It is known when your target dies"] = true
L["It is not known when your target dies"] = true
L["Targets You"] = true
L["Yes while your target has you as its target."] = true
L["Your target is targeting you"] = true
L["Your target is not targeting you"] = true
L["Is a Boss"] = true
L["Your target is a boss"] = true
L["Your target is not a boss"] = true
L["Is Not a Boss"] = true
L["Yes when your target is not a boss."] = true
L["Is Dead"] = true
L["Your target is dead"] = true
L["Your target is not dead"] = true
L["Is a Training Dummy"] = true
L["Your target is a training dummy"] = true
L["Your target is not a training dummy"] = true
L["Is a Player"] = true
L["Your target is a player"] = true
L["Your target is not a player"] = true
L["Is Friendly"] = true
L["Your target is friendly"] = true
L["Your target is not friendly"] = true
L["Is in Your Party"] = true
L["Your target is in your party"] = true
L["Your target is not in your party"] = true
L["Is in Your Raid"] = true
L["Your target is in your raid"] = true
L["Your target is not in your raid"] = true
L["Is a Demon"] = true
L["Your target is a demon"] = true
L["Your target is not a demon"] = true
L["Is Undead"] = true
L["Your target is undead"] = true
L["Your target is not undead"] = true
L["Creature Type"] = true
L["What your target is, as a word such as 'beast'; 'unknown' while the game hides it."] = true
L["Class"] = true
L["The class of your target, when it is a player."] = true
L["Level"] = true
L["The level of your target."] = true
L["Other Enemies"] = true
L["How many enemies there are besides your target."] = true
L["NPC ID"] = true
L["The number the game knows this kind of enemy by."] = true
L["Distance"] = true
L["About how many yards away your target is: the middle of the measured range."] = true
L["Nearest Distance"] = true
L["Your target is at least this many yards away."] = true
L["Farthest Distance"] = true
L["Your target is at most this many yards away."] = true
L["Within %s"] = true
L["Yes when your target is at most this many yards away, or when its distance is not known."] = true
L["Your target is within %s yd"] = true
L["Your target may be farther than %s yd"] = true
L["Outside %s"] = true
L["Yes when your target is at least this many yards away, or when its distance is not known."] = true
L["Your target is %s yd away or more"] = true
L["Your target may be closer than %s yd"] = true
L["From %s to %s Away"] = true
L["Yes when your target is this many yards away, or when its distance is not known."] = true
L["Your target is %s to %s yd away"] = true
L["Your target may be closer than %s yd or farther than %s yd"] = true
L["Time to %s%% Health"] = true
L["The time until the health of your target falls this low, as estimated."] = true
L["Effect on It"] = true
L["Pet"] = true
L["Your pet, or one of your pets by its name."] = true
L["Alive"] = true
L["Yes while your pet is out and alive."] = true
L["Your pet is alive"] = true
L["Your pet is not alive"] = true
L["Dead"] = true
L["Yes while your pet is dead."] = true
L["Your pet is dead"] = true
L["Your pet is not dead"] = true
L["Mana"] = true
L["The mana your pet has."] = true
L["Rage"] = true
L["The rage your pet has."] = true
L["Pet Focus"] = true
L["The focus your pet has."] = true
L["Energy"] = true
L["The energy your pet has."] = true
L["One Pet Is Not Out"] = true
L["Yes while the pet of that name is not out."] = true
L["Time Left for One Pet"] = true
L["The time until the pet of that name leaves."] = true
L["Count of One Pet"] = true
L["How many pets of that name are out."] = true
L["The short cooldown most abilities share."] = true
L["The time until your global cooldown ends; 0 when it is over."] = true
L["The global cooldown is over"] = true
L["The global cooldown is not over"] = true
L["For This Entry"] = true
L["How long the global cooldown of this entry's ability lasts."] = true
L["Enemies"] = true
L["How many enemies you fight now. The modes for one target count 1; AoE counts at least 3, or your specialization's own number."] =
    true
L["Combat Time"] = true
L["The time since combat started; 0 out of combat."] = true
L["You are not in combat"] = true
L["You are in combat"] = true
L["Fight Time Left"] = true
L["The time until the fight ends, as estimated; a very high number while nothing is known."] = true
L["Fight Time Left Known"] = true
L["Yes when there is an estimate of when the fight ends."] = true
L["It is known when the fight ends"] = true
L["It is not known when the fight ends"] = true
L["You Are Moving"] = true
L["Yes while your character moves."] = true
L["You are moving"] = true
L["You are standing still"] = true
L["Amount"] = true
L["The best guess of what you have now. The game hides most resources."] = true
L["Percent"] = true
L["The best guess of what you have, as a percentage of your maximum."] = true
L["One of your resources. The game hides most of them, so there is a lowest, a highest and a best guess."] = true
L["Lowest Amount"] = true
L["The least you can have now. Test this one before you spend, so the ability never comes up short."] = true
L["Highest Amount"] = true
L["The most you can have now. Test this one before you gain, so nothing goes to waste."] = true
L["Maximum"] = true
L["The most you can hold."] = true
L["Missing"] = true
L["How much is missing to your maximum, by the best guess."] = true
L["Regeneration"] = true
L["How much you regenerate per second."] = true
L["Lowest Percent"] = true
L["The least you can have now, as a percentage of your maximum."] = true
L["Highest Percent"] = true
L["The most you can have now, as a percentage of your maximum."] = true
L["Percent Missing"] = true
L["How much is missing, as a percentage of your maximum."] = true
L["Is Known"] = true
L["Yes while its value can be read. Health counts as full while it cannot."] = true
L["The value of %s is known"] = true
L["The value of %s is not known"] = true
L["Time to Maximum"] = true
L["The time until you are at your maximum."] = true
L["Time to %s"] = true
L["The time until you have this much."] = true
L["Totems"] = true
L["Fire Totem"] = true
L["Yes while your fire totem stands."] = true
L["Your fire totem is up"] = true
L["Your fire totem is not up"] = true
L["Fire Totem Time Left"] = true
L["The time until your fire totem is gone."] = true
L["Earth Totem"] = true
L["Yes while your earth totem stands."] = true
L["Your earth totem is up"] = true
L["Your earth totem is not up"] = true
L["Earth Totem Time Left"] = true
L["The time until your earth totem is gone."] = true
L["Water Totem"] = true
L["Yes while your water totem stands."] = true
L["Your water totem is up"] = true
L["Your water totem is not up"] = true
L["Water Totem Time Left"] = true
L["The time until your water totem is gone."] = true
L["Air Totem"] = true
L["Yes while your air totem stands."] = true
L["Your air totem is up"] = true
L["Your air totem is not up"] = true
L["Air Totem Time Left"] = true
L["The time until your air totem is gone."] = true
L["Your totems, one of each element."] = true
L["Main Hand Speed"] = true
L["The time between two swings of your main hand."] = true
L["Weapon Swings"] = true
L["Off Hand Speed"] = true
L["The time between two swings of your off hand; 0 with no weapon there."] = true
L["The time until your channel ends; 0 while you do not channel."] = true
L["Own Effect Refreshable"] = true
L["Yes when the effect of this entry's ability is not up, or has less than 30 percent of its duration left."] = true
L["Own Effect Time Left"] = true
L["The time until the effect of this entry's ability ends; 0 while it is not up."] = true
L["Own Effect Is Up"] = true
L["Yes while the effect of this entry's ability is up."] = true
L["Yes in a boss fight, and while your target is a boss."] = true
L["Combat"] = true
L["When combat started, on the game's clock; 0 out of combat."] = true
L["Your level."] = true
L["Any Of"] = true
L["One of the checks is enough. Checks joined with & count as one."] = true
L["All Of"] = true
L["Every check must be true."] = true
L["Not"] = true
L["Turns a check around: true when it is false. Put brackets after it when the check starts with one."] = true
L["Only One Of"] = true
L["True when exactly one of the two is true. Put brackets around both sides."] = true
L["Equal To"] = true
L["True when both sides are the same."] = true
L["Both True or Both False"] = true
L["Compares yes with yes only, never two numbers. Use = to compare numbers."] = true
L["Not Equal To"] = true
L["True when the two sides differ."] = true
L["Less Than"] = true
L["True when the left side is smaller."] = true
L["At Most"] = true
L["True when the left side is smaller or the same."] = true
L["More Than"] = true
L["True when the left side is larger."] = true
L["At Least"] = true
L["True when the left side is larger or the same."] = true
L["Plus"] = true
L["Adds the two."] = true
L["Minus"] = true
L["Takes the right side away from the left."] = true
L["Times"] = true
L["Multiplies the two."] = true
L["Divided By"] = true
L["Divides the left side by the right."] = true
L["Remainder"] = true
L["What is left after dividing the left side by the right. It is not a percentage."] = true
L["Larger Of"] = true
L["Gives the larger of the two. On its left the whole calculation counts, on its right only the next value."] = true
L["Smaller Of"] = true
L["Gives the smaller of the two. On its left the whole calculation counts, on its right only the next value."] = true
L["Without Sign"] = true
L["Makes a number below 0 count as one above it."] = true
L["Target Swaps"] = true
L["Movement"] = true
L["Timing"] = true
L["Channeled Spells"] = true
L["The operation decides what it can be."] = true
L["Enabled"] = true
L["When off, this entry is never recommended."] = true
L["What this entry recommends."] = true
L["Action List to Run"] = true
L["The action list this entry runs."] = true
L["Test Conditions Immediately"] = true
L["The conditions must hold now, not only later in the forecast."] = true
L["Additional Immediate Criteria"] = true
L["Tested first, and it must hold now. Only then are the conditions tested."] = true
L["Variable Name"] = true
L["The name other entries read it by. Use lower case letters, digits and _."] = true
L["Operation"] = true
L["What happens to the variable. It decides what Value can be."] = true
L["Set Value"] = true
L["Store the value."] = true
L["Set Value If..."] = true
L["Store the value when the conditions hold, else the other value."] = true
L["Reset to Default"] = true
L["Put the variable back to Value, or to Default when Value is empty."] = true
L["Add Value"] = true
L["Add the value."] = true
L["Subtract Value"] = true
L["Take the value away."] = true
L["Multiply Value"] = true
L["Multiply by the value."] = true
L["Divide Value"] = true
L["Divide by the value."] = true
L["Modulo of Value"] = true
L["Keep the remainder after dividing by the value."] = true
L["Raise Value to X Power"] = true
L["Raise to the power of the value."] = true
L["Minimum of Values"] = true
L["Keep the smaller of the two."] = true
L["Maximum of Values"] = true
L["Keep the larger of the two."] = true
L["Floor of Value"] = true
L["Round down. Uses no value."] = true
L["Ceiling of Value"] = true
L["Round up. Uses no value."] = true
L["The value to store or to calculate with."] = true
L["Value when Conditions are Not Met"] = true
L["Used instead of Value when the conditions do not hold."] = true
L["Used when Value is empty."] = true
L["Pool for Next Entry"] = true
L["Wait until you can afford the next entry, instead of moving on to cheaper ones."] = true
L["Extra Pooling"] = true
L["Save up this much more than the next entry costs."] = true
L["Wait Time"] = true
L["How long to wait, in seconds."] = true
L["Potion"] = true
L["The potion to use."] = true
L["Buff Name"] = true
L["The buff to remove."] = true
L["Action Name"] = true
L["The channel to stop."] = true
L["Window Name"] = true
L["The rotation window to open or close."] = true
L["Conditions"] = true
L["When this entry may be recommended. Empty means always."] = true
L["The entry you can use soonest is recommended. When two are ready together, the upper one is."] = true
L["Cycle Targets"] = true
L["Recommend a swap when your target has the ability's effect and another enemy does not."] = true
L["Max Cycle Targets"] = true
L["Stop swapping once this many enemies have the effect."] = true
L["Target Condition"] = true
L["Which enemy this entry is for. If your current target meets this, the entry is for it. If not, but another enemy does, Hekili suggests a target swap. Otherwise the entry is skipped.\n\nVery little can be detected on enemies you are not targeting: health in steps of 5%, an estimated time to die, level, whether it is a boss, and the debuffs you gave an enemy while it was your target. Hekili cannot show which enemy it means, and it does not leave out enemies under crowd control."] =
    true
L["Target swaps need Allow Target Swaps and enemy nameplates. Health and time to die are known for up to four other enemies, time to die only after 10 to 25 seconds. If this entry asks for one that is not known, it suggests no swap.\n\nHekili remembers your debuffs, it cannot see them on other enemies. It misses one from an area spell on an enemy you never targeted, and in dungeons it forgets an enemy whose nameplate disappears. It may then suggest a swap to an enemy that still has your debuff."] =
    true
L["Other Target Only"] = true
L["Recommend this only for another enemy, never for your current target."] = true
L["Cycle Aura"] = true
L["Swap to a target without this effect, instead of the ability's own."] = true
L["Check Movement"] = true
L["Recommend this only while your movement matches the setting below it."] = true
L["Whether you must move or stand still for this entry."] = true
L["Only while you move."] = true
L["Stationary"] = true
L["Only while you stand still."] = true
L["Use Off GCD"] = true
L["Can be recommended while the global cooldown runs."] = true
L["Use While Casting"] = true
L["Can be recommended while you cast."] = true
L["Only an instant ability can. One with a cast time still waits for your cast to end."] = true
L["During Channel"] = true
L["Only while you channel, and only for an ability that can be used during a channel."] = true
L["Entry Cooldown"] = true
L["After you use the ability in combat, wait this long before this entry recommends it again."] = true
L["Sync With"] = true
L["Wait until this ability is ready too."] = true
L["Max Energy"] = true
L["Wait until you have enough energy for the ability's full bonus."] = true
L["Focus Tier"] = true
L["Timeline"] = true
L["Lets the entry take the Now circle of the Timeline style early. 1 goes first; 0 is off."] = true
L["Chain Channel"] = true
L["Recommend it again once only its last tick is left, instead of after it ends."] = true
L["Early Chain Condition"] = true
L["While this holds, the channel may start again at any tick, not only the last."] = true
L["Interrupt Channel"] = true
L["Another entry may stop this channel at a tick."] = true
L["Interrupt Condition"] = true
L["Another entry may stop this channel at a tick, or when the global cooldown ends, while this holds."] = true
L["Interrupt at Once"] = true
L["Stop the channel as soon as the condition holds, without waiting for a tick."] = true
L["Any Entry Interrupts"] = true
L["Any entry above it in the whole priority may stop this channel at once. No effect beside Interrupt Condition, or while Interrupt Channel holds."] =
    true
L["Label"] = true
L["Text on the recommendation, while its condition holds."] = true
L["Label Condition"] = true
L["The label shows only while this is true. Empty means always."] = true
L["Icon"] = true
L["Shown instead of the ability's own icon, while its condition holds: a texture file ID or a path."] = true
L["Spell, spell:ID, item:ID or file ID"] = true
L["Icon Condition"] = true
L["The icon shows only while this is true. Empty means always."] = true
L["Caption"] = true
L["A short text on the icon, up to 20 characters."] = true
L["Description"] = true
L["Shown when you pause and point at the icon."] = true
L["Use Ability"] = true
L["Recommends an ability or an item when its conditions hold."] = true
L["Call Action List"] = true
L["Goes through another action list, then goes on here, unless something in it can be used at once."] = true
L["Run Action List"] = true
L["Goes through another action list and does not come back. The entries below are skipped."] = true
L["Set Variable"] = true
L["Works out a value that other entries can use in their conditions."] = true
L["Pool Resource"] = true
L["Holds back the entries below it to save up a resource, while its conditions hold."] = true
L["Wait"] = true
L["Recommends nothing for a moment, then goes on."] = true
L["Use Potion"] = true
L["Recommends the potion you choose."] = true
L["Cancel Buff"] = true
L["Recommends that you remove one of your buffs."] = true
L["Cancel Action"] = true
L["Lets the entries below stop the channel you name."] = true
L["Open Window"] = true
L["Opens a rotation window, so that entries can test whether it is open."] = true
L["Close Window"] = true
L["Closes a rotation window before its time is up."] = true
L["Other"] = true
L["A line such as a sequence. Only its conditions can be changed here. Change the rest in the text of the priority."] =
    true
L["Yes/No"] = true
L["Number"] = true
L["Whole Number"] = true
L["Seconds"] = true
L["Text"] = true
L["In seconds."] = true
L["Counts targets."] = true
L["In points of the resource."] = true
L["All of these are true:"] = true
L["Any of these is true:"] = true
L["None of these is true:"] = true
L["Not all of these are true:"] = true
L["(automatic group)"] = true
L["Always"] = true
L["Must be a number."] = true
L["Must be a whole number."] = true
L["Must be a number of %s or more."] = true
L["Must be a number over %s."] = true
L["Must be a number of %s or less."] = true
L["Must be a number from %s to %s."] = true
L["Must be a whole number of %s or more."] = true
L["Must be a whole number over %s."] = true
L["Must be a whole number of %s or less."] = true
L["Must be a whole number from %s to %s."] = true
L["Now %s: must be a whole number to have an effect."] = true
L["Now %s: must be %s or more to have an effect."] = true
L["Now %s: must be over %s to have an effect."] = true
L["Now %s: must be %s or less to have an effect."] = true
L["Now %s: must be from %s to %s to have an effect."] = true
L["A check is missing before %s."] = true
L["A check is missing at the end."] = true
L["A number is missing."] = true
L["A number is missing after %s."] = true
L["A number is missing before %s."] = true
L["Something is missing before %s. Join two checks with & or |."] = true
L["This bracket is never closed. Add ) where it ends."] = true
L["This bracket closes nothing. Remove it, or add ( before it."] = true
L["Hekili cannot read %s here. Put the part it belongs to in brackets."] = true
L["Hekili cannot read this 'not'. Write ! and put the check in brackets."] = true
L["Hekili cannot read %s. Remove it."] = true
L["Unknown name here: %s. Check its spelling."] = true
L["The Not belongs to the bracket alone here. Put the whole check in brackets."] = true
L["The Not belongs to the name alone here. Put the whole check in brackets."] = true
L["== never compares two numbers. Use = instead."] = true
L["A yes/no never equals a number. Use the name alone, or ! before it."] = true
L["This calculation is always true here, also when it is 0. Compare it with a number."] = true
L["^ beside other operators is not read as it looks. Put each side in brackets."] = true
L["%s is not allowed here."] = true
L["A bracket is never closed in this entry. Add ) where it ends."] = true
L["Focus Tier must be a whole number of 0 or more, not %s."] = true
L["There is no action list %s."] = true
L["No entry runs the action list %s."] = true
L["Import switches this entry off. Take these out of its text: %s."] = true
L["A rotation window takes no conditions. With them it stops working when you press Accept."] = true
L["Import switches this entry off: no entry sets up the rotation window %s."] = true
L["Caption text should be 20 characters or less."] = true
L["Choose something for %s."] = true
L["This is no entry. Begin it with actions+=/ or actions.list+=/ and an ability."] = true
L["Hekili does not know this and skips it."] = true
L["An ability is missing after the =."] = true
L["Too short"] = true
L["Letters, digits and _ only"] = true
L["Name already used"] = true
L["Only one entry can set up the rotation window %s."] = true
L["No icon found. The ability's own icon is shown."] = true
L["Hekili cannot read this Target Condition. The entry uses only its Conditions. If it has none, it is skipped."] = true
L["This Target Condition has no effect: Hekili cannot compare enemies."] = true
L["This entry never suggests a target swap: Hekili cannot check %s for another enemy."] = true
L["This entry never suggests a target swap: its ability is not aimed at one enemy, or Hekili cannot check whether it works on another enemy."] =
    true
L["Hekili knows another enemy's health only in steps of 5%. Use a multiple of 5."] = true
L["%s sec"] = true
L["The value of %s"] = true
L["A yes/no condition."] = true
L["A number or a yes/no."] = true
L["Category"] = true
L["Property"] = true
L["Keyword"] = true
L["Operator"] = true
L["Option"] = true
L["Entry Type"] = true

-- Hekili/Engine/Sim/Targets.lua
L["Enemy nameplates are off, so in this instance Hekili Forever counts only your target. Turn on Show Enemy Nameplates and Show All Nameplates."] =
    true

-- Hekili/Options/ChatCommands.lua
L["Invalid command. Type '/hekili help' to see the available commands."] = true
L["Target Swap minimum time to die set to %d |4second:seconds;."] = true
L["|cFF00FF00ON|r"] = true
L["|cFFFF0000OFF|r"] = true
L["Target Swap toggle set to %s."] = true
L["Invalid input for 'cycle'. Use 'on', 'off', leave blank to toggle, or provide a whole number from 0 to 20 to set the minimum time to die."] =
    true
L["Invalid spec setting specified."] = true
L["Invalid explicit state; use 'on' or 'off'."] = true
L["PAUSED."] = true
L["UNPAUSED."] = true
L["|cFFFFD100%s_%s|r is now %s."] = true
L["Invalid sub-toggle specified."] = true
L["|cFFFFD100%s|r is now %s."] = true
L["Invalid toggle or setting specified."] = true
L["Your pack has been reset to default"] = true
L["Your UI displays have been restored to default positions and visibility."] = true
L["All standard toggles have been fixed (enabled), except 'mode' (unchanged)."] = true
L["Interrupt display has been restored, set to separate mode, and interrupt tuning values reset."] = true
L["%s matches several settings: %s."] = true
L["%s was not saved: your specialization has no priority selected."] = true
L["%s set to %s."] = true
L["%s set to |cFF00FF00ON|r."] = true
L["%s set to |cFFFF0000OFF|r."] = true
L["Invalid input. Use 'on', 'off', or leave blank to toggle for toggle settings."] = true
L["%s set to |cFF00B4FF%.2f|r."] = true
L["Invalid value for %s. Must be between %.2f and %.2f."] = true
L["%s set to |cFF00B4FF%s|r."] = true
L["Invalid value for %s. Use one of: %s."] = true
L["Your specialization has no presets."] = true
L["No preset named '%s'. Presets: %s."] = true
L["Preset %s cannot be applied yet."] = true
L["Preset set to |cFFFFD100%s|r; unsaved changes discarded."] = true
L["Preset set to |cFFFFD100%s|r."] = true
L["Use |cFFFFD100/hekili set|r to adjust toggles, display modes, and specialization settings via chat commands or macros.\n\n"] =
    true
L["Toggle Options:\n - |cFFFFD100cooldowns|r, |cFFFFD100potions|r, |cFFFFD100interrupts|r, |cFFFFD100movement|r, etc.\n - Example commands:\n   - Enable Cooldowns: |cFFFFD100/hek set cooldowns on|r\n   - Disable Interrupts: |cFFFFD100/hek set interrupts off|r\n   - Toggle Defensives: |cFFFFD100/hek set defensives|r\n\n"] =
    true
L["Display Mode Control (currently |cFFFFD100%s|r):\n"] = true
L["unknown"] = true
L[" - Toggle Mode: |cFFFFD100/hek set mode|r\n - Set specific mode:\n   - |cFFFFD100/hek set mode automatic|r\n   - |cFFFFD100/hek set mode single|r\n   - |cFFFFD100/hek set mode aoe|r\n   - |cFFFFD100/hek set mode dual|r\n   - |cFFFFD100/hek set mode reactive|r\n\n"] =
    true
L["Target Swap Setting:\n - Toggle Target Swap: |cFFFFD100/hek set cycle|r\n - Set minimum time to die for target swaps: |cFFFFD100/hek set cycle #|r (0-20)\n - Enable: |cFFFFD100/hek set cycle on|r\n - Disable: |cFFFFD100/hek set cycle off|r\n\n"] =
    true
L["Specialization Settings for %s:\n"] = true
L["your specialization"] = true
L["|cFF00FF00ON"] = true
L["|cFFFF0000OFF"] = true
L[" - |cFFFFD100%s|r = |cFF00FF00%.2f|r, min: %.2f, max: %.2f\n"] = true
L["N/A"] = true
L[" - |cFFFFD100%s|r = |cFF00B4FF%s|r, one of: %s\n"] = true
L["\nExample commands for toggling specialization settings:\n - Toggle On/Off: |cFFFFD100/hek set spec %s|r\n - Enable: |cFFFFD100/hek set spec %s on|r\n - Disable: |cFFFFD100/hek set spec %s off|r\n"] =
    true
L["\nExample command for setting numeric values:\n - Set to a value within range: |cFFFFD100/hek set spec %s #|r ( %d-%d)\n"] =
    true
L["\nExample command for setting numeric values:\n - Set to a value within range: |cFFFFD100/hek set spec %s #|r ( %.1f-%.1f)\n"] =
    true
L["Other available commands:\n - |cFFFFD100/hekili priority|r - View or change priority settings\n - |cFFFFD100/hekili profile|r - View or change profiles\n - |cFFFFD100/hekili move|r - Unlock or lock the UI for positioning\n - |cFFFFD100/hekili enable|r or |cFFFFD100/hekili disable|r - Enable or disable the addon\n"] =
    true
L["Presets: |cFFFFD100/hek set preset name|r applies one of your specialization's presets (unsaved changes are discarded)."] =
    true
L["Addon will now gather specialization information. Select all talents and use all abilities for best results."] = true
L["Use |cFFFFD100/hekili profile name|r to swap profiles. Valid profile names are:"] = true
L["|cFF00FF00(current)|r"] = true
L["Invalid profile name. Please choose a valid profile."] = true
L["Set profile to |cFF00FF00%s|r."] = true
L["Addon enabled."] = true
L["Addon disabled."] = true
L["Cannot unlock UI elements in combat."] = true
L["UI locked."] = true
L["UI unlocked for movement."] = true
L["Default displays and action lists restored."] = true
L["Switched to the built-in default priority for your specialization: %s%s|r."] = true
L["No built-in default priority available for this specialization."] = true
L["Use |cFFFFD100/hekili priority name|r to change your current specialization's priority via command-line or macro."] =
    true
L["\n\n|cFFFF0000You must have multiple priorities for your specialization to use this feature.|r"] = true
L["\nValid priority |cFFFFD100name|rs are:"] = true
L["%s\n\nTo create a new priority, see |cFFFFD100/hekili|r > |cFFFFD100Priorities|r."] = true
L["Priority set to %s%s|r."] = true
L["No match found for priority '%s'.\nValid options are:"] = true
L["No specializations: your class has no Hekili Forever pack."] = true
L["Specialization set to |cFFFFD100%s|r."] = true
L["No single specialization matches '%s'."] = true
L["Use |cFFFFD100/hekili spec name|r to choose your specialization. They are:"] = true
L[" |cFF00FF00(current)|r"] = true
L[" (no priorities on Forever)"] = true

-- Hekili/Options/StyleOptions.lua
L["Primary"] = true
L["Queued"] = true
L["Now"] = true
L["Next"] = true
L["Lane"] = true
L["primary"] = true
L["queued"] = true
L["now"] = true
L["next"] = true
L["lane"] = true
L["AOE"] = true
L["Class |A:WhiteCircle-RaidBlips:16:16:0:0:%d:%d:%d|a #%s"] = true
L["%s Icon"] = true
L["Width"] = true
L["Specify the width of the %s icon for each display."] = true
L["Specify the width of the %s icon for your %s Display."] = true
L["Height"] = true
L["Specify the height of the %s icon for each display."] = true
L["Specify the height of the %s icon for your %s Display."] = true
L["Icon Zoom"] = true
L["Select the zoom percentage for the icon textures in this display. (Roughly 30% will trim off the default Blizzard borders.)"] =
    true
L["Position"] = true
L["Anchor Point"] = true
L["X Offset"] = true
L["Y Offset"] = true
L["Font and Style"] = true
L["Use Lowercase"] = true
L["Enabled for Queued Icons"] = true
L["Use Different Settings for Queue"] = true
L["%s Font and Style"] = true
L["Use Lowercase in Queue"] = true
L["Keybinds"] = true
L["Options for keybinding text on displayed icons."] = true
L["Size"] = true
L["The size of the controller button pictures, in pixels."] = true
L["Use %s Buttons"] = true
L["%s Button Zoom"] = true
L["The %s button textures generally have a significant amount of blank padding around them. Zooming in removes some of this padding to help the buttons fit on the icon.  The default is |cFFFFD1000.6|r."] =
    true
L["Gamepad"] = true
L["Options for the controller button pictures shown for the game's gamepad action bars."] = true
L["Border"] = true
L["Enable/disable or set the color for icon borders.\n\nYou may want to disable this if you use Masque or other tools to skin your Hekili icons."] =
    true
L["If enabled, each icon in this display will have a thin border."] = true
L["Border Thickness"] = true
L["Determines the thickness (width) of the border.  Default is 1."] = true
L["Coloring Mode"] = true
L["Specify whether to use Class or Custom color borders.\n\nClass-colored borders will automatically change to match the class you are playing."] =
    true
L["Specify a Custom Color"] = true
L["Custom Color"] = true
L["When borders are enabled and the Coloring Mode is set to |cFFFFD100Custom Color|r, the border will use this color."] =
    true
L["Range"] = true
L["Preferences for range-check warnings, if desired."] = true
L["If enabled, the addon will provide a red warning highlight when you are not in range of your enemy."] = true
L["Range Checking"] = true
L["Select the kind of range checking and range coloring to be used by this display.\n\n|cFFFFD100Ability|r - Each ability is highlighted in red if that ability is out of range.\n\n|cFFFFD100Melee|r - All abilities are highlighted in red if you are out of melee range.\n\n|cFFFFD100Exclude|r - If an ability is not in-range, it will not be recommended."] =
    true
L["Per Ability"] = true
L["Melee Range"] = true
L["Exclude Out-of-Range"] = true
L["Enable Overlay Glow"] = true
L["If enabled, when the ability for the first icon has an active glow (or overlay), it will also glow in this display."] =
    true
L["Glow Style"] = true
L["Select the glow style for your display."] = true
L["Default Button Glow"] = true
L["AutoCast Shine"] = true
L["Pixel Glow"] = true
L["Select the coloring mode for this glow effect.\n\nClass-colored borders will automatically change to match the class you are playing."] =
    true
L["Use Default Color"] = true
L["Glow Color"] = true
L["Select the custom glow color for your display."] = true
L["Enable Action Highlight"] = true
L["If enabled, the addon will apply the default highlight when the first recommended item/ability is currently queued."] =
    true
L["If enabled, abilities that have active glows (or overlays) will also glow in your queue.\n\nThis may not be ideal, the glow may no longer be correct by that point in the future."] =
    true
L["Glows"] = true
L["Preferences for Blizzard action button glows."] = true
L["If enabled, when the first ability shown has a descriptive caption, the caption will be shown."] = true
L["If enabled, descriptive captions will be shown for queued abilities, if appropriate."] = true
L["%s Position"] = true
L["Top"] = true
L["Bottom"] = true
L["Alignment"] = true
L["Left"] = true
L["Right"] = true
L["Center"] = true
L["Captions"] = true
L["Captions are brief descriptions sometimes (rarely) used in action lists to describe why the action is shown."] = true
L["Targets"] = true
L["A target count indicator can be shown on the display's first recommendation."] = true
L["If enabled, the addon will show the number of active (or virtual) targets for this display."] = true
L["Anchor To"] = true
L["Delays"] = true
L["When an ability is recommended some time in the future, a colored indicator or countdown timer can communicate that there is a delay."] =
    true
L["Fade as Unusable"] = true
L["Fade the primary icon when you should wait before using the ability, similar to when an ability is lacking required resources."] =
    true
L["%s Desaturate"] = true
L["Desaturate the primary icon when you should wait before using the ability."] = true
L["If enabled, small indicators for target-swapping, aura-cancellation, etc. may appear on your primary icon."] = true
L["If enabled, these indicators will appear on queued icons as well as the primary icon, when appropriate."] = true
L["Appearance"] = true
L["%s Appearance"] = true
L["Specify the width of indicator icons."] = true
L["Specify the height of indicator icons."] = true
L["Select the zoom percentage for indicator icon textures. (Roughly 30% will trim off the default Blizzard borders.)"] =
    true
L["Keep Aspect Ratio"] = true
L["When enabled, indicator icons will maintain their original aspect ratio when resized."] = true
L["Indicators"] = true
L["Indicators are small icons that can indicate target-swapping or (rarely) cancelling auras."] = true

-- Hekili/Options/Options.lua
L["Healthstone"] = true
L["Null Cooldown"] = true
L["Trinket #1"] = true
L["Trinket #2"] = true
L["Use Items"] = true
L["Minor CDs"] = true
L["Potions"] = true
L["Custom 1"] = true
L["Custom 2"] = true
L["Monochrome"] = true
L["Monochrome, Outline"] = true
L["Monochrome, Thick Outline"] = true
L["None"] = true
L["Outline"] = true
L["Thick Outline"] = true
L["Font"] = true
L["Style"] = true
L["Color"] = true
L["Top Left"] = true
L["Top Right"] = true
L["Bottom Left"] = true
L["Bottom Right"] = true
L["Left Top"] = true
L["Left Bottom"] = true
L["Right Top"] = true
L["Right Bottom"] = true
L["|cFF00FF00Checked|r"] = true
L["|cFFFF0000Unchecked|r"] = true
L["Multiple"] = true
L["Allows editing of multiple displays at once.  Settings displayed are from the Primary display (other display settings are shown in the tooltip).\n\nCertain options are disabled when editing multiple displays."] =
    true
L["|cFF00FF00Primary|r"] = true
L["|cFFFF0000Primary|r"] = true
L["Changes |cFF00FF00will|r be applied to the Primary display."] = true
L["Changes |cFFFF0000will not|r be applied to the Primary display."] = true
L["|cFF00FF00AOE|r"] = true
L["|cFFFF0000AOE|r"] = true
L["Changes |cFF00FF00will|r be applied to the AOE display."] = true
L["Changes |cFFFF0000will not|r be applied to the AOE display."] = true
L[" |cFF00FF00Cooldowns|r"] = true
L[" |cFFFF0000Cooldowns|r"] = true
L["Changes |cFF00FF00will|r be applied to the Cooldowns display."] = true
L["Changes |cFFFF0000will not|r be applied to the Cooldowns display."] = true
L[" |cFF00FF00Defensives|r"] = true
L[" |cFFFF0000Defensives|r"] = true
L["Changes |cFF00FF00will|r be applied to the Defensives display."] = true
L["Changes |cFFFF0000will not|r be applied to the Defensives display."] = true
L[" |cFF00FF00Interrupts|r"] = true
L[" |cFFFF0000Interrupts|r"] = true
L["Changes |cFF00FF00will|r be applied to the Interrupts display."] = true
L["Changes |cFFFF0000will not|r be applied to the Interrupts display."] = true
L["Icons"] = true
L["Includes display position, icon size/shape, etc."] = true
L["If disabled, this display will not appear under any circumstances."] = true
L["Select how this display draws its recommendations.  Each style has its own settings tabs."] = true
L["Apply ElvUI Cooldown Style to Primary Icon"] = true
L["If ElvUI is installed, you can apply the ElvUI cooldown style to your queued icons.\n\nDisabling this setting requires you to reload your UI (|cFFFFD100/reload|r)."] =
    true
L["Sequences"] = true
L["When on, this display runs the priority's sequence and strict_sequence lines. When off, it skips them as if they were not in the priority. Free-form windows work either way.\n\nOn by default for Primary and AOE."] =
    true
L["Icons Shown"] = true
L["Specify the number of recommendations to show.  Each icon shows an additional step forward in time."] = true
L["Forecast Period"] = true
L["Specify the amount of time that the addon can look forward to generate a recommendation.  For example, in a Cooldowns display, if this is set to |cFFFFD10015|r (default), then a cooldown ability could start to appear when it has 15 seconds remaining on its cooldown and its usage conditions are met.\n\nIf set to a very short period of time, recommendations may be prevented due to having no abilities off cooldown with resource requirements and usage conditions met."] =
    true
L["X"] = true
L["Set the horizontal position for this display's primary icon relative to the center of the screen.  Negative values will move the display left; positive values will move it to the right."] =
    true
L["Y"] = true
L["Set the vertical position for this display's primary icon relative to the center of the screen.  Negative values will move the display down; positive values will move it up."] =
    true
L["Display Frame Layer"] = true
L["Strata"] = true
L["Frame Strata determines which graphical layer that this display is drawn on.\n\nThe default layer is |cFFFFD100MEDIUM|r."] =
    true
L["Modern"] = true
L["The game's own truth painted over this display's icons, whatever its style."] = true
L["Experimental. Keeps this display's style and settings, and adds the game's own cooldown swipes, an immediate grey when the game says an ability cannot be used yet, and a gold glow on the next ability when the game lights its proc. Hekili still decides what to show."] =
    true
L["Modern (game truth)"] = true
L["Turn the Modern overlays on for this display. Turn it off to go back to the plain style."] = true
L["Real Cooldown Swipes"] = true
L["Show the game's own cooldown on an icon while it runs, instead of Hekili's estimate."] = true
L["Grey When Not Usable"] = true
L["Grey an icon as soon as the game says the ability cannot be used yet (short of resource, or its proc or condition is not up)."] =
    true
L["Proc Glow"] = true
L["Glow the next ability (and the focus ability) when the game lights its proc. An alternative to the display style's own proc glow: never shown on a greyed icon, and only on the next and focus icons. Turn the style's own glow off when you use this."] =
    true
L["Visibility"] = true
L["Visibility and transparency settings in PvE / PvP."] = true
L["Advanced"] = true
L["If checked, options are provided to fine-tune display visibility and transparency."] = true
L["PvE Alpha"] = true
L["Set the transparency of the display when in PvE environments.  If set to 0, the display will not appear in PvE."] =
    true
L["PvP Alpha"] = true
L["Set the transparency of the display when in PvP environments.  If set to 0, the display will not appear in PvP."] =
    true
L["PvE"] = true
L["If non-zero, this display is shown with the specified level of opacity by default."] = true
L["If non-zero, this display is shown with the specified level of opacity in PvE combat."] = true
L["If non-zero, this display is shown with the specified level of opacity when you have an attackable PvE target."] =
    true
L["Combat w/ Target"] = true
L["If non-zero, this display is shown with the specified level of opacity when you are in combat and have an attackable PvE target."] =
    true
L["Hide When Mounted"] = true
L["If checked, the display will not be visible when you are mounted when out of combat."] = true
L["PvP"] = true
L["If non-zero, this display is shown with the specified level of opacity in PvP combat."] = true
L["If non-zero, this display is shown with the specified level of opacity when you have an attackable PvP target."] =
    true
L["If non-zero, this display is shown with the specified level of opacity when you are in combat and have an attackable PvP target."] =
    true
L["If checked, the display will not be visible when you are mounted unless you are in combat."] = true
L["Displays"] = true
L["Hekili Forever has up to five built-in displays (identified in blue) that can display different kinds of recommendations.  The addon's recommendations are based upon the Priorities that are generally (but not exclusively) based on SimulationCraft profiles so that you can compare your performance to the results of your simulations."] =
    true
L["Notification Panel"] = true
L["The Notification Panel provides brief updates when settings are changed or toggled while in combat."] = true
L["|cFF1EFF00Notification Panel|r"] = true
L["Enter the horizontal position of the notification panel, relative to the center of the screen.  Negative values move the panel left; positive values move the panel right."] =
    true
L["Enter the vertical position of the notification panel, relative to the center of the screen.  Negative values move the panel down; positive values move the panel up."] =
    true
L["Fonts"] = true
L["Changing the font below will modify |cFFFF0000ALL|r text on all displays.\nTo modify one bit of text individually, select the Display (at left) and select the appropriate text."] =
    true
L["Action Bar Glow"] = true
L["Preferences for the glow around your action bar buttons."] = true
L["|cFF1EFF00Action Bar Glow|r"] = true
L["Glows the real buttons on your action bars that cast the first recommendation of a display, and the second recommendation's in another color. It works with the display itself hidden."] =
    true
L["If enabled, the action buttons that cast the followed display's first recommendation glow."] = true
L["Follow Display"] = true
L["The display whose recommendations the glow follows."] = true
L["In Combat Only"] = true
L["If enabled, the buttons glow only while you are in combat."] = true
L["Now Color"] = true
L["The glow on the buttons of the first recommendation."] = true
L["Glow the next recommendation"] = true
L["If enabled, the buttons of the second recommendation glow too, in the next color."] = true
L["Next Color"] = true
L["The glow on the buttons of the second recommendation."] = true
L["Sharing"] = true
L["Share Styles"] = true
L["Your display styles can be shared with other addon users with these export strings.\n\nYou can also import a shared export string here."] =
    true
L["|cFF1EFF00Share Styles|r"] = true
L["Your display options can be shared with other addon users with these export strings.\n\nYou can also import a shared export string here."] =
    true
L["Import"] = true
L["Select a saved Style or paste an import string in the box provided."] = true
L["Import String"] = true
L["Select a Saved Style"] = true
L["Import Style"] = true
L["The Import String provided could not be decompressed.\n"] = true
L["The imported style will create the following display(s):  "] = true
L["The imported style will overwrite the following display(s):  "] = true
L["Apply Changes"] = true
L["Reset"] = true
L["Imported settings were successfully applied!\n\nClick Reset to start over, if needed."] = true
L["Export"] = true
L["Select the display style settings to export, then click Export Styles to generate an export string."] = true
L["Export Style"] = true
L["Style String"] = true
L["You can copy the above string to share your selected display style settings, or use the options below to store these settings (to be retrieved at a later date)."] =
    true
L["Save Style"] = true
L["Style Name"] = true
L["Store Export String"] = true
L["By storing your export string, you can save these display settings and retrieve them later if you make changes to your settings.\n\nThe stored style can be retrieved from any of your characters, even if you are using different profiles."] =
    true
L["There is already a style with the name '%s' -- overwrite it?"] = true
L["Restart"] = true
L["Paste your SimulationCraft action priority list or profile here."] = true
L["The import for '%s' required some automated changes."] = true
L["List '%s' line %d: %s: %s; entry disabled."] = true
L["This profile is missing support for generic trinkets.  It is recommended that every priority includes either:\n - [Use Items], which includes any trinkets not explicitly included in the priority; or\n - [Trinket 1] and [Trinket 2], which will recommend the trinket for the numbered slot."] =
    true
L["No action lists were imported from this profile."] = true
L["Imported %s action lists."] = true
L["Disable %s"] = true
L["If checked, this ability will |cffff0000NEVER|r be recommended by the addon.  This can cause issues for some specializations, if other abilities depend on you using |W%s|w."] =
    true
L["Boss Encounter Only"] = true
L["If checked, the addon will not recommend |W%s|w unless you are in a boss fight (or encounter).  If left unchecked, |W%s|w can be recommended in any type of fight."] =
    true
L["Override Keybind Text"] = true
L["If specified, the addon will show this text in place of the auto-detected keybind text when recommending this ability.  This can be helpful if your keybinds are detected incorrectly or is found on multiple action bars."] =
    true
L["%s\n|cFFFFD100%s|r detected on action page |cFFFFD100%d."] = true
L["\n|cFFFFD100No keybind detected for this ability.|r"] = true
L["Keybindings should be no longer than 20 characters in length."] = true
L["Require Toggle"] = true
L["Specify a required toggle for this action to be used in the addon action list.  When toggled off, abilities are treated as unusable and the addon will pretend they are on cooldown (unless specified otherwise)."] =
    true
L["Default |cffffd100(%s)|r"] = true
L["Minimum Targets"] = true
L["If set above zero, the addon will only allow %s to be recommended, if there are at least this many detected enemies.  All other action list conditions must also be met.\nSet to zero to ignore."] =
    true
L["Maximum Targets"] = true
L["If set above zero, the addon will only allow %s to be recommended if there are this many detected enemies (or fewer).  All other action list conditions must also be met.\nSet to zero to ignore."] =
    true
L["Maximum Applications"] = true
L["If set above zero, this ability will not be recommended when it has been applied to this number of targets (or more). If the aura is refreshable on your current target, this limit is ignored.\n\nSet to zero to ignore this limit."] =
    true
L["Clash"] = true
L["If set above zero, the addon will pretend %s has come off cooldown this much sooner than it actually has.  This can be helpful when an ability is very high priority and you want the addon to prefer it over abilities that are available sooner."] =
    true
L["If checked, this ability will |cffff0000NEVER|r be recommended by the addon.  This can cause issues for some specializations, if other abilities depend on you using %s."] =
    true
L["If checked, the addon will not recommend %s unless you are in a boss fight (or encounter).  If left unchecked, %s can be recommended in any type of fight."] =
    true
L["|cFFFFD100(GLOBAL)|r When Cooldowns Shown Separately, Use Actual Cooldown"] = true
L["If checked |cFFFFD100and|r Cooldowns are Shown Separately |cFFFFD100and|r Cooldowns are enabled, the addon will |cFFFF0000NOT|r pretend your cooldown abilities are fully on cooldown.\n\nThis may help resolve scenarios where abilities become desynchronized due to behavior differences between the Cooldowns display and your other displays.\n\nSee |cFFFFD100Toggles|r > |cFFFFD100Cooldowns|r for the |cFFFFD100Cooldown: Show Separately|r feature."] =
    true
L["%s\n|cFFFFD100No keybind detected for this ability.|r"] = true
L["Keybindings should be no longer than 6 characters in length."] = true
L["Icon Replacement"] = true
L["If specified, the addon will attempt to load this texture instead of the default icon.  This can be a texture ID or a path to a texture file.\n\nLeave blank and press Enter to reset to the default icon."] =
    true
L["If checked, the addon will not recommend %s via [Use Items] unless you are in a boss fight (or encounter).  If left unchecked, %s can be recommended in any type of fight."] =
    true
L["If specified, the addon will show this text in place of the auto-detected keybind text when recommending this ability.  This can be helpful if the addon incorrectly detects your keybindings."] =
    true
L["Default |cffffd100(none)|r"] = true
L["If set above zero, the addon will only allow %s to be recommended via [Use Items] if there are at least this many detected enemies.\nSet to zero to ignore."] =
    true
L["If set above zero, the addon will only allow %s to be recommended via [Use Items] if there are this many detected enemies (or fewer).\nSet to zero to ignore."] =
    true
L["The Cooldown Manager is not available: %s"] = true
L["The Cooldown Manager is not available."] = true
L["On a bar: Hekili reads when it is up, and its stacks from Tracked Buffs and Tracked Bars."] = true
L["Not on a bar: Hekili estimates it. Show it in the game's Cooldown Settings, or let Hekili arrange the Cooldown Manager."] =
    true
L["The Hekili layout is written and your own layout is saved. Reload to switch to it."] = true
L["Checking the Hekili layout after the reload."] = true
L['Hekili arranges the Cooldown Manager: its layout "Hekili" is active and hidden. You can reorder it or add your own entries; keep the auras Hekili reads on Tracked Bars. Your own layout is saved.'] =
    true
L["An aura Hekili reads is not in the Hekili layout yet: update it (a reload)."] = true
L["You switched to another Cooldown Manager layout, so Hekili reads that one. To use the Hekili layout again, open /hekili > Cooldown Manager."] =
    true
L["Hekili stopped managing your Cooldown Manager because its layout was changed or removed in Cooldown Settings. To set it up again, open /hekili > Cooldown Manager."] =
    true
L["Hekili stopped managing your Cooldown Manager because the Hekili layout no longer shows %s on a Tracked Bar. Put it back in Cooldown Settings, or open /hekili > Cooldown Manager and click Update or Restore."] =
    true
L["The Cooldown Manager is turned off, so Hekili has to estimate your auras. Turn it on in the game options for better recommendations."] =
    true
L["The Hekili layout did not take after the reload, so your own layout is still in use. To try again, open /hekili > Cooldown Manager."] =
    true
L["The restore did not take: the Hekili layout is back after the reload. To try again, open /hekili > Cooldown Manager and click Restore."] =
    true
L["Not in combat: try again after combat."] = true
L["No free layout slot (5 of 5 used): delete one in the game's Cooldown Settings, then try again."] = true
L["Turn on the Cooldown Manager in the game options first."] = true
L["The Cooldown Manager offers none of the auras Hekili reads for this priority: nothing to arrange."] = true
L["The layout write did not read back as written. Hekili tried to put back what was there."] = true
L["Nothing to restore."] = true
L["This game client has no Cooldown Manager layout support: nothing was changed."] = true
L["The Cooldown Manager's saved layouts cannot be read: nothing was changed."] = true
L["Reload now to finish the Cooldown Manager layout."] = true
L["Reload now"] = true
L["Later"] = true
L["Your own layout is written back. Reload to finish."] = true
L["Update the Hekili layout"] = true
L["Use the Hekili layout"] = true
L["Let Hekili arrange the Cooldown Manager"] = true
L["Turn on the Cooldown Manager in the game options: it tells Hekili when your buffs and debuffs are up."] = true
L["Activate %s"] = true
L["Recommend for %s from now on. The choice is kept for your current talent tree: a talent swap to another tree activates the specialization chosen for that one (also |cFFFFD100/hekili spec name|r)."] =
    true
L["|cFFFFD100Active|r"] = true
L["Specialization Settings"] = true
L["Core features and specialization options for %s."] = true
L["No recommendations while this specialization is active."] = true
L["Priority"] = true
L["The addon will use the selected package when making its priority recommendations."] = true
L["(none)"] = true
L["Open and view this priority pack and its action lists."] = true
L["Unless otherwise specified in the priority, the selected potion will be recommended."] = true
L["Targeting"] = true
L["Settings related to how enemies are identified and counted."] = true
L["These settings control how targets are counted when generating ability recommendations.\n\nBy default, the number of targets is shown on the bottom-right of the primary icon in the Primary and AOE displays, unless only one target is detected.\n\nYour true in-game target is always counted. \n\n|cFFFF0000WARNING:|r 'Soft' targets from the Action Targeting system are not presently supported.\n\n"] =
    true
L["Your Target"] = true
L["Your actual target is always counted as an enemy, even if you do not have a target.\n\nThis setting cannot be disabled."] =
    true
L["Count Damaged Enemies"] = true
L["If checked, targets you've damaged will be counted as a valid enemy for several seconds, distinguishing them from other enemies that you have not attacked.\n\n%s Auto-enabled when nameplates are disabled\n\n%s Recommended for |cffffd100ranged|r unable to use |cffffd100Pet-Based Target Detection|r"] =
    true
L["Damage Detection"] = true
L["Include Enemies Damaged by Your Pets and Minions"] = true
L["If checked, the addon will count enemies that your pets or minions have hit (or hit you) within the past several seconds.  This may give misleading target counts if your pet/minions are spread out over the battlefield."] =
    true
L["Timeout"] = true
L["Enemies will be counted until they have been ignored/undamaged for this period of time (or they die).\n\nIdeally, this period should reflect enough time that to continue to do AOE/cleave damage to enemies in this period, but not so long that enemies could have wandered out of range."] =
    true
L["Include Enemies With Your DOTs / Debuffs"] = true
L["When checked, enemies that have your debuffs or damage-over-time effects will be counted as targets, regardless of their location on the battlefield.\n\nThis may not be ideal for melee specializations, as enemies may wander away after you've applied your dots/bleeds.  If |cFFFFD100Count Nameplates|r is enabled, enemies that are no longer in range will be filtered.\n\nRecommended for ranged specializations that will DoT multiple enemies and do not rely on the enemy being stacked for AOE damage."] =
    true
L["Filter Off-Screen (Nameplate-less) Enemies"] = true
L["If checked, the damage-based target system will only count enemies that are on screen.  If unchecked, offscreen targets can be included in target counts.\n\n"] =
    true
L["|cFFFF0000Requires Enemy Nameplates|r"] = true
L["|cFF00FF00Requires Enemy Nameplates|r"] = true
L["Count Nameplates Near You"] = true
L["If checked, enemy nameplates within the specified radius of your character will be counted as enemy targets.\n\n%s Recommended for melee specializations using a range of 10 yds or fewer\n\n%s Ranged specializations count enemies in combat out to the radius; target swaps need it."] =
    true
L["Count Targets Near Your Pet"] = true
L["If checked and properly configured, the addon will count targets near your pet as valid targets, when your target is also within range of your pet."] =
    true
L["%s|w|r is on your action bar and will be used for all your %s pets."] = true
L["\n\n|cFFFF0000Requires pet ability on one of your action bars.|r"] = true
L["\n\nEnemy nameplates are |cFF00FF00enabled|r and will be used to detect targets near your pet."] = true
L["\n\n|cFFFF0000Requires enemy nameplates.|r"] = true
L["For pet-based detection to work, you must take an ability from your |cFF00FF00pet's spellbook|r and place it on one of |cFF00FF00your|r action bars.\n\n"] =
    true
L["For %s, %s is recommended due to its range.  It will work for all your pets."] = true
L["\nAlternative(s): "] = true
L["and %s."] = true
L["|cFFFF0000WARNING!|r  Pet-based target detection requires |cFFFFD100enemy nameplates|r to be enabled."] = true
L["\n\n|cFFFF0000WARNING!|r  Pet-based target detection requires |cFFFFD100enemy nameplates|r to be enabled."] = true
L["Nameplate Detection"] = true
L["This feature requires that |cFFFFD100Show Enemy Nameplates|r and |cFFFFD100Show All Nameplates|r are both enabled."] =
    true
L["Show Enemy Nameplates"] = true
L["If checked, enemy nameplates will be displayed and can be used to count enemy targets."] = true
L["Show All Nameplates"] = true
L["If checked, all enemy nameplates (rather than just your target) will be displayed and can be used to count enemy targets."] =
    true
L["Enemy Range Radius"] = true
L["If |cFFFFD100Count Nameplates|r is enabled, enemies within this range will be included in target counts. Beyond 10 yards, only enemies in combat are counted.\n\nThis setting is only available if |cFFFFD100Show Enemy Nameplates|r and |cFFFFD100Show All Nameplates|r are both enabled."] =
    true
L["Allow Target Swaps |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t"] = true
L["When target swapping is enabled, an icon (|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t) may be shown when you should use an ability on a different target.\n\nThis works well for some specs that simply want to apply a debuff to another target, but can be less-effective for specializations that are concerned with maintaining dots/debuffs based on their durations.\n\nThis feature is targeted for improvement in a future update."] =
    true
L["Secondary Targets"] = true
L["Filter by Time-to-Die"] = true
L["When |cffffd100Recommend Target Swaps|r is checked, this value determines which targets are counted for target swapping purposes.  If set to 5, target swapping will not be recommended if no other target will live 5 seconds or longer.  This can be beneficial to avoid applying damage-over-time effects to a target that will die too quickly to be damaged by them.\n\nSet to 0 to count all detected targets."] =
    true
L["Minimum Targets for Dedicated AOE Recommendations"] = true
L['When the AOE display is shown (or AOE mode is active), its recommendations will assume that there are at least this many targets available. \n\nThis can be useful with the Dual display mode to guarantee your AOE priority is shown if it doesn\'t normally change until, for example, 5 targets. \n\nUsing a setting of 5 would make sure the right priority is followed for "AOE" mode. Different values may be optimal different specializations and builds.'] =
    true
L["Performance"] = true
L["Frame Budget"] = true
L["This setting determines how much time can be used to calculate recommendations."] = true
L["\nThis setting determines how much time can be used to generate recommendations.\n\n|cFFFFD100• Higher values|r allow recommendations to |cFF00FF00update more quickly|r but may risk lowering your frame rate, especially when other addons are working at the same time.\n|cFFFFD100• Lower values|r mean recommendations may update more slowly but may |cFF00FF00preserve your frame rate|r.\n\nAdjust this budget to balance |cFF00FF00smooth gameplay|r and |cFF00FF00responsive recommendations|r. Use the highest value that feels smooth on your system without your screen freezing or stuttering.\n\n|cFF00B4FFDefault (recommended)|r: |cFFFFD10070%|r\n\n"] =
    true
L["At |cFFFFD700%.1f FPS|r, a budget of |cFFFFD700%s%%|r allows up to |cFFFFD700%.2f ms|r of frame time per update. Recommendations that take longer to calculate will be delayed by at least 1 frame."] =
    true
L["Forecast"] = true
L["Forecast window (s)"] = true
L["How far ahead the recommendations look for the next affordable action. A resource paid by swings can take longer to arrive than one that regenerates steadily; raise it if the queue sits empty while that resource builds."] =
    true
L["\nThis setting determines how far ahead the Primary and AOE recommendations look for the next affordable action, and how far the resource forecast runs.\n\n|cFFFFD100• Higher values|r show the next action while a resource paid by swings is still building, so the queue |cFF00FF00stays filled at the pull|r, at a small cost per recommendation that grows with the window.\n|cFFFFD100• Lower values|r |cFF00FF00cost less|r and suit a resource that regenerates steadily.\n\nThe other displays (Cooldowns, Defensives, Interrupts) keep their own |cFFFFD100Forecast Period|r in their display settings.\n\n|cFF00B4FFDefault|r: |cFFFFD10015 s|r\n\n"] =
    true
L["A separate Cooldowns, Defensives or Interrupts display with a longer Forecast Period makes the resource forecast run that far."] =
    true
L["Current window: |cFF00FF00%s s|r"] = true
L["%s Preferences"] = true
L["No priorities on Forever for %s: Hekili Forever recommends nothing while this specialization is active."] = true
L["Priorities"] = true
L["Priorities (or action packs) are bundles of action lists used to make recommendations for each specialization."] =
    true
L["Priorities (or action packs) are bundles of action lists used to make recommendations for each specialization.  They can be customized and shared.  |cFFFF0000Imported SimulationCraft priorities often require some translation before they will work with this addon.  No support is offered for customized or imported priorities.|r"] =
    true
L["Create a New Priority"] = true
L["Priority Name"] = true
L["Enter a new, unique name for this package.  Only alphanumeric characters, spaces, underscores, and apostrophes are allowed."] =
    true
L["Please specify a unique pack name."] = true
L["UseItems is a reserved name."] = true
L["Don't get smart, missy."] = true
L["Only alphanumeric characters, spaces, underscores, and apostrophes are allowed in pack names."] = true
L["Specialization"] = true
L["Create New Pack"] = true
L["Import / Export"] = true
L["Priorities can be Imported or Exported using encoded strings."] = true
L["|cFF1EFF00Import / Export|r"] = true
L["|cFFFF0000No support is offered for custom or imported priorities from elsewhere.|r\n\n|cFF00CCFFThe default priorities included within the addon are kept up to date, are compatible with your character, and do not require additional changes.|r\n\nPaste a Priority import string in the box below to begin."] =
    true
L["Import Priority"] = true
L["Pack Name"] = true
L["Pack Date"] = true
L["Pack Specialization"] = true
L["No Specialization Set"] = true
L["The imported Priority has no lists included."] = true
L["The imported Priority has one action list:  %s."] = true
L["The imported Priority has two action lists:  %s and %s."] = true
L["The imported Priority has the following lists included:  "] = true
L["%s, and %s."] = true
L['You already have a "%s" Priority.\nOverwrite it?'] = true
L['Create a new Priority named "%s" from the imported data?'] = true
L["Select a Priority pack to export."] = true
L["Priority Export String"] = true
L["Press CTRL+A to select, then CTRL+C to copy."] = true
L["Summary"] = true
L["This is a default priority package.  It will be automatically updated when the addon is updated.  If you want to customize this priority, make a copy by clicking |TInterface\\Addons\\Hekili\\Textures\\WhiteCopy:0|t.|r"] =
    true
L["Active"] = true
L["If checked, the addon's recommendations for this specialization are based on this priority package."] = true
L["Only alphanumeric characters, spaces, parentheses, underscores, and apostrophes are allowed in pack names."] = true
L["Copy Priority"] = true
L["Create a copy of this priority pack?"] = true
L["Reload Priority"] = true
L["Reload this priority pack from defaults?"] = true
L["Delete Priority"] = true
L["Delete this priority package?"] = true
L["Source"] = true
L["If this Priority was generated with a SimulationCraft profile, the profile can be stored or retrieved here.  The profile can also be re-imported or overwritten with a newer profile."] =
    true
L["If the Priority is based on a SimulationCraft profile or a popular guide, it is a good idea to provide a link to the source (especially before sharing)."] =
    true
L["Author"] = true
L["The author field is automatically filled out when creating a new Priority.  You can update it here."] = true
L["Last Updated"] = true
L["This date is automatically updated when any changes are made to the action lists for this Priority."] = true
L["Priority (SimulationCraft Action Priority List)"] = true
L["If this pack's action lists were imported from a SimulationCraft profile, the profile is included here."] = true
L["Changes will not be applied until Import is clicked."] = true
L["|cFFFF0000You do not need to import a SimulationCraft profile to use this addon. No support is offered for custom or imported priorities from elsewhere.|r\n\n|cFF00CCFFThe default priorities included within the addon are kept up to date, are compatible with your character, and do not require additional changes.|r\n\n"] =
    true
L["%sImport"] = true
L["Clear existing action list(s) and load the priority above."] = true
L["You must be in the |T%d:0|t |cFFFFD100%s|r specialization to import this priority."] = true
L["\n|cFF00CCFFBefore trying to import a profile, please consider the following:|r\n\n |cFFFFD100•|r SimulationCraft action lists tend not to change significantly for individual characters.  The profiles are written to include conditions that work for all gear, talent, and other factors combined.\n\n |cFFFFD100•|r Most SimulationCraft action lists require some additional customization to work with the addon.  For example, |cFFFFD100target_if|r works, but very little can be detected on enemies you are not targeting; with |cFFFFD100min:|r or |cFFFFD100max:|r it has no effect, because Hekili cannot compare enemies.\n\n |cFFFFD100•|r Some SimulationCraft action profiles are revised for the addon to be more efficient and use less processing time.\n\n |cFFFFD100•|r This feature has been left in for tinkerers and advanced users.\n\n"] =
    true
L["Import Log"] = true
L["Action Lists"] = true
L["Action Lists are used to determine which abilities should be used at what time."] = true
L["Action List"] = true
L["Select the action list to view or modify."] = true
L["Create a New Action List"] = true
L["Delete this Action List"] = true
L["Delete this action list?"] = true
L["Entry"] = true
L["Select the entry to modify in this action list.\n\nEntries in red are disabled, have no action set, have a conditional error, or use actions that are disabled/toggled off."] =
    true
L["Unassigned"] = true
L["reset |cff00ccff%s|r"] = true
L["unassigned"] = true
L["|cff00ccff%s|r default = |cffffd100%s|r"] = true
L["set |cff00ccff%s|r = |cffffd100%s|r"] = true
L["nothing"] = true
L["%s, if |cffffd100%s|r"] = true
L["|cff00ccff(not set)|r"] = true
L["|cff00ccff(not found)|r"] = true
L["Delete this entry?"] = true
L["If disabled, this entry will not be shown even if its criteria are met."] = true
L["Action"] = true
L["Select the action that will be recommended when this entry's criteria are met."] = true
L["Specify the buff to remove."] = true
L["Specify the rotation window to open or close."] = true
L["Specify the action to cancel; the result is that the addon will allow the channel to be removed immediately."] = true
L["When checked, this entry waits until the player has enough energy for the ability's full bonus from extra energy."] =
    true
L["Captions are |cFFFF0000very|r short descriptions that can appear on the icon of a recommended ability.\n\nThis can be useful for understanding why an ability was recommended at a particular time.\n\nRequires Captions to be enabled on each display."] =
    true
L["Text shown on the recommendation while the Label Condition (if any) holds, e.g. a downranking note."] = true
L["If entered, the Label shows only while this is true."] = true
L["A texture file ID or path to show on the recommendation in place of the ability's icon while the Icon Condition (if any) holds. A path is resolved when the list loads; a bare file ID is not checked."] =
    true
L["Not a texture file; this line's icon is not overridden."] = true
L["If entered, the Icon shows only while this is true."] = true
L["Condition"] = true
L["This allows you to provide text that explains this entry, which will show when you Pause and mouseover the ability to see why this entry was recommended."] =
    true
L["Specify a name for this variable.  Variables must be lowercase with no spaces or symbols aside from the underscore."] =
    true
L["Variables must be at least 3 characters in length."] = true
L["Invalid characters entered.  Try again."] = true
L["Set Default Value"] = true
L["Not Set"] = true
L["Pool for Next Entry (%s)"] = true
L["If checked, the addon will pool resources until the next entry has enough resources to use."] = true
L["Pooling Time"] = true
L["Kept with the line and in exports, but it has no effect here: the entries below this one wait while its conditions are true, and are shown from the time they stop being true."] =
    true
L["Specify the amount of extra resources to pool in addition to what is needed for the next entry."] = true
L["Specify Conditions that must be met for this action to be recommended or used in generating recommendations."] = true
L["Provide the value to store (or calculate) when this variable is invoked.\n\nIf Conditions are provided, this value is set when Conditions are met."] =
    true
L["Provide the value to store (or calculate) if Conditions are not met."] = true
L["Display"] = true
L["Show Unused Modifiers (if applicable)"] = true
L["If checked, additional modifiers that are not currently used by this entry."] = true
L["If checked, the addon will check each available target and show whether to switch targets."] = true
L["If cycle targets is checked, the addon will check up to the specified number of targets."] = true
L["If checked, this entry can only be recommended when your character movement matches the setting."] = true
L["If set, this entry can only be recommended when your movement matches the setting."] = true
L["If checked, this entry can be checked even if the global cooldown (GCD) is active."] = true
L["If checked, this entry can be checked even if you are already casting or channeling."] = true
L["If checked, this entry can only be used if you are channeling another spell."] = true
L["Timeline style: 0 is off; a tier (1 highest) makes this entry a focus candidate. When it is predicted within the focus horizon it takes the Now circle; the lowest tier wins, then the soonest."] =
    true
L["If set, this entry cannot be recommended unless this time has passed since the last time the ability was used."] =
    true
L["If checked, the Conditions (above) must be met immediately for this action to be recommended or used."] = true
L["If entered, these Immediate Criteria must be met before the Conditions above will be tested."] = true
L["List Name"] = true
L["Action list names should be at least 2 characters in length."] = true
L["There is already an action list by that name."] = true
L["Only alphanumeric characters and underscores can be used in list names."] = true
L["Add List"] = true
L["Cancel"] = true
L["Create New Entry"] = true
L["|cff777777<No message provided>|r"] = true
L["|cffa0a0ffAutomatic Stress Test:|r "] = true
L["|cffff0000WARNING:|r There are unresolved Warnings related to this priority. Please review before exporting."] = true
L["|cffffff00NOTICE:|r There are unresolved Warnings since reloading the UI. These may not be related to this priority."] =
    true
L["|cff00ff00No warnings or errors detected!|r\n"] = true
L["Stress Test Results"] = true
L["Toggles"] = true
L["Toggles are keybindings that can be used to control which abilities may be recommended and where they are displayed."] =
    true
L["Damage Cooldowns"] = true
L["Toggle Major and Minor Cooldowns to ensure they are recommended at ideal times."] = true
L["Major Cooldowns"] = true
L["Set a key to toggle recommendations of Major Cooldowns on or off."] = true
L["Enable Major Cooldowns"] = true
L["If checked, abilities and items that require the |cFFFFD100Major Cooldowns|r toggle can be recommended.\n\nThis toggle generally applies to major damage abilities with cooldowns of 60 seconds or greater.\n\nAbilities may be added/removed from this toggle in |cFFFFD100Abilities|r and/or |cFFFFD100Gear and Items|r sections."] =
    true
L["Show in Separate %s Cooldowns Display"] = true
L["If checked, abilities controlled by this toggle will be shown separately in your |W%s |cFFFFD100Major Cooldowns|r|w display when the toggle is enabled.\n\nThis is an experimental feature and may not work well for some specializations."] =
    true
L["Active During %s"] = true
L["If checked, when any %s effect is active, the |cFFFFD100Major Cooldowns|r toggle will be treated as enabled, even if unchecked."] =
    true
L["If checked, when %s is active, the |cFFFFD100Major Cooldowns|r toggle will be treated as enabled, even if unchecked."] =
    true
L["Minor Cooldowns"] = true
L["Set a key to toggle recommendations of Minor Cooldowns on or off."] = true
L["Enable Minor Cooldowns"] = true
L["If checked, abilities that require the |cFFFFD100Minor Cooldowns|r toggle can be recommended.\n\nThis toggle generally applies to damage-boosting abilities with a cooldown of 30 to 60 seconds, or abilities that you may want to control separately from your major cooldowns.\n\nAbilities may be added/removed from this toggle in |cFFFFD100Abilities|r and/or |cFFFFD100Gear and Items|r sections."] =
    true
L["Auto-Enable when |cFFFFD100Major Cooldowns|r Active"] = true
L["If checked, when |cFFFFD100Major Cooldowns|r are enabled (or auto-enabled), your |cFFFFD100Minor Cooldowns|r may be recommended even if the toggle itself is not checked."] =
    true
L["Set a key to toggle recommendations of Potions on or off."] = true
L["Enable Potions"] = true
L["If checked, abilities that require the |cFFFFD100Potions|r toggle can be recommended."] = true
L["If checked, when |cFFFFD100Major Cooldowns|r are enabled (or auto-enabled), your |cFFFFD100Potions|r may be recommended even if the toggle itself is not checked."] =
    true
L["Toggle whether priorities that move to reach the next ability show it out of range."] = true
L["Set a key to toggle Movement on or off."] = true
L["Enable Movement"] = true
L["If checked, a priority that moves to reach its next ability shows that ability while you are out of range, tinted as out of range. If unchecked, the ability is hidden until you are in range."] =
    true
L["Interrupts and Defensives"] = true
L["Toggle Interrupts (and other utility) and Defensives as needed."] = true
L["Set a key to toggle recommendations of Interrupts (or utility abilities) on or off."] = true
L["Enable Interrupts"] = true
L["If checked, abilities that require the |cFFFFD100Interrupts|r toggle can be recommended"] = true
L["Show in Separate %s Interrupts Display"] = true
L["If checked, abilities that require the |cFFFFD100Interrupts|r toggle will be shown separately in your %s Interrupts display."] =
    true
L["Interrupt Timing"] = true
L["By default, interrupts are recommended when an enemy's cast has 0.25 seconds (or less) remaining.\n\nIf set to 2, an interrupt could be recommended when the cast has less than 2 seconds remaining.\n\nAn interrupt that triggers the global cooldown is recommended earlier, once your usual global cooldown plus this time remain."] =
    true
L["Set a key to toggle recommendations of Defensives on or off.\n\nThis toggle applies primarily to Tank specializations."] =
    true
L["Enable Defensives"] = true
L["If checked, abilities that require the |cFFFFD100Defensives|r toggle can be recommended.\n\nThis toggle applies primarily to Tank specializations."] =
    true
L["Show in Separate %s Defensives Display"] = true
L["If checked, defensive/mitigation abilities will be shown separately in your |W%s |cFFFFD100Defensives|r|w display.\n\nThis toggle applies primarily to Tank specializations."] =
    true
L["Display Control"] = true
L["Cycle through your preferred Display Modes using the keybinding you select."] = true
L["Display Mode"] = true
L["Pressing this binding will cycle your Display Mode through the options checked below."] = true
L["Select Display Mode"] = true
L["Select your Display Mode."] = true
L["Automatic"] = true
L["Single-Target"] = true
L["AOE (Multi-Target)"] = true
L["Fixed Dual Display"] = true
L["Reactive Dual Display"] = true
L["Select the |cFFFFD100Display Modes|r that you wish to use.  Each time you press your |cFFFFD100Display Mode|r keybinding, the addon will switch to the next checked mode."] =
    true
L["(Default)"] = true
L["If checked, the Display Mode toggle can select Automatic mode.\n\nThe Primary display shows recommendations based upon the detected number of enemies (based on your specialization's options)."] =
    true
L["%s Uses Primary Display\n%s Recommendations based on Targets Detected"] = true
L["If checked, the Display Mode toggle can select Single-Target mode.\n\nThe Primary display shows recommendations as though you have one target (even if more targets are detected)."] =
    true
L["%s Uses Primary Display\n%s Recommendations based on 1 Target\n%s Useful when Focusing Damage on a High-Priority Enemy"] =
    true
L["If checked, the Display Mode toggle can select AOE mode.\n\nThe Primary display shows recommendations as though you have at least |cFFFFD100%d|r targets (even if fewer are detected).\n\nThe number of targets is set in your specialization's options."] =
    true
L["%s Uses Primary Display\n%s Recommendations based on at least |cFFFFD100%d|r Targets\n"] = true
L["Dual"] = true
L["If checked, the Display Mode toggle can select Dual mode.\n\nThe Primary display shows single-target recommendations and the AOE display shows recommendations for |cFFFFD100%d|r or more targets (even if fewer are detected).\n\nThe number of AOE targets is set in your specialization's options."] =
    true
L["%s Uses Two Displays: Primary and AOE\n%s Primary Display's Recommendations based on 1 Target\n%s AOE Display's Recommendations based on at least |cFFFFD100%d|r Targets\n%s Useful for Ranged Specializations using Damage-Based Target Detection\n"] =
    true
L["If checked, the Display Mode toggle can select Reactive mode.\n\nThe Primary display shows single-target recommendations, while the AOE display remains hidden until/unless |cFFFFD100%d|r or more targets are detected."] =
    true
L["%s Uses Two Displays: Primary and AOE\n%s Primary Display's Recommendations based on 1 Target\n%s AOE Display Shown when |cFFFFD100%d|r+ Targets Detected"] =
    true
L["Troubleshooting"] = true
L["These keybindings help provide critical information when troubleshooting or reporting issues."] = true
L["Unpause"] = true
L["Pause"] = true
L["Set a key to pause processing of your action lists. Your current display(s) will freeze, and you can mouseover each icon to see information about the displayed action.\n\nThis will also create a Snapshot that can be used for troubleshooting and error reporting."] =
    true
L["Snapshot"] = true
L["Set a key to make a snapshot (without pausing) that can be viewed on the Snapshots tab.  This can be useful information for testing and debugging."] =
    true
L["Custom Toggles"] = true
L["These toggles allow for the creation of custom keybindings to control specific abilities."] = true
L["Custom #1"] = true
L["Set a key to toggle your first custom set."] = true
L["Enable Custom #1"] = true
L["If checked, abilities linked to Custom #1 can be recommended."] = true
L["Custom #1 Name"] = true
L["Specify a descriptive name for this custom toggle."] = true
L["Custom #2"] = true
L["Set a key to toggle your second custom set."] = true
L["Enable Custom #2"] = true
L["If checked, abilities linked to Custom #2 can be recommended."] = true
L["Custom #2 Name"] = true
L["Skeleton"] = true
L["A rough skeleton of your current spec, for development purposes only."] = true
L["Generate Skeleton"] = true
L["Warnings"] = true
L["Warning Identifier"] = true
L["Warning Information"] = true
L["General"] = true
L["Welcome to Hekili Forever; includes general information and essential links."] = true
L["Enables or disables the addon."] = true
L["Hide Minimap Icon"] = true
L["If checked, the minimap icon will be hidden."] = true
L["Monitor Performance"] = true
L["If checked, the addon will track processing time and volume of events."] = true
L["|cFF00CCFFHekili Forever|r is a fork of the original |cFFFFD100Hekili|r project, made with the explicit permission of its original author. It is based on the original work by Hekili and its maintainers, modified for WoW Forever by defzach from October 2026, and it is |cffff0000not|r the original project: please report problems on the Hekili Forever GitHub page below, never to the original Hekili authors.\n\nHekili Forever is free software under the GNU General Public License version 3 or (at your option) any later version; the full text is in the LICENSE file in the addon folder.\n\nSee the |cFFFFD100Snapshots (Troubleshooting)|r section for how to report a bug.\n\n"] =
    true
L["Find Hekili Forever updates on GitHub."] = true
L["Find Hekili Forever updates on CurseForge."] = true
L["Report Issue"] = true
L["APL Reference"] = true
L["Getting Started"] = true
L["This section serves as a quick tutorial and explanation of the addon."] = true
L["Welcome to Hekili Forever\n"] = true
L["This section is a quick overview of the addon basics. At the end, you will also find answers to a few of the most common questions we get on GitHub. \n\n|cFF00CCFFTaking a couple minutes to read it is highly encouraged to improve your experience!|r\n\n"] =
    true
L["How To Use Toggles"] = true
L["The addon has several |cFFFFD100Toggles|r available that help you control the type of recommendations you receive while in combat, which can be toggled via hotkeys.  See the |cFFFFD100Toggles|r section for specifics.\n\n|cFFFFD100Damage Cooldowns|r:  Your major DPS cooldowns are assigned to the |cFF00CCFFCooldowns|r toggle.  This allows you to enable/disable these abilities in combat by using a keybind, which can prevent the addon from recommending your important cooldowns in some undesireable scenarios such as: \n• At the end of a dungeon pack\n• During a raid boss invulnerability phase, or right before a bonus damage phase\n\nYou can add/remove abilities from these toggles in the |cFFFFD100Abilities|r or |cFFFFD100Gear and Items|r sections. \n\n|cFF00CCFFLearning to use the Cooldowns toggle while playing can greatly increase your dps!|r\n\n"] =
    true
L["Setting up your displays"] = true
L["|cFFFFD100Displays|r are where Hekili Forever shows you the recommended spells and items to cast, with the |cFF00CCFFPrimary|r display being your DPS priority. When this options window is open, all displays are visible.\n\n|cFFFFD100Displays|r can be moved by:\n• Clicking and Dragging them\n  - You can move this window out of the way by clicking the |cFFFFD100Hekili Forever %s |rtitle at the very top and dragging it out of the way.\n  - Or, you can type |cFFFFD100/hek move|r to allow displays to be moved, but without opening the options. Type it again to lock the displays.\n• Setting precise X/Y positioning in the |cFFFFD100Displays|r section, on each display's |cFFFFD100Icon|r tab.\n\nBy default, the addon uses |cFFFFD100Automatic|r Mode, which decides whether to do a |cFF00CCFFSingle-Target|r or |cFF00CCFFAoE (Multi-Target)|r rotation based on the number of targets detected. You can enable other types of displays in the |cFFFFD100Toggles|r > |cFFFFD100Display Control|r section. There are also other types of displays you can use, with options to display them separately from your |cFF00CCFFPrimary|r display.\n\nAdditional Displays:\n• |cFF00CCFFCooldowns|r\n• |cFF00CCFFInterrupts|r\n• |cFF00CCFFDefensives|r\n\n"] =
    true
L["Common questions and problems"] = true
L["Top 3 questions/problems\n\n1. My keybinds aren't showing up right\n- |cFF00CCFFThis can happen with macros or stealth bars sometimes. You can manually tell the addon what keybind to use in the|r |cFFFFD100Abilities|r |cFF00CCFFsection. Find the spell from the dropdown and use the|r |cFFFFD100Override Keybind|r |cFF00CCFFbox. Same can be done with trinkets under|r |cFFFFD100Gear and Items|r.\n\n2. I don't recognize this spell! What is it?\n- |cFF00CCFFIt's probably a trinket. You can press |cFFFFD100alt-shift-p|r to pause the addon and hover over the icon to see what it is!|r\n\n3. How do I disable a certain ability or trinket?\n- |cFF00CCFFHead over to |cFFFFD100Abilities|r or |cFFFFD100Gear and Items|r, find it in the dropdown list, and disable it.\n\n|r\nI made it to the bottom but I still have an issue!\n- |cFF00CCFFHead on over to|r |cFFFFD100Snapshots (Troubleshooting)|r |cFF00CCFFfor more detailed instructions."] =
    true
L["Abilities"] = true
L["Edit specific abilities, such as disabling, assigning to a toggle, overriding the keybind text or icon and more."] =
    true
L["These options apply to your selected specialization."] = true
L["Gear and Items"] = true
L["Edit specific items, such as disabling, assigning to a toggle, overriding the keybind text and more."] = true
L["Disable Gear and Items"] = true
L["If checked, no equipped trinkets, weapons, or armor with |cFF00FF00Use:|r effects will be recommended for |cFFFFD100%s|r, regardless of any other options selected below."] =
    true
L["this specialization"] = true
L["Cooldown Manager"] = true
L["Hekili reads the Cooldown Manager to see when your buffs and debuffs are up. Turn a switch off and Hekili ignores that aura's items there. |cffffd100Gold|r: on a bar. |cff808080Grey|r: not on a bar; its switch applies when you add it."] =
    true
L["Hekili tracks your buffs, debuffs and their stacks through the Cooldown Manager. Let Hekili set it up for you for more accurate recommendations; allowing Hekili to manage your cooldown manager will hide its icons, and you can switch back any time."] =
    true
L['Adds a layout "Hekili" that shows every aura Hekili reads, and hides the Cooldown Manager\'s icons and bars. Your own layout is saved first.'] =
    true
L['Let Hekili arrange the Cooldown Manager?\n\nA new layout "Hekili" (1 of your 5 layout slots) shows every aura Hekili reads. The Cooldown Manager\'s icons and bars become invisible. Your current layout is saved first: Restore puts it back exactly. A reload is needed to finish. Not available in combat.'] =
    true
L["Undo"] = true
L["Restore my Cooldown Manager"] = true
L["Puts your own Cooldown Manager layout back: exactly as it was when nothing else changed, else only the Hekili layout is removed."] =
    true
L["Changes apply after combat."] = true
L["Snapshots (Troubleshooting)"] = true
L["Learn how to report an issue with the addon, such as incorrect recommendations or bugs."] = true
L["Snapshots"] = true
L["Select a Snapshot"] = true
L["Select a Snapshot to export."] = true
L["No snapshots have been generated."] = true
L["Take Screenshot"] = true
L["If checked, the addon will take a screenshot when you manually create a snapshot.\n\nSubmitting both with your issue tickets will provide useful information for investigation purposes."] =
    true
L["What is a snapshot?"] = true
L["Snapshots are logs of the addon's decision-making process for a set of recommendations.  If you have questions about -- or disagree with -- the addon's recommendations, reviewing a snapshot can help identify what factors led to the specific recommendations that you saw.\n\nSnapshots only capture a specific point in time, and explain the current recommendation as well as all future recommendations based on icons shown. So if you show 3 icons in the addon, the snapshot will explain the current recommendation and the next 2.\n\nYou can also freeze the addon's recommendations using the |cffffd100Pause|r binding ( |cffffd100%s|r ).  Doing so will freeze the addon's recommendations, allowing you to mouseover the display and see which conditions were met to display those recommendations.  Press Pause again to unfreeze the addon.\n\n"] =
    true
L["NOT BOUND"] = true
L["How do I get one?"] = true
L["|cFFFFD100When should I do it|r\nYou should generate the snapshot when the issue is actively happening. If you look at the recommendations and think \"this seems wrong\", that's when you should do it. Most of the time, issues can be recreated on an enemy in the open world.\n\nFor example, if the issue usually happens 20 seconds into your rotation, then an out-of-combat prepull snapshot isn't going to help the Dev or other community members diagnose and fix the issue.\n\n|cFFFFD100How do I do it|r\nYou can generate a snapshot one of 2 ways:\n• Pressing the snapshot keybind: |cffffd100%s|r\n• Pressing the pause keybind: |cffffd100%s|r\n\n|cFFFFD100Okay I made one, where is it?|r\nThe snapshot can be retrieved by picking it from dropdown list near the top of this window, then copying it from the textbox that appears. Be sure to press |cFFFFD100Ctrl + A|r before copying it so that you get the entire thing. It should be very, very long."] =
    true
L["How to Submit"] = true
L["With the Snapshot Data copied to your clipboard, navigate to Pastebin."] = true
L["Paste the Snapshot Data in the large textbox ( |cFFFFD100CTRL+V|r ), then click |cFFFFD100Create New Paste|r.\n\nCopy the link address from your browser and provide it in a GitHub issue report on the Hekili Forever page."] =
    true
L["GitHub Issues"] = true
L["Snapshot Data"] = true
L["Click here and press CTRL+A, CTRL+C to copy the snapshot.\n\nPaste in a text editor to review or upload to Pastebin to support an issue ticket."] =
    true
L["|cFF00CCFFClick the textbox above and press |cFFFFD100CTRL+A|r to select ALL text and |cFFFFD100CTRL+C|r to copy it to the clipboard.\n\nWhen pasted to a text file or Pastebin.org, the snapshot should be hundreds or thousands of lines long."] =
    true
L["Unable to decode."] = true
L["Unable to decompress decoded string."] = true
L["Unable to deserialized decompressed string: %s"] = true
L["Unable to restore Priority from the provided string."] = true
L["This preset is for another specialization."] = true
L["Attempted to serialize an invalid display (%s)"] = true
L["No displays selected to export."] = true
L["Unable to restore Style from the provided string."] = true
L["Line %s: Converted '%s' to '%s' (%sx)."] = true
L["Line %s: Converted '%s' to '%s'."] = true
L["Line %s: Converted operations in '%s' to '%s'."] = true
L["Line %s: Unclosed '(' in '%s'; split at every comma."] = true
L["Line %s: Unsupported action '%s'."] = true
L["Line %s: Unknown window '%s'; entry disabled."] = true
L["Line %s: focus=%s is not a tier (a whole number, 1 highest); ignored."] = true
L["Line %s: Hekili cannot compare enemies, so an entry with this target_if is for your current target: %s"] = true
L["Line %s: Unsupported use_item action [ %s]; entry disabled."] = true
L["Line %s: Unable to convert wait_for_cooldown,name=X to wait,sec=cooldown.X.remains; entry disabled."] = true
L["Line %s: Removed unnecessary expel_harm cooldown check from action entry for jab (%sx)."] = true
L["Line %s: Removed unnecessary energy cap check from action entry for fists_of_fury (%sx)."] = true
L["Line %s: sequence member '%s' is not an ability; entry disabled."] = true
L["Line %s: a sequence needs at least one member; entry disabled."] = true
L["The following auras were used in the action list but were not found in the addon database:"] = true
L["UNPAUSED"] = true
L["PAUSED"] = true
L["Fixed Dual"] = true
L["Reactive Dual"] = true
L["SetMode failed:  '%s' is not a valid mode.\nTry |cFFFFD100automatic|r, |cFFFFD100single|r, |cFFFFD100aoe|r, |cFFFFD100dual|r, or |cFFFFD100reactive|r."] =
    true
L["Mode: %s"] = true
L["%s mode activated."] = true
L["Invalid state specified. Use 'on' or 'off'."] = true
L["ON"] = true
L["OFF"] = true
L["%s |cFF00FF00ENABLED|r."] = true
L["%s |cFFFF0000DISABLED|r."] = true

-- Hekili/Engine/Content.lua
L["could not load %s (%s)"] = true
L["could not read your class at load; /reload"] = true
L["no Forever pack for %s; install %s"] = true
L["%s is for content API %s, this Hekili Forever for %s; update the older one"] = true
L["a content load check failed, so that content may be incomplete: %s"] = true
L["the condition editor's help for a name was left out: %s"] = true

-- Hekili/UI/UI.lua
L["Notifications"] = true
L["Hekili: Notifications"] = true
L["Left-click and hold to move."] = true
L["Right-click to open Notification panel settings."] = true
L["Hekili: %s"] = true
L["Right-click to open %s display settings."] = true
L["This display is not currently active."] = true
L["Enable"] = true
L["Auto"] = true
L["Single"] = true
L["Reactive"] = true
L["|TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t Recommend Target Swaps"] = true
L["If checked, the |TInterface\\Addons\\Hekili\\Textures\\Cycle:0|t indicator may be displayed which means you should use the ability on a different target."] =
    true
L["Recommend Target Swaps: %s"] = true
L[" |cFF00FF00ENABLED|r."] = true
L[" |cFFFF0000DISABLED|r."] = true
L["|T967533:0|t Preferred Potion"] = true
L["Select the potion you would like to use when the |cFFFFD100Potions|r toggle is enabled."] = true
L["|c%s%s|r %sCD|r %sInt|r %sDef|r"] = true
L["ST"] = true
L["React"] = true
L["|c%s%s|r %sCD|r %smCD|r %sInt|r"] = true
L["|cFFFFFFFFLeft-click to make quick adjustments.|r"] = true
L["|cFFFFFFFFRight-click to open the options interface.|r"] = true
L["Display %s: unknown style '%s', drawn as classic."] = true
L["Hook Criteria"] = true
L["Time Script"] = true
L["Action Criteria"] = true

-- Hekili/UI/Styles.lua
L["Display style '%s' targets style API %s, this Hekili Forever has %d; not registered."] = true
L["Display style '%s' not registered: the name is a core display setting."] = true

-- Hekili/Integrations/Buttons.lua
L["Button provider '%s' targets button API %s, this Hekili Forever has %d; not registered."] = true
L["Button provider '%s' not registered: another provider has that name."] = true

-- Hekili/UI/Styles/Classic.lua
L["Classic"] = true
L["If your primary or queued icons are not square, checking this option will prevent the icon textures from being stretched and distorted, trimming some of the texture instead."] =
    true
L["Border Inside"] = true
L["If enabled, when borders are enabled, the button's border will fit inside the button (instead of around it)."] = true
L["Extend Spiral"] = true
L["If checked, the primary icon's cooldown spiral will continue until the ability should be used."] = true
L["Indicator"] = true
L["Specify the type of indicator to use when you should wait before casting the ability."] = true
L["No Indicator"] = true
L["Show Icon (Color)"] = true
L["Show Text (Countdown)"] = true
L["Icon size, shape and the queue's layout."] = true
L["Apply ElvUI Cooldown Style to Queued Icons"] = true
L["Queued Icon Size"] = true
L["Select the width of the queued icons."] = true
L["Select the height of the queued icons."] = true
L["Queued Icon Positioning"] = true
L["Select the point on the primary icon to which the queued icons will attach."] = true
L["Grow Direction"] = true
L["Select the direction for the icon queue.\n\nThis option generally matches Anchor To selection, but you can specify another direction to make a creative layout."] =
    true
L["Up"] = true
L["Down"] = true
L["Specify the horizontal offset (in pixels) for the queue, in relation to the anchor point on the primary icon for this display.\n\nPositive numbers move the queue to the right, negative numbers move it to the left."] =
    true
L["Specify the vertical offset (in pixels) for the queue, in relation to the anchor point on the primary icon for this display.\n\nPositive numbers move the queue up, negative numbers move it down."] =
    true
L["Icon Spacing"] = true
L["Select the number of pixels between icons in the queue."] = true

-- Hekili/UI/Styles/Timeline.lua
L["Show ETA"] = true
L["Show the seconds until the now and next picks should be used."] = true
L["Format"] = true
L["Tenths of a second, or whole seconds."] = true
L["0.1 s"] = true
L["Whole seconds"] = true
L["The diameter of the now circle (a focus ability coming up)."] = true
L["Without Focus"] = true
L["Empty: the now circle holds only focus abilities (gold once ready to press) and the next box what to press. First Recommendation: the earlier layout, what to press in the now circle unless a focus ability is coming up."] =
    true
L["Empty"] = true
L["First Recommendation"] = true
L["Pending Ring Color"] = true
L["The now circle's ring while a focus ability counts down (the Timeline tab's Ring Color once it is ready)."] = true
L["Ready Look"] = true
L["How the now circle shows a focus ability that is ready to press: the ring in the Timeline tab's Ring Color, or a glow in it, or the Gold Ring art (full colour when ready, grey and half faded while pending; fixed-colour art, so the ring colours do not apply to it)."] =
    true
L["Ring"] = true
L["Glow"] = true
L["Gold Ring"] = true
L["ETA"] = true
L["Sweep"] = true
L["Cooldown Sweep"] = true
L["Extend: the sweep runs until the pick should be used. Cooldown: the ability's own cooldown. Off: none."] = true
L["Extend"] = true
L["Off"] = true
L["The size of the next box (what to press now)."] = true
L["Frame"] = true
L["None: the colour border (the Border options). Gold Frame: the gold frame art over the icon, in place of the border."] =
    true
L["Gold Frame"] = true
L["Gap"] = true
L["The space between the now circle and the next box, and between the next box and the lane."] = true
L["Alternatives"] = true
L["Show Alternatives"] = true
L["Show what the rotation would pick instead if the gating resource came in lower or higher than expected."] = true
L["Show On"] = true
L["Which cells show their alternatives: the now circle (a focus ability, or the first recommendation when Without Focus is that), the next box, or both."] =
    true
L["Both"] = true
L["Count"] = true
L["How many alternatives each cell shows."] = true
L["The alternatives' icon size."] = true
L["Spacing"] = true
L["The gap between the cell and its alternatives, and between them."] = true
L["Icon Size"] = true
L["The size of the picks on the lane."] = true
L["Show the seconds under each pick on the lane."] = true
L["The lane ETA's font size."] = true
L["Resource Gate"] = true
L["Mark"] = true
L["How a pick short of its resource is marked."] = true
L["Veil"] = true
L["Fade"] = true
L["Corner Mark"] = true
L["Horizon"] = true
L["Seconds the lane shows; later picks are hidden."] = true
L["Pixels per Second"] = true
L["How far apart picks one second apart sit."] = true
L["Direction"] = true
L["Which way time runs."] = true
L["Left to Right"] = true
L["Right to Left"] = true
L["Rows"] = true
L["With two rows, a pick close to the one before it hangs on the second row."] = true
L["Row Gap"] = true
L["Picks closer than this many pixels to the one before them take the second row."] = true
L["The lane's height."] = true
L["Opacity"] = true
L["The opacity of the picks on the lane."] = true
L["Dimmed Opacity"] = true
L["The opacity of the picks after one short of its resource (they may slip)."] = true
L["Glide"] = true
L["Seconds a lane pick takes to settle on a new predicted time (0: jump)."] = true
L["Pin out of Combat"] = true
L["Out of combat the lane and the countdowns hold still between updates, timed from the first recommendation; in combat they follow the clock."] =
    true
L["Timers Out of Combat"] = true
L["Show the cooldown sweeps and the countdown numbers out of combat. Off: the now circle, the next box and the lane show no sweep and no numbers until combat starts."] =
    true
L["Ruler"] = true
L["Ruler: a baseline and a tick each second. Dots or Lines: a dot or a short line each second. Center: one line through the lane."] =
    true
L["Dots"] = true
L["Lines"] = true
L["The ruler's color."] = true
L["Opacity in Combat"] = true
L["The ruler's opacity in combat."] = true
L["Opacity out of Combat"] = true
L["The ruler's opacity out of combat."] = true
L["Ticks"] = true
L["A mark each second along the lane (not with the Center style)."] = true
L["Major Tick Every"] = true
L["Seconds between the taller ticks (the Ruler style)."] = true
L["Focus"] = true
L["Focus Abilities"] = true
L["An ability marked focus=N in the priority (a tier, 1 highest) takes the now circle with a countdown when it comes up within the focus horizon; the lowest tier wins, then the soonest."] =
    true
L["Focus Horizon"] = true
L["Seconds ahead a focus ability takes the now circle (never past the lane's horizon)."] = true
L["Ring Color"] = true
L["The now circle's ring when the focus ability is ready to press."] = true
L["The now circle: a focus ability coming up."] = true
L["The next box and the alternatives."] = true
L["The picks on the lane."] = true
L["The lane's time axis, the ruler and the focus zone."] = true

-- Hekili/Options/SettingsPage.lua
L["Entered in seconds."] = true
L["%s |4second:seconds;"] = true
L["Entered in percent."] = true
L["%s%%"] = true
L["Entered in combo points."] = true
L["%s |4combo point:combo points;"] = true
L["Entered in %s."] = true
L["%s %s"] = true
L["Hekili uses this priority now."] = true
L["Show and change this priority's settings. The Priority drop-down above picks the one Hekili uses."] = true
L["Consumables"] = true
L["on"] = true
L["off"] = true
L["In APL: %s"] = true
L["|cffffd100Default:|r %s"] = true
L["Select a priority to change this setting."] = true
L["%s (changed)"] = true
L["Preset"] = true
L["A saved set of this specialization's settings. Pick one to use its values; Save keeps your changes in it."] = true
L["Save"] = true
L["Save your changes as a new preset."] = true
L["Save your changes in this preset."] = true
L["Revert"] = true
L["Undo your changes: back to this preset's values."] = true
L["More preset actions"] = true
L["Save as New Preset..."] = true
L["Rename..."] = true
L["Delete"] = true
L["Import..."] = true
L["The priority Hekili uses for this specialization's recommendations."] = true
L["Show advanced settings"] = true
L["Show each card's advanced settings in orange, below its other settings."] = true
L["This specialization has no advanced settings yet."] = true
L["To switch, tick Active on another specialization's page."] = true
L["Disable"] = true
L["Open this priority and its action lists."] = true
L["Settings"] = true
L["Reset %s to defaults"] = true
L["This priority has no settings of its own."] = true
L["Priority Preferences"] = true

-- Hekili/Options/SettingsPageView.lua
L["Discard your unsaved changes and use %s?"] = true
L["Name the new preset:"] = true
L["Rename %s to:"] = true
L["Delete the preset %s? Your current settings stay."] = true
L["Copy this text to share the preset (Ctrl+C):"] = true
L["Paste a preset's text (Ctrl+V):"] = true
L["Imported the preset %s; dropped values of unknown settings or of the wrong type: %d."] = true
L["Imported the preset %s."] = true

-- Hekili/Options/AplInput.lua
L["Use Defensive Items"] = true
L["Items"] = true
L["Auras"] = true
L["Set in the action list %s, entry %d."] = true
L["Racial"] = true
L["Edit Priority"] = true
L["Edit Entry"] = true
L["Edit Conditions"] = true
L["Edit Conditions…"] = true
L["Accept"] = true
L["Read-only in combat."] = true
L["Fix %d |4error:errors; to accept."] = true
L["%d |4Error:Errors;"] = true
L["%d |4Warning:Warnings;"] = true
L["Valid"] = true
L["Changed"] = true
L["Checks"] = true
L["Issues"] = true
L["No issues"] = true
L["Modifiers"] = true
L["Name"] = true
L["Add Check"] = true
L["Add Group"] = true
L["Move Up"] = true
L["Move Down"] = true
L["Move out of Group"] = true
L["Move into Group"] = true
L["Reverse This Group"] = true
L["automatic group"] = true
L["Duplicate"] = true
L["Fix"] = true
L["Value Only"] = true
L["Result"] = true
L["Resource"] = true
L["The whole condition"] = true
L["This check is true."] = true
L["This check is false."] = true
L["This group is true."] = true
L["This group is false."] = true
L["The whole condition is true."] = true
L["The whole condition is false."] = true
L["%s: %s."] = true
L["Your %s: %s."] = true
L["It must be more than %s."] = true
L["It must be at least %s."] = true
L["It must be less than %s."] = true
L["It must be at most %s."] = true
L["It must be %s."] = true
L["It must not be %s."] = true
L["Not is on: it turns the answer around."] = true
L["All of its checks are true."] = true
L["None of its checks is true."] = true
L["These are true:"] = true
L["These are false:"] = true
L["These are not known:"] = true
L["Group %d"] = true
L["Unknown: %s"] = true
L["the text has an error"] = true
L["a check has an error"] = true
L["no value right now"] = true
L["sec"] = true
L["It is the first in its group."] = true
L["It is the last in its group."] = true
L["It is in the outermost group."] = true
L["There is no other group."] = true
L["There is no check yet."] = true
L["Yes"] = true
L["No"] = true
L["Search"] = true
L["No matches"] = true
L["Nothing to search."] = true
L["Not in the list: %s. Kept as written."] = true
L["Pick one first."] = true
L["Back"] = true
L["See also"] = true
L["Select"] = true
L["Click to select. Drag to move."] = true
L["Not kept: %s"] = true
L["Move to Action List"] = true
L["New Action List…"] = true
L["never runs"] = true
L["The entry may still be shown for another enemy, as a target swap."] = true
L["Action Result"] = true
L["Label Result"] = true
L["Icon Result"] = true
L["Add Modifier"] = true
L["All"] = true
L["Remove"] = true
L["Not set"] = true
L["Click for more."] = true
L["Remove. Also clears %s."] = true
L["Entries"] = true
L["Entry Summary"] = true
L["Add Entry Below"] = true
L["Duplicate Entry"] = true
L["Delete Entry"] = true
L["Enable or Disable"] = true
L["(empty list)"] = true
L["New Action List"] = true
L["Line %d"] = true
L["Create and Move"] = true
L["Restart Sequence"] = true
L["Sequence"] = true
L["Add Call in %s"] = true
L["Remove Action List %s?"] = true
L["Remove Action List"] = true
L["The action lists default and precombat cannot be removed."] = true
L["Removing this action list deletes its entries (%d)."] = true
L["Called from %s."] = true
L["Deleting its last entry removes this action list. Called from %s."] = true
L["Moving its last entry removes this action list. Called from %s."] = true
L["Call Instead"] = true
L["Change Calls"] = true
L["Delete Calls"] = true
L["Delete Calls also removes: %s."] = true
L["Accept removes the comment in %s."] = true
L["The comment in %s is gone."] = true
L["The comment in line %d is gone."] = true
L["No ability"] = true
L["and %d more"] = true
L["The action list %s has no entries, so the text leaves it out."] = true
L["Built-in priority. Updates replace your changes; copy it to keep them."] = true
L["No description for this name yet."] = true
L["For %s, write target.health.pct<=%d, not <%d: when it becomes usable, Hekili can read exactly %d."] = true
L["Used in %d |4entry:entries;."] = true
L["Not used yet."] = true

-- Hekili/Options/EntryTab.lua
L["This entry gave an error in play: %s"] = true
L["This entry is no longer in the priority. Nothing was changed."] = true

-- Hekili/Options/PriorityTab.lua
L["Changes not imported yet. Press Import to use them."] = true
L["This text differs from your action lists. Import replaces them."] = true
L["Editing your action lists, not the Source text."] = true
L["Edit Source Text Instead"] = true
L["Your changes in this window will be lost."] = true
L["Discard Changes"] = true
L["Replace the Source text?"] = true
L["The Source text has changes that are not in your action lists. They will be lost."] = true
L["Replace"] = true
L["This priority is not the one you opened any more. Nothing was changed."] = true
L["Edit this priority's action lists. Accept puts them into the Source text; Import puts that to use."] = true

-- Hekili/Options/CdmPanelView.lua
L["In combat"] = true
L["Checking layout"] = true
L["Reload pending"] = true
L["Managed by Hekili"] = true
L["Your layout"] = true
L["On a bar"] = true
L["Not on a bar"] = true
L["Layout"] = true
L["Auras Hekili reads"] = true
L["Turn one off and Hekili ignores it."] = true
L["Search auras"] = true
L["%d of %d read by Hekili"] = true
L["|cffffd100Gold|r: on a bar   |cffa19d92Grey|r: not on a bar"] = true
L["No aura matches."] = true

-- Hekili/Integrations/Recommendations.lua
L["A recommendation listener for the %s display was not registered: %d listeners with a display are registered already."] =
    true

-- Hekili/Engine/Sim/Scripts.lua
L["an entry in the priority %s (%s, entry %d) has a condition that gives an error. It is skipped while it does. Open the entry to see the error."] =
    true
L["This priority compares %s with %d exact values; Hekili can watch %d. Those conditions use the nearest 1%% instead."] =
    true
L["Priority '%s' list '%s' line %d reads the window '%s', which this priority does not declare, so that window reads as closed and the line may never fire, or fire differently. If this is a copy of a built-in priority, copy it again."] =
    true
L["Priority %s, list %s, line %d reads your health without health.known first. While Hekili cannot read your health it counts as full, so this line can show when it should not: start its condition with health.known&."] =
    true

-- Hekili/Engine/Sim/Core.lua
L["|cFFFF0000WARNING|r: This version of Hekili Forever is for a newer WoW Forever client; you should reinstall for %s."] =
    true
