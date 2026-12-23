-- tests/Forever/unpaid_pick_engine_spec.lua (TIMING-130, rule E): the walk does not end at a pick that is due within
-- EARLY_EXIT but only waits for its cost. As wowsims, which passes over an entry it cannot pay and casts the ready one
-- below (sim/core/apl.go), the entries below are judged and the smallest real wait wins. A pick that waits for its
-- cooldown or its condition ends the walk as before. On a booted Fury Warrior (rage has no near-cost mark) and Fire Mage
-- (mana has one) with a hand-set list and the pool's forecast stubbed.
local headless = require("Game.harness.headless")
local fury = require("Forever.helpers.fury_gate")
local mw = require("Forever.helpers.mage_world")

local COSTLY, CHEAP = "bloodthirst", "sunder_armor" -- 30 and 15 rage, both on the GCD

-- Boots `C`, loads `lists` (one list, or all of them by name), runs `before(H, now)` and one cycle; returns the slots.
local function walk(C, lists, before)
    local H = headless.new({ character = C.character(), pack = C.PACK })
    assert.are.same({}, H.loadErrors)
    H.ctl.inRange.target, H.ctl.level.target = true, 60
    H.Fire("PLAYER_TARGET_CHANGED")
    local t = H.ctl.now + 0.2
    assert(headless.cycle(H, t))
    H.Hekili.DB.profile.packs[C.PACK].lists = lists.default and lists or { default = lists }
    H.Hekili:LoadScripts()
    H.Hekili:UpdateDisplayVisibility() -- the lists and entries that are on
    assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
    before(H, t + 0.2)
    assert(headless.cycle(H, t + 0.2))
    assert.are.same({}, H.errors)
    return H.Hekili.Engine.Output.Primary.recs, H
end

-- The Fury Warrior with every cost of 30 rage or more `wait` s away (from `H.now` on), a smaller one met
local function rage(lists, wait, before)
    return walk(fury.content(60), lists, function(H, now)
        local S = H.Hekili.State
        rawset(S, "TimeToResource", function(_, _, amount)
            return amount < 30 and 0 or math.max(0, now + wait - S.query_time)
        end)
        if before then
            before(H, now)
        end
    end)
end

local function line(action, more)
    local e = { enabled = true, action = action }
    for k, v in pairs(more or {}) do
        e[k] = v
    end
    return e
end

local function shown(slot, action, wait)
    assert.are.equal(action, slot.actionName)
    assert.is_true(math.abs(slot.time - wait) < 0.015, action .. " at " .. slot.time)
end

local function onCooldown(key, left, duration)
    return function(H, now)
        local id = H.ns.VirtualState.KnownID(H.Hekili.Class.abilities[key].id)
        H.ctl.cooldown[id] =
            { isActive = true, isOnGCD = false, startTime = now + left - duration, duration = duration }
        H.Fire("SPELL_UPDATE_COOLDOWN")
    end
end

describe("a pick that only waits for its cost, due within 0.2 s", function()
    for _, wait in ipairs({ 0.06, 0.15, 0.19 }) do
        it("does not hide the ready entry below it, " .. wait .. " s from its cost", function()
            local recs = rage({ line(COSTLY), line(CHEAP) }, wait)
            shown(recs[1], CHEAP, 0)
        end)
    end

    it("stays first, at its real wait, when nothing below is ready sooner", function()
        local recs = rage({ line(COSTLY), line(CHEAP) }, 0.15, onCooldown(CHEAP, 0.3, 6))
        shown(recs[1], COSTLY, 0.15)
    end)

    it("stays first over an entry below it that comes ready less than 0.05 s sooner", function()
        local recs = rage({ line(COSTLY), line(CHEAP) }, 0.15, onCooldown(CHEAP, 0.12, 6))
        shown(recs[1], COSTLY, 0.15)
    end)

    it("does not hide a ready entry in a list called below it", function()
        local recs = rage({
            default = { line(COSTLY), line("call_action_list", { list_name = "low" }) },
            low = { line(CHEAP) },
        }, 0.15)
        shown(recs[1], CHEAP, 0)
    end)

    it("does not hide the ready entry below when it was picked inside a called list", function()
        local recs = rage({
            default = { line("call_action_list", { list_name = "high" }), line(CHEAP) },
            high = { line(COSTLY) },
        }, 0.15)
        shown(recs[1], CHEAP, 0)
    end)

    it("lets a variable below it reach the entries below", function()
        local recs = rage({
            line(COSTLY),
            line("variable", { var_name = "go", value = "1" }),
            line(CHEAP, { criteria = "variable.go>0" }),
        }, 0.15)
        shown(recs[1], CHEAP, 0)
    end)

    it("stays first when a pool_resource line below it holds the entries below", function()
        local recs = rage({ line(COSTLY), line("pool_resource"), line(CHEAP) }, 0.15)
        shown(recs[1], COSTLY, 0.15)
    end)

    it("lets a pool_resource,for_next=1 line below it pass on an entry whose cost is met", function()
        local recs = rage({ line(COSTLY), line("pool_resource", { for_next = 1 }), line(CHEAP) }, 0.15)
        shown(recs[1], CHEAP, 0)
    end)

    it("waits as long as a wait line below it says", function()
        local recs = rage({ line(COSTLY), line("wait", { sec = "0.5" }), line(CHEAP) }, 0.15)
        shown(recs[1], COSTLY, 0.5)
    end)

    -- behind an icon on the GCD every wait starts at the GCD's end, far past 0.2 s: only an off-GCD icon leaves the case
    it("is judged the same way for the icon after an off-GCD one", function()
        local recs = rage({ line("bloodrage"), line(COSTLY), line(CHEAP) }, 0.15)
        shown(recs[1], "bloodrage", 0)
        shown(recs[2], CHEAP, 0)
    end)
end)

describe("a pick due within 0.2 s for another reason ends the walk", function()
    it("its cooldown", function()
        local recs = rage({ line(COSTLY), line(CHEAP) }, 0, onCooldown(COSTLY, 0.15, 6))
        shown(recs[1], COSTLY, 0.15)
    end)

    it("its own ready rule, met later than its cost", function()
        local recs = rage({ line(COSTLY), line(CHEAP) }, 0.1, function(H)
            rawset(H.Hekili.Class.abilities[COSTLY], "timeToReady", 0.15)
        end)
        shown(recs[1], COSTLY, 0.15)
    end)

    it("its condition, met later than its cost", function()
        local cd = onCooldown("whirlwind", 0.15, 10)
        local recs = rage({ line(COSTLY, { criteria = "cooldown.whirlwind.remains<=0" }), line(CHEAP) }, 0.1, cd)
        shown(recs[1], COSTLY, 0.15)
    end)
end)

-- Mana: the belief's floor `short` of the pick's cost at 38 a second, the estimate at the floor. Inside 0.2 s the
-- near-cost hold (State.lua TimeToReady, nearCost) is always on: the estimate reaches the cost no later than the floor.
describe("with the near-cost hold (a regenerating pool)", function()
    local function mana(lists, short, gcdLeft)
        return walk(mw.Fire, lists, function(H)
            local lo = H.Hekili.State.action.fireball.cost - short
            local VS = H.ns.VirtualState
            VS.Power = function()
                return { est = lo, lo = lo, hi = lo, top = lo, conf = 1 }
            end
            VS.Regen = function()
                return { est = 38, lo = 38, hi = 38, conf = 1 }
            end
            VS.GcdInfo = function(now)
                return now - (1.5 - gcdLeft), 1.5
            end
        end)
    end

    it("the pick keeps first place over a ready entry below: the hold wins", function()
        local recs = mana({ line("fireball"), line("scorch") }, 5, 0) -- 0.13 s
        assert.are.equal("fireball", recs[1].actionName)
        assert.is_true(recs[1].time > 0.1 and recs[1].time <= 0.2, recs[1].time)
    end)

    it("an off-GCD entry below, ready while the GCD still runs, is shown: the hold starts at the GCD's end", function()
        local recs = mana({ line("fireball"), line("combustion", { use_off_gcd = 1 }) }, 7, 0.12) -- 0.19 s
        shown(recs[1], "combustion", 0)
    end)
end)
