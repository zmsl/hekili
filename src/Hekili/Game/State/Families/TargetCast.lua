-- Game/State/Families/TargetCast.lua
-- The target's cast (spec §6.8): `TargetCast` observations by castBarID (plain on the target; its spellID and times
-- are secret). A start sets the start; its end event (a stop, an interrupt, a FAILED of its bar) or a new castBarID
-- ends it, else I.TARGET_CAST_CAP after its start; the interruptible events set the flag. Conf as an aura.
-- Ported from Taco Dog Forever, src/TacoDogForever/Model/Belief/Target.lua (Applier TargetCast :103).

local _, ns = ...
local VS, I = ns.VirtualState, ns.VirtualStateInternal
local Obs, Of = VS.Obs, I.TargetCastOf
local min = math.min

--- A target cast's guessed length while its end is secret (G6): the end the kick's timing reads, not its life.
I.TARGET_CAST_DEFAULT = 2
--- The longest a target cast lives with no end event (All.lua's own 10 s channel ceiling; the controller's default).
I.TARGET_CAST_CAP = 10
-- Past the guessed end the cast ends any moment: its end this far ahead of now (under Interrupt Timing's 0.25 s floor,
-- so a kick reads ready)
local TAIL = 0.05

local active, channel, bar, start, interruptible = false, false, 0, 0, -1
local rec

I.OnBuild(function(def, now)
    rec = I.NewBelief("target cast")
    active = false
end)

I.On(Obs.TargetCast, function(o, t)
    local of = o.a
    if of == Of.Start or of == Of.ChannelStart then
        -- c: -1 - the swap serial at the event (Sources/Target.lua); staged before a swap logged since, it is the old
        -- target's cast (L1717 c: the swap goes straight into the log, the cast waits for the frame's flush)
        if o.c ~= -1 - I.curSwapN then
            return
        end
        active, channel, bar, start, interruptible = true, of == Of.ChannelStart, o.b, o.t, -1
        local e = o.t + I.TARGET_CAST_DEFAULT
        rec.est, rec.lo, rec.hi = e, o.t, o.t + I.TARGET_CAST_CAP
        I.Sample(rec, "default", e, t, Obs.TargetCast)
        I.Sample(rec, "observed", o.t, t, Obs.TargetCast)
    elseif of == Of.End or of == Of.Interrupted then
        if active and (o.b == 0 or o.b == bar) then
            active = false
            I.Sample(rec, "observed", o.t, t, Obs.TargetCast)
        end
    elseif of == Of.Kickable then
        interruptible = o.c
    end
end)

I.On(Obs.TargetSwap, function()
    active = false
end)

local function up(now)
    return active and now < start + I.TARGET_CAST_CAP
end

--- (spec §3.1) channel, castBarID, start, interruptible (1 yes, 0 no, -1 unknown); nil when the target is not casting.
function VS.TargetCastFacts()
    if not active then
        return nil
    end
    return channel, bar, start, interruptible
end

--- (spec §3.2) Belief end of the target's cast (est: the guess, else just ahead of now; lo now, hi the cap); nil when
--- it is not casting.
function VS.TargetCast(now)
    if not up(now) then
        return nil
    end
    local e = start + I.TARGET_CAST_DEFAULT
    if e <= now then
        e = min(now + TAIL, start + I.TARGET_CAST_CAP)
    end
    rec.est, rec.lo, rec.hi = e, now, start + I.TARGET_CAST_CAP
    I.AgeConf(rec, now)
    return rec
end
