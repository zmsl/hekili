-- tests/Forever/ttd_multi_spec.lua (lane h-hw, multi-target time to die: tests only): harness worlds with several enemy
-- lives. scenarios.world's `mobHealths` gives each mob its own health, `drains` (a party member's damage on a mob that
-- is not our target) makes the lives differ, and the fight's truth is the last death (W.killAt; world.lua W.livesLeft).
-- Each fight writes a record-only `ttdm` row (loop.ttdmRow): the error of the core's fight_remains against that truth and
-- of target.time_to_die against the target's own death. No floors here: the integration branch floors the rows. The
-- worlds carry no boss tokens (fake_lhv is held to the real library, which has none).
--   W1 one long life + two adds; W2 the same, our target swapping to the adds and back; W3 two long lives;
--   W4 a trash pack of 15/25/40/60 s; W5 the library off (today's answers: 3600); W6 a plate token reused at once.
local loop = require("Game.harness.loop")
local ab = require("Game.harness.ab")
local ww = require("Forever.helpers.warrior_world")

local UNKNOWN = 3600

-- (x5 fix round M1; round 2 ruling: read time) The client's plain compare on the GUID path: our target's plate is the
-- target (UnitIsUnit(plate, "target")), so it is no join member and takes no slot, as in game. The fake answers it from
-- ctl.unitIs only; here an __index answers a nameplateN whose GUID plainly equals the target's at the moment it is read
-- (a swap, W6's reused token), an explicitly set key wins, and a secret GUID answers nil. Installed at the first tick's
-- end (o.on, the only hook), before the pull.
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

-- One fight of `o` on a fresh boot: the ttdm row's line, the run and the instance.
local function fight(o, arm, seed)
    followTarget(o)
    local L, rows = loop.new(ww), {}
    local record, check = ab.record, ab.check
    ab.record = function(label, line)
        rows[label] = line
    end
    ab.check = function(ok, label, line) -- every row kept; only the bands row goes unjudged: its target containment is
        -- not modelled across a death and a retarget (est 0 against the next mob's band), an open limit (h-hw review Minor 1)
        rows[label] = line
        if label ~= "bands" then
            assert(ok, label .. ": " .. tostring(line))
        end
    end
    o.arm, o.trace = arm, false
    local ok, run = pcall(loop.run, L, seed, o, { { H = L.us } })
    ab.record, ab.check = record, check
    assert(ok, run)
    assert.are.same({ 0, 0 }, { run.errors, run.raises })
    return rows.ttdm, run, L
end

-- Our damage a second on the first mob (the calibration fight the ttd arm's oracle uses).
local rateMemo
local function ourRate()
    rateMemo = rateMemo or loop.truthRate(loop.new(ww).content, { duration = 60, arm = "ttd" }).A
    return rateMemo
end

-- lives: seconds each mob lives; the first is ours (its health from our rate), the others drained by the group.
local function world(lives)
    local rate = ourRate()
    local o = { mobHealths = {}, drains = {}, duration = 150 }
    for i, life in ipairs(lives) do
        if i == 1 then
            o.mobHealths[1] = rate * life
        else
            local dps = 100
            o.mobHealths[i] = dps * life
            o.drains[#o.drains + 1] = { mob = i, dps = dps }
        end
    end
    return o
end

-- (lane x5) The wobble of a time-to-die series sampled at each poll of ours: `samples[k] = { t, est }` (UNKNOWN for none).
-- Between two live polls a perfect countdown moves by -dt, so d = est_k - est_(k-1) + dt is the wobble; returned: live
-- polls, median and p90 of |d|, up-steps (d > 0.5 s) and flips between unknown and live.
local function wobble(samples)
    local ds, live, ups, flips = {}, 0, 0, 0
    for k = 1, #samples do
        local t, e = samples[k][1], samples[k][2]
        live = live + (e < UNKNOWN and 1 or 0)
        local p = samples[k - 1]
        if p then
            if (p[2] < UNKNOWN) ~= (e < UNKNOWN) then
                flips = flips + 1
            elseif e < UNKNOWN then
                local d = e - p[2] + (t - p[1])
                ds[#ds + 1] = math.abs(d)
                ups = ups + (d > 0.5 and 1 or 0)
            end
        end
    end
    table.sort(ds)
    local function q(f)
        return #ds > 0 and ds[math.max(1, math.ceil(f * #ds))] or 0
    end
    return ("live %d |d| med %.2f p90 %.2f ups %d flips %d"):format(live, q(0.5), q(0.9), ups, flips)
end

-- (lane x5) An o.on sampler: fight_remains (GetGreatestTTD) and each plate's GetTTD at each in-combat poll of the run's
-- driver (steps[1]: ours in fight(), each run's driver in a tally).
local function sampler(o, plates)
    local s = { fr = {}, runs = {}, before = {} }
    for i = 1, plates do
        s[i] = {}
    end
    local on = o.on
    o.on = function(run, steps, t)
        if on then
            on(run, steps, t)
        end
        s.runs[run] = true
        if t >= loop.PULL and not steps[1].plain then
            local hk = steps[1].H.Hekili
            s.fr[#s.fr + 1] = { t, hk:GetGreatestTTD() }
            s.before[#s.before + 1] = hk:GetNumTTDsBefore(6) -- (X5 H-MT3) the swap count's subtrahend at cycle_min 6
            for i = 1, plates do
                s[i][#s[i] + 1] = { t, hk:GetTTD("nameplate" .. i) }
            end
        end
    end
    return s
end

local function wobbleLine(s, plates)
    local out = { "fight_remains " .. wobble(s.fr) }
    for i = 1, plates do
        out[#out + 1] = "nameplate" .. i .. " " .. wobble(s[i])
    end
    return table.concat(out, " | ")
end

-- (X5 H-MT3) GetNumTTDsBefore(6) over the polls: those above 0, its changes, its maximum.
local function countsLine(s)
    local pos, changes, top = 0, 0, 0
    for k, n in ipairs(s.before) do
        pos, top = pos + (n > 0 and 1 or 0), math.max(top, n)
        changes = changes + ((k > 1 and n ~= s.before[k - 1]) and 1 or 0)
    end
    return ("before(6) >0 %d/%d changes %d max %d"):format(pos, #s.before, changes, top)
end

local function figures(row)
    local live = {}
    for n in row:gmatch(" live (%d+) scored") do
        live[#live + 1] = tonumber(n)
    end
    return live
end

describe("multi-life worlds (record-only) #slow", function()
    local function record(name, build, arm, expectLast)
        it(name, function()
            local o = build()
            local s = sampler(o, #o.mobHealths)
            local row, run = fight(o, arm or "ttd", 5)
            assert.is_string(row)
            print("ttdm " .. name .. ": " .. row)
            print("wobble " .. name .. ": " .. wobbleLine(s, #o.mobHealths))
            print("counts " .. name .. ": " .. countsLine(s))
            assert.is_true(run.ttdm[1] ~= nil, "polls recorded")
            assert.is_truthy(run.W.killAt, "every life ended: " .. row)
            local last = run.W.killAt - loop.PULL
            assert.is_true(last > 0, row) -- the last death ends the fight (our rate is a mean: the nominal life is only near)
            return row
        end)
    end

    -- W1: one long life, the player on it, and two adds that live 20 s each
    record("W1 long life plus adds", function()
        local o = world({ 120, 20, 20 })
        o.drains[1].from, o.drains[2].from = 20, 60 -- the adds arrive at 20 s and 60 s of the fight
        return o
    end, nil, 120)

    -- W2: the same, our target swaps to each add for its life and back
    record("W2 swap to adds and back", function()
        local o = world({ 120, 20, 20 })
        o.drains[1].from, o.drains[2].from = 20, 60
        o.switchTo = { { loop.PULL + 22, 2 }, { loop.PULL + 44, 1 }, { loop.PULL + 62, 3 }, { loop.PULL + 84, 1 } }
        return o
    end, nil, 120)

    -- W3: two long lives at different rates
    record("W3 two long lives", function()
        return world({ 90, 150 })
    end, nil, 150)

    -- W4: a trash pack, mobs of 15/25/40/60 s
    record("W4 trash pack", function()
        return world({ 15, 25, 40, 60 })
    end, nil, 60)

    -- W5: library off (no bands, no library): fight_remains and target.time_to_die read today's 3600 every poll
    it("W5 library off reads today's answers", function()
        local row, run = fight(world({ 15, 25, 40, 60 }), "lib-absent", 5)
        print("ttdm W5 library off: " .. row)
        for k, p in ipairs(run.ttdm) do
            assert.are.equal(UNKNOWN, p[1], "fight_remains at poll " .. k)
            assert.are.equal(UNKNOWN, p[2], "target.time_to_die at poll " .. k)
        end
        assert.are.same({ 0, 0 }, figures(row))
    end)

    -- W6: a plate removed and its token named at once by another mob (no life carried to it)
    it("W6 a plate token reused at once", function()
        local o = world({ 60, 25, 40 })
        local reused
        o.on = function(_, steps, t)
            local H = steps[1].H
            local rig, ctl = H.ctl.ttdRig, H.ctl
            if t >= loop.PULL + 30 and not reused and rig then
                reused = true
                local f = rig.lib.frame
                local tok = "nameplate2"
                f.__scripts.OnEvent(f, "NAME_PLATE_UNIT_REMOVED", tok)
                ctl.lhv:Push("health", tok, nil, nil, nil, ctl.now)
                ctl.guid[tok], ctl.dead[tok] = "Creature-reused", nil -- (x5) the dead mob's plate flag goes with it
                ctl.lhv:Prime(tok, ctl.now)
                ctl.lhv:Push("health", tok, nil, 800, 1000, ctl.now)
                f.__scripts.OnEvent(f, "NAME_PLATE_UNIT_ADDED", tok)
            end
        end
        local row, run = fight(o, "ttd", 5)
        print("ttdm W6 token reused: " .. row)
        assert.is_true(reused, "the reuse ran")
        assert.is_true(run.ttdm[1] ~= nil)
    end)
end)

-- (lane x5, H-MT2 jitter) W7: the swap lines that read the joined time. Destruction's multi-target DoT lines are
-- `cycle_targets=1` with `target.time_to_die>debuff.X.duration`; while a swap is checked, target.time_to_die is the
-- fight's (raid_event.adds.remains = fight_remains), so the plate join reaches them. Three lives (ours 60 s, the group's
-- 45 s and 90 s), Recommend Target Swaps on, the driver following the cycle icon, the ttd arm's library and plates.
-- Record-only: flicker/min, the swaps and fight_remains's and each plate's wobble, against the same world at the base.
ab.ARMS["x5-cycle-ttd"] = {
    outcomes = "default",
    presence = "router",
    viewer = false,
    bands = true,
    ttd = true,
    bandKnobs = { plateBands = true },
    world = { extraMobs = 2, plates = true, cycle = true, followCycle = true },
}
describe("multi-life swap world (record-only) #warlock", function()
    it("W7 Destruction swaps on three lives: flicker and the joined time's wobble", function()
        local w = require("Forever.helpers.warlock_world")
        local content = loop.new(w.Destruction).content -- our rate on one mob (the world's mob never dies: 1e9)
        local rate = loop.truthRate(content, { duration = 60, arm = "ttd", mobHealth = 1e6 }).A
        local o = {
            arm = "x5-cycle-ttd",
            duration = 150,
            mobHealths = { rate * 60, 100 * 45, 100 * 90 },
            drains = { { mob = 2, dps = 100 }, { mob = 3, dps = 100 } },
        }
        local s = sampler(o, 3)
        followTarget(o)
        local record, check = ab.record, ab.check
        ab.record = function() end
        ab.check = function(ok, label, line) -- as fight(): the bands row unjudged across a death (h-hw review Minor 1)
            assert(ok or label == "bands", label .. ": " .. tostring(line))
        end
        local ok, m = pcall(loop.tally, loop.new(w.Destruction), 3, o)
        ab.record, ab.check = record, check
        assert(ok, m)
        local r = loop.summary(m)
        local presses, landed = 0, 0
        for run in pairs(s.runs) do
            presses, landed = presses + (run.cyclePresses or 0), landed + (run.cycleLanded or 0)
        end
        print(
            ("\nW7 Destruction x5-cycle-ttd: flicker %.2f/min agreement %.3f cycle presses %d landed %d | %s"):format(
                r.flicker,
                r.agreement,
                presses,
                landed,
                wobbleLine(s, 3)
            )
        )
        print("counts W7 Destruction x5-cycle-ttd: " .. countsLine(s))
        assert.is_true(#s.fr > 0, "polls sampled")
    end)
end)
