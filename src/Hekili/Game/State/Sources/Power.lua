-- Game/State/Sources/Power.lua
-- Power sources (spec §4.2, §4.3): UNIT_POWER_FREQUENT ticks, max reads, poll 1 (readable resources, their maxima,
-- the out-of-combat regen read) and poll 2 (the usability ladder: C_Spell.IsSpellUsable per tracked spender, a
-- secret in either return being no news), plus the usability events (urgent: a flip is news).
-- Credits: secret-value handling after Catnip's (Durts) research.
-- Ported from Taco Dog Forever, src/TacoDogForever/Sources/Power.lua (the usability ladder :64-99, Sources.Usability at :70).

local _, ns = ...
local VS, I = ns.VirtualState, ns.VirtualStateInternal
local S = I.Sources
local Obs, ReadOf = VS.Obs, I.ReadOf
local Plain, Stage, Direct, Note = S.Plain, S.Stage, S.Direct, S.Note

-- By ability index: the last usability answer reported (-1 none, 0 not, 1 usable, 2 short). Poll 2 asks every spender
-- each drain, so after it this is the drain's own answer; Sources/Forms.lua (poll 9) reads it as a form proof.
local last = {}
I.usableNow = last
-- By slot: its maximum answered plain since the build (a read equal to the believed max is none logged, so the family's
-- maxRead does not say it). A percent band is points only then (Bands.lua).
I.maxPlain = {}
-- By slot: its last read answered a plain number (a secret or nil target-bound answer reads 0, below: no fact, L1832).
I.readPlain = {}
I.Scope(I.maxPlain, false, "power.build") -- scoped state (refactor Pr-10), per resource slot
I.Scope(I.readPlain, false, "power.build")
I.Scope(last, -1, "power.build.ability")

-- Asks every tracked spender (an ability whose cost is paid from a tracked resource). `onlyChanged`: report only
-- the answers that changed (the events); `direct`: into the log (the poll) rather than staged. True when any
-- answer changed. Allocates nothing.
local function usability(api, t, onlyChanged, direct)
    local A = I.ab
    local any = false
    for a = 1, A.n do
        if A.slot[a] > 0 then
            local rawOk, rawShort = api.C_Spell.IsSpellUsable(A.qid[a]) -- secret: both tested with issecretvalue next
            if api.issecretvalue(rawOk) or api.issecretvalue(rawShort) then
                Note("IsSpellUsable", "secret")
                last[a] = -1 -- no answer this drain: a stale one must not stand as a form proof (L2037)
            else
                local ok, short = Plain(api, rawOk), Plain(api, rawShort)
                if ok ~= nil then
                    Note("IsSpellUsable", "readable")
                    local state = ok and 1 or (short and 2 or 0)
                    if last[a] ~= state then
                        any = true
                    end
                    if not onlyChanged or last[a] ~= state then
                        last[a] = state
                        local b, c = ok and 1 or 0, (not ok and short) and 1 or 0
                        if direct then
                            Direct(Obs.Usable, t, a, b, c)
                        else
                            -- it folds after a swap logged since: c carries the swap serial (Families/TargetHealth.lua)
                            Stage(Obs.Usable, t, a, b, c == 1 and c or -1 - I.targetSwapN)
                        end
                    end
                end
            end
        end
    end
    return any
end

I.OnBuild(function(def)
    for a = 1, #def.abilities do
        I.Reset("power.build.ability", a)
    end
    for r = 1, #def.resources do
        I.Reset("power.build", r)
    end
end)

local function onUsable(api, t)
    if I.built and usability(api, t, true, false) then
        S.Edge()
    end
end
S.On("SPELL_UPDATE_USABLE", nil, onUsable)
S.On("ACTION_USABLE_CHANGED", nil, onUsable)

S.On("UNIT_POWER_FREQUENT", "player", function(api, t, unit, token)
    local r = unit == "player" and token and I.res.slotOfToken[token]
    if r then
        Stage(Obs.PowerTick, t, r)
    end
end)

local function readMax(api, t, direct)
    local R = I.res
    for r = 1, R.n do
        local raw = api.UnitPowerMax("player", R.type[r]) -- secret: Plain next
        local max = Plain(api, raw)
        if type(max) == "number" and max > 0 then
            I.maxPlain[r] = true
            if max ~= R.max[r] then
                if direct then
                    Direct(Obs.Read, t, r, max, ReadOf.Max)
                else
                    Stage(Obs.Read, t, r, max, ReadOf.Max)
                end
            end
        end
    end
end

S.On("UNIT_MAXPOWER", "player", function(api, t, unit)
    if unit == "player" then
        readMax(api, t, false)
    end
end)

S.On("UNIT_DISPLAYPOWER", "player", function(api, t, unit)
    if unit == "player" then
        readMax(api, t, false)
    end
end)

-- A slot the game binds to one target (def `onTarget`, L90; owner probes 2026-11-06): the pool UnitPower answers
-- survives a target swap, but only the count on the current target is usable, GetComboPoints("player", "target")
-- (plain in combat). With no target the client most likely answers 0 (a nil reads 0 too); a secret answer reads 0,
-- never the pool: after a swap the pool is the stale count, and a hidden finisher beats one the game refuses.
-- Idempotent (PLAYER_TARGET_CHANGED fires twice a swap; COMBO_TARGET_CHANGED may follow it).
local function readOnTarget(api, t, r)
    local raw = api.GetComboPoints("player", "target") -- secret: Plain next
    Note("GetComboPoints", S.StatusOf(api, raw))
    local v = Plain(api, raw)
    I.readPlain[r] = type(v) == "number"
    Direct(Obs.Read, t, r, type(v) == "number" and v or 0, ReadOf.Resource)
end

local function onTargetChanged(api, t)
    local R = I.res
    for r = 1, R.n do
        if R.onTarget[r] then
            readOnTarget(api, t, r)
        end
    end
end
S.On("PLAYER_TARGET_CHANGED", nil, onTargetChanged)
-- L103: the points moved to another target at the same count (no power event); session O, O15: registerable, no payload
S.On("COMBO_TARGET_CHANGED", nil, onTargetChanged)

-- Poll 1: readable resources (types plain in combat, e.g. combo points), maxima, the out-of-combat regen read.
S.Poll(1, function(api, t)
    local R = I.res
    readMax(api, t, true)
    for r = 1, R.n do
        local v
        if R.onTarget[r] then
            readOnTarget(api, t, r)
        else
            local raw = api.UnitPower("player", R.type[r]) -- secret: Plain next
            Note("UnitPower", S.StatusOf(api, raw))
            v = Plain(api, raw)
        end
        if type(v) == "number" then
            I.readPlain[r] = true
            Direct(Obs.Read, t, r, v, ReadOf.Resource)
        elseif not R.onTarget[r] then
            I.readPlain[r] = false -- a secret answer: no fact (readOnTarget sets its own)
        end
        if not I.inCombat and R.swing[r] == 0 then
            local rawIn, rawAct = api.GetPowerRegenForPowerType(R.type[r]) -- secret: Plain next
            local idle, act = Plain(api, rawIn), Plain(api, rawAct)
            -- A 0 for a slot resting at its maximum (its pack's `rest = "max"`) is a form that does not regenerate it: skip.
            if R.fsr[r] then
                -- an `fsr` slot (C3): not casting is both parts, casting the mp5 part alone
                if
                    type(idle) == "number"
                    and type(act) == "number"
                    and idle >= act
                    and (idle ~= 0 or not R.restMax[r])
                    -- news: a rate that differs, or a band still open (a read equal to the seed narrows it, L1289)
                    and (act ~= R.regE[r] or idle - act ~= R.spE[r] or R.regL[r] ~= R.regH[r] or R.spL[r] ~= R.spH[r])
                then
                    Direct(Obs.Read, t, r, act, ReadOf.Regen)
                    Direct(Obs.Read, t, r, idle - act, ReadOf.RegenSpirit)
                end
            elseif
                idle ~= nil
                and type(act) == "number"
                and (act ~= R.regE[r] or R.regL[r] ~= R.regH[r])
                and (act ~= 0 or not R.restMax[r])
            then
                Direct(Obs.Read, t, r, act, ReadOf.Regen)
            end
        end
    end
end)

-- Poll 2: the usability ladder, every answer a rung.
S.Poll(2, function(api, t)
    usability(api, t, false, true)
end)
