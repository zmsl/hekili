-- tests/Forever/target_if_classes_spec.lua (lane TIF-E, fix 1): what a class pack's abilities and names say of the
-- current target alone, and so must never draw a target swap by a Target Condition. Each class file in a headless
-- instance (helpers/map_world.lua).
local mw = require("Forever.helpers.map_world")
local headless = require("Game.harness.headless")

-- class = { its ID, the client's spec, a priority, the abilities bound to the current target, some that are not, those that
-- work only on some enemies (a creature type, mana, a weapon, a magic effect), those for no single enemy (by the DB2's
-- implicit targets: around the caster, a cone, a spot on the ground, the caster) }
local CLASSES = {
    Druid = {
        11,
        1483,
        "Feral",
        { "rip", "ferocious_bite", "feral_charge_interrupt" },
        { "rake", "moonfire" },
        { "hibernate", "soothe_animal" },
        { "challenging_roar", "demoralizing_roar", "hurricane", "war_stomp", "barkskin" },
    },
    Hunter = {
        3,
        1484,
        "Survival",
        {},
        { "serpent_sting", "mongoose_bite", "hunters_mark" },
        { "scare_beast", "tranquilizing_shot", "viper_sting" },
        { "volley", "explosive_trap", "rapid_fire" },
    },
    Mage = {
        8,
        1485,
        "Frost",
        { "counterspell" },
        { "fire_blast" },
        { "polymorph" },
        { "arcane_explosion", "blast_wave", "blizzard", "cone_of_cold", "flamestrike", "frost_nova" },
    },
    Paladin = {
        2,
        1486,
        "Retribution",
        { "exorcism", "holy_wrath" },
        { "hammer_of_wrath", "judgement" },
        { "turn_undead", "repentance" },
        { "consecration", "swift_judgement", "seal_of_command" },
    },
    Priest = {
        5,
        1487,
        "Shadow",
        {},
        { "shadow_word_pain" },
        { "shackle_undead", "mana_burn", "mind_soothe", "chastise", "dispel_magic" },
        { "holy_nova", "psychic_scream", "renew" },
    },
    Rogue = {
        4,
        1488,
        "Combat",
        { "eviscerate", "expose_armor", "rupture", "slice_and_dice", "death_mark", "kidney_shot", "kick" },
        { "sinister_strike", "riposte" },
        { "sap" },
        { "blade_flurry" },
    },
    Shaman = {
        7,
        1489,
        "Elemental",
        {},
        { "flame_shock", "earth_shock", "lightning_bolt" },
        { "purge" },
        { "fire_nova", "searing_totem" },
    },
    Warlock = {
        9,
        1490,
        "Destruction",
        { "conflagrate" },
        { "immolate", "shadow_bolt", "searing_pain" },
        { "banish", "drain_mana", "subjugate_demon" },
        { "hellfire", "howl_of_terror", "inferno", "rain_of_fire", "life_tap" },
    },
    Warrior = {
        1,
        1491,
        "Arms",
        { "overpower", "charge", "intercept", "pummel", "shield_bash" },
        { "rend", "execute", "revenge", "sunder_armor" },
        { "disarm" },
        {
            "battle_shout",
            "challenging_shout",
            "death_wish",
            "demoralizing_shout",
            "piercing_howl",
            "thunder_clap",
            "whirlwind",
        },
    },
}

local function boot(name, world)
    local c = CLASSES[name]
    if name == "Warrior" then
        return mw.new(world or "A") -- the world's own character
    end
    local char = mw.character(("src/Hekili_%s/%s.lua"):format(name, name), name:upper(), c[1], c[2])
    local pack = c[3] .. " (wowsims.com)"
    return mw.new(world or "A", { character = char, pack = pack }), pack
end

local function barred(H, e)
    return (H.ns.TargetIf.Barred(e, {}))
end

for name, c in pairs(CLASSES) do
    describe("Target Condition, " .. name, function()
        local H, st, abilities
        before_each(function()
            H = boot(name)
            st, abilities = H.Hekili.State, H.Hekili.Class.abilities
        end)

        it("an ability bound to the current target, for some enemies or for no single one draws no swap", function()
            for i = 4, 7 do
                for _, key in ipairs(c[i]) do
                    assert(rawget(abilities, key), key)
                    local want
                    if i ~= 5 then
                        want = false
                    end
                    assert.are.equal(want, barred(H, { action = key, target_if = "target.level<60" }), key)
                end
            end
        end)

        it("no ability's `usable` reads the current target unless it is barred, or asks for its health", function()
            local ABOUT = { debuff = true, dot = true, target = true, combo_points = true }
            for key, a in pairs(abilities) do
                local f = a.funcs.usable
                if type(key) == "string" and f then
                    local read, was = nil, getfenv(f)
                    st.this_action = key
                    setfenv(
                        f,
                        setmetatable({}, {
                            __index = function(_, k)
                                read = read or ABOUT[k] and k
                                if k == "action" then
                                    return setmetatable({}, {
                                        __index = function()
                                            return setmetatable({}, {
                                                __index = function(_, field)
                                                    read = read or field == "in_range" and field
                                                end,
                                            })
                                        end,
                                    })
                                end
                                return st[k]
                            end,
                        })
                    )
                    pcall(f)
                    setfenv(f, was)
                    if read and not a.healthGate then
                        assert.is_false(
                            barred(H, { action = key, target_if = "target.level<60" }),
                            key .. " reads " .. read
                        )
                    end
                end
            end
        end)

        it("combo points are the current target's: no other enemy has them", function()
            if not c[4][1] or name ~= "Druid" and name ~= "Rogue" then
                return
            end
            for _, n in ipairs({ "combo_points", "combo_points.current", "combo_points.deficit" }) do
                assert.are.equal(
                    n,
                    barred(H, { action = c[5][1], target_if = "target.level<60", criteria = n .. "<5" })
                )
            end
            assert.is_nil(barred(H, { action = c[5][1], target_if = "target.level<60", criteria = "energy>50" }))
        end)
    end)
end

-- A Destruction Warlock in combat with `list` as its priority, two mobs up (the second level 59), Immolate on the first,
-- the current target: the Primary queue as text, `mana` left.
local function warlock(world, list, mana)
    local H, pack = boot("Warlock", world)
    if world == "A" then
        H.ctl.combat, H.ctl.auraError.target = true, true
        H.Fire("PLAYER_REGEN_DISABLED")
    end
    H.Hekili.Engine.settings.specs[H.Hekili.State.spec.id].cycle = true
    for _, e in ipairs(list) do
        e.enabled = true
    end
    H.Hekili.DB.profile.packs[pack].lists = { default = list }
    H.Hekili:LoadScripts()
    assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
    for k = 1, 2 do
        mw.plate(H, k)
        H.ctl.inRange["nameplate" .. k] = true
    end
    H.ctl.level.nameplate2 = 59
    mw.target(H, 1)
    local t = H.ctl.now + 0.2
    local function run(n)
        for _ = 1, n do
            t = t + 0.4
            assert.is_true(headless.cycle(H, t))
        end
        assert.are.same({}, H.errors)
        local out, s = H.Hekili.Engine.Output.Primary, {}
        for i = 1, out.count do
            local r = out.recs[i]
            s[i] = r.actionName .. (r.indicator == "cycle" and "@cycle" or "")
        end
        return table.concat(s, " ")
    end
    H.ctl.power[0] = mana or H.ctl.power[0]
    local before = run(4)
    H.ctl.now = t + 0.05
    H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-im", H.Hekili.Class.abilities.immolate.id)
    H.ctl.power[0] = mana or H.ctl.power[0]
    local after = run(6)
    assert.is_true(H.Hekili.State.debuff.immolate.up)
    return after, before
end

for _, world in ipairs({ "A", "C" }) do
    it("Conflagrate is never for a mob that may have no Immolate, world " .. world, function()
        local after = warlock(world, {
            { action = "conflagrate", target_if = "target.level<60" },
            { action = "shadow_bolt" },
        })
        assert.is_nil(after:find("conflagrate"), after)
    end)

    it("pool_resource,for_next=1 pools for the current target alone, world " .. world, function()
        local function list()
            return {
                { action = "pool_resource", for_next = 1 },
                { action = "immolate", target_if = "refreshable" },
                { action = "life_tap" },
            }
        end
        local after = warlock(world, list())
        assert.are.equal("immolate@cycle", after:match("^%S+"))
        local before
        after, before = warlock(world, list(), 370) -- Immolate costs 380
        assert.are.equal("immolate", before:match("^%S+")) -- waited for
        assert.are.equal("life_tap", after:match("^%S+")) -- a swap is not
    end)
end

-- What a cast does in the forecast by what the current target carries, or by its health: not for a cast on another enemy.
it("a swapped cast's own handler takes nothing from the current target", function()
    local H = boot("Warrior")
    local st = H.Hekili.State
    st.reset("Primary")
    st.applyDebuff("target", "expose_armor", 30)
    st.cycle = true
    st:RunHandler("sunder_armor")
    st.cycle = nil
    assert.are.equal(1, st.active_dot.sunder_armor)

    H = boot("Shaman")
    st = H.Hekili.State
    st.reset("Primary")
    st.applyDebuff("target", "stormstrike", 12)
    st.cycle = true
    st:RunHandler("lightning_bolt")
    st.cycle = nil
    assert.are.equal(1, st.active_dot.stormstrike)

    H = boot("Warlock")
    st = H.Hekili.State
    for _, key in ipairs({ "shadow_bolt", "searing_pain" }) do
        for _, swapped in ipairs({ false, true }) do
            st.reset("Primary")
            rawset(st.talent, "decimation", { rank = 2, enabled = true })
            rawset(st.target.health, "pct", 20)
            st.removeBuff("decimation")
            st.cycle = swapped or nil
            st:RunHandler(key)
            st.cycle = nil
            assert.are.equal(not swapped, st.buff.decimation.up, key)
        end
    end
end)
