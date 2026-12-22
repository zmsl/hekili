-- tests/Game/State/plate_auras_spec.lua (lane TIF-B; target-if design section 4): the aura call answers for enemy
-- nameplates from the remembered target slots. Facade.C_UnitAuras.GetDebuffDataByIndex("nameplateN", i): in the open
-- world the mob is found by its GUID, under the Map restriction by its plate's stable ID; the target's own plate
-- answers as the target; nil is the client's "none". Every scenario runs in both worlds unless it says one.
local alloc = require("Game.State.helpers.alloc")
local load = require("Game.State.helpers.load")
local fake = require("Game.State.helpers.fake_api")
local fs = require("Game.State.helpers.fake_spec")

local X, Y = fs.SPENDER_C, 2001 -- two target debuffs; X has a rank 2
local JX, JY = 2, 3 -- their aura indices
local TARGET = 2 -- the target's unit index

describe("the aura call on nameplates (TIF-B)", function()
    local VS, I, S, Obs, ctl, api, def, ns, debuff, buff, saved
    local world -- "token": every GUID secret (the Map restriction); "guid": plain
    local mobOf -- by plate number, the mob on it
    local cast

    before_each(function()
        saved = { rawget(_G, "GetTime"), rawget(_G, "issecretvalue") }
    end)
    after_each(function()
        _G.GetTime, _G.issecretvalue = saved[1], saved[2]
    end)

    local function fold(t)
        ctl.now = t
        ctl.Tick(t)
        S.RunPolls(t)
        I.Fold(t, false)
        I.Settle(t)
    end
    local function guidOf(m)
        return world == "token" and fake.SECRET or "Creature-" .. m
    end
    -- The client's target compare follows the mobs on the plates.
    local target -- the mob targeted, nil none
    local function compare()
        ctl.unitIs.target = nil
        for k, m in pairs(mobOf) do
            if m == target then
                ctl.unitIs.target = "nameplate" .. k
            end
        end
    end
    -- Mob m's plate comes up as number k at t; plate k goes (no fold: the caller's frame goes on).
    local function up(k, m, t)
        ctl.now = t
        mobOf[k], ctl.guid["nameplate" .. k] = m, guidOf(m)
        compare()
        ctl.Fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. k)
    end
    local function down(k, t)
        ctl.now = t
        ctl.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate" .. k) -- the client still answers the GUID during it
        mobOf[k], ctl.guid["nameplate" .. k] = nil, nil
        compare()
    end
    -- The target change to mob m (nil: none), with no fold; `tab` folds a frame later.
    local function pick(m, t)
        ctl.now, target = t, m
        ctl.guid.target = m and guidOf(m) or nil
        compare()
        ctl.Fire("PLAYER_TARGET_CHANGED")
    end
    local function tab(m, t)
        pick(m, t)
        fold(t + 0.05)
    end
    -- Our cast of debuff j on the target, as Families/Now.lua writes it.
    local function put(j, t, d, stacks)
        I.AuraModel(TARGET, j, t, t + d, stacks or 1, t, Obs.CastSuccess, true)
        I.AuraOurs(TARGET, j)
    end

    local function start(w, plates)
        world, mobOf, cast, target = w, {}, 0, nil
        api, ctl = fake.new()
        _G.GetTime, _G.issecretvalue = api.GetTime, api.issecretvalue
        ns = load.module()
        VS, I = ns.VirtualState, ns.VirtualStateInternal
        S, Obs = I.Sources, VS.Obs
        debuff, buff = ns.Facade.C_UnitAuras.GetDebuffDataByIndex, ns.Facade.C_UnitAuras.GetBuffDataByIndex
        ctl.guid.target = nil
        ctl.now = 1
        def = fs.def(fs.new(9))
        def.auras[JY], def.auraIds[JY] = { key = "debuff_y", id = Y, duration = 12 }, { Y }
        def.abilities[3].now = function() -- X's cast: 15 s on the target, as a class file's `now` writes it
            applyDebuff("target", def.auras[JX].key, 15) -- luacheck: ignore 113
        end
        I.Build(def, 1)
        VS.Start(api)
        for k = 1, plates or 3 do
            up(k, k, 1)
        end
        fold(1)
        ctl.Fire("PLAYER_REGEN_DISABLED")
        ctl.auras.player.HELPFUL[1] = fake.SECRET -- both walks secret in combat
        ctl.auras.target.HARMFUL[1] = fake.SECRET
        ctl.Fire("UNIT_AURA", "player")
        ctl.Fire("UNIT_AURA", "target")
        fold(2)
        for k = 1, plates or 3 do -- each world is what it says
            assert.are.equal(w == "token" and "" or "Creature-" .. k, I.Units.Bound(k + 2))
        end
    end

    -- Every debuff the call answers for `unit` now, by spell ID, all fields copied (the tables are shared); how many.
    local function scan(unit)
        local out, n = {}, 0
        while true do
            local t = debuff(unit, n + 1)
            if not t then
                return out, n
            end
            n = n + 1
            local copy = {}
            for k, v in pairs(t) do
                copy[k] = v
            end
            assert.is_nil(out[t.spellId], "one answer per debuff")
            out[t.spellId] = copy
        end
    end
    local function expiry(unit, id)
        local a = scan(unit)[id or X]
        return a and a.expirationTime
    end
    local function near(want, got, label)
        assert.is_true(got ~= nil and math.abs(got - want) < 1e-9, (label or "") .. " " .. tostring(got))
    end
    local function both(name, fn)
        for _, w in ipairs({ "guid", "token" }) do
            it(name .. (w == "guid" and " (open world)" or " (dungeon)"), function()
                start(w)
                fn(w)
            end)
        end
    end

    both("two mobs, one with our debuffs, one without: each plate answers its own", function()
        tab(1, 10)
        put(JX, 10.1, 15, 3)
        put(JY, 10.4, 12)
        I.AuraModel(TARGET, 1, 10.5, 40, 1, 10.5, Obs.CastSuccess, false) -- and a buff of ours on it (aura 1)
        tab(2, 12)
        assert.are.equal(0, select(2, scan("target")))
        assert.are.equal(0, select(2, scan("nameplate2")), "the target's own plate")
        assert.are.equal(0, select(2, scan("nameplate3")), "never targeted")
        local plate, n = scan("nameplate1")
        assert.are.equal(2, n)
        near(25.1, plate[X].expirationTime)
        near(15, plate[X].duration)
        assert.are.equal(3, plate[X].applications)
        near(22.4, plate[Y].expirationTime)
        assert.is_true(plate[X].isHarmful and not plate[X].isHelpful)
        assert.are.equal("player", plate[X].sourceUnit)
        for k = 1, 3 do
            assert.is_nil(buff("nameplate" .. k, 1), "a buff on a plate: nil, as before")
        end
        tab(1, 13) -- every field is what the target answers once it is that mob
        assert.are.same(plate, (scan("target")))
        fold(22.5)
        assert.is_nil(expiry("nameplate1", Y), "ran out")
        near(25.1, expiry("nameplate1"))
    end)

    both("the target's own plate answers as the target, its later casts included", function()
        tab(1, 10)
        put(JY, 10.1, 12)
        put(JX, 10.2, 15)
        assert.are.same((scan("target")), (scan("nameplate1")))
        tab(2, 11)
        tab(1, 12)
        put(JX, 12.5, 15, 2) -- newer than what the memory slot saved
        near(27.5, expiry("nameplate1"))
        for i = 1, 3 do -- the same order too
            local a = debuff("target", i)
            local id = a and a.spellId
            local b = debuff("nameplate1", i)
            assert.are.equal(id, b and b.spellId)
        end
    end)

    both("between a target change and its fold both plates answer what the target answers", function()
        tab(1, 10)
        put(JX, 10.1, 15)
        pick(2, 11)
        near(25.1, expiry("target"), "not folded yet")
        near(25.1, expiry("nameplate1"))
        near(25.1, expiry("nameplate2"), "the target's plate is the target")
        fold(11.05)
        near(25.1, expiry("nameplate1"))
        assert.is_nil(expiry("nameplate2"))
    end)

    for _, w in ipairs({ "guid", "token" }) do
        local known = w == "guid"
        it("a plate that goes and returns: " .. (known and "remembered (open world)" or "none (dungeon)"), function()
            start(w)
            tab(1, 10)
            put(JX, 10.1, 15)
            tab(2, 11)
            near(25.1, expiry("nameplate1"))
            down(1, 12)
            assert.is_nil(expiry("nameplate1"), "no plate")
            fold(12.05)
            up(1, 1, 13)
            fold(13.05)
            assert.are.equal(known and 25.1 or nil, expiry("nameplate1"))
            down(1, 14)
            up(7, 1, 14) -- back on another number
            assert.are.equal(known and 25.1 or nil, expiry("nameplate7"))
            assert.is_nil(expiry("nameplate1"))
        end)

        it(
            "a mob that dies: " .. (known and "none at once (open world)" or "until its plate goes (dungeon)"),
            function()
                start(w)
                tab(1, 10)
                put(JX, 10.1, 15)
                tab(2, 11)
                put(JX, 11.1, 15)
                ctl.now = 12
                ctl.Fire("UNIT_DIED", known and "Creature-1" or fake.SECRET)
                fold(12.05)
                assert.are.equal(not known and 25.1 or nil, expiry("nameplate1"))
                near(26.1, expiry("nameplate2"), "the other mob keeps its own")
                down(1, 13)
                fold(13.05)
                assert.is_nil(expiry("nameplate1"))
            end
        )
    end

    both("a token another mob takes in the same frame never answers the old mob's debuffs", function(w)
        tab(1, 10)
        put(JX, 10.1, 15)
        tab(2, 11)
        put(JY, 11.1, 12)
        near(25.1, expiry("nameplate1"))
        down(1, 12)
        up(1, 4, 12) -- mob 4 on mob 1's number, before any fold
        assert.are.equal(0, select(2, scan("nameplate1")))
        up(2, 5, 12) -- and the target's number with no REMOVED before it: the target has no plate now
        assert.are.equal(0, select(2, scan("nameplate2")))
        fold(12.05)
        assert.are.equal(0, select(2, scan("nameplate1")))
        assert.are.equal(0, select(2, scan("nameplate2")))
        near(23.1, expiry("target", Y), "the target keeps its own")
        up(6, 1, 13)
        assert.are.equal(w == "guid" and 25.1 or nil, expiry("nameplate6"))
    end)

    both("a target without a plate: no plate answers for it, and its late plate is the target's", function()
        tab(1, 10)
        put(JX, 10.1, 15)
        tab(5, 11) -- mob 5 has no plate
        put(JY, 11.1, 12)
        for k = 2, 5 do
            assert.are.equal(0, select(2, scan("nameplate" .. k)))
        end
        near(25.1, expiry("nameplate1"))
        up(4, 5, 12)
        fold(12.05)
        assert.are.same((scan("target")), (scan("nameplate4")))
        tab(1, 13)
        near(23.1, expiry("nameplate4", Y), "remembered by its late plate")
    end)

    for _, w in ipairs({ "guid", "token" }) do
        it("a mob left while it had no plate: " .. (w == "guid" and "remembered" or "forgotten, as in play"), function()
            start(w)
            tab(5, 10)
            put(JX, 10.1, 15)
            tab(1, 11)
            put(JX, 11.1, 15)
            up(4, 5, 12)
            fold(12.05)
            assert.are.equal(w == "guid" and 25.1 or nil, expiry("nameplate4"))
            near(26.1, expiry("nameplate1"))
        end)
    end

    both("our cast that lands on the other mob after a tab refreshes that plate; rank 2 is the same debuff", function()
        ctl.known[fs.SPENDER_C_R2] = true
        local function sent(t)
            cast, ctl.now = cast + 1, t
            ctl.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", "Cast-" .. cast, fs.SPENDER_C_R2)
        end
        local function success(t)
            ctl.now = t
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. cast, fs.SPENDER_C_R2)
            fold(t + 0.05)
        end
        tab(1, 10)
        sent(10.5)
        success(10.5)
        tab(2, 11)
        near(25.5, expiry("nameplate1"))
        assert.are.equal(X, debuff("nameplate1", 1).spellId, "the ID the target answers with")
        tab(1, 12)
        sent(12.5)
        tab(2, 13)
        success(14) -- a hard cast sent at mob 1
        near(29, expiry("nameplate1"), "refreshed")
        assert.is_nil(expiry("nameplate2"))
        assert.is_nil(expiry("target"))
    end)

    it("a memory slot taken by another mob: the evicted one answers none (open world)", function()
        start("guid", 18)
        for m = 1, 16 do -- TARGET_CAP mobs
            tab(m, 10 + m * 0.1)
            put(JX, 10.06 + m * 0.1, 60)
        end
        near(70.16, expiry("nameplate1"))
        pick(17, 12) -- takes mob 1's slot, the least recently used
        assert.is_nil(expiry("nameplate1"), "before the fold too")
        fold(12.05)
        assert.is_nil(expiry("nameplate1"))
        assert.is_nil(expiry("nameplate17"), "never mob 1's")
        near(70.26, expiry("nameplate2"))
    end)

    both("a debuff with no expiry reads 0 and 0, as on the target", function()
        tab(1, 10)
        I.AuraModel(TARGET, JX, 10.1, math.huge, 1, 10.1, Obs.CastSuccess, true)
        tab(2, 11)
        local a = debuff("nameplate1", 1)
        assert.are.same({ 0, 0 }, { a.expirationTime, a.duration })
    end)

    both("a unit it does not know: nil", function()
        tab(1, 10)
        put(JX, 10.1, 15)
        for _, unit in ipairs({ "nameplate9", "nameplate41", "focus", "softenemy", "mouseover", "pet" }) do
            assert.is_nil(debuff(unit, 1), unit)
        end
        assert.is_nil(debuff(nil, 1))
        near(25.1, expiry("nameplate1"))
        assert.is_nil(debuff("nameplate1", 2))
        assert.is_nil(debuff("nameplate1", 41))
    end)

    it("the restriction starting or ending forgets every mob", function()
        start("guid")
        for _, w in ipairs({ "token", "guid" }) do
            local t = w == "token" and 10 or 20
            tab(1, t)
            put(JX, t + 0.1, 15)
            tab(2, t + 1)
            near(t + 15.1, expiry("nameplate1"))
            world = w
            for k = 1, 3 do
                ctl.guid["nameplate" .. k] = guidOf(k)
            end
            tab(2, t + 2)
            assert.is_nil(expiry("nameplate1"), w)
        end
    end)

    both("scanning 15 plates allocates nothing", function()
        for m = 4, 15 do
            up(m, m, 9)
        end
        local TOKENS = {}
        for m = 1, 15 do
            TOKENS[m] = "nameplate" .. m
            tab(m, 9 + m * 0.1)
            put(JX, 9.06 + m * 0.1, 60)
            put(JY, 9.07 + m * 0.1, 60)
        end
        local seen = 0
        local bytes = alloc.bytes(function()
            seen = 0
            for m = 1, 15 do
                local i = 1
                while debuff(TOKENS[m], i) do
                    i, seen = i + 1, seen + 1
                end
            end
        end, 1000)
        assert.are.equal(30, seen)
        assert.are.equal(0, bytes)
    end)

    -- The count (`active_dot`) and the plates read one memory: whenever every remembered mob has a plate they agree. And
    -- the twin of the target's answer: a tab to the mob changes nothing.
    both("agrees with Facade.DebuffCount and with the target's answer over 2000 random steps", function(w)
        local seed, t, checked, full = 7, 10, 0, 0
        local function rnd(n)
            seed = (seed * 16807) % 2147483647
            return seed % n + 1
        end
        local MOBS = 8 -- under TARGET_CAP: nothing is evicted
        local onPlate = { 1, 2, 3 } -- by mob: its plate number, nil none
        for _ = 1, 2000 do
            t = t + 0.1 + rnd(20) / 10
            local m, what = rnd(MOBS), rnd(10)
            if what <= 3 then
                tab(m, t)
            elseif what <= 6 and target then
                put(rnd(2) + 1, t, 5 + rnd(20), rnd(3))
            elseif what == 7 and onPlate[m] then
                down(onPlate[m], t)
                onPlate[m] = nil
            elseif what >= 8 and not onPlate[m] then
                local k = 1
                while mobOf[k] do
                    k = k + 1
                end
                up(k, m, t)
                onPlate[m] = k
            end
            fold(t + 0.06)
            for id in pairs({ [X] = true, [Y] = true }) do
                local plates, bare = 0, 0 -- a mob with no plate may be remembered: the open world, or the target
                for mob = 1, MOBS do
                    local k = onPlate[mob]
                    if k then
                        plates = plates + (expiry("nameplate" .. k, id) and 1 or 0)
                    elseif w == "guid" or mob == target then
                        bare = bare + 1
                    end
                end
                local count = ns.Facade.DebuffCount(id, ctl.now)
                if count and bare == 0 then
                    assert.are.equal(count, plates)
                    full = full + 1
                elseif count then
                    assert.is_true(plates <= count and count <= plates + bare)
                end
            end
            if target and onPlate[target] then
                assert.are.same((scan("target")), (scan("nameplate" .. onPlate[target])))
            end
            if onPlate[m] and rnd(4) == 1 then
                local before = scan("nameplate" .. onPlate[m])
                pick(m, ctl.now)
                fold(ctl.now)
                assert.are.same(before, (scan("target")))
                checked = checked + 1
            end
        end
        assert.is_true(full > 100 and checked > 100, full .. " " .. checked)
    end)
end)
