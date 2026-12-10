<!--
Purpose: What the game's Cooldown Manager gives Hekili Forever, and the per-aura switches.
Type: Explanation
Audience: players
Prerequisites: None.
-->
The **Cooldown Manager** is a feature of the game client: bars of icons that show chosen cooldowns and auras. During combat, the game hides the player's buffs and debuffs from addons, but it still shows them on the Cooldown Manager's bars. Hekili Forever reads those bars to learn whether a buff or debuff is up. The **Cooldown Manager** page of its options lists the auras it can learn this way, with a switch for each.

| Cooldown Manager | |
|---|---|
| Where | **/hekili > Cooldown Manager** |
| Needs | The game's Cooldown Manager turned on, with the aura on one of its bars |
| Switches | One per aura, on by default unless the class addon says otherwise; saved per specialization |
| Applies | After combat |

## What it provides

Without the Cooldown Manager, Hekili Forever estimates in combat whether each buff or debuff is up, from the casts it has seen and the aura's known duration. An estimate can drift: a proc that the addon did not predict, or a debuff that ends early, is not seen.

When one of the Cooldown Manager's bars shows one of the player's auras, Hekili Forever uses it to correct whether that aura is up. Hekili Forever learns only about the auras that are on a bar. An aura that the game offers but that sits in no bar teaches it nothing.

The bars also show how many stacks a buff of yours has. When a priority line checks the stacks of one of your buffs (such as Heating Up at 3), Hekili Forever reads that count from the bar during combat. The buff must be in the Tracked Buffs or Tracked Bars section of the Cooldown Manager: an Essential or Utility icon shows no count. The game shows no number at 1 stack, so 1 stack is known from the buff being up. Without the buff on such a bar, Hekili Forever uses its own estimate of the stacks.

An icon proves itself the first time it lights up for an aura. From then on, when it stays dark after one of your casts, Hekili Forever knows the aura did not land. Hekili Forever remembers the proven icons for each character across logouts and reloads, so a debuff that misses in your first pull is caught too. Moving an icon to another bar or removing it in the game's settings makes Hekili Forever forget that icon until it lights up again. Changes you discard are ignored.

The game's Cooldown Manager must be turned on in the game's options. When it is off, the panel says so. When the game offers no Cooldown Manager to the character, the panel shows the game's reason.

Hekili Forever always uses the Cooldown Manager this way; there is no setting that turns the whole feature off.

## The panel

The top of the panel shows the state of the Cooldown Manager's layout:

| Status | Meaning |
|---|---|
| Managed by Hekili | The Hekili layout is active (see below) |
| Your layout | Your own Cooldown Manager layout is in use; Hekili Forever reads it as it is |
| Reload pending | A layout change is written and waits for a reload |
| Checking layout | After a reload, Hekili Forever checks that the game kept the Hekili layout: a few seconds, or until combat ends |
| In combat | Changes apply after combat; the layout buttons wait until then |

The status's tooltip explains the panel and the Hekili layout. The Layout card says what state the layout is in and holds its buttons (see below). A button's tooltip explains what it does.

## The per-aura switches

The **Auras Hekili reads** card shows a check box for each aura that both the game's Cooldown Manager and the class addon know, with the aura's icon:

- a **gold** name: the aura is on one of the Cooldown Manager's bars, so Hekili Forever reads it there;
- a **grey** name: the aura is not on a bar. Its switch takes effect once the aura is added to a bar in the game's settings.

The search box above the check boxes keeps only the auras whose name holds what you type. The All, On a bar and Not on a bar buttons show every aura, only the gold ones, or only the grey ones. Under the check boxes, a count says how many of the auras Hekili Forever reads.

Turning a switch off makes Hekili Forever ignore that aura on the bars, and go back to its own estimate. A class addon can set a switch off by default when reading that aura from the bars does more harm than good. The switches are saved for each specialization. The reset icon in the card's title row returns every switch of the current specialization to its default; it is greyed out while every switch is at its default.

A switch changed during combat takes effect when combat ends.

Each aura's tooltip says what Hekili Forever sees for that aura, and how to fix an aura that is not on a bar.

## Letting Hekili arrange the Cooldown Manager

Instead of placing each aura yourself in the game's Cooldown Settings, you can let Hekili Forever do it. The button **Let Hekili arrange the Cooldown Manager** in the Layout card asks first, then:

- saves your current Cooldown Manager layout;
- adds one layout named Hekili. It is a copy of your active layout in which every aura with its switch on is shown, and it uses one of the game's five layout slots;
- makes Hekili the active layout once you reload. **Reload now** in the Layout card reloads at once.

After the reload, Hekili Forever checks that the game built the layout. While the Hekili layout is active, the Cooldown Manager's icons and bars are invisible: Hekili Forever still reads them, and the rest of your interface is unchanged. Each character on Forever has one specialization slot, so the one layout serves every talent tree and every priority of the class.

**Restore my Cooldown Manager** puts your own layout back. When nothing else changed, it is written back exactly as it was. When you changed other layouts in the meantime, only the Hekili layout is removed and your changes stay. A reload finishes the restore. Before the first reload, the same button is named Undo and needs no reload.

The panel says what state the Cooldown Manager is in, and Hekili Forever never fights your choices:

- You can edit the Hekili layout in the Cooldown Settings: reorder it, move or resize its bars, or add entries of your own. Hekili Forever keeps managing as long as every aura it reads is still on a Tracked Bar there.
- If you take an aura Hekili Forever reads off the Tracked Bars of the Hekili layout, or hide it, Hekili Forever shows the Cooldown Manager again and names the aura. Put it back in the Cooldown Settings, or click **Update the Hekili layout**: it adds back only the missing auras and keeps your order and your own entries (a reload finishes it). Restore still puts your own layout back.
- If you switch to another layout, or delete the Hekili layout in the Cooldown Settings, Hekili Forever reads your layout again and shows the Cooldown Manager. **Use the Hekili layout** switches back.
- If a priority needs an aura the Hekili layout does not show yet (after a talent change, for example), **Update the Hekili layout** rewrites only that layout; a reload finishes it.
- If the Cooldown Manager is turned off in the game options, Hekili Forever changes nothing and estimates every aura.
- With all five layout slots in use, nothing is written: delete a layout in the Cooldown Settings first.
- Nothing is written in combat; the buttons wait until combat ends.

When one of these happens on its own (at a login, or when the game changes the layout), Hekili Forever also says it once in chat.

## Effect on accuracy

The more of a priority's own buffs are on the Cooldown Manager's bars, the closer its recommendations stay to what it would show with every value known. The [Accuracy](Accuracy) page shows two scores per specialization. The bottom one assumes the Cooldown Manager shows none of the player's own buffs and debuffs, the case with the least to go on; real play usually lands between the two.

## See also

- [What Hekili Forever can and cannot know](What-Hekili-Forever-Can-And-Cannot-Know)
