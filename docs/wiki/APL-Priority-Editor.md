<!--
Purpose: The Priorities editor, the Edit Priority, Edit Entry and Edit Conditions windows with every field.
Type: Reference
Audience: theorycrafters
Prerequisites: [APL overview](APL-Overview).
-->
The **priority editor** is the part of the options where a priority is viewed, copied, edited, imported and exported. Each priority has its own page under **/hekili > Priorities**, inside its specialization, with four tabs: **Summary**, **Source**, **Action Lists** and **Export**. A whole priority is changed in the window **Edit Priority**, one entry in the window **Edit Entry**. This page lists the fields of the tabs and of that window. The text form behind the fields is described in [APL syntax reference](APL-Syntax-Reference).

A built-in priority is replaced by the shipped version whenever the addon updates, so changes made to it are not kept, and its name and specialization are locked. To change one, copy it first ([APL tutorial: your first custom priority](APL-Tutorial-Your-First-Custom-Priority)).

## The tabs

| Tab | What it holds |
|---|---|
| **Summary** | Whether the priority is active, its name and specialization, its description, and buttons to copy it and to reload a built-in priority or delete a custom one |
| **Source** | The author, the date, the source link, the SimulationCraft text, the **Edit Priority** button, and **Import** with its **Import Log** |
| **Action Lists** | One list and one entry at a time: what the entry does, what is set on it and its conditions, to read. The pencil icon beside it opens **Edit Entry** |
| **Export** | The **Priority Export String**, to share the priority |

The buttons beside **Priority Name** on the **Summary** tab are icons. Hover over one for its name: Copy Priority, Reload Priority (built-in priorities only) or Delete Priority (custom priorities only).

The **Priorities** page itself has **Create a New Priority**, with **Priority Name**, **Specialization** and **Create New Pack**, and **Import / Export** for share strings.

## The fields of the tabs

The table below lists the fields, shown for the Warrior's Arms priority: list names such as `cd_racials`, the action counts and the **Specialization** choices are that priority's. **Stress Test Results** has no description: it shows the automatic stress test's result and the warnings about this priority, made when the export string is built.

<!-- GENERATED:options-editor -->
<!-- /GENERATED -->

## Editing an entry

Choose the list in **Action List** and the line in **Entry**. Action lists are added and removed in [Edit Priority](#editing-a-whole-priority).

| To | Do this |
|---|---|
| Change the entry | Click the pencil icon. **Edit Entry** opens over the options |
| Change its conditions only | Click **Edit Conditions…** under them. That window opens alone |
| Add an entry | Click the plus icon. The same window opens for a new entry, which goes in below the chosen one |

Nothing changes until you press **Accept**; **Cancel**, Escape or closing the options leaves the entry as it was. An accepted change takes effect at once, without an import. During a fight both windows can be read, but nothing can be changed; what you had typed is still there afterwards.

### The Edit Entry window

- The **Action** card says what the entry does; its **Enabled** box switches the entry off without deleting it. An entry that is not enabled is grey in the list.
- The **Conditions** card shows the conditions. **Edit Conditions…** opens them as a list of checks to pick, change and drag, or as text. A sequence, a window and a restart_sequence have only this card and **Enabled**; change the rest of such a line in the text of the priority.
- The **Modifiers** card lists the modifiers the entry has. **Add Modifier** offers the others that fit this kind of entry; the red cross takes one away.
- The **Display** card holds the texts and the icon a recommendation shows. Folded, it says what is set in it.
- **Summary** says the conditions in sentences, each with a green, red or grey mark for yes, no or not known right now. Hover over a mark to see why. An entry with a **Target Condition** has that as its own part, and **Action Result** is yes only when both it and the conditions hold for your current target.
- **Issues** lists what is wrong. Click one to go to its field. While there is an error, **Accept** is off; a warning does not stop you.
- A comment (`-- note`) in a condition is kept until you change that condition here. The window tells you when one is gone.

Hover over a field for its help. The fields of each card:

<!-- GENERATED:edit-entry -->
<!-- /GENERATED -->

Each field stores one line option. [APL line options](APL-Line-Options) gives the option behind each field. An option that has no field for this kind of entry stays on it unchanged, and **Issues** says so where the entry cannot take it.

## Editing a whole priority

**Edit Priority** on the **Source** tab opens the priority's Source text in one window, with all its action lists. Like **Import**, it is available only while the character is in the priority's specialization.

1. Make the changes and press **Accept**. They go into the text on the **Source** tab, and the recommendations stay as they were.
2. Press **Import**. Until you do, it has a yellow mark; if the text differed from the action lists before your changes, the line beside it says so instead. Now the changes are in use.

The Source text is what you edit; **Import** puts it to use. If the text differs from the action lists in use, a line beside **Import** says so, and the window has a button **Start from My Action Lists**, which puts what the lists say into the window. Lines like `# words` over an entry the lists no longer have go too. A priority without a Source text starts from its action lists.

An edit on the **Action Lists** tab shows in the Source text at once, in the lines it is about, as long as the two said the same before it. If they did not, the edit is in the action lists alone and the text stays as it is. If you delete an entry or an action list there, the `# words` over its lines go from the text too, and the question before it shows them.

The window lies inside the options window and fills it. To make both larger or smaller, drag the bottom right corner, the right edge or the bottom edge of the options window. To move both, drag the title at the top of the options window.

**Cancel**, Escape or closing the options leaves everything as it was. For a built-in priority the window has a **Copy Priority** button: what you changed or typed so far goes on in the copy.

| To | Do this |
|---|---|
| Show another action list | Click its tab. The number beside the name is how many entries it has |
| Pick an entry | Click it. Its tools appear under it |
| Change an entry | Double-click it, or press **Edit Entry**. [Edit Entry](#the-edit-entry-window) opens over the window |
| Add an entry | Press **Add Entry Below** |
| Change the order | Drag the entry by the dots at its left, or use the arrows |
| Move an entry to another list | Drag it onto that list's tab, or press **Move to Action List**. It goes to the end of that list |
| Add an action list | Press **Move to Action List**, then **New Action List…**: a list begins with an entry. Then press **Add Call in** the line above its entries, so that the list is used |
| Remove an action list | Show it and press the red cross at the end of the tabs. `default` and `precombat` cannot be removed |

Before an action list goes, the window says how many entries go with it and which entries call it. **Delete Calls** deletes those calls too; **Change Calls** makes them run the list chosen in **Call Instead**. The same question comes when the last entry of a called list is deleted or moved away.

**Summary** and **Issues** are as in Edit Entry, for the picked entry and for the whole priority. An error the priority had before is a warning and does not turn **Accept** off.

**Text** at the top right shows the whole priority as text, to read, type or paste. A text that cannot be read stays as you typed it, and **Issues** gives the line and the reason; **Accept** is off until it reads. It is your **Source** text with your changes in it: every line you did not change stays as you wrote it, blank lines too. Lines that begin with `#` go with the entry they stand over. If you delete that entry, its `# words` go too, and the window tells you so; the other lines **Import** skips stay. An entry with an ability Hekili does not know, such as `flask`, keeps its name, in grey: Hekili skips it.

## Importing text

What you type in **Priority (SimulationCraft Action Priority List)** on the **Source** tab is the Source text as soon as you leave the box. **Import** rebuilds the priority's lists from it. An entry whose line is the same stays as it is. It is available only while the character is in the priority's specialization. Every change the importer made, and every line it could not use, is listed in **Import Log**.

> [!WARNING]
> **Different from retail Hekili:** Pooling options carried over from the original Hekili are not needed. Each line already waits for its own cost in the forecast.

## See also

- [APL line options](APL-Line-Options)
- [APL tutorial: your first custom priority](APL-Tutorial-Your-First-Custom-Priority)
- [Profiles and sharing](Profiles-And-Sharing)
