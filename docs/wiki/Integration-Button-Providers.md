<!--
Purpose: How an action bar addon registers its buttons with Hekili Forever, so the glow and the keybinds follow them.
Type: How-to and reference
Audience: addon authors
Prerequisites: [Integration overview](Integration-Overview).
-->
A **button provider** tells Hekili Forever which action buttons an addon draws and which key presses each one. With a provider registered, the [action bar glow](Action-Bar-Glow) lights the addon's own buttons, and the key Hekili Forever shows on its icons is the key the player really presses. Hekili Forever's own support for Blizzard's bars, the gamepad bars, Bartender4, Dominos and ElvUI is written as providers registered through the same call, so everything on this page is what those use too.

## When to use it

Use a button provider when your addon puts action buttons on the screen, in place of Blizzard's or beside them, and the player presses them with a key. Without a provider, the glow and the keybind text follow Blizzard's buttons, which your addon may hide or cover.

An addon that only reads the recommendations, to draw its own glow or icon, uses a [recommendation listener](Integration-Recommendation-Listeners) instead.

## Example

An addon that swaps its own buttons over Blizzard's eight keyboard bars. The TOC lists `## OptionalDeps: Hekili`, so Hekili Forever's files have run when this file runs:

```lua
-- A file that runs after the addon's buttons exist
local H = Hekili
if not (H and H.IsForever and H.IsForever() and H.RegisterButtonProvider) then return end

H:RegisterButtonProvider("BarSwap", {
    api = 1,
    replaces = { "Blizzard" }, -- these buttons sit on top of Blizzard's keyboard bars
    Scan = function(add)
        for i = 1, 96 do
            local b = _G["BarSwapButton" .. i]
            if b and b.kind and b.id and b:IsShown() then
                add(b, b.kind, b.id, b.bindingKey) -- page omitted: on screen now
            end
        end
    end,
})

local function changed() H:ButtonsChanged() end
for i = 1, 96 do
    local b = _G["BarSwapButton" .. i]
    if b then hooksecurefunc(b, "Refresh", changed) end
end
```

`b.kind` and `b.id` are what the button casts (`"spell"` and a spell ID, `"item"` and an item ID, `"macro"` and a macro, or `"action"` and an action slot), and `b.bindingKey` is the raw key the button is bound to, as `GetBindingKey` returns it.

## Reference

| Name | Kind | Does |
|---|---|---|
| `Hekili.ButtonProviderAPI` | Number | The version of the button provider interface, 1 in this release |
| `Hekili:RegisterButtonProvider(name, impl)` | Function | Registers a provider |
| `Hekili:UnregisterButtonProvider(name)` | Function | Removes the provider registered as `name`; an unknown name is ignored |
| `Hekili:ButtonsChanged()` | Function | Tells Hekili Forever the addon's buttons changed |

### RegisterButtonProvider

| Part | Value |
|---|---|
| `name` | A string that names the provider. Another provider can name it in `replaces`. |
| `impl.api` | Must be `Hekili.ButtonProviderAPI`. |
| `impl.Scan` | `function(add)`, called on every scan; it calls `add` once for each button or key it owns. |
| `impl.priority` | Optional number, 50 by default. A higher priority is scanned first. Blizzard's bars and the gamepad bars are 0, Bartender4, Dominos and ElvUI 50. |
| `impl.replaces` | Optional list of provider names, such as `{ "Blizzard" }`. While this provider is registered, those providers are not scanned. |
| Returns | `true` when the provider is registered, also when the same `impl` already holds `name`. `false` with one notice to the player when `impl.api` is another version or another provider holds `name`. `false` when 16 providers are already registered. |
| Errors | Raises when `name` is not a string, `Scan` is not a function, `priority` is not a number or `replaces` is not a table. |

A scan follows every registration and removal, 0.2 seconds later.

### add

`Scan` is called as `Scan(add)`, and calls `add(button, kind, id, binding, page)` once per entry:

| Argument | Meaning |
|---|---|
| `button` | The frame to glow, or nil for an entry that only gives a key. Anything else that is not a table drops the entry. |
| `kind`, `id` | What the button casts: `"action"` and an action slot number, `"spell"` and a spell ID, `"item"` and an item ID, or `"macro"` and a macro index or name (Hekili Forever uses the macro's spell, else its item). Any other kind, such as a mount, is ignored. |
| `binding` | The raw key, as `GetBindingKey` returns it, such as `SHIFT-1`. Hekili Forever abbreviates it and draws gamepad keys as pictures, like every other key. nil: the entry only glows. `false`: the entry claims its action slot without a key. |
| `page` | The bar page for the class page orders: a Druid's form pages and a Rogue's stealth page. 1 to 10 and 13 to 15 are shown; pages 11 and 12 are in no page order, so a key given there is stored but never shown. nil means 0, "on screen now". |

One entry need not give both a button and a key. Hekili Forever's own Blizzard provider glows each button by the action it holds now, and gives each action slot's key in a separate entry with no button.

### Precedence

- A provider named in another registered provider's `replaces` is not scanned at all: neither its glows nor its keys count.
- An `"action"` entry with a key, or with `false`, claims its slot. A provider of a lower priority that gives a key for a claimed slot is ignored for that key; its glow still counts. Providers of the same priority do not keep each other's keys out, so two bar addons loaded together both count.
- When one ability has keys on several pages, the key on page 0 is shown first, after a key the player typed into the ability's own options and a gamepad key. Then the class's page order applies (for a Druid in Cat Form, page 7 first).

### ButtonsChanged

`Hekili:ButtonsChanged()` asks for a scan. The scan runs 0.2 seconds after the first call; more calls in between cost nothing, so it is safe to call from every button's refresh. Hekili Forever also scans when the player enters the world, learns spells, or changes specialization or talents, and on the action bar and binding events its own providers listen to.

### Load order and errors

- With `## OptionalDeps: Hekili` (or `## Dependencies: Hekili`), the call exists when the addon's own files run. The first scan runs as the player enters the world; a provider registered later is scanned 0.2 seconds after it registers.
- `Scan` runs inside `pcall`. Its first error is passed to the game's error handler; later ones are not shown. The entries it added before the error still count, and the other providers are scanned.

## Gotchas

- **Raw keys.** Pass the key itself (`SHIFT-1`), not text you formatted for your own button: Hekili Forever formats it to match its own settings, such as lower case.
- **Hidden buttons.** A button of a layout that is not shown should not be added, or it glows while it is hidden and its key is offered for an ability the player cannot press there.
- **Which bars you cover.** `replaces = { "Blizzard" }` drops all eight of Blizzard's keyboard bars. The gamepad bars are a separate provider, `Gamepad`, which stays.
- **Taint.** `Scan` runs from Hekili Forever's timer, never from a secure path, and only needs to read your buttons' fields. The glow is drawn by LibCustomGlow under Hekili Forever's own keys, in combat too.
- **Retail Hekili** uses the same `Hekili` global without this call: test `Hekili.IsForever` and `Hekili.RegisterButtonProvider` before use, as the example does.

## See also

- [Action bar glow](Action-Bar-Glow)
- [Integration overview](Integration-Overview)
- [Recommendation listeners](Integration-Recommendation-Listeners)
