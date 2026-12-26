-- Game/Events/Rows.lua
-- Our own commits and their outcomes as combat-log rows (event-facade spec §2.4, §3; unit-registry spec §3).
-- Before (to 2026-10-22): an 8-slot pending ring, its own target-only UNIT_COMBAT handler, its own GUID reads, and
-- every scoring rule inline. Now: it opens a ticket (Events/Tickets.lua) for each commit (PLAYER_SWING, a hard cast's
-- START, each success), feeds each row the unit registry resolved and deduplicated (State/Sources/Units.lua's OnRow)
-- through the consumption order (spec §3.4: spell kinds by pass, Events/Kinds.lua; the swing LR, Events/Melee.lua),
-- and turns each payment into SWING_DAMAGE / SWING_MISSED / SPELL_DAMAGE / SPELL_MISSED / SPELL_PERIODIC_DAMAGE at
-- the commit's time (back-dated; ticks at their own) and the staged observations: `Swing` c = 1 (landed) and c = 3
-- (that hand's crit), `Crit` and `Avoided` for a spell when no second candidate matched. It keeps the credit records,
-- I.CreditVerdict, the provisional avoid, WOUND 0's foreign strike frame and the on-next-swing replacement.
-- Measured: docs/research/2026-10-16-swing-outcome-pairing.md (P), docs/research/2026-10-16-group-pairing-captures.md
-- (G, G5); the 2026-10-22 captures (unit-registry spec §1).
-- Credits: secret-value handling after Catnip's (Durts) research; the signals are Taco Dog Forever's research
-- (docs/research/2026-10-14-virtual-combat-log-events.md, C1, C3, C9, D7).

local _, ns = ...
local I = ns.VirtualStateInternal
local S = I.Sources
local VS = ns.VirtualState
local Obs = VS.Obs
local Plain = S.Plain
local L = I.Log
local T, M, X, U = I.Tickets, I.Melee, I.Expect, I.Units
local A = I.ab
local SAME_FRAME, STRIKE_WINDOW = M.SAME_FRAME, M.STRIKE_WINDOW
local AVOIDS, MELEE, TICKS, CHANNEL = M.AVOIDS, X.MELEE, X.TICKS, X.CHANNEL

-- The credit records (refactor Pr-4, ledger L1997 (3)) live in Events/Tickets.lua beside the claim record.
local RECORDS = T.RECORDS
local recT, recAmount, recFlag, recAt, recHand, recDst, recW, recRef, recK, recLR, recOpen =
    T.recT, T.recAmount, T.recFlag, T.recAt, T.recHand, T.recDst, T.recW, T.recRef, T.recK, T.recLR, T.recOpen

local lastMain, lastW0, fresh = 0, -1, false

-- The claim record (Pr-2, refactor lane 9) lives in Events/Tickets.lua: the tie a swing holds (T.Hold, T.Release), the
-- evidence that a swing landed (its refused wound, its secret wound), fix A's held rows and the quiet payments.
local claimRival, claimRivalAt, claimAt = T.claimRival, T.claimRivalAt, T.claimAt
local wT, wAmt, wFlag, wAt, wCls = T.landT, T.landAmt, T.landFlag, T.landAt, T.landCls
local sAt, sT = T.secretAt, T.secretT

-- Fix A (L1763): per instant (FRAME) ticket still COMMITTED, the avoid row on its GUID that no open ticket took at pass
-- 1 (live: logged 1-20 ms before the success, 28 of 287 melee instants): its time (0 none), unit, GUID, action, flag,
-- amount (false: secret), school and the commit's castGUID. The success (T.Arm) routes it again at its own time (our
-- swings score it there: fix round 1 I1), and when it came within EARLY before the success the armed cast's pass 1
-- takes it at the success's time; held past EARLY, or the commit stopped or gone, it is routed as before.
-- EARLY (fix round 1 M1): the measured lead of an own row over its success, 1-22 ms (L361: -22/-12/-6 ms; 28 of 287
-- melee instants, L1763), with a few ms over. Not SAME_FRAME (50 ms): an avoid of another player's that
-- far before our success would pay our cast.
local EARLY = I.Lat.lag("own.row.early")
local YOUNG = I.Lat.lag("swing.land.min") -- L703: a main-hand wound of unknown class this soon is an earlier swing's
local hT, hU, hG, hAct, hFlag, hAmt, hSch, hCast =
    T.heldT, T.heldU, T.heldG, T.heldAct, T.heldFlag, T.heldAmt, T.heldSch, T.heldCast
-- rel: 0 a fresh row; -1 a held row routed at its own time; i > 0 ticket i's held row, in its success's frame (a file
-- local, not a route argument: route's frame stays as it was, L1769). Every fresh row resets it (M3: a raise in a release
-- cannot leave fix A off).
local nHeld, rel = 0, 0
local release -- (i, early): routes ticket i's held row at its own time (defined after route)

-- The COMMITTED instant ticket on `g` with no held row, or 0. Allocates nothing.
local function committed(g)
    for i = 1, T.CAP do
        if T.state[i] == T.COMMITTED and T.kind[i] == X.FRAME and T.guid[i] == g and hT[i] == 0 then
            return i
        end
    end
    return 0
end

--- Routes every held row whose commit is gone, stopped or EARLY old at `now`, at its own time. Allocates nothing.
local function flushHeld(now)
    for i = 1, T.CAP do
        if hT[i] > 0 and (T.state[i] ~= T.COMMITTED or T.cast[i] ~= hCast[i] or now - hT[i] > EARLY) then
            release(i, false)
        end
    end
end

-- The PROV swing on `g` holding a tied avoid that a white wound at t names as its own (it landed), or nil: in its core
-- band by its amount class (`secret`: none), or (L1850) anywhere in its window by the wound's own LR for it (as a swing
-- holding nothing is scored; `unknown`: timing alone) over its bar while the cast the tie took the avoid from still
-- waits for it and the swing's usability answers do not say it gave no rage (swing_score's veto, I.Missed). Also the
-- credit's theta index: the core band's class, or the one its LR cleared. Allocates nothing.
-- shortcut: past the core band another player's white wound whose LR clears the bar gives the held avoid back to the
-- cast (refunded, its debuff dropped) though the swing truly missed: the bar is M.score's for any credit; upgrade if
-- crowd bands (detect party/busy) show false give-backs.
local function tieHolder(t, g, amount, flag, secret, unknown)
    for i = 1, T.CAP do
        local h, q = T.x[i], claimRival[i]
        if q > 0 and T.state[i] == T.PROV and T.kind[i] == MELEE and T.at[i] == claimAt[i] and T.guid[i] == g then
            local cls = not secret and M.classOf(h, amount, flag) or 0
            if cls > 0 and math.abs(t - T.at[i] - L.med[h]) <= 2 * L.spr[h] then
                return i, M.thetaIndex(h, cls, h, t - T.at[i])
            end
            if T.state[q] == T.OPEN and T.at[q] == claimRivalAt[i] and not (I.Missed and I.Missed(h, T.at[i])) then
                local lr, _, k = M.LR(i, t, amount, flag, false, unknown)
                if lr >= L.theta[k] then
                    return i, k
                end
            end
        end
    end
    return nil, 1
end

-- The PROV swing on `g` whose tied avoid came in open cast ticket p's own frame (its claim), for a white wound at t that p
-- would take and the swing's hand classes: in the swing's core band (`band`, the cast's own frame: ledger L80), else
-- anywhere in its window (past the cast's frame: L629). Nil when none. Allocates nothing.
-- shortcut: past the cast's frame the whole swing window can take another player's same-class white wound on `g` (a
-- crowd), undoing a cast the avoid truly hit; upgrade if crowd bands (detect party/busy) show false give-backs.
local function tiedTo(p, t, g, amount, flag, band)
    if T.state[p] ~= T.OPEN then
        return nil
    end
    for i = 1, T.CAP do
        local h = T.x[i]
        if
            claimRival[i] == p
            and claimRivalAt[i] == T.at[p]
            and T.state[i] == T.PROV
            and T.kind[i] == MELEE
            and T.at[i] == claimAt[i]
            and T.guid[i] == g
            and t - T.at[i] <= T.w[i]
            and (not band or math.abs(t - T.at[i] - L.med[h]) <= 2 * L.spr[h])
            and M.classOf(h, amount, flag) > 0
        then
            return i
        end
    end
    return nil
end

-- (L1810 F1) The swing of ours on `g` whose landing a secret white wound at t most likely is, on timing alone: OPEN (it
-- still owes its row) or PROV holding a tied avoid, t in its core band, its LR over the unknown class's theta. Nil when
-- none. Allocates nothing.
-- shortcut: any other white wound qualifies (a periodic tick, another player's swing): one in the band before a swing's
-- true avoid in a cast's frame gives that avoid to the cast (the residual, lane finisher-miss-fix report); where the
-- cast's aura is tracked, the Cooldown Manager's light takes the refund back. The cast's own direct hit, stamped in its
-- success's frame, is excluded at the use (route). Upgrade if live captures show it.
-- shortcut: the cast's own hit is told by its stamp alone, so two live shapes still give a swing's avoid to a landed
-- cast: (a) its own wound logged a frame before the success, (b) the swing's avoid inside the success's own frame (one
-- stamp for all three rows: F1 keeps it), upgrade with the combo-point fact lane for builders, then the Pr-2 claim
-- table.
local function secretOwner(t, g)
    for i = 1, T.CAP do
        local st, h = T.state[i], T.x[i]
        if
            T.kind[i] == MELEE
            and T.guid[i] == g
            and T.told[i] ~= 2
            and (st == T.OPEN or (st == T.PROV and claimRival[i] > 0 and T.at[i] == claimAt[i]))
            and math.abs(t - T.at[i] - L.med[h]) <= 2 * L.spr[h]
        then
            local f = M.density(i, t)
            if f / M.lambda(8) >= L.theta[M.thetaIndex(h, 4, h, t - T.at[i])] then
                return i
            end
        end
    end
    return nil
end

-- Gap AS, the forward order: the oldest swing of ours on `g` that still owes its row at t (no row yet, its window
-- holding t), before or after the cast's success (L1793: a swing 0.27 s after an instant, its miss at a tail lag), or 0.
-- Allocates nothing.
local function owedSwing(t, g)
    local best = 0
    for i = 1, T.CAP do
        if
            T.state[i] == T.OPEN
            and T.told[i] ~= 1 -- the Outcomes provider said HIT: no avoid is its
            and T.kind[i] == MELEE
            and T.guid[i] == g
            and T.at[i] <= t
            and t - T.at[i] <= T.w[i]
            and (best == 0 or T.at[i] < T.at[best])
        then
            best = i
        end
    end
    return best
end

local MISSES = {
    DODGE = true,
    PARRY = true,
    MISS = true,
    BLOCK = true,
    DEFLECT = true,
    EVADE = true,
    IMMUNE = true,
    RESIST = true,
    ABSORB = true,
}
-- the outcomes that refuse the whole ability (Obs.Avoided): a full resist or immunity too, as the ability did not apply
-- (c I.UNLANDED: no I.HitKind, no reaction; Families/Now.lua undoes its target write and landing-only gain, no
-- refund). Not Kinds.lua's REFUSED:
-- there a RESIST stays inside the cast window (a later one is most likely another's)
local REFUSED = { DODGE = true, PARRY = true, MISS = true, RESIST = true, IMMUNE = true }
local REACTED = { DEFLECT = true, EVADE = true } -- staged as Obs.Avoided for reactions only (Families/Now.lua: no undo)

-- Pr-2 (refactor lane 9, L1827): the pairing rules in route's order (order is precedence), each with its ruling, cited
-- here once, and its step (route's walk, registered below with `step`). The last three decide outside route's walk
-- (paySpell, creditSwing, reroute). Each rule that decides marks itself; I.Rows.trace (a spec's, false in game) hears
-- the marks, each row ("row", t, act) and each owner paid ("cast", ticket; "swing", ticket).
local RULES = {
    { "secret_wound_landed", "L1810 F1: a secret white wound in an owing swing's core band is its landing" },
    { "secret_row", "live dump 2026-11-08: a secret amount, flag or school is background" },
    { "wound_zero", "captures G 177249: a WOUND 0 is the swing an on-next-swing strike replaced" },
    { "cast_narrow", "spec 3.4 pass 1: a spell ticket's narrow band" },
    { "replace_provisional", "decision 48: a narrow-band row replaces a provisional payment" },
    { "held_row_at_success", "L1763 fix A: the held row in its success's frame" },
    { "hold_early_avoid", "L1763 fix A: an avoid before our instant's success is held for it" },
    { "cast_avoid_wide", "spec 3.4 passes 2-3: an avoid's widened and hard bands" },
    { "secret_avoid_past_frame", "secret arm, 20 fights: a secret avoid past an instant's frame is another's" },
    { "swing_wound_first", "Gap AS: the swing's refused wound came first, the avoid is the cast's" },
    { "swing_secret_first", "L1810 F1 v2: the swing's secret wound came first, the avoid is the cast's" },
    { "swing_wins_tie", "spec 3.4: a white avoid a swing explains is the swing's (MELEE wins the tie)" },
    { "tie_crit_not_cast", "spec 3.4: a white crit a swing explains is not the cast's crit" },
    { "credit_core_band", "L1793 review I1: a provisional credit's core band takes a cast's avoid" },
    { "swing_owes_row", "Gap AS, L629, L1793: past the cast's frame a swing still owing its row takes the avoid" },
    { "swing_score", "harness design 2.2: the swing LR, theta refusal, the gave-no-resource veto; too soon (L703)" },
    { "swing_replaces_credit", "decision 48: the swing's own row replaces its provisional credit" },
    { "tie_holder_wound", "Gap AS: the swing's own wound, the avoid it held by the tie was the cast's" },
    { "cast_wound_wide", "spec 3.4 passes 2-3: a wound's widened and hard bands" },
    { "tie_refused", "owner 2026-10-24: a refused same-frame tie is the spell's again" },
    { "overdue", "decision 46: Overdue, late never early; no swing is Overdue" },
    { "tied_wound", "L80, L629: a white wound for the cast whose avoid a swing holds is that swing's" },
    { "unmapped_excuse", "spec 3.4 step 5: past the frame in an unmapped success's window is nobody's" },
    { "pay_cast", "spec 3.4: the spell ticket takes the row" },
    { "wound_remembered", "Gap AS: the refused wound in a swing's core band is remembered for its tie" },
    { "foreign", "spec 3.4 step 5: no ticket took the row" },
    { "credit_swing", "spec 3.4: the swing ticket takes the row" },
    { "latest_success_tie", "L1917: a refusing avoid in two casts' frames is the latest success's" },
    { "give_back", "Gap AS: the swing landed, the avoid it held goes back to the cast" },
    { "reroute", "decision 48 as amended: a displaced row is offered again" },
}
local R = {} -- rule name -> its index
for k = 1, #RULES do
    R[RULES[k][1]] = k
end
I.Rows = { RULES = RULES, trace = false }
local Rows = I.Rows
local function mark(k)
    local tr = Rows.trace
    if tr then
        tr("rule", k)
    end
end

-- One row from an own action of kind `k` and its outcome at `t` (school mask `sch` for a spell), through CombatLog's
-- builders (Task 5b). None without a destination: Hekili's handler would count a "" GUID as an enemy
-- (`ns.updateTarget`, Events.lua:1693-1701).
local lastRowT = { 0, 0 } -- per hand: the latest stamp of a swing row emitted
local function emit(k, xx, dst, action, flag, amount, t, sch)
    if dst == "" then
        return
    end
    local me, mf, hf = L.player, L.PLAYER_FLAGS, L.HOSTILE_FLAGS
    if k == MELEE then
        -- a hand's rows stay in time order: a swing's row emitted after a newer one of its hand (its window closing
        -- after a parry-hastened next swing's row) takes that row's stamp
        if t < lastRowT[xx] then
            t = lastRowT[xx]
        end
        lastRowT[xx] = t
        if action == "WOUND" then
            L.Swing(t, "swing", me, mf, dst, hf, amount, flag, xx == 2)
        else
            L.Miss(t, "missed", me, mf, dst, hf, nil, 1, action, xx == 2)
        end
    elseif action == "WOUND" then
        local sub = (k == TICKS or k == CHANNEL) and "SPELL_PERIODIC_DAMAGE" or "SPELL_DAMAGE"
        L.SpellHit(sub, t, "damage", me, mf, dst, hf, xx, sch, amount, flag) -- the ticket's school, spec §3.5
    else
        L.Miss(t, "missed", me, mf, dst, hf, xx, sch, action)
    end
end

-- (one-event-feed plan Step 1) Per hand, the anchor of its latest settled swing: a swing's row and its
-- Obs.SwingSettled (and a white crit's Obs.Crit) go out once. A verdict's re-open paid again (I.CreditVerdict) or
-- closing unpaid settles nothing twice; the belief's rage (Obs.Swing) still follows it. Per hand, so twin hands swung
-- in one ms each settle (K14). shortcut: only the latest anchor, so a hand's older swing settling after a newer one
-- lets the newer one's re-open settle again; keep more anchors if the row feed counts one.
local settledAt = { 0, 0 }
local function settle(hand, at)
    if settledAt[hand] == at then
        return false
    end
    settledAt[hand] = at
    return true
end

-- Our cast's own avoid for the belief (Families/Now.lua): an action that refuses the whole ability, staged at the
-- ticket's anchor (the refund belongs there). `tie` (T.Tie): staged as a full resist (no refund). `unsure`: a swing of
-- ours may own it as well (tie_refused): its kind negative, so the floor takes no refund.
local function avoided(i, t, act, tie, unsure)
    local a = T.ab[i]
    if (REFUSED[act] or REACTED[act]) and a > 0 then
        local c = not tie and I.HitKind[act] or I.UNLANDED
        S.Stage(Obs.Avoided, t, a, T.at[i], unsure and -c or c)
    end
end

-- Our cast's own landed hit for the belief (aura audit C10: Families/Now.lua's `onLand`): a direct hit's ticket (no
-- tick's, no swing's; each owes one row) settled as landed, once: paid by a wound or crit (at its row) or final
-- (T.onFinal). A ticket closing with no row is not presumed landed: live, every target row is background (amount, flag
-- and school secret; deferrals L317), so an avoid never pays either and a presumed land would follow every avoid,
-- promoting the gain. A cast whose ability opens no ticket (expects NONE) never lands here.
local function landed(i, t)
    local a, k = T.ab[i], T.kind[i]
    if a > 0 and k ~= TICKS and k ~= CHANNEL and k ~= MELEE then
        S.Stage(Obs.Landed, t, a, T.at[i])
    end
end

-- A swing closing unpaid: SWING_MISSED for a provisional avoid, else SWING_DAMAGE 0 (the swing timer reads it). The
-- avoid it still holds is settled now (no wound can take it back): staged at its row's time (Families/Now.lua's
-- reactions). A swing closing with no row stages SwingSettled with c = -1 at its own time: no outcome was observed, so
-- only a "land" reaction runs (live, a non-crit hit's row is secret and only avoids are plain: aura audit C3). A
-- retraction's re-open (T.retry)
-- closing on a real avoid it still holds is a new settled fact (R23): its row and settle go out, the guard aside.
T.onExpire = function(i)
    if T.kind[i] ~= MELEE then
        return
    end
    local reAvoid = T.retry[i] and T.avoid[i] ~= "" and T.state[i] == T.PROV
    if settle(T.x[i], T.at[i]) or reAvoid then
        local held = T.avoid[i] ~= ""
        emit(MELEE, T.x[i], T.guid[i], held and T.avoid[i] or "WOUND", "", 0, T.at[i], 1)
        if held and T.state[i] == T.PROV then -- only a ticket still provisional (T.Provisional) settles its avoid here
            S.Stage(Obs.SwingSettled, T.avoidT[i], T.x[i], T.at[i], I.HitKind[T.avoid[i]] or 0)
        elseif not held then
            S.Stage(Obs.SwingSettled, T.at[i], T.x[i], T.at[i], -1) -- no row: presumed landed
        end
    end
end

-- swingType 2, the ranged hand (C7), is no melee swing: its clock is Sources/Swing.lua's, and the shot's outcome pays
-- its ability's ticket.
S.On("PLAYER_SWING", nil, function(api, t, duration, swingType)
    if type(swingType) ~= "number" or swingType > 2 then
        return
    end
    M.advance(t)
    if swingType == 2 then
        return
    end
    if swingType == 0 then
        lastMain = t
    end
    if swingType == 0 and T.Swallows(t) then
        return -- the on-next-swing strike whose success came first is this swing: its outcome is the ability's
    end
    local hand = swingType + 1
    local win = L.PAIR_WINDOW_MS[hand] / 1000
    if type(duration) == "number" and duration > 0 and duration < win then
        win = duration -- the hand's next swing comes first
    end
    T.OpenSwing(t, hand, U.Pin(api, t) or "", win, hand == 2 and lastMain or 0, fresh)
    fresh = false
end)

-- U10 (owner ruling): auto-attack turns on at once, and the first PLAYER_SWING after entering combat is that first
-- swing; its row's lag is one sample (989 ms in the second capture), so it teaches nothing and its Due band is
-- its whole window. The client may send that swing first in the same ms (the second capture: both at 628).
local FIRST_SWING = I.Lat.lag("combat.first") -- "the same ms", with float room
S.On("PLAYER_ENTER_COMBAT", nil, function(api, t)
    local marked = false
    for i = 1, T.CAP do -- every hand: dual wield can open both swings in that ms
        if T.state[i] ~= 0 and T.kind[i] == MELEE and t - T.at[i] <= FIRST_SWING then
            T.first[i], marked = true, true
        end
    end
    fresh = not marked
end)

S.On("UNIT_SPELLCAST_SUCCEEDED", "player", function(api, t, unit, castGUID, spellID)
    if unit ~= "player" or type(spellID) ~= "number" then
        return
    end
    local a = A.bySpell[spellID] or 0
    if a > 0 and A.expKind[a] ~= X.NONE then
        M.advance(t)
    end
    local strike, found = a > 0 and A.expKind[a] == X.STRIKE, false
    if strike then -- the strike replaces its swing, in the same frame before or after this success
        for i = 1, T.CAP do
            if
                T.state[i] ~= 0
                and T.state[i] ~= T.TENT -- its white row came (a provisional credit): not the strike's swing
                and T.kind[i] == MELEE
                and T.x[i] == 1
                and t - T.at[i] <= STRIKE_WINDOW
            then
                T.Close(i, t, "replaced")
                found = true
            end
        end
    end
    local i = T.Arm(castGUID, t)
    if i > 0 and hT[i] > 0 and hCast[i] == castGUID then -- fix A: its early own-frame row, now in its frame
        release(i, t - hT[i] <= EARLY)
    end
    if i == 0 then
        i = T.OpenCast(t, a, spellID, U.Sent(castGUID) or U.Pin(api, t) or "")
    end
    if strike and not found and i > 0 then
        T.OpenStrikeWait(i) -- its swing comes after: the strike ticket swallows it (T.Swallows)
    end
end)

-- A cast commits at its SENT, pinned there (spec §3.2, decision 10; capture c: the cast keeps its SENT target).
S.On("UNIT_SPELLCAST_SENT", "player", function(api, t, unit, _, castGUID, spellID)
    local a = unit == "player" and type(spellID) == "number" and A.bySpell[spellID]
    if a then
        T.Commit(t, a, spellID, U.Sent(castGUID) or U.Pin(api, t) or "", castGUID)
    end
end)

local function stopped(api, t, unit, castGUID)
    if unit == "player" then
        T.Stop(castGUID, t)
        if nHeld > 0 then
            flushHeld(t) -- a stopped commit's held row is routed at its own time
        end
    end
end
S.On("UNIT_SPELLCAST_FAILED", "player", stopped)
S.On("UNIT_SPELLCAST_FAILED_QUIET", "player", stopped) -- a refused press (no cast): its SENT commit ends
S.On("UNIT_SPELLCAST_INTERRUPTED", "player", stopped)
S.On("UNIT_SPELLCAST_CHANNEL_STOP", "player", function(api, t, unit, castGUID, spellID)
    if unit == "player" and type(spellID) == "number" then
        T.ChannelStop(spellID, t)
    end
end)

-- A spell row paid to ticket p at pass `pass` with n candidates at that pass: staged unless another candidate implies
-- a different state (divergent, T.Divergent: it stages nothing, spec §4.2), then emitted. A divergent avoid emits no
-- SPELL_MISSED (Hekili's `missable` would drop the other cast's debuff on it). A provisional payment (TENT,
-- attribution-recovery decision 48) holds its Crit or Avoided and its row until it is final (T.onFinal) or replaced.
local rerouting = false -- a displaced row re-offered (decision 48 as amended): it never teaches
local quiet = T.quiet -- per ticket: its held payment is a divergent avoid (no row at T.onFinal either)
-- `dpass` (nil: pass): the pass the tie and the divergence check read (a give-back pays at pass 1, L1304 A).
local function paySpell(p, n, pass, t, act, flag, amount, school, avoid, crit, dpass, unsure)
    local divergent, lands = false, false -- lands: only the same-ability direct-vs-tick crit diverged (landed either way)
    local dp = dpass or pass
    -- (L1917) a refusing avoid in the frames of two casts of ours goes to the latest success, as a full resist: its
    -- target writes undone and its SPELL_MISSED, no refund or onAvoid (a wrong guess costs one recast)
    local tie = avoid and n > 1 and dp == 1 and REFUSED[act] and T.Tie(p, t, act, flag, amount, school) or 0
    if tie > 0 then
        p, T.ties = tie, T.ties + 1
        mark(R.latest_success_tie)
    end
    if Rows.trace then
        Rows.trace("cast", p)
    end
    if (avoid or crit) and n > 1 and tie == 0 then
        divergent, lands = T.Divergent(p, t, dp, act, flag, amount, school, avoid)
    end
    local kk, xx, dst, at0, sch = T.kind[p], T.x[p], T.guid[p], T.at[p], T.school[p]
    crit = crit and T.ab[p] > 0 and kk ~= TICKS and kk ~= CHANNEL -- `onCrit` is a direct hit's, as `landed`: no tick's
    local held = T.PayTentative(p, t, avoid, amount, flag, n == 1 and not rerouting, pass, act, school)
    if held then
        quiet[p] = divergent and avoid
    end
    if divergent then
        T.divergent = T.divergent + 1
    elseif held then
        T.held[p] = avoid and (unsure and 3 or 2) or (crit and 1 or 0)
    elseif avoid then
        avoided(p, t, act, tie > 0, unsure)
    elseif crit then
        S.Stage(Obs.Crit, t, T.ab[p], at0, 0) -- our cast's own crit (the target's row carries the flag plain): GAP T
    end
    if not held and not avoid and (lands or not divergent) then
        landed(p, t)
    end
    L.credited[3] = L.credited[3] + 1
    if amount then -- nil: a secret crit's (route), never guessed
        L.fight.paid = L.fight.paid + amount
    end
    if not held and not (divergent and avoid) then
        local at = (kk == TICKS or kk == CHANNEL) and t or at0
        emit(kk, xx, dst, act, flag, amount or 0, at, sch > 0 and sch or school) -- 0: unknown, as Attackers' rows
    end
end

-- Swing ticket `credited` takes the row at t (LR lr, scoring reference ref, lag, runner-up `second`, theta index k): an
-- avoid held provisionally; a wound credited through a record (rage at the swing's time), provisional outside the core
-- band or when re-offered (decision 48: neither teaches the median). Allocates nothing.
local function creditSwing(credited, t, act, flag, amount, avoid, unknown, lr, ref, lag, second, k)
    local xx, at0 = T.x[credited], T.at[credited]
    local f = L.fight
    if Rows.trace then
        Rows.trace("swing", credited)
    end
    if T.told[credited] == 0 then
        f.swingsRow = f.swingsRow + 1 -- decided by its row, not by the Outcomes provider
    end
    if avoid then
        if T.told[credited] == 1 then
            f.collide = f.collide + 1 -- an avoid row credited to a told-HIT swing: a true collision or a foreign avoid
        end
        if T.state[credited] == T.ASSUMED and T.rec[credited] > 0 then -- refunded: the assumed rage comes back out
            recOpen[T.rec[credited]] = false
            S.Stage(Obs.Swing, t, xx, T.rec[credited], 6)
        end
        T.Provisional(credited, lr, act, t) -- emitted when the window closes
        L.avoids, L.avoidX, L.avoidT, L.avoidRowT = L.avoids + 1, xx, at0, t
        L.avoidRowG = act == "PARRY" and T.guid[credited] or ""
        return
    end
    local q, qT, qN, qPass = T.Release(credited) -- the swing's own row ends its claim
    if T.avoid[credited] ~= "" then
        L.avoidsBack = L.avoidsBack + 1 -- the avoid it held was someone else's after all
        if q > 0 then
            -- pass 1 even for a pass-2/3 match (the forward order): the swing's own wound settled the tie, so the
            -- payment is final now; pass 2 would only hold it TENT to its narrow band's end (a later undo), and an
            -- avoid on a FRAME ticket (the forward order's only kind) teaches nothing at any pass (teachFrom)
            mark(R.give_back)
            -- with the cast's candidates when the tie took it (L1304 A): divergent where that payment would have been
            paySpell(q, qN, 1, qT, T.avoid[credited], "", 0, 1, true, false, qPass) -- the cast's, by the tie (AS)
        end
    end
    -- a credit outside the hand's core band is provisional and never teaches the median (decision 48)
    local dc = ref == 3 and t - T.ref[credited] or lag -- the scoring reference's lag (an off hand's main reference)
    local core = T.first[credited] or lag <= SAME_FRAME or math.abs(dc - L.med[ref]) <= 2 * L.spr[ref]
    if
        core
        and not rerouting
        and not unknown
        and M.classOf(xx, amount, flag) == 1
        and second < L.THETA
        and not T.first[credited]
    then
        local d = ref == 3 and t - T.ref[credited] or lag
        if math.abs(d - L.med[ref]) < 3 * L.spr[ref] then
            M.learn(ref, d)
        end
    end
    local confirm = T.state[credited] == T.ASSUMED and T.rec[credited] > 0 -- the assumption's record becomes the credit
    local id = T.rec[credited]
    if not confirm then
        T.recNext = T.recNext % RECORDS + 1
        id = T.recNext
    end
    recT[id], recAmount[id], recFlag[id], recAt[id], recHand[id] = t, amount, flag, at0, xx
    recDst[id], recW[id], recRef[id], recK[id], recLR[id], recOpen[id] =
        T.guid[credited], T.w[credited], T.ref[credited], k, lr, true
    local dst = T.guid[credited]
    T.rec[credited] = id
    local tent =
        T.PayTentative(credited, t, false, amount, flag, second < L.THETA, (core and not rerouting) and 1 or 2, act, 1)
    L.credited[xx] = L.credited[xx] + 1
    if amount then -- nil: a secret crit's (route), never guessed
        f.paid = f.paid + amount
    end
    S.Stage(Obs.Swing, at0, xx, id, confirm and 7 or 1) -- landed (or confirmed), at the swing's time: its rage
    if flag == "CRITICAL" then
        S.Stage(Obs.Swing, t, xx, id, 3) -- the same record: a retraction takes the crit back too
    end
    -- final (pass 1: T.PayTentative): no row can displace it, so the swing is settled: its row, its crit and
    -- SwingSettled (reactions), once per swing; a TENT one at T.onFinal
    if not tent and settle(xx, at0) then
        emit(MELEE, xx, dst, act, flag, amount or 0, at0, 1)
        if flag == "CRITICAL" then
            S.Stage(Obs.Crit, t, 0, at0, 0)
        end
        S.Stage(Obs.SwingSettled, t, xx, at0, I.HitKind.WOUND)
    end
end

-- The row TENT ticket i was paid by, displaced at `now` by a narrow-band row (attribution-recovery decision 48 as
-- amended: our own row, so swaps between our tickets net to nothing), re-offered to our other open tickets on its GUID
-- through the normal passes: a spell's bands (1, then 2 and 3, the swing scoring, then 4), the swing LR, and for a wound
-- an overdue swing on timing alone (its amount class may reject it). Provisional and untaught. True when one took it.
local function reroute(i, now)
    local g, t, act, flag, amount, sch = T.guid[i], T.rowT[i], T.rowAct[i], T.rowFlag[i], T.rowAmt[i], T.rowSch[i]
    local avoid, white = act ~= "WOUND", sch == 1
    rerouting = true
    mark(R.reroute)
    local p, n, pass = T.Pick(t, g, 1, act, flag, amount, sch, avoid)
    pass = 1
    for q = 2, 3 do
        if p == 0 and avoid then
            p, n = T.Pick(t, g, q, act, flag, amount, sch, true)
            pass = q
        end
    end
    local credited, lr, ref, lag, second, k = nil, 0, 0, 0, 0, 1
    local unknown = false
    if p == 0 and white and (AVOIDS[act] or not avoid) then
        -- a secret crit's (route: amount nil) classes 0 here, so only the timing-alone pass below can take it
        credited, lr, ref, lag, second, k = M.score(t, g, amount, flag, avoid, false)
        if credited and lr < (avoid and L.THETA or L.theta[k]) then
            credited = nil
        end
        if not credited and not avoid then -- timing alone, for a swing already past its core band
            unknown = true
            credited, lr, ref, lag, second, k = M.score(t, g, amount, flag, false, true)
            if credited and (lr < L.theta[k] or now <= T.NarrowEnd(credited)) then
                credited = nil
            end
        end
        if credited and not avoid and I.Missed and I.Missed(T.x[credited], T.at[credited]) then
            credited = nil
        end
    end
    for q = 2, 4 do
        if p == 0 and not credited and (q == 4 or not avoid) then
            p, n = T.Pick(t, g, q, act, flag, amount, sch, avoid)
            pass = q
        end
    end
    if p > 0 then
        paySpell(p, n, pass, t, act, flag, amount, sch, avoid, not avoid and flag == "CRITICAL")
    elseif credited then
        creditSwing(credited, t, act, flag, amount, avoid, unknown, lr, ref, lag, second, k)
    end
    rerouting = false
    return p > 0 or credited ~= nil
end

-- A swing assumed a hit (T.Assume, attribution-recovery decision 51: a provider's HIT): staged at once as a credit
-- record the oracle can judge and a late avoid can take back (Obs.Swing c = 5).
T.onAssume = function(i, now)
    if T.kind[i] ~= MELEE then
        return -- a spell: nothing to believe; the ticket only waits as a shadow
    end
    T.recNext = T.recNext % RECORDS + 1
    local id = T.recNext
    recT[id], recAmount[id], recFlag[id], recAt[id], recHand[id] = now, 0, "", T.at[i], T.x[i]
    recDst[id], recW[id], recRef[id], recK[id], recLR[id], recOpen[id] = T.guid[i], T.w[i], T.ref[i], 1, 0, true
    T.rec[i] = id
    S.Stage(Obs.Swing, T.at[i], T.x[i], id, 5)
end

-- The expectation at a swing's lost close (decision 51 as ruled 2026-10-23: expiry EV, the parked 9b; a retry none; a
-- swing the Outcomes provider called AVOID none, providers decision 70).
T.onLost = function(i)
    if T.kind[i] == MELEE and not T.retry[i] and not T.avoidSeen[i] and T.told[i] ~= 2 then
        S.Stage(Obs.Swing, T.at[i], T.x[i], 0, 5)
    end
end

-- A TENT ticket final: what it held is staged now (attribution-recovery decision 48), at its row's time (the outcome's:
-- a reaction's window counts from it), and its row emitted (one-event-feed plan Step 1: at the ticket's anchor, a tick
-- at its own time). A swing's credit (and crit) is settled here too (its Obs.Swing came at the row).
T.onFinal = function(i)
    local t, k = T.rowT[i], T.kind[i]
    if k == MELEE then -- a landed swing (an avoid is PROV, never TENT): settled now
        if settle(T.x[i], T.at[i]) then
            emit(MELEE, T.x[i], T.guid[i], T.rowAct[i], T.rowFlag[i], T.rowAmt[i] or 0, T.at[i], 1) -- nil: secret
            if T.rowFlag[i] == "CRITICAL" then
                S.Stage(Obs.Crit, t, 0, T.at[i], 0)
            end
            S.Stage(Obs.SwingSettled, t, T.x[i], T.at[i], I.HitKind.WOUND)
        end
        return
    end
    if T.held[i] >= 2 then
        avoided(i, t, T.rowAct[i], false, T.held[i] == 3)
    elseif T.held[i] == 1 then
        S.Stage(Obs.Crit, t, T.ab[i], T.at[i], 0)
    end
    if T.held[i] < 2 and not quiet[i] then
        landed(i, t)
    end
    if not quiet[i] then
        local sch = T.school[i]
        emit(
            k,
            T.x[i],
            T.guid[i],
            T.rowAct[i],
            T.rowFlag[i],
            T.rowAmt[i] or 0, -- nil: a secret crit's (route)
            (k == TICKS or k == CHANNEL) and t or T.at[i],
            sch > 0 and sch or T.rowSch[i]
        )
    end
end

-- A TENT ticket's first row displaced: its swing credit taken back (the record's verdict closed, Resources retracts
-- with its hold), a spell's held observation dropped (Tickets clears T.held); it emitted no row (held to T.onFinal).
-- The row is then re-offered (reroute); true when one of our tickets took it (else Tickets labels it foreign).
T.onReplace = function(i, t)
    if T.kind[i] == MELEE then
        if T.rec[i] > 0 then
            recOpen[T.rec[i]] = false
            S.Stage(Obs.Swing, t, T.x[i], T.rec[i], 6)
        end
        L.credited[T.x[i]] = L.credited[T.x[i]] - 1
    else
        L.credited[3] = L.credited[3] - 1
    end
    L.fight.paid = L.fight.paid - (T.rowAmt[i] or 0) -- re-paid if reroute places it (nil: a secret crit's, unpaid)
    L.background = L.background + 1
    return reroute(i, t)
end

-- A white avoid nobody took at t on `g`: each open swing whose window holds it may have been avoided (T.onLost then
-- expects nothing). Allocates nothing.
local function avoidSeen(g, t)
    for i = 1, T.CAP do
        if
            T.state[i] == T.OPEN
            and T.kind[i] == MELEE
            and T.guid[i] == g
            and t >= T.at[i]
            and t - T.at[i] <= T.w[i]
        then
            T.avoidSeen[i] = true
        end
    end
end

-- A row of ours no ticket took (spec §3.4 step 5): an avoid or crit inside an UNMAPPED window is nobody's; else
-- foreign, teaching the background only when it is about the target (as the target-only reading did).
local function foreign(uid, t, act, flag, amount, white, avoid, unknown, school)
    if white and AVOIDS[act] then
        avoidSeen(U.GUID(uid), t)
    end
    if (avoid or flag == "CRITICAL") and T.Unmapped(t) then
        T.absorbed = T.absorbed + 1
        return
    end
    T.foreign = T.foreign + 1
    T.Foreign(uid, school, t) -- the crowd gate (Kinds.Flight)
    if act == "WOUND" and T.DueElsewhere(t, U.GUID(uid), school) then
        T.aoeOther = T.aoeOther + 1 -- a diagnostic only: routed as foreign, never a ticket, never lost
    end
    if U.IsTarget(uid, t) then
        M.background(act, amount, flag, white, avoid, unknown)
    end
end

-- The row at `t` on unit `g`, in the consumption order (spec §3.4): (1) a spell ticket's narrow band, then for an
-- avoid its widened and hard bands; a white avoid or crit a swing of ours explains is the swing's (MELEE wins a tie,
-- today's Rows.lua:458-478 order); (2) the swing LR among the swing tickets on `g`; (3) a wound's widened then hard
-- band; else nobody's. A WOUND 0 is the white
-- swing an on-next-swing strike replaced and pays nothing; a wound right after one that no ticket took is another
-- player's strike frame.
-- Pr-2 (refactor lane 9): route collects the row, then asks RULES in order; each rule is one step below, over the
-- row's candidates (the file locals here: route is never re-entered, a reroute keeps its own), and a step that
-- settles the row (pays, credits, holds or drops it) ends the walk. The order is the old branches' order, so later
-- rules still refine what earlier ones chose (the swing's tie, its refusal, Overdue): an ordered walk, not a first match.
-- The row: time, unit, its GUID, action, flag, amount (0 for a secret avoid), school; white, avoid; `secret` (the
-- amount, after a secret avoid became kind-only) and `hidden` (the facade hid what routes it).
local rT, rG, rU, rAct, rFlag, rAmt, rSch = 0, "", 0, "", "", 0, 0
local white, avoid, secret, secret0, hidden, kindOnly, crit = false, false, false, false, false, false, false
-- the spell candidate (ticket, candidates at its pass, pass, the TENT ticket a narrow-band row replaces)
local p, n, pass, replacing = 0, 0, 1, 0
-- the tie: taken from a spell (tied), that spell in its own frame (tiedP, tiedN), the swing and cast of a claim to
-- grant (frameSw, frameP, frameRule), the swing still owing its row (owed), the credited swing whose core band took the
-- avoid (held); the swing scored for the tie, its lag and band, and which branch of the tie applies (tieBranch: 0
-- none, 1 a core-band avoid, 2 a core-band crit, 3 an avoid outside the band, -1 decided)
local tied, tiedP, tiedN, frameSw, frameP, frameRule, owed, held = false, 0, 0, 0, 0, 0, 0, 0
local frameN, framePass = 1, 1 -- the claim's cast: its candidates and pass (L1304 A)
local tieScored, tieBranch, tieSw, tieLag, tieOwn = false, 0, 0, 0, false
-- the swing candidate: the LR's credit and its scoring (lr, ref, lag, second, theta index k), unknown class, and the
-- swing the LR refused a wound for (AS's reversed order)
local credited, lr, ref, lag, second, k, unknown, refused = nil, 0, 0, 0, 0, 1, false, 0

-- Registers rule `name`'s step (fn(k): true when it settled the row). Load only.
local function step(name, fn)
    RULES[R[name]][3] = fn
end

-- (L1810 F1) a secret white wound in a swing's core band: that swing landed. The avoid it holds by the tie goes back to
-- the cast (creditSwing, amount unknown); else remembered for a cast's own-frame avoid after it
step("secret_wound_landed", function(kk)
    if not hidden then
        return false
    end
    local i = secret0 and rSch == 1 and rAct == "WOUND" and type(rFlag) == "string" and secretOwner(rT, rG)
    if not i then
        return false
    end
    mark(kk)
    if T.state[i] == T.PROV then
        local h, d = T.x[i], rT - T.at[i]
        creditSwing(i, rT, rAct, rFlag, nil, false, true, math.huge, h, d, 0, M.thetaIndex(h, 4, h, d))
        return true
    end
    sAt[i], sT[i] = T.at[i], rT
    return false
end)

-- Live (owner's /vslog dump 2026-11-08, D1): the amount alone is secret (the facade passes it as nil), the action,
-- flag and school plain. An avoid routes by its kind: its amount is 0 on a plain client and no avoid path reads it.
-- A crit routes by kind, flag and school with its amount unknown (`secret`, never guessed): no band tests or learns
-- it, the swing LR scores it on timing alone, the rows it emits carry 0. A plain wound with a secret amount may be
-- WOUND 0 (the white swing an on-next-swing strike replaced; captures G 177249, DM research :72: never CRITICAL),
-- and a secret flag or school (unseen live) hides the row's kind: both only counted, as before.
step("secret_row", function(kk)
    if not hidden then
        return false
    end
    mark(kk)
    if U.IsTarget(rU, rT) then
        M.background(rAct, 0, "", false, avoid, false)
    end
    return true
end)

step("wound_zero", function(kk)
    if not secret and rAct == "WOUND" and rAmt <= 0 then
        lastW0 = rT
        mark(kk)
        return true
    end
    return false
end)

step("cast_narrow", function(kk)
    p, n = T.Pick(rT, rG, 1, rAct, rFlag, rAmt, rSch, avoid)
    if p > 0 then
        mark(kk)
    end
    return false
end)

-- a narrow-band row for a provisionally paid ticket (attribution-recovery decision 48)
step("replace_provisional", function(kk)
    if p == 0 then
        replacing = T.Replaceable(rT, rG, rAct, rFlag, rAmt, rSch, avoid)
        p, n = replacing, 1
        if p > 0 then
            mark(kk)
        end
    end
    return false
end)

-- fix A: the held row; the armed cast's own frame reads the success's time
step("held_row_at_success", function(kk)
    if p == 0 and rel > 0 then
        p, n = T.Pick(T.at[rel], rG, 1, rAct, rFlag, rAmt, rSch, avoid)
        if p > 0 then
            mark(kk)
        end
    end
    return false
end)

-- fix A: our instant's success may follow within its frame
step("hold_early_avoid", function(kk)
    if p == 0 and avoid and rel == 0 then
        local c = committed(rG)
        if c > 0 then
            hT[c], hU[c], hG[c], hAct[c], hFlag[c], hSch[c], hCast[c] = rT, rU, rG, rAct, rFlag, rSch, T.cast[c]
            hAmt[c], nHeld = not kindOnly and rAmt, nHeld + 1 -- false: secret, routed again as it came
            mark(kk)
            return true
        end
    end
    return false
end)

step("cast_avoid_wide", function(kk)
    if p == 0 and avoid then
        p, n = T.Pick(rT, rG, 2, rAct, rFlag, rAmt, rSch, true)
        pass = 2
        if p == 0 then
            p, n = T.Pick(rT, rG, 3, rAct, rFlag, rAmt, rSch, true)
            pass = 3
        end
        if p > 0 then
            mark(kk)
        end
    end
    return false
end)

-- live, a landed instant's own wound is unseen (its amount is secret, so it stays background above) and its ticket
-- stays open through its landing window: a secret avoid past its own frame is then most likely another's (secret arm,
-- 20 fights of one melee spec: 15 of 16 false refunds were past the frame, 3 of 143 right ones). Pass > 1: only after
-- cast_avoid_wide's bands.
step("secret_avoid_past_frame", function(kk)
    if kindOnly and p > 0 and pass > 1 and (T.kind[p] == X.FRAME or T.kind[p] == X.STRIKE) then
        p = 0
        mark(kk)
    end
    return false
end)

-- The tie's scoring, once per row, at the first tie rule: for a white avoid or crit a spell took, the swing that
-- explains it best and which branch of the tie applies (tieBranch).
local function scoreTie()
    if tieScored then
        return
    end
    tieScored = true
    if not (p > 0 and white and (avoid or crit)) then
        return
    end
    local sw, _, sref, slag = M.score(rT, rG, rAmt, rFlag, avoid, crit) -- a crit by its timing alone, as an avoid
    local d, h = slag, sref == 3 and 2 or sref
    -- pass order (spec §3.4 step 4): against a ticket matched only past pass 1, an off hand landing at the main
    -- swing's lag (reference 3) runs from the main swing against L.med[3]. At pass 1 the tie keeps its old test:
    -- probe U15: at pass 1 an off-hand row scored at reference 3 is still tested against its own lag and
    -- L.med[2]; the spec's pass (a) core band is reference 3's; the full fix broke a rage pack's loop gate (refused
    -- 3.0 -> 5.1)
    if sw and sref == 3 and pass > 1 then
        d, h = rT - T.ref[sw], 3
    end
    if sw and (T.first[sw] or slag <= SAME_FRAME or math.abs(d - L.med[h]) <= 2 * L.spr[h]) then
        tieBranch, tieSw, tieLag = avoid and 1 or 2, sw, slag
        tieOwn = pass == 1 and rT - T.at[p] <= SAME_FRAME
    elseif avoid and AVOIDS[rAct] then
        tieBranch = 3
    end
end

-- the swing's own wound came first: it landed, the avoid is the cast's (its class as remembered: UnitDamage may have
-- been read since)
step("swing_wound_first", function(kk)
    scoreTie()
    local sw = tieSw
    if tieBranch == 1 and tieOwn and wAt[sw] > 0 and wAt[sw] == T.at[sw] and wCls[sw] > 0 then -- 0: none remembered
        tieBranch = -1
        local h, wl = T.x[sw], wT[sw] - T.at[sw]
        local wk = M.thetaIndex(h, wCls[sw], h, wl)
        mark(kk)
        creditSwing(sw, wT[sw], "WOUND", wFlag[sw], wAmt[sw], false, false, math.huge, h, wl, 0, wk)
        wAt[sw] = 0
    end
    return false
end)

-- (L1810 F1) its secret wound came first: the cast's avoid (a wound stamped at the cast's own success, the cast
-- taking a wound of that school, with this avoid a frame later, was the cast's own hit: the tie keeps the avoid on the
-- swing, the owner ruling 2026-10-24)
step("swing_secret_first", function(kk)
    local sw = tieSw
    if
        tieBranch == 1
        and tieOwn
        and sAt[sw] == T.at[sw]
        and not (sT[sw] == T.at[p] and rT > T.at[p] and I.Kinds.Accepts(p, "WOUND", rFlag, nil, rSch, false))
    then
        tieBranch = -1
        sAt[sw] = -1
        mark(kk)
    end
    return false
end)

step("swing_wins_tie", function(kk)
    if tieBranch == 1 then
        tieBranch = -1
        -- a row in the spell's own frame (pass 1) tied only by the swing's frame (not its first swing's window, not
        -- its core band): the spell's again if the swing refuses it
        if pass == 1 and not T.first[tieSw] and tieLag <= SAME_FRAME then
            tiedP, tiedN = p, n
        end
        if tieOwn then -- the cast's own frame: its again if the swing lands
            frameSw, frameP, frameRule, frameN, framePass = tieSw, p, kk, n, pass
        end
        p, tied = 0, true -- the swing's (MELEE wins the tie): the LR below takes it, the spell keeps its effects
        mark(kk)
    end
    return false
end)

step("tie_crit_not_cast", function(kk)
    if tieBranch == 2 then
        tieBranch = -1
        crit = false
        mark(kk)
    end
    return false
end)

-- (L1793) a swing credited provisionally (TENT) whose core band holds this avoid: the swing's own row (decision 48's
-- narrow band) replaces that credit below, as the tie, and no other swing's score takes it; a credit a verdict or a
-- spend fixed is no longer replaceable: the row stays the cast's
step("credit_core_band", function(kk)
    if tieBranch ~= 3 then
        return false
    end
    local r = M.Replaceable(rT, rG, rAmt, rFlag, true, false)
    if r and pass == 1 and rT == T.at[p] then
        r = nil -- (L1810) an avoid stamped at the cast's own success stays the cast's
    end
    if r and T.rec[r] > 0 and I.CreditFixed and I.CreditFixed(T.rec[r]) then
        T.Final(r, rT)
        r = nil
    end
    if r then
        tieBranch = -1
        if pass == 1 then
            tiedP, tiedN = p, n
            if rT - T.at[p] <= SAME_FRAME then
                frameSw, frameP, frameRule, frameN, framePass = r, p, kk, n, pass
            end
        end
        p, tied, held = 0, true, r
        mark(kk)
    end
    return false
end)

-- the forward order (L629, L1793): past the cast's own frame, a swing of ours that still owes its row (from before
-- the cast: resolved first; from after it: L1793, our instants' own rows come in their frame) takes the avoid, held on
-- the oldest such swing, whatever its lag (the LR's weakest claim, 0: its own wound takes it back for the cast), never
-- the cast's while one waits (a swing's avoid act only; inside an unmapped success's window the excuse below takes it
-- as nobody's).
-- shortcut: the give-back needs the cast's ticket still open (creditSwing), so a true late avoid of the cast whose
-- swing lands after the cast's window is never refunded (est low, the safe side; live avoids are secret and never reach
-- here); upgrade if a plain client shows cast avoids past their frame
step("swing_owes_row", function(kk)
    if tieBranch == 3 and pass > 1 and T.kind[p] == X.FRAME and not T.Unmapped(rT) then
        tieBranch = -1
        owed = owedSwing(rT, rG)
        if owed > 0 then
            frameSw, frameP, p, tied, frameRule, frameN, framePass = owed, p, 0, true, kk, n, pass
            credited, lr, ref, lag, second = owed, 0, T.x[owed], rT - T.at[owed], 0
            mark(kk)
        end
    end
    return false
end)

step("swing_score", function(kk)
    if
        owed == 0
        and held == 0
        and p == 0
        and white
        and (AVOIDS[rAct] or not avoid)
        and not (not avoid and rT - lastW0 <= SAME_FRAME)
    then
        if not avoid then
            local _, maxMain = VS.Stat("UnitDamage")
            local form = Plain(I.api, I.api.GetShapeshiftForm()) -- secret: Plain; plain in combat (Facade's stance row)
            unknown = secret or maxMain <= 0 or form ~= I.damageForm -- a secret crit: its timing alone
        end
        credited, lr, ref, lag, second, k = M.score(rT, rG, rAmt, rFlag, avoid, unknown)
        if credited and lr < (avoid and L.THETA or L.theta[k]) then
            refused = (not avoid and lr >= 1) and credited or 0 -- still more likely ours than the background's
            credited = nil
        elseif credited and not avoid and I.Missed and I.Missed(T.x[credited], T.at[credited]) then
            -- the veto: that swing gave no rage (its usability answers since it showed), so this wound is another's
            L.oracle.vetoed, L.vetoX, L.vetoAt = L.oracle.vetoed + 1, T.x[credited], T.at[credited]
            credited = nil
        elseif credited and unknown and T.x[credited] == 1 and lag < YOUNG then
            -- nobody's, at once: no later rule offers it to a cast or gives back an avoid the swing holds; the swing still
            -- owes its own row. Not in M.LR: the cast's tie (scoreTie) reads that score too
            credited = nil
            return RULES[R.foreign][3](R.foreign)
        end
        if credited then
            mark(kk)
        end
    end
    return false
end)

step("swing_replaces_credit", function(kk)
    if p == 0 and not credited and white and (AVOIDS[rAct] or not avoid) then
        local r = held > 0 and held or M.Replaceable(rT, rG, rAmt, rFlag, avoid, unknown)
        if r and T.rec[r] > 0 and I.CreditFixed and I.CreditFixed(T.rec[r]) then
            T.Final(r, rT) -- a verdict or a spend measured its rage: no longer replaceable (spec §2.3)
            r = nil
        end
        if r then -- the swing's own row in its core band replaces a provisional credit (decision 48)
            T.Replace(r, rT)
            local h, rf = T.x[r], T.ref[r]
            lag = rT - T.at[r]
            -- the band that matched: the hand's own, else an off hand's main reference (creditSwing's core: final)
            local rr = (rf > 0 and math.abs(lag - L.med[h]) > 2 * L.spr[h]) and 3 or h
            credited, lr, ref, second = r, math.huge, rr, 0
            k = M.thetaIndex(h, (avoid or unknown) and 4 or M.classOf(h, rAmt, rFlag), rr, rr == 3 and rT - rf or lag)
            mark(kk)
        end
    end
    return false
end)

step("tie_holder_wound", function(kk)
    if p == 0 and not credited and white and not avoid then -- secret: a crit's (hidden wounds ended at secret_row)
        local i, ki = tieHolder(rT, rG, rAmt, rFlag, secret, unknown)
        if i then -- its own wound: the avoid it held by the tie was the cast's
            lag = rT - T.at[i]
            credited, lr, ref, second, k = i, math.huge, T.x[i], 0, ki
            mark(kk)
        end
    end
    return false
end)

step("cast_wound_wide", function(kk)
    if p == 0 and not credited and not avoid then
        p, n = T.Pick(rT, rG, 2, rAct, rFlag, rAmt, rSch, false)
        pass = 2
        if p == 0 then
            p, n = T.Pick(rT, rG, 3, rAct, rFlag, rAmt, rSch, false)
            pass = 3
        end
        if p > 0 then
            mark(kk)
        end
    end
    return false
end)

-- the swing had first claim and refused a same-frame tie: the row is the spell's again, at once (its refund and undo
-- fire through Obs.Avoided); pass (d) below still never hands a tied avoid back (owner ruling 2026-10-24)
step("tie_refused", function(kk)
    if tied and not credited and tiedP > 0 then
        p, n, pass = tiedP, tiedN, 1
        mark(kk)
    end
    return false
end)

-- pass (d), Overdue (attribution-recovery decision 46 as amended): after every band and the melee scoring, the oldest
-- spell ticket of the queue past its expected tolerance whose hard window holds the row (late, never early). No swing
-- is Overdue: only a provider's HIT is ASSUMED, from its swing on, so it would take every other player's white row in
-- its window (providers fix round 1); its own row reaches it through the LR.
step("overdue", function(kk)
    if p == 0 and not credited and not tied then
        p, n = T.Pick(rT, rG, 4, rAct, rFlag, rAmt, rSch, avoid)
        pass = 4
        if p > 0 then
            mark(kk)
        end
    end
    return false
end)

-- AS (ledger L80, L629): a white wound for the open cast whose own-frame avoid the tie gave a swing of ours is that
-- swing's own (its hand's class; in its core band in the cast's frame, past the frame anywhere in its window): the
-- swing landed, so the avoid goes back to the cast (creditSwing)
step("tied_wound", function(kk)
    if p > 0 and white and not avoid and not secret then
        local i = tiedTo(p, rT, rG, rAmt, rFlag, pass == 1)
        if i then
            local h = T.x[i]
            p, credited, lr, ref, lag, second = 0, i, math.huge, h, rT - T.at[i], 0
            k = M.thetaIndex(h, M.classOf(h, rAmt, rFlag), h, lag)
            mark(kk)
        end
    end
    return false
end)

-- past p's own frame, inside an unmapped success's window: nobody's, and p's expiry is not a lost row (it may have
-- been this one). A FLIGHT's widened and hard bands are its own landing, not past it (spec §3.4 5).
step("unmapped_excuse", function(kk)
    if p > 0 and (avoid or crit) and pass > 1 and T.kind[p] ~= X.FLIGHT and T.Unmapped(rT) then
        T.absorbed, T.excused[p] = T.absorbed + 1, true
        mark(kk)
        if white and AVOIDS[rAct] then
            avoidSeen(rG, rT)
        end
        return true
    end
    return false
end)

step("pay_cast", function(kk)
    if p > 0 then
        if replacing > 0 and p == replacing then
            T.Replace(p, rT)
        end
        mark(kk)
        -- a held row the cast took at its success: paid there, never before the cast's own write
        local at = rel > 0 and rT < T.at[p] and T.at[p] or rT
        paySpell(p, n, pass, at, rAct, rFlag, rAmt, rSch, avoid, crit, nil, avoid and tiedP > 0) -- tie_refused's
        return true
    end
    return false
end)

-- in its core band and amount classes, the swing's own if a cast's own avoid follows; never an unknown-class wound
-- (form mismatch): the credit would teach from it
step("wound_remembered", function(kk)
    if not credited and refused > 0 and not unknown then
        local h = T.x[refused]
        local cls = M.classOf(h, rAmt, rFlag)
        if math.abs(rT - T.at[refused] - L.med[h]) <= 2 * L.spr[h] and cls > 0 then
            wT[refused], wAmt[refused], wFlag[refused], wAt[refused], wCls[refused] =
                rT, rAmt, rFlag, T.at[refused], cls
            mark(kk)
        end
    end
    return false
end)

step("foreign", function(kk)
    if not credited then
        mark(kk)
        foreign(rU, rT, rAct, rFlag, rAmt, white, avoid, unknown, rSch)
        return true
    end
    return false
end)

step("credit_swing", function(kk)
    if avoid and credited == frameSw then
        -- a held row (fix A) is paid back at its cast's success, never before the cast's own write
        T.Hold(credited, frameP, rT < T.at[frameP] and T.at[frameP] or rT, frameRule, frameN, framePass)
    end
    mark(kk)
    creditSwing(credited, rT, rAct, rFlag, rAmt, avoid, unknown, lr, ref, lag, second, k)
    return true
end)

local STEPS = R.credit_swing -- route's rules; the later ones decide outside its walk
local FN = {}
for kk = 1, STEPS do
    FN[kk] = assert(RULES[kk][3], RULES[kk][1])
end

-- NOT re-entrant: the walk's state above is file-level, so a nested route would overwrite the outer row's. Today
-- route runs only from U.OnRow (the UNIT_COMBAT handler) and release (SUCCEEDED, stopped, OnTick, REGEN_ENABLED), and
-- no step fires an event synchronously (S.Stage queues until S.Flush, L.Emit queues its row). A new caller or hook
-- must keep that. No guard flag: a step's Lua error would leave it set and refuse every later row.
local function route(t, g, uid, act, flag, amount, school)
    if act ~= "WOUND" and not MISSES[act] then
        return 0
    end
    M.advance(t)
    if Rows.trace then
        Rows.trace("row", t, act)
    end
    rT, rG, rU, rAct, rFlag, rSch = t, g, uid, act, flag, school
    white, avoid = school == 1, act ~= "WOUND"
    secret0 = type(amount) ~= "number"
    hidden = type(flag) ~= "string" or type(school) ~= "number" or (secret0 and not avoid and flag ~= "CRITICAL")
    kindOnly = secret0 and avoid -- an avoid with a secret amount: its own frame only on an instant (hold_early_avoid)
    rAmt, secret = amount, secret0
    if kindOnly then
        rAmt, secret = 0, false
    end
    crit = not avoid and flag == "CRITICAL"
    p, n, pass, replacing = 0, 0, 1, 0
    tied, tiedP, tiedN, frameSw, frameP, frameRule, owed, held = false, 0, 0, 0, 0, 0, 0, 0
    frameN, framePass = 1, 1
    tieScored, tieBranch, tieSw, tieLag, tieOwn = false, 0, 0, 0, false
    credited, lr, ref, lag, second, k, unknown, refused = nil, 0, 0, 0, 0, 1, false, 0
    for kk = 1, STEPS do
        if FN[kk](kk) then
            return kk
        end
    end
    return 0
end

release = function(i, early)
    local t = hT[i]
    hT[i], nHeld, rel = 0, nHeld - 1, early and i or -1
    route(t, hG[i], hU[i], hAct[i], hFlag[i], hAmt[i] or nil, hSch[i])
    rel = 0
end

-- (providers decision 73, count-only per the owner 2026-10-23) A row is routed at once; RowOwner is asked ROW_DELAY
-- later for the audit only: FOREIGN counts `foreignByMeter` (and `disagree` when a ticket took the row), OURS on a row
-- no ticket took counts `ownUnclaimed`. With ROW_DELAY 0 (Default) nothing is queued or asked. Preallocated.
-- shortcut: "a ticket took the row" is read as T.foreign and T.absorbed unchanged by its routing (a reroute can bump
-- T.foreign from another path), so `disagree` and `ownUnclaimed` are approximate; exact needs route() to return it.
local ASK = 32
local aT, aU, aS, aM, aA, aOurs = {}, {}, {}, {}, {}, {}
for k = 1, ASK do
    aT[k], aU[k], aS[k], aM[k], aA[k], aOurs[k] = 0, 0, 0, 0, "", false
end
local aHead, aN = 0, 0
-- The fight's providers audit (Snapshot's `providers` lines): the swings the provider told (HIT/AVOID/unanswered) or a
-- row decided, avoid rows credited to a told-HIT swing (`collide`: the meter's collisions plus other players' avoids
-- the scoring gave to our swing), the amounts our tickets were paid.
L.fight = {
    ownUnclaimed = 0,
    foreignByMeter = 0,
    disagree = 0,
    overflow = 0,
    swingsTick = 0,
    swingsAvoid = 0,
    swingsRow = 0,
    swingsUnknown = 0,
    collide = 0,
    paid = 0,
}

local function ask(now)
    local P, f = I.outcomes, L.fight
    while aN > 0 do
        local k = (aHead - aN) % ASK + 1
        if now < aT[k] + P.ROW_DELAY then
            return
        end
        aN = aN - 1
        local owner = P.RowOwner(aT[k], aU[k], aS[k], aM[k], aA[k], now)
        if owner == I.FOREIGN then
            f.foreignByMeter = f.foreignByMeter + 1
            if aOurs[k] then
                f.disagree = f.disagree + 1
            end
        elseif owner == I.OURS and not aOurs[k] then
            f.ownUnclaimed = f.ownUnclaimed + 1
        end
    end
end

U.OnRow(function(t, g, uid, act, flag, amount, school)
    local f0, a0 = T.foreign, T.absorbed
    rel = 0
    route(t, g, uid, act, flag, amount, school)
    -- a secret amount (live) is never asked about: RowOwner matches the meter by amount
    if I.outcomes.ROW_DELAY > 0 and (act == "WOUND" or MISSES[act]) and type(amount) == "number" then
        if type(school) == "number" and (amount > 0 or act ~= "WOUND") then
            if aN >= ASK then -- full: the oldest goes unasked (counted)
                aN, L.fight.overflow = aN - 1, L.fight.overflow + 1
            end
            aHead, aN = aHead % ASK + 1, aN + 1
            aT[aHead], aU[aHead], aS[aHead], aM[aHead], aA[aHead] = t, uid, school, amount, act
            aOurs[aHead] = T.foreign == f0 and T.absorbed == a0
        end
    end
end)

--- (harness design §2.2) The verdict on credit record `id` from a usability answer at t (`ok`: usable, false: short,
--- nil: not usable for another reason; `firm`: the credit's floor reached the cost), asked by Families/Resources.lua:
--- nil before ORACLE_MIN after the swing or on a nil `ok` (no verdict yet), false once one landing lag (the hand's
--- learned median) has passed since the wound or when the record is closed, true when judged. Usable confirms it (theta
--- of its class / 1.1). Short and firm retracts it (theta x 1.5): its swing is pending again inside its window on a
--- unit still held (the belief's rage model only: the re-open settles nothing twice, `settle`), and its wound counts
--- as background. No row: the core keeps the landed SWING_DAMAGE (one-event-feed plan §2.4, owner 2026-11-04; was a
--- second SWING_MISSED, decision D9). Short and soft labels it at half weight (x 1.22). Allocates nothing.
function I.CreditVerdict(id, ok, t, firm)
    if not recOpen[id] then
        return false
    end
    if t - recAt[id] < L.ORACLE_MIN - 1e-6 then -- (a float sum of the two may fall a ulp short)
        return nil
    end
    if t - recT[id] > L.med[recHand[id] == 2 and 2 or 1] then
        recOpen[id] = false
        return false -- past its window: no verdict
    elseif ok == nil then
        return nil -- a NOT answer (no rung): no verdict yet, the record stays open
    end
    recOpen[id] = false
    local o, th, k = L.oracle, L.theta, recK[id]
    o.judged = o.judged + 1
    if ok then
        o.confirmed = o.confirmed + 1
        th[k] = th[k] / 1.1 > L.THETA_MIN and th[k] / 1.1 or L.THETA_MIN
    elseif firm then
        o.retracted = o.retracted + 1
        th[k] = th[k] * 1.5 < L.THETA_MAX and th[k] * 1.5 or L.THETA_MAX
        local hand, at = recHand[id], recAt[id]
        if t - at <= recW[id] and U.Find(recDst[id]) > 0 then
            T.OpenSwing(at, hand, recDst[id], recW[id], recRef[id], false, true)
        end
        L.background = L.background + 1
    else
        o.soft = o.soft + 1
        th[k] = th[k] * 1.22 < L.THETA_MAX and th[k] * 1.22 or L.THETA_MAX
    end
    return true
end

-- Closes the windows at `now` (each swing's row at its own time). Every OnUpdate. Allocates nothing.
L.OnTick(function(now)
    if nHeld > 0 then
        flushHeld(now)
    end
    M.advance(now)
    T.Decide(now) -- the Outcomes provider's swing answers (providers decision 70)
    T.Expire(now)
    if aN > 0 then
        ask(now)
    end
end)

-- Combat end: nothing open survives into the next pull; the background and the lags are kept (decision D6). A
-- provider swap asked for in combat applies now (I.SetProviders).
S.On("PLAYER_REGEN_ENABLED", nil, function(api, t)
    if nHeld > 0 then
        flushHeld(math.huge)
    end
    M.advance(t)
    if aN > 0 then
        ask(math.huge)
    end
    T.EndCombat(t)
    fresh = false
    I.ApplyProviders(t)
end)

-- A pull: the providers audit's counters start again.
S.On("PLAYER_REGEN_DISABLED", nil, function()
    local f = L.fight
    f.ownUnclaimed, f.foreignByMeter, f.disagree, f.overflow, aN = 0, 0, 0, 0, 0
    f.swingsTick, f.swingsAvoid, f.swingsRow, f.swingsUnknown, f.collide, f.paid = 0, 0, 0, 0, 0, 0
end)

--- Snapshot's lines (allocates; debugging only): the credits and the background, the learned lags (ms) and the
--- background rates (per second); the oracle's counts.
I.OnSnapshot(function(out)
    local c, med, spr, o = L.credited, L.med, L.spr, L.oracle
    out[#out + 1] = string.format(
        "rows credited main=%d off=%d cast=%d background=%d avoidsBack=%d lag main=%.0f/%.0f off=%.0f/%.0f ref=%.0f/%.0f lambda exact=%.2f/%.2f avoid=%.2f",
        c[1],
        c[2],
        c[3],
        L.background,
        L.avoidsBack,
        med[1] * 1000,
        spr[1] * 1000,
        med[2] * 1000,
        spr[2] * 1000,
        med[3] * 1000,
        spr[3] * 1000,
        M.lambda(1),
        M.lambda(4),
        M.lambda(7)
    )
    out[#out + 1] = string.format(
        "rows oracle judged=%d confirmed=%d retracted=%d soft=%d vetoed=%d",
        o.judged,
        o.confirmed,
        o.retracted,
        o.soft,
        o.vetoed
    )
    -- the providers audit (providers spec §4.3), two lines so each stays under 255 characters for VSCopy
    local f, a = L.fight, I.outcomes.Audit()
    local pn, pe = I.PinError()
    local e = I.presenceEdges
    out[#out + 1] = string.format(
        "providers outcomes=%s presence=%s swings tick=%d/%d row=%d unknown=%d muted=%d ownUnclaimed=%d foreignByMeter=%d",
        I.outcomes.name,
        I.presence and I.presence.name or "-",
        f.swingsTick,
        f.swingsAvoid,
        f.swingsRow,
        f.swingsUnknown,
        I.outcomes.muted or 0,
        f.ownUnclaimed,
        f.foreignByMeter
    )
    out[#out + 1] = string.format(
        "providers paid=%d meter=%s pins=%d pinErr=%.1f edges up=%d down=%d collide=%d disagree=%d",
        f.paid,
        a and tostring(a.done) or "-",
        pn,
        pn > 0 and pe / pn or 0,
        e and e.up or 0,
        e and e.down or 0,
        f.collide,
        f.disagree
    )
end)
