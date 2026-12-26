# Writing a wowsims.com pack

How a class's default priorities are made: each spec's priority is wowsims/forever's own APL (MIT,
https://github.com/wowsims/forever), translated to this addon's keys and gated against wowsims's own fight. The
pipeline, the pin, the gates and every pack's current numbers are in `docs/dev/layout.md` ("wowsims packs"); the
step-by-step procedure the lanes ran is the plan's "per-spec procedure" (P1-P10,
`docs/superpowers/plans/2026-10-19-wowsims-packs.md`). This page is what a pack author needs to know beside them.
What only the game can answer (the in-game checkpoints and the long-term items) is in `docs/dev/ingame-ledger.md`.

Every spec is pinned at one wowsims/forever commit, `M.PIN` (f93a490633, upstream master on 2026-12-25 14:57 -0600,
the 1.3.5 pin, lane REPIN-135-CENTRAL), or, until its class lane flips it, at an old pin listed in `M.OLD_PINS`
(4348258107, the 1.2.0 pin, owner L2339),
which its recipe, request and log come from (`tools/wowsims/export.lua` `M.SPEC_PIN`, read by
`M.pin(spec)`; "The pin" below; `tests/Forever/wowsims_pin_spec.lua` checks every log's header against it). `export.lua export <spec>`,
`siml <spec>` and `rerun <spec>` refuse a checkout not at the spec's pin and use that checkout's oracle CLI (`make wowsims-sim-cli WOWSIMS=<checkout>`). A recipe's `siml` (a .siml build in the checkout) is converted
first by `export.lua siml <spec>` (`make wowsims-siml SPEC=<spec>`) to `tests/Forever/wowsims/<spec>.build.json`, which
the request reads as its build.

Request edits the new sim needed (2026-11-02), none changing what an APL entry does:
- `greaterBlessingOfWisdom` / `greaterBlessingOfMight` `true` -> `2` (upstream made them a rank state; 2 = the old top
  rank), in the 9 requests that set them. At the re-pin the builds carry `1`, which is rank 1 (25894 / 25782), so
  `M.request` sends any greater blessing a build sets as `2`, the top rank (ruling R25).
- Talent strings re-encoded by spell ID on the new trees (7 requests: Feral, Guardian, Arcane, Fire, Frostfire,
  Protection and Retribution Paladin): ranks clamped to the new maximum points, talents removed upstream dropped, no
  point reassigned (Fire's Critical Mass 5 -> 3).
- Warrior Fury and Arms: Whirlwind's `{spellId 1680, tag 1}` -> `tag 14` (upstream tags hand-split spells by item slot;
  Fury 4 refs, Arms 2).
- Guardian: Lacerate (now a talent, 1328617) gets 1 point, taken from removed Berserk (417141); Primal Bite rank 4
  1238073 (removed upstream) -> 1238070, the new top rank.
- Left as they are: hunter `petAggression`, the encounter's `executeProportion25/45/90` (dropped from `M.ENCOUNTER` at
  the re-pin; the checked-in requests keep them until re-exported) and Shadow's hidden
  `dotExpectedDps` entry, which the proto silently drops without changing the sim.

### The pin

One pin, `M.PIN` in `tools/wowsims/export.lua`: f93a49063371fca6ffd103c916e86085a5de4e9d (upstream master on
2026-12-25 14:57 -0600; the 1.3.5 pin, lane REPIN-135-CENTRAL). A
spec's line in `M.SPEC_PIN` is `PIN` or, until its class lane flips it, the full sha of an old pin in `M.OLD_PINS`
(4348258107ffbd121e01c4e46f3624b9e3f4094b, the 1.2.0 pin of owner L2339). An old pin
keeps its oracle patch set until its last spec has moved; then the list entry and the set go together (the pin spec
fails on an old pin no spec is on, and on a patch set no pin uses).
Warlock SM Ruin stays at 4348258107: upstream removed its build, talents and rotation (d0cbc504c0, 2026-12-21), so there is
nothing to export at f93a490633. The pack is kept unchanged until the owner decides (the 1.3.5 plan's decision 1); that pin, its
patch set and its checkout stay as long as it does.

The pin's checkout is a standalone clone, not a worktree of ~/src/wowsims-forever (never change that repo's own HEAD):
`git clone ~/src/wowsims-forever ~/src/wowsims-pin-f93a490633`, `git -C ~/src/wowsims-pin-f93a490633 fetch
https://github.com/wowsims/forever.git f93a49063371fca6ffd103c916e86085a5de4e9d` (by SHA: the local clone may not have
it yet), `git -C ~/src/wowsims-pin-f93a490633 checkout --detach f93a49063371fca6ffd103c916e86085a5de4e9d`, then
`make wowsims-sim-cli WOWSIMS=$HOME/src/wowsims-pin-f93a490633` (Go, protoc and protoc-gen-go on PATH; about 2
minutes; one build per checkout, never while a lane exports from it). Its `go.mod` names its Go toolchain: the build
needs network (no `GOPROXY=off`) unless that toolchain and the module deps are already local. Export and re-run
against it: `WOWSIMS=$HOME/src/wowsims-pin-f93a490633 .lua/bin/lua tools/wowsims/export.lua export <spec>` (the default
`WOWSIMS`, ~/src/wowsims-forever, is not at the pin, so leaving it out is refused, not wrong). A spec still at an old
pin exports from that pin's checkout (~/src/wowsims-pin-<first 10 hex>). `drift.lua` reads a `.siml` recipe path at the
pin with `WOWSIMS_PIN_CLI` (the pin checkout's `wowsimcli-sim-pin`), and one at the new rev with `WOWSIMS_NEW_CLI`.
Since upstream 557550b8a7 the CLI can report sim errors to wowsims's Sentry: only a build with a version does (a release;
ours has none, so it sends nothing), or any build where `SENTRY_DSN` is set. `DO_NOT_TRACK=1` turns it off for both.

Request settings (owner L2234 Q2, kept at 1.2.0 by L2339 Q2): every recipe keeps the reaction and channel clip values
its request sent at the 1.0.0 pin (a4bb3482df); the siml builds that carry upstream's 150-350 ms reaction and 100-250
ms clip ranges (Balance, Shadow, Elemental and the three Paladin builds) keep them with the recipe key `timing`
(exactly those keys sent; one left out is not sent, i.e. flat). The five Hunter recipes send `zoneId` 16597 (Hyjal
Summit) on their request's encounter: their Flask of Natural Aggression gives its bonus only in its zones. Every recipe
keeps its healing model and the 2601 target; upstream's new defaults are adopted where a recipe reads them (Elemental's
defaults.siml, Fury's preset talents at its flip) and the larger boss swing of upstream 5e2eadd504 (EV-0287, about +11%
at our target) is accepted, not undone. The recipe key `classOptions` sets exactly its keys over the player's class
options: the five Hunter recipes send `missedWeaves = 0` (Q3 ruling A: upstream's 0.1 is a roll on missed weave
windows, player error, not game state; only the weave lists read it).

A re-pin moves `M.PIN` to the new commit (its oracle patch set in `tools/wowsims/sim-pin/<first 12 hex>/`), adds the
commit it replaces to `M.OLD_PINS` and writes that full sha on every spec line not flipped in the same commit (the
re-pin lane flips the specs it measures). Then each class lane flips its own specs, the flip and the new log in one
commit (the pin spec checks each log against its line):
1. Change the spec's own line in `M.SPEC_PIN` to `PIN` (the one line of `export.lua` a class lane edits; the blank
   lines between entries keep two lanes' flips from conflicting: leave them).
2. Fix the recipe for the new commit (paths, talent string, options from that commit's presets) and re-export with
   `export` at its checkout.
3. A recipe with `aplEdit` (its settings built into the APL): `export` sims the request with and without the edit and
   raises on the first log line that differs (L2335, `M.checkEdit`): the settings at their defaults must leave
   wowsims's play unchanged. A raise stops the flip (the edit moves the oracle at default: fix the edit for upstream's
   new APL; the edit asserts what it changes, so a moved row usually raises first).
4. `make wowsims-packs && make packs`, then the spec's replay and gates, floors by R6.
5. The last spec off an old pin removes it from `M.OLD_PINS` and deletes its `sim-pin/` set (and
   `tests/Game/harness/rage_taken.lua` `M.PINS` drops it when no opting spec is left on it).
A flip always uses `export`, never `rerun`: requests carry no pin, only the log header does, so `rerun` would give a new
log on the old request (old APL and talents) and still pass the pin spec.

### Oracle patches

`make wowsims-sim-cli` (`tools/wowsims/sim-pin/build.sh`) builds a checkout's oracle with the patch set of its pin,
`tools/wowsims/sim-pin/<first 12 hex of the pin>/`, then restores the checkout; it refuses a checkout at no pin of
`export.lua`'s. Drop a patch from a set only with evidence that its reason is gone (rebuild without it and compare the
replays).
- No cast-end pick (`no-cast-end-pick.patch`): upstream 1435e39a74 (#640) picks a
  hardcast's next cast at the cast's end, before it lands (its "Queueing up" lines), so an APL without upstream's later
  `not(Spell Is Casting)` guards recasts on a proc or stack the landing cast just spent (a second Pyroblast on spent
  Heating Up). Hekili's next icon is computed with the cast landed, which is the right play. The patch makes the pick
  and its landed aura reads off (a constant, not a switch). From the 4348258107ff set on, mana.go is not patched: with
  the pick off, upstream's `manaAfterHardcast` subtracts the running cast's cost only while the cast runs, so the cost
  check counts it as before 1435e39a74 (a spell queued inside a cast must be paid for after it) and the APL Current
  Mana reads count it as 1435e39a74 does (the sets up to 09ff1b358ce5 turned both off, so wowsims queued casts it could
  not pay, which then failed at the cast end; ORACLE-PATCH, L2339). It changes only logs with a hardcast
  (the casters, Arms' Slam). Upstream still picks at the cast end at a4bb3482df (sim/core/gcd.go pickAtCastEnd), so the
  set keeps it. Re-verified at a4bb3482df (RP-0): the patch applies (offsets only); the cast-end paths
  (the spell queued after a hardcast, spell_queueing.go `afterHardcast` and `queuedSpellWentOff`, exist at both pins;
  new since ab0f00e4fc are the Strict Sequence led by a major cooldown, 186108d3fb and 430d8dd104, through
  `waitsForCastEnd`, and the Warlock's `RemainingWithHardcast` through readDot, a8f2c3a224) all go through `hardcastHoldsRotation` or `readLanding`, which the patch turns off. The readLanding hunk sits after upstream's channel-clip lookahead branch (`endedChannel`), which is not
  the pick and stays unpatched.
- At 09ff1b358c (its set, deleted): a copy of the 2ba0dc8425 set (the a4bb3482df code hunks,
  re-cut there for moved comments), which applies at 09ff1b358c (mana.go's hunk at offset +4). `pickAtCastEnd`,
  `hardcastHoldsRotation` and `manaAfterHardcast` keep their bodies and gain no caller (upstream 5938d024 "the rotation
  looks at the GCD's end" did not touch them), so the patch still does its job (the a4bb3482df set
  went with that pin once every spec was at 09ff1b358c, 1.1.0). It went at 1.2.0 with the last spec at 09ff1b358c.
- At 3d2959e686 (removed at 1.2.0; Arms's 1.1.1 pin): the 09ff1b358c set with the apl_values_aura.go hunk
  moved into `hardcastLands`, which upstream split out of `readLanding` and which `auraReadsActive` now also calls (the
  old hunk turned both landed reads off through `readLanding`; gating `hardcastLands` does the same). gcd.go and mana.go
  are as at 09ff1b358c; cast.go's change since is a refactor (the completion closure named), no new pick path.
- At f93a490633 (`f93a49063371/no-cast-end-pick.patch`, the 1.3.5 pin): d4c2819d1c84's set re-cut (the same patched
  lines at the same places; only gcd.go's blob differs). `pickAtCastEnd`, `hardcastHoldsRotation`, `hardcastLands`,
  `readLanding`, `manaAfterHardcast` and `costBlocked` are used in the same places as at d4c2819d1c: no new caller, no
  new pick path. gcd.go's one change (a26aeb6c24: the look an event sets reads the reaction that set it, and draws none)
  acts only on a request with a reaction range. With the old requests, 12 of the 33 logs are the same at both pins,
  Balance, Frost, Shadow and Affliction (hardcast specs) among them.
- At d4c2819d1c (removed at 1.3.5 with Arms and Protection Warrior, its last specs; the 1.2.1 pin): 4348258107ff's set re-cut (the same code
  lines; gcd.go's third hunk one line down). Upstream 95d594bc23 (mana: the out-of-mana mark across back-to-back
  hardcasts) resets `costBlocked` inside `pickAtCastEnd` and keeps it in `DoNextAction` while `pickPending`; with the
  pick off nothing is queued after a hardcast, so `pickPending` is false and the reset runs as before (Arms' Slam log
  re-run on its old request is byte-identical at both pins, ARMS-REPIN-121; the mark itself is mana only, and no caster
  is on this pin yet).
- At 4348258107 (`4348258107ff/no-cast-end-pick.patch`, the 1.2.0 pin): 90ac6342980a's set (`git apply --check`
  clean; gcd.go, mana.go, apl_values_aura.go and cast.go have no commit 90ac634298..4348258107) without its mana.go
  hunk (ORACLE-PATCH: the cost check counts the running cast's cost again; gcd.go's comment says so). The
  3d2959e6861d and 90ac6342980a sets went with their pins when Arms and the Rogues moved to 4348258107 (RP0-120).
- At 90ac634298 (removed at 1.2.0; the Rogues' 1.1.2 pin): 3d2959e6861d's set unchanged (gcd.go, mana.go and
  apl_values_aura.go did not move; cast.go's and apl.go's changes since only word and place the pre-pull failure warnings).
  Since e592b30a0e (energy) and 62ec921027 (mana) a pool's regen ticks are credited when the pool is next read, one log
  line a credit (", regenerating from S to L in N ticks from F"); the replay splits it into one value a tick at its own
  time (tests/Game/harness/replay.lua `parse`), so the world's pool follows the game's between reads.
- Darkmantle set ID (`darkmantle-set-512.patch`): only in the e4ef929e54 set, removed with that pin at RP-0 (no spec
  was left on it); upstream's Rogue gear wears the reissue pieces (db setId 1676), so no later set carries it.

## The rules (the user's; binding)

- Every priority is wowsims-built: `"<Spec> (wowsims.com)"`, generated from a recipe. The hand-built lists are gone
  (each class file's `spec:RetirePacks({ ... })`); no work goes into hand-built rotations. A spec with no wowsims APL
  at the pin has no priority until the user decides otherwise.
- Match wowsims as closely as the Forever API allows. A difference the API forces (a secret value, a read the client
  does not give) is an API-forced deviation, recorded with its reason where it lives (the translator rule, the kit
  line, the recipe header); a difference with any other cause is a gap and is fixed in the layer that is wrong.
- Replay floors only move up. A floor goes down only with a named cause recorded in the spec file beside it (a
  measured, accepted change in the world or the export, e.g. Paladin Protection's tanked re-export, central fix 13).
- "We don't want jittery recommendations where we can help it": flicker (the first icon changing and changing back)
  is an acceptance metric beside agreement. Every gate line prints `flicker X/min (oracle Y)`; a change that raises a
  pack's flicker needs a reason, and a display-side hold beats a belief that flashes. Anti-flicker mechanisms (a
  display hold, an addon reaction time) are experimental and off until play-tested.
- Players gate optional lines (Sunder Armor, ...) with Hekili's own per-ability toggles (Custom 1/2, Boss Encounter
  Only, Disable). A pack carries wowsims's defaults, with one exception: the maintenance debuffs. The user's ruling
  (2026-10-21): "We should have maintenance debuffs as toggles on the pack for warrior and druid. That way we can
  default them to false in game, but override to true in the harness for accuracy measurements. That way Berserk can
  say 'if up or disabled'." Open-world mobs die before a raid debuff pays off, so in game it is off; the harness runs
  wowsims's raid boss, so there it is on and the gates still measure wowsims's own list. The recipe's `maintenance`
  (rule 15) names them; each is a setting with two defaults (`default` in game, `sim` under the harness: below).
  The kits put the abilities a player may not want under Hekili's native Cooldowns or Defensives toggle
  (`toggle = ...` on the ability: Sweeping Strikes and Vanish under Cooldowns, Healthstone under Defensives); a
  toggle off skips the line and the list falls through. Buff and resource consumables (Major Mana Potion, Major Spellblasting Potion, Demonic
  Rune, Dark Rune, Thistle Tea, Mana Gem; Rogue's poisons) go under the Potions toggle, health ones under Defensives (user, 2026-10-21). The
  harness runs a fresh profile: Cooldowns and Defensives on, Potions off (Hekili's default); no harness world puts a
  consumable in the bags, so no gated line moves. A build's selected conjured item (`selectedConjured`) is read as
  true wherever its item has a key (rule 10), so a pack offers each rune or tea line it has and the bags decide; the
  replay world owns none of them (nothing beyond the request's own choice may be in its bags).

## The recipe

`tools/wowsims/specs/<class>_<spec>.lua` returns one table. Its header comment names the wowsims files and lines the
values come from and holds the P7 classification (below). `tools/wowsims/export.lua` reads the request fields;
`tools/wowsims/apl.lua` (`M.context`) the translation fields.

Request (export):
- `class` (`"WARRIOR"`), `pack` (`"Arms (wowsims.com)"`), `spec` (the spec key, `"arms"`), `name` (the wowsims spec
  name in the header), `talentTree` (the wowsims tree file), `apl` (the APL JSON path in the checkout).
- `player`: `race`, `class`, `gear` (a gear-set JSON path), `talentsString`, `specKey`, `options` (the spec's
  `DefaultOptions` in protojson: enum values by name), `profession1`/`profession2`, `reactionTimeMs`,
  `distanceFromTarget`, `inFrontOfTarget`, `consumables` (a build's ConsumesSpec in protojson, as a build file carries
  it: Arcane Fire's presets.ts DefaultConsumables). Or `build`: a preset build file whose `player` is taken whole (Feral), with `gear` (a gear-set
  JSON path) replacing its equipment; a build file with no equipment (Warlock's) needs `gear`, or the export stops
  (wowsimcli crashes on a player without equipment).
- Or `siml`: a .siml build path in the checkout (the Hunters' `builds/*_weave.siml`), an export path key like `apl`
  and `build`. `export.lua siml <spec>` converts it to the checked-in `tests/Forever/wowsims/<spec>.build.json`, whose
  `player` (talents, gear, options, rotation) is taken whole; no `player`, `build` or `apl` beside it.
- `replayOf` (a spec key): a build replayed through that recipe's pack, with no pack of its own (Frost Med through
  Frost): `export` writes its request and log, `make wowsims-packs` writes no pack for it, and its render (under that
  recipe's header) must equal the shipped pack (wowsims_pin_spec, wowsims_drift_spec). Such a recipe usually `dofile`s
  the other and swaps the talents.
- `apl` is optional when the build carries the rotation (Enhancement's `testing.build.json`, every `siml` build).
- `apl`, `gear`, `player.gear` and `build` may each end in `.siml` (upstream's `default.apl.siml`, `default.gear.siml`,
  a whole build): `M.request` reads it through `siml parse -json` of the CLI of the checkout at the spec's pin
  (`WOWSIMS_CLI`, else `$WOWSIMS/wowsimcli-sim-pin`), which gives the APL, the equipment or the build as the JSON file
  would; a `.siml` `build` takes `defaults` like `siml`. The CLI's directory must be a checkout at `M.pin(spec)`, or the
  export stops naming spec, pin and path.
  `M.simlParse` (the parse) and `M.simlBuild` (a `siml` build over its `defaults`) are shared with `drift.lua`, which
  parses with `WOWSIMS_NEW_CLI` instead.
- `tank = true` and `healingModel = { hps, cadenceSeconds, ... }` for a tank spec: the player becomes the raid's tank
  and gets the preset's incoming healing, as wowsims's UI does (apply_defaults.ts). Without them the target swings at
  no one (GAP AE: the first Protection and Guardian floors were set on fights with no incoming melee).
- `timing` (`{ reactionTimeMs = 100, channelClipDelayMs = 100 }`): exactly these of the player's `reactionTimeMs`,
  `reactionTimeMaxMs`, `channelClipDelayMs`, `channelClipDelayMaxMs`, over a build's (a key left out is not sent: a
  flat value). `zoneId`: the request's encounter zone (AreaTable id), on that request's own copy of `M.ENCOUNTER`.
  Both from the 1.1.0 re-pin ("The pin").
- `vars` (`{ [variable name] = "<const>" }`): the APL `valueVariables` a build's simple rotation writes over the raw
  APL (upstream's `simpleRotation`, e.g. the Rogues' `'Use Backstab': String(simple.useBackstab)`, spec.ts:195;
  ruling R29). The request carries them, so the pack follows. Only the named variables change; a name the APL lacks raises.

Translation:
- `map` (`{ [spell ID or "item:<id>"] = key }`): a wowsims ID the kit holds under another ID (an effect ID, a rank the
  kit does not list, a trinket as `use_items`). It maps casts and aura reads alike.
- `auras` (`{ [aura ID] = key or false }`): an aura wowsims keys by an ability's own spell ID, where `map` would also turn
  that ability's casts (the turrets' Serpent Sting, 13551). `false`: the APL reads an ID wowsims's sim never registers, so
  the read is nothing there; it is dropped (rule 12) with a note that says so (Protection's Shield Block reads the Revenge
  window as 11601, the sim registers 5302: SB-11601). Such an entry needs a re-pin guard on the checked-in log and request
  (`wowsims_warrior_spec.lua`).
- `focus` (`{ [action] = tier or { tiers in order } }`, `false` for an untiered occurrence): the display's now-circle
  tier, by the line's role (the user's rule, 2026-10-21; it replaces the retired lists' tiers of P9.3). Rotational
  lines, the spec's core strikes, builders, fillers and finishers (Mortal Strike, Slam, Execute, Bloodthirst,
  Whirlwind, Sinister Strike, Mutilate, Eviscerate, Primal Bite, Wrath, Fireball, Arcane Blast, the Hunter shots and
  melee-weave strikes),
  carry none. Tier 1 is a reactive or windowed line the player must catch: proc-, position- or stance-gated
  (Overpower, Revenge, Pyroblast on Heating Up, Arcane Missiles on Missile Barrage, Shred on
  Clearcasting) and Victory Rush (its kill window; a recipe `extra` line, so `victory_rush,focus=1` in the line itself).
  The rage dumps Heroic Strike, Cleave and the Guardian's Maul are always tier 2, every line of them (owner ruling
  2026-10-22, superseding the 2026-10-21 `{ 1, 2 }` form).
  Tier 2 is upkeep: DoTs, debuffs, buffs, seals and shields kept up (not totems) (Rend, Rake, Rip, Moonfire,
  Scorch for Fire Vulnerability, Hunter's Mark, Demoralizing Roar, Flame Shock). Cooldowns, consumables, defensives,
  movement and pre-pull lines carry none (the translator drops a tier on a `prepull_at` line). A line whose role is
  arguable (the Twist of Light seals) keeps its tier until the user rules; the recipe says
  so. `tests/Forever/focus_roles_spec.lua` holds every pack's tiers.
- `requires` (`{ [action or group snake name] = talent key }`): entries written for a talent build run only once the
  talent is taken (Retribution's Twist of Light lines; Warrior's Berserker Rage, the user's ruling below). Not added
  when the condition already has the talent test as a top-level `&` term. A key naming no APL entry is an error (CN12; an omitted entry still matches).
- `guard` (`{ [action or group snake name] = SimC expression }`): one `&(<expression>)` term appended to each such
  entry's condition, in every list (rule 16's select lines and rule 13's automatic lines too, a defensive racial's
  inside its health term); keyed `"<list> #<n>"` (the APL's entry number), to
  that one entry's line (a strictSequence's: its first member's line, the one that opens it; a move's reached lines
  carry it), with the value `{ expect = "<action>", cond = "<SimC
  expression>" }`: the build raises when that entry is not the expected action (its cast key, else its kind, e.g.
  `"move"`), names none, or sits in a list never translated, so a re-pin that shifts the list cannot silently guard
  another line; a key naming no APL entry (an action, a group, or an entry
  `"<list> #<n>"`) is an error (CN12: an upstream rename would drop it silently; an omitted entry still
  matches). A deviation from wowsims, so only on the user's ruling, named in the recipe and under "Deviations by
  ruling" below.
- `sequences` (`true`): the APL's `strictSequence` and `sequence` entries are written as `strict_sequence` and
  `sequence` lines (rules 14 and 14b below; windows design v6 §10). Unset, they stay `prev.1` chains and
  class-registered windows. Set per recipe as each spec moves to APL sequences. A sequence in the pre-pull list is
  omitted either way and named in the header (review M4: none at the pin; its form is decided when a pin brings one).
- `sequenceIf` (`{ [sequence name] = SimC term }`, with `sequences`): the term is ANDed into that sequence's
  condition, and the translator writes the sequence's close line,
  `close_window,name=<w>,if=window.<w>.up&!window.<w>.done&!(<term>)`, in `default` before the line that reaches the
  sequence's list (the list is no longer walked once the term turns false). For a span wowsims's sequence ends on
  that the APL does not say: Retribution's opener runs until the first main-hand swing,
  `window.before_first_swing.up` (the Paladin class's Lua window; windows design v6 10.3, L898). A window the term
  reads counts as the kit's. A name the APL has no sequence of is an error (CN12), as is a list `default` never calls.
  The term `time>0` binds a sequence to the fight and writes no close line (it turns false only at combat end, which
  closes every row): Beast Mastery Turret's hha (L1919). A bare sequence line is walked out of combat as well, so
  without it combat end's own poll reopened hha and the fight's last Summon Hawk carried into the next pull at step 2;
  wowsims restarts every sequence at the pull (sim.reset before PrePull). A recipe that converts a sequence wowsims
  runs only in the fight gives it this term.
- `windowVars` (`{ [variable name] = window }`): an APL variable that times "since the last shot or swing", read from
  the kit's registered window instead (rule 10: `window.<w>.up&window.<w>.elapsed<op>x`; the hunters' "Just shot"
  from `weave`). A name the APL's variables lack is an error (CN12).
- `condition` (`{ [action] = SimC expression }`): replaces the APL's condition of each cast line of that action, in
  every list (`requires` and `guard` still apply; an error when no line casts it). A deviation from wowsims, so only on
  the user's ruling, named in the recipe and under "Deviations by ruling" below (Feral's Ravage opener, R69a). A
  `cancelAura` line is addressed as `cancel_buff`, and `condition = { cancel_buff = false }` omits that line (listed in
  the `# Omitted:` header as "the recipe's condition is false"; R69a, Feral's Ravage opener). The key `cancel_buff` is shared by every `cancelAura` line, so `condition = { cancel_buff = false }` omits all of them
  in a recipe that has several.
- `seqSwap` (`{ [first member's key] = { member = n, to = key, when = expression, first = expression } }`, MP-110): swaps
  member `n` of the strictSequence that opens with that key for ability `to` while `when` holds (a player setting; apl.lua
  rule 14). The swapped-in line (under the member's gate and the sequence's condition) goes before the member's own,
  which gains `!(when)&`; the first member gains `!(when)|first` (default `cooldown.<to>.ready`); a later member opens
  after `to` while `when` holds. `to` is written bare (no focus, requires or condition of its own). A key no
  strictSequence opens with, a member out of 2..n, or a seqSwap in a recipe with `sequences = true` is an error.
  Shadow's Inner Focus option uses it.
- `talentHeld` (`{ [talent spell ID] = reason }`): reads wowsims's `talentIsKnown` of that talent as held (constant
  true: the term drops out of its `and`/`or`) on every line, each line with a `# Deviation:` header of the reason. Only
  on the user's ruling, for builds wowsims never runs (under "Deviations by ruling" below). An entry
  `{ why = reason, unless = spell ID }` holds it only while that spell is not known (`talent|!action.<key>.known`).
- `varRead` (`{ [variable name] = { why, value } }`, ROGUE-112): reads that APL variable as the wowsims value node
  `value`, translated by the usual rules, each reading line with a `# Deviation:` of `why`; a name the APL lacks raises.
  For a variable wowsims's UI derives from the build: the Rogues' "Use Slice and Dice" (Improved Slice and Dice at 3/3,
  spec.ts derivedSettings) read as `(talent.improved_slice_and_dice.rank>=3|!action.death_mark.known)` (owner rulings
  2026-12-09 and 2026-12-17: a levelling Rogue keeps Slice and Dice); the request still sends the build's constant (`vars`).
- `readMobType` (`true`, ROUND-FIX): `targetIsMobType` reads `target.creature_type='<type>'` in place of the request's
  constant. In dungeons and raids the client hides the type ("unknown"), so every type test is false there. Shadow's
  Spellblasting Potion line, with a `varRead` for the Elemental Purging buff no kit knows.
- `aplEdit` (a function of the request's APL, after `vars`) and `aplEditWhy` (ROGUE-112, owner 2026-12-17): player
  settings built into wowsims's own APL as value variables, each default the APL's own constant or behaviour, so the
  oracle plays the same with or without the edit (checked: the three Rogue logs' bodies are identical). The settings
  declaration names each variable (rule 26), `aplEditWhy` is one header `# Deviation:` line. The Rogues' nine
  (tools/wowsims/settings/rogue.lua `edit`): Slice and Dice's energy floor, combo point cap and bleeds wait, Thistle
  Tea's Death Mark and Eureka timing, Shank's and Preparation's energy caps, Preparation after Vanish, and the automatic
  cooldowns without Slice and Dice or Death Mark.
- `notes` (`{ "<sentence>", ... }`): player-facing lines added to the pack's in-game description (what the toggles
  hide, what a player gates by hand).
- `maintenance` (`{ [action] = setting key }`, rule 15): a raid debuff kept up (Protection's Demoralizing Shout, Arms's
  Thunder Clap, Guardian's Demoralizing Roar; a key needs a cast line in that spec's pack, else the translator errors,
  so a spec without one, Fury for Thunder Clap, neither names nor registers it). The action's lines (its leveling lines too) take `settings.<key>&`;
  every other line that waits on its aura (`debuff.<action>.up`, `.remains>`) reads it as "up or disabled"
  (`|!settings.<key>`). The class registers the key with `default = false` and `sim = true` (the option field
  `sim`: the harness's default, `Engine.SettingDefault`; loop.new boots in the "sim" scenario, a direct
  `headless.new` in game), one key per debuff, on the specs that cast it.
- `select` (`{ [wowsims action] = { setting = "<key>", option = "<classOptions field>", candidates = { [option value] =
  "<action key>" | false }, active = "<value name>", is = "<value name>" } }`, rule 16): a cast whose spell a class
  option picks (wowsims/forever d33930d040's `castWarlockAssignedCurse`, its option `curseOptions`). The option becomes
  a choice setting read as `settings.<key>='<snake of the option value>'`; the action is one line a candidate (none
  for a `false` one, e.g. NoCurse); `active` names the value "the selected spell's debuff is up" (false while a
  `false` candidate is selected, as wowsims's IsActive with no spell), `is` the value
  "the option is X". The build's option value (the request's `<spec>.options.classOptions`) is the default in game and
  in the harness; the header lists it (`# Setting <key> (choice of <option>: ...), default <value> ...`) and the class
  registers the key as an AceConfig `select` with those candidate keys, `default` and `sim` both the build's. A
  `select` entry the APL never uses is an error.
- `exclusive` (`{ [spell ID] = true }`): the auras wowsims gives an exclusive effect (rule 10's
  `auraShouldRefresh`); neither the DB2 nor the APL says which, so the recipe lists them from wowsims's class code.
- `executePhase` (the key the kit's execute read answers, `"execute_phase"`): wowsims's `isExecutePhase` E20.
- `leveling` (lines appended to `actions`): a real rotation ability a lower level casts for a genuine need (its buff
  or seal down or about to expire, a debuff missing, a stack low, a resource to spend), each silent at 60; never a
  recast of a still-active buff to fill an idle window (owner policy R41, below).
- `levelingFirst` (lines put first in `actions`): a form the sim starts in and the APL never casts (Balance's Moonkin
  Form), which a trailing line would never reach; silent while the form is up. They lead a non-empty precombat list
  too, so a pre-pull cast never shows before the form.
- `extra` (`{ { before = "<action>", line = "<simc line>" } }`): a line put just before the first `actions` line of
  `before`, or its last with `last = true` (the translator errors when there is none). With `first = true` (no `before`) it goes at
  the top of `actions` after the `levelingFirst` lines, the `first` lines in recipe order: a defensive line wowsims never casts (L1808: Evasion, Ice
  Block, Divine Shield, Lay on Hands, Power Word: Shield, Deterrence, Death Coil's defensive key, Barkskin outside Bear
  Form), its threshold a recipe `settings` number. Rule 25 then adds the shared content's lines (Healthstone, healing
  potion) after them and after the wowsims list's own defensive lines (Defensives toggle: Guardian's Barkskin and Frenzied
  Regeneration, Protection Paladin's low-health Stoneform), which keep wowsims's order. Only for content wowsims cannot model, never to tune a
  wowsims line, and each use names its reason in the recipe comment. The user's ruling (2026-10-21), for Warrior's
  Victory Rush: "This isn't something from wowsims, but needs to be added since it won't affect wowsims accuracy
  (wowsims never goes mob to mob so VR isn't ever a thing). Should be used just above bloodthirst (since it's a mini
  bloodthirst)."
- `settings` (`{ <key> = { default = <bool or number>, desc = "<text>" } }`): a pack setting a recipe line reads as
  `settings.<key>`, listed in the header (`# Setting <key> (<desc>), default <value>.`) after the ON/OFF groups when a
  line reads it; the class registers it beside the `wowsims_*` ones. For a recipe line a player may want to turn
  off, or a hand-written defensive line's health threshold (a number: `<action>_health`, L1808). A wowsims line's
  health threshold needs no entry: rule 23 makes it `settings.<action>_health`, its default the APL's number. (Guardian's leveling Demoralizing Roar had `demoralizing_roar_filler`; it is now governed by rule 15's
  `maintain_demoralizing_roar`, below. Faerie Fire, free, has none.)
- `chosen` (`{ setting, what, default, order, candidates = { [value] = action key }, replace, after }`, translator rule 31): a player's
  pick of which one cast a line is (Elemental's Shield): the pre-pull `replace` line becomes one line per candidate under
  `settings.<setting>='<value>'` and the same lines follow the first default-list `after` line; the class declaration registers the
  select (`tools/wowsims/settings/shaman.lua`), the header lists it. `refresh = { value, toggle, threshold, read, default }`
  (owner 2026-12-18): that value's in-combat line also needs `settings.<toggle>` (a toggle, off by default) and
  `<read><settings.<threshold>` (a number, `default`): Elemental's Water Shield Refresh and its 20% mana threshold.
- `prepullSkip` (`{ "<action>", ... }`): omits that action's `actions.precombat` lines, each listed in the header
  (the translator errors when there is none). Only under an owner ruling against a wowsims pre-pull cast, named in the
  recipe comment: Retribution's "the pre-pull must not twist; one starter seal, Seal of the Crusader" (2026-10-21)
  drops its -3 s Seal of Command.
- `omitItems` (`{ <item ID>, ... }`): a registered on-use item gets no key in this recipe, so every entry casting it
  is omitted as an unregistered item is. SM Ruin keeps out Major Spellblasting Potion (250937), so its pack stays as its
  old pin's list was (decision 1 above).

The autocast context: rule 13 reads the spec's exported log (`tests/Forever/wowsims/<spec>.log`, its "Major cooldown
used" lines), so `make wowsims-packs` needs the checked-in log; a re-export can move those lines.

Replay knobs are not recipe fields: the spec file passes them to `ws.gate` (`tests/Forever/helpers/wowsims.lua`;
`ws.replayOptions(C, spec, o)` builds the gate's set): `forms`, `hidden` (auras the client cannot see, in the truth
only), `procs` (`{ [id or "id:tag"] = true }`: neither a decision nor a cast), `totems` (`{ [key] = { slot, duration
} }`), `speed`, `regen`, `fsr`, `pull`, and from the request `creatureType` and `distance`
(`tests/Game/harness/replay.lua` `M.new`).

## The translator's rules

`tools/wowsims/apl.lua`'s header is the authority; one line each here, with what each leaves out:

1. One line per entry; `prepullActions` -> `actions.precombat`, in wowsims's `doAtValue` order (earliest first); groups
   -> called lists; variables inlined, except one whose text holds 40 or more terms (CN25): it is one
   `variable,name=v_<name>,pure=1,value=<text>` line heading the default list, read as `variable.v_<name>`, so no line
   repeats it (the engine reads such a line's value in place, as the inlined text would be: Scripts.lua's pure
   variables). Omits a prepull entry with no constant `doAtValue` or one after the pull (a time folds from
   constants, `math`, the kit's base cast time and its unhasted GCD, each a `# Deviation:` line, and a spell's travel
   time: the request's `distanceFromTarget` over the kit's `velocity`, its `flightTime` if it has one, 0 with neither, as
   wowsims's distance over missile speed; the Warlocks' Shadow Bolt / Soul Fire opener). Each
   pre-pull cast (precombat and the lists only it calls) gets a guard against recasting, a mechanical derivation from
   its ability's handler (recorded once): its own aura `!buff.<key>.up` / `!debuff.<key>.up` (none when the aura's
   duration is at most the cooldown: Bloodrage), its totem `!totem.<element>.up`, a cast with travel (the kit's
   `flightTime`, else its `velocity`) that a later line follows `action.<key>.time_since>action.<key>.travel_time`
   (L504: in game the player is out of combat until it lands, so it would show again while it flies and hide the
   next line, Shadow Brand's Corruption; none under a fixed cooldown: Charge), else none; a mutually
   exclusive group's first line (seals: each handler removes the other's aura) by every member's aura. A handler that
   raises gives no guard and a header note.
2. Omitted (and listed in the `# Omitted:` header): hidden entries, conditions folding to false, nodes the fork
   lacks (`sequence`, `resetSequence`, `schedule`, `itemSwap`, `move`, `wait`, `sequenceIsComplete`, a
   `selectedConjured` of an item no key maps, ...), an entry
   whose own action is unmapped, a call of an empty group, a non-cast action aimed at another target (`target`
   Target with an index above 0, never read as the current one; aura audit C7; a cast there is rule 21), a
   `changeTarget` rule 20 does not absorb.
3. An all-empty group is an ON/OFF switch: `settings.wowsims_<name>`, its wowsims default; the header lists it only
   when an emitted line reads it (ruling L14), and the class registers exactly those (with the recipe's `settings`).
4. `auraIsKnown`: a talent's `enabled`, an ability's `known`, else `true` (a gear or enchant aura too, worn or not:
   the branch then rests on the aura's read, Warlock Revelation); another unit's or player's aura is false; an ID
   nothing resolves is false with a header note (`auraIsKnown of the unresolved aura <id> folds false`). A recipe's
   `knownAs = { [aura ID] = talent key }` makes that aura's `auraIsKnown` the talent's `enabled` (a build's "X known"
   variable on a talent's own aura).
5. Keys from the character's ability set (kit, shared, every race): `map`, `auras`, then the set (an ability's key
   reads as an aura only where the kit registers an aura under it, else rule 12's nil: Enhancement's Stormstrike
   debuff 17364). Ignores
   `includeReactionTime`, `rank` and tags.
6. The leveling guard: a read of an unlearned ability is wowsims's nil and drops its term, as wowsims's nil
   propagation does; `tools/check_pack_levels.lua` checks every pack for it. `min` / `max` values are the engine's
   `min(...)` / `max(...)` with each term that may be nil as `(<known>&<term>)` (false, which they skip).
8. Constants: Go durations in seconds; `"N%"` as N against a percent read (`mana.pct` runs 0-100), N/100
   anywhere else (in `math`, against any other read), as wowsims reads it; a percent read inside `math`, `min` or
   `max` is unsupported (its 0-100 scale would leak); a `math` compared with a percent read is written times 100.
7. `focus`, `use_off_gcd=1` for an off-GCD ability, `leveling` and `extra` lines, `prepullSkip`, `requires`, `guard`,
   `condition`; an `and`/`or` writes a repeated term once.
9. `auraIcdIsReady`: `buff.<key>.icd_ready` for an aura declaring `icd`; else unsupported.
10. `auraShouldRefresh` only for `exclusive` auras; `cancelAura`; `autoSwingTime`; `remainingTime` as
    `fight_remains` (API-forced: on Forever the target's estimated time to die, unknown, 3600 s, with several enemies or
    no estimate; the replay world answers the log's time to its end, R42, a replay-world assumption: loops keep the
    unknown); `multipleCdUsages` without a base spell
    as wowsims's test on it (`alignCdEnd`: `fight_remains<=D|fight_remains>CD+D/2`, D the spell's buff), else true.
    `remainingTimePercent` (TR-A, L2234) as `fight_remains/(time+fight_remains)`, each comparison of it behind
    `fight_remains_known` with a `# Deviation:` line, so an unknown fight length reads false (the Hunter turrets'
    "mana behind the boss" reads not behind: the top rank, as before); `selectedConjured` as true where its item has a
    key (the line's own usability decides), else omitted.
11. `unitDistance` against a whole number as `target.within<N>`/`outside<N>` (API-forced: a bracket from range
    checks, never yards; unknown never blocks).
12. An unresolvable read drops only its branch (a deviation when wowsims has the aura or spell and the fork does not;
    each such ID is listed).
13. `autocastOtherCooldowns` / `castAllStatBuffCooldowns`: one line per cooldown the log shows wowsims using (an
    off-GCD one shown as soon as ready: a documented deviation). `autocastOtherCooldowns` also takes every racial
    cooldown the class can have (not only the sampled race's; defensive ones for a tank only), each inert for another
    race. Each ends in one `use_items` line a list (any worn offensive on-use item, not only the sampled gear's; for
    `castAllStatBuffCooldowns` a named deviation); a defensive on-use item the log names gets no line: the shared
    `use_defensive_items` line (rule 25, every pack) offers it under the spec's Defensive Item Threshold. Not modelled:
    explosives' after-GCD timing; explosives of other gear (one sampled gear set); an unmapped item is listed, not
    written.
14. `strictSequence`: consecutive lines behind `prev.1`. Deviations: nothing else is held off between members, a later
    member re-reads the sequence's condition, an outside cast of a member opens the next. With the recipe's
    `sequences = true`: one `strict_sequence,name=<first>_<last>,start_on_first=1,hold_off_gcd=1,if=<condition>`
    line with its members, in place of the chain (windows design v6 §10.1); a repeated generated name is an error.
    14b likewise: a `sequence` is one `sequence,name=<snake>,mode=continue` line (every member, a repeated one too),
    `resetSequence` a `restart_sequence` line, `sequenceIsComplete` `window.<n>.done`, no `# Window:` header; a
    member that rule 19 copies elsewhere stays there as a reader line (`window.<n>.next.<member>&...`).
15. `maintenance`: the action's lines behind its setting; other lines' reads of its aura as "up or disabled"; an
    absence read stays. Not a wowsims rule: the in-game default (off) is ours, the harness runs wowsims's (on).
16. `select`: an option-selected cast as one line a candidate under its choice setting's term; its "active" value as
    the selected candidate's debuff (false with none selected, as wowsims; another candidate's term behind its known
    test, so an unlearned one reads down and the level checker sees its guard); its "is" value as the
    setting term. Unsupported: an "is" with no field (protojson's zero value) or an unknown option value.
17. `multidot`: the DoT's cast while its DoT has at most `maxOverlap` left. With `maxDots` above 1 (option D) it
    carries `cycle_targets=1,max_cycle_targets=<maxDots>`: with Recommend Target Swaps on, the engine suggests it on
    another target while fewer enemies carry the DoT (the belief's count, `active_dot`) than the cap; a
    `# Deviation:` says wowsims keeps the first N targets, here up to N with the current one first. With 1 or none,
    the current target only.
20. Target swaps (option D): a `changeTarget` to NextTarget on "X up here and not on every target" (`dotIsActive`
    or the target's `auraIsActive`, or a select's `active`, with a `not` of the matching on-all-targets read or the
    select's `activeAll`), after a cast of X in the same list, becomes that cast's `cycle_targets=1` (each select
    candidate's line). Header: `# Cycle:`, plus one `# Deviation:` naming the swap's other terms, which the list's
    order gives. Any other changeTarget is omitted with its reason: the Warlock Bane spread and Havoc's swap away
    (no on-all-targets read of a cast), the swap back to the main target (Hekili has none).
21. A cast aimed at another target (`target` Target with an index above 0: wowsims's second target, Bane of Havoc)
    carries `other_target=1`: shown only with Recommend Target Swaps on, on another target, never on the current one.
22. Our mana under an absolute amount N (`currentMana` `<` or `<=` a number) is `(mana.lo<N&mana.pct_lo<P)`, P the
    amount's share of the kit's pool rounded up (the exported log's first "of <max> total" mana line of our
    character, the replay's UnitPowerMax to the log's whole-mana print): unchanged at the kit's pool, the share on a
    smaller one (a v0.8.0 report: a level 20 Warlock with 1132 mana shown Life Tap at full mana from `mana.lo<1800`).
    Packs at the pins: Affliction 30 (6070), Demonology 41 (6466), Shadow Brand 42 (6259), Destruction 47 (5578),
    Feral 55 (2584), Shadow 42 (4846).
29. "At most N" reads the ceiling (X3, owner D6 L1885; L2316, low-resource-test-ruling 12-19, owner "Ship in
    1.2.0"): `M.CEILING` is keyed pool -> action set, today `energy = { shank, thistle_tea, adrenaline_rush,
    shifting_power }` (the refills: an early press wastes the gain at the cap, a late one loses little). An "at most"
    comparison of a named pool's read (`<`, `<=`, the number first flipped, an odd number of `not`s flipping the side)
    reads `.hi` / `.pct_hi` instead of `.lo` / `.pct_lo` only on a line whose own action is in that pool's set and only
    against a number or a `settings.<key>`; a read inside a variable the line references counts as the line's (as
    rule 30's; Feral's two reads sit in variables at 4348258107). Rule 22's fold follows. "At least", `=`/`!=`, a pool
    inside math, a cost on the other side, a carried hold or a strictSequence condition (no own action), every
    un-named line and every rage and mana read keep the floor, as do the engine's press gates and costs. Shipped: the
    three Rogue packs' Shank, Adrenaline Rush and Thistle Tea lines, Feral's Shifting Power and Thistle Tea lines. A
    line joins only after a pack investigation shows its action gives the pool, nothing else splits the cases at the
    same number, and an early fire wastes the gain while a late one does not run the pool dry.

The second translator lane (0.7): `spellIsChanneling` is `action.<key>.channeling` for a kit ability declared
`channeled`, false for any other (CN14: Affliction's Siphon Life line); `frontOfTarget` and `targetIsMobType` fold to
the request's constants, `inFrontOfTarget` (absent: false, behind the target) and the encounter target's `mobType`
(absent: unknown, so every type test is false), each a `# Deviation:` line where its entry emits, since the client gives
no facing and the target's creature type is not read (CN16: Subtlety's Ghostly Strike, Fury's Dragonkin/Giant Spearing
Strike weave, which folds false: the target has no creature type; Shadow's `readMobType` reads it); `autoTimeToNext` MeleeAuto is `min(mainhand_remains,
offhand_remains)` and AnyAuto adds `ranged_remains` where the kit registers it (translator-5: Fury's Bloodrage,
Enhancement's AoE Chain Lightning; a hand with no weapon reads 3600 s, never; a kit without both hand
clocks leaves the entry unsupported). The weave's `wait` rows stay omitted (CN19): a `wait X if C` holds wowsims's
rotation for X, but the engine already times each line at its own ready moment, so a hold for the GCD (weave #2) is
what it does anyway, and a hold for Strider Kick (weave #3) only matters against a line below it in wowsims's order
that is ready sooner: those are the move arms of weave #4/#5 (with the Movement toggle on), which rule 19 places at
the weave call, where its held-gate carry (lines whose entry comes after the call) does not reach; a hold would need
that carry extended. The display difference
the re-pin triage found (Immolation Trap shown where wowsims kicks, repin-triage-report.md case 1) is not reproduced
by a hold: the trap's own line ranks above the weave, so its cause is untraced (the walk-in Hekili does not forecast is
the candidate); a deferral, revisited with a traced tick.

Upstream's newer values (CN4): `auraIsActiveOnAnyTarget` is `active_dot.<key>>0`, the belief's count of enemies
carrying it (option D); the other "on all/any targets" aura and DoT reads are the current target's, each a
`# Deviation:` line; of the current target, "is active" is true, "time until active" 0 and "time until it dies"
`fight_remains`; `numActiveAdds`, `remainingCastTime` and another target unit are unsupported.

`spellExpectedDpet` stays unsupported (CN5, L84). wowsims computes it from the spell's own damage formula, at the
fight's remaining time (sim/core/apl_values_spell.go `GetFloat`, upstream 4b0030a44b):
- the expected initial and tick damage, which needs coefficients, spell power, the target's modifiers and crit;
- the hasted cast and travel time;
- the ticks that land before the fight ends: 0 once the cast would land after the end.
None of these is available to Hekili. The kits model no damage (the drift report's "the kit does not model damage",
per spec). Damage and attack speed are secret in combat on Forever (probe 2026-10-13). The fight's
remaining time is an estimate at best in game (`fight_remains`, 3600 while unknown: gap AN). So a translated DPET would be a constant guess
dressed as wowsims's value. The entries stay omitted, and a spec that needs their effect keeps a recipe stand-in by
owner ruling:
- SM Ruin's DoT lines (R49): cast each DoT when it is down or within its cast time of falling. They keep the DoTs that
  wowsims's DPET keeps up, but not its "stop refreshing in the last seconds", which needs the fight's end.
- At upstream 4b0030a44b, Shadow's preset un-hides its Starshards line (`spellExpectedDpet(Starshards) >
  spellExpectedDpet(Mind Flay)` with Mind Blast at least 4 s away). Its re-export gets a new `# Omitted: default #11:
  spellExpectedDpet`. Whether it needs a stand-in is the Priest lane's question for the owner.

Any node the translator does not handle is unsupported (rule 2): a new wowsims node omits its entry rather than
mistranslating it.

## Deviations by ruling

Each is the user's ruling, recorded with its reason; the recipe header names the replay decisions it moves.
- Elemental, the Shield setting (owner 2026-12-12, sha-110; narrowed 2026-12-18, SHA-120): wowsims casts Water Shield
  once before the pull (defaults.siml, its in-combat line commented out). The pack casts the Shield setting's shield
  (Water by default, Lightning, None) before the pull; Lightning Shield, and Lightning standing in for an unknown Water
  Shield, stay up in combat. Water Shield is recast in combat only with Water Shield Refresh on (off by default, "so it
  matches wowsims") while `mana.pct_lo` is under Water Shield Refresh Threshold (20 by default: wowsims's own low-mana
  number in the same list). Fable's measure at pin 4348258107 (elemental-water-shield-ruling.md): always keeping it up
  costs 4.1% in wowsims's 180 s fight; never recasting loses 5.8 to 7.1% at 300 to 480 s without potion and rune.
- Balance, Eclipse without the reaction time (2026-12-12, Fable F1 under the standing Fable-decides rule; ledger L2237):
  wowsims 09ff1b358c's Starfire line reads `aura(eclipse).is_active(include_reaction_time=true)`, a modelled 100 ms
  human delay, so it casts one more Wrath at each Eclipse gain; the translator ignores `includeReactionTime` (rules 5, 9),
  so the pack shows Starfire the moment Eclipse is up (game accuracy over wowsims). 10 wrath -> starfire replay rows
  (druid_balance.lua header, wowsims_druid_spec.lua floor comment). Honouring it is an owner option in L2237.
- Rogue Assassination, Combat and Subtlety, Slice and Dice without Improved Slice and Dice (2026-12-09, ROGUE-REPIN;
  reworked 2026-12-17, ROGUE-112): wowsims 2ba0dc8425 casts Slice and Dice only with Improved Slice and Dice, and
  Adrenaline Rush, the in-fight Blade Flurry, Berserking and the autocast cooldowns wait on Slice and Dice. The owner:
  a levelling Rogue (no talent) keeps Slice and Dice and so its cooldowns; only a Subtlety that knows Death Mark follows
  the no-Slice branch. The recipes read the APL variable "Use Slice and Dice" with `varRead` as
  `(talent.improved_slice_and_dice.rank>=3|!action.death_mark.known)` (each reading line carries a `# Deviation:` of the
  reason; a missing variable raises); the request still sends the build's constant, so no replay decision moves.
- Rogue settings built into the APL (2026-12-17, ROGUE-112): `aplEdit` makes nine player settings value variables of
  wowsims's own APL, each default the APL's own constant or behaviour, and `aplEditWhy` is the one header Deviation.
  The re-pin step: export once with the `aplEdit` line commented out and compare the log bodies (the re-pin steps above, step 3);
  an upstream move of the edited lines makes the edit's asserts raise.
- Warrior Arms and Fury, Berserker Rage (2026-10-21): "should be guarded by a check on Improved Berserker Rage > 0
  ... only use precombat / combat if talented for the rage gain": `requires = { berserker_rage =
  "improved_berserker_rage" }`. The wowsims builds lack the talent, so wowsims's pre-pull Berserker Rage at -4.5 is a
  disagreement (one decision each; floors 0.89 and 0.91).
- Warrior Fury, the Battle Stance swap in overpower_weaving (2026-10-21): "guard against recommending battle stance if
  there won't be enough time or rage to cast overpower". wowsims's condition (Overpower: Can Cast and `gcd = 0`)
  checks only the rage before the swap (5 to 100); below Tactical Mastery (level 14, Overpower 12) the swap keeps no
  rage, and nothing compares Overpower's 5 s cooldown with the 5 s window. `guard = { ["overpower_weaving #1"] =
  { expect = "strictSequence", cond =
  "!action.overpower.known|(stance_rage_kept>=action.overpower.cost&cooldown.overpower.remains<buff.overpower_ready.remains)" } }`
  (`stance_rage_kept`: the kit's state expression for the rage a swap keeps; Tactical Mastery is a passive no priority
  reads). Keyed on that swap's entry (L2301): keyed `battle_stance` it also held the rend weave's swap until an
  Overpower window opened. Fury 2H's recipe still keys it `battle_stance`.
- Warrior Fury, the rend weave's Battle Stance swap (L2301, the Overpower guard's analogue): wowsims's swap (Rend: Can
  Cast, rage 10 to 40) checks only the rage before the swap; `guard = { ["default #22"] = { expect = "strictSequence",
  cond = "!action.rend.known|stance_rage_kept>=action.rend.cost" } }`, so the swap never keeps less rage than Rend
  costs.
- Druid Feral, the Ravage opener (owner R69, 2026-11-06): "We should have it cast Ravage if we're prowling up to a mob"
  and "the player can make the decision to not ravage if they can't get behind. We're recommending the optimal
  ability." wowsims's 'Drop Prowl for this opener' folds to always-true solo (its Ravage opener needs another druid's
  Faerie Fire, tag -1), so Prowl would be cancelled at once and Ravage never shown. `condition = { cancel_buff = false }`
  omits the cancel line and `guard = { faerie_fire = "!action.prowl.known|!buff.prowl.up" }` keeps Faerie Fire (which
  breaks Prowl) behind Ravage while Prowled. No 'behind the target' signal and no fallback timer: Ravage stays the
  first icon while Prowl is up and the target is in range; Prowl ends when Ravage lands or the player attacks. The
  replay and loop worlds do not know Prowl or Ravage, so they do not see the deviation (unit-tested in druid_spec).
- Druid Feral (and Guardian's imported Cat lines), Claw vs Shred (owner, 2026-11-11, L597-L603): solo, the mob attacks
  the player, who cannot be behind it, and Claw out-damages Shred per energy below 2 ranks of Shredding Attacks (Claw
  r2 140% + 39 for 40 energy with Ferocity, Shred r2 200% + 32 for 60, -6 a rank; both free under Clearcasting, where
  Shred wins). `guard = { shred = "(settings.behind|!target.is_targeting_player)&(talent.improved_shred.rank>=2|buff.clearcasting.up)" }`
  on every Shred line; wowsims's list has two adjacent Claw lines (A, the builder of a build without Shredding
  Attacks; B, its "Claw can replace Shred" variable and Claw's cost), and a recipe condition is keyed by action, so
  `condition = { claw = "(A)|(B')" }` gives both lines one condition (two adjacent lines of one action are their
  conditions' OR): A as generated, B' the variable's text inlined with `!action.shred.ready` replaced by
  `(!settings.behind&target.is_targeting_player|talent.improved_shred.rank<2&!buff.clearcasting.up)` and
  `energy.lo>=action.shred.cost` by `energy.lo>=action.claw.cost` (no recipe key edits part of a line, so the rest is
  the generated text, re-derived on a re-pin from a translation without the key). `target.is_targeting_player` is the core's
  UnitIsUnit("targettarget", "player"), false when secret or unknown (assume behind); `settings.behind` is the class's
  "Always Behind" option. The replay world answers that the target attacks someone else (wowsims stands behind;
  replay knob `notTargeted`) and the build has 3/3, so the replay is unchanged; the loops' mob attacks the player.
- Rogue Combat, Riposte (owner R70, 2026-11-06: "add it to the apl and make it focus=1"). A recipe `extra` line before
  Garrote (the first line left once the new pin's APL dropped its Ambush opener: re-anchored, L143):
  `riposte,use_off_gcd=1,focus=1,if=energy.lo>=action.riposte.cost`. The 5 s parry window is the kit's registered window
  `riposte` (Rogue.lua, evaluator = the client's usability answer: L138 migrated), which Riposte's own `usable` reads, so
  the line carries no window term (a recipe `extra` line cannot name a kit window: the translator treats `window.X` as a
  sequence's). wowsims never plays it (no parry on us in its fight; at 4b0030a44b the Combat SS build does not take the
  talent), so it moves no replay or loop number. Not checked in game.
- Priest Shadow, Starshards (owner 2026-11-07: Starshards by user preference replaces spellExpectedDpet default #11): upstream's
  default #11 casts Starshards when its expected damage per execution time beats Mind Flay's and Mind Blast is 4 s or more from
  ready; the translator cannot compute the first term (CN5). A recipe `extra` line before Mind Flay,
  `starshards,if=settings.prefer_starshards&(!action.mind_blast.known|cooldown.mind_blast.remains>=4)`, with the class setting `prefer_starshards` (off by
  default, no `sim` default, so the default pack and every number are as before). Only matters when Starshards is known (the
  Night Elf racial). The Human replay and loops never cast it. Not checked in game.
- Priest Shadow, Vampiric Embrace and Inner Focus on Starshards (owner 2026-12-12, L2234 MP): upstream's 09ff1b358c rotation
  carries both as comments (`# cast vampiric_embrace` after Shadow Word: Death, `# strict_sequence(cast inner_focus, cast
  starshards)` beside the live (Inner Focus, Mind Flay), defaults.siml:106 and :110). Two class settings, both off by
  default so the default pack, its replay and its floors are wowsims's as before (identical: the 09ff flip reading
  against the same recipe with the lines; for Inner Focus on Starshards that replay is vacuous, its Human build knows no
  Starshards, so its identity rests on the `when` expression being false and the Night Elf loop test in
  priest_shadow_options_spec): `use_vampiric_embrace` (an `extra` line before the Inner Focus line,
  `vampiric_embrace,if=settings.use_vampiric_embrace&!debuff.vampiric_embrace.up`) and `inner_focus_starshards` (`seqSwap`:
  Inner Focus only when Starshards is ready, both DoTs are up and neither Mind Blast nor Shadow Word: Death is ready by
  the GCD's end, as it is off the GCD and would otherwise be cast, and spent on Shadow Word: Pain, ahead of the lines
  above Starshards; Starshards after it; Mind Flay needs no Inner Focus), only with Starshards (the Night Elf racial) and
  Inner Focus known. Registered by hand in Priest.lua (not wowsims variables), Rotation section. Not checked in game.
- Priest Shadow, Shadowform in a fight (owner decision 3 of 1.3.5): upstream's f93a490633 rotation casts Shadowform before the
  pull only. The recipe keeps the line in the fight (`extra`, `shadowform,if=!buff.shadowform.up`, before the Cooldowns
  group) for a form lost on the way; it never fires in wowsims's own fight.
- Warlock, the Life Tap fallback (owner 2026-11-12, on a player's report "after putting my dots, Hekili wants me to
  spam Life Tap, even with full mana": "Life tap is not a good filler"). Every wowsims Warlock list ends in its filler
  (Affliction Wrack, Destruction Incinerate, Demonology Searing Pain, SM Ruin and Shadow Brand Shadow Bolt) then an
  unconditional Life Tap, which wowsims reaches only when the filler cannot be paid; a Warlock without that filler (a
  talent not taken, a spell not learned yet) fell through to Life Tap at any mana. Each recipe guards that last Life
  Tap, `guard = { ["default #<its entry>"] = { expect = "life_tap", cond = "!action.shadow_bolt.known|mana.lo<action.shadow_bolt.cost" } }` (the
  known test is rule 6's form, tools/check_pack_levels.lua), and Affliction, Destruction and
  Demonology add `extra = { { before = "life_tap", last = true, line = "shadow_bolt" } }` (Shadow Bolt is known at
  level 1). It is not a filler for filling's sake (R41): Shadow Bolt is the class's core cast, and it is not silent
  at 60 for a build without the filler. The builds' fillers cost less than Shadow Bolt and are always castable above
  their cost, so the replay and loop numbers do not move (measured, three seed sets). Not checked in game.
  Destruction's two Immolate refreshes, `immolate,if=!action.incinerate.known|debuff.immolate.remains<action.incinerate.cast`
  (default #16, and cooldowns #6 under Bane of Doom's last 15 s), are always true without Incinerate (a talent), so
  below 18 (no Searing Pain either), or at 60 without the talent while Bane of Doom runs out, they showed Immolate
  every GCD with Immolate up. Its recipe guards both with
  `action.incinerate.known|(action.shadow_bolt.known&debuff.immolate.remains<action.shadow_bolt.cast)`: without
  Incinerate Immolate shows only inside the filler's cast of falling off, as wowsims's own line uses Incinerate's; with
  Incinerate the lines are wowsims's.
- Warlock SM Ruin, the Shadow Trance line under Nightfall (Fable 2026-12-21 under the standing Fable-decides rule,
  PROC-CDM-121, issue #27, ledger L2415). Shadow Trance copies the Nightfall talent's ID 18094 (the Cooldown Manager
  links both), so rule 6 reads wowsims's bare `auraIsActive(17941)` (sm_ruin.build.json entry #5; aff_wrack's entry
  adds `auraIsKnown`) as true without the talent: Shadow Bolt above Corruption, Siphon Life and Immolate for a player
  before Nightfall. wowsims registers the aura only with Nightfall (talents_affliction.go:181-186) and calls an
  unresolved condition "always true. Add an 'Aura Known' check" (apl_action.go:184-185): its fallback for a missing
  check, never run by its build. The recipe guards the line, `guard = { ["default #5"] = { expect = "shadow_bolt",
  cond = "talent.nightfall.enabled" } }`; with the talent it reduces to `buff.shadow_trance.up` (the pack before the
  fix, and Affliction's line). Equal by logic, not measured separately.
- Paladins, Stoneform under Divine Shield (owner 2026-11-24, L1808): rule 13's low-health Stoneform must not
  show while Divine Shield is up, the term the Lay on Hands line has: `guard = { stoneform = "!buff.divine_shield.up" }`
  (every Paladin pack; L2164: the aura is Divine Protection's too, so it also holds before level 34). wowsims never casts Divine Shield, so no replay or loop
  number moves, and the gate's races cannot use Stoneform. Under the shield the engine forecasts its fall and queues
  the line for then (Lay on Hands the same), unit-tested in defensive_lines_spec. Not checked in game.
- Hunter Survival, every weave window taken (2026-12-18, Q3 ruling A by the Fable decider in the owner's place; L2339):
  wowsims rolls a share of missed weave windows (Weaves Made, `missed_weaves` 0.1 in every upstream Hunter build: 90%
  taken, one roll per Auto Shot) and reads it as `hunter_weave_window` on the weave's move to melee. Here every window
  is offered: the five Hunter requests send `missedWeaves = 0` (recipe `classOptions`), the translator reads
  `hunterWeaveWindow` as the constant true with a `# Deviation:` line, and raises a plain error if the request it reads
  sends any other value (the checked-in `hunter_*.json`, not the upstream `*.build.json`). The value models player
  error, not game state, so it is no spec setting; a player who lets a window go stays at range and the ranged lines
  carry on. Not the kit's `weave` window (a timing span the Survival pack does not read). With 0 no replay decision
  moves for it: the oracle never rolls.
- A strike's or shot's global cooldown under spell haste (1.3.5, live logs read by REPIN-135-PALADIN): the game
  shortens the 1.5 s of spells only; DefenseType 2 or 3 (melee, ranged) and the "ability" flag keep it. The kits say
  `gcdTime = 1.5` on such an ability: Holy Strike, Stormstrike, Distract and the Hunter's 21 keys (its strikes, shots and
  stings, the two rank keys and Call Pet). wowsims decides by school, so it shortens Serpent Sting (Nature) too: 1.456 s
  in Survival Melee's log at 3% spell haste. No replay decision moves; the forecast of the cast after a
  Serpent Sting in that log is 0.04 s late.
- Hunter, Summon Hawk's cooldown after an Arcane Shot (2026-12-19, L2357, the owner's game-accuracy-over-wowsims rule):
  wowsims 4348258107 puts Summon Hawk 6 - 0.3 x rank s after an Arcane Shot under Improved Arcane Shot (19454): Arcane
  Shot's rows carry only a CategoryCooldownMs, so spelldata/resolve_spell.go:413-425 makes its cooldown the category
  timer itself, which the talent's SPELLMOD_COOLDOWN then shortens. The live tooltip (ForeverProbe talent export) says
  the talent "does not affect the cooldown of abilities which share a cooldown with Arcane Shot", so the kit
  (Hunter.lua `shares`) and the loop world (hunter_world.lua `CATEGORY`) keep Summon Hawk's full 6 s; Arcane Shot's own
  cooldown keeps its cut. The replay world stays wowsims's (its log's Hawk presses 5.4 s after an Arcane Shot): Beast
  Mastery Turret's (2/5) forecast of three such presses is later and two polls disagree (its recipe header names the
  rows); the Survival builds take the talent with no replay row moved.

## Pack notes

What players read in a pack's description (the recipe's `notes`), and why. Warrior (the user's rulings, 2026-10-21):
- The kit's toggles: Cooldowns hides Death Wish, Sweeping Strikes and Recklessness (Arms and Fury; Recklessness also
  behind its `wowsims_recklessness` pack setting, off by default) and the racials; Defensives hides Healthstone, Disarm,
  Shield Wall, Last Stand, Stoneform and Shatter Curse (Protection casts all but Disarm); Potions hides none in
  Warrior. Bloodrage, Intimidating Shout and Mocking Blow are under no toggle.
- Protection's defensive lines (Last Stand, Shield Wall, Stoneform, Shatter Curse, Healthstone) and Guardian's
  (Barkskin, Frenzied Regeneration) wait on a health threshold the client hides; they read the hidden-value band under
  `health.known` (rule 23, owner L1805), and each pack's notes say they show only while Hekili can read the health.
- Beyond wowsims (owner L1808, "All in the next release"): every pack carries the Healthstone (30%) and the healing
  potion (25%) lines (rule 25, from the shared settings), and each class's own save as a recipe `extra` `first` line:
  Evasion 50, Ice Block 15, Divine Shield 20, Lay on Hands 15 (not while Divine Shield is up), Power Word: Shield 50,
  Desperate Prayer 40 (owner: Dwarf priests only; its `known` reads the race token, `state.race`),
  Deterrence 35, Death Coil's defensive key 35, Barkskin 50 (Balance, and Feral outside Bear Form as
  `barkskin_cat_health`; the owner: "barkskin is available in all forms", so no line is gated on a form). Each threshold is a
  per-spec setting; each line is on the Defensives toggle, so it shows in the Defensives display only.
  Stoneform (owner 2026-11-24): no aura gate (wowsims racials.go:18-48 has no dispel requirement; the game's usable
  answer decides in game). Every pack of a class that can be a Dwarf shows Stoneform, and every pack of a class that
  can be an Orc shows Shatter Curse, at or below 50% (X4, owner 2026-11-24): Protection Warrior's Stoneform from its
  wowsims line (rule 23), a tank's other defensive racial from rule 13's automatic block (wowsims autocasts it on
  cooldown: a `# Deviation:` line), every other pack's as rule 13's one line first of rule 25's. Each is a per-spec
  setting (`stoneform_health`, `shatter_curse_health`) shown only to that race.
- Protection's Demoralizing Shout (off unless Maintain Demoralizing Shout is on, rule 15) and Thunder Clap: a player
  keeps them for bosses with the per-ability Boss Encounter Only option or the Custom 1 toggle (no code change; the
  user approved the audit's proposal).
- Rend is used on every target, boss or not; Death Wish stays under Cooldowns; Sunder Armor is unchanged (the
  in-game ledger, docs/dev/ingame-ledger.md, holds its Boss Encounter Only question).

Casters and Hunter (unit-registry spec §5.4, 2026-10-22): each projectile, DoT and shot declares `expects` with its
DB2 `velocity` and `school` (checked by `make spell-data-check`). Their outcomes now pay their own casts (a projectile's
landing up to `rMax / velocity + 0.15` s after its success), so `SPELL_DAMAGE` rows reach Hekili's enemy tracker for
the first time (`ns.updateTarget`, `Engine/Sim/Events.lua:1735-1743`). Expected: the replay floors of Balance,
Affliction, Destruction, Demonology, Arcane, Fire, Frostfire, Elemental, Shadow, Smite and the three Hunter specs rise
or hold (crits now run `onCrit`, misses refund); an AoE line's target count may read higher, each such move named in
the gate's report. The melee packs keep their default types but for their non-damaging instants (2026-10-25): each
declares `expects = "debuff"` (avoids only; unit-registry spec §5.4's table).

## Classifying a disagreement (P7)

Run the replay gate with the floor at 0 and read the `wowsims:` line's `decisions on-GCD X (n) top [...]`. Work the top
three once each and record each in the recipe header under "Disagreements (P7; floor F)": the pair wowsims -> ours,
its time in the log, and one class:
- **kit**: the class file models the ability differently (a cost, a cooldown, a talent, a proc window): fix the kit
  with a test, values from `wowdb` (wowsims's spell data where the DB2 lacks a rank, by ruling).
- **world**: the replay or loop world is not the client (`tests/Game/harness/`): a replay limit (below) is named as
  one; anything else is a harness fix.
- **central**: the translator, the engine or the belief is wrong: a GAP in `docs/dev/gaps.md`, fixed centrally,
  never worked around in a lane.
- **API-forced deviation**: the client cannot tell us what wowsims knows; say which read and why.

Also list what was worked and fixed ("Worked: ...") so the next author does not redo it.

## Re-flooring

The floor is the measured `decisions on-GCD` truncated to two decimals, on the first clean run. Raise it when a change
lifts it (each central fix re-floors every pack it lifted: `test(wowsims): re-floor ...` commits). Lower it only with
the cause in a comment beside the number. Each spec file keeps the measured value and its history in that comment.

## Level brackets and liveness

`ws.live` runs the pack on the loop's own world at a level (the class's learn table from DB2, the build's talents
taken in dominant-tree order) and fails on an error, a raise, an unlisted read, no press, or an idle stretch (in
combat, the GCD free, a known on-GCD ability the world would accept, no on-GCD press: an off-GCD press such as Heroic
Strike or Maul does not end it) longer than the limit.
- Brackets: 10, 40 and 60 (Feral 20, 40, 60: Cat Form at 20).
- The limit is 6 s at the lower brackets (10, 20, 40) and `max(6 s, LIVE60)` at 60 (re-pin ruling R22), LIVE60 the
  pack's own worst idle at 60 rounded up to 0.1 s. wowsims is the oracle: its idle at 60 (pooling, running out of mana)
  is correct and never "fixed"; a lower bracket never borrows it.
- Fillers are never added for filling's sake (owner policy R41, 2026-11-05; it replaces "a lower bracket over the
  limit gets a recipe `leveling` filler, never a higher limit"). A `leveling` or `extra` line is a real ability a
  player normally uses in that rotation, cast for a genuine need, silent at 60 (`!action.<a level-60 ability>.known`);
  a recast of a still-active buff or seal to occupy an idle window is forbidden, and no line is added to pass this
  gate. An idle window with nothing useful to cast is correct: that bracket gets a measured per-bracket limit with the
  named cause `nothing useful to cast: <what is cooling / what is up>` in the spec comment (owner FYI), never where a
  real rotation ability was castable. Paladin: Retribution L10 8.4 s and L40/L60 6.4 s (Holy Strike, Judgement and
  Consecration cooling, a seal up), Protection L10 and L40 8.4 s. The 60 line and the floor must not move.
- Recorded exceptions from before R41. Fury below Bloodthirst
  (`FURY_LIVE[10] = 7.6` in `tests/Forever/wowsims_warrior_spec.lua`, the owner's call): its leveling Sunder
  Armor filler stops at five stacks since central fix 18, so the recipe's own idle at L10 (in Battle Stance, pooling
  for Heroic Strike) returns; it was 2.6 s while Sunder at five stacks filled the gaps.
- The second recorded exception (final review fix 3, the owner's call): the gate counted every press as ending an idle
  stretch until then, so an off-GCD press (Heroic Strike, Bloodrage, Maul) hid the on-GCD idle around it. Counting
  on-GCD presses only, Guardian's LIVE60 became 10.0 (its L10), a lower bracket's measurement above its own L60. Arms
  (L40 11.2) and Fury (L40 8.6) took a leveling Hamstring instead (2026-10-21), removed by R41 (2026-11-05: not a
  rotation ability, no need): their L10/L40 idles are measured limits with the named cause, `ARMS_LIVE` / `FURY_LIVE`.
- Limits of the check: one seed, no buffs; the talent order approximates how a player levels; an ID the DB2 lacks
  counts as learned at 1; levels between the brackets are not sampled (Guardian 25-41).

## Casts and channels in the worlds

A content's resolved press (`W.press`, `tests/Game/harness/world.lua`) may carry `cast` (a hard cast: the client sees
UnitCastingInfo and UNIT_SPELLCAST_START at the press with the GCD's flag, then the success and UNIT_SPELLCAST_STOP at
its end) or `channel = { length, tick, gain = { pt, amount }, effect = fn(W, e, p, n) }` (UnitChannelInfo with the
spell's ID, its 8th return, which `buff.casting.v1` and the engine's CheckChannel read, then
UNIT_SPELLCAST_CHANNEL_START, then the success at the start, with the cost; a tick every `tick` s, its gain and effect;
UNIT_SPELLCAST_CHANNEL_STOP at the end). Other presses are refused "casting" while either runs; a press with `clip = true`
stops a running channel first, and the channel's own aura (its spell's IDs, on us or its target) with it, unless the
channel's next tick or its end is within `W.QUEUE`: that tick lands first, the press is refused "casting". The loop's
driver sets `clip` on a press of another spell during our channel: the engine moved off the channel (a pack's
`interrupt_if`, through CheckChannel), and a press cuts a channel in game. Ticks landed count, later ones never come;
the GCD and cooldown checks still refuse first. The replay feeds the same events from the log: a Casting line with a cast time opens the bar, and a completed
cast of an ability the kit declares `channeled` runs until its aura's next fade (a clip, on either unit), else for the
kit's `cast`. The client's order at a channel's start (UnitChannelInfo before the success, which the engine's queue
reads) is UNMEASURED: in-game checkpoint on a class with a channel. A fight's end stops a cast in progress (central fix
31, `W.endCasts`): when our target dies, and when the loop leaves the world after its last tick, a hard cast ends with UnitCastingInfo empty,
UNIT_SPELLCAST_INTERRUPTED and UNIT_SPELLCAST_STOP (no success), and a channel with its CHANNEL_STOP, so no stale cast
start outlives the fight. That order is UNMEASURED (in-game ledger CS1): the client may fire FAILED instead of
INTERRUPTED when the target dies; the belief handles either. An unmapped item's use in a replay log is still our cast
to the client: a success of spell
`replay.UNMAPPED_SPELL` (0, no ability's), which `Events/Rows.lua` reads as "an outcome now may be that item's".

## Talent tables (spec detection)

Spec detection counts the live rank of every node a kit REGISTERS (`spec:RegisterTalents`, `ns.TreePoints`), so a missing or
mis-filed node moves a build's points between trees. The kits' tables follow Forever's tree, `ui/sim/talents/trees/<class>.json`
at the pin (generated from the game files; checked against one Warrior `/fprobe export` of 2026-10-15 only, so a fresh export
per class would confirm it). Copies live in `tests/Forever/fixtures/talent_trees/`.

- `WOWSIMS_TREES=<dir> .lua/bin/lua tools/wowsims/talents.lua all|<class> [--write]` prints or rewrites each kit's table: tree
  = the JSON's order, a spell id the kit has keeps its name (code reads `talent.<name>.rank`), a row named like an unmatched
  node is that node under its new id, other new nodes are snake_case(fancyName), rows the tree lacks are dropped unless
  `M.KEEP` (in the generator) lists them because code reads them. `--write` also refreshes the fixtures. Re-run it on a re-pin.
- `tests/Forever/talent_trees_spec.lua`: every node registered with its tree and max rank, every `talent.<name>` the kit and its
  packs read is registered, and for every recipe's talent string (decoded as `export.lua`'s `M.talents`) the counted points per
  tree equal the string's own. A pack line that reads a talent its own build does not take (a wowsims line gated on a
  talent) is not an error: the translation keeps the sim's condition.
