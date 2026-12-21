<!--
Purpose: Every option on a specialization page, plus each class's settings.
Type: Reference
Audience: everyone
Prerequisites: None.
-->
The **specializations reference** lists every option on a specialization's page under **/hekili > Priorities**, and the settings each class adds for its specializations. The tables are generated from the addon. Each specialization keeps its own values, saved in the profile, except the **Performance** options, which are one value for the whole profile.

| Specialization page | |
|---|---|
| Where | **/hekili > Priorities**, then *your specialization* |
| Tabs | **Specialization Settings**, **Targeting**, **Performance**, then one page per priority |
| Saved | Per specialization, in your profile; **Performance**: once per profile |

## Specialization page options

Shown for one specialization; every specialization has the same options, with its own name in place of *your specialization*. The sections are:

- **Specialization Settings**: the priority in use (**Priority**), the box that makes this specialization the active one, the potion to recommend, the class's own settings and the box that turns recommendations off for this specialization.
  The settings are laid out in cards: Consumables (the potion, and the health at which a Healthstone or a Healing Potion is recommended) first, then the specialization's own (*your specialization* Preferences), then a card for each group of the class's settings (on Feral, the Bear Form settings). The cards fill the window: two columns when the settings fit side by side, one when the window is narrow, a setting's name above its slider when even that is too narrow. A gold dot after a setting's name marks a value changed from its default, which it names; every setting's tooltip names its default, and each card's reset icon (in its title row) puts that card's settings back to their defaults. The page opens with a header band across its full width, darker than the cards. On its left are the specialization's icon and name, then **Active** (ticked and greyed out while this specialization is the one Hekili recommends for: you switch from another specialization's page; otherwise an empty box: tick it to switch to this one) and a Disable box (no recommendations while this specialization is active). On its right are **Priority**, the drop-down with the magnifier that opens the priority, Settings, the **Show advanced settings** check box (shows each card's advanced settings, in orange, below a line, and the cards that hold only advanced settings, such as Feral's Rip and Ferocious Bite Timing; greyed out while the specialization has none; saved per profile), and Preset ([Presets](#presets)). With **Priority** set to (none) on a specialization without priority tabs, the settings each priority keeps for itself are greyed out, and their tooltip says to select a priority (with tabs, each tab names its priority and stays editable); the potion and the health thresholds stay available.
  A specialization with two or more priorities, where at least one of them reads a setting of its own, gets a row of priority tabs under the shared cards (Consumables and the health thresholds, which every priority of the specialization shares). Today that is Survival, Retribution, Affliction and Demonology, and any specialization you add a custom or imported priority to, when its priorities have settings of their own. Each tab shows the cards of that priority's own settings, with that priority's defaults; only the settings its lines read are shown. A change on a tab applies to that priority only. A tab does not change the priority Hekili uses: **Priority** in the header does. The tab of the priority in use has a gold dot, and the page opens on it. A tab you pick stays picked while the game runs, until you change **Priority**. A tab whose priority reads no settings of its own says so. On a narrow window the tabs wrap onto more rows. **Show advanced settings** covers every tab.
- **Targeting**: how enemies are counted ([How targets are counted](How-Targets-Are-Counted), [Setting up target counting](Setting-Up-Target-Counting)).
- **Performance**: **Frame Budget**, the share of each frame that working out recommendations may use, and **Forecast window (s)**, how far ahead the **Primary** and **AOE** displays look for the next ability that can be afforded. Raise the forecast window if the queue stays empty while a resource builds up. Both are saved once per profile: a change on one specialization's page applies to every specialization.

<!-- GENERATED:options-spec -->
<!-- /GENERATED -->

Notes on the table:

- **Count Targets Near Your Pet** appears only for classes that have a pet ability it can use.
- **Filter by Time-to-Die** is not listed: it is always hidden on Forever, at 6 seconds by default ([How targets are counted](How-Targets-Are-Counted)).
- The **Nameplate Detection** options appear only while **Count Nameplates Near You** is checked, and **Enemy Range Radius** only once **Show Enemy Nameplates** and **Show All Nameplates** are both on. Those two settings follow the game's own nameplate settings and disappear once both are on, so they have no default here. The default of **Enemy Range Radius** is set per specialization: [Default radius by specialization](Setting-Up-Target-Counting#default-radius-by-specialization) lists it.
- A specialization with no priorities on Forever shows a notice in place of these options.

Each priority of the specialization has its own page below these tabs, with its summary, its source, its action lists and its export string. The [APL priority editor](APL-Priority-Editor) page describes them.

## Presets

A preset is a named set of a specialization's settings: the values on its cards, the shared ones (the potion among them) and each priority's own. The Preset row in the header picks one: its values replace the current ones, and a setting the preset does not hold goes back to its default. The priority in use and Disable are not part of a preset.

- The drop-down lists the built-in presets first, with a lock: Default (every setting at its default) and any a class adds for a specialization (Subtlety Rogue: Long boss fights, Slice and Dice Minimum Energy 100; its tooltip line shows while it is selected). A line follows, then your presets. Built-in presets come with Hekili Forever and follow its updates; they cannot be changed, renamed or deleted. When an update adds a built-in preset with the name of one of yours, capitals aside, yours is renamed once with a number after its name (such as *(2)*), keeping its settings, and a chat line says so.
- When the settings differ from the selected preset, its entry says *(changed)*, and Save and Revert become available. A setting put back to its default counts as unchanged. Save keeps the changes in the selected preset; on a built-in one it asks for a name and makes a new preset. Revert puts the selected preset's values back, after asking (it discards your unsaved changes).
- Picking another preset while there are unsaved changes asks first.
- The menu beside them holds Save as New Preset..., Rename... and Delete (your presets only; deleting one keeps the current settings), Export (a text to copy and share) and Import... (paste such a text: the preset is added to your list under its name, numbered when the name is taken; it is not applied until you pick it; a value for a setting this version does not have, or of the wrong kind, is left out, and the chat line says how many). A preset made by a newer version of Hekili Forever is refused until you update. A preset exported for another specialization is refused.

Presets are saved per specialization in your profile. Copying a profile copies its presets; resetting a profile keeps them, with the settings back at their defaults. After an update, a preset you saved with an older version is brought up to date the same way your current settings are.

`/hekili set preset` followed by a preset's name applies it from chat or a macro, in combat too ([Slash commands](Slash-Commands)).

## Class settings

The settings in the table below appear on **Specialization Settings** for the specializations listed. Built-in priorities read them. A setting with "(wowsims.com)" in its name is a switch of the wowsims.com rotation, with the default that wowsims.com gives it.

<!-- GENERATED:spec-settings -->
<!-- /GENERATED -->

A class setting can also be changed from chat or a macro with `/hekili set spec`, followed by the setting's name and a value. `/hekili help` lists the current specialization's settings by name, with their values. For example, for a Druid:

```text
/hekili set spec behind on
```

## See also

- [Choosing a priority](Choosing-A-Priority)
- [Pack settings](Pack-Settings): how a class addon declares a setting
