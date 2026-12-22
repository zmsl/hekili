-- tests/Forever/rogue_spec.lua: the Forever Rogue class file's registrations against the Forever DB2 (build
-- 1.60.1.70338, wowdb), loaded headless through the recording stand-in (helpers/load_druid.lua with Rogue.lua), its
-- handlers and `now` lines, the focus lines' conditions, and the class through the real engine (headless.lua): every
-- `now` in VirtualState's context, and the weapon-enchant pseudo-auras (negative IDs) through the engine's event
-- handlers (the Day 1-2 residual). What Hekili does with the rest is verified in game (the checkpoint list).
local ld = require("Forever.helpers.load_druid")
local headless = require("Game.harness.headless")

local FILE = "src/Hekili_Rogue/Rogue.lua"

-- key = { spell IDs in rank order, energy cost with every talent at rank 0, cooldown, gcd }, from the DB2 (`wowdb
-- spell <name>`): the cooldown is the larger of RecoveryTime and CategoryRecoveryTime; gcd "totem" for the 1.0 s
-- StartRecoveryTime, "off" where it is 0.
local KIT = {
    sinister_strike = { { 1752, 1757, 1758, 1759, 1760, 8621, 11293, 11294 }, 45, 0, "totem" },
    backstab = { { 53, 2589, 2590, 2591, 8721, 11279, 11280, 11281, 25300 }, 60, 0, "totem" },
    eviscerate = { { 2098, 6760, 6761, 6762, 8623, 8624, 11299, 11300, 31016 }, 35, 0, "totem" },
    slice_and_dice = { { 5171, 6774 }, 25, 0, "totem" },
    rupture = { { 1943, 8639, 8640, 11273, 11274, 11275 }, 25, 0, "totem" },
    expose_armor = { { 8647, 8649, 8650, 11197, 11198 }, 25, 0, "totem" },
    kick = { { 1766, 1767, 1768, 1769 }, 25, 10, "totem" },
    riposte = { { 14251 }, 10, 6, "off" }, -- off the GCD (DB2); owner R70: on the Combat priority, in the parry window
    ambush = { { 8676, 8724, 8725, 11267, 11268, 11269 }, 60, 0, "totem" },
    garrote = { { 703, 8631, 8632, 8633, 11289, 11290 }, 50, 0, "totem" },
    mutilate = { { 399956, 1241582, 1241584 }, 60, 0, "totem" },
    hemorrhage = { { 16511 }, 35, 0, "totem" },
    ghostly_strike = { { 14278 }, 40, 20, "totem" },
    shank = { { 1329283, 1329549 }, 5, 10, "totem" },
    death_mark = { { 1316709, 1325756, 1325757, 1325758 }, 25, 10, "totem" },
    adrenaline_rush = { { 13750 }, 0, 300, "totem" },
    blade_flurry = { { 13877 }, 25, 120, "totem" },
    cold_blood = { { 14177 }, 0, 180, "off" },
    premeditation = { { 14183 }, 0, 120, "off" },
    preparation = { { 14185 }, 0, 600, "totem" },
    vanish = { { 1856, 1857, 1285372 }, 0, 300, "off" },
    stealth = { { 1784, 1785, 1786, 1787 }, 0, 10, "off" },
    -- the manual-press abilities (pin spells_auto_gen.go Powers, cooldowns, GCDMs; Distract's 1.5 s is "spell")
    feint = { { 1966, 6768, 8637, 11303, 25302 }, 20, 10, "totem" },
    gouge = { { 1776, 1777, 8629, 11285, 11286 }, 45, 10, "totem" },
    kidney_shot = { { 408, 8643 }, 25, 20, "totem" },
    cheap_shot = { { 1833 }, 60, 0, "totem" },
    sap = { { 6770, 2070, 11297 }, 65, 0, "totem" },
    blind = { { 2094 }, 30, 300, "totem" },
    evasion = { { 5277 }, 0, 300, "off" },
    sprint = { { 2983, 8696, 11305 }, 0, 300, "off" },
    distract = { { 1725 }, 30, 30, "spell" },
    redirect = { { 438040 }, 0, 10, "off" },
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

describe("Forever Rogue", function()
    local w, e

    before_each(function()
        w = ld.load(nil, FILE, "ROGUE")
        e = ld.env(w)
    end)

    it("refunds 80% of an avoided ability's energy where wowsims does, per ability", function()
        assert.are.equal(0.8, w.resources[3].meta.refundOnAvoid)
        local yes = {}
        for key, a in pairs(w.abilities) do
            if a.refundOnAvoid then
                yes[#yes + 1] = key
            end
        end
        table.sort(yes)
        assert.are.same({
            "ambush",
            "backstab",
            "death_mark",
            "eviscerate",
            "expose_armor",
            "feint",
            "garrote",
            "ghostly_strike",
            "hemorrhage",
            "kick",
            "mutilate",
            "rupture",
            "sinister_strike",
        }, yes)
    end)

    it("registers the kit with the DB2's ranks, costs, cooldowns and GCDs, and the two poison reminders", function()
        local n = 0
        for key, a in pairs(w.abilities) do
            if a.item then
                assert.is_true(key == "instant_poison" or key == "deadly_poison", key)
            else
                n = n + 1
                local want = assert(KIT[key], "unexpected ability " .. key)
                assert.are.same(want[1], idsOf(a), key)
                assert.are.same(
                    { want[2], want[3], want[4] },
                    { ld.run(a.spend, e) or 0, ld.run(a.cooldown, e), a.gcd },
                    key
                )
                assert.are.equal("function", type(a.known), key)
            end
        end
        assert.are.equal(32, n)
        assert.are.same({ 8928, 8927, 8926, 6950, 6949, 6947 }, w.abilities.instant_poison.items)
        assert.are.same({ 20844, 8985, 8984, 2893, 2892 }, w.abilities.deadly_poison.items)
        assert.are.equal("cooldowns", w.abilities.vanish.toggle) -- the native Cooldowns toggle (APL usability audit B)
        assert.are.equal("ROGUE", w.class)
        assert.is_nil(w.options)
    end)

    it("places every talent in a tree (wowsims/forever's logs place the re-pin's new ones)", function()
        local n = { [0] = 0, 0, 0, 0 }
        for _, t in pairs(w.talents) do
            n[t[1]] = n[t[1]] + 1
        end
        assert.are.same({ [0] = 0, 17, 19, 18 }, n) -- Forever's tree (trees/rogue.json)
    end)

    it("models the talent-modified costs, floored at 0", function()
        e.talent = rank(2)
        local function at(key)
            return ld.run(w.abilities[key].spend, e)
        end
        -- Dirty Deeds -10 a rank; Flawless Execution -15 (one rank); Improved Expose Armor {-5, -10} and Efficient
        -- Strikes {-3, -5} by rank, the latter on Sinister Strike and Hemorrhage (the logs: 40 and 30 at 2/2;
        -- wowsims/forever 4b0030a44b)
        local keys = { "sinister_strike", "eviscerate", "expose_armor", "garrote", "hemorrhage" }
        local function all()
            local out = {}
            for i, k in ipairs(keys) do
                out[i] = at(k)
            end
            return out
        end
        assert.are.same({ 40, 5, 15, 30, 30 }, all()) -- Eviscerate: rank 2 is past Flawless Execution's max (1)
        e.talent = rank(1) -- RL5: no rank past a talent's max
        assert.are.same({ 42, 20, 20, 40, 32 }, all())
    end)

    it("makes Shank an energy strike with Flash of Steel's curve, Venom's buff, and no combo point", function()
        local a = w.abilities.shank
        assert.are.same({ 5, 10 }, { ld.run(a.spend, e), ld.run(a.cooldown, e) })
        e.talent = rank(5)
        assert.are.equal(8, ld.run(a.cooldown, e)) -- 10 s - 0.4 s a rank
        for _, field in ipairs({ "now", "handler" }) do
            for _, known in ipairs({ { 1329283 }, { 1329283, 1329549 } }) do
                w.game.known = {}
                for _, id in ipairs(known) do
                    w.game.known[id] = true
                end
                local env = ld.env(w)
                env.talent = rank(5)
                ld.run(a[field], env)
                -- 15 (rank 1) or 25 (rank 2) energy, +3 a Flash of Steel rank; Boot Knife at 5/5 (certain) +2 combo points
                assert.are.same({
                    { (#known == 2 and 25 or 15) + 15, "energy" },
                    { 2, "combo_points" },
                }, env.gained, field)
                assert.are.same({ "venom", "boot_knife" }, env.applied, field) -- Boot Knife's finisher discount at 5/5
            end
        end
        w.game.known = { [1329283] = true }
        local env = ld.env(w)
        env.talent = rank(0)
        ld.run(a.now, env)
        assert.are.same({ { 15, "energy" } }, env.gained)
        assert.are.same({}, env.applied)
    end)

    -- (rows-1 re-review R1) Premeditation opens no ticket (startsCombat false): with no `now` the belief never booked its
    -- +2, so the client's plain read of them proved an avoided builder's landing (Families/Now.lua point fact)
    it("books Premeditation's 2 combo points in its `now`, as its handler does", function()
        local a = w.abilities.premeditation
        for _, field in ipairs({ "now", "handler" }) do
            local env = ld.env(w)
            ld.run(a[field], env)
            assert.are.same({ { 2, "combo_points" } }, env.gained, field)
        end
    end)

    it("gives Shank's 2 combo points only at Boot Knife 5/5 (the chance at ranks 1-4 is not modelled)", function()
        local a = w.abilities.shank
        w.game.known = { [1329283] = true }
        for _, field in ipairs({ "now", "handler" }) do
            for n = 0, 5 do
                local env = ld.env(w)
                env.talent = rank(n)
                ld.run(a[field], env)
                local cp = 0
                for _, g in ipairs(env.gained) do
                    cp = cp + (g[2] == "combo_points" and g[1] or 0)
                end
                assert.are.equal(n >= 5 and 2 or 0, cp, field .. " at rank " .. n)
            end
        end
    end)

    -- Boot Knife's buff (1329285, build 71309 hotfix; wowsims 2ba0dc8425 shank.go, EV-0263): Shank's proc puts a 10 s,
    -- one-charge -10 flat energy discount on the next finisher (mask {0: 0x3E0000, 2: 4}: Eviscerate, Slice and Dice,
    -- Expose Armor, Rupture, Kidney Shot, Death Mark), the charge going with the finisher's cast, landed or not.
    it("puts Boot Knife's one-charge -10 energy finisher discount up with Shank's points at 5/5", function()
        assert.are.same({ 1329285, 10, 1 }, {
            w.auras.boot_knife.id,
            w.auras.boot_knife.duration,
            w.auras.boot_knife.max_stack,
        })
        local m
        for _, c in ipairs(w.costMods) do
            m = c.aura == "boot_knife" and c or m
        end
        assert.is_truthy(m)
        assert.are.same({ -10, 1 }, { m.flat, m.charges })
        local scoped = {}
        for _, id in ipairs(m.spells) do
            scoped[id] = true
        end
        for _, key in ipairs({ "eviscerate", "slice_and_dice", "expose_armor", "rupture", "kidney_shot", "death_mark" }) do
            assert.is_true(scoped[w.abilities[key].id] == true, key)
        end
        for _, key in ipairs({ "shank", "mutilate", "hemorrhage", "ghostly_strike", "garrote" }) do
            assert.is_nil(scoped[w.abilities[key].id], key)
        end
        w.game.known = { [1329283] = true }
        for _, field in ipairs({ "now", "handler" }) do
            for n = 0, 5 do
                local env = ld.env(w)
                env.talent = rank(n)
                ld.run(w.abilities.shank[field], env)
                local up = false
                for _, k in ipairs(env.applied) do
                    up = up or k == "boot_knife"
                end
                assert.are.equal(n >= 5, up, field .. " at rank " .. n)
            end
        end
    end)

    -- Remorseless (14143, the talent's triggered buff: 20 s, one charge; wowsims talents_assassination.go:52-75): the
    -- next strike crits. Observed only: nothing here hears the kill that opens it.
    it("registers Remorseless (14143: 20 s, one charge)", function()
        local a = w.auras.remorseless
        assert.are.same({ 14143, 20, 1 }, { a.id, a.duration, a.max_stack })
    end)

    it("registers Poised (1328826) with a one-charge flat cost mod over the class-set mask", function()
        assert.are.same({ 1328826, 3600, 1 }, { w.auras.poised.id, w.auras.poised.duration, w.auras.poised.max_stack })
        assert.are.equal(2, #w.costMods) -- Poised's and Boot Knife's (below)
        local m = w.costMods[1]
        assert.are.same({ "poised", -10, 1 }, { m.aura, m.flat, m.charges })
        -- every kit ability the mask covers is scoped by its rank-1 ID; Shank, Death Mark, Vanish are out of it
        local scoped = {}
        for _, id in ipairs(m.spells) do
            scoped[id] = true
        end
        local covered = {
            "ambush",
            "backstab",
            "blade_flurry",
            "eviscerate",
            "expose_armor",
            "garrote",
            "ghostly_strike",
            "hemorrhage",
            "kick",
            "mutilate",
            "riposte",
            "rupture",
            "sinister_strike",
            "slice_and_dice",
        }
        for _, key in ipairs(covered) do
            assert.is_true(scoped[w.abilities[key].id] == true, key)
        end
        for _, key in ipairs({ "shank", "death_mark", "vanish", "premeditation" }) do
            assert.is_nil(scoped[w.abilities[key].id], key)
        end
    end)

    it("adds Composure's 5 / 10 to Poised's discount in the covered costs, only while the aura is up", function()
        local function cost(key, composure, up)
            local env = ld.env(w)
            env.talent = rank(composure)
            env.buff = setmetatable({ poised = { up = up } }, {
                __index = function()
                    return { up = false }
                end,
            })
            return ld.run(w.abilities[key].spend, env)
        end
        -- Blade Flurry 25: the cost mod takes its 10 on top (at Composure 2/2: 5, the Combat log's 110 -> 105)
        assert.are.equal(25, cost("blade_flurry", 0, true))
        assert.are.equal(20, cost("blade_flurry", 1, true))
        assert.are.equal(15, cost("blade_flurry", 2, true))
        assert.are.equal(25, cost("blade_flurry", 2, false)) -- no aura, no talent share
        assert.are.equal(0, cost("riposte", 2, true)) -- floored at 0
    end)

    -- Relentless Strikes (14179, rank curve {4..20} % a point, 14181's 25 energy): the expectation, chance x points x 25
    -- owner 2026-11-18 (L1397) and 2026-11-25: a random resource proc is never an expected gain; the energy is counted
    -- only when certain (4% a point x rank: rank 5 at 5 points), in the sim's `handler` and the belief's `now` alike
    it("gives Relentless Strikes's energy only when its chance is 100%, on every finisher in its mask", function()
        local function gain(key, cp, n, field)
            local env = ld.env(w)
            env.talent = rank(n)
            env.combo_points.current = cp
            ld.run(w.abilities[key][field], env)
            return env.gained[1] and env.gained[1][1] or 0
        end
        -- the sim's `handler` and the belief's `now` both pay it
        for _, field in ipairs({ "handler", "now" }) do
            for _, key in ipairs({
                "eviscerate",
                "expose_armor",
                "rupture",
                "slice_and_dice",
                "death_mark",
                "kidney_shot",
            }) do
                local at = key .. " " .. field
                assert.are.equal(0, gain(key, 5, 0, field), at)
                assert.are.equal(0, gain(key, 3, 2, field), at) -- 24%: a random proc
                assert.are.equal(0, gain(key, 1, 1, field), at)
                assert.are.equal(25, gain(key, 5, 5, field), at)
                assert.are.equal(0, gain(key, 5, 3, field), at) -- 12% a point x 5 points: 60%
                assert.are.equal(0, gain(key, 4, 5, field), at) -- 80%
            end
        end
    end)

    -- Bonescythe Armor 4-piece (set 524, 28812 Head Rush; wowsims a4bb3482df sim/rogue/item_sets.go): a Backstab, Sinister
    -- Strike or Hemorrhage crit restores 5 energy. A crit is a chance, so the belief's `now` only may gain it (owner L1397,
    -- CHANCE) and the sim's `handler` books nothing.
    it("lets Bonescythe's 4-piece crit energy be a chance gain on Backstab, Sinister Strike and Hemorrhage", function()
        for _, key in ipairs({ "backstab", "sinister_strike", "hemorrhage" }) do
            for _, pieces in ipairs({ 0, 4 }) do
                for _, field in ipairs({ "now", "handler" }) do
                    local env = ld.env(w)
                    env.talent = rank(0)
                    env.may = {}
                    if field == "now" then -- the belief's verb (Families/Now.lua); the sim's state has none
                        function env.mayGain(n, resource)
                            table.insert(env.may, { n, resource })
                        end
                    end
                    env.set_bonus = setmetatable({}, {
                        __index = function(_, k)
                            return k == "bonescythe_4pc" and (pieces >= 4 and 1 or 0) or 0
                        end,
                    })
                    ld.run(w.abilities[key][field], env)
                    local at = key .. " " .. field .. " " .. pieces
                    assert.are.same({ { 1, "combo_points" } }, env.gained, at)
                    local want = (field == "now" and pieces >= 4) and { { 5, "energy" } } or {}
                    assert.are.same(want, env.may, at)
                end
            end
        end
        -- the set's nine pieces (wowsims a4bb3482df assets/database/db.json, setId 524)
        assert.are.same({ { "bonescythe", 22476, 22477, 22478, 22479, 22480, 22481, 22482, 22483, 23060 } }, w.gear)
    end)

    it("applies Elusiveness, Endurance and Camouflage to the cooldowns they name", function()
        local function cd(key, k, n)
            local env = ld.env(w)
            env.talent = setmetatable({ [k] = { rank = n, enabled = n > 0 } }, { __index = rank(0) })
            return ld.run(w.abilities[key].cooldown, env)
        end
        for n, want in ipairs({ 255, 210 }) do -- Elusiveness 13981: -45 / -90 s on Vanish and Blind
            assert.are.equal(want, cd("vanish", "elusiveness", n))
            assert.are.equal(want, cd("blind", "elusiveness", n))
        end
        for n, want in ipairs({ 210, 120 }) do -- Endurance 13742: -30 / -60 % on Sprint and Evasion
            assert.are.equal(want, cd("sprint", "endurance", n))
            assert.are.equal(want, cd("evasion", "endurance", n))
        end
        for n, want in ipairs({ 8, 6, 4 }) do -- Camouflage 13975's second effect: -2 s a rank on Stealth
            assert.are.equal(want, cd("stealth", "camouflage", n))
        end
        -- the runHandler hook: a combat-starting press out of Stealth starts Stealth's cooldown, Camouflage's too
        for n, want in pairs({ [0] = 10, 8, 6, 4 }) do
            local env = ld.env(w)
            env.talent = setmetatable({ camouflage = { rank = n, enabled = n > 0 } }, { __index = rank(0) })
            env.buff = setmetatable({ stealth = { up = true } }, {
                __index = function()
                    return { up = false }
                end,
            })
            env.class = { abilities = { sap = { startsCombat = true } } }
            ld.run(w.hooks.runHandler, env, "sap")
            assert.are.same({ { "stealth", want } }, env.cooldowns, "camouflage " .. n)
        end
    end)

    -- Preparation (owner, ledger L854): every other Rogue ability's cooldown, the set taken from the pack's own tables
    it("finishes every other Rogue cooldown on Preparation, Evasion and Sprint among them", function()
        local set = {}
        for _, key in ipairs(w.abilities.preparation.resets) do
            set[key] = true
        end
        for _, key in ipairs({ "evasion", "sprint", "vanish", "kick", "cold_blood", "kidney_shot", "gouge", "blind" }) do
            assert.is_true(set[key], key)
        end
        for _, key in ipairs({ "feint", "distract", "stealth", "shank", "riposte", "adrenaline_rush", "premeditation" }) do
            assert.is_true(set[key], key)
        end
        for _, key in ipairs({ "preparation", "instant_poison", "deadly_poison", "eviscerate", "sap" }) do
            assert.is_nil(set[key], key) -- itself, the poisons (items), and the cooldown-less
        end
        for _, field in ipairs({ "now", "handler" }) do
            local env = ld.env(w)
            env.cooldowns = { { "evasion", 120 }, { "sprint", 120 } } -- both on cooldown
            ld.run(w.abilities.preparation[field], env)
            local at = {}
            for _, c in ipairs(env.cooldowns) do
                at[c[1]] = c[2]
            end
            assert.are.same({ 0, 0 }, { at.evasion, at.sprint }, field) -- both ready
        end
    end)

    it("prices Dirty Tricks on Sap and Blind and Dirty Deeds on Cheap Shot, Composure joining them", function()
        local function cost(key, k, n, poised)
            local env = ld.env(w)
            env.talent = setmetatable({ [k] = { rank = n, enabled = n > 0 } }, { __index = rank(0) })
            env.buff = setmetatable({ poised = { up = poised } }, {
                __index = function()
                    return { up = false }
                end,
            })
            return ld.run(w.abilities[key].spend, env)
        end
        assert.are.equal(65, cost("sap", "dirty_tricks", 0))
        assert.are.equal(48.75, cost("sap", "dirty_tricks", 1))
        assert.are.equal(32.5, cost("sap", "dirty_tricks", 2))
        assert.are.equal(30, cost("blind", "dirty_tricks", 0))
        assert.are.equal(22.5, cost("blind", "dirty_tricks", 1))
        assert.are.equal(15, cost("blind", "dirty_tricks", 2))
        -- stealthed at full energy (Poised up), Dirty Tricks 2: wowsims takes the flat -10 before the -50% (core/spell.go
        -- 1056-1058), 27.5; `spend` returns 37.5 and the core's Poised cost mod (-10, asserted above) takes it to 27.5
        assert.are.equal(27.5, cost("sap", "dirty_tricks", 2, true) - 10)
        assert.are.equal(10, cost("blind", "dirty_tricks", 2, true) - 10) -- (30 - 10) x 0.5
        assert.are.equal(60, cost("cheap_shot", "dirty_deeds", 0))
        assert.are.equal(50, cost("cheap_shot", "dirty_deeds", 1))
        assert.are.equal(40, cost("cheap_shot", "dirty_deeds", 2))
        assert.are.equal(45, cost("gouge", "composure", 0, true)) -- Poised's -10 is the cost mod's, not `spend`'s
        assert.are.equal(40, cost("gouge", "composure", 1, true)) -- Composure 1 adds its 5 while Poised is up
    end)

    it("models the manual-press abilities' combo points, auras and stealth rules", function()
        local function run(key, field, cp)
            local env = ld.env(w)
            env.combo_points.current = cp or 0
            ld.run(w.abilities[key][field], env)
            return env
        end
        assert.are.same({ { 1, "combo_points" } }, run("gouge", "handler").gained)
        assert.are.same({ { 2, "combo_points" } }, run("cheap_shot", "handler").gained)
        assert.are.same({ { 3, "combo_points" } }, run("kidney_shot", "handler", 3).spent)
        assert.are.same({}, run("kidney_shot", "now", 3).spent)
        e.combo_points.current = 0
        assert.is_false((ld.run(w.abilities.kidney_shot.usable, e)))
        assert.is_false(w.abilities.kidney_shot.ladder)
        for _, key in ipairs({ "cheap_shot", "sap" }) do
            local env = ld.env(w)
            assert.is_false((ld.run(w.abilities[key].usable, env)), key)
            env.buff = setmetatable({ stealth = { up = true } }, { __index = ld.env(w).buff })
            assert.is_true((ld.run(w.abilities[key].usable, env)), key)
        end
        for _, key in ipairs({ "feint", "gouge", "kidney_shot", "cheap_shot", "sap", "blind" }) do
            assert.are.same({ "stealth", "vanish" }, run(key, "now", 1).removed, key)
        end
        assert.is_true(w.abilities.feint.refundOnAvoid)
        -- the player auras carry the BUFF's spell ID, the one the Cooldown Manager links (the leaf maps by aura id)
        assert.are.same({ 2983, 15 }, { w.auras.sprint.id, w.auras.sprint.duration })
        assert.are.same({ 8696, 11305 }, w.auras.sprint.copy)
        assert.are.same({ 5277, 15 }, { w.auras.evasion.id, w.auras.evasion.duration })
        -- the owner's Cooldown Manager export links these (tests/Forever/cdm_map_spec.lua on cdm-fixture closes them)
        assert.are.same({ 1324474, 1324475, 408, 8643 }, idsOf(w.auras.kidney_shot))
        assert.are.same({ 1324482, 1324483, 1324484 }, idsOf(w.auras.sap))
        assert.are.same({ 1324477, 2094 }, idsOf(w.auras.blind))
        assert.are.same({ 1324481, 1776, 1777, 8629, 11285, 11286 }, idsOf(w.auras.gouge))
        assert.are.same({ 1966, 6768, 8637, 11303, 25302 }, idsOf(w.auras.feint))
        assert.are.same({ 1324485 }, idsOf(w.auras.silenced_kick))
        assert.are.same({ 1725 }, idsOf(w.auras.distract))
        assert.are.same({ 1833 }, idsOf(w.auras.cheap_shot))
        assert.are.same({ 14143, 14144 }, idsOf(w.auras.remorseless))
        for _, key in ipairs({ "sprint", "evasion" }) do
            assert.are.same({ key }, run(key, "handler").applied, key)
            assert.are.same({ key }, run(key, "now").applied, key)
        end
        -- Poised covers the seven class-set abilities among them (mask bits Feint, Gouge, Kidney, Cheap, Sap, Blind, Distract)
        local scoped = {}
        for _, id in ipairs(w.costMods[1].spells) do
            scoped[id] = true
        end
        for _, key in ipairs({ "feint", "gouge", "kidney_shot", "cheap_shot", "sap", "blind", "distract" }) do
            assert.is_true(scoped[w.abilities[key].id] == true, key)
        end
        for _, key in ipairs({ "sprint", "evasion", "redirect" }) do
            assert.is_nil(scoped[w.abilities[key].id], key)
        end
    end)

    it("makes Death Mark a finisher that marks the target for 6 s", function()
        assert.are.same({ 6, 1325758 }, { w.auras.death_mark.duration, w.auras.death_mark.id })
        assert.are.same({ 1325758, 1316709, 1325756, 1325757 }, idsOf(w.auras.death_mark))
        assert.is_true(w.abilities.death_mark.missable)
        assert.is_true(w.abilities.death_mark.refundOnAvoid)
    end)

    it("makes the finishers no ladder rungs, unusable without a combo point", function()
        for _, key in ipairs({ "eviscerate", "slice_and_dice", "rupture", "expose_armor", "death_mark" }) do
            local a = w.abilities[key]
            assert.is_false(a.ladder, key)
            e.combo_points.current = 0
            assert.is_false((ld.run(a.usable, e)), key)
            e.combo_points.current = 1
            assert.is_true((ld.run(a.usable, e)), key)
        end
        assert.is_nil(w.abilities.sinister_strike.ladder)
    end)

    it(
        "sets the finishers' durations by combo points; Relentless Strikes refunds 25 only at 5 ranks and 5 points",
        function()
            local function run(key, cp, field, talents)
                local env = ld.env(w)
                env.talent = talents or rank(0)
                env.combo_points.current = cp
                ld.run(w.abilities[key][field], env)
                return env
            end
            for _, field in ipairs({ "now", "handler" }) do
                local s = run("slice_and_dice", 1, field)
                assert.are.equal(9, s.durations.slice_and_dice, field)
                local rs5 = setmetatable({}, { -- Improved Slice and Dice 1, Relentless Strikes 5
                    __index = function(_, k)
                        local n = k == "relentless_strikes" and 5 or 1
                        return { rank = n, enabled = true }
                    end,
                })
                s = run("slice_and_dice", 5, field, rs5)
                assert.is_true(math.abs(s.durations.slice_and_dice - 21 * 1.15) < 1e-9, field)
                assert.are.same({ { 25, "energy" } }, s.gained, field)
                assert.are.same({}, run("slice_and_dice", 4, field, rs5).gained, field) -- 4 x 20%: a random proc
                assert.are.same({}, run("slice_and_dice", 5, field, rank(4)).gained, field) -- 5 x 16%
                assert.are.equal(16, run("rupture", 5, field).durations.rupture, field)
            end
            -- the sim spends the points; the belief's `now` declares the same spend for its spend fact (Families/Now.lua:
            -- a read showing them fallen proves the landing; its poll still reads them), each refunded finisher
            for _, key in ipairs({ "eviscerate", "expose_armor", "rupture", "death_mark" }) do
                assert.are.same({ { 3, "combo_points" } }, run(key, 3, "handler").spent, key)
                assert.are.same({ { 3, "combo_points" } }, run(key, 3, "now").spent, key)
            end
        end
    )

    -- Blood Splatter (1329256, DB2 effects: duration +9000 ms on Garrote's class mask 256, +6000 ms on Rupture's 1048576;
    -- wowsims's logs: Garrote 27 s in Assassination and Subtlety, a 3-point Rupture 18 s in Subtlety)
    it("lengthens Garrote by 9 s and Rupture by 6 s with Blood Splatter", function()
        local function run(key, cp, field, n)
            local env = ld.env(w)
            env.talent = rank(n)
            env.combo_points.current = cp
            ld.run(w.abilities[key][field], env)
            return env.durations
        end
        for _, field in ipairs({ "now", "handler" }) do
            assert.are.equal(18, run("garrote", 0, field, 0).garrote, field)
            assert.are.equal(27, run("garrote", 0, field, 1).garrote, field)
            assert.are.equal(12, run("rupture", 3, field, 0).rupture, field)
            assert.are.equal(18, run("rupture", 3, field, 1).rupture, field)
        end
    end)

    it("opens from Stealth, Vanish or a Ghostly Strike, the opener breaking them", function()
        local function usable(key, up)
            local env = ld.env(w)
            env.buff = setmetatable({}, {
                __index = function(_, k)
                    return { up = up[k] == true, remains = 0 }
                end,
            })
            return (ld.run(w.abilities[key].usable, env))
        end
        assert.is_false(usable("ambush", {}))
        assert.is_true(usable("ambush", { stealth = true }))
        assert.is_true(usable("ambush", { vanish = true }))
        assert.is_true(usable("ambush", { ghostly_strike_next = true }))
        assert.is_true(usable("garrote", { ghostly_strike_next = true }))
        assert.is_true(usable("garrote", { vanish = true }))
        ld.run(w.abilities.ambush.now, e)
        assert.are.same({ "stealth", "vanish", "ghostly_strike_next", "cold_blood" }, e.removed)
        assert.is_true(w.abilities.garrote.missable)
        assert.is_true(w.abilities.rupture.missable)
        assert.is_true(w.abilities.hemorrhage.missable)
        assert.is_true(w.auras.stealth.isStealthed and w.auras.vanish.isStealthed)
        assert.are.same({ 1784, 1785, 1786, 1787 }, idsOf(w.auras.stealth))
        assert.are.same({ 11327, 11329, 1856, 1857 }, idsOf(w.auras.vanish))
    end)

    it("gives the next Ambush or Garrote from a Ghostly Strike's cast, 7 s, one charge", function()
        assert.are.same({ 1329326, 7, 1 }, {
            w.auras.ghostly_strike_next.id,
            w.auras.ghostly_strike_next.duration,
            w.auras.ghostly_strike_next.max_stack,
        })
        for _, field in ipairs({ "now", "handler" }) do
            local env = ld.env(w)
            ld.run(w.abilities.ghostly_strike[field], env)
            assert.are.same({ "ghostly_strike", "ghostly_strike_next" }, env.applied, field)
        end
        e.removed = {}
        ld.run(w.abilities.garrote.now, e)
        assert.are.same({ "stealth", "vanish", "ghostly_strike_next" }, e.removed)
    end)

    -- L139: the window the client's usability answer opens (Riposte usable only in the 5 s after a parry).
    it("opens the Riposte window on the client's usability flip, 5 s, closing when it flips back", function()
        local win = w.windows.riposte
        assert.are.same({ 5, true, true }, { win.duration, win.close_on_false, win.reopen })
        local function evaluates(usable)
            w.game.usable[14251] = usable
            return win.evaluator()
        end
        assert.is_false(evaluates({ true, false })) -- no talent: not known
        w.game.known[14251] = true
        assert.is_false(evaluates({ false, false }))
        assert.is_true(evaluates({ true, false }))
        assert.is_true(evaluates({ false, true })) -- short only of energy: still the window
        assert.is_false(evaluates({ false, false }))
        -- the cast closes it, in the belief (now) and in the forecast (handler)
        for _, field in ipairs({ "now", "handler" }) do
            local env = ld.env(w)
            ld.run(w.abilities.riposte[field], env)
            assert.are.same({ "riposte" }, env.closed, field)
        end
    end)

    it("doubles energy regen while Adrenaline Rush is up (a regen mult), combo points and energy bare", function()
        assert.are.same({ 4, 3 }, w.order)
        assert.are.same({ adrenaline_rush = { aura = "adrenaline_rush", mult = 2 } }, w.resources[3].models)
        assert.are.equal(15, w.auras.adrenaline_rush.duration)
    end)

    it("reminds of poisons from the bags only, the sim enchanting the weapon", function()
        local ip = w.abilities.instant_poison
        -- buff consumables: under Potions, like the shared mana and energy ones (user, 2026-10-21)
        assert.are.same({ "potions", "potions" }, { ip.toggle, w.abilities.deadly_poison.toggle })
        assert.is_false((ld.run(ip.usable, e)))
        w.game.bags[8927] = 3
        assert.are.same({ true, 8927 }, { (ld.run(ip.usable, e)), (ip.item()) })
        ld.run(ip.handler, e)
        ld.run(w.abilities.deadly_poison.handler, e)
        assert.are.same({ "instant_poison", "main_hand_enchant", "deadly_poison", "off_hand_enchant" }, e.applied)
        -- 30 minutes and a 3 s cast (DB2 70707: Effect 360's 1800, the apply spells' cast_ms 3000; in-game check L37)
        for k, d in pairs(e.durations) do
            assert.are.equal(1800, d, k)
        end
        for _, k in ipairs({ "instant_poison", "deadly_poison" }) do
            local a = w.abilities[k]
            assert.are.same({ 3, true, k }, { a.cast, a.essential, a.nobuff }, k) -- upstream retail's
        end
    end)

    -- Enchant IDs: DB2 70707 SpellEffect.EffectMiscValue_0 of each apply spell's Effect 360, lowest rank first (weapon
    -- buffs review §1). Either hand: no `weaponEnchant`.
    it("declares the five poisons as weapon-enchant auras by their enchant IDs", function()
        local POISONS = {
            instant_poison = { 323, 324, 325, 623, 624, 625 },
            deadly_poison = { 7, 8, 626, 627, 2630 },
            crippling_poison = { 22, 603 },
            mind_numbing_poison = { 35, 23, 643 },
            wound_poison = { 703, 704, 705, 706 },
        }
        for k, ids in pairs(POISONS) do
            local a = assert(w.auras[k], k)
            assert.are.same({ ids, 1800 }, { a.enchants, a.duration }, k)
            assert.is_nil(rawget(a, "weaponEnchant"), k)
        end
    end)
end)

-- The wowsims.com packs (generated from wowsims/forever's Rogue APL: tools/wowsims/specs/rogue_*.lua).
describe("Forever Rogue priorities", function()
    local PACKS = { "Combat (wowsims.com)", "Assassination (wowsims.com)", "Subtlety (wowsims.com)" }
    local packs = {}
    setup(function()
        for _, p in ipairs(assert(loadfile("tools/make_pack.lua"))("lists", "rogue")) do
            packs[p.name] = p
        end
    end)

    local function line(pack, action)
        for i, e in ipairs(packs[pack].lists.default) do
            if e.action == action then
                return i, e
            end
        end
        error(pack .. ": no " .. action)
    end

    it("#puc keeps the class file's generated blocks in step with APLs/, one wowsims.com pack a spec", function()
        local mp = assert(loadfile("tools/make_pack.lua"))("lib")
        local f = assert(io.open(FILE))
        local src = f:read("*a")
        f:close()
        assert.are.equal(src, (mp.sync(src, mp.load("rogue"))))
        local names = {}
        for name in pairs(packs) do
            names[#names + 1] = name
        end
        table.sort(names)
        assert.are.same({ "Assassination (wowsims.com)", "Combat (wowsims.com)", "Subtlety (wowsims.com)" }, names)
    end)

    it("names only registered abilities, auras, talents and settings", function()
        local w = ld.load(nil, FILE, "ROGUE")
        -- the shared kit's (Hekili_Shared: an item and the races' racials), not the class file's
        local shared = { -- x4-racials: Stoneform and Shatter Curse in every pack
            thistle_tea = true,
            use_items = true, -- TRK-2
            blood_fury = true,
            eureka = true,
            elunes_light = true,
            berserking = true,
            stoneform = true,
            shatter_curse = true,
        }
        local kinds =
            { buff = w.auras, debuff = w.auras, talent = w.talents, settings = w.settings, action = w.abilities }
        local pe = require("Forever.helpers.pack_entries") -- a sequence's members walked too
        for name, p in pairs(packs) do
            for list, entries in pairs(p.lists) do
                for i, e in ipairs(pe.flat(entries)) do
                    local where = name .. " " .. list .. " " .. i
                    assert.is_true(
                        w.abilities[e.action] ~= nil
                            or shared[e.action]
                            or pe.LINE[e.action]
                            or pe.SHARED[e.action]
                            or e.action == "call_action_list", -- maintain_expose (Use Expose Armor, SET-D)
                        where .. ": " .. e.action
                    )
                    for kind, key in (e.criteria or ""):gmatch("(%a+)%.([%w_]+)") do
                        if kinds[kind] and not shared[key] and not pe.SHARED[key] then
                            assert.is_not_nil(kinds[kind][key], where .. ": no " .. kind .. " " .. key)
                        end
                    end
                end
            end
        end
    end)

    it("flags Slice and Dice at tier 1 in every pack, and Subtlety's Rupture", function()
        for _, name in ipairs(PACKS) do
            local _, snd = line(name, "slice_and_dice")
            assert.are.equal(1, snd.focus, name)
        end
        local _, r = line("Subtlety (wowsims.com)", "rupture")
        assert.are.equal(1, r.focus) -- Rupture 1 in every pack (focus_roles_spec.lua)
    end)
end)

-- Through the real engine (headless.lua): a Rogue who knows the whole kit.
describe("Forever Rogue through the engine", function()
    local H

    local function character()
        local w = ld.load(nil, FILE, "ROGUE")
        local known = {}
        for _, a in pairs(w.abilities) do
            if a.id then
                for _, id in ipairs(idsOf(a)) do
                    known[#known + 1] = id
                end
            end
        end
        return {
            class = "ROGUE",
            classID = 4,
            specID = 1488,
            level = 60,
            known = known,
            power = { type = 3, token = "ENERGY", max = 100 },
            speed = { 2.6, 1.8 },
        },
            w
    end

    before_each(function()
        H = headless.new({ character = character(), pack = "Combat (wowsims.com)" })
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

    -- Day 1-2 residual: the enchant pseudo-auras (negative IDs, Hekili_Shared) through the engine's aura and event
    -- handlers: the poison reminders' reads follow the out-of-combat enchant read, and the player's aura and cast
    -- events around them raise nothing.
    it("reads the weapon-enchant pseudo-auras the poison reminders name, through the event handlers", function()
        local S, auras = H.Hekili.State, H.Hekili.Class.auras
        assert.is_true(auras.main_hand_enchant.id < 0 and auras.off_hand_enchant.id < 0)
        local t = H.ctl.now + 1
        assert.is_true(headless.cycle(H, t))
        assert.are.same({ false, false }, { S.buff.main_hand_enchant.up, S.buff.off_hand_enchant.up })
        H.ctl.enchants[0] = {
            { hasEnchant = true, enchantType = 0, timeLeft = 1800000, charges = 0, enchantID = 7 },
        }
        H.Fire("WEAPON_ENCHANT_CHANGED")
        H.Fire("UNIT_AURA", "player")
        H.Fire("UNIT_INVENTORY_CHANGED", "player")
        t = t + 1
        assert.is_true(headless.cycle(H, t))
        assert.are.same({ true, false }, { S.buff.main_hand_enchant.up, S.buff.off_hand_enchant.up })
        assert.is_true(math.abs(S.buff.main_hand_enchant.remains - 1799) < 1.5)
        H.ctl.enchants[0] = nil
        H.Fire("WEAPON_ENCHANT_CHANGED")
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 1784) -- Stealth: an aura event path beside them
        H.Fire("UNIT_AURA", "player")
        t = t + 1
        assert.is_true(headless.cycle(H, t))
        assert.is_false(S.buff.main_hand_enchant.up)
        assert.are.same({}, H.errors)
        assert.are.same({}, headless.unexpected(H, "run"))
    end)

    -- Weapon buffs review §4.2: a poison's own aura follows its enchant ID on either hand, through the engine.
    it("reads buff.deadly_poison from its enchant ID on either hand, beside the slot pseudo-aura", function()
        local S, VS, I = H.Hekili.State, H.ns.VirtualState, H.ns.VirtualStateInternal
        local keys = {} -- every `enchants` aura is in both layers
        for _, rec in ipairs(I.def.auras) do
            if rec.enchants then
                keys[#keys + 1] = rec.key
                assert.is_not_nil(H.Hekili.Class.auras[rec.key], rec.key)
            end
        end
        table.sort(keys)
        assert.are.same(
            { "crippling_poison", "deadly_poison", "instant_poison", "mind_numbing_poison", "wound_poison" },
            keys
        )
        local DP = { hasEnchant = true, enchantType = 3, timeLeft = 1700000, charges = 40, enchantID = 2630 }
        local t = H.ctl.now + 1
        for slot, alias in pairs({ [0] = "main_hand_enchant", [1] = "off_hand_enchant" }) do
            H.ctl.enchants[0], H.ctl.enchants[1] = nil, nil
            H.ctl.enchants[slot] = { DP }
            H.Fire("WEAPON_ENCHANT_CHANGED")
            t = t + 1
            assert.is_true(headless.cycle(H, t))
            S.reset("Primary", true)
            assert.are.same(
                { true, true, false },
                { S.buff.deadly_poison.up, S.buff[alias].up, S.buff.instant_poison.up }
            )
            assert.is_true(
                math.abs(S.buff.deadly_poison.remains - (VS.Aura("player", S.buff.deadly_poison.id, t).est - t)) < 0.2
            )
        end
        H.ctl.enchants[1] = nil
        H.Fire("WEAPON_ENCHANT_CHANGED")
        t = t + 1
        assert.is_true(headless.cycle(H, t))
        S.reset("Primary", true)
        assert.is_false(S.buff.deadly_poison.up)
        assert.are.same({}, H.errors)
    end)

    -- Player report 1 (hotfix 0.8.6, L1239): Ghostly Strike's next-Garrote buff is its landing's; its `onAvoid` takes
    -- it back on our own dodged, parried or missed strike, so Garrote and Ambush stay unusable out of stealth.
    it("makes Garrote and Ambush usable after a landed Ghostly Strike, not after a missed one", function()
        local S, VS = H.Hekili.State, H.ns.VirtualState
        H.ctl.inRange.target, H.ctl.level.target, H.ctl.power[3] = true, 60, 100
        H.Fire("PLAYER_TARGET_CHANGED")
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        local t = H.ctl.now + 1
        assert.is_true(headless.cycle(H, t))
        local function strike(act)
            t = t + 25 -- past its 20 s cooldown and the last strike's 7 s buff
            H.ctl.now = t
            H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. t, 14278)
            H.Fire("UNIT_COMBAT", "target", act, "", act == "WOUND" and 100 or 0, 1)
            assert.is_true(headless.cycle(H, t + 0.1))
            S.reset("Primary", true)
            local up = VS.Aura("player", 1329326, t + 0.1) ~= nil
            return up, (S:IsUsable("garrote")), (S:IsUsable("ambush"))
        end
        assert.are.same({ true, true, true }, { strike("WOUND") })
        for _, act in ipairs({ "DODGE", "PARRY", "MISS" }) do
            assert.are.same({ false, false, false }, { strike(act) }, act)
        end
        assert.are.same({}, H.errors)
    end)
end)

-- L90: combo points are bound to one target (owner probes 2026-11-06, memory forever-combo-points-plain). The pool
-- (UnitPower 4) survives a swap; only GetComboPoints("player", "target") is usable. The sim's combo_points.current and
-- the belief's value are the same number at every step (the sim reads the belief through Facade.UnitPower).
describe("Forever Rogue combo points on the current target (L90)", function()
    local POINTS = 4
    local H, S, VS, t

    before_each(function()
        local C = require("Forever.helpers.rogue_world").Combat
        H = headless.new({ character = C.character(), pack = C.PACK })
        assert.are.same({}, H.loadErrors)
        S, VS = H.Hekili.State, H.ns.VirtualState
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.ctl.power[3] = 100
        H.Fire("PLAYER_TARGET_CHANGED")
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        t = H.ctl.now
    end)

    -- The client's pool and its answer for the current target (nil: the pool), an optional event, one refresh; the
    -- sim's value after a reset, checked equal to the belief's.
    local function at(pool, usable, swapTo)
        H.ctl.power[POINTS], H.ctl.comboPoints.target = pool, usable
        if swapTo then
            H.ctl.guid.target = swapTo
            H.Fire("PLAYER_TARGET_CHANGED")
            H.Fire("PLAYER_TARGET_CHANGED") -- twice per swap, as the client fires it
        else
            H.Fire("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
        end
        t = t + 0.2
        assert(headless.cycle(H, t))
        S.reset("Primary", true)
        assert.are.equal(VS.Power(POINTS, t).est, S.combo_points.current) -- parity: belief and sim
        return S.combo_points.current
    end

    it("refuses a finisher on a target with 0 usable points while the pool holds 4", function()
        assert.are.equal(0, at(4, 0, "Creature-B"))
        for _, key in ipairs({ "eviscerate", "slice_and_dice", "rupture" }) do
            assert.is_false((S:IsUsable(key)), key)
        end
        assert.are.equal(4, at(4, nil, "Creature-1")) -- back on the combo target
        assert.is_true((S:IsUsable("eviscerate")))
        assert.are.same({}, H.errors)
    end)

    it("follows the owner's probes: swap, swap back, a generator on another target", function()
        assert.are.equal(1, at(1, 1)) -- generator on A: pool 1, usable 1 (2026-11-06 20:58)
        assert.are.equal(0, at(1, 0, "Creature-B")) -- swap to B: 1 / 0
        assert.are.equal(1, at(1, 1, "Creature-1")) -- swap back to A: 1 / 1
        assert.are.equal(0, at(1, 0, "Creature-B"))
        assert.are.equal(1, at(1, 1)) -- generator on B: A's point gone, B's count starts at 1 (measured 2026-11-06)
        assert.are.equal(0, at(1, 0, "Creature-1")) -- A reads 0 on return
        assert.is_false((S:IsUsable("eviscerate"))) -- a finisher at 0 usable points fails in game (measured)
        assert.are.same({}, H.errors)
    end)

    -- L103: a generator on B at A's count moves the points with no power event; COMBO_TARGET_CHANGED forces the
    -- update (the belief's re-read: tests/Game/State/combo_target_spec.lua)
    it("forces an update at once on COMBO_TARGET_CHANGED", function()
        assert.are.equal(0, at(1, 0, "Creature-B"))
        H.ctl.comboPoints.target = 1
        local f = H.ns.EngineFrame
        f.criticalUpdate = false
        H.Fire("COMBO_TARGET_CHANGED")
        assert.is_true(f.criticalUpdate)
        t = t + 0.2
        assert(headless.cycle(H, t))
        S.reset("Primary", true)
        assert.are.equal(1, S.combo_points.current)
        assert.are.same({}, H.errors)
    end)

    it("reads 0 with no target and on a secret answer", function()
        assert.are.equal(0, at(3, false))
        assert.are.equal(0, at(3, require("Game.State.helpers.fake_api").SECRET))
        assert.are.same({}, H.errors)
    end)
end)

-- SPEND-HI (L2127, owner belief-range-is-a-range): Eviscerate declares its points' spend in `now` (the spend fact,
-- Families/Now.lua, RP-ROG part 2). Energy secret in combat as live: a dodge with the points kept is refunded 80% of
-- its cost at its success, so while the fact holds the row the truth must stay inside the belief's range: hi holds the
-- refund, lo does not pass it; landed (points fallen), no lift is left.
describe("Forever Rogue finisher held by the spend fact (SPEND-HI)", function()
    local POINTS, ENERGY = 4, 3
    local SECRET = require("Game.State.helpers.fake_api").SECRET
    local H, VS, I, t

    before_each(function()
        local C = require("Forever.helpers.rogue_world").Combat
        H = headless.new({ character = C.character(), pack = C.PACK })
        assert.are.same({}, H.loadErrors)
        VS, I = H.ns.VirtualState, H.ns.VirtualStateInternal
        H.ctl.inRange.target, H.ctl.level.target, H.ctl.power[ENERGY] = true, 60, 100
        H.ctl.power[POINTS], H.ctl.comboPoints.target = 3, 3
        H.Fire("PLAYER_TARGET_CHANGED")
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        t = H.ctl.now + 1
        H.Fire("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
        assert.is_true(headless.cycle(H, t)) -- plain reads before the cast: energy 100, 3 points
        H.ctl.power[ENERGY] = SECRET
    end)

    local function eviscerate(act, after)
        t = t + 1
        H.ctl.now = t
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. t, VS.KnownID(2098))
        if act then
            H.Fire("UNIT_COMBAT", "target", act, "", 0, 1)
        end
        H.ctl.power[POINTS], H.ctl.comboPoints.target = after, after
        H.Fire("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
        assert.is_true(headless.cycle(H, t + 0.1))
        local r = VS.Power(ENERGY, t + 0.1) -- a shared record: copied before the next cycle
        local p, inside = { lo = r.lo, est = r.est, hi = r.hi }, I.avoidsRun
        assert.is_true(headless.cycle(H, t + 0.5))
        assert.are.same({}, H.errors)
        return p, inside, I.avoidsRun
    end

    -- Eviscerate (20 of 100, 10 a second): avoided, the truth at +0.1 s is 80 + 16 + 1 = 97; landed, 81
    it("dodged with its points kept: during the hold hi holds the refunded truth, lo and est do not take it", function()
        local p, inside, after = eviscerate("DODGE", 3)
        assert.are.same({ 0, 1 }, { inside, after })
        assert.is_true(
            p.hi >= 97 - 1e-6 and p.lo <= 97,
            ("lo %.2f est %.2f hi %.2f, truth 97"):format(p.lo, p.est, p.hi)
        )
        assert.is_true(math.abs(p.est - 81) < 0.2, ("est %.2f: no refund yet"):format(p.est))
    end)
    it("dodged in its frame with its points fallen: landed, hi as with no row (no lift left)", function()
        local p, inside, after = eviscerate("DODGE", 0)
        assert.are.same({ 0, 0 }, { inside, after })
        assert.is_true(p.hi < 81.2 and p.lo <= 81, ("lo %.2f hi %.2f, truth 81 (no row: 81.10)"):format(p.lo, p.hi))
    end)
end)

-- (TIF-B fix round 2) Sinister Strike dodged with no row of its own: only the point that never came tells it, and
-- another remembered mob's death 0.1 s after the cast must not end that check: the 80% back is in the belief's energy.
describe("Forever Rogue builder dodged while another mob dies (TIF-B)", function()
    for _, w in ipairs({ { "A", "the open world" }, { "C", "a dungeon" } }) do
        it("the refund is booked at the missing point, " .. w[2], function()
            local mw = require("Forever.helpers.map_world")
            local C = require("Forever.helpers.rogue_world").Combat
            local H = mw.new(w[1], { character = C.character(), pack = C.PACK })
            local ctl, VS = H.ctl, H.ns.VirtualState
            if w[1] == "A" then
                ctl.combat = true
                H.Fire("PLAYER_REGEN_DISABLED")
            end
            ctl.power[3], ctl.power[4], ctl.comboPoints.target = 100, 2, 2
            local t = ctl.now
            local function cycle(dt)
                t = t + dt
                assert.is_true(headless.cycle(H, t))
            end
            mw.plate(H, 1)
            mw.plate(H, 2)
            for m = 2, 1, -1 do -- mob 2 is remembered, mob 1 is the target
                mw.target(H, m)
                cycle(0.5)
            end
            ctl.power[3] = mw.SECRET
            local cost = H.Hekili.State.action.sinister_strike.cost
            assert.is_true(cost >= 35)
            t = t + 0.5
            ctl.now = t
            local castT = t
            H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ss", VS.KnownID(1752))
            cycle(0.05)
            assert.is_true(VS.Power(3, t).est < 100 - cost + 1, "paid")
            ctl.dead.nameplate2 = true
            H.Fire("UNIT_DIED", ctl.guid.nameplate2)
            cycle(0.05)
            cycle(0.3)
            local r, truth = VS.Power(3, t), 100 - 0.2 * cost + 10 * (t - castT)
            local msg = ("%.2f s: lo %.2f est %.2f hi %.2f, truth %.2f"):format(t - castT, r.lo, r.est, r.hi, truth)
            assert.is_true(math.abs(r.est - truth) < 0.5 and r.lo <= truth and r.hi >= truth, msg)
            assert.are.equal(2, VS.Power(4, t).est)
            assert.are.same({}, H.errors)
        end)
    end
end)

-- SPEND-LO (L2153, owner belief-range-is-a-range): the floor's mirror. Assassination's Relentless Strikes 5/5 at 5
-- points books 25 energy in a finisher's `now`, a gain only its landing gives; an avoided Rupture (25) gives back only
-- 20. While the spend fact holds the row, lo must not carry the 5 the avoid takes back over its refund; landed, it does.
-- The loops cannot show it (Combat and Subtlety have no Relentless Strikes, Assassination finishes at 3-4 points).
describe("Forever Rogue gaining finisher held by the spend fact (SPEND-LO)", function()
    local POINTS, ENERGY = 4, 3
    local SECRET = require("Game.State.helpers.fake_api").SECRET
    local H, VS, I, t

    before_each(function()
        local C = require("Forever.helpers.rogue_world").Assassination
        H = headless.new({ character = C.character(), pack = C.PACK })
        assert.are.same({}, H.loadErrors)
        VS, I = H.ns.VirtualState, H.ns.VirtualStateInternal
        H.ctl.inRange.target, H.ctl.level.target, H.ctl.power[ENERGY] = true, 60, 60
        H.ctl.power[POINTS], H.ctl.comboPoints.target = 5, 5
        H.Fire("PLAYER_TARGET_CHANGED")
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        t = H.ctl.now + 1
        H.Fire("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
        assert.is_true(headless.cycle(H, t)) -- plain reads before the cast: energy 60, 5 points
        H.ctl.power[ENERGY] = SECRET
    end)

    -- Rupture at t (energy secret), its row `act`, the points `after`; the range at +0.1 s (inside the hold) and the
    -- estimate at +0.5 s (decided)
    local function rupture(act, after)
        t = t + 1
        H.ctl.now = t
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. t, VS.KnownID(1943))
        if act then
            H.Fire("UNIT_COMBAT", "target", act, "", 0, 1)
        end
        H.ctl.power[POINTS], H.ctl.comboPoints.target = after, after
        H.Fire("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
        assert.is_true(headless.cycle(H, t + 0.1))
        local r = VS.Power(ENERGY, t + 0.1) -- a shared record: copied before the next cycle
        local p, inside = { lo = r.lo, est = r.est, hi = r.hi }, I.avoidsRun
        assert.is_true(headless.cycle(H, t + 0.5))
        p.decided = VS.Power(ENERGY, t + 0.5).est
        assert.are.same({}, H.errors)
        return p, inside, I.avoidsRun
    end

    -- energy 70 at the cast (60 read a second before, 10 a second): avoided, the truth at +0.1 s is 70 - 25 + 20 + 1 = 66
    -- (+0.5 s: 70); landed, 71 (+0.5 s: 75)
    it("dodged with its points kept: during the hold lo holds the refunded truth, without the gain", function()
        local p, inside, after = rupture("DODGE", 5)
        assert.are.same({ 0, 1 }, { inside, after })
        assert.is_true(
            p.lo <= 66 and p.lo > 64.5 and p.hi >= 66,
            ("lo %.2f est %.2f hi %.2f, truth 66"):format(p.lo, p.est, p.hi)
        )
        assert.is_true(math.abs(p.decided - 70) < 0.2, ("decided est %.2f, truth 70"):format(p.decided))
    end)
    it("landed (points fallen with a dodge row): lo keeps its gain", function()
        local p, inside, after = rupture("DODGE", 0)
        assert.are.same({ 0, 0 }, { inside, after })
        assert.is_true(p.lo > 69.5 and p.lo <= 71, ("lo %.2f est %.2f hi %.2f, truth 71"):format(p.lo, p.est, p.hi))
        assert.is_true(math.abs(p.decided - 75) < 0.2, ("decided est %.2f, truth 75"):format(p.decided))
    end)
end)

-- MAY-HI (L1852 (a), owner 2026-11-28: "lift hi by a chance gain's amount, top only, floor never; same rule as critMay"):
-- Assassination's Relentless Strikes 5/5 at 3 points is a 60% chance of 25 energy (Rogue.lua relentless: `mayGain`).
-- The belief's top takes the 25, est and lo none; the held row's top holds both outcomes without a second lift, and an
-- avoid (no landing, no proc) takes the lift back out.
describe("Forever Rogue finisher's chance gain lifts the top (MAY-HI)", function()
    local POINTS, ENERGY = 4, 3
    local SECRET = require("Game.State.helpers.fake_api").SECRET
    local H, VS, I, t

    before_each(function()
        local C = require("Forever.helpers.rogue_world").Assassination
        H = headless.new({ character = C.character(), pack = C.PACK })
        assert.are.same({}, H.loadErrors)
        VS, I = H.ns.VirtualState, H.ns.VirtualStateInternal
        H.ctl.inRange.target, H.ctl.level.target, H.ctl.power[ENERGY] = true, 60, 60
        H.ctl.power[POINTS], H.ctl.comboPoints.target = 3, 3
        H.Fire("PLAYER_TARGET_CHANGED")
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        t = H.ctl.now + 1
        H.Fire("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
        assert.is_true(headless.cycle(H, t)) -- plain reads before the cast: energy 60, 3 points
        H.ctl.power[ENERGY] = SECRET
    end)

    -- Rupture at t (energy secret), its row `act`, the points `after`; the range at +0.1 s and at +0.5 s
    local function rupture(act, after)
        t = t + 1
        H.ctl.now = t
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. t, VS.KnownID(1943))
        if act then
            H.Fire("UNIT_COMBAT", "target", act, "", 0, 1)
        end
        H.ctl.power[POINTS], H.ctl.comboPoints.target = after, after
        H.Fire("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
        assert.is_true(headless.cycle(H, t + 0.1))
        local r = VS.Power(ENERGY, t + 0.1) -- a shared record: copied before the next cycle
        local p = { lo = r.lo, est = r.est, hi = r.hi }
        assert.is_true(headless.cycle(H, t + 0.5))
        r = VS.Power(ENERGY, t + 0.5)
        local q = { lo = r.lo, est = r.est, hi = r.hi }
        assert.are.same({}, H.errors)
        return p, q, I.avoidsRun
    end
    local function show(p)
        return ("lo %.2f est %.2f hi %.2f"):format(p.lo, p.est, p.hi)
    end

    -- energy 70 at the cast (60 read a second before, 10 a second): landed, the truth at +0.1 s is 71 with the proc,
    -- 46 without it (+0.5 s: 75 / 50)
    it("landed: the top holds the proc's truth, est and lo book none", function()
        local p, q, avoids = rupture(nil, 0)
        assert.are.equal(0, avoids)
        assert.is_true(p.hi >= 71 and p.lo <= 46 and math.abs(p.est - 46) < 0.2, show(p) .. ", truth 46 or 71")
        assert.is_true(q.hi >= 75 and q.lo <= 50 and math.abs(q.est - 50) < 0.2, show(q) .. ", truth 50 or 75")
    end)
    -- avoided (points kept), the truth at +0.1 s is 70 - 25 + 20 + 1 = 66 (+0.5 s: 70): held, hi holds it and the
    -- landed proc's 71; decided, the lift is gone (no landing, no proc)
    it("dodged with its points kept: held, the top holds either outcome; decided, the lift is out", function()
        local p, q, avoids = rupture("DODGE", 3)
        assert.are.equal(1, avoids)
        assert.is_true(p.hi >= 71 and p.lo <= 66, show(p) .. ", truth 66 or 71")
        assert.is_true(q.hi >= 70 and q.hi < 72 and math.abs(q.est - 70) < 0.2, show(q) .. ", truth 70, no proc")
    end)
end)

-- Audit item 1: an Assassination Rogue whose energy rate never came plain (a /reload or a build in combat): the forecast
-- window must stay finite (the client raises on x/0, stock Lua gives inf). L576 bug 1: its rate is the pack's declared
-- 10 a second (wowsims energy.go:48-49) from the build, not 0.
describe("Forever Assassination with no plain energy rate", function()
    it("regenerates at the declared 10 a second and keeps every forecast window finite", function()
        local C = require("Forever.helpers.rogue_world").Assassination
        local H = headless.new({ character = C.character(), pack = C.PACK })
        assert.are.same({}, H.loadErrors)
        local S = H.Hekili.State
        local maxes, set = {}, S.SetConstraint
        S.SetConstraint = function(self, lo, hi)
            maxes[#maxes + 1] = hi
            return set(self, lo, hi)
        end
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        assert.is_true(headless.cycle(H, H.ctl.now + 0.5))
        S.SetConstraint = set
        assert.is_true(S.spec.assassination and true or false)
        assert.are.equal(10, S.energy.regen_combined)
        assert.is_true(#maxes > 0)
        for _, hi in ipairs(maxes) do
            assert.is_true(hi == nil or hi < math.huge, "window " .. tostring(hi))
        end
    end)
end)

-- dry-forecast (engine pass E3): the forecast window's stretch is pack data. Assassination declares `fillWindow =
-- "energy"`: every window (the slot's, the retry's, the resource forecast's horizon) reaches at least the time a full
-- bar takes at the combined rate, 0.01 + 100 / 10 here; Combat declares none and keeps its window.
describe("Forever Rogue forecast window", function()
    local function boot(name)
        local C = require("Forever.helpers.rogue_world")[name]
        local H = headless.new({ character = C.character(), pack = C.PACK })
        assert.are.same({}, H.loadErrors)
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        assert.is_true(headless.cycle(H, H.ctl.now + 0.5))
        return H.Hekili.State, H
    end

    it("stretches Assassination's to a full energy bar's regen, never below the display's own", function()
        local S = boot("Assassination")
        assert.are.equal("energy", S.spec.fillWindow)
        assert.are.equal(10, S.energy.regen_combined)
        assert.is_true(math.abs(S.ForecastWindow(5) - 10.01) < 1e-9)
        assert.are.equal(15, S.ForecastWindow(15))
    end)

    it("leaves Combat's as the display's own", function()
        local S = boot("Combat")
        assert.is_falsy(S.spec.fillWindow) -- state.spec answers false for a key it lacks
        assert.are.equal(5, S.ForecastWindow(5))
    end)

    -- dry-forecast review M7: a `fillWindow` naming no resource the class registers stretches nothing and never raises.
    it("ignores a fillWindow that names no registered resource", function()
        local S, H = boot("Assassination")
        S.spec.fillWindow = "runic_power"
        assert.are.equal(5, S.ForecastWindow(5))
        assert.is_true(headless.cycle(H, H.ctl.now + 0.5))
        assert.are.same({}, H.errors)
    end)
end)

-- L576 bug 2, the Rogue's Poised (1328826): a plain read that saw it up 20 ms before Sinister Strike does not keep the
-- charge the strike spent, so the next covered ability is not discounted again.
describe("Forever Rogue Poised under a read in the cast's frame", function()
    it("spends Poised at Sinister Strike, through the engine", function()
        local C = require("Forever.helpers.rogue_world").Combat
        local H = headless.new({ character = C.character(), pack = C.PACK })
        assert.are.same({}, H.loadErrors)
        local VS, I = H.ns.VirtualState, H.ns.VirtualStateInternal
        local t = H.ctl.now + 1
        I.Sources.Direct(VS.Obs.Read, t - 0.02, I.auras.bySpell[1328826], -1, I.ReadOf.Aura + I.AURA_STACK)
        H.ctl.now = t
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 1752)
        assert.is_true(headless.cycle(H, t + 0.1))
        assert.is_nil(VS.Aura("player", 1328826, t + 0.1))
        assert.are.same({}, H.errors)
    end)
end)

-- Shank rank 2 (user snapshot v0.8.0, level 46 Combat): Shank's ranks are two spells, the level-44 one superseding the
-- level-24 one, so once rank 2 is learned the client no longer knows 1329283 (the ability's `id`) and answers its
-- cooldown not active and its usability false. The core asks by `id`; the facade must ask the client by the known rank.
describe("Forever Rogue Shank after learning rank 2", function()
    local R1, R2 = 1329283, 1329549

    it("reads Shank's cooldown and usability by the known rank, not the superseded rank 1", function()
        local SECRET = require("Game.State.helpers.fake_api").SECRET
        local C = require("Forever.helpers.rogue_world").Combat
        local ch = C.character()
        for i = #ch.known, 1, -1 do -- a level-24 rogue: rank 1 only
            if ch.known[i] == R2 then
                table.remove(ch.known, i)
            end
        end
        local H = headless.new({ character = ch, pack = C.PACK })
        assert.are.same({}, H.loadErrors)
        local S, F = H.Hekili.State, H.ns.Facade
        H.ctl.inRange.target, H.ctl.level.target, H.ctl.power[3] = true, 60, 100
        H.Fire("PLAYER_TARGET_CHANGED")
        local t = H.ctl.now + 1
        assert.is_true(headless.cycle(H, t))
        -- level 44: rank 2 learned, superseding rank 1
        H.ctl.known[R1], H.ctl.known[R2] = nil, true
        H.Fire("SPELLS_CHANGED")
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        t = t + 1
        assert.is_true(headless.cycle(H, t))
        -- a Shank: the client's cooldown runs on the rank it cast (times secret in combat), rank 1 reads not active
        H.ctl.now = t
        H.ctl.cooldown[R2] = { isActive = true, isOnGCD = false, startTime = SECRET, duration = SECRET }
        H.ctl.usable[R2] = { true, false }
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", R2)
        H.Fire("SPELL_UPDATE_COOLDOWN")
        t = t + 1
        assert.is_true(headless.cycle(H, t))
        assert.is_true(F.C_Spell.GetSpellCooldown(R1).isActive)
        assert.is_true((F.C_Spell.IsSpellUsable(R1)))
        S.reset("Primary", true)
        assert.is_true(S.cooldown.shank.remains > 5, tostring(S.cooldown.shank.remains))
        assert.are.same({}, H.errors)
    end)

    -- The pack's own rank list (its knownRank memo, cleared at SPELLS_CHANGED): 15 energy at rank 1, 25 at rank 2.
    it("gives rank 2's energy in the sim's handler once rank 2 is learned", function()
        local C = require("Forever.helpers.rogue_world").Combat
        local ch = C.character()
        for i = #ch.known, 1, -1 do
            if ch.known[i] == R2 then
                table.remove(ch.known, i)
            end
        end
        local H = headless.new({ character = ch, pack = C.PACK })
        assert.are.same({}, H.loadErrors)
        local S, shank = H.Hekili.State, H.Hekili.Class.abilities.shank
        H.ctl.power[3] = 20 -- out of combat: plain, and room for the gain
        local t = H.ctl.now + 1
        local function gained()
            t = t + 1
            assert.is_true(headless.cycle(H, t))
            S.reset("Primary", true)
            local e0 = S.energy.current
            shank.handler()
            return S.energy.current - e0
        end
        local fos = 3 * S.talent.flash_of_steel.rank
        assert.are.equal(15 + fos, gained())
        H.ctl.known[R1], H.ctl.known[R2] = nil, true
        H.Fire("SPELLS_CHANGED")
        assert.are.equal(25 + fos, gained())
        assert.are.same({}, H.errors)
    end)
end)

-- L138 / L139 (ENG-3 Part 3): Riposte's span is a belief window on the client's usability flip (Rogue.lua), so the
-- forecast sees it, our cast spends it, a rebuild re-derives it, its own cooldown still gates it, and a yes that holds
-- past the 5 s (a second parry the client counts) opens it again a Drain later.
describe("Forever Combat Riposte's window (L138, L139)", function()
    local RIPOSTE = 14251
    it("is seen by the forecast, spent by the cast, re-derived by a rebuild and reopened by a held yes", function()
        local C = require("Forever.helpers.rogue_world").Combat
        local c = C.character()
        c.known[#c.known + 1] = RIPOSTE
        local H = headless.new({ character = c, pack = C.PACK })
        assert.are.same({}, H.loadErrors)
        local S, VS = H.Hekili.State, H.ns.VirtualState
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        local t = H.ctl.now
        local function at(dt)
            t = t + dt
            H.ctl.now = t
            H.Fire("SPELL_UPDATE_USABLE")
            assert.is_true(headless.cycle(H, t))
            S.reset("Primary", true)
        end
        at(0.2)
        assert.is_false(S.window.riposte.up)
        H.ctl.usable[RIPOSTE] = { true, false } -- a parry
        at(0.2)
        local t0 = t
        assert.are.same({ true, t0, t0 + 5, 0, 0 }, { VS.Window("riposte") })
        assert.is_true((S:IsUsable("riposte")))
        S.advance(5.1)
        assert.is_false((S:IsUsable("riposte"))) -- the forecast's copy runs out with the belief's
        at(5) -- the client still says yes past it: a second parry
        at(0.2)
        assert.are.same({ true, t, t + 5, 0, 0 }, { VS.Window("riposte") })
        H.Hekili:SpecializationChanged() -- a rebuild: re-derived from the flip
        at(0.2)
        assert.is_true((VS.Window("riposte")))
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", RIPOSTE)
        local SECRET = require("Game.State.helpers.fake_api").SECRET
        H.ctl.cooldown[RIPOSTE] = { isActive = true, isOnGCD = false, startTime = SECRET, duration = SECRET }
        H.Fire("SPELL_UPDATE_COOLDOWN")
        at(0.1)
        at(0.2) -- the client's yes lags the cast: spent
        assert.is_false((VS.Window("riposte")))
        assert.is_false((S:IsUsable("riposte")))
        H.ctl.usable[RIPOSTE] = nil
        at(0.2)
        H.ctl.usable[RIPOSTE] = { true, false } -- a new parry inside the cooldown
        at(0.2)
        assert.is_true((S:IsUsable("riposte")))
        assert.is_false(S.cooldown.riposte.ready) -- the span is open, the cooldown still gates it
        assert.are.same({}, H.errors)
    end)
end)

-- L2316 (low-resource-test-ruling 12-19): Thistle Tea's "energy is low" test reads the top of the range: on a wide
-- range (an unseen energize, a pull after a fight) it waits until the top is at its threshold, as wowsims's true value
-- would be.
describe("Forever Rogue Thistle Tea on a wide energy range (L2316)", function()
    it("fires with the top at its threshold, not on the floor alone", function()
        local C = require("Forever.helpers.rogue_world").Combat
        local H = headless.new({ character = C.character(), pack = C.PACK })
        assert.are.same({}, H.loadErrors)
        assert(headless.cycle(H, H.ctl.now + 0.2))
        local st, id = H.Hekili.State, nil
        for list, entries in pairs(H.Hekili.DB.profile.packs[C.PACK].lists) do
            for i, e in ipairs(entries) do
                if e.action == "thistle_tea" then
                    id = C.PACK .. ":" .. list .. ":" .. i
                end
            end
        end
        local function fires(lo, hi)
            st.reset("Primary", true)
            st.combat = st.now - 10
            st.energy.actual, st.energy.actual_lo, st.energy.actual_hi = lo, lo, hi
            st.forecastResources("energy") -- the reads come from the forecast's slices
            return H.Hekili.Scripts:CheckScript(assert(id, "no Thistle Tea line")) == true
        end
        assert.is_true(fires(12, 14), "the whole range under 15")
        assert.is_false(fires(12, 40), "the floor under 15, the top over it")
        assert.are.same({}, H.errors)
    end)
end)
