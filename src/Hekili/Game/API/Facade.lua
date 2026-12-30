-- Game/API/Facade.lua
-- ns.Facade (spec §7; event-facade spec §1.1): every game function Hekili core and the class files read, in one of
-- four classes (event-facade decision 8): `passthrough` (the raw call: plain by probe, or a value Hekili never uses
-- in a way a secret breaks), `hybrid` (the raw call; a secret answer is replaced by the policy's, for names secret
-- only sometimes) and `virtual` (the policy only, never the game's answer: secret always, absent on Forever, or
-- answered from VirtualState for a reason beyond secrecy), and `display` (the raw call whose answer may be secret, for a
-- widget only: kept in Facade.Display, never in Facade itself, and read only by UI/Truth.lua). Namespaces mirror the game (Facade.UnitPower,
-- Facade.C_Spell.GetSpellCooldown, Facade.AuraUtil.ForEachAura). Query with Facade.Status(name) (the class),
-- Facade.Why(name), Facade.Inventory(); tools/api_inventory.txt lists every name with its class.
-- Every policy uses now = GetTime(), or the clock Drain pins while it applies a cast (spec §5.5 R1), and returns
-- shared preallocated result tables that callers read at once and never keep or mutate.
-- Origin: Libs/VirtualGameAPI-1.0, folded into Hekili. Copyright (c) 2026 Zack Samsel. MIT licence, see
-- Libs/VirtualGameAPI-1.0/LICENSE.
-- Credits: the issecretvalue tests on the real cooldown flags follow Catnip's (Durts) secret-value research.

local _, ns = ...
local VS, I = ns.VirtualState, ns.VirtualStateInternal
local floor, find, HUGE = math.floor, string.find, math.huge
local _G = _G

local Facade = {}
ns.Facade = Facade

local status, why, inventory = {}, {}, {}

local function split(name)
    local nsName, key = name:match("^([%w_]+)%.([%w_]+)$")
    if nsName then
        return nsName, key
    end
    return nil, name
end

-- The real function `name` names, or nil (absent on this client). Load time only.
local function resolve(name)
    local nsName, key = split(name)
    if nsName then
        local t = _G[nsName]
        return t and t[key]
    end
    return _G[key]
end

local GetTime = resolve("GetTime")
local issecretvalue = resolve("issecretvalue") or function()
    return false
end
Facade.issecretvalue = issecretvalue -- the secrecy test a passthrough row's reader needs (Engine/Schema/Spec.lua's `threat`)

----------------------------------------------------------------------------------------------------------------------
-- The trace (event-facade spec §5, decision 3): while the core makes a snapshot, every facade read writes one line
-- into it: the class that answered (a hybrid says whether the raw value or the model did), the name, two arguments
-- and four results, a secret shown as S. Off, a read costs one call. The core injects its logger through VS.SetLog
-- (border batch 3): `active()` is true while a snapshot is being made, `write(fmt, ...)` adds one line to it; the
-- belief fills `onOpen`, which the core calls as each display's log opens. Until SetLog nothing is traced.

local NO_LOG = {
    active = function()
        return false
    end,
}
local log = NO_LOG

--- The core's logger: `{ active(), write(fmt, ...) }`; fills `logger.onOpen()`, which writes the belief's own
--- Snapshot() (or one failure line when it raises), and `logger.debug`, the probe handle `{ State, Events, Prof }`.
--- Load time only.
---@param logger table
function VS.SetLog(logger)
    log, I.logger = logger, logger
    logger.debug = { State = VS, Events = I.Events, Prof = I.Prof } -- the core publishes it as Hekili.Virtual
    function logger.onOpen()
        local ok, s = pcall(VS.Snapshot) -- a raising Snapshot must not abort the core's snapshot
        logger.write(ok and "%s" or "[vs] snapshot failed: %s", s)
    end
end

local busy, modelled = false, false
Facade.secrets = {} -- by name: secret answers from a passthrough, or a hybrid's raw answer, while tracing (E11)
Facade.QUIET = { GetTime = true } -- read so often it would bury the snapshot: counted, not written
Facade.counts = {} -- by name: reads while tracing

-- A value as trace text: S for a secret, scalars of a table copied now (never the shared table, whose values change
-- later), each field tested with issecretvalue before it is compared or converted.
local function field(v)
    if issecretvalue(v) then
        return "S"
    end
    return tostring(v)
end

local function show(v)
    if issecretvalue(v) then
        return "S"
    elseif type(v) ~= "table" then
        return tostring(v)
    end
    local id, start = v.spellId, v.startTime
    if issecretvalue(id) or id ~= nil then
        return "aura:" .. field(id) .. "/" .. field(v.expirationTime) .. "/" .. field(v.applications)
    elseif issecretvalue(start) or start ~= nil then
        return "cd:" .. field(start) .. "/" .. field(v.duration)
    end
    return "table"
end

-- One trace line (run through pcall: a raising Debug or a strange value never reaches the read).
local function write(name, kind, a1, a2, n, r1, r2, r3, r4)
    Facade.counts[name] = (Facade.counts[name] or 0) + 1
    -- a hybrid's raw answer counts too: UnitExists and UnitIsDead pass every unit but the pet through raw
    if kind == "passthrough" or (kind == "hybrid" and not modelled) then
        if issecretvalue(r1) or issecretvalue(r2) or issecretvalue(r3) or issecretvalue(r4) then
            Facade.secrets[name] = (Facade.secrets[name] or 0) + 1
        end
    end
    if kind == "hybrid" then
        kind = modelled and "hybrid:model" or "hybrid:raw"
    end
    if not Facade.QUIET[name] then
        log.write(
            "[vs] %s %s(%s, %s) -> %s, %s, %s, %s #%d",
            kind,
            name,
            show(a1),
            show(a2),
            show(r1),
            show(r2),
            show(r3),
            show(r4),
            n
        )
    end
end

local function traced(name, kind, a1, a2, ...)
    if not busy then
        busy = true
        local r1, r2, r3, r4 = ...
        pcall(write, name, kind, a1, a2, select("#", ...), r1, r2, r3, r4)
        busy = false -- every path: pcall returns whatever write did
    end
    return ...
end

-- Every row is stored behind one wrapper that traces it while Hekili debugs (decision 4: one branch when off).
local function kept(name, kind, fn, reason)
    local nsName, key = split(name)
    local t = Facade
    if nsName then
        Facade[nsName] = Facade[nsName] or {}
        t = Facade[nsName]
    end
    t[key] = function(...)
        if log.active() then
            local a1, a2 = ...
            modelled = false
            return traced(name, kind, a1, a2, fn(...))
        end
        return fn(...)
    end
    inventory[#inventory + 1] = name
    status[name], why[name] = kind, reason
end
local realUnitPowerType = resolve("UnitPowerType")
local realUnitIsDead = resolve("UnitIsDead")
local realGetSpellCooldown = resolve("C_Spell.GetSpellCooldown")
local realIsSpellUsable = resolve("C_Spell.IsSpellUsable")
local realGetSpellInfo = resolve("C_Spell.GetSpellInfo")
local realUnitCastingInfo = resolve("UnitCastingInfo")
local realUnitChannelInfo = resolve("UnitChannelInfo")
local realGetSpellCharges = resolve("C_Spell.GetSpellCharges")

--- A passthrough: the raw function behind the row's wrapper, so a later finding changes one row, not Hekili. A name the
--- client lacks (the deprecation shims while `loadDeprecationFallbacks` is off) answers nothing and is virtual.
local function passthrough(name, reason)
    local real = resolve(name)
    if not real then
        kept(name, "virtual", function() end, "absent on this client; answers nothing (" .. reason .. ")")
        return
    end
    kept(name, "passthrough", real, reason)
end

-- The raw answer, or the policy's when any of its first four values is secret. Allocates nothing.
-- Tests only those four (the times sit there); later values (GetTotemInfo's icon, modRate, spellID) pass untested.
local function pick(policy, x, y, z, a, b, c, d, ...)
    if issecretvalue(a) or issecretvalue(b) or issecretvalue(c) or issecretvalue(d) then
        modelled = true
        return policy(x, y, z)
    end
    return a, b, c, d, ...
end

-- The row `head` with `tail(x, y, z)`'s values after its first `n` (1, 2 or 6): the belief's facts the client has no
-- shape for, on every path (border batch 2 ruling: a read through them satisfies the belief/core rule). Allocates nothing.
local function tailed(n, head, tail)
    if n == 1 then
        return function(x, y, z)
            local a = head(x, y, z)
            return a, tail(x, y, z)
        end
    elseif n == 6 then
        return function(x, y, z)
            local a, b, c, d, e, f = head(x, y, z)
            return a, b, c, d, e, f, tail(x, y, z)
        end
    end
    return function(x, y, z)
        local a, b = head(x, y, z)
        return a, b, tail(x, y, z)
    end
end

--- A hybrid of up to three arguments: the raw call, its secret answer replaced by `policy`'s (absent: the policy);
--- with `n` and `tail`, the belief's trailing values after the client's `n` (see `tailed`).
local function hybrid(name, policy, reason, n, tail)
    local real = resolve(name)
    local kind, fn = "hybrid", nil
    if not real then
        kind, fn, reason = "virtual", policy, reason .. "; absent on this client"
    else
        fn = function(x, y, z)
            return pick(policy, x, y, z, real(x, y, z))
        end
    end
    if tail then
        fn = tailed(n, fn, tail)
    end
    kept(name, kind, fn, reason)
end

-- The raw answer when every value is plain, else nothing (no cast). Allocates nothing.
local function plainAll(...)
    for i = 1, select("#", ...) do
        if issecretvalue((select(i, ...))) then
            return nil
        end
    end
    return ...
end

-- Whether a cooldown or charge table's two time fields are plain numbers (the hybrid tables' test).
local function plainTimes(info, startKey, durationKey)
    if issecretvalue(info) or type(info) ~= "table" then
        return false
    end
    local s, d = info[startKey], info[durationKey]
    if issecretvalue(s) or issecretvalue(d) then
        return false
    end
    return type(s) == "number" and type(d) == "number"
end

-- The facade's clock.
local function now()
    return GetTime()
end
Facade.Now = now

-- Shared stub results (the original's, VirtualGameAPI-1.0.lua:77-88).
local function nothing()
    return nil
end
local function zero()
    return 0
end
local function isFalse()
    return false
end
local function inRangeUnknown()
    return false, true
end

----------------------------------------------------------------------------------------------------------------------
-- Resources [W PR16]

local realUnitPower = resolve("UnitPower")
kept(
    "UnitPower",
    "hybrid",
    function(unit, powerType)
        if unit == "pet" then
            local raw = realUnitPower and realUnitPower(unit, powerType) -- secret: tested next
            if issecretvalue(raw) or type(raw) ~= "number" then
                modelled = true
                local own = realUnitPowerType and realUnitPowerType("pet") -- secret: tested next
                if powerType ~= nil and not issecretvalue(own) and type(own) == "number" and own ~= powerType then
                    return 0 -- another type than the pet's, as the plain read answers
                end
                return VS.PetPower()
            end
            return raw
        end
        modelled = true -- the player's: the belief's always; another unit's: 0
        if unit ~= "player" then
            return 0
        end
        if powerType == nil then
            powerType = realUnitPowerType and realUnitPowerType("player")
            if issecretvalue(powerType) or type(powerType) ~= "number" then
                powerType = 0
            end
        end
        local b = VS.Power(powerType, now())
        local est, hi = b.est, b.top -- (border batch 2) slot 1 the estimate, 2 the floor as shaped below, 3 the ceiling
        -- Slot 3 is the top without a short answer's lag (L2243: VS.Power().hi adds it): its readers ask "can it be paid"
        -- (the swing strike's forecast, the alternatives' passes), and that lag, there to keep the truth inside the range,
        -- would say yes where the client just said no.
        -- shortcut: the ceiling readers (`hi`/`pct_hi` at-most reads, the potions' no-waste gate) read it too, up to
        -- 0.25 s of regen low (usable.shows' 0.1 + the band stamp's 0.15); upgrade with a second ceiling slot if a
        -- mana pack ever reads one.
        -- lo for every resource: rage's speed-based model has a zero band and errs upward only, so lo is a true floor (G4);
        -- for a slot resting at its maximum (mana, energy) lo is the build's rest assumption until a short answer, an exact
        -- read or a pin's top below it ends it (Families/Resources.lua `over`): it can say affordable when it is not.
        -- A continuous resource keeps its fraction: a whole-number read lags its wait by up to 1 / regen, over Core's 0.05 s
        -- rule at mana's rates, and each regen tick walks the fraction, so a near-tie swaps every other tick (gaps.md CE).
        -- A swing-paid one stays whole: unfloored, Fury's retracted readies rose (untraced; likely its forecast lo + a
        -- swing's gain reaching the cost where floor(lo) + gain doesn't).
        local r = I.res.slotOf[powerType]
        if r and I.res.swing[r] > 0 then
            return est, floor(b.lo), hi
        end
        -- On a short answer's cap the client just said no, and the cap says nothing of how far under the cost: read it a
        -- whole unit under, any cost's (39.97 too), or by what regen pays in I.CAP_WAIT at a mana rate, where one unit is
        -- under Output's READY; else the ability looks ready on every poll. A floor just under the cap reads past READY, no
        -- deeper: a regen crossing of a cost rung is no reason to step back (gaps.md CE).
        -- shortcut: VS.Regen's rate here is the casting one inside the window (0 of 300 fights mattered; forcing
        -- NOT_CASTING raised Retribution's flicker), upgrade if a short answer during a cast ever shows ready.
        if b.capped then
            local c = b.capB
            if c then
                c = c < b.lo and c or b.lo
                return est, c > 0 and c or 0, hi
            end
            local lo = b.lo -- before the Regen read: the records differ, the copy makes it order-safe
            local depth = VS.Regen(powerType, now()).est * I.CAP_WAIT
            depth = depth > 1 and depth or 1
            return est, lo > depth and lo - depth or 0, hi
        end
        return est, b.lo, hi
    end,
    "secret always [W PR16]; the player's Power().est, then its lo as the press gates read it (the cap, capB, CAP_WAIT "
        .. "depth and swing-paid whole number; G4's rage exception dropped 2026-10-16), then hi without the short answer's "
        .. "lag (L2243); the pet's raw while "
        .. "plain (plain 0 with no pet [W PR12]), PetPower() when secret"
)

-- After the client's pair: the five-second window's end (nil for a type without one), the stepped decay's anchor and
-- the rate of hits on the player, all facts about now (the sim's forecast reads them from its reset, Engine/Sim/State.lua).
local function regenTail(powerType)
    return VS.FsrUntil(powerType), VS.DecayAnchor(powerType), VS.TakenRate(powerType, now())
end
local REGEN_TAIL = "; then the window's end, the decay anchor and the taken rate (border batch 2)"

hybrid(
    "GetPowerRegenForPowerType",
    function(powerType)
        local r = I.res.slotOf[powerType]
        if r and I.res.swing[r] > 0 then
            return 0, 0 -- Hekili's swing regen model adds that resource in combat; no swings out of combat (G3)
        end
        local t = now()
        local inactive = VS.Regen(powerType, t, VS.NOT_CASTING).est -- the client's pair; the window is the sim's
        return inactive, VS.Regen(powerType, t, VS.CASTING).est
    end,
    "secret in combat [W PR16]; Regen() not casting and casting, 0 for a swing-paid resource (G3)" .. REGEN_TAIL,
    2,
    regenTail
)

hybrid(
    "GetManaRegen",
    function()
        local t = now()
        local inactive = VS.Regen(0, t, VS.NOT_CASTING).est
        return inactive, VS.Regen(0, t, VS.CASTING).est
    end,
    "secret in combat [W PR16]; Regen(0) not casting and casting" .. REGEN_TAIL,
    2,
    function()
        return regenTail(0)
    end
)

-- The player's maximum: the raw while plain, the belief's (its last plain read, else the pack's declared) when secret;
-- then the pool's base power (border batch 2), nil until a percent-of-base cost read has taught it (the sim's
-- ns.FractionCost prices from the maximum meanwhile). Another unit: the raw, no base.
hybrid(
    "UnitPowerMax",
    function(unit, powerType)
        local r = unit == "player" and I.res.slotOf[powerType]
        return r and I.res.max[r] or 0
    end,
    "plain (100 for rage) [W PR16]; the belief's maximum when secret; then the pool's base power (border batch 2)",
    1,
    function(unit, powerType)
        if unit == "player" then
            return VS.BasePower(powerType)
        end
    end
)

kept("UnitPartialPower", "virtual", zero, "secret always [W PR16]; no Forever user")

----------------------------------------------------------------------------------------------------------------------
-- Health [W PR14]

local realUnitHealthMax = resolve("UnitHealthMax")

-- The player's maximum as UnitHealthMax answers it: the raw read while plain, the belief's when secret. No allocation.
local function playerHealthMax()
    if realUnitHealthMax then
        local v = realUnitHealthMax("player")
        if not issecretvalue(v) then
            return v
        end
    end
    return VS.HealthMax("player")
end

-- (BEAR-HEALTH-112) the player's scales by the maximum UnitHealthMax answers: the same units before the first poll.
kept("UnitHealth", "virtual", function(unit)
    if unit == "player" then
        return VS.Health("player", now()).est * playerHealthMax()
    elseif unit == "target" then
        return VS.Health("target", now()).est * 100
    end
    local dead = realUnitIsDead and realUnitIsDead(unit) -- secret: tested next
    if issecretvalue(dead) or dead then
        return 0
    end
    return 100 -- keeps the enemy scan's UnitHealth( unit ) > 1 (Targets.lua:407, 484) meaningful
end, "target secret always [W PR14], player secret in combat (owner L1461); Health()")

-- The player's maximum: the raw read while plain, the belief's when secret; another unit's (secret always) the belief's,
-- without a call. Allocates nothing.
kept("UnitHealthMax", realUnitHealthMax and "hybrid" or "virtual", function(unit)
    if unit == "player" and realUnitHealthMax then
        local v = realUnitHealthMax(unit)
        if not issecretvalue(v) then
            return v
        end
        modelled = true
    end
    return VS.HealthMax(unit)
end, "player plain in combat [probe 2026-10-16], HealthMax() when secret; target secret always [W PR14]; HealthMax()")

kept("UnitGetTotalAbsorbs", "virtual", zero, "target secret always [W PR14]")

-- Threat: the client's status while plain, nothing when secret; then the hostiles attacking someone else (border
-- batch 2; Engine/Schema/Threat.lua's `loose`), whatever the units asked.
hybrid(
    "UnitThreatSituation",
    nothing,
    "plain in combat [W PR14; gate spike]; nothing when secret; then the loose hostiles (border batch 2)",
    1,
    function()
        return VS.LooseEnemies()
    end
)

----------------------------------------------------------------------------------------------------------------------
-- Stats: the out-of-combat cache [W PR2, PR4]

local STAT = "secret in combat [W PR2, PR4]; Stat()"
hybrid("GetCombatRating", function(cr)
    return VS.Stat("GetCombatRating", cr)
end, STAT)
hybrid("GetCombatRatingBonus", function(cr)
    return VS.Stat("GetCombatRatingBonus", cr)
end, STAT)
hybrid("GetCritChance", function()
    return VS.Stat("GetCritChance")
end, STAT)
hybrid("GetMasteryEffect", function()
    return VS.Stat("GetMasteryEffect")
end, STAT)
hybrid("GetRangedCritChance", function()
    return VS.Stat("GetRangedCritChance")
end, STAT)
hybrid("GetShieldBlock", function()
    return VS.Stat("GetShieldBlock")
end, STAT)
hybrid("GetSpellBonusDamage", function(school)
    return VS.Stat("GetSpellBonusDamage", school)
end, STAT)
hybrid("GetSpellCritChance", function()
    return VS.Stat("GetSpellCritChance")
end, STAT)
hybrid("UnitArmor", function()
    return VS.Stat("UnitArmor")
end, STAT)
hybrid("UnitAttackPower", function()
    return VS.Stat("UnitAttackPower")
end, STAT)
hybrid("UnitDamage", function()
    return VS.Stat("UnitDamage")
end, STAT)
hybrid("UnitStat", function(unit, index)
    return VS.Stat("UnitStat", index, now()) -- composed in a fight from the declared aura parts (L971)
end, STAT)
hybrid("UnitWeaponAttackPower", function()
    return VS.Stat("UnitWeaponAttackPower")
end, STAT)

----------------------------------------------------------------------------------------------------------------------
-- Haste and speed [W PR2, PR7, PR14; SU PR2]

local function meleeHaste()
    return (VS.Haste(now()).est - 1) * 100
end
hybrid("GetHaste", meleeHaste, "secret in combat [W PR2, PR4]; Haste()")
hybrid("GetMeleeHaste", meleeHaste, "secret in combat [W PR2, PR4]; Haste()")

hybrid("UnitSpellHaste", function(unit)
    if unit ~= "player" then
        return 0
    end
    return VS.SpellHaste(now()).est
end, "secret in combat [W PR2, PR4]; SpellHaste()")

-- After the player's main and off (slot 2 stays `off`: Engine/Sim/State.lua and Events.lua select it): the swing of
-- each hand the game paid that the believed floor has not (0 none; GAP AK), then the parry-haste pull and the swing it
-- was taken from. Another unit: nothing.
local function swingTail(unit)
    if unit ~= "player" then
        return
    end
    local pull, from = VS.SwingPull(1)
    return VS.SwingPending(1), VS.SwingPending(2), pull, from
end

hybrid(
    "UnitAttackSpeed",
    function(unit)
        if unit ~= "player" then
            return 2, nil
        end
        local t = now()
        local main = VS.SwingSpeed(1, t).est
        local off = VS.SwingSpeed(2, t).est
        if off > 0 then
            return main, off
        end
        return main, nil
    end,
    "secret in combat [SU PR2]; SwingSpeed(); then each hand's pending swing, the parry pull and its swing (border batch 2)",
    2,
    swingTail
)

-- After the client's six: the belief's next ranged shot and the ranged hand's speed (hand 3; Engine/Sim/State.lua's
-- reset reads them into swings.ranged_*).
local function rangedTail()
    local t = now()
    return VS.Swing(3, t).est, VS.SwingSpeed(3, t).est
end

-- The speed is the ranged hand's (C7: out of combat, or a swingType 2 duration); the rest the out-of-combat cache.
hybrid(
    "UnitRangedDamage",
    function()
        local speed, lo, hi, pos, neg, pct = VS.Stat("UnitRangedDamage")
        local s = VS.SwingSpeed(3, now()).est
        return s > 0 and s or speed, lo, hi, pos, neg, pct
    end,
    "SecretWhenUnitStatsRestricted (API docs); unprobed (Hunter Q1); SwingSpeed(3), Stat(); then the next shot and the speed (border batch 2, E6)",
    6,
    rangedTail
)

hybrid("GetUnitSpeed", function(unit)
    if unit == "player" and VS.Moving() then
        return 7, 7, 7, 4.72
    elseif unit == "player" then
        return 0, 7, 7, 4.72
    end
    return 0, 0, 0, 0
end, "secret in combat [W PR14]; Moving()")

kept("UnitInRange", "virtual", inRangeUnknown, "secret always [W PR7]; no signal")

-- One range source (range plan R2, owner 2026-11-11): LibRangeCheck-3.0, the only fetch of it in the addon
-- (tools/check_api_reads.sh), from the belief's client (I.api: _G in game, the fake headless) once Start has run.
-- Plain on Forever in the open world for the target and plate tokens, about 5 yd brackets (owner, 2026-11-11).
-- Asked under the Map restriction too (a unit whose GUID is secret; the library keys its cache by the unit token
-- then): probe G2 passed (owner, 2026-11-11, open world with addonMapRestrictionsForced=1: in combat 30 plain, 1 nil
-- at the target's death; out of combat 14 plain, 13 nil; 0 secret, 0 errors). A real dungeon (G3) is unprobed: the
-- belief's bracket ages to unknown after 1.5 s with no plain answer (Sources/Target.lua poll 14). false: not asked.
local LRC_UNDER_MAP = true
local realUnitGUID = resolve("UnitGUID")
local lrc -- the library; false: absent
local function rangeLib(unit)
    if lrc == nil then
        if not I.api then
            return nil
        end
        local LS = I.api.LibStub
        lrc = LS and LS("LibRangeCheck-3.0", true) or false
    end
    if not lrc then
        return nil
    end
    local age -- nil: the library's 0.1 s cache
    if unit == "target" then
        -- maxCacheAge 0: the belief's poll stamps the answer with its own time, so never take the library's old one
        age = 0
    elseif not LRC_UNDER_MAP then
        local g = realUnitGUID and realUnitGUID(unit) -- secret: tested next
        if issecretvalue(g) or g == nil then
            return nil -- the Map restriction: its checks may answer secret inside the library, which raises there
        end
    end
    -- a raise inside the library (a secret answer it tests) is unknown, for any unit (review M4). shortcut: each raise
    -- allocates its error string (the known G2 cost; none raised in probe G2), revisit if probe G3 shows steady raises
    local ok, lo, hi = pcall(lrc.GetRange, lrc, unit, nil, nil, age)
    if not ok or issecretvalue(lo) or issecretvalue(hi) then
        return nil
    end
    return lo, hi
end
kept(
    "RangeLib",
    "hybrid",
    rangeLib,
    "LibRangeCheck-3.0's GetRange(unit): lower and upper yards (nil upper: past its last check); nothing when "
        .. "absent, secret or raising; asked for a unit with a secret GUID too (Map: probe G2 passed)"
)

-- LibRangeCheck's `GetRange(unit)` shape, every range read of the core (Engine/Sim/State.lua, Targets.lua, Events.lua,
-- UI/Resolve.lua): the target's from the belief's bracket (poll 14, fed by RangeLib; Families/Enemies.lua): the lower
-- bound and the upper, nil past the library's last check; nothing while unknown (nil never blocks: upstream's
-- defaults). Any other unit: RangeLib's answer.
kept("LibRangeCheck.GetRange", "hybrid", function(_, unit)
    if unit ~= "target" then
        return rangeLib(unit)
    end
    local r = VS.TargetRange()
    if r.basis == "unknown" then
        return nil
    end
    if r.hi < HUGE then
        return r.lo, r.hi
    end
    return r.lo
end, "the target: TargetRange() (border batch 2, E7), fed by RangeLib (range plan R2); any other unit: RangeLib")

----------------------------------------------------------------------------------------------------------------------
-- Totems [W PR12]

local function totemPolicy(slot)
    local spellID, name, icon, start = VS.TotemFacts(slot)
    local rec = spellID and VS.Totem(slot, now())
    if not rec then
        return false, "", 0, 0, 0
    end
    return true, name, start, rec.est - start, icon, 1, spellID
end

-- Past the client's five slots: a capped guardian's summons (Families/Pets.lua), one slot each from the pet's
-- registered `slot`, in the totem shape (the key as the name; no icon or spell); Hekili counts start + duration
-- against its query time (border batch 2, E11). The client is never asked.
local realGetTotemInfo = resolve("GetTotemInfo")
kept("GetTotemInfo", realGetTotemInfo and "hybrid" or "virtual", function(slot)
    if type(slot) == "number" and slot > 5 then
        modelled = true
        local key, start, duration, expiry = VS.Guardian(slot)
        if not key or expiry == 0 then
            return false, "", 0, 0, 0
        end
        return expiry > now(), key, start, duration, 0, 1, 0
    end
    if realGetTotemInfo then
        return pick(totemPolicy, slot, nil, nil, realGetTotemInfo(slot))
    end
    return totemPolicy(slot)
end, "secret in combat [W PR12]; Totem(), TotemFacts(); slots past 5 are the belief's guardians (border batch 2, E11)")

----------------------------------------------------------------------------------------------------------------------
-- Auras [W §4]: one shared AuraData per index slot, one more for the by-ID and by-instance reads.

local AURA_SLOTS = 40
local POINTS = {}
local function newAura()
    return {
        name = "",
        icon = 0,
        applications = 0,
        dispelName = nil,
        duration = 0,
        expirationTime = 0,
        sourceUnit = "player",
        isStealable = false,
        nameplateShowPersonal = false,
        spellId = 0,
        canApplyAura = true,
        isBossAura = false,
        isFromPlayerOrPlayerPet = true,
        nameplateShowAll = false,
        timeMod = 1,
        auraInstanceID = 0,
        isHelpful = true,
        isHarmful = false,
        points = POINTS,
    }
end
local slots = {}
for i = 1, AURA_SLOTS do
    slots[i] = newAura()
end
local single = newAura()

-- Spell names and icons, read once per spell ID (the client allocates its info table once per ID).
local names, icons = {}, {}
local function spellName(id)
    local n = names[id]
    if n == nil then
        local info = id > 0 and realGetSpellInfo and realGetSpellInfo(id) -- a pseudo-aura's negative ID asks nothing
        n = info and info.name or tostring(id)
        names[id], icons[id] = n, info and info.iconID or 0
    end
    return n, icons[id]
end

local function fill(t, spellID, rec, stacks, applied, instance, harmful)
    t.name, t.icon = spellName(spellID)
    t.spellId, t.applications, t.auraInstanceID = spellID, stacks, instance
    if rec.est == HUGE then
        t.expirationTime, t.duration = 0, 0 -- no expiry, as the client says it
    else
        t.expirationTime = rec.lo -- the early bound: refresh sooner rather than late
        t.duration = rec.est - applied
    end
    t.isHarmful, t.isHelpful = harmful, not harmful
    return t
end

local function auraAt(unit, harmful, i)
    local spellID, rec, stacks, applied, instance = VS.AuraAt(unit, harmful and "HARMFUL" or "HELPFUL", i, now())
    if not spellID or i > AURA_SLOTS then
        return nil
    end
    return fill(slots[i], spellID, rec, stacks, applied, instance, harmful)
end

kept("C_UnitAuras.GetBuffDataByIndex", "virtual", function(unit, i)
    return auraAt(unit, false, i)
end, "secret in combat; errors when tainted [W §4]; AuraAt()")

kept("C_UnitAuras.GetDebuffDataByIndex", "virtual", function(unit, i)
    return auraAt(unit, true, i)
end, "secret in combat; errors when tainted [W §4]; AuraAt(); a nameplate: the debuffs held on its mob (TIF-B)")

kept("C_UnitAuras.GetPlayerAuraBySpellID", "virtual", function(spellID)
    local rec, stacks, applied, instance = VS.Aura("player", spellID, now())
    if not rec then
        return nil
    end
    return fill(single, spellID, rec, stacks, applied, instance, false)
end, "secret in combat; errors when tainted [W §4]; Aura()")

kept("C_UnitAuras.GetAuraDataByAuraInstanceID", "virtual", function(unit, instanceID)
    local spellID, rec, stacks, applied = VS.AuraByInstance(unit, instanceID, now())
    if not spellID then
        return nil
    end
    return fill(single, spellID, rec, stacks, applied, instanceID, unit ~= "player")
end, "secret in combat; errors when tainted [W §4]; AuraByInstance()")

-- The believed delta (event-facade spec §2.2, decision 2 phase C): what the fold moved in a unit's aura set since the
-- last drain (Families/Auras.lua, I.auraDelta), delivered from the drain (Sources/Sources.lua) as UNIT_AURA(unit,
-- { addedAuras, updatedAuraInstanceIDs, removedAuraInstanceIDs }) in the client's shape, so Hekili's own handler marks
-- the unit for the same Update's scrape. A whole-set change (a target swap) or an overflow is the unit's full update
-- instead. Preallocated per unit at OnBuild; allocates nothing per delivery.
local DELTA, ADDED, FULL = {}, {}, {}
I.OnBuild(function()
    local U = I.auras
    for u = 1, U.n do
        local added = ADDED[u] or {}
        for i = #added + 1, U.nAura do
            added[i] = newAura()
        end
        ADDED[u] = added
        DELTA[u] = DELTA[u] or { addedAuras = {}, updatedAuraInstanceIDs = {}, removedAuraInstanceIDs = {} }
        FULL[u] = FULL[u] or { isFullUpdate = true }
    end
end)
local function clear(list, n)
    for i = 1, n do
        list[i] = nil
    end
end
function I.DeliverAuraDeltas(t)
    local D, U = I.auraDelta, I.auras
    for u = 1, U.n do
        local nAdd, nUpd, nRem = D.nAdd[u], D.nUpd[u], D.nRem[u]
        if D.full[u] then
            I.Events.Deliver("UNIT_AURA", U.token[u], FULL[u])
        elseif nAdd + nUpd + nRem > 0 then
            local unit, payload = U.token[u], DELTA[u]
            local added, upd, rem = payload.addedAuras, payload.updatedAuraInstanceIDs, payload.removedAuraInstanceIDs
            local k = 0
            for i = 1, nAdd do
                local j = D.add[u][i]
                local inst = U.inst[u][j]
                local spellID, rec, stacks, applied = VS.AuraByInstance(unit, inst, t)
                if spellID then -- still up: one added and removed within the drain comes as its removal alone
                    k = k + 1
                    added[k] = fill(ADDED[u][k], spellID, rec, stacks, applied, inst, U.harm[u][j])
                end
            end
            for i = 1, nUpd do
                upd[i] = D.upd[u][i]
            end
            for i = 1, nRem do
                rem[i] = D.rem[u][i]
            end
            I.Events.Deliver("UNIT_AURA", unit, payload)
            clear(added, k)
            clear(upd, nUpd)
            clear(rem, nRem)
        end
        D.nAdd[u], D.nUpd[u], D.nRem[u], D.full[u] = 0, 0, 0, false
    end
end

kept("AuraUtil.ForEachAura", "virtual", function(unit, filter, maxCount, fn)
    local harmful = filter and find(filter, "HARMFUL", 1, true) ~= nil or false
    for i = 1, maxCount or AURA_SLOTS do
        local t = auraAt(unit, harmful, i)
        if not t or fn(t) then
            return
        end
    end
end, "wraps secret aura data [W §4]; AuraAt(), the shared AuraData")

-- AuraUtil.UnpackAuraData's order (without the points), for FindAura's predicate and result.
local function unpackAura(t)
    return t.name,
        t.icon,
        t.applications,
        t.dispelName,
        t.duration,
        t.expirationTime,
        t.sourceUnit,
        t.isStealable,
        t.nameplateShowPersonal,
        t.spellId,
        t.canApplyAura,
        t.isBossAura,
        t.isFromPlayerOrPlayerPet,
        t.nameplateShowAll,
        t.timeMod
end

kept("AuraUtil.FindAura", "virtual", function(predicate, unit, filter, arg1, arg2, arg3)
    local harmful = filter and find(filter, "HARMFUL", 1, true) ~= nil or false
    for i = 1, AURA_SLOTS do
        local t = auraAt(unit, harmful, i)
        if not t then
            return nil
        end
        if predicate(arg1, arg2, arg3, unpackAura(t)) then
            return unpackAura(t)
        end
    end
    return nil
end, "wraps secret aura data [W §4]; AuraAt()")

kept("C_UnitAuras.GetAuraSlots", "virtual", nothing, "secret in combat [W §4]; no retained consumer")
kept("UnitAura", "virtual", nothing, "absent on Forever")
kept("UnitAuraBySlot", "virtual", nothing, "absent on Forever")

-- Stealth (C5): the believed state of the `isStealthed` auras (Sources/Forms.lua) when the answer is secret.
hybrid("IsStealthed", function()
    local list, t = I.stealthAuras, now()
    for k = 1, list.n do
        if VS.Aura("player", I.auras.id[list[k]], t) then
            return true
        end
    end
    return false
end, "no SecretWhen* flag in the API docs, but unprobed in combat (Rogue Q5); a believed-up `isStealthed` aura")

-- Weapon enchants (C4): the client's list of WeaponEnchantInfo while every field is plain, else the slot's
-- `weaponEnchant` pseudo-aura (Sources/Enchants.lua) in that shape (timeLeft in ms), in shared tables.
local realGetWeaponEnchantInfo = resolve("C_Item.GetWeaponEnchantInfo")
local ENCHANT = { hasEnchant = true, enchantType = 0, timeLeft = 0, charges = 0, enchantID = 0, enchantIconID = 0 }
local ENCHANTS, NO_ENCHANTS = { ENCHANT }, {}
local function plainEnchants(list)
    if issecretvalue(list) or type(list) ~= "table" then
        return false
    end
    for i = 1, #list do
        local e = list[i]
        if issecretvalue(e) or type(e) ~= "table" then
            return false
        end
        if
            issecretvalue(e.hasEnchant)
            or issecretvalue(e.enchantType)
            or issecretvalue(e.timeLeft)
            or issecretvalue(e.charges)
            or issecretvalue(e.enchantID)
            or issecretvalue(e.enchantIconID)
        then
            return false
        end
    end
    return true
end
kept("C_Item.GetWeaponEnchantInfo", realGetWeaponEnchantInfo and "hybrid" or "virtual", function(slot)
    local list = realGetWeaponEnchantInfo and realGetWeaponEnchantInfo(slot) -- secret: tested next
    if plainEnchants(list) then
        return list
    end
    modelled = true
    local j, t = I.enchantSlot[slot], now()
    local rec, stacks
    if j then
        rec, stacks = VS.Aura("player", I.auras.id[j], t)
    end
    if not rec then
        return NO_ENCHANTS
    end
    -- rec.lo, the conservative bound (as the aura facade's expirationTime): a pack reapplies early, never late.
    ENCHANT.timeLeft = rec.lo == HUGE and 0 or floor((rec.lo - t) * 1000)
    ENCHANT.charges = stacks
    return ENCHANTS
end, "plain in combat, open world (probe 11-05, n=1); the slot's `weaponEnchant` pseudo-aura when any field is secret")

-- Pets (C1): the pet unit's reads are plain [W PR14; gate spike]; for "pet", our summon's model answers them until the
-- first observation (Families/Pets.lua, VS.Pet), and so does the belief's last observation when one is secret. Every
-- other unit gets the raw answer, as the passthrough did.
hybrid("UnitCreatureFamily", nothing, "SecretWhenUnitIdentityRestricted (API docs); unprobed (C1); nothing")
-- Unit identity: plain in combat [W PR14; gate spike], but secret under the Map addon restriction (the owner's FR-1
-- run, 2026-11-05: UnitGUID ooc and in combat, UnitIsUnit in combat; UnitName with them, as the SENT target name is).
-- A secret identity is unknown, so the core gets nil: never a secret key, compare or truth test.
local IDENTITY = "plain in combat [W PR14; gate spike]; secret under the Map restriction (FR-1 2026-11-05)"
hybrid("UnitGUID", nothing, IDENTITY .. "; nothing")
hybrid("UnitIsUnit", function(a, b)
    if a == b then -- a token is itself (the aura scans' caster "player" or "pet"); any other pair is unknown
        return true
    end
end, IDENTITY .. "; true for a token and itself, else nothing")
hybrid("UnitName", nothing, IDENTITY .. "; nothing")
hybrid("UnitGroupRolesAssigned", nothing, "plain out of combat under the forced Map restriction (L1658); nothing")
-- T1 (plate count plan v2 §3): the plate count's phase test (Targets.lua UnitInPhase) on a plate stored while its GUID
-- was plain; a secret reason (a restriction turned on since) is unknown: nothing, in phase.
hybrid("UnitPhaseReason", nothing, "plain [W sweep 2026-10-16]; unprobed under the Map restriction; nothing")
hybrid(
    "UnitTokenFromGUID",
    nothing,
    "plain [W sweep 2026-10-16]; an identity read, unprobed under the Map restriction; nothing"
)

local realUnitExists = resolve("UnitExists")
kept("UnitExists", "hybrid", function(unit)
    if unit == "pet" then
        local exists, _, model = VS.Pet(now())
        local raw = not model and realUnitExists and realUnitExists(unit) -- secret: tested next
        if model or issecretvalue(raw) then
            modelled = true
            return exists
        end
        return raw
    end
    if realUnitExists then
        return realUnitExists(unit)
    end
end, "plain in combat [W PR14; gate spike]; for the pet, Pet() while our summon is modelled or the read is secret")

kept("UnitIsDead", "hybrid", function(unit)
    if unit == "pet" then
        local _, dead, model = VS.Pet(now())
        local raw = not model and realUnitIsDead and realUnitIsDead(unit) -- secret: tested next
        if model or issecretvalue(raw) then
            modelled = true
            return dead
        end
        return raw
    end
    if realUnitIsDead then
        return realUnitIsDead(unit)
    end
end, "plain in combat [W PR14; gate spike]; for the pet, Pet() while our summon is modelled or the read is secret")

----------------------------------------------------------------------------------------------------------------------
-- Cooldowns [W PR4, PR11]: times secret in combat, flags plain

local CD = { startTime = 0, duration = 0, isEnabled = true, modRate = 1, isActive = false, isOnGCD = false }
local CHARGES = { currentCharges = 1, maxCharges = 1, cooldownStartTime = 0, cooldownDuration = 0, chargeModRate = 1 }

-- A plain zero (a secret or missing value is not a known zero).
local function knownZero(v)
    return not issecretvalue(v) and v == 0
end

-- The real call's plain flags: isActive, isOnGCD, isEnabled (each nil when secret or unreadable). isEnabled false
-- with a zero duration reads true: a held read carries its length (Prowl's 10, probe 2026-11-27), so the flag off with
-- no duration is no hold (an idle item's 0 / false, stage-5 review I1).
local function flags(spellID)
    local info = realGetSpellCooldown and realGetSpellCooldown(spellID) -- secret: tested next, then each field
    if issecretvalue(info) or type(info) ~= "table" then
        return nil, nil, nil
    end
    local active, onGcd, enabled = info.isActive, info.isOnGCD, info.isEnabled -- secret: each tested next
    if issecretvalue(active) then
        active = nil
    end
    if issecretvalue(onGcd) then
        onGcd = nil
    end
    if issecretvalue(enabled) then
        enabled = nil
    elseif enabled == false and knownZero(info.duration) then
        enabled = true
    end
    return active, onGcd, enabled
end

-- The client's held shape (isEnabled false: cooldown on event, plain in combat per FR-1; owner probe 2026-11-27):
-- its filled times are not a running cooldown, so no reader gets them.
local function held()
    CD.startTime, CD.duration, CD.isEnabled, CD.isActive, CD.isOnGCD = 0, 0, false, false, false
    return CD
end

local function cooldownPolicy(spellID)
    local t = now()
    CD.isEnabled = true
    if spellID == I.GCD_SPELL then
        local s, d = VS.GcdInfo(t)
        CD.startTime, CD.duration, CD.isActive, CD.isOnGCD = s, d, d > 0, false
        return CD
    end
    local active, onGcd, enabled = flags(spellID)
    if enabled == false then -- whatever the belief's time: no reader takes it for ready
        return held()
    end
    if onGcd == true then
        -- bit-identical to the GCD's numbers, so Hekili zeroes it (State.lua:2972-2975, spec §7.5)
        local s, d = VS.GcdInfo(t)
        CD.startTime, CD.duration, CD.isActive, CD.isOnGCD = s, d, true, true
        return CD
    end
    local rec = VS.Cooldown(spellID, t)
    CD.isOnGCD = false
    if not rec then
        CD.startTime, CD.duration = 0, 0
        CD.isActive = active == true
        return CD
    end
    if rec.est <= t or active == false then
        -- ready (believed, or the plain flag, which leads the belief by a poll): the client's ready shape, not a
        -- finished cooldown Hekili would read as running
        CD.startTime, CD.duration = 0, 0
        CD.isActive = active == true
        return CD
    end
    local len = VS.CooldownLength(spellID)
    CD.startTime, CD.duration = rec.est - len, len
    if active ~= nil then
        CD.isActive = active
    else
        CD.isActive = rec.est > t
    end
    return CD
end
-- Asked by the known rank (as range, H10): a rank that a later rank supersedes is no longer known and reads plain not
-- active while the known rank's cooldown runs, which the policy would take over the belief's cooldown.
kept("C_Spell.GetSpellCooldown", "hybrid", function(spellID)
    spellID = VS.KnownID(spellID)
    local info = realGetSpellCooldown and realGetSpellCooldown(spellID)
    if plainTimes(info, "startTime", "duration") then
        local enabled = info.isEnabled -- secret: tested next
        if issecretvalue(enabled) then -- review M1: unknown, not held, and no reader gets the secret
            modelled = true
            return cooldownPolicy(spellID)
        elseif enabled == false then
            if info.duration ~= 0 then
                return held()
            end
            -- the flag off with no duration: no hold (review I1), the client's own times and flags (every CD writer
            -- sets these five; modRate stays 1)
            CD.startTime, CD.duration, CD.isEnabled = info.startTime, 0, true
            CD.isActive, CD.isOnGCD = info.isActive, info.isOnGCD
            return CD
        end
        return info
    end
    modelled = true
    return cooldownPolicy(spellID)
end, "times secret in combat, flags plain [W PR4, PR11; FR-1 isEnabled]; Cooldown(), GcdInfo(); held: isEnabled false")

local function chargesPolicy(spellID)
    local cur, nextAt = VS.Charges(spellID, now())
    if not cur then
        return nil
    end
    local a = I.ab.bySpell[spellID]
    local obj = I.ab.obj[a]
    local recharge = type(obj.recharge) == "number" and obj.recharge or 0
    CHARGES.currentCharges = floor(cur.est)
    CHARGES.maxCharges = type(obj.charges) == "number" and obj.charges or 1
    CHARGES.cooldownStartTime = nextAt.est > 0 and nextAt.est - recharge or 0
    CHARGES.cooldownDuration = recharge
    return CHARGES
end
kept("C_Spell.GetSpellCharges", "hybrid", function(spellID)
    spellID = VS.KnownID(spellID) -- the known rank, as GetSpellCooldown
    local info = realGetSpellCharges and realGetSpellCharges(spellID)
    if not issecretvalue(info) and info == nil then
        return nil -- not a charge spell (plain)
    end
    if plainTimes(info, "cooldownStartTime", "cooldownDuration") then
        return info
    end
    modelled = true
    return chargesPolicy(spellID)
end, "times secret in combat [W §4 cooldowns]; Charges()")

-- Range by the known rank (audit H10): the engine asks by an ability's ID; the client is asked by the rank the
-- spellbook knows (an unknown rank or a spell without a range answers nil: in range for the range filter, a wrong
-- target for usable_on). A secret answer is nil with a second value true, so a reader can tell it from the client's
-- plain nil (which also answers a target of a type the spell cannot hit while the type reads secret, L238).
local realIsSpellInRange = resolve("C_Spell.IsSpellInRange")
kept("C_Spell.IsSpellInRange", "hybrid", function(spellID, unit)
    local r = realIsSpellInRange and realIsSpellInRange(VS.KnownID(spellID), unit)
    if issecretvalue(r) then
        modelled = true
        return nil, true
    end
    return r
end, "plain [W PR7]; by the known rank (KnownID); secret: nil, true (filter: in range; usable_on: unconfirmed)")

-- Item cooldowns (lane gear-1): plain in combat in the one capture [W PR13], but only for idle items (no running
-- cooldown, worn trinket or forced restriction was read); a secret answer is the belief's (VS.ItemCooldown: our cast of
-- the item's use spell, its cooldown and its shared category), as the client's start, duration, enable. An item no
-- tracked ability uses reads not ready for UNKNOWN_ITEM_CD from now: no recommendation, nothing compares a secret.
local UNKNOWN_ITEM_CD = 3600
local function itemCooldownPolicy(item)
    local t = now()
    local rec, len = VS.ItemCooldown(item, t)
    if not rec then
        return t, UNKNOWN_ITEM_CD, 1
    elseif rec.est <= t then
        return 0, 0, 1
    end
    if len < rec.est - t then
        len = rec.est - t -- a category window longer than the item's own cooldown: its end stands
    end
    return rec.est - len, len, 1
end
local realGetItemCooldown = resolve("C_Item.GetItemCooldown")
kept("C_Item.GetItemCooldown", realGetItemCooldown and "hybrid" or "virtual", function(item)
    if realGetItemCooldown then
        local ok, s, d, e = pcall(realGetItemCooldown, item) -- a raising read is answered as a secret one
        if ok and not (issecretvalue(s) or issecretvalue(d) or issecretvalue(e)) then
            if (e == 0 or e == false) and d == 0 then
                e = 1 -- the flag off with no duration: an idle item, not a held one (stage-5 review I1)
            end
            return s, d, e
        end
    end
    modelled = true
    return itemCooldownPolicy(item)
end, "plain [W PR13] (idle items only); secret or raising: ItemCooldown(), an untracked item not ready")

kept("C_Spell.GetSpellCastCount", "virtual", zero, "flagged SecretWhenCooldownsRestricted; unprobed, unused")
kept("C_Spell.GetSpellLossOfControlCooldown", "virtual", nothing, "absent on Forever")

----------------------------------------------------------------------------------------------------------------------
-- Casts: the player's own are plain [W PR9], the target's secret [W PR8]. A target cast is interruptible only once
-- the client said so: unknown reads not interruptible, so no interrupt is recommended without the fact (L1805).
-- A target cast lives until its end event (or TargetCast.lua's cap); its end time below is rec.est: the hidden-value
-- library's time left where it answers (L2110: after a crossing t + hi, so a kick readies about the Interrupt Timing
-- before the end), else the guess (start + 2 s, then just ahead of now).
-- shortcut: with the library off, unknown or priming the guess stands (a kick 1.75 s in, late on a 1.5 s cast;
-- while it primes the engine holds a due time on the guess up to 0.5 s from the start, INT-3 review I1); upgrade if
-- a later client exposes the end plainly.

local CAST_ICON = 136243

kept("UnitCastingInfo", "hybrid", function(unit, ...)
    if unit == "player" then
        if realUnitCastingInfo then
            return plainAll(realUnitCastingInfo(unit, ...))
        end
        return nil
    elseif unit ~= "target" then
        return nil
    end
    modelled = true
    local channel, castBarID, start, interruptible, priming = VS.TargetCastFacts()
    local rec = channel == false and VS.TargetCast(now())
    if not rec then
        return nil
    end
    -- 11th: the client's delayTimeMs slot on Forever; here the priming flag (a boolean, not a delay): the end is the guess while the library's watch primes
    return "Casting",
        "",
        CAST_ICON,
        start * 1000,
        rec.est * 1000,
        false,
        castBarID,
        interruptible ~= 1,
        0,
        castBarID,
        priming
end, "player plain [W PR9]; target secret [W PR8]; TargetCast(), the priming flag 11th")

kept("UnitChannelInfo", "hybrid", function(unit, ...)
    if unit == "player" then
        if realUnitChannelInfo then
            return plainAll(realUnitChannelInfo(unit, ...))
        end
        return nil
    elseif unit ~= "target" then
        return nil
    end
    modelled = true
    local channel, _, start, interruptible = VS.TargetCastFacts()
    local rec = channel == true and VS.TargetCast(now())
    if not rec then
        return nil
    end
    return "Channeling", "", CAST_ICON, start * 1000, rec.est * 1000, false, interruptible ~= 1, 0
end, "player plain [W PR9]; target secret [W PR8]; TargetCast()")

----------------------------------------------------------------------------------------------------------------------
-- Combat log, talents, spells and items: absent on Forever, or replaced

kept("CombatLogGetCurrentEventInfo", "virtual", I.Log.Current, "absent; the row being delivered (event-facade §2.4)")
-- A talent in the GetTalentInfoByID shape upstream Hekili's code expects, from the C_Traits walk (event-facade
-- decision 7): `talent` is a RegisterTalents entry { node, spell, max rank } or a spell ID; always named (the caller's
-- IsPlayerSpell fallback would get a table), selected and known with any rank, the rank as a 12th return (Forever's;
-- not in that shape).
kept("GetTalentInfoByID", "virtual", function(talent)
    local spell = talent
    if type(talent) == "table" then
        spell = talent[2]
    end
    if type(spell) ~= "number" then
        return nil
    end
    local rank = VS.Talent(spell)
    return spell, "", 0, rank > 0, true, spell, nil, 0, 0, rank > 0, false, rank
end, "dead on Forever [W PR5]; VirtualState.Talent (the C_Traits walk)")
-- Asked by the known rank, as GetSpellCooldown (the answer for a superseded rank is unprobed).
local function isUsable(spellID)
    if realIsSpellUsable then
        return realIsSpellUsable(VS.KnownID(spellID))
    end
    return false
end
kept("C_Spell.IsSpellUsable", "hybrid", isUsable, "plain [W PR14; SU]; asked by the known rank's ID (KnownID)")
kept("IsUsableSpell", "hybrid", isUsable, "absent on Forever; alias of C_Spell.IsSpellUsable (plain [W PR14; SU])")
kept("GetSpellBaseCooldown", "virtual", nothing, "absent on Forever")
kept("GetSpellLink", "virtual", nothing, "absent on Forever")
kept("IsHarmfulSpell", "virtual", isFalse, "absent on Forever")
kept("IsHelpfulSpell", "virtual", isFalse, "absent on Forever")
kept("IsPassiveSpell", "virtual", isFalse, "absent on Forever")
kept("GetItemGem", "virtual", nothing, "absent on Forever")
kept("GetItemInfo", "virtual", nothing, "absent on Forever")

----------------------------------------------------------------------------------------------------------------------
-- The clock: the client's, except while a back-dated row is delivered (event-facade spec §3, decision 5)

kept("GetTime", "hybrid", function()
    local b = I.backdate
    if b then
        modelled = true
        return b
    end
    return GetTime()
end, "plain [W]; a back-dated combat-log row's observed time while it is delivered")

----------------------------------------------------------------------------------------------------------------------
-- Forever's answers in the shape upstream Hekili's code expects (event-facade decision 7): an empty specialization slot. Hekili asks the GCD as
-- Forever's own spell, I.GCD_SPELL (shared-content spec §5).

local realGetSpecializationInfo = resolve("C_SpecializationInfo.GetSpecializationInfo")

local function noEmptySlot(id, ...)
    if not issecretvalue(id) and id == 0 then
        return nil -- Forever answers id 0 for an empty slot; upstream's code expects nothing
    end
    return id, ...
end
kept("C_SpecializationInfo.GetSpecializationInfo", "hybrid", function(...)
    return noEmptySlot(realGetSpecializationInfo(...))
end, "plain [W PR15]; Forever's id 0 for an empty slot answered as nil (cleanup Q7)")

----------------------------------------------------------------------------------------------------------------------
-- Frames: the event facade's entry point (event-facade spec §2.1)

kept("CreateFrame", "virtual", I.Events.CreateFrame, "the event facade: a frame whose events subscribe to the layer")

----------------------------------------------------------------------------------------------------------------------
-- Passthroughs: the evidence per name from docs/forever-facade-notes.md ("[W sweep 2026-10-16]": the ForeverProbe sweep
-- read it plain in and out of combat; not combat state, and the trace counts any secret answer, event-facade spec §5)

local PASSTHROUGH = {
    { "AuraUtil.UnpackAuraData", "pure Lua unpack of a table" },
    { "C_AddOns.GetAddOnMetadata", "plain [W sweep 2026-10-16]" },
    { "C_AddOns.IsAddOnLoaded", "plain [W sweep 2026-10-16]" },
    { "C_AddOns.LoadAddOn", "not probed (state-changing); assumed plain" },
    { "C_ClassColor.GetClassColor", "plain [W sweep 2026-10-16]; table fields unverified" },
    { "C_ClassTalents.GetActiveConfigID", "plain [W sweep 2026-10-16]" },
    { "C_ClassTalents.GetHeroTalentSpecsForClassSpec", "plain [W sweep 2026-10-16]" },
    {
        "C_CooldownViewer.GetCooldownViewerCategorySet",
        "out of combat only; Plain-gated (Presence/CooldownViewer.lua)",
    },
    {
        "C_CooldownViewer.GetCooldownViewerCooldownInfo",
        "out of combat only; Plain-gated (Presence/CooldownViewer.lua)",
    },
    {
        "C_CooldownViewer.GetLayoutData",
        "out of combat; a string, secret-gated (Options/CooldownManagerLayout.lua, the player's consented layout only)",
    },
    { "C_CooldownViewer.IsCooldownViewerAvailable", "Plain-gated (Presence/CooldownViewer.lua)" },
    {
        "C_CooldownViewer.SetLayoutData",
        "writes the layout store raw (L1596, proven clean); only Options/CooldownManagerLayout.lua, after consent",
    },
    {
        "C_DamageMeter.GetCombatSessionFromType",
        "out of combat only; every field issecretvalue-gated (Outcomes/Meter.lua)",
    },
    { "C_DamageMeter.IsDamageMeterAvailable", "Plain-gated (Outcomes/Meter.lua)" },
    { "C_Item.GetDetailedItemLevelInfo", "plain [W PR13]" },
    { "C_Item.GetItemCount", "plain [W PR13]" },
    { "C_Item.GetItemGem", "plain [W PR13]" },
    { "C_Item.GetItemInfo", "plain [W PR13]" },
    { "C_Item.GetItemInfoInstant", "plain [W PR13]" },
    { "C_Item.GetItemSpell", "plain [W PR13]" },
    { "C_Item.IsCurrentItem", "plain [W PR13]" },
    { "C_Item.IsEquippedItem", "plain [W PR13]" },
    { "C_Item.IsUsableItem", "plain [W PR13]" },
    {
        "C_LossOfControl.GetActiveLossOfControlData",
        "plain [W PR18]; lockoutSchool secret in combat (live 2026-12-05)",
    },
    { "C_LossOfControl.GetActiveLossOfControlDataCount", "plain [W PR18]" },
    { "C_PetBattles.IsInBattle", "plain [W sweep 2026-10-16]" },
    { "C_PlayerInfo.IsPlayerInTimerunningHeroicWorldTier", "plain [W sweep 2026-10-16]" },
    { "C_PvP.IsWarModeDesired", "plain [W sweep 2026-10-16]" },
    { "C_SpecializationInfo.GetSpecialization", "plain [W PR15]" },
    { "C_SpecializationInfo.GetTalentInfo", "plain [W sweep 2026-10-16]" },
    { "C_Spell.GetOverrideSpell", "out of combat only; Plain-gated (Presence/CooldownViewer.lua's map)" },
    { "C_Spell.GetSpellDescription", "plain [W sweep 2026-10-16]" },
    { "C_Spell.GetSpellInfo", "plain [W sweep 2026-10-16]; table fields unverified" },
    { "C_Spell.GetSpellPowerCost", "plain [W §4]" },
    { "C_Spell.GetSpellTexture", "plain [W sweep 2026-10-16]" },
    { "C_Spell.IsCurrentSpell", "plain [W PR1]" },
    { "C_Spell.IsSpellDataCached", "plain [W sweep 2026-10-16]" },
    { "C_Spell.IsSpellHarmful", "plain [W sweep 2026-10-16]" },
    { "C_Spell.IsSpellHelpful", "plain [W sweep 2026-10-16]" },
    { "C_Spell.IsSpellPassive", "plain [W sweep 2026-10-16]" },
    { "C_Spell.RequestLoadSpellData", "plain [W sweep 2026-10-16]" },
    { "C_SpellActivationOverlay.IsSpellOverlayed", "plain [W PR11]" },
    { "C_SpellBook.FindSpellBookSlotForSpell", "plain [W sweep 2026-10-16]" },
    { "C_SpellBook.GetNumSpellBookSkillLines", "plain [W sweep 2026-10-16]" },
    { "C_SpellBook.GetSpellBookItemInfo", "plain [W sweep 2026-10-16]; table fields unverified" },
    { "C_SpellBook.GetSpellBookSkillLineInfo", "plain [W sweep 2026-10-16]; table fields unverified" },
    { "C_SpellBook.IsSpellInSpellBook", "plain [W sweep 2026-10-16]" },
    { "C_SpellBook.IsSpellKnown", "plain [W sweep 2026-10-16]" },
    { "C_Texture.GetAtlasInfo", "plain [W sweep 2026-10-16]; table fields unverified" },
    { "C_TooltipInfo.GetInventoryItem", "plain [W sweep 2026-10-16]; table fields unverified" },
    { "C_TooltipInfo.GetItemByID", "plain [W sweep 2026-10-16]; table fields unverified" },
    { "C_TooltipInfo.GetSpellByID", "plain [W sweep 2026-10-16]; lines[i].leftText secret in combat (fix 33)" },
    { "C_Traits.GetConfigInfo", "plain, walk identical in combat [W PR5]" },
    { "C_Traits.GetDefinitionInfo", "plain, walk identical in combat [W PR5]" },
    { "C_Traits.GetEntryInfo", "plain, walk identical in combat [W PR5]" },
    { "C_Traits.GetNodeCost", "plain, walk identical in combat [W PR5]" },
    { "C_Traits.GetNodeInfo", "plain, walk identical in combat [W PR5]" },
    { "C_Traits.GetSubTreeInfo", "plain, walk identical in combat [W PR5]" },
    { "C_Traits.GetTreeCurrencyInfo", "plain, walk identical in combat [W PR5]" },
    { "C_Traits.GetTreeNodes", "plain, walk identical in combat [W PR5]" },
    { "C_ActionBar.HasBonusActionBar", "plain [W gamepad keybinds, owner 2026-11-10]" },
    {
        "C_GamepadUI.GetFirstGamepadActionBarStorageSlotIndexForActiveStance",
        "plain, nil outside a form [W gamepad keybinds, owner 2026-11-10]",
    },
    {
        "C_GamepadUI.GetFirstGamepadActionStorageSlotIndex",
        "plain; nil without the gamepad action bars [W gamepad keybinds, owner 2026-11-10]",
    },
    { "C_VideoOptions.GetCurrentGameWindowSize", "plain [W sweep 2026-10-16]; table fields unverified" },
    { "GetActionInfo", "plain [W PR10]" },
    { "GetBindingKey", "plain [W PR10]" },
    { "GetBonusBarOffset", "plain [W PR10]" },
    { "GetBuildInfo", "plain [W sweep 2026-10-16]" },
    { "GetCVar", "plain [W sweep 2026-10-16]" },
    { "GetClassInfo", "plain [W sweep 2026-10-16]" },
    { "GetCursorInfo", "plain [W sweep 2026-10-16]" },
    { "GetFileIDFromPath", "plain [owner probe 2026-11-12: nil for a missing path]; read at script load (APL icon=)" },
    { "GetFrameCPUUsage", "plain [W sweep 2026-10-16]" },
    { "GetFramerate", "plain [W sweep 2026-10-16]" },
    { "GetInstanceInfo", "plain [W sweep 2026-10-16]" },
    { "GetInventoryItemID", "plain [W PR13]" },
    { "GetMacroItem", "unprobed; plain by the secrecy rule [W action bar glow]" },
    { "GetMacroSpell", "unprobed; plain by the secrecy rule [W action bar glow]" },
    { "GetNetStats", "plain [W sweep 2026-10-16]" },
    { "GetNumClasses", "plain [W sweep 2026-10-16]" },
    { "GetNumGroupMembers", "plain [W sweep 2026-10-16]" },
    { "GetNumSubgroupMembers", "plain [W sweep 2026-10-16]" },
    { "GetRealmName", "plain [W sweep 2026-10-16]" },
    { "GetShapeshiftForm", "plain [W §4 (stance)]" },
    { "GetShapeshiftFormInfo", "plain [W PR10]" },
    { "GetSpecializationInfoByID", "plain [W sweep 2026-10-16]" },
    { "GetStablePetInfo", "missing on Forever [W sweep 2026-10-16]" },
    { "HasOverrideActionBar", "plain [W sweep 2026-10-16]" },
    { "HasVehicleActionBar", "plain [W sweep 2026-10-16]" },
    { "InCombatLockdown", "plain [W §3; lags at PLAYER_REGEN_DISABLED]" },
    { "IsActionInRange", "plain [W PR7]" },
    { "IsInGroup", "plain [W sweep 2026-10-16]" },
    { "IsInInstance", "plain [W sweep 2026-10-16]" },
    { "IsInRaid", "plain [W sweep 2026-10-16]" },
    { "IsMounted", "plain [W sweep 2026-10-16]" },
    { "IsPlayerSpell", "plain [W sweep 2026-10-16]" },
    { "IsResting", "plain [W sweep 2026-10-16]" },
    { "IsSpellKnown", "plain [W sweep 2026-10-16]" },
    { "IsSpellKnownOrOverridesKnown", "plain [W sweep 2026-10-16]" },
    { "SecureCmdOptionParse", "plain [W sweep 2026-10-16]" },
    { "SpellIsSelfBuff", "plain [W sweep 2026-10-16]" },
    { "UnitAffectingCombat", "plain in combat [W PR14; gate spike]" },
    { "UnitCanAssist", "plain [W sweep 2026-10-16]" },
    { "UnitCanAttack", "plain in combat [W PR14; gate spike]" },
    { "UnitClass", "plain in combat [W PR14; gate spike]" },
    { "UnitClassBase", "plain in combat [W PR14; gate spike]" },
    { "UnitClassification", "plain in combat [W PR14; gate spike]" },
    {
        "UnitCreatureType",
        "plain in combat [W PR14; gate spike]; secret under the Map restriction (recorder lines, 2026-11-07)",
    },
    { "UnitEffectiveLevel", "plain [W sweep 2026-10-16]" },
    { "UnitFactionGroup", "plain [W sweep 2026-10-16]" },
    { "UnitHasVehicleUI", "plain [W sweep 2026-10-16]" },
    { "UnitInParty", "plain [W sweep 2026-10-16]" },
    { "UnitInRaid", "plain [W sweep 2026-10-16]" },
    { "UnitInVehicle", "plain [W sweep 2026-10-16]" },
    { "UnitIsConnected", "plain [W sweep 2026-10-16]" },
    { "UnitIsDeadOrGhost", "plain [W sweep 2026-10-16]" },
    { "UnitIsFriend", "plain in combat [W PR14; gate spike]" },
    { "UnitIsPVP", "plain [W sweep 2026-10-16]" },
    { "UnitIsPlayer", "plain in combat [W PR14; gate spike]" },
    { "UnitIsTrivial", "plain [W sweep 2026-10-16]" },
    { "UnitLevel", "plain in combat [W PR14; gate spike]" },
    { "UnitOnTaxi", "plain [W sweep 2026-10-16]" },
    { "UnitPowerType", "plain [W PR16]" },
    { "UnitRace", "plain [W sweep 2026-10-16]" },
    { "UnitSex", "plain [W sweep 2026-10-16]" },
}
for i = 1, #PASSTHROUGH do
    passthrough(PASSTHROUGH[i][1], PASSTHROUGH[i][2])
end

----------------------------------------------------------------------------------------------------------------------
-- The display class (Modern display spec §4, plan ruling 5): the raw function, untraced so no secret answer sits in the
-- trace's locals or counters, stored only in Facade.Display (tools/check_api_reads.sh lets only UI/Truth.lua read it).

-- knownRank(ids), a pack's read in both the sim and the belief: the highest rank of the list the spellbook knows (0
-- none). A facade read, so the belief running a pack function touches nothing of the core's. Memoised by rank list (weak
-- keys: a pack's lists live as long as the pack): spell knowledge changes only at SPELLS_CHANGED-class events, where
-- Facade.ForgetKnownRanks clears it (Engine/Sim/Events.lua), so a read between events makes no client call.
local knownRanks = setmetatable({}, { __mode = "k" })
function Facade.KnownRank(ids)
    local rank = knownRanks[ids]
    if rank then
        return rank
    end
    rank = 0
    for k = #ids, 1, -1 do
        if Facade.C_SpellBook.IsSpellKnown(ids[k]) == true then
            rank = k
            break
        end
    end
    knownRanks[ids] = rank
    return rank
end
function Facade.ForgetKnownRanks()
    for ids in pairs(knownRanks) do
        knownRanks[ids] = nil
    end
end

--- (re-pin design §3a, decision 11) Rotation window `name` as the belief holds it (Families/Windows.lua): up, the
--- open's time, its expiry, its refreshes and its step (0 unstepped); false, 0, 0, 0, 0 for a closed or unknown name.
--- Belief-only, like KnownRank: the core's one window read (owner "yes"), never the aura copy. Allocates nothing.
function Facade.Window(name)
    return VS.Window(name)
end

--- (option D, owner decision 2, 2026-11-11) How many enemies the belief holds aura `spellID` (any of its ranks) up on
--- at `now`: the target and every remembered target slot (Families/Auras.lua VS.Count.WithAura; slots keyed by GUID,
--- under Map by stable ID: Sources/Target.lua). nil when unknown: no target, a target no plate answered for at its
--- target change (Map, plates off or late: the others' cannot be known; a plate added later leaves it nil until the
--- next change, no flicker) or an aura the belief does not track.
--- Belief-only, like Window: the core's second belief read (`active_dot`). Allocates nothing.
function Facade.DebuffCount(spellID, now)
    if I.curSlot == 0 or I.targetNoPlate or I.auras.bySpell[spellID] == nil or I.auras.n < 2 then
        return nil
    end
    return VS.Count.WithAura(spellID, now)
end

--- (ledger L1734, owner's A, 2026-11-22) The target's stable ID (Sources/Target.lua, unit-registry spec §2.8): an
--- integer while the GUID is secret (the Map restriction), 0 for a target read plain, nil with no target. Never a
--- GUID and never one's stand-in. Belief-only, like DebuffCount: the core's third belief read, by the swapped-cast
--- compare alone (Engine/Sim/State.lua HandleEvent, its in-flight cast's pin). Allocates nothing.
function Facade.TargetID()
    if I.targetSlot == 0 then
        return nil
    end
    return I.targetID
end

--- (L1805, owner "yes" 2026-11-23: the one new belief read for it) Whether the hidden values of one kind answer now,
--- each on its own (Families/Player.lua, Sources/Bands.lua VS.Known): Facade.KNOWN_HEALTH the player's health (false:
--- it reads full), KNOWN_POWER power type `powerType` (false: the model), KNOWN_AURA the hidden-value library's aura
--- kind. Belief-only, like TargetID: the core's fourth belief read, by the APL conditions `health.known`,
--- `<power>.known` and `aura.known` alone (Engine/Sim/State.lua). Allocates nothing.
Facade.KNOWN_HEALTH, Facade.KNOWN_POWER, Facade.KNOWN_AURA = 1, 2, 3
function Facade.Known(kind, powerType)
    return VS.Known(kind, powerType)
end

--- (refactor Pr-5, lane R14; owner "Allow the crossing", L1819 (2)) How many observed facts have changed a believed
--- value so far (VirtualState.lua I.facts): monotone, so only a change of it means anything. Belief-only, like Known:
--- the core's fifth belief read, by Engine/Output.lua's steady icons alone (a fact since a display's last publish
--- releases its hold). Allocates nothing.
function Facade.FactCount()
    return I.facts
end

Facade.Display = {}
local function display(name, reason)
    local nsName, key = split(name)
    local t = Facade.Display
    if nsName then
        t[nsName] = t[nsName] or {}
        t = t[nsName]
    end
    t[key] = resolve(name) or nothing
    inventory[#inventory + 1] = name
    status[name], why[name] = "display", reason
end
display(
    "C_Spell.GetSpellCooldownDuration",
    "a duration object (userdata; its getters secret in combat), 56 B per call [W PR11, PR28]; MayReturnNothing [SP:327-343]; for a widget only (Cooldown:SetCooldownFromDurationObject), UI/Truth.lua"
)
do -- asked by the known rank, as GetSpellCooldown (a superseded rank has no cooldown of its own)
    local raw = Facade.Display.C_Spell.GetSpellCooldownDuration
    Facade.Display.C_Spell.GetSpellCooldownDuration = function(spellID, ...)
        return raw(VS.KnownID(spellID), ...)
    end
end

----------------------------------------------------------------------------------------------------------------------

table.sort(inventory)

function Facade.Status(name)
    return status[name]
end
function Facade.Why(name)
    return why[name]
end
function Facade.Inventory()
    return inventory
end

-- Snapshot's line: what the trace counted (allocates; debugging only).
I.OnSnapshot(function(out)
    local parts = {}
    for name, n in pairs(Facade.secrets) do
        parts[#parts + 1] = name .. "=" .. n
    end
    table.sort(parts)
    out[#out + 1] = "facade secret passthrough answers: " .. (#parts > 0 and table.concat(parts, " ") or "none")
end)
