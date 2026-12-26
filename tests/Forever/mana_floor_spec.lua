-- tests/Forever/mana_floor_spec.lua (MANA-FLOOR, ledger L2356): the belief's mana floor never stands over the mana
-- wowsims's own log holds, one case per cause traced at v1.3.5. The bar is 0.05 mana, as the reports'; where a proc opens the regen, wowsims
-- grants its buff 10 ms after the landing (its batch), which no client event tells us: BATCH.
local alloc = require("Game.State.helpers.alloc")
local headless = require("Game.harness.headless")
local ws = require("Forever.helpers.wowsims")
local loop = require("Game.harness.loop")
local replay = require("Game.harness.replay")

local MANA = 0
local EPS = 0.05
local BATCH = 0.01 * 8.75 + 1e-3 -- wowsims's 10 ms at Rapid Recuperation's rate (0.5 x 17.5 a second)

-- The replay of `spec` on world content `base`: every poll's log time, the floor less the truth.
local function run(spec, base, pack, class)
    local C = ws.logged(
        ws.content(base, {
            pack = pack,
            level = 60,
            talents = ws.header(spec).talents,
            learn = ws.learn(class),
            race = ws.race(spec),
            gear = ws.gear(spec),
        }),
        spec
    )
    local character = C.character
    C = setmetatable({
        character = function()
            local c = character()
            c.form = 0 -- the log's pre-pull casts Shadowform
            return c
        end,
    }, { __index = C })
    local L = loop.new(C)
    local R = replay.new(ws.log(spec), L.oracle, ws.replayOptions(C, spec))
    local polls = {}
    loop.replay(L, R, {
        on = function(r, st, t)
            if t > R.pull then
                local v = st[1].H.ns.VirtualState.Power(MANA, st[1].base + t)
                polls[#polls + 1] = { t - R.pull, v.lo - r.preTruth }
            end
        end,
    })
    return polls, R
end

-- The polls from log time `from` to `to` with the floor over the truth by more than `eps` (or EPS): "time: by how much".
local function over(polls, from, to, eps)
    local out = {}
    for _, p in ipairs(polls) do
        if p[1] >= from and p[1] <= to and p[2] > (eps or EPS) then
            out[#out + 1] = ("%.1f: %.3f"):format(p[1], p[2])
        end
    end
    return out
end

describe("the mana floor against wowsims's log #manafloor #slow #wowsims", function()
    it(
        "Shadow: the client's read before the pull is without Dark Inspiration, and the floor holds all fight",
        function()
            local polls, R =
                run("priest_shadow", require("Forever.helpers.priest_world").Shadow, "Shadow (wowsims.com)", "PRIEST")
            -- the character's own: mp5 12, Spirit 151 = 25.125 a second, half of it while casting (Meditation 3/3); with
            -- Dark Inspiration's 22 Spirit the log's casting ticks are 25.9375
            assert.is_true(math.abs(R.manaIdle - 37.125) < 1e-3, "outside the rule " .. R.manaIdle)
            assert.is_true(math.abs(R.manaCasting - 24.5625) < 1e-3, "casting " .. R.manaCasting)
            assert.are.same({}, over(polls, 0, 180))
            assert.is_true(#polls > 800, "the replay ran")
        end
    )

    it("Marksmanship Turret: Rapid Recuperation starts with the sting's landing", function()
        local polls = run(
            "hunter_marksmanship_turret",
            require("Forever.helpers.hunter_world").MarksmanshipTurret,
            "Marksmanship Turret (wowsims.com)",
            "HUNTER"
        )
        -- the stings cast at 0.00 and 16.50, 80.70 and 177.94 (the floor is loose at the others)
        assert.are.same({}, over(polls, 0, 21, BATCH))
        assert.are.same({}, over(polls, 80, 82, BATCH))
        assert.are.same({}, over(polls, 177, 180, BATCH))
        assert.is_true(#polls > 800, "the replay ran")
    end)
end)

-- The same landing in the belief and in the engine's own queue (Engine/Sim), without a replay: a Marksmanship Hunter `yards`
-- from the target (nil: no range known).
describe("Rapid Recuperation at the sting's landing, through the engine #manafloor", function()
    local STING, STING4, BUFF = 13555, 13551, 1242512
    local H, S, VS, t0, n
    local function boot(yards)
        H = headless.new({ character = require("Forever.helpers.hunter_world").MarksmanshipTurret.character() })
        assert.are.same({}, H.loadErrors)
        S, VS, n = H.Hekili.State, H.ns.VirtualState, 0
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.ctl.distance.target = yards
        H.Fire("PLAYER_TARGET_CHANGED")
        t0 = H.ctl.now + 1
        assert(headless.cycle(H, t0))
        VS.Drain(t0)
        if not yards then
            H.ns.VirtualStateInternal.Sources.Direct(VS.Obs.TargetRange, t0, -1, math.huge)
            VS.Drain(t0)
        end
    end
    local function cast(t, id)
        H.ctl.now, n = t0 + t, n + 1
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. n, id)
    end
    -- At t: the belief's buff, then the forecast's now and 1 s on.
    local function at(t)
        H.ctl.now = t0 + t
        VS.Drain(t0 + t)
        S.reset("Primary", true)
        local now = S.buff.rapid_recuperation.up
        S.advance(1)
        return { VS.Aura("player", BUFF, t0 + t) ~= nil, now, S.buff.rapid_recuperation.up }
    end

    it("the belief has it from the landing on, the forecast sees it coming, for either rank", function()
        for _, id in ipairs({ STING, STING4 }) do
            boot(25)
            local d = VS.TargetRange().est / 40
            assert.is_true(d > 0.5 and d < 0.8, tostring(d))
            cast(1, id)
            assert.are.same({ false, false, true }, at(1.05))
            assert.are.same({ false, false, true }, at(0.99 + d))
            assert.are.same({ true, true, true }, at(1.01 + d))
            assert.are.equal(0, H.ns.VirtualStateInternal.nowErrors)
            assert.are.same({}, H.errors)
        end
    end)

    -- A sting in flight at the fight's end, folded long after (the loop's next fight; a loading screen): the mana read by
    -- then holds that regen, so the landing adds none.
    it("a landing folded after a later mana read adds nothing to it", function()
        boot(25)
        cast(1, STING)
        VS.Drain(t0 + 1)
        H.ctl.now = t0 + 31
        H.ctl.power[0] = 1000
        H.ns.VirtualStateInternal.Sources.Direct(
            VS.Obs.Read,
            t0 + 31,
            1,
            1000,
            H.ns.VirtualStateInternal.ReadOf.Resource
        )
        VS.Drain(t0 + 31)
        local v = VS.Power(MANA, t0 + 31)
        assert.are.same({ 1000, 1000, 1000 }, { v.lo, v.est, v.hi })
    end)

    it("opens it at the cast with no range known", function()
        boot()
        cast(1, STING)
        assert.are.same({ true, true, true }, at(1.01))
    end)

    -- What a landing adds to the pool: the landing between the bracket's ends, and never before its cast.
    it("no range known: the floor waits out the longest flight, the top counts from the cast", function()
        boot()
        H.ctl.now = t0 + 1
        VS.Drain(t0 + 1)
        local before = VS.Power(MANA, t0 + 1)
        local lo, est, hi = before.lo, before.est, before.hi
        cast(1, STING)
        VS.Drain(t0 + 1)
        local v = VS.Power(MANA, t0 + 1)
        local cost, R = est - v.est, H.ns.VirtualStateInternal.res
        local rate = 0.5 * R.spL[R.slotOf[MANA]] -- 40 yd at 40 yd/s: one second of it
        assert.is_true(cost > 100 and rate > 3)
        assert.are.near(lo - cost - rate, v.lo, 1e-6)
        assert.are.near(hi - cost, v.hi, 1e-6)
    end)

    it("a landing that opens the regen allocates nothing", function()
        boot(25)
        cast(1, STING)
        VS.Drain(t0 + 2)
        local I = H.ns.VirtualStateInternal
        local before = VS.Power(MANA, t0 + 2).lo
        assert.are.equal(
            0,
            alloc.bytes(function()
                I.LandingRegen(t0 + 1.1) -- no buff yet: the rates before
                I.LandingRegen(t0 + 2, 0.1, t0 + 1)
            end, 1000)
        )
        assert.is_true(VS.Power(MANA, t0 + 2).lo < before - 100, "the landing moved the pool")
    end)
end)

-- In the game (no replay): the belief keeps the regen it read without Dark Inspiration, so the buff counts once.
describe("Dark Inspiration and the client's regen read #manafloor", function()
    it("a read under it, out of combat after a fight, stores nothing", function()
        local H = headless.new({ character = require("Forever.helpers.priest_world").Shadow.character() })
        local I = H.ns.VirtualStateInternal
        local function go(up, combat, dt)
            H.ctl.now = H.ctl.now + dt
            if combat ~= H.ctl.combat then
                H.ctl.combat = combat
                H.Fire(combat and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
            end
            H.ctl.auras.player.HELPFUL[1] = up
                    and { spellId = 1326168, expirationTime = H.ctl.now + 9, duration = 10, applications = 0 }
                or nil
            H.ctl.stats[5] = up and 173 or 151
            H.ctl.regen[0] = not combat and (up and { 39.875, 25.9375 } or { 37.125, 24.5625 }) or nil
            H.Fire("UNIT_AURA", "player", { isFullUpdate = true })
            assert(headless.cycle(H, H.ctl.now))
            H.ns.VirtualState.Drain(H.ctl.now)
            local r = I.res.slotOf[0]
            return { I.res.regE[r], I.res.spE[r] }
        end
        go(false, false, 1)
        assert.are.same({ 24.5625, 12.5625 }, go(false, false, 1))
        go(false, true, 1)
        go(true, true, 1)
        go(true, false, 1)
        assert.are.same({ 24.5625, 12.5625 }, go(true, false, 1)) -- the client answers 25.9375 and 13.9375 here
        assert.are.same({}, H.errors)
    end)
end)
