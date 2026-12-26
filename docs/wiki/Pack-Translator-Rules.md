<!--
Purpose: One line per translator rule.
Type: Reference
Audience: Lua developers
Prerequisites: [Pack wowsims recipes](Pack-wowsims-Recipes).
-->
The **pack translator rules** are the rules by which `tools/wowsims/apl.lua` turns a wowsims.com rotation (an APL, wowsims's action priority list in JSON) into the priority text of a "(wowsims.com)" priority. This page gives each rule in one entry. The numbered header comment of `tools/wowsims/apl.lua` is the authority; where this page and that header differ, the header is right.

The translator runs during `make wowsims-packs` ([Pack wowsims recipes](Pack-wowsims-Recipes)). It reads the recipe, the checked-in request and the exported fight log, and writes one `.simc` file per priority. Why the generated priorities look the way they do is explained for players in [wowsims priorities explained](APL-wowsims-Packs-Explained).

## Rules

A rule that changes what a wowsims line does, because the Forever client forces it, writes a `# Deviation:` line into the priority's header. An entry the translator cannot express is left out and listed under `# Omitted:` (rule 2). A wowsims value it cannot map is "nil" in the wowsims sense: the term drops out of its condition rather than blocking the line (rules 6 and 12).

| Rule | Name | What it does |
|---|---|---|
| 1 | Lines and lists | One priority line per APL entry, in order. Pre-pull actions become `actions.precombat`, sorted by their constant `doAtValue` (earliest first); an entry with no constant time, or one after the pull, is left out. Each action group becomes a list `actions.<snake_name>` called with `call_action_list`. Variables are inlined. Each pre-pull cast gets a guard against recasting, derived from its ability's handler: `!buff.<key>.up` or `!debuff.<key>.up` when it applies its own aura (none when the aura lasts no longer than the cooldown), `!totem.<element>.up` when it summons a totem, `action.<key>.time_since>action.<key>.travel_time` when it travels to the target and another pre-pull line follows (you stay out of combat until it lands, so it would otherwise show again while it flies and hide the next line; none when a cooldown already hides it), else none. In a mutually exclusive group (abilities that remove each other's aura), the first line is guarded by every member's aura. |
| 2 | Omitted entries | Left out, and listed under `# Omitted:`: hidden entries, conditions that fold to false, nodes the addon lacks (`schedule`, `itemSwap`, `wait`, `selectedConjured`), a non-cast action aimed at a second target, a target change rule 20 does not absorb, an entry whose own action maps to nothing, and a call of a group whose entries were all left out. Any node the translator does not handle is unsupported, so a new wowsims node drops its entry rather than being translated wrongly. |
| 3 | ON/OFF groups | An action group with no actions is a wowsims switch. Reading it becomes `settings.wowsims_<snake_name>`, on by default exactly when the APL's own reference to it is not hidden. The class registers the setting, named "&lt;Group&gt; (wowsims.com)". The header lists a setting only when an emitted line reads it. Testing a group that has actions is a constant, as in wowsims. |
| 4 | Known auras | `auraIsKnown` becomes `talent.<key>.enabled` for a talent's aura, `action.<key>.known` for an ability's aura, and `true` for any other aura. An ID nothing resolves, or an aura on another unit, is false; an unresolved ID leaves a header note. A gear, set or consumable aura reads `true` even when the item is not worn, and the branch then rests on the aura's own state. |
| 5 | Keys | A wowsims spell, aura or item ID becomes an addon key from the character's ability set: the class kit, the shared content and every race's racials. The recipe's `map` and `auras` come first, then an ability's `id` and `copy`, then the registered auras. An aura on the player reads as `buff.`, one on the target as `debuff.`, a pet's resource as `pet.<resource>`. `includeReactionTime`, `rank` and tags are ignored. |
| 6 | Leveling guard | In wowsims, a read of an ability the character has not learned is nil, and nil drops out of `and` and `or`; a nil condition is true. The translator writes the same effect: a term that reads ability X is guarded by `action.X.known`, so it drops away while X is unlearned. The line's own action is never guarded, because the engine already skips an unknown action. `min` and `max` skip a dropped term. `tools/check_pack_levels.lua` checks every priority for these guards. |
| 7 | Recipe additions | Applies the recipe's fields: `focus` tiers (none on a pre-pull line), `use_off_gcd=1` on an off-GCD ability, `leveling` lines after the list, `levelingFirst` lines before it, `extra` lines before a named action, `settings`, `prepullSkip`, `requires`, `guard` and `condition`. A term repeated in an `and` or `or` is written once. |
| 8 | Constants | `true` and `false`, numbers, and Go durations (`1.5s`, `300ms`, `1m30s`) in seconds. A percentage is N when compared directly with a percent read, `mana.pct` (which runs from 0 to 100), and N/100 anywhere else, as wowsims reads it. A percent read inside `math`, `min` or `max` is unsupported. |
| 9 | Internal cooldowns | `auraIcdIsReady` becomes `buff.<key>.icd_ready` for an aura that declares an `icd`. Any other aura is unsupported. |
| 10 | Refresh, swing timers, fight length | `auraShouldRefresh` works only for an aura in the recipe's `exclusive` set, as a remaining-time test (plus a stack test for a stacking aura). `cancelAura` becomes `cancel_buff,buff_name=<key>`. Swing speeds and swing timers become `mainhand_speed`, `offhand_speed`, `ranged_speed`, `mainhand_remains` and `ranged_remains`; a "time since the last swing" comparison is rewritten on the timer, or on a kit window named by the recipe's `windowVars`. `remainingTime` becomes `fight_remains`. A test that more than 60 seconds are left (the fight's or the target's) waits for `fight_remains_known` or `target.ttd_known`, unless that would leave the line no way to pass while the time is unknown. `multipleCdUsages` without a base spell becomes wowsims's own test on the fight's remaining time. |
| 11 | Distance | `unitDistance` compared with a whole number N becomes `target.within<N>` or `target.outside<N>`. The client reports only whether each ability is in range, not yards, so the engine brackets the distance between the tracked abilities' ranges. An unknown distance answers both tests and never blocks a line. |
| 12 | Unresolved reads | A spell, aura or item ID nothing maps is nil inside a condition, so rule 6 drops that branch and the entry stays. `spellIsKnown` of such an ID is false. The header lists each ID. Only an entry whose own action is unmapped is left out whole. |
| 13 | Automatic cooldowns | `autocastOtherCooldowns` becomes one line per major cooldown the exported log shows wowsims using, in first-use order, each under its ability's own toggle. It also takes every offensive racial cooldown the class can have (and, for a tank, the defensive ones), so each race's racial has a line that stays inert for the others. A cooldown the priority casts itself is left to its own line, except where wowsims drops that cast for a race: a strict sequence that needs another race's racial (Combat's Blood Fury into Blade Flurry) leaves its spell automatic for every other race, so that automatic line carries `!action.<racial>.known`. A pre-pull cast does not count as the priority casting it. A defensive racial (Stoneform, Shatter Curse) waits for low health: `health.known&health.pct<=settings.<key>_health`, a per-spec setting (50% by default), shown only to that race. A tank's line sits in the automatic block, where wowsims casts it on cooldown; every other pack of a class that can be that race carries it once, with no automatic block needed and no automatic entry's condition (wowsims casts it for a tank alone), first of rule 25's lines. The pack header names that deviation. An off-GCD cooldown is shown as soon as it is ready, where wowsims waits for the GCD. `castAllStatBuffCooldowns` becomes one line per instant cast in the log that raised a matching stat. |
| 14 | Strict sequences | `strictSequence` becomes one line per member, in order. The first member carries the sequence's condition; each later one requires that the member before it was the last cast (`prev.1.<key>`). |
| 14b | Sequences as windows | `sequence` becomes a stepped window: one line per cast member, `<key>,if=window.<w>.next.<key>`. The header line `# Window:` gives the steps and the evaluator, and the class registers the window with `spec:RegisterWindow`. A sequence whose condition the addon cannot read is left out, with every line that reads its window. |
| 15 | Maintenance debuffs | A debuff named in the recipe's `maintenance` (kept up for a raid) puts its cast lines behind a setting, `settings.<key>&`. Other lines that wait on that debuff read it as "up or disabled". The class registers the setting off in game and on in the test harness. |
| 16 | Option-selected casts | A cast whose spell a class option picks (the recipe's `select`) becomes a choice setting, read as `settings.<setting>='<value>'`, and one line per candidate spell. Its "the selected spell is active" value is the selected candidate's debuff. |
| 17 | DoTs on several targets | `multidot` becomes the DoT's cast line under `debuff.<key>.remains<=<maxOverlap>` (0 when the overlap is absent or empty). With more than one target allowed it carries `cycle_targets=1,max_cycle_targets=<N>`, so with Recommend Target Swaps on it can be shown on another target. |
| 18 | Movement terms | Run speed, "is moving" and arithmetic on yards are dropped from every condition, and the rest of the condition decides. Each dropped term is listed under `# Dropped (movement):`. |
| 19 | Moves | A `move` entry, or a `waitUntil` that only waits for range, gives no line. A range wait's gate is carried onto the later lines, except a self-use line on the Defensives toggle (Healthstone, Barkskin) or a call of a list of only such lines: those need no range. A strict sequence that is only a `waitUntil` (the Rogues' Gnome energy pooling before Eureka) holds every later line, the calling list's too, under `(!<its condition>|<inert>|<the wait>)`; `<inert>` is true while any ability the condition waits for is disabled (its toggle off), so nothing waits for a cast the display will not show. A move to D yards reaches the lines whose ability needs that range; each reached line gets a copy at the move's position, gated by `toggle.movement`, so with the Movement toggle on the line shows where wowsims would walk to it. The header lists each move under `# Movement:`. A spec opts into the Movement toggle (`movement = true` in its spec entry) exactly when its priority reads `toggle.movement`. |
| 20 | Target swaps | A target change to the next target, when X is up here but not on every target, after a cast of X in the same list, gives no line of its own. Instead the cast's lines carry `cycle_targets=1` and are listed under `# Cycle:`. Any other target change is left out with its reason. |
| 21 | Casts at a second target | A cast aimed at wowsims's second target carries `other_target=1`: it is shown only on another target, with Recommend Target Swaps on, never on the current one. |
| 22 | Mana under an amount | A test of the player's mana under an absolute amount N becomes a test of both the amount and its share of the mana pool, `mana.lo<N&mana.pct_lo<P`. P comes from the maximum mana in the exported log, rounded up. At the level the log was made for, the share never binds; a smaller pool at a lower level uses the share. When N is a setting (rule 26), the share is read from the setting, `mana.pct_lo<settings.<key>*100/<pool>`, so a raised setting never binds at the log's pool either. |
| 23 | The player's health | An entry that reads the player's health (`currentHealthPercent` as `health.pct`, `currentHealth` as `health.current`), directly or through a variable, is kept with `health.known&` before its whole condition, so the line is off while there is no reading; a health percent it compares with a number becomes the setting `settings.<action>_health` (a slider on the spec's page), default that number. A line that reads the player's health (also as `stat.health`, `stat.health_pct`, `stat.maximum_health`, `group_health`, `raid_health` or `at_risk`) without `health.known&` first, guarding the whole condition, stops the build. |
| 24 | Channel cuts | A channel's `interruptIf` becomes its line's `interrupt_if=<condition>`, so the priority suggests cutting the channel where wowsims does. The condition is read at each tick but the last, when the GCD is ready or more than the spell queue window from ready, and at the GCD's end. Once a cut is due, it stays shown until you press or the channel ends; a target change decides it again, at once, for the new target. The Primary and AOE displays each decide their own cut. It never cuts to recast the same channel. Differences from wowsims remain. The line shown at the cut is chosen with the channel still running, so a line that waits for the channel to end is not shown in its place. A line above the channel that is ready within 0.2 s of a tick is shown with the cut, where wowsims recasts the channel and cuts at a later tick. In game, an update that comes after a tick reads that tick as the previous update forecast it, so a change between that update and the tick is missed there: the cut can come a tick late, or a cut forecast due stays shown though its condition turned false. With no forecast of that tick, such as at the channel's first update, the condition is read at the update's own time, so that cut can come between ticks. `spellChanneledTicks`, the running channel's ticks so far, is read only there. An `interruptIf` the addon cannot read drops only the cut, with a `# Deviation:` line, as does an `allowRecast`. |
| 25 | Lines every pack carries | A health threshold the shared content registers for every spec (`<action>_health`: the Healthstone's and the healing potion's) is a line in every pack's default list, `<action>,if=health.known&health.pct<=settings.<action>_health`, after the pack's own first defensive lines and after every defensive line of the wowsims list (an ability on the Defensives toggle), which keeps wowsims's order. A pack whose wowsims list casts that action already keeps its own line. The line shows in the Defensives display, only while Hekili can read your health in combat. |
| 26 | Declared constants | A wowsims APL constant (a value variable holding a boolean or a number) that the class declares in `tools/wowsims/settings/<class>.lua` is read as `settings.<key>` wherever the APL reads it, never folded to its value, so a line a false constant would omit is emitted under the setting. Its value in the request (the build's value at the pin) is the header default: `# Setting <key> (wowsims variable: <name>), default <value>.`, listed only when an emitted line reads it. A build that derives the variable instead keeps the APL value. A setting is never a pre-pull time. Compared with a remaining time, the setting counts as the number it replaced, so a target-bound line still reads the target's time to die. |
| 27 | Choice settings | A wowsims Rotation-tab knob (Sunder Armor, Overpower Weaving, the Paladin's assigned judgement, aura and seal) that the class declares in `tools/wowsims/settings/<class>.lua` with `values`, `shows`, `reads` or `casts`. A group reference wowsims hides or shows by the knob is emitted under the value's term (`settings.<key>='<value>'`, `settings.<key>!='<value>'`, or `settings.<key>` for an on/off one), and reading whether the group is used reads the same term; a constant the knob writes is read as its term; a group whose cast the knob replaces becomes one cast line per value. The request's value is the one the replay runs; the declaration's `default` is the in-game one, and the header says both when they differ. |
| 28 | Interrupts | Each ability the class puts on the **Interrupts** toggle (Kick, Pummel, Shield Bash, Counterspell, Earth Shock's interrupt key, Silence, Feral Charge's interrupt key) is the line `<ability>,if=target.casting` in every pack's default list, after rule 25's lines (`use_off_gcd=1` for one off the global cooldown). `target.casting` is true only while the target casts something the game said can be interrupted, so the line is silent until then; its toggle shows it in the **Interrupts** display. A pack that casts the ability already keeps its own line. |
| 29 | Low energy on a refill's line | On a line whose own action gives energy (Shank, Thistle Tea, Adrenaline Rush, Shifting Power), a test that energy is at most a number or a setting (`<`, `<=`) reads the high end of the estimate, `energy.hi`, instead of the low end. It is a room check: fired early, the energy gained is wasted at the cap; fired late, little is lost. The high end is never below the low end, so this can only hold such a line back until the room is certain. A test inside a variable the line reads counts as the line's. Every other test keeps the low end: "at least" tests, the same test under a `not`, tests against a cost, tests inside math, every other line, and every rage and mana test. |

## Direct values

Some wowsims values map one to one. A resource the game hides reads its low end (`.lo`), so a line that spends it fires only once the low end covers the cost; see [APL expression reference](APL-Expression-Reference).

| wowsims value | Priority expression |
|---|---|
| `numberTargets` | `active_enemies` |
| `currentRage` | `rage.lo` |
| `currentEnergy` | `energy.lo` |
| `currentMana` | `mana.lo` |
| `currentManaPercent` | `mana.pct_lo` |
| `maxMana` | `mana.max` |
| `currentManaRegen` | `mana.regen` |
| `currentComboPoints` | `combo_points.current` |
| `currentTime` | `time` |
| `remainingTime` | `fight_remains` |
| `gcdTimeToReady` | `gcd.remains` |
| `inputDelay` | `0` |

> [!NOTE]
> **On Forever:** The game hides target health, so in game `fight_remains` is an estimate: the target's time to die with one enemy and, with several enemies, the longest estimate among the target and up to four other enemies with a nameplate. It answers 3600 seconds ("unknown") while any counted enemy has no estimate yet (another enemy's takes 10 to 25 seconds), when more than four other enemies are counted, or when a counted enemy has no nameplate, and a wowsims line that tests the fight's remaining time reads a long fight, except a test of more than 60 seconds left that rule 10 guards with `fight_remains_known` or `target.ttd_known`.

## One-line reads

Further values have a single translation each. Where one reads another ability, rule 6 guards it and rule 12 drops it when the ID maps to nothing.

| wowsims value | Priority expression |
|---|---|
| `talentIsKnown` | `talent.<key>.enabled`, or `talent.<key>.rank>=<rank>` above rank 1 |
| `talentRank` | `talent.<key>.rank` |
| `spellFullCooldown` | `cooldown.<key>.duration` |
| `spellTravelTime` | `action.<key>.travel_time` |
| `spellGcdHastedDuration` | `action.<key>.gcd` |
| `gcdIsReady` | `gcd.remains<=0` |
| `auraDuration` | `buff.<key>.duration` or `debuff.<key>.duration` |
| `dotBaseDuration` | `debuff.<key>.duration` |
| `spellIsCasting` | `action.<key>.executing` for an ability with a cast time, else false |
| `spellIsChanneling` | `action.<key>.channeling` for an ability declared `channeled`, else false |
| `spellInRange` | `action.<key>.in_range` |
| `auraIsActiveOnAnyTarget` | `active_dot.<key>>0` |

`frontOfTarget` and `targetIsMobType` read the request's constants, since the client reports no facing and the translator does not use the target's creature type; each writes a `# Deviation:` line. A recipe with `readMobType` reads `targetIsMobType` as `target.creature_type='<type>'` instead, which is `unknown` in dungeons and raids. `targetIsBleedImmune` (your current target only) reads `settings.bleed_immune`, the specialization setting the pack registers (off by default), since the game does not say which targets take no bleeds. `activeItemSwapSet` is a constant: Hekili never swaps items, so the main set is always the one on (`Main` true, `Swap1` false). `spellIsHitCapped` reads the recipe's `hitCapped`. Each of these three writes a `# Deviation:` line. `spellExpectedDpet`, `numActiveAdds` and `remainingCastTime` are unsupported. Expected damage per cast would need a damage model, which the addon does not have.

## Header lines

The translator writes comment lines at the top of each generated `.simc` file. They are the first place to look when a priority does not match wowsims.

| Line | Meaning |
|---|---|
| `# Setting <key> (...), default <value>.` | A class setting an emitted line reads: an ON/OFF group (rule 3), a recipe setting, a maintenance debuff (rule 15) or a choice (rules 16 and 27). A default that differs between the game and the replay reads `default <value> in game, <value> in the harness.` |
| `# Omitted: <list> #<n>: <reason>` | An entry left out (rule 2), with the reason. |
| `# Deviation: <list> #<n>: ...` | A difference from wowsims that the Forever client forces. |
| `# Dropped (movement): <list> #<n>: <node>` | A movement term removed from a condition (rule 18). |
| `# Movement: <list> #<n> reaches <list>: <actions>` | A move and the lines it reaches (rule 19). |
| `# Cycle: <list> #<n> changeTarget -> ...` | A target change turned into `cycle_targets=1` (rule 20). |
| `# Window: <w>: steps ...` | A sequence turned into a stepped window (rule 14b). |

`<list> #<n>` is the APL's own list name and entry number, so a line can be traced back to the wowsims rotation. From `src/Hekili_Warrior/APLs/Arms (wowsims.com).simc`:

```text
# Setting wowsims_stance_dance (wowsims ON/OFF group), default true.
# Omitted: default #1: hidden
# Omitted: engineering #1: item 10646
```

## See also

- [Pack wowsims recipes](Pack-wowsims-Recipes)
- [wowsims priorities explained](APL-wowsims-Packs-Explained)
- [APL expression reference](APL-Expression-Reference)
- [Pack testing and gates](Pack-Testing-And-Gates)
