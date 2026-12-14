-- tests/Forever/loop_paladin_spec.lua (class-completion plan, "The per-pack gate"): stock Hekili headless as a level 60
-- Paladin in each pack (tests/Forever/helpers/paladin_world.lua) against the harness's world; the mob swings at us
-- (Protection's Holy Shield charges spent by its blocks). `make check` runs 3 fights a pack (#slow); `make test-paladin`
-- the 20 (#paladin). Each gate also asserts its flagged lines ran (review focus 5).
-- The 20-fight gates live one pack a file (loop_paladin_<pack>_spec.lua), so `make test-paladin` runs them in parallel.
local headless = require("Game.harness.headless")
local loop = require("Game.harness.loop")
local pack_gate = require("Forever.helpers.pack_gate")
local pw = require("Forever.helpers.paladin_world")
local world = require("Game.harness.world")
local entities = require("Game.harness.entities")
local replay = require("Game.harness.replay")
local ws = require("Forever.helpers.wowsims")

-- the contents (paladin_world.lua): each on its wowsims.com pack. Central fix 22 round 2 (presses resolve from the
-- current state, not Update's leftover prediction): Protection's seeds 1-3 0.977 -> 0.997, flicker 0.49 -> 0.50/min
local PACKS = { "Retribution", "Protection", "HolyShock", "RetributionSoF" }

describe("the Paladin loop worlds", function()
    for _, name in ipairs(PACKS) do
        it(name .. ": boots, and maps every ability the pack can recommend that the character knows", function()
            local C = pw[name]
            local H = headless.new({ character = C.character(), pack = C.PACK })
            assert.are.same({}, H.loadErrors)
            local unmapped = {}
            for _, list in pairs(H.Hekili.DB.profile.packs[C.PACK].lists) do
                for _, entry in ipairs(list) do
                    local a = entry.action and H.Hekili.Class.abilities[entry.action]
                    if a and a.id and H.ctl.known[a.id] and not pw.MAP[entry.action] then
                        unmapped[#unmapped + 1] = entry.action
                    end
                end
            end
            assert.are.same({}, unmapped)
            assert.is_false(pcall(C.resolve, "not_an_ability", H))
        end)
    end

    -- L2173 (WORLD-2): each world pays its a4bb3482df log's mana regen: outside the rule the not-casting rate (the Tag 2
    -- ticks x 10, the whole gain), inside it the casting rate (Tag 1); never the out-of-rule total plus the casting part
    local LOG = {
        Retribution = "paladin_retribution",
        Protection = "paladin_protection",
        HolyShock = "paladin_holy_shock",
        RetributionSoF = "paladin_retribution_sof",
    }
    for _, name in ipairs(PACKS) do
        it(name .. ": the world's mana regen is its log's, in and out of the rule", function()
            local idle, casting = replay.manaRegen(replay.parse(ws.log(LOG[name])).ev)
            local W = world.new(1)
            local us = W.add(
                entities.new({ guid = "Player-1", weapons = { { 10, 10, 2 } }, res = { [0] = { cur = 0, max = 6000 } } })
            )
            W.startRegen(us, {}, 0.1, nil, pw[name].WORLD.fsr)
            local got = { W.regenRate(us, 0, "idle"), W.regenRate(us, 0, "casting") }
            assert.is_true(math.abs(got[1] - idle) < 1e-6, name .. " idle " .. got[1] .. " vs the log's " .. idle)
            assert.is_true(
                math.abs(got[2] - casting) < 1e-6,
                name .. " casting " .. got[2] .. " vs the log's " .. casting
            )
        end)
    end
end)

-- SET-D2: the Assigned judgement choice (the harness sets the request's Crusader; the game's default is None)
describe("the Assigned judgement setting before the pull", function()
    -- the precombat queue's first three keys of pack `name` with assigned_judgement `v`
    local function first(name, v)
        local C = pw[name]
        local L = loop.new(C)
        local hk = L.us.Hekili
        local spec = hk.DB.profile.packs[C.PACK].spec
        local entry = assert(L.us.ns.SettingEntry(spec, "assigned_judgement"))
        assert(hk.Engine.SetSetting(rawget(hk.DB.profile.specs, spec), entry, L.us.ns.PackID(C.PACK), v))
        hk:SettingsChanged()
        local q
        loop.run(L, 1, {
            duration = 0,
            react = -1, -- watch, press nothing
            on = function(_, steps)
                q = q or (steps[1].q.name[1] and { steps[1].q.name[1], steps[1].q.name[2], steps[1].q.name[3] })
            end,
        }, { { H = L.us } })
        assert.are.same({}, L.us.errors)
        local set = {}
        for _, k in ipairs(q or {}) do
            set[k] = true
        end
        return set
    end

    for _, name in ipairs({ "Retribution", "HolyShock" }) do
        -- (the world's character knows no Seal of Light or Wisdom: their lines are the translator's, wowsims_apl_spec)
        it(name .. ": Crusader casts Seal of the Crusader before the pull; None opens with the damage seal", function()
            assert.is_true(first(name, "crusader").seal_of_the_crusader)
            for _, v in ipairs({ "none", "light", "wisdom" }) do
                assert.is_nil(first(name, v).seal_of_the_crusader, v)
            end
            local none = first(name, "none")
            assert.is_true(none.seal_of_command or none.seal_of_righteousness)
        end)
    end
end)

describe("the Paladin world's Judgement", function()
    it("returns Sanctified Judgement's mana at 3/3, as the class file believes (210 x 0.9 x 0.6)", function()
        local C = pw.Retribution
        local c = C.character()
        c.talents = { [1310735] = 1, [20101] = 5, [1311074] = 3 } -- Twist of Light, Benediction 5/5, Sanctified 3/3
        local H = headless.new({ character = c, pack = C.PACK })
        local seal = H.Hekili.Class.auras.seal_of_command.id
        local e, gained = { auras = { [seal] = { stacks = 1 } } }, {}
        local W = { t = 0, emit = function() end, hit = function() end }
        function W.gain(_, n)
            gained[#gained + 1] = n
        end
        C.resolve("judgement", H).effect(W, e)
        assert.are.equal(1, #gained)
        -- 60% of the seal's current cost, Benediction's cut taken (wowsims 09ff1b358c; was base x (2 - 0.9) x 0.6 = 138.6)
        assert.is_true(math.abs(gained[1] - 113.4) < 1e-6, tostring(gained[1]))
        c.talents[1311074] = 2 -- a chance below 3/3: the world, as the belief, returns nothing
        H = headless.new({ character = c, pack = C.PACK })
        gained = {}
        C.resolve("judgement", H).effect(W, e)
        assert.are.same({}, gained)
    end)
end)

describe("the oracle's regen", function()
    it("takes no measurement from the other world's last read to a fresh world's first", function()
        local rates = {}
        loop.tally(loop.new(pw.Protection), 2, {
            duration = 3,
            on = function(run, steps, t)
                if t > run.W.stopAt - 0.5 and run.us.power > 300 then
                    -- each world ends low: the next one's start, as it is, reads as 300 gained over the 30 s gap
                    run.W.emit({ kind = "gain", src = run.us, cost = 300 })
                end
                local st = steps[#steps]
                local VS = st.H.ns.VirtualState
                rates[#rates + 1] = VS.Regen(0, st.base + t, VS.NOT_CASTING).est
            end,
        })
        assert.is_true(#rates > 0)
        for _, r in ipairs(rates) do
            assert.is_true(math.abs(r - 16.5) < 1e-9, r) -- the world's rate
        end
    end)
end)

describe("the headless Paladin gates, 3 fights a pack #slow", function()
    for _, name in ipairs(PACKS) do
        it(
            name .. " solo, level 60, one mob, 3 fights of up to 3 minutes: the first icon against the oracle's",
            function()
                local r, line = pack_gate.solo(name, pw[name], 3, nil, "seeds 1-3")
                assert.is_true(r.focus > 0, "no flagged line ran: " .. line)
            end
        )
    end
end)

-- L898 / windows Phase 3 (design v6 10.3): the Retribution opener's "before the fight's first main-hand swing", as the
-- priority reads it (`window.before_first_swing.up`, the Paladin class's Lua window), agrees at every update with the
-- belief's term (`combat > 0 and lastSwing(1) < combat`), and closes at the first swing in every fight
describe("Retribution's before_first_swing", function()
    it("agrees with the belief's first-swing term at every update, and turns false in every fight", function()
        local L = loop.new(pw.Retribution)
        local S, VS, VSI = L.us.Hekili.State, L.us.ns.VirtualState, L.us.ns.VirtualStateInternal
        local ticks, early, ended, bad = 0, 0, {}, {}
        loop.tally(L, 3, {
            on = function(run, steps, t)
                if steps[1].H ~= L.us then
                    return
                end
                ticks = ticks + 1
                local belief = VSI.combatT > 0 and VS.LastSwing(1) < VSI.combatT
                local engine = S.window.before_first_swing.up
                if engine ~= belief and #bad < 5 then
                    bad[#bad + 1] = ("t %.2f engine %s belief %s"):format(t, tostring(engine), tostring(belief))
                end
                if engine then
                    early = early + 1
                elseif VSI.combatT > 0 then
                    ended[run] = true
                end
            end,
        })
        assert.are.same({}, bad)
        assert.is_true(early > 0, "never before the first swing in combat")
        local n = 0
        for _ in pairs(ended) do
            n = n + 1
        end
        assert.are.equal(3, n, "a fight whose first swing never landed")
    end)
end)
