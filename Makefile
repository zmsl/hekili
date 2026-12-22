# Headless checks for Hekili (Forever). Run `make bootstrap` once, then `make check` before every commit.
# StyLua and lua-language-server come from mise (mise.toml); the rest from .lua/ (scripts/bootstrap.sh).
LUA_ENV := .lua
# The busted runs (test, test-<tag>, gate bodies, accuracy, bench) use LuaJIT with the compiler on (scripts/busted_lj.sh, the
# .lj/ env); `make LUA_VM=puc ...` runs them on PUC 5.1.5 as before. Everything else (`make syntax` = PUC `luac -p`, the
# game is Lua 5.1 and LuaJIT accepts goto, which the client rejects; the lua tools; luacheck) stays on PUC.
LUA_VM ?= luajit
BUSTED := $(if $(filter puc,$(LUA_VM)),$(LUA_ENV)/bin/busted,scripts/busted_lj.sh)
LUACHECK := $(LUA_ENV)/bin/luacheck
LUAC := $(LUA_ENV)/bin/luac
PYV := $(LUA_ENV)/venv/bin/python# the bootstrap venv: has the pinned Pillow
LUA := $(if $(wildcard $(LUA_ENV)/bin/lua),$(LUA_ENV)/bin/lua,lua5.1)

.PHONY: accuracy gate gate-ab gate-body gate-ab-body bootstrap lint fmt fmt-check typecheck test test-serial test-fast test-loop test-party test-druid test-rogue test-paladin test-shaman test-hunter test-mage test-priest test-warlock bench bench-ta spell-data-check cdv-coverage syntax api-check \
	packs-check apl-goldens apl-variant-inputs apl-variants-scaled tools-test wiki-build wiki-tables wiki-check check check-full packs package package-check wowsims-cli wowsims-sim-cli wowsims-export wowsims-onuse wowsims-siml wowsims-learn shared-auras wowsims-packs wowsims-settings test-wowsims

bootstrap:
	scripts/bootstrap.sh

lint:
	$(LUACHECK) -q .

fmt:
	stylua .

fmt-check:
	stylua --check .

typecheck:
	lua-language-server --check . --checklevel=Error --logpath $(LUA_ENV)/lsp-log

# The headless loop's 20-fight Arms gate (#loop) and party report (#party), the Druid harness gates at the GCD
# kinds design's fight counts (#druid), the 20-fight Rogue (#rogue), Paladin (#paladin), Shaman (#shaman), Hunter
# (#hunter), Mage (#mage), Priest (#priest) and Warlock (#warlock) gates and the benchmark (#bench) run only behind their own targets.
TEST_EXCLUDE := --exclude-tags=party,loop,druid,rogue,paladin,shaman,hunter,mage,priest,warlock,bench
# #puc specs depend on PUC's hash order (the checked-in generated pack blocks encode in pairs() order; the English text
# golden's Options build): under LuaJIT they run in a second PUC pass (`--tags=puc`), never in the LuaJIT one.
ifeq ($(LUA_VM),puc)
PUC_PASS := :
PUC_EXCL :=
else
PUC_EXCL := ,puc
TEST_EXCLUDE := $(TEST_EXCLUDE)$(PUC_EXCL)
PUC_PASS := BUSTED=$(LUA_ENV)/bin/busted scripts/busted_parallel.sh --tags=puc
endif

# One busted process per spec file, in parallel (scripts/busted_parallel.sh); `make test-serial` is the one-process run.
# The unit tier runs with the compiler off (LJ_JIT=off, scripts/busted_lj.sh): its zero-allocation specs read
# collectgarbage("count"), which counts the JIT's trace allocations. The loop tags, gates, accuracy and bench keep it on.
test:
	LJ_JIT=off BUSTED=$(BUSTED) scripts/busted_parallel.sh $(TEST_EXCLUDE)
	$(PUC_PASS)

test-serial:
	LJ_JIT=off $(BUSTED) $(TEST_EXCLUDE)
	$(PUC_PASS)

# The edit loop: skips the harness gate specs tagged #slow (hundreds of simulated fights); `make check` runs them.
test-fast:
	LJ_JIT=off $(BUSTED) --exclude-tags=slow,party,loop,druid,rogue,paladin,shaman,hunter,mage,priest,warlock,bench$(PUC_EXCL)
	$(PUC_PASS)

# The merge gate: check-full (never skips), then every 20-fight loop tag in one scripts/busted_parallel.sh run (one busted process per
# spec file, nproc - 2 at a time for the whole gate, at least 1). `make test-<tag>` runs one tag the same way, nproc
# at a time.
comma := ,
GATE_TAGS := loop,party,druid,rogue,paladin,shaman,hunter,mage,priest,warlock
LOOPS = $(addprefix test-,$(subst $(comma), ,$(GATE_TAGS)))
GATE_LOCK ?= /tmp/hekili-gate.lock
# One gate at a time per machine (flock): the loops assert a CPU budget per update (process CPU time, os.clock) that
# another gate's load would still inflate through shared cores.
# HEKILI_AB is never passed through from the shell (tests/Game/harness/ab.lua reads it per call, so a leaked one would
# turn a plain gate or check into a record-only provider arm): only the gate sets it, through AB_ARM (gate-ab, per
# arm) and for its shipped body.
unexport HEKILI_AB
# Two arms gate (L1814): the default (no bands, time to die or Cooldown Manager: every floor's reference) and `shipped`
# (the addon as it ships, all three on; its own floors in pack_gate.ARM_FLOORS.shipped), one body each in one lock hold,
# the shipped arm's rows in .ab/shipped.tsv (emptied first). AB_ARM=<arm> runs that arm's body alone (gate-ab); the
# record-only `live` arm (L2488) its six 20-fight specs only (tag #live). Each body prints its arm and start time first.
GATE_BODY = echo "gate: arm $(or $(1),default) from $$(date +%T)" && env $(if $(1),HEKILI_AB=$(1)) BUSTED=$(BUSTED) BUSTED_JOBS=$$(($$(nproc) > 3 ? $$(nproc) - 2 : 1)) scripts/busted_parallel.sh --tags=$(if $(filter live,$(1)),live,$(GATE_TAGS))
gate: check-full
	flock $(GATE_LOCK) sh -c '$(call GATE_BODY,$(AB_ARM))$(if $(AB_ARM),, && mkdir -p .ab && : > .ab/shipped.tsv && $(call GATE_BODY,shipped)) && echo "gate: done $$(date +%T)"'

# The per-spec accuracy table (.accuracy/report.{json,md}, gitignored): every loop and wowsims spec file once, three
# seed sets, under the gate lock for the whole run. Dev tooling: not part of gate or check (tools/accuracy/).
accuracy:
	flock $(GATE_LOCK) env BUSTED=$(BUSTED) GATE_TAGS=$(GATE_TAGS) tools/accuracy/run.sh
	$(LUA) tools/accuracy/report.lua

# The A/B (providers spec §4.1): the gate once per arm on the same seeds; the provider arms record in .ab/<arm>.tsv.
# The four viewer arms (cdm-default decision 110) differ by the Cooldown Manager layout (scenarios.viewerLayout); the
# CDM verdict's worlds (verdict spec §5, review M4) follow, each with its verdict-off twin (-novd); the live-auras arms
# (aura audit C1) hide our own auras in combat, as live, so only the Cooldown Manager shows them; the bands arms
# (LibHiddenValues lanes B1-B4: the health and resource families read them) watch through the fake library, bands-drop
# losing it mid-fight; ttd (lane B8) adds the real LibTimeToDie over it.
AB_ARMS ?= meter viewer-none viewer-buffs viewer-fixture viewer-mixed \
	viewer-reshuffle viewer-reshuffle-novd viewer-nonland viewer-nonland-novd \
	secret-viewer-buffs secret-viewer-buffs-novd secret-viewer-mixed secret-viewer-mixed-novd \
	viewer-swap viewer-swap-novd viewer-late viewer-late-novd viewer-recast viewer-recast-novd \
	viewer-swap-dark viewer-swap-dark-novd viewer-rebuild viewer-rebuild-novd live-auras live-auras-none \
	bands bands-drop ttd
gate-ab:
	rm -rf .ab
	$(MAKE) gate
	$(foreach a,$(AB_ARMS),$(MAKE) gate AB_ARM=$(a) &&) true
	@wc -l .ab/*.tsv

# The gate's body alone (review S6): the loops under the lock, no check-full first (run `make check` once before).
gate-body:
	flock $(GATE_LOCK) sh -c '$(call GATE_BODY,$(AB_ARM))'

# gate-ab without a check-full per arm: the default arm's body, then each of AB_ARMS's (a subset: AB_ARMS="a b"), each
# arm's output in .ab/<arm>.log (the default's .ab/default.log, for scripts/results.sh); compare with scripts/ab_delta.sh.
gate-ab-body:
	rm -rf .ab
	mkdir -p .ab
	$(MAKE) gate-body > .ab/default.log 2>&1
	@# a provider arm's failed spec (an assert outside ab.check: viewer-swap's self-check) stops no other arm
	$(foreach a,$(AB_ARMS),$(MAKE) gate-body AB_ARM=$(a) > .ab/$(a).log 2>&1 || echo "gate-ab-body: $(a) failed, see .ab/$(a).log";) true
	@wc -l .ab/*.tsv

$(LOOPS): test-%:
	BUSTED=$(BUSTED) scripts/busted_parallel.sh --tags=$*

# Per-Update time and allocation of headless Arms (tests/Forever/bench_spec.lua); not part of `check`.
bench:
	$(BUSTED) --tags=bench tests/Forever/bench_spec.lua

# The unit registry and ticket pool microbenchmark (unit-registry spec §10): rows/s, ms/row and ms per frame tick
# against hard budgets and a rows/s floor (tools/bench_ta_floor.lua); not part of `check`.
bench-ta:
	$(LUA) tools/bench_ta.lua

# The packs' declared expects/velocity/school/ticks against DB2 (unit-registry spec 5.5): SpellMisc, SpellEffect from
# $WOW_DB2; dev-only, outside `make check` (CI has no DB2 file). A rank with no DB2 row is a note; a mismatch fails.
spell-data-check:
	$(LUA) tools/check_spell_data.lua | python3 -I tools/check_spell_data.py

# The packs' auras the Cooldown Manager tracks vs the ones modelled, per tools/data/cooldownviewer/<CLASS>.lua: a
# dev-only coverage report (providers spec decision 81); not part of check, never fails.
cdv-coverage:
	$(LUA) tools/check_cooldown_viewer.lua

# The wowsims/forever packs (docs/superpowers/plans/2026-10-19-wowsims-packs.md). Dev-only, outside `make check`:
# wowsims-cli builds the upstream CLI in the checkout (Go, protoc and protoc-gen-go on PATH; the export uses
# wowsims-sim-cli's wowsimcli-sim-pin), wowsims-export SPEC=<spec> exports one recipe's request and log,
# wowsims-learn CLASS=<TOKEN> the class's learn levels. wowsims-packs (CI-safe)
# rewrites every wowsims pack's .simc from the checked-in requests.
WOWSIMS ?= $(HOME)/src/wowsims-forever
wowsims-cli:
	cd $(WOWSIMS) && make sim/core/proto/api.pb.go && go build --tags=with_db -o wowsimcli-amd64-linux ./cmd/wowsimcli/cli_main.go

# wowsims-sim-cli: the oracle CLI (wowsimcli-sim-pin) that `export.lua export`, `siml` and `rerun` use, from a checkout at
# export.lua's pin with that pin's oracle patches (tools/wowsims/sim-pin/build.sh; docs/dev/wowsims-packs.md "Oracle patches").
wowsims-sim-cli:
	sh tools/wowsims/sim-pin/build.sh $(WOWSIMS)

wowsims-export:
	WOWSIMS=$(WOWSIMS) $(LUA) tools/wowsims/export.lua export $(SPEC)

# wowsims-siml SPEC=<spec>: the recipe's .siml build as tests/Forever/wowsims/<spec>.build.json (export runs it too).
wowsims-siml:
	WOWSIMS=$(WOWSIMS) $(LUA) tools/wowsims/export.lua siml $(SPEC)

shared-auras:
	python3 -I tools/gen_shared_auras.py $(PIN)

# wowsims-onuse WOWSIMS=<checkout at the pin>: the on-use item export (Go, tools/wowsims/onuse/main.go: every on-use item
# the pin registers as a major cooldown, with its run-time kind) into tools/wowsims/onuse/onuse.tsv and left_out.tsv,
# then Hekili_Shared Items.lua's generated ON_USE block from it (tests/tools/test_gen_on_use.py checks both).
wowsims-onuse:
	sh tools/wowsims/onuse/run.sh $(WOWSIMS)
	python3 -I tools/wowsims/onuse/gen.py

wowsims-learn:
	$(LUA) tools/wowsims/export.lua learn $(CLASS)

wowsims-packs:
	for r in tools/wowsims/specs/*.lua; do [ -e "$$r" ] || continue; $(LUA) tools/wowsims/export.lua pack $$(basename $$r .lua) || exit 1; done

# The wowsims settings' registrations (tools/wowsims/settings.lua) of each class with a declaration, from its packs'
# headers: run after wowsims-packs.
wowsims-settings:
	for d in tools/wowsims/settings/*.lua; do [ -e "$$d" ] || continue; $(LUA) tools/wowsims/settings.lua write $$(basename $$d .lua) || exit 1; done

# The wowsims replay and leveling gates (#wowsims; `make check` runs them too, in its #slow tier).
test-wowsims:
	$(BUSTED) --tags=wowsims

# PUC `luac -p` on purpose, never LuaJIT: the client is Lua 5.1 (goto is a syntax error there, and LuaJIT accepts it).
syntax:
	git ls-files -z '*.lua' | xargs -0 -n 200 $(LUAC) -p

api-check:
	LUACHECK=$(LUACHECK) bash tools/check_api_reads.sh
	bash tools/check_engine_reads.sh
	bash tools/check_border.sh
	bash tools/libhiddenvalues/check_standalone.sh
	bash tools/libtimetodie/check_standalone.sh
	python3 -I tools/vendor_libs.py --check

# The generated RegisterPack blocks match src/Hekili_*/APLs/ (make_pack writes only a changed file, so `make -j` is safe).
packs-check: wowsims-packs packs
	git diff --exit-code src

# The APL goldens (tests/Forever/fixtures/apl_golden/, lane T0). apl-goldens rewrites them after an intended parser or
# compiler change (name its cause in the commit); then `.lua/bin/busted --tags=puc` on the two specs must pass on PUC.
# apl-variant-inputs refreezes the variants' inputs from today's .simc files and rewrites the variant goldens (only on a
# commit with no parser or compiler change). apl-variants-scaled is the runner tier: about 200,000 variants (scale 181)
# dumped to APL_VARIANTS_DIR, no compare; run it on the old and the new tree and `diff -r` the two directories.
# The variables are never passed through from the shell: a leaked APL_GOLDEN=update would rewrite and pass.
unexport APL_GOLDEN APL_VARIANT_INPUTS APL_VARIANTS_OUT APL_VARIANTS_SCALE
# The kit layout specs' opt-in switches (tools/kit_png.sh, the full sweep): never part of a make run.
unexport KIT_PAGES KIT_SWEEP_FULL
# An empty value (defined but blank, as the runner passes it) falls back to 181 too; `?=` alone would keep it empty.
override APL_VARIANTS_SCALE := $(or $(strip $(APL_VARIANTS_SCALE)),181)
APL_VARIANTS_DIR ?= build/apl_variants
APL_SPECS := tests/Forever/apl_golden_spec.lua tests/Forever/apl_variants_spec.lua
apl-goldens:
	APL_GOLDEN=update LJ_JIT=off $(BUSTED) --exclude-tags=puc $(APL_SPECS)

apl-variant-inputs:
	APL_VARIANT_INPUTS=update APL_GOLDEN=update LJ_JIT=off $(BUSTED) --exclude-tags=puc tests/Forever/apl_variants_spec.lua

apl-variants-scaled:
	mkdir -p $(APL_VARIANTS_DIR)
	APL_VARIANTS_SCALE=$(APL_VARIANTS_SCALE) APL_VARIANTS_OUT=$(APL_VARIANTS_DIR) $(BUSTED) --exclude-tags=puc --filter='variants import' tests/Forever/apl_variants_spec.lua

# The wiki's generated tables (docs/wiki/README.md): wiki-build writes a copy of docs/wiki/ to build/wiki/ with the
# regions between GENERATED markers filled (one headless boot per class, the collectors tools/wiki/manifest.lua names);
# docs/wiki/ keeps its regions empty. wiki-check fails on a malformed or unknown marker, a dead link, a bold label or
# command that names nothing, an expression that no longer evaluates, an unreviewed command or banned content (open
# TODO placeholders are warnings).
WIKI_OUT ?= build/wiki
wiki-build:
	$(LUA) tools/wiki/gen.lua build "$(WIKI_OUT)"
	$(PYV) -I tools/wiki/accuracy_image.py docs/wiki/data/accuracy.json "$(WIKI_OUT)/images/Accuracy-1.png"

wiki-tables: wiki-build

wiki-check:
	$(LUA) tools/wiki/gen.lua check

# Offline tests of the release tools (tools/release_notes.py, cf_upload.py, changelog_release.py): no network, no keys.
tools-test:
	$(PYV) -m unittest discover -s tests/tools -t tests/tools

# `make check` skips (one line) when every input matches the last green run (scripts/check_stamp.sh); FULL=1 runs it.
# check-full: the four long checks at once (-Otarget keeps each one's output whole), then the short serial tail (Apple make 3.81 lacks -O, so there the output interleaves); one
# exit code. The begin and write lines hold no $(MAKE), so `make -n` never runs them; make stops at the first failing
# line, so write (the stamp) runs only after both stages pass. A command-line override other than FULL (a subset or
# another tool) or -i/-e (errors ignored, environment over the Makefile) never skips and never stamps.
# FULL=1 also runs the Warlock 20-fight gate (make test-warlock, L633): a lane that edits it sees its red before integration
# does; `make gate` runs every tag itself, so a plain check-full leaves it out (`make gate FULL=1` runs the Warlock gate twice, plain gate once).
# shortcut: a failed or killed run leaves its start manifest in /tmp; harmless, write is the only reader.
STAMP_START := $(shell mktemp -u /tmp/hekili-check-start.XXXXXX)
STAMP_OFF := $(strip $(filter-out FULL=%,$(MAKEOVERRIDES)) $(findstring i,$(firstword $(filter-out --%,$(MAKEFLAGS)))) $(findstring e,$(firstword $(filter-out --%,$(MAKEFLAGS)))))
check:
	@if [ -z "$(FULL)$(STAMP_OFF)" ] && scripts/check_stamp.sh test; then :; else $(MAKE) check-full; fi

check-full:
	@$(if $(STAMP_OFF),echo "check: command-line overrides or -i/-e; this run leaves no stamp",scripts/check_stamp.sh begin $(STAMP_START))
	$(MAKE) -j4 $(if $(filter 3.%,$(MAKE_VERSION)),,-Otarget) lint fmt-check typecheck test
	$(if $(FULL),$(MAKE) test-warlock)
	$(MAKE) syntax api-check packs-check tools-test wiki-check
	@python3 tools/locales.py --report || true  # information only: untranslated keys per language, never a failure
	@$(if $(STAMP_OFF),:,scripts/check_stamp.sh write $(STAMP_START))

# Rewrites each class file's RegisterPack blocks from its APLs/ (tools/make_pack.lua write), re-dating a class (today,
# or PACK_DATE=YYYYMMDD) only when its blocks change; not part of `check`.
packs:
	for d in src/Hekili_*/APLs; do c=$${d#src/Hekili_}; $(LUA) tools/make_pack.lua write $$(echo $${c%/APLs} | tr A-Z a-z) || exit 1; done

# The BigWigs packager run locally, no upload (-d): zip in .release/ (docs/publishing/README.md). Needs network once.
PACKAGER_REF ?= e50a250f8705041e40f2fa1ddcb280a686d65aa0
package:
	@mkdir -p $(LUA_ENV)
	@test -s $(LUA_ENV)/release-$(PACKAGER_REF).sh || curl -fsSL https://raw.githubusercontent.com/BigWigsMods/packager/$(PACKAGER_REF)/release.sh -o $(LUA_ENV)/release-$(PACKAGER_REF).sh
	bash $(LUA_ENV)/release-$(PACKAGER_REF).sh -d -l -r $(CURDIR)/.release

package-check: package
	bash tools/check_package.sh "$$(ls -t .release/Hekili-*.zip | head -1)"
