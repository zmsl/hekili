# Hekili Forever changelog

## Unreleased

### New
- Action bar addons can now tell Hekili Forever about their own buttons: the action bar glow then lights those buttons, and the keybind on Hekili's icons is the key you really press. Blizzard's bars, the gamepad bars, Bartender4, Dominos, ElvUI and ConsolePort use the same new way. Addon authors: see Button providers on the wiki (a provider can also give gamepad keys, drawn as your controller's pictures, or a controller addon's own button pictures).
- Addons that follow Hekili's recommendations can now listen to one display only and keep it worked out while you hide it, as the action bar glow does.
- The names of the Holy Shock and Retribution Seal of Fury priorities follow your game language's spell names.
- Dwarves and Orcs of every class now see Stoneform / Shatter Curse in the Defensives display at low health (before, only in the two Protection priorities). Each waits for your health to fall to its threshold (50% by default; a Stoneform Threshold or Shatter Curse Threshold slider on the specialization's settings, shown only to that race) and shows only while Hekili can read your health in combat. A Paladin's Stoneform waits while Divine Shield is up.
- Feral and Guardian: a new Bleed-Immune Target setting (on Feral's page beside Always Behind, on Guardian's among Guardian's own settings). Turn it on for a target that takes no bleeds (the game does not tell Hekili which ones do), or use `/hek set spec bleed_immune on` in a macro: Rip, Rake and Lacerate are no longer suggested; Feral pools for a 5 combo point Ferocious Bite at 95 energy instead, and Guardian uses Swipe from 30 rage.
- Feral (Advanced settings): the numbers of wowsims.com's newest Feral priority can now be changed: Rake Minimum Time to Die, Ferocious Bite Energy with 1 or 2 points in Blood Frenzy, the Bleed-Immune Ferocious Bite combo points and energy, Builder Energy with the Idol of Ferocity (Reduced Claw and Rake Cost) or with a short Shifting Power cooldown (the Howling Idol), Shifting Power's energy for the Howling Idol, and Innervate's mana threshold and minimum fight time (new Rake and Innervate cards). Guardian: Bleed-Immune Swipe Rage. Guardian's Cat Form card and Feral's Bear Form card show the other form's new settings too.
- New Specialization Settings, each shown only on the specializations whose priority uses it, with a tooltip and its spell's icon: Rogues (Use Backstab, Use Expose Armor, Start in Stealth, and under Advanced Use Ambush Opener, Use Vanish for Damage and Prioritise Slice and Dice), Feral and Guardian Druids (under Advanced: the combo points, energy and time thresholds for Rip, Ferocious Bite, builders and pooling, short fights and Shifting Power), Retribution Paladins (Delay Major Cooldowns), Affliction Warlocks (Bane of Doom Minimum Time to Die, used by SM Ruin) and Hunters (Use Multi-Shot, Use Aimed Shot, Use Sniper Shot, Use Summon Hawk, Use Arcane Shot, and Rapid Fire at the Pull for Survival), Arms and Fury Warriors (Sunder Armor: None, Help or Maintain; Fury also Overpower Weaving), and Retribution and Holy Shock Paladins (Assigned Aura and Seal, chosen before the pull and during the fight; with Unsealed Wrath, Retribution twists both seals in the fight whichever Seal you pick). Each starts at what its priority already did, so nothing changes until you change one, except Assigned Judgement (below). With Use Summon Hawk and Use Arcane Shot both on, every Hunter priority plays the Summon Hawk, Summon Hawk, Arcane Shot loop.
- Retribution and Holy Shock Paladins: a new Assigned Judgement setting (None, Seal of the Crusader, Seal of Light or Seal of Wisdom) for the judgement your raid assigned you: its seal is cast before the pull and judged on your way in. It starts at None, so by default the priority now opens with your own seal (Retribution: Seal of Command before the pull, then Judgement on the way in; Holy Shock: Seal of Righteousness before the pull, then Consecration first) instead of Seal of the Crusader. Set it to Seal of the Crusader for the old opener.
- Feral's Specialization Settings page is laid out in cards: Consumables (the potion, Healthstone and Healing Potion) first, then Feral's own settings (with Advanced on, Feral's own cards for Rip, Ferocious Bite and its other numbers), then the Bear Form ones. The cards fill the window, use two columns when they fit and one when the window is narrow, and never cut a name short. Spells and items show with their icon, a gold dot marks a setting you changed and names its default, every tooltip names the default ("Default: 60 seconds"), and each card has a reset icon in its title row. A number's box shows the number alone; its tooltip says the unit on a line of its own ("Entered in seconds."), with energy, rage and the other resources named as your game names them. The page opens with a full-width header band, darker than the cards: on its left the specialization's icon and name, an **Active** check box (tick it to make Feral the specialization Hekili recommends for; while Feral is active it stays ticked and greyed out, and you switch from another specialization's page) and a **Disable** check box (no recommendations while Feral is active); on its right **Priority**, the drop-down with its magnifier, and **Settings**, a **Show advanced settings** check box (it shows each card's advanced settings, in orange, below the others; greyed out while a specialization has none). Every specialization's Specialization Settings page now uses this layout, with the same header.
- Priority tabs: a specialization with several priorities that keep settings of their own (Survival, Retribution, Affliction, Demonology, and any specialization you add a custom or imported priority to, when its priorities have settings of their own) shows a tab for each priority under the shared cards (Consumables and the health thresholds). Each tab shows only the settings that priority's lines read, with that priority's own values and defaults, so you can set up a priority you are not using now. **Priority** in the header still picks the one Hekili uses; its tab has a gold dot and the page opens on it.
- The Cooldown Manager page can now arrange the game's Cooldown Manager for you, if you ask it to. "Let Hekili arrange the Cooldown Manager" adds one layout, Hekili, that shows every buff and debuff Hekili reads there, and hides the Cooldown Manager's icons and bars. Your own layout is saved first. A reload finishes the change; the page has a Reload now button. "Restore my Cooldown Manager" puts your own layout back as it was when nothing else changed. Nothing changes until you click, and nothing changes in combat. You can reorder the Hekili layout or add your own entries; Hekili steps back only when an aura it reads is taken off its bars, and names it.
- The Cooldown Manager page is laid out in cards: a status at the top (Managed by Hekili, Your layout, Reload pending or In combat), a Layout card with its buttons, and the auras Hekili reads as check boxes with their icons, a search box, an All / On a bar / Not on a bar filter and a count. The switches work as before; the explanations moved into the tooltips.
- Each aura on the Cooldown Manager page now says in its tooltip what Hekili sees and how to fix an aura that is not shown.
- On-use trinkets are now recommended: the Weakness Analyzer, Talisman of Ephemeral Power, Mind Quickening Gem, Everlook Pathcarver, Eye of the Beast, Blackhand's Breadth and Adaptive Combat Assistant show up through "Use Items" (and the priorities that name them) while you wear them, and using one holds your other trinket for its shared lockout. Headmaster's Charge is suggested too while you wield it: before the pull in the Balance, Elemental, Shadow, Arcane, Fire, Frost, Frostfire and every Warlock priority (wowsims.com), and in combat through "Use Items" in the priorities that have that line (not Balance), but not again while its own 15 minute buff still runs.
- Custom and imported priorities: a `pool_resource` entry with conditions (no "Pool for Next Entry") now holds the entries below it while its conditions are true, and shows them counting down to the time the conditions stop being true. Its Pooling Time is kept but has no effect. No built-in priority uses it.
- A priority line that reads a window the priority does not declare, but another priority does (typically a copy of a built-in priority made before its windows moved into it), now gets a warning on the Warnings page naming the priority, list, line and window, and saying that window reads as closed, so the line may never fire or fire differently; copy the built-in priority again. It is shown once per session.
- Italian is now fully translated, including every class's priority names and settings (the new parts machine-assisted; native speakers are welcome to suggest fixes on GitHub). German, Spanish, French, Italian and Simplified Chinese also translate the Cooldown Manager page's buttons and messages, and every new text in this release.
- Feral (wowsims.com) with target swaps on (Allow Target Swaps) and two or more enemies: at 0 combo points on your target, Hekili now suggests Rake on an enemy without your Rake, and once your target carries your Rip, a combo point builder on an enemy without your Rip, so your bleeds spread to the other enemies. These swaps show only while every counted enemy has a time-to-die estimate: not at the start of a pull or for about 10-25 s after a new enemy joins, never with more than four other enemies, and never without the time-to-die library. With target swaps off (the default) nothing changes.
- Custom and imported priorities: a new line option, `cycle_aura=<aura>`, keys a target swap on another aura than the ability's own; with `other_target=1` the line is shown only while your target carries that aura and another enemy lacks it.
- Interrupts: the built-in priorities now suggest your interrupt in the Interrupts display (Kick, Pummel, Shield Bash, Counterspell, Earth Shock, Silence for Shadow Priests, and Feral Charge in Bear Form, only while your target already stands 8 to 25 yards away; not yet the Warlock's Felhunter Spell Lock), while your target casts a spell the game says can be interrupted. While that is not known, or a cast cannot be interrupted, none is shown. Custom and imported priority lines that read `target.casting` now work the same way (it was always false before). Interrupt suggestions are new: to turn them off, switch off the Interrupts toggle (or hide the Interrupts display). If you see an interrupt suggested on a cast that could not be interrupted, please report it on GitHub with a debug snapshot. Enemy cast times are hidden on Forever; Hekili reads how much of the target's cast is left through the LibHiddenValues library, so with the default 0.25 seconds an interrupt reads ready about a quarter second before the cast ends. An interrupt that triggers the global cooldown (Kick, Pummel, Shield Bash, Earth Shock, Silence) is suggested one global cooldown earlier, once your usual global cooldown (1 second for Rogues, 1.5 seconds for the others, less with haste) plus the Interrupt Timing remain, so a rotation press cannot lock it out; on casts of about 2 to 3 seconds it can show up to about 1.25 seconds earlier still (not Kick). Counterspell and Feral Charge, off the global cooldown, keep the Interrupt Timing alone. Until the library first reads a cast (about 10 frames), and whenever the library does not answer, Hekili counts back from an assumed end 2 seconds after the cast starts (ready 1.75 seconds in with the default, one global cooldown sooner for an interrupt that triggers it; without the library, set Interrupt Timing to 2 or more to have it ready from the start: 0.5 for Pummel, Shield Bash, Earth Shock and Silence, a little more with haste, 1 for Kick). While the library is still reading a new cast, an interrupt the assumed end would make ready waits for the first read, at most half a second into the cast, so it does not read ready and then count down again (below about 20 frames per second the first read can take longer than that half second, and the interrupt may then read ready briefly before it); on a cast shorter than about 2 seconds it shows ready at that first read. After a pushback it keeps the end it knew until the library reads the new one. If the library loses track of a cast while more than 3 seconds of it remain, the interrupt waits and does not read ready for that cast (until the game says the cast ended, at most 10 seconds). A cast keeps its interrupt until the game says the cast ended (at most 10 seconds).
- Retribution Paladins: a new built-in priority, Retribution Seal of Fury (wowsims.com), wowsims.com's Unsealed Wrath priority that twists Seal of Righteousness and Seal of Fury instead of Seal of Command. Same talents as Retribution (wowsims.com); pick it by hand in the Priority drop-down.
- Fury Warriors: a new priority, Fury 2H (wowsims.com), wowsims.com's rotation for Fury with a two-handed weapon. It is not picked for you: choose it under **Priorities**, Fury, or type `/hekili priority fury 2h`.
- Custom and imported priorities: a new `<resource>.pct_hi` read gives the high end of a resource's estimate as a percentage of its maximum, and a test that a resource's high end reaches an amount, such as `rage.hi>=40`, now shows its ability ahead in the queue with the time it waits, as `rage.lo>=40` already did.
- Protection Warriors: two new settings, Execute Swap and Use Recklessness. Execute Swap starts off. Use Recklessness starts off, unless your profile from before the split already had Use Recklessness on (it then comes on for Protection too). Recklessness can only be used in Berserker Stance, so it shows only while you are in that stance; Execute Swap is what moves you there below 20% target health.
- Arcane, Fire, Frost and Frostfire (wowsims.com): Ice Barrier is suggested under 60% health (a talent; its own slider, and Frost keeps casting it for Frigid Power), and Mana Shield under 35% health while you have 40% mana or more. Mana Shield absorbs physical damage only on Forever.
- Paladins (all specializations): before you learn Divine Shield, Divine Protection (full immunity for 6 or 8 seconds, during which you cannot attack) is suggested under 20% health; its slider shows only until you learn Divine Shield. Lay on Hands, and a Dwarf's Stoneform, now also wait while Divine Protection is up.

### Changed
- Hekili Forever now comes with LibHiddenValues 1.0.0 and LibTimeToDie 1.0.0, the first stable versions of the two libraries it uses to read values the game hides from addons (such as the 1% step your energy, rage or mana is in, and how much of an enemy's cast is left) and to estimate how long enemies will live.
- Paladins: the Retribution, Holy Shock and Protection priorities follow wowsims.com's latest Paladin builds and priorities. Retribution and Holy Shock now suggest Demonic Rune and a Major Mana Potion when you carry them. Holy Shock now keeps Seal of Command up (its Seal setting now starts at Seal of Command; a Seal you chose yourself is kept). Each priority can show its next spell a little differently from before.
- Warlock priorities (Affliction, Demonology, Destruction, SM Ruin and Shadow Brand, wowsims.com) follow wowsims.com's newer Warlock builds. Life Tap is still suggested below 1800 mana (Affliction) or 2600 mana (Demonology, Destruction and Shadow Brand); with a smaller mana pool than the build's, it is suggested below 30% (Affliction), 41% (Demonology), 47% (Destruction) or 42% (Shadow Brand) of your mana instead, the same share of the build's mana pool.
- Warrior priorities follow wowsims.com's newer Arms, Fury and Protection rotations and gear:
  - Arms (wowsims.com): Stance Dance is now on by default. A profile from an earlier version keeps the value it had (off unless you turned it on); turn it on under **Specialization Settings** to follow wowsims.com. Arms fights from Battle Stance either way; with Stance Dance on it leaves Berserker Stance at once for Overpower or Rend, and Use Recklessness swaps to Berserker Stance for Recklessness. Reckless Swings, if you have it, is suggested before the pull and when your next main-hand swing is less than a second away with under 50 rage. On two or more enemies, the swap to Berserker Stance for Whirlwind waits for 25 to 40 rage first, and a later swap with no rage limit follows if it did not happen.
  - Fury (wowsims.com): Overpower Weaving no longer stops above 73 rage, and the swaps to Battle Stance for Overpower and Rend wait until you have 40 rage or less.
  - Protection (wowsims.com): Sunder Armor is suggested right after Thunder Clap and as the last filler, Execute below 20% target health (from Berserker Stance, with Execute Swap on), and Use Items, which uses any on-use trinket you wear (your Adaptive Combat Assistant among them).
- Assassination, Combat and Subtlety (wowsims.com) follow wowsims.com's newest Rogue priority. With the Improved Ambush talent, Vanish is now followed by Ambush (Garrote without it; with Ghostly Strike talented, Ambush only while Garrote lasts more than 7 seconds); with Start in Stealth and Use Ambush Opener on, the fight opens with Ambush, and while Use Ambush Opener is on Vanish is not used for damage. Preparation now waits until Vanish, Ghostly Strike, Premeditation, Cold Blood and Blade Flurry are all cooling down, and your energy is 85 or less. With Mutilate, Cold Blood is used at 4 combo points and Eviscerate at 3 or more, and Eviscerate also waits while Prioritise Slice and Dice is on and Slice and Dice needs refreshing. The Use Ambush Opener and Use Vanish for Damage tooltips say what they now do.
- Rogues wearing four pieces of Bonescythe Armor: the 5 energy a Backstab, Sinister Strike or Hemorrhage critical strike may give is no longer mistaken for faster energy regeneration (it is never counted before it comes).
- Balance, Feral and Guardian (wowsims.com) now follow wowsims.com's newest Druid priorities. Balance has a new priority: Hurricane on three or more enemies, Starfire while Revelation is up and Wrath otherwise, Read Ley Line followed by two Wraths, Moonfire and Insect Swarm kept up, and Headmaster's Charge before the pull while you wield it. Guardian follows wowsims.com's Hybrid talents: Maul is used whenever it leaves rage for Primal Bite, or while Primal Bite is more than 1.5 seconds from ready (no 20 rage minimum), Enrage only before the pull, and Frenzied Regeneration Threshold now defaults to 28%.
- Balance: Starfire's cast time now follows Starlight Wrath (0.1 seconds less per point, as Wrath's does), and Improved Starfire has 2 points, as the game's latest Balance changes (hotfix 114344) have it.
- Shamans: the Elemental and Enhancement priorities follow wowsims.com's latest builds.
  - Elemental (wowsims.com): Elemental Mastery, Blood Fury, Berserking and Chain Lightning now come at the start of every pull with two or more enemies, Fire Nova sits below the cooldowns, Earth Shock is for a single enemy only, a single enemy's Chain Lightning now needs Clearcasting (it was used above 40% mana), Water Shield is no longer suggested in combat, and Strength of Earth, Mana Spring and Windfury Totem are now recast in combat when they run out (before, only the fire totem was).
  - Enhancement (wowsims.com): on a single enemy, Earth Shock comes before the Lightning Bolt at 5 Maelstrom Weapon stacks, and the mana potion is used at 60% mana instead of 80%.
- Mage priorities (Arcane, Fire, Frost, Frostfire) follow wowsims.com's latest Mage data (spell ranks, the Ice Lance numbers, mana from the Lapidis Tankard); their rotations are unchanged, except that Headmaster's Charge is now suggested before the pull while you wield it.
- Hunter priorities (Beast Mastery Turret, Marksmanship Turret, Survival, Survival Melee, Survival Turret) follow wowsims.com's latest Hunter data (pet changes, gear); their rotations are unchanged. wowsims.com's new pre-pull tracking step (Track Beasts, Demons and the other Track spells) is not suggested.
- Shadow Priests: Shadow (wowsims.com) follows wowsims.com's latest build. Dark Sacrifice is suggested at 36% mana instead of 42%, and your on-use trinkets (the Weakness Analyzer, Eye of the Beast) are suggested from one cooldowns group.
- Every setting's tooltip on a Specialization Settings page ends with a dim line, "In APL: `settings.<key>`", the text a priority line reads the setting by (the Potion has it too; the Priority and Disable controls have none).
- Health threshold settings have shorter names: "Healthstone Threshold", "Barkskin Threshold" and so on (the form is named where a list shows two, such as "Barkskin Threshold (Bear Form)"), and their tooltips say plainly when the ability is recommended.
- Specialization Settings name every spell the same way in every language: a label, tooltip, card title or drop-down entry that names a spell (Ferocious Bite, Seal of Command, Thunder Clap...) shows the game's own icon and name for it, so a German, Spanish, French, Italian or Chinese client reads its own spell names, and chat shows the game's plain name.
- Specialization Settings in German, French and Chinese are phrased the way the game phrases a spell name in a sentence, and a count reads in the singular at 1: "Default: 1 combo point", "set to 1 second" (in every language).
- Talent names in Specialization Settings (Blood Frenzy, Shredding Attacks, Unsealed Wrath) now show the game's own name in every language. The minimap menu, `/hekili set spec` and the wiki's settings tables show the plain spell name.
- Affliction Warlocks (SM Ruin): Bane of Doom Minimum Time to Die set above 60 seconds now waits for a real time-to-die estimate, as the priority's other long-fight checks do.
- Warriors: the Recklessness, Stance Dance and Rend Weave settings are now called Use Recklessness, Stance Dance and Rend Weave, and their tooltips say what each one does. Your saved choices are kept.
- Balance Druids: the Always Behind setting, which no Balance priority line used, is no longer shown.
- Specialization settings: a setting you never changed now follows its default, so an update that changes a default reaches you; a value you set to something other than its default is kept. Each priority keeps its own setting values (a specialization's priorities share every health threshold: Healthstone, Healing Potion and your class's defensives, such as Ice Block, Divine Shield or Deterrence), copying a priority copies them, and when an update retires a built-in priority, the values you set on it move to the priority that replaces it. `/hekili set spec` takes the exact setting name first; a shorter name that fits several settings lists them instead of changing one, and toggling a setting you never changed now flips the value in force. The Maintain settings and Assigned Curse no longer end their tooltip with a line about how the addon's tests run them.
- Warlock, Rogue and Druid (Feral, Guardian's cat lines) priorities: damage over time effects (Banes, Corruption, Immolate, Rupture, Rip, Rake) are no longer started on a target about to die, and the end-of-target finishers (Ferocious Bite, Eviscerate), Warlock's quick casts and the Warlock cooldowns line now look at your current target's time to die rather than the whole fight, so recommendations can differ from before, including in single-target fights.
- Arms (wowsims.com) with Stance Dance on: the Battle Stance, then Overpower (or Rend) pairs are now strict sequences in the priority itself; while one runs, the display shows only its next step. With Stance Dance off (the default), in fights with two or more enemies, Rend is no longer suggested right after the return to Battle Stance during the execute phase; Execute shows instead.
- Beast Mastery Turret (wowsims.com): the Summon Hawk, Summon Hawk, Arcane Shot loop is now a sequence in the priority itself instead of being built into the class's code, so you can see it and edit it in a copy of the priority. It starts only in combat, at its first Summon Hawk in every fight.
- Retribution (wowsims.com): the opener at the pull (Judgement, then a seal, while moving to melee) is now a sequence in the priority itself, ended by the fight's first main-hand swing, instead of being built into the class's code, so you can see it and edit it in a copy of the priority.
- With several enemies, the fight's remaining time (`fight_remains`) is now estimated: it is the longest time to die among your target and up to four other enemies with a nameplate, instead of always unknown. A new enemy that is not your target takes 10 to 25 seconds to get an estimate, and the time stays unknown until every counted enemy has one, so end-of-fight lines (cooldowns, potions, pooling to the end, Warlock target swaps that skip a short fight) fire in more pack and add fights than before. In dungeons and raids, while you are in combat, an idle enemy near you no longer counts as an enemy.
- Target swaps (Allow Target Swaps on; Warlock and Shaman priorities that keep a damage over time effect on several enemies): with several enemies in combat, an enemy whose estimated time to die is 6 seconds or less, or that has just died, is no longer counted as one that still needs the debuff, so a swap to put it on an enemy about to die is no longer suggested. An enemy with no estimate yet still counts, as before.
- Balance (wowsims.com): Innervate now also follows wowsims.com's early use below 70% mana when the fight is known to last more than 380 seconds (one enemy, with a time-to-die estimate). While the fight's length is unknown it waits for 40% mana as before. Custom priorities can test `fight_remains_known` and `target.ttd_known`, true only while there is a real time-to-die estimate.
- Shadow Priests: the starting guess for how fast your mana regenerates while casting, used until Hekili has measured your own, is a little higher (27.06 instead of 26.88 mana per second), matching wowsims.com's current Shadow build.
- Retribution and Holy Shock Paladins: the starting guess for how fast your mana regenerates outside the five-second rule, used until Hekili has measured your own, now follows the game: 32.52 mana per second, as wowsims.com's current builds regenerate, instead of 46.92 (Retribution) or 52.36 (Holy Shock). The rate while casting is unchanged.
- When you change target, the recommendation for the new target shows at once; the icon no longer holds on to the old target's for a moment. (This came in v0.12.0 but was not listed there.)

### Fixed
- When the game reports a cast's finish or a channel's tick a moment late (latency), Hekili now counts what it did (an Arcane Blast stack, a buff, a cooldown) from when it happened, not a moment in the future. Before, for that moment Hekili could believe the stack or buff was not there yet: Arcane Blast's cost was read as if you had no stacks.
- Priests, Mages and Warlocks no longer get a Lua error while interrupted, silenced, stunned or feared in combat.
- Adaptive Combat Assistant (an absorb) is suggested in the Defensives display, not the main display: whenever it is ready, at any health for now, and only while Hekili can read your health in combat.
- With two action bar addons loaded at once (for example Bartender4 and ElvUI), the keybinds of both are now read; before, only the first one's were.
- Action slot 72 used by Bartender4, Dominos or ElvUI no longer hides the keybind of the first button of your first stance or form bar.
- The ConsolePort options on a display's Gamepad tab show only while ConsolePort gives Hekili its buttons; without ConsolePort they no longer sit there greyed out. With ConsolePort loaded but none of your actions bound through it, the icons show your keyboard keys instead of nothing.
- A macro on an action bar now shows its keybind on Hekili's icons for the spell (or item) it casts, as the action bar glow already lit it; before, some macros showed no key.
- Dual-wielding Warriors, mostly when the LibHiddenValues library is off or has no answer: Hekili's lowest guess of your rage could read a few points too high right after an off-hand swing, so a rage-gated ability could show ready a moment early. It no longer counts that swing's rage twice.
- Mana potions, Demonic Runes, mana gems and Robe of the Archmage are no longer suggested when they would waste mana: each now waits until its largest possible restore fits under your maximum mana, as wowsims.com does.
- Custom and imported priorities: a Warrior or Rogue priority that names a Major Mana Potion (or another mana refill) no longer causes a Lua error while the item is in your bags (an error shipped in v0.12.1).
- Custom and imported priorities: a `call_action_list` or `run_action_list` line whose condition is only a variable now shows its list's spell on time when that variable turns true as time passes (such as a buff's time left); it could show a moment late.
- Rogues: when your white swing was dodged, parried or missed just as Eviscerate, Expose Armor, Rupture or Death Mark landed, Hekili could take that swing's miss for the finisher's and believe its energy refunded, showing a dearer ability ready too soon. Your combo points falling now proves the finisher landed. A finisher that really misses keeps your combo points, so Hekili waits about a third of a second before counting its refund.
- Feral: the same for Rip and Ferocious Bite. A white swing dodged, parried or missed just as your Rip landed no longer makes Hekili believe Rip missed: it could show Rip again, or a Shred or Rake ready before you can afford it, as if Rip's energy had come back. Your combo points falling proves the finisher landed; a Rip or Bite that really misses gets its refund counted about a third of a second later.
- Balance: a Starfire cast at a lower rank (wowsims.com casts rank 6 to save mana) is now charged that rank's mana, so Hekili no longer thinks your mana is lower than it is and no longer suggests Innervate too early.
- Druids, Rogues and Warriors with the debuff on the Cooldown Manager: when you re-cast a debuff just before it ran out and the new cast missed with no miss, dodge or parry shown for it, Hekili kept the cost as spent because the old debuff was still lit. The old debuff going out and staying out now counts as the miss, and part of the cost comes back as for any other miss.
- Druids, Rogues and Warriors with the debuff on the Cooldown Manager: when a spell's debuff lit there and went out again (or the Cooldown Manager was hidden) before a miss, dodge or parry counted as that spell's came in, Hekili gave back part of the spell's cost as if it had missed. The light now counts as the spell landing: no cost back.
- Custom and imported priorities with target swaps on: a line with `other_target=1` is no longer shown when your current target is the only enemy without its debuff.
- Warriors: Overpower is no longer missed when the game shows it usable again within a second after an earlier dodge's window ran out (a new dodge or a Bloodthrill proc).
- Combat Rogues: Riposte is no longer dropped when a second parry keeps it usable past the first 5 seconds.
- Druids and Warriors: Hekili no longer loses track of your form or stance after a shapeshift, powershift or stance swap (it could recommend Bear Form while you were in Bear Form, treat Cat Form as gone after a powershift, or lose a stance for a moment at a swap).
- Melee classes: when a miss that could belong to either of two of your spells cast close together was first counted as your swing's, and the swing then hit, the miss went back to the later spell as if it were certain, so that spell's debuff could drop from Hekili's view. Such a miss is now handled as it would have been had the swing never taken it.
- Melee classes: using an off-global-cooldown ability that cannot miss (such as Berserk, Dash, Cold Blood, Sprint, Evasion or Bloodrage) right after a spell that gives back part of its cost when it misses (such as Rake, Garrote, another combo point builder or Sunder Armor) no longer makes that spell's debuff drop from Hekili's view when a miss shows a moment later, nor keeps the debuff and its cost when it was that spell that missed. Rogues: when a combo point builder misses and Premeditation follows right away, the builder's debuff is now dropped from Hekili's view and its cost given back when its miss shows a moment later.
- Melee classes: when one of your spells (such as Faerie Fire, Sunder Armor, Rend or Heroic Strike) was missed, dodged or parried at the same moment as your white swing, and that swing then hit a little later than usual, the spell's miss, dodge or parry could stay counted as the swing's, so the spell was treated as having hit: its debuff kept on the target (not recommended again for a long time) and its cost not given back. It now goes back to the spell once the swing's own hit shows.
- Warriors with a weapon in each hand: when both weapons swung at the very same moment, a miss, dodge or parry at the moment of one of your spells (such as Sunder Armor or Rend) was counted as one weapon's swing, and a hit counted for the other weapon was then taken back because its rage never showed, a later miss of that other weapon could be handed to the spell. The spell was then treated as missed, so its debuff dropped from Hekili's view and its cost was counted as given back, although nothing showed that it had missed. Such a miss is no longer handed to the spell.
- Spells whose cooldown only starts when their effect is used up or ends, such as Divine Favor, Presence of Mind and Nature's Swiftness (also Combustion, Cold Blood, Inner Focus, Amplify Curse, Shadowform, Stealth and Prowl), are no longer recommended again while their effect is held; their cooldown is now counted from when the effect is spent or runs out. Any other spell or item the game holds this way, such as Feign Death, is also treated as not ready until the game starts its cooldown. Thanks to himea-saito for the report.
- Guardian Druids with Primal Fury (Blood Frenzy) at 1 of 2 ranks: the 5 rage a critical hit only sometimes gives in Bear Form is no longer counted as half of it always coming; rage-gated recommendations wait for the rage you have.
- Paladins with Sanctified Judgement at 1 or 2 ranks: Judgement's mana refund, a chance below the last rank, is no longer counted as if part of it always came; your mana is counted when the refund shows.
- Guardian Druids and Fury Warriors when LibHiddenValues is off or has no answer: the rage Hekili estimates from your white swings no longer runs ahead of the rage you really have over a long fight, so rage-gated recommendations wait until you can afford them.
- Warriors with Unbridled Wrath at 1 to 4 ranks: the 1 rage a proc gives is now allowed for in full at the top of Hekili's rage range on every white swing, Heroic Strike and Cleave; at those ranks Hekili's lowest guess of your rage, which rage-gated recommendations wait on, sits a little lower (up to 0.76 rage a swing at 1 rank). 5 ranks are unchanged.
- Warriors below level 14 (no Tactical Mastery): a stance swap now empties Hekili's whole rage count, as the game does, so a white swing just before the swap no longer adds rage you lost.
- Warriors with a weapon in each hand: an ability becoming usable no longer credits one hand's white swing when the other hand alone (a critical hit included) could have paid for it, so Hekili's lowest guess of your rage, which rage-gated recommendations wait on, is not raised by a swing that may have missed.
- Combat Rogue: Blade Flurry is now recommended during the fight for every race, not only for Orcs.
- Gnome Rogues: when Eureka is about to be used, the rotation after the energy pooling step now waits until you have 90 energy, as the wowsims rotation does. The lines above that step (defensives, Riposte, Garrote, Vanish, Preparation and the opening cooldowns) still show. There is no pooling while Eureka's toggle is off.
- Shadow Brand Warlock: after the pre-pull Shadow Bolt is cast, Corruption is now recommended while the bolt is still flying, instead of Shadow Bolt again.
- A potion, Healthstone or trinket whose cooldown the game hides from addons (or fails to report) is now timed from Hekili's own tracking of your uses, instead of being taken as the game gave it.
- On-use trinkets from a shared trinket line are now suggested during the global cooldown, like other off-GCD lines, instead of trading places with another off-GCD cooldown (such as Combustion) for a moment.
- `/hekili set` and `/hekili help` no longer list a setting that its Specialization Settings page hides, such as a racial's threshold for another race (Desperate Prayer for a Priest who is not a Dwarf).
- The Desaturate option on the Multiple displays tab now shows its per-display Checked/Unchecked lines in its tooltip. The Targets tab's list of alternative pet abilities and the "priorities were updated/reverted" message now list their entries in a fixed order instead of a varying one.
- Mana, focus and energy users: when you reach an ability's cost, its icon no longer wavers between ready and waiting for a moment as often.
- When one of your own buffs appears or falls in the Cooldown Manager, your cast is found to have missed, or your target dies, the next recommendation now shows at once instead of one update late. A builder you see dodged or missed comes back on the icon one update sooner.
- An icon that just changed no longer goes straight back on the next update to the ability it replaced, unless something new happened or that ability is ready: it waits one update. Frostfire Mages and Enhancement Shamans, at the edge of a mana reading: the ability shown in between (Frostfire Bolt, Stormstrike), which is not ready and not the one to press, now shows for two updates instead of one before the icon goes back.
- Priority lines that check the stacks of one of your own buffs in combat (such as Pyroblast at 3 stacks of Heating Up) now follow the stack count the game's Cooldown Manager shows, instead of a guess. The buff must be in the Cooldown Manager's Tracked Buffs or Tracked Bars section.
- Effects you put on your target that the Cooldown Manager tracks (such as Rip and Insect Swarm): when a miss right after your cast was taken as that cast missing, the effect could be treated as still on the target long after it fell off, so it was not recommended again on that target until you left combat. It is now recommended again once it falls off.
- Stacking debuffs the Cooldown Manager tracks (such as Sunder Armor): when you switched to another target right as your cast landed, the first mob's stack count could be one too high. It now shows the right count.
- Energy and mana users: when several abilities become usable at the same moment (a refund after a dodged attack, an energy or mana gain Hekili cannot see), your resource is no longer taken as sitting exactly at the cheapest one's cost, and, for energy, its estimated top almost never drops under what you really have (for mana it drops about half as often). Mana abilities behave about the same: in testing, some mana abilities (such as Fire Mage Scorch with an empty pool, Elemental Lightning Bolt) can show ready 0.06-0.21 seconds later, and a few more moments show waiting while castable.
- With the Cooldown Manager on, a missed debuff (such as Rake or Rend) cast while the Cooldown Manager could not see it (hidden, or re-pointing just after you switched targets) is now noticed about half a second after it can see again, instead of at Hekili's next update (often your next action).
- With the Cooldown Manager on, a proc that comes back soon after it ended (such as Clearcasting, Heating Up, Maelstrom Weapon or Shadow Trance) is no longer taken as Hekili misreading the Cooldown Manager: twice in one session could make Hekili stop reading that buff from the Cooldown Manager until your next reload or layout change.
- Hunters: with the Cooldown Manager on, a missed Serpent Sting is now noticed up to its travel time sooner (about half a second at 20 yards), so it is suggested again sooner.

### Known issues
- Priests: Inner Focus can sometimes be suggested while it is still on cooldown. If you see this with another spell, please report it on GitHub with a debug snapshot.

### Upgrade notes
- Discipline Priests no longer have a built-in priority: wowsims.com dropped its Smite rotation, so "Smite (wowsims.com)" is gone. If Smite was your Discipline priority, Hekili now shows nothing for Discipline, the same as Holy, and says so on the specialization's page. If you want damage suggestions as Discipline, type `/hekili spec shadow`: Hekili then follows the Shadow (wowsims.com) priority and skips the spells you do not have. It is not tuned or measured for Discipline talents. Priorities you copied or made yourself stay saved. Shadow Priests are not affected, unless you had picked Smite by hand while playing Shadow or Holy: Hekili then stays on Discipline and shows nothing until you type `/hekili spec shadow`.
- If you made your own copy of Beast Mastery Turret (wowsims.com) or Retribution (wowsims.com), your copy keeps its old lines that read `window.hha`, `window.move1` or `window.move2`. After this update it can still read a window it no longer declares, so Summon Hawk (Beast Mastery) or the opener (Retribution) may not show. Hekili warns about this on the Warnings page when it loads. Edits made in place on the built-in priority are replaced by the new built-in priority. To fix a copy, copy the new built-in priority again and redo your edits on it.

## v0.12.1

_Released 2026-11-25_

This release fills the remaining translation gaps for Simplified Chinese, German, Spanish and French.

### Core and display
- Simplified Chinese: the forecast window note about a separate display's longer Forecast Period extending the resource forecast is now translated, thanks to dodoels.
- Simplified Chinese: the priority editor's Condition and Display section headers are now translated.
- Simplified Chinese: the snapshot help is now translated and matches the current English text.
- Simplified Chinese: the health warning on custom priority lines and the Healing Potion name are now translated.
- German, Spanish, French and Simplified Chinese: the priority editor warning shown when a priority compares more exact values than Hekili can watch is now translated.
- German, Spanish, French and Simplified Chinese are now fully translated throughout Hekili.

## v0.12.0

_Released 2026-11-25_

Hekili Forever v0.12.0 adds low-health defensive suggestions for every class with their own sliders, a time-to-live estimate for several specializations, early channel cuts, and many fixes to how hits and misses are tracked.

### Druid
- Balance, and Feral outside Bear Form: Barkskin is suggested once your health is under 50%, in any form.
- Guardian, and Feral in Bear Form: Barkskin and Frenzied Regeneration are back as low-health defensives, and the two Barkskin sliders each name their form.
- Feral and Guardian: the recommendation refreshes the moment a combo point is gained or spent, so finishers show without waiting.
- Feral: a Rip or Rake that misses while a white swing lands at the same moment is now usually seen as missed, so Ferocious Bite or Shred is far less often suggested as if the bleed were up.
- Feral: a builder such as Rake counts as landed when your combo points rise, so a landed Rake is no longer suggested again and a missed one comes back within about half a second.
### Hunter
- Deterrence is suggested once your health is under 35%.
### Mage
- Ice Block is suggested once your health is under 15%.
- Arcane, Fire, Frost and Frostfire (wowsims.com): Evocation is now cut early once your mana is nearly full, as the reference rotation does.
### Paladin
- All specializations: Divine Shield is suggested under 20% health, and Lay on Hands under 15% but not while Divine Shield is up.
- Protection (wowsims.com): a Dwarf's Stoneform is suggested under 50% health with its own slider, and waits while Divine Shield is up.
### Priest
- Power Word: Shield on yourself is suggested once your health is under 50%.
- Dwarf: Desperate Prayer is suggested under 40% health, and its slider shows only for a Dwarf.
- Shadow (wowsims.com): Mind Flay is now cut early where the reference rotation does.
### Rogue
- Evasion is suggested once your health is under 50%.
- The recommendation refreshes the moment a combo point is gained or spent, so finishers show without waiting.
- A builder such as Sinister Strike counts as landed when your combo points rise and as missed when they do not, even when a white swing is dodged at the same moment.
- Relentless Strikes' energy is counted only when certain (5 combo points with all 5 ranks), and no longer when the finisher misses or is dodged or parried.
### Warlock
- Death Coil is suggested as a defensive once your health is under 35%.
- Affliction (wowsims.com): Wrack is now cut early once a damage-over-time effect needs reapplying.
- Summoning a demon with Fel Domination up no longer expects too low a mana cost.
### Warrior
- Protection (wowsims.com): Last Stand, Shield Wall, Shatter Curse and Healthstone are back as low-health defensives, and a Dwarf's Stoneform is suggested under 50% health without waiting for a poison or disease.
- Protection: when the game hides who attacked you, as in dungeons, a dodge, parry or block now sets the Revenge window, so Revenge is not suggested past it.
- Fury: rage from Reckless Swings, or from an auto attack just before Execute, is no longer counted twice, so abilities light up before you can afford them less often.
- A white swing that was dodged, parried or missed no longer counts as rage still to come.
### Core and display
- Every built-in priority suggests your Healthstone under 30% health and a healing potion under 25%, in the Defensives display, only while Hekili can read your health in combat.
- Each low-health defensive has its own slider in the specialization's priority settings; health is read in 1% steps, so a suggestion shows once your health is under the setting.
- Healing potions from Minor to Major, plus Restored and Perishable, are under the Defensives toggle and share their cooldown with the Major Mana Potion; their names and the Healthstone's follow your game's language.
- The Defensives and Interrupts displays are now separate by default, so a defensive or an interrupt never takes the main display's place.
- Evasion, Divine Shield, Divine Protection, Lay on Hands, Deterrence, Mana Shield, Shadow Ward, Fire Ward, Frost Ward, Pummel and Counterspell now follow their toggle; Death Coil, Ice Barrier and Earth Shock used as a defensive or interrupt have their own ability list entry, with the same keybind and button glow.
- Protection Warrior, Protection Paladin and Guardian are now treated as tanks: outside dungeons, an enemy hitting you in melee can count toward the enemy count before you attack it.
- Arms and Fury Warrior, Rogue, Warlock, Balance and Feral now estimate how long a lone target will live, and can save cooldowns for the end of the fight, skip bleeds and damage-over-time spells on a dying target, and use finishers earlier.
- With several enemies, or for the first few seconds on a new target, they plan for a long fight; switching back to an enemy whose nameplate stayed shown resumes its estimate, a sudden burst of damage can blank it for a second, and it can be well off early and late in a fight.
- Energy, rage and mana: where the game allows, Hekili reads the 1% step your amount is in and corrects its estimate, including rage from hits you take.
- Mana costs given as a percent of base mana (Power Infusion, Shadowform, druid forms, some seals, totems and others) can differ by under a point from before.
- A missed or dodged instant such as Rake is noticed within about half a second and suggested again; when the Cooldown Manager shows a debuff missed, the next suggestion appears at once, and a debuff it shows landed is no longer taken away by another attack's miss.
- When the game hides enemy identities, as in dungeons, your debuffs are remembered when a nameplate appears late or returns, your target's low health is still read without a nameplate, and range checks keep updating.
- After you change target, a stacking debuff such as Sunder Armor or a cast-time spell already on its way counts on the enemy it was used on; an enemy reported dead and then alive no longer reads 0 health.
- Channel cut suggestions come at the channel's tick and stay until pressed, a target change decides them again, and a /reload mid-channel no longer raises an "Unknown buff: cast" error.
- Custom priorities: player and target health now follow health in whole-percent steps instead of reading 100, with no load warnings; target health reads at least 2 while alive and 100 briefly after a target change.
- Custom priorities: a line that tests your health without first checking that Hekili can read it gets a one-time chat warning, and a priority comparing a resource with more than 8 exact values gets a warning on its Source tab.
- Custom priorities: interrupt lines now wait for the game to say a cast can be interrupted, which has not been seen yet, so they will rarely light up; fight length and target time-to-die values follow the new estimate, and tanks can check whether they hold an enemy's attention.
### Known issues
- During a channel, the cut suggestion is chosen as if the channel were still running: an ability that waits for the channel to end is not shown, and one ready just after a tick may be suggested where the reference rotation would recast the channel.
- A cut suggestion can come a tick late, stay after its reason has passed, or appear between ticks right after a channel starts.
### Upgrade notes
- Every profile now shows defensives and interrupts in their own displays. To put them back in the main display, turn off "Show in Separate ... Display" under the Defensives and Interrupts toggles.

## v0.11.0

_Released 2026-11-20_

This release adds German, Spanish and French translations, makes Warrior rage timing more careful, and polishes several options screens.

### Warrior
- Rage-costing abilities, such as Fury's Bloodthirst, no longer count Unbridled Wrath rage from a white swing before it procs, so they may light up a moment later, once the rage is certain.

### Core and display
- New German translation (machine-assisted; native speakers are welcome to suggest fixes on GitHub).
- New Spanish translation for Spain and Latin America (machine-assisted; native speakers are welcome to suggest fixes on GitHub).
- New French translation (machine-assisted; native speakers are welcome to suggest fixes on GitHub).
- A critical tick late in one of your damage-over-time spells is no longer mistaken for a critical hit of the spell you just cast when that damage-over-time spell was applied instantly or its first hit was a critical hit. Crit-based effects such as Master of Elements' mana refund are no longer counted when they did not happen.
- As a side effect of that fix, a real critical hit that lands at the same moment as such a tick is no longer counted either, so your next spell can show as ready a moment late.
- Custom conditions that check how long until the target reaches a health percentage now read 3600 when the target's time to die is unknown, the same as other unknown times (they read 2520).
- The snapshot help text now suggests an enemy in the open world instead of training dummies, which Forever does not have.
- The Require Toggle dropdown in the ability list now shows the toggle's name (for example "Cooldowns") in its "Default" entry.
- Action Lists: an entry's Description and Conditions now come first, with its Caption, Label and Icon settings below them under Display.
- The Copy Priority button now uses the same copy icon as the note above it.
- The Cooldown Manager Reset button is wider, so longer translated labels fit.

### Known issues
- Fire and Frostfire Mage: after a travelling spell's first hit that was not critical, a late critical tick of its damage-over-time effect can still be counted as a critical hit of your next spell, so a Master of Elements refund may be counted that did not happen.

## v0.10.0

_Released 2026-11-19_

Hekili Forever v0.10.0 updates several default priorities to the newest wowsims builds, corrects rage and mana estimates for Warriors and Fire Mages, and adds an Italian translation.

### Druid
- Feral: the default priority now follows wowsims's simplified Feral priority, with one priority at every enemy count and new energy thresholds for Shifting Power and Ferocious Bite.
- Guardian: the default priority now follows wowsims's simplified Bear priority, with one priority at every enemy count, and Swipe is no longer suggested.
- Guardian: Barkskin and Frenzied Regeneration are no longer suggested based on your health, because the game hides your health from addons in combat.

### Hunter
- Survival (Melee): the default priority follows wowsims's new build with new talents and gear. Immolation Trap is now the first melee shot, and Major Mana Potion is suggested again. This build has not yet been checked in game.

### Mage
- Fire and Frostfire: the mana estimate no longer counts a Master of Elements refund for a critical tick from Fireball's or Pyroblast's burn, which could show a spell as affordable too early.
- Fire and Frostfire: a Fire spell's critical hit that lands at the same moment as a Fireball or Pyroblast burn tick no longer counts its refund, so the next spell can show as ready a moment late.

### Shaman
- Elemental: the default priority follows wowsims's newest build. Fire Nova comes before Elemental Mastery, Chain Lightning is suggested only above 40% mana, and Earth Shock on Revelation is suggested at any number of targets.

### Warlock
- Affliction: the default priority now suggests a Major Mana Potion, as wowsims's priority does.

### Warrior
- Unbridled Wrath now counts a 60% chance per swing and 1 rage per proc with every weapon, including two-handers, which used to count 2 rage.
- Heroic Strike and Cleave now count the rage they give from Unbridled Wrath and Reckless Swings.
- Protection: health-based defensives such as Last Stand, Shield Wall and Healthstone are no longer suggested, because the game hides your health from addons in combat.

### Core and display
- New Italian translation of the core interface, thanks to Sairiin.
- Simplified Chinese: Cooldowns now reads 爆发 where it means burst abilities, and the sequence options are translated, thanks to dodoels.
- A custom priority that checks your own health now shows a warning on the Warnings page, because that check never passes in combat.
- In a custom condition, `gcd` on its own now means the full global cooldown, as it already did in an imported priority.
- Custom priorities: `group_health` now averages you and party members 1 to 4, and `at_risk` now counts only members below 70% health instead of every living member.
- A separate Cooldowns, Interrupts or Defensives display now recommends an ability whose resources arrive within its Forecast Period, even when that period is longer than the Forecast window under Performance.
- At very high spell haste, the icons after the first no longer appear slightly early, because the global cooldown is never shorter than 1 second.
- Dominos users no longer get repeated Lua errors when Hekili reads keybindings before all action bars and buttons exist.

### Upgrade notes
- A copy of the Guardian or Protection Warrior priority made before this version keeps its health-based defensive lines. They never pass in combat and show a warning on the Warnings page.

## v0.9.0

_Released 2026-11-18_

Hekili Forever v0.9.0 follows the newest wowsims.com rotations for most classes, adds SimC sequences to custom priorities, and makes mana, energy and rage forecasts more accurate.

### Druid
- Feral: the default priority follows wowsims's new Feral build (Rend and Tear 5/5). Note: with two or three enemies it keeps the single-target priority, so players must determine for themselves whether to spread bleeds or not.
- Feral: a dodged or missed Ferocious Bite gives back 28 energy plus the extra energy it would have used; Idol of Ferocity and Idol of the Dream are now counted.
- Guardian: the default priority follows wowsims's new Bear build, with its own Swipe priorities for two and three enemies.
- Guardian: in the Timeline style, Maul no longer takes the now circle ahead of keeping up Lacerate and Demoralizing Roar.
### Hunter
- The Beast Mastery and Marksmanship weave priorities are retired; if you used one, you now run that spec's Turret priority, and Hekili tells you once.
- Beast Mastery Turret: Summon Hawk twice, then Arcane Shot, with no more Sniper Shot; until you learn Summon Hawk, it suggests Arcane Shot on its own.
- Survival Melee: runs out to reapply Serpent Sting while Strider Kick's speed is up and you have over 30% mana, and no longer suggests a Major Mana Potion.
- Arcane Shot and Summon Hawk cost 11% of base mana at every rank, and Sniper Shot now gets Efficiency's discount.
- Efficiency and Resourcefulness discounts apply after the cost is rounded, and they multiply when you have both.
- After an Arcane Shot, Summon Hawk is ready as soon as Arcane Shot is, since Improved Arcane Shot shortens both.
- Strider Kick's speed and Lacerating Strikes' bleed after Mongoose Bite are now tracked, and early-fight mana forecasts start from level 60 gear regeneration.
### Mage
- Robe of the Archmage, when worn, is suggested with your other cooldowns under the Potions toggle.
- Using a mana gem or Robe of the Archmage now adds its mana to the mana forecast, based on the gem you used.
### Paladin
- Exorcism and Holy Wrath wait until the target is confirmed Undead or Demon (any living enemy for the Exorcist talent's Exorcism), so they no longer show with no target, a friendly or dead target, or the wrong creature type.
- Retribution, Protection and Holy Shock Retribution start from current Forever mana regeneration until your own is measured.
- A second attack in the same instant as an Unsealed Wrath proc no longer stores or spends an extra Echo.
### Rogue
- Eviscerate no longer shows at 4 combo points when Slice and Dice has 6 seconds or less left (Mutilate builds still finish at 4).
- With Serrated Blades, Eviscerate shows only while Rupture has at least 3 seconds left.
- With Ghostly Strike, Hemorrhage also shows at 75 energy or more, not only while Garrote has at least 8 seconds left.
### Shaman
- Totemic Recall is now known: it takes your totems and their buffs down in the recommendations (the mana it returns is not counted yet).
- Enhancement: Stormstrike's cooldown is 8 seconds, and each Maelstrom Weapon stack cuts Lightning Bolt's cast time and cost by 20% at every talent rank.
- Mana Tide Totem counts its mana every 3 seconds (290 at top rank) instead of five times that, so mana is no longer overestimated while it is up.
### Warlock
- Affliction: follows wowsims's new Wrack priority. Bane of Doom is used only on two or more enemies, Bane of Agony and Amplify Curse no longer wait for Doom, Blood Fury is saved for Amplify Curse, and Major Mana Potion is gone.
- Bane of Havoc now waits for the global cooldown.
### Warrior
- A hit you block in full no longer counts as rage gained, and the rage expected from hits taken now follows the attacker's level.
- A missed, dodged or parried Execute no longer gives back part of its cost, and the extra rage it would have used stays yours.
- Overpower now shows after a dodge that comes soon after your last Overpower, instead of waiting 5 seconds from that Overpower.
### Core and display
- Spells that cost a share of base mana now cost what the game charges, rounded to the nearest mana (Stormstrike at level 60: 122, not 121), and discounts such as Bestial Wrath apply after rounding.
- Innervate now also multiplies mana regeneration from gear and buffs, while totem mana ticks such as Mana Spring stay as they are.
- Mana and energy estimates no longer start a little low when your out-of-combat regeneration matches the expected rate.
- Cooldown Manager icons that have proven themselves are remembered across logouts and reloads, so a debuff that misses in your first pull can be caught.
- A recommendation that changes and then changes straight back no longer flashes the other ability for a split second.
- ConsolePort: recommendations now show the controller button for spells on ConsolePort's action bars.
- Custom priorities can use SimC `sequence` and `strict_sequence` lines (with `restart_sequence` and `window.<name>.done`) in the Primary and AOE displays, each with a Sequences setting (on by default).
- A running sequence shows all its steps in its display, even a cooldown normally shown separately, unless that step's toggle is off.
- Custom priorities can declare windows in a `windows` list and open and close them with `open_window` and `close_window` lines (`name=` and `if=` only). You get a one-time warning when lines open and close the same window in one recommendation.
- A `variable` line can take `pure=1`, so each line that reads the variable works it out at that line.
- `/hekili set pause on` and `off` now pause and resume the displays, and `/hekili set <toggle> on` or `off` shows the same message as the toggle's keybinding.
- WeakAuras that react to Hekili's toggles now also see pause and resume, `/hekili set` changes and modes chosen in the options, and are no longer told about invalid mode words.
- Other addons can now follow Hekili's recommendations (see the wiki's Integration reference page), and can no longer take the place of the action bar glow, a display or the WeakAuras event.
- Debug snapshots keep each Cooldown Manager bar's last light and dark times when you change target or edit your bars.
- Simplified Chinese: the Cooldown Manager panel, overlays, Action Bar Glow and wowsims priority names are now translated.
### Known issues
- Warrior, Arms and Fury: Blackhand's Breadth, used in wowsims's latest gear sets, is not suggested yet.
### Known issues

### Upgrade notes
- A priority list named `windows` is now reserved for window declarations. A custom priority with an ordinary list of that name shows an error on that list until you rename it.

## v0.8.6

_Released 2026-11-17_

This release fixes several cases where Hekili kept recommending abilities that you shouldn't use, mostly after an attack missed or your stealth was broken.

### Druid
- Feral: Ravage and Pounce are no longer recommended after a mob attacks you and breaks your Prowl.

### Rogue
- Garrote and Ambush are no longer recommended out of stealth after your Ghostly Strike is dodged, parried or missed.

### Core and display
- Rake, Rip and other damage over time effects are no longer recommended again while they are still on the target after a recast missed or was resisted.
- If Hekili wrongly counts your damage over time cast as dodged, parried or missed while the Cooldown Manager still shows the effect lit, Hekili now tracks the effect again right away.

## v0.8.5

_Released 2026-11-16_

This release teaches Hekili many more Mage and Warlock spells, brings Hunter pet handling and more accurate mana and rage forecasts, and makes three custom-priority options work.

### Druid
- Whenever the game hides your form, Hekili now follows your form from the Cooldown Manager, as it does for a Paladin's seal.
- Reflection now counts 17/33/50% of your Spirit regeneration while casting, by rank, so you are no longer shown short of mana for too long, and Innervate is valued in full.
- Bear: the rage from your first swing of a fight is now expected when that swing lands, so the first icons of a pull follow it.
- Feral: the Max Energy option on a Ferocious Bite line in a custom priority now works: the line waits for full energy, so Bite gets its whole bonus.

### Hunter
- Every Hunter priority now starts with Call Pet when your pet is not out and Revive Pet when it is dead, shown only when you can cast them; a Lone Wolf Marksman is never asked to call a pet.
- Improved Revive Pet now makes Revive Pet faster and cheaper by rank.
- During Bestial Wrath, The Beast Within now halves your mana costs, so shots are no longer held back for mana you have.
- Bestial Wrath is now suggested only while your pet is out and alive.
- Resourcefulness now counts for 30 seconds after a melee or ranged ability crits (not Auto Shot or white swings), worth 50% of your Spirit regeneration while casting at 2/2.
- Serpent Sting is now timed from when it lands on the target, so its refresh is no longer shown about a third of a second early.

### Mage
- Hekili now knows these spells: Arcane Explosion, Flamestrike, Blast Wave, Blink, Mana Shield, Fire Ward, Frost Ward, Frost Blast, Polymorph, Arcane Intellect, Dampen Magic, Amplify Magic, Mage Armor, Ice Armor and Frost Armor. Casting one yourself now spends its mana and starts its cooldown in the recommendations.
- Clearcasting, Arcane Power and Frost Channeling now apply to these spells, and casting an armor ends the other one.
- Hekili can now read their buffs and debuffs, plus Ignite, Frostbite, Impact, Chilled and Improved Counterspell, from the Cooldown Manager.
- Arcane Meditation now counts at every rank (17/33/50% of your Spirit regeneration while casting), not only at 3/3.
- Mana regeneration while casting now depends on your armor: Mage Armor adds 50% only while it is up, and Ice Armor and Frost Armor add none. Changing armor in combat takes effect at once.

### Paladin
- Your seal now follows the Cooldown Manager's Seals entry in combat, so Hekili notices a seal that ends or is removed early. Which seal you have still comes from the one you cast last.
- A seal that briefly disappears from the Cooldown Manager now comes back as soon as it shows again.
- Fixed a seal sometimes being treated as active with none on, which led to Judgement being suggested anyway.

### Rogue
- Shank is no longer recommended while on cooldown after you learn rank 2.

### Shaman
- Stormstrike, Poison and Disease Cleansing Totem, Earthbind Totem and Grounding Totem now cost the right mana at your level, not the level-60 amount.
- Totemic Focus now lowers your totems' mana cost and no longer makes Stormstrike look cheaper than it is.
- The Polished Driftwood Icon relic now counts its 8% of your Spirit regeneration while casting.
- Elemental: a Revelation charge gained while a Lightning Bolt or Chain Lightning is still casting is now kept for your next spell, such as Earth Shock.

### Warlock
- Hekili now knows these spells: Fear, Howl of Terror, Banish, Subjugate Demon, Shadow Ward, Inferno, Demon Skin, Demon Armor, Detect Invisibility, Curse of Tongues, Curse of Exhaustion, Health Funnel, Drain Mana and Fel Domination. Casting one yourself now spends its mana and starts its cooldown in the recommendations.
- Fel Domination now makes your next summon 5.5 seconds faster for half the mana.
- Hekili can now read these spells' effects, plus Soul Harvest, Aftermath and Bane of Havoc, from the Cooldown Manager.

### Warrior
- Fury: Reckless Swings' rage is now counted on your coming swings, including one that just landed, so a rage spender waiting on it shows on time.
- The rage from your first swing of a fight is now expected when that swing lands, so the first icons of a pull follow it.

### Core and display
- When a fight starts, the first icon now switches to its in-combat choice at once instead of one update late.
- An ability waiting on mana now counts down evenly and turns ready closer to when you have the mana.
- Innervate now counts for every mana user: one cast on you by another Druid before the fight raises your mana regeneration. One cast on you in combat is not seen.
- Divine Spirit, Prayer of Spirit, Mark of the Wild, Gift of the Wild and Spirit Tap now stop counting toward your Spirit as soon as they fall mid-fight, at the buff's own rank.
- Spirit, spell power and rating changes out of combat (buffs, food, talents) are now picked up at once, so pre-pull Life Taps and Spirit-based effects use your current stats.
- Ranged attack speed changes out of combat (a new ranged weapon, quiver or buff) now update the shot timer at once.
- Drinking a Major Mana Potion or using a Demonic Rune now adds its average mana, so spells you can afford again are recommended right away.
- The first moment of a mana burst such as Evocation no longer lowers Hekili's estimate of your mana regeneration for the rest of the fight.
- Trolls: Berserking used in combat now shortens your global cooldown, cast times and swings in the recommendations while it is up.
- When the Cooldown Manager shows that a debuff of yours missed (such as Rake), the refunded energy or rage is now given back, so your next ability no longer looks unaffordable for a moment.
- Custom priorities: `interrupt_global=1` on a channeled spell's line now lets any higher line break the channel once it is ready. Any `interrupt_if` or `interrupt=1` on the same line still decides when the channel breaks.
- Custom priorities: the Use While Casting option now works. An instant ability's line can be recommended during your cast or channel; abilities with a cast time still wait.
- Custom priorities: off-hand weapon DPS now reads your off-hand weapon instead of your main hand.
- Debug snapshots now show your Cooldown Manager bars as Hekili reads them, including which tracked effects are on your bars.

## v0.8.3

_Released 2026-11-15_

This release fixes a Beast Mastery Hunter sequence that stopped after the first fight, and buffs that could be read as always up for some Priest and Shaman talents.

### Hunter
- Beast Mastery: the Summon Hawk, Summon Hawk, Arcane Shot sequence now starts again in every fight. Before, it was recommended only in the first fight after a reload.

### Priest
- Spirit Tap: if the game lists the talent itself as a permanent buff, Hekili no longer treats the Spirit Tap buff as always up, which overestimated your mana regen.

### Shaman
- Improved Stormstrike: if the game lists the talent itself as a permanent buff, Hekili no longer treats the buff as always up, which overestimated your mana regen.

### Core and display
- The same fix applies to a few other talents whose buff shares the talent's spell. Those buffs now count as up only while they are actually active.
- Debug snapshots now show each multi-step sequence, such as the Beast Mastery opener. Each entry shows whether the sequence is active, which step it is on, its last check result and the last cast that broke the sequence.

## v0.8.2

_Released 2026-11-14_

Hekili Forever v0.8.2 adds new Hunter, Frost Mage and Retribution Paladin priorities, teaches the addon many more spells and talents for every class, and fixes Clash, priority imports and several display issues.

### Druid
- Swiftmend, Wild Growth, Tranquility, Rebirth, Hibernate, Soothe Animal, Abolish Poison, Cure Poison, Remove Curse, Revive and Cat Form's Feral Charge now spend their mana and start their cooldowns in Hekili when you cast them yourself.
- Brutal Impact (Bash), Naturalist and Tranquil Spirit (Healing Touch), Improved Tranquility and Moonglow (Nature's Grasp) now change cooldowns and costs as they do in game.
- Nature's Swiftness is now used up by Healing Touch, Regrowth, Rebirth, Entangling Roots, Hibernate and Soothe Animal, not only Wrath.
- The Cooldown Manager now follows Bash, Feral Charge, Frenzied Regeneration, Improved Starfire, Leader of the Pack, Moonkin Aura and the new spells.

### Hunter
- New priorities from wowsims.com: Beast Mastery, Marksmanship and Survival Turret (stand and shoot, no melee) and Survival Melee (two weapons with Aspect of the Beast).
- The Turret priorities are now the default for all three specs. If you never picked a priority, you move to Turret; a priority you picked stays. The melee-weave priorities can still be chosen.
- Bestial Wrath now costs 12% of base mana. All traps share Immolation Trap's 30 second cooldown, and Survivalist's Discipline and Improved Stings shorten the trap, Deterrence and Viper Sting cooldowns.
- Stings, utility shots, Volley, Intimidation, Counterattack, Deterrence, Disengage, Feign Death, Flare, Scare Beast, Trueshot Aura, Mend Pet and the other aspects now spend their mana and start their cooldowns when cast manually, and their buffs show in the Cooldown Manager.
- Rapid Recuperation now counts its mana regeneration for 15 seconds after each Serpent Sting.

### Mage
- Frost now has its own priority, Frost (wowsims.com), and a Mage with the most points in Frost gets it automatically. It uses Frostbolt, Cone of Cold at 5 Winter's Chill stacks, Cold Snap, Ice Barrier for Frigid Power, and Ice Lance with Fingers of Frost.
- Frost Nova and Ice Block are now tracked, and Cold Snap resets them. Ice Block is under the Defensives toggle.

### Paladin
- Retribution has a second priority, Holy Shock (wowsims.com), picked automatically when you have Holy Shock talented. Other Retribution builds keep the existing priority.
- The heals, blessings, Divine Shield, Divine Protection, Hammer of Justice, Repentance, Divine Intervention and other utility spells now spend their mana and start their cooldowns when cast manually. Forbearance is applied, and Divine Shield and Divine Protection share a cooldown.
- Purifying Power, Sacred Duty, Guardian's Favor, Improved Hammer of Justice, Turn Evil and Benediction now shorten cooldowns and costs, and Sanctified Judgement counts at every rank.
- Hekili's mana estimate is now more accurate after a seal, so abilities are held back less often.

### Priest
- Heals, Fade, Psychic Scream, dispels and other utility spells now spend their mana and start their cooldowns when cast manually.
- Soul Warding, Improved Healing, Divine Fury, Improved Mana Burn and Improved Psychic Scream now change costs, cast times and cooldowns.
- With 5/5 Spirit Tap, Hekili counts its bonus Spirit and mana regeneration for 15 seconds after you kill an enemy that gives experience. This does not apply in dungeons or raids.

### Rogue
- Relentless Strikes now counts its average energy at every rank and combo-point count.
- Feint, Gouge, Kidney Shot, Cheap Shot, Sap, Blind, Evasion, Sprint and Distract now spend their energy and start their cooldowns when used manually.
- Elusiveness, Endurance, Camouflage, Dirty Tricks and Dirty Deeds now change cooldowns and costs, and Preparation finishes every other Rogue cooldown.
- Hekili's energy estimate is now more accurate around finishers.

### Shaman
- Frost Shock (sharing the shock cooldown), Healing Wave, Lesser Healing Wave, Chain Heal, Riptide, Ghost Wolf, Purge, the cures and Totemic Call now spend their mana and start their cooldowns when cast manually.
- Totemic Focus, Guardian Totems, Improved Healing Wave, Tidal Focus and Improved Ghost Wolf now apply. Nature's Swiftness is now used up by the heals and Ghost Wolf.
- The Cooldown Manager now follows totems, Stormstrike, Flurry, Elemental Devastation, Improved Stormstrike and the new spells.

### Warlock
- With Soul Harvest, Hekili counts its mana regeneration for 10 seconds after your Drain Soul target dies and gives experience. This does not apply in dungeons or raids.

### Warrior
- Improved Bloodrage now boosts the rage from every tick of Bloodrage, not only the first.
- Improved Berserker Rage now gives 5 or 10 rage, and Improved Intercept, Improved Shield Wall and Improved Disarm now shorten those cooldowns.
- Fury: Reckless Swings' rage now arrives with each empowered swing instead of all at once when cast.

### Core and display
- Mana regeneration while casting now follows your talent ranks (Meditation, Mindfulness at its full 50%, Bestial Discipline, Reverence, Arcane Meditation at 3/3).
- An ability that becomes affordable right after the global cooldown keeps its spot, so there are fewer brief icon flashes (for example Shifting Power for Feral).
- The Clash setting now works as described. Items (trinkets, potions) now have their own working Clash setting.
- With the Cooldown Manager on, a missed debuff (such as Rake or Faerie Fire) is no longer shown as up for its full duration after a form change before a pull.
- In an instance with enemy nameplates off, Hekili now tells you once that it is counting only your target.
- Rogues and Feral Druids: recommendations update immediately when your combo points move to a new target.
- Melee specs: the Enemy Range Radius slider now shows 10 yards instead of an empty value.
- Imported priorities no longer break lines that use min(), max() or ^.
- In priority conditions, `prev.last` and `prev.<ability>` now work for the first icon, and the `interrupt=` option now works for channeled spells.
- The priority editor has new Label, Label Condition, Icon and Icon Condition fields, with a texture preview for icons.
- The Priorities list in the options opens on your current spec and marks the active priority with a green check.
- The "SimC Wiki" link is now "APL Reference" and opens the Hekili Forever wiki page on priority expressions.

### Known issues
- The Hunter Turret priorities have not been tested in game yet, so their recommendations may be off.
- Fury: the upcoming-ability icons do not yet count the rage from Reckless Swings' swings. The first icon is correct.

## v0.8.1

_Released 2026-11-13_

This release stops several mana abilities from being recommended at full mana on lower-level characters.

### Druid
- Feral, and Guardian in Cat Form: Innervate is no longer recommended at full mana on characters below level 60. It now waits until your mana is low for your own mana pool.

### Priest
- Shadow: Dark Sacrifice is no longer recommended at full mana on characters below level 60. It now waits until your mana is low for your own mana pool.

### Warlock
- Affliction, Demonology and Destruction: Life Tap is no longer recommended every global cooldown at full mana on characters below level 60. It now waits until your mana is low for your own mana pool.

## v0.8.0

_Released 2026-11-13_

v0.8.0 adds target-swap suggestions to the wowsims.com priorities, counts dungeon enemies from their nameplates, can glow your real action bar buttons, and fixes many class recommendations.

### Druid
- Feral and Guardian (Cat Form): Claw replaces Shred while your target is attacking you, or with fewer than 2 points in Shredding Attacks. Shred still shows with Clearcasting unless the target is attacking you.
- Claw now shows as soon as you have its energy. In dungeons the game hides who your target is attacking, so Shred is assumed as before. Turn on "Always Behind" if you can always get behind your target.
- Balance: Eclipse and Nature's Grace are read in combat. Starfire's cast time follows Improved Starfire, Eclipse and Nature's Grace, and Wrath's follows Nature's Grace.
- Balance: Nature's Swiftness makes only the next Wrath instant, and each Starfire uses up one Eclipse charge, so later casts no longer show the wrong cast time.
- Balance: Nature's Grace now shortens the global cooldown too, so recommendations after a crit come on time.
- The Haruspex's Garb 3-piece bonus lengthens Faerie Fire by 5 seconds.
- Faerie Fire in Cat Form now takes the 1-second global cooldown, so the next ability (such as Rake) is no longer shown about half a second late.
- Shifting into Cat Form sets your energy as the game does: none without Furor. Shifting into Bear Form counts Furor's 10 rage.
- Rage now drains out of combat at 1.25 a second in any form, so Cat Form no longer keeps rage you don't have. Feral Charge outside Bear Form costs no rage.
- After a /reload in combat, energy refills at 10 a second right away instead of staying low.
### Hunter
- Rapid Killing now shortens Rapid Fire's cooldown by 60 seconds a rank, so the second Rapid Fire shows sooner in long fights.
- Cryptstalker set bonuses are counted: Rapid Fire lasts 4 seconds longer, and Multi-Shot and Aimed Shot cost 20 less mana.
- Custom priorities can check Aspect of the Cheetah and Dazed.
### Mage
- Fingers of Frost is tracked correctly, and Fire Blast uses a charge when you cast it.
- Combustion ends with its crit counter, and Master of Elements' mana refund counts when you see a Fire or Frost spell crit.
### Paladin
- Seal of Justice, Seal of Light and Seal of Wisdom now count as a seal for Judgement.
- Protection (wowsims.com) suggests Templar's Bulwark whenever it is ready and Cooldowns are on.
- Retribution: each landed swing stores an Echo of the seal that was up when you swung, even if you change seals before the hit shows, so seal twists are timed correctly.
### Priest
- Shadow (wowsims.com) counts Dark Inspiration as soon as you cast Mind Blast, so the mana estimate includes it.
- Utility auras are now available to custom priorities.
### Rogue
- A Shank at 5/5 Boot Knife counts its 2 combo points. The opening Poised discount (plus Composure) is now priced in, so the first recommendations after a pull see your real energy.
- The Remorseless buff now shows when the game reports it.
- After a /reload in combat, energy refills at 10 a second right away.
### Shaman
- Elemental and Enhancement (wowsims.com): with Recommend Target Swaps on, Flame Shock is suggested on other enemies, up to 3.
- Stormstrike's debuff on your target now shows with your other auras.
- A totem you drop shows its buff for the totem's life and removes the buff of the totem it replaces. Mana Tide Totem adds its mana.
- Improved Stormstrike (2/2) is applied by Stormstrike, and a dodge or parry on you readies Stormstrike.
- Maelstrom Weapon's effect on Lightning Bolt now scales with talent rank: 4% a rank, per stack.
- Nature's Swiftness makes the next Lightning Bolt or Chain Lightning instant. The Burning Totem relic lengthens Flame Shock.
- Flurry, Elemental Devastation and Windfury Totem's attack power buff now show when the game reports them.
### Warlock
- wowsims.com priorities: with Recommend Target Swaps on, you are shown your curse and Corruption on other enemies (plus Immolate for Demonology, Shadow Brand and Destruction).
- Destruction is also shown Bane of Havoc on another enemy, one at a time. SM Ruin suggests no swaps.
- If you lack your spec's usual filler (Wrack, Incinerate or Searing Pain), you are now shown Shadow Bolt instead of Life Tap at full mana once your damage-over-time spells are up.
- The final Life Tap now shows only when you can't afford Shadow Bolt.
- Destruction without Incinerate no longer shows Immolate on every global cooldown. It returns only when Immolate would wear off within a Shadow Bolt cast.
- A hard-cast Shadow Bolt no longer uses up Shadow Trance. Shadow Trance and Decimation are also read from the spell's glow in combat.
- Affliction and Shadow Brand (wowsims.com) react to the Revelation enchant's proc. Destruction (wowsims.com) tracks Shadow and Flame the way wowsims does.
- Doomcaller's Attire set bonuses are counted when you wear them.
### Warrior
- Deep Wound, Flurry's three charges, Retaliation's 30 charges and Gore Drinker's buff are now tracked correctly.
- Custom priorities can check Weaponmaster's auras while you hold the matching weapon. The sword's extra attack is not predicted.
- Rage drains out of combat at 1.25 a second, so you are no longer shown rage you don't have.
### Core and display
- Recommend Target Swaps now works with the wowsims.com priorities. It is off by default: right-click a display, or turn on Allow Target Swaps in the spec's options.
- Hekili remembers the debuffs you put on each enemy you target; in dungeons it remembers enemies by their nameplate.
- Dungeons: enemies are now counted from their nameplates, so area-of-effect recommendations and target swaps work there. With enemy nameplates or Count Nameplates off, Hekili counts one enemy.
- Ranged specs now count enemies out to 30 yards and Hunters to 35; melee specs stay at 10. Beyond 10 yards, only enemies in combat count.
- New Action Bar Glow page (off by default): your real buttons glow gold for the first recommendation and blue for the second.
- Action Bar Glow works on the game's keyboard and gamepad bars and on ElvUI, Bartender and Dominos, even with the icons hidden.
- SpellFlash options are removed (they never worked on Forever) and saved SpellFlash settings are ignored. The useless Filter by Time-to-Die option is hidden.
- Target distance now comes from LibRangeCheck in steps of about 5 yards. If it stops answering, the distance counts as unknown after 1.5 seconds.
- A display style's melee range check no longer causes a Lua error in dungeons.
- Dungeons: tabbing between targets no longer makes debuffs you already applied (such as Faerie Fire) look missing and get recommended again.
- The Revelation weapon enchant buff (Mage, Priest, Druid, Hunter, Paladin) and the Undead's Touch of the Grave now show when the game reports them.
- Gnomes: Eureka! now lasts 8 seconds and makes covered abilities cost 10% less, so it is still suggested closer to the end of a fight.
- Custom priorities can check the kind of weapon in your main hand, off hand and ranged slot (dagger, sword, axe, bow, wand and more).
- Custom priorities can put a text label on a line's icon or show a different icon, each optionally only while a condition holds.
- Update Hekili and its class addons together: a mismatched pair loads no priorities and says to update the older one.
### Known issues
- Target swaps need enemy nameplates shown (Show Enemy Nameplates and Show All Nameplates), in the open world too.
- An enemy whose nameplate disappears is forgotten, so its debuff may be suggested again.
- Time left on your debuffs on enemies you aren't targeting is estimated, not read.
- A debuff that spreads on its own is counted only where Hekili models the spread.

## v0.7.3

_Released 2026-11-11_

This release shows your controller buttons on the recommendation icons when you play with a gamepad.

### Core and display
- Recommendations now show the controller buttons that cast them when the ability is on the game's own gamepad action bars, including modifier bars and form bars.
- The buttons are drawn as the game's button pictures in your controller style, on the icon where keybinds normally sit.
- Gamepad keys bound on normal action bars now show as pictures too; number-pad keys still show as keyboard text.
- The Generic controller style shows X, Y, B and A, matching the game's gamepad bars.
- A new Gamepad tab in each display's style options sets the button pictures' anchor point, X and Y offsets, and size, separately from keyboard keybind text.
- The ConsolePort button options now live in the Gamepad tab, and your saved choices carry over.

## v0.7.2

_Released 2026-11-10_

Feral and Guardian Druids now get suggestions that follow their current form, and several wowsims.com priorities now use your race's cooldown whatever your race.

### Druid
- Feral (wowsims.com): in Bear Form you now get the Guardian suggestions; in caster form you still get Feral's.
- Guardian (wowsims.com): in Cat Form you now get the Feral suggestions; in caster form you still get Guardian's.
- The settings for the other form's suggestions now appear on your specialization's page under their own heading, and each specialization keeps its own values.

### Hunter
- All three wowsims.com priorities now suggest your race's cooldown the way wowsims uses it, whatever your race; before, only one race got it.

### Mage
- All three wowsims.com priorities now suggest your race's cooldown the way wowsims uses it, whatever your race; before, only one race got it.

### Paladin
- Protection (wowsims.com) now suggests your race's cooldown, such as Stoneform, the way wowsims uses it, whatever your race; before, only one race got it.

### Priest
- Shadow (wowsims.com) now suggests your race's cooldown the way wowsims uses it, whatever your race; before, only one race got it.

### Rogue
- All three wowsims.com priorities now suggest your race's cooldown the way wowsims uses it, whatever your race; before, only one race got it.

### Shaman
- Enhancement (wowsims.com) now suggests your race's cooldown the way wowsims uses it, whatever your race; before, only one race got it.

### Warlock
- Affliction and SM Ruin (wowsims.com) now suggest your race's cooldown the way wowsims uses it, whatever your race; before, only one race got it.

## v0.7.1

_Released 2026-11-10_

This release attempts to fix Paladin Exorcism suggestions in dungeons.

### Paladin
- In dungeons, where the game hides a target's creature type, Exorcism is no longer suggested on targets it cannot hit, since it only works on Undead and Demons. This is an experimental fix based on evidence gathered on a Druid and not yet been confirmed in game.

## v0.7.0

_Released 2026-11-10_

Hekili Forever 0.7.0 picks some Druid, Mage and Warlock priorities from your talents, adds a Cooldown Manager options panel, reduces icon flicker and brings every class's wowsims.com priorities up to date.

### Druid
- A build with all three points of Thick Hide now runs the Guardian priority on its own, and a single stray point keeps a Feral build on Feral.
- Feral: Poised is now counted, so out of combat at full energy your next Claw, Rake, Shred, Ravage, Pounce, Rip, Ferocious Bite or Cower costs 10 less energy.
- Guardian follows the current wowsims bear priority (Tauren) and uses the Movement toggle: Bear Form first when you're out of it, Faerie Fire only while the debuff is down, Lacerate kept at 5 stacks, plus Barkskin, Enrage and Feral Charge. Berserk is no longer shown because it has left the game.

### Hunter
- Beast Mastery, Marksmanship and Survival show melee strikes once an Auto Shot has gone off since your last swing, replacing the old timing window, and show shots otherwise. Survival uses a new talent build.

### Mage
- A Fire build with Ice Shards now runs the Frostfire priority on its own.
- Arcane Missiles under Missile Barrage no longer spends Clearcasting, and Arcane Missiles can now give Clearcasting when it starts and on each missile, at most once a second.
- Arcane, Fire and Frostfire follow wowsims as of 7 November 2026.

### Paladin
- Retribution and Protection follow the current wowsims: Retribution is unchanged and Protection casts Holy Shield rank 4.

### Priest
- Shadow has a new Prefer Starshards option, off by default and only useful if you know Starshards. When on, it shows Starshards before Mind Flay whenever Mind Blast is 4 seconds or more from ready.
- Shadow and Smite follow the wowsims build of 7 November. Shadow uses its new talent build and casts Elune's Light (Night Elf) or Eureka! (Gnome) when Shadow Word: Pain and Devouring Plague have 10 s left (8 s for Eureka!) instead of on cooldown.

### Rogue
- All three specs follow the game's talent rework (wowsims as of 7 November 2026). Shank (all specs) and Death Mark (Subtlety) are now on the priorities, and Venom, Cutthroat, Thousand Cuts and Murder are gone.
- Subtlety gets Ghostly Strike back, assuming you stand behind the target, and Ghostly Strike now lets your next Ambush or Garrote skip Stealth.
- Preparation also resets Riposte. Flawless Execution makes Eviscerate cost 15 less, Efficient Strikes makes Sinister Strike and Hemorrhage cost 3 or 5 less, and Mutilate has three ranks.
- If your custom priority checks whether Riposte is usable, copy the new Riposte check from the built-in Combat priority, because the old name no longer works.

### Shaman
- Elemental and Enhancement follow the current wowsims build: Chain Lightning costs about 70% more mana, Stormstrike's cooldown is 6 seconds, and Enhancement gets its area Chain Lightning back, timed by your next weapon swing.
- Elemental: Lava Burst is gone from the game and the priority. Chain Lightning now also shows on a single target above 40% mana, Earth Shock waits for a single target, and Water Shield comes before Searing Totem.

### Warlock
- These priorities are now picked from your talents: an Affliction build with Ruin and no Wrack runs SM Ruin, and a Demonology build with Improved Shadow Bolt runs Shadow Brand.
- All five priorities follow the wowsims build of 7 November. Affliction, Demonology, Destruction and Shadow Brand open with a pre-pull Shadow Bolt or Soul Fire, and Demonology and Destruction use Life Tap below 35% mana while Affliction stays at 30%.
- Affliction uses Bane of Doom, Death Coil and Life Tap, uses Shadow Bolt only on Shadow Trance, and uses Siphon Life again (not while channelling Wrack).
- Destruction has new Hellfire, damage-over-time and cooldown sections and refreshes Immolate during Incinerate's cast. It uses Searing Pain and Death Coil as end-of-fight fillers and now uses the Movement toggle for Hellfire.

### Warrior
- Arms, Fury and Protection follow the wowsims build of 7 November:
  - Flurry, Bloodthrill and Improved Tactical Mastery have fewer ranks.
  - Raging Blows is now Improved Whirlwind: Whirlwind's cooldown is 1 s shorter per rank, and Cleave and Whirlwind no longer cost 3 less rage.
  - A stance swap keeps at most 25 rage, and Piercing Howl's cost now includes Focused Rage and Booming Voice.
- Arms uses Slam through the execute phase and Whirlwind from two targets. Slam now has a 15 s cooldown (10 s with Improved Slam).
- Fury uses the new Reckless Swings talent before the pull and on its 15 s cooldown. It uses Cleave from 25 rage and Bloodrage timed by your next weapon swing.
- Protection opens with Bloodrage, Battle Shout, Retaliation and Defensive Stance. It uses Heroic Strike from 20 rage, moves Revenge earlier, and puts Retaliation under the Cooldowns toggle.

### Core and display
- Automatic picks never replace a priority you chose yourself or a custom priority. This covers picking it, its Active toggle, `/hekili priority` and Activate on a spec page. `/hekili priority default` hands the choice back, and a notice tells you when Hekili switches.
- Every class's talent list now matches Forever's talent trees, so points per tree are counted correctly and a hybrid build close to a tie gets the right spec's priority.
- Hekili now always uses the Cooldown Manager: whenever one of its bars shows one of your auras, Hekili corrects whether it thinks that buff or debuff is up. There is no on/off setting.
- The new Cooldown Manager options panel has one switch per aura; turn one off and Hekili ignores that aura there.
  - Gold means the aura is on a bar. Grey means it isn't, and the switch applies once you add it.
  - Changes apply after combat.
- An ability waiting for mana, rage or energy now shows as ready only once you surely have enough, so pressing it no longer fails. It can light up about 0.2 s later than before.
- The first icon flickers much less: when it would swap between two abilities that are both still counting down, it keeps the current one for one more update. Ready abilities and anything after your own cast still show at once.
- Icons no longer briefly flash to the next ability as a cooldown comes back.

### Known issues
- Guardian Druids: Hekili doesn't yet count the rage you gain from hits you take. Lacerate, Primal Bite and Maul show only once the game reports the rage, and the icon can lag behind your real rage.
- Fury Warriors: the rage from Reckless Swings is counted the moment you cast it.
- Subtlety Rogues: Death Mark's payout and Boot Knife's chance of a combo point aren't counted yet.

### Known issues

### Upgrade notes
- Update Hekili together with its class addons. A mismatched pair loads no priorities and says "update the older one".
- Druids: if you chose Feral yourself on 0.6.2 and have all three points of Thick Hide, you may be switched to Guardian at first login without a notice. Press "Activate Feral" on the Feral spec page once and your choice stays.

## v0.6.2

_Released 2026-11-08_

This hotfix makes Hekili Forever recognize when you are in melee range, so melee abilities now appear and disappear correctly for Druids, Hunters and Warriors.

### Druid
- Feral: Shred, Claw and your other damage abilities are now recommended in melee range; before, only Prowl or Faerie Fire was shown.
- Maul is no longer recommended once your target is beyond melee range.

### Hunter
- Survival: Mongoose Bite, Wing Clip and Strider Kick should now be recommended correctly in melee range. This has not yet been confirmed in game.
- Raptor Strike is no longer recommended once your target is beyond melee range.

### Warrior
- Heroic Strike is no longer recommended once your target is beyond melee range.

### Known issues
- Feral: when you stand in front of your target, Shred is still recommended even though the game refuses it, and Claw is not offered in its place.

## v0.6.1

_Released 2026-11-07_

This small fix release stops the font outline setting "None" from breaking the display.

### Core and display
- Setting a font's outline Style to None no longer causes a Lua error that kept the display from appearing. The display now shows with plain, unoutlined text.

## v0.6.0

_Released 2026-11-06_

This release updates most wowsims.com priorities to wowsims as it was on 2 November 2026 and adds a Movement toggle, weapon imbue and poison tracking, a combo point fix for target switches, and lighter CPU and memory use.

### Druid
- Balance: follows the latest wowsims.com rotation; out of combat it shows Wrath to open after Moonkin Form, and Innervate shows only below 40% mana.
- Balance: Insect Swarm's duration now counts the Swarming Idol (+2 s) and the Grovekeeper Eclipse 5-piece (+3 s).
- Feral (wowsims.com): follows wowsims's adaptive list with the Movement toggle, and Faerie Fire shows only while its debuff is down.
- Feral: opening from Prowl now recommends Ravage, Faerie Fire waits while you are Prowled, and Prowl is no longer shown to cancel.
- Feral: after you switch targets, finishers no longer show while the new target has no combo points, and they come back when you switch back.
- Guardian: at low levels, Faerie Fire and Demoralizing Roar are no longer recast while the debuff is still on the target.
- Guardian: the Maintain Demoralizing Roar and Maintain Thunder Clap tooltips now say they recast the debuff only when it is missing.

### Hunter
- Beast Mastery, Marksmanship and Survival (wowsims.com) follow wowsims's 2 November Orc build, with consumable lines and Bestial Wrath on cooldown.
- Shots show only outside 8 yd, Wing Clip waits while Strider Kick is within 1.5 s of ready, and Beast Mastery below level 25 shows Arcane Shot.
- With Movement on, melee weave strikes can show at range from an Auto Shot until your next melee swing, and Raptor Strike ends the weave. With Movement off, they show only in melee.
- Strider Kick's cost now counts the Efficiency discount.

### Mage
- Arcane: uses Frostbolt as a filler only without Arcane Instability, adds Fire Blast, opens with Arcane Wrath and lines up cooldowns with Missile Barrage or Arcane Wrath.
- Fire: keeps Arcane Blast up, uses Scorch as a filler while Fire Blast is nearly ready, and opens with Pyroblast.
- Frostfire: opens with Pyroblast and shows Fireball while levelling until you learn Frostfire Bolt.
- Arcane Blast stacks now add 100% cost each and last 18 s, and Read Ley Line casts in 0.5 s.

### Paladin
- Protection: follows the latest wowsims.com rotation; Righteous Fury shows before the pull, and with Consecrated Ground, Holy Shock waits for Consecration.
- Protection: Holy Shield has four ranks costing 100, 150, 195 and 240 mana, learned at levels 30, 40, 50 and 60.
- Retribution (wowsims.com) follows the Unsealed Wrath priority:
  - Judgement and Holy Strike are held 0.1 s around a swing.
  - The pull opens with Judgement, then a seal while you close to melee (Movement toggle).
  - A fight started in melee kick-starts with Seal of Command.
- Low levels: Retribution re-seals only when Seal of Righteousness is down or under two global cooldowns from ending, and Protection only when Seal of Fury is down.
- Holy Strike's cooldown is 6 s with Shieldsworn, and Swift Judgement is a second Judgement on its own 60 s cooldown.

### Rogue
- Assassination, Combat and Subtlety (wowsims.com) follow wowsims's 2 November build; Combat builds with Sinister Strike and Subtlety with Hemorrhage again.
- Blood Fury and Elune's Light line up with Adrenaline Rush, and Cold Blood waits while Elune's Light is up.
- Eureka goes with Adrenaline Rush (or when Adrenaline Rush is further off than Eureka's cooldown), and builders wait while Eureka is about to be used.
- Riposte can be used in custom priorities, and Combat casts it first in the window after you parry.
- Your five poisons are now tracked on your weapons, in combat too, and a poison line in your precombat list also shows in combat while the poison is missing.
- After you switch targets, finishers no longer show while the new target has no combo points.
- Assassination no longer raises a Lua error after a /reload in combat.

### Shaman
- Enhancement (wowsims.com) follows wowsims's current build:
  - Magma and Windfury Totems, Water Shield only while it is down, Fire Nova as the filler, and an AoE list.
  - Magma Totem lasts 40 s with Trial by Fire 2/2.
  - A weapon imbue reminder (Flametongue, or Rockbiter before level 10) leads the list while your main hand has none.
- Elemental (wowsims.com): on-use items are used on cooldown, and Elemental Mastery, Blood Fury and Berserking wait for Flame Shock on the target.
- Elemental: Mana Spring Totem counts at your real rank from the first fight of a session.
- Fire Nova's mana cost now matches the game at every rank (375 at rank 5, was 520).
- Chain Lightning and Mana Tide Totem costs and rank levels are corrected (Chain Lightning rank 4 is 315 mana, was 485).
- Weapon imbues (Rockbiter, Flametongue, Windfury, Frostbrand) are tracked in combat too, and an imbue line in your precombat list also shows in combat while the imbue is missing.
- Stoneskin, Healing Stream, the resistance totems, Windwall, Tremor, the cleansing totems, Sentry, Earthbind, Stoneclaw and Grounding can now be cast and tracked in custom priorities. Their buffs can be checked too.

### Warlock
- Demonology, Shadow Brand, Destruction and SM Ruin (wowsims.com) follow the new Human builds, with Life Tap below 30% mana and Major Mana Potion and Demonic Rune lines.
- SM Ruin keeps Corruption, Siphon Life and Immolate up, casting each when it is down or about to fall off.
- Demonology and Shadow Brand use the Movement toggle: Hellfire on three or more enemies can show at range.

### Warrior
- Arms and Fury (wowsims.com) follow wowsims's 2 November build; Death Wish, Recklessness and racials are used on cooldown, and Hamstring no longer shows while levelling.
- Fury: Whirlwind comes before Bloodthirst, and Overpower weaving (a swap to Battle Stance for Overpower) is back.
- Arms: Heroic Strike is held when you have Improved Slam.
- In Battle Stance, Overpower no longer shows on another player's dodge.
- Rage tracking now doubles rage from white critical hits and counts rage from hits taken in Defensive Stance and Shield Wall.

### Core and display
- New Movement toggle, on by default: supported priorities show the next ability while out of range. Turn it off under /hekili, Toggles, Movement.
- Sharpening stones and weapon oils no longer count as a weapon imbue or poison.
- The priority editor can add Open Window and Close Window lines; no built-in priority uses them yet.
- An ability held back from your melee swing now counts down to just after the swing instead of briefly disappearing.
- Fewer one-moment flashes of a filler as a cooldown comes back.
- Enemies you kill leave the target count at once, so AoE and cleave lines are no longer held back.
- Your mana estimate stays right at low frame rates when a cast grants a free-cast proc.
- No more Lua errors from nameplates in dungeons and raids.
- A display that fails to build reports its error once and stays blank instead of erroring on every redraw.
- Import boxes reject broken strings with a message, and /hekili lock no longer errors before you have unlocked.
- Lighter in big pulls and raids: less memory use, fewer refreshes from auras, and no listening to group addon messages. Buffs still show within about 0.2 s.
- Out of combat with no hostile target, icons refresh every 1.5 s; changing target, casting or entering combat still refreshes them at once.
- The Auto Snapshot option and the experimental damage meter and Cooldown Manager options are removed, and those experimental features are now off.

### Known issues
- Many updated priorities have not been checked in game yet, and more wowsims updates follow in 0.6.1 and later.
- Elemental (wowsims.com) still has a Lava Burst line (it is skipped), and the rest of the rotation is not yet re-tuned for Lava Burst's removal.
- Survival: with an empty mana pool in melee, the first icon can switch between Raptor Strike and Strider Kick about once or twice a minute.
- Warlock: after a Demonic Rune or Major Mana Potion, Life Tap may show for up to 40 s even though your mana is high.
- In dungeons and raids, only one enemy is counted, so AoE abilities are not recommended there.
- A display can occasionally fail to build and stay blank; the cause is still being investigated.

### Known issues

### Upgrade notes
- In custom or imported priorities, `energy.current` and `mana.pct` now give the addon's best estimate. Use `energy.lo` or `mana.pct_lo` for the old cautious reading.

## v0.5.0

_Released 2026-10-31_

This release makes mana predictions much more accurate for every mana class, so recommendations near your mana cost are steadier. It also adds an experimental Modern display option that shows the game's own cooldown and usability feedback.

### Druid
- Mana prediction now includes the Serenity Field trinket's Spirit buff (about 9 mana a second more for its 15 seconds).
- High Order Skyborne: Energized's doubled mana regen now counts in predicted mana, and Read Ley Line is tracked. Windshaper Skyborne don't get either.

### Hunter
- Mana prediction now includes Resourcefulness and Rapid Recuperation.
- Mana prediction now starts from measured regen rates for Beast Mastery, Marksmanship and Survival instead of a guess.
- High Order Skyborne: Energized's doubled mana regen now counts in predicted mana, and Read Ley Line is tracked. Windshaper Skyborne don't get either.

### Mage
- Evocation's mana now follows your actual mana regen instead of a fixed amount.
- Mana prediction now starts from measured regen rates for Arcane, Fire and Frostfire.
- High Order Skyborne: Read Ley Line is now recommended where the Mage priorities cast it, and Energized's doubled mana regen counts in predicted mana. Windshaper Skyborne don't get either.

### Paladin
- Retribution and Protection mana prediction now uses measured regen rates, so the icons follow you down to an empty mana pool.

### Priest
- Mana prediction now includes Dark Inspiration's Spirit.
- Dark Sacrifice's mana now follows your Spirit instead of a fixed amount.
- Shadow and Smite mana prediction now uses measured regen rates.

### Shaman
- Enhancement: mana prediction now includes Improved Stormstrike.
- Elemental and Enhancement mana prediction now uses measured regen rates instead of a guess.
- Mana Spring Totem's mana now counts only while your water totem is standing, not all the time.

### Warlock
- Mana prediction now includes Fel Energy from sacrificing your Voidwalker (2% of maximum mana every 4 seconds while it is up).

### Core and display
- Channels you paid mana for keep casting-rate regen until the channel ends, instead of switching back to Spirit regen after 5 seconds.
  - This covers Wrack, Drain Soul, Rain of Fire, Hellfire, Arcane Missiles, Blizzard, Hurricane and Volley.
  - Free channels, such as Evocation or a free Arcane Missiles, are not affected.
- Two abilities that are nearly tied on mana or energy no longer swap places in the first icon on every update as your resource ticks up.
- When your mana sits just under a higher-priority ability's cost, the first icon no longer flickers to a cheaper ability for one update.
  - The higher-priority ability keeps its countdown until you can afford it.
- Abilities can show as ready up to one update sooner. They stay on a countdown while the game says you can't afford them.
- New experimental Modern option in each display's Modern tab. It keeps your Classic or Timeline look and adds:
  - the game's own cooldown swipes;
  - an immediate grey when the game says an ability can't be used yet;
  - an optional proc mark on the next ability when the game lights its proc (off by default).

### Known issues
- With Timeline's Timers Out of Combat turned off, Modern's cooldown swipe still shows running cooldowns out of combat.
- Modern is experimental, and parts of it may be switched off in a later update.

## v0.4.0

_Released 2026-10-26_

This release matches your hits, misses and DoT ticks to the right cast more reliably, adds parry haste, Simplified Chinese and two experimental options, and fixes many resource and display issues.

### Druid
- Innervate's mana is now expected as the game gives it: five times your Spirit-based regeneration, all of it while casting. A mana reading taken while Innervate is up no longer skews the estimate afterwards.
- Balance and Feral no longer show a mana-costing ability such as Shifting Power before you can afford it.
- A Maul that lands just after Demoralizing Roar is no longer mistaken for the Roar's result.

### Warlock
- After Life Tap, or any spell that gives you mana or energy, the resource estimate no longer stays too low. Shadow Bolt is no longer shown as unaffordable right after a Life Tap.

### Warrior
- Rage from being hit now follows the game's rage formula, counting armor buffs such as Inspiration.
- Rage from Bloodrage, and from Berserker Rage with Improved Berserker Rage, now counts at once. An ability you can afford with it is no longer shown as unaffordable right after the press.
- Protection: a partly blocked hit on you now opens Revenge's window, as a full block, dodge or parry does.
- Protection: rage from Shield Specialization (5/5) and Master of Defense (2/2) is now counted in full on every block, dodge or parry.

### Core and display
- Your hits, misses and DoT ticks are now matched to the cast that made them, even when they arrive late. This covers:
  - a projectile landing (Wrath, Shadow Bolt, Frostbolt)
  - a killing blow after your target clears
  - a cast where you switched targets midway
  - a crowded pull where other players hit the same mob
- A projectile's crit or miss now counts when the bolt lands, so crit-triggered effects and miss refunds follow it.
- Hits that arrive late or out of order are now matched to their cast instead of dropped. A white swing whose result never shows now counts at its expected rage.
- If a mob runs at you while you cast, the addon no longer loses track of your spell's landing.
- A DoT whose application missed (Insect Swarm, for example) is no longer treated as ticking on the target.
- Parry haste, both ways:
  - When you parry, the swing timer expects your next main-hand swing sooner. Its rage, a Slam between swings and queued strikes follow.
  - A mob that parries you swings sooner too, and its hits on you are still told apart when several mobs are on you.
- Rage no longer drifts when a fight ends: a white swing just before combat ends still counts its rage.
- Orc Blood Fury's cooldown is now 3 minutes, as on Forever.
- The next on-GCD ability no longer disappears behind off-GCD suggestions such as Bloodrage or Heroic Strike. The Timeline now looks up to two steps further, while the classic icon row still shows your set number of icons.
- A queued strike that is not ready yet (Heroic Strike, Cleave, Maul, Raptor Strike) now shows its cooldown sweep until it is time to press it. This applies to every icon of the classic row and to the Timeline.
- An ability due exactly 0.2 s away no longer flickers in and out of the first icon. An example is a DoT falling off just as Mind Flay ends.
- The "attempt to index field 'leftText' (a secret string value)" error in combat is fixed.
- WeakAuras: the recommendation data can now carry up to two extra entries beyond your icon count, for the off-GCD look-ahead.
- Steady icons (experimental, off by default): turning it on now shows an "updates to hold" slider.
  - The range is 1 to 3 (default 1); each update is about 0.1 to 0.2 s.
  - A countdown icon is no longer held when the next one is about to become ready, so holding never turns a change into a brief flash.
- New experimental option, off by default (Options > Performance > Experimental): use the game's damage meter events to know at once whether your white swing hit.
  - It works even with the Damage Meter window hidden or disabled.
  - It should credit other players' hits to you less often and keep rage closer in crowds, but Fury suggestions may change slightly more often.
  - It has not been tested in game yet.
- New experimental option, off by default (Options > Performance > Experimental): read whether an aura is up from the game's Cooldown Manager.
  - It only covers auras you applied that the Cooldown Manager tracks; so far that is a few Warrior auras.
  - The Cooldown Manager must be enabled in the game options.
  - Changing the option in combat takes effect when the fight ends.
- Snapshots now include two extra lines showing how many of your hits and misses were matched, lost or unclear. Please include them when you report a wrong recommendation.
- Simplified Chinese (简体中文): on a Chinese client, the following are now in Chinese. Untranslated text still shows in English. Translation by dodoels.
  - options and class settings
  - chat messages and notifications
  - the minimap menu

### Known issues
- In a crowded pull on a laggy connection, many white swings are still not recognized, so rage can read off until your next ability press corrects it.
- In a raid-sized group all hitting one target, your projectile landings are not recognized yet, so their crit and miss effects are not followed.
- Fast dual-wield rage can still read off in groups, because swings are sometimes credited to the wrong hand.
- Solo, rage very rarely reads one swing too high.

## v0.3.0

_Released 2026-10-22_

v0.3.0 adds the Warlock and Priest with default priorities, an Elemental Shaman priority and a Frostfire option for Fire Mages, and makes the highlighted icon and the pre-pull suggestions more reliable.

### Druid
- Guardian: Demoralizing Roar is off by default because open-world mobs die before it pays off. Turn on "Maintain Demoralizing Roar" for raids. While it is off, Berserk no longer waits for it and the leveling Roar filler is off too.
- Rip is now highlighted as upkeep, like Rake. Shred and Claw are highlighted only on Clearcasting, and Innervate is no longer highlighted. Guardian highlights Maul and Demoralizing Roar.

### Hunter
- All specializations: Raptor Strike and Serpent Sting get the highlight first. The melee-weave strikes (Mongoose Bite, Strider Kick, Immolation Trap, Wing Clip) and the pre-pull Hunter's Mark are no longer highlighted.

### Mage
- Fire: new optional priority "Frostfire (wowsims.com)" for Frostfire Bolt talents (more Fire points than Frost). It uses Frostfire Bolt, Fire Blast unless two Fingers of Frost charges are up, Pyroblast on three Heating Up, and Scorch for Fire Vulnerability. Fire's default stays "Fire (wowsims.com)".
- Evocation is no longer highlighted.

### Paladin
- Retribution: the pre-pull suggests one starter seal, Seal of the Crusader, and no longer Seal of Command before it. Exorcism and the pre-pull seal are no longer highlighted, and the seal you keep up while leveling is highlighted as upkeep.

### Priest
- New: Priest support in a new addon folder, Hekili_Priest. Holy has no priority and shows the "no priorities on Forever" notice.
- Shadow: the default priority is "Shadow (wowsims.com)". It keeps Shadowform, Shadow Word: Pain and Devouring Plague up and uses Mind Blast, Shadow Word: Death, then Inner Focus into Mind Flay. Smite fills while leveling until you learn Mind Flay.
- Discipline: the default priority is "Smite (wowsims.com)". It keeps Holy Fire and Shadow Word: Pain up, then uses Penance and Smite, and your wand at 10% mana.

### Rogue
- The Instant and Deadly Poison reminders are now under the Potions toggle, which is off by default.
- Garrote, Slice and Dice and Rupture share the top highlight in every specialization, whichever is due first. Ambush is no longer highlighted.

### Shaman
- Elemental: new default priority "Elemental (wowsims.com)". It uses Flame Shock, Lava Burst while Flame Shock is up, Earth Shock on Revelation, Elemental Mastery, Lightning Bolt and your fire totem.
- Enhancement: Rage of the Farseer is suggested when ready, right after Blood Fury, if you have the talent. It is under the Cooldowns toggle.
- Fire Nova is highlighted only on Clearcasting, and totems are no longer highlighted.

### Warlock
- New: Warlock support in a new addon folder, Hekili_Warlock, with default priorities for Affliction, Demonology and Destruction.
- Affliction: the default "Affliction (wowsims.com)" keeps Bane of Agony, Corruption, Siphon Life, your curse and Immolate up. It uses Shadow Bolt on Shadow Trance, Wrack while the DoTs last, then Shadow Bolt and Life Tap. "SM Ruin (wowsims.com)" is an alternative built on Bane of Doom with a Shadow Bolt filler.
- Demonology: the default "Demonology (wowsims.com)" (Fire Brand) keeps Bane of Doom, Immolate, your curse and Corruption up and uses Searing Pain for Demonic Brand. It also uses Life Tap when the Imp runs low on mana and Soul Fire on Decimation, with a Searing Pain filler. "Shadow Brand (wowsims.com)" is an alternative with a Shadow Bolt filler and the Succubus.
- Destruction: the default "Destruction (wowsims.com)" keeps Bane of Doom, your curse, Immolate and Corruption up, then uses Conflagrate, Shadowburn, Incinerate and Life Tap.
- New "Assigned Curse" setting: choose the curse every Warlock priority keeps on the target. The options are Curse of the Elements (default), Recklessness, Weakness or none.

### Warrior
- Arms, Fury and Protection suggest Victory Rush after a kill, just above Bloodthirst (Mortal Strike for Arms).
- Protection's Demoralizing Shout and Arms's leveling Thunder Clap are off by default. Turn on "Maintain Demoralizing Shout" or "Maintain Thunder Clap" in the specialization's settings for raids. Protection's Thunder Clap is unchanged.
- Arms and Fury: while leveling (around level 40, before Mortal Strike or Bloodthirst), Hamstring now fills the rotation. Previously you could stand idle for up to 11 seconds.
- Arms and Fury: Berserker Rage is suggested, before the pull and in combat, only once you have Improved Berserker Rage.
- Fury: the Battle Stance swap for Overpower now waits until the swap keeps enough rage for Overpower (Tactical Mastery) and Overpower will be off cooldown before its window closes.
- Bloodrage, Intimidating Shout and Mocking Blow are no longer under the Cooldowns toggle, and Disarm is now under Defensives. Each priority's description lists what the Cooldowns and Defensives toggles hide.
- Highlights: Arms no longer highlights Slam. Fury highlights Rend, the Battle Stance swap for Overpower, and Cleave the same way as Heroic Strike. Protection highlights Revenge, Heroic Strike and Cleave, but not Shield Slam or other strikes.
- Protection's description explains that its defensive suggestions never show in combat, because the game hides your health from addons, so press them yourself. It also explains how to keep Demoralizing Shout and Thunder Clap for bosses.

### Core and display
- Mana and energy consumables (Major Mana Potion, Demonic Rune, Thistle Tea, Mana Gem) are now under the Potions toggle, which is off by default. Turn Potions on to see them. Healthstone stays under Defensives.
- The highlighted icon follows each line's role: first procs and windows you must catch, then upkeep. Core strikes, cooldowns and pre-pull steps are no longer highlighted.
- Pre-pull suggestions now show whenever they are needed (buff or debuff down, totem down, cooldown ready) and hide once they are not. For example, Arms's stance and Arms's and Fury's move suggestions no longer repeat between pulls; Charge still shows whenever it is usable.
- Experimental, off by default: the "steady icons" option on each specialization's Performance tab reduces flicker. It keeps a countdown icon for one more update instead of swapping it for another countdown; ready icons still show at once.
- A spell you cannot afford no longer flashes ready for a moment when you are low on mana, such as a Fire Mage's Pyroblast or an Arcane Mage's Arcane Blast.
- A pooled ability no longer blinks in and out of the queue just as the resource reaches its threshold, such as a Rogue's Sinister Strike waiting for 75 energy.
- A priority updated on the same day no longer shows as reverted when you log in.
- Built-in priorities no longer show a Delete button.

### Known issues

### Upgrade notes
- Saved or imported priorities that set a pre-pull timing now ignore it without a warning. Their pre-pull lines follow the new show-while-needed rule.

## v0.2.0

_Released 2026-10-21_

Hekili Forever v0.2.0 makes priorities translated from wowsims.com the default for every supported specialization, adds the Hunter and the Mage, and gives each talent tree its own specialization page and settings.

### Druid
- "Feral (wowsims.com)", "Guardian (wowsims.com)" and "Balance (wowsims.com)" are the new defaults. The old Feral, Guardian and Balance priorities are gone, along with the settings only they used.
- Guardian rotation: Berserk once Demoralizing Roar is up and Primal Bite is on cooldown, Lacerate kept at five stacks, Primal Bite, Lacerate, then Maul at 20 rage. It suggests Bear Form first when you are out of form.
- Guardian has no Swipe or multi-target branch, no Enrage and no trinket use. While leveling, it fills with Maul until you learn Primal Bite and uses Demoralizing Roar and Faerie Fire until you learn Lacerate.
- Balance shows Moonkin Form first whenever you are out of it. Feral now pairs Berserk with the Rake or Shred that follows it.
- Primal Bite is ready again during Berserk. In Bear Form, the rage estimate counts 11.25 rage per white swing (was 8.65) plus Primal Fury's rage on your critical hits.
- Costs now match the game: Lacerate and Shred with Shredding Attacks (all three points), Balance spells with Moonglow and Improved Wrath, and the forms, Shifting Power and Innervate at level 60.
- Howling Idol takes 1 s off Shifting Power's cooldown. With Wolfshead Helm, Shifting Power gives 45 energy and Enrage gives 15 instant rage. Mana now regenerates in combat outside the five-second rule.

### Hunter
- New class addon (folder Hekili_Hunter). "Beast Mastery (wowsims.com)", "Marksmanship (wowsims.com)" and "Survival (wowsims.com)" are the defaults, replacing the old priorities and their Arcane Shot and Wing Clip mana floor settings.
- Melee weave: Wing Clip, Mongoose Bite, Strider Kick and Immolation Trap while you are in melee range, shots between swings, and Rapid Fire and Blood Fury from 5 seconds into a fight.
- Multi-Shot lines now fire (before, they never recommended it). At range, Multi-Shot is no longer timed around a melee swing that never comes.
- Resourcefulness and Efficiency now lower the mana costs the addon expects, Raptor Strike included. Each rank of Improved Arcane Shot takes 0.3 s off Arcane Shot's cooldown.

### Mage
- New class addon (folder Hekili_Mage). "Arcane (wowsims.com)" and "Fire (wowsims.com)" are the defaults. Frost shows a "no priorities on Forever" notice.
- Arcane: Arcane Missiles on Missile Barrage, Arcane Wrath, Arcane Blast up to its charges while mana allows, Frostbolt in between, Evocation at 10% mana.
- Fire: Scorch to five Fire Vulnerability stacks, Pyroblast on three Heating Up stacks, Fire Blast, Arcane Missiles on Missile Barrage, Fireball, Evocation at 10% mana.

### Paladin
- Paladin priorities now load; in v0.1.0 the addon showed nothing. "Protection (wowsims.com)" and "Retribution (wowsims.com)" are the defaults, and Retribution uses your on-use trinkets.
- The old priorities are gone, along with Retribution's Holy Shock list and the Consecration and Exorcism Mana Floor settings. Righteous Fury is no longer suggested before combat.
- Retribution's Twist of Light lines now require the talent. Below it, Seal of Command is kept up.
- Each rank of Improved Judgement takes 1 s off Judgement's cooldown, Holy Conduit and Benediction lower costs, and Sanctified Judgement's mana refund is counted. Undead/Demon Exorcism ranks are suggested only against those targets.

### Rogue
- Rogue priorities now load; in v0.1.0 the addon showed nothing. "Assassination (wowsims.com)", "Combat (wowsims.com)" and "Subtlety (wowsims.com)" are the defaults, and they open with Blood Fury then Adrenaline Rush.
- The old priorities are gone, with Bleeds on Trash, Maintain Expose Armor, Vanish to Re-open, Ambush Opener, Backstab Builder and Poison Reminders. Vanish now follows the Cooldowns toggle.
- Costs now match the game: Garrote costs 10 less per Dirty Deeds rank, Backstab and Hemorrhage 3 less per Thousand Cuts stack, and Improved Sinister Strike takes 5 off at 2/2 (it took 10).

### Shaman
- Shaman priorities now load; in v0.1.0 the addon showed nothing. "Enhancement (wowsims.com)" is the default, replacing the old priority and its imbue reminder and mana settings.
- Reverberation and Improved Fire Nova shorten the shock and Fire Nova cooldowns, Shamanistic Focus lowers the cost of shocks and Lightning Shield, Call of Flame lengthens Flame Shock, and Stormstrike's cost matches the game.

### Warrior
- "Arms (wowsims.com)", "Fury (wowsims.com)" and "Protection (wowsims.com)" are the defaults. Arms keeps Stance Dance and Recklessness off, Fury keeps Rend Weave on, and Fury fills with Sunder Armor before you learn Bloodthirst.
- The old priorities are gone with their settings (queue prediction, Whirlwind, Hamstring, Sunder, Demoralizing Shout, Thunder Clap, rage and Challenging Shout options). Limit those abilities with their own options: Disable, Boss Encounter Only, or a custom toggle.
- Sweeping Strikes now follows the Cooldowns toggle. Fury no longer recommends Intercept all fight, and Arms no longer recommends its stance dance all fight.
- Thunder Clap's slow on your target is now seen from any warrior's Thunder Clap, so Thunder Clap is no longer suggested over and over.
- Below level 40, Arms and Fury no longer suggest Sunder Armor at five stacks.
- Improved Slam makes Slam a 1.0 s cast on a 1.0 s global cooldown and a 15 s cooldown (1.5 s and 18 s without the talent). Anger Management gives 1.5 rage every 5 seconds.
- Focused Rage, Improved Thunder Clap, Improved Sunder Armor, Improved Execute and Booming Voice reduce costs per rank as in the game. Focused Rage now also covers the shouts and Death Wish.

### Core and display
- Each talent tree is its own specialization with its own priorities and settings (Feral Combat has Feral and Guardian). The active one follows your most-spent tree and switches when you respec or swap specs. Change it with "Activate <Spec>" or `/hekili spec <name>`, and type `/hekili spec` to list them.
- Holy, Restoration and Elemental show a "no priorities on Forever" notice and recommend nothing.
- Options: each specialization page starts with its Priority and an "Activate" button (a gold "Active" marker on the active one) and ends with "Disable <Spec>". Priorities are listed under their specialization, and the active specialization appears first.
- The Active Specialization dropdown and the "your talents favor" hint are gone. Deleting or unchecking a custom priority returns to the default. Hekili Forever is listed under Combat in the AddOns list.
- Pre-pull actions are recommended once between fights, in order, so two seals no longer alternate before a pull.
- Raptor Strike, Heroic Strike and Maul are no longer recommended while your target is beyond melee range. Priority conditions on target distance now work on Forever.
- Rage is counted from the white swing itself. Heroic Strike no longer jumps to the next swing and back, and an ability used on a swing no longer leaves the rage estimate too high.
- A dodged, parried or missed ability no longer counts its debuff as applied. Warrior, Rogue and Feral strikes get back the 80% of their cost that the game refunds (not Whirlwind, Cleave or Thunder Clap).
- Mana regenerates at the full rate 5 seconds after your last spend, so low-mana casters no longer show a blank icon while waiting.
- Free casts (Clearcasting, five Maelstrom Weapon stacks) no longer count as spending mana, and the addon assumes full mana and energy after a reload.
- Spells that cost a percent of base mana are no longer priced from your maximum mana.
- Healthstone follows the Defensives toggle. Priorities that check your health no longer raise an error on load and treat your health as full while the game hides it.

### Known issues
- Hunter, Rogue, Paladin and Shaman priorities are not yet checked in game; Auto Shot timing and mana costs may be off. The rune versions of Raptor Strike are not recognized.
- Hunter: Multi-Shot rarely appears if you never walk into melee, and Beast Mastery and Marksmanship use the same list. The defaults never suggest Aimed Shot, Sniper Shot or Summon Hawk.
- Shaman: there is no weapon-imbue reminder. The mana potion, Demonic Rune and Fire Nova lines are always on and use estimated mana, and Fire Nova is expected to cost 520 mana where wowsims.com uses 375.
- Every fight is treated as a long one: Feral's end-of-fight Ferocious Bite and the Rogue end-of-fight lines never show, and Rip can be suggested on a mob that dies first.

### Known issues

### Upgrade notes
- Update the core addon (Hekili) together with its class addons. A mismatched pair loads no priorities and says "update the older one".
- A saved choice of an old Druid, Hunter, Paladin, Rogue, Shaman or Warrior priority falls back to that specialization's "(wowsims.com)" default, and the login message calls the old priority retired.
- Your class settings are copied once into each specialization, and a custom priority you had chosen stays selected for your active specialization. Old priority exports still import.

## v0.1.0

First release of Hekili Forever, based on the original work by Hekili, for the WoW Forever client.
- Druid (Feral, Balance, Guardian) and Warrior (Arms, Fury, Protection) default priorities.
- Classic and Timeline display styles.
- Fork notice and fork links (github.com/zmsl/hekili); licence GPLv3 or later.
