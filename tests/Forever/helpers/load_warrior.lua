-- tests/Forever/helpers/load_warrior.lua
-- Loads Hekili_Warrior/Warrior.lua headless against a recording stand-in for Hekili: each spec:RegisterX call is
-- kept by method name, and the plain game reads the file captures at load answer from `game` (known spells, queued
-- spells, usability, the shapeshift form, the belief's per-hand base weapon speeds). `env()` is a stand-in `state` for running
-- the file's handlers, state functions and hooks (Hekili runs them with setfenv( f, state )).
local M = {}

-- The core's registration-time derivation of `ranks` and `effect` (Engine/Schema/Spec/Ranks.lua), run on each
-- recorded ability as RegisterAbility runs it, so a class file declaring them reads the same fields here.
local Ranks = {}
assert(loadfile("src/Hekili/Engine/Schema/Spec/Ranks.lua"))("Hekili", Ranks)

--- Loads the class file. Returns `w`: `w.abilities`, `w.auras` (merged by key), `w.talents`, `w.resource`
--- ({ powerType, models }), `w.hooks[name]`, `w.events[event]` (spec:RegisterEvent's handlers), `w.funcs[name]`,
--- `w.exprs[name]`, `w.settings[key]` ({ default, option, specs: nil for every spec }), `w.packs` (in order: { name,
--- version, string }), `w.options`, `w.class` and `w.def` (NewClass's token and definition), `w.state`
--- (Hekili.State's stand-in, its knownRank, swingBase, stat and healthMax answering from `game`) and `w.game`.
--- `w.passives`: spec:RegisterAbility's single registrations (the passives).
function M.load()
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
        usable = {},
        noMana = {},
        form = 0,
        formSpell = {},
        base = { 0, 0 }, -- VS.SwingBase: each hand's unhasted speed (0: no plain read yet)
        stat = {}, -- VS.Stat: [api name] = its cached returns (default zeros)
        healthMax = 100, -- VS.HealthMax("player")
        now = 0, -- GetTime()
        row = {}, -- the combat-log row CombatLogGetCurrentEventInfo answers
    }
    local w = { game = game, abilities = {}, auras = {}, hooks = {}, funcs = {}, exprs = {} }
    w.state = { main_hand = { size = 2 }, equipped = {}, timeToInterrupt = function() end }
    w.state.weapon = w.state.main_hand
    local hekili = { State = w.state }
    function hekili:GetLocale()
        return require("helpers.english")
    end
    function hekili:NewClass(token, def)
        w.class, w.def = token, def
        return spec
    end
    local fakes = {
        Hekili = hekili,
        UnitClassBase = function()
            return "WARRIOR"
        end,
        C_SpellBook = {
            IsSpellKnown = function(id)
                return game.known[id] == true
            end,
        },
        C_Spell = {
            IsCurrentSpell = function(id)
                return game.current[id] == true
            end,
            IsSpellUsable = function(id)
                return game.usable[id] == true, game.noMana[id] == true
            end,
        },
        GetShapeshiftForm = function()
            return game.form
        end,
        GetShapeshiftFormInfo = function(i)
            return 0, true, true, game.formSpell[i]
        end,
        issecretvalue = function()
            return false
        end,
        GetTime = function()
            return game.now
        end,
        CombatLogGetCurrentEventInfo = function()
            return unpack(game.row, 1, 24)
        end,
        Enum = { PowerType = { Rage = 1 } },
    }
    local saved = {}
    for k, v in pairs(fakes) do
        saved[k] = rawget(_G, k) or false
        _G[k] = v
    end
    hekili.Client = fakes -- the class file reads the game through Hekili.Client (Hekili.lua)
    -- the belief's reads, as the file's helpers call them through `state` (State.lua's names)
    function w.state.knownRank(ids) -- the belief's spellbook: the plain known reads (`game.known`)
        for i = #ids, 1, -1 do
            if game.known[ids[i]] then
                return i
            end
        end
        return 0
    end
    function w.state.swingBase(hand)
        return game.base[hand]
    end
    function w.state.stat(name)
        local v = game.stat[name] or {}
        return v[1] or 0, v[2] or 0, v[3] or 0, v[4] or 0
    end
    function w.state.healthMax()
        return game.healthMax
    end
    local ok, err = pcall(assert(loadfile("src/Hekili_Warrior/Warrior.lua")))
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
    w.passives = {}
    for _, call in ipairs(reg.RegisterAbility or {}) do
        w.passives[call[1]] = call[2]
    end
    for _, call in ipairs(reg.RegisterAuras or {}) do
        for k, v in pairs(call[1]) do
            w.auras[k] = v
        end
    end
    w.reactions = {} -- RegisterReaction's records by name
    for _, call in ipairs(reg.RegisterReaction or {}) do
        w.reactions[call[1]] = call[2]
    end
    w.windows = {} -- RegisterWindow's records by name
    for _, call in ipairs(reg.RegisterWindow or {}) do
        w.windows[call[1]] = call[2]
    end
    w.talents = reg.RegisterTalents and reg.RegisterTalents[1][1]
    w.resource = reg.RegisterResource and reg.RegisterResource[1]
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
        -- the same key registered per spec (wowsims_* toggles): one entry, every spec; the first registration's default
        if prev and prev.specs and specs then
            for _, k in ipairs(specs) do
                table.insert(prev.specs, k)
            end
        else
            w.settings[call[1]] = { default = call[2], option = call[3], specs = specs }
        end
    end
    w.packs = reg.RegisterPack or {}
    w.retired = reg.RetirePacks and reg.RetirePacks[1][1]
    w.options = reg.RegisterOptions and reg.RegisterOptions[1][1]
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

--- A stand-in `state` that records applyBuff/applyDebuff (into `applied`; applyBuff's stacks into `stacks`), removeBuff, spend and gain, with every
--- talent at rank 0, every aura down and every cooldown ready. The class file's state functions are bound to it.
function M.env(w)
    local e = { applied = {}, durations = {}, stacks = {}, removed = {}, spent = {}, gained = {} }
    e.talent = default({ rank = 0, enabled = false })
    e.buff = default({ up = false, remains = 0, stack = 0 })
    e.debuff = e.buff
    e.cooldown = default({ remains = 0 })
    e.active_dot = default(0)
    e.rage = pool({ current = 50 })
    e.target = { minR = 10, is_boss = false }
    e.combat, e.active_enemies = 0, 1
    e.main_hand, e.off_hand = {}, {} -- the gear scan's weapon kinds (State.lua), none held
    function e.applyBuff(key, duration, stacks)
        table.insert(e.applied, key)
        e.durations[key], e.stacks[key] = duration, stacks
    end
    function e.applyDebuff(_, key)
        table.insert(e.applied, key)
    end
    function e.removeBuff(key)
        table.insert(e.removed, key)
    end
    e.stackRemoved = {}
    function e.removeStack(key)
        table.insert(e.stackRemoved, key)
    end
    function e.spend(n)
        table.insert(e.spent, n)
    end
    function e.gain(n)
        table.insert(e.gained, n)
    end
    e.capped = {} -- the belief's capResource (Families/Now.lua): { resource, amount } in call order
    function e.capResource(resource, amount)
        table.insert(e.capped, { resource, amount })
    end
    function e.setDistance() end
    function e.interrupt() end
    e.window = default({ up = false, remains = 0 }) -- every window down unless a test sets one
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
