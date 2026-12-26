-- tests/Forever/rage_floor_spec.lua: the believed rage's floor never takes a rage nobody saw paid (RAGE-FLOOR-135): each
-- the smallest run of client events that once put it over the truth. The top always holds the other reading.
local headless = require("Game.harness.headless")
local content = require("Forever.helpers.fury_gate").content(60)

local RAGE = 1
local SUNDER_ARMOR, HEROIC_STRIKE, RECKLESS_SWINGS, EXECUTE = 11597, 25286, 1329555, 20662

describe("the rage floor", function()
    local H, VS, I, R, r

    -- a fight whose rage is `v` exactly
    before_each(function()
        H = headless.new({ character = content.character(), pack = content.PACK })
        assert.are.same({}, H.loadErrors)
        H.ctl.inCombat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        assert(headless.cycle(H, H.ctl.now + 1))
        VS, I = H.ns.VirtualState, H.ns.VirtualStateInternal
        R = I.res
        r = R.slotOf[RAGE]
        for hand = 0, 1 do -- the fight's first swings: their rows may come at any lag
            H.Fire("PLAYER_SWING", 2.6, hand)
        end
        assert(headless.cycle(H, H.ctl.now + 3))
    end)

    local function rage(v)
        R.est0[r], R.lo0[r], R.hi0[r] = v, v, v
    end

    local function drain(dt)
        assert(headless.cycle(H, H.ctl.now + dt))
    end

    local function reads(lo, est, hi, what)
        local function one(want, got, name)
            assert.is_true(math.abs(want - got) < 0.1, ("%s: %s %.2f, not %.2f"):format(what, name, got, want))
        end
        one(lo, R.lo0[r], "floor")
        one(est, R.est0[r], "estimate")
        one(hi, R.hi0[r], "top")
    end

    local n = 0
    local function cast(id)
        n = n + 1
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. n, id)
    end

    it("takes no refund for an avoid our swing of the same moment may own (1)", function()
        rage(40)
        cast(SUNDER_ARMOR)
        drain(0.04)
        local paid = 40 - R.lo0[r]
        assert.are.equal(15, paid)
        H.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1) -- the control: no swing out, the avoid is the cast's
        drain(0.001)
        reads(37, 37, 37, "the cast's own avoid gives 80% back")

        drain(1.5)
        -- others' avoids are common here, so a swing's at once (its rows come 0.47 s later) is refused by the score
        I.Log.bg[7] = I.Log.quiet + 60
        rage(40)
        cast(SUNDER_ARMOR)
        drain(0.04)
        H.Fire("PLAYER_SWING", 1.9, 1)
        local rules = {}
        I.Rows.trace = function(ev, k)
            if ev == "rule" then
                rules[I.Rows.RULES[k][1]] = true
            end
        end
        H.Fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
        assert.is_true(rules.tie_refused and rules.pay_cast, "the swing refused it: the cast's again")
        drain(0.001)
        assert.is_true(
            R.lo0[r] <= 25 + 1e-6,
            ("floor %.2f: the refund of an avoid that may be the swing's"):format(R.lo0[r])
        )
        assert.is_true(R.hi0[r] >= 37, ("top %.2f: the refund the cast may have had"):format(R.hi0[r]))
    end)

    it("takes no white hit's rage from the swing a Heroic Strike replaced (2)", function()
        for _, first in ipairs({ "success", "swing" }) do
            drain(3)
            rage(26)
            R.hi0[r] = 50 -- the top bounds nothing here
            if first == "swing" then
                H.Fire("PLAYER_SWING", 2.6, 0)
            end
            cast(HEROIC_STRIKE)
            if first == "success" then
                H.Fire("PLAYER_SWING", 2.6, 0) -- live, 230 of 230: in the success's frame, after it
            end
            drain(0.15)
            assert.are.equal(14, R.lo0[r])
            I.Sources.Direct(VS.Obs.Usable, H.ctl.now, I.ab.bySpell[SUNDER_ARMOR], 1, 0)
            VS.Drain(H.ctl.now) -- a yes at 15: Unbridled Wrath's point may have come, a white hit's rage did not
            assert.is_true(
                math.abs(R.lo0[r] - 15) < 0.1,
                ("%s first: floor %.2f after a yes at 15 rage"):format(first, R.lo0[r])
            )
        end
    end)

    it("takes no white hit's rage a yes does not prove: that swing may have been avoided (2)", function()
        local function yes(top)
            drain(3)
            rage(14)
            H.Fire("PLAYER_SWING", 2.6, 0)
            drain(0.15)
            R.hi0[r] = R.hi0[r] + top -- what else the pool may hold
            I.Sources.Direct(VS.Obs.Usable, H.ctl.now, I.ab.bySpell[SUNDER_ARMOR], 1, 0)
            VS.Drain(H.ctl.now)
            return R.lo0[r], R.est0[r]
        end
        local lo, est = yes(0) -- without the swing 14 at most: it landed
        assert.is_true(lo > 20 and est >= lo, ("the control: floor %.2f, estimate %.2f"):format(lo, est))
        lo, est = yes(5) -- up to 19 without it
        assert.is_true(math.abs(lo - 15) < 0.1, ("floor %.2f after a yes at 15 rage"):format(lo))
        assert.is_true(est > 20, ("the likely reading, estimate %.2f"):format(est))
    end)

    it("takes no charge's rage from a swing whose outcome no row showed (3)", function()
        local function swing(charged)
            if charged then
                cast(RECKLESS_SWINGS)
            end
            drain(1)
            rage(20)
            H.Fire("PLAYER_SWING", 2.6, 0)
            drain(2)
            return R.lo0[r], R.est0[r], R.hi0[r]
        end
        local lo0, est0, hi0 = swing(false)
        drain(3)
        local lo, est, hi = swing(true)
        assert.is_true(
            math.abs(est - est0 - 5) < 0.2,
            ("the control: it likely landed, estimate +%.2f"):format(est - est0)
        )
        assert.is_true(hi >= hi0 + 5 - 0.2, ("top +%.2f"):format(hi - hi0))
        assert.is_true(lo <= lo0 + 1e-6, ("floor +%.2f of a swing that may have been avoided"):format(lo - lo0))
    end)

    it("takes no charge's rage from a swing whose rage our cast spent with the pool (4)", function()
        cast(RECKLESS_SWINGS)
        drain(1)
        rage(40)
        H.Fire("PLAYER_SWING", 2.6, 0)
        local swung = H.ctl.now
        drain(0.2)
        cast(EXECUTE)
        drain(0.05)
        assert.are.equal(0, R.lo0[r])
        I.Sources.Direct(VS.Obs.SwingSettled, H.ctl.now, 1, swung, I.HitKind.WOUND) -- its row, after the Execute
        VS.Drain(H.ctl.now)
        assert.is_true(R.lo0[r] < 1, ("floor %.2f: the Execute took that 5 rage too"):format(R.lo0[r]))
    end)
end)
