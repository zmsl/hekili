-- tests/Forever/defensive_items_spec.lua (TRK-3, L2193; owner 12-05: defensive on-use items in every spec's Defensives
-- display, with a per-spec health threshold): a worn defensive item (the generated table's Defensives kind) never joins
-- `use_items`; the shared `use_defensive_items` line (translator rule 25, every pack) offers it in Defensives at or below
-- the spec's Defensive Item Threshold (default 50), never above it, never while the health is unread and never in
-- Primary. A wowsims line that names one item keeps wowsims's own numbers (Guardian's Vigilance Charm: 40), and the
-- generic line leaves that item to it.
local headless = require("Game.harness.headless")
local fake_lhv = require("Game.harness.fake_lhv")
local rw = require("Forever.helpers.rogue_world")
local dlw = require("Forever.helpers.druid_loop_world")
local ww = require("Forever.helpers.warrior_world")

local F = 1 / 60
local KEY = "use_defensive_items_health"
local LIFESTONE, KISS, CHARM = 833, 22954, 18370 -- defensive trinket, offensive trinket, Guardian's named defensive

-- `C`'s world wearing `t13` and `t14` on its shipped pack, the health library answering (the defensive_lines_spec
-- harness); every `_health` setting but those in `keep` at 1, so no other defensive line speaks; `known`: a spell ID
-- the character also knows; `pack`: another than the world's (warrior_world's Protection inherits Arms's)
local function boot(C, t13, t14, keep, known, pack)
    local c = C.character()
    c.known[#c.known + 1] = known
    c.items = c.items or {}
    c.items[13] = t13 and { t13, "Trinket", "INVTYPE_TRINKET" } or nil
    c.items[14] = t14 and { t14, "Trinket", "INVTYPE_TRINKET" } or nil
    local H = headless.new({ character = c, pack = pack or C.PACK })
    assert.are.same({}, H.loadErrors)
    local lhv = fake_lhv.new({
        now = function()
            return H.ctl.now
        end,
    })
    local major, minor = lhv:GetVersion()
    local stub = rawget(H.env, "LibStub")
    stub.libs[major], stub.minors[major] = lhv, minor
    H.Hekili.bandOff = false
    H.Hekili:ProvidersChanged()
    H.ctl.guid.target = "Creature-1"
    H.ctl.health, H.ctl.healthMax = 1000, 1000
    H.ctl.inRange.target = true
    H.Fire("PLAYER_TARGET_CHANGED")
    H.Fire("PLAYER_EQUIPMENT_CHANGED")
    assert(headless.cycle(H, H.ctl.now + 1.5)) -- the gear re-read runs 1 s after the event
    local S = H.Hekili.State
    for _, e in ipairs(H.Hekili.Class.specs[S.spec.id].settings) do
        if e.name:match("_health$") and not (keep or {})[e.name] then
            assert.is_true(H.ns.SetSpecSetting(S.spec.id, e.name, 1))
        end
    end
    H.Hekili:FireToggle("cooldowns", "on")
    return H, lhv
end

local function actions(list)
    local out = {}
    for i, e in ipairs(list) do
        out[i] = e.action
    end
    return out
end

-- n frames at 60 fps; then the first Defensives icon's action, and whether `key` showed anywhere in Primary
local function frames(H, n, key)
    for i = 1, n do
        assert.is_true(headless.cycle(H, H.ctl.now + F), i)
    end
    local out = H.Hekili.Engine.Output
    for i = 1, out.Primary.count do
        assert.are_not.equal(key, out.Primary.recs[i].actionName, "shown in Primary")
    end
    return out.Defensives.count > 0 and out.Defensives.recs[1].actionName or nil
end

local function combat(H, lhv)
    lhv:Push("health", "player", nil, 1000, 1000, H.ctl.now)
    frames(H, 14) -- the first prime, then a reading at full
    H.ctl.combat = true
    H.ctl.Fire("PLAYER_REGEN_DISABLED")
end

describe("a worn defensive on-use item", function()
    it("never enters use_items: it waits in the defensive items' list", function()
        local H = boot(rw.Combat, LIFESTONE, KISS)
        local lists = H.Hekili.Class.itemPack.lists
        assert.are.same({ "kiss_of_the_spider" }, actions(lists.items))
        assert.are.same({ "lifestone" }, actions(lists.defensives))
        assert.are.same({}, H.errors)
    end)

    it("shows in Defensives only, at or below the spec's threshold, never above, never unread", function()
        local H, lhv = boot(rw.Combat, LIFESTONE, nil, { [KEY] = true })
        local S = H.Hekili.State
        assert.are.equal(50, S.settings[KEY])
        assert.is_nil(frames(H, 3, "lifestone")) -- unread
        combat(H, lhv)
        lhv:Push("health", "player", nil, 600, 1000, H.ctl.now)
        assert.is_nil(frames(H, 3, "lifestone"))
        lhv:Push("health", "player", nil, 510, 1000, H.ctl.now) -- the cell above the setting
        assert.is_nil(frames(H, 3, "lifestone"))
        lhv:Push("health", "player", nil, 490, 1000, H.ctl.now)
        assert.are.equal("lifestone", frames(H, 3, "lifestone"))
        assert.is_true(H.ns.SetSpecSetting(S.spec.id, KEY, 40)) -- moved under the reading: gone
        assert.is_nil(frames(H, 2, "lifestone"))
        lhv:SetAvailable("unavailable", "error", "health")
        lhv:Push("health", "player", nil, 300, 1000, H.ctl.now)
        assert.is_nil(frames(H, 3, "lifestone"))
        assert.are.same({}, H.errors)
    end)
end)

describe("Guardian wearing Vigilance Charm", function()
    it("is offered by wowsims's own line at 40% or lower, in Defensives, not by the 50% item line", function()
        -- Barkskin known and down (the line's overlap term: wowsims's "not active", here learned and not up)
        local H, lhv = boot(dlw.Guardian, CHARM, nil, { [KEY] = true }, 22812)
        assert.are.same({}, actions(H.Hekili.Class.itemPack.lists.defensives)) -- the pack names it
        combat(H, lhv)
        lhv:Push("health", "player", nil, 450, 1000, H.ctl.now)
        assert.is_nil(frames(H, 3, "vigilance_charm"))
        lhv:Push("health", "player", nil, 390, 1000, H.ctl.now)
        assert.are.equal("vigilance_charm", frames(H, 3, "vigilance_charm"))
        assert.are.same({}, H.errors)
    end)
end)

describe("Feral wearing Adaptive Combat Assistant", function()
    it("is offered by the generic line in Cat Form (the Bear Form import does not name it)", function()
        local H, lhv = boot(dlw.Feral, 272437, nil, { [KEY] = true })
        assert.are.same({ "adaptive_combat_assistant" }, actions(H.Hekili.Class.itemPack.lists.defensives))
        combat(H, lhv)
        lhv:Push("health", "player", nil, 150, 1000, H.ctl.now)
        assert.are.equal("adaptive_combat_assistant", frames(H, 3, "adaptive_combat_assistant"))
        assert.are.same({}, H.errors)
    end)
end)

describe("the Defensive Item Threshold", function()
    -- one world a class: a boot loads every priority of its class
    local CLASSES = {
        Druid = dlw.Guardian,
        Warrior = ww.Protection,
        Rogue = rw.Combat,
        Mage = require("Forever.helpers.mage_world").Frost,
        Paladin = require("Forever.helpers.paladin_world").Retribution,
        Priest = require("Forever.helpers.priest_world").Shadow,
        Hunter = require("Forever.helpers.hunter_world").Survival,
        Warlock = require("Forever.helpers.warlock_world").Affliction,
        Shaman = require("Forever.helpers.shaman_world").Enhancement,
    }

    it("is a setting of every spec, default 50, and every built-in priority reads it on one line", function()
        local specs, packs = 0, 0
        for class, C in pairs(CLASSES) do
            local H = headless.new({ character = C.character(), pack = C.PACK or "Protection (wowsims.com)" })
            assert.are.same({}, H.loadErrors)
            for _, s in ipairs(H.Hekili.Class.kit.trees) do
                if not s.unsupported then
                    local found
                    for _, e in ipairs(s.settings) do
                        found = found or (e.name == KEY and e)
                    end
                    assert.is_table(found, class .. " " .. tostring(s.key))
                    assert.are.equal(50, found.default)
                    assert.are.equal("Defensive Item Threshold", found.info.name())
                    specs = specs + 1
                end
            end
            for name, p in pairs(H.Hekili.DB.profile.packs) do
                if p.builtIn then
                    local n = 0
                    for _, e in ipairs(p.lists.default) do
                        if e.action == "use_defensive_items" then
                            n = n + 1
                            -- Feral's carries its form guard after it (the Bear Form import)
                            local head = "health.known&health.pct<=settings." .. KEY
                            assert.is_truthy(e.criteria:find(head, 1, true), name .. ": " .. e.criteria)
                        end
                    end
                    assert.are.equal(1, n, class .. " " .. name)
                    packs = packs + 1
                end
            end
        end
        assert.are.equal(31, packs)
        assert.is_true(specs >= 18, specs)
    end)
end)

describe("Protection Warrior's offensive trinket list", function()
    it("casts the two defensive kind items under their own Cooldowns keys, the items' slots kept", function()
        local H = headless.new({ character = ww.Protection.character(), pack = "Protection (wowsims.com)" })
        assert.are.same({}, H.loadErrors)
        local class = H.Hekili.Class
        for item, key in pairs({ [272437] = "adaptive_combat_assistant", [272440] = "defenders_grip_stabilizer" }) do
            local v = class.abilities[key .. "_offensive"]
            assert.is_table(v, key)
            assert.are.equal("cooldowns", v.toggle)
            assert.are.equal(key, v.variantOf)
            assert.are.equal(item, v.item)
            assert.are.equal("defensives", class.abilities[key].toggle)
            assert.are.equal(key, class.itemMap[item]) -- a worn one is the defensive key's (slots, use lists)
        end
        local trinkets = actions(H.Hekili.DB.profile.packs["Protection (wowsims.com)"].lists.cd_offensive_trinkets)
        assert.is_truthy(table.concat(trinkets, " "):find("adaptive_combat_assistant_offensive", 1, true))
        assert.is_truthy(table.concat(trinkets, " "):find("defenders_grip_stabilizer_offensive", 1, true))
        local n = 0
        for _, list in pairs(H.Hekili.DB.profile.packs["Protection (wowsims.com)"].lists) do
            for _, e in ipairs(list) do
                n = n + (e.action == "use_items" and 1 or 0)
            end
        end
        -- 2 since 4348258107 (WAR-120): the default list's last row (#40, autocastOtherCooldowns) is no longer hidden
        -- upstream, so it translates to a second `use_items` line (the translator's rule 13) in the same list, after the
        -- first: a duplicate the translator could drop (open, WAR-120 report)
        assert.are.equal(2, n)
    end)

    -- the variant's own id answers IsKnown (an item variant's id is its own); worn, it leads Primary at full health
    it("recommends a worn Adaptive Combat Assistant in Primary, under its Cooldowns key, with no error", function()
        local H = boot(ww.Protection, 272437, nil, nil, nil, "Protection (wowsims.com)")
        assert.are.same({ "adaptive_combat_assistant" }, H.Hekili.State.items)
        H.ctl.combat = true
        H.ctl.Fire("PLAYER_REGEN_DISABLED")
        local seen = false
        for _ = 1, 10 do
            assert.is_true(headless.cycle(H, H.ctl.now + F))
            local out = H.Hekili.Engine.Output.Primary
            for i = 1, out.count do
                seen = seen or out.recs[i].actionName == "adaptive_combat_assistant_offensive"
            end
        end
        assert.is_true(seen)
        assert.are.same({}, H.errors)
    end)

    -- one item, two keys: under the threshold its defensive key is offered in Defensives too (the generic line); a use
    -- (the item's cooldown, read plain) takes both away
    it("drops both keys of the item once it is used", function()
        local H, lhv = boot(ww.Protection, 272437, nil, { [KEY] = true }, nil, "Protection (wowsims.com)")
        combat(H, lhv)
        lhv:Push("health", "player", nil, 400, 1000, H.ctl.now)
        local function primary()
            local out = H.Hekili.Engine.Output.Primary
            for i = 1, out.count do
                if out.recs[i].actionName == "adaptive_combat_assistant_offensive" then
                    return true
                end
            end
            return false
        end
        assert.are.equal("adaptive_combat_assistant", frames(H, 3, "adaptive_combat_assistant"))
        assert.is_true(primary())
        H.ctl.itemCooldown[272437] = { H.ctl.now, 300 }
        H.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 1291097)
        assert.is_nil(frames(H, 3, "adaptive_combat_assistant"))
        assert.is_false(primary())
        assert.are.same({}, H.errors)
    end)
end)
