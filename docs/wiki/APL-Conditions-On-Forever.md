<!--
Purpose: Which condition expressions work on Forever, which are estimated or limited, which never change, and what to write instead.
Type: Reference
Audience: theorycrafters
Prerequisites: [APL expression reference](APL-Expression-Reference).
-->
**APL conditions on Forever** lists how well each family of condition expressions works on the Forever client, for authors who write their own priority. Most expressions work as they do in the original Hekili. Some read an estimate, because the game hides the value from addons; some work only in some places; and a few never change. The tables, written by hand, give each family's support and, where a better test exists, what to write instead.

What each expression means is in [APL expression reference](APL-Expression-Reference). Why the game hides values is in [What Hekili Forever can and cannot know](What-Hekili-Forever-Can-And-Cannot-Know).

## Support levels

| Support | Meaning |
|---|---|
| Read | The game reports the value, so the condition works as in retail Hekili. |
| Estimated | The game hides the value in combat or always, and Hekili Forever estimates it from what the game still reports. |
| Limited | The condition works, except in the situations the table names. |
| Fixed | The value does not change on Forever; the table gives what it reads. |

In the tables, "n/a" in the "Write this instead" column means the expression can be used as it is, or that nothing replaces it.

## Common rewrites

| Written for retail Hekili | Write on Forever | Why |
|---|---|---|
| `mana.pct<30` | `mana.pct_lo<30` | The game hides mana; the low end is Hekili's best lower bound. |
| `energy.current>=50` | `energy.lo>=50` | The same for energy and rage |
| `time_to_pct_20>5` | `target.time_to_pct_20>5` | Only the current target's time to a health percent is estimated (time to die is estimated for each counted enemy with a nameplate, up to four besides the target). |

From Affliction (wowsims.com), a line written this way:

```simc
actions+=/life_tap,if=(mana.pct_lo<30&fight_remains>60)
```

## Resources

| Expression | Support | On Forever | Write this instead |
|---|---|---|---|
| `combo_points.current` and its fields | Read | The game reports combo points; `lo`, `current` and `hi` are equal. | n/a |
| `<resource>.max` | Read | The maximum, read from the game | n/a |
| `<resource>.current`, `<resource>.pct` | Estimated | The best guess for mana, energy and rage, which the game hides | `<resource>.lo`, `<resource>.pct_lo` |
| `<resource>.lo`, `<resource>.pct_lo` | Estimated | The low end of the estimate: Hekili's best lower bound, which can sit over the true amount | n/a |
| `<resource>.hi`, `<resource>.pct_hi` | Estimated | The high end of the estimate: Hekili's best upper bound, which can sit under the true amount | n/a |
| `<resource>.deficit`, `<resource>.deficit_pct` | Estimated | Worked out from the best guess | `<resource>.hi>=<resource>.max-<N>` to act before the resource caps |
| `<resource>.regen` | Estimated | The regeneration rate the class pack models | n/a |
| `<resource>.time_to_max`, `<resource>.time_to_<N>`, `<resource>.time_to_deficit_<N>` | Estimated | Worked out from the best guess, not the low end | A comparison that waits, such as `energy.lo>=60` |
| `cast_regen` | Estimated | From the modelled regeneration | n/a |

- A comparison such as `energy.lo>=60` also waits: Hekili Forever shows the ability as far ahead as the resource takes to arrive ([Comparisons that wait](APL-Expression-Reference#comparisons-that-wait)).
- To ask that a resource is at most an amount, test the high end, such as `rage.hi<=40`: it is true when Hekili's upper bound is at most 40. That bound can sit under the true amount, so the line can be true while the resource is over 40.
- A resource the class does not have, such as `mana` on a class without mana, is an error in the condition.

## Time to die and fight length

| Expression | Support | On Forever | Write this instead |
|---|---|---|---|
| `fight_remains`, `time_to_die` | Limited | With one enemy, the target's estimated time to die; with several, the longest estimate among the target and up to four other enemies with a nameplate; less the time the forecast looks ahead, no lower than 1. 3600 s less that time while a counted enemy has no estimate, more than four other enemies are counted, or one has no nameplate | `target.time_to_die` for the target alone |
| `fight_remains_known` | Limited | True only while `fight_remains` reads a real estimate | n/a |
| `target.ttd_known` | Estimated | True only while `target.time_to_die` reads a real estimate. On a line without `target_if` checked for a target swap it reads as `fight_remains_known` | n/a |
| `target.time_to_die` | Estimated | The target's estimated time to die less the time the forecast looks ahead and no lower than 1, at any number of enemies; 3600 s while there is no estimate. On a line without `target_if` checked for a target swap it reads as `fight_remains` does with several enemies | n/a |
| `target.time_to_pct_<N>` | Estimated | The target's estimated time to die scaled by its health above N percent (0 at or below N), less the time the forecast looks ahead; 3600 s less that time while there is no estimate | n/a |
| `time_to_pct_<N>` | Fixed | 3600 s, less the time the forecast looks ahead | `target.time_to_pct_<N>` |
| `expected_combat_length` | Limited | The estimate or 3600 s, chosen as for `fight_remains` but without the look-ahead, plus `time` | n/a |

> [!NOTE]
> **On Forever:** The time to die is an estimate from each enemy's health steps: the target's, and with several enemies those of up to four other enemies with a nameplate, which are coarser (5% steps) and take 10 to 25 seconds to give a first estimate. 3600 means unknown, so `fight_remains>60` passes and `fight_remains<8` does not while any counted enemy has no estimate. When a counted enemy dies its time leaves `fight_remains` at once; when an estimate drops out for a moment while the game reads that enemy's health again, its last time is kept, counting down, for up to a second. `fight_remains_known` and `target.ttd_known` tell an unknown time from a long one: the built-in priorities add them to a test of more than 60 seconds left (`fight_remains_known&fight_remains>380` in Balance's Innervate line) when the line can still pass another way while the time is unknown. One enemy means one counted enemy ([How targets are counted](How-Targets-Are-Counted)), so an enemy that is not counted, such as one without a nameplate or outside the radius, does not make the time unknown. After a pull or a change to a new target there is no estimate until the target has lost health for at least a second and a half, so one big hit is not taken for the target's pace; on a long fight the first estimate can take several seconds more. For a few seconds after that first estimate, it can read longer than the new target's own pace when the last target died more slowly. Switching back to an enemy you were already fighting, such as a boss after an add, picks its last estimate up again instead of waiting, if its nameplate stayed shown and the game lets Hekili match it to your target (otherwise it waits as for a new target). If that enemy lost no health while you were away, its first readings, for a second or so, can be short by up to the time you were away; on a long fight it can read well too long, more so after long or repeated switches. A big hit followed by much slower damage can make the first estimates about a quarter too short, and a sudden rise in damage, such as an execute phase or stacked cooldowns, can make it unknown for about a second. The estimate can be well off early in a fight and near its end; `time` (the seconds since combat started) is read.

## Health

| Expression | Support | On Forever | Write this instead |
|---|---|---|---|
| `target.health.pct`, `target.health.current`, `target.health_pct` | Read | In whole-percent steps, no lower than 2 while the target lives; an ability usable only below a target-health threshold corrects a step that disagrees with it. 100 for a moment after a target change or a revive. If the game offers no reading, 100 until an ability usable only below a target-health threshold becomes usable, then that threshold, such as 20 | n/a |
| `health.pct`, `health.current` | Read | The player's health in whole-percent steps: the game hides it, in combat and out, so it is the middle of the game's reported 1% band while one is live. When the reading drops out for a moment, as when health changes on almost every frame, the last reading stands for up to a second. If the game offers no reading, full (100). A plain reading, if the game ever gives one, is used as is | `health.known&health.pct<=40` |
| `health.known` | Read | True while `health.pct` is a reading, false while it reads full for lack of one. Put it first on a line that tests the player's health, so the line stays off while there is no reading, a `health.pct>X` line included. The built-in priorities' low-health lines all carry it | n/a |
| `<resource>.known`, such as `rage.known` | Read | True while that resource is read: plainly, or in whole-percent steps from the game's reported band. False while it is only estimated | n/a |
| `aura.known` | Read | True while the game's Cooldown Manager can be read for the hidden aura values (stacks and time left). Nothing built in uses it yet | n/a |
| `group_health`, `at_risk` | Fixed | Every other group member reads as full, because the game hides other players' health, and the player reads as `health.pct` does. `group_health` is the group's average health; `at_risk` counts the members below 70% health, so it is 1 while the player is below 70% and 0 otherwise | n/a |
| `incoming_damage_<N>s`, `incoming_physical_damage_<N>s`, `incoming_magic_damage_<N>s`, `incoming_heal_<N>s` | Fixed | 0, because the game hides the amount of each hit and heal on the player | n/a |

- At an ability's health threshold, write `<=`, such as `target.health.pct<=20`, not `<20`: when the ability's answer corrects a step, or stands in for a missing one, the value can be exactly the threshold.
- Each kind of hidden reading, health, resources and Cooldown Manager auras, can stop on its own: `health.known` can be false while `rage.known` is true. A custom line that tests your health without `health.known&` at the start of its condition is warned once in chat when the priority loads: without it, `health.pct>X` passes while there is no reading.
- A class pack can name the low-health phase itself; its class file lists such names ([Pack class file anatomy](Pack-Class-File-Anatomy)).

## Buffs and debuffs

| Expression | Support | On Forever | Write this instead |
|---|---|---|---|
| `buff.<key>.up`, `buff.<key>.down` | Estimated | Read out of combat; in combat, estimated from the player's casts and confirmed by the [Cooldown Manager](Cooldown-Manager) when the aura is on one of its bars | n/a; add the aura to a Cooldown Manager bar |
| `buff.<key>.remains`, `buff.<key>.refreshable` | Estimated | In combat, from the cast and the aura's length | n/a |
| `buff.<key>.stack`, `buff.<key>.react` | Estimated | In combat, from the casts and procs the class pack models; the Cooldown Manager shows whether the aura is up, not its stacks | `buff.<key>.up` when any stack is enough |
| `buff.<key>.duration`, `buff.<key>.max_stack` | Read | From the class pack | n/a |
| `debuff.<key>.up`, `.remains`, `.stack`, `.ticking`, `.refreshable` | Estimated | From the player's casts, since the game hides the target's auras in combat, and corrected by the Cooldown Manager when the debuff is on one of its bars | n/a |
| `active_dot.<key>` | Limited | The target and the enemies Hekili Forever remembers, which needs enemy nameplates; while unknown, every enemy counts as carrying the aura | n/a |
| `buff.<key>.icd_ready`, `buff.<key>.icd_remains` | Estimated | From the proc's last application | n/a |

## Cooldowns and abilities

| Expression | Support | On Forever | Write this instead |
|---|---|---|---|
| `cooldown.<key>.ready`, `cooldown.<key>.up` | Read | Whether the cooldown has ended | n/a |
| `cooldown.<key>.remains`, `.charges`, `.charges_fractional`, `.full_recharge_time` | Estimated | Read out of combat; in combat, from the last cast and the cooldown's length, set to 0 when the game reports the cooldown ready | n/a |
| `action.<key>.known`, `.enabled`, `.disabled` | Read | Read from the game and the options | n/a |
| `action.<key>.in_range` | Read | The game's range check for the ability | n/a |
| `action.<key>.ready`, `action.<key>.usable_in` | Estimated | Built on the cooldown and resource estimates | n/a |
| `action.<key>.cost`, `action.<key>.travel_time` | Read | From the class pack | n/a |
| `action.<key>.cast`, `.execute_time`, `.gcd` | Estimated | From the class pack, scaled by the haste estimate in combat | n/a |
| `gcd.remains`, `gcd.max` | Estimated | From the player's casts and the haste estimate | n/a |
| `prev.<N>.<key>`, `prev_gcd.<N>.<key>`, `prev_off_gcd.<N>.<key>` | Read | The player's own casts, then the forecast's | n/a |
| `channeling`, `channel_remains` | Read | The player's own cast | n/a |
| `totem.<element>.up`, `totem.<element>.remains` | Estimated | In combat, from the player's casts and each totem's length | n/a |

## The target

| Expression | Support | On Forever | Write this instead |
|---|---|---|---|
| `target.exists`, `target.is_player`, `target.is_dead`, `target.level` | Read | Read from the game | n/a |
| `target.within<N>`, `target.outside<N>`, `target.range<A>to<B>`, `target.distance` | Estimated | From the range checks of the abilities Hekili Forever tracks; while the range is unknown, all are true | n/a |
| `target.is_boss` | Read | Read from the game, in the open world and in dungeon and raid boss fights | n/a |
| `target.creature_type`, `target.is_undead`, `target.is_demon` | Limited | Read in the open world; `unknown` and false in dungeons and raids | n/a |
| `target.is_targeting_player` | Limited | Read in the open world; false while the game hides it, as in dungeon fights | n/a |
| `target.casting` | Read | True while the target casts something the game said can be interrupted; false while that is not known, and for a cast that cannot be interrupted. How much of the cast is left is read in bands (LibHiddenValues) for interrupt timing | n/a |
| `target.moving` | Limited | Read out of combat; false in combat, because the game hides the target's speed | n/a |

## Enemies

| Expression | Support | On Forever | Write this instead |
|---|---|---|---|
| `active_enemies`, `spell_targets.<key>` | Limited | Counts the target and the enemies with a nameplate, with **Count Nameplates Near You**; without enemy nameplates it is usually 1, in dungeons and raids always ([How targets are counted](How-Targets-Are-Counted)) | n/a |
| `cycle_enemies` | Limited | Needs **Allow Target Swaps** and enemy nameplates; otherwise 1. With several enemies in combat, an enemy whose estimated time to die is 6 s or less by default (or that just died) is not counted; an enemy with no estimate yet is | n/a |
| `raid_event.adds.up`, `.count`, `.in`, `.remains` | Limited | Worked out from `active_enemies`; `.remains` reads `fight_remains` | `active_enemies>1` |

## The player and the fight

| Expression | Support | On Forever | Write this instead |
|---|---|---|---|
| `time` | Read | Seconds since combat started | n/a |
| `moving` | Read | The player is moving | n/a |
| `aggro`, `tanking` | Read | From the game's threat status | n/a |
| `level`, `solo`, `group`, `latency` | Read | Read from the game | n/a |
| `haste`, `spell_haste`, `melee_haste`, `crit`, `mastery_value` | Estimated | Read out of combat; in combat, the last read adjusted for the buffs the class pack knows | n/a |
| `talent.<key>.enabled`, `talent.<key>.rank` | Read | Read from the game | n/a |
| `equipped.<item>`, `set_bonus.<name>`, `main_hand.<kind>`, `off_hand.<kind>` | Read | From the equipped gear | n/a |
| `trinket.t1.cooldown.ready`, `trinket.t2.cooldown.ready` and other item cooldowns | Read | The game reports item cooldowns | n/a |
| `pet.alive` and the other pet values | Read | Read from the game | n/a |
| Swing timers, such as `mainhand_remains` | Estimated | Names a class pack registers; from the swings the game reports, with the swing speed estimated in combat | n/a |
| `toggle.<name>`, `settings.<key>`, `variable.<name>` | Read | Values of the addon, not of the game | n/a |
| `window.<name>.*` | Read | Rotation windows a class pack opens from what the game reports ([APL windows](APL-Windows)) | n/a |

## See also

- [APL Forever differences](APL-Forever-Differences): the same differences, beside SimulationCraft and retail Hekili
- [APL debugging](APL-Debugging): reading a line's result in a snapshot
- [Accuracy](Accuracy): how much the hidden values cost, per specialization
