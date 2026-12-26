-- Game/State/Families/Now.lua
-- `now` handlers (event-facade spec §12a): what our cast did to the now-state, written into the belief at the cast.
-- On each own CastSuccess (a channel's included) the family writes the automatic effects from the ability's declared
-- fields (its cost, its cooldown or charge, the GCD), then runs the ability's `now` function, if the class file
-- declared one beside `handler`, in one shared context whose names are Hekili's verbs (`gain`, `spend`, `applyBuff`,
-- `applyDebuff`, `removeBuff`, `removeDebuff`, `addStack`, `removeStack`, `setCooldown`, `reduceCooldown`, `summonTotem`,
-- `summonPet`, `dismissPet`, `openWindow`, `closeWindow`) and reads (`talent`, `buff`, `debuff`, the resources by key,
-- `knownRank`, `stat`, `swingBase`, `mainhand_speed`, `offhand_speed`, `weapon`, `equipped`, `set_bonus`, `healthMax`,
-- `now`, `combat`, `level`, `lastSwing`, `nextSwing`, `usable`, `window`, and the `now`-only `instant`, `cast_start`,
-- `target.health`: aura audit C8; `cast_id`: item-restores-09) with belief meanings. A window's evaluator
-- (Families/Windows.lua) runs in the same context, reads only. Every write is a `modelled` sample at the cast's time, so any later observation overrides it (I.Basis). Hekili's sim `handler` is never read for truth.
-- An `applyBuff`/`applyDebuff` with no duration writes the aura's registered one: its number, or its function evaluated
-- in this context (gear-aware spec §5), so a pack writes a duration once.
-- An avoid of the latest cast (Obs.Avoided) undoes its target debuffs and refunds the ability's `refundOnAvoid` share,
-- and with `refundNowOnAvoid` what its `now` took from the ability's own resource.
-- A channel that ran to its believed end runs the ability's `now_finish` (the sim's `finish`'s twin; aura audit C11).
-- A reaction (RegisterReaction) runs in the same context at a settled outcome's row time, never through the cast fold.
-- Allocates nothing per cast: the context, its proxies and every per-ability array are built at SpecChanged.

local _, ns = ...
local VS, I = ns.VirtualState, ns.VirtualStateInternal
local Obs = VS.Obs
local CAST = Obs.CastSuccess

local A = I.ab
A.now = {} -- by ability index: the `now` function, bound to the context, or false
A.onCrit = {} -- by ability index: the `onCrit` function (run at the cast's own crit, Obs.Crit), bound, or false
A.onLand = {} -- by ability index: the `onLand` function (run once its cast landed, Obs.Landed), bound, or false
A.onAvoid = {} -- by ability index: the `onAvoid` function (run at its latest cast's own avoid, Obs.Avoided), or false
A.finish = {} -- by ability index: the `now_finish` function (run at a channel's stop at its end), bound, or false
A.impact = {} -- by ability index: the `now_impact` function (run at its projectile's landing), bound, or false
A.lands = {} -- by ability index: true when its `now`'s target auras start at its landing (`startsAtLanding`, L482)
A.extra = {} -- by ability index: a `track_<id>` extra (VS.Track): no ability, no effects
A.known = A.known or {} -- by ability index: any rank in the spellbook (Sources/Spellbook.lua)

-- The names of every `now` function's environment: the verbs and reads below, and Lua's own pure helpers (no game
-- API, no Hekili state, nothing that allocates by itself).
local NAMES = {
    math = math,
    min = math.min,
    max = math.max,
    floor = math.floor,
    ceil = math.ceil,
    abs = math.abs,
    type = type,
    select = select,
    tonumber = tonumber,
    error = error,
    now = 0, -- set per cast and per I.NowAt; seeded so the first set adds no key on a per-event path
    combat = 0,
    level = 0, -- the player's (Sources/Player.lua; 0 before the first read), set with `now`
    haste = 1, -- the sim's spell-haste multiplier (I.Haste), set with `now`
    mainhand_speed = 0, -- the believed swing speeds (VS.SwingSpeed), set with `now`
    offhand_speed = 0,
    weapon = { size = 0 }, -- the gear (Sources/Player.lua): the main hand's size, 2 a two-hander, as the sim's `weapon`
    equipped = { shield = false }, -- and its `equipped.shield`
    set_bonus = I.setBonus, -- the declared gear's values (Families/Gear.lua), the core's state.set_bonus semantics
    -- the cast's start (aura audit C8; `now`-only names, the sim's `state` has neither): `cast_start` its start time, 0
    -- for an instant (no start seen), and `instant`, true only inside an instant cast's `now` (false elsewhere)
    -- shortcut: a hard cast whose UnitCastingInfo times were secret stages no start, so it reads instant; upgrade with
    -- a start flag staged at UNIT_SPELLCAST_START itself if a pack's instant-only spend shows it live
    cast_start = 0,
    instant = false,
    -- `now`-only: the spell ID the cast was, one of the ability's IDs (its `id` or a `copy`: a rank, as a consumable's
    -- use spell by the item used), 0 elsewhere
    cast_id = 0,
    -- `now`-only (Lane R): inside a "kill" reaction, the key of our channel in progress on the victim (our target), its
    -- stop read at the kill's own instant included; false elsewhere (Obs.Kill below)
    victim_channel = false,
}
I.weapon, I.equipped = NAMES.weapon, NAMES.equipped
-- equipped.<key>: the core's mt_equipped (Engine/Sim/State.lua:4848), set_bonus.<key> > 0; the raw `shield` stays
-- Sources/Player.lua's
setmetatable(NAMES.equipped, {
    __index = function(_, k)
        return I.setBonus[k] > 0
    end,
})
-- The environment itself stays empty, so every assignment from a `now` raises (a counted error) instead of
-- shadowing a verb for every later cast.
local ctx = setmetatable({}, {
    __index = NAMES,
    __newindex = function(_, k)
        error("now: assigns the global " .. tostring(k), 2)
    end,
})
I.nowCtx = ctx
I.nowErrors, I.nowError, I.nowRuns, I.castsRun = 0, nil, 0, 0

--- Ability a's cost at its own cast success of spell `id` (Sources/Casts.lua): I.CostOf with `cast_id` the cast's ID,
--- so a ranked `spend` can price the rank cast (a cheaper rank cast on purpose). `staged` (the success's staging): a
--- charged modifier's charge another staged success already took prices nothing, I.PRICE_AT_FOLD less its claiming
--- call's serial instead (I.ClaimCostCharges). Allocates nothing.
function I.CostAtCast(a, id, staged)
    rawset(NAMES, "cast_id", id)
    local b = I.BaseCostOf(a) -- I.CostOf's two steps: the pack's `spend` runs once
    local c = I.CostMod and I.CostMod(a, A.slot[a], b, I.clock) or b
    rawset(NAMES, "cast_id", 0)
    local ser = staged and b > 0 and I.ClaimCostCharges(a, A.slot[a])
    if ser then
        return I.PRICE_AT_FOLD - ser
    end
    return c
end

-- The cast's belief time and ability while its effects run; `live` only then: a `now` called from anywhere else (Hekili
-- keeps it in `ability.funcs`, where RunStressTest or an APL reading `action.x.now` can call it) writes nothing.
local T, curA, live = 0, 0, false
local flight = 0 -- the running cast's travel (s): its target aura writes start this long after T (`startsAtLanding`)
local pinned = 0 -- the running cast's target writes go (I.CastSlot): 0 the target, s > 0 memory slot s, -1 nowhere
-- True while a reaction runs: it is folded after its outcome's time T (a swing's row comes ~0.47 s after the swing, an
-- avoid at its window's close), so its aura reads answer as of T (I.AuraAsOf), not the belief's latest.
local asOf = false
-- while a "land" reaction runs for a swing that closed with no row: its gain is no floor.
-- shortcut: a gain with a spread there still lifts the floor by its low end (no class file has one); upgrade with one
local unseen = false
local reactHand = false -- while a swing's reaction runs: its hand (1 main, 2 off; I.ResourceShift)
local onUs = false -- while a reaction to a hit on us runs: a live band holds what it gave (shift)

-- Our projectiles in flight and the last ones landed (LANDING-135; `now_impact`): a cast fills an entry at its success
-- and `now_impact` runs at the landing, at = t + travel(a), before any later cast's effects. a (0 free), t and id: the
-- ability, its success time and its cast ID; slot: the memory slot of the mob it was cast at (0: the target, one with no
-- slot, until the next swap); dev: how much later than `at` the landing may be (s); wait: in flight, `flying` counts
-- them. Once landed, one undo step for its own late miss row: j the first target aura it wrote (0 none), its expiry,
-- applied time, stacks and serial before (e, ap, st, ser0) and its serial after (ser1).
local FLY = 4 -- more than any projectile's flight holds casts (40 yd at 28 yd/s: 1.4 s)
local F = {
    a = {},
    t = {},
    id = {},
    at = {},
    dev = {},
    slot = {},
    wait = {},
    j = {},
    e = {},
    ap = {},
    st = {},
    ser0 = {},
    ser1 = {},
}
for _, key in ipairs({ "a", "at", "slot", "j" }) do
    I.Scope(F[key], 0, "now.build.flight")
end
I.Scope(F.wait, false, "now.build.flight")
local flying = 0
local landing = 0 -- the entry whose `now_impact` runs, else 0
I.landCastT = math.huge -- and its cast's time, for the early-light guard (Families/Auras.lua I.CastAura)

local UNDO = 4 -- the cast record's undo journal holds at most this many target auras (below)
local journal = true -- false while an `onCrit` runs: a landed crit's writes are no avoid's to undo
local ticketless = false -- true while a cast with no ticket (expects none, L1848) runs its `now`
local ptEnd = false -- that `now` gained the point fact's slot: run() settles the fact once the `now` returns
local ptAdd = 0 -- and by how much (L2053)
-- the slot run()'s emptied test reads and its top before the `now`: the ability's `spend` slot, else (0) the first slot
-- its `now` spends (a stance swap's rage: no `spend`, review I1); -1 outside run's `now`
local emptyR, emptyTop = -1, 0
local undoJ, undoE, undoAp, undoSt = {}, {}, {}, {}
for k = 1, UNDO do
    undoJ[k], undoE[k], undoAp[k], undoSt[k] = 0, 0, 0, 0
end
-- By target aura index (L1029): the refundable cast whose own `now` wrote that record (vA its ability, 0 none; vT its
-- success time, the cast record's t; vPaid; vSpends / vRaised the slot's spend and
-- raise serials after its spend), for the CDM verdict's refund (I.VerdictRefund). Filled at OnBuild.
local vA, vT, vPaid, vSpends, vRaised = {}, {}, {}, {}, {}
local vSer = {} -- and that record's application serial then (Families/Auras.lua U.ser): the verdict names it
-- And the refund the verdict gave on that record (bR its slot, 0 none; bD the share; bE/bL/bH what est, lo and hi took;
-- bP the slot's pin time then), until a strike takes it back (I.VerdictTakeBack) or another refund on the record
-- replaces it. (L2188) bCE/bCL/bCH the slot's cut counters after it (Resources.lua R.cutE/cutL/cutH), bTT / bBA its top
-- and band times.
local bR, bD, bE, bL, bH, bP = {}, {}, {}, {}, {}, {}
local bCE, bCL, bCH, bTT, bBA = {}, {}, {}, {}, {}
-- (L1832) The point fact of the latest cast (the cast record's pt* fields): its `now` gained slot ptR, a counter the client answers plain in combat
-- (its reads keep it, Resources.lua R.readable; no regen, swing pay or decay: a points slot); ptV0 the slot before the
-- cast: its last plain read before the cast's frame (I.SAME_FRAME; live, a builder's point never came before its
-- success, but the harness's assumed bands spend-first / gain-first arms show it up to a frame early), on this target;
-- ptSwap the target serial. A plain read after the cast showing the slot above ptV0 proves the cast landed; one PT_AVOID
-- or more after it showing no rise proves it avoided (wowsims: a builder's point comes only with a landed hit,
-- the builders' own code at the pin, L1832, cited in finisher_miss_spec; live, an avoided builder sends no point event at all). The fact beats the rows'
-- timing: the cast's own avoid waits for it (held: hC its kind, hT its row's time). Silent, so the rows' verdict
-- stands: at the slot's max, no read old enough, a read that fell (a spend), a secret read, a target swap or death since
-- the cast, no plain read past PT_AVOID by the settle, the next cast. ptGo 1: landed (a later avoid of the cast is
-- another's). ptV, ptVT: the latest read at or after the cast (ptVT -1 none, -2 secret). rdV/rdT 1 and 2: by slot, its
-- last two plain reads (time -1e9 none). castE, castL, castSp, castPin, castRaised: the cast's slot after its spend,
-- its spend serial, its pin time and its raise serial (R.raised) then.
-- PT_AVOID from the owner's two captures (probe-cp-lag-2026-11-25.txt): of 33 landed builders, 29 showed the point
-- in the success's own frame and 4 later, at 0.102 / 0.103 / 0.105 / 0.119 s; none before the success. 0.3 s covers the
-- tail with margin (n = 33: a longer tail is unseen); a crit's second point once came 0.089 s after the first.
-- The spend fact (RP-ROG part 2), its mirror for a `now` that spends such a slot (ptDir -1; a builder's gain is 1): a
-- finisher spends its points only when it lands (wowsims a4bb3482df: its finisher code runs under
-- result.Landed() only; an avoided one keeps them and refunds), so a read
-- showing the slot fallen proves the landing (the same captures' 7 finishers: 6 fell in the success's frame, 1
-- 0.134 s after, inside PT_AVOID). No fall decides nothing (no capture holds an avoided finisher keeping its points):
-- silent, the rows' verdict stands at the settle.
local PT_AVOID = I.Lat.lag("cp.avoid")
local rdV1, rdT1, rdV2, rdT2 = {}, {}, {}, {}
-- The cast record (refactor Pr-4, lane 10): the latest avoidable cast (one whose kind opens a ticket, L1848), what it
-- did and what has been decided about it, in one place; its undo (Obs.Avoided) and refunds read it. a its ability (0:
-- its undo consumed), t its success time, swap the target serial then, paid the cost it paid; n and j/e/ap/st its undo
-- journal: the target auras its `now` wrote, each as it was before (expiry 0: down), at most UNDO of them. nowE/L/H
-- what its `now` took from the ability's own slot (the estimate, the floor lo0, the top; L1237) for an ability with
-- `refundNowOnAvoid`, 0 otherwise; with them est and lo before the `now` (nowE0, nowL0), the slot's pin time (nowPin),
-- its rung lifts (nowLE/LL/LH, Resources.lua owe) and its spend serial (nowSp) at the cast. gainE/L/H what its `now`
-- gained that slot (L1832: a finisher's energy gain, which only a landing gives), gainPin the slot's pin
-- time after the `now` (gainTop, gainBand: its top fact and band stamps then); 0 otherwise. castE/L/Sp/Pin the slot after its spend. pt* its point fact and held/hC/hT its
-- held avoid row (above); lift* the ceiling that row lifts (lift, below: its slot, 0 none, what hi took, and the
-- slot's top fact, pin, band and raising-answer stamps then), low* the floor it lowers (its slot, what lo lost, the
-- slot's spend serial then). Each field keeps its own lifetime: a cast resets only some, each is
-- written where its file scalar was before lane 10. Every field is seeded here, so no key is added at runtime; no
-- scope resets it (none was ever reset at a build).
local C = {
    a = 0,
    t = -1,
    swap = 0,
    paid = 0,
    n = 0,
    j = undoJ,
    e = undoE,
    ap = undoAp,
    st = undoSt,
    nowE = 0,
    nowL = 0,
    nowH = 0,
    nowE0 = 0,
    nowL0 = 0,
    nowPin = 0,
    nowLE = 0,
    nowLL = 0,
    nowLH = 0,
    nowSp = 0,
    gainE = 0,
    gainL = 0,
    gainH = 0,
    gainPin = 0,
    gainTop = 0,
    gainBand = 0,
    castE = 0,
    castL = 0,
    castSp = 0,
    castPin = 0,
    castRaised = 0,
    ptA = 0,
    ptT = -1,
    ptR = 0,
    ptV0 = 0,
    ptSwap = 0,
    ptGo = 0,
    ptDir = 0,
    ptV = 0,
    ptVT = -1,
    held = false,
    hC = 0,
    hT = 0,
    liftR = 0,
    liftX = 0,
    liftTop = 0,
    liftPin = 0,
    liftBand = 0,
    liftRaised = 0,
    lowR = 0,
    lowX = 0,
    lowSp = 0,
}
-- (L1832, owner 2026-11-25 "guard every refund") By cost slot: the success time of the latest cast whose avoid would
-- refund it, while that refund is unsettled (-1 none), and the window end of an earlier such cast a newer one replaced
-- (rfOld). Settled: an undo or the CDM verdict booked it, or the landing was proven (Obs.Landed, the point fact, a lit
-- item). While unsettled, the slot's pins measure no regen (I.RefundPending): the server refunds at the success, the
-- belief only at the avoid's row. Filled at OnBuild.
local rfT, rfOld = {}, {}
-- Scoped state (refactor Pr-10): reset at a build, per resource slot and per aura.
I.Scope(rdV1, 0, "now.build.resource")
I.Scope(rdT1, -1e9, "now.build.resource")
I.Scope(rdV2, 0, "now.build.resource")
I.Scope(rdT2, -1e9, "now.build.resource")
I.Scope(rfT, -1, "now.build.refund")
I.Scope(rfOld, -1, "now.build.refund")
for _, a in ipairs({ vA, vT, vPaid, vSer, vSpends, vRaised, bR, bD, bE, bL, bH, bP, bCE, bCL, bCH, bTT, bBA }) do
    I.Scope(a, 0, "now.build.aura")
end
-- How long after its success a cast's own avoid row may still come: its cast ticket's window (Events/Tickets.lua arm:
-- the learned main-hand landing lag's median plus three spreads, I.Log.LandWindow(1), never under
-- I.Melee.CAST_WINDOW). Allocates nothing.
-- shortcut (review M5): learned, so bounded only by the median's clamp (the main hand's pair window, 1.5 s) plus three
-- spreads; seeded 0.654 s. At or past the gap between refundable casts (about a GCD) a slot pressed every GCD keeps
-- I.RefundPending true and its pins calibrate nothing while pressing (regen holds its last value: no error, no
-- learning). Upgrade (cap it under the GCD) if a trace shows the window there.
local function rowWindow()
    local w, cw = I.Log.LandWindow(1), I.Melee.CAST_WINDOW
    return w > cw and w or cw
end
-- The cast of ability a at castT no longer owes its slot a refund (booked or proven landed). Allocates nothing.
local function settled(a, castT)
    local r = A.slot[a]
    if r > 0 and rfT[r] == castT then
        rfT[r] = -1
    end
end
local pointSilent -- (t): the fact says nothing; a held avoid gets the rows' verdict (beside the Obs.Avoided apply)
local refund = {} -- by resource slot: the class's default share (the resource meta's `refundOnAvoid`), 0 none
A.refund = {} -- by ability index: the share of its cost an avoid gives back (the ability's `refundOnAvoid`), 0 none
A.refundNow = {} -- by ability index: true when an avoid gives back what its `now` took (`refundNowOnAvoid`, L1237)
I.avoidsRun = 0
I.undoFull = 0 -- (L1918) target writes a full undo journal could not hold (asserted 0 in tests)

--- The context's reads answer at `t` from now on (a resource's `taken`, run at a hit: Families/Resources.lua); its
--- verbs stay inert outside a cast. Allocates nothing.
function I.NowAt(t)
    T = t
    rawset(NAMES, "now", t)
    rawset(NAMES, "combat", I.combatT) -- as `run` does
    rawset(NAMES, "level", I.level or 0)
    rawset(NAMES, "haste", I.Haste(t))
    rawset(NAMES, "mainhand_speed", VS.SwingSpeed(1, t).est)
    rawset(NAMES, "offhand_speed", VS.SwingSpeed(2, t).est)
end

--- The guarded pack call: f run with the context's reads at t (I.NowAt) and up to three arguments, pcall'd. Whether it
--- ran clean, then its first two answers; a raise is counted (I.nowErrors, I.nowError, the error the second answer)
--- and never raised. What follows a raise (skip it from now on, call it again) is each caller's own. Allocates nothing.
function I.Guard(f, t, a1, a2, a3)
    I.NowAt(t)
    local ok, v, w = pcall(f, a1, a2, a3)
    if not ok then
        I.nowErrors, I.nowError = I.nowErrors + 1, v
    end
    return ok, v, w
end

--- The sim's `haste` (State.lua: 1 / (1 + spell haste), a slow above 1, unclamped as there) from the belief's spell
--- haste (Families/Player.lua, a percent).
function I.Haste(t)
    local h = VS.SpellHaste and VS.SpellHaste(t).est or 0
    return 1 / (1 + h / 100)
end
local abByKey, auraByKey, auraSpell, auraDur, auraFn, auraMax, resByKey = {}, {}, {}, {}, {}, {}, {}

----------------------------------------------------------------------------------------------------------------------
-- Reads: proxies built at SpecChanged, answered from the belief at the cast's time.

-- An aura at T: its expiry (nil: down), stacks and applied time.
local function readAura(unit, spell)
    if asOf then
        return I.AuraAsOf(unit, spell, T)
    end
    if pinned ~= 0 and unit == "target" then -- SENT at another mob (L1734): read where `aura` writes; -1 forgotten
        if pinned < 0 then
            return nil
        end
        return I.AuraMemOf(pinned, spell, T)
    end
    local rec, stacks, applied = I.CastAura(unit, spell, T)
    return rec and rec.est, stacks, applied
end

local function auraField(r, f)
    local e, stacks, applied = readAura(rawget(r, "unit"), rawget(r, "spell"))
    if f == "up" then
        return e ~= nil
    elseif f == "down" then
        return e == nil
    elseif f == "remains" then
        return e and e - T or 0
    elseif f == "stack" or f == "count" then
        return e and stacks or 0
    elseif f == "expires" then
        return e or 0
    elseif f == "applied" then
        return e and applied or 0
    end
    return nil
end
local auraMeta = { __index = auraField }
local NO_AURA = setmetatable({ unit = "player", spell = 0 }, auraMeta)
local function noAura()
    return NO_AURA
end
NAMES.buff = setmetatable({}, { __index = noAura })
NAMES.debuff = setmetatable({}, { __index = noAura })

local talentMeta = {
    __index = function(r, f)
        local rank = VS.Talent(rawget(r, "spell"))
        if f == "rank" then
            return rank
        elseif f == "enabled" then
            return rank > 0
        end
        return nil
    end,
}
local NO_TALENT = setmetatable({ spell = 0 }, talentMeta)
NAMES.talent = setmetatable({}, {
    __index = function()
        return NO_TALENT
    end,
})

-- totem.<element>: the belief's totem slot (Families/Totems.lua; the sim's state.totem shape, State.lua). The element
-- names and their slots are the pack's (def.totemSlots, RegisterTotemSlots: lane 6, L1827 row 5), set at the build.
local totemSlot = {}
local totemMeta = {
    __index = function(r, f)
        local rec = VS.Totem(rawget(r, "slot"), T)
        if f == "up" or f == "active" then
            return rec ~= nil
        elseif f == "down" then
            return rec == nil
        elseif f == "remains" then
            return rec and rec.est - T or 0
        elseif f == "expires" then
            return rec and rec.est or 0
        end
        return nil
    end,
}
local NO_TOTEM = setmetatable({ slot = 0 }, totemMeta)
NAMES.totem = setmetatable({}, {
    __index = function()
        return NO_TOTEM
    end,
})

-- action.<key>.in_range: the range poll's last plain answer for the ability (Sources/Target.lua; the sim's
-- state.action.x.in_range is the client's IsSpellInRange): true unless the client answered false. Entries per tracked
-- ability at the build; an untracked key answers an empty record.
local actionMeta = {
    __index = function(r, f)
        if f == "in_range" then
            local ans = I.rangeAnswer
            return not (ans and ans[rawget(r, "a")] == false)
        end
        return nil
    end,
}
local NO_ACTION = setmetatable({ a = 0 }, actionMeta)
NAMES.action = setmetatable({}, {
    __index = function()
        return NO_ACTION
    end,
})
local NO_SETTINGS = {}

-- target.health (aura audit C8; `now`-only): the belief's target health interval (Families/TargetHealth.lua) as
-- percent bounds `lo` and `hi` (0 and 100 while unknown), and `known`, true once something bounded it (a gate's
-- answer, a pin, learned damage, a death). No `pct`: secret health is unknown, never read as 100 or 0, so a `now`
-- tests a bound (`target.health.hi < 35`: proven below 35%) and a bare `pct` read raises (a counted error).
NAMES.target = {
    health = setmetatable({}, {
        __index = function(_, f)
            local h = VS.Health("target", T)
            if f == "known" then
                return h.lo > 0 or h.hi < 1
            elseif f == "lo" then
                return h.lo * 100
            elseif f == "hi" then
                return h.hi * 100
            end
            return nil
        end,
    }),
}

local resourceMeta = {
    __index = function(r, f)
        local pt = rawget(r, "type")
        if f == "current" then
            return VS.Power(pt, T).est
        elseif f == "lo" then
            return VS.Power(pt, T).lo
        elseif f == "hi" then
            return VS.Power(pt, T).hi
        elseif f == "max" then
            return I.res.max[I.res.slotOf[pt]] or 0
        end
        return nil
    end,
}

--- The highest known rank of a tracked ability's rank list (1-based), 0 when none is known or the list is untracked.
--- Reads the belief's spellbook, never the game: a pack function's bare `knownRank` here. Allocates nothing.
function VS.KnownRank(ids)
    local a = ids and A.bySpell[ids[1]]
    if not a or not A.known[a] then
        return 0
    end
    local q = A.qid[a]
    for k = #ids, 1, -1 do
        if ids[k] == q then
            return k
        end
    end
    return 0
end
NAMES.knownRank = VS.KnownRank
-- The belief's other plain reads content uses (Families/Player.lua, Swing.lua), as in the sim's `state` (State.lua).
-- Here `stat` is a plain function, stat(name, arg); in the sim it is also the stat table (`stat.crit`), which a `now`
-- handler cannot read.
NAMES.stat, NAMES.swingBase, NAMES.healthMax = VS.Stat, VS.SwingBase, VS.HealthMax

-- The swing reads a window's evaluator needs (re-pin design §3a): lastSwing(hand), the time of the last observed swing
-- (0 none); nextSwing(hand), the next projected one at the context's time (0 unknown). Hands 1 main, 2 off, 3 ranged.
NAMES.lastSwing = VS.LastSwing
function NAMES.nextSwing(hand)
    return VS.Swing(hand, T).est
end

-- usable.<key>: the last plain IsSpellUsable answer for a tracked ability (Sources/Power.lua's poll: spenders only; a
-- secret answer is no observation there, so the last plain one stays); false before one and for an untracked key.
local usableAns = {} -- by ability index
I.Scope(usableAns, false, "now.build.ability") -- scoped state (refactor Pr-10)
NAMES.usable = setmetatable({}, {
    __index = function(_, key)
        local a = abByKey[key]
        return a ~= nil and usableAns[a] == true
    end,
})
I.On(Obs.Usable, function(o)
    usableAns[o.a] = o.b == 1
end)

--- The known rank's spell ID for any rank ID of a tracked ability with a known rank, else `spellID` unchanged (nil,
--- untracked or unknown). The client answers range and cooldown for the known rank (a rank that a later rank
--- supersedes is no longer known and reads its cooldown not active; its usability is unprobed): the facade's
--- C_Spell.IsSpellInRange, GetSpellCooldown, GetSpellCharges, IsSpellUsable and Display GetSpellCooldownDuration ask
--- by it (Game/API/Facade.lua). Allocates nothing.
function VS.KnownID(spellID)
    local a = spellID and A.bySpell[spellID]
    if a and A.known[a] then
        return A.qid[a]
    end
    return spellID
end

----------------------------------------------------------------------------------------------------------------------
-- Writes: Hekili's verbs, as `modelled` belief samples at T (and the combat log's aura and energize rows).

local function shift(n, resource, spread)
    if not live then
        return
    end
    local r = resByKey[resource]
    if not r then
        error("now: no tracked resource " .. tostring(resource), 3) -- counted as the `now`'s error; no write
    end
    if type(n) ~= "number" or n == 0 then
        return
    end
    -- (review I2) a ticketless cast's own gain of the fact's slot (a cast that grants 2 points) is no rise of the
    -- builder's: run() settles the fact once the `now` returns (an undo here would nest the builder's onAvoid inside
    -- this `now`, re-review R2)
    if n > 0 and ticketless and C.ptA ~= 0 and C.ptGo == 0 and r == C.ptR then
        ptEnd, ptAdd = true, ptAdd + n
    end
    -- the latest cast's own gain of a slot read plain in combat, below its max: a point fact to wait for (L1832); its
    -- own spend of one above 0, the spend fact; none for a cast SENT at another mob (pinned, L1734): the read is the new
    -- target's points (TIF-B)
    local R = I.res
    -- a counter only (no regen, no swing pay, no decay: the points): a pool that moves by itself proves nothing by a
    -- read, and in the plain oracle energy and rage read plain too
    if
        n ~= 0
        and journal
        and curA == C.a
        and C.ptA == 0
        and pinned == 0
        and R.readable[r]
        and I.readPlain[r]
        and not R.restMax[r]
        and R.swing[r] == 0
        and R.decay[r] == 0
    then
        local old = C.t - I.SAME_FRAME - 1e-6 -- strictly before the cast's frame
        local v0 = rdT1[r] <= old and rdT1[r] >= I.curSwapT and rdV1[r]
            or rdT2[r] <= old and rdT2[r] >= I.curSwapT and rdV2[r]
            or -1
        if n > 0 and v0 >= 0 and v0 < R.max[r] or n < 0 and v0 > 0 then
            C.ptA, C.ptT, C.ptR, C.ptV0, C.ptSwap, C.ptGo, C.ptVT = curA, C.t, r, v0, I.curSwapN, 0, -1
            C.ptDir = n > 0 and 1 or -1
        end
    end
    if n < 0 and emptyR == 0 then
        emptyR, emptyTop = r, R.hi0[r]
    end
    if not (onUs and I.res.bandOn[r]) then -- a hit's row on us trails what it gave: a live band has it (owner L1723)
        if n > 0 and type(spread) == "number" and spread > 0 then
            I.ResourceGainSpread(r, n, spread, T, CAST)
        else
            I.ResourceShift(r, n, T, CAST, asOf and reactHand, nil, unseen) -- its swing may owe a rung's lift (L1504)
        end
    end
    if n > 0 then
        I.Log.Energize(A.qid[curA] or 0, n, I.res.type[r], I.res.max[r], T) -- a reaction's: no ability (curA 0)
    end
end
-- The `now` context's third argument is a roll's half-width the belief cannot see (L481: a potion's restore, `amount`
-- its average): the floor takes amount - spread (never below 0), the top amount + spread; a non-number is ignored.
-- The simulation's third argument is `overcap`, so a `handler` never passes the spread.
function NAMES.gain(amount, resource, spread)
    shift(amount, resource, spread)
end
function NAMES.spend(amount, resource)
    shift(type(amount) == "number" and -amount or amount, resource)
end
-- The belief's own verb (L1832, cp-fact-4): the cast may give `amount` of `resource`, by a proc chance strictly between
-- 0 and 100% (owner L1397: never its expected value). est and lo book none; the top takes the whole amount (L1852 (a),
-- owner 2026-11-28: as a crit's critMay, capped at the max), so the run's own-slot net counts it in the `now`'s gain
-- of the top (C.gainH): an avoid's undo takes it back, the held row's lift nets it. The slot's regen pins measure no
-- window that holds the cast (I.ResourceMayGain). A certain gain is `gain`'s.
function NAMES.mayGain(amount, resource)
    if not live then
        return
    end
    local r = resByKey[resource]
    if not r then
        error("now: no tracked resource " .. tostring(resource), 2) -- counted as the `now`'s error; no write
    end
    if type(amount) == "number" and amount > 0 then
        I.ResourceMayGain(r, amount, T)
    end
end
-- The belief's own verb (Hekili's handlers spend and gain): the cast set `resource` to `amount`, or up to `upto` more by
-- a roll the belief does not see (the estimate at the floor, the top `upto` above it).
function NAMES.resetResource(resource, amount, upto)
    if not live then
        return
    end
    local r = resByKey[resource]
    if not r then
        error("now: no tracked resource " .. tostring(resource), 2) -- counted as the `now`'s error; no write
    end
    if type(amount) ~= "number" then
        return
    end
    I.ResourceSet(r, amount, type(upto) == "number" and upto > 0 and upto or 0, T, CAST)
end

-- The belief's own verb (BELIEF-CAP-ORDER): the cast left `resource` at `amount` at most (a clamp to a ceiling): a swing
-- from before it whose row lands later lifts the floor and the estimate to that, plus our spends and refunds since, at
-- most. The amounts are the `now`'s own verbs' (spend first).
function NAMES.capResource(resource, amount)
    if not live then
        return
    end
    local r = resByKey[resource]
    if not r then
        error("now: no tracked resource " .. tostring(resource), 2) -- counted as the `now`'s error; no write
    end
    if type(amount) == "number" then
        I.ResourceCeiling(r, amount, T)
    end
end

local function aura(u, key, duration, stacks)
    local j = auraByKey[key]
    if not live or not j or (u == 2 and I.auras.n < 2) then
        return
    end
    local rec, have, applied = VS.Aura(u == 1 and "player" or "target", auraSpell[j], T)
    local before = rec and rec.est or 0
    local after = 0
    if duration ~= 0 then
        local d = duration
        if d == nil then
            d = auraDur[j]
            if not d and auraFn[j] then
                d = I.Eval(auraFn[j], T) -- the aura's registered duration in this context (gear-aware spec §5)
            end
        end
        if type(d) ~= "number" then
            return -- no number: a raising duration (counted by I.Eval) writes nothing
        end
        after = (u == 2 and T + flight or T) + d
    end
    if u == 2 and pinned ~= 0 then -- SENT at another mob (L1734): its memory, not the target now; nothing to undo
        if pinned > 0 then
            I.AuraMem(pinned, j, T + flight, after, stacks or 1)
        end
        return
    end
    -- (L1918) a down aura kept down (a group's other members removed before the cast's own write) has nothing to undo:
    -- it takes no slot, so the cast's own write is journalled
    if u == 2 and journal and (before > 0 or after > 0) then
        local first = true
        for k = 1, C.n do
            first = first and C.j[k] ~= j
        end
        if first and C.n < UNDO then -- as it was before the cast: a second write of the same aura keeps the first's
            C.n = C.n + 1
            C.j[C.n], C.e[C.n], C.ap[C.n], C.st[C.n] = j, before, applied or 0, have or 0
        elseif first then
            I.undoFull = I.undoFull + 1
        end
    end
    local ser = I.auras.ser[u]
    if u == 2 and landing > 0 and F.j[landing] == 0 then
        -- shortcut: one aura per landing goes back at a late miss row; upgrade with a pack whose landing writes two
        F.j[landing], F.e[landing], F.ap[landing] = j, before, applied or 0
        F.st[landing], F.ser0[landing] = have or 0, ser[j]
    end
    I.AuraModel(u, j, u == 2 and T + flight or T, after, stacks or 1, T, CAST, u == 2)
    if u == 2 and landing > 0 and F.j[landing] == j then
        F.ser1[landing] = ser[j]
    end
    -- cdm-default rule 2.5.1: this application is ours (Sources/Auras.lua); a projectile's travel widens the
    -- verdict's window (cdm-verdict §2.3; velocity > 0 only: the client raises on x/0); with no range read, 40 yd
    -- (every spell range, as Events/Tickets.lua's flight): a window too short would close a landed cast. A target
    -- write that starts at the landing already counts the flight: only the rest widens it (L1781 M6)
    -- shortcut: rMax is the client's range to the hitbox edge, so a big target at max range can need more flight than
    -- rMax / v (under 0.18 s of TOL left past the worst light measured, 323 ms); upgrade on a long-range Serpent Sting
    -- light capture
    local v, rm = A.velocity[curA] or 0, A.rMax[curA] or 0
    local flown = landing > 0 and F.at[landing] - F.t[landing] or flight
    local x = (v > 0 and (rm > 0 and rm or 40) / v or 0) - (u == 2 and flown or 0)
    -- a rank's own cast below the known top rank: no verdict (L2234); at the top it is the plain spell's cast. With the
    -- spellbook unread (no rank known) the top is unknown: no verdict either (L2271)
    local cid = rawget(NAMES, "cast_id")
    local ca = A.bySpell[cid]
    I.AuraOurs(u, j, x > 0 and x or 0, A.rankId[cid] and not (A.known[ca] and A.qid[ca] == cid))
    if u == 2 and journal then -- the cast's own write: what a verdict that it missed gives back (L1029)
        local r = curA > 0 and A.slot[curA] or 0
        -- a swap at or after the cast's success folded first (the success is staged): the cast was on the old
        -- target, this record is the new one's, and a verdict on it says nothing of the cast (viewer-swap trace)
        if after > 0 and r > 0 and C.paid > 0 and A.refund[curA] > 0 and I.curSwapT < C.t then
            vA[j], vT[j], vPaid[j] = curA, C.t, C.paid
            vSer[j] = I.auras.ser[2][j]
            vSpends[j], vRaised[j] = I.res.spends[r], I.res.raised[r]
        else
            vA[j] = 0
        end
    end
    I.Log.Aura(u, j, auraSpell[j], before, after, T)
end
-- Hekili's own signatures (State.lua), so a Classic handler's lines port by copying.
function NAMES.applyBuff(aura_, duration, stacks)
    aura(1, aura_, duration, stacks)
end
function NAMES.applyDebuff(unit, aura_, duration, stacks)
    aura(unit == "player" and 1 or 2, aura_, duration, stacks)
end
function NAMES.removeBuff(aura_)
    aura(1, aura_, 0)
end
function NAMES.removeDebuff(unit, aura_)
    aura(unit == "player" and 1 or 2, aura_, 0)
end
function NAMES.addStack(aura_, duration, stacks)
    local j = auraByKey[aura_]
    if not live or not j then
        return
    end
    local e, have = readAura("player", auraSpell[j])
    local n = (e and have or 0) + (stacks or 1)
    aura(1, aura_, duration, n < auraMax[j] and n or auraMax[j]) -- Hekili's max_stack clamp (State.lua:837-852)
end
--- removeStack(aura, stacks): Hekili's verb (State.lua): `stacks` (1) fewer of our aura, its expiry and applied time
--- kept; down when none is left. A down aura is left down (aura audit C4).
function NAMES.removeStack(aura_, stacks)
    local j = auraByKey[aura_]
    if not live or not j then
        return
    end
    local rec, have, applied = VS.Aura("player", auraSpell[j], T)
    if not rec then
        return
    end
    local n = (have or 1) - (stacks or 1)
    if n <= 0 then
        aura(1, aura_, 0)
        return
    end
    I.AuraModel(1, j, applied, rec.est, n, T, CAST, false) -- no log row: the expiry stands (a dose, not a refresh)
end
--- consume(aura): the belief's verb (SHA-120 r6; an `onCrit`'s or a reaction's: an outcome that spends a charge, e.g.
--- our own spell crit spending a charge aura): one stack of our aura spent as a `consumedBy` hit spends one, at most one
--- a `consumeIcd` window, that window shared with those hits (Families/Auras.lua I.ConsumeWindow), down at 0
--- (removeStack). True when it spent: the aura up as this context reads it and its window open. (r7, re-review I2)
--- The second answer: the aura up and the window may be open, the hit rows' lag early (I.TAKEN_ROW_LAG: a spend at a
--- row on us is stamped up to that long after the game's), for a chance gain on the top; nothing spent on it alone.
function NAMES.consume(aura_)
    local j = auraByKey[aura_]
    if not live or not j or not readAura("player", auraSpell[j]) then
        return false, false
    end
    local spent, may = I.ConsumeWindow(j, T, I.TAKEN_ROW_LAG)
    if spent then
        NAMES.removeStack(aura_)
    end
    return spent, may
end
function NAMES.setCooldown(action, duration)
    local a = abByKey[action]
    if live and a and type(duration) == "number" then
        I.CooldownModel(a, T + duration, duration, T, CAST)
    end
end
--- lockCooldown(action, duration): the simulation's verb (State.lua): `action` held on cooldown at least `duration` s
--- from the cast, never shortened, its learned length untouched (a shared category's window, not its own cooldown).
function NAMES.lockCooldown(action, duration)
    local a = abByKey[action]
    if live and a and type(duration) == "number" and A.ready0[a] < T + duration then
        A.ready0[a] = T + duration
        I.Sample(A.cd[a], "modelled", A.ready0[a], T, CAST)
    end
end
--- reduceCooldown(action, time): Hekili's verb (State.lua): a running cooldown `time` s shorter (ready at the cast at
--- the earliest); a charged ability's next charge `time` s sooner (VS.Charges counts the recharges it then passes).
function NAMES.reduceCooldown(action, time)
    local a = abByKey[action]
    if not live or not a or type(time) ~= "number" then
        return
    end
    if A.ch[a] then
        if A.next0[a] > 0 then
            local old = A.next0[a]
            A.next0[a] = old - time
            if A.unseen[a] == old then
                A.unseen[a] = A.next0[a] -- an unseen recharge's low end stays now (L8)
            end
            I.Sample(A.chNext[a], "modelled", A.next0[a], T, CAST)
        end
    elseif A.ready0[a] > T then
        local old, e = A.ready0[a], A.ready0[a] - time
        A.ready0[a] = e > T and e or T
        if A.unseen[a] == old then
            A.unseen[a] = A.ready0[a] -- an unseen start's low end stays now (L2196)
        end
        I.Sample(A.cd[a], "modelled", A.ready0[a], T, CAST)
    end
end

--- summonTotem(name, element, duration): Hekili's signature (State.lua); the element's slot expires `duration` s after
--- the cast (an unknown element or a non-number duration writes nothing).
function NAMES.summonTotem(name, elem, duration)
    local slot = totemSlot[elem]
    if live and slot and type(duration) == "number" then
        I.TotemModel(slot, T + duration, A.qid[curA] or 0, type(name) == "string" and name or "", T, CAST)
    end
end

--- summonPet(key, duration): Hekili's name (its third argument, `spec`, is not read). A guardian (a pet registered with
--- a `cap`) gains one expiring `duration` s after the cast (no number: its registered duration); any other key models
--- the pet unit up until the first observation (Families/Pets.lua).
function NAMES.summonPet(key, duration)
    if live and type(key) == "string" then
        I.PetModel(key, duration, T, CAST)
    end
end

--- dismissPet(key): Hekili's name. A guardian's summons end; any other key models the pet unit down until the first
--- observation (Families/Pets.lua).
function NAMES.dismissPet(key)
    if live and type(key) == "string" then
        I.PetDismiss(key, T, CAST)
    end
end

--- openWindow(name) / closeWindow(name): a rotation window's verbs (Families/Windows.lua), at the cast's time; the
--- evaluator's edge rules (a close acts only on an open window; an open older than the last close opens nothing). An
--- unregistered name writes nothing.
function NAMES.openWindow(name)
    if live then
        I.WindowOpen(name, T)
    end
end
function NAMES.closeWindow(name)
    if live then
        I.WindowClose(name, T)
    end
end

-- window.<name>: the window's state (Families/Windows.lua) at the context's time, the sim's state.window answers
-- (Engine/Sim/State.lua mtWindow): up, down, remains, elapsed, step, next.<ability key> (the due step; casts already
-- folded). Read-only (the verbs above are the writers); an unregistered name reads down (the sim's would raise). One
-- reader per registered window, built at the build; the index is resolved per read (Windows.lua builds after this file).
local function readOnly()
    error("now: window readers are read-only", 2)
end
local function upAt(r) -- the window's index when up at T, else nil (expired but not yet closed reads down)
    local W = I.win
    local w = W.byKey[rawget(r, "key")]
    if w and W.up[w] and W.openedAt[w] <= T and T < W.expiresAt[w] then
        return w
    end
    return nil
end
local windowMeta = {
    __index = function(r, f)
        local w = upAt(r)
        if f == "up" then
            return w ~= nil
        elseif f == "down" then
            return w == nil
        elseif f == "remains" then
            return w and I.win.expiresAt[w] - T or 0
        elseif f == "elapsed" then
            return w and T - I.win.openedAt[w] or 0
        elseif f == "step" then
            return w and I.win.step[w] or 0
        end
        return nil
    end,
    __newindex = readOnly,
}
local nextMeta = {
    __index = function(r, key)
        local w = upAt(r)
        local steps = w and I.win.steps[w]
        local a = abByKey[key]
        return steps and a ~= nil and steps[I.win.step[w]] == a or false
    end,
    __newindex = readOnly,
}
local function reader(key)
    return setmetatable({ key = key, next = setmetatable({ key = key }, nextMeta) }, windowMeta)
end
local NO_WINDOW = reader(false)
NAMES.window = setmetatable({}, {
    __index = function()
        return NO_WINDOW
    end,
    __newindex = readOnly,
})

----------------------------------------------------------------------------------------------------------------------
-- Reactions (RegisterReaction, re-pin design §3a): `now` functions run by a settled outcome, never by a cast. By `who`
-- (1 player, 2 target) x outcome (OUTCOME): the bound functions, a list each, and each one's hand (0 any, 1 main,
-- 2 off: a "swing" reaction's filter), preallocated at load, refilled at the build.

local WHO, HAND = { player = 1, target = 2 }, { main = 1, off = 2 }
local OUTCOME =
    { dodge = 1, parry = 2, block = 3, miss = 4, deflect = 5, evade = 6, crit = 7, swing = 8, land = 9, kill = 10 }
local CRIT, SWING, LAND, KILL = OUTCOME.crit, OUTCOME.swing, OUTCOME.land, OUTCOME.kill
local OUTCOME_OF = {} -- by I.HitKind: the outcome slot (0: no reaction outcome)
for name, kind in pairs(I.HitKind) do
    local o = OUTCOME[name:lower()]
    OUTCOME_OF[kind] = o or 0
end
OUTCOME_OF[I.HitKind.BLOCKED] = OUTCOME.block -- `block` covers BLOCK and BLOCKED
local NO_REACTIONS = {}
local react = { {}, {} } -- react[who][outcome] = { n = count, bound functions... }
for w = 1, 2 do
    for o = 1, KILL do
        react[w][o] = { n = 0, hand = {} }
    end
end
I.reactionsRun = 0

local function bindReactions(list)
    for w = 1, 2 do
        for o = 1, KILL do
            local l = react[w][o]
            for k = 1, l.n do
                l[k], l.hand[k] = nil, nil
            end
            l.n = 0
        end
    end
    for k = 1, #list do
        local d = list[k]
        local w, o, f = WHO[d.who], OUTCOME[d.outcome], d.now
        if w and o and type(f) == "function" then
            local l = react[w][o]
            l.n = l.n + 1
            l[l.n], l.hand[l.n] = setfenv(f, ctx), HAND[d.hand] or 0
        end
    end
end

----------------------------------------------------------------------------------------------------------------------
-- The tracked set: keys to indices, proxies, and each ability's `now` bound to the context.

I.OnBuild(function(def)
    for i = 1, FLY do -- the ability and aura indices are new: a projectile in flight lands nowhere
        I.Reset("now.build.flight", i)
    end
    flying = 0
    for r = 1, #def.resources do
        I.Reset("now.build.resource", r)
    end
    for k in pairs(abByKey) do
        abByKey[k] = nil
    end
    for k in pairs(auraByKey) do
        auraByKey[k] = nil
    end
    for k in pairs(resByKey) do
        rawset(NAMES, k, nil)
        resByKey[k] = nil
    end
    for k in pairs(NAMES.buff) do
        NAMES.buff[k], NAMES.debuff[k] = nil, nil
    end
    for k in pairs(NAMES.talent) do
        NAMES.talent[k] = nil
    end
    for k in pairs(NAMES.action) do
        NAMES.action[k] = nil
    end
    for k in pairs(NAMES.window) do
        rawset(NAMES.window, k, nil)
    end
    for k in pairs(totemSlot) do
        rawset(NAMES.totem, k, nil)
        totemSlot[k] = nil
    end
    for elem, slot in pairs(def.totemSlots or NO_SETTINGS) do -- a hand-built def may carry none
        totemSlot[elem] = slot
        rawset(NAMES.totem, elem, setmetatable({ slot = slot }, totemMeta))
    end
    local wins = def.windows or NO_SETTINGS -- a hand-built def may carry no `windows`
    for k = 1, #wins do
        rawset(NAMES.window, wins[k].key, reader(wins[k].key))
    end
    for a = 1, A.n do
        abByKey[A.key[a]] = a
        I.Reset("now.build.ability", a)
        A.known[a] = A.known[a] or false
        A.extra[a] = type(A.key[a]) == "string" and A.key[a]:sub(1, 6) == "track_"
        local obj = def.abilities[a]
        local f = obj.now -- the plain record's field (Engine/Schema/Tracked.lua)
        if type(f) == "function" and f == obj.handler then
            -- rebinding it would move the sim handler into the `now` context
            I.nowErrors, I.nowError = I.nowErrors + 1, "now: " .. tostring(A.key[a]) .. "'s now is its handler"
            f = false
        end
        A.now[a] = type(f) == "function" and setfenv(f, ctx) or false
        local c = obj.onCrit
        A.onCrit[a] = type(c) == "function" and setfenv(c, ctx) or false
        local l = obj.onLand
        A.onLand[a] = type(l) == "function" and setfenv(l, ctx) or false
        local av = obj.onAvoid
        A.onAvoid[a] = type(av) == "function" and setfenv(av, ctx) or false
        local fin = obj.now_finish
        if type(fin) == "function" and fin == obj.finish then -- as `now` and `handler`: one function, one environment
            I.nowErrors, I.nowError = I.nowErrors + 1, "now: " .. tostring(A.key[a]) .. "'s now_finish is its finish"
            fin = false
        end
        A.finish[a] = type(fin) == "function" and setfenv(fin, ctx) or false
        local imp = obj.now_impact
        if type(imp) == "function" and imp == obj.impact then -- as `now` and `handler`
            I.nowErrors, I.nowError = I.nowErrors + 1, "now: " .. tostring(A.key[a]) .. "'s now_impact is its impact"
            imp = false
        end
        A.impact[a] = type(imp) == "function" and setfenv(imp, ctx) or false
        A.lands[a] = obj.startsAtLanding == true
        rawset(NAMES.action, A.key[a], setmetatable({ a = a }, actionMeta))
    end
    rawset(NAMES, "settings", def.settings or NO_SETTINGS) -- the spec's settings as plain values, the core's copy
    bindReactions(def.reactions or NO_REACTIONS)
    for r = 1, #def.resources do
        local f = def.resources[r].refundOnAvoid
        refund[r] = type(f) == "number" and f > 0 and f <= 1 and f or 0
    end
    for a = 1, A.n do -- true: the resource's default share; a number: its own
        local obj = def.abilities[a]
        local f = obj.refundOnAvoid
        local r = def.abilitySlot[a] or 0
        if f == true then
            f = r > 0 and refund[r] or 0
        end
        A.refund[a] = type(f) == "number" and f > 0 and f <= 1 and f or 0
        A.refundNow[a] = obj.refundNowOnAvoid == true
    end
    for j = 1, #def.auras do
        local key = def.auras[j].key
        auraSpell[j] = def.auraIds[j][1]
        I.Reset("now.build.aura", j)
        local d = rawget(def.auras[j], "duration")
        auraDur[j] = type(d) == "number" and d or false
        auraFn[j] = type(d) == "function" and d or false
        local m = rawget(def.auras[j], "max_stack")
        auraMax[j] = type(m) == "number" and m or 1
        if key then
            auraByKey[key] = j
            NAMES.buff[key] = setmetatable({ unit = "player", spell = auraSpell[j] }, auraMeta)
            NAMES.debuff[key] = setmetatable({ unit = "target", spell = auraSpell[j] }, auraMeta)
        end
    end
    -- cooldown on event (`cooldownAfter`): the aura each ability's cooldown waits for (Families/Auras.lua's write
    -- starts it, Casts.lua's settle holds it)
    for j in pairs(I.cdAfter) do
        I.cdAfter[j] = nil
    end
    for a = 1, A.n do
        local j = auraByKey[def.abilities[a].cooldownAfter or false]
        A.waitsFor[a] = j or 0
        if j then
            I.cdAfter[j] = a -- shortcut: one ability per aura (every pack today); a list if two ever share one
        end
    end
    for r = 1, #def.resources do
        local d = def.resources[r]
        I.Reset("now.build.refund", r)
        if d.key then
            resByKey[d.key] = r
            rawset(NAMES, d.key, setmetatable({ type = d.type }, resourceMeta))
        end
    end
    for k = 1, #def.talents do
        local d = def.talents[k]
        NAMES.talent[d.key] = setmetatable({ spell = d.spell }, talentMeta)
    end
end)

----------------------------------------------------------------------------------------------------------------------
-- The trigger: our cast's automatic effects, then its `now`.

local function automatic(a, t, kind, o)
    local obj = A.obj[a]
    local r = A.slot[a]
    if r > 0 then -- an on-next-swing strike's success arrives with its swing, which is when it pays
        local c = I.CastCost(o, a)
        C.paid = c
        if c > 0 then
            -- at the cast's own time when its success folds late (staged, after a later direct observation): the
            -- spend's five-second window opens at the cast, not at the fold (GAP W)
            I.ResourceShift(r, -c, o.t < t and o.t or t, kind)
        end
        -- a charged cost modifier in scope loses a stack, even when its discount made the cast free (Modifiers.lua)
        if I.BaseCostOf(a) > 0 then
            I.SpendCostCharges(a, r, o.t < t and o.t or t, kind)
        end
    end
    -- from the cast's own time, as its spend: a success folded late starts its cooldown or recharge no later (GAP W);
    -- the GCD below stays at the fold's time (the safe side: never believed ready early)
    local at = o.t < t and o.t or t
    if A.ch[a] then
        local recharge = type(obj.recharge) == "number" and obj.recharge or 0
        local ch, nx = VS.Charges(A.id[a], at) -- the recharges finished since the last sample, caught up to the cast
        local charges, nextAt = ch.est - 1, nx.est
        if nextAt <= at then
            nextAt = at + recharge -- it was at max: the recharge starts at the cast
        end
        I.ChargesModel(a, charges > 0 and charges or 0, nextAt, t, kind)
    else
        local cd = I.CooldownOf(a, at) -- a function cooldown in the belief's context (Families/Casts.lua)
        if cd > 0 and A.waitsFor[a] == 0 then -- one that waits for an aura starts from that aura's write (Auras.lua)
            I.CooldownModel(a, at + cd, cd, at, kind)
        end
    end
    if A.gcdKind[a] > 0 then
        local start = t
        if kind == CAST and A.castStartT[a] > 0 and A.castStartT[a] < t then
            start = A.castStartT[a] -- a hard cast's GCD began at its start
        end
        local len = I.GcdLen(a, t, start < t and start or at) -- its kind's, modifiers judged at its opening (Casts.lua)
        if start + len > t then
            I.GcdModel(start + len, t, kind)
        end
    end
end

--- Runs a window's bound evaluator f in the shared context at belief time t, reads only (the verbs stay inert): true
--- only for a plain `true` answer, and whether it ran clean. A raise is counted and reads false; `raised` (it raised
--- before) skips the call. Allocates nothing.
function I.NowEval(f, t, raised)
    if raised then
        return false, false
    end
    local ok, v = I.Guard(f, t)
    if not ok then
        return false, false
    end
    local api = I.api
    return not (api and api.issecretvalue(v)) and v == true, true
end

-- Runs ability a's bound function f in the shared context at belief time t; an error is counted, never raised.
local function call(f, a, t)
    curA = a
    I.NowAt(t) -- before `live`: a raise in the context's reads leaves the verbs inert
    live = true
    local ok, err = pcall(f)
    live = false
    I.nowRuns = I.nowRuns + 1
    if not ok then
        I.nowErrors, I.nowError = I.nowErrors + 1, err
    end
end

-- Runs who's reactions to outcome slot o at the outcome's time t: no ability (curA 0), its writes no avoid's to undo
-- (journal off, as an `onCrit`). Never through `run`: no cast, step, strict end, cooldown or GCD. `hand` (a swing's,
-- 1 or 2; nil elsewhere) passes a reaction whose hand is 0 or equal. Allocates nothing.
local function fire(w, o, t, hand)
    local l = o > 0 and react[w][o]
    if not l or l.n == 0 then
        return
    end
    journal, asOf, reactHand, onUs = false, true, hand or false, w == WHO.player
    for k = 1, l.n do
        local hk = l.hand[k]
        if hk == 0 or hk == hand then
            call(l[k], 0, t)
            I.reactionsRun = I.reactionsRun + 1
        end
    end
    journal, asOf, reactHand, onUs = true, false, false, false
end

-- Ability a's travel to the target (s): the believed distance (the range bracket's middle, Families/Enemies.lua) over
-- its velocity (wowsims's TravelTime: distance / missile speed); 0 with no velocity or no range known. Second: how much
-- longer it may be (the bracket's far end; with no range known 40 yd, every spell range).
-- shortcut: an unknown range lands at the cast (the old timing, early by the flight); upgrade with the ticket's learned
-- lag (Events/Tickets.lua T.LagOf) if a live trace shows ranged casts with no bracket
local function travel(a)
    local v, r = A.velocity[a] or 0, VS.TargetRange()
    if v > 0 and (r.conf or 0) > 0 then
        return r.est / v, (math.max(math.min(r.hi, 40), r.est) - r.est) / v
    end
    return 0, v > 0 and 40 / v or 0
end

-- Whether the mob entry i was cast at is the target now.
local function onTarget(i)
    return F.slot[i] == 0 or F.slot[i] == I.curSlot
end
-- Entry i's projectile lands: its `now_impact` runs at that time, on the mob it was cast at, no strike's to undo. Allocates
-- nothing.
local function landOne(i)
    if F.wait[i] then
        F.wait[i], flying = false, flying - 1
    end
    F.j[i] = 0
    landing, I.landCastT, journal = i, F.t[i], false
    pinned = onTarget(i) and 0 or F.slot[i]
    rawset(NAMES, "cast_id", F.id[i])
    I.LandingRegen(F.at[i])
    call(A.impact[F.a[i]], F.a[i], F.at[i])
    I.LandingRegen(F.at[i], F.dev[i], F.t[i])
    rawset(NAMES, "cast_id", 0)
    landing, I.landCastT, journal, pinned = 0, math.huge, true, 0
    I.ShareRead()
end
-- Every projectile in flight whose landing is at or before t lands, the earliest first.
local function land(t)
    while flying > 0 do
        local i = 0
        for k = 1, FLY do
            if F.wait[k] and F.at[k] <= t and (i == 0 or F.at[k] < F.at[i]) then
                i = k
            end
        end
        if i == 0 then
            return
        end
        landOne(i)
    end
end
-- Ability a's projectile, cast at t with cast ID id, takes a free entry, else the oldest landed one (its miss row is
-- long due), else the first in flight lands now. A mob whose slot was forgotten since the cast's start gets nothing.
local function launch(a, t, id)
    local s, i = I.CastSlot(a, t), 1
    if s < 0 then
        return
    end
    for k = 2, FLY do
        if F.wait[i] and not F.wait[k] or F.wait[i] == F.wait[k] and F.at[k] < F.at[i] then
            i = k
        end
    end
    if F.wait[i] then
        F.at[i] = t
        landOne(i)
    end
    local fly, dev = travel(a)
    F.a[i], F.t[i], F.id[i], F.at[i], F.slot[i] = a, t, id, t + fly, s == 0 and I.curSlot or s
    F.dev[i] = dev
    F.wait[i], F.j[i], flying = true, 0, flying + 1
end
-- The later landing whose write lies right on the one that left aura j's serial at `ser` on slot s, or nil.
local function above(ser, j, s)
    for k = 1, FLY do
        if F.a[k] > 0 and not F.wait[k] and F.j[k] == j and F.slot[k] == s and F.ser0[k] == ser and F.ser1[k] > ser then
            return k
        end
    end
end
-- Entry i's landing never was (its own avoid's row came after our estimate), found at t: its aura goes back as it was
-- and the later landings on it run again. Nothing goes back once another write (a spend, a close) or a read of the
-- aura followed the landings: that is the truth. Allocates nothing.
-- shortcut: a mob left between the landing and the row keeps the stack in its memory; upgrade with an undo there if a
-- trace shows it
local function unland(i, t)
    local j, s, ser = F.j[i], F.slot[i], I.auras.ser[2]
    if j == 0 or not onTarget(i) then
        return
    end
    local seen, top = I.auras.rec[2][j].last.observed, F.ser1[i]
    if seen.event == Obs.Read and seen.t >= F.at[i] - I.SAME_FRAME then
        return
    end
    local k = above(top, j, s)
    while k do
        top = F.ser1[k]
        k = above(top, j, s)
    end
    if ser[j] ~= top then
        return
    end
    I.Fact() -- the cast's believed results change, as an avoid undo's
    local rec = VS.Aura("target", auraSpell[j], t)
    local was, back = rec and rec.est or 0, F.e[i] > t and F.e[i] or 0
    I.AuraModel(2, j, F.ap[i], back, back > 0 and F.st[i] or 0, t, Obs.Avoided, true)
    if back > 0 then
        ser[j] = F.ser0[i] -- that application again, for an earlier landing's own row
    else
        I.AuraUndone(j, F.t[i], F.e[i], t)
    end
    I.Log.Aura(2, j, auraSpell[j], was, back, t)
    top = F.ser1[i]
    k = above(top, j, s)
    while k do
        top = F.ser1[k]
        landOne(k)
        k = above(top, j, s)
    end
end
I.On(Obs.Avoided, function(o, t)
    for i = 1, FLY do
        if o.a > 0 and F.a[i] == o.a and F.t[i] == o.b then
            F.a[i] = 0 -- one row a cast
            if F.wait[i] then
                F.wait[i], flying = false, flying - 1
            else
                unland(i, t)
            end
        end
    end
end)
I.On(Obs.Landed, function(o)
    for i = 1, FLY do
        if F.wait[i] and F.a[i] == o.a and F.t[i] == o.b then
            F.at[i], F.dev[i] = math.min(F.at[i], o.t), 0 -- shown: no doubt left
            land(o.t)
        end
    end
end)
-- Its mob died or left the memory (slot o.a; 0 the target): nothing lands, and nothing is left to undo.
local function dropAt(slot)
    for i = 1, FLY do
        if F.a[i] > 0 and F.slot[i] == slot then
            flying = F.wait[i] and flying - 1 or flying
            F.a[i], F.wait[i] = 0, false
        end
    end
end
I.On(Obs.TargetGone, function(o)
    dropAt(o.a)
    if o.a == 0 then
        dropAt(I.curSlot)
    end
end)
I.On(Obs.TargetSwap, function()
    dropAt(0) -- a target with no memory slot is gone with the swap
end)

local function run(o, t)
    land(o.t)
    local a = o.a
    if not A.obj[a] or not A.key[a] or A.extra[a] then
        return
    end

    -- (L1848) a cast that opens no ticket (expects none, Events/Tickets.lua: a self-buff such as a cooldown) has
    -- no avoid row: the latest avoidable cast keeps its undo and point fact (its late row may follow), and this cast's
    -- writes and cost are no avoid's to undo or refund; its gain of the fact's own slot ends the fact (shift, review I2)
    -- shortcut: an off-GCD cast that opens a ticket (a strike after an avoid) still takes the journal; upgrade (a journal per
    -- ticket) if a trace shows a landed builder's record dropped after one
    local own = A.expKind[a] ~= I.Expect.NONE
    local keep = C.paid
    if own then
        pointSilent(t) -- the last cast's undo is about to go: an avoid it still holds gets the rows' verdict first
        C.a, C.t, C.swap, C.paid, C.n = a, o.t, I.curSwapN, 0, 0
        C.nowE, C.nowL, C.nowH = 0, 0, 0
        C.gainE, C.gainL, C.gainH = 0, 0, 0
    end
    local started = o.kind == CAST and A.castStartT[a] or 0 -- read before `automatic` and the line after clear it
    automatic(a, t, o.kind, o)
    local cs, R = A.slot[a], I.res
    if not own then
        C.paid = keep -- automatic's `paid` is the latest avoidable cast's
    elseif cs > 0 then
        C.castE, C.castL, C.castSp, C.castPin = R.est0[cs], R.lo0[cs], R.spends[cs], R.pinT[cs]
        C.castRaised = R.raised[cs]
        if C.paid > 0 and A.refund[a] > 0 or A.refundNow[a] then
            if rfT[cs] >= 0 and rfT[cs] + rowWindow() > rfOld[cs] then
                rfOld[cs] = rfT[cs] + rowWindow() -- an earlier cast's row may still come for the server's refund
            end
            rfT[cs] = o.t
        end
    end
    A.castStartT[a] = 0 -- consumed: a later instant cast of the same ability starts its own GCD
    I.castsRun = I.castsRun + 1
    I.WindowCast(a, t) -- the stepped and strict windows' one per-cast hook (Families/Windows.lua), before the `now`
    if A.now[a] then
        rawset(NAMES, "cast_start", started)
        rawset(NAMES, "instant", started == 0)
        rawset(NAMES, "cast_id", A.ids[a][o.c] or A.id[a] or 0) -- `c`: the cast ID's place (Sources/Casts.lua)
        flight = A.lands[a] and travel(a) or 0
        pinned = I.CastSlot(a, o.t)
        local s, R = A.slot[a], I.res
        local e, l, h = R.est0[s], R.lo0[s], R.hi0[s] -- nil with no slot (s 0): not read
        emptyR, emptyTop = s, s > 0 and R.hi0[s] or 0
        journal, ticketless = own, not own
        call(A.now[a], a, t)
        journal, ticketless = true, false
        -- shortcut: a `now` that spends the whole pool and also calls mayGain keeps hi over 0 (the lift), so this misses
        -- it; only a swing-paid slot needs it and no pack declares mayGain there (a range instead); net the lift if one does
        if emptyTop > 0 and R.hi0[emptyR] <= 0 then -- the `now` spent the whole pool (L1793): a swing before it was in it
            I.Emptied(emptyR, o.t)
        end
        emptyR = -1
        pinned = 0
        if s > 0 and own then -- the belief's own numbers (never a secret)
            local de, dl, dh = e - R.est0[s], l - R.lo0[s], h - R.hi0[s]
            if A.refundNow[a] then -- what it took (a gain nets nothing back here)
                C.nowE0, C.nowL0, C.nowPin = e, l, R.pinT[s]
                C.nowLE, C.nowLL, C.nowLH = R.liftE[s], R.liftL[s], R.liftH[s]
                C.nowE, C.nowL, C.nowH = de > 0 and de or 0, dl > 0 and dl or 0, dh > 0 and dh or 0
                C.nowSp = R.spends[s]
            end
            C.gainE, C.gainL, C.gainH = de < 0 and -de or 0, dl < 0 and -dl or 0, dh < 0 and -dh or 0
            C.gainPin, C.gainTop, C.gainBand = R.pinT[s], R.topT[s], R.bandAt[s]
        end
        flight = 0
        rawset(NAMES, "cast_start", 0)
        rawset(NAMES, "instant", false)
        rawset(NAMES, "cast_id", 0)
        if ptEnd then -- (re-review R2) after the cast's effects, outside its `now`
            -- (L2053) a builder's fact stays open on its base raised by that gain while the builder's point still
            -- has room under the max (a late point then still reads as its rise); else, or a finisher's fact, it ends
            -- silently: the held row's undo (and onAvoid), the rows' verdict
            local v0 = C.ptV0 + ptAdd
            ptEnd, ptAdd = false, 0
            if C.ptDir > 0 and v0 < I.res.max[C.ptR] then
                C.ptV0 = v0
            else
                pointSilent(t)
            end
        end
        I.ShareRead() -- the `now` may have moved what a regen share reads (Families/Resources.lua)
    end
    if A.impact[a] then
        launch(a, o.t, A.ids[a][o.c] or A.id[a] or 0)
    end
end
-- CastSuccess only: a channel stages ChannelStart and CastSuccess both (Sources/Casts.lua), and must run once.
I.On(Obs.CastSuccess, run)

-- Our cast's own crit (Events/Rows.lua, GAP T): the ability's `onCrit` runs in the same context, its writes `modelled` at
-- the crit's row (what a crit gives, such as extra rage, is the class file's to declare). Allocates nothing.
I.On(Obs.Crit, function(o)
    fire(2, CRIT, o.t) -- first: the target's crit reactions (a 0: our white swing's, Rows stages it once final)
    local a = o.a
    if A.onCrit[a] and A.key[a] and not A.extra[a] then
        journal = false
        call(A.onCrit[a], a, o.t)
        journal = true
    end
end)

-- A channel's `now_finish` (aura audit C11): the channel in progress (ability index, 0 none) and its believed end, from
-- its start (Sources/Casts.lua stages it only with plain times) and pushbacks; a stop within FINISH_TOL of that end
-- ran it full (wowsims: the last tick lands at the end), so its `now_finish` runs at the stop, its writes no avoid's
-- to undo. A stop earlier (a break, a clip), later than FINISH_LATE past the end, or a channel with no plain start runs
-- nothing (dim: never a full channel assumed). Allocates nothing.
local FINISH_TOL = I.Lat.lag("channel.stop") -- UNMEASURED: CHANNEL_STOP at a full channel's end is read at or after it
local FINISH_LATE = 0.5 -- a stop later than this past the end is another channel's (one whose start was secret)
local chanA, chanEnd = 0, 0
local stopA, stopT = 0, -1 -- the last stopped channel and its stop's time (a kill in the same instant still sees it)
I.On(Obs.ChannelStart, function(o)
    chanA, chanEnd = o.a, o.b
end)
I.On(Obs.ChannelUpdate, function(o)
    if o.a == chanA then
        chanEnd = o.b
    end
end)
I.On(Obs.ChannelStop, function(o)
    local a = chanA
    if o.a ~= a then
        return
    end
    chanA, stopA, stopT = 0, a, o.t
    if A.finish[a] and A.key[a] and not A.extra[a] and o.t >= chanEnd - FINISH_TOL and o.t <= chanEnd + FINISH_LATE then
        journal = false
        call(A.finish[a], a, o.t)
        journal = true
    end
end)

-- Our kill (Sources/Units.lua): the target "kill" reactions run at it when the victim yields XP, the client's grey
-- line (L695, Fable decision 5): a plain UnitIsTrivial false only (a nil or secret answer stages nothing). The
-- reactions read `victim_channel`: our channel in progress (or stopped at this very instant: a kill ends the channel,
-- and the stop may be read first) when the victim is our target. shortcut: "our target" stands for "the channel's
-- target" (a retarget mid-channel names the wrong mob); upgrade with the channel's target GUID if a pack needs it.
I.On(Obs.Kill, function(o)
    if o.a == 0 then
        local a = chanA ~= 0 and chanA or stopT == o.t and stopA or 0
        rawset(NAMES, "victim_channel", o.b == 1 and A.key[a] or false)
        fire(2, KILL, o.t)
        rawset(NAMES, "victim_channel", false)
    end
end)

-- Our cast's own landed hit (Events/Rows.lua, aura audit C10): the ability's `onLand` runs at it, its writes `modelled`
-- there and no avoid's to undo (a gain only a landed hit gives, as a mana return). Allocates nothing.
I.On(Obs.Landed, function(o)
    local a = o.a
    settled(a, o.b)
    if A.onLand[a] and A.key[a] and not A.extra[a] then
        journal = false
        call(A.onLand[a], a, o.t)
        journal = true
    end
end)

-- Our cast's own avoid (Events/Rows.lua): the latest cast, when it is the one avoided, loses the target auras its `now`
-- wrote (each back as it was, when the target is still the cast's) and gets back the ability's `refundOnAvoid` share of
-- the cost it paid, plus, with `refundNowOnAvoid`, what its `now` took from that slot (est, floor and top each their
-- own: L1237), in one refund; both `modelled` at the outcome. Any other cast's avoid changes nothing (its effects are
-- no longer the latest's to undo). The cooldown,
-- the GCD and the player auras stay (an avoided ability still triggers them), except what the ability's `onAvoid`
-- takes back (a buff only its landing gives), run after the undo. A full resist or immunity (I.UNLANDED: the ability
-- did not apply; a same-frame tie too) gets the target undo and loses its landing-only `now` gain (L1845): no
-- `onAvoid`, no refund (unmeasured in game). Allocates nothing.
local DEFLECT, EVADE, UNLANDED = I.HitKind.DEFLECT, I.HitKind.EVADE, I.UNLANDED
-- Forgets the CDM verdict's refund memory of the cast of ability a at castT on every target record it wrote (L1029):
-- refunded, avoided with no refund, or proven landed. Allocates nothing.
-- (MAY-HI) What of the `now`'s gain of the top an avoid's undo takes back: all of it while no fact has set slot r's top
-- since the `now` (a short answer or a pin: R.topT, R.pinT; a band: R.bandAt), no live band holds it and hi is under the
-- max, as drop()'s rule; else none: that fact's top already holds the pool without the gain (a chance gain's whole
-- lift, mayGain) and taking it off could pass under the truth, so hi stays (wide at most) until the next answer. A
-- certain gain's (`gain`) top is guarded the same way.
-- shortcut: as drop()'s, a top that reached the max and then fell by a ticketless spend still has the whole gain taken
-- off; upgrade if a hi-under row traces there
local function topBack(r)
    local R = I.res
    if R.topT[r] ~= C.gainTop or R.pinT[r] ~= C.gainPin or R.bandAt[r] ~= C.gainBand or R.bandOn[r] then
        return 0
    end
    return R.hi0[r] < R.max[r] and C.gainH or 0
end

local function forget(a, castT)
    for j = 1, I.auras.nAura do
        if vA[j] == a and vT[j] == castT then
            vA[j] = 0
        end
    end
end
-- The latest cast's undo: ability a cast at castT, avoided with I.HitKind c (or I.UNLANDED) at its row's time rowT,
-- applied at t. `late`: the point fact's, at the settle after the drain's reads (L1832). A negative c: a swing of ours
-- may own the avoid, so est takes the refund (the likely reading), hi both readings, lo neither. Allocates nothing.
local function undo(a, castT, c, rowT, t, late)
    local unsure = c < 0
    C.a = 0
    settled(a, castT)
    forget(a, castT) -- refunded here: the CDM verdict's refund (I.VerdictRefund) gives it nothing more
    -- (L1810 F4b, L1770) a record this cast's `now` wrote whose Cooldown Manager item lit since the cast (even if dark
    -- or hidden again by its row: lane R13): it landed, so
    -- the avoid is another's in its frame (the owner's tie ruling gave it the cast): no onAvoid, no refund. The undo
    -- still runs: its close lets the lit item re-open the record at the next poll as the light's own application (Hekili's
    -- missable hook drops the cast's, Engine/Schema/Spec/Abilities.lua trackMisses)
    local lit = false
    for k = 1, I.curSwapN == C.swap and C.n or 0 do
        lit = lit or I.LandedSince(I.AURA_UNIT + C.j[k], castT)
    end
    -- the avoid undo is a fact (lane R14, Pr-5: the cast's believed results change); lit, the avoid is another's and
    -- the undo bookkeeping the light re-opens (a rage pack's loop: a white swing's MISS row given to a debuff
    -- showed that debuff a publish). (L2061) A full resist that closes no record changes nothing here (its gain
    -- take-back below counts its own)
    local n = I.curSwapN == C.swap and C.n or 0 -- another target since the cast: its auras are not these
    if not lit and (c ~= UNLANDED or n > 0) then
        I.Fact()
    end
    for k = 1, n do
        local j = C.j[k]
        local rec = VS.Aura("target", auraSpell[j], t)
        local was, back = rec and rec.est or 0, C.e[k] > t and C.e[k] or 0
        I.AuraModel(2, j, C.ap[k], back, back > 0 and C.st[k] or 0, t, Obs.Avoided, true)
        if back == 0 then
            I.AuraUndone(j, castT, C.e[k], t) -- a close: an item lit since the cast re-opens it at once (Sources/Auras.lua)
        end
        I.Log.Aura(2, j, auraSpell[j], was, back, t)
    end
    I.avoidsRun = I.avoidsRun + 1
    if lit then
        return
    end
    -- UNLANDED (a full resist or immunity, or a same-frame tie): no onAvoid, no refund; only the landing-only gain
    -- below goes back (L1845)
    local un = c == UNLANDED
    -- onAvoid runs before the give-back check (L1295): a spend from the slot here counts as a spend since the cast and
    -- cuts the refund to the share (est low, the safe side); an onAvoid that spends back its own `now` gain does that
    -- (REFUND-B) what it took off the cost's slot's est and lo, when no spend came between the cast and it (oSp)
    local r, oE, oL, oSp = A.slot[a], 0, 0, -1
    if A.onAvoid[a] and not un then
        local R = I.res
        if r > 0 then
            oE, oL, oSp = R.est0[r], R.lo0[r], R.spends[r]
        end
        journal = false
        call(A.onAvoid[a], a, rowT)
        journal = true
        if r > 0 then
            oE, oL = oE - R.est0[r], oL - R.lo0[r]
        end
    end
    -- a measurement of the slot since the cast, folded before this settle (a plain read; a 1% band, its time
    -- R.bandAt), already holds the refund: none on top of it
    if late and r > 0 and (I.res.plainT[r] >= castT or (I.res.bandOn[r] and I.res.bandAt[r] >= castT)) then
        r = 0
    end
    -- (L1832) what the `now` gained the slot goes back out, as no spend (I.Unrefund: the refund below still sees no
    -- spend since the cast): only a landing gives it (wowsims grants it in its finisher code, on a landing).
    -- First, so a short answer's top since the cast clamps the refund against the pool without it. Its pin since the
    -- cast took it whole (pinDelta). Only an ability whose avoid refunds (`refundOnAvoid`: what it does needs the
    -- landing) loses it; one with no refund keeps its gain (one whose gain the cast itself gives, not its landing). An ability with
    -- an `onAvoid` takes back its own (a next-swing ability's own proc gains), not again here. UNLANDED (L1845): a
    -- full resist or immunity gives no landing either, and a same-frame tie's avoid (Events/Rows.lua `avoided`, staged
    -- UNLANDED) leaves the landing unknown: est and lo lose the gain, hi keeps it (holds both outcomes). Each side's gain counts alone (L2163: a gain clamped at the max took
    -- none of hi, est and lo still took it).
    -- shortcut (review M6): "refundOnAvoid" stands for "its `now` gain needs the landing", a proxy true of every pack
    -- today, not a declaration; upgrade with the pack field registry lane (pack-declares-specifics)
    -- shortcut (review M3, ledger L1844): an exact pin between the cast and a late row already holds the pool without
    -- the gain, and this takes it off again: est low by the gain until the next answer (rare: a sure finisher gain, an
    -- avoided finisher, a flip pin inside the row's lag); upgrade with the late-row harness arm or a live snapshot
    if r > 0 and (C.gainE > 0 or C.gainL > 0 or C.gainH > 0) and A.refund[a] > 0 and not A.onAvoid[a] then
        I.Unrefund(r, C.gainE, C.gainE, C.gainL, (un or unsure) and 0 or topBack(r), t, C.gainPin, true)
        I.res.castGain[r] = I.res.castGain[r] - C.gainE -- a cast's declared gain no longer explains a flip
        if un and n == 0 then
            I.Fact()
        end
    end
    if un then
        return
    end
    local d = r > 0 and C.paid * A.refund[a] or 0
    local dL, dH = nil, nil -- I.Refund's: d each
    if unsure then
        dL, dH = 0, d
    end
    -- the `now`'s take comes back unless a pin since the cast (a plain read, a crossing) already measured the pool;
    -- a usable answer since (the poll's rung, every drain) only bounds it from below: the floors (I.Refund's fE, fL)
    -- and the rung's lift it explains (I.LiftExplained). A spend from the slot since (a reaction's) reset the marks
    -- that say an answer already holds part of it: no take back then (est low, the safe side).
    -- shortcut: that case gives back the share only; upgrade (the take less the lift since the cast) if a pack's
    -- reaction spends from the slot an avoid refunds
    if r > 0 and C.nowH > 0 and I.res.pinT[r] == C.nowPin and I.res.spends[r] == C.nowSp then
        local l = dL or d + C.nowL
        I.Refund(r, d + C.nowE, t, false, l, d + C.nowH, C.nowE0 + d, not unsure and C.nowL0 + d or nil, castT)
        I.LiftExplained(r, C.nowLE, C.nowLL, C.nowLH, d + C.nowE, l, d + C.nowH)
    elseif r > 0 and d > 0 and late and I.res.spends[r] == C.castSp then
        -- the point fact's undo comes a drain or more after the row would have: a usable answer since only bounded the
        -- refunded pool, so the slot after the cast's spend plus the share is a floor (I.Refund's fE, fL); est adds the
        -- least regen since, lo none (continuous regen runs ahead of a ticking pool: lo would pass the truth)
        local g = I.RegenLo(r, castT, t - castT)
        I.Refund(r, d, t, false, dL, dH, C.castE + d + g, not unsure and C.castL + d or nil, castT)
    elseif r > 0 and d > 0 then
        -- at the fold; the answers since the cast's spend already saw it. (L2058) Past another spend since the cast (a
        -- ticketless cast's: it reset the marks that say so), an answer since that raised the slot already held it
        -- (the verdict's `held`, L1096)
        local R = I.res
        local held = R.spends[r] ~= C.castSp and R.raised[r] ~= C.castRaised
        if held and oSp == C.castSp then
            -- (REFUND-B) the only spend since is the cast's own onAvoid's (its `now` gain taken back): the answer's
            -- raise may be under the refund (a usable floor the pool without it meets too), so the slot after the
            -- cast's spend plus the share is a floor (the late branch's fE, fL), est with its `now` gain and lo
            -- without it, each less what the onAvoid took
            I.Refund(r, d, t, true, dL, dH, C.castE + C.gainE + d - oE, not unsure and C.castL + d - oL or nil, castT)
        else
            I.Refund(r, d, t, held, dL, dH, nil, nil, castT)
        end
    end
    -- a pin since the cast already held the server's refund (at the success): the window after it would count it again
    if r > 0 and (d > 0 or C.nowH > 0 or C.gainH > 0) and I.res.pinT[r] ~= C.castPin then
        I.res.pinValid[r] = false
    end
    -- the pool its `now` spent came back: a swing before the cast pays again; a newer mark (a ticketless cast's that
    -- emptied the pool again since, L2064) is that cast's and stays
    if r > 0 and C.nowH > 0 and I.res.emptyT[r] <= castT then
        I.Emptied(r, -1e9)
    end
end

-- (SPEND-HI, L2127, owner belief-range-is-a-range) While the point fact holds the latest cast's own avoid row, its
-- outcome is unknown: hi carries what that avoid's undo would give the cost's slot at most (the share, plus the
-- `now`'s take with refundNowOnAvoid, less the `now`'s gain the undo takes back: the gross; a pin, read, band or short
-- top since the cast makes the undo give less, so the lift is wide then, L2152 M3), est and lo nothing (no fact yet).
-- lift() at the hold, drop() before every exit of it, so each decision then runs on the slot as before. hi only,
-- through the bounded writer: "shift" adds to hi alone, "unrefund" takes it off and keeps hi at est or above.
-- Allocates nothing.
-- (SPEND-LO, L2153) The floor's mirror: a `now` gain the undo takes back past what it gives (a finisher's
-- gain of 25 against its avoided spend's refund of 20) is no fact either, so lo leaves out that excess while held (the gain's
-- floor less the share and the `now`'s floor take).
-- A full resist or immunity (UNLANDED, L1845) lifts no top (its undo refunds nothing) and lowers lo by the gain alone.
-- shortcut: the cast -> row window with no row yet keeps every refundable cast's old ceiling gap (the server refunds
-- at the success) and its floor gap (a landing-only gain in lo); upgrade if the hi-under or lo-over rows trace there
local function lift()
    local a = C.a
    local r = a > 0 and A.slot[a] or 0
    if r == 0 then
        return
    end
    local un = C.hC == UNLANDED
    local back = A.refund[a] > 0 and not A.onAvoid[a] -- the undo takes the `now`'s gain back
    local d = un and 0 or C.paid * A.refund[a]
    local x = un and 0 or d + C.nowH - (back and C.gainH or 0)
    local y = (back and C.gainL or 0) - (C.hC < 0 and 0 or d + (un and 0 or C.nowL)) -- under 0: a swing may own it
    local R = I.res
    C.liftTop, C.liftPin, C.liftBand, C.liftRaised = R.topT[r], R.pinT[r], R.bandAt[r], R.raised[r]
    if x > 0 then
        local h = R.hi0[r]
        I.ResourceApply(r, "shift", nil, nil, x)
        C.liftR, C.liftX = r, R.hi0[r] - h
    end
    if y > 0 then
        local l = R.lo0[r]
        I.ResourceApply(r, "shift", nil, -y, nil)
        C.lowR, C.lowX, C.lowSp = r, l - R.lo0[r], R.spends[r]
    end
end
-- The lift comes off only while no fact has set the slot's top since (a short answer or a pin: R.topT; a pin: R.pinT;
-- a band: R.bandAt), no live band holds the slot (a band not one point wide re-asserts every drain with its stamp
-- unchanged, cutting hi and raising lo unseen: stage 25 Fable N2) and hi is under the slot's max: that fact's top is a
-- true bound on the pool, and a top at the max may hold less of the lift than it took (regen clamped), so taking it
-- off either could pass under the truth; it stands (wide at most) until the next answer. The lowered floor comes back
-- only while, besides, no answer raised it (R.raised) and nothing spent from the slot (a spend's clamp at 0 may have
-- taken less than it should): else lo stays low (wide at most).
-- shortcut: a top that reached the max and then fell by a spend inside the hold (a ticketless cast's: an own cast ends
-- the hold first) still has the whole lift taken off; upgrade if a hi-under row traces there
-- A ticketless `now` that sets the slot (resetResource) inside the hold marks R.topT too (I.ResourceSet, L2379): neither
-- part comes back after it.
local function drop()
    local r, s = C.liftR, C.lowR
    if r == 0 and s == 0 then
        return
    end
    C.liftR, C.lowR = 0, 0
    local R, k = I.res, r > 0 and r or s
    if R.topT[k] ~= C.liftTop or R.pinT[k] ~= C.liftPin or R.bandAt[k] ~= C.liftBand or R.bandOn[k] then
        return
    end
    if r > 0 and R.hi0[r] < R.max[r] then
        I.ResourceApply(r, "unrefund", nil, nil, -C.liftX)
    end
    if s > 0 and R.raised[s] == C.liftRaised and R.spends[s] == C.lowSp then
        I.ResourceApply(s, "shift", nil, C.lowX, nil)
    end
end

pointSilent = function(t)
    local a = C.ptA
    C.ptA = 0
    drop()
    if C.held then
        C.held = false
        if a == C.a and C.ptT == C.t then
            undo(a, C.ptT, C.hC, C.hT, t, true)
        end
    end
end

-- (L1832) An avoid of a cast the point fact proved landed went out as the cast's SPELL_MISSED (Events/Rows.lua), and
-- Hekili's missable hook drops a record applied at the cast's stamp (Engine/Schema/Spec/Abilities.lua trackMisses):
-- each record its `now` wrote re-opens at t, its expiry and stacks kept (as F4b's light re-opens one, L1810). Allocates
-- nothing.
local function reopen(t)
    local any = false
    for k = 1, I.curSwapN == C.swap and C.n or 0 do
        local j = C.j[k]
        local rec, st = VS.Aura("target", auraSpell[j], t)
        if rec and rec.est > t then
            I.AuraModel(2, j, t, rec.est, st or 1, t, Obs.Landed, true)
            any = true
        end
    end
    if any then
        I.Fact() -- the point fact proved a held avoid another's (lane R14): a record came back (none: no fact)
    end
end

I.On(Obs.Avoided, function(o, t)
    fire(2, OUTCOME_OF[math.abs(o.c)] or 0, o.t) -- first: the target's reactions, at the outcome's row
    if math.abs(o.c) == DEFLECT or math.abs(o.c) == EVADE then -- staged for reactions only (Events/Rows.lua REACTED): no undo, no refund
        forget(o.a, o.b) -- nor by the verdict: the avoid path refunds none here (review 1b)
        return
    elseif o.a ~= C.a or o.b ~= C.t then
        -- shortcut (L1832): a cast between a landed builder and this late row (off the GCD, inside the row's ~0.47 s)
        -- took the undo journal, so its records do not re-open and Hekili's missable hook drops them as before the
        -- point fact; upgrade (keep the builder's journal past an off-GCD cast) if a trace shows it
        return
    elseif C.ptA == o.a and C.ptT == o.b then -- (L1832) the point fact decides: held until the settle, or another's
        if C.ptGo == 0 and not C.held then
            C.held, C.hC, C.hT = true, o.c, o.t
            lift()
        elseif C.ptGo == 1 then -- decided landed before this row (live: the point in the success's frame, rows ~0.47 s on)
            reopen(t)
        end
        return
    end
    undo(o.a, o.b, o.c, o.t, t)
end)

-- (L1832) The point fact's decision at t: risen, landed (a held avoid is another's); no rise (see above), avoided (undone
-- as a miss when no avoid of its own came: the kind only gates the refund and no reaction runs); a fall, a secret read
-- or a swap, silent. It runs at the slot's read, in poll 1, so an undo comes before the drain's 1% bands and usable
-- answers (polls 1.6 and 2), as an avoid row's would: after them, those answers read as already holding the refund
-- (I.Refund) and it is lost. At the settle (`final`), no plain read past PT_AVOID is silent. Allocates nothing.
local MISS = I.HitKind.MISS
-- The fact's slot read moved the way its `now` did (risen for a gain, fallen for a spend): the landing.
local function moved()
    return C.ptVT >= C.ptT and (C.ptDir > 0 and C.ptV > C.ptV0 or C.ptDir < 0 and C.ptV < C.ptV0)
end
local function decide(t, final)
    if C.ptA == 0 or C.ptGo ~= 0 then
        return
    elseif I.curSwapN ~= C.ptSwap or C.ptVT == -2 then
        return pointSilent(t)
    elseif moved() then
        drop()
        if C.held then
            reopen(t)
        end
        C.ptGo, C.held = 1, false
        forget(C.ptA, C.ptT) -- proven landed: no CDM verdict refunds it
        settled(C.ptA, C.ptT)
    elseif C.ptDir > 0 and C.ptV == C.ptV0 and C.ptVT - C.ptT >= PT_AVOID - 1e-6 then
        local a, held = C.ptA, C.held
        C.ptA, C.held = 0, false
        drop()
        if a == C.a and C.ptT == C.t then -- not already consumed (the CDM verdict's refund, I.VerdictRefund)
            undo(a, C.ptT, held and math.abs(C.hC) or MISS, held and C.hT or C.ptVT, t, true) -- the fact is sure
        end
    elseif final and t - C.ptT >= PT_AVOID - 1e-6 then
        pointSilent(t)
    end
end
-- The fact's read: the latest read of the slot at or after the cast; a secret one (the target-bound read's substituted
-- 0, Sources/Power.lua I.readPlain) is none.
I.On(Obs.Read, function(o, t)
    local r = o.a
    if o.c == I.ReadOf.Resource and I.readPlain[r] and o.t > rdT1[r] then
        rdV2[r], rdT2[r], rdV1[r], rdT1[r] = rdV1[r], rdT1[r], o.b, o.t
    end
    if C.ptA ~= 0 and o.c == I.ReadOf.Resource and r == C.ptR and o.t >= C.ptT then
        if I.readPlain[C.ptR] then
            C.ptV, C.ptVT = o.b, o.t
        else
            C.ptVT = -2 -- the slot went secret: no fact
        end
        decide(t, false)
    end
end)
-- A death since the cast: its points went with the target (wowsims core/energy.go:233-243), so only a rise read before
-- it still proves a gain's landing (the drain's poll 1 read folds before poll 4's TargetGone). A spend's fall cannot
-- tell: a dead target reads 0 in poll 1 too, so an avoided spend whose target dies inside the hold reads as landed and
-- its undo is lost (L2127 M2): est and hi under the truth by what the undo would give back, and lo over it by the
-- lowered part (SPEND-LO's y, a gain past the share) until the next answer.
-- The target's death only (slot 0 or the folded target's slot): another remembered mob's death, eviction or, under Map,
-- lost plate says nothing of our points (TIF-B fix round 2).
I.On(Obs.TargetGone, function(o, t)
    if C.ptA ~= 0 and C.ptGo == 0 and (o.a == 0 or o.a == I.curSlot) then
        if moved() then
            drop()
            C.ptGo, C.held = 1, false
            settled(C.ptA, C.ptT)
        else
            pointSilent(t)
        end
    end
end)
I.OnSettle(function(now)
    land(now)
    decide(now, true)
end)

--- The CDM verdict closed target aura j's application (its serial `ser`) as missed (Sources/Auras.lua, L1029): the cast whose own
--- write it was gets back its `refundOnAvoid` share, as an avoid's (I.Refund), once: an avoid or a hand-back of that
--- cast (Obs.Avoided) before it cleared it, and this consumes the cast's undo so neither after it undoes or refunds
--- (a `refundNowOnAvoid` cast's avoid after it still gives back its `now`'s take, the share not again);
--- every record of that cast is cleared (two debuffs of one cast refund once). Past another spend, an answer since the
--- cast that raised the slot already held the refund (I.Refund's `held`). Returns the cast's success time, or nil.
--- Allocates nothing.
function I.VerdictRefund(j, ser, t)
    local a = vA[j]
    if not a or a == 0 or vSer[j] ~= ser or I.LandedSince(I.AURA_UNIT + j, vT[j]) then
        return nil -- (lane R13) landed since the cast: its record lit, only to be removed
    end
    local castT, r = vT[j], A.slot[a]
    forget(a, castT)
    settled(a, castT)
    if C.a == a and C.t == castT then
        drop() -- (SPEND-HI) a held row's lift: this refund books the share; what is left is lifted again below
        -- its `now`'s gain goes back out too (the undo's rule); a strike gives it back no more (est low, the safe side;
        -- shortcut: upgrade if a struck verdict on a gaining finisher shows in a trace)
        if C.gainH > 0 and A.refund[a] > 0 and not A.onAvoid[a] then
            I.Unrefund(r, C.gainE, C.gainE, C.gainL, topBack(r), t, C.gainPin, true)
            I.res.castGain[r] = I.res.castGain[r] - C.gainE
            C.gainE, C.gainL, C.gainH = 0, 0, 0
        end
        -- the share and the target undo were this verdict's; a plain avoid row of the cast still gives back what its
        -- `now` took (the row is proof: no L1096 widening), so a `refundNowOnAvoid` cast keeps its undo for it
        C.paid, C.n = 0, 0
        if C.nowH == 0 then
            C.a = 0
        end
        if C.held and C.a ~= 0 then
            lift()
        end
    end
    -- shortcut: a target immune to this debuff only (the cast landed, its record never lights) reads as a miss and is
    -- refunded; accepted as bounded by the owner (L1096): two unlit verdicts suspend the item's proof until it lights
    -- again, so at most ~2 wrong refunds per item per immune target. Upgrade if an immune flag becomes readable.
    -- shortcut: the cost share only, never what a `refundNowOnAvoid` cast's `now` took (L1237): an immune target's
    -- wrong verdict (L1096 above) would give back a whole pool, not a share; the cast's own avoid row, plain, still
    -- gives it back while the cast is the latest. Upgrade with the owner's ruling if a pack loses that row.
    -- shortcut: a short answer heard between the cast and a later spend no longer caps this late refund (that spend
    -- reset sinceShort; the cap is valid only for answers after the cast's own spend); the error is at most the share,
    -- until the next answer. Upgrade (a per-cast cap carried across spends) if traces show est above the truth after
    -- a verdict refund.
    local R, d = I.res, vPaid[j] * A.refund[a]
    bR[j], bD[j], bP[j] = r, d, R.pinT[r]
    -- (L2309) a plain read or a live band stamped since the cast already holds the server's refund (the avoid undo's
    -- guard), applied or about to be (a held band): lo and est keep it out, hi takes it until the band's next apply
    local held = R.spends[r] ~= vSpends[j] and R.raised[r] ~= vRaised[j]
        or R.plainT[r] >= castT
        or R.bandOn[r] and R.bandAt[r] >= castT
    bE[j], bL[j], bH[j] = I.Refund(r, d, t, held, nil, nil, nil, nil, castT)
    bCE[j], bCL[j], bCH[j], bTT[j], bBA[j] = R.cutE[r], R.cutL[r], R.cutH[r], R.topT[r], R.bandAt[r]
    if d > 0 and R.pinT[r] > castT then -- a pin since the cast held the server's refund (the undo's rule above)
        R.pinValid[r] = false
    end
    return castT
end

--- (L1832, owner 2026-11-25 "guard every refund") Whether a refund to slot r is unsettled at t: the latest refundable
--- cast's point fact still pending, or its own avoid row (or an earlier refundable cast's) could still come within the
--- cast ticket's row window. A pin then holds a refund the belief has not booked, so it measures no regen
--- (Families/Resources.lua pin). Allocates nothing.
function I.RefundPending(r, t)
    -- the point fact decides the latest cast's refund, whatever a row paid to it said (a wound read as its landing)
    if
        C.ptA ~= 0
        and C.ptGo == 0
        and A.slot[C.ptA] == r
        and (C.paid > 0 and A.refund[C.ptA] > 0 or A.refundNow[C.ptA])
    then
        return true
    end
    local c = rfT[r] or -1
    return c >= 0 and t - c <= rowWindow() or (rfOld[r] or -1) >= t
end

--- The verdict that refunded target aura j's record was wrong (a strike, Sources/Auras.lua: the item lit with no cast
--- of ours since): its refund comes back out, once. Returns whether there was one. Allocates nothing.
function I.VerdictTakeBack(j, t)
    local r = bR[j]
    if not r or r == 0 then
        return false
    end
    bR[j] = 0
    -- (L2188) each side gives back what it still holds of the refund: a usable answer, a band or a measuring pin
    -- since cut it by what that side fell (it saw the pool without the refund; Resources.lua cut(); a swing-paid
    -- slot's rise the swing's wound nets out cuts nothing, L2216). hi also keeps
    -- all of it once a fact set the top since (a pin, a short answer, a band), a live band holds it or it sits at the
    -- max (topBack's rule). est and lo give back the rest (low: the safe side).
    -- shortcut: a cut cut() does not count (a clamp at the max or a fall at a max change, the out-of-combat decay,
    -- another refund's top: I.Refund's steps 5-7) leaves est and lo giving back more (low, safe) and hi under the
    -- markers' guard only where no fact set the top; upgrade if a hi-under row traces to a take-back
    local R = I.res
    local dE, dL = bE[j] - (R.cutE[r] - bCE[j]), bL[j] - (R.cutL[r] - bCL[j])
    local dH = bH[j] - (R.cutH[r] - bCH[j])
    if R.topT[r] ~= bTT[j] or R.pinT[r] ~= bP[j] or R.bandAt[r] ~= bBA[j] or R.bandOn[r] or R.hi0[r] >= R.max[r] then
        dH = 0
    end
    I.Unrefund(r, bD[j], dE > 0 and dE or 0, dL > 0 and dL or 0, dH > 0 and dH or 0, t, bP[j])
    return true
end

--- Target aura j read UP (Sources/Auras.lua, every UP: the polls run before the fold): when the memory names a
--- cast whose write it was and the record landed since (I.LandedSince: a light since the cast), the cast landed, so no
--- verdict refunds it on any record it wrote (a stun and a bleed of one cast: the bleed lights, the stun's item never
--- does). Allocates nothing.
function I.VerdictLit(j)
    local a = vA[j]
    if a ~= 0 and I.LandedSince(I.AURA_UNIT + j, vT[j]) then
        forget(a, vT[j])
    end
end

-- The other settled outcomes reactions run on (re-pin design §3a): our white swing's (Obs.SwingSettled, Events/Rows.lua:
-- its avoid's own outcome, then every "swing" reaction of its hand), a hit on us (Obs.PlayerHit, Obs.PlayerCrit:
-- victim-side UNIT_COMBAT, Sources/Player.lua), each at its row's time. Allocates nothing.
-- "land" (aura audit C3): a settled wound, or a swing that closed with no row (c = -1: live, a non-crit hit's row is
-- secret and only avoids are plain; an avoid's row may also have come too late or early to be read as its), which runs
-- nothing else and whose gain the floor leaves out (`unseen`), at the swing's own time (o.b): what a landed hit does
-- follows the auras up when it swung, not at its row ~0.47 s later (an aura may change in between).
local WOUND = I.HitKind.WOUND
I.On(Obs.SwingSettled, function(o)
    fire(2, OUTCOME_OF[o.c] or 0, o.t)
    if o.c ~= -1 then
        fire(2, SWING, o.t, o.a)
    end
    if o.c == WOUND or o.c == -1 then
        unseen = o.c == -1
        fire(2, LAND, o.b, o.a)
        unseen = false
    end
end)
-- shortcut (L1832 review M4): our own dodge may add a point of its own (a talent's chance, never modelled as a gain);
-- one inside an avoided builder's PT_AVOID window reads as its landing (no refund, its debuff kept). Not guarded: the
-- dodge's row on us is taken to trail the dodge as melee WOUND rows on us do (0.39-0.57 s, Resources.lua
-- I.TAKEN_ROW_LAG; extrapolated, not measured for dodges: L1849), so the fact has decided before it comes, and a row
-- that came in the window would be an earlier dodge's. Rare (the talent, tanking, a dodge in 0.3 s); upgrade if a pack
-- declares that point, a live snapshot shows a false landing after a dodge, or dodge rows on us prove prompt (L1849).
I.On(Obs.PlayerHit, function(o)
    fire(1, OUTCOME_OF[o.a] or 0, o.t)
end)
-- (SHA-120 r3) "land" on us: a hit that landed (WOUND, BLOCKED or BLOCK: wowsims's OutcomeLanded), at its row, ahead
-- of the hit's other appliers: it reads the auras as of the hit (a stack the hit spends, Families/Auras.lua's
-- `consumedBy`, still up), as a target "land" reads them as of the swing.
local BLOCK = I.HitKind.BLOCK
I.On(Obs.PlayerHit, function(o)
    if o.a >= WOUND and o.a <= BLOCK then
        fire(1, LAND, o.t)
    end
end, true)
I.On(Obs.PlayerCrit, function(o)
    fire(1, CRIT, o.t)
end)
