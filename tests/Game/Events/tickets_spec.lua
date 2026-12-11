-- tests/Game/Events/tickets_spec.lua (unit-registry spec §3): the ticket pool's lifecycle. One ticket per commit
-- (swing, success mapped or not, a hard cast at its START); payment in expected-closure order on the row's GUID;
-- closes and their counters; the conservation identity.
local rt = require("Game.State.helpers.rule_trace") -- lane 9: the deciding rules
local load = require("Game.State.helpers.load")
local fake = require("Game.State.helpers.fake_api")
local fs = require("Game.State.helpers.fake_spec")
local alloc = require("Game.State.helpers.alloc")

describe("the ticket pool", function()
    local api, ctl, ns, VS, I, T, X, U, saved, got, cleu

    local function sum()
        local n = 0
        for _, v in pairs(T.closed) do
            n = n + v
        end
        for i = 1, T.CAP do
            n = n + (T.state[i] ~= T.FREE and 1 or 0)
        end
        return n
    end

    -- T.nTent and T.nAssumed against a brute-force count of the pool (the Replaceable scans' guard; nAssumed kept unread)
    local function counted()
        local tent, assumed = 0, 0
        for i = 1, T.CAP do
            tent = tent + (T.state[i] == T.TENT and 1 or 0)
            assumed = assumed + (T.state[i] == T.ASSUMED and 1 or 0)
        end
        assert.are.same({ tent, assumed }, { T.nTent, T.nAssumed })
        return tent, assumed
    end

    before_each(function()
        api, ctl = fake.new()
        saved = {}
        for k, v in pairs({ CreateFrame = api.CreateFrame, issecretvalue = api.issecretvalue, GetTime = api.GetTime }) do
            saved[k] = rawget(_G, k) or false
            _G[k] = v
        end
        ns = load.module()
        VS, I = ns.VirtualState, ns.VirtualStateInternal
        T, X, U = I.Tickets, I.Expect, I.Units
        I.Build(fs.def(fs.new(9, false, false, true)), 1)
        VS.Start(api)
        got = {}
        cleu = I.Events.CreateFrame("Frame")
        cleu:SetScript("OnEvent", function()
            local r = { ns.Facade.CombatLogGetCurrentEventInfo() }
            got[#got + 1] = r
        end)
        cleu:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
    end)

    after_each(function()
        for k, v in pairs(saved) do
            _G[k] = v or nil
        end
    end)

    -- Pr-2 (refactor lane 9, L1827): the claim record. A swing holds the avoid it took from a cast's own frame by the
    -- tie (Gap AS); one release ends it, and hands back the cast still waiting for the avoid.
    describe("the claim record (refactor lane 9)", function()
        local function pair()
            local c = T.OpenCast(10, I.ab.bySpell[fs.SPENDER_P], fs.SPENDER_P, "Creature-1")
            local s = T.OpenSwing(10.02, 1, "Creature-1", 1.5, 0, false, false)
            return c, s
        end

        it("T.Hold records the claim; T.Release hands back the cast still waiting and the row's time, once", function()
            local c, s = pair()
            T.Hold(s, c, 10.03, 12)
            assert.are.same({ c, 10.03, 12 }, { T.claimRival[s], T.claimRowT[s], T.claimRule[s] })
            assert.are.same({ c, 10.03, 1, 1 }, { T.Release(s) }) -- (L1304 A) candidates and pass: 1, 1 by default
            assert.are.same({ 0, 0 }, { T.Release(s) })
            assert.are.equal(0, T.claimRival[s])
        end)

        it("T.Release hands back nothing once the cast closed or its slot holds another ticket", function()
            local c, s = pair()
            T.Hold(s, c, 10.03, 12)
            T.Close(c, 10.5, "expired")
            assert.are.same({ 0, 0 }, { T.Release(s) })
            c, s = pair()
            T.Hold(s, c, 10.03, 12)
            T.Close(c, 10.5, "expired")
            local again = T.OpenCast(10.6, I.ab.bySpell[fs.SPENDER_P], fs.SPENDER_P, "Creature-1")
            assert.are.equal(c, again) -- the cast's slot, another ticket (its anchor differs)
            assert.are.same({ 0, 0 }, { T.Release(s) })
        end)

        -- (refactor lane 10, L1997 (1); R9 review I-2) The world: a holder's slot closes with its claim, then another
        -- ticket refills that slot at the same anchor (a firm verdict's re-open in the slot the other hand's same-ms
        -- swing freed). Before, the new ticket read the old claim and handed the avoid back to the still-open cast.
        it("the holder's close releases its claim: a new ticket in its slot at the same anchor holds none", function()
            local c, s = pair()
            T.Hold(s, c, 10.03, 12)
            T.Close(s, 10.5, "expired")
            local again = T.OpenSwing(10.02, 2, "Creature-1", 1.5, 0, false, true)
            assert.are.equal(s, again) -- the holder's slot, another ticket at the same anchor
            assert.are.same({ 0, 0 }, { T.Release(again) })
        end)

        it("holds and releases without allocating", function()
            local c, s = pair()
            local bytes = alloc.bytes(function()
                T.Hold(s, c, 10.03, 12)
                T.Release(s)
            end, 200)
            assert.are.equal(0, bytes)
        end)
    end)

    it("opens one ticket per commit: a swing, a mapped success, an unmapped one; NONE closes at once", function()
        ctl.now = 10
        ctl.Fire("PLAYER_SWING", 2.6, 0)
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_F)
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 999999)
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", fs.SPENDER_N)
        assert.are.equal(4, T.opened)
        assert.are.equal(1, T.closed.none)
        assert.are.equal(T.opened, sum())
    end)

    it("pays a row on the ticket's own GUID only; another GUID's row is foreign", function()
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_F)
        ctl.guid.nameplate2 = "Creature-2"
        ctl.now = 10.01
        ctl.Fire("UNIT_COMBAT", "nameplate2", "WOUND", "", 30, 4)
        assert.are.equal(1, T.foreign)
        ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 4)
        assert.are.equal(1, T.paid[X.FRAME])
        assert.are.same({ "SPELL_DAMAGE", "Creature-1", fs.SPENDER_F, 4, 30 }, {
            got[#got][2],
            got[#got][8],
            got[#got][12],
            got[#got][14],
            got[#got][15],
        })
    end)

    it("counts our AoE's side hits in one frame as aoeOther after the target's row paid the frame (K18)", function()
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_F)
        ctl.guid.nameplate2, ctl.guid.nameplate3 = "Creature-2", "Creature-3"
        ctl.now = 10.01
        ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 4)
        ctl.Fire("UNIT_COMBAT", "nameplate2", "WOUND", "", 33, 4)
        ctl.Fire("UNIT_COMBAT", "nameplate3", "WOUND", "", 35, 4)
        assert.are.same({ 1, 2, 2 }, { T.paid[X.FRAME], T.foreign, T.aoeOther })
        ctl.now = 10.2 -- past the frame: a side hit is plain foreign
        ctl.Fire("UNIT_COMBAT", "nameplate2", "WOUND", "", 31, 4)
        assert.are.same({ 3, 2 }, { T.foreign, T.aoeOther })
    end)

    it("pays the least expected closure first: the older of two frames", function()
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_F)
        local first = T.Arm("none", 0) -- no committed ticket: 0
        assert.are.equal(0, first)
        ctl.now = 10.02
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_F)
        ctl.now = 10.03
        ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 4)
        local open = 0
        for i = 1, T.CAP do
            if T.state[i] == T.OPEN and T.kind[i] == X.FRAME then
                open = open + 1
                assert.are.equal(10.02, T.at[i])
            end
        end
        assert.are.equal(1, open)
    end)

    it("refuses a WOUND of another school on a declared ticket", function()
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_F)
        ctl.now = 10.002
        ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 4, 32) -- a life-steal proc in the strike's frame
        assert.are.equal(0, T.paid[X.FRAME])
        assert.are.equal(1, T.foreign)
    end)

    it("closes by expiry: lost for a declared school, expired for ANY, unpinned with no pin", function()
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_F)
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_C)
        ctl.guid.target = nil
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", fs.SPENDER_F)
        ctl.Tick(12)
        assert.are.same({ 1, 1, 1 }, { T.closed.lost, T.closed.expired, T.closed.unpinned })
        assert.are.equal(1, T.lost[X.FRAME])
        assert.are.equal(T.opened, sum())
    end)

    it("commits a cast at SENT, arms it at its success, and drops it uncounted on FAILED", function()
        ctl.casting = { 10000, 11500 }
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", "Cast-5", fs.SPENDER_C)
        assert.are.equal(1, T.opened) -- committed at SENT (spec decision 10), before its START
        ctl.Fire("UNIT_SPELLCAST_START", "player", "Cast-5", fs.SPENDER_C)
        local i = 0
        for j = 1, T.CAP do
            if T.state[j] == T.COMMITTED then
                i = j
            end
        end
        assert.is_true(i > 0)
        ctl.now = 11.5
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-5", fs.SPENDER_C)
        assert.are.same({ T.OPEN, 11.5 }, { T.state[i], T.at[i] })
        ctl.now = 12
        ctl.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", "Cast-6", fs.SPENDER_C)
        ctl.Fire("UNIT_SPELLCAST_START", "player", "Cast-6", fs.SPENDER_C)
        ctl.Fire("UNIT_SPELLCAST_FAILED", "player", "Cast-6", fs.SPENDER_C)
        assert.are.equal(1, T.closed.stopped)
    end)

    it("lets an unmapped success's window absorb an avoid past a cast's frame as nobody's", function()
        rt.on(I)
        ctl.now = 4
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-9", 999999)
        ctl.now = 5
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_F)
        ctl.now = 5.4
        ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
        assert.are.equal(1, T.absorbed)
        assert.are.equal(0, T.paid[X.FRAME])
        assert.are.equal("cast_avoid_wide>unmapped_excuse", rt.chain("unmapped_excuse"))
    end)

    it("claims for the registry a row an open ticket on a unit still owes", function()
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_F)
        local u = U.Uid(1)
        assert.is_true(T.Claims(u, "WOUND", 4))
        assert.is_true(T.Claims(u, "MISS", 1))
        assert.is_false(T.Claims(u, "WOUND", 8))
    end)

    it("carries the row's school on a default type's SPELL_DAMAGE (ANY names none)", function()
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
        ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 32)
        assert.are.same({ "SPELL_DAMAGE", 32, 32 }, { got[#got][2], got[#got][14], got[#got][17] })
    end)

    it("an avoid two casts could own, one the latest, is divergent: paid to the older, no row", function()
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
        ctl.now = 10.1
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_C)
        local n = #got
        ctl.now = 10.3
        ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
        assert.are.equal(1, T.divergent)
        assert.are.equal(1, T.paid[X.FRAME])
        for k = n + 1, #got do
            assert.are_not.equal("SPELL_MISSED", got[k][2])
        end
        for i = 1, T.CAP do
            if T.state[i] == T.OPEN then
                assert.are.equal(10.1, T.at[i]) -- the older one paid
            end
        end
    end)

    it("a crit two casts of one ability could own is not divergent (the same state either way)", function()
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
        ctl.now = 10.02
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_C)
        ctl.now = 10.03
        ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 60, 32)
        assert.are.equal(0, T.divergent)
        assert.are.equal(1, T.paid[X.FRAME])
    end)

    it("closes at combat end without the registry's hold counts (a reset unit's tickets too)", function()
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
        ctl.guid.target = nil
        ctl.Fire("PLAYER_TARGET_CHANGED") -- the unit keeps no token: combat end resets it, holds zeroed, first
        ctl.Fire("PLAYER_REGEN_ENABLED")
        assert.are.equal(1, T.closed.ended)
        assert.are.equal(T.opened, sum())
    end)

    it("closes every open ticket at combat end, counted once", function()
        ctl.now = 10
        ctl.Fire("PLAYER_SWING", 2.6, 0)
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_F)
        ctl.Fire("PLAYER_REGEN_ENABLED")
        assert.are.equal(2, T.closed.ended)
        assert.are.equal(T.opened, sum())
    end)

    describe("the pending swing (single owner)", function()
        it("is the hand's latest open swing within min(landing window, 1 s), until its credit", function()
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            assert.are.equal(10, T.SwingPending(1, 10.3))
            assert.are.equal(0, T.SwingPending(2, 10.3))
            assert.are.equal(0, T.SwingPending(1, 10 + T.PendingWindow(1) + 0.01))
            ctl.now = 10.47
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1) -- credited
            assert.are.equal(0, T.SwingPending(1, 10.5))
        end)

        -- L1810 item 5 (swing-avoid-fix: Fury L60 readyShort): a swing holding its own avoid (PROV) pends no rage; a
        -- hand-back (its own wound) credits it then
        it("is not a swing that holds its own avoid", function()
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.now = 10.47
            ctl.Fire("UNIT_COMBAT", "target", "PARRY", "", 0, 1)
            assert.are.equal(T.PROV, T.state[T.lastSwing[1]])
            assert.are.equal(0, T.SwingPending(1, 10.5))
        end)

        it("does not make a retraction's re-open the hand's latest swing", function()
            local i = T.OpenSwing(20, 1, "Creature-1", 1.5, 0, false, true)
            assert.are.equal(T.OPEN, T.state[i])
            assert.are.equal(0, T.SwingPending(1, 20.1))
        end)

        it("swallows the main-hand swing after a strike whose success came first", function()
            ctl.now = 30
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_B)
            ctl.now = 30.1
            ctl.Fire("PLAYER_SWING", 2.6, 0) -- the strike's own swing: no swing ticket
            for j = 1, T.CAP do
                assert.is_false(T.state[j] ~= T.FREE and T.kind[j] == X.MELEE, "a swing ticket for the strike's swing")
            end
            assert.are.equal(30.1, T.SwingPending(1, 30.2)) -- pending through its window, as pendT held it
            assert.are.equal(0, T.SwingPending(1, 30.1 + T.PendingWindow(1) + 0.01))
            ctl.now = 32.8
            ctl.Fire("PLAYER_SWING", 2.6, 0) -- the next one is a swing again
            assert.are.equal(32.8, T.SwingPending(1, 32.9))
        end)

        it("swallows it even when the strike's own row came first in that frame", function()
            ctl.now = 30
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_B)
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 40, 1) -- the strike's row: its ticket paid
            ctl.now = 30.01
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            for j = 1, T.CAP do
                assert.is_false(T.state[j] ~= T.FREE and T.kind[j] == X.MELEE, "a swing ticket for the strike's swing")
            end
        end)
    end)

    it("pays a projectile's landing in its hard window and learns the GUID's lag from it", function()
        I.ab.rMax[I.ab.bySpell[fs.SPENDER_P]] = 30
        ctl.casting = { 10000, 11500 }
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", "Cast-1", fs.SPENDER_P)
        ctl.Fire("UNIT_SPELLCAST_START", "player", "Cast-1", fs.SPENDER_P)
        ctl.now = 11.5
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_P)
        ctl.now = 13.0
        ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 30, 8)
        assert.are.equal(1, T.paid[X.FLIGHT])
        local r = T.LagOf("Creature-1", 20)
        assert.is_true(r > 0 and math.abs(T.lagE[r] - 1.5) < 1e-9)
        assert.are.same({ "SPELL_DAMAGE", 11.5, 8, true }, { got[#got][2], got[#got][1], got[#got][14], got[#got][21] })
    end)

    it("pays two projectiles of one queue in cast order (FIFO by expected closure)", function()
        I.ab.rMax[I.ab.bySpell[fs.SPENDER_P]] = 30
        T.Learn("Creature-1", 20, 1.5, 9)
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_P)
        ctl.now = 10.6
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_P)
        ctl.now = 11.5
        ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 15, 8)
        ctl.now = 12.1
        ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 16, 8)
        local t1, t2 = got[#got - 1][1], got[#got][1]
        assert.are.same({ 10, 10.6 }, { t1, t2 })
    end)

    it("pays a row past a learned ticket's widened band inside its hard window: Overdue (decision 46)", function()
        rt.on(I)
        I.ab.rMax[I.ab.bySpell[fs.SPENDER_P]] = 40 -- H = 2.15
        T.Learn("Creature-1", 20, 1.5, 9) -- d = 2.5 s at the 10 s anchor: widened band [10.313, 11.9375]
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_P)
        local a, r = I.ab.bySpell[fs.SPENDER_P], T.LagOf("Creature-1", 20)
        local bandN, lagN = T.bandN[a], T.lagN[r]
        ctl.now = 12.0 -- past the widened band, inside the hard window (12.15)
        ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 15, 8)
        assert.are.equal(0, T.foreign)
        assert.are.same({ "SPELL_DAMAGE", 10 }, { got[#got][2], got[#got][1] })
        -- an Overdue payment teaches neither the lag nor the amount band (spec §1.1: only once final)
        assert.are.same({ 1.5, lagN, bandN }, { T.lagE[r], T.lagN[r], T.bandN[a] })
        assert.are.equal("overdue>pay_cast>=cast", rt.chain("overdue"))
    end)

    it("never pays an early row at pass (d): under a learned ticket's widened band stays foreign", function()
        I.ab.rMax[I.ab.bySpell[fs.SPENDER_P]] = 30 -- H = 1.65
        T.Learn("Creature-1", 20, 1.5, 9) -- widened band [10.313, 11.65]
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_P)
        ctl.now = 10.2 -- early: before the expected tolerance, inside the hard window
        ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 15, 8)
        assert.are.equal(1, T.foreign)
    end)

    it("never hands a cast at pass (d) an avoid the MELEE tie took for a swing the LR then rejects", function()
        I.ab.rMax[I.ab.bySpell[fs.SPENDER_P]] = 40 -- H = 2.15
        T.Learn("Creature-1", 20, 1.5, 9) -- narrow band [11.35, 11.65], widened [10.313, 11.9375]
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_P)
        ctl.now = 11.326
        ctl.Fire("PLAYER_SWING", 2.6, 0)
        for c = 1, 8 do
            I.Log.bg[c] = 50 -- a crowd: the LR stays below its bar
        end
        ctl.now = 11.8 -- the flight's pass (b) and pass (d) both hold it; the swing's core band too (lag 0.474)
        ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
        assert.are.same({ 1, 0 }, { T.foreign, T.paid[X.FLIGHT] })
    end)

    -- Decision 53 as amended 2026-10-23 (Task 4): the crowd gate refuses; a refused flight closes lost at its hard
    -- window's end, with no expectation (the expiry EV is a swing's only)
    for _, row in ipairs({ { "WOUND", 15, 8 }, { "DODGE", 0, 1 } }) do
        it(
            "the crowd gate refuses an early " .. row[1] .. ": foreign, the flight closes lost (decision 53 amended)",
            function()
                I.ab.rMax[I.ab.bySpell[fs.SPENDER_P]] = 30 -- H = 1.65: hard window to 11.65
                T.Learn("Creature-1", 20, 1.5, 9) -- bound edge 10.313; crowded edge 11.5 - 0.875 = 10.625
                ctl.now = 10
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_P)
                local i = 0
                for j = 1, T.CAP do
                    i = (T.state[j] == T.OPEN and T.kind[j] == X.FLIGHT) and j or i
                end
                T.Foreign(T.uid[i], 8, 9.5) -- another nature source on the unit within CROWD
                ctl.now = 10.45 -- inside the bound, under the crowded edge: refused
                ctl.Fire("UNIT_COMBAT", "target", row[1], "", row[2], row[3])
                assert.are.same({ 1, T.OPEN }, { T.foreign, T.state[i] })
                ctl.Tick(11.7)
                assert.are.same({ 0, 1, 0 }, { T.state[i], T.closed.lost, T.closed.assumed })
                assert.are.same({ 1, 0 }, { T.lost[X.FLIGHT], T.paid[X.FLIGHT] })
                assert.are.equal(T.opened, sum())
            end
        )
    end

    it("prints the recovery counters on the Snapshot line", function()
        local line = VS.Snapshot() -- Game/State/Snapshot.lua: every OnSnapshot line, joined
        assert.is_truthy(line:find("tentative=%d+ replaced=%d+ assumed=%d+ confirmed=%d+ refunded=%d+"))
    end)

    it(
        "leaves a white wound the swing LR rejects foreign: an open swing has no Overdue (decision 46 amended)",
        function()
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            for c = 1, 8 do
                I.Log.bg[c] = 50 -- a crowd: every background rate high, so the LR stays below its bar
            end
            ctl.now = 11.2 -- 1.2 s: past the core band, inside the 1.5 s window
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            assert.are.equal(1, T.foreign) -- another player's white hit on our mob: the swing reaches pass (d) only ASSUMED
        end
    )

    it("leaves a tick outside every schedule band foreign: no Overdue for ticks (decision 47)", function()
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_M)
        ctl.now = 10.01
        ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 9, 64) -- the direct hit
        ctl.now = 11.5 -- between the application and the first tick (13 +- 0.1)
        ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 4, 64)
        assert.are.equal(1, T.foreign)
    end)

    it('pays a "debuff" ticket a MISS, DODGE or PARRY, never a WOUND; it closes expired, never lost', function()
        local h = fs.new(9, false, false, true)
        h.Class.abilities.spender_c.expects = "debuff"
        I.Build(fs.def(h), 1)
        for n, act in ipairs({ "MISS", "DODGE", "PARRY" }) do
            ctl.now = 10 * n
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. n, fs.SPENDER_C)
            ctl.now = 10 * n + 0.01
            ctl.Fire("UNIT_COMBAT", "target", act, "", 0, 1)
        end
        assert.are.equal(3, T.paid[X.FRAME])
        ctl.now = 40
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-4", fs.SPENDER_C)
        ctl.now = 40.01
        ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1) -- in its frame: not its
        ctl.Tick(45)
        assert.are.same({ 3, 0, 1, 0 }, { T.paid[X.FRAME], T.closed.lost, T.closed.expired, T.lost[X.FRAME] })
        assert.are.equal(T.opened, sum())
    end)

    it("counts a cast whose avoid an unmapped window absorbed past its frame as expired, never lost", function()
        ctl.now = 4
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-9", 999999)
        ctl.now = 5
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_F)
        ctl.now = 5.4
        ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
        assert.are.equal(1, T.absorbed)
        ctl.Tick(8)
        assert.are.same({ 0, 0, 2 }, { T.closed.lost, T.lost[X.FRAME], T.closed.expired })
        assert.are.equal(T.opened, sum())
    end)

    it("counts an excused cast on a dead unit as dead, not expired", function()
        ctl.now = 4
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-9", 999999)
        ctl.now = 5
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_F)
        ctl.now = 5.4
        ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
        ctl.Fire("UNIT_DIED", "Creature-1")
        ctl.Tick(8)
        assert.are.same({ 0, 1, 1 }, { T.closed.lost, T.closed.dead, T.closed.expired })
    end)

    it("leaves a projectile's own avoid in its hard window to it, an unmapped window open or not", function()
        I.ab.rMax[I.ab.bySpell[fs.SPENDER_P]] = 30
        ctl.now = 9.5
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-9", 999999)
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_P)
        ctl.now = 11.4
        ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
        assert.are.same({ 0, 1 }, { T.absorbed, T.paid[X.FLIGHT] })
    end)

    describe("replaceable payments (attribution-recovery decision 48)", function()
        local staged, stage

        before_each(function()
            staged, stage = {}, I.Sources.Stage
            I.Sources.Stage = function(kind, t, a, b, c)
                staged[#staged + 1] = { kind, b, c, a }
                return stage(kind, t, a, b, c)
            end
        end)

        after_each(function()
            I.Sources.Stage = stage
        end)

        local function count(kind, c)
            local n = 0
            for _, s in ipairs(staged) do
                n = n + ((s[1] == kind and (c == nil or s[3] == c)) and 1 or 0)
            end
            return n
        end

        it("a dodge in the swing's core band replaces a wound credited before it; the rage is taken back", function()
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local i = T.lastSwing[1]
            ctl.now = 10.2 -- before the core band (0.474 +- 0.12): credited by the LR, provisionally
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            assert.are.equal(T.TENT, T.state[i])
            assert.are.equal(1, count(VS.Obs.Swing, 1))
            ctl.now = 10.47 -- our own DODGE, in the core band
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            assert.are.same({ 1, 1 }, { T.replaced, T.foreign })
            assert.are.equal(1, count(VS.Obs.Swing, 6))
            assert.are.same({ T.PROV, "DODGE" }, { T.state[i], T.avoid[i] })
        end)

        it("holds a provisional spell payment's crit and drops it on replacement by the cast's own avoid", function()
            rt.on(I)
            I.ab.rMax[I.ab.bySpell[fs.SPENDER_P]] = 30
            T.Learn("Creature-1", 20, 1.5, 9) -- narrow band [11.35, 11.65] for the 10 s cast
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_P)
            ctl.now = 10.6 -- the widened band, before the narrow one: provisional
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 30, 8)
            assert.are.equal(0, count(VS.Obs.Crit))
            ctl.now = 11.5
            ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
            assert.are.same({ 1, 1 }, { T.replaced, T.foreign })
            assert.are.same({ 0, 1 }, { count(VS.Obs.Crit), count(VS.Obs.Avoided) })
            assert.are.equal(1, T.paid[X.FLIGHT])
            assert.are.equal(
                "cast_wound_wide>pay_cast>=cast>replace_provisional>reroute>pay_cast>=cast",
                rt.chain("replace_provisional")
            )
        end)

        -- Rows' tie hand-back (f8ebe1545) keeps pass 1 for a T.Replaceable match: the refused row replaces there
        it("hands a same-frame avoid the swing refuses back to a provisionally paid cast: it replaces", function()
            I.ab.rMax[I.ab.bySpell[fs.SPENDER_P]] = 30
            T.Learn("Creature-1", 20, 1.5, 9) -- narrow band [11.35, 11.65] for the 10 s cast
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_P)
            ctl.now = 10.6 -- the widened band, before the narrow one: provisional
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 8)
            ctl.now = 11.48
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local sw = T.lastSwing[1]
            for c = 1, 8 do
                I.Log.bg[c] = 50 -- a crowd: the LR stays below its bar
            end
            ctl.now = 11.5 -- 20 ms after the swing (SAME_FRAME): the tie takes it, the swing refuses it
            ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
            assert.are.same({ 1, 1 }, { T.replaced, T.foreign }) -- the displaced wound is the foreign one
            assert.are.same({ 1, 1 }, { count(VS.Obs.Avoided), T.paid[X.FLIGHT] })
            assert.are.equal(T.OPEN, T.state[sw])
        end)

        -- gap AS (wowsims Protection replay, Rend 163.54): the dodge comes in the frame of the strike's own success
        -- while the 163.13 swing is in flight (its core band); the swing's own wound lands at 163.604
        it("gives a strike's same-frame avoid back from a swing in flight once the swing's own wound lands", function()
            local h = fs.new(9, false, false, true)
            h.Class.abilities.spender_m.school = "physical"
            I.Build(fs.def(h), 1)
            ctl.now = 163.13
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local sw = T.lastSwing[1]
            ctl.now = 163.54
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_M)
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            assert.are.same({ T.PROV, 0 }, { T.state[sw], count(VS.Obs.Avoided) }) -- MELEE wins the tie, for now
            ctl.now = 163.604
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            assert.are.equal(1, count(VS.Obs.Swing, 1)) -- the swing's own wound: landed
            assert.are.equal(1, count(VS.Obs.Avoided)) -- the dodge was the strike's: its debuff undone
            assert.are.equal(0, T.paid[X.FRAME] - 1) -- the strike's ticket closed on the dodge, not the wound
        end)

        -- the replay's Feral 75.24 (gap AS, reversed order): the 74.74 swing's own wound (87.036, above the stale
        -- UnitDamage range) came first and the LR refused it; Rake's own DODGE 26 ms later is the cast's, not the swing's
        it(
            "gives a strike's same-frame avoid to the strike when the swing's own wound came first and was refused",
            function()
                rt.on(I)
                local h = fs.new(9, false, false, true)
                h.Class.abilities.spender_m.school = "physical"
                I.Build(fs.def(h), 1)
                ctl.now = 70
                ctl.damage = { 40, 50, 0, 0 } -- 87.036 is class 3 (above 1.1 x 50): q 0.02
                ctl.Fire("PLAYER_REGEN_ENABLED")
                I.Log.bg[3] = 0.1 -- the background's white "above" rate (the replay's bleed ticks): LR under theta
                ctl.now = 74.74
                ctl.Fire("PLAYER_SWING", 2.6, 0)
                local sw = T.lastSwing[1]
                ctl.now = 75.214
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 87.036, 1)
                assert.are.same({ T.OPEN, 1 }, { T.state[sw], T.foreign }) -- refused: foreign, the swing still open
                ctl.now = 75.24
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_M)
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                assert.are.equal(1, count(VS.Obs.Avoided)) -- the strike's dodge: its debuff undone
                assert.are.equal(1, count(VS.Obs.Swing, 1)) -- the swing landed: its refused wound was its own
                assert.are.equal(1, T.paid[X.FRAME])
            end
        )

        -- the reversed credit uses the class the wound had when remembered: UnitDamage read since leaves it unchanged
        it("credits a remembered wound with its class at memory time when UnitDamage changed since", function()
            local h = fs.new(9, false, false, true)
            h.Class.abilities.spender_m.school = "physical"
            I.Build(fs.def(h), 1)
            ctl.now = 70
            ctl.damage = { 40, 50, 0, 0 }
            ctl.Fire("PLAYER_REGEN_ENABLED")
            I.Log.bg[3] = 0.1
            ctl.now = 74.74
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.now = 75.214
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 87.036, 1)
            for i = 1, #I.STATS do
                if I.STATS[i][1] == "UnitDamage" then
                    I.statVal[i][1], I.statVal[i][2] = 200, 250 -- 87.036 now classes 0 (under 0.6 x 200)
                end
            end
            ctl.now = 75.24
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_M)
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            assert.are.equal(1, count(VS.Obs.Swing, 1))
            local th = I.Log.theta[5] -- main hand, class 3 (above), core band
            for id = 1, 8 do
                I.CreditVerdict(id, true, 75.3)
            end
            assert.is_true(I.Log.theta[5] < th)
            assert.are.equal(
                "wound_remembered>foreign>cast_narrow>swing_wound_first>=swing1>pay_cast>=cast",
                rt.chain("swing_wound_first")
            )
        end)

        it("remembers no wound for a swing anchored at 0 that never had one", function()
            ctl.now = 0
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local sw = T.lastSwing[1]
            assert.are.equal(0, T.at[sw])
            ctl.now = 0.474
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_M)
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            assert.are.equal(0, count(VS.Obs.Swing, 1)) -- no wound credited
            assert.are.equal(0, count(VS.Obs.Avoided)) -- the tie gives the dodge to the swing
        end)

        -- a wound read in another form than UnitDamage's (unknown class) is never remembered: no reversed credit
        it("remembers no refused wound whose amount class is unknown (another form)", function()
            local h = fs.new(9, false, false, true)
            h.Class.abilities.spender_m.school = "physical"
            I.Build(fs.def(h), 1)
            ctl.now = 70
            ctl.damage = { 40, 50, 0, 0 }
            ctl.Fire("PLAYER_REGEN_ENABLED")
            ctl.form = 1 -- UnitDamage was read in form 0
            I.Log.bg[8] = 6 -- the background's unknown-class white rate: LR between 1 and theta
            ctl.now = 74.74
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local sw = T.lastSwing[1]
            ctl.now = 75.214
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 87.036, 1)
            assert.are.same({ T.OPEN, 1 }, { T.state[sw], T.foreign })
            ctl.now = 75.24
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_M)
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            assert.are.equal(0, count(VS.Obs.Swing, 1)) -- no credit from an unknown-class wound
        end)

        -- gap AS, the forward order (Fury L30 live loop, 0.9 re-pin): our main-hand swing 59.749 misses, its row comes
        -- at 60.480 (lag 0.731, outside its core band), 80 ms past the 60.400 Sunder's own frame; the off hand swung at
        -- 60.229 (its row 60.930). The swing from before the cast still owes its row: the miss is the swing's, held.
        describe("an avoid past a cast's own frame while a swing from before the cast owes its row (AS)", function()
            local mh, oh
            local function sunder(rowT, act, unmappedAt)
                local c = fs.new(9, nil, nil, true)
                c.Class.abilities.spender_c.expects = "debuff" -- no damage: avoids only (Sunder Armor's declaration)
                I.Build(fs.def(c), 1)
                if unmappedAt then
                    ctl.now = unmappedAt
                    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-9", 999999)
                end
                ctl.now = 59.749
                ctl.Fire("PLAYER_SWING", 2.6, 0)
                mh = T.lastSwing[1]
                ctl.now = 60.229
                ctl.Fire("PLAYER_SWING", 2.6, 1)
                oh = T.lastSwing[2]
                ctl.now = 60.4
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.now = rowT
                ctl.Fire("UNIT_COMBAT", "target", act or "MISS", "", 0, 1)
            end

            it("is the oldest such swing's, held: the cast keeps its effect", function()
                sunder(60.48)
                assert.are.equal(0, count(VS.Obs.Avoided))
                assert.are.same({ T.PROV, "MISS" }, { T.state[mh], T.avoid[mh] })
                assert.are.equal(T.OPEN, T.state[oh])
                ctl.Tick(62) -- every window closed: the swing's miss row, never the cast's
                local swingMissed, spellMissed = 0, 0
                for _, r in ipairs(got) do
                    swingMissed = swingMissed + (r[2] == "SWING_MISSED" and 1 or 0)
                    spellMissed = spellMissed + (r[2] == "SPELL_MISSED" and 1 or 0)
                end
                assert.are.same({ 1, 0, 0 }, { swingMissed, spellMissed, count(VS.Obs.Avoided) })
            end)

            it("goes back to the cast when that swing's own wound lands after it (a true avoid of the cast)", function()
                rt.on(I)
                ctl.now = 50
                ctl.damage = { 40, 50, 10, 12 } -- 45 is the main hand's (exact), not the off hand's
                ctl.Fire("PLAYER_REGEN_ENABLED")
                sunder(60.48)
                ctl.now = 60.55 -- the main swing's own wound, late (lag 0.80)
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 45, 1)
                assert.are.equal(1, count(VS.Obs.Swing, 1)) -- the swing landed
                assert.are.equal(1, count(VS.Obs.Avoided)) -- the miss was the cast's: its effect undone
                assert.are.equal(
                    "cast_avoid_wide>swing_owes_row>credit_swing>=swing1>swing_score>credit_swing>=swing1>give_back>=cast",
                    rt.chain("give_back")
                )
            end)

            -- (L1304 (A)) the give-back paid with one candidate, so with two casts' bands holding the avoid (the latest
            -- among them) it undid a cast the pass-2/3 payment would have held divergent (spec 4.2)
            it("goes back divergent when a second cast, the latest, also took the avoid (L1304 A)", function()
                ctl.now = 50
                ctl.damage = { 40, 50, 10, 12 }
                ctl.Fire("PLAYER_REGEN_ENABLED")
                local c = fs.new(9, nil, nil, true)
                c.Class.abilities.spender_c.expects = "debuff"
                I.Build(fs.def(c), 1)
                ctl.now = 59.749
                ctl.Fire("PLAYER_SWING", 2.6, 0)
                mh = T.lastSwing[1]
                ctl.now = 60.4
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.now = 60.42
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_C)
                ctl.now = 60.48 -- past both casts' frames
                ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
                assert.are.same({ T.PROV, 0 }, { T.state[mh], count(VS.Obs.Avoided) })
                local d0 = T.divergent
                ctl.now = 60.55
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 45, 1)
                assert.are.same({ 1, 0, d0 + 1 }, { count(VS.Obs.Swing, 1), count(VS.Obs.Avoided), T.divergent })
            end)

            -- fix round 1 I1: a row held on a committed instant (fix A) is scored at its own time, so the tie may give it
            -- to a swing in the cast's frame; the swing's own wound hands it back, paid at the cast's success (not at
            -- the row's time, before the cast's own write)
            it("a held early row the tie gave a swing goes back to the cast at the cast's success", function()
                ctl.now = 50
                ctl.damage = { 40, 50, 10, 12 } -- 45 is the main hand's (exact)
                ctl.Fire("PLAYER_REGEN_ENABLED")
                local c = fs.new(9, nil, nil, true)
                c.Class.abilities.spender_c.expects = "debuff"
                I.Build(fs.def(c), 1)
                ctl.now = 59.911
                ctl.Fire("PLAYER_SWING", 2.6, 0) -- the row at 60.385 is at its core lag (0.474)
                ctl.now = 60.3
                ctl.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", "Cast-1", fs.SPENDER_C)
                ctl.now = 60.385
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- 15 ms before the success: held
                ctl.now = 60.4
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                assert.are.equal(0, count(VS.Obs.Avoided)) -- the tie: the swing's for now
                local at, inner = 0, I.Sources.Stage
                I.Sources.Stage = function(kind, t, a, b2, c2)
                    if kind == VS.Obs.Avoided then
                        at = t
                    end
                    return inner(kind, t, a, b2, c2)
                end
                ctl.now = 60.45 -- the swing's own wound (lag 0.539): it landed
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 45, 1)
                I.Sources.Stage = inner
                assert.are.equal(1, count(VS.Obs.Avoided))
                assert.are.equal(60.4, at)
            end)

            it("never holds a non-avoid miss (IMMUNE) on the swing: a swing takes avoids only", function()
                sunder(60.48, "IMMUNE")
                assert.are.same({ T.OPEN, "" }, { T.state[mh], T.avoid[mh] })
            end)

            it("leaves it to an unmapped success's window as nobody's, never held on the swing", function()
                local a0 = T.absorbed
                sunder(60.48, "MISS", 60.0)
                assert.are.same({ 1, T.OPEN, "" }, { T.absorbed - a0, T.state[mh], T.avoid[mh] })
            end)

            it("stays the cast's in its own frame (pass 1), the older swing still in flight", function()
                sunder(60.4)
                assert.are.equal(1, count(VS.Obs.Avoided))
                assert.are.same({ T.OPEN, T.OPEN }, { T.state[mh], T.state[oh] })
            end)

            -- the known limit (L2167 (c), ROWS 1.0.4; Fury L24 2614.8): an avoid row in our swing event's own ms that is
            -- nobody's (the harness's sameMs, P log 2) inside a debuff instant's own frame is paid to the cast (pass 1):
            -- its effect undone and its rage refunded though nothing avoided it, and the swing's own wound credits on
            -- top. Pinned, not fixed: the fix is a core pairing rule for own-frame avoid rows (the live check, L507).
            it(
                "known limit: an avoid row in our swing's own ms inside a cast's frame is paid to the cast (L2167 c)",
                function()
                    ctl.now = 50
                    ctl.damage = { 40, 50, 10, 12 } -- 45 is the main hand's (exact)
                    ctl.Fire("PLAYER_REGEN_ENABLED")
                    local c = fs.new(9, nil, nil, true)
                    c.Class.abilities.spender_c.expects = "debuff"
                    I.Build(fs.def(c), 1)
                    ctl.now = 60.4
                    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                    ctl.now = 60.423
                    ctl.Fire("PLAYER_SWING", 2.6, 0)
                    mh = T.lastSwing[1]
                    ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1) -- the same ms as the swing event
                    assert.are.same({ 1, T.OPEN }, { count(VS.Obs.Avoided), T.state[mh] })
                    ctl.now = 60.9 -- the swing's own wound: it landed, the cast keeps its refund
                    ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 45, 1)
                    assert.are.same({ 1, 1 }, { count(VS.Obs.Swing, 1), count(VS.Obs.Avoided) })
                end
            )

            it("is the cast's past its frame when no swing from before the cast owes a row", function()
                local c = fs.new(9, nil, nil, true)
                c.Class.abilities.spender_c.expects = "debuff"
                I.Build(fs.def(c), 1)
                ctl.now = 60.4
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.now = 60.48
                ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
                assert.are.equal(1, count(VS.Obs.Avoided))
            end)

            -- Feral harness gate seed 2 (lane swing-avoid-fix, L1793): Rip (an instant, no expects) at 87.2, our swing at
            -- 87.535 misses, its row at 87.711 (lag 0.176: the tail, outside its core band), 0.511 past Rip's success
            -- (inside its landing window): the swing owes that row, so the miss is held on it, never Rip's refund
            local function afterCast(rowT)
                ctl.now = 87.2
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.now = 87.535
                ctl.Fire("PLAYER_SWING", 2.6, 0)
                mh = T.lastSwing[1]
                ctl.now = rowT
                ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
            end

            it("holds it on a swing from after the cast that still owes its row too (Feral Rip)", function()
                afterCast(87.711)
                assert.are.equal(0, count(VS.Obs.Avoided))
                assert.are.same({ T.PROV, "MISS" }, { T.state[mh], T.avoid[mh] })
            end)

            it("gives it back to the cast when that later swing's own wound lands", function()
                ctl.now = 50
                ctl.damage = { 40, 50, 10, 12 } -- 45 is the main hand's (exact)
                ctl.Fire("PLAYER_REGEN_ENABLED")
                afterCast(87.711)
                ctl.Tick(87.8) -- the cast's window still open
                ctl.now = 87.82 -- the swing's own wound (lag 0.285): it landed, the miss was the cast's
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 45, 1)
                assert.are.same({ 1, 1 }, { count(VS.Obs.Swing, 1), count(VS.Obs.Avoided) })
            end)

            -- Feral harness gate seed 16 (lane swing-avoid-fix): our swing at 69.903 was credited provisionally by a
            -- white wound 51 ms later (past the frame, outside its core band: TENT); Rip at 70.4, and the swing's own
            -- dodge at 70.404 (lag 0.501, its core band) in Rip's own frame: the narrow-band row replaces the swing's
            -- provisional credit, never Rip's refund
            it("gives a cast's own-frame avoid to a provisionally credited swing whose core band holds it", function()
                rt.on(I)
                ctl.now = 50
                ctl.damage = { 40, 50, 10, 12 }
                ctl.Fire("PLAYER_REGEN_ENABLED")
                ctl.now = 69.903
                ctl.Fire("PLAYER_SWING", 2.6, 0)
                mh = T.lastSwing[1]
                ctl.now = 69.954
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 45, 1)
                assert.are.equal(T.TENT, T.state[mh])
                ctl.now = 70.4
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.now = 70.404
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                assert.are.equal(0, count(VS.Obs.Avoided))
                assert.are.same({ T.PROV, "DODGE", 1 }, { T.state[mh], T.avoid[mh], T.replaced })
                assert.are.equal(
                    "swing_score>credit_swing>=swing1>cast_narrow>credit_core_band>reroute>swing_replaces_credit>credit_swing>=swing1",
                    rt.chain("credit_core_band")
                )
            end)

            -- L1810, integ5 tracer C (shape B's mirror, Protection seed 6 t43.4): the cast's MISS stamped at its own
            -- success, inside a provisionally credited swing's core band, is the cast's; the swing keeps its credit
            it("leaves an avoid stamped at the cast's own success to the cast, not a provisional swing", function()
                ctl.now = 50
                ctl.damage = { 40, 50, 10, 12 }
                ctl.Fire("PLAYER_REGEN_ENABLED")
                ctl.now = 69.903
                ctl.Fire("PLAYER_SWING", 2.6, 0)
                mh = T.lastSwing[1]
                ctl.now = 69.954
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 45, 1)
                assert.are.equal(T.TENT, T.state[mh])
                ctl.now = 70.4 -- lag 0.497 to the swing: its core band
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
                assert.are.equal(1, count(VS.Obs.Avoided))
                assert.are.same({ T.TENT, "", 0 }, { T.state[mh], T.avoid[mh], T.replaced })
            end)

            -- review of swing-avoid-fix, Important 1: dual wield, the off hand open at 69.760 (lag 0.644 at the dodge,
            -- outside its band: the tie refused it). The matched provisional credit is replaced; the generic score never
            -- gives the row to that other open swing (no give-back record)
            it("replaces the provisional credit it matched, never another open swing's score (dual wield)", function()
                ctl.now = 50
                ctl.damage = { 40, 50, 10, 12 }
                ctl.Fire("PLAYER_REGEN_ENABLED")
                ctl.now = 69.76
                ctl.Fire("PLAYER_SWING", 2.6, 1)
                oh = T.lastSwing[2]
                ctl.now = 69.903
                ctl.Fire("PLAYER_SWING", 2.6, 0)
                mh = T.lastSwing[1]
                ctl.now = 69.954
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 45, 1)
                assert.are.same({ T.TENT, T.OPEN }, { T.state[mh], T.state[oh] })
                ctl.now = 70.4
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.now = 70.404
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                assert.are.equal(0, count(VS.Obs.Avoided))
                assert.are.same({ T.PROV, "DODGE", 1 }, { T.state[mh], T.avoid[mh], T.replaced })
                assert.are.same({ T.OPEN, "" }, { T.state[oh], T.avoid[oh] })
            end)

            it("leaves a swing's avoid with no cast near it to the swing (its core band)", function()
                ctl.now = 59.749
                ctl.Fire("PLAYER_SWING", 2.6, 0)
                mh = T.lastSwing[1]
                ctl.now = 60.223
                ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
                assert.are.same({ T.PROV, "MISS", 0 }, { T.state[mh], T.avoid[mh], count(VS.Obs.Avoided) })
            end)

            it("leaves a secret-amount avoid past the cast's frame to nobody, as before (live)", function()
                local c = fs.new(9, nil, nil, true)
                c.Class.abilities.spender_c.expects = "debuff"
                I.Build(fs.def(c), 1)
                ctl.now = 59.749
                ctl.Fire("PLAYER_SWING", 2.6, 0)
                mh = T.lastSwing[1]
                ctl.now = 60.4
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.now = 60.48
                ctl.Fire("UNIT_COMBAT", "target", "MISS", "", fake.SECRET, 1)
                assert.are.same({ 0, T.OPEN }, { count(VS.Obs.Avoided), T.state[mh] })
            end)

            it("allocates nothing on the held avoid nor on the tied cast's wound (the hot row path)", function()
                I.Sources.Stage = stage -- the spy allocates
                cleu:UnregisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
                ctl.now = 5
                ctl.damage = { 25, 35, 10, 12 }
                ctl.Fire("PLAYER_REGEN_ENABLED")
                local L = I.Log
                local a0, b0 = L.avoids, L.avoidsBack
                local bytes = alloc.bytes(function(i)
                    local t = 10 * i
                    ctl.now = t
                    ctl.Fire("PLAYER_SWING", 2.6, 0)
                    ctl.now = t + 0.65
                    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                    ctl.now = t + 0.731 -- past the cast's frame, the swing still owes its row: held on it
                    ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
                    ctl.now = t + 3
                    ctl.Fire("PLAYER_SWING", 2.6, 0)
                    ctl.now = t + 3.41
                    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_C)
                    ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- the tie
                    ctl.now = t + 3.674 -- the swing's own wound past the cast's frame: the dodge back to the cast
                    ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
                    ctl.Tick(t + 6)
                    I.Sources.Flush()
                end, 2000)
                assert.are.equal(0, bytes)
                assert.is_true(L.avoids - a0 >= 2 * 2200 and L.avoidsBack - b0 >= 2200) -- both paths ran each time
            end)
        end)

        -- gap AS, the tie holder's own wound (lane 9: rule tie_holder_wound): the swing holds the cast's dodge by the
        -- tie; its wound past the cast's frame, in its core band, is refused by the LR (a crowd), so the holder's own
        -- amount class names it: the swing landed, the dodge goes back to the cast
        it("credits a tie holder its own wound the LR refused, and the dodge back to the cast (lane 9)", function()
            rt.on(I)
            ctl.now = 150
            ctl.damage = { 25, 35, 10, 12 }
            ctl.Fire("PLAYER_REGEN_ENABLED")
            ctl.now = 163.13
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local sw = T.lastSwing[1]
            ctl.now = 163.54
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            assert.are.equal(T.PROV, T.state[sw])
            for c = 1, 8 do
                I.Log.bg[c] = 50 -- a crowd: the LR stays below its bar
            end
            ctl.now = 163.6
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            assert.are.equal(1, count(VS.Obs.Avoided)) -- the dodge was the cast's
            assert.are.equal(
                "cast_narrow>swing_wins_tie>swing_score>credit_swing>=swing1>tie_holder_wound>credit_swing>=swing1>give_back>=cast",
                rt.chain("tie_holder_wound")
            )
        end)

        -- (L1934 (1), pinned) two casts of ours in one frame and a swing in flight: the swing holds the dodge by the
        -- MELEE tie; its own wound gives it back with both casts as candidates (L1304 A: T.Release keeps them), so the
        -- latest success takes it (L1917's tie), never the older cast
        it("gives a held dodge back to the latest of two same-frame casts (L1934)", function()
            rt.on(I)
            local c = fs.new(9, nil, nil, true)
            c.Class.abilities.spender_c.expects = "debuff" -- avoids only: the swing's wound is no cast's
            I.Build(fs.def(c), 1)
            ctl.now = 150
            ctl.damage = { 25, 35, 10, 12 }
            ctl.Fire("PLAYER_REGEN_ENABLED")
            ctl.now = 163.13
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local sw = T.lastSwing[1]
            ctl.now = 163.54
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
            ctl.now = 163.55
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_C)
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            assert.are.same({ T.PROV, 0 }, { T.state[sw], count(VS.Obs.Avoided) }) -- MELEE wins the tie
            local t0 = T.ties
            ctl.now = 163.6
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            local at = 0
            for _, x in ipairs(staged) do
                at = x[1] == VS.Obs.Avoided and x[2] or at
            end
            assert.are.same({ 1, 1, 163.55, 1 }, { count(VS.Obs.Swing, 1), count(VS.Obs.Avoided), at, T.ties - t0 })
            assert.are.equal(
                "cast_narrow>swing_wins_tie>swing_score>credit_swing>=swing1>swing_score>credit_swing>=swing1>give_back"
                    .. ">latest_success_tie>=cast",
                rt.chain("give_back")
            )
        end)

        -- (L1934 (2), pinned) a passive's `track_` extra opens no ticket (expects NONE: Tracked.lua builds it with no
        -- field Expect.lua's default reads) and its success clears the latest ticket: the tie can never pay it, and an
        -- avoid in its frame stays divergent (no SPELL_MISSED, no undo), as the belief's `now` skips it (A.extra)
        for _, withExtra in ipairs({ false, true }) do
            it(
                "ties a same-frame dodge to the latest cast"
                    .. (withExtra and " unless an extra succeeded after it" or ""),
                function()
                    local c = fs.new(9, nil, nil, true)
                    c.Class.abilities.spender_c.expects = "debuff"
                    local def = fs.def(c)
                    def.abilities[#def.abilities + 1] = { key = "track_999001", id = 999001, cooldown = 0 }
                    def.abilityIds[#def.abilities], def.abilitySlot[#def.abilities] = { 999001 }, 0
                    I.Build(def, 1)
                    local x = I.ab.bySpell[999001]
                    assert.are.same({ true, X.NONE }, { I.ab.extra[x], I.ab.expKind[x] })
                    ctl.now = 150
                    ctl.Fire("PLAYER_REGEN_ENABLED")
                    ctl.now = 163.54
                    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                    ctl.now = 163.55
                    ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_C)
                    if withExtra then
                        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", 999001)
                    end
                    local t0, d0 = T.ties, T.divergent
                    ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
                    local n = withExtra and 0 or 1
                    assert.are.same({ n, 1 - n, n }, { T.ties - t0, T.divergent - d0, count(VS.Obs.Avoided) })
                end
            )
        end

        -- gap AS, the tie's wound (ledger L80, Rend): the cast's own-frame dodge went to the swing in flight by the
        -- MELEE tie; the swing's own wound 6 ms later falls in the cast's frame too, and the cast's open ticket took it
        it("gives the swing its own wound in the tied cast's frame, and the dodge back to the cast (L80)", function()
            rt.on(I)
            ctl.now = 150
            ctl.damage = { 25, 35, 10, 12 } -- 30 is the main hand's (exact)
            ctl.Fire("PLAYER_REGEN_ENABLED")
            ctl.now = 163.13
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local sw = T.lastSwing[1]
            ctl.now = 163.54
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C) -- no expects: an instant, any school
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            assert.are.same({ T.PROV, 0 }, { T.state[sw], count(VS.Obs.Avoided) }) -- MELEE wins the tie
            ctl.now = 163.546
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            assert.are.equal(1, count(VS.Obs.Swing, 1)) -- the swing's own wound
            assert.are.equal(1, count(VS.Obs.Avoided)) -- the dodge was the cast's: its effect undone
            assert.are.equal(0, count(VS.Obs.Landed)) -- the cast never landed
            assert.are.equal(
                "cast_narrow>swing_wins_tie>swing_score>credit_swing>=swing1>cast_narrow>tied_wound>credit_swing>=swing1>give_back>=cast",
                rt.chain("tied_wound")
            )
        end)

        -- gap AS (ledger L629, Feral Rake): the same tie, the swing's own wound outside its core band (lag 0.674) and
        -- past the cast's frame; the cast's open ticket took it, so the cast was believed landed with no refund
        it("gives the swing its own wound past the tied cast's frame outside its core band (L629)", function()
            ctl.now = 150
            ctl.damage = { 25, 35, 10, 12 }
            ctl.Fire("PLAYER_REGEN_ENABLED")
            ctl.now = 163.13
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.now = 163.54
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            ctl.now = 163.804
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            assert.are.same({ 1, 1, 0 }, { count(VS.Obs.Swing, 1), count(VS.Obs.Avoided), count(VS.Obs.Landed) })
        end)

        -- L1850 (Tracer A move 1, Feral seed 6 t40.6): Faerie Fire (avoids only) misses at its own stamp, in the core band
        -- of the main-hand swing from 0.464 s before, so the tie holds the MISS on the swing; the swing's own CRITICAL
        -- wound comes at lag 0.520 (learned median 0.469 +- 0.020: past the core band) and scores below the held avoid,
        -- so it went to the background and the MISS was never paid back (Faerie Fire believed up 40 s)
        describe("a tie holder's own wound past its core band (L1850)", function()
            local sw
            local function faerieFire(amount, crit, crowd, damage)
                local c = fs.new(9, nil, nil, true)
                c.Class.abilities.spender_c.expects = "debuff" -- Faerie Fire's declaration: its own avoid only
                I.Build(fs.def(c), 1)
                ctl.now = 150
                ctl.damage = damage or { 25, 35, 10, 12 }
                ctl.Fire("PLAYER_REGEN_ENABLED")
                I.Log.med[1], I.Log.spr[1] = 0.469, 0.020 -- the trace's learned main-hand lag
                ctl.now = 40.136 + 123
                ctl.Fire("PLAYER_SWING", 2.6, 0)
                sw = T.lastSwing[1]
                ctl.now = 40.6 + 123
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.Fire("UNIT_COMBAT", "target", "MISS", "", amount or 0, 1)
                assert.are.same({ T.PROV, 0 }, { T.state[sw], count(VS.Obs.Avoided) }) -- MELEE wins the tie
                if crowd then
                    for k = 1, 8 do
                        I.Log.bg[k] = 50 -- a crowd: the wound's LR stays below its bar
                    end
                end
                ctl.now = 40.656 + 123
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", crit and "CRITICAL" or "", amount or 60, 1)
            end

            it("credits the holder its own crit past the core band and pays the miss back to the cast", function()
                rt.on(I)
                faerieFire(nil, true)
                assert.are.equal(
                    "cast_narrow>swing_wins_tie>swing_score>credit_swing>=swing1>tie_holder_wound>credit_swing>=swing1>give_back>=cast",
                    rt.chain("tie_holder_tail")
                )
                assert.are.same({ 1, 1 }, { count(VS.Obs.Swing, 1), count(VS.Obs.Avoided) })
            end)

            it("does the same with every amount secret (live: the crit's flag plain, its amount not)", function()
                faerieFire(fake.SECRET, true)
                assert.are.same({ 1, 1 }, { count(VS.Obs.Swing, 1), count(VS.Obs.Avoided) })
            end)

            -- (review I1) no weapon damage read (a /reload in combat; another form or stance than the read's): timing
            -- alone with a plain amount whose class is 0; the credit's theta index is the one its LR cleared
            it("with no weapon damage read gives the miss back and its credit's verdict judges a real theta", function()
                faerieFire(nil, true, nil, { 0, 0, 0, 0 })
                assert.are.same({ 1, 1 }, { count(VS.Obs.Swing, 1), count(VS.Obs.Avoided) })
                local ok, err = pcall(I.CreditVerdict, T.rec[sw], true, 163.9)
                assert.is_true(ok, tostring(err))
            end)

            -- (review M1) the veto swing_score applies to any wound credit: that swing gave no rage, so it truly missed
            it("leaves the wound foreign when the holder's usability answers say it gave no rage (the veto)", function()
                local missed = I.Missed
                I.Missed = function(hand)
                    return hand == 1
                end
                finally(function()
                    I.Missed = missed
                end)
                faerieFire(nil, true)
                assert.are.same({ 0, 0, T.PROV }, { count(VS.Obs.Swing, 1), count(VS.Obs.Avoided), T.state[sw] })
            end)

            it("leaves the wound foreign once the cast stopped waiting (closed), as before", function()
                local c = fs.new(9, nil, nil, true)
                c.Class.abilities.spender_c.expects = "debuff"
                I.Build(fs.def(c), 1)
                ctl.now = 150
                ctl.damage = { 25, 35, 10, 12 }
                ctl.Fire("PLAYER_REGEN_ENABLED")
                I.Log.med[1], I.Log.spr[1] = 0.469, 0.020
                ctl.now = 163.136
                ctl.Fire("PLAYER_SWING", 2.6, 0)
                sw = T.lastSwing[1]
                ctl.now = 163.6
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
                T.Close(T.claimRival[sw], 163.62, "expired")
                ctl.now = 163.656
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 60, 1)
                assert.are.same({ 0, 0, T.PROV }, { count(VS.Obs.Swing, 1), count(VS.Obs.Avoided), T.state[sw] })
            end)

            it("leaves the wound foreign when its LR stays under the bar (a crowd), as before", function()
                faerieFire(nil, true, true)
                assert.are.same({ 0, 0, T.PROV }, { count(VS.Obs.Swing, 1), count(VS.Obs.Avoided), T.state[sw] })
            end)
        end)

        -- L1810 F1 (live: every amount secret): the swing's own secret white wound in its core band says it landed, so
        -- a cast's own-frame avoid in that band is the cast's, in either order
        describe("a swing's secret wound in its core band and a cast's own-frame avoid (L1810 F1)", function()
            local sw
            before_each(function()
                ctl.now = 150
                ctl.Fire("PLAYER_REGEN_ENABLED")
                ctl.now = 163.13
                ctl.Fire("PLAYER_SWING", 2.6, 0)
                sw = T.lastSwing[1]
                ctl.now = 163.6
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
            end)

            it("the wound first: the avoid stays the cast's, the swing still owes nothing of it", function()
                ctl.now = 163.603 -- lag 0.473, the core band
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", fake.SECRET, 1)
                ctl.now = 163.604
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", fake.SECRET, 1)
                assert.are.same({ 1, T.OPEN }, { count(VS.Obs.Avoided), T.state[sw] })
            end)

            -- the wound stamped in the success's own frame is the cast's own hit (a landed instant's direct damage), not
            -- the swing's landing: the avoid in a later frame stays the swing's by the tie (false-refund bisect, L1810)
            it(
                "the wound at the cast's own success stamp is the cast's hit: the tie keeps the avoid on the swing",
                function()
                    ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", fake.SECRET, 1) -- 163.6, lag 0.47
                    ctl.now = 163.603 -- lag 0.473, the core band
                    ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", fake.SECRET, 1)
                    assert.are.same({ 0, T.PROV }, { count(VS.Obs.Avoided), T.state[sw] })
                end
            )

            it(
                "wound and avoid both at the success stamp: one frame, timing cannot split them, F1 gives the avoid to the cast",
                function()
                    ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", fake.SECRET, 1) -- 163.6
                    ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", fake.SECRET, 1) -- 163.6, the same frame
                    assert.are.same({ 1, T.OPEN }, { count(VS.Obs.Avoided), T.state[sw] })
                end
            )

            it("the avoid first: the tie holds it on the swing, its secret wound then gives it back", function()
                ctl.now = 163.603
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", fake.SECRET, 1)
                assert.are.same({ 0, T.PROV }, { count(VS.Obs.Avoided), T.state[sw] }) -- MELEE wins the tie
                ctl.now = 163.61
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", fake.SECRET, 1)
                assert.are.same({ 1, 1, 0 }, { count(VS.Obs.Avoided), count(VS.Obs.Swing, 1), count(VS.Obs.Landed) })
            end)

            it("a secret wound outside the swing's core band changes nothing: the tie keeps the avoid", function()
                ctl.now = 163.33 -- lag 0.2
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", fake.SECRET, 1)
                ctl.now = 163.603
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", fake.SECRET, 1)
                assert.are.same({ 0, T.PROV }, { count(VS.Obs.Avoided), T.state[sw] })
            end)
        end)

        it(
            "a cast that takes no wound of that school keeps F1: a wound at its stamp is the swing's landing (L1810)",
            function()
                local c = fs.new(9, nil, nil, true)
                c.Class.abilities.spender_c.expects = "debuff"
                I.Build(fs.def(c), 1)
                ctl.now = 150
                ctl.Fire("PLAYER_REGEN_ENABLED")
                ctl.now = 163.13
                ctl.Fire("PLAYER_SWING", 2.6, 0)
                local s = T.lastSwing[1]
                ctl.now = 163.6
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_C)
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", fake.SECRET, 1)
                ctl.now = 163.603
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", fake.SECRET, 1)
                assert.are.same({ 1, T.OPEN }, { count(VS.Obs.Avoided), T.state[s] })
            end
        )

        it("stages a held crit once the narrow band passes with no replacement, and teaches then", function()
            I.ab.rMax[I.ab.bySpell[fs.SPENDER_P]] = 30
            T.Learn("Creature-1", 20, 1.5, 9)
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_P)
            ctl.now = 10.6
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 30, 8)
            local r = T.LagOf("Creature-1", 20)
            assert.is_true(math.abs(T.lagE[r] - 1.5) < 1e-9) -- not taught while provisional
            ctl.Tick(11.7) -- past the narrow band's end (11.65): final
            assert.are.same({ 1, 1 }, { count(VS.Obs.Crit), T.paid[X.FLIGHT] })
            assert.is_true(math.abs(T.lagE[r] - 0.6) < 1e-9)
            assert.are.equal(T.opened, sum())
        end)

        local function swingsOf(hand, c)
            local n = 0
            for _, s in ipairs(staged) do
                n = n + ((s[1] == VS.Obs.Swing and s[3] == c and s[4] == hand) and 1 or 0)
            end
            return n
        end

        it("re-offers the displaced wound to the open off-hand swing: our own swap is no foreign row (Fury)", function()
            ctl.now = 9
            ctl.damage = { 28, 32, 10, 12 } -- read at the combat end: 30 is the main hand's, never the off hand's
            ctl.Fire("PLAYER_REGEN_ENABLED")
            ctl.now = 9.3
            ctl.Fire("PLAYER_SWING", 2.6, 1)
            ctl.now = 9.88
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local main = T.lastSwing[1]
            ctl.now = 10.003 -- the off hand's median lag; 0.123 s after the main swing: the LR credits the main, early
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            assert.are.same({ T.TENT, 0 }, { T.state[main], swingsOf(2, 1) })
            ctl.now = 10.354 -- the main swing's own MISS, in its core band
            ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
            assert.are.same({ 0, 1, 1 }, { T.foreign, T.replaced, swingsOf(2, 1) })
            assert.are.same({ T.PROV, "MISS" }, { T.state[main], T.avoid[main] })
        end)

        it("makes a swing credit a spend already measured final instead of replacing it (spec 2.3)", function()
            local R = I.res
            local slot = R.slotOf[fs.RAGE]
            ctl.now = 150 -- after the fake client's start (100): the fold is in order
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local i = T.lastSwing[1]
            ctl.now = 150.2
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            I.Sources.Flush()
            I.Fold(150.2)
            assert.is_false(I.CreditFixed(T.rec[i]))
            R.spends[slot] = R.spends[slot] + 1 -- a spend of ours from the slot: the pool is measured
            ctl.now = 150.47
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            assert.are.same({ 0, 0, 1 }, { T.replaced, T.state[i], T.paid[X.MELEE] })
            assert.are.equal(0, count(VS.Obs.Swing, 6))
        end)

        it("pays an off-hand replacement in the main reference's core band final at once", function()
            ctl.now = 7
            ctl.damage = { 28, 32, 28, 32 }
            ctl.Fire("PLAYER_REGEN_ENABLED")
            ctl.now = 8
            ctl.Fire("PLAYER_SWING", 1.2, 0) -- its window closes before the rows (1.2 s)
            ctl.now = 9.2
            ctl.Fire("PLAYER_SWING", 1.5, 1) -- main reference 8: core band 9.686 +- 0.04; its own 9.903 +- 0.04
            local off = T.lastSwing[2]
            ctl.now = 9.4 -- early: credited provisionally
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            assert.are.equal(T.TENT, T.state[off])
            ctl.now = 9.686 -- the main reference's core band only
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 31, 1)
            assert.are.same({ 1, 0 }, { T.replaced, T.state[off] }) -- final: closed paid, not TENT again
        end)

        it("counts TENT tickets through pay-tentative, replace, final, close and combat end", function()
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.now = 10.2
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1) -- pay-tentative
            assert.are.equal(1, (counted()))
            ctl.now = 10.47
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- replaced: PROV
            assert.are.equal(0, (counted()))
            I.ab.rMax[I.ab.bySpell[fs.SPENDER_P]] = 30
            T.Learn("Creature-1", 20, 1.5, 9)
            ctl.now = 20
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_P)
            ctl.now = 20.6
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 8) -- pay-tentative
            assert.are.equal(1, (counted()))
            ctl.Tick(21.7) -- final
            assert.are.equal(0, (counted()))
            ctl.now = 30
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local i = T.lastSwing[1]
            ctl.now = 30.2
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            assert.are.equal(1, (counted()))
            T.Close(i, 30.3, "gone") -- a close path
            assert.are.equal(0, (counted()))
            ctl.now = 40
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.now = 40.2
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            assert.are.equal(1, (counted()))
            T.EndCombat(40.3)
            assert.are.equal(0, (counted()))
        end)

        -- one-event-feed plan Step 1 (Task 8a-6): a row reaches the core only once its outcome is settled, once per
        -- swing; the belief's provisional credits and the verdict's retraction stay belief-only
        local function swingRows(hand)
            local n = 0
            for _, r in ipairs(got) do
                local off = (r[2] == "SWING_DAMAGE" and r[21]) or (r[2] == "SWING_MISSED" and r[13])
                if (r[2] == "SWING_DAMAGE" or r[2] == "SWING_MISSED") and (hand == nil or hand == (off and 2 or 1)) then
                    n = n + 1
                end
            end
            return n
        end
        local function settled(hand)
            local n = 0
            for _, s in ipairs(staged) do
                n = n + ((s[1] == VS.Obs.SwingSettled and (hand == nil or s[4] == hand)) and 1 or 0)
            end
            return n
        end
        local function recordOf(c)
            for k = #staged, 1, -1 do
                if staged[k][1] == VS.Obs.Swing and staged[k][3] == c then
                    return staged[k][2]
                end
            end
        end

        it("emits no row for a TENT swing credit its own avoid replaces; the avoid's row at the close", function()
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.now = 10.2 -- before the core band: TENT
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            assert.are.equal(0, swingRows())
            ctl.now = 10.47
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- replaced
            ctl.Tick(13)
            assert.are.equal(1, swingRows())
            assert.are.same({ "SWING_MISSED", 10, "DODGE" }, { got[#got][2], got[#got][1], got[#got][12] })
        end)

        it("emits a TENT swing's row once, at its final, back-dated to the swing", function()
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local i = T.lastSwing[1]
            ctl.now = 10.2
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 30, 1)
            assert.are.same({ T.TENT, 0, 0 }, { T.state[i], swingRows(), settled() })
            ctl.Tick(12)
            assert.are.same({ 1, 1 }, { swingRows(), settled() })
            assert.are.same(
                { "SWING_DAMAGE", 10, 30, true },
                { got[#got][2], got[#got][1], got[#got][12], got[#got][18] }
            )
            ctl.Tick(13)
            assert.are.equal(1, swingRows())
        end)

        it("emits no second row when the verdict retracts a settled swing past its window", function()
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 0.5, 0) -- its window ends at 10.5
            ctl.now = 10.47 -- the core band: final
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            assert.are.equal(1, swingRows())
            assert.is_true(I.CreditVerdict(recordOf(1), false, 10.6, true)) -- short and firm: retracted
            assert.are.equal(1, I.Log.oracle.retracted)
            ctl.Tick(10.7)
            ctl.Tick(13)
            assert.are.same({ 1, 1 }, { swingRows(), settled() })
        end)

        it("settles a retracted swing's re-open paid again never twice: no second row; its rage again", function()
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.now = 10.36 -- the core band: final
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            assert.is_true(I.CreditVerdict(recordOf(1), false, 10.4, true)) -- retracted: the swing re-opened
            ctl.now = 10.55 -- still its core band: the re-open's own row
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 31, 1)
            ctl.Tick(13)
            assert.are.equal(2, count(VS.Obs.Swing, 1)) -- the belief's rage model credits it again
            assert.are.same({ 1, 1 }, { swingRows(), settled() })
        end)

        it("settles twin hands swung in one ms each once: the guard is per hand (K14)", function()
            ctl.now = 7
            ctl.damage = { 28, 32, 28, 32 }
            ctl.Fire("PLAYER_REGEN_ENABLED")
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.Fire("PLAYER_SWING", 2.6, 1)
            ctl.now = 10.474 -- the main hand's median lag
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            ctl.now = 10.703 -- the off hand's
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 29, 1)
            ctl.Tick(13)
            assert.are.same({ 1, 1, 1, 1 }, { swingRows(1), swingRows(2), settled(1), settled(2) })
        end)

        local function rowsOf(sub, act)
            local n = 0
            for _, r in ipairs(got) do
                n = n + ((r[2] == sub and (act == nil or r[12] == act)) and 1 or 0)
            end
            return n
        end
        local function settledAs(kind)
            local n = 0
            for _, s in ipairs(staged) do
                n = n + ((s[1] == VS.Obs.SwingSettled and s[3] == kind) and 1 or 0)
            end
            return n
        end

        -- R23 (owner 2026-11-04): a re-open's real avoid is a new settled fact, not the retracted credit; the dodge row
        -- from us is what a pack's dodge window reads (source our GUID, SWING_MISSED, DODGE)
        it(
            "emits a retracted swing's re-open closing on a real avoid: one SWING_MISSED and one settle (R23)",
            function()
                ctl.now = 10
                ctl.Fire("PLAYER_SWING", 2.6, 0)
                ctl.now = 10.36 -- the core band: final
                ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
                assert.is_true(I.CreditVerdict(recordOf(1), false, 10.4, true)) -- retracted: the swing re-opened
                ctl.now = 10.55
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- the re-open's real avoid
                ctl.Tick(13)
                ctl.Tick(14)
                assert.are.same({ 1, 1 }, { rowsOf("SWING_MISSED", "DODGE"), settledAs(I.HitKind.DODGE) })
                assert.are.same({ 2, 2 }, { swingRows(), settled() }) -- the wound's row and settle stay (one each)
                local r = got[#got]
                assert.are.same({ "SWING_MISSED", I.Log.player, "DODGE" }, { r[2], r[4], r[12] })
            end
        )

        it("closes a retracted swing's re-open with no row and no settle when nothing avoids it", function()
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.now = 10.36
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            assert.is_true(I.CreditVerdict(recordOf(1), false, 10.4, true))
            ctl.Tick(13)
            assert.are.same({ 1, 1 }, { swingRows(), settled() })
        end)

        -- M3 (8a-6 review): a TENT ticket open at combat end is final there, so a killing blow gets its row
        it("emits a TENT swing's row at combat end", function()
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.now = 10.2 -- before the core band: TENT
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            assert.are.equal(0, swingRows())
            ctl.now = 10.25
            ctl.Fire("PLAYER_REGEN_ENABLED")
            assert.are.same({ 1, 1 }, { swingRows(), settled() })
            assert.are.same({ "SWING_DAMAGE", 10, 30 }, { got[#got][2], got[#got][1], got[#got][12] })
            assert.are.equal(0, (counted()))
        end)

        it("emits a TENT spell's row at combat end", function()
            I.ab.rMax[I.ab.bySpell[fs.SPENDER_P]] = 30
            T.Learn("Creature-1", 20, 1.5, 9) -- narrow band [11.35, 11.65] for the 10 s cast
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_P)
            ctl.now = 10.6 -- the widened band: TENT
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 8)
            assert.are.equal(0, rowsOf("SPELL_DAMAGE"))
            ctl.now = 10.7
            ctl.Fire("PLAYER_REGEN_ENABLED")
            assert.are.equal(1, rowsOf("SPELL_DAMAGE"))
        end)

        -- M4 (8a-6 review): T.onFinal's held spell row, and the quiet divergent avoid
        it("emits a TENT spell wound's row once, at its final, at the cast", function()
            I.ab.rMax[I.ab.bySpell[fs.SPENDER_P]] = 30
            T.Learn("Creature-1", 20, 1.5, 9)
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_P)
            ctl.now = 10.6
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 8)
            assert.are.same({ 1, 0 }, { (counted()), rowsOf("SPELL_DAMAGE") })
            ctl.Tick(11.7) -- final
            assert.are.equal(1, rowsOf("SPELL_DAMAGE"))
            assert.are.same({ 10, 30 }, { got[#got][1], got[#got][15] })
            ctl.Tick(13)
            assert.are.equal(1, rowsOf("SPELL_DAMAGE"))
        end)

        it("emits no SPELL_MISSED for a TENT divergent avoid, at its final either", function()
            I.ab.rMax[I.ab.bySpell[fs.SPENDER_P]] = 30
            T.Learn("Creature-1", 20, 1.5, 9)
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_P)
            ctl.now = 10.1
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_P)
            ctl.now = 10.6
            ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
            assert.are.same({ 1, 1 }, { T.divergent, (counted()) })
            ctl.Tick(13)
            assert.are.same({ 0, 0 }, { rowsOf("SPELL_MISSED"), (counted()) })
        end)

        it("pays a pass (a) row final at once: no TENT", function()
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_F)
            ctl.now = 10.01
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 30, 4)
            assert.are.same({ 1, 1 }, { T.paid[X.FRAME], count(VS.Obs.Crit) })
        end)
    end)

    describe("assumed outcomes, expiry EV (attribution-recovery decision 51 as ruled 2026-10-23)", function()
        local staged, stage

        before_each(function()
            staged, stage = {}, I.Sources.Stage
            I.Sources.Stage = function(kind, t, a, b, c)
                staged[#staged + 1] = { kind, b, c }
                return stage(kind, t, a, b, c)
            end
        end)

        after_each(function()
            I.Sources.Stage = stage
        end)

        local function count(c)
            local n = 0
            for _, s in ipairs(staged) do
                n = n + ((s[1] == VS.Obs.Swing and s[3] == c) and 1 or 0)
            end
            return n
        end

        local function assumedSwing() -- a provider's HIT (T.Assume) before its row
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local i = T.lastSwing[1]
            T.Assume(i, 10.7)
            return i
        end

        it("stages the expectation at a swing's lost close; no shadow before it", function()
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local i = T.lastSwing[1]
            ctl.Tick(10 + T.PendingWindow(1) + 0.01)
            assert.are.same({ T.OPEN, 0 }, { T.state[i], count(5) })
            ctl.Tick(11.6)
            assert.are.same({ 1, 1 }, { T.closed.lost, count(5) })
        end)

        it(
            "stages nothing at a lost close when a white avoid nobody took fell in the window (maybe its own)",
            function()
                for c = 1, 8 do
                    I.Log.bg[c] = 50 -- a crowd: a late avoid stays below the LR bar
                end
                ctl.now = 10
                ctl.Fire("PLAYER_SWING", 2.6, 0)
                ctl.now = 11.2
                ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- below the LR bar in the crowd: foreign
                ctl.Tick(11.6)
                assert.are.same({ 1, 1, 0 }, { T.foreign, T.closed.lost, count(5) })
            end
        )

        it("stages nothing at a retraction's re-open's lost close", function()
            ctl.now = 10
            T.OpenSwing(10, 1, "Creature-1", 1.5, 0, false, true)
            ctl.Tick(11.6)
            assert.are.same({ 1, 0 }, { T.closed.lost, count(5) })
        end)

        it("stages the expectation of a swing combat end closes inside its land window; none past it", function()
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.now = 10.15 -- combat ends before the swing's row (it lands after PLAYER_REGEN_ENABLED)
            ctl.Fire("PLAYER_REGEN_ENABLED")
            assert.are.same({ 1, 1 }, { T.closed.ended, count(5) })
            ctl.now = 20
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.now = 20 + T.PendingWindow(1) + 0.05 -- past its land window: no row of it can still come
            ctl.Fire("PLAYER_REGEN_ENABLED")
            assert.are.same({ 2, 1 }, { T.closed.ended, count(5) })
        end)

        it("assumes an open swing at once through T.Assume (a provider's HIT), once", function()
            local i = assumedSwing()
            T.Assume(i, 10.8)
            assert.are.same({ T.ASSUMED, 1 }, { T.state[i], count(5) })
        end)

        it("confirms an assumed swing's own hit: the assumption's record becomes the credit", function()
            local i = assumedSwing()
            ctl.now = 10.47
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            assert.are.same({ 1, 0, 1 }, { count(7), count(6), T.closed.confirmed })
            assert.are.equal(0, T.state[i])
        end)

        it("leaves a late white row the LR rejects foreign: an assumed swing is never Overdue", function()
            for c = 1, 8 do
                I.Log.bg[c] = 50 -- a crowd: the late row stays below the LR bar
            end
            local i = assumedSwing()
            ctl.now = 11.2
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            assert.are.same({ 1, 0, T.ASSUMED }, { T.foreign, count(7), T.state[i] })
        end)

        it("refunds an assumed swing's own dodge: closed refunded at the window's end", function()
            assumedSwing()
            ctl.now = 10.47
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            assert.are.equal(1, count(6))
            ctl.Tick(11.6)
            assert.are.equal(1, T.closed.refunded)
        end)

        it("counts ASSUMED tickets through assume, confirm, refund, expiry and combat end", function()
            assumedSwing()
            assert.are.same({ 0, 1 }, { counted() })
            ctl.now = 10.47
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1) -- confirmed
            assert.are.same({ 0, 0 }, { counted() })
            ctl.now = 20
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            T.Assume(T.lastSwing[1], 20.7)
            assert.are.same({ 0, 1 }, { counted() })
            ctl.now = 20.47
            ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) -- refunded: PROV
            assert.are.same({ 0, 0 }, { counted() })
            ctl.now = 30
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            T.Assume(T.lastSwing[1], 30.7)
            assert.are.same({ 0, 1 }, { counted() })
            ctl.Tick(31.6) -- the assumption stands: closed assumed
            assert.are.same({ 0, 0 }, { counted() })
            assert.are.equal(1, T.closed.assumed)
            ctl.now = 40
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            T.Assume(T.lastSwing[1], 40.7)
            assert.are.same({ 0, 1 }, { counted() })
            T.EndCombat(40.8)
            assert.are.same({ 0, 0 }, { counted() })
        end)

        it("lets an assumption stand when no row comes: closed assumed, never lost", function()
            assumedSwing()
            ctl.Tick(11.6)
            assert.are.same({ 1, 0, 1 }, { T.closed.assumed, T.lost[X.MELEE], count(5) })
            assert.are.equal(T.opened, sum())
        end)
    end)

    describe("TICKS", function()
        local function wound(t, amount, sch)
            ctl.now = t
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", amount, sch)
        end

        it("opens the direct ticket and the ticks of an instant with ticks; pays each tick on schedule", function()
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_M)
            wound(10.002, 9, 64) -- the direct hit re-anchors the schedule
            for _, t in ipairs({ 13.038, 16.022, 19.072, 21.969 }) do
                wound(t, 4, 64)
            end
            assert.are.same({ 1, 1 }, { T.paid[X.FRAME], T.paid[X.TICKS] })
            assert.are.same({ "SPELL_PERIODIC_DAMAGE", 21.969 }, { got[#got][2], got[#got][1] })
        end)

        it("leaves a tick outside every band foreign", function()
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_M)
            wound(10.002, 9, 64)
            wound(11.5, 4, 64)
            assert.are.equal(1, T.foreign)
        end)

        it("closes the old schedule as refreshed on a recast; the new one pays", function()
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_M)
            wound(10.002, 9, 64)
            wound(13.0, 4, 64)
            ctl.now = 14
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_M)
            wound(14.002, 8, 64)
            assert.are.equal(1, T.closed.refreshed)
            wound(17.01, 4, 64)
            local paidTicks = 0
            for i = 1, T.CAP do
                if T.state[i] ~= T.FREE and T.kind[i] == X.TICKS then
                    paidTicks = T.done[i]
                end
            end
            assert.are.equal(1, paidTicks)
            assert.are.equal(0, T.lost[X.TICKS])
        end)

        it("closes a dead unit's ticks as closedDead, ours when we killed it, never lost", function()
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_M)
            wound(10.002, 9, 64)
            ctl.Fire("PARTY_KILL", "Player-1", "Creature-1")
            ctl.Fire("UNIT_DIED", "Creature-1")
            assert.are.same({ 1, 1, 0 }, { T.closed.dead, T.ours, T.lost[X.TICKS] })
        end)

        it(
            "anchors a ticks-only flight at half the flight with a widened band, then snaps to the first tick",
            function()
                I.ab.rMax[I.ab.bySpell[fs.SPENDER_S]] = 30 -- 30 / 40: a 0.75 s flight at most
                ctl.now = 10
                ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_S)
                wound(13.7, 6, 8) -- 3 s after a 0.7 s flight: inside 10.375 + 3 +- (0.1 + 0.375)
                local i
                for j = 1, T.CAP do
                    if T.state[j] ~= T.FREE and T.kind[j] == X.TICKS then
                        i = j
                    end
                end
                assert.are.same({ 1, 0 }, { T.done[i], T.wide[i] })
                assert.is_true(math.abs(T.anchor[i] - 10.7) < 1e-9)
            end
        )

        it("closes a ticks-only ticket with nothing owed when its application is avoided at range", function()
            I.ab.rMax[I.ab.bySpell[fs.SPENDER_S]] = 30
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_S)
            ctl.now = 10.7
            ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
            assert.are.same({ 1, 0 }, { T.paid[X.TICKS], T.lost[X.TICKS] })
        end)

        it("closes a schedule on an early removal of its debuff, not at its modelled expiry", function()
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_M)
            wound(10.002, 9, 64)
            T.AuraGone(fs.SPENDER_M, "Creature-1", 22.002) -- the duration: the last tick still owed
            assert.are.equal(0, T.closed.signal)
            T.AuraGone(fs.SPENDER_M, "Creature-1", 15) -- removed early (a handler's removeDebuff)
            assert.are.equal(1, T.closed.signal)
        end)

        it("finds the schedule by its aura's spell ID, not its cast's", function()
            T.tickAuraId[I.ab.bySpell[fs.SPENDER_M]] = 99001 -- an aura whose ID differs from its cast's
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_M)
            wound(10.002, 9, 64)
            T.AuraGone(fs.SPENDER_M, "Creature-1", 15)
            assert.are.equal(0, T.closed.signal)
            T.AuraGone(99001, "Creature-1", 15)
            assert.are.equal(1, T.closed.signal)
        end)

        it("leaves the old schedule open when a recast's direct row is an avoid", function()
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_M)
            wound(10.002, 9, 64)
            wound(13.0, 4, 64)
            ctl.now = 14
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_M)
            ctl.now = 14.002
            ctl.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
            assert.are.same({ 0, 1 }, { T.closed.refreshed, T.closed.signal })
            wound(16.0, 4, 64) -- the old schedule's second tick
            assert.are.equal(0, T.foreign)
        end)

        it("refreshes an alone schedule at the recast's first tick, and at its old expiry before that", function()
            I.ab.rMax[I.ab.bySpell[fs.SPENDER_S]] = 30
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_S)
            wound(13.7, 6, 8)
            ctl.now = 15
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_S)
            assert.are.equal(0, T.closed.refreshed) -- not confirmed yet
            wound(18.1, 6, 8) -- the recast's first tick (its old tick at 16.7 never came)
            assert.are.same({ 1, 0 }, { T.closed.refreshed, T.lost[X.TICKS] })
            for _, t in ipairs({ 21.1, 24.1 }) do
                wound(t, 6, 8)
            end
            ctl.now = 25 -- recast near the end: the new first tick is due 28.4, the old last (30.1) never comes
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", fs.SPENDER_S)
            wound(27.1, 6, 8) -- the old schedule's fourth tick
            ctl.Tick(30.3)
            assert.are.same({ 2, 0 }, { T.closed.refreshed, T.lost[X.TICKS] })
        end)
    end)

    it("pays a tick in a learned schedule's and a banded projectile's bands to the schedule (owner ruling)", function()
        I.ab.rMax[I.ab.bySpell[fs.SPENDER_P]] = 30
        I.ab.rMax[I.ab.bySpell[fs.SPENDER_S]] = 30
        for _, v in ipairs({ 14, 16, 15 }) do -- the nature projectile's band: [0.6 x 14.1, 1.6 x 15.95]; its lag 1.5 s
            T.Pay(T.OpenCast(1, I.ab.bySpell[fs.SPENDER_P], fs.SPENDER_P, "Creature-1"), 2.5, false, v, "", true, 3)
        end
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_S) -- a nature schedule (3 s ticks)
        ctl.now = 13.7
        ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 6, 8) -- its first tick: no tick band yet; snaps to 10.7
        ctl.now = 15.2
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_P) -- due at 16.7 +- 0.15
        ctl.now = 16.7
        ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 7, 8) -- the second tick, also in the projectile's narrow band
        ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 15, 8) -- the projectile's own landing, the same ms
        local ticks
        for j = 1, T.CAP do
            if T.state[j] ~= T.FREE and T.kind[j] == X.TICKS then
                ticks = j
            end
        end
        assert.are.same({ 2, 7, 4 }, { T.done[ticks], T.tickAmt[ticks], T.paid[X.FLIGHT] })
    end)

    it(
        "ranks a banded direct ticket before a nearer tick in both bands; a tick-only row pays the tick (K21)",
        function()
            I.ab.rMax[I.ab.bySpell[fs.SPENDER_P]] = 30
            I.ab.rMax[I.ab.bySpell[fs.SPENDER_S]] = 30
            for _, v in ipairs({ 14, 16, 15 }) do -- the nature projectile's band: [0.6 x 14.1, 1.6 x 15.95]; its lag 1.5 s
                T.Pay(T.OpenCast(1, I.ab.bySpell[fs.SPENDER_P], fs.SPENDER_P, "Creature-1"), 2.5, false, v, "", true, 3)
            end
            ctl.now = 10
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_S) -- a nature schedule (3 s ticks)
            ctl.now = 13.7
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 10, 8) -- its first tick: the tick band [5, 20]; next at 16.7
            ctl.now = 15.25
            ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", fs.SPENDER_P) -- due at 16.75 +- 0.15
            local ticks
            for j = 1, T.CAP do
                if T.state[j] ~= T.FREE and T.kind[j] == X.TICKS then
                    ticks = j
                end
            end
            ctl.now = 16.72
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 12, 8) -- in both bands, the tick's closure nearer
            assert.are.same({ 4, 1 }, { T.paid[X.FLIGHT], T.done[ticks] })
            ctl.now = 16.73
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 6, 8) -- in the tick's band only
            assert.are.same({ 2, 6 }, { T.done[ticks], T.tickAmt[ticks] })
        end
    )

    it("CHANNEL (untested in game, U9): pays a tick per period and closes on its stop", function()
        ctl.now = 10
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", fs.SPENDER_H)
        for _, t in ipairs({ 11.02, 11.98, 13.1 }) do
            ctl.now = t
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 5, 64)
        end
        ctl.Fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "Cast-1", fs.SPENDER_H)
        assert.are.same({ 1, 0 }, { T.closed.signal, T.foreign })
    end)
    describe("with a stub Outcomes provider", function()
        local answer
        before_each(function()
            answer = I.UNDECIDED
            I.OUTCOMES.stub = setmetatable({
                name = "stub",
                SWING_DELAY = 0.015,
                SwingOutcome = function()
                    return answer
                end,
            }, { __index = I.OUTCOMES.default })
            local d = fs.def(fs.new(9, false, false, true))
            d.providers = { outcomes = "stub" }
            I.Build(d, 1)
        end)

        it("AVOID: the swing takes no wound and pends no rage", function()
            answer = I.AVOID
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.Tick(10.02)
            local i = T.lastSwing[1]
            assert.are.equal(2, T.told[i])
            assert.are.equal(0, T.SwingPending(1, 10.02))
            ctl.now = 10.47
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
            assert.are.equal(1, T.foreign)
        end)

        it("HIT: the swing is assumed at once (the recovery shadow)", function()
            answer = I.HIT
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.Tick(10.02)
            local i = T.lastSwing[1]
            assert.are.same({ 1, T.ASSUMED }, { T.told[i], T.state[i] })
        end)

        it("HIT for an unpinned swing or a retraction's re-open: told, not assumed", function()
            answer = I.HIT
            ctl.guid.target = nil
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            local i = T.lastSwing[1]
            assert.are.equal("", T.guid[i])
            local j = T.OpenSwing(10, 1, "Creature-0-1", 2.6, 0, false, true)
            ctl.Tick(10.02)
            assert.are.same({ 1, T.OPEN }, { T.told[i], T.state[i] })
            assert.are.same({ 1, T.OPEN }, { T.told[j], T.state[j] })
        end)

        it("AVOID: the swing's lost close stages no expectation", function()
            answer = I.AVOID
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.Tick(10.02)
            local i = T.lastSwing[1]
            local n = I.Sources.stN
            T.onLost(i)
            assert.are.equal(n, I.Sources.stN)
            T.told[i] = 3 -- the same swing unanswered: the expectation is staged
            T.onLost(i)
            assert.are.equal(n + 1, I.Sources.stN)
        end)

        it("UNDECIDED: today's path (asked once, never again)", function()
            ctl.now = 10
            ctl.Fire("PLAYER_SWING", 2.6, 0)
            ctl.Tick(10.02)
            local i = T.lastSwing[1]
            assert.are.same({ 3, T.OPEN }, { T.told[i], T.state[i] })
        end)
    end)
end)
