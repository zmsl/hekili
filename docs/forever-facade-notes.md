# Forever facade notes

Status (2026-10-15, after the shared-content pass): 176 names in `tools/api_inventory.txt`: 123 passthrough, 26 hybrid, 27 virtual (counts from the facade's own summary).

Working notes for Phase 2 (the VirtualGameAPI-1.0 skeleton) and the hand-off to Phases 1 and 3b.

## Inventory

Every game API name a loaded Hekili file reads, with its Forever status. `tools/api_inventory.txt` is
the machine-readable copy; `tools/list_api_reads.sh` regenerates the candidate list.

Sources: Forever presence from `wow_api_search` (flavor `forever`), with Forever FrameXML for names the API docs do
not list (undocumented C globals, FrameXML Lua, deprecation shims). Secrecy tags: [W PRn] probe session W,
[W §4] its secrecy model, [SU] the swing/usable probe, "gate spike" the 2026-10 gate spike. "unprobed" means present
on Forever with no measured secrecy; such reads pass through (a secret result would reach Hekili only in combat, Phase 1
work). Deprecation shims exist only when the CVar `loadDeprecationFallbacks` is on; the library's `missing` fallback
covers them being nil, and Phase 3b ports them to `C_SpellBook.IsSpellKnown` and `C_ActionBar.*`.

| Name | Forever | Secrecy | Status | Stub returns | Hekili call sites |
|---|---|---|---|---|---|
| `AuraUtil.FindAura` | present (FrameXML Lua) | wraps secret aura data [W §4] | stub | `nil` | Utils.lua |
| `AuraUtil.ForEachAura` | present (FrameXML Lua) | wraps secret aura data [W §4] | stub | no-op, returns nothing | Hekili.lua, Events.lua |
| `AuraUtil.UnpackAuraData` | present (FrameXML Lua) | pure Lua unpack of a table | passthrough | — | Hekili.lua, Utils.lua, State.lua |
| `C_AddOns.GetAddOnMetadata` | present | unprobed | passthrough | — | Hekili.lua |
| `C_AddOns.IsAddOnLoaded` | present | unprobed | passthrough | — | Events.lua, Targets.lua |
| `C_AddOns.LoadAddOn` | present | unprobed | passthrough | — | Targets.lua |
| `C_ClassColor.GetClassColor` | present | unprobed | passthrough | — | Options/Options.lua |
| `C_ClassTalents.GetActiveConfigID` | present | unprobed | passthrough | — | Options/DevTools.lua |
| `C_ClassTalents.GetHeroTalentSpecsForClassSpec` | present | unprobed | passthrough | — | Options/DevTools.lua |
| `C_Item.GetDetailedItemLevelInfo` | present | plain [W PR13] | passthrough | — | Events.lua |
| `C_Item.GetItemCooldown` | present | plain [W PR13] | passthrough | — | State.lua, Classes.lua, UI.lua |
| `C_Item.GetItemCount` | present | plain [W PR13] | passthrough | — | State.lua, Classes.lua |
| `C_Item.GetItemGem` | present | plain [W PR13] | passthrough | — | Events.lua |
| `C_Item.GetItemInfo` | present | plain [W PR13] | passthrough | — | Utils.lua, Events.lua, Classes.lua |
| `C_Item.GetItemInfoInstant` | present | plain [W PR13] | passthrough | — | UI.lua |
| `C_Item.GetItemSpell` | present | plain [W PR13] | passthrough | — | State.lua, Events.lua, Classes.lua |
| `C_Item.IsCurrentItem` | present | plain [W PR13] | passthrough | — | UI.lua |
| `C_Item.IsEquippedItem` | present | plain [W PR13] | passthrough | — | Events.lua |
| `C_Item.IsUsableItem` | present | plain [W PR13] | passthrough | — | State.lua, Events.lua, Classes.lua, UI.lua |
| `C_LossOfControl.GetActiveLossOfControlData` | present | plain [W PR18] | passthrough | — | State.lua, Classes.lua |
| `C_LossOfControl.GetActiveLossOfControlDataCount` | present | plain [W PR18] | passthrough | — | State.lua, Classes.lua |
| `C_PetBattles.IsInBattle` | undocumented C global | unprobed | passthrough | — | UI.lua |
| `C_PlayerInfo.IsPlayerInTimerunningHeroicWorldTier` | present | unprobed | passthrough | — | Targets.lua |
| `C_PvP.IsWarModeDesired` | present | unprobed | passthrough | — | Targets.lua |
| `C_SpecializationInfo.GetSpecialization` | present | plain [W PR15] | passthrough | — | Constants.lua, State.lua, Events.lua, Classes.lua, Options/DevTools.lua, Options/Options.lua, UI.lua |
| `C_SpecializationInfo.GetSpecializationInfo` | present | plain [W PR15] | passthrough | — | Constants.lua, Events.lua, Classes.lua, Options/DevTools.lua, Options/Options.lua, UI.lua |
| `C_SpecializationInfo.GetTalentInfo` | present | unprobed | passthrough | — | Events.lua |
| `C_Spell.GetSpellCastCount` | present | flagged `SecretWhenCooldownsRestricted`; unprobed | stub | `0` | State.lua, Options/DevTools.lua |
| `C_Spell.GetSpellCharges` | present | times secret in combat [W §4 cooldowns] | stub | shared table `{ currentCharges = 1, maxCharges = 1, cooldownStartTime = 0, cooldownDuration = 0, chargeModRate = 1 }` | State.lua, Options/DevTools.lua |
| `C_Spell.GetSpellCooldown` | present | times secret in combat, flags plain [W PR4, PR11] | stub | shared table `{ startTime = 0, duration = 0, isEnabled = true, modRate = 1, isActive = false, isOnGCD = false }` | State.lua, Events.lua, Options/DevTools.lua, UI.lua |
| `C_Spell.GetSpellDescription` | present | unprobed | passthrough | — | Classes.lua, Options/DevTools.lua, Options/Options.lua |
| `C_Spell.GetSpellInfo` | present | unprobed | passthrough | — | Utils.lua, Classes.lua, Options/DevTools.lua |
| `C_Spell.GetSpellLossOfControlCooldown` | absent (fallback shim only) | n/a | stub | `nil` | State.lua |
| `C_Spell.GetSpellPowerCost` | present | plain [W §4] | passthrough | — | Options/DevTools.lua |
| `C_Spell.GetSpellTexture` | present | unprobed | passthrough | — | State.lua, Classes.lua, UI.lua |
| `C_Spell.IsCurrentSpell` | present | plain [W PR1] | passthrough | — | UI.lua |
| `C_Spell.IsSpellDataCached` | present | unprobed | passthrough | — | Events.lua |
| `C_Spell.IsSpellHarmful` | present | unprobed | passthrough | — | Options/DevTools.lua |
| `C_Spell.IsSpellHelpful` | present | unprobed | passthrough | — | Options/DevTools.lua |
| `C_Spell.IsSpellPassive` | present | unprobed | passthrough | — | Options/DevTools.lua |
| `C_Spell.IsSpellUsable` | present | plain [W PR14; SU] | passthrough | — | State.lua, UI.lua |
| `C_Spell.RequestLoadSpellData` | present | unprobed | passthrough | — | Events.lua |
| `C_SpellActivationOverlay.IsSpellOverlayed` | present | plain [W PR11] | passthrough | — | Options/DevTools.lua, UI.lua |
| `C_SpellBook.FindSpellBookSlotForSpell` | present | unprobed | passthrough | — | Utils.lua |
| `C_SpellBook.GetNumSpellBookSkillLines` | present | unprobed | passthrough | — | Options/DevTools.lua |
| `C_SpellBook.GetSpellBookItemInfo` | present | unprobed | passthrough | — | Utils.lua, Options/DevTools.lua |
| `C_SpellBook.GetSpellBookSkillLineInfo` | present | unprobed | passthrough | — | Options/DevTools.lua |
| `C_SpellBook.IsSpellInSpellBook` | present | unprobed | passthrough | — | State.lua, Options/DevTools.lua |
| `C_SpellBook.IsSpellKnown` | present | unprobed | passthrough | — | State.lua |
| `C_Texture.GetAtlasInfo` | present | unprobed | passthrough | — | Utils.lua |
| `C_TooltipInfo.GetInventoryItem` | present | unprobed | passthrough | — | Utils.lua |
| `C_TooltipInfo.GetItemByID` | present | unprobed | passthrough | — | Utils.lua |
| `C_TooltipInfo.GetSpellByID` | present | unprobed | passthrough | — | Utils.lua |
| `C_Traits.GetConfigInfo` | present | plain, walk identical in combat [W PR5] | passthrough | — | Options/DevTools.lua |
| `C_Traits.GetDefinitionInfo` | present | plain, walk identical in combat [W PR5] | passthrough | — | Options/DevTools.lua |
| `C_Traits.GetEntryInfo` | present | plain, walk identical in combat [W PR5] | passthrough | — | Options/DevTools.lua |
| `C_Traits.GetNodeCost` | present | plain, walk identical in combat [W PR5] | passthrough | — | Options/DevTools.lua |
| `C_Traits.GetNodeInfo` | present | plain, walk identical in combat [W PR5] | passthrough | — | Options/DevTools.lua |
| `C_Traits.GetSubTreeInfo` | present | plain, walk identical in combat [W PR5] | passthrough | — | Options/DevTools.lua |
| `C_Traits.GetTreeCurrencyInfo` | present | plain, walk identical in combat [W PR5] | passthrough | — | Options/DevTools.lua |
| `C_Traits.GetTreeNodes` | present | plain, walk identical in combat [W PR5] | passthrough | — | Options/DevTools.lua |
| `C_UnitAuras.GetAuraDataByAuraInstanceID` | present | secret in combat; errors when tainted [W §4] | stub | `nil` | Events.lua |
| `C_UnitAuras.GetAuraSlots` | present | secret in combat [W §4] | stub | `nil` (no continuation token, no slots) | State.lua |
| `C_UnitAuras.GetBuffDataByIndex` | present | secret in combat; errors when tainted [W §4] | stub | `nil` | Hekili.lua, Utils.lua, State.lua |
| `C_UnitAuras.GetDebuffDataByIndex` | present | secret in combat; errors when tainted [W §4] | stub | `nil` | Hekili.lua, Utils.lua, State.lua |
| `C_UnitAuras.GetPlayerAuraBySpellID` | present | secret in combat; errors when tainted [W §4] | stub | `nil` | Utils.lua, State.lua, Events.lua, Options/DevTools.lua |
| `C_VideoOptions.GetCurrentGameWindowSize` | present | unprobed | passthrough | — | Options/Options.lua, UI.lua |
| `CombatLogGetCurrentEventInfo` | absent (shim targets `C_CombatLog.GetCurrentEventInfo`, absent) | n/a; registering CLEU is forbidden | stub | `nil` | Events.lua, Options/DevTools.lua |
| `GetActionInfo` | undocumented C global | plain [W PR10] | passthrough | — | Events.lua, Targets.lua |
| `GetBindingKey` | undocumented C global | plain [W PR10] | passthrough | — | Events.lua, Options/Options.lua |
| `GetBonusBarOffset` | undocumented C global | plain [W PR10] | passthrough | — | Events.lua |
| `GetBuildInfo` | present | unprobed | passthrough | — | Hekili.lua, Options/DevTools.lua |
| `GetCVar` | present (FrameXML Lua) | unprobed | passthrough | — | Targets.lua, Options/Options.lua |
| `GetClassInfo` | undocumented C global | unprobed | passthrough | — | Constants.lua |
| `GetCombatRating` | present | secret in combat [W PR2, PR4] | stub | `0` (every return) | State.lua |
| `GetCombatRatingBonus` | present | secret in combat [W PR2, PR4] | stub | `0` (every return) | State.lua |
| `GetCritChance` | present | secret in combat [W PR2, PR4] | stub | `0` (every return) | State.lua |
| `GetCursorInfo` | present | unprobed | passthrough | — | MultilineEditor.lua |
| `GetFrameCPUUsage` | present | unprobed | passthrough | — | Core.lua |
| `GetFramerate` | present | unprobed | passthrough | — | Hekili.lua, Options/Options.lua, UI.lua |
| `GetHaste` | present | secret in combat [W PR2, PR4] | stub | `0` (every return) | Targets.lua |
| `GetInstanceInfo` | present | unprobed | passthrough | — | State.lua, Events.lua |
| `GetInventoryItemID` | undocumented C global | plain [W PR13] | passthrough | — | State.lua, Events.lua |
| `GetItemGem` | absent | n/a | stub | `nil` | State.lua |
| `GetItemInfo` | absent | n/a | stub | `nil` | State.lua |
| `GetMacroItem` | present | unprobed; plain by the secrecy rule [W action bar glow] | passthrough | — | BarGlow.lua |
| `GetMacroSpell` | present | unprobed; plain by the secrecy rule [W action bar glow] | passthrough | — | BarGlow.lua |
| `GetManaRegen` | present | secret in combat [W PR16] | stub | `0, 0` | State.lua |
| `GetMasteryEffect` | present | secret in combat [W PR2, PR4] | stub | `0` (every return) | State.lua |
| `GetMeleeHaste` | present | secret in combat [W PR2, PR4] | stub | `0` (every return) | State.lua |
| `GetNetStats` | present | unprobed | passthrough | — | State.lua |
| `GetNumClasses` | undocumented C global | unprobed | passthrough | — | Constants.lua |
| `GetNumGroupMembers` | undocumented C global | unprobed | passthrough | — | Utils.lua, State.lua, Targets.lua |
| `GetNumSubgroupMembers` | undocumented C global | unprobed | passthrough | — | Utils.lua |
| `GetPowerRegenForPowerType` | present | secret in combat [W PR16] | stub | `0, 0` | State.lua |
| `GetRangedCritChance` | present | secret in combat [W PR2, PR4] | stub | `0` (every return) | State.lua |
| `GetRealmName` | present | unprobed | passthrough | — | Options/Options.lua |
| `GetShapeshiftForm` | undocumented C global | plain [W §4 (stance)] | passthrough | — | State.lua |
| `GetShapeshiftFormInfo` | undocumented C global | plain [W PR10] | passthrough | — | State.lua |
| `GetSpecializationInfoByID` | undocumented C global | unprobed | passthrough | — | Classes.lua, Options/Options.lua |
| `GetSpellBaseCooldown` | absent | n/a | stub | `nil` | Options/DevTools.lua |
| `GetSpellBonusDamage` | present | secret in combat [W PR2, PR4] | stub | `0` (every return) | State.lua |
| `GetSpellCritChance` | present | secret in combat [W PR2, PR4] | stub | `0` (every return) | State.lua |
| `GetSpellLink` | absent | n/a | stub | `nil` | State.lua |
| `GetStablePetInfo` | undocumented C global | unprobed | passthrough | — | State.lua |
| `GetTalentInfoByID` | absent | dead on Forever [W PR5] | stub | `nil` | Events.lua |
| `GetTime` | present | plain [W] | passthrough | — | Hekili.lua, Utils.lua, State.lua, Events.lua, Classes.lua, Targets.lua, Options/DevTools.lua, UI.lua, Core.lua |
| `GetTotemInfo` | present | secret in combat [W PR12] | stub | `false, "", 0, 0, 0` | State.lua |
| `GetUnitSpeed` | present | secret in combat [W PR14] | stub | `0, 0, 0, 0` | State.lua, Targets.lua |
| `HasOverrideActionBar` | deprecation shim (`loadDeprecationFallbacks`) | unprobed | passthrough | — | UI.lua |
| `HasVehicleActionBar` | deprecation shim (`loadDeprecationFallbacks`) | unprobed | passthrough | — | UI.lua |
| `InCombatLockdown` | present (documented global) | plain [W §3; lags at PLAYER_REGEN_DISABLED] | passthrough | — | State.lua, Events.lua, Classes.lua, Targets.lua, Options/DevTools.lua, Options/ChatCommands.lua, Options/Options.lua, UI.lua, Core.lua |
| `IsActionInRange` | deprecation shim (`loadDeprecationFallbacks`) | plain [W PR7] | passthrough | — | Targets.lua |
| `IsHarmfulSpell` | absent | n/a | stub | `false` | Options/DevTools.lua |
| `IsHelpfulSpell` | absent | n/a | stub | `false` | Options/DevTools.lua |
| `IsInGroup` | undocumented C global | unprobed | passthrough | — | Utils.lua, Events.lua |
| `IsInInstance` | present | unprobed | passthrough | — | Targets.lua, UI.lua |
| `IsInJailersTower` | present | unprobed | passthrough | — | State.lua |
| `IsInRaid` | undocumented C global | unprobed | passthrough | — | Utils.lua, State.lua, Targets.lua |
| `IsMounted` | present | unprobed | passthrough | — | State.lua, UI.lua |
| `IsPassiveSpell` | absent | n/a | stub | `false` | Options/DevTools.lua |
| `IsPlayerSpell` | deprecation shim (`loadDeprecationFallbacks`) | unprobed | passthrough | — | State.lua, Events.lua, Options/DevTools.lua |
| `IsResting` | present | unprobed | passthrough | — | Events.lua |
| `IsSpellKnown` | deprecation shim (`loadDeprecationFallbacks`) | unprobed | passthrough | — | State.lua |
| `IsSpellKnownOrOverridesKnown` | deprecation shim (`loadDeprecationFallbacks`) | unprobed | passthrough | — | State.lua |
| `IsUsableSpell` | absent | n/a | stub | `false` | State.lua |
| `SecureCmdOptionParse` | undocumented C global | unprobed | passthrough | — | Events.lua |
| `SpellIsSelfBuff` | deprecation shim (`loadDeprecationFallbacks`) | unprobed | passthrough | — | Events.lua |
| `UnitAffectingCombat` | present | plain in combat [W PR14; gate spike] | passthrough | — | Targets.lua |
| `UnitArmor` | present | secret in combat [W PR2, PR4] | stub | `0` (every return) | State.lua |
| `UnitAttackPower` | present | secret in combat [W PR2, PR4] | stub | `0` (every return) | State.lua |
| `UnitAttackSpeed` | present | secret in combat [SU PR2] | stub | `2, nil` (keeps `UnitAttackSpeed("player") > 0` at load true) | State.lua, Events.lua, Classes.lua |
| `UnitAura` | absent | n/a | stub | `nil` | State.lua |
| `UnitAuraBySlot` | absent | n/a | stub | `nil` | State.lua |
| `UnitCanAssist` | present | unprobed | passthrough | — | State.lua |
| `UnitCanAttack` | present | plain in combat [W PR14; gate spike] | passthrough | — | State.lua, Classes.lua, Targets.lua, Options/DevTools.lua, UI.lua |
| `UnitCastingInfo` | present | player plain [W PR9]; target flagged secret [W PR8] | stub | the real call when `unit == "player"`, else `nil` | State.lua, Events.lua, Classes.lua, UI.lua |
| `UnitChannelInfo` | present | player plain [W PR9]; target flagged secret [W PR8] | stub | the real call when `unit == "player"`, else `nil` | State.lua, Events.lua, Classes.lua, UI.lua |
| `UnitClass` | present | plain in combat [W PR14; gate spike] | passthrough | — | Events.lua, Options/DevTools.lua, Options/Options.lua, UI.lua |
| `UnitClassBase` | present | plain in combat [W PR14; gate spike] | passthrough | — | State.lua, Classes.lua, Targets.lua, Options/DevTools.lua |
| `UnitClassification` | present | plain in combat [W PR14; gate spike] | passthrough | — | State.lua |
| `UnitCreatureType` | present | plain in combat [W PR14; gate spike] | passthrough | — | State.lua |
| `UnitDamage` | present | secret in combat [W PR2, PR4] | stub | `0` (every return) | State.lua |
| `UnitEffectiveLevel` | present | unprobed | passthrough | — | State.lua, Options/Options.lua |
| `UnitExists` | present | plain in combat [W PR14; gate spike] | passthrough | — | State.lua, Events.lua, Targets.lua, UI.lua |
| `UnitFactionGroup` | present | unprobed | passthrough | — | State.lua |
| `UnitGUID` | present | plain in combat [W PR14; gate spike] | passthrough | — | State.lua, Events.lua, Classes.lua, Targets.lua |
| `UnitGetTotalAbsorbs` | present | target secret always [W PR14]; player unprobed | stub | `0` | State.lua, Classes.lua, Targets.lua |
| `UnitHasVehicleUI` | present | unprobed | passthrough | — | UI.lua |
| `UnitHealth` | present | target secret always [W PR14]; player unprobed | stub | `0` | Utils.lua, State.lua, Targets.lua |
| `UnitHealthMax` | present | target secret always [W PR14]; player unprobed | stub | `0` | Utils.lua, State.lua, Targets.lua |
| `UnitInParty` | present | unprobed | passthrough | — | State.lua, Events.lua, Targets.lua |
| `UnitInRaid` | present | unprobed | passthrough | — | State.lua, Events.lua, Targets.lua |
| `UnitInRange` | present | secret always [W PR7] | stub | `false, true` | State.lua |
| `UnitInVehicle` | present | unprobed | passthrough | — | State.lua |
| `UnitIsConnected` | present | unprobed | passthrough | — | State.lua |
| `UnitIsDead` | present | plain in combat [W PR14; gate spike] | passthrough | — | State.lua, Targets.lua, UI.lua |
| `UnitIsDeadOrGhost` | present | unprobed | passthrough | — | State.lua |
| `UnitIsFriend` | present | plain in combat [W PR14; gate spike] | passthrough | — | State.lua, Targets.lua |
| `UnitIsPVP` | present | unprobed | passthrough | — | Targets.lua |
| `UnitIsPlayer` | present | plain in combat [W PR14; gate spike] | passthrough | — | State.lua, Events.lua, Targets.lua |
| `UnitIsTrivial` | present | unprobed | passthrough | — | Targets.lua |
| `UnitIsUnit` | present | plain in combat [W PR14; gate spike] | passthrough | — | Utils.lua, State.lua, Targets.lua, Options/DevTools.lua |
| `UnitLevel` | present | plain in combat [W PR14; gate spike] | passthrough | — | State.lua, Events.lua, Targets.lua, Options/Options.lua |
| `UnitName` | present | plain in combat [W PR14; gate spike] | passthrough | — | Utils.lua, State.lua, Events.lua, Targets.lua, Options/Options.lua |
| `UnitOnTaxi` | present | unprobed | passthrough | — | UI.lua |
| `UnitPartialPower` | present | secret always [W PR16] | stub | `0` | State.lua |
| `UnitPhaseReason` | present | unprobed | hybrid (secret: nothing, T1) | — | Targets.lua |
| `UnitPower` | present | secret always [W PR16] | stub | `0` | State.lua, Events.lua |
| `UnitPowerMax` | present | plain (100 for rage) [W PR16] | passthrough | — | State.lua, Options/DevTools.lua |
| `UnitPowerType` | present | plain [W PR16] | passthrough | — | State.lua |
| `UnitRace` | present | unprobed | passthrough | — | State.lua |
| `UnitSex` | present | unprobed | passthrough | — | Constants.lua |
| `UnitSpellHaste` | present | secret in combat [W PR2, PR4] | stub | `0` (every return) | State.lua, Options/DevTools.lua |
| `UnitStat` | present | secret in combat [W PR2, PR4] | stub | `0` (every return) | State.lua |
| `UnitThreatSituation` | present | plain in combat [W PR14; gate spike] | passthrough | — | State.lua |
| `UnitTokenFromGUID` | present | unprobed | passthrough | — | Targets.lua |
| `UnitWeaponAttackPower` | present | secret in combat [W PR2, PR4] | stub | `0` (every return) | State.lua |

## Sweep 2026-10-16

Supersedes the "unprobed" tags in the inventory above for the 72 passthrough reads (the facade's PASSTHROUGH table now
carries the sweep tags).

- Method: the ForeverProbe `/vsprobe sweep` command called every read tagged "unprobed" once out of combat and once in
  combat at a dummy (Undead Warrior, Forever 1.60.1), recording per return value secret / plain type / nil.
- Verdict: 71 called (`C_AddOns.LoadAddOn` skipped as state-changing, assumed plain), none returned a secret in either
  run, and oc = ic apart from argument-dependent answers (`UnitFactionGroup`, `UnitSex`, `UnitTokenFromGUID` on a
  creature target). `GetStablePetInfo` is missing on Forever.
- Caveat: table returns (`GetClassColor`, `C_Spell.GetSpellInfo`, `GetSpellBookItemInfo`, `GetSpellBookSkillLineInfo`,
  `GetAtlasInfo`, the three `C_TooltipInfo` reads, `GetCurrentGameWindowSize`) were checked as tables only; their
  fields are unverified.
- `UnitHealthMax("target")` is secret out of combat and in combat (`C_Secrets.ShouldUnitHealthMaxBeSecret("target")`
  = true): the max is secret always on other units, so the target-health design's plain-max branch (§2.3b) is closed.

## Secrecy zone (bodies unchanged in Phase 2; Phase 3b revisits them)

Line ranges are as of the post-cleanup sweep (Task 20).

| Code | Where | What it reads through the facade |
|---|---|---|
| cooldown metatable | `State.lua` 2905-3119 (`GetUnpackedSpellCooldown`, `mt_default_cooldown`) | `C_Spell.GetSpellCooldown`, `GetSpellCharges`, `GetSpellLossOfControlCooldown` |
| `ScrapeUnitAuras` | `State.lua` 5353-5567 (`function state.ScrapeUnitAuras`); slot reader `StoreMatchingAuras` 5281-5350 | `C_UnitAuras.Get{Buff,Debuff}DataByIndex`, `UnitAuraBySlot`, `UnitIsUnit` |
| `state.reset` | `State.lua` 6178-6476 (`function state.reset`) | `UnitPower`, `UnitPowerMax`, `GetManaRegen`, `GetPowerRegenForPowerType`, `UnitHealth`, `UnitHealthMax`, `UnitAttackSpeed`, `GetTotemInfo`, `UnitCastingInfo` |
| `UNIT_POWER_FREQUENT` handler | `Events.lua` 1174-1211 | `UnitPower` |
| `UNIT_AURA` handler | `Events.lua` 1254-1324 | `AuraUtil.ForEachAura`, `C_UnitAuras.GetAuraDataByAuraInstanceID` |
| combat-log handler | `Events.lua` 1460-1767 (`CLEU_HANDLER` and its registration on 1767) | `CombatLogGetCurrentEventInfo`, `UnitAttackSpeed` |
| target counting | `Targets.lua` 395-667 (`ns.getNumberTargets`) | `UnitHealth`, `UnitGUID`, `GetUnitSpeed`, `GetHaste` |
| time to die | `Targets.lua` (`GetTTD`, `GetTimeToPct`, `GetGreatestTTD`; architecture §3) | `UnitExists`, `UnitCanAttack` (a secret answer is unknown), `UnitHealth`, `UnitHealthMax` (the belief's target health); the estimate itself is the time-to-die library's. Every other unit's time is unknown: the GUID tracker, never fed, was removed (L1703) |
| UI cooldown arithmetic | `UI.lua` 1107-1663 (`d:OnUpdate`) and 1693-1740 (`d:RefreshCooldowns`) | `C_Spell.GetSpellCooldown`, `UnitCastingInfo`, `UnitChannelInfo` |
| spec detection | `Classes.lua` 3077-3362 (`Hekili:SpecializationChanged`) | `C_SpecializationInfo.*` |

## Stub call sites that would throw or misbehave (for Phase 3b; not patched here)

Every stub site in the retained files that throws or yields a wrong value. Sites that read a stub and stay correct
(nil-guarded, `or` defaults) are left out.

| Stub | Call site | Effect |
|---|---|---|
| `CombatLogGetCurrentEventInfo` -> nil | `Events.lua` 1767 `CLEU_HANDLER( event, CombatLogGetCurrentEventInfo() )` | **throws** in combat if the event ever fires: every argument is nil, the out-of-combat early return (1494) is skipped, and `bit.band( destFlags, ... )` (1510) gets nil. Registering CLEU itself is forbidden on Forever; removing or diverting the registration is the real fix |
| `CombatLogGetCurrentEventInfo` -> nil | `Options/DevTools.lua` 458 `SkeletonCLEU( CombatLogGetCurrentEventInfo() )` | safe: `sourceName` nil returns at 339 |
| `GetTalentInfoByID` -> nil | `Events.lua` 431-435, `ns.updateTalents`: `name` nil falls back to `IsPlayerSpell( v )` where `v` is a `RegisterTalents` entry (a table) | probably **throws** (`IsPlayerSpell` given a table); unverified on the client. Either way talents come out wrong until the `C_Traits` walk replaces this loop |
| `UnitAttackSpeed` -> `2, nil` | `State.lua` 192 and 6356, `Events.lua` 816 and 1695, `Classes.lua` 3357 | wrong value: main-hand speed is a constant 2.0, so swing projections (`swings.mh_*`) are fiction. `oh_speed` nil is guarded at State.lua 195/5132/6358 and Events.lua 1688/1690 |
| `UnitAttackSpeed` -> `2, nil` | `State.lua` 2310 `stat.weapon_speed` | wrong value: 2.0 / 0 |
| `GetPowerRegenForPowerType` -> `0, 0` | `State.lua` 6310 in `state.reset`, feeding `forecastResources` | wrong value: `active or 0.001` keeps the 0 (0 is truthy), so regen is 0, every resource forecast is flat, and `time_to_x` returns 3600 or the next modeled slice (`State.lua` 3391 divides by 0 to `inf` but the comparison that follows still picks `after.t`). Assassination's timeout `energy.max / max( 0.001, regen )` (1192) becomes 100000 s, bounded by the 30-iteration cap |
| `GetManaRegen` -> `0, 0` | `State.lua` 6303 | wrong value: mana never regenerates in the forecast |
| `UnitPower` -> 0 | `State.lua` 6290 `res.actual`; `Events.lua` 1174-1208 | wrong value: every resource reads 0, so nothing with a cost is ever recommended. The single largest behavioural gap |
| `C_UnitAuras.GetAuraSlots` -> nil | `State.lua` 456 `state.UnitAuraSlots` | no retained consumer; spec code calling `UnitAuraSlots` would get no slots |
| `GetTotemInfo` -> `false, "", 0, 0, 0` | `State.lua` 2389 (totem pets), 4093 (`mt_default_totem.expires`), 4128-4149 (`mt_totem` fire/earth/water/air), 6261 (`summonPet` from totems) | wrong value: `spellID` and `modRate` are nil (`class.abilities[ nil ]` reads nil, no throw), every totem and totem-backed pet is down |
| `UnitCastingInfo` / `UnitChannelInfo` ("target") -> nil | `Classes.lua` 1646 and 1677, the `casting` aura generator for `unit == "target"` | wrong value: `debuff.casting` is never up on the target, so interrupt recommendations never fire. Player casts pass through |
| `UnitHealth` / `UnitHealthMax` -> 0 | `Targets.lua` 434 and 511 enemy scan `UnitHealth( unit ) > 1` | wrong value: every nameplate is filtered out unless it is a training dummy, so `active_enemies` stays at 1 |
| `UnitHealth` / `UnitHealthMax` -> 0 | `State.lua` 2860-2866 `mt_target_health` | wrong value: `target.health.pct` is 100 (the `t.max ~= 0` guard), so execute-phase conditions never pass |
| `UnitHealth( "target" )` -> the TargetHealth belief x 100 | `State.lua` 2860-2866 `mt_target_health` | follows VirtualState's target health (Families/TargetHealth.lua): the hidden-value library's band, its middle, clipped by a health gate's usable answer of the same drain, never under 2% on a live target, 0 at a death. With no band: a pin at a health gate, then a plain WOUND slope, 100 until a pin |
| `C_UnitAuras.GetDebuffDataByIndex( "nameplateN", i )` -> the debuffs the belief holds on that plate's mob | none yet (`target_if`); by aura (`AuraUtil.FindAura`) `Targets.lua`'s enemy exclusions, none of which is a debuff; the `/hekili skeleton` listener (`Options/DevTools.lua`, a developer tool: `UNIT_AURA` of every unit) sees them too | the held debuffs: ours, and any tracked one read out of combat, another player's too (the aura walk has no PLAYER filter; `sourceUnit` says "player" for all, as on the target). From the target slots' memory (Families/Auras.lua `VS.AuraAt`, Sources/Target.lua `I.PlateSlot`), the one `Facade.DebuffCount` counts: by GUID in the open world, by the plate's stable ID under Map; the target's own plate answers as the target. `nil` is the client's "none", so also a mob never targeted, and under Map one whose plate went (gaps CX). A dead mob has none: by the registry's death, under Map by a plain true `UnitIsDead` on its plate; while that answer is secret they stand until the plate goes. A plate's buffs: `nil` |
| `UnitHealth( "player" )` -> the player health belief x the maximum | `State.lua` `state.health` (`health.pct`, `health.current`, `health.deficit`) | the plain value whenever the client answers one (Sources/Player.lua's poll 1.5; on live it answers secret out of combat too, so the plain path is idle); while the answer is secret the hidden-value library's band, its middle (Families/Player.lua), full with no band, never the last plain read from before the pull. The same deviation as an unknown time to die (3600 s, unwarned): with no band a defensive `health.pct<50` never fires on an unknown, a `health.pct>50` gate passes, and neither is warned at load; wowsims's `currentHealthPercent` maps to `health.pct` with it |
| `UnitHealth` / `UnitHealthMax` -> 0 | `State.lua` 1866-1893 `group_health`, `at_risk`; 2562 pet `health_pct`; `Utils.lua` 416-462 | wrong value: `0 / 0` NaN percentages, every `<` test false |
| `UnitHealth` -> 0 | `State.lua` 2424, 2556 pet alive checks `UnitHealth( "pet" ) > 0` | wrong value: the pet always reads dead |
| `UnitHealth` -> 0 | `State.lua` 6351-6352 `state.health` | wrong value: player health 0 of max 1 |
| `IsUsableSpell` -> false | `State.lua` 6966 `usable` check for a numeric `usable` | wrong value: such abilities are never usable (port to `C_Spell.IsSpellUsable`) |
| `GetUnitSpeed` -> 0 | `State.lua` 1861, 2793; `Targets.lua` 492, 558, 622, 642 | wrong value: nothing is ever moving |
| `UnitInRange` -> `false, true` | `State.lua` 1850 | wrong value: no group member is in range |
| `C_Spell.GetSpellCooldown`, `GetSpellCharges`, `GetSpellLossOfControlCooldown` | `State.lua` 2905-3011 | wrong value only: every spell is off cooldown with 1/1 charges; the loss-of-control nil is guarded |
| stat stubs (`UnitStat`, `GetCombatRating*`, `GetMasteryEffect`, crit, haste, `UnitDamage`, `UnitArmor`, attack power) | `State.lua` 2236-2356, `Targets.lua` 816 | wrong value: 0 everywhere; haste 0 gives a factor of 1, so no division by zero |

## Edits no facade absorbs (feasibility doc C.5)

- GCD spell 61304 -> 29515: `Classes.lua` 2469 (`id = 61304`), `UI.lua` 1493 and 1694, `Events.lua` 1675.
- The GCD by kind (core edit E10, `State.lua` `mt_gcd`, `execute`): stock gives every spell-kind press made with
  energy as the power type 1.0 s; E10 drops that clause from `execute` only, so such a press (a form or a spell cast
  from an energy form) keeps 1.5 s x haste as the DB2 says (checkpoint G1), and a 1 s ability declares
  `gcd = "totem"` as before. `max`/`duration` (no ability context: `gcd.max` in cycle and time-to expressions) keep
  the stock clause, the typical 1 s GCD in energy. VirtualState's belief prices each GCD by the same kinds
  (`Families/Casts.lua`, `I.GcdLen`; GCD kinds design §1.2). Revert: restore the one `if` line.
- The enemy-scan health comparison: `Targets.lua` 434 and 511.
- TTD: the target's comes from the time-to-die library (architecture §3); the GUID tracker has no source of health deltas, so no other enemy has one.
- Spec identity (pseudo-spec 1491): `Classes.lua` 3077-3362 `SpecializationChanged`. `NewSpecialization` now takes
  identity from the `ns.Specializations[ 1491 ].forever` row (Task 11b); what remains:
  - `Classes.lua` 3135-3138: Forever returns id `0` (truthy) for spec slots 2 and 3, so the loop does not break and
    `specs` holds `0` several times; `all` is merged repeatedly and its hooks (`reset_precast`, 3242) run 2-3 times per
    reset. Wrong cost, no error (the hook is idempotent). Fix: `if not id or id == 0 then break end`.
  - `Classes.lua` 3148-3164: `role` and `primaryStat` from `GetSpecializationInfo( 1 )` are unprobed on Forever; if nil,
    `state.role.healer` and `state.spec.primaryStat = "intellect"` are set for a Warrior. Wrong data, no error.
- Talents: replace `ns.updateTalents` (`Events.lua` 423) with a `C_Traits` walk (`Options/DevTools.lua` already walks the tree).
- CLEU: `ns.RegisterEvent` now skips the frame registration for `COMBAT_LOG_EVENT_UNFILTERED` (the handler stays
  registered at `Events.lua` 1767); Phase 3b supplies the virtual combat log to it. `Options/DevTools.lua` 1156 still
  registers it on its own listener frame.
- Version gates: `Hekili.lua` 18-56 (`IsDragonflight`, `IsTWW`, `IsMidnight` and `ns.PTR` are false on build 16001;
  `BuiltFor = 110200`) and `Core.lua` 205 (`BuiltFor > CurrentBuild` reports Hekili as built for a newer client).
- Division-by-zero audit: the NaN and `inf` sites in the table above.
- Load-time nils: the stubs above cover reads; globals the facade does not list stay a Phase 3b audit.

## Periodic auras

- A periodic aura's ticks land in full, the one at its expiry too (Bloodrage: 10 ticks of 1 rage over 10 s). VirtualState's `auraGain` counts through the expiry; Hekili's forecast keeps its own `expires < e.next` (the 2026-10-16 core edit E6 is reverted).
- Out-of-combat decay is stepped and front-loaded (`docs/superpowers/specs/2026-10-16-stepped-decay-design.md`): a class's meta table declares `decay` (per second) and `decayInterval` (seconds, a function). The quantum `decay x decayInterval` is lost at once when the decay starts (combat end, the last tick aura's expiry, a rise above rest) and at the start of each interval after it; a tick and a quantum at the same instant resolve tick first (Bloodrage, then Battle Shout, out of combat: the bar ends the buff at 10 - 1.25 = 8.75, shown 9). Without `decayInterval` a decay stays continuous.
- The sim: the spec loader (`Engine/Schema/Spec.lua`) generates a regen-model entry `__decay` (`value` -quantum every `decayInterval`) whose beats are the belief's (`VS.DecayAnchor`), or start at a tick aura's expiry while one is up in the sim; `stop` in combat only, because Hekili's forecast removes a stopped entry for the rest of the forecast.
- The five-second rule in the sim (central fix 12): a resource with an `fsr` meta forecasts its continuous regen at the casting rate (`active_regen`, the mp5 part) until the window's end and at the not-casting rate (`inactive_regen`, both parts) after it, in combat and out. The window's end (`fsr_until`) comes from the belief at reset (`VS.FsrUntil`, our own last spend + `VS.FSR`) and moves at each spend the sim queues (State.lua `resourceChange`). The facade's `GetManaRegen` / `GetPowerRegenForPowerType` models answer the client's pair (not casting, casting) without the window, as the plain out-of-combat read does. A resource without an `fsr` keeps Hekili's rule (the casting rate in combat, the not-casting one out of it). Regen arrives in ticks (wowsims/forever: mana and energy every 0.1 s): every pool has a `tick_rate` (reset's default 0.1; a pack may set its own on the resource's state, 0 for continuous), and `TimeToResource` pads every ticked pool as Hekili padded energy and focus (the next tick after the slice, then the continuous time), late by at most one tick whatever the unknown phase.
- Hekili's forecast counted aura-gated regen entries twice (2026-10-16, Warrior out of combat with Bloodrage up: rage forecast climbed ~2/s): once as tick events and again inside `regen_combined`, its continuous rate. Core edit E7 (`forecastResources`) uses plain `r.regen`, so those entries count through their events only; `regen_combined` itself is unchanged.
- The forecast window (core edit E9, Core.lua `defaultMax` and State.lua's forecast `timeout`) is one global option, `Hekili.DB.profile.performance.forecastWindow` (default 15 s), under Options > Performance > Forecast; not a per-spec setting.

## Premises (each MEASURED or UNMEASURED)

Every timing or secrecy premise the belief, the sim, the loop world and the wowsims replay rest on. A MEASURED one
names its source; an UNMEASURED one names the capture that settles it (the checkpoint ids are `docs/dev/layout.md`'s
core checkpoints). When a capture comes back, world, forecast and belief are made to agree with it in one change.

| Premise | Status | Where it is used | Capture |
| --- | --- | --- | --- |
| Rage is gained at the swing (PLAYER_SWING), not with the wound ~0.47 s later (R1) | MEASURED (user, 2026-10-20: "Rage is gained on swing, not on combat log entry") | belief `owe`, `VS.SwingPending`, loop world, replay | done. Beside it the no-jitter rule (below, "Swing rage") |
| A refund for a dodged, parried or missed ability comes at the cast's finish (success), not at the avoid report | MEASURED (user, 2026-10-20: "Refunds happen at the time of the spell cast finish") | belief `I.Refund` (dated at the cast), loop world | done |
| The swing-to-wound lag: main hand median 474 ms, off hand 703 ms | MEASURED (`/vslog` fixtures, `tests/Game/harness/fixtures/`) | observer defaults, replay `M.LAND` | done |
| The client's usability answers show a rage gain about ORACLE_MIN (0.1 s) after it (G7) | UNMEASURED | `Events/Rows.lua` `L.ORACLE_MIN`, the swing-credit oracle, the engine's 0.1 s rage hold (ruled tolerance) | G7: one `/vslog` on an open-world mob with UNIT_POWER_FREQUENT "RAGE", PLAYER_SWING, the target's UNIT_COMBAT, SPELL_UPDATE_USABLE and `IsSpellUsable(Mortal Strike)` polled per frame, until a crit lands with rage 5-25 under 30 |
| The avoid arrives within our cast's landing window (one pending cast; OWN_FRAME) | UNMEASURED (refund attribution 14/14 in the harness) | `Events/Rows.lua` avoid pairing | O1: Sunder Armor / Rend on a mob with `/vslog`: cast success -> DODGE ms |
| The refund is 80% of the cost (wowsims `MissRefund`) | UNMEASURED | `refundOnAvoid` metas and abilities | O2: rage before and after a dodged Sunder Armor (out of combat reads plain) |
| UNIT_POWER_FREQUENT fires for mana while UnitPower is secret (a tick-phase source for a secret pool) | UNMEASURED | mana's one-tick padding (`tick_rate` 0.1, phase unknown; GAP AB) | M1: `/vslog` a mana user in combat: UNIT_POWER_FREQUENT "MANA" rows and their spacing |
| The mana tick phase (0.1 s ticks, wowsims's `manaTickDuration`) | UNMEASURED | `TimeToResource` pads one tick; the exact "last tick" rule was tried and rejected (one side lost regen) | M1 (same capture: round up to the observed tick instead of a whole tick) |
| Mana is secret in combat and out | MEASURED on the Druid (gate spike, 2026-10-11); per class unprobed | the mana belief | P7, S10, H7 (per class) |
| The player's own health is secret in combat and out | MEASURED (owner read on live, n=1: one character, nothing forced, `health S power S` out of combat) | `Families/Player.lua`: plain when answered, else the live band's middle, else full | PH1: `/run VSCopy(issecretvalue(UnitHealth("player")), issecretvalue(UnitHealthMax("player")))` in and out of combat |
| The target's health is secret always | MEASURED (W PR14) | TargetHealth belief; time to die estimated for the target, unknown for any other enemy (API-forced) | done |
| Combo points read plain in combat | MEASURED (2026-10-18) | combo point reads | done |
| `C_Spell.IsSpellInRange` is plain in combat | MEASURED (probe W PR7) | `action.<key>.in_range` (the target bracket is LibRangeCheck's since range plan R2) | done |
| The energy tick orders before a press at the same instant | UNMEASURED (the loop world ticks after the press; GAP Y) | loop world, `TimeToResource` | E1: `/vslog` UNIT_POWER_FREQUENT "ENERGY" spacing against our casts |

## Our abilities' outcomes

- The client says plainly in combat when our ability is dodged, parried or missed: the target's `UNIT_COMBAT` (action `DODGE` / `PARRY` / `MISS`, victim-side, from any source; the combat log stays forbidden). The server resolves the hit and refunds at the cast's success; the avoid only reports it afterwards (MEASURED by the user, 2026-10-20). Events/Rows.lua holds our cast for a main-hand landing window (the learned median plus three spreads, about 0.65 s) and, when the avoid comes while exactly one cast of ours is pending, stages `Obs.Avoided` (a: the ability, b: its cast's time, c: the `HitKind`) and the `SPELL_MISSED` row; two casts pending, neither (no row either, so `missable` drops no debuff), and the avoid counts as background. A cast's own wound keeps its 0.2 s window.
- The belief (Families/Now.lua): the latest cast, if it is the one avoided and the target is still its target, loses the target debuffs its `now` wrote (each back as it was before the cast: a dodged Sunder Armor is not a stack, a missed Rend is not up; a `SPELL_AURA_REMOVED` or `REFRESH` row follows) and gets back the ability's `refundOnAvoid` share of the cost it paid, dated at the cast (`I.Refund`): est and hi take it, clamped by the lowest top any short answer set since the cast plus what the slot gained after that answer (the answer already saw the refunded pool; regen or a credit after it adds to the truth); lo takes it only when no usable answer raised lo since the cast, and est only when none raised est (else that answer's bound already holds it). An ability with `refundNowOnAvoid = true` also gets back, in the same refund, what its `now` took from that resource at the cast (est, lo and hi each their own, L1237): est and lo at least what the slot held before the `now` plus the share (a usable answer since the cast only bounds the pool from below, and the rung lifts it explains are owed by no swing), nothing on top of a pin since the cast (a plain read, a crossing); the CDM verdict's late refund gives the cost share only, and the cast's own avoid row after it still gives back the `now`'s take. The cooldown, the GCD and player auras stay.
- Our cast's own crit (GAP T): a CRITICAL wound on the target in the cast's window, paired the same way, stages `Obs.Crit`; Families/Now.lua runs the ability's `onCrit` (declared beside `now`, the same verbs) at the crit's row, so a crit's own gain (Primal Fury's rage) is the class file's to declare. No kit declares one yet (the Druid lane's).
- The share is per ability, as wowsims/forever decides it per spell: 80% (`MissRefund`, spelldata/attributes.go) where the DB2 flags Discount Power On Miss (SpellMisc Attributes_1 0x8000000) and the spell issues `IssueRefund` when it does not land. An ability declares `refundOnAvoid = true` (its resource meta's `refundOnAvoid`, the class default: 0.8 for the Warrior's rage, the Rogue's energy, the Druid's energy and rage) or its own number. Declared: Warrior Sunder Armor, Rend, Hamstring, Heroic Strike, Overpower, Execute, Slam, Mortal Strike, Spearing Strike, Bloodthirst, Revenge, Shield Bash, Pummel, Mocking Blow, Disarm, Concussion Blow, Shield Slam (not Cleave: no DB2 flag; not Whirlwind, Thunder Clap, Victory Rush, Intercept, Charge); Rogue Sinister Strike, Backstab, Mutilate, Hemorrhage, Ghostly Strike, Ambush, Garrote, Rupture, Eviscerate, Expose Armor, Kick; Druid Claw, Shred, Rake, Rip, Pounce, Ravage, Cower, Maul, Lacerate, Primal Bite, Bash (not Ferocious Bite: flagged in the DB2, but wowsims issues no refund). Paladin, Shaman and Hunter: none (mana's refund is a no-op in wowsims; no hunter melee spell is flagged). Unmeasured in game.
- A meta number is data: Engine/Schema/Spec.lua setfenv's only the meta's functions, and State.lua's resource metatable calls only functions.
- An ability's `missable` (Engine/Schema/Spec.lua trackMisses, C15) stays: it drops the debuff in the sim on any `SPELL_MISSED` row of ours (Rows' 0.2 s pairing), which covers the avoids the belief cannot attribute. On an attributed avoid both act; for a refresh that is avoided the sim hook also drops the earlier application the belief put back (as before this change).
- A white avoid that a pending swing of ours explains is the swing's: a swing due now (its landing lag within twice the hand's learned spread of the median); the cast then keeps its debuff (no `SPELL_MISSED`, no `Obs.Avoided`).
- Not attributed (no change; the cast's optimistic effects stand): a pending white swing of ours due for the avoid, two casts of ours pending, an outcome after the landing window (a projectile's: no Forever ability declares a `velocity`), a secret action or payload, a `BLOCK` (the ability lands).
- The sim (Hekili's state) does not predict avoidance: wowsims rolls it, we cannot. The belief only follows the outcome once it happened, so a decision in the outcome's frame can still see the optimistic state (an API-forced deviation from wowsims).
- The harness world rolls each press's avoids on wowsims's table (`world.OUTCOMES`: "melee" miss, dodge and parry for the special melee tables; "miss" for the from-behind strikes, Overpower, judgements and ranged shots; "spell" a magic miss; "none"), declared per key in each class world from wowsims's `Outcome*` calls; queued strikes roll too; an avoid gives back the press's kit share; an avoided finisher keeps its points; a no-damage ability shows an outcome only when avoided.

## Swing rage and the usability answers

- Rage is gained at the swing (checkpoint R1, MEASURED by the user 2026-10-20: "Rage is gained on swing, not on combat log entry"), and the client's usability answers show it about ORACLE_MIN (0.1 s; UNMEASURED until G7) after the swing, before its wound (about 0.47 s). The belief credits a swing's rage when its wound pairs (Events/Rows.lua); a usable answer heard before that lifts the slot as a rung, and the credit pays only what that lift did not (`owe`). The loop world and the replay pay the rage at the swing too.
- The forecast between the swing and the first answer that can show its rage (GAP AK): the floor does not hold the swing yet, and Hekili's swing model counts it as past, so for one poll every rage-gated line ranked as unaffordable (Arms (wowsims.com) 20 fights: flicker 4.12/min against the oracle's 0.87). `VS.SwingPending` names that swing until an answer from ORACLE_MIN after it is heard (it showed the rage as a rung, or the swing gave none), its credit, a spend from the slot, or a plain read; the rage forecast (Engine/Sim/State.lua) adds its gain one poll after the answers can show it (2 x ORACLE_MIN after the swing), never sooner. The floor stays a floor: lo never takes an unconfirmed swing. User rule: "We don't want jittery recommendations where we can help it": the icon keeps its line through the swing, and no press lands on the swing's rage before an answer confirms it (an avoided swing then shows nothing and costs no refusal). Measured with the Warrior swap: flicker 4.12 -> 1.42/min (oracle 0.94, the hand-built list's 1.80), react median 0 / p90 0, unmatched cost refusals 0.2 -> 1.6 per 100 (bar 3); forecasting the gain at the swing itself took flicker to 1.25 but unmatched to 7.1 (presses on avoided swings).
- The usability oracle judges a credit by its spender's answers heard from ORACLE_MIN after the swing to one landing lag after the wound: first the answer heard before the credit, if it came from ORACLE_MIN after the swing (the look-back: at the spender's next answer, or at the fold's end), then any answer up to its window's end (Rows' landing poll among them). A not-usable-for-another-reason answer is no rung and leaves the record open. The crossing is measured from the slot's estimate at PLAYER_SWING, so a lift by an answer before the wound does not hide it; a crit is judged by the cheapest cost its extra alone crosses. A usable answer confirms; short and firm retracts; short and soft labels.
- The veto (`I.Missed`): a swing whose answers since it showed hold the slot below the floor its landed step would have set (the floor at the swing plus the hand's low step, no spend of ours since) gave no rage, so a wound the bar would credit to it is another source's: Rows credits none (`L.oracle.vetoed`; checked after the bar, so a wound the bar drops anyway is no veto). It is the usability check applied before the credit; the harness counts a vetoed rage-false credit as judged and caught, a veto of our own wound as an own retraction.
- Rows are not rescued: a swing whose rage an answer already showed is right in the belief through the lift, and if its own wound never pairs it loses only its `SWING_DAMAGE` row. A wound taken for it after the fact was, in a group, mostly another source's (party with a pet: 111 of 192 ours), and a wrong row is worse than a missing one (round 7 ruling).
- The young-short rule of rounds 3-5 (a short answer within ORACLE_MIN of a credit was the client's from before it) rested on rage arriving with the wound; under R1 that answer is current, and the rule is gone.
- A short-to-usable flip that a swing credit explains (confirmed, or still awaiting its verdict) is a rung, "at least the cost", not the pin at the cost plus one white step that an unexplained crossing takes: a crit's step is larger than one step, which the pin cut away.
- The headless loop's cost-refusal gate (owner ruling, round 3 of central fix 7): a cost refusal counts against us only when the oracle shadow did not show the same first icon ready at the same tick (`loop.unmatched`); a refusal both would make is the harness press protocol (an icon at most `REACT` 0.05 s from ready is pressed) meeting the moment the world pays. The line keeps the raw rates and adds the paired one (`cost 18.5 (oracle 13.0, unmatched 0.0)`); `pack_gate` bars the unmatched rate at a plain 3 per 100 (`pack_gate.UNMATCHED`).

## Known reads outside the inventory

- `Libs/LibSpellRange-1.0` calls `C_Spell.IsSpellInRange` directly (Libs are excluded from tools/check_api_reads.sh); probed plain OUT of combat (2026-10-15, Charge 100 → true/false); in combat unprobed. `action.<key>.in_range` (State.lua ~5070) reads it through `ability.rangeSpell or ability.id`: for a RANKED spell `ability.id` is rank 1, the client answers nil for an unknown rank, and Hekili treats nil as "in range". Only single-rank abilities (Charge) or ones with `rangeSpell` set to the known rank get a real answer.
- One range source (range plan R2, owner 2026-11-11): LibRangeCheck-3.0 (vendored MINOR 40: upstream 39 plus PR #60). It answers plain, about 5 yd brackets, for the target and for plate tokens in the open world (owner's measurement 2026-11-11; the 2026-10-15 `100, nil` sample was stale). Only the facade fetches it (`Facade.RangeLib(unit)`; `tools/check_api_reads.sh` fails any other `LibStub("LibRangeCheck-3.0")`): each value nil when secret; every call runs under `pcall` (a raise is unknown; batch review M4); a unit whose GUID is secret (Map restriction) is asked too (`LRC_UNDER_MAP` on: probe G2 passed 2026-11-11 under the forced Map restriction, 30 plain and 1 nil in combat, 0 secret, 0 errors; G3, a real dungeon, unprobed). Every core range read goes through `Facade.LibRangeCheck.GetRange(_, unit)`: the target answers VirtualState's bracket (`VS.TargetRange`, Game/State/Families/Enemies.lua), which Sources/Target.lua's poll 14 records from `RangeLib("target")` with its read time (projectile landing bands use it), keeps through secret, raising or silent answers for under 1.5 s, then ages to unknown (batch review I1: never a bracket frozen for the fight), and forgets on a target swap; any other unit answers `RangeLib`. Poll 14 still asks plain `C_Spell.IsSpellInRange` (probe W PR7) of every known tracked ability for `action.<key>.in_range` (the live client reads maxRange 0 for a melee strike and still answers its range check, measured 2026-11-07, so a hostile `startsCombat` spell's 0 is a 5 yd check). `distance` is the bracket's middle (with no upper bound, between `lo` and 40 yd), `within<N>` is `maxR <= N` (false with no upper bound), `outside<N>` is `minR >= N`, `range<a>to<b>` both; unknown answers true to all (never blocking). An on-next-swing strike is usable and `in_range` unless the bracket puts the target beyond 5 yd (`lo >= 5` and `hi > 5`). The UI's melee range tint reads the target within 7 yd, unknown as in melee. `UnitInRange` stays secret always.
- The Cooldown Manager leaf (`Game/State/Sources/Presence/CooldownViewer.lua`, cdm-default spec §3.2, §3.5) calls three
  frame methods on the four viewer frames (`EssentialCooldownViewer`, `UtilityCooldownViewer`, `BuffIconCooldownViewer`,
  `BuffBarCooldownViewer`, reached through the facade's globals): `GetNumChildren()` and `IsVisible()` once per viewer at
  each poll-15 sweep, and `GetChildren()` (through `select`, no table) when a viewer's child count grew, plus at
  activation, a rebuild and combat end. They are methods, not globals, so `tools/api_inventory.txt` (globals only) cannot
  list them. Each answer goes through `S.Plain`; the items themselves are read only by `rawget` (`cooldownID`,
  `layoutIndex`, `auraInstanceID`, `auraDataUnit`); nothing is written to a viewer or an item and no hook is installed.
