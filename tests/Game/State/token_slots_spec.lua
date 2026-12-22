-- tests/Game/State/token_slots_spec.lua: the target's memory slots under Map (tab-targeting plan §4-§5, lane T2m;
-- unit-registry spec §2.8). Under the Map restriction the target's GUID is secret; the slot is keyed by a stable ID: the
-- ID of the plate whose UnitIsUnit("target", "nameplateK") answers true, else a new one per target change. Scenarios
-- also run with plain GUIDs: the answers must match.
local load = require("Game.State.helpers.load")
local fake = require("Game.State.helpers.fake_api")
local fs = require("Game.State.helpers.fake_spec")

describe("token-keyed target memory (lane T2m)", function()
    local VS, I, S, Obs, ctl, api, def, ti, ns
    local REND = 2 -- the target debuff (fs.SPENDER_C)
    local world -- "token": secret GUIDs, plates answer; "guid": plain GUIDs (the twin)

    local function fold(t)
        ctl.now = t
        ctl.Tick(t)
        S.RunPolls(t)
        I.Fold(t, false)
        I.Settle(t)
    end

    -- Targets mob k (its plate is nameplateK in the token world; Creature-K in the twin); nil: no target. The drain
    -- follows at t + 0.05 (a later frame).
    local function tab(k, t)
        ctl.now = t
        if world == "token" then
            ctl.guid.target = k and fake.SECRET or nil
            ctl.unitIs.target = k and ("nameplate" .. k) or nil
        else
            ctl.guid.target = k and ("Creature-" .. k) or nil
        end
        ctl.Fire("PLAYER_TARGET_CHANGED")
        fold(t + 0.05)
    end
    local function plate(event, k, t)
        ctl.now = t
        ctl.Fire(event, "nameplate" .. k)
    end
    -- Our cast of the debuff on the current target, as Families/Now.lua writes it: the record, then ours.
    local function castX(t, d, stacks)
        I.AuraModel(2, REND, t, t + d, stacks or 1, t, Obs.CastSuccess, true)
        I.AuraOurs(2, REND)
    end
    local function est(t)
        local r = VS.Aura("target", fs.SPENDER_C, t)
        return r and r.est
    end
    local function near(want, got, label)
        assert.is_true(got ~= nil and math.abs(got - want) < 1e-9, (label or "") .. " " .. tostring(got))
    end
    -- The target's AuraGen moves over n folds from t on, 0.02 s apart, with no cast and no edge (flicker: review m4).
    local function quiet(t, n)
        local gen = VS.AuraGen("target")
        for k = 0, (n or 4) - 1 do
            fold(t + k * 0.02)
        end
        return VS.AuraGen("target") - gen
    end
    local function keys()
        local n = 0
        for s = 1, I.TARGET_CAP do
            if type(I.targetKeys[s]) == "number" then
                n = n + 1
            end
        end
        return n
    end

    -- w: the world; plates: how many plates are up (default 3); cdm: the Cooldown Manager tracks the debuff; prep(def):
    -- runs before the build.
    local function start(w, plates, cdm, prep)
        world = w
        api, ctl = fake.new()
        ns = load.module()
        VS, I = ns.VirtualState, ns.VirtualStateInternal
        S, Obs = I.Sources, VS.Obs
        ctl.guid.target = nil
        ctl.now = 1
        def = fs.def(fs.new(9))
        if cdm then
            ctl.viewer.sets[2] = { 502 }
            ctl.viewer.infos[502] = { spellID = fs.SPENDER_C }
            ti = ctl.ViewerItem("BuffIconCooldownViewer", 1, 502)
            def.providers = { presence = "router", viewer = true }
        end
        if prep then
            prep(def)
        end
        I.Build(def, 1)
        VS.Start(api)
        for k = 1, plates or 3 do
            plate("NAME_PLATE_UNIT_ADDED", k, 1)
        end
        fold(1)
        ctl.Fire("PLAYER_REGEN_DISABLED")
        ctl.auras.player.HELPFUL[1] = fake.SECRET -- both walks secret in combat
        ctl.auras.target.HARMFUL[1] = fake.SECRET
        ctl.Fire("UNIT_AURA", "player")
        ctl.Fire("UNIT_AURA", "target")
        fold(2)
    end

    local WORLDS = { "token", "guid" }

    it("remembers each mob's debuff across tabs; the plain-GUID twin gives the same answers (task 3)", function()
        local got = {}
        for _, w in ipairs(WORLDS) do
            start(w)
            local out = {}
            tab(1, 10)
            castX(10.1, 15, 3) -- on A: expires 25.1, 3 stacks
            tab(2, 13)
            out[#out + 1] = est(13.1) or "down"
            castX(14, 15) -- on B: 29
            tab(1, 17)
            out[#out + 1] = est(17.1) or "down"
            out[#out + 1] = select(2, VS.Aura("target", fs.SPENDER_C, 17.1)) or 0
            local gen = VS.AuraGen("target")
            for t = 17.5, 19, 0.5 do -- no cast, no edge: no change (flicker)
                fold(t)
            end
            out[#out + 1] = VS.AuraGen("target") - gen
            tab(2, 19.5)
            out[#out + 1] = est(19.6) or "down"
            if w == "token" then
                assert.is_true(I.curSlot > 0, "a plate keyed a memory slot")
            end
            got[w] = out
        end
        assert.are.same({ "down", 25.1, 3, 0, 29 }, got.token)
        assert.are.same(got.guid, got.token)
    end)

    it("a plate's REMOVED or ADDED forgets the memory keyed by it (task 4)", function()
        start("token")
        tab(1, 10)
        castX(10.1, 15)
        tab(2, 10.5)
        tab(1, 10.7)
        near(25.1, est(10.8), "control: remembered while plate 1 stayed up")
        assert.are.equal(0, quiet(10.8), "no flicker on the remembered record")
        tab(2, 11)
        plate("NAME_PLATE_UNIT_REMOVED", 1, 11.5)
        plate("NAME_PLATE_UNIT_ADDED", 1, 11.6) -- another mob took plate 1
        fold(11.7)
        tab(1, 12)
        assert.is_nil(est(12.1), "REMOVED then ADDED")
        assert.are.equal(0, quiet(12.1), "no flicker on the forgotten record")
        castX(12.2, 15)
        tab(2, 13)
        plate("NAME_PLATE_UNIT_ADDED", 1, 13.5) -- an ADDED with no REMOVED: a new mob all the same
        fold(13.6)
        tab(1, 14)
        assert.is_nil(est(14.1), "ADDED alone")
        tab(2, 15)
        plate("NAME_PLATE_UNIT_REMOVED", 1, 15.5)
        tab(1, 16) -- UnitIsUnit still names nameplate1, but no plate 1 is up: no plate answers, so a new ID
        assert.is_true(I.curSlot > 0)
        assert.are.equal(0, I.plateID[1], "the number forgot its ID")
        assert.is_nil(est(16.1))
    end)

    it(
        "a plate lost while targeted keeps the live record, a death does not; its memory goes at the tab (task 5)",
        function()
            for _, dies in ipairs({ false, true }) do
                start("token")
                local gone = {}
                I.On(Obs.TargetGone, function(o)
                    gone[#gone + 1] = o.a
                end)
                tab(1, 10)
                castX(10.1, 15)
                local slot = I.curSlot
                assert.is_true(slot > 0)
                ctl.dead.target = dies or nil
                plate("NAME_PLATE_UNIT_REMOVED", 1, 11)
                fold(11.1)
                assert.are.equal(not dies and 25.1 or nil, est(11.1), "the live record stands; a death takes it")
                assert.are.equal(0, quiet(11.2), "no flicker on the orphan")
                assert.are.equal(not dies, VS.Health("target", 11.1).est > 0)
                -- a lost plate logs no TargetGone for the current slot: it would read as a death. Poll 4's death does, once
                -- (TIF-B: the debuffs go as in the open world; the slot and its orphan stand until the tab)
                assert.are.same(dies and { slot } or {}, gone)
                ctl.unitIs.target = nil -- another mob takes the number: it adopts nothing
                plate("NAME_PLATE_UNIT_ADDED", 1, 12)
                fold(12.1)
                assert.are.equal(not dies and 25.1 or nil, est(12.1), "unchanged")
                ctl.dead.target = nil
                tab(2, 13)
                assert.are.same(dies and { slot, slot } or { slot }, gone) -- forgotten at the tab away
                tab(1, 14)
                assert.is_nil(est(14.1), "the orphan was forgotten")
                assert.are.equal(0, quiet(14.1), "no flicker after the release")
            end
        end
    )

    it("a target no plate answers for takes a slot of a new ID, forgotten at the tab away (task 6)", function()
        start("token", 0) -- plates off: none up
        tab(1, 10)
        assert.is_true(I.curSlot > 0)
        castX(10.1, 15)
        tab(2, 13)
        tab(1, 17)
        assert.is_nil(est(17.1))
        assert.are.equal(0, quiet(17.1), "no flicker on the new ID")
        start("token") -- plates up, UnitIsUnit answers for none
        ctl.guid.target, ctl.unitIs.target = fake.SECRET, nil
        ctl.Fire("PLAYER_TARGET_CHANGED")
        fold(10)
        assert.is_true(I.curSlot > 0)
    end)

    it("every compare secret: a new ID, no error, no secret stored (task 6)", function()
        start("token")
        ctl.now = 10
        ctl.guid.target, ctl.unitIs.target = fake.SECRET, fake.SECRET
        ctl.Fire("PLAYER_TARGET_CHANGED")
        plate("NAME_PLATE_UNIT_ADDED", 4, 10.01) -- the adoption's compare is secret too
        fold(10.05)
        assert.is_true(I.curSlot > 0)
        assert.are.equal(0, fake.secretsIn(I.plateID))
        assert.are.equal(0, fake.secretsIn(I.targetKeys))
        assert.are.equal(0, fake.secretsIn(I.Plates.active))
    end)

    it("40 plates and 17 mobs in turn: the least recently used is forgotten, as with GUIDs (task 6)", function()
        local got = {}
        for _, w in ipairs(WORLDS) do
            start(w, 40)
            tab(1, 10)
            castX(10.1, 15)
            for k = 2, 17 do
                tab(k, 10 + k * 0.1)
            end
            tab(17, 12.5)
            castX(12.6, 15)
            tab(1, 13) -- mob 1's slot went to mob 17
            got[w] = { est(13.1) or "down", I.curSlot }
            tab(17, 13.5)
            got[w][3] = est(13.6) or "down"
            got[w][4] = quiet(13.6) -- no flicker
        end
        assert.are.equal("down", got.token[1])
        near(27.6, got.token[3], "mob 17 remembered")
        assert.are.equal(0, got.token[4])
        assert.are.same(got.guid, got.token)
    end)

    it("a flip between the key spaces forgets all memory, both ways (task 6, review F6)", function()
        start("guid")
        tab(1, 10)
        castX(10.1, 15) -- remembered under Creature-1
        world = "token"
        tab(2, 11) -- the GUID reads secret now: every GUID slot is forgotten
        castX(11.1, 15) -- remembered under plate 2
        world = "guid"
        tab(1, 12) -- plain again: every plate slot is forgotten
        assert.is_nil(est(12.1), "Creature-1 forgotten at the first flip")
        assert.are.equal(0, quiet(12.1), "no flicker after a flip")
        world = "token"
        tab(2, 13)
        assert.is_nil(est(13.1), "plate 2 forgotten at the second flip")
    end)

    it("a rebuild in token mode keeps no plate key; the target stays judgeable (task 6, plan §4.4)", function()
        start("token")
        tab(1, 10)
        castX(10.1, 15)
        tab(2, 11)
        assert.are.equal(2, keys())
        I.Build(def, 12) -- the memory arrays are new; the build's swap keys the current target again
        assert.are_not.equal(I.targetSwapN, I.curSwapN, "the build's own swap waits for its fold (review m6)")
        fold(12.1)
        assert.are.equal(1, keys())
        assert.are.equal(I.targetSwapN, I.curSwapN)
        tab(1, 13)
        assert.is_nil(est(13.1))
    end)

    it("a world entry with no rebuild forgets every plate key (task 6, plan §4.4)", function()
        start("token")
        tab(1, 10)
        castX(10.1, 15)
        tab(2, 11)
        ctl.now = 12
        ctl.Fire("PLAYER_ENTERING_WORLD")
        fold(12.05)
        assert.are.equal(0, keys()) -- plate 2 (the target) is an orphan until the next swap
        tab(1, 13)
        assert.is_nil(est(13.1))
    end)

    -- The swap's own walk runs before its fold, against the old target's record, so it reads no remembered aura down
    -- (both worlds, as before T2m); a later plain walk does.
    it(
        "the swap's walk raising keeps the loaded memory; a later plain empty walk clears it, as with GUIDs (task 6)",
        function()
            local got = {}
            for _, w in ipairs(WORLDS) do
                start(w)
                tab(1, 10)
                castX(10.1, 15)
                tab(2, 11)
                ctl.auraError.target = true -- in combat under Map: the target's walk raises
                tab(1, 12)
                local out = { est(12.1) or "down" }
                ctl.auraError.target = nil
                ctl.auras.target.HARMFUL[1] = nil -- out of combat, the walk is plain: nothing on mob A
                ctl.Fire("PLAYER_REGEN_ENABLED")
                tab(2, 13)
                tab(1, 14)
                out[2] = est(14.1) or "down" -- the swap's walk: no down for a record the old target did not hold
                ctl.Fire("UNIT_AURA", "target")
                fold(14.2)
                out[3] = est(14.2) or "down"
                got[w] = out
            end
            assert.are.same({ 25.1, 25.1, "down" }, got.token)
            assert.are.same(got.guid, got.token)
        end
    )

    it("a token slot is never fresh; attackable follows UnitCanAttack (task 6, review F11)", function()
        start("token")
        tab(1, 10)
        assert.are.same({ true, false, true }, { I.th.slot > 0, I.th.fresh, I.th.attackable })
        ctl.friendly.target = true
        tab(2, 11)
        assert.are.same({ true, false, false }, { I.th.slot > 0, I.th.fresh, I.th.attackable })
    end)

    -- Task 7: the Cooldown Manager on a loaded record (cdm-verdict rules unchanged); each script runs in both worlds.
    -- lit: the item on the tab back; past: polls on to 27 (expiry by time at 25 with the item still lit).
    local function cdmScript(w, lit, past)
        start(w, 3, true)
        tab(1, 10)
        castX(10, 15) -- mob A: 25
        ctl.ViewerAura(ti, "target")
        for t = 10.5, 12.5, 0.5 do
            fold(t)
        end
        ctl.now = 13
        ctl.ViewerClear(ti) -- mob B does not carry it
        tab(2, 13)
        for t = 13.1, 16.5, 0.4 do
            fold(t)
        end
        local out = { est(16.5) or "down" }
        if lit then
            ctl.ViewerAura(ti, "target")
        end
        tab(1, 17)
        local gen = VS.AuraGen("target")
        for t = 17.1, 18.1, 0.2 do
            fold(t)
        end
        out[#out + 1] = est(18.1) or "down"
        out[#out + 1] = VS.AuraGen("target") - gen
        if past then
            for t = 18.5, 27, 0.5 do
                fold(t)
                out[#out + 1] = est(t) or "down"
            end
        end
        return out
    end

    it(
        "the CDM on a loaded record: lit keeps the remembered expiry, dark closes ours, as with GUIDs (task 7)",
        function()
            local tok, gid = cdmScript("token", true, true), cdmScript("guid", true, true)
            assert.are.same({ "down", 25, 0 }, { tok[1], tok[2], tok[3] }) -- 25, not the 32.1 seed
            assert.are.same(gid, tok)
            tok, gid = cdmScript("token", false), cdmScript("guid", false)
            assert.are.same(gid, tok)
        end
    )

    it("the snapshot line names the key space, the slot, the keys, an orphan and the counters (task 8)", function()
        local function line()
            return VS.Snapshot():match("target slots [^\n]*")
        end
        start("guid")
        tab(1, 10)
        assert.are.equal("target slots mode=guid cur=1 keys=1 orphan=0 forget=0 noPlate=0", line())
        world = "token"
        tab(1, 11) -- the flip forgets Creature-1's slot
        tab(2, 12)
        local cur = I.curSlot
        plate("NAME_PLATE_UNIT_REMOVED", 2, 12.5)
        assert.are.equal(
            string.format("target slots mode=token cur=%d keys=1 orphan=1 forget=2 noPlate=0", cur),
            line()
        )
        ctl.unitIs.target = nil
        ctl.Fire("PLAYER_TARGET_CHANGED")
        fold(13)
        assert.are.equal(
            string.format("target slots mode=token cur=%d keys=1 orphan=1 forget=2 noPlate=1", I.curSlot),
            line()
        )
    end)

    it("a friendly target read plain (self, a party member) keeps the plate memory (review m1)", function()
        for _, who in ipairs({ "Player-1", "Player-2" }) do -- Player-1 is the fake's own GUID
            start("token")
            tab(1, 10)
            castX(10.1, 15)
            tab(2, 11)
            ctl.now = 12
            ctl.guid.target, ctl.unitIs.target, ctl.friendly.target = who, nil, true
            ctl.Fire("PLAYER_TARGET_CHANGED")
            fold(12.05)
            assert.are.equal(2, keys(), who .. ": no flip, both plate keys kept")
            ctl.friendly.target = nil
            tab(1, 13)
            near(25.1, est(13.1), who .. ": mob A remembered")
        end
    end)

    it("a forgotten slot taken again through the free path loads nothing of its old mob (review m2)", function()
        start("token")
        tab(1, 10)
        castX(10.1, 15, 3)
        local slot = I.curSlot
        tab(2, 11)
        plate("NAME_PLATE_UNIT_REMOVED", 1, 11.5) -- plate 1's slot is forgotten and freed
        fold(11.6)
        tab(3, 12)
        assert.are.equal(slot, I.curSlot, "the free slot was taken again")
        local A = I.auras
        assert.are.same({ 0, 0, 0, 0 }, { A.exp0[2][REND], A.applied[2][REND], A.stacks[2][REND], A.inst[2][REND] })
    end)

    -- "Not the old mob's": not A's, the target before the tab. The target is still B; only its plate went.
    it("a plate edge between a tab and its fold: B's record stands, its slot an orphan (review m3)", function()
        start("token")
        local gone = {}
        I.On(Obs.TargetGone, function(o)
            gone[#gone + 1] = o.a
        end)
        tab(1, 10)
        castX(10.1, 15) -- A: 25.1
        tab(2, 11)
        castX(11.1, 20) -- B: 31.1
        tab(1, 12)
        ctl.now = 13
        ctl.unitIs.target = "nameplate2" -- the tab to B (its GUID secret)
        ctl.Fire("PLAYER_TARGET_CHANGED")
        local slot = I.targetSlot
        plate("NAME_PLATE_UNIT_REMOVED", 2, 13.01) -- before the swap folds
        ctl.unitIs.target = nil -- another mob takes the number
        plate("NAME_PLATE_UNIT_ADDED", 2, 13.02)
        fold(13.05)
        near(31.1, est(13.05), "B's record, not A's")
        assert.are.equal(false, I.targetKeys[slot], "B's slot is an orphan")
        assert.are.same({}, gone)
        assert.is_true(VS.Health("target", 13.05).est > 0)
        tab(1, 14)
        near(25.1, est(14.1), "A still remembered")
        assert.are.same({ slot }, gone) -- released at the next swap
        tab(2, 15)
        assert.is_nil(est(15.1), "plate 2's memory was forgotten")
    end)

    -- Option D (owner decision 2, 2026-11-11): Facade.DebuffCount, the core's count of enemies carrying our debuff: the
    -- target and every remembered slot, by GUID in the open world and by ID under Map; nil when unknown.
    it("Facade.DebuffCount counts the debuff across tabs in both worlds; nil when unknown (option D)", function()
        local got = {}
        for _, w in ipairs(WORLDS) do
            start(w)
            local count = function(t)
                return ns.Facade.DebuffCount(fs.SPENDER_C, t) or "nil"
            end
            local out = {}
            tab(1, 10)
            out[#out + 1] = count(10.05) -- none yet
            castX(10.1, 15) -- on A: 25.1
            tab(2, 13)
            out[#out + 1] = count(13.05) -- A's, remembered
            castX(13.1, 15) -- on B: 28.1
            out[#out + 1] = count(13.2)
            tab(1, 14)
            out[#out + 1] = count(14.05) -- still both
            out[#out + 1] = count(25.2) -- A's ran out
            if w == "token" then
                plate("NAME_PLATE_UNIT_REMOVED", 2, 14.5) -- B's plate left: its memory goes (a known limit)
            else
                ctl.Fire("UNIT_DIED", "Creature-2") -- B died
            end
            fold(14.6)
            out[#out + 1] = count(14.6)
            got[w] = out
        end
        assert.are.same({ 0, 1, 2, 2, 1, 1 }, got.token)
        assert.are.same(got.token, got.guid)
        start("token", 0) -- plates off: the target's ID has no plate, so the count is unknown
        tab(1, 10)
        assert.is_nil(ns.Facade.DebuffCount(fs.SPENDER_C, 10.1))
        start("guid")
        tab(1, 10)
        assert.is_nil(ns.Facade.DebuffCount(999999, 10.1), "an aura the belief does not track: unknown")
        tab(nil, 11)
        assert.is_nil(ns.Facade.DebuffCount(fs.SPENDER_C, 11.1), "no target: no slot")
    end)

    -- Unit-registry spec §2.8 (ledger L1687, L1690, L1696).
    describe("stable IDs", function()
        local gone, swaps
        before_each(function()
            start("token", 2)
            gone, swaps = {}, {}
            I.On(Obs.TargetGone, function(o)
                gone[#gone + 1] = o.a
            end)
            I.On(Obs.TargetSwap, function(o)
                swaps[#swaps + 1] = o.a
            end)
        end)
        -- A target no plate answers for, at t, with no drain.
        local function bare(t)
            ctl.now = t
            ctl.guid.target, ctl.unitIs.target = fake.SECRET, nil
            ctl.Fire("PLAYER_TARGET_CHANGED")
        end
        -- The target change to plate k's mob at t, with no drain.
        local function to(k, t)
            ctl.now = t
            ctl.guid.target, ctl.unitIs.target = fake.SECRET, "nameplate" .. k
            ctl.Fire("PLAYER_TARGET_CHANGED")
        end

        it("a plate added gets a new ID; a removed number forgets it, the other plates keep theirs", function()
            local one, two = I.plateID[1], I.plateID[2]
            assert.is_true(one > 0 and two > 0 and one ~= two)
            plate("NAME_PLATE_UNIT_REMOVED", 1, 10)
            assert.are.same({ 0, two }, { I.plateID[1], I.plateID[2] })
            plate("NAME_PLATE_UNIT_ADDED", 1, 10) -- reused at once
            local again = I.plateID[1]
            assert.is_true(again > 0 and again ~= one and again ~= two)
            assert.are.equal(two, I.plateID[2])
        end)

        it("the target takes its plate's ID, else a new ID per target change", function()
            tab(2, 10)
            assert.are.equal(I.plateID[2], I.targetID)
            bare(11)
            local first = I.targetID
            fold(11.05)
            bare(12)
            fold(12.05)
            assert.is_true(first > 0 and I.targetID > 0 and first ~= I.targetID)
            assert.is_true(first ~= I.plateID[1] and first ~= I.plateID[2])
            assert.are.equal(1, #gone, "the first plate-less ID was forgotten at the tab away")
            tab(nil, 13)
            assert.are.same({ 0, 0 }, { I.targetID, I.curSlot })
        end)

        it("a target with no plate gets poll 14's per-ability range answers", function()
            I.ab.rMax[1], I.ab.known[1] = 5, true
            ctl.inRange.target = true
            bare(10)
            fold(10.05)
            fold(10.2)
            assert.is_true(I.rangeAnswer[1])
            ctl.inRange.target = nil
            ctl.distance.target = 20
            fold(10.4)
            assert.is_false(I.rangeAnswer[1])
        end)

        it("no plate-less ID stays behind: 40 tabs leave plate 1's memory", function()
            tab(1, 10)
            castX(10.1, 15)
            for n = 1, 40 do
                bare(10.2 + n * 0.1)
                fold(10.25 + n * 0.1)
            end
            tab(1, 15)
            near(25.1, est(15.1), "never evicted")
        end)

        it("a plate added late adopts the target's ID: no load, no swap, then remembered across tabs", function()
            bare(10)
            fold(10.05)
            castX(10.1, 15)
            local id, slot, n = I.targetID, I.curSlot, #swaps
            assert.is_nil(ns.Facade.DebuffCount(fs.SPENDER_C, 10.2), "unknown with no plate")
            ctl.unitIs.target = "nameplate5"
            plate("NAME_PLATE_UNIT_ADDED", 5, 11)
            assert.are.equal(0, quiet(11.05), "no flicker at the adoption")
            assert.are.same({ id, id, slot, n }, { I.plateID[5], I.targetID, I.curSlot, #swaps })
            assert.are.same({}, gone)
            assert.is_nil(ns.Facade.DebuffCount(fs.SPENDER_C, 11.2), "still unknown until the next change")
            tab(2, 12)
            assert.is_nil(est(12.1))
            tab(5, 13)
            near(25.1, est(13.1), "the late plate's mob")
            assert.are.equal(id, I.targetID)
        end)

        for _, back in ipairs({ 1, 7 }) do
            it("the target keeps its ID through its plate's removal; back as plate " .. back, function()
                tab(1, 10)
                castX(10.1, 15)
                local id = I.targetID
                plate("NAME_PLATE_UNIT_REMOVED", 1, 11)
                fold(11.05)
                assert.are.same({ 0, id }, { I.plateID[1], I.targetID })
                near(25.1, est(11.1))
                ctl.unitIs.target = "nameplate" .. back
                plate("NAME_PLATE_UNIT_ADDED", back, 11.5)
                fold(11.55)
                assert.are.equal(id, I.plateID[back])
                tab(2, 12)
                tab(back, 13)
                near(25.1, est(13.1), "remembered through the removal")
                assert.are.same({}, gone)
            end)
        end

        it("a token moved with ADDED before REMOVED keeps the ID", function()
            tab(1, 10)
            castX(10.1, 15)
            local id = I.targetID
            ctl.unitIs.target = "nameplate6"
            plate("NAME_PLATE_UNIT_ADDED", 6, 11)
            plate("NAME_PLATE_UNIT_REMOVED", 1, 11)
            fold(11.05)
            tab(2, 12)
            tab(6, 13)
            assert.are.equal(id, I.targetID)
            near(25.1, est(13.1))
        end)

        it("a target change later in the adoption's frame undoes it: two mobs never merge", function()
            bare(10)
            fold(10.05)
            castX(10.1, 15) -- on A, with no plate
            local a, slot = I.targetID, I.curSlot
            ctl.unitIs.target = "nameplate5" -- the compare already answers B
            plate("NAME_PLATE_UNIT_ADDED", 5, 11)
            to(5, 11)
            fold(11.05)
            assert.are_not.equal(a, I.targetID)
            assert.are.equal(I.plateID[5], I.targetID)
            assert.is_nil(est(11.1), "B carries none of A's")
            assert.are.same({ slot }, gone)
            local b = I.targetID
            to(5, 12)
            fold(12.05)
            assert.are.equal(b, I.targetID)
        end)

        it("the undo leaves a plated target its own ID and memory", function()
            tab(1, 10)
            castX(10.1, 15)
            local a = I.targetID
            ctl.unitIs.target = "nameplate5"
            plate("NAME_PLATE_UNIT_ADDED", 5, 11)
            to(5, 11)
            local b = I.targetID
            to(5, 11) -- the second event undoes nothing more
            fold(11.05)
            assert.are.equal(b, I.targetID, "no second new ID")
            assert.are.equal(a, I.plateID[1])
            assert.are_not.equal(a, b)
            assert.is_nil(est(11.1))
            tab(1, 12)
            near(25.1, est(12.1), "A's, on plate 1")
        end)

        it("the swap's second event keeps the ID with no plate; a later change gets a new one", function()
            bare(10)
            local id, slot = I.targetID, I.targetSlot
            bare(10)
            fold(10.05)
            assert.are.same({ id, slot }, { I.targetID, I.curSlot })
            assert.are.same({}, gone, "no second new ID")
            bare(11)
            fold(11.05)
            assert.are_not.equal(id, I.targetID)
        end)

        it("a plate added between the swap's two events keeps the adoption", function()
            bare(10)
            local id = I.targetID
            ctl.unitIs.target = "nameplate5"
            plate("NAME_PLATE_UNIT_ADDED", 5, 10)
            to(5, 10)
            fold(10.05)
            assert.are.same({ id, id }, { I.plateID[5], I.targetID })
            assert.are.same({}, gone)
        end)

        it("a plate removed between the swap's two events keeps the ID and the record", function()
            tab(1, 10)
            castX(10.1, 15)
            tab(2, 11)
            to(1, 12)
            local id = I.targetID
            plate("NAME_PLATE_UNIT_REMOVED", 1, 12)
            to(1, 12)
            fold(12.05)
            assert.are.equal(id, I.targetID)
            near(25.1, est(12.1))
        end)

        it("two changes in one frame, off a plate: the plate-less one is not the plated one", function()
            to(1, 10)
            local a = I.targetID
            bare(10)
            fold(10.05)
            assert.are_not.equal(a, I.targetID)
            assert.are.equal(a, I.plateID[1])
        end)

        it("a rebuild is no target change: the IDs stand", function()
            tab(1, 10)
            local one = I.plateID[1]
            I.Build(def, 11)
            fold(11.05)
            assert.are.same({ one, one }, { I.plateID[1], I.targetID })
            bare(12)
            fold(12.05)
            local id = I.targetID
            I.Build(def, 13)
            fold(13.05)
            assert.are.equal(id, I.targetID)
            assert.is_true(I.curSlot > 0)
        end)

        it(
            "a revive is no target change: the ID and the slot stand; the death took the debuffs (L1721, TIF-B)",
            function()
                bare(10)
                fold(10.05)
                castX(10.1, 15)
                local id, slot = I.targetID, I.curSlot
                ctl.dead.target = true
                fold(11)
                ctl.dead.target = false
                fold(11.5)
                fold(11.7)
                assert.are.same({ id, slot }, { I.targetID, I.curSlot })
                assert.are.equal(I.targetSwapN, I.curSwapN, "nothing waits to fold")
                assert.is_nil(est(11.8), "as in the open world")
                castX(12, 15)
                near(27, est(12.1))
            end
        )

        it("a restriction flip and a world entry renew every plate's ID", function()
            tab(1, 10)
            local old = I.plateID[2]
            world = "guid"
            tab(1, 11)
            assert.are.equal(0, I.targetID, "a plain GUID has no ID")
            assert.are_not.equal(old, I.plateID[2])
            world = "token"
            old = I.plateID[2]
            tab(1, 12)
            assert.are_not.equal(old, I.plateID[2])
            old = I.plateID[2]
            ctl.now = 13
            ctl.Fire("PLAYER_ENTERING_WORLD")
            assert.are_not.equal(old, I.plateID[2])
        end)
    end)

    -- Ledger L1734 (owner's A): a hard cast's debuff lands on the mob it was SENT at, the slot pinned there, whatever
    -- the target is at its success. Mobs 1 and 2 have plates; mob 5 has none (in the twin, plain Creature-5).
    describe("a hard cast that lands after a tab (L1734)", function()
        local n = 0
        local function hard(d) -- SPENDER_C's `now` puts the debuff up for 15 s on the target, as a class file's does
            local key
            for j, au in ipairs(d.auras) do
                if d.auraIds[j][1] == fs.SPENDER_C then
                    key = au.key
                end
            end
            for a, obj in ipairs(d.abilities) do
                if d.abilityIds[a][1] == fs.SPENDER_C then
                    obj.now = function()
                        applyDebuff("target", key, 15) -- luacheck: ignore 113
                    end
                end
            end
        end
        local function sent(t)
            n = n + 1
            ctl.now = t
            ctl.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", "Cast-h" .. n, fs.SPENDER_C)
        end
        local function success(t)
            ctl.now = t
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-h" .. n, fs.SPENDER_C)
            fold(t + 0.05)
        end
        local function count(t)
            return ns.Facade.DebuffCount(fs.SPENDER_C, t) or "nil"
        end
        -- SENT on mob `from`, a tab to `to` before the success at 12: { on `to`, the count there, back on `from` }.
        local function run(w, from, to)
            start(w, 2, nil, hard)
            tab(from, 10)
            sent(10.5)
            tab(to, 11)
            success(12)
            local out = { est(12.1) or "down", count(12.1) }
            tab(from, 13)
            out[3] = est(13.1) or "down"
            return out
        end

        it("plated mob to plated mob: down on the new, up on the old, counted once (both worlds)", function()
            for _, w in ipairs(WORLDS) do
                assert.are.same({ "down", 1, 27 }, run(w, 1, 2), w)
            end
        end)

        it(
            "plated mob to a plate-less one: the same (both worlds; under Map that target's count is unknown)",
            function()
                assert.are.same({ "down", 1, 27 }, run("guid", 1, 5))
                assert.are.same({ "down", "nil", 27 }, run("token", 1, 5))
            end
        )

        it("from a plate-less mob: never on the new one; under Map that mob is forgotten at the tab", function()
            assert.are.same({ "down", 1, 27 }, run("guid", 5, 2))
            -- the plate-less mob's ID and memory go at the tab away (spec 2.8): back on it, a new ID that knows nothing
            assert.are.same({ "down", 0, "down" }, run("token", 5, 2))
        end)

        it("a tab in the success's own frame, folded before it: still the old mob's (both worlds)", function()
            for _, w in ipairs(WORLDS) do
                start(w, 2, nil, hard)
                tab(1, 10)
                sent(10.5)
                ctl.now = 12
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-h" .. n, fs.SPENDER_C)
                tab(2, 12) -- the success is staged; the swap is logged first
                assert.are.same({ "down", 1 }, { est(12.1) or "down", count(12.1) }, w)
                tab(1, 13)
                near(27, est(13.1), w)
            end
        end)

        it("the old mob forgotten before the success (its plate gone under Map): on nobody", function()
            start("token", 2, nil, hard)
            tab(1, 10)
            sent(10.5)
            tab(2, 11)
            plate("NAME_PLATE_UNIT_REMOVED", 1, 11.5)
            success(12)
            assert.are.same({ "down", 0 }, { est(12.1) or "down", count(12.1) })
        end)

        it("a press sent on the new mob during the cast does not take the cast's pin (both worlds)", function()
            for _, w in ipairs(WORLDS) do
                start(w, 2, nil, hard)
                tab(1, 10)
                sent(10.5)
                ctl.Fire("UNIT_SPELLCAST_START", "player", "Cast-h" .. n, fs.SPENDER_C)
                tab(2, 11)
                ctl.now = 11.8 -- the spell queue window: the next press is sent before this cast's success
                ctl.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", "Cast-next", fs.SPENDER_C)
                success(12)
                assert.are.same({ "down", 1 }, { est(12.1) or "down", count(12.1) }, w)
                tab(1, 13)
                near(27, est(13.1), w)
            end
        end)

        it("no castGUID (a secret one reads nil): the cast pairs by its spell (both worlds)", function()
            for _, w in ipairs(WORLDS) do
                start(w, 2, nil, hard)
                tab(1, 10)
                ctl.now = 10.5
                ctl.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", nil, fs.SPENDER_C)
                ctl.Fire("UNIT_SPELLCAST_START", "player", nil, fs.SPENDER_C)
                tab(2, 11)
                ctl.now = 12
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, fs.SPENDER_C)
                fold(12.05)
                assert.are.same({ "down", 1 }, { est(12.1) or "down", count(12.1) }, w)
                tab(1, 13)
                near(27, est(13.1), w)
            end
        end)

        it(
            "no castGUID, the hard cast interrupted: a later instant one on the new mob lands there (both worlds)",
            function()
                for _, w in ipairs(WORLDS) do
                    start(w, 2, nil, hard)
                    tab(1, 10)
                    ctl.now = 10.5
                    ctl.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", nil, fs.SPENDER_C)
                    ctl.Fire("UNIT_SPELLCAST_START", "player", nil, fs.SPENDER_C)
                    ctl.now = 11
                    ctl.Fire("UNIT_SPELLCAST_INTERRUPTED", "player", nil, fs.SPENDER_C)
                    tab(2, 11.2)
                    ctl.now = 12
                    ctl.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", nil, fs.SPENDER_C) -- an instant: no START
                    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, fs.SPENDER_C)
                    fold(12.05)
                    near(27, est(12.1), w)
                    tab(1, 13)
                    assert.are.equal("down", est(13.1) or "down", w)
                end
            end
        )

        it(
            "no castGUID, a refused press fails mid-cast, then one is queued on the new mob: the cast stays the old mob's",
            function()
                for _, w in ipairs(WORLDS) do
                    start(w, 2, nil, hard)
                    tab(1, 10)
                    ctl.now = 10.5
                    ctl.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", nil, fs.SPENDER_C)
                    ctl.Fire("UNIT_SPELLCAST_START", "player", nil, fs.SPENDER_C)
                    tab(2, 11)
                    ctl.now = 11.2
                    ctl.Fire("UNIT_SPELLCAST_FAILED", "player", nil, fs.SPENDER_C) -- refused: not this cast's stop
                    ctl.now = 11.8 -- the spell queue window: the next press, sent on mob 2
                    ctl.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", nil, fs.SPENDER_C)
                    ctl.now = 12
                    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", nil, fs.SPENDER_C)
                    fold(12.05)
                    assert.are.same({ "down", 1 }, { est(12.1) or "down", count(12.1) }, w)
                    tab(1, 13)
                    near(27, est(13.1), w)
                end
            end
        )

        it("the old mob died before the success: on nobody (open world)", function()
            start("guid", 2, nil, hard)
            tab(1, 10)
            sent(10.5)
            tab(2, 11)
            ctl.now = 11.5
            ctl.Fire("UNIT_DIED", "Creature-1")
            fold(11.55)
            success(12)
            assert.are.same({ "down", 0 }, { est(12.1) or "down", count(12.1) })
        end)

        it("the same with the Cooldown Manager tracking the debuff (both worlds)", function()
            for _, w in ipairs(WORLDS) do
                start(w, 2, true, hard)
                tab(1, 10)
                sent(10.5)
                tab(2, 11)
                success(12)
                assert.are.same({ "down", 1 }, { est(12.1) or "down", count(12.1) }, w)
                tab(1, 13)
                near(27, est(13.1), w)
            end
        end)

        it("Facade.TargetID: the target's ID under Map, 0 for a target read plain, nil with none", function()
            start("token", 2)
            tab(1, 10)
            assert.is_true(I.plateID[1] > 0)
            assert.are.equal(I.plateID[1], ns.Facade.TargetID())
            tab(5, 11)
            assert.is_true(ns.Facade.TargetID() > I.plateID[2], "a plate-less target: a new ID")
            tab(nil, 12)
            assert.is_nil(ns.Facade.TargetID())
            start("guid", 2)
            tab(1, 10)
            assert.are.equal(0, ns.Facade.TargetID())
        end)

        it("a stacking debuff SENT at A, landed after a tab to B: +1 from A's own count, B unchanged", function()
            local function stacking(d) -- SPENDER_C's `now` adds a stack, as Sunder Armor's `min(5, stack + 1)`
                for a, obj in ipairs(d.abilities) do
                    if d.abilityIds[a][1] == fs.SPENDER_C then
                        local key = d.auras[REND].key
                        obj.now = function()
                            applyDebuff("target", key, 15, math.min(5, debuff[key].stack + 1)) -- luacheck: ignore 113
                        end
                    end
                end
            end
            local function stacks(t)
                local r, st = VS.Aura("target", fs.SPENDER_C, t)
                return r and st or 0
            end
            for _, w in ipairs(WORLDS) do
                start(w, 2, nil, stacking)
                tab(1, 10)
                sent(10.2)
                success(10.4)
                tab(2, 11)
                sent(11.2)
                success(11.4)
                sent(11.6)
                success(11.8)
                assert.are.same({ 2 }, { stacks(11.9) }, w)
                tab(1, 12)
                assert.are.same({ 1 }, { stacks(12.1) }, w)
                sent(12.2)
                tab(2, 12.4)
                success(13)
                assert.are.same({ 2 }, { stacks(13.1) }, w .. ": B unchanged")
                tab(1, 14)
                assert.are.same({ 2 }, { stacks(14.1) }, w .. ": A's own 1, plus one")
            end
        end)

        -- Ledger L1789 M1 (refactor lane 8): the pinned read takes the normal read's early-light guard. The Cooldown
        -- Manager lights Sunder on A a drain before the success's event (the cast's own application, seen early), the
        -- tab to B folds, then the success pinned to A: its `stack + 1` reads A down, as I.CastAura would on the target.
        it("L1789 M1: A's early light, a tab, the success pinned to A: one stack, not two (both worlds)", function()
            local function stacking(d)
                for a, obj in ipairs(d.abilities) do
                    if d.abilityIds[a][1] == fs.SPENDER_C then
                        local key = d.auras[REND].key
                        obj.now = function()
                            applyDebuff("target", key, 15, math.min(5, debuff[key].stack + 1)) -- luacheck: ignore 113
                        end
                    end
                end
            end
            local function stacks(t)
                local r, st = VS.Aura("target", fs.SPENDER_C, t)
                return r and st or 0
            end
            for _, w in ipairs(WORLDS) do
                start(w, 2, true, stacking)
                tab(1, 10)
                sent(10.2)
                ctl.now = 10.3
                ctl.ViewerAura(ti, "target") -- Sunder landed on A: its light comes before the success's event
                fold(10.3)
                assert.are.same({ 1 }, { stacks(10.3) }, w .. ": the light opened A at 1")
                ctl.ViewerClear(ti) -- B does not carry it
                ctl.now = 10.4
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-h" .. n, fs.SPENDER_C) -- staged
                tab(2, 10.4) -- the swap folds first, then the success, pinned to A, in the drain after the light's
                assert.are.same({ 0 }, { stacks(10.5) }, w .. ": B unchanged")
                tab(1, 11)
                assert.are.same({ 1 }, { stacks(11.1) }, w .. ": the light was the cast's own: one stack")
            end
        end)

        -- The tab template (refactor Pr-4, lane 10): the cast record's aim under a tab, then the cast's own dodge row.
        -- Pinned to TODAY's answers (identical lane): where they read as defects (a dodged cast's debuff kept on its
        -- mob) the fix needs the aimed unit on the record (ledger L1790), not this lane.
        local function dodge(t)
            I.Sources.Direct(Obs.Avoided, t, I.ab.bySpell[fs.SPENDER_C], 12, I.HitKind.DODGE)
            fold(t + 0.02)
        end
        it("tab template, tab mid-cast: the pinned write journals nothing, the dodge undoes neither mob", function()
            for _, w in ipairs(WORLDS) do
                start(w, 2, nil, hard)
                tab(1, 10)
                sent(10.5)
                tab(2, 11)
                success(12)
                dodge(12.2)
                assert.are.same({ "down", 1 }, { est(12.3) or "down", I.avoidsRun }, w)
                tab(1, 13)
                near(27, est(13.1), w) -- today: the dodged cast's debuff stays on the mob it was SENT at
            end
        end)
        it("tab template, tab before impact: the dodge after the tab leaves the cast's mob its debuff", function()
            for _, w in ipairs(WORLDS) do
                start(w, 2, nil, hard)
                tab(1, 10)
                success(12)
                tab(2, 12.1)
                dodge(12.2)
                assert.are.same({ "down", 1 }, { est(12.3) or "down", I.avoidsRun }, w)
                tab(1, 13)
                near(27, est(13.1), w) -- today: another target since the cast, so nothing is undone
            end
        end)
        it("tab template, tab away and back in one frame: the swap moved, so the dodge undoes nothing", function()
            for _, w in ipairs(WORLDS) do
                start(w, 2, nil, hard)
                tab(1, 10)
                success(12)
                ctl.now = 12.1
                ctl.guid.target = w == "token" and fake.SECRET or "Creature-2"
                ctl.unitIs.target = w == "token" and "nameplate2" or nil
                ctl.Fire("PLAYER_TARGET_CHANGED")
                ctl.guid.target = w == "token" and fake.SECRET or "Creature-1"
                ctl.unitIs.target = w == "token" and "nameplate1" or nil
                ctl.Fire("PLAYER_TARGET_CHANGED")
                fold(12.15)
                dodge(12.2)
                assert.are.equal(1, I.avoidsRun, w)
                near(27, est(12.3), w) -- today: back on the cast's mob, but the swap serial moved twice
            end
        end)

        it("a tab back before the success: on the target, as with no tab (both worlds)", function()
            for _, w in ipairs(WORLDS) do
                start(w, 2, nil, hard)
                tab(1, 10)
                sent(10.5)
                tab(2, 11)
                tab(1, 11.5)
                success(12)
                near(27, est(12.1), w)
                assert.are.equal(1, count(12.1), w)
            end
        end)
    end)
end)
