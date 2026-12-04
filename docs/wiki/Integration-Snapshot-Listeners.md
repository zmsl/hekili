<!--
Purpose: How another addon adds its own lines to Hekili Forever's snapshots.
Type: How-to and reference
Audience: addon authors
Prerequisites: [Integration overview](Integration-Overview).
-->
A **snapshot listener** is a function another addon registers so that Hekili Forever calls it each time a snapshot is taken: with `/hekili snapshot`, its keybinding, or by pausing the displays. A snapshot is the report the **Snapshots** tab shows ([Reading a snapshot](Reading-A-Snapshot)). The listener can add its own text to that report.

## When to use it

Use a snapshot listener when your addon changes what Hekili Forever recommends or what the player sees, so that a snapshot sent with a bug report also shows your addon's state. The listener's part is the text it returns.

## Example

An addon that adds its own state to every snapshot, in a file of an addon with `## Dependencies: Hekili` in its TOC:

```lua
local function AddMyState(index, record, isAuto)
    return "MyAddon: tracking " .. tostring(MyAddonDB and MyAddonDB.tracking)
end

Hekili:RegisterSnapshotListener(AddMyState)
```

The text appears in each record of the snapshot, under a `## External` heading.

## Reference

| Name | Kind | Does |
|---|---|---|
| `Hekili:RegisterSnapshotListener(fn)` | Function | Registers a listener |
| `Hekili:UnregisterSnapshotListener(fn)` | Function | Removes a listener |

### RegisterSnapshotListener

`Hekili:RegisterSnapshotListener(fn)` adds `fn` to the functions called each time a snapshot is taken.

| Part | Value |
|---|---|
| `fn` | A function. Anything else raises an error. |
| Returns | Nothing |
| Registering the same `fn` again | Has no effect |
| Called | Once per snapshot, after the snapshot's records are stored, in the order the listeners were registered |

The listener is called as `fn(index, record, isAuto)`:

| Argument | Meaning |
|---|---|
| `index` | The position of the snapshot's first record in `Hekili.Snapshots`. The snapshot has one record per display; the others follow it, up to `#Hekili.Snapshots`. |
| `record` | That first record. `record.log` is its text, the report the Snapshots tab shows. |
| `isAuto` | `false` for a snapshot taken by the player |

- A string the listener returns is added to the text of every record of the snapshot, under a `## External` heading. Each listener's text is cut at 4000 characters.
- The listener runs inside `pcall`. When it raises an error, the snapshot is kept and the error message is added under `## External` in place of its text.
- A snapshot that stores no record calls no listener.

### UnregisterSnapshotListener

`Hekili:UnregisterSnapshotListener(fn)` removes a listener added with `Hekili:RegisterSnapshotListener`. It returns nothing. A function that is not registered is ignored.

```lua
Hekili:UnregisterSnapshotListener(AddMyState)
```

### Load order

`Hekili:RegisterSnapshotListener` can be called any time after Hekili Forever's files have loaded.

## Gotchas

- **4000 characters.** A longer text is cut; put the most useful lines first.
- **Errors are kept.** A listener that raises does not lose the snapshot, but its error message takes the place of its text.
- **No records, no call.** A snapshot that stores no record does not call the listener.

## See also

- [Reading a snapshot](Reading-A-Snapshot)
- [Reporting a problem](Reporting-A-Problem)
