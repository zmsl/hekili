-- tests/Game/harness/observer_spec.lua (harness design §3.1 layer 4): each observer rule on a one-event true stream.
local world = require("Game.harness.world")
local entities = require("Game.harness.entities")
local observer = require("Game.harness.observer")
local behaviours = require("Game.harness.behaviours")
local scenarios = require("Game.harness.scenarios")
local fake = require("Game.State.helpers.fake_api")

describe("the observer", function()
    local W, us, mob

    -- A world with us (two weapons) attacking a mob that attacks us, and `n` party members.
    local function setup(n)
        W = world.new(7)
        us = W.add(entities.new({ guid = "Player-1", weapons = entities.weapons(22) }))
        mob = W.add(entities.new({ guid = "Creature-1", kind = "mob", weapons = { { 10, 14, 2 } } }))
        us.target, mob.target = mob, us
        for i = 1, n or 0 do
            W.add(entities.new({ guid = "Other-" .. i })).target = mob
        end
    end

    -- The stream's events from `from` on, as { t, ev, a1, a2, a3, a4, a5, src } (ops included).
    local function events(s, from)
        local out = {}
        for i = 1, s.n do
            if s.t[i] >= (from or 0) and not (s.ev[i] == "@usable" and s.t[i] == 0) then
                out[#out + 1] = { s.t[i], s.ev[i], s.a1[i], s.a2[i], s.a3[i], s.a4[i], s.a5[i], s.src[i] }
            end
        end
        return out
    end

    it("fires our swing, then its outcome on the target's plate and the target in the same ms", function()
        setup()
        local sw = W.emit({
            t = 5,
            kind = "swing",
            src = us,
            dst = mob,
            hand = 2,
            act = "WOUND",
            flag = "",
            amount = 30,
            speed = 2.5,
        })
        W.emit({
            t = 5.7,
            kind = "land",
            src = us,
            dst = mob,
            hand = 2,
            act = "WOUND",
            flag = "",
            amount = 30,
            school = 1,
            swing = sw,
        })
        local s = observer.observe(W)
        assert.are.same({
            { 5, "PLAYER_SWING", 2.5, 1, nil, nil, nil, 0 },
            { 5.7, "UNIT_COMBAT", "nameplate1", "WOUND", "", 30, 1, 1 },
            { 5.7, "UNIT_COMBAT", "target", "WOUND", "", 30, 1, 1 },
        }, events(s))
        local i = s.n -- the target's row, last
        assert.are.same({ "target", 2, 5 }, { s.a1[i], s.hand[i], s.swingT[i] })
    end)

    it("fires a hit on us for player, then targettarget while our target targets us; another's on partyN", function()
        setup(1)
        local other = W.ents[3]
        W.emit({
            t = 3,
            kind = "swing",
            src = mob,
            dst = us,
            hand = 1,
            act = "PARRY",
            flag = "",
            amount = 0,
            school = 1,
        })
        mob.target = other
        W.emit({
            t = 4,
            kind = "swing",
            src = mob,
            dst = us,
            hand = 1,
            act = "WOUND",
            flag = "",
            amount = 12,
            school = 1,
        })
        W.emit({
            t = 5,
            kind = "swing",
            src = mob,
            dst = other,
            hand = 1,
            act = "WOUND",
            flag = "",
            amount = 13,
            school = 1,
        })
        local got = events(observer.observe(W))
        assert.are.same({
            { 3, "UNIT_COMBAT", "player", "PARRY", "", 0, 1, 2 },
            { 3, "UNIT_COMBAT", "targettarget", "PARRY", "", 0, 1, 2 },
            { 4, "UNIT_COMBAT", "player", "WOUND", "", 12, 1, 2 },
            { 5, "UNIT_COMBAT", "party1", "WOUND", "", 13, 1, 2 },
        }, got)
    end)

    it("fires another source's outcome on our target's tokens; its casts with secret IDs, ours plain", function()
        setup(1)
        local other = W.ents[3]
        W.emit({ t = 2, kind = "cast", src = other, dst = mob, spell = "SECRET" })
        W.emit({ t = 2, kind = "spell", src = other, dst = mob, act = "WOUND", flag = "", amount = 37, school = 8 })
        W.emit({ t = 3, kind = "cast", src = us, dst = mob, spell = "DOT", cost = 10 })
        local got = events(observer.observe(W))
        assert.are.same({ 2, "UNIT_SPELLCAST_SUCCEEDED", "party1", fake.SECRET, fake.SECRET }, { unpack(got[1], 1, 5) })
        assert.are.same({ "nameplate1", 37, 8, 2 }, { got[2][3], got[2][6], got[2][7], got[2][8] })
        assert.are.same({ "target", 37, 8, 2 }, { got[3][3], got[3][6], got[3][7], got[3][8] })
        assert.are.same({ 3, "UNIT_SPELLCAST_SENT", "player" }, { got[4][1], got[4][2], got[4][3] }) -- SENT first
        assert.are.same({ 3, "UNIT_SPELLCAST_SUCCEEDED", "player" }, { got[6][1], got[6][2], got[6][3] }) -- after tt's
        assert.is_number(got[6][5])
    end)

    it(
        "fires a queued strike's frame: our swing, a WOUND 0 and our success in its rolled order, then no longer current, its wound 1 ms later",
        function()
            local orders = {}
            for order = 1, 2 do
                setup()
                W.emit({
                    t = 6,
                    kind = "strike",
                    src = us,
                    dst = mob,
                    hand = 1,
                    act = "WOUND",
                    flag = "",
                    amount = 80,
                    school = 1,
                    spell = "STRIKE",
                    speed = 2.2,
                    order = order, -- the behaviour's roll
                })
                local got = events(observer.observe(W))
                local o = {}
                for _, e in ipairs(got) do
                    o[#o + 1] = e[2] == "UNIT_COMBAT" and (e[3] .. e[6]) or e[2]
                end
                orders[order] = table.concat(o, " ")
                assert.are.same({ 6.001, "target", 80, 1 }, { got[#got][1], got[#got][3], got[#got][6], got[#got][8] })
            end
            local sent, ok =
                "UNIT_SPELLCAST_SENT UNIT_SPELLCAST_SENT ", "UNIT_SPELLCAST_SUCCEEDED UNIT_SPELLCAST_SUCCEEDED"
            assert.are.same({ -- SENT and the success each echoed on targettarget (our target targets us)
                sent .. ok .. " nameplate10 target0 PLAYER_SWING @current nameplate180 target80",
                sent .. "PLAYER_SWING nameplate10 target0 " .. ok .. " @current nameplate180 target80",
            }, orders)
        end
    )

    it("fires another player's strike frame as a WOUND 0 and its damage 1 ms later, with no cast", function()
        setup(1)
        W.emit({
            t = 6,
            kind = "strike",
            src = W.ents[3],
            dst = mob,
            hand = 1,
            act = "WOUND",
            flag = "",
            amount = 36,
            school = 1,
        })
        local got = events(observer.observe(W))
        assert.are.same({ 6, 6, 6.001, 6.001 }, { got[1][1], got[2][1], got[3][1], got[4][1] })
        assert.are.same({ 0, 0, 36, 36 }, { got[1][6], got[2][6], got[3][6], got[4][6] })
        assert.are.equal(4, #got)
    end)

    it("(bands) pushes our health to the library after a heal on us, as after a wound (L1666 b)", function()
        setup()
        W.emit({ t = 4, kind = "swing", src = mob, dst = us, hand = 1, act = "WOUND", amount = 300 })
        W.emit({ t = 6, kind = "spell", src = us, dst = us, act = "HEAL", amount = 120 })
        W.emit({ t = 7, kind = "spell", src = us, dst = us, act = "HEAL", amount = 500 })
        local got = {}
        for _, e in ipairs(events(observer.observe(W, setmetatable({ bands = true }, { __index = observer.DEFAULTS })))) do
            if e[2] == "@lhv" and e[4] == "player" then
                got[#got + 1] = table.concat({ e[1], e[3], tostring(e[5]), e[6], e[7] }, " ")
            end
        end
        assert.are.same({ "4 health nil 700 1000", "6 health nil 820 1000", "7 health nil 1000 1000" }, got)
    end)

    -- (review M3; lane B2 depends on it) the observer reads the world after it ran: a mob's push at a retarget before
    -- its first wound carries its prepull health (world.lua's snapshot), not its health at the fight's end
    it("(bands) a retarget to a mob not yet hit pushes its prepull health, then each wound's", function()
        setup()
        local mob2 = W.add(entities.new({ guid = "Creature-2", kind = "mob", weapons = { { 10, 14, 2 } } }))
        W.emit({ t = 1, kind = "prepull" })
        W.emit({ t = 2, kind = "spell", src = us, dst = mob, act = "WOUND", amount = 300 })
        us.target = mob2
        W.emit({ t = 5, kind = "target" })
        W.emit({ t = 8, kind = "spell", src = us, dst = mob2, act = "WOUND", amount = 400 })
        assert.are.equal(600, mob2.health) -- the world's end
        local got = {}
        for _, e in ipairs(events(observer.observe(W, setmetatable({ bands = true }, { __index = observer.DEFAULTS })))) do
            if e[2] == "@lhvPrime" or (e[2] == "@lhv" and e[4] == "target") then
                got[#got + 1] = table.concat({ e[1], e[2], tostring(e[6]) }, " ")
            end
        end
        assert.are.same({
            "1.1 @lhvPrime nil",
            "1.1 @lhv 1000",
            "2 @lhv 700",
            "5 @lhvPrime nil",
            "5 @lhv 1000",
            "8 @lhv 600",
        }, got)
    end)

    -- (x5-hmt3 review Minor 2) UnitIsDead("target") follows the target: after our target's death the next target event
    -- to a live mob clears `@dead target`; a target event back to the corpse keeps it
    it("clears our dead target's @dead at a target event to a live mob, not to the corpse", function()
        local function deads(toCorpse)
            setup()
            local mob2 = W.add(entities.new({ guid = "Creature-2", kind = "mob" }))
            W.t = 2
            W.emit({ kind = "spell", src = us, dst = mob, act = "WOUND", amount = 2e9 })
            us.target = toCorpse and mob or mob2
            W.emit({ t = 3, kind = "target" })
            local got = {}
            for _, e in ipairs(events(observer.observe(W, observer.DEFAULTS))) do
                if e[2] == "@dead" and e[3] == "target" then
                    got[#got + 1] = e[1] .. " " .. tostring(e[4])
                end
            end
            return got
        end
        assert.are.same({ "2.002 true", "3 nil" }, deads(false))
        assert.are.same({ "2.002 true" }, deads(true))
    end)

    -- (integration design 5.4, lane B4) the unmeasured knobs: the displayed power ahead of or behind the pool by one
    -- regen tick; the display shows a spend before or after its cast event; off, the stream is today's
    it("(bands) bandLead moves the shown power a tick, spendFirst a spend against its cast event", function()
        setup()
        us.power = 50
        W.emit({ t = 1, kind = "prepull" })
        W.emit({ t = 2, kind = "regen", src = us, pt = us.pt, rage = 10 })
        W.emit({ t = 3, kind = "cast", src = us, spell = "INSTANT", cost = 20 })
        W.emit({ t = 5, kind = "regen", src = us, pt = us.pt, rage = 10 })
        local function stream(knobs)
            knobs.bands = true
            local o = observer.observe(W, setmetatable(knobs, { __index = observer.DEFAULTS }))
            local power, done = {}, nil
            for _, e in ipairs(events(o, 2)) do
                if e[2] == "@lhv" and e[3] == "power" then
                    power[#power + 1] = ("%g:%g"):format(e[1], e[6])
                elseif e[2] == "UNIT_SPELLCAST_SUCCEEDED" and e[3] == "player" then
                    done = ("%g"):format(e[1])
                end
            end
            return table.concat(power, " ") .. " cast " .. done
        end
        assert.are.equal("2:60 3:40 5:50 cast 3", stream({}))
        assert.are.equal("2:70 3:50 5:60 cast 3", stream({ bandLead = 1 }))
        assert.are.equal("2:50 3:30 5:40 cast 3", stream({ bandLead = -1 }))
        assert.are.equal("2:60 3:40 5:50 cast 3.05", stream({ spendFirst = 0.05 }))
        assert.are.equal("2:60 3:60 3.05:40 5:50 cast 3", stream({ spendFirst = -0.05 }))
        assert.are.equal(" cast 3", stream({ bandPower = false }))
    end)

    -- (lane B4 review I4) unmeasured: the display ahead of the success of a cast that gains
    it("(bands) gainFirst puts a gaining cast's success after the shown gain; no other cast moves", function()
        setup()
        us.power = 5
        W.emit({ t = 2, kind = "cast", src = us, spell = "INSTANT" })
        W.emit({ t = 2, kind = "gain", src = us, rage = 40 })
        W.emit({ t = 4, kind = "cast", src = us, spell = "INSTANT" })
        local function stream(knobs)
            local o = observer.observe(W, setmetatable(knobs, { __index = observer.DEFAULTS }))
            local rows = {}
            for _, e in ipairs(events(o, 1)) do
                if e[2] == "@lhv" and e[3] == "power" then
                    rows[#rows + 1] = ("%g:%g"):format(e[1], e[6])
                elseif e[2] == "UNIT_SPELLCAST_SUCCEEDED" and e[3] == "player" then
                    rows[#rows + 1] = ("cast %g"):format(e[1])
                end
            end
            return table.concat(rows, " ")
        end
        assert.are.equal("cast 2 2:45 cast 4", stream({ bands = true }))
        assert.are.equal("2:45 cast 2.05 cast 4", stream({ bands = true, gainFirst = 0.05 }))
        assert.are.equal("cast 2 cast 4", stream({ gainFirst = 0.05 })) -- only with bands
    end)

    -- (lane B4 re-review H2) what the bars do not show, and what the cast only gives back, leads no success
    it("(bands) gainFirst leaves a cast whose gain is a point or its refund", function()
        local function success(gains)
            setup()
            W.emit({ t = 2, kind = "cast", src = us, spell = "INSTANT" })
            for _, g in ipairs(gains) do
                g.t, g.kind, g.src = 2, "gain", us
                W.emit(g)
            end
            local k = setmetatable({ bands = true, gainFirst = 0.05 }, { __index = observer.DEFAULTS })
            for _, e in ipairs(events(observer.observe(W, k), 1)) do
                if e[2] == "UNIT_SPELLCAST_SUCCEEDED" and e[3] == "player" then
                    return ("%g"):format(e[1])
                end
            end
        end
        assert.are.equal("2", success({ { pt = 4, rage = 1 } }))
        assert.are.equal("2", success({ { rage = 8, refund = true } }))
        assert.are.equal("2.05", success({ { pt = 4, rage = 1 }, { pt = 3, rage = 25 } }))
        assert.are.equal("2.05", success({ { pt = 0, rage = 80 } }))
    end)

    it("(bands) the world marks an avoided press's refund", function()
        setup()
        us.pressing = { refund = 0.8, cost = 10 }
        W.rollOutcome = function()
            return "MISS", ""
        end
        W.hit(us, mob, 5, 1)
        local g = W.truth[#W.truth - 1]
        assert.are.same({ "gain", 8, true }, { g.kind, g.rage, g.refund })
    end)

    it("fires the on-swing proc as a school-32 wound on the target and a heal on us, same ms", function()
        setup()
        W.emit({ t = 7.002, kind = "proc", src = us, dst = mob, act = "WOUND", amount = 36, school = 32 })
        local got = events(observer.observe(W))
        assert.are.same({ "nameplate1", "WOUND", 36, 32 }, { got[1][3], got[1][4], got[1][6], got[1][7] })
        assert.are.same({ "target", "WOUND", 36, 32 }, { got[2][3], got[2][4], got[2][6], got[2][7] })
        assert.are.same({ "player", "HEAL", 36, 1 }, { got[3][3], got[3][4], got[3][6], got[3][7] })
        assert.are.same({ "targettarget", "HEAL" }, { got[4][3], got[4][4] })
        assert.are.equal(7.002, got[4][1])
    end)

    it("fires the avoid our swing rolled in its ms (at its share), and lands our hands at their lags", function()
        setup()
        mob.health = 1e9
        behaviours.melee({ land = observer.lag(), sameMs = observer.DEFAULTS.sameMs })(W, us)
        W.run(3600)
        local rolled, swings, sameMs = 0, 0, 0
        for _, ev in ipairs(W.truth) do
            if ev.kind == "swing" then
                swings, rolled = swings + 1, rolled + (ev.sameMs and 1 or 0)
            end
        end
        local s = observer.observe(W)
        for i = 1, s.n do
            sameMs = sameMs + (s.src[i] == 3 and s.a1[i] == "target" and 1 or 0)
        end
        assert.are.equal(rolled, sameMs)
        assert.is_true(math.abs(sameMs / swings - 3 / 87) < 0.01, "same-ms share " .. sameMs / swings)
        local lag, main, own, mref = observer.lag(), {}, 0, 0
        local n = 1500
        for k = 1, n do -- a main swing, then an off swing 0.3 s later
            local t = 4000 + k * 2.5
            local d = lag(W, us, 1, t)
            us.lastSwing[1], us.landAt[1], main[#main + 1] = t, t + d, d
            d = lag(W, us, 2, t + 0.3)
            if math.abs(d - 0.703) < 0.03 then
                own = own + 1
            elseif math.abs(0.3 + d - 1.686) < 0.03 then
                mref = mref + 1
            end
        end
        table.sort(main)
        assert.is_true(math.abs(main[n / 2] - 0.474) < 0.01, "main median " .. main[n / 2])
        assert.is_true(math.abs(own / n - observer.DEFAULTS.off.pOwn) < 0.05, "off own share")
        assert.is_true(math.abs(mref / n - observer.DEFAULTS.off.pMain) < 0.05, "off main-reference share")
    end)

    -- L2263: both captures' off hand (2.5 s) landed every row before its next swing; a hasted off hand (Fury's 1.13 s)
    -- must too, or the belief's swing window (capped at the period) closes first and the row pairs with the next swing
    it(
        "lands an off-hand row before that hand's next swing: a lag at or past the period it is given falls back",
        function()
            setup()
            local lag, late, own = observer.lag(), 0, 0
            us.lastSwing, us.landAt = { 0, 0 }, { 0, 0 } -- behaviours.melee's per-hand clocks
            for k = 1, 1500 do -- a main swing, then an off swing 0.25 s later, the off hand hasted to 1.13 s
                local t = 10 + k * 2.5
                us.lastSwing[1], us.landAt[1] = t, t + lag(W, us, 1, t)
                local d = lag(W, us, 2, t + 0.25, 1.13)
                late = late + (d >= 1.13 and 1 or 0)
                own = own + (math.abs(d - 0.703) < 0.03 and 1 or 0)
            end
            assert.are.equal(0, late)
            assert.is_true(own > 1500 * 0.9, "the late main-reference rows land at the own lag: " .. own)
        end
    )

    it("answers usability from our true power: a gain flips it a knob's delay later, our spend at once", function()
        setup()
        local land = { t = 4, kind = "land", src = us, dst = mob, hand = 1, act = "WOUND", flag = "", amount = 40 }
        land.school, land.swing, land.rage = 1, { t = 3.5 }, 12
        W.emit(land)
        W.emit({ t = 5, kind = "cast", src = us, dst = mob, spell = "CAST", cost = 10 })
        local got = events(observer.observe(W, setmetatable({ usable = true }, { __index = observer.DEFAULTS })), 1)
        local cast, dot = observer.COSTS[1][1], observer.COSTS[3][1]
        assert.are.same({
            { 4, "UNIT_COMBAT", "nameplate1", "WOUND", "", 40, 1, 1 },
            { 4, "UNIT_COMBAT", "target", "WOUND", "", 40, 1, 1 },
            { 4, "@truth", 12, nil, nil, nil, nil, 0 },
            { 4.1, "@usable", cast, 1, nil, nil, nil, 0 },
            { 4.1, "@usable", dot, 1, nil, nil, nil, 0 },
            { 4.1, "SPELL_UPDATE_USABLE", nil, nil, nil, nil, nil, 0 },
            { 5, "UNIT_SPELLCAST_SENT", "player", "Mob", "Cast-1", observer.SPELLS.CAST, nil, 0 },
            { 5, "UNIT_SPELLCAST_SENT", "targettarget", "Mob", "Cast-1", observer.SPELLS.CAST, nil, 0 },
            { 5, "UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", observer.SPELLS.CAST, nil, nil, 0 },
            { 5, "UNIT_SPELLCAST_SUCCEEDED", "targettarget", "Cast-1", observer.SPELLS.CAST, nil, nil, 0 },
            { 5, "@truth", 2, nil, nil, nil, nil, 0 },
            { 5, "@usable", cast, 2, nil, nil, nil, 0 },
            { 5, "@usable", dot, 2, nil, nil, nil, 0 },
            { 5, "SPELL_UPDATE_USABLE", nil, nil, nil, nil, nil, 0 },
        }, got)
    end)

    -- OVERDUE trace (viewer-lag arms): our next cast pressed at the last one's true end, inside that one's cast-event
    -- latency, is heard after the last one's late success and stop (the client hears our casts in order), and its bar
    -- stays up; red before: its START came first and the late `@casting` nil cleared its bar
    it("hears our next hard cast after the last one's late success and stop, its bar kept", function()
        setup()
        W.emit({ t = 1, kind = "castStart", src = us, spell = "CAST", ends = 2.5, gcd = 1.5 })
        W.emit({ t = 2.5, kind = "cast", src = us, dst = mob, spell = "CAST", hard = true, jitter = 0.2 })
        W.emit({ t = 2.6, kind = "castStart", src = us, spell = "CAST", ends = 4.1, gcd = 1.5 })
        W.emit({ t = 4.1, kind = "cast", src = us, dst = mob, spell = "CAST", hard = true })
        local order, bar = {}, "none"
        for _, e in ipairs(events(observer.observe(W), 2)) do
            if e[3] == "player" and e[2]:find("^UNIT_SPELLCAST_") and e[2] ~= "UNIT_SPELLCAST_SENT" then
                order[#order + 1] = ("%s %s %g"):format(e[2]:sub(16), e[4], e[1])
            elseif e[2] == "@casting" and e[1] < 4 then
                bar = e[3] and ("%g-%g"):format(e[3] / 1000, e[4] / 1000) or "none"
            end
        end
        assert.are.same({
            "SUCCEEDED Cast-1 2.7",
            "STOP Cast-1 2.7",
            "START Cast-2 2.7",
            "SUCCEEDED Cast-2 4.1",
            "STOP Cast-2 4.1",
        }, order)
        assert.are.equal("2.6-4.1", bar) -- the truth's bar times
    end)

    -- a world without cast latency hears every cast at its own time, whatever its row order (hunter turret worlds emit
    -- a cast row later than a following row); red before: the instant's time held the next START back to it
    it("hears a cast at its own time in a world without cast latency, whatever the row order", function()
        setup()
        W.emit({ t = 3, kind = "cast", src = us, dst = mob, spell = "CAST" })
        W.emit({ t = 2.9, kind = "castStart", src = us, spell = "CAST", ends = 4.4 })
        local order = {}
        for _, e in ipairs(events(observer.observe(W), 2)) do
            if e[3] == "player" and e[2]:find("^UNIT_SPELLCAST_") and e[2] ~= "UNIT_SPELLCAST_SENT" then
                order[#order + 1] = ("%s %s %g"):format(e[2]:sub(16), e[4], e[1])
            end
        end
        assert.are.same({ "START Cast-2 2.9", "SUCCEEDED Cast-1 3" }, order)
    end)

    -- HARNESS-ORDER (L2186): under castJitter (the viewer-lag arms) our cast's own results are heard no earlier than its
    -- late success (live: a cast's results never before its success, memory forever-cp-event-timing); without latency
    -- every row stays at its truth time. Red before: the results came at the truth time, up to 0.3 s before the success.
    describe("under cast latency, our cast's own results", function()
        -- An instant at t = 3 (cost 10, cooldown 8, the GCD 1.5; late by `jitter`) and the rows `frame()` gives its truth
        -- frame, observed under `knobs` (stepped to 2.9 before them, as the loop does) and then to each of `steps`:
        -- "event@t" for each event `keep` names.
        local function heard(jitter, frame, keep, knobs, steps, castx)
            setup()
            us.power, us.power0 = 20, 20 -- the usability answers' first view: power0
            local obs = observer.new(W, setmetatable(knobs or {}, { __index = observer.DEFAULTS }))
            obs.step(2.9)
            local cast = {
                t = 3,
                kind = "cast",
                src = us,
                dst = mob,
                spell = "CAST",
                cost = 10,
                cd = 8,
                gcd = 1.5,
                jitter = jitter,
            }
            for key, v in pairs(castx or {}) do -- the cast's own variants: hard, chanEnds, held
                cast[key] = v
            end
            W.emit(cast)
            for _, r in ipairs(frame and frame() or {}) do
                r.t = 3
                W.emit(r)
            end
            -- the lag arms' world knob (loop.lua), set after the rows (its draw would replace the row's `jitter`)
            W.castJitter = jitter and 0.3
            for _, t in ipairs(steps or { math.huge }) do
                obs.step(t)
            end
            local out = {}
            for _, e in ipairs(events(obs.s, 1)) do
                local name = e[2] .. (e[2]:sub(1, 1) == "@" and ":" .. tostring(e[3]) or "")
                if keep[e[2]] and not (e[2]:find("^UNIT_SPELLCAST") and e[3] ~= "player") then
                    out[#out + 1] = ("%s@%g"):format(name, e[1])
                end
            end
            return table.concat(out, " ")
        end
        local SUCC = "UNIT_SPELLCAST_SUCCEEDED"

        it("hears the proc aura it applies on us and its form after the success", function()
            local function frame()
                return {
                    { kind = "aura", dst = us, aura = 777, stacks = 1, expires = 13, duration = 10 },
                    { kind = "form", form = 1 },
                }
            end
            local keep = { [SUCC] = true, UNIT_AURA = true, ["@aura"] = true, ["@form"] = true }
            assert.are.equal("UNIT_SPELLCAST_SUCCEEDED@3 @aura:player@3 UNIT_AURA@3 @form:1@3", heard(nil, frame, keep))
            assert.are.equal(
                "UNIT_SPELLCAST_SUCCEEDED@3.2 @aura:player@3.2 UNIT_AURA@3.2 @form:1@3.2",
                heard(0.2, frame, keep)
            )
        end)

        it("shows its spend and gain after the success; the metrics' truth stays at the truth time", function()
            local function frame()
                return { { kind = "gain", src = us, rage = 4 } }
            end
            local keep = { [SUCC] = true, ["@power"] = true, ["@truth"] = true }
            local knobs = function()
                return { plainPower = { [1] = "always" } }
            end
            assert.are.equal(
                "UNIT_SPELLCAST_SUCCEEDED@3 @power:1@3 @truth:10@3 @power:1@3 @truth:14@3",
                heard(nil, frame, keep, knobs())
            )
            assert.are.equal(
                "@truth:10@3 @truth:14@3 UNIT_SPELLCAST_SUCCEEDED@3.2 @power:1@3.2 @power:1@3.2",
                heard(0.2, frame, keep, knobs())
            )
        end)

        it("flips the usable answers its spend and its proc move after the success, stepping too", function()
            local function frame()
                W.procUp = true -- the world's proc, in the cast's truth frame (the answer below reads the world)
                return {}
            end
            local keep = { [SUCC] = true, ["@usable"] = true }
            local knobs = function()
                return {
                    usable = {
                        {
                            observer.SPELLS.STRIKE,
                            function(_, _, p)
                                return p >= 15, p < 15
                            end,
                        },
                        {
                            observer.SPELLS.DOT,
                            function(W2)
                                return W2.procUp == true, false
                            end,
                        },
                    },
                }
            end
            local want = "UNIT_SPELLCAST_SUCCEEDED@%s @usable:%d@%s @usable:%d@%s"
            local strike, dot = observer.SPELLS.STRIKE, observer.SPELLS.DOT
            assert.are.equal(want:format(3, strike, 3, dot, 3), heard(nil, frame, keep, knobs()))
            -- a poll inside the latency window answers nothing of the cast's yet; the next one, from the success on
            assert.are.equal(
                want:format(3.2, strike, 3.2, dot, 3.2),
                heard(0.2, frame, keep, knobs(), { 3.1, math.huge })
            )
        end)

        -- HARNESS-2 (T3): a spend heard inside ANOTHER late cast's window still tells its short flips (every content
        -- answer prices the heard pool); usable / unusable flips wait for the window's end. Red before: nothing was
        -- told at 3.2, the belief read the stale usable answer through the window.
        it("tells a heard spend's short flips inside another cast's window", function()
            setup()
            us.power, us.power0 = 20, 20
            local strike = observer.SPELLS.STRIKE
            local obs = observer.new(
                W,
                setmetatable({
                    usable = {
                        {
                            strike,
                            function(_, _, p)
                                return p >= 15, p < 15
                            end,
                        },
                    },
                }, { __index = observer.DEFAULTS })
            )
            obs.step(2.9)
            -- A at 3 (cost 10, heard 3.2); B pressed at 3.1 (heard 3.4: its window 3.1-3.4 holds A's heard spend)
            W.emit({ t = 3, kind = "cast", src = us, dst = mob, spell = "CAST", cost = 10, gcd = 1.5, jitter = 0.2 })
            W.emit({ t = 3.1, kind = "cast", src = us, dst = mob, spell = "CAST", cost = 0, jitter = 0.3 })
            W.castJitter = 0.3
            obs.step(math.huge)
            local out = {}
            for _, e in ipairs(events(obs.s, 1)) do
                if e[2] == "@usable" then
                    out[#out + 1] = ("%d:%d@%g"):format(e[3], e[4], e[1])
                end
            end
            assert.are.same({ strike .. ":2@3.2" }, out)
        end)

        -- Review F1: a short flip the window's own unheard result causes (a world-read cost rising on its proc) is not
        -- told before its success, at a poll inside the window or later.
        it("holds a short flip the window's own cast result causes until its success", function()
            local function frame()
                W.procUp = true -- the world's result of the cast (the answer's cost reads it)
                return {}
            end
            local knobs = function()
                return {
                    usable = {
                        {
                            observer.SPELLS.STRIKE,
                            function(W2, _, p)
                                local cost = W2.procUp and 25 or 5
                                return p >= cost, p < cost
                            end,
                        },
                    },
                }
            end
            local keep = { [SUCC] = true, ["@usable"] = true }
            assert.are.equal(
                "UNIT_SPELLCAST_SUCCEEDED@3.2 @usable:" .. observer.SPELLS.STRIKE .. "@3.2",
                heard(0.2, frame, keep, knobs(), { 3.1, math.huge })
            )
        end)

        it("hears its damage on the target after the success", function()
            local function frame()
                return { { kind = "spell", src = us, dst = mob, act = "WOUND", amount = 20, school = 1 } }
            end
            local keep = { [SUCC] = true, UNIT_COMBAT = true }
            assert.are.equal("UNIT_SPELLCAST_SUCCEEDED@3 UNIT_COMBAT@3 UNIT_COMBAT@3", heard(nil, frame, keep))
            assert.are.equal("UNIT_SPELLCAST_SUCCEEDED@3.2 UNIT_COMBAT@3.2 UNIT_COMBAT@3.2", heard(0.2, frame, keep))
        end)

        -- the row kinds a cast makes in its own frame beyond the first five (review I2): each heard at the success
        for _, c in ipairs({
            { "totem", "PLAYER_TOTEM_UPDATE", { kind = "totem", slot = 1, start = 3, duration = 6 } },
            { "item", "@itemCount", { kind = "item", item = 5, count = 2 } },
            { "pet", "UNIT_PET", { kind = "pet", up = true, pt = 0, petPower = 5 } },
            { "petPower", "@petPower", { kind = "petPower", petPower = 4 } },
            { "stealthed", "UPDATE_STEALTH", { kind = "stealthed", on = true } },
        }) do
            it("hears its " .. c[1] .. " row after the success", function()
                local keep = { [SUCC] = true, [c[2]] = true }
                local function frame()
                    c[3].src = c[1] ~= "stealthed" and us or nil -- `us` is new in each run
                    return { c[3] }
                end
                -- the row's time and the success's, whichever the stream lists first
                local function times(jitter)
                    local out = {}
                    for tok in heard(jitter, frame, keep):gmatch("%S+") do
                        local name, at = tok:match("^(.-)@([%d.]+)$")
                        out[name:gsub(":.*", "")] = at
                    end
                    return out
                end
                assert.are.same({ [SUCC] = "3", [c[2]] = "3" }, times(nil))
                assert.are.same({ [SUCC] = "3.2", [c[2]] = "3.2" }, times(0.2))
            end)
        end

        -- review M3: the hard-cast, channel and held-cooldown branches (the success, its stop, the channel start, the
        -- held read) all wait for the late success too
        it("hears a hard cast's stop, a channel's start and a held cooldown's read at the late success", function()
            local keep = {
                UNIT_SPELLCAST_STOP = true,
                UNIT_SPELLCAST_CHANNEL_START = true,
                SPELL_UPDATE_COOLDOWN = true,
                [SUCC] = true,
            }
            assert.are.equal(
                "UNIT_SPELLCAST_SUCCEEDED@3.2 UNIT_SPELLCAST_STOP@3.2",
                heard(0.2, nil, keep, nil, nil, { hard = true, cd = 0 })
            )
            assert.are.equal(
                "UNIT_SPELLCAST_CHANNEL_START@3.2 UNIT_SPELLCAST_SUCCEEDED@3.2",
                heard(0.2, nil, keep, nil, nil, { chanEnds = 6, cd = 0 })
            )
            assert.are.equal(
                "UNIT_SPELLCAST_SUCCEEDED@3.2 SPELL_UPDATE_COOLDOWN@3.2",
                heard(0.2, nil, keep, nil, nil, { held = 8, cd = 0 })
            )
            -- its release (the held cooldown starts: a cooldown row of ours in the frame)
            local function release()
                return { { kind = "cooldown", src = us, ids = { observer.SPELLS.CAST }, cd = 5 } }
            end
            assert.are.equal(
                "UNIT_SPELLCAST_SUCCEEDED@3.2 @cooldown@3.2 @cooldown@8",
                (heard(0.2, release, { [SUCC] = true, ["@cooldown"] = true }, nil, nil, { cd = 0 }):gsub(":%d+", ""))
            )
        end)

        -- the L2190 lag flicker (lag-order-report.md): the cooldown's rise heard before the success left the belief
        -- with the cooldown but not the spend for a poll; the GCD row stays the truth's (its end must not pass the next)
        it("rises its cooldown at the success (start and end the truth's), the GCD at the truth", function()
            local keep = { [SUCC] = true, ["@cooldown"] = true, SPELL_UPDATE_COOLDOWN = true }
            local cast, gcd = observer.SPELLS.CAST, 61304
            local function knobs()
                return { gcdSpell = gcd }
            end
            -- no `order` on the cast: the GCD's rise follows the success
            local want = "UNIT_SPELLCAST_SUCCEEDED@%s @cooldown:%d@%s SPELL_UPDATE_COOLDOWN@%s @cooldown:%d@3"
                .. " SPELL_UPDATE_COOLDOWN@3 @cooldown:%d@4.5 @cooldown:%d@11 SPELL_UPDATE_COOLDOWN@11"
            assert.are.equal(want:format(3, cast, 3, 3, gcd, gcd, cast), heard(nil, nil, keep, knobs()))
            local got = heard(0.2, nil, keep, knobs())
            -- sorted by time: the truth GCD at 3 before the late success
            assert.are.equal(
                (
                    "@cooldown:%d@3 SPELL_UPDATE_COOLDOWN@3 UNIT_SPELLCAST_SUCCEEDED@3.2 @cooldown:%d@3.2"
                    .. " SPELL_UPDATE_COOLDOWN@3.2 @cooldown:%d@4.5 @cooldown:%d@11 SPELL_UPDATE_COOLDOWN@11"
                ):format(gcd, cast, gcd, cast),
                got
            )
            -- never on the plain oracle (loop.lua's self-check: its believed power and debuffs the truth's at each tick)
            local plain =
                observer.new(W, setmetatable({ gcdSpell = gcd, plain = true }, { __index = observer.DEFAULTS }))
            plain.step(math.huge)
            local s, rise = plain.s, nil
            for i = 1, s.n do
                if s.ev[i] == "@cooldown" and s.a1[i] == cast and s.a3[i] == 8 then
                    rise = { s.t[i], s.a2[i] }
                end
            end
            assert.are.same({ 3, 3 }, rise)
            -- a reset in its frame (a proc's: W.resetCooldown) is heard with it too, the rise and end it supersedes gone
            local function reset()
                return { { kind = "cdreset", src = us, ids = { cast } } }
            end
            keep = { [SUCC] = true, ["@cooldown"] = true }
            assert.are.equal("UNIT_SPELLCAST_SUCCEEDED@3 @cooldown:1001@3", heard(nil, reset, keep))
            assert.are.equal("UNIT_SPELLCAST_SUCCEEDED@3.2 @cooldown:1001@3.2", heard(0.2, reset, keep))
        end)
    end)

    it(
        "reads the weapon damage cache out of combat only: before the pull and at the stop, not at a form change",
        function()
            setup()
            W.emit({ t = 1.5, kind = "prepull" })
            W.emit({ t = 2, kind = "pull" })
            us.dmgMult = 1.2 -- a damage buff in combat: no read until the stop
            W.emit({ t = 3, kind = "form", form = 1 })
            W.emit({ t = 9, kind = "stop" })
            local damage, form = {}, nil
            local s = observer.observe(W)
            for i = 1, s.n do
                if s.ev[i] == "@damage" then
                    damage[#damage + 1] = { s.t[i], s.a2[i] }
                elseif s.ev[i] == "UPDATE_SHAPESHIFT_FORM" then
                    form = s.t[i]
                end
            end
            assert.are.same({ { 1.5, 50 }, { 9, 60 } }, damage)
            assert.are.equal(3, form)
        end
    )

    -- (L972) lostAvoid: only our presses' avoid rows on others (the world's `spell` outcomes, W.hit) are dropped; our
    -- landed spell, our swing's avoid (`land`) and the mob's avoid of us still come; plain: all come
    it("lostAvoid drops only our presses' avoid rows on others", function()
        setup()
        local function spell(t, src, dst, act)
            W.emit({ t = t, kind = "spell", src = src, dst = dst, act = act, flag = "", amount = 0, school = 1 })
        end
        spell(2, us, mob, "MISS")
        spell(3, us, mob, "WOUND")
        spell(4, us, mob, "DODGE")
        spell(5, mob, us, "PARRY")
        local sw = W.emit({ t = 6, kind = "swing", src = us, dst = mob, hand = 2, speed = 2.5 })
        W.emit({
            t = 6.5,
            kind = "land",
            src = us,
            dst = mob,
            hand = 2,
            act = "DODGE",
            flag = "",
            school = 1,
            swing = sw,
        })
        local function rows(k)
            local s, out = observer.observe(W, setmetatable(k, { __index = observer.DEFAULTS })), {}
            for i = 1, s.n do
                if s.ev[i] == "UNIT_COMBAT" and (s.a1[i] == "target" or s.a1[i] == "player") then
                    out[#out + 1] = s.t[i] .. " " .. s.a1[i] .. " " .. s.a2[i]
                end
            end
            return table.concat(out, ", ")
        end
        assert.are.equal("3 target WOUND, 5 player PARRY, 6.5 target DODGE", rows({ lostAvoid = true }))
        local all = "2 target MISS, 3 target WOUND, 4 target DODGE, 5 player PARRY, 6.5 target DODGE"
        assert.are.equal(all, rows({}))
        assert.are.equal(all, rows({ lostAvoid = true, plain = true }))
    end)

    it("makes the target's auras raise in combat, and answers UnitIsUnit secret under its knob", function()
        setup()
        W.emit({ t = 1.5, kind = "prepull" })
        W.emit({ t = 2, kind = "pull" })
        W.emit({ t = 9, kind = "stop" })
        local k = setmetatable({ secretUnitIs = true }, { __index = observer.DEFAULTS })
        local s = observer.observe(W, k)
        local aura, unitIs = {}, nil
        for i = 1, s.n do
            if s.ev[i] == "@auraError" then
                aura[#aura + 1] = { s.t[i], s.a1[i], s.a2[i] }
            elseif s.ev[i] == "@unitIs" and s.a1[i] == "nameplate1target" then
                unitIs = s.a2[i]
            end
        end
        assert.are.same({ { 2, "target", true }, { 9, "target", false } }, aura)
        assert.is_true(rawequal(fake.SECRET, unitIs))
    end)

    it("hides our own auras in combat under secretPlayerAuras (FR-1), never on the plain oracle", function()
        local function errors(k)
            setup()
            W.emit({ t = 1.5, kind = "prepull" })
            W.emit({ t = 2, kind = "pull" })
            W.emit({ t = 9, kind = "stop" })
            local s, out = observer.observe(W, setmetatable(k, { __index = observer.DEFAULTS })), {}
            for i = 1, s.n do
                if s.ev[i] == "@auraError" and s.a1[i] == "player" then
                    out[#out + 1] = { s.t[i], s.a2[i] }
                end
            end
            return out
        end
        assert.are.same({ { 2, true }, { 9, false } }, errors({ secretPlayerAuras = true }))
        assert.are.same({}, errors({})) -- the default: our auras plain in combat (today's stream)
        assert.are.same({}, errors({ secretPlayerAuras = true, plain = true }))
    end)

    it("shares one meter group between our hit swing and its proc in the same frame (DM §2)", function()
        setup()
        W.emit({ t = 5, kind = "swing", src = us, dst = mob, hand = 1, act = "WOUND", flag = "", amount = 30 })
        W.emit({ t = 5, kind = "proc", src = us, dst = mob, act = "WOUND", amount = 9, school = 32 })
        local s = observer.observe(W, setmetatable({ meter = true }, { __index = observer.DEFAULTS }))
        local n = 0
        for i = 1, s.n do
            if s.ev[i] == "DAMAGE_METER_COMBAT_SESSION_UPDATED" and s.a1[i] == 0 and s.a2[i] == 200 then
                n = n + 1
            end
        end
        assert.are.equal(1, n)
    end)

    it(
        "fires a @viewer edge 3-5 ms after an aura of ours under k.viewer (providers spec §4.2); a partner's none",
        function()
            setup(1)
            local partner = W.ents[3]
            W.emit({ t = 3, kind = "aura", dst = us, aura = 77, stacks = 1, expires = 13, duration = 10 })
            W.emit({ t = 4, kind = "aura", dst = partner, aura = 77, stacks = 1, expires = 14, duration = 10 })
            local s = observer.observe(W, setmetatable({ viewer = true }, { __index = observer.DEFAULTS }))
            local got = {}
            for i = 1, s.n do
                if s.ev[i] == "@viewer" then
                    got[#got + 1] = { s.t[i], s.a1[i], s.a2[i], s.a3[i] }
                end
            end
            assert.are.equal(1, #got)
            assert.is_true(got[1][1] >= 3.003 - 1e-9 and got[1][1] <= 3.005 + 1e-9)
            assert.are.same({ "player", 77, true }, { got[1][2], got[1][3], got[1][4] })
        end
    )

    it(
        'a @viewer edge carries its source: ours (no src, or us) "player", a partner\'s copy on our target "party1"',
        function()
            setup(1)
            local partner = W.ents[3]
            W.emit({ t = 3, kind = "aura", src = us, dst = mob, aura = 77, stacks = 1, expires = 13, duration = 10 })
            W.emit({
                t = 4,
                kind = "aura",
                src = partner,
                dst = mob,
                aura = 77,
                stacks = 1,
                expires = 14,
                duration = 10,
            })
            W.emit({ t = 5, kind = "aura", dst = us, aura = 9078, stacks = 1, expires = 15, duration = 10 })
            local s = observer.observe(W, setmetatable({ viewer = true }, { __index = observer.DEFAULTS }))
            local got = {}
            for i = 1, s.n do
                if s.ev[i] == "@viewer" then
                    got[#got + 1] = { s.a1[i], s.a2[i], s.a4[i] }
                end
            end
            assert.are.same(
                { { "target", 77, "player" }, { "target", 77, "party1" }, { "player", 9078, "player" } },
                got
            )
        end
    )

    it("a (unit, aura)'s @viewer edges keep their world order: a set and a clear at one instant (review I1)", function()
        setup(0)
        for i = 0, 19 do -- each instant: the aura set, then cleared (a proc consumed in its own frame)
            W.emit({ t = 3 + i, kind = "aura", dst = us, aura = 77, stacks = 1, expires = 13 + i, duration = 10 })
            W.emit({ t = 3 + i, kind = "aura", dst = us, aura = 77, stacks = 0, expires = 0, duration = 0 })
        end
        local s = observer.observe(W, setmetatable({ viewer = true }, { __index = observer.DEFAULTS }))
        local got = {}
        for i = 1, s.n do
            if s.ev[i] == "@viewer" then
                got[#got + 1] = s.a3[i]
            end
        end
        assert.are.equal(40, #got)
        for i = 1, 40, 2 do
            assert.are.same({ true, false }, { got[i], got[i + 1] }, "pair " .. (i + 1) / 2)
        end
    end)

    it("under k.viewer our target change re-reads the target items: a retarget, then the new target's auras", function()
        setup(0)
        local mob2 = W.add(entities.new({ guid = "Creature-2", kind = "mob", weapons = { { 10, 14, 2 } } }))
        W.emit({ t = 3, kind = "aura", dst = mob2, aura = 77, stacks = 1, expires = 30, duration = 27 })
        W.at(5, function()
            us.target = mob2
            W.emit({ kind = "target" })
        end)
        W.run(6)
        local s = observer.observe(W, setmetatable({ viewer = true }, { __index = observer.DEFAULTS }))
        local got = {}
        for i = 1, s.n do
            if s.ev[i] == "@viewerRetarget" or (s.ev[i] == "@viewer" and s.t[i] > 5) then
                got[#got + 1] = { s.ev[i], s.a1[i], s.a2[i], s.a3[i] }
            end
        end
        assert.are.same({ { "@viewerRetarget" }, { "@viewer", "target", 77, true } }, got)
        local plain = observer.observe(W, observer.DEFAULTS) -- the default arm: no viewer op
        for i = 1, plain.n do
            assert.is_true(plain.ev[i] ~= "@viewerRetarget")
        end
    end)

    it(
        "a retarget re-reads the target's auras at its push: an edge between the change's read and its push follows it",
        function()
            setup(0)
            W.emit({ t = 1, kind = "aura", src = us, dst = mob, aura = 88, stacks = 1, expires = 30, duration = 29 })
            W.emit({ t = 1.5, kind = "prepull" }) -- read at 1.5; its target change at 1.6, the retarget pushed at 1.605
            W.emit({
                t = 1.55,
                kind = "aura",
                src = us,
                dst = mob,
                aura = 77,
                stacks = 1,
                expires = 30,
                duration = 28.45,
            })
            W.emit({ t = 1.55, kind = "aura", src = us, dst = mob, aura = 88, stacks = 0, expires = 0, duration = 0 })
            local s = observer.observe(W, setmetatable({ viewer = true }, { __index = observer.DEFAULTS }))
            local pushT, last = nil, {}
            for i = 1, s.n do
                if s.ev[i] == "@viewerRetarget" then
                    pushT, last = s.t[i], {}
                elseif s.ev[i] == "@viewer" and s.a1[i] == "target" then
                    last[s.a2[i]] = s.a3[i]
                end
            end
            assert.are.equal(1.605, pushT)
            assert.are.same({ [77] = true, [88] = false }, last) -- the item's state after the push: the world's at it
        end
    )

    it("scenarios' swapEvery cycles our target through the mobs: one @viewerRetarget a swap", function()
        local function swaps(every)
            local s = scenarios.stream({ duration = 30, extraMobs = 2, swapEvery = every, viewer = true }, 7)
            local guids, n = {}, 0
            for i = 1, s.n do
                n = n + (s.ev[i] == "@viewerRetarget" and 1 or 0)
                if s.ev[i] == "@guid" and s.a1[i] == "target" then
                    guids[#guids + 1] = s.a2[i]
                end
            end
            return n, guids
        end
        local n, guids = swaps(5) -- the prepull's target, then a swap at 6, 11, 16, 21, 26
        assert.are.equal(6, n)
        assert.are.same({ "Creature-1", "Creature-2", "Creature-3", "Creature-1", "Creature-2", "Creature-3" }, guids)
        n = swaps({ 4, 8 }) -- a drawn gap each swap
        assert.is_true(n >= 1 + 3 and n <= 1 + 7, tostring(n))
        assert.are.equal(1, (swaps(nil))) -- no knob: no swap
    end)

    -- viewer-swap's self-check misses (4235 ticks, Feral seeds 1-3): the "target" list kept the old mob's auras
    it("a swap re-lists the target's auras: the old mob's cleared, the new mob's live ones set", function()
        setup(0)
        local mob2 = W.add(entities.new({ guid = "Creature-2", kind = "mob", weapons = { { 10, 14, 2 } } }))
        W.emit({ t = 1, kind = "aura", dst = mob, aura = 55, stacks = 2, expires = 20, duration = 19 })
        W.emit({ t = 2, kind = "aura", dst = mob2, aura = 77, stacks = 1, expires = 30, duration = 28 })
        W.emit({ t = 3, kind = "aura", dst = mob2, aura = 66, stacks = 1, expires = 4, duration = 1 })
        W.emit({ t = 4, kind = "aura", dst = mob2, aura = 66, stacks = 0, expires = 0, duration = 0 })
        for _, sw in ipairs({ { 5, mob2 }, { 7, mob2 }, { 8, mob } }) do -- 7: no change, no op
            W.at(sw[1], function()
                us.target = sw[2]
                W.emit({ kind = "target", relist = true }) -- swapEvery's events (switchTo's keep the old list)
            end)
        end
        W.run(9)
        local s = observer.observe(W, observer.DEFAULTS)
        local got = {}
        for _, e in ipairs(events(s, 4.5)) do
            if e[2] == "@aura" or e[2] == "PLAYER_TARGET_CHANGED" then
                got[#got + 1] = { e[1], e[2], e[3], e[4], e[5], e[6], e[7] }
            end
        end
        assert.are.same({
            { 5, "@aura", "target", 55, 0, 0, 0 },
            { 5, "@aura", "target", 77, 1, 30, 28 },
            { 5, "PLAYER_TARGET_CHANGED" },
            { 7, "PLAYER_TARGET_CHANGED" },
            { 8, "@aura", "target", 77, 0, 0, 0 },
            { 8, "@aura", "target", 55, 2, 20, 19 },
            { 8, "PLAYER_TARGET_CHANGED" },
        }, got)
    end)

    it("steps to the batch's stream in 0.2 s steps, and draws nothing from the world's generator", function()
        local o = scenarios.oracle({ duration = 40, others = { "melee", "caster" } })
        local k = setmetatable({ usable = true }, { __index = observer.DEFAULTS })
        local batch = observer.observe(scenarios.build(o, 3), k)
        local W2 = scenarios.build(o, 3)
        local obs = observer.new(W2, k)
        local prev = -math.huge
        for t = 0, 50, 0.2 do
            local first, last = obs.step(t)
            for i = first, last do -- each step appends only up to its time, never before the last step's
                assert.is_true(obs.s.t[i] <= t + 1e-9 and obs.s.t[i] >= prev, i .. " at " .. t)
                prev = obs.s.t[i]
            end
        end
        obs.step(math.huge)
        for _, f in ipairs({ "t", "ev", "a1", "a2", "a3", "a4", "a5", "src", "hand", "swingT", "actor" }) do
            for i = 1, batch.n do
                assert.is_true(rawequal(batch[f][i], obs.s[f][i]), f .. " " .. i)
            end
        end
        assert.are.equal(batch.n, obs.s.n)
        local W3 = scenarios.build(o, 3) -- the same world, never observed
        assert.are.equal(W3.rng.next(), W2.rng.next())
    end)

    it(
        "answers the content's usability: a power answer a delay after the gain, a world answer at the step's end",
        function()
            setup()
            mob.health = 1000
            local k = setmetatable({
                usable = {
                    {
                        101,
                        function(_, _, p)
                            return p >= 10
                        end,
                    },
                    {
                        102,
                        function(_, e)
                            return e.target.health < 200
                        end,
                    },
                },
            }, { __index = observer.DEFAULTS })
            local obs = observer.new(W, k)
            local land = { t = 4, kind = "land", src = us, dst = mob, hand = 1, act = "WOUND", flag = "", amount = 40 }
            land.school, land.swing, land.rage = 1, { t = 3.5 }, 12
            W.emit(land)
            local got = {}
            local function step(t)
                local first, last = obs.step(t)
                for i = first, last do
                    if obs.s.ev[i] == "@usable" and obs.s.t[i] > 0 then
                        got[#got + 1] = { t, obs.s.t[i], obs.s.a1[i], obs.s.a2[i] }
                    end
                end
            end
            step(4.0)
            step(4.2)
            W.emit({ t = 6, kind = "spell", src = W.ents[2], dst = mob, act = "WOUND", flag = "", amount = 900 })
            step(6.2)
            assert.are.same({ { 4.2, 4.1, 101, 1 }, { 6.2, 6.2, 102, 1 } }, got)
        end
    )

    it(
        "answers a secret-free client under k.plain: power, target health, cooldown times plain, no aura error",
        function()
            setup()
            local k = setmetatable({ plain = true, usableDelay = 0, gcdSpell = 900 }, { __index = observer.DEFAULTS })
            local obs = observer.new(W, k) -- stepped as the world runs: each answer is the world's at its time
            W.emit({ t = 1.5, kind = "prepull" })
            obs.step(1.6)
            W.emit({ t = 2, kind = "pull" })
            -- our swing takes the health (the server's hit, 2026-10-22 kill-events capture); its row lands later
            W.emit({ t = 3.5, kind = "swing", src = us, dst = mob, hand = 1, act = "WOUND", amount = 40, ours = true })
            local land = { t = 4, kind = "land", src = us, dst = mob, hand = 1, act = "WOUND", flag = "", amount = 40 }
            land.school, land.swing, land.rage = 1, { t = 3.5 }, 12
            W.emit(land)
            W.emit({
                t = 5,
                kind = "cast",
                src = us,
                dst = mob,
                spell = 9077,
                ids = { 9077, 9078 },
                cost = 10,
                cd = 6,
                gcd = 1.5,
            })
            local got = {}
            obs.step(math.huge)
            local s = obs.s
            for i = 1, s.n do
                local ev = s.ev[i]
                if ev == "@power" or ev == "@health" or ev == "@cooldown" or ev == "@auraError" then
                    got[#got + 1] = { s.t[i], ev, s.a1[i], s.a2[i], s.a3[i] }
                end
            end
            assert.are.same({
                { 0, "@power", 1, 0 },
                { 1.6, "@health", "target", 1000, 1000 },
                { 3.5, "@health", "target", 960, 1000 },
                { 4, "@power", 1, 12 },
                { 5, "@cooldown", 9077, 5, 6 },
                { 5, "@cooldown", 9078, 5, 6 },
                { 5, "@cooldown", 900, 5, 1.5 },
                { 5, "@power", 1, 2 },
                { 6.5, "@cooldown", 900, 0, 0 },
                { 11, "@cooldown", 9077, 0, 0 },
                { 11, "@cooldown", 9078, 0, 0 },
            }, got)
        end
    )
    describe("the 2026-10-22 client shapes (unit-registry spec §6.1)", function()
        local world = require("Game.harness.world")
        local entities = require("Game.harness.entities")
        local function fight(build, k)
            local W = world.new(1)
            local us = W.add(entities.new({ guid = "Player-1", weapons = entities.weapons(22) }))
            local mob = W.add(entities.new({ guid = "Creature-1", kind = "mob", health = 1e9 }))
            us.target, mob.target = mob, us
            mob.avoid = { miss = 0, dodge = 0, parry = 0, block = 0 } -- every hit lands: the shapes, not the rolls
            build(W, us, mob)
            W.run(30)
            local s = observer.observe(W, setmetatable(k or {}, { __index = observer.DEFAULTS }))
            local out = {}
            for i = 1, s.n do
                if s.ev[i]:sub(1, 1) ~= "@" or s.ev[i] == "@casting" or s.ev[i] == "@health" then
                    out[#out + 1] = {
                        t = s.t[i],
                        ev = s.ev[i],
                        a1 = s.a1[i],
                        a2 = s.a2[i],
                        a3 = s.a3[i],
                        a4 = s.a4[i],
                        a5 = s.a5[i],
                        castT = s.castT[i],
                    }
                end
            end
            return out
        end
        local function find(out, ev, a1)
            for _, e in ipairs(out) do
                if e.ev == ev and (a1 == nil or e.a1 == a1) then
                    return e
                end
            end
        end

        it("sends SENT before a hard cast's START, with castBarIDs, echoed on targettarget", function()
            local out = fight(function(W, us)
                W.at(1, function()
                    W.press(us, "spender_p", { spell = "BOLT", cast = 1.5 })
                end)
            end)
            local sent, start = find(out, "UNIT_SPELLCAST_SENT", "player"), find(out, "UNIT_SPELLCAST_START", "player")
            assert.is_true(sent.t <= start.t and sent.a3 == start.a2)
            assert.is_truthy(tostring(start.a4):match("^Bar%-"))
            assert.is_truthy(find(out, "UNIT_SPELLCAST_START", "targettarget"))
        end)

        it("lands a projectile distance / velocity after its success, with its school and its castT", function()
            local out = fight(function(W, us, mob)
                W.at(1, function()
                    W.hitAt(us, mob, 15, 8, "spell", 1.5, 1)
                end)
            end)
            local row = find(out, "UNIT_COMBAT", "target")
            assert.are.same({ 2.5, 8, 1 }, { row.t, row.a5, row.castT })
        end)

        it("ticks a DoT in its school at its period from the application; a recast resets the schedule", function()
            local out = fight(function(W, us, mob)
                W.at(1, function()
                    W.dot(us, mob, 3, 4, 4, 64, "doti", 1)
                end)
                W.at(5, function()
                    W.dot(us, mob, 3, 4, 4, 64, "doti", 5)
                end)
            end)
            local ticks = {}
            for _, e in ipairs(out) do
                if e.ev == "UNIT_COMBAT" and e.a1 == "target" then
                    ticks[#ticks + 1] = math.floor(e.t + 0.5)
                    assert.are.equal(64, e.a5)
                end
            end
            assert.are.same({ 4, 8, 11, 14, 17 }, ticks) -- the first schedule's 7 never comes
        end)

        local function kill(out)
            return find(out, "PARTY_KILL"),
                find(out, "UNIT_DIED"),
                find(out, "PLAYER_TARGET_CHANGED"),
                find(out, "UNIT_COMBAT")
        end

        it(
            "kills by a white swing as measured: death at the swing, the clear 4 ms on, the row on the corpse later",
            function()
                local out = fight(function(W, us, mob)
                    W.at(1, function()
                        local sw = W.emit({
                            kind = "swing",
                            src = us,
                            dst = mob,
                            hand = 1,
                            act = "WOUND",
                            flag = "",
                            amount = 2e9,
                            school = 1,
                            ours = true,
                        })
                        W.at(1.456, function()
                            W.emit({
                                kind = "land",
                                src = us,
                                dst = mob,
                                hand = 1,
                                act = "WOUND",
                                flag = "",
                                amount = 2e9,
                                school = 1,
                                swing = sw,
                            })
                        end)
                    end)
                end)
                local pk, died, clear, row = kill(out)
                assert.are.same({ "Player-1", "Creature-1", 1 }, { pk.a1, pk.a2, pk.t })
                assert.is_true(math.abs(died.t - 1.002) < 1e-9 and math.abs(clear.t - 1.004) < 1e-9)
                assert.are.same({ 1.456, "softinteract" }, { row.t, row.a1 }) -- 452 ms after the clear, the corpse only
            end
        )

        it(
            "kills by a projectile: the clear, then the row 20 ms later on the plate, target and softinteract",
            function()
                local out = fight(function(W, us, mob)
                    W.at(1, function()
                        W.hitAt(us, mob, 2e9, 8, "spell", 1.5, 1)
                    end)
                end)
                local _, died, clear, row = kill(out)
                assert.is_true(died.t < clear.t and clear.t < row.t and math.abs(row.t - clear.t - 0.02) < 1e-9)
                assert.are.equal("nameplate1", row.a1)
            end
        )

        it("kills by an instant: its row in its frame, the clear 100 ms after it", function()
            local out = fight(function(W, us, mob)
                W.at(1, function()
                    W.emit({ kind = "spell", src = us, dst = mob, act = "WOUND", flag = "", amount = 2e9, school = 1 })
                end)
            end)
            local _, _, clear, row = kill(out)
            assert.is_true(row.t < clear.t and math.abs(clear.t - row.t - 0.1) < 1e-9)
        end)

        -- L2125 (HAR-1a): the world killing us left the instance in combat while the mob still targeted us
        it("ends combat after our own death though a live mob still targets us", function()
            local out = fight(function(W, us, mob)
                W.at(1, function()
                    W.emit({ kind = "spell", src = mob, dst = us, act = "WOUND", flag = "", amount = 2e9, school = 1 })
                end)
            end)
            local died, regen = find(out, "UNIT_DIED"), find(out, "PLAYER_REGEN_ENABLED")
            assert.are.equal("Player-1", died.a1)
            assert.is_truthy(regen, "no combat end after our death")
            assert.is_true(math.abs(regen.t - (1 + observer.COMBAT_END)) < 1e-9)
        end)

        it("echoes every player cast event on targettarget while our target targets us", function()
            local out = fight(function(W, us, mob)
                W.at(1, function()
                    W.press(us, "spender_p", { spell = "BOLT", cast = 1.5 })
                end)
                W.at(2, function()
                    W.endCasts(us)
                end)
                W.at(3, function()
                    W.emit({ kind = "refused", src = us, spell = "BOLT" })
                end)
            end)
            for _, ev in ipairs({ "SENT", "START", "FAILED", "STOP", "INTERRUPTED" }) do
                assert.is_truthy(find(out, "UNIT_SPELLCAST_" .. ev, "targettarget"), ev)
            end
        end)

        it("stops a cast at a death with FAILED then STOP, then three INTERRUPTED with no castBarID", function()
            local out = fight(function(W, us, mob)
                W.at(1, function()
                    W.press(us, "spender_p", { spell = "BOLT", cast = 1.5 })
                end)
                W.at(2, function()
                    W.endCasts(us)
                end)
            end)
            local f, st = find(out, "UNIT_SPELLCAST_FAILED", "player"), find(out, "UNIT_SPELLCAST_STOP", "player")
            assert.are.equal(f.t, st.t)
            local n = 0
            for _, e in ipairs(out) do
                if e.ev == "UNIT_SPELLCAST_INTERRUPTED" and e.a1 == "player" then
                    n = n + 1
                    assert.is_nil(e.a5)
                end
            end
            assert.are.equal(3, n)
        end)

        it("churns a plate: removed while it still answers, re-added within the gap", function()
            local out = fight(function(W, us, mob)
                W.at(3, function()
                    W.emit({ kind = "plateOff", mob = mob })
                end)
                W.at(3.4, function()
                    W.emit({ kind = "plateOn", mob = mob })
                end)
            end)
            local off, on = find(out, "NAME_PLATE_UNIT_REMOVED"), find(out, "NAME_PLATE_UNIT_ADDED", "nameplate1")
            assert.are.same({ 3, "nameplate1" }, { off.t, off.a1 })
            assert.is_truthy(on)
        end)

        it("fans an outcome out to softenemy with Action Targeting on", function()
            local out = fight(function(W, us, mob)
                W.at(1, function()
                    W.hit(us, mob, 10, 1)
                end)
            end, { actionTargeting = true })
            assert.is_truthy(find(out, "UNIT_COMBAT", "softenemy"))
        end)

        it("pushes back our cast on a hit with pushback on: DELAYED, then the player's row 0.37 s later", function()
            local out = fight(function(W, us, mob)
                W.at(1, function()
                    W.press(us, "spender_p", { spell = "BOLT", cast = 1.5 })
                end)
                W.at(1.5, function()
                    W.emit({ kind = "spell", src = mob, dst = us, act = "WOUND", flag = "", amount = 5, school = 1 })
                end)
            end, { pushback = true })
            local d, row = find(out, "UNIT_SPELLCAST_DELAYED", "player"), find(out, "UNIT_COMBAT", "player")
            assert.are.same({ 1.5, "Bar-1" }, { d.t, d.a4 })
            assert.is_truthy(find(out, "UNIT_SPELLCAST_DELAYED", "targettarget"))
            assert.is_true(math.abs(row.t - 1.87) < 1e-9)
            local bars = {}
            for _, e in ipairs(out) do
                if e.ev == "@casting" and e.a1 then
                    bars[#bars + 1] = { e.t, e.a1, e.a2 }
                end
            end
            assert.are.same({ { 1, 1000, 2500 }, { 1.5, 1000, 3000 } }, bars) -- the bar moved by the pushback
        end)

        it("echoes our channel's stop on targettarget", function()
            local out = fight(function(W, us)
                W.at(1, function()
                    W.press(us, "spender_h", { spell = "CHAN", channel = { length = 2, tick = 1 } })
                end)
            end)
            assert.are.equal(3, find(out, "UNIT_SPELLCAST_CHANNEL_STOP", "targettarget").t)
        end)

        it("reads a secret-free client's target health at our swing, or at its row with healthAtSwing off", function()
            local function at(k)
                local out = fight(function(W, us, mob)
                    W.at(1, function()
                        local sw = W.emit({
                            kind = "swing",
                            src = us,
                            dst = mob,
                            hand = 1,
                            act = "WOUND",
                            flag = "",
                            amount = 10,
                            school = 1,
                            ours = true,
                        })
                        W.at(1.4, function()
                            W.emit({
                                kind = "land",
                                src = us,
                                dst = mob,
                                hand = 1,
                                act = "WOUND",
                                flag = "",
                                amount = 10,
                                school = 1,
                                swing = sw,
                            })
                        end)
                    end)
                end, k)
                local h = find(out, "@health")
                return { h.t, h.a2 }
            end
            assert.are.same({ 1, 1e9 - 10 }, at({ plain = true }))
            assert.are.same({ 1.4, 1e9 - 10 }, at({ plain = true, healthAtSwing = false }))
        end)

        it(
            "runs the detection suite's knobs: our scripted spells, no white swings, churn, extra mobs, a switch",
            function()
                local spells = {
                    { 2, "instant" },
                    { 4, "bolt" },
                    { 7, "doti" },
                    { 9, "ticks" },
                    { 11, "none" },
                    { 13, "bogus" },
                    { 15, "unmapped" },
                    { 15.5, "refused" },
                    { 17, "aoe" },
                    { 19, "chan" },
                }
                local s, W = scenarios.stream({
                    duration = 25,
                    noMelee = true,
                    spells = spells,
                    extraMobs = 1,
                    jitter = 0.05,
                    churn = { 5, 0.4 },
                    switchTo = { { 23, 2 } },
                    actionTargeting = true,
                }, 3)
                local seen = {}
                for i = 1, s.n do
                    local key = s.ev[i]
                        .. (
                            s.ev[i] == "UNIT_COMBAT" and (":" .. s.a5[i] .. ":" .. (s.castT[i] > 0 and "T" or "-"))
                            or ""
                        )
                    seen[key] = true
                end
                assert.is_nil(seen.PLAYER_SWING)
                -- the cast events' latency (jitter 0.05): each success at or after its truth, by at most the bound
                local truthT, j = {}, 0
                for _, ev in ipairs(W.truth) do
                    if ev.kind == "cast" and ev.src == W.ents[1] then
                        truthT[#truthT + 1] = ev.t
                    end
                end
                for i = 1, s.n do
                    if s.ev[i] == "UNIT_SPELLCAST_SUCCEEDED" and s.a1[i] == "player" then
                        j = j + 1
                        local d = s.t[i] - truthT[j]
                        assert.is_true(d >= 0 and d <= 0.05, "success " .. j .. " late by " .. d)
                    end
                end
                assert.are.equal(#truthT, j)
                assert.is_truthy(seen["UNIT_COMBAT:8:T"]) -- the bolt (or the ticks), in nature, with its success
                assert.is_truthy(seen["UNIT_COMBAT:64:T"]) -- the DoT's ticks and the channel's, in arcane
                assert.is_truthy(seen.NAME_PLATE_UNIT_REMOVED and seen.UNIT_SPELLCAST_FAILED)
                assert.is_truthy(seen.UNIT_SPELLCAST_CHANNEL_START)
                assert.are.equal(W.ents[3], W.ents[1].target) -- switched to the extra mob
                local aoe = 0
                for _, ev in ipairs(W.truth) do
                    aoe = aoe + ((ev.kind == "spell" and ev.t == 17 and ev.src == W.ents[1]) and 1 or 0)
                end
                assert.are.equal(2, aoe) -- our target and the extra mob with a plate
            end
        )
    end)
end)

-- The client facts several resources, the GCD and form shifts add (GCD kinds design §2.3), one rule per case.
describe("the observer's resources, GCD and forms", function()
    local W, us, mob
    local POOL, POINTS, GCD = 3, 4, 900 -- power types and the GCD spell, as bare numbers

    local function setup()
        W = world.new(7)
        us = W.add(entities.new({
            guid = "Player-1",
            weapons = { { 10, 10, 2.0 } },
            res = { [POOL] = { cur = 100, max = 100 }, [POINTS] = { cur = 0, max = 5 } },
            formSpeed = { [1] = 2.5 },
        }))
        mob = W.add(entities.new({ guid = "Creature-1", kind = "mob", weapons = { { 10, 14, 2 } }, health = 1e6 }))
        us.target = mob -- not on us: no targettarget rows
    end

    local function knobs(o)
        return setmetatable(o, { __index = observer.DEFAULTS })
    end

    -- The stream as "t ev a1 a2" lines (ops included, the time-0 answers left out), only the events `keep` names.
    local function lines(s, keep)
        local out = {}
        for i = 1, s.n do
            if s.t[i] > 0 and (not keep or keep[s.ev[i]]) then
                local a2 = rawequal(s.a2[i], fake.SECRET) and "SECRET" or tostring(s.a2[i])
                out[#out + 1] = table.concat({ s.t[i], s.ev[i], tostring(s.a1[i]), a2 }, " ")
            end
        end
        return out
    end

    it("fires the GCD flag's edges after the success or before it, by the press's order", function()
        setup()
        us.gcdOrder = 2
        W.t = 2
        W.press(us, "a", { spell = 11, gcd = 1.0 })
        us.gcdOrder = 1
        W.t = 4
        W.press(us, "a", { spell = 11, gcd = 1.0 })
        local keep = { UNIT_SPELLCAST_SUCCEEDED = true, ["@cooldown"] = true, SPELL_UPDATE_COOLDOWN = true }
        assert.are.same({
            "2 @cooldown 900 SECRET",
            "2 SPELL_UPDATE_COOLDOWN nil nil",
            "2 UNIT_SPELLCAST_SUCCEEDED player Cast-1",
            "3 @cooldown 900 nil", -- the end: no SPELL_UPDATE_COOLDOWN (Forever sends none)
            "4 UNIT_SPELLCAST_SUCCEEDED player Cast-2",
            "4 @cooldown 900 SECRET",
            "4 SPELL_UPDATE_COOLDOWN nil nil",
            "5 @cooldown 900 nil",
        }, lines(observer.observe(W, knobs({ gcdSpell = GCD })), keep))
    end)

    it("drops a cooldown's end that a restart on its instant supersedes (the end's float sum a ulp later)", function()
        setup()
        W.emit({ t = 0.1, kind = "cast", src = us, dst = mob, spell = 77, cd = 0.2 })
        W.emit({ t = 0.3, kind = "cast", src = us, dst = mob, spell = 77, cd = 0.2 }) -- 0.1 + 0.2 > 0.3
        local got = {}
        for _, l in ipairs(lines(observer.observe(W, knobs({ plain = true })), { ["@cooldown"] = true })) do
            got[#got + 1] = l:gsub("^(%S+)", function(x)
                return ("%.2f"):format(tonumber(x))
            end)
        end
        assert.are.same({
            "0.10 @cooldown 77 0.1",
            "0.30 @cooldown 77 0.3", -- the restart; the first end (0.30000000000000004) is gone
            "0.50 @cooldown 77 0",
        }, got)
    end)

    it("answers each power type by its mode: always, out of combat only, never", function()
        setup()
        local modes = { [POOL] = "ooc", [POINTS] = "always", [1] = "never" }
        local tokens = { [POOL] = "POOL", [POINTS] = "POINTS" }
        W.t = 1
        W.emit({ kind = "gain", src = us, pt = POOL, cost = 10 })
        W.emit({ kind = "pull" })
        W.t = 2
        W.emit({ kind = "gain", src = us, pt = POOL, cost = 20 })
        W.emit({ kind = "gain", src = us, pt = POINTS, rage = 1 })
        W.emit({ kind = "gain", src = us, rage = 5 })
        W.t = 3
        W.emit({ kind = "stop" })
        local s = observer.observe(W, knobs({ plainPower = modes, powerTokens = tokens }))
        assert.are.same({
            "1 @power 3 90",
            "1 UNIT_POWER_FREQUENT player POOL",
            "1 @power 3 nil", -- in combat: secret
            "2 @power 4 1",
            "2 UNIT_POWER_FREQUENT player POINTS",
            "3 @power 3 70", -- out of combat again
            "3 UNIT_POWER_FREQUENT player POOL",
        }, lines(s, { ["@power"] = true, UNIT_POWER_FREQUENT = true }))
    end)

    it("reads the regen rate out of combat with the caches, secret in combat; none without the read", function()
        setup()
        W.startRegen(us, { [POOL] = 10 })
        W.at(1, function()
            W.emit({ kind = "prepull" })
        end)
        W.at(2, function()
            W.emit({ kind = "pull" })
        end)
        W.at(5, function()
            W.emit({ kind = "stop" })
        end)
        W.run(5.5)
        assert.are.same(
            { "1 @regen 3 10", "2 @regen 3 nil", "5 @regen 3 10" },
            lines(observer.observe(W, knobs({})), { ["@regen"] = true })
        )
        assert.are.same({}, lines(observer.observe(W, knobs({ regenRead = false })), { ["@regen"] = true }))
    end)

    it("answers a cooldown finished early ready, plain to a secret-free client", function()
        for _, plain in ipairs({ false, true }) do
            setup()
            W.t = 2
            W.press(us, "a", { spell = 11, ids = { 11, 12 }, gcd = 0, cooldown = 10 })
            W.t = 3
            W.resetCooldown(us, "a", { 11, 12 })
            assert.is_nil(us.cdUntil.a)
            local s = observer.observe(W, knobs({ plain = plain }))
            local got = {}
            for i = 1, s.n do
                if s.ev[i] == "@cooldown" and s.t[i] == 3 then
                    got[#got + 1] = { s.a1[i], s.a2[i] }
                end
            end
            assert.are.same(plain and { { 11, 0 }, { 12, 0 } } or { { 11 }, { 12 } }, got)
            local later = 0 -- the reset cooldown's old end (12) is gone: no answer after it
            for i = 1, s.n do
                if s.ev[i] == "@cooldown" and s.t[i] > 3 then
                    later = later + 1
                end
            end
            assert.are.equal(0, later)
        end
    end)

    it("keeps our totem slots, one per slot, to their expiry; their reads plain out of combat, secret in it", function()
        for _, plain in ipairs({ false, true }) do
            setup()
            W.t = 1
            W.summonTotem(us, 2, 30, 9091)
            W.at(2, function()
                W.emit({ kind = "pull" })
            end)
            W.at(5, function()
                W.summonTotem(us, 4, 10, 9093)
                W.summonTotem(us, 2, 40, 9092) -- replaces slot 2's: the first one's expiry (31) is moot
            end)
            W.at(20, function()
                W.emit({ kind = "stop" })
            end)
            W.run(30)
            assert.is_nil(W.totem(us, 4))
            assert.are.same({ 9092, 5, 45 }, { W.totem(us, 2).spell, W.totem(us, 2).start, W.totem(us, 2).expires })
            W.run(50)
            assert.is_nil(W.totem(us, 2))
            local s = observer.observe(W, knobs({ plain = plain }))
            local got = {}
            for i = 1, s.n do
                if s.ev[i] == "@totem" and (s.a1[i] == 2 or s.a1[i] == 4) then
                    got[#got + 1] = { s.t[i], s.a1[i], s.a2[i], s.a3[i], s.a4[i] }
                elseif s.ev[i] == "PLAYER_TOTEM_UPDATE" then
                    got[#got + 1] = { s.t[i], "update", s.a1[i] }
                end
            end
            local want = { { 1, 2, 9091, 1, 30 }, { 1, "update", 2 } }
            local function add(row)
                want[#want + 1] = row
            end
            if plain then
                add({ 5, 4, 9093, 5, 10 })
                add({ 5, "update", 4 })
                add({ 5, 2, 9092, 5, 40 })
                add({ 5, "update", 2 })
                add({ 15, 4, 0, 0, 0 })
                add({ 15, "update", 4 })
            else -- secret from the pull (each slot summoned into), each update's read too; plain again at the stop
                add({ 2, 2 })
                add({ 5, 4 })
                add({ 5, "update", 4 })
                add({ 5, 2 })
                add({ 5, "update", 2 })
                add({ 15, 4 })
                add({ 15, "update", 4 })
                add({ 20, 2, 9092, 5, 40 })
                add({ 20, 4, 0, 0, 0 })
            end
            add({ 45, 2, 0, 0, 0 })
            add({ 45, "update", 2 })
            assert.are.same(want, got)
        end
    end)

    it("reads an `fsr` pool's two rates out of combat: not casting, then casting", function()
        setup()
        W.startRegen(us, {}, 0.1, nil, { [POOL] = { 10, 2 } })
        W.at(1, function()
            W.emit({ kind = "prepull" })
        end)
        W.run(1.5)
        local s = observer.observe(W, knobs({}))
        local got = {}
        for i = 1, s.n do
            if s.ev[i] == "@regen" then
                got[#got + 1] = { s.a1[i], s.a2[i], s.a3[i] }
            end
        end
        assert.are.same({ { POOL, 12, 2 } }, got)
    end)

    it("fires a shift's success, then the form; the player's attack speed out of combat only", function()
        setup()
        W.t = 1
        W.press(us, "shift", { spell = 12, gcd = 1.5, shift = { form = 1 } })
        W.emit({ kind = "pull" })
        W.t = 3
        W.press(us, "shift", { spell = 13, gcd = 1.5, shift = { form = 0, speed = 1.0 } })
        local keep = { UNIT_SPELLCAST_SUCCEEDED = true, ["@form"] = true, UPDATE_SHAPESHIFT_FORM = true }
        keep["@attackSpeed"] = true
        assert.are.same({
            "1 UNIT_SPELLCAST_SUCCEEDED player Cast-1",
            "1 @form 1 nil",
            "1 UPDATE_SHAPESHIFT_FORM nil nil",
            "1 @attackSpeed 2.5 nil", -- out of combat: the form's period, with the damage cache
            "3 UNIT_SPELLCAST_SUCCEEDED player Cast-2",
            "3 @form 0 nil",
            "3 UPDATE_SHAPESHIFT_FORM nil nil", -- in combat: no read
        }, lines(observer.observe(W, knobs({ playerSpeed = true })), keep))
    end)

    it("answers usability against each rung's own type, the client's view a gain late", function()
        setup()
        local function pool(_, _, _, view)
            return view[POOL] >= 60, view[POOL] < 60
        end
        W.t = 1
        W.emit({ kind = "gain", src = us, pt = POOL, cost = 50 })
        W.t = 2
        W.emit({ kind = "gain", src = us, pt = POOL, rage = 20 })
        local s = observer.observe(W, knobs({ usable = { { 21, pool } }, usableDelay = 0.1 }))
        assert.are.same({ "1 @usable 21 2", "2.1 @usable 21 1" }, lines(s, { ["@usable"] = true }))
    end)

    it(
        "answers a gain in the frame of a spend with the spend, either order (an avoid's refund, a swing's rage)",
        function()
            setup()
            local function pool(_, _, _, view)
                return view[POOL] >= 60, view[POOL] < 60
            end
            W.t = 1
            W.emit({ kind = "gain", src = us, pt = POOL, cost = 50 }) -- 100 - 50: short alone
            W.t = 1 + 1e-6 -- the replay's next line of one timestamp
            W.emit({ kind = "gain", src = us, pt = POOL, rage = 20 }) -- its refund in the same frame: 70, never short
            W.t = 3 - 1e-6
            W.emit({ kind = "gain", src = us, pt = POOL, rage = 20 }) -- 90, then the spend in the same frame: 40, short
            W.t = 3
            W.emit({ kind = "gain", src = us, pt = POOL, cost = 50 })
            local s = observer.observe(W, knobs({ usable = { { 21, pool } }, usableDelay = 0.1 }))
            assert.are.same({ "3 @usable 21 2" }, lines(s, { ["@usable"] = true })) -- no stale short at 1, none late at 3
        end
    )

    -- OBS-CAP (L2485): the client answers from its real pool, so the answers' pool takes what the pool really took. Red
    -- before: a gain clipped at the cap reached the answers whole, over the truth for good once a spend overtook it.
    describe("the answers' pool", function()
        -- Our main pool (type 1) and POOL both start at `v`; `rows` are { t, gain (above 0) or spend, extra fields }.
        -- Returns the answers' two pools as of each of `steps`, and the observer.
        local function pools(v, rows, steps, o)
            setup()
            us.power, us.power0 = v, v
            us.res[POOL].cur, us.res0[POOL] = v, v
            for _, r in ipairs(rows) do
                us.powerMax, us.res[POOL].max = r.max or us.powerMax, r.max or us.res[POOL].max
                for _, pt in ipairs({ 1, POOL }) do
                    local ev = { t = r[1], kind = "gain", src = us, pt = pt, rage = r[2] > 0 and r[2] or nil }
                    ev.cost = r[2] < 0 and -r[2] or nil
                    if r.jitter then
                        ev.kind, ev.dst, ev.spell, ev.jitter = "cast", mob, 77, r.jitter
                    end
                    W.emit(ev)
                end
            end
            W.castJitter = 0.3 -- after the rows (its draw would replace a row's `jitter`)
            local p1, p2
            o = o or {}
            o.usable = {
                {
                    21,
                    function(_, _, power, view)
                        p1, p2 = power, view[POOL]
                        return true
                    end,
                },
            }
            local obs, out = observer.new(W, knobs(o)), {}
            for i, t in ipairs(steps) do
                obs.step(t)
                out[i] = { p1, p2 }
            end
            return out, obs
        end
        local modes = { "always", "ooc", "never", "no mode" }

        it("never stands over the truth after a clipped gain a spend overtakes, main and secondary", function()
            for _, mode in ipairs(modes) do -- a pool that starts above 0 or full, under each plain read
                local m = mode ~= "no mode" and { [1] = mode, [POOL] = mode } or nil
                local o = { plainPower = m, powerTokens = { [POOL] = "POOL" } }
                -- 95 + 20 clips at 100, then 30 is spent inside the delay: the truth 70; before the gain is heard 65
                local got = pools(95, { { 1, 20 }, { 1.05, -30 } }, { 0.5, 1.06, 1.2 }, o)
                assert.are.same({ { 95, 95 }, { 65, 65 }, { 70, 70 } }, got, mode)
                got = pools(100, { { 1, 20 }, { 1.05, -30 } }, { 0.5, 1.06, 1.2 }, o) -- full: nothing is taken
                assert.are.same({ { 100, 100 }, { 70, 70 }, { 70, 70 } }, got, mode)
            end
        end)

        it("answers the login's plain read with the pool the fight starts at", function()
            for i, mode in ipairs(modes) do
                local m = mode ~= "no mode" and { [1] = mode, [POOL] = mode } or nil
                local _, obs = pools(95, {}, { 0.5 }, { plainPower = m, powerTokens = { [POOL] = "POOL" } })
                local n = 0
                for j = 1, obs.s.n do
                    if obs.s.ev[j] == "@power" then
                        n = n + 1
                        assert.are.equal(95, obs.s.a2[j], mode .. " " .. tostring(obs.s.a1[j]))
                    end
                end
                assert.are.equal(i <= 2 and 2 or 0, n, mode)
            end
        end)

        it("takes a gain and a spend of one instant as the pool did, either order", function()
            assert.are.same({ { 70, 70 } }, (pools(95, { { 1, 20 }, { 1, -30 } }, { 1 })))
            assert.are.same({ { 85, 85 } }, (pools(95, { { 1, -30 }, { 1, 20 } }, { 1 })))
        end)

        it("keeps a gain heard before the late spend that made room for it", function()
            -- 95 - 30 at 1 (heard at 1.3), + 20 at 1.1 (heard at 1.2, on the unspent 95): 85, nothing was clipped
            local got = pools(95, { { 1, -30, jitter = 0.3 }, { 1.1, 20 } }, { 1.4 })
            assert.are.same({ { 85, 85 } }, got)
        end)

        it("follows a cap that moves in the fight", function()
            -- up to 120: 95 + 20 whole; back to 100: the next gain finds 115 clipped to 100, a spend overtakes it
            local rows = { { 1, 20, max = 120 }, { 2, 5, max = 100 }, { 2.05, -30 } }
            assert.are.same({ { 115, 115 }, { 70, 70 } }, (pools(95, rows, { 1.2, 2.2 })))
        end)

        it("is the truth less the gains not heard yet, and the truth itself without delay", function()
            local rng = require("Game.harness.rng").new(11)
            local rows, truth, steps, v, t = {}, {}, {}, 40.3, 0
            for i = 1, 400 do
                t = t + rng.next() * 0.12
                local d = rng.next() < 0.6 and rng.next() * 45 or -rng.next() * v
                v = math.min(100, v + d)
                rows[i], truth[i], steps[i] = { t, d }, v, t
            end
            for _, delay in ipairs({ 0, 0.1 }) do
                for i, p in ipairs(pools(40.3, rows, steps, { usableDelay = delay })) do
                    local settled = delay == 0
                    if not settled then
                        settled = true
                        for j = i, 1, -1 do
                            settled = settled and not (rows[j][2] > 0 and rows[j][1] + delay > steps[i])
                        end
                    end
                    for k = 1, 2 do
                        assert.is_true(p[k] <= truth[i] + 1e-9, ("row %d: %.3f over %.3f"):format(i, p[k], truth[i]))
                        assert.is_true(not settled or math.abs(p[k] - truth[i]) < 1e-9, "settled, row " .. i)
                    end
                    if delay == 0 then
                        assert.are.same({ truth[i], truth[i] }, p) -- to the bit
                    end
                end
            end
        end)
    end)

    it("answers usability with our form as of the answer's time, a shift's form and resource change as one", function()
        setup()
        local function pool(_, now, _, view) -- needs form 1: short below 60 there, not usable elsewhere
            return now.form == 1 and view[POOL] >= 60, now.form == 1 and view[POOL] < 60
        end
        W.t = 0.5
        W.emit({ kind = "prepull" })
        W.t = 1
        W.emit({ kind = "gain", src = us, pt = POOL, cost = 30 }) -- 70 in form 0: not usable; no transient yes at 3
        W.t = 3
        W.press(us, "shift", { spell = 12, gcd = 1.5, shift = { form = 1, onEnter = { [POOL] = "zero" } } })
        local s = observer.observe(W, knobs({ usable = { { 21, pool } }, usableDelay = 0 }))
        assert.are.same({ "3 @usable 21 2" }, lines(s, { ["@usable"] = true }))
    end)

    it("answers a shift whose frame a later gain joins with the form, the entry rule and the gain as one", function()
        setup()
        local function pool(_, now, _, view) -- needs form 1: short below 60 there, not usable elsewhere
            return now.form == 1 and view[POOL] >= 60, now.form == 1 and view[POOL] < 60
        end
        W.t = 0.5
        W.emit({ kind = "prepull" })
        W.t = 1
        W.emit({ kind = "gain", src = us, pt = POOL, cost = 30 }) -- 70 in form 0: not usable
        W.t = 3 - 1e-12 -- the shift and a swing in one frame, a float apart (druid shift, fight 419 of seeds 401-600)
        W.press(us, "shift", { spell = 12, gcd = 1.5, shift = { form = 1, onEnter = { [POOL] = "zero" } } })
        W.t = 3
        W.emit({ kind = "gain", src = us, pt = POOL, rage = 20 })
        local s = observer.observe(W, knobs({ usable = { { 21, pool } }, usableDelay = 0.1 }))
        assert.are.same({ "3 @usable 21 2" }, lines(s, { ["@usable"] = true })) -- no transient yes at the old 70
    end)
end)

describe("the world", function()
    it(
        "takes health for every wound but our white swing's with W.hitAtSwing off (ours at its land), and heals",
        function()
            local W = world.new(7)
            W.hitAtSwing = false
            local us = W.add(entities.new({ guid = "Player-1", health = 500 }))
            local mob = W.add(entities.new({ guid = "Creature-1", kind = "mob", health = 500 }))
            W.emit({ kind = "swing", src = mob, dst = us, hand = 1, act = "WOUND", amount = 40 })
            W.emit({ kind = "swing", src = us, dst = mob, hand = 1, act = "WOUND", amount = 30, ours = true })
            assert.are.equal(460, us.health)
            assert.are.equal(500, mob.health)
            W.emit({ kind = "land", src = us, dst = mob, hand = 1, act = "WOUND", amount = 30 })
            local heal = W.emit({ kind = "spell", src = mob, dst = us, act = "HEAL", amount = 100 })
            assert.are.equal(470, mob.health)
            assert.are.equal(500, us.health)
            assert.are.equal(500, heal.health) -- the heal's snapshot, capped at the max, as a wound's (L1666 b)
        end
    )

    it("takes our white wound at the swing by default (W.hitAtSwing: the server's hit)", function()
        local W = world.new(7)
        local us = W.add(entities.new({ guid = "Player-1", health = 500 }))
        local mob = W.add(entities.new({ guid = "Creature-1", kind = "mob", health = 500 }))
        W.emit({ kind = "swing", src = us, dst = mob, hand = 1, act = "WOUND", amount = 30, ours = true })
        assert.are.equal(470, mob.health)
        W.emit({ kind = "land", src = us, dst = mob, hand = 1, act = "WOUND", amount = 30 })
        assert.are.same({ 470, 500 }, { mob.health, us.health })
    end)
end)
