-- tests/Forever/mana_floor_spec.lua (MANA-FLOOR, ledger L2356): the belief's mana floor never stands over the mana
-- wowsims's own log holds, one case per cause traced at v1.3.5. The bar is 0.05 mana, as the reports'.
local headless = require("Game.harness.headless")
local ws = require("Forever.helpers.wowsims")
local loop = require("Game.harness.loop")
local replay = require("Game.harness.replay")

local MANA = 0
local EPS = 0.05

-- The replay of `spec` on world content `base`: every poll's log time, the floor less the truth.
local function run(spec, base, pack, class)
    local C = ws.logged(
        ws.content(base, {
            pack = pack,
            level = 60,
            talents = ws.header(spec).talents,
            learn = ws.learn(class),
            race = ws.race(spec),
            gear = ws.gear(spec),
        }),
        spec
    )
    local character = C.character
    C = setmetatable({
        character = function()
            local c = character()
            c.form = 0 -- the log's pre-pull casts Shadowform
            return c
        end,
    }, { __index = C })
    local L = loop.new(C)
    local R = replay.new(ws.log(spec), L.oracle, ws.replayOptions(C, spec))
    local polls = {}
    loop.replay(L, R, {
        on = function(r, st, t)
            if t > R.pull then
                local v = st[1].H.ns.VirtualState.Power(MANA, st[1].base + t)
                polls[#polls + 1] = { t - R.pull, v.lo - r.preTruth }
            end
        end,
    })
    return polls, R
end

-- The polls from log time `from` to `to` with the floor over the truth, as { time, by how much }.
local function over(polls, from, to)
    local out = {}
    for _, p in ipairs(polls) do
        if p[1] >= from and p[1] <= to and p[2] > EPS then
            out[#out + 1] = ("%.1f: %.3f"):format(p[1], p[2])
        end
    end
    return out
end

describe("the mana floor against wowsims's log #manafloor", function()
    it(
        "Shadow: the client's read before the pull is without Dark Inspiration, and the floor holds all fight",
        function()
            local polls, R =
                run("priest_shadow", require("Forever.helpers.priest_world").Shadow, "Shadow (wowsims.com)", "PRIEST")
            -- the character's own: mp5 12, Spirit 151 = 25.125 a second, half of it while casting (Meditation 3/3); with
            -- Dark Inspiration's 22 Spirit the log's casting ticks are 25.9375
            assert.is_true(math.abs(R.manaIdle - 37.125) < 1e-3, "outside the rule " .. R.manaIdle)
            assert.is_true(math.abs(R.manaCasting - 24.5625) < 1e-3, "casting " .. R.manaCasting)
            assert.are.same({}, over(polls, 0, 180))
            assert.is_true(#polls > 800, "the replay ran")
        end
    )
end)

-- In the game (no replay): the belief keeps the regen it read without Dark Inspiration, so the buff counts once.
describe("Dark Inspiration and the client's regen read #manafloor", function()
    it("a read under it, out of combat after a fight, stores nothing", function()
        local H = headless.new({ character = require("Forever.helpers.priest_world").Shadow.character() })
        local I = H.ns.VirtualStateInternal
        local function go(up, combat, dt)
            H.ctl.now = H.ctl.now + dt
            if combat ~= H.ctl.combat then
                H.ctl.combat = combat
                H.Fire(combat and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
            end
            H.ctl.auras.player.HELPFUL[1] = up
                    and { spellId = 1326168, expirationTime = H.ctl.now + 9, duration = 10, applications = 0 }
                or nil
            H.ctl.stats[5] = up and 173 or 151
            H.ctl.regen[0] = not combat and (up and { 39.875, 25.9375 } or { 37.125, 24.5625 }) or nil
            H.Fire("UNIT_AURA", "player", { isFullUpdate = true })
            assert(headless.cycle(H, H.ctl.now))
            H.ns.VirtualState.Drain(H.ctl.now)
            local r = I.res.slotOf[0]
            return { I.res.regE[r], I.res.spE[r] }
        end
        go(false, false, 1)
        assert.are.same({ 24.5625, 12.5625 }, go(false, false, 1))
        go(false, true, 1)
        go(true, true, 1)
        go(true, false, 1)
        assert.are.same({ 24.5625, 12.5625 }, go(true, false, 1)) -- the client answers 25.9375 and 13.9375 here
        assert.are.same({}, H.errors)
    end)
end)
