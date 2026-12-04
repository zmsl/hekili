<!--
Purpose: Show Hekili Forever's recommendations and toggles in a WeakAura: the two WeakAuras events, with a complete icon.
Type: How-to and reference
Audience: WeakAura authors
Prerequisites: [Integration overview](Integration-Overview).
-->
Hekili Forever sends two **WeakAuras events**: `HEKILI_RECOMMENDATION_UPDATE` after every update of a display's recommendations, and `HEKILI_TOGGLE` when a toggle changes. A WeakAura with a custom trigger receives them. This page builds a WeakAura icon that shows the first recommendation of the `Primary` display, with its keybind, and a WeakAura that follows a toggle. It is for players who want Hekili Forever's next ability inside their own WeakAuras layout.

<!-- UNVERIFIED: the option names, the trigger's calling convention and the next-frame run were checked against WeakAuras2's source (main at 5499776, 2026-11-16), not tried in game on the Forever client. -->

## When to use it

Use these events in a WeakAura. They are sent through WeakAuras, so only a WeakAura can receive them: another addon follows the recommendations with a [recommendation listener](Integration-Recommendation-Listeners) and reads the toggles with [`Hekili:GetToggleState`](Integration-Toggles-And-Commands#gettogglestate).

## Example: the next recommendation

### Before you start

- WeakAuras is installed and enabled.
- The `Primary` display is shown. A hidden display is not updated, so it sends no event, unless a recommendation listener registered for that display (such as the action bar glow) keeps it worked out.

### Steps

1. Type `/wa`, click "New Aura" and choose "Icon".
2. On the "Trigger" tab, set "Type" to "Custom" and "Event Type" to "Trigger State Updater (Advanced)". Leave "Check On..." at "Event(s)".
3. In "Event(s)", enter `HEKILI_RECOMMENDATION_UPDATE`.
4. Paste this into "Custom Trigger":

   ```lua
   function(allstates, event, display, actionID, indicator, _, payload)
       if event ~= "HEKILI_RECOMMENDATION_UPDATE" or display ~= "Primary" then
           return false
       end
       local rec = payload[1]
       local state = allstates[""]
       if not rec.actionID then
           -- the display has no recommendation: hide the icon
           if state and state.show then
               state.show = false
               state.changed = true
               return true
           end
           return false
       end
       if not state then
           state = {}
           allstates[""] = state
       end
       -- copy the values: the payload's tables change on the next update
       state.show = true
       state.changed = true
       state.icon = rec.texture
       state.name = rec.actionName
       state.keybind = rec.keybind
       state.wait = rec.time
       return true
   end
   ```

5. In "Custom Variables", enter `{ keybind = "string", wait = "number" }`, so that the aura's conditions can test the two extra values.
6. On the "Display" tab, click "Add Text" and set the new text to `%keybind` to show the key bound to the ability. The icon itself shows `state.icon` without any setting.

WeakAuras calls the trigger as `function(allstates, event, ...)`, with the event's own arguments after its name. It also calls it with other events, such as `OPTIONS` while the aura is edited, which is why the function returns `false` for any other event. WeakAuras runs the trigger on the frame after Hekili Forever sends the event, so the payload then holds the display's latest recommendations.

`rec.time` is the number of seconds from the update until the recommendation is due, 0 when it is ready. `rec.keybind` is the same key text Hekili Forever's own display shows. The other fields a recommendation carries are listed in [the recommendation record](Integration-Recommendation-Listeners#the-recommendation-record).

### Check that it worked

Target an enemy and enter combat. The WeakAura's icon matches the first icon of the `Primary` display and changes with it. When the display has nothing to recommend, the icon hides.

## Example: follow a toggle

A WeakAura that shows while the major cooldowns toggle is on:

1. Type `/wa`, click "New Aura" and choose "Icon".
2. On the "Trigger" tab, set "Type" to "Custom" and "Event Type" to "Status". Leave "Check On..." at "Event(s)".
3. In "Event(s)", enter `HEKILI_TOGGLE`.
4. Paste this into "Custom Trigger":

   ```lua
   function(event, name, value)
       return Hekili ~= nil and Hekili:GetToggleState("cooldowns") == true
   end
   ```

WeakAuras runs the trigger again on each `HEKILI_TOGGLE`, and it reads the state itself, so it is also right when the aura loads. The names `GetToggleState` takes are in [GetToggleState](Integration-Toggles-And-Commands#gettogglestate). Press the major cooldowns toggle's keybinding, or type `/hekili set cooldowns off`: the icon hides, and shows again when the toggle is back on.

## Reference

| Name | Kind | Sent |
|---|---|---|
| `HEKILI_RECOMMENDATION_UPDATE` | WeakAuras event | After every update of a display's recommendations |
| `HEKILI_TOGGLE` | WeakAuras event | When a toggle or the display mode changes ([HEKILI_TOGGLE](Integration-Toggles-And-Commands#hekili_toggle)) |

### HEKILI_RECOMMENDATION_UPDATE

`HEKILI_RECOMMENDATION_UPDATE` is sent when WeakAuras is loaded as the player enters the world, after every update of the `Primary`, `AOE`, `Cooldowns`, `Defensives` and `Interrupts` displays. In combat a shown display updates several times a second. A hidden display is not updated, so it sends nothing, unless a recommendation listener registered for that display (such as the action bar glow) keeps it worked out: then it updates as if shown.

| Argument | Meaning |
|---|---|
| 1 | The display's name, such as `Primary` |
| 2 | The first recommendation's `actionID`: the ability's spell ID, or a negative number for an item. nil when the display has no recommendation. |
| 3 | The first recommendation's `indicator`, such as `cycle` for a target swap, or nil |
| 4 | Always nil |
| 5 | The payload: a table of the display's recommendations, the same as a recommendation listener's ([Payload](Integration-Recommendation-Listeners#payload)) |

When the display has no recommendation, the event is still sent, with every entry of the payload empty. WeakAuras runs a trigger on the frame after the event is sent, so the payload it sees holds the display's latest recommendations then.

Example, a WeakAuras custom trigger with "Event Type" set to "Status" and `HEKILI_RECOMMENDATION_UPDATE` in "Event(s)", true while the `Primary` display has a recommendation. WeakAuras calls it with the event's name first, then the event's arguments:

```lua
function(event, display, actionID, indicator, _, payload)
    -- a Status trigger runs again on the other displays' events: keep the Primary answer between them
    if event == "HEKILI_RECOMMENDATION_UPDATE" and display == "Primary" then
        aura_env.hasRecommendation = actionID ~= nil
    end
    return aura_env.hasRecommendation == true
end
```

### Load order

Both events are sent only when WeakAuras is loaded: `HEKILI_RECOMMENDATION_UPDATE` when it was loaded as the player entered the world, `HEKILI_TOGGLE` when it is loaded at that moment.

## Gotchas

- **Hidden displays.** A display the player hides is not worked out only for WeakAuras, so it sends nothing, unless a recommendation listener registered for that display (such as the action bar glow) keeps it worked out.
- **Every display's events.** The trigger hears the updates of all five displays: test the display's name, as both examples do.
- **Copies.** The payload's tables change on the next update: copy the values into the state, as the trigger above does.

## See also

- [Recommendation listeners](Integration-Recommendation-Listeners): the payload and the recommendation record
- [Toggles and commands](Integration-Toggles-And-Commands): `HEKILI_TOGGLE` and the toggle names
- [Setting up displays](Setting-Up-Displays): how to show or hide a display
