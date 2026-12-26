-- tests/Forever/shaman_spec.lua: the Forever Shaman class file's registrations against the Forever DB2 (build
-- 1.60.1.70338, wowdb), loaded headless through the recording stand-in (helpers/load_druid.lua with Shaman.lua), its
-- handlers and `now` lines (the totem summons, Lightning Shield's charges, Maelstrom Weapon, the shocks' shared
-- cooldown, the imbues), the focus lines, and the class through the real engine (headless.lua): every `now` in
-- VirtualState's context, a summon's modelled slot read by the simulation in combat, the imbue reminder before combat.
-- What Hekili does with the rest is verified in game (the checkpoint list, docs/dev/layout.md).
local ld = require("Forever.helpers.load_druid")
local headless = require("Game.harness.headless")

local FILE = "src/Hekili_Shaman/Shaman.lua"
local SECRET = require("Game.State.helpers.fake_api").SECRET

-- key = { spell IDs in rank order, the top rank's mana cost, cooldown, gcd }, from the DB2 (`wowdb spell <name>`;
-- Stormstrike's, Chain Lightning's and Mana Tide Totem's costs and its Forever-only rank 4 (1325256) from wowsims/forever's
-- spell data, absent from the DB2 at 70338): the cooldown is the larger of RecoveryTime and CategoryRecoveryTime; gcd
-- "spell" for 1.5 s, "totem" for 1.0 s, "off" for none.
local KIT = {
    lightning_bolt = { { 403, 529, 548, 915, 943, 6041, 10391, 10392, 15207, 15208 }, 220, 0, "spell" },
    lightning_shield = { { 324, 325, 905, 945, 8134, 10431, 10432 }, 370, 0, "spell" },
    earth_shock = { { 8042, 8044, 8045, 8046, 10412, 10413, 10414 }, 450, 6, "spell" },
    earth_shock_interrupt = { { 8042, 8044, 8045, 8046, 10412, 10413, 10414 }, 450, 6, "spell" }, -- (L1808) Interrupts
    flame_shock = { { 8050, 8052, 8053, 10447, 10448, 29228 }, 410, 6, "spell" },
    fire_nova = { { 408341, 408342, 408343, 408344, 408345 }, 375, 10, "spell" }, -- the game's (owner's tooltips, every rank; DB2 520)
    stormstrike = { { 17364 }, 0.08, 8, "spell" }, -- wowsims's data: 8% of base mana (DB2 125 flat); 8 s (e4ef929e54)
    searing_totem = { { 3599, 6363, 6364, 6365, 10437, 10438 }, 170, 0, "totem" },
    flametongue_totem = { { 8227, 8249, 10526, 16387 }, 275, 0, "totem" },
    strength_of_earth_totem = { { 8075, 8160, 8161, 10442, 25361 }, 275, 0, "totem" },
    grace_of_air_totem = { { 8835, 10627, 25359 }, 310, 0, "totem" },
    mana_spring_totem = { { 5675, 10495, 10496, 10497 }, 100, 0, "totem" },
    rockbiter_weapon = { { 8017, 8018, 8019, 10399, 16314, 16315, 16316 }, 150, 0, "spell" },
    flametongue_weapon = { { 8024, 8027, 8030, 16339, 16341, 16342 }, 155, 0, "spell" },
    windfury_weapon = { { 8232, 8235, 10486, 16362 }, 165, 0, "spell" },
    frostbrand_weapon = { { 8033, 8038, 10456, 16355, 16356 }, 160, 0, "spell" },
    rage_of_the_farseer = { { 425336 }, 0, 180, "off" }, -- a Forever talent: no cost, off the GCD
    chain_lightning = { { 421, 930, 2860, 10605 }, 495, 6, "spell" }, -- wowsims's (DB2 485)
    elemental_mastery = { { 16166 }, 0, 120, "off" },
    magma_totem = { { 8190, 10585, 10586, 10587 }, 650, 0, "totem" },
    windfury_totem = { { 8512, 10613, 10614 }, 250, 0, "totem" },
    mana_tide_totem = { { 16190, 17354, 17359, 1325256 }, 60, 300, "totem" },
    water_shield = { { 408510 }, 0, 0, "spell" },
    natures_swiftness = { { 16188 }, 0, 180, "off" }, -- wowsims's data: off the GCD
    -- the totems with no rotation use (wowsims e2842f0a78; levels agree with the DB2 SpellLevels); a percent cost
    -- is of base mana 1520 as Stormstrike's (Poison/Disease Cleansing 10%, Earthbind/Grounding 6%)
    stoneskin_totem = { { 8071, 8154, 8155, 10406, 10407, 10408 }, 210, 0, "totem" },
    healing_stream_totem = { { 5394, 6375, 6377, 10462, 10463 }, 80, 0, "totem" },
    fire_resistance_totem = { { 8184, 10537, 10538 }, 180, 0, "totem" },
    frost_resistance_totem = { { 8181, 10478, 10479 }, 180, 0, "totem" },
    nature_resistance_totem = { { 10595, 10600, 10601 }, 180, 0, "totem" },
    windwall_totem = { { 15107, 15111, 15112 }, 225, 0, "totem" },
    tremor_totem = { { 8143 }, 60, 0, "totem" },
    poison_cleansing_totem = { { 8166 }, 0.1, 0, "totem" },
    disease_cleansing_totem = { { 8170 }, 0.1, 0, "totem" },
    sentry_totem = { { 6495 }, 65, 0, "totem" },
    earthbind_totem = { { 2484 }, 0.06, 15, "totem" },
    stoneclaw_totem = { { 5730, 6390, 6391, 6392, 10427, 10428 }, 140, 30, "totem" },
    grounding_totem = { { 8177 }, 0.06, 15, "totem" },
    -- the manual-press kit (wowsims pin spells_auto_gen.go); a percent cost is the fraction
    frost_shock = { { 8056, 8058, 10472, 10473 }, 430, 6, "spell" },
    healing_wave = { { 331, 332, 547, 913, 939, 959, 8005, 10395, 10396, 25357 }, 620, 0, "spell" },
    lesser_healing_wave = { { 8004, 8008, 8010, 10466, 10467, 10468 }, 380, 0, "spell" },
    chain_heal = { { 1064, 10622, 10623 }, 405, 0, "spell" },
    riptide = { { 408521, 1239242, 1239243 }, 230, 12, "spell" },
    ghost_wolf = { { 2645, 415233, 1238640 }, 100, 0, "spell" },
    purge = { { 370, 8012 }, 0.1, 0, "spell" },
    cure_poison = { { 526 }, 0.09, 0, "spell" },
    cure_disease = { { 2870 }, 0.09, 0, "spell" },
    totemic_call = { { 437009 }, 0.25, 30, "spell" },
    totemic_recall = { { 36936 }, 0, 0, "spell" }, -- wowsims e4ef929e54's row: no cost, a 1.5 s GCD
}

-- Each totem's element and its ranks' durations (DB2 duration_ms).
local TOTEMS = {
    searing_totem = { "fire", { 30, 35, 40, 45, 50, 55 } },
    flametongue_totem = { "fire", { 300, 300, 300, 300 } },
    strength_of_earth_totem = { "earth", { 300, 300, 300, 300, 300 } },
    grace_of_air_totem = { "air", { 300, 300, 300 } },
    mana_spring_totem = { "water", { 300, 300, 300, 300 } },
    magma_totem = { "fire", { 20, 20, 20, 20 } },
    windfury_totem = { "air", { 300, 300, 300 } },
    mana_tide_totem = { "water", { 13, 13, 13, 13 } },
    stoneskin_totem = { "earth", { 300, 300, 300, 300, 300, 300 } },
    healing_stream_totem = { "water", { 300, 300, 300, 300, 300 } },
    fire_resistance_totem = { "water", { 300, 300, 300 } },
    frost_resistance_totem = { "fire", { 300, 300, 300 } },
    nature_resistance_totem = { "air", { 300, 300, 300 } },
    windwall_totem = { "air", { 300, 300, 300 } },
    tremor_totem = { "earth", { 300 } },
    poison_cleansing_totem = { "water", { 300 } },
    disease_cleansing_totem = { "water", { 300 } },
    sentry_totem = { "air", { 300 } },
    earthbind_totem = { "earth", { 45 } },
    stoneclaw_totem = { "earth", { 15, 15, 15, 15, 15, 15 } },
    grounding_totem = { "air", { 45 } },
}

-- Each totem's lasting buff on the party: key, the top rank's aura, the lower ranks', duration. The `<key>_totem`
-- alias leads the copy list. Tremor, the cleansers, Sentry, Earthbind, Stoneclaw, Grounding, Searing and Magma leave none.
local TOTEM_AURAS = {
    { "stoneskin", 10405, { 8072, 8156, 8157, 10403, 10404 }, 300 },
    { "strength_of_earth", 25362, { 8076, 8162, 8163, 10441 }, 300 },
    { "grace_of_air", 25360, { 8836, 10626 }, 300 },
    { "mana_spring", 10494, { 5677, 10491, 10493 }, 300 },
    { "mana_tide", 1325257, { 16191, 17355, 17360 }, 13 },
    { "healing_stream", 10461, { 5672, 6371, 6372, 10460 }, 300 },
    { "fire_resistance", 10535, { 8185, 10534 }, 300 },
    { "frost_resistance", 10477, { 8182, 10476 }, 300 },
    { "nature_resistance", 10599, { 10596, 10598 }, 300 },
    { "windwall", 15110, { 15108, 15109 }, 300 },
    { "flametongue", 15036, { 8230, 8250, 10521 }, 300 },
    { "windfury", 10612, { 8515, 10609 }, 300 },
}

local function idsOf(a)
    local out = { a.id }
    for _, id in ipairs(type(a.copy) == "table" and a.copy or { a.copy }) do
        out[#out + 1] = id
    end
    return out
end

-- `buff` with the stacks in `up` (a number) or up (true).
local function buffs(up)
    return setmetatable({}, {
        __index = function(_, k)
            local v = up[k]
            return { up = v ~= nil, stack = type(v) == "number" and v or (v and 1 or 0), remains = v and 10 or 0 }
        end,
    })
end

describe("Forever Shaman", function()
    local w

    before_each(function()
        w = ld.load(nil, FILE, "SHAMAN")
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
        assert.are.equal(48, n)
        assert.are.equal("SHAMAN", w.class)
        assert.is_nil(w.options)
        assert.are.equal("cooldowns", w.abilities.elemental_mastery.toggle)
    end)

    -- (SHA-120 r3) a cast of a lower rank pays that rank (the belief's `cast_id` at the success, I.CostAtCast), as the
    -- Hunter's and the Druid's: wowsims's Elemental casts Flame Shock rank 5 (10448, 345) and Strength of Earth Totem
    -- rank 4 (10442, 225) with the top ranks known; the top known rank's cost otherwise (cast_id 0: the sim)
    it("prices a lower rank's cast at that rank's cost (the belief's cast_id), the top known rank's else", function()
        for _, key in ipairs({ "flame_shock", "strength_of_earth_totem", "lightning_bolt", "rockbiter_weapon" }) do
            for _, id in ipairs(KIT[key][1]) do
                w.game.known[id] = true
            end
        end
        local e = ld.env(w)
        local paid = {}
        for i, c in ipairs({
            { "flame_shock", 10448 },
            { "flame_shock", 29228 },
            { "flame_shock", 0 },
            { "strength_of_earth_totem", 10442 },
            { "strength_of_earth_totem", 0 },
            { "lightning_bolt", 10392 },
            { "lightning_bolt", 0 },
            { "rockbiter_weapon", 10399 },
            { "rockbiter_weapon", 0 },
        }) do
            e.cast_id = c[2]
            paid[i] = ld.run(w.abilities[c[1]].spend, e)
        end
        assert.are.same({ 345, 410, 410, 225, 275, 160, 220, 75, 150 }, paid)
    end)

    -- translator-5: Enhancement's AoE Chain Lightning reads min(mainhand_remains,offhand_remains) (wowsims's AnyAuto)
    it("times each hand's next swing; with no off-hand weapon that hand never swings", function()
        local e = ld.env(w)
        e.combat, e.now, e.query_time = 1, 0, 5
        e.nextMH, e.mainhand_speed, e.nextOH, e.offhand_speed = 1, 3.6, 0.5, 0
        assert.is_true(math.abs(ld.run(w.exprs.mainhand_remains, e) - 3.2) < 1e-9) -- 3.6 - (5 - 1) % 3.6
        assert.are.equal(3600, ld.run(w.exprs.offhand_remains, e)) -- a two-hander: wowsims's NeverExpires
        e.offhand_speed = 2
        assert.is_true(math.abs(ld.run(w.exprs.offhand_remains, e) - 1.5) < 1e-9) -- 2 - 4.5 % 2
    end)

    it("places every talent in a tree (Forever's)", function()
        local n = { [0] = 0, 0, 0, 0 }
        for _, t in pairs(w.talents) do
            n[t[1]] = n[t[1]] + 1
        end
        assert.are.same({ [0] = 0, 16, 18, 16 }, n) -- Forever's tree (trees/shaman.json)
        assert.are.same({ 2, 1223030, 1 }, w.talents.shamanistic_focus)
        assert.are.same({ 2, 425336, 1 }, w.talents.rage_of_the_farseer)
    end)

    it(
        "declares no settings but the racial thresholds and the Shield choice (the hand-built list's are retired with it)",
        function()
            assert.are.same({ 0 }, w.order)
            local keys = {}
            for key, s in pairs(w.settings or {}) do
                keys[#keys + 1] = key .. " " .. tostring(s.default)
            end
            table.sort(keys)
            -- x4-racials: Stoneform's and Shatter Curse's thresholds (every pack's racial lines)
            -- sha-110: Shield; SHA-120 (owner 2026-12-18): Water Shield's in-combat refresh, off, and its mana threshold
            assert.are.same({
                "shatter_curse_health 50",
                "shield water",
                "shield_refresh false",
                "shield_refresh_threshold 20",
                "stoneform_health 50",
            }, keys)
            -- (SHA-120 r6, review M7) at 0 the Refresh line could never fire (mana.pct_lo < 0): 1 at least, as the
            -- other thresholds
            local th = w.settings.shield_refresh_threshold.option
            assert.are.same({ 1, 100, 1 }, { th.min, th.max, th.step })
        end
    )

    it("declares mana as wowsims's logs measure it per spec, and Improved Stormstrike's casting share", function()
        local r, e = w.resources[0], ld.env(w)
        local function seed(key)
            w.state.spec = { [key] = true } -- the pack's functions read state.spec (the file's `spec` is the class)
            return { ld.run(r.meta.fsr.spirit, e), ld.run(r.meta.fsr.mp5, e), ld.run(r.meta.fsr.share, e) or 0 }
        end
        e.set_bonus = setmetatable({}, { -- no relic equipped
            __index = function()
                return 0
            end,
        })
        assert.are.same({ 11.875, 23.875, 0 }, seed("elemental")) -- no totem; re-pin 4348258107 log
        -- the static share follows Mindfulness's rank (17/33/50%, wowsims's curve; was 15% at 3/3), never the spec
        local shares = {}
        for rank = 0, 3 do
            e.talent.mindfulness = { rank = rank }
            shares[#shares + 1] = ld.run(r.meta.fsr.share, e)
        end
        -- the Polished Driftwood Icon relic (249398; its equip aura 1248756: aura 134 +8, wowsims item_totems.go:13-20)
        -- adds 8% of the spirit regen while casting
        e.set_bonus.polished_driftwood_icon = 1
        shares[#shares + 1] = ld.run(r.meta.fsr.share, e)
        e.talent.mindfulness = nil
        e.set_bonus.polished_driftwood_icon = nil
        assert.are.same({ 0, 0.17, 0.33, 0.5, 0.58 }, shares)
        assert.are.same({ 20.38, 12, 0 }, seed("enhancement")) -- re-pin f93a490633 log (5350 mana, Dwarf)
        assert.are.same({ aura = "improved_stormstrike", share = 0.5 }, r.models.improved_stormstrike)
        assert.are.same({ 2, 1223031, 2 }, w.talents.improved_stormstrike)
        -- Mana Spring Totem's buff: 10 every 2 s at rank 4 (DB2 aura 24), +5% a rank of Restorative Totems
        local ms = r.models.mana_spring
        assert.are.equal("mana_spring", ms.aura)
        -- a periodic energize: Innervate leaves its mp5 unscaled (CN23, wowsims mana.go:176-183); Mana Tide's buff pays
        -- lumps (a periodic entry, no mp5 to scale)
        assert.are.same({ true, nil }, { ms.energize, r.models.mana_tide.energize })
        assert.are.same(
            { 10494, { "mana_spring_totem", 5677, 10491, 10493, 5678, 5675, 10495, 10496, 10497 } },
            { w.auras.mana_spring.id, w.auras.mana_spring.copy }
        )
        for _, id in ipairs({ 5675, 10495, 10496 }) do
            w.game.known[id] = false
        end
        w.game.known[10497] = true
        w.state.talent.restorative_totems = { rank = 0 }
        assert.are.equal(5, setfenv(ms.mp5, w.state)())
        w.state.talent.restorative_totems = { rank = 5 }
        assert.are.equal(6.25, setfenv(ms.mp5, w.state)())
        w.game.known[10497], w.game.known[5675] = false, true -- rank 1: 4 every 2 s
        assert.are.equal(2.5, setfenv(ms.mp5, w.state)())
        assert.are.same(1238931, w.auras.improved_stormstrike.id)
    end)

    it("declares each totem's buff under its name and its _totem alias, and no other totem buff", function()
        for _, t in ipairs(TOTEM_AURAS) do
            local key, id, lower, duration = t[1], t[2], t[3], t[4]
            local copy = { key .. "_totem" }
            for _, l in ipairs(lower) do
                copy[#copy + 1] = l
            end
            if key == "mana_spring" then
                copy[#copy + 1] = 5678 -- the Cooldown Manager's rank 1 link
            end
            for _, l in ipairs(KIT[key .. "_totem"][1]) do -- the totem's own spell ids (the CDM entry links both)
                copy[#copy + 1] = l
            end
            local a = w.auras[key]
            assert.are.same({ id, copy, duration, 1 }, { a.id, a.copy, a.duration, a.max_stack }, key)
        end
        for _, key in ipairs({
            "tremor",
            "poison_cleansing",
            "disease_cleansing",
            "sentry",
            "earthbind",
            "stoneclaw",
            "searing",
            "magma",
        }) do
            assert.is_nil(w.auras[key], key)
            assert.is_nil(w.auras[key .. "_totem"], key)
        end
        -- Grounding's passive (8178/8179) is registered for the Cooldown Manager's entry only: no summon applies it
        assert.is_nil(w.auras.grounding_totem)
    end)

    it("registers each totem with its element and durations, and its summon fills that slot for its rank's", function()
        for key, want in pairs(TOTEMS) do
            local t = assert(w.totems[key], key)
            assert.are.same({ KIT[key][1], want[1], want[2] }, { idsOf(t), t.element, t.duration }, key)
            for r, id in ipairs(KIT[key][1]) do
                for _, other in ipairs(KIT[key][1]) do
                    w.game.known[other] = false
                end
                w.game.known[id] = true
                for _, field in ipairs({ "now", "handler" }) do
                    local got = {}
                    local e = ld.env(w)
                    e.summonTotem = function(...)
                        got[#got + 1] = { ... }
                    end
                    ld.run(w.abilities[key][field], e)
                    assert.are.same({ { key, want[1], want[2][r] } }, got, key .. " " .. r .. " " .. field)
                end
            end
        end
    end)

    -- wowsims spell data (e2842f0a78 spells_auto_gen.go: 16086 effect 3, misc 1, +10000/+20000 ms on Magma Totem):
    -- Trial by Fire (the kit's improved_fire_nova) lengthens Magma Totem; the re-pin log's 2/2 build recasts it 40 s apart.
    it("lengthens Magma Totem by 10 s a rank of Trial by Fire (improved_fire_nova)", function()
        for _, field in ipairs({ "now", "handler" }) do
            local got = {}
            local e = ld.env(w)
            e.talent.improved_fire_nova = { rank = 2, enabled = true }
            e.summonTotem = function(...)
                got[#got + 1] = { ... }
            end
            ld.run(w.abilities.magma_totem[field], e)
            assert.are.same({ { "magma_totem", "fire", 40 } }, got, field)
        end
    end)

    it("needs a fire totem for Fire Nova, its answers a mana rung", function()
        local f = w.abilities.fire_nova
        local e = ld.env(w)
        e.totem = { fire = { up = false } }
        assert.is_false((ld.run(f.usable, e)))
        e.totem.fire.up = true
        assert.is_true((ld.run(f.usable, e)))
        assert.is_nil(f.ladder)
    end)

    it(
        "gives each shield 3 charges, each hit that lands on us spending one; a shield takes the other's place",
        function()
            for key, other in pairs({ lightning_shield = "water_shield", water_shield = "lightning_shield" }) do
                local a = w.auras[key]
                assert.are.same({ 3, 600 }, { a.max_stack, a.duration })
                for _, field in ipairs({ "now", "handler" }) do
                    local e = ld.env(w)
                    local got = {}
                    e.applyBuff = function(k, d, s)
                        got[#got + 1] = { k, d, s }
                    end
                    ld.run(w.abilities[key][field], e)
                    assert.are.same({ { { key, nil, 3 } }, { other } }, { got, e.removed }, key .. " " .. field)
                end
            end
            assert.are.same({ 324, 408510 }, { w.auras.lightning_shield.id, w.auras.water_shield.id })
            assert.are.same({ WOUND = true, BLOCKED = true }, w.auras.lightning_shield.consumedBy)
            -- (SHA-120 r6, review M4) Water Shield's hits are its globe reaction's to spend (below): one set, the core's
            -- `land` on us (WOUND, BLOCKED, BLOCK: wowsims's OutcomeLanded, shields.go:70, flags.go:126)
            assert.is_nil(w.auras.water_shield.consumedBy)
        end
    )

    -- (SHA-120 r5) Water Shield spends a globe at most once a 3.5 s window (wowsims 4348258107 shields.go spendGlobe: the
    -- rank's ICD; the world's WATER_GLOBE.icd): without it the belief spent one on every hit inside the window, took the
    -- shield down while the game still showed a globe, and so declared no gain for the next one
    it("spends Water Shield's globes at most once a 3.5 s window, as the game's shield does", function()
        assert.are.equal(3.5, w.auras.water_shield.consumeIcd)
    end)

    it(
        "takes 20% a stack of Maelstrom Weapon off Lightning Bolt's cast and cost at every rank, five making it free; the cast spends them",
        function()
            local lb = w.abilities.lightning_bolt
            w.game.known[15208] = true
            local e = ld.env(w)
            e.talent.maelstrom_weapon = { rank = 5, enabled = true }
            assert.are.same({ 2.5, 220 }, { ld.run(lb.cast, e), ld.run(lb.spend, e) })
            e.buff = buffs({ maelstrom_weapon = 3 })
            local cast, spend = ld.run(lb.cast, e), ld.run(lb.spend, e)
            assert.are.same({ 1, 88 }, { math.floor(cast * 1000 + 0.5) / 1000, math.floor(spend + 0.5) })
            e.buff = buffs({ maelstrom_weapon = 5 })
            assert.are.same({ 0, 0 }, { ld.run(lb.cast, e), ld.run(lb.spend, e) })
            -- 1/5 and 3/5 too: the talent's effect 1 is -20% at every point (wowsims e4ef929e54: curve 408498 -20 at
            -- each of the five ranks, talents_enhancement.go applyMaelstromWeapon); the rank moves only the rate (6..10 a minute)
            for _, rank in ipairs({ 1, 3 }) do
                e.talent.maelstrom_weapon = { rank = rank, enabled = true }
                e.buff = buffs({ maelstrom_weapon = 3 })
                cast, spend = ld.run(lb.cast, e), ld.run(lb.spend, e)
                assert.are.same({ 1, 88 }, { math.floor(cast * 1000 + 0.5) / 1000, math.floor(spend + 0.5) }, rank)
                e.buff = buffs({ maelstrom_weapon = 5 })
                assert.are.same({ 0, 0 }, { ld.run(lb.cast, e), ld.run(lb.spend, e) }, rank)
            end
            for _, field in ipairs({ "now", "handler" }) do
                e = ld.env(w)
                ld.run(lb[field], e)
                assert.are.same({ "maelstrom_weapon", "revelation", "natures_swiftness" }, e.removed, field)
            end
            assert.are.same({ 408505, 30, 5 }, {
                w.auras.maelstrom_weapon.id,
                w.auras.maelstrom_weapon.duration,
                w.auras.maelstrom_weapon.max_stack,
            })
        end
    )

    it("makes Clearcasting a charged -100% on the elemental spells", function()
        assert.are.same({
            { aura = "clearcasting", pct = -1, charges = 1, spells = { 403, 421, 8042, 8050, 408341, 8056 } },
            {
                talent = "totemic_focus",
                pct = { -0.05, -0.1, -0.15, -0.2, -0.25 },
                spells = { 2484, 8177, 8166, 8170, 437009 },
            },
        }, w.costMods)
        assert.are.same({ 16246, 15 }, { w.auras.clearcasting.id, w.auras.clearcasting.duration })
    end)

    it("shares the shocks' 6 s cooldown; Flame Shock leaves its DoT", function()
        for _, case in ipairs({
            { "earth_shock", { "flame_shock", "frost_shock" }, {} },
            { "flame_shock", { "earth_shock", "frost_shock" }, { "flame_shock" } },
            { "frost_shock", { "earth_shock", "flame_shock" }, { "frost_shock" } },
        }) do
            for _, field in ipairs({ "now", "handler" }) do
                local e = ld.env(w)
                local cds = {}
                e.setCooldown = function(k, v)
                    cds[#cds + 1] = { k, v }
                end
                ld.run(w.abilities[case[1]][field], e)
                local want = { { case[2][1], 6 }, { case[2][2], 6 } }
                if field == "handler" then -- the simulation also sets Earth Shock's kick key (L1808)
                    want[3] = { "earth_shock_interrupt", 6 }
                end
                assert.are.same({ want, case[3] }, { cds, e.applied }, case[1] .. " " .. field)
            end
        end
        do -- the kick key: Earth Shock's effect, all three shocks' cooldown, and the target's cast interrupted
            local e = ld.env(w)
            local cds, kicked = {}, 0
            e.setCooldown = function(k, v)
                cds[#cds + 1] = { k, v }
            end
            e.interrupt = function()
                kicked = kicked + 1
            end
            ld.run(w.abilities.earth_shock_interrupt.handler, e)
            assert.are.same({ { "flame_shock", 6 }, { "frost_shock", 6 }, { "earth_shock", 6 } }, cds)
            assert.are.equal(1, kicked)
            assert.is_nil(w.abilities.earth_shock_interrupt.now)
        end
        local e = ld.env(w)
        assert.are.same({ 8050, 12 }, { w.auras.flame_shock.id, ld.run(w.auras.flame_shock.duration, e) })
    end)

    -- wowsims e5a9cd2a2d (spells_auto_gen.go:14299, stormstrike.go): spell 17364 lasts 12 s with one charge; effect 2's
    -- class mask 1048579 = Lightning Bolt (1) | Chain Lightning (2) | Earth Shock (1048576); the next of them to LAND
    -- spends it (OnSpellHitTaken, result.Landed). Chain Lightning and Earth Shock have no travel here: their hit is the
    -- cast. Lightning Bolt flies (velocity 20): both layers cut the debuff to the flight.
    local function upDebuff(remains)
        return setmetatable({ stormstrike = { up = true, remains = remains } }, {
            __index = function()
                return { up = false, remains = 0 }
            end,
        })
    end

    local function removesStormstrike(e)
        for _, r in ipairs(e.removed) do
            if r == "stormstrike" then
                return true
            end
        end
        return false
    end

    it(
        "models Stormstrike's debuff: 12 s from the cast, spent at the hit of Chain Lightning and Earth Shock",
        function()
            local a = w.auras.stormstrike
            assert.are.same({ 17364, 12, 1 }, { a.id, a.duration, a.max_stack })
            for _, field in ipairs({ "now", "handler" }) do
                local e = ld.env(w)
                ld.run(w.abilities.stormstrike[field], e)
                assert.are.same({ { "stormstrike" }, 12 }, { e.applied, e.durations.stormstrike }, field)
                assert.are.same({}, e.removed, field)
                for _, key in ipairs({ "chain_lightning", "earth_shock" }) do
                    local f = ld.env(w)
                    f.setCooldown = function() end
                    ld.run(w.abilities[key][field], f)
                    assert.is_true(removesStormstrike(f), key .. " " .. field)
                end
                for _, key in ipairs({ "flame_shock", "fire_nova", "searing_totem" }) do
                    local f = ld.env(w)
                    f.setCooldown, f.summonTotem = function() end, function() end
                    if w.abilities[key][field] then
                        ld.run(w.abilities[key][field], f)
                    end
                    assert.is_false(removesStormstrike(f), key .. " " .. field)
                end
            end
        end
    )

    it("leaves the debuff up while a Lightning Bolt flies, then gone: both layers cut it to the flight", function()
        local lb = w.abilities.lightning_bolt
        assert.is_nil(lb.impact) -- the engine's impact hook would make the bolt a tracked projectile
        for _, field in ipairs({ "now", "handler" }) do
            local e = ld.env(w) -- up for the 12 s, then only for the flight (velocity 20, 40 yd)
            e.debuff = upDebuff(12)
            ld.run(lb[field], e)
            assert.is_false(removesStormstrike(e), field)
            assert.are.same({ { "stormstrike" }, 2 }, { e.applied, e.durations.stormstrike }, field)
            e = ld.env(w) -- a debuff already nearer its end is not lengthened; one not up is not applied
            e.debuff = upDebuff(1)
            ld.run(lb[field], e)
            assert.are.equal(1, e.durations.stormstrike, field)
            e = ld.env(w)
            ld.run(lb[field], e)
            assert.are.same({}, e.applied, field)
        end
    end)

    -- wowsims talents_enhancement.go:192-216 (sd 32600-32602): the cast completing rolls 1238931 (15 s) at the rank's
    -- chance, 50% / 100%. Owner ruling 2026-11-11: rank 2 applied as modelled; rank 1's roll is observed only (shown
    -- when the client or the Cooldown Manager reports it, never predicted).
    it("Stormstrike's now and handler apply Improved Stormstrike at 2/2, not at 1/2 or 0/2", function()
        assert.are.same({ 1238931, 15 }, { w.auras.improved_stormstrike.id, w.auras.improved_stormstrike.duration })
        for _, field in ipairs({ "now", "handler" }) do
            for rank, want in pairs({
                [0] = { "stormstrike" },
                { "stormstrike" },
                { "stormstrike", "improved_stormstrike" },
            }) do
                local e = ld.env(w)
                e.talent.improved_stormstrike = { rank = rank, enabled = rank > 0 }
                ld.run(w.abilities.stormstrike[field], e)
                assert.are.same(want, e.applied, field .. " " .. rank)
            end
        end
    end)

    -- wowsims totems.go:30-52: a drop deactivates the slot's previous totem's aura and activates the new one's for the
    -- totem's duration; talents_restoration.go:98-111: Mana Tide is a water totem, so it takes Mana Spring down.
    -- Owner ruling 2026-11-11: applied on the summon (reverses "observed out of combat, not applied by the summon").
    it(
        "a totem's summon applies its buff for the rank's duration and removes its element's other totem buffs",
        function()
            local BUFF = {
                searing_totem = false,
                magma_totem = false,
                flametongue_totem = "flametongue",
                strength_of_earth_totem = "strength_of_earth",
                stoneskin_totem = "stoneskin",
                grace_of_air_totem = "grace_of_air",
                windfury_totem = "windfury",
                windwall_totem = "windwall",
                nature_resistance_totem = "nature_resistance",
                mana_spring_totem = "mana_spring",
                mana_tide_totem = "mana_tide",
                healing_stream_totem = "healing_stream",
                fire_resistance_totem = "fire_resistance",
                frost_resistance_totem = "frost_resistance",
                tremor_totem = false,
                poison_cleansing_totem = false,
                disease_cleansing_totem = false,
                sentry_totem = false,
                earthbind_totem = false,
                stoneclaw_totem = false,
                grounding_totem = false,
            }
            local ELEMENT = {
                fire = { "flametongue", "frost_resistance" },
                earth = { "stoneskin", "strength_of_earth" },
                air = { "grace_of_air", "nature_resistance", "windwall", "windfury" },
                water = { "mana_spring", "mana_tide", "healing_stream", "fire_resistance" },
            }
            for key, buff in pairs(BUFF) do
                local ids = KIT[key][1]
                for _, id in ipairs(ids) do
                    w.game.known[id] = false
                end
                w.game.known[ids[#ids]] = true
                local element = TOTEMS[key][1]
                local others = {}
                for _, b in ipairs(ELEMENT[element]) do
                    if b ~= buff then
                        others[#others + 1] = b
                    end
                end
                table.sort(others)
                for _, field in ipairs({ "now", "handler" }) do
                    local e = ld.env(w)
                    e.summonTotem = function() end
                    ld.run(w.abilities[key][field], e)
                    table.sort(e.removed)
                    local want = buff and { buff } or {}
                    assert.are.same({ want, others }, { e.applied, e.removed }, key .. " " .. field)
                    if buff then
                        assert.are.equal(TOTEMS[key][2][#ids], e.durations[buff], key .. " " .. field)
                    end
                end
            end
        end
    )

    -- (SHA-120 r3, controller decision 2: the game's lumps over wowsims's smooth rate) Mana Tide's buff pays its rank's
    -- mana every 3 s from its application (16191 / 17355 / 17360 / 1325257 effect 1, A_PERIODIC_ENERGIZE, PeriodMs
    -- 3000: 110 / 166 / 246 / 363; wowsims 4348258107 spell data, the 16 December tuning of hotfix push 115073, build
    -- 71427: +25% on 88 / 133 / 197 / 290), four lumps in its 13 s (1452 at rank 4), each booked at its due tick: a
    -- periodic regen entry (`interval`, `value`, `last`, as the Priest's Dark Sacrifice), never a smooth 121 a second
    -- that would run up to a lump ahead of the truth
    it("declares Mana Tide's mana as its rank's lump every 3 s from the buff's application, no smooth rate", function()
        local m = w.resources[0].models.mana_tide
        assert.are.same({ "mana_tide", 3 }, { m.aura, m.interval })
        assert.is_nil(m.mp5)
        assert.is_nil(m.energize)
        local ids, got = { 16190, 17354, 17359, 1325256 }, {}
        for rank = 1, 4 do
            for i, id in ipairs(ids) do
                w.game.known[id] = i == rank
            end
            got[rank] = setfenv(m.value, w.state)()
        end -- left at rank 4 known, as the kit test leaves it
        assert.are.same({ 110, 166, 246, 363 }, got)
        w.state.query_time, w.state.buff.mana_tide = 17.4, { applied = 10.2 }
        assert.is_true(math.abs(setfenv(m.last, w.state)() - 16.2) < 1e-9) -- the last 3 s tick since the application
    end)

    -- Water Shield's globes (408510; wowsims 4348258107 sim/shaman/shields.go): a crit of our damage or healing spell
    -- spends one for 2% of the maximum mana (408511). A crit is a chance (owner L1397): the belief's `now` only may gain
    -- it, on the top (L1852 (a)), while the shield is up; the sim's `handler` books nothing; a cast that cannot crit never
    -- may. A hit taken on us: the "land" reaction below.
    it(
        "lets a spell's crit be a chance gain of a Water Shield globe, on the top only, while the shield is up",
        function()
            local spells = {
                "lightning_bolt",
                "chain_lightning",
                "earth_shock",
                "flame_shock",
                "frost_shock",
                "fire_nova",
                "healing_wave",
                "lesser_healing_wave",
                "chain_heal",
            }
            local none = { "stormstrike", "lightning_shield", "water_shield", "searing_totem", "elemental_mastery" }
            local function run(key, field, up)
                local f = w.abilities[key][field]
                if not f then
                    return nil
                end
                local env = ld.env(w)
                env.may = {}
                if field == "now" then -- the belief's verb (Families/Now.lua); the sim's state has none
                    function env.mayGain(n, resource)
                        table.insert(env.may, { n, resource })
                    end
                end
                env.mana = { current = 1000, max = 5080 }
                env.summonTotem = function() end -- the belief's (a totem's `now`)
                env.buff = setmetatable({}, {
                    __index = function(_, k)
                        return { up = up and k == "water_shield", remains = 0, stack = 0, applied = -1 }
                    end,
                })
                ld.run(f, env)
                return env.may
            end
            for _, key in ipairs(spells) do
                assert.are.same({ { 0.02 * 5080, "mana" } }, run(key, "now", true), key)
                assert.are.same({}, run(key, "now", false), key)
                assert.are.same({}, run(key, "handler", true) or {}, key)
            end
            for _, key in ipairs(none) do
                assert.are.same({}, run(key, "now", true) or {}, key)
            end
            -- (SHA-120 r6, owner 2026-12-19) the crit itself (a plain fact: the target's row flags it) spends one globe,
            -- off the shield's 3.5 s window (the belief's `consume`); its mana stays the cast's top-only gain above. A
            -- heal's crit is unseen (no target row, no ticket: docs/dev/gaps.md), and a melee strike's spends none.
            for _, key in ipairs(spells) do
                local f = w.abilities[key].onCrit
                if key:find("heal") then
                    assert.is_nil(f, key)
                else
                    local env, got = ld.env(w), {}
                    function env.consume(k)
                        got[#got + 1] = k
                        return true
                    end
                    env.mayGain = function()
                        error("an onCrit gains nothing")
                    end
                    ld.run(assert(f, key .. " has no onCrit"), env)
                    assert.are.same({ "water_shield" }, got, key)
                end
            end
            for _, key in ipairs(none) do
                assert.is_nil(w.abilities[key].onCrit, key)
            end
        end
    )

    -- (SHA-120 r3, controller decision 4) a hit that lands on us spends a globe too (shields.go: OnSpellHitTaken,
    -- OutcomeLanded, the same 3.5 s ICD), a plain fact (victim-side UNIT_COMBAT): a "land" reaction on us may gain the
    -- globe's mana on the top while the shield is up, so the top never falls under the truth after a hit taken
    -- (SHA-120 r6, review M2/M4) the reaction spends the globe itself (`consume`: the shield up, its 3.5 s window open,
    -- shared with the crits'), and gains when it spent; (r7, re-review I2) or when the window may be open as the
    -- lagged hit rows read it (consume's second answer), so the top keeps a globe the game may pay: a hit deep inside
    -- the window gives nothing
    it(
        "lets a hit that lands on us spend a Water Shield globe off its window, a chance gain on the top only",
        function()
            local r = assert(w.reactions.water_shield_globe, "no water_shield_globe reaction")
            assert.are.same({ "player", "land" }, { r.who, r.outcome })
            local function run(spent, open)
                local env = ld.env(w)
                local may, got = {}, {}
                function env.mayGain(n, resource)
                    may[#may + 1] = { n, resource }
                end
                function env.consume(k)
                    got[#got + 1] = k
                    return spent, open
                end
                env.mana = { current = 1000, max = 5080 }
                ld.run(r.now, env)
                assert.are.same({ "water_shield" }, got)
                return may
            end
            assert.are.same({ { 0.02 * 5080, "mana" } }, run(true, true))
            assert.are.same({ { 0.02 * 5080, "mana" } }, run(false, true))
            assert.are.same({}, run(false, false))
        end
    )

    -- wowsims talents_enhancement.go:218-231: rank effect 2 resets Stormstrike's cooldown on a dodge or parry taken
    -- (50% / 100% by rank; rank 2 modelled, rank 1's roll skipped by the owner's ruling).
    describe("Stormstrike's reset on a dodge or parry of an attack on us", function()
        local ME, MOB = "Player-1", "Creature-1"

        local function row(t, sub, src, dst, a12, a15)
            w.game.now = t
            w.game.row = { t, sub, false, src, "", 0, 0, dst, "", 0, 0, a12, "", 1, a15 or 0 }
            w.events.COMBAT_LOG_EVENT_UNFILTERED()
        end

        local function readied(t, rank)
            local e = ld.env(w)
            e.now, e.query_time = t, t
            e.talent.improved_stormstrike = { rank = rank, enabled = rank > 0 }
            e.setCooldown = function(k, v)
                e.cooldowns[#e.cooldowns + 1] = { k, v }
            end
            ld.run(w.hooks.reset_precast, e)
            return e.cooldowns
        end

        before_each(function()
            w.state.GUID = ME
        end)

        it("readies Stormstrike at 2/2 on a dodge or parry after its cast, a swing or a spell", function()
            row(10, "SPELL_CAST_SUCCESS", ME, MOB, 17364)
            assert.are.same({}, readied(11, 2))
            row(12, "SWING_MISSED", MOB, ME, "DODGE")
            assert.are.same({ { "stormstrike", 0 } }, readied(13, 2))
            row(14, "SPELL_CAST_SUCCESS", ME, MOB, 17364) -- cast again: ready no more
            assert.are.same({}, readied(15, 2))
            row(16, "SPELL_MISSED", MOB, ME, 1234, "PARRY")
            assert.are.same({ { "stormstrike", 0 } }, readied(17, 2))
        end)

        it("does not at 1/2 (a 50% roll), on another unit's dodge, on a block or a miss, or before the cast", function()
            row(10, "SPELL_CAST_SUCCESS", ME, MOB, 17364)
            row(11, "SWING_MISSED", MOB, ME, "DODGE")
            assert.are.same({}, readied(12, 1))
            assert.are.same({}, readied(12, 0))
            w = ld.load(nil, FILE, "SHAMAN")
            w.state.GUID = ME
            row(20, "SWING_MISSED", MOB, ME, "DODGE") -- before any Stormstrike
            row(21, "SPELL_CAST_SUCCESS", ME, MOB, 17364)
            assert.are.same({}, readied(22, 2))
            row(23, "SWING_MISSED", MOB, "Creature-2", "DODGE") -- someone else's dodge
            row(24, "SWING_MISSED", MOB, ME, "BLOCK")
            row(25, "SWING_MISSED", MOB, ME, "MISS")
            assert.are.same({}, readied(26, 2))
        end)
    end)

    -- wowsims talents_enhancement.go:115-159, talents_elemental.go:78-104 (sd 13304, 22835): registered for the
    -- reads; crits are unobservable live, so nothing here applies them.
    it(
        "registers flurry 16257 (15 s, 3 stacks), elemental_devastation 30165 (10 s), and no Windfury Totem charge buff",
        function()
            local a = w.auras
            assert.are.same({ 16257, 15, 3 }, { a.flurry.id, a.flurry.duration, a.flurry.max_stack })
            assert.are.same(
                { 30165, 10, 1 },
                { a.elemental_devastation.id, a.elemental_devastation.duration, a.elemental_devastation.max_stack }
            )
            -- Windfury Totem's proc is a weapon strike since hotfix push 114060 (wowsims 91aeeeebb3, core/buffs/drivers.go
            -- newWindfuryTotemStrike): 10610 is the strike's row, no 1 s two-charge buff, so no aura registers it
            assert.is_nil(a.windfury_attack)
            for key, aura in pairs(a) do
                assert.are_not.equal(10610, type(aura) == "table" and aura.id, key)
            end
        end
    )

    -- wowsims talents_restoration.go:120-150 (sd 13243): until used, one charge, 180 s off the GCD, a DPS major
    -- cooldown; the next Lightning Bolt or Chain Lightning (its mask) is instant and spends the charge.
    it("Nature's Swiftness makes the next Lightning Bolt or Chain Lightning instant and is spent by it", function()
        local ns = w.abilities.natures_swiftness
        assert.are.same({ 16188, "off", 180, "cooldowns" }, { ns.id, ns.gcd, ns.cooldown, ns.toggle })
        assert.are.same({ 16188, 1 }, { w.auras.natures_swiftness.id, w.auras.natures_swiftness.max_stack })
        for _, field in ipairs({ "now", "handler" }) do
            local e = ld.env(w)
            ld.run(ns[field], e)
            assert.are.same({ "natures_swiftness" }, e.applied, field)
        end
        w.game.known[15208], w.game.known[10605] = true, true
        for _, key in ipairs({ "lightning_bolt", "chain_lightning" }) do
            local e = ld.env(w)
            assert.is_true(ld.run(w.abilities[key].cast, e) > 0, key)
            e.buff = buffs({ natures_swiftness = true })
            assert.are.equal(0, ld.run(w.abilities[key].cast, e), key)
            for _, field in ipairs({ "now", "handler" }) do
                e = ld.env(w)
                e.setCooldown = function() end
                ld.run(w.abilities[key][field], e)
                local spent = false
                for _, k in ipairs(e.removed) do
                    spent = spent or k == "natures_swiftness"
                end
                assert.is_true(spent, key .. " " .. field)
            end
        end
    end)

    -- sim/shaman/item_totems.go:70-77: the relic Burning Totem (272433, the aura 1291077) adds 3 s to Flame Shock.
    it("lengthens Flame Shock by 3 s while the Burning Totem relic is equipped", function()
        -- RegisterGear's calls, in order
        assert.are.same(
            { { "burning_totem", 272433 }, { "polished_driftwood_icon", 249398 } },
            { w.gear[1], w.gear[2] }
        )
        local e = ld.env(w)
        assert.are.equal(12, ld.run(w.auras.flame_shock.duration, e))
        e.set_bonus = setmetatable({ burning_totem = 1 }, {
            __index = function()
                return 0
            end,
        })
        e.talent.call_of_flame = { rank = 1, enabled = true }
        assert.are.equal(18, ld.run(w.auras.flame_shock.duration, e))
        for _, field in ipairs({ "now", "handler" }) do
            e.applied, e.durations = {}, {}
            e.setCooldown = function() end
            ld.run(w.abilities.flame_shock[field], e)
            assert.are.equal(18, e.durations.flame_shock, field)
        end
    end)

    -- wowsims spell data, absent from DB2 (wowdb effects 16038 has none): Call of Flame's effect 2, +3000 ms a rank on
    -- Flame Shock (its talent curve 3000/6000/9000); wowsims's log of the 3/3 build: Flame Shock 21 s.
    it("lengthens Flame Shock by 3 s a rank of Call of Flame", function()
        local e = ld.env(w)
        e.talent.call_of_flame = { rank = 3, enabled = true }
        assert.are.equal(21, ld.run(w.auras.flame_shock.duration, e))
        for _, field in ipairs({ "now", "handler" }) do
            local f = ld.env(w)
            f.talent.call_of_flame = { rank = 3, enabled = true }
            f.setCooldown = function() end
            ld.run(w.abilities.flame_shock[field], f)
            assert.are.equal(21, f.durations.flame_shock, field)
        end
    end)

    -- Rank 1's value x the rank (Druid's precedent; the DB2's higher ranks carry no effects): Reverberation (16040,
    -- aura 107 misc 11, -200 ms) on the shocks, Improved Fire Nova (16086, aura 107 misc 11, -2000 ms) on Fire Nova.
    -- wowsims's log of the 5/5 and 2/2 build: shocks 5 s apart, Fire Novas 6 s apart.
    it("shortens the shocks' cooldown with Reverberation and Fire Nova's with Improved Fire Nova", function()
        local e = ld.env(w)
        e.talent.reverberation = { rank = 5, enabled = true }
        e.talent.improved_fire_nova = { rank = 2, enabled = true }
        assert.are.same({ 5, 5, 6 }, {
            ld.run(w.abilities.earth_shock.cooldown, e),
            ld.run(w.abilities.flame_shock.cooldown, e),
            ld.run(w.abilities.fire_nova.cooldown, e),
        })
        local cds = {}
        e.setCooldown = function(k, v)
            cds[#cds + 1] = { k, v }
        end
        ld.run(w.abilities.earth_shock.handler, e)
        assert.are.same({ { "flame_shock", 5 }, { "frost_shock", 5 }, { "earth_shock_interrupt", 5 } }, cds)
    end)

    -- Shamanistic Focus (1223030, aura 108 misc 14, -45% on mask 0x90100400: the shocks and Lightning Shield); wowsims's
    -- log: Flame Shock 225.5, Lightning Shield 203.5.
    it("takes 45% off the shocks' and Lightning Shield's cost with Shamanistic Focus", function()
        for _, ids in ipairs({ KIT.flame_shock[1], KIT.earth_shock[1], KIT.lightning_shield[1] }) do
            w.game.known[ids[#ids]] = true
        end
        local e = ld.env(w)
        e.talent.shamanistic_focus = { rank = 1, enabled = true }
        assert.are.same({ 410 * 0.55, 450 * 0.55, 370 * 0.55 }, {
            ld.run(w.abilities.flame_shock.spend, e),
            ld.run(w.abilities.earth_shock.spend, e),
            ld.run(w.abilities.lightning_shield.spend, e),
        })
    end)

    -- Rage of the Farseer (425336, DB2): 25 s of +30% melee and ranged attack speed (aura 342), 180 s cooldown, a major
    -- cooldown (wowsims/forever sim/shaman/talents_enhancement.go: CooldownTypeDPS).
    it("puts Rage of the Farseer under Cooldowns, its cast giving its 25 s buff", function()
        local a = w.abilities.rage_of_the_farseer
        assert.are.same({ "cooldowns", false }, { a.toggle, a.startsCombat })
        assert.are.same({ 425336, 25, 1 }, {
            w.auras.rage_of_the_farseer.id,
            w.auras.rage_of_the_farseer.duration,
            w.auras.rage_of_the_farseer.max_stack,
        })
        for _, field in ipairs({ "now", "handler" }) do
            local e = ld.env(w)
            ld.run(a[field], e)
            assert.are.same({ "rage_of_the_farseer" }, e.applied, field)
        end
    end)

    -- Convection (16039, aura 108 misc 14, -2% a rank on mask 0x90100003: Lightning Bolt, Chain
    -- Lightning, the shocks; not Lightning Shield), multiplied with Shamanistic Focus (wowsims's
    -- PowerCost_Pct rows multiply).
    it("takes 2% a rank of Convection off the elemental spells' cost, not Lightning Shield's", function()
        for _, key in ipairs({ "lightning_bolt", "chain_lightning", "earth_shock", "lightning_shield" }) do
            w.game.known[KIT[key][1][#KIT[key][1]]] = true
        end
        w.game.known[29228] = true
        local e = ld.env(w)
        e.talent.convection = { rank = 5, enabled = true }
        e.talent.shamanistic_focus = { rank = 1, enabled = true }
        assert.are.same({ 220 * 0.9, 495 * 0.9, 450 * 0.9 * 0.55, 410 * 0.9 * 0.55, 370 * 0.55 }, {
            ld.run(w.abilities.lightning_bolt.spend, e),
            ld.run(w.abilities.chain_lightning.spend, e),
            ld.run(w.abilities.earth_shock.spend, e),
            ld.run(w.abilities.flame_shock.spend, e),
            ld.run(w.abilities.lightning_shield.spend, e),
        })
    end)

    -- Call of Thunder (16120, effect 1377281: aura 108 misc 14, -50% on mask 3: Lightning Bolt and Chain Lightning; the
    -- sha-110 re-pin, wowsims 09ff1b358c). Its log: Lightning Bolt rank 10 at Convection 5/5 costs 99 (198 at a4bb3482df),
    -- Chain Lightning 222.75.
    it("halves Lightning Bolt and Chain Lightning's cost with Call of Thunder, nothing else", function()
        for _, key in ipairs({ "lightning_bolt", "chain_lightning", "earth_shock" }) do
            w.game.known[KIT[key][1][#KIT[key][1]]] = true
        end
        local e = ld.env(w)
        e.talent.convection = { rank = 5, enabled = true }
        e.talent.call_of_thunder = { rank = 1, enabled = true }
        assert.are.same({ 99, 222.75, 450 * 0.9 }, {
            ld.run(w.abilities.lightning_bolt.spend, e),
            ld.run(w.abilities.chain_lightning.spend, e),
            ld.run(w.abilities.earth_shock.spend, e),
        })
    end)

    -- The Shield setting (sha-110, owner 2026-12-12): one pre-pull line and one in-combat line a shield, each under its own
    -- value (None: no line), after Mana Tide Totem; Water by default (the build's pre-pull Water Shield). SHA-120 (owner
    -- 2026-12-18): Water's in-combat line also needs Shield Refresh (off by default: before the pull only, as wowsims) and
    -- mana under its threshold (20%); Lightning's lines are as before.
    it("Elemental's priority casts and keeps up the shield its Shield setting names", function()
        local f = assert(io.open("src/Hekili_Shaman/APLs/Elemental (wowsims.com).simc", "rb"))
        local text = f:read("*a")
        f:close()
        -- Water's line needs the cast known; Lightning's also fires for Water while it is not (owner 2026-12-13)
        local lines = {
            "water_shield,if=settings.shield='water'&action.water_shield.known&!buff.water_shield.up",
            "lightning_shield,if=(settings.shield='lightning'|settings.shield='water'&!action.water_shield.known)&!buff.lightning_shield.up",
        }
        local refresh = "&settings.shield_refresh&mana.pct_lo<settings.shield_refresh_threshold"
        for _, v in ipairs({ { "water", lines[1], refresh }, { "lightning", lines[2], "" } }) do
            local line = v[2]
            assert.is_truthy(text:find("actions.precombat+=/" .. line .. "\n", 1, true), v[1] .. " pre-pull")
            assert.is_truthy(text:find("actions+=/" .. line .. v[3] .. "\n", 1, true), v[1] .. " in combat")
        end
        for _, row in ipairs({
            "# Setting shield_refresh (in-combat refresh of water_shield), default false.",
            "# Setting shield_refresh_threshold (in-combat refresh of water_shield: under this mana.pct_lo), default 20.",
        }) do
            assert.is_truthy(text:find(row, 1, true), row)
        end
        -- the header says what the default does: Water before the pull only, Lightning kept up in combat
        assert.is_truthy(text:find("# Deviation: water_shield: wowsims casts it once before the pull", 1, true))
        assert.is_truthy(text:find("so does this pack at the default", 1, true))
        assert.is_falsy(text:find("the shield setting also keeps it up in combat", 1, true))
        assert.is_truthy(
            text:find("# Deviation: lightning_shield: the shield setting's lightning also keeps it up", 1, true)
        )
        assert.is_truthy(
            text:find("# Setting shield (choice of shield: water, lightning, none), default water", 1, true)
        )
        assert.is_falsy(text:find("settings.shield='none'", 1, true)) -- None has no line
        assert.is_truthy(text:find("mana_tide_totem,if=mana.pct_lo<50\nactions+=/water_shield", 1, true))
        assert.are.equal("water", w.settings.shield and w.settings.shield.default)
    end)

    -- Lightning Mastery (16166): 120 s since build 71309 (CooldownMs 180000 -> 120000; wowsims 09ff1b358c); tier 1's five
    -- pieces take 30 s off it (1301711) and 0.5 s off Stormstrike's 8 s (1301709)
    it("shortens Lightning Mastery's 120 s and Stormstrike's 8 s by five pieces of their tier 1 sets", function()
        local e = ld.env(w)
        local function cooldowns(bonus)
            e.set_bonus = setmetatable({ [bonus] = 1 }, {
                __index = function()
                    return 0
                end,
            })
            return {
                ld.run(w.abilities.elemental_mastery.cooldown, e),
                ld.run(w.abilities.stormstrike.cooldown, e),
            }
        end
        assert.are.same({ 120, 8 }, cooldowns("none"))
        assert.are.same({ 90, 8 }, cooldowns("spiritcallers_storm_5pc"))
        assert.are.same({ 120, 7.5 }, cooldowns("spiritcallers_rage_5pc"))
    end)

    -- wowsims 4b0030a44b's spell data (spells_auto_gen.go Powers), every rank; the DB2's ladders (Chain Lightning 225..485,
    -- Mana Tide Totem 10/30/60/60) are wrong (owner rule 2026-11-06: wowsims over the DB2).
    it("costs every rank of Chain Lightning and Mana Tide Totem as wowsims's spell data", function()
        local e = ld.env(w)
        for key, costs in pairs({
            chain_lightning = { 245, 360, 425, 495 },
            mana_tide_totem = { 10, 20, 30, 60 },
        }) do
            local ids, got = KIT[key][1], {}
            for i = 1, #ids do
                for _, id in ipairs(ids) do
                    w.game.known[id] = false
                end
                w.game.known[ids[i]] = true
                got[i] = ld.run(w.abilities[key].spend, e)
            end
            assert.are.same(costs, got, key)
        end
    end)

    -- Elemental Alacrity (16578, aura 107 misc 10 on Lightning Bolt and Chain Lightning): Forever's trait
    -- curve, -170/-330/-500 ms (wowsims/forever's spell data; the DB2's Talent rows: -200 ms a rank of 5). Elemental
    -- Mastery (16166, wowsims's data, absent from the DB2): -500 ms on Lightning Bolt, -100% on Chain
    -- Lightning's cooldown, 15 s, 3 min.
    it(
        "shortens the casts with Elemental Alacrity and Elemental Mastery, which also lifts Chain Lightning's cooldown",
        function()
            for _, key in ipairs({ "lightning_bolt", "chain_lightning" }) do
                w.game.known[KIT[key][1][#KIT[key][1]]] = true
            end
            local function casts(e)
                local out = {}
                for _, key in ipairs({ "lightning_bolt", "chain_lightning" }) do
                    out[#out + 1] = math.floor(ld.run(w.abilities[key].cast, e) * 1000 + 0.5) / 1000
                end
                out[#out + 1] = ld.run(w.abilities.chain_lightning.cooldown, e)
                return out
            end
            local e = ld.env(w)
            assert.are.same({ 2.5, 2, 6 }, casts(e))
            e.talent.elemental_alacrity = { rank = 3, enabled = true }
            assert.are.same({ 2, 1.5, 6 }, casts(e))
            e.buff = buffs({ elemental_mastery = true })
            assert.are.same({ 1.5, 1.5, 0 }, casts(e))
            for _, field in ipairs({ "now", "handler" }) do
                e = ld.env(w)
                ld.run(w.abilities.elemental_mastery[field], e)
                assert.are.same({ "elemental_mastery" }, e.applied, field)
            end
            assert.are.same({ 16166, 15 }, { w.auras.elemental_mastery.id, w.auras.elemental_mastery.duration })
        end
    )

    -- Revelation (1323418, the weapon enchant 8217's Shaman buff; wowsims's data): one charge, 15 s, spent by the next
    -- spell its mask names (Lightning Bolt, Chain Lightning, Earth Shock; not Flame Shock).
    it("spends Revelation on Lightning Bolt, Chain Lightning and Earth Shock", function()
        assert.are.same({ 1323418, 15, 1 }, {
            w.auras.revelation.id,
            w.auras.revelation.duration,
            w.auras.revelation.max_stack,
        })
        for key, want in pairs({
            lightning_bolt = true,
            chain_lightning = true,
            earth_shock = true,
            flame_shock = false,
        }) do
            for _, field in ipairs({ "now", "handler" }) do
                local e = ld.env(w)
                e.setCooldown = function() end
                ld.run(w.abilities[key][field], e)
                local spent = false
                for _, k in ipairs(e.removed) do
                    spent = spent or k == "revelation"
                end
                assert.are.equal(want, spent, key .. " " .. field)
            end
        end
    end)

    -- L486: a Lightning Bolt or Chain Lightning spends only a charge up at its cast's start; one gained mid-cast (the
    -- last bolt landing) survives and the next Earth Shock takes it (shaman_elemental.log 29.19 -> 30.90, 137.44 ->
    -- 139.15, 165.87 -> 167.59). The belief reads `cast_start`, the sim its casting buff.
    it("keeps a Revelation charge gained during a Lightning Bolt or Chain Lightning cast (L486)", function()
        local function spends(key, field, revealedAt, set)
            local e = ld.env(w)
            e.buff = setmetatable({
                revelation = { up = true, stack = 1, remains = 10, applied = revealedAt },
            }, { __index = e.buff })
            set(e)
            ld.run(w.abilities[key][field], e)
            for _, k in ipairs(e.removed) do
                if k == "revelation" then
                    return true
                end
            end
            return false
        end
        local function hard(e) -- the belief: a cast started at 10
            e.instant, e.cast_start = false, 10
        end
        local function casting(e) -- the sim: the casting buff from 10, up through CAST_FINISH
            e.buff.casting = { up = true, applied = 10, remains = 0, stack = 1 }
        end
        local function instant(e)
            e.instant, e.cast_start = true, 0
        end
        for _, key in ipairs({ "lightning_bolt", "chain_lightning" }) do
            assert.is_false(spends(key, "now", 10.5, hard), key .. " now: gained mid-cast")
            assert.is_true(spends(key, "now", 9, hard), key .. " now: up at the start")
            assert.is_true(spends(key, "now", 9, instant), key .. " now: instant")
            assert.is_false(spends(key, "handler", 10.5, casting), key .. " handler: gained mid-cast")
            assert.is_true(spends(key, "handler", 9, casting), key .. " handler: up at the start")
            assert.is_true(spends(key, "handler", 9, function() end), key .. " handler: instant (no casting buff)")
        end
    end)

    -- Enchant IDs: DB2 70707 SpellEffect.EffectMiscValue_0 of each rank's Effect 360, lowest rank first (weapon buffs
    -- review §1); Rockbiter rank 2's 6 read in game (probe 2026-11-05, Shaman L10). 60 minutes: the tooltip and that
    -- probe (3578906 ms left at the first read), not the effect's 1800.
    local IMBUES = {
        rockbiter_weapon = { 29, 6, 1, 503, 1663, 683, 1664 },
        flametongue_weapon = { 5, 4, 3, 523, 1665, 1666 },
        windfury_weapon = { 283, 284, 525, 1669 },
        frostbrand_weapon = { 2, 12, 524, 1667, 1668 },
    }

    it("models each imbue on the main hand for its 60 minutes, replacing the others, as its own aura", function()
        for key, ids in pairs(IMBUES) do
            local aura, a = w.auras[key], w.abilities[key]
            assert.are.same({ ids, 3600, 1 }, { aura.enchants, aura.duration, aura.max_stack }, key)
            assert.is_nil(rawget(aura, "weaponEnchant"), key)
            -- upstream retail: prompted in combat from precombat while down, never while up
            assert.are.same({ true, key }, { a.essential, a.nobuff }, key)
            local others = {}
            for k in pairs(IMBUES) do
                if k ~= key then
                    others[#others + 1] = k
                end
            end
            table.sort(others)
            for _, field in ipairs({ "now", "handler" }) do
                local e = ld.env(w)
                ld.run(a[field], e)
                table.sort(e.removed)
                assert.are.same(others, e.removed, key)
                assert.are.same({ { key, "main_hand_enchant" }, 3600, 3600 }, {
                    e.applied,
                    e.durations[key],
                    e.durations.main_hand_enchant,
                }, key)
            end
        end
    end)
end)

-- The default priority, Enhancement (wowsims.com) (generated from wowsims/forever's APL), and its D1 focus tiers.
describe("Forever Shaman priorities", function()
    local packs = {}
    setup(function()
        for _, p in ipairs(assert(loadfile("tools/make_pack.lua"))("lists", "shaman")) do
            packs[p.name] = p
        end
    end)

    local PACK = "Enhancement (wowsims.com)"

    local function line(list, action, criteria)
        for i, e in ipairs(packs[PACK].lists[list]) do
            if e.action == action and (criteria == nil or e.criteria == criteria) then
                return i, e
            end
        end
        error("no " .. action .. " if " .. tostring(criteria))
    end

    it("#puc keeps the class file's generated block in step with APLs/", function()
        local mp = assert(loadfile("tools/make_pack.lua"))("lib")
        local f = assert(io.open(FILE))
        local src = f:read("*a")
        f:close()
        assert.are.equal(src, (mp.sync(src, mp.load("shaman"))))
    end)

    it("names only registered abilities, auras, settings and totem elements", function()
        local cls = ld.load(nil, FILE, "SHAMAN")
        -- Hekili_Shared's consumables, trinkets and racials (rule 13's); the engine's own list call
        local shared = {
            major_mana_potion = true,
            demonic_rune = true,
            dark_rune = true, -- TR-A (L2234): Elemental's line at 09ff1b358c
            use_items = true,
            call_action_list = true,
            blood_fury = true,
            berserking = true,
            stoneform = true, -- x4-racials: every pack
            shatter_curse = true,
        }
        local kinds = { buff = cls.auras, debuff = cls.auras, cooldown = cls.abilities, settings = cls.settings }
        local elements = { fire = true, earth = true, water = true, air = true, main_hand_enchant = true }
        local pe = require("Forever.helpers.pack_entries") -- a sequence's members walked too
        for list, entries in pairs(packs[PACK].lists) do
            for i, e in ipairs(pe.flat(entries)) do
                local where = list .. " " .. i
                assert.is_true(
                    cls.abilities[e.action] ~= nil
                        or shared[e.action] == true
                        or pe.LINE[e.action]
                        or pe.SHARED[e.action],
                    where
                )
                for kind, key in (e.criteria or ""):gmatch("(%a+)%.([%w_]+)") do
                    if kinds[kind] then
                        assert.is_true(
                            kinds[kind][key] ~= nil or elements[key] == true or pe.SHARED[key] == true,
                            where .. ": " .. key
                        )
                    elseif kind == "totem" then
                        assert.is_true(elements[key], where .. ": totem " .. key)
                    end
                end
            end
        end
    end)

    -- re-pin e2842f0a78: the build's own list (Water Shield, Magma and Windfury Totems, Fire Nova the filler)
    it(
        "tiers by role: the Maelstrom Lightning Bolt at 1, Water Shield and Flame Shock at 2, Fire Nova and totems none",
        function()
            local _, ws = line("default", "water_shield")
            local _, lb = line("single_target_rotation", "lightning_bolt")
            local _, fs = line("single_target_rotation", "flame_shock")
            local _, fn = line("single_target_rotation", "fire_nova")
            assert.are.same({ 2, 1, 2 }, { ws.focus, lb.focus, fs.focus })
            assert.is_nil(fn.focus)
            for _, key in ipairs({ "windfury_totem", "strength_of_earth_totem", "mana_spring_totem", "magma_totem" }) do
                local _, t = line("default", key)
                assert.is_nil(t.focus, key)
            end
        end
    )

    -- wowsims's autocast (rule 13) in the log's first-use order: Rage of the Farseer, then the trinket (use_items: the
    -- Phase 1 gear's trinkets have no use, so it follows)
    it("casts Rage of the Farseer off the GCD right before the trinket, as wowsims's autocast does", function()
        local ui = line("default", "use_items")
        local i, e = line("default", "rage_of_the_farseer")
        assert.are.same({ ui - 1, nil }, { i, e.criteria })
        assert.is_truthy(e.use_off_gcd)
    end)
end)

-- Through the real engine (headless.lua): a Shaman who knows the whole kit.
describe("Forever Shaman through the engine", function()
    local H

    local function character()
        local w = ld.load(nil, FILE, "SHAMAN")
        local known = {}
        for _, a in pairs(w.abilities) do
            for _, id in ipairs(idsOf(a)) do
                known[#known + 1] = id
            end
        end
        return {
            class = "SHAMAN",
            classID = 7,
            specID = 1489,
            level = 60,
            known = known,
            talents = {},
            power = { type = 0, token = "MANA", max = 5000, value = 5000 },
            speed = { 3.6 },
        },
            w
    end

    before_each(function()
        H = headless.new({ character = character(), pack = "Enhancement (wowsims.com)" })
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

    it(
        "resolves each totem buff by name and by its _totem alias to one aura, and an unknown totem buff stays unknown",
        function()
            local auras = H.Hekili.Class.auras
            for _, t in ipairs(TOTEM_AURAS) do
                local a = assert(auras[t[1]], t[1])
                assert.are.equal(a, auras[t[1] .. "_totem"], t[1])
                assert.are.equal(a, auras[t[3][1]], t[1])
                assert.are.equal(t[2], a.id, t[1])
            end
            assert.is_nil(auras.tremor_totem)
        end
    )

    -- L41: the percent-of-base costs price from the level-60 base 1520 (the mana meta's) before any cost read, each
    -- the nearest whole mana (CN22: wowsims e4ef929e54 mana.go rounds, from the game's form costs): Stormstrike's 8% is
    -- 121.6, so 122.
    it("prices the percent-of-base costs at 60 from base mana 1520: 152, 91, 122", function()
        local S, VS = H.Hekili.State, H.ns.VirtualState
        assert.are.same({ 1520, 152, 152, 91, 91, 122 }, {
            VS.BasePower(0),
            S.action.poison_cleansing_totem.cost,
            S.action.disease_cleansing_totem.cost,
            S.action.earthbind_totem.cost,
            S.action.grounding_totem.cost,
            S.action.stormstrike.cost,
        })
    end)

    -- Totemic Focus (16173, aura 108 misc 14, -5% a rank on mask 0x20081018: every totem, not Stormstrike; wowsims pin
    -- spells_auto_gen.go:13198): the client's totem cost read carries the cut, so the base it teaches (I.LearnBases)
    -- stays 1520 only when the cut is priced into the read: the talent's cost modifier on the totem does it (read
    -- through I.PassiveCostFactor).
    it("keeps base mana 1520 and Stormstrike at 122 under a Totemic Focus 5/5 totem cost read", function()
        local c = character()
        c.talents = { [16173] = 5 }
        local T = headless.new({ character = c, pack = "Enhancement (wowsims.com)" })
        local S, VS, I = T.Hekili.State, T.ns.VirtualState, T.ns.VirtualStateInternal
        T.ctl.costs[8166] = { { type = 0, cost = 114 } } -- Poison Cleansing Totem: 0.1 x 1520 x 0.75
        T.Fire("SPELLS_CHANGED")
        local function belief(key) -- the belief's price at the cast (I.CostOf)
            for a = 1, I.ab.n do
                if I.ab.key[a] == key then
                    return I.CostOf(a)
                end
            end
        end
        assert.are.same({ 1520, 122, 114, 65 * 0.75 }, {
            VS.BasePower(0),
            belief("stormstrike"),
            belief("poison_cleansing_totem"),
            belief("sentry_totem"),
        })
        -- the simulation's prices alike
        assert.are.same(
            { 122, 114, 65 * 0.75 },
            { S.action.stormstrike.cost, S.action.poison_cleansing_totem.cost, S.action.sentry_totem.cost }
        )
        assert.are.same({}, T.loadErrors)
    end)

    it("reads a totem buff through the engine by either name without an error", function()
        local S = H.Hekili.State
        for _, k in ipairs({ "stoneskin_totem", "stoneskin", "windfury_totem", "flametongue", "mana_tide_totem" }) do
            assert.is_false(S.buff[k].up, k)
        end
        assert.are.same({}, H.errors)
    end)

    it("answers a Searing Totem summoned in combat from the modelled slot, in the belief and the simulation", function()
        local VS, S = H.ns.VirtualState, H.Hekili.State
        local t = H.ctl.now + 1
        assert.is_true(headless.cycle(H, t))
        S.reset("Primary", true) -- at now: the cycle leaves the state after its simulated precombat totems
        assert.is_false(S.totem.fire.up) -- read out of combat: empty
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        local S0 = require("Game.State.helpers.fake_api").SECRET -- GetTotemInfo is secret in combat
        H.ctl.totems[1] = { name = S0, start = S0, duration = S0, icon = S0, spell = S0 }
        t = t + 1
        H.ctl.now = t
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 10438)
        H.Fire("PLAYER_TOTEM_UPDATE", 1)
        assert.is_true(headless.cycle(H, t + 0.1))
        local rec = VS.Totem(1, t + 0.1)
        assert.are.same({ t + 55, "modelled" }, { rec.est, rec.basis })
        assert.is_nil(VS.Totem(4, t + 0.1))
        S.reset("Primary", true) -- the simulation at now: the slot re-read after the reset, not the first read's 0
        assert.is_true(S.totem.fire.up)
        assert.are.equal(t + 55, S.totem.fire.expires)
        assert.is_false(S.totem.air.up)
        assert.are.same({}, H.errors)
    end)

    -- Totemic Recall (36936) through the real engine: a Windfury Totem cast in combat, then the recall: the air slot
    -- ends at the recall in the belief and the simulation, and Windfury's buff goes with it.
    it("ends a totem summoned in combat at a Totemic Recall, in the belief and the simulation", function()
        local VS, S = H.ns.VirtualState, H.Hekili.State
        local t = H.ctl.now + 1
        assert.is_true(headless.cycle(H, t))
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        local S0 = require("Game.State.helpers.fake_api").SECRET -- GetTotemInfo is secret in combat
        H.ctl.totems[4] = { name = S0, start = S0, duration = S0, icon = S0, spell = S0 }
        t = t + 1
        H.ctl.now = t
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 10614)
        H.Fire("PLAYER_TOTEM_UPDATE", 4)
        assert.is_true(headless.cycle(H, t + 0.1))
        assert.are.equal(t + 300, VS.Totem(4, t + 0.1).est)
        S.reset("Primary", true)
        assert.is_true(S.totem.air.up)
        assert.is_true(S.buff.windfury.up)
        t = t + 2
        H.ctl.now = t
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 36936)
        H.Fire("PLAYER_TOTEM_UPDATE", 4)
        assert.is_true(headless.cycle(H, t + 0.1))
        assert.is_nil(VS.Totem(4, t + 0.1))
        S.reset("Primary", true)
        assert.is_false(S.totem.air.up)
        assert.is_false(S.buff.windfury.up)
        assert.are.same({}, H.errors)
        -- not asserted: VS.TotemFacts(4) still answers (36936, "totemic_recall", 0, start, 0), a zero-length slot: it
        -- treats only an expiry <= 0 as empty (blocker repin-shaman-09-1)
    end)

    -- Weapon buffs review §4.2: the engine's buff.<imbue> and main_hand_enchant follow the belief's reads and models
    -- (the same answer in both layers), whatever the hand's temporary layer holds.
    it("answers the imbue auras alike in the belief and the engine: reads, a cast in combat, a swap", function()
        local VS, S, auras = H.ns.VirtualState, H.Hekili.State, H.Hekili.Class.auras
        local I = H.ns.VirtualStateInternal
        for _, k in ipairs({ "rockbiter_weapon", "flametongue_weapon", "windfury_weapon", "frostbrand_weapon" }) do
            local found -- every `enchants` aura crossed Build(def) with its IDs as plain numbers
            for _, rec in ipairs(I.def.auras) do
                found = rec.key == k and rec or found
            end
            assert.are.same(auras[k].enchants, assert(found, k).enchants)
            assert.is_nil(getmetatable(found.enchants))
        end
        local function same(t, want)
            S.reset("Primary", true)
            for k, up in pairs(want) do
                local rec = VS.Aura("player", auras[k].id, t)
                assert.are.equal(up, rec ~= nil, k)
                assert.are.equal(up, S.buff[k].up, k)
                if up then
                    assert.is_true(math.abs(S.buff[k].remains - (rec.est - t)) < 0.2, k)
                end
            end
        end
        local OIL = { hasEnchant = true, enchantType = 2, timeLeft = 900000, charges = 0, enchantID = 2628 }
        local NONE = { hasEnchant = false, enchantType = 0, timeLeft = 0, charges = 0, enchantID = 0 }
        local t = H.ctl.now + 1
        H.ctl.enchants[0] = { OIL, NONE } -- an oil alone: no imbue
        H.Fire("WEAPON_ENCHANT_CHANGED")
        assert.is_true(headless.cycle(H, t))
        same(t, { main_hand_enchant = false, rockbiter_weapon = false })
        H.ctl.enchants[0] =
            { OIL, { hasEnchant = true, enchantType = 3, timeLeft = 1700000, charges = 0, enchantID = 1664 } }
        H.Fire("WEAPON_ENCHANT_CHANGED")
        t = t + 1
        assert.is_true(headless.cycle(H, t))
        same(t, { main_hand_enchant = true, rockbiter_weapon = true, flametongue_weapon = false })
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        t = t + 1
        H.ctl.now = t
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 16342) -- Flametongue in combat: modelled, replaces
        assert.is_true(headless.cycle(H, t + 0.1))
        same(t + 0.1, { main_hand_enchant = true, rockbiter_weapon = false, flametongue_weapon = true })
        H.ctl.enchants[0] = nil -- swapped for an unenchanted weapon in combat: read
        H.Fire("WEAPON_SLOT_CHANGED", 0)
        t = t + 1
        assert.is_true(headless.cycle(H, t))
        same(t, { main_hand_enchant = false, flametongue_weapon = false })
        assert.are.same({}, H.errors)
    end)

    -- Upstream's `essential`: a precombat imbue line is prompted in combat while the imbue is down, never while up.
    it("prompts an essential precombat imbue line in combat only while the main hand has no imbue", function()
        local out = H.Hekili.Engine.Output.Primary
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        local pack = H.Hekili.DB.profile.packs["Enhancement (wowsims.com)"]
        local line = { enabled = true, action = "rockbiter_weapon", criteria = "!buff.main_hand_enchant.up" }
        pack.lists = { precombat = { line }, default = {} }
        H.Hekili:LoadScripts()
        H.Hekili:ReviewPacks()
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        local t = H.ctl.now + 0.2
        assert(headless.cycle(H, t))
        assert.are.equal("rockbiter_weapon", out.count > 0 and out.recs[1].actionName or false)
        H.ctl.enchants[0] =
            { { hasEnchant = true, enchantType = 3, timeLeft = 1700000, charges = 0, enchantID = 1664 } }
        H.Fire("WEAPON_ENCHANT_CHANGED")
        t = t + 0.2
        assert(headless.cycle(H, t))
        assert.are.equal(false, out.count > 0 and out.recs[1].actionName or false)
        assert.are.same({}, H.errors)
    end)

    it("recommends Rage of the Farseer in combat when ready, only with Cooldowns on", function()
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        -- the main hand's Flametongue up (rank 6, 1666), so the pack's need-based imbue line stays silent
        H.ctl.enchants[0] =
            { { hasEnchant = true, enchantType = 3, timeLeft = 3600000, charges = 0, enchantID = 1666 } }
        H.Fire("WEAPON_ENCHANT_CHANGED")
        -- and Water Shield up, so its line (R55: while the shield is down) stays silent
        H.ctl.auras.player.HELPFUL[1] =
            { spellId = H.Hekili.Class.auras.water_shield.id, expirationTime = H.ctl.now + 600, applications = 3 }
        H.Fire("UNIT_AURA", "player")
        -- and the build's four totems standing, so their refresh lines (remains<=2) stay silent too
        local A = H.Hekili.Class.abilities
        for slot, key in ipairs({ "magma_totem", "strength_of_earth_totem", "mana_spring_totem", "windfury_totem" }) do
            H.ctl.totems[slot] = { name = "", start = H.ctl.now, duration = 120, icon = 0, spell = A[key].id }
            H.Fire("PLAYER_TOTEM_UPDATE", slot)
        end
        H.Fire("PLAYER_TARGET_CHANGED")
        local t = H.ctl.now + 0.2
        assert(headless.cycle(H, t))
        local out = H.Hekili.Engine.Output.Primary
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        local cds = H.Hekili.DB.profile.toggles.cooldowns
        H.Fire("PLAYER_REGEN_DISABLED")
        for _, on in ipairs({ true, false }) do
            cds.value = on
            t = t + 0.2
            assert(headless.cycle(H, t))
            assert.are.same({}, H.errors)
            local first = out.recs[1] and out.recs[1].actionName
            assert.are.equal(on, first == "rage_of_the_farseer", tostring(first))
        end
    end)

    it("keeps Stormstrike's debuff up while a Lightning Bolt flies and ends it at the landing", function()
        local VS = H.ns.VirtualState
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        local id = H.Hekili.Class.auras.stormstrike.id
        local t = H.ctl.now + 1
        local function cast(spell, at)
            H.ctl.now = at
            H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. spell, spell)
            assert.is_true(headless.cycle(H, at + 0.01))
        end
        cast(17364, t)
        assert.is_not_nil(VS.Aura("target", id, t + 0.02))
        cast(15208, t + 1.5) -- Lightning Bolt: in flight for 2 s
        assert.is_not_nil(VS.Aura("target", id, t + 2)) -- Chain Lightning right after the bolt still sees it
        assert.is_nil(VS.Aura("target", id, t + 4))
        assert.are.same({}, H.errors)
    end)
end)

-- The Shield setting at run time (sha-110 I3, owner 2026-12-12): Elemental in combat with full mana, its four totems
-- standing, a character who knows every rank of the kit (Water Shield 408510 and Lightning Shield 324 among them). The
-- base queue is the one with Shield None and no shield up; the shield line sits after Mana Tide Totem (silent at full
-- mana), so a missing shield leads the queue. SHA-120 (owner 2026-12-18): Water Shield in combat only with Shield Refresh
-- on (off by default) and mana under its threshold (20%); before the pull at any mana. `o`: { refresh, threshold, ooc }.
describe("Forever Shaman Shield setting through the engine", function()
    local PACK, SPEC = "Elemental (wowsims.com)", 100071

    local function queue(shield, up, mana, noWater, o)
        o = o or {}
        local w = ld.load(nil, FILE, "SHAMAN")
        local known = {}
        for _, a in pairs(w.abilities) do
            for _, id in ipairs(idsOf(a)) do
                if not (noWater and id == 408510) then -- Water Shield is a Restoration talent (owner 2026-12-13)
                    known[#known + 1] = id
                end
            end
        end
        local H = headless.new({
            character = {
                class = "SHAMAN",
                classID = 7,
                specID = 1489,
                level = 60,
                known = known,
                talents = {},
                power = { type = 0, token = "MANA", max = 6000, value = mana or 6000 },
                speed = { 2.9 },
            },
            pack = PACK,
        })
        assert.are.same({}, H.loadErrors)
        local hk = H.Hekili
        local sp = rawget(hk.DB.profile.specs, SPEC)
        assert(hk.Engine.SetSetting(sp, assert(H.ns.SettingEntry(SPEC, "shield")), H.ns.PackID(PACK), shield))
        for key, v in pairs({ shield_refresh = o.refresh, shield_refresh_threshold = o.threshold }) do
            assert(hk.Engine.SetSetting(sp, assert(H.ns.SettingEntry(SPEC, key)), H.ns.PackID(PACK), v))
        end
        hk:SettingsChanged()
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        if up then
            H.ctl.auras.player.HELPFUL[1] =
                { spellId = hk.Class.auras[up].id, expirationTime = H.ctl.now + 600, applications = 3 }
            H.Fire("UNIT_AURA", "player")
        end
        local A = hk.Class.abilities
        for slot, key in ipairs({ "searing_totem", "strength_of_earth_totem", "mana_spring_totem", "windfury_totem" }) do
            H.ctl.totems[slot] = { name = "", start = H.ctl.now, duration = 120, icon = 0, spell = A[key].id }
            H.Fire("PLAYER_TOTEM_UPDATE", slot)
        end
        if o.distance then -- Lightning Bolt's 30 yd (the fake client's default is 5: a 0.25 s flight window)
            for _, id in ipairs(idsOf(A.lightning_bolt)) do
                H.ctl.ranges[id] = { 0, 30 }
            end
            H.ctl.distance.target = o.distance
            H.Fire("SPELLS_CHANGED")
        end
        H.Fire("PLAYER_TARGET_CHANGED")
        assert.is_true(hk.Engine.Subscribe("Primary", function() end))
        if not o.ooc then
            H.Fire("PLAYER_REGEN_DISABLED")
        end
        local t = H.ctl.now
        for _ = 1, 2 do
            t = t + 0.2
            assert(headless.cycle(H, t))
        end
        -- our auras secret in combat (live), then a Lightning Bolt crit at each offset: its row `o.lag` s after the
        -- success (0: the same frame), its amount secret with `o.secret` (live, L67), with `o.between` another
        -- Lightning Bolt's success between the two (a second ticket open for the row)
        if o.crits then
            H.ctl.auraError.player = true
            local t0, lag = t, o.lag or 0
            for i, dt in ipairs(o.crits) do
                H.ctl.now = t0 + dt
                H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. i, A.lightning_bolt.id)
                if o.between then
                    H.ctl.now = t0 + dt + lag / 2
                    H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-b" .. i, A.lightning_bolt.id)
                end
                H.ctl.now = t0 + dt + lag
                H.Fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", o.secret and SECRET or 300, 8)
                t = t0 + dt + lag + 0.2
                assert(headless.cycle(H, t))
            end
            t = t + 0.2
            assert(headless.cycle(H, t))
        end
        assert.are.same({}, H.errors)
        local out, names = hk.Engine.Output.Primary, {}
        for i = 1, out.count do
            names[i] = out.recs[i].actionName
        end
        return names
    end

    it("keeps up the shield the setting names, and nothing more", function()
        local base = queue("none")
        assert.is_true(#base > 0)
        for _, k in ipairs(base) do
            assert.is_falsy(k == "water_shield" or k == "lightning_shield", table.concat(base, " "))
        end
        -- Water at the default: before the pull at any mana, never in combat (wowsims's play)
        assert.are.same(base, queue("water"))
        assert.are.same(queue("none", nil, 1000), queue("water", nil, 1000))
        for _, mana in ipairs({ 6000, 1000 }) do
            local pre = queue("water", nil, mana, nil, { ooc = true })
            assert.are.equal("water_shield", pre[1], table.concat(pre, " "))
        end
        -- Refresh on: in combat only while mana is under the threshold, the shield right after Mana Tide Totem
        assert.are.same(base, queue("water", nil, nil, nil, { refresh = true }))
        assert.are.same(queue("none", nil, 3500), queue("water", nil, 3500, nil, { refresh = true }))
        local low = queue("water", nil, 1000, nil, { refresh = true })
        assert.are.same({ "mana_tide_totem", "water_shield" }, { low[1], low[2] }, table.concat(low, " "))
        assert.are.same(queue("none", nil, 1000), queue("water", "water_shield", 1000, nil, { refresh = true }))
        -- a higher threshold: at a third of the pool too
        local third = queue("water", nil, 2000, nil, { refresh = true, threshold = 50 })
        assert.are.same({ "mana_tide_totem", "water_shield" }, { third[1], third[2] }, table.concat(third, " "))
        assert.are_not.equal("water_shield", queue("water", nil, 2000, nil, { refresh = true })[2])
        -- Lightning: kept up in combat at any mana, as before; the Refresh settings do not touch it
        local lightning = queue("lightning")
        assert.are.equal("lightning_shield", lightning[1], table.concat(lightning, " "))
        assert.are.same(base, queue("lightning", "lightning_shield"))
        assert.are.same(lightning, queue("lightning", nil, nil, nil, { refresh = true }))
    end)

    -- (SHA-120 r6, owner 2026-12-19, review I1) our auras are secret in combat, so the belief spends Water Shield's
    -- globes itself: one at each of our spell crits (a plain fact), at most one a 3.5 s window; the shield closes at its
    -- last globe and, with Refresh on and mana under the threshold, the recast line shows. Refresh off: never in combat.
    it("recasts Water Shield after crits spent its last globe, with Refresh on", function()
        local function has(list)
            for _, k in ipairs(list) do
                if k == "water_shield" then
                    return true
                end
            end
            return false
        end
        local on = { refresh = true }
        on.crits = { 1, 2, 5, 9 } -- the crit at 2 falls inside the first's window: three globes spent by 9
        local spent = queue("water", "water_shield", 1000, nil, on)
        assert.is_true(has(spent), table.concat(spent, " "))
        on.crits = { 1, 2, 5 } -- one globe left
        local left = queue("water", "water_shield", 1000, nil, on)
        assert.is_false(has(left), table.concat(left, " "))
        local off = queue("water", "water_shield", 1000, nil, { crits = { 1, 2, 5, 9 } })
        assert.is_false(has(off), table.concat(off, " "))
        -- live's shape: a target 20 yd away, the bolt's row 1.2 s after its success (its 1 s flight and the row's
        -- delay), its amount secret; and with the next bolt's success between the two
        local live = { refresh = true, crits = { 1, 5, 9 }, lag = 1.2, secret = true, distance = 20 }
        local far = queue("water", "water_shield", 1000, nil, live)
        assert.is_true(has(far), table.concat(far, " "))
        live.between = true
        local queued = queue("water", "water_shield", 1000, nil, live)
        assert.is_true(has(queued), table.concat(queued, " "))
        live.crits = { 1, 5 }
        local one = queue("water", "water_shield", 1000, nil, live)
        assert.is_false(has(one), table.concat(one, " "))
    end)

    -- owner 2026-12-13 (L2234): Water Shield is a Restoration talent, Lightning Shield baseline; the default (Water) falls
    -- back to Lightning Shield while Water Shield is not known. Lightning and None behave as before.
    it("falls back to Lightning Shield when the default's Water Shield is not known", function()
        local base = queue("none", nil, nil, true)
        local fall = queue("water", nil, nil, true)
        assert.are.equal("lightning_shield", fall[1], table.concat(fall, " "))
        assert.are.equal(base[1], fall[2], table.concat(fall, " "))
        assert.are.same(base, queue("water", "lightning_shield", nil, true))
        assert.are.equal("lightning_shield", queue("lightning", nil, nil, true)[1])
        assert.are.same(base, queue("none", nil, nil, true))
        local pre = queue("water", nil, nil, nil, { ooc = true }) -- known: the Water line, not Lightning
        assert.are.equal("water_shield", pre[1], table.concat(pre, " "))
        for _, k in ipairs(queue("water", nil, 1000, nil, { refresh = true })) do
            assert.are_not.equal("lightning_shield", k)
        end
    end)
end)

describe("Forever Shaman manual-press kit", function()
    local w

    before_each(function()
        w = ld.load(nil, FILE, "SHAMAN")
    end)

    local function ranks(t)
        return setmetatable(t, {
            __index = function()
                return { rank = 0, enabled = false }
            end,
        })
    end

    it("cuts the healing spells by Improved Healing Wave, Tidal Focus and Nature's Swiftness", function()
        local e = ld.env(w)
        w.game.known[25357], w.game.known[10468], w.game.known[10623], w.game.known[1239243] = true, true, true, true
        e.talent = ranks({ improved_healing_wave = { rank = 5 }, tidal_focus = { rank = 5 } })
        assert.is_near(2.5, ld.run(w.abilities.healing_wave.cast, e), 1e-9)
        assert.is_near(620 * 0.95, ld.run(w.abilities.healing_wave.spend, e), 1e-9)
        assert.is_near(380 * 0.95, ld.run(w.abilities.lesser_healing_wave.spend, e), 1e-9)
        assert.is_near(405 * 0.95, ld.run(w.abilities.chain_heal.spend, e), 1e-9)
        assert.is_near(230 * 0.95, ld.run(w.abilities.riptide.spend, e), 1e-9)
        e.talent = ranks({ improved_ghost_wolf = { rank = 2 } })
        assert.are.equal(0, ld.run(w.abilities.ghost_wolf.cast, e))
        e.talent = ranks({})
        assert.are.equal(3, ld.run(w.abilities.ghost_wolf.cast, e))
    end)

    it("prices totems by Totemic Focus and Grounding Totem's cooldown by Guardian Totems", function()
        local e = ld.env(w)
        w.game.known[10497] = true
        e.talent = ranks({ totemic_focus = { rank = 5 }, guardian_totems = { rank = 2 } })
        assert.is_near(100 * 0.75, ld.run(w.abilities.mana_spring_totem.spend, e), 1e-9)
        assert.are.equal(13, ld.run(w.abilities.grounding_totem.cooldown, e))
        assert.are.equal(30, ld.run(w.abilities.stoneclaw_totem.cooldown, e))
        assert.is_near(0.25, ld.run(w.abilities.totemic_call.spend, e), 1e-9) -- a fraction: its cut is the cost modifier
    end)

    -- wowsims e4ef929e54 totems.go registerTotemicRecallSpell (36936: level 20, a 1.5 s GCD, no cost): every totem
    -- standing goes down (each element's slot ends at the cast) and with it every totem buff on us. Its refund (25% of
    -- the standing totems' base costs) is not modelled: neither layer names the standing totem (blocker repin-shaman-09-1).
    it("Totemic Recall takes down every totem slot and every totem buff, in both layers", function()
        w.game.known[36936] = true
        for _, field in ipairs({ "now", "handler" }) do
            local e = ld.env(w)
            local slots = {}
            e.summonTotem = function(_, elem, duration)
                slots[#slots + 1] = { elem, duration }
            end
            ld.run(w.abilities.totemic_recall[field], e)
            table.sort(slots, function(x, y)
                return x[1] < y[1]
            end)
            assert.are.same({ { "air", 0 }, { "earth", 0 }, { "fire", 0 }, { "water", 0 } }, slots, field)
            table.sort(e.removed)
            assert.are.same({
                "fire_resistance",
                "flametongue",
                "frost_resistance",
                "grace_of_air",
                "healing_stream",
                "mana_spring",
                "mana_tide",
                "nature_resistance",
                "stoneskin",
                "strength_of_earth",
                "windfury",
                "windwall",
            }, e.removed, field)
            assert.are.same({}, e.applied, field)
            assert.are.same({}, e.gained, field)
        end
        assert.is_true(ld.run(w.abilities.totemic_recall.known, ld.env(w)))
    end)

    it("spends Nature's Swiftness on every spell its mask holds, instant", function()
        for _, key in ipairs({ "healing_wave", "lesser_healing_wave", "chain_heal", "ghost_wolf" }) do
            local e = ld.env(w)
            e.buff = buffs({ natures_swiftness = true })
            assert.are.equal(0, ld.run(w.abilities[key].cast, e), key)
            for _, f in ipairs({ "now", "handler" }) do
                e.removed = {}
                ld.run(w.abilities[key][f], e)
                assert.are.same({ "natures_swiftness" }, e.removed, key .. " " .. f)
            end
        end
    end)

    it("carries the Cooldown Manager's links and the pin's durations on the new auras", function()
        local function has(a, id)
            for _, v in ipairs(idsOf(a)) do
                if v == id then
                    return true
                end
            end
        end
        for aura, id in pairs({
            frost_shock = 10473,
            riptide = 1239243,
            ghost_wolf = 1238640,
            earthbound = 1238289,
            ancestral_fortitude = 16177,
            grounding = 8179,
            flurry = 16256,
            elemental_devastation = 30160,
            improved_stormstrike = 1223031,
            stormstrike = 410156,
        }) do
            assert.is_true(has(w.auras[aura], id), aura)
        end
        assert.are.same({ 5, 15 }, { w.auras.earthbound.duration, w.auras.ancestral_fortitude.duration })
        assert.is_nil(has(w.auras.water_shield, 52127)) -- the CDM item 200334 is a dead entry (no such spell)
    end)
end)

-- REPIN-135-SHAMAN: spell haste shortens a spell's global cooldown, not a melee strike's (its defense type). Warcraft
-- Logs, two Shamans with about 1.5% gear haste: Stormstrike 1.500 s, the shocks beside it 1.48.
describe("Stormstrike's global cooldown under spell haste", function()
    it("stays 1.5 s in the sim and in the belief while a shock's and Fire Nova's shrink", function()
        local w = ld.load(nil, "src/Hekili_Shaman/Shaman.lua", "SHAMAN")
        local H = headless.new({
            character = {
                class = "SHAMAN",
                classID = 7,
                specID = 1489,
                level = 60,
                known = { 17364, w.abilities.earth_shock.id, w.abilities.fire_nova.id },
                power = { type = 0, token = "MANA", max = 5000 },
                speed = { 3.6 },
                spellHaste = 15,
            },
            pack = "Enhancement (wowsims.com)",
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
        assert.are.same({ 1.5, 1.5 }, lengths("stormstrike"))
        for _, key in ipairs({ "earth_shock", "fire_nova" }) do
            local len = lengths(key)
            assert.is_true(math.abs(len[1] - 1.5 / 1.15) < 1e-9 and math.abs(len[2] - 1.5 / 1.15) < 1e-9, key)
        end
    end)
end)
