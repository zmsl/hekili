<!--
Purpose: What carried over, what is new and what is gone, for players of the original.
Type: Explanation
Audience: players
Prerequisites: None.
-->
**Hekili Forever** is a fork of the original Hekili, the priority helper for retail World of Warcraft, rebuilt for the WoW Forever client. Most of what a retail Hekili player knows carries over: the displays, the toggles, the priorities and the snapshots work the same way. The main difference is that the Forever client hides many combat values from addons, so Hekili Forever estimates them, and a few features that depended on them are gone or work differently.

Problems with Hekili Forever are reported to the Hekili Forever project ([Reporting a problem](Reporting-A-Problem)), never to the original Hekili project.

## What carried over

- **The simulation.** As in the original, each recommendation comes from simulating the next few seconds of the fight with the active priority. The first icon is the ability to press now, and the next icons follow from it.
- **The displays.** **Primary**, **AOE**, **Cooldowns**, **Interrupts** and **Defensives**, in the original's icon-row look, called the Classic style here.
- **The toggles.** Major and minor cooldowns, interrupts, defensives, potions and the two custom toggles, with the same default keys, and the same display modes.
- **Priorities.** Action priority lists in the SimulationCraft dialect the original used, with the same editor, import and export.
- **Snapshots** and the **Pause** key, to see why an ability was recommended.
- **Commands.** `/hekili` and `/hek`, with `set`, `priority`, `profile`, `move`, `lock`, `enable`, `disable` and `snapshot` ([Slash commands](Slash-Commands)).
- **Settings.** Hekili Forever uses the same addon folder name, `Hekili`, and the same saved settings, so an existing profile carries over.

## What is new

- **Estimates of hidden values.** Energy, rage and mana are hidden at all times, and cooldown times and aura durations during combat. Hekili Forever estimates them from what the game still reports ([What Hekili Forever can and cannot know](What-Hekili-Forever-Can-And-Cannot-Know)).
- **Priorities from wowsims.com.** Every built-in priority is translated from a rotation at [wowsims.com](https://wowsims.com) rather than from SimulationCraft. Their names end in "(wowsims.com)".
- **One specialization per talent tree.** Each talent tree is a specialization with its own priorities and settings, and Hekili Forever picks the tree with the most points. `/hekili spec` chooses another one. Some priorities are picked from the talents or the weapon ([Choosing a priority](Choosing-A-Priority)).
- **Class addons.** Each class's content is a separate addon folder, loaded only for that class ([Installing](Installing)).
- **The game's Cooldown Manager.** Hekili Forever reads the game's Cooldown Manager bars to learn whether a buff or debuff is up during combat ([Cooldown Manager](Cooldown-Manager)).
- **The Timeline style.** A display style that lays recommendations out along time, beside the Classic style ([Reading the displays](Reading-The-Displays)).
- **Modern overlays.** An optional layer that adds the game's own cooldown swipes and usability feedback to the icons.
- **Action Bar Glow.** The real action buttons glow for the first and second recommendations ([Action Bar Glow](Action-Bar-Glow)).
- **The Movement toggle.** Some priorities show the next ability while the player is out of range, tinted, so that the player can move to it.
- **Fewer flickers.** When the first icon would swap between two abilities that are both still counting down, it keeps the current one for one more update.

## What is different or gone

- **Time to die.** The game hides target health, so the time until the target dies is an estimate from how fast its health falls, and it works: `target.time_to_die` and `fight_remains` read it, and the priorities of Arms and Fury Warriors, Rogues, Warlocks, Balance and Feral Druids use it. The fight's remaining time is the target's estimate with one enemy and, with several enemies, the longest estimate among the target and up to four other enemies with a nameplate. It reads 3600 seconds (unknown) while any counted enemy has no estimate yet (the target's for the first moments on a new target, another enemy's for 10 to 25 seconds), when more than four other enemies are counted, or when a counted enemy has no nameplate. The **Filter by Time-to-Die** option of target swaps is hidden.
- **The player's health.** The game hides it, in combat and out, so it is read in whole-percent steps, or as full if the game offers no reading. The built-in priorities' low-health defensive lines (every priority's Healthstone and healing potion, Stoneform for a Dwarf and Shatter Curse for an Orc, and each class's save) show only while there is a reading (`health.known`), each at its own threshold setting, in the **Defensives** display.
- **Counting damaged enemies.** The game does not report hits landed on other enemies, so **Count Damaged Enemies** finds fewer targets. Nameplate counting is the reliable method ([How targets are counted](How-Targets-Are-Counted)).
- **Resource pooling.** `pool_resource,for_next=1` waits for the next line's cost. `pool_resource,if=<condition>` holds the lines below it while the condition is true and shows them counting down to when it turns false; its `wait=` has no effect. The forecast already waits until a cost is covered, so neither is needed for that.
- **Minor Cooldowns.** In `/hekili set`, the **Minor Cooldowns** toggle is `minor_cooldowns`; the word `essences`, used by retail macros, also works.
- **SpellFlash.** Hekili Forever has no SpellFlash support.
- **Imported priorities.** A priority exported from retail Hekili names another game's specializations and abilities. It needs translating before it works ([APL Forever differences](APL-Forever-Differences)).

## Why recommendations can lag

A priority line that spends a resource tests the low end of Hekili Forever's estimate. A line that needs 60 energy shows once Hekili Forever is sure there are at least 60. The icon can therefore appear a moment after the ability becomes usable, but it does not appear while the ability is still unaffordable. Retail Hekili read the exact value, so it never waited this way.

> [!WARNING]
> **Different from retail Hekili:** A custom priority copied from retail Hekili that tests `target.time_to_die`, `fight_remains` or `health.pct` behaves differently here. Lines that test resources work, but `energy.lo` and `mana.pct_lo` are the cautious readings.

## See also

- [Accuracy](Accuracy)
- [Getting started](Getting-Started)
