-- Game/State/Families/Swing.lua
-- The swing family (spec §6.4) and melee haste (§6.5): per hand an anchor and a speed; the next swing is
-- anchorT + k x speed. Anchors carry weights: PLAYER_SWING 1.0, a paired rage step 0.5, combat start 0.3; conf is the
-- anchor's weight falling linearly to 0 over SWING_DECAY. The observed swing duration is the hasted speed; melee
-- haste is observed out of combat and modelled in combat as the base speed / the observed duration.
-- Hand 3 is the ranged hand (class-completion C7): its speed is UnitRangedDamage's out of combat or a swingType 2
-- duration; it anchors at a swingType 2 PLAYER_SWING or at the cast success of an ability declaring `rangedSwing` (the
-- ranged auto attack, content's), both weight 1; no rage step pairs with it and combat start does not anchor it.
-- Ported from Taco Dog Forever, src/TacoDogForever/Model/Belief/Swing.lua (weights :54, confAt :181-188, after
-- :196-205, Applier Swing :602, Listener PowerTick :656, CombatStart :710, CombatEnd :723) and Belief/Player.lua
-- (Applier Haste :130).
-- Two writers, one fact: the core moves its own clock (state.swings) from the same events (Engine/Sim/Events.lua,
-- PLAYER_SWING); a rule added here belongs there too. One owner would need new slots over the border.

local _, ns = ...
local VS, I = ns.VirtualState, ns.VirtualStateInternal
local Obs = VS.Obs
local floor = math.floor

local W_SWING, W_PAIR, W_COMBAT = 1, 0.5, 0.3

local anchorT, speed, base, last, w0, confAt =
    { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 }
local prevTick = { 0, 0, 0 }
-- Scoped state (refactor Pr-10): per hand, reset at a build and (the clock's anchors only) at combat end.
I.Scope(anchorT, 0, "swing.build", "swing.combat")
I.Scope(w0, 0, "swing.build", "swing.combat")
I.Scope(prevTick, 0, "swing.build", "swing.combat")
I.Scope(last, 0, "swing.build")
local HAND = { "main", "off", "ranged" }
local swingRec, speedRec, haste = {}, {}, nil
-- Parry haste (parry-haste spec decision 59): the main hand's pull and the swing it was taken from (VS.SwingPull)
local pull, pullFrom = 0, 0
local mainFrom = 0 -- the main hand's clock: its last swing, or a later cast that restarted it
I.haste0 = 1

I.OnBuild(function(def, now)
    for h = 1, 3 do
        I.Reset("swing.build", h) -- the old set's clock; Sources/Swing.lua re-reads speeds
        swingRec[h] = I.NewBelief("swing " .. HAND[h])
        speedRec[h] = I.NewBelief("swing speed " .. HAND[h])
        I.Sample(speedRec[h], "default", h == 1 and 2 or 0, now, 0)
        if speed[h] == 0 and h == 1 then
            speed[h] = 2
        end
    end
    haste = I.NewBelief("haste melee")
    pull, pullFrom, mainFrom = 0, 0, 0
    I.Sample(haste, "default", 1, now, 0)
end)

--- The believed speed of hand h (seconds; 0: no weapon). Allocates nothing.
function I.SwingSpeedEst(h)
    return speed[h]
end

local function anchor(h, t, w)
    anchorT[h], w0[h], confAt[h] = t, w, t
end

I.On(Obs.Swing, function(o, t)
    local h, c = o.a, o.c
    if h ~= 1 and h ~= 2 and h ~= 3 then
        return
    end
    if c == 4 then -- PLAYER_SWING, landed or not (c = 1, landed, is the resources family's)
        anchor(h, o.t, W_SWING)
        last[h] = o.t
        if h == 1 then
            mainFrom = o.t
        end
        if o.b > 0 then
            speed[h] = o.b
            I.Sample(speedRec[h], "observed", o.b, t, Obs.Swing)
            if h == 1 and base[1] > 0 and I.inCombat then
                I.haste0 = base[1] / o.b -- nonzero: o.b > 0 checked
                I.Sample(haste, "modelled", I.haste0, t, Obs.Swing)
            end
        end
        I.Sample(swingRec[h], "observed", o.t + speed[h], t, Obs.Swing)
    elseif c == 0 then
        speed[h] = o.b
        I.Sample(speedRec[h], "observed", o.b, t, Obs.Swing)
    elseif c == 2 then
        base[h] = o.b
    end
end)

-- A cast that restarts the melee swing (the ability's `restartsSwing`; the evidence is beside each declaration): from
-- its success the main hand waits a whole swing, the off hand half of one (wowsims EV-0334). `last` stays: no swing
-- went out. Out of combat the combat start is the anchor. The core does the same (Engine/Sim/Events.lua).
local function restart(obj, o, t)
    local r = obj.restartsSwing
    if type(r) == "function" then
        r = I.Eval(r, t) -- a raise: nil, no restart
    end
    -- "cast": only one that took time (Families/Now.lua clears its start after this)
    if not r or not I.inCombat or (r == "cast" and I.ab.castStartT[o.a] == 0) then
        return
    end
    anchor(1, o.t, W_SWING)
    pull, pullFrom, mainFrom = 0, 0, o.t
    I.Sample(swingRec[1], "modelled", o.t + speed[1], t, Obs.CastSuccess)
    if speed[2] > 0 then
        anchor(2, o.t - speed[2] / 2, W_SWING)
        I.Sample(swingRec[2], "modelled", o.t + speed[2] / 2, t, Obs.CastSuccess)
    end
end

-- The ranged auto attack's own success is its shot (live 2026-12-15: 25 of 25, beside its swingType 2).
I.On(Obs.CastSuccess, function(o, t)
    local obj = I.ab.obj[o.a]
    if not obj.rangedSwing then
        restart(obj, o, t)
        return
    end
    anchor(3, o.t, W_SWING)
    last[3] = o.t
    I.Sample(swingRec[3], "modelled", o.t + speed[3], t, Obs.CastSuccess)
end)

I.On(Obs.Haste, function(o, t)
    if o.c == 1 and o.b > 0 then
        I.haste0 = o.b
        I.Sample(haste, "observed", o.b, t, Obs.Haste)
    end
end)

-- The first predicted swing strictly after t (TDF after()). The caller checks speed > 0.
local function after(h, t)
    local sp, at = speed[h], anchorT[h]
    local p = at + (floor((t - at) / sp) + 1) * sp -- nonzero: callers check speed > 0
    if p <= t then
        p = p + sp
    elseif p - sp > t then
        p = p - sp
    end
    return p
end

--- A `swingHaste` aura's gain (f, its multiplier) or fall (1 / f) at t (Families/Auras.lua, aura audit C5): each
--- hand's swing in flight lands after (its time left) / f and the speed is speed / f, as the client rescales a running
--- swing; the next PLAYER_SWING's duration is then the hasted one as observed. shortcut: one multiplier for every hand
--- (an aura that hastes melee and ranged alike); a per-hand table when a pack needs one. The melee haste moves by f too
--- (L967 3c): the simulation rebuilds the base speed as speed x haste (Engine/Sim/State.lua swingBase), which must
--- stay the base. Allocates nothing.
function I.SwingHaste(f, t)
    I.haste0 = I.haste0 * f
    I.Sample(haste, "modelled", I.haste0, t, 0)
    for h = 1, 3 do
        local sp = speed[h]
        if sp > 0 then
            local nsp = sp / f -- nonzero: the caller passes f > 0
            if anchorT[h] > 0 then
                anchorT[h] = t + (after(h, t) - t) / f - nsp -- after() then answers t + left / f
                I.Sample(swingRec[h], "modelled", anchorT[h] + nsp, t, 0)
            end
            speed[h] = nsp
            I.Sample(speedRec[h], "modelled", nsp, t, 0)
        end
    end
end

-- Our parry (Obs.PlayerHit a = PARRY): the main hand's pending swing comes early by L.ParryPull; the anchor moves, so
-- every later predicted swing does until the next PLAYER_SWING re-anchors. The pull is kept with the swing it was taken
-- from (VS.SwingPull), and restarts when a parry comes after a newer swing. Off hand never. Allocates nothing.
I.On(Obs.PlayerHit, function(o, t)
    if o.a ~= I.HitKind.PARRY or not I.inCombat or anchorT[1] <= 0 or speed[1] <= 0 then
        return
    end
    -- I.Log at call time: Events/CombatLog.lua loads after the families
    local x = I.Log.ParryPull(after(1, o.t) - o.t, speed[1])
    if x <= 0 then
        return
    end
    if pullFrom ~= mainFrom then
        pull, pullFrom = 0, mainFrom
    end
    anchorT[1], pull = anchorT[1] - x, pull + x
    I.Sample(swingRec[1], "modelled", after(1, o.t), t, Obs.PlayerHit)
end)

-- A paired rage step (spec §6.4): a PowerTick of a swing-paid resource that no PLAYER_SWING and no own cast
-- explains is a landed swing when it falls one swing after the previous such tick (a pair: anchor at weight 0.5 when
-- the clock is weaker) or on a predicted swing (a confirmation: the clock re-anchors there).
local OWN_TICK = I.Lat.lag("own.tick") -- TDF Belief.OWN_TICK: a tick this close to our cast is the cast's own change

I.On(Obs.PowerTick, function(o, t)
    local h = I.res.swing[o.a]
    if not h or h == 0 or speed[h] <= 0 then
        return
    end
    local x = o.t
    if x - last[h] <= I.SWING_TOL or x - I.lastCastT <= OWN_TICK then
        return
    end
    local sp = speed[h]
    if anchorT[h] > 0 then
        local p = after(h, x - I.SWING_TOL)
        if p - x <= I.SWING_TOL and x - p <= I.SWING_TOL then
            anchorT[h], confAt[h] = x, x
            if w0[h] < W_PAIR then
                w0[h] = W_PAIR
            end
            I.Sample(swingRec[h], "modelled", x + sp, t, Obs.PowerTick)
            prevTick[h] = x
            return
        end
    end
    local gap = x - prevTick[h] - sp
    if prevTick[h] > 0 and gap <= I.SWING_TOL and gap >= -I.SWING_TOL then
        local age = x - confAt[h]
        local c = w0[h] * (1 - age / I.SWING_DECAY) -- nonzero: SWING_DECAY is a constant
        if anchorT[h] == 0 or c < W_PAIR then
            anchor(h, x, W_PAIR)
            I.Sample(swingRec[h], "modelled", x + sp, t, Obs.PowerTick)
        end
    end
    prevTick[h] = x
end)

I.On(Obs.CombatStart, function(o, t)
    for h = 1, 2 do
        if speed[h] > 0 and w0[h] < W_COMBAT then
            anchor(h, o.t, W_COMBAT)
            I.Sample(swingRec[h], "modelled", o.t + speed[h], t, Obs.CombatStart)
        end
    end
end)

I.On(Obs.CombatEnd, function()
    for h = 1, 3 do
        I.Reset("swing.combat", h)
    end
    pull, pullFrom = 0, 0
end)

--- (spec §3.2) The next swing of hand 1 (main), 2 (off) or 3 (ranged) after now.
function VS.Swing(hand, now)
    local rec = swingRec[hand]
    if not rec then
        return I.UNKNOWN
    end
    if speed[hand] > 0 and anchorT[hand] > 0 then
        local p = after(hand, now)
        rec.est, rec.lo, rec.hi = p, p, p
        local age = now - confAt[hand]
        local f = age <= 0 and 1 or 1 - age / I.SWING_DECAY -- nonzero: SWING_DECAY is a constant
        rec.conf = f > 0 and w0[hand] * f or 0
    else
        rec.est, rec.lo, rec.hi, rec.conf = 0, 0, 0, 0
    end
    return rec
end

--- (spec §3.2) The believed swing speed of a hand (seconds): PLAYER_SWING durations and out-of-combat reads.
function VS.SwingSpeed(hand, now)
    local rec = speedRec[hand]
    if not rec then
        return I.UNKNOWN
    end
    local s = speed[hand]
    rec.est, rec.lo, rec.hi = s, s, s
    I.AgeConf(rec, now)
    return rec
end

--- (spec §3.1) The absolute time of the last observed swing of a hand, 0 when none.
function VS.LastSwing(hand)
    return last[hand] or 0
end

--- (parry-haste spec decision 59) The parry-haste pull of the main hand's next swing (seconds) and the time of the swing
--- it was taken from (its time, or the cast's that restarted it later): a reader applies it only to that swing. 0, 0 for hands 2 and 3,
--- before a parry and after combat end. Allocates nothing.
function VS.SwingPull(hand)
    if hand ~= 1 then
        return 0, 0
    end
    return pull, pullFrom
end

--- (spec §3.1) The unhasted base speed of a hand (seconds) from the last plain out-of-combat read, 0 before one.
--- Allocates nothing.
function VS.SwingBase(hand)
    return base[hand] or 0
end

--- (spec §3.2) The melee haste multiplier.
function VS.Haste(now)
    if not haste then
        return I.UNKNOWN
    end
    haste.est, haste.lo, haste.hi = I.haste0, I.haste0, I.haste0
    I.AgeConf(haste, now)
    return haste
end

I.OnSnapshot(function(out, now)
    for h = 1, 3 do
        VS.Swing(h, now)
        VS.SwingSpeed(h, now)
        out[#out + 1] = string.format(
            "hand %d anchor=%.2f speed=%.3f base=%.3f last=%.2f weight=%.1f",
            h,
            anchorT[h],
            speed[h],
            base[h],
            last[h],
            w0[h]
        )
    end
    VS.Haste(now)
end)
