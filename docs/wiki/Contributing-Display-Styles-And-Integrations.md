<!--
Purpose: How the built-in display styles and integrations are built on the public interface, for contributors.
Type: Reference
Audience: contributors
Prerequisites: [Contributing architecture](Contributing-Architecture).
-->
The **display style and integration interface** is the public way for another addon to draw Hekili Forever's recommendations or react to them, and Hekili Forever's own styles and integrations are built on it. This page is for contributors who change those built-in parts. The interface itself, as an outside author uses it, is on the integration pages: [Display styles](Integration-Display-Styles), [Recommendation listeners](Integration-Recommendation-Listeners), [WeakAuras](Integration-WeakAuras) and [Button providers](Integration-Button-Providers). The full reference is section 7 of [docs/dev/architecture.md](https://github.com/zmsl/hekili/blob/forever/docs/dev/architecture.md).

| Display style interface | |
|---|---|
| Call | `Hekili:RegisterDisplayStyle(name, impl)` ([reference](Integration-Display-Styles#registerdisplaystyle)) |
| Version | `Hekili.DisplayStyleAPI`, 1 as of the current release |
| Built-in styles | Classic (`src/Hekili/UI/Styles/Classic.lua`) and Timeline (`src/Hekili/UI/Styles/Timeline.lua`) |
| Source | `src/Hekili/UI/Styles.lua` |

## The built-in styles

The built-in styles register through the same call as an external one. They follow the rules an external style keeps by convention, and inside Hekili Forever a check enforces the one about reads: a style never reads the simulation (`Hekili.State`, `Hekili.Class` or the engine's internals), only `conf`, `out` and `d.resolved` ([What a style may read](Integration-Display-Styles#what-a-style-may-read)). The button contract that lets the **Modern** layer draw over a style's buttons is described in [The button contract](Integration-Display-Styles#the-button-contract).

## The recommendation record

The records a style draws, and the payload a listener or a WeakAura reads, have the fields listed in [The recommendation record](Integration-Recommendation-Listeners#the-recommendation-record). The output reuses its record tables. `Hekili.DisplayStyleAPI` changes only when the style interface or the record's fields change.

## The WeakAuras bridge

When WeakAuras is loaded, Hekili Forever fires the WeakAuras event `HEKILI_RECOMMENDATION_UPDATE` on every publish of the Primary, AOE, Cooldowns, Defensives and Interrupts displays ([its arguments](Integration-WeakAuras#hekili_recommendation_update)). The bridge listens passively: a display that is hidden is not computed only for WeakAuras. When a display publishes no recommendation, the event still fires, with empty records. The bridge, and the recommendation listeners beside it, are in `src/Hekili/Integrations/Recommendations.lua`; the button providers' registry is `src/Hekili/Integrations/Buttons.lua`, with Hekili Forever's own providers in `src/Hekili/Integrations/Buttons/`.

## See also

- [Reading the displays](Reading-The-Displays)
- [Displays reference](Displays-Reference)
- [Contributing architecture](Contributing-Architecture)
- [Integration overview](Integration-Overview): what another addon may rely on
