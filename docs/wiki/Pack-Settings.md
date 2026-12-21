<!--
Purpose: RegisterSetting, toggle and choice settings, how a priority reads settings.x.
Type: Reference
Audience: Lua developers
Prerequisites: [Pack API reference](Pack-API-Reference).
-->
A **class setting** is an option a class pack adds to its specializations' options pages, such as the Druid's Always Behind. The class pack registers it with `RegisterSetting`, the player changes it on the spec's page or with `/hekili set`, and priorities and class pack code read it as `settings.<key>`. This page describes the call, the kinds of setting, how each layer reads a setting, and lists every class setting the class packs ship.

| Class settings | |
|---|---|
| Call | `kit:RegisterSetting(key, default, option, specKey, ...)` |
| Defined in | `src/Hekili/Engine/Schema/Spec.lua` |
| Kinds | Toggle (`"toggle"`), number (`"range"`), choice (`"select"`) |
| Shown on | The specialization's page under **Priorities** |
| Read as | `settings.<key>` in a priority, a `handler`, a `now` or a `usable` |
| Saved | Per priority (a shared content setting: per specialization), in the player's profile, only once the player changes it |

## RegisterSetting

```lua
kit:RegisterSetting(key, default, option, specKey, ...)
```

| Parameter | Meaning |
|---|---|
| `key` | The setting's key: what `settings.<key>` reads and what the profile stores |
| `default` | The value until the player changes it. Never a table: a priority's own default goes in `defaults`. |
| `option` | An AceConfig option table: `type`, `name`, `desc`, `width` and, for a choice, `values` and `sorting`. The extra fields are described below. |
| `specKey, ...` | The specs that get the setting, by key. Without any, every supported spec gets it. An unknown key is an error. |

Called on the class kit, the setting is registered on each wanted spec with its own copy of `option`, so each spec keeps its own value. From `src/Hekili_Druid/Druid.lua`:

```lua
local behind = {
    type = "toggle",
    name = L["Always Behind"],
    desc = L["Hekili assumes you are always behind the target. ..."],
    width = "full",
}
spec:RegisterSetting("behind", false, behind, "feral", "balance")
```

The `name` and `desc` are player text, so they are written as `L["..."]`.

### Extra option fields

These fields of `option` are read by the core and removed before the table reaches AceConfig. Each is checked when the class pack loads; a wrong one raises an error naming the setting.

| Field | Meaning |
|---|---|
| `section` | `{ name, desc }`: the card the setting sits in; the options page opens a section, with a header and a line of text, before this setting |
| `defaults` | `{ [priority id] = value }` (a built-in priority's id, its class file's `RegisterPackIDs`): that priority's default instead of `default`. Each value has the type of `default`; a choice's is one of its candidates. |
| `advanced` | `true`: an advanced setting |
| `unit` | The kind of unit the value is in: `"seconds"`, `"percent"`, `"combo_points"`, or a resource whose name the game gives (`"energy"`, `"rage"`, `"mana"`, `"focus"`, `"runic_power"`). Never a translated word: the settings page names it in the player's language (a resource by the game's own name) on its own line of the tooltip ("Entered in seconds.") and in the default ("Default: 60 seconds", a count in the singular at 1: "1 combo point"); the value box shows the number only |
| `item` | An item ID: the item the setting is for (the Healthstone's 5509). The settings page draws the ability's name in the label as that item's icon and name, the way a spell is drawn. |
| `spell` | An ability key of the class or the shared content: the setting's label shows that ability's icon and in-game name (a spell's icon, an item's list label) where the label names it. Text that names a spell, in the label, the description, a card title or a drop-down entry, writes the kit's token `{spell:<id>}` for it (`L["Maintain {spell:99}"]`), and an item `{item:<id>}`: the settings page draws the client's own icon and name, in every language, so no string and no translation types a spell name. A translation keeps each token of its English text (`python3 tools/locales.py --check` fails otherwise) |
| `spells` | A choice's `{ [value] = ability key }`: that value's drop-down entry shows the ability's icon and in-game name (each value must be one of `values`) |

The test harness's own values (a raid boss's maintenance debuffs on) are not part of the registration: the harness sets them on its test profile (`tests/Forever/helpers/harness_settings.lua`, which the loop writes after each boot).

From `src/Hekili_Druid/Druid.lua`: keeping Demoralizing Roar on the target is off in game.

```lua
local roar = {
    type = "toggle",
    name = L["Maintain {spell:99}"], -- the token: the client's icon and name of Demoralizing Roar
    spell = "demoralizing_roar", -- the setting's ability: its icon where the label names it
    desc = L["Keep {spell:99} on the target, as a raid tank does, ..."],
    width = "full",
}
spec:RegisterSetting("maintain_demoralizing_roar", false, roar, "guardian")
```

## String tokens

One resolver serves every Hekili string that names something the client owns. A token is `{kind:argument}` in an already translated string: `{spell:99}` and `{item:5}` become the client's icon and name, in every language. The settings page draws the icon; chat shows the plain name. A token the resolver does not know, or whose argument its kind cannot read, stays as written.

Core resolves with `Hekili:ResolveTokens(text)` (or `Hekili:ResolveTokens(text, "plain")` for names without icons), which returns the text and whether the client is still loading something. A new kind is one call, `Hekili:RegisterToken(kind, fn, plainFn)`: `fn(argument)` returns the markup, nil while the client has not loaded it, or false to leave the token as written; `plainFn` is the same without an icon (without it `fn` serves both). Registering a kind twice raises an error. The locale check (`python3 tools/locales.py --check`) requires a translation to keep every `{kind:argument}` token of its English text.

## Kinds of setting

- Toggle, `type = "toggle"`: true or false. `/hekili set spec <key>` flips the value in force; `on` or `off` sets it.
- Number, `type = "range"` with `min`, `max` and `step`: `/hekili set spec <key> <number>` sets it within its range.
- Choice, `type = "select"`: one of several candidates. `values` maps each candidate key to the name shown, and `sorting` lists their order. The default and each of `defaults` must be candidates, or `RegisterSetting` raises an error. The options page shows a dropdown, and `/hekili set spec <key> <candidate>` sets it.

From `src/Hekili_Warlock/Warlock.lua`, shortened:

```lua
spec:RegisterSetting("assigned_curse", "elements", {
    type = "select",
    name = L["Assigned Curse"],
    desc = L["The curse the wowsims.com priority keeps on the target ..."],
    values = { -- a curse's entry is its token: the page draws the client's own icon and name
        elements = "{spell:440892}",
        recklessness = "{spell:704}",
        weakness = "{spell:702}",
        nocurse = L["No Curse"],
    },
    width = "full",
})
```

## Reading a setting

Every setting's tooltip on the specialization's page ends with a dim line `In APL: settings.<key>`, the text a priority line reads it by; the Potion has it too (`settings.potion`: nil while unset, the string `"default"` once Default is picked from another potion; the drop-down does nothing when the entry it already shows is picked again). The page's Priority and Disable controls have none: they are the specialization's own options, not settings a priority line is written against.

A priority line reads `settings.<key>`. A toggle reads as true or false, a number as the number, and a choice as its candidate key, compared with a quoted string. From the Warlock's generated priorities, shortened:

```simc
actions+=/curse_of_recklessness,if=settings.assigned_curse='recklessness'&...
```

The script language passes a quoted string through as it is, so a candidate key may contain any name.

Class pack code reads the same name in both layers:

- **In the simulation** (a `handler`, a `usable`, a state expression), `settings.<key>` reads the active spec's value under its selected priority.
- **In the belief** (a `now`, a window's evaluator), `settings.<key>` reads a plain copy of the same values.

The core keeps one table of those values (`Hekili.Engine.effective`) and rebuilds it, with the belief's copy, when a setting is changed, the spec or its priority changes, or the profile changes.

## Where a value is saved

Nothing is saved until the player changes a setting; an unset setting reads its default, so a changed default reaches every player who never changed it. A value is saved for the priority it was set under, in `specs[<spec id>].packSettings[<priority id>]`, so each priority of a spec keeps its own. A priority's id never changes: a built-in's is written by hand in its class file (`spec:RegisterPackIDs({ [<name>] = "<class>-<spec>-wowsims" })`, beside the generated `RegisterPack` blocks), a custom one's is made once (`custom-<name as a slug>`, a number added if taken) and saved in the priority (`packs[<name>].id`). A setting the shared content registers on every spec (the Healthstone and Healing Potion thresholds), and every health threshold made with `HealthOption` (the class defensives, such as Divine Shield or Shield Wall), is common to the spec's priorities and saved in `specs[<spec id>].settings`. Copying a priority copies its values to the copy's new id, renaming one changes nothing (the id stays) and deleting one removes them. An imported priority keeps the id it carries unless another priority holds it; one imported over a priority of the same name keeps that priority's values when it carries that priority's id or no id. One imported over a built-in's name gets a custom id; the built-in's values stay under the built-in's id and return with it when it is restored. The saved values migrate in numbered steps (`Hekili.Engine.STORE_STEPS`, the spec's `settingsStore` marker): 1 moves values saved before the store under each priority, 2 moves values saved under a priority's name onto its id. When an update retires a built-in priority, its values go to the priority that replaces it (the spec's default; with none, every remaining priority of the spec), where that priority has none of its own.

A spec's presets ([Presets](Specializations-Reference#presets)) are saved beside those values, in `specs[<spec id>].presets`: `list[<name>] = { settings, packSettings, potion, store }` (the same two layers and the spec's potion choice, only the values set, and the store marker they were saved at) and `selected`, the one the values came from. Every store step runs on each saved preset too, from its own marker, and a retired built-in priority's values go to its successor inside each saved preset as they do in the current values. Copying or deleting a priority acts on the current values only: a copy starts with no values in the saved presets, and a deleted priority's values stay in them unused (its id is never given to another priority). A preset's "changed" mark compares the values with a value equal to its current default counted as unset. A class declares a built-in preset with `spec:RegisterPreset(name, { settings = { [key] = value }, packSettings = { [priority id] = { [key] = value } }, potion = <potion key>, desc = <one line, shown in the Preset tooltip while it is selected> })` (on the class kit: every supported spec, or the spec keys after the table); `name` is English and the class's string table labels it, as a priority's name. Built-in presets are never saved; every spec has the core's **Default** first. A saved preset a newer built-in names (any case) is renamed once to the first free `<name> (n)` at login.

`/hekili set spec <key>` changes the value under the active priority. It takes the exact key, else the one key the text begins; when the text begins several keys, it lists them and changes nothing.

Each spec keeps its own value, and `settings.<key>` always reads the active spec's. A setting that another spec's imported lists read must therefore also be registered on the importing spec; the Druid registers `behind` on Guardian, and `maintain_demoralizing_roar` on Feral, each under a section that names where it comes from.

The wowsims translator turns some of wowsims's switches into settings whose keys start with `wowsims_`; the class file registers each one ([Pack translator rules](Pack-Translator-Rules)).

### Generated settings

A wowsims APL constant a class declares in `tools/wowsims/settings/<class>.lua` (its `var`, the wowsims variable's name) is read by the translated lines as `settings.<key>` ([Pack translator rules](Pack-Translator-Rules), rule 26). `make wowsims-settings` (`tools/wowsims/settings.lua`) writes the class file's registrations between the `-- BEGIN generated settings` and `-- END generated settings` lines, outside the priority blocks: each setting on the specs whose built-in priorities read it (an importing priority reads its source's too), its `default` the value at the spec's pinned wowsims version in the spec's default priority, `defaults` for each other priority whose value differs. The declaration holds the label (`importName`: its label in an import's card, whose title does not say the setting's own card), tooltip, card (`sections`), `spell`, `advanced`, `unit` and range; never the defaults. A choice (rule 27: `values`, `labels`, `spells` and its `shows`, `reads` or `casts` targets) is written as a `select`; its default is the pinned value unless the declaration gives `default`, and a spec that reads a setting only through an imported priority shows it in the declaration's `imports` card for that source (Feral's Bear Form card, Guardian's Cat Form card), after the spec's own cards. Edit the declaration, run `make wowsims-packs`, `make packs` and `make wowsims-settings`; `tests/Forever/settings_generated_spec.lua` checks the block is current, every setting is read, each default is in its range and the text is player text.

## Every class setting

The table below lists every class setting the shipped class packs register, generated from the class files.

<!-- GENERATED:pack-settings -->
<!-- /GENERATED -->

The [Specializations reference](Specializations-Reference) lists the same settings for players, with their descriptions.

## See also

- [Specializations reference](Specializations-Reference)
- [Pack API reference](Pack-API-Reference)
- [APL expression reference](APL-Expression-Reference)
