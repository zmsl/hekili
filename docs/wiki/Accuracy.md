<!--
Purpose: How closely the recommendations follow wowsims.com, and what the hidden values cost.
Type: Reference
Audience: everyone
Prerequisites: None.
-->
The **Accuracy** page reports, for each specialization and priority, how closely Hekili Forever's recommendations follow the rotations from [wowsims.com](https://wowsims.com), and how much the values the game hides cost. All numbers come from test simulations run outside the game. None was measured in live play.

<!-- GENERATED:accuracy-meta -->
<!-- /GENERATED -->

## The board

![The accuracy of every specialization: three measures with two bars each, and a letter rating](images/Accuracy-1.png)

Each specialization has three measures. The top bar and the big number are with your own buffs and debuffs visible. The bottom bar and the small number on the right are with them secret, as on the live servers when the Cooldown Manager shows none of them. That is the worst case; real play usually lands between the two. The small number appears only when the drop is 2 points or more. The letter is the average of the six numbers: S is 98% and up, A 95%, B 92%, C 88%, D 80%, and E is below 80%. The table below holds the same numbers.

## Reading the table

Each cell holds two numbers, **full information / live-like**.

- **Full information**: the test lets Hekili Forever see the player's own buffs and debuffs, as the original Hekili could. Resources stay hidden.
- **Live-like**: the player's own buffs and debuffs are also hidden in combat, as on the live client, and the game's Cooldown Manager shows none of them. This is the lower bound. In real play the result lies between the two numbers, depending on what the Cooldown Manager shows.

The three measures are:

- **Matches wowsims**: wowsims.com's own log of a 180-second fight is played back to Hekili Forever, with the hidden values kept hidden. The number is the share of decisions where Hekili Forever's first icon was the ability wowsims cast next.
- **Hidden values, solo**: twenty simulated fights, each played twice: once with only the values the game shows, and once with the true values. The number is the share of moments where both runs showed the same first icon, taking the worst of three sets of fights. 1.000 means the hidden values cost a player fighting alone nothing.
- **Hidden values, crowded target**: the same test with 39 other simulated players attacking the target. It is reported only; no check fails when it drops.

## Results

<!-- GENERATED:accuracy -->
<!-- /GENERATED -->

## Lowest values

- **Matches wowsims, full information:** Beast Mastery Turret (0.796) and Shadow Brand (0.835) are the lowest. Every other priority with a wowsims fight log is at 0.89 or above.
- **Hidden values, full information:** Warrior Protection is the lowest on both (0.852 solo, 0.799 crowded target). Next lowest solo are Frostfire (0.891), Fury (0.905) and Guardian (0.907); next lowest with a crowded target are Guardian (0.829) and Fury (0.846).
- **Live-like:** the largest drops are for priorities that depend on the player's own buffs: Enhancement (0.173 solo), Arcane (0.549 solo, 0.688 matches wowsims), Fire (0.745 solo) and Affliction (0.809 solo). Priorities that test none of their own buffs do not change.

## What the numbers do not show

- Live play. The tests have no boss mechanics, no movement and a single target.
- Damage. The numbers count matching decisions, not damage done.
- Priorities that are not in the table. The measurements come from the version named in the facts table above; a priority added after it has no row until the next measurement.

## See also

- [What Hekili Forever can and cannot know](What-Hekili-Forever-Can-And-Cannot-Know)
- [wowsims priorities explained](APL-wowsims-Packs-Explained)
