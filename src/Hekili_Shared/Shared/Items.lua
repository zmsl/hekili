-- Hekili_Shared/Shared/Items.lua
-- The equipped-item actions every class shares (shared-content spec §4.4), through Engine/Schema/Shared.lua into `all`:
-- `use_items` (the APL verb Core.lua expands into the equipped trinkets) and the slots Events.lua rebinds on an equipment
-- change (trinket1, trinket2, main_hand; null_cooldown while a slot has no on-use), the on-use trinkets (lane gear-1,
-- G6: one ability each, so a worn one joins `use_items`, a defensive one `use_defensive_items`), and class.trinkets,
-- State.lua's per-item map. Hekili's unused
-- item-settings helpers and its unlisted unusable-trinket stub were dropped.

local class = Hekili.Class
local L = Hekili:GetLocale("Hekili_Shared")

local shared = Hekili:NewShared()

-- Should handle trinkets/items internally.
-- 1.  Check APLs and don't try to recommend items that have their own APL entries.
-- 2.  Respect item preferences registered in spec options.

shared:RegisterAbility("use_items", {
    name = "Use Items", -- l10n: verbatim
    listName = "|T136243:0|t |cff00ccff[Use Items]|r",
    cast = 0,
    cooldown = 120,
    gcd = "off",
})

-- TRK-3 (L2193, owner 12-05: defensive on-use items in every spec's Defensives display, with a per-spec threshold):
-- the verb Core.lua expands into the worn items on the Defensives toggle, which never join `use_items` (Events.lua).
-- Its threshold is one setting a spec (the controller's ruling, default 50: the class defensives' Barkskin and
-- Stoneform default); translator rule 25 puts `use_defensive_items,use_off_gcd=1,if=health.known&health.pct<=
-- settings.use_defensive_items_health` in every pack. A pack line naming one item keeps its own numbers (Guardian's).
shared:RegisterAbility("use_defensive_items", {
    name = "Use Defensive Items", -- l10n: verbatim
    listName = "|T136243:0|t |cff00ccff[Use Defensive Items]|r",
    cast = 0,
    cooldown = 120,
    gcd = "off",
    toggle = "defensives", -- its lines count for the Defensives display (Core.lua packHasLine)
})

local itemOption = shared:HealthOption("use_defensive_items")
itemOption.spell = nil -- no icon: it stands for every worn defensive item
itemOption.name = function()
    return L["Defensive Item Threshold"]
end
itemOption.desc = function()
    return L["Recommend a defensive on-use item you wear (a trinket or other gear) in the Defensives display when your health falls below this percent. Hekili reads your health in whole percents, and only while the game shows it in combat."]
end
shared:RegisterSetting("use_defensive_items_health", 50, itemOption, true)

local items = {
    null_cooldown = {
        name = "|cff00ccff[Null Cooldown]|r", -- l10n: verbatim
        listName = "|T136243:0|t |cff00ccff[Null Cooldown]|r",
        cast = 0,
        cooldown = 0.001,
        gcd = "off",

        startsCombat = false,

        unlisted = true,
    },

    trinket1 = {
        name = "|cff00ccff[Trinket #1]|r", -- l10n: verbatim
        listName = "|T136243:0|t |cff00ccff[Trinket #1]|r",
        cast = 0,
        cooldown = 600,
        gcd = "off",

        usable = false,

        copy = "actual_trinket1",
    },

    trinket2 = {
        name = "|cff00ccff[Trinket #2]|r", -- l10n: verbatim
        listName = "|T136243:0|t |cff00ccff[Trinket #2]|r",
        cast = 0,
        cooldown = 600,
        gcd = "off",

        usable = false,

        copy = "actual_trinket2",
    },

    main_hand = {
        name = "|cff00ccff[" .. INVTYPE_WEAPONMAINHAND .. "]|r",
        listName = "|T136243:0|t |cff00ccff[" .. INVTYPE_WEAPONMAINHAND .. "]|r",
        cast = 0,
        cooldown = 600,
        gcd = "off",

        usable = false,

        copy = "actual_main_hand",
    },
}

for key, def in pairs(items) do
    shared:RegisterAbility(key, def)
end

class.trinkets = {
    [0] = { -- for when nothing is equipped.
    },
}

-- Every on-use item the wowsims pin models, in any equipment slot (TRK-1): the rows of tools/wowsims/onuse/onuse.tsv,
-- the pin's own major cooldowns of a character wearing each item (the item's use spell, cooldown, category and
-- category cooldown, and the kind wowsims gives it at run time). { item, key, use spell, cooldown, category, category
-- cooldown, buff duration, defensive }. Items the pin does not model (or cannot type) are not here: left_out.tsv.
-- Each is an off-GCD ability on its item (Events.lua binds a worn one to trinket1/trinket2/main_hand; a worn one in any
-- slot joins `use_items`), its use spell a `copy` so our cast of it is the ability's (the belief tracks it by that ID;
-- the cast row resolves to it), on its item's cooldown; a use holds every other member of its category for the
-- category's cooldown, never shortening a longer one (`lockCooldown`, in the simulation and the belief alike). Offered
-- while the client calls the item usable (plain [W PR13]; a secret answer is not usable). A 7th field declares the
-- use's buff duration (its aura is the use spell): that aura is registered, applied by the cast in both layers, and
-- the item is not offered while it runs (L2159); a buff the belief cannot place reads down, so the item is offered as
-- without the field. The other uses register no buff: no line reads one (State.lua's `trinket.*.buff` reads stay
-- down), and every registered aura is tracked by the belief.
-- The 8th field marks a defensive item (wowsims's Survival kind: the Defensives display, not the main one); it walks
-- with use_defensive_items under the spec's threshold, never with use_items (TRK-3, L2193). A faction twin sharing a
-- lower item's use spell has none
-- (nil): the cast row resolves to the lower item only (shortcut: a twin's cast is credited to its unworn twin, so a
-- secret item cooldown read would answer from nothing; worn item cooldowns read plain live, 12-05).
-- Owner call pending: the Weakness Analyzer's cooldown is the pin's 360 s (90 s in wowsims e2842f0a78); a live
-- measurement beats both (probe-trinkets-runsheet.md, probe 6).
-- GENERATED BEGIN on-use: tools/wowsims/onuse/gen.py (`make wowsims-onuse`) from onuse.tsv; do not edit.
local ON_USE = {
    { 744, "thunderbrews_boot_flask", 12257, 300 }, -- Thunderbrew's Boot Flask (trinket)
    { 833, "lifestone", 17712, 480, 2554, 20, nil, true }, -- Lifestone (trinket)
    { 1447, "ring_of_saviors", 18826, 600, nil, nil, nil, true }, -- Ring of Saviors (finger)
    { 1713, "ankh_of_life", 1317424, 300, 1153, 120, nil, true }, -- Ankh of Life (trinket)
    { 2802, "blazing_emblem", 13744, 600, nil, nil, nil, true }, -- Blazing Emblem (trinket)
    { 4264, "barbaric_belt", 9174, 300, 1141, 15 }, -- Barbaric Belt (waist)
    { 4696, "lapidis_tankard_of_tidesippe", 1135, 600, 59, 1 }, -- Lapidis Tankard of Tidesippe (off_hand)
    { 5079, "cold_basilisk_eye", 1139, 420 }, -- Cold Basilisk Eye (trinket)
    { 7515, "celestial_orb", 9253, 1800 }, -- Celestial Orb (off_hand)
    { 8346, "gauntlets_of_the_sea", 10577, 1800, nil, nil, nil, true }, -- Gauntlets of the Sea (hands)
    { 8348, "helm_of_fire", 10578, 300, 1141, 10 }, -- Helm of Fire (head)
    { 8367, "dragonscale_breastplate", 10618, 300, nil, nil, nil, true }, -- Dragonscale Breastplate (chest)
    { 9449, "manual_crowd_pummeler", 13494, 180 }, -- Manual Crowd Pummeler (main_hand)
    { 10030, "admirals_hat", 12022, 60, nil, nil, nil, true }, -- Admiral's Hat (head)
    { 10418, "glimmering_mithril_insignia", 12733, 600, nil, nil, nil, true }, -- Glimmering Mithril Insignia (trinket)
    { 10455, "chained_essence_of_eranikus", 12766, 600, 1141, 20 }, -- Chained Essence of Eranikus (trinket)
    { 10543, "goblin_construction_helmet", 12561, 3600, nil, nil, nil, true }, -- Goblin Construction Helmet (head)
    { 10721, "gnomish_harm_prevention_belt", 13234, 3600, nil, nil, nil, true }, -- Gnomish Harm Prevention Belt (waist)
    { 10725, "gnomish_battle_chicken", 23133, 1800, 2267, 1800 }, -- Gnomish Battle Chicken (trinket)
    { 11811, "smoking_heart_of_the_mountain", 1300752, 360, nil, nil, nil, true }, -- Smoking Heart of the Mountain (trinket)
    { 11819, "second_wind", 15604, 900, 2554, 10 }, -- Second Wind (trinket)
    { 11905, "linkens_boomerang", 15712, 180, 1141, 10 }, -- Linken's Boomerang (trinket)
    { 12532, "spire_of_the_stoneshaper", 16470, 600, nil, nil, nil, true }, -- Spire of the Stoneshaper (main_hand)
    { 13143, "mark_of_the_dragon_lord", 17252, 1800, nil, nil, nil, true }, -- Mark of the Dragon Lord (finger)
    { 13164, "heart_of_the_scale", 17275, 1800, nil, nil, nil, true }, -- Heart of the Scale (trinket)
    { 13171, "smokeys_lighter", 17283, 90, 1141, 10 }, -- Smokey's Lighter (trinket)
    { 13353, "book_of_the_dead", 17490, 900, 94, 60 }, -- Book of the Dead (off_hand)
    { 13382, "cannonball_runner", 6251, 300, 1141, 10 }, -- Cannonball Runner (trinket)
    { 13937, "headmasters_charge", 18264, 600, nil, nil, 900 }, -- Headmaster's Charge (main_hand)
    { 13965, "blackhands_breadth", 1318944, 300, 1141, 20 }, -- Blackhand's Breadth (trinket)
    { 13966, "mark_of_tyranny", 1287842, 300, 2554, 15, nil, true }, -- Mark of Tyranny (trinket)
    { 13968, "eye_of_the_beast", 1287840, 300, 1141, 20 }, -- Eye of the Beast (trinket)
    { 14134, "cloak_of_fire", 18364, 120 }, -- Cloak of Fire (back)
    { 14554, "cloudkeeper_legplates", 18787, 900, 1141, 30 }, -- Cloudkeeper Legplates (legs)
    { 15107, "orb_of_nohorahil", 18957, 1800, nil, nil, nil, true }, -- Orb of Noh'Orahil (off_hand)
    { 15108, "orb_of_darorahil", nil, 1800, nil, nil, nil, true }, -- Orb of Dar'Orahil (off_hand)
    { 15867, "prismcharm", 19638, 300, 2554, 30, nil, true }, -- Prismcharm (trinket)
    { 15873, "ragged_johns_neverending_cup", 20587, 600, nil, nil, nil, true }, -- Ragged John's Neverending Cup (trinket)
    { 16022, "arcanite_dragonling", 19804, 3600, 94, 60 }, -- Arcanite Dragonling (trinket)
    { 16768, "furbolg_medicine_pouch", 20631, 1200, nil, nil, nil, true }, -- Furbolg Medicine Pouch (off_hand)
    { 17067, "ancient_cornerstone_grimoire", nil, 900, 94, 60 }, -- Ancient Cornerstone Grimoire (off_hand)
    { 17759, "mark_of_resolution", 21956, 300, 2554, 10, nil, true }, -- Mark of Resolution (trinket)
    { 18047, "flame_walkers", 1301625, 600, nil, nil, nil, true }, -- Flame Walkers (feet)
    { 18340, "eidolon_talisman", 1302362, 360, 2554, 30, nil, true }, -- Eidolon Talisman (neck)
    { 18370, "vigilance_charm", 1302264, 360, 2554, 20, nil, true }, -- Vigilance Charm (trinket)
    { 18371, "mindtap_talisman", 1302205, 420, 2554, 10 }, -- Mindtap Talisman (trinket)
    { 18637, "major_recombobulator", 23064, 300, 1153, 120, nil, true }, -- Major Recombobulator (trinket)
    { 18820, "talisman_of_ephemeral_power", 23271, 90, 1141, 15 }, -- Talisman of Ephemeral Power (trinket)
    { 19024, "arena_grand_master", 23506, 540, 2554, 20, nil, true }, -- Arena Grand Master (trinket)
    { 19336, "arcane_infused_gem", 23721, 120, 1141, 10 }, -- Arcane Infused Gem (trinket)
    { 19337, "the_black_book", 23720, 300, 1141, 30 }, -- The Black Book (trinket)
    { 19339, "mind_quickening_gem", 23723, 300, 1141, 20 }, -- Mind Quickening Gem (trinket)
    { 19340, "rune_of_metamorphosis", 23724, 300 }, -- Rune of Metamorphosis (trinket)
    { 19341, "lifegiving_gem", 23725, 300, nil, nil, nil, true }, -- Lifegiving Gem (trinket)
    { 19342, "venomous_totem", 23726, 300, 1141, 20 }, -- Venomous Totem (trinket)
    { 19343, "scrolls_of_blinding_light", 23733, 300, 1141, 20 }, -- Scrolls of Blinding Light (trinket)
    { 19344, "natural_alignment_crystal", 23734, 300, 1141, 20 }, -- Natural Alignment Crystal (trinket)
    { 19345, "aegis_of_preservation", 23780, 300, nil, nil, nil, true }, -- Aegis of Preservation (trinket)
    { 19948, "zandalarian_hero_badge", 24574, 120, nil, nil, nil, true }, -- Zandalarian Hero Badge (trinket)
    { 19949, "zandalarian_hero_medallion", 24661, 120, 1141, 20 }, -- Zandalarian Hero Medallion (trinket)
    { 19950, "zandalarian_hero_charm", 24658, 120, 1141, 20 }, -- Zandalarian Hero Charm (trinket)
    { 19951, "grileks_charm_of_might", 24571, 180, 1141, 10 }, -- Gri'lek's Charm of Might (trinket)
    { 19952, "grileks_charm_of_valor", 24498, 180, 1141, 20 }, -- Gri'lek's Charm of Valor (trinket)
    { 19953, "renatakis_charm_of_beasts", 24531, 180, 1141, 10 }, -- Renataki's Charm of Beasts (trinket)
    { 19954, "renatakis_charm_of_trickery", 24532, 180, 1141, 10 }, -- Renataki's Charm of Trickery (trinket)
    { 19955, "wushoolays_charm_of_nature", 24542, 180 }, -- Wushoolay's Charm of Nature (trinket)
    { 19956, "wushoolays_charm_of_spirits", 24499, 180, 1141, 20 }, -- Wushoolay's Charm of Spirits (trinket)
    { 19957, "hazzarahs_charm_of_destruction", 24543, 180, 1141, 20 }, -- Hazza'rah's Charm of Destruction (trinket)
    { 19958, "hazzarahs_charm_of_healing", 24546, 180 }, -- Hazza'rah's Charm of Healing (trinket)
    { 19959, "hazzarahs_charm_of_magic", 24544, 180, 1141, 20 }, -- Hazza'rah's Charm of Magic (trinket)
    { 19990, "blessed_prayer_beads", 24354, 300, nil, nil, nil, true }, -- Blessed Prayer Beads (trinket)
    { 20071, "talisman_of_arathor", 23991, 180, 1155, 180, nil, true }, -- Talisman of Arathor (trinket)
    { 20072, "defilers_talisman", nil, 180, 1155, 180, nil, true }, -- Defiler's Talisman (trinket)
    { 20130, "diamond_flask", 363881, 360, 1153, 60, nil, true }, -- Diamond Flask (trinket)
    { 20512, "sanctified_orb", 24865, 300 }, -- Sanctified Orb (trinket)
    { 20525, "earthen_sigil", 24884, 180 }, -- Earthen Sigil (trinket)
    { 21115, "defilers_talisman_21115", 25746, 180, 1155, 180, nil, true }, -- Defiler's Talisman (trinket)
    { 21116, "defilers_talisman_21116", 25747, 180, 1155, 180, nil, true }, -- Defiler's Talisman (trinket)
    { 21117, "talisman_of_arathor_21117", nil, 180, 1155, 180, nil, true }, -- Talisman of Arathor (trinket)
    { 21118, "talisman_of_arathor_21118", nil, 180, 1155, 180, nil, true }, -- Talisman of Arathor (trinket)
    { 21180, "earthstrike", 25891, 120, 1141, 20 }, -- Earthstrike (trinket)
    { 21473, "eye_of_moam", 26166, 180, 1141, 30 }, -- Eye of Moam (trinket)
    { 21488, "fetish_of_chitinous_spikes", 26168, 180, nil, nil, nil, true }, -- Fetish of Chitinous Spikes (trinket)
    { 21670, "badge_of_the_swarmguard", 26480, 180 }, -- Badge of the Swarmguard (trinket)
    { 21685, "petrified_scarab", 26463, 180, nil, nil, nil, true }, -- Petrified Scarab (trinket)
    { 21891, "shard_of_the_fallen_star", 26789, 180 }, -- Shard of the Fallen Star (trinket)
    { 22678, "talisman_of_ascendance", 28200, 60, 1141, 20 }, -- Talisman of Ascendance (trinket)
    { 22954, "kiss_of_the_spider", 28866, 120, 1141, 15 }, -- Kiss of the Spider (trinket)
    { 23027, "warmth_of_forgiveness", 28760, 180 }, -- Warmth of Forgiveness (trinket)
    { 23040, "glyph_of_deflection", 28773, 120, nil, nil, nil, true }, -- Glyph of Deflection (trinket)
    { 23041, "slayers_crest", 28777, 120, 1141, 20 }, -- Slayer's Crest (trinket)
    { 23042, "loathebs_reflection", 28778, 120, nil, nil, nil, true }, -- Loatheb's Reflection (trinket)
    { 23046, "the_restrained_essence_of_sapphiron", 28779, 120, 1141, 20 }, -- The Restrained Essence of Sapphiron (trinket)
    { 23558, "the_burrowers_shell", 29506, 120, nil, nil, nil, true }, -- The Burrower's Shell (trinket)
    { 23570, "jom_gabbar", 29602, 120, 1141, 20 }, -- Jom Gabbar (trinket)
    { 219345, "infernal_lasso", 443265, 300, 1141, 12 }, -- Infernal Lasso (trinket)
    { 249469, "frozen_heart_of_the_mountain", 1249110, 300, 1141, 15 }, -- Frozen Heart of the Mountain (trinket)
    { 249470, "molten_heart_of_the_mountain", 1249113, 300, 1141, 15 }, -- Molten Heart of the Mountain (trinket)
    { 270226, "golden_banana", 1287571, 300, 1141, 15 }, -- Golden Banana (trinket)
    { 272437, "adaptive_combat_assistant", 1291097, 300, 1141, 15, nil, true }, -- Adaptive Combat Assistant (trinket)
    { 272438, "weakness_analyzer", 1291101, 360, 1141, 20 }, -- Weakness Analyzer (trinket)
    { 272439, "serenity_field", 1291103, 360, 1141, 15 }, -- Serenity Field (trinket)
    { 272440, "defenders_grip_stabilizer", 1291105, 360, 1141, 15, nil, true }, -- Defender's Grip Stabilizer (trinket)
    { 274386, "toy_soldier", 1293820, 300, 2554, 20, nil, true }, -- Toy Soldier (trinket)
    { 274609, "serpentbane_crown", 1295039, 300, 1141, 10 }, -- Serpentbane Crown (head)
    { 274759, "everlook_pathcarver", 1295270, 300, 1141, 15 }, -- Everlook Pathcarver (trinket)
    { 274760, "everlook_delivery_bot", 1295271, 300, 1141, 20 }, -- Everlook Delivery Bot (trinket)
    { 278208, "seed_of_eternity", 1308118, 360 }, -- Seed of Eternity (trinket)
    { 280060, "lucky_shovelnose_tuft", 1315844, 300, 2554, 15, nil, true }, -- Lucky Shovelnose Tuft (trinket)
    { 280065, "behemoth_bones", 1315849, 300, 2554, 20, nil, true }, -- Behemoth Bones (trinket)
    { 280071, "flamebreak_talisman", 1315878, 300, 1141, 30 }, -- Flamebreak Talisman (trinket)
    { 282778, "mark_of_the_red_flight", 1314412, 300, 1153, 120, nil, true }, -- Mark of the Red Flight (trinket)
    { 284042, "eluvitor", 1321504, 180 }, -- Eluvi'tor (main_hand)
}
-- GENERATED END on-use

local C_Item, issecretvalue = Hekili.Client.C_Item, Hekili.Client.issecretvalue

-- A use's effect: its lock on the rest of its category and its buff. One closure per layer (the simulation's `handler`
-- and the belief's `now` are each bound to their own context, so the verbs are called in the closure itself).
-- `twin` (the simulation's only): the other key of the item (OFFENSIVE_TOO), given the item's cooldown `twinCd`.
local function locker(key, members, duration, buffed, twin, twinCd)
    return function()
        for i = 1, members and #members or 0 do
            if members[i] ~= key then
                lockCooldown(members[i], duration) -- luacheck: ignore 113 (the context's verb)
            end
        end
        if twin then
            setCooldown(twin, twinCd) -- luacheck: ignore 113 (the simulation's verb)
        end
        if buffed then
            applyBuff(buffed) -- luacheck: ignore 113 (the context's verb)
        end
    end
end

local byCategory = {}
for _, u in ipairs(ON_USE) do
    if u[5] then
        byCategory[u[5]] = byCategory[u[5]] or {}
        table.insert(byCategory[u[5]], u[2])
    end
end

-- TRK-3 (L2193): a defensive item a shipped priority also casts as an offensive cooldown (Protection Warrior's wowsims
-- "CD: Offensive Trinkets" group) gets a second key, `<key>_offensive`, on the Cooldowns toggle (`variantOf`: its
-- item's slots, use lists and belief record stay the defensive key's). Each key's use sets the other's cooldown in the
-- simulation. shortcut: another category member's use does not lock the variant in the simulation (the game's item
-- cooldown read does, from the next update); add it to the members if a forecast shows it early.
local OFFENSIVE_TOO = { [272437] = true, [272440] = true }

local function usableItem(item, auraKey)
    return function()
        local ok = C_Item.IsUsableItem(item)
        if auraKey and buff[auraKey].up then -- luacheck: ignore 113 (the state env's `buff`)
            return false, "buff up"
        end
        return not issecretvalue(ok) and ok == true, "not usable"
    end
end

for _, u in ipairs(ON_USE) do
    local item, key, spell, cooldown, category, lock, buffTime = u[1], u[2], u[3], u[4], u[5], u[6], u[7]
    local defensive = u[8]
    local twin = OFFENSIVE_TOO[item] and key .. "_offensive"
    -- its own key, so the wowsims translator does not guard the use line with `!buff.<key>.up` (the usable already does)
    local auraKey = buffTime and key .. "_buff"
    if buffTime then
        shared:RegisterAura(auraKey, { id = spell, duration = buffTime, max_stack = 1 })
    end
    local members = byCategory[category or 0]
    shared:RegisterAbility(key, {
        cast = 0,
        cooldown = cooldown,
        gcd = "off",
        copy = spell,
        item = item,
        category = category,
        categoryCooldown = lock,

        startsCombat = false,
        toggle = defensive and "defensives" or "cooldowns",

        usable = usableItem(item, auraKey),

        handler = (category or buffTime or twin) and locker(key, members, lock, auraKey, twin, cooldown),
        now = (category or buffTime) and locker(key, members, lock, auraKey),
    })
    class.trinkets[item] = { ability = key }
    if twin then
        shared:RegisterAbility(twin, {
            variantOf = key,
            cast = 0,
            cooldown = cooldown,
            gcd = "off",
            item = item,

            startsCombat = false,
            toggle = "cooldowns",

            usable = usableItem(item, auraKey),

            handler = locker(twin, members, lock, auraKey, key, cooldown),
        })
    end
end

setmetatable(class.trinkets, {
    __index = function(t, k)
        return t[0]
    end,
})
