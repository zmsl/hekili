-- Game/State/Sources/Auras.lua
-- Aura sources (spec §4.5): one C_UnitAuras.GetAuraDataByIndex walk per tracked unit per UNIT_AURA, helpful then
-- harmful, each call pcall'd; the walk stops at the first error, secret or nil (in combat that is one call per
-- filter). Entries whose spellId is tracked become `Read` observations straight to the log (remaining time, stacks).
-- After a complete walk, a believed-up aura it did not find (or one an earlier walk read up for the same fold) is
-- logged down, but in combat only once that aura was seen readable in combat (before that, a miss may be the client
-- hiding it). Combat's end queues one more walk (poll 10).
-- A player aura with `overlay = spellID` (C2) is also read from C_SpellActivationOverlay.IsSpellOverlayed (poll 11)
-- while the player walk is secret or stopped: on is a `Read` with no expiry, off a `Read` down.
-- Credits: the pcall-then-issecretvalue handling and the "seen readable in combat" rule follow Catnip's (Durts)
-- secret-value research.
-- Ported from Taco Dog Forever, src/TacoDogForever/Sources/Auras.lua (:42, :58-61, :74, :148).

local _, ns = ...
local VS, I = ns.VirtualState, ns.VirtualStateInternal
local S = I.Sources
local Obs, ReadOf = VS.Obs, I.ReadOf
local Plain, Direct, Note = S.Plain, S.Direct, S.Note
local HUGE = math.huge

-- A safety cap: the walk stops at the first empty slot, so the cap costs nothing; a unit with more auras than the cap
-- in one filter would hide a tracked aura past it.
local SCAN = 128
local FILTERS = { "HELPFUL", "HARMFUL" }
-- The walk status per unit index ("aura walk <unit>", built at OnBuild for every tracked unit), so Snapshot tells
-- them apart.
local WALK = {}

-- By unit index and aura index: the walk serial that last found it, whether it was seen plain in combat, and the drain
-- serial its last up read folds in (upD: a later walk that misses it before that fold logs it down, the belief not up
-- yet: an aura gained and spent in one frame).
local found, seen, upD = {}, {}, {}
local serial = 0
-- Set when combat ends: the belief's in-combat down-states stand until a plain walk, and no UNIT_AURA comes while the
-- buffs stay unchanged.
local pending = false
-- Whether the last player walk completed (plain): then it wins over the overlay reads, except that a permanent aura with
-- `overlay` still goes down while its glow is off.
local playerPlain = true
I.playerWalkPlain = true -- its copy for Families/Auras.lua (the stack band)
local targetPlain = true -- its twin for the target's walk (presence, providers decision 80)
-- The player auras with a numeric `overlay`: their aura indices and overlay spell IDs (built at OnBuild).
local OVL_J, OVL_ID, OVL_N = {}, {}, 0
-- The per-aura presence audit (providers spec §4.3, decision 90), keyed (u - 1) * AURA_UNIT + j for the player and the
-- target: the provider's facts the consumer took and those that contradicted the belief. Preallocated at OnBuild,
-- zeroed at each fight's start.
local facts, disagree = {}, {}
-- By the same key: the time of the last Read staged (the drain's fold takes it), 0 none. Only a second stage in the
-- same drain (an edge, then the poll, or a clamp) is held back: a stage can be due at two polls in a row (a debounce
-- that elapsed, then a re-open after a close).
local staged = {}
-- By the same key: 1 when the first plain walk after combat corrected the believed presence (spec §2.6, decision 105),
-- per fight. At most one count per key: exp0 moves only at the fold, so every walk of the exit frame (a UNIT_AURA one,
-- then poll 10's) sees the same stale belief.
local exitFix = {}
local exiting = false -- from PLAYER_REGEN_ENABLED until poll 10's walk completes
I.presenceFacts, I.presenceDisagree, I.auraExitFix = facts, disagree, exitFix
local KEY = {} -- aura index -> its key, for the Snapshot lines
-- Who opened the record's current application (cdm-default rule 2.5.1, decision 111), by the same key: ours[k] 0 none,
-- BY_CAST our cast (Families/Now.lua, I.AuraOurs), BY_CDM a CDM UP that opened it, BY_WALK an out-of-combat walk read with source
-- player or pet; valid only while the record's application is still the one ours names (oursSer[k]: another
-- application, a target swap's other mob, an undone cast or a close all move it). upAt[k]: the last poll the reduced
-- fact read UP. claimT[k]: the t of the CDM UP or walk read that set ours; its fold re-anchors oursAp and oursSer
-- (I.AuraClaimFolded).
local BY_CAST, BY_CDM, BY_WALK = 1, 2, 3
local ours, oursAp, upAt, claimT = {}, {}, {}, {}
local oursRank = {} -- 1: ours is a cast of a rank variant's own spell ID below the known top rank (L2234): no verdict judges it
-- oursSer[k]: the application serial (Families/Auras.lua U.ser) ours names; oursAp stays its applied time, for the
-- windows that count from it (refactor Pr-6: identity by serial, time by time).
local oursSer = {}
I.auraOurs = ours
-- Rules 3-4 (C2, decision 112 as amended by the owner's rule, L310: trust the belief's duration). A CDM UP with no model
-- record behind it opens one at once: its registered duration (DUR[j], -1 none) from max(fact.t, applied) when that
-- outlasts HOLD, else LONG. A record believed up is never extended: at the model's expiry it goes down on its own;
-- only an item lit continuously HOLD past that expiry re-establishes it, once, LONG (a permanent player aura: -1, as
-- before; LONG is finite where a duration exists: inf - inf is NaN), closed by the observed down (rule 1). A LONG
-- record whose CDM stops answering UP (UNKNOWN, a hidden viewer, the leaf off, a target change) is clamped to HOLD
-- once.
-- LAT (cdm-facts item 3, L448; was the 1.0 s guess D9): the measured Cooldown Manager latency with a margin. Cast to
-- light p50 15 ms, p99 27 ms, max 109 ms of 110 casts (L448), a 100-120 ms tail and one 323 ms debuff light (L361);
-- light to dark at the modelled expiry within 50 ms (L361: four auras, buffs and debuffs). LAT = 0.35 s covers the worst
-- light seen with ~25 ms to spare and every dark at expiry seven times over. It feeds HOLD and REFRESH_LAG only (the
-- verdict's W0 is the owner's 0.5 s, below). HOLD has three uses: hold()'s threshold (a CDM open gets its remaining
-- time only past HOLD, else LONG), rule 4's debounce (lit HOLD past the model's expiry; the 50 ms dark evidence is
-- for this one), and the LONG clamp (a record whose CDM stops answering is held HOLD more; its debounce then counts
-- from that clamped expiry, fix round 1 I2). The rule's alternatives (4b's re-stage within LAPSE of the expiry, L309's
-- LONG re-stage) were measured and removed (cdm-default Task 9, review S2).
local LAT = I.Lat.lag("cdm.light")
local HOLD, LONG = LAT, 3600
-- D14: after our cast wrote an application, its NONE closes it only once the fact read UP REFRESH_LAG after the write: an
-- item still showing the old application inside the client's latency says nothing of the new one.
-- The item's light after our cast: LAT (above; was the unmeasured 0.5 s).
local REFRESH_LAG = LAT
local DUR = {}
-- By key (L310): lastE the model's expiry the last time an UP answer found the record up (0: none, or the item went
-- dark since), lastSt its stacks; longE the expiry of the LONG write still standing (0 none). anyLong, anyLast: some
-- longE, lastE set since the last poll with no live slot.
local lastE, lastSt, longE = {}, {}, {}
local anyLong, anyLast = false, false
-- Decision 114: 1 while the player's reduced fact is UP, else 0. Its one reader is the hit consumer (Families/Auras.lua's
-- Obs.PlayerHit handler): a `consumedBy` aura keeps its last stack while it is 1.
local floor = I.auraFloor or {}
I.auraFloor = floor
local floorSet = false -- some floor[j] is 1
-- The edge (owner rulings L345-L351): the router's fact.edge is the t of an observed dark -> lit flip (an EDGE, 0 a
-- SEED). By key: anAp the applied time of the cast-opened application last matched to an edge (once each);
-- emcN/emcSum/emcLast the edge minus our cast's start; cyT/cyD/cyAp/cyE the open cycle (edge, the
-- record's own duration, applied, expiry), cyN/cySum/cyObs/cyMod the closed cycles (observed dark - edge against the
-- modelled duration); seedAp the applied time of a record a SEED opened (unknown age while it is still the record's).
-- Diagnostics only: the cast's start stands (L347). Anchoring the expiry at the edge was measured and lost on agreement
-- (cdm-edge-anchor lane: the edge is a sweep's t, late against the truth by the viewer's latency and up to a poll).
-- shortcut: EDGE_WIN 1.0 s bounds edge-cast adjacency (cast events late up to 0.3 s, viewer lag up to 0.5 s, a poll
-- gap); a refresh cast within it of a fresh light is matched too; set it from the LAT probe (Task 10).
local EDGE_WIN = 1.0
local anAp, emcN, emcSum, emcLast = {}, {}, {}, {}
local cyT, cyD, cyAp, cyE, cyN, cySum, cyObs, cyMod, seedAp = {}, {}, {}, {}, {}, {}, {}, {}, {}
-- Per fight: polls an UP waited on the debounce past the model's expiry, and the re-establishes it made.
local holdN = { waits = 0, fires = 0 }
I.presenceHold = holdN
-- The verdict (cdm-verdict §2.3-§2.5, decisions 119-122): an up record our evidence opened, its proven item dark
-- (fact.pdark) and not UP for W past the latest of the write, the last UP and the dark's start (fact.pdarkT), is
-- closed once. By key: W[k] its window
-- (W0 for a walk or CDM opener, max(W0, travel + TOL) for our cast), verdictAt[k] the last verdict's t while a light
-- within STRIKE_WIN may still prove it wrong (0 none); per fight verdictN, strikeN, darkN (1: pdark seen) and refundN
-- (the closes that refunded our missed cast, L1029), backN (those refunds a light took back) and lateN (the lights
-- within LATE of a verdict: re-opened, any refund taken back, no strike; L1781 M-b); refPend[k] 1 while
-- the last verdict's refund may still be struck (its strike window). A verdict is counted when its close folds (I.AuraVerdictClosed),
-- never at the stage.
-- W0 and TOL (owner ruling O1 (a), L1770; were the spec's 1.0 s and 0.3 s, then LAT): 0.5 s after the write and after a
-- travel alike. The worst fresh light measured is 323 ms (1 of about 250, L361; cast to light p99 27 ms, L448), so 0.5
-- leaves a 177 ms margin, and the deadline wake keeps the verdict prompt at cast + 0.5. STRIKE_WIN 2.0 s stays (a
-- guard: wider only takes back more wrong verdicts).
local W0, TOL, STRIKE_WIN = 0.5, 0.5, 2.0
-- LATE (owner ruling O1 (b), L1770): a light within LATE of the verdict is a late light (a lag spike past W), not a
-- wrong item: the record re-opens and the refund is taken back, but no strike counts toward the item's STRIKES_MAX
-- (strikes last until the next map build). A light later than LATE, still inside STRIKE_WIN, strikes as before.
local LATE = 1.0
-- strikePend[k]: the t of a light within STRIKE_WIN of a verdict (0 none), decided at the next poll, after this drain's
-- fold has run our recast's write (the first Opus round's M2: the polls run before the fold).
local W, verdictAt, verdictN, strikeN, darkN, strikePend, refundN = {}, {}, {}, {}, {}, {}, {}
local backN, refPend, lateN = {}, {}, {}
I.auraVerdict = -- read-only
    { W = W, at = verdictAt, n = verdictN, strikes = strikeN, refunds = refundN, back = backN, late = lateN }
I.presenceVerdict, I.presenceStrike = verdictN, strikeN -- the harness's names (loop.lua sums them per unit)
-- lateTo[k]: STRIKE_WIN past the last close of k by the Cooldown Manager (rule 1's stage or a verdict's fold), 0 none. A
-- family item lit before it with no member up names that member (the leaf's member()): its late light re-opens and
-- strikes as a one-aura item's does (cdm-verdict §2.7).
local lateTo = {}
I.auraLateTo = lateTo
-- L451: a light past LATE within STRIKE_WIN of a verdict that is the aura's own re-application is no strike (the
-- refund take-back stands: a client fact after the verdict may be our cast landing late, L1029). (A) AGAIN[j]: the pack
-- declares the aura `reapplies` (it comes back on its own). (D) a flip: a client fact (the overlay glow while the walk
-- is not plain, a complete walk under its trust rule) showed it gone after the verdict, then back, folded in a drain
-- before the light's. By key, while a strike window is open (verdictAt), reset at the verdict's fold: goneD the drain
-- serial folding the latest gone, backD the first back after it. spare[k] 1: the light pending a strike is the
-- aura's own (decided at the light). drains counts the drains (poll 10); foldD the serial a walk inside poll 10 gets
-- (an event's walk folds at the next drain: drains + 1). A level-triggered glow or walk of an aura up throughout (a
-- wrong verdict) never shows it gone: no flip, the strike stands.
local AGAIN, goneD, backD, spare = {}, {}, {}, {}
local drains, foldD = 0, nil
local FAM = {} -- aura index -> the pack's family name (compared, never interpreted), false none
-- The verdict's deadline (cdm-facts item 2, L1764): poll 15 judges only in a drain and a drain runs only in a Hekili
-- update, so with no update at the deadline the close waited for the next one (live: the next cast's, rake-miss
-- investigation §1). dueAt[k]: the verdict's own deadline (due() below, refactor Pr-3: one computation for the verdict
-- and its wake) of a target record our cast wrote, armed at the write over a proven item dark (a verdict possible)
-- and moved later by a verdict that declined only for time (the watch began after the write), 0 none; nextDue the
-- earliest. The
-- OnUpdate lane forces one cycle at it through onEdge's own path (UNIT_AURA on the target token): that drain sweeps and
-- poll 15 judges, every guard as before. A light since the write, or the record no longer that cast's, cancels it. It
-- fires only in combat and for a record judgeable then (fix round 1 M4: each fire is a forced update and a full core
-- aura rescan; tested at the fire, so an opener cast just before the combat flag keeps its wake). The owner approved
-- this content-free target UNIT_AURA from a timer, through onEdge's own delivery (O2, L1771), gated to the target token
-- (L1827, refactor plan Q10): a player record is never armed.
local dueAt, nextDue = {}, HUGE
local judgeable -- (j, u): defined below, with apply's guards
-- The verdict's deadline for record k (refactor Pr-3, taxonomy D-A3; cdm-verdict §2.3): W past the latest of the
-- application judged (ap), the last UP and the start of the watched dark (fact.pdarkT: a swap back, a viewer shown
-- again, a re-point: W counts from when the watching began). The verdict and its wake both read it. Allocates nothing.
local function due(k, ap, F)
    local from, since = upAt[k] > ap and upAt[k] or ap, F.pdarkT[k]
    if since > from then
        from = since
    end
    return from + W[k]
end

-- Scoped state (refactor Pr-10, VirtualState.lua's I.Scope): each per-record array (by key k) with the scopes that
-- reset it. build: every record (OnBuild); pull: a fight's start (PLAYER_REGEN_DISABLED, dueAt kept by design: a wake
-- armed before the pull still fires); target: a target change, the target's records; application: a close of the
-- record (closeRecord). floor (player only, beside DUR) and the scalars stay hand-written.
local B, P, TG, AP = "aura.build", "aura.pull", "aura.target", "aura.application"
I.Scope(lastE, 0, B, P, AP)
I.Scope(lastSt, 0, B, P, AP)
I.Scope(longE, 0, B, P, AP)
for _, a in ipairs({ facts, disagree, staged, exitFix }) do
    I.Scope(a, 0, B, P)
end
for _, a in ipairs({ ours, oursAp, oursSer, oursRank, upAt, claimT, anAp, cyD, cyAp, cyE, seedAp }) do
    I.Scope(a, 0, B)
end
for _, a in ipairs({ emcN, emcSum, emcLast, cyN, cySum, cyObs, cyMod, verdictN, strikeN, darkN, refundN, backN, lateN }) do
    I.Scope(a, 0, B, P)
end
I.Scope(W, W0, B)
for _, a in ipairs({ cyT, verdictAt, strikePend, refPend, lateTo, goneD, backD, spare }) do
    I.Scope(a, 0, B, P, TG)
end
I.Scope(dueAt, 0, B, TG)

-- A close of record k (rule 1, the verdict, the avoid undo, no live slot, dark past the model's expiry, a target
-- change, a fight's start): the debounce memory goes, so a light at the next poll re-opens at once instead of waiting
-- on the old expiry (review I-1). What else a close sets (lateTo, the verdict's stamps) stays at its site. Allocates
-- nothing.
local function closeRecord(k)
    I.Reset(AP, k)
end
-- The class's talent spells (def.talents) that a tracked aura lists as a `copy` (not its own ID), set at the build: an
-- aura that copies its talent's ID (the Cooldown Manager links both) must not read the talent's own passive aura, which
-- has no expiry, as the buff (the walk below). An aura whose own ID is the talent's (a form, an until-used buff) reads
-- as before.
local TALENT_COPY = {}

I.OnBuild(function(def)
    local U = I.auras
    for id in pairs(TALENT_COPY) do
        TALENT_COPY[id] = nil
    end
    local talent = {}
    for k = 1, #(def.talents or talent) do
        talent[def.talents[k].spell] = true
    end
    for j = 1, U.nAura do
        local ids, own = def.auraIds[j], rawget(def.auras[j], "id")
        for i = 1, #ids do
            if ids[i] ~= own and talent[ids[i]] then
                TALENT_COPY[ids[i]] = true
            end
        end
    end
    for u = 1, U.n do
        WALK[u] = "aura walk " .. tostring(def.units[u])
        local f, s, ud = {}, {}, {}
        for j = 1, U.nAura do
            f[j], s[j], ud[j] = 0, false, 0
        end
        found[u], seen[u], upD[u] = f, s, ud
    end
    OVL_N = 0
    for j = 1, U.nAura do
        local id = rawget(def.auras[j], "overlay")
        if type(id) == "number" then
            OVL_N = OVL_N + 1
            OVL_J[OVL_N], OVL_ID[OVL_N] = j, id
        end
    end
    playerPlain, targetPlain = true, true
    I.playerWalkPlain = true
    for j = 1, U.nAura do
        KEY[j] = tostring(def.auras[j].key)
        FAM[j] = type(def.auras[j].family) == "string" and def.auras[j].family
        AGAIN[j] = rawget(def.auras[j], "reapplies") == true
        local d = rawget(def.auras[j], "duration")
        DUR[j], floor[j] = type(d) == "number" and d or -1, 0
        I.Reset(B, j)
        I.Reset(B, I.AURA_UNIT + j)
    end
    floorSet, anyLong, anyLast = false, false, false
    holdN.waits, holdN.fires = 0, 0
    exiting = false -- a walk after a build finds every record cleared: no correction to count
    pending = true -- a build cleared every record: walk the player at the next out-of-combat poll 10 (gear-aware spec §2)
end)

-- The applied time a Read staged at t gives record (u, j) once folded: an up record keeps its own (Families/Auras.lua).
local function foldApplied(u, j, t)
    local U = I.auras
    if U.exp0[u][j] > 0 then
        return U.applied[u][j]
    end
    return t
end
-- And its serial: an up record keeps its own; a down one's comes at the fold (-1 until then: I.AuraClaimFolded names it).
local function foldSer(u, j)
    local U = I.auras
    return U.exp0[u][j] > 0 and U.ser[u][j] or -1
end

-- (L451 D) A client fact folded at drain serial d showed record k's aura up or gone: stamped only in a strike window.
local function flip(k, up, d)
    if verdictAt[k] == 0 then
        return
    elseif not up then
        goneD[k] = d
    elseif backD[k] <= goneD[k] then
        backD[k] = d
    end
end

-- One unit's walk at t; returns whether it completed. Allocates nothing (the client allocates its aura tables).
local function walk(api, u, unit, t)
    local U = I.auras
    serial = serial + 1
    local d = foldD or drains + 1
    local complete = true
    local count = exiting and u <= 2 and not I.inCombat
    for f = 1, #FILTERS do
        local filter = FILTERS[f]
        for i = 1, SCAN do
            local ok, raw = pcall(api.C_UnitAuras.GetAuraDataByIndex, unit, i, filter) -- secret: tested next
            if not ok then
                Note(WALK[u], "error")
                complete = false
                break
            elseif api.issecretvalue(raw) then
                Note(WALK[u], "secret")
                complete = false
                break
            end
            local data = Plain(api, raw)
            if not data then
                break
            end
            local id = Plain(api, data.spellId)
            if id == nil then
                complete = false
                Note(WALK[u], "secret")
                break
            end
            local j = U.bySpell[id]
            if j and u == 1 and TALENT_COPY[id] and Plain(api, data.expirationTime) == 0 then
                j = nil -- the talent's passive aura (no expiry), not the buff that copies its ID
            end
            if j then
                local exp, apps = Plain(api, data.expirationTime), Plain(api, data.applications)
                if type(exp) ~= "number" then
                    complete = false
                    Note(WALK[u], "secret")
                    break
                end
                Note(WALK[u], "readable")
                local again = found[u][j] == serial -- a second entry of the same aura in this walk
                found[u][j] = serial
                if I.inCombat then
                    seen[u][j] = true
                end
                local stacks = type(apps) == "number" and apps or 0
                local remaining = exp > 0 and exp - t or -1
                if remaining > 0 or exp == 0 then
                    if count and exitFix[(u - 1) * I.AURA_UNIT + j] == 0 and U.exp0[u][j] <= t then
                        exitFix[(u - 1) * I.AURA_UNIT + j] = 1
                    end
                    local k = (u - 1) * I.AURA_UNIT + j
                    if u <= 2 then
                        flip(k, true, d)
                    end
                    if u <= 2 and not I.inCombat then -- rule 2.5.1: its source says whose it is (out of combat only)
                        local src = Plain(api, data.sourceUnit)
                        if src == "player" or src == "pet" then
                            ours[k], oursAp[k], W[k], claimT[k] = BY_WALK, foldApplied(u, j, t), W0, t
                            oursSer[k] = foldSer(u, j)
                        elseif not (again and ours[k] == BY_WALK) then -- ours and a partner's in one walk: ours
                            ours[k] = 0
                        end
                    end
                    Direct(Obs.Read, t, k, remaining, ReadOf.Aura + stacks * I.AURA_STACK)
                    upD[u][j] = d
                    if u == 1 then
                        U.sid[j] = id -- its rank, for a `stats` part by spell ID (Families/Player.lua)
                    end
                    U.harm[u][j] = filter == "HARMFUL"
                end
            end
        end
        if not complete then
            break
        end
    end
    if complete then
        Note(WALK[u], "readable") -- a clean walk, even with no tracked aura up
        if U.firstWalk[u] == 0 then
            U.firstWalk[u] = t -- an aura up in this walk was gained before it (Families/Auras.lua's ICD)
        end
        local e = U.exp0[u]
        for j = 1, U.nAura do
            -- a form or stealth aura is left to its reads (Sources/Forms.lua), a weapon enchant to Sources/Enchants.lua
            if
                found[u][j] ~= serial
                and (not I.inCombat or seen[u][j])
                and not (u == 1 and (I.formAura[j] or I.enchantAura[j]))
            then
                if u <= 2 then
                    flip((u - 1) * I.AURA_UNIT + j, false, d) -- (L451) gone, the record down or up
                end
                if e[j] > 0 or upD[u][j] == d then
                    upD[u][j] = 0
                    if count and exitFix[(u - 1) * I.AURA_UNIT + j] == 0 and e[j] > t then -- lapsed by time: no change
                        exitFix[(u - 1) * I.AURA_UNIT + j] = 1
                    end
                    Direct(Obs.Read, t, (u - 1) * I.AURA_UNIT + j, 0, ReadOf.Aura)
                end
            end
        end
    end
    if u == 1 then
        playerPlain = complete
        I.playerWalkPlain = complete -- Families/Auras.lua's stack band waits while it is
    elseif u == 2 then
        targetPlain = complete
    end
    return complete
end
I.WalkAuras = walk

S.On("UNIT_AURA", nil, function(api, t, unit)
    local u = unit and I.built and I.auras.index[unit]
    if u then
        if u ~= 1 and Plain(api, api.UnitExists(unit)) ~= true then
            return
        end
        walk(api, u, unit, t)
    end
end)

S.On("PLAYER_REGEN_ENABLED", nil, function(api, t)
    if not I.built then
        return
    end
    local U = I.auras
    for u = 1, U.n do
        for j = 1, U.nAura do
            seen[u][j] = false
        end
    end
    pending, exiting = true, true
end)

-- Poll 10 (after the form read, 9, so a walk's form-aura skip sees this frame's form): once combat has ended, walk the
-- player and an existing target again; retried each poll until the player walk completes.
S.Poll(10, function(api, t)
    drains = drains + 1 -- (L451) the first of this file's polls: one per drain
    if not pending or I.inCombat or not I.built then
        return
    end
    foldD = drains -- these walks fold in this drain
    pending = not walk(api, 1, "player", t)
    if I.auras.n >= 2 and Plain(api, api.UnitExists("target")) == true then
        walk(api, 2, "target", t)
    end
    foldD = nil
    exiting = exiting and pending
end)

-- Poll 11: the overlay reads, while the player walk is secret or stopped. An overlay-read proc (no expiry) is still taken
-- down by its overlay going off after the walk turns plain, since an in-combat walk miss is no down. Allocates nothing.
S.Poll(11, function(api, t)
    if OVL_N == 0 or not I.built then
        return
    end
    local e = I.auras.exp0[1]
    for k = 1, OVL_N do
        local j = OVL_J[k]
        local ok, raw = pcall(api.C_SpellActivationOverlay.IsSpellOverlayed, OVL_ID[k]) -- secret: Plain next (plain [W PR11])
        local on = nil
        if ok then
            on = Plain(api, raw)
        end
        if not playerPlain and (on == true or on == false) then
            flip(j, on, drains) -- (L451) the glow's fact, the record down or up
        end
        if on == true and not playerPlain and e[j] <= t then
            Direct(Obs.Read, t, j, -1, ReadOf.Aura)
        elseif on == false and e[j] > t and (not playerPlain or e[j] == HUGE) then
            -- shortcut: a glow not yet lit in the frame of the cast that procs it drops the proc; upgrade by skipping reads within I.SAME_FRAME of our cast
            Direct(Obs.Read, t, j, 0, ReadOf.Aura)
        end
    end
end)

--- The Read a CDM UP or walk claimed at t folded up on key k with applied time ap (Families/Auras.lua): foldApplied's
--- guess at the stage misses a close folded first in the same drain (the open is then a new application at t), so ours
--- names the application the fold wrote. Our cast's write since then (BY_CAST) stands, except under an open (`b` its
--- remaining, nil for any other Read): the fold writes an open only on a record down (F3 drops it otherwise), so a
--- cast's write since the stage was closed first in this drain (an avoid's undo, L2005) and the open takes its whole
--- claim back: ours, W and the LONG memory, so its DOWN closes it (rule 1) and its silence clamps it. A light pending
--- a strike judgement (§2.5) whose undone cast came since the verdict is settled here as verdict() would have: no
--- strike, no take-back (review M2's exemption, which reads the claim this replaces). Allocates nothing.
function I.AuraClaimFolded(k, t, ap, b)
    if claimT[k] == t and (b or ours[k] ~= BY_CAST) then
        if b and ours[k] == BY_CAST and strikePend[k] > 0 and oursAp[k] >= verdictAt[k] then
            strikePend[k], verdictAt[k], refPend[k] = 0, 0, 0
        end
        if seedAp[k] == oursAp[k] and seedAp[k] ~= 0 then
            seedAp[k] = ap
        end
        local u = k > I.AURA_UNIT and 2 or 1
        oursAp[k], oursSer[k] = ap, I.auras.ser[u][k - (u - 1) * I.AURA_UNIT]
        if b then
            ours[k], W[k] = BY_CDM, W0
            if b == LONG or b < 0 then
                longE[k], anyLong = b < 0 and HUGE or t + b, true -- as apply() set it at the stage
            end
        end
    end
end

--- Our cast wrote record (u, j) (Families/Now.lua's aura()): this application is ours (rule 2.5.1); `travel` (seconds,
--- 0 or nil none) widens its verdict window (cdm-verdict §2.3). With W0 == TOL (L1770) max(W0, travel + TOL) is
--- travel + TOL for any travel: every travel widens W past W0, never narrows it, so a verdict comes later and never
--- closes a landed cast early (conservative; fix round 1 M5). `rank` (L2234, owner 2026-12-12): the cast was a rank
--- variant's own spell ID, which the item may not follow: no verdict judges this application. Allocates nothing.
function I.AuraOurs(u, j, travel, rank)
    if u <= 2 then
        local k = (u - 1) * I.AURA_UNIT + j
        local w = (travel or 0) + TOL
        ours[k], oursAp[k], W[k] = BY_CAST, I.auras.applied[u][j], w > W0 and w or W0
        oursSer[k], oursRank[k] = I.auras.ser[u][j], rank and 1 or 0
        local P = I.presence
        local F = P and P.fact
        if u == 2 and not rank and F and F.pdark and F.pdark[k] and P.Leaf and P.Leaf() ~= nil and not I.verdictOff then
            dueAt[k] = due(k, oursAp[k], F) -- (Pr-3) a watch begun since applied counts from its start
            if dueAt[k] < nextDue then
                nextDue = dueAt[k]
            end
        else
            dueAt[k] = 0 -- (R12 m4) a new application: an older one's later deadline would block the verdict's arm
        end
    end
end

-- The OnUpdate lane (item 2): at the earliest deadline, the target records still our cast's with no light since force
-- one cycle on the target token (only target records are armed, L1827 Q10). Allocates nothing.
local function wake(now)
    if now < nextDue or not I.built then
        return
    end
    local U, nxt, fire = I.auras, HUGE, false
    if U.n >= 2 then
        for j = 1, U.nAura do
            local k = I.AURA_UNIT + j
            local d = dueAt[k]
            if d > 0 and now >= d then
                dueAt[k] = 0
                if
                    ours[k] == BY_CAST
                    and oursSer[k] == U.ser[2][j]
                    and upAt[k] < oursAp[k]
                    and U.exp0[2][j] > now
                    and I.inCombat
                    and judgeable(j, 2)
                then
                    fire = true
                end
            elseif d > 0 and d < nxt then
                nxt = d
            end
        end
    end
    nextDue = nxt
    if fire then
        local token = U.token[2]
        I.Events.Deliver("UNIT_AURA", token, I.Events.AURA_INFO[token])
    end
end
S.OnStart(function()
    I.Log.OnTick(wake) -- CombatLog.lua loads after the Sources: its lane exists from Start
end)

-- The LONG write's remaining for (j, u): -1 (math.huge) only for a player aura with no numeric duration (as before).
local function long(j, u)
    if u == 1 and DUR[j] < 0 then
        return -1 -- closed by rule 1's NONE: a CDM UP made it ours
    end
    return LONG
end

-- Rule 4's remaining for an UP of (j, u) at t (decision 112): never math.huge on the target or with a duration.
local function hold(j, u, k, t)
    if DUR[j] >= 0 then
        local F = I.presence.fact
        local ft = F and F.t[k] or 0
        local ap = I.auras.applied[u][j]
        local r = (ft > ap and ft or ap) + DUR[j] - t
        if r > HOLD then
            return r
        end
    end
    return long(j, u)
end

-- Rule 1 (decision 111 as amended): a reduced DOWN closes the record only if our evidence opened this application;
-- after our cast, only once the fact read UP REFRESH_LAG past it (D14).
local function closes(k, u, j)
    local c = ours[k]
    if c == 0 or oursSer[k] ~= I.auras.ser[u][j] then
        return false
    end
    return c ~= BY_CAST or upAt[k] >= oursAp[k] + REFRESH_LAG
end

-- Whether a reduced fact may act on record (u, j) now: a plain walk wins out of combat (I7); forms and enchants are
-- skipped on the player (M5); nothing on the target while a swap waits to fold (review m3). apply's and the verdict's
-- guards (cdm-verdict §2.3). Allocates nothing.
judgeable = function(j, u)
    local U = I.auras
    if u > U.n or j > U.nAura then -- (4a review m5) an in-combat rebuild may shrink the set under the router's map
        return false
    elseif not I.inCombat and ((u == 1 and playerPlain) or (u == 2 and targetPlain)) then
        return false -- the walk answers
    elseif u == 1 and (I.formAura[j] or I.enchantAura[j]) then
        return false -- Sources/Forms.lua's and Sources/Enchants.lua's records
    end
    -- (review m3) a target change's TargetSwap folds after this drain's polls: until then the record is the old mob's,
    -- so nothing is applied on the target; the next poll answers. A serial, not the slot: a revive keeps its slot
    return u ~= 2 or I.targetSwapN == I.curSwapN
end

-- Rules 2.5.1-7 for one reduced fact (UP or DOWN) of aura j on unit u: a plain walk wins out of combat (I7); forms and
-- enchants are skipped on the player (M5); an UP stages only while the record is down: at once with no model record,
-- after HOLD lit past the model's expiry otherwise (rules 3-4, L310); a DOWN
-- closes only by rule 1. An edge is a fact; a poll answer is one only when it stages (spec §4.3). Returns whether
-- it staged. Allocates nothing.
local function apply(j, u, up, t, edge)
    local U = I.auras
    if u > U.n or j > U.nAura then -- (4a review m5) an in-combat rebuild may shrink the set under the router's map
        return false
    end
    local k = (u - 1) * I.AURA_UNIT + j
    if up then
        upAt[k] = t
        if u == 2 and I.VerdictLit then -- any record of our cast lit: it landed, no verdict refunds it (L1029)
            I.VerdictLit(j)
        end
    end
    if not judgeable(j, u) then
        return false
    end
    if up and verdictAt[k] > 0 and strikePend[k] == 0 then -- a light after a verdict (cdm-verdict §2.5)
        if t - verdictAt[k] <= STRIKE_WIN then
            strikePend[k] = t -- judged at the next poll, once this drain's fold wrote any recast of ours (review M2)
            -- (L451) the aura's own: declared, or a flip folded before this drain (a light's drain fact never counts)
            spare[k] = (AGAIN[j] or goneD[k] > 0 and backD[k] > goneD[k] and backD[k] < drains) and 1 or 0
        else
            verdictAt[k] = 0
        end
    end
    local e = U.exp0[u][j]
    local stage, rem, kind = false, 0, ReadOf.Aura
    local deb, seed = false, false -- the debounce decided; a SEED opens (unknown age)
    if up and e > t then
        if e ~= HUGE then
            lastE[k], lastSt[k], anyLast = e, U.stacks[u][j], true -- the model's expiry stands: the debounce counts from it
        end
    elseif up then
        kind = ReadOf.AuraOpen -- our cast's write folded first in this drain wins (F3)
        if lastE[k] > 0 then -- lit through the model's expiry: overridden only once lit HOLD past it
            local F = I.presence.fact
            local ft = F and F.t[k] or 0
            stage, rem, deb = t - (ft > lastE[k] and ft or lastE[k]) >= HOLD, long(j, u), true
        else
            local F = I.presence.fact
            stage, rem, seed = true, hold(j, u, k, t), not (F and F.edge and (F.edge[k] or 0) > 0)
        end
    else
        stage = e > t and closes(k, u, j)
    end
    if not stage then
        if edge then
            facts[k] = facts[k] + 1
        end
        if deb then
            holdN.waits = holdN.waits + 1
        end
        return false
    elseif staged[k] == t then
        return false -- staged already in this drain (an edge, then the poll): the fold has not taken it yet
    end
    facts[k], staged[k] = facts[k] + 1, t
    I.Fact() -- the edge opens or closes the record (lane R14, Pr-5); an edge the belief already holds bumps nothing
    if not up then
        -- rule 1's close (§2.6)
        lateTo[k] = t + STRIKE_WIN
        closeRecord(k)
    end
    if (e > t) ~= up then
        disagree[k] = disagree[k] + 1
    end
    local stacks = 0
    if up then -- an UP stages only on a record still down
        ours[k], oursAp[k], W[k], claimT[k] = BY_CDM, foldApplied(u, j, t), W0, t -- a CDM UP opened it
        oursSer[k] = foldSer(u, j)
        stacks = lastSt[k] -- re-established: the model's last stacks (else 0)
        if seed then
            seedAp[k] = oursAp[k]
        end
        if deb then
            holdN.fires = holdN.fires + 1
        end
    end
    Direct(Obs.Read, t, k, rem, kind + stacks * I.AURA_STACK)
    if up and (rem == LONG or rem < 0) then
        longE[k], anyLong = rem < 0 and HUGE or t + rem, true -- the fold's expiry (Families/Auras.lua: o.t + o.b)
    end
    return true
end

-- One clamp of a LONG record whose CDM stopped answering UP: HOLD from t, once (the record's expiry no longer the
-- LONG write's, by a cast, a walk or a close, needs none). Rule 4's debounce then counts from the clamped expiry, not
-- the LONG one an hour away (fix round 1 I2: a flap left a lit record down). Allocates nothing.
local function clamp(j, u, t)
    local k = (u - 1) * I.AURA_UNIT + j
    local e = I.auras.exp0[u][j]
    if longE[k] == e and e > t + HOLD and staged[k] ~= t then
        staged[k] = t
        Direct(Obs.Read, t, k, HOLD, ReadOf.AuraHeld + I.auras.stacks[u][j] * I.AURA_STACK)
        if lastE[k] > 0 then
            lastE[k], anyLast = t + HOLD, true
        end
    end
    longE[k] = 0
end
-- The edge for an UP of aura j on unit u at t (te: the edge's t, L346-L348): a cast-opened application whose start lies
-- within EDGE_WIN of the edge is matched once (anAp): edge minus cast counted, the cycle opened (its modelled duration:
-- the record's own, no pack call). Diagnostics only. Allocates nothing.
local function edgeMatch(j, u, k, te, t)
    local U = I.auras
    local e, ap = U.exp0[u][j], U.applied[u][j]
    if e <= t or e == HUGE or longE[k] == e or ap == anAp[k] then
        return
    -- ap == te: a cast stamped at the edge's own sweep (or an applied the CDM open set): no lag to measure
    elseif ours[k] ~= BY_CAST or oursSer[k] ~= U.ser[u][j] or ap == te or ap - te > EDGE_WIN or te - ap > EDGE_WIN then
        return
    end
    local dur = e - ap
    anAp[k], emcN[k], emcSum[k], emcLast[k] = ap, emcN[k] + 1, emcSum[k] + te - ap, te - ap
    cyT[k], cyD[k], cyAp[k], cyE[k] = te, dur, ap, e
end

-- The open cycle of key k closes at its thing's first dark after the edge (the leaf's darkT through fact.dark): the
-- observed duration against the modelled one, when it is still the matched application (unchanged, or ended by the
-- model first, or re-established long); a reading that is no UP without a dark drops it. Allocates nothing.
local function cycle(j, u, k, a, F)
    local dk = F.dark[k] or 0
    if dk > cyT[k] then
        local U = I.auras
        local e, ap = U.exp0[u][j], U.applied[u][j]
        if e <= dk or longE[k] == e or ap == cyAp[k] and e - cyE[k] < 1e-6 and cyE[k] - e < 1e-6 then
            local obs = dk - cyT[k]
            cyN[k], cySum[k], cyObs[k], cyMod[k] = cyN[k] + 1, cySum[k] + obs - cyD[k], obs, cyD[k]
        end
        cyT[k] = 0
    elseif a ~= I.UP then
        cyT[k] = 0
    end
end

-- The verdict for (j, u) at poll t (cdm-verdict §2.3), `a` its reduced answer: a record up that our evidence opened,
-- not UP, its proven item dark (fact.pdark), W past the latest of the write, the last UP and the start of the watched
-- dark (fact.pdarkT: continuously dark for W, Fable 5.2 review M2): closed once (a missed cast of ours is refunded
-- when the close folds, I.AuraVerdictClosed). Allocates nothing.
local function verdict(j, u, k, a, t, F)
    if strikePend[k] > 0 and t > strikePend[k] then -- the light a drain ago: wrong unless our cast came since (§2.5)
        -- >=: a cast stamped at the verdict's own time (its event in the frame of the closing poll, staged after
        -- that drain) is a new cast too; the judged application is at least W older than verdictAt, never equal
        if not (ours[k] == BY_CAST and oursAp[k] >= verdictAt[k]) then
            if strikePend[k] - verdictAt[k] > LATE then
                if spare[k] == 0 then -- (L451) the aura's own light strikes nothing; the take-back below stands
                    strikeN[k] = strikeN[k] + 1
                    local P = I.presence
                    if P.Strike then
                        P.Strike(j, u)
                    end
                end
            else
                lateN[k] = lateN[k] + 1 -- (L1781 M-b) a late light: the close undone, no strike
            end
            -- it landed: the refund our verdict gave comes back out (L1029, the dangerous side: above the truth)
            if refPend[k] > 0 and I.VerdictTakeBack and I.VerdictTakeBack(j, t) then
                backN[k] = backN[k] + 1
            end
        end
        strikePend[k], verdictAt[k], refPend[k] = 0, 0, 0
    elseif strikePend[k] == 0 and verdictAt[k] > 0 and t - verdictAt[k] > STRIKE_WIN then
        verdictAt[k], refPend[k] = 0, 0
    end
    if not F.pdark[k] then
        return
    end
    darkN[k] = 1
    if I.verdictOff or a == I.UP or not judgeable(j, u) or (ours[k] == BY_CAST and oursRank[k] == 1) then
        return
    end
    local U = I.auras
    local ap = U.applied[u][j]
    if U.exp0[u][j] <= t or ours[k] == 0 or oursSer[k] ~= U.ser[u][j] or staged[k] == t then
        return
    end
    local d = due(k, ap, F)
    if t >= d then
        staged[k] = t
        Direct(Obs.Read, t, k, ap, ReadOf.AuraVerdict) -- names the application judged; counted when it folds
    elseif k > I.AURA_UNIT and d > dueAt[k] and ours[k] == BY_CAST and upAt[k] < oursAp[k] then
        -- (Pr-3, lane R12) a watch that began after the wake's arm (a viewer shown again, a re-point; 0: fired, or
        -- no proven dark at the write): the wake moves to this deadline. Only a later one, and only from a verdict
        -- declined for time, so a wake never repeats; the target only (L1827 Q10)
        dueAt[k] = d
        if d < nextDue then
            nextDue = d
        end
    end
end

--- The fold closed record k by the verdict staged at t (Families/Auras.lua: the record was still the application the
--- verdict judged: applied time ap, serial ser). Counted here, not at the stage: a close the fold drops (our recast folded first in the same
--- drain, Fable 5.2 review M1) is no verdict, opens no strike window and counts nothing. Like any close it drops the
--- debounce's memory, so a late light re-opens at once (rule 4) instead of waiting on the old expiry. The provider
--- counts it against the items dark for the thing (review M3: silent verdicts suspend a proof). A target record our
--- cast wrote (`ap` the application judged) is the cast's miss unless it landed since the cast (I.LandedSince, read
--- by Families/Now.lua I.VerdictRefund): its cost share comes back (L1029). One that landed and was then removed
--- gives no refund. Allocates nothing.
function I.AuraVerdictClosed(k, t, ap, ser)
    verdictAt[k], verdictN[k], refPend[k], lateTo[k] = t, verdictN[k] + 1, 0, t + STRIKE_WIN
    goneD[k], backD[k] = 0, 0 -- (L451) a flip counts only from here
    I.Fact() -- the verdict (lane R14, Pr-5)
    closeRecord(k)
    if k > I.AURA_UNIT and ours[k] == BY_CAST and oursSer[k] == ser and I.VerdictRefund then
        if I.VerdictRefund(k - I.AURA_UNIT, ser, t) then
            refundN[k], refPend[k] = refundN[k] + 1, 1
        end
    end
    local P = I.presence
    if P and P.Silent then
        local u = k > I.AURA_UNIT and 2 or 1
        P.Silent(k - (u - 1) * I.AURA_UNIT, u)
    end
end

--- (refactor Pr-4, lane R13) Whether record k's Cooldown Manager item says our cast at `since` landed: the one
--- "landed since the cast" (it was spelled four ways: the avoid undo's L1810 F4b and its close, the verdict's refund
--- and its memory, L1029). The item turned UP (from dark or UNKNOWN) at or after the cast: a light already on at the
--- cast (a refresh into a lit item, the old application's lag) proves nothing; one that came after it proves the
--- landing whatever the item shows later (the router's fact.t moves only on a change to UP); counted from the cast,
--- not the modelled landing (a light can come before a projectile's worst-case travel). Allocates nothing.
function I.LandedSince(k, since)
    local F = I.presence and I.presence.fact
    return F ~= nil and (F.t[k] or 0) >= since
end

--- Our cast's avoid undo closed target record j (Families/Now.lua) at t; castT the undone cast's time, preE the
--- record's expiry before it (0 none). Like any close it drops the debounce's memory, so an item lit since the cast
--- re-opens it at the next poll instead of HOLD past the undone cast's expiry; an item lit since before the cast is the
--- earlier application's (the viewer's lag, review I1): it is judged against preE (now when none), as before the cast.
--- Allocates nothing.
function I.AuraUndone(j, castT, preE, t)
    local k = I.AURA_UNIT + j
    local F = I.presence and I.presence.fact
    if F and F.state[k] == I.UP and not I.LandedSince(k, castT) then
        lastE[k], anyLast = preE > 0 and preE or t, true -- kept: judged against the earlier application
    else
        closeRecord(k)
    end
end

--- A Cooldown Manager open of j on unit u staged at t inside its late window (lateTo) while another member of j's family
--- is up: the light is that member's (our cast of it folded first in this drain, before the open), so the fold drops
--- the open and no strike is judged for j. Called by the fold for an open only. Allocates nothing.
function I.AuraLateMember(u, j, t)
    local k = (u - 1) * I.AURA_UNIT + j
    local f = lateTo[k] >= t and FAM[j]
    if not f then
        return false
    end
    local e = I.auras.exp0[u]
    for i = 1, I.auras.nAura do
        if i ~= j and FAM[i] == f and e[i] > t then
            strikePend[k], verdictAt[k] = 0, 0
            return true
        end
    end
    return false
end

local function onEdge(j, u, up, t)
    if apply(j, u, up, t, true) then
        -- the aura event the client would have fired (the unit's full update): Hekili's handler forces a cycle
        local token = I.auras.token[u]
        I.Events.Deliver("UNIT_AURA", token, I.Events.AURA_INFO[token])
    end
end
--- Called by whoever activates a presence provider: its edges come here.
function I.OnPresence(P)
    P.onEdge = onEdge
end

-- Poll 15: the provider's sweep first (cdm-default §3.2: its edges come to onEdge), then every pair it answers, each
-- poll, and the player's floor (decision 114). Allocates nothing.
S.Poll(15, function(_, t)
    local P = I.presence
    if not P or not I.built then
        return
    end
    P.Sweep(t)
    local U = I.auras
    local F = P.fact
    -- the router's facts carry pdark (cdm-verdict §2.3); Default has none; (review M1) no leaf, no verdict
    local vF = F and F.pdark and P.Leaf and P.Leaf() ~= nil and F
    if P.covered == 0 then
        -- a dark item is never live: with no live slot the verdict still runs (cdm-verdict §2.2)
        for u = 1, vF and (U.n < 2 and U.n or 2) or 0 do
            for j = 1, U.nAura do
                verdict(j, u, (u - 1) * I.AURA_UNIT + j, I.UNDECIDED, t, vF)
            end
        end
        if floorSet then
            for j = 1, U.nAura do
                floor[j] = 0
            end
            floorSet = false
        end
        if anyLong or anyLast then -- no live slot (the leaf off, every viewer hidden, nothing lit): no answer at all
            for u = 1, (U.n < 2 and U.n or 2) do
                for j = 1, U.nAura do
                    local k = (u - 1) * I.AURA_UNIT + j
                    if longE[k] > 0 then
                        clamp(j, u, t)
                    end
                    closeRecord(k) -- not lit continuously: a record still up sets it again (longE: 0 by the clamp)
                end
            end
            anyLong, anyLast = false, false
        end
        return
    end
    for u = 1, (U.n < 2 and U.n or 2) do
        for j = 1, U.nAura do
            local a = P.Presence(j, u)
            if u == 1 then
                floor[j] = a == I.UP and 1 or 0
                floorSet = floorSet or a == I.UP
            end
            if a ~= I.UNDECIDED then
                apply(j, u, a == I.UP, t, false)
            end
            local k = (u - 1) * I.AURA_UNIT + j
            if vF then
                verdict(j, u, k, a, t, vF)
            end
            if F and F.edge then
                local te = F.edge[k] or 0
                if a == I.UP and te > 0 then
                    edgeMatch(j, u, k, te, t)
                end
                if cyT[k] > 0 then
                    cycle(j, u, k, a, F)
                end
            end
            if a ~= I.UP and longE[k] > 0 then
                clamp(j, u, t)
            end
            if a ~= I.UP and lastE[k] > 0 and U.exp0[u][j] <= t then
                -- dark past the model's expiry (a NONE counts only for a record up: UNKNOWN here): no debounce, a
                -- later light is a new application (longE: 0 by the clamp above)
                closeRecord(k)
            end
        end
    end
end)

-- A target change, before Sources/Target.lua's swap logs its TargetSwap (Hekili.toc order): mob A's LONG record is
-- clamped while it is still the target's (it folds before the swap's save, so mob A is not remembered up for an hour),
-- and the debounce starts over. Allocates nothing.
S.On("PLAYER_TARGET_CHANGED", nil, function(_, t)
    if not I.built or I.auras.n < 2 then
        return
    end
    for j = 1, I.auras.nAura do
        local k = I.AURA_UNIT + j
        if longE[k] > 0 and I.targetSwapN == I.curSwapN then -- a second change in one drain: the first one clamped
            clamp(j, 2, t)
        end
        closeRecord(k)
        -- (review S1) a light on the next mob says nothing of mob A's verdict
        I.Reset(TG, k)
    end
end)

S.On("PLAYER_REGEN_DISABLED", nil, function()
    for k in pairs(facts) do
        closeRecord(k) -- out of combat the walk answered
        I.Reset(P, k)
    end
    holdN.waits, holdN.fires = 0, 0
    anyLong, anyLast = false, false
    exiting = false
end)

-- The CDM section (cdm-default §6): per aura and unit with evidence or a fact this fight one line (a tracked aura with
-- none, one `unit=-` line), then one summary line. beliefDisagree: facts that contradicted the belief (decision 90);
-- itemDisagree: the router's transitions of its items to disagreement (§2.3). Debugging only: it allocates.
local FROM = { [0] = "model", "viewer" }
local OURS = { [0] = "no", "cast", "cdm", "walk" }
local NO_BY = {} -- a provider without per-trigger build counts (the Default)
local VIA = { "E", "U", "B", "R" } -- bit 1 Essential, 2 Utility, 4 Buff icon, 8 Buff bar (§2.4)
local function via(n)
    local s, b = "", 1
    for i = 1, #VIA do
        if n % (2 * b) >= b then
            s = s .. VIA[i]
        end
        b = 2 * b
    end
    return s == "" and "-" or s
end
I.OnSnapshot(function(out, now)
    local P, U = I.presence, I.auras
    if not U or not P or P.name == "default" then
        return
    end
    local F, leaf = P.fact, P.Leaf and P.Leaf()
    local nTracked = 0
    for j = 1, U.nAura do
        local tracked = P.tracked and P.tracked[j]
        nTracked = nTracked + (tracked and 1 or 0)
        local lines = #out
        for u = 1, (U.n < 2 and U.n or 2) do
            local k = (u - 1) * I.AURA_UNIT + j
            local st, n = F and F.state[k] or I.UNDECIDED, F and F.n[k] or 0
            local amb = leaf and leaf.Ambiguous(j, u) or 0
            local itemD, lost = P.disagree and P.disagree[k] or 0, P.lost and P.lost[k] or 0
            if facts[k] > 0 or exitFix[k] > 0 or n > 0 or st ~= I.UNDECIDED or amb + itemD + lost > 0 then
                local walk = not I.inCombat and (u == 1 and playerPlain or u == 2 and targetPlain)
                local mine = ours[k] ~= 0 and oursSer[k] == U.ser[u][j] and U.exp0[u][j] > now
                out[#out + 1] = string.format(
                    "presence %s unit=%s fact=%s from=%s n=%d via=%s agree=%s ours=%s facts=%d beliefDisagree=%d"
                        .. " itemDisagree=%d ambiguous=%d lost=%d exitFix=%d",
                    KEY[j],
                    u == 1 and "player" or "target",
                    st == I.UP and "up" or st == I.DOWN and "down" or "unknown",
                    walk and "walk" or FROM[F and F.from[k] or 0] or "model",
                    n,
                    via(leaf and leaf.Via(j, u) or 0),
                    tostring(not F or F.agree[k] ~= false),
                    mine and OURS[ours[k]] or "no",
                    facts[k],
                    disagree[k],
                    itemD,
                    amb,
                    lost,
                    exitFix[k]
                )
            end
        end
        if tracked and #out == lines then
            out[#out + 1] = string.format("presence %s unit=- fact=unknown", KEY[j])
        end
        for u = 1, (U.n < 2 and U.n or 2) do -- the edge (L345-L351): seeds, edges, age, edge minus cast, cycles
            local k = (u - 1) * I.AURA_UNIT + j
            local sN, eN = P.seedN and P.seedN[k] or 0, P.edgeN and P.edgeN[k] or 0
            local unknown = seedAp[k] ~= 0 and seedAp[k] == U.applied[u][j] and U.exp0[u][j] > now
            if sN + eN + emcN[k] + cyN[k] > 0 or unknown then
                out[#out + 1] = string.format(
                    "presence-edge %s unit=%s seeds=%d edges=%d age=%s edgeMinusCast n=%d mean=%.3f"
                        .. " last=%.3f cycles=%d observed=%.2f modeled=%.2f diffMean=%.3f",
                    KEY[j],
                    u == 1 and "player" or "target",
                    sN,
                    eN,
                    unknown and "unknown" or "known",
                    emcN[k],
                    emcN[k] > 0 and emcSum[k] / emcN[k] or 0,
                    emcLast[k],
                    cyN[k],
                    cyObs[k],
                    cyMod[k],
                    cyN[k] > 0 and cySum[k] / cyN[k] or 0
                )
            end
        end
    end
    out[#out + 1] = string.format(
        "presence covered=%d/%d unmapped=%d ambiguous=%d overflow=%d leaf=%s",
        P.covered or 0,
        nTracked,
        leaf and leaf.Unmapped() or 0,
        leaf and leaf.ambiguous or 0,
        leaf and leaf.overflow or 0,
        P.LeafState and P.LeafState() or "on"
    )
    if not leaf then
        return
    end
    out[#out + 1] = string.format("presence-edge debounceWaits=%d debounceFires=%d", holdN.waits, holdN.fires)
    local never = "" -- the verdict (cdm-verdict §3): per thing with a verdict, a strike or a pdark this fight
    for j = 1, U.nAura do
        for u = 1, (U.n < 2 and U.n or 2) do
            local k = (u - 1) * I.AURA_UNIT + j
            if verdictN[k] + strikeN[k] + darkN[k] > 0 then
                out[#out + 1] = string.format(
                    "presence-verdict %s unit=%s W=%.2f verdicts=%d strikes=%d pdark=%s darkSlots=%d refunds=%d"
                        .. " back=%d late=%d",
                    KEY[j],
                    u == 1 and "player" or "target",
                    W[k],
                    verdictN[k],
                    strikeN[k],
                    tostring(F and F.pdark and F.pdark[k] == true),
                    select(7, leaf.Counts(j, u)) or 0,
                    refundN[k],
                    backN[k],
                    lateN[k]
                )
            end
        end
        if leaf.NeverLit and leaf.NeverLit(j) then
            never = never == "" and KEY[j] or never .. "," .. KEY[j]
        end
    end
    out[#out + 1] = string.format("presence-proof mappedNeverLit=%s", never == "" and "-" or never)
    local by = P.buildsBy or NO_BY -- the builds per trigger and the viewer's events in combat (L972)
    out[#out + 1] = string.format(
        "presence-proof repoints=%d struck=%d suspended=%d builds=%d loaded=%d hotfixed=%d override=%d belief=%d"
            .. " other=%d evInCombat=%d carried=%d dropped=%d restored=%d unlaid=%d reads=%d",
        leaf.repoints or 0,
        leaf.struck or 0,
        leaf.suspended or 0,
        leaf.builds or 0,
        by[1] or 0,
        by[2] or 0,
        by[3] or 0,
        by[4] or 0,
        by[5] or 0,
        P.evInCombat or 0,
        leaf.carried or 0,
        leaf.dropped or 0,
        leaf.restored or 0,
        leaf.unlaid or 0,
        leaf.reads or 0
    )
    if leaf.SnapshotSlots then -- the raw bars (L1075): per slot, then per mapped aura on the layout or not
        leaf.SnapshotSlots(out, now, KEY)
        for j = 1, U.nAura do
            if leaf.Mappable(j) then
                local never, single = leaf.NeverLit(j) -- no single mapping: "-", the proof never covers it
                out[#out + 1] = string.format(
                    "presence-layout %s on=%s neverLit=%s",
                    KEY[j],
                    leaf.OnLayout(j),
                    not single and "-" or never and "yes" or "no"
                )
            end
        end
    end
end)
