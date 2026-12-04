<!--
Purpose: How another addon follows each update of the recommendations: the listener, its payload and the recommendation record.
Type: How-to and reference
Audience: addon authors
Prerequisites: [Integration overview](Integration-Overview).
-->
A **recommendation listener** is a function another addon registers so that Hekili Forever calls it after every update of the `Primary`, `AOE`, `Cooldowns`, `Defensives` and `Interrupts` displays, with that display's recommendations. It is the way for an addon that is not a WeakAura to follow the recommendations, without drawing a display. Hekili Forever's own [action bar glow](Action-Bar-Glow) follows the `Primary` display through the same call.

## When to use it

Use a recommendation listener when your addon reacts to what Hekili Forever recommends: it glows its own buttons, plays a sound, or shows the next ability in its own frame.

- An addon that draws a whole display in its own way, in place of Hekili Forever's icons, registers a [display style](Integration-Display-Styles) instead.
- A WeakAura uses the [WeakAuras event](Integration-WeakAuras), which carries the same payload.
- An addon that draws action buttons, and wants Hekili Forever's glow and keybinds to follow them, registers a [button provider](Integration-Button-Providers).

## Example

Two examples, each in an addon with `## Dependencies: Hekili` in its TOC.

An addon that keeps the name of the next ability of the `Primary` display:

```lua
local nextAbility

local function OnRecommendation(display, payload)
    if display == "Primary" then
        nextAbility = payload[1].actionName -- nil when the display has no recommendation
    end
end

Hekili:RegisterRecommendationListener(OnRecommendation)
```

An addon that draws its own glow on its own buttons, following the `Primary` display also while the player hides it. `MyBars.ButtonFor(actionID)` stands for the addon's own lookup of the button that casts an ability, and the glow is drawn with LibCustomGlow, which the addon embeds:

```lua
local LCG = LibStub("LibCustomGlow-1.0")
local lit -- the button glowing now

local function OnPrimary(display, payload)
    if display ~= "Primary" then return end -- only needed for the fallback below
    local actionID = payload[1].actionID
    local button = actionID and MyBars.ButtonFor(actionID)
    if button == lit then return end
    if lit then LCG.PixelGlow_Stop(lit) end
    if button then LCG.PixelGlow_Start(button) end
    lit = button
end

if not Hekili:RegisterRecommendationListener(OnPrimary, "Primary") then
    -- 8 listeners with a display are registered already: follow every display that is worked out (shown, or followed by a display listener)
    Hekili:RegisterRecommendationListener(OnPrimary)
end
```

## Reference

| Name | Kind | Does |
|---|---|---|
| `Hekili:RegisterRecommendationListener(fn, display)` | Function | Registers a listener, for every display or for one |
| `Hekili:UnregisterRecommendationListener(fn)` | Function | Removes a listener |

### RegisterRecommendationListener

`Hekili:RegisterRecommendationListener(fn, display)` adds `fn` to the functions called after every update of the `Primary`, `AOE`, `Cooldowns`, `Defensives` and `Interrupts` displays.

| Part | Value |
|---|---|
| `fn` | A function. Anything else raises an error. |
| `display` | Optional: one of the five display names. `fn` then hears only that display, and Hekili Forever keeps working it out while the player hides it. Any other value raises an error. |
| Returns | `true` when `fn` is registered, also when it already was; `false` when 16 listeners are already registered, or when `display` is given and 8 listeners with a display are already registered (the action bar glow, while it is on, is one of them); the player then sees one notice per session naming the display |
| Registering the same `fn` again | Has no effect with the same `display`; with another `display` (or none), `fn` follows that one from then on |
| Called | After every update of each of the five displays (or of `display`), in the order the listeners were registered |

The listener is called as `fn(display, payload)`:

| Argument | Meaning |
|---|---|
| `display` | The display's name, such as `Primary` |
| `payload` | The display's recommendations: the same table as the payload of the [WeakAuras event](Integration-WeakAuras#hekili_recommendation_update), described [below](#payload) |

- A display is updated only while it is worked out: while it is shown, or while a listener registered for that display (such as the action bar glow) follows it. In combat that is several times a second. A hidden display that no such listener follows sends nothing, so check `display` and expect long gaps.
- When the display has no recommendation, the listener is still called, with every entry of the payload empty.
- The listener runs inside `pcall`. Its first error is passed to the game's error handler, so it shows like any other Lua error; its later errors are not shown. The listener stays registered and the other listeners and Hekili Forever's displays keep running.

### UnregisterRecommendationListener

`Hekili:UnregisterRecommendationListener(fn)` removes a listener added with `Hekili:RegisterRecommendationListener`. It returns nothing. A function that is not registered is ignored. A listener may unregister itself or another listener while it runs; the listeners after it are still called for that update.

```lua
Hekili:UnregisterRecommendationListener(OnRecommendation)
```

### Payload

The payload, the same for a listener and for the [WeakAuras event](Integration-WeakAuras#hekili_recommendation_update):

- `payload[i]` is a copy of recommendation `i`, with the fields of a [recommendation record](#the-recommendation-record). It has 12 entries; those past the display's last recommendation are empty tables, so `payload[i].actionID` is nil there.
- The payload's own fields read recommendation 1, so `payload.actionName` is `payload[1].actionName`.
- When the display has no recommendation, the event is still sent and the listeners are still called, with every entry empty.
- The copy is shallow. The tables inside a recommendation, such as `resources` and `alts`, are Hekili Forever's own and change on the next update. The payload and its entries are also the same tables on every update of a display. Copy the values you keep, and never change the payload.

### The recommendation record

Each recommendation of a display is one record, with these fields. A [display style](Integration-Display-Styles) reads the records themselves; a listener and a WeakAura read copies of them in the payload.

| Field | Meaning |
|---|---|
| `actionName` | The ability's key |
| `actionID` | The ability's spell ID, or a negative number for an item |
| `texture` | Its icon |
| `caption`, `indicator` | The line's caption, and an indicator such as `cycle` for a target swap |
| `focus` | The line's focus tier, or nil ([APL line options](APL-Line-Options#focus)) |
| `label`, `iconOverride` | The line's label and icon override, while their conditions hold |
| `keybind` | The key bound to the ability |
| `offGCD` | The ability is off the global cooldown |
| `time`, `exact_time` | When the recommendation is due: seconds from now, and the game time |
| `delay`, `since`, `wait` | Timing details of the wait before it |
| `resource_type`, `cost` | The resource the ability spends, and how much |
| `resources` | The estimated amount of each resource at that time |
| `busy` | Seconds the ability keeps the player busy: its GCD, or its cast when longer |
| `pack`, `list`, `action`, `script` | The priority, list and entry that chose it |
| `alts` | Up to two alternative picks, filled only when a style asks for `needs.alts` |

The numbers are worked out by Hekili Forever's simulation, so they are plain Lua numbers ([Hidden values](Integration-Overview#hidden-values)). The output reuses its record tables. Copy what you need to keep; never hold a reference to a record past the call.

### Load order

`Hekili:RegisterRecommendationListener` can be called any time after Hekili Forever's files have loaded, including from the dependent addon's own files. The listener is called from the next update on.

## Gotchas

- **Hidden displays.** Without `display`, a listener hears only the displays that are worked out: the ones the player shows, and a hidden one that a listener registered for it (such as the action bar glow) follows. With `display`, the display is worked out while it is hidden too.
- **The cost.** A listener registered with `display` costs the player's computer the work of that display while it is hidden. Register for the one display you need, and unregister when your addon stops using it.
- **The limit of 8.** Only 8 listeners with a display can be registered, and the action bar glow takes one while it is on. Check the return value, as the glow example does.
- **Keep it short.** The listener runs inside Hekili Forever's update: copy the values it needs and do the work elsewhere.
- **Copies.** The payload is reused on every update; keep values, not the tables.
- **Retail Hekili** has a global function, `Hekili_GetRecommendedAbility`, which Hekili Forever does not have: follow the recommendations with a listener.

## See also

- [Integration overview](Integration-Overview): what another addon may rely on
- [WeakAuras](Integration-WeakAuras): the same payload in a WeakAura
- [Action bar glow](Action-Bar-Glow)
