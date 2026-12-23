<!--
Purpose: The Priorities editor, the Edit Entry and Edit Conditions windows with every field.
Type: Reference
Audience: theorycrafters
Prerequisites: [APL overview](APL-Overview).
-->
The **priority editor** is the part of the options where a priority is viewed, copied, edited, imported and exported. Each priority has its own page under **/hekili > Priorities**, inside its specialization, with four tabs: **Summary**, **Source**, **Action Lists** and **Export**. An entry of an action list is changed in a window of its own, **Edit Entry**. This page lists the fields of the tabs and of that window. The text form behind the fields is described in [APL syntax reference](APL-Syntax-Reference).

A built-in priority is replaced by the shipped version whenever the addon updates, so changes made to it are not kept, and its name and specialization are locked. To change one, copy it first ([APL tutorial: your first custom priority](APL-Tutorial-Your-First-Custom-Priority)).

## The tabs

| Tab | What it holds |
|---|---|
| **Summary** | Whether the priority is active, its name and specialization, its description, and buttons to copy it and to reload a built-in priority or delete a custom one |
| **Source** | The author, the date, the source link, and the SimulationCraft text with its **Import** button and **Import Log** |
| **Action Lists** | One list and one entry at a time: what the entry does, what is set on it and its conditions, to read. The pencil icon beside it opens **Edit Entry** |
| **Export** | The **Priority Export String**, to share the priority |

The buttons beside **Priority Name** on the **Summary** tab are icons. Hover over one for its name: Copy Priority, Reload Priority (built-in priorities only) or Delete Priority (custom priorities only).

The **Priorities** page itself has **Create a New Priority**, with **Priority Name**, **Specialization** and **Create New Pack**, and **Import / Export** for share strings.

## The fields of the tabs

The table below lists the fields, shown for the Warrior's Arms priority: list names such as `cd_racials`, the action counts and the **Specialization** choices are that priority's. **Stress Test Results** has no description: it shows the automatic stress test's result and the warnings about this priority, made when the export string is built.

<!-- GENERATED:options-editor -->
<!-- /GENERATED -->

## Editing an entry

Choose the list in **Action List** and the line in **Entry**. A list is added with **Add List**.

| To | Do this |
|---|---|
| Change the entry | Click the pencil icon. **Edit Entry** opens over the options |
| Change its conditions only | Click **Edit Conditions…** under them. That window opens alone |
| Add an entry | Click the plus icon. The same window opens for a new entry, which goes in below the chosen one |

Nothing changes until you press **Accept**; **Cancel**, Escape or closing the options leaves the entry as it was. An accepted change takes effect at once, without an import. During a fight both windows can be read, but nothing can be changed; what you had typed is still there afterwards.

### The Edit Entry window

- The **Action** card says what the entry does; its **Enabled** box switches the entry off without deleting it. An entry that is not enabled is grey in the list.
- The **Conditions** card shows the conditions. **Edit Conditions…** opens them as a list of checks to pick, change and drag, or as text.
- The **Modifiers** card lists the modifiers the entry has. **Add Modifier** offers the others that fit this kind of entry; the red cross takes one away.
- The **Display** card holds the texts and the icon a recommendation shows. It is folded while nothing in it is set.
- **Summary** says the conditions in sentences, each with a green, red or grey mark for yes, no or not known right now. Hover over a mark to see why.
- **Issues** lists what is wrong. Click one to go to its field. While there is an error, **Accept** is off; a warning does not stop you.
- A comment (`-- note`) in a condition is kept until you change that condition here. The window tells you when one is gone.

Hover over a field for its help. The fields of each card:

<!-- GENERATED:edit-entry -->
<!-- /GENERATED -->

Each field stores one line option. [APL line options](APL-Line-Options) gives the option behind each field. An option that has no field for this kind of entry stays on it unchanged, and **Issues** says so where the entry cannot take it.

## Importing text

**Import** on the **Source** tab clears the priority's lists and rebuilds them from the text in **Priority (SimulationCraft Action Priority List)**. It is available only while the character is in the priority's specialization. Every change the importer made, and every line it could not use, is listed in **Import Log**.

> [!WARNING]
> **Different from retail Hekili:** Pooling options carried over from the original Hekili are not needed. Each line already waits for its own cost in the forecast.

## See also

- [APL line options](APL-Line-Options)
- [APL tutorial: your first custom priority](APL-Tutorial-Your-First-Custom-Priority)
- [Profiles and sharing](Profiles-And-Sharing)
