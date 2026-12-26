-- tests/Forever/item_cooldown_secret_spec.lua (lane gear-1, G6 safety fix): an item's cooldown read through the facade
-- never hands the engine a secret. The one capture read C_Item.GetItemCooldown plain in combat, but only for idle items
-- (gear-1-feasibility.md); a secret start while the cooldown runs must not raise on an item line. A plain read passes
-- through; a secret one is the belief's (our cast of the item's use spell + its cooldown), and an item no tracked
-- ability uses reads not ready (no recommendation, no error).
local headless = require("Game.harness.headless")
local alloc = require("Game.State.helpers.alloc")
local fake = require("Game.State.helpers.fake_api")
local C = require("Forever.helpers.mage_world").Frost

local SECRET = fake.SECRET
local POTION, POTION_SPELL = 13444, 17531 -- Major Mana Potion and its use spell (Hekili_Shared Consumables.lua)
local STONE = 5509 -- a Healthstone: no use spell declared, so no ability the belief tracks

-- In combat on a pack of `keys`' lines (Major Mana Potion's alone by default), then Frostbolt.
local function boot(keys)
    local H = headless.new({ character = C.character(), pack = C.PACK })
    assert.are.same({}, H.loadErrors)
    H.ctl.inRange.target, H.ctl.level.target = true, 60
    H.ctl.power[0] = H.ctl.powerMax[0] - 3000 -- room for the potion's top roll (L2136: not offered at full mana)
    H.Fire("PLAYER_TARGET_CHANGED")
    local t = H.ctl.now + 0.2
    assert(headless.cycle(H, t))
    local lines = {}
    for i, key in ipairs(keys or { "major_mana_potion" }) do
        lines[i] = { enabled = true, action = key }
    end
    lines[#lines + 1] = { enabled = true, action = "frostbolt" }
    H.Hekili.DB.profile.packs[C.PACK].lists = { precombat = {}, default = lines }
    H.Hekili:LoadScripts()
    H.ctl.itemCount[POTION], H.ctl.itemUsable[POTION] = 1, true
    H.Hekili:FireToggle("potions", "on") -- off on a fresh profile
    H.Fire("PLAYER_REGEN_DISABLED")
    assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
    return H, t
end

local function first(H)
    local recs = H.Hekili.Engine.Output.Primary.recs
    return recs[1] and recs[1].actionName
end

describe("an item cooldown read secret in combat", function()
    it("recommends the item line from a plain read and raises nothing on a secret one", function()
        local H, t = boot()
        t = t + 0.2
        assert(headless.cycle(H, t))
        assert.are.equal("major_mana_potion", first(H)) -- plain 0, 0: ready
        H.ctl.itemCooldown[POTION] = { SECRET, 120 } -- running, its start secret
        t = t + 0.2
        assert(headless.cycle(H, t))
        assert.are.same({}, H.errors)
    end)

    it("answers a secret read from our cast of the item's use spell and its cooldown", function()
        local H, t = boot()
        H.ctl.itemCooldown[POTION] = { SECRET, SECRET }
        H.ctl.now = t + 0.1
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", POTION_SPELL)
        t = t + 10
        H.ctl.now = t - 0.1
        H.Fire("SPELL_UPDATE_COOLDOWN") -- the use spell's own flag reads ready (the fake's default): no item answer
        assert(headless.cycle(H, t))
        assert.are.same({}, H.errors)
        assert.are_not.equal("major_mana_potion", first(H))
        local st = H.Hekili.State
        st.reset("Primary", true)
        assert.is_true(math.abs(st.cooldown.major_mana_potion.remains - 110.1) < 0.5)
        assert.are.same({}, H.errors)
    end)

    it("answers a raising read as a secret one", function()
        local H, t = boot()
        H.ctl.itemCooldown[POTION] = "raise"
        H.ctl.now = t + 0.1
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", POTION_SPELL)
        t = t + 10
        assert(headless.cycle(H, t))
        assert.are.same({}, H.errors)
        assert.are_not.equal("major_mana_potion", first(H))
    end)

    it("reads an item no tracked ability uses as not ready, with no error", function()
        local H, t = boot()
        H.ctl.itemCount[STONE], H.ctl.itemUsable[STONE] = 1, true
        H.ctl.itemCooldown[STONE] = { SECRET, SECRET }
        t = t + 0.2
        assert(headless.cycle(H, t))
        local st = H.Hekili.State
        st.reset("Primary", true)
        assert.is_true(st.cooldown.healthstone.true_remains > 600) -- the Defensives toggle (off) feigns `remains`
        assert.are.same({}, H.errors)
    end)
end)

-- POTION-LOCK-135 (final-135 review M7): the potions share one two-minute cooldown, the two runes another. Where the
-- client's item cooldown reads secret the belief answers, so our use of one holds the other there too (Consumables.lua
-- SHARES, the `now`'s lockCooldown).
describe("a shared item cooldown read secret in combat", function()
    local ITEM = {
        major_mana_potion = 13444,
        major_spellblasting_potion = 250937,
        demonic_rune = 12662,
        dark_rune = 20520,
    }
    local SPELL = {
        major_mana_potion = POTION_SPELL,
        major_spellblasting_potion = 1251932,
        demonic_rune = 16666,
        dark_rune = 27869,
    }

    -- `boot`, the `held` of the keys in the bags; every one's item cooldown reads `cd`.
    local function world(keys, held, cd)
        local H, t = boot(keys)
        H.ctl.itemCount[POTION] = 0
        for _, item in pairs(ITEM) do
            H.ctl.itemCooldown[item] = cd
        end
        for _, key in ipairs(held) do
            H.ctl.itemCount[ITEM[key]], H.ctl.itemUsable[ITEM[key]] = 1, true
        end
        return H, t
    end

    local function use(H, key, at)
        H.ctl.now = at
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. key .. at, SPELL[key])
    end

    -- The recommendations at `t`, by action.
    local function shown(H, t)
        assert(headless.cycle(H, t))
        assert.are.same({}, H.errors)
        assert.are.equal(0, H.ns.VirtualStateInternal.nowErrors)
        local out = {}
        for i = 1, H.Hekili.Engine.Output.Primary.count do
            out[H.Hekili.Engine.Output.Primary.recs[i].actionName] = true
        end
        return out
    end

    local function remains(H, key)
        H.Hekili.State.reset("Primary", true)
        return H.Hekili.State.cooldown[key].remains
    end

    for _, c in ipairs({
        { "major_mana_potion", "major_spellblasting_potion" },
        { "major_spellblasting_potion", "major_mana_potion" },
        { "demonic_rune", "dark_rune" },
        { "dark_rune", "demonic_rune" },
    }) do
        local used, other = c[1], c[2]
        it("holds " .. other .. " for two minutes after our " .. used, function()
            local H, t = world({ other }, { used, other }, { SECRET, SECRET, SECRET })
            assert.is_true(shown(H, t + 0.2)[other]) -- before: ready
            use(H, used, t + 0.3)
            assert.is_nil(shown(H, t + 10.3)[other])
            assert.is_true(math.abs(remains(H, other) - 110) < 0.5, other .. " " .. remains(H, other))
            assert.is_nil(shown(H, t + 100)[other])
            assert.is_true(shown(H, t + 120.5)[other]) -- the lock is over
            assert.are.equal(0, remains(H, other))
        end)
    end

    it("leaves the client's plain answer in force, running or ready", function()
        for _, c in ipairs({ { "major_mana_potion", "major_spellblasting_potion" }, { "dark_rune", "demonic_rune" } }) do
            local used, other = c[1], c[2]
            local H, t = world({ other }, { used, other })
            use(H, used, t + 0.3)
            assert.is_true(shown(H, t + 1)[other]) -- plain 0, 0: ready, whatever the belief holds
            H.ctl.itemCooldown[ITEM[other]] = { t + 0.3, 90, 1 }
            assert.is_nil(shown(H, t + 10.3)[other])
            assert.is_true(math.abs(remains(H, other) - 80) < 0.5, other .. " " .. remains(H, other))
        end
    end)

    it("holds the potion left in the bags after the last of the other, and the runes apart from the potions", function()
        local keys = { "major_mana_potion", "major_spellblasting_potion", "dark_rune", "demonic_rune" }
        -- only the one drunk was carried: no error, itself held
        local H, t = world(keys, { "major_spellblasting_potion" }, { SECRET, SECRET, SECRET })
        assert.are.same({ major_spellblasting_potion = true, frostbolt = true }, shown(H, t + 0.2))
        use(H, "major_spellblasting_potion", t + 0.3)
        assert.are.same({ frostbolt = true }, shown(H, t + 10))
        -- its last one drunk, a mana potion looted: held all the same; a rune is not
        H.ctl.itemCount[ITEM.major_spellblasting_potion] = 0
        H.ctl.itemCount[ITEM.major_mana_potion], H.ctl.itemUsable[ITEM.major_mana_potion] = 1, true
        H.ctl.itemCount[ITEM.dark_rune], H.ctl.itemUsable[ITEM.dark_rune] = 1, true
        local list = shown(H, t + 20)
        assert.is_nil(list.major_mana_potion)
        assert.is_true(list.dark_rune)
    end)

    it("knows no use of a healing potion, and reads one as not ready", function()
        local H, t = world({ "major_mana_potion" }, { "major_mana_potion" }, { SECRET, SECRET, SECRET })
        assert.is_nil(H.ns.VirtualState.ItemCooldown(13446, t)) -- Major Healing Potion: no use spell the belief tracks
        use(H, "major_mana_potion", t + 0.3)
        H.ctl.itemCooldown[13446] = { SECRET, SECRET, SECRET }
        local start, duration = H.ns.Facade.C_Item.GetItemCooldown(13446)
        assert.is_true(start + duration > H.ctl.now + 600)
    end)

    it("allocates nothing across 1000 uses of each", function()
        local H, t = world({}, {}, { SECRET, SECRET, SECRET })
        local VS, I = H.ns.VirtualState, H.ns.VirtualStateInternal
        H.Hekili.ForceUpdate = function() end -- not the belief's
        local runs = I.nowRuns
        local bytes = alloc.bytes(function()
            for _, spell in pairs(SPELL) do
                t = t + 1
                H.ctl.now = t
                H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", spell)
                VS.Drain(t + 0.02)
            end
        end, 1000)
        assert.are.equal(0, bytes)
        assert.are.same({ 0, 4804 }, { I.nowErrors, I.nowRuns - runs }) -- 200 to warm up, one, 1000: four uses each
        assert.is_true(VS.ItemCooldown(ITEM.major_mana_potion, t).est > t + 116)
        assert.is_true(VS.ItemCooldown(ITEM.major_spellblasting_potion, t).est > t + 116)
    end)
end)
