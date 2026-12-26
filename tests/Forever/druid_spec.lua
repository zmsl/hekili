-- tests/Forever/druid_spec.lua: the Forever Druid class file's registrations against the Forever DB2 (build
-- 1.60.1.70338, wowdb), loaded headless through a recording stand-in for Hekili (helpers/load_druid.lua), and its `now`
-- handlers run by VirtualState itself, in Families/Now.lua's strict context. What Hekili does with the rest is verified
-- in game (the plan's checkpoint).
local ld = require("Forever.helpers.load_druid")
local alloc = require("Game.State.helpers.alloc")
-- the project interpreter when bootstrapped, else the system one (as tools/list_api_reads.sh picks it)
local LUA = io.open(".lua/bin/lua") and ".lua/bin/lua" or "lua5.1"

-- key = { spell IDs in rank order, cost with every talent at rank 0 (a list: by rank; a percent of base mana as whole
-- mana at 60: the fraction x the mana meta's `base` 1244, floored), spendType, cooldown, gcd }, from the DB2: energy and mana costs as points, rage as the cost /
-- 10; the cooldown is the larger of RecoveryTime and CategoryRecoveryTime; gcd "totem" for the 1.0 s
-- StartRecoveryTime, "off" where it is 0 or has no row.
local KIT = {
    claw = { { 1082, 3029, 5201, 9849, 9850 }, 45, "energy", 0, "totem" },
    shred = { { 5221, 6800, 8992, 9829, 9830 }, 60, "energy", 0, "totem" },
    rake = { { 1822, 1823, 1824, 9904, 1289140 }, 40, "energy", 0, "totem" },
    rip = { { 1079, 9492, 9493, 9752, 9894, 9896, 1289141 }, 30, "energy", 0, "totem" },
    ferocious_bite = { { 1328618, 22568, 22827, 22828, 22829, 31018, 1289142 }, 35, "energy", 0, "totem" },
    ravage = { { 6785, 6787, 9866, 9867 }, 60, "energy", 0, "totem" },
    pounce = { { 9005, 9823, 9827 }, 50, "energy", 0, "totem" },
    cower = { { 8998, 9000, 9892 }, 20, "energy", 10, "totem" },
    prowl = { { 5215, 6783, 9913 }, 0, nil, 10, "off" },
    dash = { { 1850, 9821 }, 0, nil, 300, "off" },
    shifting_power = { { 1322605 }, 684, "mana", 8, "totem" }, -- hotfix 113554: 8 s (the DB2 70707 base file: 16)
    berserk = { { 417141 }, 0, nil, 180, "off" },
    cat_form = { { 768 }, 684, "mana", 0, "spell" },
    bear_form = { { 5487, 9634 }, 684, "mana", 0, "spell" },
    moonkin_form = { { 24858 }, 435, "mana", 0, "spell" },
    travel_form = { { 783 }, 248, "mana", 0, "spell" },
    aquatic_form = { { 1066 }, 248, "mana", 0, "spell" },
    maul = { { 6807, 6808, 6809, 8972, 9745, 9880, 9881 }, 15, "rage", 0, "off" },
    swipe_bear = { { 779, 780, 769, 9754, 9908 }, 20, "rage", 0, "spell" },
    primal_bite = { { 407995, 1238069, 1238070, 1238073 }, 20, "rage", 6, "spell" },
    lacerate = { { 1328617, 1328616, 414644, 1235826, 1235827 }, 15, "rage", 0, "spell" },
    demoralizing_roar = { { 99, 1735, 9490, 9747, 9898 }, 10, "rage", 0, "spell" },
    growl = { { 6795 }, 0, nil, 8, "off" },
    bash = { { 5211, 6798, 8983 }, 10, "rage", 60, "spell" },
    challenging_roar = { { 5209 }, 15, "rage", 600, "spell" },
    enrage = { { 5229 }, 0, nil, 60, "off" },
    frenzied_regeneration = { { 22842 }, 0, nil, 180, "spell" },
    feral_charge = { { 1238122, 16979 }, 5, "rage", 15, "off" },
    feral_charge_interrupt = { { 1238122, 16979 }, 5, "rage", 15, "off" },
    faerie_fire = { { 770, 778, 9749, 9907 }, { 55, 75, 95, 115 }, "mana", 0, "spell" },
    wrath = {
        { 5176, 5177, 5178, 5179, 5180, 6780, 8905, 9912 },
        { 10, 20, 40, 50, 70, 80, 100, 120 },
        "mana",
        0,
        "spell",
    },
    starfire = {
        { 2912, 8949, 8950, 8951, 9875, 9876, 25298 },
        { 95, 135, 180, 230, 275, 315, 340 },
        "mana",
        0,
        "spell",
    },
    moonfire = {
        { 8921, 8924, 8925, 8926, 8927, 8928, 8929, 9833, 9834, 9835 },
        { 25, 50, 75, 105, 150, 190, 235, 280, 325, 375 },
        "mana",
        0,
        "spell",
    },
    insect_swarm = { { 5570, 24974, 24975, 24976, 24977 }, { 45, 85, 100, 140, 160 }, "mana", 0, "spell" },
    hurricane = { { 16914, 17401, 17402 }, { 880, 1180, 1495 }, "mana", 0, "spell" },
    entangling_roots = { { 339, 1062, 5195, 5196, 9852, 9853 }, { 50, 65, 80, 95, 110, 125 }, "mana", 0, "spell" },
    innervate = { { 29166 }, 62, "mana", 360, "spell" },
    barkskin = { { 22812 }, 0, nil, 60, "spell" },
    natures_swiftness = { { 17116 }, 0, nil, 180, "off" },
    natures_grasp = { { 16689, 16810, 16811, 16812, 16813, 17329 }, { 50, 65, 80, 95, 110, 125 }, "mana", 60, "spell" },
    mark_of_the_wild = {
        { 1126, 5232, 6756, 5234, 8907, 9884, 9885 },
        { 20, 50, 100, 160, 240, 340, 445 },
        "mana",
        0,
        "spell",
    },
    gift_of_the_wild = { { 21849, 21850 }, { 900, 1200 }, "mana", 0, "spell" },
    thorns = { { 467, 782, 1075, 8914, 9756, 9910 }, { 35, 60, 105, 170, 240, 320 }, "mana", 0, "spell" },
    healing_touch = {
        { 5185, 5186, 5187, 5188, 5189, 6778, 8903, 9758, 9888, 9889, 25297 },
        { 25, 55, 110, 190, 280, 350, 425, 520, 630, 755, 840 },
        "mana",
        0,
        "spell",
    },
    regrowth = {
        { 8936, 8938, 8939, 8940, 8941, 9750, 9856, 9857, 9858 },
        { 70, 125, 170, 210, 250, 305, 370, 445, 525 },
        "mana",
        0,
        "spell",
    },
    rejuvenation = {
        { 774, 1058, 1430, 2090, 2091, 3627, 8910, 9839, 9840, 9841, 25299 },
        { 25, 40, 75, 105, 135, 160, 195, 235, 280, 335, 360 },
        "mana",
        0,
        "spell",
    },
    -- the manual-press Restoration kit and Cat Form's charge (wowsims pin spells_auto_gen.go)
    swiftmend = { { 18562 }, 248, "mana", 15, "spell" },
    wild_growth = { { 408120, 1238214, 1238215 }, { 550, 755, 1050 }, "mana", 6, "spell" },
    tranquility = { { 740, 8918, 9862, 9863 }, { 375, 505, 695, 925 }, "mana", 300, "spell" },
    rebirth = { { 20484, 20739, 20742, 20747, 20748 }, 1057, "mana", 1800, "spell" },
    hibernate = { { 2637, 18657, 18658 }, { 90, 120, 150 }, "mana", 0, "spell" },
    soothe_animal = { { 2908, 8955, 9901 }, { 50, 75, 100 }, "mana", 0, "spell" },
    abolish_poison = { { 2893 }, 199, "mana", 0, "spell" },
    cure_poison = { { 8946 }, 199, "mana", 0, "spell" },
    remove_curse = { { 2782 }, 124, "mana", 0, "spell" },
    revive = { { 1237951 }, 933, "mana", 0, "off" },
    feral_charge_cat = { { 414924 }, 0, nil, 30, "spell" },
}

-- The abilities whose cast changes the now-state beyond its declared cost, cooldown and GCD (spec §4).
local NOW = {
    "claw",
    "shred",
    "rake",
    "rip",
    "ferocious_bite",
    "ravage",
    "pounce",
    "prowl",
    "dash",
    "shifting_power",
    "natures_swiftness",
    "berserk",
    "cat_form",
    "bear_form",
    "moonkin_form",
    "travel_form",
    "aquatic_form",
    "lacerate",
    "demoralizing_roar",
    "growl",
    "bash",
    "challenging_roar",
    "enrage",
    "frenzied_regeneration",
    "feral_charge",
    "faerie_fire",
    "wrath",
    "healing_touch",
    "regrowth",
    "rebirth",
    "hibernate",
    "soothe_animal",
    "starfire",
    "moonfire",
    "insect_swarm",
    "entangling_roots",
    "innervate",
    "barkskin",
    "natures_grasp",
    "mark_of_the_wild",
    "gift_of_the_wild",
    "thorns",
    "hurricane",
    -- only the Wildheart proc's chance gain (`mayGain`): the casts below with no other `now` effect
    "rejuvenation",
    "swiftmend",
    "wild_growth",
    "tranquility",
    "abolish_poison",
    "cure_poison",
    "remove_curse",
    "revive",
}

-- The casts that roll the Wildheart / Feralheart proc (wowsims 4348258107 sim/common/forever/items_sets.go
-- wildheartEnergize, shared.SpellCastPPMTrigger, EV-0144): every spell that costs mana or deals damage or heals, but
-- no shapeshift (the five forms), no rage or energy spender and not Shifting Power.
local WILDHEART = {
    "abolish_poison",
    "cure_poison",
    "entangling_roots",
    "faerie_fire",
    "gift_of_the_wild",
    "healing_touch",
    "hibernate",
    "hurricane",
    "innervate",
    "insect_swarm",
    "mark_of_the_wild",
    "moonfire",
    "natures_grasp",
    "rebirth",
    "regrowth",
    "rejuvenation",
    "remove_curse",
    "revive",
    "soothe_animal",
    "starfire",
    "swiftmend",
    "thorns",
    "tranquility",
    "wild_growth",
    "wrath",
}

-- Clearcasting's covered abilities (spec §7), by rank 1's ID.
local COVERED = {
    8921,
    2912,
    5570,
    16914,
    5185,
    8936,
    774,
    1082,
    1822,
    5221,
    1079,
    1328618,
    9005,
    6785,
    779,
    6807,
    1328617,
    5211,
    1238122,
    339,
    467,
    16689,
    407995,
    99,
    740,
    18562,
    408120,
}

local function rank(n)
    return setmetatable({}, {
        __index = function()
            return { rank = n, enabled = n > 0 }
        end,
    })
end

local function idsOf(a)
    local ids = { a.id }
    for _, v in ipairs(a.copy or {}) do
        ids[#ids + 1] = v
    end
    return ids
end

local function near(want, got)
    assert.is_true(math.abs(got - want) < 1e-9, ("want %.4f, got %.4f"):format(want, got))
end

-- A declared mana cost as the engine prices it: a fraction is of the mana meta's `base`, floored (Spec.lua).
local function priced(w, c, spendType)
    if spendType == "mana" and c and c > 0 and c < 1 then
        return math.floor(c * w.resources[0].meta.base + 1e-6)
    end
    return c
end

-- A buff/debuff table whose named keys are up (with the given fields) and the rest down.
local function auras(up)
    return setmetatable(up, {
        __index = function()
            return { up = false, remains = 0, stack = 0, applied = 0 }
        end,
    })
end

describe("Forever Druid", function()
    local w

    before_each(function()
        w = ld.load()
    end)

    it(
        "registers the kit with the DB2's ranks, costs, cooldowns and GCDs, and no rune or Tiger's Fury spell",
        function()
            local e = ld.env(w)
            local n = 0
            for key, a in pairs(w.abilities) do
                n = n + 1
                local want = KIT[key]
                e.buff.bear_form = nil -- a previous ability's form (feral_charge, below) must not leak: pairs order differs per VM
                assert.is_not_nil(want, "unexpected ability " .. key)
                assert.are.same(want[1], idsOf(a), key)
                local cd, gcd = ld.run(a.cooldown, e), ld.run(a.gcd, e) -- caster form's (Faerie Fire's gcd is a function)
                assert.are.same({ want[3], want[4], want[5] }, { a.spendType, cd, gcd }, key)
                assert.are.equal("function", type(a.known), key)
                if type(want[2]) == "table" then
                    for r, cost in ipairs(want[2]) do -- the cost of each rank, as the spellbook learns it
                        w.game.known[want[1][r]] = true
                        assert.are.equal(cost, priced(w, ld.run(a.spend, e), a.spendType), key .. " rank " .. r)
                    end
                else
                    e.buff.bear_form = (key == "feral_charge" or key == "feral_charge_interrupt") and { up = true }
                        or nil -- its cost is Bear Form's only
                    assert.are.equal(want[2], priced(w, ld.run(a.spend, e), a.spendType) or 0, key)
                end
            end
            assert.are.equal(57, n)
            local stale = { tigers_fury = true }
            for _, id in ipairs({
                5217,
                417045,
                407988,
                417157,
                414684,
                439748,
                408124,
                408247,
                410176,
                411128,
            }) do
                stale[id] = true
            end
            for key, a in pairs(w.abilities) do
                assert.is_nil(stale[key], key)
                for _, id in ipairs(idsOf(a)) do
                    assert.is_nil(stale[id], key .. " " .. id)
                end
            end
            assert.is_true(w.abilities.maul.onNextSwing)
            assert.are.same({ true, 10 }, { w.abilities.hurricane.channeled, w.abilities.hurricane.cast })
            -- Wrath's cast at its top rank (the cost loop above learned every rank)
            assert.are.same({ 2, 3.5, 2 }, {
                ld.run(w.abilities.wrath.cast, e),
                ld.run(w.abilities.starfire.cast, e),
                ld.run(w.abilities.regrowth.cast, e),
            })
        end
    )

    it("models the talent-modified costs from rank 1's value x the rank, floored at 0", function()
        local e = ld.env(w)
        e.talent = rank(2)
        local function at(key)
            return ld.run(w.abilities[key].spend, e)
        end
        -- Ferocity -1 a rank; Shredding Attacks -6 a rank on Shred, -1 on Lacerate (wowsims's log: Cost = 13 at 2/3;
        -- the DB2 text reads 6, checkpoint Q12)
        assert.are.same(
            { 43, 38, 13, 18, 18, 48, 13 },
            { at("claw"), at("rake"), at("maul"), at("swipe_bear"), at("primal_bite"), at("shred"), at("lacerate") }
        )
        -- Natural Shapeshifter -10% a rank on the forms and Shifting Power: a fraction of the base mana as declared;
        -- its cut is a cost modifier on the rounded whole (percent_cost_order_spec.lua)
        for key, cost in pairs({
            cat_form = 0.55,
            bear_form = 0.55,
            shifting_power = 0.55,
            moonkin_form = 0.35,
            travel_form = 0.2,
            aquatic_form = 0.2,
        }) do
            near(cost, at(key))
        end
        -- at 60 of the base mana, 1244 (wowsims's log: Shifting Power and Cat Form 684 = 55%, Innervate 62 = 5%)
        assert.are.equal(1244, w.resources[0].meta.base)
        local function mana(key)
            return priced(w, at(key), "mana")
        end
        -- the uncut whole prices at rank 2 (the cut is a cost modifier: percent_cost_order_spec.lua prices it by rank)
        assert.are.same({ 684, 435 }, { mana("shifting_power"), mana("moonkin_form") })
        e.talent = rank(0)
        assert.are.same({ 684, 684, 62 }, { mana("shifting_power"), mana("cat_form"), mana("innervate") })
        e.talent = rank(2)
        assert.are.same(
            { 8, 1.3 },
            { ld.run(w.abilities.shifting_power.cooldown, e), ld.run(w.abilities.wrath.cast, e) }
        )
        e.talent = rank(5)
        assert.are.same({ 40, 10, 30 }, { at("claw"), at("lacerate"), at("shred") })
    end)

    it(
        "cuts the Balance spells' mana by Moonglow and Wrath's by Improved Wrath (wowsims's log at 3/3 and 5/5)",
        function()
            local e = ld.env(w)
            e.talent = setmetatable({ moonglow = { rank = 3 }, improved_wrath = { rank = 5 } }, {
                __index = function()
                    return { rank = 0, enabled = false }
                end,
            })
            for _, id in ipairs({ 9912, 9835, 25298, 24977 }) do
                w.game.known[id] = true
            end
            -- DB2 16845 -25% and 16814 -50% at the full ranks; wowsims: Wrath 45, Moonfire 281.25, Starfire 255, IS 120
            assert.are.same({ 45, 281.25, 255, 120 }, {
                ld.run(w.abilities.wrath.spend, e),
                ld.run(w.abilities.moonfire.spend, e),
                ld.run(w.abilities.starfire.spend, e),
                ld.run(w.abilities.insect_swarm.spend, e),
            })
            -- below 3/3 wowsims's ladder (spells_auto_gen.go 16845: -8, -17, -25), not pro rata: Moonfire's 375
            for r, want in ipairs({ 345, 311.25 }) do
                e.talent.moonglow.rank = r
                assert.is_near(want, ld.run(w.abilities.moonfire.spend, e), 1e-9)
            end
            -- a cast of a lower rank pays that rank (the belief's `cast_id` at the success, I.CostAtCast): wowsims's
            -- Balance casts Starfire rank 6 (9876) on purpose, 315 x 0.75 = 236.25 in its log; the top rank's 255 else
            e.talent.moonglow.rank = 3
            local paid = {}
            for i, id in ipairs({ 9876, 25298, 0 }) do
                e.cast_id = id
                paid[i] = ld.run(w.abilities.starfire.spend, e)
            end
            assert.are.same({ 236.25, 255, 255 }, paid)
        end
    )

    it(
        "takes 0.5 s off Shifting Power's cooldown with the Howling Idol's aura (DB2 1291059 -500 ms, wowsims's test)",
        function()
            local e = ld.env(w)
            e.talent = rank(0) -- hotfix 113554: 8 s untalented (Improved Shifting Power removed)
            assert.are.equal(8, ld.run(w.abilities.shifting_power.cooldown, e))
            e.buff = auras({ howling_idol = { up = true } })
            assert.are.equal(7.5, ld.run(w.abilities.shifting_power.cooldown, e))
        end
    )

    it("ends Primal Bite's cooldown on Berserk and gives it none under Berserk (DB2 417141)", function()
        local e = ld.env(w)
        assert.are.equal(6, ld.run(w.abilities.primal_bite.cooldown, e)) -- no Berserk: the 6 s stands
        ld.run(w.abilities.berserk.handler, e)
        ld.run(w.abilities.berserk.now, e)
        assert.are.same({ { "primal_bite", 0 }, { "primal_bite", 0 } }, e.cooldowns) -- the sim's and the belief's
        e.buff = auras({ berserk = { up = true } })
        assert.are.equal(0, ld.run(w.abilities.primal_bite.cooldown, e))
    end)

    it("puts Barkskin and Frenzied Regeneration under the defensives toggle", function()
        assert.are.same(
            { "defensives", "defensives" },
            { w.abilities.barkskin.toggle, w.abilities.frenzied_regeneration.toggle }
        )
    end)

    it(
        "gates every ability on the form it needs, Ravage and Pounce on Prowl, Faerie Fire free only in Cat or Bear",
        function()
            local a = w.abilities
            local gates = {
                cat_form = {
                    "claw",
                    "shred",
                    "rake",
                    "rip",
                    "ferocious_bite",
                    "cower",
                    "prowl",
                    "dash",
                    "shifting_power",
                },
                prowl = { "ravage", "pounce" },
                bear_form = {
                    "maul",
                    "swipe_bear",
                    "primal_bite",
                    "lacerate",
                    "demoralizing_roar",
                    "growl",
                    "bash",
                    "challenging_roar",
                    "enrage",
                    "frenzied_regeneration",
                },
            }
            -- Feral Charge: a choice (usable in Cat Form too), so no form proof may name it (L2037)
            assert.are.equal("function", type(a.feral_charge.form))
            for gate, keys in pairs(gates) do
                for _, k in ipairs(keys) do
                    assert.are.same({ gate, nil }, { gate:match("_form$") and a[k].form or a[k].buff, a[k].nobuff }, k)
                end
            end
            for _, k in ipairs({
                "wrath",
                "starfire",
                "moonfire",
                "insect_swarm",
                "hurricane",
                "entangling_roots",
                "healing_touch",
                "regrowth",
                "rejuvenation",
                "mark_of_the_wild",
                "gift_of_the_wild",
                "thorns",
                "natures_grasp",
            }) do
                assert.are.same({ nil, "feral_form" }, { a[k].form, a[k].nobuff }, k)
            end
            assert.are.same({ nil, nil }, { a.innervate.form, a.innervate.nobuff }) -- leaves the form (below)
            for _, k in ipairs({ "cat_form", "bear_form", "moonkin_form", "travel_form", "aquatic_form" }) do
                assert.are.same({ nil, k }, { a[k].form, a[k].nobuff }, k)
            end
            for _, k in ipairs({ "faerie_fire", "barkskin" }) do
                assert.are.same({ nil, nil }, { a[k].form, a[k].nobuff }, k)
            end
            local e = ld.env(w)
            assert.are.same(
                { "cat_form", 55, 0 },
                { ld.run(a.berserk.form, e), ld.run(a.faerie_fire.spend, e), ld.run(a.faerie_fire.cooldown, e) }
            )
            e.buff = auras({ bear_form = { up = true }, feral_form = { up = true } })
            assert.are.same(
                { "bear_form", 0, 6 },
                { ld.run(a.berserk.form, e), ld.run(a.faerie_fire.spend, e), ld.run(a.faerie_fire.cooldown, e) }
            )
        end
    )

    it("reads only registered talent keys, in the class file and every race file", function()
        local files = { "src/Hekili_Druid/Druid.lua" }
        local ls = assert(io.popen("ls src/Hekili_Shared/Races/*.lua"))
        for f in ls:lines() do
            files[#files + 1] = f
        end
        ls:close()
        local n = 0
        for _, f in ipairs(files) do
            local src = assert(io.open(f)):read("*a")
            for key in src:gmatch("talent%.([%w_]+)") do
                n = n + 1
                assert.is_not_nil(w.talents[key], f .. ": talent." .. key .. " is not registered")
            end
        end
        assert.is_true(n > 0)
    end)

    it("registers every aura a handler, `now`, state function, gate, resource entry or alias names", function()
        local e = ld.env(w)
        e.talent = rank(1) -- Wrath's Eclipse
        for _, a in pairs(w.abilities) do
            ld.run(a.handler, e)
            ld.run(a.now, e)
            ld.run(a.start, e)
            for _, gate in pairs({ ld.run(a.form, e), ld.run(a.buff, e), a.nobuff, a.aura }) do
                table.insert(e.applied, gate)
            end
        end
        e.swap_form("bear_form")
        for _, m in pairs(w.resources[1].models) do
            table.insert(e.applied, m.aura)
        end
        for _, alias in ipairs({ w.auras.form, w.auras.feral_form, w.auras.bleed }) do
            for _, k in ipairs(alias.alias) do
                table.insert(e.applied, k)
            end
        end
        table.insert(e.applied, w.costMods[1].aura)
        for _, list in ipairs({ e.applied, e.removed, e.added }) do
            for _, k in ipairs(list) do
                k = type(k) == "table" and k[1] or k
                -- Mark and Gift of the Wild: Hekili_Shared's (every class carries them, L971), merged in at login
                local shared = k == "mark_of_the_wild" or k == "gift_of_the_wild"
                assert.is_true(w.auras[k] ~= nil or shared, "unregistered aura " .. tostring(k))
            end
        end
    end)

    describe("the now-state (spec §4, event-facade spec §12a)", function()
        it("declares `now` beside `handler` exactly on the abilities whose cast changes more than its cost", function()
            local has = {}
            for _, k in ipairs(NOW) do
                has[k] = true
            end
            for key, a in pairs(w.abilities) do
                assert.are.equal(has[key] == true, type(a.now) == "function", key)
                if a.now then
                    assert.are_not.equal(a.now, a.handler, key) -- two closures: one shared would be refused
                end
            end
        end)

        it(
            "writes the debuffs, Lacerate's stack to 5, Pounce's stun with Brutal Impact and Bash's at rank 0",
            function()
                local e = ld.env(w)
                for _, k in ipairs({ "rake", "rip", "demoralizing_roar", "faerie_fire" }) do
                    ld.run(w.abilities[k].now, e)
                end
                assert.are.same({ "rake", "rip", "demoralizing_roar", "faerie_fire" }, e.applied)
                e = ld.env(w)
                e.debuff = auras({ lacerate = { up = true, stack = 4 } })
                ld.run(w.abilities.lacerate.now, e)
                assert.are.same({ 15, 5 }, { e.durations.lacerate, e.stacks.lacerate })
                e.debuff = auras({ lacerate = { up = true, stack = 5 } })
                ld.run(w.abilities.lacerate.now, e)
                assert.are.equal(5, e.stacks.lacerate)
                e = ld.env(w)
                e.talent = rank(2)
                ld.run(w.abilities.pounce.now, e)
                assert.are.same(
                    { { "pounce", "pounce_bleed" }, { "prowl" }, 3 },
                    { e.applied, e.removed, e.durations.pounce }
                )
                e = ld.env(w)
                ld.run(w.abilities.bash.now, e) -- the spellbook answers 0: rank 1's 2 s
                assert.are.equal(2, e.durations.bash)
                w.game.known[5211], w.game.known[6798] = true, true
                e.talent = rank(1)
                ld.run(w.abilities.bash.now, e)
                assert.are.equal(3.5, e.durations.bash)
                w.game.known[8921], w.game.known[8924] = true, true
                ld.run(w.abilities.moonfire.now, e)
                ld.run(w.abilities.insect_swarm.now, e)
                assert.are.same({ 15, 14 }, { e.durations.moonfire, e.durations.insect_swarm }) -- Nature's Splendor
                -- the gear terms (R32): the Swarming Idol +2 s, the Grovekeeper Eclipse 5-piece +3 s; `now` and the
                -- aura's own duration give the same answer, and taking the gear off gives 14 s again
                local function swarm(sb)
                    local e2 = ld.env(w)
                    e2.talent = rank(1)
                    e2.set_bonus = setmetatable(sb, {
                        __index = function()
                            return 0
                        end,
                    })
                    ld.run(w.abilities.insect_swarm.now, e2)
                    return e2.durations.insect_swarm, ld.run(w.auras.insect_swarm.duration, e2)
                end
                assert.are.same({ 14, 14 }, { swarm({}) })
                assert.are.same({ 16, 16 }, { swarm({ swarming_idol = 1 }) })
                assert.are.same({ 17, 17 }, { swarm({ grovekeeper_eclipse_5pc = 1 }) })
                assert.are.same({ 19, 19 }, { swarm({ swarming_idol = 1, grovekeeper_eclipse_5pc = 1 }) })
                assert.are.same({ 14, 14 }, { swarm({}) }) -- unequipped
            end
        )

        it("lengthens Faerie Fire by 5 s under the Haruspex's Garb 3-piece (aura 24479 or 3 pieces worn)", function()
            local function ff(sb)
                local e2 = ld.env(w)
                e2.set_bonus = setmetatable(sb, {
                    __index = function()
                        return 0
                    end,
                })
                return ld.run(w.auras.faerie_fire.duration, e2)
            end
            assert.are.same({ 40, 45 }, { ff({}), ff({ haruspex_3pc = 1 }) })
            assert.are.equal(24479, w.auras.haruspex_3pc.id)
        end)

        -- Wildheart Raiment 5-piece / Feralheart Raiment reissue 4-piece (sets 185 / 1667, one hidden aura 450608): a
        -- rolling cast may restore 27782's 200 mana. A chance (owner L1397): the belief's `now` only may gain it, on the
        -- top (L1852 (a)), and the sim's `handler` books nothing; a cast that rolls nothing never may.
        it(
            "lets the Wildheart proc's 200 mana be a chance gain on every cast that rolls it, and on no other",
            function()
                local rolls = {}
                for _, k in ipairs(WILDHEART) do
                    rolls[k] = true
                end
                -- every other ability the class file declares (the ones the set's chance never reaches), in key order
                local others = {}
                for k in pairs(w.abilities) do
                    if not rolls[k] then
                        others[#others + 1] = k
                    end
                end
                table.sort(others)
                local keys = {}
                for _, k in ipairs(WILDHEART) do
                    keys[#keys + 1] = k
                end
                for _, k in ipairs(others) do
                    keys[#keys + 1] = k
                end
                for _, key in ipairs(keys) do
                    for _, worn in ipairs({ 0, 1 }) do
                        for _, field in ipairs({ "now", "handler" }) do
                            local f = w.abilities[key][field]
                            if f then
                                local env = ld.env(w)
                                env.may = {}
                                if field == "now" then -- the belief's verb (Families/Now.lua); the sim's state has none
                                    function env.mayGain(n, resource)
                                        table.insert(env.may, { n, resource })
                                    end
                                end
                                env.set_bonus = setmetatable({}, {
                                    __index = function(_, k)
                                        return k == "wildheart_energize" and worn or 0
                                    end,
                                })
                                ld.run(f, env)
                                local want = (field == "now" and worn == 1 and rolls[key]) and { { 200, "mana" } } or {}
                                assert.are.same(want, env.may, key .. " " .. field .. " " .. worn)
                            end
                        end
                    end
                    assert.is_true(not rolls[key] or type(w.abilities[key].now) == "function", key)
                end
                assert.are.equal(450608, w.auras.wildheart_energize.id)
            end
        )

        it("gains Shifting Power's 40 energy and Enrage's 10 rage, and Bite spends the energy left", function()
            local e = ld.env(w)
            ld.run(w.abilities.shifting_power.now, e)
            ld.run(w.abilities.enrage.now, e)
            e.energy.current = 25
            ld.run(w.abilities.ferocious_bite.now, e)
            assert.are.same({ { 40, "energy" }, { 10, "rage" } }, e.gained)
            assert.are.same({ { 25, "energy" }, { 0, "combo_points" } }, e.spent) -- the env's 0 points: the spend fact's
            assert.are.same({ "enrage" }, e.applied)
        end)

        it(
            "keeps Bite's extra energy with Predatory Discipline (hotfix 113554, 1328613; wowsims ferocious_bite.go)",
            function()
                local e = ld.env(w)
                e.talent = rank(1)
                e.energy.current = 25
                ld.run(w.abilities.ferocious_bite.now, e)
                ld.run(w.abilities.ferocious_bite.handler, e)
                -- no energy beyond the declared 35; the points from `now` (the spend fact) and `handler`
                assert.are.same({ { 0, "combo_points" }, { 0, "combo_points" } }, e.spent)
            end
        )

        it("adds the Wolfshead Helm's 5 energy and half Enrage's 10 rage under its aura (DB2 17768)", function()
            local e = ld.env(w)
            e.buff = auras({ wolfshead_helm = { up = true } })
            ld.run(w.abilities.shifting_power.now, e)
            ld.run(w.abilities.shifting_power.handler, e)
            ld.run(w.abilities.enrage.handler, e)
            assert.are.same({ { 45, "energy" }, { 45, "energy" }, { 15, "rage" } }, e.gained)
            assert.are.equal(17768, w.auras.wolfshead_helm.id)
        end)

        it("adds Wrath's Eclipse charges only with the talent, and Starfire's now and handler spend one", function()
            local e = ld.env(w)
            ld.run(w.abilities.wrath.now, e)
            assert.are.same({}, e.added)
            e.talent = rank(1)
            ld.run(w.abilities.wrath.now, e)
            ld.run(w.abilities.wrath.handler, e)
            assert.are.same({ { "eclipse", 2 }, { "eclipse", 2 } }, e.added)
            -- wowsims talents_balance.go applyEclipse: every Starfire cast spends a charge; the belief at the cast (`now`)
            for _, f in ipairs({ "now", "handler" }) do
                e.removed = {}
                e.buff = auras({})
                ld.run(w.abilities.starfire[f], e)
                assert.are.same({}, e.removed, f)
                e.buff = auras({ eclipse = { up = true, stack = 2 } })
                ld.run(w.abilities.starfire[f], e)
                assert.are.same({ "eclipse" }, e.removed, f)
            end
        end)

        -- the pin's 16886: effect 0 10% casting speed (every spell GCD), effect 1 -10% GCD on its class mask (14 pack spells)
        it("registers Nature's Grace's two GCD modifiers, the cast speed's and the mask's cut", function()
            assert.are.same({
                { aura = "natures_grace", pct = 1 / 1.1 - 1 },
                {
                    aura = "natures_grace",
                    pct = -0.1,
                    spells = { 339, 467, 770, 774, 1126, 2912, 5176, 5185, 5570, 8921, 8936, 16689, 16914, 21849 },
                },
            }, w.gcdMods)
        end)

        it("registers the Eclipse and Nature's Grace talent ids as aura copies", function()
            local function has(a, id)
                for _, c in ipairs(a.copy) do
                    if c == id then
                        return true
                    end
                end
            end
            assert.is_true(has(w.auras.eclipse, 408248) and has(w.auras.eclipse, 441260))
            assert.is_true(has(w.auras.natures_grace, 16880))
        end)

        -- (re-pin a4bb3482df, hotfix 114344) Starlight Wrath (16814, the kit's improved_wrath) takes 0.1 s a rank off
        -- Starfire too (its cast-time row's class mask names Wrath and Starfire); Improved Starfire only stuns now
        it("Starfire's cast follows Starlight Wrath, the Eclipse charge and Nature's Grace", function()
            local e = ld.env(w)
            local function ranks(t)
                return setmetatable(t, getmetatable(rank(0)))
            end
            local function cast(talents, buffs)
                e.talent = talents
                e.buff = auras(buffs)
                return ld.run(w.abilities.starfire.cast, e)
            end
            local up = { up = true, stack = 2 }
            assert.is_near(3.5, cast(rank(0), {}), 1e-9)
            assert.is_near(3.0, cast(ranks({ improved_wrath = { rank = 5 } }), {}), 1e-9)
            assert.is_near(3.5, cast(ranks({ improved_starfire = { rank = 2 } }), {}), 1e-9)
            local both = ranks({ improved_wrath = { rank = 5 }, eclipse = { rank = 3 } })
            assert.is_near(2.5, cast(both, { eclipse = up }), 1e-9)
            assert.is_near(3.33, cast(ranks({ eclipse = { rank = 1 } }), { eclipse = up }), 1e-9)
            assert.is_near(3.17, cast(ranks({ eclipse = { rank = 2 } }), { eclipse = up }), 1e-9)
            assert.is_near(3.5 / 1.1, cast(rank(0), { natures_grace = { up = true } }), 1e-9)
        end)

        it(
            "Wrath is instant under Nature's Swiftness, which its now and handler spend; Nature's Grace speeds it",
            function()
                local e = ld.env(w)
                e.talent = rank(0)
                e.buff = auras({ natures_swiftness = { up = true } })
                assert.are.equal(0, ld.run(w.abilities.wrath.cast, e))
                for _, f in ipairs({ "now", "handler" }) do
                    e.removed = {}
                    ld.run(w.abilities.wrath[f], e)
                    assert.are.same({ "natures_swiftness" }, e.removed, f)
                end
                e.buff = auras({})
                local base = ld.run(w.abilities.wrath.cast, e)
                e.buff = auras({ natures_grace = { up = true } })
                assert.is_near(base / 1.1, ld.run(w.abilities.wrath.cast, e), 1e-9)
                ld.run(w.abilities.natures_swiftness.handler, e)
                assert.are.same({ "natures_swiftness" }, e.applied)
            end
        )

        it("prices the talent-modified Restoration spells and Bash by rank", function()
            local e = ld.env(w)
            local function ranks(t)
                return setmetatable(t, getmetatable(rank(0)))
            end
            for _, id in ipairs({ 25297, 9863, 17329 }) do
                w.game.known[id] = true
            end
            e.talent = ranks({ brutal_impact = { rank = 2 }, improved_tranquility = { rank = 2 } })
            assert.are.equal(30, ld.run(w.abilities.bash.cooldown, e))
            assert.is_near(120, ld.run(w.abilities.tranquility.cooldown, e), 1e-9)
            e.talent = ranks({ improved_healing_touch = { rank = 5 }, tranquil_spirit = { rank = 5 } })
            assert.is_near(3.0, ld.run(w.abilities.healing_touch.cast, e), 1e-9)
            assert.is_near(756, ld.run(w.abilities.healing_touch.spend, e), 1e-9) -- 840 x 0.9
            assert.is_near(832.5, ld.run(w.abilities.tranquility.spend, e), 1e-9) -- 925 x 0.9
            e.talent = ranks({ moonglow = { rank = 3 } })
            assert.is_near(93.75, ld.run(w.abilities.natures_grasp.spend, e), 1e-9) -- 125 x 0.75
        end)

        it("spends Nature's Swiftness on every spell its mask holds, instant", function()
            for _, key in ipairs({
                "healing_touch",
                "regrowth",
                "rebirth",
                "hibernate",
                "soothe_animal",
                "entangling_roots",
            }) do
                local e = ld.env(w)
                e.buff = auras({ natures_swiftness = { up = true } })
                assert.are.equal(0, ld.run(w.abilities[key].cast, e), key)
                for _, f in ipairs({ "now", "handler" }) do
                    e.removed = {}
                    ld.run(w.abilities[key][f], e)
                    assert.are.same({ "natures_swiftness" }, e.removed, key .. " " .. f)
                end
            end
        end)

        it("maps the Cooldown Manager's buff links onto the pack's auras", function()
            local function has(a, id)
                for _, v in ipairs(idsOf(a)) do
                    if v == id then
                        return true
                    end
                end
            end
            for aura, id in pairs({
                bash = 1324490,
                feral_charge_effect = 414923,
                frenzied_regeneration = 22845,
                starfire_stun = 16922,
                leader_of_the_pack = 24932,
                moonkin_aura = 24907,
                wild_growth = 1238215,
                tranquility = 9863,
            }) do
                assert.is_true(has(w.auras[aura], id), aura)
            end
        end)

        it("lasts Hibernate by rank as the pin has it", function()
            local e = ld.env(w)
            for r, want in ipairs({ 20, 30, 40 }) do
                w.game.known[({ 2637, 18657, 18658 })[r]] = true
                assert.are.equal(want, ld.run(w.auras.hibernate.duration, e))
            end
        end)

        it('leaves any form but Moonkin on Innervate, as Classic\'s swap_form("") and wowsims/forever', function()
            for _, f in ipairs({ "now", "handler" }) do
                local e = ld.env(w)
                ld.run(w.abilities.innervate[f], e)
                assert.are.same({ "innervate" }, e.applied, f)
                local removed = table.concat(e.removed, " ")
                for _, form in ipairs({ "cat_form", "bear_form", "travel_form", "aquatic_form" }) do
                    assert.is_truthy(removed:find(form, 1, true), f .. " " .. form)
                end
                assert.is_falsy(removed:find("moonkin_form", 1, true), f) -- Moonkin Form stays up
            end
        end)

        it(
            "declares Primal Fury's rage as `onCrit` on the bear's strikes: 5 at 2/2, at 1/2 a range (floor none, "
                .. "estimate 2.5, top 5), in Bear Form",
            function()
                local bear = { maul = true, swipe_bear = true, lacerate = true, primal_bite = true }
                for key, a in pairs(w.abilities) do
                    assert.are.equal(bear[key] == true, type(a.onCrit) == "function", key)
                end
                for key in pairs(bear) do
                    local e = ld.env(w)
                    ld.run(w.abilities[key].onCrit, e) -- rank 0, no form
                    e.talent = rank(2)
                    ld.run(w.abilities[key].onCrit, e) -- no form
                    e.buff = auras({ bear_form = { up = true } })
                    ld.run(w.abilities[key].onCrit, e)
                    e.talent = rank(1)
                    ld.run(w.abilities[key].onCrit, e)
                    e.talent = rank(0)
                    ld.run(w.abilities[key].onCrit, e)
                    local got = {}
                    for _, g in ipairs(e.gained) do
                        if g[1] ~= 0 then
                            got[#got + 1] = g
                        end
                    end
                    -- 1/2 is a roll the belief cannot see (owner L1397; Fable L1984): gain(2.5, "rage", 2.5)
                    assert.are.same({ { 5, "rage" }, { 2.5, "rage", 2.5 } }, got, key)
                end
            end
        )

        -- the builders' point is the point fact's prediction (L1832: the plain read after the cast proves landed or
        -- avoided); the refunded finishers' `now` spends all the points, as their `handler` does: the spend fact (a read
        -- showing them fallen proves the landing; a missed one keeps them, wowsims rip.go:29-33)
        it("writes a builder's one combo point from its `now`, and spends them from the finishers' only", function()
            local e = ld.env(w)
            e.talent = rank(1)
            e.combo_points.current = 3
            local builders, finishers = {}, {}
            for _, k in ipairs(NOW) do
                e.gained, e.spent = {}, {}
                ld.run(w.abilities[k].now, e)
                for _, v in ipairs(e.gained) do
                    if v[2] == "combo_points" then
                        assert.are.equal(1, v[1], k)
                        builders[#builders + 1] = k
                    end
                end
                for _, v in ipairs(e.spent) do
                    if v[2] == "combo_points" then
                        assert.is_true(v[1] == 3 and w.abilities[k].refundOnAvoid == true, k)
                        finishers[#finishers + 1] = k
                    end
                end
            end
            table.sort(builders)
            table.sort(finishers)
            assert.are.same({ "claw", "pounce", "rake", "ravage", "shred" }, builders)
            assert.are.same({ "ferocious_bite", "rip" }, finishers)
        end)
    end)

    -- Furor (wowsims forms.go restoreCatEnergy): into Cat Form the energy becomes 20% a rank of the energy believed then
    -- (the energy left in Cat plus 10 a second outside Bear Form, capped: the pool's own regen, paused in Bear)
    it(
        "shifts: Bear Form spends all rage and removes the other forms and Maul; Cat Form keeps Furor's share",
        function()
            local e = ld.env(w)
            e.rage.current = 40
            ld.run(w.abilities.bear_form.now, e)
            assert.are.same({ { "rage", 0, 0 } }, e.reset) -- all rage gone, untalented no Furor
            assert.are.same(
                { "cat_form", "bear_form", "moonkin_form", "travel_form", "aquatic_form", "maul" },
                e.removed
            )
            assert.are.same({ "bear_form" }, e.applied)
            for _, x in ipairs({ { 0, 50 }, { 3, 20 }, { 5, 0 } }) do
                e = ld.env(w)
                e.talent = setmetatable({ furor = { rank = x[1] } }, getmetatable(rank(0)))
                e.energy.current = 50
                ld.run(w.abilities.cat_form.now, e)
                e.swap_form("cat_form")
                assert.are.same({ { x[2], "energy" }, { x[2], "energy" } }, e.spent, "Furor " .. x[1])
                assert.are.same({ {}, { "cat_form", "cat_form" } }, { e.gained, e.applied })
            end
            -- Furor's 10 into Bear (wowsims furorRageOnEnterBear): 20% a rank, so the belief's `now` sets [0, 10] at 1-4/5
            -- and 10 at 5/5; the sim, from its floor, gains it at 5/5 only
            for _, x in ipairs({
                { 0, { "rage", 0, 0 }, {} },
                { 3, { "rage", 0, 10 }, {} },
                { 5, { "rage", 10, 0 }, { { 10, "rage" } } },
            }) do
                local talent = setmetatable({ furor = { rank = x[1] } }, getmetatable(rank(0)))
                e = ld.env(w)
                e.talent = talent
                ld.run(w.abilities.bear_form.now, e)
                assert.are.same({ x[2] }, e.reset, "Furor " .. x[1])
                e = ld.env(w)
                e.talent = talent
                e.rage.current = 30
                e.swap_form("bear_form")
                assert.are.same({ { { 30, "rage" } }, x[3] }, { e.spent, e.gained }, "Furor " .. x[1])
            end
        end
    )

    it("reads Maul's queue at reset, leaving the form to the Forms source", function()
        local e = ld.env(w)
        w.game.form, w.game.formSpell[2] = 2, 9634
        w.game.known[6807], w.game.current[6807] = true, true
        e.now, e.query_time = 10, 10
        local forecast = {}
        function e.forecastResources(r) -- the reset forecast ran before the hook: the queued Maul's swing (L2199)
            forecast[#forecast + 1] = r
        end
        ld.run(w.hooks.reset_precast, e)
        assert.are.same({ "maul" }, e.applied)
        assert.are.same({}, e.removed)
        assert.are.same({ "rage" }, forecast)
    end)

    it(
        "gains rage per white swing in Bear Form only, at the form's fixed 2.5 s x 4.5 (wowsims's two-hand factor), a crit "
            .. "2.5 s x 3.46 more and Primal Fury's 5 at 2/2 only; Enrage 2/s; decay 1.25",
        function()
            local models = w.resources[1].models
            w.state.buff.bear_form = { up = false }
            w.state.swings.mainhand, w.state.mainhand_speed = 5, 2.5
            assert.are.same(
                { "mainhand", "bear_form", "mainhand_speed" },
                { models.mainhand.swing, models.mainhand.aura, models.mainhand.interval }
            )
            assert.is_true(models.mainhand.stop()) -- out of Bear Form
            w.state.buff.bear_form.up = true
            assert.is_false(models.mainhand.stop())
            near(2.5 * 4.5, models.mainhand.value()) -- before a plain base read
            w.game.base = { 1.0, 0 } -- a Cat pull's base, stale after the shift (D4: the form's period, not the read)
            near(11.25, models.mainhand.value())
            near(11.25, setfenv(models.mainhand.crit, w.state)()) -- a white crit doubles the swing's rage (W1: 22.5)
            local talent = w.state.talent
            w.state.talent = rank(2) -- Primal Fury ("Blood Frenzy", DB2 16958): 16959's 5 rage at 2/2
            near(16.25, setfenv(models.mainhand.crit, w.state)())
            w.state.talent = rank(1) -- 50% at 1/2 (wowsims's ladder): a roll, no proc booked on a white crit (L1984)
            near(11.25, setfenv(models.mainhand.crit, w.state)())
            w.state.talent = talent
            assert.are.same({ "enrage", 1, 2 }, { models.enrage.aura, models.enrage.interval, models.enrage.value })
            assert.is_nil(models.enrage.pausesDecay) -- unverified (checkpoint Q9)
            w.state.buff.enrage, w.state.query_time = { applied = 10 }, 13.4
            assert.are.equal(13, models.enrage.last())
            assert.are.equal(1.25, w.resources[1].meta.decay())
            assert.are.equal(1, w.resources[1].meta.decayInterval()) -- stepped, as the Warrior's
        end
    )

    it(
        "declares energy paused in Bear Form and resting at max, combo points on the target as points, mana's five-second rule, Classic's order",
        function()
            assert.are.same({ 3, 4, 1, 0 }, w.order)
            -- combo points: no models, on the target, a count (lane 6 rows 1 and 3)
            assert.are.same({ nil, { onTarget = true, points = true } }, { w.resources[4].models, w.resources[4].meta })
            -- no energy in Bear Form (wowsims forms.go pauseCatEnergy)
            assert.are.same(
                { { bear_pause = { aura = "bear_form", mult = 0 } }, { regen = 10, rest = "max", refundOnAvoid = 0.8 } },
                { w.resources[3].models, w.resources[3].meta }
            )
            -- wowsims/forever's logs: 2.2 mana a 0.1 s tick outside the rule, none inside it (Feral, Balance)
            local fsr, e = w.resources[0].meta.fsr, ld.env(w)
            assert.are.same({ 22, 0 }, { fsr.spirit, fsr.mp5 })
            assert.are.equal("max", w.resources[0].meta.rest) -- lane 6 row 2
            -- the static share follows Reflection's rank (17/33/50%, wowsims's curve)
            local shares = {}
            for rank = 0, 3 do
                e.talent.reflection = { rank = rank }
                shares[#shares + 1] = ld.run(fsr.share, e)
            end
            assert.are.same({ 0, 0.17, 0.33, 0.5 }, shares)
            assert.is_nil(w.resources[1].meta.max)
        end
    )

    -- Innervate's regen is the shared entry every mana user has (Hekili_Shared/Shared/Auras.lua; tests/Forever/
    -- shared_spec.lua): the Druid's own would count it twice (x 25)
    it("leaves Innervate's regen to the shared entry (spirit x 5, inside the five-second rule too)", function()
        assert.is_nil(w.resources[0].models.innervate)
    end)

    it("declares the Serenity Field trinket's Spirit: +72 Spirit, 9 a second, from the read Spirit", function()
        assert.are.same(
            { 1291103, 15, 1 },
            { w.auras.serenity_field.id, w.auras.serenity_field.duration, w.auras.serenity_field.max_stack }
        )
        local m = w.resources[0].models.serenity_field
        assert.are.equal("serenity_field", m.aura)
        assert.are.equal(272439, m.item) -- the replay's key: wowsims logs the buff by its item
        w.state.stat = function()
            return 0, 126
        end
        assert.is_true(math.abs(setfenv(m.spirit, w.state)() - (1 + 9 / 22)) < 1e-9) -- druid_balance.log: 22.0 -> 31.0 a second
        w.state.stat = function()
            return 0, 0
        end
        assert.are.equal(1, setfenv(m.spirit, w.state)()) -- before the first stat read: inert, never NaN
    end)

    it("refunds 80% of an avoided ability's energy or rage where wowsims does, per ability", function()
        assert.are.same({ 0.8, 0.8 }, { w.resources[3].meta.refundOnAvoid, w.resources[1].meta.refundOnAvoid })
        local yes = {}
        for key, a in pairs(w.abilities) do
            if a.refundOnAvoid then
                yes[#yes + 1] = key
            end
        end
        table.sort(yes)
        assert.are.same({
            "bash",
            "claw",
            "cower",
            "ferocious_bite", -- re-pin e4ef929e54: ferocious_bite.go refundOnMiss (80% of its 35 base energy)
            "lacerate",
            "maul",
            "pounce",
            "primal_bite",
            "rake",
            "ravage",
            "rip",
            "shred",
        }, yes)
    end)

    it("declares Poised as a flat -10 cost modifier over the eight Feral abilities (one charge)", function()
        local m = w.costMods[3]
        assert.are.same(
            { "poised", -10, 1, { 1082, 1822, 5221, 6785, 9005, 1079, 1328618, 8998 } },
            { m.aura, m.flat, m.charges, m.spells }
        )
    end)

    it("declares the Idol of Ferocity's aura as a flat -2 on Claw and Rake (wowsims e4ef929e54, 27851)", function()
        assert.are.equal(27851, w.auras.idol_of_ferocity.id)
        local m = w.costMods[4]
        assert.are.same({ "idol_of_ferocity", -2, nil, { 1082, 1822 } }, { m.aura, m.flat, m.charges, m.spells })
    end)

    it("lengthens Rip by 2 s under the Idol of the Dream's aura (wowsims e4ef929e54, 446212)", function()
        assert.are.equal(446212, w.auras.idol_of_the_dream.id)
        local e = ld.env(w)
        assert.are.equal(12, ld.run(w.auras.rip.duration, e))
        e.buff = auras({ idol_of_the_dream = { up = true } })
        assert.are.equal(14, ld.run(w.auras.rip.duration, e))
    end)

    it("declares Clearcasting as one cost modifier over the covered rank-1 IDs, and no `spend` reads it", function()
        assert.are.equal(4, #w.costMods) -- Clearcasting, Natural Shapeshifter, Poised, the Idol of Ferocity
        local m = w.costMods[1]
        assert.are.same({ "clearcasting", -1, 1, COVERED }, { m.aura, m.pct, m.charges, m.spells })
        local first = {}
        for _, a in pairs(w.abilities) do
            first[a.id] = true
        end
        for _, id in ipairs(m.spells) do
            assert.is_true(first[id], tostring(id)) -- each is the rank-1 ID of a registered ability
        end
        local src = assert(io.open("src/Hekili_Druid/Druid.lua")):read("*a")
        assert.is_nil(src:find("buff%.clearcasting")) -- the modifier, not each `spend`, prices it
    end)

    describe("the missable bleeds", function()
        it("declares its bleeds missable, which core drops on a miss (Engine/Schema/Spec/Abilities.lua)", function()
            assert.are.same({ true, true, "pounce_bleed" }, {
                w.abilities.rake.missable,
                w.abilities.rip.missable,
                w.abilities.pounce.missable,
            })
            assert.is_nil(w.events.COMBAT_LOG_EVENT_UNFILTERED) -- no copy of its own
        end)

        it("has no not-behind window: no error handler, no not_behind aura (L599)", function()
            assert.is_nil(w.events.UI_ERROR_MESSAGE)
            assert.is_nil(w.auras.not_behind)
            assert.is_nil(rawget(w.spec, "notBehindErrors"))
        end)
    end)

    -- wowsims's druidBleedIsActive (sim/druid/feral.go targetIsBleeding): Rake, Rip, Lacerate or Pounce's bleed up
    it("reads druid_bleed_active as one of its bleeds on the target", function()
        local e = ld.env(w)
        local function bleeding(debuffs)
            e.debuff = auras(debuffs)
            return ld.run(w.exprs.druid_bleed_active, e)
        end
        assert.is_false(bleeding({}))
        for _, key in ipairs({ "rake", "rip", "lacerate", "pounce_bleed" }) do
            assert.is_true(bleeding({ [key] = { up = true } }), key)
        end
    end)

    it("never refuses Shred by position: the priority's lines choose Claw or Shred (L603)", function()
        assert.is_nil(w.abilities.shred.usable)
    end)

    it("registers the packs of APLs/packs.lua exactly as tools/make_pack.lua druid prints them", function()
        local printed = {}
        local pipe = assert(io.popen(LUA .. " tools/make_pack.lua druid"))
        for line in pipe:lines() do
            printed[#printed + 1] = { line:match("^(%d+) (.+)$") }
        end
        pipe:close()
        local manifest = dofile("src/Hekili_Druid/APLs/packs.lua")
        local names = manifest.packs
        assert.are.equal(#names, #w.packs)
        for i, name in ipairs(names) do
            assert.are.same({ name, tonumber(printed[i][1]), printed[i][2] }, w.packs[i])
        end
        assert.are.equal(w.class, manifest.class) -- the packs' class is the file's
    end)

    it("writes priorities that name only registered abilities, auras, talents, settings and lists", function()
        local packs = assert(loadfile("tools/make_pack.lua"))("lists", "druid")
        -- Hekili's `all`: Hekili_Shared/Shared/Items.lua's use_items; Hekili_Shared/Races' Night Elf racial and the
        -- Skyborne racial's aura (energized); the core's cancel_buff (tests/Forever/apl_entry_spec.lua), its buff_name a
        -- registered aura
        -- (re-pin a4bb3482df) and the High Order Skyborne's Read Leyline (Hekili_Shared/Races/HighOrderSkyborne.lua),
        -- Balance's pre-pull, and its two potions (Hekili_Shared/Shared/Consumables.lua)
        local sharedActions = {
            use_items = true,
            elunes_light = true,
            read_ley_line = true,
            cancel_buff = true,
            variable = true,
            major_mana_potion = true,
            major_spellblasting_potion = true,
        }
        -- (re-pin a4bb3482df) Balance reads the druid group's Revelation (Hekili_Shared/Shared/Auras.lua: the weapon
        -- enchant 8217's proc buff)
        local sharedAuras = { energized = true, revelation_1323400 = true }
        local shared = { buff = sharedAuras, debuff = sharedAuras, action = sharedActions, cooldown = sharedActions }
        local kinds = {
            buff = w.auras,
            debuff = w.auras,
            action = w.abilities,
            cooldown = w.abilities,
            talent = w.talents,
            settings = w.settings,
        }
        local pe = require("Forever.helpers.pack_entries") -- a sequence's members walked too
        for _, p in ipairs(packs) do
            for list, entries in pairs(p.lists) do
                for i, e in ipairs(pe.flat(entries)) do
                    local where = p.name .. " " .. list .. " " .. i
                    if e.list_name then
                        assert.is_not_nil(p.lists[e.list_name], where .. ": no list " .. e.list_name)
                    else
                        assert.is_true(
                            w.abilities[e.action] ~= nil
                                or sharedActions[e.action]
                                or pe.LINE[e.action]
                                or pe.SHARED[e.action],
                            where .. ": no ability " .. e.action
                        )
                        assert.is_true(
                            e.buff_name == nil or w.auras[e.buff_name] ~= nil,
                            where .. ": no aura " .. tostring(e.buff_name)
                        )
                    end
                    local c = (e.criteria or "") .. " " .. (e.value or "") -- CN25: a pure variable's text too
                    for kind, key in c:gmatch("(%a+)%.([%w_]+)") do
                        if kinds[kind] then
                            local ok = kinds[kind][key] ~= nil or (shared[kind] or {})[key] or pe.SHARED[key]
                            assert.is_true(ok, where .. ": no " .. kind .. " " .. key)
                        end
                    end
                end
            end
        end
    end)

    it("declares its class once (NewClass), no options, the setting Shred reads and Guardian's Roar upkeep", function()
        assert.are.equal("DRUID", w.class)
        local n = 0
        for _ in pairs(w.settings) do
            n = n + 1
        end
        local roar = w.settings.maintain_demoralizing_roar
        assert.are.same({ 33, false, false }, { n, w.settings.behind.default, roar.default }) -- 27 generated (SET-D; re-pin a4bb3482df: two gone upstream, 12 new, the Howling cutoff left out (D3); bleed_immune by hand)
        assert.is_nil(roar.option.sim) -- the harness turns it on itself (tests/Forever/helpers/harness_settings.lua)
        -- L1808: the recorder keeps the first default, Balance's own Barkskin 50 (Guardian's and Feral's bear line 60
        -- is registered after it, on those specs: tests/Forever/defensive_settings_spec.lua reads each spec's)
        assert.are.same({ 50, 28, 50 }, {
            w.settings.barkskin_health.default,
            w.settings.frenzied_regeneration_health.default,
            w.settings.barkskin_cat_health.default,
        })
        assert.are.same({ "balance", "guardian", "feral" }, w.settings.barkskin_health.specs)
        assert.are.same({ "feral", "guardian" }, w.settings.barkskin_cat_health.specs)
        assert.is_nil(w.options)
    end)

    it("places each talent in its tree (Forever's: tests/Forever/talent_trees_spec.lua checks the nodes)", function()
        local n = { [0] = 0, 0, 0, 0 }
        for _, t in pairs(w.talents) do
            n[t[1]] = n[t[1]] + 1
        end
        assert.are.same({ [0] = 0, 16, 20, 16 }, n) -- Forever's tree (trees/druid.json)
    end)
end)

describe("Forever Druid's bleeds through the real engine's missable handling", function()
    local engine = require("Forever.helpers.engine")
    local env, spec, ME

    -- Each reset_precast hook of the Druid spec, run in a stand-in state at t with these debuffs; the keys removed.
    local function reset(t, debuffs)
        local removed = {}
        local e = setmetatable({
            now = t,
            query_time = t,
            debuff = setmetatable(debuffs, {
                __index = function()
                    return { up = false, applied = 0 }
                end,
            }),
            removeDebuff = function(unit, key)
                removed[#removed + 1] = unit .. ":" .. key
            end,
        }, { __index = env.state })
        for _, hook in ipairs(spec.hooks.reset_precast) do
            setfenv(hook, e)()
        end
        return table.concat(removed, ",")
    end

    local function row(t, sub, spellID)
        env.client.now = t
        for _, hook in ipairs(spec.hooks.COMBAT_LOG_EVENT_UNFILTERED) do
            hook(t, sub, false, ME, "", 0, 0, "Creature-1", "", 0, 0, spellID, "", 1, "DODGE")
        end
    end

    before_each(function()
        env = engine.load("DRUID")
        spec = env.class.kit
        ME = "Player-1"
        rawset(env.state, "GUID", ME)
    end)

    -- The row's time is its cast's (Rows.lua: a direct ticket's anchor), as the belief's applied time of that cast.
    it("removes a missed Rake or Rip at the next reset, not a hit, a newer or an older application", function()
        assert.are.same({}, env.loadErrors)
        row(10, "SPELL_MISSED", 1823) -- Rake rank 2, dodged
        assert.are.equal("target:rake", reset(11, { rake = { up = true, applied = 10 } }))
        assert.are.equal("", reset(13, { rake = { up = true, applied = 12 } })) -- reapplied since
        assert.are.equal("", reset(11, { rake = { up = true, applied = 7 } })) -- the earlier one the belief put back
        row(20, "SPELL_CAST_SUCCESS", 1079) -- a Rip that landed
        assert.are.equal("", reset(21, { rip = { up = true, applied = 20 } }))
        row(30, "SPELL_MISSED", 9827) -- Pounce: its bleed, not the stun
        assert.are.equal(
            "target:pounce_bleed",
            reset(31, { pounce_bleed = { up = true, applied = 30 }, pounce = { up = true, applied = 30 } })
        )
        row(40, "SPELL_MISSED", 1079)
        rawset(env.state, "GUID", "Player-2") -- another player's miss
        row(41, "SPELL_MISSED", 1822)
        assert.are.equal(
            "target:rip",
            reset(42, { rip = { up = true, applied = 40 }, rake = { up = true, applied = 41 } })
        )
    end)
end)

-- The wowsims.com packs as the specs' defaults (wowsims packs plan, P9): the hand-built lists retired (the focus tiers:
-- focus_roles_spec.lua).
describe("Forever Druid's wowsims.com defaults", function()
    it("makes each spec's wowsims.com pack its default and retires the hand-built lists", function()
        local w = ld.load()
        local package = {}
        for _, s in ipairs(w.def.specs) do
            package[s.key] = s.package
        end
        assert.are.same({
            balance = "Balance (wowsims.com)",
            feral = "Feral (wowsims.com)",
            guardian = "Guardian (wowsims.com)",
        }, { balance = package.balance, feral = package.feral, guardian = package.guardian })
        assert.are.same({ "Feral", "Guardian", "Balance" }, w.retired)
    end)
end)

-- The Druid's `now` handlers as VirtualState runs them: bound to Families/Now.lua's context (Hekili's verbs onto the
-- belief, nothing else reachable), on our own casts' success.
describe("Forever Druid in VirtualState's now context", function()
    local load = require("Game.State.helpers.load")
    local fake = require("Game.State.helpers.fake_api")
    local fs = require("Game.State.helpers.fake_spec")
    local dvs = require("Forever.helpers.druid_vs")
    local ns, VS, I, api, ctl, w, h, saved

    local function cast(id, t)
        ctl.now = t
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", id)
        ctl.Tick(t + 0.01)
        VS.Drain(t + 0.02)
    end

    local function power(pt, t)
        return VS.Power(pt, t).est
    end

    before_each(function()
        api, ctl = fake.new()
        ctl.now = 1
        saved = {}
        for _, k in ipairs({ "GetTime", "UnitGUID", "CreateFrame", "issecretvalue", "debugprofilestop" }) do
            saved[k] = rawget(_G, k) or false
        end
        _G.GetTime, _G.UnitGUID, _G.CreateFrame, _G.issecretvalue =
            api.GetTime, api.UnitGUID, api.CreateFrame, api.issecretvalue
        _G.debugprofilestop = function()
            return 0
        end
        ns = load.module()
        VS, I = ns.VirtualState, ns.VirtualStateInternal
        w, h = dvs.boot(ns, api)
        ctl.Tick(1)
        I.ObsLog.Clear(I.log)
    end)

    after_each(function()
        for k, v in pairs(saved) do
            _G[k] = v or nil
        end
        fs.clock = nil
    end)

    it("runs a Feral and a bear sequence: costs, energy, forms, debuffs and bear rage, with no `now` error", function()
        I.Sources.Direct(VS.Obs.CombatStart, 1.5) -- in combat: no rage decay
        I.SetTalentRank(I.talents.bySpell[17056], 5) -- Furor 5/5: the Cat entry keeps the 100
        cast(768, 2) -- Cat Form: 684 mana (55% of the base mana at 60) of the fake's 100: none left
        assert.is_not_nil(VS.Aura("player", 768, 2.1))
        near(0, power(0, 2.1))
        local function close(want, got)
            assert.is_true(math.abs(got - want) < 1e-6, ("want %.4f, got %.4f"):format(want, got))
        end
        cast(5221, 3) -- Shred: 60 of 100 energy, then the declared 10 a second
        cast(1322605, 4) -- Shifting Power: +40
        close(91, power(3, 4.1))
        cast(1822, 5) -- Rake: 40 of the capped 100, and its 9 s debuff
        assert.are.equal(14, VS.Aura("target", 1822, 5.1).est)
        cast(22568, 6) -- Ferocious Bite: 35 of 70, then the 35 left
        close(1, power(3, 6.1))
        cast(5487, 7) -- Bear Form
        assert.are.same({ true, false }, { VS.Aura("player", 5487, 7.1) ~= nil, VS.Aura("player", 768, 7.1) ~= nil })
        I.Sources.Direct(VS.Obs.Swing, 8, 1, 2.5, 4) -- PLAYER_SWING, then Rows.lua's landed wound
        I.Sources.Direct(VS.Obs.Swing, 8, 1, 0, 1)
        VS.Drain(8)
        near(10 + 11.25, power(1, 8)) -- Furor 5/5's certain 10 at the entry, then the swing
        cast(5229, 9) -- Enrage: 10 now, 2 a second
        I.Settle(12)
        near(10 + 11.25 + 10 + 6, power(1, 12))
        cast(414644, 13) -- Lacerate twice: 2 stacks
        cast(414644, 14)
        assert.are.equal(2, select(2, VS.Aura("target", 414644, 14.1)))
        cast(768, 15) -- back to Cat Form: the swing pays nothing
        I.Sources.Direct(VS.Obs.Swing, 16, 1, 2.5, 4)
        I.Sources.Direct(VS.Obs.Swing, 16, 1, 0, 1)
        VS.Drain(16)
        assert.are.equal(power(1, 15.1), power(1, 16))
        assert.are.same({ 0, 10 }, { I.nowErrors, I.nowRuns }) -- Shred's `now` too: its point (L1832)
    end)

    -- L576 bug 1: energy is secret even out of combat and the rate read never came (a /reload in combat): the build
    -- seeds the pack's declared 10 a second (wowsims energy.go:48-49), not 0.
    it("regenerates energy at the declared 10 a second from a build with no plain rate read", function()
        I.Sources.Direct(VS.Obs.CombatStart, 1.5)
        near(10, VS.Regen(3, 1.6).est)
        cast(5221, 2) -- Shred: 60 of 100 energy
        near(10, power(3, 3.25) - power(3, 2.25)) -- after Shred's 60, 10 a second
    end)

    it("builds each ability's declared outcome as the class file registers it (Families/Expect.lua)", function()
        local A, X, n = I.ab, I.Expect, 0
        for a = 1, A.n do
            local d = w.abilities[A.key[a]]
            if d and d.expects then
                n = n + 1
                local want = d.school and ns.SCHOOL[d.school] or 0 -- no school: avoids only (Kinds.lua K.Accepts)
                assert.are.same({ X.KIND[d.expects], want }, { A.expKind[a], A.school[a] }, A.key[a])
            end
        end
        -- wrath, starfire, moonfire, insect_swarm and the debuffs demoralizing_roar, faerie_fire, growl, challenging_roar,
        -- feral_charge (its velocity: the Cooldown Manager verdict's window, L450), rip ("debuff": avoids only, L1810 F2)
        assert.are.same({ 10, 0 }, { n, I.nowErrors })
    end)

    -- 1/2 is a roll the belief cannot see (owner L1397, Fable L1984): the floor gains none, the estimate the mean, the
    -- top a whole proc; 2/2 is certain: 5 in all three
    it("gives Primal Fury's rage at a bear strike's own crit: 5 at 2/2, a range at 1/2, none at 0/2 (GAP T)", function()
        I.Sources.Direct(VS.Obs.CombatStart, 1.5) -- in combat: no rage decay
        cast(5487, 2) -- Bear Form
        local function crit(t)
            cast(407995, t) -- Primal Bite
            local b = VS.Power(1, t + 0.05)
            local lo, est, hi = b.lo, b.est, b.hi
            ctl.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 100, 1)
            ctl.Tick(t + 0.06)
            VS.Drain(t + 0.07)
            local a = VS.Power(1, t + 0.1)
            assert.is_true(hi + 5 < 100, tostring(hi)) -- the top is not at the cap
            return { a.lo - lo, a.est - est, a.hi - hi }
        end
        assert.are.same({ 0, 0, 0 }, crit(4))
        I.SetTalentRank(I.talents.bySpell[16958], 1)
        assert.are.same({ 0, 2.5, 5 }, crit(6))
        I.SetTalentRank(I.talents.bySpell[16958], 2)
        assert.are.same({ 5, 5, 5 }, crit(8))
        assert.are.equal(0, I.nowErrors, tostring(I.nowError))
    end)

    -- L586, Furor (wowsims forms.go): out of Cat the pool keeps its 10 a second except in Bear Form, and a Cat entry
    -- keeps 20% a rank of it: untalented, none. Cat at 2 (from 100), Shred at 3 (60), out of Cat at 4 to the caster
    -- form or Bear Form, back into Cat 3 s (or 10 s) later. At 5/5: 40 left, 50 at 4, then 80 (caster) or 50 (Bear);
    -- at 3/5: 60 at the entry, 10 after Shred, 20 at 4, 50 at 7, x 0.6. The tooltip (L1809, owner 2026-11-23: the
    -- entry is the only reset, a share by rank, not a roll) at rank r: 20r% of the energy at leaving Cat plus 2r a
    -- second outside Bear, up to 20r: the same rule, the cap on the restored total (10 s: 1/5 and 3/5 cap at 20 and 60).
    for _, x in ipairs({
        { 0, false, 0 },
        { 0, true, 0 },
        { 1, false, 8 },
        { 1, true, 2 },
        { 2, false, 16 },
        { 2, true, 4 },
        { 3, false, 30 },
        { 3, true, 12 },
        { 4, false, 56 },
        { 4, true, 32 },
        { 5, false, 80 },
        { 5, true, 50 },
        { 1, false, 20, 10 },
        { 3, false, 60, 10 },
    }) do
        local furor, bear, want, outside = x[1], x[2], x[3], x[4] or 3
        it(
            ("enters Cat Form with Furor %d/5 after %d s in %s: %d energy"):format(
                furor,
                outside,
                bear and "Bear Form" or "caster form",
                want
            ),
            function()
                I.Sources.Direct(VS.Obs.CombatStart, 1.5)
                I.SetTalentRank(I.talents.bySpell[17056], furor)
                cast(768, 2)
                near(math.min(100, 100 * furor / 5 + 1), power(3, 2.1)) -- then 10 a second
                cast(5221, 3) -- Shred: 60
                if bear then
                    cast(5487, 4)
                else
                    ctl.form = 0 -- a manual unshift
                    ctl.Fire("UPDATE_SHAPESHIFT_FORM")
                    ctl.Tick(4)
                    VS.Drain(4.01)
                end
                cast(768, 4 + outside)
                near(want + 0.5, power(3, 4 + outside + 0.05))
                assert.are.equal(0, I.nowErrors, tostring(I.nowError))
            end
        )
    end

    -- A live band after the Cat entry is the game's value (memory lhv-live-band-is-fact): it replaces Furor's modelled
    -- share. Furor 3/5, caster form 4..7: 30 at the entry; the band at 7.5 reads [42, 43).
    it("takes a live energy band after a Cat entry over Furor's share", function()
        I.Sources.Direct(VS.Obs.CombatStart, 1.5)
        I.SetTalentRank(I.talents.bySpell[17056], 3)
        cast(768, 2)
        cast(5221, 3)
        ctl.form = 0
        ctl.Fire("UPDATE_SHAPESHIFT_FORM")
        ctl.Tick(4)
        VS.Drain(4.01)
        cast(768, 7)
        near(30.5, power(3, 7.05))
        local r = I.res.slotOf[3]
        I.Fold(7.5 - 1e-9)
        I.bandT[r], I.bandShows[r] = 7.5, 0.17 -- stamped past the entry's hold (Resources.lua holdsBack)
        I.Sources.Direct(VS.Obs.Band, 7.5, r, 42, 43)
        VS.Drain(7.5)
        local p = VS.Power(3, 7.5)
        assert.are.same({ 42, 42 }, { p.est, p.lo })
    end)

    -- Rage outside Bear Form (owner 2026-11-12: Cat Form out of combat, the client at 0, the belief pinned at 5). wowsims's
    -- Cat entry leaves rage alone (forms.go RegisterCatFormAura) and wowsims has no out-of-combat decay; the class file's
    -- 1.25 a second, stepped and front-loaded, runs on the swing-paid pool in any form (Resources.lua I.OnAdvance).
    -- Bear at 2, a swing's 11.25 at 3, Cat at 4 (in combat: kept), the combat ends at 5: beats at 5..13.
    local function bearSwingCat()
        I.Sources.Direct(VS.Obs.CombatStart, 1.5)
        cast(5487, 2)
        I.Sources.Direct(VS.Obs.Swing, 3, 1, 2.5, 4)
        I.Sources.Direct(VS.Obs.Swing, 3, 1, 0, 1)
        VS.Drain(3)
        cast(768, 4)
        near(11.25, power(1, 4.1)) -- Cat Form keeps the rage (wowsims)
    end
    local function settle(t)
        I.Settle(t)
        return VS.Power(1, t)
    end

    it("decays rage out of combat in Cat Form at 1.25 a second to 0, lo and hi with it", function()
        bearSwingCat()
        I.Sources.Direct(VS.Obs.CombatEnd, 5)
        VS.Drain(5)
        near(10, settle(5.5).est) -- the first quantum at once
        -- read ahead of the fold (no drain since 5.5): the projection takes the quanta the fold will
        near(5, VS.Power(1, 9.5).est) -- beats at 5, 6, 7, 8, 9
        near(5, settle(9.5).est)
        local r = settle(13.5)
        assert.are.same({ 0, 0 }, { r.est, r.lo })
        r = VS.Power(1, 100) -- the top too, projected: 100 at most, 80 s
        assert.are.same({ 0, 0, 0 }, { r.est, r.lo, r.hi })
        r = settle(100)
        assert.are.same({ 0, 0, 0 }, { r.est, r.lo, r.hi })
        assert.are.equal(0, I.nowErrors, tostring(I.nowError))
    end)

    local function feralCharge()
        for a = 1, I.ab.n do
            if I.ab.key[a] == "feral_charge" then
                return a
            end
        end
    end

    -- Feral Charge (1238122) is the 5-rage spender whose DB2 stance mask holds Cat Form too: its cost is 5 in Bear Form
    -- only (0 elsewhere), so the poll repeating the client's yes in Cat Form every pass cannot hold the floor at 5 (the
    -- owner's P=5.00#1), and a Cat-Form charge spends no rage.
    it("takes no rage floor from Feral Charge's answers in Cat Form out of combat", function()
        bearSwingCat()
        cast(1238122, 4.5) -- in Cat Form, in combat: no rage spent
        near(11.25, power(1, 4.6))
        I.Sources.Direct(VS.Obs.CombatEnd, 5)
        VS.Drain(5)
        local fc = feralCharge()
        for t = 14, 20 do -- the usability poll's yes, every pass
            I.Sources.Direct(VS.Obs.Usable, t, fc, 1, 0)
            VS.Drain(t)
        end
        local r = VS.Power(1, 20)
        assert.are.same({ 0, 0 }, { r.est, r.lo })
    end)

    it("keeps Feral Charge's 5-rage rung in Bear Form", function()
        I.Sources.Direct(VS.Obs.CombatStart, 1.5)
        cast(5487, 2)
        local fc = feralCharge()
        I.Sources.Direct(VS.Obs.Usable, 2.5, fc, 0, 1) -- short
        VS.Drain(2.5)
        I.Sources.Direct(VS.Obs.Usable, 3, fc, 1, 0) -- yes: 5 at least
        VS.Drain(3)
        local r = VS.Power(1, 3)
        assert.are.same({ 5, 5 }, { r.est, r.lo })
    end)

    -- Into Bear Form (wowsims forms.go registerShapeshiftSpell, furorRageOnEnterBear): all rage goes, then Furor's 10
    -- (17057's energize) at its rank's chance, 20% a rank (17056 effect 1): certain at 5/5, an unseen roll at 1-4/5 (the
    -- floor, the top 10 higher), none untalented.
    for _, x in ipairs({ { 0, { 0, 0, 0 } }, { 3, { 0, 0, 10 } }, { 5, { 10, 10, 10 } } }) do
        it(("sets rage on a Cat to Bear shift with Furor %d/5 to [%d, %d]"):format(x[1], x[2][2], x[2][3]), function()
            bearSwingCat()
            I.SetTalentRank(I.talents.bySpell[17056], x[1])
            cast(5487, 5)
            local r = VS.Power(1, 5.1)
            assert.are.same(x[2], { r.est, r.lo, r.hi })
            assert.are.equal(0, I.nowErrors, tostring(I.nowError))
        end)
    end

    -- Owner 2026-11-23 (L1809): rage kept in Cat Form is real and decays out of combat (BandProbe2 2026-11-20: 19 -> 8);
    -- only the Bear entry wipes it, then Furor's 10 is credited at 5/5 alone (a 20% a rank roll below: est and lo 0).
    for _, x in ipairs({ { 0, { 0, 0, 0 } }, { 3, { 0, 0, 10 } }, { 5, { 10, 10, 10 } } }) do
        it(
            ("wipes rage decayed in Cat Form at a Bear entry with Furor %d/5 to [%d, %d]"):format(
                x[1],
                x[2][2],
                x[2][3]
            ),
            function()
                bearSwingCat()
                I.SetTalentRank(I.talents.bySpell[17056], x[1])
                I.Sources.Direct(VS.Obs.CombatEnd, 5)
                VS.Drain(5)
                near(7.5, settle(7.5).est) -- 11.25 less three quanta (5, 6, 7)
                cast(5487, 7.5)
                local r = VS.Power(1, 7.6)
                assert.are.same(x[2], { r.est, r.lo, r.hi })
                assert.are.equal(0, I.nowErrors, tostring(I.nowError))
            end
        )
    end

    -- Furor 3/5's unseen roll leaves the top 10 over the estimate. The estimate rests at its beat at 13; the top keeps
    -- the same grid (6, 7, ...) in whole quanta, so it never sits under a stepped truth, and the read ahead of the fold
    -- takes the same quanta as the fold, also in the update where the estimate comes to rest.
    it(
        "drops the top in whole quanta on the decay's grid once the estimate rests, read ahead and folded alike",
        function()
            I.SetTalentRank(I.talents.bySpell[17056], 3)
            bearSwingCat()
            I.Sources.Direct(VS.Obs.CombatEnd, 5)
            VS.Drain(5)
            local h = VS.Power(1, 5).hi -- after the first quantum, at once
            local function top(t) -- a quantum at each whole second after 5
                local v = h - 1.25 * math.floor(t - 5)
                return v > 0 and v or 0
            end
            for _, t in ipairs({ 12.5, 13.2, 14.5, 16.5, 21.5, 40 }) do
                near(top(t), VS.Power(1, t).hi) -- read ahead from 5
            end
            local r = VS.Power(1, 14.5)
            local ahead = { r.est, r.lo, r.hi }
            assert.is_true(ahead[3] > 0)
            r = settle(14.5) -- one fold from 5: the estimate rests in it
            assert.are.same(ahead, { r.est, r.lo, r.hi })
            for _, t in ipairs({ 16.5, 21.5, 40 }) do
                near(top(t), settle(t).hi)
            end
        end
    )

    -- A top risen over the resting estimate out of combat (Bear Form at Furor 3/5: [0, 10]) has no grid of its own: its
    -- first quantum an interval after the decay picks it up, the latest a truth's can come.
    it("drops a top risen over the resting estimate out of combat no sooner than an interval on", function()
        I.SetTalentRank(I.talents.bySpell[17056], 3)
        cast(5487, 10)
        near(10, VS.Power(1, 10.9).hi)
        near(10, settle(10.9).hi)
        assert.are.equal(0, settle(30).hi)
    end)

    -- The same while an older top still falls on the decay's grid (5, 6, ... its next quantum at 15): the reset's top
    -- leaves that grid and starts its own, an interval after the decay picks it up.
    it("restarts the top's quanta at a reset out of combat while an older top still falls", function()
        I.SetTalentRank(I.talents.bySpell[17056], 3)
        bearSwingCat()
        I.Sources.Direct(VS.Obs.CombatEnd, 5)
        VS.Drain(5)
        assert.is_true(settle(14.5).hi > 0) -- the estimate rests since 13, the top above it
        cast(5487, 14.6) -- Cat to Bear: [0, 10]
        near(10, VS.Power(1, 15.5).hi) -- no quantum at the old grid's 15
        near(10, settle(15.5).hi)
        assert.are.equal(0, settle(30).hi)
    end)

    -- wowsims talents_balance.go applyNaturesGrace, its Balance log: under Nature's Grace a GCD takes the 10% cast speed
    -- and, on the buff's class mask, the 10% cut: Moonfire 1.227 s, Innervate 1.364 s, 1.5 s without it.
    it("cuts the GCD under Nature's Grace: 1.227 s on its mask's spells, 1.364 s on the others", function()
        local function gcdOf(id, t)
            cast(id, t)
            return VS.Gcd(t + 0.05).est - t
        end
        near(1.5, gcdOf(8921, 2)) -- Moonfire, no buff
        I.AuraModel(1, I.auras.bySpell[16886], 4, 30, 1, 4, VS.Obs.CastSuccess, false)
        assert.is_true(math.abs(gcdOf(8921, 5) - 1.5 / 1.1 * 0.9) < 0.002)
        assert.is_true(math.abs(gcdOf(29166, 8) - 1.5 / 1.1) < 0.002)
        assert.are.equal(0, I.nowErrors, tostring(I.nowError))
    end)

    it("opens each GCD at its kind's length across shifts, a hard cast's included (GCD kinds §1.6)", function()
        local Direct, Obs = I.Sources.Direct, VS.Obs
        local function gcd(t, len) -- the GCD spell's edges around our cast at t: its duration as GcdInfo answers it
            Direct(Obs.Cooldown, t, 0, 1, 1)
            VS.Drain(t + 0.03)
            local _, d = VS.GcdInfo(t + 0.03)
            Direct(Obs.Cooldown, t + len, 0, 0, 1)
            VS.Drain(t + len + 0.01)
            return d
        end
        cast(5221, 2) -- Shred x2: the totem kind learns 1.0
        gcd(2, 1)
        cast(5221, 4)
        gcd(4, 1)
        assert.are.same({ 0, 1 }, I.gcdLearned)
        cast(5487, 6) -- Bear Form: the spell kind, not the last learned length
        assert.are.equal(1.5, gcd(6, 1.5))
        cast(768, 8) -- Cat Form
        gcd(8, 1.5)
        cast(5221, 10)
        assert.are.equal(1, gcd(10, 1))
        ctl.form = 0 -- a manual unshift (no cast), then Healing Touch's hard cast
        ctl.Fire("UPDATE_SHAPESHIFT_FORM")
        ctl.now, ctl.casting = 12, { 12000, 15500 }
        ctl.Fire("UNIT_SPELLCAST_START", "player", "Cast-2", 5185)
        ctl.Tick(12.01)
        ctl.casting = nil
        assert.are.equal(1.5, gcd(12.02, 1.5))
        assert.is_truthy(VS.Snapshot():find("learned=1.5000/1.0000", 1, true))
    end)

    -- L578: the Cat Form passive's GCD mod (pin e5a9cd2a2d spells_auto_gen.go:2014, 3025 effect 4: -500 ms on Faerie
    -- Fire's mask) makes Faerie Fire a 1 s GCD in Cat Form; the Bear Form passives carry no GCD mod (1178, 9635).
    it("opens Faerie Fire's GCD at the totem kind's learned length in Cat Form, the spell kind's otherwise", function()
        local Direct, Obs = I.Sources.Direct, VS.Obs
        local function gcd(t, len)
            Direct(Obs.Cooldown, t, 0, 1, 1)
            VS.Drain(t + 0.03)
            local _, d = VS.GcdInfo(t + 0.03)
            Direct(Obs.Cooldown, t + len, 0, 0, 1)
            VS.Drain(t + len + 0.01)
            return d
        end
        cast(770, 2) -- caster form: the spell kind
        near(1.5, gcd(2, 1.5))
        cast(768, 4) -- Cat Form
        gcd(4, 1.5)
        cast(5221, 6) -- Shred: the totem kind learns 0.95
        gcd(6, 0.95)
        local learned = I.Quantise(0.95)
        cast(770, 8)
        near(learned, gcd(8, 0.95)) -- the cat's 1 s GCD as the client shows it, not the spell kind's 1.5
        cast(5487, 10) -- Bear Form
        gcd(10, 1.5)
        cast(770, 12)
        near(1.5, gcd(12, 1.5))
        near(1.5, I.gcdLearned[1])
        near(learned, I.gcdLearned[2])
        assert.are.equal(0, I.nowErrors, tostring(I.nowError))
    end)

    it("runs every declared `now` in the context without an error", function()
        local runs = 0
        local t = 2
        for _, a in pairs(w.abilities) do
            if a.now then
                t = t + 1
                cast(a.id, t)
                runs = runs + 1
            end
        end
        assert.are.same({ 0, runs }, { I.nowErrors, I.nowRuns }, tostring(I.nowError))
    end)

    it("makes a covered cast free while Clearcasting is believed up, which the cast then takes", function()
        cast(5221, 2) -- 40 energy left
        I.AuraModel(1, I.auras.bySpell[16870], 3, 18, 1, 3, VS.Obs.CastSuccess, false)
        cast(5221, 4) -- free: only the 10 a second since
        assert.is_nil(VS.Aura("player", 16870, 4.1))
        assert.is_true(math.abs(power(3, 4.1) - 61) < 1e-6)
        cast(5221, 5) -- 70 - 60
        assert.is_true(math.abs(power(3, 5.1) - 11) < 1e-6)
    end)

    -- L576 bug 2: the Prowl-removal walk reads Poised up (permanent) 20 ms before Ravage; Ravage still takes the charge,
    -- so Claw after it pays its full cost.
    it("spends Poised at Ravage even when a plain read saw it up in the cast's frame", function()
        local j, claw = I.auras.bySpell[1328827], I.ab.bySpell[1082]
        ctl.Tick(1.5) -- the build's player walk first: the fake lists no Poised, the read below is the fixture
        VS.Drain(1.5)
        I.Sources.Direct(VS.Obs.Read, 4.98, j, -1, I.ReadOf.Aura + I.AURA_STACK)
        I.Fold(4.99)
        assert.is_not_nil(VS.Aura("player", 1328827, 4.99))
        cast(6785, 5) -- Ravage, discounted
        assert.is_nil(VS.Aura("player", 1328827, 5.1))
        I.clock = 5.1
        assert.are.equal(I.BaseCostOf(claw), I.CostOf(claw))
    end)

    local function avoided(id, castT, t)
        I.Sources.Direct(VS.Obs.Avoided, t, I.ab.bySpell[id], castT, I.HitKind.DODGE)
        VS.Drain(t + 0.01)
    end

    -- re-pin e4ef929e54 (ferocious_bite.go:32-42): a failed Bite gets 80% of its 35 base energy back, and its extra
    -- energy is spent on a landed bite only (refundNowOnAvoid, L1237)
    it("gives an avoided Ferocious Bite 80% of its 35 base energy and all its extra energy back", function()
        I.Sources.Direct(VS.Obs.CombatStart, 1.5)
        I.SetTalentRank(I.talents.bySpell[17056], 5) -- Furor 5/5: the Cat entry keeps the 100
        cast(768, 2)
        cast(22568, 3) -- Bite: 35 of 100, then the 65 left (no Predatory Discipline)
        near(1, power(3, 3.1))
        avoided(22568, 3, 3.1)
        near(1 + 65 + 28 + 1, power(3, 3.2))
    end)

    -- FERAL-SPEND: the same Bite with 3 points read plain before it (the spend fact opens) and its own dodge row: the
    -- points kept, the row is held through PT_AVOID (no refund yet), then undone with the share and the extra energy
    it("holds a dodged Bite's refund while its points are unread, then gives back the same share and extra", function()
        I.Sources.Direct(VS.Obs.CombatStart, 1.5)
        I.SetTalentRank(I.talents.bySpell[17056], 5)
        ctl.Fire("PLAYER_REGEN_DISABLED")
        cast(768, 2)
        ctl.power[4], ctl.powerMax[4], ctl.comboPoints.target = 3, 5, 3
        ctl.now = 2.5
        ctl.Tick(2.5)
        VS.Drain(2.5) -- an in-combat plain read of 3 points before the cast's frame
        assert.are.equal(3, VS.Power(4, 2.5).est)
        ctl.now = 3
        ctl.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 22568)
        ctl.now = 3.004
        ctl.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
        ctl.Tick(3.1)
        VS.Drain(3.1)
        near(1, power(3, 3.1)) -- inside the hold: nothing back yet
        assert.are.equal(0, I.avoidsRun)
        ctl.now = 3.4
        ctl.Tick(3.4)
        VS.Drain(3.4)
        assert.are.equal(1, I.avoidsRun)
        near(1 + 65 + 28 + 3, power(3, 3.4)) -- the 28 share, the 65 extra, 3 regen by 3.4 (the case above: 1 by 3.2)
    end)

    -- re-pin e4ef929e54 (poised.go, EV-0035): an avoided cast spends Poised too; the refund is 80% of what it paid
    it("keeps Poised spent and refunds 80% of the discounted cost when the Claw it priced is dodged", function()
        local j = I.auras.bySpell[1328827]
        I.Sources.Direct(VS.Obs.CombatStart, 1.5)
        I.SetTalentRank(I.talents.bySpell[17056], 5)
        cast(768, 2)
        I.AuraModel(1, j, 2.5, 3600, 1, 2.5, VS.Obs.CastSuccess, false)
        cast(1082, 3) -- Claw: 45 - 10 = 35 of 100
        near(65 + 1, power(3, 3.1))
        avoided(1082, 3, 3.1)
        assert.is_nil(VS.Aura("player", 1328827, 3.2))
        near(65 + 28 + 2, power(3, 3.2))
    end)

    -- re-pin e4ef929e54 (pounce.go): a missed Pounce stuns nothing, applies no bleed and refunds 80% of its 50
    it("takes a missed Pounce's stun and bleed back and refunds 40 energy", function()
        I.Sources.Direct(VS.Obs.CombatStart, 1.5)
        I.SetTalentRank(I.talents.bySpell[17056], 5)
        cast(768, 2)
        cast(9005, 3)
        assert.is_not_nil(VS.Aura("target", 9005, 3.05))
        avoided(9005, 3, 3.1)
        assert.is_nil(VS.Aura("target", 9005, 3.2))
        assert.is_nil(VS.Aura("target", 9007, 3.2))
        near(50 + 40 + 2, power(3, 3.2))
    end)

    it("allocates nothing over 1000 casts with `now` handlers", function()
        function h:ForceUpdate() end -- the fake records each call; Hekili's own only sets fields
        local t = 2
        local bytes = alloc.bytes(function()
            t = t + 1
            cast(1322605, t)
            cast(1822, t + 0.3)
            cast(414644, t + 0.6)
        end, 1000)
        assert.are.equal(0, bytes)
    end)
end)

-- R8: Feral and Guardian (wowsims.com) opt into the Movement toggle; with it OFF their melee strikes wait for melee range.
describe("Forever Druid Movement (R8)", function()
    local headless = require("Game.harness.headless")
    local dlw = require("Forever.helpers.druid_loop_world")
    local PACK = "Feral (wowsims.com)"

    -- The pack's `key` lines of list `group` (nil: the default list).
    local function lines(key, pack, group)
        local f = assert(io.open("src/Hekili_Druid/APLs/" .. (pack or PACK) .. ".simc"))
        local s = f:read("*a")
        f:close()
        local out = {}
        local at = group and ("actions%." .. group .. "%+=/") or "actions%+?=/?"
        for l in s:gmatch("\n(" .. at .. key .. ",[^\n]+)") do
            out[#out + 1] = l
        end
        return out
    end

    local function parse(H, l)
        local parsed = H.Hekili:ParseActionList(l)
        parsed[1].enabled = true
        return parsed[1]
    end

    -- A Cat at `yd` yards from a level 60 target, in combat, energy full, the pack's `key` lines alone (in list `group`
    -- behind the default list's call to it, when given); returns a poll of the first icon with the toggle set.
    local function world(yd, C, pack, key, ptype, group)
        C, pack, key, ptype = C or dlw.Feral, pack or PACK, key or "shred", ptype or 3
        local H = headless.new({ character = C.character(), pack = pack })
        assert.are.same({}, H.loadErrors)
        H.ctl.level.target, H.ctl.distance.target = 60, yd
        H.Fire("PLAYER_TARGET_CHANGED")
        local t = H.ctl.now + 0.2
        assert(headless.cycle(H, t))
        local list, vars = {}, {}
        for _, k in ipairs(type(key) == "table" and key or { key }) do
            for _, l in ipairs(lines(k, pack, group)) do
                list[#list + 1] = parse(H, l)
            end
        end
        -- CN25: the pack's pure variables head its default list; the lines read them
        for _, l in ipairs(lines("variable", pack)) do
            vars[#vars + 1] = parse(H, l)
        end
        local lists = { precombat = {}, default = vars }
        if group then
            vars[#vars + 1], lists[group] = parse(H, lines("call_action_list,name=" .. group, pack)[1]), list
        else
            for _, e in ipairs(list) do
                vars[#vars + 1] = e
            end
        end
        H.Hekili.DB.profile.packs[pack].lists = lists
        H.Hekili:LoadScripts()
        H.Fire("PLAYER_REGEN_DISABLED")
        local VS = H.ns.VirtualState
        local power, full = VS.Power, { est = 100, lo = 100, hi = 100, top = 100, conf = 1 }
        VS.Power = function(pt, now)
            return pt == ptype and full or power(pt, now)
        end
        local out = H.Hekili.Engine.Output.Primary
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        assert.is_true(H.Hekili.Engine.Registry.MovementSpec(C.SPEC)) -- the options row shows (R3)
        return function(movement)
            H.Hekili:FireToggle("movement", movement and "on" or "off")
            t = t + 0.2
            assert(headless.cycle(H, t))
            assert.are.same({}, H.errors)
            return out.recs[1] and out.recs[1].actionName
        end
    end

    -- re-pin ab0f00e4fc (wowsims #1087): one flat list; the gate sits on each line after the move entry
    it("OFF hides Shred outside 5 yd and shows it inside; ON shows it outside too", function()
        local shred = lines("shred")
        assert.are.equal(3, #shred) -- wowsims's two and lane FMT's swap line (other_target=1)
        for _, l in ipairs(shred) do
            assert.matches("&%(toggle%.movement&target%.outside5|target%.within5%)$", l)
        end
        local far, near = world(11), world(3)
        assert.is_nil(far(false))
        assert.are.equal("shred", near(false))
        assert.are.equal("shred", far(true))
    end)

    -- Guardian's Maul (off the GCD, rage full). re-pin ab0f00e4fc (wowsims #1087): one flat list; its Maul line carries
    -- the gate (no Feral Charge clause). Re-pin a4bb3482df: the leveling Maul (before Primal Bite) is gone, the line
    -- itself reads `!action.primal_bite.known|...` (no rage floor upstream).
    it("OFF hides Guardian's Maul outside 5 yd and shows it inside", function()
        local g = "Guardian (wowsims.com)"
        local maul = lines("maul", g)
        assert.are.equal(1, #maul)
        assert.matches("&%(toggle%.movement&target%.outside5|target%.within5%)$", maul[1])
        local function at(yd)
            return world(yd, dlw.Guardian, g, "maul", 1)
        end
        local far, near = at(11), at(3)
        assert.is_nil(far(false))
        assert.are.equal("maul", near(false))
        -- ON at range shows no Maul either (L476, traced): the toggle opens the line's range term, but an on-next-swing
        -- strike's own range check answers yes at any distance (probe W PR7), so the engine reads the target's range
        -- bracket and refuses the strike beyond melee ("target beyond melee range", Engine/Sim/State.lua beyondMelee)
        assert.is_nil(far(true))
    end)
end)

-- Owner deviation R69 (2026-11-06): a Cat that Prowls up to a mob is shown Ravage, the optimal opener (a player who
-- cannot get behind the target simply does not press it); the pack never cancels Prowl; once Prowl is gone the list
-- runs as wowsims's.
describe("Forever Druid Ravage opener (R69)", function()
    local headless = require("Game.harness.headless")
    local dlw = require("Forever.helpers.druid_loop_world")
    local SECRET = require("Game.State.helpers.fake_api").SECRET
    local PACK = "Feral (wowsims.com)"

    -- The icons of a Cat at `yd` yards, energy full, Prowled or not; `combat` seconds into combat (nil: out of it);
    -- `caught` (nil: none): IsStealthed's answer at the pull, with UPDATE_STEALTH and the in-combat walk secret (a mob
    -- that attacks first breaks Prowl: false). The instance too.
    local function recs(yd, prowled, combat, caught)
        local c = dlw.Feral.character()
        c.known[#c.known + 1] = 9867 -- Ravage rank 4 and Prowl rank 3 (the loop world's kit lists neither)
        c.known[#c.known + 1] = 9913
        local H = headless.new({ character = c, pack = PACK })
        assert.are.same({}, H.loadErrors)
        H.ctl.level.target, H.ctl.distance.target = 60, yd
        if prowled then
            H.ctl.auras.player.HELPFUL[1] = { spellId = 9913, expirationTime = H.ctl.now + 3600, applications = 0 }
        end
        H.ctl.stealthed = prowled == true -- Prowl is a stealth: IsStealthed reads it (Sources/Forms.lua)
        H.Fire("UNIT_AURA", "player")
        H.Fire("PLAYER_TARGET_CHANGED")
        local VS = H.ns.VirtualState
        local power, full = VS.Power, { est = 100, lo = 100, hi = 100, top = 100, conf = 1 }
        VS.Power = function(pt, now)
            return pt == 3 and full or power(pt, now)
        end
        local t = H.ctl.now + 0.2
        assert(headless.cycle(H, t))
        if combat then
            H.Fire("PLAYER_REGEN_DISABLED")
            if caught ~= nil then
                H.ctl.auras.player.HELPFUL[1] = SECRET
                H.Fire("UNIT_AURA", "player")
                H.ctl.stealthed = caught
                H.Fire("UPDATE_STEALTH")
            end
            t = t + combat
        else
            t = t + 0.2
        end
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        assert(headless.cycle(H, t))
        assert.are.same({}, H.errors)
        local names = {}
        for i, r in ipairs(H.Hekili.Engine.Output.Primary.recs) do
            names[i] = r.actionName
        end
        return names, H
    end

    local function none(list, key)
        for _, n in ipairs(list) do
            assert.are_not.equal(key, n, table.concat(list, " "))
        end
    end

    it("shows Ravage first, and never cancel_buff, while Prowl is up and the target is in range", function()
        for _, at in ipairs({ { 5 }, { 5, 0.2 }, { 5, 10 } }) do -- out of combat, the pull, Prowl kept in combat
            local list = recs(at[1], true, at[2])
            assert.are.equal("ravage", list[1], table.concat(list, " "))
            none(list, "cancel_buff")
        end
    end)

    it("runs the normal opener once Prowl is gone: no Ravage, no cancel_buff", function()
        local list = recs(5, false, 0.2)
        assert.are.equal("faerie_fire", list[1], table.concat(list, " "))
        none(list, "ravage")
        none(list, "cancel_buff")
    end)

    -- Player report 2 (hotfix 0.8.6, L1239): caught from Prowl, IsStealthed reads false at UPDATE_STEALTH: the
    -- believed Prowl goes down, so neither Ravage nor Pounce is usable. A secret answer changes nothing and raises
    -- nothing (Sources/Forms.lua): the believed Prowl stands.
    it("drops the believed Prowl when IsStealthed reads false in combat; a secret answer leaves it", function()
        local list, H = recs(5, true, 0.2, false)
        none(list, "ravage")
        local S = H.Hekili.State
        S.reset("Primary", true)
        assert.are.same({ false, false, false }, { S.buff.prowl.up, (S:IsUsable("ravage")), (S:IsUsable("pounce")) })
        list, H = recs(5, true, 0.2, SECRET)
        assert.are.equal("ravage", list[1], table.concat(list, " "))
        H.Hekili.State.reset("Primary", true)
        assert.is_true(H.Hekili.State.buff.prowl.up)
    end)
end)

-- re-pin ab0f00e4fc (wowsims #1087): the adaptive list is one flat list at every enemy count (no 2/3-target groups;
-- the 0.9 owner deviation L1169 that omitted them is gone with them).
describe("Forever Druid 2-3 enemies (wowsims #1087)", function()
    local headless = require("Game.harness.headless")
    local dlw = require("Forever.helpers.druid_loop_world")
    local PACK = "Feral (wowsims.com)"

    -- The icons of a Cat in melee range, energy full, Faerie Fire on the target, 1 s into combat with `n` enemies.
    local function recs(n)
        local H = headless.new({ character = dlw.Feral.character(), pack = PACK })
        assert.are.same({}, H.loadErrors)
        H.ctl.level.target, H.ctl.distance.target = 60, 3
        H.ctl.auras.target.HARMFUL[1] = { spellId = 9907, expirationTime = H.ctl.now + 40, applications = 0 }
        H.Fire("UNIT_AURA", "target")
        H.Fire("PLAYER_TARGET_CHANGED")
        H.ns.getNumberTargets = function()
            return n, n
        end
        local VS = H.ns.VirtualState
        local power, full = VS.Power, { est = 100, lo = 100, hi = 100, top = 100, conf = 1 }
        VS.Power = function(pt, now)
            return pt == 3 and full or power(pt, now)
        end
        local t = H.ctl.now + 0.2
        assert(headless.cycle(H, t))
        H.Fire("PLAYER_REGEN_DISABLED")
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        assert(headless.cycle(H, t + 1))
        assert.are.same({}, H.errors)
        local names = {}
        for i, r in ipairs(H.Hekili.Engine.Output.Primary.recs) do
            names[i] = r.actionName
        end
        return table.concat(names, " ")
    end

    -- re-pin f93a490633: Guardian's list has two lines that count enemies again (the describe below); Feral's none
    it("calls no action list in Feral or Guardian and reads no enemy count but in Guardian's two lines", function()
        for _, p in ipairs({ PACK, "Guardian (wowsims.com)" }) do
            local f = assert(io.open("src/Hekili_Druid/APLs/" .. p .. ".simc"))
            local s = f:read("*a")
            f:close()
            -- (TRK-3) Guardian's one call is wowsims's reactive defensive trinkets group, no enemy count
            s = s:gsub("call_action_list,name=reactive_defensive_trinkets", "")
            assert.is_nil(s:find("call_action_list", 1, true), p)
            local _, n = s:gsub("active_enemies", "")
            assert.are.equal(p == PACK and 0 or 2, n, p)
        end
    end)

    it("shows the single-target strikes at 2 and 3 enemies as at 1 and 4", function()
        local one = recs(1)
        assert.matches("shred", one)
        for _, n in ipairs({ 2, 3, 4 }) do
            assert.are.equal(one, recs(n), n .. " enemies")
        end
    end)
end)

-- re-pin f93a490633 (REPIN-135-DRUID; upstream 87a2622fa1, c36977f716): at 2+ enemies Lacerate to five stacks on the
-- target, refreshed under 7 s, before Swipe, the filler at 3+; one enemy as before. Both packs: Feral runs Guardian's
-- lists in Bear Form. (Upstream's Lacerate on the second target is not translated: recipe header.)
describe("Forever Druid bear strikes by enemy count (f93a490633)", function()
    local headless = require("Game.harness.headless")
    local dlw = require("Forever.helpers.druid_loop_world")

    -- The first of Lacerate and Swipe in a rage-rich bear's icons with `n` enemies and our Lacerate on the target at
    -- `stacks` with `left` s.
    local function strike(pack, n, stacks, left)
        local H = headless.new({ character = dlw.Guardian.character(), pack = pack })
        assert.are.same({}, H.loadErrors)
        H.ctl.level.target, H.ctl.distance.target = 60, 3
        H.ctl.auras.target.HARMFUL[1] = { spellId = 9907, expirationTime = H.ctl.now + 40, applications = 0 }
        H.ctl.auras.target.HARMFUL[2] = {
            spellId = 1328617,
            expirationTime = H.ctl.now + left,
            duration = 15,
            applications = stacks,
            sourceUnit = "player",
        }
        H.Fire("UNIT_AURA", "target")
        H.Fire("PLAYER_TARGET_CHANGED")
        H.ns.getNumberTargets = function()
            return n, n
        end
        local VS = H.ns.VirtualState
        local power, full = VS.Power, { est = 100, lo = 100, hi = 100, top = 100, conf = 1 }
        VS.Power = function(pt, now)
            return pt == 1 and full or power(pt, now)
        end
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        assert(headless.cycle(H, H.ctl.now + 0.2))
        assert.are.same({}, H.errors)
        for _, r in ipairs(H.Hekili.Engine.Output.Primary.recs) do
            if r.actionName == "lacerate" or r.actionName == "swipe_bear" then
                return r.actionName
            end
        end
    end

    for _, pack in ipairs({ "Guardian (wowsims.com)", "Feral (wowsims.com)" }) do
        it(pack .. " in Bear Form: Swipe fills at 3+ once five Lacerates hold, Lacerate otherwise", function()
            local at = {}
            for _, c in ipairs({ { 1, 5, 14 }, { 2, 5, 14 }, { 3, 5, 14 }, { 4, 5, 14 }, { 3, 3, 14 }, { 3, 5, 6 } }) do
                at[#at + 1] = strike(pack, unpack(c))
            end
            assert.are.same({ "lacerate", "lacerate", "swipe_bear", "swipe_bear", "lacerate", "lacerate" }, at)
        end)
    end
end)

-- Claw vs Shred (owner L597-L603): a Shred line runs while `settings.behind` is on or the target is not attacking us
-- (target.is_targeting_player), and with Shredding Attacks at 2+ ranks or Clearcasting up; the Claw line takes the
-- other cases at Claw's own cost. The pack's Shred and Claw lines alone, a Cat in melee range, in combat.
describe("Forever Druid's Balance potions (f93a490633)", function()
    local headless = require("Game.harness.headless")
    local dlw = require("Forever.helpers.druid_loop_world")

    -- the two potions among the icons at `share` of full mana, both in the bags, the Potions toggle `toggle`
    local function potions(share, toggle)
        local ch = dlw.Balance.character()
        local H = headless.new({ character = ch, pack = "Balance (wowsims.com)" })
        assert.are.same({}, H.loadErrors)
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        for _, item in ipairs({ 13444, 250937 }) do
            H.ctl.itemCount[item], H.ctl.itemUsable[item] = 1, true
        end
        H.Hekili:FireToggle("potions", toggle)
        H.Fire("PLAYER_REGEN_DISABLED")
        local VS, at = H.ns.VirtualState, share * ch.power.max
        local power, pool = VS.Power, { est = at, lo = at, hi = at, top = at, conf = 1 }
        VS.Power = function(pt, now)
            return pt == 0 and pool or power(pt, now)
        end
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        assert(headless.cycle(H, H.ctl.now + 0.2))
        assert.are.same({}, H.errors)
        local out, recs = {}, H.Hekili.Engine.Output.Primary
        for i = 1, recs.count do
            local key = recs.recs[i].actionName
            if key == "major_mana_potion" or key == "major_spellblasting_potion" then
                out[#out + 1] = i .. " " .. key
            end
        end
        return out
    end

    -- wowsims's two rows: the mana potion under 80%, else the offensive one; one cooldown, so never both
    it("drinks Major Spellblasting Potion from 80% mana up, Major Mana Potion below, never both", function()
        assert.are.same({ "1 major_spellblasting_potion" }, potions(0.95, "on"))
        assert.are.same({ "1 major_mana_potion" }, potions(0.5, "on"))
        assert.are.same({}, potions(0.95, "off"))
    end)
end)

describe("Forever Druid Claw vs Shred (L602)", function()
    local headless = require("Game.harness.headless")
    local dlw = require("Forever.helpers.druid_loop_world")
    local SECRET = require("Game.State.helpers.fake_api").SECRET
    local PACK = "Feral (wowsims.com)"

    -- re-pin ab0f00e4fc (wowsims #1087): the Shred and Claw lines sit in the one default list
    local function lines(key)
        local f = assert(io.open("src/Hekili_Druid/APLs/" .. PACK .. ".simc"))
        local s = f:read("*a")
        f:close()
        local out = {}
        for l in s:gmatch("\n(actions%+?=/?" .. key .. ",[^\n]+)") do
            out[#out + 1] = l
        end
        return out
    end

    -- The first icon of a Cat with `o.shredding` ranks of Shredding Attacks and Ferocity 5/5 (Claw 40), `o.energy`
    -- energy (100), the client's targettarget answer `o.tt` (nil: not us), Clearcasting up when `o.cc`, and
    -- `settings.behind` as `o.behind`.
    local function first(o)
        local c = dlw.Feral.character()
        c.talents[16966], c.talents[16934] = o.shredding, 5
        local H = headless.new({ character = c, pack = PACK })
        assert.are.same({}, H.loadErrors)
        H.ctl.level.target, H.ctl.distance.target = 60, 3
        H.ctl.unitIs.targettarget = o.tt
        if o.cc then
            H.ctl.auras.player.HELPFUL[1] = { spellId = 16870, expirationTime = H.ctl.now + 15, applications = 0 }
        end
        H.Fire("UNIT_AURA", "player")
        H.Fire("PLAYER_TARGET_CHANGED")
        local list = {}
        for _, k in ipairs({ "variable", "shred", "claw" }) do -- CN25: the pure variables the lines read first
            for _, l in ipairs(lines(k)) do
                local parsed = H.Hekili:ParseActionList(l)
                parsed[1].enabled = true
                list[#list + 1] = parsed[1]
            end
        end
        H.Hekili.DB.profile.packs[PACK].lists = { precombat = {}, default = list }
        assert.is_true(H.ns.SetSpecSetting(dlw.Feral.SPEC, "behind", o.behind or false))
        H.Hekili:LoadScripts()
        H.Fire("PLAYER_REGEN_DISABLED")
        local VS = H.ns.VirtualState
        local e = o.energy or 100
        local power, fixed = VS.Power, { est = e, lo = e, hi = e, top = e, conf = 1 }
        VS.Power = function(pt, now)
            return pt == 3 and fixed or power(pt, now)
        end
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        assert(headless.cycle(H, H.ctl.now + 0.2))
        assert.are.same({}, H.errors)
        local r = H.Hekili.Engine.Output.Primary.recs[1]
        return r and r.actionName, r and r.wait
    end

    -- two adjacent Claw lines (since e4ef929e54), one recipe condition (the OR of wowsims's two, the second guarded)
    it("guards every Shred line, and the Claw lines, by position, the talent and Clearcasting", function()
        local shred, claw = lines("shred"), {}
        for _, l in ipairs(lines("claw")) do -- wowsims's Claw lines (lane FMT's swap line has its own terms)
            if not l:find("other_target=", 1, true) then
                claw[#claw + 1] = l
            end
        end
        local S = "(settings.behind|!target.is_targeting_player)&(talent.improved_shred.rank>=2|buff.clearcasting.up)"
        local C = "(!settings.behind&target.is_targeting_player|talent.improved_shred.rank<2&!buff.clearcasting.up)"
        assert.are.equal(3, #shred) -- wowsims's two and lane FMT's swap line, which carries the guard too
        for _, l in ipairs(shred) do
            assert.is_truthy(l:find(S, 1, true), l)
        end
        assert.are.equal(2, #claw)
        assert.are.equal(claw[1], claw[2])
        assert.is_truthy(claw[1]:find(C, 1, true), claw[1])
        assert.is_nil(claw[1]:find("action.shred.ready", 1, true))
        assert.is_nil(claw[1]:find("action.shred.cost", 1, true))
    end)

    it("shows Claw at its own 40 energy while the target attacks us, Clearcasting or not", function()
        local name, wait = first({ shredding = 3, tt = "player", energy = 40 })
        assert.are.same({ "claw", 0 }, { name, wait }) -- now, not after pooling to Shred's 42
        assert.are.equal("claw", first({ shredding = 3, tt = "player", cc = true }))
    end)

    it("shows Shred from behind with Shredding Attacks 2+, or while the behind setting is on", function()
        assert.are.equal("shred", first({ shredding = 3 }))
        assert.are.equal("shred", first({ shredding = 2, tt = "player", behind = true }))
    end)

    it("shows Claw even from behind with Shredding Attacks 0-1, and Shred under Clearcasting", function()
        assert.are.equal("claw", first({ shredding = 0 }))
        assert.are.equal("claw", first({ shredding = 1, behind = true }))
        assert.are.equal("shred", first({ shredding = 1, cc = true }))
    end)

    it("reads a secret targettarget as behind", function()
        assert.are.equal("shred", first({ shredding = 3, tt = SECRET }))
    end)
end)

-- Lane cdm-facts item 2 (L1763, L1764): a Rake whose avoid row never reaches its ticket (the swing tie took it, or it
-- was lost) falls back to the Cooldown Manager verdict. The verdict is judged only in a Hekili update; the belief's
-- deadline wake forces one at cast + W, so the record closes then, not at the next cast's own update (Claw's).
describe("Forever Druid missed Rake closed by the Cooldown Manager at its deadline (cdm-facts item 2)", function()
    local headless = require("Game.harness.headless")
    local dlw = require("Forever.helpers.druid_loop_world")
    local H, S, VS, I, item, t

    before_each(function()
        local C = dlw.Feral
        H = headless.new({ character = C.character(), pack = C.PACK })
        assert.are.same({}, H.loadErrors)
        S, VS, I = H.Hekili.State, H.ns.VirtualState, H.ns.VirtualStateInternal
        local ctl = H.ctl
        ctl.viewer.sets[2] = { 950 }
        ctl.viewer.infos[950] = { spellID = 1822 }
        item = ctl.ViewerItem("BuffIconCooldownViewer", 1, 950)
        H.Fire("COOLDOWN_VIEWER_DATA_LOADED") -- the map, out of combat
        ctl.inRange.target, ctl.level.target, ctl.power[3] = true, 60, 100
        H.Fire("PLAYER_TARGET_CHANGED")
        ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        t = ctl.now + 1
        assert.is_true(headless.cycle(H, t))
        -- a landed Rake proves the item: lit, then dark (a dispel closes it, rule 1)
        t = t + 1
        ctl.now = t
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-prove", 9904)
        ctl.ViewerAura(item, "target", 1822)
        assert.is_true(headless.cycle(H, t + 0.1))
        assert.is_true(headless.cycle(H, t + 0.6)) -- lit past REFRESH_LAG: its silence may close it (D14)
        ctl.ViewerClear(item)
        assert.is_true(headless.cycle(H, t + 1.1))
        assert.is_nil(VS.Aura("target", 1822, t + 1.1))
        assert.is_true(I.PRESENCE.viewer.proven[950])
    end)

    it("forces a cycle at cast + W, whose drain closes the Rake: no other update needed", function()
        t = t + 2
        H.ctl.now = t
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-missed", 9904) -- its row never comes; no light
        assert.is_true(headless.cycle(H, t + 0.1))
        assert.is_not_nil(VS.Aura("target", 1822, t + 0.1))
        local engine = H.ns.EngineFrame
        local f = I.Events.frame
        local W = I.auraVerdict.W[I.AURA_UNIT + I.auras.bySpell[1822]]
        engine.criticalUpdate = false
        H.ctl.now = t + W - 0.01
        f.__scripts.OnUpdate(f, 0.01)
        assert.is_false(engine.criticalUpdate)
        H.ctl.now = t + W
        f.__scripts.OnUpdate(f, 0.01) -- the deadline: the belief asks the core for one cycle
        assert.is_true(engine.criticalUpdate)
        assert.is_true(headless.cycle(H, t + W + 0.01))
        assert.is_nil(VS.Aura("target", 1822, t + W + 0.01))
        S.reset("Primary", true)
        assert.is_false(S.debuff.rake.up)
        assert.are.same({}, H.errors)
    end)

    -- Item 3 (L448, L450): the global window comes from the measured cast-to-light latency; an instant's own window is
    -- W0, and the charge's root, whose item lit 863 ms after the cast (the charge travels), gets its own from the
    -- pack's velocity.
    it("windows: Rake's verdict window is W0 (0.5 s); Feral Charge's root covers a full-range charge", function()
        local k = function(key)
            return I.AURA_UNIT + I.auras.byKey[key]
        end
        t = t + 2
        H.ctl.now = t
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-w1", 9904)
        assert.is_true(headless.cycle(H, t + 0.1))
        assert.are.equal(0.5, I.auraVerdict.W[k("rake")])
        I.ab.rMax[I.ab.bySpell[1238122]] = 25 -- the client's maxRange (the fake's default is 5)
        t = t + 2
        H.ctl.now = t
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-w2", 1238122)
        assert.is_true(headless.cycle(H, t + 0.1))
        assert.is_not_nil(VS.Aura("target", 19675, t + 0.1))
        local w = I.auraVerdict.W[k("feral_charge_effect")]
        assert.is_true(math.abs(w - (25 / 21 + 0.5)) < 1e-9, w) -- a full 25 yd charge at 21 yd/s, then TOL
        assert.are.same({}, H.errors)
    end)

    -- fix round 1 I3: Hurricane's debuff lights at its first tick (tick_time 1), about 1 s after the cast, but its `now`
    -- writes it at the cast; a verdict at cast + W0 would close a landed Hurricane and strike its item every cast
    it("Hurricane's aura is off the Cooldown Manager (the pack's cdm = false reaches the build)", function()
        assert.are.equal(false, I.def.auras[I.auras.byKey["hurricane"]].cdm)
        assert.is_nil(I.def.auras[I.auras.byKey["rake"]].cdm) -- control: on
    end)
end)

-- Player report 3 (hotfix 0.8.6, L1239): an avoided recast of a running Rake. The belief's avoid undo puts the first
-- application back; the core's `missable` reset hook must leave it (it removes only the missed cast's own application),
-- so `debuff.rake.up` holds with the first application's remains and the next Rake waits. Through the real engine.
describe("Forever Druid Rake after an avoided recast (hotfix 0.8.6)", function()
    local headless = require("Game.harness.headless")
    local dlw = require("Forever.helpers.druid_loop_world")
    local H, S, VS, spec, t

    before_each(function()
        local C = dlw.Feral
        H = headless.new({ character = C.character(), pack = C.PACK })
        assert.are.same({}, H.loadErrors)
        S, VS, spec = H.Hekili.State, H.ns.VirtualState, H.Hekili.Class.specs[C.SPEC]
        H.ctl.inRange.target, H.ctl.level.target, H.ctl.power[3] = true, 60, 100
        H.Fire("PLAYER_TARGET_CHANGED")
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        t = H.ctl.now + 1
        assert.is_true(headless.cycle(H, t))
    end)

    -- A Rake at t + dt with the target's outcome `act` in its frame, then one display cycle.
    local function rake(dt, act)
        t = t + dt
        H.ctl.now = t
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. t, 9904)
        H.Fire("UNIT_COMBAT", "target", act, "", act == "WOUND" and 40 or 0, 1)
        assert.is_true(headless.cycle(H, t + 0.1))
        return t
    end

    it("keeps the first application up when the recast is dodged, with its remains", function()
        local first = rake(1, "WOUND")
        local expiry = VS.Aura("target", 1822, first + 0.1).est
        rake(2, "DODGE")
        assert.are.equal(expiry, VS.Aura("target", 1822, t + 0.1).est) -- the belief put the first one back
        assert.is_true(spec.missedAt.rake > 0) -- the recast's SPELL_MISSED row reached the core's hook
        t = t + 0.5
        assert.is_true(headless.cycle(H, t))
        S.reset("Primary", true)
        assert.is_true(S.debuff.rake.up)
        assert.is_true(math.abs(S.debuff.rake.remains - (expiry - t)) < 0.01, tostring(S.debuff.rake.remains))
        assert.are.same({}, H.errors)
    end)

    -- Review M2: the belief's avoid undo already closed this record, so the core's `missable` hook is not what takes it
    -- down here. The real-chain proof that the hook removes a missed first cast is warlock_spec's EVADE case ("resisted
    -- or evaded by a row 0.15 s after the cast": the belief keeps the record, the core's stamp match drops it).
    -- Fix A (L1763): live, about 10% of cat instants log their target row 1-20 ms before their success, while the
    -- ticket is still COMMITTED (opened at SENT). The row is held and paid at the success, so the dodged Rake is down
    -- in the cast's own cycle: the APL's `!debuff.rake.up` holds and Claw never shows in its place.
    it("fix A: a Rake dodged with its row logged 15 ms before its success is down in the cast's own cycle", function()
        t = t + 1
        H.ctl.now = t - 0.1
        H.Fire("UNIT_SPELLCAST_SENT", "player", "Mob", "Cast-early", 9904)
        H.ctl.now = t - 0.015
        H.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
        H.ctl.now = t
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-early", 9904)
        assert.is_true(headless.cycle(H, t + 0.1))
        assert.is_nil(VS.Aura("target", 1822, t + 0.1))
        assert.is_true(spec.missedAt.rake > 0) -- the SPELL_MISSED row reached the core's hook
        S.reset("Primary", true)
        assert.is_false(S.debuff.rake.up)
        assert.are.same({}, H.errors)
    end)

    it("leaves a dodged first Rake down", function()
        rake(1, "DODGE")
        t = t + 0.5
        assert.is_true(headless.cycle(H, t))
        S.reset("Primary", true)
        assert.is_false(S.debuff.rake.up)
        assert.are.same({}, H.errors)
    end)
end)

-- FERAL-SPEND (L2125): Rip and Ferocious Bite declare their points' spend in `now`, so the spend fact (Families/Now.lua,
-- RP-ROG part 2) decides them: a plain read showing the points fallen proves the landing (wowsims rip.go:29-33 and
-- ferocious_bite.go: only a landed finisher spends them), so a dodge row in the cast's frame is another's and refunds
-- nothing; points kept and a row: the row's verdict stands, undone once after the fact's hold (PT_AVOID).
describe("Forever Druid finishers' spend fact (FERAL-SPEND)", function()
    local headless = require("Game.harness.headless")
    local dlw = require("Forever.helpers.druid_loop_world")
    local POINTS, ENERGY = 4, 3
    local H, VS, I, t

    before_each(function()
        local C = dlw.Feral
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
        assert.is_true(headless.cycle(H, t)) -- an in-combat plain read of 3 points before the cast: the fact opens
        assert.are.equal(3, VS.Power(POINTS, t).est)
    end)

    -- The finisher `id`'s known rank at t + 1, the target's row `act` (nil: none) in its frame and the points `after`
    -- from its success on; one cycle inside the hold, one past it. Returns the avoids run inside and after the hold.
    local function finisher(id, act, after)
        t = t + 1
        H.ctl.now = t
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. t, VS.KnownID(id))
        if act then
            H.Fire("UNIT_COMBAT", "target", act, "", 0, 1)
        end
        H.ctl.power[POINTS], H.ctl.comboPoints.target = after, after
        H.Fire("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
        assert.is_true(headless.cycle(H, t + 0.1))
        local inside = I.avoidsRun
        assert.is_true(headless.cycle(H, t + 0.5))
        assert.are.same({}, H.errors)
        return inside, I.avoidsRun
    end

    for _, f in ipairs({ { "rip", 1079 }, { "ferocious_bite", 1328618 } }) do
        local key, id = f[1], f[2]
        it(key .. ": a dodge row in its frame and the points fallen: landed, the row refunds nothing", function()
            assert.are.same({ 0, 0 }, { finisher(id, "DODGE", 0) })
        end)
        it(key .. ": a dodge row and the points kept: held through the hold, then undone once", function()
            assert.are.same({ 0, 1 }, { finisher(id, "DODGE", 3) })
        end)
        it(key .. ": no row and the points kept: silent, the cast stays landed", function()
            assert.are.same({ 0, 0 }, { finisher(id, nil, 3) })
        end)
        -- (FERAL-SPEND review M3) the captures' late Bite: the points fall 0.134 s after the success, inside the hold
        it(key .. ": a dodge row, the points kept at the first read and fallen at the next: landed", function()
            t = t + 1
            H.ctl.now = t
            H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. t, VS.KnownID(id))
            H.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            H.Fire("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
            assert.is_true(headless.cycle(H, t + 0.05)) -- 3 points still
            H.ctl.power[POINTS], H.ctl.comboPoints.target = 0, 0
            H.Fire("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
            assert.is_true(headless.cycle(H, t + 0.15))
            assert.is_true(headless.cycle(H, t + 0.5))
            assert.are.same({}, H.errors)
            assert.are.equal(0, I.avoidsRun)
        end)
    end

    -- SPEND-HI (L2127, owner belief-range-is-a-range): energy secret in combat as live, so only the belief's range
    -- holds it. Rip (30) at 100: a dodge with the points kept is refunded 24 at its success, so at +0.1 s the truth is
    -- 70 + 24 + 1 regen = 95; the hold must keep it under hi, never under lo. Landed (points fallen), hi is as with no
    -- row at all.
    local SECRET = require("Game.State.helpers.fake_api").SECRET
    local function ripHeld(act, after)
        H.ctl.power[ENERGY] = SECRET
        t = t + 1
        H.ctl.now = t
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. t, VS.KnownID(1079))
        if act then
            H.Fire("UNIT_COMBAT", "target", act, "", 0, 1)
        end
        H.ctl.power[POINTS], H.ctl.comboPoints.target = after, after
        H.Fire("UNIT_POWER_FREQUENT", "player", "COMBO_POINTS")
        assert.is_true(headless.cycle(H, t + 0.1))
        return VS.Power(ENERGY, t + 0.1)
    end
    it("rip dodged, points kept: during the hold hi holds the refunded truth, lo stays under it", function()
        local p = ripHeld("DODGE", 3)
        assert.are.equal(0, I.avoidsRun)
        assert.is_true(
            p.hi >= 95 - 1e-6 and p.lo <= 95,
            ("lo %.2f est %.2f hi %.2f, truth 95"):format(p.lo, p.est, p.hi)
        )
        assert.is_true(math.abs(p.est - 71) < 0.2, ("est %.2f: no refund yet"):format(p.est))
    end)
    it("rip dodged in its frame but its points fallen: landed, hi as with no row (no lift left)", function()
        local p = ripHeld("DODGE", 0)
        assert.is_true(p.hi < 72 and p.lo <= 71, ("lo %.2f hi %.2f, truth 71"):format(p.lo, p.hi))
    end)
end)

-- The harness worlds' shift entry rules come from the class file's swap_form (tests/Forever/helpers/druid_world.lua):
-- the same rules as the belief's (owner L1809, 2026-11-23): Bear wipes rage, then Furor's 10 at 5/5 alone; Cat keeps
-- Furor's share of the energy, rage untouched.
describe("Forever Druid harness entry rules by Furor rank", function()
    local dw = require("Forever.helpers.druid_world")
    it("wipes rage into Bear Form and credits Furor's 10 at 5/5 only; keeps rank/5 of energy into Cat Form", function()
        local function at(rule, cur)
            return type(rule) == "function" and rule(nil, nil, nil, cur) or rule
        end
        local got = {}
        for _, f in ipairs({ 0, 3, 5 }) do
            local bear, cat = dw.entryRules("bear_form", f), dw.entryRules("cat_form", f)
            got[#got + 1] =
                { at(bear[dw.RAGE], 40), at(bear[dw.ENERGY], 40), at(cat[dw.RAGE], 40), at(cat[dw.ENERGY], 40) }
        end
        assert.are.same(
            { { "zero", "keep", "keep", "zero" }, { "zero", "keep", "keep", 24 }, { 10, "keep", "keep", "keep" } },
            got
        )
    end)
end)
