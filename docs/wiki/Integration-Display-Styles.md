<!--
Purpose: How another addon draws a display's recommendations in its own way: RegisterDisplayStyle, its members and what a style may read.
Type: How-to and reference
Audience: addon authors
Prerequisites: [Integration overview](Integration-Overview).
-->
A **display style** is the code that draws one display's recommendations. Each display names one style, so the `Primary` display can use Timeline while the `Cooldowns` display stays Classic. Hekili Forever's own Classic and Timeline styles are registered through the same call another addon uses, `Hekili:RegisterDisplayStyle`, and the player chooses a registered style in the **Style** dropdown of the display's **Icons** tab ([Setting up displays](Setting-Up-Displays#choose-the-style)).

## When to use it

Use a display style when your addon replaces how a display looks: its icons, their layout and what is drawn on them. Hekili Forever still decides when the display shows, its transparency and its position.

- An addon that only reacts to the recommendations, in its own frame or on its own buttons, uses a [recommendation listener](Integration-Recommendation-Listeners).
- An action bar addon whose buttons should glow uses a [button provider](Integration-Button-Providers).

## Example

A style that draws the first recommendation as one large icon with its keybind, in an addon with `## Dependencies: Hekili` in its TOC:

```lua
local function Build(d, conf)
    if not d.BigIconTexture then
        d.BigIconTexture = d:CreateTexture(nil, "ARTWORK")
        d.BigIconTexture:SetAllPoints(d)
        d.BigIconKey = d:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
        d.BigIconKey:SetPoint("TOPRIGHT", d, "TOPRIGHT", -2, -2)
        d.BigIconButtons = {} -- no buttons: the Modern layer draws nothing over this style
    end
    d:SetSize(conf.bigicon.size, conf.bigicon.size) -- a style sizes the display's frame
    return d.BigIconButtons -- the same table on every rebuild
end

local function Draw(d, conf, out, status)
    if out.count > 0 then
        local rec = out.recs[1]
        d.BigIconTexture:SetTexture(rec.texture)
        d.BigIconKey:SetText(rec.keybind or "")
        d.BigIconTexture:Show() -- Clear hid them; Build is not run again after a hide
        d.BigIconKey:Show()
    else
        d.BigIconTexture:Hide()
        d.BigIconKey:Hide()
    end
end

local function Clear(d)
    d.BigIconTexture:Hide()
    d.BigIconKey:Hide()
end

local function Nothing() end

Hekili:RegisterDisplayStyle("bigicon", {
    api = 1,
    label = "Big Icon",
    defaults = { size = 64 },
    Build = Build,
    Draw = Draw,
    Clear = Clear,
    Tick = Nothing,
    OnGameEvent = Nothing,
    UpdateKeybindings = Nothing, -- Draw writes the key on the next publish
    Perimeter = Nothing, -- no mover backdrop
    Options = Nothing, -- no Style tab
})
```

The player then chooses "Big Icon" as the display's style. The style's settings are kept per display under its name, so `conf.bigicon.size` is 64 until something changes it.

## Reference

| Name | Kind | Does |
|---|---|---|
| `Hekili:RegisterDisplayStyle(name, impl)` | Function | Registers a style |
| `Hekili.DisplayStyleAPI` | Number | The version of the style interface and of the recommendation record, 1 in this release |
| Source | | `src/Hekili/UI/Styles.lua` |

### RegisterDisplayStyle

`Hekili:RegisterDisplayStyle(name, impl)` returns `true` when the style is registered. It returns `false`, with one notice to the player, when `impl.api` is not the current `Hekili.DisplayStyleAPI`, or when `name` is already a core display setting or options tab, such as `style`, `enabled` or `numIcons`. It raises an error when a required member is missing or of the wrong type.

| Member | Required | Called | Does |
|---|---|---|---|
| `api` | Yes | At registration | The interface version the style was written for |
| `label` | Yes | Options | The name in the style dropdown |
| `defaults` | No | At registration | The template of the style's settings, kept per display in `displays[id].<name>` |
| `needs` | No | Subscribing | `{ alts = true }` asks the engine for alternative picks on records 1 and 2, which costs extra simulation |
| `NeedsFor(id, conf)` | No | Subscribing | Answers `needs` per display, in place of the `needs` table |
| `Build(d, conf)` | Yes | Every UI rebuild | Creates or reuses its frames, sizes the display's frame `d`; returns the button list |
| `Draw(d, conf, out, status)` | Yes | On a publish, and on a 0.25 s pulse | Draws the records |
| `Tick(d, conf, out, now, elapsed)` | Yes | Every frame, before `Draw` | Timers, flashes, range |
| `OnGameEvent(d, conf, event, ...)` | Yes | Every display event | Reacts to game events |
| `Clear(d)` | Yes | A style switch, and whenever the display hides | Hides everything the style shows |
| `Perimeter(d)` | Yes | Moving the displays | The left, right, top and bottom frames of the mover backdrop, or nil |
| `UpdateKeybindings(d)` | Yes | Keybinding changes | Redraws keybind text |
| `Options(id, conf)` | Yes | Building the options | The style's option tabs, as new tables on each call; nil adds no **Style** tab |

### What a style may read

- `conf`, the display's settings, with the style's own under `conf[name]`. A style never reads another style's settings.
- `out`, the display's published output: `out.count`, `out.version` and the records `out.recs[1]` to `out.recs[out.count]`, each with the fields of a [recommendation record](Integration-Recommendation-Listeners#the-recommendation-record).
- `d.resolved[i]`, the range, usability, desaturation, glow and target count already worked out for record `i`. Read them there instead of asking the game again.

A style never reads the simulation (`Hekili.State`, `Hekili.Class` or the engine's internals). Inside Hekili Forever a check enforces this; an external style keeps it by convention.

### The button contract

A style can set optional fields on its buttons so that the display's **Modern** layer can draw over them: `b.recIndex` (the record the button draws, 0 for none), `b.isFocus`, `b.Cooldown` (the button's cooldown frame), `b.round` (a round icon) and `b.timersHidden`. A style that sets none of them draws as before and gets no overlays. `Build` returns the same button table on every rebuild, because the Modern layer keys its overlays by that table.

### Load order

`Hekili:RegisterDisplayStyle` can be called any time after Hekili Forever's files have loaded, including from the dependent addon's own files. A registration made after Hekili Forever has loaded still reaches every display: its defaults are added, the options are rebuilt on their next opening, and a display whose profile names the style binds it on the next rebuild.

## Gotchas

- **No allocation.** `Draw` and `Tick` allocate nothing after the first publish: they run several times a second in combat.
- **Show again.** `Clear` leaves none of the style's frames shown. `Build` is not run again after `Clear` when the display only hid, so `Draw` must show again what `Clear` hid.
- **Copies.** The output reuses its record tables. Copy what you need to keep; never hold a reference to a record past the call.
- **Version.** `Hekili.DisplayStyleAPI` changes only when the style interface or the record's fields change; a style written for another version is refused.
- **Retail Hekili** uses the same `Hekili` global without this call: test `Hekili.IsForever` before use ([Detecting Hekili Forever](Integration-Overview#detecting-hekili-forever)).

## See also

- [Contributing display styles and integrations](Contributing-Display-Styles-And-Integrations): how the built-in styles are built
- [Displays reference](Displays-Reference): the Classic and Timeline styles' own options
- [Reading the displays](Reading-The-Displays)
