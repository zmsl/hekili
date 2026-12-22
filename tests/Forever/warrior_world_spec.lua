-- tests/Forever/warrior_world_spec.lua: the Warrior loop world's rage from its own presses follows the character's
-- talent ranks, as the class file and wowsims do (bloodrage.go: Improved Bloodrage x1.25 a rank on the instant rage and
-- each tick; berserker_rage.go: Improved Berserker Rage 5 a rank).
local headless = require("Game.harness.headless")
local gate = require("Forever.helpers.fury_gate")

describe(
    "the Warrior world's rage from a press (the Fury build: Improved Berserker Rage 2, no Improved Bloodrage)",
    function()
        local C, H, W, e, gains, at

        before_each(function()
            C = gate.content(60)
            H = headless.new({ character = C.character(), pack = C.PACK })
            gains, at = {}, {}
            e = { auras = {}, power = 0 }
            W = { t = 0 }
            function W.gain(_, n)
                gains[#gains + 1] = n
            end
            function W.at(when, f)
                at[#at + 1] = when
                f()
            end
            function W.applyAura() end
        end)

        it("pays Bloodrage's 10 at once and 1 at each of its ten ticks", function()
            C.resolve("bloodrage", H).effect(W, e)
            assert.are.same({ 10, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1 }, gains)
            assert.are.same({ 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 }, at)
        end)

        -- the Fury build before a4bb3482df (RP-WAR) took Improved Bloodrage 1
        it("pays Bloodrage's 10 x 1.25 at once and 1 x 1.25 a tick with Improved Bloodrage 1", function()
            local c = C.character()
            c.talents[12301] = 1
            H = headless.new({ character = c, pack = C.PACK })
            C.resolve("bloodrage", H).effect(W, e)
            assert.are.same({ 12.5, 1.25, 1.25, 1.25, 1.25, 1.25, 1.25, 1.25, 1.25, 1.25, 1.25 }, gains)
        end)

        it("pays Berserker Rage's 5 a rank of Improved Berserker Rage", function()
            C.resolve("berserker_rage", H).effect(W, e)
            assert.are.same({ 10 }, gains)
        end)

        -- wowsims execute.go at e4ef929e54 (7025f28b98): the extra rage goes into a landed strike only; an avoided one
        -- keeps it and gives none of the base cost back
        it("spends Execute's extra rage on a landed strike only, and refunds none of an avoided one's cost", function()
            local p = C.resolve("execute", H)
            assert.are.equal(0, p.refund or 0)
            e.power, e.target = 40, {}
            local amounts = {}
            function W.hit(_, _, amount)
                amounts[#amounts + 1] = amount
                return { act = "DODGE" }
            end
            p.effect(W, e)
            assert.are.same({}, gains)
            function W.hit(_, _, amount)
                amounts[#amounts + 1] = amount
                return { act = "WOUND" }
            end
            p.effect(W, e)
            assert.are.same({ -40 }, gains)
            assert.are.same({ 600 + 15 * 40, 600 + 15 * 40 }, amounts)
        end)

        -- wowsims talents_fury.go at ab0f00e4fc (EV-0148, EV-0138; aura_helpers.go:163 rolls it): a landed Heroic
        -- Strike or Cleave rolls Unbridled Wrath (11.9% a rank, 1 rage a proc) and spends one Reckless Swings charge for
        -- 5; an avoided one neither. The roll is stubbed: `procs` answers each draw, `asked` keeps its chance.
        it(
            "pays a landed strike's Unbridled Wrath roll and one Reckless Swings charge, an avoided one's nothing",
            function()
                local ww = require("Forever.helpers.warrior_world")
                local procs, asked = {}, {}
                ww.wrng = {
                    chance = function(p)
                        asked[#asked + 1] = p
                        return table.remove(procs, 1)
                    end,
                }
                for _, key in ipairs({ "heroic_strike", "cleave" }) do
                    local us = { auras = {}, power = 0 }
                    ww.charges, ww.chargesE = 3, us
                    gains, asked = {}, {}
                    C.resolve(key, H).effect(W, us)
                    us.struck(W, "DODGE")
                    assert.are.same({}, gains)
                    assert.are.same({}, asked) -- an avoided strike rolls nothing
                    procs = { true, false, true, false }
                    us.struck(W, "WOUND") -- a proc and a charge
                    us.struck(W, "WOUND") -- no proc, a charge
                    assert.are.equal(1, ww.charges)
                    ww.charges = 0
                    us.struck(W, "WOUND") -- a proc, no charge
                    us.struck(W, "WOUND") -- neither: no gain
                    assert.are.same({ 6, 5, 1 }, gains, key)
                    assert.are.equal(4, #asked)
                    assert.is_near(0.595, asked[1], 1e-9)
                end
                -- and a landed white swing its roll: 3.46 x 2.8 main hand, + 1 on a proc
                local c = C.character()
                procs = { true, false }
                assert.is_near(3.46 * 2.8 + 1, C.gain(1, 1, 100, "", c), 1e-9)
                assert.is_near(3.46 * 2.8, C.gain(1, 1, 100, "", c), 1e-9)
                -- a two-hander's swing (the Arms world) 1 rage a proc too (owner L1419, wowsims ab0f EnergizeEffect 10 tenths)
                procs = { true }
                assert.is_near(4.5 * 3.6 + 1, ww.gain(1, 1, 100, "", c), 1e-9)
                -- no rank, no draw (the Arms build; kill_rows' rage hook passes no character)
                asked = {}
                assert.is_near(4.5 * 3.6, ww.gain(1, 1, 100, "", nil), 1e-9)
                assert.is_near(3.46 * 2.8, C.gain(1, 1, 100, "", { talents = {} }), 1e-9)
                assert.are.same({}, asked)
                ww.wrng = nil
            end
        )

        -- wowsims rage.go at ab0f00e4fc (:105-135, :63-66): a landed physical melee auto attack on us pays 2.5 x (1 - A)
        -- x the hit before armor / c (c 230.6 at 60), A by the attacker's level (:34-61: 0.38 at 59, 0.40 at 63, so 0.385
        -- at 60); Berserker Rage doubles it (berserker_rage.go:9). No draw: the amount is the hit's, so no stream moves.
        it("pays a landed hit on us wowsims's damage-taken rage, doubled under Berserker Rage", function()
            local ww = require("Forever.helpers.warrior_world")
            local c = 0.0091107836 * 3600 + 3.225598133 * 60 + 4.2652911
            local us = { auras = {} }
            assert.is_near(2.5 * (1 - 0.385) * 1000 / c, ww.takenRage(us, 1000, 60), 1e-9)
            assert.is_near(
                2.5 * (1 - 0.40) * 1000 / (0.0091107836 * 63 * 63 + 3.225598133 * 63 + 4.2652911),
                ww.takenRage(us, 1000, 63),
                1e-9
            )
            assert.is_near(
                2.5 * (1 - 0.218) * 100 / (0.0091107836 * 30 * 30 + 3.225598133 * 30 + 4.2652911),
                ww.takenRage(us, 100, 30),
                1e-9
            ) -- below the table: its first row
            us.auras[H.Hekili.Class.auras.berserker_rage.id] = { stacks = 1 }
            assert.is_near(2 * 2.5 * (1 - 0.385) * 1000 / c, ww.takenRage(us, 1000, 60), 1e-9)
            for _, w in ipairs({ ww.WORLD, ww.Fury.WORLD, ww.Protection.WORLD }) do
                assert.are.equal(ww.takenRage, w.takenRage)
            end
        end)

        -- the shared rule's table is the pins': every spec that opts into it sits at one of them (tools/wowsims/export.lua)
        it("opts into a damage-taken rage rule written at its own pin", function()
            local rage = require("Game.harness.rage_taken")
            local M = loadfile("tools/wowsims/export.lua")()
            for _, spec in ipairs({
                "druid_feral",
                "druid_guardian",
                "warrior_arms",
                "warrior_fury",
                "warrior_fury_2h",
                "warrior_protection",
            }) do
                assert.is_true(rage.PINS[M.pin(spec)], spec)
            end
        end)

        -- the roll draws from the world's own stream (its pull hands it over): the rate over many swings is the
        -- chance, and its draws leave every other stream of the world where it was
        it("rolls Unbridled Wrath from a stream of its own at about its chance", function()
            local ww = require("Forever.helpers.warrior_world")
            local world = require("Game.harness.world")
            local A, B = world.new(7), world.new(7)
            ww.WORLD.script(A)
            local c, n, procs = C.character(), 20000, 0
            for _ = 1, n do
                local d = C.gain(1, 1, 100, "", c) - 3.46 * 2.8
                assert.is_true(math.abs(d) < 1e-9 or math.abs(d - 1) < 1e-9, tostring(d)) -- 0 or 1, never a share
                procs = procs + d
            end
            assert.is_near(0.595, procs / n, 0.015)
            for _, k in ipairs({ "rng", "crng", "grng", "mrng", "prng" }) do
                assert.are.equal(B[k].next(), A[k].next(), k)
            end
            assert.are_not.equal(B.krng.next(), B.rng.next())
            ww.wrng = nil
        end)

        -- L2232: Anger Management (12296) pays 1.5 rage every 5 s in combat from the pull, as wowsims/forever's log
        -- does ("[5.00] Gained 1.500 rage from {SpellID: 12296}") and the class file's combat entry models; the world
        -- paid none, so every belief tick read as rage the world never paid
        it("pays Anger Management's 1.5 every 5 s from the pull while in combat, none without the talent", function()
            local ww = require("Forever.helpers.warrior_world")
            local world = require("Game.harness.world")
            local function run(c, stopAt)
                local A, got = world.new(7), {}
                function A.gain(_, n)
                    got[#got + 1] = { A.t, n }
                end
                A.combat = true
                ww.WORLD.script(A, {}, {
                    character = function()
                        return c
                    end,
                })
                if stopAt then
                    A.at(stopAt, function()
                        A.combat = false
                    end)
                end
                A.run(16)
                ww.wrng = nil
                return got
            end
            local c = C.character()
            assert.are.equal(1, c.talents[12296]) -- the Fury build takes it
            assert.are.same({ { 5, 1.5 }, { 10, 1.5 }, { 15, 1.5 } }, run(c))
            assert.are.same({ { 5, 1.5 }, { 10, 1.5 } }, run(c, 12)) -- combat ended at 12
            c.talents[12296] = nil
            assert.are.same({}, run(c))
            assert.are.equal(C.character, C.WORLD.character) -- the loop's world options reach the build (ws.content)
        end)

        -- L2232: out of combat the world's rage decays as the class file's meta (1.25 a second, 30% less a rank of Anger
        -- Management) by the build's own rank: Fury L24 and Warrior Protection lack the talent, so theirs is 1.25
        -- Bloodrage's aura (29131) pauses it, as the class file's `pausesDecay` (L2441)
        it("decays rage out of combat at 1.25 a second, 30% less with Anger Management", function()
            local ww = require("Forever.helpers.warrior_world")
            local c = C.character()
            local function decay()
                return ww.WORLD.decay({
                    character = function()
                        return c
                    end,
                })
            end
            assert.are.same({ pt = 1, rate = 1.25 * (1 - 0.3), interval = 1, pausedBy = 29131 }, decay())
            c.talents[12296] = nil
            assert.are.same({ pt = 1, rate = 1.25, interval = 1, pausedBy = 29131 }, decay())
        end)

        -- L2348: wowsims talents_protection.go at 4348258107 (registerRageOnAvoid): Shield Specialization (12298) pays 5 on
        -- a block at 20% a rank, Master of Defense (1310316) 5 on a dodge or a parry at 50% a rank with a shield
        -- (PseudoStats.CanBlock); the Protection log has 47 blocks and 17 swings at us dodged or parried, all paid (5/5
        -- and 2/2 are certain); the world pays what it rolls (the block roll is M.blocks, the next describe). A certain one
        -- draws nothing; a chance rolls from the world's own stream.
        describe("the avoids on us (Shield Specialization, Master of Defense)", function()
            local ww = require("Forever.helpers.warrior_world")
            local P
            local function pulled(c) -- the world's pull hands the build's ranks over
                local W = require("Game.harness.world").new(7)
                ww.WORLD.script(W, {}, {
                    character = function()
                        return c
                    end,
                })
                return W
            end
            before_each(function()
                P = require("Forever.helpers.protection_gate").content(60)
            end)
            after_each(function()
                ww.wrng, ww.avoid = nil, nil
            end)

            it("pays 5 on every block, dodge and parry at the Protection build's ranks, nothing else", function()
                local c = P.character()
                assert.are.equal(5, c.talents[12298])
                assert.are.equal(2, c.talents[1310316])
                pulled(c)
                local asked = {}
                ww.wrng = {
                    chance = function(p)
                        asked[#asked + 1] = p
                        return true
                    end,
                }
                for _, act in ipairs({ "BLOCK", "DODGE", "PARRY" }) do
                    assert.are.equal(5, ww.avoidRage({}, act), act)
                end
                for _, act in ipairs({ "MISS", "WOUND" }) do
                    assert.are.equal(0, ww.avoidRage({}, act), act)
                end
                assert.are.same({}, asked) -- both certain: no draw
                assert.are.equal(ww.avoidRage, P.WORLD.avoidRage)
            end)

            it("rolls a chance a rank below the top: 20% a rank on a block, 50% a rank on a dodge or parry", function()
                local c = P.character()
                c.talents[12298], c.talents[1310316] = 1, 1
                pulled(c)
                local asked = {}
                ww.wrng = {
                    chance = function(p)
                        asked[#asked + 1] = p
                        return #asked % 2 == 1
                    end,
                }
                assert.are.equal(5, ww.avoidRage({}, "BLOCK"))
                assert.are.equal(0, ww.avoidRage({}, "PARRY"))
                assert.are.equal(5, ww.avoidRage({}, "DODGE"))
                assert.are.same({ 0.2, 0.5, 0.5 }, asked)
            end)

            it("pays Master of Defense only with a shield, and nothing without the talents", function()
                local c = P.character()
                c.items = { [16] = c.items[16] } -- no shield
                pulled(c)
                assert.are.equal(0, ww.avoidRage({}, "PARRY"))
                assert.are.equal(5, ww.avoidRage({}, "BLOCK")) -- Shield Specialization states no shield (the pin's
                -- talents_protection.go:71); without one the world rolls no block (M.blocks), so it never asks
                pulled(require("Forever.helpers.fury_gate").content(60).character()) -- the Fury build has neither
                assert.are.equal(0, ww.avoidRage({}, "BLOCK"))
                assert.are.equal(0, ww.avoidRage({}, "PARRY"))
            end)
        end)

        -- L2308 residue: the Fury 2H build lacks Spearing Strike (its log's talents have no 1310222), so its world must
        -- not know the spell or the talent; the dual-wield Fury (upstream's new preset) and Arms keep both
        it("keeps Spearing Strike out of the Fury 2H world and in Fury's and Arms's", function()
            local ww = require("Forever.helpers.warrior_world")
            local fury_gate = require("Forever.helpers.fury_gate")
            local function knows(c)
                for _, id in ipairs(c.known) do
                    if id == 1310222 then
                        return true
                    end
                end
                return false, c.talents[1310222]
            end
            assert.is_false(knows(fury_gate.content(60, true).character()))
            assert.is_nil(select(2, knows(fury_gate.content(60, true).character())))
            assert.is_false(knows(ww.Fury2H.character()))
            assert.is_nil(ww.Fury2H.character().talents[1310222])
            assert.is_true(knows(fury_gate.content(60).character()))
            assert.is_true(knows(ww.character()))
            assert.are.equal(1, ww.TALENTS[1310222]) -- the shared table is left alone
        end)

        -- L2348 step 1b (M3): the Protection world, built, counted by outcome of the swings at us. wowsims's table for a
        -- shield-bearer at this build (sim/core/unit.go:1250 GetTotalBlockChanceAsDefender, target.go:542 the hand's 0.05 +
        -- levelDelta, talents_protection.go:61-71 Shield Specialization's block effect 1% a rank): 10% a swing with
        -- Shield Block down, rolled after parry (spell_outcome.go:535-546); a block pays Shield Specialization's rage, and
        -- the damage rage too when partial (a hit over the block value, spell_outcome.go:749-775, rage.go:105-118). The
        -- mob hits as the pinned log's does (L2391), so every block here is partial.
        describe("the Protection world's blocks", function()
            local ww = require("Forever.helpers.warrior_world")
            local scenarios = require("Game.harness.scenarios")
            local P
            local function build(seed)
                local wo = setmetatable({ pull = 3, duration = 180, tag = "-b" .. seed, pt = 1, mobHealth = 1e9 }, {
                    __index = P.WORLD,
                })
                wo.rage = function()
                    return 0
                end
                return scenarios.build(wo, seed)
            end
            -- { block (any WOUND/BLOCK_REDUCED or BLOCK), dodge, parry, swings, avoid gains of exactly 5 }
            local function count(W)
                local us, c =
                    W.ents[1], { block = 0, dodge = 0, parry = 0, swings = 0, five = 0, partial = 0, full = 0 }
                for _, ev in ipairs(W.truth) do
                    if ev.kind == "swing" and ev.dst == us and ev.src ~= us then
                        c.swings = c.swings + 1
                        if ev.act == "BLOCK" or ev.flag == "BLOCK_REDUCED" then
                            c.block = c.block + 1
                            c.partial = c.partial + (ev.flag == "BLOCK_REDUCED" and 1 or 0)
                            c.full = c.full + (ev.act == "BLOCK" and 1 or 0)
                        elseif ev.act == "DODGE" then
                            c.dodge = c.dodge + 1
                        elseif ev.act == "PARRY" then
                            c.parry = c.parry + 1
                        end
                    elseif ev.kind == "gain" and ev.rage == 5 then
                        c.five = c.five + 1
                    end
                end
                return c
            end
            before_each(function()
                P = require("Forever.helpers.protection_gate").content(60)
            end)
            after_each(function()
                ww.wrng, ww.avoid = nil, nil
            end)

            it(
                "blocks swings (a full block when the hit is at or under the block value) and pays 5 rage on every block, dodge, parry",
                function()
                    local blocks = 0
                    for seed = 1, 3 do
                        local c = count(build(seed))
                        blocks = blocks + c.block
                        assert.is_true(c.block > 0, "seed " .. seed .. ": no block in " .. c.swings .. " swings")
                        assert.are.equal(c.block, c.partial + c.full)
                        assert.are.equal(5 * (c.block + c.dodge + c.parry), 5 * c.five, "seed " .. seed)
                    end
                    assert.is_true(blocks >= 15 and blocks <= 60, blocks) -- about 10% of ~270 swings, Shield Block never pressed
                end
            )

            it(
                "adds Shield Block's 75% while its aura is up, spends a charge a block, and rolls none without a shield",
                function()
                    local W = require("Game.harness.world").new(7)
                    local function pull(c)
                        local us = { auras = {}, level = 60 }
                        ww.WORLD.script(W, us, {
                            character = function()
                                return c
                            end,
                        })
                        return us
                    end
                    local us = pull(P.character())
                    local function block(mob)
                        local rates = { miss = 0.05, dodge = 0.05, parry = 0.05, block = 0 }
                        us.taking(W, mob, rates)
                        return rates.block
                    end
                    -- + Defense 38 (Anticipation 20 + the gear's 18 rating) x 0.04% (unit.go:949, constants.go:36): +0.0152
                    assert.is_true(math.abs(0.1152 - block({ level = 60 })) < 1e-9) -- 0.05 + 5 x 1% + Defense
                    assert.is_true(math.abs(0.1092 - block({ level = 63 })) < 1e-9) -- the hand's levelDelta -0.006
                    us.auras[2565] = { stacks = 2, expires = 7, duration = 7 }
                    assert.is_true(math.abs(0.8652 - block({ level = 60 })) < 1e-9)
                    us.took(W, nil, "WOUND", "BLOCK_REDUCED")
                    assert.are.equal(1, us.auras[2565].stacks)
                    us.took(W, nil, "MISS", "")
                    assert.are.equal(1, us.auras[2565].stacks)
                    us.took(W, nil, "BLOCK", "")
                    assert.is_nil(us.auras[2565])
                    local c = P.character()
                    c.items = { [16] = c.items[16] }
                    us = pull(c)
                    assert.are.equal(0, block({ level = 60 }))
                end
            )

            it("presses Shield Block for both charges", function()
                local H = require("Game.harness.headless").new({ character = P.character(), pack = P.PACK })
                local got
                local W = {
                    applyAura = function(_, id, _, stacks, max)
                        got = { id, stacks, max }
                    end,
                }
                P.resolve("shield_block", H).effect(W, { auras = {} })
                assert.are.same({ 2565, 2, 2 }, got)
            end)

            it("opens Revenge's window on a partial block of a swing at us, as on a dodge or a parry", function()
                local press = ww.MAP.revenge -- the window itself (resolve adds the stance)
                local e = { guid = "Player-1" }
                local function swing(act, flag)
                    return { { t = 1, kind = "swing", dst = { guid = "Player-1" }, act = act, flag = flag } }
                end
                assert.is_true(press.requires({ t = 2, truth = swing("WOUND", "BLOCK_REDUCED") }, e))
                assert.is_true(press.requires({ t = 2, truth = swing("PARRY", "") }, e))
                assert.is_false(press.requires({ t = 2, truth = swing("WOUND", "") }, e))
            end)
        end)

        -- L2391: the Protection world's mob and block value against the pinned log (wowsims is the reference where the game
        -- is unmeasured); the avoids are the pin's own sheet of the log's character (warrior_world.lua's M.blocks).
        describe("the Protection world against the pinned log", function()
            local ww = require("Forever.helpers.warrior_world")
            local scenarios = require("Game.harness.scenarios")
            local log
            local function median(t)
                table.sort(t)
                local n = #t
                return (t[math.floor((n + 1) / 2)] + t[math.ceil((n + 1) / 2)]) / 2
            end
            -- every swing of the log's target at us: its outcome, amount, hit before armor (from the damage rage line:
            -- rage.go pays 2.5 x 0.6 x PreArmorDamage / c(63)) and whether Inspiration's armor was up
            local function read()
                local rage, swings, inspired = {}, {}, false
                for line in io.lines("tests/Forever/wowsims/warrior_protection.log") do
                    local t, rest = line:match("^%[(%-?[%d.]+)%] (.*)$")
                    t = tonumber(t)
                    if t then
                        if rest:find("Aura gained: {SpellID: 14893}", 1, true) then
                            inspired = true
                        elseif rest:find("Aura faded: {SpellID: 14893}", 1, true) then
                            inspired = false
                        end
                        local r = rest:match("Gained ([%d.]+) rage from {OtherID: 9}")
                        if r then
                            rage[t] = tonumber(r)
                        end
                        local act, tail =
                            rest:match("^%[Target 1%] %[Protection %(#1%)%] {OtherID: 3, Tag: 14} (%a+)(.*)$")
                        if act then
                            swings[#swings + 1] =
                                { t = t, act = act, amount = tonumber(tail:match("for ([%d.]+)")), inspired = inspired }
                        end
                    end
                end
                local c = 0.0091107836 * 63 * 63 + 3.225598133 * 63 + 4.2652911
                for _, s in ipairs(swings) do
                    s.pre = rage[s.t] and rage[s.t] * c / 1.5
                end
                return swings
            end
            before_each(function()
                log = log or read()
            end)
            after_each(function()
                ww.wrng, ww.avoid = nil, nil
            end)

            it("swings every 2.4 s", function()
                local gaps = {}
                for i = 2, #log do
                    gaps[#gaps + 1] = log[i].t - log[i - 1].t
                end
                assert.is_true(math.abs(median(gaps) - ww.Protection.WORLD.mobPeriod) < 0.005, median(gaps))
            end)

            it("hits for the log's mean before armor", function()
                local sum, n = 0, 0
                for _, s in ipairs(log) do
                    if s.pre and s.act ~= "Crush" then
                        sum, n = sum + s.pre, n + 1
                    end
                end
                local d = ww.Protection.WORLD.mobDamage
                local mean = (d[1] + d[2]) / 2
                assert.is_true(math.abs(mean / (sum / n) - 1) < 0.02, ("world %.0f, log %.0f"):format(mean, sum / n))
            end)

            it("blocks the log's value", function()
                -- the share a Hit keeps, by Inspiration's armor, then what each block took off that
                local share, took = {}, {}
                for _, s in ipairs(log) do
                    if s.act == "Hit" then
                        share[s.inspired] = s.amount / s.pre
                    end
                end
                for _, s in ipairs(log) do
                    if s.act == "Block" then
                        took[#took + 1] = s.pre * share[s.inspired] - s.amount
                    end
                end
                assert.is_true(math.abs(ww.Protection.WORLD.stats.block - median(took)) < 1, median(took))
                assert.are.equal(108, ww.Protection.WORLD.stats.block) -- unit.go:651: floor(260 Strength x 0.05 - 1 + 96)
            end)

            it("adds Defense's share to dodge and parry, and Deflection's to parry, with a shield only", function()
                local P = require("Forever.helpers.protection_gate").content(60)
                local function rates(c)
                    local us = { auras = {}, level = 60 }
                    ww.WORLD.script(require("Game.harness.world").new(7), us, {
                        character = function()
                            return c
                        end,
                    })
                    local r = { miss = 0.05, dodge = 0.05, parry = 0.05, block = 0 }
                    us.taking(nil, { level = 60 }, r)
                    return r
                end
                local r = rates(P.character())
                assert.is_true(math.abs(r.dodge - 0.0652) < 1e-9, r.dodge)
                assert.is_true(math.abs(r.parry - 0.1052) < 1e-9, r.parry) -- the build's Deflection 4 of 5, 1% a rank
                local c = P.character()
                c.talents = setmetatable({ [16462] = 0 }, { __index = c.talents })
                assert.is_near(0.0652, rates(c).parry, 1e-9)
                c = P.character()
                c.items = { [16] = c.items[16] }
                r = rates(c)
                assert.are.equal(0.05, r.dodge)
                assert.are.equal(0.05, r.parry)
            end)

            it("meets the log's level 63 mob, by wowsims's table for a target of that level", function()
                local P = require("Forever.helpers.protection_gate").content(60)
                local W = scenarios.build(setmetatable({ pull = 3, duration = 5, pt = 1 }, { __index = P.WORLD }), 1)
                local us = W.ents[1]
                assert.are.equal(63, us.target.level)
                assert.are.equal(63, P.WORLD.targetLevel)
                assert.is_near(6514 / (6514 + 400 + 85 * 63), us.dr, 1e-9) -- spell_resistances.go:189-194
                local function rates(level)
                    local av = us.avoid
                    local r = { miss = av.miss, dodge = av.dodge, parry = av.parry, block = av.block, crit = 0.05 }
                    us.taking(nil, { level = level }, r)
                    return r
                end
                -- the sheet (d4c2819d1c and 09ff1b358c alike): dodge 10.07%, parry 10.52%, block 11.52%, Defense 38; then 0.2%
                -- a level over us less (target.go:541-546), crit 5 / 5.2 / 5.4 / 5.6% less Defense's 1.52 (:221), and at three
                -- levels over alone 15% crushes (:534)
                for level, want in pairs({
                    [60] = { 0.0652, 0.1007, 0.1052, 0.1152, 0.0348, 0 },
                    [61] = { 0.0632, 0.0987, 0.1032, 0.1132, 0.0368, 0 },
                    [62] = { 0.0612, 0.0967, 0.1012, 0.1112, 0.0388, 0 },
                    [63] = { 0.0592, 0.0947, 0.0992, 0.1092, 0.0408, 0.15 },
                }) do
                    local r = rates(level)
                    for i, k in ipairs({ "miss", "dodge", "parry", "block", "crit", "crushing" }) do
                        assert.is_near(want[i], r[k] or -1, 1e-9, level .. " " .. k)
                    end
                end
            end)

            it("wears the log's armor, Inspiration off", function()
                local gain
                for line in io.lines("tests/Forever/wowsims/warrior_protection.log") do
                    gain = gain or line:match('Armor %*= 1%.25%): {"Armor": ([%d.]+)')
                end
                assert.are.equal(tonumber(gain) / 0.25, ww.Protection.WORLD.stats.armor)
            end)

            it("blocks in part, never in full, and lives through the fight", function()
                local P = require("Forever.helpers.protection_gate").content(60)
                local wo = setmetatable({ pull = 3, duration = 180, pt = 1, mobHealth = 1e9 }, { __index = P.WORLD })
                wo.rage = function()
                    return 0
                end
                local W = scenarios.build(wo, 1)
                local us, partial = W.ents[1], 0
                for _, ev in ipairs(W.truth) do
                    if ev.kind == "swing" and ev.dst == us and ev.src ~= us then
                        assert.are_not.equal("BLOCK", ev.act)
                        partial = partial + (ev.flag == "BLOCK_REDUCED" and 1 or 0)
                    end
                end
                assert.is_true(partial > 0)
                assert.is_nil(W.killAt)
            end)
        end)

        it("boots the Protection world on the Protection pack, not Arms's", function()
            local ww = require("Forever.helpers.warrior_world")
            assert.are.equal("Protection (wowsims.com)", ww.Protection.PACK)
            assert.are.equal("Protection (wowsims.com)", require("Forever.helpers.protection_gate").content(60).PACK)
            assert.are_not.equal(ww.PACK, ww.Protection.PACK)
        end)
    end
)
