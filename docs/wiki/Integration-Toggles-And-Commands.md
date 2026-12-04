<!--
Purpose: How another addon, a WeakAura or a macro reads and changes Hekili Forever's toggles and display mode.
Type: How-to and reference
Audience: addon and WeakAura authors, macro writers
Prerequisites: [Integration overview](Integration-Overview).
-->
The **toggles and commands** are the part of the integration surface that reads and changes Hekili Forever's [toggles](Toggles) and display mode from outside: `Hekili:GetToggleState` reads them, the WeakAuras event `HEKILI_TOGGLE` says when one changed, the public chat commands change them from a macro, and the LibDataBroker data source `Hekili` shows them on a panel bar.

## When to use it

- An addon that needs the state of a toggle, such as whether major cooldowns may be recommended, calls `Hekili:GetToggleState`.
- A WeakAura that follows a toggle listens to `HEKILI_TOGGLE` ([WeakAuras](Integration-WeakAuras#example-follow-a-toggle) has a complete aura).
- A macro or a button that changes a toggle, pauses the displays or switches the priority uses a chat command.
- A display addon for LibDataBroker, such as a panel bar, shows the mode and the toggles from the data source `Hekili`.

An addon never changes a toggle by writing to Hekili Forever's tables.

## Example

An addon that reads the toggle and the mode, in a file of an addon with `## Dependencies: Hekili` in its TOC, from `PLAYER_LOGIN` on:

```lua
if Hekili:GetToggleState("cooldowns") then
    -- major cooldowns may be recommended
end

local mode = Hekili:GetToggleState("mode") -- "automatic", "single", "aoe", "dual" or "reactive"
```

A macro that turns the major cooldowns on, resumes the displays and shows single-target recommendations:

```text
/hekili set cooldowns on
/hekili set pause off
/hekili set mode single
```

## Reference

| Name | Kind | Does |
|---|---|---|
| `Hekili:GetToggleState(name)` | Function | Returns the state of a toggle or the display mode |
| `HEKILI_TOGGLE` | WeakAuras event | Sent when a toggle changes |
| The public chat commands | Commands | Change toggles, the mode, the priority and the profile, also from a macro |
| `Hekili` | LibDataBroker data source name | Shows the mode and toggles on a display addon for LibDataBroker |

### GetToggleState

`Hekili:GetToggleState(name)` returns the state of a toggle. It only reads: an addon changes a toggle with a [chat command](#chat-commands-in-macros), never by writing to Hekili Forever's tables.

| `name` | Returns |
|---|---|
| `mode` | The display mode: `automatic`, `single`, `aoe`, `dual` or `reactive` ([Display modes](Toggles#display-modes)) |
| `pause` | `true` while the displays are paused, else `false` |
| `cooldowns`, `minor_cooldowns`, `defensives`, `interrupts`, `potions`, `movement`, `custom1`, `custom2` | `true` when the toggle is on, `false` when it is off |
| Any other name | nil |

### HEKILI_TOGGLE

`HEKILI_TOGGLE` is a WeakAuras event, so only a WeakAura can receive it; another addon reads `Hekili:GetToggleState` when it needs the state. Its arguments are the toggle's name and its new state, the same value `Hekili:GetToggleState(name)` returns.

| Argument | Meaning |
|---|---|
| 1 | The toggle's name, as in the `GetToggleState` table |
| 2 | Its new state |

It is sent:

- after every change of a toggle that Hekili Forever accepts, from a keybinding, a chat command or macro, the minimap menu or the options. A change that sets the state the toggle already has is sent too. A command that is refused, such as `/hekili set mode` with a word that is not a mode, changes nothing and sends nothing;
- each time the displays are paused or resumed, with the name `pause`. `/hekili set pause on` pauses them and `/hekili set pause off` resumes them; when they already are in that state, it is sent without pausing or resuming again;
- once for each toggle, `pause` included, when Hekili Forever starts and when the profile is switched, copied or reset.

It is sent only when WeakAuras is loaded at that moment. Taking a snapshot does not send it.

### Chat commands in macros

Every public chat command also works in a macro. A macro can change a toggle, pause, the display mode, a specialization setting, the priority or the profile. A toggle or pause changed this way sends `HEKILI_TOGGLE` like any other change:

```text
/hekili set cooldowns on
/hekili set pause off
/hekili set mode single
/hekili priority default
```

[Slash commands](Slash-Commands) lists every command and what it takes; [Toggles](Toggles) has the names `/hekili set` takes.

### The LibDataBroker data source

Hekili Forever registers a LibDataBroker data source named `Hekili`. A display addon for LibDataBroker, such as a panel bar, lists it under that name, shows the display mode and the main toggles as its text, and opens Hekili Forever's menu when it is clicked. Only the name is promised: what the data source holds (its text, icon and click handler) is internal and can change.

### Load order

`Hekili:GetToggleState` can be called after Hekili Forever's saved settings have loaded; from `PLAYER_LOGIN` on it is always safe. `HEKILI_TOGGLE` is sent only when WeakAuras is loaded at that moment.

## Gotchas

- **Read only.** `GetToggleState` never changes anything; change a toggle with a chat command.
- **Same state again.** `HEKILI_TOGGLE` is also sent when a change sets the state the toggle already has, and once for every toggle at start and on a profile change: compare with the state you hold.
- **Refused commands** send nothing, so a typo in a macro shows no event.

## See also

- [Toggles](Toggles): what each toggle does
- [Slash commands](Slash-Commands)
- [WeakAuras](Integration-WeakAuras)
