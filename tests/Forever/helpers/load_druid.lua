-- tests/Forever/helpers/load_druid.lua
-- Loads Hekili_Druid/Druid.lua headless against a recording stand-in for Hekili (load_warrior.lua's shape): each
-- spec:RegisterX call is kept by method name, and the plain game reads the file captures at load answer from `game`
-- (known spells, queued spells, usability, bag counts, the shapeshift form, the time, the belief's per-hand base weapon
-- speeds). `env()` is a stand-in `state` for running the file's handlers, state functions, expressions and hooks
-- (Hekili runs them with setfenv( f, state )).
local M = {}

-- The core's registration-time derivation of `ranks` and `effect` (Engine/Schema/Spec/Ranks.lua), run on each
-- recorded ability as RegisterAbility runs it, so a class file declaring them reads the same fields here.
local Ranks = {}
assert(loadfile("src/Hekili/Engine/Schema/Spec/Ranks.lua"))("Hekili", Ranks)

--- [spellID] = the name the fake client's C_Spell.GetSpellInfo answers (unset: no info, as for a spell the client has
--- not cached); a spec fills it before M.load and empties it after.
M.SPELL_NAMES = {}

--- Loads the class file (`file`, default the Druid's, as class token `class`, default "DRUID": the Rogue's helpers
--- load theirs through it). `vs` (optional) is the VirtualState whose KnownRank the file's knownRank reads through
--- `state.knownRank` (a real one, for the strict-context specs); by default a fake answering from `game.known`. Returns `w`: `w.abilities`,
--- `w.auras` (merged by key), `w.talents`, `w.resources[powerType]` ({ models, meta }), `w.costMods` (the
--- RegisterCostMod declarations), `w.gcdMods` (RegisterGcdMod's), `w.hooks[name]`, `w.events[event]`, `w.funcs[name]`, `w.exprs[name]`,
--- `w.settings[key]` ({ default, option, specs: nil for every spec }), `w.totems` (the RegisterTotems table), `w.pets`
--- (the RegisterPets table), `w.packs` (in order: { name, version, string }), `w.options`, `w.class` and
--- `w.def` (NewClass's token and definition),
--- `w.spec` (the recording spec object), `w.state` (Hekili.State's stand-in) and `w.game`.
function M.load(vs, file, class)
    local reg = {}
    local spec = setmetatable({}, {
        __index = function(_, method)
            return function(_, ...)
                reg[method] = reg[method] or {}
                table.insert(reg[method], { ... })
                if method == "HealthOption" then -- (L1808) the core's option shape (Spec.lua ns.HealthOption)
                    return { type = "range", min = 1, max = 100, step = 1, health = (...) }
                end
            end
        end,
    })
    local game = {
        known = {},
        current = {},
        usable = {}, -- C_Spell.IsSpellUsable: [id] = { usable, noMana }
        bags = {}, -- C_Item.GetItemCount: [itemID] = count
        form = 0,
        formSpell = {},
        base = { 0, 0 }, -- VS.SwingBase: each hand's unhasted speed (0: no plain read yet)
        now = 0, -- GetTime()
        row = {}, -- the combat-log row CombatLogGetCurrentEventInfo answers
        exists = {}, -- UnitExists: [unit] = true
        dead = {}, -- UnitIsDead: [unit] = true
    }
    local w = { game = game, abilities = {}, auras = {}, resources = {}, hooks = {}, funcs = {}, exprs = {} }
    w.state = { buff = {}, swings = {} }
    w.state.talent = setmetatable({}, { -- every talent at rank 0 (the resource models' reads)
        __index = function()
            return { rank = 0, enabled = false }
        end,
    })
    local hekili = { State = w.state }
    function hekili:GetLocale()
        return require("helpers.english")
    end
    w.spec = spec
    function hekili:NewClass(token, def)
        w.class, w.def = token, def
        return spec
    end
    local fakes = {
        Hekili = hekili,
        UnitClassBase = function()
            return class or "DRUID"
        end,
        C_Spell = {
            IsCurrentSpell = function(id)
                return game.current[id] == true
            end,
            IsSpellUsable = function(id)
                local u = game.usable[id] or {}
                return u[1] == true, u[2] == true
            end,
            GetSpellInfo = function(id)
                return M.SPELL_NAMES[id] and { name = M.SPELL_NAMES[id], spellID = id } or nil
            end,
        },
        C_Item = {
            GetItemCount = function(id)
                return game.bags[id] or 0
            end,
        },
        GetShapeshiftForm = function()
            return game.form
        end,
        GetShapeshiftFormInfo = function(i)
            return 0, true, true, game.formSpell[i]
        end,
        GetTime = function()
            return game.now
        end,
        UnitExists = function(unit)
            return game.exists[unit] == true
        end,
        UnitIsDead = function(unit)
            return game.dead[unit] == true
        end,
        CombatLogGetCurrentEventInfo = function()
            return unpack(game.row, 1, 24)
        end,
        Enum = { PowerType = { Mana = 0, Rage = 1, Energy = 3, ComboPoints = 4 } },
    }
    local saved = {}
    for k, v in pairs(fakes) do
        saved[k] = rawget(_G, k) or false
        _G[k] = v
    end
    hekili.Client = fakes -- the class file reads the game through Hekili.Client (Hekili.lua)
    -- the belief's spellbook, as the file's knownRank calls it through `state` (State.lua's name)
    w.state.knownRank = vs and vs.KnownRank
        or function(ids) -- the plain known reads (`game.known`)
            for i = #ids, 1, -1 do
                if game.known[ids[i]] then
                    return i
                end
            end
            return 0
        end
    local ok, err = pcall(assert(loadfile(file or "src/Hekili_Druid/Druid.lua")))
    for k, v in pairs(saved) do
        _G[k] = v or nil
    end
    assert(ok, err)
    for _, call in ipairs(reg.RegisterAbilities or {}) do
        for k, v in pairs(call[1]) do
            Ranks.DeriveAbility(k, v, w.state.knownRank)
            w.abilities[k] = v
        end
    end
    for _, call in ipairs(reg.RegisterAuras or {}) do
        for k, v in pairs(call[1]) do
            w.auras[k] = v
        end
    end
    w.talents = reg.RegisterTalents and reg.RegisterTalents[1][1]
    w.order = {}
    for i, call in ipairs(reg.RegisterResource or {}) do
        w.order[i] = call[1]
        w.resources[call[1]] = { models = call[2], meta = call[4] }
    end
    w.costMods = {}
    for i, call in ipairs(reg.RegisterCostMod or {}) do
        w.costMods[i] = call[1]
    end
    w.gcdMods = {}
    for i, call in ipairs(reg.RegisterGcdMod or {}) do
        w.gcdMods[i] = call[1]
    end
    w.events = {}
    for _, call in ipairs(reg.RegisterEvent or {}) do
        w.events[call[1]] = call[2]
    end
    for _, call in ipairs(reg.RegisterHook or {}) do
        w.hooks[call[1]] = call[2]
    end
    for _, call in ipairs(reg.RegisterStateFunction or {}) do
        w.funcs[call[1]] = call[2]
    end
    for _, call in ipairs(reg.RegisterStateExpr or {}) do
        w.exprs[call[1]] = call[2]
    end
    w.settings = {}
    w.settingCalls = reg.RegisterSetting or {} -- each call's arguments (key, default, option, spec keys...), in order
    for _, call in ipairs(reg.RegisterSetting or {}) do
        local prev, specs = w.settings[call[1]], call[4] and { unpack(call, 4) } or nil
        -- the same key registered per spec (an imported list's setting): one entry, every spec; the first's default
        if prev and prev.specs and specs then
            for _, k in ipairs(specs) do
                table.insert(prev.specs, k)
            end
        else
            w.settings[call[1]] = { default = call[2], option = call[3], specs = specs }
        end
    end
    w.totems = reg.RegisterTotems and reg.RegisterTotems[1][1]
    w.pets = reg.RegisterPets and reg.RegisterPets[1][1]
    w.packs = reg.RegisterPack or {}
    w.retired = reg.RetirePacks and reg.RetirePacks[1][1]
    w.options = reg.RegisterOptions and reg.RegisterOptions[1][1]
    w.gear, w.setBonuses = reg.RegisterGear or {}, reg.RegisterSetBonus or {} -- the calls' arguments, in order
    w.reactions = {} -- RegisterReaction's records by name
    for _, call in ipairs(reg.RegisterReaction or {}) do
        w.reactions[call[1]] = call[2]
    end
    w.windows = {} -- RegisterWindow's records by name
    for _, call in ipairs(reg.RegisterWindow or {}) do
        w.windows[call[1]] = call[2]
    end
    return w
end

-- A pool fake whose floor and ceiling (`lo`, `hi`: the sim's streams, border batch 2) mirror the one `current` a test sets.
local poolMeta = {
    __index = function(t, k)
        if k == "lo" or k == "hi" then
            return t.current
        end
        return nil
    end,
}
local function pool(fields)
    return setmetatable(fields, poolMeta)
end

local function default(value)
    return setmetatable({}, {
        __index = function()
            return value
        end,
    })
end

--- A stand-in `state` that records applyBuff/applyDebuff (into `applied`, durations and stacks by key), removeBuff,
--- removeDebuff, removeStack, addStack, setCooldown (into `cooldowns`), spend and gain, with every talent at rank 0,
--- every aura down and every cooldown ready, the settings at their defaults. The class file's state functions are bound
--- to it.
function M.env(w)
    local e = { applied = {}, durations = {}, stacks = {}, removed = {}, spent = {}, gained = {}, added = {} }
    -- the bare reads a pack function resolves in its environment, as the stand-in's state answers them
    function e.knownRank(ids)
        return w.state.knownRank(ids)
    end
    function e.stat(...)
        return w.state.stat(...)
    end
    e.talent = default({ rank = 0, enabled = false })
    e.buff = default({ up = false, remains = 0, stack = 0, applied = 0 })
    e.debuff = e.buff
    e.cooldown = default({ remains = 0 })
    e.action = default({ cost = 0 })
    e.settings = {}
    for k, s in pairs(w.settings) do
        e.settings[k] = s.default
    end
    e.energy = pool({ current = 100, max = 100, regen = 10 })
    e.rage = pool({ current = 50 })
    e.mana = { current = 1000 }
    e.combo_points = { current = 0 }
    e.combat, e.active_enemies, e.group = 0, 1, false
    e.set_bonus, e.equipped = default(0), default(false) -- no gear headless (State.lua's)
    e.level = 60 -- Hekili's state.level (UnitLevel), the belief's `level` (Families/Now.lua)
    e.victim_channel = false -- the belief's, outside a "kill" reaction (Families/Now.lua)
    e.instant, e.cast_start = false, 0 -- the belief's `now`-only names, as Families/Now.lua seeds them
    e.pairs, e.ipairs = pairs, ipairs -- Hekili's state has them (State.lua)
    e.min = math.min -- state.min (State.lua)
    -- no duration: the aura's own duration function (the belief's `now` does the same)
    local function auraDuration(key, duration)
        local a = w.auras[key]
        if duration == nil and a and type(a.duration) == "function" then
            return M.run(a.duration, e)
        end
        return duration
    end
    function e.applyBuff(key, duration)
        duration = auraDuration(key, duration)
        table.insert(e.applied, key)
        e.durations[key] = duration
    end
    function e.applyDebuff(_, key, duration, stacks)
        duration = auraDuration(key, duration)
        table.insert(e.applied, key)
        e.durations[key], e.stacks[key] = duration, stacks
    end
    function e.removeBuff(key)
        table.insert(e.removed, key)
    end
    e.removeStack = e.removeBuff
    function e.removeDebuff(_, key)
        table.insert(e.removed, key)
    end
    function e.addStack(key, _, n)
        table.insert(e.added, { key, n })
    end
    e.cooldowns = {}
    function e.setCooldown(key, t)
        table.insert(e.cooldowns, { key, t })
    end
    function e.interrupt() end -- the target's cast ends (State.lua interrupt): a kick's handler
    function e.spend(n, resource)
        table.insert(e.spent, { n, resource })
    end
    function e.gain(n, resource, spread) -- spread: the `now` context's roll half-width (nil: none)
        table.insert(e.gained, { n, resource, spread })
    end
    e.reset = {} -- the belief's resetResource (Families/Now.lua): { resource, amount, upto } in call order
    function e.resetResource(resource, amount, upto)
        table.insert(e.reset, { resource, amount, upto or 0 })
    end
    e.opened, e.closed = {}, {} -- the window verbs (openWindow / closeWindow), by name in call order
    function e.openWindow(name)
        table.insert(e.opened, name)
    end
    function e.closeWindow(name)
        table.insert(e.closed, name)
    end
    for k, f in pairs(w.funcs) do
        e[k] = setfenv(f, e)
    end
    return e
end

--- Runs `f` (a field function of the class file) in `e`; a non-function is returned as is.
function M.run(f, e, ...)
    if type(f) ~= "function" then
        return f
    end
    return setfenv(f, e)(...)
end

return M
