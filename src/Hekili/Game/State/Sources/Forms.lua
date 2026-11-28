-- Game/State/Sources/Forms.lua
-- Shapeshift form sources: stances are forms, not buffs, so the aura walk never lists them. Every poll reads the plain
-- GetShapeshiftForm; when its answer changes (and at the first poll after a build), GetShapeshiftFormInfo's 4th returns
-- (each form's spell ID) put each tracked player aura that is a form up with no expiry (the active one) or down (the
-- rest), as the walk's own `Read`s. An unchanged answer is no news: it never beats a newer write (our form cast, a walk
-- read), as a stuck client's "no form" erased the modelled form live (L2037). The walk leaves a form aura it did not find
-- alone (I.formAura): the form reads own it, until a read that is not plain hands it back to the walk. A form the walk
-- also lists (Druid forms) reads the same from both: no expiry, 1 stack.
-- Two refinements (L2037):
-- - a changed answer that is not the form of our own form cast heard within I.SAME_FRAME waits that window (a shift
--   fires UPDATE_SHAPESHIFT_FORM twice, 13-17 ms apart, the first still showing the old state: BandProbe2 2026-11-20);
-- - against a 0 answer, a usable ability whose registered `form` names one tracked form proves that form (the ladder's
--   answer of this drain, Sources/Power.lua poll 2; usable only, not short; two forms proved prove nothing).
-- Stealth (C5) follows the event pattern: a player aura flagged `isStealthed` is put up with no expiry or down from
-- IsStealthed (no SecretWhen* flag in the API docs, but unprobed in combat: Rogue Q5) at the first poll and after
-- UPDATE_STEALTH or UPDATE_SHAPESHIFT_FORM; a secret answer reads nothing and hands the aura back to the walk.
-- Credits: secret-value handling after Catnip's (Durts) research.

local _, ns = ...
local VS, I = ns.VirtualState, ns.VirtualStateInternal
local S = I.Sources
local Obs, ReadOf = VS.Obs, I.ReadOf
local Plain, Direct = S.Plain, S.Direct

-- By player aura index: true once a form read named it. Sources/Auras.lua's walk skips these when logging misses.
local isForm = {}
I.formAura = isForm
local pending = false
-- The form answer last logged (GetShapeshiftForm's, or a proven form's index against its 0); -1 none since the build or
-- a read that was not plain.
local lastForm = -1
-- From the last full read: by form index, its tracked aura (0 none); by aura index, its form index.
local slotJ, slotOf = {}, {}
-- The proofs: by k, an ability whose registered `form` names a tracked aura and that the ladder asks (a spender), and
-- that aura. Built at OnBuild.
local proofA, proofJ, proofN = {}, {}, 0
-- By spell ID: true once this build warned that the form's spell matches no registered aura.
local warned = {}
local UNTRACKED = "Forever: shapeshift form %d (spell %d) matches no registered aura; the belief cannot see this form"
-- The player auras flagged `isStealthed`: their indices 1..n (the facade's IsStealthed policy reads them too).
local stealthIdx = { n = 0 }
I.stealthAuras = stealthIdx

I.OnBuild(function(def)
    for j in pairs(isForm) do
        isForm[j] = nil
    end
    for j in pairs(slotOf) do
        slotOf[j] = nil
    end
    stealthIdx.n = 0
    for j = 1, #def.auras do
        if rawget(def.auras[j], "isStealthed") == true then
            stealthIdx.n = stealthIdx.n + 1
            stealthIdx[stealthIdx.n] = j
        end
    end
    proofN = 0
    for a = 1, #def.abilities do
        local f = rawget(def.abilities[a], "form") -- a function (a choice of forms) proves nothing
        local j = type(f) == "string" and I.auras.byKey[f]
        if j and (def.abilitySlot[a] or 0) > 0 then
            proofN = proofN + 1
            proofA[proofN], proofJ[proofN] = a, j
        end
    end
    for id in pairs(warned) do
        warned[id] = nil
    end
    lastForm, pending = -1, true
end)

-- The client calls, where they are read (the secrets check sees them); each is pcall'd and its answer Plained.
local function activeForm(api)
    return api.GetShapeshiftForm() -- secret: Plain by the caller
end
local function numForms(api)
    return api.GetNumShapeshiftForms() -- secret: Plain by the caller
end

-- Unread forms: the walk owns those auras again (the stealth auras stay with their own reads).
local function handBack()
    for j in pairs(slotOf) do
        isForm[j] = nil
    end
    lastForm = -1
end

-- Logs every tracked form aura up (form index `active`) or down at t; warns once per build about an untracked form.
-- Allocates nothing but that warning.
local function read(api, t, active)
    local okN, rawN = pcall(numForms, api)
    local n = okN and Plain(api, rawN)
    if type(n) ~= "number" then
        handBack()
        return
    end
    for j in pairs(slotOf) do
        isForm[j], slotOf[j] = nil, nil
    end
    local bySpell = I.auras.bySpell
    for i = 1, n do
        local ok, _, _, _, rawSpell = pcall(api.GetShapeshiftFormInfo, i) -- secret: Plain next
        local spell = ok and Plain(api, rawSpell)
        local j = bySpell[spell or false]
        slotJ[i] = j or 0
        if j then
            isForm[j], slotOf[j] = true, i
            Direct(Obs.Read, t, j, i == active and -1 or 0, ReadOf.Aura) -- a = j: unit 1, the player
        elseif type(spell) == "number" and not warned[spell] and I.def.error then -- the core's channel, in the build
            warned[spell] = true
            I.def.error(UNTRACKED, i, spell) -- formats only here: once per spell per build
        end
    end
    lastForm = active
end

-- The form index a usable form-only ability proves (0 none, or two forms proved). Allocates nothing.
local function proven()
    local usable, p = I.usableNow, 0
    for k = 1, proofN do
        local j = proofJ[k]
        if usable[proofA[k]] == 1 and j ~= p then
            if p ~= 0 then
                return 0
            end
            p = j
        end
    end
    return slotOf[p] or 0
end

-- Whether answer `active` waits: our own form cast was heard within I.SAME_FRAME of t and names another form.
local function waits(active, t)
    local j = I.auras.bySpell[I.ownCastSpell]
    return j ~= nil and slotOf[j] ~= nil and t - I.ownCastT <= I.SAME_FRAME and slotJ[active] ~= j
end

local function stealthed(api)
    return api.IsStealthed() -- secret: Plain by the caller
end

-- Logs every `isStealthed` aura up (no expiry) or down at t from one plain IsStealthed read; a secret or failed read
-- logs nothing and hands those auras back to the walk. Allocates nothing.
local function readStealth(api, t)
    if stealthIdx.n == 0 then
        return
    end
    local ok, raw = pcall(stealthed, api)
    local on = ok and Plain(api, raw)
    for k = 1, stealthIdx.n do
        local j = stealthIdx[k]
        if type(on) == "boolean" then
            isForm[j] = true
            Direct(Obs.Read, t, j, on and -1 or 0, ReadOf.Aura)
        else
            isForm[j] = nil
        end
    end
end

-- The reads wait for the poll, which runs after the frame's staged casts are flushed: a stance cast's modelled
-- expiry folds first and the read's no-expiry lands after it.
local function changed()
    pending = true
end
S.On("UPDATE_SHAPESHIFT_FORM", nil, changed)
S.On("UPDATE_STEALTH", nil, changed)

-- Poll 9: the form every poll (logged on a changed answer); stealth at the first poll after a build or an event.
-- Allocates nothing (but the untracked-form warning).
S.Poll(9, function(api, t)
    local ok, raw = pcall(activeForm, api)
    local active = ok and Plain(api, raw)
    if type(active) ~= "number" then
        if lastForm ~= -1 then
            handBack()
        end
    else
        if active == 0 and proofN > 0 then
            active = proven()
        end
        if active ~= lastForm and not waits(active, t) then
            read(api, t, active)
        end
    end
    if pending then
        pending = false
        readStealth(api, t)
    end
end)
