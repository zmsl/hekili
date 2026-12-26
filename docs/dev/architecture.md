# Architecture

How the pieces fit, as built after the restructure (`docs/dev/layout.md` has the folders and the in-game setup). Paths
are relative to `src/Hekili/` unless they start with another top-level folder.

## 1. The layers

```
 Forever client (WoW API, events)
        |  read only through ns.Facade (Game/API/Facade.lua), exposed to content as Hekili.Client
        v
 Game/        the game as the addon knows it: API (the facade), Events (synthesized), State (the belief,
              VirtualState: observed / pinned / modelled values)
        |
        v
 Engine/         Schema/  the registration API (Spec, Races, Shared)
                 Sim/     upstream's simulation (Core, State, Scripts, Events, Targets, Constants, Utils)
                 Driver   the HekiliEngine frame: frame budget, the recommendation thread
                 Output   per-display records, publish/subscribe        Settings   the profile port
                 Registry what content registered (read-only views)     Snapshot   the debug snapshot
                 Content  loads the shared content, then the class pack
        |  Hekili.Engine.Subscribe(name, fn)          ^ Hekili.Engine.Configure(profile)
        v                                             |
 subscribers: UI/ (displays), Integrations/Recommendations, Options/ (owns the AceDB profile, Options.lua, Profile.lua)
 the headless loop (tests)

 Content addons (Hekili_Shared, Hekili_<Class>) call the public Hekili object: Hekili:NewClass,
 NewShared, NewRace, Hekili.State, Hekili.Class, Hekili.Client.
```

The client is read through the facade only. `Game/` turns client reads and events into a belief about the game.
`Engine/` runs the simulation against that belief and publishes, per display, a set of recommendation records. The UI,
WeakAuras and the headless test loop are subscribers; none of them reads the simulation. Content addons declare
abilities, auras and priorities through the public `Hekili` object and never touch `ns`. Options owns the saved profile
and hands it to the engine; the engine never names `Hekili.DB`.

**The belief/core border** (the owner's rule, 2026-10-31; border batches 1-3). The belief (`Game/`) imports nothing
from the core: it never names `Hekili`, `class`, `state` or `ns.Output`, and everything it needs of the core's
registrations arrives in the build's `def` (`Engine/Schema/Tracked.lua`: Hekili's ability and aura tables with their
IDs and spender slots, the resources, talents, units, guardians, the experimental toggles as `providers`, and the core's
`school`, `error`, `fsr`, `gcdSpell`, `oracleMin`). The core reads the belief through the facade's client-shaped rows
and the API upgrades (trailing returns, event slots), and may call it by name in exactly four places, the owner's
approved exceptions (`tools/check_border.sh` allows these and nothing else):
- `ns.VirtualState.Drain(GetTime())` (`Engine/Sim/Core.lua`, once per update, after Update's guards): the fold is the
  belief's own, and the core must say when its update starts so the belief folds to that cut-off before any reset;
- `ns.VirtualState.Build(def)` (`Engine/Schema/Tracked.lua`, at the end of `SpecializationChanged`): the tracked set
  is built from the registrations, which only the core holds, and a rebuild clears the belief's records, so a spec
  change is the one event allowed to ask for it (a toggle never does: `Drain` swaps the providers);
- `ns.VirtualState.SetLog(logger)` (`Hekili.lua`, at load): the snapshot trace writes into the core's debug log,
  which only the core can open (`{ active(), write(fmt, ...) }`; the belief fills `onOpen`, which `Hekili:SetupDebug`
  calls as each display's log opens). `SetLog` also fills `logger.debug` (§4);
- `ns.VirtualState.WindowOp(key, op, arg)` (windows design v6 §5, `docs/superpowers/specs/2026-11-13-windows-sequences-design.md`):
  an APL window's operation from a display pass at now, by key (`<pack>:<name>#<display>`): 1 OPEN, 2 CLOSE,
  3 STEP (arg: the step); the author's intent only (v6.1, L1165): the belief holds each window's declaration.
  Three plain values into a preallocated buffer; the next `Drain` replays them first (see "Rotation windows"). The
  one caller is `Engine/Sim/Core.lua`'s window line, in slot 1 of a display pass at now.
Those four are all the core names; the gate allows nothing else. The one belief read beside them is the window read
(re-pin decision 11, owner "yes"): `ns.Facade.Window(name)` -> `up, openedAt, expiresAt, refreshes, step` (plain
values; `false, 0, 0, 0, 0` closed or unknown), a belief-only facade function like `Facade.KnownRank`, never the aura
copy; the core's `state.reset` copies every registered window through it (`Engine/Sim/State.lua` `CopyWindows`);
`WindowOp` is the only write back. The second is the debuff count (option D, owner decision 2, 2026-11-11):
`ns.Facade.DebuffCount(spellID, now)` -> how many enemies the belief holds the aura up on (the target plus every
remembered target slot, keyed by GUID in the open world and by stable ID under the Map restriction), or nil when unknown
(no target, a target no plate answered for at its target change, until the next one even if its plate is added
meanwhile, or the aura is untracked); `state.active_dot` reads it (§2, "Target swaps on Forever"). The third is the
target's stable ID (ledger L1734, owner's A, 2026-11-22): `ns.Facade.TargetID()` -> an integer while the target's GUID
is secret, 0 for a target read plain, nil with no target. It is never a GUID or a stand-in for one. Its one reader is
`Engine/Sim/State.lua`'s swapped-cast compare (`landsElsewhere`, §2). `tools/check_border.sh` passes exactly two lines
naming it there, both inside `landsElsewhere` and each exactly the cast's pin or the compare, so the ID never feeds a
GUID field; it fails a read elsewhere in State.lua, a third read, a change to either line, and any other core file or
pack that names `TargetID`. The fourth is the hidden-value enablement
(ledger L1805, the owner's "yes" 2026-11-23: "a single enablement check ... health and power reads can break
independently from the cdm reads"): `ns.Facade.Known(kind, powerType)` -> whether that kind's hidden values answer now,
each kind on its own (`Facade.KNOWN_HEALTH` 1: the player's health estimate is a reading, a plain read, a live band or
one held after a re-prime, false when it reads full; `KNOWN_POWER` 2: that power type read plain or its band live,
false when the model alone answers; `KNOWN_AURA` 3: the hidden-value library's aura kind, by its capability report (asked with no spec, so it follows the library's shared bar self-test: a failed self-test turns `aura.known` off with health and power, while the Cooldown Manager's presence reads still stand),
apart from the core's own Cooldown Manager reader). Its readers are the APL conditions `health.known`,
`<power>.known` (the resource metatable) and `aura.known` (`Engine/Sim/State.lua`); the translator guards every
generated line that reads the player's health with `health.known` (§6). The fifth is the fact counter (refactor Pr-5,
lane R14; the owner's "Allow the crossing", L1819 (2)): `ns.Facade.FactCount()` -> one integer the belief bumps where an
observed fact changes a believed value (a Cooldown Manager edge or judged read that opens or closes a record, a
verdict, an avoid undo unless the record lit since the cast, a point-fact re-open that brings a record back, a
retarget or a revive (also announced at Start and at each rebuild, which re-plan everything), and the target's death once, whether the unit registry's death event or poll 4's read tells it first; never a
usable answer, a model step or a resource reading: a combo point or rage point read after every swing released the
hold so often that flicker rose), monotone and never reset. Its one core reader is `Engine/Output.lua`'s steady icons
(by convention: `tools/check_border.sh` does not limit its readers as it does `TargetID`'s): a count moved since a
display's last publish shows the new set at once, as our own cast does (L1768), and a return to the icon a shown
change replaced (not one our own cast showed) waits one publish for a fact of its own (L1791, L1813). `def` carries plain records (batch 4, the owner's
design 2026-11-01): no metatable, never a live Hekili table. Each field is a value, a function the belief runs in its own
`now` context (`Families/Casts.lua` `I.Eval`: a raise is counted in `I.nowErrors` and fails
`tests/Forever/plain_records_spec.lua`), or absent; a function field may carry a static value the core computes under
`state` after `ns.updateTalents` (`ns.TrackedStatics`), the live game's safety net: the belief's order is the function,
then the static only if it raised (a working function's nil is its answer), then 0. `def` also carries functions the belief never runs: auraRegen's `last` and `stop`, which capture `state`, and the flattened `handler`, `cast` and `known`. Nothing in `def` runs under `state`
at runtime: `I.Eval` swaps a function's environment for the call, `now`, `onCrit` and `taken` are bound to the context,
and the same pack function runs under `state` in the sim, so a bare name answers from whichever side runs it. A helper
keeps its file's environment, so a function passes it what it read. No function the belief evaluates captures `state`,
`Hekili` or `class`, or anything they hold (`state.swings`; a pack's `rankOf` is `state.knownRank`, the facade's own function, which the walk stops at): `plain_records_spec.lua` walks the
upvalues at every pack. That walk is test-only (`debug.getupvalue` is not in the client) and sees a capture, not a read,
and not a global read inside a helper. What only the core knows arrives as a value: the `fsr` parts, which may name the
spec's tree, are numbers read at the build. The belief evaluates a resource's functions after all its build hooks
(`I.OnBuilt`), and again at the combat edges, where a function that raised is run again.
The spec's settings reach the belief the same
way, as plain values in `def.settings` (`Hekili:SettingsChanged` refreshes them).

## 2. The `Hekili.Engine` port

`Hekili.Engine` is a plain table made in `Hekili.lua`; the Engine files fill it. UI and Options reach the engine only
through it.

**`Engine.Output[name]`** (the display table only: names and `status`, no functions), for `name` in `Interrupts`, `Defensives`, `Cooldowns`, `Primary`, `AOE`:
- `version` (bumps each publish), `count` (records in `recs`), `recs` (the last complete set, up to 10 records).
- A record holds the recommendation (`Sim/Core.lua`'s `slot.*` writes are the list): `index`, `depth`, `display`,
  `pack`, `list`, `listName`, `action`, `actionName`, `actionID` (negative for an item), `name`, `texture`, `caption`,
  `indicator`, `focus` (the tier N from a `focus=N` entry), `label` and `iconOverride` (the entry's `label=` and
  `icon=`, below), `item` (the item id), `keybind`, `keybindFrom`, `time`, `exact_time`,
  `delay`, `since`, `wait`, `waitSec`, `offGCD`, `interrupt`, `castStart`, `resource`, `resource_type`, `cost`, `busy`,
  `scriptType`, `script`, `hook`, plus the tables `resources`, `alts` (§7) and `belief` (empty until an annotator fills it).
- `payload`: the copy for other addons (the WeakAuras event and the recommendation listeners), set by
  `Integrations/Recommendations.lua` (a passive subscriber, outside `Engine/`) once WeakAuras is loaded at
  `PLAYER_ENTERING_WORLD` or the first listener is registered.
- Read it in a subscriber, or between publishes. Records are reused: copy a field you need to keep.

**`Engine.Output.status`**: the engine's own record, published once (`count` is 1) when one of its fields changes:
`combat`, `combatStart` (0 out of combat), `numTargets`, `specID`, `specKey`, `specName`, `packName`. Combat, target
count, spec and pack are read here and nowhere else.

**`Engine.Subscribe(name, fn, passive, needs)`** returns true, or false when the display's 4 outside slots are full. `fn(name, version,
output)` runs after each publish of `name` (`name` may be `"status"`). Subscribing the same `fn` again only updates its
`passive` flag and `needs` (`needs.alts`: §7). A passive subscriber listens without asking for the display to be computed: the engine builds a display
only when a non-passive subscriber exists. WeakAuras is passive, so it never makes the engine compute a hidden display.
**`Engine.Unsubscribe(name, fn)`** is safe inside a subscriber; later subscribers are not skipped. Hekili's own
subscribers (the displays, `status` in `UI/UI.lua`, the action bar glow, `Integrations/Recommendations.lua`) subscribe
through `ns.Output.Subscribe`, the same call in their own slots: 8 per display, at most 4 of them for `Engine.Subscribe`,
so an outside caller of the port never takes the slot one of them needs. This is the one `ns.Output` call outside
`Engine/`.

**`Hekili:RegisterRecommendationListener(fn, display)`** / **`Hekili:UnregisterRecommendationListener(fn)`**
(`Integrations/Recommendations.lua`): other addons' hook on each update, and the public outbound Hekili's own consumers
use too (the action bar glow follows its display through it). After every publish of the five displays (not `status`)
the bridge calls `fn(display, payload)` inside pcall, in registration order, with the same `payload` as the WeakAuras
event. 16 slots of its own (never an engine slot); a listener's first error goes to `geterrorhandler()`, later ones are
dropped, and it stays registered. With `display` (one of the five) the listener hears only that display and the bridge's
subscription to it turns active, so the display is computed while hidden; at most 8 such listeners (the player's CPU),
a refusal tells the player once a session.
The payload is copied only for a display that has a listener (or for every display once WeakAuras is loaded).
Allocation-free per publish (`tests/Forever/recommendation_listener_spec.lua`).

**`Engine.Subscribe` is internal.** It stays callable (4 outside slots per display, above) but is not promoted to other
addons: `Output.Publish` calls subscribers without pcall, so an outside subscriber's error would skip the later ones
(the displays) for that publish. The documented outbound is the recommendation listener.

**`Engine.Registry`**: read-only views of what content registered, each the engine's live table, never a copy:
`Specs()`, `Abilities()`, `AbilityList()`, `ItemList()`, `Auras()`, `AuraList()`, `Potions()`, `PotionList()`, `Gear()`,
`Talents()`, `ClassFile()`, `StateWords()` (the words content gave its state names). Also `Settings(specID)` (the AceOption entries a spec registered with
`RegisterSetting`, or nil) and `IsDisabled(key, strict)` (true plus a reason when the profile disables the ability).

**`Engine.Snapshot(isAuto)`** runs one update with debugging on, so the displays' reports are saved. `isAuto` is only
passed on to the snapshot listeners and is always false now (the engine's automatic snapshot was removed). It also
drops a suspended build thread, so the stale thread cannot write into the set it just published.

**`Hekili:RegisterSnapshotListener(fn)`** / **`Hekili:UnregisterSnapshotListener(fn)`** (`Engine/Snapshot.lua`): other
addons' hook on the snapshot. Once per `Engine.Snapshot`, after all its records (one per display) are stored, the
engine calls `fn(index, record, isAuto)` inside pcall, in registration order: `index` is the first record's in
`Hekili.Snapshots`, `record` that record (the rest follow it). A raising listener only adds a "failed" line. A returned
string (capped at 4000 characters) is appended to each of the snapshot's records under "## External", so it shows in
the snapshot panel whichever display is picked. One engine registry, no AceEvent message; registering the same `fn` twice is a no-op.

**`Engine.Evaluate(pack, list, action, mod, results)`** is the pack editor's preview: resets the state, then fills
`results` with the values of the entry's conditions (`mod` nil) or of one modifier (`"value"`, `"value_else"`,
`"strict_if"`). Returns `results, list, action`. While an update is paused for the frame budget it reads nothing,
returns `nil, list, action` and leaves `results` as it was: the update goes on in the next frame, on the state a read
would reset. The caller shows nothing then (`CheckScript` would read the half-finished update).

**Target swaps on Forever** (option D, owner 2026-11-11). The per-spec toggle (`settings.cycle`, "Recommend Target
Swaps", off by default) arms upstream's cycle machinery for a line with `cycle_targets=1` (optionally
`max_cycle_targets=N`): while the current target carries the line's debuff and fewer enemies carry it than
`cycle_enemies`, the line reads the debuff as down and its record shows the cycle icon. `other_target=1` is a forced
cycle: the line is usable only while a cycle is armed, so it is never shown on the current target and never with the
toggle off. `active_dot` is the belief's count (`Facade.DebuffCount`, §1: the target plus every remembered target
slot, by GUID in the open world and by stable ID under the Map restriction); unknown (no target, or under Map a
target no plate answered for at its target change, `targetNoPlate`) is saturated, every enemy counted as carrying it, so no swap is suggested; the current target's own debuff floors it
at 1. A swapped cast's handler runs with `state.cycle` set: its debuffs add to `active_dot` and leave the current
target's alone. So does the cast in flight when the target changed after it was sent (ledger L1734). Its event comes
from the real queue (`e.inflight`), and `landsElsewhere` tells the change by the event's GUID where it has one. Under
the Map restriction the event has no GUID, so it compares the stable ID (`Facade.TargetID`) pinned when the compare
first met the cast with the ID now. A pushback (UNIT_SPELLCAST_DELAYED) keeps that pin. A cast of another action pins
anew, and so does one that starts at or after the pinned finish, one after the action's success (its `realCast`) or one
after an update that found the pinned cast gone from the real queue. The belief lands such a cast's target auras on the
mob it was sent at: the memory slot pinned at UNIT_SPELLCAST_SENT and kept through the cast's START, or nowhere once
that slot is forgotten (the mob died, lost its plate or was evicted). The queue therefore does not change at the cast's
success. A target change before the first update after the cast starts pins the new mob (a known limit). The swap count leaves out the
enemies dying within `cycle_min` (6 s; the slider is hidden) by the joined estimates (§3, Time to die: `GetNumTTDsBefore`); no pack may declare `min_ttd` or `max_ttd` (`tests/Forever/packs_spec.lua`): with nothing known they would read 0 or every enemy. Under the
Map restriction `active_enemies` is 1 until a GUID-free enemy count exists, so no cycle arms in dungeons yet.

**`Engine.Configure(profile)`** and **`Engine.settings`** (`Engine/Settings.lua`). The engine reads configuration only
from `Engine.settings`. `Configure` assigns `specs`, `packs`, `toggles`, `displays`, `performance` and
`notifications` by reference: an edit inside them is live with no call. It copies the scalars `enabled` and
`screenshot`: a setter that writes one must call `Configure` again. Each call bumps
`settings.version`. `Options/Profile.lua` calls it at load and on every AceDB profile change (change, copy, reset).

**The update rate** (perf phase 2, built in, no option). Traces call `Hekili.Update` directly, so neither of these
changes a trace; `tests/Forever/driver_rate_spec.lua` is their proof, through the real engine frame.
- 2.1a: UNIT_AURA's full-update force does not push the refresh timer on, so aura events never shorten the 0.2 s wait
  (`Engine/Sim/Events.lua`).
- 2.4: out of combat with no hostile target the unforced wait is 1.5 s, not 0.5 s, read as each update ends
  (`Engine/Driver.lua`). A force keeps the 0.2 s wait, so a target change, a cast or combat wakes it. The belief drains at
  that rate too, so its 256-entry log holds 1.5 s of observations out of combat.

**The rate switches** (perf phase 2) `coalesceCooldown` and `narrowUnitAura` were removed with their code paths on
2026-11-10 (owner ruling): the event facade runs each SPELL_UPDATE_COOLDOWN at once, and UNIT_AURA is registered for
every unit. A saved value of either is ignored. `damageMeter` and `cooldownViewer` are gone too (cdm-default decision
107, owner 2026-11-08). The Outcomes provider is always the default one (the meter provider stays for the harness's
`meter` A/B arm), and the Cooldown Manager leaf is always on unless the debug-only session switch `Hekili.cdmOff` is
true (`DEVELOPMENT.md` §6); a saved value of either is ignored. `providersOf` (`Engine/Schema/Tracked.lua`) hands them
to the belief as `def.providers` (`Hekili:ProvidersChanged`).

**Private, on `ns`**, because only the engine and its tests use them:
- `ns.Output`: a separate table whose `__index` is `Engine.Output` (so `ns.Output.Primary` reads the display), holding
  the functions. `ns.Output.Begin(name)`, `Publish(name, count)`, `Wanted(name)`: the build side of publish/subscribe.
  Only `Sim/Core.lua` builds records. `Begin` returns the scratch set; `Publish` runs the annotators, swaps scratch and `recs`, and calls
  the subscribers, so a reader never sees a half-built set.
- `ns.Output.Subscribe(name, fn, passive, needs)`: `Engine.Subscribe` in Hekili's own slots (above).
- `ns.Output.Annotate(fn)` / `Unannotate(fn)`: run `fn(name, rec, i)` over each record before the swap. Reserved for the
  belief annotator (section 7); 4 slots. Not on the port until that feature exists.
- `ns.EngineFrame`: the `HekiliEngine` frame (`Engine/Driver.lua`). Only engine files touch it: `Driver.lua` (the loop
  and `Hekili:ForceUpdate`, which the UI and the engine call), `Snapshot.lua`, `Sim/Core.lua`, `Sim/Targets.lua` and
  `Schema/Spec/Activation.lua`; `tools/check_engine_reads.sh` keeps it out of UI, Options and `Hekili.lua`.
- `ns.LoadContent`, `ns.ContentNotice` (`Engine/Content.lua`): called by `OnInitialize` and `OnEnable` only.

Output allocates nothing in `Begin`, `Publish`, `Subscribe` or `Unsubscribe` (`tests/Forever/output_spec.lua` checks
1000 rounds).

## 3. The content surface

What a content addon may use, and nothing else (`tests/boundary_spec.lua` enforces it):
- `Hekili:NewClass(token, { specs = { ... } })`, `Hekili:NewShared(...)`, `Hekili:NewRace(...)` and the `Register*`
  calls on the object they return (abilities, auras, hooks, settings, packs, ...). `NewClass` (`Engine/Schema/Spec/Kits.lua`)
  returns the class's kit, or nil on another class (the pack then returns). The kit holds every ability, aura and talent;
  each entry of `specs` is one talent tree's spec: `{ key, name, tree (1-3), icon, role, ranged, package, unsupported,
  fillWindow, settingsPage }` (`role`: "attack", "tank" or "healer", `state.role` while the spec is active; `package`: the default priority's name; `unsupported`: no priorities on Forever, its displays off and
  its page a notice; `fillWindow`: a resource key, every forecast window of the spec reaching at least the time that
  pool takes to fill from empty at its combined rate, `state.ForecastWindow`; `settingsPage`: its Specialization
  Settings tab is the settings page, `Options/SettingsPageView.lua`). A spec reads the kit through its metatable and keeps its own settings and options. Ids are the core's:
  `100000 + client class id x 10 + slot` (`ns.TreeSpecID`, `Engine/Schema/Trees.lua`; slot 0 the kit, 1..n the specs
  in `specs` order: Warrior Arms 100011). `RegisterTalents` entries are `{ tree, spell, max rank }`, the tree from the
  DB2 (`Talent.TabID`, ordered by `TalentTab.OrderIndex`; 0 when unknown, counted nowhere). `kit:RegisterSetting(key,
  value, option, ...)` registers the setting on every supported spec, or only on the specs whose keys follow `option`
  (`"enhancement"`; an unknown key errors). An option may carry `sim`, the setting's default under
  the harness (`Hekili.Engine.scenario == "sim"`; nil in game): `Engine.SettingDefault(entry)` fills an unset
  profile value at the spec load, the options build and `option.get`, and `sim` never reaches AceConfig.
  A choice setting is an AceConfig `select` (`values`: candidate key -> display name, `sorting`: their order): its
  default and `sim` must be candidates (else RegisterSetting errors), the spec's page shows it as a dropdown, `/hekili
  set spec <key> <candidate>` sets it, and a priority reads it as `settings.<key>='<candidate>'` (a quoted string
  passes through the script language as is: `Engine/Sim/Scripts.lua` never extends a resource name inside quotes).
  A defensive line's player-health threshold (owner L1808, "Setting per line") is a setting whose option comes from
  `spec:HealthOption(ability)` (`ns.HealthOption`, `Engine/Schema/Spec.lua`): a 1-100 slider named after the ability
  (the client's name, read when the options open); the line reads `health.pct<=settings.<action>_health`. The
  threshold is common to the spec's priorities (saved per spec; owner 2026-11-29). A class file
  registers a threshold only on the specs whose priorities read it. Shared
  content registers a setting for every spec with `shared:RegisterSetting(key, value, option)` (and
  `shared:HealthOption`): kept in `ns.sharedSettings` and registered on each spec when `NewClass` builds the kit (the
  shared content loads first).
- `Hekili.State` (the simulation's `state`) and `Hekili.Class` (the registry the class file fills).
- `Hekili.Client`: the game client as an addon may read it, the same table as `ns.Facade`. Content never names a WoW
  global (`tools/check_api_reads.sh`).
- `Hekili:GetLocale(addonName)`: the pack's string table (its AceLocale-3.0 app, named after its folder,
  `"Hekili_Druid"`), read once at load as `local L = Hekili:GetLocale("Hekili_Druid")`. Text a player sees is
  `L["English text"]`; the pack ships `Locales/enUS.lua` (generated) and one `Locales/<locale>.lua` per language,
  listed in its TOC before the class file (§9). A `RegisterPack` name is a key too: the options show a built-in
  priority through its label (`Registry.PackLabel`), while the name stays what is saved and typed.

Plain-read names in every content function's environment: `knownRank`, `stat`, `swingBase`, `healthMax`,
`mainhand_speed`, `offhand_speed`, `weapon.size`, `equipped.shield`.
Two environments have them:
- the sim's `state` (`Engine/Sim/State.lua`): `knownRank` (`Facade.KnownRank`), `swingBase`, `healthMax` are plain
  functions; the speeds and gear are the sim's own fields; `stat` is the
  sim's stat table (`stat.crit`) and also callable (`stat(name, arg)`, the facade's stat API of that name: the client,
  or its hybrid's out-of-combat cache when the read is secret);
- the belief's `now` context (`Game/State/Families/Now.lua`, `NAMES`): the same names, where `stat` is only the
  plain function `stat(name, arg)` and the gear comes from the belief's own read of the weapon slots
  (`Sources/Player.lua`). A `now` handler cannot read `stat.crit`, and `equipped` holds `shield` alone. Four names
  are the `now` context's alone (the sim's `state` answers none of them): `instant` (true inside an instant cast's
  `now`: no start seen; false elsewhere), `cast_start` (the cast's start time, 0 for an instant), `cast_id` (the
  spell ID the cast was, one of the ability's `id` and `copy` IDs, so one ability credits by rank, as a mana gem's
  restore by the gem used; 0 elsewhere) and `target.health` (`known`, and the percent bounds `lo` and `hi` of the belief's target health interval,
  `Families/TargetHealth.lua`; 0 and 100 while unknown). There is no `target.health.pct`: secret health is unknown,
  never 100 or 0, so a `now` tests a bound (`target.health.hi < 35`: proven below 35%).

The worn weapons, as priority conditions (the sim's `state` only; the `now` context has `weapon.size` alone):
`main_hand`, `off_hand` and `ranged` (slot 18) answer the size keys `two_handed` (`2h`, `two_hand`) and `one_handed`
(`1h`, `one_hand`) from the equip location, and the kind keys `dagger`, `sword`, `axe`, `mace`, `fist` (`fist_weapon`),
`staff`, `polearm`, `bow`, `gun`, `crossbow`, `thrown` and `wand` from the item's class and subclass
(`C_Item.GetItemInfoInstant`, no item cache needed). They combine: a two-handed axe answers `main_hand.axe` and
`main_hand.two_handed`. A shield, a held-in-off-hand item or a relic has no kind; an empty slot and any other key answer
false. The gear scan (`Engine/Sim/Events.lua`, on `PLAYER_EQUIPMENT_CHANGED`) sets one `kind` field per table; a query
allocates nothing.

A file-level helper keeps its file's environment, so these names do not resolve there: a pack function passes what it
read. A file's `state.knownRank` local is the facade's function, safe in a helper on either side.

**Rotation windows** (re-pin design §3a, decision 11: only for a span the client shows no aura for).
`spec:RegisterWindow(name, { evaluator, duration, now_duration?, refresh, max_duration?, max_refresh?, close_on_false?,
steps?, loop?, on_deviation?, strict?, reset_on_target_change?, unlisted? })` (`Engine/Schema/Spec.lua`) crosses `Build(def)` as
`def.windows` (plain records, `steps` as ability indexes; `unlisted` stripped: the belief does not read it). `unlisted`
(a boolean, default false; the ability field's meaning) marks a class's own bookkeeping window: the options' window list
skips it, and a priority's `open_window`/`close_window` line naming it fails as an unknown window's does (E1, the
parse warning); its name stays taken (a priority's own window of that name is E3). `steps` need an `evaluator` (a cast never opens a window,
L773: RegisterWindow raises). `reset_on_target_change` (a boolean, default false): a target change (`Obs.TargetSwap`:
a re-selection, a Map swap by stable ID, clearing the target, and the belief's own swap at `Start` and every
`Build` included) closes the window and forgets the evaluator's last value, so a
still-true evaluator reopens it at step 1 in the same `Drain`. `duration` is seconds, `"combat"` or a function. A function is the forecast's: it
runs under `state` at each forecast open and each counted refresh. Its per-layer twin `now_duration` (required with a
function `duration`, and only then) is the belief's, run in the `now` context at each belief open and each counted
refresh: one function cannot run in both environments, the same rule as an ability's `now()` and `handler()`. A refused
refresh evaluates nothing; a raise, a secret or a non-positive answer opens nothing. `"combat"` has no timer: its
expiry (`Facade.Window`'s, `window.<name>.remains`) reads `math.huge`, and only combat end, a close, `close_on_false` or
its steps end it. The belief owns the real windows (`Game/State/Families/Windows.lua`): each evaluator runs in the `now`
context once per `Drain` after the fold (its edges open, refresh or close), a real cast's `now()` may call
`openWindow(name)`/`closeWindow(name)`, a stepped window advances on our observed cast of its due step, and combat end
closes all. APL windows (windows design v6) are rows of the same store with no evaluator, one per key, from
`def.aplWindows` (records `{ key, duration, refresh?, max_duration?, max_refresh?, steps? (ability indexes), strict?,
step_timeout?, reset_on_target_change?, on_deviation? }`), with `def.aplOpCap` (the operations buffer's bound per update) and
`def.aplGen` (a changed generation rebuilds only these rows and the buffer, at the next `Drain` out of combat, else
after combat end; until then an unknown key reads down and its operations are dropped. While no APL row exists, as after
a /reload in combat, whose scripts load after the Build, the next `Drain` applies it in combat too). `Drain` replays the buffered
`WindowOp`s first (Flush, operations, polls, fold, settle, Lua evaluators, aura deltas), stamped with the previous
cut-off: OPEN a fresh open for the declared duration on a closed or run-out row, and on an open row the declared
refresh rule (with `refresh`, below `max_refresh` and below openedAt + `max_duration`: the expiry restarts, capped
there, refreshes + 1; else nothing, counted refused); CLOSE; STEP the due step as a write (on an up stepped row;
else dropped). An unknown key, a Lua window's key, an unknown operation, a record with no positive duration (its
OPEN), an operation over the bound and one still waiting at a full `Build` are dropped and counted (applied,
refused, dropped, the last drop's key, since combat start: the belief's snapshot line `windowops`); each replayed
operation is a `[vs] windowop applied|refused|dropped` line of the trace, one over the bound an `overflow` line at
send and one waiting at a full `Build` a `discarded` line (a replay skips those two). A plain sequence (steps, not strict) parks past its last step (step = steps + 1)
until a STEP or combat end; a strict one closes after its last step, at another on-GCD cast, at a later step's cast
when its record says `on_deviation = "end"`, and when the due step is
not cast within `step_timeout` (default 4 s, restarted at each advance; Lua windows have none). The core is stateless: every reset copies the windows from `Facade.Window` (an APL window by the key of the display being
walked), and within a cycle `actions+=/open_window,name=<w>,if=<c>` and `actions+=/close_window,name=<w>,if=<c>` (list
order, no icon, like `variable`; name= and if= only), a `handler()`'s `openWindow`/`closeWindow` (the same verbs as
`now()`'s, written separately in `Engine/Sim/State.lua`) and a simulated cast's step change only that cycle's copy.
The priority's own windows are the reserved `windows` list's `window,name=,duration=[,refresh=][,max_refresh=]
[,max_duration=][,reset_on_target_change=]` entries: `Engine/Sim/Scripts.lua` `CheckWindows` checks them with every
window line (errors E1-E7 of the windows design §3.4: a line in error gets `script.Error` and is skipped; the import
switches it off with a warning) into one record per window and display for `def.aplWindows` (`ns.SetAplWindows`,
Tracked.lua: before every Build, and from `Hekili.Update` when the active pack's compile changes). Window lines are
commands (design §4): a line that changed the copy takes a per-slot mark (`state.WindowSlot` clears them at each slot)
and the walk restarts from the top at the same time (`Hekili:GetNextPrediction`, no cap, `slot.restarts` counts
them); a change made by slot 1 at now (offset and delay 0, not a recheck) to an APL window is sent as
`VS.WindowOp(key, OPEN|CLOSE)`. The copy's refresh of an APL window follows the belief's rule (refused once the
expiry sits at the `max_duration` cap); a Lua window's line changes the copy only. Reads: `window.<name>.up`,
`.remains`, `.elapsed` (0 when down), `.step`, `.next.<ability key>`, at `query_time`. An `open_window` line whose
condition fails now is rechecked like any entry, so "true in t" opens the window at t, and a later line reading
`window.<name>` gets that time as a recheck (its countdown). The decreasing-clock `<`/`<=` direction works today; the
weave's "the next Auto Shot fires" is the wrap of a decreasing clock (`ranged_remains>ranged_speed-x`), which only
ruling R6's `>`/`>=` wrap branch (Task 8b, `Engine/Sim/Scripts.lua`) times.
The active priority's resource thresholds (LibHiddenValues integration design §3) cross as `def.bandPoints`
(`{ [powerType] = { points, deficit, pct } }`, sorted plain numbers) at a new `def.bandGen`: `Engine/Sim/AplThresholds.lua`
scans each entry's texts for a resource token compared with a number literal (`script.Bands`), `scripts:PackBands`
unions them, `ns.SetAplBands` (Tracked.lua) maps them to power types; sent at the end of `LoadScripts`, after one
entry's load, before a Build (every Build moves the generation) and when the active priority changes. A `points` value
is the bar "at least p"; a `deficit` n is the point max - n; a `pct` (fractional only) is the point ceil(N / 100 x max).
A resource with more than `ns.APL_POINT_CAP` (8, the library's points per source) distinct values sends none, and the
priority's editor warns on its Source tab. `Game/State/Sources/Bands.lua` resolves them at the belief's max and gives
each power watch its set out of combat, at a new generation or max (never editing the stored lists); a point outside
1..max is dropped and an unchanged set is not sent again (a new point primes the band again).
The player's buff stack thresholds the priority reads (`buff.<key>.stack <op> N`, PackBands' second return) cross
on the same channel and generation as `def.bandStacks` (`{ [aura key] = { edge, ... } }`, by the tracked aura's own key;
the owner approved the channel's new fields 2026-11-28), and `Bands.lua` watches each one with an edge from 2 up as
the library's aura kind.
`spec:RegisterReaction(name, { who = "player"|"target", outcome = "dodge"|"parry"|"block"|"miss"|"deflect"|"evade"|"crit"|"swing"|"land"|"kill", hand = "main"|"off", now = fn })`
crosses as `def.reactions`: a `now` function the belief runs at a settled outcome's row time
(`Game/State/Families/Now.lua`; incoming from victim-side `UNIT_COMBAT`, ours from `Game/Events/Rows.lua`'s settled
payments and a white swing's `Obs.SwingSettled`: a final credit, a provisional one at `T.onFinal`, an avoid at its
window's close), never an ability (no index, cast history, `prev_gcd`, ticket, GCD or options row) and with no
forecast: its window reaches the core in the next copy. `kill` (who `target` only; Lane R) runs at our `PARTY_KILL` of a
victim that yields XP (the client's grey line: a plain `UnitIsTrivial` false, read from a token still bound to it,
`Sources/Units.lua` -> `Obs.Kill`; a nil or secret answer runs nothing), its `now` reading `victim_channel` (the key of
our channel in progress on the victim, our target, a stop at the kill's own instant included; else false); under the Map restriction the GUIDs are secret and nothing runs. `swing` (who `target` only; a hit on us tells no white swing
from a special) runs once per white swing of ours whatever its outcome, `hand` (who `target`, swing and land only)
filtering by the hand the belief paired it to; `land` with who `player` runs at a hit on us that landed (`WOUND`,
`BLOCKED` or `BLOCK`: wowsims's OutcomeLanded), ahead of every other applier of that row (`I.On`'s `first`: its own
outcome reactions, the stack a `consumedBy` aura loses to it), so it reads the auras as of the hit; a swing closing with no row runs only `land`, and a spell of ours blocked fires nothing
(`docs/dev/gaps.md` CO). `land` (who `target` only; aura audit C3) runs once per white swing of ours that landed: a
settled wound, or a swing that closed with no row at all, at the swing's own time (live, a non-crit hit's amount is
secret, so its row is background and only avoids are plain: a swing with no avoid seen is presumed landed; it is
staged as `Obs.SwingSettled` with c = -1, which runs `land` only). A reaction is folded after its time, so its aura reads
answer as of that time (`I.AuraAsOf`, `Families/Auras.lua`: an aura applied later reads down, the last one fallen
later reads up as it was), and a resource a swing's reaction gains first covers a rung's lift (a usable answer,
within `I.LIFT_WINDOW`) up to what the rungs since that swing lifted, less what its own steps covered (L1504: the rung
already saw the pool with it); never a lift an earlier swing owes. The owner's order: an aura first, a usability flip
where it works, a reaction only where only an outcome reveals the span.

`RegisterAbility{ passive = true, id = <number> }` (`Engine/Schema/Spec/Abilities.lua`) is a spell the spellbook knows and the
player never casts. The belief tracks its known rank (the `now` context's `knownRank` reads it; the sim's asks the
spellbook through the facade); the sim never sees it.

`RegisterAbility{ ranks = { id1, id2, ... } }` and `effect = function() return function() ... end end`
(`Engine/Schema/Spec/Ranks.lua`, `ns.DeriveAbility`, run first on every registration) are derived at registration:
`ranks` gives `id`, `copy` (ranks 2..n) and `known` (`Facade.KnownRank(ranks) > 0`), and a field declared
`{ byRank = values }` reads the highest known rank's value (rank 1's before any); `effect` is called once for each
missing one of `handler` and `now`, two closures for the two environments. A declared field wins; neither `ranks` nor
`effect` crosses `Build(def)`.

**Target creature type.** `target.creature_type` (`Engine/Sim/State.lua`'s target table, cached per reset) is the
target's creature type as a key: UnitCreatureType's second return, CreatureType.db2's ID (the same on every client
language), as its English name in snake case (`"undead"`, `"demon"`, `"beast"`, `"not_specified"`, ...), and
`"unknown"` with no target, a secret answer (the raw docs flag it `SecretWhenUnitIdentityRestricted`; the facade's
passthrough row is probed plain in combat) or an unlisted ID. `target.is_undead` and `target.is_demon` read it.
An ability may declare `usable_on = { "undead", "demon" }`: `state:IsUsable` refuses it on a target of another known
type ("target's creature type not in usable_on") and never on `"unknown"`, so a hidden type never blocks a line. The
harness sets the type on a world's mob (`entities.new{ creatureType }`, a content `WORLD.creatureType`, a replay's
request `mobType` through `tests/Forever/helpers/wowsims.lua` `creatureType`), and the client fake answers it
(`ctl.creature[unit]`, default `"beast"`).

**Time to die** (lane B8, owner L1676). `Engine/Sim/Targets.lua` calls LibTimeToDie directly (owner `"Hekili"`, the
target by token, tracked on the first query): `Hekili:GetTTD("target")` and `GetTimeToPct("target", p)` (the estimate
x (h - p) / h, h the facade's target health, 0 at or below p) answer its live estimate at any enemy count.
`GetGreatestTTD` (`fight_remains`, `longest_ttd`: the longest among the enemies) and `GetLowestTTD` answer it with one
enemy. With several (X5 H-MT2, L1903) they join the target with the counted plates: the forced count writes its
enemies in place (`join`: the counted plate tokens that are not the target, whether the target was counted, and the
counted enemies with no plate token); four slots track the plate tokens (5% streams on minor 5) at the join's first
read in combat, released 5 s after their token was last counted (with one enemy left too), at combat's end, on bandOff
and at disable; a slot whose plate was not counted this pass is taken at once only when that plate is now plainly the
target (an old target's plate after a swap), gone or plainly dead (a plate flapping at the range edge is not tracked
again). While the token plates' count holds a fall one update, the join keeps the last pass's members. Strict:
`GetGreatestTTD` is the maximum of the target's estimate (always in it when known) and the plates', unknown while any
counted one has none (no plate, more than four, priming, a seed, refused), and while a counted plate that found no
slot is still there, slotless, within 5 s (a fifth plate trading places with a tracked one); a member a fact ends (plainly dead, its plate
gone from the client's list, its watch `gone`) leaves at once. `GetLowestTTD` is the shortest known one.
`GetTTD("nameplateN")` answers a tracked plate's own time. The target's seed rule runs per slot (a slot's real life
counts for the target too). One enemy, no library, bandOff: today's answers. The 1 s hold (L1903 5, one helper for the
target and each plate): a live answer is kept as a death time with its life id; while the library reports that same
life `priming`, the kept time answers, counting down, for at most 1 s; anything else clears it. One or several follows the enemy count's change after
it held one update, read before the token plates' hold of a fall; it is the count `active_enemies` starts from, so
with plates off or the others outside the radius it is one. The core keeps nothing across a target change (B8's
0.5 s keep went with vendor-libs, L1730): it reads the library's answer for whatever the target is now. The library
(minor 5) keeps a past target's estimate on that mob's nameplate (its "life", fed at 5%) and hands it back when the
mob is targeted again, so switching back answers at once; a mob never targeted before reads nothing before 1.5 s of
its loss. Lives are on by default for every owner (`SetRecent`, Hekili leaves it on), at most four, moved only on a
plain `UnitIsUnit` true between the target and a shown plate (a secret answer links nothing). `Get` reads nil from the
target change's own event on (LibHiddenValues minor 10); the core's readers all pass only a `live` state.

The library forgets the last target itself (LibTimeToDie minor 3): a new target reads unknown until it loses health,
and from then the last target's rate can only lengthen the first answers (a threshold factor learned through
`HintBelow` still carries to the next unit and can shorten them, by design). So a target change never releases the
track, and the learned execute factor stays (`tests/Forever/ttd_chain_pull_spec.lua`).

Minor 4 answers a new stream (a pull, a swap, a re-target) only once its loss spans 1.5 s, then a seed until the first
fit: a big first hit is no rate (live, minor 2 read 3.63 s at 72%, then 52 s). The core still reads a live answer whose
reason is `seed` as unknown (owner L1742; shortcut): a burst then a far slower fall seeds at about half the true time
for 2 s (the fit after it reads 0.74), and with the rule removed the Fury swap set's flicker rose 0.35 -> 0.40/min
(vendor-libs fight runs, L1736). The rule blanks a seed only while its life (the id `Get` returns) has given no non-seed
answer: the core remembers five such lives in place by recency, a life shown again written again, so the one dropped
is the least recently shown (the library keeps its four most recent past targets' lives, plus the target's). Minor 5 can step from a fit, a stall or a prior to a seed and back, on a mob targeted again and after a
stall on one never left (the ttd arm: Arms seed 17, Feral seed 20); it keeps showing, where the blank read known,
unknown, known (vendor-libs-next I1). The unknown of about a second after a sudden speed-up is the library's own (its
README: up to 1.5 s on fast trash). Pinned through the core in the same spec.

Unknown is 3600: any other state, a seed before its life's first other answer, a target that is not plainly attackable (a secret
answer included), several enemies,
no library, or a LibHiddenValues older than minor 10 (`lhv-old`, LibTimeToDie's `LHV_MIN`). A refused track is
asked again at most once a second. `Hekili.bandOff` and disable release the track. Hints, numbers only: the
highest execute line present goes to `HintBelow` (threshold only), out of combat at the spec's activation,
`GROUP_ROSTER_UPDATE` and the combat's end. The player's own line comes from its pack: an ability's `healthGate` while
known and an ability field `ttdBelow = { pct = n, talent = key }` while that talent has a rank; a pack declaring
either replaces its class's default. Each group member (tanks out; a secret role is no tank) adds its class's default
from shared content,
`shared:RegisterTtdLines({ [class token] = pct })` (`Hekili_Shared/Shared/TimeToDie.lua`). The combat's end comes
from the core's existing `PLAYER_REGEN_ENABLED` handler; `GROUP_ROSTER_UPDATE` is the one registration of its own
(core has no other handler).

**Pets.** `RegisterPets` names the pets (`{ id, spell, duration, cap }`; a `cap` makes a counted guardian). Both
layers have the verbs `summonPet(key, duration)` and `dismissPet(key)`: the sim's (`Engine/Sim/State.lua`, Hekili's)
in `handler`, the belief's (`Game/State/Families/Now.lua`) in `now`, where a guardian's summon adds an expiring slot
and its dismissal frees them, and any other key models the pet unit up or down until the first observation
(`Families/Pets.lua`; UNIT_PET and poll 13 read `UnitExists`, `UnitIsDead` and `UnitPower` of `"pet"`, plain). The sim
answers `pet.up`/`pet.alive` through the facade's `UnitExists`/`UnitIsDead("pet")`, `pet.<key>.count` from the
belief's guardians, and `pet.mana` (`rage`, `focus`, `energy`) as `UnitPower("pet", type)`: the client's plain answer,
or the belief's last plain read (`VS.PetPower`) when secret (unprobed with a pet out; plain 0 with none, probe W PR12).
The translator reads a wowsims resource value on the Pet (`currentMana`) as `pet.mana`.

**Bag counts and stats.** `C_Item.GetItemCount` is a plain passthrough (W PR13): a reagent a kit counts (a
`RegisterStateExpr` over `Hekili.Client.C_Item.GetItemCount(id)`) is read live, and the sim does not predict its
spends. `UnitStat` and the other stat reads are the belief's out-of-combat cache (`stat(name, arg)`, `VS.Stat`).

**In the harness** (central fix 27), a content declares them in `WORLD` (or `entities.new`): `bags = { [itemID] =
count }`, `pet = { pt, max, power, regen, tick, up }` and `stats = { [index] = value }`. The world keeps the truth: a
press's `reagent = { itemID, n }` is checked like a cost (refused `"reagent"`) and paid when its cast lands, the press
effects `item = { itemID, n }` and `pet = "summon" | "dismiss"` (and `W.item`, `W.summonPet`, `W.dismissPet`,
`W.petGain`) change it, and the pet regenerates `regen` a second in `tick`-second steps while up. The observer answers
them plain (`@itemCount`, `@pet` with UNIT_PET, `@petPower`, `@stats` at login), so `C_Item.GetItemCount`,
`UnitExists`/`UnitPower("pet")` and `UnitStat` read the world. The pet's events carry its power as `petPower`: an
event's `power` is always ours (central fix 31). A replay world starts from the content's values; its pet's power then
follows the log's pet power lines (their after-values, no modelled regen; fix 31), and its bags read nothing from the
log.

**Percent-of-base costs.** A `spend` between 0 and 1 is a fraction of its pool's base power (the resource meta's
`base`, or the belief's learned one; without either, of the maximum, as Hekili), to the nearest whole (a half up), in
both layers: the sim's `ns.SpendPoints` (`Engine/Sim/State.lua`, every site that prices a spend) and the belief's
`I.BaseCostOf` (`Game/State/Families/Casts.lua`); cost modifiers then cut that whole price, unrounded. Any other cost is
points. An ability declaring `spendBase = true` has its `spend`, scalar or function, read as a fraction at any
magnitude (a percent-of-base cost a stacking aura raises past 100% of base), priced the same way; the base learning
from out-of-combat cost reads (`I.LearnBases`) counts its reads too. A read cut only by passive talents' percent
modifiers (talent-gated, no aura) teaches the base with their factor divided out; a read an aura's modifier cuts
teaches nothing.

An ability's `known` must depend only on the spellbook, talents and gear, never on buffs or time, because the engine
caches it for one prediction (`state:IsKnown`, wiped by `Hekili:ResetSpellCaches`). `state:IsDisabled` caches its
prefix the same way: the ability and item options, the toggle assignment, `state.filter`, boss and the target counts
are fixed within one prediction, wiped every slot and by every option setter; `ability.disabled`, holds and the DoT cap
are read live.

**A proc aura's internal cooldown.** `RegisterAura{ icd = <seconds> }` declares that the aura can be applied at most
once per `icd` seconds (its proc's ICD), measured from its last application; `icdSpell = <id>` names the spell an
outside source names the ICD by (the proc trigger passive, as wowsims does; `tools/wowsims/apl.lua` rule 9). The sim
answers `buff.<key>.icd_remains` (`max(applied, last_application) + icd - query_time`, never below 0) and
`buff.<key>.icd_ready` (`icd_remains == 0`) from the aura's existing state entry, so it advances with the sim's clock
and allocates nothing; an aura without `icd`, or never applied, reads ready (an unknown ICD never blocks). The
application comes from the aura belief (`Game/State/Families/Auras.lua`), which reads `icd` at build: a plain read
of the gain starts it, and for an `icd` aura only, a read whose expiry moved past the believed one by more than
`I.AURA_REFRESH` (0.5 s) is a re-application, so a re-proc restarts it (any other aura keeps its applied time, which
times its tick phase). An `icd` aura already up in the unit's first clean walk (a reload, a login) has an unknown gain,
so its ICD reads ready (its applied time is put one ICD back, a sentinel) until a gain is seen. The sim's `applyBuff`
starts it too, and removing a down aura keeps it (`tests/Forever/aura_icd_spec.lua`, `tests/Game/State/auras_spec.lua`).

**A family of auras on one Cooldown Manager entry** (owner rule L727). `RegisterAura{ family = "<name>" }` on each
member of a set the client's Cooldown Manager shows as one entry, one member up at a time (the pack's casts take the
others down, in `now` and `handler`). An entry whose every candidate spell names a member of one family (no untracked
or secret candidate, no member switched off in the Cooldown Manager panel) is a family item
(`Game/State/Sources/Presence/CooldownViewer.lua`): the client shows whether some member is up but, after an
in-combat change, not which (probes L725/L726), so each sweep counts the item for the member the belief holds up (our
last cast, or a later plain read) and treats it as that member's one-aura item while it is up (rules 1-4, the seen
rule, the verdict). A member the Cooldown Manager closed (rule 1 or the verdict) stays named for `STRIKE_WIN`, so a
late light re-opens it and, after a verdict, strikes as for a one-aura item; a write of another member of its family
folded first in the light's drain (our cast) drops that open and its strike. Otherwise, with no member up, it stays
ambiguous: a light then may be another member's (a cast we did not see), so it opens nothing and never re-establishes a
member past its modelled duration. A plain
direct read still wins: a form aura the shapeshift read owns is never judged by the Cooldown Manager. The family name
is the pack's own; the core only compares it.

**A light after a verdict that is the aura's own** (L451). A light within `STRIKE_WIN` and past `LATE` of a verdict,
with no cast of ours since, strikes the item (two retire it for the map build) and takes the verdict's refund back
(`Game/State/Sources/Auras.lua` verdict()). It strikes nothing, and still takes the refund back, when the aura came back
on its own: the pack declares it `RegisterAura{ reapplies = true }` (a proc), or a client fact folded in a drain before
the light's showed it gone after the verdict and then back (a flip: the overlay glow while the player walk is not
plain, or a complete walk under its trust rule; per record, belief-internal, reset at the verdict's fold, decided at
the light). A glow or walk of an aura up throughout (a wrong verdict) never shows it gone, so it strikes as before. A
declared aura's wrong item is caught only by the silent-verdict suspension.

**Cooldown Manager proof across sessions** (L1113-L1115). The verdict closes a record only through a proven item (one
that lit for its aura). Each proven item that maps to one aura is saved at logout (and `/reload`) in the belief's own
per-character saved global `HekiliCDMProof` (`Hekili.toc` `SavedVariablesPerCharacter`), with its aura key, the viewer
it was proven on, its unit and its silent count; `Game/State/Sources/Presence/CooldownViewer.lua` reads and writes it
through `api` only and the core never names it, so the store is no border crossing. The client's
`CooldownViewerSettings.OnDataChanged` (EventRegistry; registered at `VS.Start`) fires once when the layout loads at
login, on every settings edit, and when spells, talents or PvP talents change or a hotfix arrives; `OnPendingChanges`
brackets an edit. After it, and when a viewer is shown after the load (an in-combat-only viewer at the pull), the
leaf's next sweep with no edit open reads the layout (every configured slot of a visible viewer): a saved entry is
restored when its viewer shows the item and the item still maps to the saved aura alone, else dropped; a proof whose
viewer no longer shows its item (moved or removed) is dropped. A viewer that is hidden or shows a secret ID judges
nothing, and a saved entry waits while its viewer shows no item. While saved entries wait and the layout shows no
configured item yet on a visible viewer with plain IDs, it is read again at each sweep out of combat (with every
viewer hidden it waits for one to be shown). A restored proof is no light: no fact goes up or down by it, only the
item's dark counts again, so the first missed application of a session can be closed. The snapshot's `presence-proof`
line counts `restored`, `unlaid` (dropped by an edit) and `reads` (layout reads). The snapshot's `presence-slot`
light, dark and unit are each slot's last held sweep as a mapped item, the first silent sweep after it and its unit,
kept through target swaps and re-points.

**A charge spent by hits on us, with its own cooldown.** A player aura's `consumedBy` (a set of hit kinds:
`WOUND`, `BLOCK`, `BLOCKED`, ...) makes each such hit on us spend one stack in the belief (`Families/Auras.lua`), and
`consumeIcd = <seconds>` limits it to one stack a window from the last spend (wowsims's ICD timer: a recast keeps it
running; aura audit C2). A `now` function spends our own stacks with `removeStack(aura, stacks)` (Hekili's verb: the
expiry kept, down at 0; aura audit C4). The belief's verb `consume(aura)` (an `onCrit`'s or a reaction's: a proc on an
outcome; SHA-120 r6) spends one stack as such a hit does: only while the aura is up as its context reads it and its
`consumeIcd` window is open, that window shared with the `consumedBy` hits (`I.ConsumeWindow`: one timer per aura, as
wowsims's one ICD for Water Shield's two triggers); it answers whether it spent and, second (SHA-120 r7), whether the
window may be open: the aura up and the window run out to within the hit rows' lag (`I.TAKEN_ROW_LAG`; a row on us
trails its hit, so a spend stamped at a row starts the window late). The second answer spends nothing; a reaction
takes a chance gain on the top on either, so the top keeps a charge's gain the game may pay.

**A haste aura on the swing clocks.** `RegisterAura{ swingHaste = <multiplier> }` (aura audit C5): while the belief
holds the player aura up in combat, every hand swings `multiplier` times faster; at its gain the swing in flight lands
after (its time left) / multiplier and the speed is divided by it, at its fall (its expiry, when it ran out) the
inverse, as the client rescales a running swing. The next PLAYER_SWING's duration is the hasted one as observed, so it
is never divided again; out of combat (or for a fall before the pull) nothing is rescaled: the plain speed reads say
it. One multiplier for every hand; the sim's own forecast of a haste cast inside its window is not rescaled.

**The melee swing clock.** Two facts anchor it: PLAYER_SWING (its payload is plain in combat; it comes for avoided swings and
for the swing a queued strike takes too, about 0.47 s before the combat row) and, in combat, our cast of an ability that
declares `restartsSwing` (`true`; `"cast"`: only a cast that took time; a function returns either): from its success the
main hand waits a whole swing, the off hand half of one. Two writers keep it from the same events, and neither reads the
other: the belief (`Game/State/Families/Swing.lua`) and the core's `state.swings` (`Engine/Sim/Events.lua`), whose
forecast runs the same restart for a simulated cast (`state:RestartSwings`). At the combat start the core drops a swing
older than 1 s; a newer one began the fight and stays. Combat's end clears both hands.

**A buff's part of a stat (the stat split, L971).** `RegisterAura{ spellHaste = <multiplier> }`, `stats = { [index] =
<points, function or { [spellID] = points }> }` and `statsPct = { [index] = <multiplier> }` (UnitStat's indices; a
function runs in the `now` context at the pull, so a value follows the talent ranks; a table by spell ID takes the rank
the player aura walk last found the aura under, so another player's buff counts at its own rank) declare what a player aura does to the spell haste and to
UnitStat's effective value. Both are secret in combat. At the pull (`Families/Player.lua`) the belief splits the last
out-of-combat read into a base and the parts of the declared auras that were up at the read's own time; in the fight
it answers (base + the flat parts up) x the percent parts up (haste: base x the multipliers up) from its own aura
records, so a buff that falls removes exactly its part and one gained adds it. Out of combat, and after any newer plain
read, the read stands. `VS.Stat` and `VS.SpellHaste` answer the composed value, so the facade hybrids, the GCD and a
`now`'s `haste` and `stat(...)` all see it. Melee haste keeps `swingHaste`'s event form.

**What only a landed hit or a full channel gives** (aura audit C10, C11). An ability's `onLand` (bound like `onCrit`)
runs in the `now` context once its cast is settled as landed: `Game/Events/Rows.lua` stages `Obs.Landed` once per
direct-hit ticket (not a tick's or a swing's), when a wound or crit is paid to it or a provisional payment is final.
A ticket closing with no row is not presumed landed: live, every target row is background (its amount, flag and school
secret), so avoids pay nothing either and a presumed land would follow every avoid; until rows are plain again
`onLand` runs only where they are (the harness, replays). An avoid never runs it, and an ability whose `expects` is
NONE (no ticket) never lands. Its mirror `onAvoid` (bound the same way) runs in the avoid handler
(`Families/Now.lua`, `Obs.Avoided`) after the latest cast's own dodge, parry or miss and its target undo: what only
the landing gives, granted by the cast's `now` (a buff), is taken back there. A channeled ability's
`now_finish` is the belief's twin of the sim's `finish` (run at CHANNEL_FINISH, `Engine/Sim/State.lua`): it runs at
the channel's stop when that stop is at most 0.05 s before the channel's believed end (its start's plain end, moved
by pushbacks) and at most 0.5 s after it; a broken channel, one whose times were secret, or a later stop (another
channel's, whose start was secret) runs nothing. Both write `modelled` samples no avoid
undoes.

**What a projectile does at its landing** (LANDING-135, L2365 (b)). An ability's `now_impact` is the belief's twin of the
sim's `impact`. At the cast's success `Families/Now.lua` puts the cast into a ring of four (`F`): the time, the memory
slot of the mob it was sent at, and the landing, the success plus the believed distance (the range bracket's middle) over
the `velocity`, or the success itself with no range known. The function runs at the landing: before the effects of any
later cast in the same drain, or sooner at our own hit row (`Obs.Landed`). It reads the aura then, so the old record
stands during the flight, and a cast that spends it meanwhile takes only what has landed. Our own avoid row drops a flying
projectile; after the landing it puts the aura back and runs the later landings again, unless a spend or a read of the
aura came since. A target change writes to the mob it was sent at; that mob's death drops it. A Cooldown Manager light
since the cast is read as this landing. The sim keeps the same clock for an ability that declares `now_impact`, and only
for those: `state:QueueEvent` computes the impact by the belief's travel, SPELL_CAST_SUCCESS queues it anew from the
success, `state:ResetQueues` lets it go at its time (0.2 s later for any other event: the stack would count twice), our own
row takes it out (`state:RemoveLanded`), and the walk before it reads the list however near it is (`beforeLanding`,
`Engine/Sim/Core.lua`). It is no crossing: the range comes through `LibRangeCheck.GetRange`, as every range read of the
core. `startsAtLanding` stays for a DoT nothing stacks or spends. A landing that opens a regen buff on us (Serpent Sting's
Rapid Recuperation) also moves the pool: `landOne` calls `I.LandingRegen` (`Families/Resources.lua`) around the function,
and what the function added to the regen counts from the landing, for `lo` from the range bracket's far edge and for `hi`
from its near one.

**The point fact** (L1832). A cast whose `now` gains a counter the client answers plain in combat (a resource with
no regen, swing pay or decay: the combo points, a builder's `gain(1, "combo_points")`, which a pack declares in `now`
beside its `handler`'s) is settled by that resource's plain reads, not by the rows' timing (`Families/Now.lua`): against its last plain read
strictly before the cast's frame (`I.SAME_FRAME`; live, a builder's point never came before its success), a read after
the cast showing it risen (by any amount: a crit's extra point counts) proves the cast landed, and one `PT_AVOID`
(0.3 s, the owner's two Feral captures: 33 landed builders, the latest point 0.119 s after the success) or more after
it showing no rise proves it avoided. The cast's own `Obs.Avoided` waits for the fact, which is decided at the resource's read (poll 1), before
the drain's bands and usable answers; a refund decided a drain late keeps the slot's state after the cast's spend plus
the share as a floor (an answer since only bounded it). Landed:
the held avoid was another's, nothing is undone or refunded, and each target record the `now` wrote re-opens at the
fact's time with its expiry kept (the avoid's SPELL_MISSED already went to Hekili, whose missable hook drops a record
applied at the cast's stamp); an avoid paid to the cast after the fact decided (live, the normal order: the point in
the success's frame, the rows about 0.47 s later) re-opens them the same way, at the row. Avoided: the undo and refund
run as an avoid's, with no reaction when no avoid row of its own came. Silent, so the rows' verdict stands: at the
resource's maximum before the cast, no read old enough, a read that fell, a secret read (the target-bound read
substitutes 0), a target swap or death, no plain read past `PT_AVOID` by the settle, or the next cast.
Finishers predict no gain in `now` and stay with the rows (a missed finisher keeps its points in wowsims: a later fact).

**The refund guard** (L1832, owner 2026-11-25 "guard every refund"). The server refunds an avoided cast at its success;
the belief books it at the avoid's row or the point fact. While a refund on a cost slot is unsettled (the latest
refundable cast's point fact pending, or its own avoid row still inside the cast ticket's window, `I.Log.LandWindow(1)`
never under `I.Melee.CAST_WINDOW`), `I.RefundPending` holds every regen measurement of that slot: an exact pin
calibrates nothing, and a swing-paid slot's pin adds nothing to the swing-scale window (`Families/Resources.lua` pin).
A refund booked after a pin since its cast leaves that pin measuring nothing (`pinValid`). Band crossings need no
guard: they measure band values only, and the cast's booked spend and the late refund each start the pair over.

**A gain that may not come** (L1832, cp-fact-4). A `now` declares a gain with a chance strictly between 0 and 100% with
`mayGain(amount, resource)` (Rogue's Relentless Strikes below 100%, Paladin's Sanctified Judgement below 3/3): the
estimate and the floor book nothing (owner L1397), the top takes the whole amount, capped at the max (L1852 (a), the
rule of a crit's `critMay`: facts since set it again), and the slot's exact pins measure no regen across a window whose
start is at or before the cast (`I.ResourceMayGain`; inclusive, so a pin in the cast's own frame starts no measuring
window). The cast's own-slot net counts the top's rise as its `now`'s gain, so an avoid's undo takes it back (no
landing, no proc) while no fact has set the top since the cast (a short answer, a pin, a band) and hi is under the max,
the held row's lift rule (`topBack` in `Families/Now.lua`, which guards a booked `gain`'s top the same way); after such a
fact hi stays, wide at most, until the next answer. The held avoid row's lift nets it (no second lift). The lifted top
hides a proc that would have shown as a jump over it, so the usability rungs keep it: a short answer read within
`I.GAIN_SHOWS` of the cast that contradicts only the top (the floor under the cost, the top at or over it) is no
rung, as one read before a booked gain showed; and a yes after a short answer with the cast between them (its own frame
included) is a rung, not a crossing pin at the cost. Without the window rule the
next pin pair learned an unseen proc as regen (Assassination 10 to 11.5-13 a second, then a finisher shown ready while
short). Band crossings measured 10 a second on the bands arm without it. The swing scale's window does not honour it
yet (no pack declares one on a swing-paid slot). On a swing-paid slot a chance gain is declared as a range instead (a
`now`'s `gain(mean, resource, mean)`, a swing entry's `width`): floor none, estimate the mean, top a whole proc
(Warrior's Unbridled Wrath, Druid's Primal Fury at 1/2); `mayGain` is for pin-measured slots.
A window holding such a cast still measures (L2349) when no whole gain fits in it: the most the truth could have gained
(the measured gain plus the end flip's late yes) is under the least amount declared since the window's start
(`R.mayD`) and the window holds no ranged gain booked at its mean (`R.rollT`, I.ResourceGainSpread, its own frame
included: the roll's distance from the mean would read as regen). It then teaches the estimate either way (kept only
when lowering, pin jitter drove the Mage rate under the truth), and the floor's rate only downward: a gain no pack
books (Frostfire's Master of Elements refund) reads as regen. Without it a gain declared on nearly every cast
(Wildheart, Sudden Insight) stopped that slot's regen learning. On the replays (CORE-REGEN-LOOPS r4): Feral voids all 4
of its 7 mana windows that hold one (622-684 over Wildheart's 200); Balance, Guardian and the Paladins have none; 12
of Assassination's 48 energy windows hold one and 4 are admitted (2 s, 20.00 read against 20.00-20.035, no row moved).

**What only a landing gains.** A refundable cast's `now` gain to its own cost slot (Rogue's Relentless Strikes on a
finisher, counted only when certain: 100%, never its expected value) goes back out on its avoid, as no spend
(`I.Unrefund`), before the refund; an ability with its own `onAvoid` takes back its own gain there.

**A GCD modifier.** `spec:RegisterGcdMod({ aura = <key>, pct = <n>, spells = { <ids> } | nil })` (aura audit C12;
the cost modifier's shape and scope: `spells` nil is every ability, a listed ID matches the ability's `id` or a `copy`
rank) makes a spell-kind GCD (1 + pct) as long while the player's aura is up, before the floor, as wowsims's
GCDMultiplier does (then the haste, then the 1.0 s minimum). The sim applies it in `state.gcd` (`execute`, and
`max`/`duration` for `this_action`; `Engine/Schema/Races.lua` `GcdMult`), the belief in `Families/Casts.lua`'s
`GcdLen` on top of the learned spell-kind length (floored at 1.0); a GCD a modifier cut teaches no length, and a
declared `gcdTime` still wins.

**A regen-while-casting share.** A regen entry `{ aura = <key>, share = s }` with no `spirit` multiple (aura audit
C9) adds s of the spirit regen inside the five-second window while the aura is believed up. Its out-of-combat read is
unmixed, not dropped: the client's casting rate is M + (c + s)S and the rest (1 - c - s)S, so the stored parts become
M + cS and (1 - c)S; when c + s reaches all of it the pair holds only the total, which rescales the stored split. An
entry with a `spirit` multiple (Evocation) still makes the pair no news.

**The static share c** (the `fsr` meta's `share`, a number or a function: a talent's rank, an armor believed up) is
read at the build, at each combat start and after each of our casts' `now` (`I.ShareRead`). The stored pair is the
game's as read, so a combat start's re-read moves no part; a change our cast makes in combat (an armor swap) moves
(c' - c)S from the spirit part to the casting one (S = spE / (1 - c), or at c = 1 the pack's `spiritRegen`, else the
mp5 part), and the interval across it measures nothing. At c = 1 both reads hold M + S, so the `fsr` meta's
`spiritRegen` (S a second, a number or a function read as `share` is: the class's formula on the belief's Spirit,
L2382) is what a `spirit` entry boosts: the estimate takes S, the floor S less `I.REGEN_SPREAD`, the top all of the
learned rate (the true ceiling), S never above the learned rate; off c = 1 each band's two parts take the S end that
keeps them on their side. Absent, the learned rate is all S. Calibration also skips an `fsr` slot's interval that holds a regen entry's edge: the
game lands the new rate on its tick grid, off by up to a tick of it (Evocation's first, 55 mana); and one where a
`spirit` entry acts on a declared `spiritRegen` (the sample would carry that S's error into M + S).

**A ranged periodic energize** (L2350). An `energize` entry's `mp5` may be by rank (`{ [spell ID] = amount }`, the
aura's rank as the last player walk found it, as a `stats` part; unknown: the estimate takes the largest, the low end
the smallest) and its amount up to x `mp5Top` (the caster's hidden talent: Blessing of Wisdom's Improved Blessing of
Wisdom, x 1.2). Such a ranged entry up at the out-of-combat read stays in the stored rate (`readAt` nets none of it)
and is marked held (`M.held`), so outside an `mp5Mult` entry nothing moves. Each bound then takes the end of the range
that keeps it on its side, as offsets from the estimate's known rate (`coefAt`'s and `spans`' fourth and fifth
returns): the estimate takes its amount E out x p (the `mp5Mult` product: Innervate's 5) and adds E back while up, the
floor the top H the same way, the top nothing (l2350-ruling.md: until a probe shows the client's regen pair holds a
periodic energize); one up but not held adds its low end to the floor, E to the estimate and H to the top.

**Addons and load order.** `Hekili` (core, the only addon the client loads by itself), `Hekili_Shared`
(`## Dependencies: Hekili`, `## LoadOnDemand: 1`; Shared auras, consumables, items, and the race packs), then one pack
per class: `Hekili_Warrior`, `Hekili_Druid`, `Hekili_Rogue`, `Hekili_Paladin`, `Hekili_Shaman`, `Hekili_Hunter`, `Hekili_Mage`, `Hekili_Priest`, `Hekili_Warlock` (`## Dependencies: Hekili, Hekili_Shared`,
`## LoadOnDemand: 1`). `tests/helpers/addons.lua` lists them in this order. `ns.LoadContent` runs once, in
`OnInitialize`, before `InitializeProfile`, so the profile's defaults see the class's spec and packs. It loads
`Hekili_Shared` explicitly first (every class, with or without a pack, gets the shared and race content), then reads
the player's class token, finds `Hekili_<Class>` and loads it if its `## X-Hekili-ContentAPI` equals
`CONTENT_API` in `Engine/Content.lua`. Nothing relies on the client loading a dependency for `LoadAddOn`; the headless
fake refuses a pack whose dependency is not loaded yet. A failed shared load (then no pack is tried), an unreadable
class token, a missing pack, a mismatch or a failed pack load keeps one notice, which `ns.ContentNotice` shows at
`OnEnable`; the core then runs with no class spec. Nothing retries: a notice asks for `/reload` or an install.

**What bumps what.** A class release bumps `## Version` in its pack's TOC. `CONTENT_API` and every content TOC's
`## X-Hekili-ContentAPI` change together, only when the content surface changes: the Register* API, `Hekili.Client`,
or the environment names above (now 18: 10 added `Hekili:GetLocale` and the packs' `Locales/`, 11 the aura field
`enchants`, 12 `kit:RegisterSelector`, 13 the `now` verb `removeStack`, the aura fields `consumeIcd` and `swingHaste`
and the reaction outcome `land`, 14 the `now` names `instant`, `cast_start` and `target.health`, the ability fields
`onLand` and `now_finish` and `spec:RegisterGcdMod`, 15 a cost modifier's `talent` and its per-rank `pct` /
`flat`, 16 the ability fields `ranks` and `effect`, 17 the ability field `variantOf`, `Shared:RegisterSetting` and the
HealthOption method, 18 `spec:RegisterTotemSlots` and a resource meta's `onTarget`, `rest` and `points`; the
optional fields added without a bump are listed under each number in `Engine/Content.lua`).
`tests/Forever/content_spec.lua` checks the TOCs and the constant agree.

**Active spec.** The client reports one pseudo-spec per class, so the core picks the spec (`ns.PickSpec`,
`Engine/Schema/Selectors.lua`; the tree arithmetic, ids, share keys and migration are `Engine/Schema/Trees.lua`'s) from
the talent tree with the most points: the spec the character activated for that tree
(`profile.specChoice["Name-Realm"] = { [tree] = key, last = tree }`) when the player activated one of its packs
(`packManual`); else the first of the class's **selectors** that holds; else the spec stored for the tree (a choice from
before pack-level activation, or one whose pack went back to the default); else the tree's first spec; on no points or a tie, the last dominant tree seen; with none seen, the first
supported spec. A respec or dual-spec swap that moves the dominant tree therefore switches the spec, and two builds of
one tree share its choice. Activation is at the pack level (owner 2026-11-08): `Hekili:ActivatePack` (the spec page's
Priority, a pack's Active toggle, `/hekili priority <name>`, and the "Activate <Spec>" button and `/hekili spec <name>`,
which activate that spec's pack in place) marks the pack the player's and writes its spec as the choice for the
current dominant tree (a pre-table scalar choice moves onto it once).

**Selectors** (after the Hekili classic branch's pack selectors; no user toggle). A class kit registers
`spec:RegisterSelector(key, { spec = "<spec key>", pack = "<built-in pack>" }, function(tab1, tab2, tab3) ... end)`
(Spec.lua stores them in order; specific before general). The condition gets the points per tree and runs in one reused
environment: `talent.<name>.rank` (the kit's talents, the talent walk's ranks), `level`, `max`, `min`, `weapon.size`
(the core gear scan's main hand size, `state.weapon.size`; 0 before the scan; L2128). They run on
login, a talent change and a spec change (SpecializationChanged's pick and SettleSpecChoice), and again when the gear
scan (`ns.updateGear`, PLAYER_EQUIPMENT_CHANGED) reads a new main hand size (`ns.HandSizeRead` calls SettleSpecChoice:
a pack switch, in combat too; a spec rebuild only when the pick's spec differs); until that first read at login no
selector's pack goes back to the default. Never per poll, each
under `pcall`: one that raises counts as false and on `kit.selectorErrors` (the snapshot's `spec:` line shows the count
and the last message; a selector pick shows as `(selector <key>)`). A selector whose spec is unsupported is skipped. The
first that holds picks its spec, unless the player activated a pack for the tree, and, in SettleSpecChoice and again
after
RestoreDefaults (the built-ins exist only then at login), its pack (`ns.SelectPack`) on `profile.specs[id]`:
`packManual = true` marks the player's pick (ActivatePack's callers; cleared by `/hekili priority default`, a toggle back to the default, a delete or retire fallback), and
`packAuto = "<name>"` the pack a selector set. A selector writes only a built-in pack bound to that spec, and only over
the default or its own `packAuto` pick: any other value (a custom priority, `(none)`, a profile's pick from before
selectors) stays. With no selector holding, a pack still equal to `packAuto` goes back to the default; with no points or a
tie (a walk before the ranks arrive, a talent wipe) the last spec settled with points (source `held`) and
its pack hold, unless the player activated a pack for the tree; a first login or /reload with no settle yet falls to
the rule above. One notice says so when a selector switches the
pack, or the spec after the first settle with points (never at login). On a class's first login after the update a one-time migration (`ns.MigrateTrees`, marked in
`profile.specMigrated[<TOKEN>]`) merges the legacy pseudo-spec profile (the client's id, now read for nothing else:
Rogue 1488 and Warrior 1491 read in game; Druid 1483, Hunter 1484, Paladin 1486, Shaman 1489 assumed) into every
supported spec, value by
value; a legacy custom priority stays the choice of the active spec, or of the first supported spec when the active one
is unsupported, and custom priorities bound to the legacy id are rebound to it. Exports carry the spec as a share key
`"<TOKEN>:<key>"` (`"WARRIOR:fury"`), which the importer resolves to this session's id (another class's key is kept
as the string until that class logs in).

**Defensives and interrupts** (owner, L1808: "Defensives and interrupts should always be categorized in defensive and
interrupt displays"). The Defensives and Interrupts toggles are separate by default (`Options.lua` defaults), so an
ability on either toggle shows only in its own display. A spell one line casts for damage and another as a defensive or
a kick gets a second key: the ability field `variantOf = "<original key>"` registers the same spell under its own key
and toggle; the original keeps the spell's IDs, its name and the belief's record (`Spec/Abilities.lua`,
`Tracked.lua`), the options list shows the variant with its toggle's name, and the pack sets each key's cooldown in
the other's handler (Warlock `death_coil_defensive`, Mage `ice_barrier_defensive`, Shaman `earth_shock_interrupt`).
An item's variant (an `item` ability: Hekili_Shared's `<key>_offensive` for a defensive item Protection Warrior casts
offensively) leaves its item's slots, worn list and names to the original (`class.itemMap`), only reading the item's
name and icon. A bar holds the spell once, as the original, so the variant joins the original's `bind`: it shows the original's
keybind and glows its button.
A variant may also name a lower rank (owner L2234: Hekili recommends a lower rank where wowsims casts one on purpose;
Forever's spellbook offers every rank): the ability field `rank = n` says the key casts that rank, its `id` that rank's
spell (Hunter `aimed_shot_rank1`, `serpent_sting_rank4`). The belief still records the cast as the original's and
prices it by its own spell ID (`cast_id`); the simulation's IsKnown caches by the key asked, so a rank key known only
above its rank answers apart from an original with the same `id`; the wowsims replay scores a logged cast of that ID as
the rank key. Its cue is its `caption`, `L["R%d"]` ("R1"), set at registration (`Spec/Abilities.lua`) and drawn by
both styles on the first icon whatever the captions toggle (on a queued icon only with queued captions on); its
options label ends "(R1)". It joins no `bind`: a bar slot holding its
own ID binds and glows the rank key while it is known (`class.rankKeys`, `ResolveAction`), else the original. The
belief takes the rank IDs as `def.rankIds`: a cast of one below the known top rank gets no Cooldown Manager verdict
(`I.AuraOurs`'s `rank`), since the item may not follow that rank; its record runs to its modelled end. At the top
known rank (a Hunter whose best Serpent Sting is rank 4) the cast is the plain spell's and is judged. While the
spellbook is unread no rank is known, so the top is unknown and the cast gets no verdict either.
On-use items (TRK-3, L2193): the worn, unscripted items are two lists (`Engine/Sim/Events.lua` buildUseItemsList):
those whose ability's own toggle is `defensives` are walked by the verb `use_defensive_items` (Hekili_Shared, toggle
`defensives`; translator rule 25 puts its line in every pack under `settings.use_defensive_items_health`), every
other one by `use_items`, so a defensive item never shows without the health threshold.
A separate display whose active priority has no line for it is not walked (`Engine/Sim/Core.lua` `packHasLine`, read
every update: an entry, not switched off, whose ability's toggle, the player's per-ability choice first, is the
display's filter and which the player has not disabled; the engine's internal verbs, `use_items` among them, count for
Cooldowns and for a toggle a player gave an item, a verb declaring its own toggle for that display alone, under the
line's health guard), so the Interrupts display costs nothing until a priority has a kick;
it publishes an empty set, as with its toggle off. A line `health.known` guards whole (`ns.HealthGuarded`, the
detector's sense; the script's `NeedsHealth`) counts only while `state.health.known`: with no health reading the
Defensives display is not walked either.

## 4. `Hekili.Virtual`

`Hekili.Virtual = { State, Events, Prof }` is published by the core (`Hekili.lua`, `Hekili.Virtual = log.debug`) from what the
logger carries: `VS.SetLog` fills `logger.debug`, so the core names no belief internals. It is the probe and debug handle, for example
`/run print(Hekili.Virtual.State.Snapshot())` and ForeverProbe's `Calib.lua`. It is not for content, which has the
facade and the environment names. The boundary scan rejects `Hekili.Virtual` and `VirtualState` in a content file.

## 5. The checks

- `tests/boundary_spec.lua`:
  - strict scan: `Game/`, `Engine/Schema/` and `tests/Game/harness/` (its fixtures excluded) name no ability, aura
    or talent key, no spell ID, and no class or form name that the content registers; the keys are extracted from the
    content at test time;
  - Sim baseline: each `Engine/Sim/` file may hold no more of each content name than `tests/boundary_baseline.lua`
    (a per-token ceiling; regenerate with `tools/boundary_baseline.lua` only to remove a leak);
  - content allowlist: files of the content addons may use only `Hekili:NewClass/NewShared/NewRace` and
    `Hekili.State/Class/Client` and `Hekili:GetLocale`, and contain none of `ns.`, `ns = ...`, `VirtualState`, `Hekili.Virtual`,
    `Hekili.Engine`. Pack share strings and the packs' `Locales/` are data and skipped.
- `tools/locales.py --check` (in `make tools-test`, so in `make check`): every addon's `Locales/enUS.lua` matches the
  keys its code uses, every language file is current, no key is a variable, a translation keeps its English's format
  codes, colours, textures and line breaks, no pack key is translated in a core file, no priority label reads as
  another, and no player-visible literal sits outside `L[...]` (the lint, §9). `tests/Forever/enus_text_spec.lua`
  compares the English text with the golden written at the merge base.
- `tools/check_border.sh` (in `make api-check`): the belief/core border (§1). Comments stripped, no file of `Game/`
  names `Hekili`, `class.`, `state.` or `ns.Output`; no file of `Engine/`, `UI/`, `Options/`, `Integrations/` or `Hekili.lua` names
  `VS`, `ns.VirtualState` or `VirtualStateInternal` except the four calls `ns.VirtualState.Drain`, `.Build`,
  `.SetLog`, `.WindowOp`. Its optional arguments (for the spec) replace the `Game/` scan and add a path to the core
  scan; a path that matches no file fails.
- `tools/check_engine_reads.sh` (in `make api-check`), both directions: the engine files (`Sim/{Core,State,Targets,
  Scripts}`, `Output`, `Registry`, `Snapshot`, `Driver`) name no `HekiliDisplay*`, `ns.UI.` or
  `DisplayPool`, and nothing in `Engine/` names `Hekili.DB` or `.profile` (exempt: `Settings.lua`, comments). UI,
  Options, `Integrations/` and `Hekili.lua` read no `state.`, `class.`, `Hekili.State/Class`, `ns.queue`, `VirtualStateInternal` or
  `HekiliEngine`, `ns.EngineFrame`. The exemptions are anchored to the whole line: `Hekili.lua`'s two definitions, DevTools' generated-text
  line, and UI.lua's own `Hekili.DisplayPool`.
- `tools/check_api_reads.sh`: no file of any addon TOC reads a game API from `tools/api_inventory.txt` except through
  `ns.Facade`. It uses luacheck for bare reads and grep for `_G.Name`; `git diff` guards `api_inventory.txt`. Only `UI/Truth.lua`
  reads `Facade.Display`, the display class (raw, possibly secret answers for a widget; Modern display spec §4); given
  file arguments it checks only those.
- Headless gates: `make test` (everything except the tagged gates), `make test-fast` (skips `#slow`), `make test-loop`
  (the 20-fight Arms loop and its `Arms solo:` line), `make test-party`, `make test-druid` (about 190 s), `make test-rogue` (the
  20-fight Rogue gates, about 320 s), `make test-paladin` (the 20-fight Paladin gates, about 150 s), `make test-shaman` (the 20-fight
  Enhancement gate, about 60 s), `make test-hunter` (the 20-fight Hunter gates), `make test-wowsims` (the `#wowsims`
  replay and leveling gates alone; `make check` runs them in its `#slow` tier), `make gate` (`make check` then all
  seven loop targets in parallel, one process each: the merge gate in about a third of the serial time), `make bench`
  (ms and bytes per Update and per UNIT_COMBAT; reported, not gated). `make check`
  runs lint, format, type check, `make test` (one process per spec file, in parallel), syntax, `api-check`,
  `packs-check` (`make wowsims-packs` and `make packs` leave `src/` unchanged) and `tools-test`.

## 6. The pack pipeline

Default priorities are written as SimC text: `src/Hekili_<Class>/APLs/<Pack>.simc` (leading `#` lines are the
description) and the manifest `src/Hekili_<Class>/APLs/packs.lua` (`{ class = "<TOKEN>", packs = { ... } in block
order, specs = { [<Pack>] = <spec key> } }`; each pack's payload gets `spec = "<TOKEN>:<key>"`, a pack without a spec
key errors). An optional `imports = { [<Pack>] = { from = <Pack>, as = <prefix>, aura = <key> } }` merges the other
pack's own lists in at every build as `<prefix>*` (default -> `<prefix>`, precombat -> `<prefix>_precombat`), called
first in default and precombat while `buff.<key>.up`, the host's own lines there gaining `!buff.<key>.up` (the Druid's
form-following Feral and Guardian packs); the payload's text is then the merged lists. The TOC lists
neither, so WoW never loads them, and `.pkgmeta` leaves them out of the zip. `make packs` runs
`.lua/bin/lua tools/make_pack.lua write <class>` (`lua5.1` without `.lua/`) for each manifest. It parses the text, serializes and encodes it as the share
string `RegisterPack` takes, and rewrites the generated `RegisterPack` blocks in `src/Hekili_<Class>/<Class>.lua`.
`lua5.1 tools/make_pack.lua decode <string>` prints a share string back as SimC. The pack version is the class's date
times 1000 plus a checksum of the text, so any text change reloads a saved profile. `make packs` on a clean tree is a
no-op (`tests/Forever/make_pack_spec.lua`), and encode then decode returns the normalized text. `make check`'s
`packs-check` runs it and fails on any diff in `src/`.

**The wowsims.com packs.** Every default priority is generated (the user's rule: no hand-built lists): one
`<Spec> (wowsims.com)` pack per supported spec, wowsims/forever's own APL translated to the fork's keys. A recipe
`tools/wowsims/specs/<class>_<spec>.lua` names the wowsims build (race, gear, talents, options; `tank` and
`healingModel` for a tank) and the translation data (`map`, `auras`, `focus`, `requires`, `exclusive`,
`executePhase`, `leveling`); `make wowsims-export SPEC=<spec>` writes its request and wowsims's debug log under
`tests/Forever/wowsims/`, both checked in; `make wowsims-packs` translates the request's APL
(`tools/wowsims/apl.lua`, `M.translate`, 16 rules in its header: entries, omissions, ON/OFF switches as settings,
keys, the leveling guard, constants, ICDs, exclusive refreshes, distance, unresolved reads, automatic cooldowns from
the log, `strictSequence`, maintenance debuffs, option-selected casts) into `src/Hekili_<Class>/APLs/<Pack>.simc`, its header listing the
switches its lines read and every omitted entry; `make packs` then writes the RegisterPack blocks as for any pack. Each class file registers
its switches (`spec:RegisterSetting("wowsims_<name>", ...)`, per spec) and names the pack as its spec's `package`.
The author's guide is `docs/dev/wowsims-packs.md`; the gates and numbers are in `docs/dev/layout.md`.

**Retired packs.** `kit:RetirePacks({ "<Old>", ... })` (`Engine/Schema/Spec.lua`, into `class.retiredPacks`) names
built-in packs a class no longer ships. At `Hekili:RestoreDefaults` a saved built-in of that name leaves the profile
(a user's own pack of the name stays), every spec that chose it falls back to its `NewClass` default
(`ns.DefaultPackage`), and the login notice says it was retired (`tests/Forever/retired_packs_spec.lua`).

**Lists.** A pack's lists are `default` (the `actions=` lines) and any named list; `precombat` is optional. Without
one (every wowsims list with no prepull actions, and make_pack writes none), `Hekili:GetNextPrediction` starts the
default list from the forecast window `state.delayMax` as it would after an empty precombat pass
(`tests/Forever/apl_entry_spec.lua`).

**Time to die.** Target health is secret on Forever, so `Engine/Sim/Targets.lua` keeps no per-GUID tracker (upstream's,
never fed here, was removed: L1703) and the target's estimate and the joined plates' (§3, Time to die) are the only ones: `fight_remains`,
`longest_ttd`, `target.time_to_die` and `target.time_to_pct_N` answer from them as §3 says, or "unknown": `FOREVER`,
3600 s, a fight that never ends soon, a grey (trivial) target's too (wowsims's `remainingTime` has no trivial case).
Everything else stays unknown: another unit's time to die (a joined plate's aside) and a bare `time_to_pct_N`. The swap counts
(X5 H-MT3): `GetNumTTDsBefore(x)` (= `GetNumTTDsWithin`) counts the members of the forced count's own pass (unheld, as
`cycle_enemies` reads the count, L709) with a live estimate at most x, by the join's per-member reads (seed rule, 1 s hold,
slots tracked in combat), and those a fact ended (plainly dead, plate gone, watch gone) as 0, so a kill leaves the swap
count as it was; `GetNumTTDsAfter(x)` is the rest of `active_enemies` (unknown members included). One enemy, no library
or `bandOff`: 0 and `active_enemies`, as before. The health-percent counters answer 0. A priority may read them without a load warning (none is written for any
token); wowsims's `remainingTime` maps to `fight_remains` with that deviation. `fight_remains_known` and
`target.ttd_known` (State.lua, X2) are true only while `longest_ttd` / `target.real_ttd` hold a real estimate (not
`FOREVER`, not a dummy's assumed 180); the translator guards a long-fight claim with them (tools/wowsims/apl.lua rule 10).

**Resource bands.** While a power's hidden-value band is live (`Game/State/Sources/Bands.lua`, channel r >= 1: the 1%
cell in points, cut at the priority's points), `Game/State/Families/Resources.lua` (`applyBand`) takes it as a ceiling,
a floor and the clamp of the estimate; one at most a point wide is an exact read, a disjoint one wins both ends, any
ends the rest assumption, and none sets a cap mark. The drain's order is the precedence: events, the plain read (which
wins its drain), the band, then the usability answers, which always win (owner L1675): the rungs stay on, an answer is a
bound with no flip pin, and only the side it contradicts yields (a yes at c: hi is the
higher of c and the band's top; a short answer at c: lo is the lower of c - EPS and the band's low end). An
exact band counts as readable only in the swing forecast (`predict`, `VS.SwingPending`: there once it is stamped at
or after the swing, or `I.bandShows[r]` has passed since it; until then the swing pends). An event of ours after the
band's stamp (a spend or gain, a swing's step, a periodic tick) steps forward from it: the band is held until it
moves or `I.bandShows[r]` has passed (`h:Latency()` plus the client's own delay, per resource: `I.BAND_MARGIN_MANA`
0.2 s for mana, measured; `I.BAND_MARGIN` 0.05 s for rage, energy and the aura stacks); a refund holds nothing. A spend also holds a newer band whose low end has not fallen (the display may trail the
cast), and a gain the band already rose by within `I.BAND_MARGIN` holds nothing, adds nothing to lo and excuses no
short answer (the display may lead the cast). A hit on us is no such event (owner L1723, which narrows L1673): its rage shows at the damage and a
melee row trails that by 0.39-0.57 s, so while a band is live the row, and a reaction's gain at it, moves nothing and
holds nothing (the taken rate's bin still counts a plain amount's), and rage per hit is not learned. Regen is measured
between two true crossings (the low end rose to the last top) with no known change between (so never from percent
bands, widened at both ends, nor from regen that passes more than a cell between two stamps, as 10 a second polled less
often than every point; the flip pins that measured it are off while a band is live), the step scale from a band change
covering exactly one landed swing (L1673): never with an event within `I.BAND_MARGIN` after a stamp at either end, nor
with a wound row on us, or any row whose `taken` pays, up to `I.TAKEN_ROW_LAG` (0.6 s) past it. A pair's start is read
at its whole point (the start band's low end rounded up), so the bar's integer rounding sits on the value side and one
`band.stamp` (0.15 s) covers a stamp's lateness at either end. On a slot with the five-second rule, a pair that may hold
the first server sync after the rule's end (it ends after the rule's end and starts before that end plus `regen.sync`,
2.133 s) keeps the spirit part's estimate and at the call may only lower its floor or raise its top; it still teaches
the part's deviation and read-high, so a later clean pair may narrow the range again. Keeping those as they were hid
nothing and left the rule-end regen step on an unlearned floor (Survival Turret shipped loOver 4 -> 16; keeping the
larger, default 181 over its floor 168); the step is L2124's (REGEN), which revisits the spread once it models the step.
A power that reads
plain in combat releases its watch when combat ends; where the library has no max the watch is a percent one, a point
wider each side, logged only once the belief read that max plain. With no live band everything below runs as without
the library.

**Resource reads in the sim.** Each pool's sim state (`Engine/Sim/State.lua` `mt_resource`, built in
`Engine/Schema/Spec/Regen.lua`) carries three streams moved by the same forecast slices: the estimate (`current`,
`pct`, `timeTo`), the floor (`lo`, `pct_lo`, `timeToLo`) and the ceiling (`hi`, `pct_hi`, `timeToHi`), each with
its own cache of reach times. Press gates and costs read the floor, and so does every shipped priority line, on both
sides, with one exception: translator rule 29 (X3, L2316) reads the ceiling for an "at most N" comparison of a pool
against a number or a setting on a line whose own action `M.CEILING` (`tools/wowsims/apl.lua`) names under that pool:
the energy refills Shank, Thistle Tea, Adrenaline Rush and Shifting Power (Rogue x3, Feral); a custom line may read
`.hi`/`.pct_hi` itself.
`Engine/Sim/Scripts.lua` gives a bound's "at least" comparison its reach on that bound's stream (`timeToLo`,
`timeToHi`) and leaves an "at most" one on the generic fallback, as an at-most read turns true only at a spend; a plain
pool line's end (the comparison negated) reaches on the same stream. `Engine/Sim/AplThresholds.lua` watches the same
band points for either bound.

**Player health.** The client hides the player's own health (`UnitHealth`/`UnitHealthMax("player")` secret in combat, owner L1461,
and `UnitHealth` out of it too on live, L1710, as the headless fake client answers): `health.pct`,
`health.current`, `health.deficit` read the plain value whenever the client answers one and, while the answer is secret, the hidden-value library's live 1% band
(`Game/State/Sources/Bands.lua`, channel 0): its middle, so a whole-number threshold answers as the true value does
(`Game/State/Families/Player.lua`; a plain read of the same drain is exact and wins). With no live band (the library
absent, priming, unavailable, `Hekili.bandOff`) the secret answer reads full, never a stale read from before the pull,
and the facade's row never hands the core a secret. A band lost while its watch still works (`I.bandOK`: a re-prime
after values that moved on every frame) holds its last reading for `I.HEALTH_HOLD` (1 s from the last drain it was
live; owner "Hold last reading", L1805), then reads full; `I.healthHolds` and `I.healthSnaps` count both. `health.known`
(Facade.Known, §1) is true exactly while the estimate is a reading. One check decides whether a line reads the
player's health (`health.<field>`, `stat.health`, `stat.health_pct`, `stat.maximum_health`, `group_health`,
`raid_health`, `at_risk`) without `health.known&` guarding its whole condition
(first, the rest one group or free of a top-level `|`): `ns.HealthUnguarded` (`Engine/Sim/AplThresholds.lua`). A custom
priority's line that does is warned once a session at load, naming the priority, list and line (`Hekili:LoadScript`,
`Hekili:Print`; owner L1808: "yes add the health.known warning but dont for the others since we model those": a power
line reads the model, no warning); the translator, which loads the same file, keeps every wowsims entry reading
`currentHealthPercent` or `currentHealth` under `health.known&` (its rule 23, owner L1805) and refuses any emitted line
that fails the check.

**APL line options.** `make_pack.lua` and the in-game importer accept these on a line before `if=` (in the tool,
an unknown option or a non-numeric value errors; `unparse` writes them in this order): `name=<list>` (for
`call_action_list`/`run_action_list`), `use_off_gcd=1` (recommendable off the GCD) and `focus=N` (a priority tier, 1
highest; the record carries `focus = N` and the timeline shows it in the now circle ahead of time, below). The tool
refuses 0, negatives and non-integers; the in-game importer drops `focus=0` (off) and warns on and drops anything that
is not a whole number; the priority editor's Focus Tier slider sets it (0 is off). The tier is per line, not per
ability. The packs' rage dumps are always tier 2 (Heroic Strike and Cleave in the Warrior packs, Maul in Guardian);
Feral tiers Shred and Claw 1 and Rip and Rake 2.

Four more, from the tbc branch's `label` (no shipped pack uses them): `label=<text>` puts the text on the pick's
record as `label` (the displays draw it on the icon, top centre), `label_if=<condition>` keeps it only while the
condition holds; `icon=<texture file ID or texture path>` puts a second icon on the record as `iconOverride` (a file
ID, a number; `texture` is never changed), `icon_if=<condition>` likewise. A bare number is a texture file ID, used as
given and not checked (the client cannot tell a missing file ID: its `SetTexture` returns true and draws a blank
icon). Anything else is a texture path, resolved once when the line's script loads (`textSource` in
`Sim/Scripts.lua`, through `ns.Facade.GetFileIDFromPath`) to its file ID; a path the client lacks gives the line no
override and one warning (the Warnings log, the snapshot's `### Warnings`) naming the line (`pack:list:index`, the
action) and the value. Spell IDs are not supported (owner 2026-11-12). Without its `_if` each always applies; an
error in any of them leaves the field nil. Core evaluates them at each pick (`markPick` in `Sim/Core.lua`), in that
queue slot's state; the value is taken verbatim (Scripts.lua's `text` modifier type), so it may not hold a comma.
Both default renderers draw the record's icon through `ns.UI.SetRecTexture` (UI.lua): `iconOverride` when set, else
`texture`. A style that ignores overrides sets `texture` itself. Example: `starfire,label=R6,label_if=mana.pct<20`.

**Pure variables.** Purity is explicit: `variable,name=<v>,pure=1,value=<expression>` is a pure variable when it is
enabled, has no `if=`, `value_else=` or `op` other than `set`, is the only line of that name in the pack, and sits in
`default` or a list reached only by enabled calls with no `if=` or `strict_if=` from `default`, and its value does not
read itself (directly or through other pure variables). A `pure=1` line that breaks a rule raises a `Hekili:Error` at
load naming the line and the rule, and is read as a stock variable; a line without `pure=1` is always a stock variable.
`scripts:MarkPure` in `Sim/Scripts.lua` keeps the pack's map (`PackInfo[pack].pure`): at `LoadScripts`, after the
priority editor moves a line (`SwapScripts`), and when one `variable` or list-call line is reloaded
(`Hekili:LoadScript`; a change in which names are pure, or in a pure value, reloads the pack's lines).
A read `variable.<v>` calls its compiled value in the reader's own state: no cache, no registration (`Sim/Core.lua`
skips the line in the walk), no string built (`state.variable` in `Sim/State.lua`; under a debug snapshot it logs the
value and the expression). The reader's recheck times are its value's (`recurseRechecks` follows it), never a time of
the bare read; `state.recheck` joins a line's own times with those of every variable it reads into one compiled
function of their distinct comparisons (once per load), so a comparison repeated across a pack's variants is
evaluated once. The time-sensitivity of a line reads through it. It is the expression written in the reader's place
in what it reads and when, with these limits: the value is compiled as a value (`EmulateSyntax`'s numeric mode, so a
boolean expression must compile the same both ways: the wowsims packs' do, `tests/Forever/wowsims_pin_spec.lua`); a
pure read does not make the reader a window reader (`ReadsWindow`: its own text only); a comparison of the read
(`variable.<v><=x`) keeps the inherited recheck of a variable time; and the value ignores the list calls that reach the
line (a stock variable is evaluated under its line's call conditions): the placement rule keeps a pure line out of
conditionally called lists. Any other `variable` line keeps the inherited Hekili path (registered per walk, cached per
`query_time`). The wowsims translator emits `pure=1` variables for its large shared conditions (`tools/wowsims/apl.lua`
rule 1: never a text that reads a window or the target's range), so no line exceeds Lua 5.1's limits;
`tools/make_pack.lua`'s import leaves a host's `pure=1` lines unguarded and moves the source's into the host's
`default` (the imported lists are entered under the form's condition); stock `variable` lines are guarded and stay in
their list.

**A compiled text that raises** (a division by zero in the game, a value that is missing for a moment) costs its own
line only (`Sim/Scripts.lua`): `CheckScript` answers false for that evaluation and asks again at the next,
`scripts:RecheckTimes` gives no times (a joined recheck falls back to its parts until the next load), a channel's option
never breaks the channel, and a raise while a line compiles gives that line an `Error` and loads the rest (but a
division by zero in the load's own run of the text is none: a stack count is 0 then, not in play; the text with `*` for
`/` and `%` is run in its place, so a line compiles to the same whatever its divisor was). A line that holds the
ones below it (`pool_resource`, `run_action_list`) does not hold them meanwhile. `scripts:Fault` counts every raise
(`scripts.Faults`), marks the entry (`script.Fault`, apart from the load's `Error`, which switches a line off), logs each
message once and tells the player once per priority and load; a recheck or a channel's option is not told in chat, since
its entry still counts. Nothing may yield inside these calls: the client's Lua cannot yield across `pcall`.

**Pre-pull guards.** Upstream Hekili walks `precombat` before `default` on every refresh and skips its non-essential
entries once `time > 0`; out of combat it is a plain priority. The fork keeps it so (owner ruling 2026-10-21: "a guard
against recasting"; the player decides when to press): the engine holds no schedule and no per-episode state, and a
pre-pull line shows whenever its purpose is unmet and its ability is ready (a guard that releases inside the
forecast window shows the line ahead with its wait, as any line does). The purpose is written into the line: the
wowsims translator (`tools/wowsims/apl.lua` rule 1) keeps wowsims's `doAtValue` order and gives each pre-pull cast
one guard derived from what its ability's handler does (run once in the kit's stub state with the verbs recorded):
`!buff.<key>.up` or `!debuff.<key>.up` for an aura of its own key (none when that aura is no longer than the
cooldown, which already hides it: Bloodrage), `!totem.<element>.up` for a totem, and none otherwise (Charge and
Intercept: their own usability and cooldown). Two lines whose handlers remove each other's aura (seals) form a group:
its first line waits for no member to be up
(`!buff.seal_of_command.up&(!action.seal_of_the_crusader.known|!buff.seal_of_the_crusader.up)`), later ones for their
own, so the first is cast only when neither is up and the later one replaces it. `prepull_at` (the retired
once-per-episode schedule) is gone: `make_pack` refuses it and the in-game importer stores it inert.

**In precombat.** Being in precombat is a property of the walk, not of a list's name: `GetPredictionFromAPL` sets
`inPrecombat` while it walks the precombat list and every list that list calls or runs (at any depth; saved and
restored around each list, so the caller's value returns after), and the in-combat filter reads it. A list the precombat list calls (wowsims's "Pre-pull: Move" becomes `pre_pull_move`) is skipped in combat
like precombat itself; the same list reached from `default` is not (`tests/Forever/precombat_calls_spec.lua`).
Upstream Hekili checks the name alone, so a called list leaked into combat.

## 7. Display styles

A display style draws one display's recommendations. Each display names one in `displays[id].style` (nil or unknown:
classic; unknown also gives one notice per display and name). Styles live in `ns.UI.Styles` (`UI/Styles.lua`); the
built-in ones are classic (`UI/Styles/Classic.lua`, Hekili's icon row) and timeline (`UI/Styles/Timeline.lua`: now and
next cells and a time lane; below). Each display binds its own style, so Primary can be timeline while Cooldowns stays
classic; choosing another in the options rebuilds the UI, which calls the old style's `Clear` before the new one's
`Build`.

**The public door.** Another addon (a UI pack, `## Dependencies: Hekili`) registers a style with
`Hekili:RegisterDisplayStyle(name, impl)`, the same call the built-in styles use. `impl.api` must equal
`Hekili.DisplayStyleAPI` (now `1`); it is bumped only when the interface or the record fields below change, and a
mismatch is refused with one notice. A name that is a core display field or option tab (`style`, `enabled`, `numIcons`,
`main`, `queue`, `visibility`, ...) is refused the same way; the call returns `false` when refused, `true` otherwise. A
dependent addon registers after Hekili's `OnInitialize`: its `defaults` are then registered with AceDB again so every
display gets `displays[id].<name>`, the options tabs are rebuilt on the next open, and the displays are rebuilt, so a
display whose profile already names the style binds it.

| Member | Called | Does |
|---|---|---|
| `api` | registration | the interface version it was written for |
| `label` | dropdown | the name the style dropdown shows; the options group itself is always titled Style |
| `defaults` | registration | optional; the template of `displays[id].<name>` |
| `needs` | subscribing | optional; `{ alts = true }` asks the engine for `recs[1..2].alts` (below), which costs extra simulation passes; read from the bound style table on every subscribe, which the display's alpha check repeats about every 0.5 s while it is shown, so a change applies within about 0.5 s |
| `NeedsFor(id, conf)` | subscribing | optional; when present core asks it instead of reading `needs`, for that display's needs table (return preallocated tables: it runs on every alpha check); Timeline answers `needs` while `alts.enabled`, else no needs |
| `Build(d, conf)` | every `BuildUI` | creates or reuses (`d.styleFrames[name]`) its frames on `d`; returns the button list (may be empty) |
| `Draw(d, conf, out, status)` | on a drawing frame: a publish or the 0.25 s pulse | draws `out` |
| `Tick(d, conf, out, now, elapsed)` | every frame, before `Draw` | timers, flashes, range |
| `OnGameEvent(d, conf, event, ...)` | every display event, after core's alpha and keybinding handling | |
| `Clear(d)` | style switch, deactivate, and every unsubscribe (the display's alpha drops to 0: combat-only visibility, mounting, vehicles, barber shop, pet battles) | hides everything it shows; `Build` is not run again after an unsubscribe, so `Draw` must re-show what `Clear` hid on the next publish (as Timeline's `reveal()` does) |
| `Perimeter(d)` | config mode | left, right, top, bottom frames for the mover backdrop, or nil |
| `UpdateKeybindings(d)` | keybinding changes | |
| `Options(id, conf)` | building the options | the style's tabs, new tables each call; they land in one group keyed by `name`, so their options resolve to `displays[id].<name>.<option>` (keys flat and unique within the style) |

**Button providers** (`Integrations/Buttons.lua`, wiki Integration-Button-Providers). The inbound twin of the style door:
`Hekili:RegisterButtonProvider(name, impl)` (`impl.api` = `Hekili.ButtonProviderAPI`, now 1; `impl.Scan(add)`; optional
`priority`, default 50, and `replaces`, provider names skipped while it is registered), `Hekili:UnregisterButtonProvider`,
`Hekili:ButtonsChanged()` (a flag; one scan 0.2 s later). The registry listens to PLAYER_ENTERING_WORLD, SPELLS_CHANGED and
spec/trait changes; bar and binding events belong to the providers. One scan calls each provider's `Scan` under pcall
(first error to `geterrorhandler()`, partial entries kept; a provider registered during the scan is scanned from the next
one; one removed during it is skipped if its turn has not come) with one shared `add(button, kind, id, binding, page,
class)`: `kind, id` resolve through `ns.ResolveAction` to an ability key (a provider's macro index or name: the macro's
spell, else its item, never an ability that shares the number or name; an action slot's `"macro"` answer, on Forever
its spell's ID, is looked up as an ability first), so the glow map (`Buttons.map[key] = { n, button... }`,
`Buttons.version` bumps only when a list really changed) and the keybind table (`ns.hotkeys` = `Hekili.KeybindInfo`:
key -> `upper`/`lower`/`pad`/`console`, each page -> text) come from one walk. `binding` is the raw key (nil: glow only;
false: claim the slot with no key); `class` nil is a keyboard key (`ns.BindingText` formats it, once per raw key),
`"pad"` gamepad key names (`ns.Gamepad.Text` draws the pictures in the controller style), `"console"` text kept as given
(`Buttons.consoleBy` names the provider that gave any; the options' controller-texture group and `GetBindingForAction`
read it); another class's binding is ignored. A keyboard `action` entry with a binding claims its slot, and a strictly
lower priority's keyboard key for it is dropped (equal priorities both count); pad and console keys neither claim nor are
dropped. `page` nil = 0, "on screen now", which `GetBindingForAction` checks first (after the per-ability override and
the gamepad pick, `Pad.Pick`, which also starts at page 0). The keybind half runs only with a valid spec; each store also
copies the page to the ability's `bind` aliases, and the scan ends by copying every key onto them again and calling
`Hekili:SetupPetBasedTargetDetection()`. `ns.ReadKeybindings` and `BarGlow.Rescan` run the scan synchronously. Zero
allocation per rescan once the layout has been seen, for keyboard keys (`tests/Forever/button_providers_spec.lua`);
gamepad pictures and console text are made again each scan (they follow the controller style).

**Dogfood rule.** Hekili's own bars are providers registered through the public call, each in its own file
(`Integrations/Buttons/{Blizzard,Gamepad,Bartender4,Dominos,ElvUI,ConsolePort}.lua`), written as an outside addon would: only the
public members (`RegisterButtonProvider`, `UnregisterButtonProvider`, `ButtonsChanged`, `ButtonProviderAPI`,
`IsForever`), `ns.Facade` for the game and `ns.RegisterEvent` for events. `tests/boundary_spec.lua` enforces it (with
fixtures), loads each file against a stub `Hekili`, and keeps bar-addon names (`BT4Button`, `ElvUI_`, `DominosFrame`,
`Bartender4`, `BarSwap`, `ConsolePort`) out of `src/Hekili` outside `Integrations/Buttons/`, with no exemption. The
gamepad bars' storage-slot walk and ConsolePort's bindings are providers too (key classes `"pad"` and `"console"`, the
optional 6th `add` argument, API still 1); core keeps only the formatting (`Pad.Glyph`/`Text`/`Pick`/`Is`, `Pad.Slot` the
layout). A built-in that needs more than the public contract forces a public addition. Hekili's own outbound consumers likewise use the public listener.

**Timeline zones.** On each publish the press record is record 1. With `focusEnabled` (default on), a record is
flagged when `focus` is a tier (N >= 1), and the focus record is, among the flagged records due within `focusHorizon`
seconds (default 2, never past `horizon`; record 1 always counts), the lowest tier number and, within a tier, the
soonest (`FOCUS_BEST_TIER` in Timeline.lua). One focus per display, and it alone takes the now circle: record 1 with
the press look, its countdown, extend sweep and the `focusPendingColor` ring while it still waits (the GCD, a cast,
its cooldown) and the gold `focusColor` ring (or `focusReadyStyle`'s glow or full-colour Gold Ring) from the frame its
`exact_time` arrives (within 0.05 s, with no publish needed), or a later record with a countdown, no keybind and the
`focusPendingColor` ring; with no focus record the now circle is empty. The next box draws the first record other than
the focus record, and the lane every other record at its time: a flagged record that is not the focus keeps its place
and look. `nowFallback = "press"` keeps the earlier rule: record 1 never counts as focus, a focus record (by the same
tier rule) takes the now circle and record 1 the next box, else now, next and lane draw records 1, 2 and 3... Every
"key to press" affordance (keybind, glow, flash, range, cast highlight, targets, alternatives, pause overlay, extend
sweep) sits on the cell drawing record 1. With `oocPinned`
(default on) and out of combat, lane positions, countdowns and the focus test use `rec.time - recs[1].time` instead
of the clock, so the display holds still between updates; the lane never draws left of its first mark. With `oocTimers` off
(the default) and out of combat, the now and next cells show no cooldown sweep and no zone shows an ETA.

**Shared option builders.** `Hekili.StyleOptions` (`Options/StyleOptions.lua`) builds classic's tabs for any style's
subtable: `keybindings`, `captions`, `border`, `range`, `glow`, `flash`, `delays`, `targets`, `indicators` as
`(styleKey, zones, order, id, conf)`, `icon(zone, order, id)` and `defaults(groups, zones)` for the matching
`defaults`; the engine's range, flash and keybinding reads take the bound style's group (`Hekili.Engine.StyleGroup`),
classic's when the style has none. Later zones get their own prefixed blocks (`nextFont`); only classic marks its
zones `legacy = true`, which keeps its queue's `queued*` keybinding fields behind `separateQueueStyle`.

**Config.** Every style owns one subtable, `displays[id].<name>`, filled from its `defaults`; classic's is
`displays[id].classic` too (`Hekili:RunOneTimeFixes` moves an older profile's flat classic fields under it on every
load). Core fields (`numIcons`, `enabled`, `style`, position, `visibility`) stay on the display table. No style reads
another style's subtable. The engine and the resolve read the shared groups (range, flash, keybindings) through
`Hekili.Engine.StyleGroup`, the bound style's group or classic's; only the classic migration, a few classic options
and the display reset in `ChatCommands.lua` name `classic` directly.

**What a style may read.** `conf` is the whole display table: core fields and its own subtable `conf[name]`.
`d.styleState` is per-display scratch shared by every style the display has bound; state of the style's own goes on
`d.styleFrames[name]`. `out` is
`Hekili.Engine.Output[id]`: `out.count`, `out.version`, `out.acts` (the `Output.Acted` count at the last publish) and `out.recs[1..count]`, each record with `actionName`,
`actionID`, `texture`, `caption`, `indicator`, `focus`, `label`, `iconOverride`, `keybind`, `offGCD`, `time`, `exact_time`, `delay`, `since`, `wait`,
`resource_type`, `resources`, `cost` (the amount of `resource_type` the pick spends; a fractional spend is multiplied by the resource's maximum),
`busy` (seconds the pick keeps the player busy: its GCD, or its cast when longer), `script`, `list`, `action`, `pack`,
and `alts` (`alts.n` entries of
`actionName`, `actionID`, `texture`, `action`, `list`, `bound` = `"lo"` or `"hi"`: the pick with the gating resource
at the belief's low or high bound, when it differs from the record's own, sorted by APL entry; filled for records 1
and 2 only while a subscriber's style declares `needs.alts`, otherwise `n = 0`); `status` is `Output.status`. `d.resolved[i]` (`UI/Resolve.lua`:
range, usable, desaturation, delay, targets, glow per record) is the place to read those instead of asking the game
again. `ns.UI.Resolve` runs only on drawing frames, before `Tick` and `Draw`, so a `Tick` that reads `d.resolved` sees
values up to 0.25 s old. A style never reads `state.*`, `class.*`, `Hekili.State`, `Hekili.Class` or
`HekiliEngine`: `tools/check_engine_reads.sh` enforces it inside Hekili, and an external style must keep it by
convention. Draw and Tick allocate nothing after the first publish, and `Clear` must leave none of the style's
frames shown.

**The Modern layer.** A core per-display toggle, `displays[id].truth` (`enabled`, off by default, and `swipes`,
`edge`, `confirm`), with its own core tab ("Modern", key `truth`) on every style. While `truth.enabled` is on,
`bindStyle` sets `d.truthOn` and attaches `UI/Truth.lua` to the bound style's buttons, and core calls `ns.UI.Truth`'s
`Build`, `Tick`, `Draw`, `OnGameEvent` and `Clear` right after the style's own member (and `Clear` before a rebuild);
with it off nothing of Truth runs (decision M2, the owner's 2026-10-29 layer design). No style wraps another, so "No
style reads another style's subtable" holds with no exception: Truth reads only `conf.truth`, the buttons, the
records and `d.resolved`. It reads the optional **button contract** (`UI/Styles.lua`): `b.recIndex` (the record the
button draws, 0 for none), `b.isFocus`, `b.Cooldown`, `b.round` (and `b.timersHidden`); it is optional so
`DisplayStyleAPI` stays 1 (M12), and a style without it gets no overlays. Truth is the only reader of
`Facade.Display`. This plan's rulings (Modern display phase 1):

1. Proc confirmation from usability: Truth asks `C_Spell.IsSpellUsable` itself (Resolve keeps only
   `insufficientPower`); the edge dims on `not isUsable`, and the confirm mark is the overlay glow (`r.glow`) on the
   next and focus icons only, never on a dimmed icon (dim, never promote).
2. `Output.Acted` has no getter: Truth reads `out.acts` and `out.version` from the published table; no engine change.
3. Display rows are untraced: a `Facade.Display` row is the raw function, so no secret sits in the trace;
   `Facade.QUIET` is unchanged.
4. The GCD rule and the swipe source together: the real cooldown shows only while `isActive and not isOnGCD`; the
   fetch passes `ignoreGCD = not press` (the press button is the one with `recIndex` 1).
5. Names: `displays[id].truth.enabled`, the tab key `truth` (label "Modern"), `d.truthState`, `d.truthOn`; the
   contract names `recIndex`, `isFocus`, `round` and the existing `Cooldown`.
6. Core calls Truth through `ns.UI.Truth.<member>` at each call (no local cached at load), so the TOC order does not
   matter and a test can count the calls.

**Steady icons (always on, no setting; owner 2026-11-07).** `Output.Publish` holds a slot when its shown icon and
the new one are both countdowns (due more than 0.05 s
out) with different names and the raw set has had the new one in that slot for no more than `Output.hold` publishes
(1 for players; each update is about 0.1 to 0.2 s): an icon the engine keeps shows
at most `hold` publishes late. The shown record table moves into the new set and the new one into the old, so the
hold costs no copy and no allocation (`streak[i]` is a preallocated counter), and `out.held[i]` says which slots are
held (the snapshot marks them `(held)`). A ready icon on either side and the first publish after our own cast start
or success, channel end or swing queue change (`Output.Acted`, from the engine's own cast and
`CURRENT_SPELL_CAST_CHANGED` handlers in `Engine/Sim/Events.lua`) show at once, so
what is pressable and when never changes. `Output.steady` (true) and `Output.hold` (1) are module fields no profile
reads (an old profile's saved `steadyIcons`/`steadyHold` are ignored); only the headless harness sets them per instance
(its measurement arms). Styles see only the held records and need nothing. Known limits: a held cell keeps the previous
publish's `time` (one poll off in Timeline's out-of-combat pinned mode), and for some publishes the same icon can
show in two slots when a held slot's icon is the next slot's new icon.

## 8. Follow-ups

- **Belief annotator** (needs its own short design): `Game/Annotate.lua`, registered with `ns.Output.Annotate`. Per
  record: the gating resource's est/lo/hi at the record's time, the basis of the usability read (observed, pinned or
  modelled, plus the event), the band width relative to cost as a confidence, the gating aura or cooldown and its basis,
  and the GCD kind. It fills `rec.belief`, which exists and is cleared by `Begin`.
- **In-game checks owed after the merge** (the user): a full client restart; the four `mklink` lines in `layout.md`;
  that `LoadAddOn` from inside Hekili's `ADDON_LOADED` loads `Hekili_Shared` then the class pack (the spike did not
  test this path; see `docs/research/2026-10-17-content-addon-spike.md`);
  icons, minimap and compartment entries, the pack editor, `/hekili snapshot`, combat alpha, a spec swap, the minimap
  position surviving `/reload`, and a third class (neither Warrior nor Druid) seeing the "no Forever pack" notice.
- **Time to die of more than the target** (§3, Time to die): plates are joined (X5 H-MT2) and the target-swap counts read
  them (H-MT3); still to come: 1% plate steps and boss tokens (L1903).
- **ForeverProbe**: `Hekili.VirtualState` became `Hekili.Virtual.State`; update its calls.

## 9. Localization

Every piece of text a player sees is `L["English text"]`. The key is the English itself. Each addon with text is its
own AceLocale-3.0 app (`Libs/AceLocale-3.0`, Ace3 Release-r1403), named after its folder: the core's table is `ns.L`
(`local L = ns.L`), a pack's `local L = Hekili:GetLocale("Hekili_<Class>")`. The shared content's is `Hekili_Shared` (L1808: the
Healthstone's and the healing potion's names while the client has not cached their item). Separate apps keep a pack's strings out
of the core (core-is-generic) and stop one key meaning two things (the core's "Combat" and Rogue's spec).

- **The locale block.** `Locales/enUS.lua` loads first: written by `tools/locales.py`, every key `L[key] = true`
  under `NewLocale(app, "enUS", true, true)` (default, silent; `silent` counts only on an app's first `NewLocale`, so
  people never write that line). Then one file per language (`Locales/zhCN.lua`: `NewLocale(app, "zhCN")`, `if not L
  then return end`), which fills the table only on its own client. The core's `Locales/Locales.lua` loads last and sets
  `ns.L`. Silent means a key no table holds answers itself, so a line a language has not translated shows in English
  and no error fires; missing keys are caught statically instead. AceLocale reads the client's `GetLocale` (enGB is
  enUS); headless, `fake_api` answers `enUS`.
- **After changing any text, run `python3 tools/locales.py`.** It rewrites every addon's `enUS.lua` and language
  files: translations kept, new keys added as commented placeholders grouped by the file that first uses them,
  translations whose English is gone moved to a "No longer used" section. A pack's language file created empty starts
  from the core's translations of its keys. `--check` (`make tools-test`) fails on any difference and on the problems
  §5 lists; each failure names the fix.
- A key is a string literal, or literals joined with `..`; never a variable. Text built from parts is a format string,
  so a translation can reorder it: `format( L["Reset %s?"], name )`. A table of names that are both data and display
  text stays English and is looked up at the display through a table of literal keys (`actionWords`, `customDefaults`,
  `DISPLAY_NAMES`).
- **Names the client already translates** come from the client at registration, not from `L`: the Warlock's curses
  (`C_Spell.GetSpellInfo(id).name`, the pack's `L` string when the client has none yet). Sentences that mention a spell
  and spec names stay `L` (there is no client source for talent-tree names on Forever).
- **Priority labels.** A built-in priority's name (`RegisterPack`'s first argument) is its key in the profile,
  `/hekili priority` and import strings; the options and notices show `Registry.PackLabel(name)`: the pack's `L[name]`,
  or the name itself for a player's own, imported or retired priority.
- **Never localized:** option and setting keys (AceConfig `args` keys, `RegisterSetting` keys, `values` keys, select
  candidates); spec, ability, aura, talent, pet, resource and toggle keys, `spec.key`, display ids and style names;
  priority names (shown through the label); SavedVariables names, profile paths and saved custom-toggle names;
  `/hekili` command words and arguments; APL text and import/export strings; `Hekili:Error`, `Hekili:Debug`, snapshot
  and DevTools output (all debug output is English: it names specs and auras by key, and the snapshot chat lines print
  verbatim); font-flag and anchor keys; TOC metadata. One exception: the facade's `[vs]` raw API trace prints the
  client's exact returns, which the client gives only in its own language.
- **The lint** (part of `--check`): a literal with a letter in an option field (`name`, `desc`, `text`, `label`,
  `tooltipTitle`, `tooltipText`, `confirmText`), in a `values = { ... }` constructor, or as the text of `:SetText`,
  `:SetFormattedText`, `:AddLine`, `:Notify`, `:Print` or `:AddDoubleLine` (its first two), format strings included, is
  a violation unless its line ends `-- l10n: verbatim` (for the never-localized list). `Libs/`, `Locales/`, DevTools and
  the snapshot files are skipped. It is token-level: a literal returned from a function in a sink is not seen.
- **Adding a language:** create an empty `Locales/<locale>.lua` in each addon with text, list it in that addon's TOC
  after `enUS.lua` (languages in alphabetical order, then `Locales.lua`), and run `python3 tools/locales.py`. Every
  language the core has must have a file in each addon with text (a pack without one shows as out of date). The shipped
  languages are deDE, esES, frFR, itIT and zhCN. One file may serve two clients: `esES.lua` registers for esES and esMX
  (`ALIASES` in the tool), written in neutral Spanish. Until translated, a file lists every key as a comment and the
  English text shows.
- **Coverage and length.** `python3 tools/locales.py --report` prints, per language, how many keys are untranslated
  (`-v` per addon, `--keys` each key; it always exits 0; `make check-full` prints it as information, and a language
  more than 5% behind is marked). A translation of a label of 24 characters or fewer that is longer than 1.5 times the
  English prints a warning (not a failure); German and French run long, so check the widest panels in game. Terms:
  `docs/dev/translation-glossary.md`.
