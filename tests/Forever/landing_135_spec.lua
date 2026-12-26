-- tests/Forever/landing_135_spec.lua (LANDING-135, ledger L2365 (b) / L2521 (1)): a Frostbolt's Winter's Chill lands
-- with the bolt, and a Cone of Cold spends only what has landed. wowsims's own Frost log
-- (tests/Forever/wowsims/mage_frost.log) is the truth: its stack lines against the belief's at every poll, and the icon.
-- Red at e8d4bd2b0, three errors: the belief booked the stack at the cast's end (13 polls one over); the Cone's
-- removeDebuff took the flying bolt's stack too (519 of 900 polls one under, until the next Cone); the forecast's handler
-- booked the bolt being cast at its cast's end (the icon turned to Cone of Cold through the whole cast before). Then the
-- engine's queue of our projectiles (Engine/Sim): one clock with the belief's.
local headless = require("Game.harness.headless")
local ws = require("Forever.helpers.wowsims")
local W = require("Forever.helpers.mage_world")
local loop = require("Game.harness.loop")
local replay = require("Game.harness.replay")

local WINTERS_CHILL = 12579
-- the truth's stack lines stand 10 ms after their hit, and a poll sees the world at its own tick: a poll this near a
-- change says nothing
local EDGE = 0.03

local function run(spec, base)
    local o = {
        pack = "Frost (wowsims.com)",
        level = 60,
        talents = ws.header(spec).talents,
        learn = ws.learn("MAGE"),
        race = ws.race(spec),
        gear = ws.gear(spec),
    }
    local C = ws.logged(ws.content(base, o), spec)
    local inner = C.character
    C = setmetatable({
        character = function()
            local c = inner()
            c.spellHaste = 2 -- wowsims_mage_spec's `hasted`: the logs' 1.47 s GCD
            return c
        end,
    }, { __index = C })
    local L = loop.new(C)
    local R = replay.new(ws.log(spec), L.oracle, ws.replayOptions(C, spec))
    local steps = {}
    for t, n in ws.log(spec):gmatch("%[([%d.-]+)%] %[Target 1%] {SpellID: 12579} stacks: %d+ %-%-> (%d+)") do
        steps[#steps + 1] = { tonumber(t), tonumber(n) }
    end
    local function truth(t) -- the log's stacks at log time t; nil within EDGE of a change
        local n = 0
        for _, s in ipairs(steps) do
            if math.abs(s[1] - t) < EDGE then
                return nil
            elseif s[1] < t then
                n = s[2]
            end
        end
        return n
    end
    local S = { polls = 0, over = {}, under = {}, cone = {} }
    local m = loop.replay(L, R, {
        on = function(_, st, t)
            local at = t - R.pull
            local n = at > 0 and truth(at)
            if not n then
                return
            end
            local rec, have = st[1].H.ns.VirtualState.Aura("target", WINTERS_CHILL, st[1].base + t)
            local b = rec and have or 0
            S.polls = S.polls + 1
            local list = b > n and S.over or b < n and S.under
            if list then
                list[#list + 1] = ("%.2f: %d for %d"):format(at, b, n)
            end
            if st[1].q.name[1] == "cone_of_cold" then
                S.cone[#S.cone + 1] = at
            end
        end,
    })
    return S, m
end

describe("Winter's Chill lands with the Frostbolt #landing135 #mage", function()
    for _, p in ipairs({ { "mage_frost", W.Frost }, { "mage_frost_med", W.FrostMed } }) do
        describe(p[1], function()
            local S, m
            setup(function()
                S, m = run(p[1], p[2])
            end)

            it("the belief never stands over the log's stacks (no stack while the bolt flies)", function()
                assert.is_true(S.polls > 800, "the replay ran")
                assert.are.same({}, S.over)
            end)

            it("the belief never stands under them (a Cone of Cold leaves the flying bolt's stack)", function()
                assert.are.equal(
                    0,
                    #S.under,
                    ("%d of %d polls, first %s"):format(#S.under, S.polls, tostring(S.under[1]))
                )
            end)

            it("no Cone of Cold for a Frostbolt, or the reverse, at any on-GCD cast", function()
                assert.is_nil(m.dec.conf["frostbolt -> cone_of_cold"])
                assert.is_nil(m.dec.conf["cone_of_cold -> frostbolt"])
            end)

            it("nor in the forecast between them", function()
                assert.is_nil(m.conf["frostbolt -> cone_of_cold"])
                assert.is_nil(m.conf["cone_of_cold -> frostbolt"])
            end)
        end)
    end
end)

describe("the engine's queue of a now_impact projectile #landing135 #mage", function()
    local FROSTBOLT, CONE = 10181, 10161 -- rank 10, rank 5 (the trainer's)
    local H, S, VS, t0

    -- A Frost Mage with a target 8 yd away (`yards` nil: no range known); `talents` over the kit's.
    local function boot(yards, talents)
        local c = W.Frost.character()
        local known = {}
        for id, rank in pairs(c.talents) do
            known[id] = rank
        end
        for id, rank in pairs(talents or {}) do
            known[id] = rank
        end
        c.talents = known
        H = headless.new({ character = c, pack = W.Frost.PACK })
        assert.are.same({}, H.loadErrors)
        S, VS = H.Hekili.State, H.ns.VirtualState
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
    -- What the engine reads at t: the stacks now, and the real queue's impacts (their times after t0).
    local function at(t)
        H.ctl.now = t0 + t
        VS.Drain(t0 + t)
        S.reset("Primary", true)
        local q = {}
        for _, e in ipairs(S:GetQueue(true)) do
            if e.type == "PROJECTILE_IMPACT" then
                q[#q + 1] = math.floor((e.time - t0) * 1000 + 0.5) / 1000
            end
        end
        return S.debuff.winters_chill.stack, q
    end
    local function flight() -- the belief's: its bracket's middle at 28 yd/s
        return VS.TargetRange().est / 28
    end
    local n = 0
    local function start(t, ends, ev)
        H.ctl.now = t0 + t
        H.ctl.casting = { (t0 + t) * 1000, (t0 + ends) * 1000 }
        H.Fire(ev or "UNIT_SPELLCAST_START", "player", "Cast-" .. n, FROSTBOLT)
    end
    local function success(t, id)
        H.ctl.now, H.ctl.casting = t0 + t, nil
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. n, id or FROSTBOLT)
        n = n + 1
    end
    local function near(t)
        return math.floor(t * 1000 + 0.5) / 1000
    end

    it("holds one impact a cast, at its success plus the belief's flight, and none once the belief has it", function()
        boot(8)
        local d = flight()
        assert.is_true(d > 0.2 and d < 0.4, tostring(d))
        start(1, 3.5)
        assert.are.same({ 0, { near(3.5 + d) } }, { at(1.1) })
        success(3.55) -- the client's success 50 ms after the bar's end
        assert.are.same({ 0, { near(3.55 + d) } }, { at(3.6) })
        assert.are.same({ 0, { near(3.55 + d) } }, { at(3.54 + d) })
        assert.are.same({ 1, {} }, { at(3.55 + d) }) -- never in both
        assert.is_false(S:IsInFlight("frostbolt", true))
    end)

    it("moves the impact with a pushback", function()
        boot(8)
        start(1, 3.5)
        start(1.2, 4, "UNIT_SPELLCAST_DELAYED")
        assert.are.same({ 0, { near(4 + flight()) } }, { at(1.3) })
    end)

    -- An interrupted cast launches nothing: its bar and its impact leave the queue, a bolt already flying stays.
    local function interrupted(projectile)
        boot(8)
        H.Hekili.Class.abilities.frostbolt.isProjectile = projectile
        success(1) -- an instant cast (Presence of Mind) flies
        local d = flight()
        start(1.1, 3.6)
        assert.are.same({ 0, { near(1 + d), near(3.6 + d) } }, { at(1.15) })
        H.ctl.now, H.ctl.casting = t0 + 1.2, nil
        H.Fire("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-" .. n, FROSTBOLT)
        assert.are.same({ 0, { near(1 + d) } }, { at(1.21) })
        assert.are.same({ 1, {} }, { at(3.7 + d) })
    end

    it("leaves no impact of an interrupted cast", function()
        interrupted(true) -- the default beside `velocity` and `impact`
    end)

    it("leaves none when the kit says the ability is no projectile", function()
        interrupted(false)
    end)

    it("lands it at the cast with no range known, as the belief does", function()
        boot()
        start(1, 3.5)
        success(3.5)
        assert.are.same({ 1, {} }, { at(3.5) })
    end)

    it("keeps a first bolt's impact when a second one is cast at once", function()
        boot(8)
        success(1) -- two instant casts (Presence of Mind)
        success(1.1)
        local d = flight()
        assert.are.same({ 0, { near(1 + d), near(1.1 + d) } }, { at(1.2) })
        assert.are.same({ 1, { near(1.1 + d) } }, { at(1.05 + d) })
        assert.are.same({ 2, {} }, { at(1.1 + d) })
    end)

    it("drops a flying bolt at its own row, never the next cast's", function()
        boot(8)
        local d = flight()
        start(1, 3.5)
        success(3.5)
        start(3.5, 6)
        at(3.6)
        assert.is_true(S:RemoveLanded("frostbolt", t0 + 3.7)) -- the first one's row
        assert.are.same({ near(6 + d) }, (select(2, at(3.7))))
        assert.is_false(S:RemoveLanded("frostbolt", t0 + 3.9)) -- a late second row finds nothing in flight
        assert.are.same({ near(6 + d) }, (select(2, at(3.9))))
    end)

    -- (the walk's early exit: a landing under 0.2 s away left the list unread, and every next cast waited for it)
    it("shows the next cast at once, however near the landing is", function()
        boot(8)
        start(0.5, 3) -- a cast bar: its GCD is over when the bolt leaves
        success(3)
        for _, left in ipairs({ 0.25, 0.15, 0.05 }) do
            local t = 3 + flight() - left
            H.ctl.now = t0 + t
            assert(headless.cycle(H, t0 + t))
            local r = H.Hekili.Engine.Output.Primary.recs[1]
            assert.is_truthy(r.actionName)
            assert.is_true(r.time < 0.01, ("%.2f s before the landing: %s +%.3f s"):format(left, r.actionName, r.time))
        end
    end)

    it("leaves a flying bolt's stack to a Cone of Cold", function()
        boot(8)
        success(1)
        assert.are.equal(1, (at(1.5)))
        success(3)
        success(3.05, CONE)
        assert.are.equal(0, (at(3.1)))
        assert.are.equal(1, (at(3.5)))
    end)

    it("books nothing without the talent, at the cast or the landing", function()
        boot(8, { [11180] = 0 })
        assert.are.equal(0, S.talent.winters_chill_talent.rank)
        start(1, 3.5)
        success(3.5)
        for _, t in ipairs({ 3.51, 3.7, 3.9, 5 }) do
            assert.are.equal(0, (at(t)))
            assert.is_nil((VS.Aura("target", WINTERS_CHILL, t0 + t)))
        end
        assert.are.equal(0, H.ns.VirtualStateInternal.nowErrors)
        assert.are.same({}, H.errors)
    end)
end)
