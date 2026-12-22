-- tests/Forever/loop_warrior_spec.lua (headless loop design §5, §7, §9): stock Hekili headless as a level 60 Arms
-- Warrior (tests/Forever/helpers/warrior_world.lua) against the harness's world.
local ab = require("Game.harness.ab")
local headless = require("Game.harness.headless")
local loop = require("Game.harness.loop")
local ww = require("Forever.helpers.warrior_world")
local gate = require("Forever.helpers.arms_gate")
local pg = require("Forever.helpers.protection_gate")

describe("headless Arms", function()
    it("boots the Arms character: two entries out of combat with a target, no error, no unlisted nil read", function()
        local H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        assert.are.equal(ww.SPEC, H.Hekili.State.spec.id)
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        assert.is_true(headless.cycle(H, H.ctl.now + 0.2))
        local out = H.Hekili.Engine.Output.Primary
        assert.is_true(out.count >= 2) -- Bloodrage and Battle Shout: no positions, so no Charge (pre_pull_move)
        local q = out.recs
        for i = 1, 2 do
            assert.is_table(H.Hekili.Class.abilities[q[i].actionName], tostring(q[i].actionName))
        end
        assert.are.same({}, H.errors)
        assert.are.same({}, headless.unexpected(H, "run"))
    end)
end)

describe("the Warrior world mapping", function()
    local H
    setup(function()
        H = headless.new({ character = ww.character(), pack = ww.PACK })
    end)

    it(
        "drops Reckless Swings' charges another world left at a pull; this world's own precombat charges stay",
        function()
            local old, new = {}, {}
            ww.charges, ww.chargesW = 2, old
            ww.WORLD.script(new)
            assert.are.equal(0, ww.charges)
            ww.charges, ww.chargesW = 4, new
            ww.WORLD.script(new)
            assert.are.equal(4, ww.charges)
            ww.charges, ww.chargesW = 0, nil
        end
    )

    it("ends the Reckless Swings aura when the last charge is spent", function()
        local emitted, id = {}, 1329555
        local e = { auras = { [id] = { stacks = 4 } } }
        local W = {
            t = 1,
            at = function(_, f)
                f()
            end,
            emit = function(ev)
                emitted[#emitted + 1] = ev
            end,
        }
        ww.charges, ww.chargesW, ww.chargesE, ww.chargesX = 1, W, e, { aura = { reckless_swings = { id = id } } }
        ww.Fury.gain(nil, 1, nil, "HIT", { talents = {} })
        assert.are.equal(0, ww.charges)
        assert.is_nil(e.auras[id])
        assert.are.equal(0, emitted[1].stacks)
        ww.charges, ww.chargesW, ww.chargesE, ww.chargesX = 0, nil, nil, nil
    end)

    it("maps every ability the Arms pack can recommend that the character knows; an unmapped key fails", function()
        local unmapped = {}
        for _, list in pairs(H.Hekili.DB.profile.packs[ww.PACK].lists) do
            for _, entry in ipairs(list) do
                local a = entry.action and H.Hekili.Class.abilities[entry.action]
                if a and a.id and H.ctl.known[a.id] and not ww.MAP[entry.action] then
                    unmapped[#unmapped + 1] = entry.action
                end
            end
        end
        assert.are.same({}, unmapped)
        local ok, err = pcall(ww.resolve, "not_an_ability", H)
        assert.is_false(ok)
        assert.is_truthy(tostring(err):find("unmapped key not_an_ability", 1, true))
    end)

    it("maps every ability of the three Warrior packs, known or not (but other races' racials)", function()
        local unmapped, packs = {}, {}
        for _, name in ipairs({ "Arms (wowsims.com)", "Fury (wowsims.com)", "Protection (wowsims.com)" }) do
            local pack = H.Hekili.DB.profile.packs[name]
            packs[#packs + 1] = pack ~= nil
            for _, list in pairs(pack and pack.lists or {}) do
                for _, entry in ipairs(list) do
                    local a = entry.action and H.Hekili.Class.abilities[entry.action]
                    -- a spell (internal handlers: id <= 0) the character's race allows (another race's: known = false)
                    if a and (a.id or 0) > 0 and a.known ~= false and not ww.MAP[entry.action] then
                        unmapped[#unmapped + 1] = name .. ":" .. entry.action
                    end
                end
            end
        end
        assert.are.same({ true, true, true }, packs)
        table.sort(unmapped)
        assert.are.same({}, unmapped)
    end)

    it("knows Recklessness and Slam; Slam resolves with the class file's cast time", function()
        local a = H.Hekili.Class.abilities
        assert.is_truthy(H.ctl.known[a.recklessness.id])
        assert.is_truthy(H.ctl.known[a.slam.id])
        assert.is_falsy(H.ctl.known[a.slam.copy[#a.slam.copy]]) -- Improved Slam's override: not this build
        local slam = ww.resolve("slam", H)
        assert.are.same({ a.slam.cast, a.slam.cooldown }, { slam.cast, slam.cooldown })
        assert.is_true(slam.cast > 0)
    end)

    it("keeps the rage the class file's swap_stance keeps on a stance swap", function()
        local s = H.Hekili.State
        s.rage.current, s.rage.lo, s.rage.actual = 100, 100, 100 -- the class file reads the floor (border batch 2)
        s.swap_stance("berserker_stance") -- the booted class file, on the character's talents and spells
        local keep = s.rage.actual
        assert.are.equal(25, keep) -- Forever's Tactical Mastery passive 10, the talent's 3 ranks 5 each (wowsims/forever's curve)
        local W = { t = 0 }
        local e = { power = 100, form = 1 }
        function W.setForm(x, f)
            x.form = f
        end
        function W.gain(x, n)
            x.power = x.power + n
        end
        ww.resolve("berserker_stance", H).effect(W, e)
        assert.are.same({ keep, ww.FORM.berserker_stance }, { e.power, e.form })
    end)

    it(
        "resolves a press from the class file: cost, cooldown and GCD as the state has them; a strike on the next swing",
        function()
            local ms, hs = ww.resolve("mortal_strike", H), ww.resolve("heroic_strike", H)
            local a = H.Hekili.Class.abilities
            assert.are.same({ -- the rank the client casts, the highest known; every rank answers its cooldown
                H.ns.VirtualState.KnownID(a.mortal_strike.id),
                H.Hekili.State.action.mortal_strike.cost,
                a.mortal_strike.cooldown,
                false,
            }, { ms.spell, ms.cost, ms.cooldown, ms.offGcd })
            assert.are.equal(a.mortal_strike.id, ms.ids[1])
            assert.are.equal(ms.spell, ms.ids[#ms.ids])
            assert.are.same(
                { true, true, H.Hekili.State.action.heroic_strike.cost },
                { hs.onNextSwing, hs.offGcd, hs.cost }
            )
        end
    )

    it(
        "answers usability from the true world: Execute under 20% health, Overpower after a dodge, a stance's own",
        function()
            local answers, by = ww.usable(H), {}
            for _, u in ipairs(answers) do
                by[u[1]] = u[2]
            end
            local a = H.Hekili.Class.abilities
            local mob = { health = 100, healthMax = 100 }
            local W, e = { t = 10 }, { form = ww.FORM.battle_stance, target = mob, avoidAt = {} }
            assert.is_false(by[a.execute.id](W, e, 100))
            mob.health = 19
            assert.is_true(by[a.execute.id](W, e, 100))
            assert.is_false(by[a.execute.id](W, e, 5)) -- short of its cost
            assert.is_false(by[a.overpower.id](W, e, 100))
            e.avoidAt.DODGE = 8
            assert.is_true(by[a.overpower.id](W, e, 100))
            assert.is_false(by[a.whirlwind.id](W, e, 100)) -- Berserker Stance's
            e.form = ww.FORM.berserker_stance
            assert.is_true(by[a.whirlwind.id](W, e, 100))
        end
    )
end)

-- The Protection content adds its kit through ws.content (helpers/protection_gate.lua), so a press must resolve every
-- rank of an added ability (gap CI): the observer flags the cooldown on `ids`, and the sim asks the facade for the
-- ability's base rank, which the fake client answers ready when unflagged.
describe("the Protection world", function()
    it("resolves a kit addition's every rank, so Shield Slam is never pressed through its cooldown", function()
        local C = pg.content()
        local L = loop.new(C)
        local a = L.us.Hekili.Class.abilities.shield_slam
        assert.are.same({ a.id, unpack(a.copy) }, C.resolve("shield_slam", L.us).ids)
        local refused, wrapped = 0, {}
        loop.run(L, 1, {
            duration = 60,
            on = function(run)
                local W = run.W
                if not wrapped[W] then -- count the loop's own presses of our first icon, by key and reason
                    wrapped[W] = true
                    local press = W.press
                    W.press = function(e, key, p)
                        local ok, why = press(e, key, p)
                        if not ok and key == "shield_slam" and why == "cooldown" then
                            refused = refused + 1
                        end
                        return ok, why
                    end
                end
            end,
        }, { { H = L.us } })
        assert.are.equal(0, refused)
    end)

    it(
        "answers a kit addition's usability from the world: Revenge needs an avoid of a swing at us within 5 s",
        function()
            local C = pg.content()
            local L = loop.new(C)
            local by = {}
            for _, u in ipairs(C.usable(L.oracle)) do
                by[u[1]] = u[2]
            end
            local id = L.oracle.Hekili.Class.abilities.revenge.id
            local e = { guid = "Player-1", form = ww.FORM.defensive_stance }
            local W = { t = 10, truth = {} }
            assert.is_false((by[id](W, e, 100)))
            W.truth[1] = { t = 8, kind = "swing", dst = e, act = "BLOCK" }
            assert.is_true((by[id](W, e, 100)))
            assert.is_false((by[id](W, e, 1))) -- short of its cost
            -- the observer hands the answers a proxy of us (its own view of our form), never the entity itself
            assert.is_true((by[id](W, setmetatable({}, { __index = e }), 100)))
        end
    )

    it("presses Revenge through the client: the window reaches IsSpellUsable, the APL's Revenge line fires", function()
        local L = loop.new(pg.content())
        local presses = 0
        local run = loop.run(L, 1, { duration = 120 }, { { H = L.us } })
        for _, k in pairs(run.pressed) do
            if k == "revenge" then
                presses = presses + 1
            end
        end
        assert.is_true(presses > 0, "Revenge presses in 120 s at seed 1: " .. presses)
    end)
end)

describe("the headless Arms loop", function()
    local L
    setup(function()
        L = loop.new(ww)
    end)

    -- third: Spearing Strike, free since hotfix 115073 (wowsims 9043860dad), so no rage still affords it (ARMS-111)
    it("shows the precombat queue checkpoint C1 compares: no Battle Shout, a hostile target, no rage", function()
        local first
        loop.run(L, 1, {
            duration = 0,
            react = -1, -- watch, press nothing
            on = function(_, steps, t)
                if not first and steps[1].q.name[1] then
                    local q = steps[1].q
                    first = { t, q.name[1], q.name[2], q.name[3] or "none" }
                end
            end,
        }, { { H = L.us } })
        print(("\nC1 headless precombat queue at %.1f s: %s %s %s"):format(unpack(first)))
        assert.are.same({ "bloodrage", "battle_shout", "spearing_strike" }, { first[2], first[3], first[4] })
    end)

    it(
        "believes Sunder Armor's true stacks on the oracle across two forced presses (a read in the cast's frame)",
        function()
            local H = L.oracle
            local id = H.Hekili.Class.auras.sunder_armor.id
            local VS = H.ns.VirtualState
            local wrong, presses = {}, 0
            loop.run(L, 1, {
                duration = 12,
                react = -1, -- watch: only the forced presses below
                on = function(run, steps, t)
                    local us = run.us
                    local a = us.target and us.target.auras[id]
                    local truth = a and a.expires > t + 1e-6 and a.stacks or nil
                    local belief = select(2, VS.Aura("target", id, steps[1].base + t))
                    if truth ~= belief and presses > 0 then
                        wrong[#wrong + 1] = ("t=%.1f truth %s belief %s"):format(t, tostring(truth), tostring(belief))
                    end
                    if math.abs(t - 4) < 1e-6 or math.abs(t - 6) < 1e-6 then
                        us.power = math.max(us.power, 30)
                        assert.is_true(run.W.press(us, "sunder_armor", ww.resolve("sunder_armor", H)))
                        presses = presses + 1
                    end
                end,
            }, { { H = H, plain = true } })
            assert.are.equal(2, presses)
            assert.are.same({}, wrong)
        end
    )

    it(
        "believes Sunder Armor's true stacks on ours across seven presses: target auras raise in combat; 5 is the cap",
        function()
            local H = L.us
            local id = H.Hekili.Class.auras.sunder_armor.id
            local VS = H.ns.VirtualState
            local wrong, presses = {}, 0
            loop.run(L, 1, {
                duration = 20,
                react = -1, -- watch: only the forced presses below
                on = function(run, steps, t)
                    local us = run.us
                    local a = us.target and us.target.auras[id]
                    local truth = a and a.expires > t + 1e-6 and a.stacks or nil
                    local belief = select(2, VS.Aura("target", id, steps[1].base + t))
                    if truth ~= belief and presses > 0 then
                        wrong[#wrong + 1] = ("t=%.1f truth %s belief %s"):format(t, tostring(truth), tostring(belief))
                    end
                    -- 5, 7, ... 17 s: a press at 4 s meets seed 1's parry of a 1.0 s late swing, which the belief gives the
                    -- cast as its avoid (the attribution gap, central fix 18's report)
                    if t > 4 and t < 18 and math.abs((t - 1) / 2 - math.floor((t - 1) / 2 + 0.5)) < 1e-6 then
                        assert.is_false((pcall(H.api.C_UnitAuras.GetAuraDataByIndex, "target", 1, "HARMFUL")))
                        us.power = math.max(us.power, 30)
                        assert.is_true(run.W.press(us, "sunder_armor", ww.resolve("sunder_armor", H)))
                        presses = presses + 1
                    end
                end,
            }, { { H = H } })
            assert.are.equal(7, presses)
            assert.are.same({}, wrong)
        end
    )

    it("smoke: one 30 s fight, ours driving, the oracle shadowing and then driving (fast)", function()
        local a, b = loop.fight(L, 1, { duration = 30 })
        for _, r in ipairs({ a, b }) do
            assert.are.same({ 0, 0 }, { r.errors, r.raises })
            assert.are.same({}, r.misses)
            assert.is_true(r.presses >= 5 and r.damage > 0, r.presses .. " presses, " .. r.damage .. " damage")
            assert.are.same({}, r.selfCheck) -- the oracle's belief is the truth at every tick
        end
        assert.are.same({}, L.us.loadErrors)
    end)
end)

-- lane SET-D2 (translator rule 27): the Sunder Armor choice and Overpower Weaving, set as a player sets them
describe("the Sunder Armor and Overpower Weaving settings", function()
    -- 60 s fights (seeds 1 to `seeds`, default 1) of `content` with `values` set on its priority: presses by key over
    -- them, and the Sunder Armor tally { full (fights it reached 5 stacks), lapses (it ran out after that), onFull
    -- (Sunders pressed on the full stack), missed (lapses whose refresh window opened due and affordable, yet no Sunder
    -- was pressed on the full stack before it ran out) }. The refresh is due as the pack's Maintain line (wowsims's
    -- condition) reads it: 5 stacks, 10 s or less left, Mortal Strike's cooldown at least its GCD; affordable: the
    -- world's rage at least the Sunder's cost at that first due tick
    local function fight(content, values, seeds)
        local L = loop.new(content)
        local hk = L.us.Hekili
        local pack = hk.DB.profile.packs[content.PACK]
        local sp = rawget(hk.DB.profile.specs, pack.spec)
        for k, v in pairs(values) do
            local entry = assert(L.us.ns.SettingEntry(pack.spec, k), "no setting " .. k)
            assert(hk.Engine.SetSetting(sp, entry, L.us.ns.PackID(content.PACK), v))
        end
        hk:SettingsChanged()
        local id, by = hk.Class.auras.sunder_armor.id, {}
        local cost, msGcd = ww.resolve("sunder_armor", L.us).cost, ww.resolve("mortal_strike", L.us).gcd
        local s = { full = 0, lapses = 0, onFull = 0, missed = 0 }
        for seed = 1, seeds or 1 do
            local full, lastN, lastExp, pressed, due, onFull = false, 0, 0, 0, nil, false
            local run = loop.run(L, seed, {
                duration = 60,
                on = function(r, _, t)
                    local a = r.us.target and r.us.target.auras[id]
                    local n = a and a.expires > t + 1e-6 and a.stacks or 0
                    local exp = n > 0 and a.expires or 0
                    if exp > lastExp + 1e-6 then -- applied or refreshed: a new refresh window
                        due, onFull = nil, false
                    end
                    local p = r.pressedBy.sunder_armor or 0
                    -- shortcut: a refresh press seen in the tick that extends the expiry opens the new window with onFull
                    -- set, so a later lapse of that window cannot count as missed; unreachable in a 60 s fight (30 s
                    -- debuff), split the press from the window it opened if the fights run longer
                    if p > pressed and lastN >= 5 and n >= 5 then -- not a re-stack at the instant it ran out
                        onFull, s.onFull = true, s.onFull + 1
                    end
                    local cd = (r.us.cdUntil.mortal_strike or 0) - t
                    if due == nil and n >= 5 and exp - t <= 10 and cd >= msGcd then
                        due = r.us.power >= cost
                    end
                    if full and lastN >= 5 and n < 5 then
                        s.lapses = s.lapses + 1
                        s.missed = s.missed + ((due and not onFull) and 1 or 0)
                    end
                    full = full or n >= 5
                    lastN, lastExp, pressed = n, exp, p
                end,
            }, { { H = L.us } })
            s.full = s.full + (full and 1 or 0)
            for k, v in pairs(run.pressedBy) do
                by[k] = (by[k] or 0) + v
            end
        end
        assert.are.same({}, L.us.errors)
        return by, s
    end

    -- Maintain follows wowsims's refresh condition, which holds only while Mortal Strike is on cooldown: in the Anger
    -- Management world (0e0615890, L2232) seed 1 is rage-starved from 36.6 s on (Mortal Strike ready but short of its
    -- 30 rage), so the refresh never comes due and Sunder lapses at 49.8 s, as wowsims would. So the test reads six
    -- fights and asserts what the condition implies: a refresh due with the rage for it gets a Sunder pressed on the
    -- full stack before it runs out. WAR-D (L2234) reading, seeds 1-6: 2 lapses (seed 1 starved; seed 6's refresh
    -- dodged at 50.2 s: pressed, so not missed), 7 full-stack presses, 0 missed (default, shipped and bands alike);
    -- with the Maintain refresh line taken out of the pack: 6 lapses, 0 full-stack presses, 3 missed (seeds 2, 3, 6).
    -- shortcut: `due` is the window's first due tick only, so a window that opens short of rage and turns affordable
    -- later (seed 4: due at 2.4 rage, refreshed at 46.4 s) is outside the check; upgrade if such a lapse is ever missed
    it("Arms: None never Sunders; Help stacks it to 5; Maintain also refreshes it when due and affordable", function()
        local none = fight(ww, { sunder_armor = "none" })
        local help, h = fight(ww, {})
        local keep, k = fight(ww, { sunder_armor = "maintain" }, 6)
        assert.is_nil(none.sunder_armor)
        assert.is_true((help.sunder_armor or 0) >= 5 and (keep.sunder_armor or 0) >= 5)
        assert.are.same({ 1, 1, 0 }, { h.full, h.lapses, h.onFull }) -- Help never refreshes: it ran out once
        assert.are.equal(6, k.full)
        assert.is_true(k.onFull > 0, "maintain: never refreshed")
        assert.are.equal(0, k.missed)
    end)

    -- Three fights, not one (L2320): under the queue-window term seed 1 presses no Overpower (base 3). Its four dodge
    -- windows all fall in a Sunder Armor re-stack, whose line sits above Overpower Weaving; ours and the oracle press
    -- Sunder at every GCD there. That wowsims does the same is inferred from its code, not a log row: a cast line is
    -- ready while CanCastOrQueue holds (sim/core/apl_actions_casting.go:32, sim/core/spell_queueing.go:134 at pin
    -- 4348258107), so the higher Sunder line, queueable within 0.4 s, wins. Base's three came from
    -- Battle Stance time after Spearing Strike / Rend swaps pressed up to 1.3 s early, which the term removes. Seeds
    -- 1-6: the weave sequence itself presses 8 both ways (fury-pack-120 report, round 3)
    it("Fury: Overpower Weaving off never weaves Overpower", function()
        local content = require("Forever.helpers.fury_gate").content(60)
        local on, off = fight(content, {}, 3), fight(content, { overpower_weaving = false }, 3)
        assert.is_true((on.overpower or 0) > 0, "on " .. tostring(on.overpower))
        assert.is_nil(off.overpower)
    end)
end)

-- The gates (headless loop design §5.2; the thresholds and their measured values: helpers/arms_gate.lua). `make check`
-- runs 6 fights (#slow) as two files of 3, run in parallel: seeds 1-3 here, 4-6 in loop_warrior_late_spec.lua. Each
-- fight seeds its own world (scenarios.world(o, seed)) and the boot carries nothing between fights, so a half on a fresh
-- boot plays the same fights as the old single 6-fight run.
describe("the headless Arms gates, fights 1-3 #slow", function()
    it("Arms solo, level 60, one mob, fights 1-3 of up to 3 minutes: the first icon against the oracle's", function()
        local r, line = gate.solo(3, nil, "seeds 1-3")
        assert.is_true(r.focus > 0, "no flagged line ran: " .. line) -- review focus 5
    end)
end)

-- `make test-loop` runs the full 20 (#loop), outside `make check` for its time: the outcome gates too.
describe("the headless Arms gates, 20 fights #loop #live", function()
    it("Arms solo, level 60, one mob, 20 fights of up to 3 minutes: the first icon against the oracle's", function()
        local r, line = gate.solo(20) -- the bars: recorded in a provider arm (providers spec §4.1)
        ab.check(r.never <= 0.08, "Arms", line)
        -- 0.969 (was 0.975): harness corrected to the measured swing timing (2026-10-22); 0.979 -> 0.949 with W1 (the
        -- world's two-hand white crit doubling the swing's rage, owner ruling 2026-11-02; 0.950 with the kit's old crit
        -- rule, so the world's richer rage, not the belief's rule, moves it)
        ab.check(r.dps >= 0.944, "Arms", line) -- the old 0.005 margin
        ab.check(r.idleA <= r.idleB + 0.03, "Arms", line)
        for key, up in pairs(r.upB) do
            if not gate.REPORTED[key] then
                ab.check((r.upA[key] or 0) >= up - 0.03, "Arms", key .. ": " .. line)
            end
        end
        assert.is_true(r.focus > 0, "no flagged line ran: " .. line)
    end)
end)
