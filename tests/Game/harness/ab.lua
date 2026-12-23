-- tests/Game/harness/ab.lua (providers spec §4.1, decision 83): the arm (HEKILI_AB) and the floor assertions every gate
-- routes through: the default arm asserts; a provider arm records each cell in .ab/<arm>.tsv and never fails, but a
-- gated one (`gate`: shipped) records and asserts. A recorded row (M.record) is judged in no arm and written in each,
-- the default's in .ab/default.tsv.
local M = {}

M.ARMS = {
    default = { outcomes = "default", presence = "router", viewer = false },
    -- `observe`: the observer knobs the arm turns on (providers spec §4.2): the meter's events, and the hit row on us
    -- 0.48 +-0.09 s after its taken group (DM §3's measured lead; it moves those rows, so only a provider arm sets it)
    meter = { outcomes = "meter", presence = "router", viewer = false, observe = { meter = true, takenLag = 0.48 } },
    -- the Cooldown Manager arms (cdm-default decision 110): the viewer on with the loops' layout `layout`
    -- (scenarios.viewerLayout: none, buffs, fixture, mixed), on the driving instance only (loop.lua)
    ["viewer-none"] = { outcomes = "default", presence = "router", viewer = true, layout = "none" },
    ["viewer-buffs"] = { outcomes = "default", presence = "router", viewer = true, layout = "buffs" },
    ["viewer-fixture"] = { outcomes = "default", presence = "router", viewer = true, layout = "fixture" },
    ["viewer-mixed"] = { outcomes = "default", presence = "router", viewer = true, layout = "mixed" },
    -- live player auras (aura audit C1): our auras raise in combat (observer secretPlayerAuras, FR-1), so a proc aura
    -- the pack only reads (never applies) is seen only through the Cooldown Manager: `live-auras` with the class's
    -- real layout (fixture; a class without one skips the arm), `live-auras-none` with no item (every one unseen)
    ["live-auras"] = {
        outcomes = "default",
        presence = "router",
        viewer = true,
        layout = "fixture",
        observe = { secretPlayerAuras = true },
    },
    ["live-auras-none"] = {
        outcomes = "default",
        presence = "router",
        viewer = true,
        layout = "none",
        observe = { secretPlayerAuras = true },
    },
    -- the meter arm's baseline (measured by hand, not by make gate-ab): the Default with the meter arm's taken lead, so
    -- the two differ only by the leaf and its assumptions
    lagged = { outcomes = "default", presence = "router", viewer = false, observe = { takenLag = 0.48 } },
    -- the edge-anchor stress worlds (cdm-edge-anchor lane, harness only): the buffs layout, the viewer's light and dark
    -- `viewerLag` s late on both edges (0.1/0.3/0.5), our cast events late by up to 0.3 s, every aura's true duration
    -- +-10% of the pack's (loop.lua sets the world knobs from `world`)
    ["viewer-lag1"] = {
        outcomes = "default",
        presence = "router",
        viewer = true,
        layout = "buffs",
        observe = { viewerLag = 0.1 },
        world = { castJitter = 0.3, durError = 0.1 },
    },
    ["viewer-lag3"] = {
        outcomes = "default",
        presence = "router",
        viewer = true,
        layout = "buffs",
        observe = { viewerLag = 0.3 },
        world = { castJitter = 0.3, durError = 0.1 },
    },
    ["viewer-lag5"] = {
        outcomes = "default",
        presence = "router",
        viewer = true,
        layout = "buffs",
        observe = { viewerLag = 0.5 },
        world = { castJitter = 0.3, durError = 0.1 },
    },
    -- live UNIT_COMBAT (2026-11-08 dump): the amount secret, action, flag and school plain (observer.secretAmount)
    secret = { outcomes = "default", presence = "router", viewer = false, observe = { secretAmount = true } },
    -- the CDM verdict's worlds (verdict spec §5; record-only, each with edgestats: `edge`, its .ab lines' staleUp =
    -- phantom seconds): `reshuffle` re-points every viewer's frames at each target change (fake_api ViewerReshuffle);
    -- `world` knobs (loop.lua): auraOnAvoid, mobAvoid (our hits' avoid table: about a fifth of our debuff presses do
    -- not land), swapEvery (s or { lo, hi }: our target cycles through the mobs) and extraMobs (scenarios.world)
    ["viewer-reshuffle"] = {
        outcomes = "default",
        presence = "router",
        viewer = true,
        layout = "mixed",
        reshuffle = true,
        edge = true,
    },
    ["viewer-nonland"] = {
        outcomes = "default",
        presence = "router",
        viewer = true,
        layout = "buffs",
        edge = true,
        world = {
            auraOnAvoid = false,
            mobAvoid = { miss = 0.08, dodge = 0.08, parry = 0.04, block = 0, spellMiss = 0.2 },
        },
    },
    -- (L972) the non-landing world with live's secret amounts, our avoid rows lost (observer lostAvoid: no undo, as
    -- live's opener) and a map build before each fight but the first (the owner's live session rebuilt 1-3 times a
    -- fight: loop.lua `rebuild`): a missed debuff before the item's first light of the fight is closed only if the
    -- proof survived the build
    ["viewer-rebuild"] = {
        outcomes = "default",
        presence = "router",
        viewer = true,
        layout = "buffs",
        edge = true,
        rebuild = true,
        observe = { secretAmount = true, lostAvoid = true },
        world = {
            auraOnAvoid = false,
            mobAvoid = { miss = 0.08, dodge = 0.08, parry = 0.04, block = 0, spellMiss = 0.2 },
        },
    },
    ["secret-viewer-buffs"] = {
        outcomes = "default",
        presence = "router",
        viewer = true,
        layout = "buffs",
        edge = true,
        observe = { secretAmount = true },
    },
    ["secret-viewer-mixed"] = {
        outcomes = "default",
        presence = "router",
        viewer = true,
        layout = "mixed",
        edge = true,
        observe = { secretAmount = true },
    },
    ["viewer-swap"] = {
        outcomes = "default",
        presence = "router",
        viewer = true,
        layout = "mixed",
        reshuffle = true,
        edge = true,
        world = { swapEvery = { 4, 8 }, extraMobs = 2 },
    },
    -- the verdict's wrong-verdict worlds (review M4): `lateLight` { share, lo, hi } a seeded share of the viewer's
    -- lights lands lo-hi s late, past W (observer.lua: strikes and the flicker of wrong verdicts); `recast` the
    -- non-landing world with an avoided uptime press pressed again at the next free GCD (loop.lua: the recast in the
    -- verdict's drain, review M1); `reshuffleDark` viewer-swap with a re-pointed lit frame dark for one poll (fake_api)
    ["viewer-late"] = {
        outcomes = "default",
        presence = "router",
        viewer = true,
        layout = "buffs",
        edge = true,
        world = { lateLight = { 0.1, 1.2, 1.8 } },
    },
    ["viewer-recast"] = {
        outcomes = "default",
        presence = "router",
        viewer = true,
        layout = "buffs",
        edge = true,
        world = {
            auraOnAvoid = false,
            mobAvoid = { miss = 0.08, dodge = 0.08, parry = 0.04, block = 0, spellMiss = 0.2 },
            recast = true,
        },
    },
    ["viewer-swap-dark"] = {
        outcomes = "default",
        presence = "router",
        viewer = true,
        layout = "mixed",
        reshuffle = true,
        reshuffleDark = true,
        edge = true,
        world = { swapEvery = { 4, 8 }, extraMobs = 2 },
    },
}
-- Option D (owner 2026-11-11): Recommend Target Swaps in a three-mob world (the extra two with plates, the client's
-- enemy plates shown), the driver following the cycle icon (loop.lua `followCycle`); `cycle-follow-off` is its
-- toggle-off twin, the flicker reference. Record-only.
M.ARMS["cycle-follow"] = {
    outcomes = "default",
    presence = "router",
    viewer = false,
    world = { extraMobs = 2, plates = true, cycle = true, followCycle = true },
}
M.ARMS["cycle-follow-off"] = {
    outcomes = "default",
    presence = "router",
    viewer = false,
    world = { extraMobs = 2, plates = true, followCycle = true },
}
-- The hidden-value bands (LibHiddenValues integration design 5.4; lane B1, record-only): the driver's belief watches
-- through fake_lhv.lua (loop.lua; the observer's `bands` firings), the plain oracle shadow stays without; `bandDrop`
-- s after the pull the capability is lost (fake_lhv SetAvailable "unavailable", "error"; kept for the session, as the
-- real library keeps it). The health families (lanes B2, B3) and the resources (B4) read theirs. The lead arms move
-- what the bars show (observer.lua `bandLead`, `spendFirst`, `gainFirst`, all unmeasured).
M.ARMS.bands = { outcomes = "default", presence = "router", viewer = false, bands = true }
-- (L1805, the fallback proof) both libraries absent with the switch on (Hekili.bandOff false, LibStub answering neither
-- major): every reader takes its library-off path; its rows must equal the default arm's row for row.
M.ARMS["lib-absent"] = { outcomes = "default", presence = "router", viewer = false, libAbsent = true }
-- (lane aura-stacks, L2023; record-only) the live-auras world (our auras raise in combat, the class's real layout) with
-- the bands and fake_lhv's aura kind (observer `auraBands`): the priority's own-buff stack reads follow the Cooldown
-- Manager's count text; compare with live-auras, the same world without the library.
M.ARMS["aura-bands"] = {
    outcomes = "default",
    presence = "router",
    viewer = true,
    layout = "fixture",
    bands = true,
    bandKnobs = { auraBands = true },
    observe = { secretPlayerAuras = true },
}
M.ARMS["bands-drop"] = { outcomes = "default", presence = "router", viewer = false, bands = true, bandDrop = 20 }
-- The time to die (lane B8, design 2.7's jitter rule): the bands arm with the real LibTimeToDie over the fake library
-- (ttd_rig.lua), so the core's fight_remains and time_to_die answer its live estimate; each fight writes a `ttd` row
-- (loop.ttdRow: answered polls, error against the kill). Record-only: its flicker is compared with the bands arm's.
-- Its observer also feeds each mob's plate (observer.lua `plateBands`), so a past target's life moves to its plate and
-- back (LibTimeToDie minor 5).
M.ARMS.ttd = {
    outcomes = "default",
    presence = "router",
    viewer = false,
    bands = true,
    ttd = true,
    bandKnobs = { plateBands = true },
}
-- The shipped arm (L1814, Fable batch 4 I1; owner 2026-11-23 "Yes, before the tag"): the addon as it ships, every
-- switch on (Engine/Schema/Tracked.lua providersOf: the Cooldown Manager unless Hekili.cdmOff, the bands unless
-- Hekili.bandOff; Engine/Sim/Targets.lua: the time to die with the bands): the bands, the real LibTimeToDie (the ttd
-- arm's, its plain oracle told the true time left: loop.run) and the Cooldown Manager with the class's real layout
-- (tools/data/cooldownviewer's fixture; a class without one runs the viewer with no item). `gate`: it
-- asserts as the default arm does (M.check), its own floors in pack_gate.ARM_FLOORS.shipped; `make gate` runs it.
-- The client's own secrets (our auras in combat, UNIT_COMBAT amounts) are not switches of ours: not in this arm.
-- Its observer feeds each mob's plate as the ttd arm's does (LibTimeToDie minor 5 reads plates as it ships; L1841).
M.ARMS.shipped = {
    outcomes = "default",
    presence = "router",
    viewer = true,
    layout = "fixture",
    bands = true,
    ttd = true,
    bandKnobs = { plateBands = true },
    gate = true,
}
-- What live does to the hit rows on us (L1723): the measured lag (docs/research/2026-10-23-damagemeter-api.md) and the
-- amounts secret.
local LIVE_HITS = { takenLag = 0.48, secretAmount = true }
-- The live arm (L2488, Fable 2026-12-22): shipped as live feeds it. Record-only until two integration tips in a row
-- read with no miss against its rows (pack_gate.ARM_FLOORS.live) and L2512 part 3 is traced. Only the six labels whose
-- belief reads hit amounts on us run (tag #live: Makefile GATE_BODY): Guardian and the five Warriors. `agreement`:
-- pack_gate writes each label's agreement as a row of its own. Our own auras stay readable (the live-auras arms hide
-- them).
M.ARMS.live = { observe = LIVE_HITS, agreement = true }
for k, v in pairs(M.ARMS.shipped) do
    if k ~= "gate" then
        M.ARMS.live[k] = v
    end
end
for name, knobs in pairs({
    ["bands-lead"] = { bandLead = 1 }, -- one regen tick
    ["bands-lag"] = { bandLead = -1 },
    ["bands-spend-first"] = { spendFirst = 0.05 }, -- three frames at 60 fps: the client's delay the design allows
    ["bands-spend-late"] = { spendFirst = -0.05 },
    ["bands-gain-first"] = { gainFirst = 0.05 }, -- the display ahead of the cast's success
    ["bands-health"] = { bandPower = false }, -- the health bands alone (no power shown)
}) do
    M.ARMS[name] = { outcomes = "default", presence = "router", viewer = false, bands = true, bandKnobs = knobs }
end
-- The order arms' phase (re-review H3): presses land on the 0.2 s poll and the belief drains only there, so a delayed
-- success and its band would reach one drain. One extra cycle `midPoll` s after such a cast (loop.midPolls), inside
-- its delay: once the band shows what came first (the fake reports a change 2 frames on, 0.033 s), before the rest
-- shows (the success at 0.05 s; spend-late's spend at 0.083 s). Loops only: a replay's casts fall off the poll's grid.
M.ARMS["bands-spend-first"].midPoll = 0.04
M.ARMS["bands-spend-late"].midPoll = 0.08
M.ARMS["bands-gain-first"].midPoll = 0.04
-- bands-taken-lag, the ruled arm (L1723): LIVE_HITS in `observe` and not bandKnobs, so the oracle's world is lagged
-- too; compare it with lagged-secret, the same without bands. `observe` is HEKILI_AB's arm's alone (M.observe).
for name, bands in pairs({ ["bands-taken-lag"] = true, ["lagged-secret"] = false }) do
    M.ARMS[name] = {
        outcomes = "default",
        presence = "router",
        viewer = false,
        bands = bands or nil,
        observe = LIVE_HITS,
    }
end
M.VERDICT = {
    "viewer-reshuffle",
    "viewer-nonland",
    "secret-viewer-buffs",
    "secret-viewer-mixed",
    "viewer-swap",
    "viewer-late",
    "viewer-recast",
    "viewer-swap-dark",
    "viewer-rebuild",
}
for _, name in ipairs(M.VERDICT) do -- each with the verdict off (`novd`: loop.lua sets VI.verdictOff on the driver)
    local a = { novd = true }
    for k, v in pairs(M.ARMS[name]) do
        a[k] = v
    end
    M.ARMS[name .. "-novd"] = a
end

function M.arm()
    local a = os.getenv("HEKILI_AB")
    return (a and M.ARMS[a]) and a or "default"
end

--- def.providers for the current arm (a fresh table: the build keeps it).
function M.providers(arm)
    local p = M.ARMS[arm or M.arm()]
    return { outcomes = p.outcomes, presence = p.presence, viewer = p.viewer }
end

--- Sets the current arm's observer knobs on `k` (none in the default arm: its stream is today's).
function M.observe(k)
    for key, v in pairs(M.ARMS[M.arm()].observe or {}) do
        k[key] = v
    end
end

local function write(arm, ok, label, line)
    assert(io.popen("mkdir -p .ab")):close() -- popen: `execute` is a content key (tests/boundary_spec.lua)
    local fh = assert(io.open(".ab/" .. arm .. ".tsv", "a"))
    fh:write(label, "\t", ok and "ok" or "MISS", "\t", tostring(line), "\n")
    fh:close()
end

local batching, fails -- inside M.batch: failures wait for the end of the row (L2123); `fails` is made on the first one

local function judged(ok, label, line)
    if ok then
        return
    end
    local msg = label .. ": " .. tostring(line)
    if not batching then
        error(msg, 0)
    end
    fails = fails or {}
    fails[#fails + 1] = msg
end

function M.check(ok, label, line, arm)
    arm = arm or M.arm()
    if arm == "default" then
        return judged(ok, label, line)
    end
    write(arm, ok, label, line)
    if M.ARMS[arm] and M.ARMS[arm].gate then -- a gated arm (shipped): its row written, then judged
        return judged(ok, label, line)
    end
end

--- Runs `fn` (a row's checks): every failing field is reported, then one error raises (a field per line). A batch
--- inside a batch is part of the outer one; an error of `fn` itself is raised after the fields collected so far.
function M.batch(fn)
    if batching then
        return fn()
    end
    batching, fails = true, nil
    local ok, err = pcall(fn)
    local f = fails
    batching, fails = false, nil
    if not ok then
        error(f and (table.concat(f, "\n") .. "\n" .. tostring(err)) or err, 0)
    end
    if f then
        error(table.concat(f, "\n"), 0)
    end
end

--- A row nothing is judged on (loop.lua's "power"): written in every arm, the default's too (.ab/default.tsv); `ok`
--- false writes it as a MISS, which fails no arm.
function M.record(label, line, ok)
    write(M.arm(), ok ~= false, label, line)
end

return M
