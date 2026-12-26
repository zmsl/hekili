-- tests/Forever/shared_spec.lua (shared-content spec §3, §4, §8): Engine/Schema/Shared.lua's `Hekili:NewShared` and the shared
-- content files Hekili_Shared.toc lists (Shared/*.lua), loaded headless against a stand-in for Hekili's `all`; and no
-- priority, class, race, engine or shared file names a key the pass dropped, nor one it stubbed outside its stub.

local addons = require("helpers.addons")

-- Every shared content file Hekili_Shared.toc lists, in its order.
local SHARED = {}
for _, path in ipairs(addons.files("Hekili_Shared")) do
    local file = path:match("/Shared/(%w+)%.lua$")
    if file then
        SHARED[#SHARED + 1] = file
    end
end

-- Keys the pass removed from `all` (spec §4): absent on Forever, or unobservable in combat on the target.
local DROPPED = {
    "ancient_hysteria",
    "heroism",
    "time_warp",
    "netherwinds",
    "primal_rage",
    "drums_of_deathly_ferocity",
    "fury_of_the_aspects",
    "harriers_cry",
    "exhaustion",
    "insanity",
    "temporal_displacement",
    "fatigued",
    "sated",
    "sated_actual",
    "out_of_range",
    "stealable_magic",
    "dispellable_enrage",
    "all_absorbs",
    "unravel_absorb",
    "unusable_trinket",
    -- retail's consumables: Tempered Potion, Pact of Gluttony's Healthstone and talent
    "tempered_potion",
    "191387",
    "224464",
    "pact_of_gluttony",
}
-- Keys core reads by name (State.lua): id-less stubs in Hekili_Shared/Shared/Auras.lua, never up.
local STUBS = { "voidbinding", "voidform", "shadowform", "adrenaline_rush" }
-- Keys `all` gave up to the class or race file that registers them.
local OWNERS = {
    mark_of_the_wild = "Hekili_Shared/Shared/Auras.lua", -- back from the Druid pack: every class carries it (L971)
    battle_shout = "Hekili_Warrior/Warrior.lua",
    berserking = "Hekili_Shared/Races/Troll.lua",
    blood_fury = "Hekili_Shared/Races/Orc.lua",
    shadowmeld = "Hekili_Shared/Races/NightElf.lua",
    will_to_survive = "Hekili_Shared/Races/Human.lua",
    stoneform = "Hekili_Shared/Races/Dwarf.lua",
}

local function read(path)
    local f = assert(io.open(path))
    local s = f:read("*a")
    f:close()
    return s
end

-- Whether `src` names `key` as a whole word (an APL token, a table key, a string).
local function names(src, key)
    return src:find("%f[%w_]" .. key .. "%f[^%w_]") ~= nil
end

-- Whether `src` registers `key` with an id (`key = { id =` or `RegisterAura( "key", { id =`).
local function registers(src, key)
    return src:find("%f[%w_]" .. key .. '"?%s*[=,]%s*{[^}]-%f[%w_]id%s*=') ~= nil
end

local SECRET = require("Game.State.helpers.fake_api").SECRET -- arithmetic and compares on it error like the client's

describe("shared content", function()
    local all, ns, saved, debuffs, bags, controls, usableAnswer

    -- Runs Engine/Schema/Races.lua, Engine/Schema/Shared.lua and the named shared files (default: every one Hekili_Shared.toc lists) against
    -- a stand-in `all` that registers as Engine/Schema/Spec/ RegisterAbility/RegisterAura (Abilities.lua, Auras.lua): under the key, its id and
    -- every `copy` alias.
    local function load(files)
        all = { abilities = {}, auras = {}, exprs = {}, keys = { abilities = {}, auras = {} } }
        local function register(t, key, def)
            table.insert(all.keys[t == all.abilities and "abilities" or "auras"], key)
            t[key] = def
            if def.id then
                t[def.id] = def
            end
            for _, c in ipairs(type(def.copy) == "table" and def.copy or { def.copy }) do
                t[c] = def
            end
        end
        function all:RegisterAbility(key, def)
            register(self.abilities, key, def)
        end
        function all:RegisterAura(key, def)
            register(self.auras, key, def)
        end
        function all:RegisterStateExpr(key, fn)
            self.exprs[key] = fn
        end
        _G.Hekili = { State = { race_token = "BloodElf" }, Class = { specs = { [0] = all }, file = "WARRIOR" } }
        function _G.Hekili.GetLocale() -- the English table: a key answers itself (AceLocale's silent enUS)
            return setmetatable({}, {
                __index = function(_, k)
                    return k
                end,
            })
        end
        debuffs, bags, controls, usableAnswer = {}, {}, {}, true
        ns = {
            Facade = {
                C_Item = {
                    GetItemCount = function(id)
                        return bags[id] or 0
                    end,
                    IsUsableItem = function()
                        return usableAnswer
                    end,
                    GetItemInfo = function() end, -- no item cached: the shared content's own names
                },
                C_LossOfControl = {
                    GetActiveLossOfControlData = function(i)
                        return controls[i]
                    end,
                    GetActiveLossOfControlDataCount = function()
                        return controls.count or #controls
                    end,
                },
                -- the player's debuffs by index (name, count, dispel type, duration, expiration), unpacked in
                -- AuraUtil.UnpackAuraData's order: name, icon, count, dispel type, duration, expiration
                C_UnitAuras = {
                    GetDebuffDataByIndex = function(unit, i)
                        return unit == "player" and debuffs[i] or nil
                    end,
                },
                AuraUtil = {
                    UnpackAuraData = function(d)
                        if d then
                            return d[1], nil, d[2], d[3], d[4], d[5]
                        end
                    end,
                },
            },
        }
        ns.Facade.issecretvalue = function(v)
            return rawequal(v, SECRET)
        end
        _G.Hekili.Client = ns.Facade
        _G.Hekili.SCHOOL = require("Game.State.helpers.load").school() -- Auras.lua reads it at load
        assert(loadfile("src/Hekili/Engine/Schema/Races.lua"))("Hekili", ns)
        assert(loadfile("src/Hekili/Engine/Schema/Shared.lua"))("Hekili", ns)
        for _, f in ipairs(files or SHARED) do
            assert(loadfile(addons.root("Hekili_Shared") .. "Shared/" .. f .. ".lua"))()
        end
    end

    -- The keys registered into `all`'s `kind`, sorted.
    local function keys(kind)
        local out = { unpack(all.keys[kind]) }
        table.sort(out)
        return out
    end

    before_each(function()
        saved = { rawget(_G, "Hekili") or false, rawget(_G, "INVTYPE_WEAPONMAINHAND") or false }
        _G.INVTYPE_WEAPONMAINHAND = "Main Hand" -- the client's global string, read at load
    end)

    after_each(function()
        _G.Hekili, _G.INVTYPE_WEAPONMAINHAND = saved[1] or nil, saved[2] or nil
    end)

    it("writes every registration into `all`, for any race, and the modifiers into the race packs' lists", function()
        load({})
        local shared = _G.Hekili:NewShared()
        local a, b = { id = 1 }, { id = 2 }
        shared:RegisterAbility("x", a)
        shared:RegisterAura("x", b)
        shared:RegisterResourceMod({ max = 0.05 })
        local def = { aura = "x", pct = -0.1 }
        shared:RegisterCostMod(def)
        local regen = { resource = "pool_a", aura = "x", spirit = 2 }
        shared:RegisterRegenMod(regen)
        shared:RegisterRegenMod({ aura = "x", spirit = 2 }) -- no resource: ignored
        assert.are.same({ a, b }, { all.abilities.x, all.auras.x })
        assert.are.same({ { pct = 0.05 } }, ns.raceMods.maxMods)
        assert.are.equal(def, ns.raceMods.costMods[1])
        assert.are.same({ regen }, ns.raceMods.regenMods)
    end)

    it("registers exactly Forever's shared auras: the external ones on the player and the stubs core reads", function()
        load({ "Auras" })
        assert.are.same({
            "adrenaline_rush",
            "blessing_of_wisdom",
            "bloodlust",
            "bloodlust_actual",
            "dispellable_curse",
            "dispellable_disease",
            "dispellable_magic",
            "dispellable_poison",
            "divine_spirit",
            "gift_of_the_wild",
            "innervate",
            "main_hand_enchant",
            "mark_of_the_wild",
            "off_hand_enchant",
            "power_infusion",
            "revelation_1248808",
            "revelation_1323377",
            "revelation_1323400",
            "revelation_1323410",
            "revelation_1323419",
            "reversible_magic",
            "shadowform",
            "thunderfury",
            "voidbinding",
            "voidform",
        }, keys("auras"))
        assert.are.same(
            { 27648, 12, "target" },
            { all.auras.thunderfury.id, all.auras.thunderfury.duration, all.auras.thunderfury.shared }
        )
        for _, id in ipairs({ 1248808, 1323377, 1323400, 1323410, 1323419 }) do -- Revelation, per class group
            local a = all.auras["revelation_" .. id]
            assert.are.same({ id, 15, 1 }, { a.id, a.duration, a.max_stack })
        end
        assert.are.same({ 10060, 15 }, { all.auras.power_infusion.id, all.auras.power_infusion.duration })
        -- Innervate on any mana user (another Druid's too, DB2 29166): the spirit regen and the gear and buff MP5 x 5,
        -- all of the spirit regen while casting (aura 110 +400% as Innervate's multiplier, aura 134 100%: wowsims
        -- e4ef929e54 parse_effects_table.go, mana.go:176-183), one shared regen entry for every class
        assert.are.same(
            { 29166, 20, "player" },
            { all.auras.innervate.id, all.auras.innervate.duration, all.auras.innervate.shared }
        )
        -- (L2350) Blessing of Wisdom: a periodic energize (wowsims 4348258107: every rank A_PERIODIC_ENERGIZE, 5 s), its
        -- rank's tick / 5 a second by the aura's own ID, up to x 1.2 (the caster's Improved Blessing of Wisdom)
        assert.are.same(
            { 19742, { 19850, 19852, 19853, 19854, 25290, 25894, 25918 }, "player" },
            { all.auras.blessing_of_wisdom.id, all.auras.blessing_of_wisdom.copy, all.auras.blessing_of_wisdom.shared }
        )
        local wisdom = {
            [19742] = 2.4,
            [19850] = 3.6,
            [19852] = 4.8,
            [19853] = 6.0,
            [19854] = 7.2,
            [25290] = 8.0,
            [25894] = 7.2,
            [25918] = 8.0,
        }
        assert.are.same({
            { resource = "mana", aura = "innervate", spirit = 5, share = 1, mp5Mult = 5 },
            { resource = "mana", aura = "blessing_of_wisdom", energize = true, mp5Top = 1.2, mp5 = wisdom },
        }, ns.raceMods.regenMods)
        -- The Spirit buffs another class puts on us (the stat split, L971): every rank's ID (the DB2's families,
        -- Forever's own Mark rank 7 IDs included), each one's Spirit by its own ID (wowsims spells_auto_gen.go aura 29).
        local function ids(a)
            local out = { a.id, unpack(a.copy) }
            table.sort(out)
            return out
        end
        local ds, mark, gift = all.auras.divine_spirit, all.auras.mark_of_the_wild, all.auras.gift_of_the_wild
        assert.are.same({ 14752, 14818, 14819, 27681, 27841 }, ids(ds))
        assert.are.same({ 1126, 5232, 5234, 6756, 8907, 9884, 9885, 1291335, 1310503 }, ids(mark))
        assert.are.same({ 21849, 21850 }, ids(gift))
        assert.are.same({ [14752] = 17, [14818] = 23, [14819] = 33, [27841] = 40, [27681] = 40 }, ds.stats[5])
        assert.are.same({ 3, 5, 8, 11, 14, 16, 16, 16 }, {
            mark.stats[5][5232],
            mark.stats[5][6756],
            mark.stats[5][5234],
            mark.stats[5][8907],
            mark.stats[5][9884],
            mark.stats[5][9885],
            mark.stats[5][1291335],
            mark.stats[5][1310503],
        })
        assert.is_nil(mark.stats[5][1126]) -- rank 1 is armor only
        assert.are.same({ [21849] = 14, [21850] = 16 }, gift.stats[5])
        assert.are.same(
            { 0, 1 },
            { all.auras.main_hand_enchant.weaponEnchant, all.auras.off_hand_enchant.weaponEnchant }
        )
        assert.are.same({ "bloodlust_actual" }, all.auras.bloodlust.alias)
        assert.are.same({ 1245940, "player" }, { all.auras.bloodlust_actual.id, all.auras.bloodlust_actual.shared })
        for _, k in ipairs(STUBS) do
            assert.are.same({}, all.auras[k], k) -- no id: never found on a unit, so never up
        end
    end)

    it("answers locked_out_<school> from the active lockouts' school masks, until each one ends", function()
        load({ "Auras" })
        local schools = {}
        for k in pairs(all.exprs) do
            schools[#schools + 1] = k
        end
        table.sort(schools)
        assert.are.same({
            "locked_out_arcane",
            "locked_out_fire",
            "locked_out_frost",
            "locked_out_holy",
            "locked_out_nature",
            "locked_out_physical",
            "locked_out_shadow",
        }, schools)
        local env = { query_time = 11 }
        local function locked(school)
            return setfenv(all.exprs["locked_out_" .. school], env)()
        end
        assert.is_false(locked("fire"))
        controls[1] = { locType = "STUN", lockoutSchool = 0, startTime = 10, duration = 4, timeRemaining = 3 }
        controls[2] =
            { locType = "SCHOOL_INTERRUPT", lockoutSchool = 4 + 16, startTime = 10, duration = 4, timeRemaining = 3 }
        assert.are.same(
            { true, true, false, false },
            { locked("fire"), locked("frost"), locked("shadow"), locked("arcane") }
        )
        env.query_time = 14
        assert.is_false(locked("fire")) -- ended by the query time
    end)

    it("answers locked_out_<school> false for a lockout whose school, start or duration is secret", function()
        load({ "Auras" })
        local env = { query_time = 11 }
        local function locked(school)
            return setfenv(all.exprs["locked_out_" .. school], env)()
        end
        for _, field in ipairs({ "lockoutSchool", "startTime", "duration" }) do
            controls[1] = { locType = "SCHOOL_INTERRUPT", lockoutSchool = 4, startTime = 10, duration = 4 }
            controls[1][field] = SECRET
            assert.is_false(locked("fire"), field)
        end
    end)

    it("answers locked_out_<school> false for a secret lockout count or a secret event", function()
        load({ "Auras" })
        local env = { query_time = 11 }
        controls.count = SECRET
        assert.is_false(setfenv(all.exprs.locked_out_fire, env)())
        controls.count = nil
        controls[1] = SECRET
        assert.is_false(setfenv(all.exprs.locked_out_fire, env)())
    end)

    it("reads dispellable magic from the player's debuffs only, as a buff or a debuff", function()
        load({ "Auras" })
        debuffs[1] = { "Curse of Agony", 1, "Curse", 24, 30 }
        debuffs[2] = { "Polymorph", 0, "Magic", 10, 20 }
        for _, kind in ipairs({ "buff", "debuff" }) do
            local t = {}
            all.auras.dispellable_magic.generate(t, kind)
            assert.are.same({ 1, 20, 10, "nobody" }, { t.count, t.expires, t.applied, t.caster }, kind)
        end
    end)

    it("registers the potion action and auras core reads, and the Healthstone from Forever's items only", function()
        load({ "Consumables" })
        assert.are.same({
            "dark_rune",
            "demonic_rune",
            "healing_potion",
            "healthstone",
            "major_mana_potion",
            "major_spellblasting_potion",
            "mana_gem",
            "potion",
            "robe_of_the_archmage",
            "thistle_tea",
        }, keys("abilities"))
        assert.are.same({ "fake_potion", "potion" }, keys("auras"))
        assert.are.equal(all.abilities.potion, all.abilities.potion_default)
        assert.are.same({ "fake_potion" }, all.auras.potion.alias)
        assert.are.same(
            { 19013, 19012, 9421, 19011, 19010, 5510, 19009, 19008, 5509, 19007, 19006, 5511, 19005, 19004, 5512 },
            all.abilities.healthstone.items
        )
        assert.are.same(
            { 120, "off", "defensives" },
            { all.abilities.healthstone.cooldown, all.abilities.healthstone.gcd, all.abilities.healthstone.toggle }
        )
        assert.is_nil(all.abilities.healthstone.now or all.abilities.potion.now) -- item actions: no cast the belief sees
        for _, path in ipairs({ "src/Hekili/Engine/Sim/Core.lua", "src/Hekili/Options/DevTools.lua" }) do
            assert.is_false(names(read(path), "tempered_potion"), path) -- the `potion` verb's old fallback
        end
    end)

    it("registers Forever's mana and energy consumables (ItemSparse IDs), each offered only from the bags", function()
        load({ "Consumables" })
        local a = all.abilities
        -- item IDs from wowdb's ItemSparse (build 1.60.1.70338); the cooldowns from wowsims/forever's db.json (MIT)
        assert.are.same({ { 13444 }, 120 }, { a.major_mana_potion.items, a.major_mana_potion.cooldown })
        assert.are.same(
            { { 250937 }, 120 },
            { a.major_spellblasting_potion.items, a.major_spellblasting_potion.cooldown }
        )
        assert.are.same({ { 12662 }, 120 }, { a.demonic_rune.items, a.demonic_rune.cooldown })
        -- TR-A (L2234): Dark Rune beside it (wowsims 09ff1b358c db.json: item 20520, on-use category 1153, 120 s)
        assert.are.same({ { 20520 }, 120 }, { a.dark_rune.items, a.dark_rune.cooldown })
        assert.are.same({ { 7676 }, 300 }, { a.thistle_tea.items, a.thistle_tea.cooldown })
        assert.are.same({ { 8008, 8007, 5513, 5514 }, 120 }, { a.mana_gem.items, a.mana_gem.cooldown })
        local KEYS = {
            "major_mana_potion",
            "major_spellblasting_potion",
            "demonic_rune",
            "dark_rune",
            "thistle_tea",
            "mana_gem",
        }
        for _, key in ipairs(KEYS) do
            assert.are.same({ "off", false, true }, { a[key].gcd, a[key].startsCombat, a[key].bagItem }, key)
            assert.are.equal("potions", a[key].toggle, key) -- a resource consumable: under Potions (user, 2026-10-21)
            assert.is_false((a[key].usable()), key)
        end
        assert.is_nil(a.thistle_tea.now) -- no use spell the belief tracks
        assert.are.equal(5514, a.mana_gem.item()) -- the lowest rank when none is in the bags
        bags[5513], bags[8007] = 1, 1
        assert.are.equal(8007, a.mana_gem.item()) -- the best one in the bags
        assert.is_true(a.mana_gem.usable())
        bags[7676] = 2
        assert.is_true(a.thistle_tea.usable())
    end)

    -- L2136 (POT-1): a mana refill is offered only when it cannot waste, wowsims's own rule: the potion's and the rune's
    -- top roll plus five seconds of casting regen fit under the max (sim/common/shared/consumable_potion.go `fits`), a
    -- gem's and the robe's top roll alone (sim/mage/mana_gems.go, spell_data_energize.go `room() >= whole`). Read at the
    -- ceiling `hi`: the truth is at most hi, so neither the floor nor the estimate may offer it.
    it("offers a mana refill only when its top roll fits under the max, read at the ceiling", function()
        load({ "Consumables" })
        local a = all.abilities
        bags[13444], bags[12662], bags[20520], bags[8008], bags[13446] = 1, 1, 1, 1, 1
        local mana = { max = 10000, active_regen = 20 } -- 5 s of casting regen: 100
        local function usable(key, hi, lo, est)
            mana.hi, mana.lo, mana.current = hi, lo or hi, est or hi
            local fn = a[key].usable
            setfenv(fn, { mana = mana, health = { current = 50, max = 100 } })
            return fn()
        end
        -- the top rolls: potion 1800 + 450, rune 1200 + 300 (each + the 100 of regen), Mana Ruby 1100 + 100, robe 500 + 125
        for key, top in pairs({
            major_mana_potion = 2350,
            demonic_rune = 1600,
            dark_rune = 1600,
            mana_gem = 1200,
            robe_of_the_archmage = 625,
        }) do
            assert.are.same({ false, "would waste mana" }, { usable(key, 10000) }, key) -- full
            assert.is_false((usable(key, 10000 - top + 1)), key)
            assert.is_true((usable(key, 10000 - top)), key) -- the whole roll fits: wowsims's room >= max
            assert.is_false((usable(key, 10000 - top + 1, 0, 0)), key) -- the floor and the estimate far under: hi decides
        end
        assert.is_true((usable("healing_potion", 10000))) -- a health potion: mana plays no part
        bags[250937] = 1
        assert.is_true((usable("major_spellblasting_potion", 10000))) -- spell power: nor here
    end)

    -- ITEMS-1 (L2145 m3): the gem gate follows the best rank in the bags: with only a lower rank held, its smaller top
    -- roll (Agate 400 + 25, Jade 600 + 50) is what must fit; a higher rank in the bags takes over.
    it("gates a mana gem on the best rank in the bags, a lower rank's roll being smaller", function()
        load({ "Consumables" })
        local gem = all.abilities.mana_gem
        local mana = { max = 10000, active_regen = 0 }
        local function usable(hi)
            mana.hi, mana.lo, mana.current = hi, hi, hi
            setfenv(gem.usable, { mana = mana, has_mana = true })
            return (gem.usable())
        end
        for _, c in ipairs({ { 5514, 425 }, { 5513, 650 }, { 8007, 925 }, { 8008, 1200 } }) do
            for id in pairs(bags) do
                bags[id] = nil
            end
            bags[c[1]] = 1
            assert.is_true(usable(10000 - c[2]), c[1])
            assert.is_false(usable(10000 - c[2] + 1), c[1])
        end
    end)

    -- L481 (owner L969): the belief cannot know the roll, so a refill credits its average (the midpoint of the use
    -- spell's range, wowsims pin spelldata: 17531 BasePoints 1800, 16666 1200, both Variance 0.5: +-450, +-300), est at
    -- the midpoint and the floor and top at the range's ends; the simulation gains the midpoint.
    it("credits a mana potion's and a Demonic Rune's average restore at their use spell", function()
        load({ "Consumables" })
        local a = all.abilities
        -- Dark Rune: its use spell 27869 has Demonic Rune's numbers (09ff1b358c spelldata: 1200, Variance 0.5)
        local share = {
            major_mana_potion = { { "healing_potion", 120 }, { "major_spellblasting_potion", 120 } },
            demonic_rune = { { "dark_rune", 120 } },
            dark_rune = { { "demonic_rune", 120 } },
        }
        for key, want in pairs({
            major_mana_potion = { 17531, 1800, 450 },
            demonic_rune = { 16666, 1200, 300 },
            dark_rune = { 27869, 1200, 300 },
        }) do
            assert.are.equal(a[key], a[want[1]], key) -- the use spell's success is the item's cast
            local got, cds, locks = {}, {}, {}
            local env = {
                gain = function(...)
                    got[#got + 1] = { ... }
                end,
                setCooldown = function(...)
                    cds[#cds + 1] = { ... }
                end,
                lockCooldown = function(...)
                    locks[#locks + 1] = { ... }
                end,
            }
            setfenv(a[key].now, env)()
            setfenv(a[key].handler, env)()
            assert.are.same({ { want[2], "mana", want[3] }, { want[2], "mana" } }, got, key)
            -- (L1808) the potions' shared category: a mana potion starts the healing potion's cooldown; the two runes
            -- share on-use category 1153 (TR-A, L2234), so either starts the other's
            assert.are.same(share[key], cds, key)
            assert.are.same(share[key], locks, key) -- the belief's `now` holds the same ones (POTION-LOCK-135)
            assert.are_not.equal(a[key].now, a[key].handler, key) -- the belief rejects a `now` that is its handler
        end
        -- Major Spellblasting Potion (REPIN-135-PRIEST): its use spell is its cast; no mana, only the potions' cooldown
        local sp = a.major_spellblasting_potion
        assert.are.equal(sp, a[1251932])
        for verb, fn in pairs({ setCooldown = sp.handler, lockCooldown = sp.now }) do
            local cds = {}
            setfenv(fn, {
                [verb] = function(...)
                    cds[#cds + 1] = { ... }
                end,
            })()
            assert.are.same({ { "healing_potion", 120 }, { "major_mana_potion", 120 } }, cds, verb)
        end
    end)

    -- The gems' ranks (wowsims pin e4ef929e54 spelldata: Replenish Mana 10058 1100 Variance .1818, 10057 850 .1765, 10052
    -- 600 .1667, 5405 400 .125: mid +- mid*var/2), one ability: its `now` credits the rank the cast was (`cast_id`), the
    -- simulation the best gem in the bags. The cooldown 120: the gem items' on-use category 1153, 120000 ms (the pin's
    -- db.json; sim/mage/mana_gems.go), not the Replenish Mana rows' 60 s category 30.
    it("credits a mana gem's restore by the rank used, and its 120 s item cooldown", function()
        load({ "Consumables" })
        local gem = all.abilities.mana_gem
        assert.are.same({ { 8008, 8007, 5513, 5514 }, { 10058, 10057, 10052, 5405 }, 120 }, {
            gem.items,
            gem.copy,
            gem.cooldown,
        })
        local want = {
            [10058] = { 1100, "mana", 100 },
            [10057] = { 850, "mana", 75 },
            [10052] = { 600, "mana", 50 },
            [5405] = { 400, "mana", 25 },
        }
        for id, w in pairs(want) do
            assert.are.equal(gem, all.abilities[id], id) -- each rank's use spell is the gem's cast
            local got
            setfenv(gem.now, {
                cast_id = id,
                gain = function(...)
                    got = { ... }
                end,
            })()
            assert.are.same(w, got, id)
        end
        local got
        local env = {
            gain = function(...)
                got = { ... }
            end,
        }
        bags[5513], bags[8007] = 1, 1
        setfenv(gem.handler, env)()
        assert.are.same({ 850, "mana" }, got) -- the simulation: the best gem in the bags, Citrine
    end)

    -- An on-use item that restores mana: Robe of the Archmage 14152 (worn, not a bag item), its use spell 18385 E_ENERGIZE
    -- 500 Variance .5 (375-625) and the item's 300 s on-use cooldown (wowsims pin e4ef929e54 spelldata and db.json).
    it("credits Robe of the Archmage's restore at its use spell, worn", function()
        load({ "Consumables" })
        local robe = all.abilities.robe_of_the_archmage
        assert.are.same({ 14152, { 14152 }, { 18385 }, 300, "off" }, {
            robe.item,
            robe.items,
            robe.copy,
            robe.cooldown,
            robe.gcd,
        })
        assert.is_falsy(robe.bagItem) -- the core offers it only while worn (Sim/State.lua `equipped`)
        assert.are.equal("potions", robe.toggle) -- a resource consumable like the gems (owner L1235), not Cooldowns
        assert.are.equal(robe, all.abilities[18385])
        local got = {}
        local env = {
            gain = function(...)
                got[#got + 1] = { ... }
            end,
        }
        setfenv(robe.now, env)()
        setfenv(robe.handler, env)()
        assert.are.same({ { 500, "mana", 125 }, { 500, "mana" } }, got)
    end)

    it("uses the best Healthstone in the bags, and the Minor one when there is none", function()
        load({ "Consumables" })
        local item = all.abilities.healthstone.item
        assert.are.equal(5512, item())
        bags[5509], bags[19007] = 1, 2
        assert.are.equal(5509, item())
    end)

    it("offers a Healthstone only with one in the bags, and only below full health", function()
        load({ "Consumables" })
        local usable = all.abilities.healthstone.usable
        local health = { current = 50, max = 100 }
        setfenv(usable, { health = health }) -- Engine/Schema/Spec/Abilities.lua runs an ability's functions in `state`
        assert.are.same({ false, "requires healthstone in bags" }, { usable() })
        bags[19004] = 1
        assert.is_true(usable())
        health.current = 100
        assert.are.same({ false, "must be damaged" }, { usable() })
    end)

    it("treats a secret IsUsableItem answer as not usable (Healthstone, healing potion)", function()
        load({ "Consumables" })
        usableAnswer = SECRET
        setfenv(all.abilities.healthstone.usable, { health = { current = 50, max = 100 } })
        setfenv(all.abilities.healing_potion.usable, { health = { current = 50, max = 100 } })
        bags[19004], bags[929] = 1, 1
        assert.are.same({ false, "healthstone on CD" }, { all.abilities.healthstone.usable() })
        assert.are.same({ false, "not usable" }, { all.abilities.healing_potion.usable() })
    end)

    it("potion's item and consumable run under Hekili's setfenv without touching a global state", function()
        load({ "Consumables" })
        local state = _G.Hekili.State -- the env is the state table itself, as in game: no `state` or `class` key
        state.args, state.settings, state.spec = {}, {}, {}
        for _, field in ipairs({ "item", "consumable" }) do
            local fn = all.abilities.potion[field]
            setfenv(fn, state)
            local ok, result = pcall(fn)
            assert.is_true(ok, field .. ": " .. tostring(result))
            assert.is_nil(result, field) -- no potion chosen
        end
    end)

    it("registers use_items, the slots Events.lua rebinds and the on-use trinkets", function()
        load({ "Items" })
        -- the verb and slots, then every generated on-use row's key (TRK-1: tools/wowsims/onuse/gen.py's block)
        -- TRK-3: use_defensive_items and the two offensive item variants (Items.lua OFFENSIVE_TOO)
        local want = {
            "adaptive_combat_assistant_offensive",
            "defenders_grip_stabilizer_offensive",
            "main_hand",
            "null_cooldown",
            "trinket1",
            "trinket2",
            "use_defensive_items",
            "use_items",
        }
        local f = assert(io.open("src/Hekili_Shared/Shared/Items.lua"))
        for key in f:read("*a"):gmatch('\n    { %d+, "([%w_]+)"') do
            want[#want + 1] = key
        end
        f:close()
        table.sort(want)
        assert.is_true(#want > 100)
        assert.are.same(want, keys("abilities"))
        local a = all.abilities
        assert.are.same(
            { a.trinket1, a.trinket2, a.main_hand },
            { a.actual_trinket1, a.actual_trinket2, a.actual_main_hand }
        )
        assert.are.same({ "|cff00ccff[Main Hand]|r", false }, { a.main_hand.name, a.main_hand.usable })
        assert.are.same({}, _G.Hekili.Class.trinkets[12345])
        assert.are.same({ ability = "weakness_analyzer" }, _G.Hekili.Class.trinkets[272438])
    end)

    it("registers each shared key in one file only, every file Hekili_Shared.toc lists", function()
        load()
        assert.are.same({ "Auras", "Consumables", "Items", "TimeToDie" }, SHARED)
        for _, kind in ipairs({ "abilities", "auras" }) do
            local seen = {}
            for _, k in ipairs(all.keys[kind]) do
                assert.is_nil(seen[k], kind .. ": " .. k)
                seen[k] = true
            end
        end
    end)

    it(
        "leaves no dropped key in a priority, a class, race, engine or shared file, and no stub outside its own",
        function()
            local roots = { "src/Hekili/Engine/Schema" } -- the class pack roots below hold the APLs/packs.lua manifests
            for _, name in ipairs(addons.CONTENT) do
                roots[#roots + 1] = addons.root(name)
            end
            local ls = assert(io.popen("find " .. table.concat(roots, " ") .. " -name '*.lua' | sort"))
            local n = 0
            for path in ls:lines() do
                local src = read(path)
                for _, k in ipairs(DROPPED) do
                    assert.is_false(names(src, k), path .. ": " .. k)
                end
                -- A class file (a future Priest or Rogue) may register a stubbed key for real; its registration wins.
                if path ~= addons.root("Hekili_Shared") .. "Shared/Auras.lua" then
                    local class = path:find("^src/Hekili_%w+/")
                    for _, k in ipairs(STUBS) do
                        assert.is_true(class and registers(src, k) or not names(src, k), path .. ": " .. k)
                    end
                end
                n = n + 1
            end
            ls:close()
            assert.is_true(n > 10)
        end
    )

    it("leaves each key `all` gave up registered by its class or race file", function()
        for k, owner in pairs(OWNERS) do
            assert.is_true(names(read("src/" .. owner), k), owner .. ": " .. k)
            for _, file in ipairs({ "Spec.lua", "Spec/All.lua" }) do -- `all` is Spec/All.lua since the split
                assert.is_false(
                    names(read("src/Hekili/Engine/Schema/" .. file), k),
                    "Engine/Schema/" .. file .. ": " .. k
                )
            end
        end
    end)

    it(
        "every range setting of every class declares a numeric min and ceiling (the quick menu's slider needs both)",
        function()
            for _, loader in ipairs({ "Forever.helpers.load_warrior", "Forever.helpers.load_druid" }) do
                for key, s in pairs(require(loader).load().settings) do
                    local info = s.option
                    if info.type == "range" then
                        assert.are.equal("number", type(info.min), key .. " min")
                        assert.are.equal("number", type(info.max), key .. " max")
                    end
                end
            end
        end
    )
end)
