-- tests/Game/harness/drive.lua (harness design §3.1): boots VirtualState on fake_api and the fake spec as
-- pairing_replay_spec does, fires an observed stream through `ctl`, ticks and folds every TICK seconds, and captures
-- what the addon concluded: each `Swing` c = 1 / c = 3 staged (through an S.Stage wrapper, tagged with the stream event
-- being fired), the combat-log rows (a COMBAT_LOG_EVENT_UNFILTERED sink), the believed rage at each 10 s window, each
-- tracked power type's believed value at every tick, each GCD as GcdInfo first answered it, and per stream index the
-- crits staged and the white wounds Rows.lua would score on timing alone (its stale-form test mirrored here, not its
-- path captured: a wound it skipped for another reason still counts). The run loop allocates
-- nothing: the stream and every capture array are built before it.
local load = require("Game.State.helpers.load")
local fake = require("Game.State.helpers.fake_api")
local fs = require("Game.State.helpers.fake_spec")
local COSTS = require("Game.harness.observer").COSTS
local ab = require("Game.harness.ab")

local M = {}

M.TICK = 0.1 -- seconds between OnUpdate + drain (in game every frame; poll 2 at 0.2 s in combat)
M.WINDOW = 10 -- seconds per rage window (harness design §3.3)
M.STEP = 9 -- one main-hand step: the overshoot bar
local CAP = 65536 -- stream events: a raid-40 meter arm fight of 300 s is about 44k (providers spec §4.2)

local USABLE, SHORT, UNUSABLE = { true, false }, { false, true }, { false, false }
local PLAIN_READY = { isActive = false, isOnGCD = false, startTime = 0, duration = 0 } -- a secret-free client's
local SECRET = fake.SECRET
local SECRET_TOTEM = { name = SECRET, start = SECRET, duration = SECRET, icon = SECRET, spell = SECRET } -- in combat

--- A booted VirtualState: { api, ctl, ns, VS, I, L, captures }. `o.rage` { main, off } per landed swing [9, 5],
--- `o.max` the rage cap [1e6]; `o.damage` the UnitDamage cache's first values (default zeros: read at the pull);
--- `o.oracle == false` unregisters Rows' oracle hooks (the no-oracle run). `o.boot(c)`: the content builds the
--- definition and starts VirtualState itself (`c.ns`, `c.api`, `c.ctl`; default: the fake spec's, as today).
--- `o.track` { powerType... }: the types whose believed est and lo are captured at every tick (`c.trk[pt]`).
function M.boot(o)
    o = o or {}
    local api, ctl = fake.new()
    ctl.now = 0.1
    local c = { api = api, ctl = ctl, saved = {}, cur = 0 }
    for k, v in pairs({ CreateFrame = api.CreateFrame, issecretvalue = api.issecretvalue, GetTime = api.GetTime }) do
        c.saved[k] = rawget(_G, k) or false
        _G[k] = v
    end
    ctl.powerMax[fs.RAGE] = o.max or 1e6
    if o.damage then
        for i = 1, 4 do
            ctl.damage[i] = o.damage[i]
        end
    end
    local ns = load.module()
    c.ns, c.VS, c.I = ns, ns.VirtualState, ns.VirtualStateInternal
    c.L = c.I.Log
    if o.boot then
        o.boot(c)
    else
        local def = fs.def(fs.new((o.rage or { 9, 5 })[1]))
        def.resources[1].swingOff = (o.rage or { 9, 5 })[2]
        def.resources[1].max = o.max or 1e6
        def.providers = ab.providers()
        c.I.Build(def, 0.1)
        c.VS.Start(api)
    end
    -- captures, by stream index: the hand credited and the swing time it was credited at (0: none)
    c.crHand, c.crAt, c.crTok, c.verdict, c.recIdx, c.onus = {}, {}, {}, {}, {}, {}
    c.verdictT = {} -- by stream index: the verdict's time (attribution-recovery spec §5.2's re-pin)
    c.vetoHand, c.vetoAt = {}, {} -- by stream index: the swing a veto denied that wound (Rows' L.vetoX / vetoAt; 0 none)
    c.missHand, c.missAt = {}, {} -- the SWING_MISSED rows (hand, swing time): avoids credited to our swings
    c.avIdx, c.avHand, c.avAt = {}, {}, {} -- each provisional avoid taken: its stream index and the swing's hand, time
    c.win, c.winT, c.loOver, c.estOver, c.danger = {}, {}, {}, {}, {}
    for i = 1, CAP do
        c.crHand[i], c.crAt[i], c.crTok[i], c.vetoHand[i], c.vetoAt[i], c.win[i], c.winT[i] = 0, 0, false, 0, 0, 0, 0
        c.missHand[i], c.missAt[i], c.avIdx[i], c.avHand[i], c.avAt[i] = 0, 0, 0, 0, 0
        c.loOver[i], c.estOver[i], c.danger[i] = 0, 0, 0
        c.verdict[i], c.verdictT[i], c.onus[i] = 0, 0, ""
    end
    -- by stream index: the anchor, kind and pass of the ticket a row paid (0 none), and what it staged (1 Crit,
    -- 2 Avoided)
    c.payAt, c.payKind, c.payPass, c.staged = {}, {}, {}, {}
    for i = 1, CAP do
        c.payAt[i], c.payKind[i], c.payPass[i], c.staged[i] = 0, 0, 0, 0
    end
    -- the invariant sweep's: payments and dispatches by stream index, payments whose ticket's GUID is not the row's
    c.payN, c.disp, c.crossGUID = {}, {}, 0
    for i = 1, CAP do
        c.payN[i], c.disp[i] = 0, 0
    end
    c.tickShift = 0 -- the largest schedule shift a TICKS payment made (slots; must stay <= 1)
    local T, U, TICKS = c.I.Tickets, c.I.Units, c.I.Expect.TICKS
    -- attribution-recovery decision 48: ticket -> the stream row that paid it; a finalisation's staging goes to that
    -- row; a replaced row is un-paid (its time of replacement kept)
    c.tIdx, c.finIdx, c.replacedAt = {}, 0, {}
    for i = 1, T.CAP do
        c.tIdx[i] = 0
    end
    for i = 1, CAP do
        c.replacedAt[i] = 0
    end
    -- gap AS's give-back: a cast paid at a swing's own wound for the avoid that swing held (T.Provisional's row, the
    -- payment at that row's time) belongs to the avoid's row
    -- (per swing ticket, preallocated: the drive allocates nothing)
    c.provRow, c.provT = {}, {}
    for i = 1, T.CAP do
        c.provRow[i], c.provT[i] = 0, -1
    end
    local provisional = T.Provisional
    T.Provisional = function(i, lri, act, t)
        c.provRow[i], c.provT[i] = c.cur, c.ctl.now
        return provisional(i, lri, act, t)
    end
    -- its reversed order: a swing credited at a cast's own avoid with the wound the LR refused earlier (that foreign
    -- row's time) belongs to the wound's row; the last T.CAP foreign rows (a ring, preallocated; one per swing ticket)
    c.forRow, c.forT, c.forN, c.late = {}, {}, 0, 0
    for j = 1, T.CAP do
        c.forRow[j], c.forT[j] = 0, -1
    end
    local foreignRow = T.Foreign
    T.Foreign = function(u, sch, t)
        c.forN = c.forN % T.CAP + 1
        c.forRow[c.forN], c.forT[c.forN] = c.cur, t
        return foreignRow(u, sch, t)
    end
    T.onPay = function(i, t, pass)
        local k = c.cur
        if t ~= c.ctl.now then
            for j = 1, T.CAP do
                if c.provT[j] == t and c.provRow[j] > 0 then
                    k = c.provRow[j]
                end
            end
            for j = 0, T.CAP - 1 do -- newest first: an equal-time tie goes to the latest foreign row
                local q = (c.forN - j - 1) % T.CAP + 1
                if c.forT[q] == t and c.forRow[q] > 0 then
                    k = c.forRow[q]
                    break
                end
            end
        end
        c.late = k ~= c.cur and k or 0 -- the credit's Swing staging that follows books to that row too
        c.tIdx[i] = k
        if k > 0 then
            c.payAt[k], c.payKind[k], c.payPass[k], c.payN[k] = T.at[i], T.kind[i], pass, c.payN[k] + 1
            local g = U.lastGUID
            if g ~= "" and T.guid[i] ~= g then
                c.crossGUID = c.crossGUID + 1
            end
        end
        if T.kind[i] == TICKS and T.period[i] > 0 then -- the slot the row's time names vs the one paid
            local shift = math.abs(math.floor((t - T.anchor[i]) / T.period[i] + 0.5) - (T.done[i] + 1))
            if shift > c.tickShift then
                c.tickShift = shift
            end
        end
    end
    local onFinal, onReplace = T.onFinal, T.onReplace
    T.onFinal = function(i, now)
        c.finIdx = c.tIdx[i]
        onFinal(i, now)
        c.finIdx = 0
    end
    T.onReplace = function(i, t)
        local k, cur = c.tIdx[i], c.cur
        if k > 0 then
            c.payAt[k], c.payKind[k], c.staged[k], c.replacedAt[k] = 0, 0, 0, t
            c.payN[k] = c.payN[k] - 1 -- un-paid: a re-offer may pay it once more (decision 48 as amended)
            if c.crHand[k] > 0 then -- a swing credit taken back: no longer credited (its crit with it)
                c.landed[c.crHand[k]] = c.landed[c.crHand[k]] - 1
                c.crits[c.crHand[k]] = c.crits[c.crHand[k]] - c.crit3[k]
                c.crHand[k], c.crAt[k], c.crit3[k] = 0, 0, 0
            end
        end
        c.cur = k -- a re-offered row's new payment belongs to that row (decision 48 as amended)
        local taken = onReplace(i, t)
        c.cur = cur
        return taken
    end
    c.rowsOut = 0 -- rows the registry dispatched (K9's residual)
    U.OnRow(function()
        c.rowsOut = c.rowsOut + 1
        if c.cur > 0 then
            c.disp[c.cur] = c.disp[c.cur] + 1
        end
    end)
    c.gone = 0 -- TargetGone observations (K11: once per kill of our target)
    c.I.On(c.VS.Obs.TargetGone, function()
        c.gone = c.gone + 1
    end)
    -- the anchors of FLIGHT tickets that closed lost (K11: never one whose unit died in its flight). shortcut: a tick
    -- whose expiries include a lost one marks every FLIGHT ticket expiring in it; exact while at most one expires per
    -- tick (the detection kinds' 2 s presses); record per-ticket close reasons if a kind needs more.
    c.lostAt, c.nLost = {}, 0
    for i = 1, 64 do
        c.lostAt[i] = 0
    end
    -- by kind: tickets closed assumed (providers Task 8: lostDiff counts the kinds lostEngine counts). shortcut: a
    -- tick's assumed closes go to the kind of its last due ASSUMED ticket; exact while one kind is ever assumed
    -- (T.Decide assumes swing tickets only); record per-ticket close reasons if a provider assumes spells.
    c.assumedBy = {}
    for k = 0, 7 do
        c.assumedBy[k] = 0
    end
    local expire, FLIGHT = T.Expire, c.I.Expect.FLIGHT
    local due = {} -- by slot: its anchor when it expires this tick (0: not)
    T.Expire = function(now)
        local aKind = 0
        for i = 1, T.CAP do
            due[i] = (T.state[i] ~= 0 and T.kind[i] == FLIGHT and now > T.hi[i]) and T.at[i] or 0
            if T.state[i] == T.ASSUMED and now > T.hi[i] then
                aKind = T.kind[i]
            end
        end
        local lost0, assumed0 = T.lost[FLIGHT], T.closed.assumed
        expire(now)
        c.assumedBy[aKind] = c.assumedBy[aKind] + T.closed.assumed - assumed0
        if T.lost[FLIGHT] > lost0 then
            for i = 1, T.CAP do
                if due[i] > 0 and c.nLost < 64 then
                    c.nLost = c.nLost + 1
                    c.lostAt[c.nLost] = due[i]
                end
            end
        end
    end
    for k = 1, 8 do
        c.recIdx[k] = 0
    end
    -- the rage credits as the belief folded them: the swing's time, the fold's, the estimate they added (the windows
    -- date them at the swing: rage is gained at the swing, checkpoint R1, so a gain and its credit share a window)
    c.cdTs, c.cdTf, c.cdD, c.nCd = {}, {}, {}, 0
    for i = 1, CAP do
        c.cdTs[i], c.cdTf[i], c.cdD[i] = 0, 0, 0
    end
    local recSw = { 0, 0, 0, 0, 0, 0, 0, 0 } -- by credit record: its swing's time (a crit is stamped at its wound)
    local R, lastEst = c.I.res, 0
    local function est()
        local r = R.slotOf[fs.RAGE]
        return r and R.est0[r] or 0
    end
    local SWING = c.VS.Obs.Swing
    for kind = 1, 38 do
        c.I.On(kind, function(o, t)
            local e = est()
            -- c = 5 an assumed hit, c = 7 its confirmation (attribution-recovery decision 51): rage at the swing too
            if kind == SWING and (o.c == 1 or o.c == 3 or o.c == 5 or o.c == 7) and c.nCd < CAP then
                local id = o.b >= 1 and o.b <= 8 and o.b or 0
                if o.c ~= 3 and id > 0 then
                    recSw[id] = o.t
                end
                local n = c.nCd + 1
                c.nCd, c.cdTs[n], c.cdTf[n], c.cdD[n] = n, o.c == 3 and id > 0 and recSw[id] or o.t, t, e - lastEst
            end
            lastEst = e
        end)
    end
    c.I.OnAdvance(function()
        lastEst = est()
    end)
    c.crit3, c.unk = {}, {} -- by stream index: a c = 3 staged at it; a white wound of ours scored on timing alone
    for i = 1, CAP do
        c.crit3[i], c.unk[i] = 0, 0
    end
    c.trk = {} -- [pt] = { n, t[], est[], lo[] } per tick
    for _, pt in ipairs(o.track or {}) do
        local r = { n = 0, t = {}, est = {}, lo = {} }
        for i = 1, CAP do
            r.t[i], r.est[i], r.lo[i] = 0, 0, 0
        end
        c.trk[pt] = r
    end
    -- each GCD GcdInfo answered: its start and end, and whether an opener owned it at that tick
    c.gcdN, c.gcdS, c.gcdE, c.gcdOwned = 0, {}, {}, {}
    for i = 1, CAP do
        c.gcdS[i], c.gcdE[i], c.gcdOwned[i] = 0, 0, 0
    end
    c.crits, c.landed = { 0, 0 }, { 0, 0 }
    c.rows = { swing = 0, missed = 0, spell = 0, noDst = 0, order = 0 }
    c.lastRow = { 0, 0 }
    local S, Swing = c.I.Sources, c.VS.Obs.Swing
    local stage = S.Stage
    c.stream = nil
    c.I.On(c.VS.Obs.PlayerHit, function() -- every hit on us reaches the belief, attributed or not
        c.hits = c.hits + 1
    end)
    S.Stage = function(kind, t, a, b, cc)
        if kind == Swing and (cc == 1 or cc == 3 or cc == 7) then -- c = 7: an assumption confirmed, the row's credit
            local i = c.late > 0 and c.late or c.cur -- a late credit's staging books to its wound's row (onPay)
            if cc == 3 then
                c.crits[a] = c.crits[a] + 1
                if i > 0 then
                    c.crit3[i] = c.crit3[i] + 1
                end
            elseif i > 0 then
                c.landed[a] = c.landed[a] + 1
                c.crHand[i], c.crAt[i], c.crTok[i] = a, t, c.stream.a1[i] == "target"
                if b >= 1 and b <= 8 then
                    c.recIdx[b] = i
                end
            end
        end
        local idx = c.finIdx > 0 and c.finIdx or c.cur -- a TENT ticket's held staging belongs to its paying row
        if idx > 0 and (kind == c.VS.Obs.Crit or kind == c.VS.Obs.Avoided) then
            c.staged[idx] = kind == c.VS.Obs.Crit and 1 or 2
        end
        return stage(kind, t, a, b, cc)
    end
    -- the oracle's verdicts by stream index (1 confirmed, 2 retracted, 3 soft); without it no veto either (I.Missed)
    local verdict = c.I.CreditVerdict
    if o.oracle == false then
        c.I.CreditVerdict, c.I.Missed = nil, nil
    elseif verdict then
        c.I.CreditVerdict = function(id, ok, t, firm)
            local v = verdict(id, ok, t, firm)
            local i = c.recIdx[id]
            if v and i > 0 then
                c.verdict[i], c.verdictT[i] = ok and 1 or (firm and 2 or 3), t
            end
            return v
        end
    end
    local GetInfo = ns.Facade.CombatLogGetCurrentEventInfo
    local sink = c.I.Events.CreateFrame("Frame")
    local rows, last = c.rows, c.lastRow
    sink:SetScript("OnEvent", function()
        local t, ev, _, src, _, _, _, dst, _, _, _, a12, a13, _, _, _, _, _, _, _, a21 = GetInfo()
        if src ~= "Player-1" then
            if dst == "Player-1" and c.cur > 0 then
                c.onus[c.cur] = src -- a hit on us credited to an attacker
            end
            return
        end
        if dst == "" then
            rows.noDst = rows.noDst + 1
        end
        local hand = 0
        if ev == "SWING_DAMAGE" then
            rows.swing, hand = rows.swing + 1, a21 and 2 or 1
        elseif ev == "SWING_MISSED" then
            rows.missed, hand = rows.missed + 1, a13 and 2 or 1
            if rows.missed <= CAP then
                c.missHand[rows.missed], c.missAt[rows.missed] = hand, t
            end
        elseif ev == "SPELL_DAMAGE" or ev == "SPELL_MISSED" then
            rows.spell = rows.spell + 1
        end
        if hand > 0 then
            if t < last[hand] then
                rows.order = rows.order + 1
            end
            last[hand] = t
        end
    end)
    sink:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
    c.nWin, c.truth, c.hits, c.nAv = 0, 0, 0, 0
    return c
end

--- Puts back the globals the boot replaced.
function M.restore(c)
    for k, v in pairs(c.saved) do
        _G[k] = v or nil
    end
end

-- An aura list entry of `unit` (the player's helpful, the target's harmful), from the player. Allocates (headless
-- loop only: the 0-byte drives fire no aura).
local function aura(ctl, unit, id, stacks, expires, duration)
    local list = ctl.auras[unit][unit == "player" and "HELPFUL" or "HARMFUL"]
    for i, a in ipairs(list) do
        if a.spellId == id then
            if stacks == 0 then
                table.remove(list, i)
            else
                a.applications, a.expirationTime, a.duration = stacks, expires, duration
            end
            return
        end
    end
    if stacks > 0 then
        list[#list + 1] = {
            name = "Aura " .. id,
            icon = 0,
            spellId = id,
            applications = stacks,
            duration = duration,
            expirationTime = expires,
            sourceUnit = "player",
            isFromPlayerOrPlayerPet = true,
        }
    end
end

--- One client-answer change (or the truth's power for the metrics) on `ctl`; `c.truth` takes `@truth`. Allocates
--- nothing. The headless loop applies its streams' ops through this too.
local function op(c, ctl, ev, a1, a2, a3, a4, a5)
    if ev == "@truth" then
        c.truth = a1
    elseif ev == "@damage" then
        ctl.damage[1], ctl.damage[2], ctl.damage[3], ctl.damage[4] = a1, a2, a3, a4
    elseif ev == "@usable" then
        ctl.usable[a1] = a2 == 1 and USABLE or (a2 == 2 and SHORT or UNUSABLE)
    elseif ev == "@form" then
        ctl.form = a1
    elseif ev == "@stealthed" then
        ctl.stealthed = a1
    elseif ev == "@guid" then
        ctl.guid[a1] = a2
    elseif ev == "@unitIs" then
        ctl.unitIs[a1] = a2
    elseif ev == "@speed" then
        ctl.unitSpeed[a1] = a2
    elseif ev == "@combat" then
        ctl.combat = a1
    elseif ev == "@auraError" then
        ctl.auraError[a1] = a2 or nil
    elseif ev == "@current" then
        ctl.current[a1] = a2 or nil
    elseif ev == "@dead" then
        ctl.dead[a1] = a2 or nil
    elseif ev == "@aura" then -- unit, spellID, stacks (0: gone), expires, duration: ours, from the player
        aura(ctl, a1, a2, a3, a4, a5)
    elseif ev == "@powerMax" then -- powerType, its maximum (plain)
        ctl.powerMax[a1] = a2
    elseif ev == "@power" then
        ctl.power[a1] = a2
    elseif ev == "@combo" then -- (lane FMT) GetComboPoints("player", unit): the points usable on that unit
        ctl.comboPoints[a1] = a2
    elseif ev == "@health" then
        ctl.unitHealth[a1], ctl.unitHealthMax[a1] = a2, a3
    elseif ev == "@cooldown" then -- spellID, start, duration: on cooldown; start 0: ready (plain); nil: ready (secret);
        -- a4 "held": cooldown on event, held until its effect ends (isEnabled false, the times filled: probe 2026-11-27)
        if a4 == "held" then
            ctl.cooldown[a1] = { isEnabled = false, isActive = false, isOnGCD = false, startTime = a2, duration = a3 }
        elseif a2 == nil then
            ctl.cooldown[a1] = nil
        elseif a2 == 0 then
            ctl.cooldown[a1] = PLAIN_READY
        else
            ctl.cooldown[a1] = { isActive = true, isOnGCD = false, startTime = a2, duration = a3 }
        end
    elseif ev == "@itemCooldown" then -- itemID, start, duration (either SECRET); nil: ready, plain (0, 0). Allocates
        -- once per item (an item use is rare)
        local ic = ctl.itemCooldown[a1] or {}
        ctl.itemCooldown[a1], ic[1], ic[2] = ic, a2 or 0, a3 or 0
    elseif ev == "@forms" then -- the client's forms, index to spell ID (the content's list)
        ctl.forms = a1
    elseif ev == "@regen" then -- powerType, not casting (nil: secret), casting; allocates (no 0-byte drive fires one)
        ctl.regen[a1] = a2 and { a2, a3 or a2 } or nil
    elseif ev == "@totem" then -- slot, spell, start (0: empty), duration; no spell: secret; allocates (as @regen)
        if a2 == nil then
            ctl.totems[a1] = SECRET_TOTEM
        elseif a3 == 0 then
            ctl.totems[a1] = nil
        else
            ctl.totems[a1] = { name = "", start = a3, duration = a4, icon = 0, spell = a2 }
        end
    elseif ev == "@attackSpeed" then -- the player's main and off hand
        ctl.speed[1], ctl.speed[2] = a1, a2
    elseif ev == "@rangedSpeed" then -- the player's ranged hand (UnitRangedDamage's first return)
        ctl.ranged[1] = a1
    elseif ev == "@distance" then -- unit, yards: the range checks' answers (fake_api's `distance`)
        ctl.distance[a1] = a2
    elseif ev == "@itemCount" then -- itemID, count (C_Item.GetItemCount)
        ctl.itemCount[a1] = a2
    elseif ev == "@stats" then -- { [index] = value } (UnitStat's)
        ctl.stats = a1
    elseif ev == "@pet" then -- the pet unit: up, its power type, its power
        ctl.exists.pet, ctl.dead.pet, ctl.petPowerType, ctl.petPower = a1 or nil, nil, a2, a3
    elseif ev == "@petPower" then
        ctl.petPower = a1
    elseif ev == "@viewer" then -- unit, spellID, up, source (nil: "player"): every item in any viewer naming the
        -- spell lights or clears, cooldown entries included, our auras only (fake_api's ViewerAuraBySpell; CDM Task 8);
        -- the client's order (a held item clears, then sets); the leaf reads it at the next drain's sweep
        ctl.ViewerAuraBySpell(a1, a2, a3, a4 or "player")
    elseif ev == "@viewerLayout" then -- op, viewer, cooldownID[, new cooldownID]: "acquire" (a released frame of that
        -- viewer comes back first: the pool), "release" or "repoint" the first item of that cooldownID (also in combat)
        local list, hit, free = ctl.viewer.items[a2], nil, nil
        for _, item in ipairs(list) do
            if item.isItem and item.cooldownID == a3 then
                hit = hit or item
            elseif item.isItem and item.cooldownID == nil and item.layoutIndex == nil then
                free = free or item
            end
        end
        if a1 == "acquire" then
            ctl.ViewerAcquire(a2, a3, nil, free)
        elseif hit and a1 == "release" then
            ctl.ViewerRelease(hit)
        elseif hit and a1 == "repoint" then
            ctl.ViewerRepoint(hit, a4)
        end
    elseif ev == "@viewerRetarget" then -- our target changed: the items held for the target clear (fake_api)
        ctl.ViewerRetarget()
    elseif ev == "@viewerShown" then -- viewer (nil: their parent), shown
        if a1 == nil then
            ctl.viewer.parentShown = a2
        elseif a2 then
            ctl.viewer.shown[a1] = nil
        else
            ctl.viewer.shown[a1] = false
        end
    elseif ev == "@casting" or ev == "@channel" then -- our cast bar's start and end in ms (nil: none), plain [W PR9];
        -- a channel's spell ID third (UnitChannelInfo's 8th return, which buff.casting.v1 and CheckChannel read)
        local key = ev == "@casting" and "casting" or "channel"
        local bar = c[key] or {} -- one per drive and kind, reused: fake_api answers its fields
        c[key] = bar
        bar[1], bar[2], bar.spell = a1, a2, a3
        ctl[key] = a1 and bar or nil
    elseif ev == "@lhv" then -- kind, unit, power, value (nil: no unit), max: a firing of the bands arms' fake library
        if ctl.lhv then -- (loop.lua; observer.lua `bands`)
            ctl.lhv:Push(a1, a2, a3, a4, a5, ctl.now)
        end
    elseif ev == "@lhvPrime" then -- unit: its watches prime again (a retarget)
        if ctl.lhv then
            ctl.lhv:Prime(a1, ctl.now)
        end
    end
end

M.op = op

local function tick(c, t)
    c.ctl.Tick(t)
    fs.fold(c.ns, t)
    local p = c.VS.Power(fs.RAGE, t)
    if t >= c.nextWin then
        c.nWin = c.nWin + 1
        c.win[c.nWin], c.winT[c.nWin], c.loOver[c.nWin] = p.est, t, 0
        c.estOver[c.nWin], c.danger[c.nWin] = 0, 0
        c.nextWin = c.nextWin + M.WINDOW
    end
    if c.nWin > 0 and p.lo - c.truth >= M.STEP then
        c.loOver[c.nWin] = 1 -- the dangerous sign: the floor a step above the true power
    end
    if c.nWin > 0 and p.est - c.truth >= M.STEP then
        c.estOver[c.nWin] = 1
    end
    for i = 1, c.nWin > 0 and #COSTS or 0 do -- a spender believed affordable that the true power cannot pay
        local cost = COSTS[i][2]
        if p.lo >= cost and c.truth < cost then
            c.danger[c.nWin] = 1
        end
    end
    for pt, r in pairs(c.trk) do
        if r.n < CAP then
            local b = c.VS.Power(pt, t)
            local n = r.n + 1
            r.n, r.t[n], r.est[n], r.lo[n] = n, t, b.est, b.lo
        end
    end
    -- the read engages the belief's claim guard (I.gcdRead), as Hekili's read every frame does in game
    local gs, gd = c.VS.GcdInfo(t)
    if gs > 0 and gs ~= c.gcdS[c.gcdN] and c.gcdN < CAP then
        local n = c.gcdN + 1
        c.gcdN, c.gcdS[n], c.gcdE[n], c.gcdOwned[n] = n, gs, gs + gd, c.I.gcdOwner > 0 and 1 or 0
    end
end

--- The stream index the captures of row i key on: for a UNIT_COMBAT on a registry token other than the target, the
--- same outcome's "target" row (same time and payload) when one follows. The unit registry dispatches a fan-out once,
--- at its first token (the observer fires nameplateN before target), where Rows used to read the target row itself.
--- Allocates nothing.
function M.outcomeRow(c, s, i)
    local a1 = s.a1[i]
    if s.ev[i] ~= "UNIT_COMBAT" or a1 == "target" or not c.I.Units.INDEX[a1] then
        return i
    end
    local j = i + 1
    while j <= s.n and s.t[j] == s.t[i] do
        if s.ev[j] == "UNIT_COMBAT" and s.a1[j] == "target" and s.a2[j] == s.a2[i] and s.a3[j] == s.a3[i] then
            if s.a4[j] == s.a4[i] and s.a5[j] == s.a5[i] then
                return j
            end
        end
        j = j + 1
    end
    return i
end

--- Fires stream `s` (observer.lua) through the booted VirtualState, `offset` seconds later than its times (a replay
--- on the same boot), ticking every TICK seconds, then 3 s past its end. The captures (crHand/crAt by stream index,
--- crits, landed, rows, win) are reset first. Allocates nothing.
function M.run(c, s, offset)
    offset = offset or 0
    assert(s.n <= CAP, "stream longer than the preallocated captures")
    local ctl = c.ctl
    c.stream = s
    for i = 1, s.n do
        c.crHand[i], c.crAt[i], c.verdict[i], c.onus[i], c.crit3[i], c.unk[i] = 0, 0, 0, "", 0, 0
        c.vetoHand[i], c.vetoAt[i] = 0, 0
        c.payAt[i], c.payKind[i], c.payPass[i], c.staged[i] = 0, 0, 0, 0
        c.payN[i], c.disp[i], c.replacedAt[i], c.verdictT[i] = 0, 0, 0, 0
    end
    c.crossGUID, c.tickShift = 0, 0
    for j = 1, #c.provT do
        c.provRow[j], c.provT[j] = 0, -1
    end
    for j = 1, #c.forT do
        c.forRow[j], c.forT[j] = 0, -1
    end
    c.late = 0
    for _, r in pairs(c.trk) do
        r.n = 0
    end
    c.gcdN = 0
    c.hits = 0
    c.rowsOut, c.gone, c.nLost = 0, 0, 0
    for k = 0, 7 do
        c.assumedBy[k] = 0
    end
    c.crits[1], c.crits[2], c.landed[1], c.landed[2], c.nWin, c.truth, c.nAv = 0, 0, 0, 0, 0, 0, 0
    c.nCd = 0
    local rows = c.rows
    rows.swing, rows.missed, rows.spell, rows.noDst, rows.order = 0, 0, 0, 0, 0
    c.lastRow[1], c.lastRow[2] = 0, 0
    -- the damage meter's true total of ours (fake_api's C_DamageMeter answers it out of combat): each own WOUND row
    -- once, its fan-out's other tokens skipped. shortcut: two own outcomes of one amount in one ms count once; key
    -- on the outcome when a meter suite reads the total that finely
    local meter, lastT, lastA = ctl.meter, -1, -1
    meter.done[1] = 0
    local nextTick = M.TICK * math.floor((s.t[1] + offset) / M.TICK) + M.TICK
    c.nextWin = nextTick
    for i = 1, s.n do
        local t = s.t[i] + offset
        while nextTick < t do
            tick(c, nextTick)
            nextTick = nextTick + M.TICK
        end
        ctl.now = t
        local ev = s.ev[i]
        if ev:byte(1) == 64 then -- "@"
            op(c, ctl, ev, s.a1[i], s.a2[i], s.a3[i], s.a4[i], s.a5[i])
        else
            c.cur = M.outcomeRow(c, s, i)
            if ev == "UNIT_COMBAT" and s.src[i] == 1 and s.hand[i] > 0 and s.a1[i] == "target" and s.a4[i] > 0 then
                local _, maxMain = c.VS.Stat("UnitDamage") -- Rows.lua's stale-form test, as it reads it now
                c.unk[i] = (maxMain <= 0 or ctl.form ~= c.I.damageForm) and 1 or 0
            end
            if ev == "UNIT_COMBAT" and s.src[i] == 1 and s.a2[i] == "WOUND" and s.a1[i] ~= "player" then
                if s.t[i] ~= lastT or s.a4[i] ~= lastA then
                    meter.done[1], lastT, lastA = meter.done[1] + s.a4[i], s.t[i], s.a4[i]
                end
            end
            local avoids = c.L.avoids
            local vetoed = c.L.oracle.vetoed
            local a4 = s.a4[i] -- the secret arm (observer.secretAmount) fires the amount as live: secret
            if s.secretAmount and ev == "UNIT_COMBAT" then
                a4 = SECRET
            end
            ctl.Fire(ev, s.a1[i], s.a2[i], s.a3[i], a4, s.a5[i])
            if c.L.oracle.vetoed > vetoed then
                c.vetoHand[c.cur], c.vetoAt[c.cur] = c.L.vetoX, c.L.vetoAt
            end
            if c.L.avoids > avoids and c.nAv < CAP then
                c.nAv = c.nAv + 1
                c.avIdx[c.nAv], c.avHand[c.nAv], c.avAt[c.nAv] = c.cur, c.L.avoidX, c.L.avoidT
            end
            c.cur = 0
        end
    end
    local stop = s.t[s.n] + offset + 3
    while nextTick <= stop do
        tick(c, nextTick)
        nextTick = nextTick + M.TICK
    end
    for j = 1, c.nCd do -- a window that ends between a swing and its credit's fold holds that credit
        for w = 1, c.nWin do
            if c.cdTs[j] <= c.winT[w] and c.winT[w] < c.cdTf[j] then
                c.win[w] = c.win[w] + c.cdD[j]
            end
        end
    end
end

--- A fixture (fixtures/*.lua) as a stream: its rows from `base` seconds, the cache read out of combat first.
--- `dedupe`: one row per outcome on the target, fed as "target" (the old fixtures' research table). `extra`: fixture
--- rows merged in by ms (a measured event a capture did not record). Our casts as the fake spec's (STRIKE, DOT, BOLT,
--- DOTI, HIT), other spell IDs as 1; a secret ID as fake_api's SECRET; our GUID (`ME`) as the fake player's.
function M.fixtureStream(fix, base, dedupe, extra)
    local s = { n = 0, t = {}, ev = {}, a1 = {}, a2 = {}, a3 = {}, a4 = {}, a5 = {}, src = {}, hand = {}, swingT = {} }
    s.castT = {}
    local function push(t, ev, a1, a2, a3, a4, a5)
        local n = s.n + 1
        s.n = n
        s.t[n], s.ev[n], s.a1[n], s.a2[n], s.a3[n], s.a4[n], s.a5[n] = t, ev, a1, a2, a3, a4, a5
        s.src[n], s.hand[n], s.swingT[n], s.castT[n] = 0, 0, 0, 0
    end
    local d = fix.damage
    push(base - 1, "@damage", d[1], d[2], d[3], d[4])
    push(base - 1, "PLAYER_EQUIPMENT_CHANGED")
    local IDS = {
        STRIKE = fs.SPENDER_B,
        DOT = fs.SPENDER_C,
        HIT = fs.SPENDER_C,
        BOLT = fs.SPENDER_P,
        DOTI = fs.SPENDER_M,
        OTHER = 1,
        SECRET = fake.SECRET,
    }
    local TARGET_SIDE = { target = true, softenemy = true, softinteract = true }
    local rows = fix.rows
    if extra then
        rows = {}
        for _, r in ipairs(fix.rows) do
            rows[#rows + 1] = r
        end
        for _, r in ipairs(extra) do
            local k = #rows + 1
            -- before the capture's rows of its ms: a measured UNIT_DIED (+2 ms) precedes the clear (+4 ms)
            while k > 1 and rows[k - 1][1] >= r[1] do
                k = k - 1
            end
            table.insert(rows, k, r)
        end
    end
    local last = {}
    for _, r in ipairs(rows) do
        local t, kind = base + r[1] / 1000, r[2]
        if kind == "S" then
            push(t, "PLAYER_SWING", r[3], r[4])
        elseif kind == "C" then
            push(t, "UNIT_SPELLCAST_SUCCEEDED", r[3], r[4] == "SECRET" and fake.SECRET or "Cast", IDS[r[4]])
        elseif kind == "SC" then
            local sub, unit, g, id = r[3], r[4], r[5], IDS[r[6]]
            if sub == "SENT" then
                push(t, "UNIT_SPELLCAST_SENT", unit, r[7] or "Mob", g, id)
            else
                if unit == "player" and sub == "START" then
                    push(t, "@casting", t * 1000, t * 1000 + 1500)
                elseif unit == "player" and (sub == "SUCCEEDED" or sub == "STOP" or sub == "FAILED") then
                    push(t, "@casting", nil)
                end
                local bar, a5 = r[7] or nil, r[8] or nil
                push(t, "UNIT_SPELLCAST_" .. sub, unit, g, id, bar, a5)
            end
        elseif kind == "T" then
            push(t, "@guid", "target", r[3] ~= "" and r[3] or nil)
            push(t, "PLAYER_TARGET_CHANGED")
        elseif kind == "B" then
            push(t, "@guid", r[3], r[4])
        elseif kind == "P+" then
            push(t, "@guid", r[3], r[4])
            push(t, "NAME_PLATE_UNIT_ADDED", r[3])
        elseif kind == "P-" then
            push(t, "NAME_PLATE_UNIT_REMOVED", r[3])
            push(t, "@guid", r[3], nil)
        elseif kind == "D" then
            push(t, "UNIT_DIED", r[3])
        elseif kind == "K" then
            push(t, "PARTY_KILL", r[3] == "ME" and "Player-1" or r[3], r[4])
        elseif kind == "TD" then
            push(t, "PLAYER_TARGET_DIED")
        elseif kind == "E" then
            push(t, r[3])
        else
            local unit = r[3]
            if dedupe and (TARGET_SIDE[unit] or unit:match("^nameplate")) then
                local key = r[4] .. r[5] .. r[6] .. "/" .. r[7]
                if not (last.key == key and r[1] - last.ms <= 1) then
                    push(t, "UNIT_COMBAT", "target", r[4], r[5], r[6], r[7])
                end
                last.key, last.ms = key, r[1]
            elseif not dedupe then
                push(t, "UNIT_COMBAT", unit, r[4], r[5], r[6], r[7])
            end
        end
    end
    return s
end

return M
