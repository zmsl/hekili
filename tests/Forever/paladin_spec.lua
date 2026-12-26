-- tests/Forever/paladin_spec.lua: the Forever Paladin class file's registrations against the Forever DB2 (build
-- 1.60.1.70338, wowdb), loaded headless through the recording stand-in (helpers/load_druid.lua with Paladin.lua), its
-- handlers and `now` lines (the seal twist, Judgement and Swift Judgement, Holy Shield's charges), the focus lines, and
-- the class through the real engine (headless.lua): every `now` in VirtualState's context, Holy Shield's charges spent
-- by blocks on us. What Hekili does with the rest is verified in game (the checkpoint list, docs/dev/layout.md).
local ld = require("Forever.helpers.load_druid")
local alloc = require("Game.State.helpers.alloc")
local headless = require("Game.harness.headless")
local replay = require("Game.harness.replay")
local ws = require("Forever.helpers.wowsims")

local FILE = "src/Hekili_Paladin/Paladin.lua"

-- key = { spell IDs in rank order, the top rank's mana cost (a fraction: of the maximum) with every talent at rank 0,
-- cooldown, gcd }, from the DB2 (`wowdb spell <name>`): the cooldown is the larger of RecoveryTime and
-- CategoryRecoveryTime; gcd "spell" for 1.5 s, "totem" for 1.0 s, "off" for 0.
local KIT = {
    seal_of_command = { { 20375, 20915, 20918, 20919, 20920 }, 210, 0, "spell" },
    seal_of_righteousness = {
        { 20154, 21084, 20287, 20288, 20289, 20290, 20291, 20292, 20293 },
        200,
        0,
        "spell",
    },
    seal_of_the_crusader = { { 21082, 20162, 20305, 20306, 20307, 20308 }, 160, 0, "spell" },
    seal_of_fury = { { 1311649, 1311656, 20163, 20419, 20421, 20422, 20423 }, 200, 0, "spell" },
    judgement = { { 20271 }, 0.06, 10, "off" },
    swift_judgement = { { 1310994 }, 0, 60, "off" },
    hammer_of_wrath = { { 24275, 24274, 24239 }, 425, 6, "totem" },
    holy_strike = { { 679, 678, 1866, 680, 2495, 5569, 10332, 10333 }, 20, 10, "spell" },
    consecration = { { 26573, 20116, 20922, 20923, 20924 }, 565, 8, "spell" },
    exorcism = {
        { 879, 5614, 5615, 10312, 10313, 10314, 415068, 415069, 415070, 415071, 415072, 415073 },
        345,
        15,
        "spell",
    },
    holy_shock = { { 1311606, 20473, 20929, 20930 }, 325, 10, "spell" },
    divine_favor = { { 20216 }, 0.04, 120, "off" },
    holy_shield = { { 20925, 20927, 20928, 1239570 }, 240, 10, "spell" }, -- rank 4: the owner's in-game tooltip
    righteous_fury = { { 25780, 407627 }, 0.3, 0, "spell" },
    retribution_aura = { { 7294, 10298, 10299, 10300, 10301 }, 0, 0, "spell" },
    -- SET-D2: the Assigned aura choice's other auras
    devotion_aura = { { 465, 10290, 643, 10291, 1032, 10292, 10293 }, 0, 0, "spell" },
    concentration_aura = { { 19746 }, 0, 0, "spell" },
    fire_resistance_aura = { { 19891, 19899, 19900 }, 0, 0, "spell" },
    frost_resistance_aura = { { 19888, 19897, 19898 }, 0, 0, "spell" },
    shadow_resistance_aura = { { 19876, 19895, 19896 }, 0, 0, "spell" },
    -- the other three seals (audit B1; wowsims's data: Justice 13% of base mana, Light and Wisdom flat)
    seal_of_justice = { { 20164 }, 0.13, 0, "spell" },
    seal_of_light = { { 20165, 20347, 20348, 20349 }, 210, 0, "spell" },
    seal_of_wisdom = { { 20166, 20356, 20357 }, 200, 0, "spell" },
    templars_bulwark = { { 1311015 }, 110, 300, "off" }, -- audit B2 (wowsims: 110 mana, 300 s, an absorb for 8 s)
    -- Lane A (coverage): the pin's sim/paladin/spell_data_auto_gen.go ladders with spells_auto_gen.go's rows
    holy_light = { { 635, 639, 647, 1026, 1042, 3472, 10328, 10329, 25292 }, 660, 0, "spell" },
    flash_of_light = { { 19750, 19939, 19940, 19941, 19942, 19943 }, 140, 0, "spell" },
    lay_on_hands = { { 633, 2800, 10310 }, 0, 1200, "spell" },
    holy_wrath = { { 2812, 10318 }, 805, 60, "spell" },
    hammer_of_justice = { { 853, 5588, 5589, 10308 }, 100, 60, "spell" },
    cleanse = { { 4987 }, 0.08, 0, "spell" },
    purify = { { 1152 }, 0.08, 0, "spell" },
    blessing_of_freedom = { { 1044 }, 0.1, 20, "spell" },
    blessing_of_protection = { { 1022, 5599, 10278 }, 0.07, 300, "spell" },
    blessing_of_sacrifice = { { 6940, 20729 }, 100, 0, "spell" },
    divine_shield = { { 642, 1020 }, 110, 300, "spell" },
    divine_protection = { { 498, 5573 }, 35, 300, "spell" },
    repentance = { { 20066 }, 60, 60, "spell" },
    turn_undead = { { 2878, 5627, 10326, 1328374, 1328373, 1328372 }, 75, 30, "spell" }, -- the last three: Turn Evil's
    divine_intervention = { { 19752 }, 0, 3600, "spell" },
    lights_vigil = { { 1310911, 1311590, 1311595 }, 1340, 6, "spell" },
    oath_of_light = { { 1328548 }, 0.08, 0, "spell" },
    voice_of_truth = { { 1310897 }, 0, 180, "off" },
}

local function idsOf(a)
    local out = { a.id }
    for _, id in ipairs(type(a.copy) == "table" and a.copy or { a.copy }) do
        out[#out + 1] = id
    end
    return out
end

local function rank(n)
    return setmetatable({}, {
        __index = function()
            return { rank = n, enabled = n > 0 }
        end,
    })
end

-- `talent` with the ranks in `ranks` ({ key = rank }), every other talent at 0.
local function talents(ranks)
    return setmetatable({}, {
        __index = function(_, k)
            local n = ranks[k] or 0
            return { rank = n, enabled = n > 0 }
        end,
    })
end

-- `buff` with the keys in `up` up.
local function buffs(up)
    return setmetatable({}, {
        __index = function(_, k)
            return { up = up[k] == true, remains = up[k] and 10 or 0 }
        end,
    })
end

describe("Forever Paladin", function()
    local w

    before_each(function()
        w = ld.load(nil, FILE, "PALADIN")
    end)

    it("registers the kit with the DB2's ranks, top-rank costs, cooldowns and GCDs", function()
        local n = 0
        for key, a in pairs(w.abilities) do
            n = n + 1
            local want = assert(KIT[key], "unexpected ability " .. key)
            local ids = want[1]
            for _, id in ipairs(ids) do -- the top rank known: its cost
                w.game.known[id] = false
            end
            w.game.known[ids[#ids]] = true
            local e = ld.env(w)
            assert.are.same(ids, idsOf(a), key)
            assert.are.same(
                { want[2], want[3], want[4] },
                { ld.run(a.spend, e) or 0, ld.run(a.cooldown, e), a.gcd },
                key
            )
            assert.are.equal("function", type(a.known), key)
        end
        assert.are.equal(42, n) -- SET-D2: +5 auras (the Assigned aura choice)
        assert.are.equal("PALADIN", w.class)
        assert.is_nil(w.options)
    end)

    it("places every talent in a tree (Forever's)", function()
        local n = { [0] = 0, 0, 0, 0 }
        for _, t in pairs(w.talents) do
            n[t[1]] = n[t[1]] + 1
        end
        assert.are.same({ [0] = 0, 17, 17, 17 }, n) -- Forever's tree (trees/paladin.json)
    end)

    it("declares mana under the five-second rule", function()
        assert.are.same({ 0 }, w.order)
        local fsr, e = w.resources[0].meta.fsr, ld.env(w)
        local function seed(key)
            w.state.spec = { [key] = true } -- the pack's functions read state.spec (the file's `spec` is the class)
            return { ld.run(fsr.spirit, e), ld.run(fsr.mp5, e) }
        end
        -- the seed pays its build's log at the pin (L2173): spirit + mp5 the not-casting rate (Tag 2 ticks x 10), mp5
        -- the casting rate (Tag 1); the spirit slot is the difference, never the out-of-rule total
        local function pays(log, got)
            local idle, casting = replay.manaRegen(replay.parse(ws.log(log)).ev)
            assert.is_true(
                math.abs(got[1] + got[2] - idle) < 1e-6,
                log .. " idle " .. idle .. " seed " .. got[1] + got[2]
            )
            assert.is_true(math.abs(got[2] - casting) < 1e-6, log .. " casting " .. casting .. " seed " .. got[2])
        end
        pays("paladin_retribution", seed("retribution")) -- 30.13 outside = 18.13 spirit + 12.00 casting
        pays("paladin_retribution_sof", seed("retribution")) -- the same build
        pays("paladin_protection", seed("protection")) -- 16.50 outside, none while casting
        -- Holy Shock known (the Holy Shock build, its own gear): 30.13 outside = 12.69 + 17.44 casting (Reverence 2/2)
        w.game.known[1311606] = true
        pays("paladin_holy_shock", seed("retribution"))
        -- Protection knows Holy Shock too (its kit): it keeps its own seed
        assert.are.same({ 16.5, 0 }, seed("protection"))
        w.game.known[1311606] = nil
        -- the static share follows Reverence's rank (15/30%, wowsims's curve), never the spec
        local shares = {}
        for rank = 0, 2 do
            e.talent.reverence = { rank = rank }
            shares[#shares + 1] = ld.run(fsr.share, e)
        end
        assert.are.same({ 0, 0.15, 0.3 }, shares)
    end)

    it(
        "puts one seal up at a time; Unsealed Wrath's Echoes come from hits, not the seal swap (hotfix 113554)",
        function()
            for _, field in ipairs({ "now", "handler" }) do
                local e = ld.env(w)
                e.buff = buffs({ seal_of_command = true, echo_of_righteousness = true })
                e.talent = rank(1)
                ld.run(w.abilities.seal_of_righteousness[field], e)
                -- the old seal goes; no Echo made or spent by the cast (the aura read holds them)
                assert.are.same({ { "seal_of_command" }, { "seal_of_righteousness" } }, { e.removed, e.applied }, field)
                e = ld.env(w)
                e.buff = buffs({ seal_of_command = true })
                ld.run(w.abilities.seal_of_fury[field], e)
                assert.are.same({ { "seal_of_command" }, { "seal_of_fury" } }, { e.removed, e.applied }, field)
            end
            assert.is_nil(w.abilities.seal_of_command.ladder) -- mana is a seal's only requirement: its answers are rungs
            for _, key in ipairs({ "echo_of_command", "echo_of_righteousness", "echo_of_fury" }) do
                assert.are.same({ 15, 3 }, { w.auras[key].duration, w.auras[key].max_stack }, key) -- DB2 rows (hotfix)
            end
            local e = ld.env(w)
            e.talent = talents({ twist_of_light = 1 })
            w.game.known[20920] = true
            assert.are.equal(210, ld.run(w.abilities.seal_of_command.spend, e)) -- Unsealed Wrath: no cost cut
        end
    )

    it(
        "judges only under a seal and leaves the seal up; Swift Judgement is a second Judgement (hotfix 113554)",
        function()
            local j = w.abilities.judgement
            local e = ld.env(w)
            e.seal_up = false
            assert.is_false((ld.run(j.usable, e)))
            e.seal_up = true
            assert.is_true((ld.run(j.usable, e)))
            assert.is_false(j.ladder)
            assert.is_nil(w.auras.swift_judgement) -- no charge: its own 60 s cooldown, no reset (wowsims swift_judgement.go)
            local sj = w.abilities.swift_judgement
            e = ld.env(w)
            e.seal_up = false
            assert.is_false((ld.run(sj.usable, e)))
            e.seal_up = true
            assert.is_true((ld.run(sj.usable, e)))
            for _, a in ipairs({ j, sj }) do
                for _, field in ipairs({ "now", "handler" }) do
                    local cds = {}
                    e = ld.env(w)
                    e.setCooldown = function(k, v)
                        cds[#cds + 1] = { k, v }
                    end
                    ld.run(a[field], e)
                    assert.are.same({ {}, {}, {} }, { e.removed, e.applied, cds }, field)
                end
            end
            local exp = w.exprs.seal_up
            e = ld.env(w)
            assert.is_false(ld.run(exp, e))
            e.buff = buffs({ seal_of_fury = true })
            assert.is_true(ld.run(exp, e))
        end
    )

    it(
        "shortens Judgement's cooldown 1 s a rank of Improved Judgement (Forever DB2 25956: misc 11, -1000 ms)",
        function()
            local j = w.abilities.judgement
            local e = ld.env(w)
            assert.are.equal(10, ld.run(j.cooldown, e))
            e.talent = rank(2)
            assert.are.equal(8, ld.run(j.cooldown, e)) -- wowsims's log of the 2/2 build: Judgements 8 s apart
        end
    )

    -- Purifying Power (429144; the pin's curves {-10, -20} % on Cleanse's and Purify's cost, {-17, -33} % on Exorcism's and Holy
    -- Wrath's cooldown), Sacred Duty (1224697, flat -30/-60 s on Divine Shield, Divine Protection and Templar's Bulwark),
    -- Guardian's Favor (20174, -60/-120 s on Blessing of Protection), Improved Hammer of Justice (20487, -5/-10/-15 s),
    -- Turn Evil (1328370, Turn Undead -0.5/-1 s cast, -5/-10 s cooldown).
    it("applies the talents' cooldown and cast cuts to the abilities the audit found unregistered", function()
        local e = ld.env(w)
        local function cd(key, t, r)
            e.talent = talents({ [t] = r })
            return math.floor(ld.run(w.abilities[key].cooldown, e) * 1000 + 0.5) / 1000
        end
        assert.are.same({ 15, 12.45, 10.05 }, {
            cd("exorcism", "purifying_power", 0),
            cd("exorcism", "purifying_power", 1),
            cd("exorcism", "purifying_power", 2),
        })
        assert.are.same({ 60, 49.8, 40.2 }, {
            cd("holy_wrath", "purifying_power", 0),
            cd("holy_wrath", "purifying_power", 1),
            cd("holy_wrath", "purifying_power", 2),
        })
        for _, key in ipairs({ "divine_shield", "divine_protection" }) do
            assert.are.same(
                { 300, 270, 240 },
                { cd(key, "sacred_duty", 0), cd(key, "sacred_duty", 1), cd(key, "sacred_duty", 2) },
                key
            )
        end
        assert.are.same({ 300, 240, 180 }, {
            cd("blessing_of_protection", "guardians_favor", 0),
            cd("blessing_of_protection", "guardians_favor", 1),
            cd("blessing_of_protection", "guardians_favor", 2),
        })
        assert.are.same({ 60, 55, 50, 45 }, {
            cd("hammer_of_justice", "improved_hammer_of_justice", 0),
            cd("hammer_of_justice", "improved_hammer_of_justice", 1),
            cd("hammer_of_justice", "improved_hammer_of_justice", 2),
            cd("hammer_of_justice", "improved_hammer_of_justice", 3),
        })
        assert.are.same(
            { 30, 25, 20 },
            { cd("turn_undead", "turn_evil", 0), cd("turn_undead", "turn_evil", 1), cd("turn_undead", "turn_evil", 2) }
        )
        e.talent = talents({ turn_evil = 2 })
        assert.are.equal(0.5, ld.run(w.abilities.turn_undead.cast, e))
        e.talent = talents({})
        assert.are.equal(1.5, ld.run(w.abilities.turn_undead.cast, e))
    end)

    it(
        "prices Cleanse and Purify under Purifying Power and Benediction; Templar's Bulwark under Benediction",
        function()
            w.game.known[4987], w.game.known[1152], w.game.known[1311015] = true, true, true
            local e = ld.env(w)
            local function price(key, ranks)
                e.talent = talents(ranks)
                return math.floor(ld.run(w.abilities[key].spend, e) * 100000 + 0.5) / 100000
            end
            for _, key in ipairs({ "cleanse", "purify" }) do
                -- the fraction as declared; the cost modifiers cut the rounded whole (percent_cost_order_spec.lua)
                assert.are.same({ 0.08, 0.08, 0.08, 0.08 }, {
                    price(key, {}),
                    price(key, { purifying_power = 1 }),
                    price(key, { purifying_power = 2 }),
                    price(key, { purifying_power = 2, benediction = 5 }),
                }, key)
            end
            assert.are.same(
                { 110, 99 },
                { price("templars_bulwark", {}), price("templars_bulwark", { benediction = 5 }) }
            )
        end
    )

    -- Sanctified Judgement (1311074): a 33/66/100% chance to return 20/40/60% of the seal's base cost. Owner 2026-11-18
    -- (L1397, L1851): a random resource proc is never an expected gain, so the refund only at 3/3 (certain), in the sim's
    -- `handler` and the belief's `now` alike; at 1-2 the `now` declares `mayGain` (the refund it may give), the
    -- `handler` nothing.
    it("refunds Sanctified Judgement's mana only at 3/3; ranks 1-2 only may gain it", function()
        w.game.known[20920] = true
        for _, field in ipairs({ "now", "handler" }) do
            for r, want in ipairs({ 0, 0, 210 * 0.6 }) do
                local e = ld.env(w)
                e.may = {}
                if field == "now" then -- the belief's verb (Families/Now.lua); the sim's state has none
                    function e.mayGain(n, resource)
                        table.insert(e.may, { n, resource })
                    end
                end
                e.talent = talents({ sanctified_judgement = r })
                e.buff = buffs({ seal_of_command = true })
                ld.run(w.abilities.judgement[field], e)
                local got = e.gained[1] and e.gained[1][1] or 0
                assert.is_true(math.abs(got - want) < 1e-9, field .. r .. " " .. tostring(got))
                if field == "now" and r < 3 then
                    assert.are.equal(1, #e.may, field .. r)
                    assert.is_true(math.abs(e.may[1][1] - 210 * 0.2 * r) < 1e-9, field .. r .. " may")
                    assert.are.equal("mana", e.may[1][2], field .. r)
                else
                    assert.are.equal(0, #e.may, field .. r)
                end
            end
        end
    end)

    it("registers the heals, the utility spells and the Forbearance ones with the pin's costs", function()
        -- Holy Light and Flash of Light spend Divine Favor, as Holy Shock does
        for _, key in ipairs({ "holy_light", "flash_of_light" }) do
            for _, field in ipairs({ "now", "handler" }) do
                local e = ld.env(w)
                ld.run(w.abilities[key][field], e)
                assert.are.same({ "divine_favor" }, e.removed, key .. field)
            end
        end
        assert.are.equal(2.5, ld.run(w.abilities.holy_light.cast, ld.env(w)))
        assert.are.equal(1.5, ld.run(w.abilities.flash_of_light.cast, ld.env(w)))
        assert.are.equal(2, ld.run(w.abilities.holy_wrath.cast, ld.env(w)))
        -- Lay on Hands drains the mana left (wowsims lay_on_hands.go)
        for _, field in ipairs({ "now", "handler" }) do
            local e = ld.env(w)
            ld.run(w.abilities.lay_on_hands[field], e)
            assert.are.same({ { 1000, "mana" } }, e.spent, field)
        end
        -- Divine Shield, Divine Protection and Blessing of Protection bring Forbearance (60 s less Sacred Duty's 5 s a rank)
        -- and refuse under it
        for _, key in ipairs({ "divine_shield", "divine_protection", "blessing_of_protection" }) do
            for _, field in ipairs({ "now", "handler" }) do
                local e = ld.env(w)
                e.talent = talents({ sacred_duty = 2 })
                ld.run(w.abilities[key][field], e)
                assert.is_true(e.durations.forbearance == 50, key .. field)
            end
            assert.is_true(ld.run(w.abilities[key].usable, ld.env(w)))
            local e = ld.env(w)
            e.buff = buffs({ forbearance = true })
            assert.is_false((ld.run(w.abilities[key].usable, e)))
        end
        local e = ld.env(w)
        ld.run(w.abilities.divine_shield.handler, e)
        assert.is_true(e.durations.divine_shield == 12 or e.durations.divine_shield == 10)
    end)

    -- Divine Shield and Divine Protection share Category 37 (pin: 642/1020/498/5573, CategoryCooldownMs 300000), cut by
    -- Sacred Duty's 30 s a rank: one press starts the other's cooldown.
    it("puts Divine Shield and Divine Protection on one category cooldown (shortened by Sacred Duty)", function()
        for me, other in pairs({ divine_shield = "divine_protection", divine_protection = "divine_shield" }) do
            for _, field in ipairs({ "now", "handler" }) do
                for rank = 0, 2 do
                    local e = ld.env(w)
                    e.talent = talents({ sacred_duty = rank })
                    ld.run(w.abilities[me][field], e)
                    local got = {}
                    for _, c in ipairs(e.cooldowns) do
                        got[c[1]] = c[2]
                    end
                    assert.are.equal(300 - 30 * rank, got[other], me .. " " .. field .. " rank " .. rank)
                    assert.is_nil(got[me], me .. " " .. field)
                end
            end
        end
    end)

    -- The auras the Cooldown Manager links (cdm/paladin.lua), under their own spell IDs.
    it("registers the Cooldown Manager's linked auras under their own spell IDs", function()
        local A = w.auras
        for aura, ids in pairs({
            hammer_of_justice = { 1324513, 1324515, 1324516, 1324517 },
            turn_undead = { 1324543, 1324545, 1324546 },
            repentance = { 1324538 },
            blessing_of_freedom = { 1044 },
            blessing_of_sacrifice = { 6940, 20729 },
            blessing_of_protection = { 1022, 5599, 10278 },
            divine_shield = { 498, 642, 5573, 1020 },
            iron_creed = { 440668 },
            redoubt = { 20127 },
            reckoning = { 20177 },
        }) do
            assert.is_table(A[aura], aura)
            local have = { [A[aura].id] = true }
            for _, c in ipairs(A[aura].copy or {}) do
                have[c] = true
            end
            for _, id in ipairs(ids) do
                assert.is_true(have[id] == true, aura .. " " .. id)
            end
        end
    end)

    it("cuts Consecration's, Hammer of Wrath's and Exorcism's cost 20% a rank of Holy Conduit (DB2 1237268)", function()
        for key, top in pairs({ consecration = 20924, hammer_of_wrath = 24239, exorcism = 10314 }) do
            w.game.known[top] = true
            local e = ld.env(w)
            local base = ld.run(w.abilities[key].spend, e)
            e.talent = talents({ holy_conduit = 2 })
            -- wowsims's log of the 2/2 build: Consecration rank 5 costs 339 of 565
            assert.are.equal(base * 0.6, ld.run(w.abilities[key].spend, e), key)
        end
    end)

    it("cuts every cost but Hammer of Wrath's 2% a rank of Benediction (DB2 20101: -10 at 5/5)", function()
        for _, id in ipairs({ 20920, 10333, 20924, 24239 }) do
            w.game.known[id] = true
        end
        local e = ld.env(w)
        e.talent = talents({ benediction = 5, twist_of_light = 1, holy_conduit = 2 })
        -- wowsims's log of the Twist of Light build: Holy Strike 18, Consecration 305.1; Seal of Command 210 x 0.9 (the
        -- 20% cut gone with hotfix 113554)
        assert.is_true(math.abs(ld.run(w.abilities.seal_of_command.spend, e) - 189) < 1e-9)
        assert.is_true(math.abs(ld.run(w.abilities.holy_strike.spend, e) - 18) < 1e-9)
        assert.is_true(math.abs(ld.run(w.abilities.consecration.spend, e) - 305.1) < 1e-9)
        assert.is_true(math.abs(ld.run(w.abilities.hammer_of_wrath.spend, e) - 425 * 0.6) < 1e-9)
        assert.is_true(math.abs(ld.run(w.abilities.judgement.spend, e) - 0.06) < 1e-9) -- its cut is the cost modifier
    end)

    it(
        "refunds 60% of the seal's current cost (after Benediction) at Judgement with Sanctified Judgement 3/3",
        function()
            w.game.known[20920] = true
            for _, field in ipairs({ "now", "handler" }) do
                local e = ld.env(w)
                e.talent = talents({ benediction = 5, twist_of_light = 1, sanctified_judgement = 3 })
                e.buff = buffs({ seal_of_command = true })
                ld.run(w.abilities.judgement[field], e)
                -- wowsims 09ff1b358c (talents_retribution.go: seal.spell.Cost.GetCurrentCost() x refund, in-game counts of
                -- 702 reports): 210 x 0.9 x 0.6, the seal's cost after Benediction's alone
                assert.are.equal(1, #e.gained, field)
                assert.is_true(math.abs(e.gained[1][1] - 113.4) < 1e-9, field)
                assert.are.equal("mana", e.gained[1][2], field)
                e = ld.env(w)
                e.talent = talents({ sanctified_judgement = 0 })
                e.buff = buffs({ seal_of_command = true })
                ld.run(w.abilities.judgement[field], e)
                assert.are.same({}, e.gained, field)
            end
        end
    )

    it("casts the 879 ranks of Exorcism only at an Undead or Demon target; the 415068 ranks at any", function()
        local x = w.abilities.exorcism
        w.game.known[10314] = true
        assert.are.same({ "undead", "demon" }, ld.run(x.usable_on, ld.env(w)))
        w.game.known[415073] = true
        assert.are.same({ "any" }, ld.run(x.usable_on, ld.env(w))) -- an attackable target of any type (L1160)
    end)

    it(
        "gates Hammer of Wrath on the target's health, its cast 0.2 s shorter a rank of Champion of the Light",
        function()
            local h = w.abilities.hammer_of_wrath
            assert.are.equal(0.2, h.healthGate)
            local e = ld.env(w)
            assert.are.same({ 1, false }, { ld.run(h.cast, e), (ld.run(h.usable, e)) })
            w.game.known[24239] = true
            w.game.usable[24239] = { false, true } -- short only of mana: in the window
            e.talent = rank(1)
            assert.is_true(math.abs(ld.run(h.cast, e) - 0.8) < 1e-9) -- hotfix 113554: 1311084, 5 ranks
            assert.is_true((ld.run(h.usable, e)))
            e.talent = rank(5)
            assert.are.equal(0, ld.run(h.cast, e))
            assert.are.same({ 3, 1311084, 5 }, w.talents.champion_of_the_light)
            assert.is_nil(w.talents.instrument_of_law)
        end
    )

    it("cuts Holy Strike's cooldown to 6 s with Shieldsworn (hotfix 113554, 1328544)", function()
        local e = ld.env(w)
        assert.are.equal(10, ld.run(w.abilities.holy_strike.cooldown, e))
        e.talent = talents({ shieldsworn = 1 })
        assert.are.equal(6, ld.run(w.abilities.holy_strike.cooldown, e))
        assert.are.same({ 2, 1328544, 1 }, w.talents.shieldsworn)
    end)
    -- The owner's in-game tooltips (2026-11-06): four ranks at 100 / 150 / 195 / 240 mana (R31's 195 is rank 3; rank 4,
    -- 1239570, is build 70755's, past our wowsims pin), priced with the Protection preset's talents (no Benediction).
    it("prices Holy Shield's four ranks at the game's 100, 150, 195 and 240", function()
        local e = ld.env(w)
        e.talent = talents({ swift_judgement = 1, holy_shield = 1, holy_shock = 1, shieldsworn = 1 })
        for top, cost in ipairs({ 100, 150, 195, 240 }) do
            for i, id in ipairs({ 20925, 20927, 20928, 1239570 }) do
                w.game.known[id] = i <= top
            end
            assert.are.equal(cost, ld.run(w.abilities.holy_shield.spend, e))
        end
    end)
    it("gives Holy Shield 4 charges, each block or partial block on us spending one", function()
        local a = w.auras.holy_shield
        assert.are.same({ 4, 10, { BLOCK = true, BLOCKED = true } }, { a.max_stack, a.duration, a.consumedBy })
        local e = ld.env(w)
        local stacks = {}
        e.applyBuff = function(k, d, s)
            stacks[#stacks + 1] = { k, d, s }
        end
        ld.run(w.abilities.holy_shield.now, e)
        assert.are.same({ { "holy_shield", nil, 4 } }, stacks)
        assert.are.same({ 1311703, 1311704, 1311701 }, {
            w.auras.echo_of_command.id,
            w.auras.echo_of_righteousness.id,
            w.auras.echo_of_fury.id,
        })
    end)

    it("puts Seal of Justice, Light and Wisdom up like the other seals (audit B1)", function()
        local want = {
            seal_of_justice = { 20164 },
            seal_of_light = { 20165, { 20347, 20348, 20349 } },
            seal_of_wisdom = { 20166, { 20356, 20357 } },
        }
        for key, d in pairs(want) do
            local a = w.auras[key]
            assert.are.same({ d[1], d[2], 30, 1 }, { a.id, a.copy, a.duration, a.max_stack }, key)
            for _, field in ipairs({ "now", "handler" }) do
                local e = ld.env(w)
                e.buff = buffs({ seal_of_command = true })
                ld.run(w.abilities[key][field], e)
                assert.are.same({ { "seal_of_command" }, { key } }, { e.removed, e.applied }, key .. field)
            end
            local e = ld.env(w)
            e.buff = buffs({ [key] = true })
            assert.is_true(ld.run(w.exprs.seal_up, e), key) -- Judgement's requirement holds under it
        end
        -- and the old four's cast takes them down
        local e = ld.env(w)
        e.buff = buffs({ seal_of_light = true })
        ld.run(w.abilities.seal_of_righteousness.now, e)
        assert.are.same({ "seal_of_light" }, e.removed)
        for key, id in pairs({ echo_of_justice = 1311705, echo_of_light = 1328198, echo_of_wisdom = 1328206 }) do
            assert.are.same({ id, 15, 3 }, { w.auras[key].id, w.auras[key].duration, w.auras[key].max_stack }, key)
        end
        assert.are.equal(0.13, ld.run(w.abilities.seal_of_justice.spend, ld.env(w))) -- 13% of the maximum
    end)

    it("puts the judgement debuff of the seal up on the target at Judgement (audit B4)", function()
        local want = {
            seal_of_the_crusader = { "judgement_of_the_crusader", 40 },
            seal_of_light = { "judgement_of_light", 40 },
            seal_of_wisdom = { "judgement_of_wisdom", 40 },
            seal_of_justice = { "judgement_of_justice", 10 },
            seal_of_fury = { "judgement_of_fury", 3 },
        }
        for seal, d in pairs(want) do
            for _, a in ipairs({ w.abilities.judgement, w.abilities.swift_judgement }) do
                for _, field in ipairs({ "now", "handler" }) do
                    local e = ld.env(w)
                    e.buff = buffs({ [seal] = true })
                    ld.run(a[field], e)
                    assert.are.same({ d[1] }, e.applied, seal .. field)
                    assert.are.equal(d[2], w.auras[d[1]].duration)
                end
            end
        end
        for _, seal in ipairs({ "seal_of_command", "seal_of_righteousness" }) do -- damage only: no debuff
            local e = ld.env(w)
            e.buff = buffs({ [seal] = true })
            ld.run(w.abilities.judgement.now, e)
            assert.are.same({}, e.applied, seal)
        end
        assert.are.same(
            { 20188, { 20300, 20301, 20302, 20303, 21183 } },
            { w.auras.judgement_of_the_crusader.id, w.auras.judgement_of_the_crusader.copy }
        )
        assert.are.same(
            { 20185, { 20344, 20345, 20346 } },
            { w.auras.judgement_of_light.id, w.auras.judgement_of_light.copy }
        )
        assert.are.same(
            { 20186, { 20354, 20355 } },
            { w.auras.judgement_of_wisdom.id, w.auras.judgement_of_wisdom.copy }
        )
        assert.are.same({ 20184, 20232 }, { w.auras.judgement_of_justice.id, w.auras.judgement_of_fury.id })
        assert.are.same({ 440667, 30 }, { w.auras.vindication.id, w.auras.vindication.duration }) -- B5
    end)

    it(
        "casts Templar's Bulwark: an 8 s absorb and Forbearance 60 s less Sacred Duty, refused under it (audit B2)",
        function()
            local tb = w.abilities.templars_bulwark
            assert.are.same(
                { 1311015, 0, "off", "mana", "cooldowns" },
                { tb.id, tb.cast, tb.gcd, tb.spendType, tb.toggle }
            )
            assert.are.same({ 1311015, 8 }, { w.auras.templars_bulwark.id, w.auras.templars_bulwark.duration })
            assert.are.same({ 25771, 60 }, { w.auras.forbearance.id, w.auras.forbearance.duration })
            local e = ld.env(w)
            assert.are.equal(300, ld.run(tb.cooldown, e))
            assert.is_true((ld.run(tb.usable, e)))
            e.buff = buffs({ forbearance = true })
            assert.is_false((ld.run(tb.usable, e)))
            for _, field in ipairs({ "now", "handler" }) do
                e = ld.env(w)
                ld.run(tb[field], e)
                assert.are.same({ "templars_bulwark", "forbearance" }, e.applied, field)
                assert.are.equal(60, e.durations.forbearance)
                e = ld.env(w)
                e.talent = talents({ sacred_duty = 2 })
                ld.run(tb[field], e)
                assert.are.same({ 50, 240 }, { e.durations.forbearance, ld.run(tb.cooldown, e) }, field) -- -5 s a rank; -30 s a rank
            end
            assert.are.same({ 2, 1224697, 2 }, w.talents.sacred_duty)
        end
    )

    it("registers Vengeance, Redoubt and Reckoning (audit B3), Redoubt's charges spent by blocks", function()
        local v, r, k = w.auras.vengeance, w.auras.redoubt, w.auras.reckoning
        assert.are.same({ 20050, 30, 5 }, { v.id, v.duration, v.max_stack })
        assert.are.same(
            { 20128, 10, 5, { BLOCK = true, BLOCKED = true } },
            { r.id, r.duration, r.max_stack, r.consumedBy }
        )
        assert.are.same({ 1326084, 4 }, { k.id, k.max_stack })
    end)

    -- Audit C3: Unsealed Wrath's Echoes (wowsims talents_retribution.go applyUnsealedWrath): each landed white swing
    -- stores a stack of the active seal's Echo and spends the other Echoes (the Retribution log: none at a Holy Strike).
    it("stores the active seal's Echo at a landed main-hand swing, spending the others", function()
        local r = w.reactions.unsealed_wrath
        assert.are.same({ "target", "land", "main" }, { r.who, r.outcome, r.hand })
        for _, f in ipairs({ r.now }) do
            local e = ld.env(w)
            e.talent = talents({ twist_of_light = 1 })
            e.buff = buffs({ seal_of_command = true, echo_of_righteousness = true })
            ld.run(f, e)
            assert.are.same({ { "echo_of_command" } }, { e.added[1] and { e.added[1][1] } }, "adds the own")
            assert.are.same({ "echo_of_righteousness" }, e.removed)
            -- no talent, or no seal with an Echo up: nothing
            e = ld.env(w)
            e.buff = buffs({ seal_of_command = true })
            ld.run(f, e)
            assert.are.same({ {}, {} }, { e.added, e.removed })
            e = ld.env(w)
            e.talent = talents({ twist_of_light = 1 })
            e.buff = buffs({ seal_of_the_crusader = true, echo_of_command = true })
            ld.run(f, e)
            assert.are.same({ {}, {} }, { e.added, e.removed })
        end
    end)

    -- Unsealed Wrath's proc cooldown (0.1 s, hotfix push 114060 on 70938; wowsims 8f7ad04996): a landed swing under 0.1 s
    -- after the last proc (an extra attack in the swing's instant) neither stores nor spends; at 0.1 s it procs again.
    it("stores no Echo and spends none inside Unsealed Wrath's 0.1 s proc cooldown", function()
        local f = w.reactions.unsealed_wrath.now
        local function hit(ownRemains)
            local e = ld.env(w)
            e.talent = talents({ twist_of_light = 1 })
            e.buff = setmetatable({}, {
                __index = function(_, k)
                    if k == "seal_of_command" then
                        return { up = true, remains = 20 }
                    elseif k == "echo_of_command" then
                        return { up = true, remains = ownRemains }
                    elseif k == "echo_of_righteousness" then
                        return { up = true, remains = 10 }
                    end
                    return { up = false, remains = 0 }
                end,
            })
            ld.run(f, e)
            return e
        end
        local e = hit(14.95) -- the own Echo stored 0.05 s ago
        assert.are.same({ {}, {} }, { e.added, e.removed })
        e = hit(14.9) -- 0.1 s ago: the cooldown is over
        assert.are.same({ "echo_of_command" }, { e.added[1] and e.added[1][1] })
        assert.are.same({ "echo_of_righteousness" }, e.removed)
    end)

    it(
        "gives a landed Shieldsworn Holy Strike with a shield 4% of the maximum mana in `onLand` and the simulation's handler (audit C10), and Iron Creed's and the spell block's auras",
        function()
            local function run(field, tal, equipped)
                local e = ld.env(w)
                e.mana.max = 2600
                e.talent = tal
                e.equipped = equipped
                e.may = {}
                if field == "now" then -- the belief's verb (Families/Now.lua); the sim's state has none
                    function e.mayGain(n, resource)
                        table.insert(e.may, { n, resource })
                    end
                end
                ld.run(w.abilities.holy_strike[field], e)
                return e
            end
            local on = talents({ shield_specialization = 2, shieldsworn = 1 })
            local e = run("handler", on, { shield = true })
            assert.are.same({ { 104, "mana" } }, e.gained) -- 2600 x 4%
            assert.are.same({ "shieldsworn_block" }, e.applied)
            -- the belief's `now` gains none (a miss would keep it: an avoid undoes only target auras) but may gain it (the
            -- top only, until the landing: live the landed row is secret, so `onLand` idles there), and the spell block;
            -- `onLand` adds the mana (a landed hit) and no aura
            e = run("now", on, { shield = true })
            assert.are.same({ {}, { { 104, "mana" } }, { "shieldsworn_block" } }, { e.gained, e.may, e.applied })
            e = run("onLand", on, { shield = true })
            assert.are.same({ { { 104, "mana" } }, {} }, { e.gained, e.applied })
            -- without the shield, the talent or the second rank: no mana
            for _, miss in ipairs({
                { on, { shield = false } },
                { talents({ shield_specialization = 2 }), { shield = true } },
                { talents({ shield_specialization = 1, shieldsworn = 1 }), { shield = true } },
            }) do
                assert.are.same({}, run("handler", miss[1], miss[2]).gained)
                assert.are.same({}, run("onLand", miss[1], miss[2]).gained)
                assert.are.same({}, run("now", miss[1], miss[2]).may)
            end
            for _, field in ipairs({ "now", "handler" }) do
                -- Iron Creed under Righteous Fury
                e = ld.env(w)
                e.talent = talents({ iron_creed = 3 })
                e.buff = buffs({ righteous_fury = true })
                ld.run(w.abilities.holy_strike[field], e)
                assert.are.same({ "iron_creed" }, e.applied, field)
                e = ld.env(w)
                e.talent = talents({ iron_creed = 3 })
                ld.run(w.abilities.holy_strike[field], e)
                assert.are.same({}, e.applied, field)
            end
            assert.are.same({ 1311033, 6 }, { w.auras.iron_creed.id, w.auras.iron_creed.duration })
            assert.are.same({ 1328551, 6 }, { w.auras.shieldsworn_block.id, w.auras.shieldsworn_block.duration })
        end
    )

    -- Shield Specialization (20150, wowsims talents_protection.go applyShieldSpecialization): at rank 2 every block on us,
    -- full or partial, restores 4% of the maximum mana, once every 3 s (the Protection log at 4348258107: 27 blocks, the
    -- 19 untagged 1310925 returns exactly the blocks 3 s or more after the last return). A block row on us is plain live,
    -- but it trails the block by 0.389-0.565 s (Latency.lua wound.taken), so an arrival gap is the true gap +- 0.176 s:
    -- lo takes a return only when every arrival order says it happened, hi when any does (review I1).
    describe("Shield Specialization", function()
        local SPREAD = 0.565 - 0.389
        -- A fresh world per case (review M2): `pull` the time the belief's `_pull` window opened (the first Drain in
        -- combat after the pull or a build; nil: none, a reload in combat); the belief's windows stood in by their open
        -- times (an open on an open window does nothing, as Windows.lua).
        local function world(pull)
            local at = { shield_specialization_pull = pull }
            local r = w.reactions.shield_specialization
            return function(t, rank, shield)
                local e = ld.env(w)
                e.now, e.combat, e.mana.max, e.may = t, pull or 0, 2600, {}
                e.talent = talents({ shield_specialization = rank or 2 })
                e.equipped = { shield = shield ~= false }
                function e.mayGain(n, resource)
                    table.insert(e.may, { n, resource })
                end
                e.window = setmetatable({}, {
                    __index = function(_, k)
                        return { up = at[k] ~= nil, down = at[k] == nil, elapsed = at[k] and t - at[k] or 0 }
                    end,
                })
                function e.openWindow(k)
                    at[k] = at[k] or t
                end
                function e.closeWindow(k)
                    at[k] = nil
                end
                ld.run(r.now, e)
                return e.gained, e.may
            end
        end
        local RETURN = { { 104, "mana" } } -- 2600 x 4%

        it("registers the reaction and its windows (the belief's resets: each build, each combat end)", function()
            local r = w.reactions.shield_specialization
            assert.are.same({ "player", "block" }, { r.who, r.outcome })
            for _, k in ipairs({ "shield_specialization_lo", "shield_specialization_hi" }) do
                assert.are.same({ "combat", nil }, { w.windows[k].duration, w.windows[k].evaluator }, k)
            end
            for _, k in ipairs({ "shield_specialization_lo", "shield_specialization_hi", "shield_specialization_pull" }) do
                assert.is_true(w.windows[k].unlisted, k) -- belief bookkeeping: no priority option names it
            end
            local pull = w.windows.shield_specialization_pull -- open from the first Drain in combat
            assert.are.same("combat", pull.duration)
            local e = ld.env(w)
            e.combat = 0
            assert.is_false(ld.run(pull.evaluator, e))
            e.combat = 1000
            assert.is_true(ld.run(pull.evaluator, e))
        end)

        it("books lo only past 3 s + the spread, hi past 3 s - the spread, at the 3 s edge", function()
            -- the second block's arrival gap: nothing, hi only (four edge rows), then a certain return
            for _, row in ipairs({
                { 2.75, {}, {} },
                { 2.85, {}, RETURN },
                { 2.95, {}, RETURN },
                { 3.05, {}, RETURN },
                { 3.15, {}, RETURN },
                { 3.25, RETURN, {} },
            }) do
                local block = world(50)
                assert.are.same({ RETURN, {} }, { block(100) }, row[1])
                assert.are.same({ row[2], row[3] }, { block(100 + row[1]) }, row[1])
            end
        end)

        it("has no cascade: a possible return moves hi's chain, a certain one later moves lo's", function()
            local block = world(50)
            assert.are.same({ RETURN, {} }, { block(100) })
            assert.are.same({ {}, RETURN }, { block(102.95) }) -- maybe returned (hi): hi's ICD restarts here
            assert.are.same({ RETURN, {} }, { block(104) }) -- 4 s after lo's: certain, hi already holds it
            assert.are.same({ {}, {} }, { block(105.5) }) -- 1.5 s after lo's, 2.55 after hi's: none possible
            assert.are.same({ {}, RETURN }, { block(107) }) -- 3 s after lo's: possible only
        end)

        it("starves neither chain under dense blocks", function()
            local block, lo, hi = world(50), 0, 0
            for k = 0, 10 do -- a block every second for 10 s: lo's chain at 0, 4, 8; hi's at 0, 3, 6, 9
                local g, m = block(100 + k)
                lo, hi = lo + #g, hi + #g + #m
            end
            -- hi 6: its chain's 4, and lo's late confirmations at 4 and 8 lift it too (the shortcut: wide, never under)
            assert.are.same({ 3, 6 }, { lo, hi })
        end)

        it(
            "takes the pull (or a build) for lo's last return when it has none, or the first block after a reload in combat",
            function()
                local block = world(100)
                assert.are.same({ {}, RETURN }, { block(102) }) -- 2 s after the pull: a return just before it may still run
                assert.are.same({ RETURN, {} }, { block(103.5) }) -- 3.5 s after the pull: certain
                block = world(100)
                assert.are.same({ RETURN, {} }, { block(103.3) })
                block = world(nil) -- no pull seen (a reload in combat): the first block may return, and anchors lo's chain
                assert.are.same({ {}, RETURN }, { block(100) })
                assert.are.same({ {}, {} }, { block(102) })
                assert.are.same({ RETURN, {} }, { block(103.25) })
            end
        )

        it("keeps lo <= the truth <= hi after every block, at every arrival lag (seeded)", function()
            local x = 12345 -- Park-Miller: exact in doubles, the same on both VMs
            local function rand()
                x = x * 16807 % 2147483647
                return x / 2147483647
            end
            for _ = 1, 300 do
                local block, at, last, truth, lo, hi = world(10), 10, nil, 0, 0, 0
                for _ = 1, 40 do
                    at = at + 0.2 + 3.4 * rand() -- the true block time
                    if not last or at - last >= 3 then
                        last, truth = at, truth + 1
                    end
                    local g, m = block(at + 0.389 + SPREAD * rand())
                    lo, hi = lo + #g, hi + #g + #m
                    assert.is_true(lo <= truth and truth <= hi, ("lo %d truth %d hi %d"):format(lo, truth, hi))
                end
            end
        end)

        it("rolls rank 1's 50% on the top only, and returns nothing without a shield", function()
            local block = world(50)
            assert.are.same({ {}, RETURN }, { block(110, 1) }) -- never an expected gain (owner L1397)
            assert.are.same({ {}, RETURN }, { block(110.5, 1) }) -- its cooldown unseen: every block
            assert.are.same({ {}, {} }, { block(120, 2, false) })
            assert.are.same({ RETURN, {} }, { block(120.5) }) -- the blocks above started no cooldown
        end)
    end)

    it(
        "registers the Paladin auras, Consecration's ranks, the Holy-only auras and the blessings (audit B6-B8, 13)",
        function()
            local want = {
                devotion_aura = { 465, { 10290, 643, 10291, 1032, 10292, 10293 } },
                concentration_aura = { 19746 },
                fire_resistance_aura = { 19891, { 19899, 19900 } },
                frost_resistance_aura = { 19888, { 19897, 19898 } },
                shadow_resistance_aura = { 19876, { 19895, 19896 } },
                consecration = { 26573, { 20116, 20922, 20923, 20924, 1280345, 1280346, 1280347, 1280348, 1280349 } },
                infusion_of_light = { 437063 },
                lights_vigil = { 1310909, { 1311593, 1311597 } },
                lights_vigil_target = { 1310910, { 1311594, 1311599 } },
                oath_of_light = { 1328548 },
                blessing_of_might = { 19740, { 19834, 19835, 19836, 19837, 19838, 25291, 25782, 25916 } },
                blessing_of_kings = { 20217, { 25898 } },
                blessing_of_wisdom = { 19742, { 19850, 19852, 19853, 19854, 25290, 25894, 25918 } },
                blessing_of_salvation = { 1038, { 25895 } },
                blessing_of_light = { 19977, { 19978, 19979, 25890 } },
                holy_alacrity = { 449982 },
                tenets_of_the_silver_hand = { 1302545 },
            }
            for key, d in pairs(want) do
                local a = w.auras[key]
                assert.is_table(a, key)
                assert.are.same({ d[1], d[2] }, { a.id, a.copy }, key)
            end
        end
    )

    it(
        "reads the Justice sets' 5-piece bonuses: Judgement -0.5 s, Holy Shock -1 s, Forbearance -10 s (audit item 14)",
        function()
            local function gear(key)
                for _, g in ipairs(w.gear or {}) do
                    if g[1] == key then
                        return { select(2, unpack(g)) }
                    end
                end
            end
            assert.are.same({ 273908, 273909, 273910, 273911 }, gear("justice_battlegear"))
            assert.are.same({ 273912, 273913, 273914, 273915 }, gear("justice_armor"))
            assert.are.same({ 273916, 273917, 273918, 273919 }, gear("justice_battleplate"))
            for key, id in pairs({
                justice_battlegear_5pc = 1301702,
                justice_armor_5pc = 1301694,
                justice_battleplate_5pc = 1301697,
            }) do
                assert.are.equal(id, w.auras[key].id, key)
                local found
                for _, b in ipairs(w.setBonuses or {}) do
                    found = found or (b[1] == key and b[2] == id)
                end
                assert.is_true(found, key)
            end
            local function with(key, n)
                local e = ld.env(w)
                e.set_bonus = setmetatable({}, {
                    __index = function(_, k)
                        return k == key and n or 0
                    end,
                })
                return e
            end
            assert.are.equal(9.5, ld.run(w.abilities.judgement.cooldown, with("justice_battlegear_5pc", 1)))
            assert.are.equal(9, ld.run(w.abilities.holy_shock.cooldown, with("justice_armor_5pc", 1)))
            assert.are.equal(10, ld.run(w.abilities.holy_shock.cooldown, with("justice_armor_5pc", 0)))
            local e = with("justice_battleplate_5pc", 1)
            e.talent = talents({ sacred_duty = 1 })
            ld.run(w.abilities.templars_bulwark.now, e)
            assert.are.equal(45, e.durations.forbearance) -- 60 - 5 - 10
        end
    )

    it("marks the target with Consecrated Ground at Consecration; Holy Shock spends Divine Favor", function()
        local e = ld.env(w)
        ld.run(w.abilities.consecration.now, e)
        ld.run(w.abilities.holy_shock.now, e)
        assert.are.same({ { "consecrated_ground" }, { "divine_favor" } }, { e.applied, e.removed })
        assert.are.equal(1280353, w.auras.consecrated_ground.id) -- the area aura the client shows, not 1310905
    end)
end)

-- The priorities after wowsims/forever's Paladin APLs (reference only) and their D1 focus tiers.
describe("Forever Paladin priorities", function()
    local packs = {}
    setup(function()
        for _, p in ipairs(assert(loadfile("tools/make_pack.lua"))("lists", "paladin")) do
            packs[p.name] = p
        end
    end)

    local function line(pack, list, action, criteria)
        for i, e in ipairs(packs[pack].lists[list]) do
            if e.action == action and (criteria == nil or e.criteria == criteria) then
                return i, e
            end
        end
        error(pack .. ": no " .. action .. " if " .. tostring(criteria))
    end

    it("#puc keeps the class file's generated blocks in step with APLs/", function()
        local mp = assert(loadfile("tools/make_pack.lua"))("lib")
        local f = assert(io.open(FILE))
        local src = f:read("*a")
        f:close()
        assert.are.equal(src, (mp.sync(src, mp.load("paladin"))))
    end)

    it("names only registered abilities, auras, talents and state expressions", function()
        local cls = ld.load(nil, FILE, "PALADIN")
        local kinds = {
            buff = cls.auras,
            debuff = cls.auras,
            talent = cls.talents,
            cooldown = cls.abilities,
            settings = cls.settings,
        }
        local pe = require("Forever.helpers.pack_entries") -- a sequence's members walked too
        for name, p in pairs(packs) do
            for list, entries in pairs(p.lists) do
                for i, e in ipairs(pe.flat(entries)) do
                    local where = name .. " " .. list .. " " .. i
                    local isList = e.action == "run_action_list" or e.action == "call_action_list" or pe.LINE[e.action]
                    -- stoneform: the Dwarf racial (Hekili_Shared/Races), rule 13's low-health line for a tank
                    -- use_items is Hekili's `all` (Hekili_Shared/Shared/Items.lua), as in druid_spec; demonic_rune and
                    -- major_mana_potion Hekili_Shared's consumables (the a4bb builds' lines, as in shaman_spec); a hoisted
                    -- `variable` (Holy Shock's seal check) is the engine's, as in druid_spec
                    local shared = e.action == "use_items"
                        or e.action == "variable"
                        or e.action == "stoneform"
                        or e.action == "demonic_rune"
                        or e.action == "major_mana_potion"
                        or e.action == "major_spellblasting_potion"
                        or pe.SHARED[e.action]
                    assert.is_true(cls.abilities[e.action] ~= nil or isList or shared, where)
                    for kind, key in (e.criteria or ""):gmatch("(%a+)%.([%w_]+)") do
                        if kinds[kind] and not pe.SHARED[key] then
                            assert.is_not_nil(kinds[kind][key], where .. ": no " .. kind .. " " .. key)
                        end
                    end
                    for word in (e.criteria or ""):gmatch("[%a_]+") do
                        if word == "seal_up" or word == "mainhand_remains" then
                            assert.is_not_nil(cls.exprs[word], where)
                        end
                    end
                end
            end
        end
    end)

    it(
        "Retribution (wowsims.com): Hammer of Wrath and the Unsealed Wrath seals at tier 1, Consecration at 2, Exorcism (a filler) none",
        function()
            local R = "Retribution (wowsims.com)"
            local _, how = line(R, "default", "hammer_of_wrath")
            -- wowsims's refresh lines (Should refresh SoC / SoR), after the recipe's kick-start (no tier)
            local function refresh(action)
                for _, e in ipairs(packs[R].lists.default) do
                    if e.action == action and (e.criteria or ""):find("^talent%.twist_of_light%.enabled&%(%(") then
                        return e
                    end
                end
                error(action)
            end
            local soc, sor = refresh("seal_of_command"), refresh("seal_of_righteousness")
            assert.is_nil(select(2, line(R, "default", "seal_of_command")).focus) -- the kick-start
            local _, con = line(R, "consecration", "consecration")
            local _, exo = line(R, "exorcism", "exorcism")
            assert.are.same({ 1, 1, 1, 2 }, { how.focus, soc.focus, sor.focus, con.focus })
            assert.is_nil(exo.focus)
            assert.is_nil(select(2, line(R, "default", "judgement")).focus)
        end
    )

    it("Protection (wowsims.com): Seal of Fury and Holy Shield at tier 2 (the retired list's tiers)", function()
        local _, sof = line("Protection (wowsims.com)", "default", "seal_of_fury")
        local _, hs = line("Protection (wowsims.com)", "default", "holy_shield")
        assert.are.same({ 2, 2 }, { sof.focus, hs.focus })
    end)

    it("Protection (wowsims.com): Holy Shock reads the Consecrated Ground talent (talentIsKnown 1310905)", function()
        line(
            "Protection (wowsims.com)",
            "default",
            "holy_shock",
            "(!talent.consecrated_ground.enabled||debuff.consecrated_ground.up)"
        )
    end)
end)

-- Through the real engine (headless.lua): a Paladin who knows the whole kit.
describe("Forever Paladin through the engine", function()
    local H

    local function character()
        local w = ld.load(nil, FILE, "PALADIN")
        local known = {}
        for _, a in pairs(w.abilities) do
            for _, id in ipairs(idsOf(a)) do
                known[#known + 1] = id
            end
        end
        return {
            class = "PALADIN",
            classID = 2,
            specID = 1486,
            level = 60,
            known = known,
            talents = { [1310735] = 1 },
            power = { type = 0, token = "MANA", max = 5000 },
            speed = { 3.6 },
        },
            w
    end

    before_each(function()
        H = headless.new({ character = character(), pack = "Retribution (wowsims.com)" })
    end)

    it("runs every declared `now` in VirtualState's context without an error", function()
        assert.are.same({}, H.loadErrors)
        local _, w = character()
        local I = H.ns.VirtualStateInternal
        local runs0, t, n = I.nowRuns, H.ctl.now, 0
        for _, a in pairs(w.abilities) do
            if a.now then
                t, n = t + 1, n + 1
                H.ctl.now = t
                H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. n, a.id)
                assert.is_true(headless.cycle(H, t + 0.1))
            end
        end
        assert.are.same({ 0, n }, { I.nowErrors, I.nowRuns - runs0 }, tostring(I.nowError))
        assert.are.same({}, H.errors)
    end)

    it("twists the seals in the belief: Seal of Command, then Seal of Righteousness, no Echo from the swap", function()
        local VS = H.ns.VirtualState
        local t = H.ctl.now + 1
        H.ctl.now = t
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 20375)
        assert.is_true(headless.cycle(H, t + 0.1))
        t = t + 2
        H.ctl.now = t
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 20154)
        assert.is_true(headless.cycle(H, t + 0.1))
        assert.are.same({ false, true, false }, { -- Unsealed Wrath's Echoes come from hits (hotfix 113554)
            VS.Aura("player", 20375, t + 0.1) ~= nil,
            VS.Aura("player", 20154, t + 0.1) ~= nil,
            VS.Aura("player", 1311703, t + 0.1) ~= nil,
        })
        assert.are.same({}, H.errors)
    end)

    -- (L2359 c, L2350) the pack's own blessing_of_wisdom replaces the shared key (Hekili_Shared Auras.lua, `shared =
    -- "player"`) in the merge, and the shared ranked energize entry binds to it once, by key: 25918 among its IDs
    it("binds the shared Blessing of Wisdom energize entry once to the pack's own blessing_of_wisdom key", function()
        assert.are.same({}, H.loadErrors)
        local own = H.Hekili.Class.auras.blessing_of_wisdom
        assert.are.same({ 19742, 300, nil }, { own.id, own.duration, own.shared }) -- the pack's def, not the shared one
        local I = H.ns.VirtualStateInternal
        local M, def, bound = I.res.regenMult, I.def, {}
        for i = 1, M.n do
            local j = M.aura[i]
            if def.auras[j].key == "blessing_of_wisdom" then
                local has = false
                for _, id in ipairs(def.auraIds[j]) do
                    has = has or id == 25918
                end
                bound[#bound + 1] = { M.energize[i], M.mp5Top[i], M.mp5Def[i][25918], has }
            end
        end
        assert.are.same({ { true, 1.2, 8.0, true } }, bound)
    end)

    -- R15/R16 (re-pin Task 17), L898: the span Retribution's opener runs in, wowsims's "Move to melee" sequences
    -- move1 / move2 (the pack's APL sequences since L1374): the class's Lua window before_first_swing, open in combat
    -- until the fight's first main-hand swing (the arrival in melee), whatever the talents; closed out of combat; open
    -- again next fight.
    it("opens before_first_swing at the pull, closes it at the first main-hand swing, each fight", function()
        local function fight(talents)
            local c = character()
            c.talents = talents
            H = headless.new({ character = c, pack = "Retribution (wowsims.com)" })
            assert.are.same({}, H.loadErrors)
            local F = H.ns.Facade
            local t = H.ctl.now + 1
            assert.is_true(headless.cycle(H, t))
            assert.is_false((F.Window("before_first_swing"))) -- out of combat
            for _ = 1, 2 do
                t = t + 1
                H.ctl.now, H.ctl.combat = t, true
                H.Fire("PLAYER_REGEN_DISABLED")
                assert.is_true(headless.cycle(H, t + 0.1))
                assert.is_true((F.Window("before_first_swing")))
                t = t + 2
                H.ctl.now = t
                H.Fire("PLAYER_SWING", 3.6, 0) -- the first main-hand swing: the arrival in melee
                assert.is_true(headless.cycle(H, t + 0.1))
                assert.is_false((F.Window("before_first_swing")))
                t = t + 2
                H.ctl.now, H.ctl.combat = t, false
                H.Fire("PLAYER_REGEN_ENABLED")
                assert.is_true(headless.cycle(H, t + 0.1))
            end
            assert.are.same({}, H.errors)
        end
        fight({ [1310735] = 1, [20375] = 1 }) -- Unsealed Wrath and Seal of Command
        fight({ [1310735] = 1 }) -- no Seal of Command
    end)

    -- (L1851 fix round 1) Sanctified Judgement under the real sim state and belief: at 1-2 a Seal + Judgement cycle
    -- records no error (the sim's `handler` never reads the belief's `mayGain`) and the sim books no mana; 3/3 the refund.
    it("books Sanctified Judgement's refund in the sim only at 3/3, with no error at any rank", function()
        for r = 1, 3 do
            local c = character()
            c.talents = { [1310735] = 1, [1311074] = r }
            local E = headless.new({ character = c, pack = "Retribution (wowsims.com)" })
            assert.are.same({}, E.loadErrors)
            local S, t = E.Hekili.State, E.ctl.now + 1
            E.ctl.now = t
            E.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 20375) -- Seal of Command
            assert.is_true(headless.cycle(E, t + 0.1))
            S.reset("Primary", true)
            assert.is_true(S.buff.seal_of_command.up, "rank " .. r)
            local m0 = S.mana.current
            E.Hekili.Class.abilities.judgement.handler()
            local want = r == 3 and 210 * (1 - 0.02 * S.talent.benediction.rank) * 0.6 or 0
            want = math.min(want, S.mana.max - m0) -- the seal's spend left this much room
            assert.is_true(r < 3 or want > 0, "no room for the 3/3 refund")
            assert.is_true(math.abs(S.mana.current - m0 - want) < 1, "rank " .. r .. " " .. (S.mana.current - m0))
            E.ctl.now = t + 1
            E.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 20271) -- Judgement
            assert.is_true(headless.cycle(E, t + 1.1))
            assert.are.same({}, E.errors, "rank " .. r)
        end
    end)

    -- (plan "Open after Day 4", the mana bound; central fix 8) Mana is secret even out of combat, so nothing measures it:
    -- the belief assumes a fresh boot at rest, the bound too (`mana.pct` full), until a measurement says less (a short
    -- answer below it).
    it("reads mana.pct full on a fresh boot and keeps the bound full over a rest out of combat", function()
        local t0 = H.ctl.now
        assert.is_true(headless.cycle(H, t0 + 1))
        assert.is_true(H.Hekili.State.mana.pct > 90)
        for t = t0 + 2, t0 + 60 do
            assert.is_true(headless.cycle(H, t))
        end
        assert.are.equal(5000, H.Hekili.Client.UnitPower("player", 0)) -- the facade's answer: the bound, full
        assert.is_true(H.Hekili.State.mana.pct > 90) -- the state's, as of Hekili's last state reset
        assert.are.same({}, H.errors)
    end)
end)

-- R41 (owner, 2026-11-05): a low-level Retribution (Seal of Righteousness only, no Seal of Command) re-seals when the
-- seal has under two GCDs left (gcd.max 1.5: 3 s), never earlier (the old `remains<24` refresh filled idle windows).
describe("Retribution (wowsims.com) below Seal of Command", function()
    -- shown now (wait 0) at `before` s left, not at `after`; `haste` the client's UnitSpellHaste percent
    local function probe(haste, gcdMax, after, before)
        local H = headless.new({
            character = {
                class = "PALADIN",
                classID = 2,
                specID = 1486,
                level = 10,
                known = { 20154 },
                power = { type = 0, token = "MANA", max = 5000 },
                speed = { 3.6 },
            },
            pack = "Retribution (wowsims.com)",
        })
        assert.are.same({}, H.loadErrors)
        H.ctl.spellHaste = haste
        local out = H.Hekili.Engine.Output.Primary
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        H.ctl.inRange.target, H.ctl.level.target = true, 10
        H.Fire("PLAYER_TARGET_CHANGED")
        H.Fire("PLAYER_REGEN_DISABLED")
        local t0 = H.ctl.now + 1
        H.ctl.now = t0
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 20154)
        assert.is_true(headless.cycle(H, t0 + 0.1))
        assert.is_true(headless.cycle(H, t0 + 30 - after))
        local gm = H.Hekili.State.gcd.max
        assert.is_true(math.abs(gm - gcdMax) < 1e-6 or error("gcd.max " .. tostring(gm)))
        local r = out.recs[1]
        assert.is_false(r ~= nil and r.actionName == "seal_of_righteousness" and (r.wait or 0) == 0)
        assert.is_true(headless.cycle(H, t0 + 30 - before))
        r = out.recs[1]
        assert.are.same({ "seal_of_righteousness", 0 }, { r and r.actionName, r and r.wait or 0 })
        assert.are.same({}, H.errors)
    end

    it("shows Seal of Righteousness at 2.9 s left, not at 3.1 s (remains<gcd.max*2, gcd.max 1.5)", function()
        probe(0, 1.5, 3.1, 2.9)
    end)

    it("scales with haste: at gcd.max 1.0 (50% spell haste) shown at 1.9 s left, not at 2.1 s", function()
        probe(50, 1.0, 2.1, 1.9)
    end)
end)

-- REPIN-135-PALADIN: the swing clock moves at the swing's combat row, about 0.47 s after the swing: until then the next
-- swing is the one after it, not "now" (the seal swap waits for a Judgement by it).
describe("Paladin mainhand_remains around a swing", function()
    it("counts the swing after the one whose row is on its way", function()
        local w = ld.load(nil, FILE, "PALADIN")
        local e = ld.env(w)
        e.combat, e.now, e.query_time, e.mainhand_speed = 1, 10, 10, 3.6
        local function at(nextMH)
            e.nextMH = nextMH
            return ld.run(w.exprs.mainhand_remains, e)
        end
        assert.near(1.2, at(11.2), 1e-9) -- before the swing
        assert.near(3.3, at(9.7), 1e-9) -- 0.3 s after it, no row yet
        assert.are.equal(0, at(9.3)) -- 0.7 s: no swing came (out of reach)
        assert.are.equal(0, at(0)) -- no swing this fight
        e.combat = 0
        assert.are.equal(0, at(0)) -- out of combat: anchored at this evaluation
    end)
end)

-- REPIN-135-PALADIN: spell haste shortens a spell's global cooldown, not a melee strike's (its defense type, not its Holy
-- school). Warcraft Logs, three Paladins under Might of Stormwind (15% cast speed): Consecration, Exorcism and the seals
-- 1.30 s, Holy Strike 1.50 s, 0 of 256 at 1.30.
describe("Holy Strike's global cooldown under spell haste", function()
    it("stays 1.5 s in the sim and in the belief while a Consecration's shrinks", function()
        local H = headless.new({
            character = {
                class = "PALADIN",
                classID = 2,
                specID = 1486,
                level = 60,
                known = { 10333, 20924 },
                power = { type = 0, token = "MANA", max = 5000 },
                speed = { 3.6 },
                spellHaste = 15,
            },
            pack = "Retribution (wowsims.com)",
        })
        assert.are.same({}, H.loadErrors)
        H.Fire("UNIT_SPELL_HASTE", "player")
        assert.is_true(headless.cycle(H, H.ctl.now + 0.1))
        local S, I = H.Hekili.State, H.ns.VirtualStateInternal
        S.reset("Primary", true)
        local function lengths(key)
            S.this_action = key
            for a = 1, I.ab.n do
                if I.ab.key[a] == key then
                    return { S.gcd.execute, I.GcdLen(a, H.ctl.now) }
                end
            end
        end
        assert.are.same({ 1.5, 1.5 }, lengths("holy_strike"))
        for _, len in ipairs(lengths("consecration")) do
            assert.is_true(math.abs(len - 1.5 / 1.15) < 1e-9)
        end
    end)
end)

-- R8 (re-pin Task 17, spec §2.3): Retribution's opener with the Movement toggle. At the pull the move1 window is up
-- (Seal of Command build, no swing yet): the Judgement chain line `window.move1.next.judgement&(toggle.movement&
-- window.move1.up|action.judgement.in_range)` and a held main-list line (Holy Strike, under the carried gate
-- `(toggle.movement&(window.move1.up|window.move2.up)|action.holy_strike.in_range|...)`) show out of range only with
-- Movement ON; in range they show either way. Ranges: the DB2's (Judgement 0-10, Holy Strike 0-5, Hammer of Wrath
-- 0-30, the seals self).
describe("Retribution (wowsims.com)'s opener and the Movement toggle", function()
    -- the opener's APL sequence (L1374) in the Primary display: its own key in the belief (windows design v6 §7)
    local function seq(H, name, pack)
        return (H.ns.Facade.Window((pack or "Retribution (wowsims.com)") .. ":" .. name .. "#Primary"))
    end
    local RANGES = { judgement = { 0, 10 }, holy_strike = { 0, 5 }, hammer_of_wrath = { 0, 30 } }

    -- A world `yd` yards from its target at the pull (Seal of the Crusader up), its Assigned judgement `judge` (default
    -- crusader, the harness's; SET-D2); returns the instance and a function giving the shown abilities (the queue's
    -- records) at the next cycle: each one's first position; `pack` (default Retribution's) the priority.
    local function world(yd, judge, pack)
        local w = ld.load(nil, FILE, "PALADIN")
        local known, ranges = {}, {}
        for key, a in pairs(w.abilities) do
            for _, id in ipairs(idsOf(a)) do
                known[#known + 1] = id
                ranges[id] = RANGES[key] or { 0, 0 }
            end
        end
        local H = headless.new({
            character = {
                class = "PALADIN",
                classID = 2,
                specID = 1486,
                level = 60,
                known = known,
                talents = { [1310735] = 1, [20375] = 1 },
                power = { type = 0, token = "MANA", max = 5000 },
                speed = { 3.6 },
                ranges = ranges,
            },
            pack = pack or "Retribution (wowsims.com)",
        })
        assert.are.same({}, H.loadErrors)
        local hk, PACK = H.Hekili, pack or "Retribution (wowsims.com)"
        local spec = hk.DB.profile.packs[PACK].spec
        local entry = assert(H.ns.SettingEntry(spec, "assigned_judgement"))
        assert(hk.Engine.SetSetting(rawget(hk.DB.profile.specs, spec), entry, H.ns.PackID(PACK), judge or "crusader"))
        hk:SettingsChanged()
        for _, id in ipairs(known) do
            H.ctl.usable[id] = { true, false } -- mana for every press: the belief's floor follows the client's answer
        end
        -- Judgement's cooldown read plain and ready (the fake client's default is secret: an unknown cooldown)
        H.ctl.cooldown[20271] = { isActive = false, isOnGCD = false, startTime = 0, duration = 0 }
        H.ctl.level.target, H.ctl.distance.target = 60, yd
        H.Fire("PLAYER_TARGET_CHANGED")
        local t = H.ctl.now + 1
        H.ctl.now = t
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 20308) -- the pre-pull Seal of the Crusader
        assert.is_true(headless.cycle(H, t + 0.1))
        t = t + 1
        H.ctl.now, H.ctl.combat = t, true
        H.Fire("PLAYER_REGEN_DISABLED")
        local out = H.Hekili.Engine.Output.Primary
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        return H,
            function()
                t = math.max(t, H.ctl.now) + 0.2
                assert.is_true(headless.cycle(H, t))
                assert.are.same({}, H.errors)
                local shown = {}
                for i = 1, #out.recs do
                    local r = out.recs[i]
                    if r.actionName then
                        shown[r.actionName] = shown[r.actionName] or i
                    end
                end
                return shown
            end
    end

    local function both(H, pick)
        local on = pick()
        H.Hekili:FireToggle("movement", "off")
        local off = pick()
        H.Hekili:FireToggle("movement", "on")
        return on, off
    end

    it("at 20 yd shows the Judgement chain and the held Holy Strike only with Movement ON", function()
        local H, pick = world(20)
        local on, off = both(H, pick)
        assert.is_true(seq(H, "move1"))
        assert.is_false(seq(H, "move2")) -- its talent condition: Seal of Command known
        assert.are.same({ true, true }, { on.judgement ~= nil, on.holy_strike ~= nil })
        assert.are.same({ false, false }, { off.judgement ~= nil, off.holy_strike ~= nil })
    end)

    -- SET-D2: Assigned judgement None (the game's default): wowsims's move3, Judgement alone on the way in
    it("at 20 yd with no assigned judgement opens move3 alone, its Judgement only with Movement ON", function()
        local H, pick = world(20, "none")
        local on, off = both(H, pick)
        assert.are.same({ false, false, true }, { seq(H, "move1"), seq(H, "move2"), seq(H, "move3") })
        assert.are.same({ true, false }, { on.judgement ~= nil, off.judgement ~= nil })
    end)

    -- SET-D3 M3: Holy Shock's None opener, wowsims's move to melee 2 (Consecration once in its range), a sequence too.
    -- Consecration is Self Only: the client has no range for it (IsSpellInRange nil reads in range), so its step shows
    -- at 20 yd either way, where wowsims waits for its 8 yd radius (a known gap); the held lines wait for melee
    it("Holy Shock at 20 yd with no assigned judgement opens move_to_melee_2: Consecration shown either way", function()
        local HS = "Holy Shock (wowsims.com)"
        local H, pick = world(20, "none", HS)
        local on, off = both(H, pick)
        assert.is_true(seq(H, "move_to_melee_2", HS))
        -- Movement ON shows the held lines' Judgement first; OFF, the step alone leads
        assert.are.same({ true, 1 }, { on.consecration ~= nil, off.consecration })
        assert.is_nil(off.holy_strike)
        H = world(20, "crusader", HS) -- the Crusader opener casts a group: omitted, so no window
        assert.is_false(seq(H, "move_to_melee_2", HS))
    end)

    -- L898 / design v6 10.3: a sequence the first swing cuts short is closed by its close line (default, before the
    -- move_to_melee call), and does not reopen: its own condition reads the same span
    it("at 20 yd opens move1; the first main-hand swing closes it for the fight", function()
        local H, pick = world(20)
        pick()
        pick() -- the pass's OPEN lands at the next update (design v6 rule 8)
        assert.is_true(seq(H, "move1"))
        H.ctl.now = H.ctl.now + 0.5
        H.Fire("PLAYER_SWING", 3.6, 0)
        pick()
        pick() -- the close line's CLOSE, the same
        assert.is_false(seq(H, "move1"))
        pick()
        assert.is_false(seq(H, "move1"))
    end)

    -- (Holy Strike shows later in the queue either way: the forecast casts Judgement and the seal, the window's last
    -- step, and a closed window releases the carried gate.)
    it("at 8 yd shows the Judgement chain either way", function()
        local on, off = both(world(8))
        assert.are.same({ true, true }, { on.judgement ~= nil, off.judgement ~= nil })
    end)

    it("at 3 yd shows both either way", function()
        local on, off = both(world(3))
        assert.are.same({ true, true }, { on.judgement ~= nil, on.holy_strike ~= nil })
        assert.are.same({ true, true }, { off.judgement ~= nil, off.holy_strike ~= nil })
    end)

    -- The recipe's kick-start (extra): a fight that starts in melee closes the opener at its first swing, before its
    -- Seal of Command; with Unsealed Wrath neither of wowsims's seal lines can fire until one of the two seals is up
    -- (each needs the other's Echo), so the kick-start casts Seal of Command once the Crusader's Judgement is out.
    it("in melee from the pull: Seal of Command after the Crusader's Judgement, never before it", function()
        local H, pick = world(3)
        H.ctl.now = H.ctl.now + 0.5
        H.Fire("PLAYER_SWING", 3.6, 0) -- the opener closes
        local before = pick()
        assert.is_false(seq(H, "move1")) -- never opened: its line is not walked in melee
        assert.are.equal(1, before.judgement) -- Seal of Command only after it (the queue's forecast casts it first)
        assert.is_true((before.seal_of_command or 99) > 1)
        H.ctl.now = H.ctl.now + 0.3
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-j", 20271)
        assert.is_truthy(pick().seal_of_command)
    end)

    -- Review Focus 8 (decision 10, R7): after the first main-hand swing the opener is spent; knocked back out of range,
    -- no move_to_melee line returns (each needs its window, closed for the fight), with Movement ON or OFF, and the
    -- ranged pick is the main list's Judgement (shown out of range: the client's tint).
    it("after the first main-hand swing, back at 20 yd, shows no move_to_melee line", function()
        local H, pick = world(3)
        H.ctl.now = H.ctl.now + 0.5
        H.Fire("PLAYER_SWING", 3.6, 0)
        pick()
        pick() -- past the swing's first 0.1 s (the Judgement line's swing guard, wowsims's WF guard)
        H.ctl.distance.target = 20
        local on, off = both(H, pick)
        assert.are.same({ false, false }, { seq(H, "move1"), seq(H, "move2") })
        assert.are.same({ true, true }, { on.judgement ~= nil, off.judgement ~= nil })
    end)
end)

-- L237/L238: in a dungeon the client hides the target's creature type; Exorcism's 879 ranks (Undead and Demon only)
-- then fall to the client's range answer, a plain nil on a target the spell cannot hit. Asked by the known rank.
describe("Exorcism's 879 ranks with the creature type hidden", function()
    local SECRET = require("Game.State.helpers.fake_api").SECRET

    it("are refused on a plain nil range answer, usable on true; the type decides once known", function()
        local H = headless.new({
            character = {
                class = "PALADIN",
                classID = 2,
                specID = 1486,
                level = 60,
                known = { 879, 5614, 5615, 10312, 10313, 10314 },
                power = { type = 0, token = "MANA", max = 5000 },
                speed = { 3.6 },
            },
            pack = "Retribution (wowsims.com)",
        })
        assert.are.same({}, H.loadErrors)
        assert.are.equal(10314, H.ns.VirtualState.KnownID(879)) -- the facade asks the client by the known rank
        H.ctl.level.target, H.ctl.distance.target, H.ctl.creature.target = 60, 3, SECRET
        H.ctl.ranges[10314] = { 0, 0 } -- the client's plain nil
        H.Fire("PLAYER_TARGET_CHANGED")
        local t = H.ctl.now
        local function usable()
            t = t + 0.2
            H.ctl.now = t
            assert.is_true(headless.cycle(H, t))
            return { H.Hekili.State:IsUsable("exorcism") }
        end
        assert.are.same({ false, "creature type unknown; range nil: wrong target type" }, usable())
        H.ctl.creature.target = "undead"
        assert.are.same({ true }, usable())
        H.ctl.creature.target = SECRET
        H.ctl.ranges[10314] = { 0, 30 } -- in range: true
        assert.are.same({ true }, usable())
        assert.are.same({}, H.errors)
    end)

    -- L1142: Holy Wrath (Undead and Demons) is self-centred, so its own range answer is nil on every target (L187).
    -- Its type is confirmed by the range answer of a known 879 (Undead/Demon) Exorcism rank; with none known, or with a
    -- 415068 rank (any target, so its answer confirms nothing), it waits for a plain type. 3 yd from the target.
    local function paladin(known)
        local H = headless.new({
            character = {
                class = "PALADIN",
                classID = 2,
                specID = 1486,
                level = 60,
                known = known,
                power = { type = 0, token = "MANA", max = 5000 },
                speed = { 3.6 },
            },
            pack = "Retribution (wowsims.com)",
        })
        assert.are.same({}, H.loadErrors)
        H.ctl.level.target, H.ctl.distance.target = 60, 3
        H.ctl.ranges[10318] = { 0, 0 } -- self-centred: the client's plain nil
        H.Fire("PLAYER_TARGET_CHANGED")
        local t = H.ctl.now
        return H,
            function(creature)
                H.ctl.creature.target = creature
                t = t + 0.2
                H.ctl.now = t
                assert.is_true(headless.cycle(H, t))
                return { H.Hekili.State:IsUsable("holy_wrath") }
            end
    end
    local UNDEAD_RANKS = { 879, 5614, 5615, 10312, 10313, 10314, 10318 }
    local NIL = { false, "creature type unknown; range nil: wrong target type" }

    it("Holy Wrath: a plain type decides in the open world; no target refuses it", function()
        local H, usable = paladin(UNDEAD_RANKS)
        assert.are.same({ true }, usable("undead"))
        assert.are.same({ true }, usable("demon"))
        assert.are.same({ false, "target's creature type not in usable_on" }, usable("humanoid"))
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        H.ctl.exists.target = false
        assert.are.same({ false, "usable_on: no attackable target" }, usable("unknown"))
        assert.is_true(H.Hekili.State.combat > 0)
        assert.are.same({}, H.errors)
    end)

    it("Holy Wrath's check allocates nothing: restricted, Exorcism true or nil, no 879 rank known", function()
        for _, c in ipairs({ { UNDEAD_RANKS, { 0, 30 } }, { UNDEAD_RANKS, { 0, 0 } }, { { 2812, 10318 } } }) do
            local H, usable = paladin(c[1])
            H.ctl.guid.target, H.ctl.ranges[10314] = SECRET, c[2]
            usable(SECRET)
            local st = H.Hekili.State
            st:IsUsable("holy_wrath")
            local d = alloc.bytes(function()
                st:IsUsable("holy_wrath")
            end, 50)
            assert.are.equal(0, d, #c[1])
        end
    end)

    it("Holy Wrath restricted (type and GUID secret): the known 879 Exorcism rank's range answer decides", function()
        local H, usable = paladin(UNDEAD_RANKS)
        H.ctl.guid.target = SECRET
        H.ctl.ranges[10314] = { 0, 30 } -- Exorcism: true (an Undead or Demon target)
        assert.are.same({ true }, usable(SECRET))
        H.ctl.ranges[10314] = { 0, 2 } -- false: a valid type, out of reach
        assert.are.same({ true }, usable(SECRET))
        H.ctl.ranges[10314] = { 0, 0 } -- nil: a type Exorcism cannot hit
        assert.are.same(NIL, usable(SECRET))
        assert.are.same(NIL, usable("undead")) -- a plain type read under the restriction is not trusted
        H.ctl.ranges[10314], H.ctl.distance.target = nil, SECRET
        assert.are.same({ false, "creature type unknown; range secret: unconfirmed" }, usable(SECRET))
        H.ctl.distance.target = 3
        H.ctl.guid.target = "Creature-1" -- the target-swap poll in the open world: type plainly unknown
        H.ctl.ranges[10314] = { 0, 30 }
        assert.are.same({ true }, usable("unknown"))
        assert.are.same({}, H.errors)
    end)

    it("Holy Wrath restricted with no 879 Exorcism rank known, or a 415068 rank known: refused", function()
        for _, known in ipairs({ { 2812, 10318 }, { 879, 5614, 10314, 415068, 10318 } }) do
            local H, usable = paladin(known)
            H.ctl.guid.target = SECRET
            for _, q in ipairs(known) do
                H.ctl.ranges[q] = q ~= 10318 and { 0, 30 } or { 0, 0 } -- every Exorcism rank answers true
            end
            assert.are.same(NIL, usable(SECRET), #known)
            H.ctl.guid.target = "Creature-1" -- open world: the plain type decides
            assert.are.same({ true }, usable("undead"), #known)
            assert.are.same({}, H.errors)
        end
    end)

    -- L1160 (owner: "All Exorcism ranks"): the 415068 ranks hit any type, but need an attackable living target too.
    it("Exorcism's 415068 ranks: any type, but no target, a friendly or a dead one refuses them", function()
        local H, usable = paladin({ 879, 10314, 415068, 415073 })
        local function exorcism(creature)
            usable(creature)
            return { H.Hekili.State:IsUsable("exorcism") }
        end
        local NO_TARGET = { false, "usable_on: no attackable target" }
        H.ctl.ranges[415073] = { 0, 30 }
        assert.are.same({ true }, exorcism("humanoid"))
        assert.are.same({ true }, exorcism("undead"))
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        H.ctl.exists.target = false
        assert.are.same(NO_TARGET, exorcism("unknown"))
        H.ctl.exists.target, H.ctl.friendly.target = true, true
        assert.are.same(NO_TARGET, exorcism("humanoid"))
        H.ctl.friendly.target, H.ctl.dead.target = nil, true
        assert.are.same(NO_TARGET, exorcism("humanoid"))
        H.ctl.dead.target, H.ctl.guid.target = nil, SECRET -- restricted: the range answer decides
        assert.are.same({ true }, exorcism(SECRET))
        H.ctl.ranges[415073] = { 0, 0 }
        assert.are.same({ false, "range nil: not a valid target" }, exorcism(SECRET))
        assert.are.same({}, H.errors)
    end)

    it("Holy Wrath's range is its 20 yd radius", function()
        local H = paladin(UNDEAD_RANKS)
        assert.are.equal(20, H.Hekili.Class.abilities.holy_wrath.range)
    end)
end)

-- L138 (ENG-3 Part 3): Hammer of Wrath's span (the target at or under 20%) is the client's usability flip, no window
-- (ledger L158: the belief's target health already reads the same answer through `healthGate`). Pinned here: the
-- forecast sees the span past now, the cooldown still gates it, a rebuild keeps it, the flip back ends it.
describe("Forever Retribution Hammer of Wrath's span (L138, L158)", function()
    local HOW = 24239 -- the top rank: the world knows every rank
    it("is the usability flip: seen by the forecast, gated by the cooldown, kept by a rebuild", function()
        local C = require("Forever.helpers.paladin_world").Retribution
        local H = headless.new({ character = C.character(), pack = C.PACK })
        assert.are.same({}, H.loadErrors)
        local S = H.Hekili.State
        H.ctl.inRange.target, H.ctl.level.target, H.ctl.distance.target = true, 60, 5
        H.Fire("PLAYER_TARGET_CHANGED")
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        local t = H.ctl.now
        local function at(dt)
            t = t + dt
            H.ctl.now = t
            assert.is_true(headless.cycle(H, t))
            S.reset("Primary", true)
        end
        at(0.2)
        assert.is_false((S:IsUsable("hammer_of_wrath"))) -- over 20%: the client says no
        H.ctl.usable[HOW] = { true, false }
        H.Fire("SPELL_UPDATE_USABLE")
        at(0.2)
        assert.is_true((S:IsUsable("hammer_of_wrath")))
        S.advance(5) -- the forecast past now: the span holds (a target's health never rises)
        assert.is_true((S:IsUsable("hammer_of_wrath")))
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", HOW) -- our cast: its own 6 s cooldown still gates it
        local SECRET = require("Game.State.helpers.fake_api").SECRET
        H.ctl.cooldown[HOW] = { isActive = true, isOnGCD = false, startTime = SECRET, duration = SECRET }
        H.Fire("SPELL_UPDATE_COOLDOWN")
        at(0.2)
        assert.is_true((S:IsUsable("hammer_of_wrath")))
        assert.is_true(S.cooldown.hammer_of_wrath.remains > 5)
        assert.is_false(S.cooldown.hammer_of_wrath.ready)
        H.Hekili:SpecializationChanged() -- a rebuild: nothing of the span lives in the pack
        at(0.2)
        assert.is_true((S:IsUsable("hammer_of_wrath")))
        H.ctl.usable[HOW] = nil -- a new target over 20%: the flip back ends it
        H.Fire("SPELL_UPDATE_USABLE")
        at(0.2)
        assert.is_false((S:IsUsable("hammer_of_wrath")))
        assert.are.same({}, H.errors)
    end)
end)

-- PAL-120 fix 1 (review I1, M1): Shield Specialization's chains live in belief windows, so a rebuild in combat (a
-- priority switch) forgets the last return; the next block must not credit lo until 3 s + the spread from the rebuild.
describe("Shield Specialization through the engine", function()
    it("credits lo at a block, then none at a block 1 s after a rebuild in combat", function()
        local H = headless.new({
            character = {
                class = "PALADIN",
                classID = 2,
                specID = 1486,
                level = 60,
                known = { 20271 },
                talents = { [20150] = 2 },
                power = { type = 0, token = "MANA", max = 2500 },
                speed = { 2.7 },
                items = { [17] = { 18168, "Force Reactive Disk", "INVTYPE_SHIELD" } },
            },
            pack = "Retribution (wowsims.com)",
        })
        assert.are.same({}, H.loadErrors)
        local VS = H.ns.VirtualState
        local t = H.ctl.now
        local function at(dt)
            t = t + dt
            H.ctl.now = t
            assert.is_true(headless.cycle(H, t))
        end
        -- a plain read of 1000, then secret as on Forever in combat, so a return shows under the maximum
        local function read()
            H.ctl.power[0] = 1000
            at(0.1)
            H.ctl.power[0] = nil
        end
        read()
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        at(0.1) -- the pull's Drain (live, a frame later)
        -- what one block on us books on mana's lo, read at the block's own instant
        local function block()
            local lo = VS.Power(0, t).lo
            H.Fire("UNIT_COMBAT", "player", "BLOCK", "", 0, 1)
            at(0)
            return VS.Power(0, t).lo - lo
        end
        at(5)
        assert.are.equal(100, block()) -- 2500 x 4%, 5 s after the pull
        at(4)
        H.Hekili:SpecializationChanged()
        read() -- the rebuild forgot the pool too
        at(0.9)
        assert.are.equal(0, block()) -- 1 s after the rebuild: a return just before it may still run
        at(3.3)
        assert.are.equal(100, block())
        assert.are.same({}, H.errors)
    end)
end)
