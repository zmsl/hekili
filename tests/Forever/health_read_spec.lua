-- tests/Forever/health_read_spec.lua (central fix 12 item 2; owner L1461, L1462, L1710): the client hides the player's
-- health in combat and out (UnitHealth "player" secret always, its maximum secret in combat; the fake client answers so). Without the
-- hidden-value library a priority line that reads it (`health.pct`) never fires while the client keeps the health
-- secret (unknown reads as full, no compare on a secret) and reads the plain value where the client gives one. With
-- the library's band (lane B3, integration design 2.5) it reads the band's middle in combat. No load-time warning
-- either way (FABLE-FOR-OWNER 7; the load-time secret-token scan itself was removed, L1703).
local headless = require("Game.harness.headless")
local fake = require("Game.State.helpers.fake_api")
local dlw = require("Forever.helpers.druid_loop_world")
local ww = require("Forever.helpers.warrior_world")

describe("a player health read in a priority", function()
    local H, scriptID, pack, list
    setup(function()
        local C = dlw.Guardian
        H = headless.new({ character = C.character(), pack = C.PACK })
        pack = C.PACK
        local lists = H.Hekili.DB.profile.packs[pack].lists
        list = next(lists)
        table.insert(lists[list], 1, { action = "frenzied_regeneration", criteria = "health.pct<50", enabled = true })
        H.Hekili:LoadScripts()
        scriptID = pack .. ":" .. list .. ":1"
    end)

    local function fires(t)
        assert.is_true(headless.cycle(H, t))
        H.Hekili.State.reset()
        return H.Hekili.Scripts:CheckScript(scriptID)
    end

    -- no load-time warning (FABLE-FOR-OWNER 7): H.errors holds none
    local warned = {}

    it("loads on a Druid with no warning: the player's health is no longer a dead read", function()
        assert.are.same(warned, H.errors)
        assert.are.same({}, H.Hekili.ErrorKeys)
    end)

    it("the fake client hides the player's health in combat and out (L1710), its maximum in combat only", function()
        local api, ctl = fake.new()
        ctl.health, ctl.healthMax, ctl.unitHealth.target = 300, 1000, 40
        assert.is_true(api.issecretvalue(api.UnitHealth("player")))
        assert.are.equal(1000, api.UnitHealthMax("player"))
        ctl.combat = true
        assert.is_true(api.issecretvalue(api.UnitHealth("player")))
        assert.is_true(api.issecretvalue(api.UnitHealthMax("player")))
        assert.are.equal(40, api.UnitHealth("target")) -- another unit's row is the test's own
        ctl.combat = false
        assert.is_true(api.issecretvalue(api.UnitHealth("player")))
        ctl.healthPlain = true -- the loop oracle's truth
        assert.are.equal(300, api.UnitHealth("player"))
    end)

    it("reads full in combat and out, never comparing the secret", function()
        H.ctl.health, H.ctl.healthMax = 300, 1000
        assert.is_false(fires(H.ctl.now + 1)) -- secret out of combat too: unknown reads as full
        assert.are.equal(100, H.Hekili.State.health.pct)
        H.ctl.combat = true
        for i = 2, 4 do
            assert.is_false(fires(H.ctl.now + 1), i)
            assert.are.equal(100, H.Hekili.State.health.pct, i)
        end
        H.ctl.combat = false
        assert.is_false(fires(H.ctl.now + 1))
        assert.are.same(warned, H.errors)
    end)

    it("never fires while the client keeps the health secret, and honours a plain read", function()
        H.ctl.health, H.ctl.healthMax = 300, 1000
        H.ctl.unitHealth.player = 300 -- a plain read (never seen on live): 30% < 50
        assert.is_true(fires(H.ctl.now + 1))
        H.ctl.unitHealth.player = fake.SECRET -- secret: unknown reads as full
        for i = 2, 5 do
            assert.is_false(fires(H.ctl.now + 1), i)
        end
        H.ctl.unitHealth.player = 900
        assert.is_false(fires(H.ctl.now + 1))
        H.ctl.unitHealth.player = 200
        assert.is_true(fires(H.ctl.now + 1))
        assert.are.same(warned, H.errors)
    end)
end)

-- Lane B3: the band source (Sources/Bands.lua) on the harness's fake library (fake_lhv.lua, in the instance's LibStub as
-- the loop's bands arms install it); the band answers 11 frames after the watch, a change 2 frames after it fires.
describe("a player health read in a priority, with the hidden-value band (lane B3)", function()
    local fake_lhv = require("Game.harness.fake_lhv")
    local F = 1 / 60
    local H, scriptID, lhv

    setup(function()
        local C = dlw.Guardian
        H = headless.new({ character = C.character(), pack = C.PACK })
        lhv = fake_lhv.new({
            now = function()
                return H.ctl.now
            end,
        })
        local major, minor = lhv:GetVersion()
        local stub = rawget(H.env, "LibStub")
        stub.libs[major], stub.minors[major] = lhv, minor
        H.Hekili.bandOff = false
        H.Hekili:ProvidersChanged()
        local lists = H.Hekili.DB.profile.packs[C.PACK].lists
        local list = next(lists)
        table.insert(lists[list], 1, { action = "frenzied_regeneration", criteria = "health.pct<50", enabled = true })
        H.Hekili:LoadScripts()
        scriptID = C.PACK .. ":" .. list .. ":1"
    end)

    -- n frames, a cycle each; whether the line fires after the last, and the state's health.pct then
    local function frames(n)
        for i = 1, n do
            assert.is_true(headless.cycle(H, H.ctl.now + F), i)
        end
        H.Hekili.State.reset()
        return H.Hekili.Scripts:CheckScript(scriptID), H.Hekili.State.health.pct
    end

    local function push(hp)
        lhv:Push("health", "player", nil, hp, 1000, H.ctl.now)
    end

    it("fires in combat on the band's middle, follows a heal, and reads full once the band is lost", function()
        H.ctl.health, H.ctl.healthMax = 1000, 1000
        push(1000)
        assert.are.same({ false, 100 }, { frames(14) })
        H.ctl.combat = true
        H.ctl.Fire("PLAYER_REGEN_DISABLED")
        push(455)
        assert.are.same({ true, 45.5 }, { frames(3) })
        push(505) -- a heal
        assert.are.same({ false, 50.5 }, { frames(3) })
        push(495)
        assert.are.same({ true, 49.5 }, { frames(3) })
        lhv:SetAvailable("unavailable", "error") -- the capability lost: today's "unknown", full
        assert.are.same({ false, 100 }, { frames(3) })
        assert.are.same({}, H.errors)
    end)
end)

-- L1805: the per-capability enablement (`health.known`, `<power>.known`, `aura.known`; Facade.Known) and the hold of a
-- lost band (owner "Hold last reading"). A guarded line never fires on an unknown, an inverted one (`>`) included.
describe("the enablement conditions in a priority (L1805)", function()
    local fake_lhv = require("Game.harness.fake_lhv")
    local F = 1 / 60
    local H, S, lhv, low, high

    before_each(function()
        local C = dlw.Guardian
        H = headless.new({ character = C.character(), pack = C.PACK })
        S = H.Hekili.State
        lhv = fake_lhv.new({
            now = function()
                return H.ctl.now
            end,
        })
        local major, minor = lhv:GetVersion()
        local stub = rawget(H.env, "LibStub")
        stub.libs[major], stub.minors[major] = lhv, minor
        H.Hekili.bandOff = false
        H.Hekili:ProvidersChanged()
        local lists = H.Hekili.DB.profile.packs[C.PACK].lists
        local list = next(lists)
        table.insert(lists[list], 1, { action = "barkskin", criteria = "health.known&health.pct>50", enabled = true })
        table.insert(lists[list], 1, {
            action = "frenzied_regeneration",
            criteria = "health.known&health.pct<50",
            enabled = true,
        })
        H.Hekili:LoadScripts()
        low, high = C.PACK .. ":" .. list .. ":1", C.PACK .. ":" .. list .. ":2"
        H.ctl.health, H.ctl.healthMax = 1000, 1000
    end)

    -- n frames, a cycle each; then { the low line, the inverted line, health.known, rage.known, aura.known, health.pct }
    local function frames(n)
        for i = 1, n do
            assert.is_true(headless.cycle(H, H.ctl.now + F), i)
        end
        S.reset()
        local Sc = H.Hekili.Scripts
        return { Sc:CheckScript(low), Sc:CheckScript(high), S.health.known, S.rage.known, S.aura.known, S.health.pct }
    end

    local function push(hp, rage)
        lhv:Push("health", "player", nil, hp, 1000, H.ctl.now)
        lhv:Push("power", "player", 1, rage or 40, 100, H.ctl.now)
    end

    -- the watches are made out of combat: frames there first, at full; while the first prime runs the health is unknown
    -- (full, and both lines false: the inverted one too), then the band reads full (a reading: the inverted line fires)
    local function pull()
        push(1000)
        local r = frames(2)
        assert.are.same({ false, false, false, 100 }, { r[1], r[2], r[3], r[6] })
        r = frames(12)
        assert.are.same({ false, true, true, 100 }, { r[1], r[2], r[3], r[6] })
        H.ctl.combat = true
        H.ctl.Fire("PLAYER_REGEN_DISABLED")
    end

    it(
        "reads false on an unknown at the first prime, live then, and false again once the capability is lost",
        function()
            pull()
            push(300)
            assert.are.same({ true, false, true, true, true, 30.5 }, frames(3))
            push(700)
            assert.are.same({ false, true, true }, { unpack(frames(3), 1, 3) })
            lhv:SetAvailable("unavailable", "error")
            assert.are.same({ false, false, false, false, false, 100 }, frames(1))
            assert.are.same({}, H.errors)
        end
    )

    it("health lost alone: its lines silent, power and the aura kind still known; then power lost alone", function()
        pull()
        push(300)
        assert.are.same({ true, false, true, true, true, 30.5 }, frames(3))
        lhv:SetAvailable("unavailable", "error", "health")
        assert.are.same({ false, false, false, true, true, 100 }, frames(2))
        lhv:SetAvailable("ready", nil, "health")
        lhv:SetAvailable("unavailable", "error", "power")
        assert.are.same({ true, false, true, false, true, 30.5 }, frames(14))
    end)

    it(
        "a re-prime shorter than the bound keeps the defensive steady; past the bound it goes and stays false",
        function()
            pull()
            push(300)
            assert.are.same({ true, false, true }, { unpack(frames(3), 1, 3) })
            lhv:Prime("player", H.ctl.now) -- about 10 frames unknown
            for i = 1, 12 do
                assert.are.same({ true, false, true }, { unpack(frames(1), 1, 3) }, i)
            end
            local lost = H.ctl.now
            local fell
            while H.ctl.now - lost < 3 do -- a band drop past the bound, mid-fight: false and staying false
                lhv:Prime("player", H.ctl.now)
                local r = frames(1)
                if r[1] == false then
                    fell = fell or H.ctl.now - lost
                    assert.are.same({ false, false, false, 100 }, { r[1], r[2], r[3], r[6] })
                else
                    assert.is_nil(fell)
                end
            end
            assert.is_true(fell > 0.9 and fell < 1.1, fell)
        end
    )
end)

-- Lane B2 (L1675): a NOT under every guard says strictly above the gate, where a priority line reads it too.
describe("a target health read in a priority, a band under a gate that answers NOT", function()
    local H, I, Obs, t, gated
    before_each(function()
        H = headless.new({ character = ww.character(), pack = ww.PACK })
        H.ctl.guid.target = "Creature-1"
        assert.is_true(headless.cycle(H, H.ctl.now + 1))
        I, Obs, t = H.ns.VirtualStateInternal, H.ns.VirtualState.Obs, H.ctl.now
        gated = I.th.ab[1]
    end)

    local function over20(second)
        if second then
            I.def.abilities[second].healthGate = 0.35
            I.Build(I.def, t)
        end
        local direct = I.Sources.Direct
        direct(Obs.Read, t, I.ab.slot[gated], 50, I.ReadOf.Resource)
        direct(Obs.Band, t, -1, 0.15, 0.16)
        direct(Obs.Usable, t, gated, 0, 0)
        if second then
            direct(Obs.Usable, t, second, 1, 0) -- at or below 35%
        end
        I.Fold(t)
        H.Hekili.State.reset()
        local pct = H.Hekili.State.target.health.pct
        assert.are.same({ false, true }, { pct <= 20, pct > 20 }, ("pct %.15f"):format(pct))
        assert.is_true(pct < 20.001, pct) -- over the gate, no farther
    end

    it("fails <=20 and passes >20", function()
        over20()
    end)

    it("the same with a second ability's answer after it", function()
        over20(gated == 1 and 2 or 1)
    end)

    it("a revive with no target change never flashes low: 100 dead, 100 one update, then the band (L1721)", function()
        local seen = {}
        local function update(dead, lo)
            t = t + 0.5
            H.ctl.dead.target = dead
            I.Sources.Direct(Obs.Band, t, -1, lo, lo + 0.01)
            assert.is_true(headless.cycle(H, t))
            H.Hekili.State.reset()
            seen[#seen + 1] = math.floor(H.Hekili.State.target.health.pct * 10 + 0.5) / 10
        end
        update(true, 0)
        update(true, 0)
        update(false, 0.6)
        update(false, 0.6)
        update(false, 0.6)
        assert.are.same({ 100, 100, 100, 60.5, 60.5 }, seen)
    end)
end)

describe("the loop oracle's raw health rows", function()
    it("read the player's health plain in combat, so no secret reaches the state's arithmetic", function()
        local loop = require("Game.harness.loop")
        local C = dlw.Guardian
        local O = headless.new({ character = C.character(), pack = C.PACK, raw = loop.RAW })
        O.ctl.healthPlain = true -- as loop.new sets it
        O.ctl.combat = true
        for i = 1, 3 do
            assert.is_true(headless.cycle(O, O.ctl.now + 1), i)
        end
        assert.are.same({}, O.errors)
    end)
end)

-- BEAR-HEALTH-112 (L2367): a separate display (Defensives) shown while Primary is hidden (alpha 0 unsubscribes it) got
-- partial resets only, so it read the last full reset's health and pools: the login reset's 100 / max (3.35% at 2985)
-- or a fight's last health after a heal out of combat. The update's first reset is now a full one after the drain, and
-- the player's UnitHealth scales by the same maximum UnitHealthMax answers.
describe("a separate display with the Primary display hidden (BEAR-HEALTH-112)", function()
    local fake_lhv = require("Game.harness.fake_lhv")
    local F = 1 / 60
    local HEALTH = {
        frenzied_regeneration = true,
        healing_potion = true,
        healthstone = true,
        use_defensive_items = true,
        barkskin = true,
    }

    local function world()
        local C = dlw.Guardian
        local H = headless.new({ character = C.character(), pack = C.PACK })
        H.ctl.health, H.ctl.healthMax = 2985, 2985 -- before LoadScripts: its full reset reads the facade
        local lhv = fake_lhv.new({
            now = function()
                return H.ctl.now
            end,
        })
        local major, minor = lhv:GetVersion()
        local stub = rawget(H.env, "LibStub")
        stub.libs[major], stub.minors[major] = lhv, minor
        H.Hekili.bandOff = false
        H.Hekili:ProvidersChanged()
        local lists = H.Hekili.DB.profile.packs[C.PACK].lists
        local list = next(lists)
        table.insert(
            lists[list],
            1,
            { action = "frenzied_regeneration", criteria = "health.known&health.pct<=28", enabled = true }
        )
        local vis = H.Hekili.DB.profile.displays.Primary.visibility -- the main display in combat only, as the owner's
        vis.advanced, vis.pve.always, vis.pve.target, vis.pve.combatTarget, vis.pve.combat = true, 0, 0, 0, 1
        H.Hekili:LoadScripts()
        -- each reset's display and health.pct, and the mana it read
        local seen, S = {}, H.Hekili.State
        local orig = S.reset
        S.reset = function(d, ...)
            local r1, r2 = orig(d, ...)
            seen[#seen + 1] =
                { d = tostring(d), pct = S.health.pct, known = S.health.known, mana = rawget(S.mana, "actual") }
            return r1, r2
        end
        return H, lhv, seen
    end

    local function cycles(H, n)
        for i = 1, n do
            assert.is_true(headless.cycle(H, H.ctl.now + F), i)
        end
    end

    local function defensives(H, seen)
        local o = H.Hekili.Engine.Output.Defensives
        assert.are.equal(0, H.Hekili.Engine.Output.Primary.wanted) -- hidden: UI.lua unsubscribes a display at alpha 0
        local last = seen[#seen]
        assert.are.equal("Defensives", last.d)
        return last, o.count > 0 and o.recs[1].actionName or nil
    end

    it("login: reads full health, not the login reset's 100 / max, and recommends no heal", function()
        local H, lhv, seen = world()
        rawget(H.env, "HekiliDisplayPrimary"):UpdateAlpha() -- its first alpha check (OnUpdate, which the harness skips)
        lhv:Push("health", "player", nil, 2985, 2985, H.ctl.now)
        cycles(H, 20)
        local last, rec = defensives(H, seen)
        assert.is_true(last.known)
        assert.is_true(last.pct > 99, ("Defensives health.pct %.2f"):format(last.pct))
        assert.is_nil(HEALTH[rec], rec)
    end)

    it("after a fight ending low, healed out of combat: reads full health and the pools after the drain", function()
        local H, lhv, seen = world()
        cycles(H, 5) -- out of combat first: the belief reads the plain maximum
        H.ctl.combat = true
        H.ctl.Fire("PLAYER_REGEN_DISABLED")
        lhv:Push("health", "player", nil, 600, 2985, H.ctl.now) -- the fight ends at 20%, Primary shown
        cycles(H, 20)
        assert.are.equal("Primary", seen[#seen].d) -- shown in the fight
        H.ctl.combat = false
        H.ctl.Fire("PLAYER_REGEN_ENABLED")
        lhv:Push("health", "player", nil, 2985, 2985, H.ctl.now) -- healed to full
        cycles(H, 10)
        H.ctl.power[0] = 37 -- and the mana moved
        cycles(H, 10)
        local last, rec = defensives(H, seen)
        assert.is_true(last.pct > 99, ("Defensives health.pct %.2f"):format(last.pct))
        assert.is_nil(HEALTH[rec], rec)
        assert.are.equal(37, last.mana, ("mana %s"):format(tostring(last.mana)))
    end)

    it("the first full reset after login reads UnitHealth and UnitHealthMax in the same units", function()
        local C = dlw.Guardian
        local first
        headless.new({
            character = C.character(),
            pack = C.PACK,
            beforeLogin = function(core)
                local S = core.State
                local orig = S.reset
                S.reset = function(d, ...)
                    local r1, r2 = orig(d, ...)
                    if not first and rawget(S.health, "actual") then
                        first = { actual = rawget(S.health, "actual"), max = rawget(S.health, "max") }
                    end
                    return r1, r2
                end
            end,
        })
        assert.are.equal(first.max, first.actual)
    end)
end)
