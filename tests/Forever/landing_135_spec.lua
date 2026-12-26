-- tests/Forever/landing_135_spec.lua (LANDING-135, ledger L2365 (b) / L2521 (1)): RED ON PURPOSE, never merged red. A
-- Frostbolt's Winter's Chill lands with the bolt, and a Cone of Cold spends only what has landed. wowsims's own Frost log
-- (tests/Forever/wowsims/mage_frost.log) is the truth: its stack lines against the belief's at every poll, and the icon.
-- Red at e8d4bd2b0, three errors: the belief books the stack at the cast's end (13 polls one over); the Cone's
-- removeDebuff takes the flying bolt's stack too (519 of 900 polls one under, until the next Cone); the forecast's handler
-- books the bolt being cast at its cast's end (the icon turns to Cone of Cold through the whole cast before).
local ws = require("Forever.helpers.wowsims")
local W = require("Forever.helpers.mage_world")
local loop = require("Game.harness.loop")
local replay = require("Game.harness.replay")

local WINTERS_CHILL = 12579
-- the truth's stack lines stand 10 ms after their hit, and a poll sees the world at its own tick: a poll this near a
-- change says nothing
local EDGE = 0.03

local function run(spec, base)
    local o = {
        pack = "Frost (wowsims.com)",
        level = 60,
        talents = ws.header(spec).talents,
        learn = ws.learn("MAGE"),
        race = ws.race(spec),
        gear = ws.gear(spec),
    }
    local C = ws.logged(ws.content(base, o), spec)
    local inner = C.character
    C = setmetatable({
        character = function()
            local c = inner()
            c.spellHaste = 2 -- wowsims_mage_spec's `hasted`: the logs' 1.47 s GCD
            return c
        end,
    }, { __index = C })
    local L = loop.new(C)
    local R = replay.new(ws.log(spec), L.oracle, ws.replayOptions(C, spec))
    local steps = {}
    for t, n in ws.log(spec):gmatch("%[([%d.-]+)%] %[Target 1%] {SpellID: 12579} stacks: %d+ %-%-> (%d+)") do
        steps[#steps + 1] = { tonumber(t), tonumber(n) }
    end
    local function truth(t) -- the log's stacks at log time t; nil within EDGE of a change
        local n = 0
        for _, s in ipairs(steps) do
            if math.abs(s[1] - t) < EDGE then
                return nil
            elseif s[1] < t then
                n = s[2]
            end
        end
        return n
    end
    local S = { polls = 0, over = {}, under = {}, cone = {} }
    local m = loop.replay(L, R, {
        on = function(_, st, t)
            local at = t - R.pull
            local n = at > 0 and truth(at)
            if not n then
                return
            end
            local rec, have = st[1].H.ns.VirtualState.Aura("target", WINTERS_CHILL, st[1].base + t)
            local b = rec and have or 0
            S.polls = S.polls + 1
            local list = b > n and S.over or b < n and S.under
            if list then
                list[#list + 1] = ("%.2f: %d for %d"):format(at, b, n)
            end
            if st[1].q.name[1] == "cone_of_cold" then
                S.cone[#S.cone + 1] = at
            end
        end,
    })
    return S, m
end

describe("Winter's Chill lands with the Frostbolt #red #landing135 #mage", function()
    for _, p in ipairs({ { "mage_frost", W.Frost }, { "mage_frost_med", W.FrostMed } }) do
        describe(p[1], function()
            local S, m
            setup(function()
                S, m = run(p[1], p[2])
            end)

            it("the belief never stands over the log's stacks (no stack while the bolt flies)", function()
                assert.is_true(S.polls > 800, "the replay ran")
                assert.are.same({}, S.over)
            end)

            it("the belief never stands under them (a Cone of Cold leaves the flying bolt's stack)", function()
                assert.are.equal(
                    0,
                    #S.under,
                    ("%d of %d polls, first %s"):format(#S.under, S.polls, tostring(S.under[1]))
                )
            end)

            it("no Cone of Cold for a Frostbolt, or the reverse, at any on-GCD cast", function()
                assert.is_nil(m.dec.conf["frostbolt -> cone_of_cold"])
                assert.is_nil(m.dec.conf["cone_of_cold -> frostbolt"])
            end)

            it("nor in the forecast between them", function()
                assert.is_nil(m.conf["frostbolt -> cone_of_cold"])
                assert.is_nil(m.conf["cone_of_cold -> frostbolt"])
            end)
        end)
    end
end)
