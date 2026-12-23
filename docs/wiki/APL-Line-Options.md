<!--
Purpose: use_off_gcd, focus, label, icon, cycle_targets, and the refused or ignored options.
Type: Reference
Audience: theorycrafters
Prerequisites: [APL syntax reference](APL-Syntax-Reference).
-->
The **APL line options** are the `<option>=<value>` pairs that follow the action on a priority line, such as `use_off_gcd=1` or `focus=2`. This page lists every option Hekili Forever reads, the options it accepts but does nothing with, and how each path into the addon treats them. The line grammar is in [APL syntax reference](APL-Syntax-Reference), and the matching fields of the editor are in [APL priority editor](APL-Priority-Editor).

An option written `=1` is on; `=0` or leaving it out is off. Options that hold a condition take the same expressions as `if=` ([APL expression reference](APL-Expression-Reference)).

## Options a line accepts

| Option | Value | Effect | Editor field |
|---|---|---|---|
| `if` | Condition | The line is used only while it holds. | **Conditions** |
| `name` | List, ability, variable or window name | The target of `call_action_list`, `run_action_list`, `cancel_action`, `variable`, `open_window` and `close_window` | **Action List to Run**, **Action Name**, **Variable Name**, **Window Name** |
| `use_off_gcd` | 1 | The line can be chosen while the global cooldown (GCD) runs, for an ability that is off the GCD. | **Use Off GCD** |
| `focus` | Whole number, 1 highest | Makes the line a focus candidate for the Timeline display style ([Focus](#focus)). 0 is off. | **Focus Tier** |
| `label` | Text | Text drawn on the recommended icon, while `label_if` holds | **Label** |
| `label_if` | Condition | When the label shows. With no `label_if`, it always shows. | **Label Condition** |
| `icon` | Texture file ID or path | An icon a display can draw in place of the ability's own, while `icon_if` holds | **Icon** |
| `icon_if` | Condition | When the icon override shows | **Icon Condition** |
| `cycle_targets` | 1 | Checks the other enemies and shows a target swap when the line suits another target better ([Target swaps](#target-swaps)) | **Cycle Targets** |
| `max_cycle_targets` | Number | The most targets `cycle_targets` checks | **Max Cycle Targets** |
| `other_target` | 1 | The line is for another enemy only, never the current target: it is shown only while another counted enemy lacks the ability's debuff | **Other Target Only** |
| `cycle_aura` | Aura key | The swap is keyed on this aura instead of the ability's own (the default): a line with `other_target=1` is shown only while the current target carries the aura and another counted enemy lacks it | **Cycle Aura** |
| `buff_name` | Aura key | The aura `cancel_buff` removes | **Buff Name** |
| `sec` | Seconds, or an expression | How long a `wait` line waits (0.5 when not given) | **Wait Time** |
| `for_next` | 1 | `pool_resource` delays the walk for the next line ([Pooling](#pooling)) | **Pool for Next Entry** |
| `extra_amount` | Number | With `for_next=1`, the resource to pool beyond the next line's cost | **Extra Pooling** |
| `value`, `value_else`, `op`, `default` | Expression, operation | A `variable` line's value ([Variables](APL-Syntax-Reference#variables)) | **Value**, **Value when Conditions are Not Met**, **Operation**, **Default** |
| `pure` | 1 | A `variable` line read in place at each line that reads it ([Pure variables](APL-Syntax-Reference#pure-variables)) | none |
| `duration`, `refresh`, `max_refresh`, `max_duration`, `reset_on_target_change` | seconds or `combat`, 0 or 1, count, seconds, 0 or 1 | A `window` entry's length, refresh and caps, in the `windows` list only; an `open_window` or `close_window` line takes none of them ([APL windows](APL-Windows#declaring-a-window-in-the-priority)) | none |
| `line_cd` | Seconds | After the ability is cast in combat, the line waits this long before it can be chosen again. | **Entry Cooldown** |
| `sync` | Ability key | The line waits until that ability is ready too. | **Sync With** |
| `moving` | 1 or 0 | 1: only while the player moves. 0: only while the player stands still. | **Check Movement**, **Movement** |
| `only_cwc` | 1 | Only while the player channels a spell, for an ability the class pack allows during a channel | **During Channel** |
| `strict` | 1 | On a list call: test the condition now only, with no look ahead | **Test Conditions Immediately** |
| `strict_if` | Condition | On a list call: a condition that must hold now before `if=` is tested | **Additional Immediate Criteria** |
| `target_if` | Condition | Which enemy the line is for: the current target if it meets the condition, else another enemy that does, shown as a target swap ([Target condition](#target-condition)) | **Target Condition** |
| `caption` | Text, 20 characters at most | Short text that can appear on the icon, when the display shows captions | **Caption** |
| `description` | Text | Shown when the display is paused and the icon is hovered | **Description** |
| `interrupt_if`, `interrupt_immediate`, `chain`, `early_chain_if` | Condition | On the line of a channeled ability: when the channel may be broken for another line, or recast at its last tick. `interrupt_if` is read at each tick but the last (the GCD ready, or more than the spell queue window from ready) and at the GCD's end; once true, the cut stays shown until the channel ends or the target changes | **Interrupt Condition**, **Interrupt at Once**, **Chain Channel**, **Early Chain Condition** |
| `interrupt` | Condition | On the line of a channeled ability: while it holds, another line may break the channel, once the GCD is ready and at a channel tick | **Interrupt Channel** |

From Feral (wowsims.com):

```simc
actions+=/elunes_light,use_off_gcd=1,if=action.elunes_light.known&(toggle.movement&target.outside5|target.within5)
```

### Focus

The Timeline display style draws one recommendation in its now circle: among the lines with a focus tier that are due within the focus horizon, the lowest tier wins, then the soonest. The built-in priorities give tier 1 to reactive lines the player must catch, such as Shred on Clearcasting, and tier 2 to upkeep, such as Rake and Rip. Other display styles ignore `focus`. From Feral (wowsims.com), shortened:

```simc
actions+=/rip,focus=2,if=((!action.cat_form.known|buff.cat_form.up)&...
```

[Reading the displays](Reading-The-Displays) shows how a focus line looks.

### Target swaps

`cycle_targets=1` and `other_target=1` act only when target swaps are allowed for the specialization (`/hekili set cycle`) and more than one enemy is counted. With a single valid enemy the line is tested on the current target. A line that would be better on another target shows the target-swap indicator on its icon ([How targets are counted](How-Targets-Are-Counted)).

### Target condition

`target_if=<condition>` says which enemy a line is for, as in SimulationCraft:

1. The current target meets it: the line is for the current target, and `if=` is tested as usual.
2. It does not, but another enemy does: `if=` is tested on that same enemy, and the line shows as a target swap. This needs what every target swap needs ([Target swaps](#target-swaps)). With `other_target=1` beside it, only this step is used.
3. No enemy does: the line is skipped.

```simc
actions+=/rend,target_if=refreshable&target.health.pct>=30
actions+=/execute,target_if=target.health.pct<=20
```

Very little can be detected on enemies other than the current target:

| Name | On another enemy |
|---|---|
| `target.health.pct`, `target.health_pct` | In steps of 5%, so compare it with a multiple of 5. For up to four enemies besides the target. |
| `target.time_to_die`, `target.ttd_known` | An estimate, 10 to 25 seconds after the enemy joins the fight. For up to four enemies besides the target. |
| `target.level`, `target.is_boss`, `target.is_add` | Read |
| `debuff.<name>` or `dot.<name>` with `.up`, `.down`, `.ticking`, `.remains`, `.stack`, `.refreshable` or `.duration`; `refreshable`, `remains` and `ticking` alone for the line's own ability | Remembered from the time the enemy was the target, for up to 16 enemies. A debuff that an area spell put on an enemy that never was the target is missed, and in dungeons an enemy is forgotten when its nameplate disappears; the line may then suggest a swap to an enemy that still has the debuff. |
| `rage`, `buff.<name>`, `cooldown.<name>`, `talent.<name>`, `settings.<name>`, `active_enemies` and other names about the player or the fight, except combo points | The same for every enemy |
| Any other name about the target, such as `target.casting`, `target.distance`, `target.creature_type` or `boss`; `combo_points`, which belong to your current target; a `variable` that reads any name about the target | Not detected: a line that uses one, in `target_if` or in `if=`, never shows a swap. It still works on the current target. |

- When a value the line asks for is not known on an enemy, the line does not suggest that enemy.
- Hekili Forever cannot show which enemy it means, and it does not leave out enemies under crowd control.
- Some abilities never show a swap. The editor says so.
  - Abilities that need something of their target that Hekili Forever cannot check on another enemy, such as Exorcism and Polymorph (a creature type), Drain Mana (mana) or Overpower (a dodge).
  - Finishing moves, because your combo points belong to your current target.
  - Abilities that are not aimed at one enemy, such as Thunder Clap, Blizzard and Battle Shout.
- When Hekili Forever cannot read a `target_if`, the line uses only its `if=`. A line without `if=` is skipped. The editor says so.
- `first:` in front means the same as no prefix. `min:` and `max:` ask for the enemy with the lowest or highest value; Hekili Forever cannot compare enemies, so a `target_if` with one of them, or one that is a number and not a yes/no, has no effect.
- On a `variable` line or a list call, `target_if` picks no enemy: the importer makes it the condition when the line has no `if=`.

### Pooling

`pool_resource` has two forms.

- `pool_resource,for_next=1[,extra_amount=<n>]`: when the next line's ability is known, usable and off cooldown but its resource is short, the walk moves its clock forward until the low end of the resource covers the cost plus `extra_amount`, and continues only if the next line's condition holds at that time. It waits for the current target only: when the next line would be a target swap, nothing is pooled for it. When the resource is already there, or the wait would pass the current choice, the line does nothing.
- `pool_resource,if=<condition>` (without `for_next=1`): while the condition is true, no line below it is recommended, in its list and in the lists that called it. The lines below are offered from the first time in the forecast at which the condition is false, so their icon counts down to that time. When the condition stays true through the whole forecast, nothing below it is shown. Lines above it are not affected, and the line never shows an icon of its own. `wait=<seconds>` is kept but has no effect: every update checks the condition again.

> [!WARNING]
> **Different from retail Hekili:** A priority does not need `pool_resource` to wait for energy, rage or mana. Every line already waits for its own cost in the forecast ([Comparisons that wait](APL-Expression-Reference#comparisons-that-wait)).

## Options that change when a line is ready

| Option | Editor field | Effect |
|---|---|---|
| `max_energy` | **Max Energy** | On an ability whose pack declares an `excess_cap` (the energy or other resource it converts beyond its cost), the line waits for the cost plus that cap, at most the resource's maximum. Only when the line is ready changes; the cost and the spend stay the ability's own. Shown only for such an ability, such as Ferocious Bite. |
| `use_while_casting` | **Use While Casting** | An instant ability does not wait for the player's current cast or channel to end. An ability with its own cast time still waits. |
| `interrupt_global` | **Any Entry Interrupts** | On a channel's line: any line above it in the priority may break the channel at once. Beside `interrupt_if` or a holding `interrupt`, their checks decide instead. |

## Ignored options

These options are accepted and stored, but nothing in Hekili Forever reads them. The channel-breaking options that work are `interrupt`, `interrupt_global`, `interrupt_if`, `interrupt_immediate`, `chain` and `early_chain_if`.

| Option | Editor field | Note |
|---|---|---|
| `wait` on `pool_resource` | none | The entries below wait while the line's condition is true, however long that is ([Pooling](#pooling)). |
| `strict`, `strict_if` on an ability line | none | They act only on `call_action_list`, `run_action_list` and `use_items` lines. |

The importer drops SimulationCraft lines for `snapshot_stats`, `flask`, `food` and `augmentation` without a warning.

## Options by path

- **The importer** reads every option above. It warns in the **Import Log** about an unsupported action, a `use_item` it cannot match to an item (the line is switched off), an unknown window name (the line is switched off) and a `focus` that is not a whole number (the option is dropped).
- **The editor** shows only the fields that apply to the line's action.
- **A priority source** (`tools/make_pack.lua`) accepts `name`, `buff_name`, `use_off_gcd`, `cycle_targets`, `max_cycle_targets`, `other_target`, `cycle_aura`, `focus`, `label`, `label_if`, `icon`, `icon_if` and `if`, and stops the build on any other option.

## See also

- [APL Forever differences](APL-Forever-Differences)
- [APL conditions on Forever](APL-Conditions-On-Forever): which conditions are read, estimated, limited or fixed, and what to write instead
- [APL debugging](APL-Debugging)
