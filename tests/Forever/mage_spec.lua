-- tests/Forever/mage_spec.lua: the Forever Mage class file's registrations against the Forever DB2 (build
-- 1.60.1.70338, wowdb; Arcane Wrath and the talents' per-rank values from wowsims/forever's spell data), loaded headless
-- through the recording stand-in (helpers/load_druid.lua with Mage.lua): the specs, the kit, the talents, mana and
-- Evocation's, the channels, Arcane Blast's charges and cost, the cast times (Presence of Mind, Heating Up, the talents),
-- Fire Vulnerability, the cost modifiers, the lockouts; and the class through the real engine (headless.lua): every
-- `now` in VirtualState's context. What Hekili does with the rest is verified in game (docs/dev/layout.md).
local ld = require("Forever.helpers.load_druid")
local headless = require("Game.harness.headless")

local FILE = "src/Hekili_Mage/Mage.lua"

-- key = { spell IDs in rank order, the top rank's mana cost, cooldown, gcd }, from the DB2 (`wowdb spell <name>`; Arcane
-- Wrath from wowsims's data): the cooldown is the larger of RecoveryTime and CategoryRecoveryTime; a percent-of-base
-- cost (PowerCostPct) as the fraction the class file declares.
local KIT = {
    arcane_blast = { { 400574, 1239696, 1239697, 1239699, 1239700 }, 0.15, 0, "spell" },
    arcane_missiles = { { 5143, 5144, 5145, 8416, 8417, 10211, 10212, 25345 }, 655, 0, "spell" },
    arcane_wrath = { { 1326079, 1326080, 1326081, 1326082 }, 395, 6, "spell" },
    frostbolt = { { 116, 205, 837, 7322, 8406, 8407, 8408, 10179, 10180, 10181, 25304 }, 290, 0, "spell" },
    fireball = { { 133, 143, 145, 3140, 8400, 8401, 8402, 10148, 10149, 10150, 10151, 25306 }, 410, 0, "spell" },
    scorch = { { 2948, 8444, 8445, 8446, 10205, 10206, 10207 }, 150, 0, "spell" },
    pyroblast = { { 11366, 12505, 12522, 12523, 12524, 12525, 12526, 18809 }, 440, 0, "spell" },
    fire_blast = { { 2136, 2137, 2138, 8412, 8413, 10197, 10199 }, 340, 8, "spell" },
    frostfire_bolt = { { 401502, 1237312, 1237313 }, 370, 0, "spell" },
    evocation = { { 12051 }, 0, 480, "spell" },
    counterspell = { { 2139 }, 100, 30, "off" },
    arcane_power = { { 12042 }, 0, 180, "off" },
    presence_of_mind = { { 12043 }, 0, 180, "off" },
    combustion = { { 11129 }, 0, 180, "off" },
    -- Frost (the pin's rows where the DB2's lack: Ice Lance's ladder, Cold Snap's 600 s off the GCD, Ice Block's 15)
    cone_of_cold = { { 120, 8492, 10159, 10160, 10161 }, 555, 10, "spell" },
    ice_lance = { { 1312002, 400640, 1240044, 1240045, 1240046, 1240047 }, 160, 8, "spell" },
    ice_barrier = { { 11426, 13031, 13032, 13033 }, 480, 30, "spell" },
    ice_barrier_defensive = { { 11426, 13031, 13032, 13033 }, 480, 30, "spell" }, -- (L1808) the same spell, Defensives
    cold_snap = { { 12472 }, 0, 600, "off" },
    blizzard = { { 10, 6141, 8427, 10185, 10186, 10187 }, 1400, 0, "spell" },
    frost_nova = { { 122, 865, 6131, 10230 }, 145, 25, "spell" },
    ice_block = { { 11958 }, 15, 300, "spell" },
    -- the rest of the kit (coverage lane; the pin's spell rows): AoE, Blink, wards, Mana Shield, Frost Blast, buffs
    arcane_explosion = { { 1449, 8437, 8438, 8439, 10201, 10202 }, 390, 0, "spell" },
    flamestrike = { { 2120, 2121, 8422, 8423, 10215, 10216 }, 990, 0, "spell" },
    blast_wave = { { 11113, 13018, 13019, 13020, 13021 }, 545, 45, "spell" },
    blink = { { 1953 }, 0.35, 15, "spell" },
    mana_shield = { { 1463, 8494, 8495, 10191, 10192, 10193 }, 140, 0, "spell" },
    fire_ward = { { 543, 8457, 8458, 10223, 10225 }, 320, 30, "spell" },
    frost_ward = { { 6143, 8461, 8462, 10177, 28609 }, 320, 30, "spell" },
    frost_blast = { { 1326053, 1326054, 1326055 }, 90, 0, "spell" },
    polymorph = { { 118, 12824, 12825, 12826 }, 150, 0, "spell" },
    arcane_intellect = { { 1459, 1460, 1461, 10156, 10157 }, 1510, 0, "spell" },
    dampen_magic = { { 604, 8450, 8451, 10173, 10174 }, 500, 0, "spell" },
    amplify_magic = { { 1008, 8455, 10169, 10170 }, 450, 0, "spell" },
    -- the armors (fix round 1, review finding 4): one up at a time
    mage_armor = { { 6117, 22782, 22783 }, 490, 0, "spell" },
    ice_armor = { { 7302, 7320, 10219, 10220 }, 500, 0, "spell" },
    frost_armor = { { 168, 7300, 7301 }, 170, 0, "spell" },
}

local function idsOf(a)
    local out = { a.id }
    for _, id in ipairs(type(a.copy) == "table" and a.copy or { a.copy }) do
        out[#out + 1] = id
    end
    return out
end

-- `buff` with the keys in `up` up, each { up, stack }.
local function buffs(up)
    return setmetatable({}, {
        __index = function(_, k)
            local n = up[k]
            return { up = n ~= nil, stack = n or 0, remains = n and 10 or 0 }
        end,
    })
end

local function near(x)
    return math.floor(x * 10000 + 0.5) / 10000
end

describe("Forever Mage", function()
    local w

    before_each(function()
        w = ld.load(nil, FILE, "MAGE")
    end)

    -- Magister's Regalia 5-piece / Sorcerer's Regalia reissue 4-piece (sets 181 / 1671, the bonus spell 450527, read by the worn pieces): a cast
    -- may restore 450554's 200 mana (wowsims items_sets.go suddenInsightMana, a 5% roll at a damage cast's completion;
    -- the kit rolls on every mana cast, wider and fail-safe: Mage.lua's insight). A chance
    -- (owner L1397, ledger L2251): the belief's `now` only may gain it, on the top (L1852 (a)); the sim's `handler` books
    -- nothing; a cast that costs no mana never rolls (no Evocation or cooldowns).
    it("lets Sudden Insight's 200 mana be a chance gain on every mana cast, and on no other", function()
        -- rolls a cast's `now` declares: Arcane Missiles' own cast and each missile (wowsims arcane_missiles.go: every
        -- missile is a tickSpell.Cast and rolls); the rank unread, the most (5 missiles); its `now_finish` the last
        -- missile again, at the channel's end (a fact inside the channel may have cut the cast's lift)
        local ROLLS = { arcane_missiles = 6 }
        local rolls, others = {}, {}
        for key, a in pairs(w.abilities) do
            if type(key) == "string" and a.spendType == "mana" and a.id then
                rolls[#rolls + 1] = key
            end
        end
        for _, k in ipairs({ "evocation", "arcane_power", "presence_of_mind", "combustion", "cold_snap" }) do
            others[#others + 1] = k
        end
        assert.is_true(#rolls > 20, #rolls)
        local n = 0
        for _, keys in ipairs({ rolls, others }) do
            for _, key in ipairs(keys) do
                local rolling = w.abilities[key].spendType == "mana"
                for _, bonus in ipairs({ "magisters_regalia_5pc", "sorcerers_regalia_4pc" }) do
                    for _, worn in ipairs({ 0, 1 }) do
                        for _, field in ipairs({ "now", "now_finish", "handler" }) do
                            local f = w.abilities[key][field]
                            if f then
                                local env = ld.env(w)
                                env.may = {}
                                if field ~= "handler" then -- the belief's verb (Families/Now.lua); the sim's has none
                                    function env.mayGain(m, resource)
                                        table.insert(env.may, { m, resource })
                                    end
                                end
                                env.set_bonus = setmetatable({}, {
                                    __index = function(_, k)
                                        return k == bonus and worn or 0
                                    end,
                                })
                                ld.run(f, env)
                                local times = field == "now" and ROLLS[key] or 1
                                local want = (field ~= "handler" and worn == 1 and rolling)
                                        and { { 200 * times, "mana" } }
                                    or {}
                                assert.are.same(want, env.may, key .. " " .. field .. " " .. bonus .. " " .. worn)
                            end
                        end
                    end
                end
                assert.is_true(not rolling or type(w.abilities[key].now) == "function", key)
                n = n + 1
            end
        end
        assert.are.equal(#rolls + #others, n) -- every key checked (no constructor truncation)
        assert.are.equal("function", type(w.abilities.arcane_missiles.now_finish))
        -- a known rank: Arcane Missiles rank 1 fires 3 missiles (3 s, a missile a second)
        w.game.known[5143] = true
        local env = ld.env(w)
        env.may = {}
        function env.mayGain(m, resource)
            table.insert(env.may, { m, resource })
        end
        env.set_bonus = setmetatable({ sorcerers_regalia_4pc = 1 }, {
            __index = function()
                return 0
            end,
        })
        ld.run(w.abilities.arcane_missiles.now, env)
        assert.are.same({ { 800, "mana" } }, env.may)
        local worn = {}
        for _, g in ipairs(w.gear) do
            worn[g[1]] = g
        end
        assert.are.same({ 9, 9 }, { #worn.sorcerers_regalia, #worn.magisters_regalia }) -- the key and eight pieces
        assert.are.same({ 226929, 226936, 16682, 16689 }, {
            worn.sorcerers_regalia[2],
            worn.sorcerers_regalia[9],
            worn.magisters_regalia[2],
            worn.magisters_regalia[9],
        })
    end)

    -- The stat split (L971, accuracy-085 item 4), worked example 3: Arcane Intellect needs no part. Intellect moves the
    -- maximum mana, which is plain in combat (the UnitPowerMax hybrid answers the client's: Game/API/Facade.lua), and no
    -- pack reads Intellect itself (UnitStat 4).
    it("declares no Intellect part: the maximum mana in combat is the client's plain read (L971)", function()
        for key, a in pairs(w.auras) do
            assert.is_nil(type(a.stats) == "table" and a.stats[4] or nil, key)
            assert.is_nil(type(a.statsPct) == "table" and a.statsPct[4] or nil, key)
        end
        local headless = require("Game.harness.headless")
        local mw = require("Forever.helpers.mage_world")
        local H = headless.new({ character = mw.Frost.character(), pack = mw.Frost.PACK })
        assert.are.same({}, H.loadErrors)
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        local max0 = H.Hekili.Client.UnitPowerMax("player", 0)
        H.ctl.powerMax[0] = max0 + 300 -- Arcane Intellect lands in combat
        assert.are.equal(max0 + 300, H.Hekili.Client.UnitPowerMax("player", 0))
    end)

    it("declares Arcane, Fire and Frost on trees 1, 2 and 3 with their wowsims.com packs", function()
        assert.are.equal("MAGE", w.class)
        local out = {}
        for _, s in ipairs(w.def.specs) do
            out[#out + 1] = { s.key, s.tree, s.role, s.ranged, s.unsupported or false, s.package or false }
        end
        assert.are.same({
            { "arcane", 1, "attack", true, false, "Arcane (wowsims.com)" },
            { "fire", 2, "attack", true, false, "Fire (wowsims.com)" },
            { "frost", 3, "attack", true, false, "Frost (wowsims.com)" },
        }, out)
        assert.is_nil(w.options)
    end)

    it("registers the kit with the DB2's ranks, top-rank costs, cooldowns and GCDs", function()
        local n = 0
        for key, a in pairs(w.abilities) do
            n = n + 1
            local want = assert(KIT[key], "unexpected ability " .. key)
            local ids = want[1]
            for _, id in ipairs(ids) do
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
        assert.are.equal(37, n)
        for _, key in ipairs({ "arcane_power", "presence_of_mind", "combustion", "cold_snap" }) do
            assert.are.equal("cooldowns", w.abilities[key].toggle, key)
        end
        assert.are.equal("defensives", w.abilities.ice_block.toggle)
    end)

    it("places every talent in its tree (Forever's)", function()
        local n = { [0] = 0, 0, 0, 0 }
        for _, t in pairs(w.talents) do
            n[t[1]] = n[t[1]] + 1
        end
        assert.are.same({ [0] = 0, 18, 17, 18 }, n) -- Forever's tree (trees/mage.json)
        assert.are.same({ 1, 400588, 2 }, w.talents.missile_barrage)
        assert.are.same({ 2, 400624, 1 }, w.talents.heating_up)
    end)

    it(
        "declares mana as wowsims's logs measure it per spec, base 1213, and Evocation's spirit x 16 while up",
        function()
            assert.are.same({ 0 }, w.order)
            local r, e = w.resources[0], ld.env(w)
            local function seed(key)
                w.state.spec = { [key] = true } -- the pack's functions read state.spec (the file's `spec` is the class)
                return { ld.run(r.meta.fsr.spirit, e), ld.run(r.meta.fsr.mp5, e), ld.run(r.meta.fsr.share, e) or 0 }
            end
            assert.are.same({ 0, 29.13, 0 }, seed("arcane"))
            assert.are.same({ 14.57, 14.56, 0 }, seed("fire")) -- no armor up, no talent: none while casting
            -- the static share (L961): the armor believed up (Mage Armor 50% on every rank, the pin's aura 134; Ice
            -- and Frost Armor none) + Arcane Meditation's rank (17/33/50%, wowsims's curve), never the spec
            local function shares(armor)
                e.buff = buffs(armor and { [armor] = 1 } or {})
                local out = {}
                for rank = 0, 3 do
                    e.talent.arcane_meditation = { rank = rank }
                    out[#out + 1] = ld.run(r.meta.fsr.share, e)
                end
                return out
            end
            assert.are.same({ 0.5, 0.17 + 0.5, 0.33 + 0.5, 1 }, shares("mage_armor"))
            assert.are.same({ 0, 0.17, 0.33, 0.5 }, shares("ice_armor"))
            assert.are.same({ 0, 0.17, 0.33, 0.5 }, shares("frost_armor"))
            assert.are.same({ 0, 0.17, 0.33, 0.5 }, shares(nil))
            assert.are.equal(1213, r.meta.base)
            assert.are.same({ aura = "evocation", spirit = 16, share = 1 }, r.models.evocation) -- DB2 12051: 110, 134
            -- B2: the armor is no regen entry (one would end the out-of-combat read's calibration: Resources.lua
            -- readAt); the static share reads it at the combat start and after our own cast (I.ShareRead)
            assert.is_nil(r.models.mage_armor)
        end
    )

    it(
        "channels Arcane Missiles (5 s, a missile a second; 2.5 s and 0.5 s under Missile Barrage) and Evocation",
        function()
            local am, evo = w.abilities.arcane_missiles, w.abilities.evocation
            assert.are.same({ true, true }, { am.channeled, evo.channeled })
            w.game.known[25345] = true
            local e = ld.env(w)
            e.haste = 1
            assert.are.same({ 5, 1 }, { ld.run(am.cast, e), ld.run(am.tick_time, e) })
            e.buff = buffs({ missile_barrage = 1 })
            assert.are.same({ 2.5, 0.5 }, { ld.run(am.cast, e), ld.run(am.tick_time, e) })
            w.game.known[25345], w.game.known[5143] = false, true
            assert.are.equal(1.5, ld.run(am.cast, e)) -- rank 1's 3 s, halved
            assert.are.same({ 8, 1 }, { evo.cast, evo.tick_time })
            for _, field in ipairs({ "now", "start" }) do
                e = ld.env(w)
                ld.run(evo[field], e)
                assert.are.same({ "evocation" }, e.applied, field)
            end
            assert.is_nil(evo.handler) -- a channel's handler never runs in Hekili's simulation
        end
    )

    it("prices Arcane Blast at 15% of base mana, +100% a charge, and each cast adds a charge", function()
        local ab = w.abilities.arcane_blast
        local out = {}
        for n = 0, 4 do
            local e = ld.env(w)
            e.buff = buffs(n > 0 and { arcane_blast = n } or {})
            out[#out + 1] = near(ld.run(ab.spend, e))
        end
        -- the fraction as declared; +100% a charge (hotfix 113554, wowsims 5508974417) is a per-stack cost modifier
        assert.are.same({ 0.15, 0.15, 0.15, 0.15, 0.15 }, out)
        assert.is_true(ab.spendBase) -- every one a fraction of base
        -- 18 s from the first charge, never refreshed (hotfix 113554, wowsims 5508974417; the DB2 70707 says 15 s)
        assert.are.same(
            { 400573, 18, 4 },
            { w.auras.arcane_blast.id, w.auras.arcane_blast.duration, w.auras.arcane_blast.max_stack }
        )
        for _, field in ipairs({ "now", "handler" }) do
            for _, n in ipairs({ 0, 2 }) do
                local e = ld.env(w)
                e.buff = buffs(n > 0 and { arcane_blast = n } or {}) -- a charge up has 10 s left
                function e.addStack(key, duration)
                    table.insert(e.added, { key, duration or "full" })
                end
                ld.run(ab[field], e)
                assert.are.same(
                    { { { "arcane_blast", n > 0 and 10 or "full" } }, { "presence_of_mind" } },
                    { e.added, e.removed },
                    field
                )
            end
        end
    end)

    it(
        "times the hard casts: Presence of Mind instant, Heating Up -25% a stack, Improved Fireball and Frostbolt",
        function()
            local A = w.abilities
            w.game.known[25306], w.game.known[25304] = true, true
            local e = ld.env(w)
            e.haste = 1
            assert.are.same({ 1.5, 3.5, 3, 3.5, 1.5, 6, 3 }, { -- Arcane Blast 1.5 s (ruling M9: wowsims's data)
                ld.run(A.arcane_blast.cast, e),
                ld.run(A.arcane_wrath.cast, e),
                ld.run(A.frostbolt.cast, e),
                ld.run(A.fireball.cast, e),
                ld.run(A.scorch.cast, e),
                ld.run(A.pyroblast.cast, e),
                ld.run(A.frostfire_bolt.cast, e),
            })
            local pyro = {}
            for n = 1, 3 do
                e.buff = buffs({ heating_up = n })
                pyro[#pyro + 1] = ld.run(A.pyroblast.cast, e)
            end
            assert.are.same({ 4.5, 3, 1.5 }, pyro)
            e.buff = buffs({})
            e.talent.improved_fireball = { rank = 5 }
            e.talent.improved_frostbolt = { rank = 3 }
            assert.are.same({ 3, 2.7 }, { near(ld.run(A.fireball.cast, e)), near(ld.run(A.frostbolt.cast, e)) })
            assert.are.equal(3, near(ld.run(A.arcane_wrath.cast, e))) -- Accelerant on Arcane Wrath too (wowsims)
            e.haste = 0.8
            assert.are.equal(2.4, near(ld.run(A.fireball.cast, e)))
            e.buff = buffs({ presence_of_mind = 1 })
            for _, key in ipairs({ "arcane_blast", "arcane_wrath", "frostbolt", "fireball", "scorch", "pyroblast" }) do
                assert.are.equal(0, ld.run(A[key].cast, e), key)
            end
        end
    )

    it("stacks Fire Vulnerability on the target from Scorch under Improved Scorch, to 5", function()
        local s = w.abilities.scorch
        for _, field in ipairs({ "now", "handler" }) do
            local e = ld.env(w)
            e.min = math.min
            ld.run(s[field], e)
            assert.are.same({}, e.applied, field) -- no talent: none
            e.talent.improved_scorch = { rank = 3 }
            e.debuff = buffs({ fire_vulnerability = 2 })
            ld.run(s[field], e)
            assert.are.same({ { "fire_vulnerability" }, 3 }, { e.applied, e.stacks.fire_vulnerability }, field)
            e.debuff = buffs({ fire_vulnerability = 5 })
            ld.run(s[field], e)
            assert.are.equal(5, e.stacks.fire_vulnerability, field)
        end
        local a = w.auras.fire_vulnerability
        assert.are.same({ 22959, 30, 5 }, { a.id, a.duration, a.max_stack })
    end)

    it("follows the ids the client shows: Fingers of Frost's 400670, Combustion's 28682 (audit A1, B1)", function()
        local f = w.auras.fingers_of_frost
        assert.are.same({ 400669, 15, 2 }, { f.id, f.duration, f.max_stack })
        assert.are.same({ 400670 }, f.copy)
        local c = w.auras.combustion
        assert.are.same({ 11129, 3600, 1 }, { c.id, c.duration, c.max_stack })
        assert.are.same({ 28682 }, c.copy) -- the CDM item links 28682 only: its loss ends the belief's aura
    end)

    it("registers the armor family on the pin's ranks (audit B2), each its own key", function()
        local want = {
            mage_armor = { 6117, { 22782, 22783 } },
            ice_armor = { 7302, { 7320, 10219, 10220 } },
            frost_armor = { 168, { 7300, 7301 } },
        }
        for key, d in pairs(want) do
            local a = w.auras[key]
            assert.are.same({ d[1], d[2], 1800, 1 }, { a.id, a.copy, a.duration, a.max_stack }, key)
        end
    end)

    -- Audit C4: removeStack is a `now` verb, so Fire Blast's belief spends a Fingers of Frost charge at the cast too.
    it("spends a Fingers of Frost charge at a Fire Blast in the belief's now and the simulation's handler", function()
        for _, field in ipairs({ "now", "handler" }) do
            local e = ld.env(w)
            e.buff = setmetatable({}, {
                __index = function(_, k)
                    return { up = k == "fingers_of_frost", remains = 10, stack = 2 }
                end,
            })
            ld.run(w.abilities.fire_blast[field], e)
            assert.are.same({ "fingers_of_frost" }, e.removed, field)
        end
    end)

    -- Audit B7/C7: Master of Elements (wowsims talents_fire.go registerMasterOfElements): a Fire or Frost damage cast's
    -- crit refunds 10% a rank of its base cost; the belief sees it through the cast's own crit (`onCrit`).
    it("refunds Master of Elements' share of the base cost at a Fire or Frost cast's own crit", function()
        local top = {
            fireball = 410,
            scorch = 150,
            pyroblast = 440,
            fire_blast = 340,
            frostbolt = 290,
            frostfire_bolt = 370,
        }
        for key, cost in pairs(top) do
            local a = w.abilities[key]
            assert.are.equal("function", type(a.onCrit), key)
            local ids = KIT[key][1]
            for _, id in ipairs(ids) do
                w.game.known[id] = false
            end
            w.game.known[ids[#ids]] = true
            local e = ld.env(w)
            ld.run(a.onCrit, e)
            assert.are.same({}, e.gained, key) -- no talent: nothing
            e = ld.env(w)
            e.talent = setmetatable({}, {
                __index = function(_, k)
                    return { rank = k == "master_of_elements" and 3 or 0 }
                end,
            })
            ld.run(a.onCrit, e)
            assert.are.same({ { near(0.3 * cost), "mana" } }, { { near(e.gained[1][1]), e.gained[1][2] } }, key) -- 30% at 3/3
        end
        for _, key in ipairs({ "arcane_blast", "arcane_missiles", "arcane_wrath" }) do
            assert.is_nil(w.abilities[key].onCrit, key) -- Arcane: not Fire or Frost
        end
    end)

    it("spends Heating Up on a Pyroblast unless Presence of Mind made it instant", function()
        local p = w.abilities.pyroblast
        for _, field in ipairs({ "now", "handler" }) do
            local e = ld.env(w)
            ld.run(p[field], e)
            assert.are.same({ "heating_up", "presence_of_mind" }, e.removed, field)
            e = ld.env(w)
            e.buff = buffs({ presence_of_mind = 1, heating_up = 3 })
            ld.run(p[field], e)
            assert.are.same({ "presence_of_mind" }, e.removed, field)
        end
    end)

    it("spends a Fingers of Frost charge on each damage spell's cast in the simulation, none in the belief", function()
        -- wowsims talents_frost.go: every damage spell cast spends one, a channel aside; the belief's are the aura walk's
        for _, key in ipairs({
            "arcane_blast",
            "arcane_wrath",
            "frostbolt",
            "fireball",
            "scorch",
            "pyroblast",
            "fire_blast",
            "frostfire_bolt",
        }) do
            local a = w.abilities[key]
            local e = ld.env(w)
            e.buff = buffs({ fingers_of_frost = 2 })
            ld.run(a.handler, e)
            assert.is_truthy(table.concat(e.removed, " "):find("fingers_of_frost", 1, true), key)
            e = ld.env(w)
            ld.run(a.handler, e) -- none up: none spent
            assert.is_falsy(table.concat(e.removed, " "):find("fingers_of_frost", 1, true), key)
            if a.now and key ~= "fire_blast" then -- Fire Blast's `now` spends it (audit C4: below)
                e = ld.env(w)
                e.buff = buffs({ fingers_of_frost = 2 })
                ld.run(a.now, e)
                assert.is_falsy(table.concat(e.removed, " "):find("fingers_of_frost", 1, true), key)
            end
        end
    end)

    it(
        "casts Frostfire Bolt 0.1 s faster a rank of Improved Fireball, and prices it and Frostbolt less Frost Channeling",
        function()
            local f = w.abilities.frostfire_bolt
            local e = ld.env(w)
            e.haste = 1
            e.talent.improved_fireball = { rank = 5 }
            assert.are.equal(2.5, ld.run(f.cast, e)) -- wowsims's FFB log: 2.5 s unhasted
            w.game.known[1237313], w.game.known[10181] = true, true
            e.talent.frost_channeling = { rank = 3 }
            assert.are.same({ 314.5, 221 }, { ld.run(f.spend, e), ld.run(w.abilities.frostbolt.spend, e) }) -- 370, 260 x 0.85
            w.game.known[1237313], w.game.known[10181] = false, false
        end
    )

    -- Manaflare Regalia (set 2098, wowsims sim/mage/items.go:139-177; the Arcane Fire build's raid gear wears five):
    -- the 3-piece 1301013 takes 5 s off Counterspell's cooldown, the 5-piece 1301488 60 s off Arcane Power's (the
    -- mage_arcane_fire log casts it at 16.50 and 138.00)
    it("shortens Counterspell's cooldown 5 s at three Manaflare Regalia pieces, Arcane Power's 60 s at five", function()
        local e, out = ld.env(w), {}
        for _, worn in ipairs({
            {},
            { manaflare_regalia_3pc = 1 },
            { manaflare_regalia_3pc = 1, manaflare_regalia_5pc = 1 },
        }) do
            e.set_bonus = setmetatable(worn, {
                __index = function()
                    return 0
                end,
            })
            out[#out + 1] =
                { ld.run(w.abilities.counterspell.cooldown, e), ld.run(w.abilities.arcane_power.cooldown, e) }
        end
        assert.are.same({ { 30, 180 }, { 25, 180 }, { 25, 120 } }, out)
        local worn = {}
        for _, g in ipairs(w.gear) do
            worn[g[1]] = g
        end
        -- the key and the ten pieces of db.json setId 2098 (273904-273907, 280450-280455)
        assert.are.same(
            { 11, 273904, 280455 },
            { #worn.manaflare_regalia, worn.manaflare_regalia[2], worn.manaflare_regalia[11] }
        )
    end)

    it("shortens Fire Blast's cooldown 1 s a rank of Wake of Fire, 2 s at most", function()
        local cd, e, out = w.abilities.fire_blast.cooldown, ld.env(w), {}
        for rank = 0, 3 do
            e.talent.wake_of_fire = { rank = rank }
            out[#out + 1] = ld.run(cd, e)
        end
        assert.are.same({ 8, 7, 6, 6 }, out)
    end)

    it("declares Clearcasting, Missile Barrage and Arcane Power as cost modifiers on the DB2 masks' spells", function()
        local by = {}
        for _, m in ipairs(w.costMods) do
            local spells = {}
            for _, id in ipairs(m.spells) do
                spells[#spells + 1] = id
            end
            table.sort(spells)
            by[m.aura .. (m.unless and (" unless " .. m.unless) or "")] = { m.pct, m.charges or false, spells }
        end
        assert.are.same({
            -- Frost's too: Blizzard, Cone of Cold, Frost Nova, Ice Lance (the mask's bits 7, 9, 6, 17)
            clearcasting = {
                -1,
                1,
                {
                    10,
                    116,
                    120,
                    122,
                    133,
                    1449,
                    2120,
                    2136,
                    2948,
                    11113,
                    11366,
                    400574,
                    401502,
                    1312002,
                    1326053,
                    1326079,
                },
            },
            ["clearcasting unless missile_barrage"] = { -1, 1, { 5143 } },
            missile_barrage = { -1, 1, { 5143 } },
            -- Arcane Wrath too: wowsims's mask (0x9000 of word 1 covers its 0x8000), its log's 513.5 = 395 x 1.3
            arcane_blast = { 1, false, { 400574 } },
            arcane_power = {
                0.3,
                false,
                { 116, 133, 1449, 2120, 2136, 2948, 5143, 11113, 11366, 400574, 401502, 1326053, 1326079 },
            },
        }, by)
    end)

    it("refuses each spell while an interrupt has its school locked out", function()
        local SCHOOL = {
            arcane_blast = "arcane",
            arcane_missiles = "arcane",
            arcane_wrath = "arcane",
            evocation = "arcane",
            counterspell = "arcane",
            frostbolt = "frost",
            fireball = "fire",
            scorch = "fire",
            pyroblast = "fire",
            fire_blast = "fire",
        }
        for key, school in pairs(SCHOOL) do
            local e = ld.env(w)
            assert.is_true((ld.run(w.abilities[key].usable, e)), key)
            e["locked_out_" .. school] = true
            assert.is_false((ld.run(w.abilities[key].usable, e)), key)
        end
        for _, school in ipairs({ "fire", "frost" }) do
            local e = ld.env(w)
            e["locked_out_" .. school] = true
            assert.is_false((ld.run(w.abilities.frostfire_bolt.usable, e)), school)
        end
    end)

    it("counts Presence of Mind and Combustion on one category cooldown, and interrupts with Counterspell", function()
        for _, case in ipairs({ { "presence_of_mind", "combustion" }, { "combustion", "presence_of_mind" } }) do
            for _, field in ipairs({ "now", "handler" }) do
                local e = ld.env(w)
                ld.run(w.abilities[case[1]][field], e)
                assert.are.same({ { { case[2], 180 } }, { case[1] } }, { e.cooldowns, e.applied }, case[1] .. field)
            end
        end
        local cs, called = w.abilities.counterspell, false
        local e = ld.env(w)
        e.interrupt = function()
            called = true
        end
        ld.run(cs.handler, e)
        assert.are.same({ true, "casting" }, { called, cs.debuff })
    end)
end)

-- Through the real engine (headless.lua): a Mage who knows the whole kit.
describe("Forever Mage through the engine", function()
    local function character()
        local w = ld.load(nil, FILE, "MAGE")
        local known = {}
        for _, a in pairs(w.abilities) do
            for _, id in ipairs(idsOf(a)) do
                known[#known + 1] = id
            end
        end
        return {
            class = "MAGE",
            classID = 8,
            specID = 1485,
            level = 60,
            known = known,
            talents = {},
            power = { type = 0, token = "MANA", max = 6000, value = 6000 },
            speed = { 3 },
        },
            w
    end

    it(
        "loads the kit on our spec ids and runs every declared `now` in VirtualState's context without an error",
        function()
            local H = headless.new({ character = character() })
            assert.are.same({}, H.loadErrors)
            local specs = H.Hekili.Class.specs
            assert.are.same(
                { "arcane", "fire", "frost", false },
                { specs[100081].key, specs[100082].key, specs[100083].key, specs[100083].unsupported or false }
            )
            local _, w = character()
            local I = H.ns.VirtualStateInternal
            local runs0, t, n, landings = I.nowRuns, H.ctl.now, 0, 0
            for _, a in pairs(w.abilities) do
                if a.now then
                    t, n = t + 1, n + 1
                    landings = landings + (a.now_impact and 1 or 0) -- lands at the cast: no range is known here
                    H.ctl.now = t
                    H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. n, a.id)
                    assert.is_true(headless.cycle(H, t + 0.1))
                    H.ns.VirtualState.Drain(t + 0.1) -- no priority yet: Hekili.Update idles before its drain
                end
            end
            assert.are.equal(2, landings) -- Frostbolt, Frost Blast
            assert.are.same({ 0, n + landings }, { I.nowErrors, I.nowRuns - runs0 }, tostring(I.nowError))
            assert.are.same({}, H.errors)
        end
    )

    -- (ledger L1415 as reworded L1418, part a) Fireball's and Pyroblast's DoTs are tick schedules the belief composes
    -- (wowsims pin spelldata: Fireball 2 s ticks over 4/6/8 s by rank, Pyroblast 3 s over 12 s), so a tick's crit row
    -- is a candidate beside a direct ticket (Events/Tickets.lua T.Divergent) and never reads as a cast's own crit.
    it("composes Fireball's and Pyroblast's DoT tick schedules in the belief", function()
        local H = headless.new({ character = character() })
        local I = H.ns.VirtualStateInternal
        local out = {}
        for _, id in ipairs({ 25306, 18809 }) do
            local a = I.ab.bySpell[id]
            local period, count = I.Expect.Tick(a)
            out[#out + 1] = { I.ab.ticking[a], period, count }
        end
        assert.are.same({ { true, 2, 4 }, { true, 3, 4 } }, out)
    end)

    -- The belief's charges and their price at the cast, in both layers: `spendBase` prices every declared fraction of
    -- base, the 1.2 at 4 charges included (central fix 22, gap BB).
    it("counts Arcane Blast's charges in the belief and the simulation, four at most, each pricing the next", function()
        local H = headless.new({ character = character() })
        local I, VS, S = H.ns.VirtualStateInternal, H.ns.VirtualState, H.Hekili.State
        local a, out = I.ab.bySpell[400574], {}
        for k = 1, 5 do
            local t = H.ctl.now + 1
            H.ctl.now = t
            H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. k, 400574)
            assert.is_true(headless.cycle(H, t + 0.1))
            VS.Drain(t + 0.1)
            local _, n = VS.Aura("player", 400573, t + 0.1)
            S.reset("Primary", true)
            out[#out + 1] = { n, S.buff.arcane_blast.stack, I.CostOf(a), S.action.arcane_blast.cost }
        end
        -- each the declared fraction x 1213 to the nearest whole (0.3, 0.45, 0.6, 0.75; CN22: wowsims e4ef929e54 rounds)
        assert.are.same(
            { { 1, 1, 364, 364 }, { 2, 2, 546, 546 }, { 3, 3, 728, 728 }, { 4, 4, 910, 910 }, { 4, 4, 910, 910 } },
            out
        )
        assert.are.same({}, H.errors)
    end)

    -- Audit A1, B1, B2: the belief's registry resolves each copy id to its aura's one record, so a walk or a Cooldown
    -- Manager edge on 400670 / 28682 reads and ends `fingers_of_frost` / `combustion`.
    it("resolves the copy ids to their auras' records in the belief", function()
        local H = headless.new({ character = character() })
        local by = H.ns.VirtualStateInternal.auras.bySpell
        for _, pair in ipairs({ { 400669, 400670 }, { 11129, 28682 }, { 6117, 22783 }, { 7302, 10220 }, { 168, 7301 } }) do
            assert.is_truthy(by[pair[1]], pair[1])
            assert.are.equal(by[pair[1]], by[pair[2]], pair[2])
        end
    end)

    -- CN11 parity: the cost modifier's `unless`, in the belief and the simulation alike (the kit's split Clearcasting).
    for _, case in ipairs({
        { 5143, "arcane_missiles", true, { 0, 0, true, false } },
        { 5143, "arcane_missiles", false, { 0, 0, false, false } },
        { 400574, "arcane_blast", true, { 0, 0, false, true } },
        { 400574, "arcane_blast", false, { 0, 0, false, false } },
    }) do
        local id, key, barrage, want = case[1], case[2], case[3], case[4]
        it(
            "agrees on "
                .. key
                .. "'s price and spent charges with Clearcasting up, Missile Barrage "
                .. (barrage and "up" or "down"),
            function()
                local H = headless.new({ character = character() })
                local I, VS, S = H.ns.VirtualStateInternal, H.ns.VirtualState, H.Hekili.State
                local t = H.ctl.now + 1
                H.ctl.now = t
                assert.is_true(headless.cycle(H, t)) -- the rebuild's player aura walk first (the client lists none)
                VS.Drain(t)
                I.AuraModel(1, I.auras.bySpell[12536], t, t + 15, 1, t, nil, false)
                if barrage then
                    I.AuraModel(1, I.auras.bySpell[400589], t, t + 15, 1, t, nil, false)
                end
                assert.is_true(headless.cycle(H, t + 0.05))
                VS.Drain(t + 0.05)
                S.reset("Primary", true)
                S.applyBuff("clearcasting") -- the same procs in the simulation (it reads none from the belief)
                if barrage then
                    S.applyBuff("missile_barrage")
                end
                assert.are.same({ true, barrage }, { S.buff.clearcasting.up, S.buff.missile_barrage.up })
                assert.are.same(
                    { true, barrage },
                    { VS.Aura("player", 12536, t + 0.05) ~= nil, VS.Aura("player", 400589, t + 0.05) ~= nil }
                )
                local belief, sim = { I.CostOf(I.ab.bySpell[id]) }, { S.action[key].cost }
                H.ns.spendResources(key) -- the simulation's cast
                sim[2], sim[3] = S.buff.clearcasting.up, S.buff.missile_barrage.up
                H.ctl.now = t + 1
                H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", id) -- the belief's
                assert.is_true(headless.cycle(H, t + 1.1))
                VS.Drain(t + 1.1)
                belief[2] = VS.Aura("player", 12536, t + 1.1) ~= nil
                belief[3] = VS.Aura("player", 400589, t + 1.1) ~= nil
                assert.are.same({ want[1], want[3], want[4] }, belief)
                assert.are.same({ want[2], want[3], want[4] }, sim)
                assert.are.same({}, H.errors)
            end
        )
    end

    -- CN11 price parity on a cost that is not free: a test-only Arcane Power held by Missile Barrage (no pack's rule).
    it("prices a non-free modifier with `unless` alike in both layers, its aura down and up", function()
        local H = headless.new({ character = character() })
        local list = H.ns.raceMods.costMods
        for i, m in ipairs(list) do
            if m.aura == "arcane_power" then
                list[i] = { aura = "arcane_power", pct = 0.3, spells = { 400574 }, unless = "missile_barrage" }
            end
        end
        H.ns.BuildTracked()
        local I, VS, S = H.ns.VirtualStateInternal, H.ns.VirtualState, H.Hekili.State
        local a = I.ab.bySpell[400574]
        local t = H.ctl.now + 1
        H.ctl.now = t
        assert.is_true(headless.cycle(H, t)) -- the rebuild's player aura walk first (the client lists none)
        VS.Drain(t)
        local out = {}
        for _, barrage in ipairs({ false, true }) do
            I.AuraModel(1, I.auras.bySpell[12042], t, t + 15, 1, t, nil, false)
            if barrage then
                I.AuraModel(1, I.auras.bySpell[400589], t, t + 15, 1, t, nil, false)
            end
            S.reset("Primary", true)
            S.applyBuff("arcane_power")
            if barrage then
                S.applyBuff("missile_barrage")
            end
            out[#out + 1] = { I.CostOf(a), S.action.arcane_blast.cost }
        end
        -- under 1 mana apart, not equal: on the stock kit too, Arcane Power's +30% on Arcane Blast's fraction-of-base
        -- cost prices 235.3 in the belief and 236 in the simulation (rounding order; reported in CN11, not `unless`)
        assert.is_true(math.abs(out[1][1] - out[1][2]) < 1, out[1][1] .. " vs " .. out[1][2])
        assert.are.equal(out[2][1], out[2][2])
        assert.is_true(out[1][1] > out[2][1], "Arcane Power prices Arcane Blast only while Missile Barrage is down")
        assert.are.same({}, H.errors)
    end)
end)

-- The priorities: the wowsims.com packs (generated from wowsims/forever's APLs by `make wowsims-packs`).
describe("Forever Mage priorities", function()
    it("#puc keeps the class file's generated blocks in step with APLs/, each spec's package its pack", function()
        local mp = assert(loadfile("tools/make_pack.lua"))("lib")
        local f = assert(io.open(FILE))
        local src = f:read("*a")
        f:close()
        assert.are.equal(src, (mp.sync(src, mp.load("mage"))))
        local cls, names = ld.load(nil, FILE, "MAGE"), {}
        for _, sp in ipairs(cls.def.specs) do
            names[#names + 1] = sp.package or "none"
        end
        assert.are.same({ "Arcane (wowsims.com)", "Fire (wowsims.com)", "Frost (wowsims.com)" }, names)
    end)

    it("starts combat with Polymorph (a hostile target's)", function()
        assert.is_true(ld.load(nil, FILE, "MAGE").abilities.polymorph.startsCombat)
    end)

    it("shares the wards' category cooldown, cheapens Frost Ward by Frost Channeling, and applies the buffs", function()
        local w = ld.load(nil, FILE, "MAGE")
        w.game.known[543], w.game.known[10225], w.game.known[28609] = true, true, true
        local e = ld.env(w)
        e.talent.frost_channeling = { rank = 3 }
        assert.are.equal(320 * 0.85, ld.run(w.abilities.frost_ward.spend, e))
        assert.are.equal(320, ld.run(w.abilities.fire_ward.spend, e))
        for _, k in ipairs({ "fire_ward", "frost_ward", "mana_shield", "blast_wave" }) do
            assert.is_not_nil(w.abilities[k].handler, k)
        end
    end)

    it("casts one armor at a time, Frost Channeling cheapening Ice and Frost Armor (mask bit 19)", function()
        local w = ld.load(nil, FILE, "MAGE")
        w.game.known[22783], w.game.known[10220], w.game.known[7301] = true, true, true
        local e = ld.env(w)
        e.talent.frost_channeling = { rank = 3 }
        assert.are.same({ 490, 500 * 0.85, 170 * 0.85 }, {
            ld.run(w.abilities.mage_armor.spend, e),
            ld.run(w.abilities.ice_armor.spend, e),
            ld.run(w.abilities.frost_armor.spend, e),
        })
        for _, key in ipairs({ "mage_armor", "ice_armor", "frost_armor" }) do
            for _, field in ipairs({ "now", "handler" }) do
                e = ld.env(w)
                ld.run(w.abilities[key][field], e)
                local others = {}
                for _, k in ipairs({ "mage_armor", "ice_armor", "frost_armor" }) do
                    if k ~= key then
                        others[#others + 1] = k
                    end
                end
                assert.are.same({ { key }, others }, { e.applied, e.removed }, key .. " " .. field)
            end
        end
    end)

    it("carries the buff ids the Cooldown Manager links on the new auras", function()
        local w = ld.load(nil, FILE, "MAGE")
        local want = {
            blast_wave = { 11113, 13018, 13019, 13020, 13021 },
            fire_ward = { 543, 8457, 8458, 10223, 10225 },
            frost_ward = { 6143, 8461, 8462, 10177, 28609 },
            mana_shield = { 1463, 8494, 8495, 10191, 10192, 10193 },
            polymorph = { 1320379, 1324187, 1324188, 1324189 },
            ignite = { 412538 },
            frostbite = { 12494 },
            impact_stun = { 12355 },
            improved_blizzard_chill = { 12484 },
            chilled = { 6136 },
            frost_blast = { 1326053, 1326054, 1326055 },
            counterspell_silenced = { 1324401, 1329553 },
            arcane_intellect = { 1459, 1460, 1461, 10156, 10157, 23028 },
            dampen_magic = { 604, 8450, 8451, 10173, 10174 },
            amplify_magic = { 1008, 8455, 10169, 10170 },
        }
        for key, ids in pairs(want) do
            assert.are.same(ids, idsOf(w.auras[key]), key)
        end
    end)

    it("names only registered abilities and auras", function()
        local cls = ld.load(nil, FILE, "MAGE")
        local kinds = { buff = cls.auras, debuff = cls.auras, cooldown = cls.abilities, action = cls.abilities }
        -- Hekili's `all`: Hekili_Shared/Shared/Items.lua's use_items and the mana gem, and the High Order Skyborne race
        -- file's Read Ley Line and Energized, and the racials rule 13 adds (Hekili_Shared/Races/); Robe of the Archmage
        -- and Major Mana Potion (Hekili_Shared/Shared/Consumables.lua, rule 13's autocastOtherCooldowns line)
        local shared = {
            use_items = true,
            mana_gem = true,
            robe_of_the_archmage = true,
            major_mana_potion = true, -- the Arcane Fire build's resource potion (Consumables.lua, rule 13's line)
            call_action_list = true,
            read_ley_line = true,
            energized = true,
            eureka = true,
            blood_fury = true,
            berserking = true,
            shatter_curse = true, -- x4-racials: the Orc's, every pack
        }
        local pe = require("Forever.helpers.pack_entries") -- a sequence's members walked too
        for _, p in ipairs(assert(loadfile("tools/make_pack.lua"))("lists", "mage")) do
            for list, entries in pairs(p.lists) do
                for i, e in ipairs(pe.flat(entries)) do
                    local where = p.name .. " " .. list .. " " .. i
                    assert.is_true(
                        cls.abilities[e.action] ~= nil or shared[e.action] or pe.LINE[e.action] or pe.SHARED[e.action],
                        where
                    )
                    for kind, key in (e.criteria or ""):gmatch("(%a+)%.([%w_]+)") do
                        if kinds[kind] then
                            assert.is_true(kinds[kind][key] ~= nil or shared[key], where .. ": " .. key)
                        end
                    end
                end
            end
        end
    end)
end)
