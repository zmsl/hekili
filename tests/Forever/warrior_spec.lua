-- tests/Forever/warrior_spec.lua: the Forever Warrior class file's registrations against the Forever DB2 (build
-- 1.60.1.70338, wowdb), loaded headless through a recording stand-in for Hekili (helpers/load_warrior.lua). What Hekili
-- does with them is verified in game (the plan's checkpoint).
local lw = require("Forever.helpers.load_warrior")
local alloc = require("Game.State.helpers.alloc")
local pe = require("Forever.helpers.pack_entries") -- a pack check walks a sequence's members too
-- the project interpreter when bootstrapped, else the system one (as tools/list_api_reads.sh picks it)
local LUA = io.open(".lua/bin/lua") and ".lua/bin/lua" or "lua5.1"

-- key = { spell IDs in rank order, cost in rage with every talent at rank 0, cooldown, gcd }, from the DB2 (the cost
-- column / 10; the cooldown is the larger of RecoveryTime and CategoryRecoveryTime; gcd "off" where StartRecoveryTime
-- is 0).
local KIT = {
    battle_shout = { { 6673, 5242, 6192, 11549, 11550, 11551, 25289 }, 10, 0, "spell" },
    battle_stance = { { 2457 }, 0, 1, "off" },
    berserker_rage = { { 18499 }, 0, 30, "spell" },
    berserker_stance = { { 2458 }, 0, 1, "off" },
    bloodrage = { { 2687 }, 0, 60, "off" },
    bloodthirst = { { 23881, 23892, 23893, 23894 }, 30, 6, "spell" },
    challenging_shout = { { 1161 }, 5, 600, "spell" },
    charge = { { 100, 6178, 11578 }, 0, 15, "off" },
    cleave = { { 845, 7369, 11608, 11609, 20569 }, 20, 0, "off" },
    concussion_blow = { { 12809 }, 10, 45, "off" },
    death_wish = { { 12328 }, 10, 180, "spell" },
    defensive_stance = { { 71 }, 0, 1, "off" },
    demoralizing_shout = { { 1160, 6190, 11554, 11555, 11556 }, 10, 0, "spell" },
    disarm = { { 676 }, 20, 60, "spell" },
    execute = { { 5308, 20658, 20660, 20661, 20662 }, 15, 0, "spell" },
    hamstring = { { 1715, 7372, 7373 }, 10, 0, "spell" },
    heroic_strike = { { 78, 284, 285, 1608, 11564, 11565, 11566, 11567, 25286 }, 15, 0, "off" },
    intercept = { { 20252, 20616, 20617 }, 10, 30, "off" },
    intimidating_shout = { { 5246 }, 25, 180, "spell" },
    last_stand = { { 12975 }, 0, 180, "off" },
    mocking_blow = { { 694, 7400, 7402, 20559, 20560 }, 10, 120, "spell" },
    mortal_strike = { { 12294, 21551, 21552, 21553 }, 30, 6, "spell" },
    overpower = { { 7384, 7887, 11584, 11585 }, 5, 5, "spell" },
    piercing_howl = { { 12323 }, 10, 0, "spell" },
    pummel = { { 6552, 6554 }, 10, 10, "spell" },
    recklessness = { { 1719 }, 0, 1800, "spell" },
    rend = { { 772, 6546, 6547, 6548, 11572, 11573, 11574 }, 10, 0, "spell" },
    reckless_swings = { { 1329555 }, 0, 15, "spell" },
    retaliation = { { 20230 }, 0, 900, "spell" },
    revenge = { { 6572, 6574, 7379, 11600, 11601, 25288 }, 5, 5, "spell" },
    shield_bash = { { 72, 1671, 1672 }, 10, 12, "spell" },
    shield_block = { { 2565 }, 10, 5, "off" },
    shield_slam = { { 23922, 23923, 23924, 23925 }, 20, 6, "spell" },
    shield_wall = { { 871 }, 0, 900, "spell" },
    slam = {
        { 1240193, 1464, 8820, 11604, 11605, 1310196, 1310197, 1310198, 1310199, 1310200 },
        15,
        15,
        "spell",
    },
    spearing_strike = { { 1310222 }, 0, 15, "spell" }, -- hotfix 115073 (build 71427): free, 15 s (wowsims 9043860dad)
    sunder_armor = { { 7386, 7405, 8380, 11596, 11597 }, 15, 0, "spell" },
    sweeping_strikes = { { 12292 }, 30, 30, "off" },
    taunt = { { 355 }, 0, 8, "off" },
    thunder_clap = { { 6343, 8198, 8204, 8205, 11580, 11581 }, 20, 6, "spell" },
    victory_rush = { { 402927 }, 0, 30, "spell" },
    whirlwind = { { 1680 }, 25, 10, "spell" },
}

-- key = { definition spell, max rank } of each of the 53 talent nodes (ForeverProbe export, client 1.60.1.70374,
-- 2026-10-15: 17 Arms, 17 Fury, 18 Protection by the nodes' columns; wowsims/forever's tree at 4b0030a44b for the
-- hotfixes since: Bloodthrill 2, Flurry 3 and Improved Tactical Mastery 3 ranks, Raging Blows now Improved Whirlwind,
-- Reckless Swings new). Every owned multi-rank node reported its rank 1
-- spell at its current rank, so no rank aliases; Iron Will and Defiance define themselves by a higher DB2 rank's ID.
local TALENTS = {
    anger_management = { 12296, 1 },
    bloodthrill = { 1289682, 2 },
    deep_wounds = { 12834, 3 },
    deflection = { 16462, 5 },
    impale = { 16493, 2 },
    improved_charge = { 12285, 2 },
    improved_hamstring = { 12289, 3 },
    improved_heroic_strike = { 12282, 3 },
    improved_overpower = { 12290, 2 },
    improved_rend = { 12286, 3 },
    improved_slam = { 12862, 2 },
    improved_tactical_mastery = { 12295, 3 },
    mortal_strike = { 12294, 1 },
    spearing_strike = { 1310222, 1 },
    sweeping_strikes = { 12292, 1 },
    two_handed_weapon_specialization = { 12163, 3 },
    weaponmaster = { 1290261, 5 },
    blood_craze = { 16487, 3 },
    bloodthirst = { 23881, 1 },
    booming_voice = { 12321, 5 },
    cruelty = { 12320, 5 },
    death_wish = { 12328, 1 },
    dual_wield_specialization = { 23584, 5 },
    enrage = { 12317, 5 },
    flurry = { 12319, 3 },
    furious_precision = { 1323963, 3 },
    gore_drinker = { 1323967, 2 },
    improved_berserker_rage = { 20500, 2 },
    improved_execute = { 20502, 2 },
    improved_intercept = { 20504, 2 },
    lingering_rage = { 1323964, 5 },
    piercing_howl = { 12323, 1 },
    improved_whirlwind = { 1310315, 2 },
    reckless_swings = { 1329555, 1 },
    unbridled_wrath = { 12322, 5 },
    anticipation = { 12297, 5 },
    one_handed_weapon_specialization = { 16538, 5 }, -- "Bastion" on Forever
    concussion_blow = { 12809, 1 },
    defiance = { 12792, 3 },
    focused_rage = { 29787, 3 },
    improved_bloodrage = { 12301, 2 },
    improved_disarm = { 12313, 3 },
    improved_revenge = { 12797, 3 },
    improved_shield_bash = { 12311, 2 },
    improved_shield_wall = { 12312, 2 },
    improved_sunder_armor = { 12308, 3 },
    improved_thunder_clap = { 12287, 3 },
    iron_will = { 12962, 3 }, -- 3 ranks since hotfix push 115073 (wowsims 9043860dad)
    last_stand = { 12975, 1 },
    master_of_defense = { 1310316, 2 },
    shield_slam = { 23922, 1 },
    shield_specialization = { 12298, 5 },
    vanguard = { 1310317, 1 },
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

describe("Forever Warrior", function()
    local w

    before_each(function()
        w = lw.load()
    end)

    it(
        "registers the Classic kit plus Victory Rush and Spearing Strike with the DB2's ranks, costs and cooldowns",
        function()
            local e = lw.env(w)
            local n = 0
            for key, a in pairs(w.abilities) do
                n = n + 1
                local want = KIT[key]
                assert.is_not_nil(want, "unexpected ability " .. key)
                assert.are.same(want[1], idsOf(a), key)
                assert.are.same(
                    { want[2], want[3], want[4] },
                    { lw.run(a.spend, e) or 0, lw.run(a.cooldown, e), a.gcd },
                    key
                )
                assert.are.equal("function", type(a.known), key)
            end
            assert.are.equal(42, n)
            assert.are.equal(1.5, lw.run(w.abilities.slam.cast, e))
            assert.is_true(w.abilities.heroic_strike.onNextSwing and w.abilities.cleave.onNextSwing)
            -- Sweeping Strikes under the native Cooldowns toggle (APL usability audit A): off, the engine skips its line
            assert.are.equal("cooldowns", w.abilities.sweeping_strikes.toggle)
            -- the user's audit rulings (2026-10-21): Death Wish under Cooldowns; Bloodrage, Intimidating Shout and Mocking
            -- Blow under none; Disarm under Defensives
            assert.are.equal("cooldowns", w.abilities.death_wish.toggle)
            assert.are.equal("cooldowns", w.abilities.recklessness.toggle)
            assert.is_nil(w.abilities.bloodrage.toggle)
            assert.is_nil(w.abilities.intimidating_shout.toggle)
            assert.is_nil(w.abilities.mocking_blow.toggle)
            assert.are.equal("defensives", w.abilities.disarm.toggle)
        end
    )

    it("models the talent-modified costs per rank, Focused Rage on the abilities its class mask names", function()
        local e = lw.env(w)
        e.talent = rank(2)
        local function at(key)
            return lw.run(w.abilities[key].spend, e)
        end
        -- Focused Rage -1 a rank; Improved Heroic Strike -1, Improved Execute -3/-5,
        -- Improved Sunder Armor -1, Improved Thunder Clap -2 a rank; Booming Voice -5% a rank on the shouts (flat
        -- first, then the percentage); floored at 0
        assert.are.same({ 11, 18, 8, 11, 14, 23, 3, 28, 9, 7.2 }, {
            at("heroic_strike"),
            at("cleave"),
            at("execute"),
            at("sunder_armor"),
            at("thunder_clap"),
            at("whirlwind"),
            at("overpower"),
            at("mortal_strike"),
            at("battle_shout"),
            at("demoralizing_shout"),
        })
        assert.are.same({ 8, 7 }, { lw.run(w.abilities.taunt.cooldown, e), lw.run(w.auras.shield_block.duration, e) })
    end)

    -- wowsims/forever's (MIT, https://github.com/wowsims/forever) logged costs (tests/Forever/wowsims/warrior_*.log,
    -- "Casting ... (Cost = N"): the DB2 holds one value per talent spell, so the per-rank steps are the logs'.
    it("prices each wowsims build's casts as wowsims/forever's logs do", function()
        local e = lw.env(w)
        local function build(t)
            return setmetatable({}, {
                __index = function(_, k)
                    return { rank = t[k] or 0, enabled = (t[k] or 0) > 0 }
                end,
            })
        end
        local function at(key)
            return lw.run(w.abilities[key].spend, e)
        end
        -- Protection: Focused Rage 3, Improved Thunder Clap 1, Improved Heroic Strike 3
        e.talent = build({ focused_rage = 3, improved_thunder_clap = 1, improved_heroic_strike = 3 })
        assert.are.same({ 17, 2, 12, 7, 9, 15, 7, 10, 10 }, {
            at("shield_slam"),
            at("revenge"),
            at("sunder_armor"),
            at("rend"),
            at("heroic_strike"),
            at("thunder_clap"),
            at("demoralizing_shout"),
            at("shield_block"),
            at("battle_shout"),
        })
        -- Fury: Improved Execute 2, Booming Voice 2, Improved Heroic Strike 3
        e.talent = build({ improved_execute = 2, booming_voice = 2, improved_heroic_strike = 3 })
        assert.are.same(
            { 10, 9, 12, 30 },
            { at("execute"), at("battle_shout"), at("heroic_strike"), at("bloodthirst") }
        )
    end)

    -- The belief prices a cast in Families/Now.lua's context: its reads (talent, max, ...) and no state functions.
    it("prices the offensive costs in the belief's now context, which has no state functions", function()
        local e = lw.env(w)
        local ctx = { talent = rank(2), max = math.max, min = math.min, floor = math.floor }
        for _, key in ipairs({ "whirlwind", "mortal_strike", "sunder_armor", "execute" }) do
            assert.are.equal(
                lw.run(w.abilities[key].spend, setmetatable({ talent = ctx.talent }, { __index = e })),
                lw.run(w.abilities[key].spend, ctx),
                key
            )
        end
        assert.are.equal(23, lw.run(w.abilities.whirlwind.spend, ctx))
    end)

    it(
        "casts Slam 0.25 s and a GCD 0.25 s shorter, on a cooldown 2.5 s shorter, a rank of Improved Slam (wowsims/forever 12862)",
        function()
            local e = lw.env(w)
            local slam = w.abilities.slam
            local function fields()
                return { lw.run(slam.cast, e), lw.run(slam.gcdTime, e), lw.run(slam.cooldown, e) }
            end
            e.talent = rank(0)
            assert.are.same({ 1.5, nil, 15 }, fields()) -- no gcdTime: the "spell" GCD kind's 1.5 s
            e.talent = rank(1)
            assert.are.same({ 1.25, 1.25, 12.5 }, fields())
            e.talent = rank(2)
            assert.are.same({ 1.0, 1.0, 10 }, fields()) -- wowsims's Arms log: 1 s casts, 10 s apart
        end
    )

    it("leaves the swing timer alone on a Slam (no handler: Improved Slam's 2/2 tooltip, the wowsims build)", function()
        assert.is_nil(w.abilities.slam.handler)
    end)

    it("gates Spearing Strike on its talent, and Charge on Defensive Stance with Vanguard", function()
        local e = lw.env(w)
        assert.are.equal("spearing_strike", w.abilities.spearing_strike.talent)
        e.buff = setmetatable({ defensive_stance = { up = true } }, getmetatable(e.buff))
        assert.are.equal("battle_stance", lw.run(w.abilities.charge.form, e))
        e.talent = rank(1)
        assert.are.equal("defensive_stance", lw.run(w.abilities.charge.form, e))
    end)

    it("gates Charge on being out of combat and outside melee range, not LibRangeCheck", function()
        local e = lw.env(w)
        e.target.minR = 100 -- what LibRangeCheck leaves on Forever: nothing resolved
        e.action = { rend = { in_range = false } }
        assert.is_true(lw.run(w.abilities.charge.usable, e))
        e.combat = 5
        local ok, why = lw.run(w.abilities.charge.usable, e)
        assert.is_false(ok)
        assert.are.equal("cannot be in combat; target must be outside melee range", why)
        e.combat, e.action.rend.in_range = 0, true
        assert.is_false(lw.run(w.abilities.charge.usable, e))
    end)

    it("gates Intercept on the client's spell range, not LibRangeCheck", function()
        local e = lw.env(w)
        e.target.minR = 100 -- what LibRangeCheck leaves on Forever: nothing resolved
        e.action = { intercept = { in_range = true } }
        assert.is_true(lw.run(w.abilities.intercept.usable, e))
        e.action.intercept.in_range = false
        local ok, why = lw.run(w.abilities.intercept.usable, e)
        assert.is_false(ok)
        assert.are.equal("target must be within Intercept's range", why)
        e = lw.env(w)
        lw.run(w.abilities.intercept.now, e)
        assert.are.same({ "intercept_stun" }, e.applied)
    end)

    it(
        "declares the now-state of Charge, Bloodrage, Berserker Rage, the debuffs and the stances (spec §12a)",
        function()
            for _, k in ipairs({
                "charge",
                "bloodrage",
                "berserker_rage",
                "rend",
                "sunder_armor",
                "thunder_clap",
                "hamstring",
                "demoralizing_shout",
                "piercing_howl",
                "battle_stance",
                "defensive_stance",
                "berserker_stance",
                "battle_shout",
                "challenging_shout",
                "concussion_blow",
                "death_wish",
                "disarm",
                "intimidating_shout",
                "last_stand",
                "mocking_blow",
                "mortal_strike",
                "overpower",
                "recklessness",
                "retaliation",
                "shield_bash",
                "shield_block",
                "shield_wall",
                "sweeping_strikes",
                "taunt",
            }) do
                assert.is_function(w.abilities[k].now, k)
            end
            local e = lw.env(w)
            w.game.known[100], w.game.known[6178] = true, true -- Charge rank 2
            lw.run(w.abilities.charge.now, e)
            assert.are.same({ 12 }, e.gained)
            assert.are.same({ "charge_stun" }, e.applied)
            e = lw.env(w)
            e.rage.current = 60
            w.game.known[1310185] = true -- Tactical Mastery: 10 kept
            lw.run(w.abilities.battle_stance.now, e)
            assert.are.same({ 50 }, e.spent)
            assert.are.same({ "battle_stance" }, e.applied)
            assert.are.same({ "defensive_stance", "berserker_stance" }, e.removed)
            assert.are.same({ { "rage", 10 } }, e.capped) -- the swap's clamp to the keep, per stance below
            for _, stance in ipairs({ "berserker_stance", "defensive_stance" }) do
                e = lw.env(w)
                e.rage.current = 60
                lw.run(w.abilities[stance].now, e)
                assert.are.same({ { "rage", 10 } }, e.capped, stance)
            end
        end
    )

    -- wowsims sim/warrior/bloodrage.go:18,30 (10 at once x Improved Bloodrage's multiplier; its 10 s of ticks are the
    -- resource's bloodrage entry) and berserker_rage.go:16,40-42 (10 a rank of Improved Berserker Rage, none without)
    -- hotfix 115073 (build 71427; wowsims 9043860dad, EV-0305 4a86c5b6f4): Spearing Strike costs nothing and grants the 15
    -- rage of its energize at the cast, before the outcome, so an avoided strike keeps it (no refund to give)
    it("gains Spearing Strike's 15 rage at the press, nothing spent or given back", function()
        local a = w.abilities.spearing_strike
        for _, f in ipairs({ a.now, a.handler }) do
            local e = lw.env(w)
            lw.run(f, e)
            assert.are.same({ 15 }, e.gained)
        end
        assert.is_nil(a.spend)
        assert.is_nil(a.refundOnAvoid)
    end)

    it("gains Bloodrage's rage and Berserker Rage's talented rage at the press", function()
        local e = lw.env(w)
        e.talent.improved_bloodrage = { rank = 2, enabled = true }
        lw.run(w.abilities.bloodrage.now, e)
        assert.are.same({ 15 }, e.gained) -- the Arms log's "Gained 15.000 rage from {SpellID: 2687}" at 2/2
        e = lw.env(w)
        lw.run(w.abilities.berserker_rage.now, e)
        assert.are.same({}, e.gained)
        e = lw.env(w)
        e.talent.improved_berserker_rage = { rank = 2, enabled = true }
        lw.run(w.abilities.berserker_rage.now, e)
        assert.are.same({ 10 }, e.gained) -- wowsims spell data curve {50, 100} tenths: 5 / 10 rage a rank (pin e5a9cd2a2d)
        e = lw.env(w)
        e.talent.improved_berserker_rage = { rank = 1, enabled = true }
        lw.run(w.abilities.berserker_rage.handler, e)
        assert.are.same({ 5 }, e.gained)
    end)

    -- wowsims 09ff1b358c (7780b14f, EV-0256): no Sunder Armor stack lands while Expose Armor is on the target; the cast
    -- still costs its rage (spend unchanged)
    it("adds no Sunder Armor stack under Expose Armor, in the now-state and the handler", function()
        for _, field in ipairs({ "now", "handler" }) do
            local e = lw.env(w)
            lw.run(w.abilities.sunder_armor[field], e)
            assert.are.same({ "sunder_armor" }, e.applied, field)
            e = lw.env(w)
            e.debuff = setmetatable({ expose_armor = { up = true, remains = 20, stack = 1 } }, { __index = e.buff })
            lw.run(w.abilities.sunder_armor[field], e)
            assert.are.same({}, e.applied, field)
            assert.are.equal(15, lw.run(w.abilities.sunder_armor.spend, e))
        end
    end)

    -- pin spell data curves: Improved Intercept {-5000, -10000}, Improved Shield Wall {-330000, -660000}, Improved Disarm
    -- {-7000, -13000, -20000} ms
    it("takes the cooldown cuts of Improved Intercept, Improved Shield Wall and Improved Disarm", function()
        local function cd(name, talent, rank)
            local e = lw.env(w)
            e.talent[talent] = { rank = rank, enabled = rank > 0 }
            return lw.run(w.abilities[name].cooldown, e)
        end
        assert.are.same({ 30, 25, 20 }, {
            cd("intercept", "improved_intercept", 0),
            cd("intercept", "improved_intercept", 1),
            cd("intercept", "improved_intercept", 2),
        })
        assert.are.same({ 900, 570, 240 }, {
            cd("shield_wall", "improved_shield_wall", 0),
            cd("shield_wall", "improved_shield_wall", 1),
            cd("shield_wall", "improved_shield_wall", 2),
        })
        assert.are.same({ 60, 53, 47, 40 }, {
            cd("disarm", "improved_disarm", 0),
            cd("disarm", "improved_disarm", 1),
            cd("disarm", "improved_disarm", 2),
            cd("disarm", "improved_disarm", 3),
        })
    end)

    -- wowsims talents_fury.go:360-391: the aura's four charges each pay 5 rage on a white hit, none at the cast
    it("pays Reckless Swings' rage per landed white swing (a charge each), none at the cast", function()
        local e = lw.env(w)
        lw.run(w.abilities.reckless_swings.now, e)
        assert.are.same({}, e.gained)
        e = lw.env(w)
        lw.run(w.abilities.reckless_swings.handler, e)
        assert.are.same({}, e.gained)
        assert.is_nil(w.resource[2].reckless_swings) -- no timed entry: the swings pay
        local r = w.reactions.reckless_swings
        assert.are.same({ "target", "land", nil }, { r.who, r.outcome, r.hand })
        e = lw.env(w)
        lw.run(r.now, e) -- aura down: nothing
        assert.are.same({}, e.gained)
        e = lw.env(w)
        e.buff.reckless_swings = { up = true, stack = 4 }
        lw.run(r.now, e)
        assert.are.same({ 5 }, e.gained)
        assert.are.same({ "reckless_swings" }, e.stackRemoved)
    end)

    -- wowsims talents_fury.go at ab0f00e4fc (EV-0148, EV-0138): a landed Heroic Strike or Cleave rolls Unbridled Wrath and
    -- spends one Reckless Swings charge (5 rage) a cast; its avoid takes both back and gives the charge back
    it(
        "pays a strike's Unbridled Wrath and one Reckless Swings charge at its cast, and takes both back on its avoid",
        function()
            for _, key in ipairs({ "heroic_strike", "cleave" }) do
                local a = w.abilities[key]
                local e = lw.env(w)
                local spreads, stacks = {}, {}
                function e.gain(n, _, spread)
                    table.insert(e.gained, n)
                    table.insert(spreads, spread or 0)
                end
                function e.addStack(k, d)
                    table.insert(stacks, { k, d })
                end
                e.weapon, e.now = { size = 1 }, 3
                lw.run(a.now, e) -- no talent, no charge: nothing
                assert.are.same({}, e.gained)
                e.talent = setmetatable({ unbridled_wrath = { rank = 5, enabled = true } }, getmetatable(e.talent))
                e.buff =
                    setmetatable({ reckless_swings = { up = true, stack = 4, expires = 10 } }, getmetatable(e.buff))
                lw.run(a.now, e)
                assert.is_true(math.abs(e.gained[1] - 0.595) < 1e-9, key .. " " .. tostring(e.gained[1]))
                assert.are.same(e.gained[1], spreads[1]) -- the floor gains none: no proc is seen
                assert.are.same({ 5 }, { e.gained[2] })
                assert.are.same({ "reckless_swings" }, e.stackRemoved)
                lw.run(a.onAvoid, e)
                assert.is_true(math.abs(e.spent[1] - 0.595) < 1e-9, key .. " " .. tostring(e.spent[1]))
                assert.are.same({ 5 }, { e.spent[2] })
                assert.are.same({ { "reckless_swings", 7 } }, stacks) -- back to the aura's own expiry
                e.spent = {}
                lw.run(a.onAvoid, e) -- a second avoid: nothing more
                assert.are.same({}, e.spent)
                e.weapon.size = 2 -- a two-hander's proc is 1 rage too (owner L1419, wowsims ab0f: 22/22 Arms procs at 1)
                e.gained = {}
                lw.run(a.now, e)
                assert.is_true(math.abs(e.gained[1] - 0.595) < 1e-9, key .. " " .. tostring(e.gained[1]))
                -- L2019 (1): below 5/5 the top still holds a whole proc (gain + spread >= 1; the floor's
                -- gain - spread is no loss: I.ResourceGainSpread never lowers lo), the estimate the mean
                for k = 1, 4 do
                    e.talent.unbridled_wrath.rank = k
                    e.gained, spreads = {}, {}
                    lw.run(a.now, e)
                    local tag = ("%s %d/5: %s +- %s"):format(key, k, tostring(e.gained[1]), tostring(spreads[1]))
                    assert.is_true(math.abs(e.gained[1] - 0.119 * k) < 1e-9, tag)
                    assert.is_true(e.gained[1] + spreads[1] >= 1 - 1e-9, tag)
                end
                e.talent.unbridled_wrath.rank = 5
            end
        end
    )

    it("spends the rest of the rage after Execute's cost in the belief, as the sim's handler and wowsims do", function()
        -- gaps.md "Execute floor": the belief kept lo above the truth after an Execute (Fury flicker, 2026-11-03)
        local e = lw.env(w)
        e.rage.current, e.rage.hi = 7, 9 -- what the belief holds after the cost came off
        assert.is_function(w.abilities.execute.now)
        lw.run(w.abilities.execute.now, e)
        assert.are.same({ 9 }, e.spent) -- the band's top: est, lo and hi all reach 0
    end)

    -- L138: the spans are belief windows (the class file's records; their engine behaviour: the headless block "the
    -- reactive spans as belief windows" below). Here: each evaluator's and reaction's answers by the client's reads.
    describe("the reactive windows' declarations (L138)", function()
        local BATTLE, BERSERKER = 2, 1 -- the stance bar's slots: the read goes by spell, not by slot

        before_each(function()
            w.game.known[7384], w.game.known[6572] = true, true
            w.game.formSpell[BATTLE], w.game.formSpell[BERSERKER] = 2457, 2458
        end)

        local function eval(name, e)
            return lw.run(w.windows[name].evaluator, e or lw.env(w))
        end

        it(
            "declares Overpower's 5 s, Revenge's 5 s and Victory Rush's 20 s, each closing on the flip and reopening",
            function()
                local got = {}
                for _, k in ipairs({ "overpower", "revenge", "victory_rush" }) do
                    local d = w.windows[k]
                    got[k] = { d.duration, d.close_on_false, d.reopen, d.reset_on_target_change or false }
                end
                assert.are.same({
                    overpower = { 5, true, true, true }, -- its dodge was on that target
                    revenge = { 5, true, true, false },
                    victory_rush = { 20, true, true, false },
                }, got)
            end
        )

        it("Overpower: the client's answer in Battle Stance, else the window held as it is", function()
            local function seen(form, usable, short, up)
                local e = lw.env(w)
                e.window = { overpower = { up = up } }
                w.game.form, w.game.usable[7384], w.game.noMana[7384] = form, usable, short
                return eval("overpower", e)
            end
            assert.is_true(seen(BATTLE, true, false, false))
            assert.is_false(seen(BATTLE, false, false, true)) -- the plain no in its stance closes it
            assert.is_true(seen(BATTLE, false, true, true)) -- short of rage: no answer, held
            assert.is_false(seen(BATTLE, false, true, false))
            assert.is_true(seen(BERSERKER, false, false, true)) -- out of the stance the client says no either way
            assert.is_false(seen(BERSERKER, true, false, false))
            assert.is_true(seen(0, false, false, true)) -- no stance at all
            w.game.known[7384] = nil
            assert.is_false(seen(BATTLE, true, false, true)) -- not known
        end)

        it(
            "Overpower: our dodged strike restarts the window, except on the client's plain no in Battle Stance",
            function()
                local dodge = w.reactions.overpower_dodge
                assert.are.same({ "target", "dodge" }, { dodge.who, dodge.outcome })
                local function react(form, usable, short)
                    local e = lw.env(w)
                    w.game.form, w.game.usable[7384], w.game.noMana[7384] = form, usable, short
                    lw.run(dodge.now, e)
                    return e.opened, e.closed
                end
                assert.are.same({ { "overpower" }, { "overpower" } }, { react(BERSERKER, false, false) })
                assert.are.same({ {}, {} }, { react(BATTLE, false, false) }) -- possibly another player's avoid
                assert.are.same({ { "overpower" }, { "overpower" } }, { react(BATTLE, false, true) })
                assert.are.same({ { "overpower" }, { "overpower" } }, { react(BATTLE, true, false) })
            end
        )

        it("Revenge: usable or short only of rage; a dodge, parry or block on us restarts it while usable", function()
            w.game.noMana[6572] = true
            assert.is_true(eval("revenge"))
            for _, o in ipairs({ "dodge", "parry", "block" }) do
                local r = w.reactions["revenge_" .. o]
                assert.are.same({ "player", o }, { r.who, r.outcome })
                local e = lw.env(w)
                lw.run(r.now, e)
                assert.are.same({ { "revenge" }, { "revenge" } }, { e.opened, e.closed }, o)
            end
            w.game.noMana[6572] = nil
            assert.is_false(eval("revenge"))
            local e = lw.env(w)
            lw.run(w.reactions.revenge_parry.now, e)
            assert.are.same({}, e.opened) -- not usable (another stance): nothing
        end)

        it("mirrors the windows into the priorities' auras at reset, with the belief's expiry", function()
            local e = lw.env(w)
            e.now, e.query_time = 10, 10
            e.window = {
                overpower = { up = true, remains = 3 },
                revenge = { up = true, remains = 4 },
                victory_rush = { up = true, remains = 16 },
            }
            lw.run(w.hooks.reset_precast, e)
            assert.are.same({ overpower_ready = 3, revenge_usable = 4, victorious = 16 }, e.durations)
            e = lw.env(w)
            e.now, e.query_time = 10, 10
            lw.run(w.hooks.reset_precast, e)
            assert.are.same({}, e.applied)
        end)

        it("gates Overpower on its window, not on the usability read, and spends the window by the cast", function()
            local e = lw.env(w)
            w.game.usable[7384] = true
            assert.is_false(lw.run(w.abilities.overpower.usable, e))
            e.buff = { overpower_ready = { up = true } }
            assert.is_true(lw.run(w.abilities.overpower.usable, e))
            lw.run(w.abilities.overpower.now, e)
            lw.run(w.abilities.overpower.handler, e)
            assert.are.same({ { "overpower" }, { "overpower_ready" } }, { e.closed, e.removed })
        end)

        -- Windfury Totem's party aura on the warrior (DB2 8515/10609/10612, effect 35 area aura party), not the
        -- Shaman's totem casts (8512/10613/10614).
        it("tracks Windfury as the party aura the totem grants, every rank", function()
            local a = w.auras.windfury
            assert.are.same({ 8515, { 10609, 10612 } }, { a.id, a.copy })
        end)

        -- Victorious (DB2 402975): 20 s from a kill that yields XP or honor (402974's PROC_FLAG_KILL). The client's
        -- usability flips at the kill (IsSpellUsable ignores the cooldown), so the flip is the window's evaluator.
        it("opens Victorious on the usability flip, and not without it", function()
            w.game.known[402927] = true
            assert.are.same({ 402975, 20 }, { w.auras.victorious.id, w.auras.victorious.duration })
            assert.is_false(lw.run(w.windows.victory_rush.evaluator, lw.env(w))) -- no kill (or no XP)
            w.game.usable[402927] = true
            assert.is_true(lw.run(w.windows.victory_rush.evaluator, lw.env(w)))
        end)

        it("gates Victory Rush on Victorious and removes it on the cast", function()
            local e = lw.env(w)
            w.game.known[402927], w.game.usable[402927] = true, true
            assert.is_false(lw.run(w.abilities.victory_rush.usable, e)) -- window closed before the cooldown ends
            e.buff = { victorious = { up = true } }
            assert.is_true(lw.run(w.abilities.victory_rush.usable, e))
            lw.run(w.abilities.victory_rush.handler, e)
            assert.are.same({ "victorious" }, e.removed)
        end)
    end)

    it("registers the aura copies, stack caps and Gore Drinker's buff the audit found missing", function()
        local function has(a, id)
            for _, c in ipairs(a.copy) do
                if c == id then
                    return true
                end
            end
        end
        assert.is_true(has(w.auras.deep_wound, 412609))
        assert.are.equal(12, w.auras.deep_wound.duration)
        assert.are.equal(3, w.auras.flurry.max_stack)
        assert.are.equal(30, w.auras.retaliation.max_stack)
        assert.are.same(
            { 1323969, 8, 3 },
            { w.auras.gore_drinker.id, w.auras.gore_drinker.duration, w.auras.gore_drinker.max_stack }
        )
    end)

    it("gives Revenge's window the Defensive State id 5302 and drops the unused Revenge Stun aura", function()
        assert.are.equal(5302, w.auras.revenge_usable.id)
        assert.are.equal(5, w.auras.revenge_usable.duration)
        assert.is_nil(w.auras.revenge_stun)
    end)

    it("applies Retaliation at 30 charges", function()
        local e = lw.env(w)
        lw.run(w.abilities.retaliation.now, e)
        assert.are.equal(30, e.stacks.retaliation)
    end)

    it("applies Gore Drinker at 3 stacks from its five abilities, only with the talent", function()
        for _, k in ipairs({ "berserker_rage", "bloodrage", "death_wish", "reckless_swings", "bloodthirst" }) do
            local e = lw.env(w)
            lw.run(w.abilities[k].handler, e)
            assert.is_nil(e.stacks.gore_drinker, k)
            e.talent = setmetatable({}, {
                __index = function()
                    return { rank = 1, enabled = true }
                end,
            })
            e.applied, e.stacks = {}, {}
            lw.run(w.abilities[k].handler, e)
            assert.are.equal(3, e.stacks.gore_drinker, k)
        end
    end)

    it("gates Thunder Clap, Execute and Spearing Strike on the stances Forever's tooltips name", function()
        local a = w.abilities
        assert.are.same({ nil, "berserker_stance" }, { a.thunder_clap.form, a.thunder_clap.nobuff })
        assert.are.same({ nil, "defensive_stance" }, { a.execute.form, a.execute.nobuff })
        assert.are.equal(0.2, a.execute.healthGate) -- VirtualState's target health (Families/TargetHealth.lua)
        assert.are.same({ "battle_stance", nil }, { a.spearing_strike.form, a.spearing_strike.nobuff })
    end)

    it("uses the corrected Classic IDs and Forever's Overpower window", function()
        assert.are.same({ 12328, 12292 }, { w.abilities.death_wish.id, w.abilities.sweeping_strikes.id })
        assert.are.same({ 12328, 12292 }, { w.auras.death_wish.id, w.auras.sweeping_strikes.id })
        assert.are.same({ 1282733, 5 }, { w.auras.overpower_ready.id, w.auras.overpower_ready.duration })
        assert.are.same({ 29131, 10 }, { w.auras.bloodrage.id, w.auras.bloodrage.duration })
    end)

    -- the buffs the owner's Cooldown Manager export links (tests/Forever/fixtures/cdm/warrior.lua)
    it("registers the CDM-linked auras: Bloodthrill, Disarm, Concussion Blow, Improved Shield Bash", function()
        assert.are.equal(1289681, w.auras.bloodthrill.id)
        assert.are.same({ 1324558 }, w.auras.disarm.copy)
        assert.are.same({ 1324556 }, w.auras.concussion_blow.copy)
        assert.are.same({ 1324551 }, w.auras.shield_bash_silenced.copy)
    end)

    -- A `shared = "target"` aura is read from the target's debuffs, anyone's (src/Hekili/Engine/Sim/State.lua's debuff
    -- lookup since central GAP AJ): Thunder Clap's slow, whoever cast it, and a rogue's Expose Armor (the 09ff1b358c
    -- Sunder Armor lines skip a target carrying it; no Sunder stack lands under it, 7780b14f).
    it("shares only Thunder Clap's and Expose Armor's debuffs, read from the target", function()
        for key, a in pairs(w.auras) do
            if key == "thunder_clap" or key == "expose_armor" then
                assert.are.equal("target", a.shared)
            else
                assert.is_true(a.shared == nil or a.shared == "player", key)
            end
        end
    end)

    it("registers every aura a handler, state function or stance gate names", function()
        local e = lw.env(w)
        for key, a in pairs(w.abilities) do
            lw.run(a.handler, e)
            for _, gate in pairs({ lw.run(a.form, e), lw.run(a.buff, e), a.nobuff }) do
                table.insert(e.applied, gate)
            end
        end
        for _, k in ipairs(e.applied) do
            assert.is_not_nil(w.auras[k], "unregistered aura " .. tostring(k))
        end
        for _, k in ipairs(e.removed) do
            assert.is_not_nil(w.auras[k], "unregistered aura " .. tostring(k))
        end
    end)

    it("gains rage per white swing from the unhasted weapon speed and the hand (Forever's measured rates)", function()
        local models = w.resource[2]
        local function near(want, got)
            assert.is_true(math.abs(got - want) < 1e-9, ("want %.4f, got %.4f"):format(want, got))
        end
        w.state.talent = setmetatable({
            unbridled_wrath = { rank = 5, enabled = true }, -- 0.119 x 5 = 0.595 rage a swing (one-hander; EV-0148)
            dual_wield_specialization = { rank = 3, enabled = true }, -- +30% off-hand rage
        }, getmetatable(rank(0)))
        w.state.main_hand.size = 1
        w.game.base = { 2.2, 2.5 }
        w.state.mainhand_speed, w.state.offhand_speed, w.state.haste = 2.2, 2.5, 1
        near(3.46 * 2.2 + 0.595, lw.run(models.mainhand.value, w.state)) -- 7.612 + 0.595 = 8.207
        near(1.73 * 2.5 * 1.3 + 0.595, lw.run(models.offhand.value, w.state)) -- 5.6225 + 0.595 = 6.2175
        -- haste shortens the swing but not its rage: the hasted speeds do not enter
        w.state.mainhand_speed, w.state.offhand_speed, w.state.haste = 1.76, 2.0, 1.25
        near(3.46 * 2.2 + 0.595, lw.run(models.mainhand.value, w.state))
        near(1.73 * 2.5 * 1.3 + 0.595, lw.run(models.offhand.value, w.state))
        w.state.main_hand.size = 2 -- a two-hander: 4.5 x speed, Unbridled Wrath 1 rage a proc (owner L1419)
        w.game.base = { 3.3, 0 }
        near(4.5 * 3.3 + 0.595, lw.run(models.mainhand.value, w.state)) -- 14.85 + 0.595 = 15.445
        near(4.5 * 3.3, lw.run(models.mainhand.crit, w.state)) -- a white crit doubles the swing's rage, two-hander too (W1)
        w.state.main_hand.size, w.game.base = 1, { 2.2, 2.5 }
        near(3.46 * 2.2, lw.run(models.mainhand.crit, w.state))
        -- an off-hand crit doubles its whole rage, Dual Wield Specialization included (wowsims core/rage.go, W1)
        near(1.73 * 2.5 * 1.3, lw.run(models.offhand.crit, w.state))
        w.state.talent.dual_wield_specialization.rank = 0
        near(1.73 * 2.5, lw.run(models.offhand.crit, w.state))
        -- Unbridled Wrath is a roll the belief cannot see: each hand's `width` is its expected rage, so the floor of a
        -- swing counts no proc (L1456 i, no optimistic proc modelling)
        near(0.595, lw.run(models.mainhand.width, w.state))
        near(0.595, lw.run(models.offhand.width, w.state))
        w.state.talent.unbridled_wrath.rank = 0
        near(0, lw.run(models.mainhand.width, w.state))
        near(0, lw.run(models.offhand.width, w.state))
        assert.are.same({ "offhand", "offhand_speed" }, { models.offhand.swing, models.offhand.interval })
    end)

    -- L2019 (1), L1982 (floor none, estimate the mean, top a whole proc) at every rank: below 5/5 the expected rage
    -- (0.119 a rank) is under half a proc, so a width of the mean alone left the top under the proc's 1 rage
    it(
        "lets a swing's top hold a whole Unbridled Wrath proc at every rank, its floor none, its estimate the mean",
        function()
            local models = w.resource[2]
            w.state.talent = setmetatable({
                unbridled_wrath = { rank = 0, enabled = true },
                dual_wield_specialization = { rank = 0, enabled = true },
            }, getmetatable(rank(0)))
            w.state.main_hand.size = 1
            w.game.base = { 2.2, 2.5 }
            w.state.mainhand_speed, w.state.offhand_speed, w.state.haste = 2.2, 2.5, 1
            for k = 1, 5 do
                w.state.talent.unbridled_wrath.rank = k
                local p = 0.119 * k
                for hand, base in pairs({ mainhand = 3.46 * 2.2, offhand = 1.73 * 2.5 }) do
                    local v, wd = lw.run(models[hand].value, w.state), lw.run(models[hand].width, w.state)
                    local tag = ("%s %d/5: value %.4f width %.4f"):format(hand, k, v, wd)
                    assert.is_true(math.abs(v - (base + p)) < 1e-9, tag) -- the estimate: the mean
                    assert.is_true(v + wd >= base + 1 - 1e-9, tag) -- the top: a whole proc
                    assert.is_true(v - wd <= base + 1e-9, tag) -- the floor: no proc
                end
            end
        end
    )

    describe("rage from damage taken (the main-hand entry's `taken`, Protection design §1.3)", function()
        local taken, e

        -- The belief's `now` context as `taken` sees it: these auras up, these talent ranks, the stat cache.
        local function ctx(auras, ranks)
            e = {
                stat = w.state.stat,
                equipped = w.state.equipped,
                buff = setmetatable({}, {
                    __index = function(_, k)
                        return { up = auras[k] == true }
                    end,
                }),
                talent = setmetatable({}, {
                    __index = function(_, k)
                        return { rank = ranks[k] or 0 }
                    end,
                }),
            }
        end

        local function run(kind, amount, level)
            e.level = w.state.level
            return lw.run(taken, e, kind, amount, level)
        end

        before_each(function()
            taken = w.resource[2].mainhand.taken
            w.game.stat.UnitArmor = { 593, 593 } -- base, effective: the second is the armor
            w.game.healthMax = 203
            ctx({}, {})
        end)

        -- wowsims's rage per pre-mitigation point (sim/core/rage.go:91-103): 2.5 x (1 - A) / c at the attacker's level
        local function perPoint(a, c)
            return 2.5 * (1 - a) / c
        end
        local function near(want, got)
            assert.is_true(math.abs(got - want) < 1e-9, ("want %.6f, got %.6f"):format(want, got))
        end

        it("gives wowsims's rage: the pre-armor hit x 2.5 x (1 - A) / c, by the attacker's level only", function()
            local g, wd = run("WOUND", 1000, 63) -- 1000 / (1 - 593 / 6348) before armor; A(63) 0.40, c(63) 243.64
            near(1000 / (1 - 593 / 6348) * perPoint(0.4, 243.6386735874), g) -- 6.791
            near(0.15 * g, wd)
            w.game.healthMax = 5000 -- our health plays no part
            near(g, (run("WOUND", 1000, 63)))
            w.game.stat.UnitArmor = { 0, 0 }
            -- A by wowsims's rows at e4ef929e54 (rage.go:34-46): 38 0.218, 42 0.239, 44 0.31, 46 0.36, 47 0.377,
            -- 50 0.38, 55 0.381, 59 0.38, 63 0.40
            near(1000 * perPoint(0.38 + 0.02 / 4, 230.60000004), (run("WOUND", 1000, 60))) -- A between 59 and 63
            near(1000 * perPoint(0.377 + 0.003 / 3, 180.0852468984), (run("WOUND", 1000, 48))) -- 47 0.377, 50 0.38
            near(1000 * perPoint(0.218 + 0.021 / 2, 147.86647018), (run("WOUND", 1000, 40))) -- 38 0.218, 42 0.239
            near(1000 * perPoint(0.218, 37.43235079), (run("WOUND", 1000, 10))) -- 0.218 up to 38
            near(1000 * perPoint(0.4, 274.70000005), (run("WOUND", 1000, 70))) -- 0.40 from 63
        end)

        it("takes our own level for an attacker's unreadable one (the source's 0)", function()
            w.state.level = 60
            near(run("WOUND", 1000, 60), (run("WOUND", 1000, 0)))
        end)

        it("rebuilds the pre-armor hit with Inspiration's 25% more armor while it is up", function()
            local open = run("WOUND", 1000, 63)
            ctx({ inspiration = true }, {})
            near(open * (1 - 593 / 6348) / (1 - 741.25 / 6496.25), (run("WOUND", 1000, 63)))
        end)

        it("doubles it under Berserker Rage (wowsims's damage-taken rage multiplier)", function()
            local open = run("WOUND", 1000, 63)
            ctx({ berserker_rage = true }, {})
            near(2 * open, (run("WOUND", 1000, 63)))
        end)

        it("adds the cached block value to a partial block, and gives a full block no rage", function()
            w.game.stat.UnitArmor = { 0, 0 }
            w.game.healthMax = 100
            w.game.stat.GetShieldBlock = { 20 }
            local k = perPoint(0.218, 20.621051355) -- a level-5 attacker's
            local g, wd = run("BLOCKED", 10, 5) -- 10 + 20 unblocked
            near(30 * k, g)
            near(0.15 * g, wd)
            -- a hit blocked in full gives none (wowsims rage.go:112-115; 6 of 6 in its in-game logs)
            assert.are.same({ 0, 0 }, { run("BLOCK", 0, 5) })
        end)

        it("takes the rage from the hit after Defensive Stance's and Shield Wall's reduction (W2, wowsims)", function()
            local open = run("WOUND", 50, 20)
            ctx({ defensive_stance = true }, {})
            assert.is_true(math.abs(run("WOUND", 50, 20) - open) < 1e-9)
            ctx({ defensive_stance = true, shield_wall = true }, {})
            assert.is_true(math.abs(run("WOUND", 50, 20) - open) < 1e-9)
        end)

        it("adds Shield Specialization's 20% a rank of 5 rage on a block, partial or full", function()
            w.game.stat.GetShieldBlock = { 0 }
            ctx({}, { shield_specialization = 1 })
            assert.are.same({ 1, 4 }, { run("BLOCK", 0, 20) }) -- p = 0.2: 1 expected, half-width max(p, 1 - p) x 5
            ctx({}, { shield_specialization = 5 })
            assert.are.same({ 5, 0 }, { run("BLOCK", 0, 20) }) -- p = 1: a certain proc has no width
            assert.are.same({ 0, 0 }, { run("DODGE", 0, 20) })
            w.game.stat.UnitArmor = { 0, 0 }
            ctx({}, { shield_specialization = 1 })
            local hit = 30 * perPoint(0.218, 72.4215672) -- a level-20 attacker's
            local g, wd = run("BLOCKED", 30, 20) -- a partial block: the hit's, plus the proc
            near(hit + 1, g)
            near(0.15 * hit + 4, wd)
        end)

        it("allocates nothing over every kind", function()
            w.game.stat.GetShieldBlock = { 20 }
            w.state.equipped.shield = true
            e = { -- plain tables: the belief's proxies are preallocated, so only `taken` itself is measured
                stat = w.state.stat,
                equipped = w.state.equipped,
                level = 60,
                buff = {
                    defensive_stance = { up = true },
                    shield_wall = { up = false },
                    berserker_rage = { up = true },
                    inspiration = { up = true },
                },
                talent = { shield_specialization = { rank = 1 }, master_of_defense = { rank = 1 } },
            }
            local f = setfenv(taken, e)
            local KINDS = { "WOUND", "BLOCKED", "BLOCK", "DODGE", "PARRY", "MISS" }
            assert.are.equal(
                0,
                alloc.bytes(function(i)
                    f(KINDS[i % 6 + 1], 40, 20)
                end, 100)
            )
        end)

        it("adds Master of Defense's 50% a rank of 5 rage on a dodge or parry, only with a shield", function()
            ctx({}, { master_of_defense = 1 })
            assert.are.same({ 0, 0 }, { run("DODGE", 0, 20) }) -- no shield
            w.state.equipped.shield = true
            assert.are.same({ 2.5, 2.5 }, { run("DODGE", 0, 20) })
            ctx({}, { master_of_defense = 2 })
            assert.are.same({ 5, 0 }, { run("PARRY", 0, 20) }) -- p = 1: certain
            assert.are.same({ 0, 0 }, { run("MISS", 0, 20) })
        end)
    end)

    it("blocks twice per Shield Block: aura stacks spent by blocks, not ability charges", function()
        local aura, ability = w.auras.shield_block, w.abilities.shield_block
        assert.are.same({ 2, { BLOCK = true, BLOCKED = true } }, { aura.max_stack, aura.consumedBy })
        assert.is_nil(ability.charges)
        local env = lw.env(w)
        lw.run(ability.handler, env)
        lw.run(ability.now, env)
        assert.are.same({ { "shield_block", "shield_block" }, 2 }, { env.applied, env.stacks.shield_block })
    end)

    it("takes the believed swing speed before a plain base speed is read", function()
        local models = w.resource[2]
        w.state.talent = rank(0)
        w.state.main_hand.size = 1
        w.game.base = { 0, 0 }
        w.state.mainhand_speed, w.state.offhand_speed = 2.6, 0
        assert.are.same(
            { 3.46 * 2.6, 0 },
            { lw.run(models.mainhand.value, w.state), lw.run(models.offhand.value, w.state) }
        )
    end)

    it("gains Anger Management's 1.5 rage every 5 s in combat through a combat-gated periodic entry", function()
        local am = w.resource[2].anger_management
        assert.are.same({ "anger_management", 5, 1.5 }, { am.talent, am.interval, am.value })
        assert.is_nil(am.aura)
        w.state.combat, w.state.query_time = 100, 107.5
        assert.are.same({ 105, false }, { am.last(), am.stop() })
        w.state.combat = 0
        assert.is_true(am.stop())
    end)

    it("loses rage out of combat at the tooltip's 1.25/s, 30% less with Anger Management", function()
        local decay = setfenv(w.resource[4].decay, w.state)
        w.state.talent = { anger_management = { rank = 0 } }
        assert.are.equal(1.25, decay())
        w.state.talent.anger_management.rank = 1
        assert.is_true(math.abs(0.875 - decay()) < 1e-9) -- 1.25 x (1 - 0.3 x 1) = 1.25 x 0.7 = 0.875
        assert.are.equal(1, w.resource[4].decayInterval()) -- stepped: lost at the start of each 1 s window
    end)

    it(
        "gives back 80% of an avoided ability's rage where wowsims does, per ability (not Cleave, Whirlwind or Execute)",
        function()
            -- Execute: an avoid costs the base rage, none of it back (wowsims execute.go at e4ef929e54, 7025f28b98:
            -- 36 avoided Executes in in-game logs)
            assert.are.equal(0.8, w.resource[4].refundOnAvoid)
            local yes = {}
            for key, a in pairs(w.abilities) do
                if a.refundOnAvoid then
                    yes[#yes + 1] = key
                end
            end
            table.sort(yes)
            assert.are.same({
                "bloodthirst",
                "concussion_blow",
                "disarm",
                "hamstring",
                "heroic_strike",
                "mocking_blow",
                "mortal_strike",
                "overpower",
                "pummel",
                "rend",
                "revenge",
                "shield_bash",
                "shield_slam",
                "slam",
                "sunder_armor",
            }, yes)
        end
    )

    it("gives back an avoided Execute's extra rage, the base cost kept (refundNowOnAvoid on Execute only)", function()
        -- wowsims execute.go at e4ef929e54 (7025f28b98): an avoid costs the base rage and keeps the extra, which
        -- the belief's `now` took (L1237)
        local yes = {}
        for key, a in pairs(w.abilities) do
            if a.refundNowOnAvoid then
                yes[#yes + 1] = key
            end
        end
        assert.are.same({ "execute" }, yes)
        assert.is_nil(w.abilities.execute.refundOnAvoid)
    end)

    it("declares no rage maximum of its own: a Gnome's 105 is the race pack's Expansive Mind", function()
        assert.is_nil(w.resource[4].max) -- 100 by default; the Gnome's race pack adds Expansive Mind
    end)

    it("gains Bloodrage's rage over time through an aura-gated regen entry", function()
        local models = w.resource[2]
        assert.are.equal(1, w.resource[1])
        assert.are.same({ "bloodrage", 1, 1, true }, {
            models.bloodrage.aura,
            models.bloodrage.interval,
            lw.run(models.bloodrage.value, lw.env(w)),
            models.bloodrage.pausesDecay,
        })
        -- Improved Bloodrage's +25% a rank on the ticks too (wowsims bloodrage.go:21-23)
        local e = lw.env(w)
        e.talent.improved_bloodrage = { rank = 2, enabled = true }
        assert.are.equal(1.5, lw.run(models.bloodrage.value, e))
        w.state.buff = { bloodrage = { applied = 10 } }
        w.state.query_time = 13.4
        assert.are.equal(13, models.bloodrage.last())
        assert.are.equal("mainhand", models.mainhand.swing)
    end)

    it("registers the 53 talent nodes with their definition spells and max ranks, and no rank aliases", function()
        local n, registered = 0, 0
        for key, t in pairs(TALENTS) do
            n = n + 1
            assert.are.same({ t[1], t[2] }, { w.talents[key][2], w.talents[key][3] }, key)
        end
        for _ in pairs(w.talents) do
            registered = registered + 1
        end
        assert.are.same({ 53, 53 }, { n, registered })
        -- Tactical Mastery, a passive: declared, and the Schema tells the belief to watch it (Engine/Schema/Spec.lua)
        assert.are.same({ id = 1310185, passive = true }, w.passives.tactical_mastery)
    end)

    it("places every registered talent in a tree, 17 Arms, 18 Fury and 18 Protection", function()
        -- Forever's trees (trees/warrior.json): Improved Slam sits in Arms and Improved Thunder Clap in Protection, where
        -- the pane groups them (the DB2's tabs had them in Fury and Arms)
        local n = { 0, 0, 0 }
        for key, t in pairs(require("Forever.helpers.load_warrior").load().talents) do
            assert.is_true(t[1] >= 1 and t[1] <= 3, key)
            n[t[1]] = n[t[1]] + 1
        end
        assert.are.same({ 17, 18, 18 }, n)
    end)

    it("reads a queued strike and Revenge's window at reset, leaving the stance to the Forms source", function()
        local e = lw.env(w)
        w.game.form, w.game.formSpell[2] = 2, 71
        w.game.known[78], w.game.current[78] = true, true
        e.now, e.query_time = 10, 10
        e.window = setmetatable({ revenge = { up = true, remains = 5 } }, getmetatable(e.window)) -- the belief's (L138)
        local forecast = {}
        function e.forecastResources(r) -- the reset forecast ran before the hook: the queued strike's swing (L2199)
            forecast[#forecast + 1] = r
        end
        lw.run(w.hooks.reset_precast, e)
        assert.are.same({ "heroic_strike", "revenge_usable" }, e.applied)
        assert.are.same({}, e.removed)
        assert.are.same({ "rage" }, forecast)
    end)

    -- Weaponmaster (1290261, wowsims talents_arms.go:276-383): one aura a branch, up while the talent is known and
    -- either hand holds the branch's weapon kind. Id-less (the three share the talent's spell id).
    it("shows the Weaponmaster branch auras by the held weapon kind", function()
        for _, k in ipairs({ "weaponmaster_axe_polearm", "weaponmaster_mace_staff", "weaponmaster_sword" }) do
            assert.is_not_nil(w.auras[k], k)
            assert.is_nil(w.auras[k].id, k)
        end
        local function applied(rank, main, off)
            local e = lw.env(w)
            e.talent = setmetatable({ weaponmaster = { rank = rank, enabled = rank > 0 } }, getmetatable(e.talent))
            e.main_hand, e.off_hand = main, off
            lw.run(w.hooks.reset_precast, e)
            table.sort(e.applied)
            return e.applied
        end
        assert.are.same({}, applied(0, { sword = true }, {}))
        assert.are.same({ "weaponmaster_sword" }, applied(5, { sword = true }, {}))
        assert.are.same({ "weaponmaster_axe_polearm" }, applied(1, { polearm = true }, {}))
        assert.are.same({ "weaponmaster_mace_staff" }, applied(5, { staff = true }, {}))
        assert.are.same(
            { "weaponmaster_axe_polearm", "weaponmaster_mace_staff" },
            applied(5, { axe = true }, { mace = true })
        )
        assert.are.same({}, applied(5, { dagger = true }, { fist = true }))
    end)

    -- L2019 (8): a swap that keeps nothing empties the pool, so the belief's top reaches 0 with it (the emptied test,
    -- Now.lua: a swing before it was in that pool); spending the estimate left a wide top above 0
    it("takes the whole believed pool, its top too, on a stance swap that keeps nothing", function()
        for _, k in ipairs({ "battle_stance", "defensive_stance", "berserker_stance" }) do
            local e = lw.env(w)
            e.rage.current, e.rage.hi = 7, 9
            w.game.known[1310185] = nil -- below level 14: no Tactical Mastery
            lw.run(w.abilities[k].now, e)
            assert.are.same({ 9 }, e.spent, k)
            e = lw.env(w)
            e.rage.current, e.rage.hi = 30, 40
            w.game.known[1310185] = true -- 10 kept: the estimate's rest, as before
            lw.run(w.abilities[k].now, e)
            assert.are.same({ 20 }, e.spent, k)
        end
        w.game.known[1310185] = nil
    end)

    it("keeps Tactical Mastery's rage on a stance swap", function()
        local e = lw.env(w)
        w.game.known[1310185] = true
        e.talent = rank(3)
        e.swap_stance("berserker_stance")
        assert.are.same({ 25 }, e.spent) -- 50 rage, 10 + 3 x 5 kept (wowsims/forever's curve {5, 10, 15}; its logs keep 25)
        assert.are.same({ "berserker_stance" }, e.applied)
        e.rage.current = 50
        assert.are.equal(25, lw.run(w.exprs.stance_rage_kept, e)) -- the same rule, for a priority to read: 25 of 50
        e.rage.current = 8
        assert.are.equal(8, lw.run(w.exprs.stance_rage_kept, e)) -- under the cap, all of it
        e.rage.current = 50
        w.game.known[1310185] = nil
        e.talent = rank(0)
        assert.are.equal(0, lw.run(w.exprs.stance_rage_kept, e)) -- below level 14: a swap keeps nothing
    end)

    it("silences with Shield Bash from rank 1 of Improved Shield Bash", function()
        local e = lw.env(w)
        lw.run(w.abilities.shield_bash.handler, e)
        assert.are.same({}, e.applied)
        e.talent = rank(1)
        lw.run(w.abilities.shield_bash.handler, e)
        assert.are.same({ "shield_bash_silenced" }, e.applied) -- DB2 12311: 100% at rank 1
    end)

    it("recommends Execute only inside the client's usability window, at the known rank", function()
        local e = lw.env(w)
        w.game.known[5308], w.game.known[20658] = true, true
        assert.is_false(lw.run(w.abilities.execute.usable, e))
        w.game.usable[20658] = true
        assert.is_true(lw.run(w.abilities.execute.usable, e))
    end)

    it("registers the four priorities exactly as tools/make_pack.lua prints them", function()
        local printed = {}
        local pipe = assert(io.popen(LUA .. " tools/make_pack.lua"))
        for line in pipe:lines() do
            printed[#printed + 1] = { line:match("^(%d+) (.+)$") }
        end
        pipe:close()
        assert.are.equal(4, #w.packs)
        local names =
            { "Protection (wowsims.com)", "Fury (wowsims.com)", "Arms (wowsims.com)", "Fury 2H (wowsims.com)" }
        for i, name in ipairs(names) do
            assert.are.same({ name, tonumber(printed[i][1]), printed[i][2] }, w.packs[i])
        end
        assert.is_nil(w.options) -- each spec's package is NewClass's
        assert.are.equal("WARRIOR", w.class)
        local keys = {}
        for i, s in ipairs(w.def.specs) do
            keys[i] = s.key .. "=" .. tostring(s.package) .. "@" .. s.tree
        end
        assert.are.same({
            "arms=Arms (wowsims.com)@1",
            "fury=Fury (wowsims.com)@2",
            "protection=Protection (wowsims.com)@3",
        }, keys)
    end)

    it("makes each spec's wowsims.com pack its default and retires the hand-built lists", function()
        local package = {}
        for _, s in ipairs(w.def.specs) do
            package[s.key] = s.package
        end
        assert.are.same({
            arms = "Arms (wowsims.com)",
            fury = "Fury (wowsims.com)",
            protection = "Protection (wowsims.com)",
        }, package)
        assert.are.same({ "Arms", "Fury", "Protection" }, w.retired)
    end)

    it("carries the focus tiers the user ruled on (2026-10-21, 2026-10-22) on the lines that cast them", function()
        local focus = {}
        for _, p in ipairs(assert(loadfile("tools/make_pack.lua"))("lists", "warrior")) do
            for _, list in pairs(p.lists) do
                for _, e in ipairs(pe.flat(list)) do
                    if e.focus then
                        local k = p.name .. " " .. e.action
                        focus[k] = focus[k] or {}
                        table.insert(focus[k], tonumber(e.focus))
                    end
                end
            end
        end
        assert.are.same({
            ["Arms (wowsims.com) rend"] = { 2, 2 }, -- re-pin e2842f0a78: the stance-dance swap's line and the plain one
            ["Arms (wowsims.com) overpower"] = { 1, 1 },
            ["Arms (wowsims.com) heroic_strike"] = { 2, 2 },
            ["Arms (wowsims.com) cleave"] = { 2 },
            ["Arms (wowsims.com) victory_rush"] = { 1 },
            ["Fury (wowsims.com) overpower"] = { 1, 1 }, -- re-pin: Overpower Weaving's swap line and the plain one
            ["Fury (wowsims.com) heroic_strike"] = { 2 }, -- re-pin: wowsims's two Heroic Strike entries are one
            ["Fury (wowsims.com) cleave"] = { 2 },
            ["Fury (wowsims.com) rend"] = { 2, 2 },
            -- WAR-120: the Spearing Strike swap (upstream's Fury talents at 4348258107) takes the recipe's Battle Stance tier
            ["Fury (wowsims.com) battle_stance"] = { 1, 1, 1 },
            ["Fury (wowsims.com) victory_rush"] = { 1 },
            ["Fury 2H (wowsims.com) overpower"] = { 1, 1 }, -- RP-WAR: Fury's recipe tiers on the two-hander list
            ["Fury 2H (wowsims.com) heroic_strike"] = { 2 },
            ["Fury 2H (wowsims.com) cleave"] = { 2 },
            ["Fury 2H (wowsims.com) rend"] = { 2, 2 },
            ["Fury 2H (wowsims.com) battle_stance"] = { 1, 1 },
            ["Fury 2H (wowsims.com) victory_rush"] = { 1 },
            ["Protection (wowsims.com) revenge"] = { 1 },
            ["Protection (wowsims.com) heroic_strike"] = { 2 },
            ["Protection (wowsims.com) cleave"] = { 2 },
            ["Protection (wowsims.com) victory_rush"] = { 1 },
        }, focus) -- the user's tiers (2026-10-21; Heroic Strike and Cleave always 2, Victory Rush 1: 2026-10-22): the main strikes (Mortal Strike, Slam, Execute, Bloodthirst, Whirlwind,
        -- Shield Slam) are rotational, untiered, and so is Protection's Sunder Armor
    end)

    -- the user's ruling (2026-10-21): Berserker Rage only for Improved Berserker Rage's rage, precombat and in combat
    it("gates every Arms and Fury Berserker Rage line on Improved Berserker Rage, once", function()
        local n = 0
        for _, p in ipairs(assert(loadfile("tools/make_pack.lua"))("lists", "warrior")) do
            if p.name ~= "Protection (wowsims.com)" then
                for list, entries in pairs(p.lists) do
                    for i, e in ipairs(pe.flat(entries)) do
                        if e.action == "berserker_rage" then
                            local _, times = (e.criteria or ""):gsub("talent%.improved_berserker_rage%.enabled", "")
                            assert.are.equal(1, times, p.name .. " " .. list .. " " .. i)
                            n = n + 1
                        end
                    end
                end
            end
        end
        assert.are.equal(5, n) -- Arms's precombat; Fury's and Fury 2H's precombat and combat
    end)

    -- the user's ruling (2026-10-21): no Battle Stance for an Overpower the swap's rage or the window cannot pay for
    it("guards Fury's Battle Stance swap on the rage it keeps and Overpower's window", function()
        local swap, rendSwap
        for _, p in ipairs(assert(loadfile("tools/make_pack.lua"))("lists", "warrior")) do
            if p.name == "Fury (wowsims.com)" then
                swap = p.lists.overpower_weaving[1]
                for _, e in ipairs(p.lists.default) do
                    if e.action == "battle_stance" then
                        rendSwap = e
                    end
                end
            end
        end
        assert.are.equal("battle_stance", swap.action)
        local guard = "&(!action.overpower.known|(stance_rage_kept>=action.overpower.cost"
            .. "&cooldown.overpower.remains<buff.overpower_ready.remains))"
        assert.are.equal(guard, swap.criteria:gsub("||", "|"):sub(-#guard)) -- stored as the importer stores a |
        -- L2301: the Rend weave's swap reads no Overpower window, only the rage it keeps for Rend
        local criteria = rendSwap.criteria:gsub("||", "|")
        local rend = "&(!action.rend.known|stance_rage_kept>=action.rend.cost)"
        assert.are.equal(rend, criteria:sub(-#rend))
        assert.is_nil(criteria:find("overpower", 1, true), criteria)
    end)

    it("keeps its priorities in src/Hekili_Warrior/APLs/, tools/make_pack.lua's default class", function()
        local def = dofile("src/Hekili_Warrior/APLs/packs.lua")
        assert.are.same({
            "WARRIOR",
            { "Protection (wowsims.com)", "Fury (wowsims.com)", "Arms (wowsims.com)", "Fury 2H (wowsims.com)" },
        }, { def.class, def.packs })
        local byName = assert(loadfile("tools/make_pack.lua"))("lists", "warrior")
        local byDefault = assert(loadfile("tools/make_pack.lua"))("lists")
        assert.are.same(byDefault, byName)
        assert.are.equal("Protection (wowsims.com)", byName[1].name)
    end)

    it("writes priorities that name only registered abilities, auras, talents, settings and lists", function()
        local packs = assert(loadfile("tools/make_pack.lua"))("lists")
        local set = require("Forever.helpers.engine").abilitySet("WARRIOR") -- the class's, the shared kit's, every race's
        local racial = set.racial
        local kinds = {
            buff = w.auras,
            debuff = w.auras,
            action = w.abilities,
            cooldown = w.abilities,
            talent = w.talents,
            settings = w.settings,
            threat = { situation = true, on_me = true, lost = true, loose = true }, -- Engine/Schema/Spec.lua's `threat` table
        }
        for _, p in ipairs(packs) do
            for list, entries in pairs(p.lists) do
                for i, e in ipairs(pe.flat(entries)) do
                    local where = p.name .. " " .. list .. " " .. i
                    if e.list_name then
                        assert.is_not_nil(p.lists[e.list_name], where .. ": no list " .. e.list_name)
                    else
                        -- use_items is Hekili's `all` (Hekili_Shared/Shared/Items.lua), as in druid_spec; healthstone
                        -- the shared kit's (Hekili_Shared/Shared/Consumables.lua)
                        assert.is_true(
                            w.abilities[e.action] ~= nil
                                or pe.LINE[e.action]
                                or e.action == "use_items"
                                or racial[e.action] ~= nil
                                or set.abilities[e.action] ~= nil,
                            where .. ": no ability " .. e.action
                        )
                    end
                    local c = e.criteria or ""
                    for kind, key in c:gmatch("(%a+)%.([%w_]+)") do
                        if kinds[kind] then
                            -- a racial's aura (multipleCdUsages's buff.<racial>.duration, R42): the race pack's
                            local racialAura = (kind == "buff" and racial[key]) and set.auras[key]
                            assert.is_not_nil(kinds[kind][key] or racialAura, where .. ": no " .. kind .. " " .. key)
                        end
                    end
                end
            end
        end
        for _, name in ipairs({ "execute_phase", "mainhand_remains", "offhand_remains", "stance_rage_kept" }) do
            assert.are.equal("function", type(w.exprs[name]), name)
        end
    end)

    it("times the next main-hand swing past the last known one, and 0 with no weapon speed", function()
        local e = lw.env(w)
        e.now, e.query_time, e.nextMH, e.mainhand_speed = 0, 5, 1, 3
        assert.are.equal(2, lw.run(w.exprs.mainhand_remains, e))
        e.mainhand_speed = 0
        assert.are.equal(0, lw.run(w.exprs.mainhand_remains, e))
    end)
    -- translator-5: Fury's Bloodrage line reads min(mainhand_remains,offhand_remains) (wowsims's MeleeAuto)
    it("times the next off-hand swing like the main hand's; with no off-hand weapon that hand never swings", function()
        local e = lw.env(w)
        e.now, e.query_time, e.nextOH, e.offhand_speed = 0, 5, 1, 3
        assert.are.equal(2, lw.run(w.exprs.offhand_remains, e))
        e.offhand_speed = 0 -- a two-hander: wowsims's NeverExpires, so min() reads the main hand
        assert.are.equal(3600, lw.run(w.exprs.offhand_remains, e))
    end)
    it("anchors the next swing at the evaluation out of combat, so its phase does not run with the clock", function()
        local e = lw.env(w)
        e.combat, e.nextMH, e.mainhand_speed = 0, 0, 3
        e.now, e.query_time = 100, 101.5
        assert.are.equal(1.5, lw.run(w.exprs.mainhand_remains, e))
        e.now, e.query_time = 200, 201.5 -- a later evaluation, the same offset: the same answer
        assert.are.equal(1.5, lw.run(w.exprs.mainhand_remains, e))
        e.query_time = 200
        assert.are.equal(0, lw.run(w.exprs.mainhand_remains, e))
    end)
    -- WAR-B (HUN-G's eca0d6a86 on Warrior): in combat before the fight's first swing row (nextMH/nextOH 0) a forecast
    -- ahead of now reads the swing clock the forecast's swings run on (swings.mainhand/offhand: the combat-start pseudo
    -- swings), not a phase from clock 0
    it("times a forecast before the fight's first swing row off the forecast's swing clock", function()
        local e = lw.env(w)
        e.combat, e.nextMH, e.nextOH, e.mainhand_speed, e.offhand_speed = 50, 0, 0, 3, 2
        e.swings = { mainhand = 50, offhand = 51 }
        e.now, e.query_time = 50.2, 50.4
        assert.is_true(math.abs(lw.run(w.exprs.mainhand_remains, e) - 2.6) < 1e-9, "main hand: 53 - 50.4")
        assert.is_true(math.abs(lw.run(w.exprs.offhand_remains, e) - 0.6) < 1e-9, "off hand: 51 - 50.4")
        e.query_time = 50.2 -- the reset's own read is unchanged: nothing due before the first row
        assert.are.equal(0, lw.run(w.exprs.mainhand_remains, e))
    end)
    it(
        "state.reset clears the pseudo-swing anchors before it rebuilds the resource forecasts (core edit E3)",
        function()
            local src = assert(io.open("src/Hekili/Engine/Sim/State.lua")):read("*a")
            local clear = src:find("state.swings.mh_pseudo = nil", 1, true)
            local loop = src:find("for k, power in pairs( class.resources ) do", 1, true)
            assert.is_truthy(clear and loop and clear < loop)
            assert.is_truthy(
                src:find("seed this pass's swing forecast (Forever E3)\n        state.swings.mh_pseudo = nil", 1, true)
            )
        end
    )
    it("both State.lua range reads ask the facade by ability id; it asks the client by the known rank (H10)", function()
        local src = assert(io.open("src/Hekili/Engine/Sim/State.lua")):read("*a")
        local _, n = src:gsub('C_Spell%.IsSpellInRange%( ability%.rangeSpell or ability%.id, "target" %) == false', "")
        assert.are.equal(2, n)
        assert.is_nil(src:find("KnownSpellID", 1, true))
        assert.is_nil(src:find("LSR", 1, true))
    end)
    it("the forecast's continuous rate excludes the aura-gated entries it ticks as events (core edit E7)", function()
        local src = assert(io.open("src/Hekili/Engine/Sim/State.lua")):read("*a")
        assert.is_truthy(src:find("-- Forever E7:[^\n]*\n        local regen = r%.regen or 0\n"))
        assert.is_nil(src:find("local regen = r.regen_combined", 1, true))
    end)
    it("a real pull with no swing seen anchors the first swing at the combat start (core edit E8)", function()
        local src = assert(io.open("src/Hekili/Engine/Sim/State.lua")):read("*a")
        local next_oh = src:find("state.nextOH = ", 1, true)
        local anchor = src:find(
            "-- Forever E8:[^\n]*\n        if state%.combat > 0 and state%.swings%.mh_actual == 0 then\n"
                .. "            state%.swings%.mh_pseudo = state%.combat\n"
        )
        assert.is_truthy(next_oh and anchor and next_oh < anchor)
        local block = src:sub(anchor, assert(src:find("\n        end\n", anchor, true)))
        assert.is_truthy(block:find("state.swings.oh_pseudo = state.combat + state.offhand_speed / 2", 1, true))
        assert.is_truthy(block:find("state:ForecastSwingbasedResources()", 1, true))
    end)
    it("the forecast horizon follows the forecast window, its loop guard scaled to it (core edit E9)", function()
        local src = assert(io.open("src/Hekili/Engine/Sim/State.lua")):read("*a")
        assert.is_truthy(
            src:find(
                "local timeout = state.ForecastWindow( state.forecastHorizon"
                    .. " or Hekili.Engine.settings.performance.forecastWindow or 15 )\n",
                1,
                true
            )
        )
        assert.is_truthy(src:find("local maxIter = ceil( 3 * timeout ) + 10", 1, true))
        assert.is_truthy(src:find("iter < maxIter ) do", 1, true))
        assert.is_nil(src:find("FORECAST_DURATION", 1, true))
        local core = assert(io.open("src/Hekili/Engine/Sim/Core.lua")):read("*a")
        assert.is_truthy(
            core:find(
                "-- Forever E9:[^\n]*\n%s+local defaultMax = state%.ForecastWindow%( isMain and %( Hekili%.Engine%.settings%.performance%.forecastWindow or 15 %)"
                    .. " or %( display%.forecastPeriod or 15 %) %)\n"
            )
        )
        -- dry-forecast (engine pass E3): one window rule, its stretch pack data (Kits.lua `fillWindow`)
        assert.is_nil(core:find("DEATHKNIGHT", 1, true))
        assert.is_nil(core:find("assassination", 1, true))
        assert.is_nil(src:find("assassination", 1, true)) -- time_to_max_combined: one rule for every spec
    end)
    it("the forecast window is a global Performance option, default 15 s (core edit E9)", function()
        local opts = assert(io.open("src/Hekili/Options/Options.lua")):read("*a")
        assert.is_truthy(opts:find("frameBudget = 0.7,\n%s+forecastWindow = 15,"))
        assert.is_truthy(opts:find('forecastHeader = {\n%s+type = "header",\n%s+name = L%["Forecast"%],'))
        assert.is_truthy(opts:find('forecastWindow = {\n%s+type = "range",\n%s+name = L%["Forecast window %(s%)"%],'))
        assert.is_truthy(opts:find("Hekili.DB.profile.performance.forecastWindow = v", 1, true))
        assert.is_truthy(opts:find('forecastWindowInfo = {\n%s+type = "description",'))
        assert.is_nil(w.settings.forecast_window)
    end)
end)

-- The wowsims lines (class-completion Task 5) on the headless engine, as fury_spec checks Fury's: each line's `if=` runs
-- through the real Scripts.lua against a booted Arms Warrior (helpers/warrior_world.lua) with the state pinned per case.

-- Execute's `refundNowOnAvoid` on the belief (L1237): its `now` spends all the rest of the rage; a DODGE with no usable
-- answer in between gives that back, the base cost kept (wowsims execute.go at e4ef929e54: an avoid costs the base only).
describe("the belief's rage after an avoided Execute", function()
    local headless = require("Game.harness.headless")
    local ww = require("Forever.helpers.warrior_world")
    local EXECUTE = 5308

    local function avoided(field)
        local c = ww.character()
        local H = headless.new({ character = c, pack = "Fury (wowsims.com)" })
        assert.are.same({}, H.loadErrors)
        local VS, I = H.ns.VirtualState, H.ns.VirtualStateInternal
        local a = I.ab.bySpell[EXECUTE]
        I.ab.refundNow[a] = field
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        local t = H.ctl.now + 1
        H.ctl.power[1] = 60 -- a plain read seeds the belief, then rage goes secret (as in combat)
        H.Fire("UNIT_POWER_FREQUENT", "player", "RAGE")
        assert.is_true(headless.cycle(H, t))
        H.ctl.power[1] = nil
        local R = VS.Power(1, t).est
        H.ctl.now = t + 0.1
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-X", EXECUTE)
        assert.is_true(headless.cycle(H, t + 0.15))
        assert.are.equal(0, VS.Power(1, t + 0.15).est) -- the `now` spent the rest
        H.ctl.now = t + 0.2
        H.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
        assert.is_true(headless.cycle(H, t + 0.25))
        VS.Drain(t + 0.3)
        return R, VS.Power(1, t + 0.3).est, I.CostOf(a)
    end

    it("is back to R less Execute's cost with the field on, and 0 with it off", function()
        local R, back, cost = avoided(true)
        assert.is_true(R > 0 and cost > 0 and R >= cost, tostring(R) .. " " .. tostring(cost))
        assert.are.equal(R - cost, back)
        local _, off = avoided(false)
        assert.are.equal(0, off)
    end)
end)

-- wowsims talents_fury.go at ab0f00e4fc (EV-0148, EV-0138): a Heroic Strike's swing pays its Unbridled Wrath and one
-- Reckless Swings charge once, whichever of its success and its swing the client sends first, and no white rage
describe(
    "the belief's rage at a Heroic Strike's swing (the Fury build: Unbridled Wrath 5/5, Reckless Swings)",
    function()
        local headless = require("Game.harness.headless")
        local gate = require("Forever.helpers.fury_gate")
        local HEROIC_STRIKE, RECKLESS_SWINGS = 25286, 1329555

        local function strike(successFirst, outcome)
            local C = gate.content(60)
            local H = headless.new({ character = C.character(), pack = C.PACK })
            assert.are.same({}, H.loadErrors)
            local VS, I = H.ns.VirtualState, H.ns.VirtualStateInternal
            H.ctl.inRange.target, H.ctl.level.target = true, 60
            H.Fire("PLAYER_TARGET_CHANGED")
            H.ctl.combat = true
            H.Fire("PLAYER_REGEN_DISABLED")
            local t = H.ctl.now + 1
            H.ctl.power[1] = 60 -- a plain read seeds the belief, then rage goes secret (as in combat)
            H.Fire("UNIT_POWER_FREQUENT", "player", "RAGE")
            assert.is_true(headless.cycle(H, t))
            H.ctl.power[1] = nil
            H.ctl.now = t + 0.1
            H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-R", RECKLESS_SWINGS)
            assert.is_true(headless.cycle(H, t + 0.15))
            local R = VS.Power(1, t + 0.15).est
            H.ctl.now = t + 0.5
            if successFirst then
                H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-H", HEROIC_STRIKE)
                H.Fire("PLAYER_SWING", 2.1, 0)
            else
                H.Fire("PLAYER_SWING", 2.1, 0)
                H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-H", HEROIC_STRIKE)
            end
            assert.is_true(headless.cycle(H, t + 0.55))
            if outcome then
                H.ctl.now = t + 0.6
                H.Fire("UNIT_COMBAT", "target", outcome, "", 0, 1)
                assert.is_true(headless.cycle(H, t + 0.65))
            end
            VS.Drain(t + 0.7)
            local _, stacks = I.CastAura("player", RECKLESS_SWINGS, t + 0.7)
            return R, VS.Power(1, t + 0.7).est, stacks or 0, I.CostOf(I.ab.bySpell[HEROIC_STRIKE])
        end

        it("pays Unbridled Wrath's 0.595 and one charge's 5 once, in either order", function()
            for _, first in ipairs({ true, false }) do
                local R, after, stacks, cost = strike(first)
                assert.is_true(cost > 0, tostring(cost))
                local want = R - cost + 0.595 + 5
                assert.is_true(
                    math.abs(after - want) < 1e-6,
                    ("%s: %s -> %s, want %s"):format(tostring(first), R, after, want)
                )
                assert.are.equal(3, stacks, tostring(first))
            end
        end)

        it("takes both back and gives the charge back when the strike is dodged", function()
            local R, after, stacks, cost = strike(true, "DODGE")
            local want = R - cost + 0.8 * cost -- Heroic Strike's 80% refund (refundOnAvoid)
            assert.is_true(math.abs(after - want) < 1e-6, ("%s -> %s, want %s"):format(R, after, want))
            assert.are.equal(4, stacks)
        end)
    end
)

-- L2301 (FURY-111 round 2, BELIEF-CAP-ORDER): a stance swap drops the rage above what Tactical Mastery keeps (25 here).
-- A white swing just before the swap paid its rage (and a Reckless Swings charge's 5) into the pool the swap dropped;
-- its row lands after the swap, so its step and its reaction's gain must leave the floor at the keep.
describe("the belief's rage after a stance swap, a swing from before it landing late", function()
    local headless = require("Game.harness.headless")
    local gate = require("Forever.helpers.fury_gate")
    local BATTLE_STANCE, RECKLESS_SWINGS = 2457, 1329555

    -- 60 rage plain, then secret; `charges`: Reckless Swings cast first; a main-hand swing at t + 0.5, the swap at
    -- t + 0.6, the swing's wound row at t + 0.9. Returns the floor right after the swap and after the row.
    local function swap(charges)
        local C = gate.content(60)
        local H = headless.new({ character = C.character(), pack = C.PACK })
        assert.are.same({}, H.loadErrors)
        local VS = H.ns.VirtualState
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        local t = H.ctl.now + 1
        H.ctl.power[1] = 60
        H.Fire("UNIT_POWER_FREQUENT", "player", "RAGE")
        assert.is_true(headless.cycle(H, t))
        H.ctl.power[1] = nil
        if charges then
            H.ctl.now = t + 0.1
            H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-R", RECKLESS_SWINGS)
            assert.is_true(headless.cycle(H, t + 0.15))
        end
        H.ctl.now = t + 0.5
        H.Fire("PLAYER_SWING", 2.1, 0)
        assert.is_true(headless.cycle(H, t + 0.55))
        H.ctl.now = t + 0.6
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-S", BATTLE_STANCE)
        assert.is_true(headless.cycle(H, t + 0.65))
        VS.Drain(t + 0.7)
        local atSwap = VS.Power(1, t + 0.7).lo
        H.ctl.now = t + 0.9
        H.Fire("UNIT_COMBAT", "target", "WOUND", "", 100, 1)
        assert.is_true(headless.cycle(H, t + 0.95))
        VS.Drain(t + 1)
        return atSwap, VS.Power(1, t + 1).lo
    end

    it("keeps the floor at the keep after the swing's step", function()
        local atSwap, after = swap(false)
        assert.are.equal(25, atSwap) -- the swap's clamp: the keep
        assert.is_true(after <= 25 + 1e-9, "lo " .. after .. " over the keep 25")
    end)

    it("keeps the floor at the keep after the swing's step and its Reckless Swings charge", function()
        local atSwap, after = swap(true)
        assert.are.equal(25, atSwap)
        assert.is_true(after <= 25 + 1e-9, "lo " .. after .. " over the keep 25")
    end)
end)

-- L138 (ENG-3 Part 3): Overpower's, Revenge's and Victory Rush's spans live in the belief as windows (Families/
-- Windows.lua), opened by the client's usability flip and the outcome reactions, so the forecast sees them (the sim's
-- window copy, mirrored at reset into the auras the priorities read), a rebuild re-derives them, our cast spends them
-- and each ability's own cooldown still gates it. Nothing of the span lives in the class file.
describe("the reactive spans as belief windows (L138)", function()
    local headless = require("Game.harness.headless")
    local ww = require("Forever.helpers.warrior_world")
    local OVERPOWER, REVENGE, VICTORY_RUSH = 11585, { 6572, 6574, 7379, 11600, 11601, 25288 }, 402927
    local BATTLE, BERSERKER = 1, 3 -- the world's stance slots (ww.FORMS)
    local H, S, VS, t

    before_each(function()
        local c = ww.character()
        for _, id in ipairs(REVENGE) do
            c.known[#c.known + 1] = id
        end
        H = headless.new({ character = c, pack = "Arms (wowsims.com)" })
        assert.are.same({}, H.loadErrors)
        S, VS = H.Hekili.State, H.ns.VirtualState
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        t = H.ctl.now
    end)

    -- one poll at t + dt, then a reset of the forecast at now
    local function at(dt)
        t = t + dt
        H.ctl.now = t
        H.Fire("SPELL_UPDATE_USABLE")
        assert.is_true(headless.cycle(H, t))
        S.reset("Primary", true)
    end
    local function window(name)
        local up, opened, expires = VS.Window(name)
        return up and { opened, expires } or false
    end
    local function near(x, y)
        assert.is_true(math.abs(x - y) < 1e-6, x .. " vs " .. y)
    end

    describe("Overpower", function()
        it("opens on our dodged strike for 5 s out of Battle Stance; the forecast sees it run out", function()
            H.ctl.form = BERSERKER
            at(0.2)
            H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 21553) -- Mortal Strike
            at(0.1)
            local t0 = t
            H.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            at(0.2)
            assert.are.same({ t0, t0 + 5 }, window("overpower")) -- from the row's time
            assert.is_true(S.buff.overpower_ready.up)
            near(4.8, S.buff.overpower_ready.remains)
            S.advance(4.9)
            assert.is_false(S.buff.overpower_ready.up) -- the forecast's copy runs out with the belief's
            at(5)
            assert.is_false(window("overpower"))
            assert.are.same({}, H.errors)
        end)

        it("in Battle Stance, takes the client's plain no over a dodge, and its short-of-rage answer as yes", function()
            H.ctl.form = BATTLE
            H.ctl.usable[OVERPOWER] = { false, false }
            H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 21553) -- Mortal Strike, dodged
            at(0.1)
            H.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            at(0.2)
            assert.is_false(window("overpower"))
            H.ctl.usable[OVERPOWER] = { false, true } -- the window's yes but for rage
            at(6) -- Mortal Strike's cooldown
            H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 21553)
            at(0.1)
            H.Fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
            at(0.2)
            assert.is_truthy(window("overpower"))
            at(1) -- a rage dip inside the window does not close it
            assert.is_truthy(window("overpower"))
            assert.is_false(S.buff.overpower_ready.up) -- withheld while the client says short (its cost check)
            H.ctl.usable[OVERPOWER] = { true, false }
            at(0.2)
            assert.is_true(S.buff.overpower_ready.up)
            assert.are.same({}, H.errors)
        end)

        it("opens on the client's yes alone (a proc), reopens while it holds past 5 s, spent by our cast", function()
            H.ctl.form = BATTLE
            H.ctl.usable[OVERPOWER] = { true, false }
            at(0.2)
            local t0 = t
            assert.are.same({ t0, t0 + 5 }, window("overpower"))
            at(5) -- the client still says yes past the span (a second dodge or proc it counts): a Drain later
            at(0.2)
            assert.are.same({ t, t + 5 }, window("overpower"))
            H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", OVERPOWER)
            local SECRET = require("Game.State.helpers.fake_api").SECRET
            H.ctl.cooldown[OVERPOWER] = { isActive = true, isOnGCD = false, startTime = SECRET, duration = SECRET }
            H.Fire("SPELL_UPDATE_COOLDOWN")
            at(0.1)
            at(0.1) -- the client's yes lags our cast: spent, not reopened
            assert.is_false(window("overpower"))
            assert.is_false(S.buff.overpower_ready.up)
            assert.is_true(S.cooldown.overpower.remains > 4) -- its own cooldown
            H.ctl.usable[OVERPOWER] = nil
            at(0.2)
            H.ctl.usable[OVERPOWER] = { true, false } -- a new dodge: a new flip
            at(0.2)
            assert.is_truthy(window("overpower"))
            assert.is_false(S.cooldown.overpower.ready) -- the span is open, the cooldown still gates it
            assert.are.same({}, H.errors)
        end)

        it("is re-derived from the client's yes by a rebuild", function()
            H.ctl.form = BATTLE
            H.ctl.usable[OVERPOWER] = { true, false }
            at(0.2)
            H.Hekili:SpecializationChanged()
            at(0.2)
            assert.is_truthy(window("overpower"))
            assert.is_true(S.buff.overpower_ready.up)
            assert.are.same({}, H.errors)
        end)
    end)

    describe("Revenge", function()
        it("opens at an avoid on us while usable, a later avoid restarts its 5 s, the flip back closes it", function()
            H.ctl.usable[25288] = { false, true } -- usable but for rage
            local t0 = t + 0.2
            H.ctl.now = t0
            H.Fire("UNIT_COMBAT", "player", "PARRY", "", 0, 1)
            at(0.2)
            assert.are.same({ t0, t0 + 5 }, window("revenge"))
            near(t0 + 5 - t, S.buff.revenge_usable.remains) -- the forecast's copy
            at(2.8)
            local t1 = t
            H.Fire("UNIT_COMBAT", "player", "BLOCK", "", 0, 1)
            at(0.2)
            assert.are.same({ t1, t1 + 5 }, window("revenge"))
            at(5) -- still usable past it (an avoid the reactions missed): open again a Drain later
            at(0.2)
            assert.is_truthy(window("revenge"))
            H.ctl.usable[25288] = nil
            at(0.2)
            assert.is_false(window("revenge"))
            assert.is_false(S.buff.revenge_usable.up)
            assert.are.same({}, H.errors)
        end)
    end)

    describe("Victory Rush", function()
        it("opens on the flip for 20 s, holds through combat end, spent by our cast", function()
            H.ctl.usable[VICTORY_RUSH] = { true, false } -- a kill with XP
            at(0.2)
            local t0 = t
            assert.are.same({ t0, t0 + 20 }, window("victory_rush"))
            near(20, S.buff.victorious.remains)
            H.ctl.combat = false
            H.Fire("PLAYER_REGEN_ENABLED")
            at(1)
            -- (combat end is no expiry: reopened at its Drain)
            assert.is_truthy(window("victory_rush")) -- the mob-to-mob span survives combat end
            assert.is_true(S.buff.victorious.up)
            H.ctl.combat = true
            H.Fire("PLAYER_REGEN_DISABLED")
            H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", VICTORY_RUSH)
            at(0.1)
            at(0.1) -- the client's yes lags the cast
            assert.is_false(window("victory_rush"))
            assert.is_false(S.buff.victorious.up)
            H.ctl.usable[VICTORY_RUSH] = nil
            at(0.2)
            assert.is_false(window("victory_rush"))
            assert.are.same({}, H.errors)
        end)
    end)
end)
