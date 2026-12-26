-- Engine/Content.lua
-- The class content loader (restructure plan, Task 8). The Forever content lives in separate addons, all
-- load-on-demand: Hekili_Shared (the shared and race content, a dependency of every pack) and one pack per class,
-- Hekili_<Class>. At OnInitialize, before InitializeProfile, ns.LoadContent loads Hekili_Shared itself first
-- (a class with no pack still gets the shared and race content), then the player's class pack when its TOC's
-- X-Hekili-ContentAPI is this core's CONTENT_API: the version of the content surface (the Register* API,
-- Hekili.Client, the belief's environment names), bumped only when that surface changes. So the profile's defaults
-- (GetDefaults) see the class's spec and packs, as when the class files were in the core's TOC. Missing pack, mismatch or failed load: one notice, shown by ns.ContentNotice at OnEnable (Hekili:Notify
-- reads the profile, which does not exist yet), and the core runs with no class spec.
-- Pattern after Taco Dog Forever's Boot.lua class-pack loader (its shared data addon is load-on-demand and loaded
-- explicitly before the class pack; a pcall'd LoadAddOn; a notice for a class without a pack).

local addon, ns = ...
local Facade = ns.Facade
local C_AddOns, UnitClass = Facade.C_AddOns, Facade.UnitClass
local Hekili = _G[addon]
local L = ns.L
local format = string.format

-- 2 (2026-10-18): the ability fields `ladder` and `missable`, Shared:RegisterStateExpr, the aura fields `overlay`,
-- `isStealthed` and `weaponEnchant`, and Hekili_Shared's main_hand_enchant and off_hand_enchant pseudo-auras.
-- 3 (2026-10-19): a resource meta's `fsr` (the five-second rule's parts) and a regen entry's `mult`.
-- 4 (2026-10-19): the `now` verb `summonTotem` (Families/Now.lua), Hekili's signature.
-- 5 (2026-10-19): the `now` verb `summonPet` (Families/Now.lua), RegisterPets' `cap` (a counted guardian), the
-- simulation's `pet.<key>.count`, the ability field `rangedSwing` and the simulation's swings.ranged_actual,
-- swings.ranged_speed, swings.ranged_projected and swing.ranged.
-- 6 (2026-10-2x): Hekili:NewClass (one kit, one spec per talent tree, ids of the core's), RegisterTalents' first field
-- is the talent tree, kit:RegisterSetting's trailing spec keys (per-spec plan).
-- 7 (2026-10-2x): kit:RetirePacks (wowsims packs plan, Task 1).
-- 8 (2026-10-20): the ability field `refundOnAvoid` and a resource meta's number `refundOnAvoid` (central fix 7): an
-- older core's RegisterResource setfenv's every meta value, and a number raises there.
--   Since then, without a bump: the ability field `spendBase` (central fix 22); an older core ignores the key and
--   prices such a cost at or above 1 as points, silently.
-- 9 (2026-10-21): the `now` verb `dismissPet` (central fix 27) and the simulation's `pet.<resource>` (the pet's power).
-- 10 (2026-10-25): Hekili:GetLocale(addon); packs ship Locales/ (Hekili.L is gone; localization plan, Task 3).
-- 11 (2026-11-05): the aura field `enchants` (an id-less aura up while a weapon carries one of its enchant IDs); an
-- older core drops such an aura from the belief silently, so it would read down forever.
-- 12 (2026-11-08): kit:RegisterSelector (a spec and its pack from the talents; Engine/Schema/Selectors.lua): an older
-- core has no such method, so the pack's load would raise.
-- 13 (2026-11-11, aura audit C2-C5): the `now` verb `removeStack`, the aura fields `consumeIcd` and `swingHaste`, the
-- reaction outcome `land`: an older core ignores the fields, raises on the verb and refuses the outcome.
-- 14 (2026-11-11, aura audit C8-C12): the `now` names `instant`, `cast_start` and `target.health`, the ability fields
-- `onLand` and `now_finish`, `spec:RegisterGcdMod`: an older core never runs the fields, reads nil for the names and
-- raises on the call.
--   Since then, without a bump: the aura field `family` (L727); an older core ignores it and keeps the Cooldown
--   Manager's entry for the family unused, as before.
--   Since then, without a bump: the `now` verb `gain`'s third argument, a roll's spread (L481); an older core ignores
--   it and shifts the floor and the top by the average too.
--   Also without a bump: the aura fields `spellHaste`, `stats` and `statsPct` (the stat split, L971); an older core
--   ignores them and holds the out-of-combat spell haste and stats through a fight, as before.
--   Also without a bump: the ability field `refundNowOnAvoid` (L1237); an older core ignores it and keeps what the
--   ability's `now` spent after an avoid, as before.
--   Also without a bump: the regen entry fields `mp5Mult` and `energize` (CN23); an older core ignores both and keeps
--   the gear and buff MP5 at x 1 under such an entry, as before.
--   Also without a bump: the ability field `onAvoid` (L1239); an older core never runs it and keeps what the cast's
--   `now` granted through an avoid, as before.
-- 15 (2026-11-16, mana-09): a cost modifier's `talent` (RegisterCostMod: a talent's rank gates it, no `aura` needed)
-- and its `pct` / `flat` as a list by rank: an older core indexes the simulation's buff table with a nil aura key
-- (raises) and ignores a list value.
--   Since then, without a bump: the `now` name `cast_id` (item-restores-09); an older core reads nil, so a ranked
--   restore credits its first rank. Also without a bump: `cast_id` while a cast success's `spend` is priced
--   (I.CostAtCast, rp-dru); an older core reads 0 there, so a ranked spend pays the top known rank.
--   Also without a bump: Hekili:NewClass's `gcd` (dry-gcd); an older core ignores it and keeps its own class clauses.
-- 16 (2026-11-18, dry-pack-api): the ability fields `ranks` (with a field's `{ byRank = values }`) and `effect`: an
-- older core registers such an ability with no id, copy, known, handler or now.
--   Also without a bump: Shared:RegisterTtdLines (lane B8; Hekili_Shared calls it only where the core has it) and the
--   ability field `ttdBelow`; an older core sends no such hint and ignores the field.
-- 17 (2026-11-23, def-2, L1808): the ability field `variantOf` (an older core gives the variant the spell's IDs, so
-- the original's casts would map to it), Shared:RegisterSetting and the HealthOption method (spec and shared: a
-- defensive line's health threshold slider).
--   Since then, without a bump: HealthOption's second argument (an ability key naming the slider's form, def-2 review
--   Minor 4); an older core shows the ability's name alone.
--   Also without a bump: the `now` and handler verb `lockCooldown` and the ability fields `category` and
--   `categoryCooldown` (on-use trinkets); an older core reads nil for the verb, so a use's category lock raises, and
--   ignores the fields.
-- 18 (2026-11-26, lane 6, L1827): spec:RegisterTotemSlots and a resource meta's `onTarget`, `rest` and `points`, which
-- the core no longer guesses from key names: an older core raises on the call, and this core gives an older pack's
-- combo points no target binding, its energy and mana no rest at the maximum and its element names no slot.
--   Since then, without a bump: the ability field `cooldownAfter` (cooldown on event, L2012); an older core ignores it
--   and starts the cooldown at the press, as before.
--   Also without a bump: the ability field `targetOnly` (TIF-E); an older core has no Target Condition and ignores it.
--   Also without a bump: the aura field `reapplies` (L451); an older core ignores it and strikes the light, as before.
--   Also without a bump (TRK-3): the verb `use_defensive_items` (Hekili_Shared registers it), Shared:RegisterSetting's
--   `own` and `variantOf` on an item ability; an older core has no item list for the verb (its line is an unhandled
--   internal action there: not checked what it shows), still offers defensive items through use_items, shows the
--   shared setting on the Consumables card and lets the variant take its item's slots. The core and packs ship together.
--   Also without a bump: the ability field `rank` (L2234: a `variantOf` key that casts a lower rank); an older core
--   lists it as unknown (V1) and shows the key as its original, and caches IsKnown by spell ID, so a rank key sharing
--   its original's ID answers the original's `known` there.
--   Also without a bump: RegisterReaction's outcome `land` with who "player" (SHA-120 r3: a hit that landed on us); an
--   older core refuses the outcome at load.
--   Also without a bump: the `now` verb `consume` (SHA-120 r6: an onCrit's or a reaction's charge spend, its window
--   shared with `consumedBy`; r7: a second answer, the window may be open); an older core has no such name, so the
--   call raises (counted) and the rest of that function does not run: an aura that dropped `consumedBy` for the verb
--   loses no charge to hits there, a reaction that calls it before its gain gains nothing (the gain it gave before
--   r6), and an `onCrit` spends nothing.
--   Also without a bump: a selector condition's `weapon.size` (L2128: the main hand's size); an older core has no such
--   name, so the condition raises, counts as false, and the spec's default pack runs, as before.
--   Also without a bump: the `fsr` field `spiritRegen` (L2382, owner yes 12-20); `fsr` is checked strictly (V1), so an
--   older core refuses a pack that declares it at load. The core and packs ship together.
--   Also without a bump: the last argument of RegisterStateExpr, RegisterStateFunction and RegisterStateTable, and of
--   Shared:RegisterStateExpr (a state name's words for the condition editor, L2409); an older core ignores it.
--   Also without a bump: the ability field `now_impact` (LANDING-135); an older core never runs it, so a projectile's
--   stack (Winter's Chill) is never believed there, and lands the sim's `impact` late. The core and packs ship together.
local CONTENT_API = 18

local done, notice = false, nil

-- LoadAddOn(name) through a pcall (some clients raise): nil when it loaded, else the notice.
local function load(name)
    local ok, loaded, reason = pcall(C_AddOns.LoadAddOn, name)
    if not ok then
        reason = loaded
    end
    if not ok or not loaded then
        return format(L["could not load %s (%s)"], name, tostring(reason))
    end
end

-- The loads, and the notice when one fails (LoadContent below).
local function loadAll()
    notice = load("Hekili_Shared")
    if notice then
        return
    end
    local token = select(2, UnitClass("player"))
    if type(token) ~= "string" or token == "" then
        notice = L["could not read your class at load; /reload"] -- OnInitialize runs once, so nothing retries
        return
    end
    local class = token:sub(1, 1) .. token:sub(2):lower() -- WARRIOR -> Warrior
    local name = "Hekili_" .. class

    -- an addon that is not installed answers nil, or raises on some clients
    local ok, api = pcall(C_AddOns.GetAddOnMetadata, name, "X-Hekili-ContentAPI")
    if not ok or api == nil then
        notice = format(L["no Forever pack for %s; install %s"], class, name)
        return
    end
    if tonumber(api) ~= CONTENT_API then
        notice = format(
            L["%s is for content API %s, this Hekili Forever for %s; update the older one"],
            name,
            tostring(api),
            CONTENT_API
        )
        return
    end

    notice = load(name)
    if not notice then
        ns.PackAddon = name -- its string table labels its built-in priorities (Registry.PackLabel)
    end
end

--- Loads Hekili_Shared, then the player's class pack, once per session (OnInitialize, its only caller; a later call
--- does nothing). Keeps a notice when the shared content fails to load (then no pack is tried: it depends on it), the
--- class cannot be read, or the pack is not installed, declares another content API (then it is not loaded) or fails
--- to load.
--- Then runs the field registry's end-of-load checks (V3 references, V4 landing evidence: Engine/Schema/Fields.lua) over
--- every registration the content made, and closes the registry. A failure there is reported and the load goes on
--- (fable-r3-decision.md 1): the notice names it, ns.Error logs it and the client's error handler hears it; the addon
--- then runs as before the registry (an unresolved reference stays unresolved, the belief falls back on a malformed
--- `expects`). A check that raised inside a pack file (the client reported that raise) is added to the notice too.
function ns.LoadContent()
    if done then
        return
    end
    done = true
    loadAll()
    local F = ns.Fields
    local inFile = F.failed -- read before Finish, which raises through the same fail()
    local ok, err = pcall(F.Finish)
    F.closed = true -- later registrations are unchecked (Fields.lua F.Check): never a raise in combat
    for _, msg in ipairs({ inFile or false, not ok and tostring(err) or false }) do
        if msg then
            local line = format(L["a content load check failed, so that content may be incomplete: %s"], msg)
            notice = notice and (notice .. "\n" .. line) or line
        end
    end
    if F.badWords then -- a state name's refused help text (Spec.lua describe, which logged it): the content is whole
        local line = format(L["the condition editor's help for a name was left out: %s"], F.badWords)
        notice = notice and (notice .. "\n" .. line) or line
    end
    if not ok then
        err = tostring(err)
        ns.Error(err)
        local handler = geterrorhandler and geterrorhandler() -- none in a headless load
        if handler then
            handler(err)
        end
    end
end

--- Shows LoadContent's notice, once (OnEnable: the profile and the notice frame exist by then).
function ns.ContentNotice()
    if notice then
        Hekili:Notify(notice)
        notice = nil
    end
end
