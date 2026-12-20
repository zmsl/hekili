-- Engine/Schema/Tracked.lua
-- The tracked set (VirtualState spec §3.6, decision 8; border batch 3): what the belief tracks, built from the active
-- spec's registrations (class.*, the race pack's modifiers, the passives, the providers) and handed to
-- it through ns.VirtualState.Build(def), the core's one build-time call into the belief. `def` carries plain records
-- (border batch 4, the owner's design 2026-11-01): no metatable, never a live Hekili table. Each field is a value, a
-- function the belief runs in its own `now` context, or absent; Spec.lua's `funcs` are flattened in beside the raw
-- fields, and the belief never runs auraRegen's `last`/`stop` or the flattened `handler`, `cast`, `known`. A function field may carry a static value the core computes under `state` once the talents are known
-- (ns.TrackedStatics, after ns.updateTalents): the belief's order is the function in its context, then the static only
-- if it raised (a working function's nil is its answer), then 0. Nothing in `def` runs under `state` at runtime: the
-- belief swaps a function's environment for the call (I.Eval, Game/State/Families/Casts.lua; `now`, `onCrit`, `taken` and
-- a window's `evaluator` are bound to the context), and no function it evaluates captures `state`, `Hekili` or `class`
-- (tests/Forever/plain_records_spec.lua). What only the core knows arrives as a number (`fsrOf`). The declared gear
-- crosses as data (`def.gear`: keys and item or aura IDs); the belief reads the equipment itself. Allocates;
-- SpecializationChanged only.

local addon, ns = ...
local Hekili = _G[addon]
local class = Hekili.Class
local state = Hekili.State
local insert, sort = table.insert, table.sort
local floor = math.floor

local function wipe(t)
    for k in pairs(t) do
        t[k] = nil
    end
end

local def = {
    abilities = {},
    abilityIds = {},
    abilitySlot = {},
    rankIds = {}, -- each rank variant's own spell ID (`rank`, L2234): a cast of it below the known top rank is no Cooldown Manager verdict
    resources = {},
    auras = {},
    auraIds = {},
    talents = {},
    units = {},
    pets = {}, -- the guardians: { key, cap, duration, slot } of each pet registered with a `cap` (Families/Pets.lua)
    providers = {}, -- outcomes, presence, viewer, bands, interruptTiming (providersOf), interruptGcd
    settings = {}, -- the spec's settings as plain values (Families/Now.lua's `settings`; refreshed by Hekili:SettingsChanged)
    windows = {}, -- the rotation windows (RegisterWindow's records; `steps` as ability indexes): Families/Windows.lua
    reactions = {}, -- RegisterReaction's records { key, who, outcome, hand, now }: Families/Now.lua (no ability index)
    gear = {}, -- the declared gear (spec:RegisterGear's sets and items, spec:RegisterSetBonus's bonuses): Families/Gear.lua
    gcdMods = {}, -- the GCD modifiers { aura, pct, spells } (Engine/Schema/Races.lua; aura audit C12): Families/Casts.lua
    totemSlots = {}, -- RegisterTotemSlots' client slot by element name (Families/Now.lua's totem.<element>, summonTotem)
}
local LISTS = {
    "abilities",
    "abilityIds",
    "abilitySlot",
    "rankIds",
    "resources",
    "auras",
    "auraIds",
    "talents",
    "units",
    "pets",
    "windows",
    "reactions",
    "gear",
    "gcdMods",
    "totemSlots",
}

local HANDS = { mainhand = 1, offhand = 2 }
-- a test's stand-in class may have no `pets`, `windows`, `reactions`, `gear` or `setBonuses`
local NO_PETS, NO_WINDOWS, NO_GEAR = {}, {}, {}
-- The sim's own generated entries (Spec/Regen.lua RegisterResource: the stepped decay and the hits taken), reserved names
-- the walk below skips: they are no regen entries of the belief.
local DECAY, TAKEN = "__decay", "__taken"

-- The passives (RegisterAbility{ passive = true }): spells the spellbook knows and the player never casts; the belief
-- tracks their known rank, the sim never sees them. Load time; never cleared (one session, one class).
local passives = {}
function ns.TrackPassive(id)
    insert(passives, id)
end

local function index(t, k)
    return t[k]
end

-- The spell IDs of a registration: its `id`, then its `copy` IDs (rank order), positive numbers only. `get` reads a
-- field (default: an index, as the build does; Fields.lua passes rawget, which runs no aura's onLoad).
local function idsOf(obj, get)
    get = get or index
    local ids = {}
    local id = get(obj, "id")
    if type(id) == "number" and id > 0 then
        ids[1] = id
    end
    local copy = get(obj, "copy")
    if type(copy) == "number" and copy > 0 then
        ids[#ids + 1] = copy
    elseif type(copy) == "table" then
        for _, v in ipairs(copy) do
            if type(v) == "number" and v > 0 then
                ids[#ids + 1] = v
            end
        end
    end
    return ids
end

--- The spell IDs the build tracks aura `a` by when it is registered under key `k`, or nil when the build hands the
--- belief no record of it: a primary key (not a copy key), a positive spell ID (its id or a copy), or the id-less
--- weapon-enchant exception (C4: RegisterAura's negative pseudo-ID). The field registry's V4 (Fields.lua) finds its
--- aura by the same rule, with `get` = rawget at load.
function ns.TrackedAuraIds(a, k, get)
    get = get or index
    if get(a, "key") ~= k then
        return
    end
    local ids = idsOf(a, get)
    local enchant = rawget(a, "weaponEnchant") ~= nil or type(rawget(a, "enchants")) == "table"
    if #ids == 0 and enchant and type(get(a, "id")) == "number" then
        ids[1] = get(a, "id") -- an id-less weapon-enchant aura (C4): RegisterAura's negative pseudo-ID
    end
    if #ids > 0 then
        return ids
    end
end

-- A plain copy of `v`: a table's raw fields by value, its sub-tables copied the same way (a `copy` list, `consumedBy`,
-- a resource meta), never its metatable; a cycle maps to the copy already made. Functions and scalars as they are.
local function plain(v, seen)
    if type(v) ~= "table" then
        return v
    end
    if seen[v] then
        return seen[v]
    end
    local out = {}
    seen[v] = out
    for k, x in pairs(v) do
        out[k] = plain(x, seen)
    end
    return out
end

-- The plain record of registration `a` (an ability or an aura): its raw fields, then Spec.lua's `funcs` flattened in
-- (a declared function beside the values; a raw field of the same name wins). `spend` is the cost as declared (Races.lua's
-- Wrap keeps it as `declaredSpend`; the sim's wrapped `spend` and `baseSpend` are its own). `onLoad` is a client read of
-- the core's, never the belief's.
local function recordOf(a)
    local rec = plain(a, {})
    local declared = rawget(a, "declaredSpend")
    if declared ~= nil then
        rec.spend = declared
    end
    local funcs = rawget(a, "funcs")
    rec.funcs = nil
    if type(funcs) == "table" then
        for k, f in pairs(funcs) do
            if rec[k] == nil then
                rec[k] = f
            end
        end
    end
    rec.baseSpend, rec.declaredSpend, rec.onLoad = nil, nil, nil
    return rec
end

-- The five-second rule's parts as numbers, read here: they depend on the spec's tree, the core's fact (a function of
-- a pack names `state.spec`), and only a spec change moves them. A raise is reported and leaves the part out (inert).
-- The static `share` and the whole spirit regen `spiritRegen` (L2382) stay functions: they follow talent ranks and the
-- belief's out-of-combat Spirit, which only the belief knows after its talent walk (ns.updateTalents runs after the
-- build); the belief reads them in its own context (Families/Resources.lua refresh).
local BELIEF_READ = { share = true, spiritRegen = true }
local function fsrOf(meta)
    local fsr = plain(meta.fsr, {})
    if type(fsr) == "table" then
        for k, v in pairs(fsr) do
            if type(v) == "function" and not BELIEF_READ[k] then
                local ok, n = pcall(v)
                if not ok then
                    ns.Error("Tracked: fsr." .. tostring(k) .. ": " .. tostring(n))
                end
                fsr[k] = ok and n or nil
            end
        end
    end
    return fsr
end

local function sortedKeys(t)
    local keys = {}
    for k in pairs(t) do
        if type(k) == "string" then
            keys[#keys + 1] = k
        end
    end
    sort(keys)
    return keys
end

-- (providers spec §3.4, decision 82) The build config's providers. The router is always injected; without the viewer
-- leaf it covers nothing (the Default path). No engine where a test loads the schema alone.
local NO_META, NO_SETTINGS = {}, {}
-- The active spec's effective setting values (the settings store, Engine/Settings.lua: saved for its selected priority,
-- else the default) rebuilt into Engine.effective, which the sim's `state.settings` reads (Sim/State.lua mt_settings),
-- and copied as plain values into def.settings, which Families/Now.lua's `settings` reads: a pack's `usable` may gate
-- on one (`settings.behind`). Refreshed by Hekili:SettingsChanged: a setting written, the spec, its priority or the
-- profile changed.
local function settingsOf()
    local e = Hekili.Engine
    local specs = e and e.settings.specs
    local id = state and state.spec and state.spec.id
    local spec = specs and id and rawget(specs, id)
    local reg = class.specs and class.specs[id or 0]
    local src = e and e.FillSettings(e.effective, spec, reg and reg.settings, ns.PackID(spec and spec.package))
        or NO_SETTINGS
    local dst = def.settings
    wipe(dst)
    for k, v in pairs(src) do
        dst[k] = v
    end
end

--- A spec setting, the spec's priority or the profile changed (the store's writes, Options/ChatCommands.lua, the
--- priority switches): the effective values and the belief's plain copy follow. No rebuild.
function Hekili:SettingsChanged()
    settingsOf()
end

-- The fields a pack may declare as a function and the belief prices with: each gets a static value computed under
-- `state` once the talents are known (ns.TrackedStatics), the live game's safety net when its function raises in the
-- belief's context (the test suite fails on the raise itself).
local STATIC_FIELDS = { "cooldown", "spend", "gcdTime" }

--- Fills each ability record's `static` (by field, a number) from its declared functions under `state`. Called by
--- Hekili:SpecializationChanged AFTER ns.updateTalents (a static computed at Build would see the previous spec's talent
--- ranks: Build must precede updateTalents, whose ranks come from the belief's talent walk in Build). Allocates;
--- SpecializationChanged only.
function ns.TrackedStatics()
    for i = 1, #def.abilities do
        local rec = def.abilities[i]
        rec.static = nil
        for _, field in ipairs(STATIC_FIELDS) do
            local f = rec[field]
            if type(f) == "function" then
                local ok, v = pcall(f)
                if ok and type(v) == "number" then
                    rec.static = rec.static or {}
                    rec.static[field] = v
                end
            end
        end
    end
end

local function providersOf()
    -- no option for the adaptive providers (cdm-default decision 107): the Outcomes provider is the default one and the
    -- Cooldown Manager is on unless the debug-only session switch Hekili.cdmOff is true; a saved value is ignored. The
    -- hidden-value bands likewise unless Hekili.bandOff is true (bands integration design 5.1; read from lane B1 on).
    -- The Interrupt Timing (seconds, a plain number): an edge of the target cast's band (Sources/Bands.lua, L2110).
    local toggles = Hekili.Engine and Hekili.Engine.settings.toggles
    local timing = toggles and toggles.interrupts and toggles.interrupts.castRemainingThreshold
    return "default",
        "router",
        Hekili.cdmOff ~= true,
        Hekili.bandOff ~= true,
        type(timing) == "number" and timing or 0.25
end

-- (L2115) The player's standard GCD (state.gcdStandard) when the class has an interrupt that triggers one (readyTime
-- the engine's timeToInterrupt, state.gcdOf > 0), else 0: def.providers.interruptGcd, the target cast band's edge at
-- it plus the Interrupt Timing (Sources/Bands.lua).
-- shortcut: read at the build and at ProvidersChanged, so a haste or form change since is not followed (a crossing
-- above the threshold still gives the exact end); upgrade if a hasted GCD makes a kick late in game.
local function interruptGcd()
    for k, a in pairs(class.abilities) do
        if type(k) == "string" and a.key == k and a.funcs and a.funcs.readyTime == state.timeToInterrupt then
            local ok, g = pcall(state.gcdOf, k)
            if ok and type(g) == "number" and g > 0 then
                local ok2, std = pcall(state.gcdStandard)
                return ok2 and type(std) == "number" and std > 0 and std < math.huge and std or 0
            end
        end
    end
    return 0
end

-- (cdm-panel) The Cooldown Manager switch of aura record `rec` (the Cooldown Manager panel, Options.lua): the profile's
-- per-spec value by aura key when set (profile.specs[id].cdm[key]), else the pack's `cdm = false` (RegisterAura data,
-- copied raw by recordOf), else on (nil). False: the leaf maps none of the aura's items (Presence/CooldownViewer.lua).
local function cdmOf(rec)
    local e = Hekili.Engine
    local specs = e and e.settings.specs
    local spec = specs and state and state.spec and specs[state.spec.id]
    local cdm = type(spec) == "table" and spec.cdm
    if type(cdm) == "table" and type(cdm[rec.key]) == "boolean" then
        return cdm[rec.key]
    end
    local aura = class.auras[rec.key]
    if aura and rawget(aura, "cdm") == false then
        return false
    end
    return nil
end

local resolveApl -- below: the APL windows' records with this build's ability indexes
local resolveBands -- below: the APL band points by this spec's power types
local function buildDef()
    for _, name in ipairs(LISTS) do
        wipe(def[name])
    end
    local pv = def.providers
    pv.outcomes, pv.presence, pv.viewer, pv.bands, pv.interruptTiming = providersOf()
    pv.interruptGcd = interruptGcd()
    def.school = ns.SCHOOL -- the spell schools by name (Families/Expect.lua compiles an ability's `school` to the mask)
    def.error = ns.Error -- the core's error channel (Sources/Forms.lua warns once per untracked form)
    -- the game constants, defined once in Engine/Sim/Constants.lua (border batch 3 item 4): the five-second rule's
    -- window (Families/Resources.lua), the GCD spell (Sources/Spellbook.lua, the facade) and the usability oracle's lag
    -- (Events/Melee.lua)
    def.fsr, def.gcdSpell, def.oracleMin = ns.FSR, ns.GCD_SPELL, ns.ORACLE_MIN
    local slotByKey = {}
    for _, k in ipairs(sortedKeys(class.resources)) do
        local r = class.resources[k]
        local swing, value, offValue, auraRegen, swingAura = 0, nil, nil, nil, nil
        local crit, offCrit -- a white crit's extra amount by hand (Resources.lua, I.SwingCrit)
        local width, offWidth -- a swing value's half-width by hand: a proc the belief cannot see (I.SwingWidth)
        local critMay, offCritMay -- what a crit may add besides, by hand: the top only (L1969; I.SwingCritMay)
        local taken -- the paying entry's gain from a hit on the player (Resources.lua, tank design §1.2)
        local model = r.state and r.state.regenModel
        if model then
            for name, m in pairs(model) do
                if m.forecastOnly then -- luacheck: ignore 542
                    -- the sim's forecast only: the belief pays it another way (a reaction), so it never reads it
                elseif m.swing == "offhand" then
                    offValue, offCrit, offWidth, offCritMay = m.value, m.crit, m.width, m.critMay
                elseif m.swing and HANDS[m.swing] and swing == 0 then
                    swing, value, swingAura = HANDS[m.swing], m.value, m.aura -- `aura`: swings pay only while it is up
                    crit, width, taken, critMay = m.crit, m.width, m.taken, m.critMay
                elseif
                    name ~= DECAY
                    and name ~= TAKEN
                    and not (m.swing or m.debuff or m.channel or m.spec or m.equip or m.set_bonus or m.setting)
                then
                    auraRegen = auraRegen or {}
                    -- a player aura's regen { aura, interval, value }, or without `aura` a periodic one credited in
                    -- combat; either may name a `talent` (Resources.lua). Hekili's other gates are unseen there, so an
                    -- entry with one is not forwarded.
                    auraRegen[#auraRegen + 1] = plain(m, {})
                end
            end
        end
        if swing == 0 and offValue ~= nil then
            swing, value, offValue, crit, offCrit = 2, offValue, nil, offCrit, nil -- the off hand alone pays it
            width, offWidth = offWidth, nil
            critMay, offCritMay = offCritMay, nil
        end
        local meta = r.state and r.state.meta or NO_META
        local d = {
            key = k,
            type = r.type,
            token = k:upper(),
            -- the pack's declarations (lane 6, L1827 rows 1-2; Engine/Schema/Fields.lua): L90, the game binds the count
            -- to one target, so only the current target's is usable (GetComboPoints("player", "target"); the pool
            -- UnitPower answers survives a swap: Sources/Power.lua); a regenerating pool rests at its maximum
            onTarget = meta.onTarget == true,
            max = meta.max or 100, -- a number, or a function the belief runs in its context
            rest = meta.rest == "max", -- a flag (Resources.lua)
            swing = swing,
            swingValue = value,
            swingOff = offValue,
            swingCrit = crit,
            swingOffCrit = offCrit,
            swingWidth = width,
            swingOffWidth = offWidth,
            swingCritMay = critMay,
            swingOffCritMay = offCritMay,
            swingAura = swingAura,
            taken = taken,
            auraRegen = auraRegen,
            decay = meta.decay, -- out-of-combat loss per second (Resources.lua)
            decayInterval = meta.decayInterval, -- seconds per quantum (stepped)
            fsr = fsrOf(meta), -- the five-second rule's parts, numbers (Resources.lua, C3)
            -- the class's default share of an avoided cast's cost given back, for an ability with `refundOnAvoid = true`
            -- (a number, 0-1; Families/Now.lua's Obs.Avoided); the sim never reads it: it does not roll avoidance
            refundOnAvoid = meta.refundOnAvoid,
            base = meta.base, -- the pool's base power (Families/Casts.lua)
            -- the declared base rate a second (Resources.lua seeds and calibrates against it until a plain rate read);
            -- a number only: a function meta field is the sim's state override
            regen = type(meta.regen) == "number" and meta.regen or nil,
            mult = plain(r.state and r.state.regenMult, {}), -- the rate multipliers, out of the regen model (Spec.lua, C3b)
        }
        insert(def.resources, d)
        slotByKey[k] = #def.resources
        -- the race pack's resource and cost modifiers (Engine/Schema/Races.lua, event-facade spec §12b): every resource of the class,
        -- but a maximum modifier never scales a point resource (the meta's `points`, lane 6, L1827 row 3)
        local race = ns.raceMods
        if race then
            d.maxMods = meta.points ~= true and plain(race.maxMods, {}) or nil
            d.costMods = plain(race.costMods, {})
            -- the race's regen entries on this resource (Races.lua RegisterRegenMod), after the class's (`mult` is a copy:
            -- a rebuild never appends to the class's own `regenMult`)
            for _, e in ipairs(race.regenMods or {}) do
                if e.resource == k then
                    d.mult = d.mult or {}
                    insert(d.mult, plain(e, {}))
                end
            end
        end
    end
    for _, k in ipairs(sortedKeys(class.abilities)) do
        local a = class.abilities[k]
        if a.key == k and rawget(a, "rank") and type(a.id) == "number" then
            insert(def.rankIds, a.id)
        end
        if a.key == k and k ~= "global_cooldown" and not a.variantOf then -- a variant's casts are its original's (L1808)
            local ids = idsOf(a)
            if #ids > 0 then
                local rec = recordOf(a)
                insert(def.abilities, rec)
                def.abilityIds[#def.abilities] = ids
                local slot = rec.spend ~= nil and slotByKey[rec.spendType or class.primaryResource] or 0
                def.abilitySlot[#def.abilities] = slot
            end
        end
    end
    for _, id in ipairs(passives) do
        insert(def.abilities, { key = "track_" .. id, id = id, cooldown = 0 })
        def.abilityIds[#def.abilities] = { id }
        def.abilitySlot[#def.abilities] = 0
    end
    for _, m in ipairs(ns.raceMods and ns.raceMods.gcdMods or NO_GEAR) do
        local rec = plain(m, {})
        rec.scope = nil -- the sim's scope cache (Races.lua inScope)
        insert(def.gcdMods, rec)
    end
    for _, k in ipairs(sortedKeys(class.auras)) do
        local a = class.auras[k]
        local ids = ns.TrackedAuraIds(a, k)
        if ids then
            local rec = recordOf(a)
            rec.cdm = cdmOf(rec)
            insert(def.auras, rec)
            def.auraIds[#def.auras] = ids
        end
    end
    local seen = {}
    for _, k in ipairs(sortedKeys(class.talents)) do
        local v = class.talents[k]
        if type(v) == "table" and type(v[2]) == "number" and not seen[v[2]] then
            seen[v[2]] = true
            insert(def.talents, { key = k, spell = v[2], max = v[3] or 1 })
        end
    end
    -- the declared gear (gear-aware spec §4): an item's or a set's piece IDs (RegisterGear's array part), a bonus's aura
    -- spell (RegisterSetBonus); the belief reads the equipment itself (Sources/Gear.lua)
    for _, k in ipairs(sortedKeys(class.gear or NO_GEAR)) do
        local items = {}
        for _, id in ipairs(class.gear[k]) do
            if type(id) == "number" then
                items[#items + 1] = id
            end
        end
        insert(def.gear, { key = k, items = items })
    end
    for _, k in ipairs(sortedKeys(class.setBonuses or NO_GEAR)) do
        local spell = class.setBonuses[k]
        if type(spell) == "number" then
            insert(def.gear, { key = k, aura = spell })
        end
    end
    for elem, slot in pairs(class.totemSlots or NO_PETS) do -- a plain copy (lane 6, L1827 row 5)
        def.totemSlots[elem] = slot
    end
    for _, k in ipairs(sortedKeys(class.pets or NO_PETS)) do
        local p = class.pets[k]
        if p.token == k and type(p.cap) == "number" and p.cap >= 1 then -- its token's entry, not an alias's
            insert(def.pets, { key = k, cap = floor(p.cap), duration = p.duration, slot = p.slot })
        end
    end
    -- the windows, a step's key resolved to its ability index (0: an ability the belief does not track, never due)
    local indexOf = {}
    for i = 1, #def.abilities do
        indexOf[def.abilities[i].key] = i
    end
    for _, k in ipairs(sortedKeys(class.windows or NO_WINDOWS)) do
        local rec = recordOf(class.windows[k])
        rec.unlisted = nil -- the options' and priorities' concern (RegisterWindow), not the belief's
        for i = 1, rec.steps and #rec.steps or 0 do
            rec.steps[i] = indexOf[rec.steps[i]] or 0
        end
        insert(def.windows, rec)
    end
    for _, k in ipairs(sortedKeys(class.reactions or NO_WINDOWS)) do
        insert(def.reactions, recordOf(class.reactions[k])) -- its `now` crosses as the function itself
    end
    def.units[1], def.units[2] = "player", "target"
    resolveApl() -- this build's ability indexes for the sequences' steps
    resolveBands()
    settingsOf()
end

--- (providers spec §3.4, decision 82; audit E17) The providers' inputs changed (Hekili.cdmOff, Hekili.bandOff, the
--- harness's arms, the Interrupt Timing): the build's providers follow providersOf; the belief swaps at its next drain (out of combat; at
--- combat end otherwise), keeping its records. Never a rebuild.
function Hekili:ProvidersChanged()
    local pv = def.providers
    pv.outcomes, pv.presence, pv.viewer, pv.bands, pv.interruptTiming = providersOf()
    pv.interruptGcd = interruptGcd()
end

--- (cdm-panel) A Cooldown Manager switch changed (the Cooldown Manager panel's setters): each aura record's `cdm`
--- follows the profile, and def.providers.cdmGen moves so the belief re-activates the presence provider at its next
--- drain, out of combat (at combat end otherwise: Belief.lua I.SetProviders): the leaf rebuilds its map. Never a rebuild.
function Hekili:CdmSwitchChanged()
    for j = 1, #def.auras do
        def.auras[j].cdm = cdmOf(def.auras[j])
    end
    def.providers.cdmGen = (def.providers.cdmGen or 0) + 1
end

--- (windows design v6 §9) The active pack's APL window records (Engine/Sim/Scripts.lua CheckWindows) and the
--- operations bound: a new generation, which the belief applies at its next Drain out of combat (after combat end
--- otherwise; a full Build at once). Never a rebuild here.
-- A sequence's `steps` (ability keys, Scripts.lua) as ability indexes of this build (0: untracked, never due), into
-- new records: the compiler's own records are never changed (they are re-applied after a spec change).
resolveApl = function()
    local src, indexOf, out = def.aplSource or {}, {}, {}
    for i = 1, #def.abilities do
        indexOf[def.abilities[i].key] = i
    end
    for i, r in ipairs(src) do
        if r.steps then
            local rec = {}
            for k, v in pairs(r) do
                rec[k] = v
            end
            rec.steps = {}
            for k, key in ipairs(r.steps) do
                rec.steps[k] = indexOf[key] or 0
            end
            out[i] = rec
        else
            out[i] = r
        end
    end
    def.aplWindows = out
end

function ns.SetAplWindows(records, cap)
    def.aplSource, def.aplOpCap, def.aplGen = records, cap, (def.aplGen or 0) + 1
    resolveApl()
end

--- (bands integration design 3.3, lane B7) The active priority's harvested thresholds (Scripts.lua
--- scripts:ApplyBands: { [resource key] = { points, deficit, pct } }, sorted plain numbers, a resource over the cap
--- already left out) as def.bandPoints = { [powerType] = { points, deficit, pct } } at a new def.bandGen; a key that
--- is not a resource of this spec is dropped. Every build re-maps them and moves the generation (buildDef). The
--- player's buffs' stack edges (lane aura-stacks, L2023; PackBands' second return) go as def.bandStacks =
--- { [aura key] = { edge, ... } } at the same generation, by the tracked aura's own key (an alias resolved), one the
--- build does not track dropped.
local bandSource, stackSource = {}, {}
resolveBands = function()
    local out, stacks, tracked = {}, {}, {}
    for key, e in pairs(bandSource) do
        local r = class.resources[key]
        if r and type(r.type) == "number" then
            out[r.type] = { points = e.points, deficit = e.deficit, pct = e.pct }
        end
    end
    for j = 1, #def.auras do
        tracked[def.auras[j].key] = true
    end
    for key, edges in pairs(stackSource) do
        local a = class.auras[key]
        local k = a and rawget(a, "key") or key
        if tracked[k] then
            stacks[k] = edges
        end
    end
    def.bandPoints, def.bandStacks, def.bandGen = out, stacks, (def.bandGen or 0) + 1
end

function ns.SetAplBands(records, stacks)
    bandSource, stackSource = records, stacks or {}
    resolveBands()
end

--- Rebuilds the belief's tracked set from the active spec (decision 8). Called at the end of
--- Hekili:SpecializationChanged, after every registration. Allocates; SpecializationChanged only.
function ns.BuildTracked()
    buildDef()
    ns.VirtualState.Build(def)
end
