# Developing Hekili Forever

This guide takes you from a fresh clone to a merged change. It is written for two readers: a developer who has never
seen Hekili's implementation, and a priority author who wants to add or change a priority pack. It is the front door.
The detailed references stay where they are, and this guide links to them. Terms such as belief, replay, loop and
gate are defined in the [glossary](#8-glossary) at the end.

| Reference | What it holds |
| --- | --- |
| [architecture.md](docs/dev/architecture.md) | The layers, the engine's interface, the content surface, the packs, localization |
| [layout.md](docs/dev/layout.md) | Every folder, the checks in detail, each pack's gate lines, in-game checkpoints |
| [wowsims-packs.md](docs/dev/wowsims-packs.md) | The rules for priority packs, the recipe, the translator, floors |
| [gaps.md](docs/dev/gaps.md) | Known differences from wowsims and where each must be fixed |
| [publishing/README.md](docs/publishing/README.md) | Packaging, releases and the CurseForge page |

## 1. What Hekili Forever is and how it works

Hekili Forever is a priority helper for the WoW Forever client. It shows the ability to press next and the few after
it. It never presses anything for you: it is a display, with no automation.

### Why the addon cannot simply read the game

WoW Forever runs on a modern client that hides many values from addons during combat. These include resources,
cooldown times, aura durations, target health and combat statistics. Such a value is "secret": an addon can pass it
to the game's own frames, but it cannot read it, compare it or calculate with it. The combat log is not available at
all.

Upstream Hekili read all of those values on every update, so it cannot work as written. Hekili Forever keeps
Hekili's simulation and class model, and replaces the hidden reads with a **belief**: a running estimate of the game
state.

- The belief starts from values the client still answers plainly, such as out-of-combat reads, your own casts,
  "is this spell usable" answers and cooldown flags.
- It carries those values forward with the same models the class pack registers: costs, regeneration, durations.
- Each estimate is a band (low, best guess, high) plus how it was learned: observed, pinned by an event, or modelled.
- When the client reveals something new, the belief corrects itself.

### The simulation and the display

On each update the engine copies the belief into Hekili's simulated state. It walks the active priority list, picks
the first ability whose conditions hold, advances the simulated clock past that cast, and walks the list again. That
repeated walk fills the queue of upcoming abilities.

The engine publishes the result as a set of recommendation records per display. The displays, the WeakAuras bridge
and the headless test loop all subscribe to those records. None of them reads the simulation directly.

### The layers

```mermaid
flowchart TD
    client["WoW Forever client<br/>API calls and events"]
    facade["Facade<br/>the only code that reads the client"]
    belief["Belief<br/>observed, pinned and modelled values"]
    sim["Engine<br/>the simulation walks the priority forward"]
    output["Output<br/>recommendation records per display"]
    subs["Subscribers<br/>displays, WeakAuras, headless test loop"]
    content["Content addons<br/>shared content and class packs"]
    options["Options<br/>the saved profile"]

    client --> facade
    facade -- "plain reads and events" --> belief
    belief -- "secret reads are answered from the belief" --> facade
    belief --> sim
    content -- "abilities, auras, priorities<br/>through the registration API" --> sim
    options -- "settings" --> sim
    sim --> output --> subs
```

Each layer talks only to its neighbours. Content addons reach the engine only through the public registration
interface. The architecture reference has the full picture: [docs/dev/architecture.md](docs/dev/architecture.md).

## 2. Setup

### Clone and bootstrap

The checks run in a Linux shell. On Windows, use WSL.

1. Install [mise](https://mise.jdx.dev/), Python 3, Git, `make` and a C compiler (the bootstrap builds Lua from
   source).
2. Clone the repository on the `forever` branch, install the tools mise manages, install the Lua toolchain into the
   repository, and run the full check once to confirm the tree is green:

   ```sh
   git clone -b forever https://github.com/zmsl/hekili.git
   cd hekili
   mise install
   make bootstrap
   make check
   ```

The bootstrap installs the Lua toolchain (Lua 5.1, the game's version, with busted, luacheck and luacov) into
`.lua/` inside the repository. mise installs the rest: StyLua, lua-language-server and Python. Their versions are
pinned in `mise.toml`. The bootstrap also puts a pinned Pillow in `.lua/venv/`; `make tools-test` and `make wiki-build` run that
Python. Nothing is installed system-wide. A new git worktree has no `.lua/` of its own: run
`make bootstrap` in it.

### What the full check covers

`make check` is the full check of an integration branch; a lane runs the fast checks (section 4, Review and merge).
CI runs the same steps on every push, except the type check.

- Lint (luacheck), formatting (StyLua; upstream Hekili files keep their own style), the type check
  (lua-language-server) and a syntax check of every Lua file.
- The headless test suite, one process per spec file, in parallel, including the short replay and loop gates.
- The API checks: only the facade reads the game, and the engine and the displays stay on their own sides.
- The packs check: regenerating every priority pack leaves the source tree unchanged.
- The offline tests of the release tools.

`make check` may skip, for mid-work runs, and prints one line saying so. It skips when its inputs match the last green
check in this worktree (tracked and untracked files, the index, the toolchain, the env vars the tests read), or when
only docs no test reads changed (not README.md, CHANGELOG.md, docs/publishing/ or any doc under src/, tests/, tools/).
`make check FULL=1` runs it all; so does any other command-line override (`TEST_EXCLUDE=`, `BUSTED=`) or `-i`/`-e`,
and those leave no stamp. Before a merge, `make gate` on the integration branch is the full check; it never skips. The stamp has a residual risk: a file
edited and then reverted while a green run was in progress, or a hand edit under `.lua/share` or to the `lua` binary
on PATH (the stamp keys neither), can leave a stamp that no longer matches what was tested. When in doubt, `FULL=1`.

The runner keeps two changes from the test-speed pass: the belief loader compiles each file once per process
(`tests/Game/State/helpers/load.lua`), and big spec files are split so no one file bounds the wall time.

### Editor IntelliSense (VS Code)

Install the `ketho.wow-api` extension (it carries WoW's API annotations and the Lua language server). `.luarc.json` is the single
LuaLS config: VS Code, `make typecheck` and agents all read it, so change settings there, not in your user settings. Its
`workspace.library` points at the extension's `Annotations/Core` and `Annotations/FrameXML` folders (under
`~/.local/share/vscode-wow-api/` on this setup; edit the paths if your extension lives elsewhere) plus the bundled busted and luassert
annotations for the specs. The extension supplies WoW's stdlib, so `runtime.builtin` is disabled.

For a fast edit loop, `make test-fast` skips the long harness gates. To run one spec file:

```sh
.lua/bin/busted tests/Game/State/resources_spec.lua
```

### Link the addons into the game client

Each addon in `src/` gets its own directory link in the client's `_forever_\Interface\AddOns` folder. There are
nine: `Hekili` (the core), `Hekili_Shared`, and one per class: `Hekili_Druid`, `Hekili_Hunter`, `Hekili_Mage`,
`Hekili_Paladin`, `Hekili_Rogue`, `Hekili_Shaman` and `Hekili_Warrior`.

With the clone in WSL, the script `scripts/Link-Addons.ps1` makes every link in one go from an elevated Windows
PowerShell (pass the client folder or its AddOns folder):

```powershell
powershell -ExecutionPolicy Bypass -File "\\wsl.localhost\<distro>\home\<user>\src\hekili\scripts\Link-Addons.ps1" -WowPath "C:\Program Files (x86)\World of Warcraft\_forever_"
```

By hand instead, open an elevated Windows command prompt in the AddOns folder and link each addon to its folder in
the clone, one line per addon; the first two:

```bat
mklink /D Hekili \\wsl.localhost\<distro>\home\<user>\src\hekili\src\Hekili
mklink /D Hekili_Shared \\wsl.localhost\<distro>\home\<user>\src\hekili\src\Hekili_Shared
```

With the clone on Windows, link to its `src` folders instead: `mklink /D Hekili C:\path\to\hekili\src\Hekili`.

Remove any installed copy of Hekili or Hekili Forever first, as the [README's Install section](README.md#install)
says. Hekili Forever keeps the original folder name and saved settings.

After adding or moving an addon folder, restart the client fully: a reload does not pick up a new folder. After
editing files, type `/reload`. `/hekili` opens the options.

## 3. Repository map

One rule explains the shape: **the core is a generic engine, and everything about a class lives in a pack.** The
shared addon holds the content every class uses. Nothing dev-only ships. Details are in
[docs/dev/layout.md](docs/dev/layout.md).

| Folder | What it is |
| --- | --- |
| `src/Hekili/` | The core addon: the facade, the belief, the engine and simulation, the displays and the options |
| `src/Hekili_Shared/` | Content every class shares: racials, consumables, items, common auras |
| `src/Hekili_<Class>/` | One class pack per class: the class file and its generated priorities |
| `src/Hekili_<Class>/APLs/` | The priority sources and the pack manifest; dev-only, never shipped |
| `tools/wowsims/` | The wowsims exporter, the translator and one recipe per supported spec |
| `tests/Game/` | Tests of the core, and the combat harness: the simulated client the gates fight in |
| `tests/Forever/` | Tests of the engine, the packs and the displays, the class worlds and the gate specs |
| `tests/Forever/wowsims/` | Each spec's exported wowsims request and fight log, checked in |
| `src/LibHiddenValues/`, `src/LibTimeToDie/` | The two embedded libraries: copies of their own repositories' release tags, never edited here |
| `tools/` | Pack generation, the API and boundary checks, the release tools |
| `docs/` | References, specs, plans and research |

## 4. How the core is developed

### The hard rules

These rules hold for every change to the core. The checks enforce most of them.

- **The core/pack boundary.** The core names no class, spell, aura, talent, form or rotation. It works only with
  what packs declare through the registration interface. Content addons, in turn, use only the registration API,
  never the core's internals. The boundary test scans both sides. A few inherited simulation files still carry
  upstream names; each is held to a ceiling that may only fall.
- **Secret safety.** Only the facade reads the game client. Never compare a value, or calculate with it, unless it is
  known to be plain: test it with the client's secret check first, or take it from the belief.
- **No allocation on recurring paths.** Code that runs on every update or combat event creates no tables, closures or
  strings. Reuse preallocated records instead. Allocation tests cover the belief, the driver and the output.
- **The layering.** The client is read through the facade, turned into a belief, simulated by the engine and published
  to subscribers. The displays and options never read the simulation. The engine never reads the displays or the
  saved profile directly.

### Test first, headless

Every change starts with a failing test. The whole addon runs headless under busted against a fake client, so the
belief, the simulation and the displays are all testable without the game. The unit specs mirror the source tree. The
combat harness plays seeded fights against a model of the Forever client that hides what the real client hides, and
the gates run the shipped priorities in it (section 5).

The engine skips a line whose condition raises, so the harness stays loud for it: any fault in a headless world fails
the test it happens in (`tests/helpers/stay_loud.lua`), unless the spec sets `H.faultsExpected`. Stock Lua does not raise
on a division by zero, the game does: `headless.new({ divZero = true })`, or `HEKILI_DIV_ZERO=1` in front of any loop,
makes a compiled condition's division by zero raise too.

A test tagged `#pin` pins today's behaviour for a later lane, so it is green on the base by design and
`tools/red_first.sh` accepts it; a temporary edit to `src/` that turns it red is its proof. The APL goldens
(`tests/Forever/apl_golden_spec.lua`, `apl_variants_spec.lua`) are such tests: regenerate them with `make apl-goldens`
only for an intended parser or compiler change, name the cause in the commit, and check them on PUC with
`.lua/bin/busted --tags=puc` on the two specs.

`make bench` reports the time and memory each update costs in a headless fight. It is reported, not gated. Run it
when a change touches the update path, and compare it with a run on the base commit.

An ability's modified cost is memoised per ability while the simulated state's mutation count (`state.changes`,
bumped by every mutator in `Engine/Sim/State.lua` and by reset) and query_time stand (`Engine/Schema/Races.lua`,
`M.Wrap`). A new state mutator must bump `state.changes` and join the list in `tests/Forever/state_changes_spec.lua`,
which calls every mutator the memo relies on and fails when one stops bumping; a handler must change auras through
the mutators, never by writing an aura's fields. The proof is the shadow check, off in shipped code: with `ns.costMods.shadow = true` (in a test,
`H.ns.costMods.shadow`) every memo hit recomputes the cost and raises "Hekili: stale memoised cost of ..." on a
difference; `shadowHits` counts the hits. Run the loops with it on when touching a mutator or a cost function. A cost function may read auras, talents and known ranks; anything else it reads is not part of the memo's key, so the memo would serve a stale cost.

### Review and merge

Work happens on a lane branch. It reaches `forever` only through an integration branch (`integ/<batch>`), also
when the batch holds one lane.

1. On a lane, run the fast checks: lint, formatting, the type check, the syntax and API checks, the specs you touched
   and, for a change that can move a decision, its 20-fight comparison against the base. The full check and the gate
   are not run there.
2. Have the lane reviewed against the rules above. A small lane may leave this to the integration review.
3. Merge the reviewed lanes into the integration branch and run `make gate` on its tip. It runs the full check, then
   every class's 20-fight loops in the default arm and then in the shipped arm (section 5, "Two arms gate").
   `make gate` never skips (it runs `make check-full`); neither do `gate-ab`, `accuracy`, the rig or packaging.
4. Have the whole integration branch reviewed on that exact tip, with the gate's output. This review is always the
   last step before the merge. A commit after the gate or the review means both again.
5. Fast-forward `forever` to the reviewed tip. Never force-push it.

A change that moves a gate line says why in its commit.

A floor that drops is a failure. It is not a re-measurement.

## 5. How priority packs are developed

### The pure-translation rule

Every default priority is generated from wowsims.com. Each supported spec has one pack, named
"&lt;Spec&gt; (wowsims.com)": wowsims/forever's own action list, translated to this addon's keys. There are no
hand-built priorities.

A pack follows wowsims as closely as the Forever client allows. A difference the client forces, such as a value it
keeps secret, is recorded with its reason. A difference with any other cause is a gap. It is fixed in the layer that
is wrong: the class kit, the translator, the harness or the core.

Each pack starts from a **recipe**: one Lua file per pack in `tools/wowsims/specs/`. The file name is the spec name
the tools take (for example `warrior_arms`), so listing that folder lists every spec. A recipe holds the wowsims build
to export (race, gear, talents, options) and the translation data, which mostly maps wowsims's spell IDs to this
addon's keys.

Only six recipe keys may add something wowsims does not carry: `leveling`, `levelingFirst`, `extra`, `requires`,
`settings` and `focus`. [docs/dev/wowsims-packs.md](docs/dev/wowsims-packs.md) gives each one's meaning, the full
recipe, the rules and the translator's behaviour. The
shared content is the one other source: a health threshold it registers for every spec (the Healthstone's, the
healing potion's) puts that line in every pack (translator rule 25).

### Regenerate

The pipeline runs from the recipe to the packs that ship. Run each step from the repository root.

1. Export the wowsims request and fight log for a spec. This needs a wowsims/forever checkout at the pinned commit and
   its command-line simulator. The pin is recorded in the exporter, and moving it is described under "wowsims packs"
   in [docs/dev/layout.md](docs/dev/layout.md). Most changes skip this step and use the checked-in log.
2. Translate every recipe into its priority source.
3. Write the generated priorities into the class files.

```sh
make wowsims-export SPEC=warrior_arms   # step 1, one spec
make wowsims-packs                      # step 2
make packs                              # step 3
```

The packs check in `make check` runs steps 2 and 3 and fails on any difference. Commit the regenerated files with the
change that caused them.

### The replay and the 20-fight loops

Two kinds of gate measure a pack.

- **The replay** runs the pack beside wowsims's own fight, from the checked-in log. At each of wowsims's casts it
  compares our first recommendation with what wowsims cast. Its line reports `decisions on-GCD`, the share of those
  casts we agreed with, and the top disagreements.
- **The loops** fight seeded mobs in the harness, twenty fights per pack. In the first run our addon drives and an
  oracle shadows it. The oracle is the same engine reading a client with no secrets, so it shows what perfect
  knowledge would pick. In the second run, on the same seeds, the oracle drives.

Each gate prints a summary line. It reports how often we agreed with the reference, how many presses the simulated
client refused, and our flicker beside the oracle's own. [docs/dev/layout.md](docs/dev/layout.md) explains the
fields and holds every pack's current lines.

`make check` runs short 3-fight versions. Each class's 20-fight loops have their own target, such as
`make test-druid`; the Makefile's gate tag list names them all. `make gate` runs every one.

**Two arms gate.** `make gate` runs the loops twice, and a miss in either fails it:

- **The default arm** has no hidden-value bands, no time to die and no Cooldown Manager. It is the reference every
  floor in `tests/Forever/helpers/pack_gate.lua` was measured on, and it keeps them.
- **The `shipped` arm** has the addon's switches as they ship: the bands, the time-to-die library and the Cooldown
  Manager are all on. The Cooldown Manager uses the class's real layout where a fixture exists (Druid, Mage,
  Paladin, Warrior); other classes run it with no items. In this arm the oracle is told the true time left, so the
  agreement shows what our time-to-die estimate costs. Its floors are `pack_gate.ARM_FLOORS.shipped`. Each one is
  the arm's reading on seeds 1-20, the seeds the gate runs, and has its cause written beside it, with seeds 21-40
  and 41-60 as the spread. A row it does not name keeps the default floor.
- **Two of the live client's secrets are in neither gated arm:** our auras raising in combat (the `live-auras` arms)
  and secret combat-log amounts (`secretAmount`, the `secret` arm). Those arms only record; whether the
  first should gate is still an open question.
- **The `live` arm** (`make gate-body AB_ARM=live`) is `shipped` with the hits on us late and their amounts secret, for
  the five Warrior labels and Guardian. It only records for now; whether it gates is decided at 1.3.0's integration.

The shipped arm gates because a floor measured only in the default arm passes changes that show up only with the
bands, the time to die or the Cooldown Manager on. The other arms (`make gate-ab`, `make gate-body AB_ARM=<arm>`)
record their rows in `.ab/<arm>.tsv` and never fail: they are measurements, read by hand.

### Floors only rise

Each gate has a **floor**: the lowest score it accepts. A floor is set from the first clean measurement and raised
whenever a change lifts the score. It is lowered only with a named, accepted cause, written beside the number. This
keeps every improvement and makes any regression visible.

### Flicker is an acceptance metric

Jittery recommendations are a defect, so flicker is judged beside agreement. A change that raises a pack's flicker
needs a reason, and flicker has floors of its own. Between two equally good fixes, prefer the one that keeps the
display still.

**The jitter rule.** Jitter is a recommendation that flip-flops without a new fact. What matters most is the "now" icon
(slot 1) and the now and next icons swapping places.

- **A change after a fact is a correction.** A fact is a press, an avoid (a lost combo point and an energy or rage
  refund arrive with it), an aura edge, a death or a retarget. Where the Cooldown Manager is on, two late facts also
  count: an aura edge one poll late (its light), and a miss of our own press found late by the Cooldown Manager
  verdict (a ranged auto shot's miss is not a press). Where the belief reads a power band, a crossing of that band is
  a fact too: the displayed power's band, or the band of the resource the ability the change brings in spends at
  that poll (a mana spell in Cat Form, under the displayed energy; a spell free in the form spends nothing).
  Corrections are never held back and never counted against a lane.
- **A stale answer is not a fact.** If the band crosses and the belief stays outside it, the belief is following an
  answer older than the band. That poll excuses nothing except our own press, and a fresh crossing of the incoming
  ability's own resource: staleness counts per resource.
- **A return needs its own new fact.** In A, B, A the change to B and the return to A must each follow a new fact.
  A return with nothing new is jitter, even when the change was justified. One aura edge is one fact: its late light
  at the next poll does not excuse the return as well.
- **Only slot 1 is gated.** The gated flicker counts first-icon flips (A, B, A within three polls). A flip is
  excused when B was pressed (the show-then-press rule), or when the change to B and the return to A each follow a
  fact at their own poll and neither poll is stale. The line prints the old press-only count and the excused flips
  by the change's fact beside it. An empty slot is never a press, so icon, empty, icon needs a fact at each poll
  too. The flicker ledger's dips also need a fact at the return, but they are reported, not gated, and their check
  is looser: it accepts the cause rows (a ranged auto shot's cast or avoid counts) and applies no stale veto. The
  ledger's gated number, retracted readies, reads slot 1 only, and a now/next swap is tagged on its slot-1 entry.
- **Slots 2-3 and the focus slot are reported, not gated.**
- **Resource accuracy still comes first.** A correct icon is never hidden to lower a number.

The ledger also keeps its old all-slot numbers on every line, so older lines stay comparable.

A pack change is merged like a core change (section 4). Its review also checks that the pack still mirrors wowsims,
that every addition uses one of the recipe keys above, and that no floor fell.

### Adding a class

A new class needs its own addon folder, kit, harness world, learn table, recipes, floors and docs rows, and a place
in the packager's lists. [docs/dev/wowsims-packs.md](docs/dev/wowsims-packs.md) links the per-spec procedure that
walks through each step.

### Declaring what an ability's hit looks like (`expects`)

The client gives addons no combat log. The core pays each outcome it sees on a unit (a hit, a miss, a tick) to the
cast that made it by a ticket, and a pack tells the core what to expect from each ability with plain data on the
ability, never code:

- `expects`: one of `"none"` (owes no row: a buff), `"instant"` (its row comes in the same frame; needs
  `school`), `"debuff"` (an effect that deals no damage, such as an armor debuff or a taunt: only its own miss, dodge
  or parry pays it, and its success makes no row), `"travel"` (a
  projectile: `velocity` in yards a second, DB2 `SpellMisc.Speed`), `"strike"` (on the next swing), `"ticks"` (a
  DoT with no direct hit), `"channel"` (opt-in, untested in game; no pack uses it). `"melee"` is the core's own.
- A ticking kind reads the aura the ability applies (`cycle`, else `aura`, else the ability's key, as the simulation
  does): its `tick_time` is the period and `floor(duration / tick_time)` the count, read at each cast (a function
  is called in Hekili's state). There are no `ticks`, `tickPeriod` or `dot` fields on the ability.
- `school`: the client's school by name, `"physical"`, `"holy"`, `"fire"`, `"nature"`, `"frost"`, `"shadow"` or
  `"arcane"` (`Hekili.SCHOOL`); leave it out when the spell's mask has no single name.
- A declared `"instant"` or `"travel"` ability whose aura has a `tick_time` and upstream's `dot = "debuff"` also
  ticks (a hit that then ticks); `"ticks"` needs the same two aura fields; `velocity` may join `"ticks"`
  (a DoT that flies).

An ability with no `expects` keeps the default: `"strike"` with `onNextSwing`, `"instant"` with `startsCombat`, else
`"none"`. A malformed declaration shows in the Snapshot's error count and falls back to the default. Check the numbers
against DB2 with `make spell-data-check` (it needs `$WOW_DB2`). The design is
[docs/superpowers/specs/2026-10-22-unit-registry-and-tickets-design.md](docs/superpowers/specs/2026-10-22-unit-registry-and-tickets-design.md).

Two dev-only targets check this layer outside `make check`:

- `make spell-data-check` reads every pack's `expects`, `velocity`, `school` and aura `tick_time` against DB2
  (`SpellMisc`, `SpellEffect`). A rank with no DB2 row is printed as a note and passes; a mismatch fails. A declared
  `velocity` must match the rank's Speed, and an ability that starts combat with a first-rank Speed above 0 must
  declare it unless it is `expects = "none"` (for example a summon) or `"ticks"`. A `"debuff"` fails when any rank
  has a damaging effect.
- `make bench-ta` times the registry and the tickets on synthetic rows and prints
  `bench-ta rows=N rows/s=R ms/row=X ms/tick=Y ms/tick-expiry=Z (floor rows/s F)`. It fails above 0.02 ms a row, above
  0.10 ms an idle tick or a tick with a full pool expiring, or below 0.8 x the rows/s floor in
  `tools/bench_ta_floor.lua` (81000, the dev machine's quiet median of six runs on 2026-10-25; it only moves up, except with a
  named cause).

## 6. Checking in the game client

The headless harness models the client, but it cannot see everything. It does not know which values the real client
keeps secret in each situation, or the exact order and timing of real events. It cannot judge how the displays look
and feel in play, and it cannot confirm anything it models from an assumption rather than a measurement.

Changes in those areas need an in-game check. Forever has no target dummies, so checks happen on open-world mobs.

- **Snapshots.** Type `/hek snap` while a recommendation is wrong. Open `/hekili`, go to "Snapshots
  (Troubleshooting)", and copy the snapshot. It records the simulation's walk through the priority and why each
  entry was or was not picked.
- **The in-game ledger.** Questions that only the client can answer are tracked as a ledger, each with what to do and
  what to report. Today they are listed under "In game" in [docs/dev/layout.md](docs/dev/layout.md).
- **Probe addons.** A question about the client itself, such as whether a value is secret in combat, is answered with
  a small throwaway probe addon, not with Hekili. Its findings become facts that the belief and the harness rely on.
- **Cooldown Manager off for a session.** The belief always reads aura presence from the game's Cooldown Manager
  (no option). To rule it out while debugging, type `/run Hekili.cdmOff = true; Hekili:ProvidersChanged()`: out of
  combat it stops at once, in combat at the fight's end; `/reload` turns it back on. It is a debug switch, not a
  player setting: do not document it in the options or the changelog.

An in-game answer that differs from the model is a gap. Record it in [docs/dev/gaps.md](docs/dev/gaps.md).

## 7. Conventions and releases

- **Changelog.** Every change a player can see adds a line under "Unreleased" in [CHANGELOG.md](CHANGELOG.md), in the
  same commit. Write it for players, not developers.
- **Text a player sees.** Write it as `L["English text"]` and run `python3 tools/locales.py` after changing any, so
  the translation files pick it up ([docs/dev/architecture.md](docs/dev/architecture.md), section 9).
- **Floors and flicker.** Floors only move up, unless a named cause is recorded beside the change. A change that
  raises flicker says why.
- **Versioning.** Releases are tagged `vMAJOR.MINOR.PATCH`. A pre-release adds a suffix such as `-rc.1` and ships as
  a beta. Every addon in the zip carries the same version.
- **Embedded libraries.** `python3 -I tools/vendor_libs.py --update --only <Name> --tag vX.Y.Z` replaces a library's
  folder with that tag and records it in `vendor.lock`; `make api-check` fails when a folder differs from the lock.
  Before a release tag, `python3 -I tools/vendor_libs.py --latest` on the release commit confirms each is the newest tag.
- **The UI test harness.** tests/vendor/wowui-harness is the private wowui-harness repo's `wowui/` folder at a tag,
  pinned in `vendor.lock` as a test entry (`"test": true`, `"source": "wowui"`: no LibStub MINOR rules). Update it the
  same way (`--update --only wowui-harness --tag vX.Y.Z`); never edit it here (the digest check fails). Specs opt in
  through headless's `H.FontMetrics` (text area) and `H.WowUI` (frames area: live geometry, rect/inset/gap,
  resizeSweep); `src/` never names it (boundary_spec). A newer harness tag is a `--latest` notice, not a
  refusal (it ships nothing); the locked tag, sha, tree and a clean lock still hold. A test entry must sit under tests/.
- **Releasing.** Push the tag, read the draft release the workflow builds, then publish it to upload it to
  CurseForge. The procedure is in [docs/publishing/README.md](docs/publishing/README.md).

## 8. Glossary

| Term | Meaning |
| --- | --- |
| belief | The addon's running estimate of a game value it cannot read: a band, plus how it was learned |
| floor | The lowest score a gate accepts; it only rises |
| oracle | The same engine reading a client with no secrets, the reference in the loops |
| replay | A gate that runs a pack beside wowsims's own fight log and compares decisions |
| loop | A gate of seeded harness fights, ours against the oracle |
| flicker | The first icon changing and changing back within a few ticks |
| gate | A test that fails when a measured score drops below its floor; also `make gate`, the merge check |
| recipe | A spec's wowsims build and translation data, from which its pack is generated |
| kit | A class's abilities, auras and talents, shared by all its specs |
| world | The harness's model of the client and the fight that a loop or replay runs in |
| pack | A priority list (an action pack); also the class addon that ships a class's kit and packs |
| spec | One talent tree of a class, with its own settings and default pack |
