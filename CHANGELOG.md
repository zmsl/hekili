# Hekili Forever changelog

## Unreleased

### New
- Priorities: the Action Lists tab now shows what an entry says, and an Edit icon beside it opens the new Edit Entry window: the action, its conditions, its modifiers and its display, with what is wrong and what each condition says right now. Nothing changes until you press Accept. The + opens the same window, and the new entry goes in below the one you picked. Edit Conditions, under the conditions, opens those alone.
- Priorities: the Source tab has a new Edit Priority button. It opens the whole priority in one window: every action list as a tab, its entries to drag, copy, switch off, edit and move to another list, what is wrong and where, and the whole priority as text. What you edit is always the Source text: Accept puts your changes there and leaves every other line as you wrote it, and Import puts them to use; until then Import is marked, or a line beside it says that the text differs from your action lists. An edit on the Action Lists tab shows in the Source text too, in the lines it is about, unless the two differed before; then the window has a button Start from My Action Lists. If you edited a priority's lists on the Action Lists tab in an earlier version, press that button first, or Import will replace your edits. The text box on the Source tab has no Accept button any more: what you type there is kept when you leave the box, also by closing the options. The new windows lie inside the options window: drag its corner or edges to make them larger, and its title to move them. Adding and removing an action list is done here now, not on the Action Lists tab; removing one says first how many entries go with it and which entries call it.
- Custom priorities: an entry's Target Condition (`target_if`) now works. The entry is for your current target if that meets it. If not, but another enemy does, Hekili suggests a target swap (with Allow Target Swaps on). Very little can be detected on enemies you are not targeting: health in steps of 5%, an estimated time to die, level, boss or not, and the debuffs you gave an enemy while it was your target. Hekili cannot show which enemy it means, and it does not leave out enemies under crowd control.

### Changed
- Options: the icon buttons of the priority pages and the settings pages are now red buttons like the game's own, all of one size, as in the new Edit Priority window. The X that deletes is gold, so you can see it on the red. A button you cannot press is grey. Move Up, Move Down and Delete Entry on the Action Lists tab have a tooltip, and a button you cannot press says why.
- Options: text boxes and the number boxes under sliders now have the same soft dark boxes as the new Edit Priority window. On the settings pages, the text in the drop-downs is larger and stands at the left.
- Options: an open drop-down list is now as wide as its longest entry, so you can read all of them. Before, it was only as wide as its box, and long entries were cut. An entry longer than the window, such as an action with many conditions in the Entry list of the Action Lists tab, shows its whole text in a tooltip. On the settings pages, so does a box too small for what you picked.
- Custom priorities: an entry that already has a `target_if` beside its Conditions now follows both. Before, the `target_if` did nothing there.
- Importing a priority: `target_if` stays a Target Condition. Before, it became the Conditions when the entry had none. With `min:` or `max:` it has no effect, and the Import Log says so.
- Protection Warrior: the icons no longer plan with rage from enemy hits that have not landed yet. Heroic Strike may show a little later in the queue. Most players will hardly notice a difference.
- Warriors and Guardian Druids: when an ability is still a little short of rage and a lower ability in the priority is ready, Hekili now keeps showing the ready one until the rage is there, as wowsims does. Before, the ability that was short could take the first icon up to 0.2 seconds before you could use it, and then give it back. In our test fights the first icon of a dual-wielding Fury Warrior at level 60 switched back and forth less often (about 12 times in an hour of fighting instead of about 21); for the other builds it was about as often as before. Now and then the ready ability shows for a moment just as a swing brings the rage for the higher one.
- Protection Warrior: Shield Block is suggested more often, as in wowsims (about one and a half times as often in our tank test fights). It now also comes up while Revenge can be used. Before, below 40 rage it waited until Revenge could not be used. In wowsims you take about 7% less damage this way, and deal slightly less damage and threat.
- The wowsims.com priorities now follow wowsims.com as of 25 December 2026. SM Ruin (wowsims.com) stays as it was: wowsims.com no longer has that build.
- Major Spellblasting Potion: ten wowsims.com priorities now suggest it, with Potions on and one in your bags: Balance, Retribution, Retribution Seal of Fury, Holy Shock, Shadow, Elemental, Affliction, Demonology, Destruction and Shadow Brand. It shares its two-minute cooldown with mana and healing potions. To keep that cooldown for them, tick Disable for it on the Gear and Items page.
- Balance Druid: Major Mana Potion is now suggested under 80% mana. At 80% or more, Major Spellblasting Potion is suggested.
- Guardian Druid, and Feral in Bear Form: against three or more enemies, Swipe is now suggested once Lacerate has five stacks on your target.
- Fire Mage: Fire Blast now shows from 0.2 seconds before it is ready.
- Arcane Fire Mage: a Mana Gem now comes before a Major Mana Potion.
- Shadow Priest: Shadow Word: Pain is now kept up on as many as five enemies (with Allow Target Swaps on).
- Shadow Priest: Major Mana Potion now waits for 25% mana or less against one enemy, and 50% or less against more. Before, it came as soon as none of its mana was wasted.
- Shadow Priest: trinkets, potions and racials now come before Shadow Word: Pain. Shadowform is now also suggested before the pull.
- Shadow Priest: Major Spellblasting Potion is not suggested against an elemental. In dungeons and raids the game hides an enemy's type, so there it can still show.
- Shaman: with five pieces of The Spiritcaller's Rage, Stormstrike's cooldown now counts as 7.5 seconds. With five pieces of The Spiritcaller's Storm, Lightning Mastery's counts as 90 seconds.
- Enhancement Shaman: a Dark Rune is now suggested under 70% mana (with Potions on). Rage of the Farseer comes before a trinket. Manual Crowd Pummeler is no longer suggested.
- Warlock: the new potion waits for your damage-over-time spells. Affliction uses it once Corruption, Bane of Agony and Siphon Life are up. The other three use it while Bane of Doom is missing or has less than 30 seconds left.
- Warlock: Life Tap now waits for slightly lower mana: 40% for Demonology and Shadow Brand, 46% for Destruction. Affliction now uses a Demonic Rune before a Major Mana Potion.
- Arms Warrior: with Improved Slam, Slam now also comes before Execute when the target is below 20% health.

### Fixed
- Priorities: the question before the X on the Action Lists tab deletes an entry now covers the options window and is always about the entry you pressed it for. Before, you could pick another entry while it was open, and Accept deleted that one. The question also stayed open after you closed the options. Now it closes with them, and when a fight begins, or your profile or specialization changes; nothing is deleted then.
- Priorities: the Action Lists tab now opens for a priority with an empty action list. Before, it gave an error.
- Priorities: when you move an entry up or down on the Action Lists tab, or give an entry its ability, the icons follow at once. Before, until you closed the options, Hekili could suggest an entry that is switched off, or leave out one that is switched on.
- When a custom priority's window or sequence line has options it does not take, the import warning now names all of them, in the same order every time.
- Open Window and Close Window lines added with the + button in a priority's Action Lists now work when you pick a listed window. Before, Hekili always skipped them with a warning about an option "1".
- Custom priorities: some correct conditions gave an error or stopped the suggestions during a fight, and now work. Examples: `30<=rage&rage<=60`, `rage>-1`, `floor(rage/30)` with nothing after it, `10<?rage!=40`, and a condition written on more than one line.
- Custom priorities: `<?` (the larger of two) and `>?` (the smaller of two) now give the right number next to brackets, `min( )`, `floor( )`, a minus sign or another `<?` or `>?`. Before, they could use the wrong part of the line, show an error or stop the entry from working. No priority that comes with Hekili uses them.
- Custom priorities: a number on its own used as a yes/no, such as `rage`, now counts as no when it is 0. Inside doubled brackets, as in `((moving&rage))`, it could count as yes. In a calculation, such as `rage>=(moving&40|5)`, and in number fields, such as the value of a variable, it is still the number itself.
- Custom priorities: `soul_shards` works in a condition for a Warlock. Before, the entry showed an error.
- Custom priorities: a yes/no in a calculation inside `min( )` or `max( )`, as in `max(moving-1,2)>1`, now works. So does a yes/no beside a number in `min( )`, as in `min(moving,5)`: a yes counts as 1, a no is left out. Before, they showed an error or stopped the suggestions. The same goes for `floor( )`, `ceil( )` and `abs( )` in a bracket of their own, for two `=` close together, as in `(rage=0=moving)`, and for `!!` before a yes/no in a calculation, as in `!!moving/2`.
- An unfinished `<?` or `>?` in a custom priority's condition, such as `rage<?` or `rage<?(5`, could freeze the game while loading or leave your priorities only partly loaded. The line now shows an error instead.
- An ability that waits for "at most this much time left", written like `gcd.remains<=0.4`, is now planned at the right moment. Before, a rounding error could hide it from the coming icons until it was ready, and another icon could show in first place just before. You may see this most on Fury Warrior's Battle Stance swaps, and on Shadow Priest's Inner Focus when it is set to go with Starshards.
- When the condition of a priority's entry gives an error during a fight, such as a division by zero, Hekili now skips only that entry while the error lasts. Before, the icons stopped updating, often for about 15 seconds longer than the error. A chat message names the priority and the entry, and the entry is shown in red in the Action Lists tab.
- Importing a priority: conditions with spaces around their signs, such as `rage > 30 & buff.x.up`, lost the signs and brackets and stopped working. Now they arrive as written.
- Importing a priority: a comment (`-- note`) after a condition no longer becomes part of it. `| |` is read as "or", and `and` / `or` between words keep their spaces.
- Importing a priority: `true` and `false` now work for on/off options, such as `use_off_gcd=true`. Before, `use_off_gcd=true` was dropped and `enabled=false` left the line on.
- Importing a priority: `moving=` without a number no longer turns on Check Movement, and `only_cwc=1` now shows as on in the options.
- Importing a priority: quotes inside a condition or a label are kept, and a label in quotes can hold a comma: `label="Now, go"`.
- A custom priority whose sequence line has no ability your class can use no longer repeats the whole priority in every update. The line is skipped, and Hekili tells you once.
- Priorities: looking at what an entry's conditions are right now can no longer make Hekili show wrong icons for a moment. Before, this could happen when you moved the mouse over a condition or value box on the Action Lists tab. You now find this in Edit Entry and Edit Conditions: move the mouse over a mark or number in the Summary to see what it comes from.
- In dungeons, an enemy that has just died no longer counts as one that still has your debuffs. With Allow Target Swaps on, classes that keep damage-over-time spells on several enemies now see the swap to a clean enemy right after a kill. Before, the swap could be missing until the dead enemy's nameplate disappeared.
- Demonology Warlock: when you change targets while you cast Shadow Bolt or Searing Pain, Hekili no longer expects Decimation because your new target is low on health. Before, Soul Fire could show in the icons although you would not get Decimation.
- Feral Druid and Rogue: when your combo point ability misses, or is dodged or parried, just as another enemy dies, Hekili no longer treats it as a hit. Before, Rake could stay missing from the icons for its whole 9 seconds, and your energy could be counted too low for a few seconds, so abilities showed late.
- Feral Druid and Rogue: when you change targets just after you press a combo point ability, your energy is no longer counted too high for a few seconds. Before, abilities could show before you had the energy for them.
- With spell haste on your gear, the ability after Holy Strike, Stormstrike, Distract or a Hunter's shot, sting or strike no longer shows a little early. These keep the full 1.5-second global cooldown.
- Retribution Paladin: just after a swing, a new seal is no longer suggested one ability too early, ahead of Judgement.

### Known issues
- An ability that waits for the last moments of the global cooldown (Fury Warrior's Battle Stance swap, Shadow Priest's Inner Focus with Starshards) counts down in the first icon during the global cooldown, ahead of the spell you cast next. wowsims queues that spell first. What Hekili suggests on the global cooldown is unchanged.
- Warrior, and Druid in Bear Form (mostly when tanking): just after an enemy hits you, your rage can briefly be counted too low by about the rage that hit gave you. An ability you can just afford may then show slightly late, or another ability may take the first icon for a moment.
- Warrior: the same can happen after you dodge or parry (about 5 rage) and on a Bloodrage tick (about 1 rage).

### Upgrade notes
- This update adds new files. Restart the game fully after you install it; `/reload` is not enough.
- If you edited a priority's lists on the Action Lists tab in an earlier version, those edits are not in its Source text, and Import would replace them. The Source tab says when the text differs from your action lists. Before you press Import there, press Edit Priority, then Start from My Action Lists, then Accept. If you made no such edits and the Source tab still says that the text differs (a text with `target_if` can do that), press Import instead.

## v1.2.2

_Released 2026-12-22_

This update makes Warrior and Druid rage tracking more accurate, fixes two settings issues and adds a missing Chinese translation.

### Druid
- In the Druid settings, the tooltip on a card's reset button now shows the spell's name instead of a code.
- Just after you shift from Cat Form to Bear Form, a late critical hit from Cat Form usually no longer counts as rage for a moment.

### Warrior
- Fury: a rage ability now only rarely shows as ready for a moment when it is counting on rage from a melee swing that then misses or is dodged.
- Protection: your rage is counted too low less often on a Bloodrage tick.

### Core and display
- Settings: a number you type in a slider's box now takes effect when you click away, not only when you press Enter. Escape restores the old number.
- Chinese (zhCN): the short spell rank label (such as R3) is now translated. Thanks to dodoels (#26).

### Known issues
- Warrior, and Druid in Bear Form (mostly when tanking): just after an enemy hits you, your rage can briefly be counted too low by about the rage that hit gave you. An ability you can just afford may then show slightly late, or the first icon may change once and change back.
- Warrior: the same can happen after you dodge or parry (about 5 rage) and on a Bloodrage tick (about 1 rage).

## v1.2.1

_Released 2026-12-22_

This release fixes Nightfall and Holy Purpose procs, lowers the Arms Cleave rage threshold, and fixes several problems with importing and editing priorities.

### Priest
- Holy Purpose (a free Holy Nova) is now read from the game's Cooldown Manager when it is shown in Tracked Buffs or Tracked Bars. If Hekili arranges your Cooldown Manager, the arrangement includes it after an update.

### Warlock
- Affliction and SM Ruin: Shadow Bolt now shows when Nightfall makes it instant (Shadow Trance), instead of Wrack or another spell. This needs the game's Cooldown Manager turned on, with the Nightfall buff in Tracked Buffs or Tracked Bars. You can also let Hekili arrange the Cooldown Manager. If it already does, click Update the Hekili layout in /hekili > Cooldown Manager. Without this, Hekili cannot see the buff during combat (#27).

### Warrior
- Arms: with more than one enemy, Cleave is now recommended from 30 rage instead of 40. This changes the Cleave Threshold default only; a value you set yourself is kept, and Protection stays at 40.

### Core and display
- Importing a custom priority with an empty option (such as `value=` with nothing after it) no longer stops every priority from loading.
- After you import, rename, copy, reset or delete a priority, list or entry, the changes apply right away. Called action lists no longer wait until you close the options window.
- Error messages for a priority line that cannot be read now show only that line's error. Text from earlier errors is no longer added.

### Known issues
- Protection Warrior: briefly after you block, parry or dodge, or on a Bloodrage tick, your rage can be counted up to about 5 too low. An ability you can just afford may then show slightly late, or the first icon may change once and change back. A fix is planned for a later update.
- Fury Warrior: a rage ability can rarely show as ready on rage from a melee swing that then misses or is dodged, and then change back. A fix is planned for a later update.

## v1.2.0

_Released 2026-12-21_

Hekili Forever 1.2.0 adds settings presets, a new Arcane Fire priority for Mage and Water Shield Refresh settings for Elemental Shaman, and chooses the Fury Warrior priority that matches your weapons. Energy, rage and mana predictions are also closer to the game.

### Druid
- Feral: Shifting Power and Thistle Tea now wait until there is certainly room for the energy they give.
- Mana from the Wildheart set bonus proc is now counted more like the game does.
- Rage no longer reads higher than the game for a moment in three cases: after a dodged or missed attack near full rage, or after a missed attack whose refund the game already showed.

### Hunter
- With Improved Arcane Shot, Summon Hawk is no longer expected back early after an Arcane Shot. The talent shortens only Arcane Shot's own cooldown.
- Strider Kick now shares its cooldown with Aimed Shot and Multi-Shot, as in the game.

### Mage
- New priority, Arcane Fire (wowsims.com), for Arcane builds that also take Pyroblast and Heating Up. It uses Arcane Blast, Arcane Wrath and Arcane Missiles, Pyroblast at three Heating Up stacks, Fire Blast on cooldown and Scorch as the filler.
- Arcane Fire is picked automatically when your Arcane build has Heating Up, and you can also choose it in the Priority drop-down.
- With three pieces of Manaflare Regalia, Counterspell's cooldown is now 25 seconds. With five, Arcane Power's cooldown is now 2 minutes.
- Arcane and Arcane Fire: Presence of Mind now shows no earlier than 0.4 seconds before the global cooldown ends.
- Gnome: Eureka! now also lowers the mana cost of Arcane Barrage and Arcane Wrath in the prediction.
- Mana predictions are closer to the game: Evocation now boosts only the Spirit part of your regeneration, and the Sudden Insight set proc is counted.

### Paladin
- Protection: the Shield Specialization mana return from blocking is now counted in your mana.

### Priest
- Shadow: Inner Focus now shows no earlier than 0.4 seconds before the global cooldown ends.

### Rogue
- Subtlety: new built-in preset, Long boss fights, which sets Slice and Dice Minimum Energy to 100.
- Shank, Thistle Tea and Adrenaline Rush now wait until there is certainly room for the energy they give.
- Blood Fury before Blade Flurry or Adrenaline Rush, and Elune's Light before Adrenaline Rush, now show no earlier than 0.4 seconds before the global cooldown ends.
- Gnome: Eureka! now lowers the energy cost of Mutilate and Death Mark by 10% while it is up. Before, both were priced at full cost.

### Shaman
- Elemental: new Water Shield Refresh and Water Shield Refresh Threshold settings in the Rotation section. With Refresh on, Water Shield is recast in combat while your mana is under the threshold (20% by default).
- Elemental: a lower-rank Flame Shock or Strength of Earth Totem is now priced at its own mana cost, not the top rank's.
- Mana from Mana Tide and from Water Shield globes is now counted more like the game does.

### Warlock
- Affliction: Major Mana Potion now comes before Demonic Rune.

### Warrior
- Fury: Hekili now picks Fury 2H (wowsims.com) when you wield a two-handed weapon and Fury (wowsims.com) when you wield two one-handed weapons. A priority you chose yourself is kept.
- Fury: swapping weapons switches the priority a moment later, in combat too.
- The Fury, Fury 2H and Protection priorities now follow the latest wowsims update.
- Fury now uses the Spearing Strike talent build and swaps to Battle Stance for Spearing Strike on every target.
- Fury and Fury 2H: Whirlwind now comes before Execute.
- Fury and Fury 2H: Battle Stance before Spearing Strike, Rend or Overpower now shows no earlier than 0.4 seconds before the global cooldown ends.
- Rage no longer reads higher than the game for a moment in three cases: after a dodged or missed attack near full rage, after a missed attack whose refund the game already showed, or after a rage gain over time just as Execute spends all your rage.

### Core and display
- New presets: save your specialization's settings, including its potion, as named presets. Switch between them from the new Preset row at the top of the specialization page.
- The Preset row always includes Default (every setting at its default) and has Save, Revert, Rename, Delete, Export and Import buttons.
- `/hekili set preset <name>` switches presets from chat or a macro, in combat too.
- Your current settings are unchanged by the update. Until you save them as a preset, they show as changes to Default.
- Mana from Blessing of Wisdom is now counted more like the game does.
- Chinese (zhCN) clients now show Hekili Forever's addons with Chinese names and a Chinese description in the addon list.

### Known issues
- Protection Warrior: for a moment after you block, parry or dodge, or on a Bloodrage tick, your rage can be counted up to about 5 low. An ability you can just afford may then show slightly late, or the first icon may change once and change back. A fix is planned for 1.2.1.
- Warrior and Guardian Druid: the rage from your next melee swing is not yet counted, so a rage ability can show as not ready until the swing lands. A fix is planned for 1.2.1.

### Upgrade notes
- Fury Warrior with a two-handed weapon: after the update you are switched to Fury 2H (wowsims.com), which has its own settings.
- Settings you changed for Fury (wowsims.com) are kept for that priority. Change Fury 2H's settings on that priority, or choose Fury (wowsims.com) again with `/hekili priority`.
- Elemental Shaman: Water Shield is now cast only before the pull, as wowsims does. To have it recast in combat when your mana runs low, turn on Water Shield Refresh.
- Elemental Shaman: Lightning Shield is still kept up in combat as before.

## v1.1.2

_Released 2026-12-20_

This release brings the Rogue priorities up to date with the latest wowsims update, adds nine optional Rogue settings, and fixes the options window and the separate displays.

### Rogue
- The Assassination, Combat and Subtlety priorities now follow the latest wowsims update.
- With Death Mark, Slice and Dice is now recommended only when you have all 3 points in Improved Slice and Dice; a Rogue who has not learned Death Mark yet still gets it as before.
- With Death Mark, Slice and Dice is now recommended only at 3 combo points or fewer.
- Death Mark is no longer recommended on a target that is about to die, and Eviscerate spends your combo points on that target instead.
- New advanced settings in the Rotation section: a minimum energy, a combo point cap and a wait for your bleeds before Slice and Dice with Death Mark.
- New advanced setting: Thistle Tea during Death Mark, or only during Eureka!.
- New advanced settings: energy caps for Shank and Preparation. The Shank cap goes up to 110, and 110 removes the cap.
- New advanced setting: use Preparation only after Vanish.
- New advanced setting: use trinkets and racial abilities without waiting for Slice and Dice or Death Mark.
- At their defaults, the new settings leave the priority unchanged.

### Core and display
- The options window opens again when another addon hooks the options dialog. Before this fix, it failed with a "C stack overflow" error.
- When the main display is hidden, Defensives and the other separate displays no longer suggest healing abilities (such as Frenzied Regeneration) or potions at full health.
- The separate displays now show the correct health and resources right after you log in.

## v1.1.1

_Released 2026-12-18_

This release adds six on-use items, updates the Arms Warrior priority, and makes Warrior rage and mana timing more reliable.

### Warrior
- Arms: Heroic Strike shows again when you have Improved Slam. Its rage threshold setting now defaults to 80.
- Arms: the priority follows the latest wowsims update. With Improved Slam, Slam comes before Mortal Strike outside the execute phase, and Execute comes right after Mortal Strike.
- Arms: against 4 or more targets, the priority now suggests the Berserker Stance swap for Whirlwind.
- Spearing Strike now matches the 16 December tuning. It costs no rage, gives 15 rage even when it misses or is dodged, and has a 15 second cooldown.
- Fury: the Rend weave (Battle Stance for Rend, then back) now shows when Rend is missing instead of waiting for an Overpower.
- Right after a stance change, Hekili could count rage that the stance change had already taken away and show an ability too early. It now stays on the safe side.

### Core and display
- Six more on-use items are suggested in priorities that use on-use items when you wear them: Cannonball Runner, Arcanite Dragonling, Ancient Cornerstone Grimoire, Infernal Lasso, Seed of Eternity and Eluvi'tor.
- Gnome Rogues, Mages, Warlocks and Priests: Eureka! is now suggested; before, it was never recognised as known.
- Rage: when a melee swing filled your rage bar and you spent rage right after, Hekili could count rage you did not have and show an ability too early. It now stays on the safe side.
- Rage: right after a melee swing, Hekili no longer briefly shows a filler such as Spearing Strike before switching back to a rage ability you could already afford.
- Mana: Hekili could count mana regeneration as slightly faster than it was, mostly right after the five-second rule ends, and suggest a spell before you had the mana. It now stays on the safe side.
- Mana: as a result, Frost and Frostfire Mage spells show on time more often. With your mana right at a spell's cost, some Hunter, Shaman and Feral Druid spells can show a moment later.
- French: Hekili now addresses you consistently as "vous".

## v1.1.0

_Released 2026-12-14_

Hekili Forever 1.1.0 updates most class priorities to the latest wowsims rotations, lets Hunters get lower spell ranks recommended, adds new Shaman and Shadow Priest options, and makes resource estimates more accurate.

### Druid
- Balance (wowsims.com) uses the new wowsims priority:
  - Dark Rune or Demonic Rune under 70% mana, Innervate under 40% mana.
  - Hurricane only on five or more enemies, or four once both damage over time effects are up.
  - Moonfire and Insect Swarm are kept up.
  - Starfire while Eclipse is up, otherwise Wrath.
- Balance: Starfire now appears the moment Eclipse starts. wowsims waits a moment for your reaction.
- Feral (wowsims.com): with the Potions toggle on, Hekili suggests Thistle Tea when energy runs low and a Dark Rune or Demonic Rune when you are short on mana.
- Guardian (wowsims.com) and Feral in Bear Form: at low health, Healthstone now comes before Frenzied Regeneration.
- Guardian (wowsims.com): before the pull, Maul (once you have the rage and are in melee range) now comes right after Enrage and ahead of Faerie Fire.
- Guardian and Feral in Bear Form: with the Movement toggle off, Barkskin, Frenzied Regeneration, Healthstone and defensive trinkets now show at low health even when you are out of melee range.

### Hunter
- Lower-rank recommendations (Aimed Shot rank 1, Serpent Sting rank 4):
  - The icon shows "R1" or "R4".
  - The keybind shown is the one for the bar slot holding that rank. To place it on your bars, show all spell ranks in your spellbook.
  - The options now list each such rank separately.
- Survival and Survival Melee follow the latest wowsims rotations:
  - Survival now uses Aimed Shot by default.
  - Both use Explosive Trap when two or more enemies are close and Volley against five or more.
- Volley now has its 30-second cooldown, and Auto Shot waits while you channel Volley.
- Beast Mastery Turret, Marksmanship Turret and Survival Turret follow the latest wowsims turret rotation:
  - Serpent Sting rank 4 when the target has no sting and the top rank is out of reach.
  - Aimed Shot rank 1 when your mana is falling behind the fight's remaining length.
  - Multi-Shot against two or more enemies, Volley against four or more.
- Mana costs are no longer halved during Bestial Wrath (The Beast Within). This matches wowsims, so Hekili picks between Aimed Shot ranks the same way wowsims does.
- When you cast a lower rank on purpose (Aimed Shot, Serpent Sting, Mend Pet), Hekili now counts that rank's mana cost, not the top rank's.
- Rapid Recuperation: a Serpent Sting that misses no longer counts toward faster mana regeneration. Shots are no longer suggested a moment before you have the mana.
- Survival: Raptor Strike is no longer shown again just before a queued one goes off.
- Survival: a Raptor Strike that falls off for lack of mana no longer counts as spent mana or a started cooldown.
- A suggestion no longer flickers away and back right after an Auto Shot.

### Paladin
- Sanctified Judgement now returns mana based on the seal's current cost after Benediction's reduction, as the game does.

### Priest
- Shadow: new Use Vampiric Embrace option, off by default. When on, Vampiric Embrace is recommended after Shadow Word: Death while it is not on the target.
- Shadow: new Inner Focus on Starshards option, off by default and only useful if you know Starshards.
  - When on, Inner Focus is recommended when Starshards is ready and your damage over time effects are up, followed by Starshards.
  - This replaces pairing Inner Focus with Mind Flay.

### Shaman
- Elemental: new Shield setting (Water Shield, Lightning Shield or None) chooses the shield to cast before the pull and keep up in combat.
  - Water Shield is the default but is a Restoration talent on Forever. Until you know it, Lightning Shield is suggested instead.
- Elemental: Lightning Mastery now has a 2-minute cooldown (was 3).
- Elemental: with Call of Thunder, Lightning Bolt and Chain Lightning now cost half the mana.
- Elemental (wowsims.com) now uses Chain Lightning whenever Lightning Mastery is not up and no longer uses Earth Shock on Revelation.
- Enhancement (wowsims.com):
  - Mana potion at 75% mana.
  - Lightning Bolt at five Maelstrom Weapon stacks before Earth Shock.
  - The Manual Crowd Pummeler has its own line.

### Warlock
- Affliction (wowsims.com):
  - New cooldown group with Amplify Curse, Blood Fury and your trinket.
  - Keeps Bane of Agony up.
  - Life Tap only below 6% mana.
- Shadow Brand (wowsims.com) no longer casts Immolate on a single target, and its trinket is used with the other cooldowns.

### Warrior
- Arms, Fury, Fury 2H and Protection (wowsims.com) no longer suggest Sunder Armor while a rogue's Expose Armor is on your target. A Sunder Armor stack does not land under it.
- At the start of a fight, before your first swing lands, Slam and Bloodrage timing now follows your actual swing timer.

### Core and display
- Dark Rune is now recognized as a consumable. It restores mana like a Demonic Rune and shares its cooldown.
- Rage: an ability you can't afford yet is no longer suggested because a landing swing's rage was counted twice.
- When a free-cast effect such as Clearcasting is used by one ability and another (such as a queued Maul) goes off a moment later, only the first counts as free.
  - Hekili no longer thinks you have more rage, energy or mana than you do.
  - If the effect comes back between the two, the second one still counts as free.
- Mana and energy: Hekili could slowly overestimate your regeneration and, after a few minutes, count mana or energy you didn't have yet. Its estimate is now accurate in that case.

## v1.0.4

_Released 2026-12-12_

v1.0.4 fixes several cases where Hekili misjudged your rage or energy after misses, dodges, parries and resists, so it suggests abilities at the right moment more often.

### Rogue
- Using Premeditation right after a combo point builder whose point appears a moment late no longer makes Hekili treat the builder as missed and count energy you don't have.

### Warrior
- When dual-wielding, if a hit is first matched to the wrong weapon's swing and then corrected, Hekili no longer counts that swing's rage twice.

### Core and display
- If the Cooldown Manager wrongly shows one of your debuffs as missed and then sees it land, Hekili no longer underestimates your rage or energy and holds back an ability you can afford.
- After a dodged or parried attack, using another ability that costs the same resource before the miss shows up no longer makes Hekili count the refund twice and suggest an ability you can't afford yet.
- When a finisher that gives back energy on a hit is fully resisted, or the target is immune, Hekili no longer counts that energy as gained and no longer suggests an ability you can't afford.
- For rage users, if an ability becomes usable just before a pending swing is dodged, parried or missed, Hekili no longer keeps counting that swing's rage, so it no longer suggests a rage spender a moment too early.

## v1.0.3

_Released 2026-12-10_

Hekili Forever v1.0.3 fixes two cases where the addon could recommend an ability that wasn't actually ready or rely on a buff you no longer had.

### Core and display
- After a login, /reload, or specialization or talent change while a spell is on cooldown, Hekili no longer suggests that spell before its cooldown ends. Out of combat it knows exactly when the spell will be ready, and in combat it waits until the game shows the spell as ready.
- A buff you gain and use up at the same moment out of combat, for example with a macro right before a pull, is no longer treated as still active.

## v1.0.2

_Released 2026-12-10_

Hekili Forever v1.0.2 suggests your worn on-use items in many more priorities, adds a Defensives display rule for defensive items, fixes rage countdowns after Heroic Strike, Cleave and Maul, and adds Warrior rage settings.

### Druid
- Guardian: countdowns after Maul no longer count rage you won't have, because Maul's rage now comes off at your next main-hand swing, which brings no rage of its own.
- Guardian: a Maul queued under Clearcasting still counts as free.
- Guardian: suggests Vigilance Charm (40% health), Defiler's Talisman and Talisman of Arathor (50%) and Adaptive Combat Assistant (20%) in the Defensives display, in Bear Form only.
- Balance, Feral, and Guardian in Cat Form: Use Items now runs where wowsims.com uses on-use items, so any offensive on-use item you wear is suggested there.
- Feral and Guardian: the priorities now also use the on-use items that wowsims.com names in them.

### Hunter
- All specs: Use Items now runs where wowsims.com uses on-use items, so any offensive on-use item you wear is suggested there.

### Paladin
- Holy Shock Retribution and Protection: Use Items now runs where wowsims.com uses on-use items, so any offensive on-use item you wear is suggested there.

### Rogue
- All three specs: Use Items now runs where wowsims.com uses on-use items, so any offensive on-use item you wear is suggested there.

### Warlock
- Affliction and Destruction: the priorities now also use the on-use items that wowsims.com names in them.

### Warrior
- New advanced settings in every Warrior priority set the rage at which Heroic Strike and Cleave are queued: Heroic Strike Threshold and Cleave Threshold.
- Fury also gets Heroic Strike Threshold (Cooldowns Away), used when Bloodthirst and Whirlwind won't be ready soon.
- Each new rage setting starts at its priority's own value, so nothing changes until you move it. The settings are translated, and the German and Spanish "Cooldowns Away" labels now read more clearly.
- Bloodthirst and Whirlwind countdowns after Heroic Strike or Cleave no longer count rage you won't have, because the strike's rage now comes off at your next main-hand swing, which brings no rage of its own.
- Arms, Fury and Fury 2H: Use Items now replaces wowsims.com's stat-buff cooldowns and suggests any offensive on-use item you wear.
- All specs: the priorities now also use the on-use items that wowsims.com names in them.
- Protection: Adaptive Combat Assistant and Defender's Grip Stabilizer are now used as offensive cooldowns, as wowsims.com does.

### Core and display
- About 100 on-use items that wowsims.com models are now suggested through Use Items when you wear them, in any slot. This covers trinkets, weapons, helmets, belts, cloaks and more, in any priority with a Use Items line.
- Trinket #1 and Trinket #2 now work for each of these trinkets in your own priorities.
- Defensive on-use items you wear are now suggested in the Defensives display for every spec. This covers Lifestone, Vigilance Charm, Adaptive Combat Assistant and the other defensive items wowsims.com models, in any slot.
- A defensive item is suggested only when your health is at or below the new Defensive Item Threshold (50% by default, one setting per spec), and only while Hekili can read your health in combat.
- Use Items no longer suggests defensive items. If you use your own priority with a Use Items line, add a `use_defensive_items` line to get them.
- Timeline: by default, focus abilities now take the Now circle only in the last 2 seconds before they are due. The Focus Horizon setting still changes this.

## v1.0.1

_Released 2026-12-10_

Hekili Forever v1.0.1 updates all three Rogue specializations to wowsims.com's newest priorities and stops suggesting spells that are already on cooldown.

### Rogue
- Assassination, Combat and Subtlety now follow wowsims.com's newest priorities.
- Subtlety now supports the build without Slice and Dice ("Death Mark no Slice") as well as the build with it.
- Subtlety suggests Slice and Dice only if you have Improved Slice and Dice or have not yet learned Death Mark, so a levelling Subtlety Rogue keeps Slice and Dice and Berserking.
- Assassination and Combat keep Slice and Dice without Improved Slice and Dice, so Adrenaline Rush, Blade Flurry and Berserking are still suggested while you level.
- With Death Mark, Rupture now waits for 4 combo points.
- Eviscerate is now also suggested while Cold Blood is up.
- Preparation now waits for Shank's cooldown and, with Death Mark, for Rupture.
- Vanish is now followed by Garrote instead of Ambush.
- With Ghostly Strike, Vanish is now also suggested after a missed Ghostly Strike.
- With Boot Knife at 5 of 5, your next finisher costs 10 less energy after Boot Knife grants its combo points, and Hekili now counts that discount.
- The tooltips for the Ambush Opener and Vanish for Damage options now describe the new behavior in every language.

### Core and display
- A spell that goes on cooldown without Hekili seeing the cast is no longer suggested again while that cooldown runs.
- The Inner Focus problem listed as a known issue in 1.0.0 was already fixed in 1.0.0. That report came from an older version.

### Known issues
- After a login or /reload while a spell is on cooldown, Hekili can still suggest that spell until the cooldown ends.

## v1.0.0

_Released 2026-12-05_

Hekili Forever 1.0.0 adds interrupt and trinket suggestions, redesigned Specialization Settings with many new options, the latest wowsims.com priorities for every class, and many fixes to resource and proc tracking.

### Druid
- Balance, Feral and Guardian follow wowsims.com's newest priorities: Balance adds Hurricane on three or more enemies and Starfire while Revelation is up, and Guardian follows the Hybrid talents, with Frenzied Regeneration Threshold now at 28%.
- New Bleed-Immune Target setting for Feral and Guardian: Rip, Rake and Lacerate are no longer suggested, Feral pools for a 5 combo point Ferocious Bite, and Guardian uses Swipe; Feral's advanced settings also let you change wowsims.com's numbers for Rip, Ferocious Bite, builders, Rake and Innervate.
- Feral, with Allow Target Swaps on and two or more enemies: Rake and Rip now spread to enemies that lack them, once every enemy has a time-to-die estimate.
- Balance: Starfire's cast time follows Starlight Wrath, and a lower-rank Starfire is charged its own mana, so Innervate is no longer suggested too early; Innervate now comes below 70% mana in fights known to last over 380 seconds.
- Fixed: Bear Form is no longer suggested while you are already in Bear Form after a shapeshift or powershift; Rip no longer shows again when a white swing misses as Rip lands; Primal Fury at 1 of 2 ranks no longer overcounts rage.
### Hunter
- Every Hunter priority follows wowsims.com's latest data (rotations unchanged) and gains Use Multi-Shot, Use Aimed Shot, Use Sniper Shot, Use Summon Hawk, Use Arcane Shot and (Survival) Rapid Fire at the Pull; with Summon Hawk and Arcane Shot both on, every priority plays the Summon Hawk, Summon Hawk, Arcane Shot loop.
- With the Cooldown Manager on, a missed Serpent Sting is noticed sooner, so it is suggested again sooner.
### Mage
- Arcane, Fire, Frost and Frostfire suggest Ice Barrier under 60% health (it has its own slider) and Mana Shield under 35% health while you have 40% mana or more; on Forever, Mana Shield absorbs physical damage only.
- Headmaster's Charge is suggested before the pull while you wield it; Arcane Blast's cost is no longer misread when the game reports a cast's finish late.
### Paladin
- Retribution, Holy Shock and Protection follow wowsims.com's latest builds: Retribution and Holy Shock now suggest Demonic Rune and Major Mana Potion, and Holy Shock now keeps Seal of Command up.
- New priority, Retribution Seal of Fury (wowsims.com): it twists Seal of Righteousness and Seal of Fury with Unsealed Wrath. Pick it in the Priority drop-down.
- New settings for Retribution and Holy Shock: Assigned Aura, Seal and Assigned Judgement; Retribution also gets Delay Major Cooldowns. Assigned Judgement starts at None, so the opener now uses your own seal instead of Seal of the Crusader; choose Seal of the Crusader to get the old opener back.
- Before you learn Divine Shield, Divine Protection is suggested under 20% health, and Lay on Hands and Stoneform wait while it is up; Sanctified Judgement below 3 ranks no longer counts its mana refund before the refund arrives.
### Priest
- Shadow follows wowsims.com's latest build: Dark Sacrifice is suggested at 36% mana instead of 42%, and on-use trinkets are suggested together from one cooldowns group.
### Rogue
- Assassination, Combat and Subtlety follow wowsims.com's newest priority: Ambush follows Vanish with Improved Ambush (Garrote without it), Preparation waits until its cooldowns are running, and with Mutilate, Cold Blood comes at 4 combo points and Eviscerate at 3 or more.
- New settings: Use Backstab, Use Expose Armor, Start in Stealth, and under Advanced, Use Ambush Opener, Use Vanish for Damage and Prioritise Slice and Dice.
- Combat: Blade Flurry is now recommended for every race, not only Orcs, and Riposte is no longer dropped when a second parry keeps it usable; Gnomes now wait for 90 energy before using Eureka.
- A white swing missing just as a finisher lands no longer makes Hekili count a refund and show a costlier ability too soon; Bonescythe Armor's 4-piece energy is no longer mistaken for faster regeneration.
### Shaman
- Elemental: cooldowns and Chain Lightning come at the start of every pull with two or more enemies, Earth Shock is for one enemy only, single-target Chain Lightning needs Clearcasting, Water Shield is no longer suggested in combat, and totems are recast when they run out.
- Enhancement: on a single enemy, Earth Shock comes before the 5-stack Maelstrom Weapon Lightning Bolt, and the mana potion is used at 60% mana instead of 80%.
### Warlock
- Affliction, Demonology, Destruction, SM Ruin and Shadow Brand follow wowsims.com's newer builds; with a smaller mana pool than the build's, Life Tap is suggested at the same share of your mana.
- Warlocks, Rogues and Feral Druids: damage over time effects are no longer started on a target about to die, and finishers and cooldowns now look at your current target's time to die instead of the whole fight's.
- New Bane of Doom Minimum Time to Die setting (Affliction, SM Ruin); Shadow Brand now suggests Corruption while the pre-pull Shadow Bolt is still in flight.
### Warrior
- Arms, Fury and Protection follow wowsims.com's newer rotations: Arms' Stance Dance is now on by default (existing profiles keep their value) and Reckless Swings is suggested; Fury's Overpower Weaving no longer stops above 73 rage.
- New priority, Fury 2H (wowsims.com), for Fury with a two-handed weapon; choose it under **Priorities** or type `/hekili priority fury 2h`.
- New settings: Sunder Armor (None, Help or Maintain) for Arms and Fury, Overpower Weaving for Fury, and Execute Swap and Use Recklessness for Protection; the Protection priority now adds Sunder Armor after Thunder Clap, Execute below 20% target health, and trinkets.
- Fixed: Overpower is no longer missed when it becomes usable again within a second, your stance is no longer lost after a swap, and rage-gated abilities no longer show ready a moment early because of overcounted swing rage.
### Core and display
- Interrupts: the built-in priorities now suggest your interrupt (Kick, Pummel, Shield Bash, Counterspell, Earth Shock, Silence for Shadow, Feral Charge in Bear Form) in the Interrupts display while your target casts something interruptible, timed so it is ready before the cast ends; turn off the Interrupts toggle to stop them.
- On-use trinkets (Weakness Analyzer, Talisman of Ephemeral Power, Mind Quickening Gem, Everlook Pathcarver, Eye of the Beast, Blackhand's Breadth) are now recommended through Use Items while you wear them; casters get Headmaster's Charge before the pull, and Adaptive Combat Assistant appears in the Defensives display.
- Dwarves and Orcs of every class now see Stoneform or Shatter Curse in the Defensives display at low health (50% by default, with a slider shown only to that race).
- Every Specialization Settings page has a new card layout: spell names and icons in your game language, a gold dot on changed settings, a reset icon on each card, a header with Active, Disable, Priority and Show advanced settings, and a tab for each priority on specializations that have several.
- A setting you never changed now follows its default, so future default changes reach you; each priority keeps its own values, and health thresholds are shared by all of a specialization's priorities.
- The Cooldown Manager page can now arrange the game's Cooldown Manager for you (a Hekili layout that shows every aura Hekili reads) and restore your own layout; the page has a new card layout, and each aura's tooltip explains how to fix it when it is not shown.
- Action bar addons can now give Hekili their own buttons for the glow and keybinds; keybinds now show correctly with two bar addons at once, with macros and with action slot 72, and the ConsolePort options appear only when ConsolePort is in use.
- With several enemies, the fight's remaining time is now estimated from the longest-lived enemy, idle enemies near you in dungeons and raids no longer count, and target swaps skip enemies that are about to die.
- Mana potions, Demonic Runes, mana gems and Robe of the Archmage are no longer suggested when they would waste mana.
- Spells whose cooldown starts when their effect ends (Divine Favor, Presence of Mind, Nature's Swiftness, Combustion, Cold Blood, Inner Focus, Stealth, Prowl) are no longer recommended again while the effect is still held.
- Fixed a Lua error for Priests, Mages and Warlocks while interrupted, silenced, stunned or feared in combat.
- Recommendations now update at once when a buff changes, a cast misses or your target dies; icons waver less as you reach an ability's cost; buff stack checks (such as Heating Up) follow the Cooldown Manager's count; and debuffs it tracks (Rip, Insect Swarm, Sunder Armor) no longer get stuck after a miss.
- Custom and imported priorities gain new pooling, target swap and resource options; the Warnings page now flags an old copy of a built-in priority whose lines may no longer fire.
- Italian is now fully translated, and Hekili now comes with the first stable versions of LibHiddenValues and LibTimeToDie (1.0.0).
### Upgrade notes
- Discipline Priests no longer have a built-in priority (wowsims.com dropped its Smite rotation), so Hekili shows nothing for Discipline; to get damage suggestions from the Shadow priority instead, type `/hekili spec shadow`. Priorities you made or copied stay saved.
- Your own copies of Beast Mastery Turret or Retribution may no longer show Summon Hawk or the opener; copy the new built-in priority again and redo your edits.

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
