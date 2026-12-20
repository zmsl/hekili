-- tests/Game/State/auras_spec.lua: the auras family and source (spec §4.5, §6.3).
local load = require("Game.State.helpers.load")
local fake = require("Game.State.helpers.fake_api")
local fs = require("Game.State.helpers.fake_spec")

describe("auras", function()
    local VS, I, S, Obs, ctl, api
    local SHOUT, REND = 1, 2 -- aura indices in fs.def

    before_each(function()
        api, ctl = fake.new()
        local ns = load.module()
        VS, I = ns.VirtualState, ns.VirtualStateInternal
        S, Obs = I.Sources, VS.Obs
        I.Build(fs.def(fs.new(9)), 1)
        VS.Start(api)
        ctl.Tick(1)
        I.ObsLog.Clear(I.log)
    end)

    local function fold(t)
        ctl.Tick(t)
        I.Fold(t, false)
        I.Settle(t)
    end

    it("reads a plain walk: expiry, stacks, an invented stable instance ID, AuraGen", function()
        ctl.now = 10
        ctl.auras.player.HELPFUL[1] = { spellId = fs.SPENDER_A, expirationTime = 130, applications = 0 }
        ctl.Fire("UNIT_AURA", "player")
        fold(10)
        local rec, stacks, applied, inst = VS.Aura("player", fs.SPENDER_A, 10)
        assert.are.same({ 130, 1, 10, "observed" }, { rec.est, stacks, applied, rec.basis })
        assert.is_true(inst > 0)
        local gen = VS.AuraGen("player")
        ctl.Fire("UNIT_AURA", "player")
        fold(11)
        assert.are.equal(gen, VS.AuraGen("player")) -- nothing changed
        assert.are.equal(inst, select(4, VS.Aura("player", fs.SPENDER_A, 11)))
        local id, r2 = VS.AuraByInstance("player", inst, 11)
        assert.are.same({ fs.SPENDER_A, 130 }, { id, r2.est })
    end)

    -- Reads of SPENDER_A at t expiring at `expires`, folded; its believed applied time.
    local function readA(t, expires)
        ctl.now = t
        ctl.auras.player.HELPFUL[1] = { spellId = fs.SPENDER_A, expirationTime = expires, applications = 0 }
        ctl.Fire("UNIT_AURA", "player")
        fold(t)
        return select(3, VS.Aura("player", fs.SPENDER_A, t))
    end

    it("a refreshed aura without an icd keeps its applied time (its tick phase)", function()
        assert.are.equal(10, readA(10, 25))
        assert.are.equal(10, readA(20, 35)) -- refreshed: a later expiry, the same phase
    end)

    it("an icd aura: a later expiry is a re-application, a jitter is not, a first-walk sighting is unknown", function()
        local def = fs.def(fs.new(9))
        def.auras[SHOUT].icd = 10
        I.Build(def, 1) -- the first clean walk is still to come
        assert.are.equal(0, readA(10, 25)) -- up at the first clean walk: gain unknown, applied one ICD back
        ctl.auras.player.HELPFUL[1] = nil
        ctl.Fire("UNIT_AURA", "player")
        fold(11) -- seen down
        assert.is_nil(VS.Aura("player", fs.SPENDER_A, 11))
        assert.are.equal(12, readA(12, 27)) -- a gain the walks saw
        assert.are.equal(20, readA(20, 35)) -- refreshed (a re-proc)
        assert.are.equal(20, readA(21, 35.2)) -- within I.AURA_REFRESH: the same application
    end)

    -- An aura may copy its talent's spell ID (the Cooldown Manager links both): the talent's own passive aura, if the
    -- client lists it, reads permanent (no expiry) and is not the buff
    it(
        "skips a talent's spell read permanent on the player; the same ID with an expiry, or the aura's own, counts",
        function()
            local def = fs.def(fs.new(9))
            def.auraIds[SHOUT] = { fs.SPENDER_A, 1011 } -- 1011: talent_a's spell
            I.Build(def, 1)
            local function walk(t, id, expires)
                ctl.now = t
                ctl.auras.player.HELPFUL[1] = { spellId = id, expirationTime = expires, applications = 0 }
                ctl.Fire("UNIT_AURA", "player")
                fold(t)
                return VS.Aura("player", fs.SPENDER_A, t)
            end
            assert.is_nil(walk(10, 1011, 0)) -- the talent's passive
            assert.are.equal(25, walk(11, 1011, 25).est) -- a timed one under the talent's ID: the buff
            ctl.auras.player.HELPFUL[1] = nil
            ctl.Fire("UNIT_AURA", "player")
            fold(12)
            assert.is_not_nil(walk(13, fs.SPENDER_A, 0)) -- the aura's own ID, permanent: up
            -- an aura whose own ID is the talent's (a form, an until-used buff): its permanent read is the buff
            def = fs.def(fs.new(9))
            def.auras[SHOUT] = setmetatable({ id = 1011 }, { __index = def.auras[SHOUT] })
            def.auraIds[SHOUT] = { 1011 }
            I.Build(def, 20)
            ctl.now = 21
            ctl.auras.player.HELPFUL[1] = { spellId = 1011, expirationTime = 0, applications = 0 }
            ctl.Fire("UNIT_AURA", "player")
            fold(21)
            assert.is_not_nil(VS.Aura("player", 1011, 21))
        end
    )

    it("finds a tracked aura past the 40th slot of one filter", function()
        ctl.now = 10
        for i = 1, 40 do
            ctl.auras.player.HELPFUL[i] = { spellId = 999999, expirationTime = 130, applications = 0 } -- untracked
        end
        ctl.auras.player.HELPFUL[41] = { spellId = fs.SPENDER_A, expirationTime = 130, applications = 0 }
        ctl.Fire("UNIT_AURA", "player")
        fold(10)
        assert.is_not_nil(VS.Aura("player", fs.SPENDER_A, 10))
        assert.are.equal(130, VS.Aura("player", fs.SPENDER_A, 10).est)
    end)

    it("in combat, counts a missing aura down only after it was seen readable in combat", function()
        ctl.now = 10
        ctl.auras.player.HELPFUL[1] = { spellId = fs.SPENDER_A, expirationTime = 130, applications = 0 }
        ctl.Fire("UNIT_AURA", "player")
        fold(10)
        ctl.Fire("PLAYER_REGEN_DISABLED")
        ctl.auras.player.HELPFUL[1] = nil
        ctl.Fire("UNIT_AURA", "player")
        fold(12)
        assert.is_truthy(VS.Aura("player", fs.SPENDER_A, 12)) -- a miss may be the client hiding it
        ctl.auras.player.HELPFUL[1] = { spellId = fs.SPENDER_A, expirationTime = 130, applications = 0 }
        ctl.Fire("UNIT_AURA", "player")
        ctl.auras.player.HELPFUL[1] = nil
        ctl.Fire("UNIT_AURA", "player")
        fold(13)
        assert.is_nil(VS.Aura("player", fs.SPENDER_A, 13))
    end)

    -- an aura gained and taken in one frame (an until-used buff and the cast that spends it, one macro): the walk that
    -- misses it runs before the fold that would believe it up, so its miss is logged against the read staged before it
    it("an aura one walk saw up and the next missed, both before the fold, ends down (in and out of combat)", function()
        local function gainAndLose(t)
            ctl.now = t
            ctl.auras.player.HELPFUL[1] = { spellId = fs.SPENDER_A, expirationTime = t + 120, applications = 0 }
            ctl.Fire("UNIT_AURA", "player")
            ctl.auras.player.HELPFUL[1] = nil
            ctl.Fire("UNIT_AURA", "player")
            fold(t)
            return VS.Aura("player", fs.SPENDER_A, t)
        end
        assert.is_nil(gainAndLose(10))
        ctl.Fire("PLAYER_REGEN_DISABLED")
        assert.is_nil(gainAndLose(20)) -- the first walk saw it readable in combat: the miss is a fact
    end)

    it("stops at a walk that raises or answers a secret, and logs nothing for it", function()
        ctl.now = 10
        I.AuraModel(2, REND, 10, 25, 1, 10, Obs.CastSuccess, true)
        ctl.auraError.target = true
        ctl.Fire("UNIT_AURA", "target")
        assert.are.equal("error", S.status["aura walk target"])
        ctl.auraError.target = nil
        ctl.auras.target.HARMFUL[1] = fake.SECRET
        ctl.Fire("UNIT_AURA", "target")
        assert.are.equal(0, I.log.n)
        assert.are.equal("secret", S.status["aura walk target"])
        fold(10)
        assert.are.equal(25, VS.Aura("target", fs.SPENDER_C, 10).est) -- an incomplete walk logs nothing down
    end)

    it("notes the walk per unit: a raising target walk leaves the player's readable", function()
        ctl.now = 10
        ctl.auras.player.HELPFUL[1] = { spellId = fs.SPENDER_A, expirationTime = 130, applications = 0 }
        ctl.Fire("UNIT_AURA", "player")
        ctl.auraError.target = true
        ctl.Fire("UNIT_AURA", "target")
        assert.are.equal("readable", S.status["aura walk player"])
        assert.are.equal("error", S.status["aura walk target"])
    end)

    it("names a third unit's walk status, and notes a clean walk readable with no tracked aura up", function()
        local api2, ctl2 = fake.new()
        local ns2 = load.module()
        local def = fs.def(fs.new(9))
        def.units[3] = "focus"
        ctl2.auras.focus = { HELPFUL = {}, HARMFUL = {} }
        ctl2.exists.focus = true
        ns2.VirtualStateInternal.Build(def, 1)
        ns2.VirtualState.Start(api2)
        ctl2.Fire("UNIT_AURA", "player") -- nothing on the player
        ctl2.Fire("UNIT_AURA", "focus")
        local status = ns2.VirtualStateInternal.Sources.status
        assert.are.same({ "readable", "readable" }, { status["aura walk player"], status["aura walk focus"] })
    end)

    it("stops at an entry whose spellId is secret, so a modelled debuff is not logged down", function()
        ctl.now = 10
        I.AuraModel(2, REND, 10, 25, 1, 10, Obs.CastSuccess, true)
        ctl.auras.target.HARMFUL[1] = { spellId = fake.SECRET, expirationTime = 130, applications = 0 }
        ctl.Fire("UNIT_AURA", "target")
        fold(10)
        assert.are.equal("secret", S.status["aura walk target"])
        assert.are.equal(25, VS.Aura("target", fs.SPENDER_C, 10).est)
    end)

    it("orders AuraAt by applied time, filters by helpful/harmful and by est > now", function()
        I.AuraModel(2, REND, 5, 20, 1, 5, Obs.CastSuccess, true)
        I.AuraModel(1, SHOUT, 6, 126, 1, 6, Obs.CastSuccess, false)
        assert.are.equal(fs.SPENDER_C, (VS.AuraAt("target", "HARMFUL", 1, 7)))
        assert.is_nil(VS.AuraAt("target", "HELPFUL", 1, 7))
        assert.are.equal(fs.SPENDER_A, (VS.AuraAt("player", "HELPFUL", 1, 7)))
        assert.is_nil(VS.AuraAt("target", "HARMFUL", 1, 21))
        fold(21)
        assert.is_nil(VS.Aura("target", fs.SPENDER_C, 21)) -- expired by time
    end)

    it(
        "gives a target already held at a /reload its memory slot (Start, then the first build), so its death is seen",
        function()
            local api2, ctl2 = fake.new()
            ctl2.now = 1
            local ns2 = load.module()
            local VS2, I2 = ns2.VirtualState, ns2.VirtualStateInternal
            VS2.Start(api2) -- PLAYER_LOGIN: a target is held (ctl2.guid.target), nothing built yet
            I2.Build(fs.def(fs.new(9)), 1) -- the first SpecChanged (PLAYER_ENTERING_WORLD); no PLAYER_TARGET_CHANGED comes
            ctl2.Tick(1)
            I2.Fold(1, false)
            assert.is_true(I2.curSlot > 0)
            I2.AuraModel(2, REND, 1, 20, 1, 1, Obs.CastSuccess, true)
            ctl2.dead.target = true
            I2.Sources.RunPolls(2)
            I2.Fold(2, false)
            assert.is_nil(VS2.Aura("target", fs.SPENDER_C, 2))
        end
    )

    it("forgets the target's auras when the target is cleared or dies", function()
        ctl.now = 10
        ctl.Fire("PLAYER_TARGET_CHANGED")
        fold(10)
        I.AuraModel(2, REND, 10, 25, 1, 10, Obs.CastSuccess, true)
        ctl.guid.target = nil
        ctl.Fire("PLAYER_TARGET_CHANGED")
        fold(11)
        assert.is_nil(VS.Aura("target", fs.SPENDER_C, 11))
        ctl.guid.target = "Creature-1"
        ctl.Fire("PLAYER_TARGET_CHANGED")
        fold(12)
        assert.are.equal(25, VS.Aura("target", fs.SPENDER_C, 12).est) -- still remembered
        ctl.dead.target = true
        ctl.Tick(13)
        I.Sources.RunPolls(13)
        I.Fold(13, false)
        assert.is_nil(VS.Aura("target", fs.SPENDER_C, 13))
    end)

    it("remembers what it believed about a target across a swap back", function()
        ctl.now = 10
        ctl.Fire("PLAYER_TARGET_CHANGED")
        fold(10)
        I.AuraModel(2, REND, 10, 25, 1, 10, Obs.CastSuccess, true)
        ctl.guid.target = "Creature-2"
        ctl.Fire("PLAYER_TARGET_CHANGED")
        fold(11)
        assert.is_nil(VS.Aura("target", fs.SPENDER_C, 11))
        assert.are.equal(1, VS.Count.WithAura(fs.SPENDER_C, 11)) -- remembered on the other target
        ctl.guid.target = "Creature-1"
        ctl.Fire("PLAYER_TARGET_CHANGED")
        fold(12)
        assert.are.equal(25, VS.Aura("target", fs.SPENDER_C, 12).est)
    end)

    it("walks the player and target again once combat ends, so an aura hidden in combat reads up", function()
        local get, calls = api.C_UnitAuras.GetAuraDataByIndex, 0
        api.C_UnitAuras.GetAuraDataByIndex = function(...)
            calls = calls + 1
            return get(...)
        end
        ctl.now = 10
        ctl.Fire("PLAYER_REGEN_DISABLED")
        ctl.auras.player.HELPFUL[1] = { spellId = fs.SPENDER_A, expirationTime = 130, applications = 0 }
        ctl.auraError.player = true
        ctl.Fire("UNIT_AURA", "player")
        fold(10)
        assert.is_nil(VS.Aura("player", fs.SPENDER_A, 10)) -- the in-combat walk raised: believed down
        calls = 0
        S.RunPolls(11) -- in combat: no pending walk
        assert.are.equal(0, calls)
        ctl.auraError.player = nil
        ctl.Fire("PLAYER_REGEN_ENABLED")
        S.RunPolls(12)
        I.Fold(12, false)
        assert.are.equal(130, VS.Aura("player", fs.SPENDER_A, 12).est)
        assert.is_true(calls > 0)
        calls = 0
        S.RunPolls(13) -- the walk completed: nothing pending
        assert.are.equal(0, calls)
    end)

    it("retries the after-combat walk until the player walk completes", function()
        ctl.now = 10
        ctl.Fire("PLAYER_REGEN_DISABLED")
        ctl.auras.player.HELPFUL[1] = { spellId = fs.SPENDER_A, expirationTime = 130, applications = 0 }
        ctl.auraError.player = true
        ctl.Fire("PLAYER_REGEN_ENABLED")
        S.RunPolls(11)
        I.Fold(11, false)
        assert.is_nil(VS.Aura("player", fs.SPENDER_A, 11))
        ctl.auraError.player = nil
        S.RunPolls(12)
        I.Fold(12, false)
        assert.are.equal(130, VS.Aura("player", fs.SPENDER_A, 12).est)
    end)

    it("walks nothing when combat starts again before the poll, and walks an existing target after combat", function()
        local get, calls = api.C_UnitAuras.GetAuraDataByIndex, 0
        api.C_UnitAuras.GetAuraDataByIndex = function(...)
            calls = calls + 1
            return get(...)
        end
        ctl.now = 10
        ctl.Fire("PLAYER_REGEN_DISABLED")
        ctl.Fire("PLAYER_REGEN_ENABLED")
        ctl.Fire("PLAYER_REGEN_DISABLED")
        calls = 0
        S.RunPolls(11) -- pending, but in combat
        assert.are.equal(0, calls)
        ctl.auras.target.HARMFUL[1] = { spellId = fs.SPENDER_C, expirationTime = 30, applications = 0 }
        ctl.Fire("PLAYER_REGEN_ENABLED")
        S.RunPolls(12)
        I.Fold(12, false)
        assert.are.equal(30, VS.Aura("target", fs.SPENDER_C, 12).est)
    end)

    describe("the combat-exit walk counts its corrections (exitFix, decision 105)", function()
        local function exitWalk(t)
            ctl.Fire("PLAYER_REGEN_ENABLED")
            S.RunPolls(t)
            I.Fold(t, false)
        end
        local function up(spell, expires)
            ctl.auras.player.HELPFUL[1] = { spellId = spell, expirationTime = expires, applications = 0 }
        end

        before_each(function()
            ctl.now = 10
            ctl.Fire("PLAYER_REGEN_DISABLED")
        end)

        it("modelled up, the walk says down: corrected and counted once", function()
            I.AuraModel(1, SHOUT, 10, 40, 1, 10, Obs.CastSuccess, false)
            exitWalk(12)
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 12))
            assert.are.equal(1, I.auraExitFix[SHOUT])
            S.RunPolls(13) -- nothing pending: no second count
            assert.are.equal(1, I.auraExitFix[SHOUT])
        end)

        it("modelled down (the in-combat walk raised), the walk says up: corrected and counted once", function()
            up(fs.SPENDER_A, 130)
            ctl.auraError.player = true
            ctl.Fire("UNIT_AURA", "player")
            fold(10)
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 10))
            ctl.auraError.player = nil
            exitWalk(12)
            assert.are.equal(130, VS.Aura("player", fs.SPENDER_A, 12).est)
            assert.are.equal(1, I.auraExitFix[SHOUT])
        end)

        it("the walk agrees, up or down: nothing counted", function()
            I.AuraModel(1, SHOUT, 10, 130, 1, 10, Obs.CastSuccess, false)
            up(fs.SPENDER_A, 130)
            exitWalk(12)
            for j = 1, I.auras.nAura do
                assert.are.same({ j, 0, 0 }, { j, I.auraExitFix[j], I.auraExitFix[I.AURA_UNIT + j] })
            end
        end)

        it("a refresh edge (up with a later expiry) and a record already lapsed by time count nothing", function()
            I.AuraModel(1, SHOUT, 10, 40, 1, 10, Obs.CastSuccess, false)
            I.AuraModel(2, REND, 10, 11, 1, 10, Obs.CastSuccess, true) -- lapsed by 12, not yet folded down
            up(fs.SPENDER_A, 130)
            exitWalk(12)
            assert.are.equal(130, VS.Aura("player", fs.SPENDER_A, 12).est)
            assert.are.same({ 0, 0 }, { I.auraExitFix[SHOUT], I.auraExitFix[I.AURA_UNIT + REND] })
        end)

        it("counts the target's exit walk under its own key", function()
            I.AuraModel(2, REND, 10, 40, 1, 10, Obs.CastSuccess, true)
            exitWalk(12)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 12))
            assert.are.same({ 1, 0 }, { I.auraExitFix[I.AURA_UNIT + REND], I.auraExitFix[REND] })
        end)

        -- The real exit frame: the events, then the drain's polls (poll 10 walks again), then the fold.
        local function frame(t)
            ctl.Tick(t)
            S.RunPolls(t)
            I.Fold(t, false)
        end

        it("a UNIT_AURA walk in the exit frame, then poll 10's walk before the fold: down counted once", function()
            I.AuraModel(1, SHOUT, 10, 40, 1, 10, Obs.CastSuccess, false)
            ctl.Fire("PLAYER_REGEN_ENABLED")
            ctl.Fire("UNIT_AURA", "player")
            frame(12)
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 12))
            assert.are.equal(1, I.auraExitFix[SHOUT])
        end)

        it("a UNIT_AURA walk in the exit frame, then poll 10's walk before the fold: up counted once", function()
            up(fs.SPENDER_A, 130)
            ctl.auraError.player = true
            ctl.Fire("UNIT_AURA", "player")
            fold(10)
            ctl.auraError.player = nil
            ctl.Fire("PLAYER_REGEN_ENABLED")
            ctl.Fire("UNIT_AURA", "player")
            frame(12)
            assert.are.equal(130, VS.Aura("player", fs.SPENDER_A, 12).est)
            assert.are.equal(1, I.auraExitFix[SHOUT])
        end)

        it("two UNIT_AURA walks in the exit frame count each correction once", function()
            I.AuraModel(1, SHOUT, 10, 40, 1, 10, Obs.CastSuccess, false)
            I.AuraModel(2, REND, 10, 40, 1, 10, Obs.CastSuccess, true)
            ctl.Fire("PLAYER_REGEN_ENABLED")
            ctl.Fire("UNIT_AURA", "player")
            ctl.Fire("UNIT_AURA", "target")
            ctl.Fire("UNIT_AURA", "player")
            ctl.Fire("UNIT_AURA", "target")
            frame(12)
            assert.are.same({ 1, 1 }, { I.auraExitFix[SHOUT], I.auraExitFix[I.AURA_UNIT + REND] })
        end)

        it("a failed exit walk then its retry counts once", function()
            up(fs.SPENDER_A, 130)
            ctl.auraError.player = true
            exitWalk(11)
            assert.are.equal(0, I.auraExitFix[SHOUT])
            ctl.auraError.player = nil
            exitWalk(12) -- the retry (pending still set)
            S.RunPolls(13)
            assert.are.equal(1, I.auraExitFix[SHOUT])
        end)

        it("a walk after a build, out of combat, counts nothing", function()
            exitWalk(11)
            up(fs.SPENDER_A, 130)
            I.Build(fs.def(fs.new(9)), 1) -- every record cleared; the next poll 10 walks
            S.RunPolls(12)
            I.Fold(12, false)
            assert.are.equal(130, VS.Aura("player", fs.SPENDER_A, 12).est)
            assert.are.equal(0, I.auraExitFix[SHOUT])
        end)

        it("resets at PLAYER_REGEN_DISABLED; a pull before the walk counts nothing", function()
            I.AuraModel(1, SHOUT, 10, 40, 1, 10, Obs.CastSuccess, false)
            exitWalk(12)
            assert.are.equal(1, I.auraExitFix[SHOUT])
            ctl.Fire("PLAYER_REGEN_DISABLED")
            assert.are.equal(0, I.auraExitFix[SHOUT])
            I.AuraModel(1, SHOUT, 13, 40, 1, 13, Obs.CastSuccess, false)
            ctl.Fire("PLAYER_REGEN_ENABLED")
            ctl.Fire("PLAYER_REGEN_DISABLED") -- pulled again before poll 10
            ctl.Fire("UNIT_AURA", "player") -- an in-combat walk misses it: no exit walk
            S.RunPolls(14)
            assert.are.equal(0, I.auraExitFix[SHOUT])
        end)

        it("allocates nothing over 1000 fights' exit walks, up and down", function()
            local alloc = require("Game.State.helpers.alloc")
            local t, n, total = 10, 0, 0
            local aura = { spellId = fs.SPENDER_A, expirationTime = 1e9, applications = 0 }
            assert.are.equal(
                0,
                alloc.bytes(function()
                    t = t + 0.01
                    n = n + 1
                    if n % 2 == 1 then -- modelled up, the walk says down
                        ctl.auras.player.HELPFUL[1] = nil
                        I.AuraModel(1, SHOUT, t, t + 30, 1, t, Obs.CastSuccess, false)
                    else -- believed down since the last fight, the walk says up
                        ctl.auras.player.HELPFUL[1] = aura
                    end
                    ctl.Fire("PLAYER_REGEN_ENABLED")
                    S.RunPolls(t)
                    I.Fold(t, false)
                    total = total + I.auraExitFix[SHOUT]
                    ctl.Fire("PLAYER_REGEN_DISABLED")
                end, 1000)
            )
            assert.is_true(total >= 1000) -- every fight's exit corrected SHOUT (both sides measured)
        end)
    end)

    describe("a proc seen through its spell's overlay (`overlay`, C2)", function()
        local OVERLAY = 5001 -- a generic spell whose overlay the proc lights
        local lit

        before_each(function()
            local def = fs.def(fs.new(9))
            def.auras[SHOUT] = { key = "spender_a", id = fs.SPENDER_A, overlay = OVERLAY }
            I.Build(def, 1)
            I.ObsLog.Clear(I.log)
            lit = {}
            api.C_SpellActivationOverlay.IsSpellOverlayed = function(id)
                return lit[id]
            end
        end)

        local function poll(t)
            ctl.Tick(t)
            S.RunPolls(t)
            I.Fold(t, false)
            I.Settle(t)
        end

        local function secretWalk()
            ctl.auras.player.HELPFUL[1] = fake.SECRET
            ctl.Fire("UNIT_AURA", "player")
        end

        it("in combat with the walk secret, reads the proc up while its overlay is on, down once it is off", function()
            ctl.now = 10
            ctl.Fire("PLAYER_REGEN_DISABLED")
            secretWalk()
            lit[OVERLAY] = true
            poll(10)
            local rec = VS.Aura("player", fs.SPENDER_A, 10)
            assert.are.same({ math.huge, "observed" }, { rec.est, rec.basis }) -- a Read with no expiry
            poll(11)
            assert.is_truthy(VS.Aura("player", fs.SPENDER_A, 11))
            lit[OVERLAY] = false
            poll(12)
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 12))
        end)

        it("leaves the belief alone on a secret overlay answer", function()
            ctl.now = 10
            ctl.Fire("PLAYER_REGEN_DISABLED")
            secretWalk()
            I.AuraModel(1, SHOUT, 10, 20, 1, 10, Obs.CastSuccess, false)
            lit[OVERLAY] = fake.SECRET
            poll(11)
            assert.are.equal(20, VS.Aura("player", fs.SPENDER_A, 11).est)
        end)

        it("lets a plain walk win: the overlay is not read while the player walk completes", function()
            ctl.now = 10
            ctl.auras.player.HELPFUL[1] = { spellId = fs.SPENDER_A, expirationTime = 30, applications = 0 }
            ctl.Fire("UNIT_AURA", "player")
            lit[OVERLAY] = false
            poll(10)
            assert.are.equal(30, VS.Aura("player", fs.SPENDER_A, 10).est)
            ctl.auras.player.HELPFUL[1] = nil
            ctl.Fire("UNIT_AURA", "player")
            lit[OVERLAY] = true
            poll(11)
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 11))
        end)

        it("takes an overlay-read proc down once its overlay is off, even after the walk turns plain", function()
            ctl.now = 10
            ctl.Fire("PLAYER_REGEN_DISABLED")
            secretWalk()
            lit[OVERLAY] = true
            poll(10)
            ctl.auras.player.HELPFUL[1] = nil
            ctl.Fire("UNIT_AURA", "player") -- plain and complete, but in combat a miss is not a down
            lit[OVERLAY] = false
            poll(11)
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 11))
        end)

        it("allocates nothing over 1000 polls", function()
            local alloc = require("Game.State.helpers.alloc")
            ctl.now = 10
            ctl.Fire("PLAYER_REGEN_DISABLED")
            secretWalk()
            local t = 10
            assert.are.equal(
                0,
                alloc.bytes(function()
                    t = t + 0.01
                    lit[OVERLAY] = not lit[OVERLAY]
                    S.RunPolls(t)
                    I.Fold(t, false)
                end, 1000)
            )
        end)
    end)

    describe("an aura spent by hits on the player (`consumedBy`, tank design §3)", function()
        local BLOCKED, BLOCK, DODGE -- I.HitKind's, read once I is loaded (a tag-filtered run skips the earlier cases)

        local function hit(t, kind)
            S.Direct(Obs.PlayerHit, t, kind, 0, 20)
            I.Fold(t, false)
        end

        before_each(function()
            BLOCKED, BLOCK, DODGE = I.HitKind.BLOCKED, I.HitKind.BLOCK, I.HitKind.DODGE
            local def = fs.def(fs.new(9))
            def.auras[SHOUT] =
                { key = "spender_a", id = fs.SPENDER_A, max_stack = 2, consumedBy = { BLOCK = true, BLOCKED = true } }
            I.Build(def, 1)
            I.ObsLog.Clear(I.log)
            I.AuraModel(1, SHOUT, 10, 17, 2, 10, 0) -- up from 10 to 17 with 2 stacks (its `now`)
        end)

        it("takes one stack per hit of a listed kind and removes the aura at 0", function()
            hit(11, BLOCK)
            local rec, stacks = VS.Aura("player", fs.SPENDER_A, 11)
            assert.are.same({ 17, 1, "modelled" }, { rec.est, stacks, rec.basis })
            hit(12, BLOCKED)
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 12))
            hit(13, BLOCK) -- down: nothing to spend
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 13))
        end)

        it("ignores the other kinds, an expired aura, and an aura without `consumedBy`", function()
            hit(11, DODGE)
            assert.are.equal(2, select(2, VS.Aura("player", fs.SPENDER_A, 11)))
            I.AuraModel(1, REND, 10, 30, 1, 10, 0) -- no `consumedBy`
            hit(12, BLOCK)
            assert.are.equal(1, select(2, VS.Aura("player", fs.SPENDER_C, 12)))
            hit(18, BLOCK) -- past the shout's expiry: its last stack is not spent
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 18))
            assert.are.equal(1, I.auras.stacks[1][SHOUT])
        end)

        it("with `consumeIcd` spends one stack per window: hits inside it spend none (aura audit C2)", function()
            local def = fs.def(fs.new(9))
            def.auras[SHOUT] = {
                key = "spender_a",
                id = fs.SPENDER_A,
                max_stack = 3,
                consumedBy = { BLOCK = true },
                consumeIcd = 3.5,
            }
            I.Build(def, 1)
            I.ObsLog.Clear(I.log)
            I.AuraModel(1, SHOUT, 10, 40, 3, 10, 0)
            hit(11, BLOCK)
            assert.are.equal(2, select(2, VS.Aura("player", fs.SPENDER_A, 11)))
            hit(12, BLOCK) -- inside the window
            hit(14.4, BLOCK)
            assert.are.equal(2, select(2, VS.Aura("player", fs.SPENDER_A, 14.4)))
            hit(14.5, BLOCK) -- the window's end: the next spends
            assert.are.equal(1, select(2, VS.Aura("player", fs.SPENDER_A, 14.5)))
            I.AuraModel(1, SHOUT, 15, 45, 3, 15, 0) -- a recast refills it; the window runs on (wowsims's timer)
            hit(16, BLOCK)
            assert.are.equal(3, select(2, VS.Aura("player", fs.SPENDER_A, 16)))
            hit(18, BLOCK)
            assert.are.equal(2, select(2, VS.Aura("player", fs.SPENDER_A, 18)))
        end)

        -- L2361 (c): a plain walk in the hit's own frame already shows its spend (a frame's aura reads reach the log
        -- before its staged hit), so the read wins and the hit spends no second stack: a partial spend and the last one
        it(
            "a plain stacks read in the hit's frame already shows the spend: the hit spends no second stack (L2361)",
            function()
                local def = fs.def(fs.new(9))
                def.auras[SHOUT] =
                    { key = "spender_a", id = fs.SPENDER_A, max_stack = 3, consumedBy = { BLOCKED = true } }
                I.Build(def, 1)
                I.ObsLog.Clear(I.log)
                I.AuraModel(1, SHOUT, 10, 40, 3, 10, 0)
                local function frame(t, shown) -- a blocked hit lands; the client's walk shows `shown` stacks (nil: no walk)
                    ctl.now = t
                    if shown then
                        ctl.auras.player.HELPFUL[1] =
                            { spellId = fs.SPENDER_A, expirationTime = 40, applications = shown }
                        ctl.Fire("UNIT_AURA", "player")
                    end
                    ctl.Fire("UNIT_COMBAT", "player", "WOUND", "BLOCK", 12, 1)
                    fold(t)
                    return (select(2, VS.Aura("player", fs.SPENDER_A, t)))
                end
                assert.are.equal(2, frame(11, 2)) -- 3 -> 2: the read shows it
                assert.are.equal(1, frame(13, 1)) -- 2 -> 1
                assert.is_nil(frame(15)) -- a hit with no walk in its frame still spends the last stack
            end
        )

        it("allocates nothing over 1000 hits", function()
            local alloc = require("Game.State.helpers.alloc")
            local t = 11
            assert.are.equal(
                0,
                alloc.bytes(function()
                    t = t + 0.01
                    I.AuraModel(1, SHOUT, t, t + 7, 2, t, 0)
                    hit(t, BLOCK)
                end, 1000)
            )
        end)
    end)

    describe("presence from the router and the viewer leaf (providers decision 80, 90)", function()
        local item

        before_each(function()
            ctl.viewer.sets[2] = { 501 }
            ctl.viewer.infos[501] = { spellID = fs.SPENDER_A }
            ctl.viewer.sets[0] = { 600 }
            ctl.viewer.infos[600] = { spellID = fs.SPENDER_A } -- a cooldown entry (Essential) for the same aura
            item = ctl.ViewerItem("BuffIconCooldownViewer", 1, 501)
            item.unit = "player"
            -- shortcut: stands in for Task 1's provider resolution in I.Build; Task 1 replaces it with `d.providers` alone
            local P = I.PRESENCE.router
            P.Activate(api, 1, fs.def(fs.new(9)), { viewer = true })
            I.presence = P
            I.OnPresence(P)
            ctl.now = 10
            ctl.Fire("PLAYER_REGEN_DISABLED")
            ctl.auras.player.HELPFUL[1] = fake.SECRET -- the walk is secret: presence may stage
            ctl.Fire("UNIT_AURA", "player")
            I.ObsLog.Clear(I.log)
        end)

        local function poll(t)
            ctl.Tick(t)
            S.RunPolls(t)
            I.Fold(t, false)
            I.Settle(t)
        end

        it("a viewer UP for an aura believed down stages one Read up and counts one disagreement", function()
            ctl.ViewerAura(item, "player")
            poll(10) -- the sweep at poll 15 reads the item: an edge
            local rec = VS.Aura("player", fs.SPENDER_A, 10)
            assert.are.same({ 130, "observed" }, { rec.est, rec.basis }) -- from the light: its registered 120 s (C2)
            assert.are.same({ 1, 1 }, { I.presenceFacts[SHOUT], I.presenceDisagree[SHOUT] })
            poll(11) -- the poll agrees with the belief now: no fact
            assert.are.same({ 1, 1 }, { I.presenceFacts[SHOUT], I.presenceDisagree[SHOUT] })
        end)

        it("an UP for an aura already believed up counts a fact, no disagreement", function()
            I.AuraModel(1, SHOUT, 10, 20, 1, 10, Obs.CastSuccess, false)
            ctl.ViewerAura(item, "player")
            poll(11)
            assert.are.equal(20, VS.Aura("player", fs.SPENDER_A, 11).est)
            assert.are.same({ 1, 0 }, { I.presenceFacts[SHOUT], I.presenceDisagree[SHOUT] })
        end)

        it("the poll takes a believed-up aura down when an item seen holding it goes silent", function()
            I.AuraModel(1, SHOUT, 10, 20, 1, 10, Obs.CastSuccess, false)
            I.AuraOurs(1, SHOUT) -- our cast's (Families/Now.lua): rule 2.5.1
            ctl.ViewerAura(item, "player")
            poll(10.5) -- the item holds our application
            ctl.ViewerClear(item)
            poll(11)
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 11))
            assert.are.same({ 2, 1 }, { I.presenceFacts[SHOUT], I.presenceDisagree[SHOUT] })
        end)

        it("a never-lit item, a cooldown entry (Essential) included, never closes our cast self-buff (L279)", function()
            ctl.ViewerRelease(item) -- the Essential entry alone
            ctl.ViewerAcquire("EssentialCooldownViewer", 600, true) -- grows in combat; never shows the aura (F12)
            I.AuraModel(1, SHOUT, 10, 20, 1, 10, Obs.CastSuccess, false)
            for t = 10.5, 14, 0.5 do
                poll(t)
                assert.are.equal(20, VS.Aura("player", fs.SPENDER_A, t).est)
            end
            assert.are.same({ 0, 0 }, { I.presenceFacts[SHOUT], I.presenceDisagree[SHOUT] })
        end)

        it(
            "an item seen only for the target, held for the player while hidden, then silent keeps our buff (F1)",
            function()
                I.AuraModel(1, SHOUT, 10, 20, 1, 10, Obs.CastSuccess, false) -- our player application at 10
                ctl.ViewerAura(item, "target")
                poll(10.5) -- seen holding for the target only
                ctl.viewer.shown.BuffIconCooldownViewer = false
                ctl.ViewerAura(item, "player")
                poll(11) -- hidden: stale for the player, no sSeen write
                ctl.viewer.shown.BuffIconCooldownViewer = nil
                ctl.ViewerClear(item)
                poll(11.5)
                poll(12)
                assert.are.equal(20, VS.Aura("player", fs.SPENDER_A, 12).est)
                assert.are.equal(0, I.presenceDisagree[SHOUT])
            end
        )

        it("out of combat, a plain walk wins: presence stages nothing (in combat it does not: I7)", function()
            ctl.Fire("PLAYER_REGEN_ENABLED")
            ctl.auras.player.HELPFUL[1] = nil
            ctl.Fire("UNIT_AURA", "player")
            I.ObsLog.Clear(I.log)
            ctl.ViewerAura(item, "player")
            poll(11)
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 11))
            assert.are.same({ 0, 0 }, { I.presenceFacts[SHOUT], I.presenceDisagree[SHOUT] })
        end)

        it("a staged read cut short by a plain walk does not suppress the next fight's edge", function()
            ctl.ViewerAura(item, "player")
            poll(10) -- in combat: the sweep's edge stages a Read up, the fold takes it
            assert.are.equal(130, VS.Aura("player", fs.SPENDER_A, 10).est)
            assert.are.same({ 1, 1 }, { I.presenceFacts[SHOUT], I.presenceDisagree[SHOUT] })
            ctl.Fire("PLAYER_REGEN_ENABLED") -- combat ends, the walk turns plain and shows it gone
            ctl.auras.player.HELPFUL[1] = nil
            ctl.Fire("UNIT_AURA", "player")
            poll(10.5)
            ctl.Fire("UNIT_AURA", "player")
            ctl.ViewerClear(item)
            poll(11)
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 11))
            ctl.now = 20 -- the next fight: the walk is secret, the viewer shows the aura before any poll
            ctl.Fire("PLAYER_REGEN_DISABLED")
            ctl.auras.player.HELPFUL[1] = fake.SECRET
            ctl.Fire("UNIT_AURA", "player")
            ctl.ViewerAura(item, "player")
            poll(21)
            poll(22)
            assert.are.equal(141, VS.Aura("player", fs.SPENDER_A, 22).est)
            assert.are.same({ 1, 1 }, { I.presenceFacts[SHOUT], I.presenceDisagree[SHOUT] })
        end)

        it("prints the exit walk's corrections on the presence line (exitFix)", function()
            I.AuraModel(1, SHOUT, 10, 40, 1, 10, Obs.CastSuccess, false)
            ctl.auras.player.HELPFUL[1] = nil -- plain again out of combat: the walk shows it gone
            ctl.Fire("PLAYER_REGEN_ENABLED")
            poll(12)
            local snap = VS.Snapshot()
            assert.is_truthy(snap:find("presence spender_a unit=player fact=unknown from=walk n=0 ", 1, true), snap)
            assert.is_truthy(snap:find("beliefDisagree=0 itemDisagree=0 ambiguous=0 lost=0 exitFix=1", 1, true), snap)
        end)

        it("allocates nothing over 1000 polls, sweeps and edges", function()
            local alloc = require("Game.State.helpers.alloc")
            local t = 10
            assert.are.equal(
                0,
                alloc.bytes(function()
                    t = t + 0.01
                    -- the item's fields directly (ctl.ViewerAura logs its writes: the fake's allocation)
                    local on = item.auraInstanceID == nil
                    item.auraInstanceID, item.auraDataUnit = on and fake.SECRET or nil, on and "player" or nil
                    S.RunPolls(t)
                    I.Fold(t, false)
                end, 1000)
            )
        end)
    end)

    -- cdm-default §2.5 (Task 4b): who may close (ours, decision 111 as amended: the target too), the bounded UP (C2,
    -- decision 112), the walk wins out of combat only (I7), forms skipped (M5), the floor, the snapshot section.
    describe("reconciliation of the reduced facts (cdm-default §2.5)", function()
        local pi, ti, P -- the player aura's item (SHOUT), the target debuff's item (REND), the router

        local function start(def)
            ctl.now = 1 -- a restart's own observations are stamped before the fight's (the log folds in order)
            def.providers = { presence = "router", viewer = true }
            I.Build(def, 1)
            VS.Start(api)
            P = I.presence
            ctl.now = 10
            ctl.Fire("PLAYER_TARGET_CHANGED") -- mob A (Creature-1) in its memory slot
            I.Fold(10, false)
            ctl.Fire("PLAYER_REGEN_DISABLED")
            ctl.auras.player.HELPFUL[1] = fake.SECRET -- both walks secret: only the reduced facts speak
            ctl.auras.target.HARMFUL[1] = fake.SECRET
            ctl.Fire("UNIT_AURA", "player")
            ctl.Fire("UNIT_AURA", "target")
            I.ObsLog.Clear(I.log)
        end

        before_each(function()
            ctl.viewer.sets[2] = { 501, 502 }
            ctl.viewer.infos[501] = { spellID = fs.SPENDER_A }
            ctl.viewer.infos[502] = { spellID = fs.SPENDER_C }
            pi = ctl.ViewerItem("BuffIconCooldownViewer", 1, 501)
            ti = ctl.ViewerItem("BuffIconCooldownViewer", 2, 502)
            start(fs.def(fs.new(9)))
        end)

        local function poll(t)
            ctl.now = t
            ctl.Tick(t)
            S.RunPolls(t)
            I.Fold(t, false)
            I.Settle(t)
        end
        -- Our cast's write as Families/Now.lua makes it: the record, then ours.
        local function cast(u, j, t, d)
            I.AuraModel(u, j, t, t + d, 1, t, Obs.CastSuccess, u == 2)
            I.AuraOurs(u, j)
        end
        local function est(unit, spell, t)
            local r = VS.Aura(unit, spell, t)
            return r and r.est
        end
        local function swap(guid, t)
            ctl.now = t
            ctl.guid.target = guid
            ctl.Fire("PLAYER_TARGET_CHANGED")
        end

        -- (lane aura-stacks) the live path of a proc (Heating Up): the Cooldown Manager's light opens it at 1 stack, the
        -- library's stack band lifts it; our spend at 3 closes it and the band (the item still lit, its count not yet
        -- rewritten) neither re-opens it nor gives a re-open its old count
        it("a proc the light opened takes its stacks from the stack band; our spend at 3 is not undone", function()
            local CH = I.STACK_BAND - SHOUT
            local function band(t, lo, hi, bt)
                I.bandT[CH], I.bandShows[CH] = bt or t, 1 / 6
                S.Direct(Obs.Band, t, CH, lo, hi)
            end
            ctl.ViewerAura(pi, "player")
            poll(10.5)
            assert.are.equal(1, select(2, VS.Aura("player", fs.SPENDER_A, 10.5))) -- opened by the light, 1 stack
            band(10.7, 0, 2)
            poll(10.7)
            assert.are.equal(1, select(2, VS.Aura("player", fs.SPENDER_A, 10.7))) -- up: at least 1
            band(11, 3, 3)
            poll(11)
            assert.are.equal(3, select(2, VS.Aura("player", fs.SPENDER_A, 11)))
            I.AuraModel(1, SHOUT, 0, 0, 0, 11.1, Obs.CastSuccess, false, true) -- our spend (a Pyroblast)
            for t = 11.2, 11.6, 0.2 do
                band(t, 3, 3, 11) -- the item still lit, its count as before the spend
                poll(t)
                local rec, n = VS.Aura("player", fs.SPENDER_A, t)
                assert.is_true(rec == nil or n < 3, t)
            end
            ctl.ViewerClear(pi)
            band(11.8, 0, 0, 11.75)
            poll(11.8)
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 11.8))
        end)

        -- (aura-stacks review m1) the band on a down record is kept, not applied (no delta); the light's open is a
        -- write, and it lands inside the live band at once (set()'s clamp), not at the band's next re-assert
        it("a band on a down record moves nothing; the light opens it inside the band at once", function()
            local CH = I.STACK_BAND - SHOUT
            poll(10.1)
            local gen = VS.AuraGen("player")
            I.bandT[CH], I.bandShows[CH] = 10.2, 1 / 6
            S.Direct(Obs.Band, 10.2, CH, 3, 3)
            poll(10.2)
            assert.are.equal(gen, VS.AuraGen("player")) -- down: no stacks write, no update
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 10.2))
            ctl.ViewerAura(pi, "player")
            poll(10.5) -- no band re-asserted at this drain: only the open's own write
            assert.are.equal(3, select(2, VS.Aura("player", fs.SPENDER_A, 10.5)))
        end)

        -- banded has no floor of 1: it relies on every observed open carrying at least 1 (the Read handler); this pins it
        it("the light opens a record at none under a live band of 0 to 2: at least 1 (up settles 0 vs 1)", function()
            local CH = I.STACK_BAND - SHOUT
            I.bandT[CH], I.bandShows[CH] = 10.2, 1 / 6
            S.Direct(Obs.Band, 10.2, CH, 0, 1)
            poll(10.2)
            ctl.ViewerAura(pi, "player")
            poll(10.5)
            assert.are.equal(1, select(2, VS.Aura("player", fs.SPENDER_A, 10.5)))
        end)

        it(
            "a target DOWN closes our debuff once its item lit this application; never lit, it closes nothing",
            function()
                cast(2, REND, 10, 15)
                for t = 10.5, 12, 0.5 do
                    poll(t)
                    assert.are.equal(25, est("target", fs.SPENDER_C, t)) -- never lit: UNKNOWN, the model runs
                end
                assert.are.equal(I.UNDECIDED, P.Presence(REND, 2))
                ctl.ViewerAura(ti, "target")
                poll(12.5)
                assert.are.equal(I.UP, P.Presence(REND, 2))
                ctl.ViewerClear(ti) -- our debuff ends early (a dispel): the item that lit it goes silent
                poll(13)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 13))
            end
        )

        it("a target switch resets the item: silent on the new target it closes nothing; lit there, it does", function()
            I.verdictOff = true -- the seen rule alone (the item lit on A is proven: the verdict's twin is below)
            cast(2, REND, 10, 15)
            ctl.ViewerAura(ti, "target")
            poll(10.5)
            poll(11) -- lit for mob A's application
            swap("Creature-2", 11.1)
            ctl.ViewerClear(ti) -- the client clears A's light from the next frame
            poll(11.2)
            cast(2, REND, 11.5, 15) -- our debuff on mob B; its item has not lit it yet
            for t = 12, 13, 0.5 do
                poll(t)
                assert.are.equal(26.5, est("target", fs.SPENDER_C, t)) -- reset at the switch: no close
            end
            ctl.ViewerAura(ti, "target")
            poll(13.5)
            poll(14)
            ctl.ViewerClear(ti)
            poll(14.5)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 14.5)) -- control: lit on B, then silent: closes
        end)

        it("switching away and back does not restore a record the item closed", function()
            cast(2, REND, 10, 15)
            ctl.ViewerAura(ti, "target")
            poll(10.5)
            ctl.ViewerClear(ti)
            poll(11)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 11))
            swap("Creature-2", 12)
            poll(12.2)
            swap("Creature-1", 13)
            poll(13.2)
            poll(13.5)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 13.5))
        end)

        it("the switch's own frame (f=0) is stale: an old light opens nothing, a silence closes nothing", function()
            cast(2, REND, 10, 15)
            ctl.ViewerAura(ti, "target")
            poll(10.5) -- lit on mob A
            swap("Creature-2", 11)
            poll(11) -- f=0 (CDM-O; the switch's own t): the item still shows A's debuff
            assert.are.equal(I.UNDECIDED, P.Presence(REND, 2))
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 11)) -- no UP on mob B
            ctl.ViewerClear(ti) -- right from f=1
            poll(11.1)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 11.1))
            swap("Creature-1", 12)
            poll(12) -- f=0 back on A: the item is still silent (not re-lit yet)
            assert.are.equal(25, est("target", fs.SPENDER_C, 12)) -- no DOWN
            poll(12.1)
            assert.are.equal(25, est("target", fs.SPENDER_C, 12.1)) -- reset at the switch: no DOWN after it either
            ctl.ViewerAura(ti, "target") -- A's debuff lit again
            poll(12.2)
            ctl.ViewerClear(ti)
            poll(12.8)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 12.8)) -- control: lit after the switch, then silent
        end)

        it(
            "an item seen only for the player, held for the target while hidden, then silent keeps our debuff (F1)",
            function()
                cast(2, REND, 10, 15)
                ctl.ViewerAura(ti, "player")
                poll(10.5) -- seen holding for the player only
                ctl.viewer.shown.BuffIconCooldownViewer = false
                ctl.ViewerAura(ti, "target")
                poll(11) -- hidden: stale for the target, no sSeen write
                ctl.viewer.shown.BuffIconCooldownViewer = nil
                ctl.ViewerClear(ti)
                poll(11.5)
                poll(12)
                assert.are.equal(25, est("target", fs.SPENDER_C, 12))
                ctl.ViewerAura(ti, "target")
                poll(12.5)
                ctl.ViewerClear(ti)
                poll(13)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 13)) -- control: lit for the target, then silent
            end
        )

        it("a false target UP (a stale light) is bounded and taken down at the next silent sweep (L288)", function()
            ctl.ViewerAura(ti, "target")
            poll(10.5)
            assert.are.equal(25.5, est("target", fs.SPENDER_C, 10.5)) -- from the light: never math.huge
            ctl.ViewerClear(ti)
            poll(10.7)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 10.7))
        end)

        it("a target switch starts the fact over: mob B opens from its own light, not mob A's (review I1)", function()
            cast(2, REND, 10, 15)
            ctl.ViewerAura(ti, "target")
            poll(10.2)
            for t = 10.5, 19.5, 0.5 do
                poll(t)
            end
            swap("Creature-2", 20)
            ctl.ViewerAura(ti, "target") -- mob B carries our debuff too (an AoE): lit from the next frame
            poll(20.2) -- the first drain after the switch lands past its frame (no UNKNOWN sweep)
            poll(20.5)
            assert.are.equal(35.2, est("target", fs.SPENDER_C, 20.5)) -- from B's light at 20.2, not A's at 10.2
        end)

        it(
            "L299: the drain in the switch's frame is stale; the next frame's drain opens mob B from its light",
            function()
                cast(2, REND, 10, 15)
                ctl.ViewerAura(ti, "target")
                for t = 10.5, 19.5, 0.5 do
                    poll(t)
                end
                swap("Creature-2", 20)
                poll(20) -- f=0: the item still shows A's light; the fold takes the switch
                assert.are.equal(I.UNDECIDED, P.Presence(REND, 2))
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 20)) -- nothing on mob B
                poll(20.006) -- f=1 (CDM-O: ~6 ms): mob B carries our debuff too, the item shows it
                assert.are.equal(I.UP, P.Presence(REND, 2))
                assert.are.equal(35.006, est("target", fs.SPENDER_C, 20.006)) -- from B's first trusted light
            end
        )

        it(
            "the switch's drain applies nothing on the target: mob A's record never decides for mob B (review m3)",
            function()
                do -- the model's own expiry stands (L310)
                    local rule, held = "C", 25
                    ctl.guid.target = "Creature-1"
                    start(fs.def(fs.new(9)))
                    cast(2, REND, 10, 15) -- mob A's record expires at 25
                    ctl.ViewerAura(ti, "target")
                    for t = 10.5, 24.5, 0.5 do
                        poll(t)
                    end
                    assert.are.equal(held, est("target", fs.SPENDER_C, 24.5), rule)
                    swap("Creature-2", 25)
                    ctl.ViewerAura(ti, "target") -- mob B carries our debuff too: lit from the next frame
                    poll(25.1) -- the switch's drain: its polls run before the fold takes the switch (A's record near lapse)
                    poll(25.3)
                    assert.are.equal(40.1, est("target", fs.SPENDER_C, 25.3), rule) -- opened on B from B's light
                    ctl.ViewerClear(ti)
                    poll(25.6)
                    assert.is_nil(VS.Aura("target", fs.SPENDER_C, 25.6), rule) -- a CDM UP opened it on B: ours, so its NONE closes
                end
            end
        )

        -- Lane A (the swap guard): under Map every target's GUID is secret, so every swap names slot 0 and the m3
        -- guard (slot numbers) never saw a swap pending. The pending swap is a serial now.
        local function near(want, got, label)
            assert.is_true(got ~= nil and math.abs(got - want) < 1e-9, (label or "") .. " " .. tostring(got))
        end
        local function debounceWaits()
            return tonumber(VS.Snapshot():match("presence%-edge debounceWaits=(%d+)"))
        end

        it("Map: the switch's drain applies nothing on the target, B opens from its own light (lane A)", function()
            ctl.guid.target = fake.SECRET
            start(fs.def(fs.new(9)))
            cast(2, REND, 10, 15) -- mob A's record expires at 25
            ctl.ViewerAura(ti, "target")
            for t = 10.5, 12, 0.5 do
                poll(t)
            end
            assert.are.equal(25, est("target", fs.SPENDER_C, 12))
            swap(fake.SECRET, 13) -- mob B carries our debuff too: the item stays lit
            poll(13.1) -- the first drain past the switch's frame: its polls run before the fold
            poll(13.3)
            assert.is_true(I.curSlot > 0) -- the Map premise: an ID's slot, no identity to compare
            near(28.1, est("target", fs.SPENDER_C, 13.3), "B opened from its own light")
            for t = 13.5, 16.5, 0.5 do
                poll(t)
                near(28.1, est("target", fs.SPENDER_C, t), t)
            end
            assert.are.equal(0, debounceWaits()) -- no Fix B: the debounce memory never held A's record for B
            swap(fake.SECRET, 17) -- back to A, B's record up, no drain in the switch's frame
            poll(17.1)
            poll(17.3)
            near(32.1, est("target", fs.SPENDER_C, 17.3), "A re-opened (no memory under Map: the seed)")
            for t = 17.5, 20, 0.5 do
                poll(t)
                near(32.1, est("target", fs.SPENDER_C, t), t)
            end
            assert.are.equal(0, debounceWaits())
        end)

        it("Map: a rebuild drops a logged swap before its fold; the target stays judgeable (lane A)", function()
            ctl.guid.target = fake.SECRET
            local def = fs.def(fs.new(9))
            start(def)
            swap(fake.SECRET, 11) -- logged, never folded: the rebuild clears the log
            ctl.Fire("PLAYER_REGEN_ENABLED") -- out of combat: an in-combat rebuild keeps the providers off (decision 89)
            I.Build(def, 11) -- logs its own swap (Sources/Target.lua's build hook)
            ctl.Fire("PLAYER_REGEN_DISABLED")
            ctl.Fire("UNIT_AURA", "player") -- both walks secret again
            ctl.Fire("UNIT_AURA", "target")
            ctl.ViewerAura(ti, "target")
            poll(11.1)
            poll(11.3)
            assert.is_not_nil(est("target", fs.SPENDER_C, 11.3)) -- a light opens the target's record
            ctl.ViewerClear(ti)
            poll(11.6)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 11.6)) -- and its NONE closes it
        end)

        -- The owner's rule (L310, decision 112 as amended; variant C, the default): trust the belief's duration. No
        -- extension before the model's expiry; past it, the CDM overrides only once its item stayed lit HOLD, then
        -- once, long (3600 s; -1 for a player aura with no numeric duration), closed by the observed down.
        it("C: a lit item at a correct expiry adds nothing: the record goes down at its own expiry (L310)", function()
            cast(2, REND, 10, 15)
            ctl.ViewerAura(ti, "target")
            for t = 10.5, 24.5, 0.5 do
                poll(t)
                assert.are.equal(25, est("target", fs.SPENDER_C, t), t)
            end
            poll(24.9)
            assert.are.equal(25, est("target", fs.SPENDER_C, 24.9))
            poll(25.1) -- the item still lit a poll past the end (its latency)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 25.1))
            ctl.ViewerClear(ti)
            for t = 25.3, 27.3, 0.5 do
                poll(t)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, t), t)
            end
        end)

        it("C: lit HOLD past the model's expiry, the CDM re-establishes it once, long; its NONE closes it", function()
            cast(2, REND, 10, 15)
            ctl.ViewerAura(ti, "target")
            for t = 10.5, 24.5, 0.5 do
                poll(t)
            end
            for _, t in ipairs({ 25, 25.2, 25.3 }) do
                poll(t)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, t), t) -- the debounce: down for up to HOLD (0.35 s)
            end
            poll(25.4)
            local long = est("target", fs.SPENDER_C, 25.4)
            assert.is_true(math.abs(long - 3625.4) < 1e-9, long) -- finite: inf - inf is NaN
            for t = 26.6, 30.2, 0.4 do
                poll(t)
                assert.are.equal(long, est("target", fs.SPENDER_C, t), t) -- written once, no renewal
            end
            ctl.ViewerClear(ti)
            poll(30.6)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 30.6)) -- the observed down closes it (a CDM UP's: ours)
        end)

        -- review S1 (kept by the controller's ruling): a dark poll past the model's expiry is the CDM's fact that the
        -- aura is gone; the next light restarts nothing, it is a new application and opens at once. Not red under A (A
        -- also opens a new light at once); red-first against C without the dark reset (the first green run of this
        -- lane, before Sources/Auras.lua reset lastE on a non-UP poll past the expiry: est nil at 25.8, the light
        -- waited HOLD as if the old application still ran).
        it("C: an item dark past the model's expiry, then lit again: a new application, opened at once", function()
            cast(2, REND, 10, 15)
            ctl.ViewerAura(ti, "target")
            for t = 10.5, 24.5, 0.5 do
                poll(t)
            end
            poll(25.2)
            ctl.ViewerClear(ti)
            poll(25.6) -- dark: the aura ended
            ctl.ViewerAura(ti, "target") -- lit again: a new application (someone's), the model has none
            poll(25.8)
            assert.is_true(math.abs(est("target", fs.SPENDER_C, 25.8) - 40.8) < 1e-9) -- opened at once from its light
        end)

        -- A close and a CDM open of one record staged in one drain (the harness's Retribution live-auras trace at 87.6):
        -- the close folds first, so the open writes a new application at its own t. It is ours (the CDM opened it): its
        -- NONE closes it (rule 1). Red before the fix: ours named the closed application's applied time (10), so the
        -- record stood its whole registered duration.
        it("a close then a CDM open in one drain: a new application, ours, closed by its NONE", function()
            cast(1, SHOUT, 10, 10) -- ours, applied 10, the model's expiry 20; the item never lit (UNKNOWN)
            for t = 10.5, 19.5, 0.5 do
                poll(t)
            end
            ctl.now = 20
            S.Direct(Obs.Read, 20, SHOUT, 0, I.ReadOf.Aura) -- a down logged first in the drain
            ctl.ViewerAura(pi, "player") -- a lone light at the model's expiry: poll 15 opens the record
            poll(20)
            local rec, _, applied = VS.Aura("player", fs.SPENDER_A, 20)
            assert.are.same({ 140, 20 }, { rec and rec.est, applied })
            ctl.ViewerClear(pi)
            poll(20.5)
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 20.5))
        end)

        -- The same claim for an out-of-combat walk read of ours on an `icd` aura, whose fold writes an applied time the
        -- stage could not know: a first-walk sighting (one ICD back) and a re-application while up (the read's t). The
        -- next fight's NONE closes it (rule 1). Red before the fix: ours named the stage's guess, so it stood.
        for _, c in ipairs({ { "a first-walk sighting", false, 1 }, { "a re-application while up", true, 14 } }) do
            it("a walk read of ours on an icd aura (" .. c[1] .. "): ours, closed by the next fight's NONE", function()
                local def = fs.def(fs.new(9))
                def.auras[SHOUT].icd = 10
                start(def)
                ctl.now = 11
                ctl.Fire("PLAYER_REGEN_ENABLED")
                local mine = { spellId = fs.SPENDER_A, expirationTime = 30, applications = 0, sourceUnit = "player" }
                if c[2] then -- a clean walk with nothing up, then a gain the walks saw at 12
                    ctl.auras.player.HELPFUL[1] = nil
                    ctl.Fire("UNIT_AURA", "player")
                    poll(11)
                    ctl.now = 12
                    ctl.auras.player.HELPFUL[1] = mine
                    ctl.Fire("UNIT_AURA", "player")
                    poll(12)
                    ctl.now = 14
                    mine.expirationTime = 50 -- a re-proc: a later expiry
                end
                ctl.auras.player.HELPFUL[1] = mine
                ctl.Fire("UNIT_AURA", "player")
                poll(ctl.now)
                assert.are.equal(c[3], select(3, VS.Aura("player", fs.SPENDER_A, ctl.now)))
                ctl.now = 15
                ctl.Fire("PLAYER_REGEN_DISABLED")
                ctl.auras.player.HELPFUL[1] = fake.SECRET
                ctl.Fire("UNIT_AURA", "player")
                ctl.ViewerAura(pi, "player")
                poll(15)
                poll(15.5)
                ctl.ViewerClear(pi)
                poll(16)
                assert.is_nil(VS.Aura("player", fs.SPENDER_A, 16))
            end)
        end

        it("C: a CDM UP with no model record opens at once; no numeric duration: long on the target too", function()
            local def = fs.def(fs.new(9))
            def.auras[SHOUT] = { key = "spender_a", id = fs.SPENDER_A }
            def.auras[REND] = { key = "spender_c", id = fs.SPENDER_C }
            start(def)
            ctl.ViewerAura(ti, "target")
            ctl.ViewerAura(pi, "player")
            poll(10.5)
            assert.are.equal(3610.5, est("target", fs.SPENDER_C, 10.5)) -- not math.huge on the target
            assert.are.equal(math.huge, est("player", fs.SPENDER_A, 10.5)) -- a permanent player aura: as before
            poll(11)
            assert.are.equal(3610.5, est("target", fs.SPENDER_C, 11)) -- no re-stage
            ctl.ViewerClear(pi)
            ctl.ViewerClear(ti)
            poll(11.5)
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 11.5))
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 11.5))
        end)

        it(
            "C: a long record whose CDM stops answering (UNKNOWN, every viewer hidden) is clamped to HOLD once",
            function()
                local def = fs.def(fs.new(9))
                def.auras[SHOUT] = { key = "spender_a", id = fs.SPENDER_A }
                def.auras[REND] = { key = "spender_c", id = fs.SPENDER_C }
                start(def)
                ctl.ViewerAura(ti, "target")
                ctl.ViewerAura(pi, "player")
                poll(10.5)
                ctl.ViewerRelease(ti) -- the target's evidence goes away: UNKNOWN
                poll(11)
                assert.are.equal(I.UNDECIDED, P.Presence(REND, 2))
                assert.are.equal(11.35, est("target", fs.SPENDER_C, 11)) -- one HOLD (0.35 s) write
                poll(11.2)
                assert.are.equal(11.35, est("target", fs.SPENDER_C, 11.2)) -- once
                poll(11.4)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 11.4))
                ctl.viewer.parentShown = false -- every viewer hidden: covered 0
                poll(12.5)
                assert.are.equal(12.85, est("player", fs.SPENDER_A, 12.5)) -- the player's -1 record too
                poll(12.9)
                assert.is_nil(VS.Aura("player", fs.SPENDER_A, 12.9))
            end
        )

        -- fix round 1 I2: the clamp wrote a new expiry but left the debounce counting from the LONG one (an hour), so a
        -- record clamped by one flap sweep and lit again past its clamped expiry stayed down while the item stayed lit
        it("C: a flap clamps a long record; lit again past the clamped expiry, it re-establishes", function()
            local def = fs.def(fs.new(9))
            def.auras[SHOUT] = { key = "spender_a", id = fs.SPENDER_A }
            def.auras[REND] = { key = "spender_c", id = fs.SPENDER_C }
            start(def)
            ctl.ViewerAura(ti, "target")
            ctl.ViewerAura(pi, "player") -- another item lit throughout: the per-thing clamp (covered > 0)
            poll(10.5)
            poll(11)
            ctl.ViewerRemove("BuffIconCooldownViewer", ti) -- one flap sweep (F13): UNKNOWN
            poll(11.5)
            assert.are.equal(11.85, est("target", fs.SPENDER_C, 11.5)) -- clamped to HOLD
            local t2 = ctl.ViewerAcquire("BuffIconCooldownViewer", 502)
            ctl.ViewerAura(t2, "target") -- lit again, the next sweep 0.5 s later
            for t = 12, 13.5, 0.5 do
                poll(t)
            end
            assert.is_not_nil(VS.Aura("target", fs.SPENDER_C, 13.5))
        end)

        it(
            "C: a target switch clamps mob A's long record before it is remembered (Count.WithAura, swap back)",
            function()
                local def = fs.def(fs.new(9))
                def.auras[REND] = { key = "spender_c", id = fs.SPENDER_C }
                start(def)
                ctl.ViewerAura(ti, "target")
                poll(10.5)
                assert.are.equal(3610.5, est("target", fs.SPENDER_C, 10.5))
                swap("Creature-2", 11)
                ctl.ViewerClear(ti) -- mob B has none: dark from the next frame
                poll(11.1)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 11.1))
                assert.are.equal(1, VS.Count.WithAura(fs.SPENDER_C, 11.3)) -- mob A's, remembered for HOLD
                assert.are.equal(0, VS.Count.WithAura(fs.SPENDER_C, 11.4))
                swap("Creature-1", 13)
                poll(13.1)
                poll(13.5)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 13.5)) -- not restored for an hour
            end
        )

        -- F3 (cdm-task8-report.md): a CDM UP in the drain of our cast's write. Both orders: the poll's Read before the
        -- fold has the cast (the cast logged first folds first), and a light folded just before the cast (SAME_FRAME).
        it("F3: a CDM UP in our cast's drain never replaces the cast's expiry (a function duration)", function()
            local def = fs.def(fs.new(9))
            def.auras[REND] = {
                key = "spender_c",
                id = fs.SPENDER_C,
                duration = function() -- the pack's: no number here
                    return 18
                end,
            }
            start(def)
            ctl.ViewerAura(ti, "target")
            ctl.now = 10
            ctl.Tick(10)
            S.RunPolls(10) -- the record is down: the CDM UP stages
            cast(2, REND, 10, 18) -- the cast's write, logged before the poll's Read, folds first
            I.Fold(10, false)
            I.Settle(10)
            for t = 10, 13.6, 0.2 do
                if t > 10 then
                    poll(t)
                end
                assert.are.equal(28, est("target", fs.SPENDER_C, t), t)
            end
            -- the other order: the light folds first, our cast's write lands 0.02 s later (inside SAME_FRAME)
            ctl.guid.target = "Creature-1"
            start(def)
            ctl.ViewerAura(ti, "target")
            poll(20)
            cast(2, REND, 20.02, 18)
            for t = 20.2, 23.6, 0.2 do
                poll(t)
                assert.is_true(math.abs(est("target", fs.SPENDER_C, t) - 38.02) < 1e-9, t)
            end
        end)

        it("F3 control: a numeric duration's cast keeps its own expiry, not the light's t0 (+0.1 s before)", function()
            ctl.ViewerAura(ti, "target")
            ctl.now = 10.1
            ctl.Tick(10.1)
            S.RunPolls(10.1) -- the light stages from fact.t
            cast(2, REND, 10, 15) -- our cast's write at 10 folds first
            I.Fold(10.1, false)
            I.Settle(10.1)
            assert.are.equal(25, est("target", fs.SPENDER_C, 10.1))
        end)

        it(
            "C: an icd aura re-established after its expiry is a new application (its ICD restarts: L310 limit)",
            function()
                local def = fs.def(fs.new(9))
                def.auras[SHOUT] = { key = "spender_a", id = fs.SPENDER_A, duration = 3, icd = 10 }
                start(def)
                -- a clean walk first, as at login (firstWalk set; else the fold's first-walk sentinel moves applied)
                ctl.auras.player.HELPFUL[1] = nil
                ctl.Fire("UNIT_AURA", "player")
                ctl.auras.player.HELPFUL[1] = fake.SECRET
                ctl.Fire("UNIT_AURA", "player")
                cast(1, SHOUT, 10, 3)
                ctl.ViewerAura(pi, "player")
                for t = 10.2, 12.9, 0.2 do
                    poll(t)
                    assert.are.equal(10, select(3, VS.Aura("player", fs.SPENDER_A, t)), t)
                end
                poll(13.2)
                assert.is_nil(VS.Aura("player", fs.SPENDER_A, 13.2)) -- down at its 3 s, lit: the debounce
                poll(14.2)
                local rec, _, applied = VS.Aura("player", fs.SPENDER_A, 14.2)
                assert.is_true(math.abs(rec.est - 3614.2) < 1e-9, rec.est)
                assert.is_true(math.abs(applied - 14.2) < 1e-9, applied) -- a limit, pinned: the ICD restarts here
                ctl.ViewerClear(pi) -- (the 4b step cap kept 10)
                poll(14.6)
                assert.is_nil(VS.Aura("player", fs.SPENDER_A, 14.6)) -- a CDM re-establish is ours: its NONE closes it
            end
        )

        it("C: a re-establish carries the model's last stacks (rule 3), not one", function()
            I.AuraModel(2, REND, 10, 25, 3, 10, Obs.CastSuccess, true) -- our 3-stack debuff, expires 25
            I.AuraOurs(2, REND)
            ctl.ViewerAura(ti, "target")
            for t = 10.5, 24.5, 0.5 do
                poll(t)
            end
            poll(25.2)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 25.2)) -- the debounce
            poll(26.2)
            local rec, stacks = VS.Aura("target", fs.SPENDER_C, 26.2)
            assert.is_truthy(rec)
            assert.are.equal(3, stacks)
        end)

        it("in combat, a walk with nil at index 1 does not suppress the facts (I7)", function()
            ctl.auras.player.HELPFUL[1] = nil
            ctl.Fire("UNIT_AURA", "player") -- in combat a nil first entry reads as a complete walk (F1)
            ctl.ViewerAura(pi, "player")
            poll(10.5)
            assert.are.equal(130.5, est("player", fs.SPENDER_A, 10.5)) -- t0 + the registered 120 s
        end)

        it("C1: a partner's copy read out of combat is not ours: its NONE closes nothing; ours does", function()
            cast(1, SHOUT, 10, 120)
            ctl.ViewerAura(pi, "player")
            poll(10.5)
            poll(11)
            ctl.now = 12
            ctl.Fire("PLAYER_REGEN_ENABLED")
            ctl.auras.player.HELPFUL[1] =
                { spellId = fs.SPENDER_A, expirationTime = 200, applications = 0, sourceUnit = "party1" }
            ctl.Fire("UNIT_AURA", "player") -- a partner's copy overwrote ours
            poll(12)
            ctl.ViewerClear(pi)
            poll(12.5)
            ctl.now = 13
            ctl.Fire("PLAYER_REGEN_DISABLED")
            ctl.auras.player.HELPFUL[1] = fake.SECRET
            ctl.Fire("UNIT_AURA", "player")
            for t = 13, 15, 0.5 do
                poll(t)
                assert.are.equal(200, est("player", fs.SPENDER_A, t))
            end
            assert.are.equal(I.DOWN, P.Presence(SHOUT, 1)) -- the NONE is there; not ours, so no close
            cast(1, SHOUT, 16, 120)
            ctl.ViewerAura(pi, "player")
            poll(16.5)
            poll(17)
            ctl.ViewerClear(pi)
            poll(17.5)
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 17.5)) -- control: our cast, lit, then it ends
        end)

        it("C1: a CDM UP opens ours; an out-of-combat walk read sets ours by its source", function()
            ctl.ViewerAura(pi, "player")
            poll(10.5)
            assert.is_true(I.auraOurs[SHOUT] ~= 0)
            ctl.ViewerClear(pi)
            poll(11)
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 11)) -- opened by the CDM: its NONE closes
            ctl.now = 12
            ctl.Fire("PLAYER_REGEN_ENABLED")
            for i, c in ipairs({ { "player", true }, { "party1", false }, { "pet", true }, { fake.SECRET, false } }) do
                ctl.auras.player.HELPFUL[1] =
                    { spellId = fs.SPENDER_A, expirationTime = 200, applications = 0, sourceUnit = c[1] }
                ctl.Fire("UNIT_AURA", "player")
                assert.are.equal(c[2], I.auraOurs[SHOUT] ~= 0, "case " .. i)
            end
            local function entry(src)
                return { spellId = fs.SPENDER_A, expirationTime = 200, applications = 0, sourceUnit = src }
            end
            ctl.auras.player.HELPFUL[1], ctl.auras.player.HELPFUL[2] = entry("player"), entry("party1")
            ctl.Fire("UNIT_AURA", "player")
            assert.is_true(I.auraOurs[SHOUT] ~= 0) -- ours and a partner's copy in one walk: ours
            ctl.auras.player.HELPFUL[1], ctl.auras.player.HELPFUL[2] = entry("party1"), entry("player")
            ctl.Fire("UNIT_AURA", "player")
            assert.is_true(I.auraOurs[SHOUT] ~= 0)
        end)

        it("CDM-P: a partner's copy of our debuff lights nothing, and our item never closes it", function()
            cast(2, REND, 10, 15)
            ctl.ViewerAuraBySpell("target", fs.SPENDER_C, true, "player")
            poll(10.5)
            poll(11)
            ctl.now = 12
            ctl.Fire("PLAYER_REGEN_ENABLED")
            ctl.ViewerAuraBySpell("target", fs.SPENDER_C, true, "party1") -- the partner's copy: lights nothing (F10)
            assert.are.equal(1, #ti.writes) -- only our own light so far
            ctl.ViewerAuraBySpell("target", fs.SPENDER_C, false, "player") -- it overwrote ours: our item goes silent
            ctl.auras.target.HARMFUL[1] =
                { spellId = fs.SPENDER_C, expirationTime = 40, applications = 0, sourceUnit = "party1" }
            ctl.Fire("UNIT_AURA", "target")
            poll(12)
            ctl.now = 13
            ctl.Fire("PLAYER_REGEN_DISABLED")
            ctl.auras.target.HARMFUL[1] = fake.SECRET
            ctl.Fire("UNIT_AURA", "target")
            for t = 13, 15, 0.5 do
                poll(t)
                assert.are.equal(40, est("target", fs.SPENDER_C, t)) -- no needless close, no recast loop
            end
            cast(2, REND, 16, 15)
            ctl.ViewerAuraBySpell("target", fs.SPENDER_C, true, "player")
            poll(16.5)
            poll(17)
            ctl.ViewerAuraBySpell("target", fs.SPENDER_C, false, "player")
            poll(17.5)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 17.5)) -- control: our own cast, lit, then it ends
        end)

        it("a target's ours does not follow us to another mob: mob B's partner copy is not closed", function()
            ctl.now = 10
            ctl.Fire("PLAYER_REGEN_ENABLED")
            swap("Creature-2", 10)
            ctl.auras.target.HARMFUL[1] =
                { spellId = fs.SPENDER_C, expirationTime = 60, applications = 0, sourceUnit = "party1" }
            ctl.Fire("UNIT_AURA", "target") -- mob B: a partner's copy, not ours
            poll(10.2)
            swap("Creature-1", 10.5)
            ctl.auras.target.HARMFUL[1] = nil
            ctl.Fire("UNIT_AURA", "target")
            poll(10.7)
            ctl.now = 12
            ctl.Fire("PLAYER_REGEN_DISABLED")
            ctl.auras.target.HARMFUL[1] = fake.SECRET
            cast(2, REND, 12, 15) -- ours on mob A
            ctl.ViewerAura(ti, "target")
            poll(12.5)
            poll(13)
            swap("Creature-2", 14)
            ctl.ViewerClear(ti)
            poll(14.1)
            assert.are.equal(60, est("target", fs.SPENDER_C, 14.1))
            ctl.ViewerAura(ti, "target") -- the item shows a copy on B for a while
            poll(14.2)
            poll(14.8)
            ctl.ViewerClear(ti)
            for t = 15, 16, 0.5 do
                poll(t)
                assert.are.equal(60, est("target", fs.SPENDER_C, t)) -- A's cast does not make B's record ours
            end
            cast(2, REND, 17, 15) -- ours on B now
            ctl.ViewerAura(ti, "target")
            poll(17.5)
            poll(18)
            ctl.ViewerClear(ti)
            poll(18.5)
            assert.is_nil(VS.Aura("target", fs.SPENDER_C, 18.5)) -- control
        end)

        describe("the verdict (cdm-verdict §2.3-§2.7)", function()
            local function kT()
                return I.AURA_UNIT + REND
            end
            -- The target item proven on mob A by a CDM light that its own silence then closes (rule 1): dark since 10.5.
            local function prove()
                ctl.ViewerAura(ti, "target")
                poll(10.2)
                ctl.ViewerClear(ti)
                poll(10.5)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 10.5))
                assert.is_true(I.PRESENCE.viewer.proven[502])
            end

            it(
                "a miss from dark: our cast's record closes at the first poll >= cast + W with pdark, not before",
                function()
                    prove()
                    cast(2, REND, 11, 15) -- dodged: the item never lights
                    for _, t in ipairs({ 11.1, 11.2, 11.4, 11.49 }) do
                        poll(t)
                        assert.are.equal(26, est("target", fs.SPENDER_C, t), t)
                    end
                    assert.is_true(P.fact.pdark[kT()])
                    assert.are.equal(0, P.covered) -- dark is never live: the verdict runs with no live slot
                    poll(11.5)
                    assert.is_nil(VS.Aura("target", fs.SPENDER_C, 11.5))
                    assert.are.same({ 1, 11.5 }, { I.auraVerdict.n[kT()], I.auraVerdict.at[kT()] })
                    assert.are.same({ 1, 0 }, { I.presenceVerdict[kT()], I.presenceStrike[kT()] }) -- the harness's names
                    local snap = VS.Snapshot()
                    assert.is_truthy(
                        snap:find(
                            "presence-verdict spender_c unit=target W=0.50 verdicts=1 strikes=0 pdark=true darkSlots=1",
                            1,
                            true
                        ),
                        snap
                    )
                    assert.is_truthy(snap:find("presence-proof mappedNeverLit=spender_a", 1, true), snap)
                    local builds = I.PRESENCE.viewer.builds -- per session (review S2)
                    assert.is_true(builds >= 1)
                    assert.is_truthy(
                        snap:find("presence-proof repoints=0 struck=0 suspended=0 builds=" .. builds, 1, true),
                        snap
                    )
                end
            )

            -- Owner ruling O1 (a), L1770: W0 0.5 s. The worst fresh light measured is 323 ms (1 of about 250).
            it("O1: a light 0.4 s after our cast gets no verdict at all", function()
                prove()
                cast(2, REND, 11, 15)
                poll(11.2)
                poll(11.36)
                ctl.ViewerAura(ti, "target") -- the late light
                poll(11.4)
                poll(11.6)
                assert.are.same({ 26, 0, 0, 0 }, {
                    est("target", fs.SPENDER_C, 11.6),
                    I.auraVerdict.n[kT()],
                    I.auraVerdict.strikes[kT()],
                    I.PRESENCE.viewer.strikes[502],
                })
            end)

            -- Item 2 (L1764, cdm-facts): the verdict is judged only in a drain, and a drain runs only in a Hekili
            -- update, so with no update at the deadline the close waited for the next one (live: the next cast's).
            -- The OnUpdate lane forces one cycle at the deadline through onEdge's own path (UNIT_AURA on the token).
            describe("the deadline wake (item 2)", function()
                local seen, f
                before_each(function()
                    seen = 0
                    f = I.Events.CreateFrame("Frame")
                    f:SetScript("OnEvent", function(_, _, unit)
                        if unit == "target" then
                            seen = seen + 1
                        end
                    end)
                    f:RegisterUnitEvent("UNIT_AURA", "target")
                end)
                after_each(function()
                    f:UnregisterAllEvents()
                end)

                it("a missed cast's deadline delivers UNIT_AURA once, at cast + W, with no drain between", function()
                    prove()
                    cast(2, REND, 11, 15) -- dodged: the item never lights
                    poll(11.2)
                    seen = 0
                    for _, t in ipairs({ 11.3, 11.4, 11.49 }) do
                        ctl.Tick(t)
                    end
                    assert.are.equal(0, seen)
                    ctl.Tick(11 + I.auraVerdict.W[kT()]) -- cast + W (0.5 s)
                    assert.are.equal(1, seen) -- the core forces a cycle: its drain judges the record
                    ctl.Tick(11.7)
                    assert.are.equal(1, seen) -- once
                    poll(11.5)
                    assert.is_nil(VS.Aura("target", fs.SPENDER_C, 11.5))
                end)

                it("no wake for a cast whose item lit, or with no proven dark item", function()
                    prove()
                    cast(2, REND, 11, 15)
                    ctl.ViewerAura(ti, "target")
                    poll(11.1) -- it landed: the light answers
                    seen = 0
                    for t = 11.2, 13, 0.1 do
                        ctl.Tick(t)
                    end
                    assert.are.equal(0, seen)
                    ctl.ViewerClear(ti)
                    poll(13.1)
                    I.auras.exp0[2][REND] = 0 -- (the model closed it) a fresh cast, its item unproven below
                    I.PRESENCE.viewer.proven[502] = nil
                    poll(13.2)
                    cast(2, REND, 14, 15)
                    seen = 0
                    for t = 14.1, 16, 0.1 do
                        ctl.Tick(t)
                    end
                    assert.are.equal(0, seen)
                end)

                -- fix round 1 M4: a forced update out of combat, or for a record nothing may judge, costs a full core
                -- aura rescan for nothing; tested at the fire, so an opener cast just before the combat flag keeps it
                it("no wake out of combat; an opener cast before the combat flag still gets its wake", function()
                    prove()
                    ctl.now = 10.8
                    ctl.Fire("PLAYER_REGEN_ENABLED")
                    cast(2, REND, 11, 15)
                    seen = 0
                    for t = 11.1, 12, 0.1 do
                        ctl.Tick(t)
                    end
                    assert.are.equal(0, seen)
                    I.auras.exp0[2][REND] = 0 -- (the model closed it) the next cast is a fresh application
                    cast(2, REND, 13, 15) -- the opener, out of combat
                    ctl.now = 13.1
                    ctl.Fire("PLAYER_REGEN_DISABLED") -- the pull
                    seen = 0
                    for t = 13.2, 14, 0.1 do
                        ctl.Tick(t)
                    end
                    assert.are.equal(1, seen)
                end)

                it("no wake while a target swap waits to fold (nothing on the target is judgeable)", function()
                    prove()
                    cast(2, REND, 11, 15)
                    I.targetSwapN = I.curSwapN + 1 -- a swap staged, not yet folded (review m3)
                    seen = 0
                    for t = 11.1, 12, 0.1 do
                        ctl.Tick(t)
                    end
                    I.targetSwapN = I.curSwapN
                    assert.are.equal(0, seen)
                end)

                -- Refactor Pr-3 (lane R12): the wake reads the verdict's own deadline. A dark watch that starts again
                -- after our cast (a viewer shown again) moves that deadline; before the lane the wake fired at
                -- cast + W, the verdict declined (W counts from the watch) and nothing armed it again.
                it("a dark watch restarted after the cast: the wake moves to W after the watch, once each", function()
                    prove()
                    cast(2, REND, 11, 15) -- armed at 11.5
                    poll(11.2)
                    ctl.viewer.shown.BuffIconCooldownViewer = false
                    poll(11.3)
                    ctl.viewer.shown.BuffIconCooldownViewer = nil
                    poll(11.4) -- dark since 11.4: the verdict's deadline is 11.9
                    assert.are.equal(11.4, P.fact.pdarkT[kT()])
                    seen = 0
                    for _, t in ipairs({ 11.5, 11.6, 11.89 }) do
                        ctl.Tick(t)
                    end
                    assert.are.equal(0, seen) -- not at cast + W: the verdict could not close then
                    ctl.Tick(11.9)
                    assert.are.equal(1, seen)
                    ctl.Tick(12.5)
                    assert.are.equal(1, seen)
                    poll(11.9)
                    assert.is_nil(VS.Aura("target", fs.SPENDER_C, 11.9))
                end)

                it("a watch restart seen only after the wake fired: one more wake, W after the watch", function()
                    prove()
                    cast(2, REND, 11, 15)
                    poll(11.2)
                    ctl.viewer.shown.BuffIconCooldownViewer = false
                    poll(11.3)
                    seen = 0
                    ctl.Tick(11.5) -- the restart is not seen yet: the wake fires at cast + W
                    assert.are.equal(1, seen)
                    ctl.viewer.shown.BuffIconCooldownViewer = nil
                    poll(11.6) -- its drain: dark since 11.6, the verdict declines and arms the wake again
                    assert.are.equal(26, est("target", fs.SPENDER_C, 11.6))
                    ctl.Tick(12.0)
                    assert.are.equal(1, seen)
                    ctl.Tick(12.1)
                    assert.are.equal(2, seen)
                    poll(12.1)
                    assert.is_nil(VS.Aura("target", fs.SPENDER_C, 12.1))
                end)

                it("an item dark only after the cast (the viewer hidden at the write) gets its wake then", function()
                    prove()
                    ctl.viewer.shown.BuffIconCooldownViewer = false
                    poll(10.8)
                    assert.is_false(P.fact.pdark[kT()] == true)
                    cast(2, REND, 11, 15) -- no proven dark at the write: not armed
                    ctl.viewer.shown.BuffIconCooldownViewer = nil
                    seen = 0
                    ctl.Tick(11.5)
                    assert.are.equal(0, seen)
                    poll(11.6) -- dark since 11.6: armed at 12.1
                    ctl.Tick(12.05)
                    assert.are.equal(0, seen)
                    ctl.Tick(12.1)
                    assert.are.equal(1, seen)
                end)

                -- A regression pin: green before lane R12 too (base never re-armed); it goes red if a verdict declined
                -- for anything but time arms the wake (a mutant re-arming on verdictOff: 42 wakes, R12 review m5)
                it("a verdict declined for anything but time arms nothing: no repeated wake", function()
                    prove()
                    cast(2, REND, 11, 15)
                    poll(11.2)
                    ctl.viewer.shown.BuffIconCooldownViewer = false
                    poll(11.3)
                    ctl.viewer.shown.BuffIconCooldownViewer = nil
                    poll(11.4) -- armed at 11.9
                    local was = I.verdictOff
                    I.verdictOff = true -- the verdict declines before its deadline is read
                    seen = 0
                    for t = 11.5, 14, 0.05 do
                        ctl.Tick(t)
                        poll(t)
                    end
                    I.verdictOff = was
                    assert.are.same({ 1, 0 }, { seen, I.auraVerdict.n[kT()] }) -- the wake armed before, once
                end)

                -- Owner ruling L1827 (refactor plan Q10, inside L1771's approval): the deadline wake is gated to the
                -- target token. A player record waiting on a verdict, armed at the write or by the verdict (an item
                -- dark only after the cast), forces no UNIT_AURA on "player"; the target's still does.
                it(
                    "the wake is target-only: no UNIT_AURA on player for a player record waiting on a verdict",
                    function()
                        local pseen, pf = 0, I.Events.CreateFrame("Frame")
                        pf:SetScript("OnEvent", function(_, _, unit)
                            if unit == "player" then
                                pseen = pseen + 1
                            end
                        end)
                        pf:RegisterUnitEvent("UNIT_AURA", "player")
                        prove()
                        ctl.ViewerAura(pi, "player") -- the player item proven the same way: lit, then its silence
                        poll(10.6)
                        ctl.ViewerClear(pi)
                        poll(10.9)
                        assert.is_true(P.fact.pdark[SHOUT]) -- proven dark at the write: the arm's path
                        cast(1, SHOUT, 11, 15)
                        cast(2, REND, 11, 15)
                        seen, pseen = 0, 0
                        for t = 11.1, 12, 0.1 do
                            ctl.Tick(t)
                        end
                        assert.are.same({ 1, 0 }, { seen, pseen }) -- the target woke once, the player never
                        -- the verdict's re-arm: an item dark only after the cast
                        I.auras.exp0[1][SHOUT] = 0 -- (the model closed it) a fresh application
                        ctl.viewer.shown.BuffIconCooldownViewer = false
                        poll(12.5)
                        cast(1, SHOUT, 13, 15) -- no proven dark at the write
                        ctl.viewer.shown.BuffIconCooldownViewer = nil
                        poll(13.1) -- dark since 13.1: a verdict pending, its deadline ahead
                        assert.is_true(P.fact.pdark[SHOUT])
                        assert.are.equal(28, est("player", fs.SPENDER_A, 13.1)) -- still up: the verdict declined for time
                        pseen = 0
                        for t = 13.2, 15, 0.1 do
                            ctl.Tick(t)
                        end
                        pf:UnregisterAllEvents()
                        assert.are.equal(0, pseen)
                    end
                )

                -- (R12 review m4) a new application our cast wrote with no proven dark clears the old one's deadline:
                -- a stale later one would block the verdict's earlier arm and the wake would fire at the stale time
                it("a recast with no proven dark drops the old application's deadline", function()
                    prove()
                    I.AuraModel(2, REND, 11, 26, 1, 11, Obs.CastSuccess, true)
                    I.AuraOurs(2, REND, 2) -- a long travel: W 2.5, armed at 13.5
                    I.auras.exp0[2][REND] = 0 -- (the model closed it) the recast is a fresh application
                    ctl.viewer.shown.BuffIconCooldownViewer = false
                    poll(11.5)
                    cast(2, REND, 12, 15) -- no travel (W0), no proven dark at the write
                    ctl.viewer.shown.BuffIconCooldownViewer = nil
                    poll(12.1) -- dark since 12.1: the verdict's deadline is 12.6
                    seen = 0
                    ctl.Tick(12.55)
                    assert.are.equal(0, seen)
                    ctl.Tick(12.6)
                    assert.are.equal(1, seen) -- at the real deadline, not the old 13.5
                end)

                it("allocates nothing arming and firing the wake", function()
                    local alloc = require("Game.State.helpers.alloc")
                    prove()
                    local t = 11
                    local bytes = alloc.bytes(function()
                        t = t + 2
                        cast(2, REND, t, 15)
                        ctl.Tick(t + 1.5) -- past the deadline: one delivery
                        I.auras.exp0[2][REND] = 0 -- the next cast is a fresh application
                    end, 300)
                    assert.are.equal(0, bytes)
                    assert.is_true(seen >= 300)
                end)
            end)

            it("review M1: an in-combat rebuild leaves no stale pdark: no leaf, no verdict", function()
                prove()
                cast(2, REND, 11, 15)
                poll(11.2)
                assert.is_true(P.fact.pdark[kT()])
                P.Deactivate(11.25) -- a build in combat (I.Build -> provide): the leaf goes, its activation waits
                P.Activate(api, 11.25, I.def, { viewer = true })
                assert.is_nil(P.Leaf())
                assert.is_false(P.fact.pdark[kT()])
                P.fact.pdark[kT()] = true -- even a stale one: the verdict needs the leaf
                for t = 11.8, 14, 0.2 do
                    poll(t)
                    assert.are.equal(26, est("target", fs.SPENDER_C, t), t)
                end
                assert.are.equal(0, I.auraVerdict.n[kT()])
            end)

            -- L1113: the item proven last session, its proof restored at this session's layout load (in combat here):
            -- the first missed cast closes as for a proof lit this session; "an item never lit" below is the control.
            it("a proof restored from the last session closes the session's first missed cast", function()
                api.HekiliCDMProof =
                    { v = 1, items = { [502] = { key = "spender_c", viewer = 3, unit = 2, silent = 0 } } }
                ctl.Callback("CooldownViewerSettings.OnPendingChanges", {}, false)
                ctl.Callback("CooldownViewerSettings.OnDataChanged")
                poll(10.5)
                assert.are.same({ true, 1 }, { I.PRESENCE.viewer.proven[502], I.PRESENCE.viewer.restored })
                assert.are.equal(I.UNDECIDED, P.Presence(REND, 2)) -- a restore is no light: no fact
                cast(2, REND, 11, 15) -- dodged: the item never lights
                for _, t in ipairs({ 11.1, 11.2, 11.4 }) do
                    poll(t)
                    assert.are.equal(26, est("target", fs.SPENDER_C, t), t)
                end
                poll(11.5)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 11.5))
                assert.are.same({ 1, 11.5 }, { I.auraVerdict.n[kT()], I.auraVerdict.at[kT()] })
            end)

            -- L2234 (owner 2026-12-12): a cast of a rank variant's own spell ID (I.AuraOurs's `rank`) is no verdict: the
            -- item may not follow that rank; the record runs to its modelled end. The next plain cast is judged again.
            it("a cast of a rank variant's own ID gets no verdict; the next plain cast does", function()
                prove()
                I.AuraModel(2, REND, 11, 26, 1, 11, Obs.CastSuccess, true)
                I.AuraOurs(2, REND, 0, true)
                for t = 11.5, 14, 0.5 do
                    poll(t)
                    assert.are.equal(26, est("target", fs.SPENDER_C, t), t)
                end
                assert.are.equal(0, I.auraVerdict.n[kT()])
                cast(2, REND, 15, 15)
                poll(15.5)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 15.5))
                assert.are.equal(1, I.auraVerdict.n[kT()])
            end)

            -- L2234 review finding 5: the skip is for a rank BELOW the known top only (Families/Now.lua aura()); a
            -- player whose top known rank is the rank variant's own ID (a low-level character) casts it as the plain
            -- spell and keeps the verdict. Through the `now`'s own write, cast_id from the logged success.
            local function dodgedRank1(top, unread)
                ctl.known[fs.SPENDER_C], ctl.known[fs.SPENDER_C_R2] = true, top == 2
                local def = fs.def(fs.new(9))
                for _, ab in ipairs(def.abilities) do
                    ab.now = ab.funcs and ab.funcs.now
                end
                def.rankIds = { fs.SPENDER_C } -- spender_c's rank 1 as a rank variant's own ID
                start(def)
                if unread then -- the spellbook not read yet (a start step that raised, Sources.lua): no rank known
                    for a in pairs(I.ab.known) do
                        I.ab.known[a] = false
                    end
                end
                prove()
                ctl.now = 11
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C) -- dodged: never lights
                for _, t in ipairs({ 11, 11.5, 12 }) do -- VS.Drain's order (Sources.lua)
                    ctl.now = t
                    ctl.Tick(t)
                    S.Flush()
                    S.RunPolls(t)
                    I.Fold(t)
                    I.Settle(t)
                end
                return { I.auraVerdict.n[kT()], est("target", fs.SPENDER_C, 12) }
            end
            it("a rank variant's own ID below the known top rank: no verdict", function()
                assert.are.same({ 0, 26 }, dodgedRank1(2))
            end)
            it("a rank variant's own ID at the known top rank: the verdict", function()
                assert.are.same({ 1 }, dodgedRank1(1)) -- judged, the record closed
            end)
            -- L2271 (hun-110 re-review R1-1): with the spellbook unread the top rank is unknown, so the rank's own cast
            -- keeps the skip (a higher known rank's item could close a landed record early)
            it("a rank variant's own ID while the spellbook is unread: no verdict", function()
                assert.are.same({ 0, 26 }, dodgedRank1(1, true))
            end)

            it("an item never lit (unproven) gives no verdict", function()
                cast(2, REND, 11, 15)
                for t = 11.5, 14, 0.5 do
                    poll(t)
                    assert.are.equal(26, est("target", fs.SPENDER_C, t), t)
                end
                assert.are.equal(0, I.auraVerdict.n[kT()])
            end)

            it("a lit item: no verdict; a refresh into the lit item: no verdict", function()
                prove()
                cast(2, REND, 11, 15)
                ctl.ViewerAura(ti, "target")
                for t = 11.1, 14, 0.3 do
                    poll(t)
                end
                assert.are.equal(26, est("target", fs.SPENDER_C, 14))
                cast(2, REND, 14.1, 15) -- refreshed while lit
                for t = 14.2, 17, 0.3 do
                    poll(t)
                end
                assert.are.equal(29.1, est("target", fs.SPENDER_C, 17))
                assert.are.equal(0, I.auraVerdict.n[kT()])
            end)

            -- W0 == TOL (L1770): max(W0, travel + TOL) is travel + TOL for any travel, never below W0 (conservative)
            it("W per travel: max(W0, travel + TOL)", function()
                prove()
                I.AuraModel(2, REND, 11, 26, 1, 11, Obs.CastSuccess, true)
                I.AuraOurs(2, REND, 1.5) -- a projectile: 1.5 s of travel
                assert.are.equal(2.0, I.auraVerdict.W[kT()])
                for _, t in ipairs({ 11.5, 12, 12.5, 12.95 }) do
                    poll(t)
                    assert.are.equal(26, est("target", fs.SPENDER_C, t), t)
                end
                poll(13)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 13))
                I.AuraOurs(2, REND, 0.2) -- short travel: still travel + TOL, wider than W0
                assert.are.equal(0.7, I.auraVerdict.W[kT()])
                I.AuraOurs(2, REND, 0) -- no travel: W0
                assert.are.equal(0.5, I.auraVerdict.W[kT()])
            end)

            it("a CDM opener and a walk read of ours get W0", function()
                I.AuraOurs(2, REND, 3)
                assert.are.equal(3.5, I.auraVerdict.W[kT()])
                ctl.ViewerAura(ti, "target") -- a CDM UP with no record opens it
                poll(10.2)
                assert.are.same({ 2, 0.5 }, { I.auraOurs[kT()], I.auraVerdict.W[kT()] })
                I.AuraOurs(1, SHOUT, 3)
                ctl.Fire("PLAYER_REGEN_ENABLED")
                ctl.auras.player.HELPFUL[1] =
                    { spellId = fs.SPENDER_A, expirationTime = 200, applications = 0, sourceUnit = "player" }
                ctl.Fire("UNIT_AURA", "player")
                assert.are.same({ 3, 0.5 }, { I.auraOurs[SHOUT], I.auraVerdict.W[SHOUT] })
            end)

            it("a record ours did not open (ours 0) is never judged", function()
                prove()
                I.AuraModel(2, REND, 11, 26, 1, 11, Obs.CastSuccess, true) -- no AuraOurs: a partner's
                for t = 11.5, 14, 0.5 do
                    poll(t)
                    assert.are.equal(26, est("target", fs.SPENDER_C, t), t)
                end
            end)

            it(
                "a swap inside W: no verdict on mob B; mob A's record closes W after monitoring resumed (review M2)",
                function()
                    prove()
                    cast(2, REND, 11, 15)
                    poll(11.2)
                    swap("Creature-2", 11.25)
                    for t = 11.3, 12.9, 0.2 do
                        poll(t)
                    end
                    assert.are.equal(0, I.auraVerdict.n[kT()]) -- B has no record of ours
                    swap("Creature-1", 13)
                    poll(13) -- the swap's frame: settling
                    poll(13.2) -- the first monitored dark sweep: dark since 13.2
                    assert.are.equal(13.2, P.fact.pdarkT[kT()])
                    for _, t in ipairs({ 13.3, 13.5, 13.65 }) do
                        poll(t)
                        assert.are.equal(26, est("target", fs.SPENDER_C, t), t) -- W counts from 13.2, not the cast
                    end
                    poll(13.7)
                    assert.is_nil(VS.Aura("target", fs.SPENDER_C, 13.7)) -- continuously dark for W: dark means dark
                    assert.are.equal(1, I.auraVerdict.n[kT()])
                end
            )

            it("a hidden viewer restarts the dark: the record closes W after it is shown again (review M2)", function()
                prove()
                cast(2, REND, 11, 15)
                poll(11.2)
                ctl.viewer.shown.BuffIconCooldownViewer = false
                poll(12)
                assert.are.equal(26, est("target", fs.SPENDER_C, 12))
                ctl.viewer.shown.BuffIconCooldownViewer = nil
                for _, t in ipairs({ 12.2, 12.4, 12.65 }) do -- dark since 12.2
                    poll(t)
                    assert.are.equal(26, est("target", fs.SPENDER_C, t), t)
                end
                poll(12.7)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 12.7))
            end)

            it(
                "F52-B (review M2): swapped back to a mob whose real dot re-lights late: no verdict, no strike;"
                    .. " a truly dark one closes W after the swap back",
                function()
                    prove()
                    cast(2, REND, 11, 15)
                    ctl.ViewerAura(ti, "target") -- landed, lit
                    poll(11.2)
                    poll(11.7)
                    ctl.ViewerClear(ti)
                    swap("Creature-2", 13)
                    poll(13)
                    poll(13.2)
                    poll(13.7)
                    swap("Creature-1", 14) -- back to A: its dot is really up, the item re-lights late
                    poll(14)
                    poll(14.02) -- dark since here: applied (11) and upAt (11.7) are old, the monitoring is not
                    poll(14.04)
                    assert.are.same({ 26, 0, true, 14.02 }, {
                        est("target", fs.SPENDER_C, 14.04),
                        I.auraVerdict.n[kT()],
                        P.fact.pdark[kT()],
                        P.fact.pdarkT[kT()],
                    })
                    ctl.ViewerAura(ti, "target")
                    poll(14.06)
                    poll(14.08)
                    poll(14.5)
                    assert.are.same({ 26, 0, 0, 0 }, {
                        est("target", fs.SPENDER_C, 14.5), -- the cast's own expiry, never re-opened from the light
                        I.auraVerdict.n[kT()],
                        I.auraVerdict.strikes[kT()],
                        I.PRESENCE.viewer.strikes[502],
                    })
                    ctl.ViewerClear(ti) -- A's dot is dispelled while we look at B
                    swap("Creature-2", 15)
                    poll(15)
                    swap("Creature-1", 16)
                    poll(16)
                    for _, t in ipairs({ 16.2, 16.4, 16.65 }) do -- dark since 16.2
                        poll(t)
                        assert.are.equal(26, est("target", fs.SPENDER_C, t), t)
                    end
                    poll(16.7)
                    assert.is_nil(VS.Aura("target", fs.SPENDER_C, 16.7))
                    assert.are.equal(1, I.auraVerdict.n[kT()])
                end
            )

            it("a light past LATE, within STRIKE_WIN of a verdict, is a strike; two strikes retire the item", function()
                prove()
                cast(2, REND, 11, 15)
                poll(11.5)
                poll(12)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 12)) -- the verdict
                ctl.ViewerAura(ti, "target") -- a light 1.2 s after the verdict: re-opens as a CDM open, one strike
                poll(12.7)
                assert.is_not_nil(VS.Aura("target", fs.SPENDER_C, 12.7))
                assert.are.equal(0, I.auraVerdict.strikes[kT()]) -- (review M2) judged at the next poll
                poll(12.9)
                assert.are.same({ 1, 1, 0 }, {
                    I.auraVerdict.strikes[kT()],
                    I.PRESENCE.viewer.strikes[502],
                    I.auraVerdict.at[kT()],
                })
                ctl.ViewerClear(ti)
                poll(13) -- rule 1 closes the CDM open
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 13))
                cast(2, REND, 15, 15)
                poll(15.5)
                poll(16)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 16)) -- the second verdict
                ctl.ViewerAura(ti, "target")
                poll(16.7)
                poll(16.9)
                assert.are.same({ 2, false, 1 }, {
                    I.auraVerdict.strikes[kT()],
                    I.PRESENCE.viewer.proven[502],
                    I.PRESENCE.viewer.struck,
                })
                ctl.ViewerClear(ti)
                poll(17)
                cast(2, REND, 19, 15) -- retired: belief-only
                for t = 19.5, 22, 0.5 do
                    poll(t)
                    assert.are.equal(34, est("target", fs.SPENDER_C, t), t)
                end
                assert.are.equal(2, I.auraVerdict.n[kT()])
            end)

            -- L1781 M-b: a light within LATE of a verdict (a lag spike, or an aura whose light comes late after every
            -- cast) re-opens the record and takes any refund back with no strike; only `back=` showed it. lateN counts it.
            it("a light within LATE of a verdict is counted late, not struck (L1781 M-b)", function()
                prove()
                cast(2, REND, 11, 15)
                poll(11.5) -- the verdict
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 11.5))
                ctl.ViewerAura(ti, "target") -- 0.5 s after it: inside LATE
                poll(12)
                poll(12.2)
                assert.are.same({ 0, 1 }, { I.auraVerdict.strikes[kT()], I.auraVerdict.late[kT()] })
                local snap = VS.Snapshot()
                assert.is_truthy(
                    snap:find("presence-verdict spender_c unit=target W=0.50 verdicts=1 strikes=0", 1, true)
                )
                assert.is_truthy(snap:find(" late=1", 1, true), snap)
                ctl.ViewerClear(ti)
                poll(12.4)
                cast(2, REND, 15, 15)
                poll(15.5) -- the second verdict
                ctl.ViewerAura(ti, "target") -- 1.2 s after it: past LATE, a strike, not late
                poll(16.7)
                poll(16.9)
                assert.are.same({ 1, 1 }, { I.auraVerdict.strikes[kT()], I.auraVerdict.late[kT()] })
            end)

            it("a light after our new cast is no strike", function()
                prove()
                cast(2, REND, 11, 15)
                poll(11.5)
                poll(12) -- the verdict
                cast(2, REND, 12.3, 15) -- our recast lands and lights
                ctl.ViewerAura(ti, "target")
                poll(12.5)
                poll(12.7)
                assert.are.equal(0, I.auraVerdict.strikes[kT()])
            end)

            -- gate arm viewer-recast, Feral seed 3 (2026-11-09): the recast is stamped at the verdict's own time (a cast
            -- event in the frame of the poll that closed, staged after that drain: one GetTime per frame), so its
            -- applied time EQUALS verdictAt. It is still a new cast of ours: its light is no strike.
            it("a recast stamped at the verdict's own time is a new cast: its light is no strike", function()
                prove()
                cast(2, REND, 11, 15)
                poll(11.2)
                poll(11.5) -- the verdict: verdictAt 11.5
                assert.are.equal(11.5, I.auraVerdict.at[kT()])
                cast(2, REND, 11.5, 15) -- our recast, written at 11.5 after that drain
                ctl.ViewerAura(ti, "target")
                poll(11.7)
                poll(11.9)
                assert.are.same({ 0, 0, true }, {
                    I.auraVerdict.strikes[kT()],
                    I.PRESENCE.viewer.strikes[502],
                    I.PRESENCE.viewer.proven[502],
                })
            end)

            -- review M2: the drain runs the polls before the fold, so our recast's write (Now.lua's I.AuraOurs) lands
            -- after poll 15 saw its light; the strike is judged at the next poll.
            local function drain(t) -- VS.Drain's order (Sources.lua): staged, polls, fold, settle
                ctl.now = t
                ctl.Tick(t)
                S.Flush()
                S.RunPolls(t)
                I.Fold(t)
                I.Settle(t)
            end
            it("review M2: a verdict, then our logged recast whose light the same drain polls: no strike", function()
                local def = fs.def(fs.new(9))
                for _, ab in ipairs(def.abilities) do -- the plain record's `now` (Engine/Schema/Tracked.lua flattens it)
                    ab.now = ab.funcs and ab.funcs.now
                end
                start(def)
                prove()
                cast(2, REND, 11, 15) -- dodged
                drain(11.5)
                drain(12)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 12)) -- the verdict (correct)
                ctl.now = 12.8
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C) -- logged, folded by the drain
                ctl.ViewerAura(ti, "target") -- it lands and lights ~10 ms later, before the drain
                drain(13)
                assert.are.equal(1, I.auraOurs[kT()]) -- BY_CAST: the fold ran the recast's write after poll 15
                drain(13.2)
                drain(13.5)
                assert.are.same({ 0, 0 }, { I.auraVerdict.strikes[kT()], I.PRESENCE.viewer.strikes[502] })
                assert.is_true(I.PRESENCE.viewer.proven[502])
            end)

            it("review M2: a verdict, then a light with no cast of ours: the strike comes at the next poll", function()
                prove()
                cast(2, REND, 11, 15)
                drain(11.5)
                drain(12)
                ctl.ViewerAura(ti, "target") -- 1.2 s after the verdict: past LATE
                drain(12.7)
                assert.are.equal(0, I.auraVerdict.strikes[kT()])
                drain(12.9)
                assert.are.same({ 1, 1 }, { I.auraVerdict.strikes[kT()], I.PRESENCE.viewer.strikes[502] })
            end)

            -- L451 (D): a client fact (the overlay glow, a plain walk) that saw the aura gone after the verdict and then
            -- back, in a drain before the light's, makes the light the proc's own: no strike. The level-triggered glow
            -- or walk of an aura up throughout (a wrong verdict) never shows it gone: the strike stands.
            describe("a proc's own light after a correct verdict (L451)", function()
                local OVERLAY = 5001
                local lit
                -- SHOUT with `overlay` (and `extra` fields), its player item proven dark since 10.5; our cast at 11
                -- with the item dark: the verdict at 11.5. `glow` the overlay's answer until then (nil: no answer).
                local function verdictOnPlayer(glow, extra)
                    local def = fs.def(fs.new(9))
                    def.auras[SHOUT].overlay = OVERLAY
                    for f, v in pairs(extra or {}) do
                        def.auras[SHOUT][f] = v
                    end
                    start(def)
                    lit = { [OVERLAY] = glow }
                    api.C_SpellActivationOverlay.IsSpellOverlayed = function(id)
                        return lit[id]
                    end
                    ctl.ViewerAura(pi, "player")
                    poll(10.2)
                    ctl.ViewerClear(pi)
                    poll(10.5)
                    assert.is_true(P.fact.pdark[SHOUT])
                end
                local function verdict11()
                    cast(1, SHOUT, 11, 15)
                    poll(11.2)
                    poll(11.5)
                    assert.are.same({ 1, 11.5 }, { I.auraVerdict.n[SHOUT], I.auraVerdict.at[SHOUT] })
                end
                -- the CDM light at `t` (past LATE), judged at the next poll
                local function light(t)
                    ctl.ViewerAura(pi, "player")
                    poll(t)
                    poll(t + 0.2)
                    return I.auraVerdict.strikes[SHOUT]
                end

                it("the glow off, then on, in drains before the light: no strike", function()
                    verdictOnPlayer(nil)
                    verdict11()
                    lit[OVERLAY] = false -- gone
                    poll(11.7)
                    lit[OVERLAY] = true -- back: the glow re-opens the record
                    poll(12.0)
                    assert.is_not_nil(VS.Aura("player", fs.SPENDER_A, 12.0))
                    assert.are.same({ 0, 0 }, { light(12.7), I.PRESENCE.viewer.strikes[501] or 0 })
                end)

                -- review m1: the stamps reset at each verdict (I.AuraVerdictClosed), so window 1's flip never spares
                -- window 2's light; the glow stays on from window 1's back through window 2 (no new flip)
                it(
                    "a flip spares its own window only: the next verdict's light, glow on throughout, is struck",
                    function()
                        verdictOnPlayer(nil)
                        verdict11()
                        lit[OVERLAY] = false
                        poll(11.7)
                        lit[OVERLAY] = true
                        poll(12.0)
                        assert.are.equal(0, light(12.7)) -- window 1: spared
                        ctl.ViewerClear(pi)
                        poll(13.2)
                        poll(13.5)
                        cast(1, SHOUT, 14, 15)
                        poll(14.2)
                        poll(14.5)
                        assert.are.same({ 2, 14.5 }, { I.auraVerdict.n[SHOUT], I.auraVerdict.at[SHOUT] })
                        poll(14.7)
                        assert.are.equal(1, light(15.7))
                    end
                )

                it("the glow back only in the light's own drain: struck", function()
                    verdictOnPlayer(nil)
                    verdict11()
                    lit[OVERLAY] = false
                    poll(11.7)
                    lit[OVERLAY] = true
                    assert.are.equal(1, light(12.7))
                end)

                it("a wrong verdict, the glow on throughout (re-read every poll): struck", function()
                    verdictOnPlayer(true)
                    verdict11()
                    poll(11.7) -- the level-triggered glow re-opens the closed record at once
                    assert.is_not_nil(VS.Aura("player", fs.SPENDER_A, 11.7))
                    poll(12.0)
                    assert.are.equal(1, light(12.7))
                end)

                -- the plain player walk: seen readable in combat once (so its miss is a fact), then secret to the verdict
                local function walk(t, up)
                    ctl.now = t
                    ctl.auras.player.HELPFUL[1] = up
                            and { spellId = fs.SPENDER_A, expirationTime = 100, applications = 0 }
                        or nil
                    ctl.Fire("UNIT_AURA", "player")
                end
                local function seenPlain()
                    walk(10.6, true)
                    poll(10.6)
                    walk(10.7, false)
                    poll(10.7)
                    ctl.auras.player.HELPFUL[1] = fake.SECRET
                    ctl.Fire("UNIT_AURA", "player")
                end

                it("a plain walk's miss, then its find, before the light: no strike", function()
                    verdictOnPlayer(nil)
                    seenPlain()
                    verdict11()
                    walk(11.7, false)
                    poll(11.7)
                    walk(12.0, true)
                    poll(12.0)
                    assert.are.equal(0, light(12.7))
                end)

                it("a wrong verdict, a plain walk finding it at every aura event: struck", function()
                    verdictOnPlayer(nil)
                    seenPlain()
                    verdict11()
                    walk(11.7, true)
                    poll(11.7)
                    walk(12.0, true)
                    poll(12.0)
                    assert.are.equal(1, light(12.7))
                end)

                it("a walk's find in the light's own drain does not count: struck", function()
                    verdictOnPlayer(nil)
                    seenPlain()
                    verdict11()
                    walk(11.7, false)
                    poll(11.7)
                    walk(12.6, true) -- folded by the light's drain
                    assert.are.equal(1, light(12.7))
                end)

                -- L451 (A): an aura its pack declares `reapplies` comes back on its own: a light after a verdict is no
                -- wrong item, with no client fact at all
                it("a declared aura (`reapplies`): a light past LATE is not struck", function()
                    verdictOnPlayer(nil, { reapplies = true })
                    verdict11()
                    assert.are.same({ 0, 0 }, { light(12.7), I.PRESENCE.viewer.strikes[501] or 0 })
                    assert.is_not_nil(VS.Aura("player", fs.SPENDER_A, 12.9)) -- re-opened by its light as before
                end)

                it("a declared target aura: no strike either", function()
                    local def = fs.def(fs.new(9))
                    def.auras[REND].reapplies = true
                    start(def)
                    prove()
                    cast(2, REND, 11, 15)
                    poll(11.5)
                    poll(12) -- the verdict
                    ctl.ViewerAura(ti, "target") -- 1.2 s after it
                    poll(13.2)
                    poll(13.4)
                    assert.are.same({ 0, 0 }, { I.auraVerdict.strikes[kT()], I.PRESENCE.viewer.strikes[502] or 0 })
                end)
            end)

            -- L2005 fix round 1 (review finding 1): the recast's own-frame avoid undoes its write and its light's open
            -- folds after, in the same drain; the open takes the claim, but the recast still came since the verdict.
            for _, V in ipairs({ { 12.8, { 13, 13.2, 13.5, 14 } }, { 13.3, { 13.5, 13.7, 14, 14.5 } } }) do
                it(
                    "L2005: a verdict, a recast undone in its frame, its light folded after: no strike " .. V[1],
                    function()
                        local def = fs.def(fs.new(9))
                        for _, ab in ipairs(def.abilities) do
                            ab.now = ab.funcs and ab.funcs.now
                        end
                        def.abilities[3].refundOnAvoid = 0.8
                        start(def)
                        prove()
                        cast(2, REND, 11, 15) -- dodged
                        drain(11.5)
                        drain(12)
                        assert.is_nil(VS.Aura("target", fs.SPENDER_C, 12)) -- the verdict (correct)
                        local refunds = I.auraVerdict.refunds[kT()]
                        ctl.now = V[1]
                        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                        ctl.now = V[1] + 0.025
                        ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- in the recast's frame: credited to it
                        ctl.ViewerAura(ti, "target") -- the recast landed and lights before the drain
                        for _, t in ipairs(V[2]) do
                            drain(t)
                        end
                        assert.are.same({ 0, 0, 0, refunds }, {
                            I.auraVerdict.strikes[kT()],
                            I.PRESENCE.viewer.strikes[502] or 0,
                            I.auraVerdict.back[kT()],
                            I.auraVerdict.refunds[kT()],
                        })
                        assert.is_true(I.PRESENCE.viewer.proven[502])
                    end
                )
            end

            -- Hotfix 0.8.6 (L1239 cause 2): an avoid credited to a cast that landed (its item lit) undoes the cast's
            -- write; like any close it drops the debounce's memory, so the still-lit item re-opens at the next poll
            -- instead of HOLD past the undone cast's expiry.
            it("an avoid undo's close drops the debounce's memory: the lit item re-opens at the next poll", function()
                local def = fs.def(fs.new(9))
                for _, ab in ipairs(def.abilities) do
                    ab.now = ab.funcs and ab.funcs.now
                end
                def.abilities[3].refundOnAvoid = 0.8 -- spender_c: an avoid would give 8 of its 10 back
                start(def)
                ctl.usable[fs.SPENDER_C] = { true, false } -- rage >= 10: pinned at 10 before the cast
                drain(10.5)
                ctl.usable[fs.SPENDER_C] = nil
                ctl.now = 11
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C) -- 10 paid: 0
                ctl.ViewerAura(ti, "target") -- it landed and lights
                drain(11)
                drain(11.2) -- an UP on the record up: the debounce remembers its expiry
                assert.are.equal(26, est("target", fs.SPENDER_C, 11.2))
                assert.are.equal(0, VS.Power(fs.RAGE, 11.2).est)
                ctl.now = 11.3
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- credited to the cast: the undo closes it
                drain(11.3)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 11.3))
                assert.are.equal(1, I.avoidsRun)
                assert.are.equal(0, VS.Power(fs.RAGE, 11.3).est) -- (L1810 F4b) lit since the cast: no refund
                drain(11.5)
                assert.is_not_nil(VS.Aura("target", fs.SPENDER_C, 11.5)) -- not debounced against the old 26
            end)

            -- (refactor Pr-4, lane R13, axis b) The light is landing evidence once it turned on after the cast, whatever
            -- it shows at the avoid row: lit since the cast, then dark (the debuff removed) or UNKNOWN (the viewer
            -- hidden) before the row, the cast still landed; the row is another's (F4b): no refund.
            for _, gone in ipairs({ "dark", "unknown" }) do
                it(("lit since the cast, %s again before its avoid row: it landed, no refund"):format(gone), function()
                    local def = fs.def(fs.new(9))
                    for _, ab in ipairs(def.abilities) do
                        ab.now = ab.funcs and ab.funcs.now
                    end
                    def.abilities[3].refundOnAvoid = 0.8 -- spender_c: an avoid would give 8 of its 10 back
                    start(def)
                    ctl.usable[fs.SPENDER_C] = { true, false } -- rage >= 10: pinned at 10 before the cast
                    drain(10.5)
                    ctl.usable[fs.SPENDER_C] = nil
                    ctl.now = 11
                    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C) -- 10 paid: 0
                    ctl.ViewerAura(ti, "target") -- it landed and lights
                    drain(11)
                    if gone == "dark" then
                        ctl.ViewerClear(ti)
                    else
                        ctl.ViewerRelease(ti)
                    end
                    drain(11.2)
                    ctl.now = 11.3
                    ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- credited to the cast: the undo
                    drain(11.3)
                    assert.are.equal(1, I.avoidsRun)
                    assert.are.equal(0, VS.Power(fs.RAGE, 11.3).est) -- base: 8 (the light no longer shown)
                end)
            end

            -- (lane R14 continuation) The fact counter (Facade.FactCount) at an avoid undo: lit since the cast, the
            -- avoid is another's (F4b) and the undo only bookkeeping, so it counts no fact (live-like Fury L24 fight
            -- 1: a white swing's MISS row given to Rend showed Rend for one publish); with no light, the undo of our
            -- cast is the fact the hold must not delay (L1768).
            for _, lit in ipairs({ true, false }) do
                it(
                    ("an avoid undo %s"):format(
                        lit and "lit since the cast counts no fact" or "with no light counts one"
                    ),
                    function()
                        local def = fs.def(fs.new(9))
                        for _, ab in ipairs(def.abilities) do
                            ab.now = ab.funcs and ab.funcs.now
                        end
                        def.abilities[3].refundOnAvoid = 0.8
                        start(def)
                        drain(10.5)
                        ctl.now = 11
                        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                        if lit then
                            ctl.ViewerAura(ti, "target")
                        end
                        drain(11)
                        drain(11.2)
                        local n = I.facts -- Facade.FactCount() reads it (fact_counter_spec)
                        ctl.now = 11.3
                        ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- credited to the cast: the undo
                        drain(11.3)
                        assert.are.equal(1, I.avoidsRun)
                        assert.are.equal(lit and n or n + 1, I.facts)
                    end
                )
            end

            -- (L1918, fable-tr1-decision.md D4) a `now` that first removes four auras of its group that are down (a
            -- Warlock curse's) then writes its own: the four 0 -> 0 writes take no journal slot, so the undo still
            -- reaches the cast's own record, and the lit rule reads that record's light: closed, re-opened, no refund.
            it("four 0 -> 0 removals before the `now`'s own write: lit since the cast, closed and re-opened", function()
                local h = fs.new(9)
                local group = {}
                for k = 1, 4 do
                    local key = "group_" .. k
                    h.Class.auras[key] = { key = key, id = 1100 + k, duration = 30 }
                    group[k] = key
                end
                h.Class.abilities.spender_c.funcs.now = function()
                    for k = 1, 4 do
                        removeDebuff("target", group[k]) -- luacheck: ignore 113 (the `now` context's verb)
                    end
                    applyDebuff("target", "spender_c", 15) -- luacheck: ignore 113 (the `now` context's verb)
                end
                local def = fs.def(h)
                for k = 1, 4 do
                    def.auras[#def.auras + 1], def.auraIds[#def.auraIds + 1] = h.Class.auras[group[k]], { 1100 + k }
                end
                for _, ab in ipairs(def.abilities) do
                    ab.now = ab.funcs and ab.funcs.now
                end
                def.abilities[3].refundOnAvoid = 0.8 -- spender_c: an avoid would give 8 of its 10 back
                start(def)
                ctl.usable[fs.SPENDER_C] = { true, false } -- rage >= 10: pinned at 10 before the cast
                drain(10.5)
                ctl.usable[fs.SPENDER_C] = nil
                ctl.now = 11
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C) -- 10 paid: 0
                ctl.ViewerAura(ti, "target") -- it landed and lights
                drain(11)
                drain(11.2)
                assert.are.equal(26, est("target", fs.SPENDER_C, 11.2))
                ctl.now = 11.3
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- credited to the cast: the undo closes it
                drain(11.3)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 11.3))
                assert.are.same({ 1, 0 }, { I.avoidsRun, I.undoFull })
                assert.are.equal(0, VS.Power(fs.RAGE, 11.3).est) -- lit since the cast: no refund
                drain(11.5)
                assert.is_not_nil(VS.Aura("target", fs.SPENDER_C, 11.5)) -- the light re-opens it
                for k = 1, 4 do
                    assert.is_nil(VS.Aura("target", 1100 + k, 11.5)) -- down before, down after
                end
            end)

            -- L2005 (feral-n1b-trace-report.md, Feral Rip): one drain holds our cast, its own-frame avoid and the light
            -- the poll staged while the record was down. The fold runs the cast's write (ours = our cast), the undo (a
            -- close, the LONG memory zeroed), then the staged open: a LONG record (the duration is a function) whose
            -- claim was overwritten. Neither the item's DOWN (rule 1: not ours) nor its silence (the clamp: no LONG
            -- memory) could close it: up for an hour.
            local function orphan()
                local def = fs.def(fs.new(9))
                for _, ab in ipairs(def.abilities) do
                    ab.now = ab.funcs and ab.funcs.now
                end
                def.abilities[3].refundOnAvoid = 0.8 -- spender_c: an avoid would give 8 of its 10 back
                def.auras[REND] = {
                    key = "spender_c",
                    id = fs.SPENDER_C,
                    duration = function() -- the pack's: no number for the CDM open (its `now` writes 15)
                        return 15
                    end,
                }
                start(def)
                ctl.usable[fs.SPENDER_C] = { true, false } -- rage >= 10: pinned at 10 before the cast
                drain(10.5)
                ctl.usable[fs.SPENDER_C] = nil
                ctl.now = 11
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C) -- 10 paid: 0
                ctl.now = 11.025
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- in the cast's frame: credited to it (the tie)
                ctl.ViewerAura(ti, "target") -- it landed and lights before the drain
                drain(11.2)
                local long = est("target", fs.SPENDER_C, 11.2)
                assert.is_true(math.abs(long - 3611.2) < 1e-9, long) -- the light's LONG open (applied 11.2)
                assert.are.equal(1, I.avoidsRun)
                assert.are.equal(0, VS.Power(fs.RAGE, 11.2).est) -- (L1810 F4b) lit since the cast: no refund
                assert.are.equal(2, I.auraOurs[kT()]) -- the open's own claim (BY_CDM), not the undone cast's
                return long
            end

            it("L2005: an undone cast's drain re-opens LONG from the light; the item's DOWN closes it", function()
                local long = orphan()
                drain(12)
                assert.are.equal(long, est("target", fs.SPENDER_C, 12))
                ctl.ViewerClear(ti) -- the aura falls off
                drain(12.5)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 12.5))
            end)

            it("L2005: an undone cast's drain re-opens LONG from the light; the item's silence clamps it", function()
                orphan()
                ctl.ViewerRelease(ti) -- the item's evidence goes away: UNKNOWN
                drain(12)
                assert.are.equal(I.UNDECIDED, P.Presence(REND, 2))
                assert.is_true(math.abs(est("target", fs.SPENDER_C, 12) - 12.35) < 1e-9) -- one HOLD (0.35 s)
                drain(12.5)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 12.5))
            end)

            -- Hotfix 0.8.6 fix round 1 (review I1): a light that began before the undone cast is the earlier
            -- application's, still shown by the viewer's lag; the undo's close must not let it re-open the record.
            it("an avoid undo's close keeps a light from before the cast debounced: no re-open", function()
                local def = fs.def(fs.new(9))
                for _, ab in ipairs(def.abilities) do
                    ab.now = ab.funcs and ab.funcs.now
                end
                start(def)
                ctl.now = 11
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.ViewerAura(ti, "target")
                drain(11)
                drain(11.2)
                assert.are.equal(26, est("target", fs.SPENDER_C, 11.2))
                for t = 12, 25, 1 do
                    drain(t)
                end
                drain(26.05) -- expired in the model; the item still lit (viewer lag)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 26.05))
                ctl.now = 26.1
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_C) -- the recast
                drain(26.15)
                assert.are.equal(41.1, est("target", fs.SPENDER_C, 26.15))
                ctl.now = 26.3
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- a true dodge: the undo closes it
                drain(26.3)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 26.3))
                assert.are.equal(1, I.avoidsRun)
                drain(26.45) -- the old light, still lit: no re-open
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 26.45))
                ctl.ViewerClear(ti)
                drain(26.6)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 26.6))
            end)

            it("F52-A (review M1): a recast folded in the verdict's own drain stands: no close, no strike", function()
                local def = fs.def(fs.new(9))
                for _, ab in ipairs(def.abilities) do
                    ab.now = ab.funcs and ab.funcs.now
                end
                start(def)
                prove()
                ctl.now = 11
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C) -- dodged: never lights
                drain(11)
                drain(11.2)
                drain(11.3)
                assert.are.same({ 26, 0 }, { est("target", fs.SPENDER_C, 11.3), I.auraVerdict.n[kT()] })
                ctl.now = 11.4
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_C) -- the recast at the GCD: it lands
                -- its drain is also the first poll >= cast 1 + W: the poll judges the OLD application, the fold writes
                -- the recast first (log order), and the close, naming the old one, is dropped
                drain(11.4)
                assert.are.same({ 26.4, 1, 0, 0 }, {
                    est("target", fs.SPENDER_C, 11.4), -- the recast's own expiry
                    I.auraOurs[kT()], -- BY_CAST
                    I.auraVerdict.n[kT()], -- no close happened: none counted
                    I.auraVerdict.at[kT()], -- and no strike window left open
                })
                assert.are.equal(0, I.PRESENCE.viewer.silent[502]) -- (re-review minor 1) nor a silent verdict counted
                ctl.ViewerAura(ti, "target") -- its light, a frame later
                drain(11.6)
                drain(11.8)
                assert.are.same({ 26.4, 1, 0, 0, 0 }, {
                    est("target", fs.SPENDER_C, 11.8),
                    I.auraOurs[kT()],
                    I.auraVerdict.n[kT()],
                    I.auraVerdict.strikes[kT()],
                    I.PRESENCE.viewer.strikes[502],
                })
                drain(12.6) -- lit REFRESH_LAG past the recast (D14)
                ctl.ViewerClear(ti) -- control: this application is still judged (rule 1 here: it was seen lit)
                drain(13)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 13))
            end)

            it("the verdict's read closes only the application it names (ReadOf.AuraVerdict)", function()
                cast(2, REND, 11, 15)
                S.Direct(Obs.Read, 11.5, kT(), 10.5, I.ReadOf.AuraVerdict) -- another application's applied time
                I.Fold(11.5, false)
                assert.are.equal(26, est("target", fs.SPENDER_C, 11.5))
                assert.are.equal(0, I.auraVerdict.n[kT()])
                S.Direct(Obs.Read, 11.6, kT(), 11, I.ReadOf.AuraVerdict) -- this one's
                I.Fold(11.6, false)
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 11.6))
                assert.are.same({ 1, 11.6 }, { I.auraVerdict.n[kT()], I.auraVerdict.at[kT()] })
                S.Direct(Obs.Read, 11.7, kT(), 0, I.ReadOf.AuraVerdict) -- a record already down: nothing
                I.Fold(11.7, false)
                assert.are.equal(1, I.auraVerdict.n[kT()])
            end)

            it("a verdict close drops the debounce's memory: a light at the very next poll re-opens at once", function()
                ctl.ViewerAura(ti, "target") -- a live slot throughout: poll 15's live branch
                cast(1, SHOUT, 10.1, 120)
                ctl.ViewerAura(pi, "player")
                poll(10.2) -- UP on a record up: lastE is the model's expiry
                poll(10.8)
                ctl.ViewerRelease(pi) -- re-pointed to a dark frame: no seen memory, no NONE; dark since 11.0
                local pi2 = ctl.ViewerItem("BuffIconCooldownViewer", 3, 501)
                poll(11.0)
                poll(11.2)
                assert.are.equal(130.1, est("player", fs.SPENDER_A, 11.2))
                poll(11.5)
                assert.is_nil(VS.Aura("player", fs.SPENDER_A, 11.5)) -- the verdict
                ctl.ViewerAura(pi2, "player") -- a wrong one: the item lights before any dark poll in between
                poll(11.7)
                assert.is_not_nil(VS.Aura("player", fs.SPENDER_A, 11.7)) -- not debounced against the old expiry
            end)

            it(
                "review S1: a verdict on mob A, a swap to mob B whose dot of ours is lit within 2 s: no strike",
                function()
                    prove()
                    cast(2, REND, 11, 15)
                    poll(11.5)
                    poll(12) -- the verdict on A (correct)
                    swap("Creature-2", 12.3)
                    ctl.ViewerAura(ti, "target") -- B carries our debuff: lit from the next frame
                    for t = 12.4, 13.2, 0.2 do
                        poll(t)
                    end
                    assert.are.same({ 0, 0 }, { I.auraVerdict.strikes[kT()], I.PRESENCE.viewer.strikes[502] })
                end
            )

            -- Fable 5.2 review M3 (it replaces the "V1 (review S3)" pin): a proven item silent for an application
            -- (F12 silence, a rank or variant the item does not follow, an immune mob) gives a verdict and never a
            -- strike (a strike needs a light). Two such verdicts with no light of the item between them suspend its
            -- proof: belief-only until it lights again, then it is judged as before.
            it(
                "V1 (review M3): two silent verdicts suspend the proof; belief-only until the item lights; then judged",
                function()
                    local Q = I.PRESENCE.viewer
                    prove()
                    for _, c in ipairs({ 11, 14 }) do
                        cast(2, REND, c, 15)
                        for _, dt in ipairs({ 0.1, 0.3, 0.45 }) do
                            poll(c + dt)
                            assert.are.equal(c + 15, est("target", fs.SPENDER_C, c + dt), c + dt)
                        end
                        poll(c + 0.5)
                        assert.is_nil(VS.Aura("target", fs.SPENDER_C, c + 0.5), c)
                        poll(c + 2.5) -- past STRIKE_WIN
                    end
                    assert.are.same({ 2, 0, false, 2, 1, 0 }, {
                        I.auraVerdict.n[kT()],
                        I.auraVerdict.strikes[kT()],
                        Q.proven[502],
                        Q.silent[502],
                        Q.suspended,
                        Q.strikes[502],
                    })
                    cast(2, REND, 17, 15) -- the third cast: belief-only, no recast loop
                    for t = 17.5, 21, 0.5 do
                        poll(t)
                        assert.are.equal(32, est("target", fs.SPENDER_C, t), t)
                    end
                    assert.are.equal(2, I.auraVerdict.n[kT()])
                    local snap = VS.Snapshot()
                    -- suspended is not "never lit"
                    assert.is_truthy(snap:find("presence-proof mappedNeverLit=spender_a\n", 1, true), snap)
                    assert.is_truthy(snap:find("presence-proof repoints=0 struck=0 suspended=1", 1, true), snap)
                    ctl.ViewerAura(ti, "target") -- any visible light re-proves it and zeroes the count
                    poll(21.2)
                    assert.are.same(
                        { true, 0, 32 },
                        { Q.proven[502], Q.silent[502], est("target", fs.SPENDER_C, 21.2) }
                    )
                    poll(21.8)
                    ctl.ViewerClear(ti)
                    poll(22) -- rule 1 (it was seen lit)
                    assert.is_nil(VS.Aura("target", fs.SPENDER_C, 22))
                    cast(2, REND, 24, 15) -- silent again: judged again
                    poll(24.45)
                    assert.are.equal(39, est("target", fs.SPENDER_C, 24.45))
                    poll(24.5)
                    assert.is_nil(VS.Aura("target", fs.SPENDER_C, 24.5))
                    assert.are.same({ 3, 1, true }, { I.auraVerdict.n[kT()], Q.silent[502], Q.proven[502] })
                end
            )

            it("F52-C (review S1): a player item's frame re-pointed, dark for one sweep, closes nothing", function()
                cast(1, SHOUT, 10.1, 120)
                ctl.ViewerAura(pi, "player")
                poll(10.2)
                poll(10.8) -- upAt >= oursAp + REFRESH_LAG: a NONE would close by rule 1
                ctl.ViewerRelease(pi) -- the reshuffle: 501 shows on a new frame, dark at its first sweep
                local pi2 = ctl.ViewerItem("BuffIconCooldownViewer", 3, 501)
                poll(11.0)
                assert.are.equal(130.1, est("player", fs.SPENDER_A, 11.0)) -- no inherited seen memory: no NONE
                assert.are.equal(0, I.auraVerdict.n[SHOUT])
                ctl.ViewerAura(pi2, "player")
                poll(11.2)
                assert.are.same({ 130.1, 1 }, { est("player", fs.SPENDER_A, 11.2), I.auraOurs[SHOUT] })
            end)

            it("the verdict off switch", function()
                I.verdictOff = true
                prove()
                cast(2, REND, 11, 15)
                for t = 11.5, 14, 0.5 do
                    poll(t)
                    assert.are.equal(26, est("target", fs.SPENDER_C, t), t)
                end
            end)

            it("a seen-rule close and the verdict never both stage", function()
                prove()
                cast(2, REND, 11, 15)
                ctl.ViewerAura(ti, "target")
                for t = 11.1, 12, 0.3 do
                    poll(t)
                end
                ctl.ViewerClear(ti)
                for t = 12.2, 14, 0.2 do
                    poll(t)
                end
                assert.is_nil(VS.Aura("target", fs.SPENDER_C, 12.2)) -- rule 1 at the first silent sweep
                assert.are.equal(0, I.auraVerdict.n[kT()]) -- the verdict found the record closed
            end)

            it("out of combat the plain walk wins", function()
                prove()
                cast(2, REND, 11, 15)
                ctl.Fire("PLAYER_REGEN_ENABLED")
                ctl.auras.target.HARMFUL[1] =
                    { spellId = fs.SPENDER_C, expirationTime = 26, applications = 0, sourceUnit = "player" }
                ctl.Fire("UNIT_AURA", "target")
                for t = 11.5, 14, 0.5 do
                    poll(t)
                    assert.are.equal(26, est("target", fs.SPENDER_C, t), t)
                end
                assert.are.equal(0, I.auraVerdict.n[kT()])
            end)

            it("a player form aura is skipped", function()
                ctl.ViewerAura(pi, "player") -- proven, opened by the CDM, closed by its silence
                poll(10.2)
                ctl.ViewerClear(pi)
                poll(10.5)
                I.formAura[SHOUT] = true -- Sources/Forms.lua's record
                cast(1, SHOUT, 11, 120)
                for t = 11.5, 14, 0.5 do
                    poll(t)
                    assert.are.equal(131, est("player", fs.SPENDER_A, t), t)
                end
                I.formAura[SHOUT] = false -- control: judged
                poll(14.5)
                assert.is_nil(VS.Aura("player", fs.SPENDER_A, 14.5))
            end)

            -- Decision 124 as amended (L972): a map build out of combat (here the viewer's override event) keeps the
            -- proof of a cooldownID whose mapping is unchanged; strikes and silent counts start over. Back in combat on
            -- a fresh target at 13.
            local function rebuild()
                local Q = I.PRESENCE.viewer
                local n0 = Q.builds
                ctl.now = 12
                ctl.Fire("PLAYER_REGEN_ENABLED")
                ctl.Fire("COOLDOWN_VIEWER_SPELL_OVERRIDE_UPDATED")
                assert.are.equal(n0 + 1, Q.builds)
                ctl.now = 12.5
                ctl.Fire("PLAYER_REGEN_DISABLED")
                ctl.auras.target.HARMFUL[1] = fake.SECRET
                ctl.Fire("UNIT_AURA", "target")
                swap("Creature-2", 13)
                poll(13) -- the swap's frame: settling
                poll(13.2) -- the first monitored sweep after it
            end

            it(
                "L972: a rebuild with an unchanged map keeps the proof: a fresh target's missed cast closes at cast + W",
                function()
                    prove()
                    rebuild()
                    cast(2, REND, 13.5, 15) -- missed: the item stays dark
                    for _, t in ipairs({ 13.6, 13.8, 13.95 }) do
                        poll(t)
                        assert.are.equal(28.5, est("target", fs.SPENDER_C, t), t)
                    end
                    poll(14)
                    assert.is_nil(VS.Aura("target", fs.SPENDER_C, 14))
                    local Q = I.PRESENCE.viewer
                    assert.are.same({ 1, true, 1, 0 }, { I.auraVerdict.n[kT()], Q.proven[502], Q.carried, Q.dropped })
                end
            )

            it("L972: the snapshot counts the builds per trigger and the viewer's events in combat", function()
                local by, n0 = { unpack(P.buildsBy) }, P.evInCombat
                rebuild() -- one override build out of combat
                ctl.Fire("COOLDOWN_VIEWER_DATA_LOADED") -- in combat: counted, its build waits for combat end
                ctl.Fire("COOLDOWN_VIEWER_TABLE_HOTFIXED")
                assert.are.equal(n0 + 2, P.evInCombat)
                ctl.now = 14
                ctl.Fire("PLAYER_REGEN_ENABLED") -- the waiting build: the latest trigger's
                I.Build(I.def, 14) -- a belief rebuild
                local Q = I.PRESENCE.viewer
                local snap = VS.Snapshot()
                local want = string.format(
                    "builds=%d loaded=%d hotfixed=%d override=%d belief=%d other=%d evInCombat=%d carried=%d dropped=%d",
                    Q.builds,
                    by[1],
                    by[2] + 1,
                    by[3] + 1,
                    by[4] + 1,
                    by[5],
                    n0 + 2,
                    Q.carried,
                    Q.dropped
                )
                assert.is_truthy(snap:find(want, 1, true), snap)
                local sum = 0
                for i = 1, 5 do
                    sum = sum + P.buildsBy[i]
                end
                assert.are.equal(Q.builds, sum) -- every build has one trigger
            end)

            it("L972: a rebuild that changes the item's mapping carries no proof: no verdict", function()
                prove()
                ctl.viewer.infos[502] = { spellID = fs.SPENDER_A } -- now names the player aura
                rebuild()
                assert.is_false(I.PRESENCE.viewer.proven[502])
                cast(2, REND, 13.5, 15)
                for t = 13.7, 16, 0.3 do
                    poll(t)
                    assert.are.equal(28.5, est("target", fs.SPENDER_C, t), t)
                end
                assert.are.same({ 0, 0 }, { I.auraVerdict.n[kT()], I.auraVerdict.n[SHOUT] })
            end)

            it("L972: an item struck before the rebuild stays unproven until it lights again", function()
                local Q = I.PRESENCE.viewer
                ctl.ViewerAura(ti, "target")
                poll(10.2)
                P.Strike(REND, 2)
                P.Strike(REND, 2) -- retired for the build (decision 122)
                ctl.ViewerClear(ti)
                poll(10.5)
                assert.is_false(Q.proven[502])
                rebuild()
                assert.are.same({ false, 0 }, { Q.proven[502], Q.strikes[502] })
                cast(2, REND, 13.5, 15)
                for t = 13.7, 16, 0.3 do
                    poll(t)
                    assert.are.equal(28.5, est("target", fs.SPENDER_C, t), t)
                end
                assert.are.equal(0, I.auraVerdict.n[kT()])
                ctl.ViewerAura(ti, "target") -- a light re-proves it, as before
                poll(16.2)
                assert.is_true(Q.proven[502])
            end)
        end)

        it(
            "D14: a refresh the item does not light closes nothing; one it holds past the lag closes at its end",
            function()
                I.verdictOff = true -- rule 1 alone: a proven item dark W past the refresh is the verdict's (§2.7)
                cast(1, SHOUT, 10, 120)
                ctl.ViewerAura(pi, "player")
                poll(10.5)
                poll(11)
                cast(1, SHOUT, 20, 120) -- our refresh before expiry: applied 20, expires 140
                poll(20.1) -- the item still holds the old application (the client's update not in yet)
                ctl.ViewerClear(pi) -- and it does not light the new one (an item that stops following)
                for t = 20.3, 22, 0.3 do
                    poll(t)
                    assert.are.equal(140, est("player", fs.SPENDER_A, t))
                end
                assert.are.equal(I.DOWN, P.Presence(SHOUT, 1)) -- the reduced NONE; the refresh guard keeps it open
                cast(1, SHOUT, 30, 120)
                ctl.ViewerAura(pi, "player")
                poll(30.1)
                poll(30.6) -- held past the refresh lag: it follows this application
                ctl.ViewerClear(pi)
                poll(31)
                assert.is_nil(VS.Aura("player", fs.SPENDER_A, 31)) -- control
            end
        )

        -- fix round 1: REFRESH_LAG's value (the cdm.light row, Game/State/Latency.lua; was 0.5) pinned at its boundary,
        -- both sides
        local lag = load.module().VirtualStateInternal.Lat.lag("cdm.light")
        for _, c in ipairs({ { lag + 0.05, true }, { lag - 0.05, false } }) do
            it(
                ("D14: an UP read %.1f s after our refresh, then dark: %s"):format(
                    c[1],
                    c[2] and "rule 1 closes it (past REFRESH_LAG)" or "it stays (inside REFRESH_LAG)"
                ),
                function()
                    I.verdictOff = true -- rule 1 alone
                    cast(1, SHOUT, 10, 120)
                    ctl.ViewerAura(pi, "player")
                    poll(10.5)
                    poll(11)
                    cast(1, SHOUT, 20, 120) -- our refresh: applied 20, expires 140
                    poll(20 + c[1]) -- the item read UP this long after the write
                    ctl.ViewerClear(pi)
                    poll(20 + c[1] + 0.1)
                    if c[2] then
                        assert.is_nil(VS.Aura("player", fs.SPENDER_A, 20 + c[1] + 0.1))
                    else
                        assert.are.equal(140, est("player", fs.SPENDER_A, 20 + c[1] + 0.1))
                    end
                end
            )
        end

        it(
            "an UP while believed up stages nothing; UNKNOWN leaves the record; an item flap never takes it down",
            function()
                cast(1, SHOUT, 10, 120)
                ctl.ViewerAuraBySpell("player", fs.SPENDER_A, true, "player")
                for t = 10.5, 12, 0.5 do
                    poll(t)
                    assert.are.equal(130, est("player", fs.SPENDER_A, t))
                end
                ctl.ViewerRemove("BuffIconCooldownViewer", pi) -- removed while up (F13): UNKNOWN
                poll(12.5)
                assert.are.equal(I.UNDECIDED, P.Presence(SHOUT, 1))
                assert.are.equal(130, est("player", fs.SPENDER_A, 12.5))
                ctl.ViewerAcquire("BuffIconCooldownViewer", 501) -- re-added: a new frame, lit at once
                poll(13)
                assert.are.equal(I.UP, P.Presence(SHOUT, 1))
                assert.are.equal(130, est("player", fs.SPENDER_A, 13))
            end
        )

        it("a form or enchant aura on the player is never written by the facts (M5)", function()
            I.formAura[SHOUT] = true
            ctl.ViewerAura(pi, "player")
            poll(10.5)
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 10.5))
            I.formAura[SHOUT] = nil
            I.enchantAura[SHOUT] = 1
            poll(11)
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 11))
        end)

        it("the floor: I.auraFloor[j] is 1 while the player fact is UP, else 0", function()
            assert.are.equal(0, I.auraFloor[SHOUT])
            ctl.ViewerAura(pi, "player")
            ctl.ViewerAura(ti, "target")
            poll(10.5)
            assert.are.same({ 1, 0 }, { I.auraFloor[SHOUT], I.auraFloor[REND] }) -- a target UP is no floor
            ctl.ViewerRelease(pi)
            poll(11)
            assert.are.equal(0, I.auraFloor[SHOUT]) -- UNKNOWN
            ctl.ViewerAcquire("BuffIconCooldownViewer", 501)
            ctl.ViewerAura(ctl.viewer.items.BuffIconCooldownViewer[3], "player")
            poll(11.5)
            assert.are.equal(1, I.auraFloor[SHOUT])
            ctl.viewer.parentShown = false -- every viewer hidden: no live slot, covered 0
            poll(12)
            assert.are.equal(0, I.auraFloor[SHOUT])
        end)

        describe("the floor read by the hit consumer (decision 114, Task 4c)", function()
            local function hit(t)
                S.Direct(Obs.PlayerHit, t, I.HitKind.BLOCK, 0, 20)
                I.Fold(t, false)
            end
            -- Our cast of the 3-charge shield at t (600 s).
            local function shield(t)
                I.AuraModel(1, SHOUT, t, t + 600, 3, t, Obs.CastSuccess, false)
                I.AuraOurs(1, SHOUT)
            end
            local function stacks(t)
                return (select(2, VS.Aura("player", fs.SPENDER_A, t)))
            end

            before_each(function()
                local def = fs.def(fs.new(9))
                def.auras[SHOUT] =
                    { key = "spender_a", id = fs.SPENDER_A, max_stack = 3, consumedBy = { BLOCK = true } }
                start(def)
            end)

            it("the fact UP: three hits leave ONE stack; the fact DOWN, the silent item closes it (rule 1)", function()
                shield(10)
                ctl.ViewerAura(pi, "player")
                poll(10.5)
                poll(11)
                assert.are.equal(1, I.auraFloor[SHOUT])
                hit(11.1)
                hit(11.2)
                assert.are.equal(1, stacks(11.2))
                hit(11.3) -- the hit that would spend the last charge: the item is still lit
                hit(11.4)
                assert.are.same({ 610, 1 }, { est("player", fs.SPENDER_A, 11.4), stacks(11.4) })
                poll(11.5)
                assert.are.same({ 610, 1 }, { est("player", fs.SPENDER_A, 11.5), stacks(11.5) })
                ctl.ViewerClear(pi) -- the game spent the last charge: the item goes silent
                poll(12)
                assert.are.equal(0, I.auraFloor[SHOUT])
                assert.is_nil(VS.Aura("player", fs.SPENDER_A, 12))
            end)

            it("the fact not UP (unknown, DOWN): the third hit closes it as before", function()
                shield(10)
                poll(10.5) -- its item never lit: UNKNOWN
                assert.are.same({ I.UNDECIDED, 0 }, { P.Presence(SHOUT, 1), I.auraFloor[SHOUT] })
                hit(10.6)
                hit(10.7)
                assert.are.equal(1, stacks(10.7))
                hit(10.8)
                assert.is_nil(VS.Aura("player", fs.SPENDER_A, 10.8))
                shield(11)
                ctl.ViewerAura(pi, "player")
                poll(11.5)
                poll(12)
                shield(20) -- our refresh; the item goes silent inside the refresh lag: DOWN, the record stays (D14)
                poll(20.1)
                ctl.ViewerClear(pi)
                poll(20.3)
                assert.are.same({ I.DOWN, 0 }, { P.Presence(SHOUT, 1), I.auraFloor[SHOUT] })
                assert.are.equal(3, stacks(20.3))
                hit(20.4)
                hit(20.5)
                hit(20.6)
                assert.is_nil(VS.Aura("player", fs.SPENDER_A, 20.6))
            end)
        end)

        it("out of combat, a walk turning plain then secret again leaves no stale staged read (L281)", function()
            ctl.now = 10
            ctl.Fire("PLAYER_REGEN_ENABLED")
            ctl.Fire("UNIT_AURA", "player") -- out of combat, still secret
            ctl.ViewerAura(pi, "player")
            poll(10.2)
            assert.is_true(math.abs(est("player", fs.SPENDER_A, 10.2) - 130.2) < 1e-9)
            ctl.auras.player.HELPFUL[1] = nil
            ctl.Fire("UNIT_AURA", "player") -- plain: the walk shows it gone, and wins
            poll(10.4)
            assert.is_nil(VS.Aura("player", fs.SPENDER_A, 10.4))
            ctl.auras.player.HELPFUL[1] = fake.SECRET
            ctl.Fire("UNIT_AURA", "player")
            poll(10.6)
            assert.is_truthy(VS.Aura("player", fs.SPENDER_A, 10.6)) -- staged again, not blocked by the old mark
        end)

        it("allocates nothing over 1000 polls of the rules: ours, the hold, closes and re-opens, the floor", function()
            local alloc = require("Game.State.helpers.alloc")
            cast(1, SHOUT, 10, 120)
            cast(2, REND, 10, 15)
            local t = 10
            assert.are.equal(
                0,
                alloc.bytes(function(i)
                    t = t + 0.1
                    -- the items' fields directly (ctl.ViewerAura logs its writes: the fake's allocation)
                    local on = i % 20 < 15
                    pi.auraInstanceID, pi.auraDataUnit = on and fake.SECRET or nil, on and "player" or nil
                    ti.auraInstanceID, ti.auraDataUnit = on and fake.SECRET or nil, on and "target" or nil
                    if i % 40 == 1 then
                        I.AuraOurs(1, SHOUT)
                    end
                    S.RunPolls(t)
                    I.Fold(t, false)
                    I.Settle(t)
                end, 1000)
            )
        end)

        it("the snapshot's CDM section: per thing and one summary line, each under 255 characters", function()
            ctl.viewer.sets[0] = { 600, 700 }
            ctl.viewer.infos[600] = { spellID = fs.SPENDER_A } -- a cooldown entry for the same aura
            ctl.viewer.infos[700] = { spellID = 9999, linkedSpellIDs = { fs.SPENDER_A, 9998 } } -- ambiguous
            ctl.viewer.sets[1] = { 800 }
            ctl.viewer.infos[800] = { spellID = 9997 } -- unmapped
            local e = ctl.ViewerItem("EssentialCooldownViewer", 1, 600)
            local amb = ctl.ViewerItem("EssentialCooldownViewer", 2, 700)
            ctl.ViewerItem("UtilityCooldownViewer", 1, 800)
            start(fs.def(fs.new(9)))
            ctl.ViewerAura(pi, "player")
            ctl.ViewerAura(e, "player")
            ctl.ViewerAura(amb, "player")
            poll(10.5)
            local snap = VS.Snapshot()
            assert.is_truthy(
                snap:find(
                    "presence spender_a unit=player fact=up from=viewer n=2 via=EB agree=true ours=cdm facts=1"
                        .. " beliefDisagree=1 itemDisagree=0 ambiguous=1 lost=0 exitFix=0",
                    1,
                    true
                ),
                snap
            )
            assert.is_truthy(snap:find("presence covered=1/2 unmapped=1 ambiguous=1 overflow=0 leaf=on", 1, true), snap)
            for line in snap:gmatch("[^\n]+") do
                assert.is_true(#line < 255, line)
            end
            P.onEdge = function()
                error("a belief handler raised")
            end
            ctl.ViewerClear(pi)
            ctl.ViewerClear(e)
            poll(11)
            assert.is_truthy(VS.Snapshot():find("leaf=off(error", 1, true))
        end)

        -- L1075/L1076: the raw Cooldown Manager read beside the conclusions, so "believed up but wasn't" is answerable
        -- from the snapshot alone: per slot in viewer then slot order, and per mapped aura on the layout or not.
        local function lines(snap, want) -- each line present, in order, and every line under 255 characters
            local at = 0
            for _, line in ipairs(want) do
                local i = snap:find(line .. "\n", 1, true)
                assert.is_truthy(i, line .. "\n" .. snap)
                assert.is_true(i > at, line) -- in order
                at = i
            end
            for line in snap:gmatch("[^\n]+") do
                assert.is_true(#line < 255, line)
            end
        end

        it("the snapshot lists every viewer slot's raw read and each mapped aura's place on the layout", function()
            ctl.viewer.sets[0] = { 504, 505, 700, 800 }
            ctl.viewer.infos[504] = { spellID = fs.SPENDER_S } -- on the layout, never lit
            ctl.viewer.infos[505] = { spellID = fs.SPENDER_H } -- mapped, no item: not on the layout
            ctl.viewer.infos[700] = { spellID = 9999, linkedSpellIDs = { fs.SPENDER_M, 9998 } } -- ambiguous only
            ctl.viewer.infos[800] = { spellID = 9997 } -- unmapped
            ctl.ViewerItem("EssentialCooldownViewer", 1, 504).shown = true
            local amb = ctl.ViewerItem("EssentialCooldownViewer", 2, 700)
            ctl.ViewerItem("UtilityCooldownViewer", 1, 800).shown = true
            start(fs.def(fs.new(9, nil, nil, true)))
            ctl.ViewerAura(pi, "player")
            ctl.ViewerAura(ti, "target")
            ctl.ViewerAura(amb, "target")
            poll(10.5)
            ctl.ViewerClear(ti) -- lit, then dark from 11
            poll(11)
            poll(12)
            local snap = VS.Snapshot()
            lines(snap, {
                -- slots 1-2 (pi, ti) were collected by before_each's start: the order is the viewers', not the slots'
                "presence-slot E s=3 i=1 cd=504 aura=spender_s shown=yes lit=no ans=- light=- dark=- unit=-",
                "presence-slot E s=4 i=2 cd=700 aura=amb shown=yes lit=yes ans=amb light=- dark=- unit=-",
                "presence-slot U s=5 i=1 cd=800 aura=- shown=yes lit=no ans=- light=- dark=- unit=-",
                "presence-slot B s=1 i=1 cd=501 aura=spender_a shown=yes lit=yes ans=up light=0.00 dark=- unit=player",
                "presence-slot B s=2 i=2 cd=502 aura=spender_c shown=no lit=no ans=- light=1.50 dark=1.00 unit=target",
                "presence-layout spender_a on=yes neverLit=no",
                "presence-layout spender_c on=yes neverLit=no",
                "presence-layout spender_m on=amb neverLit=-", -- no single mapping: neverLit has nothing to say
                "presence-layout spender_s on=yes neverLit=yes",
                "presence-layout spender_h on=no neverLit=yes",
            })
            assert.is_truthy(snap:find("presence-proof mappedNeverLit=spender_s,spender_h\n", 1, true), snap)
        end)

        -- L1087 item 5: a slot's last light, dark and lit unit survive what starts its seen rule over (a target swap,
        -- a re-point), so a "believed up but wasn't" snapshot taken right after one still shows them.
        it("the slot lines keep each slot's last light, dark and unit through a target swap and a re-point", function()
            ctl.ViewerAura(ti, "target")
            poll(10.5)
            ctl.ViewerClear(ti) -- lit, then dark from 11
            poll(11)
            swap("Creature-2", 11.5) -- resets the target slot's seen rule
            poll(12)
            lines(VS.Snapshot(), {
                "presence-slot B s=2 i=2 cd=502 aura=spender_c shown=no lit=no ans=- light=1.50 dark=1.00 unit=target",
            })
            ctl.ViewerRepoint(ti, 501) -- the frame now shows the player aura's item: its history stays the frame's
            poll(12.5)
            lines(VS.Snapshot(), {
                "presence-slot B s=2 i=2 cd=501 aura=spender_a shown=no lit=no ans=- light=2.00 dark=1.50 unit=target",
            })
        end)

        it("the snapshot's slot lines print secrets as S, a failed IsShown as ?, and a family item's member", function()
            ctl.viewer.sets[0] = { 504, 710 }
            ctl.viewer.infos[504] = { spellID = fs.SPENDER_S }
            ctl.viewer.infos[710] = { spellID = 9999, linkedSpellIDs = { fs.SPENDER_M, fs.SPENDER_H } } -- a family
            local def = fs.def(fs.new(9, nil, nil, true))
            def.auras[3].family, def.auras[5].family = "fam", "fam" -- spender_m, spender_h
            ctl.ViewerItem("EssentialCooldownViewer", 1, fake.SECRET).IsShown = function()
                return fake.SECRET
            end
            ctl.ViewerItem("EssentialCooldownViewer", fake.SECRET, 504).IsShown = nil -- no method: the call raises, ?
            local fam = ctl.ViewerItem("UtilityCooldownViewer", 1, 710)
            start(def)
            cast(2, 3, 10, 12) -- our spender_m on the target: the family item counts for it
            ctl.ViewerAura(fam, "target")
            poll(10.5)
            lines(VS.Snapshot(), {
                "presence-slot E s=3 i=1 cd=S aura=? shown=S lit=no ans=- light=- dark=- unit=-",
                "presence-slot E s=4 i=S cd=504 aura=spender_s shown=? lit=no ans=- light=- dark=- unit=-",
                "presence-slot U s=5 i=1 cd=710 aura=amb>spender_m shown=yes lit=yes ans=up light=0.00 dark=- unit=target",
                "presence-layout spender_a on=yes neverLit=yes", -- a plain single item beats the secret ones
                "presence-layout spender_m on=? neverLit=-", -- a secret slot may be it: not "not on your bars"
                "presence-layout spender_s on=? neverLit=yes",
            })
        end)
    end)
end)

-- (lane aura-stacks, L2023) The library's stack band on a player aura (Sources/Bands.lua: Obs.Band on channel
-- I.STACK_BAND - j, whole bounds lo..hi): while the player walk is not plain (in combat on live, FR-1) an up record's
-- stacks are clamped into [max(lo, 1), hi] (presence settles 0 vs 1); a down record, a plain walk, an unknown band and a
-- band of none on an up record move nothing; our own write after the band's stamp holds it for its delay (owner L1673).
describe("auras: the stack band", function()
    local VS, I, S, Obs, ctl, api
    local A = 1 -- spender_a, a player aura in fs.def
    local CH

    local function fold(t)
        ctl.Tick(t)
        I.Fold(t, false)
        I.Settle(t)
    end

    local function stacks(t)
        return select(2, VS.Aura("player", fs.SPENDER_A, t))
    end

    -- the band as Sources/Bands.lua logs it: stamped bt, its delay 1/6 s
    local function band(t, lo, hi, bt)
        I.bandT[CH], I.bandShows[CH] = bt or t, 1 / 6
        S.Direct(Obs.Band, t, CH, lo, hi)
        fold(t)
    end

    before_each(function()
        api, ctl = fake.new()
        local ns = load.module()
        VS, I = ns.VirtualState, ns.VirtualStateInternal
        S, Obs = I.Sources, VS.Obs
        CH = I.STACK_BAND - A
        local def = fs.def(fs.new(9))
        def.auras[A].max_stack = 5
        I.Build(def, 1)
        VS.Start(api)
        ctl.Tick(1)
        I.ObsLog.Clear(I.log)
        ctl.now = 10
        ctl.auras.player.HELPFUL[1] = { spellId = fs.SPENDER_A, expirationTime = 130, applications = 0 }
        ctl.Fire("UNIT_AURA", "player")
        fold(10) -- up, 1 stack, read plain
        ctl.Fire("PLAYER_REGEN_DISABLED")
        ctl.auraError.player = true -- FR-1: the walk raises in combat
        ctl.Fire("UNIT_AURA", "player")
        fold(11)
        assert.are.equal(1, stacks(11)) -- believed up still (never seen in combat)
    end)

    it("follows the band's floor and ceiling on an up record", function()
        band(12, 3, 3)
        assert.are.equal(3, stacks(12))
        local gen = VS.AuraGen("player")
        band(12.2, 3, 3) -- re-asserted: no change, no delta
        assert.are.equal(gen, VS.AuraGen("player"))
        band(13, 0, 2) -- up with no count shown: at most 2
        assert.are.equal(2, stacks(13))
        band(14, 4, 5)
        assert.are.equal(4, stacks(14))
        assert.are.equal(130, VS.Aura("player", fs.SPENDER_A, 14).est) -- the expiry untouched
    end)

    it("0 vs 1 stays a range: an up record reads at least 1, a band of none moves nothing", function()
        band(12, 0, 2)
        assert.are.equal(1, stacks(12))
        band(13, 3, 3)
        band(14, 0, 0) -- the item shows none: presence is the router's, not the band's
        assert.are.equal(3, stacks(14))
        assert.is_not_nil(VS.Aura("player", fs.SPENDER_A, 14))
    end)

    it("an unknown band or a plain walk moves nothing; a down record stays down", function()
        band(12, 2, 2)
        band(13, 1, 0) -- unknown
        band(13.2, 1, 0)
        assert.are.equal(2, stacks(13.2))
        ctl.auraError.player = nil
        ctl.auras.player.HELPFUL[1].applications = 4
        ctl.Fire("UNIT_AURA", "player")
        fold(14) -- a plain walk: exact and newer
        band(14.2, 2, 2)
        assert.are.equal(4, stacks(14.2))
        ctl.auraError.player = true
        ctl.Fire("UNIT_AURA", "player")
        fold(15)
        I.AuraModel(1, A, 0, 0, 0, 15, Obs.Read, false, true) -- our cast spent it (a Pyroblast's Heating Up)
        band(15.1, 3, 3, 14.9) -- the item still shows the count
        band(16, 3, 3, 14.9)
        assert.is_nil(VS.Aura("player", fs.SPENDER_A, 16)) -- no band opens it
    end)

    it("holds a band stamped before our own write for its delay, then the band stands", function()
        band(12, 2, 2)
        I.AuraModel(1, A, 10, 130, 1, 12.5, Obs.Read, false) -- our cast spent one
        band(12.55, 2, 2, 12) -- stamped before the write, inside its delay: held
        assert.are.equal(1, stacks(12.55))
        band(12.6, 1, 1, 12.58) -- the count rewritten after the write: applied
        assert.are.equal(1, stacks(12.6))
        I.AuraModel(1, A, 10, 130, 2, 13, Obs.Read, false)
        band(13.1, 1, 1, 12.58)
        assert.are.equal(2, stacks(13.1)) -- held
        band(13.3, 1, 1, 12.58) -- the delay passed and the client still shows 1: the fact wins
        assert.are.equal(1, stacks(13.3))
    end)

    -- (aura-stacks review m2, as Resources' holdsBack third clause) a firing can trail its push: a band stamped just
    -- after our partial spend that still shows the count before it cannot show the spend, so it waits the delay too
    it("holds a band stamped after our partial spend that still shows the old count, for its delay", function()
        band(12, 2, 2)
        I.AuraModel(1, A, 10, 130, 1, 12.5, Obs.Read, false) -- our cast spent one of two (an Ice Lance)
        band(12.55, 2, 2, 12.52) -- newer than the write, the old count: held
        assert.are.equal(1, stacks(12.55))
        band(12.6, 1, 1, 12.58) -- the spend shown: applied
        assert.are.equal(1, stacks(12.6))
        band(12.7, 2, 2, 12.68) -- the delay passed and the client shows 2 again (a new proc): the fact wins
        assert.are.equal(2, stacks(12.7))
    end)

    it("an aura switched off for the Cooldown Manager takes no band", function()
        I.def.auras[A].cdm = false
        band(12, 3, 3)
        assert.are.equal(1, stacks(12))
    end)
end)
