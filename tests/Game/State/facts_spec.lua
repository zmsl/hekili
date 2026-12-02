-- tests/Game/State/facts_spec.lua: the polls and the smaller families (spec §4.3, §6.5-§6.9): the usability ladder
-- poll, known ranks, talents, totems, the target's cast, enemies, health, stats.
local load = require("Game.State.helpers.load")
local fake = require("Game.State.helpers.fake_api")
local fs = require("Game.State.helpers.fake_spec")

describe("facts and polls", function()
    local VS, I, S, Obs, ctl, api

    before_each(function()
        api, ctl = fake.new()
        local ns = load.module()
        VS, I = ns.VirtualState, ns.VirtualStateInternal
        S, Obs = I.Sources, VS.Obs
        I.Build(fs.def(fs.new(9)), 1)
        VS.Start(api)
        ctl.Tick(1)
        I.ObsLog.Clear(I.log)
        I.curSwapN = I.targetSwapN -- Start's swap was cleared unfolded: no swap waits (as the build's hook sets)
    end)

    local function drain(t)
        ctl.Tick(t)
        S.RunPolls(t)
        I.Fold(t, false)
        I.Settle(t)
    end

    it("asks the highest known rank, and skips a secret usability answer", function()
        ctl.known[fs.SPENDER_C], ctl.known[fs.SPENDER_C_R2] = true, true
        ctl.Fire("SPELLS_CHANGED")
        assert.are.equal(fs.SPENDER_C_R2, I.ab.qid[3])
        ctl.usable[fs.SPENDER_C_R2] = { true, false }
        ctl.usable[fs.SPENDER_B] = { fake.SECRET, false }
        drain(5)
        local r = VS.Power(fs.RAGE, 5)
        assert.are.equal(10, r.lo) -- spender_c's rung; heroic strike's secret answer is no news
    end)

    it("takes no rung from an ability with a second power cost", function()
        ctl.costs[fs.SPENDER_C] = { { type = 1, cost = 10 }, { type = 4, cost = 5, minCost = 1 } } -- rage + combo points
        ctl.known[fs.SPENDER_C] = true
        ctl.Fire("SPELLS_CHANGED")
        assert.are.same({ true, false }, { I.ab.multiCost[3], I.ab.multiCost[1] })
        ctl.usable[fs.SPENDER_C] = { false, true } -- "short": of rage or of the combo point?
        drain(5)
        assert.are.equal(100, VS.Power(fs.RAGE, 5).hi) -- no rung
        ctl.usable[fs.SPENDER_C] = { true, false }
        drain(6)
        assert.are.equal(0, VS.Power(fs.RAGE, 6).lo) -- nor from its usable answer
    end)

    it("reads the second-cost flag at combat end after a build in combat", function()
        ctl.costs[fs.SPENDER_C] = { { type = 1, cost = 10 }, { type = 4, cost = 5, minCost = 1 } }
        ctl.known[fs.SPENDER_C] = true
        ctl.Fire("PLAYER_REGEN_DISABLED")
        I.Build(fs.def(fs.new(9)), 1) -- a /reload in combat
        assert.is_false(I.ab.multiCost[3])
        ctl.Fire("PLAYER_REGEN_ENABLED")
        assert.are.same({ true, 10 }, { I.ab.multiCost[3], I.ab.readCost[3] })
    end)

    it("prices a fraction cost from its pool's base, which a plain cost read out of combat teaches", function()
        local h = fs.new(9)
        h.Class.abilities.spender_c.spend = 0.055 -- a percent-of-base cost
        local def = fs.def(h)
        def.resources[1].base = 200 -- the pack's fallback
        I.Build(def, 1)
        ctl.known[fs.SPENDER_C] = true
        assert.are.same({ 11, 200 }, { I.CostOf(3), VS.BasePower(fs.RAGE) }) -- 0.055 x 200, before any read
        ctl.costs[fs.SPENDER_C] = { { type = 1, cost = 12 } }
        ctl.Fire("SPELLS_CHANGED")
        assert.are.same({ 12, 218 }, { I.CostOf(3), VS.BasePower(fs.RAGE) }) -- the base nearest 12 / 0.055 = 218.2
        ctl.Fire("SPELLS_CHANGED") -- a read the base prices keeps it
        assert.are.equal(218, VS.BasePower(fs.RAGE))
        ctl.costs[fs.SPENDER_C] = { { type = 1, cost = 14 } }
        ctl.Fire("PLAYER_LEVEL_UP", 21) -- a new level's base
        assert.are.same({ 14, 255 }, { I.CostOf(3), VS.BasePower(fs.RAGE) })
        ctl.Fire("PLAYER_REGEN_DISABLED")
        ctl.costs[fs.SPENDER_C] = { { type = 1, cost = 20 } }
        ctl.Fire("SPELLS_CHANGED") -- no cost read in combat
        assert.are.equal(255, VS.BasePower(fs.RAGE))
        def.resources[1].base = nil -- no base: a fraction of the maximum, as Hekili prices it
        I.Build(def, 1)
        assert.are.same({ 5.5, nil }, { I.CostOf(3), VS.BasePower(fs.RAGE) })
    end)

    it("prices a declared percent-of-base cost (spendBase) at any magnitude, scalar or function", function()
        local h = fs.new(9)
        local function charged() -- a cost that grows past the base with the stacks, read in the belief's context
            return 0.4 * 3.5
        end
        local a, c = h.Class.abilities.spender_a, h.Class.abilities.spender_c
        a.spend, a.declaredSpend, a.spendBase = charged, charged, true
        c.spend, c.spendBase = 1.4, true
        local def = fs.def(h)
        def.resources[1].base = 200
        I.Build(def, 1)
        assert.are.same({ 280, 280 }, { I.CostOf(1), I.CostOf(3) }) -- 1.4 x 200, not 1.4 points
        c.spend, c.spendBase = 0.5, nil
        a.spend, a.declaredSpend, a.spendBase = 40, nil, nil
        I.Build(def, 1)
        assert.are.same({ 40, 100 }, { I.CostOf(1), I.CostOf(3) }) -- no flag: flat 40, and 0.5 of the base
    end)

    it("learns the base after the talent walk, from the read with the largest fraction", function()
        local h = fs.new(9)
        local function scaled() -- a talent-scaled percent-of-base cost, read in the belief's context
            return 0.5 * (1 - 0.1 * talent.talent_a.rank)
        end
        local a, c = h.Class.abilities.spender_a, h.Class.abilities.spender_c
        a.spend, a.declaredSpend = scaled, scaled
        c.spend = 0.03
        local def = fs.def(h)
        def.resources[1].base = 200
        I.Build(def, 1)
        -- the true base 310: at rank 2 spender_a costs 0.4 x 310 = 124, spender_c 0.03 x 310 = 9.3, so 9
        ctl.known[fs.SPENDER_A], ctl.known[fs.SPENDER_C] = true, true
        ctl.costs[fs.SPENDER_A] = { { type = 1, cost = 124 } }
        ctl.costs[fs.SPENDER_C] = { { type = 1, cost = 9 } }
        ctl.traits = { config = 1, trees = { 7 }, nodeIDs = { 70 }, nodes = {}, defs = { [700] = 1011 } }
        ctl.traits.nodes[70] = { entryIDs = { 700 }, activeRank = 2 } -- first known in the same SPELLS_CHANGED
        ctl.Fire("SPELLS_CHANGED")
        assert.are.same({ 2, 310 }, { VS.Talent(1011), VS.BasePower(fs.RAGE) })
        assert.are.same({ 124, 9 }, { I.CostOf(1), I.CostOf(3) })
    end)

    -- A passive talent's cost modifier (talent-gated, no aura) is always in scope: the read is the whole price cut by
    -- its known factor, so it still teaches the base (cost / (f x the factor)); an aura's modifier, which comes and goes,
    -- still blocks the read.
    local function passiveCut(auraMod)
        local h = fs.new(9)
        h.Class.abilities.spender_a.spend, h.Class.abilities.spender_c.spend = 0.11, 0.139
        local def = fs.def(h)
        def.resources[1].base = 1720 -- the pack's top-level base
        local cut = { talent = "talent_a", pct = { -0.03, -0.06, -0.09 }, spells = { fs.SPENDER_A, fs.SPENDER_C } }
        def.resources[1].costMods = { cut, auraMod }
        I.Build(def, 1)
        ctl.known[fs.SPENDER_A] = true
        ctl.traits = { config = 1, trees = { 7 }, nodeIDs = { 70 }, nodes = {}, defs = { [700] = 1011 } }
        ctl.traits.nodes[70] = { entryIDs = { 700 }, activeRank = 3 }
    end

    it("learns the base from a read a passive talent's cost modifier cuts", function()
        passiveCut()
        -- the true base 800: spender_a costs 0.11 x 800 = 88 whole, cut 9% = 80.08, read 80
        ctl.costs[fs.SPENDER_A] = { { type = 1, cost = 80 } }
        ctl.Fire("SPELLS_CHANGED")
        -- 80 is only 88 cut (87 reads 79, 89 reads 81), so the base nearest 88 / 0.11 = 800; spender_c then 0.139 x 800
        -- = 111 whole, cut 101.01
        assert.are.same({ 3, 800 }, { VS.Talent(1011), VS.BasePower(fs.RAGE) })
        assert.is_true(math.abs(I.CostOf(3) - 111 * 0.91) < 1e-9, tostring(I.CostOf(3)))
    end)

    it("learns the base from a read two passive talents' cost modifiers cut, their factors multiplied", function()
        passiveCut({ talent = "talent_a", pct = -0.5, spells = { fs.SPENDER_A } })
        -- the true base 800: 88 whole, cut to 88 x 0.91 x 0.5 = 40.04, read 40; 87 (39.585) and 89 (40.495) read 40 too,
        -- so the wholes 87..89 and the base nearest 88 / 0.11 = 800
        ctl.costs[fs.SPENDER_A] = { { type = 1, cost = 40 } }
        ctl.Fire("SPELLS_CHANGED")
        assert.are.same({ 3, 800 }, { VS.Talent(1011), VS.BasePower(fs.RAGE) })
    end)

    -- A mixed pool: spender_a's read uncut (fraction fa), spender_c's cut by the talent's rank 1 (3%, fraction fc); the
    -- pack's base `pack`, the reads given.
    local function mixedCut(fa, fc, pack, readA, readC)
        local h = fs.new(9)
        h.Class.abilities.spender_a.spend, h.Class.abilities.spender_c.spend = fa, fc
        local def = fs.def(h)
        def.resources[1].base = pack
        def.resources[1].costMods =
            { { talent = "talent_a", pct = { -0.03, -0.06, -0.09 }, spells = { fs.SPENDER_C } } }
        I.Build(def, 1)
        ctl.known[fs.SPENDER_A], ctl.known[fs.SPENDER_C] = true, true
        ctl.traits = { config = 1, trees = { 7 }, nodeIDs = { 70 }, nodes = {}, defs = { [700] = 1011 } }
        ctl.traits.nodes[70] = { entryIDs = { 700 }, activeRank = 1 }
        ctl.costs[fs.SPENDER_A], ctl.costs[fs.SPENDER_C] =
            { { type = 1, cost = readA } }, { { type = 1, cost = readC } }
        ctl.Fire("SPELLS_CHANGED")
        return VS.BasePower(fs.RAGE)
    end

    -- An uncut read has no rounding doubt: a cut read wins only when its half-width under either rounding of the cut
    -- read, (1.5 / m + 0.5) / f, is below the uncut one's 0.5 / f.
    it("learns from the uncut read unless a cut read is finer under either rounding", function()
        -- the true base 321: 11% reads 35 (35.31); 12% is 39 whole (38.52), cut 3% 37.83, read 38. Uncut half-width
        -- 4.5 against the cut's 17.0: the base nearest 35 / 0.11 = 318.2 (the cut read alone: 39 / 0.12 = 325)
        assert.are.equal(318, mixedCut(0.11, 0.12, 1720, 35, 38))
        -- the true base 810: 3% reads 24 (24.3); 55% is 446 whole (445.5), cut 432.62, read 433. Cut half-width 3.7
        -- against 16.7: 433 is only 446 cut, the base nearest 446 / 0.55 = 810.9 (the uncut read: 24 / 0.03 = 800)
        assert.are.equal(811, mixedCut(0.03, 0.55, 1720, 24, 433))
    end)

    -- The pack's base stays only while it prices the finest uncut read exactly, as with no cut read, even when a finer
    -- cut read's looser keep test (either rounding) would hold it.
    it("relearns a pack base the cut read would keep but the uncut read misprices", function()
        -- the true base 613: 3% reads 18 (18.39); 35% is 215 whole (214.55), cut 208.55, read 209. The pack's 617 prices
        -- the cut read 216 x 0.97 = 209.52 (kept truncated) but the uncut 19 (18.51): relearnt from the finer cut read,
        -- 209 is only 215 cut, the base nearest 215 / 0.35 = 614.3
        assert.are.equal(614, mixedCut(0.03, 0.35, 617, 18, 209))
    end)

    it("learns no base from a read a passive talent's flat cost modifier cuts", function()
        passiveCut({ talent = "talent_a", flat = -5, spells = { fs.SPENDER_A } })
        ctl.costs[fs.SPENDER_A] = { { type = 1, cost = 75 } }
        ctl.Fire("SPELLS_CHANGED")
        assert.are.same({ 3, 1720 }, { VS.Talent(1011), VS.BasePower(fs.RAGE) })
    end)

    it("keeps the pack's base when a cut read is that base's whole price cut and rounded either way", function()
        passiveCut()
        -- at the true base 1720: 189 whole, cut 9% = 171.99, a read of 172 (to the nearest) or 171 (truncated)
        for _, read in ipairs({ 172, 171 }) do
            ctl.costs[fs.SPENDER_A] = { { type = 1, cost = read } }
            ctl.Fire("SPELLS_CHANGED")
            assert.are.equal(1720, VS.BasePower(fs.RAGE), read)
        end
    end)

    it("learns no base from a read an aura's cost modifier cuts", function()
        passiveCut({ aura = "spender_c", pct = -0.5, spells = { fs.SPENDER_A } })
        I.AuraModel(1, I.auras.bySpell[fs.SPENDER_C], 1, 20, 1, 1, Obs.CastSuccess, false)
        I.clock = 1
        ctl.costs[fs.SPENDER_A] = { { type = 1, cost = 40 } } -- 80 halved: no read of the base alone
        ctl.Fire("SPELLS_CHANGED")
        assert.are.same({ 3, 1720 }, { VS.Talent(1011), VS.BasePower(fs.RAGE) })
        assert.is_true(math.abs(I.CostOf(1) - 189 * 0.91 * 0.5) < 1e-9, tostring(I.CostOf(1))) -- the aura is up
    end)

    it("walks the talent tree into ranks by registered spell ID, and defers a walk in combat", function()
        ctl.traits = { config = 1, trees = { 7 }, nodeIDs = { 70 }, nodes = {}, defs = { [700] = 1011 } }
        ctl.traits.nodes[70] = { entryIDs = { 700 }, activeRank = 2 }
        ctl.Fire("TRAIT_CONFIG_UPDATED")
        assert.are.equal(2, VS.Talent(1011))
        local gen = VS.TalentGen()
        ctl.Fire("PLAYER_REGEN_DISABLED")
        ctl.traits.nodes[70].activeRank = 3
        ctl.Fire("TRAIT_CONFIG_UPDATED")
        assert.are.equal(2, VS.Talent(1011))
        ctl.Fire("PLAYER_REGEN_ENABLED")
        drain(6)
        assert.are.same({ 3, gen + 1 }, { VS.Talent(1011), VS.TalentGen() })
        assert.are.equal(0, VS.Talent(99999))
        assert.are.equal("unused", S.status["talent walk aliases"])
        assert.is_truthy(VS.Snapshot():find("talent walk unmatched: 0\n", 1, true))
    end)

    it("names the definition spells the walk could not match", function()
        local defs = { [700] = 1011, [710] = 54321, [720] = 65432 }
        ctl.traits = { config = 1, trees = { 7 }, nodeIDs = { 70, 71, 72 }, nodes = {}, defs = defs }
        ctl.traits.nodes[70] = { entryIDs = { 700 }, activeRank = 2 }
        ctl.traits.nodes[71] = { entryIDs = { 710 }, activeRank = 1 }
        ctl.traits.nodes[72] = { entryIDs = { 720 }, activeRank = 0 } -- untaken: not listed
        ctl.Fire("TRAIT_CONFIG_UPDATED")
        assert.are.equal(2, VS.Talent(1011))
        assert.is_truthy(VS.Snapshot():find("talent walk unmatched: 1 [54321]\n", 1, true))
        I.TALENT_UNMATCHED = 1 -- overflow: the true count, only `cap` IDs
        ctl.traits.nodes[72].activeRank = 1
        ctl.Fire("TRAIT_CONFIG_UPDATED")
        assert.is_truthy(VS.Snapshot():find("talent walk unmatched: 2 [54321]\n", 1, true))
    end)

    it("reads totems out of combat and takes an update in combat with no cast as a destruction", function()
        ctl.totems[1] = { name = "Totem", start = 2, duration = 30, icon = 55, spell = 1234 }
        drain(5)
        assert.are.same({ 1234, "Totem", 55, 2, 30 }, { VS.TotemFacts(1) })
        assert.are.equal(32, VS.Totem(1, 5).est)
        ctl.Fire("PLAYER_REGEN_DISABLED")
        ctl.now = 8
        ctl.Fire("PLAYER_TOTEM_UPDATE", 1)
        drain(8)
        assert.is_nil(VS.Totem(1, 8))
        assert.is_nil(VS.TotemFacts(1))
    end)

    it("times the target's cast by castBarID", function()
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_START", "target", fake.SECRET, fake.SECRET, 77)
        drain(10)
        assert.are.same({ false, 77, 10, -1, false }, { VS.TargetCastFacts() })
        assert.are.equal(10 + I.TARGET_CAST_DEFAULT, VS.TargetCast(10.5).est)
        ctl.Fire("UNIT_SPELLCAST_INTERRUPTIBLE", "target")
        drain(10.6)
        assert.are.equal(1, select(4, VS.TargetCastFacts()))
        ctl.Fire("UNIT_SPELLCAST_INTERRUPTED", "target", fake.SECRET, fake.SECRET, "Player-1", 77)
        drain(11)
        assert.is_nil(VS.TargetCastFacts())
        assert.is_nil(VS.TargetCast(11))
    end)

    -- L1717 (c): the swap goes straight into the log, a cast event waits for the frame's flush; a cast heard before a
    -- target change in the same frame is the old target's, one heard after it the new target's.
    it("keeps a target cast heard before a same-frame target change off the new target", function()
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_START", "target", fake.SECRET, fake.SECRET, 77)
        ctl.guid.target = "Creature-2"
        ctl.Fire("PLAYER_TARGET_CHANGED")
        drain(10)
        assert.is_nil(VS.TargetCastFacts())
        ctl.now = 11
        ctl.guid.target = "Creature-3"
        ctl.Fire("PLAYER_TARGET_CHANGED")
        ctl.Fire("UNIT_SPELLCAST_CHANNEL_START", "target", fake.SECRET, fake.SECRET, 78)
        drain(11)
        assert.are.same({ true, 78, 11, -1, false }, { VS.TargetCastFacts() })
    end)

    it("reports a dead plate to the unit registry, and asks no plate's range", function()
        for k = 1, 5 do
            local tok = "nameplate" .. k
            ctl.exists[tok], ctl.guid[tok], ctl.inRange[tok] = true, "Creature-" .. (k + 10), true
            ctl.Fire("NAME_PLATE_UNIT_ADDED", tok)
        end
        ctl.dead.nameplate3 = true
        local asked, inRange = 0, api.C_Spell.IsSpellInRange
        api.C_Spell.IsSpellInRange = function(id, unit)
            if unit ~= "target" then
                asked = asked + 1
            end
            return inRange(id, unit)
        end
        drain(3)
        api.C_Spell.IsSpellInRange = inRange
        assert.are.equal(0, asked)
        assert.is_true(I.Units.IsDead(I.Units.Uid(5))) -- nameplate3 is the registry's token 5
        assert.is_false(I.Units.IsDead(I.Units.Uid(3)))
    end)

    -- range plan R2 (owner amendment 2026-11-11): the bracket is LibRangeCheck's (fake_api's double: 5 yd steps)
    it("brackets the target's distance from LibRangeCheck, keeping the last through brief silences", function()
        ctl.known[fs.SPENDER_A], ctl.known[fs.SPENDER_C] = true, true
        ctl.ranges[fs.SPENDER_A], ctl.ranges[fs.SPENDER_C] = { 0, 5 }, { 8, 35 } -- a melee strike, a band
        ctl.Fire("SPELLS_CHANGED")
        assert.are.same({ 5, 35 }, { I.ab.rMax[1], I.ab.rMax[3] })
        assert.are.equal(0, I.ab.rMax[2]) -- on the next swing: never asked
        ctl.distance.target = fake.SECRET
        ctl.Fire("PLAYER_TARGET_CHANGED")
        drain(2)
        assert.are.equal("unknown", VS.TargetRange().basis) -- a target, no plain answer yet
        local function bracket(d, t)
            ctl.distance.target = d
            drain(t)
            local r = VS.TargetRange()
            return { r.lo, r.hi, r.est, r.basis }
        end
        assert.are.same({ 0, 5, 2.5, "observed" }, bracket(2, 3))
        assert.are.same({ 15, 20, 17.5, "observed" }, bracket(20, 4))
        assert.are.equal(4, VS.TargetRange().last.observed.t) -- when it was read (Events/Kinds.lua's rangeLow)
        assert.are.same({ 5, 10, 7.5, "observed" }, bracket(6, 5))
        assert.are.same({ 100, math.huge, 100, "observed" }, bracket(150, 6)) -- past the last check: no upper bound
        assert.are.same({ 100, math.huge, 100, "observed" }, bracket(fake.SECRET, 7)) -- secret: the last stays
        ctl.rangeLib = "none"
        assert.are.same({ 100, math.huge, 100, "observed" }, bracket(20, 7.4)) -- silent: the last stays (under 1.5 s)
        assert.are.equal(6, VS.TargetRange().last.observed.t)
        ctl.rangeLib, ctl.distance.target = nil, fake.SECRET
        ctl.Fire("PLAYER_TARGET_CHANGED")
        drain(9)
        assert.are.equal("unknown", VS.TargetRange().basis) -- a swap forgets it until the next plain answer
        assert.are.same({ 0, 5, 2.5, "observed" }, bracket(3, 10))
        -- the Map restriction: a secret GUID takes no memory slot, and the library still answers for the target
        ctl.guid.target = fake.SECRET
        ctl.Fire("PLAYER_TARGET_CHANGED")
        drain(11)
        assert.are.same({ 15, 20, 17.5, "observed" }, bracket(18, 12))
    end)

    -- batch review I1: a library that stops answering plain in combat never freezes the bracket for the fight
    it("ages the bracket to unknown after 1.5 s with no plain answer, the next plain answer restoring it", function()
        ctl.Fire("PLAYER_REGEN_DISABLED")
        local function bracket(d, t)
            ctl.distance.target = d
            drain(t)
            local r = VS.TargetRange()
            return { r.lo, r.hi, r.basis }
        end
        local logged = 0
        I.On(Obs.TargetRange, function()
            logged = logged + 1
        end)
        local function rows()
            return logged
        end
        local unknown = { 0, math.huge, "unknown" }
        for _, map in ipairs({ false, true }) do -- the second pass under the Map restriction: a secret target GUID
            ctl.guid.target = map and fake.SECRET or "Creature-1"
            ctl.rangeLib = nil
            ctl.Fire("PLAYER_TARGET_CHANGED")
            local t = map and 20 or 2
            assert.are.same({ 15, 20, "observed" }, bracket(18, t))
            for _, how in ipairs({ "raise", "none" }) do
                ctl.rangeLib = how
                assert.are.same({ 15, 20, "observed" }, bracket(18, t + 1)) -- 1 s: kept
                assert.are.same(unknown, bracket(18, t + 1.5)) -- 1.5 s with no plain answer: unknown
                local n = rows()
                assert.are.same(unknown, bracket(18, t + 2)) -- logged once
                assert.are.equal(n, rows())
                ctl.rangeLib = nil
                assert.are.same({ 15, 20, "observed" }, bracket(18, t + 2.5)) -- the same bracket again: back
                t = t + 2.5
            end
            ctl.distance.target = fake.SECRET -- a secret answer counts as none too
            assert.are.same({ 15, 20, "observed" }, bracket(fake.SECRET, t + 1))
            assert.are.same(unknown, bracket(fake.SECRET, t + 1.5))
            ctl.Fire("PLAYER_TARGET_CHANGED") -- a swap still forgets at once
            assert.are.same({ 5, 10, "observed" }, bracket(7, t + 1.6))
            ctl.Fire("PLAYER_TARGET_CHANGED")
            assert.are.same(unknown, bracket(fake.SECRET, t + 1.7))
        end
    end)

    it("reads the live client's maxRange 0 on a hostile strike as melee, never a self-centred spell's", function()
        I.Build(fs.def(fs.new(9, false, false, true)), 1) -- 1 spender_a (friendly), 3 spender_c, 4 spender_f, 6 spender_m
        for _, id in ipairs({ fs.SPENDER_A, fs.SPENDER_C, fs.SPENDER_F, fs.SPENDER_M }) do
            ctl.known[id] = true
        end
        -- the live shape: a strike reads maxRange 0 and answers against 5 yd; a self-centred spell reads 0, answers nil
        ctl.ranges[fs.SPENDER_A], ctl.ranges[fs.SPENDER_C] = { 0, 0, 5 }, { 0, 0, 5 }
        ctl.ranges[fs.SPENDER_F], ctl.ranges[fs.SPENDER_M] = { 0, 0 }, { 0, 30 }
        ctl.Fire("SPELLS_CHANGED")
        -- a: not hostile, never asked; f: asked as melee, but its nil answer is skipped (no range check)
        assert.are.same({ 0, 5, 5, 30 }, { I.ab.rMax[1], I.ab.rMax[3], I.ab.rMax[4], I.ab.rMax[6] })
        -- the per-ability answers (action.<key>.in_range): 0 for none, else the client's plain answer
        local function answers(d, t)
            ctl.distance.target = d
            drain(t)
            local A = I.rangeAnswer
            return { A[1], A[3], A[4], A[6] }
        end
        ctl.Fire("PLAYER_TARGET_CHANGED")
        drain(2)
        assert.are.same({ 0, true, 0, true }, answers(3, 3))
        assert.are.same({ 0, false, 0, true }, answers(20, 4))
        assert.are.same({ 15, 20 }, { VS.TargetRange().lo, VS.TargetRange().hi }) -- the library's bracket
    end)

    it("reads the player's health when plain and caches the stats out of combat", function()
        ctl.healthMax, ctl.unitHealth.player = 1000, 500 -- a plain read (live reads it secret always, L1710)
        drain(2)
        assert.are.equal(0.5, VS.Health("player", 2).est)
        assert.are.equal(1000, VS.HealthMax("player"))
        assert.are.same({ 1, 100 }, { VS.Health("target", 2).est, VS.HealthMax("target") })
        assert.are.equal(30, VS.TTD("target", 2).est)
        assert.are.same({ 0, 0, 0, 0, 0, 0, 0 }, { VS.Stat("UnitStat", 1) })
        assert.are.same({ 0, 0, 0, 0, 0, 0, 0 }, { VS.Stat("NoSuchStat") })
    end)

    it("reads the player's health as full while the client keeps it secret, the plain value again after", function()
        ctl.healthMax, ctl.unitHealth.player = 1000, 300 -- a plain read (live reads it secret always, L1710)
        drain(2)
        assert.are.equal(0.3, VS.Health("player", 2).est) -- out of combat, plain: honoured
        ctl.Fire("PLAYER_REGEN_DISABLED") -- the pull: the plain read from before it is forgotten at once
        ctl.Tick(2.5)
        I.Fold(2.5, false) -- before the next poll
        local h = VS.Health("player", 2.5)
        assert.are.same({ 1, "default", 0 }, { h.est, h.basis, h.conf })
        ctl.unitHealth.player = fake.SECRET -- secret in combat
        drain(3)
        h = VS.Health("player", 3)
        assert.are.same({ 1, "default", 0 }, { h.est, h.basis, h.conf })
        drain(4)
        assert.are.equal(1, VS.Health("player", 4).est) -- every secret poll the same: no flicker
        ctl.unitHealth.player = 400
        drain(5)
        assert.are.equal(0.4, VS.Health("player", 5).est)
    end)
end)
