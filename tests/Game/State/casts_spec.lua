-- tests/Game/State/casts_spec.lua: cooldowns, charges and the GCD (spec §6.2, §7.5). Golden scenario 3 (TDF
-- tests/model/belief_spec.lua:401): cooldowns snap to the game's ready flags.
local load = require("Game.State.helpers.load")
local fake = require("Game.State.helpers.fake_api")
local fs = require("Game.State.helpers.fake_spec")

describe("casts and cooldowns", function()
    local VS, I, S, Obs, api, ctl, h
    local REND = 3

    before_each(function()
        api, ctl = fake.new()
        local ns = load.module()
        VS, I = ns.VirtualState, ns.VirtualStateInternal
        S, Obs = I.Sources, VS.Obs
        h = fs.new(9)
        h.Class.abilities.spender_c.cooldown = 30
        I.Build(fs.def(h), 1)
        VS.Start(api)
        ctl.Tick(1)
        I.ObsLog.Clear(I.log)
    end)

    it("snaps cooldowns to the game's ready flags", function()
        I.CooldownModel(REND, 40, 30, 10, Obs.CastSuccess) -- 30 s cooldown in the model
        S.Direct(Obs.Cooldown, 20, REND, 1) -- but the game says it's ready (something reset it)
        I.Fold(20, false)
        I.Settle(20)
        assert.are.equal(20, VS.Cooldown(fs.SPENDER_C, 20).est)
        assert.are.equal("pinned", VS.Cooldown(fs.SPENDER_C, 20).basis)
        -- and now it isn't, while the model thinks it is: the ready -> running edge is a cooldown's start, a full length
        -- from it, not a probe pushed 0.5 s each poll (L2190; a model the flag proves short still probes, gap CQ below)
        S.Direct(Obs.Cooldown, 21, REND, 0)
        I.Fold(21, false)
        I.Settle(21)
        assert.are.equal(21 + 30, VS.Cooldown(fs.SPENDER_C, 21).est)
        assert.are.equal(VS.Cooldown(fs.SPENDER_C_R2, 21), VS.Cooldown(fs.SPENDER_C, 21)) -- every rank ID is the ability
        assert.is_nil(VS.Cooldown(424242, 21))
    end)

    -- gap CQ: pushing a modelled end the flag agrees with to now + CD_PROBE froze the wait at 0.5 for its last polls, so
    -- a filler ranked first for one poll at each cooldown end, covered by the GCD or not
    it(
        "keeps every later modelled end under a not-ready flag; probes one past now - EPS, and re-pushes a probe",
        function()
            I.CooldownModel(REND, 40, 30, 10, Obs.CastSuccess)
            S.Direct(Obs.Cooldown, 10.1, REND, 0)
            I.gcdStart, I.gcdDur = 38.5, 1.5 -- the GCD ends with the cooldown
            for _, now in ipairs({ 39.6, 39.8, 39.9, 39.98, 40 }) do -- the flag agrees: the countdown runs to the model's end
                I.Fold(now, false)
                I.Settle(now)
                assert.are.equal(40, VS.Cooldown(fs.SPENDER_C, now).est)
            end
            -- past the model's end by more than EPS while the flag says no: the model is short, probed
            I.Fold(40.18, false)
            I.Settle(40.18)
            assert.are.equal(40.18 + I.CD_PROBE, VS.Cooldown(fs.SPENDER_C, 40.18).est)
            -- a probe is no modelled end: it is pushed again each poll the flag says no (frozen at CD_PROBE), never
            -- counted down to a moment it would read ready while the flag still says no (review I1)
            I.Fold(40.38, false)
            I.Settle(40.38)
            assert.are.equal(40.38 + I.CD_PROBE, VS.Cooldown(fs.SPENDER_C, 40.38).est)
            I.Fold(40.86, false) -- 0.02 s before the last probe's end: inside READY, the flag still no
            I.Settle(40.86)
            assert.are.equal(40.86 + I.CD_PROBE, VS.Cooldown(fs.SPENDER_C, 40.86).est)
        end
    )

    it(
        "keeps an uncovered modelled end: past the GCD's end, under a channel, off the GCD, on the next swing",
        function()
            I.CooldownModel(REND, 40, 30, 10, Obs.CastSuccess)
            S.Direct(Obs.Cooldown, 10.1, REND, 0)
            I.gcdStart, I.gcdDur = 38.2, 1.5 -- A1: the GCD ends at 39.7, the cooldown 0.3 s later
            I.Fold(39.6, false)
            I.Settle(39.6)
            assert.are.equal(40, VS.Cooldown(fs.SPENDER_C, 39.6).est)
            I.gcdStart, I.gcdDur = 0, 0 -- a free GCD
            I.castAb, I.castEnd, I.channel = REND, 41, true
            I.Fold(39.7, false)
            I.Settle(39.7)
            assert.are.equal(40, VS.Cooldown(fs.SPENDER_C, 39.7).est)
            I.castAb, I.castEnd, I.channel = 0, 0, false
            local kind = I.ab.gcdKind[REND]
            I.ab.gcdKind[REND] = 0
            I.Fold(39.8, false)
            I.Settle(39.8)
            assert.are.equal(40, VS.Cooldown(fs.SPENDER_C, 39.8).est)
            I.ab.gcdKind[REND], I.ab.obj[REND].onNextSwing = kind, true
            I.Fold(39.9, false)
            I.Settle(39.9)
            assert.are.equal(40, VS.Cooldown(fs.SPENDER_C, 39.9).est)
        end
    )

    it(
        "counts down a modelled end whose basis ties to pinned (a pin at the cast's own t): only a probe is frozen",
        function()
            I.Sample(I.ab.cd[REND], "pinned", 10, 10, Obs.Cooldown) -- a pin at t 10, then our cast's model at the same t
            I.CooldownModel(REND, 40, 30, 10, Obs.CastSuccess)
            assert.are.equal("pinned", I.ab.cd[REND].basis) -- the tie (I.Basis: pinned over modelled)
            S.Direct(Obs.Cooldown, 10.1, REND, 0)
            for _, now in ipairs({ 10.2, 39.6, 39.9 }) do
                I.Fold(now, false)
                I.Settle(now)
                assert.are.equal(40, VS.Cooldown(fs.SPENDER_C, now).est)
            end
        end
    )

    it("keeps a modelled end on the poll tick whose real end is a float ulp later (the flag still says no)", function()
        I.CooldownModel(REND, 40, 30, 10, Obs.CastSuccess) -- A2: the model ends on the poll tick, the world a ulp later
        S.Direct(Obs.Cooldown, 10.1, REND, 0)
        I.Fold(40, false)
        I.Settle(40)
        assert.are.equal(40, VS.Cooldown(fs.SPENDER_C, 40).est) -- shown ready, not 40 + CD_PROBE
        I.Fold(40.005, false) -- a poll within EPS past it: still kept (the ulp margin)
        I.Settle(40.005)
        assert.are.equal(40, VS.Cooldown(fs.SPENDER_C, 40.005).est)
        I.Fold(40.2, false) -- a poll later it is past by more than EPS: probed
        I.Settle(40.2)
        assert.are.equal(40.2 + I.CD_PROBE, VS.Cooldown(fs.SPENDER_C, 40.2).est)
    end)

    it("learns the real length from the ready edge after our cast", function()
        assert.are.equal(30, VS.CooldownLength(fs.SPENDER_C)) -- the spec's cooldown first
        I.CooldownModel(REND, 40, 30, 10, Obs.CastSuccess)
        S.Direct(Obs.Cooldown, 10.1, REND, 0)
        S.Direct(Obs.Cooldown, 38, REND, 1)
        I.Fold(38, false)
        assert.are.equal(28, VS.CooldownLength(fs.SPENDER_C)) -- within max(1 s, 10%) of the registered 30
    end)

    it("keeps the registered length when the ready edge is out of tolerance", function()
        I.CooldownModel(REND, 40, 30, 10, Obs.CastSuccess)
        S.Direct(Obs.Cooldown, 10.1, REND, 0)
        S.Direct(Obs.Cooldown, 154, REND, 1) -- a flag that also tracks a kill window: 144 s
        I.Fold(154, false)
        assert.are.equal(30, VS.CooldownLength(fs.SPENDER_C))
    end)

    -- L2196: a cooldown already running at the build (login, /reload, a spec or talent change) has no start the belief
    -- saw: the truth is in [now, now + registered length]; it takes the high end, never the 0.5 s probe pushed each poll
    it("takes a not-ready first read since the build as a full registered length, lo now (L2196)", function()
        assert.are.equal(-1, I.ab.flag[REND]) -- no flag read since the build
        S.Direct(Obs.Cooldown, 10, REND, 0)
        I.Fold(10, false)
        I.Settle(10)
        local rec = VS.Cooldown(fs.SPENDER_C, 10)
        assert.are.same({ 40, 10, 40 }, { rec.est, rec.lo, rec.hi })
        I.Fold(25, false) -- counts down, not pushed again
        I.Settle(25)
        rec = VS.Cooldown(fs.SPENDER_C, 25)
        assert.are.same({ 40, 25, 40 }, { rec.est, rec.lo, rec.hi })
        assert.are.equal(30, VS.CooldownLength(fs.SPENDER_C))
        -- the plain ready edge pulls it in at once, and teaches no length (the start was never seen)
        S.Direct(Obs.Cooldown, 26, REND, 1)
        I.Fold(26, false)
        I.Settle(26)
        rec = VS.Cooldown(fs.SPENDER_C, 26)
        assert.are.same({ 26, 26, 26 }, { rec.est, rec.lo, rec.hi })
        assert.are.equal(30, VS.CooldownLength(fs.SPENDER_C))
    end)

    it("probes a first not-ready read past its full registered length: the model is proven short (L2196)", function()
        S.Direct(Obs.Cooldown, 10, REND, 0)
        I.Fold(10, false)
        I.Settle(10)
        I.Fold(40.2, false) -- the whole registered length gone, the flag still no
        I.Settle(40.2)
        assert.are.equal(40.2 + I.CD_PROBE, VS.Cooldown(fs.SPENDER_C, 40.2).est)
        I.Fold(40.4, false)
        I.Settle(40.4)
        assert.are.equal(40.4 + I.CD_PROBE, VS.Cooldown(fs.SPENDER_C, 40.4).est)
    end)

    it("keeps the probe for a first not-ready read with no registered length (L2196)", function()
        I.ab.obj[REND].cooldown = 0
        S.Direct(Obs.Cooldown, 10, REND, 0)
        I.Fold(10, false)
        I.Settle(10)
        assert.are.equal(10 + I.CD_PROBE, VS.Cooldown(fs.SPENDER_C, 10).est)
    end)

    it("keeps a lock written since the build under a first not-ready read (L2196)", function()
        I.ab.ready0[REND] = 18 -- a shared category's lock (lockCooldown: no cast time)
        I.Sample(I.ab.cd[REND], "modelled", 18, 8, Obs.CastSuccess)
        S.Direct(Obs.Cooldown, 10, REND, 0)
        I.Fold(10, false)
        I.Settle(10)
        assert.are.equal(18, VS.Cooldown(fs.SPENDER_C, 10).est)
        assert.are.equal(18, VS.Cooldown(fs.SPENDER_C, 10).lo)
        I.Fold(18.2, false) -- the lock's end passed, the flag still no: the lock proven short probes, no full length
        I.Settle(18.2)
        assert.are.equal(18.2 + I.CD_PROBE, VS.Cooldown(fs.SPENDER_C, 18.2).est)
    end)

    -- L8: a charged spell's flag is its last charge's (not ready: none left); its next charge takes the same rules as a
    -- cooldown's ready time: a modelled one kept to its end (gap CQ), a first not-ready read since the build the high
    -- end (L2196), a ready -> running edge with no recharge believed running a full recharge from it (L2190), and a
    -- running -> ready edge brings back exactly one charge, the next recharge from that edge
    describe("a charged spell (L8)", function()
        local function charged()
            h.Class.abilities.spender_c.charges, h.Class.abilities.spender_c.recharge = 2, 30
            I.Build(fs.def(h), 1)
        end
        local function at(now)
            I.Fold(now, false)
            I.Settle(now)
            local ch, nx = VS.Charges(fs.SPENDER_C, now)
            return { ch.est, nx.est }
        end

        it("keeps a modelled next charge under a not-ready flag to its end; probes one past now - EPS", function()
            charged()
            I.ChargesModel(REND, 0, 40, 10, Obs.CastSuccess) -- the last charge spent, the next back at 40
            S.Direct(Obs.Cooldown, 10.1, REND, 0)
            for _, now in ipairs({ 20, 39.6, 39.8, 39.9, 39.98 }) do -- counts down, never frozen at CD_PROBE
                assert.are.same({ 0, 40 }, at(now))
            end
            assert.are.same({ 0, 40.18 + I.CD_PROBE }, at(40.18)) -- the flag still no past it: the model is short
            assert.are.same({ 0, 40.38 + I.CD_PROBE }, at(40.38)) -- a probe is re-pushed, frozen
        end)

        for _, case in ipairs({ { "on time", 40, 40 }, { "late", 45, 40 }, { "probed", 40, 40.3 } }) do
            it(
                "brings back one charge at the ready edge, the next a recharge from it (model " .. case[1] .. ")",
                function()
                    charged()
                    local model, edge = case[2], case[3]
                    I.ChargesModel(REND, 0, model, 10, Obs.CastSuccess)
                    S.Direct(Obs.Cooldown, 10.1, REND, 0)
                    at(20)
                    if edge > 40.2 then
                        at(40.2) -- past the model by more than EPS: probed until the edge
                    end
                    S.Direct(Obs.Cooldown, edge, REND, 1)
                    assert.are.same({ 1, edge + 30 }, at(edge + 0.05))
                    assert.are.same({ 1, edge + 30 }, at(model + 1)) -- never a second charge before its own recharge
                    assert.are.same({ 2, 0 }, at(edge + 30.1))
                end
            )
        end

        it("takes a not-ready first read since the build as a full recharge, lo now (L2196)", function()
            charged()
            assert.are.equal(-1, I.ab.flag[REND]) -- no flag read since the build
            S.Direct(Obs.Cooldown, 10, REND, 0)
            assert.are.same({ 0, 40 }, at(10))
            local _, nx = VS.Charges(fs.SPENDER_C, 10)
            assert.are.same({ 40, 10, 40 }, { nx.est, nx.lo, nx.hi })
            assert.are.same({ 0, 40 }, at(25)) -- counts down, not pushed again
            _, nx = VS.Charges(fs.SPENDER_C, 25)
            assert.are.same({ 40, 25, 40 }, { nx.est, nx.lo, nx.hi })
            assert.are.equal(0, I.ab.ready0[REND]) -- a charged spell's cooldown stays its charges'
            S.Direct(Obs.Cooldown, 26, REND, 1) -- the ready edge pulls it in
            assert.are.same({ 1, 56 }, at(26))
        end)

        it("probes a first not-ready read past its full recharge: the model is proven short (L2196)", function()
            charged()
            S.Direct(Obs.Cooldown, 10, REND, 0)
            at(10)
            assert.are.same({ 0, 40.2 + I.CD_PROBE }, at(40.2))
            assert.are.same({ 0, 40.4 + I.CD_PROBE }, at(40.4))
        end)

        it("credits no charge the client never gave after a reload below its maximum", function()
            charged()
            S.Direct(Obs.Cooldown, 10, REND, 1) -- ready: one or two charges; the truth has one, its recharge ends at 20
            assert.are.same({ 2, 0 }, at(10))
            local ch = VS.Charges(fs.SPENDER_C, 10)
            assert.are.same({ 2, 1, 2 }, { ch.est, ch.lo, ch.hi }) -- the flag says one at least
            I.ChargesModel(REND, 1, 40.5, 10.5, Obs.CastSuccess) -- our press: the model's 2 -> 1, the truth's 1 -> 0
            S.Direct(Obs.Cooldown, 10.5, REND, 0)
            assert.are.same({ 0, 40.5 }, at(11)) -- the model's recharge kept: the high end
            S.Direct(Obs.Cooldown, 20, REND, 1) -- the truth's recharge ends
            assert.are.same({ 1, 50 }, at(20.05))
            assert.are.same({ 1, 50 }, at(41)) -- not the model's 40.5
        end)

        it("runs a full recharge from a ready -> running edge with none believed running (L2190)", function()
            charged()
            I.ChargesModel(REND, 1, 40, 10, Obs.CastSuccess) -- one spent, back at 40: full from then
            S.Direct(Obs.Cooldown, 10.1, REND, 1)
            assert.are.same({ 2, 0 }, at(50))
            S.Direct(Obs.Cooldown, 50, REND, 0) -- both gone with no cast seen
            assert.are.same({ 0, 80 }, at(50.1))
            local _, nx = VS.Charges(fs.SPENDER_C, 50.1)
            assert.are.same({ 80, 50.1, 80 }, { nx.est, nx.lo, nx.hi }) -- the recharge began at an earlier missed spend
            assert.are.same({ 0, 80 }, at(60)) -- a full recharge, not a probe pushed each poll
        end)

        it("keeps a recharge believed running at a ready -> running edge", function()
            charged()
            I.ChargesModel(REND, 1, 35, 5, Obs.CastSuccess) -- one spent at 5, back at 35
            S.Direct(Obs.Cooldown, 5.1, REND, 1)
            assert.are.same({ 1, 35 }, at(20))
            S.Direct(Obs.Cooldown, 20, REND, 0) -- the other spent with no cast seen: its recharge already runs
            assert.are.same({ 0, 35 }, at(20.1))
        end)
    end)

    -- L2196 F1: out of combat a spell's cooldown times are plain, so a build there pins the exact ready time; the high
    -- end stays for a build in combat
    it("pins a plain out-of-combat read's ready time exactly under a first not-ready read (L2196)", function()
        S.Direct(Obs.Cooldown, 10, REND, 0)
        S.Direct(Obs.SpellCooldown, 10, REND, 25)
        I.Fold(10, false)
        I.Settle(10)
        local rec = VS.Cooldown(fs.SPENDER_C, 10)
        assert.are.same({ 25, 25, 25 }, { rec.est, rec.lo, rec.hi })
        I.Fold(20, false)
        I.Settle(20)
        rec = VS.Cooldown(fs.SPENDER_C, 20)
        assert.are.same({ 25, 25, 25 }, { rec.est, rec.lo, rec.hi })
        S.Direct(Obs.Cooldown, 25, REND, 1) -- the ready edge
        I.Fold(25, false)
        I.Settle(25)
        rec = VS.Cooldown(fs.SPENDER_C, 25)
        assert.are.same({ 25, 25, 25 }, { rec.est, rec.lo, rec.hi })
        assert.are.equal(30, VS.CooldownLength(fs.SPENDER_C)) -- no length taught: the start was never cast
    end)

    it("probes a plain read's end passed with the flag still not ready, not a full length (L2196)", function()
        S.Direct(Obs.Cooldown, 10, REND, 0)
        S.Direct(Obs.SpellCooldown, 10, REND, 25)
        I.Fold(10, false)
        I.Settle(10)
        I.Fold(25.2, false) -- one poll before the ready edge arrives
        I.Settle(25.2)
        assert.are.equal(25.2 + I.CD_PROBE, VS.Cooldown(fs.SPENDER_C, 25.2).est)
        I.Fold(25.4, false)
        I.Settle(25.4)
        assert.are.equal(25.4 + I.CD_PROBE, VS.Cooldown(fs.SPENDER_C, 25.4).est)
    end)

    it("replaces an in-combat build's high end with a later plain read, and nothing a cast modelled (L2196)", function()
        S.Direct(Obs.Cooldown, 10, REND, 0)
        I.Fold(10, false)
        I.Settle(10)
        assert.are.equal(40, VS.Cooldown(fs.SPENDER_C, 10).est) -- the high end
        S.Direct(Obs.SpellCooldown, 12, REND, 25) -- combat ended: the times read plain
        I.Fold(12, false)
        I.Settle(12)
        local rec = VS.Cooldown(fs.SPENDER_C, 12)
        assert.are.same({ 25, 25, 25 }, { rec.est, rec.lo, rec.hi })
        I.CooldownModel(REND, 60, 30, 30, Obs.CastSuccess) -- our cast models it from here on
        S.Direct(Obs.SpellCooldown, 31, REND, 55)
        I.Fold(31, false)
        I.Settle(31)
        assert.are.equal(60, VS.Cooldown(fs.SPENDER_C, 31).est)
    end)

    it("stages a spell's plain ready time out of combat only, once per value (L2196)", function()
        local function staged()
            local n, b = 0, nil
            for i = 1, I.log.n do
                local o = I.ObsLog.At(I.log, i)
                if o.kind == Obs.SpellCooldown then
                    n, b = n + 1, o.b
                end
            end
            return n, b
        end
        local function read(now, info)
            I.ObsLog.Clear(I.log)
            ctl.cooldown[fs.SPENDER_C] = info
            ctl.now = now
            ctl.Fire("SPELL_UPDATE_COOLDOWN")
            ctl.Tick(now)
            return staged()
        end
        local dropped = I.Sources.dropped
        assert.are.same({ 1, 35 }, { read(10, { isActive = true, isOnGCD = false, startTime = 5, duration = 30 }) })
        assert.are.same({ 0 }, { read(11, { isActive = true, isOnGCD = false, startTime = 5, duration = 30 }) })
        assert.are.equal(dropped, I.Sources.dropped)
        -- each differs from a staging read by one condition
        I.Build(fs.def(h), 1)
        assert.are.same(
            { 0 },
            { read(10, { isActive = true, isOnGCD = false, startTime = fake.SECRET, duration = 30 }) }
        )
        assert.are.same(
            { 0 },
            { read(10, { isActive = true, isOnGCD = false, startTime = 5, duration = fake.SECRET }) }
        )
        assert.are.same({ 0 }, { read(10, { isActive = true, isOnGCD = true, startTime = 5, duration = 30 }) })
        assert.are.same(
            { 0 },
            { read(10, { isEnabled = false, isActive = true, isOnGCD = false, startTime = 5, duration = 30 }) }
        )
        assert.are.same({ 0 }, { read(10, { isActive = false, isOnGCD = false, startTime = 5, duration = 30 }) })
        assert.are.same({ 0 }, { read(10, { isActive = true, isOnGCD = false, startTime = 5, duration = 0 }) })
        assert.are.same({ 0 }, { read(35, { isActive = true, isOnGCD = false, startTime = 5, duration = 30 }) }) -- end past
        assert.are.same({ 0 }, { read(4, { isActive = true, isOnGCD = false, startTime = 5, duration = 30 }) }) -- a bad start
        ctl.combat = true
        ctl.Fire("PLAYER_REGEN_DISABLED")
        assert.are.same({ 0 }, { read(10, { isActive = true, isOnGCD = false, startTime = 5, duration = 30 }) })
        ctl.combat = false
        ctl.Fire("PLAYER_REGEN_ENABLED")
        assert.are.same({ 1, 35 }, { read(10, { isActive = true, isOnGCD = false, startTime = 5, duration = 30 }) })
        h.Class.abilities.spender_c.charges, h.Class.abilities.spender_c.recharge = 2, 30
        I.Build(fs.def(h), 1)
        assert.are.same({ 0 }, { read(10, { isActive = true, isOnGCD = false, startTime = 5, duration = 30 }) })
    end)

    it("learns a GCD only from a falling edge within [1.0, 1.51) s", function()
        -- a spell-kind cast opens each one (an ownerless GCD teaches nothing), so the window alone rejects
        for _, e in ipairs({ { 100, 101.4 }, { 110, 114.38 }, { 120, 122 }, { 130, 131.85 } }) do -- chained GCDs merge into one edge
            S.Direct(Obs.CastSuccess, e[1], REND)
            S.Direct(Obs.Cooldown, e[1], 0, 1, 1)
            I.Fold(e[1], false)
            assert.are.equal(REND, I.gcdOwner)
            S.Direct(Obs.Cooldown, e[2], 0, 0, 1) -- 122: two chained 1.0 s GCDs; 131.85: a fall seen late
        end
        I.Fold(132, false)
        assert.is_true(math.abs(I.gcdLearned[1] - 1.4) < 0.002) -- the earlier, plausible one stands
    end)

    it("names an ability with a second power cost in Snapshot", function()
        I.ab.multiCost[REND] = true
        local line = "ability spender_c qid=1003 cost=10 read=0 len=30.00 flag=-1 multi=true\n"
        assert.is_truthy(VS.Snapshot():find(line, 1, true))
    end)

    it("logs a Cooldown only on a plain flag edge, and the GCD's edges; the event reaches Hekili only then", function()
        local delivered, edges = 0, 0 -- SPELL_UPDATE_COOLDOWN's eighth slot: the edge flag (EventFacade.lua)
        local sink = I.Events.CreateFrame("Frame")
        sink:SetScript("OnEvent", function(_, _, ...)
            delivered = delivered + 1
            if select(8, ...) then
                edges = edges + 1
            end
        end)
        sink:RegisterEvent("SPELL_UPDATE_COOLDOWN")
        ctl.cooldown[fs.SPENDER_C] = { isActive = true, isOnGCD = false }
        ctl.cooldown[29515] = { isActive = true, isOnGCD = false }
        ctl.now = 5
        ctl.Fire("SPELL_UPDATE_COOLDOWN")
        ctl.Fire("SPELL_UPDATE_COOLDOWN")
        ctl.Tick(5)
        local n = 0
        for i = 1, I.log.n do
            if I.ObsLog.At(I.log, i).kind == Obs.Cooldown then
                n = n + 1
            end
        end
        assert.are.equal(4, n) -- shout, strike ready; spender_c not; the GCD up (a second event repeats nothing)
        assert.are.same({ 2, 1 }, { delivered, edges }) -- both delivered; only the first flagged an edge
        ctl.cooldown[fs.SPENDER_C] = { isActive = fake.SECRET, isOnGCD = false }
        ctl.Fire("SPELL_UPDATE_COOLDOWN") -- a secret flag is no news
        assert.are.equal(4, n + I.Sources.stN)
        assert.are.same({ 3, 1 }, { delivered, edges })
        sink:UnregisterEvent("SPELL_UPDATE_COOLDOWN")
    end)

    it(
        "fixes the GCD's start and duration at the rising edge, quantised so they survive Hekili's round trip",
        function()
            S.Direct(Obs.CastSuccess, 1000.1, REND)
            S.Direct(Obs.Cooldown, 1000.123456, 0, 1, 1)
            I.Fold(1000.2, false)
            local s, d = VS.GcdInfo(1000.2)
            assert.are.equal(s, (s + d) - d)
            assert.are.equal(s * 1024, math.floor(s * 1024))
            assert.are.same({ s, d }, { VS.GcdInfo(1000.9) }) -- unchanged between edges
            S.Direct(Obs.Cooldown, 1001.6, 0, 0, 1)
            I.Fold(1001.6, false)
            assert.are.same({ 0, 0 }, { VS.GcdInfo(1001.6) })
            assert.is_true(math.abs(I.gcdLearned[1] - 1.477) < 0.002) -- learned from the falling edge
            for _ = 1, 2000 do
                local t = math.random() * 1e6
                local q = I.Quantise(t)
                local dq = I.Quantise(1.5 * math.random())
                assert.are.equal(q, (q + dq) - dq)
            end
        end
    )

    it("evaluates a function cost (a talent that lowers it) and uses it for the ladder", function()
        local rank = 2
        h.Class.abilities.spender_b.spend = function()
            return 15 - rank -- Improved spender_b: -1 a rank
        end
        assert.are.equal(13, I.CostOf(2))
        rank = 3
        assert.are.equal(12, I.CostOf(2))
        assert.are.equal(10, I.CostOf(3)) -- a number cost
    end)

    it("FAILED with another castGUID changes nothing", function()
        ctl.casting = { 2000, 4000 }
        ctl.now = 2
        ctl.Fire("UNIT_SPELLCAST_START", "player", "Cast-A", fs.SPENDER_C)
        S.Flush()
        I.Fold(2, false)
        assert.are.equal(REND, I.castAb)
        local n = I.log.n + S.stN
        ctl.Fire("UNIT_SPELLCAST_FAILED", "player", "Cast-B", fs.SPENDER_C) -- a second press: "another action..."
        S.Flush()
        I.Fold(2.5, false)
        assert.are.equal(REND, I.castAb)
        assert.are.equal(n, I.log.n + S.stN)
        ctl.Fire("UNIT_SPELLCAST_FAILED", "player", "Cast-A", fs.SPENDER_C) -- the cast in progress
        S.Flush()
        I.Fold(3, false)
        assert.are.equal(0, I.castAb)
    end)

    it("models charges and recharges them by time; a spell without charges has none", function()
        assert.is_nil(VS.Charges(fs.SPENDER_C, 1))
    end)
end)

-- The GCD by kind (GCD kinds design §1.2): its length from the ability that opened it, an opener on either side of the
-- rising edge, learning per kind, and the read guard that keeps GcdInfo's numbers fixed between edges (spec §7.5).
describe("the GCD by kind", function()
    local VS, I, S, Obs, api, ctl
    local SPELL, OFF, TOTEM, FIXED = 3, 2, 4, 5 -- spender_c, spender_b (off the GCD), spender_t, spender_u (0.8 s)

    before_each(function()
        api, ctl = fake.new()
        local ns = load.module()
        VS, I = ns.VirtualState, ns.VirtualStateInternal
        S, Obs = I.Sources, VS.Obs
        I.Build(fs.def(fs.new(9, true)), 1)
        VS.Start(api)
        ctl.Tick(1)
        I.ObsLog.Clear(I.log)
    end)

    local function success(a, t)
        S.Direct(Obs.CastSuccess, t, a)
    end
    local function edge(t, up)
        S.Direct(Obs.Cooldown, t, 0, up and 1 or 0, 1)
    end
    local function info(t)
        I.Fold(t, false)
        return { VS.GcdInfo(t) }
    end
    local function near(want, got)
        assert.is_true(math.abs(want - got) < 0.002, tostring(got))
    end

    it("opens a totem-kind GCD of 1.0 s with the success after the edge and before it (same t)", function()
        edge(10, true)
        success(TOTEM, 10) -- the edge first: the success claims it (provisional: the spell kind's 1.5)
        assert.are.same({ 10, 1 }, info(10.05))
        assert.are.equal(TOTEM, I.gcdOwner)
        edge(11, false)
        success(TOTEM, 20) -- the success first
        edge(20, true)
        assert.are.same({ 20, 1 }, info(20.05))
        assert.are.equal(TOTEM, I.gcdOwner)
        edge(21, false)
        edge(30.65, true) -- off the 2^-10 grid: the quantised start (30.650390625) is later than the edge
        success(TOTEM, 30.65)
        assert.are.same({ I.Quantise(30.65), 1 }, info(30.7))
        assert.are.equal(TOTEM, I.gcdOwner)
    end)

    it("opens a spell-kind GCD of 1.5 / spell haste, never melee haste (melee 1.3: 1.5; spell 20%: 1.25)", function()
        S.Direct(Obs.Haste, 9, 0, 1.3, 1) -- melee (Flurry): attack speed only
        success(SPELL, 10)
        edge(10.03, true)
        near(1.5, info(10.1)[2])
        assert.are.equal(SPELL, I.gcdOwner)
        S.Direct(Obs.Haste, 19, 0, 20, 2) -- UnitSpellHaste 20 %
        success(SPELL, 20)
        near(1.25, info(20.1)[2])
        S.Direct(Obs.Haste, 29, 0, 100, 2) -- floored at 1.0
        success(SPELL, 30)
        near(1.0, info(30.1)[2])
    end)

    it("lets a hard cast in progress own the edge at its start, after a totem-kind GCD", function()
        success(TOTEM, 5)
        edge(5, true)
        edge(6, false)
        S.Direct(Obs.CastStart, 10, SPELL, 11.5)
        edge(10.02, true)
        near(1.5, info(10.1)[2])
        assert.are.equal(SPELL, I.gcdOwner)
    end)

    it("lets a declared gcdTime (0.8) win, and never learns from it", function()
        success(FIXED, 10)
        edge(10, true)
        near(0.8, info(10.1)[2])
        edge(11.3, false) -- inside the spell window: only the gcdTime guard keeps it from teaching
        I.Fold(11.4, false)
        assert.are.same({ 0, 0 }, I.gcdLearned)
    end)

    it("learns per kind: a totem GCD falling at +0.98 and a spell GCD at +1.43 set the next of each kind", function()
        success(TOTEM, 10)
        edge(10, true)
        edge(10.98, false)
        success(SPELL, 20)
        edge(20, true)
        edge(21.43, false)
        success(TOTEM, 30)
        edge(30, true)
        near(0.98, info(30.1)[2])
        edge(30.98, false)
        success(SPELL, 40)
        edge(40, true)
        near(1.43, info(40.1)[2])
        assert.is_truthy(VS.Snapshot():find("learned=1.4297/0.9805 owner=spender_c", 1, true))
    end)

    it("takes the last opener's kind for an ownerless edge, and learns nothing from it", function()
        success(TOTEM, 10)
        edge(10, true)
        edge(11, false)
        edge(20, true) -- no cast near it
        assert.are.same({ 20, 1 }, info(20.1))
        assert.are.equal(0, I.gcdOwner)
        edge(20.98, false) -- inside the totem window: only the missing owner keeps it from teaching
        I.Fold(21.5, false)
        assert.are.same({ 0, 1 }, I.gcdLearned)
    end)

    it(
        "keeps the duration after GcdInfo's first answer when the opener's success comes later, and still learns its kind",
        function()
            edge(10, true)
            assert.are.same({ 10, 1.5 }, info(10.01)) -- read: the provisional spell kind's
            success(TOTEM, 10.05)
            assert.are.same({ 10, 1.5 }, info(10.1)) -- unchanged between edges
            assert.are.equal(TOTEM, I.gcdOwner)
            edge(10.97, false)
            I.Fold(11.1, false)
            near(0.97, I.gcdLearned[2])
        end
    )

    it("never lets a pending success later than the edge by more than GCD_EDGE open it", function()
        success(SPELL, 10.5) -- logged ahead of the edge (an out-of-order log)
        edge(10, true)
        info(10.6)
        assert.are.equal(0, I.gcdOwner)
    end)

    it(
        "pins the GCD at an on-GCD success that no rising edge follows (in game: rend, then overpower; here a totem press)",
        function()
            success(SPELL, 10) -- rend: its success and rising edge
            edge(10, true)
            assert.are.same({ 10, 1.5 }, info(10.1))
            -- its GCD ends with no SPELL_UPDATE_COOLDOWN, so the flag stays up and the next press shows no edge
            success(TOTEM, 12.1)
            assert.are.same({ I.Quantise(12.1), 1 }, info(12.5))
            assert.are.equal(TOTEM, I.gcdOwner)
            assert.are.same({ 0, 0 }, info(13.2)) -- over at its own length
        end
    )

    it("re-fixes a success-pinned GCD at a rising edge within GCD_EDGE after it", function()
        success(TOTEM, 10)
        assert.are.same({ 10, 1 }, info(10.01)) -- pinned at the success before the edge
        edge(10.05, true)
        assert.are.same({ I.Quantise(10.05), 1 }, info(10.1))
        assert.are.equal(TOTEM, I.gcdOwner)
        edge(11.05, false)
        I.Fold(11.1, false)
        near(1.0, I.gcdLearned[2])
    end)

    it("ignores a late fall seen at the next press: it neither ends that press's GCD nor teaches", function()
        success(TOTEM, 10)
        edge(10, true)
        success(TOTEM, 11.1) -- the last GCD ended at 11 unseen; this press's event shows the fall, then the rise
        edge(11.1, false)
        assert.are.same({ I.Quantise(11.1), 1 }, info(11.15))
        edge(11.1, true)
        assert.are.same({ I.Quantise(11.1), 1 }, info(11.2))
        assert.are.equal(TOTEM, I.gcdOwner)
        assert.are.same({ 0, 0 }, I.gcdLearned)
    end)

    it("never lets an off-GCD success inside the window open the GCD", function()
        success(OFF, 10)
        edge(10.02, true)
        success(OFF, 10.05)
        info(10.1)
        assert.are.equal(0, I.gcdOwner)
    end)

    it("rejects a totem-kind fall of 2.0 s (two chained GCDs), of 1.1 s (seen late) and of 0.85 s", function()
        success(TOTEM, 10)
        edge(10, true)
        edge(12, false)
        success(TOTEM, 20)
        edge(20, true)
        edge(20.85, false)
        success(TOTEM, 30)
        edge(30, true)
        edge(31.1, false)
        I.Fold(31.2, false)
        assert.are.same({ 0, 0 }, I.gcdLearned)
    end)
end)
