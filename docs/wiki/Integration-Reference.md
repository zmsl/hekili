<!--
Purpose: The index of every public function, event and name another addon or a WeakAura can use, with its source and its page.
Type: Reference
Audience: addon and WeakAura authors
Prerequisites: [Integration overview](Integration-Overview).
-->
The **integration reference** lists every function, event and name of Hekili Forever's integration surface, with the file it is in and the page that describes it: its arguments, what it returns, when it runs and an example. The [Integration overview](Integration-Overview) explains what the surface promises and how to detect Hekili Forever. Nothing on this page is generated.

| Name | Kind | Source | Described in |
|---|---|---|---|
| `Hekili:RegisterRecommendationListener` | Function | `src/Hekili/Integrations/Recommendations.lua` | [Recommendation listeners](Integration-Recommendation-Listeners#registerrecommendationlistener) |
| `Hekili:UnregisterRecommendationListener` | Function | `src/Hekili/Integrations/Recommendations.lua` | [Recommendation listeners](Integration-Recommendation-Listeners#unregisterrecommendationlistener) |
| The recommendation record | Table fields | `src/Hekili/Engine/Output.lua` | [Recommendation listeners](Integration-Recommendation-Listeners#the-recommendation-record) |
| The payload | Table | `src/Hekili/Integrations/Recommendations.lua` | [Recommendation listeners](Integration-Recommendation-Listeners#payload) |
| `HEKILI_RECOMMENDATION_UPDATE` | WeakAuras event | `src/Hekili/Integrations/Recommendations.lua` | [WeakAuras](Integration-WeakAuras#hekili_recommendation_update) |
| `Hekili:RegisterButtonProvider` | Function | `src/Hekili/Integrations/Buttons.lua` | [Button providers](Integration-Button-Providers#registerbuttonprovider) |
| `Hekili:UnregisterButtonProvider` | Function | `src/Hekili/Integrations/Buttons.lua` | [Button providers](Integration-Button-Providers#reference) |
| `Hekili:ButtonsChanged` | Function | `src/Hekili/Integrations/Buttons.lua` | [Button providers](Integration-Button-Providers#buttonschanged) |
| `Hekili.ButtonProviderAPI` | Number | `src/Hekili/Integrations/Buttons.lua` | [Button providers](Integration-Button-Providers#reference) |
| `Hekili:RegisterDisplayStyle` | Function | `src/Hekili/UI/Styles.lua` | [Display styles](Integration-Display-Styles#registerdisplaystyle) |
| `Hekili.DisplayStyleAPI` | Number | `src/Hekili/UI/Styles.lua` | [Display styles](Integration-Display-Styles#reference) |
| `Hekili:GetToggleState` | Function | `src/Hekili/Options/Options.lua` | [Toggles and commands](Integration-Toggles-And-Commands#gettogglestate) |
| `HEKILI_TOGGLE` | WeakAuras event | `src/Hekili/Options/Options.lua` | [Toggles and commands](Integration-Toggles-And-Commands#hekili_toggle) |
| The public chat commands | Commands | `src/Hekili/Options/ChatCommands.lua` | [Toggles and commands](Integration-Toggles-And-Commands#chat-commands-in-macros) |
| `Hekili` (LibDataBroker) | Data source name | `src/Hekili/UI/UI.lua` | [Toggles and commands](Integration-Toggles-And-Commands#the-libdatabroker-data-source) |
| `Hekili:RegisterSnapshotListener` | Function | `src/Hekili/Engine/Snapshot.lua` | [Snapshot listeners](Integration-Snapshot-Listeners#registersnapshotlistener) |
| `Hekili:UnregisterSnapshotListener` | Function | `src/Hekili/Engine/Snapshot.lua` | [Snapshot listeners](Integration-Snapshot-Listeners#unregistersnapshotlistener) |
| `Hekili.IsForever` | Function | `src/Hekili/Hekili.lua` | [Integration overview](Integration-Overview#detecting-hekili-forever) |
| `Hekili.Version` | String | `src/Hekili/Hekili.lua` | [Integration overview](Integration-Overview#detecting-hekili-forever) |
