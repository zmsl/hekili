-- tests/Forever/feral_mt_spec.lua (lane FMT, owner 2026-11-29): Feral's bleed spread on several enemies (the pack's
-- `other_target=1` Rake line and its Rip-keyed builder lines, `cycle_aura=rip`), with Recommend Target Swaps on against
-- the same world with it off (single-target play). The world: 2-4 mobs whose lives a group's damage sets (trash dying
-- in ~20 s, 30 s+ and mixed), combo points on one mob (world.lua W.comboMove; the observer answers GetComboPoints per
-- mob), the driver pressing a swapped icon on the first live mob whose truth lacks the line's key aura and STAYING there
-- (loop.lua o.stayCycle). Record-only: printed rows, never floors; the recording is tagged #bench (opt-in).
-- The damage is a MODEL scored after the run, the same for both arms (the loop world's own hit amounts are UNMEASURED
-- and it deals no bleed ticks): wowsims's per-cast averages at the pin ab0f00e4fc (fmt-research.md section 2, two mobs,
-- 180 s, single target: Shred 96 dps over 37.1 casts, Rip 159 dps over 13.2, Rake ~88 dps over 18.6, autos 100 dps),
-- each landed press of ours at its average, Rake's and Rip's bleeds by their true uptime on each mob (clipped at its
-- death), the white swings a constant 100 a second of the fight. Rend and Tear and armor are left out. Ferocious Bite at
-- its pin average per cast on one target (913-951 over 20-180 s fights, rounded).
-- Noise (round 2): one fight's dps moves +-15% between seeds, so 2 fights a world cannot show a 1-5% gain; the row
-- prints the seed-paired gain's mean and standard error, and FMT_FIGHTS=<n> runs more fights (the page's figures: 20).
local loop = require("Game.harness.loop")
local ab = require("Game.harness.ab")
local dlw = require("Forever.helpers.druid_loop_world")

local PER_CAST = { shred = 466, claw = 330, rake = 100, ferocious_bite = 940 }
local BLEED = { rake = 750 / 9, rip = 2168 / 12 } -- a second while up
local AUTO = 100
local DRAIN = 1500 -- the group's damage a second on each mob: its life is health / DRAIN (ours adds ~10%)

-- the arms: plates shown, the driver following the swap icon; `-ttd` with the bands and the real LibTimeToDie (the
-- swap count's 6 s filter only exists with the library on)
for _, lib in ipairs({ false, true }) do
    for _, on in ipairs({ true, false }) do
        ab.ARMS["fmt-" .. (on and "on" or "off") .. (lib and "-ttd" or "")] = {
            outcomes = "default",
            presence = "router",
            viewer = false,
            bands = lib or nil,
            ttd = lib or nil,
            bandKnobs = lib and { plateBands = true } or nil,
            world = { plates = true, cycle = on or nil, followCycle = true },
        }
    end
end

-- (x5's followTarget) the client's plain compare on the GUID path: our target's plate is the target
local function followTarget(o)
    local on = o.on
    o.on = function(run, steps, t)
        if on then
            on(run, steps, t)
        end
        for _, st in ipairs(steps) do
            local ctl = st.H.ctl
            if getmetatable(ctl.unitIs) == nil then
                setmetatable(ctl.unitIs, {
                    __index = function(_, k)
                        if type(k) == "string" and k:match("^nameplate%d+$") then
                            local id = ctl.guid[k]
                            if type(id) == "string" and id == ctl.guid.target then
                                return "target"
                            end
                        end
                    end,
                })
            end
        end
    end
    return o
end

-- The model's damage of run `run` (loop.fight's A), its fight time (pull to the last death) and the bleeds' uptime.
local function score(run, auras)
    local W, us = run.W, run.us
    local ids = {}
    for key, a in pairs(auras) do
        ids[a.id] = key
        for _, id in ipairs(type(a.copy) == "table" and a.copy or {}) do
            ids[id] = key
        end
    end
    local up, dmg = {}, 0 -- up[mob][key] = { from = t or nil }
    local uptime = { rake = 0, rip = 0 }
    local function close(mob, key, t)
        local u = up[mob] and up[mob][key]
        if u and u.from then
            local stop = math.min(t, u.expires, mob.diedAt or math.huge)
            if stop > u.from then
                uptime[key] = uptime[key] + (stop - u.from)
            end
            u.from = nil
        end
    end
    for _, ev in ipairs(W.truth) do
        local key = ev.kind == "aura" and ev.dst and ev.dst.kind == "mob" and ids[ev.aura]
        if key then
            up[ev.dst] = up[ev.dst] or {}
            close(ev.dst, key, ev.t)
            if ev.stacks > 0 then
                up[ev.dst][key] = { from = ev.t, expires = ev.expires }
            end
        end
    end
    for mob, keys in pairs(up) do
        for key in pairs(keys) do
            close(mob, key, math.huge)
        end
    end
    for key, n in pairs(run.pressedBy) do
        dmg = dmg + (PER_CAST[key] or 0) * n
    end
    local time = (W.killAt or W.t) - loop.PULL
    dmg = dmg + BLEED.rake * uptime.rake + BLEED.rip * uptime.rip + AUTO * time
    return dmg, time, uptime
end

-- One world: lives `lives` (seconds), arm `arm`, `fights` seeds. Returns { dps, time, swaps, landed, returns, flicker,
-- uptime, cycleShown, badShown } summed/averaged over the fights; checks each poll's swap icon (cycleShown: polls with
-- a swap icon first; badShown: of those, with combo points held on our target, or with the toggle off), each (dps per
-- fight). `landed` is the swap's key aura up on the new mob after the press: a Rip-keyed builder never applies Rip, so
-- it counts the Rake swaps only. `flicker` is the first icon's (loop.summary), every line, not the swap lines alone.
local function world(lives, arm, fights)
    local out = {
        dps = 0,
        time = 0,
        swaps = 0,
        landed = 0,
        returns = 0,
        cycleShown = 0,
        badShown = 0,
        unknownShown = 0,
        rake = 0,
        rip = 0,
        each = {},
    }
    local healths, drains = {}, {}
    local longest = 0
    for i, l in ipairs(lives) do
        healths[i], drains[i] = DRAIN * l, { mob = i, dps = DRAIN }
        longest = math.max(longest, l)
    end
    local swaps = ab.ARMS[arm].world.cycle
    local runs, order = {}, {}
    local o = {
        arm = arm,
        duration = longest + 20,
        mobHealths = healths,
        drains = drains,
        comboTarget = true,
        stayCycle = true,
    }
    o.on = function(run, steps, t)
        if steps[1].plain then -- run B, the oracle driving alone
            return
        end
        if not runs[run] then
            runs[run], order[#order + 1] = true, run
        end
        local rec = t >= loop.PULL and steps[1].H.Hekili.Engine.Output.Primary.recs[1]
        if rec and rec.indicator == "cycle" then
            out.cycleShown = out.cycleShown + 1
            if (steps[1].H.ctl.comboPoints.target or 0) > 0 or not swaps then
                out.badShown = out.badShown + 1
            end
            -- (owner 2026-11-30, L2090) the swap lines read `target.ttd_known`: never while the fight has no estimate
            if steps[1].H.Hekili:GetGreatestTTD() >= 3600 then
                out.unknownShown = out.unknownShown + 1
            end
        end
    end
    followTarget(o)
    local record, check = ab.record, ab.check
    ab.record = function() end
    ab.check = function(ok, label, line) -- record-only: a bands row is unjudged across a death (h-hw review Minor 1)
        assert(ok or label == "bands", label .. ": " .. tostring(line))
    end
    local L = loop.new(dlw.Feral)
    local ok, m = pcall(loop.tally, L, fights, o)
    ab.record, ab.check = record, check
    assert(ok, m)
    local auras = { rake = L.oracle.Hekili.Class.auras.rake, rip = L.oracle.Hekili.Class.auras.rip }
    for _, a in ipairs(order) do
        local d, time, u = score(a, auras)
        out.dps = out.dps + d / time / #order
        out.each[#out.each + 1] = d / time -- per fight, in seed order (the paired gain)
        out.time = out.time + time / #order
        out.swaps, out.landed = out.swaps + a.cyclePresses, out.landed + a.cycleLanded
        out.returns = out.returns + a.cycleReturns
        out.rake, out.rip = out.rake + u.rake / #order, out.rip + u.rip / #order
    end
    out.flicker = loop.summary(m).flicker
    return out
end

local WORLDS = {
    { "2 mobs 20 s", { 20, 20 } },
    { "3 mobs 20 s", { 20, 20, 20 } },
    { "4 mobs 20 s", { 20, 20, 20, 20 } },
    { "2 mobs 40 s", { 40, 40 } },
    { "3 mobs 40 s", { 40, 40, 40 } },
    { "4 mobs 40 s", { 40, 40, 40, 40 } },
    { "mixed 60+20+20", { 60, 20, 20 } },
    { "mixed 90+30+20+20", { 90, 30, 20, 20 } },
}

describe("Feral bleed spread on several enemies: the cheap properties (lane FMT) #druid", function()
    it("one mob: no swap icon ever; the toggle off: none either; no library: none", function()
        local one = world({ 30 }, "fmt-on", 1)
        assert.are.equal(0, one.cycleShown)
        local off = world({ 30, 30 }, "fmt-off", 1)
        assert.are.equal(0, off.cycleShown)
        local nolib = world({ 20, 20, 20 }, "fmt-on", 1)
        assert.are.equal(0, nolib.cycleShown)
        assert.are.equal(0, nolib.badShown)
    end)
end)

-- the long recording (about 6 minutes on LuaJIT): opt-in, `busted --tags=bench tests/Forever/feral_mt_spec.lua`
describe("Feral bleed spread on several enemies: the recorded worlds (lane FMT, record-only) #bench", function()
    for _, lib in ipairs({ "", "-ttd" }) do
        it("swaps only at 0 combo points; gains and flicker against single-target play (" .. lib .. ")", function()
            local FIGHTS = tonumber(os.getenv("FMT_FIGHTS")) or 2
            local shown = 0
            for _, w in ipairs(WORLDS) do
                local on, off = world(w[2], "fmt-on" .. lib, FIGHTS), world(w[2], "fmt-off" .. lib, FIGHTS)
                -- the seed-paired gain: its mean and standard error over the fights
                local n, mean, var = math.min(#on.each, #off.each), 0, 0
                for i = 1, n do
                    mean = mean + (on.each[i] / off.each[i] - 1) / n
                end
                for i = 1, n do
                    var = var + (on.each[i] / off.each[i] - 1 - mean) ^ 2 / math.max(1, n - 1)
                end
                print(
                    (
                        "\nFMT%s %s: dps on %.1f off %.1f (%+.1f%%; paired %+.1f%% se %.1f, %d fights), fight %.1f/%.1f s"
                        .. " | swaps %d landed %d returns %d | flicker on %.2f off %.2f /min | swap icon polls %d"
                        .. " | uptime rake %.0f/%.0f rip %.0f/%.0f s"
                    ):format(
                        lib,
                        w[1],
                        on.dps,
                        off.dps,
                        100 * (on.dps / off.dps - 1),
                        100 * mean,
                        100 * math.sqrt(var / n),
                        n,
                        on.time,
                        off.time,
                        on.swaps,
                        on.landed,
                        on.returns,
                        on.flicker,
                        off.flicker,
                        on.cycleShown,
                        on.rake,
                        off.rake,
                        on.rip,
                        off.rip
                    )
                )
                assert.are.equal(0, on.badShown, w[1] .. ": a swap icon with combo points held on our target")
                assert.are.equal(0, off.cycleShown, w[1] .. ": a swap icon with the toggle off")
                assert.are.equal(
                    0,
                    on.unknownShown,
                    w[1] .. ": a swap icon while the fight has no time-to-die estimate"
                )
                shown = shown + on.cycleShown
            end
            if lib == "" then -- no library: no estimate ever, so no swap ever (the library-off fallback)
                assert.are.equal(0, shown, "a swap icon with the library off")
            else -- the library on: the swaps still show once the fight has an estimate
                assert.is_true(shown > 0, "no swap icon with the library on")
            end
        end)
    end
end)
