-- Hekili_Shared/Shared/Consumables.lua
-- The consumables every class shares on Forever (shared-content spec §4.3), through Engine/Schema/Shared.lua into `all`: the
-- `potion` action and auras core reads by name, the Healthstone from Forever's items (DB2 1.60.1.70338: the five
-- ranks and their Improved Healthstone variants), the healing potions (L1808), the mana and energy consumables as their
-- own actions, and the on-use items that restore mana. No potion is registered for the `potion` verb, nor flask or
-- food: the default priorities leave them out.
-- Neither `potion`, the Healthstone nor the healing potion has a `now`: the belief sees only spell casts (none names a
-- use spell), and a heal is health, which the belief does not track (spec §4.3). A mana refill names its use spell
-- (below).

local C_Item = Hekili.Client.C_Item
local GetItemCount = C_Item.GetItemCount
local issecretvalue = Hekili.Client.issecretvalue

-- Whether the client says an item is usable now; a secret answer is not usable (as Items.lua reads it).
local function IsUsableItem(item)
    local ok = C_Item.IsUsableItem(item)
    return not issecretvalue(ok) and ok == true
end
local L = Hekili:GetLocale("Hekili_Shared")

-- An item's name as the player's client shows it (architecture section 9: names the client translates come from
-- the client): its item data, plain (W PR13), read once here; `fallback` (the shared content's string) while the
-- client has not cached the item. One plain item stands for every rank: 5509 is "Healthstone", 929 "Healing
-- Potion" (the wowsims pin's db.json).
local function itemName(id, fallback)
    local name = C_Item.GetItemInfo(id)
    if type(name) == "string" and name ~= "" then
        return name
    end
    return fallback
end

local class = Hekili.Class
local state = Hekili.State -- upvalue: Hekili setfenv's ability functions to `state`, where the name `state` is not a key

local shared = Hekili:NewShared()

-- ITEMS-1 (L2145 m5): whether the class has a mana pool, for the simulation's mana refills: a read of `mana` on a class
-- without one logs the core's unknown key (a Warrior's or Rogue's custom priority naming a mana consumable).
shared:RegisterStateExpr("has_mana", function()
    return class.resources.mana ~= nil
end, {
    label = L["Class Has Mana"],
    doc = L["Yes when your class uses mana."],
    category = L["Resources"],
    type = "bool",
    say = { yes = L["Your class uses mana"], no = L["Your class does not use mana"] },
})

-- State.lua's applyBuff mirrors a potion's aura to `potion`; with no Forever potion registered, `fake_potion` is the
-- alias's only member.
shared:RegisterAura("fake_potion", {
    duration = 30,
    max_stack = 1,
})

shared:RegisterAura("potion", {
    alias = { "fake_potion" },
    aliasMode = "first",
    aliasType = "buff",
    duration = 30,
})

-- The APL verb `potion` (Core.lua resolves it to the chosen potion's action): an item only once a potion is chosen.
shared:RegisterAbility("potion", {
    name = "Potion", -- l10n: verbatim
    listName = "|T136243:0|t |cff00ccff[Potion]|r",
    cast = 0,
    cooldown = 300,
    gcd = "off",

    startsCombat = false,
    toggle = "potions",

    consumable = function()
        return state.args.potion or settings.potion
    end,
    item = function()
        if state.args.potion and class.abilities[state.args.potion] then
            return class.abilities[state.args.potion].item
        end
        if spec.potion and class.abilities[spec.potion] then
            return class.abilities[spec.potion].item
        end
    end,
    bagItem = true,

    handler = function()
        local use = class.specs[0].abilities.potion
        use = use and use.consumable

        if use and use ~= "global_cooldown" then
            class.abilities[use].handler()
            setCooldown(use, action[use].cooldown)
        end
    end,

    usable = function()
        return false, "no Forever potion is registered"
    end,

    copy = "potion_default",
})

-- Highest heal first: Major, Greater, Healthstone, Lesser, Minor; each as Improved Healthstone 2/2, 1/2, then plain.
local HEALTHSTONES =
    { 19013, 19012, 9421, 19011, 19010, 5510, 19009, 19008, 5509, 19007, 19006, 5511, 19005, 19004, 5512 }

-- The first of `items` in the bags and true (the last and false when none: the keybind and icon lookups need an item).
-- A field read (`ability.item`) keeps only the first value.
local function inBags(items)
    for i = 1, #items do
        if GetItemCount(items[i]) > 0 then
            return items[i], true
        end
    end
    return items[#items], false
end

local function healthstone()
    return inBags(HEALTHSTONES)
end

shared:RegisterAbility("healthstone", {
    name = itemName(5509, L["Healthstone"]),
    listName = "|T538745:0|t |cff00ccff[" .. itemName(5509, L["Healthstone"]) .. "]|r",
    cast = 0,
    cooldown = 120, -- Classic's shared Healthstone cooldown; the item's own is read in game (spec §7 Q5)
    gcd = "off",

    item = healthstone,
    items = HEALTHSTONES,
    bagItem = true,

    startsCombat = false,
    toggle = "defensives",

    usable = function()
        local item, inBags = healthstone()
        if not inBags then
            return false, "requires healthstone in bags"
        elseif not IsUsableItem(item) then
            return false, "healthstone on CD"
        elseif health.current >= health.max then
            return false, "must be damaged"
        end
        return true
    end,

    handler = function()
        gain(0.25 * health.max, "health")
    end,
})

-- (L1808, owner "Setting per line") the Healthstone line's player-health threshold, on every spec: the translator puts
-- the line in every pack (wowsims's Protection threshold, 30%)
local stoneOption = shared:HealthOption("healthstone")
stoneOption.item = 5509 -- the settings page draws the item (icon + name)
shared:RegisterSetting("healthstone_health", 30, stoneOption)

-- The healing potions (L1808: under Defensives, the owner's 2026-10-21 ruling for health consumables), best first:
-- item IDs, heals and cooldowns from the wowsims pin's db.json and spelldata (ab0f00e4fc; ItemSparse rows): Major
-- 1050-1750, Restored (level 60) 30% of the maximum, Superior and Combat 700-900, Greater, Healing (and its Perishable
-- twin), Lesser, Minor. Every one's on-use is category 4, 120 s, the Major Mana Potion's too: a use starts the other's
-- cooldown in the simulation (the client's item cooldown says it in game). shortcut: Restored's 30% beats Major's
-- 1400 only above 4667 health; ordered by the typical pool, upgrade to a health-aware pick if a tank asks.
local HEALING_POTIONS = { 13446, 282011, 3928, 18839, 1710, 929, 268883, 858, 268882, 118, 268881 }

local function healingPotion()
    return inBags(HEALING_POTIONS)
end

shared:RegisterAbility("healing_potion", {
    name = itemName(929, L["Healing Potion"]),
    -- one name for every rank, not the bags' item's
    listName = "|T136243:0|t |cff00ccff[" .. itemName(929, L["Healing Potion"]) .. "]|r",
    cast = 0,
    cooldown = 120,
    gcd = "off",

    item = healingPotion,
    items = HEALING_POTIONS,
    bagItem = true,

    startsCombat = false,
    toggle = "defensives",

    usable = function()
        local item, have = healingPotion()
        if not have then
            return false, "none in the bags"
        elseif not IsUsableItem(item) then
            return false, "not usable"
        elseif health.current >= health.max then
            return false, "must be damaged"
        end
        return true
    end,

    handler = function()
        setCooldown("major_mana_potion", 120)
        setCooldown("major_spellblasting_potion", 120)
    end,
})

-- the healing potion line's threshold, on every spec (rule 25 puts the line in every pack): 25%, the review's value
local potionOption = shared:HealthOption("healing_potion")
potionOption.item = 929
shared:RegisterSetting("healing_potion_health", 25, potionOption)

-- The mana and energy consumables (C12), best first: item IDs from ItemSparse (DB2 1.60.1.70338); each cooldown from
-- wowsims/forever's db.json (MIT, a reference only): the potion's own 2 min category, and the 2 min category the rune,
-- the tea and the gems share (Thistle Tea's own 5 min); Mana Agate's row is absent there and is taken as its ranks'.
-- Read in game (checkpoint). Offered while one is in the bags and the client calls it usable.
-- Under the Potions toggle (user ruling 2026-10-21: buff and resource consumables go under Potions, health ones under
-- Defensives); with Potions off their lines are skipped and the list falls through to the next.
-- A mana refill (`spells`, `mids`, `spreads`: by rank in `items` order, each item's use spell and that spell's
-- restore, mid +- spread; numbers for one rank) is the use spell's cast success, which the belief tracks (`copy`): the
-- `now` credits the rank the cast was (`cast_id`), the simulation's `handler` the best one in the bags. The roll is
-- unseen, so it credits the average (owner L969): the `now` puts the estimate at the midpoint and the floor and top at
-- the ends, the `handler` gains the midpoint. `worn`: an equipped item (offered only while worn, the core's `equipped`
-- test), also under Potions (owner L1235). `regenSeconds`: the seconds of casting regen the no-waste gate allows beside the top roll (wowsims `fits`: the potion and the rune, 5).
-- A use spell without a restore (`mids` nil: Major Spellblasting Potion) is its cast and cooldowns only.
-- A use's shared cooldown: the potions' category 4 (the healing potion's, above); the two runes (TR-A L2234), held in the
-- simulation (`handler`) and the belief (`now`: the answer where the client's item cooldown reads secret). In the
-- wowsims 09ff1b358c db.json every conjured item (runes, healthstones, mana gems, Thistle Tea) is on-use category 1153;
-- only the rune pair is modelled here.
-- shortcut: the belief tracks no use spell of a healing potion, so where the read is secret its use holds no other
-- potion (it reads not ready itself, Game/API/Facade.lua); name its use spells (`copy`) if a live trace shows one early.
local SHARES = {
    major_mana_potion = { "healing_potion", "major_spellblasting_potion" },
    major_spellblasting_potion = { "healing_potion", "major_mana_potion" },
    demonic_rune = { "dark_rune" },
    dark_rune = { "demonic_rune" },
}

local function consume(key, items, cooldown, name, spells, mids, spreads, worn, regenSeconds)
    local function best()
        return inBags(items)
    end
    if type(spells) == "number" then
        spells, mids, spreads = { spells }, mids and { mids }, { spreads }
    end
    local bySpell, byItem = {}, {} -- a use spell's and an item's rank
    for r = 1, spells and #spells or 0 do
        bySpell[spells[r]], byItem[items[r]] = r, r
    end
    local shares = SHARES[key]
    shared:RegisterAbility(key, {
        name = name,
        cast = 0,
        cooldown = cooldown,
        gcd = "off",
        copy = spells,

        item = worn and items[1] or best,
        items = items,
        bagItem = not worn,

        startsCombat = false,
        toggle = "potions",

        usable = function()
            local item, have = items[1], true
            if not worn then
                item, have = best()
            end
            if not have then
                return false, "none in the bags"
            elseif not IsUsableItem(item) then
                return false, "not usable"
            end
            -- L2136: a refill only when it cannot waste (wowsims's rule): its top roll fits under the max, a potion's
            -- and a rune's with 5 s of casting regen beside it; read at the ceiling, since the truth is at most `hi`
            -- ITEMS-1 (L2145 m5): a class with no mana pool (Warrior, Rogue) has nothing to refill, and its state env logs
            -- an unknown key on the read
            if mids and has_mana == false then -- luacheck: ignore 113 (the simulation's state expression; nil in the belief)
                return false, "no mana pool"
            end
            local pool = mids and mana -- luacheck: ignore 113 (the state env's mana pool, setfenv)
            if pool then
                local r = byItem[item] or 1
                local regen = (pool.active_regen or 0) * (regenSeconds or 0)
                if pool.hi + mids[r] + spreads[r] + regen > pool.max then
                    return false, "would waste mana"
                end
            end
            return true
        end,

        now = (mids or shares) and function()
            if mids then
                local r = bySpell[cast_id] or 1 -- luacheck: ignore 113 (the `now` context's read, Families/Now.lua)
                gain(mids[r], "mana", spreads[r])
            end
            for i = 1, shares and #shares or 0 do
                lockCooldown(shares[i], cooldown) -- luacheck: ignore 113 (the context's verb)
            end
        end or nil,
        handler = spells and function()
            if mids then
                gain(mids[byItem[(best())] or 1], "mana")
            end
            for i = 1, shares and #shares or 0 do
                setCooldown(shares[i], cooldown)
            end
        end or nil,
    })
end

-- The restores: the wowsims pin's spelldata (e4ef929e54, sim/core/spelldata/spells_auto_gen.go; the DB2's rows), mid
-- +- mid * Variance / 2: 17531 Restore Mana 1800 +- 450 (1350-2250), 16666 Demonic Rune 1200 +- 300 (900-1500); the
-- gems' Replenish Mana 10058 1100 +- 100, 10057 850 +- 75, 10052 600 +- 50, 5405 400 +- 25, their cooldown the items'
-- on-use category 1153, 120 s (the pin's db.json; sim/mage/mana_gems.go), not the spells' 60 s category 30; Robe of
-- the Archmage's 18385 500 +- 125, its item's on-use 300 s (db.json).
consume("major_mana_potion", { 13444 }, 120, nil, 17531, 1800, 450, nil, 5)
-- Major Spellblasting Potion (REPIN-135-PRIEST; the pin's db.json and spells_auto_gen.go): 47 spell power for 30 s, use
-- spell 1251932 in the potions' category 4, 120 s; its buff is ItemAuras.lua's
consume("major_spellblasting_potion", { 250937 }, 120, nil, 1251932)
consume("demonic_rune", { 12662 }, 120, nil, 16666, 1200, 300, nil, 5)
-- Dark Rune (TR-A, L2234): Demonic Rune's numbers at 09ff1b358c (use spell 27869 1200 +- 300; item 20520, 120 s)
consume("dark_rune", { 20520 }, 120, nil, 27869, 1200, 300, nil, 5)
consume("thistle_tea", { 7676 }, 300)
consume( -- Ruby, Citrine, Jade, Agate
    "mana_gem",
    { 8008, 8007, 5513, 5514 },
    120,
    "Mana Gem",
    { 10058, 10057, 10052, 5405 },
    { 1100, 850, 600, 400 },
    { 100, 75, 50, 25 }
)
consume("robe_of_the_archmage", { 14152 }, 300, nil, 18385, 500, 125, true)
